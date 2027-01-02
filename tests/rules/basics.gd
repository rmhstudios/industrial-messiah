extends "res://tests/rules_spec.gd"
## The game's data, the lie of the land, a new world, what the parts and the mods promise, and the wiki.

## A palm catapult throws only who climbed in: the others are told where, and it counts.
func test_launch() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); s.join(2, "B"); var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(30, 30)); var sent := []; s.emit = func(m, d, to = 0): sent.append([m, d, to])
	s.request(1, "launch", []); ok(sent.any(func(x): return x[0] == "fx" and x[1][0] == "launch" and x[1][1] == p.pos), "the others see it"); ok(["ach", "catapult", 1] in sent, "it counts for whoever flew")
	sent.clear(); p.dead = 5.0; s.request(1, "launch", []); ok(sent.is_empty(), "the dead stay where they are")
func test_data() -> void:
	var share := 0.0
	for e in Data.ERGS: share += e.share
	ok(absf(share - 1.0) < 0.0001, "erg shares sum to 1")
	for r in Data.RECIPES:
		var d: Dictionary = Data.RECIPES[r]; var i := 0.0; var o := 0.0
		for k in d.input: ok(Data.ITEMS.has(k), r + " input"); i += Data.ITEMS[k].value * d.input[k]
		for k in d.output: ok(Data.ITEMS.has(k), r + " output"); o += Data.ITEMS[k].value * d.output[k]
		ok(o > i * 1.02, "%s adds value: %.1f -> %.1f" % [r, i, o]); ok(not d.has("tech") or Data.TECHS.has(d.tech), r + " tech")
	for b in Data.BUILDINGS:
		var d: Dictionary = Data.BUILDINGS[b]; ok(not d.has("tech") or Data.TECHS.has(d.tech), b + " tech")
		for k in d.cost: ok(Data.ITEMS.has(k), b + " cost")
	# every item a tech or building asks for must be makeable with tech from an earlier or equal rank
	var rank := {}
	for k in Data.ITEMS: rank[k] = 0 if k in ["raw_spice", "ore_fe", "ore_cu"] else 99
	rank.sand = Data.TECHS.glasswork.level; rank.water = Data.TECHS.windtraps.level
	for pass_i in 12:
		for r in Data.RECIPES:
			var d: Dictionary = Data.RECIPES[r]; if d.has("writ"): continue   # nothing needed may hang on a second recipe
			var l: int = Data.TECHS[d.tech].level if d.has("tech") else 0
			if d.machine != "smelter" and Data.BUILDINGS[d.machine].has("tech"): l = maxi(l, Data.TECHS[Data.BUILDINGS[d.machine].tech].level)
			for k in d.input: l = maxi(l, rank[k])
			for k in d.output: rank[k] = mini(rank[k], l)
	for t in Data.TECHS: for k in Data.TECHS[t].items: ok(rank[k] <= Data.TECHS[t].level, "%s (rank %d) needs %s (rank %d)" % [t, Data.TECHS[t].level, k, rank[k]])
	for i in range(1, Data.PROPHECIES.size()): ok(Data.PROPHECIES[i].pct > Data.PROPHECIES[i - 1].pct, "prophecies rise")
	var cum := 0.0
	for i in Data.ERGS.size() - 1: cum += Data.ERGS[i].share; ok(Data.PROPHECIES[Data.ERGS[i + 1].level].pct < cum, "%s reachable: rank at %.3f, manna available %.3f" % [Data.ERGS[i + 1].name, Data.PROPHECIES[Data.ERGS[i + 1].level].pct, cum])

func test_terrain() -> void:
	var a := Terrain.new(3); var b := Terrain.new(3); ok(a.nat.heights_bytes() == b.nat.heights_bytes() and a.nat.rock_bytes() == b.nat.rock_bytes(), "terrain deterministic")
	ok(a.is_rock(0, 0) and not a.is_rock(Data.erg_center(0).x, Data.erg_center(0).y), "rock and sand")
	for o in a.ores: ok(a.is_rock(o.pos.x, o.pos.y), "ore on rock %s" % o.pos)
	var f := SpiceField.new(a, 1000.0); var s := 0.0
	for v in f.nat.amounts(): s += v
	ok(absf(s - 1000.0) < 1.0, "reserve total %f" % s)

## A new world: nothing stands, and everything about home comes from what you build.
func test_base() -> void:
	var s := Sim.new(5); var j := s.join(1, "A"); var p: Sim.P = s.players[1]; ok(s.fac.home() == null and s.hub_cap() == Data.BARE_CAP, "you start with nothing, cap %d" % s.hub_cap())
	ok(s.fac.at(Factory.tile(j.pos)) == null, "free arrival"); p.pos = s.terrain.at(Vector2(4, 0))
	s.request(1, "build", ["bed", Vector2i(6, 6), 0]); ok(s.fac.count.get("bed", 0) == 0, "a bunk needs a room"); s.storage = {plate = 900, gear = 100}
	s.request(1, "build", ["shack", Vector2i(-1, -1), 0]); ok(s.fac.home() != null and s.hub_cap() == 400.0, "shack holds 400, has %d" % s.hub_cap()); s.request(1, "build", ["shack", Vector2i(8, 8), 0]); ok(s.fac.count.shack == 1, "one shack only"); s.storage = {plate = 900, gear = 100}
	s.credits = 0.0; s.storage.raw_spice = 50; s.request(1, "sell", ["raw_spice", 10]); ok(s.credits == 0.0, "no mast, no trade"); s.request(1, "build", ["mast", Vector2i(2, -4), 0]); s.request(1, "sell", ["raw_spice", 10]); ok(s.credits > 0.0, "a mast brings buyers")
	var had: int = s.storage.plate; s.request(1, "build", ["room", Vector2i(4, 1), 1]); var f := s.fac; ok(f.shell.size() == 30, "30 pieces, %d" % f.shell.size()); ok(had - s.storage.plate == 43, "room cost %d" % (had - s.storage.plate))
	ok(f.indoors(Vector2i(5, 2)) and not f.indoors(Vector2i(8, 2)) and f.has_room(), "inside is inside")
	had = s.storage.plate; s.request(1, "build", ["room", Vector2i(7, 1), 1]); ok(f.shell.size() == 57 and had - s.storage.plate < 43, "the neighbour shares a wall: %d pieces, %d plates" % [f.shell.size(), had - s.storage.plate])
	var lo := 1e9; var hi := -1e9; for b in f.shell.values(): lo = minf(lo, b.level); hi = maxf(hi, b.level)
	ok(lo == hi, "one level %.2f to %.2f" % [lo, hi])
	s.request(1, "build", ["rack", Vector2i(4, 1), 0]); s.request(1, "build", ["bed", Vector2i(6, 1), 0]); ok(s.hub_cap() == 700.0 and s.beds.get("A", 0) > 0, "a rack adds 300"); ok(f.indoors(Factory.tile(s.roster.arrival(1))), "you wake indoors")
	s.request(1, "remove", [f.piece(Vector2i(4, 1), 0).id]); ok(f.piece(Vector2i(4, 1), 0) != null, "a foundation in use stays")
	# doors and walls
	var y := lo; ok(f.wall(Vector3(9.1, y, 4), Vector3(7.7, y, 4)) != null, "a wall stops you"); var dr: Factory.B = f.shell.values().filter(func(b): return b.type == "door")[0]; var dc := dr.center(); ok(f.wall(Vector3(dc.x, y, dc.y - 0.3), Vector3(dc.x, y, dc.y + 0.3)) == null and f.wall(Vector3(dc.x + 0.9, y, dc.y - 0.3), Vector3(dc.x + 0.9, y, dc.y + 0.3)) != null, "a doorway lets you through its middle"); ok(is_equal_approx(f.deck(Vector3(9, y, 3)), y) and f.deck(Vector3(9, y + 4.3, 3)) > y + 4.0, "you stand on foundation and roof")
	# saving
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var t := Sim.from_save(d); ok(t.fac.shell.size() == f.shell.size() and t.fac.indoors(Vector2i(5, 2)) and t.beds == s.beds and t.hub_cap() == 700.0, "a base survives saving"); ok(t.fac.shell.keys().all(func(k): return is_equal_approx(t.fac.shell[k].level, f.shell[k].level)), "on the same level")
	# breaking and mending
	var bed: Factory.B = f.all[s.beds.A]; s.construction.hurt(bed, 1e6); ok(f.all.has(bed.id), "nobody breaks a bunk"); var wall := f.piece(Vector2i(4, 1), 2); s.construction.hurt(wall, 100.0); ok(wall.hp < wall.maxhp, "walls take damage")
	for b: Factory.B in f.shell.values(): if b.def.layer == 2: s.construction.hurt(b, 1e6)
	ok(f.shell.values().all(func(b): return b.def.layer == 0), "without walls the roofs come down"); ok(not f.indoors(Vector2i(5, 2)), "and it is outdoors"); ok(s.ruins.size() == 39, "%d ruins" % s.ruins.size()); p.pos = s.terrain.at(Vector2(13, 5)); had = s.storage.plate; s.request(1, "mend", []); ok(s.ruins.is_empty() and f.shell.size() == 57 and f.indoors(Vector2i(5, 2)), "mended whole: %d pieces, %d ruins" % [f.shell.size(), s.ruins.size()]); ok(had - s.storage.plate in range(20, 70), "for %d plates" % (had - s.storage.plate))

## Noon, the open, a storm: nothing wears anybody down.
func test_no_thirst() -> void:
	var s := sim(); s.gear = {}; var p := s.join(1, "A"); s.raid_t = 1e9; s.rogue_t = 1e9; p.pos = s.terrain.at(Data.erg_center(0)); p.moving = true; p.run = true; p.hp = 40.0
	for i in 1200: s.clock = 0.5; s.storm = 1.0; s.storming = true; s.storm_t = 4.0; s.worm_cd = 1e9; s.tick()
	ok(p.hp == Data.PLAYER_HP and p.run and p.dead == 0.0, "heals and runs on: %.0f" % p.hp)
	s.gear = {"A": ["bag", "bag2", "shield"], "*": ["bag3", "blade2"]}
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(SimSaveCheck.sound(d), "an old save with water skins is sound"); var t := Sim.from_save(d); ok(t.gear == {"A": ["shield"], "*": ["blade2"]}, "and sheds them: %s" % [t.gear])
	for i in 8: var q := sim(); var j := q.join(i + 1, "B"); ok(q.fac.at(Vector2i(floori(j.pos.x * 0.5), floori(j.pos.z * 0.5))) == null and j.pos.z > 13.0, "arrives in the open, manna side")

## The quick copy for saves holds the same as asking every building.
## A fault in the Rust core is an error and not the end of the game.
func test_core_fault() -> void:
	var was := NativeFaults.count(); var f := sim().fac; var n_ := f.all.size(); f.add("crate", Vector2i(3, 3), 0); Engine.print_error_messages = false; var back: Array = []; for i in 3: _at_fault(back)
	Engine.print_error_messages = true; ok(NativeFaults.count() == was + 3, "three were counted: %d" % (NativeFaults.count() - was)); ok(f.add("crate", Vector2i(9, 9), 0) != null and f.all.size() == n_ + 2, "and what was there goes on")
func _at_fault(back: Array) -> void: back.append(NativeFaults.cause())
func test_parts() -> void:
	var s := sim(); var t := Probe_.new(); s.add_part("probe", t); s.raid_t = 1e9; s.join(1, "A"); ok(not s.views.slow_state().parts.has("probe"), "nothing to say: left out"); s.request(1, "poke", [7]); run(s, 2.0)
	ok(t.s == s and t.id == "probe", "it knows its world and its name"); ok(t.asked == [["poke", [7]]], "an unknown action goes to the parts"); ok(t.ticks == 20, "every tick"); s.tick(); ok(t.seconds == 2, "every second")   # ten times 0.1 is a hair under 1
	ok(t.came == ["A"], "joined")
	s.request(1, "build", ["belt1", Vector2i(12, 12), 0]); ok(["built", "A", ["belt1"]] in t.told, "building is a happening"); ok(t.asked.size() == 1, "what the sim knows is not asked twice")
	ok(s.views.slow_state().parts.probe == {n = 1}, "its state"); ok(s.views.welcome(1).parts.probe == {all = 2}, "its hello"); ok(s.views.welcome().parts.is_empty(), "nobody to greet")
	var u := Probe_.new(); s.add_part("second", u); s.request(1, "poke", []); s.request(1, "prod", []); ok(t.asked.size() == 3 and u.asked == [["prod", []]], "the first that knows it answers"); s.request(9, "poke", []); ok(t.asked.size() == 3, "strangers are not heard")
	s.leave(1); ok(t.gone == ["A"], "left"); ok(t.seen, "it never sees anybody who is not there")
func test_mods() -> void:
	var s := sim(); var t := Mods_.new(); var u := Mods_.new(); s.add_part("ma", t); s.add_part("mb", u); s.raid_t = 1e9; s.join(1, "A")
	var f := s.faith_boost(); var c := s.hub_cap(); var d := s.market.depth("plate"); var r := s.economy.tech_cost("refining"); ok(s.views.slow_state().mods == {}, "nothing changed, nothing sent")
	t.m = {machines = 0.5, stores = 1.2, market = 1.08, research = 0.95, build_cost = 1.5}; u.m = {machines = 0.5}; s.mods_changed()
	ok(is_equal_approx(s.faith_boost(), f * 0.25), "parts multiply"); ok(is_equal_approx(s.cap, c * 1.2), "stores follow at once")
	ok(is_equal_approx(s.market.depth("plate"), d * 1.08) and is_equal_approx(s.economy.tech_cost("refining"), r * 0.95), "market and research")
	ok(s.views.slow_state().mods == {machines = 0.25, stores = 1.2, market = 1.08, research = 0.95, build_cost = 1.5}, "only what is not one is sent")
	ok(Data.scaled({plate = 5}, 1.5) == {plate = 8} and Data.scaled({plate = 5, gear = 1}, 0.5) == {plate = 3, gear = 1}, "both round up, so nothing is free")
	t.m = {}; s.tick(); ok(is_equal_approx(s.faith_boost(), f * 0.5), "asked anew every tick"); s.mods_changed(); ok(is_equal_approx(s.cap, c), "and the stores shrink again")
	var had: float = s.storage.gear; s.mods_changed(); s.cap = 5.0; s.mods_changed(); ok(s.cap == 5.0 and s.storage.gear == had, "stores are only counted anew when they change")
## What each key does, against the same world without it.
func test_mods_work() -> void:
	var make := func(m: Dictionary) -> Sim:
		var world := sim(); world.raid_t = 1e9; world.storm_t = 1e9; world.rogue_t = 1e9; world.contract_t = 1e9; world.join(1, "A"); var t := Mods_.new(); t.m = m; world.add_part("ma", t); return world
	var plates := func(m: Dictionary) -> int:
		var world: Sim = make.call(m); var b := world.fac.add("smelter", Vector2i(10, 10), 0); world.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 500}; world.fac.add("belt3", Vector2i(12, 10), 0); world.fac.add("crate", Vector2i(13, 10), 0); world.fac.load_made({}); run(world, 60.0); return world.fac.made.get("plate", 0)
	var full: int = plates.call({}); ok(full > 25 and absi(plates.call({machines = 0.5}) * 2 - full) <= 2, "a fire at half speed makes half of %d" % full); ok(plates.call({streams = 0.0}) == 0, "streams stand still")
	var spire := func(m: Dictionary) -> float:
		var world: Sim = make.call(m); world.techs.erase("deep_drill"); var c := SpiceField.center(world.spice.seek(Data.erg_center(0), [])); world.fac.add("derrick", Vector2i(floori(c.x * 0.5), floori(c.y * 0.5)), 0); world.fac.add("belt3", Vector2i(floori(c.x * 0.5) + 2, floori(c.y * 0.5)), 0); world.fac.add("crate", Vector2i(floori(c.x * 0.5) + 3, floori(c.y * 0.5)), 0); world.fac.add("generator", Vector2i(20, -20), 0).inv = {fuel = 20}; run(world, 60.0); return world.spice.extracted
	var mined: float = spire.call({}); ok(mined > 20.0 and absf(spire.call({machines = 0.5}) / mined - 1.0) < 0.02 and absf(spire.call({digging = 2.0}) / mined - 2.0) < 0.04, "a spire digs, it does not craft: %.1f" % mined); ok(absf(spire.call({harvesters = 0.5}) / mined - 1.0) < 0.02, "nor is it a harvester")
	var hop := func(m: Dictionary, sub := "") -> float:
		var world: Sim = make.call(m); world.threat = -1e6; var c := SpiceField.center(world.spice.seek(Data.erg_center(0), [])); var h := world.spawn("harvester", c, sub); h.maxhp = 1e4; h.hp = 1e4; h.quiet = 1e9; h.dig = true; h.driver = 1; run(world, 5.0); return h.hopper
	for sub in ["", "leviathan"]: var count: float = hop.call({}, sub); ok(count > 1.0 and absf(hop.call({harvesters = 0.667}, sub) / count - 0.667) < 0.01 and absf(hop.call({digging = 1.5}, sub) / count - 1.5) < 0.015 and hop.call({harvesters = 0.0}, sub) == 0.0, "harvester %s fills by %.1f" % [sub, count])
	var quiet := func(m: Dictionary) -> float: var world: Sim = make.call(m); var c := SpiceField.center(world.spice.seek(Data.erg_center(0), [])); var h := world.spawn("harvester", c, "behemoth"); h.maxhp = 1e4; h.hp = 1e4; h.quiet = 1000.0; h.dig = true; h.driver = 1; run(world, 5.0); return 1000.0 - h.quiet
	ok(quiet.call({}) > 4.0 and absf(quiet.call({serpent_ears = 2.0}) / quiet.call({}) - 2.0) < 0.01, "an old serpent hears twice as well, too")
	var threat := func(m: Dictionary) -> float: var world: Sim = make.call(m); world.players[1].pos = world.terrain.at(Vector2.ZERO); world.fac.add("thumper", Vector2i(Data.erg_center(0) * 0.5), 0).timer = 100.0; run(world, 10.05); return world.threat
	var th: float = threat.call({}); ok(th > 1.0 and absf(threat.call({serpent_ears = 2.0}) / th - 2.0) < 0.01 and threat.call({serpents = 0.0}) == 0.0, "serpents hear: %.2f" % th)
	var s: Sim = make.call({raids = 0.0, serpents = 0.0, contracts = 0.0}); s.level = 8; s.raid_t = 500.0; s.rogue_t = 500.0; s.contract_t = 500.0; s.contracts = [{house = 0, item = "plate", n = 5, pay = 5.0, left = 500.0, on = true}]; s.threat = 100.0; s.worm_cd = 0.0; s.clock = 0.5
	var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Data.erg_center(0)); p.moving = true; p.run = true; s.storm = 1.0; s.storming = true; s.storm_t = 4.0; run(s, 10.05); ok(s.raid_t == 500.0 and s.rogue_t == 500.0 and s.contract_t == 500.0 and s.contracts[0].left == 500.0, "clocks stand still"); ok(s.count_ents("worm") == 0, "and no serpent begins, however loud it was")
	s.parts.ma.m = {}; run(s, 10.05); ok(s.raid_t < 500.0 and s.rogue_t < 500.0 and s.contract_t < 500.0 and s.contracts[0].left < 500.0, "and go on")
	var shot := func(m: Dictionary, far: float) -> float: var q: Sim = make.call(m); var b := q.fac.add("turret", Vector2i(20, 20), 0); var e := q.spawn("enemy", b.center() + Vector2(b.def.range * far, 0), "raider"); e.maxhp = 1e4; e.hp = 1e4; q.defence.second(); return 1e4 - e.hp
	ok(shot.call({}, 0.6) > 0.0 and is_equal_approx(shot.call({strike = 1.15}, 0.6), shot.call({}, 0.6) * 1.15), "eyes strike harder"); ok(shot.call({sight = 0.5}, 0.6) == 0.0 and shot.call({sight = 0.5}, 0.4) > 0.0, "or see less far")
	var guard := func(m: Dictionary) -> float: var q: Sim = make.call(m); var b := q.fac.add("barracks", Vector2i(20, 20), 0); var g := q.spawn("guard", b.center()); g.home = b.id; var e := q.spawn("enemy", b.center() + Vector2(1, 0), "raider"); e.maxhp = 1e4; e.hp = 1e4; q.raiders.guard_tick(g, 0.1); return 1e4 - e.hp
	ok(guard.call({}) > 0.0 and is_equal_approx(guard.call({strike = 1.15}), guard.call({}) * 1.15), "and so do watchmen")
	var bow := func(m: Dictionary) -> float: var q: Sim = make.call(m); var b := q.fac.add("harpoon", Vector2i(20, 20), 0); var e := q.spawn("worm", b.center() + Vector2(9, 0)); e.state = "circle"; e.maxhp = 1e4; e.hp = 1e4; q.defence.second(); return 1e4 - e.hp
	ok(bow.call({}) > 0.0 and is_equal_approx(bow.call({strike = 1.15}), bow.call({}) * 1.15), "and great bows")
	var grown := func(m: Dictionary) -> float: var q: Sim = make.call(m); var c := SpiceField.center(q.spice.seek(Data.erg_center(0), [])); q.spice.take(c, 1e9, 0.0); run(q, 40.05); return q.spice.amount_at(c)
	ok(absf(grown.call({regrow = 1.15}) / grown.call({}) - 1.15) < 0.01, "manna falls faster"); var sun: Sim = make.call({sun = 0.25}); sun.clock = 0.5; ok(is_equal_approx(sun.sunlight(), 0.25), "less light")
func test_mods_people() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var t := Mods_.new(); s.add_part("ma", t); var p := s.join(1, "A"); var heard := []; var got := []; s.emit = func(m, d, to = 0): (heard if m == "toast" else got).append([d[0], to] if m == "toast" else [m, d, to])
	s.request(1, "shield", [true]); run(s, 1.0); ok(p.shield and p.shield_hp > 0.0, "a halo"); t.m = {halo = 0.0}; s.mods_changed(); s.tick(); ok(not p.shield and p.shield_hp == 0.0, "gone within a tick"); heard.clear(); s.request(1, "shield", [true]); ok(not p.shield and heard == [["Halos do not work now", 1]], "and none again: %s" % [heard])
	heard.clear(); s.request(1, "shield", [false]); ok(heard.is_empty(), "putting it out is no question"); t.m = {}; s.mods_changed(); s.request(1, "shield", [true]); s.tick(); ok(p.shield, "until it works again"); s.request(1, "shield", [false])
	var e := s.spawn("thopter", Vector2(30, 30)); e.hp = 200; e.maxhp = 200; e.y = s.terrain.height(30, 30); e.state = "idle"; p.pos = s.terrain.at(Vector2(33, 30)); t.m = {flight = 0.0}; s.mods_changed(); got.clear(); heard.clear(); s.request(1, "enter", [e.id])
	ok(p.vehicle == 0 and e.driver == 0 and got == [["drive", [0, Vector2.ZERO, 0.0, e.id, p.seq], 1]] and heard == [["Nobody can fly now", 1]], "nobody climbs in: %s %s" % [got, heard]); var h := s.spawn("harvester", Vector2(36, 30)); h.hp = 9; h.maxhp = 9; s.request(1, "enter", [h.id]); ok(p.vehicle == h.id, "wheels on the ground still turn"); s.request(1, "exit", []); s.ents.erase(h.id)
	t.m = {}; s.mods_changed(); s.request(1, "enter", [e.id]); ok(p.vehicle == e.id, "in the air"); e.y = s.terrain.height(30, 30) + 30.0; run(s, 2.0); t.m = {flight = 0.0}; s.mods_changed(); heard.clear(); got.clear(); var hp := p.hp
	run(s, 15.0); ok(p.vehicle == e.id and heard.size() == 1 and heard[0] == ["Wings fold in 20 s. Come down", 1], "told once, with time to land: %s" % [heard]); run(s, 6.05); ok(p.vehicle == 0 and e.driver == 0 and e.state == "land" and ["drive", [0, Vector2.ZERO, 0.0, e.id, p.seq], 1] in got, "then out")
	run(s, 39.0); ok(e.state == "idle" and absf(e.y - s.terrain.height(e.pos.x, e.pos.y)) < 0.1 and p.hp == hp and p.dead == 0.0, "it stands on the ground and nobody is hurt: %s, %.1f" % [e.state, e.y])
	var roof := s.fac.add("smelter", Vector2i(20, 25), 0); t.m = {}; s.mods_changed(); p.pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); e.pos = roof.center(); e.y += 30.0; t.m = {flight = 0.0}; s.mods_changed(); run(s, 10.0); t.m = {}; s.mods_changed(); run(s, 1.0); t.m = {flight = 0.0}; s.mods_changed(); run(s, 15.0); ok(p.vehicle == e.id, "a new ban is a new 20 seconds"); run(s, 50.0); ok(p.vehicle == 0 and e.state == "idle" and s.building_at(e.pos) == null, "never down into a building")
	t.m = {}; s.mods_changed(); s.request(1, "enter", [e.id]); p.pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); t.m = {flight = 0.0}; s.mods_changed(); run(s, 5.0); s.request(1, "exit", []); run(s, 1.0); ok(s.vehicles._fold.is_empty(), "whoever got out in time is not waited for")
	t.m = {build_cost = 1.5}; s.mods_changed(); p.pos = s.terrain.at(Vector2(24, 24)); var cost: Dictionary = Data.BUILDINGS.smelter.cost; var had: Dictionary = s.storage.duplicate(); s.request(1, "build", ["smelter", Vector2i(12, 12), 0]); var b := s.fac.at(Vector2i(12, 12)); ok(b != null, "built")
	for k in cost: ok(had[k] - s.storage[k] == ceili(1.5 * cost[k]), "dearer by half: %s" % k)
	had = s.storage.duplicate(); s.request(1, "remove", [b.id]); for k in cost: ok(s.storage[k] - had[k] == cost[k], "and pays back its price")
	var kit := s.fac.kit_cost(Vector2i(16, 8), 0); had = s.storage.duplicate(); s.request(1, "build", ["room", Vector2i(16, 8), 0]); ok(s.fac.shell.size() == 30, "a whole room: %d" % s.fac.shell.size()); for k in kit: ok(had[k] - s.storage[k] == ceili(1.5 * kit[k]) and s.fac.kit_cost(Vector2i(16, 8), 0).is_empty(), "paid for as one: %d %s" % [had[k] - s.storage[k], k])
	s.storage.plate = cost.plate; s.request(1, "build", ["smelter", Vector2i(12, 12), 0]); ok(s.fac.at(Vector2i(12, 12)) == null, "the old price is not enough")
## Every button does something somebody answers, every key has a name to show, and the host can only be offered rules there are.
func test_features() -> void:
	var read := func(f: String) -> String: return FileAccess.get_file_as_string("res://scripts/client/%s.gd" % f)
	var pad: String = read.call("pad"); var keys: String = read.call("keys"); var P := GDScript.new(); P.source_code = keys.substr(keys.find("const FOOT := 1"), keys.find("static var own") - keys.find("const FOOT := 1")).replace("const FOOT := 1", "const ON_FOOT := 1").replace(", FOOT, KEY", ", ON_FOOT, KEY").replace("const SEAT := 2", "const ON_SEAT := 2").replace(", SEAT, KEY", ", ON_SEAT, KEY") + pad.substr(pad.find("const FOOT"), pad.find("static func extra") - pad.find("const FOOT")) + pad.substr(pad.find("static func _with")).get_slice("\n", 0); ok(P.reload() == OK, "tables read")   # the scripts themselves need the settings, which are not up yet
	var more: Dictionary = P.MAP.more; var src: String = read.call("player") + read.call("hud")
	for f in DirAccess.get_files_at("res://scripts/client/player"): if f.ends_with(".gd"): src += read.call("player/" + f.trim_suffix(".gd"))
	ok(more.get("rt") == "talk" and more.get("b") == "tongue" and P.ACTIONS.talk[3] == KEY_N and P.ACTIONS.tongue[3] == KEY_K, "the voices")
	for a in more.values(): ok(more.values().count(a) == 1, "one button for %s" % a)
	for m in P.MAP: for a in P.MAP[m].values(): ok(a in ["", "walk", "throttle", "climb", "descend", "rein", "wings", "beat", "stoop"] or src.contains('\t"%s"' % a) or src.contains(', "%s"' % a) or P.EXTRA.has(a), "somebody answers %s" % a)   # these are read straight from sticks and triggers. Those of features come below
	# a key for a feature is one row, and there is one only while something answers it
	var feats := ""; if DirAccess.dir_exists_absolute("res://scripts/client/features"): for f in DirAccess.get_files_at("res://scripts/client/features"): if f.ends_with(".gd"): feats += FileAccess.get_file_as_string("res://scripts/client/features/" + f)
	# as the game comes, no two that count in one place share a key
	var all := {}; for a: String in P.ACTIONS: all[a] = [P.ACTIONS[a][3], P.ACTIONS[a][2]]
	for a: String in P.EXTRA: ok(not all.has(a), "%s is one action" % a); all[a] = [P.EXTRA[a][0], P.ALL]
	for a: String in all:
		var twice: Array = all.keys().filter(func(o): return o != a and all[o][0] == all[a][0] and all[o][1] & all[a][1]); ok(twice.is_empty() and not all[a][0] & P.MODS and not all[a][0] in P.NEVER or all[a][0] & P.MODS and twice.is_empty() and not a in P.HELD, "%s for %s is free %s" % [OS.get_keycode_string(all[a][0]), a, twice])
	for a: String in P.SECOND: var twice: Array = all.keys().filter(func(o): return all[o][0] == P.SECOND[a] or o != a and P.SECOND.get(o) == P.SECOND[a]); ok(all.has(a) and twice.is_empty(), "the second key of %s is free %s" % [a, twice])
	for a: String in P.ACTIONS: ok(P.ACTIONS[a][1] in P.GROUPS and (a in P.POLLED or src.contains('"%s"' % a)), "somebody answers the key of %s" % a)
	for a in P.EXTRA:
		var q: Array = P.EXTRA[a]; ok(q.size() in [3, 4] and q[2] is bool and feats.contains('"%s"' % a), "a feature answers %s" % a)
		if P.ACTIONS.has(q[1]) or q[1] == "guard" or q[1] == "" and (a in ["damage", "lens", "wiki"] or P.MAP.values().any(func(m): return m.values().has(a))): continue   # done with the button of that one, or it has places of its own. The damage report opens from the map and the wiki and the camera from the journal: no button is free for them
		ok(q[1] in ["ls", "l3", "r3", "a", "b", "x", "y", "lb", "rb", "lt", "rt", "up", "down", "left", "right"] and not more.has(q[1]) and P.EXTRA.values().filter(func(o): return o[1] == q[1]).size() == 1, "View + %s for %s is free" % [q[1], a])
	var r := Sim.new(1).rules; for k in Data.RULES: ok(r.has(k) and Data.RULE_SAID.has(k), "a rule of the world: " + k)
	var used := {}; if DirAccess.dir_exists_absolute("res://scripts/sim/parts"): for f in DirAccess.get_files_at("res://scripts/sim/parts"): if f.ends_with(".gd"): var t := FileAccess.get_file_as_string("res://scripts/sim/parts/" + f); for m in RegEx.create_from_string("\\brules\\.(\\w+)|\\b(may_prank)\\(").search_all(t): used["pranks" if m.get_string(2) else m.get_string(1)] = f
	for k in used: ok(Data.RULES.has(k), "%s uses %s: it needs a row in Data.RULES" % [used[k], k])
	var s := sim(); s.join(1, "A"); ok(s.views.slow_state().players[0][-1] == true, "takes part"); s.request(1, "fair", [false]); ok(s.views.slow_state().players[0][-1] == false, "or not, and everyone knows")
func test_rules() -> void:
	var s := Sim.new(5); var heard := []; s.emit = func(m, d, to = 0): if m == "toast": heard.append([d[0], to])
	var a := s.join(2, "A"); var b := s.join(3, "B"); ok(Data.RULES.keys().all(func(k): return s.rules[k] == true), "all on"); ok(s.may_prank(a, b) and s.may_prank(b, a), "two who take part"); ok(not s.may_prank(a, a), "not oneself")
	s.request(3, "fair", [false]); ok(not b.fair and not s.may_prank(a, b) and not s.may_prank(b, a), "who opts out neither gives nor takes"); s.request(3, "fair", ["x"]); s.request(3, "fair", []); ok(not b.fair, "nonsense changes nothing"); s.request(3, "fair", [true]); ok(s.may_prank(a, b), "back in")
	b.dead = 3.0; ok(not s.may_prank(a, b) and not s.may_prank(b, a), "nobody who fell"); b.dead = 0.0
	ok(s.chief() == a, "without a host, the one there longest"); heard.clear(); s.request(3, "rule", ["pranks", false]); ok(s.rules.pranks and heard.size() == 1 and heard[0][1] == 3, "refused, and only they hear it"); heard.clear(); s.request(2, "rule", ["pranks", false]); ok(not s.rules.pranks and not s.may_prank(a, b), "granted, and nobody pranks")
	ok(heard == [[Data.RULE_SAID.pranks[0], 0]], "all are told"); s.request(2, "rule", ["pranks", false]); ok(heard.size() == 1, "once"); s.request(2, "rule", ["manna", true]); s.request(2, "rule", ["plagues", 0]); s.request(2, "rule", []); ok(s.rules == Sim.new(5).rules.merged({pranks = false}, true), "no new rules, no nonsense")
	var h := s.join(1, "Host"); ok(s.chief() == h, "the host, however late"); s.request(2, "rule", ["pranks", true]); ok(not s.rules.pranks, "not while the host is here"); s.request(1, "rule", ["pranks", true]); ok(s.rules.pranks, "the host may")
	s.leave(1); s.leave(2); ok(s.chief() == b, "then the next"); s.leave(3); ok(s.chief() == null, "nobody"); for k in Data.RULES: ok(Data.RULE_SAID[k].size() == 2, k + " has its words")
	ok(s.views.slow_state().rules == s.rules, "everybody knows them")
func test_resolution() -> void:
	var S = load("res://scripts/client/settings.gd"); ok(S.next_step(0, 10.0, 16.6) == 0, "fast enough stays"); var i: int = S.next_step(0, 30.0, 16.6); ok(i > 2 and 30.0 * S.cost(i) < 16.6, "one jump is enough: %d" % i)
	var late := 0; for k in 40: late = S.next_step(late, S.felt(0.0, 16.9, 16.67), 16.67)
	ok(late == 0, "a driver that tells no time: a frame that waits for the screen is not late"); ok(S.next_step(0, S.felt(0.0, 33.4, 16.67), 16.67) > 0 and S.next_step(2, S.felt(0.0, 16.7, 16.67), 16.67) == 1, "one that misses it is")
	ok(S.next_step(i, 30.0 * S.cost(i), 16.6) == i, "and it stays there"); ok(S.next_step(0, 400.0, 16.6) == S.STEPS.size() - 1, "lowest step at worst"); ok(S.next_step(3, 5.0, 16.6) == 2, "comes back one step at a time")

## Prints must survive tile seams and the wrap of the field, and flat desert must cost no uploads.
func test_sand() -> void:
	var s := NativeSand.new(); s.setup(768, 0.125); s.recenter(100.0, 50.0); ok(s.step(0.016, 0.006, 99).is_empty(), "flat sand is not uploaded")
	var w := s.window(); var o := Vector2i(roundi(w.x / 0.125), roundi(w.y / 0.125)); var seam := Vector2(ceilf(o.x / 192.0) * 24.0 + 24.0, ceilf(o.y / 192.0) * 24.0 + 24.0); s.stamp(seam.x, seam.y, 0.0, 0.5, 0.5, 0.2, 0.05)
	var d := s.step(0.016, 0.006, 99); ok(d.size() == 4, "a print on a corner touches 4 tiles, not %d" % d.size()); var c := {}; for i in d: c[i] = s.bytes(i, 0.6)
	@warning_ignore("integer_division")
	var t := Vector2i(posmod(roundi(seam.x / 0.125), 768) / 192, posmod(roundi(seam.y / 0.125), 768) / 192); var a: PackedByteArray = c[t.y * 4 + t.x]; var b: PackedByteArray = c[t.y * 4 + posmod(t.x - 1, 4)]
	var same := true; var low := 255; for j in 194: same = same and a[j * 194] == b[j * 194 + 192] and a[j * 194 + 1] == b[j * 194 + 193]; low = mini(low, a[j * 194 + 1])
	ok(same, "borders repeat the neighbour"); ok(low < 100, "the print is there: %d" % low); for i in 400: for k in s.step(1.0, 0.25, 99): s.bytes(k, 0.6)
	ok(s.step(0.016, 0.006, 99).is_empty(), "wind fills it in for good"); s.stamp(seam.x, seam.y, 0.0, 0.5, 0.5, 0.2, 0.05); s.recenter(500.0, 500.0); ok(s.step(0.016, 0.006, 1).size() == 4, "a jump clears every old print at once")

## Every page of the wiki is read into blocks without markdown left over, and all its links and pictures lead somewhere.
func test_wiki_pages() -> void:
	var ids: Array = []; for g in Wiki.groups(): ids.append_array(g[1])
	ok(ids.size() >= 45 and ids.size() == DirAccess.get_files_at(Wiki.DIR).size() - 1, "%d pages in README" % ids.size())
	for id: String in ids:
		var p := Wiki.page(id); ok(p.get("title", "") != "" and p.says != "" and p.blocks, "%s: title, words beside it, blocks" % id)
		var pieces: Array = []; var links: Array = p.foot.map(func(f): return f[1]); var pics: Array = []
		for b: Dictionary in p.blocks:
			if b.k == "img": pics.append(b.src)
			if b.k in ["p", "li", "h"]: pieces.append(b.runs)
			if b.k == "table":
				for row: Array in [b.head] + b.rows: pieces.append_array(row)
		for l: Array in pieces:
			var t := ""
			for r: Dictionary in l:
				if r.has("url"): links.append(r.url)
				if r.has("img"): pics.append(r.img)
				if not r.has("c"): t += r.t
			for bad in ["**", "](", "<img", "<!--", "<details", "`"]: ok(not t.contains(bad), "%s: %s left in: %s" % [id, bad, t])
		for u: String in links:
			var to := Wiki.link(id, u)
			if to[0] == "page": ok(Wiki.page(to[1]) and (to[2] == "" or Wiki.page(to[1]).blocks.any(func(b): return b.k == "h" and b.slug == to[2])), "%s: link %s" % [id, u])
		for src: String in pics: ok(Wiki.picture(src) != null, "%s: picture %s" % [id, src])

func test_wiki_parse() -> void:
	var p := Wiki.parse("<!-- from: x -->\n# A `b`\n\nsee **[the *x*](a.md#b) `**`** and\nmore\n\n## Twice\n## Twice\n\n|  |  |\n|---|--:|\n| `a|b` | c\\|d |\n\n<details><summary>Boo</summary>\n\n1. one\n\n</details>\n\n[All pages](README.md) · [B](b.md)\n")
	var b: Array = p.blocks; ok(p.title == "A b" and p.foot == [["B", "b.md"]] and b.size() == 5, "%s" % [p])
	ok(Wiki.plain(b[0].runs) == "see the x ** and more" and b[0].runs[1] == {t = "the ", b = true, url = "a.md#b"} and b[0].runs[2].i, "%s" % [b[0].runs])
	ok(b[1].slug == "twice" and b[2].slug == "twice-1", "repeated headings")
	ok(b[3].head == [] and b[3].right == [false, true] and b[3].rows[0].size() == 2 and Wiki.plain(b[3].rows[0][0]) == "a|b" and Wiki.plain(b[3].rows[0][1]) == "c|d", "%s" % [b[3]])
	ok(b[4].k == "li" and b[4].n == 1 and b[4].hide == "Boo", "%s" % [b[4]])
	var f: Dictionary = Wiki.parse("```mermaid\nflowchart LR\n  A[Gather] --> B[Sell]\n  B --> A\n```\n").blocks[0]
	ok(f.nodes == {A = "Gather", B = "Sell"} and f.edges == [["A", "B"], ["B", "A"]], "%s" % [f])
	ok(Wiki.link("a", "#c") == ["page", "a", "c"] and Wiki.link("a", "../SERVER.md#x") == ["web", Wiki.REPO + "blob/main/docs/SERVER.md#x"] and Wiki.path("../../media/x.jpg") == "res://media/x.jpg", "links")

func test_wiki_search() -> void:
	var dash := Wiki.search("dash")
	ok(dash.slice(0, 2).any(func(r): return r.page == "movement" and r.slug == "dash"), "dash: %s" % [dash.slice(0, 3)])
	var a := Wiki.search("serpent basket"); var b := Wiki.search("basket SERPENT"); ok(a and b and a.any(func(r): return r.slug == "serpent-baskets") and b.any(func(r): return r.slug == "serpent-baskets"), "any order")
	ok(Wiki.search("qqzzxv").is_empty() and Wiki.search("").is_empty() and Wiki.search("a").is_empty(), "nothing")
	ok(Wiki.search("Fell the most raiders").is_empty(), "spoilers stay unsaid: %s" % [Wiki.search("Fell the most raiders")])
	for r: Dictionary in a: ok(r.say.length() <= 96, r.say)

func test_wiki_about() -> void:
	var there := func(kind: String, what: String) -> void:
		var q := Wiki.about(kind, what); var p: Dictionary = Wiki.page(q[0]) if q else {}
		ok(p and (q[1] == "" or p.blocks.any(func(b): return b.k == "h" and b.slug == q[1])), "%s %s: %s" % [kind, what, q])
		if q and q[2] != "" and p: ok(Wiki._has_row(p, q[1], q[2]), "%s %s: no row %s in %s#%s" % [kind, what, q[2], q[0], q[1]])
	for k in Data.BUILDINGS: there.call("building", k)
	for k in Data.ITEMS: there.call("item", k)
	for k in Data.ENEMIES.keys() + Wiki.THINGS.keys(): there.call("thing", k)
	for k in Data.BEASTS: there.call("beast", k)
	for k in Wiki.WINDOWS: there.call("window", k)
	for k in Wiki.FEATURES: there.call("feature", k)
	ok(Wiki.about("building", "nothing") == [] and Wiki.about("item", "nothing") == [], "unknown")
func test_wiki_shapes() -> void:
	for src in ["img/works.jpg", "img/ledger.jpg", "../../media/worm.jpg"]: var index_ := Wiki.picture(src); ok(index_ != null and absf(Wiki.shape(src) - float(index_.get_height()) / index_.get_width()) < 0.001, "%s: %s" % [src, Wiki.shape(src)])
	var i := Image.create(960, 596, false, Image.FORMAT_RGB8); var f := FileAccess.open("user://shape.jpg", FileAccess.WRITE); f.store_buffer(i.save_webp_to_buffer(true, 0.8)); f.close()   # as addons/wiki packs them
	ok(absf(Wiki.shape_of("user://shape.jpg") - 596.0 / 960.0) < 0.001, "WebP under the name of a jpg: %s" % Wiki.shape_of("user://shape.jpg")); DirAccess.remove_absolute("user://shape.jpg")
