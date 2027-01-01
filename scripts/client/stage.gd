class_name Stage
extends RefCounted
## Builds showcase situations directly in the simulation. Used by screenshots, the trailer and benchmarks.

## Both giants and an old worm go through everything they can be, for tests/net.sh.
static func parade(at: Node, s: Sim) -> void:
	var l := []; for k in Data.GIANTS: var e := s.spawn("harvester", Data.erg_center(0) + Vector2(60.0 * l.size(), 0), k); e.maxhp = 1e9; e.hp = 1e9; l.append(e)
	var o := s.spawn("worm", Data.erg_center(0) + Vector2(0, 200), "old"); o.maxhp = 1e9; o.hp = 1e9; l.append(o); var n := [0]; var t := Timer.new(); t.wait_time = 0.4; at.add_child(t); t.start()
	t.timeout.connect(func():
		n[0] += 1
		for e: Sim.Ent in l:
			if not s.ents.has(e.id): s.ents[e.id] = e
			var w: Array = ["approach", "emerge", "circle", "leave"] if e.kind == "worm" else ["idle", "seek", "go", "dig", "home", "unload"]; e.state = w[n[0] % w.size()]; if e.kind == "worm": e.t = 0.0; continue
			var k: int = n[0] % 4; e.lift = 0.6 if k == 1 else 0.0; e.from = e.pos; e.to = e.pos; e.span = 20.0; e.call = 9.0 if k == 2 else 0.0; e.queue = 5.0 if k == 3 else 0.0; e.dig = k == 0; e.auto = n[0] % 3 == 0; e.hopper = n[0] * 10.0; e.quiet = 1e9)
static func rich(s: Sim, level := 9, hub := true) -> void:
	s.parts.fruit.uproot()   # out of the way of what is staged. Whoever joins or prepares a picture plants it beside that
	if hub and s.fac.home() == null: s.old_hub()
	for t in Data.TECHS: s.techs[t] = true
	s.gear["*"] = Data.GEAR.keys()
	for k in Data.ITEMS: s.storage[k] = 900 + (hash(k) % 500)
	s.credits = 4.2e6; s.level = level; s.objective = Data.OBJECTIVES.size() - 1; s._cap = 6000
	for i in s.claims.size(): s.claims[i] = true
	s.spice.set_claims(s.claims); s.raid_t = 1e9; s.rogue_t = 1e9; s.storm_t = 1e9; s.contract_t = 1e9; s.threat = -1e9
## A world late in the game as a host has to tell of it, for --full and tests/net.sh with FULL=1: 2500 buildings, streams that carry goods and fires
## that burn among them, 24 shrines and their pilgrims, three chariots, both giants at work, five harvesters, 24 raiders and three serpents. What would strike somebody stays far out,
## and there is room round the hub for eight who build.
static func full(at: Node, s: Sim) -> void:
	seed(7); rich(s, 12); for k in Data.ITEMS: s.glut[k] = 0.13 + hash(k) % 700 / 1000.0
	shrines(s, 24, Vector2i(0, 62)); chariots(s); var f := s.fac; for k in Data.ITEMS: s.storage[k] = 5000
	s.storage.ore_fe = 1000000; s.fac.load_made(range(Data.KEYS.size()).reduce(func(a, i): a[Data.KEYS[i]] = 40000 + i * 977; return a, {}))
	var spots := []; for x in range(-120, 121, 11): for y in range(-120, 121, 3): if Vector2(x + 5, y).length() > 48.0: spots.append(Vector2i(x, y))
	spots.sort_custom(func(a, b): return a.length_squared() < b.length_squared()); var n := 0
	for t: Vector2i in spots:   # a wellhouse, a fire and a chest with streams between them, every fifth a ring that runs for ever, every seventh what a base has besides
		if f.all.size() > 2440: break
		n += 1; var l := []; for x in 10: for y in 2: l.append(t + Vector2i(x, y))
		if l.any(func(q): return f.at(q) != null): continue
		if n % 5 == 0:
			for x in 20: var b := f.add("belt%d" % (n % 3 + 1), t + (Vector2i(x, 0) if x < 10 else Vector2i(19 - x, 1)), 0 if x < 9 else 1 if x == 9 else 2 if x < 19 else 3); b.item = ["plate", "ore_fe", "", "gear"][(x + n) % 4]
		elif n % 7 == 0:
			for q in [["turret", 0], ["wall", 3], ["solar", 5], ["wall", 9]]: f.add(q[0], t + Vector2i(q[1], 0), n & 3)
		else:
			f.add("port", t, 0).filter = "ore_fe"; for x in [1, 2]: f.add("belt1", t + Vector2i(x, 0), 0)
			var b := f.add("smelter", t + Vector2i(3, 0), 0); f.set_recipe(b, "plate"); for x in [5, 6, 7]: f.add("belt1", t + Vector2i(x, 0), 0)
			f.add("crate", t + Vector2i(8, 0), 0)
	for i in 6: var b := f.add("reactor", Vector2i(-60 + i * 6, 126), 0); f.nat.give(b.id, Data.IDX.canned, 200)
	harvesters(s, 5); for i in 40: s.ruins.append([["belt1", "wall", "turret", "smelter"][i % 4], Vector2i(-90 + i * 2, 100), i & 3, "", "", Vector2(i, 200)])
	var far := []; for k in Data.GIANTS: var e := s.spawn("harvester", Data.erg_center(0) + Vector2(70.0 * far.size() - 40.0, 60), k); e.maxhp = 1e9; e.hp = 1e9; e.auto = true; e.state = "seek"; e.quiet = 1e9; far.append(e)
	for q in VILLAGE: if s.parts.village.deck.why(q[0], Vector2i(q[1], q[2]), q[3]) == "": s.parts.village.deck.put(q[0], Vector2i(q[1], q[2]), q[3])
	var out: Array[Sim.Ent] = []; for i in 24: out.append(s.spawn("enemy", Vector2.from_angle(i * 0.26) * 420.0, ["raider", "duelist", "gunner", "saboteur"][i % 4]))
	for i in 3: out.append(s.spawn("worm", Vector2.from_angle(2.0 + i) * 560.0, "old" if i == 0 else ""))
	for e in out: e.maxhp = 1e9; e.hp = 1e9; e.house = out.find(e) % 4; e.set_meta("spot", e.pos)
	var t := Timer.new(); t.wait_time = 0.2; at.add_child(t); t.start(); t.timeout.connect(func():
		for e in out:
			s.ents[e.id] = e; var spot: Vector2 = e.get_meta("spot"); if e.kind == "worm": e.state = "circle"; e.t = 0.0
			if e.pos.distance_to(spot) > 60.0: e.pos = spot)
	s._count_buildings(); print("FULL %d buildings, %d of them belts, %d creatures, welcome %d bytes, state %d" % [f.all.size(), f.nat.belt_count(), s.ents.size(), var_to_bytes(s.welcome()).size(), var_to_bytes(s.slow_state()).size()])
## A finished world with full stores and nothing on the way, for --flood: the crew has only to say yes at the table.
static func last_day(s: Sim) -> void:
	rich(s, Data.PROPHECIES.size() - 1); home(s); s.finished = true; s.rules.plagues = false; s.psalms = {labour = 4}; for k in Data.ITEMS: s.storage[k] = 5000
## So many shrines round a place, as close as their pilgrims leave each other room. The machines feel no more than fifty of them, seen are all.
static func shrines(s: Sim, n: int, mid := Vector2i(0, 40), gap := 8.0) -> void:
	var l: Array[Vector2i] = []
	for i in 6000:
		if l.size() >= n: break
		var t := mid + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.1); if s.fac.can_place("shrine", t) == "" and l.all(func(q): return Vector2(q - t).length() >= gap): s.fac.add("shrine", t, 0); l.append(t)
	s._count_buildings()
## What a player has built: the shack, then rooms on one slab around a yard.
static func home(s: Sim, rooms := 5) -> void:
	put(s, "shack", Vector2i(-2, -2), 2); put(s, "mast", Vector2i(-6, 2))
	for i in rooms:
		var at: Vector2i = [Vector2i(3, -2), Vector2i(3, 1), Vector2i(3, 4), Vector2i(6, 4), Vector2i(6, 7)][i]
		for q in Factory.kit(at, [1, 2, 2, 0, 0][i]): if s.fac.can_place(q[0], q[1], q[2]) == "": s.fac.add(q[0], q[1], q[2])
	for q in [["bed", 3, -2], ["rack", 5, 1], ["rack", 4, 1], ["rack", 3, 4]]: put(s, q[0], Vector2i(q[1], q[2]))
	if rooms: put(s, "windtrap", Vector2i(-7, -5)); put(s, "turbine", Vector2i(-16, -9)); put(s, "turret", Vector2i(-7, 7))
	s._count_buildings()
## The four stations round the shack, the garage, the airfield and the nest with their free ground, and somebody working at each.
static func stations(s: Sim, busy := true) -> void:
	home(s, 5)
	for q in [["study", Vector2i(-4, 7), 1, 0], ["workshop", Vector2i(-8, 8), 1, 0], ["garage", Vector2i(14, -9), 1, 28], ["airfield", Vector2i(-19, 8), 1, 0], ["nest", Vector2i(-20, -8), 1, 0], ["law", Vector2i(2, 9), 1, 0]]:
		var n: int = Data.BUILDINGS[q[0]].size
		for i in 1200:
			var t: Vector2i = q[1] + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 0.8); if s.fac.can_place(q[0], t, q[2]) != "" or q[3] and not s._lane((Vector2(t) + Vector2(n, n) * 0.5) * 2.0, Vector2(Factory.DIRS[q[2]]), q[3]): continue
			var b := s.fac.add(q[0], t, q[2]); b.timer = 1e9 if busy else 0.0; break
	s._count_buildings()
## Rules on the tables of stone, some of which apply.
## You at step II as a husbandman with some of a smith, and three others of whom two are smiths.
static func callings(s: Sim) -> void:
	var c: Callings = s.parts.callings; var names := ["Ilyra", "Tahn", "Sabri"]
	for i in 3: if not s.players.has(2 + i): var q := s.join(2 + i, names[i]); q.guise = Look.any([8, 3, 5][i]); q.fair = true
	var of := [["husbandman", {husbandman = 190.0, smith = 45.0}], ["smith", {smith = 320.0}], ["smith", {smith = 110.0}], ["watchman", {watchman = 30.0}]]
	for i in 4: c.folk[Pins.key(s.players[1 + i])] = {now = of[i][0], had = of[i][1]}
	c._tell(s.players[1]); c._tell_all()
static func laws(s: Sim, n := 4) -> void:
	var l: Law = s.parts.law; var all := [["over", "plate", 100, "make", "plate"], ["power", "", 0, "rest", "assembler"], ["under", "raw_spice", 120, "give", "raw_spice"], ["raid", "", 0, "rest", "smelter"], ["night", "", 0, "rest", "sandpump"], ["over", "canned", 1000000, "make", "canned"], ["under", "ore_cu", 500, "make", "wire"], ["over", "frame", 40, "give", "steel"], ["night", "", 0, "rest", "seller"], ["over", "tooth", 12500, "rest", "assembler"]]
	l.take({laws = range(n).map(func(i): return [i + 1, all[i], ["Ada", "Tahn", "Ilyra"][i % 3]])}); l.second()

## A shaft that is open above the largest hall it can reach, a dug way with pillars, seams with diggers, and a hoist. -> the shaft, the hall, both ends of the way.
static func caverns(s: Sim) -> Array:
	var nat := s.terrain.nat; var halls := Array(nat.halls()); halls.sort_custom(func(a, b): return Vector2(a.x - Data.CAVERN.aside * 2.0, a.z).length() < Vector2(b.x - Data.CAVERN.aside * 2.0, b.z).length()); var b: Factory.B; var hall := Vector3.ZERO
	for h: Vector3 in halls:
		for i in 400:
			var t := Data.other_end(Factory.tile(h)) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 0.4); if b == null and s.fac.can_place("shaft", t) == "": b = s.fac.add("shaft", t, 0); hall = h
		if b: break
	b.recipe = Caverns.OPEN; s.parts.caverns._cut(Caverns.room(b)); var o := Factory.tile(Vector3(hall.x, 0, hall.z)); var t := o; var from := Vector2.ZERO; var pits := 0
	for i in 40:
		t.x += 1; if not nat.solid(t): continue
		if from == Vector2.ZERO: from = Vector2(t) * 2.0 + Vector2(-3, 1)
		s.parts.caverns._cut([t, t + Vector2i(0, 1)]); pits += 1; if pits % 4 == 0: put(s, "pillar", t)
		if pits > 16: break
	for v in s.terrain.ores: if Data.below(v.pos.x) and Vector2(hall.x, hall.z).distance_to(v.pos) < hall.y: put(s, "miner", Factory.tile(Vector3(v.pos.x, 0, v.pos.y)) - Vector2i.ONE)
	for q in [[-2, 3], [3, -3], [0, -5]]: put(s, "lampstand", o + Vector2i(q[0], q[1]))
	for q in [[-4, 0], [4, 2], [-1, 5], [5, -2], [-5, -3]]: if put(s, "hoist", o + Vector2i(q[0], q[1])): break
	s._count_buildings(); return [b, hall, from, Vector2(t) * 2.0]
## A harbour on the nearest shore, with friends, a ship of theirs at the quay and two more under way.
static func harbour(s: Sim) -> void:
	for i in range(200, 20000):
		var t := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 0.9); var rot := range(4).filter(func(r): return s.fac.can_place("harbour", t, r) == ""); if rot: s.fac.add("harbour", t, rot[0]); break
	s._count_buildings(); trade(s)
static func trade(s: Sim) -> void:
	var p: Harbour = s.parts.harbour; var id := func(k: int) -> String: return ("%d" % k).repeat(32)
	p.mark = id.call(9); p.lying = {steel = 260, circuit = 90}; p.yard = {glass = 140}
	var f := func(k: int, name: String, owner: String, level: int, away: int) -> Dictionary: return {id = id.call(k), name = name, owner = owner, away = away, about = {level = level, ashore = roundi(Data.ashore(level, 0)), knows = Harbour.useful(Data.TECHS.keys().filter(func(t): return Data.TECHS[t].level <= level))}}
	var v := func(k: int, side: String, name: String, cargo: Dictionary, pay: Dictionary, state: String, turn: String, wait: int) -> Dictionary: return {id = id.call(k), side = side, name = name, cargo = cargo, take = cargo, pay = pay, state = state, turn = turn, rev = 0, wait = wait}
	p.known = {code = "FIG-TREE-42", friends = [f.call(1, "Havilah", "Ada", 6, 60), f.call(2, "Land of Nod", "Jubal", 4, 7300), f.call(3, "The land of Ophir beyond the great river", "Sabri of the long river", 9, 200000)], voyages = [
		v.call(4, "to", "Havilah", {steel = 200, motor = 40}, {glass = 300}, "open", "to", 0), v.call(5, "from", "The land of Ophir beyond the great river", {plate = 400, gear = 120}, {circuit = 80}, "open", "to", 254), v.call(6, "from", "Land of Nod", {wire = 500}, {glass = 200}, "open", "from", 0), v.call(7, "from", "Havilah", {canned = 60}, {motor = 30}, "agreed", "from", 433)]}
static func belt(s: Sim, type: String, a: Vector2i, b: Vector2i) -> void:
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y)); var r := Factory.DIRS.find(d)
	while true:
		if s.fac.can_place(type, a) == "": s.fac.add(type, a, r)
		if a == b: return
		a += d
static func put(s: Sim, type: String, p: Vector2i, rot := 0, recipe := "") -> Factory.B:
	var kept := s.fac.keep_out; s.fac.keep_out = []; var no := s.fac.can_place(type, p); s.fac.keep_out = kept   # a picture has its machines on held ground as well
	if no != "": return null
	var b := s.fac.add(type, p, rot); if recipe != "": s.fac.set_recipe(b, recipe)
	return b
## The temple with so many of its stages, and so much of the goods for the next one, 0 to 1. It stands as near to a place as there is room and level ground, or its stairs would end in the air.
static func temple(s: Sim, stage := 7, of := 0.0, near := Vector2i(30, 30), rot := 2) -> Factory.B:
	var b: Factory.B = null; for i in 4000: var t := near + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.2); if s.fac.can_place("temple", t, rot) == "" and s.fac._flat(t, 16) == "": b = s.fac.add("temple", t, rot); break
	if b == null: return null
	var p: Temple = s.parts.temple; p.stage = stage; p.given = Data.TEMPLE.gifts.keys().slice(0, stage); p.have = {}; p.next = ""; var c := Data.temple_cost(stage, s.crew); for k in c: var n := int(c[k] * of); if n > 0: p.have[k] = n
	p._look(); s.mods_changed(); s._count_buildings(); return b
## A full production district on the plateau.
static func base(s: Sim) -> void:
	for k in ["raw_spice", "refined", "plate", "wire"]: s.storage[k] = 5000
	# spice row: storage -> refineries -> canning -> lift
	for i in 4:
		var y := -10 - i * 5; var pt := put(s, "port", Vector2i(-26, y + 1)); if pt: pt.filter = "raw_spice"
		belt(s, "belt2", Vector2i(-25, y + 1), Vector2i(-22, y + 1)); put(s, "refinery", Vector2i(-21, y)); belt(s, "belt2", Vector2i(-18, y + 1), Vector2i(-13, y + 1))
	belt(s, "belt3", Vector2i(-12, -24), Vector2i(-12, -5)); belt(s, "belt3", Vector2i(-12, -4), Vector2i(-5, -4)); put(s, "seller", Vector2i(-4, -9), 1)
	# metal row
	for i in 6:
		var x := 8 + i * 4; var pt := put(s, "port", Vector2i(x, 12), 1); if pt: pt.filter = "ore_fe"
		belt(s, "belt1", Vector2i(x, 13), Vector2i(x, 14)); put(s, "smelter", Vector2i(x, 15), 1); belt(s, "belt1", Vector2i(x, 17), Vector2i(x, 18))
	belt(s, "belt2", Vector2i(32, 19), Vector2i(3, 19)); belt(s, "belt2", Vector2i(2, 19), Vector2i(2, 3))
	for i in 3: put(s, "assembler", Vector2i(12 + i * 5, 4), 1, ["gear", "motor", "circuit"][i])
	for i in 7: put(s, "turbine", Vector2i(-34 + i * 4, 26 + (i % 2) * 3), 2)
	for i in 4: put(s, "solar", Vector2i(20 + i * 3, -14)); put(s, "solar", Vector2i(20 + i * 3, -18))
	for i in 3: put(s, "silo", Vector2i(-30 + i * 4, 6)); put(s, "windtrap", Vector2i(-31 + i * 4, 14), 2)
	put(s, "reactor", Vector2i(12, -26)); for i in 3: put(s, "generator", Vector2i(4 + i * 3, -16), 2)
	put(s, "statue", Vector2i(-3, -40), 1); put(s, "shrine", Vector2i(-14, 30), 2); put(s, "barracks", Vector2i(30, 2), 0); put(s, "dock", Vector2i(-10, 34)); put(s, "pad", Vector2i(-6, 44), 3)
	belt(s, "belt2", Vector2i(-4, 43), Vector2i(-4, 4))
	for i in 8: put(s, "wall", Vector2i(44, -8 + i * 2)); put(s, "turret", Vector2i(42, -7 + i * 2))
	put(s, "harpoon", Vector2i(38, 14)); put(s, "worm_pen", Vector2i(-24, 74)); s._count_buildings()
## The same base dressed, with a grove wherever there is room, or subdued, with thorns over its streams.
static func tended(s: Sim, dress: bool) -> void:
	var l: Land = s.parts.land; l.settle()
	if dress:
		for i in range(-5, 6): for j in range(-5, 6): var p := Vector2i(i * 8, j * 8); if Vector2(p).length() <= 40.0: put(s, "grove", p, (i + j) & 3)
	l.settle(); if not dress: for id in Array(l._streams()).slice(0, 24): l._thorn(id)
## A farm that has been worked for years, its front to the south, and three who keep a feast in it. The table.
static func farm(s: Sim, o: Vector2i) -> Factory.B:
	var add := func(k: String, x: int, y: int, r := 1) -> Factory.B: return s.fac.add(k, o + Vector2i(x, y), r)
	for q in [["bakehouse", -1, 0], ["vineyard", 4, 0], ["hive", 8, 0], ["hive", -3, 1], ["fold", 11, -2], ["grove", -6, 0], ["grove", 16, 4], ["grove", 9, 7], ["windtrap", -10, 5], ["solar", 8, -4], ["field", -4, 5], ["field", 0, 5]]: add.call(q[0], q[1], q[2])
	for q in [["water", Vector2i(-8, 6), Vector2i(-5, 6)], ["water", Vector2i(1, 13), Vector2i(1, 8)], ["wheat", Vector2i(1, 4), Vector2i(1, 3)], ["water", Vector2i(10, 12), Vector2i(10, 3)], ["water", Vector2i(10, 2), Vector2i(7, 2)]]:
		var d: Vector2i = (q[2] - q[1]).sign(); var a: Vector2i = q[1]; while a != q[2] + d: s.fac.add("belt1", o + a, Factory.DIRS.find(d)).item = q[0]; a += d
	for k in ["field", "vineyard", "hive", "fold"]: for b: Factory.B in s.fac.of(k): b.inv = {water = 40, wheat = 30} if k == "fold" else {water = 40} if k != "hive" else {}; b.out = {Data.recipes_for(k)[0]: 12}
	s.fac.of("bakehouse")[0].inv = {wheat = 60, water = 30}; var t: Factory.B = add.call("table", 5, 6); s.parts.farm.tables[t.id] = {t = 1e9, who = []}; s.parts.farm.second()
	for q: Sim.P in s.players.values(): s.parts.farm.fed[q.name] = 732.0
	return t
## One of every machine, facing the same way, on the plain south of the hub.
static func works(s: Sim) -> void:
	var x := -26; for k in ["smelter", "assembler", "refinery", "generator", "reactor", "seller", "silo"]: s.fac.add(k, Vector2i(x, 24), 1); x += int(Data.BUILDINGS[k].size) + 3
	x = -24; for k in ["miner", "derrick", "sandpump", "windtrap", "turbine", "solar", "catapult", "harpoon", "repair", "turret", "thumper", "splitter", "grove"]: s.fac.add(k, Vector2i(x, 32), 1); x += int(Data.BUILDINGS[k].size) + 2
	x = -38; for k in ["garage", "airfield", "nest", "worm_pen", "pad", "dock", "barracks", "shrine", "shack", "study", "workshop", "crate", "statue"]: s.fac.add(k, Vector2i(x, 13), 2 if Data.BUILDINGS[k].kind == "station" else 0); x += int(Data.BUILDINGS[k].size) + 3
	x = -40; for k in ["sorter", "tunnel", "wall", "bed", "rack"]: s.fac.add(k, Vector2i(x, 32), 0); x += 3
	for i in 3: var p := s.fac.add("port", Vector2i(-24, 37 + i * 2), 0); p.filter = ["plate", "raw_spice", "circuit"][i]; belt(s, "belt%d" % (i + 1), Vector2i(-23, 37 + i * 2), Vector2i(20 - i * 2, 37 + i * 2)); belt(s, "belt%d" % (i + 1), Vector2i(21 - i * 2, 37 + i * 2), Vector2i(21 - i * 2, 45))
	for q in Factory.kit(Vector2i(30, 36), 0): s.fac.add(q[0], q[1], q[2])
	s._count_buildings(); s.ruins.append(["smelter", Vector2i(-4, 48), 0, "", "", Vector2(-9, 100)])
## Every building that has tiers, in groups: a column for each type, a row for each tier with the first in front. For `--shot tiers`.
const TIERED := {veins = ["miner", "sandpump", "windtrap", "wall", "tunnel"], works = ["smelter", "assembler", "refinery"], pens = ["worm_pen"], stores = ["crate", "rack", "silo", "pad", "stop"], power = ["turbine", "solar", "generator", "reactor"], guard = ["turret", "harpoon", "repair", "barracks", "dock"]}
static func tiers(s: Sim) -> Dictionary:
	var out := {}; var z := 30
	for g: String in TIERED:
		var wide := 0; var deep := 0; var rows := 0
		for k: String in TIERED[g]: var n: int = Data.BUILDINGS[k].size; wide += n + 1; deep = maxi(deep, n); rows = maxi(rows, Tiers.count(k))
		var x := -wide / 2; var mid := z + (deep + 1) * rows / 2
		for k: String in TIERED[g]:
			var n: int = Data.BUILDINGS[k].size
			for t in range(1, Tiers.count(k) + 1): var b := s.fac.add(k, Vector2i(x + (n - 1) / 2 * 0, z + (deep + 1) * (rows - t)), 1); if t > 1: s.fac.refit(b, t)
			x += n + 1
		out[g] = [Vector2(0.0, mid * 2.0), wide * 2.0, (deep + 1) * rows * 2.0]; z += (deep + 1) * rows + 8
	s._count_buildings(); return out
static func harvesters(s: Sim, n: int, erg := 0) -> void:
	var c := Data.erg_center(erg)
	for i in n: var e := s.spawn("harvester", c + Vector2.from_angle(i * 1.9) * (14.0 + i * 11.0)); e.maxhp = 600; e.hp = 600; e.auto = true; e.state = "seek"; e.yaw = i * 1.3
	for i in 3: put(s, "derrick", Vector2i(int(c.x / 2) - 14 + i * 9, int(c.y / 2) + 20))
## A garden at work: one long stream that winds between every kind of machine, and two more beside it. For the trailer and the pictures in the README.
const WINDS := [Vector2i(-23, 46), Vector2i(-12, 46), Vector2i(-12, 38), Vector2i(-2, 38), Vector2i(-2, 47), Vector2i(8, 47), Vector2i(8, 36), Vector2i(20, 36)]
static func vale(s: Sim) -> void:
	var line := func(type: String, L: Array, item: String) -> void:
		var q: Factory.B = put(s, "port", L[0] - Vector2i(signi(L[1].x - L[0].x), signi(L[1].y - L[0].y)), 0); if q: q.filter = item
		for i in L.size() - 1: var d := Vector2i(signi(L[i + 1].x - L[i].x), signi(L[i + 1].y - L[i].y)); belt(s, type, L[i], L[i + 1] - (d if i < L.size() - 2 else Vector2i.ZERO))
	line.call("belt1", WINDS, "raw_spice"); line.call("belt1", [Vector2i(-23, 52), Vector2i(13, 52), Vector2i(13, 41), Vector2i(20, 41)], "circuit"); line.call("belt1", [Vector2i(-21, 34), Vector2i(4, 34), Vector2i(4, 29), Vector2i(20, 29)], "plate")
	for q in [["seller", 21, 34], ["silo", 21, 40], ["silo", 21, 27], ["smelter", -21, 42], ["smelter", -17, 42], ["generator", -20, 48], ["windtrap", -16, 48], ["assembler", -10, 41], ["windtrap", -6, 40], ["solar", -6, 44], ["solar", -10, 48], ["turbine", -5, 49], ["refinery", 1, 41], ["solar", 5, 38], ["windtrap", 1, 37], ["miner", 5, 43], ["turbine", 3, 49], ["solar", 9, 48], ["assembler", 9, 42], ["derrick", 10, 38], ["miner", 16, 38], ["windtrap", 15, 43], ["reactor", 15, 46], ["solar", 10, 32], ["assembler", 14, 31], ["turbine", 7, 31], ["smelter", 0, 30], ["windtrap", -4, 30], ["solar", -8, 30], ["generator", -12, 30], ["assembler", -17, 30], ["turbine", -21, 29], ["sandpump", -19, 37], ["solar", -15, 37], ["refinery", -9, 35], ["thumper", 17, 33]]: put(s, q[0], Vector2i(q[1], q[2]), 1)
	s._count_buildings()
## 24 rows of smelters with their belts: about what a finished planet looks like.
## A closed hall of n by n tiles with something in every one, its pieces in the order in which they would be carved.
static func hall(n: int) -> Array:
	var h := []; for y in n: for x in n: h.append(["floor", x, y, 0, "", ""]); h.append(["roof", x, y, 0, "", ""]); h.append(["rack", x, y, 0, "", ""])
	for i in n: for q in [["panel", 0, i, 0], ["panel", n, i, 0], ["door" if i == n / 2 else "panel", i, 0, 1], ["panel", i, n, 1]]: h.append(q + ["", ""])
	return h
## One of everything that takes friends along, with somebody at the reins and every place taken. `key`: its kind, for a giant its sub. The
## crew stays the same from one to the next.
static func riders(s: Sim, key: String, at: Vector2) -> Sim.Ent:
	var big := Data.GIANTS.has(key); s.ents.clear(); s.worm_cd = 1e9; var e: Sim.Ent = s.spawn_worm(at, false, false, "") if key == "worm" else s.spawn("harvester" if big else key, at, key if big else "")
	e.maxhp = 9e9; e.hp = 9e9; e.quiet = 1e9; e.yaw = 0.0; e.y = s.terrain.height(at.x, at.y) + (2.0 if key == "thopter" else 0.0); e.driver = 2; e.state = "ride" if key == "worm" else "idle"
	for q in crew(s, 7): q.on = 0; q.seat = 0; q.vehicle = 0; q.worm = 0; q.pos = s.terrain.at(at + Vector2(80, 0))
	var by: Sim.P = s.players[2]; by.steer = Vector3(at.x, e.y, at.y); by.steer_yaw = 0.0; if key == "worm": by.worm = e.id
	else: by.vehicle = e.id
	for i in Village.seats(e): s.hold(s.players[3 + i], e.id, i)
	return e
## Friends who only stand where they are put. Nobody joins twice.
static func crew(s: Sim, n: int) -> Array:
	return range(n).map(func(i): var q: Sim.P = s.players[2 + i] if s.players.has(2 + i) else s.join(2 + i, "R%d" % i); q.guise = Look.any([8, 3, 5, 12, 41, 44, 47][i]); q.fair = true; return q)
## Posts of the scarlet cord round the works and out into the fields.
const CORDS := [Vector2i(-24, 26), Vector2i(-2, 25), Vector2i(20, 30), Vector2i(4, 42), Vector2i(-20, 46)]
static func cords(s: Sim) -> void:
	base(s); for t: Vector2i in CORDS: put(s, "cord", t); s.parts.cords.sync()
	s.parts.cords.ties[Cords.key(CORDS[1], CORDS[3])] = true
## A small base that runs, for the card about what one looks at: a fire that is fed, a hall that waits for glass, a pump, a chest, a burning bush and an
## eye, each with room before it to the south. Round `c`, in tiles.
const READOUT := {smelter = ["smelter", Vector2i(-8, 0)], hall = ["assembler", Vector2i(2, 0)], pump = ["sandpump", Vector2i(-9, 9)], chest = ["crate", Vector2i(-1, 9)], bush = ["generator", Vector2i(4, 9)], eye = ["turret", Vector2i(10, 9)]}
static func readout(s: Sim, c: Vector2i) -> void:
	var made := {}; var right := Factory.DIRS.find(Vector2i.RIGHT)
	for k in READOUT: made[k] = put(s, READOUT[k][0], c + READOUT[k][1], 0, {smelter = "plate", hall = "circuit"}.get(k, ""))
	for q in [["ore_fe", -12, 1, -9], ["wire", -2, 1, 1]]: var pt := put(s, "port", c + Vector2i(q[1], q[2])); if pt: s.fac.set_filter(pt, q[0]); belt(s, "belt1", c + Vector2i(q[1] + 1, q[2]), c + Vector2i(q[3], q[2]))
	for q in [[-6, 1, -5], [-7, 10, -6]]: belt(s, "belt1", c + Vector2i(q[0], q[1]), c + Vector2i(q[2], q[1])); put(s, "crate", c + Vector2i(q[2] + 1, q[1]))
	for x in [-10, -7, -4, -1]: put(s, "turbine", c + Vector2i(x, -6))
	if made.chest: made.chest.inv = {plate = 120, wire = 44, glass = 18, gear = 7}
	if made.bush: made.bush.inv = {fuel = 41}
	if made.eye: made.eye.inv = {glass = 12}
## Two streams that meet, are parted and pass an eye, with a side that is first at both places. Round `c`, eleven tiles to the west and six to the other sides.
static func flows(s: Sim, c: Vector2i) -> void:
	for k in ["plate", "wire"]: s.storage[k] = 5000
	for q in [["plate", Vector2i(-10, 0), Vector2i(-9, 0), Vector2i(-1, 0)], ["wire", Vector2i(-4, -5), Vector2i(-4, -4), Vector2i(-4, -1)]]: var pt := put(s, "port", c + q[1]); if pt: s.fac.set_filter(pt, q[0]); belt(s, "belt1", c + q[2], c + q[3])
	var sp := put(s, "splitter", c); var ey := put(s, "sorter", c + Vector2i(3, 0), Factory.DIRS.find(Vector2i.RIGHT)); put(s, "turbine", c + Vector2i(-9, 4)); put(s, "turbine", c + Vector2i(-6, 4))
	for q in [[1, 0, 2, 0], [4, 0, 5, 0], [0, 1, 0, 4], [0, -1, 0, -4], [3, 1, 3, 4], [3, -1, 3, -4]]: belt(s, "belt1", c + Vector2i(q[0], q[1]), c + Vector2i(q[2], q[3]))
	for at: Vector2i in [Vector2i(6, 0), Vector2i(0, 5), Vector2i(0, -6), Vector2i(3, 5), Vector2i(3, -6)]: put(s, "crate", c + at)
	if ey: s.fac.set_filter(ey, "plate")
	if sp: s.fac.set_filter(sp, str(posmod(Factory.DIRS.find(Vector2i.DOWN) - sp.rot, 4)))
	var m := s.fac.at(c + Vector2i(-4, 0)); if m: s.fac.set_filter(m, str(posmod(Factory.DIRS.find(Vector2i.UP) - m.rot, 4)))
## A village on the tortoise: a room with bed and shelves, a chest, eyes, balm, a mast, two lampstands, bulwarks along the rim and four people, one of
## them on the stair. `full`: with as much as it bears and seven, for tests/frames.sh.
const VILLAGE := [["bed", 2, 1, 0], ["rack", 4, 1, 0], ["crate", 0, 6, 0], ["turret", 0, 0, 0], ["turret", 6, 0, 0], ["repair", 6, 5, 0], ["mast", 0, 9, 0], ["lampstand", 1, 5, 0], ["lampstand", 4, 6, 0], ["wall", 1, 0, 0], ["wall", 2, 0, 0], ["wall", 4, 0, 0], ["wall", 5, 0, 0], ["wall", 0, 1, 0], ["wall", 0, 2, 0], ["wall", 0, 3, 0], ["wall", 6, 1, 0], ["wall", 6, 2, 0], ["wall", 6, 7, 0], ["wall", 6, 8, 0]]
const FOLK := [[Vector3(-1.6, 17.75, 5.4), 2.6], [Vector3(-4.4, 17.75, 9.6), -0.6], [Vector3(2.7, 18.0, 18.4), 0.2], [Vector3(3.9, 17.75, 10.6), 1.9], [Vector3(-1.5, 17.75, 11.4), 0.4], [Vector3(4.0, 17.75, 6.4), 2.8], [Vector3(-3.6, 17.75, 4.4), 1.2]]   ## where they stand and to where they look from the hull
static func village(s: Sim, at: Vector2, yaw := 0.7, full := false) -> Sim.Ent:
	var e := s.spawn("harvester", at, "behemoth"); e.maxhp = 9e9; e.hp = 9e9; e.quiet = 1e9; e.yaw = yaw; e.to = at; e.state = "idle"; var d: Deck = s.parts.village.deck; var l := []
	for i in 3: l.append_array([["window" if i == 1 else "panel", 2, 1 + i, 0], ["window" if i == 1 else "panel", 5, 1 + i, 0], ["panel", 2 + i, 1, 1], ["door" if i == 1 else "panel", 2 + i, 4, 1]])
	for y in 3: for x in 3: l.append(["roof", 2 + x, 1 + y, 0])
	l.append_array(VILLAGE); if full: for y in Deck.TILES.y: for x in Deck.TILES.x: l.append(["wall", x, y, 0])
	for q in l: if d.why(q[0], Vector2i(q[1], q[2]), q[3]) == "": d.put(q[0], Vector2i(q[1], q[2]), q[3])
	for q in [["crate", 3], ["turret", 2], ["wall", 2]]: for b: Factory.B in d.of(q[0]): d.fac.refit(b, q[1])   # as the trowel leaves them
	var who := crew(s, 7 if full else 4); for i in who.size(): var q: Sim.P = who[i]; q.deck = FOLK[i][0]; q.yaw = yaw + FOLK[i][1]; q.look = q.yaw; s.hold(q, e.id, Sim.WALKS)
	return e
static func city(s: Sim) -> void:
	for r in 12: for x in 14:
		var p := Vector2i(-110 + x * 4 + (r % 2) * 60, 40 + r * 7); var b := put(s, "smelter", p, 1); if b: belt(s, "belt2", p + Vector2i(1, -3), p + Vector2i(1, -1)); belt(s, "belt2", p + Vector2i(1, 2), p + Vector2i(1, 3))
	for r in 12: belt(s, "belt3", Vector2i(-50, 124 + r), Vector2i(50, 124 + r)); s.fac.give(s.fac.at(Vector2i(-50, 124 + r)), "plate", 1) if s.fac.has_method("give") else null
## What a host would tell of beasts that stand where the picture wants them, see NativeHerd.rows. l: [[kind, place, yaw, gait, metres a second, height over the ground]].
static func beasts(t: float, l: Array) -> PackedByteArray:
	var r := PackedByteArray(); r.resize(4 + l.size() * 10); r.encode_u32(0, roundi(t * 1000.0))
	for i in l.size():
		var q: Array = l[i]; var at: Vector2 = q[1] - Vector2(sin(q[2]), cos(q[2])) * float(q[4]) * t; var k := 4 + i * 10; r.encode_u16(k, i + 1); r[k + 2] = Beasts.KINDS.find(q[0])
		r.encode_u16(k + 3, roundi((at.x + 1024.0) * 32.0)); r.encode_u16(k + 5, roundi((at.y + 1024.0) * 32.0)); r[k + 7] = posmod(roundi(q[2] / TAU * 256.0), 256); r[k + 8] = q[3]; r[k + 9] = roundi(q[5] * 10.0)
	return r
const LOOP := Vector2i(18, -60)   ## the first corner of the golden track of `chariots`, on the plateau where it begins to fall
## A golden track with every kind of piece, two stops, five lamps and three chariots. The first has only one cart and waits for somebody at
## its reins, the second runs from stop to stop, the third burns low on a track of its own.
static func chariots(s: Sim) -> void:
	var o := LOOP; s.techs.chariots = true; var c: Part = s.parts.chariots; var line := func(a: Vector2i, b: Vector2i) -> void: belt(s, "track", o + a, o + b)
	line.call(Vector2i(0, 0), Vector2i(23, 0)); line.call(Vector2i(23, 0), Vector2i(23, 11)); line.call(Vector2i(23, 11), Vector2i(0, 11)); line.call(Vector2i(0, 11), Vector2i(0, 0))
	line.call(Vector2i(8, 0), Vector2i(8, 11)); line.call(Vector2i(16, -4), Vector2i(16, 13)); line.call(Vector2i(6, 15), Vector2i(21, 15))   # one inside, one across that ends in the grass on both sides, one apart
	for q in [Vector2i(5, 0), Vector2i(12, 0), Vector2i(12, 11), Vector2i(4, 11), Vector2i(8, 6)]: var b := s.fac.at(o + q); if b: s.fac.remove(b); s.fac.add("beacon", o + q, 0)
	var from := put(s, "stop", o + Vector2i(18, -4), 1); var to := put(s, "stop", o + Vector2i(1, 12), 3); if from == null or to == null: return
	for k in ["plate", "circuit", "gear"]: s.fac.nat.give(from.id, Data.IDX[k], 110)
	s.fac.nat.give(to.id, Data.IDX.canned, 90); c._sync(); c.stops[to.id].mode = 1; var l := []
	for q in [[Vector2i(10, 0), 1], [Vector2i(20, 0), 2], [Vector2i(18, 15), 4]]: if s.fac.rails.put(s.next_ent, o.x + q[0].x, o.y + q[0].y, q[1]): l.append(c._add(c.free_name(Data.CHARIOT_NAMES, c._names(c.list)), q[1]))
	if l.size() < 3: return
	for i in 3: l[i].load = [{plate = 60}, {circuit = 210, gear = 90}, {canned = 640}][i]
	l[1].orders = [[to.id, 2, 5], [from.id, 2, 5]]; l[2].low = Data.CHARIOT.low
## Two more face to face on one track, with a free block behind each: one will pass over the other. tight: without one, so that it hangs until the other is gone.
## The rain has fallen for so many seconds, with so many storeys on the raft and these things aboard: [part, id].
static func flood(s: Sim, sec: float, storeys := 1, load := []) -> void:
	var f: Flood = s.parts.flood; s.level = Data.PROPHECIES.size() - 1; s.finished = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.rules.plagues = false; f._begin(f._keel(), "Dana")
	for i in Data.ARK.storeys.size(): for k in Data.ARK.storeys[i]: f.have[k] = Data.ARK.storeys[i][k] if i < storeys else int(Data.ARK.storeys[i][k] * 0.35)
	for q in load: for r: Dictionary in s.parts[q[0]].cargo(): if r.id == q[1]: r.part = q[0]; r.who = "Ilyra"; f.rows.append(r); break
	f.t = sec; f._sink(1 << 30)
static func overhead(s: Sim, o: Vector2i, tight := false) -> void:
	var c: Part = s.parts.chariots; belt(s, "track", o - Vector2i(32, 0), o + Vector2i(32, 0)); for x in ([0] if tight else [-16, 0, 16]): var b := s.fac.at(o + Vector2i(x, 0)); if b: s.fac.remove(b); s.fac.add("beacon", b.pos, 0)
	var ends := [put(s, "stop", o + Vector2i(24, -4), 1), put(s, "stop", o + Vector2i(-28, -4), 1)]; if null in ends: return
	c._sync(); for i in 2: if s.fac.rails.put(s.next_ent, o.x - 7 + 14 * i, o.y, 2): var q: Dictionary = c._add(c.free_name(Data.CHARIOT_NAMES, c._names(c.list)), 2); q.orders = [[ends[i].id, 2, 60]]; q.load = [{plate = 380}, {gear = 210}][i]
## The base in one of the plagues, as if it had been there for a while: frogs on the streams west of the smelters, locusts on the wind flowers, four lampstands on
## the way to the hub that burn, a spring that is healed.
const STANDS: Array[Vector2i] = [Vector2i(-2, 12), Vector2i(5, 21), Vector2i(-10, 20), Vector2i(8, 1)]
static func plague(s: Sim, kind: String) -> void:
	base(s); for q in STANDS: if kind in ["darkness", ""]: put(s, "lampstand", q, 1)
	if kind == "": return
	var p: Plagues = s.parts.plagues; s.level = maxi(s.level, Data.PLAGUE.level); s.raid_t = 1e9; p.begin(kind); p.now.t = 200.0
	match kind:
		"frogs":
			p.frogs = []; var o := Vector2(5, 37); var l: Array = s.fac.all.values().filter(func(b): return Factory.beltlike(b)); l.sort_custom(func(a, b): return a.center().distance_squared_to(o) < b.center().distance_squared_to(o))
			for b: Factory.B in l: if p.frogs.size() < 26 and p.frogs.all(func(f): return Vector2(f.x, f.z).distance_to(b.center()) > 3.0 + 2.6 * fposmod(b.id * 0.618, 1.0)): p._frog(b.id, b.center())
		"locusts": var at: Vector2 = (s.fac.of("turbine")[3] as Factory.B).center(); p.now.cloud = {at = at, to = at, stay = 6.0, back = false}
		"darkness": p.now.out.clear()
		"blood": p.now.springs[0][2] = true
	p._apply()
## A mill on the bank that looks best for one: well fed, a house of bread and olives behind it. The mill.
static func mill(s: Sim) -> Factory.B:
	var best := INF; var at := Vector2i.ZERO; var turn := 0; var lv: float = s.terrain.level
	for i in range(-90, 91): for j in range(-90, 91):
		var c := Vector2(i, j) * 6.0; var h: float = s.terrain.height(c.x, c.y) - lv
		if h < 0.4 or h > 1.6 or c.length() < 70.0: continue
		for r in 4:
			var d := Vector2(Factory.DIRS[(r + 1) % 4]); var o := d.orthogonal(); var off := c.length() * 0.004
			for k in [[-6, 0], [-9, 8], [-8, -8], [-14, 2]]: var q: Vector2 = c + d * k[0] + o * k[1]; off += absf(s.terrain.height(q.x, q.y) - lv - 1.0)
			for k in [[5, 0], [10, 0], [8, 8], [8, -8]]: var q: Vector2 = c + d * k[0] + o * k[1]; off += maxf(0.0, s.terrain.height(q.x, q.y) - lv + 0.8) * 2.0
			var t := Factory.tile(Vector3(c.x, 0, c.y)); if off < best and s.fac.can_place("mill", t, r) == "": best = off; at = t; turn = r
	var m := s.fac.add("mill", at, turn); m.inv = {raw_spice = 400}; var back: Vector2i = -Factory.DIRS[(turn + 1) % 4]; var side: Vector2i = Factory.DIRS[turn]
	for q in [["bakehouse", back * 5 + side, turn], ["grove", back * 9 + side * 3, 0], ["grove", back * 5 - side * 4, 0], ["grove", back * 10 - side, 0]]:
		var a: Vector2i = at + q[1]; if s.fac.can_place(q[0], a, q[2]) == "": s.fac.add(q[0], a, q[2])
	for b: Factory.B in s.fac.of("bakehouse"): s.fac.set_recipe(b, "wafer"); b.inv = {flour = 90, honey = 40}
	return m
