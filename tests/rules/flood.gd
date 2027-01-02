extends "res://tests/rules_spec.gd"
## The rain, the gopher ark and what goes over into the next garden.

# ---------------------------------------------------------------- the flood
## So late in the rain, without what would have happened until then.
func later(s: Sim, sec: float) -> void: s.parts.flood.t = sec; run(s, 1.2)
func aboard(s: Sim, p: Sim.P) -> bool: return p.on == s.parts.flood.ark and p.on > 0 and s.ents.has(p.on)

func test_flood_kept() -> void:
	var s := ended(); var lines := []; s.archive = func(count: String) -> String: lines.append([count, s.parts.flood.phase, s.ents.size()]); return "No room"
	var heard := []; s.emit = func(m, d, _p = 0): if m == "toast": heard.append(d[0])
	var had := s.fac.all.size(); s.save_name = "Eden"; pour(s); ok(lines.size() == 1 and lines[0][0] == "Eden before the flood" and lines[0][1] == 0, "written before the first drop: %s" % [lines]); ok(s.parts.flood.phase == 0 and not s.ending() and s.fac.all.size() == had and s.fac.keep_out.size() == 1, "no save, no rain")
	ok("The old garden could not be kept: No room. No rain falls" in heard, "and it says why")
	s.archive = func(_n: String) -> Variant: return null
	pour(s); ok(s.parts.flood.phase == 0, "no answer is no good answer")
	s.archive = func(_n: String) -> String: return ""
	pour(s); ok(s.parts.flood.phase == 1 and s.ending(), "now it rains")
	s.save_name = "E".repeat(80); lines = []; s = ended(); s.save_name = "E".repeat(80); s.archive = func(count: String) -> String: lines.append(count); return ""
	pour(s); ok(lines[0].length() == 60 and lines[0].ends_with("E before the flood"), "a long name keeps its end")
	s = sim(); s.join(1, "A"); s.request(1, "rain", []); ok(s.parts.votes.now() == null and s.parts.flood.state() == {}, "not before the last rank")
	s.finished = true; var f: Flood = s.parts.flood; ok(f.state() == {table = f.table()} and is_equal_approx(f.table().distance_to(s.parts.fruit.at), 4.0) and f.hello(s.players[1]) == f.state(), "then there is a table by the tree")
	s.players[1].pos = s.terrain.at(f.table() + (s.home() - f.table()).normalized() * 10.0); s.request(1, "rain", []); ok(s.parts.votes.now() == null, "not from afar")
	s.parts.fruit.uproot(); ok(f.table().is_finite() and f.table().distance_to(s.home()) < 60.0, "without a tree it stands near home")
## The real thing on a real disk: under its own name, never in place of another, and opened once.
func test_flood_archive() -> void:
	Saves.dir = "user://test_flood_%d/" % OS.get_process_id(); var s := ended(); s.credits = 5.0; var own := Saves.new(); var mine := own.fresh("Eden"); own.start(s, mine); own.finish(); s.save_name = mine; s.credits = 7.0
	s.archive = func(world_name: String) -> String: return Saves.aside(s, world_name)
	ok(Saves.aside(s, "Eden before the flood") == "", "kept once by somebody else"); s.credits = 9.0; var bytes := FileAccess.get_file_as_bytes(Saves.file("Eden before the flood")); pour(s); ok(s.parts.flood.phase == 1, "it rains")
	ok(FileAccess.get_file_as_bytes(Saves.file("Eden before the flood")) == bytes and Saves.exists("Eden before the flood 2"), "a name that is taken stays whose it is"); var r := Saves.open("Eden before the flood 2"); ok(r.has("sim") and r.note == "" and r.sim.credits == 9.0 and r.sim.parts.flood.phase == 0 and r.sim.finished and r.sim.fac.count.get("hatch", 0) == 0, "the garden as it was, dry")
	ok(Saves.open("Eden").sim.credits == 5.0, "the running save has its own name, and nobody wrote to it")
	var dated := func(at: String, sec: int) -> void: OS.execute("python3", ["-c", "import os,sys;os.utime(sys.argv[1],(int(sys.argv[2]),)*2)", ProjectSettings.globalize_path(at), str(sec)])
	var there := func(world_name: String) -> Array: return Saves.copies(world_name).map(func(q): return Saves.open_file(q.file).sim.credits)
	var count := "Eden before the flood 2"; var on: Sim = r.sim; var w := Saves.new(); ok(w.claim(count), "played on"); var now := int(Time.get_unix_time_from_system())
	for i in 24: dated.call(Saves.file(count), now + i * 90000 - 30 * 90000); on.credits = 100.0 + i; w.start(on, count); ok(w.finish() == "", "saved"); if i % 3 == 0: NativeSaves.pin(ProjectSettings.globalize_path(Saves.file(count)), ProjectSettings.globalize_path(Saves.shelf(count)))
	w.release(); ok(there.call(count).has(9.0), "days of play and more kept on purpose than there is room for, and the garden before the flood is still there: %s" % [there.call(count)]); ok(there.call(count).size() < 24, "the others are thinned out"); ok(not there.call("Eden").has(5.0), "only that one")
	# somebody holds the name, and a place that cannot be written
	s = ended(); s.save_name = "Nod"; var other := Saves.new(); ok(other.claim("Nod before the flood"), "held"); ok(Saves.aside(s, "Nod before the flood") == "" and not Saves.exists("Nod before the flood") and Saves.exists("Nod before the flood 2"), "another game has it open: the next name"); other.release()
	var f := FileAccess.open(Saves.dir + "wall", FileAccess.WRITE); f.close(); var old := Saves.dir; Saves.dir += "wall/"; s.archive = func(world_name: String) -> String: return Saves.aside(s, world_name)
	pour(s); ok(s.parts.flood.phase == 0, "nowhere to write: no rain"); Saves.dir = old
	pour(s); ok(s.parts.flood.phase == 1, "there is room again"); OS.execute("rm", ["-rf", ProjectSettings.globalize_path(Saves.dir)])

func test_flood_agree() -> void:
	var s := ended(); var heard := []; s.emit = func(m, d, _p = 0): if m == "toast": heard.append(d[0])
	pour(s, [0, 1]); ok(s.parts.flood.phase == 0 and "No rain: not everybody agreed" in heard, "one is against it"); pour(s, [0, -1]); ok(s.parts.votes.now() != null, "it waits"); run(s, 60); ok(s.parts.flood.phase == 0, "one said nothing"); pour(s, [-1, -1]); run(s, 60); ok(s.parts.flood.phase == 0, "nobody did")
	pour(s, [0, -1]); s.leave(2); run(s, 0.3); ok(s.parts.flood.phase == 1, "who left has no say")
	s = ended(); s.leave(2); pour(s, [0]); ok(s.parts.flood.phase == 1, "alone, one voice is enough")
	s = ended(); pour(s, [0, -1]); s.leave(1); s.leave(2); run(s, 61); ok(s.parts.flood.phase == 0, "nobody is there")
	# what is begun ends first
	s = ended(); heard = []; s.emit = func(m, d, _p = 0): if m == "toast": heard.append(d[0])
	s.parts.sabbath.begin(); pour(s); ok(s.parts.flood.phase == 0 and heard.back() == "Not on the day of rest", "day of rest"); s.parts.sabbath.finish(false); s.rules.plagues = true; s.parts.plagues.begin("darkness", true); pour(s); ok(s.parts.flood.phase == 0 and heard.back() == "Not during a raid or a plague", "a plague is announced"); s.parts.plagues.finish(false); s.rules.plagues = false
	s.start_raid(0); pour(s); ok(s.parts.flood.phase == 0 and heard.back() == "Not during a raid or a plague", "a raid"); s.raid = {}
	pour(s, [0, -1]); s.start_raid(0); run(s, 0.2); ok(s.parts.votes.of("rain") == null and s.parts.flood.phase == 0, "a raid takes the question back"); s.raid = {}; run(s, 7)
	pour(s, [0, -1]); s.parts.plagues.begin("darkness", true); s.request(2, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 0, "asked again when all have spoken"); s.parts.plagues.finish(false)
	s.players[1].dead = 5.0; s.request(1, "rain", []); s.players[1].dead = 0.0; s.players[1].vehicle = 99; s.request(1, "rain", []); s.players[1].vehicle = 0; ok(s.parts.votes.of("rain") == null, "neither fallen nor driving")
func test_flood_crew() -> void:
	var heard := []; var hear := func(world: Sim) -> void: heard.clear(); world.emit = func(m, d, p = 0): if m == "toast": heard.append([d[0], p])
	var s := served([["Abel", 40, 0], ["Eve", 30, 3]]); hear.call(s); pour(s, [0]); ok(s.parts.flood.phase == 0 and s.parts.votes.now() == null, "not without Eve"); ok(heard == [["Not without Eve: all must agree", 1]], "only who asks reads it: %s" % [heard])
	s.join(7, "Eve", "%016x" % 2); s.request(1, "rain", []); s.request(1, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.votes.now() != null and s.parts.flood.phase == 0, "now she is asked"); s.request(7, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 1, "and both have said yes")
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); s.join(7, "Eve", "%016x" % 2); hear.call(s); pour(s, [0, -1]); s.leave(7); run(s, 0.3); ok(s.parts.flood.phase == 0 and heard.any(func(q): return q[0].begins_with("Not without Eve")), "gone before she said a word: %s" % [heard])
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); s.join(7, "Eve", "%016x" % 2); pour(s, [-1, -1]); s.leave(7); s.join(8, "Eve", "%016x" % 2); s.request(1, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 0, "back, but she was not asked")
	for q in [[["Eve", 0.9, 1], true, "a guest of less than an hour"], [["Eve", 1, 1], false, "an hour is enough"], [["Eve", 900, 7.1], true, "not seen for a week"], [["Eve", 900, 6.9], false, "nearly a week"]]:
		s = served([["Abel", 40, 0], q[0]]); pour(s, [0]); ok((s.parts.flood.phase == 1) == q[1], q[2])
	s = served([["Abel", 40, 0], ["Eve", 9, 1], ["Seth", 9, 1], ["Enos", 9, 1]]); hear.call(s); pour(s, [0]); ok(heard[0][0].begins_with("Not without Eve, Seth and Enos:"), "three by name: %s" % [heard])
	s = served([["Abel", 40, 0], ["Eve", 9, 1], ["Seth", 9, 1], ["Enos", 9, 1], ["Cainan", 9, 1], ["Jared", 9, 1]]); hear.call(s); pour(s, [0]); ok(heard[0][0].begins_with("Not without Eve, Seth and 3 more:"), "a crowd is kept short: %s" % [heard])
	ok(not str([s.views.welcome(1), s.views.slow_state(), s.parts.flood.state()]).contains(s.players[1].id) and not str(s.views.welcome(1)).contains("Cainan"), "clients hear neither who counts nor when they came")
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); s.dedicated = false; pour(s, [0]); ok(s.parts.flood.phase == 1, "where somebody plays on the machine itself one voice is enough")
	# the crew has been away for over a week, and somebody comes who has never played there
	var NO := "Somebody who has played here for an hour must agree"
	for h in [0, 0.9]: s = served([["Lot", h, 0], ["Abel", 40, 8], ["Eve", 60, 9]]); hear.call(s); pour(s, [0]); ok(s.parts.flood.phase == 0 and s.parts.votes.now() == null and heard == [[NO, 1]], "a stranger of %s h: %s" % [h, heard])
	s.join(7, "Nobody"); pour(s, [0, 0]); ok(s.parts.flood.phase == 0, "nor two of them")
	s = served([["Lot", 0, 0], ["Abel", 40, 8]]); s.join(7, "Abel", "%016x" % 2); pour(s, [0, 0]); ok(s.parts.flood.phase == 1, "with one of the crew they may")
	s = served([["Lot", 0, 0], ["Abel", 40, 8]]); s.join(7, "Abel", "%016x" % 2); pour(s, [0, -1]); s.leave(7); run(s, 0.3); ok(s.parts.flood.phase == 0, "and not once he is gone again")
	s = served([["Abel", 40, 0], ["Eve", 60, 9]]); s.stays[s.players[1].id][1] -= 8 * 86400.0; pour(s, [0]); ok(s.parts.flood.phase == 1, "one who comes back after 8 days waits for nobody who is away for longer")
	s = served([["Abel", 0.5, 0], ["Eve", 0.9, 1]]); pour(s, [0]); ok(s.parts.flood.phase == 1, "nobody has the hour yet: whoever is there")
	# the same name on a new computer
	s = served([["Abel", 0, 0], ["Eve", 40, 2]]); s.folk[s.folk.keys()[1]] = ["Abel", "Abel"]; hear.call(s); pour(s, [0]); ok(heard == [["Not without Abel: all must agree. Abel played here on another PC", 1]], "nobody waits for himself: %s" % [heard])
	# a stranger who is there is asked like everybody
	s = served([["Abel", 40, 0]]); s.join(7, "Lot", "%016x" % 9); pour(s, [0, 1]); ok(s.parts.flood.phase == 0, "a guest may say no")
func test_flood_no() -> void:
	var s := ended(); var heard := []; s.emit = func(m, d, p = 0): heard.append([m, d, p])
	pour(s, [-1, 1]); s.leave(2); s.join(9, "B"); s.request(1, "vote", ["rain", 0]); s.request(9, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 0 and s.parts.votes.now() == null, "her no stays when she goes, and when she is back"); ok(told_(heard, "vote_end").back()[1][2].has(["B", 1]), "and is told: %s" % [told_(heard, "vote_end")])
	s = ended(); pour(s, [-1, 1]); s.request(2, "vote", ["rain", 0]); s.request(1, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 1, "who is still there may think again")
	# who asks, and how often
	s = ended(); heard.clear(); s.emit = func(m, d, p = 0): heard.append([m, d, p])
	pour(s, [0, 1]); ok(told_(heard, "vote")[0][1][1] == "A asks: shall the rain come?", "who it is: %s" % [told_(heard, "vote")]); run(s, 7); heard.clear(); s.players[2].pos = s.players[1].pos; s.request(2, "rain", []); ok(s.parts.votes.now() == null and told_(heard, "toast") == [["toast", ["You can ask again in 5 minutes", "info"], 2]], "%s" % [heard])
	run(s, Data.FLOOD.pause - 60.0); heard.clear(); s.request(1, "rain", []); ok(toasts_(heard) == ["You can ask again in a minute"], "%s" % [heard]); run(s, 60); s.request(1, "rain", []); ok(s.parts.votes.now() != null, "five minutes later")
func test_flood_told() -> void:
	var s := ended(); var heard := []; s.emit = func(m, d, p = 0): if m == "toast": heard.append([d[0], p])
	s.archive = func(_n: String) -> String: s.kept_as = "Eden before the flood 2"; return ""
	pour(s); ok(heard.has(["The old garden is kept as \"Eden before the flood 2\"", 1]) and heard.has(["A keeps the old garden as \"Eden before the flood 2\"", 2]), "each reads where it is: %s" % [heard])
	s = served([["Abel", 40, 0]]); s.join(2, "B"); heard.clear(); s.emit = func(m, d, p = 0): if m == "toast": heard.append([d[0], p])
	s.archive = func(_n: String) -> String: s.kept_as = "Eden before the flood"; return ""
	pour(s); ok(s.parts.flood.phase == 1 and heard.has(["The server keeps the old garden as \"Eden before the flood\"", 0]), "on a server: %s" % [heard])
	s = ended(); heard.clear(); s.emit = func(m, d, p = 0): if m == "toast": heard.append([d[0], p])
	pour(s); ok(s.parts.flood.phase == 1 and not heard.any(func(q): return "old garden" in q[0]), "nothing was kept, nothing is said")
func test_flood_place() -> void:
	var s := ended(); s.parts.fruit.uproot(); var f: Flood = s.parts.flood; var at := f.table(); var t := Vector2i((at / Data.TILE).floor()); s.fac.add("crate", t, 0); ok(f.table() == at, "it stays where it stood: %s" % f.table()); ok(reopened(s).parts.flood.table() == at, "also when it is opened again")
	var d := {table = "x"}; f.take(d); ok(f.table().is_finite(), "strange"); s = ended(); ok(s.parts.flood.keep() == {}, "beside a tree there is nothing to keep")
func test_gift_port() -> void:
	var s := sim(); s.join(1, "A"); for k in Data.ITEMS: s.storage[k] = 100
	var b := s.fac.add("port", Vector2i(30, 30), 0); s.fac.present(b); var had: Dictionary = s.storage.duplicate(); s.request(1, "recipe", [b.id, "200"]); ok(Factory.given(b) and Factory.keeps(b) == 200, "it leaves 200 and is a gift: " + b.recipe); s.request(1, "filter", [b.id, "gear"]); ok(Factory.given(b) and Factory.keeps(b) == 200 and b.filter == "gear", "of gears")
	var u := reopened(s); var c: Factory.B = u.fac.all[b.id]; ok(Factory.given(c) and Factory.keeps(c) == 200, "opened again"); ok(Pattern.take(s.fac, Rect2i(30, 30, b.size, b.size)).rows[0].slice(4) == ["200", "gear"], "a tablet knows how much, and no gift"); s.request(1, "remove", [b.id]); ok(s.gifts.get("port", 0) == 1 and s.storage == had, "taken down it is a gift again: %s" % [s.gifts])
	b = s.fac.add("port", Vector2i(30, 30), 0); s.fac.present(b); ok(Factory.keeps(b) == Data.PORT_KEEP[1] and Factory.keeps(reopened(s).fac.all[b.id]) == Data.PORT_KEEP[1], "nobody chose: what every port leaves"); b = s.fac.add("port", Vector2i(36, 30), 0); s.request(1, "recipe", [b.id, "0"]); ok(b.recipe == "0" and Factory.keeps(b) == 0 and not Factory.given(b), "any other as before")

func test_flood_water() -> void:
	ok(Data.flood_level(0.0, -1.4) == -1.4, "the river's own height"); for q in [[480.0, 3.5], [840.0, 5.0], [1080.0, 8.0], [1200.0, 84.0], [9999.0, 84.0], [-5.0, -1.4]]: ok(is_equal_approx(Data.flood_level(q[0], -1.4), q[1]), "%.0f s: %.2f" % [q[0], Data.flood_level(q[0], -1.4)])
	var up := true; for i in 1200: up = up and Data.flood_level(i + 1.0, -1.4) > Data.flood_level(i, -1.4) and Data.flood_level(i + 1.0, 4.0) >= Data.flood_level(i, 4.0) and Data.flood_level(i, 4.0) >= 4.0
	ok(up, "it only rises, and never lies under the river")
	for i in range(1, 13):
		var a := Terrain.new(i).nat.heights_bytes().to_float32_array(); var out := 0; for y in range(67, 958): for x in range(67, 958): out += int(a[y * 1025 + x] >= 84.0)   # inside the cliffs that shut the garden in: those are the shore
		ok(out <= 60, "seed %d: %d places of 794 thousand stand out of the water at its highest" % [i, out])
	var s := rains(); var f: Flood = s.parts.flood; var fac := s.fac; ok(is_equal_approx(f.level(), Data.flood_level(f.t, s.terrain.level)), "level")
	var spot := Vector2i.MAX; for x in range(-40, 40): for y in range(-40, 40): if spot == Vector2i.MAX and fac.can_place("smelter", Vector2i(x, y)) == "" and fac.can_place("crate", Vector2i(x + 3, y)) == "" and absf(fac.base_y("smelter", Vector2i(x, y)) - 5.0) < 0.05: spot = Vector2i(x, y)
	fac.add("generator", Vector2i(0, 0) + spot + Vector2i(0, 4), 0); var b := fac.add("smelter", spot, 0); fac.set_recipe(b, "plate"); var shaft := fac.add("floor", Vector2i(60, 0), 0); var fire: Factory.B = fac.of("generator")[0]
	var feed := func() -> int: b.inv = {ore_fe = 100}; b.out = {}; fire.inv = {fuel = 50}; var was: int = fac.made.get("plate", 0); run(s, 20); return fac.made.get("plate", 0) - was
	later(s, 800.0); ok(feed.call() > 3, "dry at 800 s"); ok(s.fac.can_place("crate", spot + Vector2i(3, 0)) == "", "and one may build there")
	var sec := 840.0; while Data.flood_level(sec, -1.4) <= 5.45: sec += 1.0
	later(s, sec); run(s, 5); ok(f.level() > 5.4 and fac.pace(b.id) == 0.0, "under water at %.2f" % f.level()); ok(feed.call() == 0, "it stands still"); ok(fire.inv.get("fuel", 0) == 50, "and nothing burns: %d" % fire.inv.get("fuel", 0))
	ok(fac.can_place("crate", spot + Vector2i(3, 0)) == "The water is over it", "nobody builds there: " + fac.can_place("crate", spot + Vector2i(3, 0))); ok(not fac.hindered.has(shaft.id), "floors do not care")
	ok(fac.water == f.level(), "the works know the level")
	var late := fac.add("smelter", spot + Vector2i(-4, 0), 0); run(s, 1.2); ok(fac.pace(late.id) == 0.0, "nor does what came later go")
	var high := Vector2i.MAX; for x in range(-60, 60): for y in range(-60, 60): if high == Vector2i.MAX and fac.can_place("smelter", Vector2i(x, y)) == "" and fac.base_y("smelter", Vector2i(x, y)) > f.level() + 1.0: high = Vector2i(x, y)
	fac.move([late], [[high, 0, late.filter]]); run(s, 1.2); ok(fac.pace(late.id) == 1.0, "carried uphill it works"); fac.move([late], [[spot + Vector2i(-4, 0), 0, late.filter]]); run(s, 1.2); ok(fac.pace(late.id) == 0.0, "and back below it does not")

func test_ark_ground() -> void:
	for i in range(1, 13):
		var world := Sim.new(i); Stage.rich(world, 9, false); Stage.home(world); Stage.base(world); world.join(1, "A"); world.parts.fruit.plant(); world.finished = true; world.rules.plagues = false; world.raid_t = 1e9; var had := world.fac.all.size(); pour(world, [0]); var ark: Flood = world.parts.flood; ok(ark.phase == 1, "seed %d: it rains" % i)
		if ark.phase != 1: continue
		var g := ark.ground(); ok(g.size.x * g.size.y == 140 and (g.size == Vector2i(20, 7) or g.size == Vector2i(7, 20)), "140 tiles"); var bad := 0; var lo := INF; var hi := -INF; var hatches := {}
		for y in range(g.position.y, g.end.y): for x in range(g.position.x, g.end.x):
			var t := Vector2i(x, y); var c := (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE; var h := world.terrain.height(c.x, c.y); lo = minf(lo, h); hi = maxf(hi, h); var b := world.fac.at(t); if b and b.type == "hatch": hatches[b.id] = b; b = null
			if not world.terrain.is_rock(c.x, c.y) or b or world.fac.piece(t, 0) or world.fac.piece(t, 1) or world.fac.piece(t, 2) or world.fac.piece(t, 3) or not world.fac.kept(c): bad += 1
		ok(bad == 0 and hi - lo <= 0.4, "seed %d: %d tiles are wrong, %.2f m" % [i, bad, hi - lo]); ok(hatches.size() == 2 and world.fac.all.size() == had + 2, "a hatch on each side, and nothing was torn down")
		var e: Sim.Ent = world.ents.get(ark.ark); ok(e != null and e.kind == "ark" and e.pos == ark.at and Rect2(g.position, g.size).get_center() * 2.0 == ark.at, "it lies on it"); ok((e.yaw == 0.0) == (g.size.y == 20), "bow along its length")
		for b: Factory.B in hatches.values():
			var out := false; for d: Vector2i in Factory.DIRS: out = out or not g.has_point(b.pos + d * (2 if d.x + d.y > 0 else 1))
			ok(out, "a stream reaches it from outside")
	# no room anywhere: what stands in the way is taken down and paid back, goods and all
	var s := ended(); s.storage = {plate = 5}; var f: Flood = s.parts.flood; for x in range(-58, 58, 2): for y in range(-58, 58, 2): if s.fac.can_place("crate", Vector2i(x, y)) == "": var b := s.fac.add("crate", Vector2i(x, y), 0); b.inv = {gear = 3}
	s.construction.recount(); var count: int = s.fac.count.crate; f._far = 110.0; pour(s); ok(f.phase == 1 and f.at.length() < 113.0, "it finds a place"); var gone: int = count - s.fac.count.crate; ok(gone > 0 and gone <= 48, "%d chests made room" % gone); ok(s.storage.plate == 5 + gone * 20 and s.storage.get("gear", 0) == gone * 3, "paid back in full: %s" % s.storage); ok(s.fac.count.hub == 1, "never the temple")
	s = ended(); f = s.parts.flood; s.fac.keep_out.append([Vector2.ZERO, 3000.0]); var least := INF; for i in 3: var t := Time.get_ticks_usec(); ok(f._keel().is_empty(), "nowhere"); least = minf(least, (Time.get_ticks_usec() - t) / 1000.0)
	ok(least < 200.0, "and that is soon known: %.0f ms" % least)

func test_ark_goods() -> void:
	var s := rains(); var f: Flood = s.parts.flood; var p := beside(s, 1); s.storage = {plate = 5000, frame = 5000, glass = 5000, motor = 5000, canned = 5000, core = 5000, elixir = 5000, gear = 50}
	ok(f.storeys() == [false, false, false] and f.room() == 3, "a raft for three"); s.request(1, "ark_give", ["plate", 1999]); s.request(1, "ark_give", ["frame", 400]); ok(not f.storeys()[0] and s.storage.plate == 3001 and s.storage.frame == 4600, "one plate is missing"); s.request(1, "ark_give", ["plate", 1]); ok(f.storeys()[0] and f.room() == 6, "the first stands, room for %d" % f.room())
	s.request(1, "ark_give", ["plate", 10]); ok(s.storage.plate == 3000, "it takes no more than it needs")
	for q in [["glass", 1000], ["motor", 300]]: s.request(1, "ark_give", q)
	ok(f.room() == 7, "two"); for q in [["canned", 400], ["core", 100], ["elixir", 20]]: s.request(1, "ark_give", q)
	ok(f.room() == 8 and f.storeys() == [true, true, true], "all"); f.have = {glass = 1000, motor = 300, canned = 400, core = 100, elixir = 20}; ok(f.room() == 3 and f.storeys() == [false, true, true], "without the first it is a raft")
	f.have = {}; s.storage.plate = 2500; s.request(1, "ark_give", ["plate", 2500]); ok(f.have.plate == 2000 and s.storage.plate == 500, "exactly 2000 of 2500"); f.have = {}; s.request(1, "ark_give", ["plate", 800]); ok(f.have.plate == 500 and s.storage.plate == 0, "what the stores have")
	for a: Array in [["gear", 5], ["plate", -5], ["plate", 0], ["nothing", 5], [], ["frame"], [5, "x"], ["frame", 2.5]]: s.request(1, "ark_give", a)
	ok(f.have == {plate = 500} and s.storage.gear == 50, "nothing else: %s" % f.have); p.pos = s.terrain.at(f.at + (s.home() - f.at).normalized() * 60.0); s.request(1, "ark_give", ["frame", 5]); ok(not f.have.has("frame"), "not from afar"); s.request(1, "ark_in", []); ok(p.on == 0, "nor on board"); beside(s, 1); s.request(1, "ark_in", []); s.request(1, "ark_give", ["frame", 5]); ok(aboard(s, p) and f.have.frame == 5, "from on board, too")
	# by stream
	s = rains(); f = s.parts.flood; var h: Factory.B = s.fac.of("hatch")[0]; var g := f.ground(); var c := h.center(); var out := ((c - f.at) * Vector2(1, 1)); out = Vector2(signf(out.x), 0) if absf(out.x) > absf(out.y) else Vector2(0, signf(out.y)); var d := Vector2i(out); var from := h.pos + Vector2i(maxi(d.x, 0), maxi(d.y, 0)) + d; ok(not g.has_point(from), "outside")
	var chest := s.fac.add("crate", from + d * 6 - Vector2i(maxi(-d.x, 0), maxi(-d.y, 0)), 0) if s.fac.at(from + d * 6) == null else null; ok(chest != null, "chest"); for i in 6: s.fac.add("belt1", from + d * i, Factory.DIRS.find(-d))
	chest.inv = {plate = 30}; run(s, 40); ok(f.have.get("plate", 0) == 30 and h.inv.is_empty(), "30 plates came by stream: %s, %s" % [f.have, h.inv]); chest.inv = {gear = 140}; run(s, 120); ok(not f.have.has("gear") and h.inv.get("gear", 0) == 100, "gears fill the hatch: %s" % h.inv)
	var on_way := 0; for i in 6: on_way += int(s.fac.at(from + d * i).item == "gear")
	ok(on_way >= 5 and h.inv.gear + on_way + chest.inv.get("gear", 0) == 140, "and wait on the stream, none is lost"); f.have.plate = 1995; h.inv = {plate = 20}; run(s, 1.2); ok(f.have.plate == 2000 and h.inv.plate == 15, "what is too much stays in it")
	# nobody takes it down or builds one
	var count: int = s.fac.count.hatch; s.request(1, "remove", [h.id]); s.construction.hurt(h, 1e6); ok(s.fac.count.hatch == count, "it stays"); s.request(1, "build", ["hatch", from + d * 9, 0]); ok(s.fac.count.hatch == count, "and there are two")

func test_flood_shut() -> void:
	for how in ["some", "none"]:
		var world := rains(); var part_: Flood = world.parts.flood; var first := beside(world, 1); var pilgrim: Sim.P = world.players[2]; var heard := []; world.emit = func(m, row, _p = 0): if m == "toast": heard.append(row[0])
		if how == "some": world.request(1, "ark_in", []); ok(aboard(world, first) and first.seat == 0, "a seat")
		var h := world.spawn("harvester", Data.erg_center(0)); h.hp = 100; h.maxhp = 100; pilgrim.pos = world.terrain.at(h.pos); world.request(2, "enter", [h.id]); ok(pilgrim.vehicle == h.id, "far off at the wheel"); part_.t = 1199.5; run(world, 1)
		ok(part_.phase == 2 and aboard(world, first) and aboard(world, pilgrim) and first.seat != pilgrim.seat and pilgrim.vehicle == 0 and h.driver == 0, "%s: both are in, phase %d" % [how, part_.phase]); ok("B was drawn out of the water" in heard and ("A was drawn out of the water" in heard) == (how == "none"), "told: %s" % [heard])
		world.request(1, "ark_out", []); ok(aboard(world, first), "the door is shut"); run(world, 40); ok(part_.phase == 3, "light: %d" % part_.phase); run(world, 31); ok(part_.phase == 4, "land"); run(world, 20); ok(part_.phase == 4 and aboard(world, first) and aboard(world, pilgrim), "and they stay aboard")
	var s := rains(); var f: Flood = s.parts.flood; var a := beside(s, 1); var b := beside(s, 2); later(s, 300.0); s.request(1, "ark_in", []); s.request(1, "ark_ready", [true]); s.request(2, "ark_ready", [true]); run(s, 0.5); ok(f.phase == 1 and f.ready.keys() == [1], "only aboard, and all of them"); s.request(2, "ark_in", []); run(s, 0.5); ok(f.phase == 1, "one is not ready")
	s.request(1, "ark_out", []); ok(not f.ready.has(1) and a.on == 0 and f.gap(a.p2()) < 6.0 and s.fac.at(Factory.tile(a.pos)) == null, "stepping off takes the word back"); s.request(2, "ark_ready", [true]); s.request(1, "ark_in", []); run(s, 0.5); ok(f.phase == 1 and aboard(s, a), "he has to say so again"); s.request(1, "ark_ready", [true]); s.request(1, "ark_ready", [false]); run(s, 0.3); ok(f.phase == 1, "or not"); s.request(1, "ark_ready", [true]); run(s, 0.3); ok(f.phase == 2, "all are ready: it shuts")
	var c := s.join(3, "C"); ok(aboard(s, c), "who comes late is aboard"); s.leave(1); run(s, 1); var d := s.join(4, "D"); ok(aboard(s, d) and d.seat == 0, "in the free place")
	# whoever has fallen, is carried, was sold or rides
	s = rains(); f = s.parts.flood; a = beside(s, 1); b = beside(s, 2); c = s.join(3, "C"); d = s.join(4, "D"); d.pack = {gear = 3}; s.harm.kill_player(d); ok(d.dead > 0.0, "D lies"); s.seats.hold(b, -1, 0); s.parts.carry.gone[3] = s.time + 99.0; var w := s.spawn("worm", s.terrain.outposts[1]); w.state = "ride"; w.hp = 9; w.maxhp = 9
	s.seats.let_go(c); var e := s.join(5, "E"); w.driver = 5; e.worm = w.id; f.t = 1199.9; run(s, 0.5); ok(f.phase == 2 and s.players.values().all(func(p): return aboard(s, p) and p.dead == 0.0 and p.worm == 0), "all five are in"); ok(d.pack == {gear = 3} and s.parts.lazarus.bodies.is_empty() and s.parts.carry.gone.is_empty(), "nobody lies or falls any more, and the pack is there"); var seats := {}; for p: Sim.P in s.players.values(): seats[p.seat] = true
	ok(seats.size() == 5, "each has a place"); s.harm.hurt_player(d, 999.0, d.p2()); ok(d.hp > 0.0 and d.dead == 0.0, "and nothing hurts them")
	# the clock waits for nobody but is not alone
	s = rains(); f = s.parts.flood; s.leave(1); s.leave(2); var t := f.t; run(s, 30); ok(f.t == t, "while nobody is there it waits"); s.join(1, "A"); f.pace = 60.0; run(s, 21); ok(f.phase >= 2, "a faster clock for tests")

## When the water stands that high.
func tide(y: float) -> float:
	var t := 0.0; while Data.flood_level(t, -1.4) < y: t += 0.25
	return t
## The Behemoth, at rest there.
func hull_(s: Sim, at: Vector2) -> Sim.Ent: var e := s.spawn("harvester", at, "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.quiet = 1e9; e.to = at; e.state = "idle"; return e
func on_hull(s: Sim, p: Sim.P, e: Sim.Ent, q := Vector3(0, Deck.Y, 4)) -> void: p.deck = q; ok(s.seats.hold(p, e.id, Sim.WALKS), "up there")
## Machines and giants stand still in more than a man's depth.
func test_flood_stall() -> void:
	for sub in ["", "behemoth", "leviathan"]:
		var s := rains(); var at := Vector2.INF; var low := 0.5; for i in 400: var q := Data.erg_center(i % 5) + Vector2.from_angle(i * 2.4) * sqrt(i) * 5.0; var h := s.terrain.height(q.x, q.y); if h > -0.5 and h < 1.5 and not s.terrain.is_rock(q.x, q.y) and not at.is_finite(): at = q; low = h
		ok(at.is_finite(), "low ground"); var e := s.spawn("harvester", at, sub); e.maxhp = 5200.0; e.hp = 5200.0; e.quiet = 1e9; var go := func(deep: float) -> float: s.parts.flood.t = tide(low + deep); run(s, 0.1); e.pos = at; e.yaw = 0.0; e.auto = true; e.state = "go"; e.target = at + Vector2(0, -80); run(s, 1.0); return e.pos.distance_to(at)
		ok(go.call(1.2) > 1.0, sub + " wades"); ok(s.mod("harvesters") == 1.0 and go.call(1.7) == 0.0 and not e.dig, sub + " stands in deep water")
## Whoever sits or walks on what somebody drives is let go where the water reaches them, and nobody gets up there again.
func test_flood_seats() -> void:
	var s := rains(); var f: Flood = s.parts.flood; for i in range(3, 9): s.join(i, "CDEFGH"[i - 3])
	var e := hull_(s, Data.erg_center(0)); var v: Village = s.parts.village; var p := s.players; for i in [1, 2, 3]: on_hull(s, p[i], e, Vector3(0, Deck.Y, 4 + i)); s.seats.let_go(p[4]); s.seats.hold(p[4], -1, 1)
	s.harm.kill_player(p[3]); var car := s.spawn("harvester", Data.erg_center(1)); car.hp = 600.0; car.maxhp = 600.0; car.driver = 5; p[5].vehicle = car.id; p[5].steer = Vector3(car.pos.x, 0, car.pos.y); s.seats.hold(p[6], car.id, 0)
	var ent := s.spawn("thopter", Data.erg_center(2)); ent.y = 95.0; ent.driver = 7; p[7].vehicle = ent.id; p[7].steer = Vector3(ent.pos.x, 95.0, ent.pos.y); s.seats.hold(p[8], ent.id, 0); var sits := s.terrain.height(car.pos.x, car.pos.y) + 1.5; var deck_: float = v.world(p[1], p[1].deck).y
	f.t = tide(sits - 0.2); run(s, 0.2); ok(p[6].on == car.id, "in a seat while it is dry"); f.t = tide(sits + 0.1); run(s, 0.2); ok(p[6].on == 0 and SimCrawlers.gap(car.kind, car.sub, car.pos, car.yaw, p[6].p2()) < 6.0, "let go beside it when the water is there"); s.seats.let_go(p[6]); ok(not s.seats.hold(p[6], car.id, 0) and p[6].on == 0, "nor back into it"); s.request(6, "along", [car.id, 0]); ok(p[6].on == 0, "nor when asked")
	f.t = tide(deck_ + 1.0); run(s, 0.2); ok(p[1].on == e.id and p[2].on == e.id and p[3].on == e.id, "on the deck one wades"); var was: Vector2 = p[1].p2(); f.t = tide(deck_ + 1.4); run(s, 0.2)
	ok(p[1].on == 0 and p[2].on == 0 and p[3].on == 0 and p[3].dead > 0.0, "then it lets go of them, of the fallen too"); ok(p[4].on == -1, "whoever is carried stays on that shoulder"); ok(p[1].p2().distance_to(was) < 0.5 and absf(p[1].pos.y - deck_) < 0.4, "where they stood: %s, deck %.1f" % [p[1].pos, deck_])
	s.request(1, "deck_on", [e.id, Vector3(0, Deck.Y, 5)]); ok(p[1].on == 0, "nobody gets up there again"); var b := v.deck.put("bed", Vector2i(3, 3), 0); s.beds.B = -b.id; v._wake(p[2]); ok(p[2].on == 0, "nor wakes there"); ok(p[8].on == ent.id, "high in the air one still sits")
	# who still sits somewhere when the door shuts, and who comes later
	e.lift = 0.5; e.to = e.pos; e.span = 1e9; var up := s.spawn("airlifter", e.pos); up.y = 150.0; up.hopper = e.id; up.driver = 99; on_hull(s, p[2], e); s.seats.let_go(p[4]); s.seats.hold(p[4], -2, 0); f.t = 1199.99; run(s, 0.3); var seats := {}; for q: Sim.P in p.values(): seats[q.seat] = true
	ok(f.phase == 2 and p.values().all(func(q): return aboard(s, q) and q.dead <= 0.0 and q.vehicle == 0) and seats.size() == 8 and seats.keys().max() == 7, "a seat in the ark for each: %s" % [seats.keys()])
	s.leave(2); run(s, 0.2); var late := s.join(2, "B"); run(s, 0.3); ok(aboard(s, late), "whoever has a bed up there wakes in the ark")
## The cherub or a lift of its own holds a giant high over the water, and whoever sits on it with it.
func test_flood_seat_up() -> void:
	for sub in ["behemoth", "leviathan"]:
		var s := rains(); var f: Flood = s.parts.flood; var e := s.spawn("harvester", Data.erg_center(1), sub); e.maxhp = 5200.0; e.hp = 5200.0; e.quiet = 1e9; e.to = e.pos; e.from = e.pos; e.span = 1e9; var low := s.terrain.height(e.pos.x, e.pos.y); f.t = tide(low + 3.0); s.parts.flood.tick(0.0)
		ok(not s.seats.hold(s.players[2], e.id, 0), sub + ": on the ground its seat is under water"); e.lift = 0.5; ok(s.seats.hold(s.players[2], e.id, 0), sub + ": in the air it is dry"); run(s, 0.3); ok(s.players[2].on == e.id and s.players[2].pos.y > low + 40.0, "and stays so, up there: %.0f m over the ground" % (s.players[2].pos.y - low))
		var up := s.spawn("airlifter", e.pos); up.y = 150.0; up.hopper = e.id; up.driver = 99; run(s, 0.3); ok(s.players[2].on == e.id and s.players[2].pos.y > 140.0, sub + ": beneath the cherub too, at %.0f m" % s.players[2].pos.y)
## Once the door is shut the world is saved: what was loaded is not done twice.
func test_flood_due() -> void:
	var s := rains(); ok(not s.due, "nothing to hurry for"); s.parts.flood.t = 1199.99; run(s, 0.3); ok(s.parts.flood.phase == 2 and s.due, "the door is shut")
## Whoever comes gets a place of their own, whatever number their line has, whatever stands there, and also when all come at once.
func test_arrivals() -> void:
	var apart := func(s: Sim) -> float:
		var l := s.players.values().map(func(p): return p.p2()); var d := INF; for i in l.size(): for j in i: d = minf(d, l[i].distance_to(l[j]))
		return d
	for built in ["nothing", "a shack", "a few things"]:
		var s := sim(); if built != "nothing": s.fac.add("shack", Vector2i(-2, -2), 0)
		var r := RandomNumberGenerator.new(); r.seed = 3; if built == "a few things": for i in 60: var at := Vector2i(r.randi_range(-11, 10), r.randi_range(-11, 10)); if s.fac.can_place("crate", at) == "": s.fac.add("crate", at, 0)
		for i in 8: s.join(1 + i * 8, "P%d" % i)
		ok(apart.call(s) > 0.9, "%s: %.2f m apart" % [built, apart.call(s)]); ok(s.players.values().all(func(p): return not s.fac.kept(p.p2()) and s.building_at(p.p2()) == null), "%s: in the open" % built)
		var free: Vector3 = s.players[17].pos; s.leave(17); ok(s.join(800, "Late").pos == free, "%s: whoever comes next gets the place that is free" % built); ok(s.players[9].pos == s.roster.arrival(9), "%s: and everybody keeps theirs" % built)
		var world := Sim.new(6, 0, 2); for p: Sim.P in s.players.values(): world.join(p.peer, p.name, "", p)
		ok(world.players.size() == 8 and apart.call(world) > 0.9, "%s: ashore together, %.2f m apart" % [built, apart.call(world)])
## Where fewer places are free than people come, whoever has none gets the nearest free ground: nobody stands inside of a building or a tree.
func test_arrivals_full() -> void:
	for left in [0, 1, 3, 7]:
		for hub in [false, true]:
			var s := sim(); s.fac.count.hub = int(hub); var r := 16.0 if hub else 10.0
			var out := Data.erg_center(0).angle(); var open := []
			for i in 57:
				@warning_ignore("integer_division")
				var q := s.home() + Vector2.from_angle(out + (i + 1) / 2 * (0.11 if i % 2 else -0.11)) * r; if s.fac.kept(q) or s.building_at(q) != null: continue
				var at := Vector2i((q * 0.5).floor()); if at in open: continue
				if open.size() < left: open.append(at)
				else: s.fac.add("crate", at, 0)
			for i in 8: s.join(1 + i * 8, "P%d" % i)
			var bad := s.players.values().filter(func(p): return s.building_at(p.p2()) != null); ok(s.fac.of("crate").size() > 10 and bad.is_empty(), "%d places free, %s: %d of 8 stand in a building" % [left, "a hub" if hub else "no hub", bad.size()])
			var far: float = s.players.values().map(func(p): return absf(p.p2().distance_to(s.home()) - r)).max(); ok(far < 10.0, "near the others: %.1f m" % far); ok(s.players.values().all(func(p): return absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z) - 1.0) < 0.01), "on the ground")
## The deck stays with the old world: its pieces, its beds and its chests.
func test_flood_deck_stays() -> void:
	var s := rains(); var f: Flood = s.parts.flood; var e := hull_(s, Data.erg_center(0)); var d: Deck = s.parts.village.deck; ok(s.parts.village.cargo().is_empty(), "nothing of it is offered"); var had := f._offer().size()
	var c := d.put("crate", Vector2i(5, 5), 0); c.data.chest = {plate = 300, gear = 40}; s.beds.A = -d.put("bed", Vector2i(3, 3), 0).id; d.put("rack", Vector2i(2, 2), 0); var count := d.pieces(); ok(count == 3 and f._offer().size() == had, "whatever stands there")
	f._clear(Rect2i(-2, -2, 24, 24)); ok(d.pieces() == count and c.data.chest == {plate = 300, gear = 40}, "clearing the ground leaves it alone"); f.chosen = "first"; var q := f.heir(); ok(q.parts.village.keep().is_empty() and q.beds.is_empty() and q.crawlers.giants().is_empty() and q.storage == Sim.new(q.seed, s.crew).storage, "the next garden has none of it: %s %s %s" % [q.parts.village.keep(), q.beds, q.storage]); ok(e.hp > 0.0 and s.parts.village.keep().rows.size() == count, "and the old one keeps it")
## The keel is laid elsewhere than under a deck, even where that is the only free ground and everything else has to make room.
func test_flood_deck_keel() -> void:
	for full in [false, true]:
		var s := ended(); var f: Flood = s.parts.flood; var below := func(k: Array, h: Vector2) -> bool: return Rect2(Flood.tiles(k[0], k[1])).intersects(Rect2(h / Data.TILE - Vector2.ONE * 4.0, Vector2.ONE * 8.0))
		if full: for x in range(-62, 62, 3): for y in range(-62, 62, 3): if s.fac.can_place("crate", Vector2i(x, y)) == "": s.fac.add("rack", Vector2i(x, y), 0)   # dearer to clear than anything
		if full: f._far = 110.0
		var a := f._keel(); ok(not a.is_empty(), "a place"); if a.is_empty(): continue
		if full: f._clear(Flood.tiles(a[0], a[1])); ok(f._keel() == a, "the free one")
		var e := hull_(s, a[0]); var b := f._keel(); ok(not b.is_empty() and not below.call(b, e.pos), "%s: not under it: %s, %s" % ["full" if full else "wide", a, b])
		e.to = b[0]; e.lift = 0.5; e.pos = Vector2(0, 600); var c := f._keel(); ok(not c.is_empty() and not below.call(c, e.to), "nor where one comes down")

## From the first drop on the pilgrims follow nobody, and nothing makes anybody dearer to them.
func test_flood_multitude() -> void:
	var s := ended(); s.parts.land.fix(1.0); shrines(s, 3); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; run(s, 1.2); pour(s, [1, 1]); a.pos = s.terrain.at(m.shrines[0]); m.love = {A = 60.0}; run(s, 1.7); ok(m.lead == 1 and m.followers() > 0, "they follow while it is dry"); var out: Flood = s.parts.flood
	ok(out.phase == 0, "no rain yet"); out._begin(out._keel(), "A"); run(s, 1.2); ok(out.phase == 1 and m.lead == 0 and m.from.is_empty(), "and nobody once it rains"); a.pos = s.terrain.at(m.shrines[0]); m._rest = 0.0; run(s, 12.0); ok(m.lead == 0 and m.best == "A", "nor later")
	var was: float = m.love.A; m.praise("A", 30.0); m.praise("B", -20.0); s.happen("rank", "", [5]); s.happen("called", "B", ["A"]); ok(m.love == {A = was}, "nothing counts any more: %s" % m.love); ok(m.shrines.size() == 3 and s.pilgrims() == 30, "they are still there")
	out.chosen = "first"; var q := out.heir().parts.multitude as Multitude; ok(q.love.is_empty() and q.best == "" and q.lead == 0 and q.home == 0 and q.shrines.is_empty() and q._fed.is_empty() and q._own.is_empty() and q.behind == 0.0 and q.keep().is_empty(), "the next garden knows none of it")
## Ten of a living shrine have one place, and live at the cottage over there.
func test_cargo_pilgrims() -> void:
	var s := laden(); var f: Flood = s.parts.flood; s.parts.land.fix(1.0); shrines(s, 2); var ids: Array = s.fac.of("shrine").map(func(b): return str(b.id)); var rows: Array = s.parts.multitude.cargo(); ok(rows.map(func(r): return [r.kind, r.id, r.name, r.icon]) == ids.map(func(i): return ["pilgrim", i, "Ten pilgrims", "shrine"]), "one for each: %s" % [rows])
	for i in ids: s.request(1, "ark_load", ["multitude", i])
	ok(f.rows.size() == 2, "aboard"); s.parts.multitude.love = {A = 80.0}; f._look_over(); f.chosen = "first"; var count := f.heir()
	for i in 2:
		if i: count = reopened(count)
		ok(count.pilgrims() == 20 and count.parts.multitude.home == 20 and count.fac.of("shrine").is_empty(), "twenty without a shrine: %d" % count.pilgrims()); ok(count.parts.multitude.love.is_empty(), "who think nothing of anybody yet"); count.parts.multitude._gather(); ok(count.parts.multitude.shrines.size() == 2, "they are seen")
	s.request(1, "ark_unload", ["multitude", ids[0]]); ok(f.rows.size() == 1, "and out again"); s.parts.land.fix(0.0); s.parts.multitude._gather(); ok(s.parts.multitude.cargo().is_empty(), "nobody comes from a withered one")
## Those at the cottage have been aboard before. They may come along again like any other ten.
func test_cargo_pilgrims_again() -> void:
	var s := laden(); var f: Flood = s.parts.flood; s.parts.land.fix(1.0); shrines(s, 2); for b in s.fac.of("shrine"): s.request(1, "ark_load", ["multitude", str(b.id)])
	f._look_over(); f.chosen = "first"; var count := f.heir(); var g: Flood = count.parts.flood; count.join(1, "A"); g._begin(g._keel(), "A"); for q: Dictionary in Data.ARK.storeys: for k in q: g.have[k] = q[k]
	beside(count, 1); count.parts.land.fix(1.0); shrines(count, 1); var had: Array = count.parts.multitude.cargo().map(func(r): return r.id); ok(count.parts.multitude.home == 20 and had.size() == 3 and had.has("-1") and had.has("-2"), "two tens at the cottage and one at a shrine: %s" % [had])
	count.request(1, "ark_load", ["multitude", "-1"]); count.request(1, "ark_load", ["multitude", "-1"]); ok(g.rows.map(func(r): return r.id) == ["-1"], "once each: %s" % [g.rows]); ok(g._offer().filter(func(r): return r.kind == "pilgrim").size() == 2, "the others can still come")
	count.request(1, "ark_load", ["multitude", had.filter(func(i): return i.to_int() > 0)[0]]); g._look_over(); ok(g.rows.size() == 2, "both aboard: %s" % [g.rows]); g.chosen = "first"; var q := g.heir(); ok(q.parts.multitude.home == 20 and q.pilgrims() == 20, "twenty in the third garden: %d" % q.pilgrims())
## In the flood nobody eats, and it costs nothing.
func test_flood_feed() -> void:
	var s := ended(); s.parts.land.fix(1.0); var l := shrines(s, 1); var a: Sim.P = s.players[1]; run(s, 1.2); a.pos = s.terrain.at(l[0].center() + Vector2(0, -5.0)); s.storage.canned = 25; var f: Flood = s.parts.flood; f._begin(f._keel(), "A"); a.pos = s.terrain.at(l[0].center() + Vector2(0, -5.0))
	var heard := []; s.emit = func(what, d, to = 0): if what == "toast": heard.append([d[1], to])
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 25 and heard == [["bad", 1]] and s.parts.multitude._fed.is_empty(), "%s pots left, said: %s" % [s.storage.canned, heard])
## The water comes to their shrines: they go up from it, and nobody is ever seen standing deep in it.
func test_crowd_flood() -> void:
	var t := sim().terrain; var c := NativeCrowd.new(); c.setup(t.nat, 5, 1.5); c.water(t.level); var at := PackedVector2Array(); for i in 4000:
		var p := Vector2.from_angle(i * 2.4) * sqrt(i) * 6.0; var h := t.height(p.x, p.y); if h > 2.0 and h < 3.0 and range(at.size()).all(func(k): return at[k].distance_to(p) > 60.0): at.append(p)
		if at.size() == 6: break
	ok(at.size() == 6, "low ground"); c.gather(60, 60, at); var now := 100.0; var deep := 0; var seen := func() -> Array: return range(c.count()).filter(func(i): return c.stand(i).basis.y.y > 0.5)
	for k in 300: now += 0.1; c.step(0.1, now, Vector3.INF, 0.0, 0, PackedVector3Array())
	var mean := func() -> float: return range(60).reduce(func(x, i): var p := c.place(i); return x + t.height(p.x, p.z), 0.0) / 60.0
	ok(seen.call().size() == 60, "all there"); var before: float = mean.call(); var level := -1.0; var least := 60
	var rain := now; var rise := PackedVector2Array([Vector2(0, -1), Vector2(520, 12), Vector2(592, 84)])
	while level < 84.0:
		c.flood(level, rain, rise, Vector2.INF); for k in 20: now += 0.1; c.step(0.1, now, Vector3.INF, 0.0, 0, PackedVector3Array()); if k == 19: for i in seen.call(): var p := c.place(i); deep = maxi(deep, int((level - t.height(p.x, p.z)) * 100.0))
		if level < 0.5: least = mini(least, seen.call().size())
		if absf(level - 2.4) < 0.05: ok(mean.call() > before + 1.0, "they went up from it: %.1f m, before %.1f" % [mean.call(), before])
		level += 0.05 if level < 12.0 else 2.0
	ok(least >= 55, "far below their feet it is nothing to them: %d" % least); ok(deep <= 60, "nobody stands deeper than %d cm" % deep); ok(seen.call().is_empty(), "in the end nobody is seen")

func test_flood_calm() -> void:
	var s := ended(); s.raid_t = 5.0; s.threat = 99.0; s.contracts = [{house = 0, item = "plate", n = 9, pay = 5.0, left = 30.0, on = true}]; var wild := s.serpents.spawn_worm(Data.erg_center(0)); wild.state = "circle"; var h := s.spawn("harvester", Data.erg_center(0)); h.hp = 1000; h.maxhp = 1000; h.auto = true; h.state = "seek"; s.techs.autopilot = true
	s.rules.plagues = true; s.parts.plagues.wait = 400.0; s.parts.plagues._since = {1: -1e6, 2: -1e6}; s.days = 5; s.clock = 0.9; s.storm_t = 300.0; s.rogue_t = 400.0; pour(s); var f: Flood = s.parts.flood; ok(f.phase == 1 and not s.ents.has(wild.id) or wild.state == "leave", "wild ones go"); beside(s, 1); beside(s, 2)
	var heard := []; s.emit = func(m, d, _p = 0): if m == "toast": heard.append(d[0])
	var near := INF; var hunts := 0; var raids := 0; var seen := {}; var hurt := false; var asked := false; var moved := 0.0; var was := h.pos; var row := {}
	for i in 11980:
		s.tick(); raids += int(not s.raid.is_empty()); asked = asked or s.parts.votes.now() != null or not s.parts.plagues.now.is_empty(); if f.phase != 1: break
		if f.t < 470.0: was = h.pos
		else: moved = maxf(moved, h.pos.distance_to(was))
		for e: Sim.Ent in s.ents.values():
			if e.kind != "worm": continue
			if e.state != "roam": hunts += int(e != wild); continue
			seen[e.id] = seen.get(e.id, 0) + 1; near = minf(near, e.pos.distance_to(f.at)); s.fight.hurt_worm(e, 50.0, "A"); hurt = hurt or e.hp < e.maxhp; if not row.has(e.id): row[e.id] = [e.pos, f.t]
			row[e.id].resize(4); row[e.id][2] = e.pos; row[e.id][3] = f.t
	ok(raids == 0 and hunts == 0 and s.contracts.size() == 1 and s.contracts[0].left == 30.0, "no raid, %d hunting serpents, the contract waits" % hunts); ok(not asked and s.parts.plagues.now.is_empty() and s.parts.sabbath.phase == "" and not s.storming, "neither plague nor day of rest nor storm begins"); ok(seen.size() == 4 or seen.size() == 5, "%d swim past" % seen.size()); ok(near > 20.0 and near < 36.0, "%.1f m from it" % near); ok(not hurt, "nothing hurts them"); ok(moved < 60.0 and h.pos == s.ents[h.id].pos, "harvesters stand: %.1f m" % moved)
	for q in row.values(): var m: float = q[0].distance_to(q[2]); if m > 250.0: ok(m <= 301.0 and absf(m / (q[3] - q[1]) - 7.0) < 0.2, "%.0f m at %.1f m/s" % [m, m / (q[3] - q[1])])
	ok(s.mod("raids") == 0.0 and s.mod("serpents") == 0.0 and s.mod("contracts") == 0.0 and s.mod("harvesters") == 0.0, "mods"); ok(s.players[1].hp == Data.PLAYER_HP, "nobody was hurt"); s.request(1, "thump", [0]); ok(Sim.HUSH in heard, "no horn")
	s = rains(); ok(s.mod("harvesters") == 1.0, "they still work at first"); var r: Sim.P = s.players[2]; var w := s.spawn("worm", s.terrain.outposts[1] * 1.1); w.state = "ride"; w.hp = 9; w.maxhp = 9; w.driver = 2; r.worm = w.id; later(s, 470.0); ok(r.worm == w.id, "riding on"); later(s, 481.0); ok(r.worm == 0, "until the water is over the grass")

func test_flood_saved() -> void:
	for q: Array in [[1, 700.0], [1, 1100.0], [2, 20.0], [3, 10.0], [4, 1.0]]:
		var world := rains(); var part_: Flood = world.parts.flood; beside(world, 1); world.request(1, "ark_give", ["plate", 700]); world.request(1, "ark_in", []); later(world, 700.0); if q[0] > 1: part_.t = 1199.9; run(world, 0.3)
		part_.phase = q[0]; part_.t = q[1]; run(world, 0.3); var low := world.fac.hindered.size(); var hatch: Factory.B = world.fac.of("hatch")[0]; hatch.inv = {gear = 7}; var t := part_.t; var d: Dictionary = bytes_to_var(var_to_bytes(world.to_save())); ok(SimSaveCheck.sound(d), "sound"); var s2 := Sim.from_save(d); var g: Flood = s2.parts.flood
		ok(g.phase == q[0] and g.t == t and g.have == part_.have and g.at == part_.at and g.yaw == part_.yaw, "phase %d at %.1f: %d at %.1f, %s" % [q[0], t, g.phase, g.t, g.have]); ok(s2.ents.has(g.ark) and s2.ents[g.ark].kind == "ark" and s2.ents.values().filter(func(e): return e.kind == "ark").size() == 1 and s2.seats.held_by(g.ark).is_empty(), "the ark is there, its seats are free")
		ok(s2.fac.count.hatch == 2 and s2.fac.of("hatch").any(func(b): return b.inv.get("gear", 0) == 7), "two hatches, and what lay in them"); ok(s2.fac.kept(g.at) and s2.fac.keep_out.size() == world.fac.keep_out.size(), "its ground is kept once: %d" % s2.fac.keep_out.size()); ok(s2.fac.hindered.size() == low, "%d stand still, %d did" % [s2.fac.hindered.size(), low]); ok(s2.storage.plate == world.storage.plate, "goods")
		var p := s2.join(1, "A"); ok(aboard(s2, p) == (q[0] > 1), "back aboard once the door is shut"); run(s2, 0.2); g.pace = 40.0; run(s2, 60); ok(g.phase == 4 and aboard(s2, p), "and it goes on to the end: %d" % g.phase)
		ok(g.keep().phase == 4 and Sim.from_save(bytes_to_var(var_to_bytes(s2.to_save()))).fac.count.hatch == 2, "and again")
	var s := ended(); var f: Flood = s.parts.flood; ok(f.keep() == {}, "nothing to keep in a dry world"); s.fac.keep_out.clear(); f.take({phase = 9, have = 3, rows = [5]}); ok(f.phase == 0 and f.ark == 0 and s.fac.keep_out.is_empty(), "nonsense is no rain")
	for bad: Dictionary in [{phase = "1"}, {phase = 1, t = NAN}, {phase = -1}, {}]: f.take(bad); ok(f.phase == 0, "%s" % bad)
	f.take({phase = 1, t = 20.0}); ok(f.phase == 1 and f.ark > 0 and f.at.is_finite() and s.fac.count.hatch == 2, "without a place it finds one"); f.take({phase = 1, t = 20.0, at = f.at, yaw = f.yaw, have = {plate = 9999, gear = 5, frame = -3, glass = "x"}, rows = [5, {part = 3}, null]}); ok(f.have == {plate = 2000} and f.rows == [], "%s, %s" % [f.have, f.rows]); ok(s.ents.values().filter(func(e): return e.kind == "ark").size() == 1 and s.fac.count.hatch == 2, "one ark, whatever comes")
	f.take({}); ok(f.phase == 0 and f.ark == 0 and s.fac.count.hatch == 0 and s.fac.hindered.is_empty() and s.fac.can_place("crate", Vector2i(30, 30)) != "The water is over it", "and gone without a trace")
## The ark has landed: no more word for three seconds, whatever the pace, and then the next garden is there, once. Whoever goes over is who they were.
func test_landed() -> void:
	var s := rains(); var f: Flood = s.parts.flood; var a: Sim.P = s.players[1]; a.id = s.roster.folk_key("00000000000000aa"); a.seq = 41; a.out = true; a.guise = Look.any(3); s.folk[a.id] = ["A", "A"]; var heard := []; s.emit = func(m, d, _p = 0): heard.append([m, d])
	var c := s.join(3, "a", "00000000000000cc"); ok(c.name == "a 2", "a third"); f.t = 1199.9; run(s, 0.3); var shut := heard.filter(func(q): return q[0] == "ark_shut"); ok(f.phase == Flood.DARK and shut.size() == 1 and not s.hush, "the door is shut: %s" % [shut])
	ok(f.hello(a).next == shut[0][1][0] and not f.state().has("next"), "who comes later hears of the next garden, too"); ok(Terrain._cache.has(shut[0][1][0]) or Terrain._soon and Terrain._soon[0] == shut[0][1][0], "and it is being made")
	@warning_ignore("static_called_on_instance")
	f.phase = Flood.LIGHT; f.t = 0.0; f.chosen = f.offered(f._seed())[1]; f.pace = 1000.0; run(s, 0.1); ok(f.phase == Flood.LAND and s.hush and s.heir == null, "landed, and silence"); run(s, 2.8); ok(s.heir == null and s.hush, "for three seconds"); run(s, 0.5); var count := s.heir; ok(count != null and count.seed == shut[0][1][0] and count.planet == 2 and count.covenant == f.chosen, "the garden that was foretold"); run(s, 1.0); ok(s.heir == count, "one and no other")
	heard.clear(); count.emit = s.emit; for p: Sim.P in s.players.values(): count.join(p.peer, p.name, "", p)
	var b: Sim.P = count.players[1]; ok(heard.filter(func(q): return q[0] == "toast").is_empty(), "nobody has come: %s" % [heard]); ok([b.name, b.id, b.seq, b.out, b.guise] == [a.name, a.id, 41, true, a.guise] and count.players[3].name == "a 2", "who they were"); ok(b.pos.distance_to(s.players[1].pos) > 1.0 and b.on == 0 and b.pack.is_empty() and count.players.keys() == s.players.keys(), "on their own feet")
	count.leave(1); var back := count.join(9, "A", "00000000000000AA"); ok(back.name == "A" and back.id == a.id and heard.any(func(q): return q[0] == "toast"), "and who comes back later is known"); count.request(9, "here", [5, 0.0]); ok(back.seq == 1, "a word for Net")
	for bad: int in [Flood.LAND, Flood.DARK]: f.phase = bad; f.t = 0.5; var o := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(o.hush == (bad == Flood.LAND) and o.heir == null, "opened again in phase %d" % bad); o.join(1, "A"); run(o, 3.5); ok((o.heir != null) == (bad == Flood.LAND), "and it lands"); o.forget(); if o.heir: o.heir.forget()
	count.forget()
## Another thread makes the same land.
func test_land_ahead() -> void:
	Terrain._cache.erase(77); Terrain.ahead(77); Terrain.ahead(77); var a := Terrain.of(77); var b := Terrain.new(77); ok(Terrain._soon.is_empty() and a.nat.heights_bytes() == b.nat.heights_bytes() and a.nat.rock_bytes() == b.nat.rock_bytes(), "the same ground"); ok(a.landmarks == b.landmarks and a.deeps == b.deeps and a.wrecks == b.wrecks and a.outposts == b.outposts and a.level == b.level, "and all that lies on it")
	Terrain.ahead(78); ok(Terrain.of(79).seed == 79 and Terrain._soon[0] == 78, "another one is made meanwhile"); Terrain.of(78); ok(Terrain._soon.is_empty() and Terrain._cache.has(78), "fetched")
## A cart on flooded track stops, and whoever sits on it is set down.
func test_flood_cart() -> void:
	var q := line(); var s: Sim = q[0]; var id: int = q[3]; s.finished = true; s.level = Data.PROPHECIES.size() - 1; s.raid_t = 1e9; s.rules.plagues = false; pour(s); var f: Flood = s.parts.flood; ok(f.phase == 1, "it rains"); if f.phase != 1: return
	s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5], [q[5].id, 2, 5]]]); run(s, 12); var e: Sim.Ent = s.ents[id]; var p: Sim.P = s.players[2]; p.pos = s.terrain.at(e.pos); s.request(2, "chariot_ride", [id, 0]); ok(p.on == id, "on it"); var far := 0.0; for i in 200: s.tick(); far = maxf(far, e.hopper)
	ok(far > 1.0, "it still runs"); later(s, 900.0); run(s, 6); var at := e.pos; run(s, 8); ok(e.pos == at and e.hopper == 0.0, "under water it stands"); ok(p.on == 0, "and nobody sits on it"); s.request(2, "chariot_ride", [id, 0]); ok(p.on == 0, "nor again"); ok(p.pos.y >= f.level() - Data.FLOOD.swim - 0.01, "they swim: %.1f" % p.pos.y)

## What the player sees of it, as far as it can be told without a picture.
func test_swim() -> void:
	ok(Flood.swims(1.3, false) and not Flood.swims(1.2, false), "off your feet"); ok(Flood.swims(1.2, true) and not Flood.swims(1.0, true), "on them again"); ok(not Flood.swims(-INF, true), "no flood")
	var gd := FileAccess.get_file_as_string("res://scripts/client/figures.gd"); var rs := FileAccess.get_file_as_string("res://native/src/figures.rs"); var row: String = Array(gd.split("\n")).filter(func(q): return "IDLE = 0" in q)[0]; var count := -1; var poses := {}
	for q in row.get_slice("{", 1).get_slice("}", 0).split(","): count = int(q.get_slice("=", 1)) if "=" in q else count + 1; ok(not poses.has(count), "%d twice" % count); poses[count] = q.get_slice("=", 0).strip_edges()
	var swim: Variant = poses.find_key("SWIM"); ok(swim is int and swim > 25 and swim <= 31, "a number that fits into five bits: %s" % [swim]); ok(("const SWIM: i32 = %s;" % [swim]) in rs, "the same one where it is posed")
	var s := laden(); for k in Beasts.KINDS: s.parts.beasts.given[k] = [k, "A", 1]
	for k in Data.FRUIT.gifts: s.parts.fruit.eaten[k] = 1
	for k in Data.ITEMS: s.storage[k] = 90000
	s.gear = {A = Data.GEAR.keys()}; var seen := {}; for p: Part in s.parts.values(): for r in p.cargo(): seen[r.icon] = true
	for i in seen: ok(Data.ITEMS.has(i) or FileAccess.file_exists("res://assets/icons/%s.png" % i), "a picture of %s" % i)   # goods are drawn by UI.Chip
	ok(seen.size() > 30, "%d of them" % seen.size())

## Every deed the client asks of the flood is one the rules know, and none of theirs is out of reach. Beasts that are called come two and two and go in.
func test_flood_deeds() -> void:
	var text := FileAccess.get_file_as_string("res://scripts/client/features/flood.gd"); var asked := {}; for m in RegEx.create_from_string("(?:Net\\.send|climb|guess\\.act)\\(\"([a-z_]+)\"").search_all(text + FileAccess.get_file_as_string("res://scripts/client/ark_page.gd")): asked[m.get_string(1)] = true
	var l := asked.keys(); l.sort(); ok(l == ["ark_give", "ark_in", "ark_list", "ark_load", "ark_out", "ark_ready", "ark_unload", "rain"], "all of them: %s" % [l])
	var s := sim(); s.raid_t = 1e9; s.finished = true; s.join(1, "A"); var f: Flood = s.parts.flood; var b: Beasts = s.parts.beasts; for k in l: ok(f.request(s.players[1], k, []), "known: " + k)
	b.given = {lamb = ["Fluff", "A", 1], dove = ["Noa", "A", 1]}; f._begin(f._keel(), "A"); ok(f.foot().distance_to(f.at) > Flood.WIDE and f.gap(f.foot()) < Data.ARK.reach, "the ramp is beside it: %s" % f.gap(f.foot()))
	f.t = Data.ARK.pairs.x - 1.0; s.tick(); ok(b._called.is_empty(), "not yet"); f.t = Data.ARK.pairs.x + 1.0; s.tick(); ok(b._called.size() == 2, "two lambs"); var ids := b._called.keys(); var from: float = b._at(ids[0]).distance_to(f.foot()); ok(from > 55.0 and from < 65.0, "from %.0f m away" % from)
	for i in 600: b.tick(0.05)
	ok(b._called.is_empty() and ids.all(func(i): return not b._at(i).is_finite()), "gone into it: %s" % b._called); f.t = Data.ARK.pairs.x + Data.ARK.pairs.y + 1.0; s.tick(); ok(b._called.size() == 2, "two doves after them"); s.tick(); ok(b._called.size() == 2, "and no more of them")
	var c := sim(); c.raid_t = 1e9; c.join(1, "A"); c.parts.beasts.given = b.given.duplicate(); c.parts.flood.take(f.keep()); ok(c.parts.flood._pairs == 2, "nobody comes twice after a save")
func test_cargo() -> void:
	var s := laden(); var f: Flood = s.parts.flood; var told := []; s.emit = func(m, d, _p = 0): if m == "ark_list": told.append(d[0])
	s.request(1, "ark_list", []); var kinds := {}; var ids := {}; for r in told[0]: kinds[r[1]] = kinds.get(r[1], 0) + 1; ids[r[0] + "." + r[2]] = true; ok(r.size() == 5 and r.all(func(x): return x is String), "part, kind, id, name, icon: %s" % [r])
	ok(ids.size() == told[0].size(), "no two alike"); ok(kinds.get("beast") == 1 and kinds.get("gift") == 1 and kinds.get("tablet") == 3 and kinds.get("psalm") == 1 and kinds.get("gear") == 1 and kinds.get("item") == Data.ITEMS.keys().filter(func(k): return s.storage[k] >= 2 * Data.ITEMS[k].stack).size(), "%s" % [kinds])
	ok(kinds.building == Data.BUILDINGS.keys().filter(func(k): return Data.BUILDINGS[k].has("tech") and k not in Data.NOT_ALONE).size() and Data.NOT_ALONE.all(func(k): return Data.BUILDINGS.has(k) and not ids.has("flood." + k)) and not ids.has("flood.smelter") and not ids.has("flood.room") and not ids.has("flood.hatch"), "what had to be learned")
	var had := s.storage.duplicate(); var list := [["beasts", "lamb"], ["fruit", "abundance"], ["tablets", "1"], ["flood", "refinery"], ["flood", "labour"], ["flood", "plate"], ["flood", "jawbone"]]
	for q in list: s.request(1, "ark_load", q)
	ok(f.rows.size() == 7 and f.rows.all(func(r): return r.who == "A"), "all aboard: %s" % [f.state().rows]); s.request(2, "ark_load", ["flood", "plate"]); ok(f.rows.size() == 7 and s.storage.plate == had.plate - 400, "nothing twice"); s.request(2, "ark_load", ["flood", "gear"]); ok(f.rows.size() == 8 and f.rows[7].who == "B", "the eighth"); s.request(2, "ark_load", ["flood", "wire"]); ok(f.rows.size() == 8 and s.storage.wire == had.wire, "no ninth")
	var news := []; s.emit = func(m, d, to = 0): if m == "toast": news.append([d[0], to]) elif m == "ark_list": told.append(d[0])
	for i in 2: s.request(1, "ark_unload", ["flood", "gear"])
	ok(news == [["A took %s out of the ark" % Data.ITEMS.gear.name, 2]], "whose it was reads who did that, once, and nobody else: %s" % [news]); news.clear(); s.request(1, "ark_unload", ["flood", "jawbone"]); s.request(1, "ark_load", ["flood", "jawbone"]); ok(news.is_empty() and f.rows.size() == 7, "not a word about one's own: %s" % [news])
	ok(f.rows.size() == 7 and s.storage.gear == had.gear and f.rows[6].id == "jawbone", "taken out by the other one, and the goods are back. A second click takes nothing else"); told.clear(); s.request(1, "ark_list", []); ok(told[0].size() == ids.size() - 7, "what is aboard is not offered: %d" % told[0].size())
	for bad in [["ark_load", []], ["ark_load", ["flood", 3]], ["ark_load", ["nobody", "x"]], ["ark_load", ["flood", "smelter"]], ["ark_load", ["carry", "x"]], ["ark_unload", [0]], ["ark_unload", ["flood"]], ["ark_unload", ["flood", "gear"]], ["ark_unload", ["flood", 3]], ["ark_unload", []]]: s.request(1, bad[0], bad[1]); ok(f.rows.size() == 7 and s.storage.plate == had.plate - 400, "%s" % [bad])
	s.players[2].pos = s.terrain.at(f.at + Vector2(0, 60)); s.request(2, "ark_load", ["flood", "gear"]); s.request(2, "ark_unload", ["flood", "plate"]); ok(f.rows.size() == 7, "not from afar")
	ok(not str(f.state()).contains("body") and f.state().rows[0] == ["beast", "Fluff", "beast_lamb", "A", "beasts", "lamb"], "data stays with the host"); f.have = {}; s.request(1, "ark_load", ["flood", "gear"]); ok(f.rows.size() == 7, "a raft has no more room")
	var o := reopened(s); ok(str(o.parts.flood.rows) == str(f.rows) and o.storage.plate == s.storage.plate, "the same rows in a save")
	s.parts.beasts.given.lamb[0] = "Woolly"; f._shut(); ok(f.rows[0].data[0] == "Woolly" and f.rows[0].name == "Woolly", "as it is called at the door"); var sum := s.storage.duplicate()
	f.chosen = "first"; var count := f.heir(); ok(s.storage == sum and s.storage.plate == had.plate - 400 and s.storage.wire == had.wire, "the old world has what it had, less what went"); ok(count.planet == s.planet + 1 and count.crew == s.crew and count.covenant == "first" and count.seed >= 0 and count.seed != s.seed and count.seed == f.heir().seed, "a new one: %d" % count.seed)
	for i in 2:
		if i: count = reopened(count)
		ok(count.parts.beasts.given == {lamb = ["Woolly", "A", 1]} and count.parts.beasts._come == ["lamb"], "named: %s" % [count.parts.beasts.given]); ok(count.parts.fruit.eaten == {abundance = 1} and is_equal_approx(count.mod("digging"), 1.02), "one of the gift"); ok(count.psalms == {labour = 2}, "two verses")
		ok(count.parts.tablets.list.map(func(t): return [t.name, t.n]) == [["Plan 0", 1], ["Plan 2", 3]] and count.parts.tablets.list[0].id != count.parts.tablets.list[1].id, "it and the newest other one: %s" % [count.parts.tablets.heads()]); ok(count.storage == {plate = 500, gear = 10}, "%s" % [count.storage]); ok(count.gifts == {refinery = 2} and count.brought == ["refinery"], "%s" % [count.gifts])
	var c := count.join(9, "Newcomer"); ok(count.economy.has_gear(c, "jawbone") and not count.economy.has_gear(c, "hooks"), "everybody has one"); count.tick(); ok(count.parts.beasts._come.is_empty() and count.parts.beasts.herd.count() >= 2, "ashore: %d" % count.parts.beasts.herd.count()); ok(reopened(count).parts.beasts._come.is_empty(), "once")
	f.rows = [{part = "ark_of_old", kind = "x", id = "x", name = "X", icon = "", who = "A", data = null}, {part = "flood", kind = "building", id = "no such", name = "", icon = "", who = "", data = null}, {part = "tablets", kind = "tablet", id = "1", name = "", icon = "", who = "", data = [3, {}]}, {part = "beasts", kind = "beast", id = "lamb", name = "", icon = "", who = "", data = null}]; count = f.heir(); ok(count.gifts == {} and count.parts.tablets.list.is_empty() and count.parts.beasts.given == {}, "what nobody knows stays behind"); f.take({phase = 1, t = 20.0, rows = [{part = "flood", kind = "item", id = "no such", name = "", icon = "", who = "", data = null}]}); ok(f.rows.is_empty(), "nor is it taken out for goods")
	# more than one tablet that takes the same along
	s = laden(); f = s.parts.flood; for i in ["1", "2"]: s.request(1, "ark_load", ["tablets", i])
	count = f.heir(); ok(count.parts.tablets.list.size() == 3, "none comes twice: %d" % count.parts.tablets.list.size())

func test_cargo_kit() -> void:
	var s := laden(); s.request(1, "ark_load", ["flood", "refinery"]); s.parts.flood.chosen = "first"; var world: Sim = s.parts.flood.heir(); world.gifts.sorter = 2; world.brought.append("sorter"); var p := world.join(1, "A"); p.pos = world.terrain.at(Vector2(80, 0)); world.storage = {}
	var spots := []; for x in range(20, 60, 4): for y in range(-12, 12, 4): if spots.size() < 5 and world.fac.can_place("refinery", Vector2i(x, y)) == "": spots.append(Vector2i(x, y))
	p.pos = world.terrain.at(Vector2(spots[0]) * 2.0); ok(spots.size() == 5 and not world.economy.has_tech(Data.BUILDINGS.refinery) and world.economy.cost_of("refinery") == {}, "they do not know how, and have some")
	for i in 3: world.request(1, "build", ["refinery", spots[i], 0])
	var all: Array = world.fac.of("refinery").duplicate(); ok(all.size() == 2 and world.gifts == {sorter = 2} and world.storage == {}, "two for nothing, no third: %d %s" % [all.size(), world.gifts]); if all.size() < 2: return
	world.request(1, "recipe", [all[0].id, "fuel"]); ok(not world.economy.has_tech(Data.RECIPES.fuel) and all[0].recipe == "fuel" and Factory.given(all[0]), "it does what it always did")
	world.request(1, "build", ["sorter", spots[3], 0]); var so := world.fac.at(spots[3]); world.request(1, "filter", [so.id, "gear"]); ok(so.filter == "gear" and Factory.given(so), "a sorter sorts, and is a gift")
	ok(Pattern.take(world.fac, Rect2i(all[0].pos, Vector2i(4, 4))).rows.all(func(r): return not Factory.GIFT in r), "no tablet knows of it")
	world = reopened(world); ok(world.fac.all[all[0].id].recipe == "fuel" and world.brought == ["refinery", "sorter"] and world.gifts == {sorter = 1}, "opened again"); p = world.join(1, "A"); p.pos = world.terrain.at(Vector2(spots[0]) * 2.0)
	world.fac.all[all[0].id].inv = {raw_spice = 5}; world.storage = {}; for id in [all[0].id, so.id]: world.request(1, "remove", [id])
	ok(world.gifts == {refinery = 1, sorter = 2} and world.storage == {raw_spice = 5}, "taken down it is a gift again: %s %s" % [world.gifts, world.storage]); world.request(1, "remove", [all[1].id]); ok(world.gifts.refinery == 2, "both"); world.request(1, "build", ["refinery", spots[1], 0]); ok(world.gifts.refinery == 1, "and up again")
	# a wreck of one is mended for half its price and still no plates
	var b := world.fac.at(spots[1]); world.request(1, "recipe", [b.id, "fuel"]); world.storage = {plate = 999, gear = 999, wire = 999}; world.construction.destroy(b); world.repair.mend_around(p); b = world.fac.at(spots[1]); ok(b != null and b.recipe == "fuel" and Factory.given(b), "mended it is what it was"); var had: Dictionary = world.storage.duplicate(); world.request(1, "remove", [b.id]); ok(world.storage == had and world.gifts.refinery == 2, "and no goods come of it")
	world.techs.refining = true; world.gifts = {}; world.request(1, "build", ["refinery", spots[2], 0]); b = world.fac.at(spots[2]); ok(b != null and not Factory.given(b) and world.storage.plate == 999 - 40 - 20, "one that was learned and paid for: %s" % [world.storage])
	# track has its mark in a save too
	world.gifts = {track = 2}; world.brought = ["track"]; world.request(1, "build", ["track", spots[4], 0]); var id: int = world.fac.at(spots[4]).id; world = reopened(world); ok(Factory.given(world.fac.all[id]), "a tile of track")
	ok(world.views.welcome(0).stats.brought == ["track"] and world.views.welcome(0).covenant == "first", "told to whoever joins")
	var bad := s.to_save(); bad.brought = [3, "no such", "refinery"]; bad.covenant = "nonsense"; world = Sim.from_save(bad); ok(world.brought == ["refinery"] and world.covenant == "", "nonsense in a save: %s" % [world.brought])

class Mantle extends Part:
	var worn := {}
	func follow(old: Part) -> void: worn = old.worn.duplicate(true)
func test_follow() -> void:
	var s := rains(); ok(Part.new().cargo() == [], "nothing by itself"); Part.new().unload({}); Part.new().follow(null); var a := Mantle.new(); a.worn = {A = [1, 2]}; var b := Mantle.new(); b.follow(a); a.worn.A[0] = 9; ok(b.worn == {A = [1, 2]}, "a copy")
	s.rules.pranks = false; var seen := []; for k in s.parts: seen.append(k)
	var world: Sim = s.parts.flood.heir(); ok(world.rules == s.rules and world.parts.keys() == seen and world.players.is_empty() and world.time == 0.0 and not world.finished and world.level == 0, "the same rules in a young world"); world.rules.pranks = true; ok(not s.rules.pranks, "its own"); s.forget(); world.join(1, "A"); run(world, 5); ok(world.parts.flood.phase == 0, "and it lives by itself")
