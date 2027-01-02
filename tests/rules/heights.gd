extends "res://tests/rules_spec.gd"
## The caverns below and the clouds above.

## A shaft that is dug by blows, on the first place near home where it can be, and whoever came down it.
func below_(s: Sim) -> Array:
	s.raid_t = 1e9; s.join(1, "A"); var p: Sim.P = s.players[1]; var b: Factory.B = null; for i in 400: if b == null: var t := Vector2i(8, 8) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); if s.fac.can_place("shaft", t) == "": s.request(1, "build", ["shaft", t, 0]); b = s.fac.at(t)
	p.pos = s.terrain.at(b.center() + Vector2(0, 2.5)); for i in Data.CAVERN.shaft: s.time += 1.0; s.request(1, "sink", [b.id])
	return [b, p, Factory.tile(s.terrain.at(Data.across(b.center())))]
## The way down is dug, below it one builds only what belongs there, and rock without a pillar comes down.
func test_caverns() -> void:
	var s := sim(); var C := Data.CAVERN; var c: Caverns = s.parts.caverns; var nat: NativeTerrain = s.terrain.nat; ok(nat.dug().is_empty() and c.keep().is_empty(), "nothing is dug to begin with")
	s.raid_t = 1e9; s.join(1, "A"); var p: Sim.P = s.players[1]; var far := s.fac.add("shaft", Vector2i(8, 9), 0); p.pos = s.terrain.at(far.center() + Vector2(0, 30)); s.request(1, "sink", [far.id]); ok(int(far.recipe) == 0, "not from afar"); s.construction.destroy(far, false)
	var q := below_(s); var b: Factory.B = q[0]; p = q[1]; var o: Vector2i = q[2]; ok(Caverns.open(b) and nat.hollow(o) and nat.dug().size() > 0, "%d blows and it is open" % C.shaft)
	for t in ["generator", "hub", "port", "room", "track", "turret", "shaft"]: if Data.BUILDINGS.has(t): ok(s.fac.can_place(t, o + Vector2i(2, 0)) != "", t + " has no place below")
	ok(s.fac.can_place("pillar", Vector2i(20, 20)) != "" and s.fac.can_place("lampstand", o) == "The ladder stands here", "a pillar only below, and nothing on the ladder")
	# a tile of rock, from far, too fast, and as it should be
	var t := o; while nat.hollow(t): t.x += 1
	p.pos = s.terrain.at(Caverns_mid(t) - Vector2(30, 0)); s.time += 1.0; s.request(1, "delve", [t]); ok(nat.solid(t), "nobody digs 30 m away"); p.pos = s.terrain.at(Caverns_mid(t) - Vector2(2, 0)); s.time += 1.0; s.request(1, "delve", [t + Vector2i(3, 0)]); ok(nat.solid(t + Vector2i(3, 0)), "nor behind the rock")
	for bad in [null, "x", Vector2i(0, 0), Vector2i(1 << 30, -5)]: s.request(1, "delve", [bad])
	for i in 6: s.time += 1.0; p.pos = s.terrain.at(Caverns_mid(t) - Vector2(2, 0)); s.request(1, "delve", [t]); t.x += 1
	t.x -= 1; ok(nat.hollow(t), "six tiles of a way")
	while nat.firm(t) or Caverns_mid(t).distance_to(Data.across(b.center())) <= C.hold: t.x += 1; s.time += 1.0; p.pos = s.terrain.at(Caverns_mid(t) - Vector2(2, 0)); s.request(1, "delve", [t])
	c.second(); ok(c.dug[t] < 1e3 and c.dug[o] == INF, "the end of it hangs loose, the foot of the shaft does not"); s.request(1, "build", ["pillar", t - Vector2i(1, 0), 0]); c.second(); ok(c.dug[t] == INF, "a pillar holds it")
	var had: PackedInt32Array = nat.dug(); var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(u.terrain.nat.dug() == had and u.parts.caverns.dug.size() == c.dug.size(), "kept in the save")
	s.construction.take_down(s.fac.at(t - Vector2i(1, 0))); s.request(1, "build", ["crate", t, 0]); p.hp = 100.0; p.pos = s.terrain.at(Caverns_mid(t)); for i in C.fall + 2: c.second()
	ok(nat.solid(t) and s.fac.at(t) == null and p.hp <= 100.0 - C.crush and p.dead <= 0.0, "without it the rock comes down on what is there: %.0f" % p.hp)
	# who stands below is out of the sun and unheard, and the ladder stays
	p.pos = s.terrain.at(Caverns_mid(o)); s.bodies.suits(); ok(not s.exposed(p) and p.inside and s.terrain.is_rock(p.pos.x, p.pos.z), "no sun, no raiders, and no serpent hears a step"); ok(s.construction.take_down(b) != "", "nobody pulls up the ladder")
	p.pos = s.terrain.at(Caverns_mid(o) + Vector2(C.air + 9.0, 0)); p.hp = 50.0; s.gear = {}; c._breathe(p); var hurt: float = p.hp; s.gear = {A = ["ephod"]}; c._breathe(p); ok(hurt < 50.0 and p.hp == hurt, "far from the shaft the air is bad, but not with an ephod")
	p.pos = s.terrain.at(Vector2(0, 24)); ok(s.construction.take_down(b) == "", "empty, it can be taken down"); Sim.new(5); ok(nat.dug().is_empty(), "another world on the same planet begins whole")
func Caverns_mid(t: Vector2i) -> Vector2: return (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE
## The clouds: islands apart from each other, another set for each garden, manna on them, and nothing of the garden reaches who is there.
func test_clouds() -> void:
	var s := sim(); s.join(1, "A"); var p: Sim.P = s.players[1]; var nat: NativeTerrain = s.terrain.nat; var l := nat.islands(); ok(l.size() >= 7 and Vector2(l[0].x - Data.CLOUD.aside * Data.TILE, l[0].z).length() < 6.0, "%d islands, the large one over the landing" % l.size())
	for seed_ in range(1, 12):
		var ter := Terrain.new(seed_); var d := ter.ores.filter(func(v): return Data.above(v.pos.x)); ok(d.size() == Data.CLOUD.drifts and d.all(func(v): return v.item == "raw_spice" and range(4).all(func(k): return ter.nat.cloud(Vector2i((v.pos * 0.5).floor()) - Vector2i(k % 2, k / 2)))), "garden %d: every drift lies on cloud" % seed_)
	var q := Vector2(l[1].x, l[1].z); ok(Data.skyward(Data.skyward(q)) == q and Data.under_sun(q) == Data.skyward(q) and not Data.apart(Data.under_sun(q).x) and Data.loft(Data.loft(Factory.tile(s.terrain.at(q)))) == Factory.tile(s.terrain.at(q)), "straight up and down again")
	p.pos = s.terrain.at(q); s.bodies.suits(); ok(not s.exposed(p) and p.inside and s.terrain.is_rock(q.x, q.y) and absf(p.pos.y - Data.CLOUD.floor) < 1.5, "no sun and no raiders up there")
	var had := s.terrain.height(q.x, q.y); nat.dig_all(PackedInt32Array()); ok(s.terrain.height(q.x, q.y) == had, "digging below leaves them alone")
## The first tile on solid rock near the middle that takes a ladder, under a cloud.
func rung_(s: Sim) -> Vector2i:
	for i in 1500: var t := Vector2i(8, 8) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); if s.fac.can_place("jacob", t) == "": return t
	return Vector2i.MAX
func pot_place_(s: Sim) -> Array:
	var r := []; for v in s.terrain.ores: if Data.above(v.pos.x): r.append(Factory.tile(Vector3(v.pos.x, 0, v.pos.y)) - Vector2i.ONE)
	return r
func test_ladder() -> void:
	for seed_ in range(1, 9): var q := Sim.new(seed_, 0, 1); ok(rung_(q) != Vector2i.MAX, "garden %d: a ladder finds a place" % seed_)
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var t := rung_(s); s.techs.erase("ladder"); s.request(1, "build", ["jacob", t, 0]); ok(s.fac.at(t) == null, "not before it is learned"); s.techs.ladder = true; s.players[1].pos = s.terrain.at((Vector2(t) + Vector2(1.5, 1.5)) * 2.0 + Vector2(0, 6)); s.request(1, "build", ["jacob", t, 0]); var b := s.fac.at(t); ok(b != null and b.kind == "jacob", "raised"); if b == null: return
	var o := Data.loft(t); ok(s.fac.can_place("lampstand", o) == "The ladder stands here" and s.fac.can_place("lampstand", o + Vector2i(4, 0)) in ["", "There is no cloud here"], "its head keeps its place")
	ok(s.fac.can_place("jacob", Vector2i(300, 300)) == "No cloud hangs over this place", "only under a cloud: " + s.fac.can_place("jacob", Vector2i(300, 300)))
	for k in ["port", "garage", "turret", "wall_none", "jacob"]: if Data.BUILDINGS.has(k): ok(s.fac.can_place(k, o + Vector2i(4, 0)) == "Not in the clouds", k + " has no place up there")
	for k in ["pot", "rod"]: ok(s.fac.can_place(k, t + Vector2i(5, 0)) == "Only in the clouds", k + " only up there")
	ok(s.fac.can_place("pot", o + Vector2i(4, 0)) in ["Needs a drift of manna", "There is no cloud here"], "a pot wants a drift")
	var j: Dictionary = s.to_save(); var world := Sim.from_save(j); ok(world != null and world.fac.at(t) != null and world.fac.at(t).kind == "jacob", "it is still there in the morning")
## A pot gathers, nobody hears it, no field gives anything for it, and it counts.
func test_golden_pot() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var l := pot_place_(s); ok(l.size() == Data.CLOUD.drifts and l.all(func(cell): return s.fac.can_place("pot", cell) == ""), "a place on every drift: %s" % [l.map(func(cell): return s.fac.can_place("pot", cell))])
	var t: Vector2i = l[0]; var b := s.fac.add("pot", t, 0); ok(b.data.item == "raw_spice", "manna"); ok(s.fac.can_place("pot", t + Vector2i(2, 0)) in ["One pot gathers all of a drift", "Needs a drift of manna"], "one to a drift: " + s.fac.can_place("pot", t + Vector2i(2, 0)))
	ok(Factory.kw(b.def, b.pos) == b.def.power * 0.5 and Factory.kw(b.def, Vector2i.ZERO) == b.def.power, "all is light"); var w: Dictionary = Data.BUILDINGS.turbine; ok(Factory.kw(w, t) == w.power * 2.0, "and the wind strong")
	var there: Vector2i = l[1]; s.players[1].pos = s.terrain.at(b.center()); ok(Moving.fit(s.fac, [b], [[there, 0, ""]]).size() == 2 and Moving.fit(s.fac, [b], [[Vector2i(30, 30), 0, ""]]).is_empty(), "moved to another drift, but not to the garden"); s.fac.move([b], [[there, 0, ""]]); ok(s.fac.at(there) == b and b.data.item == "raw_spice" and s.fac.can_place("pot", t) == "", "it gathers there, and the first drift is free"); s.fac.move([b], [[t, 0, ""]]); ok([Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(q): return Moving.fit(s.fac, [b], [[t + q, 0, ""]]).size() == 2), "one step on its own drift")
	for i in 2: s.fac.add("belt2", t + Vector2i(2 + i, 0), 0)
	s.fac.add("crate", t + Vector2i(4, 0), 0)
	for i in 4: s.fac.add("solar", Vector2i(20 + i * 3, 20), 0)
	s.clock = 0.5; var had := s.spice.extracted; var held := s.spice.nat.amounts(); var made: int = 0; for i in 620: s.clock = 0.5; s.tick()
	made = roundi(s.spice.extracted - had); ok(made > 250 and made < 330, "300 a minute: %d" % made); ok(s.stats.extracted == s.spice.extracted and s.spice.nat.amounts() == held, "for the rank, and out of no field"); ok(s.parts.clouds.D.may.all(func(k): return Data.BUILDINGS.has(k)), "all that may stand there is a building")
## The plagues of the garden leave alone what stands in the clouds.
func test_clouds_no_plagues() -> void:
	var s := sim(); var o := pot_place_(s)[0] as Vector2i; for k in ["turbine", "solar", "windtrap"]: for b in s.fac.of(k).duplicate(): s.fac.remove(b)
	s.fac.add("turbine", o + Vector2i(3, 3), 0); ok(s.parts.plagues._food().is_empty(), "no food for locusts"); var b := s.fac.add("turbine", Vector2i(30, 30), 0); ok(s.parts.plagues._food() == [b], "but down here")
## What a stream carries over the edge lies below, and what nothing catches waits.
func test_pouring() -> void:
	var s := sim(); s.raid_t = 1e9; var nat: NativeTerrain = s.terrain.nat; var l := nat.islands(); var o := Factory.tile(Vector3(l[0].x, 0, l[0].z)); var e := o; while nat.cloud(e + Vector2i(1, 0)): e += Vector2i(1, 0)
	for i in 6: ok(s.fac.can_place("belt1", e - Vector2i(i, 0)) == "", "a stream to the edge")
	var last: Factory.B; for i in 6: var b := s.fac.add("belt1", e - Vector2i(i, 0), 0); if i == 0: last = b
	s.fac.nat.put_belt(s.fac.at(e - Vector2i(5, 0)).id, Data.IDX.plate, 0.0); s.tick(); ok(s.fac.nat.pours(last.id) == -1, "nothing below"); for i in 200: s.tick()
	ok(s.fac.nat.belt_state(last.id).x == Data.IDX.plate, "it waits at the edge"); var below := Data.loft(e + Vector2i(1, 0)); var c := s.fac.add("crate", below, 0); s.tick(); ok(s.fac.nat.pours(last.id) == c.id, "the crate below takes it"); for i in 60: s.tick()
	ok(s.fac.nat.belt_state(last.id).x == 0 and c.inv.get("plate", 0) == 1, "and has it: %s" % c.inv)
## Bolts go to the emptiest rod, and more of them come in a storm.
func test_brazen_rods() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var l := s.terrain.nat.islands(); var o := Factory.tile(Vector3(l[0].x, 0, l[0].z)); ok(s.fac.can_place("rod", o) == "", "on a cloud: " + s.fac.can_place("rod", o)); var rods := range(5).map(func(i): return s.fac.add("rod", o + Vector2i(i, 0), 0))
	var mean := func(sec: int, storm: float) -> float:
		var r := 0.0; for i in sec * 10: s.storm = storm; s.tick(); r += s.fac.gen
		return r / (sec * 10)
	var idle := sim().fac.gen; var fair: float = mean.call(240, 0.0) - idle; var wild: float = mean.call(120, 1.0) - idle; var one: float = Data.BUILDINGS.rod.power
	ok(fair > one * 1.9 and fair < one * 3.1, "fair weather fills two and a half of them: %.0f kW" % fair); ok(wild > one * 4.4, "a storm all five: %.0f kW" % wild); ok(s.parts.clouds.hello(s.players[1]).full.size() == 5, "who comes sees them shine"); for b in rods: s.fac.hinder(b.id, "switch", 0.0)
	s.tick(); ok(Switches.may(rods[0]) and absf(s.fac.gen - idle) < one * 0.1, "switched off they give nothing: %.0f kW" % (s.fac.gen - idle)); for b in rods: s.fac.remove(b)
	s.tick(); ok(s.parts.clouds.hello(s.players[1]).is_empty(), "no rods, no bolts")
## Two ends, one building: it lifts what a stream brings it, a seam gives less than ore above, and nothing below harms land or calls serpents.
func test_hoist() -> void:
	var s := sim(); var q := below_(s); var p: Sim.P = q[1]; var o: Vector2i = q[2]; var cost: Dictionary = Data.BUILDINGS.hoist.cost; ok(s.fac.can_place("hoist", Vector2i(60, 60)) == "Nothing is dug below it" or not s.terrain.nat.solid(Data.other_end(Vector2i(60, 60))), "not over whole rock")
	var h := Vector2i.MAX; for i in 200: if h == Vector2i.MAX: var t := o + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); if range(4).all(func(k): return s.fac.can_place("hoist" if k == 3 else "belt1", t + Vector2i(k - 3, 0)) == ""): h = t
	var had: int = s.storage.steel; p.pos = s.terrain.at(Caverns_mid(h)); s.request(1, "build", ["hoist", h, 0]); var up := s.fac.at(Data.other_end(h)); ok(up != null and up.kind == "hoist" and had - s.storage.steel == cost.steel, "one price for both ends")
	for k in 3: s.fac.add("belt1", h + Vector2i(k - 3, 0), 0)
	var box := s.fac.add("crate", up.pos + Vector2i(1, 0), 0) if s.fac.can_place("crate", up.pos + Vector2i(1, 0)) == "" else null; ok(box != null, "a chest above")
	s.fac.at(h - Vector2i(3, 0)).item = "sapphire"; run(s, 8.0); ok(s.fac.nat.fetch(box.id, Data.IDX.sapphire, 5) == 1, "it comes up"); s.construction.destroy(up, true); ok(s.fac.at(h) == null and s.fac.at(up.pos) == null, "raiders who break one end break both"); p.pos = s.terrain.at(up.center()); s.repair.mend_around(p); up = s.fac.at(up.pos); ok(up != null and s.fac.at(h) != null, "mended, both stand again"); had = s.storage.steel; s.request(1, "remove", [up.id]); ok(s.fac.at(h) == null and s.storage.steel - had <= cost.steel, "both go, one price back")
	var seams := s.terrain.ores.filter(func(v): return Data.below(v.pos.x)); ok(seams.size() == Data.CAVERN.seams and seams.any(func(v): return v.item == "onyx") and seams.any(func(v): return v.item == "sapphire"), "%d seams" % seams.size())
	for v in seams: ok(s.terrain.ore_at(v.pos) == v.item, "%s at %s" % [v.item, v.pos])
	for seed_ in range(1, 12): var ter := Terrain.new(seed_); var l := ter.ores.filter(func(v): return Data.below(v.pos.x)); ok(l.size() == Data.CAVERN.seams and l.all(func(v): return ter.nat.hollow(Vector2i((v.pos * 0.5).floor()))), "garden %d: every seam lies in a hall" % seed_)

## A verse costs more every time, does what it says and is still there when the world is opened again.
func test_psalms() -> void:
	var s := sim(); s.join(1, "A"); s.raid_t = 1e9; s.level = 5; s.credits = 1e9; s.trust = true; var b := s.fac.add("study", Vector2i(12, 12), 0); s.players[1].pos = s.terrain.at(b.center() + Vector2(4, 0))
	s.request(1, "psalm", ["labour"]); ok(s.psalms.is_empty(), "not before its rank"); s.level = 9; var f := s.faith_boost(); var d := s.market.depth("plate"); var c0 := s.credits
	s.request(1, "psalm", ["labour"]); var c1 := s.credits; s.request(1, "psalm", ["labour"]); ok(s.psalms.get("labour", 0) == 2 and c1 - s.credits > (c0 - c1) * 1.2, "each verse is dearer")
	ok(is_equal_approx(s.faith_boost(), f * (1.0 + 2.0 * Data.PSALMS.labour.gain)), "machines run faster"); s.request(1, "psalm", ["plenty"]); ok(s.market.depth("plate") > d, "the market takes more"); s.request(1, "psalm", ["nothing"])
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.psalms == s.psalms, "kept in the save")
