extends "res://tests/rules_spec.gd"
## Tablets, what is carved into them and the shelf they stand on.

# ---------------------------------------------------------------- tablets
## Nothing here moves anything in or out of the stores. 8 by 8.
func still(s: Sim, at: Vector2i) -> void:
	for q in Factory.kit(at, 0): s.fac.add(q[0], q[1], q[2])
	s.fac.add("bed", at, 0); s.fac.add("rack", at + Vector2i(2, 2), 0); s.fac.add("crate", at + Vector2i(5, 5), 0); for i in 4: s.fac.add("wall", at + Vector2i(4 + i, 0), 0)
func rows_(t: Dictionary) -> Array: var r: Array = t.rows.map(func(x): return var_to_str(x)); r.sort(); return r
func test_tablet_turn() -> void:
	var s := sim(); eden(s, Vector2i(10, 10)); var t := Pattern.take(s.fac, Rect2i(10, 10, 20, 14)); var u := t; ok(t.rows.size() == s.fac.all.size() - 1 and t.rows.size() > 40, "%d pieces" % t.rows.size())
	for i in 4: u = Pattern.turn(u); ok(Pattern.sound(u)[1] == 0 and Pattern.sound(u)[0].rows.size() == t.rows.size(), "turn %d is whole" % (i + 1))
	ok(rows_(u) == rows_(t) and u.size == t.size, "four turns are none")
	# turned, it is what somebody would have built who had turned every piece with R: the same edges closed, the same neighbours fed
	u = Pattern.turn(t); ok(u.size == Vector2i(14, 20), "on its side"); var by := func(q: Dictionary, k: String) -> Array: return q.rows.filter(func(r): return r[0] == k)
	ok(by.call(u, "port")[0] == ["port", 5, 0, 1, "0", "ore_fe"] and by.call(u, "smelter")[0].slice(1, 4) == [4, 4, 1], "wellhouse and fire")
	var p := Sim.new(5); for r in Pattern.order(u.rows): p.fac.add(r[0], Vector2i(20, 20) + Vector2i(r[1], r[2]), r[3])
	ok(p.fac.has_room() and p.fac.indoors(Vector2i(20, 20) + Vector2i(12, 1)), "the walls close the turned room"); ok(rows_(Pattern.take(p.fac, Rect2i(20, 20, 14, 20))) .size() == t.rows.size(), "and all of it is there")
	still(s, Vector2i(-40, 10)); ok(Pattern.take(s.fac, Rect2i(-41, 9, 3, 3)).rows.map(func(r): return r[0]).count("floor") == 4, "only what is wholly inside"); ok(not Pattern.take(s.fac, Rect2i(-35, 15, 1, 2)).rows, "half a chest is none"); ok(Pattern.take(s.fac, Rect2i(-40, 10, 3, 3)).rows.size() == 32, "walls on all four borders")
	s.fac.add("shack", Vector2i(-20, 20), 0); s.fac.add("statue", Vector2i(-20, 28), 0); s.fac.add("wall", Vector2i(-24, 20), 0); ok(Pattern.take(s.fac, Rect2i(-25, 18, 20, 20)).rows.map(func(r): return r[0]) == ["wall"], "no cottage, no statue")
	s.fac.set_recipe(s.fac.add("study", Vector2i(-24, 24), 0), Factory.GIFT); ok(Pattern.take(s.fac, Rect2i(-24, 24, 2, 2)).rows == [["study", 0, 0, 0, "", ""]], "a gift is not carved as one")
func test_tablet_mirror() -> void:
	var s := sim(); eden(s, Vector2i(10, 10)); var t := Pattern.take(s.fac, Rect2i(10, 10, 20, 14)); var m := Pattern.mirror(t); var by := func(row: Dictionary, k: String) -> Array: return row.rows.filter(func(r): return r[0] == k)
	ok(Pattern.mirror(m) == t and m.rows.map(func(r): return r[0]) == t.rows.map(func(r): return r[0]), "twice is none, and the rows keep their order"); ok(by.call(m, "port")[0] == ["port", 19, 8, 2, "0", "ore_fe"] and by.call(m, "smelter")[0].slice(1, 4) == [14, 8, 2], "wellhouse and fire have changed sides")
	var seen := []; for k in Pattern.WAYS: var u := Pattern.way(t, k); var z := Pattern.sound(u); ok(z[1] == 0 and z[0].rows.size() == t.rows.size() and u.size == (Vector2i(14, 20) if k & 1 else t.size), "way %d is whole" % k); ok(not rows_(u) in seen, "and like no other"); seen.append(rows_(u))
	for k in Pattern.WAYS:   # what is mirrored on the ground is again one of the eight, whichever side changes
		var u := Pattern.way(t, k); ok(seen[Pattern.flipped(k, true)] == rows_(Pattern.mirror(u)), "%d, left for right" % k); ok(seen[Pattern.flipped(k, false)] == rows_(Pattern.mirror(Pattern.turn(Pattern.turn(u)))), "%d, front for back" % k)
		ok(seen[Pattern.turned(k, 1)] == rows_(Pattern.turn(u)) and Pattern.turned(Pattern.turned(k, 1), -1) == k, "%d turned, and back" % k)
	var p := Sim.new(5); for r in Pattern.order(m.rows): p.fac.add(r[0], Vector2i(20, 20) + Vector2i(r[1], r[2]), r[3])
	ok(p.fac.has_room() and p.fac.indoors(Vector2i(20, 20) + Vector2i(17, 2)), "the walls close the mirrored room"); ok(Pattern.take(p.fac, Rect2i(20, 20, 20, 14)).rows.size() == t.rows.size(), "and all of it is there")
	# a mirrored line works like the one it was carved from
	var q := crew_(["A"]); s = q[0]; eden(s, Vector2i(10, 10)); for i in 3: s.fac.add("turbine", Vector2i(-18, 10 + i * 3), 0)
	for k in Data.ITEMS: s.storage[k] = 9000
	s.request(1, "carve", ["Mill", Rect2i(10, 18, 10, 2)]); t = Pattern.take(s.fac, Rect2i(10, 18, 10, 2)); var to := {4: Vector2i(-40, 10), 5: Vector2i(-28, 10), 6: Vector2i(-40, 14), 7: Vector2i(-24, 10)}
	for k in to: q[1].clear(); s.request(1, "tablet_lay", [1, to[k], k]); run(s, 0.5); ok(told_(q[1], "tablet_laid") == [["tablet_laid", [9, 0, 20.0, 1, [to[k], k]], 1]], "way %d is laid: %s" % [k, told_(q[1], "tablet_laid")])
	run(s, 40); for k in to: var r: Array = by.call(Pattern.way(t, k), "crate")[0]; var chest: Factory.B = s.fac.at(to[k] + Vector2i(r[1], r[2])); ok(chest != null and chest.type == "crate" and chest.inv.get("plate", 0) > 5, "way %d smelts: %s" % [k, chest.inv if chest else {}])
func test_tablet_order() -> void:
	var s := sim(); eden(s, Vector2i(10, 10)); s.fac.add("floor", Vector2i(30, 10), 0); s.fac.add("crate", Vector2i(12, 20), 0); var t := Pattern.take(s.fac, Rect2i(10, 10, 21, 14)); t.rows.shuffle()
	for i in Pattern.WAYS:
		var o := Pattern.order(t.rows); var been := {}; var bad := 0; ok(o.size() == t.rows.size(), "nothing is lost")
		for r in o:
			var p := Vector2i(r[1], r[2]); var edges := [Vector3i(p.x, p.y, 2), Vector3i(p.x, p.y, 3), Vector3i(p.x + 1, p.y, 2), Vector3i(p.x, p.y + 1, 3)]
			if r[0] == "roof" and not edges.any(func(e): return been.has(e)) and not Factory.DIRS.any(func(d): return been.has(Vector3i(p.x + d.x, p.y + d.y, 1))): bad += 1
			if r[0] in ["roof", "bed", "rack"] and not been.has(Vector3i(p.x, p.y, 0)): bad += 1
			if Pattern.layer(r[0]) >= 0: been[Factory.key(r[0], p, r[3])] = true
		ok(bad == 0, "%d pieces come too early" % bad); t = Pattern.mirror(t) if i == 3 else Pattern.turn(t)
func ask_(s: Sim, rows: Array, to: Vector2i, step: int, real: Dictionary) -> PackedByteArray:
	var b := PackedByteArray(); var i := 0
	while i < rows.size(): i = Pattern.check(s.fac, s.techs, rows, to, b, i, step); ok(s.fac.shell == real, "nothing supposed stays")
	return b
func test_tablet_check() -> void:
	var s := sim(); var at := Vector2i(10, 10); eden(s, at); var t := Pattern.take(s.fac, Rect2i(at, Vector2i(20, 14))); var o := Pattern.order(t.rows); var count := o.size(); var real := s.fac.shell.duplicate()
	var ask := func(rows: Array, to: Vector2i, step := 9999) -> PackedByteArray: return ask_(s, rows, to, step, real)
	var there: PackedByteArray = ask.call(o, Vector2i(-40, 10)); ok(there.count(Pattern.FREE) == count, "all free: %s" % [there]); ok(ask.call(o, at).count(Pattern.SAME) == count, "over itself the same")
	var off: PackedByteArray = ask.call(o, at + Vector2i(1, 0)); ok(off.count(Pattern.TAKEN) > 5 and off.count(Pattern.FREE) > 5, "one tile on, some"); for to in [Vector2i(-40, 10), at, at + Vector2i(1, 0), at + Vector2i(3, 2)]: ok(ask.call(o, to, 7) == ask.call(o, to), "in slices the same at %s" % to)
	ok(not s.fac.indoors(Vector2i(-39, 11)) and s.fac.indoors(at + Vector2i(1, 1)), "no dream of a room is remembered")
	s.fac.add("belt1", Vector2i(-39, 18), 1); s.fac.add("belt2", Vector2i(-38, 18), 1); there = ask.call(o, Vector2i(-40, 10)); ok(there.count(Pattern.TAKEN) == 2 and there.count(Pattern.FREE) == count - 2, "a stream that lies there stays, turned or of another kind")
	s.techs.erase("sorting"); there = ask.call(o, Vector2i(-40, 40)); var no := []; for i in count: if there[i] == Pattern.UNKNOWN: no.append(o[i][0])
	no.sort(); ok(no == ["sorter", "tunnel", "tunnel"], "what they have not learned: %s" % [no]); ok(ask.call(o, at).count(Pattern.SAME) == count, "what stands there needs no learning")
	var sum := {}; for r in o: if r[0] not in no: for k in Data.BUILDINGS[r[0]].cost: sum[k] = sum.get(k, 0) + Data.BUILDINGS[r[0]].cost[k]
	there = ask.call(o, Vector2i(-40, 40)); ok(Pattern.cost(o, there) == sum, "the price of what is free"); s.gifts.turbine = 1; ok(Pattern.cost(o, there) == sum, "gifts are not used up")
## The same list of answers for one pattern after the other, as the client keeps it.
func test_tablet_states() -> void:
	var s := sim(); var many := []; var strange: String = Data.BUILDINGS.keys().filter(func(k): return not Data.knows(Data.BUILDINGS[k], {}))[0]; for i in 40: many.append([strange, i, 0, 0, "", ""])
	var few := []
	for x in 6: few.append(["belt1", x, 0, 0, "", ""])
	var b := PackedByteArray(); Pattern.check(s.fac, {}, many, Vector2i(-20, -20), b, 0, 99); ok(b.count(Pattern.FREE) == 0, "none of the many"); Pattern.check(s.fac, {}, few, Vector2i(-20, -20), b, 0, 99); ok(b.size() == 6 and b.count(Pattern.FREE) == 6, "only the six are counted: %s" % [b])
## As the client asks while the pattern hangs: a slice a frame, with the rooms of the slices before it remembered.
func test_tablet_slices() -> void:
	var s := sim(); var at := Vector2i(10, 10); eden(s, at); var real := s.fac.shell.duplicate(); var o := Pattern.order(Pattern.take(s.fac, Rect2i(at, Vector2i(20, 14))).rows)
	for to in [Vector2i(-40, 10), at, at + Vector2i(1, 0), at + Vector2i(3, 2)]:
		var b := PackedByteArray(); var cursor := 0; var vision := {}; while cursor < o.size(): cursor = Pattern.check(s.fac, s.techs, o, to, b, cursor, 7, vision); ok(s.fac.shell == real, "nothing supposed stays")
		ok(b == ask_(s, o, to, 9999, real), "in slices with one dream the same at %s" % to)
	ok(not s.fac.indoors(Vector2i(-39, 11)) and s.fac.indoors(at + Vector2i(1, 1)), "no dream of a room is remembered")
	var hall := []; for y in 17: for x in 17: hall.append(["floor", x, y, 0, "", ""]); hall.append(["roof", x, y, 0, "", ""]); hall.append(["rack", x, y, 0, "", ""])
	for i in 17: for q in [["panel", 0, i, 0], ["panel", 17, i, 0], ["door" if i == 9 else "panel", i, 0, 1], ["panel", i, 17, 1]]: hall.append(q + ["", ""])
	hall = Pattern.order(hall); s.fac = Factory.new(s); var h := PackedByteArray(); var i := 0; var dream := {}; var most := 0; var count := 0
	while i < hall.size(): var t := Time.get_ticks_usec(); i = Pattern.check(s.fac, s.techs, hall, Vector2i(-9, -9), h, i, 96, dream, 1500); most = maxi(most, Time.get_ticks_usec() - t); count += 1
	ok(h.count(Pattern.FREE) == hall.size(), "the hall can stand: %d of %d" % [h.count(Pattern.FREE), hall.size()]); note_("a hall of %d in %d slices, the longest %.1f ms" % [hall.size(), count, most / 1000.0])
func test_tablet_text() -> void:
	var s := sim(); eden(s, Vector2i(10, 10)); var t := Pattern.take(s.fac, Rect2i(10, 10, 20, 14)); t.name = "Höhle 7"; var x := Pattern.to_text(t); var none := [{}, 0]
	ok(Pattern.from_text(x) == [t, 0], "there and back"); ok(Pattern.from_text(" " + x.left(40) + "\r\n\t" + x.substr(40) + " \n") == [t, 0], "broken into lines by a chat"); ok(Pattern.crc("123456789".to_ascii_buffer()) == 0xCBF43926, "the usual CRC-32")
	var abc := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"; var bad := 0
	@warning_ignore("integer_division")
	for i in 200: var k := x.length() - 1 - i * (x.length() - 7) / 200; var c := abc[(abc.find(x[k]) + 1) % 64]; if Pattern.from_text(x.left(k) + c + x.substr(k + 1)) != none: bad += 1
	ok(bad == 0, "%d changed letters got through" % bad); bad = 0; var r := RandomNumberGenerator.new(); r.seed = 5
	for i in 200:
		var w := "EDEN1." if i % 2 else ""; for k in r.randi_range(0, 2000): w += abc[r.randi() % 64] if i % 4 else char(r.randi_range(1, 700))
		if Pattern.from_text(w) != none: bad += 1
	@warning_ignore("integer_division")
	for i in 200: if Pattern.from_text(x.left(i * x.length() / 200)) != none: bad += 1
	ok(bad == 0, "%d of 400 torn or random ones got through" % bad); for w in ["", "EDEN1.", "EDEN1.A", "EDEN1.AAAA", "EDEN2." + x.substr(6), x + "=", x + "A", x + "é", x.replace("EDEN1.", "eden1.")]: ok(Pattern.from_text(w) == none, "refused: " + w.right(12))
	# right in form, wrong in meaning
	var seal := func(ore: PackedByteArray) -> String: var b := ore.compress(FileAccess.COMPRESSION_DEFLATE); var c := Pattern.crc(b); b.resize(b.size() + 4); b.encode_u32(b.size() - 4, c); return "EDEN1." + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")
	ok(seal.call(Pattern.pack(t)) == x, "the seal of this test is the real one")
	for mb in [18, 100]:   # deflate makes a thousandth of nothing at best, so no more than 19 MB can hide in a text
		var big := PackedByteArray(); big.resize(mb << 20); var w: String = seal.call(big); ok((w.length() <= Data.TABLET.text) == (mb == 18), "%d MB in %d letters" % [mb, w.length()]); var t0 := Time.get_ticks_usec(); ok(Pattern.from_text(w) == none, "a bomb"); t0 = Time.get_ticks_usec() - t0; ok(t0 < 50000, "%d MB refused after %.1f ms" % [mb, t0 / 1000.0])
	var long := x + " ".repeat(5000000); var t1 := Time.get_ticks_usec(); ok(Pattern.from_text(long) == none and Time.get_ticks_usec() - t1 < 50000, "five million spaces")
	var raw := Pattern.pack(t); bad = 0; for i in raw.size(): if Pattern.unpack(raw.slice(0, i)) != none: bad += 1
	ok(bad == 0, "%d cut short got through" % bad); ok(Pattern.unpack(raw + PackedByteArray([0])) == none, "nor with something behind")
	for i in 3000:   # any byte may be anything: what comes out is sound or nothing
		var b := raw.duplicate(); for k in r.randi_range(1, 4): b[r.randi() % b.size()] = r.randi() % 256
		var u: Dictionary = Pattern.unpack(b)[0]; if u and (Pattern.sound(u) != [u, 0] or u.name.length() > 32): bad += 1
	ok(bad == 0, "%d changed bodies came out unsound" % bad)
	var one := func(rows: Array, called := "x", size := Vector2i(8, 8)) -> Array: return Pattern.from_text(seal.call(Pattern.pack({name = called, size = size, rows = rows})))
	var b1 := ["belt1", 1, 1, 0, "", ""]
	var got: Array = one.call([["hub", 0, 0, 0, "", ""], ["nonsense", 0, 0, 0, "", ""], b1]); ok(got[1] == 2 and got[0].rows == [b1], "unknown things are left out: %s" % [got]); ok(one.call([["hub", 0, 0, 0, "", ""]]) == none, "nothing left")
	for r2 in [["belt1", 2, 2, 9, "", ""], ["belt1", 40, 2, 0, "", ""], ["belt1", 8, 2, 0, "", ""], ["crate", 7, 2, 0, "", ""], ["crate", 0, 0, 0, "", ""], ["panel", 2, 2, 2, "", ""], ["panel", 2, 8, 0, "", ""], ["panel", 8, 2, 1, "", ""]]: got = one.call([b1, r2]); ok(got[1] == 1 and got[0].rows == [b1], "left out: %s" % [r2])
	for r2 in [["panel", 8, 2, 0, "", ""], ["panel", 2, 8, 1, "", ""], ["floor", 1, 1, 0, "", ""], ["roof", 1, 1, 3, "", ""]]: ok(one.call([b1, r2])[1] == 0, "fits: %s" % [r2])
	ok(one.call([["panel", 1, 1, 0, "", ""], ["window", 1, 1, 0, "", ""]])[1] == 1, "two walls on one edge"); ok(one.call([["smelter", 0, 0, 0, "gear", "plate"], ["port", 4, 4, 0, "061", "plate"], ["sorter", 5, 5, 0, "plate", "res"]])[0].rows == [["smelter", 0, 0, 0, "", ""], ["port", 4, 4, 0, "", "plate"], ["sorter", 5, 5, 0, "", ""]], "recipes and filters that are none")
	@warning_ignore("integer_division")
	var many := []; for i in 1025: many.append(["belt1", i % 32, i / 32, 0, "", ""])
	ok(one.call(many, "x", Vector2i(32, 32)) == none, "1025"); ok(one.call(many.slice(0, 1024), "x", Vector2i(32, 32))[0].rows.size() == 1024, "1024"); ok(one.call([]) == none and one.call([b1], "x", Vector2i(33, 8)) == none and one.call([b1], "x", Vector2i(8, 0)) == none, "no rows, no size")
	ok(one.call([b1], "A\n[b]" + "o".repeat(60))[0].name == "Ab" + "o".repeat(30), "a clean name"); ok(one.call([b1], " \t[]\u202e ")[0].name == "Tablet", "or a plain one")
	for q in [{}, {size = 3, rows = []}, {size = Vector2i(3, 3), rows = 5}, {size = Vector2i(3, 3), rows = [5, [], ["belt1", "a", 0, 0, "", ""], ["belt1", 0, 0, 0, 5, ""]]}]: ok(Pattern.sound(q) == none, "%s" % q)
	# the largest there is
	@warning_ignore("integer_division")
	many = []; var kinds := ["belt1", "belt2", "splitter", "sorter", "tunnel", "port", "wall", "turret"]; for i in 1024: var k: String = kinds[r.randi() % 8]; many.append([k, i % 32, i / 32, r.randi() % 4, str(Data.PORT_KEEP[r.randi() % 4]) if k == "port" else "", String(Data.ITEMS.keys()[r.randi() % Data.ITEMS.size()]) if k in ["port", "sorter"] else ""])
	x = Pattern.to_text({name = "x", size = Vector2i(32, 32), rows = many}); note_("1024 pieces in %d letters" % x.length()); ok(x.length() < Data.TABLET.text and Pattern.from_text(x) == [{name = "x", size = Vector2i(32, 32), rows = many}, 0], "and it fits")
func price_(bs: Array) -> Dictionary:
	var r := {}; for b in bs: for k in b.def.cost: r[k] = r.get(k, 0) + b.def.cost[k]
	return r
func test_tablets() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var told: Array = q[1]; var t = s.parts.tablets; eden(s, Vector2i(10, 10)); var heard := Probe_.new(); s.add_part("probe", heard)
	s.request(1, "carve", ["Mill", Rect2i(10, 18, 10, 2)]); ok(t.list.size() == 1 and t.list[0].n == 9 and t.list[0].name == "Mill" and t.list[0].by == "A", "carved: %s" % [t.heads()]); ok(told_(told, "tablets") == [["tablets", [[1, "Mill", "A", 10, 2, 9, true, 0, true]], 1], ["tablets", [[1, "Mill", "A", 10, 2, 9, true, 0, false]], 2]] and s.views.welcome(2).parts.tablets == {heads = t.heads(s.players[2])}, "and all know"); told.clear()
	s.request(1, "tablet_lay", [1, Vector2i(-30, 10), 1]); run(s, 0.2); var chest: Factory.B = s.fac.at(Vector2i(-30, 18)); ok(chest and chest.type == "crate", "laid on its side"); ok(s.fac.at(Vector2i(-29, 10)).filter == "ore_fe" and s.fac.at(Vector2i(-29, 10)).recipe == "0" and s.fac.at(Vector2i(-30, 14)).recipe == "plate", "with what was set")
	ok(told_(told, "tablet_laid") == [["tablet_laid", [9, 0, 20.0, 1, [Vector2i(-30, 10), 1]], 1]], "told to who asked: %s" % [told_(told, "tablet_laid")]); var tale: Array = heard.told.filter(func(h): return h[0] == "built"); ok(tale.size() == 1 and tale[0].slice(0, 2) == ["built", "A"] and tale[0][2].slice(0, 2) == ["crate", 9] and tale[0][2][2].values().reduce(func(a, b): return a + b) == 9, "one happening, by the dearest piece: %s" % [tale]); run(s, 40); ok(chest.inv.get("plate", 0) > 5, "the turned line smelts: %s" % chest.inv)
	var msg: Array = told_(told, "blay"); ok(msg.size() == 1 and msg[0][2] == 0, "one message"); var rows: Array = bytes_to_var(msg[0][1][0].decompress(msg[0][1][1], FileAccess.COMPRESSION_DEFLATE)); ok(rows.size() == 9 and rows.all(func(r): var b: Factory.B = s.fac.all[r[0]]; return r == [b.id, b.type, b.pos, b.rot, b.recipe, b.filter]), "with every piece")
	s.request(2, "tablet_read", [1]); var got: Array = told_(told, "tablet")[-1]; ok(got[2] == 2 and Pattern.unpack(got[1][1].decompress(got[1][2], FileAccess.COMPRESSION_DEFLATE))[0].rows.size() == 9, "the body for who asks")
	# the price, what is in the way and what they cannot build
	s = crew_(["A"])[0]; t = s.parts.tablets; still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 2]); run(s, 1.0)
	ok(s.fac.all.size() == n0 * 2 - 1 and spent_goods_(had, s) == price_(s.fac.all.values().slice(n0)), "paid to the plate: %s" % spent_goods_(had, s)); ok(not s.beds.has("A"), "it is nobody's bed"); ok(s._cap == s.hub_cap() and s.fac.count.rack == 2, "the shelves count")
	had = s.storage.duplicate(); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(13, 10), 0]); run(s, 1.0); var new := s.fac.all.values().slice(n0); ok(new.size() > 5 and new.size() < 35 and spent_goods_(had, s) == price_(new), "over itself, three on: %d of 38, paid for as many" % new.size())
	had = s.storage.duplicate(); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); s.request(1, "tablet_lay", [1, Vector2i(200, 10), 0]); s.request(1, "tablet_lay", [1, Vector2i(-40, 40), Pattern.WAYS]); s.request(1, "tablet_lay", [2, Vector2i(-40, 40), 0]); s.request(1, "tablet_lay", []); s.request(1, "tablet_lay", ["1", 0, 0]); run(s, 1.0); ok(s.fac.all.size() == n0 and s.storage == had, "nothing to lay, too far, no such way, no such tablet, nonsense")
	q = crew_(["A"]); s = q[0]; told = q[1]; eden(s, Vector2i(10, 10)); s.request(1, "carve", ["All", Rect2i(10, 10, 20, 14)]); s.techs.erase("sorting"); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 0]); run(s, 1.0); ok(s.fac.count.sorter == 1 and s.fac.count.tunnel == 2 and s.fac.all.size() == 2 * n0 - 1 - 3 and s.fac.indoors(Vector2i(-39, 11)), "what nobody learned is missing, the rest stands"); ok(told_(told, "tablet_laid")[0][1].slice(0, 3) == [n0 - 4, 3, 20.0], "and is counted: %s" % [told_(told, "tablet_laid")])
	s.storage.wire = 0; s.storage.gear = 1; had = s.storage.duplicate(); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 40), 0]); run(s, 0.1); ok(told_(told, "tablet_short") == [["tablet_short", [1, {wire = 8, gear = 1}, [Vector2i(-40, 40), 0]], 1]], "what is missing: %s" % [told_(told, "tablet_short")]); ok(s.fac.all.size() == n0 and s.storage.wire == 0 and s.storage.gear == 1 and s.storage.plate >= had.plate, "nothing paid, nothing built")
	# whoever is refused hears of it, whatever the reason, or their light would hang on
	s.storage.wire = 9000; s.storage.gear = 9000; told.clear(); var why := {far = [1, Vector2i(400, 10), 0], full = [1, Vector2i(10, 10), 0], turn = [1, Vector2i(-40, 40), Pattern.WAYS], gone = [9, Vector2i(-40, 40), 1]}
	for k in why: s.request(1, "tablet_lay", why[k]); ok(told_(told, "tablet_short") == [["tablet_short", [why[k][0], {}, why[k].slice(1)], 1]], "refused and told, %s: %s" % [k, told_(told, "tablet_short")]); told.clear()
	s.harm.kill_player(s.players[1]); told.clear(); s.request(1, "tablet_lay", [1, Vector2i(-40, 40), 0]); ok(told_(told, "tablet_short").size() == 1 and s.parts.tablets.jobs.is_empty(), "the fallen, too")
	# as much as there may be
	@warning_ignore("integer_division")
	q = crew_(["A"]); s = q[0]; told = q[1]; t = s.parts.tablets; for i in 1024: s.fac.add("belt1", Vector2i(10 + i % 32, 10 + i / 32), 0)
	s.request(1, "carve", ["Empty", Rect2i(-20, 10, 4, 4)]); s.request(1, "carve", ["Wide", Rect2i(10, 10, 33, 3)]); s.request(1, "carve", ["Far", Rect2i(200, 10, 3, 3)]); ok(t.list.is_empty() and told_(told, "toast")[-1][1][0] == "No building is completely inside", "not nothing, not too wide, not too far")
	s.request(1, "carve", ["Sea", Rect2i(10, 10, 32, 32)]); ok(t.list.size() == 1 and t.list[0].n == 1024, "1024 go in"); for b in s.fac.all.values(): s.fac.remove(b)
	s.old_hub(); s.storage.plate = 1024; t.patience = 0; var t0 := Time.get_ticks_usec(); s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); note_("1024 ordered in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0)); ok(s.storage.plate == 1024, "a large one is not paid before all of it is asked"); for i in 4: s.tick()
	ok(s.fac.belts == 0 and s.storage.plate == 0, "asked in 4 ticks, then paid: %d" % s.storage.plate); s.tick(); ok(s.fac.belts == 64, "64 after one more, %d" % s.fac.belts); for i in 14: s.tick()
	ok(s.fac.belts == 960 and told_(told, "tablet_laid").is_empty(), "960 after 15"); s.tick(); ok(s.fac.belts == 1024 and told_(told, "tablet_laid")[0][1].slice(0, 3) == [1024, 0, 20.0], "all after 16"); ok(told_(told, "ach").size() < 60, "without telling of every stream")
	s.request(1, "carve", ["Sea", Rect2i(10, 10, 32, 32)]); for i in 5: s.fac.add("floor", Vector2i(-20 + i, 10), 0); s.fac.add("roof", Vector2i(-20 + i, 10), 0)
	@warning_ignore("integer_division")
	for i in 1100: s.fac.add("floor" if i % 2 else "roof", Vector2i(-60 + i / 2 % 32, 10 + i / 64), 0)
	told.clear(); s.request(1, "carve", ["Too much", Rect2i(-60, 10, 32, 32)]); ok(t.list.size() == 2 and told_(told, "toast")[0][1][0].begins_with("Too much for one tablet: 1100 of 1024"), "1100 do not: %s" % [told_(told, "toast")])
	# the list
	run(s, 1.1); s.request(1, "tablet_paste", ["EDEN1.nothing"]); ok(told_(told, "toast")[-1][1][0] == "This text is not a tablet", "no tablet"); s.request(1, "tablet_paste", [7]); s.request(1, "tablet_paste", []); var one := {name = "Gift [b]", size = Vector2i(3, 3), rows = [["wall", 0, 0, 0, "", ""], ["what", 1, 0, 0, "", ""], ["hub", 1, 0, 0, "", ""]]}
	run(s, 1.1); s.request(1, "tablet_paste", [Pattern.to_text(one)]); ok(t.list[-1].n == 1 and t.list[-1].name == "Gift b" and told_(told, "toast")[-1][1][0] == "2 unknown pieces left out", "from a stranger: %s" % [t.heads()[-1]]); while t.list.size() < 40: t._add(one, "A")
	run(s, 1.1); s.request(1, "tablet_paste", [Pattern.to_text(one)]); s.request(1, "carve", ["Sea", Rect2i(10, 10, 32, 32)]); ok(t.list.size() == 40 and told_(told, "toast")[-1][1][0] == "40 tablets are carved. Erase one first", "forty"); s.request(1, "tablet_erase", [5]); s.request(1, "tablet_erase", [5]); ok(t.list.size() == 39 and t._find([5]).is_empty(), "one erased")
	run(s, 1.1); s.request(1, "tablet_paste", [Pattern.to_text(one)]); ok(t.list[-1].id == 41, "no number is used twice"); s.harm.kill_player(s.players[1]); s.request(1, "tablet_erase", [6]); ok(t.list.size() == 40, "not by the fallen")
func test_shelf() -> void:
	var was := Shelf.dir; Shelf.dir = "user://test_shelf/"; wipe_("user://test_shelf"); var l := Shelf.new(); l.look(); l.settle(); ok(l.all().is_empty() and l.folders().is_empty(), "nothing yet")
	var t := {name = "Mill", size = Vector2i(3, 3), rows = [["wall", 0, 0, 0, "", ""], ["belt1", 1, 1, 2, "", ""]]}
	ok(l.put(t) and l.put(t, "Iron") and names_(l) == [["Iron", "Mill"], ["", "Mill"]] and l.folders() == ["Iron"], "kept: %s %s" % [names_(l), l.trouble]); ok(l.has(t) and FileAccess.file_exists("user://test_shelf/Mill.txt") and FileAccess.file_exists("user://test_shelf/Iron/Mill.txt"), "as files")
	ok(Pattern.from_text(FileAccess.get_file_as_string("user://test_shelf/Mill.txt"))[0] == t, "as the text one passes round"); var again := Shelf.new(); again.look(); again.settle(); ok(again.all().size() == 2 and Shelf.same(again.all()[0].tablet, t) and again.all()[0].folder == "Iron", "and read back: %s" % [names_(again)])
	# names that no system takes, or that lead somewhere else
	for q in [["CON", "_CON"], ["com1.old", "_com1.old"], ["a/b\\c:d*e?f\"g<h>i|j", "a b c d e f g h i j"], ["..", "Tablet"], ["../../x", "x"], ["dots...  ", "dots"], [".hidden", "hidden"], ["Fine", "Fine"]]: ok(Shelf.safe(q[0]) == q[1], "%s becomes %s" % [q[0], Shelf.safe(q[0])])
	t.name = "mill"; ok(l.put(t) and l.find("user://test_shelf/mill 2.txt").name == "mill", "a clash, whatever the case: %s" % [DirAccess.get_files_at("user://test_shelf")]); t.name = "CON"; ok(l.put(t, "../..") and l.folders() == ["Iron", "Tablet"] and l.all().any(func(e): return e.name == "CON" and e.file.begins_with("user://test_shelf/Tablet/_CON")), "nothing leads outside: %s" % [l.all().map(func(e): return e.file)])
	# what is no tablet stays as it is, and is not listed
	var junk := {"user://test_shelf/notes.txt": "buy more plates", "user://test_shelf/huge.txt": "EDEN1." + "A".repeat(Data.TABLET.text * 3), "user://test_shelf/bytes.txt": char(1) + char(2), "user://test_shelf/Iron/torn.txt": "EDEN1.abc"}
	for k in junk: put_file_(k, junk[k])
	var count := l.all().size(); quiet_("reading what is none", func(): l.look(); l.settle()); ok(l.all().size() == count, "none of them listed: %d, %d" % [l.all().size(), count])
	# a file that is dropped in shows up at the next look
	put_file_("user://test_shelf/from a friend.txt", Pattern.to_text({name = "Gift", size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]})); l.look(); l.settle(); ok(l.all().any(func(e): return e.name == "Gift" and e.folder == ""), "dropped in: %s" % [names_(l)])
	# rename, move, erase
	var mill: Dictionary = l.find("user://test_shelf/Mill.txt"); ok(l.rename(mill.file, "Press") and FileAccess.file_exists("user://test_shelf/Press.txt") and not FileAccess.file_exists("user://test_shelf/Mill.txt") and l.find("user://test_shelf/Press.txt").tablet.name == "Press", "renamed: %s" % l.trouble)
	ok(Pattern.from_text(FileAccess.get_file_as_string("user://test_shelf/Press.txt"))[0].name == "Press", "in the text too"); ok(l.rename("user://test_shelf/Press.txt", "PRESS") and l.find("user://test_shelf/PRESS.txt") and DirAccess.get_files_at("user://test_shelf").has("PRESS.txt") and not DirAccess.get_files_at("user://test_shelf").has("Press.txt"), "only the case: %s" % [DirAccess.get_files_at("user://test_shelf")])
	ok(l.move("user://test_shelf/PRESS.txt", "iron") and FileAccess.file_exists("user://test_shelf/Iron/PRESS.txt"), "into a folder that is there, under any case: %s %s" % [l.trouble, l.folders()]); ok(l.erase("user://test_shelf/Iron/PRESS.txt") and l.erase("user://test_shelf/Iron/Mill.txt") and not "Iron" in l.folders() and FileAccess.file_exists("user://test_shelf/Iron/torn.txt"), "a folder with none goes, what is in it stays")
	var tab: String = l.all().filter(func(e): return e.folder == "Tablet")[0].file; ok(l.move(tab, "") and not DirAccess.dir_exists_absolute("user://test_shelf/Tablet"), "an empty directory goes")
	# somebody changes a file meanwhile
	put_file_("user://test_shelf/from a friend.txt", "my shopping list"); ok(not l.erase("user://test_shelf/from a friend.txt") and FileAccess.get_file_as_string("user://test_shelf/from a friend.txt") == "my shopping list" and l.trouble != "", "not erased: %s" % l.trouble)
	# a write that fails
	Shelf.dir = "user://test_shelf/notes.txt/"; var bad := Shelf.new(); ok(not bad.put(t) and bad.trouble != "" and bad.all().is_empty(), "nowhere to write: %s" % bad.trouble); Shelf.dir = "user://test_shelf/"
	# as many as there may be
	while l.all().size() < Data.TABLET.shelf: l._list.append(l.all()[0])
	ok(not l.put(t) and l.trouble == "your shelf is full", "full")
	wipe_("user://test_shelf"); Shelf.dir = was
## Who may erase one may rename it and carve it anew. The heads need not change for a new pattern, so it is said.
func test_tablet_rename_redraw() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var t = s.parts.tablets; still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); var head: Array = t.heads(s.players[1])[0]; var body: PackedByteArray = t.list[0].body; heard.clear()
	s.request(2, "tablet_name", [1, "Mine"]); s.request(2, "tablet_redraw", [1, Rect2i(10, 10, 8, 8)]); ok(t.list[0].name == "House" and t.list[0].body == body and told_(heard, "tablets").all(func(m): return m[2] == 2) and told_(heard, "tablet_anew") == [["tablet_anew", [1], 2], ["tablet_anew", [1], 2]], "not a friend's, who is told how it is: %s" % [heard]); heard.clear()
	s.request(1, "tablet_name", [1, "Home [b]"]); ok(t.list[0].name == "Home b" and Pattern.unpack(t._raw(t.list[0]))[0].name == "Home b" and Pattern.unpack(t._raw(t.list[0]))[0].rows == Pattern.unpack(body.decompress(Data.TABLET.raw, FileAccess.COMPRESSION_DEFLATE))[0].rows, "renamed, the pieces stay"); ok(told_(heard, "tablets").size() == 2 and told_(heard, "tablets")[0][1][0].slice(0, 3) == [1, "Home b", "A"], "all are told")
	# laying goes on with the old pattern
	heard.clear(); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 0]); s.tick(); var id: int = t.list[0].id
	s.fac.add("wall", Vector2i(30, 30), 0); s.fac.add("wall", Vector2i(31, 30), 0); s.players[1].pos = s.terrain.at(Vector2(62, 62)); var size: Vector2i = t.list[0].size
	s.request(1, "tablet_redraw", [1, Rect2i(30, 30, 8, 8)]); ok(t.list[0].id == id and t.list[0].name == "Home b" and t.list[0].by == "A" and t.list[0].n == 2 and t.list[0].size == size and t.list[0].whole, "another pattern, the same tablet: %s" % [t.heads(s.players[1])]); ok(told_(heard, "tablet_anew") == [["tablet_anew", [1], 0]], "told, though size is the same"); run(s, 2.0); ok(told_(heard, "tablet_laid")[-1][1][0] == head[5], "what was being laid is the old one: %s" % [told_(heard, "tablet_laid")])
	heard.clear(); body = t.list[0].body; s.request(1, "tablet_redraw", [1, Rect2i(50, 50, 4, 4)]); ok(t.list[0].body == body and told_(heard, "toast")[0][1][0] == "No building is completely inside" and told_(heard, "tablet_anew") == [["tablet_anew", [1], 1]], "an empty frame changes nothing, and they read it again")
	heard.clear(); s.request(1, "tablet_redraw", [1, Rect2i(400, 400, 4, 4)]); s.request(1, "tablet_redraw", [9, Rect2i(10, 10, 4, 4)]); s.request(1, "tablet_redraw", [1]); s.request(1, "tablet_name", [1, 7]); ok(t.list[0].body == body and t.list[0].name == "Home b", "too far, gone, nonsense")
	s.harm.kill_player(s.players[1]); heard.clear(); s.request(1, "tablet_name", [1, "Late"]); ok(t.list[0].name == "Home b" and told_(heard, "tablets").size() == 1, "nor by the fallen, who see it as it is")
## Who may do away with a tablet for good: whoever carved it, and whoever runs the world. Everybody reads who it was.
func test_tablet_erase() -> void:
	var A := "00000000000000aa"; var B := "00000000000000bb"; var C := "00000000000000cc"; var heard := []; var now := [1.8e9]
	var open := func(world: Sim, given: bool) -> Sim: world.dedicated = given; world.raid_t = 1e9; world.storm_t = 1e9; world.wall = (func(): return now[0]); world.emit = (func(m, d, to = 0): heard.append([m, d, to])); return world
	var may := func(peer: int) -> Array: var l := told_(heard, "tablets").filter(func(m): return m[2] == peer); return l[-1][1].map(func(h): return h[8]) if l else []
	var news := func() -> Array: return told_(heard, "toast").filter(func(m): return m[2] == 0).map(func(m): return m[1][0])
	var s: Sim = open.call(sim(), false); var t = s.parts.tablets; s.join(1, "Host"); s.join(2, "Ann", B); s.join(3, "Ben", C); still(s, Vector2i(10, 10)); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(28, 28))
	for r in [[2, "Mill"], [2, "House {x}"], [3, "Hall"], [1, "Own"]]: s.request(r[0], "carve", [r[1], Rect2i(10, 10, 8, 8)])
	ok(t.list.map(func(x): return x.name) == ["Mill", "House {x}", "Hall", "Own"], "four: %s" % [t.heads(s.players[1])]); ok(may.call(1) == [true, true, true, true] and may.call(2) == [true, true, false, false] and may.call(3) == [false, false, true, false], "each is told what they may: %s, %s, %s" % [may.call(1), may.call(2), may.call(3)])
	ok(s.views.welcome(3).parts.tablets.heads.map(func(h): return h[8]) == [false, false, true, false], "also who joins"); ok(not str(heard).contains(s.roster.folk_key(B)) and not str(s.views.welcome(3)).contains(s.roster.folk_key(B)), "and by what one is known here is not told")
	heard.clear(); s.request(3, "tablet_erase", [1]); ok(t.list.size() == 4 and news.call().is_empty(), "not a friend's"); ok(told_(heard, "tablets").map(func(m): return m[2]) == [3] and may.call(3).size() == 4, "their page has it again: %s" % [heard])
	s.request(2, "tablet_erase", [2]); s.request(1, "tablet_erase", [1]); ok(t.list.size() == 2 and news.call() == ["Ann erased the tablet House (x)", "Host erased the tablet Mill"], "its carver, and the host: %s" % [news.call()])
	# another name, a save, another garden
	s.leave(3); s.join(4, "Benjamin", C); s.request(4, "carve", ["New", Rect2i(10, 10, 8, 8)]); var w: Sim = open.call(Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))), false); t = w.parts.tablets; w.join(1, "Host"); w.join(2, "Ann", B); w.join(5, "Benny", C); heard.clear(); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 3, "Ann still may not"); w.request(5, "tablet_erase", [3]); ok(t.list.size() == 2 and news.call() == ["Benny erased the tablet Hall"], "whoever carved it is known under any name: %s" % [news.call()])
	var row: Dictionary = t.cargo()[1]; t = Sim.new(5).parts.tablets; t.unload(row); ok(t.list.any(func(x): return x.own == w.roster.folk_key(C)), "and in the next garden")
	# on a server there is no host. Who has the hour may, but not behind the back of whoever is there
	w = open.call(Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))), true); t = w.parts.tablets; w.stays.clear(); w.join(2, "Ann", B); w.join(3, "Ben", C); w.join(1, "One", A); heard.clear(); w.request(1, "tablet_erase", [3]); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 3, "nobody else's, whatever their number")
	w.stays[w.roster.folk_key(B)][0] = Data.FLOOD.played; run(w, 1.1); ok(may.call(2) == [false, true, false], "the hour is enough for what nobody known has carved, but not while the carver plays: %s" % [may.call(2)]); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 3, "nor is it done")
	w.leave(3); run(w, 1.1); ok(may.call(2) == [true, true, true] and may.call(1) in [[], [false, false, false]], "they are gone, and she is told what she may now: %s, %s" % [may.call(2), may.call(1)]); w.request(1, "tablet_erase", [3]); ok(t.list.size() == 3, "not whoever came today"); w.join(6, "Ben", C); run(w, 1.1); ok(may.call(2) == [false, true, false], "and he is back"); w.leave(6); heard.clear(); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 2 and news.call() == ["Ann erased the tablet Hall"], "now it is")
	heard.clear(); run(w, 3.0); ok(told_(heard, "tablets").size() <= 2, "nothing is said again and again: %d" % told_(heard, "tablets").size())
	# from before it was kept who carved it, and nonsense
	for q in [null, 7, "x", "zzzzzzzzzzzzzzzz"]:
		var d: Dictionary = s.to_save().duplicate(true); for x: Dictionary in d.parts.tablets.list: x.erase("own"); if q != null: x.own = q
		for given in [false, true]:
			w = open.call(Sim.from_save(d.duplicate(true)), given); t = w.parts.tablets; w.join(1, "Host" if not given else "One", A); w.join(2, "Ann", B); w.join(3, "Ben", C); w.stays[w.roster.folk_key(A)] = [0.0, now[0]]; w.stays[w.roster.folk_key(B)] = [Data.FLOOD.played, now[0]]; w.stays[w.roster.folk_key(C)] = [0.0, now[0]]
			w.request(3, "tablet_erase", [3]); ok(t.list.size() == 3, "carved by nobody knows whom, not by just anybody, %s" % [q]); w.request(2 if given else 1, "tablet_erase", [3]); ok(t.list.size() == 2, "but by %s" % ["who has the hour" if given else "the host"])
## One as large as may be is asked a part a tick. Meanwhile somebody builds there, takes it back, or the stores run dry.
func test_tablet_large() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var t = s.parts.tablets; var rows: Array = load("res://scripts/client/stage.gd").hall(16)
	t._add(Pattern.sound({name = "Hall", size = Vector2i(16, 16), rows = rows})[0], "A"); var count: int = rows.size(); for k in Data.ITEMS: s.storage[k] = 90000
	var at := Vector2i(10, 10); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); var full := Pattern.cost(rows, PackedByteArray(range(count).map(func(_i): return Pattern.FREE)))
	s.request(1, "tablet_lay", [1, at, 0]); s.tick(); ok(s.fac.shell.is_empty() and s.storage == had, "asked in part, nothing dreamt is left"); s.request(1, "tablet_back", []); run(s, 1.0); ok(s.fac.all.size() == n0 and s.storage == had and t.jobs.is_empty() and told_(heard, "tablet_laid") == [["tablet_laid", [0, 0, 0.0, 1, [at, 0]], 1]], "taken back before it was paid: %s" % [told_(heard, "tablet_laid")]); heard.clear()
	s.request(1, "tablet_lay", [1, at, 0]); s.tick(); s.request(2, "build", ["belt1", at + Vector2i(9, 9), 0]); run(s, 4.0); var stands: int = s.fac.all.size() - n0 - 1; var gone: Array = told_(heard, "tablet_laid")[-1][1];
	ok(stands == gone[0] and stands + gone[1] == count and gone[1] == 258, "without the floor under the stream no finished room, so no shelves: %s" % [gone]); var spent := spent_goods_(had, s); ok(spent == price_(s.fac.all.values().slice(n0)), "and paid to the plate: %s" % spent)
	heard.clear(); var at2 := Vector2i(10, 30); s.request(1, "tablet_lay", [1, at2, 1]); s.tick(); s.storage.plate = 5; had = s.storage.duplicate(); n0 = s.fac.all.size(); run(s, 1.0); ok(told_(heard, "tablet_short") == [["tablet_short", [1, {plate = full.plate - 5}, [at2, 1]], 1]] and s.fac.all.size() == n0 and s.storage == had, "the stores ran dry while it was asked: %s" % [told_(heard, "tablet_short")])
	s.storage.plate = 90000; heard.clear(); s.request(1, "tablet_lay", [1, at2, 0]); s.request(2, "tablet_lay", [1, at2, 0]); had = s.storage.duplicate(); run(s, 6.0); ok(s.fac.all.size() == n0 + count and told_(heard, "tablet_short") == [["tablet_short", [1, {}, [at2, 0]], 2]] and spent_goods_(had, s) == full, "two in one place: the first lays, the second hears no and pays nothing: %s" % [told_(heard, "tablet_short")])
	heard.clear(); s.request(2, "tablet_lay", [1, Vector2i(-40, 30), 0]); s.leave(2); run(s, 4.0); ok(t.jobs.is_empty(), "who leaves blocks nobody")
## A hall that one stream keeps open, the worst there is to ask about: every shelf wants to know whether its room is closed.
func test_tablet_open_hall() -> void:
	var S: GDScript = load("res://scripts/client/stage.gd"); var rows: Array = S.hall(17); var most := {false: 0, true: 0}; var laid := {}
	for hole in [false, true]:
		var q := crew_(["A"]); var world: Sim = q[0]; for k in Data.ITEMS: world.storage[k] = 90000
		world.parts.tablets._add({name = "Hall", size = Vector2i(18, 18), rows = rows}, "A"); if hole: world.fac.add("belt1", Vector2i(18, 18), 0)
		world.parts.tablets.patience = 0; world.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); while world.parts.tablets.jobs: var u: int = world.fac.walked; world.parts.tablets.tick(0.1); most[hole] = maxi(most[hole], world.fac.walked - u)
		laid[hole] = told_(q[1], "tablet_laid")[-1][1][0]
	ok(most[true] < 10 * 289 and most[false] < 10 * 289, "rooms are remembered: the hall of 289 tiles is walked through a few times a tick, not for every tile in it: %s" % most); ok(laid[false] == rows.size() and laid[true] == rows.size() - 291, "laid %s of %d" % [laid, rows.size()])
	# the limit of time: with next to none the host still comes to the end, only later
	var z := crew_(["A"]); for k in Data.ITEMS: z[0].storage[k] = 90000
	z[0].parts.tablets._add({name = "Hall", size = Vector2i(18, 18), rows = rows}, "A"); z[0].parts.tablets.patience = 1; z[0].request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); var ticks := 0; while z[0].parts.tablets.jobs and ticks < 3000: ticks += 1; z[0].parts.tablets.tick(0.1)
	ok(ticks > 20 and told_(z[1], "tablet_laid")[-1][1][0] == rows.size(), "all laid, after %d ticks" % ticks)
	# what is remembered of rooms is what one would find by looking anew
	var s := sim(); var r := RandomNumberGenerator.new(); r.seed = 4; var no := 0
	for round_ in 6:
		var f := s.fac; for b in f.all.values(): f.remove(b)
		for y in 14: for x in 14: for type in ["floor", "roof"]: if r.randf() < 0.93: f.add(type, Vector2i(x, y), 0)
		for i in 160: f.add(["panel", "panel", "panel", "door"][r.randi() % 4], Vector2i(r.randi() % 14, r.randi() % 14), r.randi() % 2)
		var seen := {}; for y in range(-1, 15): for x in range(-1, 15): seen[Vector2i(x, y)] = f.indoors(Vector2i(x, y))
		for t in seen: f._rooms.clear(); if f.indoors(t) != seen[t]: no += 1
	ok(no == 0, "%d tiles remembered wrongly" % no)
## Somebody asks without end. Four of theirs wait at most, so nobody else has to.
func test_tablet_many() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var t = s.parts.tablets; for k in Data.ITEMS: s.storage[k] = 9000000
	t._add({name = "Hall", size = Vector2i(18, 18), rows = load("res://scripts/client/stage.gd").hall(17)}, "A"); t._add({name = "One", size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]}, "A")
	for i in 200: s.request(2, "tablet_lay", [1, Vector2i(-10 + i % 7, -40), i % 4])
	ok(t.jobs.size() == 4 and told_(heard, "tablet_short").size() == 196, "four wait: %d" % t.jobs.size()); ok(told_(heard, "toast").filter(func(m): return m[2] == 2).size() <= 1, "and they are told once"); s.request(1, "tablet_lay", [2, Vector2i(10, 10), 0]); ok(t.jobs.size() == 5, "others are not kept from it"); for i in 4: s.request(2, "tablet_back", [])
	s.request(2, "tablet_lay", [2, Vector2i(12, 10), 0]); ok(t.jobs.filter(func(j): return not j.has("back")).size() == 2, "taken back, there is room again")
	run(s, 3.0); heard.clear(); s.storage.plate = 0; var u: int = t._eager.size(); for i in 50: s.request(2, "tablet_lay", [2, Vector2i(20 + i, 10), 0])
	ok(u == 0 and told_(heard, "tablet_short").size() == 46 and t.jobs.size() == 4, "what is refused at once is asked at once only once a tick: %d, %d wait" % [told_(heard, "tablet_short").size(), t.jobs.size()])
## Words that are nearly numbers, names that are hardly writing, bodies with any byte changed: not one line in the log.
func test_tablet_quiet() -> void:
	var e := Ear_.new(); OS.add_logger(e); push_warning("this line belongs to the test"); OS.remove_logger(e); ok(e.heard.size() == 1, "the ear hears")
	@warning_ignore("integer_division")
	var ports := []; for i in 1024: ports.append(["port", i % 32, i / 32, 0, "9".repeat(200), ""])
	var x := Pattern.to_text({name = "x", size = Vector2i(32, 32), rows = ports}); note_("%d letters" % x.length()); var got := [[]]; quiet_("two hundred nines", func(): got[0] = Pattern.from_text(x)); ok(got[0][1] == 0 and got[0][0].rows.size() == 1024 and got[0][0].rows.all(func(result): return result[4] == ""), "cleaned")
	for w in ["9".repeat(19), "-" + "9".repeat(30), "0060", "+60", "60.0", "6e1", "0x3C", "60 ", "\u0661", "res://scripts/sim/sim.gd"]:
		for type in ["port", "smelter", "sorter", "belt1"]: quiet_("%s as recipe and filter of %s" % [w, type], func(): got[0] = Pattern.sound({name = w, size = Vector2i(4, 4), rows = [[type, 0, 0, 0, w, w]]})); ok(got[0][0].rows[0].slice(4) == ["", ""], "and not kept")
	for k in Data.PORT_KEEP: ok(Pattern.sound({name = "x", size = Vector2i(4, 4), rows = [["port", 0, 0, 0, str(k), "plate"]]})[0].rows[0][4] == str(k), "%d is one" % k)
	var s := sim(); eden(s, Vector2i(10, 10)); var raw := Pattern.pack(Pattern.take(s.fac, Rect2i(10, 10, 20, 14))); var r := RandomNumberGenerator.new(); r.seed = 9; var fuzz := func() -> void:
		for i in 3000:
			var b := raw.duplicate(); for k in r.randi_range(1, 4): b[r.randi() % b.size()] = r.randi() % 256
			Pattern.unpack(b)
		for i in 300:
			var w := "EDEN1."; for k in r.randi_range(0, 60): w += char(r.randi_range(1, 0xD7FF)) if i % 2 else "Zz-_09"[r.randi() % 6]
			Pattern.from_text(w)
	quiet_("changed bodies and letters", fuzz)
	# whatever a client asks for
	s.raid_t = 1e9; s.join(1, "A"); s.join(2, "B"); s.request(1, "carve", ["x", Rect2i(10, 10, 20, 14)]); s.request(1, "tablet_up", [1]); var far := 0x7FFFFFFF; var odd := [null, 0, -1, 1, 1 << 62, NAN, INF, "", "1", "9".repeat(300), &"x", Vector2i(far, -far - 1), Vector2(NAN, INF), Rect2i(far, far, far, far), Rect2i(10, 10, -5, 5), Rect2i(-far, 0, 3, 3), [], {}, PackedByteArray([1]), true]
	quiet_("odd requests", func(): for act in ["carve", "tablet_read", "tablet_lay", "tablet_kneel", "tablet_up", "tablet_give", "tablet_paste", "tablet_what", "tablet_"]: for a in odd: for b in odd: s.request(1, act, [a, b, 1]))
	for count in [PackedInt32Array([0xD800, 65]), PackedInt32Array([0xDFFF]), PackedInt32Array([0x10FFFF, 0xFFFE]), PackedInt32Array([1, 27, 91, 0x202E])]:
		var called: String = count.to_byte_array().get_string_from_utf32(); quiet_("a name of %s" % [count], func(): s.request(1, "carve", [called, Rect2i(10, 10, 20, 14)]))
	run(s, 1.0)
## Reading a text is work, and a torn one costs a line in the host's log: once a second for each.
func test_tablet_paste() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var t = s.parts.tablets; var x := Pattern.to_text({name = "x", size = Vector2i(3, 3), rows = [["wall", 0, 0, 0, "", ""]]})
	s.request(1, "tablet_paste", [x]); s.request(1, "tablet_paste", [x]); s.request(1, "tablet_paste", ["no"]); ok(t.list.size() == 1 and told_(q[1], "toast").all(func(m): return m[1][0] != "This text is not a tablet"), "one, and no word about the others"); s.request(2, "tablet_paste", [x]); ok(t.list.size() == 2, "B has a turn of their own")
	run(s, 0.8); s.request(1, "tablet_paste", [x]); ok(t.list.size() == 2, "not yet"); run(s, 0.4); s.request(1, "tablet_paste", [x]); ok(t.list.size() == 3, "a second later"); s.leave(1); ok(not t._pasted.has(1), "nothing of who left")
	var torn := PackedByteArray([0x78, 0x9c, 255, 255, 255, 255]); var c := Pattern.crc(torn); torn.resize(10); torn.encode_u32(6, c); var w := "EDEN1." + Pattern._base(torn); run(s, 1.1); var e := Ear_.new(); OS.add_logger(e); for i in 50: s.request(2, "tablet_paste", [w])
	OS.remove_logger(e); ok(e.heard.size() == 1, "fifty torn ones, %d lines" % e.heard.size())
func test_tablets_twice() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); s.join(2, "B"); still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); var had := s.storage.duplicate(); var n0 := s.fac.all.size()
	for i in 2: s.request(i + 1, "tablet_lay", [1, Vector2i(-40, 10), 0])
	run(s, 2.0); var paid := {}; for b in s.fac.all.values().slice(n0): for k in b.def.cost: paid[k] = paid.get(k, 0) + b.def.cost[k]
	ok(s.fac.all.size() > n0 and Data.ITEMS.keys().all(func(k): return had.get(k, 0) - s.storage.get(k, 0) == paid.get(k, 0)), "paid once for what stands")
	for i in 2: s.request(i + 1, "tablet_back", [])
	run(s, 2.0); ok(s.fac.all.size() == n0 and s.storage == had, "taken back to the last plate")
## Somebody builds where it is being laid, and a stream is never replaced.
func test_tablets_between() -> void:
	@warning_ignore("integer_division")
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var many := []; for i in 200: many.append(["belt1", i % 20, i / 20, 0, "", ""])
	s.request(1, "tablet_paste", [Pattern.to_text({name = "x", size = Vector2i(20, 20), rows = many})]); var had := s.storage.duplicate(); s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); s.tick(); ok(s.fac.belts == 64 and spent_goods_(had, s) == {plate = 200}, "all of it is paid at once")
	s.players[2].pos = s.terrain.at(Vector2(30, 30)); s.request(2, "build", ["belt2", Vector2i(12, 18), 1]); s.request(2, "build", ["wall", Vector2i(13, 18), 0]); var by: Factory.B = s.fac.at(Vector2i(12, 18)); run(s, 1.0); ok(s.fac.at(Vector2i(12, 18)) == by and s.fac.belts == 199, "B's stream stays"); ok(told_(q[1], "tablet_laid")[0][1].slice(0, 3) == [198, 2, 20.0], "two left out: %s" % [told_(q[1], "tablet_laid")])
	ok(spent_goods_(had, s) == {plate = 198 + 1 + 8, gear = 1}, "and given back: %s" % spent_goods_(had, s)); s.request(1, "tablet_back", []); run(s, 1.0); ok(s.fac.belts == 1 and spent_goods_(had, s) == {plate = 9, gear = 1}, "only what was laid is taken back")
	s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); run(s, 0.2); ok(s.fac.belts == 129, "half way: %d" % s.fac.belts); s.request(1, "tablet_back", []); ok(spent_goods_(had, s) == {plate = 9 + 128, gear = 1}, "what is not laid yet comes back at once"); run(s, 1.0); ok(s.fac.belts == 1 and spent_goods_(had, s) == {plate = 9, gear = 1} and s.parts.tablets.jobs.is_empty(), "the rest as it is taken up"); s.request(1, "tablet_back", []); run(s, 1.0); ok(s.fac.belts == 1, "once")
	s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 0]); s.leave(1); run(s, 1.0); ok(s.fac.belts == 1 + 198 + 200, "who leaves has paid"); s.join(4, "A"); s.request(4, "tablet_back", []); run(s, 1.0); ok(s.fac.belts == 1 + 198, "and may still take the last back")
func test_tablets_back() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var to := Vector2i(-40, 10); still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); var lay := func() -> void: s.request(1, "tablet_lay", [1, to, 0]); run(s, 0.2)
	lay.call(); run(s, 21.0); s.request(1, "tablet_back", []); run(s, 0.5); ok(s.fac.all.size() == 2 * n0 - 1, "too late"); s.request(2, "tablet_back", []); ok(s.parts.tablets.jobs.is_empty(), "nor what others laid"); for b in s.fac.all.values().slice(n0): s.fac.remove(b)
	s.storage = had.duplicate(); lay.call(); s.fac.at(to + Vector2i(5, 5)).inv = {plate = 30}; s.fac.at(to + Vector2i(4, 0)).hp = 10.0; s.request(1, "tablet_back", []); run(s, 0.2); ok(s.fac.all.size() == n0 and spent_goods_(had, s) == {plate = -30}, "with what was put in: %s" % spent_goods_(had, s)); ok(told_(q[1], "bunlay")[-1][1][0].size() == n0 - 1 and told_(q[1], "bdel").is_empty(), "told as one")
	s.storage = had.duplicate(); lay.call(); s.request(2, "remove", [s.fac.at(to + Vector2i(4, 0)).id]); s.fac.remove(s.fac.at(to + Vector2i(5, 0))); s.request(1, "tablet_back", []); run(s, 0.2); ok(s.fac.all.size() == n0 and spent_goods_(had, s) == {plate = 8}, "nothing is paid twice, nor for what was lost: %s" % spent_goods_(had, s))
	# B builds upon it: a chest on a floor holds that floor, a roof of B's that rests on A's walls comes down and is paid back
	s.storage = had.duplicate(); lay.call(); s.request(1, "remove", [s.fac.at(to).id]); s.players[2].pos = s.terrain.at(Vector2(to) * 2.0); s.request(2, "build", ["wall", to + Vector2i(1, 1), 0]); ok(s.fac.at(to + Vector2i(1, 1)) != null, "B builds in A's house"); s.request(2, "build", ["floor", to + Vector2i(-1, 1), 0]); s.request(2, "build", ["roof", to + Vector2i(-1, 1), 0]); ok(s.fac.piece(to + Vector2i(-1, 1), 1) != null, "and beside it")
	s.request(1, "tablet_back", []); run(s, 0.3); var stay := s.fac.all.values().slice(n0); ok(stay.map(func(b): return [b.type, b.pos - to]) == [["floor", Vector2i(1, 1)], ["wall", Vector2i(1, 1)], ["floor", Vector2i(-1, 1)]], "what B stands on stays: %s" % [stay.map(func(b): return [b.type, b.pos - to])]); ok(spent_goods_(had, s) == {plate = 1 + 8 + 1}, "and is paid for, what fell is not: %s" % spent_goods_(had, s))
## The curse on building costs reaches what a tablet lays, piece by piece as by hand, and taking it back pays what was paid.
func test_tablet_curse() -> void:
	var s: Sim = crew_(["A"])[0]; still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); s.parts.fruit.curses = {toil = 900.0}; s.mods_changed(); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 0]); run(s, 0.2); var due := {}
	for b: Factory.B in s.fac.all.values().slice(n0): var c := s.economy.cost_of(b.type); for k in c: due[k] = due.get(k, 0) + c[k]
	ok(s.fac.all.size() == 2 * n0 - 1 and spent_goods_(had, s) == due and due != price_(s.fac.all.values().slice(n0)), "half as much again: %s of %s" % [spent_goods_(had, s), due]); s.request(1, "tablet_back", []); s.parts.fruit.curses = {}; s.mods_changed(); run(s, 0.3); ok(s.fac.all.size() == n0 and spent_goods_(had, s).is_empty(), "all of it back, though the curse is lifted: %s" % spent_goods_(had, s))
func test_tablet_stone() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var t = s.parts.tablets; still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); s.request(1, "carve", ["Two", Rect2i(10, 10, 8, 8)]); heard.clear(); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; b.pos = a.pos + Vector3(3, 0, 0); var lines := func() -> Array: return told_(heard, "toast").map(func(m): return m[1][0])
	s.request(1, "tablet_up", [1]); ok(t.up == {1: 1} and told_(heard, "tablet_held") == [["tablet_held", [1], 1]] and t.heads()[0][7] == 1, "taken up"); s.request(2, "tablet_up", [1]); ok(t.up == {1: 1} and told_(heard, "tablet_held")[-1] == ["tablet_held", [0], 2], "not by two"); s.request(1, "tablet_up", [2]); ok(t.up == {1: 2}, "one at a time"); s.request(1, "tablet_up", [9]); ok(t.up == {1: 2} and told_(heard, "tablet_held")[-1][1] == [2], "none that is not there"); s.request(1, "tablet_up", [1])
	b.pos.x += 9.0; s.request(1, "tablet_give", [2]); ok(t.up == {1: 1}, "too far"); b.pos.x -= 9.0; s.request(1, "tablet_give", [1]); s.request(1, "tablet_give", [7]); b.vehicle = 5; s.request(1, "tablet_give", [2]); b.vehicle = 0; s.request(2, "tablet_up", [2]); s.request(1, "tablet_give", [2]); ok(t.up == {1: 1, 2: 2}, "not to somebody who drives or has one"); s.request(2, "tablet_down", [])
	s.request(1, "tablet_give", [2]); ok(t.up == {2: 1} and told_(heard, "tablet_held").slice(-2) == [["tablet_held", [0], 1], ["tablet_held", [1], 2]], "handed over"); s.request(2, "tablet_give", [1]); heard.clear()
	s.happen("smote", "B", ["B"]); ok(t.up == {1: 1}, "it was not A who was struck"); s.happen("smote", "B", ["A"]); ok(t.up.is_empty() and t.list.size() == 2 and not t.list[0].whole and t.list[1].whole, "broken, and still in the list"); ok(lines.call() == ["And B brake them beneath the mount."] and told_(heard, "toast")[0][2] == 0, "said of who did it: %s" % [lines.call()]); ok(told_(heard, "tablet_broke") == [["tablet_broke", [1, a.pos], 0]] and told_(heard, "tablets")[-1][1][0][6] == false, "all see it")
	s.request(1, "tablet_up", [1]); ok(t.up.is_empty(), "a broken one is not taken up"); s.request(1, "tablet_kneel", [1]); run(s, 3.0); s.request(1, "tablet_up", [1]); s.request(2, "tablet_up", [1]); ok(t.up.is_empty() and not t.list[0].whole, "not before it is carved, nor by who does not kneel"); run(s, 2.0); s.request(1, "tablet_up", [1]); ok(t.up == {1: 1} and t.list[0].whole, "carved again")
	heard.clear(); s.happen("thrown", "B", ["A"]); ok(lines.call() == ["And B brake them beneath the mount."], "thrown"); var again := func(p: int) -> void: s.request(p, "tablet_kneel", [1]); run(s, 5.0); s.request(p, "tablet_up", [1]); ok(t.up == {p: 1}, "up again"); heard.clear()
	again.call(1); s.happen("borne", "B", ["A"]); ok(t.up.is_empty() and not t.list[0].whole, "borne away"); heard.clear()
	again.call(1); s.harm.kill_player(a); ok(t.up.is_empty() and not t.list[0].whole and "And A brake them beneath the mount." in lines.call(), "fallen, by nobody else"); s.request(1, "wake", []); again.call(2); s.request(2, "tablet_slip", []); s.request(2, "tablet_slip", []); ok(lines.call() == ["And B brake them beneath the mount."], "a hard landing breaks it once"); again.call(2)
	s.happen("smote", "", []); s.happen("smote", "A", [3]); ok(t.up == {2: 1}, "nonsense is not heard"); b.vehicle = 77; s.tick(); ok(t.up.is_empty() and t.list[0].whole and told_(heard, "tablet_held")[-1] == ["tablet_held", [0], 2], "who climbs in lays it down whole"); s.request(2, "tablet_up", [1]); ok(t.up.is_empty(), "and takes none up there"); b.vehicle = 0
	s.request(2, "tablet_up", [1]); ok(s.seats.hold(b, -1, 0), "A carries B"); s.tick(); ok(t.up == {2: 1} and t.list[0].whole, "who is carried holds on to it"); s.request(2, "tablet_down", []); ok(t.up.is_empty() and t.list[0].whole, "until they lay it down"); s.request(2, "tablet_up", [1]); ok(t.up.is_empty(), "and takes none up there"); s.request(1, "tablet_up", [1]); s.request(1, "tablet_give", [2]); ok(t.up == {1: 1}, "nor is handed one"); s.request(1, "tablet_down", []); s.seats.let_go(b); b.pos = a.pos + Vector3(3, 0, 0)
	s.request(2, "tablet_up", [1]); s.leave(2); ok(t.up.is_empty() and t.list[0].whole and t.heads()[0][7] == 0, "who leaves lays it down whole"); run(s, 9.0); s.request(1, "tablet_up", [1]); ok(t.up == {1: 1}, "on their feet again"); s.request(1, "tablet_erase", [1]); ok(t.up.is_empty() and told_(heard, "tablet_held")[-1] == ["tablet_held", [0], 1], "erased out of their hands"); s.request(1, "tablet_slip", []); ok(t.list.size() == 1 and t.list[0].whole, "nothing in hand, nothing breaks")
	for act in ["carve", "tablet_paste", "tablet_read", "tablet_erase", "tablet_lay", "tablet_kneel", "tablet_up", "tablet_give"]: for w in [[], [null], ["x", "y", "z"], [2, 2, 2], [Vector2.ZERO]]: if act != "tablet_erase" and act != "tablet_up" or w != [2, 2, 2]: s.request(1, act, w)
	ok(t.list.size() == 1 and t.up.is_empty(), "nonsense asks for nothing")
func test_tablet_save() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; ok(not s.to_save().parts.has("tablets"), "none, nothing kept"); still(s, Vector2i(10, 10)); eden(s, Vector2i(10, 30)); for r in [["House", Rect2i(10, 10, 8, 8)], ["All", Rect2i(10, 30, 20, 14)], ["Line", Rect2i(10, 38, 12, 3)]]: s.request(1, "carve", r)
	s.request(1, "tablet_erase", [2]); s.request(1, "carve", ["Wall", Rect2i(14, 10, 4, 1)]); s.request(1, "tablet_up", [1]); s.happen("fell", "A"); s.request(1, "tablet_up", [3]); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var w = t.parts.tablets
	ok(w.list == s.parts.tablets.list and w.list.size() == 3 and not w.list[0].whole and w.up.is_empty() and w.list[1].whole, "three survive, one broken, the held one lies in the list"); t.join(1, "A"); t.request(1, "carve", ["Next", Rect2i(14, 10, 4, 1)]); ok(w.list[-1].id == 5, "numbers go on")
	@warning_ignore("integer_division")
	var many := []; for i in 200: many.append(["belt1", i % 20, i / 20, 0, "", ""])
	s.request(1, "tablet_paste", [Pattern.to_text({name = "x", size = Vector2i(20, 20), rows = many})]); for b in s.fac.machines: if b.kind == "port": b.filter = ""
	var had: int = s.storage.plate; s.request(1, "tablet_lay", [5, Vector2i(-40, 10), 0]); s.tick(); s.request(1, "tablet_lay", [1, Vector2i(-40, 30), 0]); var count := s.fac.belts; t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.fac.belts == count and t.storage.plate == had - 64 and s.storage.plate < had - 200, "in the middle: laid pieces and refund are the pay, %d" % (had - t.storage.plate)); t.tick(); ok(t.fac.belts == count, "and it is over")
	for d in [{}, {list = 7}, {list = [{body = PackedByteArray([1, 2])}]}, {list = [5, {}, {body = "x"}], next = "a", debt = [1]}, {debt = {"plate": -5, "what": 7, "gear": 1.5, 7: 7}}]: var world := Sim.new(5); var st := world.storage.duplicate(); world.parts.tablets.take(d); ok(world.parts.tablets.list.is_empty() and world.parts.tablets.next == 1 and world.storage == st, "opens empty: %s" % d)
	var o := Sim.new(5); var good: Dictionary = s.parts.tablets.list[0]; var all := []; for i in 50: all.append({body = good.body, id = 3, by = 7})
	o.parts.tablets.take({list = all, next = -4}); var ids := {}; for x in o.parts.tablets.list: ids[x.id] = true
	ok(o.parts.tablets.list.size() == 40 and ids.size() == 40 and o.parts.tablets.next > ids.keys().max() and o.parts.tablets.list[0].whole, "forty at most, each its own number")
	o = Sim.new(5); o.parts.tablets.take({list = [{body = good.body, id = 1 << 62, by = "[b]x\n".repeat(9000)}, {body = good.body, id = 0x7FFFFFFFFFFFFFFF, by = "A"}, {body = good.body, id = 7, by = ""}], next = 0x7FFFFFFFFFFFFFFF}); var got: Array = o.parts.tablets.heads()
	ok(got.size() == 3 and got.all(func(h): return h[0] > 0 and h[0] < 100) and o.parts.tablets.next < 100, "numbers near the end of all numbers begin anew: %s, %d" % [got.map(func(h): return h[0]), o.parts.tablets.next]); ok(got[0][2].length() <= 32 and not got[0][2].contains("[") and got[1][2] == "A" and got[2][2] == "", "a name is a name: \"%s\"" % got[0][2])
