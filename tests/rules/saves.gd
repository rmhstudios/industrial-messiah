extends "res://tests/rules_spec.gd"
## Saves: what is kept, what older versions left, and damaged files.

func test_save_copy() -> void:
	var s := Sim.new(3, 1); Stage.rich(s); Stage.base(s); for i in 200: s.tick(0.1)
	s.fac.capture(); var hurt: Factory.B = s.fac.all.values()[7]; hurt.hp *= 0.5; s.fac.remove(s.fac.all.values()[9]); for b: Factory.B in s.fac.machines: b.timer += 0.37; if b.kind == "sorter": b.filter = "gear"
	for i in 20: s.tick(0.1)   # changes after a first copy must show in the second
	var kinds := {}; var bad := 0; var r: Array = s.fac.save(); ok(r.size() == s.fac.all.size() and r.size() > 100, "every building is in it: %d" % r.size())
	for q in r:
		var b: Factory.B = s.fac.all[q[0]]; var want := [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter]; kinds[b.kind] = true
		if b.kind == "shell": want.append_array([0, 0.0])
		elif Factory.beltlike(b): var at := s.fac.nat.belt_state(b.id); want.append_array([int(at.x), at.y])
		else: want.append_array([b.inv, b.out, s.fac.nat.mstate(b.id), b.acc, b.timer])
		if q != want: bad += 1; if bad < 3: print("   ", q, "\n    ", want)
	# a room: built after the first copy, then one wall damaged, one gone, then loaded again
	var h := Sim.new(3, 1); Stage.rich(h); h.fac.capture(); Stage.home(h); var parts: Array = h.fac.all.values().filter(func(b): return b.kind == "shell"); h.fac.capture(); parts[0].hp *= 0.5; h.fac.remove(parts[-1])
	var g := Sim.from_save(bytes_to_var(var_to_bytes(h.to_save()))); ok(parts.size() > 20 and g.fac.save() == h.fac.save(), "a room of %d pieces survives" % parts.size()); ok(g.fac.all.size() == h.fac.all.size() and g.fac.all[parts[0].id].hp == parts[0].hp and not g.fac.all.has(parts[-1].id), "with its damage")
	ok(bad == 0, "%d differ" % bad); ok(kinds.has("belt") and kinds.has("crafter"), "with conveyors and machines")
func test_old_save() -> void:
	var a := Sim.new(3, 2); var d := older(a, 1); d.crew = 1; var b := Sim.from_save(d)
	ok(b.crew == 2 and is_equal_approx(b.reserve_total(), Data.RESERVE * 1.75), "a small crew from 0.1.0 keeps its planet")
	ok(Sim.from_save(Sim.new(3, 1).to_save()).crew == 1, "a new group stays a group")
func test_format3() -> void:
	var s := Sim.new(3, 1); s.rules.plagues = false; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(d.format == Sim.FORMAT and d.parts == {} and SimSaveCheck.sound(d), "our format"); ok(Sim.from_save(d.duplicate(true)).rules == Sim.new(5).rules.merged({plagues = false}, true), "rules are kept")
	for f in [1, 2]:
		var old_save := older(s, f); old_save.erase("parts"); old_save.erase("rules"); ok(SimSaveCheck.sound(old_save), "format %d is sound" % f); var w := Sim.from_save(old_save); ok(w.rules == Sim.new(5).rules, "with the rules as they come")
		w = Sim.from_save(bytes_to_var(var_to_bytes(w.to_save()))); ok(w.to_save().format == Sim.FORMAT and w.storage == s.storage and w.crew == s.crew + int(f == 1), "saved anew and opened again")
	var o := d.duplicate(true); o.rules = {pranks = false, plagues = 7, odd = true}; ok(Sim.from_save(o).rules == Sim.new(5).rules.merged({pranks = false}, true), "a missing or strange rule is as it comes"); o.rules = 5; ok(Sim.from_save(o).rules == Sim.new(5).rules, "no rules at all")
	o = d.duplicate(true); o.parts = {ghost = {a = 1}, probe = 5}; ok(SimSaveCheck.sound(o), "odd parts are sound"); var g := Sim.from_save(o); ok(g.to_save().parts.ghost == {a = 1}, "what this version does not know is kept"); var t := Probe_.new(); g.add_part("probe", t); ok(t.kept == {}, "junk is not handed out"); t.kept = {b = 2}; ok(g.to_save().parts == {ghost = {a = 1}, probe = {b = 2}}, "each keeps its own")
	g = Sim.from_save(bytes_to_var(var_to_bytes(g.to_save()))); t = Probe_.new(); g.add_part("probe", t); ok(t.kept == {b = 2}, "and has it back")
	o.parts = [1]; ok(not SimSaveCheck.sound(o), "parts must be a dictionary"); o.erase("parts"); ok(not SimSaveCheck.sound(o), "and there")

## Saves survive what can happen to files: damage, loss, a full disk, a second game, another version.
func test_saves() -> void:
	Saves.dir = "user://test_saves_%d/" % OS.get_process_id(); var w := Saves.new(); var s := sim(); s.credits = 1.0; var count := "A"; var put := func(sum: float) -> String: s.credits = sum; w.start(s, count); return w.finish()
	var age := func(file: String, sec: int) -> void: OS.execute("python3", ["-c", "import os,sys;t=os.stat(sys.argv[1]).st_mtime-int(sys.argv[2]);os.utime(sys.argv[1],(t,t))", ProjectSettings.globalize_path(file), str(sec)])
	@warning_ignore("integer_division")
	var hurt := func(file: String) -> void: var b := FileAccess.get_file_as_bytes(file); b[b.size() / 2] ^= 1; var o := FileAccess.open(file, FileAccess.WRITE); o.store_buffer(b); o.close()
	var got := func(copy := "") -> float: var result := Saves.open(count, copy); return result.sim.credits if result.has("sim") else -1.0
	ok(put.call(1.0) == "" and got.call() == 1.0, "written and read"); age.call(Saves.file(count), 900); ok(put.call(2.0) == "" and Saves.copies(count).size() == 1 and got.call() == 2.0, "the one before is kept")
	age.call(Saves.file(count), 300); put.call(2.4); put.call(2.6); put.call(3.0); ok(Saves.copies(count).size() == 3, "saving twice in a row does not push copies out"); var c: Array = Saves.copies(count); ok(got.call(c[-1].file) == 1.0, "an earlier one can be chosen")
	ok(Saves.copies(count).size() == 4 and Saves.copies(count).any(func(q): return got.call(q.file) == 3.0), "choosing an earlier one keeps the last one")
	age.call(Saves.file(count), -5); hurt.call(Saves.file(count)); var r := Saves.open(count); ok(r.has("sim") and r.sim.credits >= 2.4 and r.note.contains("damaged"), "falls back to the newest good one"); ok(FileAccess.file_exists(Saves.file(count)), "looking does not remove anything")
	put.call(4.0); ok(got.call() == 4.0 and Array(DirAccess.get_files_at(Saves.shelf(count))).any(func(text): return text.contains("-damaged")), "the damaged one is set aside")
	DirAccess.remove_absolute(Saves.file(count)); r = Saves.open(count); ok(r.has("sim") and r.note.contains("missing") and Saves.list().size() == 1, "a lost file is listed and opened from its copy")
	var d := s.to_save(); var raw := var_to_bytes(d); var f := FileAccess.open(Saves.file("B"), FileAccess.WRITE); f.store_32(0x494D5331); f.store_32(raw.size()); f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD)); f.close()
	r = Saves.open("B"); ok(r.has("sim") and Saves.copies("B").size() == 1, "a save from 0.2.0 opens, and stays as it was beside the new one")
	# the released game has our own number and an older layout: its last file stays, once, however often this one saves
	d = older(s, Sim.FORMAT - 1); d.credits = 7.0; raw = var_to_bytes(d); NativeSaves.new().start(ProjectSettings.globalize_path(Saves.file("E")), ProjectSettings.globalize_path(Saves.shelf("E")), raw.size(), var_to_bytes({v = Data.VERSION, time = 5.0}), raw.compress(FileAccess.COMPRESSION_ZSTD), 0)
	var pins := func(m := "E") -> Array: return Saves.copies(m).filter(func(q): return q.file.contains("-keep")).map(func(q): return bytes_to_var(NativeSaves.read(ProjectSettings.globalize_path(q.file))[2].decompress(1 << 24, FileAccess.COMPRESSION_ZSTD)).format)
	Saves.open("E"); ok(pins.call() == [Sim.FORMAT - 1], "a save in an older layout is kept, whatever number it has: %s" % [pins.call()]); Saves.open("E"); ok(pins.call().size() == 1, "looking twice keeps it once")
	for i in 8: age.call(Saves.file("E"), 7200); w.start(s, "E"); w.finish(); ok(Saves.open("E").sim.credits == s.credits, "goes on")
	ok(pins.call() == [Sim.FORMAT - 1], "and nothing else is: %s" % [pins.call()])
	# also when that one is opened as a copy because the main file is damaged or gone. Everything in one hour, so that the copy is not kept as the last of its own
	var dated := func(f_: String, at: int) -> void: OS.execute("python3", ["-c", "import os,sys;os.utime(sys.argv[1],(int(sys.argv[2]),)*2)", ProjectSettings.globalize_path(f_), str(at)])
	@warning_ignore("integer_division")
	var hour := (int(Time.get_unix_time_from_system()) / 3600 - 1) * 3600
	for m in ["damaged", "missing"]:
		var old_one: String = Saves.shelf(m) + "%d.sav" % (hour + 60); DirAccess.make_dir_recursive_absolute(Saves.shelf(m)); DirAccess.copy_absolute(Saves.copies("E").filter(func(q): return q.file.contains("-keep"))[0].file, old_one); dated.call(old_one, hour + 60)
		if m == "damaged": DirAccess.copy_absolute(old_one, Saves.file(m)); dated.call(Saves.file(m), hour + 240); hurt.call(Saves.file(m))
		var o := Saves.open(m); ok(o.has("sim") and o.note.contains(m) and o.format == Sim.FORMAT - 1, "%s: the copy is opened" % m)
		for i in 12: w.start(s, m); w.finish(); dated.call(Saves.file(m), hour + 420 + i * 180)
		ok(not FileAccess.file_exists(old_one) and pins.call(m) == [Sim.FORMAT - 1], "%s: the copy an older game can read outlives the others: %s" % [m, pins.call(m)])
	d.format = 99; raw = var_to_bytes(d); NativeSaves.new().start(ProjectSettings.globalize_path(Saves.file("C")), ProjectSettings.globalize_path(Saves.shelf("C")), raw.size(), PackedByteArray(), raw.compress(FileAccess.COMPRESSION_ZSTD), 0); ok(Saves.open("C").get("error", "").contains("newer"), "one from the future is left alone")
	# a later build with our format and a building we do not know. Nothing is damaged, and the older copy beside it must not take its place
	w.start(s, "F"); w.finish(); age.call(Saves.file("F"), 7200); d = s.to_save(); d.buildings.append(d.buildings[-1].duplicate()); d.buildings[-1][1] = "ladder_to_heaven"; raw = var_to_bytes(d); NativeSaves.new().start(ProjectSettings.globalize_path(Saves.file("F")), ProjectSettings.globalize_path(Saves.shelf("F")), raw.size(), PackedByteArray(), raw.compress(FileAccess.COMPRESSION_ZSTD), 0)
	ok(Saves.copies("F").size() == 1 and Saves.open("F").get("error", "").contains("newer"), "one with a building from the future too: %s" % [Saves.open("F").get("note", "refused")])
	d.format = 2; d.erase("claims"); ok(not SimSaveCheck.sound(d) and not SimSaveCheck.sound(null) and not SimSaveCheck.sound([]), "half a world is refused")
	ok(Saves.open("nothing").get("error", "").contains("missing"), "none at all"); var v := Saves.new(); ok(w.fresh("B") == "B 2" and v.fresh("B") == "B 3" and not v.claim("B 2"), "new names never meet an old save or another game")
	w.release(); ok(v.claim("B 2"), "free again"); ok(w.fresh("a/b:c?. ") != "" and w.fresh("") == "Expedition", "odd names")
	f = FileAccess.open(Saves.dir + "backups/D", FileAccess.WRITE); f.close(); f = FileAccess.open(Saves.dir + "wall", FileAccess.WRITE); f.close(); var old := Saves.dir; Saves.dir += "wall/"; ok(put.call(5.0) != "", "a place that cannot be written says so"); Saves.dir = old
	s.join(2, "Ada").pack = {gear = 7}; ok(s.to_save().storage.gear == s.storage.gear + 7, "what people carry is not lost")
	w.release(); v.release(); OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)])
## A number that went bad is put back before it is written, and what cannot be put right is not written at all.
func test_save_checked() -> void:
	Saves.dir = "user://test_checked_%d/" % OS.get_process_id(); var w := Saves.new(); var s := sim(); var told := []; s.emit = func(m, data, _t = 0): if m == "toast": told.append(data[0])
	var put := func(q: Sim) -> String: w.start(q, "A"); return w.finish()
	var back := func() -> Sim: return Saves.open("A").sim
	var d: Dictionary = s.to_save(); d.credits = NAN; ok(SimSaveCheck.fault(d) == "credits is nan" and not SimSaveCheck.sound(d), "says which: %s" % SimSaveCheck.fault(d)); d.credits = 1.0; d.storage.plate = INF; ok(SimSaveCheck.fault(d) == "storage plate is inf" and SimSaveCheck.fault(7) != "" and SimSaveCheck.fault(s.to_save()) == "", "and of the stores: %s" % SimSaveCheck.fault(d))
	s.credits = 5.0; s.threat = 2.0; s.time = 30.0; s.storage.plate = 500; s.spice.nat.extracted = 40.0; s.storage.erase("gear"); ok(put.call(s) == "" and told.is_empty(), "a good one")
	var was := FileAccess.get_file_as_bytes(Saves.file("A")); s.credits = NAN; s.threat = INF; s.time = NAN; s.storage.plate = INF; s.storage.gear = NAN; s.spice.nat.extracted = NAN; s.rep[1] = NAN
	ok(put.call(s) == "" and told == [Saves.MENDED], "put right and written: %s %s" % [w.error, told]); ok(s.credits == 5.0 and s.threat == 2.0 and s.time == 30.0 and s.storage.plate == 500 and s.storage.gear == 0 and s.spice.extracted == 40.0 and s.rep == [0.0, 0.0, 0.0, 0.0], "the world goes on with what the last save had: %s %s %s" % [s.credits, s.time, s.storage.plate])
	var o: Sim = back.call(); ok(o.credits == 5.0 and o.threat == 2.0 and o.storage.plate == 500 and o.storage.gear == 0 and o.spice.extracted == 40.0, "and so does the save"); ok(Saves.copies("A").all(func(c): return Saves.open_file(c.file).has("sim")), "no copy is bad")
	# one that was opened, and never saved since, has what it was opened with. A new one what a new world has
	o.credits = NAN; var v := Saves.new(); v.start(o, "B"); ok(v.finish() == "" and o.credits == 5.0, "as opened: %s" % o.credits)
	var fresh := Sim.new(5); var had := fresh.credits; fresh.credits = INF; v.start(fresh, "C"); ok(v.finish() == "" and fresh.credits == had, "as new: %s" % fresh.credits)
	# as the game saves, a frame at a time, and with somebody carrying what went bad
	var ada := s.join(2, "Ada"); ada.pack = {gear = 3, plate = NAN}; s.credits = NAN; told.clear(); w.start(s, "A"); var done := 0; var from := Time.get_ticks_msec()
	while done == 0 and Time.get_ticks_msec() - from < 20000: done += 1 if w.poll() == Saves.DONE else 0
	ok(done == 1 and w.error == "" and w.poll() == Saves.IDLE and told == [Saves.MENDED] and ada.pack == {gear = 3} and s.credits == 5.0, "done once: %s %s %s" % [w.error, told, ada.pack])
	# what is no such number stays as it is, and so does the save
	was = FileAccess.get_file_as_bytes(Saves.file("A")); var files := DirAccess.get_files_at(Saves.shelf("A")); s.level = -1; ok(put.call(s) == Saves.UNFIT and not w.writing(), "said: %s" % w.error)
	ok(FileAccess.get_file_as_bytes(Saves.file("A")) == was and DirAccess.get_files_at(Saves.shelf("A")) == files and back.call().credits == 5.0, "nothing is written")
	s.level = 0; ok(put.call(s) == "", "and once it is right it is saved again")
	OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)])
## A file that is whole and cannot be opened is not damaged: it stays for good, and it is said for what it is.
func test_save_refused() -> void:
	Saves.dir = "user://test_refused_%d/" % OS.get_process_id(); var w := Saves.new(); var s := sim(); s.credits = 1.0
	var bad := func(file: String, at: float) -> PackedByteArray: var d := s.to_save(); d.credits = NAN; d.time = at; var raw := var_to_bytes(d); var q := NativeSaves.new(); q.start(ProjectSettings.globalize_path(Saves.file(file)), ProjectSettings.globalize_path(Saves.shelf(file)), raw.size(), PackedByteArray(), raw.compress(FileAccess.COMPRESSION_ZSTD), 0); q.finish(); return FileAccess.get_file_as_bytes(Saves.file(file))
	var firsts := func(file: String) -> Array: return Array(DirAccess.get_files_at(Saves.shelf(file))).filter(func(f): return f.contains("-first"))
	w.start(s, "A"); w.finish(); var b: PackedByteArray = bad.call("A", 10.0)
	var r := Saves.open("A"); ok(r.has("sim") and r.sim.credits == 1.0 and r.note.begins_with("This version could not open the last save. This one is from "), "the one before, and why: %s" % r.get("note", r.get("error")))
	Saves.open("A"); ok(firsts.call("A").size() == 1 and FileAccess.get_file_as_bytes(Saves.shelf("A") + firsts.call("A")[0]) == b, "kept for good, once: %s" % [firsts.call("A")])
	for i in 12: w.start(s, "A"); w.finish(); OS.execute("python3", ["-c", "import os,sys;t=os.stat(sys.argv[1]).st_mtime-7200;os.utime(sys.argv[1],(t,t))", ProjectSettings.globalize_path(Saves.file("A"))])
	ok(firsts.call("A").size() == 1 and FileAccess.get_file_as_bytes(Saves.shelf("A") + firsts.call("A")[0]) == b and not Saves.open("A").note.contains("could not"), "and outlives the others")
	ok(Saves.open("A", Saves.shelf("A") + firsts.call("A")[0]).get("error") == Saves.REFUSED and firsts.call("A").size() == 1, "chosen by hand")
	bad.call("B", 20.0); ok(Saves.open("B").get("error") == Saves.REFUSED and firsts.call("B").size() == 1 and FileAccess.file_exists(Saves.file("B")), "nothing else opens: %s" % [Saves.open("B")])
	OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)])
## One wrong entry deep in a save costs that entry and nothing else, see `SimSaveClean.cleaned`.
func test_save_cleaned() -> void:
	var s := sim(); s.join(1, "Ada", "00000000000000aa"); var psalm: String = Data.PSALMS.keys()[0]
	var smelter := s.fac.add("smelter", Vector2i(10, 10), 0); s.fac.add("belt1", Vector2i(20, 10), 0); s.fac.add("crate", Vector2i(30, 10), 0); s.fac.nat.put_belt(s.fac.at(Vector2i(20, 10)).id, Data.IDX.plate, 0.5)
	for i in 2: var h := s.spawn("harvester", Vector2(5 + i * 20, 60)); h.maxhp = 600; h.hp = 600
	s.repair.to_rubble(["smelter", Vector2i(50, 50), 0, "plate", "", Vector2(102, 102), 1, 900]); s.contracts = [{house = 1, item = "plate", n = 20, pay = 50.0, left = 500.0, on = false}]
	s.techs = {autopilot = true, cast_gear = true, trophy_bed = true}; s.psalms = {psalm: 1}; s.glut = {plate = 3.0}; s.stats.kills = 2; s.beds = {Ada = 4}; s.gifts = {study = 1}; s.gear = {Ada = ["halo"]}; s.fac.load_made({plate = 7})
	var good: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var lost := []
	var open := func(d: Dictionary) -> Dictionary: lost.clear(); var t := Sim.from_save(bytes_to_var(var_to_bytes(d)), lost); var out: Dictionary = bytes_to_var(var_to_bytes(t.to_save())); t.forget(); return out
	var whole: Dictionary = open.call(good); ok(lost.is_empty(), "a good one loses nothing: %s" % [lost])
	var at := func(d: Dictionary, type: String) -> Array: return d.buildings.filter(func(b): return b[1] == type)[0]
	# [the key of the save, what goes wrong there, what the reason names, how many entries the key has less for it]
	var rows := [
		["buildings", func(d): at.call(d, "smelter")[3] = "up", "smelter: direction up", 1],
		["buildings", func(d): at.call(d, "smelter")[0] = "x", "smelter: its number", 1],
		["buildings", func(d): at.call(d, "belt1")[0] = smelter.id, "belt1: its number", 1],
		["buildings", func(d): at.call(d, "smelter")[1] = 5, "building row", 1],
		["buildings", func(d): at.call(d, "smelter")[2] = Vector2i(99999, 0), "smelter: place", 1],
		["buildings", func(d): at.call(d, "smelter")[4] = NAN, "smelter: health", 1],
		["buildings", func(d): at.call(d, "smelter")[5] = 3, "smelter: set to", 1],
		["buildings", func(d): at.call(d, "smelter")[7] = {zz = 1}, "smelter: goods", 1],
		["buildings", func(d): at.call(d, "crate")[8] = {plate = "x"}, "crate: goods", 1],
		["buildings", func(d): at.call(d, "smelter")[9] = PackedFloat32Array([0, NAN, 0, 0, 0]), "smelter: state", 1],
		["buildings", func(d): at.call(d, "smelter").resize(10), "smelter: state", 1],
		["buildings", func(d): at.call(d, "belt1")[7] = 250, "belt1: what lies on it", 1],
		["harvesters", func(d): d.harvesters[0][1] = "zz", "vehicle", 1],
		["harvesters", func(d): d.harvesters[0][8] = "old", "kind old", 1],
		["harvesters", func(d): d.harvesters[0][2] = Vector2(NAN, 0), "place", 1],
		["harvesters", func(d): d.harvesters[1][0] = d.harvesters[0][0], "its number", 1],
		["harvesters", func(d): d.harvesters[0].resize(4), "vehicle", 1],
		["storage", func(d): d.storage.zz = 3, "storage zz", 0],
		["made", func(d): d.made.zz = 3, "made zz", 0],
		["glut", func(d): d.glut.zz = 3.0, "glut zz", 0],
		["glut", func(d): d.glut.plate = "much", "glut plate", 1],
		["techs", func(d): d.techs.zz = true, "techs zz", 0],
		["psalms", func(d): d.psalms[psalm] = "x", "psalms " + psalm, 1],
		["stats", func(d): d.stats.kills = [], "stats kills", 1],
		["beds", func(d): d.beds.Ada = "x", "beds Ada", 1],
		["gifts", func(d): d.gifts.zz = 1, "gifts zz", 0],
		["gear", func(d): d.gear.Ada = 3, "gear Ada", 1],
		["wrecks", func(d): d.wrecks[99] = [], "wrecks 99", 0],
		["contracts", func(d): d.contracts[0].house = 9, "contract", 1],
		["ruins", func(d): d.ruins[0][1] = "x", "ruin", 1],
		["claims", func(d): d.claims[2] = "x", "claim 2", 0],
		["days", func(d): d.days = -1, "days is -1", 0],
		["storm", func(d): d.storm = 7.0, "storm is 7", 0]]
	for r: Array in rows:
		var d: Dictionary = bytes_to_var(var_to_bytes(good)); r[1].call(d); ok(SimSaveCheck.fault(d) == "", "%s: no reason to refuse it all: %s" % [r[2], SimSaveCheck.fault(d)]); var kept: Dictionary = open.call(d)
		ok(lost.size() == 1 and r[2] in lost[0], "%s is said: %s" % [r[2], lost])
		ok(whole[r[0]] is int or whole[r[0]] is float or kept[r[0]].size() == whole[r[0]].size() - r[3], "%s: only that one is gone: %s" % [r[2], kept[r[0]]])
		for k in whole: if k != r[0] and not (r[0] == "buildings" and k == "parts"): ok(var_to_bytes(kept[k]) == var_to_bytes(whole[k]), "%s: %s is as it was: %s" % [r[2], k, kept[k]])
	# what can be put right without losing anything is not said
	var m: Dictionary = bytes_to_var(var_to_bytes(good)); at.call(m, "smelter")[3] = 7; at.call(m, "smelter")[5] = "zz"; m.clock = 3.25; var e: Dictionary = open.call(m)
	ok(lost.is_empty() and at.call(e, "smelter")[3] == 3 and at.call(e, "smelter")[5] != "zz" and e.clock == 0.25 and e.buildings.size() == whole.buildings.size(), "mended: %s %s" % [lost, at.call(e, "smelter")])
	# from a file: the note, and the file as it was stays for good
	Saves.dir = "user://test_cleaned_%d/" % OS.get_process_id()
	var put := func(file: String, d: Dictionary) -> PackedByteArray: var raw := var_to_bytes(d); var q := NativeSaves.new(); q.start(ProjectSettings.globalize_path(Saves.file(file)), ProjectSettings.globalize_path(Saves.shelf(file)), raw.size(), PackedByteArray(), raw.compress(FileAccess.COMPRESSION_ZSTD), 0); q.finish(); return FileAccess.get_file_as_bytes(Saves.file(file))
	var firsts := func(file: String) -> Array: return Array(DirAccess.get_files_at(Saves.shelf(file)) if DirAccess.dir_exists_absolute(Saves.shelf(file)) else PackedStringArray()).filter(func(f): return f.contains("-first"))
	put.call("A", good); var o := Saves.open("A"); ok(o.has("sim") and o.note == "" and o.lost.is_empty() and firsts.call("A").is_empty(), "a good one: %s" % [o]); o.sim.forget()
	var bad: Dictionary = bytes_to_var(var_to_bytes(good)); bad.storage.zz = 1; var was: PackedByteArray = put.call("A", bad)
	for i in 2: o = Saves.open("A"); ok(o.has("sim") and o.note == Saves.DAMAGED, "told: %s" % [o.get("note", o.get("error"))]); o.sim.forget()
	ok(firsts.call("A").size() == 1 and FileAccess.get_file_as_bytes(Saves.shelf("A") + firsts.call("A")[0]) == was, "kept as it was, once: %s" % [firsts.call("A")])
	OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)])
	Sim.strays = []   # dropped on purpose, see tests/tidy.gd
func test_save() -> void:
	var s := sim(); s.credits = 1234; s.fac.add("smelter", Vector2i(10, 10), 0).inv = {ore_fe = 4}; s.market.extract(Data.erg_center(0), 50, 20); s.spawn("harvester", Vector2(5, 60)); run(s, 5)
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var t := Sim.from_save(d)
	ok(t.credits == s.credits and t.fac.all.size() == s.fac.all.size() and absf(t.spice.extracted - s.spice.extracted) < 0.01 and t.count_ents("harvester") == 1, "save round trip"); run(t, 2)

func test_wrecks() -> void:
	for sd in [1, 3, 5, 8, 21]:
		var g := Terrain.new(sd); for i in Data.WRECKS.size(): var spot := g.wrecks[i]; ok(not g.is_rock(spot.x, spot.y) and absf(spot.length() - Data.WRECKS[i].dist) < 40.0 and g.wrecks[i] == Terrain.of(sd).wrecks[i], "seed %d wreck %d at %s" % [sd, i, spot])
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); run(s, 2); ok(s.count_ents("wreck") == Data.WRECKS.size(), "all lie there"); var lost: Sim.Ent = null; for e: Sim.Ent in s.ents.values(): if e.kind == "wreck" and e.home == 0: lost = e
	var p: Sim.P = s.players[1]; p.pos = s.terrain.at(lost.pos + Vector2(4, 0)); s.request(1, "tow", [lost.id]); ok(lost.hopper == 0.0, "nothing to pull it")
	var h := s.spawn("harvester", lost.pos + Vector2(12, 0)); h.maxhp = 600; h.hp = 600; s.request(1, "tow", [lost.id]); ok(int(lost.hopper) == h.id, "hooked"); s.request(1, "tow", [lost.id]); ok(lost.hopper == 0.0, "let go"); s.request(1, "tow", [lost.id])
	h.driver = 1; ok(s.serpents.noises().any(func(count): return count[1] == Data.TOW.noise and count[2] == h.id), "the drag is heard, and leads to the harvester"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); run(t, 2); ok(t.count_ents("wreck") == 5, "saved")
	var x0 := s.spice.extracted; var r0: float = s.storage.get("raw_spice", 0); var far := 0.0; h.driver = 0
	for i in 3000: if h.pos.length() > 10.0 and s.wrecks[0]: h.pos = h.pos.move_toward(Vector2.ZERO, 0.4); s.tick(0.05); if s.ents.has(lost.id): far = maxf(far, lost.pos.distance_to(h.pos))
	ok(far < Data.TOW.rope + 0.6, "stays on the cable, %.1f m" % far); ok(s.wrecks[0].is_empty() and s.count_ents("wreck") == 4, "taken apart at home"); ok(s.spice.extracted - x0 >= 1000.0 and s.storage.raw_spice - r0 >= 1000 and s.progress.step_done("wreck") == 1.0, "its load counts")
	t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); run(t, 2); ok(t.count_ents("wreck") == 4 and t.wrecks[0].is_empty(), "and never comes back")
	# a worm that takes the harvester leaves the wreck
	for e: Sim.Ent in t.ents.values(): if e.kind == "wreck": e.hopper = 9999.0; t.tick(0.05); ok(e.hopper == 0.0, "cable falls"); break
func test_finish() -> void:
	var s := sim(); s.join(1, "A"); for i in s.claims.size(): s.claims[i] = true
	var told := []; s.emit = func(k, d, _t = 0): if k in ["finale", "toast"]: told.append([k, d])
	s.spice.set_claims(s.claims); for e in Data.ERGS.size(): empty(s, e)
	run(s, 2); offer_all(s); ok(s.level == Data.PROPHECIES.size() - 1 and s.finished, "last rank at level %d" % s.level); ok(told.filter(func(q): return q[0] == "finale").size() == 1, "milestone told once")
	# it goes on: the sand fills up, more can be taken, steps follow and the market grows
	var d0 := s.market.depth("plate"); var r := s.spice.reserve; s.spice.grow(1.0); empty(s, 7); run(s, 2); ok(s.spice.extracted > r * 1.15, "more than the garden once held"); ok(Data.legend(s.spice.extracted, r) >= 3 and s.market.depth("plate") > d0, "steps after the last rank")
	ok(told.any(func(q): return q[0] == "toast" and String(q[1][0]).begins_with("Keeper of Eden ")), "a step is told")
	var c := Data.climb(s.level, s.spice.extracted, r); ok(c[0] <= s.spice.extracted and s.spice.extracted < c[1], "the bar has a next step")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); told.clear(); t.emit = func(k, d, _t = 0): if k in ["finale", "toast"]: told.append([k, d])
	run(t, 2); ok(told.is_empty() and t.level == s.level and absf(t.spice.extracted - s.spice.extracted) < 1.0, "loading tells nothing twice %s" % [told])
func empty(s: Sim, e: int) -> void:
	for i in 65536: var p := SpiceField.center(i); if s.spice.erg_at(p) == e: s.spice.take(p, 1e9, 0.0)
func test_regrow() -> void:
	var f := SpiceField.new(Terrain.new(3), 100000.0); f.set_claims([true, true, true, true, true, true, true, true]); var full := f.erg_left[0]; var c := Data.erg_center(0); var k := f.seek(c, []); var at := SpiceField.center(k); var had := f.amount_at(at)
	f.take(at, 1e9, 0.0); f.nat.drain_dirty(); ok(f.amount_at(at) == 0.0 and f.seek(c, []) != k, "dug sand is left alone"); var ext := f.extracted
	for i in 10: f.grow(0.05)
	ok(absf(f.amount_at(at) - had * 0.5) < had * 0.01, "half back, %.1f of %.1f" % [f.amount_at(at), had]); ok(f.extracted == ext, "growing is not taking"); ok(f.nat.drain_dirty().size() == 3, "only that cell is sent")
	for i in 20: f.grow(0.05)
	ok(absf(f.amount_at(at) - had) < 0.01 and absf(f.erg_left[0] - full) < 1.0, "never more than at the start")
	# a storm is worth going out after
	var s := sim(); s.join(1, "A"); var q := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); s.spice.take(q, 1e9, 0.0); run(s, 40); var calm := s.spice.amount_at(q); s.spice.take(q, 1e9, 0.0); s.storming = true; s.storm_t = 999.0; run(s, 40); ok(calm > 0.0 and s.spice.amount_at(q) > calm * 4.0, "storm %.3f, calm %.3f" % [s.spice.amount_at(q), calm])
func test_old_world() -> void:
	var s := old_world(); ok(s.count_ents("harvester") == 2 and s.count_ents("thopter") == 1 and "hooks" in s.gear["*"] and not s.techs.has("hooks"), "nothing is lost"); ok(s.objective == Data.step("harvester"), "the guide goes on where it was"); ok(s.gifts.has("study") and s.gifts.has("garage"), "first stations are free: %s" % s.gifts)
	var heard := []; s.emit = func(m, d, _t = 0): if m == "toast": heard.append(d[0])
	s.join(1, "Ada"); s.players[1].pos = s.terrain.at(Vector2(8, 12)); run(s, 8); ok(heard.any(func(item): return "{build}" in item), "and it says so: %s" % [heard]); s.storage = {}
	var at := Vector2i(9999, 0); for i in 300: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6); if at.x == 9999 and s.fac.can_place("study", q) == "": at = q
	s.request(1, "build", ["study", at, 0]); var b: Factory.B = s.fac.at(at); ok(b != null and not s.gifts.has("study"), "built with empty stores"); if b == null: return
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(not t.gifts.has("study") and t.gifts.has("garage") and t.fac.all[b.id].recipe == Factory.GIFT, "remembered"); t.join(1, "Ada"); t.players[1].pos = s.players[1].pos
	t.request(1, "remove", [b.id]); ok(t.gifts.has("study") and t.storage.get("plate", 0) == 0, "taken down it is a gift again, not plates"); t.request(1, "build", ["study", at, 0]); ok(t.fac.count.study == 1 and not t.gifts.has("study"), "and goes up again for nothing"); t.request(1, "build", ["study", at + Vector2i(3, 0), 0]); ok(t.fac.count.study == 1, "the second one costs")
	t.credits = 1e6; t.storage = {plate = 5000, gear = 5000}; t.players[1].pos = t.terrain.at(b.center() + Vector2(3, 0)); t.request(1, "research", ["silos"]); ok(t.techs.has("silos"), "it works like any other"); ok(Sim.new(5).gifts.is_empty(), "a new world gets none")
## A world of format 5 as 0.5.4 wrote it: with three posts of the scarlet cord, tied to each other.
func test_world_of_5() -> void:
	var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/data/world_0.5.4.bin").decompress(1 << 22, FileAccess.COMPRESSION_ZSTD)); d.amt = PackedFloat32Array(); d.amt.resize(65536); d.amt.fill(1.0); ok(d.version == "0.5.4" and d.format == 5 and SimSaveCheck.sound(d) and not SimSaveCheck.strange(d), "a real save")
	ok(d.techs.has("hooks"), "they knew the crook"); var s := Sim.from_save(d.duplicate(true)); d.techs.erase("hooks"); if not "hooks" in d.gear.get("*", []): d.gear["*"] = d.gear.get("*", []) + ["hooks"]   # now it is theirs instead of being known
	var e := s.to_save(); ok(e.format == Sim.FORMAT and SimSaveCheck.sound(e), "saved as ours"); for k: String in d: if k not in ["version", "format", "parts", "next_ent", "amt", "pin"]: ok(e.has(k) and var_to_bytes(known_(e[k], d[k])) == var_to_bytes(d[k]), "%s as it was" % k)
	ok(s.fac.count.cord == 3 and s.parts.cords.ties.size() == 2 and s.count_ents("harvester") == 1, "posts, cords and the harvester: %s %s" % [s.fac.count, s.parts.cords.ties])
	s.fac.add("nest", Vector2i(20, 0), 0); run(s, 5.0); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.fac.count.cord == 3 and t.parts.cords.ties == s.parts.cords.ties and t.fac.count.nest == 1, "and it goes on beside a nest"); t.forget()
	var c: Vector2 = Strongholds.places(s.terrain)[0].at; var o := d.duplicate(true); var b: Array = o.buildings.filter(func(q): return q[1] == "cord")[0].duplicate(true); b[0] = 9000; b[2] = Factory.tile(s.terrain.at(c)); o.buildings.append(b); var u := Sim.from_save(o); u.join(1, "Ada", "00000000000000aa"); u.tick(); ok(not u.parts.strongholds.near(c, 1.0) and u.fac.at(b[2]) != null, "nobody holds ground they had built on"); s.forget(); u.forget()
## The last worlds of format 3, each written by its own version: 0.4.19 itself, and the build `latest` of 3dcae42, which has the same number and format but new buildings already.
func test_worlds_of_3() -> void:
	ok(Sim.FORMAT > 3, "0.4.19 takes a 3 with buildings it does not know for damaged and opens an older copy, so ours is no 3")
	for f: String in ["world_0.4.19", "world_0.4.19_latest"]:
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/data/%s.bin" % f).decompress(1 << 22, FileAccess.COMPRESSION_ZSTD)); d.amt = PackedFloat32Array(); d.amt.resize(65536); d.amt.fill(1.0); ok(d.version == "0.4.19" and d.format == 3 and SimSaveCheck.sound(d), "%s: a real save" % f)
		var s := Sim.from_save(d); var e := s.to_save(); ok(e.goals == ([["tech"] + d.pin] if d.get("pin", []) else []), "%s: its goal is the first of the list: %s, %s" % [f, d.get("pin"), e.goals]); ok(e.format == Sim.FORMAT and SimSaveCheck.sound(e), "saved as ours"); for k: String in d: if k not in ["version", "format", "parts", "next_ent", "amt", "pin", "rules"]: ok(e.has(k) and var_to_bytes(e[k]) == var_to_bytes(d[k]), "%s: %s as it was" % [f, k])
		ok(d.rules.keys().all(func(k): return e.rules[k] == d.rules[k]) and Data.MEASURES.keys().all(func(k): return e.rules[k] == "usual"), "%s: its rules, and as hard as ever: %s" % [f, e.rules])
		var c := s.fac.count; ok(d.buildings.size() == (92 if "latest" in f else 48) and c.crate == 1 and s.count_ents("harvester") == 1 and s.count_ents("thopter") == 1, "what stood there: %s" % c); ok(s.parts.tablets.list.size() == 1 and s.parts.tablets.list[0].name == "Mill", "the tablet")
		if "latest" in f:
			ok(c.track == 40 and c.stop == 2 and c.lampstand == 1 and c.grove == 1, "the new buildings: %s" % c); var l: Array = s.parts.chariots.list; ok(l.size() == 1 and l[0].carts == 1 and l[0].orders.size() == 2 and l[0].load == {gear = 40}, "the chariot, its orders and load: %s" % [l]); ok(s.parts.beasts.given.get("hart", []) == ["Mehetabel", "Ada", 1], "the beast's name")
		var had: int = s.fac.of("crate")[0].inv.plate; s.join(1, "Ada", "00000000000000aa"); ok(s.players[1].name == "Ada" and s.folk.size() == 2, "Ada is known: %s" % s.folk); run(s, 120.0); ok(s.fac.of("crate")[0].inv.plate > had + 30, "and the mill goes on: %d, then %d" % [had, s.fac.of("crate")[0].inv.plate]); s.forget()
## Of the ground a save keeps only what was taken from it.
func test_dug() -> void:
	var s := sim(); ok(s.spice.nat.dug().is_empty(), "nobody has dug yet"); var none := var_to_bytes(s.to_save()).size(); var laid: PackedFloat32Array = s.spice.nat.amounts(); var at: Vector2 = s.spice.nat.richest(Vector2.ZERO, 2000.0)
	for i in 6: s.spice.nat.take(at + Vector2(i * 9.0, 0.0), 40.0 * (i + 1), 14.0)
	var a: PackedFloat32Array = s.spice.nat.amounts(); var d := s.to_save(); var gone := 0; for i in a.size(): gone += int(a[i] != laid[i])
	ok(gone > 5 and d.dug.size() == gone * 6 and not d.has("amt") and var_to_bytes(d).size() < none + gone * 6 + 200, "%d places, %d bytes" % [gone, d.dug.size()])
	var t := Sim.from_save(bytes_to_var(var_to_bytes(d))); ok(t.spice.nat.amounts() == a and is_equal_approx(t.spice.reserve, s.spice.reserve), "every one as it was"); t.forget()
	d.held *= 2.0; ok(SimSaveCheck.sound(d), "a version that lays out half as much"); t = Sim.from_save(d); var b: PackedFloat32Array = t.spice.nat.amounts(); var fine := true; for i in a.size(): fine = fine and b[i] <= laid[i] and (a[i] == laid[i] or absf(b[i] - a[i] * 0.5) < 0.01 + a[i] * 1e-4); ok(fine, "what is left goes along with it"); t.forget()
	for w in [null, "x", PackedByteArray([1, 2, 3]), PackedFloat32Array()]: var bent := d.duplicate(); bent.dug = w; ok(not SimSaveCheck.sound(bent), "no such ground: %s" % [w])
	for w in [null, "x", NAN, INF]: var bent := d.duplicate(); bent.held = w; ok(not SimSaveCheck.sound(bent), "no such reserve: %s" % [w])
	var x := d.duplicate(); x.dug = PackedByteArray(); x.dug.resize(600); x.dug.fill(255); t = Sim.from_save(x); var c: PackedFloat32Array = t.spice.nat.amounts(); fine = true; for i in c.size(): fine = fine and is_finite(c[i]) and c[i] >= 0.0 and c[i] <= laid[i]; ok(fine, "numbers from nowhere do no harm"); t.forget(); s.forget()
## Bytes of a save that come from elsewhere, see Cloud.
func test_saves_elsewhere() -> void:
	Saves.dir = "user://test_else_%d/" % OS.get_process_id(); var w := Saves.new(); var s := sim(); var put := func(c: float) -> PackedByteArray: s.credits = c; w.start(s, "Eden"); w.finish(); return FileAccess.get_file_as_bytes(Saves.file("Eden"))
	var held := func() -> Array: return Saves.copies("Eden").map(func(c): var r := Saves.open_file(c.file); var msg: float = r.sim.credits; r.sim.forget(); return msg)
	@warning_ignore("integer_division")
	var a: PackedByteArray = put.call(1.0); var m := Saves.about(a); ok(m.v == Data.VERSION and m.format == Sim.FORMAT and m.time == s.time and m.name == "Eden" and m.sum.built == s.fac.all.size() and m.view.is_empty(), "what it says of itself: %s" % m); var bad := a.duplicate(); bad[a.size() / 2] ^= 1; ok(Saves.about(bad).is_empty() and Saves.about(PackedByteArray()).is_empty() and Saves.about("nonsense, and more of it".to_utf8_buffer()).is_empty(), "nothing if a bit is wrong")
	var d := older(s, 5); var raw := var_to_bytes(d); w._disk.start(Saves._os(Saves.file("Old")), Saves._os(Saves.shelf("Old")), raw.size(), var_to_bytes({v = "0.5.7", time = 7.0}), raw.compress(FileAccess.COMPRESSION_ZSTD), 60); w._disk.finish(); m = Saves.about(FileAccess.get_file_as_bytes(Saves.file("Old"))); ok(m.get("format") == 5 and m.v == "0.5.7", "0.5.7 does not write its format outside: %s" % m)
	var b: PackedByteArray = put.call(2.0); ok(Saves.replace("Eden", a) == "" and Saves.open_file(Saves.file("Eden")).sim.credits == 1.0, "another one in its place"); put.call(3.0); ok(Saves.replace("Eden", a, true) == "" and 3.0 in held.call(), "held: %s" % [held.call()])
	ok(Saves.replace("Eden", bad) != "" and FileAccess.get_file_as_bytes(Saves.file("Eden")) == a, "a damaged one replaces nothing"); var v := Saves.new(); v.claim("Eden"); ok(Saves.replace("Eden", b) != "" and FileAccess.get_file_as_bytes(Saves.file("Eden")) == a, "nor does any while it is played"); v.release()
	ok(Saves.shelve("Eden", b, 1700000000) and Saves.shelve("Eden", a, 1700000000) and Saves.shelve("Eden", b, 1700000000) and not Saves.shelve("Eden", bad, 1700000000), "among the copies"); var h: Array = Saves.copies("Eden").filter(func(c): return c.at < 1700000009); ok(h.size() == 2 and held.call().slice(-2) == [1.0, 2.0], "two from one second, both are kept: %s" % [held.call()])
	OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)]); s.forget()
## What a world is called stands in its save. The file has a name every disk takes, and that one stays.
func test_world_names() -> void:
	Saves.dir = "user://test_names_%d/" % OS.get_process_id(); var s := sim(); var made := func(t: String) -> String: var store := Saves.new(); var count := store.fresh(t); store.start(s, count); store.finish(); store.release(); return count
	for q in [["Eden", "Eden", "Eden"], ["a/b: \"c\" <d>?*|\\", "a/b: \"c\" <d>?*|\\", "ab c d"], ["  two\n lines\t ", "two lines", "two lines"], ["冒険の庭", "冒険の庭", "World"], ["عدن", "عدن", "World 2"], ["CON", "CON", "World 3"], ["../../etc/passwd", "../../etc/passwd", "etcpasswd"], ["🌳 Grove", "🌳 Grove", "Grove"], ["", "Expedition", "Expedition"], ["Eden", "Eden 2", "Eden 2"], ["Eden.", "Eden.", "Eden 3"]]:
		var count: String = made.call(q[0]); var l := Saves.list().filter(func(one): return one.name == count); ok(count == q[2] and l.size() == 1 and l[0].title == q[1], "%s: file %s, called %s" % [q[0], count, l]); ok(Saves.named(q[1]) == count and Saves.open(count).has("sim"), "found again by its name, and opened")
	var long := Saves.called("🌳".repeat(80)); ok(long.to_utf16_buffer().size() == 120 and Saves.called("x".repeat(500)).length() == 60 and Saves.called("a\u202eb\u200bc") == "abc" and Saves.called(7) == "" and Saves.called("\n\u200b ") == "", "as the site counts and cleans them")
	var f := ProjectSettings.globalize_path(Saves.file("Eden")); OS.execute("python3", ["-c", "import os,sys;os.utime(sys.argv[1],(1700000000,)*2)", f]); var was := FileAccess.get_file_as_bytes(Saves.file("Eden")); var e: Dictionary = Saves.list().filter(func(q): return q.name == "Eden")[0]; ok(e.at == 1700000000, "played long ago")
	ok(Saves.rename("Eden", " Nod: \"East\" ") == "" and FileAccess.file_exists(Saves.file("Eden")), "another name, the same file"); var g: Dictionary = Saves.list().filter(func(q): return q.name == "Eden")[0]; ok(g.title == "Nod: \"East\"" and g.at == e.at and g.time == e.time and g.born == e.born, "and nothing else is new: %s, before %s" % [g, e]); ok(NativeSaves.parts(was)[2] == NativeSaves.parts(FileAccess.get_file_as_bytes(Saves.file("Eden")))[2], "the world in it to the byte")
	var w := Saves.new(); ok(w.claim("Eden") and w.title("Eden") == "Nod: \"East\"", "whoever plays it hears the name"); ok(Saves.rename("Eden", "x") != "" and Saves.remove("Eden") != "", "neither renamed nor deleted while it is played"); w.start(s, "Eden"); ok(w.finish() == "" and w.title("Eden") == "Nod: \"East\"", "it stays"); w.release(); ok(Saves.rename("Eden", "Havilah") == "" and w.claim("Eden"), "renamed in between"); w.start(s, "Eden"); w.finish(); w.release()
	g = Saves.list().filter(func(q): return q.name == "Eden")[0]; ok(g.title == "Havilah" and g.born == e.born and Saves.named("Havilah") == "Eden" and Saves.named("Eden") == "Eden" and Saves.rename("Eden", " \n") != "", "the next save knows: %s" % g)
	# one from 0.5.7 says nothing of itself. Its file does
	var d := s.to_save(); var raw := var_to_bytes(d); w._disk.start(Saves._os(Saves.file("Älter")), Saves._os(Saves.shelf("Älter")), raw.size(), var_to_bytes({v = "0.5.7", time = 7.0}), raw.compress(FileAccess.COMPRESSION_ZSTD), 60); w._disk.finish(); var b := FileAccess.get_file_as_bytes(Saves.file("Älter"))
	ok(Saves.named("Älter") == "Älter" and Saves.keep("Älter", b) == "lter 2" and Saves.list().filter(func(q): return q.name == "lter 2")[0].title == "Älter", "taken elsewhere it keeps the name: %s" % [Saves.list().map(func(q): return q.title)]); ok(w.claim("Älter") and w.title("Älter") == "Älter", "and goes on under it"); w.start(s, "Älter"); w.finish(); w.release(); ok(Saves.about(FileAccess.get_file_as_bytes(Saves.file("Älter"))).name == "Älter", "from now on it says so itself")
	var k := Saves.keep("x", FileAccess.get_file_as_bytes(Saves.file("Eden"))); ok(k != "" and FileAccess.get_file_as_bytes(Saves.file(k)) == FileAccess.get_file_as_bytes(Saves.file("Eden")), "one that has a name is kept to the byte"); k = Saves.keep("Two", b, {name = "Two", born = 5}); ok(Saves.list().filter(func(q): return q.name == k)[0].title == "Two", "unless it shall be called something else")
	Saves.new().start(s, "Eden"); ok(Saves.remove("Eden") == "" and not Saves.exists("Eden") and Saves.copies("Eden").is_empty() and Saves.remove("Eden") == "", "deleted with its copies"); OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)]); s.forget()
## Saves.put, for the shelf, the key of the account, what the site has not got and the console's files.
func test_small_files() -> void:
	var at := "user://test_small/"; wipe_("user://test_small"); ok(Saves.put(at + "deep/a.txt", "one") == "" and Saves.put(at + "deep/a.txt", "two ☧") == "" and FileAccess.get_file_as_string(at + "deep/a.txt") == "two ☧", "written, and again")
	ok(Array(DirAccess.get_files_at(at + "deep")) == ["a.txt"], "and nothing lies beside it: %s" % [DirAccess.get_files_at(at + "deep")]); ok(Saves.put(at + "deep/a.txt/b", "x") != "", "what cannot be written is said")
	if OS.get_name() != "Windows": ok(Saves.put(at + "key.json", "secret", true) == "" and FileAccess.get_unix_permissions(at + "key.json") == FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER, "only its owner may read it: %o" % FileAccess.get_unix_permissions(at + "key.json"))
	# what a killed game left on the shelf is no tablet
	var was := Shelf.dir; Shelf.dir = at; put_file_(at + "Mill.txt.123.part", Pattern.to_text({name = "Mill", size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]})); var l := Shelf.new(); l.look(); l.settle(); ok(l.all().is_empty(), "not listed: %s" % [names_(l)])
	wipe_("user://test_small"); Shelf.dir = was

## Going back to the oldest save kept on purpose: the one it replaces is kept as well, and only so many are, but never at the cost of the one that was chosen.
func test_chosen_copy_stays() -> void:
	Saves.dir = "user://test_chosen_%d/" % OS.get_process_id(); var s := sim(); var w := Saves.new(); var count := w.fresh("Eden"); var now := int(Time.get_unix_time_from_system())
	var at := func(p: String) -> String: return ProjectSettings.globalize_path(p)
	for i in 6:
		s.credits = 100.0 + i; w.start(s, count); ok(w.finish() == "", "saved"); OS.execute("python3", ["-c", "import os,sys;os.utime(sys.argv[1],(int(sys.argv[2]),)*2)", at.call(Saves.file(count)), str(now - 6000 + i * 1000)])
		if i < 5: NativeSaves.pin(at.call(Saves.file(count)), at.call(Saves.shelf(count)))
	var old := "%s%d-keep.sav" % [Saves.shelf(count), now - 6000]; ok(FileAccess.file_exists(old), "five are kept"); var r := Saves.open(count, old); ok(r.has("sim") and r.sim.credits == 100.0, "the oldest of them opens")
	ok(FileAccess.file_exists(old), "and is still there, for nothing of it is saved anew yet"); ok(FileAccess.file_exists("%s%d-keep.sav" % [Saves.shelf(count), now - 1000]), "so is the one it replaces"); ok(Saves.copies(count).filter(func(q): return "-keep" in q.file).size() == 5, "another one went"); w.release()
	OS.execute("rm", ["-rf", at.call(Saves.dir)])

## `now` without the rules that a world saved before them could not know: they come as Data has them.
func known_(now: Variant, old: Variant) -> Variant:
	if not (now is Dictionary and old is Dictionary and old.has("pranks")): return now
	var r := {}; for k in old: r[k] = now.get(k)
	ok(now.keys().all(func(k): return old.has(k) or now[k] == Sim.new(1, 1).rules[k]), "a rule of later is as it comes"); return r
