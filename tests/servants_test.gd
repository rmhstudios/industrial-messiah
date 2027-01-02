extends "res://tests/duel_test.gd"
## Servants of clay, see the part `servants`. Run by tests/run.sh with everything in unit.gd.

## A potter's house beside the hub, somebody at its door, and nothing that could happen. got: every message.
func potter_(got: Array = [], wake := 1) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; s.clock = 0.5; s.emit = func(m, d, _p = 0): got.append([m, d])
	var b := s.fac.add("potter", Vector2i(6, 0), 0); s.join(1, "Ada").pos = s.terrain.at(b.center() + Vector2(0, 5)); s.fac.nat.put_inv(b.id, Data.IDX.water, 20)
	for i in wake: s.request(1, "clay_wake", [b.id])
	got.clear(); return s
func home_(s: Sim) -> Factory.B: return s.fac.of("potter")[0]
func clay_(s: Sim) -> Array: return s.parts.servants.house(home_(s)).all
func sum_(s: Sim, item: String) -> int:
	var total: int = s.storage.get(item, 0); for b: Factory.B in s.fac.all.values(): total += b.inv.get(item, 0)
	for v in clay_(s): total += v.n if v.item == item else 0
	return total

func test_clay_wake() -> void:
	var s := potter_([], 0); var b := home_(s); var sand: int = s.storage.sand
	for i in 6: s.request(1, "clay_wake", [b.id])
	ok(clay_(s).size() == Data.CLAY.most and s.storage.sand == sand - Data.CLAY.most * Data.CLAY.cost.sand, "so many and no more, each paid for"); s.storage.sand = 0; clay_(s).pop_back(); s.request(1, "clay_wake", [b.id]); ok(clay_(s).size() == Data.CLAY.most - 1, "not without clay")
	s.storage.sand = 500; s.players[1].pos += Vector3(60, 0, 0); s.request(1, "clay_wake", [b.id]); ok(clay_(s).size() == Data.CLAY.most - 1, "not from afar")
	for bad: Array in [[], ["x"], [b.id], [b.id, "x"], [999, 3]]: for act in ["clay_wake", "clay_jobs", "clay_chest"]: s.request(1, act, bad)
	ok(s.parts.servants.house(b).bits == Servants.ALL, "nonsense changes nothing")
	s.fac.remove(b); s.tick(); ok(s.parts.servants.houses.is_empty(), "with the house they are gone")
func test_clay_haul() -> void:
	var s := potter_(); var P: Servants = s.parts.servants; var a := s.fac.add("crate", Vector2i(12, 2), 0); var c := s.fac.add("crate", Vector2i(6, 9), 0); var had := sum_(s, "gear") + 90
	s.fac.nat.give(a.id, Data.IDX.gear, 90); s.players[1].pos = s.terrain.at(home_(s).center() + Vector2(3, 5)); run(s, 10.0); ok(a.inv.get("gear", 0) == 90, "nobody told them")
	s.request(1, "clay_chest", [a.id, "", 0]); s.request(1, "clay_chest", [c.id, "gear", 60]); ok(P.marks == {a.id: ["", 0], c.id: ["gear", 60]}, "two orders: %s" % P.marks)
	var most := 0; for i in 1800: s.tick(); most = maxi(most, clay_(s)[0].n); if sum_(s, "gear") != had: break
	ok(sum_(s, "gear") == had, "nothing is lost on the way, nor made"); ok(most == Data.CLAY.carry, "by the armful"); ok(a.inv.get("gear", 0) == 0 and c.inv.get("gear", 0) == 60, "one is empty, one is full: %s %s" % [a.inv, c.inv])
	s.request(1, "clay_chest", [c.id]); ok(not P.marks.has(c.id), "left alone again"); s.request(1, "clay_chest", [a.id, "gear", 999999]); ok(P.marks[a.id][1] == 400, "no more than it holds")
	s.request(1, "clay_jobs", [home_(s).id, Servants.BUILD]); run(s, 40.0); ok(a.inv.get("gear", 0) <= Data.CLAY.carry, "told not to carry"); s.fac.remove(a); run(s, 1.2); ok(P.marks.is_empty(), "a chest that is gone is forgotten")
func test_clay_supply() -> void:
	var s := potter_(); var t := s.fac.add("turret", Vector2i(12, 4), 0); var k: String = t.def.burn; s.request(1, "clay_jobs", [home_(s).id, 0]); run(s, 20.0); ok(t.inv.get(k, 0) == 0, "not theirs to do")
	s.request(1, "clay_jobs", [home_(s).id, Servants.SUPPLY]); run(s, 40.0); ok(t.inv.get(k, 0) == Data.CLAY.full, "a watching eye is filled: %s" % t.inv)
	s.storage[k] = 0; s.fac.nat.fetch(t.id, Data.IDX[k], 15); run(s, 30.0); ok(t.inv.get(k, 0) == 0 and clay_(s)[0].legs.is_empty(), "nothing to bring")
func test_clay_water() -> void:
	var s := potter_(); var b := home_(s); s.storage.water = 0; s.fac.nat.fetch(b.id, Data.IDX.water, 99); s.parts.land.fix(1.0); var v: Servants.One = clay_(s)[0]
	var far := b.center() + Vector2(0, 14); s.request(1, "clay_jobs", [b.id, 0]); run(s, 2.0); v.at = far; v.wet = 0.01; v.wait = 1e9; run(s, 30.0); ok(v.wet == 0.0 and v.crack == 0.0, "dry, but on living land nothing cracks")
	s.parts.land.fix(0.0); run(s, Data.CLAY.crack * 0.5); ok(v.crack > 0.4 and v.crack < 0.6, "on withered land in the sun: %.2f" % v.crack); s.storage.water = 100; v.wait = 0.0; run(s, 45.0)
	ok(v.crack == 0.0 and v.wet > 0.8 and b.inv.get("water", 0) >= 8, "it brings water to the house and drinks: %.2f %.2f %s" % [v.crack, v.wet, b.inv])
	var got := []; s.emit = func(m, d, _p = 0): got.append([m, d])
	s.storage.water = 0; s.fac.nat.fetch(b.id, Data.IDX.water, 99); v.at = far; v.wet = 0.0; v.wait = 1e9; v.legs = []; v.item = "gear"; v.n = 7; var had: int = s.storage.gear
	s.clock = 0.0; run(s, 20.0); ok(v.crack == 0.0, "not by night"); s.clock = 0.4; run(s, Data.CLAY.crack + 2.0)
	ok(clay_(s).is_empty() and s.storage.gear == had + 7, "crumbled, and what it held is not lost"); ok(got.any(func(g): return g[0] == "clay_broke") and got.any(func(g): return g[0] == "toast"), "one is told")
func test_clay_hide() -> void:
	var s := potter_([], 2); var b := home_(s); var P: Servants = s.parts.servants; s.request(1, "clay_jobs", [b.id, 0]); run(s, 1.5); var v: Servants.One = clay_(s)[0]; var w: Servants.One = clay_(s)[1]
	for q in [v, w]: q.at = b.center() + Vector2(0, 16); q.wait = 1e9
	var e := s.spawn("enemy", b.center() + Vector2(26, 0), "raider"); e.state = "walk"; e.maxhp = 1e6; e.hp = 1e6; run(s, 0.8); ok(v.state == Servants.RUN, "they run"); run(s, 6.0); ok(v.state == Servants.INSIDE and w.state == Servants.INSIDE and P.swift(s.players[1]).is_empty(), "and hide")
	s.ents.erase(e.id); run(s, Data.CLAY.calm + 1.5); ok(v.state != Servants.INSIDE, "out again"); v.at = b.center() + Vector2(0, 16); e = s.spawn("enemy", v.at + Vector2(0.5, 0), "raider"); run(s, 0.5); ok(clay_(s).size() == 1, "a raider who has one breaks it"); s.ents.erase(e.id)
## What lies broken goes up again, a floor before what stood on it, and so does what is planned.
func test_clay_builds() -> void:
	var s := potter_([], 2); var b := home_(s); s.request(1, "clay_jobs", [b.id, Servants.HAUL]); var w := s.fac.add("wall", Vector2i(12, 2), 0); var c := s.fac.add("smelter", Vector2i(12, 5), 0); s.fac.set_recipe(c, "plate")
	for x in [w, c]: s._kill_building(x)
	ok(s.ruins.size() == 2, "two lie broken: %s" % [s.ruins]); run(s, 20.0); ok(s.ruins.size() == 2, "not told to"); var had: int = s.storage.plate
	s.request(1, "clay_jobs", [b.id, Servants.RUBBLE]); run(s, 40.0); ok(s.ruins.is_empty() and s.fac.at(Vector2i(12, 2)).type == "wall" and s.fac.at(Vector2i(12, 5)).recipe == "plate", "raised, and set as it was"); ok(s.storage.plate < had, "it is paid for")
	s.parts.tablets._add({name = "Row", size = Vector2i(6, 1), rows = range(6).map(func(x): return ["belt1", x, 0, 0, "", ""])}, "Ada"); s.request(1, "clay_jobs", [b.id, 0]); s.request(1, "tablet_lay", [1, Vector2i(12, 9), 0, true]); run(s, 0.2); var P: Part = s.parts.plans; P.list[0].hold = true; run(s, 1.5); var left: int = P.list[0].left.size()
	s.request(1, "clay_jobs", [b.id, Servants.BUILD]); run(s, 8.0); ok(P.list[0].left.size() == left, "on hold nobody builds"); P.list[0].hold = false; var most := 0
	for i in 160: s.parts.servants.tick(0.1); s.time += 0.1; most = maxi(most, left - (P.list[0].left.size() if P.list else 0))
	ok(most >= 2, "they put up pieces of it by hand: %d" % most)
func test_clay_saved() -> void:
	var s := potter_([], 3); var b := home_(s); var c := s.fac.add("crate", Vector2i(12, 2), 0); s.request(1, "clay_jobs", [b.id, 5]); s.parts.servants._mark(c.id, ["gear", 80]); run(s, 6.0); clay_(s)[0].wet = 0.5
	var held: Array = clay_(s).map(func(v): return v.n); var sw: PackedByteArray = s.parts.servants.swift(s.players[1]); ok(sw.size() == 34, "ten bytes each: %d" % sw.size())
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(clay_(t).size() == 3 and clay_(t).map(func(v): return v.n) == held and is_equal_approx(clay_(t)[0].wet, 0.5), "all there again"); ok(t.parts.servants.marks == {c.id: ["gear", 80]} and t.parts.servants.house(home_(t)).bits == 5, "with their orders")
	for bad: Variant in [{houses = 3, marks = "x"}, {houses = {b.id: [1, [[Vector2.INF, 1, 1, "", 0], ["x"], 5]], "a": 1}, marks = {c.id: [4, 4], 77: ["gear", 1]}}]: t.parts.servants.take(bad)
	ok(clay_(t).is_empty() and t.parts.servants.marks.is_empty(), "nonsense is let go"); run(t, 1.0)
## Many at once, round buildings: nobody walks through a wall, and it costs next to nothing.
func test_clay_walks() -> void:
	var s := potter_([], 4); for i in 9: s.fac.add("wall", Vector2i(11, i - 3), 0)
	var a := s.fac.add("crate", Vector2i(13, 1), 0); s.fac.nat.give(a.id, Data.IDX.gear, 400); s.parts.servants._mark(a.id, ["", 0]); var through := 0; var far := 0.0
	for i in 1500:
		s.tick()
		for v: Servants.One in clay_(s):
			var q := s.fac.at(Vector2i((v.at / Data.TILE).floor())); if q and q.type == "wall": through += 1
			far = maxf(far, v.at.x)
	ok(through == 0 and far > 22.0, "round the wall, never through it: %d, as far as %.0f" % [through, far]); ok(a.inv.get("gear", 0) < 200, "and they got there: %s" % a.inv)
	var t0 := Time.get_ticks_usec(); for i in 300: s.parts.servants.tick(0.1)
	var us := (Time.get_ticks_usec() - t0) / 300.0; print("  tick of four servants %.0f us" % us); ok(us < 1500.0, "cheap")
