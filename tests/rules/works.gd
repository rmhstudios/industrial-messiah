extends "res://tests/rules_spec.gd"
## Writings and supplied defence.

func works_(covenant := "") -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; s.join(1, "A"); s.covenant = covenant; return s

## Each writing makes what it says, in its own machine, and nobody makes it before it is found.
func test_writings_make() -> void:
	var s := works_(); var x := 4
	ok(Writings.ids().size() == 9, "eight and the lost one")
	for k in Writings.ids():
		var d: Dictionary = Data.RECIPES[k]; var usual: Dictionary = Data.RECIPES[d.of]; ok(usual.output.keys() == d.output.keys() and not usual.has("writ"), "%s is another way for %s" % [k, d.of])
		var b := s.fac.add(d.machine, Vector2i(x, 30), 0); x += 6; ok(not s.economy.can_make(k), k + " is not known"); s.request(1, "recipe", [b.id, k]); ok(b.recipe != k, k + " is refused")
		s.brought = [d.machine]; ok(not s.economy.can_make(k), k + ": a machine from another garden knows no writing"); s.brought = []
		ok(s.parts.writings.learn(k, "A") and not s.parts.writings.learn(k, "A"), k + " is learned once"); s.request(1, "recipe", [b.id, k]); ok(b.recipe == k, k + " is chosen")
		b.inv = d.input.duplicate(); var had: int = s.fac.made.get(d.output.keys()[0], 0); s.parts.land.fix(0.45)
		for i in int((d.time + 3.0) / Data.TICK): s.fac.nat.tick(Data.TICK, Factory.pack(s.storage), 100000, 1.0, 0.0, 1.0, 1.0)
		ok(s.fac.made.get(d.output.keys()[0], 0) - had == d.output.values()[0], "%s makes %d, not %d" % [k, d.output.values()[0], s.fac.made.get(d.output.keys()[0], 0) - had])
	ok(not s.parts.writings.learn("plate") and not s.parts.writings.learn("nothing"), "only writings")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.economy.can_make("cast_gear") and t.economy.can_make("fire_core"), "kept in the save")

## No writing is better in everything: something it takes is not in the usual way, or it takes more of it, or longer in the machine for each piece.
func test_writings_price() -> void:
	for k in Writings.ids():
		var d: Dictionary = Data.RECIPES[k]; var u: Dictionary = Data.RECIPES[d.of]; var rate: float = d.output.values()[0]; var m: float = u.output.values()[0]
		var dearer: bool = d.time / rate > u.time / m or d.input.keys().any(func(i): return d.input[i] / rate > u.input.get(i, 0) / m)
		var cheaper: bool = d.time / rate < u.time / m or u.input.keys().any(func(i): return u.input[i] / m > d.input.get(i, 0) / rate)
		ok(dearer and cheaper, "%s wins somewhere and loses somewhere" % k)

## The stronghold of a field holds its three, the keeps the rest, and a peaceful garden learns all of them at the scriptorium.
func test_writings_found() -> void:
	var s := works_(); s.parts.writings.second(); ok(s.parts.writings.taught().is_empty(), "nothing to learn by study where there are camps")
	for f in [1, 2, 3]: s.parts.writings.field(f)
	ok(["cast_gear", "iron_wire", "ore_steel"].all(func(k): return s.techs.has(k)) and Writings.ids().filter(func(k): return s.techs.has(k)).size() == 3, "the fields hold three")
	s = works_("swords"); ok(s.parts.writings.taught().size() == 8, "the covenant offers all but the lost one"); s.level = 0; s.credits = 1e9
	var b := s.fac.add("study", Vector2i(12, 12), 0); s.players[1].pos = s.terrain.at(b.center() + Vector2(4, 0))
	s.request(1, "writ", ["cast_gear"]); ok(not s.techs.has("cast_gear"), "not before the rank of its field"); s.level = Writings.rank("cast_gear"); var had: int = s.storage.plate
	s.request(1, "writ", ["cast_gear"]); ok(s.techs.has("cast_gear") and s.storage.plate < had and s.credits < 1e9, "paid and learned")

## A supplied eye uses nothing while nobody is there, sees further while it has some, and an empty one does what it did.
func test_supplied_eye() -> void:
	var s := works_(); var b := s.fac.add("turret", Vector2i(100, 100), 0); var c := b.center(); b.inv = {glass = 3}
	for i in 4: s.defence.second()
	ok(b.inv.get("glass", 0) == 3, "nothing while nobody is there")
	var far := c + Vector2(29, 0); var e := foe_(s, "raider", far); s.fac.nat.tick(Data.TICK, Factory.pack(s.storage), 1000, 1.0, 0.0, 1.0, 1.0); s.fac.nat.put_inv(b.id, Data.IDX.glass, 0)
	s.defence.second(); ok(e.hp < e.maxhp and b.inv.get("glass", 0) == 2, "sees 29 m with glass, and burns one: %s" % [b.inv])
	b.inv = {}; s.fac.nat.set_mstate(b.id, PackedFloat32Array([0, 0, 0, 0, 0])); var hp := e.hp; s.defence.second(); ok(e.hp == hp, "empty it does not reach there")
	e.pos = c + Vector2(20, 0); s.defence.second(); ok(e.hp < hp, "and strikes as ever within 26 m")

## A great bow leaves raiders be until it has steel.
func test_supplied_bow() -> void:
	var s := works_(); var b := s.fac.add("harpoon", Vector2i(100, 100), 0); var e := foe_(s, "raider", b.center() + Vector2(40, 0))
	s.parts.writings.bows(); ok(e.hp == e.maxhp, "without steel it strikes no raider"); b.inv = {steel = 2}; s.parts.writings.bows(); ok(e.hp < e.maxhp and b.inv.steel == 1, "with steel it does")

## A supplied tower: one who fell stands again after a few seconds, and the three strike harder.
func test_supplied_tower() -> void:
	var s := works_(); var b := s.fac.add("barracks", Vector2i(100, 100), 0); var guards := func() -> int: return s.ents.values().filter(func(e): return e.kind == "guard").size()
	ok(s.parts.writings.harm(b) == 1.0, "empty it is as ever"); b.inv = {canned = 3}; ok(s.parts.writings.harm(b) == Data.SUPPLY.harm, "harder")
	for i in 8: s.parts.writings.second()
	ok(guards.call() == 0 and b.inv.canned == 3, "nothing while nobody is there")
	foe_(s, "raider", b.center() + Vector2(30, 0))
	for i in int(Data.SUPPLY.again): s.parts.writings.second()
	ok(guards.call() == 1 and b.inv.canned < 3, "one stands after %d s" % Data.SUPPLY.again)

## Tents and stakes stop raiders as they stop players, and none of them gets stuck: from all sides of every camp to all sides, straight at whatever stands between.
func test_camps_walked_round() -> void:
	var s := works_(); s.raid_t = 0.0; var part: Strongholds = s.parts.strongholds; part._look(); var e := Sim.Ent.new(); var walks := 0; var round_ := 0; var bad := []; var inside := 0.0
	for h in part.list:
		var l := Strongholds.caps(s.terrain, h.q.id); var c: Vector2 = h.q.at; var at := []
		for r: float in [3.0, 8.0, 17.0]: for i in 10: var spot := c + Vector2.from_angle(i * TAU / 10.0 + r) * r; if Strongholds.deep(l, spot)[0] < -0.1: at.append(spot)
		@warning_ignore("integer_division")
		for i in at.size(): for k in [at.size() / 2, at.size() / 3, 1]:
			var spot: Vector2 = at[i]; var goal: Vector2 = at[(i + k) % at.size()]; e.id += 1; var steps := 0; var turned := false
			while spot.distance_to(goal) > 0.3 and steps < 600:
				var d := (goal - spot).limit_length(0.25); var q := part.past(e, spot, spot + d); s.time += 0.05; steps += 1; turned = turned or not q.is_equal_approx(spot + d); inside = maxf(inside, Strongholds.deep(l, q)[0]); spot = q
			walks += 1; round_ += int(turned); if spot.distance_to(goal) > 0.3: bad.append([h.q.id, at[i] - c, goal - c, spot - c])
	ok(walks > 300 and round_ > 30, "walks that met something: %d of %d" % [round_, walks]); ok(bad.is_empty(), "%d stuck: %s" % [bad.size(), bad.slice(0, 4)]); ok(inside < 0.03, "none goes through: %.2f" % inside)
	var tent: Array = Strongholds.camp(s.terrain, 0).filter(func(m): return m[0] == "tent_small")[0]; var p: Vector2 = tent[1] + Vector2(3, 0)
	for i in 80: p = part.past(e, p, p + (tent[1] + Vector2(-3, 0) - p).limit_length(0.25)); s.time += 0.05
	ok(p.distance_to(tent[1] + Vector2(-3, 0)) < 0.4, "round a tent, from one side to the other: %s" % (p - tent[1]))
	part.list[0].broken = true; ok(part.past(e, tent[1] + Vector2(2, 0), tent[1]) == tent[1], "a fallen camp is in nobody's way")
