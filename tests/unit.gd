extends SceneTree
## godot --headless --path . -s tests/unit.gd
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func sim() -> Sim:
	var s := Sim.new(5); s.old_hub(); s.storage = {}; for k in Data.ITEMS: s.storage[k] = 1000
	for t in Data.TECHS: s.techs[t] = true
	s.gear["*"] = Data.GEAR.keys()
	s.parts.land.fix(0.45)   # land that gives nothing and takes nothing. fix(-1.0) lets it live
	return s
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var all := get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only)); all.sort_custom(func(a, b): return LONG.find(a) > LONG.find(b))
	for m: String in all:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue   # another process has it, see tests/run.sh
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t])
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)
const LONG := ["test_belt_view", "test_autopilot", "test_wrecks", "test_worm_ride", "test_water"]   ## these first, the longest last here, so that no process is left alone with one

## Nobody dies of one blow: not at the last rank, not by the one who carries a charge for your walls.
func test_blows() -> void:
	for k in Data.ENEMIES:
		var s := sim(); s.raid_t = 1e9; s.join(1, "A"); s.level = Data.PROPHECIES.size() - 1; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(60, 60)); p.hp = Data.PLAYER_HP; p.shield = false
		var e := s.spawn("enemy", p.p2() + Vector2(0, 2.0), k); e.yaw = 0.0; e.dist = 1.0; e.target = p.p2(); s._enemy_strike(e, Data.ENEMIES[k]); ok(p.hp < Data.PLAYER_HP and p.hp >= 40.0, "%s leaves %.0f of 100" % [k, p.hp])

## A verse costs more every time, does what it says and is still there when the world is opened again.
func test_psalms() -> void:
	var s := sim(); s.join(1, "A"); s.raid_t = 1e9; s.level = 5; s.credits = 1e9; s.trust = true; var b := s.fac.add("study", Vector2i(12, 12), 0); s.players[1].pos = s.terrain.at(b.center() + Vector2(4, 0))
	s.request(1, "psalm", ["labour"]); ok(s.psalms.is_empty(), "not before its rank"); s.level = 9; var f := s.faith_boost(); var d := s.depth("plate"); var c0 := s.credits
	s.request(1, "psalm", ["labour"]); var c1 := s.credits; s.request(1, "psalm", ["labour"]); ok(s.psalms.get("labour", 0) == 2 and c1 - s.credits > (c0 - c1) * 1.2, "each verse is dearer")
	ok(is_equal_approx(s.faith_boost(), f * (1.0 + 2.0 * Data.PSALMS.labour.gain)), "machines run faster"); s.request(1, "psalm", ["plenty"]); ok(s.depth("plate") > d, "the market takes more"); s.request(1, "psalm", ["nothing"])
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.psalms == s.psalms, "kept in the save")

## A sample lifts a price that has fallen, never above the most, and less the more people are here.
func test_caravan_price() -> void:
	var C := Data.CARAVAN; ok(is_equal_approx(Caravan.lifted(4.0, 10.0, 1.0, 1), 4.0 * exp(C.lift)) and Caravan.lifted(9.0, 10.0, 1.0, 1) == 10.0 * C.high, "from 40 %% to %.1f, and no higher than the most" % Caravan.lifted(4.0, 10.0, 1.0, 1))
	ok(Caravan.lifted(13.0, 10.0, 1.0, 1) == 13.0 and Caravan.lifted(1.0, 10.0, 1.0, 0) == Caravan.lifted(1.0, 10.0, 1.0, 1), "nothing is made cheaper"); var was := INF
	for q in [[1.0, 1], [2.0, 2], [2.0, 4], [2.0, 8]]: var x := Caravan.lifted(1.0, 10.0, q[0], q[1]); ok(x < was and x > 1.0, "%s: %.2f" % [q, x]); was = x
	var worth := func(k): return Data.ITEMS[k].value
	var low := func(k): return Data.ITEMS[k].value * (0.4 if k == "canned" else 1.0)
	ok(Caravan.pick({raw_spice = 60, canned = 20}, "", worth, low, 1.0, 1) == "canned" and Caravan.pick({raw_spice = 60, canned = 20}, "canned", worth, low, 1.0, 1) == "raw_spice", "what gains most, but not what they had last")
	ok(Caravan.pick({canned = C.sample - 1, nonsense = 99}, "", worth, low, 1.0, 1) == "" and Caravan.pick({plate = 50}, "", worth, func(k): return Data.ITEMS[k].value * C.high, 1.0, 1) == "", "nothing that is too little, unknown or as dear as can be")
## Whoever stands among them gives twenty of one thing. The price rises, falls again by itself and by selling, and they are gone to another place.
func test_caravan() -> void:
	var C := Data.CARAVAN; var s := sim(); s.raid_t = 1e9; var said := []; s.emit = func(m, d, _to = 0): if m == "toast": said.append(d[0])
	s.join(1, "A"); var c: Caravan = s.parts.caravan; var p: Sim.P = s.players[1]; s.level = C.level - 1; c.second(); ok(not c.at.is_finite() and c.state().is_empty() and c.keep().is_empty(), "nobody before their rank")
	s.level = C.level; c.second(); ok(c.at.is_finite() and s.fac.kept(c.at) and said.size() == 1, "they come, and it is said once: %s" % [said]); ok(s.fac._barred(c.at) == "The merchants are camped here", "nobody builds in their camp")
	var give := func(k: Variant) -> bool: var was := c.camps; s.request(1, "sample", [k]); return c.camps > was
	s.market_sell("canned", 1000); var low := s.price("canned"); p.pack = {canned = 45, plate = 19, raw_spice = 20}; p.pos = s.terrain.at(c.at + Vector2(C.reach + 5.0, 0)); ok(not give.call("canned"), "not from afar"); p.pos = s.terrain.at(c.at)
	for k in ["plate", "nonsense", 7, null, ["canned"], {}]: ok(not give.call(k), "nothing for %s" % [k])
	s.request(1, "sample", []); p.dead = 5.0; ok(not give.call("canned"), "nor of the dead"); p.dead = 0.0; p.on = 3; ok(not give.call("canned"), "nor from a seat"); p.on = 0; ok(p.pack == {canned = 45, plate = 19, raw_spice = 20} and is_equal_approx(s.price("canned"), low), "all of that cost nothing")
	var at := c.at; var told := []; s.add_part("ear", Ear.new(told)); ok(give.call("canned") and p.pack.canned == 45 - C.sample, "a sample out of the pack"); ok(is_equal_approx(s.price("canned"), Caravan.lifted(low, s.value("canned"), 1.0, 1)), "%.2f, then %.2f" % [low, s.price("canned")]); ok(["sample", "A", ["canned"]] in told, "it is told: %s" % [told])
	ok(c.at.distance_to(at) >= C.apart and not s.fac.kept(at) and s.fac.kept(c.at) and c.state() == {at = c.at, last = "canned"}, "they have moved %.0f m" % c.at.distance_to(at)); p.pos = s.terrain.at(c.at); ok(not give.call("canned"), "not the same twice"); ok(give.call("raw_spice") and not p.pack.has("raw_spice"), "but another thing, the last of it")
	var top := s.price("raw_spice"); ok(is_equal_approx(top, s.value("raw_spice") * C.high) and s.glut.raw_spice < 0.0 and is_equal_approx(s.slow_state().price.raw_spice, snappedf(top, 0.001)), "above what it is worth, and everybody hears of it")
	c.last = ""; p.pack = {raw_spice = 50}; p.pos = s.terrain.at(c.at); ok(not give.call("raw_spice") and p.pack.raw_spice == 50, "it cannot sell for more, so they take none")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(is_equal_approx(t.price("raw_spice"), top), "a high price is kept"); s._second(); ok(s.price("raw_spice") < top and s.price("raw_spice") > s.value("raw_spice") * 1.2, "and fades slowly")
	var gain := s.market_sell("raw_spice", 100); ok(gain > 100.0 * s.value("raw_spice") and s.price("raw_spice") < top, "selling brings more, and brings it down")
	s.glut = {raw_spice = -0.6, canned = -0.4}; s._second(); ok(s.glut.has("raw_spice") and not s.glut.has("canned"), "until all is as it was")
## On solid, level ground, neither at the door nor at the end of the world, and in the same place when the world is opened again.
func test_caravan_camp() -> void:
	var C := Data.CARAVAN; var worst := 0
	for sd in [1, 3, 5, 42]:
		var s := Sim.new(sd); s.old_hub(); s.raid_t = 1e9; s.join(1, "A"); s.level = 5; var c: Caravan = s.parts.caravan; c.second(); var had := Vector2.INF
		for i in 12:
			var ter := s.terrain; ok(c.at.is_finite(), "world %d, camp %d" % [sd, i]); if not c.at.is_finite(): break
			var d := c.at.distance_to(s.home()); ok(d >= C.near and d <= C.far and (not had.is_finite() or had.distance_to(c.at) >= C.apart), "%.0f m out" % d); ok(range(8).all(func(k): var q: Vector2 = c.at + Vector2.from_angle(k * TAU / 8.0) * 5.0; return ter.is_rock(q.x, q.y) and not ter.wet(q.x, q.y) and absf(ter.height(q.x, q.y) - ter.height(c.at.x, c.at.y)) <= C.flat), "level and dry")
			had = c.at; var t0 := Time.get_ticks_usec(); c._go(); worst = maxi(worst, Time.get_ticks_usec() - t0); for k in 40: if not c.at.is_finite(): c.second()
		var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.caravan.at == c.at and t.fac.kept(c.at) and t.parts.caravan.camps == c.camps, "kept in the save"); ok(t.parts.caravan.state() == c.state(), "and told alike")
		for bad in [{}, {at = 3, last = 4, camps = "x"}, {at = Vector2(NAN, 0), last = "nonsense", camps = 2}, {at = Vector2(1e9, 0), camps = 1}, {at = Vector2(300, 0), camps = -1}]: var n_: int = s.fac.keep_out.size(); c.take(bad); ok(not c.at.is_finite() and c.last == "" and s.fac.keep_out.size() <= n_, "%s is no camp" % [bad])
		c.second(); s.parts.flood.phase = 1; c.second(); ok(not c.at.is_finite(), "gone when the world ends")
	print("  caravan: the longest look took %.1f ms" % (worst / 1000.0))
class Ear extends Part:
	var l: Array
	func _init(to: Array) -> void: l = to
	func heard(what: String, who: String, data: Array) -> void: l.append([what, who, data])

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
			var d: Dictionary = Data.RECIPES[r]; var l: int = Data.TECHS[d.tech].level if d.has("tech") else 0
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

func test_belts() -> void:
	for q in [["belt1", 120], ["belt2", 300], ["belt3", 600]]:
		var s := sim(); s.level = 0
		var c := s.fac.add("crate", Vector2i(10, 10), 0); c.inv = {plate = 2000}; c.acc = 2000
		for i in 12: s.fac.add(q[0], Vector2i(12 + i, 10), 0)
		var d := s.fac.add("crate", Vector2i(24, 10), 0); for i in 100: s.fac.tick(0.1)
		var b0: int = d.inv.get("plate", 0); for i in 300: s.fac.tick(0.1)
		var rate: int = (d.inv.plate - b0) * 2; ok(absf(rate - q[1]) <= q[1] * 0.08, "%s moves %d/min (want %d)" % [q[0], rate, q[1]])

func test_logic() -> void:
	var s := sim(); var c := s.fac.add("crate", Vector2i(10, 10), 0); c.inv = {plate = 60, gear = 60}; c.acc = 120
	s.fac.add("belt3", Vector2i(12, 10), 0); var so := s.fac.add("sorter", Vector2i(13, 10), 0); so.filter = "gear"
	s.fac.add("belt3", Vector2i(14, 10), 0); var g := s.fac.add("crate", Vector2i(15, 10), 0)
	s.fac.add("belt3", Vector2i(13, 11), 1); var p := s.fac.add("crate", Vector2i(13, 12), 0)
	for i in 400: s.fac.tick(0.1)
	ok(g.inv.get("gear", 0) == 60 and not g.inv.has("plate"), "sorter straight %s" % g.inv); ok(p.inv.get("plate", 0) == 60, "sorter side %s" % p.inv)
	var t := sim(); var a := t.fac.add("crate", Vector2i(10, 10), 0); a.inv = {plate = 50}; a.acc = 50
	t.fac.add("tunnel", Vector2i(12, 10), 0); t.fac.add("tunnel", Vector2i(17, 10), 0); var e := t.fac.add("crate", Vector2i(18, 10), 0)
	t.fac.add("belt1", Vector2i(14, 10), 1); for i in 400: t.fac.tick(0.1)
	ok(e.inv.get("plate", 0) == 50, "tunnel carries %s" % e.inv)
	var u := sim(); a = u.fac.add("crate", Vector2i(10, 10), 0); a.inv = {plate = 90}; a.acc = 90; u.fac.add("belt3", Vector2i(12, 10), 0); u.fac.add("splitter", Vector2i(13, 10), 0)
	var o := [u.fac.add("crate", Vector2i(14, 9), 0), u.fac.add("crate", Vector2i(12, 11), 0), u.fac.add("crate", Vector2i(12, 8), 0)]
	for i in 400: u.fac.tick(0.1)
	for x in o: ok(absi(x.inv.get("plate", 0) - 30) <= 1, "splitter even %s" % x.inv)

func test_chain() -> void:
	# port(raw) -> refinery -> seller, powered: 30 refined a minute
	var s := sim(); var pt := s.fac.add("port", Vector2i(10, 11), 0); pt.filter = "raw_spice"
	s.fac.add("belt2", Vector2i(11, 11), 0); var r := s.fac.add("refinery", Vector2i(12, 10), 0); s.fac.add("belt2", Vector2i(15, 11), 0); s.fac.add("seller", Vector2i(16, 10), 0)
	run(s, 10); var m0: int = s.fac.made.get("refined", 0); run(s, 60); var m: int = s.fac.made.refined - m0
	ok(absi(m - 30) <= 2, "refinery makes %d/min" % m); ok(s.credits > 100, "lift earns %.0f" % s.credits)
	# half power halves the speed
	s.fac.add("harpoon", Vector2i(30, 10), 0); s.fac.add("harpoon", Vector2i(33, 10), 0); s.fac.add("harpoon", Vector2i(36, 10), 0); run(s, 1)
	ok(s.fac.sat < 0.65, "power drops to %.2f" % s.fac.sat)

func test_harvester() -> void:
	var s := sim(); s.credits = 1e6; var p := s.join(1, "A"); s.request(1, "harvester", []); ok(s.count_ents("harvester") == 1, "bought")
	var c := Data.erg_center(0); s.fac.add("pad", Vector2i(-6, 34), 0)
	var h: Sim.Ent = null
	for e in s.ents.values(): h = e
	s.request(1, "auto", [h.id]); ok(h.auto, "autopilot"); s.threat = -1e6; run(s, 240)
	ok(s.spice.extracted > 250.0, "extracted %.0f" % s.spice.extracted); ok(s.stats.get("unloaded", 0.0) > 200.0, "unloaded %.0f state %s" % [s.stats.get("unloaded", 0.0), h.state])

## On autopilot they run for the rock when a worm hunts them, work on afterwards, and a fleet calls no more worms than one of them.
func test_autopilot() -> void:
	var lost := 0; var fled := 0; var dug := 0.0; var worms := []
	for n in [1, 5]:
		var s := sim(); s.credits = 1e6; s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.techs.autopilot = true; s.fac.add("pad", Vector2i(-6, 34), 0); var hs := []; var came := {}; var ran := {}
		for i in n: var h := s.spawn("harvester", Data.erg_center(0) + Vector2.from_angle(i * 1.3) * 30.0); h.hp = 1000; h.maxhp = 1000; h.auto = true; h.state = "seek"; hs.append(h)
		for i in 24000:
			s.tick(0.1); if i % 5: continue
			for e: Sim.Ent in s.ents.values(): if e.kind == "worm": came[e.id] = true
			for h: Sim.Ent in hs: if h.state == "away": ran[h.id] = true
		for h: Sim.Ent in hs: if not s.ents.has(h.id): lost += 1
		worms.append(came.size()); fled += ran.size(); dug += s.spice.extracted
	ok(lost == 0, "%d of 6 lost in 40 minutes, %d ran" % [lost, fled]); ok(fled > 0, "they do run"); ok(worms[1] <= worms[0] + 3, "serpents: %d for one, %d for five" % worms); ok(dug > 6000.0, "and they still dig: %.0f" % dug)
	var t := sim(); t.join(1, "A"); t.credits = 1e6; var d := t.spawn("harvester", Data.erg_center(0)); d.auto = true; d.state = "away"; var q: Sim.P = t.players[1]; q.pos = t.terrain.at(d.pos + Vector2(4, 0)); t.request(1, "enter", [d.id]); ok(q.vehicle == d.id, "you can climb into one that runs")

## An autopilot that cannot go on finds another way or says why: the hud reads it from the states "idle" and "wait".
func test_autopilot_stops() -> void:
	var said := []; var told := func(m: String, d: Variant, to := 0) -> void: if m == "toast": said.append([d[0], to])
	var new := func(pads: Array, cottage: bool) -> Array:
		var s := Sim.new(7); s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.threat = -1e6; s.techs.autopilot = true; s.techs.harvester = true; s.emit = told
		if cottage: s.fac.add("shack", Vector2i(-1, -1), 0); s._count_buildings()
		for q in pads: s.fac.add("pad", q, 0)
		var h := s.spawn("harvester", Data.erg_center(0)); h.maxhp = 1e6; h.hp = 1e6; return [s, h]
	var full := func(s: Sim, b: Factory.B) -> void: s.fac.nat.put_out(b.id, 1, b.def.cap - s.fac.nat.out_of(b.id, 1))
	# not researched: only who pressed is told
	var w: Array = new.call([], true); var s: Sim = w[0]; var h: Sim.Ent = w[1]; s.techs.erase("autopilot"); s.join(2, "B"); said.clear(); s.request(1, "auto", [h.id]); ok(not h.auto and said.size() == 1 and said[0][1] == 1 and said[0][0].contains("esearch"), "it says what to research: %s" % [said])
	# only a cottage: a load comes home, and with full stores it waits and loses nothing
	s.techs.autopilot = true; s.request(1, "auto", [h.id]); run(s, 200); ok(s.storage.get("raw_spice", 0) >= 299 and h.hopper < 200.0 and h.state != "wait", "the load is in the stores: %d, %s" % [s.storage.get("raw_spice", 0), h.state])
	run(s, 240); var all: float = s.storage.raw_spice + h.hopper + h.dist; ok(h.state == "wait" and s.storage.raw_spice == 400 and absf(all - s.spice.extracted) < 1.0, "full stores: %s, %d and %.1f of %.1f dug" % [h.state, s.storage.raw_spice, h.hopper, s.spice.extracted])
	s.storage.raw_spice = 0; run(s, 20); ok(h.hopper < 200.0 and h.state in ["seek", "go", "dig"], "goes on once there is room: %s" % h.state)
	# neither: it waits in the field until somebody builds one
	w = new.call([], false); s = w[0]; h = w[1]; h.hopper = 300.0; s.request(1, "auto", [h.id]); run(s, 20); ok(h.state == "wait", "nowhere to go: %s" % h.state); s.fac.add("pad", Vector2i(-6, 34), 0); run(s, 60); ok(s.stats.get("unloaded", 0.0) > 299.0, "a new pad is found")
	# the pad is full: the next one, then the cottage, then it waits, and never goes to and fro
	w = new.call([Vector2i(-6, 34), Vector2i(-20, 30)], true); s = w[0]; h = w[1]; var a: Factory.B = s.fac.of("pad")[0]; var b: Factory.B = s.fac.of("pad")[1]; full.call(s, a); h.hopper = 300.0; h.pos = a.center(); s.request(1, "auto", [h.id])
	run(s, 60); ok(s.fac.nat.out_of(b.id, 1) >= 299, "the other pad: %d" % s.fac.nat.out_of(b.id, 1)); full.call(s, b); h.hopper = 300.0; h.state = "seek"; run(s, 60); ok(s.storage.get("raw_spice", 0) >= 299, "the cottage: %d" % s.storage.get("raw_spice", 0))
	h.hopper = 300.0; h.state = "seek"; h.dig = false; run(s, 90); var at := h.pos; run(s, 60); ok(h.state == "wait" and h.pos == at and h.hopper >= 199.0, "waits where it is: %s, moved %.1f" % [h.state, h.pos.distance_to(at)])
	s.fac.nat.put_out(a.id, 1, -int(a.def.cap)); run(s, 60); ok(h.state != "wait" and s.fac.nat.out_of(a.id, 1) > 100, "until a pad is free: %s" % h.state)
	# a pad that empties slowly is left alone
	w = new.call([Vector2i(-6, 34)], true); s = w[0]; h = w[1]; a = s.fac.of("pad")[0]; full.call(s, a); h.hopper = 100.0; h.pos = a.center(); h.state = "unload"; h.auto = true; h.pad = a.id; h.cd = 8.0
	for i in 30: s.fac.nat.put_out(a.id, 1, -1); run(s, 1)
	ok(h.state == "unload" and h.pos == a.center(), "stays while the pad still takes: %s" % h.state)
	# nothing left on the fields
	w = new.call([Vector2i(-6, 34)], true); s = w[0]; h = w[1]; s.claims[0] = false; s.spice.set_claims(s.claims); h.hopper = 50.0; s.request(1, "auto", [h.id]); run(s, 60); ok(h.state == "idle" and h.hopper == 0.0, "brings the rest home and stands idle: %s, %.1f" % [h.state, h.hopper])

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
	s.request(1, "build", ["rack", Vector2i(4, 1), 0]); s.request(1, "build", ["bed", Vector2i(6, 1), 0]); ok(s.hub_cap() == 700.0 and s.beds.get("A", 0) > 0, "a rack adds 300"); ok(f.indoors(Factory.tile(s._arrival(1))), "you wake indoors")
	s.request(1, "remove", [f.piece(Vector2i(4, 1), 0).id]); ok(f.piece(Vector2i(4, 1), 0) != null, "a foundation in use stays")
	# doors and walls
	var y := lo; ok(f.wall(Vector3(9.1, y, 4), Vector3(7.7, y, 4)) != null, "a wall stops you"); var dr: Factory.B = f.shell.values().filter(func(b): return b.type == "door")[0]; var dc := dr.center(); ok(f.wall(Vector3(dc.x, y, dc.y - 0.3), Vector3(dc.x, y, dc.y + 0.3)) == null and f.wall(Vector3(dc.x + 0.9, y, dc.y - 0.3), Vector3(dc.x + 0.9, y, dc.y + 0.3)) != null, "a doorway lets you through its middle"); ok(is_equal_approx(f.deck(Vector3(9, y, 3)), y) and f.deck(Vector3(9, y + 4.3, 3)) > y + 4.0, "you stand on foundation and roof")
	# saving
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var t := Sim.from_save(d); ok(t.fac.shell.size() == f.shell.size() and t.fac.indoors(Vector2i(5, 2)) and t.beds == s.beds and t.hub_cap() == 700.0, "a base survives saving"); ok(t.fac.shell.keys().all(func(k): return is_equal_approx(t.fac.shell[k].level, f.shell[k].level)), "on the same level")
	# breaking and mending
	var bed: Factory.B = f.all[s.beds.A]; s.hurt_building(bed, 1e6); ok(f.all.has(bed.id), "nobody breaks a bunk"); var wall := f.piece(Vector2i(4, 1), 2); s.hurt_building(wall, 100.0); ok(wall.hp < wall.maxhp, "walls take damage")
	for b: Factory.B in f.shell.values(): if b.def.layer == 2: s.hurt_building(b, 1e6)
	ok(f.shell.values().all(func(b): return b.def.layer == 0), "without walls the roofs come down"); ok(not f.indoors(Vector2i(5, 2)), "and it is outdoors"); ok(s.ruins.size() == 39, "%d ruins" % s.ruins.size()); p.pos = s.terrain.at(Vector2(13, 5)); had = s.storage.plate; s.request(1, "mend", []); ok(s.ruins.is_empty() and f.shell.size() == 57 and f.indoors(Vector2i(5, 2)), "mended whole: %d pieces, %d ruins" % [f.shell.size(), s.ruins.size()]); ok(had - s.storage.plate in range(20, 70), "for %d plates" % (had - s.storage.plate))
## Raiders come through a wall, and a wall holds them up long enough to matter.
func test_raid_walls() -> void:
	var s := Sim.new(5); s.join(1, "A"); s.players[1].pos = s.terrain.at(Vector2(-60, -60)); s.storage = {plate = 900}; s.fac.add("shack", Vector2i(-1, -1), 0)
	for q in Factory.kit(Vector2i(4, 1), 1): s.fac.add(q[0], q[1], q[2])
	s.fac.add("miner", Vector2i(5, 2), 0); s._count_buildings(); var e := s.spawn("enemy", Vector2(30, 5), "raider"); var t := 0.0; var broke := -1.0
	while t < 240.0 and broke < 0.0: s.tick(0.05); t += 0.05; if s.ruins: broke = t
	ok(broke > 8.0 and broke < 200.0, "a lone raider breaks something after %.0f s, stands at %s" % [broke, e.pos])
func test_worm() -> void:
	var s := sim(); s.join(1, "A"); var h := s.spawn("harvester", Data.erg_center(0)); h.maxhp = 600; h.hp = 600; h.dig = true; h.driver = 1; s.players[1].vehicle = h.id; s.techs.erase("carryall")   # one on autopilot would run, see test_autopilot
	s.threat = 100.0; s.worm_cd = 0.0; run(s, 2); ok(s.count_ents("worm") == 1, "serpent came"); run(s, 45); ok(h.hp < 600, "serpent bites %.0f" % h.hp)
	var t := sim(); t.join(1, "A"); t.fac.add("dock", Vector2i(10, 10), 0); h = t.spawn("harvester", Data.erg_center(0)); h.maxhp = 600; h.hp = 600; h.dig = true; h.auto = true; h.state = "dig"; h.target = h.pos
	t.spawn_worm(h.pos); run(t, 40); ok(h.hp == 600, "carryall saves it")
	var r := sim(); var p := r.join(1, "A"); var w := r.spawn_worm(Data.erg_center(0)); w.state = "circle"; w.t = 0.0; w.pos = Data.erg_center(0); p.pos = r.terrain.at(w.pos); r.request(1, "mount", []); ok(p.worm == w.id, "ride"); var a := w.pos; run(r, 5); ok(w.pos.distance_to(a) > 25, "serpent carries rider")

func test_thirst() -> void:
	var s := sim(); s.gear = {}; var p := s.join(1, "A"); var said := []; s.emit = func(m, d, _p = 0): if m == "toast": said.append(d[0])
	var out := Data.erg_center(0); s.clock = 0.5; s.storm_t = 1e9; s.raid_t = 1e9; p.pos = s.terrain.at(out); p.shade = false; ok(not s.shaded(p.pos), "noon has no shade in the open")
	run(s, 10); ok(absf(p.water - 98.0) < 0.3, "standing in the sun: %.1f" % p.water); p.run = true; p.moving = true; run(s, 10); ok(absf(p.water - 95.0) < 0.4, "running costs more: %.1f" % p.water); p.run = false; p.moving = false
	s.clock = 0.0; run(s, 2); var was := p.water; run(s, 10); ok(p.water == was, "nights are free"); s.clock = 0.5; run(s, 2); p.vehicle = 99; was = p.water; run(s, 5); ok(p.water == was, "so are vehicles"); p.vehicle = 0
	p.water = 24.0; run(s, 1); ok(said.any(func(t): return t.contains("Too thirsty")), "says why you cannot run")
	p.water = 0.0; run(s, 90); ok(p.dead == 0.0 and absf(p.hp - Data.WATER.weak_hp) < 0.01, "thirst weakens but never kills: %.1f" % p.hp); p.hp = 20.0; run(s, 5); ok(p.hp == 20.0, "no healing without water")
	var t := s.fac.add("windtrap", Vector2i(floori(out.x * 0.5) + 2, floori(out.y * 0.5)), 0); ok(t != null, "dew lily stands"); s.fac.add("generator", Vector2i(20, -20), 0).inv = {fuel = 20}; run(s, 12); ok(p.water > 90.0, "a wind trap fills the suit: %.0f" % p.water)
	p.pos = Vector3(4, 5, 0); p.water = 10.0; run(s, 8); ok(p.water == 100.0, "so does the hub"); p.water = 0.0; s.kill_player(p); run(s, 9); ok(p.water == 100.0, "and the clinic")
	s.clock = 0.27; var low := 0; for i in 200: var a := i * 2.4; if s.shaded(s.terrain.at(Vector2.from_angle(a) * (150.0 + i * 3.0))): low += 1
	ok(low > 10 and low < 190, "early sun leaves shade in some places: %d of 200" % low)
	for i in 8: var q := sim(); var j := q.join(i + 1, "B"); ok(q.fac.at(Vector2i(floori(j.pos.x * 0.5), floori(j.pos.z * 0.5))) == null and j.pos.z > 13.0, "arrives in the open, manna side")

## Ride at every rock on the map: the worm must keep going, whatever the rider looks at.
func _stones(f: Factory) -> Array:
	var c := [0, 0, 0]
	for i in 196: for q in f.stonework(Vector2i(i % 14, i / 14)): c[["crest", "talus", "bastion"].find(q[0])] += 1
	return c
func test_stonework() -> void:
	var f := Sim.new(5).fac; for q in Factory.kit(Vector2i(4, 4), 1): f.add(q[0], q[1], q[2])
	ok(_stones(f) == [12, 11, 4], "a lone room: 12 parapets, 11 feet, 4 corners, got %s" % [_stones(f)])
	f.remove(f.piece(Vector2i(4, 4), 2)); ok(_stones(f)[0] == 11 and _stones(f)[2] == 3, "a lost wall takes its stonework along, got %s" % [_stones(f)])
	f.add("panel", Vector2i(4, 4), 0); for q in Factory.kit(Vector2i(7, 4), 1): if f.can_place(q[0], q[1], q[2]) == "": f.add(q[0], q[1], q[2])
	ok(_stones(f)[0] == 18 and _stones(f)[2] == 6, "two rooms share one outline, got %s" % [_stones(f)])
	for q in f.stonework(Vector2i(4, 5)): ok((q[1] as Transform3D).basis.z.x < -0.9, "%s faces out" % q[0])
func test_refund() -> void:
	var s := Sim.new(5); var p := s.join(1, "A"); s.fac.add("shack", Vector2i(-2, -2), 0); s._count_buildings(); s.storage = {plate = 400}
	s.request(1, "build", ["mast", Vector2i(-6, 2), 0]); var m: Factory.B = s.fac.at(Vector2i(-6, 2)); s.storage.plate = 400; s.request(1, "remove", [m.id])
	ok(s.storage.plate == 415, "taking down with full stores loses nothing, got %d" % s.storage.plate)
	ok(s.deposit("plate", 5) == 0, "stores above their limit take nothing new")
	p.pack = {raw_spice = 30}; s.storage.raw_spice = 400; s.leave(1); ok(s.storage.raw_spice == 430, "leaving with full stores loses no pack")
	s.join(1, "A"); s.storage = {plate = 100}; var b := s.fac.add("mast", Vector2i(-6, 2), 0); b.hp = b.maxhp * 0.2; var back := Factory.worth(b); s.request(1, "remove", [b.id])
	ok(back.plate < 15 and back.plate > 0 and s.storage.plate == 100 + back.plate, "tearing down a broken one is no free repair, got %d" % back.plate)
func test_worm_ride() -> void:
	var s := sim(); var ter := s.terrain; var worst := 0.0; var inside := 0; var spin := 0.0; var rides := 0
	for k in 48:
		var pos := Vector2.from_angle(k * 0.7) * (200.0 + k * 14.0); if ter.is_rock(pos.x, pos.y): continue
		var yaw := k * 1.3; var want := yaw; var still := 0.0; rides += 1; var last := pos
		for i in 60 * 30:
			if i % 300 == 0: want = yaw + sin(k * 7.0 + i) * 2.5
			var to := Sim.steer_worm(ter, pos, yaw, want, 1.0 / 60.0); spin = maxf(spin, absf(angle_difference(yaw, to.z)) * 60.0); pos = Vector2(to.x, to.y); yaw = to.z
			if pos.length() < Data.PLATEAU_R + 6.0: break
			if ter.is_rock(pos.x, pos.y): inside += 1
			if i % 60 == 59: still = still + 1.0 if pos.distance_to(last) < 4.0 else 0.0; worst = maxf(worst, still); last = pos
	ok(rides > 25, "%d rides" % rides); ok(worst < 2.0, "never stuck, worst %.0f s" % worst); ok(inside < 60, "%d frames inside rock" % inside); ok(spin < 3.0, "turns at %.1f rad/s at most" % spin)
	var p := s.join(1, "A"); var w := s.spawn_worm(Data.erg_center(0)); w.state = "circle"; w.pos = Data.erg_center(0); p.pos = ter.at(w.pos); s.request(1, "mount", []); var said := []; s.emit = func(m, d, _q = 0): if m == "toast": said.append(d[0])
	s.trust = true; s.storm_t = 1e9; w.t = Data.WORM_TIRE - 16.0; run(s, 3); ok(said.filter(func(t): return t.contains("tires")).size() == 1 and p.worm == w.id, "warns once before it dives"); run(s, 14); ok(p.worm == 0, "then dives")

## A wound thumper on open sand must bring a worm, wherever the rocks are.
func test_thumper() -> void:
	var came := 0; var tried := 0
	for i in 12:
		var s := sim(); s.raid_t = 1e9; var at := Data.erg_center(i % 5) + Vector2.from_angle(i * 1.9) * 60.0; var b := s.fac.add("thumper", Vector2i(floori(at.x * 0.5), floori(at.y * 0.5)), 0); b.timer = 180.0; tried += 1
		for k in 1800: s.tick(); if s.ents.values().any(func(e): return e.kind == "worm" and e.state in ["emerge", "circle"]): came += 1; break
	ok(came == tried, "%d of %d thumpers brought a serpent in 3 minutes" % [came, tried])

func test_combat() -> void:
	var s := sim(); var p := s.join(1, "A"); p.pos = Vector3(30, 5, 0); s.gear = {}
	var e := s.spawn("enemy", Vector2(30, -2), "duelist"); e.maxhp = 85; e.hp = 85; e.cd = 99
	s.request(1, "attack", [false, 0.0]); ok(e.hp == 85, "shield stops fast blade"); p.cd = 0; s.request(1, "attack", [true, 0.0]); ok(e.hp < 85, "slow blade cuts through")
	p.block = true; p.block_t = 0.1; p.yaw = 0.0; s.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 100, "parry"); p.block_t = 1.0; s.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 95, "block %.0f" % p.hp)
	p.block = false; s.hurt_player(p, 200, Vector2(30, -2)); ok(p.dead > 0, "dies"); run(s, 9); ok(p.dead == 0 and p.hp == 100, "comes back")
	var r := sim(); r.join(1, "A"); r.level = 4
	for i in 8: r.fac.add("turret", Vector2i(40 + i % 2 * 2, -8 + i * 2), 0); r.fac.add("generator", Vector2i(20, -20 + i * 2), 0).inv = {fuel = 20}
	r.start_raid(0); r.raid.ang = 0.0; run(r, 50); ok(r.count_ents("enemy") > 3, "raid spawned %d" % r.count_ents("enemy")); run(r, 110); ok(r.raids_won == 1, "turrets win: %d left" % r.count_ents("enemy"))

## Online, each player's machine judges its own fights and steers its own mounts. The sim must take its word.
func test_trust() -> void:
	var s := sim(); s.trust = true; var got := []; s.emit = func(m, d, p = 0): if m in ["strike", "drive", "ride", "bupd"]: got.append([m, d, p])
	var p := s.join(1, "A"); p.pos = Vector3(30, 5, 0); var e := s.spawn("enemy", Vector2(30, -2), "raider"); e.maxhp = 60; e.hp = 60; e.cd = 99
	s.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 100 and got.size() == 1 and got[0][0] == "strike", "a blow is only announced"); s.request(1, "took", [20.0, Vector2(30, -2), true, ""]); ok(p.hp == 80, "the player reports it: %.0f" % p.hp)
	s.request(1, "took", [20.0, Vector2(30, -2), true, "parry"]); ok(p.hp == 80 and e.state == "stagger", "a parry staggers"); s.request(1, "attack", [false, 0.0, []]); ok(e.hp == 60, "a miss is a miss"); s.request(1, "attack", [false, PI, [e.id]]); ok(e.hp < 60, "a hit is a hit")
	got.clear(); s.request(1, "enter", [999]); ok(got[0] == ["drive", [0, Vector2.ZERO, 0.0, 999], 1], "a refused seat is answered"); var h := s.spawn("harvester", Vector2(60, 0)); s.request(1, "enter", [h.id]); ok(p.vehicle == h.id, "enters from 30 m, as seen on a slow line"); s.request(1, "exit", [Vector2(66, 0), 0.0, 1.0]); ok(h.pos.x == 66.0 and p.vehicle == 0, "leaves it where the driver did")
	var w := s.spawn_worm(Data.erg_center(0)); w.state = "circle"; w.t = 0.0; p.pos = s.terrain.at(w.pos); s.request(1, "mount", [w.id]); var at := w.pos; run(s, 1); ok(p.worm == w.id and w.pos == at, "a ridden serpent waits for its rider"); got.clear(); s.request(1, "dismount", []); ok(got[0] == ["ride", [0, w.id], 1], "lets go")
	var b := s.fac.add("belt1", Vector2i(20, 20), 0); got.clear(); s.request(1, "rotate", [b.id]); ok(got[0][1][5] == 1 and got[0][1][6] == p.seq, "changes name who asked")

## Every byte of a row is 2 kbit/s for each guest of a full crew, and 8 guests on 256 kbit/s each have to fit with a late world around them.
func test_wire_slim() -> void:
	var s := sim(); for i in 8: var p := s.join(1000000000 + i, "P%d" % i); p.pos = Vector3(-1200.123 + i, 38.5, 933.77); p.yaw = -3.0; p.look = 3.1; p.pitch = 1.5 - i * 0.4; p.stamp = 36000.3 + i
	var b := Wire.pack_people(s.player_snapshot()); ok(b.size() <= 8 * 24 + 1, "eight who walk are %d bytes" % b.size()); var r := Wire.unpack_people(b)
	for i in 8: ok(r[i][0] == 1000000000 + i and r[i][1].distance_to(Vector3(-1200.123 + i, 38.5, 933.77)) < 0.001 and absf(r[i][9] - 36000.3 - i) < 0.0002 and absf(r[i][2] + 3.0) < 0.001 and absf(r[i][12] - 3.1) < 0.001 and absf(r[i][3] - 1.5 + i * 0.4) < 0.01, "each as they were: %s" % [r[i]])
	ok(Wire.KINDS.size() <= 16 and Wire.STATES.size() <= 64 and Wire.SUBS.size() <= 256, "one more than fits would spoil the rest of its row: %d kinds, %d states, %d of them" % [Wire.KINDS.size(), Wire.STATES.size(), Wire.SUBS.size()])
	for i in 40: var e := s.spawn("enemy", Vector2(420.5 + i, -300.25), "raider"); e.state = "walk"; e.house = i % 4
	var l := Wire.pack_ents(1.0, s.ent_snapshot()); ok(l.size() == 1 and l[0].size() <= 40 * 18 + 11, "forty raiders are %d bytes in %d" % [l[0].size(), l.size()])
	for i in 300: var h := s.spawn("harvester", Vector2(i, 7)); h.driver = 2000000000 + i; h.hopper = 12.5; h.lift = 0.5; h.house = 3
	l = Wire.pack_ents(1.0, s.ent_snapshot()); var n := 0; for q in l: ok(q.size() < 1200, "packet of %d" % q.size()); n += Wire.unpack_ents(q)[1].size()
	ok(n == s.ents.size() and Wire.unpack_ents(l[-1])[1][-1][9] == 2000000299, "all of them, however many: %d" % n)
	var one := {a = 1, b = {x = 1, y = [1, {z = 2}], w = {q = 1}}, c = "c", d = {}}; var two := {a = "1", b = {x = 1, y = [1, {z = 3}], w = {}}, d = {n = 1.5}, e = null}; var d := Wire.diff(one, two); var got := one.duplicate(true); Wire.patch(got, bytes_to_var(var_to_bytes(d)))
	ok(got == two, "what has changed makes the new out of the old: %s" % [got]); ok(Wire.diff(two, two.duplicate(true)) == [], "nothing for nothing"); ok(not str(d).contains("\"x\""), "and only that: %s" % [d])
	ok(d[0].size() == 2 and d[0].has("a") and d[0].has("e") and d[1].size() == 1 and d[1].has("c"), "new and gone: %s" % [d]); Wire.patch(got, []); ok(got == two, "nothing changes nothing")
func test_wire() -> void:
	var s := sim(); s.join(1, "A"); for k in Data.ENEMIES: s.spawn("enemy", Vector2(3.25, -7.5), k).state = "wind"
	s.spawn("enemy", Vector2(4, 4), "champion").state = "thrown"; s.spawn("guard", Vector2.ONE).state = "fight"; s.spawn("thopter", Vector2.ONE).y = 40.0; s.spawn("dove", Vector2(-700.25, 3)).y = 61.5; s.spawn("eagle", Vector2(9, 3)).y = 259.0; var up := s.spawn("enemy", Vector2(9, 3), "raider"); up.state = "seized"; up.y = 257.7; s.spawn("worm", Vector2(1, 5), "young").state = "ride"; s.spawn("harvester", Vector2(2, 5), "lent").state = "idle"; var h := s.spawn("harvester", Vector2(-900.5, 12.0)); h.auto = true; h.state = "unload"; h.hopper = 1234.0; s.spawn_worm(Vector2(0, 200)).state = "emerge"; for i in 60: s.spawn("enemy", Vector2(i, i), "raider").state = "walk"
	var car := s.spawn("chariot", Vector2(12.5, -80.25)); car.state = "low"; car.y = 1234.5; car.hopper = 13.9; car.t = 200.0; car.house = 4; s.spawn("chariot", Vector2.ONE).state = "wait"; ok(Wire.KINDS.slice(0, 7) == ["harvester", "thopter", "worm", "enemy", "guard", "wreck", "airlifter"] and Wire.STATES.find("land") == 19, "what was there keeps its number")
	var rows := s.ent_snapshot(); var parts := Wire.pack_ents(12.5, rows); var back := []; for q in parts: ok(q.size() < 1200, "packet of %d bytes" % q.size()); var u := Wire.unpack_ents(q); ok(u[0] == 12.5 and u[3] == parts.size(), "header"); back.append_array(u[1])
	ok(back.size() == rows.size(), "all rows arrive"); for i in rows.size(): for k in rows[i].size(): var a = rows[i][k]; var b = back[i][k]; ok(absf(float(a) - float(b)) < 0.05 if (a is float or a is int) else a == b, "row %d field %d: %s became %s" % [i, k, a, b])
	var p: Sim.P = s.players[1]; p.pos = Vector3(1, 2, 3); p.stamp = 4.5; p.steer = Vector3(5, 6, 7); p.anim = 37; p.vehicle = 9; var v: Array = Wire.unpack_people(Wire.pack_people(s.player_snapshot()))[0]; ok(v[1] == p.pos and v[4] == 37 and v[5] == 9 and v[9] == 4.5 and v[10] == p.steer, "people")
	for q in [[-3, 7], [70000, 255], [0, 0]]: p.on = q[0]; p.seat = q[1]; v = Wire.unpack_people(Wire.pack_people(s.player_snapshot()))[0]; ok(v.size() == 15 and v[13] == q[0] and v[14] == q[1] and v[1] == p.pos, "held by %d on %d: %s" % [q[0], q[1], v.slice(13)])
	for i in 7: s.join(1000000000 + i, "P")
	var full := Wire.pack_people(s.player_snapshot()); ok(Wire.unpack_people(full).size() == 8 and full.size() < 1200, "eight people are %d bytes" % full.size())
	ok(Wire.unpack_ents(Wire.pack_ents(1.0, [])[0])[1].is_empty(), "an empty world is still a message")
	var rules := FileAccess.get_file_as_string("res://scripts/sim/sim.gd"); var find := RegEx.create_from_string("(?<!func )spawn\\(\"(\\w+)\"|\\b\\w+\\.state = \"(\\w*)\"")
	for m in find.search_all(rules): ok(Wire.KINDS.has(m.get_string(1)) if m.get_string(1) else Wire.STATES.has(m.get_string(2)), "Wire can send %s" % m.get_string())

## 8 m/s in a circle, sent 30 times a second over a line that delays each packet differently and loses some.
func test_track() -> void:
	seed(3); var b := NativeBeat.new(); var tr := NativeTrack.new(); tr.seat(b, Vector3.ZERO, 0.0); var mail := []; var worst := 0.0; var last := Vector3.ZERO; var at := func(t: float) -> Vector3: return Vector3(sin(t * 0.4), 0, cos(t * 0.4)) * 20.0
	for f in 60 * 12:
		var now := f / 60.0; if f % 2 == 0 and randf() > 0.03: mail.append([now + 0.06 + absf(randfn(0.0, 0.03)), now])
		for m in mail.duplicate(): if m[0] <= now: mail.erase(m); b.heard(m[1]); tr.push(m[1], at.call(m[1]), 0.0)
		b.step(1.0 / 60.0); tr.play(1.0 / 60.0); var v := tr.pos.distance_to(last) * 60.0; last = tr.pos; if now > 3.0: worst = maxf(worst, absf(v - 8.0))
	ok(worst < 2.4, "speed stays even, worst error %.2f m/s" % worst); ok(last.distance_to(at.call(12.0)) < 3.2, "%.1f m behind" % last.distance_to(at.call(12.0)))
	# onto a deck that is half a metre further on their machine: nobody sees them leap there
	var off := Vector3(0, 0, 0.6); b = NativeBeat.new(); for i in 30: b.heard(i / 30.0); b.step(1.0 / 30.0)
	tr.enter(b, off, Vector3.ZERO, 0.0); last = off; worst = 0.0
	for f in 30:
		if f % 2 == 0: b.heard(1.0 + f / 60.0); tr.push(1.0 + f / 60.0, Vector3(f * 0.05, 0, 0), 0.0)
		b.step(1.0 / 60.0); tr.play(1.0 / 60.0); worst = maxf(worst, tr.pos.distance_to(last)); last = tr.pos
	ok(worst < 0.15 and absf(last.z) < 0.02, "over within half a second, %.2f m in one picture at most" % worst)

# ---------------------------------------------------------------- chariots
func rail(s: Sim, from: Vector2i, to: Vector2i, by := 1) -> void:
	var d := (to - from).sign(); var way := [[from, 0]]; while way[-1][0] != to: way.append([way[-1][0] + d, 0])
	for i in range(0, way.size(), 80): s.request(by, "line", ["track", way.slice(i, i + 80)])
## Raiders step over track as over a belt and leave it be, whatever else stands in a row stops them. And the stops are in the list of their kind, also after a save.
func test_track_raiders() -> void:
	for kind: String in ["track", "crate"]:
		var s := sim(); s.raid_t = 1e9; var f := s.fac
		for x in range(20, 40): f.add(kind, Vector2i(x, 40), 0)
		var n: int = f.count[kind]; var e := s.spawn("enemy", Vector2(60, 72), "raider"); var goal := f.add("smelter", Vector2i(29, 48), 0); e.tid = goal.id; s.players.clear(); run(s, 9.0)
		if kind == "track": ok(e.pos.y > 84.0 and f.count.track == n and f.all.values().all(func(b): return b.kind != "track" or b.hp == b.maxhp), "over the track, which stays whole: %s" % e.pos)
		else: ok(e.pos.y < 82.0, "chests stop them: %s" % e.pos)
	var s := sim(); var b := s.fac.add("stop", Vector2i(20, 30), 1); s.fac.add("track", Vector2i(20, 40), 0); ok(s.fac.of("stop") == [b] and s.fac.of("track").is_empty(), "one stop, and track is no machine")
	var f := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))).fac; ok(f.of("stop").size() == 1 and f.of("stop")[0] == f.all[b.id] and f.rails.has_rail(20, 40), "also after a save"); f.remove(f.all[b.id]); ok(f.of("stop").is_empty(), "and gone from it")
## A crew of two, 40 tiles of track, a stop near each end and a chariot with one cart, whose noses stand at the first: [sim, said, chariots, id, stop, stop]
func line(who := ["A", "B"]) -> Array:
	var q := crew_(who); var s: Sim = q[0]; s.credits = 1e6; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(50, 86)); rail(s, Vector2i(10, 40), Vector2i(49, 40))
	for x in [12, 42]: s.request(1, "build", ["stop", Vector2i(x, 36), 1])
	run(s, 1.0); var a: Factory.B = s.fac.at(Vector2i(12, 36)); var b: Factory.B = s.fac.at(Vector2i(42, 36)); s.request(1, "chariot_buy", [a.id]); var c = s.parts.chariots
	return [s, q[1], c, c.list[0].id if c.list else 0, a, b]
func toasts_(said: Array) -> Array: return told_(said, "toast").map(func(t): return t[1][0])

func test_golden_track() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(40, 60)); var had: Dictionary = s.storage.duplicate(); var m := s.fac.machines.size(); var f := s.fac
	rail(s, Vector2i(10, 30), Vector2i(19, 30)); ok(f.count.get("track", 0) == 10 and had.steel - s.storage.steel == 5 and had.plate - s.storage.plate == 5, "10 tiles cost 5 and 5: %d %d" % [had.steel - s.storage.steel, had.plate - s.storage.plate]); ok(f.rails.shape(12, 30) == Vector2i(2, 0) and f.rails.shape(19, 30) == Vector2i(1, 2), "they join")
	ok(Data.tile_cost("track", Vector2i(10, 30), Data.BUILDINGS.track.cost) != Data.tile_cost("track", Vector2i(11, 30), Data.BUILDINGS.track.cost) and Data.tile_cost("crate", Vector2i(1, 1), {plate = 20}) == {plate = 20} and Data.tile_cost("track", Vector2i(-3, 0), {}) == {}, "by turns")
	# a lamp takes the place of a tile, and leaves it behind
	s.request(1, "build", ["beacon", Vector2i(15, 34), 0]); ok(toasts_(said).back() == "Needs a track", "a lamp needs a track"); s.request(1, "build", ["beacon", Vector2i(15, 30), 0]); var lamp := f.at(Vector2i(15, 30)); ok(lamp.type == "beacon" and f.count.track == 9 and f.rails.mask(15, 30) == 5 and f.rails.block(14, 30) != f.rails.block(16, 30), "a lamp parts it into blocks")
	s.request(1, "build", ["beacon", Vector2i(15, 30), 0]); ok(toasts_(said).back() == "Something is already here", "one is enough"); s.request(1, "build", ["belt1", Vector2i(12, 30), 0]); ok(f.at(Vector2i(12, 30)).type == "track", "no stream on a track")
	said.clear(); s.request(1, "remove", [lamp.id]); ok(f.at(Vector2i(15, 30)).type == "track" and f.rails.block(14, 30) == f.rails.block(16, 30) and told_(said, "bdel").size() == 1 and told_(said, "badd").size() == 1, "without it the track is still there"); s.request(1, "build", ["beacon", Vector2i(15, 30), 0]); f.at(Vector2i(15, 30)).hp = 1.0; s.hurt_building(f.at(Vector2i(15, 30)), 5.0); ok(f.at(Vector2i(15, 30)).type == "track", "nor when it is broken")
	for x in range(10, 20): s.request(1, "remove", [f.at(Vector2i(x, 30)).id])
	var lamps: Dictionary = Data.BUILDINGS.beacon.cost; ok(s.storage.steel == had.steel and s.storage.plate == had.plate - lamps.plate and s.storage.wire == had.wire - lamps.wire, "all of it back, but for the lamp that was broken: %d %d" % [had.steel - s.storage.steel, had.plate - s.storage.plate]); ok(not f.rails.has_rail(12, 30) and not f.count.track, "gone")
	p.pos = s.terrain.at(Vector2(70, 68)); for y in 4: rail(s, Vector2i(5, 26 + y * 2), Vector2i(54, 26 + y * 2))
	ok(f.count.track == 200 and f.machines.size() == m and f.belts == 0, "200 tiles are no machines: %d" % f.count.track)
	had = s.storage.duplicate(); rail(s, Vector2i(20, 30), Vector2i(20, 35)); ok(f.rails.mask(20, 32) == 15 and f.count.track == 204 and had.steel + had.plate - s.storage.steel - s.storage.plate == 4, "a line goes on over another one and crosses it, for the price of what is new: %d" % f.count.track)
	# where it cannot lie
	var t := s.terrain; ok(absf(t.level - t.nat.sea(Data.WATER_SHARE)) < 0.001 and t.level > -90.0, "the water stands at %.2f" % t.level); var wet := Vector2i.MAX; var steep := Vector2i.MAX; var step_ := Vector2i.MAX
	for i in 40000:
		var u := Vector2i(i % 200 * 4 - 400, i / 200 * 4 - 400); var c := (Vector2(u) + Vector2(0.5, 0.5)) * 2.0; if absf(c.x) > 900 or absf(c.y) > 900: continue
		var hs := [t.height(u.x * 2.0, u.y * 2.0), t.height(u.x * 2.0 + 2.0, u.y * 2.0), t.height(u.x * 2.0, u.y * 2.0 + 2.0), t.height(u.x * 2.0 + 2.0, u.y * 2.0 + 2.0)]; var far: float = hs.max() - hs.min(); var h := t.height(c.x, c.y)
		if h < t.level - 0.2: wet = u
		elif h > t.level + 1.0 and far > 0.9: steep = u
		elif h > t.level + 1.0 and far < 0.69 and absf(t.height(c.x + 2.0, c.y) - h) > 0.8: step_ = u
	ok(wet != Vector2i.MAX and steep != Vector2i.MAX, "places to try"); ok(f.can_place("track", wet) == "Not in water" and t.wet(wet.x * 2.0 + 1.0, wet.y * 2.0 + 1.0), "not in water"); ok(f.can_place("track", steep) == "Too steep", "not on a steep tile")
	ok(step_ != Vector2i.MAX, "a step"); if step_ != Vector2i.MAX: ok(f.can_place("track", step_) == "", "alone it could lie there"); f.add("track", step_ + Vector2i(1, 0), 0); ok(f.can_place("track", step_) == "Too steep", "not 0.8 m under its neighbour")
	var open := Vector2i(Vector2(Data.erg_center(0)) * 0.5); ok(not t.is_rock(open.x * 2.0, open.y * 2.0), "open ground"); ok(f.can_place("track", open) in ["", "Too steep"], "open ground does: %s" % f.can_place("track", open))
	var b := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))).fac; ok(b.count.track == f.count.track and b.rails.shape(12, 30) == Vector2i(2, 0), "kept in a save")

func test_stop() -> void:
	for turn in 4:   # it looks at every side in turn
		var s := sim(); s.raid_t = 1e9; var f := s.fac; var o := Vector2i(20, 40); var b := f.add("stop", o, turn); var lay := func(kind: String, at: Vector2i, n: int, rot: int) -> Factory.B:   # as it lies when it looks to +y
			var v := Vector2(at) + Vector2(n, n) * 0.5 - Vector2(2, 2); v = v.rotated((turn - 1) * PI / 2.0); return f.add(kind, o + Vector2i((v + Vector2(2, 2) - Vector2(n, n) * 0.5).round()), posmod(rot + turn - 1, 4))
		var from: Factory.B = lay.call("crate", Vector2i(5, 1), 2, 0); lay.call("belt3", Vector2i(4, 1), 1, 2); from.inv = {plate = 390}; var wrong: Factory.B = lay.call("crate", Vector2i(-3, 2), 2, 0); lay.call("belt3", Vector2i(-1, 3), 1, 0); wrong.inv = {gear = 50}
		run(s, 60); var n: int = b.inv.get("plate", 0); ok(absi(n - 300) <= 10 and not b.inv.has("gear"), "looking to %d: %d in a minute, nothing from the right" % [turn, n]); from.inv = {}
		var out: Factory.B = lay.call("crate", Vector2i(-3, 0), 2, 0); lay.call("belt3", Vector2i(-1, 1), 1, 2); s.fac.remove(wrong); run(s, 40); n = out.inv.get("plate", 0); ok(absi(n - 200) <= 10, "%d out in 40 s" % n)
		b.inv = {}; b.filter = "gear"; f.set_filter(b, "gear"); from.inv = {plate = 50}; run(s, 10); ok(not b.inv.has("plate"), "only what it wants"); f.set_filter(b, ""); run(s, 10); ok(b.inv.get("plate", 0) + out.inv.get("plate", 0) > n, "anything")
	var s := sim(); var b := s.fac.add("stop", Vector2i(20, 40), 1); var nat := s.fac.nat; var k: int = Data.IDX.plate; ok(nat.give(b.id, k, 500) == 400 and nat.give(b.id, k, 5) == 0 and nat.fetch(b.id, Data.IDX.gear, 5) == 0 and nat.fetch(b.id, k, 150) == 150 and nat.fetch(b.id, -1, 1000) == 250 and b.inv.is_empty(), "no more than it has room for or has"); ok(nat.give(b.id, -4, 5) == 0 and nat.give(b.id, 9999, 5) == 0 and nat.give(77777, k, 5) == 0 and nat.give(b.id, k, -5) == 0 and nat.fetch(b.id, k, -5) == 0, "nonsense moves nothing")
	s.fac.add("belt1", Vector2i(30, 30), 0); s.fac.add("track", Vector2i(31, 30), 0); s.fac.at(Vector2i(30, 30)).item = "plate"; run(s, 3); ok(s.fac.at(Vector2i(30, 30)).item == "plate" and s.fac.nat.belt_count() == 1, "a stream that ends at a track holds its goods")

func test_chariot_goods() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; var f := s.fac; ok(id > 0, "a chariot"); if not id: return
	s.request(1, "chariot_cart", [id, 1]); ok(c.of(id).carts == 2, "two carts"); var from := f.add("crate", Vector2i(17, 37), 0); from.inv = {plate = 2000}; f.add("belt3", Vector2i(16, 37), 2); f.add("belt3", Vector2i(41, 37), 2); var to := f.add("crate", Vector2i(39, 37), 0)
	s.request(1, "stop_set", [q[4].id, "Bethel", 0, "plate"]); s.request(1, "stop_set", [q[5].id, "Shiloh", 1, ""]); s.request(1, "chariot_orders", [id, [[q[4].id, 0, 0], [q[5].id, 1, 0]]]); var got := 0; var bad := 0; var most := 0
	for i in 180:
		run(s, 10); var here: int = c.of(id).load.get("plate", 0); most = maxi(most, here); var sum: int = got + here; for b: Factory.B in f.all.values():
			if Factory.beltlike(b): sum += int(b.item == "plate")
			elif b.type in ["crate", "stop"]: sum += int(b.inv.get("plate", 0))
		if sum != 2000: bad += 1
		if to.inv.get("plate", 0) > 200: got += to.inv.plate; to.inv = {}
	ok(bad == 0, "nothing appears or vanishes"); ok(got + to.inv.get("plate", 0) > 1500, "%d arrived" % (got + to.inv.get("plate", 0))); ok(most == 400, "full carts hold %d" % most)
	ok(s.stats.get("lost", 0) == 0, "and nothing was broken")

## A loop of 50 x 20 with a siding for the stop where they load, and lamps at the points: what 1 and 2 chariots carry in half an hour. That makes three
## blocks with room for one, so for 3 chariots there are two more lamps on the rest of the loop: with every block taken nobody could move.
func test_chariot_siding() -> void:
	var sums := []
	for turn in 4:
		var n: int = [1, 2, 2, 3][turn]; var q := crew_(["A"]); var s: Sim = q[0]; var f := s.fac; s.credits = 1e6; var c = s.parts.chariots; var p: Sim.P = s.players[1]; for k in ["steel", "plate", "motor", "gear"]: s.storage[k] = 1000
		var way := range(10, 60).map(func(x): return Vector2i(x, 44)) + range(10, 60).map(func(x): return Vector2i(x, 63)) + range(45, 63).map(func(y): return Vector2i(10, y)) + range(45, 63).map(func(y): return Vector2i(59, y)) + range(20, 48).map(func(x): return Vector2i(x, 40)) + range(41, 44).map(func(y): return Vector2i(20, y)) + range(41, 44).map(func(y): return Vector2i(47, y))
		var lamps := [Vector2i(19, 44), Vector2i(21, 44), Vector2i(20, 43), Vector2i(46, 44), Vector2i(48, 44), Vector2i(47, 43)] + ([Vector2i(59, 54), Vector2i(10, 54)] if turn > 1 else [])
		for t: Vector2i in way: f.add("beacon" if t in lamps else "track", t, 0)
		var a := f.add("stop", Vector2i(32, 36), 1); var b := f.add("stop", Vector2i(33, 59), 1); run(s, 1.0)
		var got := 0; var here := 0; p.pos = s.terrain.at(a.center())
		for i in 1900:
			if c.list.size() < n and i % 5 == 0:
				s.request(1, "chariot_buy", [a.id])
				if c.list.size() > here: here += 1; var id: int = c.list[-1].id; s.request(1, "chariot_cart", [id, 1]); s.request(1, "stop_set", [a.id, "Bethel", 0, "plate"]); s.request(1, "stop_set", [b.id, "Shiloh", 1, ""]); s.request(1, "chariot_orders", [id, [[a.id, 0, 0], [b.id, 1, 0]]])
			a.inv = {plate = a.def.cap}; run(s, 1.0); if i >= 100: got += b.inv.get("plate", 0)
			b.inv = {}
		sums.append(got)
	ok(sums[0] > 5000 and sums[1] > sums[0] * 1.2 and sums[2] > sums[0] * 1.5 and sums[3] > sums[0] * 1.5, "more chariots carry more: %s" % [sums]); print("siding: ", sums)
func test_chariot_orders() -> void:
	var q := line(); var s: Sim = q[0]; var said: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var a: int = q[4].id; var b: int = q[5].id; var e: Sim.Ent = s.ents[id]; ok(c.stops[a].name == "Bethel" and c.stops[b].name == "Shiloh" and c.of(id).name == "Jehu", "they have names"); ok(e.state == "idle", "it stands until it has a goal"); run(s, 5); ok(e.hopper == 0.0, "still")
	s.request(1, "chariot_orders", [id, [[a, 2, 5], [b, 2, 5]]]); var t := 0.0; while e.state == "idle" and t < 20.0: s.tick(); t += 0.1
	ok(absf(t - 5.0) <= 0.25, "leaves after %.1f s" % t); ok(told_(said, "chariot_way").size() >= 1 and s.welcome(2).parts.chariots.ways.size() == 1, "all know its way"); t = 0.0; while c.of(id).at == 1 and t < 60.0: s.tick(); t += 0.1
	ok(t < 30.0 and absf(e.pos.x - 89.0) < 6.0, "there and on again after %.1f s" % t); var way: Array = told_(said, "chariot_way")[-1][1]; ok(way[0] == id and way[1] == 1 and way[3] is Vector2i and way[4] is PackedByteArray and way[2] == int(e.t) and way[5] == -1.0, "the message: %s" % [way.slice(0, 4)])
	var many := range(20).map(func(i): return [a if i % 2 else b, 2, 500]) + [[12345, 0, 0]]; s.request(1, "chariot_orders", [id, many]); ok(c.of(id).orders.size() == 12 and c.of(id).orders[0][2] == 120, "no more than 12, none too long"); s.request(1, "chariot_orders", [id, [[a, 7, 0], "x", [a], [b, 1, 0], [777, 0, 0]]]); ok(c.of(id).orders == [[b, 1, 5]], "nonsense is left out: %s" % [c.of(id).orders])
	# no way, and a stop that is taken down
	var gap := s.fac.at(Vector2i(30, 40)); run(s, 20); s.request(1, "chariot_orders", [id, [[a, 2, 5]]]); while absf(e.pos.x - 60.0) < 20.0 or e.hopper > 0.0: s.tick()
	run(s, 10); s._kill_building(gap); s.request(1, "chariot_orders", [id, [[b if e.pos.x < 60.0 else a, 2, 5]]]); run(s, 4); ok(c.of(id).say == "No way to Shiloh" and e.state == "wait", "it says so: %s" % c.of(id).say); said.clear(); s.request(1, "chariot_orders", [id, [[a, 2, 5], [b, 2, 5]]]); s.request(1, "remove", [b]); run(s, 1.1); ok(c.of(id).orders == [[a, 2, 5]] and not c.stops.has(b), "a stop that is gone leaves the list"); run(s, 1); ok(c.of(id).say == "", "nothing to complain of: %s" % c.of(id).say)
	s.request(1, "chariot_name", [id, "  Old\nBess "]); ok(c.of(id).name == "OldBess", "a name: %s" % c.of(id).name); s.request(1, "chariot_name", [id, " "]); s.request(1, "chariot_name", [id, 7]); ok(c.of(id).name == "OldBess", "or none"); s.request(1, "stop_set", [a, "", 5, "nothing"]); ok(c.stops[a].name == "Bethel" and c.stops[a].mode == 0 and c.stops[a].item == "", "a stop bears nonsense")
	# two on one line, each where the other wants to go
	q = line(); s = q[0]; c = q[2]; s.request(1, "chariot_orders", [q[3], [[q[4].id, 2, 120]]]); s.request(1, "build", ["beacon", Vector2i(30, 40), 0]); run(s, 1); s.players[1].pos = s.terrain.at(Vector2(80, 88)); s.request(1, "chariot_buy", [q[5].id]); ok(c.list.size() == 2 and c.list[1].name == "Bidkar", "a second one")
	s.request(1, "chariot_orders", [c.list[0].id, [[q[5].id, 2, 5]]]); s.request(1, "chariot_orders", [c.list[1].id, [[q[4].id, 2, 5]]]); run(s, 15); ok(c.list[0].say == "Waiting for Bidkar" and c.list[1].say == "Waiting for Jehu" and s.ents[c.list[0].id].state == "wait", "they say for whom: %s, %s" % [c.list[0].say, c.list[1].say])
	ok(c.state().c[0] == [c.list[0].id, "Jehu", {}, [[q[5].id, 2, 5]], 0, "Waiting for Bidkar"] and c.state().s[q[4].id] == ["Bethel", 0, ""], "what all are told"); var from := [0, 1].map(func(i): return s.ents[c.list[i].id].pos.x); run(s, 120); ok([0, 1].all(func(i): return absf(s.ents[c.list[i].id].pos.x - from[1 - i]) < 12.0), "and one passes over the other")

func test_chariot_buy() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; var c = s.parts.chariots; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(50, 86)); rail(s, Vector2i(10, 40), Vector2i(49, 40)); var heard := Probe_.new(); s.add_part("probe", heard)
	var b := s.fac.add("stop", Vector2i(12, 36), 1); s.credits = 9000; s.techs.erase("chariots"); s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty(), "not before the technology"); s.techs.chariots = true; p.pos = s.terrain.at(Vector2(28, 200)); s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty() and toasts_(said).back().begins_with("Go to the chariot stop"), "somebody has to stand there")
	p.pos = s.terrain.at(Vector2(28, 86)); var had := s.storage.duplicate(); s.request(1, "chariot_buy", [b.id]); ok(c.list.size() == 1, "bought"); var spent := {}; for k in had: if had[k] != s.storage[k]: spent[k] = had[k] - s.storage[k]
	ok(spent == {steel = 25, plate = 5, motor = 8, gear = 10} and s.credits == 5000.0, "for exactly %s and %d" % [spent, 9000 - s.credits]); ok(heard.told.has(["chariot_bought", "A", ["Jehu"]]), "told"); s.request(1, "chariot_buy", [b.id]); ok(c.list.size() == 1 and s.credits == 5000.0, "the track is taken: %s" % toasts_(said).back())
	ok(toasts_(said).back() == "The track before it is taken. Part it with a signal lamp", "and what helps: %s" % toasts_(said).back())
	var id: int = c.list[0].id; c.of(id).load = {plate = 150, gear = 40}; s.request(1, "chariot_cart", [id, 1]); s.request(1, "chariot_cart", [id, 1]); s.request(1, "chariot_cart", [id, 1]); s.request(1, "chariot_cart", [id, 1]); ok(c.of(id).carts == 4 and had.steel - s.storage.steel == 40, "4 carts at most"); c.of(id).load = {plate = 390}; for i in 5: s.request(1, "chariot_cart", [id, -1])
	ok(c.of(id).carts == 1 and c.of(id).load == {plate = 200} and s.storage.plate == had.plate - 5 + 190 and s.storage.steel == had.steel - 25, "what has no room goes into the stores: %s" % c.of(id).load)
	s.request(1, "chariot_away", [id]); ok(c.list.is_empty() and not s.ents.has(id) and s.storage.steel == had.steel and s.storage.motor == had.motor and s.storage.gear == had.gear and s.storage.plate == had.plate + 390 and s.credits == 5000.0, "sent away: materials and load are back"); ok(toasts_(said).back() == "A sent Jehu away", "by whom: %s" % toasts_(said).back()); ok(told_(said, "chariot_gone")[-1][1] == [id] and s.fac.rails.row(id).is_empty(), "and it is gone")
	# the curse Toil: half as much again, for a cart and a tile of track as well. Taken apart it gives back the usual price
	var toil := Mods_.new(); toil.m = {build_cost = 1.5}; s.add_part("toil", toil); s.credits = 9000.0; had = s.storage.duplicate(); s.request(1, "chariot_buy", [b.id]); id = c.list[0].id; s.request(1, "chariot_cart", [id, 1])
	spent = {}; for k in had: if had[k] != s.storage[k]: spent[k] = had[k] - s.storage[k]
	ok(spent == {steel = 46, plate = 16, motor = 12, gear = 15} and s.credits == 5000.0, "dearer by half: %s" % spent); s.request(1, "chariot_away", [id]); ok(had.steel - s.storage.steel == 16 and had.motor - s.storage.motor == 4, "and only the usual price comes back")
	had = s.storage.duplicate(); s.request(1, "line", ["track", range(4).map(func(i): return [Vector2i(20 + i, 44), 0])]); for k: String in Data.BUILDINGS.track.cost: var n := 4 / Data.BUILDINGS.track.cost.size(); ok(had[k] - s.storage[k] == n * ceili(1.5 * Data.BUILDINGS.track.cost[k]), "four tiles: %d %s" % [had[k] - s.storage[k], k])
	s.parts.erase("toil"); s.mods_changed()
	# sixteen, each on a track of its own
	s.credits = 1e9; for k in s.storage: s.storage[k] = 100000
	for i in 17: s.fac.add("stop", Vector2i(-60 + i * 7, -60), 1); for y in 14: s.fac.add("track", Vector2i(-59 + i * 7, -56 + y), 0)
	for b2: Factory.B in s.fac.machines.duplicate(): if b2.kind == "stop" and b2 != b: p.pos = s.terrain.at(b2.center()); s.request(1, "chariot_buy", [b2.id])
	ok(c.list.size() == Data.CHARIOT.max, "%d at most" % c.list.size()); var names := {}; for k in c.list: names[k.name] = true
	ok(names.size() == 16, "all have names of their own"); ok(c.free_name(Data.CHARIOT_NAMES, Data.CHARIOT_NAMES) == "Jehu II" and c.free_name(Data.CHARIOT_NAMES, Data.CHARIOT_NAMES + Data.CHARIOT_NAMES.map(func(n): return n + " II")) == "Jehu III", "and there are more")

## Why there is no room, and how much it takes. That another one stands further along is no lack of track.
func test_chariot_room() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; var c = s.parts.chariots; s.credits = 1e6; s.techs.chariots = true; s.players[1].pos = s.terrain.at(Vector2(28, 86)); var b := s.fac.add("stop", Vector2i(12, 36), 1); var t := Vector2i(14, 40); var n: int = Data.CHARIOT.tiles   # the tile before the stop is the first one
	for i in n - 1: s.fac.add("track", t + Vector2i(i, 0), 0)
	s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty() and toasts_(said).back() == "The track before it is too short. It takes %d tiles to one side" % n, "one too few: %s" % toasts_(said).back())
	s.fac.add("track", t + Vector2i(n - 1, 0), 0); s.request(1, "chariot_buy", [b.id]); ok(c.list.size() == 1, "%d are enough" % n)
	if c.list: s.request(1, "chariot_away", [c.list[0].id])
	s.fac.remove(s.fac.at(t + Vector2i(2, 0))); s.fac.add("beacon", t + Vector2i(2, 0), 0); for i in 12: s.fac.add("track", t + Vector2i(n + i, 0), 0)
	ok(s.fac.rails.put(777, t.x + 14, t.y, 1), "another one behind the lamp"); s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty() and toasts_(said).back().begins_with("The track before it is taken"), "in the way: %s" % toasts_(said).back())

## Where chariots meet serpents that swallow and friends who have fallen.
func test_chariot_jonah() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.gear = {}; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var jonah: Part = s.parts.jonah; b.pos = s.terrain.at(Vector2(300, -300)); var o := meadow(s, 40); if o == Vector2i.MAX: ok(false, "a meadow, where serpents come"); return
	for x in 40: s.fac.add("track", o + Vector2i(x, 0), 0)
	s.request(1, "chariot_away", [id]); c.take({c = [["Jehu", 2, {}, [], 0, 0.0, o, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0]), 17.0]], s = {}}); id = c.list[0].id; var e: Sim.Ent = s.ents[id]; run(s, 1.0); a.pos = s.terrain.at(e.pos + Vector2(0, 3))
	for seat in [0, 8]:   # on a cart, and at the reins
		c.list[0].low = 0.0; s.request(1, "chariot_ride", [id, seat]); var w := serpent(s, e.pos + Vector2(3, 0)); s._bite(w); s.ents.erase(w.id)
		ok(not s.afoot(a) and a.on == id and a.seat == seat and a.hp == 100.0 and jonah.bites == 0 and jonah._full.is_empty() and jonah._asked.is_empty(), "seat %d: neither bitten nor swallowed" % seat); ok(c.list[0].low == 60.0, "but its fire burns low")
	s.request(1, "leave_seat", []); run(s, 5.0); a.pos = s.terrain.at(e.pos + Vector2(0, 3)); var w := serpent(s, e.pos + Vector2(3, 0)); s._bite(w); ok(s.in_belly(a) and a.on == w.id, "beside it one is on foot, and swallowed")
	# from in there nothing reaches a chariot, nor does it reach in
	s.request(1, "chariot_ride", [id, 0]); ok(a.on == w.id, "nobody climbs out of a belly onto it"); c.list[0].low = 0.0; e.hopper = 9.0; s.request(1, "chariot_hit", [id, true]); ok(a.on == w.id and not c._thrown.has(1), "nor is thrown in there"); e.hopper = 0.0
	jonah.out(w.id, "wound"); ok(a.on == 0, "out again"); s.ents.erase(w.id)
	# somebody lies on the track
	var lies := Vector2(o) * 2.0 + Vector2(41, 1); b.pos = s.terrain.at(lies); a.pos = s.terrain.at(lies + Vector2(0, 9)); s.kill_player(b); ok(s.parts.lazarus.bodies.has(2) and b.p2().distance_to(lies) < 0.1, "a body on the track"); c.list[0].low = 0.0; s.fac.rails.send(id, o.x + 36, o.y); var at := b.pos; var met := false
	for i in 400: s.tick(); if e.hopper > 1.0 and e.pos.distance_to(b.p2()) < 3.0: met = true; s.request(2, "chariot_hit", [id, true]); s.request(2, "chariot_ride", [id, 0])
	ok(met and e.pos.x > lies.x + 25.0 and c.list[0].there, "it goes on to where it was sent: %s" % e.pos); ok(b.pos == at and b.on == 0 and s.parts.lazarus.bodies.has(2) and not c._thrown.has(2), "and the body lies where it lay")
	# with a friend on the shoulder nobody climbs on, and nobody lifts who sits there
	a.pos = at; s.request(1, "bear", [2]); ok(b.on == -1, "on the shoulder"); a.pos = s.terrain.at(e.pos + Vector2(0, 3)); s.request(1, "chariot_ride", [id, 0]); ok(a.on == 0 and b.on == -1, "set them down first"); s.request(1, "set_down", [a.pos]); b.dead = 0.0; b.hp = 100.0; s.parts.lazarus.risen(b)
	s.request(1, "chariot_ride", [id, 0]); b.pos = a.pos; s.request(2, "lift", [1]); ok(a.on == id, "whoever sits is not lifted")
	# falls aboard, from whatever it may be
	s.kill_player(a); ok(a.on == 0 and s.held_by(id).is_empty() and s.parts.lazarus.bodies.has(1) and s.fac.at(Factory.tile(a.pos)) == null and a.p2().distance_to(e.pos) < 14.0 and absf(a.pos.y - s.terrain.height(a.pos.x, a.pos.z)) < 0.01, "lies beside it, on the ground: %s" % a.pos)

## Where chariots and the land meet.
func test_chariot_land() -> void:
	var q := line(["A"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var l: Land = s.parts.land; var a: Factory.B = q[4]; ok(l.level() == s.terrain.level, "one height of the water for tracks and streams: %f %f" % [l.level(), s.terrain.level])
	ok(Factory._air(a) == 0.0 and Factory._air(s.fac.at(Vector2i(20, 40))) == 0.0, "neither a stop nor a track smokes"); ok(Factory._air(s.fac.add("smelter", Vector2i(60, 60), 0)) > 0.0, "but a furnace")
	l.fix(0.0); ok(l._streams().is_empty(), "no thorns on a track"); var b := s.fac.add("belt1", Vector2i(20, 50), 0); ok(Array(l._streams()) == [b.id], "but on the stream beside it"); ok(s.fac.nat.felt(a.id) == Vector2(1, 0), "withered land makes no stop faster")
	# whatever holds a stop holds its goods, and it goes on where it was
	a.inv = {plate = 300}; s.fac.hinder(a.id, "x", 0.0); s.request(1, "chariot_orders", [id, [[a.id, 0, 5], [q[5].id, 1, 5]]]); var car: Dictionary = c.list[0]; run(s, 8.0); ok(car.there and car.load.is_empty(), "it stands there and gets nothing: %s" % [car.load])
	s.fac.hinder(a.id, "x", 0.5); run(s, 2.0); var half: int = car.load.get("plate", 0); ok(absf(half - Data.CHARIOT.load) <= 2.0, "half as fast: %d in 2 s" % half); s.fac.hinder(a.id, "x", 1.0); run(s, 1.0); ok(absf(car.load.plate - half - Data.CHARIOT.load) <= 2.0, "and as ever: %d in 1 s" % (car.load.plate - half))

func test_chariot_thrown() -> void:
	var q := line(); var s: Sim = q[0]; var said: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var e: Sim.Ent = s.ents[id]; var heard := Probe_.new(); s.add_part("probe", heard); var before := func() -> void: b.pos = s.terrain.at(e.pos + Vector2(4, 0)); said.clear(); heard.told.clear()
	var hits := func() -> Array: return toasts_(said).filter(func(t): return "taken by" in t or "stayed not" in t)
	before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "one that stands throws nobody"); s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); run(s, 6); ok(e.hopper > 3.0, "under way: %.1f" % e.hopper)
	before.call(); s.request(2, "chariot_hit", [id, false]); ok(hits.call().is_empty(), "pushed aside is not thrown"); s.request(2, "chariot_hit", [id, true]); ok(hits.call() == ["The chariot stayed not for B."] and told_(said, "toast")[-1][2] == 0 and heard.told == [["run_over", "Jehu", ["B"]]], "told to all: %s" % [heard.told]); ok(b.hp == Data.PLAYER_HP and b.dead <= 0.0, "unhurt")
	run(s, 1); before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "not twice within 3 s"); ok(c.spared(0.0, 2.3) and not c.spared(0.0, 2.5), "a line that hurries one message costs nobody their name"); run(s, 2.5); before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().size() == 1, "but later")
	# never again and again without a break, whoever does it
	run(s, 30); var when := []; for i in 300: s.tick(); if e.hopper > 1.0: before.call(); s.request(2, "chariot_hit", [id, true]); if hits.call(): when.append(s.time)
	var chain := 0.0; var worst := 0.0; for i in range(1, when.size()): chain = chain + when[i] - when[i - 1] if when[i] - when[i - 1] < Data.CARRY.rest else 0.0; worst = maxf(worst, chain)
	ok(when.size() > 2 and worst <= Data.CARRY.most + 0.01, "at most %.1f s in a row, %d throws" % [worst, when.size()]); run(s, 40); while e.hopper < 3.0: s.tick()
	for no in ["fair", "rule", "seat", "far", "dead"]:
		run(s, 8); while e.hopper < 3.0: s.tick()
		before.call(); match no:
			"fair": b.fair = false
			"rule": s.rules.pranks = false
			"seat": ok(s.hold(b, id, 0), "a seat")
			"far": b.pos += Vector3(0, 0, 40)
			"dead": b.dead = 5.0
		s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "refused: " + no); b.fair = true; s.rules.pranks = true; s.let_go(b); b.dead = 0.0
	s.request(2, "chariot_hit", ["x"]); s.request(2, "chariot_hit", [999, true]); s.request(2, "chariot_hit", [id, 3])
	s.request(1, "chariot_orders", [id, []]); run(s, 8); a.pos = s.terrain.at(e.pos); s.request(1, "chariot_ride", [id, 8]); ok(a.on == id and a.seat == 8, "at the reins"); s.request(1, "chariot_pull", [id, 1.0, 0]); run(s, 1.5); if e.hopper < 1.0: s.request(1, "chariot_pull", [id, -1.0, 0]); run(s, 4); s.request(1, "chariot_pull", [id, 1.0, 0]); run(s, 1.5)
	ok(e.hopper > 1.0 and e.state == "ride", "drives by the reins: %.1f %s" % [e.hopper, e.state]); before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call() == ["B was taken by A's chariot"] and heard.told == [["run_over", "A", ["B"]]], "by name: %s" % [hits.call()])
	run(s, 14); a.fair = false; before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "who opted out drives nobody down")

## What the screen offers and asks for has to be what the rules know.
func test_chariot_ghost() -> void:
	var row := func(x: int) -> Array: return range(7).map(func(i): return [Vector2i(x + i, 10), 0])
	ok(Data.line_cost("track", row.call(10), Data.BUILDINGS.track.cost) == {steel = 4, plate = 3}, "seven tiles from an even one"); ok(Data.line_cost("track", row.call(11), Data.BUILDINGS.track.cost) == {steel = 3, plate = 4}, "and from an odd one")
	ok(Data.line_cost("belt1", row.call(10), {plate = 2}) == {plate = 14}, "anything else costs the same everywhere")
	var q := line(); var c = q[2]; var find := RegEx.create_from_string("(?:_ask|act|send|climb)\\(\"((?:chariot|stop)_\\w+)\""); var asked := {}
	for m in find.search_all(FileAccess.get_file_as_string("res://scripts/client/features/chariots.gd")): asked[m.get_string(1)] = true
	for a in asked: ok(c.request(q[0].players[1], a, [q[3], null, null, null]), "the rules answer %s" % a)
	var rails := NativeRails.new(); for m in 16:
		var has := []; rails.lay(0, 0, false); for h in 4: has.append(m >> h & 1 == 1); var d: Vector2i = Factory.DIRS[h]; if has[h]: rails.lay(d.x, d.y, false)
		ok(Factory.track_shape(has) == rails.shape(0, 0), "joined %s it lies as %s" % [has, rails.shape(0, 0)]); rails = NativeRails.new()
	ok(asked.size() == 9, "all nine are asked for on screen: %s" % [asked.keys()])
	ok(Wire.KINDS.slice(0, 7) == ["harvester", "thopter", "worm", "enemy", "guard", "wreck", "airlifter"] and Wire.KINDS.has("chariot"), "old kinds keep their number")

## Open ground, dry and level enough for so many tiles to the east.
func meadow(s: Sim, n: int) -> Vector2i:
	for i in 6000:
		var o := Vector2i(Vector2.from_angle(i * 2.4) * (90.0 + i * 0.05)); var good := true
		for x in n: var u := o + Vector2i(x, 0); var p := Vector2(u) * 2.0 + Vector2.ONE; if s.terrain.is_rock(p.x, p.y) or s.fac.can_place("track", u) != "" or absf(s.terrain.height(p.x + 2.0, p.y) - s.terrain.height(p.x, p.y)) > 0.6: good = false; break
		if good: return o
	return Vector2i.MAX
func test_chariot_wrath() -> void:
	var q := line(); var s: Sim = q[0]; var said: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(300, -300))
	var e: Sim.Ent = s.ents[id]; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 120]]]); var foe := s.spawn("enemy", Vector2(61, 81), "raider"); foe.maxhp = 500.0; foe.hp = 500.0; for i in 200: foe.pos = Vector2(61, 81); foe.state = "stagger"; foe.t = 0.0; s.tick()
	ok(e.pos.x > 70.0 and foe.hp == 300.0, "a raider in its way has %.0f left" % foe.hp); ok(s.noises().is_empty(), "no noise on the rock")
	var o := meadow(s, 40); ok(o != Vector2i.MAX, "a meadow"); if o == Vector2i.MAX: return
	for x in 40: s.fac.add("track", o + Vector2i(x, 0), 0)
	s.request(1, "chariot_away", [id]); var at := o + Vector2i(30, 0); var d: Array = [["Jehu", 2, {plate = 77}, [], 0, 0.0, o, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0]), 17.0]]; c.take({c = d, s = {}}); id = c.list[0].id; e = s.ents[id]; run(s, 0.1); ok(c.of(id).load == {plate = 77} and s.noises().is_empty(), "it stands in the open, silent")
	s.fac.rails.send(id, at.x, at.y); run(s, 3); var ns := s.noises(); ok(ns.size() == 1 and ns[0][1] == Data.CHARIOT.noise and ns[0][2] == id and ns[0][0].distance_to(e.pos) < 1.0, "loud while it runs: %s" % [ns]); s.fac.rails.halt(id); run(s, 5); ok(s.noises().is_empty(), "and only then")
	var heard := Probe_.new(); s.add_part("probe", heard); var worm := s.spawn_worm(e.pos + Vector2(3, 0)); worm.pos = e.pos + Vector2(3, 0); said.clear(); s._bite(worm); s.ents.erase(worm.id); s.tick(); ok(e.state == "low" and "The fire of Jehu burns low" in toasts_(said) and heard.told.has(["chariot_bitten", "", ["Jehu"]]), "bitten: %s" % e.state); ok(c.of(id).say == "Burns low, 60 s", c.of(id).say)
	run(s, 20); worm = s.spawn_worm(e.pos); worm.pos = e.pos; heard.told.clear(); s._bite(worm); s.ents.erase(worm.id); ok(heard.told.filter(func(h): return h[0] == "chariot_bitten").is_empty(), "not again while it is low"); var t := 20.1; while e.state == "low" and t < 90.0: s.tick(); t += 0.1
	ok(absf(t - 60.0) <= 0.25 and c.of(id).load == {plate = 77} and s.ents.has(id), "for %.1f s, with all it carried" % t)

func test_chariot_seats() -> void:
	var q := line(["A", "B", "C", "D", "E"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.request(1, "chariot_cart", [id, 1]); var e: Sim.Ent = s.ents[id]; for p: Sim.P in s.players.values(): p.pos = s.terrain.at(e.pos + Vector2(6, 2))
	for i in 4: s.request(i + 1, "chariot_ride", [id, i])
	ok(s.held_by(id).size() == 4, "4 on two carts"); s.request(5, "chariot_ride", [id, 0]); s.request(5, "chariot_ride", [id, 4]); s.request(5, "chariot_ride", [id, -1]); s.request(5, "chariot_ride", [id, 99]); ok(s.players[5].on == 0, "no fifth"); var a: Vector3 = s.fac.rails.car(id, 1); ok(Vector2(s.players[1].pos.x, s.players[1].pos.z).distance_to(Vector2(a.x, a.y)) < 1.0 and s.players[1].pos.distance_to(s.players[3].pos) > 3.0, "each at their cart")
	s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); run(s, 6); s.players[5].pos = s.terrain.at(e.pos); s.request(5, "chariot_ride", [id, 8]); ok(e.hopper > 1.0 and s.players[5].on == 0, "nobody takes the reins while it runs"); ok(s.players[2].pos.distance_to(s.terrain.at(e.pos)) < 12.0, "they come with it"); while e.hopper > 0.0: s.tick()
	s.players[5].pos = s.terrain.at(e.pos + Vector2(0, 40)); s.request(5, "chariot_ride", [id, 8]); ok(s.players[5].on == 0, "nor from 40 m away"); s.players[5].pos = s.terrain.at(e.pos); s.request(5, "chariot_ride", [id, 8]); ok(s.players[5].on == id and s.players[5].seat == 8 and s.players[5].vehicle == 0 and e.driver == 0, "reins"); run(s, 8); ok(e.state == "ride" and e.hopper == 0.0, "it waits for them")
	s.request(2, "chariot_pull", [id, 1.0, 0]); run(s, 1); ok(e.hopper == 0.0, "only who has them"); s.request(5, "leave_seat", []); ok(s.players[5].on == 0, "let go"); var t := 0.0; while e.state != "go" and t < 9.0: s.tick(); t += 0.1
	ok(t < 3.0, "on with its orders after %.1f s" % t); s.request(1, "chariot_orders", [id, []]); run(s, 8); s.request(1, "chariot_cart", [id, -1]); ok(s.held_by(id).size() == 2 and c.of(id).carts == 1, "a cart taken off sets its people down"); s.request(1, "chariot_away", [id]); ok(s.held_by(id).is_empty() and s.players[1].on == 0 and s.players[1].pos.is_finite(), "and all, when it goes")

## Two that stand face to face for good: after a while one goes up in a whirlwind, passes over the other and comes down behind it, and both bring what they carry.
func test_chariot_whirlwind() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var f := s.fac; var c = s.parts.chariots; for x in range(10, 83): f.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(78, 36), 1); run(s, 1.0); var l := []; for x in [37, 55]: ok(f.rails.put(s.next_ent, x, 40, 2), "it stands at %d" % x); l.append(c._add("Jehu" if x == 37 else "Joram", 2))
	l[0].load = {gear = 33}; l[1].load = {plate = 44}; l[0].orders = [[b.id, 1, 0]]; l[1].orders = [[a.id, 1, 0]]; c._sync(); for x in [a, b]: c.stops[x.id].mode = 1
	var e: Sim.Ent = s.ents[l[0].id]; var o: Sim.Ent = s.ents[l[1].id]; run(s, 15); ok(e.state == "wait" and o.state == "wait" and l[0].say == "Waiting for Joram" and e.hopper == 0.0, "face to face: %s, %s" % [e.state, l[0].say])
	var n := 0; while n < 1200 and e.state != "fly" and o.state != "fly": s.tick(); n += 1
	if o.state == "fly": var h = l[0]; l[0] = l[1]; l[1] = h; h = e; e = o; o = h
	ok(e.state == "fly" and o.state == "wait" and absf(n * Data.TICK + 15.0 - Data.CHARIOT.whirl) < 12.0, "one goes up after %.0f s" % (n * Data.TICK + 15.0)); if e.state != "fly": return
	var at := e.pos; var rails := f.rails; run(s, 1.1); ok(rails.height(e.id, 0) > 5.0 and e.pos.distance_to(at) < 3.0, "up at once: %.1f m" % rails.height(e.id, 0)); ok(c.seat_at(e, 0).y > s.terrain.height(e.pos.x, e.pos.y) + 5.0, "with who sits on it"); ok(l[0].load.size() == 1 and l[0].say == "", "its load and no word of waiting: %s %s" % [l[0].load, l[0].say])
	s.players[2].pos = c.seat_at(e, 8) - Vector3(0, 6, 0); s.request(2, "chariot_ride", [e.id, 8]); s.request(2, "chariot_ride", [e.id, 0]); ok(s.players[2].on == 0, "nobody gets on up there"); ok(s.noises().all(func(r): return r[2] != e.id), "no serpent hears it")
	while e.pos.distance_to(o.pos) > 3.0 and n < 4000: s.tick(); n += 1
	ok(e.pos.distance_to(o.pos) <= 3.0 and e.state == "fly", "over the other one"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var k = t.parts.chariots; ok(k.list.size() == 2 and k.list.all(func(r): return t.fac.rails.height(r.id, 0) == 0.0) and t.ents[k.list[0].id].pos.distance_to(t.ents[k.list[1].id].pos) > 8.0, "a save has it on the track where it would come down")
	for w: Sim in [s, t]:
		for i in 1800: w.tick()
		ok(w.fac.nat.fetch(b.id, Data.IDX.gear, 99) == 33 and w.fac.nat.fetch(a.id, Data.IDX.plate, 99) == 44, "both arrive"); ok(w.parts.chariots.list.all(func(r): return w.fac.rails.height(r.id, 0) == 0.0 and r.load.is_empty()), "on the ground")
## Two blocks and two chariots, so there is no place to come down at first: who sits on a cart goes with it and gets off when they like, and a save
## in that moment loses nothing.
func test_chariot_without_place() -> void:
	var q := crew_(["A", "B", "C", "D"]); var s: Sim = q[0]; var f := s.fac; var c = s.parts.chariots; for x in range(10, 83): f.add("beacon" if x == 46 else "track", Vector2i(x, 40), 0)
	var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(78, 36), 1); run(s, 1.0); var l := []; for x in [28, 64]: ok(f.rails.put(s.next_ent, x, 40, 2), "it stands at %d" % x); l.append(c._add("Jehu" if x == 28 else "Joram", 2))
	l[0].load = {gear = 33}; l[1].load = {plate = 44}; l[0].orders = [[b.id, 1, 0]]; l[1].orders = [[a.id, 1, 0]]; c._sync(); for x in [a, b]: c.stops[x.id].mode = 1
	for i in 4: s.players[i + 1].pos = c.seat_at(s.ents[l[i % 2].id], 2); s.request(i + 1, "chariot_ride", [l[i % 2].id, 2 + i / 2])
	ok(s.held_by(l[0].id).size() == 2 and s.held_by(l[1].id).size() == 2, "two on each"); var rails := f.rails; var n := 0; while n < 1200 and not l.any(func(r): return rails.hangs(r.id)): s.tick(); n += 1
	var up: int = 0 if rails.hangs(l[0].id) else 1; var id: int = l[up].id; ok(rails.hangs(id), "it goes up without a place"); if not rails.hangs(id): return
	var p: Sim.P = s.players[up + 1]; var o: Sim.P = s.players[2 - up]; run(s, 1.2); ok(rails.hangs(id) and s.held_by(id).size() == 2 and s.seat_pos(p).y > s.terrain.height(p.pos.x, p.pos.z) + 5.0, "up there with who sits on it"); s.request(up + 3, "leave_seat", []); ok(s.held_by(id) == [p] and s.players[up + 3].hp == Data.PLAYER_HP, "one gets off up there")
	var kept: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(kept.parts.chariots.c[up][9] == true and kept.parts.chariots.c[1 - up][9] == false, "the save knows who hangs"); var t := Sim.from_save(kept); var k = t.parts.chariots; ok(k.list.size() == 2 and t.fac.rails.hangs(k.list[up].id) and k.list.map(func(r): return r.load) == l.map(func(r): return r.load), "and has it up again with its load")
	n = 0; while rails.up(id) and n < 1200: s.tick(); n += 1
	ok(n < 1200 and p.on == id and o.on == l[1 - up].id, "both riders come down with it after %.1f s" % (n * Data.TICK + 1.2)); s.request(up + 1, "leave_seat", []); ok(p.on == 0, "and get off")
	for w: Sim in [s, t]:
		for i in 1800: w.tick()
		ok(w.fac.nat.fetch(b.id, Data.IDX.gear, 99) == 33 and w.fac.nat.fetch(a.id, Data.IDX.plate, 99) == 44 and w.parts.chariots.list.size() == 2, "both arrive")
	var gone: Dictionary = kept.duplicate(true); gone.buildings = gone.buildings.filter(func(x): return x[1] != "track" or (x[2].x > 46) == (up == 0)); var y := Sim.from_save(gone); var have: Array = y.parts.chariots.list.map(func(r): return r.load)
	for r in [{load = kept.parts.chariots.c[0][2]}, {load = kept.parts.chariots.c[1][2]}]: var what: String = r.load.keys()[0]; ok(have.has(r.load) or y.storage.get(what, 0) - kept.storage.get(what, 0) >= r.load[what], "its track gone from the save: %s is on it elsewhere or in the stores" % what)
func test_chariot_save() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.request(1, "chariot_cart", [id, 1]); s.request(1, "stop_set", [q[4].id, "Nain", 0, "gear"]); s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5], [q[5].id, 1, 0]]]); c.of(id).load = {gear = 33}; s.fac.nat.give(q[4].id, Data.IDX.gear, 40); run(s, 13); var e: Sim.Ent = s.ents[id]; ok(e.hopper > 2.0, "on the way")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var k = t.parts.chariots; ok(k.list.size() == 1, "kept"); if k.list.is_empty(): return
	var h: Dictionary = k.list[0]; var f: Sim.Ent = t.ents[h.id]; ok(h.name == "Jehu" and h.carts == 2 and h.load == c.of(id).load and h.orders == c.of(id).orders and h.at == c.of(id).at and k.stops[q[4].id].name == "Nain" and k.stops[q[4].id].item == "gear", "as it was: %s" % [h]); ok(absf(t.fac.rails.row(h.id)[0] - s.fac.rails.row(id)[0]) < 0.1 and f.pos.distance_to(e.pos) < 0.1, "where it was"); ok(t.fac.nat.fetch(q[4].id, -1, 999) == s.fac.nat.fetch(q[4].id, -1, 999), "and what lies at the stop")
	for i in 400: t.tick()
	ok(f.pos.x > 80.0 or h.at == 0, "it arrives: %s" % f.pos); ok(s.to_save().parts.chariots.c[0].size() == 10, "ten things of each")
	for junk in [{c = [5, [], ["x"]], s = 3}, {c = 7}, {}, {c = [["J", 99, {nothing = 5, gear = -3, plate = 1e9}, [[1, 2, 3], 4], 88, NAN, Vector2i(5, 5), PackedByteArray([0, 9, 200]), INF]], s = {"x": 1, 5: [1, 2]}}, {c = [[1, "a", 2, 3, 4, 5, 6, 7, 8]]}]: var x := sim(); x.parts.chariots.take(junk); for i in 20: x.tick()
	# its track is gone: it stands on what is nearest, or its goods go into the stores
	var had: Dictionary; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.buildings = d.buildings.filter(func(b): return b[1] != "track" or b[2].x > 30); var y := Sim.from_save(d); ok(y.parts.chariots.list.size() == 1 and y.parts.chariots.list[0].load == c.of(id).load, "it found other track"); d = bytes_to_var(var_to_bytes(s.to_save())); had = d.storage.duplicate(); d.buildings = d.buildings.filter(func(b): return b[1] != "track"); y = Sim.from_save(d); ok(y.parts.chariots.list.is_empty() and y.storage.gear == had.gear + c.of(id).load.gear + 10 and y.storage.steel == had.steel + 30, "or it is taken apart: %d" % (y.storage.gear - had.gear))

func test_chariot_broken() -> void:
	var q := line(); var s: Sim = q[0]; var said: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e: Sim.Ent = s.ents[id]; c.of(id).load = {plate = 12}; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 120]]]); while e.hopper < 2.0: s.tick()
	var under := s.fac.at(Vector2i(floori(e.pos.x * 0.5), floori(e.pos.y * 0.5))); ok(under and under.type == "track", "under way"); said.clear(); s.request(1, "remove", [under.id]); ok(s.fac.all.has(under.id) and toasts_(said).back() == "Jehu stands on it", "nobody takes it from under a car")
	s.hurt_building(under, 1000.0); ok(not s.fac.all.has(under.id), "a raider does"); run(s, 4); ok(e.hopper == 0.0 and e.state == "wait" and c.of(id).load == {plate = 12} and c.of(id).say == "No way to Shiloh", "it stands: %s %s" % [e.state, c.of(id)]); run(s, 5); s.players[1].pos = s.terrain.at(e.pos + Vector2(0, 8)); s._mend(s.players[1]); ok(s.fac.at(under.pos) != null, "mended"); run(s, 5); under = s.fac.at(Vector2i(38, 40)); s.hurt_building(under, 1000.0); run(s, 5); ok(e.hopper == 0.0 and e.pos.x < 76.0 and c.of(id).say == "No way to Shiloh", "nor does it run over a gap: %s" % e.pos); s.players[1].pos = s.terrain.at(Vector2(77, 90)); s._mend(s.players[1]); run(s, 25); ok(absf(e.pos.x - 84.4) < 0.3 and e.hopper == 0.0 and c.of(id).say == "", "and it arrives: %s %s" % [e.pos, c.of(id).say])
	# a stop that raiders broke keeps its name and its place in the orders until it is mended
	s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5], [q[5].id, 2, 5]]]); s.request(1, "stop_set", [q[4].id, "Nain", 1, "plate"]); s.hurt_building(q[4], 1e6); run(s, 3); ok(c.of(id).orders.size() == 2 and c.of(id).say == "Nain is broken", "it waits for the stop: %s" % c.of(id).say); s.players[1].pos = s.terrain.at(Vector2(30, 86)); s._mend(s.players[1]); run(s, 1.5); var b := s.fac.at(Vector2i(12, 36)); ok(b and c.stops.has(b.id) and c.stops[b.id].name == "Nain" and c.stops[b.id].mode == 1 and b.filter == "plate" and c.of(id).orders[0][0] == b.id, "mended, it is the same"); run(s, 40); ok(b.inv.get("plate", 0) == 12, "and served")

## A serpent bites through the fire of a chariot, not through the track beneath it: nobody would come out there to mend that.
func test_chariot_bite() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(300, -300))
	var e: Sim.Ent = s.ents[id]; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 120]]]); while e.pos.x < 50.0: s.tick()
	var crate := s.fac.add("crate", Vector2i(floori(e.pos.x * 0.5), 42), 0); var n: int = s.fac.count.track; var worm := s.spawn_worm(e.pos); worm.pos = e.pos; s._bite(worm); s._bite(worm); s.ents.erase(worm.id)
	ok(s.fac.count.track == n and crate.hp < crate.maxhp, "%d of %d tiles left" % [s.fac.count.track, n]); run(s, 90); ok(absf(e.pos.x - 84.4) < 0.3 and c.of(id).say == "", "it arrives after that: %s %s" % [e.pos, c.of(id).say])

## Whatever is asked of one that stands on broken track, it goes on saying that there is no way.
func test_chariot_says() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e: Sim.Ent = s.ents[id]; var go := [[q[5].id, 2, 120]]; s.request(1, "chariot_orders", [id, go]); while e.hopper < 2.0: s.tick()
	s.hurt_building(s.fac.at(Vector2i(floori(e.pos.x * 0.5), 40)), 1000.0); run(s, 4); ok(c.of(id).say == "No way to Shiloh", "broken: %s" % c.of(id).say)
	s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5]]]); run(s, 1); ok(c.of(id).say == "No way to Bethel" and e.state == "wait", "with new orders: %s" % c.of(id).say)
	s.players[1].pos = s.terrain.at(e.pos); s.request(1, "chariot_ride", [id, 8]); run(s, 1); ok(s.players[1].on == id, "reins"); s.request(1, "leave_seat", []); run(s, 1); ok(c.of(id).say == "No way to Bethel" and e.state == "wait", "after the reins: %s" % c.of(id).say)
	s.request(1, "chariot_orders", [id, go]); s.players[1].pos = s.terrain.at(e.pos + Vector2(0, 8)); s._mend(s.players[1]); run(s, 60); ok(absf(e.pos.x - 84.4) < 0.3 and c.of(id).say == "", "mended it goes: %s %s" % [e.pos, c.of(id).say])

## It says so for as long as it is true: a cart more is a new way for all who see it, but no way to where it should go.
func test_chariot_no_way() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e: Sim.Ent = s.ents[id]; var go := [[q[5].id, 2, 120]]; var gap := Vector2i(36, 40); s.fac.remove(s.fac.at(gap)); s.request(1, "chariot_orders", [id, go]); run(s, 40); ok(c.of(id).say == "No way to Shiloh" and e.hopper == 0.0, "cut off: %s" % c.of(id).say)
	s.players[1].pos = s.terrain.at(e.pos); s.request(1, "chariot_cart", [id, 1]); ok(c.of(id).carts == 2, "a cart more"); for i in 3: run(s, 5.0); ok(c.of(id).say == "No way to Shiloh" and e.state == "wait", "%d s later: %s, %s" % [i * 5 + 5, c.of(id).say, e.state])
	s.fac.add("track", gap, 0); run(s, 60); ok(absf(e.pos.x - 84.4) < 0.3 and c.of(id).say == "", "with track it goes: %s %s" % [e.pos, c.of(id).say])
	# bought and sent in the same tick
	s.request(1, "chariot_away", [id]); s.fac.remove(s.fac.at(gap)); s.credits = 1e6; s.players[1].pos = s.terrain.at(q[4].center()); s.request(1, "chariot_buy", [q[4].id]); ok(c.list.size() == 1, "another one"); if c.list.is_empty(): return
	id = c.list[0].id; s.request(1, "chariot_orders", [id, go]); run(s, 20); ok(c.of(id).say == "No way to Shiloh", "at once: %s" % c.of(id).say)

## Two that load side by side, nearer to each other than a chariot is long, and one far away that unloads.
func test_chariot_near_stops() -> void:
	for carts in [1, 4]:
		var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
		s.request(1, "build", ["stop", Vector2i(17, 36), 1]); run(s, 1.0); var near := s.fac.at(Vector2i(17, 36)); if near == null or near.type != "stop": ok(false, "a stop beside the first"); return
		var car: Dictionary = c.of(id); var far: Factory.B = q[5]; var been := {q[4].id: 0, near.id: 0, far.id: 0}; q[4].inv = {plate = 400}; near.inv = {gear = 400}; s.request(1, "stop_set", [far.id, "Shiloh", 1, ""])
		if carts > 1: s.request(1, "chariot_orders", [id, [[far.id, 2, 1]]]); run(s, 40)   # away from the end, so that there is track behind it
		s.players[1].pos = s.terrain.at(s.ents[id].pos); for i in carts - 1: s.request(1, "chariot_cart", [id, 1])
		ok(car.carts == carts, "%d carts" % car.carts); s.request(1, "chariot_orders", [id, [[q[4].id, 2, 3], [near.id, 2, 3], [far.id, 1, 1]]]); var was := false; var word := {}
		for i in 4000:
			run(s, 0.1); if car.there and not was: been[car.orders[car.at][0]] += 1
			was = car.there; if car.say: word[car.say] = true
		ok(been.values().min() >= 3 and been.values().max() - been.values().min() <= 1, "%d carts serve all three in turn: %s" % [carts, been.values()]); ok(word.is_empty(), "and nothing is wrong on the way: %s" % [word.keys()]); ok(far.inv.get("plate", 0) > 0 and far.inv.get("gear", 0) > 0, "from both to the third: %s" % [far.inv])

## A stop that is broken and mended again is the same stop, however quick they are.
func test_stop_mended() -> void:
	for i in 10:
		var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
		s.request(1, "stop_set", [q[4].id, "Nain", 1, "plate"]); s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); s.players[1].pos = s.terrain.at(Vector2(30, 86)); for k in i + 1: s.tick()
		s.hurt_building(q[4], 1e6); s.tick(); s._mend(s.players[1]); run(s, 1.2); var b := s.fac.at(Vector2i(12, 36)); var stop: Dictionary = c.stops.get(b.id, {}) if b else {}
		ok(stop.get("name") == "Nain" and stop.mode == 1 and stop.item == "plate" and b.filter == "plate" and c.stops.size() == 2 and c.of(id).orders == [[q[5].id, 2, 5], [b.id, 2, 5]], "%d ticks in: %s %s" % [i + 1, stop, c.of(id).orders])

## Until empty: until this stop has nothing more to give, or there is no room for it.
func test_chariot_empty() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.fac.nat.give(q[4].id, Data.IDX.plate, 400); s.request(1, "stop_set", [q[5].id, "Shiloh", 1, ""]); s.request(1, "chariot_orders", [id, [[q[4].id, 1, 5], [q[5].id, 1, 5]]]); run(s, 25)
	ok(c.of(id).at == 1 and s.ents[id].pos.x > 40.0, "full carts leave: %s %s" % [c.of(id).at, c.of(id).load]); run(s, 90); ok(q[4].inv.get("plate", 0) == 0, "and come for the rest: %s" % [q[4].inv])

## Where a lamp stood there is track first, and the lamp after it. Without the one there is nothing to stand on, so it waits.
func test_lamp_mended() -> void:
	var at := Vector2i(30, 40)
	for first in ["beacon", "track"]:
		var q := crew_(["A"]); var s: Sim = q[0]; s.players[1].pos = s.terrain.at(Vector2(60, 86)); rail(s, Vector2i(26, 40), Vector2i(34, 40)); s.request(1, "build", ["beacon", at, 0]); ok(s.fac.at(at).type == "beacon", "a lamp"); s.hurt_building(s.fac.at(at), 1e4); s.hurt_building(s.fac.at(at), 1e4); ok(s.fac.at(at) == null and s.ruins.size() == 2, "both gone"); if s.ruins[0][0] != first: s.ruins.reverse()
		var steel: int = s.storage.steel; s.storage.steel = 0; s._mend(s.players[1]); ok(s.ruins.size() == 2, "%s first, no steel: %s" % [first, s.ruins]); s.storage.steel = steel; s._mend(s.players[1]); ok(s.fac.at(at) != null and s.fac.at(at).type == "beacon" and s.ruins.is_empty(), "%s first: %s" % [first, s.ruins])

func test_chariot_names() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.request(1, "stop_set", [q[5].id, "Bethel", 0, ""]); ok(c.stops[q[5].id].name == "Bethel II", "a second one: %s" % c.stops[q[5].id].name); s.request(1, "stop_set", [q[5].id, "Bethel II", 0, ""]); ok(c.stops[q[5].id].name == "Bethel II", "its own name stays"); s.request(1, "stop_set", [q[4].id, "Beersheba of the well", 0, ""]); s.request(1, "stop_set", [q[5].id, "Beersheba of the well", 0, ""]); ok(c.stops[q[4].id].name != c.stops[q[5].id].name and c.stops[q[5].id].name.length() <= 20, "a long one: %s" % c.stops[q[5].id].name)
	for x in [21, 30, 39]: s.request(1, "build", ["beacon", Vector2i(x, 40), 0])
	c.take({c = [28, 37, 46].map(func(x): return ["Jehu", 1, {}, [], 0, 0.0, Vector2i(x, 40), PackedByteArray(), 0.0]), s = {}}); var names: Array = c.list.map(func(o): return o.name);
	ok(names == ["Jehu", "Jehu II", "Jehu III", "Jehu IV"], "out of a save: %s" % [names]); if names.size() < 4: return
	s.request(1, "chariot_name", [c.list[2].id, "Jehu"]); ok(c.list[2].name == "Jehu III", "nor by asking: %s" % c.list[2].name)
	s.request(1, "chariot_name", [c.list[2].id, "{use}[b]Ahab{} "]); ok(c.list[2].name == "usebAhab", "no marks that a line on screen would read: %s" % c.list[2].name); s.request(1, "stop_set", [q[4].id, "{0}Ai", 0, ""]); ok(c.stops[q[4].id].name == "0Ai", "nor in a stop's: %s" % c.stops[q[4].id].name)

class Rest_ extends Sim:
	var m := 1.0
	func mod(_key: String) -> float: return m
## While streams rest chariots do too, and nobody complains.
func test_chariot_rest() -> void:
	var s := Rest_.new(5); s.raid_t = 1e9; var f := s.fac; for x in range(10, 50): f.add("track", Vector2i(x, 40), 0)
	var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(42, 36), 1); f.nat.give(a.id, Data.IDX.plate, 100); var c = s.parts.chariots; c.take({c = [["Jehu", 1, {}, [[a.id, 0, 0], [b.id, 1, 0]], 0, 0.0, Vector2i(14, 40), PackedByteArray(), 0.0]]}); ok(c.list.size() == 1, "one"); if c.list.is_empty(): return
	var id: int = c.list[0].id; var t := 0.0; while c.of(id).load.is_empty() and t < 30.0: s.tick(); t += 0.1
	s.m = 0.0; run(s, 1); var had: Dictionary = c.of(id).load.duplicate(); ok(had.plate < 100, "it had begun: %s" % had); run(s, 10); ok(c.of(id).load == had and c.of(id).say == "" and s.ents[id].hopper == 0.0, "nothing moves"); s.m = 1.0; run(s, 10); ok(c.of(id).load.plate == 100, "and on it goes: %s" % c.of(id).load)
	f.nat.give(a.id, Data.IDX.plate, 100); while s.ents[id].hopper < 5.0 and t < 90.0: s.tick(); t += 0.1
	s.m = 0.0; run(s, 5); var at: Vector2 = s.ents[id].pos; run(s, 5); ok(s.ents[id].hopper == 0.0 and s.ents[id].pos == at and c.of(id).say == "" and s.ents[id].state == "idle", "it stands on the way too: %s %s" % [s.ents[id].hopper, c.of(id).say]); s.m = 1.0; run(s, 2); ok(s.ents[id].hopper > 1.0, "until the day is over")

## The day of rest begins while one passes over the others, or hangs there without a place: it comes down first, then all stand. Afterwards both arrive, wherever the rest found them.
func test_chariot_sabbath() -> void:
	for room in [[28, 46, 64], [46]]: for late in [-2.0, 0.3, 1.5, 4.0]:
		var q := crew_(["A", "B"]); var s: Sim = q[0]; var f := s.fac; var c = s.parts.chariots; for x in range(10, 83): f.add("beacon" if x in room else "track", Vector2i(x, 40), 0)
		var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(78, 36), 1); run(s, 1.0); var l := []; for x in [37, 55] if room.size() == 3 else [28, 64]: ok(f.rails.put(s.next_ent, x, 40, 2), "it stands at %d" % x); l.append(c._add("Jehu" if l.is_empty() else "Joram", 2))
		l[0].load = {gear = 33}; l[1].load = {plate = 44}; l[0].orders = [[b.id, 1, 0]]; l[1].orders = [[a.id, 1, 0]]; c._sync(); for x in [a, b]: c.stops[x.id].mode = 1
		s.players[2].pos = c.seat_at(s.ents[l[0].id], 2); s.request(2, "chariot_ride", [l[0].id, 2]); s.players[1].pos = c.seat_at(s.ents[l[1].id], 2); s.request(1, "chariot_ride", [l[1].id, 2]); var fly := func() -> bool: return l.any(func(r): return c._aloft(r.id))
		var what := "%d lamps, %.1f s after it rose" % [room.size(), late]; var n := 0; while n < 1200 and not fly.call() and not (late < 0.0 and n * Data.TICK > 18.0): s.tick(); n += 1
		run(s, maxf(0.0, late)); s.parts.sabbath.begin(); n = 0; while n < 1200 and (fly.call() or l.any(func(r): return s.ents[r.id].hopper > 0.0)): s.tick(); n += 1
		ok(n * Data.TICK < 60.0, "%s: down after %.1f s of rest" % [what, n * Data.TICK]); var at := l.map(func(r): return s.ents[r.id].pos); run(s, 60.0); ok(s.resting() and l.map(func(r): return s.ents[r.id].pos) == at and not fly.call(), "%s: then all stand" % what); ok(l.all(func(r): return s.ents[r.id].state == "idle" and r.say == "") and s.held_by(l[0].id).size() == 1, "%s: without a word, and who sits stays" % what)
		s.parts.sabbath._end(true); run(s, 180.0); ok(f.nat.fetch(b.id, Data.IDX.gear, 99) == 33 and f.nat.fetch(a.id, Data.IDX.plate, 99) == 44, "%s: and both arrive" % what)
## Who sits in a cart, holds the reins or sits beside a driver may play: set down when the game begins, and back there afterwards. In a game nobody is thrown, nor climbs on.
func test_chariot_games() -> void:
	var q := line(["A", "B", "C", "D"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var g: Games = s.parts.games; var e: Sim.Ent = s.ents[id]; var h := s.spawn("harvester", Vector2(30, 60)); h.maxhp = 1000.0; h.hp = 1000.0; s.players[3].vehicle = h.id; h.driver = 3; ok(s.hold(s.players[4], h.id, 0), "beside the driver"); s.raid_t = 1e9
	for what in ["race", "derby", "hide"]:
		if not s.resting(): s.parts.sabbath.begin()
		s.parts.sabbath.time_left = 290.0
		s.players[1].pos = s.terrain.at(e.pos); s.players[2].pos = s.terrain.at(e.pos); s.request(1, "chariot_ride", [id, 8]); s.request(2, "chariot_ride", [id, 1]); ok(s.held_by(id).size() == 2, "%s: two aboard" % what)
		s.request(1, "game_call", [what]); ok(g.phase == "call" and s.players[1].on == id, "%s: called from the reins, who stays there until it begins" % what); s.request(2, "game_join", []); s.request(4, "game_join", []); g.time_left = 0.01; s.tick()
		ok(g.who.keys() == [1, 2, 4] and [1, 2, 4].all(func(k): return s.players[k].on == 0), "%s: set down, all three play: %s" % [what, g.who.keys()]); run(s, 1.0); ok(not c.of(id).reins, "%s: nobody has its reins" % what)
		var p: Sim.P = s.players[2]; var was := p.pos; p.pos = s.terrain.at(e.pos); var v := p.vehicle; var w := p.worm; p.vehicle = 0; p.worm = 0; s.request(2, "chariot_ride", [id, 0]); ok(p.on == 0, "%s: nobody climbs on" % what)
		q[1].clear(); e.hopper = 9.0; c._thrown.clear(); c._run_over(p, c.of(id), e); ok(c._thrown.is_empty() and toasts_(q[1]).is_empty(), "%s: nor is thrown" % what); e.hopper = 0.0; p.vehicle = v; p.worm = w; p.pos = was
		g._over([]); var far := [1, 2].map(func(k): return s.players[k].p2().distance_to(e.pos)); ok(far.max() < 14.0 and [1, 2, 4].all(func(k): return s.players[k].on == 0 and s.players[k].vehicle == 0 and s.players[k].worm == 0), "%s: back beside it: %s m" % [what, far]); ok(s.players[4].p2().distance_to(h.pos) < 14.0, "%s: and beside the harvester" % what); ok(s.hold(s.players[4], h.id, 0), "again")
	s.players[2].pos = s.terrain.at(e.pos); e.hopper = 9.0; c._run_over(s.players[2], c.of(id), e); ok(c._thrown.has(2), "out of a game one is thrown as ever")

## A tablet leaves track, lamps and stops out: the price of a tile hangs on where it lies, a lamp stands on track, and a stop has a name.
func test_chariot_tablets() -> void:
	var q := line(); var s: Sim = q[0]; var said: Array = q[1]; var id: int = q[3]; var t = s.parts.tablets; var a: Sim.P = s.players[1]; s.fac.add("crate", Vector2i(17, 42), 0); s.request(1, "build", ["beacon", Vector2i(30, 40), 0]); said.clear()
	s.request(1, "carve", ["Yard", Rect2i(12, 36, 20, 8)]); ok(t.list.size() == 1 and t.list[0].n == 1, "only the chest: %s" % [t.heads()]); ok(said.any(func(x): return "were left out" in str(x)), "and a word about the track: %s" % [said]); said.clear(); s.request(1, "carve", ["Way", Rect2i(20, 40, 5, 1)]); ok(t.list.size() == 1 and "Golden tracks cannot be carved" in str(said), "track alone is refused: %s" % [said]); said.clear(); var n: int = s.fac.count.track; a.pos = s.terrain.at(Vector2(60, 76)); s.request(1, "tablet_lay", [1, Vector2i(20, 34), 0]); run(s, 0.3)
	ok(s.fac.count.track == n and s.fac.count.beacon == 1 and s.fac.count.crate == 1 and s.fac.at(Vector2i(25, 40)).type == "track", "laid over the track it leaves the track alone"); s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5]]]); run(s, 25); ok(s.ents[id].pos.x > 80.0, "and the chariot runs")

## The quick copy for saves holds the same as asking every building.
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
	var a := Sim.new(3, 2); var d := a.to_save(); d.format = 1; d.crew = 1; var b := Sim.from_save(d)
	ok(b.crew == 2 and is_equal_approx(b.reserve_total(), Data.RESERVE * 1.75), "a small crew from 0.1.0 keeps its planet")
	ok(Sim.from_save(Sim.new(3, 1).to_save()).crew == 1, "a new group stays a group")
## What a feature is to the sim: it counts what it gets.
class Probe_ extends Part:
	var asked := []; var ticks := 0; var seconds := 0; var came := []; var gone := []; var told := []; var seen := true; var kept := {}
	func request(p: Sim.P, act: String, a: Array) -> bool: seen = seen and s.players.get(p.peer) == p; asked.append([act, a]); return act == "poke"
	func tick(_dt: float) -> void: ticks += 1
	func second() -> void: seconds += 1
	func joined(p: Sim.P) -> void: seen = seen and s.players.get(p.peer) == p; came.append(p.name)
	func left(p: Sim.P) -> void: seen = seen and s.players.get(p.peer) == p; gone.append(p.name)
	func heard(what: String, who: String, data: Array) -> void: told.append([what, who, data])
	func state() -> Dictionary: return {n = asked.size()} if asked else {}
	func hello(p: Sim.P) -> Dictionary: seen = seen and s.players.get(p.peer) == p; return {all = 2}
	func keep() -> Dictionary: return kept
	func take(d: Dictionary) -> void: kept = d
func test_parts() -> void:
	var s := sim(); var t := Probe_.new(); s.add_part("probe", t); s.raid_t = 1e9; s.join(1, "A"); ok(not s.slow_state().parts.has("probe"), "nothing to say: left out"); s.request(1, "poke", [7]); run(s, 2.0)
	ok(t.s == s and t.id == "probe", "it knows its world and its name"); ok(t.asked == [["poke", [7]]], "an unknown action goes to the parts"); ok(t.ticks == 20, "every tick"); s.tick(); ok(t.seconds == 2, "every second")   # ten times 0.1 is a hair under 1
	ok(t.came == ["A"], "joined")
	s.request(1, "build", ["belt1", Vector2i(12, 12), 0]); ok(["built", "A", ["belt1"]] in t.told, "building is a happening"); ok(t.asked.size() == 1, "what the sim knows is not asked twice")
	ok(s.slow_state().parts.probe == {n = 1}, "its state"); ok(s.welcome(1).parts.probe == {all = 2}, "its hello"); ok(s.welcome().parts.is_empty(), "nobody to greet")
	var u := Probe_.new(); s.add_part("second", u); s.request(1, "poke", []); s.request(1, "prod", []); ok(t.asked.size() == 3 and u.asked == [["prod", []]], "the first that knows it answers"); s.request(9, "poke", []); ok(t.asked.size() == 3, "strangers are not heard")
	s.leave(1); ok(t.gone == ["A"], "left"); ok(t.seen, "it never sees anybody who is not there")
## A part that only changes how the world runs, see Sim.mod.
class Mods_ extends Part:
	var m := {}
	func mod(key: String) -> float: return m.get(key, 1.0)
func test_mods() -> void:
	var s := sim(); var t := Mods_.new(); var u := Mods_.new(); s.add_part("ma", t); s.add_part("mb", u); s.raid_t = 1e9; s.join(1, "A")
	var f := s.faith_boost(); var c := s.hub_cap(); var d := s.depth("plate"); var r := s.tech_cost("refining"); ok(s.slow_state().mods == {}, "nothing changed, nothing sent")
	t.m = {machines = 0.5, stores = 1.2, market = 1.08, research = 0.95, build_cost = 1.5}; u.m = {machines = 0.5}; s.mods_changed()
	ok(is_equal_approx(s.faith_boost(), f * 0.25), "parts multiply"); ok(is_equal_approx(s._cap, c * 1.2), "stores follow at once")
	ok(is_equal_approx(s.depth("plate"), d * 1.08) and is_equal_approx(s.tech_cost("refining"), r * 0.95), "market and research")
	ok(s.slow_state().mods == {machines = 0.25, stores = 1.2, market = 1.08, research = 0.95, build_cost = 1.5}, "only what is not one is sent")
	ok(Data.scaled({plate = 5}, 1.5) == {plate = 8} and Data.scaled({plate = 5}, 0.5) == {plate = 5}, "dearer rounds up, never cheaper")
	t.m = {}; s.tick(); ok(is_equal_approx(s.faith_boost(), f * 0.5), "asked anew every tick"); s.mods_changed(); ok(is_equal_approx(s._cap, c), "and the stores shrink again")
	var had: float = s.storage.gear; s.mods_changed(); s._cap = 5.0; s.mods_changed(); ok(s._cap == 5.0 and s.storage.gear == had, "stores are only counted anew when they change")
## What each key does, against the same world without it.
func test_mods_work() -> void:
	var make := func(m: Dictionary) -> Sim:
		var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.join(1, "A"); var t := Mods_.new(); t.m = m; s.add_part("ma", t); return s
	var plates := func(m: Dictionary) -> int:
		var s: Sim = make.call(m); var b := s.fac.add("smelter", Vector2i(10, 10), 0); s.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 500}; s.fac.add("belt3", Vector2i(12, 10), 0); s.fac.add("crate", Vector2i(13, 10), 0); s.fac.load_made({}); run(s, 60.0); return s.fac.made.get("plate", 0)
	var full: int = plates.call({}); ok(full > 25 and absi(plates.call({machines = 0.5}) * 2 - full) <= 2, "a fire at half speed makes half of %d" % full); ok(plates.call({streams = 0.0}) == 0, "streams stand still")
	var spire := func(m: Dictionary) -> float:
		var s: Sim = make.call(m); s.techs.erase("deep_drill"); var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); s.fac.add("derrick", Vector2i(floori(c.x * 0.5), floori(c.y * 0.5)), 0); s.fac.add("belt3", Vector2i(floori(c.x * 0.5) + 2, floori(c.y * 0.5)), 0); s.fac.add("crate", Vector2i(floori(c.x * 0.5) + 3, floori(c.y * 0.5)), 0); s.fac.add("generator", Vector2i(20, -20), 0).inv = {fuel = 20}; run(s, 60.0); return s.spice.extracted
	var dug: float = spire.call({}); ok(dug > 20.0 and absf(spire.call({machines = 0.5}) / dug - 1.0) < 0.02 and absf(spire.call({digging = 2.0}) / dug - 2.0) < 0.04, "a spire digs, it does not craft: %.1f" % dug); ok(absf(spire.call({harvesters = 0.5}) / dug - 1.0) < 0.02, "nor is it a harvester")
	var hop := func(m: Dictionary, sub := "") -> float:
		var s: Sim = make.call(m); s.threat = -1e6; var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); var h := s.spawn("harvester", c, sub); h.maxhp = 1e4; h.hp = 1e4; h.quiet = 1e9; h.dig = true; h.driver = 1; run(s, 5.0); return h.hopper
	for sub in ["", "leviathan"]: var n: float = hop.call({}, sub); ok(n > 1.0 and absf(hop.call({harvesters = 0.667}, sub) / n - 0.667) < 0.01 and absf(hop.call({digging = 1.5}, sub) / n - 1.5) < 0.015 and hop.call({harvesters = 0.0}, sub) == 0.0, "harvester %s fills by %.1f" % [sub, n])
	var quiet := func(m: Dictionary) -> float: var s: Sim = make.call(m); var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); var h := s.spawn("harvester", c, "behemoth"); h.maxhp = 1e4; h.hp = 1e4; h.quiet = 1000.0; h.dig = true; h.driver = 1; run(s, 5.0); return 1000.0 - h.quiet
	ok(quiet.call({}) > 4.0 and absf(quiet.call({serpent_ears = 2.0}) / quiet.call({}) - 2.0) < 0.01, "an old serpent hears twice as well, too")
	var threat := func(m: Dictionary) -> float: var s: Sim = make.call(m); s.players[1].pos = s.terrain.at(Vector2.ZERO); s.fac.add("thumper", Vector2i(Data.erg_center(0) * 0.5), 0).timer = 100.0; run(s, 10.05); return s.threat
	var th: float = threat.call({}); ok(th > 1.0 and absf(threat.call({serpent_ears = 2.0}) / th - 2.0) < 0.01 and threat.call({serpents = 0.0}) == 0.0, "serpents hear: %.2f" % th)
	var s: Sim = make.call({raids = 0.0, serpents = 0.0, contracts = 0.0, thirst = 0.0}); s.level = 8; s.raid_t = 500.0; s.rogue_t = 500.0; s.contract_t = 500.0; s.contracts = [{house = 0, item = "plate", n = 5, pay = 5.0, left = 500.0, on = true}]; s.threat = 100.0; s.worm_cd = 0.0; s.clock = 0.5
	var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Data.erg_center(0)); p.moving = true; p.run = true; s.storm = 1.0; s.storming = true; s.storm_t = 4.0; run(s, 10.05); ok(s.raid_t == 500.0 and s.rogue_t == 500.0 and s.contract_t == 500.0 and s.contracts[0].left == 500.0 and p.water == 100.0, "clocks and water stand still"); ok(s.count_ents("worm") == 0, "and no serpent begins, however loud it was")
	s.parts.ma.m = {}; run(s, 10.05); ok(s.raid_t < 500.0 and s.rogue_t < 500.0 and s.contract_t < 500.0 and s.contracts[0].left < 500.0 and p.water < 100.0, "and go on")
	var shot := func(m: Dictionary, far: float) -> float: var q: Sim = make.call(m); var b := q.fac.add("turret", Vector2i(20, 20), 0); var e := q.spawn("enemy", b.center() + Vector2(b.def.range * far, 0), "raider"); e.maxhp = 1e4; e.hp = 1e4; q._towers(); return 1e4 - e.hp
	ok(shot.call({}, 0.6) > 0.0 and is_equal_approx(shot.call({strike = 1.15}, 0.6), shot.call({}, 0.6) * 1.15), "eyes strike harder"); ok(shot.call({sight = 0.5}, 0.6) == 0.0 and shot.call({sight = 0.5}, 0.4) > 0.0, "or see less far")
	var guard := func(m: Dictionary) -> float: var q: Sim = make.call(m); var b := q.fac.add("barracks", Vector2i(20, 20), 0); var g := q.spawn("guard", b.center()); g.home = b.id; var e := q.spawn("enemy", b.center() + Vector2(1, 0), "raider"); e.maxhp = 1e4; e.hp = 1e4; q._guard(g, 0.1); return 1e4 - e.hp
	ok(guard.call({}) > 0.0 and is_equal_approx(guard.call({strike = 1.15}), guard.call({}) * 1.15), "and so do watchmen")
	var bow := func(m: Dictionary) -> float: var q: Sim = make.call(m); var b := q.fac.add("harpoon", Vector2i(20, 20), 0); var e := q.spawn("worm", b.center() + Vector2(9, 0)); e.state = "circle"; e.maxhp = 1e4; e.hp = 1e4; q._towers(); return 1e4 - e.hp
	ok(bow.call({}) > 0.0 and is_equal_approx(bow.call({strike = 1.15}), bow.call({}) * 1.15), "and great bows")
	var grown := func(m: Dictionary) -> float: var q: Sim = make.call(m); var c := SpiceField.center(q.spice.seek(Data.erg_center(0), [])); q.spice.take(c, 1e9, 0.0); run(q, 40.05); return q.spice.amount_at(c)
	ok(absf(grown.call({regrow = 1.15}) / grown.call({}) - 1.15) < 0.01, "manna falls faster"); var sun: Sim = make.call({sun = 0.25}); sun.clock = 0.5; ok(is_equal_approx(sun.sunlight(), 0.25), "less light")
func test_mods_people() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var t := Mods_.new(); s.add_part("ma", t); var p := s.join(1, "A"); var said := []; var got := []; s.emit = func(m, d, to = 0): (said if m == "toast" else got).append([d[0], to] if m == "toast" else [m, d, to])
	s.request(1, "shield", [true]); run(s, 1.0); ok(p.shield and p.shield_hp > 0.0, "a halo"); t.m = {halo = 0.0}; s.mods_changed(); s.tick(); ok(not p.shield and p.shield_hp == 0.0, "gone within a tick"); said.clear(); s.request(1, "shield", [true]); ok(not p.shield and said == [["No halo works now", 1]], "and none again: %s" % [said])
	said.clear(); s.request(1, "shield", [false]); ok(said.is_empty(), "putting it out is no question"); t.m = {}; s.mods_changed(); s.request(1, "shield", [true]); s.tick(); ok(p.shield, "until it works again"); s.request(1, "shield", [false])
	var e := s.spawn("thopter", Vector2(30, 30)); e.hp = 200; e.maxhp = 200; e.y = s.terrain.height(30, 30); e.state = "idle"; p.pos = s.terrain.at(Vector2(33, 30)); t.m = {flight = 0.0}; s.mods_changed(); got.clear(); said.clear(); s.request(1, "enter", [e.id])
	ok(p.vehicle == 0 and e.driver == 0 and got == [["drive", [0, Vector2.ZERO, 0.0, e.id], 1]] and said == [["Nobody can fly now", 1]], "nobody climbs in: %s %s" % [got, said]); var h := s.spawn("harvester", Vector2(36, 30)); h.hp = 9; h.maxhp = 9; s.request(1, "enter", [h.id]); ok(p.vehicle == h.id, "wheels on the ground still turn"); s.request(1, "exit", []); s.ents.erase(h.id)
	t.m = {}; s.mods_changed(); s.request(1, "enter", [e.id]); ok(p.vehicle == e.id, "in the air"); e.y = s.terrain.height(30, 30) + 30.0; run(s, 2.0); t.m = {flight = 0.0}; s.mods_changed(); said.clear(); got.clear(); var hp := p.hp
	run(s, 15.0); ok(p.vehicle == e.id and said.size() == 1 and said[0] == ["The wings fold in 20 seconds. Come down", 1], "told once, with time to land: %s" % [said]); run(s, 6.05); ok(p.vehicle == 0 and e.driver == 0 and e.state == "land" and ["drive", [0, Vector2.ZERO, 0.0, e.id], 1] in got, "then out")
	run(s, 39.0); ok(e.state == "idle" and absf(e.y - s.terrain.height(e.pos.x, e.pos.y)) < 0.1 and p.hp == hp and p.dead == 0.0, "it stands on the ground and nobody is hurt: %s, %.1f" % [e.state, e.y])
	var roof := s.fac.add("smelter", Vector2i(20, 25), 0); t.m = {}; s.mods_changed(); p.pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); e.pos = roof.center(); e.y += 30.0; t.m = {flight = 0.0}; s.mods_changed(); run(s, 10.0); t.m = {}; s.mods_changed(); run(s, 1.0); t.m = {flight = 0.0}; s.mods_changed(); run(s, 15.0); ok(p.vehicle == e.id, "a new ban is a new 20 seconds"); run(s, 50.0); ok(p.vehicle == 0 and e.state == "idle" and s._tile(e.pos) == null, "never down into a building")
	t.m = {}; s.mods_changed(); s.request(1, "enter", [e.id]); p.pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); t.m = {flight = 0.0}; s.mods_changed(); run(s, 5.0); s.request(1, "exit", []); run(s, 1.0); ok(s._fold.is_empty(), "whoever got out in time is not waited for")
	t.m = {build_cost = 1.5}; s.mods_changed(); p.pos = s.terrain.at(Vector2(24, 24)); var cost: Dictionary = Data.BUILDINGS.smelter.cost; var had: Dictionary = s.storage.duplicate(); s.request(1, "build", ["smelter", Vector2i(12, 12), 0]); var b := s.fac.at(Vector2i(12, 12)); ok(b != null, "built")
	for k in cost: ok(had[k] - s.storage[k] == ceili(1.5 * cost[k]), "dearer by half: %s" % k)
	had = s.storage.duplicate(); s.request(1, "remove", [b.id]); for k in cost: ok(s.storage[k] - had[k] == cost[k], "and pays back its price")
	var kit := s.fac.kit_cost(Vector2i(16, 8), 0); had = s.storage.duplicate(); s.request(1, "build", ["room", Vector2i(16, 8), 0]); ok(s.fac.shell.size() == 30, "a whole room: %d" % s.fac.shell.size()); for k in kit: ok(had[k] - s.storage[k] == ceili(1.5 * kit[k]) and s.fac.kit_cost(Vector2i(16, 8), 0).is_empty(), "paid for as one: %d %s" % [had[k] - s.storage[k], k])
	s.storage.plate = cost.plate; s.request(1, "build", ["smelter", Vector2i(12, 12), 0]); ok(s.fac.at(Vector2i(12, 12)) == null, "the old price is not enough")
## A crew of n on the morning of a day, a moment before first light, with nothing else going on. `said`: every message.
func morning(n: int, day := 7, said := []) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in n: var p := s.join(i + 1, char(65 + i)); p.pos = s.terrain.at(Vector2(24 + i * 3, 24))
	s.days = day - 1; s.clock = 0.2699; return s
func say_(s: Sim, key: String, words: Array) -> void: for i in words.size(): if words[i] >= 0: s.request(i + 1, "vote", [key, words[i]])
func open_(s: Sim, key: String) -> bool: return s.parts.votes.of(key) != null
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
## Every seventh day one question, to whoever is there, and only if the time is quiet.
func test_sabbath_question() -> void:
	for d in [6, 7, 8, 14]:
		var s := sim(); s.raid_t = 1e9; s.join(1, "A"); s.join(2, "B"); s.days = d - 1; s.clock = 0.2699; run(s, 3.0); ok((s.parts.votes.now() != null) == (d % 7 == 0), "day %d" % d)
	for q in [[[0, 1], false], [[0, -1], true], [[-1, -1], false], [[1, 1], false], [[0, 0], true], [[0], true], [[1], false]]:   # what each says: 0 yes, 1 no, -1 nothing
		var s := morning(q[0].size()); run(s, 3.0); ok(s.parts.votes.now().question == "The seventh day. Let the machines rest 5\u00a0minutes, and run 8\u00a0% faster for a week?" and s.parts.votes.now().options == ["Yes", "No"] and s.parts.sabbath.phase == "ask", "asked"); say_(s, "sabbath", q[0]); run(s, 0.3)
		ok(s.resting() == (q[1] and not -1 in q[0]), "at once when all have spoken: %s" % [q]); run(s, 60.0); ok(s.resting() == q[1], "%s: %s" % [q[0], s.resting()]); if q[1]: continue
		run(s, 20.0); ok(not open_(s, "sabbath") and s.parts.sabbath.phase == "" and s.parts.sabbath.asked == 7, "answered once, not asked again that day"); s.days = 13; s.clock = 0.2699; run(s, 3.0); ok(open_(s, "sabbath"), "but on the next seventh")
	var s := morning(2); s.clock = 0.76; run(s, 3.0); ok(not open_(s, "sabbath"), "not after dusk"); s.clock = 0.6; run(s, 3.0); ok(open_(s, "sabbath"), "late is not too late")
	s = morning(2); s.start_raid(0); run(s, 5.0); ok(not open_(s, "sabbath"), "nobody asks during a raid"); s._end_raid(true); run(s, 2.0); ok(open_(s, "sabbath"), "but after it")
	s.start_raid(0); ok(not open_(s, "sabbath") and s.parts.sabbath.phase == "", "a raid takes the question back"); s._end_raid(true); run(s, 2.0); ok(open_(s, "sabbath"), "it comes again")
	var t := again_(s); ok(not t.resting() and t.parts.sabbath.phase == "", "it is not saved"); t.join(1, "A"); run(t, 3.0); ok(open_(t, "sabbath"), "a question that was open when the world was saved is asked again")
	s = morning(2); run(s, 3.0); say_(s, "sabbath", [0]); s.leave(1); ok(open_(s, "sabbath"), "one of them left"); s.leave(2); ok(not open_(s, "sabbath"), "both did"); run(s, 3.0); ok(s.parts.sabbath.asked == 0, "that is no answer"); s.join(3, "C"); run(s, 3.0); ok(open_(s, "sabbath") and s.parts.votes.now().voters == [3], "asked again when somebody comes")
	s.join(4, "D"); s.leave(3); run(s, 2.0); ok(open_(s, "sabbath") and s.parts.votes.now().voters == [4], "who came during the question is asked when all it was put to have left")
	s = morning(2); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 20.0, func(_r, _v): pass); run(s, 3.0); ok(s.parts.votes.now().question == "?" and s.parts.sabbath.phase == "ask", "it waits for its turn"); run(s, 26.0); ok(s.parts.votes.now().question.begins_with("The seventh"), "and gets it")
## A works of fires, a harvester at work and every clock running. Nothing of it moves until the rest is over, then all of it goes on where it stood.
func test_rest() -> void:
	var said := []; var s := morning(2, 7, said); s.level = 8; var b := s.fac.add("smelter", Vector2i(10, 10), 0); s.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 5000}; s.fac.add("belt3", Vector2i(12, 10), 0); s.fac.add("seller", Vector2i(13, 10), 0)
	var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); var h := s.spawn("harvester", c); h.maxhp = 1e4; h.hp = 1e4; h.dig = true; h.driver = 9; var o := s.spawn("harvester", c + Vector2(30, 0)); o.maxhp = 1e4; o.hp = 1e4; o.auto = true; o.state = "seek"
	var big := s.spawn("harvester", c + Vector2(-40, 0), "behemoth"); big.maxhp = 1e4; big.hp = 1e4; big.auto = true; big.state = "seek"; big.quiet = 1e9; s.spawn("airlifter", s.home() + Vector2(0, 60)).state = "idle"
	var a: Sim.P = s.players[1]; a.pos = s.terrain.at(c + Vector2(0, 40)); a.moving = true; a.run = true; s.parts.fruit.curses = {thorns = 700.0}; s.parts.fruit.eaten = {fruitfulness = 1}; s.parts.scapegoat.goat = "B"; s.parts.scapegoat.time_left = 900.0; s.worm_cd = 1e9
	s.raid_t = 500.0; s.rogue_t = 500.0; s.storm_t = 200.0; s.contract_t = 100.0; s.contracts = [{house = 0, item = "plate", n = 5, pay = 5.0, left = 100.0, on = true}]; var horn := s.fac.add("thumper", Vector2i(c * 0.5) + Vector2i(8, 8), 0); horn.timer = 100.0; run(s, 3.0); ok(s.active_ids().size() >= 2 and h.t > 0.0, "all at work: %d" % s.active_ids().size())
	say_(s, "sabbath", [0, 0]); run(s, 0.2); ok(s.resting() and is_equal_approx(s.parts.sabbath.time_left, 299.8), "they rest: %.2f" % s.parts.sabbath.time_left); s.threat = 40.0; a.water = 50.0; a.parched = 1; h.hopper = 50.0
	var clocks := func() -> Array: return [s.fac.made.get("plate", 0), h.hopper, o.hopper, o.pos, big.pos, big.hopper, s.raid_t, s.rogue_t, s.storm_t, s.contract_t, s.contracts[0].left, s.threat, a.water, horn.timer, s.parts.fruit.curses.thorns, s.parts.scapegoat.time_left, s.spice.extracted]
	var was: Array = clocks.call(); ok(s.mod("machines") == 1.03, "no curse acts, a gift does: %s" % s.mod("machines")); ok(s.slow_state().parts.sabbath == {rest = s.parts.sabbath.time_left}, "everybody knows")
	said.clear(); s.request(1, "thump", [horn.id]); ok(horn.timer == was[13] and said == [["toast", ["Not today. The serpent resteth also", "info"], 1]], "no horn is sounded: %s" % [said]); said.clear()
	var quiet := true; for i in 298: run(s, 1.0); quiet = quiet and s.active_ids().is_empty() and s.raid.is_empty() and s.count_ents("worm") == 0
	ok(s.resting() and clocks.call() == was, "all as it was: %s, %s" % [was, clocks.call()]); ok(quiet, "nothing hums, nobody comes"); ok(h.t == 0.0, "no drum turns"); ok(told_(said, "toast").is_empty(), "and nothing is said: %s" % [told_(said, "toast")]); var p := Probe_.new(); s.add_part("probe", p); var ended := [0]; s.parts.sabbath.on_end.append(func(): ended[0] += 1)
	run(s, 2.0); ok(not s.resting() and str(p.told) == str([["rested", "", []]]) and ended == [1], "over: %s" % [p.told]); run(s, 20.0); var now: Array = clocks.call()
	for i in was.size(): ok(str(now[i]) != str(was[i]), "%d goes on" % i)
	ok(s.active_ids().size() >= 2 and is_equal_approx(s.mod("machines"), 0.75 * 1.03 * Data.SABBATH.bless), "thorns act again, and the blessing")
	# working on
	s = morning(2); s.request(1, "work_on", []); ok(not open_(s, "work_on"), "nobody rests"); s.parts.sabbath.begin(); s.add_part("probe", Probe_.new()); ended = [0]; s.parts.sabbath.on_end.append(func(): ended[0] += 1); run(s, 100.0); s.request(1, "work_on", []); s.request(2, "work_on", []); ok(s.parts.votes.now().question.begins_with("Work on, "), "asked"); say_(s, "work_on", [0, 1]); run(s, 0.3); ok(s.resting(), "one against one: they rest on"); run(s, 7.0); s.request(1, "work_on", []); say_(s, "work_on", [0]); run(s, 61.0); ok(s.resting() and not open_(s, "work_on"), "silence is no")
	run(s, 7.0); s.request(2, "work_on", []); say_(s, "work_on", [0, 0]); run(s, 0.3); ok(not s.resting() and not s.parts.sabbath.blessed() and s.parts.probe.told.is_empty() and ended == [1], "both want to: no blessing, nothing to tell"); run(s, 5.0); ok(s.parts.sabbath.phase == "" and not open_(s, "sabbath") and not s.slow_state().parts.has("sabbath"), "nor another question")
	s = morning(1); s.parts.sabbath.begin(); run(s, 280.0); s.request(1, "work_on", []); ok(open_(s, "work_on"), "20 s are enough to ask"); run(s, 21.0); ok(not open_(s, "work_on") and s.parts.sabbath.blessed(), "the end of the rest takes the question back"); s = morning(1); s.parts.sabbath.begin(); run(s, 286.0); s.request(1, "work_on", []); ok(not open_(s, "work_on"), "14 are not")
	# saved in the middle
	s = morning(1); s.parts.sabbath.begin(); run(s, 180.05); var t := again_(s); ok(t.resting() and absf(t.parts.sabbath.time_left - 120.0) < 0.11 and t.active_ids().is_empty(), "%.1f s left" % t.parts.sabbath.time_left); t.join(1, "A"); run(t, 119.0); ok(t.resting(), "it goes on"); run(t, 2.0); ok(not t.resting() and t.parts.sabbath.blessed() and t.parts.sabbath.till == 14, "to its end")
	for bad in [{}, {phase = 7, left = "x", asked = [], till = NAN}, {phase = "rest", left = NAN}, {phase = "rest", left = -5.0}, {phase = "rest", left = 9e9, till = 9999999, asked = 14}, {phase = "ask"}]: t.parts.sabbath.take(bad); ok(t.parts.sabbath.phase == ("rest" if bad.has("till") and bad.has("left") and bad.phase is String else "") and t.parts.sabbath.time_left <= 300.0 and t.parts.sabbath.till == 0 and t.parts.sabbath.asked == 0, "it bears %s" % [bad])
	ok(sim().parts.sabbath.keep() == {}, "nothing to keep")
## What is under way when the rest begins comes to its end first, and nothing is lost because of it.
func test_rest_under_way() -> void:
	var s := morning(1); var c := Data.erg_center(0); s.threat = -1e6; var h := s.spawn("harvester", c); h.maxhp = 1000.0; h.hp = 1000.0; h.auto = true; h.state = "dig"; h.target = c; s.parts.sabbath.begin(); var w := s.spawn_worm(c); var ran := false
	for i in 1500: s.tick(); ran = ran or h.state == "away"
	ok(ran and s.ents.has(h.id) and h.hp == 1000.0 and s.terrain.is_rock(h.pos.x, h.pos.y), "a harvester still runs from the serpent that was on its way: %s" % h.state); ok(not s.ents.has(w.id), "which goes home"); var at := h.pos; run(s, 20.0); ok(h.pos == at and s.resting(), "then it rests, too")
	s = morning(1); var g := s.spawn("harvester", c, "behemoth"); g.maxhp = 1000.0; g.hp = 1000.0; g.auto = true; g.state = "home"; g.hopper = 500.0; s.spawn("airlifter", s.home() + Vector2(0, 60)).state = "idle"; g.lift = 0.6; g.span = 20.0; g.from = c; g.to = s._yard(Data.GIANTS.behemoth); s.parts.sabbath.begin(); run(s, 20.0); ok(g.lift == 0.0 and g.pos.distance_to(g.to) < 1.0 and g.hopper == 500.0, "what hangs under the cherub is set down, and not unloaded")
	s = morning(1); var call := s.spawn("harvester", c, "leviathan"); call.maxhp = 1000.0; call.hp = 1000.0; s.spawn("airlifter", s.home() + Vector2(0, 60)).state = "idle"; call.call = 5.0; call.to = s._yard(Data.GIANTS.leviathan); s.parts.sabbath.begin(); run(s, 60.0); ok(call.call == 0.0 and call.lift == 0.0 and call.pos.distance_to(call.to) < 1.0, "a cherub that was called still comes")
	s = morning(1); var out := s.spawn("harvester", Vector2(30, 30)); out.state = "out"; out.to = Vector2(50, 30); s.parts.sabbath.begin(); run(s, 10.0); ok(out.state == "idle", "nothing stands in the gate of the ark for five minutes")
	# bells: theirs go home, and none is called
	s = morning(1); s.players[1].pos = s.terrain.at(c); s.players[1].moving = true; s.parts.bells.worn[1] = {by = "", t = 0.0, knelt = 0.0, stood = false}; s.parts.bells.call_ = 88.0; var bell := s.spawn_worm(c, false, true, "", "", 1); s.parts.sabbath.begin(); run(s, 10.0); ok(not s.ents.has(bell.id), "the serpent that bells called turns away"); run(s, 100.0); ok(s.count_ents("worm") == 0 and s.parts.bells.call_ == 88.0, "and bells call none")
	# a horn that is planted meanwhile
	var word := []; s = morning(1, 7, word); s.techs.thumpers = true; s.storage.plate = 90; s.storage.gear = 90; var field := Data.erg_center(0); s.players[1].pos = s.terrain.at(field); s.parts.sabbath.begin(); word.clear(); s.request(1, "build", ["thumper", Vector2i(field * 0.5), 0]); var by: Factory.B = s.fac.of("thumper")[0]
	ok(by.timer == 0.0 and told_(word, "toast") == [["toast", ["Not today. The serpent resteth also", "info"], 1]], "it stays silent: %.0f, %s" % [by.timer, word]); s.parts.sabbath._end(true); s.request(1, "build", ["thumper", Vector2i(field * 0.5) + Vector2i(6, 0), 0]); ok(s.fac.of("thumper")[1].timer == Data.DRUM_TIME, "on any other day it sounds")
	# a pit that is hungry says so once, and nobody is blamed for fires that rest
	var said := []; s = morning(1, 7, said); var pen := s.fac.add("worm_pen", Vector2i(12, 12), 0); s.fac.nat.set_mstate(pen.id, PackedFloat32Array([0, 0, 0, Data.PEN.warn + 0.5, 0])); s.parts.sabbath.begin(); said.clear(); run(s, 30.0); ok(told_(said, "toast").size() <= 1 and s.fac.all.has(pen.id), "%d warnings" % told_(said, "toast").size())
	s = morning(1); s.parts.chronicles._cuts = [[s.time, "A", 20]]; s.parts.sabbath.begin(); run(s, 30.0); ok(not s.parts.chronicles._log.has(["starved", "A"]), "who took a stream away before is not blamed for the rest")
	# the last rank brings a raid and a serpent, so it waits
	s = morning(1); s.level = 14; s.spice.nat.extracted = s.spice.reserve; s.parts.sabbath.begin(); run(s, 5.0); ok(s.level == 14 and s.raid.is_empty(), "the last rank waits"); s.parts.sabbath.time_left = 1.0; run(s, 3.0); ok(s.level >= 15 and not s.raid.is_empty(), "until after it")
	s = morning(1); s.players[1].water = 0.0; s.players[1].hp = 90.0; s.players[1].pos = s.terrain.at(c); s.parts.sabbath.begin(); run(s, 20.0); ok(s.players[1].hp == 90.0, "nobody weakens"); s.request(1, "build", ["belt1", Factory.tile(s.players[1].pos), 0]); s.clock = 0.99; s.parts.sabbath.time_left = 30.0; run(s, 31.0); ok(s.day() == 8 and s.parts.sabbath.till == 14 and s.parts.sabbath.next_day() == 14, "a rest that ends after midnight is blessed until the same day")
## For 300 seconds of rest: machines 8 % faster until first light of the next seventh day.
func test_blessing() -> void:
	var made := func(blessed: bool) -> int:
		var s := morning(1, 8); s.techs.erase("mk3"); for i in 5: var b := s.fac.add("smelter", Vector2i(10, 10 + i * 3), 0); s.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 20000}; s.fac.add("belt3", Vector2i(12, 10 + i * 3), 0); s.fac.add("seller", Vector2i(13, 10 + i * 3), 0)
		if blessed: s.parts.sabbath.till = 14
		run(s, 1200.0); return s.fac.made.get("plate", 0)
	var plain: int = made.call(false); var more: int = made.call(true); ok(plain > 1000 and absf(float(more) / plain - Data.SABBATH.bless) < 0.01, "%d plates, blessed %d: %.3f" % [plain, more, float(more) / maxi(plain, 1)])
	var s := morning(1); s.parts.sabbath.begin(); run(s, 301.0); var sab: Sabbath = s.parts.sabbath; ok(sab.till == 14 and sab.blessed() and s.slow_state().parts.sabbath == {days = 7} and s.slow_state().mods == {machines = Data.SABBATH.bless}, "seven days: %s" % [s.slow_state().parts])
	var t := again_(s); ok(t.parts.sabbath.blessed() and t.parts.sabbath.asked == 7, "kept"); for d in range(8, 14): s.days = d - 1; s.clock = 0.5; run(s, 1.1); ok(s.mod("machines") == Data.SABBATH.bless and s.slow_state().parts.sabbath.days == 14 - d, "day %d" % d)
	s.days = 13; s.clock = 0.2; run(s, 1.1); ok(sab.blessed() and s.slow_state().parts.sabbath.days == 1 and sab.next_day() == 14, "until first light"); s.clock = 0.2699; run(s, 1.1); ok(not sab.blessed() and s.mod("machines") == 1.0 and open_(s, "sabbath"), "then it ends, and they are asked again"); say_(s, "sabbath", [1]); run(s, 1.0); ok(not s.slow_state().parts.has("sabbath") and sab.next_day() == 21, "no rest, no blessing")
## A crew of n on the day of rest, as in a real game: every machine decides for its own player. Each stands somewhere else.
func seventh(n: int, said := []) -> Sim:
	var s := morning(n, 7, said); s.trust = true; for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(30 + p.peer * 4, 30))
	s.parts.sabbath.begin(); return s
## Calls a game, everybody joins, and it runs. meanwhile: what happens before it begins.
func play(s: Sim, id: String, meanwhile := func(): pass) -> Games:
	var g: Games = s.parts.games; s.request(s.players.keys()[0], "game_call", [id]); for q in s.players: s.request(q, "game_join", [])
	meanwhile.call(); run(s, Data.GAMES.soon + 0.1); ok(g.phase == "set" and g.who.size() == s.players.size(), "%s: everybody in place" % id); run(s, g.time_left + 0.1); ok(g.phase == "run", id + " runs"); return g
## Is it over with everything as it was? back: peer -> where they stood.
func over_(s: Sim, back: Dictionary, what: String) -> void:
	var g: Games = s.parts.games; ok(g.phase == "" and g.who.is_empty(), what + ": over"); ok(s.ents.values().all(func(e): return not e.sub in Data.LENT), what + ": nothing lent is left")
	for p: Sim.P in s.players.values(): ok(p.vehicle == 0 and p.worm == 0 and p.on == 0 and p.pos.distance_to(back[p.peer]) < 1.0, "%s: %s stands where they stood" % [what, p.name])
func places_(s: Sim) -> Dictionary:
	var r := {}; for p: Sim.P in s.players.values(): r[p.peer] = p.pos
	return r
func test_games() -> void:
	var s := morning(2); s.request(1, "game_call", ["race"]); ok(s.parts.games.phase == "", "only on the day of rest"); var said := []; s = seventh(2, said); var g: Games = s.parts.games; for bad in [[], [7], ["call"], ["x"]]: s.request(1, "game_call", bad); ok(g.phase == "", "no game: %s" % [bad])
	s.request(1, "game_call", ["race"]); ok(g.phase == "call" and g.who.keys() == [1] and said[-1][0] == "game" and said[-1][1][0].who == [[1, 0, false]] and said[-1][1][0].id == "race", "called: %s" % [said[-1]]); s.request(2, "game_call", ["derby"]); ok(g.game == "race" and g.who.size() == 1, "one at a time"); ok(g.hello(s.players[2]).game.left == 20.0, "whoever comes now knows")
	s.request(1, "game_leave", []); ok(g.phase == "" and said[-1] == ["game", [{}], 0], "called off"); s.request(1, "game_leave", []); s.request(1, "game_join", []); ok(g.who.is_empty(), "nothing to join")
	for id in ["race", "derby", "hide"]:
		s = seventh(3); var at := places_(s); var e := s.spawn("harvester", Vector2(34, 40)); e.maxhp = 600.0; e.hp = 600.0; s.request(1, "enter", [e.id]); ok(s.players[1].vehicle == e.id, "at the wheel"); g = play(s, id, func(): s.hold(s.players[3], -2, 0); s._seats()); at[1] = g.who[1].back; at[3] = g.who[3].back
		ok(e.driver == 0 and Vector2(at[1].x, at[1].z).distance_to(e.pos) > 2.0 and at[3].distance_to(at[2]) < 2.5, id + ": out of everything they were in"); var price := s.count_ents("harvester"); ok(price == 1 and s._serpents() == 0 and s.noises().is_empty(), "%s: %d harvesters, %s" % [id, price, s.noises()])
		if id != "hide": ok(s.players[1].vehicle + s.players[1].worm == g.who[1].ent and s.ents[g.who[1].ent].driver == 1, "on what they were lent"); s.request(1, "exit" if id == "derby" else "dismount", []); ok(s.players[1].vehicle + s.players[1].worm == g.who[1].ent, "which they keep")
		else: s.request(1, "enter", [e.id]); ok(s.players[1].vehicle == 0, "nobody hides in a harvester")
		ok(s.to_save().harvesters.size() == 1 and again_(s).parts.games.phase == "" and again_(s).ents.size() == 1, id + ": not saved")
		var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; a.fair = false; b.fair = false; ok(s.may_prank(a, b), "they play, so it is fair"); s.rules.pranks = false; ok(not s.may_prank(a, b), "but not against the rule of the world"); s.rules.pranks = true; s.request(3, "game_leave", []); ok(not s.may_prank(a, s.players[3]) and g.who.size() == 2 and s.players[3].pos == at[3], "not with one who does not")
		s.request(1, "game_leave", []); over_(s, at, id + ", one left"); ok(g.wreaths == {B = 14} and s.slow_state().parts.games == {wreaths = ["B"]}, "%s: whoever stays wins: %s" % [id, g.wreaths]); ok(not s.may_prank(a, b), "and it is over with that")
		s = seventh(3); at = places_(s); g = play(s, id); s.leave(3); s.leave(1); over_(s, at, id + ", the others are gone"); ok(g.wreaths == {B = 14}, "%s: B wins" % id)
		s = seventh(2); at = places_(s); g = play(s, id); s.parts.sabbath.time_left = 0.05; if id == "race": s.request(2, "gate", [0, 5.0])
		if id == "race": s.ents[g.who[2].ent].pos = g._gates[0]; s.request(2, "gate", [0, 5.0])
		if id == "derby": s.ents[g.who[2].ent].pos = g.spot
		var lead: Array = g._hidden() if id == "hide" else [2]; s.tick(); over_(s, at, id + ", the rest is over"); ok(g.wreaths.keys() == lead.map(func(q): return "AB"[q - 1]) and g.wreaths.values() == [14], "%s: whoever leads wins: %s" % [id, g.wreaths])
		s = seventh(2); at = places_(s); g = play(s, id); s.players[1].hp = 0.0; s.kill_player(s.players[1]); s.tick(); ok(g.phase == "" and g.wreaths == {B = 14} and s.players[2].pos.distance_to(at[2]) < 1.0, id + ": whoever falls is out of it")
	for id in ["race", "derby"]: s = seventh(1); var at := places_(s); g = play(s, id); s.request(1, "game_leave", []); over_(s, at, id + " alone, left"); ok(g.wreaths.is_empty(), "nobody won")
	# wreaths
	s = seventh(2); g = s.parts.games; g.wreaths["A"] = 14; g.best["A"] = 44.5; var t := again_(s); ok(t.parts.games.wreaths == {A = 14} and t.parts.games.best == {A = 44.5}, "kept"); for bad in [{wreaths = 7, best = []}, {wreaths = {A = "x", B = 900, C = -1}, best = {A = NAN, B = "x", C = -4.0}}]: t.parts.games.take(bad); ok(t.parts.games.wreaths.is_empty() and t.parts.games.best.is_empty(), "it bears %s" % [bad])
	s.parts.sabbath._end(false); s.days = 13; s.clock = 0.2; run(s, 1.1); ok(g.wreaths.size() == 1, "still green"); s.clock = 0.2699; run(s, 1.1); ok(g.wreaths.is_empty(), "withered")
	# from the air and from the bottom of what is under way
	s = seventh(1); var w := s.spawn("thopter", Vector2(40, 60)); w.maxhp = 100.0; w.hp = 100.0; s.request(1, "enter", [w.id]); w.y = s.terrain.height(40, 60) + 80.0; s.players[1].pos = Vector3(40, w.y, 60); g = play(s, "race"); var back: Vector3 = g.who[1].back; ok(absf(back.y - s.terrain.height(back.x, back.z)) < 1.0, "back on the ground, not in the sky"); run(s, 30.0); ok(w.state == "idle" and w.y < s.terrain.height(w.pos.x, w.pos.y) + 2.0, "the wheel of eyes comes down by itself")
	s = seventh(2); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.players[2].dead = 50.0; run(s, 3.1); ok(s.parts.games.phase == "" and s.players[1].pos.distance_to(s.terrain.at(Vector2(34, 30))) < 0.1, "one is no crew to hide from")
## Nobody waits for somebody who is not there, and nothing is called that the end of the rest would swallow.
func test_games_call() -> void:
	var said := []; var s := seventh(3, said); var g: Games = s.parts.games; s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); run(s, 5.0); ok(g.phase == "call" and absf(g.time_left - 15.0) < 0.11, "one may still come: %.1f s" % g.time_left)
	s.leave(3); run(s, 0.2); ok(g.phase == "call" and g.time_left <= 3.0 and said[-1][0] == "game" and said[-1][1][0].left == 3.0, "all who are here are in it, and read that: %.1f s" % g.time_left); run(s, 3.0); ok(g.phase == "set", "so it begins")
	s = seventh(2); g = s.parts.games; s.request(1, "game_call", ["race"]); run(s, 18.5); s.request(2, "game_join", []); run(s, 1.6); ok(g.phase == "set", "never later than it was going to")
	for left in [20.0, 8.0, 20.5]: s = seventh(1); s.parts.sabbath.time_left = left; s.request(1, "game_call", ["race"]); ok((s.parts.games.phase == "call") == (left > 20.0), "%.1f s of rest left" % left)
	s = seventh(1); s.request(1, "work_on", []); ok(s.parts.votes.now().question == "Work on, and lose the 8\u00a0% blessing?", s.parts.votes.now().question)
## What the host knows of a rider are places. A gate counts when it lies anywhere near the way between two of them, or where they may be since the last.
func test_race_way() -> void:
	var s := seventh(2); var g := play(s, "race"); var a: Sim.Ent = s.ents[g.who[1].ent]; var w: Dictionary = g.who[1]; var l := g._gates; var on := (l[1] - l[0]).normalized()
	a.pos = l[0] - on * 20.0; run(s, 0.1); run(s, 3.0); a.pos = l[0] + on * 43.0; run(s, 0.3); s.request(1, "gate", [0, 4.0]); ok(w.score == 1, "ridden through while the line was dead")
	a.pos = l[1] - (l[2] - l[1]).normalized() * 20.0; run(s, 0.1); run(s, 9.0); a.pos = l[2] + (l[3] - l[2]).normalized() * 50.0; run(s, 0.3); s.request(1, "gate", [1, 9.0]); s.request(1, "gate", [2, 14.0]); ok(w.score == 3, "two of them in one outage: %d" % w.score)
	run(s, 2.0); a.pos = Vector2.ZERO; run(s, 0.1); s.request(1, "gate", [3, 20.0]); ok(w.score == 3, "far from all of it is refused"); for i in 20: a.pos = l[2].lerp(l[3], i / 40.0); run(s, 0.1)
	s.request(1, "gate", [3, 20.0]); ok(w.score == 3, "nor half way"); s.request(1, "gate", [7, 20.0]); ok(w.score == 3, "nor the last one, where they began")
	# the first one is home while the line of another is dead before the last gate
	s = seventh(2); g = play(s, "race"); a = s.ents[g.who[1].ent]; var b: Sim.Ent = s.ents[g.who[2].ent]; for e: Sim.Ent in [a, b]: for i in 7: e.pos = l[i]; s.request(e.driver, "gate", [i, 5.0 + i])
	a.pos = l[7] - on * 30.0; run(s, 0.2); run(s, 1.5); b.pos = l[7]; s.request(2, "gate", [7, 14.0]); run(s, 1.5); ok(g.phase == "run", "it waits for whoever may have been there first"); a.pos = l[7] + on * 40.0; run(s, 1.5); ok(g.phase == "run", "and for what they say of it"); s.request(1, "gate", [7, 12.5]); run(s, 1.1); ok(g.phase == "" and g.wreaths.keys() == ["A"], "whoever was faster wins: %s" % [g.wreaths])
	s = seventh(2); g = play(s, "race"); a = s.ents[g.who[1].ent]; b = s.ents[g.who[2].ent]; for e: Sim.Ent in [a, b]: for i in 7: e.pos = l[i]; s.request(e.driver, "gate", [i, 5.0 + i])
	a.pos = l[7] - on * 30.0; run(s, 0.2); run(s, 1.5); b.pos = l[7]; s.request(2, "gate", [7, 14.0]); run(s, 11.2); ok(g.phase == "" and g.wreaths.keys() == ["B"], "but not for ever")
	# whoever stands still is heard all the same, and is where they are. Only silence leaves room for more
	for there in [true, false]:
		s = seventh(2); g = play(s, "race"); a = s.ents[g.who[1].ent]; b = s.ents[g.who[2].ent]; for i in 4: a.pos = l[i]; s.request(1, "gate", [i, 5.0 + i])
		for i in 7: b.pos = l[i]; s.request(2, "gate", [i, 5.0 + i])
		var ticks := func(n: int) -> void: for i in n: s.players[1].stamp += 0.1 if there else 0.0; s.tick()
		ticks.call(300); b.pos = l[7]; s.request(2, "gate", [7, 35.0]); ticks.call(12); ok((g.phase == "") == there, "A stands half way round and is %s: %s" % ["heard" if there else "silent", "over" if g.phase == "" else "it waits"]); ticks.call(100); ok(g.phase == "" and g.wreaths.keys() == ["B"], "B has won")
func test_race() -> void:
	for n in range(1, 6):
		var ter := Terrain.of(n); var l := Games.gates(ter); ok(l == Games.gates(ter) and l.size() == 8, "the same twice")
		for i in 8: var d := l[i].distance_to(l[(i + 1) % 8]); ok(not ter.is_rock(l[i].x, l[i].y) and d > 90.0 and d < 190.0, "world %d, gate %d: %.0f m to the next" % [n, i, d])
		# ridden by somebody who only ever looks at the next gate
		var p := l[7]; var yaw := 0.0; var at := 0; var t := 0.0; var near := 1e9
		while at < 8 and t < 150.0: var to := l[at] - p; var v := Sim.steer_worm(ter, p, yaw, atan2(-to.x, -to.y), 0.05, false); p = Vector2(v.x, v.y); yaw = v.z; t += 0.05; at += int(p.distance_to(l[at]) < Data.GAMES.race.wide); if ter.is_rock(p.x, p.y): near = minf(near, p.length())
		ok(at == 8 and near > 141.0, "world %d is ridden in %.1f s, rock at %.0f" % [n, t, near])
	var s := seventh(2); var at := places_(s); var g := play(s, "race"); var a: Sim.Ent = s.ents[g.who[1].ent]; var b: Sim.Ent = s.ents[g.who[2].ent]; ok(a.pos.distance_to(b.pos) > 8.9 and a.pos.distance_to(g._gates[7]) < 60.0 and not s.terrain.is_rock(a.pos.x, a.pos.y) and a.sub == "young" and a.state == "ride", "side by side")
	var go := func(e: Sim.Ent, i: int, t: float): e.pos = g._gates[i]; s.request(e.driver, "gate", [i, t])
	s.request(1, "gate", [0, 5.0]); ok(g.who[1].score == 0, "too far away"); go.call(a, 1, 5.0); ok(g.who[1].score == 0, "out of order"); go.call(a, 0, NAN); s.request(1, "gate", ["x", {}]); s.request(1, "gate", []); ok(g.who[1].score == 0, "nonsense"); go.call(a, 0, 5.0); s.request(1, "gate", [0, 6.0]); ok(g.who[1].score == 1 and g.who[1].t == 5.0, "once")
	for i in range(1, 8): go.call(a, i, 6.0 + i)
	for i in 7: go.call(b, i, 5.5 + i)
	run(s, 0.5); ok(g.phase == "run", "it waits for the line of the other"); go.call(b, 7, 12.8); run(s, 0.6); over_(s, at, "race"); ok(g.wreaths.keys() == ["B"] and g.best == {A = 13.0, B = 12.8}, "B was faster: %s, %s" % [g.wreaths, g.best])
	var said := []; s = seventh(1, said); g = s.parts.games; for q in [[30.0, true, 30.0], [31.0, false, 30.0], [29.0, true, 29.0]]:
		s.parts.sabbath.time_left = 300.0; g.wreaths.clear(); s.add_part("probe", Probe_.new()); play(s, "race"); for i in 8: s.ents[g.who[1].ent].pos = g._gates[i]; s.request(1, "gate", [i, q[0] - 7.0 + i])
		run(s, 1.1); ok(g.phase == "" and g.wreaths.has("A") == q[1] and g.best.A == q[2], "alone in %.0f s: %s, best %.0f" % [q[0], g.wreaths, g.best.A]); ok(told_(said, "game_end")[-1][1] == (["race", ["A"], q[0]] if q[1] else ["race", [], 0.0]), "told"); ok(s.parts.probe.told.has(["game", "A", ["race"]]) == q[1], "to all parts")
	s = seventh(2); g = play(s, "race"); s.ents[g.who[2].ent].pos = g._gates[0] * 1.02; run(s, 150.1); ok(g.phase == "" and g.wreaths.keys() == ["B"], "time over: the nearest to the next gate")
	s = seventh(8); g = play(s, "race"); var l := s.ents.values(); ok(l.all(func(e): return not s.terrain.is_rock(e.pos.x, e.pos.y) and l.all(func(o): return o == e or o.pos.distance_to(e.pos) > 8.9)), "room for eight")
## Remembers who won, for nobody is told which of those that drive by themselves it was.
class Derby_ extends Games:
	var last := 0
	func _lead() -> Array: var l := _ring(); l.sort_custom(func(a, b): return a.pos.distance_to(spot) < b.pos.distance_to(spot)); last = l[0].id; return super()
func test_derby() -> void:
	ok(Games.ring(0.0) == 45.0 and Games.ring(90.0) == 15.0 and Games.ring(200.0) == 15.0 and Games.ring(45.0) == 30.0, "the ring"); var hit := Games.bump(Vector2(5.6, 0), Vector2.ZERO, Vector2.ZERO, Vector2(9, 0), 1.0, 1.0); ok(hit.is_equal_approx(Vector2(5.85, 0)), "hit at 9 m/s: %s" % hit); hit = Games.bump(Vector2(5.6, 0), Vector2.ZERO, Vector2.ZERO, Vector2(9, 0), 1.0, 1.6); ok(is_equal_approx(hit.x, 7.2), "by a braced one: %s" % hit); ok(Games.bump(Vector2(5.6, 0), Vector2.ZERO, Vector2(9, 0), Vector2.ZERO, 1.0, 1.0).length() < 0.01 and is_equal_approx(Games.bump(Vector2(5.1, 0), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0).x, 1.0) and Games.bump(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0).is_finite(), "nothing when they part, a little when they overlap")
	var won := {}; var long := 0.0; var s: Sim; var g: Games; var said := []
	for n in 20:
		said = []; s = seventh(1, said); s.rng.seed = n * 7919 + 1; var d := Derby_.new(); s.add_part("games", d); g = play(s, "derby"); var ids: Array = g._marks.keys(); ok(ids.size() == 4 and g._ring().all(func(e): return absf(e.pos.distance_to(g.spot) - 31.5) < 3.0), "four stand in the ring"); s.request(1, "derby_out", []); s.tick(); ok(g.who[1].out and s.players[1].vehicle == 0 and absf(s.players[1].p2().distance_to(g.spot) - 51.0) < 6.0 and g._marks.size() == 3, "out, and beside the ring")
		var t := 0.0; while g.phase == "run" and t < 151.0: s.tick(); t += 0.1
		ok(t < 150.1 and g.phase == "" and g.wreaths.is_empty() and told_(said, "toast")[-1][1][0] == "The harvesters kept the field.", "one of them won after %.1f s" % t); long = maxf(long, t); var k := ids.find(d.last); won[k] = won.get(k, 0) + 1
	ok(won.values().max() <= 14, "anybody's game: %s, the longest took %.0f s" % [won, long])
	s = seventh(2); var at := places_(s); g = play(s, "derby"); var a: Sim.Ent = s.ents[g.who[1].ent]; var b: Sim.Ent = s.ents[g.who[2].ent]; a.dig = true; run(s, 0.1); ok(s.ent_snapshot().filter(func(r): return r[0] == a.id)[0][12], "everybody sees who braces"); var w := s.spawn("worm", a.pos); s._bite(w); s.ents.erase(w.id); ok(a.hp == a.maxhp and s.ents.has(a.id), "no serpent harms what is lent")
	b.pos = g.spot + Vector2(0, 47.0); run(s, 1.0); ok(g.phase == "run", "a little over the line is for their own machine to say"); b.pos = g.spot + Vector2(0, 50.5); s.tick(); over_(s, at, "derby"); ok(g.wreaths.keys() == ["A"], "the last one in it wins")
	s = seventh(2); g = play(s, "derby"); s.ents[g.who[2].ent].pos = g.spot + Vector2(3, 0); s.ents[g.who[1].ent].pos = g.spot + Vector2(0, 14); run(s, 150.1); ok(g.phase == "" and g.wreaths.keys() == ["B"], "time over: the nearest to the middle")
	s = seventh(3); g = play(s, "derby"); for q in [1, 2]: s.ents[g.who[q].ent].pos = g.spot + Vector2(60 + q, 0)
	s.tick(); ok(g.wreaths.keys() == ["C"], "two at once"); s = seventh(2); g = play(s, "derby"); for q in [1, 2]: s.ents[g.who[q].ent].pos = g.spot + Vector2(60 + q, 0)
	s.tick(); ok(g.wreaths.keys() == ["A"], "all at once: whoever was nearer"); s = seventh(4); g = play(s, "derby"); for q in [1, 2]: s.request(q, "derby_out", [])
	s.tick(); s.request(3, "game_leave", []); s.request(4, "game_leave", []); s.tick(); ok(g.phase == "", "nobody watches an empty ring"); ok(g._field() == Data.erg_center(0), "in the First Meadow"); for i in 3: s.fac.add("derrick", Factory.tile(s.terrain.at(Data.erg_center(0))) + Vector2i(i * 3, 0), 0)
	ok(g._field() != Data.erg_center(0) and g._field() in Array(s.terrain.deeps), "or where nothing stands")
func test_hide() -> void:
	var said := []; var s := seventh(1, said); s.request(1, "game_call", ["hide"]); ok(s.parts.games.phase == "" and told_(said, "toast")[-1][1][0] == "Nobody came to seek", "not alone")
	s = seventh(3); var at := places_(s); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); s.request(3, "game_join", []); run(s, 3.1); var g: Games = s.parts.games; ok(g.phase == "set" and absf(g.time_left - 25.0) < 0.11 and g.seeker.size() == 1 and s.players.values().all(func(p): return p.p2().distance_to(s.home()) < 14.0), "they begin at home")
	var it: int = g.seeker[0]; var l: Array = [1, 2, 3].filter(func(q): return q != it); var close := func(q: int, d: float): s.players[q].pos = s.players[it].pos + Vector3(d, 0, 0)
	for q in l: close.call(q, 2.0)
	s.request(it, "found", [l[0]]); ok(g.seeker.size() == 1, "not while they still count"); run(s, 25.1); ok(g.phase == "run", "they come"); s.request(l[1], "found", [l[0]]); ok(g.seeker.size() == 1, "a hider finds nobody"); close.call(l[0], 9.0); s.request(it, "found", [l[0]]); s.request(it, "found", ["x"]); s.request(it, "found", [99]); s.request(it, "found", [it]); s.request(it, "found", [l[0], NAN]); s.request(it, "found", [l[0], -5.0]); ok(g.seeker.size() == 1, "nor from 9 m"); close.call(l[0], 7.0); s.request(it, "found", [l[0]]); ok(g.seeker == [it, l[0]], "found, and seeks too")
	s.request(l[0], "found", [l[1]]); s.tick(); over_(s, at, "hide"); ok(g.wreaths.keys() == ["ABC"[it - 1]], "all found: whoever sought first wins")
	s = seventh(3); g = play(s, "hide"); it = g.seeker[0]; var far: int = [1, 2, 3].filter(func(q): return q != it)[0]; s.players[far].pos = s.players[it].pos + Vector3(30, 0, 0); s.request(it, "found", [far, 1.0]); ok(g.seeker.size() == 1, "nobody runs 30 m in a second"); s.request(it, "found", [far, 3.0]); ok(far in g.seeker, "in three they do, each their way")
	s = seventh(3); at = places_(s); g = play(s, "hide"); it = g.seeker[0]; run(s, 180.1); over_(s, at, "hide, time over"); ok(g.wreaths.size() == 2 and not g.wreaths.has("ABC"[it - 1]), "both who still hide wear one: %s" % [g.wreaths])
	said = []; s = seventh(3, said); g = play(s, "hide"); it = g.seeker[0]; var p: Sim.P = s.players[[1, 2, 3].filter(func(q): return q != it)[0]]; p.pos = s.terrain.at(s.home() + Vector2(61, 0)); run(s, 4.0); ok(g.seeker.size() == 1, "4 s outside"); p.pos = s.terrain.at(s.home() + Vector2(59, 0)); run(s, 1.0); p.pos = s.terrain.at(s.home() + Vector2(61, 0)); run(s, 4.8); ok(g.seeker.size() == 1, "back in between"); run(s, 0.5); ok(g.seeker == [it, p.peer] and told_(said, "toast")[-1][1][0] == p.name + " went out from the garden", "5 s are too long: %s" % [[g.seeker, told_(said, "toast").back()]])
	s = seventh(3); at = places_(s); g = play(s, "hide"); s.parts.carry.gone[1] = s.time + 1.0; s.request(2, "game_leave", []); s.request(3, "game_leave", []); run(s, 4.0); over_(s, at, "sold while it ended")
	s = seventh(3); g = play(s, "hide"); it = g.seeker[0]; s.request(it, "game_leave", []); ok(g.phase == "run" and g.seeker.size() == 1 and g.seeker[0] != it, "somebody must seek")
func test_shove() -> void:
	var ter := Terrain.of(1); var c := Data.erg_center(0); var far := []
	for loose: float in [0.8, 0.0]:
		var r := NativeRide.new(); r.setup(ter.nat); r.take(c, 0.0, 0.0); r.shove(Vector2(5.85, 0.0), loose); var a := PackedFloat32Array(); for i in 120: a = r.crawl(0.0, 0.0, 9.5, true, 5.0, 1.0 / 60.0)
		far.append(Vector2(a[0], a[1]).distance_to(c))
	ok(far[0] > 2.5 and far[0] < 4.0 and far[1] < 1.5, "shoved %.1f m, with its tracks firm %.1f m" % far)
func test_keep_out() -> void:
	var s := sim(); s.fac.keep_out = [[Vector2(41, 41), 7.0]]; ok(s.fac.kept(Vector2(47.9, 41)) and not s.fac.kept(Vector2(48.1, 41)) and not s.fac.kept(Vector2(41, 33.9)), "a square of 14 m")
	for q in [[Vector2i(20, 20), true], [Vector2i(23, 20), true], [Vector2i(24, 20), false]]: for k in ["crate", "floor"]: var no := s.fac.can_place(k, q[0]); ok((no == "Nothing may stand by the tree") == q[1] and (q[1] or no == ""), "%s on %s: %s" % [k, q[0], no])
	ok(s.fac.can_place("room", Vector2i(21, 20)) != "", "no room either"); ok(not s.fac.kept(s._apron(Vector2(41, 41))), "nothing is delivered there"); ok(s._lands(Vector2(60, 60), 0.0, Data.THOPTER.merged({half = Vector2(3, 3)})) and not s._lands(Vector2(44, 44), 0.0, Data.THOPTER.merged({half = Vector2(3, 3)})), "nor does a giant come down on it")
## The tree whose fruit gives and curses.
const NOPLACE := Vector2.INF
func eater(seed_ := 5) -> Sim:
	var s := Sim.new(seed_); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.join(1, "A"); s.join(2, "B"); var f: Fruit = s.parts.fruit; for p: Sim.P in s.players.values(): p.pos = s.terrain.at(f.at + Vector2(4, 0))
	return s
func test_fruit() -> void:
	var s := eater(); var t := eater(); var f: Fruit = s.parts.fruit; ok(f.at.is_finite() and f.hang.is_empty() and s.slow_state().parts.fruit.hang == [], "a tree without fruit"); var told := Probe_.new(); s.add_part("probe", told)
	s.happen("rank", "", [1]); t.happen("rank", "", [1]); ok(f.hang.size() == 3 and f.hang[2] == 1 and ["ripe", "", [f.hang[0]]] in told.told, "a rank ripens one: %s" % [f.hang]); ok(t.parts.fruit.hang == f.hang and t.parts.fruit.at == f.at, "the same in every world of this seed")
	var had := f.hang; s.happen("rank", "", [2]); ok(f.hang[2] == 2 and f.hang != had, "the next replaces it"); ok(s.slow_state().parts.fruit.hang == [f.hang[0], 2] and s.welcome(1).parts.fruit.hang == [f.hang[0], 2] and not str(s.slow_state().parts.fruit).contains(f.hang[1]), "nobody is told the curse")
	var rng := RandomNumberGenerator.new(); rng.seed = 1; var seen := {}; for i in 2000: var q := Fruit.draw(rng, {}); seen[q[0]] = true; seen[q[1]] = true; if Data.FRUIT.never.any(func(n): return n[0] == q[0] and n[1] == q[1]): ok(false, "%s cancels itself" % [q])
	for k in Data.FRUIT.gifts.keys() + Data.FRUIT.curses.keys(): ok(seen.has(k), "%s is drawn" % k)
	var all := {}; for k in Data.FRUIT.gifts: all[k] = 2
	# like a shuffled pack: none a second time before every one has come once
	for turn in 60:
		var got := {}; for i in 16:
			var q := Fruit.draw(rng, got); if q.is_empty() or got.get(q[0], 0) != (0 if i < 8 else 1): ok(false, "fruit %d of pack %d: %s after %s" % [i + 1, turn, q, got]); break
			got[q[0]] = got.get(q[0], 0) + 1
	var odd := {}; for i in 200: odd[Fruit.draw(rng, {dominion = 2, increase = 1, lightness = 1, husbandry = 1, abundance = 1, fruitfulness = 1})[0]] = true
	ok(odd.keys().size() == 2 and odd.has("discernment") and odd.has("understanding"), "an older save with uneven counts gets first what it never had: %s" % [odd.keys()]); var last := {}; for k in all: last[k] = 2 if k != "abundance" else 1
	for i in 50: var q := Fruit.draw(rng, last); if q[0] != "abundance" or q[1] == "dust": ok(false, "the last one: %s" % [q])
	var old := eater(); var o: Fruit = old.parts.fruit; o.take({at = o.at, eaten = {dominion = 1}, hang = ["dominion", "toil", 3]}); ok(o.hang.size() == 3, "what an older save has hanging stays, though it would not be drawn now"); old.request(1, "bite", [3]); ok(o.eaten == {dominion = 2}, "and is eaten: %s" % [o.eaten]); old.happen("rank", "", [4]); ok(o.hang.size() == 3 and o.hang[0] != "dominion", "and the next comes")
	ok(Fruit.draw(rng, all) == [], "nothing is left to give"); for i in range(1, 17): t.happen("rank", "", [i]); t.request(1, "bite", [i])
	ok(t.parts.fruit.eaten == all, "sixteen ranks give every gift twice: %s" % t.parts.fruit.eaten); t.happen("rank", "", [17]); ok(t.parts.fruit.hang == [], "and the seventeenth none"); ok(not t.parts.fruit.give("dominion"), "no gift a third time")
	for k in Data.FRUIT.gifts: var g: Dictionary = Data.FRUIT.gifts[k]; ok(g.key in Data.MODS and not (g.say % roundi(absf(g.gain) * 100.0)).contains("%d"), k + " changes something and says how much")
	for k in Data.FRUIT.curses: for m in Data.FRUIT.curses[k].mods: ok(m in Data.MODS, k + " changes something")
	var was: Dictionary = s.slow_state().parts.fruit.eaten; s.parts.fruit.give("husbandry"); ok(was.is_empty(), "what was told does not change afterwards")
	var u := eater(); var g: Fruit = u.parts.fruit; g.hang = ["dominion", "toil", 1]; ok(g.give("dominion") and not g.give("dominion") and g.eaten.dominion == 1, "the one that hangs is spoken for"); ok(g.give("increase") and is_equal_approx(u._cap, Data.BARE_CAP * 1.2) and g.curses.is_empty() and not g.give("manna"), "given without a curse, and the stores hold more at once")
## A world that has its ranks behind it when the tree comes gets one fruit, or it would never bear any.
func test_fruit_late() -> void:
	var top: int = Data.PROPHECIES.size() - 1
	for level in [0, 1, top]:
		var o := old_world(); o.level = level; o = Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); var f: Fruit = o.parts.fruit; o.join(1, "Ada"); for i in 200: f.tick(0.05)
		ok(f.at.is_finite(), "a tree"); ok(f.hang.size() == (3 if level else 0) and (level == 0 or f.hang[2] == level), "at rank %d: %s" % [level, f.hang]); if level == 0: continue
		var p: Sim.P = o.players[1]; p.pos = o.terrain.at(f.at + Vector2(4, 0)); o.request(1, "bite", [level]); ok(f.eaten.size() == 1 and f.hang.is_empty(), "eaten"); f.plant(); ok(f.at.is_finite() and f.hang.is_empty(), "and no second one, wherever the tree is planted next")
		o = Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); o.join(1, "Ada"); for i in 200: o.parts.fruit.tick(0.05)
		ok(o.parts.fruit.hang.is_empty(), "nor when it is loaded again")
	var new := eater(); ok(new.parts.fruit.hang.is_empty(), "a new world waits for its first rank")
func test_fruit_bite() -> void:
	var s := eater(); var f: Fruit = s.parts.fruit; var got := []; s.emit = func(m, d, to = 0): if m in ["toast", "ate"]: got.append([m, d, to])
	var told := Probe_.new(); s.add_part("probe", told); s.happen("rank", "", [1]); var h := f.hang; s.request(1, "bite", [1]); s.request(2, "bite", [1]); ok(got == [["ate", ["A", h[0], h[1], 1200.0], 0], ["toast", ["Nothing was left", "info"], 2]], "two bite, one eats: %s" % [got]); ok(f.eaten == {h[0]: 1} and f.hang.is_empty() and f.curses.size() == 1, "once"); ok(["ate", "A", [h[0], h[1]]] in told.told, "worth telling")
	s.happen("rank", "", [2]); s.happen("rank", "", [3]); got.clear(); for a in [[2], [], ["3"], [3.0]]: s.request(1, "bite", a)
	ok(f.hang.size() == 3 and f.eaten.values() == [1] and got[0] == ["toast", ["Nothing was left", "info"], 1], "nobody eats a fruit they did not see"); var p: Sim.P = s.players[1]; var here := p.pos; got.clear()
	p.pos = s.terrain.at(f.at + Vector2(40, 0)); s.request(1, "bite", [3]); p.pos = s.terrain.at(f.at + Vector2(12, 0)); s.request(1, "bite", [3]); p.pos = here; p.dead = 3.0; s.request(1, "bite", [3]); p.dead = 0.0; p.vehicle = 9; s.request(1, "bite", [3]); p.vehicle = 0; p.worm = 9; s.request(1, "bite", [3]); p.worm = 0; ok(f.hang.size() == 3 and got.is_empty(), "not from afar, not fallen, not from a seat")
	s.request(1, "rule", ["fruit_free", false]); got.clear(); s.request(2, "bite", [3]); ok(got == [["toast", ["Only the host may eat", "bad"], 2]] and f.hang.size() == 3 and f.state().only == 1, "the host keeps it to himself"); s.trust = true; p.pos = s.terrain.at(f.at + Vector2(12, 0)); s.request(1, "bite", [3]); ok(f.hang.is_empty(), "and may, also from where a bad line saw him"); s.request(1, "rule", ["fruit_free", true]); ok(f.state().only == 0, "anyone again")
	# gift and curse: what they do, and for how long
	s = eater(); f = s.parts.fruit; var rest := Mods_.new(); s.add_part("rest", rest); got.clear(); s.emit = func(m, d, _to = 0): if m == "toast": got.append(d[0])
	f.hang = ["fruitfulness", "toil", 3]; s.request(2, "bite", [3]); ok(s.mod("machines") == 1.0 + Data.FRUIT.gifts.fruitfulness.gain and s.mod("build_cost") == 1.5 and f.state().curses == {toil = 1200}, "both at once"); var b: Sim.P = s.players[2]; s.kill_player(b); s.leave(2); for i in 600: s._second()
	ok(f.curses.toil == 600.0 and s.mod("build_cost") == 1.5, "falling and leaving do not help"); rest.m = {wane = 0.0}; s.mods_changed(); for i in 300: s._second()
	ok(f.curses.toil == 600.0 and s.mod("build_cost") == 1.0 and s.mod("machines") == 1.0 + Data.FRUIT.gifts.fruitfulness.gain, "a resting curse neither passes nor acts"); rest.m = {}; s.mods_changed(); for i in 599: s._second()
	ok(s.mod("build_cost") == 1.5 and not got.any(func(t): return t.begins_with("The curse")), "until the last second: %s" % [got]); s._second(); ok(s.mod("build_cost") == 1.0 and s.mod("machines") == 1.0 + Data.FRUIT.gifts.fruitfulness.gain and got.filter(func(t): return t.begins_with("The curse")) == ["The curse is lifted: Toil"] and f.curses.is_empty(), "then it is lifted, by name, and the gift stays: %s" % [got])
	f.hang = ["increase", "toil", 4]; s.request(1, "bite", [4]); for i in 100: s._second()
	f.hang = ["increase", "toil", 5]; s.request(1, "bite", [5]); ok(f.curses == {toil = 1200.0} and is_equal_approx(s.mod("stores"), 1.4), "the same curse begins anew"); f.hang = ["dominion", "shame", 6]; s.request(1, "bite", [6]); ok(f.curses.size() == 2, "two may run")
func test_fruit_save() -> void:
	var s := eater(); var f: Fruit = s.parts.fruit; f.hang = ["increase", "toil", 1]; s.request(1, "bite", [1]); s.happen("rank", "", [2]); f.curses.toil = 700.0
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); s._second(); f.eaten.clear(); var t := Sim.from_save(d); var g: Fruit = t.parts.fruit; ok(g.at == f.at and g.turn == f.turn and g.hang == f.hang and g.eaten == {increase = 1} and g.curses == {toil = 700.0}, "all there: %s" % g.keep())
	ok(t.mod("build_cost") == 1.5 and is_equal_approx(t.mod("stores"), 1.2) and is_equal_approx(t._cap, Data.BARE_CAP * 1.2), "it acts before the first tick"); ok(t.fac.can_place("crate", Factory.tile(t.terrain.at(g.at))) == "Nothing may stand by the tree" and t.fac.keep_out.size() == 1, "nothing is built there"); t.join(1, "A"); ok(g.at == f.at and t.fac.keep_out.size() == 1, "it stays where it is")
	var u := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); ok(u.parts.fruit.keep() == g.keep(), "and again"); ok(Sim.new(3).to_save().parts.is_empty(), "nothing to keep, nothing kept")
	var w := Sim.new(3); var o: Fruit = w.parts.fruit; o.take({at = 5, eaten = {x = 9, dominion = 7}, curses = "no"}); ok(o.eaten == {dominion = 2} and o.curses.is_empty() and not o.at.is_finite() and o.hang.is_empty() and w.fac.keep_out.is_empty(), "nonsense is left out: %s" % o.eaten)
	o.take({at = Vector2(NAN, 1), turn = "x", hang = ["dominion", "toil", 3], eaten = {dominion = 2}, curses = {toil = 9e9, dust = -4, x = 5, shame = NAN, exile = "long"}}); ok(o.curses == {toil = 1200.0} and not o.at.is_finite() and o.turn == 0.0 and o.hang == [], "a fruit whose gift is used up is gone, too: %s %s" % [o.curses, o.hang]); for h in [5, [], ["x", "toil", 1], ["increase", "y", 1], ["increase", "toil", "1"], ["increase", "toil"]]: o.take({hang = h}); ok(o.hang.is_empty(), "no such fruit: %s" % [h])
	w.join(1, "A"); ok(o.at.is_finite(), "and it finds its place")
func test_fruit_ground() -> void:
	var clear := func(s: Sim, what: String) -> void:
		var f: Fruit = s.parts.fruit; for i in 120: f.tick(0.05)
		ok(f.at.is_finite(), what + ": a tree"); if not f.at.is_finite(): return
		var t := Vector2i((f.at / 2.0).floor()); var near := 0; for y in range(-3, 4): for x in range(-3, 4): var u := t + Vector2i(x, y); if s.fac.at(u) or range(4).any(func(l): return s.fac.piece(u, l) != null): near += 1
		ok(near == 0 and s.terrain.is_rock(f.at.x, f.at.y) and s.home().distance_to(f.at) > 15.9 and s.home().distance_to(f.at) < 91.0, "%s: on free rock, %.0f m from home" % [what, s.home().distance_to(f.at)]); ok(s.terrain.ores.all(func(o): return o.pos.distance_to(f.at) >= 8.0), what + ": not on a vein"); ok(s.fac.can_place("crate", t) != "" and s.fac.can_place("crate", t + Vector2i(2, -2)) != "", what + ": nothing beside it")
		var to := (s.home() - f.at).normalized(); var bough := Vector3(Fruit.BOUGH.x, 0, Fruit.BOUGH.y).rotated(Vector3.UP, f.turn); var past := rad_to_deg(absf(Vector2(bough.x, bough.z).angle_to(to))); ok(absf(past - 65.0) < 0.1, what + ": the bough points past home, clear of the trunk for whoever comes from there: %.1f degrees" % past)
	for i in range(1, 13): var s := Sim.new(i); s.join(1, "A"); clear.call(s, "seed %d" % i)
	var old := old_world(); old.join(1, "Ada"); clear.call(old, "an old world"); var b := Sim.new(5); Stage.rich(b); Stage.base(b); b.join(1, "A"); clear.call(b, "a large base")
	var full := Sim.new(5); full.old_hub(); for y in range(-47, 48): for x in range(-47, 48): var t := Vector2i(x, y); var c := (Vector2(t) + Vector2(0.5, 0.5)) * 2.0; if full.fac.at(t) == null and full.terrain.is_rock(c.x, c.y): full.fac.add("wall", t, 0)
	full.raid_t = 1e9; full.join(1, "A"); var f: Fruit = full.parts.fruit; f.plant(); ok(not f.at.is_finite() and full.fac.keep_out.is_empty(), "no free ground, no tree"); full.happen("rank", "", [1]); full.request(1, "bite", [1]); ok(f.eaten.is_empty() and full.slow_state().parts.fruit.at == NOPLACE and Sim.from_save(bytes_to_var(var_to_bytes(full.to_save()))).parts.fruit.hang == f.hang, "and nothing breaks")
	# what a raid broke can be mended, however long that takes
	for y in range(12, 21): for x in range(12, 21): var q := full.fac.at(Vector2i(x, y)); if q: full._kill_building(q)
	var broken := full.ruins.size(); var wait := func() -> void: for i in 62: f.second(); for k in 20: f.tick(0.05)
	wait.call(); ok(broken > 60 and not f.at.is_finite(), "no tree where %d broken things wait to be mended" % broken); var cost: Array = []
	full.join(9, "late"); full.leave(9); f._wait = 0
	for i in 62 * 5:   # places looked at in a tick, not milliseconds: those are as long as the machine is busy
		if i % 5 == 0: f.second()
		var from := f._next; f.tick(0.05); if from >= 0 and f._next >= 0: cost.append(f._next - from)
	ok(cost.max() == 8 and cost.size() > 50, "a search goes over many ticks, eight places in each: %d ticks, %d at most" % [cost.size(), cost.max()]); var man: Sim.P = full.players[1]; man.pos = full.terrain.at(Vector2(33, 33)); for k in Data.ITEMS: full.storage[k] = 99999
	full.request(1, "mend", []); ok(full.ruins.is_empty() and full.fac.at(Vector2i(16, 16)) != null, "all of it stands again: %d left" % full.ruins.size())
	for y in range(8, 24): for x in range(8, 24): var q := full.fac.at(Vector2i(x, y)); if q: full.fac.remove(q)
	wait.call(); ok(f.at.is_finite(), "once there is room it grows within a minute"); for i in 8: full.join(i + 1, "P%d" % i); var q := full._arrival(i + 1); ok(not full.fac.kept(Vector2(q.x, q.z)), "nobody arrives in the trunk on a full plateau")
	# an old save with ruins where the tree would stand
	var plain := Sim.new(5); plain.join(1, "A"); var spot: Vector2 = plain.parts.fruit.at; var hurt := Sim.new(5); hurt.fac.add("shack", Vector2i(-2, -2), 0); var mid := Vector2i((spot / 2.0).floor()); for o in [Vector2i(3, 3), Vector2i(-4, -4), Vector2i(0, 3)]: hurt._kill_building(hurt.fac.add("smelter", mid + o, 0))
	var d: Dictionary = bytes_to_var(var_to_bytes(hurt.to_save())); d.format = 2; d.erase("parts"); d.erase("rules"); var again := Sim.from_save(d); again.join(1, "A"); clear.call(again, "an old save with ruins"); ok(again.ruins.size() == 3 and again.ruins.all(func(r): return again.fac.can_place(r[0], r[1], r[2]) == ""), "which can all be mended")
	# whatever is parked where it would stand
	for v in [["harvester", "", Vector2(5, 0)], ["thopter", "", Vector2(0, 5)], ["wreck", "", Vector2(-4, 0)], ["airlifter", "", Vector2(0, 22)], ["harvester", "behemoth", Vector2(0, 40)], ["harvester", "leviathan", Vector2(14, 0)]]:
		var w := Sim.new(5); w.fac.add("shack", Vector2i(-2, -2), 0); var e := w.spawn(v[0], spot + v[2], v[1]); w.join(1, "A"); clear.call(w, "%s %s" % [v[0], v[1]]); var to: Vector2 = (w.parts.fruit.at - e.pos).abs(); var half: Vector2 = Data.GIANTS[v[1]].half if v[1] else (Data.AIRLIFTER.half if v[0] == "airlifter" else Vector2(3.5, 6.5)); ok((to - half).max(Vector2.ZERO).length() > 5.0, "not through a parked %s %s: %s" % [v[0], v[1], to])
		var l := Sim.new(5); l.fac.add("shack", Vector2i(-2, -2), 0); var g := l.spawn(v[0], Vector2(400, 0), v[1]); g.to = spot; g.state = "land"; l.join(1, "A"); ok(v[0] in ["harvester", "wreck"] and v[1] == "" or l.parts.fruit.at.distance_to(spot) > 5.0, "nor where a %s %s comes down" % [v[0], v[1]])
	# the airlifter on its way home is in state "home", and `to` is the place it comes down at
	var l := Sim.new(5); l.fac.add("shack", Vector2i(-2, -2), 0); var g := l.spawn("airlifter", Vector2(400, 0)); g.to = spot; g.y = 60.0; g.state = "home"; l.join(1, "A"); ok(l.parts.fruit.at.distance_to(spot) > 5.0, "nor where the cherub flies home to")
	var o := Sim.new(5); o.join(2, "B"); var away := o.spawn("airlifter", spot); away.to = Vector2(400, 0); away.y = 60.0; away.state = "home"; o.parts.fruit.plant(); ok(o.parts.fruit.at == spot, "but it may grow under it once it is away")
	# nobody is grown over
	var m := Sim.new(5); m.join(1, "A"); var f2: Fruit = m.parts.fruit; m.players[1].pos = m.terrain.at(spot + Vector2(0.6, 0.3)); f2.plant(); ok(f2.at.is_finite() and f2.at.distance_to(m.players[1].p2()) > 3.0, "not where somebody stands: %.1f m" % f2.at.distance_to(m.players[1].p2()))
	m.players[1].pos = m.terrain.at(Vector2(200, 0)); f2.plant(); ok(f2.at == spot, "and there again once they are gone")
## A cottage may stand close to the tree, and people come into the world beside the cottage.
func test_fruit_arrival() -> void:
	var near := 0
	for i in range(1, 17):
		var s := Sim.new(i); s.join(1, "A"); var f: Fruit = s.parts.fruit; var best := Vector2i.ZERO; var far := INF
		for y in range(-14, 15): for x in range(-14, 15): var q := Vector2i(x, y); var d := absf(((Vector2(q) + Vector2(2, 2)) * 2.0).distance_to(f.at) - 10.0); if d < far and s.fac.can_place("shack", q) == "": far = d; best = q
		s.fac.add("shack", best, 0); if far < 1.5: near += 1
		for peer in range(1, 9): var q := s._arrival(peer); if s.fac.kept(Vector2(q.x, q.z)): ok(false, "seed %d, person %d arrives in the tree, %.1f m from its middle" % [i, peer, f.at.distance_to(Vector2(q.x, q.z))])
	ok(near > 8, "the cottage was close enough for it in %d worlds" % near)
## A room that is only built in part costs what stands, at the price of the day.
func test_room_part() -> void:
	for k: float in [1.0, 1.1, 1.5]:
		var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var t := Mods_.new(); s.add_part("ma", t); t.m = {build_cost = k}; s.mods_changed(); var p := s.join(1, "A"); for i in Data.ITEMS: s.storage[i] = 5000
		var had: Dictionary = s.storage.duplicate(); p.pos = s.terrain.at((Vector2(10, 10) + Vector2(1.5, 1.5)) * 2.0 + Vector2(59.5, 0)); s.request(1, "build", ["room", Vector2i(10, 10), 1]); var n := s.fac.shell.size(); ok(n > 0 and n < 30, "%d of 30 pieces, the rest is too far away" % n)
		var stands := {}; for b: Factory.B in s.fac.shell.values(): for i in b.def.cost: stands[i] = stands.get(i, 0) + b.def.cost[i]
		var due := Data.scaled(stands, k); for i in Data.ITEMS: ok(had[i] - s.storage[i] == due.get(i, 0), "at %.1f %s costs %d, paid %d" % [k, i, due.get(i, 0), had[i] - s.storage[i]])
		for go in 40: for b: Factory.B in s.fac.shell.values().filter(func(o): return s.fac.held(o) == ""): p.pos = s.terrain.at(b.center()); s.request(1, "remove", [b.id])
		ok(s.fac.shell.is_empty() and Data.ITEMS.keys().all(func(i): return s.storage[i] <= had[i]), "and nothing is gained by taking it down")
## Every button does something somebody answers, every key has a name to show, and the host can only be offered rules there are.
func test_features() -> void:
	var read := func(f: String) -> String: return FileAccess.get_file_as_string("res://scripts/client/%s.gd" % f)
	var pad: String = read.call("pad"); var P := GDScript.new(); P.source_code = pad.substr(pad.find("const FOOT"), pad.find("const WORDS") - pad.find("const FOOT")) + pad.substr(pad.find("static func _with")).get_slice("\n", 0); ok(P.reload() == OK, "tables read")   # the scripts themselves need the settings, which are not up yet
	var more: Dictionary = P.MAP.more; var src: String = read.call("player") + read.call("hud")
	ok(more.get("rt") == "talk" and more.get("b") == "tongue" and P.KEYS.get("talk") == "N" and P.KEYS.get("tongue") == "K", "the voices")
	for a in more.values(): ok(more.values().count(a) == 1, "one button for %s" % a)
	for m in P.MAP: for a in P.MAP[m].values(): ok(a in ["", "walk", "throttle", "climb", "descend", "rein", "wings", "beat", "stoop"] or src.contains('\t"%s"' % a) or src.contains(', "%s"' % a) or P.EXTRA.has(a), "somebody answers %s" % a)   # these are read straight from sticks and triggers. Those of features come below
	var single: Array = P.KEYS.values().filter(func(k): return k.length() == 1); for k in single: ok(single.count(k) == 1, "one thing on %s" % k)
	var arms := RegEx.create_from_string("\\t(KEY_\\w+):").search_all(src).map(func(m): return m.get_string(1)); for k in arms: ok(arms.count(k) == 1 and k != "KEY_N", "player and hud do not both answer %s" % k)
	# a key for a feature is one row, and there is one only while something answers it
	var feats := ""; if DirAccess.dir_exists_absolute("res://scripts/client/features"): for f in DirAccess.get_files_at("res://scripts/client/features"): if f.ends_with(".gd"): feats += FileAccess.get_file_as_string("res://scripts/client/features/" + f)
	for a in P.EXTRA:
		var q: Array = P.EXTRA[a]; var k := OS.get_keycode_string(q[0]); ok(q.size() == 3 and q[2] is bool and feats.contains('"%s"' % a), "a feature answers %s" % a); ok(not "KEY_" + k.to_upper() in arms and not k.to_upper() in P.KEYS.values() and not P.KEYS.has(a) and P.EXTRA.values().filter(func(o): return o[0] == q[0]).size() == 1, "%s for %s is free" % [k, a])
		if P.KEYS.has(q[1]): continue   # done with the button of that one
		ok(q[1] in ["ls", "l3", "r3", "a", "b", "x", "y", "lb", "rb", "lt", "rt", "up", "down", "left", "right"] and not more.has(q[1]) and P.EXTRA.values().filter(func(o): return o[1] == q[1]).size() == 1, "View + %s for %s is free" % [q[1], a])
	var r := Sim.new(1).rules; for k in Data.RULES: ok(r.has(k) and Data.RULE_SAID.has(k), "a rule of the world: " + k)
	var used := {}; if DirAccess.dir_exists_absolute("res://scripts/sim/parts"): for f in DirAccess.get_files_at("res://scripts/sim/parts"): if f.ends_with(".gd"): var t := FileAccess.get_file_as_string("res://scripts/sim/parts/" + f); for m in RegEx.create_from_string("\\brules\\.(\\w+)|\\b(may_prank)\\(").search_all(t): used["pranks" if m.get_string(2) else m.get_string(1)] = f
	for k in used: ok(Data.RULES.has(k), "%s uses %s: it needs a row in Data.RULES" % [used[k], k])
	var s := sim(); s.join(1, "A"); ok(s.slow_state().players[0][-1] == true, "takes part"); s.request(1, "fair", [false]); ok(s.slow_state().players[0][-1] == false, "or not, and everyone knows")
## Carried by a friend or sitting on something: one to a place, no circles, and nobody hangs on to what is gone.
func test_held() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var got := []; s.emit = func(m, d, to = 0): if m == "held": got.append([d, to])
	var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var out := Vector2(70, 70); for p: Sim.P in [a, b, c]: p.pos = s.terrain.at(out)
	var stands := func(p: Sim.P) -> bool: var t := Factory.tile(p.pos); return p.on == 0 and p.seat == 0 and p.pos.is_finite() and (s.fac.at(t) == null or Factory.beltlike(s.fac.at(t))) and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.01
	# a friend
	ok(s.hold(b, -1, 0) and b.on == -1 and b.seat == 0 and got == [[[-1, 0, b.pos, 0], 2]], "carried, and only they are told"); ok(not s.hold(c, -1, 0) and c.on == 0, "one to a place"); ok(s.held_by(-1) == [b], "who is held")
	ok(not s.hold(a, -2, 0) and a.on == 0, "no circle of two"); ok(s.hold(c, -2, 0) and not s.hold(a, -3, 0), "nor of three"); ok(not s.hold(a, -1, 0) and not s.hold(a, -9, 0) and not s.hold(a, 0, 0) and not s.hold(a, 999, 0) and not s.hold(a, -2, -1) and not s.hold(a, -2, 256), "not oneself, nobody, nothing, nowhere")
	a.pos = s.terrain.at(Vector2(90, 70)); run(s, 0.2); ok(b.p2().distance_to(a.p2()) < 0.1 and c.p2().distance_to(a.p2()) < 0.1, "they come along"); s.let_go(c); s.request(2, "leave_seat", []); ok(b.on == -1, "a friend's shoulder is not a seat to leave")
	got.clear(); s.let_go(b, Vector3(80, 40, 80)); ok(b.on == 0 and b.pos == Vector3(80, 40, 80) and got == [[[0, 0, b.pos, b.seq], 2]], "let go just there"); s.let_go(b); ok(got.size() == 1, "once")
	# whoever goes, by whatever way
	s.hold(b, -1, 0); s.kill_player(a); ok(stands.call(b), "the carrier fell"); ok(not s.hold(b, -1, 0), "the fallen carry nobody"); ok(not s.hold(a, -2, 0) and s.hold(a, -2, 1), "and are only carried home"); run(s, 7.0); ok(a.on == -2 and a.pos.distance_to(b.pos) < 3.0, "all the way"); a.dead = 1.0; run(s, 1.5); ok(a.dead == 0.0 and a.on == 0 and a.pos == s._arrival(1), "waking at home ends it")
	s.hold(b, -1, 0); s.kill_player(b); ok(b.on == 0 and s.held_by(-1).is_empty(), "the carried fell"); s.request(2, "wake", []); run(s, 9.0)
	a.pos = s.terrain.at(out); s.hold(b, -1, 0); s.hold(c, -2, 0); s.leave(1); ok(stands.call(b) and b.p2().distance_to(out) < 3.0 and c.on == -2, "the carrier left"); s.leave(2); ok(stands.call(c), "both in one tick")
	a = s.join(1, "A"); ok(a.on == 0 and s.held_by(-1).is_empty(), "a number used again begins free"); b = s.join(2, "B"); a.pos = s.terrain.at(out); s.hold(b, -1, 0); s.leave(2); s.leave(1); run(s, 0.1); ok(s.held_by(-1).is_empty() and s.held_by(-2).is_empty(), "the other way round")
	# a prank ends when somebody does not want it, help does not
	a = s.join(1, "A"); b = s.join(2, "B"); for q in [2, 1]: s.hold(b, -1, 0); s.request(q, "fair", [false]); ok(b.on == 0, "%d opts out" % q); s.request(q, "fair", [true])
	s.hold(b, -1, 0); s.request(3, "rule", ["pranks", false]); s.request(s.chief().peer, "rule", ["pranks", false]); ok(b.on == 0, "the host forbids it"); s.hold(b, -1, 1); s.request(2, "fair", [false]); ok(b.on == -1, "being helped is no prank"); s.let_go(b)
	# a seat
	var h := s.spawn("harvester", out); h.maxhp = 600.0; h.hp = 600.0; ok(s.hold(b, h.id, 0) and not s.hold(c, h.id, 0) and s.hold(c, h.id, 1), "two seats"); ok(s.held_by(h.id) == [c, b], "who sits there")
	s.request(2, "enter", [h.id]); ok(b.vehicle == 0 and h.driver == 0, "not in two places"); s.request(1, "enter", [h.id]); a.pos = s.terrain.at(out); s.request(1, "enter", [h.id]); ok(a.vehicle == h.id and not s.hold(a, h.id, 2), "who drives has no seat")
	h.pos += Vector2(30, 0); run(s, 0.1); ok(b.p2() == h.pos and b.pos == s.seat_pos(b), "along with it"); s.hurt_player(b, 1e9, Vector2.ZERO); ok(b.on == 0 and c.on == h.id, "one falls, the other rides on"); ok(not s.hold(b, h.id, 0), "the fallen do not ride"); s.request(2, "wake", []); run(s, 9.0)
	ok(s.hold(b, h.id, 0) and s.hold(b, h.id, 5) and s.held_by(h.id).size() == 2, "from seat to seat"); s.request(2, "leave_seat", []); ok(stands.call(b) and b.p2().distance_to(h.pos) > 4.0 and b.p2().distance_to(h.pos) < 12.0, "off, beside it: %.1f m" % b.p2().distance_to(h.pos)); s.request(2, "leave_seat", []); ok(b.on == 0, "nothing to leave")
	s.hold(b, h.id, 0); s.fac.add("smelter", Vector2i(floori(h.pos.x * 0.5) - 1, floori(h.pos.y * 0.5) - 1), 0); var last := h.pos; s.request(1, "exit", []); s.ents.erase(h.id); s.tick(); ok(stands.call(b) and stands.call(c) and b.p2().distance_to(last) < 6.0, "it is gone: beside the smelter that stands there"); ok(not s.hold(b, h.id, 0), "and holds nobody")
	var fly := s.spawn("thopter", out); fly.y = 90.0; s.hold(b, fly.id, 0); ok(b.pos.y > 90.0, "up there"); s.ents.erase(fly.id); s.holder_gone(fly.id); ok(stands.call(b), "and down again")
	# a serpent has seats and a belly. 255 is for walking about, for as many as like
	var w := s.spawn("worm", Data.erg_center(0)); w.state = "circle"; s.hold(b, w.id, 100); s.hold(c, w.id, 2); s.request(2, "leave_seat", []); s.request(3, "leave_seat", []); ok(b.on == w.id and c.on == 0, "nobody walks out of a belly"); s.request(2, "mount", [w.id]); ok(b.worm == 0 and w.driver == 0, "nor rides from in there"); s.let_go(b)
	var g := s.spawn("harvester", out, "behemoth"); ok(s.hold(a, g.id, 255) and s.hold(b, g.id, 255) and s.held_by(g.id).size() == 2, "room for all")
	a.mine = true; a.pos = s.terrain.at(Data.erg_center(0)); g.pos = Data.erg_center(0); run(s, 3.0); ok(a.pack.is_empty(), "nobody digs from a seat")
## Who drives has no shoulder to offer, who rides or sits has. And whoever asks for a seat hears how it stands, whatever came of it.
func test_held_by() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var got := []; s.emit = func(m, d, to = 0): if m == "held": got.append([d, to])
	var a := s.join(1, "A"); var b := s.join(2, "B"); var c := s.join(3, "C"); var out := Vector2(70, 70); for p: Sim.P in [a, b, c]: p.pos = s.terrain.at(out)
	var h := s.spawn("harvester", out + Vector2(9, 0)); h.maxhp = 600.0; h.hp = 600.0; var h2 := s.spawn("harvester", out - Vector2(9, 0)); h2.driver = 9
	s.hold(b, -1, 0); s.hold(c, -2, 0); s.request(1, "enter", [h2.id]); ok(b.on == -1, "the wheel was taken: nothing happens"); s.request(1, "enter", [h.id]); ok(a.vehicle == h.id and b.on == 0, "whoever drives sets down whom they carry"); var d := b.p2().distance_to(a.p2()); ok(d > 0.5 and d < 2.5 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.01, "beside them: %.1f m" % d); ok(c.on == -2, "who carries on")
	ok(not s.hold(b, -1, 0) and not s.hold(b, -1, 1) and b.on == 0, "a driver carries nobody"); s.request(1, "exit", []); ok(s.hold(b, -1, 0), "on foot again")
	s.hold(a, h.id, 0); ok(b.on == -1 and not s.hold(c, h.id, 0) and s.hold(b, -1, 1), "from a seat one may"); s.let_go(a)
	var w := s.spawn("worm", Data.erg_center(0)); w.state = "ride"; w.driver = 1; a.worm = w.id; s.let_go(b); ok(s.hold(b, -1, 0), "and from a serpent"); run(s, 0.3); ok(a.worm == w.id and b.p2().distance_to(w.pos) < 3.0, "along with it")
	got.clear(); s.request(3, "seated", []); ok(got == [[[-2, 0, c.pos, c.seq], 3]], "asked, told: %s" % [got]); s.let_go(c); ok(got.back() == [[0, 0, c.pos, c.seq], 3], "with how many requests that takes in"); s.request(3, "seated", []); ok(got.back() == [[0, 0, c.pos, c.seq], 3], "also that there is nothing")
## Lifted, kicking, thrown, set down. Nobody stays on a shoulder that is gone, and nobody is lifted who does not want it.
## news: the lines that say who picked up whom.
## Forgets every prank as soon as it is over, so that each rest is as long as the first. What a row of them does: test_carry_rests.
class Calm_ extends Part:
	func tick(_dt: float) -> void: s.parts.carry.row.clear()
## Every rest is over now, and the row goes on.
func rested_(part: Part) -> void: part.rest.clear(); for r: Array in part.row.values(): r[1] = minf(r[1], part.s.time)
func carriers(got: Array, news := [], calm := true) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.emit = func(m, d, to = 0): if m not in ["ents", "fx", "held"]: (news if m == "toast" and " picked up " in d[0] else got).append([m, d, to])
	for i in 3: s.join(i + 1, "ABC"[i]).pos = s.terrain.at(Vector2(70, 70 + 2 * i))
	if calm: s.add_part("calm", Calm_.new())
	got.clear(); return s
func test_carry() -> void:
	var got := []; var s := carriers(got); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var c: Sim.P = s.players[3]; var part = s.parts.carry
	var of := func(m: String) -> Array: return got.filter(func(g): return g[0] == m).map(func(g): return g[1])
	var clean := func(p: Sim.P) -> bool: return p.on == 0 and p.seat == 0 and s.held_by(-p.peer).is_empty()
	s.request(1, "lift", [2]); ok(b.on == -1 and b.seat == 0, "lifted"); ok(got.is_empty(), "nobody is told more than `held`")
	s.request(3, "lift", [2]); s.request(3, "lift", [1]); s.request(2, "lift", [3]); s.request(1, "lift", [3]); s.request(1, "lift", [1]); ok(b.on == -1 and a.on == 0 and c.on == 0, "no second lift, no chain")
	for i in 5: s.request(2, "kick", [])
	ok(b.on == -1 and of.call("kicked") == [[2, 1], [2, 2], [2, 3], [2, 4], [2, 5]], "five kicks hold"); s.request(2, "kick", []); ok(clean.call(b) and of.call("kicked").size() == 5 and of.call("loose") == [[2]], "the sixth frees"); s.request(2, "kick", []); ok(of.call("kicked").size() == 5, "nothing to kick against")
	run(s, 5.8); s.request(1, "lift", [2]); ok(b.on == 0, "six seconds of rest"); run(s, 0.4); s.request(1, "lift", [2]); ok(b.on == -1, "and then again")
	run(s, 7.8); ok(b.on == -1, "held for 7.8 s"); run(s, 0.4); ok(clean.call(b) and of.call("loose").size() == 2, "free after 8 s"); s.request(1, "lift", [2]); ok(b.on == 0, "that is a rest too"); run(s, 6.2)
	# thrown
	got.clear(); s.request(1, "throw", [a.pos, Vector3.UP]); s.request(1, "set_down", [a.pos]); ok(got.is_empty(), "nobody to throw"); s.request(1, "lift", [2]); s.request(2, "throw", [b.pos, Vector3.UP]); ok(b.on == -1 and got.is_empty(), "not oneself")
	var at := a.pos + Vector3.UP * 1.5; var v := Vector3(0, 6, -14.2); s.request(1, "throw", [at, v]); ok(got == [["thrown", [2, 1, at, v], 0]] and clean.call(b) and b.pos == at, "thrown as asked: %s" % [got])
	b.pos = a.pos; got.clear(); s.request(1, "lift", [2]); ok(b.on == -1, "no rest after a throw"); s.request(1, "throw", [a.pos + Vector3(500, 0, 0), Vector3(900, 900, 0)]); var d: Array = of.call("thrown")[0]; ok(d[2].distance_to(a.pos) < 4.01 and d[3].is_equal_approx(Vector3(20, 10, 0)), "no throw across the map: %s" % [d])
	b.pos = a.pos; s.request(1, "lift", [2]); got.clear(); s.request(1, "throw", [at, Vector3(3, -9, 0)]); ok(of.call("thrown")[0][3] == Vector3(3, 0, 0), "never into the ground")
	for junk in [[], ["x"], [at], [at, "x"], [Vector3.INF, v], [at, Vector3(NAN, 0, 0)], [at, null]]: b.pos = a.pos; s.request(1, "lift", [2]); got.clear(); s.request(1, "throw", junk); ok(b.on == -1 and got.is_empty(), "nonsense: %s" % [junk])
	# set down
	for junk in [[], ["x"], [Vector3.INF]]: s.request(1, "set_down", junk); ok(b.on == -1, "nonsense: %s" % [junk])
	s.request(1, "set_down", [a.pos + Vector3(0, 0, 1)]); ok(clean.call(b) and b.pos == a.pos + Vector3(0, 0, 1) and got == [["rests", [2, 6.0], 0]], "set down just there, and all hear of the rest: %s" % [got]); s.request(1, "lift", [2]); ok(b.on == 0, "that is a rest too, or eight seconds would have no end"); run(s, 5.8); s.request(1, "lift", [2]); ok(b.on == 0, "just as long"); run(s, 0.4); s.request(1, "lift", [2]); ok(b.on == -1, "and up again"); s.request(1, "set_down", [a.pos + Vector3(0, 0, 300)]); ok(b.on == 0 and b.pos.distance_to(a.pos) < 4.01, "not far away"); run(s, 6.2)
	# who may not be lifted
	b.pos = a.pos + Vector3(4.4, 0, 0); s.request(1, "lift", [2]); ok(b.on == 0, "out of reach"); b.pos = a.pos + Vector3(2, 0, 0)
	for junk in [[], ["x"], [9], [0], [-2], [null], [2.5]]: s.request(1, "lift", junk); ok(clean.call(a) and clean.call(b) and clean.call(c), "nonsense: %s" % [junk])
	for q in [1, 2]:
		s.request(q, "fair", [false]); s.request(1, "lift", [2]); ok(b.on == 0, "%d has opted out" % q); s.request(q, "fair", [true]); s.request(1, "lift", [2]); ok(b.on == -1, "and in again"); s.request(q, "fair", [false]); s.tick(); ok(clean.call(b), "opting out frees"); s.request(q, "fair", [true])
	var h := s.spawn("harvester", Vector2(60, 60)); h.maxhp = 600.0; h.hp = 600.0
	for q: Sim.P in [a, b]: q.vehicle = h.id; s.request(1, "lift", [2]); ok(b.on == 0, "not with a vehicle"); q.vehicle = 0; q.worm = 77; s.request(1, "lift", [2]); ok(b.on == 0, "nor a serpent"); q.worm = 0; s.hold(q, h.id, 0); var from: int = q.on; s.request(1, "lift", [2]); ok(q.on == from and s.held_by(-1).is_empty(), "nor from a seat"); s.let_go(q); q.pos = s.terrain.at(Vector2(70, 70))
	# hit, fallen, gone
	for q: Sim.P in [a, b]: s.request(1, "lift", [2]); ok(b.on == -1, "up"); s.take_hit(q, 5.0, Vector2.ZERO, true, "parry"); ok(b.on == -1, "a parry hurts nobody"); s.take_hit(q, 5.0, Vector2.ZERO, true, ""); s.tick(); ok(clean.call(a) and clean.call(b), "%s is hit: both stand" % q.name)
	s.request(1, "lift", [2]); s.kill_player(a); s.tick(); ok(clean.call(a) and clean.call(b), "the carrier fell"); s.request(1, "lift", [2]); s.request(2, "lift", [1]); ok(a.on == 0 and b.on == 0, "nobody lifts the fallen for fun, nor do they lift"); s.request(1, "wake", []); run(s, 9.0)
	a.pos = b.pos; s.request(1, "lift", [2]); for i in 6: s.request(2, "kick", [])
	run(s, 6.2); s.request(1, "lift", [2]); s.leave(1); s.tick(); ok(clean.call(b), "the carrier left"); a = s.join(1, "A"); a.pos = b.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v]); s.request(1, "lift", [2]); s.leave(2); s.tick(); ok(s.held_by(-1).is_empty(), "the carried left")
	for k in ["chain", "rest", "row", "blame", "gone"]: ok(part.get(k).is_empty(), "nothing is kept of them in " + k)
	# help is no prank
	b = s.join(2, "B"); b.pos = a.pos; s.request(2, "fair", [false]); s.kill_player(b); b.dead = 1e9; ok(part.lift(a, b, true) and b.on == -1 and b.seat == Sim.HELPED, "the fallen are carried home, whatever they think of pranks"); got.clear(); for i in 9: s.request(2, "kick", [])
	run(s, 60.0); ok(b.on == -1 and of.call("kicked").is_empty() and of.call("loose").is_empty(), "as far as it takes"); s.request(1, "throw", [a.pos, v]); ok(b.on == -1, "and never thrown"); s.request(1, "set_down", [a.pos]); ok(b.on == 0 and not part.rest.has(2), "but set down, and help needs no rest"); c.pos = a.pos + Vector3(9, 0, 0); ok(not part.lift(a, c, true) and part.lift(a, b, true), "not from afar"); s.let_go(b)
	ok(part.keep().is_empty() and not s.to_save().parts.has("carry"), "nothing of it is saved")
## Twenty pieces of silver for a friend, once in two minutes, and they come back with everything they had.
## A prank says who did it, by name, to everybody, once. Help and what is refused say nothing.
func test_carry_news() -> void:
	var got := []; var news := []; var s := carriers(got, news); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var v := Vector3(0, 6, 0)
	s.request(1, "lift", [2]); ok(news == [["toast", ["A picked up B", "info"], 0]], "both names, to everybody, in the quiet list: %s" % [news])
	s.request(1, "lift", [2]); s.request(3, "lift", [2]); s.request(2, "lift", [1]); s.request(1, "throw", [a.pos, v]); s.request(2, "lay", []); ok(news.size() == 1 and b.on == 0, "nothing more for the throw, the stream or who came too late")
	for i in 5: b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v])
	ok(news.size() == 1, "caught and thrown again and again: said once"); b.pos = a.pos; s.request(3, "lift", [2]); ok(news.size() == 2 and news[1][1][0] == "C picked up B", "somebody else is news"); s.request(3, "throw", [a.pos, v])
	run(s, 6.2); b.pos = a.pos; s.request(1, "lift", [2]); ok(news.size() == 3, "and so is the same one after the rest"); s.request(1, "set_down", [a.pos]); s.request(1, "lift", [2]); ok(b.on == 0 and news.size() == 3, "not while they rest"); run(s, 6.2)
	s.request(2, "fair", [false]); s.request(1, "lift", [2]); s.request(2, "fair", [true]); s.rules.pranks = false; s.request(1, "lift", [2]); s.rules.pranks = true; b.pos = a.pos + Vector3(9, 0, 0); s.request(1, "lift", [2]); s.request(1, "lift", [9]); ok(b.on == 0 and news.size() == 3, "nor for who opted out, a world without pranks, or who is far away")
	b.pos = a.pos; ok(part.lift(a, b, true) and news.size() == 3, "help is no prank"); s.let_go(b); s.request(1, "lift", [2]); ok(news.size() == 4, "a prank again"); s.leave(1); ok(part.told.keys() == [[3, 2]], "nothing is kept of who left: %s" % [part.told])
## Lifted again within C.rest after a throw, by whomever: that is one prank, or two friends could keep a third in the air for ever.
func test_carry_chain() -> void:
	var C := Data.CARRY; var got := []; var news := []; var s := carriers(got, news); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var v := Vector3(0, 6, 0); var fall := 1.1   # so long a throw from the shoulder is in the air
	var of := func(m: String) -> Array: return got.filter(func(g): return g[0] == m).map(func(g): return g[1])
	var up := func(by: int) -> bool: b.pos = a.pos; s.request(by, "lift", [2]); return b.on == -by
	# as fast as they can for a minute: [longest stretch in somebody's hands or in the air, shortest freedom between two such, lifts]
	var minute := func(who: Array, hold: float) -> Array:
		var from := s.time; var stuck := -1.0; var free := s.time; var down := 0.0; var r := [0.0, 1e9, 0]; var next := 0; var since := 0.0
		while s.time < from + 60.0:
			if b.on < 0 and s.time - since >= hold: s.request(-b.on, "throw", [a.pos + Vector3.UP * 1.5, v]); down = s.time + fall
			elif b.on == 0 and s.time >= down and up.call(who[next % who.size()]):
				next += 1; r[2] += 1; since = s.time
				if stuck < 0.0: stuck = s.time; if r[2] > 1: r[1] = minf(r[1], s.time - free)
			run(s, 0.1)
			# free is who stands for a second and nobody has them again
			if stuck >= 0.0 and b.on == 0 and s.time >= down + 1.0: free = maxf(down, since); r[0] = maxf(r[0], free - stuck); stuck = -1.0
		if stuck >= 0.0: r[0] = maxf(r[0], s.time - stuck)
		return r
	for who in [[1, 3], [1]]:
		for hold in [0.0, 0.5, 2.0]:
			var r: Array = minute.call(who, hold); ok(r[2] > 3 and r[0] <= C.most + fall + 0.3 and r[1] >= C.rest - fall - 0.3, "%s, a throw every %.1f s for a minute: at most %.1f s without freedom, then at least %.1f s of it, %d lifts" % [who, hold, r[0], r[1], r[2]]); run(s, 14.0)
	# the time runs on from the first lift, in the air as well, and the kicks add up
	got.clear(); ok(up.call(1), "up"); for i in 3: s.request(2, "kick", [])
	run(s, 1.0); s.request(1, "throw", [a.pos, v]); run(s, 3.0); news.clear(); ok(up.call(3) and news.size() == 1 and news[0][1][0] == "C picked up B", "somebody else in the same prank is news"); s.request(2, "kick", []); s.request(2, "kick", []); ok(b.on == -3 and of.call("kicked").back() == [2, 5], "the kicks go on: %s" % [of.call("kicked")]); s.request(2, "kick", []); ok(b.on == 0 and of.call("loose") == [[2]], "the sixth of them all frees"); run(s, 5.8); ok(not up.call(1), "a rest after it"); run(s, 0.4)
	got.clear(); ok(up.call(1), "a new one"); s.request(2, "kick", []); ok(of.call("kicked") == [[2, 1]], "from the first kick: %s" % [of.call("kicked")]); run(s, 1.0); s.request(1, "throw", [a.pos, v]); run(s, 3.0); ok(up.call(3), "caught"); run(s, 3.8); ok(b.on == -3, "7.8 s after the first lift"); run(s, 0.4); ok(b.on == 0 and of.call("loose") == [[2]], "8 s, whoever holds them"); run(s, 6.2)
	# thrown just before the end: nobody until the rest after that throw is over. Who joins late is told as well
	ok(s.parts.carry.state().is_empty() and up.call(1), "forgotten, and up"); run(s, 7.5); s.request(1, "throw", [a.pos, v]); ok(up.call(3), "a last time"); s.request(3, "throw", [a.pos, v]); run(s, 0.8); ok(not up.call(1) and not up.call(3), "8 s are over")
	var told: Dictionary = s.welcome(4).stats.parts.carry; ok(told.get("rest", [[0, 0.0]])[0][0] == 2 and absf(told.get("rest", [[0, 0.0]])[0][1] - 5.2) < 0.2 and not told.has("chain"), "who, and how long yet: %s" % [told])
	c_help(s, part, a, b); run(s, 4.9); ok(not up.call(1), "not before 6 s"); run(s, 0.5); ok(up.call(1), "and then again"); s.request(1, "throw", [a.pos, v]); run(s, 6.2); ok(part.chain.is_empty(), "nothing is kept")
	# a blow or opting out in between ends no prank, or it would start anew
	ok(up.call(1), "up"); run(s, 7.0); s.take_hit(b, 1.0, Vector2.ZERO, true, ""); ok(b.on == 0 and up.call(3), "hit and lifted again"); run(s, 1.2); ok(b.on == 0 and of.call("loose").size() > 0 and not up.call(1), "the same 8 s"); run(s, 6.2)
	# a throw the host refuses is answered, or the thrower would watch it to its end
	ok(up.call(1), "up"); got.clear(); s.take_hit(b, 1.0, Vector2.ZERO, true, ""); s.request(1, "throw", [a.pos, v, 2]); ok(of.call("missed") == [[2]] and got.filter(func(g): return g[0] == "missed")[0][2] == 1 and of.call("thrown").is_empty(), "told that it never was: %s" % [got])
	got.clear(); ok(up.call(1), "up again"); s.request(1, "throw", [a.pos, v, 3]); ok(b.on == -1 and of.call("missed") == [[3]], "another one than they think"); s.request(1, "throw", [a.pos, v, 2]); ok(b.on == 0 and of.call("thrown").size() == 1, "the right one")
## The rest after a prank doubles with every one that follows within a minute. However many want it, and however they do it, nobody loses an evening to them.
func test_carry_rests() -> void:
	var C := Data.CARRY; var got := []; var s := carriers(got, [], false); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var spot := a.pos; s.join(4, "Dan")
	var up := func(by: int) -> bool: b.pos = a.pos; s.players[by].pos = a.pos; s.request(by, "lift", [2]); return b.on == -by
	var strike := func(by: int) -> bool:
		for i in [1, 3, 4]: s.players[i].pos = spot + (Vector3.ZERO if i == by else Vector3(0.3 * (i - 2), 0, 0.5))
		b.pos = spot + Vector3(0, 0, -1); got.clear(); s.request(by, "smite", [0.0, [], []]); return got.any(func(g): return g[0] == "smitten" and g[2] == 2)
	# seconds of rest until somebody has them again
	var till := func(what: Callable) -> float:
		var from := s.time; while s.time < from + 130.0 and not what.call(1): run(s, 0.1)
		return s.time - from
	var put := func() -> void: s.request(1, "set_down", [b.pos])
	ok(up.call(1), "up"); for n in [6, 12, 24, 48, 96, 96]: put.call(); ok(absf(part.state().rest[0][1] - n) < 0.01 and s.welcome(4).stats.parts.carry.rest[0] == part.state().rest[0] and absf(got.filter(func(g): return g[0] == "rests" and g[1][0] == 2 and g[2] == 0).back()[1][1] - n) < 0.01, "all are told of %d s: %s" % [n, part.state()]); var t: float = till.call(up); ok(absf(t - n) < 0.21, "%d s of rest: %.1f" % [n, t])
	put.call(); run(s, 96.0 + 59.0); ok(up.call(1), "59 s of peace"); put.call(); ok(absf(till.call(up) - 96.0) < 0.21, "are not enough"); put.call(); run(s, 96.0 + 60.1); ok(up.call(1), "after a minute"); put.call(); ok(absf(till.call(up) - 6.0) < 0.21, "it begins at 6 s again"); part.row.clear(); part.rest.clear()
	# whatever ends it: the kicks, the time, a throw nobody follows, a blow, the sale, a chariot or a serpent, which only count
	var ends := {kicks = func(): for i in C.kicks: s.request(2, "kick", []), time = func(): run(s, C.most + 0.1), thrown = func(): s.request(1, "throw", [a.pos, Vector3.UP * 6.0]); run(s, C.rest + 0.1)}
	if b.on == 0: up.call(1)
	for k: String in ends:
		ends[k].call(); ok(b.on == 0 and part.row[2][0] == 1, "%s: one rest: %s" % [k, part.row]); till.call(up)
		put.call(); ok(part.row[2][0] == 2, "and two"); part.row.clear(); part.rest.clear(); up.call(1)
	put.call(); part.row.clear(); part.rest.clear(); part.count(b); run(s, C.rest + 0.1); ok(part.row[2][0] == 1 and not part.weary(b), "counted, and free after 6 s"); part.count(b); run(s, C.rest + 0.1); ok(part.row[2][0] == 2 and part.weary(b), "but not the next time"); run(s, 5.7); ok(part.weary(b), "until 12 s"); run(s, 0.4); ok(not part.weary(b), "are over")
	# nobody was lifted: blows alone
	part.row.clear(); part.rest.clear(); part.chain.clear(); ok(strike.call(1), "struck"); run(s, 6.1); ok(strike.call(3), "one blow, six seconds"); run(s, 6.1); ok(part.weary(b) and not strike.call(4), "then twelve"); run(s, 5.7); ok(not strike.call(4), "all of them"); run(s, 0.4); ok(strike.call(4), "and over")
	# help is no prank and asks for no rest
	part.row.clear(); part.rest.clear(); part.chain.clear(); b.pos = a.pos; a.pos = spot; ok(part.lift(a, b, true) and part.chain.is_empty(), "borne"); run(s, 3.0); s.request(1, "set_down", [b.pos]); ok(part.row.is_empty() and part.rest.is_empty(), "and nothing counted")
	# sold: from the landing on
	var tower := s.fac.add("seller", Vector2i(40, 40), 0); up.call(1); put.call(); rested_(part); up.call(1); b.pos = s.terrain.at(tower.center() + Vector2(6, 0)); s.request(1, "throw", [a.pos, Vector3.UP]); b.pos = s.terrain.at(tower.center() + Vector2(6, 0)); s.request(2, "sell", [tower.id]); ok(part.gone.has(2), "sold"); run(s, C.gone + 0.05)
	ok(part.row[2][0] == 2 and absf(part.rest[2] - s.time - C.fall - 12.0) < 0.15, "one prank with the throw before it, and the rest begins on the ground: %s, %.1f" % [part.row, part.rest[2] - s.time])
## Going does not shorten a rest, nor does a save, a garden further on or a prank that was going on.
func test_carry_rests_stay() -> void:
	var got := []; var s := carriers(got, [], false); s.leave(2); var id := "00112233445566aa"; var b := s.join(2, "Bo", id); var a: Sim.P = s.players[1]; var part = s.parts.carry; b.fair = true; run(s, 0.1)
	var put := func() -> void: b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "set_down", [b.pos])
	for i in 3: put.call(); rested_(part)
	put.call(); run(s, 8.0); s.leave(2); ok(not part.rest.has(2), "gone"); run(s, 10.0); b = s.join(5, "Bo", id); b.fair = true; ok(absf(part.rest[5] - s.time - 30.0) < 0.2 and part.row[5][0] == 4 and part.weary(b), "18 of 48 s later: %s" % [part.state()]); ok(s.welcome(5).stats.parts.carry.rest[0][0] == 5, "and who comes hears it")
	b = s.join(6, "Bo", id); ok(part.rest.has(6) and not part.rest.has(5), "their game crashed and nobody had noticed")
	var o := again_(s); var p := o.join(9, "Bo", id); ok(absf(o.parts.carry.rest.get(9, 0.0) - o.time - 30.0) < 0.2 and o.parts.carry.row[9][0] == 4, "saved: %s" % [o.parts.carry.state()]); var no := o.join(10, "Cy"); ok(not o.parts.carry.weary(no) and o.parts.carry.weary(p), "theirs alone")
	var n: Sim = s.parts.flood.heir(); n.join(6, "Bo", "", s.players[6]); ok(absf(n.parts.carry.rest.get(6, 0.0) - n.time - 30.0) < 0.2, "in the next garden, too")
	# in the middle of it
	part.row.clear(); part.rest.clear(); b = s.players[6]; b.fair = true; b.pos = a.pos; s.request(1, "lift", [6]); ok(b.on == -1, "up"); run(s, 1.0); s.leave(6); b = s.join(7, "Bo", id); ok(absf(part.rest.get(7, 0.0) - s.time - 6.0) < 0.2, "out of a prank: %s" % [part.state()])
	run(s, 70.0); s.leave(7); ok(part.keep().is_empty(), "and nothing is kept for ever: %s" % [part.keep()])
	for bad in [{away = 3}, {away = {x = 1}}, {away = {x = [1]}}, {away = {x = [INF, NAN, 3]}}, {away = {x = [1e9, 99, 1e9]}}, {away = {3: [1.0, 1, 1.0]}}]: part.take(bad); part.away.clear()
	part.take({away = {b.id: [1e9, 99, 1e9]}}); b = s.join(8, "Bo", id); ok(part.rest.get(8, 0.0) <= s.time + 96.0, "no save makes anybody untouchable")
## Whoever plays keeps the six seconds, and what happens in a game counts for nothing outside it. Nor does the time in there: what was left of a rest
## is left after it, and so is what was left of the minute of peace.
func test_carry_rests_play() -> void:
	var s := seventh(3); var part = s.parts.carry; for p: Sim.P in s.players.values(): p.fair = true
	var b: Sim.P = s.players[2]
	var put := func(s_: Sim) -> bool: var a: Sim.P = s_.players[1]; var q: Sim.P = s_.players[2]; q.pos = a.pos; s_.request(1, "lift", [2]); var was := q.on == -1; s_.request(1, "set_down", [q.pos]); return was
	for i in 4: ok(put.call(s), "a prank before it"); rested_(part)
	ok(put.call(s) and part.rest[2] - s.time > 90.0, "a long rest"); var row: Array = part.row[2].duplicate(); var from := s.time; play(s, "hide"); from += Data.GAMES.soon; ok(not part.weary(b), "in the game it is six seconds")
	for i in 3: ok(put.call(s) and absf(part.rest[2] - s.time - 6.0) < 0.01, "as before, and six again: %.1f" % (part.rest[2] - s.time)); run(s, 6.2)
	ok(part.row[2][0] == row[0], "none of it is counted: %s" % [part.row]); var had: float = row[1] - from; var left := func(s_: Sim, k: int) -> float: return s_.parts.carry.rest.get(k, 0.0) - s_.time
	var o := again_(s); var c := o.join(2, "B"); ok(absf(o.parts.carry.rest.get(2, 0.0) - o.time - had) < 0.3 and o.parts.carry.weary(c), "a save in the middle of it has all that was left: %s of %.1f" % [o.parts.carry.state(), had])
	run(s, 100.0); s.request(2, "game_leave", []); run(s, 0.1); ok(absf(left.call(s, 2) - had) < 0.4 and part.weary(b) and not put.call(s), "and so have they after it: %.1f of %.1f s" % [left.call(s, 2), had])
	run(s, had + 0.3); ok(put.call(s) and part.row[2][0] == row[0] + 1 and left.call(s, 2) > 95.0, "then the row goes on: %s" % [part.row])
	# gone in the middle of a game, and a minute of peace that a game interrupts
	s = seventh(3); part = s.parts.carry; for p: Sim.P in s.players.values(): p.fair = true
	put.call(s); rested_(part); put.call(s); rested_(part); put.call(s); play(s, "hide"); run(s, 30.0); s.leave(2); b = s.join(4, "B"); b.fair = true; ok(left.call(s, 4) > 19.5, "who goes keeps it as well: %.1f" % left.call(s, 4))
	s = seventh(3); part = s.parts.carry; for p: Sim.P in s.players.values(): p.fair = true
	put.call(s); run(s, 36.0); play(s, "hide"); run(s, 50.0); s.request(2, "game_leave", []); run(s, 1.0); put.call(s); ok(part.row[2][0] == 2, "half a minute of peace before the game is not a whole one after it: %s" % [part.row])
## What it comes to: three against one who does nothing, and two who like it.
func test_carry_evening() -> void:
	for hold in [99.0, 2.0, 0.5]:
		var s := carriers([], [], false); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; s.join(4, "Dan"); s.players[4].fair = true; var held := 0.0; var since := 0.0; var down := -1.0; var lifts := 0
		while s.time < 600.0:
			if b.on < 0 and s.time - since >= hold: s.request(-b.on, "throw", [a.pos, Vector3(0, 6, 0)]); down = s.time + 1.1
			for by in [1, 3, 4]:
				if b.on == 0 and s.time >= down: s.players[by].pos = a.pos; b.pos = a.pos; s.request(by, "lift", [2]); if b.on: since = s.time; lifts += 1
			held += 0.1 if b.on < 0 or s.time < down else 0.0; s.tick()
		print("  three against one, thrown after %.1f s: held for %.0f of 600 s, %d lifts" % [hold, held, lifts]); ok(held > 30.0 and held < 110.0, "well under a fifth: %.0f s" % held)
	var s := carriers([], [], false); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var throws := 0; var next := 0.0
	while s.time < 300.0:
		if s.time >= next: for q in [[a, b], [b, a]]:
			if a.on == 0 and b.on == 0: q[1].pos = q[0].pos; s.request(q[0].peer, "lift", [q[1].peer]); if q[1].on: s.tick(); s.request(q[0].peer, "throw", [q[0].pos, Vector3(0, 6, 0)]); throws += 1; next = s.time + 2.5; break
		s.tick()
	print("  two friends, turn about: %d throws in 5 minutes" % throws); ok(throws > 20, "%d throws" % throws)
## A lift and a throw between two ticks counts as well, or whoever is quick enough starts anew every time.
## Whoever is lifted with the stone in hand keeps it, whatever happens to them, until somebody throws them.
func test_carry_stone() -> void:
	var got := []; var s := carriers(got); var b: Sim.P = s.players[2]; var part = s.parts.carry; var t = s.parts.tablets; Stage.belt(s, "belt1", Vector2i(200, 0), Vector2i(202, 0)); t._add(Pattern.take(s.fac, Rect2i(200, 0, 3, 1)), "A")
	var broke := func() -> int: return got.filter(func(g): return g[0] == "tablet_broke").size()
	s.request(2, "tablet_up", [1]); ok(t.up == {2: 1}, "in their hands"); s.request(1, "lift", [2]); run(s, 1.0); ok(b.on == -1 and t.up == {2: 1}, "on a shoulder they still hold it"); s.request(1, "set_down", [b.pos]); run(s, 0.5); ok(b.on == 0 and t.up == {2: 1} and t.list[0].whole and broke.call() == 0, "set down gently they keep it")
	run(s, 6.0); s.request(1, "lift", [2]); run(s, 0.5); s.request(1, "throw", [b.pos, Vector3(0, 6, -11), 2]); ok(t.up.is_empty() and not t.list[0].whole and broke.call() == 1, "thrown it breaks: %s, %d" % [t.up, broke.call()]); run(s, 1.0); ok(broke.call() == 1, "once")
	run(s, 6.0); t.list[0].whole = true; s.request(2, "tablet_up", [1]); s.request(1, "lift", [2]); run(s, 0.5); for i in Data.CARRY.kicks: s.request(2, "kick", [])
	run(s, 0.5); ok(b.on == 0 and t.up == {2: 1} and t.list[0].whole, "who breaks free keeps it"); run(s, 6.0); s.request(1, "lift", [2]); run(s, 0.3); var n: int = broke.call(); s.kill_player(b); run(s, 0.3); ok(b.on == 0 and t.up.is_empty() and not t.list[0].whole and broke.call() == n + 1, "who falls up there breaks it, once: %d" % (broke.call() - n))
func test_carry_quick() -> void:
	var C := Data.CARRY; var s := carriers([]); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var from := s.time; var last := from; var by := 1; var n := 0; var most := 0.0; var free := s.time
	while s.time < from + 60.0:
		b.pos = a.pos; s.request(by, "lift", [2])
		if b.on:
			if s.time - last > 3.0: free = s.time
			last = s.time; most = maxf(most, last - free); s.request(by, "throw", [a.pos, Vector3(0, 6, 0), 2]); by = 4 - by; n += 1
		run(s, 0.9)
	ok(n > 20 and most <= C.most, "thrown %d times in a minute, before any tick: %.1f s in one go" % [n, most])
	# help is no part of the prank: neither does its time count, nor does it end
	run(s, 14.0); var up := func(q: int) -> bool: b.pos = a.pos; s.request(q, "lift", [2]); return b.on == -q
	ok(up.call(1), "up"); run(s, 2.0); s.request(2, "kick", []); s.request(1, "throw", [a.pos, Vector3(0, 6, 0)]); run(s, 1.0); b.pos = a.pos; ok(part.lift(a, b, true), "help"); run(s, 20.0)
	var told: Array = part.state().chain[0]; ok(absf(told[1] - 3.0) < 0.2 and told[2] == 1 and absf(told[3] - 5.0) < 0.2, "after 20 s of help it stands where it stood: %s" % [told]); s.request(1, "set_down", [a.pos]); ok(up.call(3), "lifted again"); run(s, 4.8); ok(b.on == -3, "7.8 s without the help"); run(s, 0.4); ok(b.on == 0 and not up.call(1), "8 s: free")
## Help in the middle of it is still help.
func c_help(s: Sim, part: Part, a: Sim.P, b: Sim.P) -> void: b.pos = a.pos; ok(part.lift(a, b, true), "help comes at any time"); s.request(1, "set_down", [a.pos]); ok(b.on == 0, "and is over when they are set down")
func test_sold() -> void:
	var got := []; var s := carriers(got); var told := Probe_.new(); s.add_part("probe", told); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry
	var of := func(m: String) -> Array: return got.filter(func(g): return g[0] == m).map(func(g): return g[1])
	var said := func() -> Array: return of.call("toast").map(func(t): return t[0])
	var tower := s.fac.add("seller", Vector2i(40, 40), 0); var mast := s.fac.add("mast", Vector2i(30, 45), 0); s.fac.add("mast", Vector2i(60, 60), 0); var crate := s.fac.add("crate", Vector2i(48, 40), 0); var near := s.terrain.at(tower.center() + Vector2(6, 0)); var v := Vector3(0, 6, 5)
	var silver: int = Data.CARRY.silver; b.pack = {plate = 7}; b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v]); ok(told.told.back() == ["thrown", "A", ["B"]], "who threw whom"); b.pos = near; got.clear(); var had := s.credits; var from := s.time
	for junk in [[], ["x"], [999], [null], [crate.id], [mast.id]]: s.request(2, "sell", junk); ok(got.is_empty() and s.credits == had, "nonsense: %s" % [junk])
	b.pos = s.terrain.at(tower.center() + Vector2(14.1, 0)); s.request(2, "sell", [tower.id]); ok(got.is_empty(), "from 10 m away"); b.pos = near; b.dead = 5.0; s.request(2, "sell", [tower.id]); b.dead = 0.0; s.hold(b, -1, 0); s.request(2, "sell", [tower.id]); s.let_go(b, near); b.vehicle = 9; s.request(2, "sell", [tower.id]); b.vehicle = 0; ok(got.is_empty() and s.credits == had, "not the fallen, the carried nor who drives")
	s.request(2, "sell", [tower.id]); ok(s.credits == had + silver and silver == 20, "twenty for the crew"); ok(of.call("sold") == [[2, "A", tower.id]] and said.call() == ["And A sold B for twenty pieces of silver."] and of.call("ach").is_empty(), "everybody hears who did it: %s" % [got]); ok(got.all(func(g): return g[2] == 0), "everybody"); ok(told.told.back() == ["friend_sold", "A", ["B"]], "worth telling")
	s.request(2, "sell", [tower.id]); a.pos = near; s.request(1, "lift", [2]); s.request(2, "lift", [1]); ok(of.call("sold").size() == 1 and of.call("spat").is_empty() and b.on == 0 and a.on == 0, "whoever is gone is gone"); got.clear()
	# nothing reaches them on the way, whatever their own machine thinks
	for how in ["", "block", "parry"]: s.take_hit(b, 60.0, Vector2.ZERO, false, how)
	s.request(2, "took", [400.0, Vector2.ZERO, true, ""]); s.hurt_player(b, 400.0, Vector2.ZERO); s.trust = true; s.hurt_player(b, 400.0, Vector2.ZERO); s.trust = false
	ok(b.hp == Data.PLAYER_HP and b.dead == 0.0 and b.parries == 0 and b.pack == {plate = 7} and got.is_empty(), "nobody is hurt on the way: %s" % [got])
	run(s, 2.8); ok(of.call("thrown").is_empty(), "for three seconds"); run(s, 0.4); var m := mast.center(); var top := Vector3(m.x, s.terrain.height(m.x, m.y) + 60.0, m.y); ok(of.call("thrown") == [[2, 0, top, Vector3.ZERO]] and b.pos == top, "out of the sky over the first mast: %s" % [got]); ok(b.pack == {plate = 7} and b.hp == Data.PLAYER_HP, "with all they had"); s.take_hit(b, 5.0, Vector2.ZERO, true, ""); ok(b.hp == Data.PLAYER_HP - 5.0, "and then the world is as hard as ever"); b.hp = Data.PLAYER_HP; ok(told.told.back()[0] == "friend_sold", "nobody threw them")
	# once in two minutes, whoever they are by then
	b.pos = near; got.clear(); run(s, from + 60.0 - s.time); had = s.credits; s.request(2, "sell", [tower.id]); ok(of.call("spat") == [[tower.id]] and got[-1][2] == 2 and s.credits == had, "spat out: %s" % [got]); s.leave(2); b = s.join(2, "B"); b.pos = near; got.clear(); s.request(2, "sell", [tower.id]); ok(of.call("spat").size() == 1 and of.call("sold").is_empty(), "coming back makes nobody new")
	a.pos = near; s.request(1, "lift", [2]); s.request(1, "set_down", [near]); run(s, from + 119.0 - s.time); got.clear(); had = s.credits; s.request(2, "sell", [tower.id]); ok(of.call("spat").size() == 1 and s.credits == had, "not after 119 s"); run(s, from + 121.0 - s.time); had = s.credits; s.request(2, "sell", [tower.id]); ok(s.credits == had + silver and of.call("sold") == [[2, "A", tower.id]], "after 121 s, and whoever set them down did it")
	run(s, 125.0); b.pos = near; got.clear(); s.request(2, "sell", [tower.id]); ok(of.call("sold") == [[2, "", tower.id]] and said.call() == ["And they sold B for twenty pieces of silver."], "the blame is two minutes old: %s" % [got]); ok(told.told.back() == ["friend_sold", "", ["B"]], "nobody's deed")
	# oneself
	run(s, 130.0); b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "throw", [a.pos, v]); s.request(2, "lay", []); b.pos = near; got.clear(); s.fac.remove(mast); for x: Factory.B in s.fac.machines.duplicate(): if x.type == "mast": s.fac.remove(x)
	s.request(2, "sell", [tower.id]); ok(of.call("sold") == [[2, "", tower.id]] and got.any(func(g): return g == ["ach", "self_sold", 2]), "a deed of one's own"); run(s, 3.2); var o := s.home(); ok(of.call("thrown") == [[2, 0, Vector3(o.x, s.terrain.height(o.x, o.y) + 60.0, o.y), Vector3.ZERO]], "without a mast above home: %s" % [of.call("thrown")])
	# whoever falls or leaves meanwhile, and whoever they had on their shoulder
	run(s, 130.0); var c: Sim.P = s.players[3]; b.pos = near; c.pos = near; s.request(2, "lift", [3]); ok(c.on == -2, "up"); s.request(2, "sell", [tower.id]); ok(c.on == 0, "nobody is sold along with them"); got.clear(); s.kill_player(b); run(s, 4.0); ok(of.call("thrown").is_empty() and part.gone.is_empty(), "the fallen stay where they are")
	c.pos = near; s.request(3, "sell", [tower.id]); s.leave(3); run(s, 4.0); ok(of.call("thrown").is_empty() and part.gone.is_empty(), "who left does not come down")
	# the way home is no part of the rest, and another name earns nothing new
	b = s.join(2, "Zadok"); b.pos = near; a.pos = near; s.request(2, "sell", [tower.id]); ok(part.gone.has(2), "sold"); run(s, Data.CARRY.gone + 0.1); from = s.time + Data.CARRY.fall; ok(part.gone.is_empty(), "on the way down")
	for q in [["in the air", -0.2], ["when they land", 0.1], ["5.7 s after it", 5.7]]: run(s, from + q[1] - s.time); b.pos = near; s.request(1, "lift", [2]); ok(b.on == 0, "nobody lifts them " + q[0])
	run(s, 0.6); s.request(1, "lift", [2]); ok(b.on == -1, "after 6 s on the ground they do"); s.let_go(b); s.leave(2); got.clear(); had = s.credits
	for name in ["D", "E", "F"]:
		s.trust = true; var id := "%016x" % 5; var d := s.join(7, name, id); d.pos = near; s.request(7, "sell", [tower.id]); s.leave(7)
	ok(of.call("sold").size() == 1 and of.call("spat").size() == 2, "three names on one machine are sold once: %d" % of.call("sold").size())
	for name in ["G", "H"]: var d := s.join(7, name, "%016x" % (9 + name.unicode_at(0))); d.pos = near; s.request(7, "sell", [tower.id]); s.leave(7)
	ok(of.call("sold").size() == 3, "two people are two")
## The jawbone. Ada stands 2 m south of Bo and looks at him, on open rock.
func smiters(got: Array) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.emit = func(m, d, p = 0): if m == "smitten" or m == "toast" and "jawbone" in d[0]: got.append([m, d, p])
	s.join(1, "Ada").pos = s.terrain.at(Vector2(60, 60)); s.join(2, "Bo").pos = s.terrain.at(Vector2(60, 58)); s.add_part("calm", Calm_.new()); got.clear(); return s
func test_jawbone() -> void:
	var got := []; var s := smiters(got); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var told := Probe_.new(); s.add_part("probe", told); var bone: Jawbone = s.parts.jawbone; b.pack = {plate = 3}
	s.request(1, "smite", [0.0, [], []]); var v: Vector3 = got[0][1][2]
	ok(got[0][0] == "smitten" and got[0][2] == 2 and is_equal_approx(Vector2(v.x, v.z).length(), 14.0) and v.y == 8.0 and v.z < 0.0, "14 away and 8 up"); ok(got[0][1][0] == 1 and got[0][1][1] == a.p2() and not got[0][1][3], "and who it was: %s" % [got[0]])
	ok(got[1][1][0] == "Ada smote Bo with the jawbone of an ass." and got[1][2] == 0 and b.hp == 100.0 and b.water == 100.0 and b.pack == {plate = 3}, "said by name to everybody, unhurt"); ok(s.slow_state().parts.jawbone == {rest = [[2, 5.0]]}, "nobody is shown a blow that will not come: %s" % [s.slow_state().parts.get("jawbone")]); ok(told.told.slice(-2) == [["swung", "Ada", [0.0]], ["smote", "Ada", ["Bo"]]], "worth telling: %s" % [told.told])
	got.clear(); run(s, 4.0); s.request(1, "smite", [0.0, [], []]); ok(got.is_empty() and told.told.back()[0] == "swung", "five seconds of rest"); run(s, 1.2); ok(not s.slow_state().parts.has("jawbone"), "over"); s.request(1, "smite", [0.0, [], []]); ok(got.size() == 2, "and again")
	got.clear(); told.told.clear(); run(s, 6.0); b.block = true; b.block_t = 0.1; b.yaw = PI; s.request(1, "smite", [0.0, [], []])
	ok(got[0][2] == 1 and got[0][1][2].z > 0.0 and got[0][1][3] and got[0][1][0] == 2, "a parry throws the striker"); ok(got.size() == 2 and got[1][1][0] == "Bo turned the jawbone upon Ada." and told.told.back() == ["smote", "Bo", ["Ada"]], "and is said the other way round: %s" % [got])
	for q in [["too late", 1.0, PI], ["from behind", 0.1, 0.0]]: run(s, 13.0); got.clear(); b.block_t = q[1]; b.yaw = q[2]; s.request(1, "smite", [0.0, [], []]); ok(got.size() == 2 and got[0][2] == 2, "a guard %s stops nothing" % q[0])
	b.block = false
	# whom it does not meet
	var refused := func(why: String, yaw := 0.0) -> void: got.clear(); s.request(1, "smite", [yaw, [2], []]); ok(got.is_empty(), why); run(s, 0.5)
	run(s, 13.0); refused.call("behind the striker", PI); refused.call("just outside the arc", 1.38); b.pos = s.terrain.at(Vector2(60, 56.6)); refused.call("3.4 m away"); b.pos = s.terrain.at(Vector2(60, 58))
	var wall := s.fac.add("panel", Vector2i(30, 30), 1); refused.call("through a wall"); s.fac.remove(wall)
	b.fair = false; refused.call("opted out"); b.fair = true; a.fair = false; refused.call("nor by who opted out"); a.fair = true; s.rules.pranks = false; refused.call("a world without pranks"); s.rules.pranks = true
	var h := s.spawn("harvester", Vector2(80, 60)); h.maxhp = 600.0; h.hp = 600.0
	for q: Sim.P in [a, b]:
		var at := q.pos; q.vehicle = h.id; refused.call("%s drives" % q.name); q.vehicle = 0; q.worm = 77; refused.call("%s rides" % q.name); q.worm = 0; s.hold(q, h.id, 0); a.pos = s.terrain.at(Vector2(60, 60)); b.pos = s.terrain.at(Vector2(60, 58)); s.request(1, "smite", [0.0, [2], []]); ok(got.is_empty(), "%s sits on something" % q.name); s.let_go(q); q.pos = at; run(s, 0.5)
		s.kill_player(q); refused.call("%s has fallen" % q.name); q.dead = 0.0; q.hp = 100.0
	s.gear = {}; told.told.clear(); refused.call("without the gear"); ok(told.told.is_empty(), "not even a swing"); s.gear["Ada"] = ["jawbone"]
	for junk in [[], [0.0], [0.0, []], ["x", [], []], [NAN, [], []], [0.0, 2, 3], [null, null, null]]: s.request(1, "smite", junk); ok(got.is_empty(), "nonsense: %s" % [junk])
	s.request(1, "smite", [1.36, [], []]); ok(got.size() == 2, "inside the arc"); run(s, 13.0); got.clear(); told.told.clear(); a.pos = b.pos; s.request(1, "smite", [PI, [], []]); s.request(1, "smite", [PI, [], []]); ok(got[0][1][2].z > 13.9 and told.told.size() == 2, "standing in one place: where the striker looks, and one swing at a time")
	s.leave(1); ok(bone._swung.is_empty(), "nothing is kept of who left"); s.leave(2); ok(bone._rest.is_empty() and not s.to_save().parts.has("jawbone"), "nor saved")
## Online the one who is struck says whether they parried. One line at most, whatever becomes of their word.
func test_jawbone_trust() -> void:
	var got := []; var s := smiters(got); s.trust = true; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var bone: Jawbone = s.parts.jawbone; var told := Probe_.new(); s.add_part("probe", told)
	var smite := func(peers: Array) -> void: run(s, 13.0); got.clear(); told.told.clear(); s.request(1, "smite", [0.0, peers, []])
	var smotes := func() -> int: return told.told.filter(func(t): return t[0] == "smote").size()
	smite.call([2]); ok(got.size() == 1 and got[0][0] == "smitten" and smotes.call() == 0, "no word before they have answered"); s.request(2, "smitten_as", [7, ""]); s.request(1, "smitten_as", [2, ""]); s.request(2, "smitten_as", [1, "x"]); ok(got.size() == 1, "not by another, of another or in other words")
	s.request(2, "smitten_as", [1, ""]); ok(got.size() == 2 and got[1][1][0] == "Ada smote Bo with the jawbone of an ass." and smotes.call() == 1, "now"); s.request(2, "smitten_as", [1, ""]); s.request(2, "smitten_as", [1, "parry"]); ok(got.size() == 2 and smotes.call() == 1, "once")
	smite.call([2]); s.request(2, "smitten_as", [1, "parry"]); ok(got.size() == 3 and got[1][0] == "smitten" and got[1][2] == 1 and got[1][1][0] == 2 and got[1][1][1] == b.p2() and got[1][1][2].is_equal_approx(Vector3(0, 8, 14)) and got[1][1][3] and got[2][1][0] == "Bo turned the jawbone upon Ada.", "parried: %s" % [got]); s.request(1, "smitten_as", [2, ""]); s.request(1, "smitten_as", [2, "parry"]); ok(got.size() == 3, "a parry is not parried")
	smite.call([2]); run(s, 4.0); ok(bone._open.is_empty(), "no answer for 4 s"); s.request(2, "smitten_as", [1, ""]); ok(got.size() == 1, "then it says nothing")
	# somebody opts out, falls or leaves, or the rule goes, before the answer
	var ends := {"the struck opts out": func(): b.fair = false, "the striker opts out": func(): a.fair = false, "the rule goes": func(): s.rules.pranks = false, "the struck falls": func(): b.dead = 5.0, "the striker falls": func(): a.dead = 5.0}
	for why in ends:
		for answered in [true, false]:
			smite.call([2]); ok(bone._open.size() == 1, "open"); ends[why].call()
			if answered: s.request(2, "smitten_as", [1, "parry"])
			else: s.tick()
			ok(got.size() == 1 and smotes.call() == 0 and bone._open.is_empty(), "%s: no line and no way back" % why); a.fair = true; b.fair = true; s.rules.pranks = true; a.dead = 0.0; b.dead = 0.0
	smite.call([2]); s.leave(1); ok(bone._open.is_empty(), "the striker left"); s.request(2, "smitten_as", [1, "parry"]); ok(got.size() == 1, "nobody to throw"); a = s.join(1, "Ada"); a.pos = s.terrain.at(Vector2(60, 60)); smite.call([2]); s.leave(2); ok(bone._open.is_empty() and got.size() == 1, "the struck left"); b = s.join(2, "Bo"); b.pos = s.terrain.at(Vector2(60, 58))
	# the striker's machine says whom it met, within reason
	smite.call([]); ok(got.is_empty(), "a miss is a miss"); b.pos = s.terrain.at(Vector2(60, 71)); smite.call([2]); ok(got.size() == 1, "11 m on a slow line"); b.pos = s.terrain.at(Vector2(60, 80)); smite.call([2, 9, -1, "x", null]); ok(got.is_empty(), "nobody 20 m away, and no strangers")
	b.pos = s.terrain.at(Vector2(60, 58)); b.fair = false; smite.call([2]); ok(got.is_empty(), "nobody who is still loading")
## One swing at several friends is one line, whenever their machines answer. Whoever sits on something by then is not spoken of.
func test_jawbone_many() -> void:
	var got := []; var s := smiters(got); s.trust = true; var a: Sim.P = s.players[1]; var fx := []; s.emit = func(m, d, p = 0):
		if m == "toast" and "jawbone" in d[0]: got.append(d[0])
		elif m == "fx" or m == "smitten": fx.append([m, d, p])
	for i in [3, 4]: s.join(i, ["Cid", "Dan"][i - 3]).pos = s.terrain.at(Vector2(60, 58))
	var smite := func() -> void: run(s, 13.0); got.clear(); fx.clear(); s.request(1, "smite", [0.0, [2, 3, 4], []])
	var say := func(who: int, how := "") -> void: s.request(who, "smitten_as", [1, how])
	smite.call(); for i in [2, 3, 4]: ok(got.is_empty(), "not yet"); say.call(i)
	ok(got == ["Ada smote Bo, Cid and Dan with the jawbone of an ass."], "one line for all: %s" % [got]); ok(fx.filter(func(f): return f[0] == "fx" and f[1][0] == "smite" and f[2] == -1).map(func(f): return f[1][2]) == [2, 3, 4], "everybody else sees each blow: %s" % [fx]); run(s, 4.0); ok(got.size() == 1, "once")
	smite.call(); say.call(2); say.call(4); run(s, 0.8); ok(got.is_empty(), "waiting for Cid"); run(s, 0.35); ok(got == ["Ada smote Bo and Dan with the jawbone of an ass."], "a second at most: %s" % [got]); say.call(3); ok(got.size() == 2 and got[1] == "Ada smote Cid with the jawbone of an ass.", "who answers late is named as well: %s" % [got])
	smite.call(); say.call(2); say.call(3, "parry"); say.call(4); ok(got == ["Ada smote Bo and Dan with the jawbone of an ass.", "Cid turned the jawbone upon Ada."], "and one for whoever turned it: %s" % [got])
	smite.call(); for i in [2, 3, 4]: say.call(i, "parry")
	ok(got == ["Bo, Cid and Dan turned the jawbone upon Ada."] and fx.filter(func(f): return f[0] == "smitten" and f[2] == 1).size() == 1, "three turn it, Ada flies once: %s" % [got])
	smite.call(); say.call(2); s.leave(1); run(s, 1.2); ok(got == ["Ada smote Bo with the jawbone of an ass."], "said though the striker has left: %s" % [got]); a = s.join(1, "Ada"); a.pos = s.terrain.at(Vector2(60, 60))
	# lifted, or at a wheel, before the answer is here
	var h := s.spawn("harvester", Vector2(80, 60)); h.maxhp = 600.0; h.hp = 600.0; var part = s.parts.carry
	smite.call(); s.hold(s.players[2], h.id, 0); s.players[3].vehicle = h.id; part.blame.clear(); fx.clear(); for i in [2, 3, 4]: say.call(i)
	ok(got == ["Ada smote Dan with the jawbone of an ass."] and part.blame.keys() == [4] and fx.size() == 1, "who did not fly is not spoken of: %s" % [got]); s.let_go(s.players[2]); s.players[3].vehicle = 0; s.players[2].pos = s.players[4].pos
	smite.call(); s.hold(a, h.id, 0); fx.clear(); say.call(2, "parry"); say.call(3); run(s, 1.2); ok(got == ["Ada smote Cid with the jawbone of an ass."] and not fx.any(func(f): return f[0] == "smitten"), "nor a striker who sits by then: %s" % [got]); s.let_go(a)
	# without trust all of it is known at once
	s.trust = false; a.pos = s.terrain.at(Vector2(60, 60)); for i in [2, 3, 4]: s.players[i].pos = s.terrain.at(Vector2(60, 58))
	smite.call(); ok(got == ["Ada smote Bo, Cid and Dan with the jawbone of an ass."], "at once: %s" % [got])
## Who plays on the machine that keeps the world answers inside the message, before the others are struck: still one line.
func test_jawbone_host() -> void:
	for host in [1, 2, 3]:
		var got := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.gear = {"*": ["jawbone"]}; s.trust = true; var who := ["Ada", "Bo", "Cid", "Dan"]; for i in 4: s.join(i + 1, who[i]).pos = s.terrain.at(Vector2(60 + i * 0.4, 60))
		s.emit = func(m, d, p = 0):
			if m == "toast" and "jawbone" in d[0]: got.append(d[0])
			if m == "smitten" and p == host and not d[3]: s.request(p, "smitten_as", [d[0], ""])
		s.request(4, "smite", [0.0, [1, 2, 3], []]); ok(got.is_empty(), "%s was struck first and answers at once: nothing yet: %s" % [who[host - 1], got])
		for i in [1, 2, 3]: if i != host: s.request(i, "smitten_as", [4, ""])
		run(s, 2.0); ok(got.size() == 1 and got[0].begins_with("Dan smote ") and got[0].count("Ada") + got[0].count("Bo") + got[0].count("Cid") == 3, "one line of all three: %s" % [got]); ok(s.parts.jawbone._swings.is_empty(), "nothing left over")
## Blows, lifts and throws are one prank: three against one get no more out of it than two carriers do.
func test_jawbone_chain() -> void:
	var C := Data.CARRY; var got := []; var s := smiters(got); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part = s.parts.carry; var spot := a.pos; for i in [3, 4]: s.join(i, "Cy" if i == 3 else "Dan")
	var stand := func(by: int) -> void: for i in [1, 3, 4]: s.players[i].pos = spot + (Vector3.ZERO if i == by else Vector3(0.3 * (i - 2), 0, 0.5))   # the others behind them, or one swing would send them flying as well
	var strike := func(by: int) -> bool: stand.call(by); got.clear(); b.pos = spot + Vector3(0, 0, -1); s.request(by, "smite", [0.0, [], []]); return got.any(func(g): return g[0] == "smitten" and g[2] == 2)
	var up := func(by: int) -> bool: stand.call(by); b.pos = spot + Vector3(0, 0, -1); s.request(by, "lift", [2]); return b.on == -by
	for hold in [0.0, 0.5, 2.0]:
		var first := s.time; var last := -1e9; var worst := 0.0; var rest := 1e9; var blows := 0; var lifts := 0; var bouts := 0; var since := 0.0; var from := s.time
		while s.time < from + 90.0:
			var now := b.on < 0
			if now and s.time - since >= hold: s.request(-b.on, "throw", [a.pos, Vector3(0, 6, 0)])
			for by in [1, 3, 4]:
				if b.on == 0 and strike.call(by): blows += 1; now = true
				if b.on == 0 and up.call(by): lifts += 1; since = s.time; now = true
			if now:
				if s.time - last > C.rest - 0.15: bouts += 1; if last > 0.0: rest = minf(rest, s.time - last)
				if s.time - last > C.rest - 0.15: first = s.time
				last = s.time; worst = maxf(worst, last - first)
			run(s, 0.1)
		ok(blows > 5 and lifts > 5 and bouts > 4 and worst <= C.most + 0.1 and rest >= C.rest - 0.11, "held for %.1f s: %d blows, %d lifts, at most %.1f s in one go, then at least %.1f s of rest" % [hold, blows, lifts, worst, rest]); if b.on: s.let_go(b)
		run(s, 14.0)
	# a blow begins it, a lift goes on with it
	ok(strike.call(1), "struck"); run(s, 2.0); ok(not strike.call(3), "one jawbone in five seconds, whoever's"); ok(up.call(3), "lifted"); run(s, 5.8); ok(b.on == -3, "7.8 s after the blow"); run(s, 0.4); ok(b.on == 0, "8 s"); ok(not strike.call(4), "nobody strikes who rests"); run(s, 5.5); ok(not strike.call(4) and not up.call(4), "just as long as nobody lifts"); run(s, 0.6); ok(strike.call(4), "and then again"); run(s, 14.0)
	ok(strike.call(1), "struck"); run(s, 5.2); ok(strike.call(3), "and once more"); run(s, 1.6); ok(up.call(4), "and lifted"); run(s, 0.8); ok(b.on == -4, "still the prank that the first blow began"); run(s, 0.8); ok(b.on == 0, "its 8 s"); run(s, 14.0)
	ok(up.call(1), "up"); s.request(1, "set_down", [b.pos]); ok(not strike.call(3), "set down is a rest as well"); run(s, 6.2); ok(strike.call(3), "over"); run(s, 14.0)
	# struck last of all: no lift until six seconds after it
	ok(up.call(1), "up"); run(s, 7.5); s.request(1, "throw", [a.pos, Vector3(0, 6, 0)]); ok(strike.call(3), "a last blow"); run(s, 1.0); ok(not up.call(4), "8 s are over"); run(s, 4.8); ok(not up.call(4), "not before 6 s"); run(s, 0.4); ok(up.call(4), "and then"); s.let_go(b); run(s, 14.0)
	# on a shoulder nobody is struck, and whom they carry stands again when they fly
	ok(up.call(1) and not strike.call(3) and b.on == -1, "not off a shoulder"); s.let_go(b); run(s, 14.0); var cy: Sim.P = s.players[3]; cy.pos = b.pos; s.request(2, "lift", [3]); ok(cy.on == -2, "Bo carries Cy"); ok(strike.call(4) and cy.on == 0, "until Bo flies"); run(s, 14.0)
	# the Tower knows whose doing it was
	var tower := s.fac.add("seller", Vector2i(40, 40), 0); ok(strike.call(3), "struck"); b.pos = s.terrain.at(tower.center() + Vector2(6, 0)); var said := []; s.emit = func(m, d, _p = 0): if m == "sold": said.append(d)
	s.request(2, "sell", [tower.id]); ok(said == [[2, "Cy", tower.id]], "sold by who smote them there: %s" % [said])
## The stone in their hands breaks by a blow as it does by a throw.
func test_jawbone_stone() -> void:
	var got := []; var s := smiters(got); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var t = s.parts.tablets; Stage.belt(s, "belt1", Vector2i(200, 0), Vector2i(202, 0)); t._add(Pattern.take(s.fac, Rect2i(200, 0, 3, 1)), "Ada"); var said := []; s.emit = func(m, d, p = 0): if m in ["toast", "tablet_broke"]: said.append([m, d, p])
	s.request(2, "tablet_up", [1]); b.fair = false; s.request(1, "smite", [0.0, [], []]); ok(t.up == {2: 1} and t.list[0].whole, "who opted out keeps it"); b.fair = true; run(s, 0.5); s.request(1, "smite", [0.0, [], []])
	ok(t.up.is_empty() and not t.list[0].whole and said.filter(func(m): return m[0] == "tablet_broke").size() == 1 and "And Ada brake them beneath the mount." in said.map(func(m): return m[1][0]), "struck it breaks: %s" % [said])
	run(s, 13.0); t.list[0].whole = true; s.request(1, "tablet_up", [1]); b.block = true; b.block_t = 0.1; b.yaw = PI; said.clear(); s.request(1, "smite", [0.0, [], []]); ok(not t.list[0].whole and "And Bo brake them beneath the mount." in said.map(func(m): return m[1][0]), "and the striker's by a parry"); b.block = false
	run(s, 13.0); s.trust = true; t.list[0].whole = true; s.request(2, "tablet_up", [1]); s.request(1, "smite", [0.0, [2], []]); ok(t.list[0].whole, "online not before they have answered"); s.request(2, "smitten_as", [1, ""]); ok(not t.list[0].whole and t.up.is_empty(), "then it does")
## A raider flies into whatever stands there, and never through it.
func test_jawbone_raider() -> void:
	var s := smiters([]); var a: Sim.P = s.players[1]; s.players[2].pos = s.terrain.at(Vector2(-60, -60)); var bone: Jawbone = s.parts.jawbone; var out := Vector2(60, 57.5)
	var foe := func(sub: String) -> Sim.Ent:
		run(s, 1.0); s.ents.clear()
		var e := s.spawn("enemy", out, sub); e.maxhp = Data.ENEMIES[sub].hp; e.hp = e.maxhp; e.state = "walk"; e.cd = 99.0; return e
	var smite := func() -> void: a.pos = s.terrain.at(Vector2(60, 60)); a.hp = 100.0; s.request(1, "smite", [0.0, [], []])
	var e: Sim.Ent = foe.call("raider"); smite.call(); ok(e.hp == 54.0 and e.state == "thrown", "6 damage: %.0f" % e.hp); run(s, 0.35); ok(e.state == "thrown" and e.pos.distance_to(out) > 4.0 and e.pos.distance_to(out) < 7.0, "in the air")
	run(s, 0.25); ok(e.state == "walk" and absf(e.pos.distance_to(out) - 9.0) < 0.3 and e.cd >= 0.8 and bone._flying.is_empty(), "9 m away and walking again: %.1f m, %s" % [e.pos.distance_to(out), e.state])
	for kind in ["wall", "crate", "panel", "study"]:
		e = foe.call("raider"); var b := s.fac.add(kind, Vector2i(30, 26 - Data.BUILDINGS[kind].size + 1), 1); var hp := b.hp; smite.call(); run(s, 0.5); ok(e.hp == 9.0 and e.state == "stagger", "%s: 45 more and a stagger: %.0f %s" % [kind, e.hp, e.state]); ok(s._tile(e.pos) == null and e.pos.distance_to(out) > 2.0 and e.pos.distance_to(out) < 6.0 and b.hp == hp, "%s: before it, and it is whole: %.1f m" % [kind, e.pos.distance_to(out)]); run(s, 1.0); ok(e.state != "stagger" and e.state != "thrown", "and up again"); s.fac.remove(b)
	var stream := s.fac.add("belt1", Vector2i(30, 26), 0); e = foe.call("raider"); smite.call(); run(s, 0.5); ok(absf(e.pos.distance_to(out) - 9.0) < 0.3 and e.hp == 54.0, "over a stream"); s.fac.remove(stream)
	e = foe.call("champion"); smite.call(); run(s, 0.5); ok(absf(e.pos.distance_to(out) - 2.0) < 0.1 and e.hp == e.maxhp - 6.0, "a champion 2 m, halo or not"); e = foe.call("duelist"); smite.call(); ok(e.hp == e.maxhp - 6.0 and e.state == "thrown", "a halo does not stop it")
	e = foe.call("raider"); e.hp = 5.0; smite.call(); ok(not s.ents.has(e.id) and bone._flying.is_empty(), "killed by the blow"); e = foe.call("raider"); smite.call(); run(s, 0.2); s.hurt_enemy(e, 1e9); run(s, 0.1); ok(bone._flying.is_empty() and not s.ents.has(e.id), "killed in the air")
	var hard := s.fac.add("crate", Vector2i(30, 25), 0); e = foe.call("raider"); e.hp = 40.0; smite.call(); run(s, 0.6); ok(not s.ents.has(e.id) and bone._flying.is_empty(), "killed by what stands there"); e = foe.call("raider"); smite.call(); s.leave(1); run(s, 0.6); ok(e.hp == 9.0 and e.state != "thrown", "though who threw it has left"); s.fac.remove(hard)
	a = s.join(1, "Ada"); a.pos = s.terrain.at(Vector2(60, 60)); e = foe.call("raider"); smite.call(); run(s, 0.25); s.request(1, "attack", [true, 0.0]); e.state = "stagger"; e.t = 0.0; run(s, 0.1); ok(bone._flying.is_empty(), "struck down in the air it stays there"); run(s, 1.0); ok(e.state != "stagger" and e.state != "thrown", "and gets up")
	# the crash is for everybody, the striker as well, who has only shown the blow
	s.trust = true; hard = s.fac.add("crate", Vector2i(30, 25), 0); e = foe.call("raider"); var fx := []; s.emit = func(m, d, p = 0): if m == "fx" and d[0] == "bash": fx.append(p)
	s.request(1, "smite", [0.0, [], [e.id]]); ok(fx.is_empty(), "not yet"); run(s, 0.6); ok(e.hp == 9.0 and fx == [0], "a crash for all: %s" % [fx]); s.fac.remove(hard); s.trust = false
	# never beyond the edge of the world, nor out of a building it already stood in
	ok(Jawbone.path(s.terrain, s.fac, Vector2(1299.5, 0), Vector2.RIGHT, 9.0)[0].x <= 1300.0, "the world ends at 1300 m"); var in_: Factory.B = s.fac.add("smelter", Vector2i(60, 60), 0); ok(Jawbone.path(s.terrain, s.fac, in_.center(), Vector2.RIGHT, 9.0) == [in_.center(), true], "stuck stays stuck")
	# online the striker's machine says whom it met
	s.trust = true; e = foe.call("raider"); s.request(1, "smite", [0.0, [], []]); ok(e.hp == 60.0, "a miss is a miss"); run(s, 0.5); s.request(1, "smite", [PI, [], [e.id]]); ok(e.hp == 54.0 and e.state == "thrown", "a hit is a hit"); e = foe.call("raider"); e.pos = out + Vector2(0, -20); s.request(1, "smite", [0.0, [], [e.id, 999, "x"]]); ok(e.hp == 60.0, "not from afar")
## In the air a raider neither walks nor turns nor strikes, whatever the others are told by native/src/foes.rs, and those still keep out of their way.
func test_jawbone_flight() -> void:
	var s := smiters([]); var a: Sim.P = s.players[1]; var out := Vector2(60, 57.5); a.pos = s.terrain.at(Vector2(60, 60)); a.hp = 100.0; run(s, 1.0); s.ents.clear(); var e := s.spawn("enemy", out, "raider"); var by := s.spawn("enemy", out + Vector2(0.6, -5.4), "raider")
	for q: Sim.Ent in [e, by]: q.hp = 60.0; q.maxhp = 60.0; q.state = "walk"
	e.state = "wind"; e.t = 0.3; e.dist = 1.0; by.cd = 99.0; by.state = "stagger"; var yaw := e.yaw; var was := by.pos; s.players[2].pos = s.terrain.at(out + Vector2(-1.0, -9.0)); s.players[2].hp = 100.0; s.request(1, "smite", [0.0, [], [e.id]]); a.pos = s.terrain.at(Vector2(60, 58))
	for i in 4:
		s.tick(); ok(e.state == "thrown" and is_equal_approx(e.t, (i + 1) * Data.TICK) and e.yaw == yaw and e.pos.distance_to(out + Vector2(0, -9.0 * (i + 1) / 5.0)) < 0.02, "%.1f s in the air: %s %.2f %.2f %s" % [(i + 1) * Data.TICK, e.state, e.t, e.yaw, e.pos - out])
	ok(by.state == "stagger" and by.pos.x > was.x + 0.1, "the one on the way steps aside: %s" % [by.pos - was]); s.tick(); ok(e.state == "walk" and absf(e.pos.distance_to(out) - 9.0) < 0.1 and is_equal_approx(e.cd, 0.8), "down after half a second: %s %s, %.1f s" % [e.state, e.pos - out, e.cd])
	run(s, 0.6); ok(a.hp == 100.0 and s.players[2].hp == 100.0, "and nobody was struck meanwhile, though there was somebody at both ends"); run(s, 2.0); ok(s.players[2].hp < 100.0, "only later")
## Bells. Ada stands behind Bo, both on open ground, in broken steps and with three bells in hand.
func ringers(got: Array, hands := []) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; var at := Data.erg_center(0); s.emit = func(m, d, p = 0): (hands if m == "bells" else got).append([m, d, p])   # hands: who is told how many they carry
	s.join(1, "Ada").pos = s.terrain.at(at + Vector2(0, 1.2)); s.join(2, "Bo").pos = s.terrain.at(at); s.players[1].sneak = true; s.parts.bells.have[1] = 3; got.clear(); hands.clear(); return s
func test_bells() -> void:
	var got := []; var hands := []; var s := ringers(got, hands); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part: Bells = s.parts.bells; var told := Probe_.new(); s.add_part("probe", told); var line := ["toast", ["Ada had hanged bells upon Bo.", "info"], 0]
	var lines := func() -> int: return got.count(line)
	# pressed at the shop
	var shop := s.fac.add("workshop", Vector2i(40, 40), 0); var here := a.pos; part.have.clear(); s.storage.plate = 3; s.request(1, "cast_bells", []); ok(part.have.is_empty() and s.storage.plate == 3 and got.size() == 1 and got[0][2] == 1, "not away from the shop: %s" % [got])
	a.pos = s.terrain.at(shop.center() + Vector2(0, 6)); s.request(1, "cast_bells", []); ok(part.have == {1: 3} and s.storage.plate == 1 and hands == [["bells", [0], 1], ["bells", [3], 1]], "2 plates, 3 bells, and only they are told: %s" % [hands]); got.clear(); s.request(1, "cast_bells", []); ok(part.have == {1: 3} and s.storage.plate == 1 and got == [["toast", ["You carry bells already", "bad"], 1]], "not while they carry some: %s" % [got]); part.have = {1: 1}; s.request(1, "cast_bells", []); ok(part.have == {1: 1} and s.storage.plate == 1, "nor while one is left")
	part.have = {}; got.clear(); s.request(1, "cast_bells", []); ok(part.have.is_empty() and s.storage.plate == 1 and got == [["toast", ["Not enough materials in company storage", "bad"], 1]], "one plate is too few"); s.storage.plate = 9; s.request(1, "cast_bells", []); a.pos = here
	# from behind, on broken steps
	var refused := func(why: String) -> void: got.clear(); hands.clear(); s.request(1, "pin_bells", [2]); ok(part.worn.is_empty() and part.have == {1: 3} and got.is_empty() and hands == [["bells", [3], 1]], "refused in silence, they still have three: " + why)
	b.yaw = PI; refused.call("from the front"); b.yaw = PI * 0.5; refused.call("from the side"); b.yaw = 0.0; a.sneak = false; refused.call("upright"); a.sneak = true; a.pos = s.terrain.at(b.p2() + Vector2(0, 2.0)); refused.call("2 m away"); a.pos = here
	b.fair = false; refused.call("opted out, or still loading"); b.fair = true; a.fair = false; refused.call("by who opted out"); a.fair = true; s.rules.pranks = false; refused.call("a world without pranks"); s.rules.pranks = true
	for q: Sim.P in [a, b]: q.vehicle = 7; refused.call("%s drives" % q.name); q.vehicle = 0; q.worm = 7; refused.call("%s rides" % q.name); q.worm = 0; q.on = 7; refused.call("%s sits" % q.name); q.on = 0; q.dead = 5.0; refused.call("%s has fallen" % q.name); q.dead = 0.0
	for junk in [[], ["x"], [9], [null], [2.0], [1]]: s.request(1, "pin_bells", junk); ok(part.worn.is_empty() and got.is_empty(), "nonsense: %s" % [junk])
	s.request(1, "pin_bells", [2]); ok(part.worn.keys() == [2] and part.have == {1: 2} and got.is_empty(), "pinned, two left, and nobody is told: %s" % [got]); ok(s.slow_state().parts.bells == {worn = [2]} and hands.back() == ["bells", [2], 1], "nor who it was, nor who has bells left"); ok(s.welcome(1).parts.bells == {n = 2} and s.welcome(2).parts.bells == {n = 0}, "each only of their own"); ok(told.told.is_empty(), "no chronicle either")
	s.request(1, "pin_bells", [2]); ok(part.have == {1: 2}, "one set to a person"); ok(not s.to_save().parts.has("bells") and s.to_save().storage.plate == s.storage.plate, "nothing of it is saved")
	# heard on open ground, with every step
	var rings := func() -> Array: ok(not s.noises().any(func(n): return n.size() > 3), "the works' serpents hear none"); return s.noises(true)
	ok(rings.call().is_empty(), "standing still they are silent"); b.moving = true; ok(rings.call() == [[b.p2(), 8.0, 0, 2]], "ringing: %s" % [rings.call()]); b.sneak = true; ok(rings.call().size() == 1, "broken steps ring too"); b.sneak = false
	b.vehicle = 7; ok(rings.call().is_empty(), "not at a wheel"); b.vehicle = 0; b.pos.y += 4.0; ok(rings.call().is_empty(), "nor high above it"); var sand := s.terrain.at(b.p2()); b.pos = s.terrain.at(Vector2(60, 60)); ok(rings.call().is_empty(), "nor on rock"); b.pos = sand; b.moving = false
	# the end of them, and the line, once
	var pin := func() -> void: s.tick(); part.have[1] = 3; got.clear(); told.told.clear(); s.request(1, "pin_bells", [2]); ok(part.worn.has(2) and lines.call() == 0, "pinned"); s.tick()
	var over := func(why: String) -> void: ok(part.worn.is_empty() and lines.call() == 1 and told.told.filter(func(t): return t[0] == "belled") == [["belled", "Ada", ["Bo"]]], "%s: off, and said once: %s" % [why, got.filter(func(g): return g[0] == "toast")]); run(s, 1.0); ok(lines.call() == 1, "once")
	part.worn.clear(); pin.call(); run(s, 178.9); ok(part.worn.has(2) and lines.call() == 0, "there after 179 s"); run(s, 1.2); over.call("180 s")
	pin.call(); b.anim = 15; run(s, 1.55); ok(part.worn.has(2), "there after 1.5 s on the knees"); b.anim = 0; run(s, 0.25); b.anim = 15 | 1 << 5; run(s, 1.55); ok(part.worn.has(2), "from the beginning after getting up"); run(s, 0.65); over.call("two seconds on the knees")
	part.have[1] = 3; s.request(1, "pin_bells", [2]); run(s, 4.0); ok(part.worn.has(2), "pinned on who is kneeling: they stand up first"); b.anim = 0; got.clear(); told.told.clear(); s.tick(); b.anim = 15; run(s, 2.15); over.call("and kneel again"); b.anim = 0
	pin.call(); b.fair = false; s.tick(); over.call("opted out"); b.fair = true; pin.call(); s.rules.pranks = false; s.tick(); over.call("the rule is gone"); s.rules.pranks = true
	pin.call(); a.fair = false; s.tick(); ok(part.worn.has(2), "that the pinner wants no more of it does not matter"); a.fair = true; part.worn.clear(); pin.call(); s.kill_player(b); s.tick(); over.call("fallen"); s.request(2, "wake", []); run(s, 9.0); b.pos = sand
	pin.call(); s.leave(2); over.call("left"); b = s.join(2, "Bo"); b.pos = sand; pin.call(); s.leave(1); ok(not part.have.has(1) and part.worn.has(2), "the pinner may be long gone"); s.request(2, "fair", [false]); s.tick(); over.call("and is still named")
	# on oneself, whatever the rules for pranks
	part.have = {2: 1}; b.anim = 0; s.request(2, "pin_bells", [2]); ok(part.worn.is_empty(), "not on one's feet"); s.rules.pranks = false; b.anim = 15; s.request(2, "pin_bells", [2]); got.clear(); told.told.clear(); ok(part.worn.has(2) and part.have.is_empty() and s.slow_state().parts.bells == {worn = [2]}, "kneeling")
	run(s, 5.0); ok(part.worn.has(2), "still there after 5 s: they knelt to pin them"); b.anim = 0; run(s, 0.25); b.anim = 15; run(s, 1.55); ok(part.worn.has(2), "stood up, knelt again"); run(s, 0.65); ok(part.worn.is_empty() and lines.call() == 0 and got.filter(func(g): return g[0] == "toast").is_empty() and told.told.is_empty(), "gone, and nobody hears of it: %s" % [got])
	s.trust = true; s.rules.pranks = true; b.fair = true; b.anim = 0; a = s.join(1, "Ada"); a.sneak = true; part.have = {1: 3}; a.pos = s.terrain.at(b.p2() + Vector2(0, -3.5)); s.request(1, "pin_bells", [2]); ok(part.worn.has(2), "online the pinner's machine saw their back"); part.worn.clear(); a.pos = s.terrain.at(b.p2() + Vector2(0, 4.5)); s.request(1, "pin_bells", [2]); ok(part.worn.is_empty(), "within 4 m"); a.pos = b.pos; a.sneak = false; s.request(1, "pin_bells", [2]); ok(part.worn.has(2), "and that they came on broken steps: word that they stand up again may arrive first")
	part.worn.clear(); part.have = {2: 1}; s.request(2, "pin_bells", [2]); ok(part.worn.has(2) and part.worn[2].by == "", "the same on one's own knees")
## A serpent the bells have called rushes past, roars and circles. It takes nobody's life for a joke, whoever wears them by then.
func test_bells_serpent() -> void:
	var got := []; var s := ringers(got); s.players[1].pos = s.terrain.at(Vector2(60, 60)); s.gear = {}; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var part: Bells = s.parts.bells; var pin := func() -> void: part.worn[2] = {by = "Ada", t = 0.0, knelt = 0.0, stood = true}
	s.parts.jonah.bites = 1; pin.call(); b.moving = true; b.pack = {plate = 5}; var worms := func() -> Array: return s.ents.values().filter(func(e): return e.kind == "worm")
	var from := s.time; var most := 0.0; while worms.call().is_empty() and s.time < from + 200.0: s.tick(); most = maxf(most, s.threat)
	ok(worms.call().size() == 1 and absf(s.time - from - 90.0) < 1.6, "a serpent comes after %.0f s" % (s.time - from)); if worms.call().is_empty(): return
	var w: Sim.Ent = worms.call()[0]; ok(w.home == 2 and most < 10.0, "called by the bells, and what the works read is their own noise: %.1f" % most); var news := got.filter(func(g): return g[0] == "toast" and g[1][1] == "worm"); ok(news == [["toast", ["SERPENT", "worm"], 2]], "the wearer is warned as ever, and nobody else has to stop work: %s" % [news])
	pin.call(); var states := []; got.clear(); from = s.time
	while w.state != "circle" and s.time < from + 70.0: s.tick(); if not w.state in states: states.append(w.state)
	ok(states == ["approach", "circle"] and w.pos.distance_to(b.p2()) < 6.0, "it rushes past: %s, %.1f m away" % [states, w.pos.distance_to(b.p2())]); ok(got.filter(func(g): return g[0] == "fx" and g[1][0] == "roar").size() == 1 and w.home == 2, "and roars once")
	var least := b.hp; while s.ents.has(w.id) and s.time < from + 140.0: s.tick(); least = minf(least, b.hp); if not w.state in states: states.append(w.state)
	ok(states == ["approach", "circle", "leave"] and least >= 25.0 and b.dead == 0.0 and b.pack == {plate = 5}, "circles and goes, nobody is hurt below 25: %s, %.0f" % [states, least])
	# one at a time, and the meter forgets as the other one does
	part.worn.clear(); s.ents.clear(); s.tick(); run(s, 2.0); ok(part.call_ == 0.0, "no bells, nothing begun"); pin.call(); run(s, 60.0); var had: float = part.call_; b.moving = false; run(s, 20.0); ok(absf(had - 60.0) < 1.6 and part.call_ == had, "it stays while they stand: %.0f, %.0f" % [had, part.call_])
	b.moving = true; pin.call(); part.call_ = 89.9; run(s, 1.1); part.call_ = 89.9; run(s, 5.0); ok(worms.call().size() == 1, "one at a time: %d" % worms.call().size())
	# what is called by steps is as it was, bells or not
	s.ents.clear(); w = s.spawn_worm(b.p2()); pin.call(); w.pos = b.p2() + Vector2(40, 0); w.yaw = PI * 0.5; from = s.time; while w.state == "approach" and s.time < from + 70.0: s.tick()
	ok(w.home == 0 and w.state == "emerge", "for steps it comes up: %s" % w.state); s.ents.clear()
	# what reaches people of one the bells called, and of an ordinary one
	w = s.spawn("worm", b.p2()); w.state = "emerge"; w.home = 2; pin.call()
	for q in [[100.0, 25.0], [30.0, 25.0], [20.0, 20.0]]: b.hp = q[0]; s._bite(w); ok(b.hp == q[1] and b.dead == 0.0 and b.pack == {plate = 5}, "bitten at %.0f: %.0f" % [q[0], b.hp])
	b.hp = 20.0; got.clear(); s._bite(w); ok(not got.any(func(g): return g[0] == "hurt"), "a blow of nothing is none"); a.pos = b.pos; a.hp = 100.0; s._bite(w); ok(a.hp == 25.0, "nor does whoever stands beside die of it"); part.worn.clear(); b.hp = 60.0; s._bite(w); ok(b.hp == 25.0, "nor whoever wore them"); pin.call()
	w.home = 0; a.hp = 100.0; b.hp = 100.0; s._bite(w); ok(a.hp == 15.0 and b.hp == 15.0, "an ordinary one bites whoever wears bells as anybody else: %.0f %.0f" % [a.hp, b.hp]); w.home = 2; a.pos = s.terrain.at(Vector2(60, 60))
	b.hp = 10.0; s.hurt_player(b, 5.0, Vector2.ZERO); ok(b.hp == 5.0, "raiders are not softened")
	# on the wheel of a harvester that is bitten to pieces
	b.hp = 50.0; var h := s.spawn("harvester", b.p2()); h.maxhp = 300.0; h.hp = 300.0; h.driver = 2; b.vehicle = h.id; s._bite(w); ok(not s.ents.has(h.id) and b.vehicle == 0 and b.hp == 25.0, "out of a broken harvester alive: %.0f" % b.hp)
	# online the answer to the first blow is still on its way when the second comes, for as long as a line may stand still
	s.trust = true; b.hp = 30.0; got.clear(); s._bite(w); s._bite(w); run(s, 5.0); b.hp = 30.0; s._bite(w); var blows := got.filter(func(g): return g[0] == "strike"); ok(blows.size() == 1 and blows[0][1][0] == 5.0, "5, and then nothing: %s" % [blows]); s.request(2, "took", [5.0, w.pos, true, ""]); ok(b.hp == 25.0, "25 stay")
	b.pos = s.terrain.at(Vector2(60, 60)); run(s, 26.0); pin.call(); b.hp = 40.0; b.pos = s.terrain.at(w.pos); got.clear(); s._bite(w); blows = got.filter(func(g): return g[0] == "strike"); ok(blows.size() == 1 and blows[0][1][0] == 15.0, "later it counts anew: %s" % [blows]); s.trust = false
	# and useful
	w.state = "circle"; w.t = 0.0; s.gear = {Bo = ["hooks"]}; s.request(2, "mount", []); ok(b.worm == w.id, "whoever has the crook climbs on")
## A serpent hears either the bells or the works, for its whole life: nobody draws one off the harvesters with bells, nor one onto them.
func test_bells_works() -> void:
	var s := ringers([]); s.gear = {}; var b: Sim.P = s.players[2]; s.players[1].pos = s.terrain.at(Vector2(60, 60)); var part: Bells = s.parts.bells; var c := Data.erg_center(0); var far := s.terrain.at(c + Vector2(30, 0))
	var ring := func() -> void: part.worn[2] = {by = "Ada", t = 0.0, knelt = 0.0, stood = true}; b.moving = true; b.sneak = true; b.hp = 100.0
	for sub in ["", "behemoth"]:
		s.ents.clear(); var h := s.spawn("harvester", c, sub); h.maxhp = 5000.0; h.hp = 5000.0; h.state = "stage"; h.dig = true; h.quiet = 1e9; b.pos = far; ring.call()
		var w := s.spawn_worm(c, false, false, "old" if sub else ""); w.pos = c + Vector2(0, 200); w.yaw = 0.0; var from := s.time; while w.state == "approach" and s.time < from + 80.0: s.tick(); ring.call(); b.pos = s.terrain.at(c + (w.pos - c).normalized() * 30.0)
		ok(w.state == "emerge" and w.pos.distance_to(h.pos) < 8.0, "%s: bells on its way do not draw it off: %s" % [sub, w.state]); run(s, 1.5); ok(h.hp < 5000.0, "and it bites")
	# threat grows by the works alone, and a called one takes no place among those the works call
	for bells in [false, true]:
		s = ringers([]); s.players[1].pos = s.terrain.at(Vector2(60, 60)); b = s.players[2]; b.pos = far; b.sneak = true; b.moving = true; part = s.parts.bells; if bells: part.worn[2] = {by = "", t = 0.0, knelt = 0.0, stood = true}; s.spawn_worm(b.p2(), false, false, "", "", 2)
		var h := s.spawn("harvester", c); h.maxhp = 600.0; h.hp = 600.0; h.state = "stage"; h.dig = true; s.worm_cd = 1e9; s.level = 1; run(s, 30.05); ok(absf(s.threat - 30 * 5.0 * 0.083) < 0.5, "bells %s: %.1f after half a minute of digging" % [bells, s.threat])
	# the one the bells called goes by whatever stands on its way, and leaves it as it was
	s = ringers([]); s.gear = {}; b = s.players[2]; b.pos = s.terrain.at(c); part = s.parts.bells; part.worn[2] = {by = "", t = 0.0, knelt = 0.0, stood = true}; b.moving = true; s.players[1].pos = s.terrain.at(Vector2(60, 60)); var w := s.spawn_worm(b.p2(), false, false, "", "", 2); var h := s.spawn("harvester", c + (w.pos - c).normalized() * 12.0); h.maxhp = 100.0; h.hp = 100.0; h.state = "stage"; h.dig = true; var horn := s.fac.add("thumper", Vector2i((c + (w.pos - c).normalized() * 30.0) * 0.5), 0); horn.timer = 60.0; var hp := horn.hp
	while s.ents.has(w.id): s.tick(); ok(w.state != "emerge", "never comes up") if w.state == "emerge" else null; if w.state == "emerge": break
	ok(not s.ents.has(w.id) and h.hp == 100.0 and horn.hp == hp, "harvester and horn untouched: %.0f %.0f" % [h.hp, horn.hp])
## Whatever becomes of the bells while it is on its way or circles, and whoever stands beside: nobody falls, no pack is lost, and it leaves.
func test_bells_mercy() -> void:
	var ran := RandomNumberGenerator.new(); var c := Data.erg_center(0); var bad := []; var hurt := 0; var ways := {}
	for seed_ in 30:
		ran.seed = seed_; var q := []; var s := ringers([]); s.rng.seed = seed_; s.gear = {}; s.trust = seed_ % 2 == 1; s.emit = func(m, d, p = 0): if m == "strike": q.append([s.time + (0.3 if seed_ % 4 == 1 else ran.randf_range(0.1, 6.0)), p, d])
		s.join(3, "Cy"); s.players[1].pos = s.terrain.at(Vector2(60, 60)); var b: Sim.P = s.players[2]; var y: Sim.P = s.players[3]; b.pack = {plate = 5}; y.pack = {plate = 3}; y.hp = ran.randf_range(30.0, 100.0); b.hp = ran.randf_range(30.0, 100.0)
		s.parts.bells.worn[2] = {by = "Ada", t = 0.0, knelt = 0.0, stood = true}; b.pos = s.terrain.at(c); b.moving = true; var w := s.spawn_worm(c, false, false, "", "", 2); var from := s.time; var stop := ran.randf_range(0.0, 60.0); var way: String = ["time", "kneel", "fair", "rule", "run"][ran.randi() % 5]; ways[way] = 1
		while s.ents.has(w.id) and s.time < from + 160.0:
			var on: bool = s.parts.bells.worn.has(2); var a := s.time * 0.4
			if on and s.time - from > stop: match_(s, b, way)
			else: b.anim = 0; b.run = way == "run" and not on
			for p: Sim.P in [b, y]: p.pos = s.terrain.at(c + Vector2.from_angle(a) * 8.0 if s.time - from < 25.0 else w.pos + Vector2(2, 0)); p.moving = p.anim != 15; p.water = 100.0   # and then they stay right beside it
			while q and q.any(func(x): return x[0] <= s.time): for x in q.filter(func(o): return o[0] <= s.time): q.erase(x); s.request(x[1], "took", [x[2][0], x[2][1], true, ""]); hurt += 1
			s.tick(); for p: Sim.P in [b, y]: if p.dead > 0.0 or p.hp < 25.0 or p.pack.is_empty(): bad.append([seed_, way, p.name, p.hp, w.state])
			if bad: break
		for x in q: s.request(x[1], "took", [x[2][0], x[2][1], true, ""])
		if b.dead > 0.0 or y.dead > 0.0 or b.hp < 25.0 or y.hp < 25.0: bad.append([seed_, "the last answers", b.hp, y.hp])
		if s.ents.has(w.id): bad.append([seed_, "it never left", w.state])
	ok(bad.is_empty() and hurt > 20 and ways.size() > 3, "30 runs, %d blows answered online, %s: %s" % [hurt, ways.keys(), bad.slice(0, 5)])
func match_(s: Sim, b: Sim.P, way: String) -> void:
	match way:
		"kneel": b.anim = 15
		"fair": b.fair = false
		"rule": s.rules.pranks = false
		_: s.parts.bells.worn[2].t = 1e9
## Two friends 80 m apart on open ground with something in their packs, and a serpent beside the first. `got`: what is said, except of the ground and the stores.
func pair(got := []) -> Array:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; s.gear = {}; var c := Data.erg_center(0); s.emit = func(m, d, p = 0): if m not in ["ach", "obj", "held"]: got.append([m, d, p])
	var a := s.join(1, "Ada"); var b := s.join(2, "Bo"); a.pos = s.terrain.at(c); b.pos = s.terrain.at(c + Vector2(80, 0)); a.pack = {plate = 7, gear = 1}; b.pack = {plate = 5}; got.clear(); return [s, a, b, serpent(s, c + Vector2(3, 0))]
func serpent(s: Sim, at: Vector2, sub := "") -> Sim.Ent: var w := s.spawn("worm", at, sub); w.state = "circle"; w.maxhp = 900.0; w.hp = 900.0; return w
func said_(got: Array, what: String) -> Array: return got.filter(func(g): return g[0] == what).map(func(g): return g[1])
## The serpent swallows whole, never who is alone, the first time in a world and then every second time. After 50 s it gives them back by itself.
func test_jonah() -> void:
	var s := sim(); s.raid_t = 1e9; s.gear = {}; var a := s.join(1, "Ada"); a.pos = s.terrain.at(Data.erg_center(0)); var w := serpent(s, a.p2()); s._bite(w); ok(a.hp == 15.0 and a.on == 0 and s.parts.jonah.bites == 0 and not s.to_save().parts.has("jonah"), "alone: bitten as ever, and nothing is counted")
	var got := []; var q := pair(got); s = q[0]; a = q[1]; var b: Sim.P = q[2]; w = q[3]; var part: Part = s.parts.jonah; var told := Probe_.new(); s.add_part("probe", told); var had := a.load(); var at := w.pos
	s._bite(w); ok(a.on == w.id and a.seat == 100 and s.in_belly(a) and a.hp == 100.0 and a.load() == had, "the first bite swallows, unhurt"); ok(b.on == 0 and b.hp == 100.0, "not the friend far away"); ok(part.bites == 1 and part.full(w.id) and s.to_save().parts.jonah == {bites = 1}, "counted")
	ok(said_(got, "swallowed") == [[1, w.id]] and said_(got, "toast") == [["The serpent swallowed Ada whole. Wound it or sound a ram's horn", "bad"], ["Friends can wound it or sound a ram's horn. Else it lets you go by itself", "info"]] and got.all(func(g): return g[2] == (0 if g[0] != "toast" else 1 if g[1][0].begins_with("Friends can") else 2)) and ["swallowed", "Ada", []] in told.told, "all are told, who can help hears how, and who is in there what may help: %s" % [got])
	# in there nothing reaches them, and nothing they do reaches the garden
	a.water = 50.0; a.moving = true; a.shield = true; a.shield_hp = 60.0; s.clock = 0.5; ok(not s.afoot(a) and s.noises().is_empty(), "nobody hears them"); s.hurt_player(a, 50.0, Vector2.ZERO); s.request(1, "took", [50.0, Vector2.ZERO, true, ""]); s._bite(w); s.request(1, "leave_seat", []); s.request(1, "attack", [true, 0.0]); ok(a.hp == 100.0 and a.on == w.id and w.hp == 900.0 and part.bites == 1, "nor hurts them, nor do they wound it from inside")
	s.parts.bells.worn[1] = {by = "Bo", t = 0.0, knelt = 0.0, stood = true}; ok(s.noises(true).is_empty(), "bells are silent in there"); s.parts.bells.worn.clear(); a.shield = false
	got.clear(); for t in 6: s.request(1, "writhe", []); s.request(2, "writhe", []); if t < 5: s.tick()
	ok(said_(got, "writhe") == [[w.id, 1], [w.id, 1]], "every half second a blow on the wall is shown to all: %s" % [said_(got, "writhe")])
	var states := {}; var slow := 0.0; for i in 390: var was := w.pos; s.tick(); states[w.state] = 1; slow = maxf(slow, w.pos.distance_to(was))
	ok(states.keys() == ["circle"] and w.t <= 10.0 and w.pos.distance_to(at) < 90.0 and a.on == w.id, "it stays near: %s, %.0f m" % [states.keys(), w.pos.distance_to(at)]); ok(absf(slow - 0.45) < 0.01, "at half its pace: %.2f" % slow); ok(a.water == 50.0 and a.p2() == w.pos, "nobody thirsts in there")
	w.pos = at + Vector2(0, 130); w.yaw = PI; run(s, 6.0); ok(w.pos.distance_to(at) < 125.0, "and turns back from far away: %.0f m" % w.pos.distance_to(at)); got.clear()
	run(s, 3.0); ok(a.on == w.id, "49 s"); run(s, 2.0); ok(a.on == 0 and s.terrain.is_rock(a.pos.x, a.pos.z) and not part.full(w.id) and w.state == "leave", "after 50 s on dry land"); var c: Array = said_(got, "coughed"); ok(c.size() == 1 and c[0][0] == 1 and c[0][1] == a.pos and c[0][3] == "land" and Vector2(c[0][2].x, c[0][2].z).length() < 3.01 and c[0][2].y == 4.0, "gently: %s" % [c])
	ok(["And it vomited out Ada upon the dry land.", "faith"] in said_(got, "toast") and ["freed", "Ada", ["land"]] in told.told and a.hp == 100.0 and a.load() == had, "as it is written: %s" % [said_(got, "toast")]); run(s, 8.0); ok(not s.ents.has(w.id), "and it is gone")
	# every second time
	var bite := func() -> Sim.Ent: a.pos = s.terrain.at(at); a.hp = 100.0; var v := serpent(s, at + Vector2(3, 0)); s._bite(v); return v
	bite.call(); ok(a.on == 0 and a.hp == 15.0 and part.bites == 2, "the second bites"); w = bite.call(); ok(a.on == w.id and a.hp == 100.0 and part.bites == 3, "the third swallows"); part.out(w.id, "wound"); run(s, 5.0)
## Who is swallowed together, and who is not at all.
func test_jonah_who() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var part: Part = s.parts.jonah
	var again := func(n: int) -> Sim.Ent:
		for id in s.ents.keys(): if s.ents[id].kind == "worm": s.ents.erase(id)
		run(s, 5.0); part.bites = n; for p: Sim.P in s.players.values(): p.hp = 100.0; p.dead = 0.0; p.dodge = 0.0; p.pos = s.terrain.at(Data.erg_center(0) + Vector2(80, 0))
		a.pos = s.terrain.at(Data.erg_center(0)); return serpent(s, a.p2())
	b.pos = a.pos; s._bite(w); ok([a.seat, b.seat] == [100, 101] and a.on == w.id and b.on == w.id and part.bites == 1, "two in one bite"); run(s, 7.8); ok(a.on == w.id and b.on == w.id, "nobody is outside to help: as long as somebody alone waits"); run(s, 0.5); ok(a.on == 0 and b.on == 0 and s.ents[w.id].state == "leave", "both are let out")
	w = again.call(1); b.pos = a.pos; s._bite(w); ok(a.hp == 15.0 and b.hp == 15.0 and a.on == 0 and b.on == 0 and part.bites == 2, "two bitten in one bite, counted once"); b.pos.x += 80.0; a.pos.x += 80.0; run(s, 5.0); a.hp = 100.0; a.pos = s.terrain.at(w.pos); s._bite(w); ok(a.on == w.id, "its next bite is another one")
	w = again.call(0); b.dead = 5.0; s._bite(w); ok(a.hp == 15.0 and a.on == 0 and part.bites == 0, "the only friend has fallen: bitten, and not counted")
	w = again.call(0); a.dodge = 0.3; s._bite(w); ok(a.on == 0 and a.hp == 100.0 and part.bites == 0, "rolled away, and it does not count"); a.dodge = 0.0; var v := serpent(s, w.pos); s._bite(v); ok(a.on == v.id, "the next one swallows")
	w = again.call(1); a.dodge = 0.3; s._bite(w); ok(a.hp == 100.0 and part.bites == 1, "nor does a bite nobody was hurt by"); a.dodge = 0.0; a.block = true; a.block_t = 0.1; a.yaw = 0.0; w.pos = a.p2() + Vector2(0, -3); s._bite(serpent(s, w.pos)); ok(a.hp == 100.0 and part.bites == 1, "or that was turned aside"); a.block = false
	# the serpent of the bells has nothing to do with it, an ordinary one takes whoever wears them like anybody else
	w = again.call(0); w.home = 1; s.parts.bells.worn[1] = {by = "", t = 0.0, knelt = 0.0, stood = true}; s._bite(w); ok(a.on == 0 and a.hp == 25.0 and part.bites == 0, "bells: spared by their own, and not counted"); s._bite(serpent(s, w.pos)); ok(s.in_belly(a), "swallowed by another"); s.parts.bells.worn.clear()
	# out of a harvester
	for odd in [0, 1]:
		w = again.call(odd); var h := s.spawn("harvester", w.pos + Vector2(4, 0)); h.maxhp = 100.0; h.hp = 100.0; a.pos = s.terrain.at(h.pos); a.vehicle = h.id; h.driver = 1; s._bite(w); ok(not s.ents.has(h.id) and a.vehicle == 0 and part.bites == odd + 1, "a harvester cast down")
		ok(a.on == w.id and a.hp == 100.0 if odd == 0 else a.on == 0 and a.dead > 0.0, "its driver is swallowed the first time, and as ever the second")
	# whoever carries and is carried
	w = again.call(0); b.pos = a.pos + Vector3(20, 0, 0); s.hold(b, -1, 0); s._bite(w); ok(a.on == w.id and b.on != -1 and s.held_by(-1).is_empty(), "nobody is carried into it"); w = again.call(0); a.pos = b.pos; s.hold(a, -2, 0); s.tick(); w.pos = b.p2() + Vector2(9.5, 0); a.pos = s.terrain.at(w.pos); s._bite(w); ok(a.on == w.id and s.held_by(-2).is_empty(), "off a friend's shoulder")
	# eight, and no more
	w = again.call(0); for i in range(3, 11): s.join(i, "P%d" % i).pos = a.pos
	b.pos = a.pos; s._bite(w); var seats := s.held_by(w.id).map(func(p): return p.seat); seats.sort(); ok(seats == range(100, 108) and s.players.values().filter(func(p): return p.hp == 15.0).size() == 2 and part.bites == 1, "eight have room, the others are bitten: %s" % [seats])
## Wounded, startled by a horn, by its rider or slain it coughs them up, over open ground, and does not hurt them again at once.
func test_jonah_out() -> void:
	for sub in ["", "old"]:
		var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent; var part: Part = s.parts.jonah; var c := Data.erg_center(0)
		var open := func(p: Vector2) -> bool: var t := Factory.tile(s.terrain.at(p)); return s.fac.at(t) == null and not s.terrain.is_rock(p.x, p.y)
		var into := func() -> Sim.Ent: s.ents.clear(); run(s, 5.0); part.bites = 0; a.hp = 100.0; a.pos = s.terrain.at(c); var v := serpent(s, c + Vector2(3, 0), sub); s._bite(v); s.tick(); got.clear(); ok(a.on == v.id, "%s swallowed" % sub); return v
		var free := func(how: String) -> Array:
			var l := said_(got, "coughed"); ok(l.size() == 1 and l[0][0] == 1 and l[0][3] == how and a.on == 0 and part._full.is_empty() and a.hp == 100.0, "%s %s: %s" % [sub, how, l]); if l.is_empty(): return [Vector3.ZERO, Vector3.ZERO]
			var v: Vector3 = l[0][2]; ok(absf(v.length() - 12.0) < 0.01 and absf(v.y - 6.9) < 0.1 and a.pos == l[0][1] and absf(a.pos.y - s.terrain.height(a.pos.x, a.pos.z) - 3.0) < 0.01 and open.call(a.p2()) and open.call(a.p2() + Vector2(v.x, v.z).normalized() * 9.0), "%s %s: thrown well, %s" % [sub, how, v]); return l[0].slice(1, 3)
		w = into.call(); s.hurt_worm(w, 79.0); ok(a.on == w.id, "79 do nothing"); s.hurt_worm(w, 1.0); free.call("wound"); ok(w.state == "leave" and ["The serpent coughed up Ada", "good"] in said_(got, "toast"), "it has had enough")
		w = into.call(); var tail := w.pos; s.hurt_worm(w, 1e9); free.call("slain"); ok(not s.ents.has(w.id) and a.p2().distance_to(tail) < 7.0, "slain with somebody inside")
		# a horn, from the moment it is blown
		var horn := s.fac.add("thumper", Vector2i((c + Vector2(0, 40)) * 0.5), 0); horn.timer = 100.0; w = into.call(); run(s, 1.0); ok(a.on == w.id, "one that sounds already does not count")
		w.pos = horn.center() + Vector2(61.2, 0); s.request(2, "thump", [horn.id]); s.tick(); ok(a.on == w.id, "not from 61 m"); horn.timer = 50.0; s.tick(); w.pos = horn.center() + Vector2(59, 0); s.tick(); ok(a.on == w.id, "nor by coming near"); s.request(2, "thump", [horn.id]); s.tick(); free.call("horn"); s.fac.remove(horn)
		# its rider
		w = into.call(); s.request(2, "cough", [w.id]); s.request(1, "cough", [w.id]); ok(a.on == w.id, "nobody else's word"); s.gear = {Bo = ["hooks"]}; b.pos = s.terrain.at(w.pos); s.request(2, "mount", [w.id]); ok(b.worm == w.id and w.state == "ride", "it can be climbed"); s.request(2, "cough", [w.id + 1]); s.request(2, "cough", []); s.request(2, "dismount", []); s.tick(); ok(a.on == w.id and w.state == "circle", "let go of, it circles on"); s.request(2, "mount", [w.id]); s.request(2, "cough", [w.id]); free.call("rider"); ok(w.state == "ride" and b.worm == w.id, "and rides on"); s.request(2, "dismount", []); s.gear = {}; b.pos = s.terrain.at(c + Vector2(80, 0))
		# not into what stands ahead
		w = into.call(); var ahead := Vector2(-sin(w.yaw), -cos(w.yaw)); for i in range(-4, 5): var t := Vector2i(((w.pos + ahead * 12.0 + ahead.orthogonal() * i * 2.0) * 0.5).floor()); if s.fac.at(t) == null: s.fac.add("crate", t, 0)
		var l: Array = []; s.hurt_worm(w, 80.0); l = free.call("wound"); ok(absf(angle_difference(atan2(-l[1].x, -l[1].z), w.yaw)) > 0.4, "past a row of chests"); for x: Factory.B in s.fac.of("crate").duplicate(): s.fac.remove(x)
		# the body that lets them go does not hurt them, for a moment
		w = into.call(); s.hurt_worm(w, 80.0); w.state = "circle"; w.t = 0.0; for i in 39: a.pos = s.terrain.at(w.pos); s._bite(w) if i % 10 == 0 else null; s.tick()
		ok(a.hp == 100.0 and a.on == 0 and part.bites == 1, "four seconds of mercy: %.0f" % a.hp); for i in 14: a.pos = s.terrain.at(w.pos); s.tick()
		ok(a.hp < 100.0, "and no more")
	# several at once, each their own way
	var got := []; var q := pair(got); var s: Sim = q[0]; q[2].pos = q[1].pos; for i in [3, 4]: s.join(i, "P%d" % i).pos = q[1].pos
	s._bite(q[3]); s.hurt_worm(q[3], 80.0); var ways := said_(got, "coughed").map(func(d): return atan2(d[2].x, d[2].z)); ok(ways.size() == 4 and range(4).all(func(i): return range(i).all(func(k): return absf(angle_difference(ways[i], ways[k])) > 0.24)), "four ways: %s" % [ways]); ok(["The serpent coughed up Ada, Bo, P3 and P4", "good"] in said_(got, "toast"), "one line")
## Among buildings, in the base, a rogue serpent finds the best way there is.
func test_jonah_base() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var part: Part = s.parts.jonah; var bad := []
	for i in range(8, 20, 2): for k in range(-8, 9, 4): s.fac.add("crate", Vector2i(i, k), 0)
	for i in 24:
		s.ents.clear(); run(s, 5.0); part.bites = 0; got.clear(); var at := Vector2(20 + i % 6 * 3 + 0.5, -14 + i / 6 * 7 + 0.5); a.pos = s.terrain.at(at); var w := serpent(s, at); w.yaw = i * 1.1; s._bite(w); part.out(w.id, "wound" if i % 2 else "land"); var d: Array = said_(got, "coughed")[0]; var t := Factory.tile(d[1]); var to := Factory.tile(d[1] + Vector3(d[2].x, 0, d[2].z).normalized() * 9.0)
		if s.fac.at(t) != null or i % 2 and s.fac.at(to) != null: bad.append([i, t, to])
	ok(bad.is_empty(), "never into a chest: %s" % [bad])
## Nobody is left in there: not by the last friend, not by a save, not by leaving.
func test_jonah_ends() -> void:
	for how in ["leaves", "falls"]:
		var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; s._bite(q[3]); run(s, 3.0); if how == "leaves": s.leave(2)
		else: s.kill_player(q[2])
		run(s, 0.9); ok(a.on == 0 and s.terrain.is_rock(a.pos.x, a.pos.z) and a.hp == 100.0 and a.load() == 8 and q[3].state == "leave", "the last friend %s: on the shore at once" % how)
	var q := pair(); var s: Sim = q[0]; var w: Sim.Ent = q[3]; s._bite(w); var plates: int = s.storage.plate; run(s, 1.0); s.leave(1); ok(s.storage.plate == plates + 7 and s.held_by(w.id).is_empty(), "who leaves has the pack in the stores"); run(s, 0.2); ok(w.state == "leave" and not s.parts.jonah.full(w.id), "it is empty and goes"); var a := s.join(1, "Ada"); ok(a.on == 0 and a.hp == 100.0 and a.pack.is_empty() and a.pos == s._arrival(1), "and comes back at home")
	q = pair(); s = q[0]; s._bite(q[3]); q[2].pos = q[1].pos; s.leave(1); s.leave(2); s.tick(); ok(not s.parts.jonah.full(q[3].id), "all leave in one tick")
	q = pair(); s = q[0]; s._bite(q[3]); s.ents.erase(q[3].id); s.tick(); ok(q[1].on == 0 and not s.parts.jonah.full(q[3].id), "a serpent that is simply gone holds nobody")
	q = pair(); s = q[0]; s._bite(q[3]); var d := s.to_save(); ok(d.storage.plate == s.storage.plate + 12, "saved with every pack in the stores"); var o := Sim.from_save(d); ok(o.parts.jonah.bites == 1 and o.players.is_empty() and o.parts.jonah._full.is_empty() and not o.ents.values().any(func(e): return e.kind == "worm"), "opened again: the count, and nobody inside")
	for junk in ["x", -3, 2.5, null, [1]]: o.parts.jonah.bites = 9; o.parts.jonah.take({bites = junk, other = 1}); ok(o.parts.jonah.bites == 0, "strange: %s" % [junk])
## Online their own machine says whether they rolled out of it.
func test_jonah_trust() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var part: Part = s.parts.jonah; s.trust = true
	s._bite(w); ok(got == [["gulp", [w.id, 12.0], 1]] and a.on == 0 and a.hp == 100.0 and part.bites == 0 and not part.full(w.id), "only asked: %s" % [got]); got.clear()
	for junk in [[], ["x"], [w.id + 1], [null]]: s.request(1, "gulped", junk)
	s.request(2, "gulped", [w.id]); ok(a.on == 0 and b.on == 0, "who was not asked is not believed"); run(s, 2.8); s.request(1, "gulped", [w.id]); ok(a.on == w.id and part.bites == 1, "within three seconds"); got.clear(); s.request(1, "gulped", [w.id]); ok(got.is_empty() and part.bites == 1, "once"); part.out(w.id, "wound"); s.request(1, "gulped", [w.id]); ok(a.on == 0, "and never again")
	run(s, 13.0); part.bites = 0; a.pos = s.terrain.at(Data.erg_center(0)); w = serpent(s, a.p2()); s._bite(w); run(s, 3.2); s.request(1, "gulped", [w.id]); ok(a.on == 0 and a.hp == 100.0 and part.bites == 0, "too late, or rolled away: nothing happened"); a.pos = s.terrain.at(w.pos); w.t = 0.0; run(s, 2.0); a.pos = s.terrain.at(w.pos); s._bite(w); s.request(1, "gulped", [w.id]); ok(a.on == w.id, "so the next one swallows"); part.out(w.id, "wound"); run(s, 13.0)
	# a real bite counts when their machine says that it hurt
	a.hp = 100.0; a.pos = s.terrain.at(Data.erg_center(0)); w = serpent(s, a.p2()); got.clear(); s._bite(w); ok(said_(got, "strike").size() == 1 and part.bites == 1, "a blow, not counted yet"); s.request(1, "took", [9.0, w.pos + Vector2(5, 5), true, ""]); ok(part.bites == 1, "another blow is not this one"); s.request(1, "took", [85.0, w.pos, true, ""]); ok(part.bites == 2 and a.hp == 6.0, "hurt: counted"); a.hp = 100.0; s.request(1, "took", [15.0, w.pos, true, ""]); ok(part.bites == 2, "once")
	s.ents.clear(); w = serpent(s, a.p2()); got.clear(); s._bite(w); s.ents.erase(w.id); s.request(1, "gulped", [w.id]); ok(a.on == 0 and part.bites == 2, "a serpent that is slain by then swallows nobody")
	# out of a harvester there is no way to roll, and they are asked once
	a.hp = 100.0; w = serpent(s, a.p2()); var h := s.spawn("harvester", w.pos); h.maxhp = 100.0; h.hp = 100.0; a.vehicle = h.id; h.driver = 1; got.clear(); s._bite(w); ok(said_(got, "gulp") == [[w.id, 0.0]] and said_(got, "strike").is_empty() and a.vehicle == 0, "swept away: %s" % [said_(got, "gulp")]); s.request(1, "gulped", [w.id]); ok(a.on == w.id and a.hp == 100.0, "swallowed")
	# an old one reaches further
	s.leave(1); a = s.join(1, "Ada"); a.pos = s.terrain.at(Data.erg_center(0)); part.bites = 0; w = serpent(s, a.p2() + Vector2(20, 0), "old"); got.clear(); s._bite(w); ok(said_(got, "gulp") == [[w.id, 28.0]], "the old serpent: %s" % [said_(got, "gulp")])
## Without water nobody grows weaker in there either.
func test_jonah_dry() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; a.water = 0.0; s._bite(q[3]); run(s, 45.0); ok(s.in_belly(a) and a.hp == 100.0, "unhurt without water: %.0f" % a.hp)
## Vomited out upon the dry land, wherever on the shore it is: they come down on rock, not only start there.
func test_jonah_land() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var part: Part = s.parts.jonah; var n := 0; var wet := []; var r := RandomNumberGenerator.new(); r.seed = 3
	for i in 150:
		s.ents.clear(); s.time += 10.0; part.bites = 0; got.clear(); var at := Data.erg_center(i % 3) + Vector2(r.randf_range(-90, 90), r.randf_range(-90, 90)); if s.terrain.is_rock(at.x, at.y): continue
		a.pos = s.terrain.at(at); var w := serpent(s, at); w.yaw = r.randf() * TAU; s._bite(w); part.out(w.id, "land"); var c: Array = said_(got, "coughed")[0]; var o: Vector3 = c[1]; var v: Vector3 = c[2]; n += 1
		while o.y > s.terrain.height(o.x, o.z): v.y -= 19.0 / 60.0; o += v / 60.0   # as Player falls
		if not s.terrain.is_rock(o.x, o.z): wet.append([at, c[1], c[2]])
	ok(n > 100 and wet.is_empty(), "%d of %d came down on the grass: %s" % [wet.size(), n, wet.slice(0, 3)])
## Ridden home and let go of with somebody inside, it goes on to the grass, never turns on the spot, and is no danger on the way.
func test_jonah_edge() -> void:
	var stuck := []
	for i in 24:
		var q := pair(); var s: Sim = q[0]; var w: Sim.Ent = q[3]; s._bite(w); var out := Vector2.from_angle(i * TAU / 24.0); w.pos = out * (138.0 if i % 2 else Data.PLATEAU_R + 3.0); w.yaw = atan2(out.x, out.y); w.state = "leave"; w.t = 0.0; var from := w.pos; var b: Sim.P = q[2]; var rock := s.terrain.is_rock(from.x, from.y); b.pos = s.terrain.at(from + out.orthogonal() * 3.0) if rock else s._arrival(2); var far := 0.0
		for k in 100: s.tick(); far = maxf(far, w.pos.distance_to(from))
		if far < 15.0 or not s.in_belly(q[1]) or b.hp < 100.0: stuck.append([i, far, w.state, b.hp])
	ok(stuck.is_empty(), "none turns on the spot: %s" % [stuck])
## When nobody living is outside any more nobody can help: then it lets them go after the time a lone player waits for the morning.
func test_jonah_all() -> void:
	for n in [2, 8]:
		var q := pair(); var s: Sim = q[0]; q[2].pos = q[1].pos; for i in range(3, n + 1): s.join(i, "P%d" % i).pos = q[1].pos
		s._bite(q[3]); ok(s.players.values().all(s.in_belly), "%d of %d in one bite" % [n, n]); let_out(s, "%d of %d" % [n, n])
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s._bite(q[3]); run(s, 20.0); bite_too(s, b); ok(s.in_belly(a) and s.in_belly(b) and a.on != b.on, "in two serpents"); let_out(s, "two serpents")
	q = pair(); s = q[0]; a = q[1]; b = q[2]; s._bite(q[3]); run(s, 45.0); bite_too(s, b); run(s, 4.8); ok(s.in_belly(a), "whoever has less left"); run(s, 0.4); ok(a.on == 0 and s.in_belly(b), "keeps less"); run(s, 12.0); ok(s.in_belly(b), "and then there is somebody to help the other")
	for how in ["falls", "leaves", "lay there before"]:
		q = pair(); s = q[0]; a = q[1]; q[2].pos = a.pos; var c := s.join(3, "Cy"); c.pos = s.terrain.at(Vector2(60, 60)); if how == "lay there before": s.kill_player(c)
		s._bite(q[3]); if c.dead == 0.0: run(s, 10.0); ok(s.in_belly(a), "one is outside: no hurry")
		if how == "falls": s.kill_player(c)
		elif how == "leaves": s.leave(3)
		let_out(s, "the last one outside " + how); ok(how == "leaves" or c.dead > 100.0, "and they can come for whoever lies")
	q = pair(); s = q[0]; a = q[1]; q[2].pos = a.pos; s._bite(q[3]); run(s, 5.0); s.join(3, "Cy"); run(s, 40.0); ok(s.in_belly(a), "somebody comes: there is time again"); s.leave(3); let_out(s, "and goes, with little left", 5.0)
## Everybody who is in a belly now is out after that long, and not sooner.
func let_out(s: Sim, what: String, sec: float = Data.LAZARUS.soon) -> void:
	var l: Array = s.players.values().filter(s.in_belly); run(s, sec - 0.2); ok(l.size() > 0 and l.all(s.in_belly), "%s: %d wait" % [what, l.size()]); run(s, 0.5); ok(l.all(func(p): return p.on == 0 and p.hp == 100.0 and s.terrain.is_rock(p.pos.x, p.pos.z)), "%s: let out after %.0f s" % [what, sec])
## A second serpent has the other one, 80 m away.
func bite_too(s: Sim, b: Sim.P) -> void: s.parts.jonah.bites = 0; b.pos = s.terrain.at(Data.erg_center(0) + Vector2(80, 0)); s._bite(serpent(s, b.p2()))
## The day of rest holds nobody up who is in a belly or lies where they fell: their seconds run on. They have a voice, but no part in the games.
func test_rest_fallen() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var cy := s.join(3, "Cy"); var di := s.join(4, "Di"); cy.pos = s.terrain.at(Data.erg_center(0) + Vector2(60, 60)); di.pos = cy.pos; var g: Games = s.parts.games; var said := []
	s._bite(q[3]); run(s, 10.0); s.kill_player(b); s.parts.sabbath._ask("sabbath", "Rest?", func(i, v): said.append([i, v.voters.size()]); s.parts.sabbath.begin()); for i in 4: s.request(i + 1, "vote", ["sabbath", 0])
	s.tick(); ok(said == [[0, 4]] and s.resting(), "whoever is swallowed or has fallen is asked with the others: %s" % [said])
	for i in 2: s.request(i + 1, "game_call", ["race"])
	ok(g.phase == "", "and calls no game")
	s.request(3, "game_call", ["race"]); for i in 2: s.request(i + 1, "game_join", [])
	ok(g.who.keys() == [3], "nor joins one"); s.request(3, "game_leave", [])
	run(s, 39.0); ok(s.in_belly(a), "nearly 50 s"); run(s, 1.5); ok(a.on == 0 and s.terrain.is_rock(a.pos.x, a.pos.z) and s.resting(), "let go of on the dry land while all rests"); ok(absf(b.dead - 79.4) < 0.5, "and the other's count runs: %.1f" % b.dead)
	s.kill_player(cy); s.kill_player(di); s.kill_player(a); ok([a, b, cy, di].all(func(p): return p.dead > 0.0 and p.dead <= Data.LAZARUS.soon), "nobody left to help"); run(s, Data.LAZARUS.soon + 0.2); ok(a.dead == 0.0 and s.resting(), "up in their bed as soon as ever")
	# a serpent that swallowed somebody before the rest can still be made to cough
	q = pair(got); s = q[0]; a = q[1]; s._bite(q[3]); s.parts.sabbath.begin(); got.clear(); s.parts.jonah.hurt(q[3], Data.JONAH.harm); ok(a.on == 0, "wounded, it coughs")
	q = pair(got); s = q[0]; s.parts.sabbath.begin(); got.clear(); s._bite(q[3]); ok(s.in_belly(q[1]) and said_(got, "toast") == [["The serpent swallowed Ada whole. Wound it", "bad"], ["Friends can wound it. Else it lets you go by itself", "info"]], "no horn sounds on that day: %s" % [said_(got, "toast")])
## A game that begins takes nobody's friend along, and no serpent takes anybody out of it.
func test_games_fallen() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var g: Games = s.parts.games; var part = s.parts.lazarus; var cy := s.join(3, "Cy"); cy.pos = s.terrain.at(Vector2(60, 0)); w.pos = Data.erg_center(0) + Vector2(0, 100); s.parts.sabbath.begin()
	var begin := func(what: String) -> void: s.request(1, "game_call", [what]); s.request(3, "game_join", []); g.time_left = 0.01; s.tick()
	for what in ["race", "derby", "hide"]:
		a.pos = s.terrain.at(Vector2(30, 0)); b.pos = a.pos; b.dead = 0.0; b.pack = {plate = 5}; s.kill_player(b); s.request(1, "bear", [2]); ok(b.on == -1, "carried home"); s.request(1, "game_call", [what]); ok(g.phase == "call" and b.on == -1, "%s: until it begins" % what); s.request(3, "game_join", []); g.time_left = 0.01; s.tick()
		ok(g.plays(a) and b.on == 0 and part.bodies.has(2) and b.pack == {plate = 5} and b.p2().distance_to(Vector2(30, 0)) < 3.0 and s.fac.at(Factory.tile(b.pos)) == null, "%s: set down where the carrier was, on: %d, %.1f m" % [what, b.on, b.p2().distance_to(Vector2(30, 0))]); var left := b.dead
		run(s, 5.0); ok(absf(left - b.dead - 5.0) < 0.2, "%s: and the count runs" % what); if what == "hide": a.pos = b.pos; s.request(1, "bear", [2]); s.request(1, "call", [2]); ok(b.on == 0 and b.dead > 0.0, "whoever plays does not carry")
		g._over([]); ok(a.p2().distance_to(Vector2(30, 0)) < 0.1 and a.on == 0, "%s: back beside them" % what); s.request(1, "bear", [2]); ok(b.on == -1, "%s: and up again" % what); s.request(1, "set_down", [a.pos])
	b.dead = 0.0; part.bodies.clear(); b.pos = s.terrain.at(Vector2(0, 60)); a.pos = s.terrain.at(Vector2(30, 0)); begin.call("hide"); a.pos = s.terrain.at(w.pos); s._bite(w); ok(a.on == 0 and a.hp == 100.0 and s.parts.jonah.bites == 0, "no serpent swallows whoever plays, nor counts it"); g._over([])
	a.pos = s.terrain.at(w.pos); s.request(1, "game_call", ["hide"]); s.request(3, "game_join", []); s.request(2, "game_join", []); s._bite(w); ok(s.in_belly(a), "but while it is only called"); g.time_left = 0.01; s.tick(); ok(g.phase == "set" and g.who.keys() == [3, 2] and s.in_belly(a), "it begins without them")
## Let go of at the plateau it comes up at the nearest open field, soon, and stays up there: a friend can cut it or mount it.
func test_jonah_up() -> void:
	var bad := []
	for i in 48:
		var q := pair(); var s: Sim = q[0]; var w: Sim.Ent = q[3]; s._bite(w); var out := Vector2.from_angle(i * TAU / 48.0); w.pos = out * 138.0; w.yaw = atan2(out.x, out.y); w.state = "leave"; w.t = 0.0; var from := w.pos; var under := 0.0; var turns := 0; var was := "leave"
		for k in 300: s.tick(); under += Data.TICK * float(w.state != "circle"); turns += int(w.state != was); was = w.state
		if under > 7.0 or turns > 1 or not s.in_belly(q[1]) or s.terrain.is_rock(w.pos.x, w.pos.y): bad.append([i, "%.1f s under" % under, turns, w.state, w.pos.distance_to(from)])
	ok(bad.is_empty(), "up within 7 s, once and for good: %d of 48 not, %s" % [bad.size(), bad.slice(0, 6)])
## Whoever rides a serpent is out in the open as ever: thirsty in the sun, seen and struck by raiders.
func test_rider() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; b.pos = s.terrain.at(Vector2(0, 14)); s.gear = {Ada = ["hooks"]}; s.clock = 0.5; w.state = "stage"; a.worm = w.id; w.driver = 1; s.tick(); a.shade = false; a.water = 50.0; s._thirst(a, 1.0, true); ok(a.water < 50.0, "the sun dries them")
	var e := s.spawn("enemy", w.pos + Vector2(20, 0), "raider"); e.maxhp = 60.0; e.hp = 60.0; e.state = "walk"; run(s, 1.0); ok(e.pos.distance_to(w.pos) < 18.5, "raiders come for them: %.1f m" % e.pos.distance_to(w.pos))
	e.pos = w.pos + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; a.hp = 100.0; s._enemy_strike(e, Data.ENEMIES.raider); ok(a.hp < 100.0, "and strike them"); a.worm = 0; w.driver = 0; var h := s.spawn("harvester", w.pos); a.vehicle = h.id; h.driver = 1; a.hp = 100.0; s._enemy_strike(e, Data.ENEMIES.raider); ok(a.hp < 100.0, "whoever drives as well")
## A body lies on the ground, from wherever it was let go of.
func test_lazarus_air() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); b.pos = a.pos; s.kill_player(b); var low := a.pos; var flat := func(what: String) -> void: ok(b.on == 0 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.01 and s.fac.at(Factory.tile(b.pos)) == null, "%s: %.1f m up" % [what, b.pos.y - s.terrain.height(b.pos.x, b.pos.z)]); a.pos = s.terrain.at(b.p2() + Vector2(1, 0)); b.dead = 120.0; s.request(1, "bear", [2]); ok(b.on == -1, "%s: and taken up again" % what)
	s.request(1, "bear", [2]); a.pos.y += 20.0; s.tick(); s.request(1, "set_down", [a.pos]); flat.call("set down in the air")
	a.pos.y += 20.0; s.tick(); a.hp = 100.0; s.take_hit(a, 5.0, Vector2.ZERO, true, ""); flat.call("dropped in the air")
	var w := serpent(s, a.p2()); w.state = "stage"; s.gear = {Ada = ["hooks"]}; a.worm = w.id; w.driver = 1; s.tick(); s.request(1, "set_down", [a.pos]); a.worm = 0; w.driver = 0; flat.call("from a serpent's back"); s.ents.clear()
	var t := Factory.tile(low) + Vector2i(1, 0); var crate := s.fac.add("crate", t, 0); s.request(1, "set_down", [s.terrain.at(crate.center()) + Vector3.UP * 2.0]); flat.call("onto a chest"); s.fac.remove(crate)
	var h := s.spawn("harvester", a.p2()); a.vehicle = h.id; h.driver = 1; s.tick(); a.vehicle = 0; h.driver = 0; flat.call("by who climbs into something"); s.ents.clear()
	# a floor that is taken away
	s.request(1, "set_down", [low]); s.credits = 1e9; a.pos = s.terrain.at(Vector2(24, 24)); s.request(1, "build", ["room", Vector2i(16, 16), 0]); var floor_: Factory.B = s.fac.piece(Vector2i(17, 17), 0); b.pos = Vector3(35, floor_.level, 35); s.tick(); ok(absf(b.pos.y - floor_.level) < 0.01, "on a floor"); s.fac.remove(floor_); s.tick(); ok(absf(b.pos.y - s.terrain.height(35, 35)) < 0.01, "and on the ground when it is gone: %.2f" % (b.pos.y - s.terrain.height(35, 35)))
## Whoever bears the blame, inside a serpent or as a body: no bait, nothing lost, and the horns stay on. Nor does anybody bite a fruit from in there.
func test_belly_goat() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var g: Scapegoat = s.parts.scapegoat; g.goat = "Ada"; g._id = a.id; g.time_left = 3600.0; ok(g.bait().z > 0.0, "bait on their feet"); s._bite(q[3]); ok(s.in_belly(a) and g.bait().z < 0.0, "none in a belly")
	var f: Fruit = s.parts.fruit; f.at = a.p2(); f.hang = ["abundance", "thorns", 3]; s.request(1, "bite", [3]); ok(f.eaten.is_empty(), "no fruit reaches in there"); f.hang = []; run(s, 5.0); ok(g.state().goat == "Ada", "horns stay on"); s.parts.jonah.out(q[3].id, "wound"); s.ents.clear(); ok(g.bait().z > 0.0, "bait again")
	s.kill_player(a); run(s, 3.0); ok(a.dead > 100.0 and g.bait().z < 0.0 and g.state().goat == "Ada", "a body is no bait"); b.pos = a.pos; s.request(2, "call", [1]); ok(a.dead == 0.0 and g.bait().z > 0.0 and g.ward(a) == Data.GOAT.ward, "raised: as before")
	s.kill_player(a); s.parts.votes.ask("x", "?", ["1", "2"], [1, 2], 20.0, func(_i, _v): pass); s.request(1, "vote", ["x", 1]); ok(s.parts.votes.now().who().any(func(w): return w[0] == "Ada"), "whoever has fallen may still answer")
## Raiders and blows go for people on their feet, not for who is inside something or lies fallen.
func test_afoot() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; ok(s.afoot(a), "on foot"); for k in ["vehicle", "worm", "on"]: a.set(k, 7); ok(not s.afoot(a), k); a.set(k, 0)
	a.on = -2; ok(s.afoot(a), "carried people can be hit"); a.on = 0; b.pos = s.terrain.at(Data.erg_center(0) + Vector2(24, 0)); s._bite(w); w.hp = 1e9; w.maxhp = 1e9
	var e := s.spawn("enemy", w.pos + Vector2(3, 0), "raider"); e.maxhp = 60.0; e.hp = 60.0; e.state = "walk"; w.state = "stage"; run(s, 1.0); ok(e.pos.distance_to(b.p2()) < 20.0 and a.hp == 100.0, "past the belly to the one outside: %.1f m" % e.pos.distance_to(b.p2()))
	e.pos = w.pos + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; s.players.erase(2); s._enemy_strike(e, Data.ENEMIES.raider); ok(a.hp == 100.0 and a.on == w.id, "no blow reaches in there")
## Whoever falls beside a friend lies there with the pack, until the friend has carried them home and calls, or raises them on the spot.
func test_lazarus() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); var part: Part = s.parts.lazarus; var told := Probe_.new(); s.add_part("probe", told); var full := {plate = 7, gear = 1}
	var out := Data.erg_center(0); var fall := func(at := out) -> void: s.ents.clear(); b.dead = 0.0; b.hp = 100.0; a.pos = s.terrain.at(at + Vector2(3, 0)); b.pos = s.terrain.at(at); b.pack = full.duplicate(); s.kill_player(b)
	s.kill_player(b); b.dead = 0.0; got.clear(); told.told.clear(); fall.call()
	ok(b.dead == 120.0 and b.pack == full and part.bodies.has(2) and s.slow_state().parts.lazarus == {bodies = [2], linen = {}}, "the body stays, the pack on it"); ok(said_(got, "laid") == [[2, b.pos]] and said_(got, "died").size() == 1 and told.told == [["fell", "Bo", []]], "all are told where: %s" % [got])
	# home over a shoulder
	s.request(1, "bear", [2]); ok(b.on == -1 and b.seat == Sim.HELPED, "carried"); s.request(2, "kick", []); run(s, 20.0); ok(b.on == -1 and absf(b.dead - 100.0) < 0.2, "for as long as it takes"); got.clear(); s.request(1, "call", [2]); ok(b.dead > 0.0 and b.on == -1 and got.is_empty(), "not out there with a body on the shoulder")
	var bed := s.fac.add("bed", Vector2i(30, 0), 0); a.pos = s.terrain.at(bed.center() + Vector2(4, 0)); run(s, 0.2); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 60.0 and b.pack == full and b.on == 0 and part.bodies.is_empty(), "come forth")
	ok(b.p2().distance_to(a.p2()) < 1.5 and part.state().linen[2] > 59.0, "beside the friend, in linen"); ok(said_(got, "spawn") == [b.pos] and said_(got, "risen") == [[2, 1, 1]] and said_(got, "toast") == [["Bo, come forth.", "faith"]] and told.told.slice(-2) == [["called", "Ada", ["Bo"]], ["rose", "Bo", []]], "said: %s" % [got])
	run(s, 59.5); ok(part.state().linen.has(2), "for a minute"); run(s, 1.0); ok(part.state().is_empty() and not s.slow_state().parts.has("lazarus"), "and no longer")
	a.yaw = PI * 0.5; for i in 4: fall.call(); b.water = 10.0; b.parched = 3; s.request(1, "bear", [2]); a.pos = s.terrain.at(bed.center() + Vector2.from_angle(i * PI * 0.5) * 1.9); s.request(1, "call", [2]); ok(s.fac.at(Factory.tile(b.pos)) == null and b.p2().distance_to(a.p2()) < 1.5 and b.water == 50.0 and b.parched == 0, "never into the bed: %s" % b.pos)
	# what counts as home
	fall.call(); s.request(1, "bear", [2]); a.pos = s.terrain.at(bed.center() + Vector2(6, 0)); s.request(1, "set_down", [s.terrain.at(bed.center() + Vector2(7, 0))]); ok(b.on == 0 and b.dead > 0.0, "set down"); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 60.0 and b.pack == full, "beside a bed it need not be on the shoulder")
	var c := bed.center(); ok(part.place(c + Vector2(9.4, 0)) and not part.place(c + Vector2(9.6, 0)), "8 m from a bed, and a little for the line"); var h := s.fac.home().center(); ok(part.place(h + Vector2(0, 15.4)) and not part.place(h + Vector2(0, 15.6)), "14 m from the cottage")
	# where they fell
	fall.call(); part.linen.clear(); told.told.clear(); got.clear(); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 25.0 and b.pack == {plate = 3} and b.p2() == out and part.linen.is_empty(), "on the spot, with half of it: %s" % [b.pack]); ok(said_(got, "risen") == [[2, 2, 1]] and said_(got, "toast") == [["Ada raised Bo up", "good"]] and told.told == [["called", "Ada", ["Bo"]], ["rose", "Bo", []]], "said: %s" % [got])
	for near in [["enemy", "walk"], ["worm", "circle"], ["worm", "emerge"]]:
		fall.call(); var e := s.spawn(near[0], out + Vector2(0, 11.9), "raider" if near[0] == "enemy" else ""); e.state = near[1]; got.clear(); s.request(1, "call", [2]); ok(b.dead > 0.0 and got == [["toast", ["Not while an enemy stands so near", "bad"], 1]], "not with a %s there: %s" % [near[0], got]); e.pos.y = out.y + 12.1; s.request(1, "call", [2]); ok(b.dead == 0.0, "12.1 m are enough")
	fall.call(); var deep := s.spawn("worm", out); deep.state = "approach"; s.request(1, "call", [2]); ok(b.dead == 0.0, "one under the ground is no matter")
	# help is no prank, and only a friend on their own feet beside them can give it
	b.fair = false; a.fair = false; s.rules.pranks = false; fall.call(); s.request(1, "bear", [2]); ok(b.on == -1, "nobody opts out of help"); s.request(2, "wake", []); b.fair = true; a.fair = true
	for acts in ["bear", "call"]:
		fall.call(); var no := func(why: String) -> void: s.request(1, acts, [2]); ok(b.on == 0 and b.dead > 0.0, "%s: %s" % [acts, why])
		a.pos = b.pos + Vector3(3.8, 0, 0); no.call("from 3.8 m"); a.pos = b.pos + Vector3(1, 0, 0); for k in ["vehicle", "worm", "on"]: a.set(k, 77); no.call(k); a.set(k, 0)
		a.dead = 5.0; no.call("fallen oneself"); a.dead = 0.0; for junk in [[], ["x"], [9], [null], [1]]: s.request(1, acts, junk); ok(b.on == 0 and b.dead > 0.0 and a.on == 0, "nonsense: %s" % [junk])
		a.pos = b.pos + Vector3(3.6, 0, 0); s.request(1, acts, [2]); ok(b.on == -1 or b.dead == 0.0, "%s from 3.6 m" % acts); s.request(1, acts, [2]); s.request(2, "wake", [])
	b.dead = 0.0; b.hp = 100.0; b.on = 0; part.bodies.clear(); s.request(1, "bear", [2]); s.request(1, "call", [2]); ok(b.on == 0 and b.hp == 100.0, "nobody who stands is borne or called")
	# a friend who carries can be struck, and the body lies there again
	fall.call(); s.request(1, "bear", [2]); a.hp = 100.0; s.take_hit(a, 5.0, Vector2.ZERO, true, ""); ok(b.on == 0 and part.bodies.has(2) and b.pack == full, "dropped, no more"); s.request(1, "bear", [2]); ok(b.on == -1, "and taken up again")
## Bodies are left alone, and lie where a friend can get at them.
func test_lazarus_place() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; b.pos = a.pos + Vector3(6, 0, 0); s.kill_player(b); w.pos = b.p2(); a.pos = s.terrain.at(a.p2() + Vector2(-60, 0)); s._bite(w); ok(b.dead == 120.0 and b.on == 0 and b.pack == {plate = 5} and s.parts.jonah.bites == 0, "a serpent does not eat them"); s.ents.clear()
	var at := Vector2(60, 60); b.dead = 0.0; b.pos = s.terrain.at(at); s.kill_player(b); a.pos = s.terrain.at(Vector2(-60, 60)); var crate := s.fac.add("crate", Vector2i(35, 30), 0); var e := s.spawn("enemy", at + Vector2(2, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; run(s, 6.0); ok(b.dead > 100.0 and b.pack == {plate = 5} and crate.hp < crate.maxhp, "a raider beside a body burns what stands there: %.0f of %.0f" % [crate.hp, crate.maxhp]); s.ents.clear()
	var ground := func(p: Sim.P) -> bool: return absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.01 and (s.fac.at(Factory.tile(p.pos)) == null) and p.vehicle == 0 and p.worm == 0 and p.on == 0
	var c := Data.erg_center(0); var up := func() -> void: s.ents.clear(); b.dead = 0.0; b.hp = 100.0; b.on = 0; b.seat = 0
	# beside what they drove, rode or flew
	up.call(); w = serpent(s, c); s.parts.jonah.bites = 1; var h := s.spawn("harvester", c + Vector2(4, 0)); h.maxhp = 100.0; h.hp = 100.0; h.yaw = 0.7; h.driver = 2; b.vehicle = h.id; b.pos = s.terrain.at(h.pos); b.hp = 60.0; s._bite(w); ok(b.dead == 120.0 and not s.ents.has(h.id) and ground.call(b) and absf(b.p2().distance_to(h.pos) - 5.5) < 0.01, "a harvester cast down: beside its place, %.1f m" % b.p2().distance_to(h.pos))
	up.call(); var g := s.spawn("harvester", c, "leviathan"); g.maxhp = 100.0; g.hp = 100.0; g.driver = 2; b.vehicle = g.id; b.pos = s.terrain.at(c); s.kill_player(b); ok(ground.call(b) and absf(b.p2().distance_to(c) - Data.GIANTS.leviathan.half.x - 1.5) < 0.01 and g.driver == 0, "a giant is wide: %.1f m" % b.p2().distance_to(c))
	up.call(); var fly := s.spawn("thopter", c); fly.y = 90.0; fly.driver = 2; b.vehicle = fly.id; b.pos = Vector3(c.x, 90.0, c.y); s.kill_player(b); ok(ground.call(b) and b.p2().distance_to(c) < 6.0, "fallen from the sky: on the ground")
	up.call(); w = serpent(s, c); w.driver = 2; w.state = "ride"; b.worm = w.id; b.pos = s.terrain.at(c) + Vector3.UP * 5.0; s.kill_player(b); ok(ground.call(b) and b.p2().distance_to(c) > 5.0 and w.state == "leave", "off a serpent's back")
	up.call(); b.pos = s.terrain.at(c) + Vector3.UP * 6.0; s.kill_player(b); ok(ground.call(b) and b.p2() == c, "out of the air"); up.call(); s.hold(b, -1, 0); s.kill_player(b); ok(ground.call(b) and s.held_by(-1).is_empty(), "off a shoulder"); up.call(); fly = s.spawn("thopter", c); fly.y = 90.0; s.hold(b, fly.id, 1); s.kill_player(b); ok(ground.call(b) and b.pack == {plate = 5}, "off a seat")
	# on a floor
	up.call(); s.credits = 1e9; a.pos = s.terrain.at(Vector2(24, 24)); s.request(1, "build", ["room", Vector2i(16, 16), 0]); var floor_: Factory.B = s.fac.piece(Vector2i(17, 17), 0); ok(floor_ != null, "a room"); b.pos = Vector3(35, floor_.level + 1.0, 35); s.kill_player(b); ok(absf(b.pos.y - floor_.level) < 0.01, "indoors on the floor")
## It never takes longer than today for somebody whom nobody can raise.
func test_lazarus_ends() -> void:
	var got := []; var s: Sim; var a: Sim.P; var b: Sim.P; var part: Part
	var up_after := func(s_: Sim, p: Sim.P) -> float:
		var t := 0.0; while p.dead > 0.0 and t < 200.0: s_.tick(); t += 0.1
		return t
	for q in [[3.0, true, 5.0], [30.0, true, 0.05], [0.0, false, 120.0]]:
		got.clear(); var o := pair(got); s = o[0]; b = o[2]; part = s.parts.lazarus; s.ents.clear(); s.kill_player(b); run(s, q[0]); if q[1]: s.request(2, "wake", []); ok(part.bodies.is_empty() and b.pack.is_empty() and s.held_by(-1).is_empty(), "no body any more"); s.request(2, "wake", [])
		var t: float = up_after.call(s, b); ok(absf(t - q[2]) < 0.15 and b.hp == 100.0 and b.pos == s._arrival(2) and b.pack.is_empty() and part.bodies.is_empty() and said_(got, "risen") == [[2, 0, 0]], "%s: up after %.1f s more" % [q, t])
	s.request(2, "wake", []); ok(b.dead == 0.0 and b.hp == 100.0, "nobody wakes who is up")
	# alone it is as ever
	s = sim(); s.raid_t = 1e9; got.clear(); s.emit = func(m, d, p = 0): got.append([m, d, p]); a = s.join(1, "Ada"); a.pack = {plate = 7}; s.kill_player(a); ok(a.dead == 8.0 and a.pack.is_empty() and s.parts.lazarus.bodies.is_empty() and said_(got, "laid").is_empty(), "alone: 8 s, the pack gone"); ok(absf(up_after.call(s, a) - 8.0) < 0.15, "and up")
	# the last friend falls or leaves
	for k in 6:
		var how: String = ["falls", "leaves", "leaves with them on the shoulder"][k / 2]; var late: float = [2.0, 30.0][k % 2]
		var o := pair(); s = o[0]; a = o[1]; b = o[2]; part = s.parts.lazarus; s.ents.clear(); s.kill_player(b); a.pos = b.pos; run(s, late); if how.ends_with("shoulder"): s.request(1, "bear", [2]); ok(b.on == -1, "carried")
		if how == "falls": s.kill_player(a); ok(a.dead == 8.0 and a.pack.is_empty(), "the last one: as ever")
		else: s.leave(1)
		ok(part.bodies.is_empty() and b.on == 0 and b.pack.is_empty(), "%s: nobody waits" % how); var t: float = up_after.call(s, b); ok(absf(t - maxf(0.05, 8.0 - late)) < 0.15 and b.p2().distance_to(s._arrival(2).x * Vector2.RIGHT + s._arrival(2).z * Vector2.DOWN) < 0.1, "%s after %.0f s: up after %.1f s" % [how, late, t])
	# a third friend is still there. One in a belly comes out for it
	var o := pair(); s = o[0]; a = o[1]; b = o[2]; part = s.parts.lazarus; var c := s.join(3, "Cy"); c.pos = s.terrain.at(Vector2(60, 60)); s.kill_player(b); s.kill_player(a); ok(part.bodies.keys() == [2, 1] and a.dead == 120.0, "two lie, one can raise them"); s.leave(3); ok(part.bodies.is_empty() and a.dead == 8.0 and b.dead == 8.0, "until that one leaves")
	o = pair(); s = o[0]; a = o[1]; b = o[2]; s._bite(o[3]); s.kill_player(b); s.tick(); ok(a.on == 0 and b.dead > 119.0 and s.parts.lazarus.bodies.has(2), "who sits in a belly is out at once and can come")
	# whoever leaves while lying
	o = pair(); s = o[0]; b = o[2]; var had: int = s.storage.plate; s.ents.clear(); s.kill_player(b); s.leave(2); ok(s.parts.lazarus.state().is_empty() and s.storage.plate == had + 5, "their pack is in the stores, once"); run(s, 130.0); b = s.join(2, "Bo"); ok(b.dead == 0.0 and b.pack.is_empty() and s.parts.lazarus.state().is_empty(), "and they come back whole")
	# carried when the time is up
	o = pair(); s = o[0]; a = o[1]; b = o[2]; s.ents.clear(); s.kill_player(b); a.pos = b.pos; s.request(1, "bear", [2]); run(s, 121.0); ok(b.dead == 0.0 and b.on == 0 and b.pos == s._arrival(2), "off the shoulder and into bed")
## In a belly and lying dead the land above gives nothing and takes nothing, from the first moment on. A friend is called back from withered land as from any.
func test_jonah_withered() -> void:
	for v in [0.0, 1.0]:
		var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var l: Land = s.parts.land; l.fix(v); s.clock = 0.5; s.ents.clear(); run(s, 1.5); ok(a.land == v and a.water < 100.0, "by day out there you feel it")
		var w := serpent(s, a.p2()); s._bite(w); a.water = 71.0; a.parched = 0; a.hp = 50.0; a.hurt_t = 99.0; got.clear(); run(s, 20.0); ok(s.in_belly(a) and a.water == 71.0 and a.hp == 50.0 and said_(got, "toast").is_empty(), "swallowed on land at %.0f: %.2f water, %.2f health" % [v, a.water, a.hp])
		a.hurt_t = 0.0; s.parts.jonah.out(w.id, "sick"); s.ents.clear(); run(s, 1.5); ok(a.land == v and a.water < 71.0, "out again you do")
		b.water = 71.0; b.parched = 0; s.kill_player(b); got.clear(); run(s, 20.0); ok(b.water == 71.0 and b.hp <= 0.0 and said_(got, "toast").filter(func(o): return "drying" in o[0]).size() <= 1, "nor does the body thirst or heal: %.2f, %.2f" % [b.water, b.hp])
		a.pos = b.pos + Vector3(1, 0, 0); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 25.0, "and it can be called where it lies: %.0f" % b.hp)
## Nothing can be built over somebody who lies there, nor do they lie on top of a machine: a friend has to reach them.
func test_lazarus_built() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); b.pos = s.terrain.at(Vector2(61, 61)); s.kill_player(b); got.clear(); run(s, 1.0); ok(said_(got, "laid").is_empty() and b.p2() == Vector2(61, 61), "they lie still"); s.fac.add("shack", Vector2i(29, 29), 0); s.tick()
	ok(s.fac.at(Factory.tile(b.pos)) == null and b.p2().distance_to(Vector2(61, 61)) < 6.0 and s.parts.lazarus.bodies.has(2), "beside what was built: %s" % b.p2()); ok(said_(got, "laid") == [[2, b.pos]], "and their own machine knows"); got.clear(); run(s, 1.0); ok(said_(got, "laid").is_empty(), "once"); a.pos = s.terrain.at(b.p2() + (b.p2() - Vector2(61, 61)).normalized()); s.request(1, "bear", [2]); ok(b.on == -1, "within reach")
	q = pair(got); s = q[0]; b = q[2]; s.ents.clear(); s.fac.add("crate", Vector2i(30, 30), 0); b.pos = s.terrain.at(Vector2(61, 61)) + Vector3.UP * 2.1; got.clear(); s.kill_player(b); ok(s.fac.at(Factory.tile(b.pos)) == null and said_(got, "laid") == [[2, b.pos]], "fallen on top of a chest: beside it")
## What they carried is counted once, whatever happens to them.
func test_lazarus_pack() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; a.pack = {plate = 7}; b.pack = {plate = 5}; var all := func() -> int: return s.storage.plate + a.pack.get("plate", 0) + b.pack.get("plate", 0)
	var sum: int = all.call()
	s.join(3, "Cy").pos = s.terrain.at(Vector2(60, 60)); s._bite(q[3]); s.kill_player(b); ok(s.in_belly(a) and b.dead > 0.0 and all.call() == sum, "one in a belly, one fallen"); var d := s.to_save(); ok(d.storage.plate == sum, "saved: each pack once"); var o := Sim.from_save(d); ok(o.storage.plate == sum and o.parts.lazarus.state().is_empty(), "and opened")
	s.parts.jonah.out(q[3].id, "wound"); s.ents.clear(); a.pos = b.pos; s.request(1, "bear", [2]); a.pos = s.terrain.at(Vector2(0, 14)); s.request(1, "call", [2]); ok(b.dead == 0.0 and all.call() == sum, "called forth: nothing lost, nothing won"); s.kill_player(b); s.leave(2); b.pack = {}; ok(all.call() == sum, "and into the stores when they leave")
## The way of somebody lying in a stream: as goods go, round bends, by partings, under burrows, and always out again.
func test_drift() -> void:
	var s := sim(); var f := s.fac; var none := Vector2.ZERO; var mid := func(x: int, y: int) -> Vector2: return Vector2(x, y) * 2.0 + Vector2.ONE
	var go := func(d: Drift, sec: float, look := Vector2.ZERO) -> int:
		for i in roundi(sec / 0.05): var r := d.step(0.05, look); if r != Drift.RUN: return r
		return Drift.RUN
	# round and round: 6 x 4 with four bends
	var ring := []; for x in range(20, 25): ring.append([x, 20, 0])
	for y in range(20, 23): ring.append([25, y, 1])
	for x in range(25, 20, -1): ring.append([x, 23, 2])
	for y in range(23, 20, -1): ring.append([20, y, 3])
	for q in ring: f.add("belt1", Vector2i(q[0], q[1]), q[2])
	ok(ring.size() == 16, "a ring"); var d := Drift.start(f, mid.call(22, 20)); var from: Vector2 = d.at; var last := from; var far := 0.0; var jump := 0.0; var turn := 0.0; var all := true; var laps := []; var way := d.dir
	for i in 1200:
		all = all and d.step(0.05, Vector2(0.6, 0.8)) == Drift.RUN; var t := Vector2(floorf(d.at.x * 0.5), floorf(d.at.y * 0.5)) * 2.0 + Vector2.ONE; far = maxf(far, d.at.distance_to(t)); jump = maxf(jump, d.at.distance_to(last)); turn = maxf(turn, absf(way.angle_to(d.dir))); way = d.dir
		if d.at.x >= from.x and last.x < from.x and absf(d.at.y - from.y) < 0.2: laps.append((i + 1) * 0.05)
		last = d.at; all = all and absf(d.dir.length() - 1.0) < 0.001 and not d.under and d.speed == 4.0
	ok(all, "a minute in a ring"); ok(far < 1.01, "never out of the water: %.3f m" % far); ok(jump < 4.0 * 0.05 * 1.05, "no jump: %.3f m" % jump); ok(turn < 0.2, "nor any sudden turn: %.2f" % turn); ok(laps.size() == 7 and absf(laps[0] - 8.0) < 0.1 and absf(laps[6] - 56.0) < 0.1, "a round takes 8 s: %s" % [laps])
	# where one may lie down
	f.add("splitter", Vector2i(30, 10), 0); f.add("sorter", Vector2i(32, 10), 0); f.add("tunnel", Vector2i(34, 10), 0); f.add("crate", Vector2i(36, 10), 0)
	ok(Drift.start(f, mid.call(30, 10)) != null and Drift.start(f, mid.call(32, 10)) != null, "a parting and an eye too"); ok(Drift.start(f, mid.call(34, 10)) == null and Drift.start(f, mid.call(36, 10)) == null and Drift.start(f, mid.call(50, 50)) == null, "no burrow, no crate, no grass"); ok(Drift.start(f, mid.call(22, 20) + Vector2(0.5, 0.7)).at.is_equal_approx(mid.call(22, 20) + Vector2(0.5, 0.0)), "where they fell, in the middle of the water")
	# a parting: the look chooses, else the first exit from its own direction on
	for kind in ["splitter", "sorter"]:
		var y := 30 if kind == "splitter" else 40; for x in 3: f.add("belt1", Vector2i(20 + x, y), 0)
		f.add(kind, Vector2i(23, y), 0); f.add("belt1", Vector2i(24, y), 0); f.add("belt1", Vector2i(23, y - 1), 3); f.add("belt1", Vector2i(23, y + 1), 1)
		for q in [["left", Vector2(0, -1)], ["right", Vector2(0, 1)], ["ahead", Vector2(1, 0)], ["back", Vector2(-1, 0), Vector2(1, 0)], ["nowhere", none, Vector2(1, 0)], ["left and up, still left", Vector2(0.3, -0.7), Vector2(0, -1)]]:
			d = Drift.start(f, mid.call(20, y)); var r: int = go.call(d, 9.0, q[1]); ok(r == Drift.OUT and d.at.is_equal_approx(mid.call(23, y) + q[-1] * 3.0) and d.dir.is_equal_approx(q[-1]), "%s, looking %s: %s" % [kind, q[0], d.at - mid.call(23, y)])
	f.set_rot(f.at(Vector2i(23, 30)), 1); d = Drift.start(f, mid.call(20, 30)); go.call(d, 9.0); ok(d.dir == Vector2(0, 1), "its own direction comes first"); f.set_rot(f.at(Vector2i(23, 30)), 0)
	f.remove(f.at(Vector2i(24, 30))); f.add("belt1", Vector2i(24, 30), 2); d = Drift.start(f, mid.call(20, 30)); go.call(d, 9.0, Vector2(1, 0)); ok(d.dir == Vector2(0, 1), "not against a stream that flows in"); f.remove(f.at(Vector2i(24, 30))); f.add("crate", Vector2i(24, 30), 0); d = Drift.start(f, mid.call(20, 30)); go.call(d, 9.0, Vector2(1, 0)); ok(d.dir == Vector2(0, 1), "nor into a machine while there is a stream")
	for y in [29, 31]: f.remove(f.at(Vector2i(23, y)))
	d = Drift.start(f, mid.call(20, 30)); ok(go.call(d, 9.0) == Drift.SPIT and d.into == f.at(Vector2i(24, 30)), "else into the machine"); f.remove(f.at(Vector2i(24, 30))); d = Drift.start(f, mid.call(20, 30)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(23, 30)), "no way on")
	d = Drift.start(f, mid.call(23, 40) + Vector2(0.8, 0.0)); ok(go.call(d, 9.0, Vector2(0, 1)) == Drift.OUT and d.dir == Vector2(0, 1), "lying down past the middle of it"); d = Drift.start(f, mid.call(23, 40) + Vector2(0.8, 0.0)); d.step(0.01, Vector2(1, 0)); ok(d.at.x > mid.call(23, 40).x + 0.8, "or straight on from there")
	# burrows
	for q in [[60, 6], [64, 7], [68, 1]]:
		var y: int = q[0]; var n: int = q[1]; f.add("belt2", Vector2i(20, y), 0); f.add("tunnel", Vector2i(21, y), 0); f.add("tunnel", Vector2i(21 + n, y), 0); f.add("belt2", Vector2i(22 + n, y), 0); d = Drift.start(f, mid.call(20, y)); var below := 0.0; var r := Drift.RUN; var side := 0.0; var prev := d.at; jump = 0.0
		while r == Drift.RUN and below < 9.0: r = d.step(0.02, none); below += 0.02 if d.under else 0.0; side = maxf(side, absf(d.at.y - y * 2.0 - 1.0)); jump = maxf(jump, d.at.distance_to(prev)); prev = d.at
		if n == 7: ok(r == Drift.OUT and below == 0.0 and d.at.distance_to(mid.call(21, y)) < 1.01, "too far: out at the mouth"); continue
		ok(absf(below - n * 0.2) < 0.06, "%d tiles, below for %.2f s" % [n, below]); ok(r == Drift.OUT and not d.under and d.at.is_equal_approx(mid.call(22 + n, y) + Vector2(1, 0)) and side < 0.001 and jump < 0.21, "up again and on")
	f.remove(f.at(Vector2i(28, 60))); f.add("tunnel", Vector2i(28, 60), 0); f.add("tunnel", Vector2i(31, 60), 0); f.add("belt2", Vector2i(32, 60), 0); d = Drift.start(f, mid.call(20, 60)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(32, 60) + Vector2(1, 0)), "one burrow after another")
	f.add("belt2", Vector2i(27, 59), 1); d = Drift.start(f, mid.call(27, 59)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(27, 59) + Vector2(0, 1)), "an exit is no way in"); f.add("belt2", Vector2i(21, 59), 1); d = Drift.start(f, mid.call(21, 59)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(32, 60) + Vector2(1, 0)), "a mouth is, from the side too")
	f.add("belt2", Vector2i(22, 70), 2); f.add("tunnel", Vector2i(21, 70), 0); f.add("tunnel", Vector2i(19, 70), 0); d = Drift.start(f, mid.call(22, 70)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(22, 70) - Vector2(1, 0)), "not in by the wrong end")
	for gone in [21, 27]:
		d = Drift.start(f, mid.call(20, 60)); go.call(d, 0.7); ok(d.under, "below"); f.remove(f.at(Vector2i(gone, 60))); var r: int = go.call(d, 9.0); ok(r == Drift.OUT and not d.under and d.at.distance_to(mid.call(27, 60)) < 14.0 and (gone == 21 or d.at.is_equal_approx(mid.call(27, 60))), "the burrow breaks: never left below"); f.add("tunnel", Vector2i(gone, 60), 0)
	# ends
	f.add("belt1", Vector2i(20, 80), 0); d = Drift.start(f, mid.call(20, 80)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(20, 80) + Vector2(1, 0)) and d.into == null, "in the open")
	f.add("crate", Vector2i(21, 80), 0); d = Drift.start(f, mid.call(20, 80)); ok(go.call(d, 9.0) == Drift.SPIT and d.into == f.at(Vector2i(21, 80)) and d.at.is_equal_approx(mid.call(20, 80) + Vector2(1, 0)), "machines take nobody")
	var tower := f.add("seller", Vector2i(21, 84), 0); f.add("belt1", Vector2i(20, 85), 0); d = Drift.start(f, mid.call(20, 85)); ok(go.call(d, 9.0) == Drift.SOLD and d.into == tower, "the Tower does")
	f.add("belt1", Vector2i(39, 85), 0); f.add("splitter", Vector2i(40, 85), 0); tower = f.add("seller", Vector2i(41, 84), 0); d = Drift.start(f, mid.call(39, 85)); ok(tower != null and go.call(d, 9.0, Vector2(0, 1)) == Drift.SOLD and d.into == tower and d.at.is_equal_approx(mid.call(40, 85) + Vector2(1, 0)), "so does one at the only exit of a parting, wherever they look")
	f.add("belt1", Vector2i(20, 90), 0); f.add("belt1", Vector2i(21, 90), 2); d = Drift.start(f, mid.call(20, 90)); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(20, 90) + Vector2(1, 0)), "two streams head on")
	# changed underneath
	for x in 6: f.add("belt1", Vector2i(20 + x, 94), 0)
	d = Drift.start(f, mid.call(20, 94)); ok(go.call(d, 1.0) == Drift.RUN, "on its way"); var here := d.at; f.remove(f.at(Vector2i(22, 94))); ok(d.step(0.05, none) == Drift.OUT and d.at == here, "taken away: out where they are"); f.add("belt1", Vector2i(22, 94), 0)
	d = Drift.start(f, mid.call(20, 94)); go.call(d, 1.0); f.set_rot(f.at(Vector2i(22, 94)), 1); ok(d.step(0.05, none) == Drift.RUN and d.dir == Vector2(0, 1), "turned: the new way"); ok(go.call(d, 9.0) == Drift.OUT and d.at.is_equal_approx(mid.call(22, 94) + Vector2(0, 1)), "to its end")
	d = Drift.start(f, mid.call(20, 60)); go.call(d, 0.15); f.set_rot(f.at(Vector2i(21, 60)), 1); ok(d.step(0.05, none) == Drift.OUT, "a mouth that turns lets go"); f.set_rot(f.at(Vector2i(21, 60)), 0)
	# the size of a step does not matter
	for x in 14: f.add("belt3", Vector2i(20 + x, 98), 0)
	var a := Drift.start(f, mid.call(20, 98)); var b := Drift.start(f, mid.call(20, 98)); a.step(1.0, none); for i in 20: b.step(0.05, none)
	ok(a.at.distance_to(b.at) < 0.05 and absf(a.at.x - mid.call(20, 98).x - 20.0) < 0.05 and a.speed == 20.0, "one long step or twenty short ones: %s, %s" % [a.at, b.at])
	a = Drift.start(f, mid.call(20, 20)); ok(a.step(1e6, none) == Drift.RUN, "a step without end ends")
	b = Drift.start(f, mid.call(20, 98)); var e := mid.call(20 + Drift.MOST, 98) + Vector2(1, 0) as Vector2; ok(b.step(5.0, none) == Drift.RUN and b.at.is_equal_approx(e) and b.dir == Vector2(1, 0), "stopped after %d tiles, in the water and between two of them: %s" % [Drift.MOST, b.at]); ok(go.call(b, 9.0) == Drift.OUT and b.at.is_equal_approx(mid.call(33, 98) + Vector2(1, 0)), "and it goes on from there")
## Looks, beds, votes and messages all go by name, so no two people in a crew have the same.
func test_names() -> void:
	var s := sim(); var n := func(peer: int, name: String) -> String: return s.join(peer, name).name
	ok(n.call(1, "Asher") == "Asher" and n.call(2, "Asher") == "Asher 2" and n.call(3, " aSHER ") == "aSHER 3", "the second and the third, however they write it"); ok(s.slow_state().players.map(func(q): return q[1]) == ["Asher", "Asher 2", "aSHER 3"], "everybody hears it that way")
	s.leave(2); ok(n.call(4, "ASHER") == "ASHER 2", "whoever left frees their name"); ok(n.call(5, "asher 2") == "asher 2 2", "a number of one's own is part of the name"); ok(n.call(6, "") == "Worker" and n.call(7, " ") == "Worker 2", "nor the nameless")
	s = sim(); var long := "Nebuchadnezzar of Babylon"; var a: String = n.call(1, long); var b: String = n.call(2, long); ok(a == "Nebuchadnezzar of Ba" and b == "Nebuchadnezzar of 2" and n.call(3, b) == "Nebuchadnezzar of 3", "never longer than 20: %s, %s" % [a, b]); for i in 9: s.join(10 + i, long)
	var seen := {}; for p: Sim.P in s.players.values(): seen[p.name.to_lower()] = true; ok(p.name.length() <= 20, p.name)
	ok(seen.size() == s.players.size(), "ten and more too: %s" % [seen.keys()]); s = sim(); for i in [1, 2]: s.join(i, "Asher"); s.request(i, "look", [Look.any(i)])
	ok(s.players[2].name == "Asher 2" and s.welcome(1).looks == {1: Look.any(1), 2: Look.any(2)} and Look.any(1) != Look.any(2), "each Asher has their own look"); s = sim(); s.join(1, "Asher"); ok(n.call(1, "Asher") == "Asher", "nobody stands in their own way")
## Who comes back is known by the id of their machine, and has the name again that their gear and bed go by. Also when their old self still stands there.
func test_folk() -> void:
	var s := sim(); s.gear = {}; var A := "00000000000000aa"; var B := "00000000000000bb"; var ka := s.folk_key(A); var kb := s.folk_key(B); var t := Probe_.new(); s.add_part("probe", t); var told := []; s.emit = func(m, d, to = 0): told.append([m, d, to])
	var n := func(peer: int, name: String, id: Variant = "") -> String: return s.join(peer, name, id).name
	ok(n.call(2, "Asher", A) == "Asher" and n.call(3, "Asher", B) == "Asher 2", "two of them"); s.gear["Asher"] = ["shield"]; s.gear["Asher 2"] = ["bag"]; s.leave(2); s.leave(3)
	ok(n.call(4, "Asher", B) == "Asher 2" and s.has_gear(s.players[4], "bag") and not s.has_gear(s.players[4], "shield"), "the second one stays the second, also alone"); ok(n.call(5, "asher", A) == "Asher" and s.has_gear(s.players[5], "shield"), "and the first the first")
	# a crash: the old connection has not been given up yet
	s.players[5].pack = {plate = 7}; var had: int = s.storage.get("plate", 0); var b := s.fac.add("bed", Vector2i(20, 20), 0); s.beds["Asher"] = b.id; t.gone.clear()
	ok(n.call(6, "Asher", A) == "Asher" and not s.players.has(5) and s.players.size() == 2, "they take their own place"); ok(t.gone == ["Asher"] and s.storage.get("plate", 0) == had + 7, "the old one left as anybody does"); ok(s.players[6].p2().distance_to(b.center()) < 0.1 and s.has_gear(s.players[6], "shield"), "in their own bed, with their gear")
	var high: float = s.terrain.height(b.center().x, b.center().y) + 0.7; ok(absf(s.players[6].pos.y - high) < 0.01, "a bed whose floor is broken stands on the ground: %s" % s.players[6].pos); s.players[6].pos = Vector3.ZERO; s.players[6].dead = 0.01; s.tick(); ok(s.players[6].dead == 0.0 and absf(s.players[6].pos.y - high) < 0.01, "and so for who wakes up there: %s" % s.players[6].pos)
	# nothing is kept for who is away, and who lost their name for a day has it again later
	s.leave(6); ok(n.call(7, "Asher") == "Asher" and s.has_gear(s.players[7], "shield"), "from a new machine by name, as always"); ok(n.call(8, "Asher", A) == "Asher 3", "taken: a number"); s.leave(7); s.leave(8); ok(n.call(9, "Asher", A) == "Asher", "free again"); s.leave(9)
	ok(n.call(9, "Boaz", A) == "Boaz", "who asks for another name gets it"); s.leave(9); ok(n.call(9, "Boaz", A) == "Boaz", "and keeps it"); s.leave(9)
	# the id comes from outside
	var size := s.folk.size(); for x in [null, 5, 1.5, [], {}, "", "abc", A + "0", A.left(15), "g".repeat(16), "+" + A.left(15), "a".repeat(100000), A.to_utf8_buffer(), &"00000000000000aa"]: s.join(20, "Odd", x); s.join(21, "Odd", x); ok(s.players.has(20) and s.players[20].id == "" and s.players[21].name == "Odd 2" and s.folk.size() == size, "no id: %s" % str(x).left(20)); s.leave(20); s.leave(21)
	# nobody else hears of it
	n.call(10, "Cain", A); for x in [told, s.slow_state(), s.welcome(10), s.player_snapshot(), s.me(10), s.ent_snapshot()]: ok(not [A, B, ka, kb, s.salt].any(func(k): return str(x).contains(k)), "it is not told")
	ok(s.folk.has(ka) and ka.length() == 16 and not str(s.to_save()).contains(A), "nor is it in the save, only what is made from it")
	# two saves do not show that the same person played in both, not even two worlds from one seed
	var other := sim(); other.join(1, "Abel", A); ok(other.terrain.nat != null and other.folk.size() == 1 and not other.folk.has(ka) and other.folk_key(A) != ka and s.folk_key(A) == ka, "every world calls them something else")
	var again := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(again.salt == s.salt and again.folk_key(A) == ka, "the same in its save"); for x in ["", "zz", 5, null]: var odd: Dictionary = s.to_save().duplicate(true); odd.salt = x; var o := Sim.from_save(odd); ok(Sim.hex_id(o.salt) != "" and o.salt != s.salt and o.folk == {}, "a world without its word gets one, and knows nobody: %s" % x)
	# saved, and bounded
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var u := Sim.from_save(d.duplicate(true)); ok(u.folk == s.folk and u.join(1, "Asher", B).name == "Asher 2", "saved"); d.erase("folk"); ok(Sim.sound(d) and Sim.from_save(d.duplicate(true)).folk == {}, "an older save")
	for x in [5, [1], {ka: 5, kb: ["x"], 7: ["a", "b"], "zz": ["a", "b"]}, {ka: ["a", 5], kb: [1, "b"]}]: d.folk = x; ok(Sim.sound(d) and Sim.from_save(d.duplicate(true)).folk == {}, "strange: %s" % [x])
	d.folk = {ka: ["Asher", "Asher 2"], kb: 5}; ok(Sim.from_save(d.duplicate(true)).folk == {ka: ["Asher", "Asher 2"]}, "what is right of it stays")
	s.leave(4); for i in 100: s.join(100, "P%d" % i, "%016x" % (4096 + i)); s.leave(100)
	ok(s.folk.size() == 64 and s.folk.has(ka) and not s.folk.has(kb) and s.folk.has(s.folk_key("%016x" % 4195)) and not s.folk.has(s.folk_key("%016x" % 4096)), "at most 64, the oldest who is away goes first: %d" % s.folk.size())
## Every happening is told once, with who did it.
func test_happenings() -> void:
	var s := sim(); var t := Probe_.new(); s.add_part("probe", t); s.raid_t = 1e9; s.credits = 1e9; var p := s.join(1, "A"); p.pos = s.terrain.at(Vector2(24, 24)); var told := func(what: String) -> Array: return t.told.filter(func(h): return h[0] == what).map(func(h): return h.slice(1))
	ok(told.call("joined") == [["A", []]], "joined")
	s.request(1, "build", ["room", Vector2i(16, 16), 0]); ok(s.fac.has_room() and told.call("built") == [["A", ["room"]]], "a room is one thing, not thirty: %s" % [told.call("built")])
	s.request(1, "build", ["belt1", Vector2i(12, 12), 0]); s.request(1, "build", ["belt1", Vector2i(12, 12), 1]); ok(told.call("built").size() == 2, "turning a belt builds nothing"); s.request(1, "remove", [s.fac.at(Vector2i(12, 12)).id]); ok(told.call("removed") == [["A", ["belt1"]]] and told.call("lost").is_empty(), "removed")
	s.hurt_building(s.fac.add("turret", Vector2i(8, 12), 0), 1e9); ok(told.call("lost") == [["", ["turret"]]], "lost")
	s.techs.erase("harvester"); s.fac.add("study", Vector2i(12, 8), 0); s.level = 20; s.request(1, "research", ["harvester"]); s.request(1, "research", ["harvester"]); ok(told.call("research") == [["A", ["harvester"]]], "research"); s.level = 0
	s.fac.add("mast", Vector2i(8, 8), 0); var had := s.credits; s.request(1, "sell", ["plate", 5]); s.request(1, "sell", ["plate", 0]); var sold: Array = told.call("sold"); ok(sold.size() == 1 and sold[0][0] == "A" and is_equal_approx(sold[0][1][0], s.credits - had), "sold: %s" % [sold])
	s.spice.nat.extracted = s.spice.reserve * (Data.PROPHECIES[2].pct + 0.0001); s._progress(); ok(told.call("rank") == [["", [1]], ["", [2]]], "every rank: %s" % [told.call("rank")])
	s.start_raid(2); s.start_raid(1); s._end_raid(true); s._end_raid(true); s.start_raid(0); s._end_raid(false); ok(told.call("raid") == [["", [2]], ["", [0]]] and told.call("raid_won") == [["", []]] and told.call("raid_lost") == [["", []]], "raids")
	s.take_hit(p, 10.0, Vector2.ZERO, true, "parry"); ok(told.call("parry") == [["A", []]], "parry")
	s.kill_player(p); ok(told.call("fell") == [["A", []]] and told.call("rose").is_empty(), "fell"); run(s, 9.0); ok(told.call("rose") == [["A", []]], "rose")
	var at := Data.erg_center(0); p.pos = s.terrain.at(at); var w := s.spawn("worm", at + Vector2(3, 0)); w.state = "circle"; w.maxhp = 5000.0; w.hp = 5000.0; s.request(1, "mount", []); ok(p.worm == w.id and told.call("worm_ridden") == [["A", []]], "ridden"); s.request(1, "dismount", [])
	w.state = "circle"; s.request(1, "attack", [true, 0.0]); ok(w.hp < 5000.0, "struck"); s.hurt_worm(w, 1e9); var v := s.spawn("worm", at); v.maxhp = 1.0; s.hurt_worm(v, 9.0); ok(told.call("worm_slain") == [["A", []], ["", []]], "slain, by the last who struck it or by nobody: %s" % [told.call("worm_slain")])
	var g := s.spawn("harvester", at, "leviathan"); g.maxhp = 1.0; g.hp = 0.1; var h := s.spawn("harvester", at); h.maxhp = 1.0; h.hp = 1.0; s._bite(s.spawn("worm", at, "old")); ok(not s.ents.has(h.id) and told.call("giant_lost") == [["", ["leviathan"]]], "a giant lost, a common harvester is not one")
func test_vote() -> void:
	var v := Vote.open("Q", ["A", "B", "Nobody"], [1, 2, 3], 30.0, 2); ok(v.cast(1, 0) and v.cast(2, 0), "cast"); ok(not v.cast(9, 0) and not v.cast(1, 3) and not v.cast(1, -1), "strangers and wrong options")
	ok(v.result() == 0, "two against one silent"); v.cast(2, 1); ok(v.result() == -1, "1 1 1 is a tie"); ok(not v.tick(29.0) and v.tick(1.1) and not v.tick(1.0), "closes once"); ok(not v.cast(1, 1), "closed")
	v = Vote.open("Q", ["Yes", "No"], [1, 2, 3], 60.0); ok(v.result() == -1, "silence decides nothing"); v.cast(1, 0); ok(v.result() == 0, "one yes, two silent"); v.leave(1); ok(v.result() == -1, "a leaver takes the voice along")
	v.cast(2, 0); v.cast(3, 1); ok(v.tick(0.1) and v.result() == -1, "all have spoken: closes early, a tie")
	v = Vote.open("Q", ["Yes", "No"], [1], 60.0); v.cast(1, 1); ok(v.tick(0.1) and v.result() == 1, "one alone"); v = Vote.open("Q", ["A", "B"], [1, 2], 9.0); v.cast(1, 0); v.void_option(0); ok(v.result() == -1, "a void option cannot win")
	v = Vote.open("Q", ["A", "B", "Nobody"], [3, 1, 2], 9.0, 2); v.names = {1: "Ada", 2: "Bo", 3: "Cy"}; v.cast(1, 0); v.cast(2, 0); v.cast(3, 1); v.void_option(0); ok(v.result() == 2, "voices for what is void are silent ones"); ok(v.who() == [["Cy", 1], ["Ada", 2], ["Bo", 2]], "who said what, in the order of the voters: %s" % [v.who()])
	ok(not v.tick(0.1) and not v.cast(1, 0) and v.cast(1, 1), "whoever stood for it may choose again, but not that"); v.leave(3); ok(v.who() == [["Ada", 1], ["Bo", 2]], "a leaver is not told"); v.leave(9); v.leave(1); v.leave(2); ok(v.tick(0.1) and v.result() == -1, "nobody left to ask")
## Several features ask, one after another, and every player hears only what is theirs.
func test_votes_part() -> void:
	var s := sim(); var said := []; var over := []; s.emit = func(m, d, to = 0): if m.begins_with("vote"): said.append([m, d, to])
	s.join(1, "Ada"); s.join(2, "Bo"); var t: Votes = s.parts.votes; var done := func(r: int, v: Vote) -> void: over.append([r, v.question])
	ok(t.now() == null, "nothing is asked"); ok(t.ask("a", "First?", ["X", "Y"], [1, 2], 30.0, done), "asked"); ok(not t.ask("a", "Again?", ["X", "Y"], [1, 2], 30.0, done), "not twice")
	ok(said == [["vote", ["a", "First?", ["X", "Y"], 30.0, true], 1], ["vote", ["a", "First?", ["X", "Y"], 30.0, true], 2]], "each hears it: %s" % [said]); said.clear()
	ok(t.ask("b", "Second?", ["X", "Y", "Nobody"], [1, 2], 20.0, done, 2) and not t.ask("b", "Again?", ["X", "Y"], [1, 2], 20.0, done) and said.is_empty(), "the next one waits")
	ok(not t.ask("c", "?", ["X"], [1], 9.0, done) and not t.ask("c", "?", range(10).map(str), [1], 9.0, done), "one key per option, and a choice")
	s.join(3, "Cy"); s.request(3, "vote", ["a", 0]); s.request(1, "vote", ["a", "x"]); s.request(1, "vote", []); s.request(1, "vote", ["b", 0]); s.request(1, "vote", [5, 0]); s.request(1, "vote", ["a", 7]); ok(t.now().question == "First?" and t.now().said.is_empty() and said.is_empty(), "a newcomer and nonsense change nothing")
	s.request(1, "vote", ["a", 1]); run(s, 1.0); ok(over.is_empty() and said.is_empty(), "one is missing"); s.leave(2); s.tick()
	ok(over == [[1, "First?"]], "the last one who had not spoken left: %s" % [over]); ok(said == [["vote_end", ["a", 1, [["Ada", 1]]], 0]] and t.now() == null, "everybody may read who said what: %s" % [said]); ok(not t.ask("b", "Again?", ["X", "Y"], [1], 9.0, done), "the next one waits as before"); run(s, Data.VOTE_SHOWN - 0.3); ok(said.size() == 1, "for six seconds"); run(s, 0.6); ok(said == [["vote_end", ["a", 1, [["Ada", 1]]], 0], ["vote", ["b", "Second?", ["X", "Y", "Nobody"], 20.0, true], 1], ["vote", ["b", "Second?", ["X", "Y", "Nobody"], 20.0, false], 3]], "then the next is asked, with its whole time, and the newcomer only watches: %s" % [said])
	said.clear(); over.clear(); t.ask("c", "Third?", ["X", "Y"], [1, 3], 9.0, done); t.drop("c"); t.ask("d", "Fourth?", ["X", "Y"], [1, 3], 9.0, done); ok(said.is_empty(), "dropped before anybody heard of it"); t.drop("b")
	ok(over.is_empty() and said.size() == 3 and said[0] == ["vote_end", ["b", -2, []], 0] and said[1][1][0] == "d", "dropped, and nobody is told a result: %s" % [said]); said.clear(); t.drop("z"); ok(said.is_empty() and t.now().question == "Fourth?", "no such question")
	run(s, 9.2); ok(over == [[-1, "Fourth?"]] and t.now() == null, "nobody spoke"); ok(said == [["vote_end", ["d", -1, [["Ada", -1], ["Cy", -1]]], 0]], "names, no peers: %s" % [said])
	said.clear(); ok(t.ask("g", "Seventh?", ["X", "Y"], [1], 9.0, done) and said.is_empty(), "nor does a new one wipe a result away"); t.drop("g"); run(s, Data.VOTE_SHOWN + 0.3); ok(said.is_empty() and t.now() == null, "dropped while it waited"); t.ask("h", "Eighth?", ["X", "Y"], [1], 9.0, done); ok(said.size() == 2, "after that it is asked at once"); t.drop("h")
	over.clear(); var again := func(_r: int, _v: Vote) -> void: over.append(t.ask("e", "Once more?", ["X", "Y"], [1], 9.0, done))
	t.ask("e", "Fifth?", ["X", "Y"], [1], 9.0, again); t.ask("f", "Sixth?", ["X", "Y"], [1], 9.0, done); s.request(1, "vote", ["e", 0]); run(s, Data.VOTE_SHOWN + 0.3); ok(over == [true] and t.now().question == "Sixth?", "who asks again at the end stands in line behind the others")
	ok(not s.to_save().parts.has("votes") and not s.slow_state().parts.has("votes"), "nothing of it is kept")
## Days are counted from the first, and a world from before they were gets its count from its age.
func test_days() -> void:
	var s := Sim.new(3); s.raid_t = 1e9; ok(s.days == 0 and s.day() == 1, "a new world is in its first day"); s.clock = 0.9999; run(s, 1.0); ok(s.day() == 2 and s.clock < 0.01, "midnight brings the second"); run(s, 1.0); ok(s.day() == 2, "once")
	s.days = 41; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(Sim.from_save(d).day() == 42, "kept"); d.erase("days"); d.time = 8208.0; d.clock = 0.0; var o := Sim.from_save(d); ok(o.days == 6 and o.day() == 7, "an old world: %d" % o.days)
	d.time = 0.0; d.clock = 0.9; ok(Sim.from_save(d).days == 0, "never before the first")
	s = sim(); s.raid_t = 1e9; var t := Probe_.new(); s.add_part("probe", t); s.join(1, "A"); s.join(2, "B"); var told := func(what: String) -> Array: return t.told.filter(func(h): return h[0] == what).map(func(h): return h.slice(1))
	var at := Data.erg_center(0); for by in [1, 0]: var h := s.spawn("harvester", at); h.maxhp = 1.0; h.hp = 1.0; h.driver = by; s._bite(s.spawn("worm", at)); ok(not s.ents.has(h.id), "eaten")
	ok(told.call("eaten") == [["A", [""]], ["", [""]]] and told.call("giant_lost").is_empty(), "with who drove it: %s" % [told.call("eaten")])
	var b := s.fac.add("thumper", Vector2i(12, 12), 0); s.request(2, "thump", [b.id]); s.request(2, "thump", [99999]); ok(told.call("horn") == [["B", []]], "who sounded the horn: %s" % [told.call("horn")])
func test_verses() -> void:
	ok(Verses.ordinal(1) == "first" and Verses.ordinal(9) == "ninth" and Verses.ordinal(12) == "twelfth" and Verses.ordinal(20) == "twentieth" and Verses.ordinal(21) == "twenty-first" and Verses.ordinal(40) == "fortieth" and Verses.ordinal(99) == "ninety-ninth", "ordinals"); ok([100, 101, 102, 103, 111, 112, 113, 122].map(Verses.ordinal) == ["100th", "101st", "102nd", "103rd", "111th", "112th", "113th", "122nd"], "and large ones: %s" % [[100, 101, 102, 103, 111, 112, 113, 122].map(Verses.ordinal)])
	ok(Verses.count(1) == "one" and Verses.count(12) == "twelve" and Verses.count(13) == "13", "counts"); ok(Verses.clean("") == "a certain labourer" and Verses.clean(" \n\t") == "a certain labourer" and Verses.clean("Da\nna\u0007") == "Dana" and Verses.clean("A".repeat(24)) == "A".repeat(24) and Verses.clean("A".repeat(40)) == "A".repeat(24) + "…", "names")
	ok(Verses.fill("{who} and {what}, {none}{", {who = "{what}", what = "{who}"}) == "{what} and {who}, {", "nothing in a name is filled in again"); ok(Verses.ROWS.size() >= 30, "%d rows" % Verses.ROWS.size())
	var about := {built = ["smelter"], removed = ["belt1"], lost = ["turret"], rank = [3], research = ["harvester"], raid = [2], raid_won = [2], raid_lost = [2], sold = [1234.5], giant_lost = ["leviathan"], ate = ["dominion", "dust"], plague = ["frogs"], sample = ["canned"]}
	var thing := {built = "the refiner's fire", removed = "the stream", lost = "the watching eye", rank = "Tiller", research = "Manna harvester", raid = "the men of the House of Pison", raid_won = "the men of the House of Pison", raid_lost = "the men of the House of Pison", sold = "1,235 talents", giant_lost = "the leviathan", ate = "dust", plague = "frogs", sample = "pots of manna"}
	for k in thing: ok(Verses.what(k, about[k]) == thing[k], "%s: %s" % [k, Verses.what(k, about[k])])
	for q in [["seller", "the Tower of Babel"], ["statue", "the Colossus of the Messiah"], ["repair", "the balm of Gilead"], ["garage", "the ark"], ["room", "a whole room"]]: ok(Verses.what("built", [q[0]]) == q[1], Verses.what("built", [q[0]]))
	for q in [[0.2, "not one whole talent"], [1.0, "one talent"], [1.4, "one talent"], [2.0, "2 talents"]]: ok(Verses.what("sold", [q[0]]) == q[1], Verses.what("sold", [q[0]]))
	for k in Verses.ROWS: ok(Verses.what(k, []) != "" and Verses.what(k, [77]) != "" and Verses.what(k, [{}]) != "", "%s about nonsense" % k)
	for k: String in Verses.ROWS:
		var l: Array = Verses.ROWS[k][1]; ok(l.size() >= 3, k + " has three wordings")
		for t: String in l:
			for name: String in ["", "A".repeat(40), "{who}", "[b]x{n}", "Dana"]:
				var other: bool = t.contains("{other}"); var line := Verses.fill(t, Verses.words(k, name, about.get(k, [name]), 3, 9)); var as_ := Verses.clean(name); var uses := t.count("{who}") + t.count("{other}")
				if line == "" or line[0] != line[0].to_upper() or line[0] == line[0].to_lower() or line.count("{") > as_.count("{") * uses or line.count(as_) != uses or other and k in about: ok(false, "%s with %s: %s" % [k, name, line])
			var plain := t; for q in ["who", "what", "other", "n", "day"]: plain = plain.replace("{%s}" % q, "")
			ok(not plain.contains("{") and not plain.contains("}") and not plain.contains("*"), "nothing unknown to fill in: " + t); ok(RegEx.create_from_string("(?i)\\b(spice|sand|worms?|thumper|thopter|shield|solaris|desert|dunes?)\\b").search(plain) == null, "no old word: " + t)
	var r := RandomNumberGenerator.new(); for i in 40: r.seed = i; ok(not Verses.say("built", "A", ["belt1"], 1, 1, r).contains("one works"), "one is not counted"); if fails: break
	ok(Verses.say("nothing", "", [], 0, 1, r) == "And the evening and the morning were the first day." and Verses.nothing(12) == "And the evening and the morning were the twelfth day.", "nothing"); for k in Verses.GREAT: ok(Verses.ROWS.has(k) and Verses.ROWS[k][1].all(func(t): return not t.contains("{n}")), k + " reads the same at once and at dusk")
	# letters nobody sees turn the line around for everybody
	ok(Verses.clean("\u202EDana\u2066") == "Dana" and Verses.clean("Da\u200Bna\uFEFF") == "Dana" and Verses.clean("\u202E\u200B") == "a certain labourer" and Verses.fit("ate", "\u202E\u2069", ["dominion", "dust"], 1).all(func(t): return not t.contains("{who}")), "a name without what turns the line around"); ok(Pattern.clean("\u202E[b]a\u200B") == "ba" and Verses.clean("[b]") == "[b]", "one rule for both, but a name keeps its brackets")
	var odd := sim(); odd.join(1, "\u202EDana"); ok(odd.players[1].name == "\u202EDana", "who they are is left alone")
	# whatever the rules tell is in the book, or kept out of it on purpose
	var seen := {}; var re := RegEx.create_from_string("happen\\(\"(\\w+)\"(?: if [^,)]+ else \"(\\w+)\")?"); var dirs := ["res://scripts/sim"]
	while dirs:
		var dir: String = dirs.pop_back(); for q in DirAccess.get_directories_at(dir): dirs.append(dir + "/" + q)
		for f in DirAccess.get_files_at(dir): if f.ends_with(".gd"): for m in re.search_all(FileAccess.get_file_as_string(dir + "/" + f)): for g in [1, 2]: if m.get_string(g) != "": seen[m.get_string(g)] = f
	ok(seen.size() >= 20 and seen.has("raid_lost") and seen.has("ate"), "%d happenings found" % seen.size()); for k in seen: ok(Verses.ROWS.has(k) or k in Verses.QUIET, "%s (%s) needs a row in Verses.ROWS or a place in QUIET" % [k, seen[k]])
## Evil has come over the crew, and somebody is to bear it: one question, to whoever takes part in pranks, and never two at once.
func test_disaster() -> void:
	var asked := []; var over := []; var fresh := func(names: Array) -> Sim:
		var s := sim(); s.raid_t = 1e9; asked.clear(); over.clear(); s.emit = func(m, d, to = 0): (asked if m == "vote" else over if m == "vote_end" else []).append([d, to] if m == "vote" else d)
		for i in names.size(): s.join(i + 1, names[i])
		return s
	var s: Sim = fresh.call(["A", "B"]); var g: Scapegoat = s.parts.scapegoat; s.happen("raid_lost"); ok(asked == [[["goat", Data.GOAT.ask, ["A", "B", "Nobody"], 30.0, true], 1], [["goat", Data.GOAT.ask, ["A", "B", "Nobody"], 30.0, true], 2]], "a raid lost: %s" % [asked]); ok(s.parts.votes.now().silent == 2, "silence is for nobody")
	run(s, 1.0); s.happen("giant_lost", "", ["behemoth"]); for i in 9: s.happen("lost", "", ["wall"])
	run(s, 1.0); ok(asked.size() == 2 and s.parts.votes._line.size() == 1, "one question at a time"); run(s, 29.0); ok(over.size() == 1 and over[0][1] == 2 and g.goat == "" and g.state().is_empty() and g.keep().size() == 1 and g.keep().has("rest"), "silent: nobody bears it, only the pause is kept: %s %s" % [over, g.keep()]); run(s, 7.0); ok(asked.size() == 2, "nor is it asked again for what fell meanwhile")
	s = fresh.call(["A", "B"]); for i in 7: s.happen("lost", "", ["wall"])
	run(s, 1.0); ok(asked.is_empty(), "seven are no disaster"); s.happen("lost", "", ["wall"]); ok(asked.size() == 2, "the eighth is"); s = fresh.call(["A", "B"])
	for i in 8: s.happen("lost", "", ["wall"]); s.time += 121.0 / 7.0
	ok(asked.is_empty(), "spread over two minutes and a second they are none"); s = fresh.call(["A", "B"]); for i in 8: s.happen("lost", "", ["wall"]); s.time += 119.0 / 7.0
	ok(asked.size() == 2, "a little faster they are"); s = fresh.call(["A", "B"]); s.happen("giant_lost", "", ["leviathan"]); ok(asked.size() == 2, "a giant lost is")
	s = fresh.call(["A", "B"]); for i in 20: s.happen("lost", "", ["wall"])
	s.happen("giant_lost", "", ["leviathan"]); s.happen("raid_lost"); ok(asked.size() == 2 and s.parts.votes._line.size() == 1, "all of it at once is one"); s.start_raid(0); s._end_raid(false); ok(asked.size() == 2, "and so with a real one")
	s = fresh.call(["A"]); s.happen("raid_lost"); ok(asked.is_empty(), "alone there is nobody to blame"); s = fresh.call(["A", "B"]); s.request(1, "rule", ["pranks", false]); s.happen("raid_lost"); ok(asked.is_empty(), "the host does not want it")
	s = fresh.call(["A", "B"]); s.request(2, "fair", [false]); s.happen("raid_lost"); ok(asked.is_empty(), "one alone takes part"); s.join(3, "C"); s.happen("raid_lost"); ok(asked.map(func(q): return [q[0][2], q[0][4], q[1]]) == [[["A", "C", "Nobody"], true, 1], [["A", "C", "Nobody"], false, 2], [["A", "C", "Nobody"], true, 3]], "who opted out is neither asked nor named: %s" % [asked])
	s = fresh.call(["A", "B"]); s.happen("raid_lost"); s.request(1, "rule", ["pranks", false]); run(s, 0.2); ok(over == [["goat", -2, []]] and s.parts.votes.now() == null, "forbidden meanwhile: taken back"); s.request(1, "rule", ["pranks", true]); s.happen("raid_lost"); ok(asked.size() == 4, "and asked again another time")
	s = fresh.call(["A", "B"]); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 5.0, func(_r, _v): pass); s.happen("raid_lost"); s.request(1, "rule", ["pranks", false]); run(s, 0.2); ok(s.parts.votes._line.size() == 1 and over.is_empty(), "also while it stands in line, and nobody hears of it")
	s = fresh.call(["A", "B"]); s.happen("raid_lost"); s.leave(2); run(s, 0.2); ok(over == [["goat", -2, []]], "one is left: no question"); s = fresh.call(range(9).map(str)); s.happen("raid_lost"); ok(asked.is_empty(), "more than the plate can show"); s.happen("raid_lost"); run(s, 0.2); ok(s.parts.scapegoat.goat == "", "and nothing hangs")
## No question while a raid is on, one after it at the most, and outside raids a pause between two.
func test_blame() -> void:
	var log_ := []; var fresh := func(raid: bool) -> Sim:
		var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; log_.clear(); s.emit = func(m, d, to = 0): if m == "vote" and to == 1 or m == "vote_end": log_.append([m, s.time, d])
		s.join(1, "A"); s.join(2, "B"); if raid: s.start_raid(0); s.raid.t = 1e9
		return s
	var asked := func() -> int: return log_.filter(func(q): return q[0] == "vote").size()
	var lose := func(s: Sim, n: int, every := 0.0) -> void: for i in n: s.happen("lost", "", ["wall"]); if every > 0.0: run(s, every)
	var later := func(s: Sim, voices: Array, sec: float) -> void:   # votes on whatever is asked
		var n: int = asked.call(); for i in voices.size(): s.request(i + 1, "vote", ["goat", voices[i]])
		for i in int(sec): run(s, 1.0); if asked.call() > n: n = asked.call(); for k in voices.size(): s.request(k + 1, "vote", ["goat", voices[k]])
	for q in [["a tie", [1, 0], ""], ["silence", [], ""], ["agreement", [0, 0], "A"]]:
		for won: bool in [false, true]:
			var s: Sim = fresh.call(true); lose.call(s, 40, 4.0); ok(asked.call() == 0, "nothing while they fight: %d" % asked.call()); var end := s.time; s._end_raid(won); ok(asked.call() == 1 and log_[0][1] >= end, "%s, won %s: asked when it is over" % [q[0], won])
			later.call(s, q[1], 200.0); ok(asked.call() == 1 and s.parts.scapegoat.goat == q[2], "and once: %d, %s" % [asked.call(), s.parts.scapegoat.goat])
	for n in [7, 8]: var s: Sim = fresh.call(true); lose.call(s, n, 1.0); s._end_raid(true); run(s, 1.0); ok(asked.call() == int(n == 8), "won, %d lost: %d" % [n, asked.call()])
	var s: Sim = fresh.call(true); lose.call(s, 8, 18.0); s._end_raid(true); run(s, 1.0); ok(asked.call() == 0, "won, eight lost one by one"); s = fresh.call(false); lose.call(s, 5); s.start_raid(0); lose.call(s, 5); s._end_raid(true); lose.call(s, 5); run(s, 1.0); ok(asked.call() == 0, "what fell before and after is not the raid's")
	s = fresh.call(true); s.happen("giant_lost", "", ["leviathan"]); run(s, 1.0); ok(asked.call() == 0, "a giant lost in it waits, too"); s._end_raid(true); ok(asked.call() == 1, "and is asked about")
	s = fresh.call(true); s._end_raid(false); ok(asked.call() == 1, "lost without a wall broken"); s = fresh.call(false); s.happen("giant_lost", "", ["leviathan"]); later.call(s, [0, 0], 5.0); s.start_raid(0); s.raid.t = 1e9; lose.call(s, 20); s._end_raid(false); run(s, 320.0); ok(asked.call() == 1 and s.parts.scapegoat.goat == "", "a goat bore it: nobody is asked")
	# one that is open when the raid begins
	s = fresh.call(false); lose.call(s, 8); s.start_raid(0); s.raid.t = 1e9; run(s, 10.0); ok(asked.call() == 1 and s.parts.votes.now() != null, "goes on"); lose.call(s, 9); s._end_raid(false); run(s, 60.0); ok(asked.call() == 1, "and stands for that raid")
	s = fresh.call(false); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 5.0, func(_r, _v): pass); lose.call(s, 8); log_.clear(); s.start_raid(0); s.raid.t = 1e9; run(s, 30.0); ok(asked.call() == 0, "one that stands in line when a raid begins waits for its end"); run(s, 300.0); s._end_raid(true); ok(asked.call() == 1, "and is asked then")
	# outside raids
	for voices in [[], [1, 0], [2, 2]]:
		s = fresh.call(false); lose.call(s, 8); later.call(s, voices, 35.0); var closed: float = log_[-1][1]; ok(log_[-1][0] == "vote_end" and asked.call() == 1, "asked and answered"); lose.call(s, 60, 4.0); ok(asked.call() == 1, "peace for a while: %d" % asked.call()); s.happen("giant_lost", "", ["behemoth"]); ok(asked.call() == 1, "from everything")
		run(s, closed + Data.GOAT.rest + 125.0 - s.time); lose.call(s, 7); ok(asked.call() == 1, "what fell long ago does not count"); lose.call(s, 1); ok(asked.call() == 2, "then again: %d" % asked.call())
	s = fresh.call(false); lose.call(s, 8); run(s, 40.0); s.start_raid(0); s._end_raid(false); ok(asked.call() == 2, "a raid lost is asked about whatever was before")
	s = fresh.call(false); lose.call(s, 8); run(s, 40.0); s.start_raid(0); lose.call(s, 9); s._end_raid(true); ok(asked.call() == 2, "and so is a grave one that was won"); run(s, 40.0); lose.call(s, 9); ok(asked.call() == 2, "but the pause goes on outside")
	s = fresh.call(false); for i in 2: s.start_raid(0); s.raid.t = 1e9; lose.call(s, 9, 2.0); s._end_raid(true); run(s, 60.0); ok(asked.call() == i + 1, "each of two grave raids brings one: %d" % asked.call())
	for sec in [20.0, 60.0, 200.0]: s = fresh.call(false); s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 5.0, func(_r, _v): pass); lose.call(s, 8); log_.clear(); s.start_raid(0); s.raid.t = 1e9; run(s, sec); ok(asked.call() == 0, "in line, and then a raid"); s._end_raid(true); run(s, 60.0); ok(asked.call() == 1, "won after %d s: asked once: %d" % [sec, asked.call()])
	# saved in the middle
	var again := func(from: Sim) -> Sim:
		var o := Sim.from_save(bytes_to_var(var_to_bytes(from.to_save()))); o.raid_t = 1e9; log_.clear(); o.emit = func(m, d, to = 0): if m == "vote" and to == 1 or m == "vote_end": log_.append([m, o.time, d])
		run(o, 60.0); ok(asked.call() == 0, "nobody is there yet"); o.join(1, "A"); run(o, 60.0); ok(asked.call() == 0, "one alone"); o.join(2, "B"); o.join(3, "C"); return o
	s = fresh.call(true); lose.call(s, 9); s = again.call(s); run(s, Data.GOAT.gather + 1.0); ok(asked.call() == 1 and log_[-1][2][2] == ["A", "B", "C", "Nobody"], "a base burnt before the save is asked about after it"); run(s, 400.0); ok(asked.call() == 1, "once")
	s = fresh.call(true); lose.call(s, 7); s = again.call(s); run(s, 60.0); ok(asked.call() == 0, "seven are none after it either"); s = fresh.call(false); lose.call(s, 8); run(s, 5.0); s = again.call(s); run(s, 60.0); ok(asked.call() == 1, "an open question is put again")
	s = fresh.call(false); lose.call(s, 8); run(s, 5.0); s = again.call(s); run(s, 5.0); s.start_raid(0); s.raid.t = 1e9; run(s, 60.0); ok(asked.call() == 0, "owed from the save, and a raid comes first"); s._end_raid(true); run(s, 60.0); ok(asked.call() == 1, "asked after it: %d" % asked.call())
	s = fresh.call(false); lose.call(s, 8); run(s, 40.0); s = again.call(s); lose.call(s, 9); run(s, 60.0); ok(asked.call() == 0, "an answered one is not, and the pause goes on"); run(s, 300.0); lose.call(s, 8); ok(asked.call() == 1, "until it is over")
	for d: Dictionary in [{rest = "x"}, {rest = NAN}, {rest = 1e9}, {rest = -5.0}, {due = 7}, {due = "yes", rest = {}}]: s = fresh.call(false); s.parts.scapegoat.take(d); run(s, 60.0); ok(asked.call() == 0, "bears %s" % d); run(s, 300.0); lose.call(s, 8); ok(asked.call() == 1, "and asks as ever")
	s = fresh.call(true); s.request(1, "rule", ["pranks", false]); lose.call(s, 9); s._end_raid(false); ok(asked.call() == 0, "forbidden")
	# a player with the name of the last answer
	s = sim(); s.raid_t = 1e9; log_.clear(); s.emit = func(m, d, to = 0): if m == "vote" and to == 1: log_.append([m, 0.0, d])
	s.join(1, "nobody"); s.join(2, "B"); s.happen("raid_lost"); var o: Array = log_[0][2][2]; ok(o.size() == 3 and o[0] == "nobody" and o[2].to_lower() != "nobody" and o[2].length() > 20, "told apart, by what no name can be: %s" % [o]); s.request(1, "vote", ["goat", 0]); s.request(2, "vote", ["goat", 0]); run(s, 0.3); ok(s.parts.scapegoat.goat == "nobody", "and Nobody bears it")
## Who left or stays out of it is not offered when a question's turn comes, and whoever sees it hears what changes.
func test_votes_void() -> void:
	var s := sim(); var said := []; s.raid_t = 1e9; for i in 4: s.join(i + 1, "ABCD"[i])
	s.emit = func(m, d, to = 0): if m.begins_with("vote"): said.append([m, d, to])
	s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2, 3, 4], 5.0, func(_r, _v): pass); s.happen("raid_lost"); s.leave(1); s.request(3, "fair", [false]); run(s, 5.2); said.clear(); run(s, Data.VOTE_SHOWN + 0.3)
	ok(said.filter(func(q): return q[0] == "vote").map(func(q): return [q[1][2], q[1][4], q[2]]) == [[["B", "D", "Nobody"], true, 2], [["B", "D", "Nobody"], false, 3], [["B", "D", "Nobody"], true, 4]], "only who is there: %s" % [said])
	said.clear(); s.request(2, "vote", ["goat", 1]); s.request(4, "vote", ["goat", 1]); run(s, 0.2); ok(s.parts.scapegoat.goat == "D", "the second of them is D: %s" % s.parts.scapegoat.goat); ok(said == [["vote_end", ["goat", 1, [["B", 1], ["D", 1]]], 0]], "told by what was shown: %s" % [said])
	s = sim(); s.raid_t = 1e9; for i in 4: s.join(i + 1, "ABCD"[i])
	s.emit = func(m, d, to = 0): if m.begins_with("vote"): said.append([m, d, to])
	s.happen("raid_lost"); run(s, 0.3); said.clear(); run(s, 1.0); ok(said.is_empty(), "nothing new, nothing told"); s.request(1, "vote", ["goat", 2]); s.request(3, "fair", [false]); run(s, 0.3)
	ok(said == [["vote_left", ["goat", [2], true], 1], ["vote_left", ["goat", [2], true], 2], ["vote_left", ["goat", [2], false], 3], ["vote_left", ["goat", [2], true], 4]], "opted out: neither offered nor asked: %s" % [said]); said.clear(); s.leave(4); run(s, 0.3); ok(said.map(func(q): return [q[1][1], q[2]]) == [[[2, 3], 1], [[2, 3], 2], [[2, 3], 3]], "gone: %s" % [said])
## Whoever is chosen wears horns: raiders want them most, they are harder to hurt and hit harder, until the next raid is over.
func test_goat() -> void:
	var said := []; var fresh := func(n: int) -> Sim:
		var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; said.clear(); s.emit = func(m, d, _to = 0): if m == "chronicle": said.append_array(d[1].slice(d[2]))
		for i in n: var p := s.join(i + 1, "ABCD"[i]); p.pos = s.terrain.at(Vector2(200, 200 + i * 3))
		return s
	var pick := func(s: Sim, voices: Array) -> void: s.happen("raid_lost"); run(s, 0.1); for i in voices.size(): if voices[i] >= 0: s.request(i + 1, "vote", ["goat", voices[i]])
	var crown := func(n: int) -> Sim: var s: Sim = fresh.call(n); pick.call(s, range(n).map(func(_i): return 0)); run(s, 0.3); said.clear(); return s
	var s: Sim = fresh.call(3); var g: Scapegoat = s.parts.scapegoat; pick.call(s, [1, 0, 0]); run(s, 0.3); ok(g.goat == "A" and is_equal_approx(g.time_left, 3600.0) == false and g.time_left > 3599.0, "two of three: %s" % g.goat); ok(said.size() == 1 and said[0] in Verses.fit("goat", "A", [], 1).map(func(t): return Verses.fill(t, Verses.words("goat", "A", [], 1, s.day()))), "the chronicle says so: %s" % [said]); ok(s.slow_state().parts.scapegoat == {goat = "A", left = g.time_left}, "all see it")
	s.happen("giant_lost", "", ["behemoth"]); for i in 15: s.happen("lost", "", ["wall"])
	run(s, 7.0); ok(s.parts.votes.now() == null and g.goat == "A", "no second question while somebody bears it"); s.happen("raid_lost"); s.happen("lost", "", ["wall"]); run(s, 7.0); ok(s.parts.votes.now() == null and g.goat == "", "a raid that ends takes the horns, and brings no new question")
	s = fresh.call(2); pick.call(s, [0, 1]); run(s, 0.3); ok(s.parts.scapegoat.goat == "", "a tie is nobody"); s = fresh.call(3); pick.call(s, [2, 3, 3]); run(s, 0.3); ok(s.parts.scapegoat.goat == "" and said.is_empty(), "nobody is nobody")
	s = fresh.call(3); pick.call(s, [2, 2, -1]); s.leave(3); run(s, 0.2); ok(s.parts.votes.now() != null, "who voted for a leaver may choose again"); run(s, 31.0); ok(s.parts.scapegoat.goat == "", "and a leaver is not chosen")
	s = fresh.call(3); pick.call(s, [2, 2, -1]); s.request(3, "fair", [false]); run(s, 31.0); ok(s.parts.scapegoat.goat == "", "nor who opts out"); s = fresh.call(3); pick.call(s, [2, 2, -1]); s.request(3, "fair", [false]); s.request(3, "fair", [true]); run(s, 31.0); ok(s.parts.scapegoat.goat in ["", "C"], "nothing odd when they change their mind")
	s = fresh.call(3); pick.call(s, [-1, 0, 0]); run(s, 0.2); s.request(1, "vote", ["goat", 1]); s.request(1, "fair", [false]); s.tick(); ok(s.parts.scapegoat.goat == "", "nor in the very tick it closes")
	# what it does
	s = crown.call(2); g = s.parts.scapegoat; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; ok(g.goat == "A", "A it is"); var o := Vector2(300, 300); var e := s.spawn("enemy", o, "raider"); e.hp = 1e6; e.maxhp = 1e6; e.house = 0; a.pos = s.terrain.at(o + Vector2(40, 0)); b.pos = s.terrain.at(o + Vector2(0, 5))
	var goes := func() -> String: e.pos = o; e.state = "walk"; e.cd = 9.0; s._foes(0.1); var d := e.pos - o; return "" if d.length() < 0.01 else ("A" if d.normalized().dot((a.p2() - o).normalized()) > 0.9 else ("B" if d.normalized().dot((b.p2() - o).normalized()) > 0.9 else "?"))
	ok(goes.call() == "A", "they go for the goat: %s" % goes.call()); a.pos = s.terrain.at(o + Vector2(46, 0)); ok(goes.call() == "B", "not from too far"); a.pos = s.terrain.at(o + Vector2(40, 0)); a.vehicle = 7; ok(goes.call() == "B", "nor in a vehicle"); a.vehicle = 0; a.dead = 3.0; ok(goes.call() == "B", "nor fallen"); a.dead = 0.0; ok(goes.call() == "A", "up again")
	var br := s.spawn("guard", o + Vector2(0, 5)); ok(goes.call() == "A", "past a watchman"); e.sub = "saboteur"; ok(goes.call() == "A", "also who burns houses"); a.pos = s.terrain.at(o + Vector2(1, 0)); e.pos = o; e.state = "walk"; e.cd = 0.0; s._foes(0.1); ok(e.state == "wind" and e.dist == 1.0 and e.target.distance_to(a.p2()) < 0.01, "and lifts the hand against them"); s.ents.erase(br.id); s.ents.erase(e.id)
	for p: Sim.P in [a, b]: p.shield = false; p.block = false; p.dodge = 0.0; p.hp = 100.0; s.hurt_player(p, 40.0, o, false)
	ok(is_equal_approx(a.hp, 70.0) and is_equal_approx(b.hp, 60.0), "a quarter less: %.1f and %.1f" % [a.hp, b.hp]); s.trust = true; var struck := []; s.emit = func(m, d, _to = 0): if m == "strike": struck.append(d[0])
	s.hurt_player(a, 40.0, o, false); s.hurt_player(b, 40.0, o, false); ok(struck == [30.0, 40.0], "their own machine hears the same: %s" % [struck]); s.trust = false; s.emit = func(_m, _d, _to = 0): pass
	var dealt := func(p: Sim.P) -> float: var x := s.spawn("enemy", p.p2() + Vector2(0, -1.5), "raider"); x.hp = 1e6; p.cd = 0.0; s._player_attack(p, false, 0.0, []); s.ents.erase(x.id); return 1e6 - x.hp
	a.pos = s.terrain.at(Vector2(100, 300)); b.pos = s.terrain.at(Vector2(300, 100)); ok(dealt.call(b) > 0.0 and is_equal_approx(dealt.call(a), dealt.call(b) * 1.25), "a quarter harder: %.2f and %.2f" % [dealt.call(a), dealt.call(b)])
	# how it ends
	for won: bool in [true, false]:
		s = crown.call(2); s.start_raid(0); s._end_raid(won); ok(s.parts.scapegoat.goat == "" and s.slow_state().parts.get("scapegoat", {}).is_empty() and said.size() == 1 and said[0] in Verses.fit("vindicated", "A", [], 1).map(func(t): return Verses.fill(t, Verses.words("vindicated", "A", [], 1, s.day()))), "standing at the end: %s" % [said]); run(s, 7.0); ok(s.parts.votes.now() == null, "and no new blame for this raid")
		s = crown.call(2); s.start_raid(0); s.kill_player(s.players[1]); s._end_raid(won); ok(s.parts.scapegoat.goat == "" and said.is_empty(), "fallen: nothing is told"); s = crown.call(2); s.start_raid(0); s.leave(1); s._end_raid(won); ok(s.parts.scapegoat.goat == "" and said.is_empty(), "away: nothing is told")
	s = crown.call(2); s.parts.scapegoat.time_left = 1.0; run(s, 0.8); ok(s.parts.scapegoat.goat == "A", "nearly an hour"); run(s, 0.4); ok(s.parts.scapegoat.goat == "" and said.is_empty(), "an hour"); s = crown.call(2); s.request(1, "fair", [false]); run(s, 0.1); ok(s.parts.scapegoat.goat == "", "whoever opts out is free at once"); s = crown.call(2); s.request(2, "rule", ["pranks", false]); s.request(1, "rule", ["pranks", false]); run(s, 0.1); ok(s.parts.scapegoat.goat == "", "so is everybody when the host forbids it")
	# by name, and by nobody else's
	s = crown.call(2); g = s.parts.scapegoat; var q := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var h: Scapegoat = q.parts.scapegoat; ok(h.goat == "A" and h.time_left == g.time_left, "saved"); ok(h.state().is_empty() and h.bait().z < 0.0, "but nobody is there to wear them"); q.join(7, "A"); ok(h.state() == {goat = "A", left = g.time_left} and h.ward(q.players[7]) == Data.GOAT.ward, "back under another number, still A"); q.join(8, "B"); ok(h.ward(q.players[8]) == 1.0 and h.might(q.players[8]) == 1.0, "nobody else")
	s.leave(1); run(s, 1.0); ok(g.goat == "A" and g.state().is_empty(), "gone for a while"); s.join(5, "Zed"); ok(g.ward(s.players[5]) == 1.0, "another name bears nothing"); s.join(6, "A"); ok(g.might(s.players[6]) == 1.25, "back")
	# whoever comes back takes no part until their own word is in, see Net._welcome. That is not opting out
	s = crown.call(3); g = s.parts.scapegoat; s.leave(1); var back := s.join(1, "A"); back.fair = false; run(s, 5.0); ok(g.goat == "A" and g.state().goat == "A" and g.might(back) == 1.25, "the horns outlive the loading"); ok(g.bait().z < 0.0, "but nobody goes for them there"); s.request(1, "fair", [true]); run(s, 0.3); ok(g.goat == "A" and g.bait() == Vector3(back.pos.x, back.pos.z, Data.GOAT.near), "and they are back"); s.request(1, "fair", [false]); run(s, 0.1); ok(g.goat == "", "opted out: gone")
	s = crown.call(3); g = s.parts.scapegoat; s.leave(1); s.join(1, "A").fair = false; run(s, 0.3); s.request(1, "fair", ["x"]); run(s, 0.3); ok(g.goat == "A", "nonsense is no word"); s.request(1, "fair", [false]); run(s, 0.1); ok(g.goat == "", "opted out while away: gone with their first word"); s.request(1, "fair", [true]); run(s, 0.3); ok(g.goat == "", "and stay gone")
	s = fresh.call(0); var one := "00000000000000aa"; s.join(1, "A", one); s.join(2, "B"); pick.call(s, [0, 0]); run(s, 0.3); g = s.parts.scapegoat; ok(g.goat == "A", "with an id"); s.leave(1); s.join(3, "A", "00000000000000bb"); ok(g.state().is_empty() and g.ward(s.players[3]) == 1.0 and g.bait().z < 0.0, "a stranger of the same name does not inherit them"); s.leave(3); q = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); q.join(4, "A", "00000000000000bb"); ok(q.parts.scapegoat.state().is_empty(), "nor after loading"); q.leave(4); q.join(1, "A", one); ok(q.parts.scapegoat.ward(q.players[1]) == 0.75, "the one who had them does")
	for d: Dictionary in [{}, {goat = 5}, {goat = "A"}, {goat = "A", left = "x"}, {goat = "A", left = NAN}, {goat = "A", left = -3.0}, {goat = "A", left = INF}, {goat = "A", left = 1e9, id = 7}, {left = 9.0}]: s = fresh.call(1); g = s.parts.scapegoat; g.take(d); run(s, 0.3); ok(g.time_left >= 0.0 and g.time_left <= 3600.0 and (g.goat == "") == (g.time_left == 0.0), "bears %s: %s %s" % [d, g.goat, g.time_left])
## Every wording with everything it can be filled with. Whatever a rule can find wrong, it finds here. The rest wants reading aloud.
## What sits on a head sits on the one that is drawn, not on the bare joint.
func test_crowns() -> void:
	var f := NativeFigures.new(); f.setup(2); var top := func(tall: float, broad: float, eyes: bool) -> Transform3D:
		var id := f.spawn(0, 1.0); f.dress(id, [0, 0, 0, 0, 0, 0], 0, tall, broad); f.eyes(id, eyes, 0.0, 0.0); for i in 30: f.put(id, Vector3(4, 2, 4), 0.0, 0.0, 0, 0.0, 0.0, 0, 0.0, 0.0); f.update(1.0 / 60, Vector3.ZERO, 100.0, [], 2)
		var x: Transform3D = f.shown(id, 2); f.release(id); return x
	var a: Transform3D = top.call(1.0, 1.0, false); var b: Transform3D = top.call(1.1, 1.0, false); var c: Transform3D = top.call(1.0, 1.1, false); var d: Transform3D = top.call(1.1, 1.0, true)
	ok(a.origin.y > 3.5 and a.origin.y < 3.75, "the base of the skull is at %.2f" % (a.origin.y - 2.0)); var near := func(x: float, y: float) -> bool: return absf(x - y) < 0.01   # they breathe
	ok(near.call(b.origin.y - 2.0, (a.origin.y - 2.0) * 1.1), "taller, and it is higher: %.3f to %.3f" % [a.origin.y, b.origin.y])
	ok(near.call(c.basis.x.length(), a.basis.x.length() * 1.1) and near.call(c.origin.y, a.origin.y), "broader, and it is wider: %.3f to %.3f" % [a.basis.x.length(), c.basis.x.length()]); ok(near.call(d.origin.y, a.origin.y), "through their own eyes everybody is the same"); ok(f.shown(99, 2) == Transform3D(), "nobody has no head")
	var plain := Look.plain(); plain[Look.HAIR] = 10; var full := Look.plain(); full[Look.HAIR] = 8; ok(Look.bulk(full) > Look.bulk(plain) + 0.01, "curls lift a crown: %.3f, %.3f" % [Look.bulk(plain), Look.bulk(full)])

## Through your own eyes the sword stays in the picture from the first moment of a blow until it is held still again.
func test_blade_in_view() -> void:
	var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var eye := [Vector3.UP * 1.55]; var dt := 1.0 / 60.0
	var step := func(act: int, pitch: float) -> int:   # -> how many of ten places on the blade are seen, with the eye where Player puts it and the usual lens
		f.draw(dt, 12.0); f.eyes(id, true, 0.0, pitch); f.put(id, Vector3.ZERO, 0.0, 0.0, act, 0.0, pitch, 1, 0.0, 0.0); f.update(dt, Vector3.ZERO, 100.0, [], 2); eye[0] = NativeFigures.head(eye[0], f.neck(id), dt)
		var c := Transform3D(Basis.from_euler(Vector3(pitch, 0, 0)), eye[0] + Vector3(0, 0.125, -0.13 - 0.15 * smoothstep(0.35, 1.2, -pitch))).affine_inverse(); var up := tan(deg_to_rad(35.0)); var n := 0
		for i in 10: var q: Vector3 = c * (f.hand(id) * Vector3(0, 0, lerpf(-0.12, -0.66, i / 9.0))); n += int(-q.z > 0.035 and absf(q.x) < -q.z * up * 16.0 / 9.0 and absf(q.y) < -q.z * up)
		return n
	for pitch: float in [-0.8, -0.05]: for q: Array in [["up", 4, 0.27], ["down", 4, 0.27], ["heavy", 5, 0.62]]:   # as in Figures
		for i in 60: step.call(0, pitch)
		var least := 10; for i in int((q[2] + 0.5) * 60.0): least = mini(least, step.call(q[1] if i < q[2] * 60.0 else 0, pitch))
		ok(least >= 3, "%s, looking %.2f: at least %d of 10 are seen" % [q[0], pitch, least])

## Through your own eyes a start, a stop and a turn on the spot do not throw the view about: the head goes where the feet go. Others still see a body lean into it.
func test_steady_eyes() -> void:
	var went := func(own: bool) -> Array:   # -> how far the eye leaves its place over the feet: aside and ahead, and up and down, from the run until long after the stop
		var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var eye := Vector3.UP * 1.58; var at := Vector3.ZERO; var v := Vector3.ZERO; var dt := 1.0 / 60.0; var box := AABB()
		for i in 420:
			var to := Vector3.ZERO; if i > 60 and i < 200: to = Vector3(0, 0, -6.6)
			elif i > 260 and i < 330: to = Vector3(5.0 * (1.0 if i < 295 else -1.0), 0, 0)
			v = v.lerp(to, 1.0 - exp(-dt * 14.0)); at += v * dt
			f.draw(dt, 12.0); f.eyes(id, own, 0.0, 0.0); f.put(id, at, 0.0, 0.0, 0, v.length(), 0.0, 1, 0.0, 0.0); f.update(dt, at, 100.0, [], 2); eye = NativeFigures.head(eye, f.neck(id), dt)
			if i == 58: box = AABB(eye, Vector3.ZERO)
			elif i > 58: box = box.expand(eye)
		return [maxf(box.size.x, box.size.z), box.size.y]
	var mine: Array = went.call(true); var theirs: Array = went.call(false)
	ok(mine[0] < 0.04 and mine[1] < 0.055, "your own eyes: %.3f m over the ground, %.3f m up and down" % mine); ok(theirs[0] > 0.15, "others see you lean: %.3f m, %.3f m" % theirs)

func test_wordings() -> void:
	var about := {rank = range(Data.PROPHECIES.size()).map(func(i): return [i]), research = Data.TECHS.keys().map(func(k): return [k]), sold = [[0.2], [1.0], [1.4], [2.0], [999.6], [1234567.0]], giant_lost = Data.GIANTS.keys().map(func(k): return [k]), ate = Data.FRUIT.curses.keys().map(func(k): return ["dominion", k]), plague = [["frogs"], ["locusts"], ["thick darkness"], ["darkness"], ["blood"]], sample = Data.ITEMS.keys().map(func(k): return [k])}
	for k in ["built", "removed", "lost"]: about[k] = Data.BUILDINGS.keys().map(func(b): return [b])
	for k in ["raid", "raid_won", "raid_lost", "party", "party_won", "robbed"]: about[k] = range(Data.HOUSES.size()).map(func(i): return [i]) + [[]]
	var bad := RegEx.create_from_string("[{}]|  | [,.;:!?]|\\b(\\w+) \\1\\b|\\b(the|a|an) (the|a|an)\\b|\\b(1|one) (talents|times|works)\\b|certain labourer|\\b(babel|gilead|messiah|eden|pison|gihon|hiddekel|euphrates|colossus|tower of)\\b"); var end := RegEx.create_from_string("^[A-Z].*[.!?]$"); var all := 0
	for k: String in Verses.ROWS:
		for who: String in ["Dana", "", " \n"]: for n: int in [1, 2, 20]: for data: Array in about.get(k, [["Old Tom"], [""], []]):
			var l := Verses.fit(k, who, data, n); if l.is_empty(): ok(false, "%s has no wording for %s" % [k, [who, n, data]]); continue
			for t: String in l:
				all += 1; var line := Verses.fill(t, Verses.words(k, who, data, n, 21)); var m := bad.search(line); if m or not end.search(line): ok(false, "%s: \"%s\" in: %s" % [k, m.get_string() if m else "", line])
		# a thing may be one or many, with an article or without: nothing beside it may ask which
		if not k.begins_with("raid") and k != "giant_lost": for t: String in Verses.ROWS[k][1]: ok(RegEx.create_from_string("\\{what\\}[^.]*\\b(was|were|is|are|it|thereof)\\b|\\b(was|were|is|are|there was|a|the) \\{what\\}").search(t) == null, "one or many: " + t)
	ok(all > 5000, "%d lines" % all)
	for c in Data.FRUIT.curses: var name: String = Data.FRUIT.curses[c].name; ok(not Verses.what("ate", ["", c]).contains(name.left(1) + name.substr(1)), "small letters: " + name)
	var book := "\n".join(Verses.ROWS.values().map(func(q): return "\n".join(q[1])))
	for q in ["And they said unto {who}, What is this that thou hast done unto us?", "And the rain was upon the earth forty days and forty nights.", "How are the mighty fallen in the midst of the battle!", "Pride goeth before destruction, and an haughty spirit before a fall.", "that the race is not to the swift, nor the battle to the strong,", "To every thing there is a season, and a time to every purpose under the heaven:", "For a just man falleth seven times, and riseth up again:", "For in much wisdom is much grief: and he that increaseth knowledge increaseth sorrow.", "With the jawbone of an ass, heaps upon heaps,", "the driving is like the driving of Jehu the son of Nimshi; for he driveth furiously.", "behold, there appeared a chariot of fire, and horses of fire, and parted them both asunder;", "behold, the mountain was full of horses and chariots of fire", "As an eagle stirreth up her nest, fluttereth over her young, spreadeth abroad her wings, taketh them, beareth them on her wings:", "A golden bell and a pomegranate, a golden bell and a pomegranate, upon the hem of the robe round about", "lo, the smoke of the country went up as the smoke of a furnace.", "Remove not the ancient landmark, which thy fathers have set.", "It is naught, it is naught, saith the buyer: but when he is gone his way, then he boasteth.", "Go to, let us build us a city and a tower, whose top may reach unto heaven;", "As cold waters to a thirsty soul, so is good news from a far country.", "behold, a company of Ishmeelites came from Gilead with their camels bearing spicery and balm and myrrh"]: ok(book.contains(q), "as it is written: " + q)
## The row a line was made from.
func kind_of(line: String) -> String:
	for k in Verses.ROWS: for t: String in Verses.ROWS[k][1]:
		var at := 0; for bit in t.split("{"): at = line.find(bit.get_slice("}", 1) if bit.contains("}") else bit, at) if at >= 0 else -1
		if at >= 0: return k
	return ""
## Until just after the next dusk.
func dusk(s: Sim) -> void:
	if s.clock >= 0.75: s.days += 1
	s.clock = 0.7499; run(s, 0.4)
## Bone and bells in the book and before the crew: each blow by name, whoever hung the bells not before they are off, and nobody blamed for either.
func test_pranks_told() -> void:
	var s := smiters([]); s.parts.chronicles._log.clear(); s.players[1].fair = true; s.players[2].fair = true; var read := []; s.emit = func(m, d, _to = 0): if m in ["chronicle", "vote", "page"]: read.append([m, d])
	for i in 12: s.players[1].pos = s.terrain.at(Vector2(60, 60)); s.players[2].pos = s.terrain.at(Vector2(60, 58)); s.request(1, "smite", [0.0, [], []]); run(s, 13.0)
	var log: Dictionary = s.parts.chronicles._log; ok(log.has(["smote", "Ada"]) and log[["smote", "Ada"]].n >= 10 and log[["smote", "Ada"]].data == ["Bo"] and not log.has(["swung", "Ada"]), "blows are noted, swings are not: %s" % [log.keys()])
	ok(s.parts.scapegoat._lost.is_empty() and s.parts.scapegoat.goat == "" and not s.parts.scapegoat._grave and s.parts.votes.now() == null and read.is_empty(), "and nobody is asked who bears the blame for it: %s" % [read])
	dusk(s); ok(read.size() == 1 and read[0][1][1].map(kind_of).has("smote"), "read at dusk: %s" % [read])
	var b := ringers([]); b.players[1].fair = true; b.players[2].fair = true; b.players[2].pos = b.terrain.at(Vector2(60, 60)); b.players[1].pos = b.terrain.at(Vector2(60, 61.2)); b.players[2].yaw = 0.0; b.players[2].fair = true; b.parts.chronicles._log.clear(); read.clear(); b.emit = func(m, d, _to = 0): if m in ["chronicle", "page"]: read.append([m, d])
	b.request(1, "pin_bells", [2]); ok(b.parts.bells.worn.has(2), "pinned"); b.clock = 0.7499; b.tick(); b.tick(); run(b, 0.4)
	ok(b.parts.bells.worn.has(2) and read.size() == 1 and read[0][1][1].map(kind_of) == [""] and not str(read).contains("bell") and b.parts.chronicles._log.is_empty() and not str(b.slow_state().parts).contains("Ada"), "the evening they hang there nothing is read of it, nor noted: %s" % [read]); read.clear()
	run(b, Data.BELLS.time); ok(not b.parts.bells.worn.has(2) and b.parts.chronicles._log.has(["belled", "Ada"]) and read.is_empty(), "off they are noted"); dusk(b); ok(read.size() == 1 and read[0][1][1].map(kind_of).has("belled"), "and read the next evening: %s" % [read])
func test_chronicle() -> void:
	var make := func() -> Sim: var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.join(1, "Dana"); s.join(2, "Bo"); return s
	var busy := func(s: Sim) -> void:
		for i in 40: s.happen("built", "Bo", ["belt1"])
		for i in 3: s.happen("parry", "Dana")
		s.happen("rose", "Dana"); s.happen("who_knows", "Dana"); s.happen("fell", "Bo"); s.time += 1.0; s.happen("rank", "", [3]); s.happen("raid", "", [2]); s.happen("raid_won"); s.happen("worm_slain", "Dana")
	var kinds := func(l: Array) -> Array: return l.map(kind_of)
	var a: Sim = make.call(); var b: Sim = make.call(); var said := []; a.emit = func(m, d, to = 0): if m in ["chronicle", "page"]: said.append([m, d, to])
	var die := a.rng.state; busy.call(a); busy.call(b); ok(a.rng.state == die, "it never touches the dice of the world"); var pages: Array = said.map(func(q): return q[1]); ok(said.all(func(q): return q[0] == "page" and q[2] == 0) and pages.map(func(q): return q[0]) == ["rank", "raid_won", "worm_slain"] and pages.all(func(q): return q[2] == 1), "a page for every great moment: %s" % [pages]); said.clear()
	dusk(a); dusk(b); var c: Chronicles = a.parts.chronicles; ok(c.days == b.parts.chronicles.days and c.days.size() == 1 and c.days[0][0] == 1, "the same world tells the same"); var l: Array = c.days[0][1]
	ok(kinds.call(l) == ["fell", "rank", "raid_won", "worm_slain"], "the four that weigh most, in order: %s" % [l]); ok(said == [["chronicle", [1, l, 0], 0]], "read to everybody"); ok(pages.all(func(q): return q[1] in l), "what a page says is what is read")
	for day in [2, 3]: busy.call(a); dusk(a); ok(c.days[-1][0] == day and kinds.call(c.days[-1][1]).all(func(k): return k in ["built", "parry", "joined", "raid", ""]), "day %d repeats none of it: %s" % [day, c.days[-1][1]])
	ok(kinds.call(c.days[1][1]).has("built") and c.days[2][1] == [Verses.nothing(3)], "nor what the second day told"); busy.call(a); dusk(a); ok(kinds.call(c.days[3][1]).has("worm_slain"), "on the third day after, it may"); said.clear()
	dusk(a); ok(c.days[-1] == [5, [Verses.nothing(5)]], "a day in which nothing happened"); run(a, 5.0); ok(said.size() == 1, "dusk comes once a day")
	# by day, by night, and what is said at once
	said.clear(); c.tell("goat", "Bo", []); ok(c.days[-1][0] == 6 and said.size() == 1 and said[0][1][2] == 0 and said[0][1][1].size() == 1, "told at once, after dusk already for the next day: %s" % [said]); a.happen("smote", "Bo", ["Dana"]); dusk(a); ok(c.days[-1][0] == 6 and c.days[-1][1].size() == 2 and said[-1][1][2] == 1, "dusk adds to it, and only that is new: %s" % [said[-1]])
	var had := fails; for i in 9: c.tell("vindicated", "Bo", []); ok(c.days[-1][1].size() <= 6 and said[-1][1][2] == c.days[-1][1].size() - 1, "never more than six lines"); if fails > had: break
	for i in 5: a.happen("goat", "Bo")
	a.happen("belled", "Bo", ["Dana"]); a.happen("called", "Bo", ["Dana"]); var full: Array = c.days[-1].duplicate(true); said.clear(); ok(full[1].size() == 6 and c._log.size() == 2, "two things wait on a full day"); dusk(a); ok(c.days[-1] == full and said.is_empty() and c._log.is_empty() and not c.told.has("called"), "a full day stays as it is, and nothing counts as told"); dusk(a); ok(c.days[-1][1] == [Verses.nothing(8)], "and what is only said is not told at dusk: %s" % [c.days.slice(-3)])
	for i in 70: dusk(a)
	ok(c.days.size() == 60 and c.days[-1][0] == a.day() and c.days[0][0] == a.day() - 59, "sixty days are kept"); said.clear(); a.clock = 0.2; a.days += 1; a.tick(); a.clock = 0.9; a.tick(); a.clock = 0.1; a.days += 1; a.tick(); ok(said.size() == 1 and said[0][1][0] == a.day() - 1, "whoever sleeps over dusk still hears it, once: %s" % [said])
	said.clear(); a.clock = 0.4; a.tick(); ok(said.is_empty(), "morning"); a.clock = 0.8; a.tick(); a.clock = 0.7499; a.tick(); ok(said.size() == 1, "a clock set back"); a.happen("smote", "Bo", ["Dana"]); run(a, 0.4); ok(said.size() == 2 and said[1][1][2] == 1 and c.days.count(c.days[-1]) == 1, "passes dusk again, and the day goes on: %s" % [said])
	# somebody speaks in the very tick that crosses dusk, before this part has its turn
	var e: Sim = make.call(); var ec: Chronicles = e.parts.chronicles; var es := []; e.emit = func(m, d, to = 0): if m in ["chronicle", "page"]: es.append([m, d])
	e.happen("smote", "Bo", ["Dana"]); e.clock = 0.7501; ec.tell("goat", "Bo", []); e.tick(); ok(ec.days.map(func(q): return q[0]) == [1, 2] and kind_of(ec.days[0][1][0]) in ["smote", "joined"] and ec.days[1][1].size() == 1 and es.map(func(q): return q[1][0]) == [1, 2], "the old day is read first: %s" % [ec.days])
	dusk(e); es.clear(); e.days += 1; e.clock = 0.7501; e.happen("worm_slain", "Dana"); e.tick(); ok(es.size() == 2 and es[0][0] == "chronicle" and es[1][1][2] == ec.now, "and so with what happens: %s" % [es]); var page: String = es[1][1][1]; dusk(e); ok(page in ec.days[-1][1], "told as the page said")
	ec.tell("goat", "Bo", []); e.clock = 0.7; e.tick(); e.happen("called", "Bo", ["Dana"]); dusk(e); var order: Array = ec.days.map(func(q): return q[0]); var sorted := order.duplicate(); sorted.sort(); ok(order == sorted and range(order.size()).all(func(i): return order.count(order[i]) == 1), "a clock set back mixes up no days: %s" % [order])
	# kept
	var o: Sim = make.call(); busy.call(o); var p := Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); dusk(o); dusk(p); ok(p.parts.chronicles.days == o.parts.chronicles.days and kinds.call(p.parts.chronicles.days[0][1]).size() == 4, "saved in the middle of a day"); ok(p.parts.chronicles.told == o.parts.chronicles.told and p.parts.chronicles.met == ["Dana", "Bo"], "and what was told, and who came")
	p = Sim.from_save(bytes_to_var(var_to_bytes(p.to_save()))); ok(p.welcome().parts.is_empty(), "nobody to greet"); p.join(1, "Dana"); var hi: Dictionary = p.welcome(1).parts.chronicles; ok(hi.days == p.parts.chronicles.days, "who joins gets the book"); hi.days.clear(); ok(p.parts.chronicles.days.size() == 1, "a copy of it"); ok(not p.slow_state().parts.has("chronicles"), "and nobody all the time"); dusk(p); dusk(p); dusk(p); dusk(p); ok(p.parts.chronicles.days.slice(1).all(func(q): return q[1] == [Verses.nothing(q[0])]), "a name it knows is no newcomer")
	var n: Sim = make.call(); var k: Chronicles = n.parts.chronicles; k.take({days = "x", told = 3}); ok(k.days == [] and k.told == {} and k.met == [] and k.now == 1, "nonsense is left out"); k.take({days = [5, [1, 2], [2, ["a"]]], told = {fell = 1, x = 2, rank = "y"}, met = [1, "A"], log = [4, {key = "zz"}, {key = "built", who = "A", data = [{}], n = 2, sum = 0.0, t = 1.0}], now = "z"}); ok(k.days == [[2, ["a"]]] and k.told == {fell = 1} and k.met == ["A"] and k._log.size() == 1, "and what is sound is taken"); dusk(n); ok(k.days.size() == 2, "nothing breaks")
	var old := Sim.new(3).to_save(); ok(old.parts.is_empty(), "nothing to keep, nothing kept"); old.erase("days"); old.time = 14400.0; var w := Sim.from_save(old); w.raid_t = 1e9; run(w, 1.0); ok(w.day() == 11 and w.parts.chronicles.days.is_empty(), "an old world is not told ten days at once")
	# a server that strangers come and go on
	var busy_ := sim(); busy_.raid_t = 1e9; busy_.happen("worm_slain", "Dana"); var bc: Chronicles = busy_.parts.chronicles
	for i in 1000: busy_.happen("joined", "P%d" % i)
	ok(bc.met.size() == Data.CHRONICLE.names and bc.met[-1] == "P999" and bc._log.size() == Data.CHRONICLE.rows, "%d names, %d rows" % [bc.met.size(), bc._log.size()]); ok(bc._log.has(["worm_slain", "Dana"]) and bc._log.has(["joined", "P999"]), "what matters is not pushed out by who came"); var big_ := bc.keep(); big_.met = range(5000).map(func(i): return "Q%d" % i); big_.log = range(5000).map(func(i): return {key = "joined", who = "Q%d" % i, data = [], n = 1, sum = 0.0, t = 1.0})
	bc.take(big_); ok(bc.met.size() == Data.CHRONICLE.names and bc.met[-1] == "Q4999" and bc._log.size() == Data.CHRONICLE.rows, "nor does a save bring more: %d, %d" % [bc.met.size(), bc._log.size()])
	# alone
	var solo := sim(); solo.raid_t = 1e9; solo.join(1, "Ruth"); solo.happen("fell", "Ruth"); solo.happen("worm_ridden", "Ruth"); solo.happen("research", "Ruth", ["harvester"]); solo.happen("sold", "Ruth", [100.0]); solo.happen("sold", "Ruth", [150.0]); ok(solo.parts.chronicles._log[["sold", "Ruth"]].sum == 250.0, "sums"); dusk(solo); ok("Ruth" in " ".join(solo.parts.chronicles.days[0][1]), "one alone is told by name: %s" % [solo.parts.chronicles.days[0][1]])
	var bare := sim(); bare.raid_t = 1e9; for i in 12: bare.join(i + 1, "P%d" % i); for go in 80: bare.happen("removed", "P%d" % i, ["crate"])
	dusk(bare); ok(bare.parts.chronicles.days[0][1].size() == 2, "one line of a kind, however many did it")
## A cause that is known makes one line of two.
func test_causes() -> void:
	var make := func() -> Array:   # six machines at work
		var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.join(1, "Ada"); s.join(2, "Bo"); s.fac.sat = 1.0; var l := []; for i in 6: var b := s.fac.add("thumper", Vector2i(12 + i * 3, 12), 0); b.timer = 500.0; l.append(b)
		s.parts.chronicles._log.clear(); return [s, l]
	var gone := func(s: Sim, who: int, type: String) -> void: s.request(who, "remove", [s.fac.add(type, Vector2i(12, 20), 0).id])
	var keys := func(s: Sim) -> Array: return s.parts.chronicles._log.values().map(func(e): return [e.key, e.who])
	var q: Array = make.call(); var s: Sim = q[0]; ok(s.active_ids().size() == 6, "six at work: %d" % s.active_ids().size()); gone.call(s, 1, "belt1"); ok(keys.call(s) == [["removed", "Ada"]], "a stream is taken away"); run(s, 10.0); ok(keys.call(s) == [["removed", "Ada"]], "and nothing stands still")
	for i in 4: q[1][i].timer = 0.0
	run(s, 1.1); ok(keys.call(s) == [["starved", "Ada"]], "four of six stand still: %s" % [keys.call(s)]); for b in q[1]: b.timer = 0.0
	run(s, 3.0); ok(s.parts.chronicles._log.values()[0].n == 1, "said once"); dusk(s); ok(s.parts.chronicles.told.keys() == ["starved"], "dusk tells of it"); ok("Ada" in s.parts.chronicles.days[0][1][0], "by name: %s" % [s.parts.chronicles.days[0][1]])
	q = make.call(); s = q[0]; gone.call(s, 1, "belt1"); s.time += 60.5; for i in 4: q[1][i].timer = 0.0
	run(s, 2.0); ok(keys.call(s) == [["removed", "Ada"]], "a minute later it is no cause: %s" % [keys.call(s)])
	q = make.call(); s = q[0]; gone.call(s, 1, "crate"); for i in 4: q[1][i].timer = 0.0
	run(s, 2.0); ok(keys.call(s) == [["removed", "Ada"]], "a crate feeds nothing"); gone.call(s, 1, "sorter"); q[1][4].timer = 0.0; q[1][5].timer = 0.0; run(s, 2.0); ok(not ["starved", "Ada"] in keys.call(s), "two machines are no factory")
	q = make.call(); s = q[0]; gone.call(s, 1, "belt1"); run(s, 5.0); gone.call(s, 2, "splitter"); for i in 3: q[1][i].timer = 0.0
	run(s, 1.1); ok(keys.call(s) == [["removed", "Ada"], ["starved", "Bo"]], "the last hand did it: %s" % [keys.call(s)])
	s = make.call()[0]; s.happen("horn", "Bo"); s.time += 100.0; s.happen("eaten", "Ada", [""]); ok(keys.call(s) == [["horn_eaten", "Bo"]], "the horn called it: %s" % [keys.call(s)]); s.happen("eaten", "", [""]); ok(keys.call(s) == [["horn_eaten", "Bo"]] and s.parts.chronicles._log.values()[0].n == 2, "and both it ate")
	s = make.call()[0]; s.happen("horn", "Bo"); s.time += 181.0; s.happen("eaten", "Ada", [""]); ok(keys.call(s) == [["horn", "Bo"], ["eaten", "Ada"]], "three minutes later they are two things: %s" % [keys.call(s)])
func test_rules() -> void:
	var s := Sim.new(5); var said := []; s.emit = func(m, d, to = 0): if m == "toast": said.append([d[0], to])
	var a := s.join(2, "A"); var b := s.join(3, "B"); ok(s.rules == {pranks = true, plagues = true, fruit_free = true}, "all on"); ok(s.may_prank(a, b) and s.may_prank(b, a), "two who take part"); ok(not s.may_prank(a, a), "not oneself")
	s.request(3, "fair", [false]); ok(not b.fair and not s.may_prank(a, b) and not s.may_prank(b, a), "who opts out neither gives nor takes"); s.request(3, "fair", ["x"]); s.request(3, "fair", []); ok(not b.fair, "nonsense changes nothing"); s.request(3, "fair", [true]); ok(s.may_prank(a, b), "back in")
	b.dead = 3.0; ok(not s.may_prank(a, b) and not s.may_prank(b, a), "nobody who fell"); b.dead = 0.0
	ok(s.chief() == a, "without a host, the one there longest"); said.clear(); s.request(3, "rule", ["pranks", false]); ok(s.rules.pranks and said.size() == 1 and said[0][1] == 3, "refused, and only they hear it"); said.clear(); s.request(2, "rule", ["pranks", false]); ok(not s.rules.pranks and not s.may_prank(a, b), "granted, and nobody pranks")
	ok(said == [[Data.RULE_SAID.pranks[0], 0]], "all are told"); s.request(2, "rule", ["pranks", false]); ok(said.size() == 1, "once"); s.request(2, "rule", ["manna", true]); s.request(2, "rule", ["plagues", 0]); s.request(2, "rule", []); ok(s.rules == {pranks = false, plagues = true, fruit_free = true}, "no new rules, no nonsense")
	var h := s.join(1, "Host"); ok(s.chief() == h, "the host, however late"); s.request(2, "rule", ["pranks", true]); ok(not s.rules.pranks, "not while the host is here"); s.request(1, "rule", ["pranks", true]); ok(s.rules.pranks, "the host may")
	s.leave(1); s.leave(2); ok(s.chief() == b, "then the next"); s.leave(3); ok(s.chief() == null, "nobody"); for k in s.rules: ok(Data.RULE_SAID[k].size() == 2, k + " has its words")
	ok(s.slow_state().rules == s.rules, "everybody knows them")
func test_format3() -> void:
	var s := Sim.new(3, 1); s.rules.plagues = false; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(d.format == Sim.FORMAT and d.parts == {} and Sim.sound(d), "our format"); ok(Sim.from_save(d.duplicate(true)).rules == {pranks = true, plagues = false, fruit_free = true}, "rules are kept")
	for f in [1, 2]:
		var o := d.duplicate(true); o.format = f; o.erase("parts"); o.erase("rules"); ok(Sim.sound(o), "format %d is sound" % f); var w := Sim.from_save(o); ok(w.rules == {pranks = true, plagues = true, fruit_free = true}, "with the rules as they come")
		w = Sim.from_save(bytes_to_var(var_to_bytes(w.to_save()))); ok(w.to_save().format == Sim.FORMAT and w.storage == s.storage and w.crew == s.crew + int(f == 1), "saved anew and opened again")
	var o := d.duplicate(true); o.rules = {pranks = false, plagues = 7, odd = true}; ok(Sim.from_save(o).rules == {pranks = false, plagues = true, fruit_free = true}, "a missing or strange rule is as it comes"); o.rules = 5; ok(Sim.from_save(o).rules.size() == 3, "no rules at all")
	o = d.duplicate(true); o.parts = {ghost = {a = 1}, probe = 5}; ok(Sim.sound(o), "odd parts are sound"); var g := Sim.from_save(o); ok(g.to_save().parts.ghost == {a = 1}, "what this version does not know is kept"); var t := Probe_.new(); g.add_part("probe", t); ok(t.kept == {}, "junk is not handed out"); t.kept = {b = 2}; ok(g.to_save().parts == {ghost = {a = 1}, probe = {b = 2}}, "each keeps its own")
	g = Sim.from_save(bytes_to_var(var_to_bytes(g.to_save()))); t = Probe_.new(); g.add_part("probe", t); ok(t.kept == {b = 2}, "and has it back")
	o.parts = [1]; ok(not Sim.sound(o), "parts must be a dictionary"); o.erase("parts"); ok(not Sim.sound(o), "and there")
func test_invite() -> void:
	ok(Invite.private("192.168.0.1") and Invite.private("172.20.1.1") and Invite.private("100.90.0.1") and not Invite.private("172.40.1.1") and not Invite.private("8.8.8.8"), "home addresses")
	for q in [["1.2.3.4", ["1.2.3.4", 5]], [" 1.2.3.4:30000 ", ["1.2.3.4", 30000]], ["host.example:24545/", ["host.example", 24545]], ["udp://host.example", ["host.example", 5]], ["fe80::1", ["fe80::1", 5]], ["[fe80::1]:7000", ["fe80::1", 7000]], ["1.2.3.4 : 80", ["1.2.3.4", 80]],
			["", []], [":24545", []], ["host:", []], ["host:abc", []], ["host:70000", []], ["host:0", []], ["two words", []], ["[fe80::1", []]]: ok(Invite.parse(q[0], 5) == q[1], "'%s' is %s" % [q[0], Invite.parse(q[0], 5)])
	ok(Invite.written("1.2.3.4", 5) == "1.2.3.4:5" and Invite.parse(Invite.written("fe80::1", 7), 5) == ["fe80::1", 7], "written so that it can be read")
	ok(Invite.likeliest(["172.20.0.1", "100.90.0.1", "192.168.1.20"], ["172.20.0.1"]) == ["192.168.1.20", "100.90.0.1", "172.20.0.1"], "the network of the house first")
	var ask := Invite.question(); var head := func(n: int) -> PackedByteArray: return PackedByteArray([1, 1, 0, n]) + ask.slice(4, 20)   # 203.0.113.9
	var hidden := PackedByteArray([0, 0x20, 0, 8, 0, 1, 1, 2, 203 ^ 0x21, 0 ^ 0x12, 113 ^ 0xA4, 9 ^ 0x42]); var other := PackedByteArray([0x80, 0x22, 0, 3, 65, 66, 67, 0])
	ok(Invite.answer(head.call(20) + other + hidden, ask) == "203.0.113.9" and Invite.answer(head.call(12) + PackedByteArray([0, 1, 0, 8, 0, 1, 1, 2, 203, 0, 113, 9]), ask) == "203.0.113.9", "our address in an answer")
	ok(Invite.answer(head.call(12) + hidden, Invite.question()) == "" and Invite.answer(head.call(12) + hidden.slice(0, 7), ask) == "" and Invite.answer(PackedByteArray([1, 1]), ask) == "", "an answer to somebody else, or half of one")
## Swinging while spinning round, at every frame rate and past the half turn: nobody falls apart or disappears.
## A worm that bursts out, circles, is ridden and dives: no ring ever jumps, tears off or turns over, and the rider stands still on it.
func test_worm_body() -> void:
	var land := Terrain.new(7); var b := NativeWorms.new(); b.setup(land.nat); var dt := 1.0 / 60; var mid := Data.erg_center(0); var at := mid; var yaw := 0.3; var now := 0.0; var old: Array = []; var jump := 0.0; var tear := 0.0; var roll := 1.0; var shake := 0.0; var seat := Vector3.ZERO; var sv := Vector3.ZERO; var n := 0; var mean := 0.0; var under := -99.0; var when := 0.0
	for part in [["emerge", 5.0, 0.0], ["circle", 6.0, 9.0], ["ride", 14.0, 21.0], ["leave", 3.0, 12.0]]:
		var t := 0.0
		while t < part[1]:
			t += dt; now += dt; var home := mid - at; yaw = rotate_toward(yaw, atan2(-home.x, -home.y), 0.7 * dt) if home.length() > 45.0 else yaw + sin(now * 0.7) * 0.8 * dt; at += Vector2(-sin(yaw), -cos(yaw)) * float(part[2]) * dt; b.begin(); var us := Time.get_ticks_usec(); b.step(1, part[0], t, at, yaw, 1.0, dt); b.buffer(); mean += Time.get_ticks_usec() - us; n += 1; var r: Array = b.rings()
			for i in r.size():
				if not old.is_empty() and part[0] != "emerge": jump = maxf(jump, r[i].origin.distance_to(old[i].origin) / dt)
				if i > 0: tear = maxf(tear, r[i].origin.distance_to(r[i - 1].origin))
				if part[0] == "ride" and t > 7.0: roll = minf(roll, r[i].basis.y.normalized().y)
			var q := b.seat(1); var v := (q - seat) / dt; if part[0] == "ride" and t > 1.0 and (v - sv).length() > shake: shake = (v - sv).length(); when = t
			if part[0] == "ride": under = maxf(under, land.height(q.x, q.z) - q.y)
			seat = q; sv = v; old = r
	ok(jump < 45.0, "rings move with the animal, fastest %.0f m/s" % jump); ok(tear < 8.2, "no gap between rings, widest %.1f m" % tear); ok(roll > 0.55, "back stays up while it is ridden, %.2f" % roll); ok(shake < 2.0, "the rider's place moves evenly, %.2f m/s in one frame at %.1f s" % [shake, when]); ok(under < 0.0, "the rider stands above the sand")
	var cam := b.clear(b.seat(1) - Vector3.UP * 3.0, 1.6); ok(cam.distance_to(b.seat(1)) < 12.0 and cam.distance_to(b.rings()[2].origin) >= 6.8, "a camera inside the serpent is put outside")
	print("    one serpent: %.0f us a frame" % (mean / n))
## In your own view: whatever you do next, the hands get there without a jump, and the right tool is in them.
func test_hands() -> void:
	var f := NativeFigures.new(); f.setup(4); var id := f.spawn(0, 1.0); var dt := 1.0 / 120; var p := Vector3(5, 0, 5); var t := 0.0; var worst := 0.0; var where := ""; var last := [Vector3.ZERO, Vector3.ZERO]; var vel := [Vector3.ZERO, Vector3.ZERO]; var n := 0
	var acts := [[0, 0], [1, 0], [1, 4], [1, 0], [1, 6], [3, 0], [3, 17], [3, 0], [2, 8], [2, 0], [4, 8], [4, 0], [5, 15], [1, 0], [1, 5], [0, 0], [0, 18], [0, 0], [3, 3], [1, 13], [1, 0]]
	for a in acts:
		for q in 84:
			var v := Vector3(sin(t * 0.7) * 4.0, 0, -4.0 - 3.0 * sin(t)); p += v * dt; t += dt; n += 1; f.eyes(id, true, sin(t) * 0.4, -0.2); f.put(id, p, sin(t) * 0.4, sin(t) * 0.4, a[1], v.length(), -0.2, a[0], 0.0, 0.0); f.update(dt, p, 100.0, [], 4)
			for i in 2:
				var h: Vector3 = f.joint(id, [5, 9][i]) * Vector3(0, -0.34, 0) - p; var u: Vector3 = (h - last[i]) / dt; var jerk: float = (u - vel[i]).length() * (0.4 if a[1] in [4, 5, 8] else 1.0)   # a blow may be sharper, and stops dead in what it hits
				if n > 30 and jerk > worst: worst = jerk; where = "%s hand, %s after %.3f s" % [["left", "right"][i], a, q * dt]
				last[i] = h; vel[i] = u
	ok(worst < 5.0, "hands move smoothly, sharpest change of speed %.1f m/s in a 120th: %s" % [worst, where])
## Crawlers: as fast as the balance expects at any frame rate, stop where they should, stay on their springs.
func test_ride() -> void:
	var t := Terrain.of(5); var far := []
	for fps in [20.0, 60.0, 240.0]:
		var r := NativeRide.new(); r.setup(t.nat); r.take(Vector2(0, 40), PI, 0.0); var top := 0.0; var a := PackedFloat32Array(); var dt: float = 1.0 / fps
		for i in int(8 * fps): a = r.crawl(1.0, 0.0, 9.5, true, 5.0, dt); top = maxf(top, a[3]); r.sit(1, Vector2(a[0], a[1]), a[2], Vector2(3.0, 4.2), dt)
		ok(top > 8.4 and top < 9.7, "crawler top speed %.1f at %d frames" % [top, fps]); far.append(a[1]); var from := Vector2(a[0], a[1])
		for i in int(4 * fps): a = r.crawl(0.0, 0.0, 9.5, true, 5.0, dt); r.sit(1, Vector2(a[0], a[1]), a[2], Vector2(3.0, 4.2), dt)
		ok(absf(a[3]) < 0.05 and from.distance_to(Vector2(a[0], a[1])) < 11.0, "crawler stops after %.1f m" % from.distance_to(Vector2(a[0], a[1])))
		var sit: Transform3D = r.sit(1, Vector2(a[0], a[1]), a[2], Vector2(3.0, 4.2), dt); ok(absf(sit.origin.y - t.height(a[0], a[1])) < 0.7, "crawler rests on the ground, off by %.2f" % (sit.origin.y - t.height(a[0], a[1])))
	ok(absf(far[0] - far[2]) < 0.6, "same way at any frame rate: %s" % [far])
	var f := NativeRide.new(); f.setup(t.nat); f.take(Vector2(0, 0), 0.0, t.height(0, 0)); var b := PackedFloat32Array()
	for i in 600: b = f.fly(1.0, 0.0, float(i < 200), sin(i * 0.02), 0.0, 0.0, 1.0 / 60)
	ok(b[3] > 38.0 and b[3] < 46.5, "wheel of eyes speed %.1f" % b[3])
	for i in 900: b = f.fly(0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.0 / 60); ok(b[4] >= t.height(b[0], b[1]) - 0.05, "over the ground") if b[4] < t.height(b[0], b[1]) - 0.05 else null
	ok(b[4] < t.height(b[0], b[1]) + 0.3 and absf(b[3]) < 0.5, "lands and stands")
	var j := NativeRide.new(); j.setup(t.nat)   # thrown about and stalled, it must never blow up
	for i in 400: var s: Transform3D = j.sit(2, Vector2(sin(i * 0.9) * 3.0, i * 0.15), i * 0.7, Vector2(3.0, 4.2), [0.0, 0.001, 0.1, 0.016][i % 4]); ok(s.is_finite(), "springs stay finite") if not s.is_finite() else null
## A dyed robe is four more numbers at the end of a look. Whatever colour comes in, it comes out as one a cloth may have.
func test_dye() -> void:
	var px := PackedByteArray(); for i in 81: px.append_array([255, 255, 255, 255] if i < 40 else [0x3a, 0x23, 0x49, 255])
	var m := Look.mean(px); var plum := Color("3a2349"); for k in 3: ok(absf(m[k] - (40.0 + 41.0 * plum[k]) / 81.0) <= 1.0 / 255.0, "the average of 81 pixels: %s" % m)
	ok(Look.mean(PackedByteArray()) == Color.WHITE, "nothing seen is white")
	var b := Look.saint(5); var d := Look.dyed(b, Color("8fc48a")); ok(d.slice(0, Look.DYE) == b.slice(0, Look.DYE) and d != b and b == Look.saint(5), "only the new numbers change"); ok(Look.undyed(d) == b, "and go again")
	ok(Look.robe_of(b) == Color(Look.CLOTHS[8]) and Look.robe_of(d) == Color("8fc48a"), "the robe: %s" % Look.robe_of(d)); b[Look.ROBE] = 1; b[Look.LINEN] = 3; ok(Look.robe_of(b) == Color(Look.CLOTHS[3]), "the linen raiment is all linen")
	for c: String in Look.CLOTHS: ok(Look.robe_of(Look.dyed(b, Color(c))) == Color(c), "%s stays what it is" % c)
	var lch := Look.CLOTHS.map(func(c): return Look.lch(Color(c))); var lo := Vector2(lch.map(func(q): return q.x).min(), lch.map(func(q): return q.y).min()); var hi := Vector2(lch.map(func(q): return q.x).max(), lch.map(func(q): return q.y).max())
	var tries := [Color.WHITE, Color.BLACK, Color("ff0000"), Color("00ff00"), Color("0000ff"), Color("ffff00"), Color("00ffff"), Color("ff00ff"), Color(0.5, 0.5, 0.5), Color(4, -1, 0.5)]; var g := RandomNumberGenerator.new(); g.seed = 3; for i in 20000: tries.append(Color(g.randf(), g.randf(), g.randf()))
	var worst := 0.0; var turned := 0.0; var again := 0
	for c: Color in tries:
		var l := Look.dyed(b, c); var q := Look.lch(Look.robe_of(l)); worst = maxf(worst, maxf(maxf(lo.x - q.x, q.x - hi.x), maxf(lo.y - q.y, q.y - hi.y))); if Look.clean(l) != l or Look.dyed(b, Look.robe_of(l)) != l: again += 1
		if Look.lch(c.clamp()).y > 0.03: turned = maxf(turned, absf(angle_difference(q.z, Look.lch(c.clamp()).z)))
	ok(worst < Look.SLACK, "every colour comes out within the cloths: %.4f off at most" % worst); ok(turned < 0.12, "of the same hue: %.3f off at most" % turned); ok(again == 0, "and stays so when it is read again (%d do not)" % again)
	for c in [Color.WHITE, Color.BLACK, Color("ff0000")]: var r := Look.robe_of(Look.dyed(b, c)); ok(r != c and r.s < 0.6 and r.v > 0.35, "%s becomes %s" % [c.to_html(false), r.to_html(false)])
	for n in range(1, d.size() + 1): var c := Look.clean(d.slice(0, n)); ok(c.size() == Look.SIZE and range(1, Look.SIZE).all(func(i): return c[i] < Look.span(i)) and (c[Look.DYE] == 1) == (n == Look.SIZE) and Look.clean(c) == c, "cut off after %d" % n)
	var old := Look.any(4).slice(0, Look.DYE); ok(Look.clean(old).slice(0, Look.DYE) == old and Look.clean(old)[Look.DYE] == 0 and Look.clean(old) == Look.any(4), "a look from before is undyed and as it was")
	# the linen takes a pale wash: between what it was and the dye, whatever it was. Robe and linen stay two tones, and none of it is white
	var dye := Color("8fc48a"); var gap := func(x: Color, y: Color) -> float: return absf(x.r - y.r) + absf(x.g - y.g) + absf(x.b - y.b)
	for q in [["white", 0], ["dark", 15], ["coloured", 2]]:
		var l := Look.saint(5); l[Look.ROBE] = 0; l[Look.LINEN] = q[1]; var was := Color(Look.CLOTHS[q[1]]); ok(Look.linen_of(l) == was, "undyed %s linen is itself" % q[0]); l = Look.dyed(l, dye); var now := Look.linen_of(l)
		ok(range(3).all(func(k): return now[k] >= minf(was[k], dye[k]) - 0.001 and now[k] <= maxf(was[k], dye[k]) + 0.001) and gap.call(now, was) > 0.15 and gap.call(now, dye) > 0.15, "%s linen: %s" % [q[0], now.to_html(false)])
		if q[1] == 0: ok(absf(angle_difference(Look.lch(now).z, Look.lch(dye).z)) < 0.35 and Look.lch(now).y > 0.03, "white linen reads as that colour")
		l[Look.ROBE] = 1; ok(Look.linen_of(l) == dye, "without wool the %s linen takes all of it" % q[0])
	var odd := d.duplicate(); odd[Look.DYE] = 7; ok(Look.clean(odd) == d, "dyed is dyed"); odd[Look.DYE] = 0; ok(Look.clean(odd) == Look.saint(5), "undyed leaves nothing behind"); odd = d.duplicate(); for i in 3: odd[Look.DYE + 1 + i] = 0
	ok(Look.clean(odd) == Look.dyed(d, Color.BLACK), "black from the wire is no black robe"); ok(range(30).all(func(i): return Look.any(i)[Look.DYE] == 0), "strangers are undyed")
## What a pilgrim looks like survives the settings file and the wire, and nonsense becomes somebody.
func test_look() -> void:
	ok(Look.plain().size() == Look.SIZE and Look.clean(Look.plain()) == Look.plain(), "the first pilgrim is valid")
	for i in 300: var b := Look.any(i); ok(Look.clean(b) == b and Look.from_text(Look.to_text(b)) == b, "pilgrim %d survives being written down" % i) if Look.clean(b) != b or Look.from_text(Look.to_text(b)) != b else null
	var bad := PackedByteArray(); bad.resize(400); bad.fill(255); bad[0] = 1; var c := Look.clean(bad)
	ok(c.size() == Look.SIZE, "too long a row is cut"); ok(range(1, Look.SIZE).all(func(i): return c[i] < Look.span(i)), "every number is one that exists")
	for v in [null, "", "zz", "0", 5, [], PackedByteArray(), PackedByteArray([99, 1, 1]), {}]: ok(Look.clean(v) == Look.plain() and Look.from_text(v) == Look.plain(), "%s is the first pilgrim" % [v])
	ok(Look.clean(PackedByteArray([1, 4]))[Look.HAIR] == 4 and Look.clean(PackedByteArray([1, 4]))[Look.TALL] == Look.MID, "a row from before a list was added keeps what it says")
	for i in Look.SAINTS.size(): ok(Look.clean(Look.saint(i)) == Look.saint(i), "%s is valid" % Look.SAINTS[i][0])
	for i: int in Look.PARTS: for q: Array in Look.PARTS[i]: ok(q[0] == "" or ResourceLoader.exists("res://assets/models/wear/%s.glb" % q[0]), "there is a model for %s" % q[1])
	var t := load("res://assets/ui/likeness.png") as Texture2D; for r in Look.ROWS.size(): var n: int = Look.SAINTS.size() if Look.ROWS[r] == Look.SIZE else Look.span(Look.ROWS[r]); ok(n * Look.CELL <= t.get_width() and (r + 1) * Look.CELL <= t.get_height(), "there is a picture for every choice, run tools/looks.sh assets/ui/likeness.png icons") if n * Look.CELL > t.get_width() or (r + 1) * Look.CELL > t.get_height() else null
	var s := Sim.new(5); var told := []; s.emit = func(m, d, peer): if m == "look": told.append([d, peer])
	s.join(1, "a"); s.join(2, "b"); s.request(2, "look", [Look.any(3)]); s.request(2, "look", [Look.any(3)]); s.request(1, "look", ["nonsense"])
	ok(told.size() == 2 and told[0] == [[2, Look.any(3)], -2], "a look is told once, to the others"); ok(s.welcome().looks == {1: Look.plain(), 2: Look.any(3)}, "who joins later learns what everybody looks like")
## Capes stay outside the body and whole, in a run, a fight and a storm.
func test_cape() -> void:
	for mode in ["run", "fight", "storm"]:
		var f := NativeFigures.new(); f.setup(4); var id := f.spawn(0, 1.0); f.dress(id, [0, 0, 0, 0, 0, f.part(2)], 0, 1.0, 1.0); var p := Vector3(5, 0, 5); var deep := 0.0; var long := 0.0; f.blow(Vector3(13, 0, 7) if mode == "storm" else Vector3(1.9, 0, 1.1))
		for q in 240:
			var act: int = [4, 0, 5, 6][q / 24 % 4] if mode == "fight" else 0; var v := Vector3(0, 0, -8.2 * minf(1.0, q / 20.0)) if mode == "run" else Vector3.ZERO
			p += v / 60.0; f.put(id, p, 0.0, 0.0, act, v.length(), 0.0, 1, 0.0, 0.0); f.update(1.0 / 60, p, 100.0, [], 4); var s: Vector4 = f.cape_state(id); ok(s.is_finite(), "cape finite") if not s.is_finite() else null
			if q > 10: deep = maxf(deep, s.x); long = maxf(long, s.y)
		ok(deep < (0.04 if mode == "fight" else 0.03) and long < (3.6 if mode == "fight" else 2.7), "cape in a %s: %.3f m inside, stretched %.2f" % [mode, deep, long])
func test_figures_spin() -> void:
	for hz: int in [20, 60, 144, 240, 1000]:
		var dt := 1.0 / hz; var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); f.dress(id, [0, 0, 0, 0, 0, f.part(2)], 0, 1.0, 1.0); var yaw := 0.0; var broken := 0; var far := 0.0; var p := Vector3(5, 0, 5)
		for q in mini(hz * 6, 3000):
			var t := q * dt; yaw = wrapf(yaw + dt * 9.0, -PI, PI); p += Vector3(-sin(yaw), 0, -cos(yaw)) * 3.0 * dt; f.put(id, p, yaw, wrapf(yaw + 2.0, -PI, PI), [4, 0, 5, 4, 6][int(t * 3.0) % 5], 3.0, sin(t * 7.0) * 1.4, 1, 0.0, 0.0); f.update(dt, p, 100.0, [], 2)
			for j in 16:
				var x: Transform3D = f.joint(id, j)
				if not x.is_finite(): broken += 1
				elif j < 12: far = maxf(far, x.origin.distance_to(p + Vector3.UP))
		ok(broken == 0, "%d fps: %d broken joints" % [hz, broken]); ok(far < 1.6, "%d fps: a joint is %.2f m away" % [hz, far])
## People move: planted feet stay put, nothing jumps when actions change, heads follow the eyes, prints land under feet.
func test_figures() -> void:
	var dt := 1.0 / 60.0; var go := func(sp: float, a: float) -> Vector3: return Vector3(-sin(a), 0, -cos(a)) * sp
	var plans := {walk = func(_t): return [go.call(4.6, 0.0), 0], run = func(_t): return [go.call(8.2, 0.0), 0], sideways = func(_t): return [go.call(2.5, PI / 2), 6], backwards = func(_t): return [go.call(2.5, PI), 6], stop = func(t): return [go.call(4.6 if t < 1.0 else 0.0, 0.0), 0], fight = func(t): return [go.call(2.0, 0.0), [6, 4, 0, 5, 5, 9, 9, 7, 0][int(t * 3.0) % 9]], smite = func(t): return [go.call(2.0, 0.0), 23 if fmod(t, 0.8) < 0.5 else 0]}
	for k: String in plans:
		var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var p := Vector3(5, 0, 5); var v := Vector3.ZERO; var last := []; var slip := 0.0; var n_ := 0; var jump := 0.0; var under := 0.0; var at := 0.0; var falls := 0
		for q in 180:
			var a: Array = plans[k].call(q * dt); v = v.lerp(a[0], 1.0 - exp(-dt * 11.0)); p += v * dt; f.put(id, p, 0.0, 0.0, a[1], v.length(), 0.0, 1, 0.0, 0.0); f.update(dt, p, 100.0, [], 2); falls += f.landed().size() / 7
			var now := []; for j in 16: now.append(f.joint(id, j))
			if last and q > 10:
				for j in [14, 15]:
					var best := 99.0; var down := false
					for s: Vector3 in [Vector3(0, -0.1, -0.13), Vector3(0, -0.1, 0.09)]: var w: Vector3 = now[j] * s; at = q * dt if w.y < under else at; under = minf(under, w.y); down = down or w.y < 0.012; best = minf(best, Vector2(w.x - (last[j] * s).x, w.z - (last[j] * s).z).length() / dt)
					if down and a[1] != 7: slip += best; n_ += 1
				for j in [1, 2, 4, 5, 6, 8, 9, 10]:
					var r: Quaternion = (now[j].basis.orthonormalized() * (last[j] as Transform3D).basis.orthonormalized().transposed()).get_rotation_quaternion(); jump = maxf(jump, r.get_angle())
			last = now
		ok(slip / maxi(n_, 1) < 0.9, "%s: feet slide %.2f m/s" % [k, slip / maxi(n_, 1)]); ok(jump < (1.5 if k in ["fight", "smite"] else 0.4), "%s: a joint jumps %.2f rad in one frame" % [k, jump]); ok(under > -0.09, "%s: a foot sinks %.2f m at %.2f s" % [k, -under, at]); ok(falls >= 4, "%s: %d steps" % [k, falls])
	var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var turned := func(look: float) -> float:
		for q in 60: f.put(id, Vector3.ZERO, 0.0, look, 0, 0.0, 0.0, 0, 0.0, 0.0); f.update(dt, Vector3.ZERO, 100.0, [], 2)
		return (f.joint(id, 2).basis * Vector3.FORWARD).signed_angle_to(Vector3.FORWARD, Vector3.DOWN)
	ok(absf(turned.call(0.8) - 0.8) < 0.25, "looks to the side"); ok(absf(turned.call(-0.8) + 0.8) < 0.25, "and to the other"); ok(absf(turned.call(3.1)) < 0.35, "but not behind itself")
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
	var t := Vector2i(posmod(roundi(seam.x / 0.125), 768) / 192, posmod(roundi(seam.y / 0.125), 768) / 192); var a: PackedByteArray = c[t.y * 4 + t.x]; var b: PackedByteArray = c[t.y * 4 + posmod(t.x - 1, 4)]
	var same := true; var low := 255; for j in 194: same = same and a[j * 194] == b[j * 194 + 192] and a[j * 194 + 1] == b[j * 194 + 193]; low = mini(low, a[j * 194 + 1])
	ok(same, "borders repeat the neighbour"); ok(low < 100, "the print is there: %d" % low); for i in 400: for k in s.step(1.0, 0.25, 99): s.bytes(k, 0.6)
	ok(s.step(0.016, 0.006, 99).is_empty(), "wind fills it in for good"); s.stamp(seam.x, seam.y, 0.0, 0.5, 0.5, 0.2, 0.05); s.recenter(500.0, 500.0); ok(s.step(0.016, 0.006, 1).size() == 4, "a jump clears every old print at once")

## Saves survive what can happen to files: damage, loss, a full disk, a second game, another version.
func test_saves() -> void:
	Saves.dir = "user://test_saves_%d/" % OS.get_process_id(); var w := Saves.new(); var s := sim(); s.credits = 1.0; var n := "A"; var put := func(c: float) -> String: s.credits = c; w.start(s, n); return w.finish()
	var age := func(f: String, sec: int) -> void: OS.execute("python3", ["-c", "import os,sys;t=os.stat(sys.argv[1]).st_mtime-int(sys.argv[2]);os.utime(sys.argv[1],(t,t))", ProjectSettings.globalize_path(f), str(sec)])
	var hurt := func(f: String) -> void: var b := FileAccess.get_file_as_bytes(f); b[b.size() / 2] ^= 1; var o := FileAccess.open(f, FileAccess.WRITE); o.store_buffer(b); o.close()
	var got := func(copy := "") -> float: var r := Saves.open(n, copy); return r.sim.credits if r.has("sim") else -1.0
	ok(put.call(1.0) == "" and got.call() == 1.0, "written and read"); age.call(Saves.file(n), 900); ok(put.call(2.0) == "" and Saves.copies(n).size() == 1 and got.call() == 2.0, "the one before is kept")
	age.call(Saves.file(n), 300); put.call(2.4); put.call(2.6); put.call(3.0); ok(Saves.copies(n).size() == 3, "saving twice in a row does not push copies out"); var c: Array = Saves.copies(n); ok(got.call(c[-1].file) == 1.0, "an earlier one can be chosen")
	ok(Saves.copies(n).size() == 4 and Saves.copies(n).any(func(q): return got.call(q.file) == 3.0), "choosing an earlier one keeps the last one")
	age.call(Saves.file(n), -5); hurt.call(Saves.file(n)); var r := Saves.open(n); ok(r.has("sim") and r.sim.credits >= 2.4 and r.note.contains("damaged"), "falls back to the newest good one"); ok(FileAccess.file_exists(Saves.file(n)), "looking does not remove anything")
	put.call(4.0); ok(got.call() == 4.0 and Array(DirAccess.get_files_at(Saves.shelf(n))).any(func(f): return f.contains("-damaged")), "the damaged one is set aside")
	DirAccess.remove_absolute(Saves.file(n)); r = Saves.open(n); ok(r.has("sim") and r.note.contains("missing") and Saves.list().size() == 1, "a lost file is listed and opened from its copy")
	var d := s.to_save(); var raw := var_to_bytes(d); var f := FileAccess.open(Saves.file("B"), FileAccess.WRITE); f.store_32(0x494D5331); f.store_32(raw.size()); f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD)); f.close()
	r = Saves.open("B"); ok(r.has("sim") and Saves.copies("B").size() == 1, "a save from 0.2.0 opens, and stays as it was beside the new one")
	# the released game has our own number and an older layout: its last file stays, once, however often this one saves
	d = s.to_save(); d.format = Sim.FORMAT - 1; d.credits = 7.0; raw = var_to_bytes(d); NativeSaves.new().start(ProjectSettings.globalize_path(Saves.file("E")), ProjectSettings.globalize_path(Saves.shelf("E")), raw.size(), var_to_bytes({v = Data.VERSION, time = 5.0}), raw.compress(FileAccess.COMPRESSION_ZSTD), 0)
	var pins := func(m := "E") -> Array: return Saves.copies(m).filter(func(q): return q.file.contains("-keep")).map(func(q): return bytes_to_var(NativeSaves.read(ProjectSettings.globalize_path(q.file))[2].decompress(1 << 24, FileAccess.COMPRESSION_ZSTD)).format)
	Saves.open("E"); ok(pins.call() == [Sim.FORMAT - 1], "a save in an older layout is kept, whatever number it has: %s" % [pins.call()]); Saves.open("E"); ok(pins.call().size() == 1, "looking twice keeps it once")
	for i in 8: age.call(Saves.file("E"), 7200); w.start(s, "E"); w.finish(); ok(Saves.open("E").sim.credits == s.credits, "goes on")
	ok(pins.call() == [Sim.FORMAT - 1], "and nothing else is: %s" % [pins.call()])
	# also when that one is opened as a copy because the main file is damaged or gone. Everything in one hour, so that the copy is not kept as the last of its own
	var dated := func(f_: String, at: int) -> void: OS.execute("python3", ["-c", "import os,sys;os.utime(sys.argv[1],(int(sys.argv[2]),)*2)", ProjectSettings.globalize_path(f_), str(at)])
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
	d.format = 2; d.erase("claims"); ok(not Sim.sound(d) and not Sim.sound(null) and not Sim.sound([]), "half a world is refused")
	ok(Saves.open("nothing").get("error", "").contains("missing"), "none at all"); var v := Saves.new(); ok(w.fresh("B") == "B 2" and v.fresh("B") == "B 3" and not v.claim("B 2"), "new names never meet an old save or another game")
	w.release(); ok(v.claim("B 2"), "free again"); ok(w.fresh("a/b:c?. ") != "" and w.fresh("") == "Expedition", "odd names")
	f = FileAccess.open(Saves.dir + "backups/D", FileAccess.WRITE); f.close(); f = FileAccess.open(Saves.dir + "wall", FileAccess.WRITE); f.close(); var old := Saves.dir; Saves.dir += "wall/"; ok(put.call(5.0) != "", "a place that cannot be written says so"); Saves.dir = old
	s.join(2, "Ada").pack = {gear = 7}; ok(s.to_save().storage.gear == s.storage.gear + 7, "what people carry is not lost")
	w.release(); v.release(); OS.execute("rm", ["-r", ProjectSettings.globalize_path(Saves.dir)])
func test_save() -> void:
	var s := sim(); s.credits = 1234; s.fac.add("smelter", Vector2i(10, 10), 0).inv = {ore_fe = 4}; s.extract(Data.erg_center(0), 50, 20); s.spawn("harvester", Vector2(5, 60)); run(s, 5)
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var t := Sim.from_save(d)
	ok(t.credits == s.credits and t.fac.all.size() == s.fac.all.size() and absf(t.spice.extracted - s.spice.extracted) < 0.01 and t.count_ents("harvester") == 1, "save round trip"); run(t, 2)

func test_wrecks() -> void:
	for sd in [1, 3, 5, 8, 21]:
		var g := Terrain.new(sd); for i in Data.WRECKS.size(): var p := g.wrecks[i]; ok(not g.is_rock(p.x, p.y) and absf(p.length() - Data.WRECKS[i].dist) < 40.0 and g.wrecks[i] == Terrain.of(sd).wrecks[i], "seed %d wreck %d at %s" % [sd, i, p])
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); run(s, 2); ok(s.count_ents("wreck") == Data.WRECKS.size(), "all lie there"); var lost: Sim.Ent = null; for e: Sim.Ent in s.ents.values(): if e.kind == "wreck" and e.home == 0: lost = e
	var p: Sim.P = s.players[1]; p.pos = s.terrain.at(lost.pos + Vector2(4, 0)); s.request(1, "tow", [lost.id]); ok(lost.hopper == 0.0, "nothing to pull it")
	var h := s.spawn("harvester", lost.pos + Vector2(12, 0)); h.maxhp = 600; h.hp = 600; s.request(1, "tow", [lost.id]); ok(int(lost.hopper) == h.id, "hooked"); s.request(1, "tow", [lost.id]); ok(lost.hopper == 0.0, "let go"); s.request(1, "tow", [lost.id])
	h.driver = 1; ok(s.noises().any(func(n): return n[1] == Data.TOW.noise and n[2] == h.id), "the drag is heard, and leads to the harvester"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); run(t, 2); ok(t.count_ents("wreck") == 5, "saved")
	var x0 := s.spice.extracted; var r0: float = s.storage.get("raw_spice", 0); var far := 0.0; h.driver = 0
	for i in 3000: if h.pos.length() > 10.0 and s.wrecks[0]: h.pos = h.pos.move_toward(Vector2.ZERO, 0.4); s.tick(0.05); if s.ents.has(lost.id): far = maxf(far, lost.pos.distance_to(h.pos))
	ok(far < Data.TOW.rope + 0.6, "stays on the cable, %.1f m" % far); ok(s.wrecks[0].is_empty() and s.count_ents("wreck") == 4, "taken apart at home"); ok(s.spice.extracted - x0 >= 1000.0 and s.storage.raw_spice - r0 >= 1000 and s._done("wreck") == 1.0, "its load counts")
	t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); run(t, 2); ok(t.count_ents("wreck") == 4 and t.wrecks[0].is_empty(), "and never comes back")
	# a worm that takes the harvester leaves the wreck
	for e: Sim.Ent in t.ents.values(): if e.kind == "wreck": e.hopper = 9999.0; t.tick(0.05); ok(e.hopper == 0.0, "cable falls"); break
func test_finish() -> void:
	var s := sim(); s.join(1, "A"); for i in s.claims.size(): s.claims[i] = true
	var told := []; s.emit = func(k, d, _t = 0): if k in ["finale", "toast"]: told.append([k, d])
	s.spice.set_claims(s.claims); for e in Data.ERGS.size(): empty(s, e)
	run(s, 2); ok(s.level == Data.PROPHECIES.size() - 1 and s.finished, "last rank at level %d" % s.level); ok(told.filter(func(q): return q[0] == "finale").size() == 1, "milestone told once")
	# it goes on: the sand fills up, more can be taken, steps follow and the market grows
	var d0 := s.depth("plate"); var r := s.spice.reserve; s.spice.grow(1.0); empty(s, 7); run(s, 2); ok(s.spice.extracted > r * 1.15, "more than the garden once held"); ok(Data.legend(s.spice.extracted, r) >= 3 and s.depth("plate") > d0, "steps after the last rank")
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

func test_speed() -> void:
	var s := sim()
	for y in 30: for x in 50: s.fac.add("belt2", Vector2i(-60 + x, -60 + y), 0 if y % 2 == 0 else 2).item = "plate"
	for y in 10: for x in 12: s.fac.add("smelter", Vector2i(-60 + x * 3, 5 + y * 3), 0)
	for i in 8: s.spawn("enemy", Vector2(200 + i, 0), "raider").hp = 50
	run(s, 1); var t := Time.get_ticks_usec(); run(s, 10); var ms := (Time.get_ticks_usec() - t) / 100000.0; ok(ms < 45.0, "tick with 1500 belts: %.1f ms (budget 100)" % ms); print("  tick ", ms, " ms")

## The leviathan refines as it digs, is flown to the hub and back, and is lost if nobody calls the airlifter.
func test_leviathan() -> void:
	var s := sim(); s.credits = 1e7; s.level = 0; s.raid_t = 1e9; s.storm_t = 1e9; for k in Data.GIANTS.leviathan.cost: s.storage[k] = 1000
	s.join(1, "A"); s.request(1, "leviathan", []); s.request(1, "leviathan", []); var e := s.leviathan(); ok(e != null and s.credits == 1e7 - Data.GIANTS.leviathan.price, "one is bought, no more"); ok(s.count_ents("harvester") == 0, "takes no place in the fleet")
	run(s, 20); ok(e.lift == 0.0 and s.terrain.is_rock(e.pos.x, e.pos.y) and e.pos.distance_to(e.to) < 0.1, "lands on rock at %s" % e.pos); ok(s._tile(e.pos) == null, "beside the buildings")
	s.players[1].pos = s.terrain.at(e.pos + Vector2(60, 0)); s.request(1, "enter", [e.id]); ok(e.driver == 0, "nobody jumps in from far away"); s.players[1].pos = s.terrain.at(e.pos + Vector2(14, 0)); s.request(1, "enter", [e.id]); ok(e.driver == 1, "enters beside the hull")
	s.request(1, "lifter", [e.id]); ok(e.call > 0.0 and e.lift == 0.0, "the cherub needs time"); run(s, 60); ok(e.lift == 0.0 and s.spice.amount_at(e.pos) > 0.0, "flown to a field, manna %.0f" % s.spice.amount_at(e.pos))
	var x := s.spice.extracted; e.dig = true; e.quiet = 1e9; run(s, 10); var raw := s.spice.extracted - x; ok(absf(raw - Data.GIANTS.leviathan.rate * 10.0) < 20.0 and absf(e.hopper * 3.0 - raw) < 20.0, "digs %.0f, refined %.0f" % [raw, e.hopper]); ok(raw > 5.0 * 10.0 * s.harv().rate, "several times a harvester")
	s.request(1, "lifter", [e.id]); var had: int = s.storage.refined; s._cap = 5000; run(s, 70); ok(e.lift == 0.0 and s.terrain.is_rock(e.pos.x, e.pos.y) and e.hopper == 0.0 and s.storage.refined > had + 190, "brings it to the stores: %d" % (s.storage.refined - had))
	# left digging: the old serpent takes it, and nothing else is lost
	var l := sim(); l.raid_t = 1e9; l.storm_t = 1e9; var g := l.spawn("harvester", Data.erg_center(0), "leviathan"); g.maxhp = Data.GIANTS.leviathan.hp; g.hp = g.maxhp; g.dig = true; g.quiet = 5.0; run(l, 7); var worm: Sim.Ent = null
	for o in l.ents.values(): if o.sub == "old": worm = o
	ok(worm != null, "an old serpent hears it"); var c := l.credits; run(l, 90); ok(l.leviathan() == null and l.credits == c, "cast down, and only that")
	# called in time, with a dock
	var m := sim(); m.raid_t = 1e9; m.storm_t = 1e9; m.fac.add("dock", Vector2i(10, 10), 0); var h := m.spawn("harvester", Data.erg_center(0), "leviathan"); h.maxhp = Data.GIANTS.leviathan.hp; h.hp = h.maxhp; h.dig = true; h.quiet = 1.0; run(m, 6); m._call_lifter(h); ok(h.call <= Data.AIRLIFTER.near, "a dock is quicker"); run(m, 90); ok(m.leviathan() != null and h.hp == h.maxhp and m.terrain.is_rock(h.pos.x, h.pos.y), "called in time it is safe")
	# the autopilot works by itself, field to hub and back, through a save in the air
	m._cap = 100000; h.auto = true; h.state = "seek"; had = m.storage.refined; run(m, 420); ok(m.leviathan() != null and m.storage.refined > had + 1000, "autopilot brings %d" % (m.storage.refined - had))
	if m.leviathan() == null: return
	m._call_lifter(h); run(m, 25); var r := Sim.from_save(bytes_to_var(var_to_bytes(m.to_save()))); var back := r.leviathan(); ok(back != null and back.hopper == h.hopper and back.auto and back.maxhp == h.maxhp, "saved")
	var row := []; for q in m.ent_snapshot(): if q[2] == "leviathan": row = q
	ok(Wire.unpack_ents(Wire.pack_ents(1.0, [row])[0])[1][0][2] == "leviathan", "clients know what it is")
	var d := m.to_save(); for q in d.harvesters: q.resize(8)
	ok(Sim.sound(d) and Sim.from_save(d).count_ents("harvester") == 1, "a save from before still opens")

## The behemoth brings raw spice, lives through an old worm's bite, limps, mends at home and drives there by itself.
func test_behemoth() -> void:
	var d: Dictionary = Data.GIANTS.behemoth; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s._cap = 3000; var e := s.spawn("harvester", Data.erg_center(0), "behemoth"); e.maxhp = d.hp; e.hp = d.hp; e.quiet = 1e9; e.dig = true
	var x := s.spice.extracted; run(s, 10); var raw := s.spice.extracted - x; ok(absf(raw - d.rate * 10.0) < 30.0 and absf(e.hopper - raw) < 1.0, "digs %.0f and keeps it raw: %.0f" % [raw, e.hopper]); e.dig = false
	var o := s.spawn("worm", e.pos, "old"); s._bite(o); s.ents.erase(o.id); ok(s.giant("behemoth") == e and absf(e.hp / e.maxhp - (1.0 - d.bite)) < 0.01, "one bite leaves %.0f %%" % (100.0 * e.hp / e.maxhp)); ok(Sim.pace("behemoth", e.hp / e.maxhp) < d.speed * 0.95, "and it limps")
	e.pos = s._yard(d); e.hopper = 9000.0; var had: int = s.storage.get("raw_spice", 0); run(s, 60); var got: float = s.storage.raw_spice - had; ok(s.storage.raw_spice == 3000 and absf(got + e.hopper + e.dist - 9000.0) < 1.0, "stores full and no mast, nothing lost: %.0f and %.0f" % [got, e.hopper]); var c := s.credits; var left := e.hopper; s.fac.add("mast", Vector2i(60, 60), 0); run(s, 20); ok(e.hopper < 0.5 and absf(s.credits - c - left * d.bulk) < 5.0 and s.storage.raw_spice == 3000 and s.glut.get("raw_spice", 0.0) == 0.0, "with one the rest is sold abroad: %.0f for %.0f" % [left, s.credits - c]); ok(e.hp > d.hp * 0.8, "mends")
	var q := s.spawn("worm", e.pos, "old"); s._bite(q); s._bite(q); s._bite(q); ok(s.giant("behemoth") == null, "three bites are the end")
## One airlifter for both: the second call waits, a worm goes before the queue, the autopilot copes, and saves keep both.
func test_airlifter() -> void:
	var said := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s._cap = 1e6; s.join(1, "A"); s.emit = func(m, d, _p): if m == "toast": said.append(d[0])
	var two := []; for k in ["leviathan", "behemoth"]: var e := s.spawn("harvester", Data.erg_center(0) + Vector2(50.0 * two.size(), 0), k); e.maxhp = Data.GIANTS[k].hp; e.hp = e.maxhp; e.quiet = 1e9; two.append(e)
	var a: Sim.Ent = two[0]; var b: Sim.Ent = two[1]; s.request(1, "lifter", [a.id]); s.request(1, "lifter", [b.id]); ok(a.call > 0.0 and b.call == 0.0 and b.queue > 0.0 and said.any(func(t): return "busy" in t), "the second waits: %s" % [said])
	var row := []; for r in s.ent_snapshot(): if r[2] == "behemoth": row = r
	ok(row[11] > 2.5, "clients see it wait"); var both := false; for i in 90: run(s, 1); both = both or (a.lift > 0.0 or a.call > 0.0) and (b.lift > 0.0 or b.call > 0.0)
	ok(not both, "never both at once"); run(s, 60); ok(a.lift == 0.0 and b.lift == 0.0 and s.terrain.is_rock(a.pos.x, a.pos.y) and s.terrain.is_rock(b.pos.x, b.pos.y) and a.pos.distance_to(b.pos) > 30.0, "both home, %.0f m apart" % a.pos.distance_to(b.pos))
	# a third asks first, the one with a worm goes first
	a.pos = Data.erg_center(0); b.pos = a.pos + Vector2(60, 0); a.queue = 1.0; a.to = s._yard(Data.GIANTS.leviathan); b.queue = 2.0; b.to = a.to; var o := s.spawn("worm", b.pos + Vector2(300, 0), "old"); o.state = "approach"; o.tid = b.id; s._next_lift(); ok(b.call > 0.0 and a.queue > 0.0, "the one with a serpent goes first"); s.ents.erase(o.id)
	# the airlifter is taken for good: the behemoth drives home, the leviathan waits
	b.call = 0.0; a.queue = 0.0; a.call = 1e9; b.hopper = Data.GIANTS.behemoth.cap; b.auto = true; b.state = "seek"; b.pos = Data.erg_center(0); had_ = s.storage.get("raw_spice", 0); for i in 40: run(s, 10); if b.hopper < 1.0: break
	ok(b.hopper < 1.0 and s.storage.raw_spice > had_ + 10000, "drove home and unloaded %d" % (s.storage.raw_spice - had_))
	# both on autopilot for ten minutes
	a.call = 0.0; for e in two: e.auto = true; e.state = "seek"; e.queue = 0.0; e.hopper = 0.0
	var r0: int = s.storage.get("refined", 0); var w0: int = s.storage.raw_spice; run(s, 600); ok(s.giant("behemoth") != null and s.leviathan() != null and s.storage.refined > r0 + 1000 and s.storage.raw_spice > w0 + 5000, "together on autopilot: refined %d, raw %d" % [s.storage.refined - r0, s.storage.raw_spice - w0])
	var back := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(back.giants().size() == 2, "saved both")
var had_ := 0

## Somebody flies the airlifter: hook, carry, set down, and what happens when the pilot leaves.
func test_pilot() -> void:
	var said := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s._cap = 1e6; s.join(1, "A"); s.join(2, "B"); s.emit = func(m, d, _p): if m == "toast": said.append(d[0])
	s.level = 14; s.techs.behemoth = true; s.credits = 1e7; for k in Data.GIANTS.behemoth.cost: s.storage[k] = 500
	s.request(1, "behemoth", []); var g := s.giant("behemoth"); ok(g != null and s.crane() != null and s.crane().state == "away", "it brings the giant: %s" % [said]); run(s, 45); var e := s.crane(); if g == null or e == null: return
	ok(e.state == "idle" and s.terrain.is_rock(e.pos.x, e.pos.y) and e.pos.distance_to(g.pos) > 30.0, "then it stands by the shack, %.0f m from the giant" % e.pos.distance_to(g.pos))
	var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; a.pos = s.terrain.at(e.pos + Vector2(10, 0)); s.request(1, "enter", [e.id]); ok(e.driver == 1 and a.vehicle == e.id, "anybody can fly it")
	b.pos = s.terrain.at(e.pos + Vector2(10, 0)); s.request(2, "enter", [e.id]); ok(b.vehicle == 0, "one at a time"); s.request(1, "hook", [g.id]); ok(e.hopper == 0.0, "nothing to hook from here")
	s.request(2, "lifter", [g.id]); ok(g.call == 0.0 and g.queue > 0.0 and said.any(func(t): return "is flying it" in t), "who calls it is told who has it"); g.queue = 0.0
	var fly := func(to: Vector2, up: float) -> void: e.pos = to; e.y = s.terrain.height(to.x, to.y) + up; run(s, 0.2)
	fly.call(g.pos + Vector2(6, 3), 18.0); s.request(1, "hook", [g.id]); ok(int(e.hopper) == g.id and g.lift == 0.0, "hooks on, still on the ground"); run(s, Data.AIRLIFTER.hook + 0.2); ok(g.lift > 0.0, "and holds")
	var field := Data.erg_center(0); fly.call(field, 30.0); ok(g.pos.distance_to(field) < 0.1, "the giant hangs under it"); s.request(1, "drop", []); ok(int(e.hopper) == g.id, "too high to let go")
	var o := s.spawn("worm", field, "old"); var hp := g.hp; s._bite(o); s.ents.erase(o.id); ok(g.hp == hp, "a serpent cannot reach it there")
	fly.call(field, 1.0); s.request(1, "drop", []); ok(e.hopper == 0.0 and g.lift == 0.0 and g.pos.distance_to(field) < 0.1, "set down on the sand: %s" % [said.slice(-1)]); var sv := s.to_save()
	fly.call(field, 18.0); s.request(1, "hook", [g.id]); run(s, 3.0); fly.call(field + Vector2(40, 0), 40.0); s._exit(a); run(s, 0.3); ok(e.state == "away" and g.lift > 0.5, "without a pilot it takes the giant home by itself"); run(s, 60.0); ok(g.lift == 0.0 and s.terrain.is_rock(g.pos.x, g.pos.y) and e.state == "idle", "both home: %s" % e.state)
	a.pos = s.terrain.at(e.pos + Vector2(10, 0)); s.request(1, "enter", [e.id]); fly.call(field, 60.0); s._exit(a); run(s, 90.0); ok(e.state == "idle" and s.terrain.is_rock(e.pos.x, e.pos.y) and absf(e.y - s.terrain.height(e.pos.x, e.pos.y)) < 0.2, "left in the air it flies home, %.0f m to go" % e.pos.distance_to(e.to))
	var back := Sim.from_save(bytes_to_var(var_to_bytes(sv))); ok(back.crane() != null and back.crane().hopper == 0.0 and back.giants().size() == 1, "saved"); run(back, 3.0); ok(back.giant("behemoth").lift == 0.0, "and at rest when opened")

## Whatever the sim can send about vehicles and worms must be in the lists of Wire, or every client fails on every snapshot.
func test_giants_wire() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/sim/sim.gd"); var re := RegEx.create_from_string("e\\.state = \"(\\w+)\""); var states := {}; for m in re.search_all(src): states[m.get_string(1)] = true
	for k in states: ok(k in Wire.STATES, "state %s travels" % k)
	var s := sim(); var rows := 0
	for sub in Data.GIANTS.keys() + ["old", ""]:
		var e := s.spawn("worm" if sub == "old" else "harvester", Vector2(300, 40), sub); e.maxhp = 100.0; e.hp = 60.0; e.hopper = 1234.5
		for st in states: for x in [[0.0, 0.0, 0.0], [0.4, 0.0, 0.0], [0.0, 12.0, 0.0], [0.0, 0.0, 5.0]]:
			e.state = st; e.lift = x[0]; e.call = x[1]; e.queue = x[2]; var a: Array = s.ent_snapshot().filter(func(q): return q[0] == e.id)[0]; var b: Array = Wire.unpack_ents(Wire.pack_ents(1.0, [a])[0])[1][0]; rows += 1
			if b[1] != a[1] or b[2] != a[2] or b[6] != a[6] or absf(b[11] - a[11]) > 0.001 or absf(b[10] - a[10]) > 0.01: ok(false, "%s %s %s arrives as %s" % [sub, st, a, b])
	ok(rows > 100, "%d rows there and back" % rows)

## It comes down clear of walls and rooms, waits when there is no place, and bites reach what people built.
func test_leviathan_yard() -> void:
	var D: Dictionary = Data.GIANTS.leviathan
	var s := Sim.new(5); s.raid_t = 1e9; s.storm_t = 1e9; s.join(1, "A"); s.techs.leviathan = true; s.credits = 1e7; for k in Data.GIANTS.leviathan.cost: s.storage[k] = 100
	s.request(1, "leviathan", []); ok(s.leviathan() == null and s.credits == 1e7, "not without a shack, and nothing is paid: %s %s" % [s.credits, s.leviathan()])
	s.fac.add("shack", Vector2i(-2, -2), 0); s._count_buildings(); s._cap = s.hub_cap(); var a := s._yard(D); ok(a.is_finite(), "room for it at %s" % a); var t := Vector2i(floori(a.x * 0.5) + 2, floori(a.y * 0.5) + 6)
	for q in Factory.kit(t, 0): s.fac.add(q[0], q[1], q[2])
	var b := s._yard(D); ok(b.is_finite() and b != a and not s._lands(a, s._across(a), D), "a room there moves it to %s" % b)
	s.fac.add("airfield", Vector2i(-24, -3), 0); s.players[1].pos = s.terrain.at(Vector2(-42, 4)); s.request(1, "leviathan", []); var e := s.leviathan(); ok(e != null, "bought"); if e == null: return
	run(s, 6); t = Vector2i(floori(e.to.x * 0.5), floori(e.to.y * 0.5)); var first := e.to; s.fac.add("wall", t, 0); run(s, 50); ok(e.lift == 0.0 and e.pos.distance_to(first) > 5.0 and s._lands(e.pos, s._across(e.pos), D, true, e), "a wall built meanwhile: it lands elsewhere")
	# no place at all: it stays where it is and says so
	var said := []; s.emit = func(m, d, _p): if m == "toast": said.append(d[0])
	e.pos = Data.erg_center(0); for y in range(-70, 71, 4): for x in range(-70, 71, 4): var v := Vector2i(x, y); if s.fac.at(v) == null and s.fac.piece(v, 0) == null: s.fac.add("floor", v, 0)
	s._call_lifter(e); ok(e.call == 0.0 and said.any(func(q): return "cannot land" in q), "says there is no place: %s" % [said])
	# a wall near the bite is hurt like any building
	var w := s.fac.add("wall", Vector2i(200, 200), 0); var hp := w.hp; var o := s.spawn("worm", w.center() + Vector2(11, 0), "old"); s._bite(o); ok(w.hp < hp, "an old serpent breaks walls further out"); var n := NativeWorms.new(); n.setup(s.terrain.nat)
	for i in 60: n.begin(); n.step(1, "circle", i / 60.0, Vector2(300, 300), 0.0, 2.0, 1.0 / 60.0)
	var r: Array = n.rings(); ok(absf(r[0].basis.x.length() / 1.75 - 2.0) < 0.1 and r[0].origin.distance_to(r[1].origin) > 9.0, "and is drawn twice the size")

## Whatever people do one after the other, legs and body start from where they were, and come to rest on the ground.
func test_people_moves() -> void:
	# name: [seconds, wanted speed, action, tool] at a time, sharpest change of speed allowed for hips, knees, ankles and head in metres a second within one frame
	var plans := {
		leap = [2.4, func(t): return [7.2, 13 if t > 0.8 and t < 1.5 else 0, 0, 6.8 if t > 0.8 and t < 0.82 else 0.0], 13.0], jump = [2.2, func(t): return [0.0, 13 if t > 0.8 and t < 1.5 else 0, 0, 6.8 if t > 0.8 and t < 0.82 else 0.0], 11.0],
		drop_dead = [2.2, func(t): return [7.2 if t < 0.8 else 0.0, 11 if t > 0.8 else 0, 1, 0.0], 9.0], fall_back = [2.2, func(t): return [0.0, 11 if t > 0.8 else 0, 1, 0.0], 9.0], get_up = [3.4, func(t): return [0.0, 11 if t > 0.4 and t < 2.0 else 0, 1, 0.0], 9.0], sift = [4.4, func(t): return [0.0, 8 if t > 0.4 and t < 3.2 else 0, 2, 0.0], 5.0], turn_back = [3.0, func(t): return [7.2 if t < 1.0 else -7.2, 0, 0, 0.0], 32.0]}
	for k: String in plans:
		for uneven in [false, true]:
			var f := NativeFigures.new(); f.setup(1); var id := f.spawn(0, 1.0); var p := Vector3(5, 0, 5); var v := Vector3.ZERO; var yaw := 0.0; var t := 0.0; var i := 0; var last := []; var speed := []; var worst := 0.0; var where := ""; var deep := 0.0; var up := 0.0
			while t < plans[k][0]:
				var dt: float = [0.008, 0.028, 0.011, 0.017, 0.040, 0.009][i % 6] if uneven else 1.0 / 60.0; i += 1; var a: Array = plans[k][1].call(t); t += dt; var hv := lerpf(v.z, -a[0], 1.0 - exp(-dt * 11.0)); if a[1] == 11: hv = 0.0
				v = Vector3(0, a[3] if a[3] > 0.0 else v.y - 19.0 * dt, hv); p += v * dt; if p.y < 0.0: p.y = 0.0; v.y = 0.0
				yaw = lerp_angle(yaw, 0.0 if a[0] >= 0.0 else PI, 1.0 - exp(-dt * 20.0)); f.put(id, p, yaw, yaw, 0 if a[1] == 13 and p.y <= 0.0 else a[1], absf(hv), 0.0, a[2], 0.0, 0.0); f.update(dt, p, 100.0, [], 1)
				var now := []; for j in [0, 7, 11, 14, 15, 2]: now.append(f.joint(id, j).origin)
				if i > 12:
					for j in 6: var u: Vector3 = (now[j] - last[j]) / dt; if (u - speed[j]).length() > worst: worst = (u - speed[j]).length(); where = "joint %d at %.2f s" % [[0, 7, 11, 14, 15, 2][j], t]
				speed = range(6).map(func(j): return (now[j] - last[j]) / dt if last else Vector3.ZERO); last = now
				if p.y <= 0.0: for j in [14, 15]: for s: Vector3 in [Vector3(0, -0.1, -0.13), Vector3(0, -0.1, 0.09)]: deep = minf(deep, (f.joint(id, j) * s).y)
			for j in [14, 15]: up = maxf(up, (f.joint(id, j) * Vector3(0, -0.1, 0)).y)
			ok(worst < plans[k][2] * (1.5 if uneven else 1.0), "%s%s: %s changes speed by %.1f m/s in one frame" % [k, " uneven" if uneven else "", where, worst]); ok(deep > -0.09, "%s: a foot %.2f m deep" % [k, -deep]); ok(up < 0.02 or a_dead(k) or v.length() > 1.0, "%s: ends %.2f m above the ground" % [k, up])
func a_dead(k: String) -> bool: return k in ["drop_dead", "fall_back"]
## Guard, slow blade and everything else at any frame rate, with leaps across the map and numbers that are not numbers: every joint stays a joint, near its body.
func test_people_fuzz() -> void:
	seed(4); var broken := ""; var far := 0.0
	for n_ in 4:
		var f := NativeFigures.new(); f.setup(1); var id := f.spawn(n_ % 3, 1.0); var p := Vector3.ZERO; var v := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var act := 0; var left := 0.0; var tool := 1; var eyes := n_ % 2 == 0
		for i in 1800:
			var dt: float = [1.0 / 60, 1.0 / 144, 1.0 / 20, randf() * 0.1, 0.0004, 0.25][randi() % 6]; left -= dt; var nan := randf() < 0.002
			if left <= 0.0: act = [6, 6, 10, 5, 4, 0, 6, 9, 7, 3, 13, 11, 8, 15, 16, 17, 18, 12, 14, 19, 20, 21, 22][randi() % 23]; left = randf() * (0.8 if act != 6 else 2.0) + 0.02; tool = 1 if act in [4, 5, 6, 10] else randi() % 6
			if randf() < 0.01: eyes = not eyes
			if randf() < 0.002 and not nan: p += Vector3(randf() * 9.0, randf(), 3)
			v = v.lerp(Vector3(randf_range(-9, 9), randf_range(-3, 3) if act == 13 else 0.0, randf_range(-9, 9)), 0.1); p += v * minf(dt, 0.05); yaw = wrapf(yaw + randf_range(-1, 1) * (0.1 if randf() < 0.9 else 3.0), -PI, PI); pitch = clampf(pitch + randf_range(-0.2, 0.2), -1.45, 1.3)
			f.eyes(id, eyes, yaw, pitch); f.put(id, p if not nan else Vector3(NAN, 0, 0), yaw if not nan else NAN, yaw + randf_range(-3, 3), act, v.length(), pitch, tool, 0.0, 0.0); f.update(dt, p, 100.0, [], 1)
			for j in 16:
				var x: Transform3D = f.joint(id, j)
				if not x.is_finite() or j != 3 and absf(x.basis.determinant() - 1.0) > 0.02: broken = "joint %d in action %d, step %d of %d" % [j, act, i, n_]
				elif not nan and j != 3: far = maxf(far, x.origin.distance_to(p + Vector3.UP))
	ok(broken == "", "a pose fell apart: " + broken); ok(far < 2.0, "a joint is %.2f m from the body" % far)
## Friends on a shoulder, through the air and down a stream: where the body lies, that it turns over, and who still takes steps.
func test_poses() -> void:
	const CARRY := 19; const CARRIED := 20; const TUMBLE := 21; const FLOAT := 22   # as in figures.gd, which does not compile without the game around it
	var f := NativeFigures.new(); f.setup(8); var ids := {}; for a in [CARRY, CARRIED, TUMBLE, FLOAT]: ids[a] = f.spawn(0, 1.0)
	var yaw := 0.7; var ahead := Vector3(-sin(yaw), 0, -cos(yaw)); var at := {}; for a in ids: at[a] = Vector3(a * 3.0, 0.0, 0.0)
	var steps := {}; var over := false; var under := false; var sane := true; var hips := 0.0; var turned := 0.0; var last := Basis.IDENTITY
	for i in 100:
		if i >= 40: for a in ids: at[a] += ahead * 3.0 * 0.016
		for a in ids: f.put(ids[a], at[a], yaw, yaw, a, 3.0 if i >= 40 and a == CARRY else 0.0, 0.0, 0, 0.0, 0.0)
		f.update(0.016, Vector3.ZERO, 200.0, [], 8); var l := f.landed(); for k in range(0, l.size(), 7): steps[int(l[k])] = steps.get(int(l[k]), 0) + 1
		for a in ids: for j in 16: sane = sane and f.joint(ids[a], j).is_finite()
		if i >= 39: hips = maxf(hips, f.joint(ids[CARRIED], 0).origin.distance_to(at[CARRIED]))
		if i < 62: var up: float = f.joint(ids[TUMBLE], 2).origin.y - f.joint(ids[TUMBLE], 0).origin.y; over = over or up > 0.3; under = under or up < -0.3
	ok(sane, "no number is lost"); ok(hips < 0.10, "over a shoulder the hips lie on it: %.3f m off" % hips); ok(over and under, "head over heels within a second")
	var hd: Vector3 = f.joint(ids[FLOAT], 2).origin - at[FLOAT]; ok(absf(hd.y) < 0.25 and hd.dot(-ahead) > 0.5, "on the back, feet ahead: %s" % hd)
	hd = f.joint(ids[CARRIED], 2).origin - at[CARRIED]; ok(hd.y < -0.05 and hd.dot(ahead) > 0.2, "the head hangs down on the far side: %s" % hd)
	ok(steps.get(ids[CARRY], 0) >= 3 and steps.size() == 1, "only who carries takes steps: %s" % [steps])
	# kicking shows, and dies away
	var rest := f.joint(ids[CARRIED], 7).basis; f.restart(ids[CARRIED])
	for i in 60:
		for a in ids: f.put(ids[a], at[a], yaw, yaw, a, 0.0, 0.0, 0, 0.0, 0.0)
		f.update(0.016, Vector3.ZERO, 200.0, [], 8); last = f.joint(ids[CARRIED], 7).basis; turned = maxf(turned, rest.get_rotation_quaternion().angle_to(last.get_rotation_quaternion()))
	ok(turned > 0.4, "a kick is seen: %.2f" % turned); ok(rest.get_rotation_quaternion().angle_to(last.get_rotation_quaternion()) < 0.25, "and is over")
	# down on the feet again: the knees take it, nobody sinks
	var low := 9.0
	for i in 60:
		f.put(ids[TUMBLE], at[TUMBLE], yaw, yaw, 0, 0.0, 0.0, 0, 0.0, 0.0); f.update(0.016, Vector3.ZERO, 200.0, [], 8); for j in [14, 15]: low = minf(low, f.joint(ids[TUMBLE], j).origin.y) if i > 20 else low
	ok(low > 0.02 and f.joint(ids[TUMBLE], 2).origin.y > 1.3, "on their feet again: %.2f" % low)
## On a ladder hands and feet take turns as far as they rise, rest when they rest, and nobody takes steps.
func test_climb_pose() -> void:
	const CLIMB := 25; var f := NativeFigures.new(); f.setup(4); var id := f.spawn(0, 1.0); var y := 0.0; var gap := [9.0, -9.0]; var rest := 0.0; var sane := true; var landed := 0
	for i in 260:
		if i < 160: y += 3.2 * 0.016
		f.put(id, Vector3(0, y, 0), 0.0, 0.0, CLIMB, 0.0, 0.0, 0, 0.0, 0.0); f.update(0.016, Vector3.ZERO, 200.0, [], 4); landed += f.landed().size(); if i < 30: continue
		var by: float = f.joint(id, 14).origin.y - f.joint(id, 15).origin.y; for j in 16: sane = sane and f.joint(id, j).is_finite()
		if i < 160: gap = [minf(gap[0], by), maxf(gap[1], by)]
		elif i == 210: rest = by
		elif i > 210: sane = sane and absf(by - rest) < 0.02
	ok(sane and landed == 0, "still when they rest, no steps: %d" % landed); ok(gap[0] < -0.15 and gap[1] > 0.15, "one foot, then the other: %s" % [gap])
## A crowd told to do the same thing at the same moment does not move as one.
func test_crowd() -> void:
	var f := NativeFigures.new(); f.setup(12); var ids := []; for i in 12: ids.append(f.spawn(1, 1.0))
	var z := 0.0; var down := {}; var spread := 0.0
	for q in 300:
		z -= 6.5 * minf(1.0, q / 15.0) / 60.0; for i in 12: f.put(ids[i], Vector3(i * 2.0, 0, z), 0.0, 0.0, 0, 6.5, 0.0, 1, 0.0, 0.0)
		f.update(1.0 / 60, Vector3(12, 0, z), 200.0, [], 12); var a := f.landed(); for i in range(0, a.size(), 7): if q > 180: down[q] = down.get(q, 0) + 1
		if q > 180: var lo := 9.0; var hi := -9.0; for i in ids: var s: float = f.joint(i, 14).origin.z - z; lo = minf(lo, s); hi = maxf(hi, s); spread = maxf(spread, hi - lo) if hi > lo else spread
	ok(down.values().max() <= 6, "%d of 12 set a foot down in the same frame" % down.values().max()); ok(spread > 0.7, "legs are spread over the stride: %.2f m" % spread)

## The body of a worm through everything it does: no ring spins round, folds or jumps, the picture does not depend on the frame rate, and the tail goes under before it is taken away.
func _crawl(fps: float) -> Dictionary:
	var ter := Sim.new(5).terrain; var n := NativeWorms.new(); n.setup(ter.nat); var yaw := 0.3; var pos := Data.erg_center(0) + Vector2(sin(yaw), cos(yaw)) * 60.0; var r := {spin = 0.0, fold = 0.0, jump = 0.0, marks = []}; var was := []; var vel := []
	for q in [["approach", 4, 15.0, 0.0], ["emerge", 5, 0.0, 0.0], ["circle", 12, 9.0, 0.32], ["ride", 6, 21.0, 0.0], ["leave", 26, 12.0, 0.0]]:
		for i in int(q[1] * fps):
			var dt := 1.0 / fps; yaw += q[3] * dt * 0.5; pos += Vector2(-sin(yaw), -cos(yaw)) * float(q[2]) * dt; yaw += q[3] * dt * 0.5; n.begin(); n.step(1, q[0], (i + 1) * dt, pos, yaw, 1.0, dt); var l: Array = n.rings(); var v := []
			for k in l.size():
				var x: Transform3D = l[k]; var o: Transform3D = was[k] if was else x; v.append((x.origin - o.origin) * fps); if x.origin.y < ter.height(x.origin.x, x.origin.z) - 5.0 or not was: continue
				r.spin = maxf(r.spin, x.basis.y.normalized().angle_to(o.basis.y.normalized()) * fps); if vel and (q[0] != "leave" or i < 6 * fps): r.jump = maxf(r.jump, v[k].distance_to(vel[k]))
				if k > 0: r.fold = maxf(r.fold, rad_to_deg(x.basis.z.normalized().angle_to((l[k - 1] as Transform3D).basis.z.normalized())))
			vel = v if was else []; was = l; if i % int(fps) == 0 and q[0] != "leave": r.marks.append_array([l[0].origin, l[12].origin])
	r.under = n.under(1); return r
func test_worm_crawl() -> void:
	var a := _crawl(60.0); var b := _crawl(20.0); var off := 0.0; for i in a.marks.size(): off = maxf(off, a.marks[i].distance_to(b.marks[i]))
	ok(a.spin < 6.0, "no ring spins round, %.1f rad/s" % a.spin); ok(a.fold < 45.0, "no fold, %.0f degrees between two rings" % a.fold); ok(a.jump < 5.0, "no jump, %.1f m/s from one frame to the next" % a.jump)
	ok(off < 2.5, "the same at 20 and 60 pictures a second, %.2f m apart" % off); ok(a.under and b.under, "the tail is under at the end")
	var s := Sim.new(5); var n := NativeWorms.new(); n.setup(s.terrain.nat); var c := Data.erg_center(0); n.begin(); n.step(1, "circle", 1.0, c, 0.0, 1.0, 0.016); var from := s.terrain.at(c + Vector2(9, 14)); n.grab(1, from); var last := from; var far := 0.0
	for i in 61: var p := n.climb(1, from, i / 60.0); far = maxf(far, p.distance_to(last)); last = p
	ok(far < 0.8 and last.distance_to(n.seat(1)) < 0.05, "climbs on without a jump, %.2f m at most, and ends on the seat" % far)

## A full serpent: one ring swells and nothing else changes, struck from inside it writhes and comes to rest. Beside its twin, which is left alone.
func test_worm_full() -> void:
	var land := Terrain.new(7); var c := Data.erg_center(0); var a := NativeWorms.new(); var b := NativeWorms.new(); for n in [a, b]: n.setup(land.nat)
	var at := {t = 0.0, pos = c, yaw = 0.3}; var move := func() -> void: at.t += 1.0 / 60; at.yaw += 0.2 / 60; at.pos += Vector2(-sin(at.yaw), -cos(at.yaw)) * 9.0 / 60; for n in [a, b]: n.begin(); n.step(1, "circle", at.t, at.pos, at.yaw, 1.0, 1.0 / 60)
	for i in 180: move.call()
	a.bulge(1, 1.0, 11.0); move.call(); var apart := 0.0; var r: Array = a.rings(); var q: Array = b.rings(); var wide := func(k: int) -> float: return r[k].basis.x.length() / q[k].basis.x.length()
	for k in range(1, r.size()): apart = maxf(apart, absf(r[k].origin.distance_to(r[k - 1].origin) / q[k].origin.distance_to(q[k - 1].origin) - 1.0))
	ok(absf(wide.call(11) - 1.45) < 0.03, "the ring with them in it is %.2f times as wide" % wide.call(11)); ok(absf(wide.call(0) - 1.0) < 0.02 and absf(wide.call(23) - 1.0) < 0.02, "neck and tail are as ever"); ok(apart < 0.03, "no ring comes nearer to the next, %.3f" % apart); ok(r[11].origin.y > q[11].origin.y + 0.5, "and it lies on the ground, not in it")
	var x: Transform3D = a.belly(1); ok(x.origin.distance_to(r[11].origin) < 0.01 and -x.basis.z.dot(-r[11].basis.z.normalized()) > 0.9 and x.basis.y == Vector3.UP, "the belly is there, level, and looks where it goes")
	a.bulge(1, 0.0, 11.0); a.writhe(1); var far := 0.0; var late := 0.0; var jump := 0.0; var was := 0.0
	for i in 240:
		move.call(); r = a.rings(); q = b.rings(); var off: Vector3 = r[11].origin - q[11].origin; var side: float = off.dot(q[11].basis.x.normalized()); jump = maxf(jump, absf(side - was)); was = side; ok(r.all(func(m): return m.is_finite()), "a number"); if i < 30: far = maxf(far, absf(side))
		if i > 180: late = maxf(late, off.length())
		if i == 60: a.writhe(1)
	ok(far > 0.5, "it writhes, %.2f m to the side" % far); ok(late < 0.05, "and rests, %.3f m" % late); ok(jump < 0.25, "never by a jerk, %.2f m in a frame" % jump)
	a.bulge(9, 1.0, 11.0); a.writhe(9); ok(a.belly(9) == Transform3D.IDENTITY and not a.known(9), "nobody knows that one")

## Goods on conveyors glide: none jumps, stops on a free line or goes much faster than its belt, round corners, at any frame rate, though the server tells only five times a second.
## Water answers whoever stands or strikes in it, carries that downstream, comes to rest, and never blows up.
## Land withers a piece at a time as it would at once, and only the fields on it are planted again.
func test_wither() -> void:
	var game := Sim.new(5); var two := []; for i in 2: var g := NativeGarden.new(); g.setup(game.terrain.nat, 5, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.planted(Vector3i(0, 40, 40)); g.planted(Vector3i(0, -40, 40)); two.append(g)
	var land := NativeLand.new(); ok(not two[0].follow(land) and two[0].life_at(Vector2(324, 324)) == 1.0, "a garden is full of life until the host has said what is left"); land.setup(game.terrain.nat, 5); var burn := func(heat: PackedFloat32Array) -> void: land.settle(game.spice.nat, game.fac.nat, 0.4, heat)
	burn.call(PackedFloat32Array([324.0, 324.0, 40.0, 0.8])); var said := [false, false]
	for turn in 12:
		said[0] = two[0].follow(land, 0.05) or said[0]; for i in 8: said[1] = two[1].follow(land, 0.05, i, 8) or said[1]
	var off := 0.0; for i in 400: var q := Vector2.from_angle(i * 2.4) * i * 2.2; off = maxf(off, absf(two[0].life_at(q) - two[1].life_at(q)))
	ok(off == 0.0 and said[0] and said[1], "in eight pieces the same land is left, off by %.4f" % off); ok(two[1].life_at(Vector2(324, 324)) < 0.6, "smoke takes its life, %.2f left" % two[1].life_at(Vector2(324, 324)))
	two[1].follow(land, 0.0); ok(two[1].stale(PackedFloat32Array([8.0])).is_empty(), "nothing is planted again where nothing changes"); two[1].follow(land, 0.5); var L: Array = two[1].stale(PackedFloat32Array([8.0])); ok(Vector3i(0, 40, 40) in L, "the field under the smoke is, %s" % [L])
	two[1].follow(land); off = 0.0; for i in 400: var q := Vector2.from_angle(i * 2.4) * i * 2.2; off = maxf(off, absf(land.at(q) - two[1].life_at(q)))
	ok(off < 0.001, "in the end it is the land, off by %.4f" % off)
## The map by which the graphics card plants grass.
func test_grass_map() -> void:
	var game := Sim.new(5); var g := NativeGarden.new(); g.setup(game.terrain.nat, 5, PackedFloat32Array([100.0, 100.0, 12.0]), PackedFloat32Array(), 0.075); g.build(PackedInt32Array([-3, -3, 2])); var paths := NativeTraffic.new(); g.room(paths, 0, 1); var a := g.room_bytes()
	var at := func(b: PackedByteArray, x: float, z: float) -> int: return b[floori(z / 2.0 + 512.0) * 1024 + floori(x / 2.0 + 512.0)]
	ok(a.size() == 1024 * 1024 and at.call(a, 20.0, 20.0) == 255 and at.call(a, -5.0, -5.0) == 0 and at.call(a, -1.0, -5.0) > 0 and at.call(a, 100.0, 95.0) == 0, "grass on open land, none under a building or in a place kept clear")
	var bare := 0; for x in range(-899, 900, 60): for z in range(-899, 900, 60): if game.terrain.is_rock(x, z) and at.call(a, x, z) > 0 and game.terrain.nat.normal(x, z).y < 0.9: bare += 1
	ok(bare == 0, "none on steep rock, %d" % bare); g.rebuild(PackedInt32Array([-3, -3, 2, 0, 5, 5, 1, 1])); a = g.room_bytes(); ok(at.call(a, -5.0, -5.0) == 255 and at.call(a, 11.0, 11.0) == 0, "it follows what is built and taken away at once")
	for i in 60: paths.scuff(21.0, 21.0, 3.0, 0.2)
	for i in 64: g.room(paths, i, 64)
	ok(at.call(g.room_bytes(), 21.0, 21.0) < 60, "and thins out where many walk, %d" % at.call(g.room_bytes(), 21.0, 21.0))
func test_ground_detail() -> void:
	var n := NativeChunks.new(); var tall := PackedFloat32Array(); tall.resize(256); tall[0] = 60.0; n.setup(tall, 16); var at := Vector3(-960, 0, -960); var shape := {}
	var take := func(cam: Vector3) -> int:
		var a: PackedInt32Array = n.look(cam, 1.0, 900.0); for i in range(0, a.size(), 3): shape[a[i]] = [a[i + 1], a[i + 2]]
		return a.size() / 3
	ok(take.call(at) == 256 and shape[0] == [0, 1] and shape[255] == [3, 0], "all of them are chosen at first: near ones whole, far ones plain and out of sight"); ok(take.call(at) == 0, "standing still changes nothing")
	take.call(at + Vector3(300, 0, 0)); ok(shape[0][0] == 1 and shape[16 * 2 + 5][0] == 2, "further away they get plainer"); take.call(at + Vector3(220, 0, 0)); ok(shape[0][0] == 0 and shape[4 * 16][0] == 2, "a cliff keeps its outline longer than flat land, %s %s" % [shape[0], shape[64]])
func test_water() -> void:
	var land := Terrain.of(7); var g := NativeGarden.new(); g.setup(land.nat, 7, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.flow_bytes(); var v := NativeBeltView.new(); v.setup(PackedInt32Array([0]), PackedColorArray([Color.WHITE]), 1)
	var o := Vector3(401, 60, 401); for i in range(-9, 10): v.place(i + 20, PackedFloat32Array([o.x + i * 2.0, o.y, o.z, -1, 0, 0, 1, 0, 0, 2.0, 0.0]))
	var n := NativeWater.new(); var go := func(sec: float, at: Vector3, bodies: Callable, hz := 60.0) -> void: for k in int(sec * hz): n.step(1.0 / hz, at, bodies.call(k / hz), land.nat, g, v, false); n.picture()
	var none := func(_t): return PackedFloat32Array()
	var top := o.y - 0.0575
	go.call(0.1, o, none); ok(n.busy() == 0, "calm water is worked on"); ok(n.deep(o).x > 0.1 and n.deep(o + Vector3(0, 0, 0.9)).x == 0.0, "the banks are not where they should be")
	go.call(3.0, o, func(_t): return PackedFloat32Array([1, o.x, top - 0.05, o.z, 0.12])); var up := n.look(o - Vector3(0.06, 0, 0)); if n.look(o - Vector3(0.18, 0, 0)).x > up.x: up = n.look(o - Vector3(0.18, 0, 0))
	var down := n.look(o + Vector3(0.5, 0, 0))
	ok(up.x > 0.01, "water does not heap up before a leg: %.3f m" % up.x); ok(down.y < -0.4, "no lee behind a leg: %.2f m/s" % down.y); ok(n.look(o + Vector3(3, 0, 0)).length() > 0.02 and n.look(o - Vector3(6, 0, 0)).length() < 0.02, "a wake runs downstream, not up")
	go.call(9.0, o, none); ok(n.busy() == 0, "the stream does not come to rest: %d blocks" % n.busy())
	# in a river: rings run out all round, and any frame rate or madness is survived
	var at := Vector3.INF; for i in 40000:
		var q := Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0; var room := true; for m in 6: var e := q + Vector2.from_angle(m) * 4.0; if absf(g.level - 0.7 - land.height(e.x, e.y)) > 0.35: room = false; break
		if room: at = Vector3(q.x, g.level, q.y); break
	ok(at != Vector3.INF, "no river to wade in"); if at == Vector3.INF: return
	var far := [0.0]; var hold := func(t): return PackedFloat32Array([2, at.x, at.y + 0.5 - minf(t * 2.0, 0.7), at.z, 0.3])
	n.step(0.0, at, PackedFloat32Array(), land.nat, g, v, true)
	for hz in [24.0, 60.0, 144.0]: go.call(1.4, at, hold, hz); var c := n.look(at + Vector3(1.4, 0, 0.6)); far.append(absf(c.x)); ok(absf(c.x) + absf(c.y) > 0.002, "no ring 1.5 m from a body at %d pictures a second" % hz); go.call(6.0, at, none)
	seed(5); var worst := 0.0; var t0 := Time.get_ticks_usec(); var many := func(t): var a := PackedFloat32Array(); for i in 60: a.append_array([i, at.x + sin(t * (3 + i % 7) + i) * 9.0, at.y + sin(t * 9.0 + i) * 0.4, at.z + cos(t * (2 + i % 5) + i * 2) * 9.0, 0.1]); return a
	go.call(4.0, at, many); var ms := (Time.get_ticks_usec() - t0) / 240000.0
	for i in 2000: var c := n.look(at + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))); worst = maxf(worst, maxf(absf(c.x), maxf(absf(c.y), absf(c.z)) * 0.05)); if not c.is_finite(): worst = 99.0
	ok(worst < 0.5, "wild water: %.2f" % worst); go.call(14.0, at, none); ok(n.busy() < 6, "the river does not come to rest: %d blocks" % n.busy()); print("  water with 60 limbs in it %.2f ms a frame" % ms)
func test_trunks() -> void:
	var land := Terrain.of(7); var g := NativeGarden.new(); g.setup(land.nat, 7, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.flow_bytes()
	g.stand(PackedVector3Array([Vector3(10, 0, 0.4), Vector3(30, 5, 0.3)])); var p := Vector2(8, 0.05)
	for i in 140: p = g.round(p + Vector2(0.06, 0), 0.3); ok(p.distance_to(Vector2(10, 0)) > 0.699, "somebody stands in a trunk"); if p.x > 11.5: break
	ok(p.x > 11.5, "nobody gets past a tree by walking on"); ok(g.round(Vector2(10, 0), 0.3).distance_to(Vector2(10, 0)) > 0.69, "stuck inside a trunk")
	var wet := 0; for i in 60: var at := Vector2(i * 30 - 900, (i * 37) % 400 - 200); var s := g.shore(at, 44.0); if s.z < 9000.0: wet += 1; ok(land.height(s.x, s.y) < g.level and s.z < 70.0, "the brook is heard where no water is")
	ok(wet > 0, "no water within hearing anywhere")
func test_belt_view() -> void:
	for q in [["belt1", 60], ["belt2", 20], ["belt3", 60]]:
		var s := sim(); s.raid_t = 1e9; for k in s.storage: s.storage[k] = 500000
		var o := Vector2i(300, 300); var p := s.fac.add("port", o, 0); p.filter = "plate"; var L := []; var D := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
		for i in range(1, 9): L.append([o + Vector2i(i, 0), 0])
		for i in 8: L.append([o + Vector2i(9, i), 1])
		for i in 8: L.append([o + Vector2i(9 - i, 8), 2])
		s.fac.add("seller", o + Vector2i(-2, 7), 0); var v := NativeBeltView.new(); var shapes := PackedInt32Array([0]); var tints := PackedColorArray([Color.WHITE]); for k in Data.ITEMS: shapes.append(0); tints.append(Color.WHITE)
		v.setup(shapes, tints, 1); var speed: float = Data.BUILDINGS[q[0]].speed; var was_dir := 0
		for e in L: var b := s.fac.add(q[0], e[0], e[1]); var c := b.center(); var a: Vector3 = -D[was_dir]; var d: Vector3 = D[e[1]]; was_dir = e[1]; v.place(b.id, PackedFloat32Array([c.x, 1.0, c.y, a.x, 0.0, a.z, d.x, 0.0, d.z, speed * 10.0, 0.0]))
		v.order(s.fac.nat.belt_ids()); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.instance_count = 256; var rids: Array[RID] = [mm.get_rid()]
		var dt: float = 1.0 / q[1]; var acc := 0.0; var told := 0.0; var was := {}; var seen := 0; var fast := 0.0; var slow := 0
		for f in 16 * int(q[1]):
			acc += dt; told += dt; while acc >= Data.TICK - 1e-6: acc -= Data.TICK; s.tick()
			if told >= 0.2 - 1e-6: told -= 0.2; v.snapshot(s.belt_snapshot())
			v.draw(dt, Vector3(610, 1, 610), 500.0, rids, 256); var at := v.things(); var now := {}
			for i in range(0, at.size(), 4): now[at[i]] = Vector3(at[i + 1], 0, at[i + 3])
			if f > 8 * int(q[1]): for k in now: if was.has(k): seen += 1; var g: float = now[k].distance_to(was[k]) / dt / (speed * 20.0); fast = maxf(fast, g); slow += int(g < 0.2)
			was = now
		ok(seen > 500 and fast < 1.7, "%s at %d fps: never faster than %.2f times its belt (%d seen)" % [q[0], q[1], fast, seen]); ok(slow < seen * 0.01, "%s at %d fps: stood still in %d of %d" % [q[0], q[1], slow, seen])
		if q[0] == "belt1":   # somebody stands in the stream: goods go round them, not through them
			var land := Terrain.of(7); var g := NativeGarden.new(); g.setup(land.nat, 7, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.flow_bytes(); var n := NativeWater.new(); v.float_on(n)
			var c := Vector2(o + Vector2i(5, 8)) * 2.0 + Vector2.ONE; var leg := Vector3(c.x, 0.9, c.y); var near := 9.0; var past := 0
			for f in 1200:
				acc += dt; told += dt; while acc >= Data.TICK - 1e-6: acc -= Data.TICK; s.tick()
				if told >= 0.2 - 1e-6: told -= 0.2; v.snapshot(s.belt_snapshot())
				n.step(dt, leg, PackedFloat32Array([1, leg.x, leg.y, leg.z, 0.12]) if f > 200 else PackedFloat32Array(), land.nat, g, v, f == 0); v.draw(dt, Vector3(610, 1, 610), 500.0, rids, 256)
				if f < 400: continue
				var buf := RenderingServer.multimesh_get_buffer(rids[0]); for e in range(0, buf.size(), 16): var m := Vector2(buf[e + 3] - leg.x, buf[e + 11] - leg.z).length(); if m > 0.0 and absf(buf[e + 3]) > 1.0: near = minf(near, m); past += int(m < 0.8)
			ok(past > 20 and near > 0.3, "goods float through a leg: %.2f m, %d near" % [near, past])

## A full stream on which single tiles are slowed. at: second -> [[tile, factor], ...], tile -1: the whole stream rests with 0.0 and goes on with 1.0. late: how long after it happened the view is told. Nothing may vanish or come out of nowhere on the way.
func _slowed(kind: String, fps: int, at: Dictionary, late := 0.0) -> Dictionary:
	var s := sim(); s.raid_t = 1e9; var o := Vector2i(300, 300); var c0 := s.fac.add("crate", o - Vector2i(1, 0), 0); c0.inv = {plate = 100000}; var L := []; for i in range(1, 25): L.append(s.fac.add(kind, o + Vector2i(i, 0), 0))
	var d := s.fac.add("crate", o + Vector2i(25, 0), 0); var v := NativeBeltView.new(); var tints := PackedColorArray([Color.WHITE]); for k in Data.ITEMS: tints.append(Color.WHITE)
	var shapes := PackedInt32Array(); shapes.resize(tints.size()); v.setup(shapes, tints, 1); for b in L: var c: Vector2 = b.center(); v.place(b.id, PackedFloat32Array([c.x, 1.0, c.y, -1, 0.0, 0, 1, 0.0, 0, float(b.def.speed) * 10.0, 0.0]))
	v.order(s.fac.nat.belt_ids()); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.instance_count = 256; var rids: Array[RID] = [mm.get_rid()]
	var r := {passed = 0, popped = 0, gone = 0, fast = 0.0, back = 0, seen = 0}; var dt := 1.0 / fps; var acc := 0.0; var told := 0.0; var was := {}; var x1: float = L[2].center().x; var x2: float = L[21].center().x; var todo := at.keys(); var word := []; var hush := []; var got := 0
	for f in 50 * fps:
		var now_ := f * dt; if todo and now_ >= todo[0]: for q in at[todo.pop_front()]:
			if q[0] < 0:   # everything rests, or works on
				hush.append([now_ + maxf(late, 0.1), q[1] <= 0.0])
				if q[1] > 0.0: s.parts.sabbath._end(false)
				else: s.parts.sabbath.begin()
				continue
			s.fac.hinder(L[q[0]].id, "test", q[1]); word.append([now_ + late, L[q[0]].id, q[1]])
		while hush and now_ >= hush[0][0]: v.hush(hush.pop_front()[1])
		while word and now_ >= word[0][0]: var q: Array = word.pop_front(); if v.has_method("slow"): v.slow(q[1], q[2])
		acc += dt; told += dt; while acc >= Data.TICK - 1e-6: acc -= Data.TICK; s.tick()
		if told >= 0.2 - 1e-6: told -= 0.2; v.snapshot(s.belt_snapshot())
		v.draw(dt, Vector3(620, 1, 600), 500.0, rids, 256); var a := v.things(); var now := {}; for i in range(0, a.size(), 4): now[a[i]] = a[i + 1]
		if f == 10 * fps: got = d.inv.get("plate", 0)
		if f > 10 * fps:
			for k in now:
				if was.has(k): r.seen += 1; r.fast = maxf(r.fast, (now[k] - was[k]) / dt / (float(Data.BUILDINGS[kind].speed) * 20.0)); r.back += int(now[k] < was[k] - 0.01)
				elif now[k] > x1 and now[k] < x2: r.popped += 1
			for k in was: r.gone += int(not now.has(k) and was[k] > x1 and was[k] < x2)
		was = now
	r.passed = d.inv.get("plate", 0) - got; return r
func test_belt_view_slowed() -> void:
	var often := {}; for i in 16: often[5.0 + i * 2.7] = [[12, 0.5 if i % 2 == 0 else 1.0]]
	var stands := {}; for i in 8: stands[5.0 + i * 5.3] = [[12, 0.0 if i % 2 == 0 else 1.0]]
	var rests := {15.0: [[-1, 0.0]], 18.0: [[12, 0.5]], 20.0: [[-1, 1.0]], 25.0: [[-1, 0.0]], 28.0: [[12, 1.0]], 30.0: [[-1, 1.0]], 34.0: [[12, 0.5], [-1, 0.0]], 38.0: [[12, 1.0], [-1, 1.0]], 42.0: [[12, 0.5]], 43.0: [[-1, 0.0]], 45.0: [[-1, 1.0]]}   # thorns are cut and grow on the seventh day
	# Everything on a full stream looks alike: when one tile stops dead and the report comes before the word, two things at most are mistaken each time. Send such a word early
	for q in [["belt1", 60, {1.0: [[12, 0.5]]}], ["belt2", 60, {1.0: [[12, 0.5]]}], ["belt3", 60, {1.0: [[12, 0.5]]}], ["belt3", 24, {1.0: [[12, 0.5]]}], ["belt3", 60, {1.0: [[12, 0.5], [13, 0.5]]}], ["belt3", 60, {1.0: [[4, 0.5], [12, 0.5], [18, 0.5]]}],
			["belt3", 60, often], ["belt1", 60, often], ["belt3", 60, often, 0.15], ["belt3", 60, stands], ["belt3", 60, stands, 0.15], ["belt1", 60, stands], ["belt3", 60, rests], ["belt1", 60, rests], ["belt3", 60, rests, 0.15], ["belt2", 60, rests, 0.3]]:
		var r := _slowed(q[0], q[1], q[2], q[3] if q.size() > 3 else 0.0); var what := "%s at %d fps, %s%s: " % [q[0], q[1], "often" if q[2] == often else "stands" if q[2] == stands else "rests" if q[2] == rests else str(q[2].values()), ", told late" if q.size() > 3 else ""]
		print("  ", what, r); ok(r.seen > 5000 and r.passed > 20, what + "goods pass"); var lost := 8 if q[2] == stands and q.size() > 3 else 0; ok(r.gone <= lost and r.popped == 0, what + "%d vanished, %d out of nowhere" % [r.gone, r.popped]); ok(r.back == 0 and r.fast < 1.7, what + "%.2f times as fast, %d backwards" % [r.fast, r.back])

## Friends among the houses make raids rarer, as the market window says, but never by more than half, and a friend comes less often than a stranger. Whoever decides nothing is never raided.
func test_raid_pace() -> void:
	var n := []; var who := [0, 0]
	for standing in [0.0, 40.0, 100.0]:
		var s := sim(); s.level = 6; var came := 0; s.rep = [standing, standing, standing, standing]
		for i in 40 * 3600:
			if i % 180 == 0: s.parts.wrath.anger(i / 180 % 4, 10.0)   # as busy as a crew that never rests
			s._raid_second()
			if s.raid: came += 1; s.raid = {}
		n.append(came)
	ok(n[0] >= 50 and n[0] <= 72, "strangers: %d raids in 40 hours" % n[0]); ok(absf(n[1] / float(n[0]) - 0.5) < 0.08, "standing 40: %d" % n[1]); ok(absf(n[2] / float(n[0]) - 0.5) < 0.08, "all friends: %d" % n[2])
	var idle := sim(); idle.level = 6; for i in 40 * 3600: idle._raid_second()
	ok(idle.raid.is_empty(), "nobody comes to whoever does nothing")
	var t := sim(); t.level = 6; t.rep = [80.0, 0.0, 0.0, 0.0]
	for i in 400: t.start_raid(); who[int(t.raid.house == 0)] += 1; t.raid = {}
	ok(who[1] < 20, "a friend came %d times in 400" % who[1]); t.rep[0] = -40.0; ok(t.parts.wrath.grudge(0) > 1.0, "an offended house comes sooner")

# ---------------------------------------------------------------- wrath
## A quiet world of that rank in which only wrath sends anybody, and as many people at home. [sim, what it said]
func calm_(n := 1, level := 5, covenant := "") -> Array:
	var s := under(covenant); s.raid_t = 0.0; s.worm_cd = 1e9; s.level = level; s.raids_won = 1; s.parts.wrath.parties = 1; var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in range(1, n): s.join(i + 1, char(65 + i))
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(p.peer * 2, 24))
	return [s, said]
func cross_(said: Array) -> Array: return told_(said, "toast").filter(func(q): return q[1][1] == "bad").map(func(q): return q[1][0])
## A harvester that somebody steers and digs with in the middle of a field.
func digger_(s: Sim, field := 0, peer := 1) -> Sim.Ent:
	var h := s.spawn("harvester", SpiceField.center(s.spice.seek(Data.erg_center(field), []))); h.maxhp = 600.0; h.hp = 600.0; h.driver = peer; h.dig = true; s.players[peer].vehicle = h.id; s.players[peer].pos = s.terrain.at(h.pos); return h
## Digs until a party stands around them.
func ambush_(s: Sim, h: Sim.Ent) -> Dictionary:
	var w: Wrath = s.parts.wrath; for i in 900: if h.chain == 0: h.dig = true; s.players[h.driver].hp = 100.0; s.tick()
	return w.bands.get(h.chain, {})
func fell_(s: Sim, id: int) -> void: for e: Sim.Ent in s.parts.wrath.of_band(id): s.hurt_enemy(e, 1e9, 1)

func test_wrath_decisions() -> void:
	var W := Data.WRATH; var q := calm_(); var s: Sim = q[0]; var w: Wrath = s.parts.wrath
	for i in Data.ERGS.size(): ok(w.house_at(Data.erg_center(i)) == i % 4, "field %d" % i)
	ok(w.house_at(Data.erg_center(1) * 1.4) in range(4) and w.house_at(Vector2.ZERO) in range(4), "and between them")
	var did := func(what: String, house: int, n: float) -> void: ok(range(4).all(func(i): return absf(w.full_of[i] - (n if i == house else 0.0)) < 0.01), "%s: %s" % [what, w.full_of]); w.full_of = [0.0, 0.0, 0.0, 0.0]; w.grown = [0.0, 0.0, 0.0, 0.0]; w._ask = [{}, {}, {}, {}]
	# a load by hand, however often they stop and go on
	s.claims.fill(true); s.spice.set_claims(s.claims)
	for field in [0, 1]:
		var h := digger_(s, field); run(s, 2.0); h.dig = false; run(s, 1.0); h.dig = true; run(s, 2.0); ok(h.hopper > 1.0, "digs"); did.call("a load", field, W.dig)
		h.pos = Vector2(-10, 30); h.dig = false; h.wroth = false; h.pos = SpiceField.center(s.spice.seek(Data.erg_center(field), [])); h.dig = true; run(s, 0.5); did.call("the next load", field, W.dig); s.ents.erase(h.id); s.players[1].vehicle = 0; s.players[1].pos = s.terrain.at(Vector2(0, 24))
	# a giant, once for where it stands
	var g := s.spawn("harvester", SpiceField.center(s.spice.seek(Data.erg_center(2), [])), "leviathan"); g.maxhp = 1e4; g.hp = 1e4; g.quiet = 1e9; g.dig = true; run(s, 4.0); did.call("a giant", 2, W.giant); run(s, 2.0); did.call("which stays", 2, 0.0); s.ents.erase(g.id)
	# what autopilots bring home: a crowd of them no more than two in a minute
	var a := s.spawn("harvester", Vector2(0, 40)); a.auto = true; a.dug = Data.erg_center(1); w.brought(a); did.call("a load by itself", 1, W.load); for i in 9: w.brought(a)
	did.call("many", 1, W.load); for i in 60: w.second()
	for i in 9: w.brought(a)
	did.call("a minute later", 1, W.load * 2.0); s.ents.erase(a.id)
	s.credits = 1e9; s.level = 16; s.claims.fill(false); s.request(1, "charter", [2]); did.call("a charter", 2, W.charter); s.request(1, "charter", [2]); did.call("signed twice", 2, 0.0); s.level = 5
	# a lost harvester, however often the cable is let go
	run(s, 1.0); var lost: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "wreck" and e.home == 1)[0]; var t := s.spawn("harvester", lost.pos + Vector2(12, 0)); t.maxhp = 600.0; t.hp = 600.0; s.players[1].pos = s.terrain.at(lost.pos + Vector2(4, 0))
	s.request(1, "tow", [lost.id]); did.call("a lost one", w.house_at(lost.pos), W.wreck); s.request(1, "tow", [lost.id]); s.request(1, "tow", [lost.id]); did.call("hooked again", 0, 0.0)
	# bargains
	for i in 4: w.filled(i); did.call("the rival of %d" % i, [2, 3, 0, 1][i], W.filled); w.failed(i); did.call("a word broken", i, W.failed); w.stronghold(i, Vector2.ZERO); did.call("a stronghold", i, W.stronghold)
	s.contracts = [{house = 1, item = "plate", n = 5, pay = 5.0, left = 0.5, on = true}, {house = 2, item = "plate", n = 5, pay = 5.0, left = 0.5, on = false}]; s._contracts_second(); did.call("time ran out", 1, W.failed * 1.1)   # by now it is offended
	w.full_of[3] = 40.0; w.grown[3] = 5.0; s.request(1, "gift", [3]); ok(absf(w.full_of[3] - 15.0) < 0.01 and w.grown[3] == -20.0, "a gift soothes: %s %s" % [w.full_of, w.grown]); s.request(1, "gift", [3]); ok(w.full_of[3] == 0.0 and w.grown[3] == -W.gift, "to nothing at the most")
	# friends feel half of it, never less, whoever was offended more
	w.take({}); s.rep = [40.0, 100.0, 0.0, -40.0]; for i in 4: w.anger(i, 10.0)
	ok(w.full_of == [5.0, 5.0, 10.0, 15.0], "standing: %s" % [w.full_of])
## Nobody comes to whoever decides nothing, whatever was done before.
func test_wrath_idle() -> void:
	var q := calm_(2); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; for i in 4: w.anger(i, 60.0)
	s.players[2].pos = s.terrain.at(Data.erg_center(0)); var none := true
	for i in 3600: run(s, 1.0); s.players[2].hp = 100.0; none = none and s.raid.is_empty() and w.bands.is_empty() and s.count_ents("enemy") == 0
	ok(none, "an hour of peace"); ok(w.full_of == [60.0, 60.0, 60.0, 60.0], "and nothing is forgotten: %s" % [w.full_of])
## Whoever digs without a rest, by hand and with a full wrath, still has their breaks.
func test_wrath_pace() -> void:
	var q := calm_(2); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s, 1); var came := []; var raids := []; var most := 0; var names := {}
	for i in 5400:
		h.hopper = 0.0; h.wroth = false; h.dig = true; h.hp = 600.0; for p: Sim.P in s.players.values(): p.hp = 100.0; p.water = 100.0
		if i % 3 == 0: w.anger(1, 3.0)
		run(s, 1.0); most = maxi(most, s.count_ents("enemy"))
		for id: int in w.bands: if not names.has(id): names[id] = true; if w.bands[id].kind == "party": came.append(s.time)
		if s.raid and (raids.is_empty() or s.time - raids[-1] > 700.0): raids.append(s.time)
		for id: int in w.bands.keys(): if w.of_band(id).size() and i % 60 == 0: fell_(s, id)
	ok(came.size() >= 6, "parties: %d" % came.size()); ok(range(1, came.size()).all(func(i): return came[i] - came[i - 1] >= Data.WRATH.rest - 1.0), "five minutes between them: %s" % [came])
	ok(raids.size() in [2, 3], "raids: %s" % [raids]); ok(range(1, raids.size()).all(func(i): return raids[i] - raids[i - 1] >= Data.WRATH.raid_rest - 1.0), "half an hour between them"); ok(most <= Data.WRATH.awake, "%d awake at once" % most)
	# before rank 3 nobody raids, but parties come, and the first of all is a small one
	q = calm_(1, 1); s = q[0]; w = s.parts.wrath; w.parties = 0; s.raids_won = 0; for i in 90: w.anger(0, 10.0); w.due()
	ok(w.full_of[0] < w.full() and w.coming < 0, "short of a raid: %s" % [w.full_of]); w.full_of[0] = 0.0; w.grown[0] = 0.0; h = digger_(s); var b := ambush_(s, h); ok(b.get("house", -1) == 0 and w.of_band(h.chain).map(func(e): return e.sub) == ["raider", "raider"], "two come: %s" % [w.of_band(h.chain).map(func(e): return e.sub)])
	# rank 3 is a decision as well
	q = calm_(1, 3); s = q[0]; w = s.parts.wrath; w.anger(2, 20.0); w.grown_up(); var t := 0; while s.raid.is_empty() and t < 400: run(s, 1.0); t += 1
	ok(t in range(238, 244) and s.raid.house == 2, "the first raid after %d s" % t); ok(w.full_of == [0.0, 0.0, 0.0, 0.0] and s.raid_t > 1790.0, "which has it out of its system")
## It stands, digs no more and is not hurt. Felling them frees it, waiting costs the load.
func test_wrath_chains() -> void:
	for level in [1, 5, 12]:
		var q := calm_(1, level); var s: Sim = q[0]; var said: Array = q[1]; var w: Wrath = s.parts.wrath; var h := digger_(s); var t0 := s.time; var b := ambush_(s, h); var id := h.chain
		ok(id != 0 and b.kind == "party" and b.house == 0, "rank %d: chained after %.0f s" % [level, s.time - t0]); if id == 0: continue
		ok(cross_(said).filter(func(x): return "saw thy harvester dig" in x) == ["The House of Hiddekel saw thy harvester dig"], "said once, and why: %s" % [cross_(said)]); ok(told_(said, "toast").all(func(x): return x[1][1] != "raid"), "no headline")
		var had := h.hopper; var at := h.pos; for i in 200: h.pos += Vector2(0.5, 0); h.dig = true; s.players[1].hp = 100.0; s.tick()
		ok(h.pos.distance_to(at) < 0.01 and h.hopper == had and h.hp == 600.0, "held: %s, %.1f, %.0f" % [h.pos - at, h.hopper - had, h.hp]); ok(w.state().chains[0][0] == h.id and w.state().chains[0][1] in range(140, 175), "told: %s" % [w.state()])
		h.pos = Vector2(0, 20); s.tick(); ok(h.chain == id and h.pos == at, "though its driver believes to be at home")
		var pay := s.credits; fell_(s, id); pay = s.credits - pay; s.tick(); ok(h.chain == 0 and not w.bands.has(id), "free"); h.dig = true; run(s, 1.0); ok(h.hopper > had, "digs on"); ok(pay > 0.0 and s.raids_won == 1, "no salvage, but %.0f" % pay)
		# this time nobody comes to help
		w.party_t = 0.0; w.grown[0] = 99.0; w._ask[0] = {what = "dig", id = h.id}; b = ambush_(s, h); id = h.chain; ok(id != 0, "chained again"); had = h.hopper; var left := 0
		while h.chain and left < 300: s.players[1].hp = 100.0; run(s, 1.0); left += 1
		ok(left in range(100, 182) and had > 0.0 and h.hopper == 0.0 and s.ents.has(h.id) and h.hp == 600.0, "after %d s they have %.0f, and it stands there unhurt" % [left, had]); ok(cross_(said).any(func(x): return "manna and went their way" in x), "said")
		h.dig = false; s.players[1].vehicle = 0; h.driver = 0; s.players[1].pos = s.terrain.at(Vector2(0, 24)); run(s, 130.0); ok(w.bands.is_empty() and s.count_ents("enemy") == 0, "and they go: %s" % [w.bands])
## Who runs before they are there is not caught, and at home nobody is followed.
func test_wrath_escape() -> void:
	var q := calm_(); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s); for i in 700: if w.bands.values().all(func(b): return b.state == "gather"): h.dig = true; s.tick()
	ok(s.count_ents("enemy") >= 2, "they are there"); var least := INF; for e: Sim.Ent in w.of_band(w.bands.keys()[0]): least = minf(least, e.pos.distance_to(h.pos))
	ok(least > 90.0 and least < 145.0, "from %.0f m off" % least); h.dig = false; var home := true
	for i in 3000: h.pos = h.pos.move_toward(Vector2(0, 30), 0.95) if h.pos.length() > 60.0 else h.pos; s.players[1].pos = s.terrain.at(h.pos); s.tick(); home = home and s.ents.values().all(func(e): return e.kind != "enemy" or e.pos.length() > 100.0)
	ok(h.chain == 0 and w.bands.is_empty(), "outrun: %s" % [w.bands]); ok(home and s.ruins.is_empty(), "no party comes to a base")
	# an autopilot runs for the rock
	q = calm_(); s = q[0]; w = s.parts.wrath; h = s.spawn("harvester", SpiceField.center(s.spice.seek(Data.erg_center(0), []))); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.state = "seek"; w.muster("party", 0, h.pos + Vector2(30, 0), 2.0, {only = "raider"}); w.bands[w.bands.keys()[0]].merge({state = "go", t = 0.0, after = h.id, from = h.pos + Vector2(30, 0), lie = false, idle = 0.0}, true)
	run(s, 1.0); ok(h.state == "away", "runs: " + h.state); run(s, 30.0); ok(h.chain == 0, "and is not caught")
## An autopilot leaves the pad with a crumb that found no room, and the load counts all the same. Nobody looks for a player whom `notarget` hides.
func test_wrath_crumb() -> void:
	for left in [0.0, 0.7, 30.0]:
		var s: Sim = calm_()[0]; var w: Wrath = s.parts.wrath; var h := s.spawn("harvester", Vector2(0, 24)); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.dug = Data.erg_center(2); h.state = "unload"; h.cd = 8.0; h.hopper = left; s._harvester(h, Data.TICK); var n: float = w.full_of[2]
		ok((h.state == "seek") == (left <= 1.0), "%.1f: %s" % [left, h.state]); ok((n > 0.0) == (left == 0.7), "%.1f: %.2f" % [left, n])
	var t: Sim = calm_()[0]; var at := Data.erg_center(1); t.players[1].pos = t.terrain.at(at); ok(t.parts.wrath._crew(at) == t.players[1], "seen"); t.parts.dev.unseen[1] = true; ok(t.parts.wrath._crew(at) == null, "not seen")
## A lost harvester is ambushed on its way, not where it lies.
func test_wrath_wreck() -> void:
	var q := calm_(); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var said: Array = q[1]; run(s, 2.0); var lost: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "wreck" and e.home == 0)[0]; var from := lost.pos
	var h := s.spawn("harvester", from.move_toward(Vector2.ZERO, 12.0)); h.maxhp = 600.0; h.hp = 600.0; s.players[1].pos = s.terrain.at(from + Vector2(4, 0)); s.request(1, "tow", [lost.id]); h.driver = 1; s.players[1].vehicle = h.id; run(s, 5.0)
	ok(cross_(said).any(func(x): return x.ends_with("lieth in wait for what thou drawest")), "they know: %s" % [cross_(said)]); var t := 0
	while h.chain == 0 and s.wrecks[0] and t < 3000: h.pos = h.pos.move_toward(Vector2.ZERO, 0.6); s.players[1].hp = 100.0; s.players[1].pos = s.terrain.at(h.pos); s.tick(); t += 1
	ok(h.chain != 0, "caught"); ok(lost.pos.length() < from.length() - 25.0 and lost.pos.length() > Data.PLATEAU_R, "on the way: %.0f of %.0f m" % [lost.pos.length(), from.length()]); if h.chain: fell_(s, h.chain); run(s, 0.3)
	while s.wrecks[0] and t < 9000: h.pos = h.pos.move_toward(Vector2(0, 10), 0.6); s.players[1].hp = 100.0; s.players[1].pos = s.terrain.at(h.pos); s.tick(); t += 1
	ok(s.wrecks[0].is_empty(), "and home with it")
## A band is counted, and sent home, by itself.
func test_wrath_bands() -> void:
	var q := calm_(1, 5); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; s.players[1].pos = s.terrain.at(Vector2(700, 700)); s.start_raid(1); s.raid.t = 0.5; run(s, 1.1); var r: int = s.raid.band; var n := w.of_band(r).size()
	ok(n > 2 and s.raid.n == 0 or s.raid.n == n, "a raid of %d" % n); ok(absf(w.of_band(r)[0].pos.length() - 215.0) < 35.0, "from where they always came")
	var post := Vector2(0, 700); var id := w.muster("hold", 3, post, 3.0, {only = "raider", spread = 4.0, leash = 25.0}); ok(w.of_band(id).size() == 3, "three hold a place"); run(s, 1.0); ok(s.raid.n == w.of_band(r).size(), "the raid counts its own: %d" % s.raid.n)
	fell_(s, r); run(s, 1.1); ok(s.raid.is_empty() and s.raids_won == 2, "a raid is over without them"); ok(w.of_band(id).size() == 3, "who stay")
	# the other way round, and time running out
	s.start_raid(1); s.raid.t = 0.5; run(s, 1.1); r = s.raid.band; n = w.of_band(r).size(); fell_(s, id); run(s, 1.0); ok(not s.raid.is_empty() and w.of_band(r).size() == n, "their end does not end the raid"); id = w.muster("hold", 3, post, 2.0, {only = "raider"}); s.raid.t = 0.5; run(s, 1.1); ok(s.raid.is_empty() and w.of_band(r).is_empty() and w.of_band(id).size() == 2, "a raid that goes takes only its own")
	# as many as the messages hold
	w.muster("hold", 0, Vector2(300, 700), 500.0, {only = "raider"}); ok(s.count_ents("enemy") == Data.WRATH.awake, "cut: %d" % s.count_ents("enemy")); ok(w.muster("hold", 0, post, 5.0) == 0, "and no more")
	s.start_raid(2); s.raid.t = 0.5; run(s, 3.0); ok(s.raid.state == "warn", "a raid waits for room"); w.drop(id); run(s, 1.1); ok(s.raid.state == "fight", "and comes")
## A post: they see who comes near it, go back when nobody is there, and never follow farther than the leash.
func test_wrath_leash() -> void:
	var q := calm_(1, 5); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var p: Sim.P = s.players[1]; var post: Vector2 = s.terrain.deeps[0]; var id := w.muster("hold", 0, post, 1.0, {only = "raider", spread = 0.0, leash = 25.0}); var e: Sim.Ent = w.of_band(id)[0]
	p.pos = s.terrain.at(post + Vector2(40, 0)); run(s, 5.0); ok(e.pos.distance_to(post) < 0.5, "not beyond the leash"); p.pos = s.terrain.at(post + Vector2(15, 0)); run(s, 1.5); ok(e.pos.distance_to(post) > 2.0, "comes"); var far := 0.0
	for i in 200: p.hp = 100.0; p.pos = s.terrain.at(p.p2().move_toward(post + Vector2(90, 0), 0.5)); s.tick(); far = maxf(far, e.pos.distance_to(post))
	ok(far < 26.0, "%.1f m" % far); run(s, 10.0); ok(e.pos.distance_to(post) < 2.0, "back at its post: %.1f" % e.pos.distance_to(post))
## The second wave is for friends who are at home.
func test_wrath_wave() -> void:
	for q in [[1, 1], [3, 0], [3, 1], [3, 2], [3, 3]]:   # how many play, how many of them are at home
		var c := calm_(q[0], 6); var s: Sim = c[0]; var said: Array = c[1]; var w: Wrath = s.parts.wrath; for p: Sim.P in s.players.values(): if p.peer > q[1]: p.pos = s.terrain.at(Vector2(700, 700))
		s.start_raid(0); s.raid.t = 0.5; run(s, 1.1); var first := w.of_band(s.raid.band).size(); var cost: float = w.of_band(s.raid.band).reduce(func(n, e): return n + Data.ENEMIES[e.sub].cost, 0.0); var most := first; var budget: float = s.raid.budget
		for e in w.of_band(s.raid.band): e.maxhp = 1e9; e.hp = 1e9
		var fresh := {}; for i in 500: s.tick(); for e in w.of_band(s.raid.band): e.hp = e.maxhp; if e.maxhp < 1e9 and not fresh.has(e.id): fresh[e.id] = Data.ENEMIES[e.sub].cost; for p: Sim.P in s.players.values(): p.hp = 100.0
		var more: float = fresh.values().reduce(func(a, b): return a + b, 0.0); var due: float = budget * 0.35 * maxi(0, q[1] - 1); most += fresh.size()
		ok(absf(more - due) < 6.5 and (more > 0.0) == (due > 0.0), "%d of %d at home: %.1f behind %.1f, %.1f due" % [q[1], q[0], more, cost, due]); ok(cross_(said).any(func(x): return "another band" in x) == (due > 0.0), "said"); ok(s.raid.budget == budget, "the salvage stays")
## The day of rest, the darkness, the flood and Swords into plowshares: nobody comes, and nobody grows angrier.
func test_wrath_calm() -> void:
	var q := calm_(1, 5, "swords"); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s); for i in 4: w.anger(i, 500.0)
	run(s, 60.0); ok(w.full_of.max() == 0.0 and w.bands.is_empty() and h.hopper > 1.0, "swords: %s" % [w.full_of])
	for what in ["rest", "darkness", "flood"]:
		q = calm_(1, 5); s = q[0]; w = s.parts.wrath; h = digger_(s); w.anger(0, 100.0); w._ask[0] = {what = "dig", id = h.id}; h.wroth = true; run(s, 60.0); ok(s.count_ents("enemy") > 0, what + ": they are here"); w.party_t = 50.0; var was := w.full_of.duplicate()
		match what:
			"rest": s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 60.0
			"darkness": s.parts.plagues.begin("darkness")
			"flood": s.finished = true; s.level = Data.PROPHECIES.size() - 1; s.parts.flood.phase = 1
		w.tick(0.1); if what != "darkness": ok(s.count_ents("enemy") == 0 and h.chain == 0, what + ": gone")
		for i in 30: w.second(); w.anger(0, 50.0); s._raid_second()
		ok(w.full_of == was and w.party_t == 50.0 and s.raid.is_empty(), "%s: all stands still, %s %.0f" % [what, w.full_of, w.party_t])
func test_wrath_save() -> void:
	var q := calm_(1, 5); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s); ok(ambush_(s, h) != {}, "chained"); w.full_of = [12.5, 0.0, 99.0, 3.0]; w.grown = [-5.0, 0.0, 7.0, 3.0]; w.party_t = 200.0; w.coming = 2; w.towed = [0, 3]; s.raid_t = 44.0
	var t := again_(s); var u: Wrath = t.parts.wrath; ok(u.full_of == w.full_of and u.grown == w.grown and u.party_t == 200.0 and u.coming == 2 and u.towed == [0, 3] and u.parties == w.parties and t.raid_t == 44.0, "kept: %s" % [u.keep()])
	ok(u.bands.is_empty() and t.count_ents("enemy") == 0, "nobody hangs about"); var held: Sim.Ent = t.ents.values().filter(func(e): return e.kind == "harvester")[0]; held.driver = 1; held.dig = true; run(t, 1.0); ok(held.chain == 0 and held.hopper > h.hopper, "and no chains")
	var d: Dictionary = s.to_save(); for bad in [{}, {w = "x", grown = 3, rest = "y", coming = [], parties = null, towed = 5, came = "z"}, {w = [1.0], grown = [NAN, INF, "a", null], rest = -INF, coming = 99, parties = -4, towed = ["a", -1, 77, 2], came = NAN}, {w = [-5.0, NAN, "a", 1e30], rest = 1e30, coming = -9}]:
		u.take(bad); ok(u.full_of.all(func(x): return x is float and is_finite(x) and x >= 0.0) and u.grown.all(func(x): return x is float and is_finite(x)) and u.party_t >= 0.0 and u.party_t <= Data.WRATH.rest and u.coming in range(-1, 4) and u.parties >= 0 and u.towed in [[], [2]], "%s: %s" % [bad, u.keep()]); run(t, 1.0)
	ok(Sim.sound(d), "sound"); d.raid_t = 2900.0; d.parts.erase("wrath"); t = Sim.from_save(bytes_to_var(var_to_bytes(d))); run(t, 2.0); ok(t.parts.wrath.full_of == [0.0, 0.0, 0.0, 0.0] and t.raid.is_empty(), "a world from before")

## Nobody digs for hours and meets nobody: two raiders come for a load of somebody who has no rank yet, and a raid that is sent before rank 3 is a small one.
func test_first_raid() -> void:
	var q := calm_(1, 0); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; w.parties = 0; s.raids_won = 0; var h := digger_(s); ambush_(s, h)
	ok(s.level < 3 and h.chain != 0 and s.time < 120.0 and w.of_band(h.chain).size() == 2, "without a rank: %d of them after %.0f s" % [w.of_band(h.chain).size(), s.time]); fell_(s, h.chain); run(s, 0.2); s.level = 0; s.start_raid(0); s.raid.t = 0.5; run(s, 1.1); var n := w.of_band(s.raid.band).size(); ok(n == 2, "a raid of %d" % n)
	ok(Data.raid_size(0) > 1.0 and Data.raid_size(1) < Data.raid_size(2) and Data.raid_size(3) == 3.0, "they grow with your rank")

## A pen nobody has fed yet holds no worm. A hungry one warns first, and a save does not forget which it is.
func test_pen() -> void:
	var said := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.join(1, "A"); s.techs.worm_pens = true; s.emit = func(m, d, _p): if m == "toast": said.append(d[0])
	var b := s.fac.add("worm_pen", Vector2i(60, 60), 0); s._built(b); ok(b.idle < -9e4, "new pen: %.0f" % b.idle); s.fac.nat.set_mstate(b.id, PackedFloat32Array([0, 0, 0, -5000.0, 0])); run(s, 5); ok(s.fac.all.has(b.id) and said.is_empty(), "an empty pen stays: %s" % [said])
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.fac.all[b.id].idle < -4000.0, "a save knows that nobody lives there: %.0f" % t.fac.all[b.id].idle)
	var warned := 0; for i in range(170, 440): s.fac.nat.set_mstate(b.id, PackedFloat32Array([0, 0, 0, float(i), 0])); s._second(); warned = said.filter(func(x): return "no feed" in x).size(); if not s.fac.all.has(b.id): break
	ok(warned == 1, "warned %d times" % warned); ok(not s.fac.all.has(b.id), "and out it comes")
func test_hum() -> void:
	var said := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.join(1, "A"); s.techs.shield = true; s.emit = func(m, d, _p): if m == "toast": said.append(d[0])
	var p: Sim.P = s.players[1]; p.shield = true; p.pos = s.terrain.at(Vector2(4, 4)); for i in 3: s._hum(p)
	ok(said.is_empty(), "quiet on rock"); p.pos = s.terrain.at(Data.erg_center(0)); for i in 3: s._hum(p)
	ok(said.size() == 1, "says it once off the rock: %s" % [said]); p.shield = false; s._hum(p); p.shield = true; s._hum(p); ok(said.size() == 2, "and again when it is switched on there")

# ---------------------------------------------------------------- stations: learning, vehicles and gear need their place
func base_sim(trusting := false) -> Sim:
	var s := Sim.new(5); s.trust = trusting; s.join(1, "Ada"); s.raid_t = 1e9; s.storm_t = 1e9; s.level = 14; s.credits = 1e9; for k in Data.ITEMS: s.storage[k] = 5000
	s.players[1].pos = s.terrain.at(Vector2(0, 8)); s.request(1, "build", ["shack", Vector2i(-2, -2), 0]); return s
func test_stations() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var said := []; s.emit = func(m, d, _t = 0): if m == "toast": said.append(d[0])
	s.request(1, "research", ["harvester"]); ok(s.techs.is_empty() and "Build a scriptorium" in said[-1], "nothing is learned without a station: %s" % [said])
	s.request(1, "build", ["study", Vector2i(4, -1), 1]); var st: Factory.B = s.fac.at(Vector2i(4, -1)); ok(st != null and st.type == "study", "it stands"); if st == null: return
	p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 6.5)); s.request(1, "research", ["harvester"]); ok(s.techs.is_empty() and "7 m away" in said[-1] or "6 m away" in said[-1], "half a metre too far: %s" % said[-1])
	p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 5.5)); var had: float = s.credits; s.request(1, "research", ["harvester"]); ok(s.techs.has("harvester") and s.credits < had, "learned at the station"); ok(st.id in s.active_ids(), "and it is seen working"); run(s, 8); ok(not st.id in s.active_ids(), "for a while")
	s.trust = true; p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 25.0)); s.request(1, "research", ["refining"]); ok(s.techs.has("refining"), "with a slow line there is a margin"); p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 27.0)); s.request(1, "research", ["orbital"]); ok(not s.techs.has("orbital"), "but it ends"); s.trust = false
	# raiders leave it alone, taking it down gives everything back, it works without power and more than one may stand
	s.hurt_building(st, 1e9); ok(s.fac.all.has(st.id), "raiders and serpents cannot break it"); had = s.storage.plate; s.request(1, "remove", [st.id]); ok(s.storage.plate == had + Data.BUILDINGS.study.cost.plate, "full refund"); ok(s.fac.station("study", p.p2()) == null, "gone")
	p.pos = s.terrain.at(Vector2(0, 8)); for q in [Vector2i(4, -1), Vector2i(8, -1)]: s.request(1, "build", ["study", q, 0])
	ok(s.fac.count.study == 2 and s.fac.station("study", Vector2(18, -2)).pos.x == 8, "two of them, the closer one counts")
	s.join(2, "Bo"); s.players[2].pos = s.terrain.at(Vector2(10, 4)); s.players[1].pos = s.terrain.at(Vector2(10, 4)); s.request(2, "research", ["orbital"]); ok(said[-1] == "Bo learned Tower of Babel", "a crew hears who it was: %s" % said[-1])
	# an outpost far beyond the plateau
	var far := Vector2i(9999, 0)
	for i in 4000: var q := Vector2i.ZERO + Vector2i(Vector2.from_angle(i * 2.4) * (80.0 + i * 0.09)); if s.fac.can_place("study", q) == "": far = q; break
	ok(far.x < 9999, "stands on rock outside the landing plateau, too"); ok(s.fac.can_place("study", Vector2i(Data.erg_center(0) * 0.5)) == "Needs solid rock", "but not off the rock")
	# two people press Learn at the same time
	var n: int = s.storage.gear; s.request(1, "research", ["thumpers"]); s.request(2, "research", ["thumpers"]); ok(s.storage.gear == n - Data.tech_items("thumpers", 0).gear, "paid once")
func test_garage() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var said := []; s.emit = func(m, d, _t = 0): if m == "toast": said.append(d[0])
	s.request(1, "build", ["garage", Vector2i(6, 6), 1]); ok(s.fac.count.get("garage", 0) == 0, "first the research"); s.techs.harvester = true
	s.request(1, "build", ["mast", Vector2i(-6, -6), 0]); s.request(1, "harvester", []); ok(s.count_ents("harvester") == 0, "the mast alone sells none")
	var g: Factory.B = null
	for r in 4: for i in 200: if g == null: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 2.0); if s.fac.can_place("garage", q, r) == "" and s._lane((Vector2(q) + Vector2(3, 3)) * 2.0, Vector2(Factory.DIRS[r]), 28): g = s.fac.add("garage", q, r)
	ok(g != null, "room for a garage and its lane"); if g == null: return
	var f := Vector2(Factory.DIRS[g.rot]); p.pos = s.terrain.at(g.center() + f * 9.0); s.request(1, "harvester", []); var h: Sim.Ent = null; for e in s.ents.values(): if e.kind == "harvester": h = e
	ok(h != null and h.state == "out" and Factory.gap(g, h.pos) == 0.0, "it starts inside"); if h == null: return
	ok(absf(angle_difference(h.yaw, atan2(-f.x, -f.y))) < 0.01 and g.id in s.active_ids(), "looks out, and the gate opens"); s.request(1, "enter", [h.id]); ok(p.vehicle == 0, "nobody climbs in behind the gate"); s.techs.autopilot = true; s.request(1, "auto", [h.id]); ok(not h.auto, "nor sends it off")
	var sv := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var o: Sim.Ent = sv.ents[h.id]; ok(Factory.gap(sv.fac.all[g.id], o.pos) > 3.0, "saved on its way, it stands outside")
	run(s, 1.4); ok(Factory.gap(g, h.pos) == 0.0, "waits for the gate"); var side := 0.0; for i in 120: s.tick(); side = maxf(side, absf((h.pos - g.center()).cross(f)))
	ok(h.state == "idle" and side < 0.1 and (h.pos - g.center()).dot(f) > 14.0, "rolls straight out: %s, %.1f m, %.2f aside" % [h.state, (h.pos - g.center()).dot(f), side]); ok(s.terrain.is_rock(h.pos.x, h.pos.y), "and stands on rock")
	p.pos = s.terrain.at(h.pos); s.request(1, "enter", [h.id]); ok(p.vehicle == h.id and Vector2(p.steer.x, p.steer.z) == h.pos, "now you can drive it, and others see it where it stands"); s.request(1, "exit", [])
	p.pos = s.terrain.at(g.center() + f * 9.0); for i in 4: s.request(1, "harvester", []); run(s, 9)
	var hs := s.ents.values().filter(func(e): return e.kind == "harvester"); ok(hs.size() == 5, "five of them"); var least := 1e9
	for a in hs: ok(a.state != "out" and Factory.gap(g, a.pos) > 0.0 and s.fac.at(Factory.tile(s.terrain.at(a.pos))) == null, "none is stuck in a wall at %s" % a.pos); for b in hs: if a != b: least = minf(least, a.pos.distance_to(b.pos))
	ok(least > 8.0, "and none inside another: %.1f m" % least)
	# an old hub does both, as it always did
	var u := sim(); u.join(1, "A"); u.credits = 1e6; u.level = 14; u.techs.erase("silos"); u.request(1, "research", ["silos"]); u.request(1, "harvester", []); ok(u.techs.has("silos") and u.count_ents("harvester") == 1, "the hub of old worlds still learns and sells")
## A world as version 0.3.6 left it: tests/data was written by that version.
func old_world() -> Sim:
	var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/data/world_0.3.6.bin").decompress(1 << 22, FileAccess.COMPRESSION_ZSTD)); d.amt = PackedFloat32Array(); d.amt.resize(65536); ok(d.version == "0.3.6" and not d.has("gifts") and Sim.sound(d), "a real old save"); return Sim.from_save(d)
func test_old_world() -> void:
	var s := old_world(); ok(s.count_ents("harvester") == 2 and s.count_ents("thopter") == 1 and s.techs.has("hooks"), "nothing is lost"); ok(s.objective == Data.step("harvester"), "the guide goes on where it was"); ok(s.gifts.has("study") and s.gifts.has("garage"), "first stations are free: %s" % s.gifts)
	var said := []; s.emit = func(m, d, _t = 0): if m == "toast": said.append(d[0])
	s.join(1, "Ada"); s.players[1].pos = s.terrain.at(Vector2(8, 12)); run(s, 8); ok(said.any(func(t): return "{build}" in t), "and it says so: %s" % [said]); s.storage = {}
	var at := Vector2i(9999, 0); for i in 300: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6); if at.x == 9999 and s.fac.can_place("study", q) == "": at = q
	s.request(1, "build", ["study", at, 0]); var b: Factory.B = s.fac.at(at); ok(b != null and not s.gifts.has("study"), "built with empty stores"); if b == null: return
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(not t.gifts.has("study") and t.gifts.has("garage") and t.fac.all[b.id].recipe == Factory.GIFT, "remembered"); t.join(1, "Ada"); t.players[1].pos = s.players[1].pos
	t.request(1, "remove", [b.id]); ok(t.gifts.has("study") and t.storage.get("plate", 0) == 0, "taken down it is a gift again, not plates"); t.request(1, "build", ["study", at, 0]); ok(t.fac.count.study == 1 and not t.gifts.has("study"), "and goes up again for nothing"); t.request(1, "build", ["study", at + Vector2i(3, 0), 0]); ok(t.fac.count.study == 1, "the second one costs")
	t.credits = 1e6; t.storage = {plate = 5000, gear = 5000}; t.players[1].pos = t.terrain.at(b.center() + Vector2(3, 0)); t.request(1, "research", ["silos"]); ok(t.techs.has("silos"), "it works like any other"); ok(Sim.new(5).gifts.is_empty(), "a new world gets none")
## The last worlds of format 3, each written by its own version: 0.4.19 itself, and the build `latest` of 3dcae42, which has the same number and format but new buildings already.
func test_worlds_of_3() -> void:
	ok(Sim.FORMAT > 3, "0.4.19 takes a 3 with buildings it does not know for damaged and opens an older copy, so ours is no 3")
	for f: String in ["world_0.4.19", "world_0.4.19_latest"]:
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/data/%s.bin" % f).decompress(1 << 22, FileAccess.COMPRESSION_ZSTD)); d.amt = PackedFloat32Array(); d.amt.resize(65536); d.amt.fill(1.0); ok(d.version == "0.4.19" and d.format == 3 and Sim.sound(d), "%s: a real save" % f)
		var s := Sim.from_save(d); var e := s.to_save(); ok(e.format == Sim.FORMAT and Sim.sound(e), "saved as ours"); for k: String in d: if k not in ["version", "format", "parts", "next_ent"]: ok(e.has(k) and var_to_bytes(e[k]) == var_to_bytes(d[k]), "%s: %s as it was" % [f, k])
		var c := s.fac.count; ok(d.buildings.size() == (92 if "latest" in f else 48) and c.crate == 1 and s.count_ents("harvester") == 1 and s.count_ents("thopter") == 1, "what stood there: %s" % c); ok(s.parts.tablets.list.size() == 1 and s.parts.tablets.list[0].name == "Mill", "the tablet")
		if "latest" in f:
			ok(c.track == 40 and c.stop == 2 and c.lampstand == 1 and c.grove == 1, "the new buildings: %s" % c); var l: Array = s.parts.chariots.list; ok(l.size() == 1 and l[0].carts == 1 and l[0].orders.size() == 2 and l[0].load == {gear = 40}, "the chariot, its orders and load: %s" % [l]); ok(s.parts.beasts.given.get("hart", []) == ["Mehetabel", "Ada", 1], "the beast's name")
		var had: int = s.fac.of("crate")[0].inv.plate; s.join(1, "Ada", "00000000000000aa"); ok(s.players[1].name == "Ada" and s.folk.size() == 2, "Ada is known: %s" % s.folk); run(s, 120.0); ok(s.fac.of("crate")[0].inv.plate > had + 30, "and the mill goes on: %d, then %d" % [had, s.fac.of("crate")[0].inv.plate]); s.forget()
## Raiders cannot break a station, so they must not stand in front of one for ever.
func test_raid_station() -> void:
	for spot in [Vector2i(20, -1), Vector2i(20, -3), Vector2i(20, 1)]:
		var s := base_sim(); s.players[1].pos = s.terrain.at(Vector2(-60, -60)); s.fac.add("study", spot, 0); s.fac.add("study", spot + Vector2i(0, 2), 0); s.raid = {state = "fight", t = 400.0, house = 0, budget = 5.0, lost = 0, n = 1, ang = 0.0}
		var e := s.spawn("enemy", Vector2(60, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; e.house = 0; run(s, 40); ok(e.pos.length() < 12.0, "a raider gets round it: at %s" % e.pos)
func test_airfield() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var said := []; s.emit = func(m, d, _t = 0): if m == "toast": said.append(d[0])
	ok(not s.has_tech(Data.BUILDINGS.airfield), "not from the start"); s.techs.behemoth = true; ok(s.has_tech(Data.BUILDINGS.airfield), "a crew that only wants a giant may build one, too"); s.request(1, "behemoth", []); ok(s.giant("behemoth") == null and "landing flower" in said[-1], "no giant without it: %s" % said[-1])
	s.techs.thopter = true; s.request(1, "thopter", []); ok(s.count_ents("thopter") == 0, "no wheel of eyes either")
	var at := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6); if at.x == 9999 and s.fac.can_place("airfield", q, 0) == "": at = q
	ok(at.x != 9999, "there is room at home"); s.request(1, "build", ["airfield", at, 0]); var b: Factory.B = s.fac.at(at); if b == null: ok(false, "airfield stands"); return
	p.pos = s.terrain.at(b.center() + Vector2(0, 9)); s.request(1, "thopter", []); var t: Sim.Ent = null; for e in s.ents.values(): if e.kind == "thopter": t = e
	ok(t != null and t.state == "land" and t.pos.distance_to(b.center()) > 200.0 and t.y > s.terrain.height(t.pos.x, t.pos.y) + 40.0, "it comes from far away and high"); if t == null: return
	s.request(1, "enter", [t.id]); ok(p.vehicle == 0, "nobody enters it up there"); var sv := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(sv.ents[t.id].pos == t.to and sv.ents[t.id].state != "land", "saved on its way, it has landed")
	var jump := 0.0; var sec := 0.0; var was := Vector3(t.pos.x, t.y, t.pos.y)
	while t.state == "land" and sec < 60.0: s.tick(); sec += Data.TICK; var now := Vector3(t.pos.x, t.y, t.pos.y); jump = maxf(jump, now.distance_to(was)); was = now
	ok(t.state == "idle" and sec < 40.0 and jump < 45.0 * Data.TICK, "lands in %.0f s without a jump (%.2f m a tick)" % [sec, jump]); ok(t.pos.distance_to(b.center()) < 0.2 and absf(t.y - s.fac.floor_at(t.pos, -99.0)) < 0.05 and t.y > s.terrain.height(t.pos.x, t.pos.y) + 0.2, "wheels on the deck")
	s.request(1, "thopter", []); var u: Sim.Ent = null; for e in s.ents.values(): if e.kind == "thopter" and e != t: u = e
	ok(u != null and u.to.distance_to(t.pos) > 8.9, "the next one lands beside the first"); s.request(1, "behemoth", []); var g := s.giant("behemoth"); ok(g != null, "a giant is bought here: %s" % said[-1]); run(s, 60)
	var up := s.crane(); ok(up != null and up.state == "idle", "the cherub is there"); if up: note_("cherub %.0f m from the airfield" % up.pos.distance_to(b.center())); ok(s._lands(up.pos, -up.yaw, Data.AIRLIFTER, true, up), "and stands clear of buildings")
	var o := old_world(); ok(o.gifts.has("airfield"), "a world that already flies gets its first airfield free")
func note_(t: String) -> void: print("    ", t)
## Gear is made by hand, once, by everyone for themselves.
func test_workshop() -> void:
	var s := base_sim(); var a: Sim.P = s.players[1]; var b := s.join(2, "Bo"); var said := []; s.emit = func(m, d, _t = 0): if m == "toast": said.append(d[0])
	for k in Data.GEAR: ok(Data.TECHS.has(Data.GEAR[k].tech) and ResourceLoader.exists("res://assets/icons/gear_%s.png" % k), k + " has a technology and a picture"); for i in Data.GEAR[k].cost: ok(Data.ITEMS.has(i), "%s needs %s" % [k, i])
	for k in Data.GEAR: var m := RegEx.create_from_string("\\{(\\w+)\\}").search(Data.GEAR[k].say); ok(m == null or FileAccess.get_file_as_string("res://scripts/client/pad.gd").contains("\t" + m.get_string(1) + " = [") or FileAccess.get_file_as_string("res://scripts/client/pad.gd").contains(m.get_string(1) + " = \""), "a key with a name: " + k)
	ok(not s.has_tech(Data.BUILDINGS.workshop), "nothing to make yet"); s.request(1, "research", ["blade2"]); ok(not s.techs.has("blade2"), "needs the station"); s.techs.windtraps = true; ok(s.has_tech(Data.BUILDINGS.workshop), "any plan for gear opens it"); s.techs.blade2 = true; s.techs.shield = true; s.techs.hooks = true
	s.request(1, "craft", ["blade2"]); ok(s.gear.is_empty() and "carpenter's shop" in said[-1], "nowhere to make it: %s" % said[-1]); s.request(1, "shield", [true]); ok(not a.shield and "Make a halo" in said[-1], "a plan is not a shield")
	s.request(1, "build", ["workshop", Vector2i(4, -1), 1]); a.pos = s.terrain.at(Vector2(10, 6)); var had: int = s.storage.plate; s.request(1, "craft", ["blade2"]); ok(s.has_gear(a, "blade2") and not s.has_gear(b, "blade2") and s.storage.plate == had - 20, "one blade for one person"); s.request(1, "craft", ["blade2"]); ok(s.storage.plate == had - 20, "never twice")
	s.request(1, "craft", ["blade3"]); ok(not s.has_gear(a, "blade3"), "not what nobody knows"); s.request(1, "craft", ["nonsense"]); s.request(1, "craft", ["shield"]); s.request(1, "shield", [true]); ok(a.shield, "now the shield works"); s.storage.steel = 0; s.request(1, "craft", ["hooks"]); ok(not s.has_gear(a, "hooks"), "no material, no hooks"); s.storage.steel = 100
	ok(Data.sword(func(k): return s.has_gear(a, k)) == 1.5 and Data.sword(func(k): return s.has_gear(b, k)) == 1.0, "the blade counts for its owner"); var w := s.spawn_worm(Vector2(300, 0)); w.state = "circle"; w.t = 0.0; w.pos = a.p2(); s.request(1, "mount", []); ok(a.worm == 0, "no ride without hooks"); s.request(1, "craft", ["hooks"]); s.request(1, "mount", []); ok(a.worm == w.id, "and one with them")
	s.techs.erase("blade2"); s.request(1, "craft", ["jawbone"]); ok(not s.has_gear(a, "jawbone"), "no jawbone without the plan for a blade"); s.techs.blade2 = true; var stock := [s.storage.gear, s.storage.steel]; for i in 2: s.request(1, "craft", ["jawbone"])
	ok(s.has_gear(a, "jawbone") and not s.has_gear(b, "jawbone") and [s.storage.gear, s.storage.steel] == [stock[0] - 20, stock[1] - 10], "a jawbone for 20 gearsets and 10 steel, once"); ok(not old_world().gear["*"].has("jawbone"), "no old world has one")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); t.join(7, "Ada"); t.join(8, "Bo"); ok(t.has_gear(t.players[7], "shield") and not t.has_gear(t.players[8], "shield"), "saved by name"); t.hurt_player(t.players[7], 1e9, Vector2.ZERO); ok(t.has_gear(t.players[7], "shield"), "not lost in death")
	# water bag
	var out := Data.erg_center(0); s = base_sim(); s.join(2, "Bo"); s.clock = 0.5; s.gear = {Bo = ["bag"]}; for q: Sim.P in s.players.values(): q.pos = s.terrain.at(out); q.shade = false
	run(s, 30); ok(absf((100.0 - s.players[1].water) / (100.0 - s.players[2].water) - 1.5) < 0.05, "a bag makes water last half as long again: %.1f, %.1f" % [s.players[1].water, s.players[2].water])
	# whoever had it before there were workshops keeps it, and so does everyone who joins that world
	var o := old_world(); var ada := o.join(1, "Ada"); var neu := o.join(2, "Somebody new"); for k in ["blade2", "shield", "hooks"]: ok(o.has_gear(ada, k) and o.has_gear(neu, k), "old world keeps " + k)
	ok(not o.has_gear(ada, "bag") and not o.has_gear(ada, "blade3") and o.gifts.has("workshop"), "only the new things have to be made, and the first bench is free"); var p := Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); p.join(1, "Ada"); ok(p.has_gear(p.players[1], "hooks"), "still so after the next save")
## A crew that has spent every plate can still get going again.
func test_press() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; s.storage = {ore_fe = 40, ore_cu = 10}
	for k in Data.PRESS:
		var from: String = Data.PRESS[k].keys()[0]; var all := Data.RECIPES.values().filter(func(q): return q.output.has(k) and q.input.has(from)); var r: Dictionary = all[0] if all else {}
		if r: ok(float(Data.PRESS[k][from]) / Data.PRESS_MAKES > float(r.input[from]) / r.output[k], "a machine makes %s from less" % k)
	p.pos = s.terrain.at(Vector2(60, 60)); s.request(1, "press", ["plate"]); ok(p.press == "", "only at the shack"); p.pos = s.terrain.at(Vector2(0, 8)); s.request(1, "press", ["bile"]); ok(p.press == "", "only simple things")
	s.request(1, "press", ["plate"]); s.request(1, "press", ["plate"]); ok(s.storage.ore_fe == 25 and p.press == "plate", "paid once, one job at a time"); var d := s.to_save(); ok(d.storage.ore_fe == 40, "saved halfway, the ore is back in the stores"); p.pos = s.terrain.at(Vector2(60, 60)); run(s, 11); ok(s.storage.get("plate", 0) == 5 and p.press == "", "five plates, wherever you went meanwhile")
	p.pos = s.terrain.at(Vector2(0, 8)); s.request(1, "press", ["plate"]); s.leave(1); ok(s.storage.ore_fe == 25, "whoever leaves gives it back")
func test_goal() -> void:
	var s := base_sim(); s.join(2, "Bo"); s.request(1, "pin", ["refining"]); ok(s.slow_state().pin == ["refining", "Ada"], "everybody sees it and who set it"); s.request(2, "pin", ["orbital"]); ok(s.pin == ["orbital", "Bo"], "another one takes its place"); s.request(2, "pin", ["nonsense"]); ok(s.pin[0] == "orbital", "only what exists")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.pin == ["orbital", "Bo"], "saved"); s.request(1, "pin", ["orbital"]); ok(s.pin.is_empty(), "the same again takes it down")
	s.request(1, "pin", ["refining"]); s.request(1, "build", ["study", Vector2i(4, -1), 1]); s.players[1].pos = s.terrain.at(Vector2(10, 6)); s.request(1, "research", ["refining"]); ok(s.techs.has("refining") and s.pin.is_empty(), "reached"); s.request(1, "pin", ["refining"]); ok(s.pin.is_empty(), "nothing known is a goal"); ok(old_world().pin.is_empty(), "old worlds have none")
## A shack may stand anywhere: harvesters unload there, not at the landing point.
func test_far_shack() -> void:
	var s := Sim.new(5); s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; var at := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2(30, 0).rotated(i * 0.7) * (1.0 + i * 0.0006)); if at.x == 9999 and s.fac.can_place("shack", q) == "": at = q
	ok(at.x != 9999, "a place for it"); s.storage = {plate = 500, wire = 500, gear = 500}; s.players[1].pos = s.terrain.at(Vector2(at) * 2.0); s.request(1, "build", ["shack", at, 0]); ok(s.fac.home() != null, "pitched")
	var h := s.spawn("harvester", Vector2(0, 3)); h.maxhp = 600; h.hp = 600; h.hopper = 100; h.state = "idle"; run(s, 5); ok(h.hopper == 100.0, "nothing vanishes at the empty landing point"); h.pos = s.home() + Vector2(9, 0); run(s, 5); ok(h.hopper == 0.0 and s.storage.get("raw_spice", 0) >= 99, "unloads at the shack: %d" % s.storage.get("raw_spice", 0))

# ---------------------------------------------------------------- tablets
## A bit of everything inside 20 by 14: a room with bed and shelves, a line that smelts, streams that bend, part, sort and burrow.
func eden(s: Sim, at: Vector2i) -> void:
	var put := func(type: String, x: int, y: int, rot := 0, filter := "", recipe := "") -> void: var b := s.fac.add(type, at + Vector2i(x, y), rot); if filter: s.fac.set_filter(b, filter); if recipe: s.fac.set_recipe(b, recipe)
	for q in Factory.kit(at + Vector2i(1, 1), 0): s.fac.add(q[0], q[1], q[2])
	put.call("bed", 1, 1); put.call("rack", 3, 3, 2)
	put.call("port", 0, 8, 0, "ore_fe", str(Data.PORT_KEEP[0])); put.call("belt1", 1, 8); put.call("belt1", 2, 8, 1); put.call("belt1", 2, 9); put.call("belt1", 3, 9); put.call("smelter", 4, 8, 0, "", "plate"); put.call("belt1", 6, 9); put.call("belt1", 7, 9); put.call("crate", 8, 8)
	put.call("splitter", 12, 2, 1); put.call("sorter", 12, 5, 3, "plate"); put.call("tunnel", 12, 12); put.call("tunnel", 16, 12); put.call("turbine", 8, 1); put.call("wall", 19, 13)
## Nothing here moves anything in or out of the stores. 8 by 8.
func still(s: Sim, at: Vector2i) -> void:
	for q in Factory.kit(at, 0): s.fac.add(q[0], q[1], q[2])
	s.fac.add("bed", at, 0); s.fac.add("rack", at + Vector2i(2, 2), 0); s.fac.add("crate", at + Vector2i(5, 5), 0); for i in 4: s.fac.add("wall", at + Vector2i(4 + i, 0), 0)
## Hears what the engine complains of. What strangers send must not fill anybody's log.
class Ear_ extends Logger:
	var heard: Array[String] = []; var _m := Mutex.new()
	func _log_error(f: String, _file: String, _line: int, code: String, why: String, _edit: bool, _kind: int, _trace: Array[ScriptBacktrace]) -> void: _m.lock(); heard.append(f + ": " + (why if why else code)); _m.unlock()
func quiet_(what: String, f: Callable) -> void:
	var e := Ear_.new(); OS.add_logger(e); f.call(); OS.remove_logger(e); ok(e.heard.is_empty(), "%s: %d complaints, %s" % [what, e.heard.size(), e.heard.slice(0, 2)])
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
	var s := sim(); eden(s, Vector2i(10, 10)); var t := Pattern.take(s.fac, Rect2i(10, 10, 20, 14)); var m := Pattern.mirror(t); var by := func(q: Dictionary, k: String) -> Array: return q.rows.filter(func(r): return r[0] == k)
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
	var s := sim(); var at := Vector2i(10, 10); eden(s, at); var t := Pattern.take(s.fac, Rect2i(at, Vector2i(20, 14))); var o := Pattern.order(t.rows); var n := o.size(); var real := s.fac.shell.duplicate()
	var ask := func(rows: Array, to: Vector2i, step := 9999) -> PackedByteArray: return ask_(s, rows, to, step, real)
	var there: PackedByteArray = ask.call(o, Vector2i(-40, 10)); ok(there.count(Pattern.FREE) == n, "all free: %s" % [there]); ok(ask.call(o, at).count(Pattern.SAME) == n, "over itself the same")
	var off: PackedByteArray = ask.call(o, at + Vector2i(1, 0)); ok(off.count(Pattern.TAKEN) > 5 and off.count(Pattern.FREE) > 5, "one tile on, some"); for to in [Vector2i(-40, 10), at, at + Vector2i(1, 0), at + Vector2i(3, 2)]: ok(ask.call(o, to, 7) == ask.call(o, to), "in slices the same at %s" % to)
	ok(not s.fac.indoors(Vector2i(-39, 11)) and s.fac.indoors(at + Vector2i(1, 1)), "no dream of a room is remembered")
	s.fac.add("belt1", Vector2i(-39, 18), 1); s.fac.add("belt2", Vector2i(-38, 18), 1); there = ask.call(o, Vector2i(-40, 10)); ok(there.count(Pattern.TAKEN) == 2 and there.count(Pattern.FREE) == n - 2, "a stream that lies there stays, turned or of another kind")
	s.techs.erase("sorting"); there = ask.call(o, Vector2i(-40, 40)); var no := []; for i in n: if there[i] == Pattern.UNKNOWN: no.append(o[i][0])
	no.sort(); ok(no == ["sorter", "tunnel", "tunnel"], "what they have not learned: %s" % [no]); ok(ask.call(o, at).count(Pattern.SAME) == n, "what stands there needs no learning")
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
		var b := PackedByteArray(); var i := 0; var dream := {}; while i < o.size(): i = Pattern.check(s.fac, s.techs, o, to, b, i, 7, dream); ok(s.fac.shell == real, "nothing supposed stays")
		ok(b == ask_(s, o, to, 9999, real), "in slices with one dream the same at %s" % to)
	ok(not s.fac.indoors(Vector2i(-39, 11)) and s.fac.indoors(at + Vector2i(1, 1)), "no dream of a room is remembered")
	var hall := []; for y in 17: for x in 17: hall.append(["floor", x, y, 0, "", ""]); hall.append(["roof", x, y, 0, "", ""]); hall.append(["rack", x, y, 0, "", ""])
	for i in 17: for q in [["panel", 0, i, 0], ["panel", 17, i, 0], ["door" if i == 9 else "panel", i, 0, 1], ["panel", i, 17, 1]]: hall.append(q + ["", ""])
	hall = Pattern.order(hall); s.fac = Factory.new(s); var h := PackedByteArray(); var i := 0; var dream := {}; var most := 0; var n := 0
	while i < hall.size(): var t := Time.get_ticks_usec(); i = Pattern.check(s.fac, s.techs, hall, Vector2i(-9, -9), h, i, 96, dream, 1500); most = maxi(most, Time.get_ticks_usec() - t); n += 1
	ok(h.count(Pattern.FREE) == hall.size(), "the hall can stand: %d of %d" % [h.count(Pattern.FREE), hall.size()]); note_("a hall of %d in %d slices, the longest %.1f ms" % [hall.size(), n, most / 1000.0])
func test_tablet_text() -> void:
	var s := sim(); eden(s, Vector2i(10, 10)); var t := Pattern.take(s.fac, Rect2i(10, 10, 20, 14)); t.name = "Höhle 7"; var x := Pattern.to_text(t); var none := [{}, 0]
	ok(Pattern.from_text(x) == [t, 0], "there and back"); ok(Pattern.from_text(" " + x.left(40) + "\r\n\t" + x.substr(40) + " \n") == [t, 0], "broken into lines by a chat"); ok(Pattern.crc("123456789".to_ascii_buffer()) == 0xCBF43926, "the usual CRC-32")
	var abc := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"; var bad := 0
	for i in 200: var k := x.length() - 1 - i * (x.length() - 7) / 200; var c := abc[(abc.find(x[k]) + 1) % 64]; if Pattern.from_text(x.left(k) + c + x.substr(k + 1)) != none: bad += 1
	ok(bad == 0, "%d changed letters got through" % bad); bad = 0; var r := RandomNumberGenerator.new(); r.seed = 5
	for i in 200:
		var w := "EDEN1." if i % 2 else ""; for k in r.randi_range(0, 2000): w += abc[r.randi() % 64] if i % 4 else char(r.randi_range(1, 700))
		if Pattern.from_text(w) != none: bad += 1
	for i in 200: if Pattern.from_text(x.left(i * x.length() / 200)) != none: bad += 1
	ok(bad == 0, "%d of 400 torn or random ones got through" % bad); for w in ["", "EDEN1.", "EDEN1.A", "EDEN1.AAAA", "EDEN2." + x.substr(6), x + "=", x + "A", x + "é", x.replace("EDEN1.", "eden1.")]: ok(Pattern.from_text(w) == none, "refused: " + w.right(12))
	# right in form, wrong in meaning
	var seal := func(raw: PackedByteArray) -> String: var b := raw.compress(FileAccess.COMPRESSION_DEFLATE); var c := Pattern.crc(b); b.resize(b.size() + 4); b.encode_u32(b.size() - 4, c); return "EDEN1." + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")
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
	var one := func(rows: Array, name := "x", size := Vector2i(8, 8)) -> Array: return Pattern.from_text(seal.call(Pattern.pack({name = name, size = size, rows = rows})))
	var b1 := ["belt1", 1, 1, 0, "", ""]
	var got: Array = one.call([["hub", 0, 0, 0, "", ""], ["nonsense", 0, 0, 0, "", ""], b1]); ok(got[1] == 2 and got[0].rows == [b1], "unknown things are left out: %s" % [got]); ok(one.call([["hub", 0, 0, 0, "", ""]]) == none, "nothing left")
	for r2 in [["belt1", 2, 2, 9, "", ""], ["belt1", 40, 2, 0, "", ""], ["belt1", 8, 2, 0, "", ""], ["crate", 7, 2, 0, "", ""], ["crate", 0, 0, 0, "", ""], ["panel", 2, 2, 2, "", ""], ["panel", 2, 8, 0, "", ""], ["panel", 8, 2, 1, "", ""]]: got = one.call([b1, r2]); ok(got[1] == 1 and got[0].rows == [b1], "left out: %s" % [r2])
	for r2 in [["panel", 8, 2, 0, "", ""], ["panel", 2, 8, 1, "", ""], ["floor", 1, 1, 0, "", ""], ["roof", 1, 1, 3, "", ""]]: ok(one.call([b1, r2])[1] == 0, "fits: %s" % [r2])
	ok(one.call([["panel", 1, 1, 0, "", ""], ["window", 1, 1, 0, "", ""]])[1] == 1, "two walls on one edge"); ok(one.call([["smelter", 0, 0, 0, "gear", "plate"], ["port", 4, 4, 0, "61", "plate"], ["sorter", 5, 5, 0, "plate", "res"]])[0].rows == [["smelter", 0, 0, 0, "", ""], ["port", 4, 4, 0, "", "plate"], ["sorter", 5, 5, 0, "", ""]], "recipes and filters that are none")
	var many := []; for i in 1025: many.append(["belt1", i % 32, i / 32, 0, "", ""])
	ok(one.call(many, "x", Vector2i(32, 32)) == none, "1025"); ok(one.call(many.slice(0, 1024), "x", Vector2i(32, 32))[0].rows.size() == 1024, "1024"); ok(one.call([]) == none and one.call([b1], "x", Vector2i(33, 8)) == none and one.call([b1], "x", Vector2i(8, 0)) == none, "no rows, no size")
	ok(one.call([b1], "A\n[b]" + "o".repeat(60))[0].name == "Ab" + "o".repeat(30), "a clean name"); ok(one.call([b1], " \t[]\u202e ")[0].name == "Tablet", "or a plain one")
	for q in [{}, {size = 3, rows = []}, {size = Vector2i(3, 3), rows = 5}, {size = Vector2i(3, 3), rows = [5, [], ["belt1", "a", 0, 0, "", ""], ["belt1", 0, 0, 0, 5, ""]]}]: ok(Pattern.sound(q) == none, "%s" % q)
	# the largest there is
	many = []; var kinds := ["belt1", "belt2", "splitter", "sorter", "tunnel", "port", "wall", "turret"]; for i in 1024: var k: String = kinds[r.randi() % 8]; many.append([k, i % 32, i / 32, r.randi() % 4, str(Data.PORT_KEEP[r.randi() % 4]) if k == "port" else "", String(Data.ITEMS.keys()[r.randi() % Data.ITEMS.size()]) if k in ["port", "sorter"] else ""])
	x = Pattern.to_text({name = "x", size = Vector2i(32, 32), rows = many}); note_("1024 pieces in %d letters" % x.length()); ok(x.length() < Data.TABLET.text and Pattern.from_text(x) == [{name = "x", size = Vector2i(32, 32), rows = many}, 0], "and it fits")
func price_(bs: Array) -> Dictionary:
	var r := {}; for b in bs: for k in b.def.cost: r[k] = r.get(k, 0) + b.def.cost[k]
	return r
func spent_(had: Dictionary, s: Sim) -> Dictionary:
	var r := {}; for k in had: if had[k] != s.storage.get(k, 0): r[k] = had[k] - s.storage.get(k, 0)
	return r
func crew_(names: Array) -> Array:   # [a sim, what it said: [message, data, to whom]]
	var s := sim(); s.raid_t = 1e9; var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in names.size(): s.join(i + 1, names[i])
	return [s, said]
func told_(said: Array, what: String) -> Array: return said.filter(func(q): return q[0] == what)
func test_tablets() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var t = s.parts.tablets; eden(s, Vector2i(10, 10)); var heard := Probe_.new(); s.add_part("probe", heard)
	s.request(1, "carve", ["Mill", Rect2i(10, 18, 10, 2)]); ok(t.list.size() == 1 and t.list[0].n == 9 and t.list[0].name == "Mill" and t.list[0].by == "A", "carved: %s" % [t.heads()]); ok(told_(said, "tablets") == [["tablets", [[1, "Mill", "A", 10, 2, 9, true, 0, true]], 1], ["tablets", [[1, "Mill", "A", 10, 2, 9, true, 0, false]], 2]] and s.welcome(2).parts.tablets == {heads = t.heads(s.players[2])}, "and all know"); said.clear()
	s.request(1, "tablet_lay", [1, Vector2i(-30, 10), 1]); run(s, 0.2); var chest: Factory.B = s.fac.at(Vector2i(-30, 18)); ok(chest and chest.type == "crate", "laid on its side"); ok(s.fac.at(Vector2i(-29, 10)).filter == "ore_fe" and s.fac.at(Vector2i(-29, 10)).recipe == "0" and s.fac.at(Vector2i(-30, 14)).recipe == "plate", "with what was set")
	ok(told_(said, "tablet_laid") == [["tablet_laid", [9, 0, 20.0, 1, [Vector2i(-30, 10), 1]], 1]], "told to who asked: %s" % [told_(said, "tablet_laid")]); ok(heard.told.filter(func(h): return h[0] == "built") == [["built", "A", ["crate"]]], "one happening, by the dearest piece"); run(s, 40); ok(chest.inv.get("plate", 0) > 5, "the turned line smelts: %s" % chest.inv)
	var msg: Array = told_(said, "blay"); ok(msg.size() == 1 and msg[0][2] == 0, "one message"); var rows: Array = bytes_to_var(msg[0][1][0].decompress(msg[0][1][1], FileAccess.COMPRESSION_DEFLATE)); ok(rows.size() == 9 and rows.all(func(r): var b: Factory.B = s.fac.all[r[0]]; return r == [b.id, b.type, b.pos, b.rot, b.recipe, b.filter]), "with every piece")
	s.request(2, "tablet_read", [1]); var got: Array = told_(said, "tablet")[-1]; ok(got[2] == 2 and Pattern.unpack(got[1][1].decompress(got[1][2], FileAccess.COMPRESSION_DEFLATE))[0].rows.size() == 9, "the body for who asks")
	# the price, what is in the way and what they cannot build
	s = crew_(["A"])[0]; t = s.parts.tablets; still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 2]); run(s, 1.0)
	ok(s.fac.all.size() == n0 * 2 - 1 and spent_(had, s) == price_(s.fac.all.values().slice(n0)), "paid to the plate: %s" % spent_(had, s)); ok(not s.beds.has("A"), "it is nobody's bed"); ok(s._cap == s.hub_cap() and s.fac.count.rack == 2, "the shelves count")
	had = s.storage.duplicate(); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(13, 10), 0]); run(s, 1.0); var new := s.fac.all.values().slice(n0); ok(new.size() > 5 and new.size() < 35 and spent_(had, s) == price_(new), "over itself, three on: %d of 38, paid for as many" % new.size())
	had = s.storage.duplicate(); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); s.request(1, "tablet_lay", [1, Vector2i(200, 10), 0]); s.request(1, "tablet_lay", [1, Vector2i(-40, 40), Pattern.WAYS]); s.request(1, "tablet_lay", [2, Vector2i(-40, 40), 0]); s.request(1, "tablet_lay", []); s.request(1, "tablet_lay", ["1", 0, 0]); run(s, 1.0); ok(s.fac.all.size() == n0 and s.storage == had, "nothing to lay, too far, no such way, no such tablet, nonsense")
	q = crew_(["A"]); s = q[0]; said = q[1]; eden(s, Vector2i(10, 10)); s.request(1, "carve", ["All", Rect2i(10, 10, 20, 14)]); s.techs.erase("sorting"); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 0]); run(s, 1.0); ok(s.fac.count.sorter == 1 and s.fac.count.tunnel == 2 and s.fac.all.size() == 2 * n0 - 1 - 3 and s.fac.indoors(Vector2i(-39, 11)), "what nobody learned is missing, the rest stands"); ok(told_(said, "tablet_laid")[0][1].slice(0, 3) == [n0 - 4, 3, 20.0], "and is counted: %s" % [told_(said, "tablet_laid")])
	s.storage.wire = 0; s.storage.gear = 1; had = s.storage.duplicate(); n0 = s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 40), 0]); run(s, 0.1); ok(told_(said, "tablet_short") == [["tablet_short", [1, {wire = 8, gear = 1}, [Vector2i(-40, 40), 0]], 1]], "what is missing: %s" % [told_(said, "tablet_short")]); ok(s.fac.all.size() == n0 and s.storage.wire == 0 and s.storage.gear == 1 and s.storage.plate >= had.plate, "nothing paid, nothing built")
	# whoever is refused hears of it, whatever the reason, or their light would hang on
	s.storage.wire = 9000; s.storage.gear = 9000; said.clear(); var why := {far = [1, Vector2i(400, 10), 0], full = [1, Vector2i(10, 10), 0], turn = [1, Vector2i(-40, 40), Pattern.WAYS], gone = [9, Vector2i(-40, 40), 1]}
	for k in why: s.request(1, "tablet_lay", why[k]); ok(told_(said, "tablet_short") == [["tablet_short", [why[k][0], {}, why[k].slice(1)], 1]], "refused and told, %s: %s" % [k, told_(said, "tablet_short")]); said.clear()
	s.kill_player(s.players[1]); said.clear(); s.request(1, "tablet_lay", [1, Vector2i(-40, 40), 0]); ok(told_(said, "tablet_short").size() == 1 and s.parts.tablets.jobs.is_empty(), "the fallen, too")
	# as much as there may be
	q = crew_(["A"]); s = q[0]; said = q[1]; t = s.parts.tablets; for i in 1024: s.fac.add("belt1", Vector2i(10 + i % 32, 10 + i / 32), 0)
	s.request(1, "carve", ["Empty", Rect2i(-20, 10, 4, 4)]); s.request(1, "carve", ["Wide", Rect2i(10, 10, 33, 3)]); s.request(1, "carve", ["Far", Rect2i(200, 10, 3, 3)]); ok(t.list.is_empty() and told_(said, "toast")[-1][1][0] == "Nothing is wholly inside", "not nothing, not too wide, not too far")
	s.request(1, "carve", ["Sea", Rect2i(10, 10, 32, 32)]); ok(t.list.size() == 1 and t.list[0].n == 1024, "1024 go in"); for b in s.fac.all.values(): s.fac.remove(b)
	s.old_hub(); s.storage.plate = 1024; t.patience = 0; var t0 := Time.get_ticks_usec(); s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); note_("1024 ordered in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0)); ok(s.storage.plate == 1024, "a large one is not paid before all of it is asked"); for i in 4: s.tick()
	ok(s.fac.belts == 0 and s.storage.plate == 0, "asked in 4 ticks, then paid: %d" % s.storage.plate); s.tick(); ok(s.fac.belts == 64, "64 after one more, %d" % s.fac.belts); for i in 14: s.tick()
	ok(s.fac.belts == 960 and told_(said, "tablet_laid").is_empty(), "960 after 15"); s.tick(); ok(s.fac.belts == 1024 and told_(said, "tablet_laid")[0][1].slice(0, 3) == [1024, 0, 20.0], "all after 16"); ok(told_(said, "ach").size() < 60, "without telling of every stream")
	s.request(1, "carve", ["Sea", Rect2i(10, 10, 32, 32)]); for i in 5: s.fac.add("floor", Vector2i(-20 + i, 10), 0); s.fac.add("roof", Vector2i(-20 + i, 10), 0)
	for i in 1100: s.fac.add("floor" if i % 2 else "roof", Vector2i(-60 + i / 2 % 32, 10 + i / 64), 0)
	said.clear(); s.request(1, "carve", ["Too much", Rect2i(-60, 10, 32, 32)]); ok(t.list.size() == 2 and told_(said, "toast")[0][1][0].begins_with("Too much for one tablet: 1100 of 1024"), "1100 do not: %s" % [told_(said, "toast")])
	# the list
	run(s, 1.1); s.request(1, "tablet_paste", ["EDEN1.nothing"]); ok(told_(said, "toast")[-1][1][0] == "This is no tablet", "no tablet"); s.request(1, "tablet_paste", [7]); s.request(1, "tablet_paste", []); var one := {name = "Gift [b]", size = Vector2i(3, 3), rows = [["wall", 0, 0, 0, "", ""], ["what", 1, 0, 0, "", ""], ["hub", 1, 0, 0, "", ""]]}
	run(s, 1.1); s.request(1, "tablet_paste", [Pattern.to_text(one)]); ok(t.list[-1].n == 1 and t.list[-1].name == "Gift b" and told_(said, "toast")[-1][1][0] == "2 pieces were unknown and left out", "from a stranger: %s" % [t.heads()[-1]]); while t.list.size() < 40: t._add(one, "A")
	run(s, 1.1); s.request(1, "tablet_paste", [Pattern.to_text(one)]); s.request(1, "carve", ["Sea", Rect2i(10, 10, 32, 32)]); ok(t.list.size() == 40 and told_(said, "toast")[-1][1][0] == "40 tablets are carved. Erase one first", "forty"); s.request(1, "tablet_erase", [5]); s.request(1, "tablet_erase", [5]); ok(t.list.size() == 39 and t._find([5]).is_empty(), "one erased")
	run(s, 1.1); s.request(1, "tablet_paste", [Pattern.to_text(one)]); ok(t.list[-1].id == 41, "no number is used twice"); s.kill_player(s.players[1]); s.request(1, "tablet_erase", [6]); ok(t.list.size() == 40, "not by the fallen")
## Who may do away with a tablet for good: whoever carved it, and whoever runs the world. Everybody reads who it was.
func test_tablet_erase() -> void:
	var A := "00000000000000aa"; var B := "00000000000000bb"; var C := "00000000000000cc"; var said := []; var now := [1.8e9]
	var open := func(s: Sim, served: bool) -> Sim: s.dedicated = served; s.raid_t = 1e9; s.storm_t = 1e9; s.wall = (func(): return now[0]); s.emit = (func(m, d, to = 0): said.append([m, d, to])); return s
	var may := func(peer: int) -> Array: var l := told_(said, "tablets").filter(func(m): return m[2] == peer); return l[-1][1].map(func(h): return h[8]) if l else []
	var news := func() -> Array: return told_(said, "toast").filter(func(m): return m[2] == 0).map(func(m): return m[1][0])
	var s: Sim = open.call(sim(), false); var t = s.parts.tablets; s.join(1, "Host"); s.join(2, "Ann", B); s.join(3, "Ben", C); still(s, Vector2i(10, 10)); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(28, 28))
	for r in [[2, "Mill"], [2, "House {x}"], [3, "Hall"], [1, "Own"]]: s.request(r[0], "carve", [r[1], Rect2i(10, 10, 8, 8)])
	ok(t.list.map(func(x): return x.name) == ["Mill", "House {x}", "Hall", "Own"], "four: %s" % [t.heads(s.players[1])]); ok(may.call(1) == [true, true, true, true] and may.call(2) == [true, true, false, false] and may.call(3) == [false, false, true, false], "each is told what they may: %s, %s, %s" % [may.call(1), may.call(2), may.call(3)])
	ok(s.welcome(3).parts.tablets.heads.map(func(h): return h[8]) == [false, false, true, false], "also who joins"); ok(not str(said).contains(s.folk_key(B)) and not str(s.welcome(3)).contains(s.folk_key(B)), "and by what one is known here is not told")
	said.clear(); s.request(3, "tablet_erase", [1]); ok(t.list.size() == 4 and news.call().is_empty(), "not a friend's"); ok(told_(said, "tablets").map(func(m): return m[2]) == [3] and may.call(3).size() == 4, "their page has it again: %s" % [said])
	s.request(2, "tablet_erase", [2]); s.request(1, "tablet_erase", [1]); ok(t.list.size() == 2 and news.call() == ["Ann erased the tablet House (x)", "Host erased the tablet Mill"], "its carver, and the host: %s" % [news.call()])
	# another name, a save, another garden
	s.leave(3); s.join(4, "Benjamin", C); s.request(4, "carve", ["New", Rect2i(10, 10, 8, 8)]); var w: Sim = open.call(Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))), false); t = w.parts.tablets; w.join(1, "Host"); w.join(2, "Ann", B); w.join(5, "Benny", C); said.clear(); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 3, "Ann still may not"); w.request(5, "tablet_erase", [3]); ok(t.list.size() == 2 and news.call() == ["Benny erased the tablet Hall"], "whoever carved it is known under any name: %s" % [news.call()])
	var row: Dictionary = t.cargo()[1]; t = Sim.new(5).parts.tablets; t.unload(row); ok(t.list.any(func(x): return x.own == w.folk_key(C)), "and in the next garden")
	# on a server there is no host. Who has the hour may, but not behind the back of whoever is there
	w = open.call(Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))), true); t = w.parts.tablets; w.stays.clear(); w.join(2, "Ann", B); w.join(3, "Ben", C); w.join(1, "One", A); said.clear(); w.request(1, "tablet_erase", [3]); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 3, "nobody else's, whatever their number")
	w.stays[w.folk_key(B)][0] = Data.FLOOD.played; run(w, 1.1); ok(may.call(2) == [false, true, false], "the hour is enough for what nobody known has carved, but not while the carver plays: %s" % [may.call(2)]); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 3, "nor is it done")
	w.leave(3); run(w, 1.1); ok(may.call(2) == [true, true, true] and may.call(1) in [[], [false, false, false]], "they are gone, and she is told what she may now: %s, %s" % [may.call(2), may.call(1)]); w.request(1, "tablet_erase", [3]); ok(t.list.size() == 3, "not whoever came today"); w.join(6, "Ben", C); run(w, 1.1); ok(may.call(2) == [false, true, false], "and he is back"); w.leave(6); said.clear(); w.request(2, "tablet_erase", [3]); ok(t.list.size() == 2 and news.call() == ["Ann erased the tablet Hall"], "now it is")
	said.clear(); run(w, 3.0); ok(told_(said, "tablets").size() <= 2, "nothing is said again and again: %d" % told_(said, "tablets").size())
	# from before it was kept who carved it, and nonsense
	for q in [null, 7, "x", "zzzzzzzzzzzzzzzz"]:
		var d: Dictionary = s.to_save().duplicate(true); for x: Dictionary in d.parts.tablets.list: x.erase("own"); if q != null: x.own = q
		for served in [false, true]:
			w = open.call(Sim.from_save(d.duplicate(true)), served); t = w.parts.tablets; w.join(1, "Host" if not served else "One", A); w.join(2, "Ann", B); w.join(3, "Ben", C); w.stays[w.folk_key(A)] = [0.0, now[0]]; w.stays[w.folk_key(B)] = [Data.FLOOD.played, now[0]]; w.stays[w.folk_key(C)] = [0.0, now[0]]
			w.request(3, "tablet_erase", [3]); ok(t.list.size() == 3, "carved by nobody knows whom, not by just anybody, %s" % [q]); w.request(2 if served else 1, "tablet_erase", [3]); ok(t.list.size() == 2, "but by %s" % ["who has the hour" if served else "the host"])
## One as large as may be is asked a part a tick. Meanwhile somebody builds there, takes it back, or the stores run dry.
func test_tablet_large() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var t = s.parts.tablets; var rows: Array = load("res://scripts/client/stage.gd").hall(16)
	t._add(Pattern.sound({name = "Hall", size = Vector2i(16, 16), rows = rows})[0], "A"); var n: int = rows.size(); for k in Data.ITEMS: s.storage[k] = 90000
	var at := Vector2i(10, 10); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); var full := Pattern.cost(rows, PackedByteArray(range(n).map(func(_i): return Pattern.FREE)))
	s.request(1, "tablet_lay", [1, at, 0]); s.tick(); ok(s.fac.shell.is_empty() and s.storage == had, "asked in part, nothing dreamt is left"); s.request(1, "tablet_back", []); run(s, 1.0); ok(s.fac.all.size() == n0 and s.storage == had and t.jobs.is_empty() and told_(said, "tablet_laid") == [["tablet_laid", [0, 0, 0.0, 1, [at, 0]], 1]], "taken back before it was paid: %s" % [told_(said, "tablet_laid")]); said.clear()
	s.request(1, "tablet_lay", [1, at, 0]); s.tick(); s.request(2, "build", ["belt1", at + Vector2i(9, 9), 0]); run(s, 4.0); var stands: int = s.fac.all.size() - n0 - 1; var gone: Array = told_(said, "tablet_laid")[-1][1];
	ok(stands == gone[0] and stands + gone[1] == n and gone[1] == 258, "without the floor under the stream no finished room, so no shelves: %s" % [gone]); var spent := spent_(had, s); ok(spent == price_(s.fac.all.values().slice(n0)), "and paid to the plate: %s" % spent)
	said.clear(); var at2 := Vector2i(10, 30); s.request(1, "tablet_lay", [1, at2, 1]); s.tick(); s.storage.plate = 5; had = s.storage.duplicate(); n0 = s.fac.all.size(); run(s, 1.0); ok(told_(said, "tablet_short") == [["tablet_short", [1, {plate = full.plate - 5}, [at2, 1]], 1]] and s.fac.all.size() == n0 and s.storage == had, "the stores ran dry while it was asked: %s" % [told_(said, "tablet_short")])
	s.storage.plate = 90000; said.clear(); s.request(1, "tablet_lay", [1, at2, 0]); s.request(2, "tablet_lay", [1, at2, 0]); had = s.storage.duplicate(); run(s, 6.0); ok(s.fac.all.size() == n0 + n and told_(said, "tablet_short") == [["tablet_short", [1, {}, [at2, 0]], 2]] and spent_(had, s) == full, "two in one place: the first lays, the second hears no and pays nothing: %s" % [told_(said, "tablet_short")])
	said.clear(); s.request(2, "tablet_lay", [1, Vector2i(-40, 30), 0]); s.leave(2); run(s, 4.0); ok(t.jobs.is_empty(), "who leaves blocks nobody")
## A hall that one stream keeps open, the worst there is to ask about: every shelf wants to know whether its room is closed.
func test_tablet_open_hall() -> void:
	var S: GDScript = load("res://scripts/client/stage.gd"); var rows: Array = S.hall(17); var most := {false: 0, true: 0}; var laid := {}
	for hole in [false, true]:
		var q := crew_(["A"]); var s: Sim = q[0]; for k in Data.ITEMS: s.storage[k] = 90000
		s.parts.tablets._add({name = "Hall", size = Vector2i(18, 18), rows = rows}, "A"); if hole: s.fac.add("belt1", Vector2i(18, 18), 0)
		s.parts.tablets.patience = 0; s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); while s.parts.tablets.jobs: var u: int = s.fac.walked; s.parts.tablets.tick(0.1); most[hole] = maxi(most[hole], s.fac.walked - u)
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
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var t = s.parts.tablets; for k in Data.ITEMS: s.storage[k] = 9000000
	t._add({name = "Hall", size = Vector2i(18, 18), rows = load("res://scripts/client/stage.gd").hall(17)}, "A"); t._add({name = "One", size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]}, "A")
	for i in 200: s.request(2, "tablet_lay", [1, Vector2i(-10 + i % 7, -40), i % 4])
	ok(t.jobs.size() == 4 and told_(said, "tablet_short").size() == 196, "four wait: %d" % t.jobs.size()); ok(told_(said, "toast").filter(func(m): return m[2] == 2).size() <= 1, "and they are told once"); s.request(1, "tablet_lay", [2, Vector2i(10, 10), 0]); ok(t.jobs.size() == 5, "others are not kept from it"); for i in 4: s.request(2, "tablet_back", [])
	s.request(2, "tablet_lay", [2, Vector2i(12, 10), 0]); ok(t.jobs.filter(func(j): return not j.has("back")).size() == 2, "taken back, there is room again")
	run(s, 3.0); said.clear(); s.storage.plate = 0; var u: int = t._eager.size(); for i in 50: s.request(2, "tablet_lay", [2, Vector2i(20 + i, 10), 0])
	ok(u == 0 and told_(said, "tablet_short").size() == 46 and t.jobs.size() == 4, "what is refused at once is asked at once only once a tick: %d, %d wait" % [told_(said, "tablet_short").size(), t.jobs.size()])
## Words that are nearly numbers, names that are hardly writing, bodies with any byte changed: not one line in the log.
func test_tablet_quiet() -> void:
	var e := Ear_.new(); OS.add_logger(e); push_warning("this line belongs to the test"); OS.remove_logger(e); ok(e.heard.size() == 1, "the ear hears")
	var ports := []; for i in 1024: ports.append(["port", i % 32, i / 32, 0, "9".repeat(200), ""])
	var x := Pattern.to_text({name = "x", size = Vector2i(32, 32), rows = ports}); note_("%d letters" % x.length()); var got := [[]]; quiet_("two hundred nines", func(): got[0] = Pattern.from_text(x)); ok(got[0][1] == 0 and got[0][0].rows.size() == 1024 and got[0][0].rows.all(func(r): return r[4] == ""), "cleaned")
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
	for n in [PackedInt32Array([0xD800, 65]), PackedInt32Array([0xDFFF]), PackedInt32Array([0x10FFFF, 0xFFFE]), PackedInt32Array([1, 27, 91, 0x202E])]:
		var name: String = n.to_byte_array().get_string_from_utf32(); quiet_("a name of %s" % [n], func(): s.request(1, "carve", [name, Rect2i(10, 10, 20, 14)]))
	run(s, 1.0)
## Reading a text is work, and a torn one costs a line in the host's log: once a second for each.
func test_tablet_paste() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var t = s.parts.tablets; var x := Pattern.to_text({name = "x", size = Vector2i(3, 3), rows = [["wall", 0, 0, 0, "", ""]]})
	s.request(1, "tablet_paste", [x]); s.request(1, "tablet_paste", [x]); s.request(1, "tablet_paste", ["no"]); ok(t.list.size() == 1 and told_(q[1], "toast").all(func(m): return m[1][0] != "This is no tablet"), "one, and no word about the others"); s.request(2, "tablet_paste", [x]); ok(t.list.size() == 2, "B has a turn of their own")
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
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var many := []; for i in 200: many.append(["belt1", i % 20, i / 20, 0, "", ""])
	s.request(1, "tablet_paste", [Pattern.to_text({name = "x", size = Vector2i(20, 20), rows = many})]); var had := s.storage.duplicate(); s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); s.tick(); ok(s.fac.belts == 64 and spent_(had, s) == {plate = 200}, "all of it is paid at once")
	s.players[2].pos = s.terrain.at(Vector2(30, 30)); s.request(2, "build", ["belt2", Vector2i(12, 18), 1]); s.request(2, "build", ["wall", Vector2i(13, 18), 0]); var by: Factory.B = s.fac.at(Vector2i(12, 18)); run(s, 1.0); ok(s.fac.at(Vector2i(12, 18)) == by and s.fac.belts == 199, "B's stream stays"); ok(told_(q[1], "tablet_laid")[0][1].slice(0, 3) == [198, 2, 20.0], "two left out: %s" % [told_(q[1], "tablet_laid")])
	ok(spent_(had, s) == {plate = 198 + 1 + 8, gear = 1}, "and given back: %s" % spent_(had, s)); s.request(1, "tablet_back", []); run(s, 1.0); ok(s.fac.belts == 1 and spent_(had, s) == {plate = 9, gear = 1}, "only what was laid is taken back")
	s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); run(s, 0.2); ok(s.fac.belts == 129, "half way: %d" % s.fac.belts); s.request(1, "tablet_back", []); ok(spent_(had, s) == {plate = 9 + 128, gear = 1}, "what is not laid yet comes back at once"); run(s, 1.0); ok(s.fac.belts == 1 and spent_(had, s) == {plate = 9, gear = 1} and s.parts.tablets.jobs.is_empty(), "the rest as it is taken up"); s.request(1, "tablet_back", []); run(s, 1.0); ok(s.fac.belts == 1, "once")
	s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0]); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 0]); s.leave(1); run(s, 1.0); ok(s.fac.belts == 1 + 198 + 200, "who leaves has paid"); s.join(4, "A"); s.request(4, "tablet_back", []); run(s, 1.0); ok(s.fac.belts == 1 + 198, "and may still take the last back")
func test_tablets_back() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var to := Vector2i(-40, 10); still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); var lay := func() -> void: s.request(1, "tablet_lay", [1, to, 0]); run(s, 0.2)
	lay.call(); run(s, 21.0); s.request(1, "tablet_back", []); run(s, 0.5); ok(s.fac.all.size() == 2 * n0 - 1, "too late"); s.request(2, "tablet_back", []); ok(s.parts.tablets.jobs.is_empty(), "nor what others laid"); for b in s.fac.all.values().slice(n0): s.fac.remove(b)
	s.storage = had.duplicate(); lay.call(); s.fac.at(to + Vector2i(5, 5)).inv = {plate = 30}; s.fac.at(to + Vector2i(4, 0)).hp = 10.0; s.request(1, "tablet_back", []); run(s, 0.2); ok(s.fac.all.size() == n0 and spent_(had, s) == {plate = -30}, "with what was put in: %s" % spent_(had, s)); ok(told_(q[1], "bunlay")[-1][1][0].size() == n0 - 1 and told_(q[1], "bdel").is_empty(), "told as one")
	s.storage = had.duplicate(); lay.call(); s.request(2, "remove", [s.fac.at(to + Vector2i(4, 0)).id]); s.fac.remove(s.fac.at(to + Vector2i(5, 0))); s.request(1, "tablet_back", []); run(s, 0.2); ok(s.fac.all.size() == n0 and spent_(had, s) == {plate = 8}, "nothing is paid twice, nor for what was lost: %s" % spent_(had, s))
	# B builds upon it: a chest on a floor holds that floor, a roof of B's that rests on A's walls comes down and is paid back
	s.storage = had.duplicate(); lay.call(); s.request(1, "remove", [s.fac.at(to).id]); s.players[2].pos = s.terrain.at(Vector2(to) * 2.0); s.request(2, "build", ["wall", to + Vector2i(1, 1), 0]); ok(s.fac.at(to + Vector2i(1, 1)) != null, "B builds in A's house"); s.request(2, "build", ["floor", to + Vector2i(-1, 1), 0]); s.request(2, "build", ["roof", to + Vector2i(-1, 1), 0]); ok(s.fac.piece(to + Vector2i(-1, 1), 1) != null, "and beside it")
	s.request(1, "tablet_back", []); run(s, 0.3); var stay := s.fac.all.values().slice(n0); ok(stay.map(func(b): return [b.type, b.pos - to]) == [["floor", Vector2i(1, 1)], ["wall", Vector2i(1, 1)], ["floor", Vector2i(-1, 1)]], "what B stands on stays: %s" % [stay.map(func(b): return [b.type, b.pos - to])]); ok(spent_(had, s) == {plate = 1 + 8 + 1}, "and is paid for, what fell is not: %s" % spent_(had, s))
## The curse on building costs reaches what a tablet lays, piece by piece as by hand, and taking it back pays what was paid.
func test_tablet_curse() -> void:
	var s: Sim = crew_(["A"])[0]; still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); s.parts.fruit.curses = {toil = 900.0}; s.mods_changed(); var had := s.storage.duplicate(); var n0 := s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(-40, 10), 0]); run(s, 0.2); var due := {}
	for b: Factory.B in s.fac.all.values().slice(n0): var c := s.cost_of(b.type); for k in c: due[k] = due.get(k, 0) + c[k]
	ok(s.fac.all.size() == 2 * n0 - 1 and spent_(had, s) == due and due != price_(s.fac.all.values().slice(n0)), "half as much again: %s of %s" % [spent_(had, s), due]); s.request(1, "tablet_back", []); s.parts.fruit.curses = {}; s.mods_changed(); run(s, 0.3); ok(s.fac.all.size() == n0 and spent_(had, s).is_empty(), "all of it back, though the curse is lifted: %s" % spent_(had, s))
func test_tablet_stone() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var t = s.parts.tablets; still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); s.request(1, "carve", ["Two", Rect2i(10, 10, 8, 8)]); said.clear(); var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; b.pos = a.pos + Vector3(3, 0, 0); var lines := func() -> Array: return told_(said, "toast").map(func(m): return m[1][0])
	s.request(1, "tablet_up", [1]); ok(t.up == {1: 1} and told_(said, "tablet_held") == [["tablet_held", [1], 1]] and t.heads()[0][7] == 1, "taken up"); s.request(2, "tablet_up", [1]); ok(t.up == {1: 1} and told_(said, "tablet_held")[-1] == ["tablet_held", [0], 2], "not by two"); s.request(1, "tablet_up", [2]); ok(t.up == {1: 2}, "one at a time"); s.request(1, "tablet_up", [9]); ok(t.up == {1: 2} and told_(said, "tablet_held")[-1][1] == [2], "none that is not there"); s.request(1, "tablet_up", [1])
	b.pos.x += 9.0; s.request(1, "tablet_give", [2]); ok(t.up == {1: 1}, "too far"); b.pos.x -= 9.0; s.request(1, "tablet_give", [1]); s.request(1, "tablet_give", [7]); b.vehicle = 5; s.request(1, "tablet_give", [2]); b.vehicle = 0; s.request(2, "tablet_up", [2]); s.request(1, "tablet_give", [2]); ok(t.up == {1: 1, 2: 2}, "not to somebody who drives or has one"); s.request(2, "tablet_down", [])
	s.request(1, "tablet_give", [2]); ok(t.up == {2: 1} and told_(said, "tablet_held").slice(-2) == [["tablet_held", [0], 1], ["tablet_held", [1], 2]], "handed over"); s.request(2, "tablet_give", [1]); said.clear()
	s.happen("smote", "B", ["B"]); ok(t.up == {1: 1}, "it was not A who was struck"); s.happen("smote", "B", ["A"]); ok(t.up.is_empty() and t.list.size() == 2 and not t.list[0].whole and t.list[1].whole, "broken, and still in the list"); ok(lines.call() == ["And B brake them beneath the mount."] and told_(said, "toast")[0][2] == 0, "said of who did it: %s" % [lines.call()]); ok(told_(said, "tablet_broke") == [["tablet_broke", [1, a.pos], 0]] and told_(said, "tablets")[-1][1][0][6] == false, "all see it")
	s.request(1, "tablet_up", [1]); ok(t.up.is_empty(), "a broken one is not taken up"); s.request(1, "tablet_kneel", [1]); run(s, 3.0); s.request(1, "tablet_up", [1]); s.request(2, "tablet_up", [1]); ok(t.up.is_empty() and not t.list[0].whole, "not before it is carved, nor by who does not kneel"); run(s, 2.0); s.request(1, "tablet_up", [1]); ok(t.up == {1: 1} and t.list[0].whole, "carved again")
	said.clear(); s.happen("thrown", "B", ["A"]); ok(lines.call() == ["And B brake them beneath the mount."], "thrown"); var again := func(p: int) -> void: s.request(p, "tablet_kneel", [1]); run(s, 5.0); s.request(p, "tablet_up", [1]); ok(t.up == {p: 1}, "up again"); said.clear()
	again.call(1); s.happen("borne", "B", ["A"]); ok(t.up.is_empty() and not t.list[0].whole, "borne away"); said.clear()
	again.call(1); s.kill_player(a); ok(t.up.is_empty() and not t.list[0].whole and "And A brake them beneath the mount." in lines.call(), "fallen, by nobody else"); s.request(1, "wake", []); again.call(2); s.request(2, "tablet_slip", []); s.request(2, "tablet_slip", []); ok(lines.call() == ["And B brake them beneath the mount."], "a hard landing breaks it once"); again.call(2)
	s.happen("smote", "", []); s.happen("smote", "A", [3]); ok(t.up == {2: 1}, "nonsense is not heard"); b.vehicle = 77; s.tick(); ok(t.up.is_empty() and t.list[0].whole and told_(said, "tablet_held")[-1] == ["tablet_held", [0], 2], "who climbs in lays it down whole"); s.request(2, "tablet_up", [1]); ok(t.up.is_empty(), "and takes none up there"); b.vehicle = 0
	s.request(2, "tablet_up", [1]); ok(s.hold(b, -1, 0), "A carries B"); s.tick(); ok(t.up == {2: 1} and t.list[0].whole, "who is carried holds on to it"); s.request(2, "tablet_down", []); ok(t.up.is_empty() and t.list[0].whole, "until they lay it down"); s.request(2, "tablet_up", [1]); ok(t.up.is_empty(), "and takes none up there"); s.request(1, "tablet_up", [1]); s.request(1, "tablet_give", [2]); ok(t.up == {1: 1}, "nor is handed one"); s.request(1, "tablet_down", []); s.let_go(b); b.pos = a.pos + Vector3(3, 0, 0)
	s.request(2, "tablet_up", [1]); s.leave(2); ok(t.up.is_empty() and t.list[0].whole and t.heads()[0][7] == 0, "who leaves lays it down whole"); run(s, 9.0); s.request(1, "tablet_up", [1]); ok(t.up == {1: 1}, "on their feet again"); s.request(1, "tablet_erase", [1]); ok(t.up.is_empty() and told_(said, "tablet_held")[-1] == ["tablet_held", [0], 1], "erased out of their hands"); s.request(1, "tablet_slip", []); ok(t.list.size() == 1 and t.list[0].whole, "nothing in hand, nothing breaks")
	for act in ["carve", "tablet_paste", "tablet_read", "tablet_erase", "tablet_lay", "tablet_kneel", "tablet_up", "tablet_give"]: for w in [[], [null], ["x", "y", "z"], [2, 2, 2], [Vector2.ZERO]]: if act != "tablet_erase" and act != "tablet_up" or w != [2, 2, 2]: s.request(1, act, w)
	ok(t.list.size() == 1 and t.up.is_empty(), "nonsense asks for nothing")
func test_tablet_save() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; ok(not s.to_save().parts.has("tablets"), "none, nothing kept"); still(s, Vector2i(10, 10)); eden(s, Vector2i(10, 30)); for r in [["House", Rect2i(10, 10, 8, 8)], ["All", Rect2i(10, 30, 20, 14)], ["Line", Rect2i(10, 38, 12, 3)]]: s.request(1, "carve", r)
	s.request(1, "tablet_erase", [2]); s.request(1, "carve", ["Wall", Rect2i(14, 10, 4, 1)]); s.request(1, "tablet_up", [1]); s.happen("fell", "A"); s.request(1, "tablet_up", [3]); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var w = t.parts.tablets
	ok(w.list == s.parts.tablets.list and w.list.size() == 3 and not w.list[0].whole and w.up.is_empty() and w.list[1].whole, "three survive, one broken, the held one lies in the list"); t.join(1, "A"); t.request(1, "carve", ["Next", Rect2i(14, 10, 4, 1)]); ok(w.list[-1].id == 5, "numbers go on")
	var many := []; for i in 200: many.append(["belt1", i % 20, i / 20, 0, "", ""])
	s.request(1, "tablet_paste", [Pattern.to_text({name = "x", size = Vector2i(20, 20), rows = many})]); for b in s.fac.machines: if b.kind == "port": b.filter = ""
	var had: int = s.storage.plate; s.request(1, "tablet_lay", [5, Vector2i(-40, 10), 0]); s.tick(); s.request(1, "tablet_lay", [1, Vector2i(-40, 30), 0]); var n := s.fac.belts; t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.fac.belts == n and t.storage.plate == had - 64 and s.storage.plate < had - 200, "in the middle: laid pieces and refund are the pay, %d" % (had - t.storage.plate)); t.tick(); ok(t.fac.belts == n, "and it is over")
	for d in [{}, {list = 7}, {list = [{body = PackedByteArray([1, 2])}]}, {list = [5, {}, {body = "x"}], next = "a", debt = [1]}, {debt = {"plate": -5, "what": 7, "gear": 1.5, 7: 7}}]: var o := Sim.new(5); var st := o.storage.duplicate(); o.parts.tablets.take(d); ok(o.parts.tablets.list.is_empty() and o.parts.tablets.next == 1 and o.storage == st, "opens empty: %s" % d)
	var o := Sim.new(5); var good: Dictionary = s.parts.tablets.list[0]; var all := []; for i in 50: all.append({body = good.body, id = 3, by = 7})
	o.parts.tablets.take({list = all, next = -4}); var ids := {}; for x in o.parts.tablets.list: ids[x.id] = true
	ok(o.parts.tablets.list.size() == 40 and ids.size() == 40 and o.parts.tablets.next > ids.keys().max() and o.parts.tablets.list[0].whole, "forty at most, each its own number")
	o = Sim.new(5); o.parts.tablets.take({list = [{body = good.body, id = 1 << 62, by = "[b]x\n".repeat(9000)}, {body = good.body, id = 0x7FFFFFFFFFFFFFFF, by = "A"}, {body = good.body, id = 7, by = ""}], next = 0x7FFFFFFFFFFFFFFF}); var got: Array = o.parts.tablets.heads()
	ok(got.size() == 3 and got.all(func(h): return h[0] > 0 and h[0] < 100) and o.parts.tablets.next < 100, "numbers near the end of all numbers begin anew: %s, %d" % [got.map(func(h): return h[0]), o.parts.tablets.next]); ok(got[0][2].length() <= 32 and not got[0][2].contains("[") and got[1][2] == "A" and got[2][2] == "", "a name is a name: \"%s\"" % got[0][2])
## The host's gate for voices: a voice passes, a flood does not, and only so many speak at once.
func test_voice_gate() -> void:
	var f := {}; var n := 0
	for i in 250: n += int(Talk.may(f, 2, i * 0.04))
	ok(n == 250, "ten seconds of speech pass whole: %d" % n); n = 0
	for i in 10000: n += int(Talk.may(f, 3, 20.0 + i * 0.001))
	ok(n > 250 and n < 350, "a thousand a second are cut to %d in ten seconds" % n)
	f = {}; n = 0; for i in 100: for id in range(2, 9): n += int(Talk.may(f, id, 40.0 + i * 0.04 + id * 0.001))
	ok(n == 100 * Talk.TALKERS, "seven at once: %d of 700 pass, %d voices" % [n, Talk.TALKERS]); ok(Talk.may(f, 8, 60.0), "the others may once it is quiet")
	f = {}; for i in 12: Talk.may(f, 2, 80.0)
	ok(Talk.may(f, 2, 80.0), "a lump after a stall passes")
## From sound to packets and back, plain and in the tongue of angels, with loss and rubbish in between.
func test_voice_packets() -> void:
	for secret in [false, true]:
		var m := NativeMouth.at(48000.0, 5); var out := []; var ph := 0.0; ok(m.feed(PackedVector2Array(), true, secret).is_empty(), "no sound, no packets")
		for i in 180:
			var x := PackedVector2Array(); x.resize(800)
			for k in 800: var s := (i * 800 + k) / 48000.0; ph += (140.0 + 25.0 * sin(s * 3.0)) / 48000.0; var y := (sin(TAU * ph) + 0.5 * sin(TAU * 2 * ph) + 0.4 * sin(TAU * 5 * ph)) * 0.2 * (0.55 - 0.45 * cos(TAU * 4.0 * s)); x[k] = Vector2(y, y)
			out.append_array(m.feed(x if i < 150 else PackedVector2Array(range(800).map(func(_q): return Vector2.ZERO)), i < 150, secret))
		ok(out.size() > 58 and out.size() < 75 and out.all(NativeEar.sane) and out.all(func(b): return b.size() <= 160 and (b[0] & 1 == 1) == secret), "%d packets for 2.5 s, marked %s" % [out.size(), secret]); ok(m.feed(PackedVector2Array(), false, secret).is_empty(), "silent afterwards")
		var e := NativeEar.at(1); var top := 0.0; var loud := 0; var i := 0
		while i < out.size() or e.busy():
			if i < out.size() and i % 9 != 4: ok(e.push(out[i]), "taken")
			i += 1; for v in e.pull(1280): top = maxf(top, absf(v.x)); loud += int(absf(v.x) > 0.02)
			for v in e.far(): top = maxf(top, absf(v.x))
		var c := e.count(); ok(c[0] > 48 and c[1] + c[2] >= 5 and c[3] <= 1, "played, mended, guessed, late: %s" % c); ok(top > 0.1 and top <= 1.0 and loud > 20000 and e.foreign() == secret, "it can be heard and does not clip: %.2f, %d" % [top, loud])
		for k in out.size(): var b: PackedByteArray = out[k]; var fat := b.duplicate(); fat.resize(161); ok(not NativeEar.sane(b.slice(0, 5)) and not NativeEar.sane(fat), "cut and overlong"); b = b.duplicate(); b[3] = 0x7c; ok(not NativeEar.sane(b) and not e.push(b), "of another kind")
## Near it comes from the body, far away on the wind, and never not at all.
func test_voice_places() -> void:
	var last := 9.0
	for d in range(0, 400, 2): var v: Vector2 = Talk.gains(d, false, false); ok(v.x <= last and v.x + v.y > 0.3 and v.x <= 1.0 and v.y <= 1.0, "%d m: %s" % [d, v]); last = v.x
	ok(Talk.gains(3.0, false, false) == Vector2(1, 0) and Talk.gains(200.0, false, false) == Vector2(0, Talk.AFAR), "both ends"); ok(Talk.gains(5.0, true, true) == Vector2(1, 0), "in the same cabin"); ok(Talk.gains(25.0, false, true).x == 0.0, "through a cabin wall only on the wind")

# ---------------------------------------------------------------- living and withered land
func land_of(s: Sim) -> NativeLand: var l := NativeLand.new(); l.setup(s.terrain.nat, s.seed); return l
func dwell(l: NativeLand, s: Sim, sec: float) -> void:
	for i in roundi(sec * 10.0): l.tend(i % 20, s.spice.nat, s.fac.nat, s.spice.fraction(), PackedFloat32Array(), Data.LAND.heal, Data.LAND.wither, true)
func rest(l: NativeLand, s: Sim, dig := PackedFloat32Array()) -> PackedByteArray: l.settle(s.spice.nat, s.fac.nat, s.spice.fraction(), dig); return l.bytes()
func feel(s: Sim, l: NativeLand) -> void: s.fac.nat.feel(l, PackedFloat32Array([Data.LAND.more, Data.LAND.fast, Data.LAND.lily]))
## Six fires round (300, 0), 2 to 10 m away.
func fires(s: Sim) -> void: for t in [[146, -3], [149, -3], [146, 0], [149, 0], [146, 3], [149, 3]]: s.fac.add("smelter", Vector2i(t[0], t[1]), 0)
## Smoke takes the life out of the land, slowly, a grove gives it back, more slowly, and the same things leave the same land.
func test_land_map() -> void:
	var s := sim(); var a := land_of(s); var b := land_of(s); var clean := rest(a, s); var here := Vector2(300, 0); var far := a.at(Vector2(300, 120)); ok(clean.size() == 65536 and a.at(here) > 0.65, "%.2f without anything near" % a.at(here))
	fires(s); var smoky := rest(a, s); ok(smoky == rest(b, s), "two lands under the same smoke are the same"); ok(a.at(here) < 0.25, "%.2f between six fires" % a.at(here)); ok(a.at(Vector2(300, 120)) == far, "nothing happens 120 m away")
	a.fix(1.0); dwell(a, s, 10.0); ok(absf(1.0 - a.at(here) - 10.0 / 240.0) < 0.01, "10 s take %.3f" % (1.0 - a.at(here)))
	rest(a, s); var was := a.at(here); var edge := a.at(Vector2(306, 40)); var g := s.fac.add("grove", Vector2i(152, -1), 0); rest(a, s); ok(a.at(here) - was >= 0.55, "a grove gives %.2f back" % (a.at(here) - was)); ok(a.at(Vector2(306, 40)) == edge, "nothing 40 m from it")
	s.fac.remove(g); ok(rest(a, s) == smoky, "taken down it withers as it was")
	var t := sim(); t.fac.add("grove", Vector2i(149, -1), 0); a.fix(0.0); dwell(a, t, 300.0); ok(absf(a.at(here) - 0.5) < 0.02, "%.2f after five minutes of healing" % a.at(here)); dwell(a, t, 288.0); ok(a.at(here) < 0.999, "not whole before ten"); dwell(a, t, 20.0); ok(a.at(here) > 0.999, "then it is")
	# lilies do not smoke, a harvester that digs does, a giant further
	var u := sim(); u.fac.add("windtrap", Vector2i(149, -1), 0); ok(rest(a, u) == clean, "a dew lily takes nothing"); rest(a, u, PackedFloat32Array([300, 0, 15, 0.9])); ok(a.at(here) < 0.4 and a.at(here + Vector2(24, 0)) > 0.9, "digging leaves %.2f" % a.at(here))
	# the limits in the core are those in the table
	ok(NativeLand.green(Data.LAND.alive) == 1.0 and NativeLand.green(Data.LAND.alive - 0.01) < 1.0 and NativeLand.dry(Data.LAND.dry) == 1.0 and NativeLand.dry(Data.LAND.dry + 0.01) < 1.0 and NativeLand.green(0.45) == 0.0 and NativeLand.dry(0.45) == 0.0, "0.65 lives, 0.25 is withered, 0.45 is neither")
	a.fix(1.0); var m := a.map_rgba(Color(0, 1, 0), Color(1, 0, 0)); ok(m.size() == 65536 * 4 and m[1] == 255 and m[3] == 140, "the map of living land"); a.fix(0.45); ok(a.map_rgba(Color.GREEN, Color.RED)[3] == 0, "shows nothing in between"); a.fix(0.0); m = a.map_rgba(Color.GREEN, Color.RED); var thick := func(x: int, y: int) -> bool: return m[(y * 256 + x) * 4 + 3] > 200
	ok(range(8).all(func(i): return thick.call(i, 0) == (i % 4 < 2) and thick.call(0, i) == (i % 4 < 2) and thick.call(i, 8 - i)), "withered land is hatched, so that nobody has to tell its colour")
	var pic := NativeGarden.new(); pic.setup(s.terrain.nat, s.seed, PackedFloat32Array(), PackedFloat32Array(), 0.075); ok(pic.level == a.level and a.level > -90.0, "water stands at %.2f for both" % a.level)
## The picture goes after the land, no faster than it is let, in pieces or at once.
func test_land_followed() -> void:
	var s := sim(); var l := land_of(s); fires(s); rest(l, s); var two := []; for i in 3: var g := NativeGarden.new(); g.setup(s.terrain.nat, s.seed, PackedFloat32Array(), PackedFloat32Array(), 0.075); two.append(g)
	var here := Vector2(300, 0); ok(two[0].follow(l) and absf(two[0].life_at(here) - l.at(here)) < 0.001, "all of it at once"); ok(not two[0].follow(l), "and nothing twice")
	var said := [0, 0]; for turn in 6: said[0] += int(two[1].follow(l, 0.05)); for i in 8: said[1] += int(two[2].follow(l, 0.05, i, 8))
	var off := 0.0; for i in 400: var q := Vector2.from_angle(i * 2.4) * i * 2.2; off = maxf(off, absf(two[1].life_at(q) - two[2].life_at(q)))
	ok(off == 0.0 and said[0] == said[1] and said[0] > 0 and absf(two[2].life_at(here) - 0.7) < 0.001, "in eight pieces the same, off by %.4f, said %s, %.2f left" % [off, said, two[2].life_at(here)])
## What the guests are sent keeps their land like the host's, in small messages.
## Which thorns a blow reaches: before you, near, the nearest first.
func test_land_blow() -> void:
	var F := Land; var o := Vector2(10, 10); var way := Vector2(0, -1); var at := func(x: float, z: float) -> Vector2: return o + Vector2(x, z)
	ok(F.reach([[1, at.call(0, 1.0)]], o, way, 1) == [], "one behind you stands"); ok(F.reach([[1, at.call(0, -2.7)]], o, way, 1) == [], "so does one at 2.7 m"); ok(F.reach([[1, at.call(2.0, -0.1)]], o, way, 1) == [], "and one beside you")
	var four := [[1, at.call(0, -2.4)], [2, at.call(0.5, -1.0)], [3, at.call(-0.4, -1.6)], [4, at.call(0.2, -2.0)]]
	ok(F.reach(four, o, way, 1) == [2], "of four the nearest, %s" % [F.reach(four, o, way, 1)]); ok(F.reach(four, o, way, 3) == [2, 3, 4], "a wide swing takes three, %s" % [F.reach(four, o, way, 3)]); ok(F.reach([[7, o]], o, way, 1) == [7], "and one you stand in"); ok(F.reach([], o, way, 3) == [], "nothing from nothing")
func test_land_wire() -> void:
	var s := sim(); var host := land_of(s); rest(host, s); host.fill(host.bytes()); var guest := NativeLand.new(); guest.fill(host.told()); fires(s); s.fac.add("grove", Vector2i(80, 60), 0); for i in 20: s.fac.add("refinery", Vector2i(60 + i % 5 * 4, -60 + i / 5 * 4), 0)
	var most := 0; var late := NativeLand.new()
	for i in 30:
		dwell(host, s, 2.0); if i == 11: late.fill(host.told())
		var m := host.drain(400); most = maxi(most, m.size()); guest.apply(m); if i >= 11: late.apply(m)
	var off := 0.0; var a := host.bytes(); var b := guest.bytes(); for i in a.size(): off = maxf(off, absf(a[i] - b[i]) / 255.0)
	ok(off <= 0.045, "no cell is off by more than %.3f" % off); ok(most > 0 and most <= 1200, "%d bytes at most" % most); ok(late.bytes() == b, "whoever comes later has the same as those who were there"); host.fix(0.0); var n := 0
	while true:
		var m := host.drain(400); if m.is_empty(): break
		n += m.size() / 3; guest.apply(m)
	ok(guest.bytes() == host.bytes() and n >= 60000, "a great change comes in turns, %d cells" % n)
	for junk: PackedByteArray in [PackedByteArray(), PackedByteArray([1]), PackedByteArray([1, 2, 3, 4])]: guest.fill(junk); NativeLand.new().apply(junk)
	ok(guest.bytes() == host.bytes(), "a map of the wrong size is none"); ok(is_equal_approx(NativeLand.new().at(Vector2.ZERO), 0.45), "unknown land is neither")
## Machines are faster on withered land and get something for nothing on living land.
func test_land_machines() -> void:
	var made := {}
	for v in [0.0, 0.45, 1.0]:
		var s := sim(); var l := land_of(s); l.fix(v); var b := s.fac.add("smelter", Vector2i(20, 0), 0); b.inv = {ore_fe = 100000}; feel(s, l); var o0 := 100000
		for i in 6000: s.fac.tick(0.1); if i % 20 == 0: b.out = {}
		made[v] = [(o0 - b.inv.ore_fe) / 2, s.fac.made.plate]; var f := s.fac.nat.felt(b.id); ok(f.is_equal_approx({0.0: Vector2(1.12, 0), 0.45: Vector2(1, 0), 1.0: Vector2(1, 0.06)}[v]), "feels %s at %.2f" % [f, v])
	ok(absf(float(made[0.0][0]) / made[0.45][0] - 1.12) < 0.01 and absi(made[0.45][0] - 300) <= 1, "crafts withered, in between: %d, %d" % [made[0.0][0], made[0.45][0]]); ok(absi(made[0.0][0] - made[0.0][1]) <= 1 and absi(made[0.45][0] - made[0.45][1]) <= 1, "one for one there")
	ok(absi(made[1.0][0] - made[0.45][0]) <= 1 and absf(float(made[1.0][1]) / made[1.0][0] - 1.06) < 0.005, "living: %d crafts, %d plates" % made[1.0])
	for q in [[1.0, 48.0, 28.8], [0.45, 40.0, 24.0], [0.0, 32.0, 19.2]]:
		var s := sim(); s.storm = 0.0; var l := land_of(s); l.fix(q[0]); s.fac.add("windtrap", Vector2i(20, 0), 0); s.fac.add("belt1", Vector2i(22, 0), 0); s.fac.add("crate", Vector2i(23, 0), 0); s.fac.add("sandpump", Vector2i(20, 8), 0); s.fac.add("belt1", Vector2i(22, 8), 0); s.fac.add("crate", Vector2i(23, 8), 0); s.fac.tick(0.1); var kw := s.fac.gen; s.fac.add("turbine", Vector2i(30, 0), 0); feel(s, l)
		for i in 100: s.fac.tick(0.1)
		var w0: int = s.fac.made.water; var d0: int = s.fac.made.sand; for i in 3000: s.fac.tick(0.1)
		ok(absf((s.fac.made.water - w0) / 5.0 - q[1]) <= 0.4, "a lily gives %.1f a minute at %.2f" % [(s.fac.made.water - w0) / 5.0, q[0]]); ok(absf(s.fac.gen - kw - q[2]) < 0.01, "a wind flower %.1f kW" % (s.fac.gen - kw)); ok(absf((s.fac.made.sand - d0) / 5.0 - 60.0) <= 0.4, "a whelk pump always the same")
	var grown := []; for v in [0.0, 0.45, 1.0]:
		var f := SpiceField.new(Terrain.new(5), 100000.0); f.set_claims([true]); var at := SpiceField.center(f.seek(Data.erg_center(0), [])); f.take(at, 1e9, 0.0); var l := NativeLand.new(); l.fix(v); f.grow_on(0.1, l); grown.append(f.amount_at(at))
	ok(grown[1] > 0.0 and grown[0] == grown[1] and absf(grown[2] / grown[1] - 1.25) < 0.001, "manna comes back %.3f times as fast" % (grown[2] / grown[1]))
	# starved, it begins its next craft from nothing
	var h := sim(); var c := h.fac.add("smelter", Vector2i(20, 0), 0); c.inv = {ore_fe = 2}; for i in 30: h.fac.tick(0.1)
	ok(h.fac.made.plate == 1 and c.prog == 0.0, "one craft, then nothing is under way: %.2f" % c.prog)
## Plates that arrive in this chest in so many seconds.
func _through(s: Sim, d: Factory.B, sec: float) -> int:
	var n := 0
	for i in int(sec):
		d.inv = {}; for k in 10: s.fac.tick(0.1)
		n += d.inv.get("plate", 0)
	return n
## Anything may slow a stream or a machine. The worst of the causes counts, and nothing is left when they are gone.
func test_hinder() -> void:
	var s := sim(); var c := s.fac.add("crate", Vector2i(10, 10), 0); c.inv = {plate = 100000}; var L := []; for i in 20: L.append(s.fac.add("belt1", Vector2i(12 + i, 10), 0))
	var d := s.fac.add("crate", Vector2i(32, 10), 0); var mid: Factory.B = L[9]; var count := func(sec: float) -> int: return _through(s, d, sec)
	count.call(20.0); ok(absi(count.call(60.0) - 120) <= 1, "free"); s.fac.hinder(mid.id, "thorn", 0.5); count.call(20.0); var half: int = count.call(60.0); ok(absi(half - 60) <= 1, "%d of 120 at half" % half)
	s.fac.hinder(mid.id, "frog", 0.0); count.call(20.0); ok(count.call(60.0) == 0 and s.fac.hindered[mid.id] == {thorn = 0.5, frog = 0.0}, "it stands")
	s.fac.hinder(mid.id, "frog", 1.0); count.call(20.0); ok(absi(count.call(60.0) - 60) <= 1, "half again"); s.fac.hinder(mid.id, "thorn", 1.0); count.call(20.0); ok(absi(count.call(60.0) - 120) <= 1 and s.fac.hindered.is_empty(), "free again")
	# goods wait at its end when it is stopped: they do not slip out either
	s.fac.hinder(L[10].id, "blood", 0.0); count.call(30.0); ok(mid.item == "plate" and mid.prog >= 0.0 and s.fac.nat.belt_state(mid.id).y == 1.0, "goods stand at its end"); s.fac.hinder(mid.id, "frog", 0.0); s.fac.hinder(L[10].id, "blood", 1.0); count.call(20.0); ok(mid.item == "plate" and count.call(20.0) == 0, "they stay there")
	s.fac.hinder(mid.id, "thorn", 0.5); s.fac.add("belt2", mid.pos, 0); ok(s.fac.hindered.is_empty(), "a new stream has no old troubles"); count.call(20.0); ok(absi(count.call(60.0) - 120) <= 1, "and runs at full speed"); s.fac.hinder(999999, "thorn", 0.5); ok(s.fac.hindered.is_empty(), "nothing where nothing stands")
	var a := s.fac.add("smelter", Vector2i(20, 0), 0); a.inv = {ore_fe = 100000}; s.fac.hinder(a.id, "locust", 0.1); for i in 6000: s.fac.tick(0.1); if i % 20 == 0: a.out = {}
	ok(absi(100000 - a.inv.ore_fe - 60) <= 2, "%d crafts of 300 at a tenth" % ((100000 - a.inv.ore_fe) / 2))
	# what stands does not work: no power, no fuel, no smoke, and nobody says that it lacks anything
	var g := sim(); g.fac.tick(0.1); var kw := g.fac.draw; var o := g.fac.add("smelter", Vector2i(20, 0), 0); o.inv = {ore_fe = 100000}; var bush := g.fac.add("generator", Vector2i(30, 0), 0); bush.inv = {fuel = 50}; var lily := g.fac.add("windtrap", Vector2i(40, 0), 0); g.fac.add("belt1", Vector2i(42, 0), 0); for i in 20: g.fac.tick(0.1)
	var ids := [o.id, bush.id, lily.id]; var on := func() -> Array: return ids.map(func(k): return k in g.fac.nat.active_ids())
	ok(on.call() == [true, true, true] and g.fac.draw > kw + 5.0, "all at work"); for k in ids: g.fac.hinder(k, "frog", 0.0)
	var fuel: Dictionary = bush.inv.duplicate(); var clock: float = g.fac.nat.status(bush.id).w; for i in 1200: g.fac.tick(0.1)
	ok(on.call() == [false, false, false] and g.fac.draw == kw, "all stand and draw nothing: %.1f, %.1f" % [g.fac.draw, kw]); ok(bush.inv == fuel and g.fac.nat.status(bush.id).w == clock, "and burn nothing"); ok(not ids.any(func(k): return k in g.fac.nat.stuck()), "and lack nothing")
	for k in ids: g.fac.hinder(k, "frog", 1.0)
	for i in 20: g.fac.tick(0.1)
	ok(on.call() == [true, true, true], "and go on")
	# what the bees have saved up belongs to what was made then
	var w := sim(); var l := land_of(w); l.fix(1.0); var m := w.fac.add("assembler", Vector2i(20, 0), 0); w.fac.set_recipe(m, "gear"); feel(w, l); m.inv = {plate = 1000}; while w.fac.made.get("gear", 0) < 16: w.fac.tick(0.1); m.out = {}
	w.fac.set_recipe(m, "motor"); m.inv = {}; for k in Data.RECIPES.motor.input: m.inv = m.inv.merged({k: Data.RECIPES.motor.input[k]}, true)
	for i in 300: w.fac.tick(0.1)
	ok(w.fac.made.get("motor", 0) == 1, "one motor, not two: %d" % w.fac.made.get("motor", 0))
## The land in one tick of a huge base, with 24000 streams and with next to none: what withers, what machines feel, thorns at their cap among
## groves, balms and rooms. No tick may do at once what is meant to take a whole round. What it takes to do that at once is the measure, by the
## same code and in the same moments: any other work gets faster or slower by itself from one processor to the next. Both would get dearer
## together, so there is a plain ceiling, too: 1.5 of the 100 ms a tick has, wide enough for a slow and busy machine.
func test_land_speed() -> void:
	var bases := []; var parts := []
	for streams in [1500, 24000]:
		var s := sim(); s.raid_t = 1e9; for y in 60: for x in 80: s.fac.add("smelter", Vector2i(-160 + x * 4, -120 + y * 4), 0).inv = {ore_fe = 100}
		for i in streams: s.fac.add("belt1", Vector2i(-160 + i % 300, (130 if i < 9000 else 195) + i / 300), 0)
		for i in 60: s.fac.add("grove", Vector2i(-160 + i * 5, 190), 0)
		for i in 20: s.fac.add("repair", Vector2i(-160 + i * 10, 200), 0)
		for k in 12: for q in Factory.kit(Vector2i(-150 + k * 5, 180), 0): s.fac.add(q[0], q[1], q[2])
		s.fac.nat.gen_kw = 1e6; var l: Land = s.parts.land; l.fix(0.0); l._still = false; var all := l._streams(); ok(all.size() == streams, "%d of %d streams wither" % [all.size(), streams])
		for id in all.slice(0, floori(streams * float(Data.LAND.thorn.most))): l._thorn(id)
		var row := []; row.resize(20); row.fill(1 << 40); bases.append([s, l, l.thorns.size()]); parts.append(row)
	var big: Land = bases[1][1]; var s: Sim = bases[1][0]; var whole := NativeLand.new(); whole.grove = big.nat.grove; whole.setup(s.terrain.nat, s.seed); var look := 1 << 40; var land := 1 << 40
	for turn in 12:   # of each part of a round the quickest, or the neighbours on this machine decide
		var t := Time.get_ticks_usec(); big._streams(); look = mini(look, Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec(); whole.settle(s.spice.nat, s.fac.nat, s.spice.fraction(), big._digs); land = mini(land, Time.get_ticks_usec() - t)
		for i in 20: for k in 2:
			var l: Land = bases[k][1]; t = Time.get_ticks_usec(); l.tick(0.1); if i % 10 == 9: l.second()
			parts[k][i] = mini(parts[k][i], Time.get_ticks_usec() - t)
	for q in bases: ok(q[1].thorns.size() >= q[2], "none was lost")
	var more: int = range(20).map(func(i): return parts[1][i] - parts[0][i]).max(); var slow: int = parts[0].max(); var most: int = parts[1].max()
	print("  tick of the land ", slow, " us, of the huge one ", most, ", all of it at once ", land, ". For 22500 streams ", more, " us more, all of them at once ", look, ". Shares ", snappedf(slow / float(land), 0.01), " ", snappedf(more / float(look), 0.01))
	ok(slow < land * 0.5, "a tick does its part of the land: %d us, all of it takes %d" % [slow, land]); ok(more < look * 0.3, "and looks at its part of the streams: %d us more, all of them take %d" % [more, look]); ok(most < 1500, "nor is it dear as a whole: %d us" % most)
## Rust knows as well as the rules whether a tile is indoors.
func test_rooms_twice() -> void:
	var s := sim(); var f := s.fac; for i in 4: for q in Factory.kit(Vector2i(100 + i * 3, 40 + i % 2), i): f.add(q[0], q[1], q[2])
	var same := func(why: String) -> int:
		var inside := 0; var off := 0; for y in range(36, 60): for x in range(96, 125): var t := Vector2i(x, y); inside += int(f.indoors(t)); off += int(f.indoors(t) != f.nat.indoors(x, y))
		ok(off == 0, "%s: %d tiles differ, %d are indoors" % [why, off, inside]); return inside
	var all: int = same.call("four rooms"); ok(all >= 27, "rooms there are"); var door: Factory.B = f.shell.values().filter(func(b): return b.type == "door")[0]; f.remove(door); var less: int = same.call("a doorway is gone"); ok(less < all, "open now"); f.add("door", door.pos, door.rot); ok(same.call("and back") == all, "closed again")
	for k in f.shell.keys().slice(0, 60): if f.shell.has(k): f.remove(f.shell[k]); same.call("one piece less"); if fails: break
	for q in Factory.kit(Vector2i(110, 50), 0): f.suppose(q[0], q[1], q[2])
	f.wake(); same.call("a dream leaves nothing")
## Thorns come as often as they should and no more, slow what runs under them, and go by a blow, a balm or a grove.
func test_land_thorns() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var l: Land = s.parts.land; var L := []; for i in 400: L.append(s.fac.add("belt1", Vector2i(100 + i % 40, 40 + i / 40 * 2), 0))
	l.fix(0.0); var grew := 0; for i in 2400: l.second(); grew += l.clear(l.thorns.keys())
	ok(grew >= 39 and grew <= 41, "%d in 40 minutes, 40 wanted" % grew); var most := 0; for i in 4800: l.second(); most = maxi(most, l.thorns.size())
	ok(most == 24, "never more than 24: %d" % most); ok(l.thorns.keys().all(func(id): return s.fac.hindered[id] == {thorn = 0.5}), "each slows its stream"); l.clear(l.thorns.keys()); ok(l.thorns.is_empty() and s.fac.hindered.is_empty(), "all gone, all free")
	l.fix(0.3); for i in 2400: l.second()
	ok(l.thorns.is_empty(), "none before the land is withered"); var few := sim(); for i in 16: few.fac.add("belt1", Vector2i(100 + i, 40), 0)
	few.parts.land.fix(0.0); for i in 3600: few.parts.land.second()
	ok(few.parts.land.thorns.is_empty(), "and none over sixteen streams"); l.fix(0.0)
	# indoors nothing grows, nor within reach of a grove
	var hall := sim(); for q in Factory.kit(Vector2i(100, 40), 0): hall.fac.add(q[0], q[1], q[2])
	for x in 3: hall.fac.add("belt1", Vector2i(100 + x, 41), 0); hall.fac.add("belt1", Vector2i(100 + x, 48), 0)
	hall.parts.land.fix(0.0); for i in 20: hall.parts.land.tick(0.1)
	ok(hall.parts.land._dry == hall.parts.land._streams(), "a round in twenty parts finds the same streams"); var free: Array = Array(hall.parts.land._streams()).map(func(id): return hall.fac.all[id].pos.y); ok(free == [48, 48, 48], "streams under a roof are safe: %s" % [free])
	# a blow
	for i in 5: l._thorn(L[i].id)
	var ids := L.slice(0, 5).map(func(b): return b.id); var p: Sim.P = s.players[1]; p.pos = s.terrain.at(L[2].center() + Vector2(0, 20)); s.request(1, "thorns", [ids]); ok(l.thorns.size() == 5, "not from 20 m"); p.pos = s.terrain.at(L[2].center() + Vector2(0, 5)); s.request(1, "thorns", [ids]); ok(l.thorns.size() == 2, "three at once, %d left" % l.thorns.size())
	for junk in [[], ["x"], [[null, "x", -1, 1e9, {}]], [ids[4]], [{}]]: s.request(1, "thorns", junk)
	ok(l.thorns.size() == 2, "nonsense clears none"); p.vehicle = 5; s.request(1, "thorns", [[ids[4]]]); p.vehicle = 0; p.on = -2; s.request(1, "thorns", [[ids[4]]]); p.on = 0; p.worm = 5; s.request(1, "thorns", [[ids[4]]]); p.worm = 0; ok(l.thorns.size() == 2, "nor from a seat or a shoulder"); s.request(1, "thorns", [[ids[4], ids[4]]]); ok(l.thorns.size() == 1, "one by one, too")
	# goods
	var c := s.fac.add("crate", Vector2i(100, 80), 0); c.inv = {plate = 100000}; var way := []; for i in 12: way.append(s.fac.add("belt1", Vector2i(102 + i, 80), 0))
	var d := s.fac.add("crate", Vector2i(114, 80), 0); _through(s, d, 20.0); var full := _through(s, d, 60.0); l._thorn(way[6].id); _through(s, d, 20.0); var half := _through(s, d, 60.0); ok(absi(full - 120) <= 1 and absi(half - 60) <= 1, "%d goods pass, %d under a thorn" % [full, half])
	# a balm, with and without power
	l._thorn(L[399].id); s.fac.add("repair", Vector2i(108, 84), 0); run(s, 2.0); ok(not l.thorns.has(way[6].id) and l.thorns.has(L[399].id), "a balm clears those in its reach"); var dark := Sim.new(5); var b := dark.fac.add("belt1", Vector2i(100, 40), 0); dark.fac.add("repair", Vector2i(102, 40), 0); dark.parts.land.fix(0.0); dark.parts.land._thorn(b.id); run(dark, 3.0); ok(dark.parts.land.thorns.has(b.id), "without power it does not")
	dark.fac.add("grove", Vector2i(106, 40), 0); run(dark, 1.0); ok(dark.parts.land.thorns.is_empty() and dark.parts.land._streams().is_empty(), "a grove does"); s.fac.add("grove", Vector2i(120, 48), 0); l.second(); l.clear(l.thorns.keys()); for i in 4800: l.second(); ok(l.thorns.keys().all(func(id): return s.fac.all[id].center().distance_to(Vector2(242, 98)) > 26.0), "none within its 26 m")
	ok(l.thorns.size() > 3, "but elsewhere, %d" % l.thorns.size())
## On the seventh day the land has rest too: works that stand still give off no smoke, nothing digs and no thorn grows. What heals goes on.
func test_land_rests() -> void:
	var s := morning(1); var l: Land = s.parts.land; var here := Vector2(300, 0); fires(s); s.fac.add("grove", Vector2i(80, 60), 0); var field := Vector2(162, 122); for i in 60: s.fac.add("belt1", Vector2i(140 + i % 20, 10 + i / 20), 0)
	l.fix(0.0); l._still = false; run(s, 0.1); var made: int = l.thorns.size(); ok(l._dry.size() > 40, "%d streams on withered land" % l._dry.size()); run(s, 60.0); ok(l.at(here) < 0.1, "a day like any other: %.2f by the fires" % l.at(here)); var by: float = l.at(field); ok(by > 0.05, "%.2f by the grove" % by)
	s.parts.sabbath._take_back(Sabbath.KEY); l._due = 0.95; s.parts.sabbath.begin(); made = l.thorns.size(); var due := l._due; run(s, 60.0); ok(l.at(here) > 0.09, "no smoke: %.2f" % l.at(here)); ok(l.at(field) > by + 0.08, "the grove goes on: %.2f" % l.at(field)); ok(l.thorns.size() == made and l._due == due, "no thorn grows")
	var id: int = l._dry[0]; if not l.thorns.has(id): l._thorn(id)
	s.players[1].pos = s.terrain.at(s.fac.all[id].center()); s.request(1, "thorns", [[id]]); ok(not l.thorns.has(id), "but they can be cut")
	var h := s.spawn("harvester", Vector2(-300, 100)); h.dig = true; h.t = 1.0; l._look(); ok(l._digs.is_empty(), "nothing digs"); s.parts.sabbath._end(false); l._look(); ok(l._digs.size() == 4, "until they work on"); h.sub = "lent"; l._look(); ok(l._digs.is_empty(), "a lowered drum in the derby is no digging")
	h.sub = ""; h.dig = false; var top: float = l.at(here); run(s, 30.0); ok(l.at(here) < top, "and it withers again: %.2f from %.2f" % [l.at(here), top])

## Each tick asks a tenth of the thorns, whenever their reason to go came, and ten ticks all of them.
func test_land_thorns_in_turns() -> void:
	for why in ["no stream left", "a balm", "a balm that gets power"]: for before in [0, 3, 10]:
		var s := sim(); var l: Land = s.parts.land; var L := []; for i in 100: L.append(s.fac.add("belt1", Vector2i(100 + i % 10, 40 + i / 10), 0))
		s.fac.nat.gen_kw = 100.0 if why != "a balm that gets power" else 0.0; if why == "a balm that gets power": s.fac.add("repair", Vector2i(110, 44), 0)
		for b in L: l._thorn(b.id)
		for i in before: l.tick(0.1)
		ok(l.thorns.size() == 100, "%s: none goes without a reason" % why); s.fac.nat.gen_kw = 100.0
		if why == "a balm": s.fac.add("repair", Vector2i(110, 44), 0)
		for b in L if why == "no stream left" else []: s.fac.remove(b)
		var left := [100]; for i in 10: l.tick(0.1); left.append(l.thorns.size())
		var steps := range(10).map(func(i): return left[i] - left[i + 1]); ok(steps[0] >= 5 and steps.max() <= 20 and left[10] == 0, "%s after %d ticks: %s go" % [why, before, steps])
func test_land_thorns_saved() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var l: Land = s.parts.land; var L := []; for i in 40: L.append(s.fac.add("belt1", Vector2i(100 + i, 40), 0))
	fires(s); l.settle(); run(s, 4.0); l._thorn(L[3].id); l._thorn(L[9].id); l.told = true; var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var m: Land = t.parts.land; m._open()
	ok(m.thorns == l.thorns and m.told and t.fac.hindered == s.fac.hindered and t.fac.hindered.size() == 2, "the same thorns, and they still slow"); ok(m.nat.bytes() == l.nat.bytes(), "the same land"); ok(m.nat.drain(65536).is_empty(), "and nothing to tell"); var u := Sim.from_save(bytes_to_var(var_to_bytes(Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))).to_save()))); u.parts.land._open(); ok(u.parts.land.thorns == l.thorns and u.parts.land.nat.bytes() == l.nat.bytes(), "saved again before its first tick, too")
	var said := []; s.emit = func(k, d, _p = 0): if k == "thorns": said.append(d)
	s._kill_building(L[3], false); run(s, 1.1); ok(not l.thorns.has(L[3].id) and said == [[PackedInt32Array(), PackedInt32Array([L[3].id])]] and s.fac.hindered.keys() == [L[9].id], "a stream takes its thorn with it: %s" % [said])
	said.clear(); s.fac.add("belt2", L[9].pos, 0); run(s, 1.1); ok(l.thorns.is_empty() and s.fac.hindered.is_empty() and said.size() == 1, "and so does one that is laid over it")
	var good: PackedByteArray = s.to_save().parts.land.life; ok(good.size() == 65536 and good == l.nat.bytes(), "handed over as it is, whoever writes it packs it: %d" % good.size())
	var older: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); older.parts.land.life = good.compress(FileAccess.COMPRESSION_ZSTD); var v := Sim.from_save(older); v.parts.land._open(); ok(v.parts.land.nat.bytes() == good, "one that packed it itself opens, too")
	for junk in [{}, {life = PackedByteArray([1, 2, 3, 4, 5]), thorns = ["x", -1, 1e9]}, {life = 7, thorns = 7}, {life = "x", thorns = [null, [], L[0].id], told = "x"}, {life = PackedByteArray([1, 2, 3]).compress(FileAccess.COMPRESSION_ZSTD), thorns = {}}, {life = good, thorns = PackedInt32Array([-5])}]:
		var o := Sim.new(5); var b := o.fac.add("smelter", Vector2i(100, 40), 0, L[0].id); o.parts.land.take(junk); run(o, 1.0); ok(o.parts.land.thorns.is_empty() and o.parts.land.nat.bytes().size() == 65536 and o.fac.all.has(b.id), "nonsense: %s" % [junk.keys()])
## A world from before there was a land opens with land at rest: neither dead nor empty.
func test_land_old_world() -> void:
	var s := sim(); s.join(1, "A"); fires(s); for i in 200: s.fac.add("belt1", Vector2i(130 + i % 40, 8 + i / 40), 0)
	for i in 5: s.fac.add("shrine", Vector2i(-200 + i * 5, 200), 0)
	run(s, 3.0); var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.parts.erase("land"); var t := Sim.from_save(d); ok(t.pilgrims() == 50, "its shrines are not empty while it opens"); t.join(1, "A"); var hi: Dictionary = t.welcome(1).parts.land; var want := land_of(t); rest(want, t)
	var got: PackedByteArray = hi.life.decompress(65536, FileAccess.COMPRESSION_ZSTD); ok(got.size() == 65536 and got == want.bytes() and hi.thorns.is_empty(), "who joins gets land at rest"); ok(t.parts.land.at(Vector2(300, 0)) < 0.25 and t.parts.land.at(Vector2(300, 120)) > 0.65, "withered at the fires and alive elsewhere")
	run(t, 1.0); ok(t.parts.land.thorns.is_empty() and t.pilgrims() == 50, "no thorn in the first second, pilgrims stay"); ok(is_equal_approx(t.fac.nat.felt(t.fac.of("crafter")[0].id).x, 1.12), "its machines feel it"); ok(t.parts.land.level() == want.level, "water")
## What the part says is enough for a guest to know the same land, and it says nothing while nothing changes.
func test_land_told() -> void:
	var s := Sim.new(5); s.raid_t = 1e9; s.join(1, "A"); var said := []; s.emit = func(k, d, _p = 0): if k == "land": said.append(d[0])
	run(s, 6.0); ok(said.is_empty(), "land at rest is not talked about"); var g := NativeLand.new(); g.fill((s.welcome(1).parts.land.life as PackedByteArray).decompress(65536, FileAccess.COMPRESSION_ZSTD)); fires(s); var h := s.spawn("harvester", Vector2(-300, 0)); h.dig = true; h.t = 1.0; h.state = "stage"
	run(s, 60.0); for m in said: g.apply(m)
	var a: PackedByteArray = s.parts.land.nat.bytes(); var b := g.bytes(); var off := 0; for i in a.size(): off = maxi(off, absi(a[i] - b[i]))
	ok(said.size() > 3 and said.size() <= 30 and off <= 11, "%d messages, no cell off by more than %d of 255" % [said.size(), off]); ok(g.at(Vector2(300, 0)) < 0.85 and g.at(Vector2(-300, 0)) < 0.85, "smoke and digging: %.2f, %.2f" % [g.at(Vector2(300, 0)), g.at(Vector2(-300, 0))])
	s.parts.land.fix(0.0); g.apply(said[-1]); ok(g.at(Vector2(500, 500)) == 0.0, "all of it at once when it is set by hand"); s.parts.land.fix(-1.0); g.apply(said[-1]); ok(absf(g.at(Vector2(500, 500)) - s.parts.land.at(Vector2(500, 500))) <= 0.045, "and when it lives again")
	# others have a say in it
	var gift := Mods_.new(); gift.m = {land_heal = 2.0, dry_gift = 0.0}; s.add_part("said", gift); s.parts.land.fix(-1.0); var f: Factory.B = s.fac.of("crafter")[0]; ok(s.fac.nat.felt(f.id) == Vector2(1, 0), "no gift of withered land"); var was: PackedByteArray = s.parts.land.nat.bytes()
	for b2 in s.fac.of("crafter").duplicate(): s.fac.remove(b2)
	h.dig = false; run(s, 30.0); var k := s.spice.nat.index_of(Vector2(300, 4)); ok(absi(s.parts.land.nat.bytes()[k] - was[k] - 25) <= 3, "it heals twice as fast: %d of 255 in 30 s" % (s.parts.land.nat.bytes()[k] - was[k]))
## Living land spares your water and mends you. Withered land takes water in the shade and on rock, by day.
func test_land_people() -> void:
	var s := sim(); s.gear = {}; var p := s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; var l: Land = s.parts.land; var open := s.terrain.at(Data.erg_center(0)); var rock := Vector3.INF
	for i in 400: var q := s.terrain.at(Vector2.from_angle(i * 2.4) * (60.0 + i * 0.1)); if s.terrain.is_rock(q.x, q.z): rock = q; break
	var drinks := func(at: Vector3, v: float, clock := 0.5) -> float: l.fix(v); s.clock = clock; p.pos = at; p.water = 80.0; s._suits(); run(s, 10.0); return 80.0 - p.water
	for q in [[open, 1.0, 1.0], [open, 0.45, 2.0], [open, 0.0, 2.0], [rock, 0.0, 2.0], [rock, 0.45, 0.0], [rock, 1.0, 0.0]]: var n: float = drinks.call(q[0], q[1]); ok(absf(n - q[2]) < 0.05, "%s at %.2f takes %.2f, %.1f wanted" % ["rock" if q[0] == rock else "open ground", q[1], n, q[2]])
	ok(drinks.call(rock, 0.0, 0.0) == 0.0, "nights are free"); ok(drinks.call(s.terrain.at(Vector2(14, 0)), 0.0) <= 0.0, "a well is a well"); p.vehicle = 99; ok(drinks.call(rock, 0.0) == 0.0, "and who drives is out of it"); p.vehicle = 0
	var hall := Factory.kit(Vector2i(40, 40), 0); for q in hall: s.fac.add(q[0], q[1], q[2])
	var room := Vector3(83, 0, 83); room.y = s.fac.level_at(Vector2i(41, 41)) + 0.1; ok(drinks.call(room, 0.0) == 0.0 and p.inside, "nothing falls in a room")
	var hurt := func(at: Vector3, v: float, hp: float, water: float) -> float: l.fix(v); s.clock = 0.0; p.pos = at; p.hp = hp; p.water = water; p.hurt_t = 99.0; s._suits(); run(s, 10.0); return p.hp
	ok(absf(hurt.call(open, 1.0, 50.0, 90.0) - 60.0) < 0.2, "living land mends right after a blow"); ok(hurt.call(open, 0.45, 50.0, 90.0) == 50.0 and hurt.call(open, 0.0, 50.0, 90.0) == 50.0, "other land does not"); ok(hurt.call(open, 1.0, 99.0, 90.0) == Data.PLAYER_HP, "no more than whole")
	var dry: float = hurt.call(open, 1.0, 35.0, 0.0); ok(dry == Data.WATER.weak_hp, "without water it stops at %.0f" % dry); run(s, 5.0); ok(p.hp == Data.WATER.weak_hp, "and stays there")
func test_land_shrines() -> void:
	var s := sim(); for i in 5: s.fac.add("shrine", Vector2i(100 + i * 4, 40), 0)
	for q in [[0.45, 50], [1.0, 50], [0.0, 25], [0.45, 50]]: s.parts.land.fix(q[0]); ok(s.pilgrims() == q[1], "%d pilgrims at %.2f" % [s.pilgrims(), q[0]])
	s.parts.land.fix(0.35); ok(s.pilgrims() in [35, 40], "between, half way: %d" % s.pilgrims()); var n := s.pilgrims(); s._count_buildings(); ok(s.pilgrims() == n, "however often they are counted")
	ok(NativeLand.dry(Data.LAND.neither) == 0.0 and NativeLand.green(Data.LAND.neither) == 0.0 and NativeLand.dry(Data.LAND.neither - 0.02) > 0.0 and NativeLand.green(Data.LAND.neither + 0.02) > 0.0, "both know the middle"); ok(is_equal_approx(NativeLand.new().at(Vector2.ZERO), Data.LAND.neither), "and unknown land is there")
## An old world whose shrines stand between its smelters: half of the pilgrims stay, the crew hears once what brings the others back, and nobody
## gets the achievement for those who are not there.
func test_land_shrines_smoke() -> void:
	var s := sim(); for i in 5: s.fac.add("shrine", Vector2i(-200 + i * 7, 200), 0); s.fac.add("smelter", Vector2i(-200 + i * 7, 196), 0); s.fac.add("smelter", Vector2i(-200 + i * 7, 204), 0)
	s._count_buildings(); var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.parts.erase("land"); var said := []; var heard := func(m, q, _to = 0): if m == "ach" or m == "toast" and "pilgrim" in str(q[0]).to_lower(): said.append(q if m == "ach" else q[0])
	var t := Sim.from_save(d); t.raid_t = 1e9; t.emit = heard; t.join(1, "A"); t.welcome(1); ok(t.pilgrims() == 25, "from the first moment: %d" % t.pilgrims()); run(t, 6.0); ok(t.pilgrims() == 25, "%d of 50 stay" % t.pilgrims()); ok(said.size() == 1 and "grove" in str(said[0]).to_lower(), "said once: %s" % [said])
	var u := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); u.raid_t = 1e9; u.emit = heard; said.clear(); u.join(1, "A"); run(u, 6.0); ok(u.pilgrims() == 25 and said.is_empty(), "and not again after a load: %d, %s" % [u.pilgrims(), said]); u.parts.land.fix(1.0); ok(u.pilgrims() == 50, "all of them on living land"); u.parts.land.fix(0.0); ok(said.filter(func(q): return q != "pilgrims").is_empty(), "nor when they leave again")
	var w := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); w.fac.remove(w.fac.of("shrine")[0]); ok(w.pilgrims() <= 50, "taken down before it opens")

# ---------------------------------------------------------------- the multitude
## Living land with n shrines in a row, 8 m from each other.
func shrines(s: Sim, n: int) -> Array:
	s.parts.land.fix(1.0); var l := []; for i in n: l.append(s.fac.add("shrine", Vector2i(20 + i * 4, 20), 0))
	s._count_buildings(); return l
func quiet_sim(names: Array) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; for i in names.size(): s.join(i + 1, names[i])
	return s
func test_multitude_leader() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude
	s.happen("worm_ridden", "A"); run(s, 1.1); ok(m.best == "A", "20 to 0 leads"); s.happen("called", "B", ["A"]); run(s, 1.1); ok(m.best == "A", "25 to 20 is no lead of 10, the old one stays")
	m.praise("B", 10.0); run(s, 1.1); ok(m.best == "B", "now it is"); var had: float = m.love.B; run(s, 1200.0); ok(absf(m.love.B - had * 0.5) < 0.1 and absf(m.love.B - 17.5) < 0.2, "half in 20 minutes: %f" % m.love.B)
	s.leave(2); ok(m.best == "", "whoever leaves leads nobody"); run(s, 1.1); ok(m.best != "B", "nor a second later"); s.happen("friend_sold", "B", ["A"]); ok(m.love.A < 0.0, "being sold costs 20")
	s.join(2, "B"); run(s, 1.1); ok(m.best == "B", "they remember whoever comes back"); m.love.B = 9.9; run(s, 1.1); ok(m.best == "", "but nobody whose deeds are faint"); m.love = {A = 0.505, B = -0.505}; run(s, 60.0); ok(m.love.is_empty(), "and in the end all is forgotten: %s" % m.love)
	m.love = {A = 12.0}; run(s, 1.1); ok(m.best == "A", "alone it takes ten"); m.love = {A = 20.0, B = 28.0}; run(s, 1.1); ok(m.best == "A", "eight more change nothing"); s.players[1].dead = 5.0; run(s, 1.1); ok(m.best == "A", "nor does a fall")
func test_multitude_points() -> void:
	var s := quiet_sim(["A", "B"]); var at: Vector2 = shrines(s, 1)[0].center(); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; run(s, 1.1); var P: Dictionary = Data.MULTITUDE.points
	var gives := func(what: String, who: String, data: Array, whom: String) -> float: m.love.clear(); s.happen(what, who, data); return m.love.get(whom, 0.0) if m.love.size() <= 1 else NAN
	ok(gives.call("worm_ridden", "A", [], "A") == P.worm_ridden and gives.call("called", "A", ["B"], "A") == P.called and gives.call("friend_sold", "A", ["B"], "B") == P.sold and gives.call("friend_sold", "", ["B"], "B") == P.sold, "told of far away")
	for q in [[59.0, 1.0], [61.0, 0.0]]: a.pos = s.terrain.at(at + Vector2(q[0], 0)); for k in ["parry", "fed"]: ok(gives.call(k, "A", [], "A") == P[k] * q[1], "%s at %d m" % [k, q[0]])
	a.pos = s.terrain.at(at + Vector2(50, 0)); b.pos = s.terrain.at(at + Vector2(0, 45)); ok(gives.call("rank", "", [3], "B") == P.rank, "a rank is theirs who stands nearer"); b.dead = 9.0; ok(gives.call("rank", "", [3], "A") == P.rank, "and lives"); b.dead = 0.0
	# a raid is theirs who felled most, by blows that count for the raid alone
	var fell := func(kind: String, peer: int) -> void: s.hurt_enemy(s.spawn("enemy", Vector2(300, 300), kind), 1e6, peer)
	m.love.clear(); fell.call("raider", 2); s.happen("raid", "", [0]); for p in [1, 1, 1, 2, 2, 0, 0, 0, 0]: fell.call("raider", p)
	ok(m.love.is_empty(), "raiders are no champions"); s.happen("raid_won"); ok(m.love == {A = P.raid_won}, "three to two, and what nobody struck is nobody's: %s" % m.love); s.happen("raid_won"); ok(m.love == {A = P.raid_won}, "once")
	m.love.clear(); s.happen("raid", "", [0]); fell.call("raider", 1); fell.call("duelist", 2); s.happen("raid_won"); ok(m.love == {A = P.raid_won, B = P.raid_won}, "as many each: %s" % m.love)
	m.love.clear(); s.happen("raid", "", [0]); fell.call("raider", 1); s.happen("raid_lost"); s.happen("raid_won"); ok(m.love.is_empty(), "nothing for a raid that was lost"); fell.call("champion", 1); fell.call("champion", 0); ok(m.love == {A = P.felled}, "a champion counts by itself: %s" % m.love)
	m.love.clear(); s.parts.scapegoat.goat = "B"; s.parts.scapegoat.time_left = 100.0; run(s, 3.1); ok(absf(m.love.B - P.goat) < 0.1 and m.love.size() == 1, "whoever bears the blame, once: %s" % m.love); s.parts.scapegoat.goat = ""; run(s, 1.1); ok(m.love.size() == 1, "and nobody when the horns fall")
	m.love.clear(); for what in ["raid", "felled", "raid_won", "parry", "friend_sold", "fed"]: s.happen(what)
	ok(m.love.is_empty(), "nothing told of nobody")
func test_multitude_top() -> void:
	var s := quiet_sim(["A", "B"]); var l := shrines(s, 24); var m: Multitude = s.parts.multitude; s.storage.canned = 240; m._gather()
	for b: Factory.B in l: s.players[1].pos = s.terrain.at(b.center() + Vector2(0, -5)); s.request(1, "feed", [b.id])
	ok(m.love.A == 100.0 and s.storage.canned == 0, "24 shrines fed are worth 100 and no more: %s" % m.love); m.take({love = {A = 5000.0, B = -40.0}}); ok(m.love == {A = 100.0, B = -40.0}, "nor does a save hold more")
func test_multitude_walk() -> void:
	var s := quiet_sim(["A", "B"]); var l := shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var way := func(x: float) -> void: a.pos = s.terrain.at(l[0].center() + Vector2(x, 0))
	var go := func(to: Vector2) -> void: while a.p2() != to: a.pos = s.terrain.at(a.p2().move_toward(to, 20.0)); s.tick()   # nobody follows whoever is somewhere else at once
	b.pos = s.terrain.at(Vector2(-60, 0)); m.praise("A", 1000.0); way.call(-31.0); run(s, 2.1); ok(m.best == "A" and m.lead == 0 and m.followers() == 0, "not from 31 m"); way.call(-29.0); run(s, 0.6); ok(m.lead == 1 and m.from == PackedInt32Array([0]) and m.followers() == 10, "from 29 they do"); var t := m.since; ok(absf(s.time - t) < 0.6, "since then")
	for i in 6: way.call(i * 8.0); run(s, 0.6)
	ok(m.lead == 1 and m.followers() == 50 and m.from.size() == 5 and m.since == t, "50 of 60 and no more: %s" % m.from); go.call(Vector2(-60, 0)); run(s, 5.0); ok(m.followers() == 50, "also far from their shrines")
	run(s, t + 719.0 - s.time); ok(m.lead == 1, "for 12 minutes"); run(s, 1.6); ok(m.lead == 0 and m.from.is_empty() and m.since == 0.0, "and no longer"); way.call(0.0); run(s, 177.5); ok(m.lead == 0, "then they rest"); run(s, 3.5); ok(m.lead == 1, "for three minutes")
	# each of these ends it at once, and for ten seconds they do not begin again
	var again := func(what: String, undo: Callable) -> void: ok(m.lead == 1, "before " + what); run(s, 0.6); ok(m.lead == 0, what + " ends it"); undo.call(); run(s, 8.0); ok(m.lead == 0, "a pause after " + what); run(s, 3.0); ok(m.lead == 1, "and then again after " + what)
	var far := func() -> void: way.call(-20.0); run(s, 0.6)
	var h := s.spawn("harvester", a.p2()); a.vehicle = h.id; h.driver = 1; again.call("a harvester", func(): s._exit(a); s.ents.erase(h.id)); var w := s.spawn("worm", Vector2(500, 500)); w.state = "ride"; w.t = -1e9; a.worm = w.id; w.driver = 1; again.call("a serpent", func(): a.worm = 0; s.ents.erase(w.id); way.call(0.0))
	ok(s.hold(a, -2, 3), "carried"); again.call("a shoulder", func(): s.let_go(a); way.call(0.0)); a.dead = 0.55; again.call("a fall", func(): a.dead = 0.0; way.call(0.0)); s.parts.games.phase = "run"; s.parts.games.who = {1: {ent = 0}}; ok(s.parts.games.plays(a), "in a game"); run(s, 0.0)
	m._walk(); ok(m.lead == 0, "a game ends it"); s.parts.games.phase = ""; s.parts.games.who = {}; run(s, 11.0); ok(m.lead == 1, "after it they come again"); s.parts.land.fix(0.2); run(s, 0.6); ok(m.lead == 0, "withered land ends it"); s.parts.land.fix(1.0); run(s, 12.0); ok(m.lead == 1, "until it lives")
	far.call(); go.call(l[0].center() + Vector2(-90, 0)); var foe := func(x: float) -> Sim.Ent: var e := s.spawn("enemy", a.p2() + Vector2(-x, 0), "raider"); e.hp = 1e9; e.maxhp = 1e9; e.state = "stagger"; e.t = -1e9; return e
	var e: Sim.Ent = foe.call(41.0); run(s, 1.1); ok(m.lead == 1 and not m.alarm, "a raider 41 m away does not"); s.ents.erase(e.id); e = foe.call(39.0); run(s, 0.6); ok(m.lead == 0 and not m.alarm, "39 m do"); s.ents.erase(e.id)
	run(s, 11.0); way.call(-20.0); run(s, 0.6); ok(m.lead == 1, "again"); e = foe.call(0.0); e.pos = l[5].center() + Vector2(0, 59); a.pos = s.terrain.at(l[0].center() + Vector2(-60, 0)); run(s, 0.6); ok(m.alarm and m.lead == 0, "somebody near a shrine drives all of them in"); s.ents.erase(e.id); run(s, 4.0); ok(m.alarm, "for a while"); run(s, 2.0); ok(not m.alarm, "not for long")
	e = s.spawn("enemy", l[5].center() + Vector2(0, 61), "raider"); e.state = "stagger"; e.t = -1e9; e.hp = 1e9; run(s, 1.0); ok(not m.alarm, "61 m are far enough"); s.ents.erase(e.id); for q in [["emerge", "", true], ["circle", "young", false], ["ride", "", false]]: m._calm = 0.0; e = s.spawn("worm", l[2].center(), q[1]); e.state = q[0]; m._walk(); ok(m.alarm == q[2], "a serpent %s %s" % q.slice(0, 2)); s.ents.erase(e.id)
	# another leads, a shrine goes, the leader goes
	m._calm = 0.0; m._rest = 0.0; way.call(0.0); run(s, 1.1); ok(m.lead == 1 and m.followers() > 10, "ten of each shrine near them: %s" % m.from); s.fac.remove(l[0]); run(s, 1.1); ok(m.shrines.size() == 5 and 0 in m.from and m.from.size() == m._with.size() and m._with.all(func(id): return id in m._ids), "those of a shrine that is gone go, the others are found anew: %s" % m.from)
	b.pos = a.pos; m.love = {A = 60.0, B = 100.0}; run(s, 1.6); ok(m.lead == 2, "they change without a pause"); s.leave(2); ok(m.lead == 0 and m.from.is_empty(), "nobody walks behind whoever left"); run(s, 1.6); ok(m.lead == 1, "and the next one leads")
	s.parts.sabbath.begin(); run(s, 2.0); ok(s.resting() and m.lead == 1, "the day of rest ends nothing")
	# where they went, for whoever joins now
	a.yaw = 0.0; for i in 60: a.pos = s.terrain.at(l[1].center() + Vector2(-15 + i * 0.4, 0)); s.tick()
	for i in 30: a.pos = s.terrain.at(l[1].center() + Vector2(9, -i * 0.4)); s.tick()
	a.yaw = 2.0; run(s, 3.0); var h2: Dictionary = m.hello(b); var q: PackedVector2Array = h2.way; ok(q.size() == Multitude.WAY and q[0].distance_to(a.p2()) < 0.6 and q[-1].x < q[0].x - 5.0 and absf(q[-1].y - l[1].center().y) < 0.1, "their way round the corner: %s" % q)
	var gap := 0.0; for i in q.size() - 1: gap = maxf(gap, q[i].distance_to(q[i + 1])); ok(gap < 1.0 and h2.m == m._multi(), "point by point: %f" % gap)
	a.pos = s.terrain.at(a.p2() + Vector2(35, 0)); s.tick(); ok(m.lead == 0 and not m.hello(b).has("way"), "whoever is set down elsewhere walks alone")
func test_multitude_goods() -> void:
	var s := quiet_sim(["A"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var hub := s.fac.home(); var reach: float = hub.def.reach
	var stand := func(gap: float) -> void: a.pos = s.terrain.at(hub.center() + Vector2(0, -reach - gap)); m._way = PackedVector2Array([a.p2()])
	var begin := func(n: int) -> void: m.love = {A = 1000.0}; m.best = "A"; m._rest = 0.0; m._look = 0.0; m._haul = 0.0; m._gather(); m._with = m._ids.slice(0, n / 10); m._join(null); m.lead = 1 if n else 0; m.since = s.time; ok(m.followers() == n, "%d walk along" % n)
	var got := []; s.emit = func(what, d, _to = 0): if what == "bring": got.append(d)
	stand.call(79.0); begin.call(20); a.pack = {plate = 23, wire = 9}; s.storage.plate = 100; s.storage.wire = 100; var sum := func() -> int: return a.load() + s.storage.plate + s.storage.wire
	for i in 40: s.tick(); if sum.call() != 232: ok(false, "%d of 232 after %d ticks" % [sum.call(), i]); break
	ok(got.size() == 2 and a.pack.is_empty() and s.storage.plate == 123 and s.storage.wire == 109, "all of it after 4 s: %s" % [a.pack]); ok(got[0] == ["plate", 20, hub.center()] and got[1] == ["wire", 12, hub.center()], "first twenty, then what is left, by twelve of them: %s" % [got])
	begin.call(20); a.pack = {plate = 23, wire = 9}; run(s, 2.0); ok(a.pack == {plate = 3, wire = 9}, "one each: %s" % a.pack)
	# full stores, and stores with room for five
	begin.call(50); got.clear(); s.storage.plate = int(s._cap) - 5; s.storage.wire = int(s._cap) + 40; a.pack = {plate = 23, wire = 9}; run(s, 6.1); ok(a.pack == {plate = 18, wire = 9} and s.storage.plate == int(s._cap) and s.storage.wire == int(s._cap) + 40 and got == [["plate", 5, hub.center()]], "five go and nothing is lost: %s %s" % [a.pack, got])
	s.storage.plate = 0; s.storage.wire = 0; got.clear(); begin.call(0); m.best = ""; m.love.clear(); run(s, 4.0); ok(a.pack == {plate = 18, wire = 9} and got.is_empty(), "nobody, nothing"); begin.call(50); stand.call(81.0); run(s, 4.0); ok(a.load() == 27 and m.lead == 1, "too far from the stores"); stand.call(10.0); s.parts.sabbath.begin(); run(s, 4.0); ok(a.load() == 27 and m.lead == 1, "nor on the day of rest"); s.parts.sabbath._end(false); run(s, 2.1); ok(a.pack.is_empty() and s.storage.plate == 18, "then they do")
## What somebody took out of a store stays with them, what they gathered goes, also when it is the same thing.
func test_multitude_own() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var hub := s.fac.home(); a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) + 2.0)); s.players[2].pos = a.pos
	var begin := func() -> void: m.love = {A = 100.0}; m.best = "A"; m._rest = 0.0; m._look = 0.0; m._haul = 0.0; m._gather(); m._with = m._ids.slice(0, 5); m._join(null); m._way = PackedVector2Array([a.p2()]); m.lead = 1; m.since = s.time
	s.storage.plate = 100; s.storage.wire = 100; begin.call(); s.request(1, "withdraw", ["plate", 20]); run(s, 6.1); ok(a.pack == {plate = 20} and s.storage.plate == 80, "what they took out stays: %s" % a.pack)
	a.pack.plate += 7; a.pack.wire = 4; run(s, 2.1); ok(a.pack == {plate = 20} and s.storage.plate == 87 and s.storage.wire == 104, "what they gathered goes: %s" % a.pack); s.request(1, "withdraw", ["plate", 5]); run(s, 2.1); ok(a.pack == {plate = 25}, "more of it: %s" % a.pack)
	a.pack.plate -= 10; run(s, 0.2); a.pack.plate += 6; run(s, 4.0); ok(a.pack == {plate = 15}, "used up is forgotten: %s" % a.pack); s.request(1, "deposit", []); a.pack = {plate = 9}; run(s, 2.1); ok(a.pack.is_empty() and m._own.is_empty(), "and so is what they put in: %s" % a.pack)
	s.request(1, "withdraw", ["plate", 8]); run(s, 1.0); m._end(0.0); run(s, 1.0); begin.call(); a.pack.plate += 5; run(s, 4.1); ok(a.pack == {plate = 8}, "also when they walk alone for a while: %s" % a.pack); m._end(0.0); a.pack.clear(); run(s, 0.2); a.pack.plate = 8; begin.call(); run(s, 2.1); ok(a.pack.is_empty() and m._own.is_empty(), "but not beyond the last of it: %s" % a.pack)
	m._end(1e9); s.request(1, "withdraw", ["plate", 8]); begin.call(); run(s, 4.1); ok(a.pack == {plate = 8}, "taken out before they came: %s" % a.pack); s.request(2, "withdraw", ["wire", 3]); s.leave(2); ok(not m._own.has(2), "who left has nothing"); s.request(1, "withdraw", ["plate", 0]); s.request(1, "withdraw", ["gear", -5]); ok(m._own == {1: {"plate": 8}}, "nothing is nothing: %s" % m._own)
## Nobody holds more than a hundred points: what is over is taken from the others, so whoever stays near the top can be passed. And nobody falls for ever.
func test_multitude_over() -> void:
	var s := quiet_sim(["A", "B", "C"]); var m: Multitude = s.parts.multitude; m.love = {A = 98.0, B = 60.0, C = -95.0}; m.praise("A", 15.0); ok(m.love == {A = 100.0, B = 47.0, C = -95.0}, "thirteen over, from whoever has some: %s" % m.love)
	m.praise("B", 15.0); ok(m.love == {A = 100.0, B = 62.0, C = -95.0}, "nothing over, nothing taken: %s" % m.love); m.praise("A", 70.0); ok(m.love == {A = 100.0, B = 0.0, C = -95.0}, "nobody falls below nothing by what another does: %s" % m.love); m.praise("C", -30.0); ok(m.love.C == -100.0, "not below: %s" % m.love); m.take({love = {A = 500.0, B = -500.0}}); ok(m.love == {A = 100.0, B = -100.0}, "nor out of a file: %s" % m.love)
	# one feeds them every 170 s for an hour, the other as often once they are at a hundred
	m.love = {A = 100.0}; m.best = "A"; m._choose(); var passed := -1; for k in 3600:
		if k % 170 == 0: m.praise("A", 15.0)
		if k % 170 == 85: m.praise("B", 25.0)
		m._fade(); m._choose(); if m.best == "B" and passed < 0: passed = k
	print("  passed after %d s" % passed); ok(passed > 0, "whoever does more is followed in the end: %s" % m.love)
func test_multitude_feed() -> void:
	var s := quiet_sim(["A", "B"]); var l := shrines(s, 2); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var said := []; s.emit = func(what, d, to = 0): if what == "toast": said.append([d[0], d[1], to])
	run(s, 1.1); s.storage.canned = 25; var edge := func(gap: float) -> void: a.pos = s.terrain.at(l[0].center() + Vector2(0, -3.0 - gap))
	for q in [[30.0, false], [30.0, true], [6.5, false], [12.5, true]]: edge.call(q[0]); s.trust = q[1]; s.request(1, "feed", [l[0].id])
	s.trust = false; edge.call(5.5); for q in [[], ["x"], [null], [-1], [s.fac.home().id], [[l[0].id]]]: s.request(1, "feed", q)
	a.vehicle = 99; s.request(1, "feed", [l[0].id]); a.vehicle = 0; a.dead = 5.0; s.request(1, "feed", [l[0].id]); a.dead = 0.0; ok(s.storage.canned == 25 and m.love.is_empty() and said.is_empty(), "neither from afar nor with nonsense, on wheels or fallen: %s" % [said])
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 15 and absf(m.love.A - 15.0) < 0.01 and said == [["A fed the multitude", "faith", 0]], "ten pots, fifteen points, all hear of it: %s" % [said]); said.clear()
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 15 and said == [["They have eaten", "bad", 1]], "not twice: %s" % [said]); a.pos = s.terrain.at(l[1].center() + Vector2(0, -8.5)); s.request(1, "feed", [l[1].id]); edge.call(5.5); ok(s.storage.canned == 5, "but those next to them"); said.clear(); s.time += 121.0
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 5 and said == [["Not enough pots of manna", "bad", 1]], "five are not enough: %s" % [said]); s.storage.canned = 9; s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 9, "nor nine"); s.storage.canned = 10; s.trust = true; edge.call(11.5); s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 0, "ten are, over a bad line from a little further")
	s.time += 200.0; s.storage.canned = 50; s.parts.land.fix(0.3); run(s, 1.1); m.love.clear(); said.clear(); s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 50 and m.love.is_empty() and said.size() == 1 and said[0].slice(1) == ["bad", 1], "nobody eats at a withered shrine: %s" % [said])
	s.parts.land.fix(1.0); said.clear(); s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 40 and absf(m.love.A - 15.0) < 0.01, "and at once when it lives again: %s" % [said])
## What a shrine says of its pilgrims is how many one sees there, however alive the land is that it was built on.
func test_multitude_living() -> void:
	var s := quiet_sim(["A"]); shrines(s, 2); var m: Multitude = s.parts.multitude; var few := []; var many := []
	for k in 101:
		s.parts.land.fix(k * 0.01); m._ids = []; m._gather(); var v: float = s.parts.land.at(m.s.fac.of("shrine")[0].center()); var says := Land.house(v); if says == 10 and m.shrines.size() != 2: few.append(k)
		if says < 10 and m.shrines.size(): many.append(k)
	ok(few.is_empty(), "10 of 10 and nobody there, land alive in hundredths: %s" % [few]); ok(many.is_empty(), "somebody comes where some stay away: %s" % [many]); s.parts.land.fix(1.0); m._gather(); s.parts.land.fix(0.36); m._gather(); ok(m.shrines.size() == 2, "who lives there does not go at once"); s.parts.land.fix(0.34); m._gather(); ok(m.shrines.is_empty(), "but in the end")
## Whom they carry for reads what went to the stores: a line for each time and not for each thing, and never one after the other.
func test_multitude_said() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var hub := s.fac.home(); a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) + 2.0)); s.players[2].pos = a.pos
	m.love = {A = 100.0}; m.best = "A"; m._gather(); m._with = m._ids.slice(0, 5); m._join(null); m._way = PackedVector2Array([a.p2()]); m.lead = 1; m.since = s.time; var said := []; s.emit = func(what, d, to = 0): if what == "toast": said.append([d[0], d[1], to])
	run(s, 6.0); ok(said.is_empty(), "nothing carried, nothing said"); a.pack = {plate = 23, wire = 9}; run(s, 2.1); ok(said == [["Carried to the stores: 23 %s and 9 %s" % [Data.ITEMS.plate.name.to_lower(), Data.ITEMS.wire.name.to_lower()], "info", 1]], "one line, to one of them: %s" % [said]); said.clear()
	for i in 4: a.pack.plate = a.pack.get("plate", 0) + 3; run(s, 2.0)
	ok(a.pack.get("plate", 0) == 0 and said.is_empty(), "not one every two seconds: %s" % [said]); run(s, 4.0); ok(said.size() == 1 and said[0][0] == "Carried to the stores: 12 %s" % Data.ITEMS.plate.name.to_lower(), "but all of it together: %s" % [said]); said.clear()
	a.pack.wire = 5; run(s, 2.1); m._end(1e9); run(s, 12.0); ok(said.size() == 1 and said[0][0].begins_with("Carried to the stores: 5 "), "also what came last: %s" % [said]); run(s, 30.0); ok(said.size() == 1, "once")
## Every machine knows which of them have eaten, so nobody is told to feed them.
func test_multitude_ate() -> void:
	var s := quiet_sim(["A"]); var l := shrines(s, 2); var m: Multitude = s.parts.multitude; s.storage.canned = 40; s.players[1].pos = s.terrain.at(l[0].center() + Vector2(0, -8.0)); run(s, 1.1); var sent := []; s.emit = func(what, d, _to = 0): if what == "multi": sent.append(d)
	ok(m._multi().size() == 10 and m._multi()[7] == PackedInt32Array(), "nobody has: %s" % [m._multi()]); s.request(1, "feed", [l[0].id]); ok(sent.size() == 1 and sent[0].size() == 10 and sent[0][7] == PackedInt32Array([l[0].id]), "told at once: %s" % [sent]); run(s, 118.0); ok(m.hello(s.players[1]).m[7] == PackedInt32Array([l[0].id]), "also whoever joins")
	run(s, 3.5); ok(m._multi()[7] == PackedInt32Array() and sent[-1][7] == PackedInt32Array(), "until they are hungry: %s" % [sent[-1]])
## Fifty who walk behind A, wherever A stands now.
func behind_(s: Sim, p: Sim.P) -> void: var m: Multitude = s.parts.multitude; m._end(0.0); m.love = {p.name: 100.0}; m.best = p.name; m._rest = 0.0; m._calm = 0.0; m._look = 0.0; m._haul = 0.0; m._gather(); m._with = m._ids.slice(0, 5); m._join(null); m._way = PackedVector2Array([p.p2()]); m.lead = p.peer; m.since = s.time
## So much raw manna as a beast asks for stays with whoever they follow, or nobody with a crowd could ever tame one.
func test_multitude_beast() -> void:
	var s := quiet_sim(["A"]); shrines(s, 6); var a: Sim.P = s.players[1]; var hub := s.fac.home(); var price: int = Data.HERD.price; a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) - 10.0)); behind_(s, a); s.storage.raw_spice = 100
	a.pack = {raw_spice = price - 1, plate = 3}; run(s, 4.1); ok(a.pack == {raw_spice = price - 1}, "less than a beast asks for stays, the rest goes: %s" % a.pack); a.pack.raw_spice = 30; run(s, 4.1); ok(a.pack == {raw_spice = price} and s.storage.raw_spice == 130 - price, "of more they leave just that: %s" % a.pack)
	a.pack.clear(); a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) + 2.0)); s.request(1, "withdraw", ["raw_spice", 12]); var had: int = a.pack.get("raw_spice", 0); a.pack.raw_spice = had + 9; run(s, 4.1); ok(had == 12 and a.pack.raw_spice == 12, "what was taken out by hand is enough for one: %d, %s" % [had, a.pack])
	# a store gives as much as an ass can carry, and that stays with them, too
	var ass := AnyRoom_.new(); s.add_part("room", ass); s.storage.plate = 500; a.pack.clear(); s.parts.multitude._own.clear(); s.request(1, "withdraw", ["plate", 400]); ok(a.pack.plate == Data.PACK + 60, "an ass carries more: %s" % a.pack); run(s, 6.1); ok(a.pack.plate == Data.PACK + 60, "all of it was taken by hand: %s" % a.pack)
class AnyRoom_ extends Part:
	func pack_room(_p: Sim.P) -> int: return 60
## Whoever ends a plague has done something for them, and no plague is a danger to them but the one in which nobody can see.
func test_multitude_plagues() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var q = s.parts.plagues; var P: Dictionary = Data.MULTITUDE.points; s.level = 4; m._gather(); var a: Sim.P = s.players[1]; s.fac.add("turbine", Vector2i(26, 26), 0); ok(P.plague == 10.0, "as much as a contract gives with a house")
	m.love.clear(); q.begin("darkness"); q._deed("B"); q._deed("B"); q._deed("A"); q.finish(true); ok(m.love == {B = P.plague}, "who did most: %s" % m.love); m.love.clear(); q.begin("darkness"); q._deed("A"); q.finish(false); ok(m.love.is_empty(), "nothing for one that went by itself: %s" % m.love); q.begin("darkness"); q.finish(true); ok(m.love.is_empty(), "nor for nobody")
	for kind in ["frogs", "locusts"]:
		q.now = {}; q.begin(kind); if kind == "locusts": q._fly(m.shrines[0], m.shrines[0])
		else: q._frog(0, m.shrines[0])
		m._walk(); ok(q.now.get("kind") == kind and not m.alarm and s.players.size() == 2, "%s frighten nobody" % kind); q.frogs = []; q.finish(false)
	# the darkness: they stand where they are
	a.pos = s.terrain.at(m.shrines[0] + Vector2(-12, 0)); s.players[2].pos = s.terrain.at(Vector2(-300, 0)); behind_(s, a); run(s, 1.0); ok(m.lead == 1, "behind A"); var sent := []; s.emit = func(what, d, _to = 0): if what == "multi": sent.append(d.duplicate())
	var behind: float = m._multi()[8]; q.begin("darkness"); q.now.t = 1e9; s.tick(); ok(sent.size() == 1 and sent[0][9] == true and sent[0][8] == behind, "told at once: %s" % [sent]); var t := s.time; a.pack = {plate = 9}; var from := m.from.duplicate(); var way := m._way.duplicate()
	for i in 40: a.pos = s.terrain.at(a.p2() + Vector2(0.5, 0)); s.tick()
	ok(m.lead == 1 and m.from == from and m._way == way and a.pack == {plate = 9}, "they carry nothing and nobody joins: %s %s" % [m.lead, a.pack]); ok(absf(m._multi()[8] - behind - (s.time - t)) < 0.11 and m.hello(a).way == way, "their time stands still: %f in %f s" % [m._multi()[8] - behind, s.time - t])
	sent.clear(); q.finish(true); s.tick(); var lost: float = m._multi()[8]; ok(sent.size() >= 1 and sent[-1][9] == false and absf(sent[-1][8] - lost) < 0.001 and m.lead == 1, "until it is light: %s" % [sent]); run(s, 5.0); ok(m._multi()[8] == lost and a.pack.is_empty() and m.lead == 1, "then all goes on")
	q.begin("darkness"); q.now.t = 1e9; s.tick(); for i in 80: a.pos = s.terrain.at(a.p2() + Vector2(0.5, 0)); s.tick()
	m.since = s.time - Data.MULTITUDE.time + 0.6; run(s, 2.0); ok(m.lead == 1, "nor does their time with them run out in it"); m.since = s.time
	ok(m.lead == 1, "how far whoever they follow goes in it they cannot know"); q.finish(false); run(s, 0.7); ok(m.lead == 0, "they are 40 m away when it is light"); q.begin("darkness"); q.now.t = 1e9; m._rest = 0.0; a.pos = s.terrain.at(m.shrines[0]); run(s, 3.0); ok(m.lead == 0, "nobody sets out in the darkness")
## Whoever they follow goes up onto the Behemoth. They wait below and come along again.
func test_multitude_deck() -> void:
	var u := upon(Vector2(20, -70)); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var m: Multitude = s.parts.multitude; shrines(s, 6); s.rogue_t = 1e9; s.storm_t = 1e9; var foot := a.p2(); var q: Vector3 = a.deck; s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); ok(a.on == 0, "on the ground"); foot = a.p2()
	behind_(s, a); run(s, 1.0); ok(m.lead == 1 and m.followers() == 50 and s.fac.store_near(foot, Data.MULTITUDE.reach) != null, "they follow, and a store is near"); var got := []; s.emit = func(what, d, _to = 0): if what == "bring": got.append(d)
	s.request(1, "deck_on", [e.id, q]); ok(Village.up(a), "up there"); a.pack = {plate = 9}; run(s, 5.0); ok(m.lead == 1 and m.followers() == 50 and a.pack == {plate = 9} and got.is_empty(), "they wait, and carry nothing down: %s %s" % [m.lead, a.pack])
	var stood: Vector2 = m._way[0]; e.pos += Vector2(200, 0); run(s, 2.0); ok(m.lead == 1 and m._way[0] == stood and stood.distance_to(foot) < 1.0, "also when it drives away"); e.pos -= Vector2(200, 0); run(s, 1.0); s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); ok(a.on == 0, "down again"); run(s, 2.0); ok(m.lead == 1 and m._way[0].distance_to(a.p2()) < 1.0, "and they follow again")
	s.request(1, "deck_on", [e.id, q]); run(s, 1.0); e.pos += Vector2(200, 0); run(s, 1.0); s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); run(s, 1.0); ok(a.on == 0 and m.lead == 0, "but not to where it has driven meanwhile"); e.pos -= Vector2(200, 0); s.request(1, "deck_on", [e.id, q]); a.pos = s.terrain.at(foot); s.request(1, "deck_on", [e.id, q]); m._rest = 0.0; ok(Village.up(a), "up once more"); run(s, 2.0); ok(m.lead == 0, "nobody begins to follow somebody up there")
	# goods go to stores on the ground, never into what stands on its back
	up_(a); s.request(1, "deck_build", ["crate", Vector2i(3, 3), 0]); var chest: Factory.B = s.parts.village.deck.of("crate")[0]; a.deck = q; s.tick(); s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); ok(a.on == 0, "down"); behind_(s, a); run(s, 5.0); ok(m.lead == 1 and a.pack.is_empty() and got.size() == 1 and chest.data.chest.is_empty() and got[0][2] != e.pos, "the next store on the ground, not the chest above them: %s %s" % [a.pack, got])
func test_multitude_save() -> void:
	var s := quiet_sim(["A"]); shrines(s, 3); var m: Multitude = s.parts.multitude; ok(m.keep().is_empty() and s.pilgrims() == 30, "nothing to keep"); var sent := []; s.emit = func(what, d, _to = 0): if what == "multi": sent.append(d)
	run(s, 10.0); ok(sent.size() == 1 and sent[0].size() == 10 and sent[0][0] == 30 and sent[0][1].size() == 3 and sent[0].slice(2, 5) == [0, PackedInt32Array(), 0.0] and sent[0][6] == false, "told once in ten quiet seconds: %s" % [sent])
	m.home = 10; ok(s.pilgrims() == 40, "ten who have no shrine"); run(s, 5.0); ok(s.pilgrims() == 40 and m.shrines.size() == 4 and m.shrines[3] == s.home() and sent.size() == 2 and sent[1][0] == 40, "stand at the cottage"); s.parts.scapegoat.goat = "A"; s.parts.scapegoat.time_left = 100.0; m.love = {A = 33.5, B = -7.0}; m._goat = "A"
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var n: Multitude = t.parts.multitude; ok(n.love == m.love and n.home == 10, "kept: %s %d" % [n.love, n.home]); t.raid_t = 1e9; t.parts.land.fix(1.0); ok(t.pilgrims() == 40, "all of them")
	t.join(1, "A"); var hi: Array = t.welcome(1).parts.multitude.m; ok(hi[0] == 40 and hi[1].size() == 4 and hi[2] == 0 and hi[5] == t.time, "whoever comes knows it before anything moved: %s" % [hi]); run(t, 1.1); ok(n.love.A > 33.0, "the blame counts once"); ok(n.lead == 0, "nobody is followed")
	for d in [{love = [1], home = "x"}, {love = {1: 2.0, "C": "x", "D": NAN, "": 5.0}, home = -4}, {}]: n.take(d); ok(n.love.is_empty() and n.home == 0, "strange keys: %s" % d)
	n.take({love = {A = 5}, home = 1 << 40}); n._gather(); ok(n.love == {A = 5.0} and n.shrines.size() == 27, "no end of them does not stop the world"); n.home = 0
	# in the middle of it, and as the land goes
	n.love = {A = 50.0}; t.players[1].pos = t.terrain.at(n.shrines[1]); run(t, 1.6); sent.clear(); var late: Array = t.parts.multitude.hello(t.join(2, "Late")).m; ok(late[2] == 1 and late[3].size() == 3 and late[4] > 0.0 and late[4] < late[5], "who comes in the middle knows whom, whose and since when: %s" % [late])
	t.parts.land.fix(0.39); run(t, 1.1); ok(n.shrines.size() == 3, "they stay until it is worse"); t.parts.land.fix(0.34); run(t, 1.1); ok(n.shrines.is_empty() and n.lead == 0 and t.pilgrims() > 14, "seen no more, though the machines feel them"); t.parts.land.fix(0.39); run(t, 1.1); ok(n.shrines.is_empty(), "and come back only when it is better")
## The movements of the crowd: every clip runs in a circle, nobody sinks into the ground, and they walk as far as their feet do.
func test_crowd_clips() -> void:
	var t0 := Time.get_ticks_usec(); var b := NativeFigures.bake(); print("  baked in %.1f ms" % ((Time.get_ticks_usec() - t0) * 0.001)); ok(b.size() == 48 * 288 * 8, "48 x 288 half floats"); var v := PackedFloat32Array(); var fine := true
	for i in b.size() / 2: v.append(b.decode_half(i * 2)); fine = fine and is_finite(v[i])
	ok(fine, "every number is one"); ok(NativeFigures.paces().distance_to(NativeFigures.reckoned()) < 0.06, "a clip goes %s, reckoned with %s" % [NativeFigures.paces(), NativeFigures.reckoned()])
	var at := func(c: int, k: int, j: int) -> Transform3D: var o := ((c * 24 + k) * 48 + j * 3) * 4; return Transform3D(Vector3(v[o], v[o + 4], v[o + 8]), Vector3(v[o + 1], v[o + 5], v[o + 9]), Vector3(v[o + 2], v[o + 6], v[o + 10]), Vector3(v[o + 3], v[o + 7], v[o + 11]))
	for c in 12:
		var bad := ""; var low := INF; var most := 0.0
		for j in 16:
			var step := func(a: int, d: int) -> float: var x: Transform3D = at.call(c, a, j); var y: Transform3D = at.call(c, d, j); return maxf(x.basis.x.distance_to(y.basis.x), maxf(x.basis.y.distance_to(y.basis.y), x.basis.z.distance_to(y.basis.z)))
			var top := 0.0; for k in 23: top = maxf(top, step.call(k, k + 1))
			most = maxf(most, top); if step.call(23, 0) > 2.0 * top + 0.004: bad += " %d (%.3f, else %.3f)" % [j, step.call(23, 0), top]
		for k in 24: for q in [[14, Vector3(-0.1, 0, -0.15)], [15, Vector3(0.1, 0, -0.15)], [14, Vector3(-0.1, 0, 0.09)], [15, Vector3(0.1, 0, 0.09)], [0, Vector3(0, 0.92, 0.15)], [2, Vector3(0, 1.7, 0.13)]]: low = minf(low, (at.call(c, k, q[0]) * q[1]).y)
		ok(bad == "", "clip %d jumps at its end, joints%s" % [c, bad]); ok(low > (-0.25 if c == 7 else -0.08), "clip %d sinks %.2f m" % [c, low]);
		if c in [1, 2, 8]:   # a foot on the ground stays where it is, while the body goes as far as the crowd is reckoned with
			var way: float = NativeFigures.reckoned()[[1, 2, 8].find(c)] / 24.0; var slid := 0.0; var on := 0
			for foot in [14, 15]:
				var sole := Vector3(-0.1 if foot == 14 else 0.1, 0.0, -0.03); var y := []; for k in 24: y.append((at.call(c, k, foot) * sole).y)
				for k in 24: if maxf(y[k], y[(k + 1) % 24]) < y.min() + (0.03 if c == 2 else 0.015): var a: Vector3 = at.call(c, k, foot) * sole; var b2: Vector3 = at.call(c, (k + 1) % 24, foot) * sole; slid = maxf(slid, absf(b2.z - a.z - way)); on += 1
			ok(on >= 2 and slid < 0.03, "clip %d: a foot that stands slides %.3f m from one drawing to the next, looked at %d times" % [c, slid, on]); print("  clip %d: a standing foot slides %.3f m at most, %d drawings" % [c, slid, on])
		print("  clip %d: lowest %.3f, largest step %.3f" % [c, low, most])
## The crowd by its class, on real ground: 240 of them, 50 behind somebody.
func test_crowd_ground() -> void:
	var s := sim(); var c := NativeCrowd.new(); c.setup(s.terrain.nat, 5, 1.5); var at := PackedVector2Array(); for i in 24: at.append(Vector2(-60 + i % 8 * 15, 40 + i / 8 * 20))
	c.gather(240, 240, at); c.solid(PackedInt32Array([-30, 20, 3])); c.paths(PackedInt32Array([-20, 22, 1])); c.follow(1, PackedInt32Array([0, 1, 2, 3, 4])); c.trail(PackedVector2Array([Vector2(-60, 30), Vector2(-61, 30)])); ok(c.count() == 240, "all there"); var took := []
	for k in 600: var p := s.terrain.at(Vector2(-60 + k * 0.05, 30)); var t := Time.get_ticks_usec(); c.step(1.0 / 60.0, 100.0 + k / 60.0, p, -1.57, 1, PackedVector3Array([p])); var v := c.picture(240); took.append(Time.get_ticks_usec() - t); if k == 599: ok(v.size() == 4800, "20 numbers each")
	took.sort(); print("  240 of them: %d us, at worst %d" % [took[300], took[-1]]); var off := 0.0; for i in 240: var p := c.place(i); off = maxf(off, absf(p.y - s.terrain.nat.height(p.x, p.z)))
	ok(off < 0.001, "they stand on the ground: %f" % off); ok(range(240).filter(func(i): return c.act_of(i) in [1, 2]).size() >= 50, "those who follow walk"); c.sing(true); c.follow(0, PackedInt32Array()); for k in 1800: c.step(0.05, 110.0 + k * 0.05, Vector3.ZERO, 0.0, 0, PackedVector3Array())
	ok(c.choir().w == 240.0, "and all sing: %s" % c.choir())
func _row(r: int, j: int, b: PackedByteArray) -> Transform3D:
	var v := []; for i in 12: v.append(b.decode_half((r * 48 + j * 3) * 8 + i * 2))
	return Transform3D(Vector3(v[0], v[4], v[8]), Vector3(v[1], v[5], v[9]), Vector3(v[2], v[6], v[10]), Vector3(v[3], v[7], v[11]))
## A foot that stands stays where it is, in every picture and not only from one drawing to the next: ten who walk after somebody, then run.
func test_crowd_feet() -> void:
	var s := sim(); var c := NativeCrowd.new(); c.setup(s.terrain.nat, 5, 1.5); var o := Vector2(-60, 40); c.gather(10, 10, PackedVector2Array([o])); var b := NativeFigures.bake(); var row := _row.bind(b)
	c.follow(1, PackedInt32Array([0])); var at := o; var from := {}; var worst := {1: 0.0, 2: 0.0}; var seen := {1: 0, 2: 0}
	for k in 1500:
		var v := 1.7 if k < 900 else 6.0; at.x += v / 120.0; c.step(1.0 / 120.0, 100.0 + k / 120.0, s.terrain.at(at), -PI * 0.5, 1 if k < 900 else 2, PackedVector3Array()); if k < 500 or absi(k - 900) < 240: from.clear(); continue
		var p := c.picture(0)
		for i in 10:
			var act := c.act_of(i); var e := i * 20; if act not in [1, 2] or p[e + 18] >= 1.0: continue
			var me := Transform3D(Basis(Vector3(p[e], p[e + 4], p[e + 8]), Vector3(p[e + 1], p[e + 5], p[e + 9]), Vector3(p[e + 2], p[e + 6], p[e + 10])), Vector3(p[e + 3], p[e + 7], p[e + 11]))
			for foot in [14, 15]:
				var sole := Vector3(-0.1 if foot == 14 else 0.1, 0.0, -0.03); var q: Vector3 = (row.call(int(p[e + 16]), foot) * sole).lerp(row.call(int(p[e + 17]), foot) * sole, p[e + 18]); var id: int = i * 2 + foot - 14
				if q.y > 0.012 or int(p[e + 16]) / 24 != int(p[e + 17]) / 24: from.erase(id); continue
				var w := me * q; if not from.has(id): from[id] = w; continue
				worst[act] = maxf(worst[act], Vector2(w.x - from[id].x, w.z - from[id].z).length()); seen[act] += 1
	print("  a standing foot moves %.3f m at most where they walk (%d pictures), %.3f where they run (%d)" % [worst[1], seen[1], worst[2], seen[2]]); ok(seen[1] > 200 and worst[1] < 0.08, "walking %s %s" % [worst, seen]); ok(seen[2] > 10 and worst[2] < 0.12, "running")
## A shrine on a bank: nobody stays in the water, whoever crosses it wades.
func test_crowd_water() -> void:
	var t := sim().terrain; var at := PackedVector2Array(); for i in 4000:
		var p := Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0; if t.wet(p.x, p.y) or range(8).filter(func(k): var q := p + Vector2.from_angle(k * TAU / 8.0) * 9.0; return t.wet(q.x, q.y)).size() not in [2, 3, 4]: continue
		at.append(p); at.append(p); if at.size() == 12: break
	ok(at.size() == 12, "banks enough: %d" % at.size()); var stay := []; var over := 0; var low := 0.0
	for on: bool in [false, true]:
		var c := NativeCrowd.new(); c.setup(t.nat, 5, 1.5); if on: c.water(t.level)
		c.gather(120, 120, at); var n := 0
		for k in 4000:
			c.sing(k > 2000 and k < 3000); c.alarm(k > 3400); c.step(0.1, 100.0 + k * 0.1, Vector3.ZERO, 0.0, 0, PackedVector3Array())
			if k % 20 == 0: for i in 120: var p := c.place(i); var under := t.wet(p.x, p.z); n += int(under and c.act_of(i) not in [1, 2]); if on: over += int(under); low = minf(low, p.y - t.level)
		stay.append(n)
	print("  in the water without and with a word of it: %s, on their way through it %d, deepest %.2f" % [stay, over, low]); ok(stay[0] > 200 and stay[1] == 0, "nobody stays there: %s" % [stay]); ok(low > -1.01, "nor walks on the bed of a deep one: %f" % low)
## Whoever sneaks sets the feet as far aside at any frame rate.
func test_sneak_rates() -> void:
	var wide := []
	for hz: int in [30, 60, 240]:
		var f := NativeFigures.new(); f.setup(1); var id := f.spawn(0, 1.0); var p := Vector3(5, 0, 5); var most := 0.0; var legs := 0.0
		for i in hz * 6:
			p.z -= 1.0 / hz; f.put(id, p, 0.0, 0.0, 3, 1.0, 0.0, 0, 0.0, 0.0); f.update(1.0 / hz, p, 100.0, [], 1)
			if i > hz: for j in 2: var foot := f.joint(id, 14 + j).origin; var hip := f.joint(id, [6, 10][j]).origin; most = maxf(most, absf(foot.x - p.x)); legs = maxf(legs, absf(atan2(foot.x - hip.x, hip.y - foot.y)))
		wide.append(most); ok(legs < 0.55, "%d frames: a leg %.0f degrees aside" % [hz, rad_to_deg(legs)])
	print("  furthest aside at 30, 60, 240 frames: ", wide); ok(absf(wide[0] - wide[1]) < 0.06 and absf(wide[2] - wide[1]) < 0.06, "as far at any rate: %s" % [wide])
# ---------------------------------------------------------------- riding along
func test_along() -> void:
	var s := sim(); s.raid_t = 1e9; for i in 6: s.join(i + 1, "P%d" % (i + 1))
	var e := s.spawn("harvester", Vector2(60, 60)); for p in s.players.values(): p.pos = s.terrain.at(Vector2(63, 60))
	s.request(2, "along", [e.id, 0]); ok(s.players[2].on == 0, "nobody at the wheel, no ride"); s.request(1, "enter", [e.id])
	for i in [2, 3, 4, 5]: s.request(i, "along", [e.id, 0])
	ok(s.held_by(e.id).map(func(p): return p.seat) == [0, 1, 2] and s.players[5].on == 0, "three on the roof, the fourth walks")
	e.pos += Vector2(200, 0); run(s, 0.2); ok(s.players[3].p2().distance_to(e.pos) < 3.0, "carried along"); s.request(1, "exit", [e.pos, 0.0, 0.0]); run(s, 0.2); ok(s.players[2].on == e.id, "they stay when the driver goes")
	s.ents.erase(e.id); s.holder_gone(e.id); run(s, 0.2); ok(s.held_by(e.id).is_empty() and s.players[2].p2().distance_to(e.pos) < 6.0, "set down where it was")
## Who may climb on, and on what. A refusal of the last place says so, all others are silent.
func test_along_whom() -> void:
	for k in [["harvester", ""], ["thopter", ""], ["airlifter", ""], ["harvester", "leviathan"], ["harvester", "behemoth"]]:
		var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); var e := s.spawn(k[0], b.p2() + Vector2(3, 0), k[1]); e.y = b.pos.y; b.vehicle = e.id; e.driver = 2; var n: int = Data.VILLAGE.seats.get(k[1] if k[1] else k[0], 0); a.pos = s.terrain.at(b.p2())
		got.clear(); s.request(1, "along", [e.id, maxi(n - 1, 0)]); ok(a.on == (e.id if n else 0) and a.seat == maxi(n - 1, 0), "%s: the place they wished for" % [k]); s.let_go(a)
		var no := func(why: String) -> void: s.request(1, "along", [e.id, 0]); ok(a.on in [0, -2] and s.held_by(e.id).is_empty(), "%s: not %s" % [k, why])
		a.pos = b.pos + Vector3(80, 0, 0); no.call("from 80 m"); a.pos = b.pos; a.vehicle = 77; no.call("at another wheel"); a.vehicle = 0; a.worm = 77; no.call("from a serpent"); a.worm = 0; a.on = -2; no.call("off a shoulder"); a.on = 0; a.dead = 5.0; no.call("fallen"); a.dead = 0.0
		if e.kind in Data.FLIES: e.y += 40.0; no.call("high above"); e.y -= 40.0
		else: e.lift = 0.5; no.call("in the air"); e.lift = 0.0
		for junk in [[], ["x"], [null, 0], [e.id], [e.id, "x"], [e.id + 5, 0], [a.peer, 0]]: s.request(1, "along", junk); ok(a.on == 0 or junk and junk[0] is int and junk[0] == e.id, "nonsense: %s" % [junk]); s.let_go(a)
		for seat in [-1, 9, 100, 255]: s.request(1, "along", [e.id, seat]); ok(a.on == (e.id if n else 0) and a.seat < maxi(n, 1), "%s: seat %d is none, so another" % [k, seat]); s.let_go(a)
		for i in n: var p := s.join(10 + i, "R%d" % i); p.pos = b.pos; s.request(p.peer, "along", [e.id, 0]); ok(p.on == e.id and p.seat == i, "%s: one after the other" % [k])
		got.clear(); s.request(1, "along", [e.id, 1]); ok(a.on == 0 and said_(got, "toast") == ([["No room left", "bad"]] if n else []), "%s: full, and says so: %s" % [k, got])
	var g := Sim.gap("harvester", "", Vector2.ZERO, 0.0, Vector2(9, 0)); ok(g == 5.0, "9 m from the middle are 5 from the side: %.1f" % g)
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; s.ents.clear(); var h := s.spawn("harvester", a.p2() + Vector2(9.2, 0)); h.driver = 2; q[2].vehicle = h.id; s.request(1, "along", [h.id, 0]); ok(a.on == 0, "not from 5.2 m"); s.trust = true; s.request(1, "along", [h.id, 0]); ok(a.on == h.id, "but where the line is long")
## Whoever sits behind somebody is not on the ground: no raider, no serpent and no sun gets at them.
func test_along_safe() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); s.clock = 0.5; var h := s.spawn("harvester", a.p2()); h.maxhp = 1e6; h.hp = 1e6; b.pos = a.pos; s.request(2, "enter", [h.id]); s.request(1, "along", [h.id, 0]); s.tick(); a.water = 50.0; a.shade = false; ok(a.on == h.id and not s.afoot(a), "riding")
	var e := s.spawn("enemy", h.pos + Vector2(3, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; b.water = 50.0; run(s, 12.0); ok(a.hp == 100.0 and a.water >= 50.0, "a raider beside them for 12 s in the sun: %.0f health, %.1f water" % [a.hp, a.water]); s.storm = 1.0; run(s, 3.0); s.storm = 0.0; ok(a.water >= 50.0, "nor does a storm dry them")
	e.pos = a.p2() + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; s._enemy_strike(e, Data.ENEMIES.raider); ok(a.hp == 100.0, "no blow finds them"); s.ents.erase(e.id); a.moving = true; a.run = true; ok(not s.noises().any(func(n): return n[2] == 0), "no serpent hears their feet")
	var w := serpent(s, a.p2()); s._bite(w); ok(a.hp == 100.0 and s.parts.jonah.bites == 0, "nor swallows them"); h.hp = 100.0; s._bite(w); s.tick(); ok(not s.ents.has(h.id) and a.on == 0 and absf(a.pos.y - s.terrain.height(a.pos.x, a.pos.z)) < 0.01, "cast down: they stand beside it")
	s.request(1, "leave_seat", []); ok(a.on == 0, "off is off")
## A serpent with a rider takes four more. When the rider goes, all go.
func test_along_serpent() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; s.gear = {Ada = ["hooks"]}; b.pos = a.pos; s.request(2, "along", [w.id, 0]); ok(b.on == 0, "not on one that nobody rides"); s.request(1, "mount", []); ok(a.worm == w.id, "Ada rides")
	var ring := Village.ring3(w); ok(absf(ring.distance_to(w.pos) - 25.7) < 0.1 and (ring - w.pos).dot(Vector2(sin(w.yaw), cos(w.yaw))) > 25.0, "its third ring is behind its head"); b.pos = s.terrain.at(ring + Vector2(14.5, 0)); s.request(2, "along", [w.id, 0]); ok(b.on == 0, "not from 14.5 m"); b.pos = s.terrain.at(ring + Vector2(13.5, 0)); s.request(2, "along", [w.id, 0]); ok(b.on == w.id and b.seat == 0 and not s.in_belly(b), "from 13.5 m, and with no hooks")
	for i in 4: var p := s.join(3 + i, "R%d" % i); p.pos = s.terrain.at(ring); got.clear(); s.request(p.peer, "along", [w.id, 0]); ok(p.on == (w.id if i < 3 else 0) and p.seat == (i + 1 if i < 3 else 0), "number %d" % (i + 2)); ok(said_(got, "toast") == ([["No room left", "bad"]] if i == 3 else []), "the fifth hears that there is no room: %s" % [got])
	s.tick(); ok(s.players[3].p2().distance_to(w.pos) > 25.0, "they are where they sit"); s.players[6].pos = s.terrain.at(Vector2(0, 60)); s._bite(serpent(s, b.p2())); ok(s.parts.jonah.bites == 0 and b.hp == 100.0, "another serpent swallows none of them")
	var there := b.p2(); s.request(1, "dismount", []); s.tick(); ok(s.held_by(w.id).is_empty() and b.p2().distance_to(there) < 3.0, "the rider goes, and they go where they are: %.1f m" % b.p2().distance_to(there))
	w.driver = 0; w.state = "circle"; s.request(1, "mount", []); s.leave(1); b.on = w.id; s.tick(); ok(b.on == 0, "also when the rider has left the game")
## A hard turn throws the last one off: a prank, so it is refused by the same rule and rests by the same clock.
func test_along_shake() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; w.state = "stage"; s.gear = {Ada = ["hooks"]}; a.worm = w.id; w.driver = 1; var l := [b]; var told := Probe_.new(); s.add_part("probe", told); for i in 3: l.append(s.join(3 + i, "R%d" % i))
	for i in 4: s.hold(l[i], w.id, i)
	var on := func() -> Array: return l.map(func(p): return p.on != 0)
	s.request(2, "along_shake", []); ok(on.call() == [true, true, true, true], "only the rider"); w.yaw = 0.0; s.tick(); w.yaw = 0.1; s.tick(); got.clear(); told.told.clear(); s.request(1, "along_shake", []); ok(on.call() == [true, true, true, false], "the last place first")
	var v: Vector3 = said_(got, "flung")[0][0]; ok(said_(got, "flung").size() == 1 and said_(got, "flung")[0][1] == 1 and got.filter(func(g): return g[0] == "flung")[0][2] == 5, "only they fly, and hear whose doing it is"); var ahead := Vector3(-sin(w.yaw), 0, -cos(w.yaw)); var right := Vector3(cos(w.yaw), 0, -sin(w.yaw)); ok(absf(v.dot(ahead) - 21.0) < 0.01 and absf(v.dot(right) - 14.0) < 0.01 and v.y == 7.0, "turning left throws to the right: %s" % v)
	ok(said_(got, "toast") == [["Ada shook R2 off the serpent.", "info"]] and told.told == [["thrown", "Ada", ["R2"]]] and s.parts.carry.blame[5][0] == "Ada", "everybody reads who did it: %s, %s" % [got, told.told]); ok(s.parts.carry.chain.has(5), "it counts with all other pranks")
	s.request(1, "along_shake", []); run(s, 2.8); s.request(1, "along_shake", []); ok(on.call() == [true, true, true, false], "3 s rest"); run(s, 0.3); w.yaw -= 0.1; s.tick(); got.clear(); s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false] and said_(got, "flung")[0][0].dot(Vector3(cos(w.yaw), 0, -sin(w.yaw))) < -13.9, "then the next, to the other side")
	run(s, 3.2); l[1].fair = false; got.clear(); s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false] and got.is_empty(), "who opted out stays, and nobody else goes for them"); l[1].fair = true; s.rules.pranks = false; s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false], "nor where the host forbids it"); s.rules.pranks = true
	s.parts.carry.rest[3] = s.time + 5.0; s.request(1, "along_shake", []); ok(on.call() == [true, true, false, false], "nor while they rest from another prank"); s.parts.carry.rest.clear(); s.hold(l[3], -3, 0); s.request(1, "along_shake", []); ok(on.call()[1] == false and l[3].on == 0, "whoever they carry falls too"); a.worm = 0; run(s, 4.0); s.request(1, "along_shake", []); ok(b.on == w.id, "nor by somebody who rides no more")
## Whoever is on its back is not in its belly: they stay when it gives back whom it swallowed, however that comes.
func test_along_belly() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; var part: Part = s.parts.jonah; s.gear = {Cy = ["hooks"]}; var c := s.join(3, "Cy"); s.join(4, "Di")
	var into := func() -> void: w.state = "circle"; w.t = 0.0; w.driver = 0; c.worm = 0; c.pos = s.terrain.at(w.pos + Vector2(90, 0)); part.bites = 0; part._grace.clear(); a.hp = 100.0; a.pos = s.terrain.at(w.pos); s._bite(w); s.tick(); c.pos = s.terrain.at(w.pos); s.request(3, "mount", [w.id]); s.hold(b, w.id, 0); got.clear(); ok(a.on == w.id and s.in_belly(a) and c.worm == w.id and b.on == w.id and not s.in_belly(b), "Ada in it, Cy at its head, Bo behind him")
	into.call(); b.fair = false; s.request(3, "cough", [w.id]); ok(a.on == 0 and b.on == w.id and said_(got, "coughed").map(func(d): return d[0]) == [1], "coughing gives back Ada alone: %s" % [said_(got, "coughed")]); ok(["The serpent coughed up Ada", "good"] in said_(got, "toast"), "and nobody else is named")
	got.clear(); s.request(3, "cough", [w.id]); ok(b.on == w.id and said_(got, "coughed").is_empty(), "an empty belly has nothing to cough up")
	into.call(); part._full[w.id].left = 0.01; s.tick(); ok(a.on == 0 and b.on == w.id and said_(got, "coughed").map(func(d): return [d[0], d[3]]) == [[1, "land"]], "time runs out for those inside: %s" % [said_(got, "coughed")])
	into.call(); s.leave(1); s.tick(); ok(not part.full(w.id) and b.on == w.id and w.state == "ride", "nobody in it any more, and it carries on"); s.tick(); ok(said_(got, "coughed").is_empty(), "nobody is thrown out")
	# four on its back take no room in its belly
	q = pair(); s = q[0]; w = q[3]; part = s.parts.jonah; q[2].pos = s.terrain.at(Vector2(0, 0)); for i in 4: s.hold(s.join(10 + i, "R%d" % i), w.id, i)
	s._bite(w); ok(q[1].on == w.id and s.in_belly(q[1]), "there is room for all in there")
## With a friend on the shoulder nobody climbs into a seat, and who hangs there is as safe as whoever carries them.
func test_along_load() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); var h := s.spawn("harvester", a.p2()); h.maxhp = 1e6; h.hp = 1e6; h.driver = 9; b.pos = a.pos; s.hold(b, -1, 0); ok(s.afoot(b), "carried on foot, all goes for them that goes for whoever carries")
	s.request(1, "along", [h.id, 0]); ok(a.on == 0 and b.on == -1, "set them down first"); s.let_go(b, a.pos); s.request(1, "along", [h.id, 0]); ok(a.on == h.id, "then"); s.hold(b, -1, 0); ok(b.on == -1 and not s.afoot(b), "with a carrier who is aboard they are out of reach")
	var e := s.spawn("enemy", h.pos + Vector2(3, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.state = "walk"; s.clock = 0.5; b.shade = false; b.water = 50.0; run(s, 8.0); ok(b.hp == 100.0 and b.water >= 50.0, "no raider and no sun gets at them: %.0f health, %.1f water" % [b.hp, b.water])
	e.pos = b.p2() + Vector2(0, 1); e.yaw = 0.0; e.dist = 1.0; s._enemy_strike(e, Data.ENEMIES.raider); ok(b.hp == 100.0 and b.on == -1, "no blow"); s._bite(serpent(s, b.p2())); ok(s.parts.jonah.bites == 0 and b.hp == 100.0, "no serpent"); s.parts.scapegoat.goat = b.name; ok(s.parts.scapegoat.bait().z == -1.0, "and no bait")
	s.let_go(a, a.pos); ok(s.afoot(b) and s.parts.scapegoat.bait().z > 0.0, "on the ground again they are")
## A serpent held back.
func test_steer_slow() -> void:
	var s := Sim.new(5); var c := Data.erg_center(0); var to := Sim.steer_worm(s.terrain, c, 0.3, 0.3, Data.TICK, true, Data.VILLAGE.held_back); ok(absf(Vector2(to.x, to.y).distance_to(c) - 0.9) < 0.001, "9 m/s"); to = Sim.steer_worm(s.terrain, c, 0.3, 0.3, Data.TICK); ok(absf(Vector2(to.x, to.y).distance_to(c) - 2.1) < 0.001, "21 as ever")
## The places behind the rider lie on the hide, in a row, and face the way it goes.
func test_worm_back() -> void:
	var s := Sim.new(5); var n := NativeWorms.new(); n.setup(s.terrain.nat); var c := Data.erg_center(0); var yaw := 0.3; var pos := c
	for i in 240: yaw += 0.4 / 60.0; pos += Vector2(-sin(yaw), -cos(yaw)) * 21.0 / 60.0; n.begin(); n.step(1, "ride", 3.0 + i / 60.0, pos, yaw, 1.0, 1.0 / 60.0)
	ok((n.back(1, 2) as Transform3D).origin.is_equal_approx(n.seat(1)), "ring 2 is the rider's"); var last := n.seat(1)
	for k in [3, 4, 5, 6]:
		var x: Transform3D = n.back(1, k); var way := (last - x.origin).normalized(); ok(last.distance_to(x.origin) > 4.6 and last.distance_to(x.origin) < 6.9 and (-x.basis.z).dot(way) > 0.8, "ring %d: %.1f m behind the one before, looking ahead" % [k, last.distance_to(x.origin)]); last = x.origin
		ok(x.basis.is_equal_approx(x.basis.orthonormalized()) and x.basis.y.y > 0.8 and x.basis.determinant() > 0.0 and x.origin.y > s.terrain.height(x.origin.x, x.origin.z) + 4.0, "upright, not scaled, on top")
	ok(n.back(9, 3) == Transform3D.IDENTITY and n.back(1, 99).is_finite() and n.back(1, -3).is_finite(), "nonsense harms nobody")
## A body on a roof stays there, whatever stands under it, for as long as the roof does. Under it, it gives way as before.
func test_body_roof() -> void:
	var got := []; var q := pair(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); s.credits = 1e9; a.pos = s.terrain.at(Vector2(24, 24)); s.request(1, "build", ["room", Vector2i(16, 16), 0]); var roof: Factory.B = s.fac.piece(Vector2i(17, 17), 1); ok(roof != null, "a room with a roof")
	var top := roof.level + Data.ROOM_H + 0.25; s.fac.add("crate", Vector2i(17, 17), 0); b.pos = Vector3(35, top, 35); got.clear(); s.kill_player(b); ok(b.pos.is_equal_approx(Vector3(35, top, 35)) and said_(got, "laid") == [[2, b.pos]], "on the roof over a chest: %s" % b.pos); run(s, 1.0); ok(absf(b.pos.y - top) < 0.01 and said_(got, "laid").size() == 1, "and stays there")
	for r in s.fac.shell.values().filter(func(o): return o.def.layer == 1): s.fac.remove(r)
	s.tick(); ok(b.pos.y < top - 2.0 and s.fac.at(Factory.tile(b.pos)) == null and said_(got, "laid").size() == 2, "the roof is gone: down, and not into the chest"); b.dead = 0.0; s.parts.lazarus.bodies.clear(); b.pos = s.terrain.at(Vector2(35, 35)); s.kill_player(b); ok(s.fac.at(Factory.tile(b.pos)) == null, "under it as ever")
## From a seat a jawbone meets raiders beside it, and no friend.
func test_jawbone_seat() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); s.gear = {Ada = ["jawbone"]}; var h := s.spawn("harvester", a.p2()); s.hold(a, h.id, 1); s.tick(); b.pos = s.terrain.at(a.p2() + Vector2(0, -2)); var e := s.spawn("enemy", a.p2() + Vector2(0, -2), "raider"); e.maxhp = 1e6; e.hp = 1e6
	s.request(1, "smite", [0.0, [2], [e.id]]); ok(e.state == "thrown" and b.on == 0 and s.parts.jawbone._rest.is_empty(), "the raider flies, the friend does not"); e.state = "walk"; run(s, 1.0); s.hold(a, serpent(s, a.p2()).id, 100); var at := e.pos; s.request(1, "smite", [0.0, [], [e.id]]); ok(e.state != "thrown" and e.pos == at, "not out of a belly")

# ---------------------------------------------------------------- the deck on the back of the Behemoth
## Where it is bought and where it is learned one reads that it can be lived on, and where one gets up.
func test_deck_known() -> void: for t: String in [Data.TECHS.behemoth.desc, Data.GIANTS.behemoth.say]: ok("on its back" in t and "stair at its tail" in t, "said: " + t)
## Its shape: a flat garden, a stair one can walk all the way, a rail one has to jump, a shell nobody stands on.
func test_deck_shape() -> void:
	ok(Deck.floor_y(Vector3(0, 17.75, 0)) == 17.75 and Deck.floor_y(Vector3(6.9, 17.75, 13.3)) == 17.75, "flat")
	for x in [0, 7]: for z in [0, 10]: ok(Deck.on_top(Deck.AT + Vector3(x, 0, z) * 2.0 * Vector3(1, 0, 1)), "corner %s is in the garden" % [[x, z]])
	var q := Vector3(2.6, 0.3, 38.2); var worst := 0.0; var under := 0.0
	while q.z > 14.0:
		var y := Deck.floor_y(q); worst = maxf(worst, absf(y - q.y)); q.y = y; if not Deck.on_top(q): under = maxf(under, Deck.shell_y(q) - y)
		q.z -= 0.25
	ok(worst <= 0.55 and q.y == 17.75, "one walks up without a jump: %.2f m at most, ends at %.2f" % [worst, q.y]); ok(under <= 0.25, "nowhere hidden in the shell: %.2f m" % under)
	q = Vector3(2.6, 17.75, 14.0); while q.z < 38.0: q.z += 0.25; var y := Deck.floor_y(q); worst = maxf(worst, absf(y - q.y)); q.y = y
	ok(worst <= 0.55 and q.y < 1.0, "and down again: %.2f" % worst)
	ok(Deck.rail(Vector3(9.0, 17.75, 2), Vector3(9.7, 17.75, 2)) and Deck.rail(Vector3(9.7, 17.75, 2), Vector3(9.0, 17.75, 2)), "the rail stops both ways"); ok(not Deck.rail(Vector3(9.0, 18.8, 2), Vector3(9.7, 18.8, 2)), "not who jumps"); ok(not Deck.rail(Vector3(2.6, 18.0, 17.7), Vector3(2.6, 18.0, 17.9)) and Deck.rail(Vector3(0.0, 18.0, 18.3), Vector3(0.0, 18.0, 18.5)), "open at the stair, not beside it"); ok(Deck.rail(Vector3(2.6, 17.75, -12.5), Vector3(2.6, 17.75, -13.1)), "nor in front")
	ok(Deck.slides(Vector3(0, 17.75, 0)) == Vector3.ZERO and Deck.slides(Vector3(2.6, 12.0, 28.6)) == Vector3.ZERO, "one stands on deck and stair"); var out := Deck.slides(Vector3(14, 14, 2)); ok(out.x > 8.0 and absf(out.length() - 9.0) < 0.01 and out.y == 0.0, "and slides off the shell: %s" % out)
	ok(Deck.floor_y(Vector3(20, 5, 0)) == -INF and Deck.floor_y(Vector3(2.6, 0.0, 39.0)) == -INF, "beyond it there is nothing")

## Where that place on it is seen: as every client has it hang, reckoned anew.
func seen_(s: Sim, e: Sim.Ent, q: Vector3) -> Vector3: var r := NativeRide.new(); r.setup(s.terrain.nat); return r.sit(1, e.pos, e.yaw, Deck.FEET, 0.0) * q
func upon(at := Vector2(60, 60)) -> Array:
	var s := sim(); s.raid_t = 1e9; s.worm_cd = 1e9; s.join(1, "A"); var e := s.spawn("harvester", at, "behemoth"); e.maxhp = 5200; e.hp = 5200; e.quiet = 1e9; e.yaw = 0.7; e.state = "idle"; var p: Sim.P = s.players[1]
	p.pos = seen_(s, e, Vector3(2.6, 0.3, 38.0)); s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); return [s, e, p, s.parts.village]
## Into the middle of the garden, from where all of it is in reach.
func up_(p: Sim.P) -> void: p.deck = Vector3(0, Deck.Y, 4)
func test_deck() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; ok(p.on == e.id and p.seat == 255, "up the stair"); up_(p)
	var had := s.storage.duplicate(); s.request(1, "deck_build", ["belt1", Vector2i(3, 3), 0]); s.request(1, "deck_build", ["wall", Vector2i(7, 3), 0]); ok(v.deck.pieces() == 0 and s.storage == had, "no streams, nothing beyond the edge")
	for x in 7: for y in 9: s.request(1, "deck_build", ["wall", Vector2i(x, y), 0])
	ok(v.deck.pieces() == 60 and had.plate - s.storage.plate == 480, "60 pieces, paid for"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == v.deck.rows() and v.deck.rows().size() == 60, "saved")
	ok(s.fac.of("wall").is_empty() and s.fac.count.get("wall", 0) == 0 and s.fac.all.size() == 1, "the plateau knows nothing of it"); e.hp = 5200.0; s._bite(s.spawn("worm", e.pos, "old")); ok(e.hp > 0.0 and v.deck.pieces() == 60 and p.on == e.id, "a bite it lives through costs no piece: %.0f" % e.hp)
	e.hp = 1000.0; var told := Probe_.new(); s.add_part("probe", told); s._bite(s.spawn("worm", e.pos, "old")); ok(s.giant("behemoth") == null and s.storage.plate == had.plate - 240 and p.on == 0, "lost: half of it in the stores, people on their feet"); ok(v.deck.pieces() == 0 and v.keep().is_empty() and p.hp == Data.PLAYER_HP, "nothing is left of it, and the blow was not theirs")
## Who may get on, and off.
func test_deck_on() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var q := Vector3(2.6, 0.3, 38.0); var there := p.pos; var low := [] ; s.emit = func(m, d, peer): low.append([m, d, peer])
	s.tick(); ok(p.pos.distance_to(there) < 0.01 and not s.afoot(p) and not s.in_belly(p), "where the stair is, and not on foot"); s.request(1, "deck_off", [there + Vector3(3, 0, 0)]); ok(p.on == 0 and p.pos == there + Vector3(3, 0, 0), "off where they say")
	p.pos = there + Vector3(200, 0, 0); s.request(1, "deck_on", [e.id, q]); ok(p.on == 0, "not from far away"); p.pos = there; for a in [[], [e.id], [e.id, 3], ["x", q], [e.id, Vector3(NAN, 0, 0)], [99999, q]]: s.request(1, "deck_on", a); ok(p.on == 0, "nonsense: %s" % [a])
	var h := s.spawn("harvester", e.pos); s.request(1, "deck_on", [h.id, q]); ok(p.on == 0, "only the Behemoth"); s.request(1, "deck_build", ["wall", Vector2i(3, 3), 0]); ok(s.parts.village.deck.pieces() == 0, "one builds only from up there")
	s.request(1, "deck_on", [e.id, q]); s.request(1, "deck_off", [there + Vector3(500, 0, 0)]); ok(p.on == 0 and p.p2().distance_to(e.pos) < 40.0, "nobody gets off half a map away"); p.pos = there; s.request(1, "deck_on", [e.id, q]); e.lift = 0.5; var was := s.time; run(s, 5.0); ok(p.on == e.id and s.time > was + 4.9, "they stay on while a cherub carries it"); up_(p)
	for a in [["deck_build"], ["deck_build", "wall"], ["deck_build", 3, Vector2i(1, 1), 0], ["deck_build", "wall", "x", 0], ["deck_build", "nothing", Vector2i(1, 1), 0], ["deck_build", "smelter", Vector2i(1, 1), 0], ["deck_line", "wall", [3]], ["deck_line", "wall"], ["deck_remove", 5], ["deck_remove", "x"], ["deck_bed", 1], ["deck_load", 1], ["deck_bed"], ["deck_load"]]: s.request(1, a[0], a.slice(1))
	ok(s.parts.village.deck.pieces() == 0 and s.parts.village.deck.fac.all.size() == 70 and s.beds.is_empty(), "nonsense builds nothing"); low.clear(); s.request(1, "deck_line", ["wall", [[Vector2i(1, 1), 0], [Vector2i(1, 1), 0], [Vector2i(9, 1), 0], [Vector2i(2, 1), 0]]])
	ok(low.filter(func(m): return m[0] == "dadd").map(func(m): return m[1][2]) == [Vector2i(1, 1), Vector2i(2, 1)] and low.all(func(m): return m[0] != "toast"), "a line leaves out what does not fit: %s" % [low]); s.storage.plate = 3; low.clear(); s.request(1, "deck_build", ["wall", Vector2i(4, 4), 0]); ok(low.any(func(m): return m[0] == "toast" and m[1][0] == "Not enough materials in company storage"), "poor")
	low.clear(); s.request(1, "deck_remove", [71]); ok(s.storage.plate == 11 and low.any(func(m): return m[0] == "ddel" and m[1] == [71]), "taken down for its full price: %s" % [low]); ok(s.parts.village.hello(p).rows.size() == 1 and s.parts.village.hello(p).aboard[0] == e.id, "whoever joins hears of all of it")

func house(s: Sim) -> void:   ## two by two tiles, a doorway to the west
	for t in [[2, 2, 0], [2, 3, 0], [4, 2, 0], [4, 3, 0], [2, 2, 1], [3, 2, 1], [2, 4, 1], [3, 4, 1]]: s.request(1, "deck_build", ["door" if t == [2, 2, 0] else "panel", Vector2i(t[0], t[1]), t[2]])
	for x in 2: for y in 2: s.request(1, "deck_build", ["roof", Vector2i(2 + x, 2 + y), 0])
func test_deck_room() -> void:
	var u := upon(); var s: Sim = u[0]; up_(u[2]); var d: Deck = u[3].deck; var said := []; s.emit = func(m, x, _p): if m == "toast": said.append(x[0])
	s.request(1, "deck_build", ["bed", Vector2i(5, 5), 0]); ok(d.pieces() == 0 and said == ["Needs a finished room"], "a bed needs a room: %s" % [said]); house(s); ok(d.pieces() == 12 and d.fac.indoors(Vector2i(2, 2)), "a room of %d pieces" % d.pieces())
	s.request(1, "deck_build", ["bed", Vector2i(3, 3), 0]); ok(d.pieces() == 13, "in it stands a bed"); s.request(1, "deck_build", ["panel", Vector2i(7, 0), 0]); s.request(1, "deck_build", ["panel", Vector2i(0, 10), 1]); s.request(1, "deck_build", ["panel", Vector2i(8, 0), 0]); s.request(1, "deck_build", ["crate", Vector2i(6, 6), 0]); ok(d.pieces() == 15 and said.count("Off the deck") == 2, "walls stand on the very edge, chests need all of their place: %s" % [said])
	var A := Deck.AT + Vector3(0, 17.75, 0); var out := A + Vector3(3.5, 0, 5.0); ok(d.wall(A + Vector3(3.5, 0, 7.0), A + Vector3(4.5, 0, 7.0)) != null, "the wall stops them"); ok(d.wall(out, out + Vector3(1, 0, 0)) == null, "the doorway does not")
	ok(d.surface(A + Vector3(5, 0, 5))[0] == 17.75 and d.surface(A + Vector3(5, 0, 5))[1] == null and d.surface(A + Vector3(5, 4.0, 5))[0] == 17.75 + Data.ROOM_H + 0.25 and d.surface(A + Vector3(-3, 0, 0))[0] == -INF, "floor, roof and nothing beyond"); ok(absf(d.surface(A + Vector3(7, 0, 7))[0] - 18.3) < 0.001 and d.surface(A + Vector3(7, 0, 7)).size() == 2, "one steps onto a bed")
	var o := Deck.new(s); o.put("wall", Vector2i(0, 0), 0); ok(o.surface(A + Vector3(1, 0, 1)).size() == 3 and o.surface(A + Vector3(1, Data.TOP.wall, 1))[0] == 17.75 + Data.TOP.wall and o.surface(A + Vector3(1, Data.TOP.wall, 1)).size() == 2, "not onto a bulwark, but one stands on it")
	var rows := d.rows(); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == rows, "a room is saved as it is")
	var plates: int = s.storage.plate; for i in rows: if i[1] in ["panel", "door"] and i[2] != Vector2i(7, 0) and i[2] != Vector2i(0, 10): s.request(1, "deck_remove", [i[0]])
	ok(s.storage.plate - plates == 7 * 2 + 3 + 4 and d.fac.of("bed").size() == 1 and d.pieces() == 3, "roofs that nothing holds come down with the last wall and are paid back: %d" % (s.storage.plate - plates)); t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == d.rows(), "a bed whose room was taken down stays, also in a save")
## What comes out of a file may be anything.
func test_deck_strange() -> void:
	var u := upon(); var s: Sim = u[0]; up_(u[2]); var v: Village = u[3]; house(s); s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); var good := v.deck.rows(); var id: int = good[-1][0]; v.deck.piece(id).data.chest.plate = 7; good = v.deck.rows()
	var bad := [[5, "wall", Vector2i(0, 0), 0, {}], [200, "belt1", Vector2i(0, 0), 0, {}], [201, "wall", Vector2i(9, 0), 0, {}], [202, "wall", Vector2i(5, 5), 0, {}], ["x"], 3, [203, "wall", 4, 0, {}], [id, "wall", Vector2i(0, 0), 0, {}], [204, "smelter", Vector2i(0, 0), 0, {}]]
	var w := Village.new(); w.s = s; w.take({rows = bad + good, next = "x", more = 1}); ok(w.deck.rows().filter(func(r): return r in good).size() == good.size() - 1 + int(id in w.deck.rows().map(func(r): return r[0]) and w.deck.piece(id).type == "crate"), "all that is sound is there"); ok(w.deck.rows().all(func(r): return r in good or r[1] == "wall"), "and nothing strange: %s" % [w.deck.rows()])
	w.take({rows = [[90, "crate", Vector2i(0, 0), 0, {plate = 900, nonsense = 4, gear = -3}]]}); ok(w.deck.rows() == [[90, "crate", Vector2i(0, 0), 0, {plate = 400}]], "a chest holds 400: %s" % [w.deck.rows()]); w.take({}); w.take({rows = 3}); var many := []; for i in 70: many.append([100 + i, "wall", Vector2i(i % 7, i / 7), 0, {}])
	w.take({rows = many}); ok(w.deck.pieces() == 60, "60 at most"); s.request(1, "deck_build", ["wall", Vector2i(0, 9), 0]); var save := s.to_save(); save.harvesters.clear(); var plate: int = save.storage.plate; var t := Sim.from_save(bytes_to_var(var_to_bytes(save))); t.join(1, "A"); t.raid_t = 1e9; run(t, 1.2)
	ok(t.parts.village.deck.pieces() == 0 and t.storage.plate == plate + 7 + (7 * 2 + 3 + 4 + 20 + 8) / 2, "a save without the Behemoth: as if it had just been lost, %d" % (t.storage.plate - plate))

	# a bed that is none: only their place to wake is lost
	u = upon(); s = u[0]; up_(u[2]); v = u[3]; s.request(1, "deck_build", ["wall", Vector2i(2, 2), 0]); save = s.to_save(); save.beds = {A = -v.deck.rows()[0][0], B = -12345, C = -3}; t = Sim.from_save(bytes_to_var(var_to_bytes(save))); t.raid_t = 1e9
	for i in 3: var p := t.join(i + 1, "ABC"[i]); ok(p.on == 0 and p.p2().distance_to(t.home()) < 30.0, "%s wakes at home" % p.name)
func test_deck_bed() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var d: Deck = u[3].deck; up_(p); house(s); s.request(1, "deck_build", ["bed", Vector2i(3, 3), 0]); var bed: Factory.B = d.of("bed")[0]; ok(s.beds.A == -bed.id, "whoever lays it wakes in it"); s.beds.clear(); s.request(1, "deck_bed", [bed.id]); ok(s.beds.A == -bed.id, "or asks for it")
	var said := []; s.emit = func(m, x, peer): said.append([m, x, peer])
	s.request(1, "deck_off", [p.pos]); s.kill_player(p); run(s, Data.LAZARUS.soon + 0.5); ok(p.dead == 0.0 and p.on == e.id and p.seat == 255 and p.deck.distance_to(Deck.place(bed)) <= 2.0 and Deck.tile(p.deck) != bed.pos and d.wall(Deck.place(bed), p.deck) == null, "up beside it: %s" % p.deck); var up := said.filter(func(m): return m[0] == "aboard"); ok(up.size() == 1 and up[0] == ["aboard", [e.id, p.deck], 1], "and is told so: %s" % [up])
	s.leave(1); p = s.join(1, "A"); ok(p.on == e.id and s.parts.village.hello(p).aboard == [e.id, p.deck], "whoever joins wakes there too"); var b := s.join(2, "B"); ok(b.on == 0 and not s.parts.village.hello(b).has("aboard"), "nobody else")
	# raised by a friend one stays where one fell
	s.request(1, "deck_off", [p.pos]); p.pos = s.terrain.at(Vector2(0, 300)); b.pos = p.pos; s.kill_player(p); ok(p.dead > 0.0, "fallen"); s.parts.lazarus.raise(p, b, 2); ok(p.on == 0 and p.p2().distance_to(Vector2(0, 300)) < 5.0, "raised by a friend where they lay"); s.kill_player(p); s.request(1, "wake", []); run(s, Data.LAZARUS.soon + 0.5); ok(p.on == e.id, "but alone they wake in their bed again")
	s.request(1, "deck_remove", [bed.id]); ok(s.beds.is_empty(), "no bed any more"); s.request(1, "deck_build", ["bed", Vector2i(3, 3), 0]); ok(s.beds.has("A"), "a new one"); e.hp = 1.0; s._bite(s.spawn("worm", e.pos, "old")); ok(s.beds.is_empty(), "lost with the Behemoth"); s.ents.clear(); p.dead = 0.0; p.hp = 100.0; s.kill_player(p); s.request(1, "wake", []); run(s, Data.LAZARUS.soon + 0.5); ok(p.dead == 0.0 and p.on == 0 and p.p2().distance_to(s.home()) < 30.0, "then they wake at home")

func test_deck_goods() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; up_(p); house(s); s.fac.remove(s.fac.home()); s._count_buildings(); s.fac.add("silo", Vector2i(-6, -6), 0); s._count_buildings(); run(s, 1.1); var bare := s._cap; var plain := s.fac.cap()
	for i in 2: s.request(1, "deck_build", ["rack", Vector2i(2 + i, 2), 0])
	ok(s.fac.extra.store == 600.0 and s.fac.cap() == plain + 600.0 and absf(s._cap - bare - 600.0 * maxf(1.0, s.cost_mul()) * s.mod("stores")) < 0.01, "two shelves: %.0f to %.0f" % [bare, s._cap]); e.pos = Vector2(0, 400); run(s, 1.1); ok(s._cap == bare and v.state().is_empty(), "none of it out in the garden"); e.pos = Vector2(60, 60); e.lift = 0.5; run(s, 1.1); ok(s._cap == bare, "nor in the air"); e.lift = 0.0; run(s, 1.1); ok(s._cap > bare and v.state() == {store = 600.0, mast = false}, "and back again")
	s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); var c: Factory.B = v.deck.of("crate")[0]; e.pos = Vector2(0, 400); p.pack = {plate = 100}; s.request(1, "deck_load", [c.id]); ok(c.data.chest == {plate = 100} and p.load() == 0, "a pack goes into it"); run(s, 5.0); ok(c.data.chest == {plate = 100}, "and stays there out in the garden"); s.storage.plate = 100; e.pos = Vector2(60, 60); run(s, 2.05); ok(c.data.chest.get("plate", 0) in [60, 80] and s.storage.plate == 200 - c.data.chest.plate, "at home 20 a second go to the stores: %s" % c.data.chest); run(s, 4.0); ok(c.data.chest.is_empty() and s.storage.plate == 200, "all of them")
	c.data.chest = {gear = 395}; p.pack = {plate = 9}; e.pos = Vector2(0, 400); s.request(1, "deck_load", [c.id]); ok(c.data.chest == {gear = 395, plate = 5} and p.pack == {plate = 4}, "no more than 400: %s %s" % [c.data.chest, p.pack]); s.storage.gear = int(bare); e.pos = Vector2(60, 60); s.storage.gear = int(s._cap) + 5000; run(s, 3.0); ok(c.data.chest.gear == 395 and not c.data.chest.has("plate"), "what the stores have no room for stays"); s.request(1, "deck_remove", [c.id]); ok(s.storage.gear == int(s._cap) + 5000 + 395 or s.storage.gear >= 5395, "taken down it gives back what it holds")
	# all hear what is in a chest when that changes, and only then
	var told := []; s.emit = func(m, x, peer): if m == "dchest": told.append([x, peer])
	s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); c = v.deck.of("crate")[0]; p.pack = {plate = 30}; e.pos = Vector2(0, 400); s.storage.plate = 0; s.request(1, "deck_load", [c.id]); ok(told == [[[c.id, {plate = 30}], 0]], "loaded: %s" % [told]); s.request(1, "deck_load", [c.id]); run(s, 3.0); ok(told.size() == 1, "nothing new, nothing said")
	e.pos = Vector2(60, 60); run(s, 4.0); ok(told.slice(1) == [[[c.id, {plate = 10}], 0], [[c.id, {}], 0]], "unloaded: %s" % [told]); ok(not v.hello(p).has("chests"), "whoever joins reads it in the rows")
	ok(not s.fac.trading(), "no trade without a mast"); s.request(1, "deck_build", ["mast", Vector2i(0, 0), 0]); ok(s.fac.trading() and v.state().mast, "a mast on the deck will do"); var had := s.credits; s.request(1, "sell", ["plate", 5]); ok(s.credits > had, "the market buys"); s.request(1, "deck_remove", [v.deck.of("mast")[0].id]); ok(not s.fac.trading(), "gone with it")
func test_deck_watch() -> void:
	var u := upon(Vector2(0, 400)); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var v: Village = u[3]; up_(u[2]); e.yaw = 0.0; s.request(1, "deck_build", ["turret", Vector2i(6, 5), 0]); s.tick(); ok(s.fac.sat == 0.0 or s.fac.of("turret").is_empty(), "no power anywhere"); var said := []; s.emit = func(m, x, _p): if m == "dshot": said.append(x)
	var eye: Vector3 = seen_(s, e, Deck.place(v.deck.of("turret")[0])); var foe := func(far: float) -> Sim.Ent:
		var o := s.spawn("enemy", Vector2(eye.x + far, eye.z), "raider"); o.maxhp = 40.0; o.hp = 40.0; o.cd = 1e9; o.state = "stagger"; o.t = 1e9; return o
	var near: Sim.Ent = foe.call(20.0); var far: Sim.Ent = foe.call(40.0); for i in 8: s.parts.village.second()
	ok(not s.ents.has(near.id) and s.ents.has(far.id) and far.hp == 40.0, "an eye strikes 20 m away, not 40"); ok(said.size() >= 1 and said[0][0] == v.deck.of("turret")[0].id, "everybody sees it: %s" % [said])
	s.ents.erase(far.id); for i in 3: s.request(1, "deck_build", ["repair", Vector2i(1 + i, 1), 0])
	e.hp = 1000.0; for i in 10: v.second()
	ok(e.hp == 1100.0, "three balms mend it as one does: %.0f" % e.hp); var h := s.spawn("harvester", e.pos + Vector2(10, -4)); h.maxhp = 600.0; h.hp = 100.0; v.second(); ok(h.hp == 130.0, "others by each: %.0f" % h.hp); e.hp = 5199.0; v.second(); ok(e.hp == 5200.0, "no more than whole")
	var w := s.fac.add("wall", Vector2i(2, 196), 0); w.hp = 100.0; v.second(); ok(w.hp > 100.0, "and what stands near it: %.0f" % w.hp)
## On a slope the host has everybody on it where they are seen: it leans, settles and drives there as on every screen.
func test_deck_lean() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; e.yaw = PI * 0.5; e.pos = Vector2(10, 20); ok((v.hull(e) * Vector3(0, 0, -5)).distance_to(v.hull(e).origin + Vector3(-5, 0, 0)) < 0.2, "ahead is ahead")
	var r := RandomNumberGenerator.new(); r.seed = 5; var n := 0; var off := 0.0; var flat := 0.0; var eye := 0.0; s.request(1, "deck_build", ["turret", Vector2i(3, 5), 0])
	for i in 400:
		var at := Vector2.from_angle(r.randf() * TAU) * r.randf_range(140, 900); var yaw := r.randf() * TAU; var tail := at + Vector2(sin(yaw), cos(yaw)) * 38.0; var hill := absf(s.terrain.height(tail.x, tail.y) - s.terrain.height(at.x, at.y)); if hill < 6.0 or hill > 12.0 or n >= 20: continue
		n += 1; e.pos = at; e.yaw = yaw; e.to = at
		for q: Vector3 in [Vector3(-6, Deck.Y, 8), Vector3(2.6, 12, 28.6), Deck.LADDER, Vector3(2.6, -6, 38.6)]:
			p.deck = q; s._seats(); var to := seen_(s, e, q); off = maxf(off, p.pos.distance_to(to)); flat = maxf(flat, to.distance_to(s.terrain.at(at) + q.rotated(Vector3.UP, yaw)))
		eye = maxf(eye, v._ground(e, Vector3(0, Deck.Y, 4)).distance_to(seen_(s, e, Vector3(0, Deck.Y, 4))))
	ok(n == 20 and flat > 5.0, "%d slopes, up to %.1f m from where it would be on flat ground" % [n, flat]); ok(off < 0.01 and eye < 0.01, "they are where they are seen: %.3f, %.3f m" % [off, eye])
	# in the air it hangs level: beneath who flies it, or as high as it is brought home
	var c := s.crane(); if c == null: c = s.spawn("airlifter", e.pos)
	p.deck = Vector3(0, Deck.Y, 0); c.hopper = e.id; e.lift = 0.5; c.y = s.terrain.height(e.pos.x, e.pos.y) + 40.0; s._seats(); ok(p.pos.distance_to(Vector3(e.pos.x, c.y + Deck.Y, e.pos.y)) < 0.01, "under the cherub: %s" % p.pos); c.hopper = 0.0; s._seats(); ok(absf(p.pos.y - s.terrain.bed(e.pos, 58.0) - 58.0 - Deck.Y) < 0.01, "and on its way home")
## The same after three hundred drives over the fields, however each machine came to see it: the host in its coarse steps, also after it hung for
## seconds or was loaded a moment ago, somebody at 60 pictures a second on their own late clock, and who joined just now.
func test_deck_driven() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var v: Village = u[3]; var r := RandomNumberGenerator.new(); r.seed = 7; var most := {}; var n := 0; var lean := 0.0; var foot := Vector3(2.6, -6, 38.6)
	while n < 300:
		var at := Vector2.from_angle(r.randf() * TAU) * r.randf_range(200, 800); var yaw := r.randf() * TAU; var h: float = s.terrain.height(at.x, at.y); if s.terrain.is_rock(at.x, at.y) or [38.5, 19.0, -19.0, -38.5].any(func(k): return absf(s.terrain.height(at.x - sin(yaw) * k, at.y - cos(yaw) * k) - h) > 12.7): continue
		n += 1; var d := NativeRide.new(); d.setup(s.terrain.nat); d.take(at, yaw, 0.0); var steer := r.randf_range(-0.6, 0.6); var way := []; for i in 150: var x := d.crawl(1.0 if i < 100 else 0.0, steer, 3.6, true, 37.0, 0.1); way.append([Vector2(x[0], x[1]), x[2]])
		var c := NativeRide.new(); c.setup(s.terrain.nat); var late := NativeRide.new(); late.setup(s.terrain.nat); var x := Transform3D(); var y := Transform3D(); v._ride = null; var hung := n % 3 == 0
		for i in 150:
			e.pos = way[i][0]; e.yaw = way[i][1]; if n % 3 == 1 and i == 140: v._ride = null   # loaded
			if not (hung and i > 60 and i < 85): v.hull(e, 0.1)
			for k in 6: var j := maxi(i - 2, 0); var f := k / 6.0; var to: Vector2 = way[j][0].lerp(way[j + 1][0], f); x = c.sit(1, to, lerp_angle(way[j][1], way[j + 1][1], f), Deck.FEET, 1.0 / 60.0); if i > 139: y = late.sit(1, to, lerp_angle(way[j][1], way[j + 1][1], f), Deck.FEET, 1.0 / 60.0)
		var here := v.hull(e) * foot; var kind: String = ["hung", "loaded", "host"][n % 3]; most[kind] = maxf(most.get(kind, 0.0), here.distance_to(x * foot)); most.late = maxf(most.get("late", 0.0), y.origin.distance_to(x.origin) + (y * foot).distance_to(x * foot)); lean = maxf(lean, x.basis.y.angle_to(Vector3.UP))
	ok(lean > 0.2 and most.values().all(func(k): return k < 0.35), "at the foot of its ladder two machines have it so many metres apart: %s" % most)
## Whoever walks up there: their place travels in the frame of the hull, so do body and eyes, and it comes out again as it went in.
func test_deck_wire() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; s.ents.erase(e.id); e.id = 70000; s.ents[70000] = e; p.on = 70000; var q := Vector3(-6.25, 17.75, 13.1); p.deck = q; p.yaw = 1.0 + e.yaw; p.look = -2.0 + e.yaw; p.pos = s.seat_pos(p)
	var v: Array = Wire.unpack_people(Wire.pack_people(s.player_snapshot()))[0]; ok(v[1].distance_to(q) < 0.001 and v[13] == 70000 and v[14] == 255, "place, hull and that they walk: %s" % [v]); ok(absf(v[2] - 1.0) < 0.01 and absf(v[12] + 2.0) < 0.01, "body and eyes from the hull: %.3f, %.3f" % [v[2], v[12]])
	e.yaw += 2.0; e.pos += Vector2(30, 0); s.tick(); ok(p.pos.distance_to(seen_(s, e, q)) < 0.01 and p.deck == q, "it takes them along"); p.seat = 3; v = Wire.unpack_people(Wire.pack_people(s.player_snapshot()))[0]; ok(v[1].distance_to(p.pos) < 0.001, "on a seat as ever")
## From where they stand they reach what is near, not the other end of the garden.
func test_deck_reach() -> void:
	var u := upon(); var s: Sim = u[0]; var p: Sim.P = u[2]; var d: Deck = u[3].deck; s.request(1, "deck_build", ["wall", Vector2i(1, 1), 0]); ok(d.pieces() == 0, "not from the foot of the stair"); up_(p); house(s)
	for q in [["wall", Vector2i(0, 0)], ["crate", Vector2i(5, 5)], ["bed", Vector2i(3, 3)]]: s.request(1, "deck_build", [q[0], q[1], 0])
	ok(d.pieces() == 15, "from the middle all of it: %d" % d.pieces()); var bed: int = d.of("bed")[0].id; var chest: int = d.of("crate")[0].id; s.beds.clear(); p.pack = {plate = 5}; p.deck = Vector3(2.6, 0.3, 38.0)
	s.request(1, "deck_bed", [bed]); s.request(1, "deck_load", [chest]); s.request(1, "deck_remove", [chest]); s.request(1, "deck_line", ["wall", [[Vector2i(6, 0), 0]]]); ok(s.beds.is_empty() and p.pack == {plate = 5} and d.pieces() == 15, "nothing from down there")
	p.deck = Deck.place(d.piece(chest)) + Vector3(0, 0, 2); s.request(1, "deck_load", [chest]); ok(p.pack.is_empty(), "beside it one may")
## Whoever falls up there lies there, goes with it, is called back there and may be carried off.
func test_deck_body() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); var got := []; s.emit = func(m, d, p = 0): got.append([m, d, p])
	up_(a); s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); var part: Part = s.parts.lazarus
	b.deck = Deck.place(s.parts.village.deck.of("crate")[0]) + Vector3(0.3, 0, 0); s.hold(b, e.id, 255); a.deck = b.deck + Vector3(-2, 0, 0); s.kill_player(b); ok(b.dead > 8.0 and b.on == e.id and b.seat == 255 and Deck.on_top(b.deck) and b.deck.y == Deck.Y and Deck.tile(b.deck) != Vector2i(5, 5), "they lie up there, not in the chest: %s" % b.deck)
	ok(said_(got, "laid") == [[2, b.deck, e.id]], "all hear where: %s" % [said_(got, "laid")]); var q := b.deck; e.pos += Vector2(40, 0); e.yaw += 1.0; run(s, 1.0); ok(b.deck == q and b.pos.distance_to(seen_(s, e, q)) < 0.15 and said_(got, "laid").size() == 1, "and go with it, still: %.3f m" % b.pos.distance_to(seen_(s, e, q)))
	got.clear(); part.raise(b, a, 2); ok(b.dead == 0.0 and b.on == e.id and b.deck == q, "called back there"); ok(got.map(func(m): return m[0]).find("spawn") < got.map(func(m): return m[0]).find("aboard") and said_(got, "aboard") == [[e.id, q]], "and stand there: %s" % [said_(got, "aboard")])
	s.kill_player(b); a.deck = b.deck + Vector3(1, 0, 0); s.request(1, "bear", [2]); ok(b.on == -1 and a.on == e.id, "over a shoulder: %d" % b.on); a.deck = Vector3(-3, Deck.Y, 0); s.request(1, "set_down", [Vector3(-3, Deck.Y, -1)]); ok(b.on == e.id and b.seat == 255 and b.deck.distance_to(Vector3(-3, Deck.Y, -1)) < 0.01, "set down elsewhere up there: %s" % b.deck)
	s.request(1, "bear", [2]); s.request(1, "deck_off", [a.pos]); ok(b.on == -1 and a.on == 0, "carried off"); s.request(1, "set_down", [a.pos]); ok(b.on == 0 and b.dead > 0.0 and b.pos.y < s.terrain.height(b.pos.x, b.pos.z) + 0.5, "and laid on the ground"); s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38)])
	# it breaks under one who lies there
	up_(b); s.hold(b, e.id, 255); s.ents.erase(e.id); s.tick(); ok(b.on == 0 and b.dead > 0.0 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.1, "nothing is left of it: they lie on the ground")
## With a friend on the shoulder up the stair and about, and off into the air from there.
func test_deck_carry() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); var got := []; s.emit = func(m, d, p = 0): got.append([m, d, p])
	s.request(1, "deck_off", [a.pos]); b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); ok(b.on == -1 and a.on == e.id, "both are up")
	up_(a); s.tick(); ok(b.pos.distance_to(a.pos) < 2.0, "the friend is where the shoulder is"); s.request(1, "set_down", [a.deck + Vector3(0, 0, -30)]); ok(b.on == e.id and b.deck.distance_to(a.deck) < 4.01 and said_(got, "aboard") == [[e.id, b.deck]], "set down on the deck, near: %s" % b.deck)
	s.parts.carry.rest.clear(); b.deck = a.deck + Vector3(1, 0, 0); var fair := s.may_prank(a, b); s.request(1, "lift", [2]); ok(fair and b.on == -1, "lifted up there"); got.clear(); for i in Data.CARRY.kicks: s.request(2, "kick", [])
	ok(b.on == e.id and b.seat == 255 and b.deck.distance_to(a.deck) < 1.5, "free: beside who carried them: %d %s" % [b.on, b.deck])
	s.parts.carry.rest.clear(); s.parts.carry.chain.clear(); b.deck = a.deck + Vector3(1, 0, 0); s.request(1, "lift", [2]); var from := a.deck + Vector3.UP * 1.5; s.request(1, "throw", [from, Vector3(5, 5, 0), 2]); ok(b.on == 0 and b.pos.distance_to(u[3].hull(e) * from) < 0.01 and said_(got, "thrown").size() == 1, "thrown over the rail"); s.parts.carry.rest.clear(); b.pos = a.pos; s.request(2, "deck_on", [e.id, a.deck]); ok(b.on == e.id, "and landed up there again")
	b.deck = a.deck + Vector3(8, 0, 0); s.request(1, "lift", [2]); ok(b.on == e.id, "out of reach")
	# under a cherub in full flight, where their own machine has the hull metres from where the host has it: thrown from the shoulder all the same, and nobody reaches further
	var c := s.crane(); if c == null: c = s.spawn("airlifter", e.pos)
	c.hopper = e.id; e.lift = 0.5; c.y = s.terrain.height(e.pos.x, e.pos.y) + 60.0; for far in [1.5, 30.0]: s.parts.carry.rest.clear(); s.parts.carry.chain.clear(); b.deck = a.deck + Vector3(1, 0, 0); s.hold(b, e.id, 255); s.request(1, "lift", [2]); s.request(1, "throw", [a.deck + Vector3(0, far, 0), Vector3(5, 5, 0), 2]); ok(b.on == 0 and b.pos.distance_to(u[3].hull(e) * (a.deck + Vector3(0, minf(far, 4.0), 0))) < 0.01, "in flight, from %.1f m up: %s" % [far, b.pos - a.pos])
## Whoever goes up onto the deck leaves their beast below. It does nothing for them until they are down again, and then it is beside them however far the hull went.
func test_deck_beast() -> void:
	for kind in ["raven", "hare", "lion", "dove", "lamb", "fox", "ass"]:
		var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var got := []; var b: Beasts = s.parts.beasts; b._open(); s.request(1, "deck_off", [p.pos]); var from := p.pos; s.level = 4; var id := own_(s, 1, kind, "Kevin"); s.emit = func(m, d, to = 0): got.append([m, d, to])
		p.pos = from; s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); ok(p.on == e.id, "up, with a %s below" % kind); up_(p); run(s, 1.0); var at := beast_at(b.herd, id); p.hp = 50.0; p.water = 100.0; b._found.A = 1.0
		var n := s.spawn("worm", p.p2()); n.state = "approach"; n.target = p.p2(); n.pos = p.p2() + Vector2(20, 0); s.raid_t = 50.0; got.clear(); for i in 20: b.tick(0.1); b.second()
		s.request(1, "scout", []); s.ents.erase(n.id); s.raid_t = 1e9
		ok(said_(got, "toast").is_empty() and said_(got, "scouted").is_empty() and b.lions().is_empty() and p.hp == 50.0 and b._found.A == 1.0, "%s: nothing from it up there: %s" % [kind, got]); ok(s.pack_max(p) == Data.PACK + (Data.HELPS.ass if kind == "ass" else 0), "what is in the bags stays there")
		ok(b.mine.get(1) == id and beast_at(b.herd, id).distance_to(at) < 0.01, "it waits where it was"); e.pos = Vector2(-60, -60); run(s, 1.0); ok(beast_at(b.herd, id).distance_to(at) < 0.01, "also when they are driven away"); s.request(1, "deck_off", [p.pos]); ok(p.on == 0, "down"); run(s, 1.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 10.0, "beside them again: %.1f m" % beast_at(b.herd, id).distance_to(p.p2()))
	# a wild one stands right below them
	var u := upon(); var s: Sim = u[0]; var p: Sim.P = u[2]; var b: Beasts = s.parts.beasts; var wild: int = b.bring("fox", p.p2(), 1); up_(p); s.request(1, "name_ask", [wild]); ok(b.asks.is_empty(), "nobody up there names one"); b.given.fox = ["Kevin", "A", 1]; p.pack = {raw_spice = 5}; s.request(1, "tame", [wild]); ok(b.mine.is_empty() and p.pack.raw_spice == 5, "nor makes it theirs"); s.request(1, "deck_off", [p.pos]); p.pos = s.terrain.at(beast_at(b.herd, wild)); s.request(1, "tame", [wild]); ok(b.mine.get(1) == wild, "down here they do")
## The lampstand is all that the darkness finds on the deck. It is lit by hand up there, on whatever power there is, and is none of the seven.
func test_deck_lampstand() -> void:
	var u := upon(Vector2(0, 40)); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; var q: Plagues = s.parts.plagues; var got := []; s.level = 4; for t in Data.TECHS: s.techs[t] = true
	for k in Data.ITEMS: s.storage[k] = 2000
	up_(p); s.request(1, "deck_build", ["lampstand", Vector2i(3, 5), 0]); s.request(1, "deck_build", ["lampstand", Vector2i(3, 0), 0]); var l := v.lamps(); ok(l.size() == 2, "two up there"); var one: int = -l[0].id; var two: int = -l[1].id
	s.request(1, "lamp_light", [one]); ok(q.now == {}, "nothing to light"); s.emit = func(m, d, to = 0): got.append([m, d, to])
	q.begin("darkness"); ok(said_(got, "plague")[0][3] == [one, two] and q.state().out == [one, two], "both go out: %s" % [q.state()]); ok(q._lamps() == 0, "none that counts")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.plagues.state().out == [one, two], "a save knows it")
	s.trust = false; p.deck = Vector3(0, Deck.Y, 10); s.request(1, "lamp_light", [two]); ok(q._out(two), "too far away"); s.request(1, "deck_off", [p.pos]); p.pos = v.world(p, Vector3.ZERO); s.request(1, "lamp_light", [one]); ok(q._out(one), "nor from the ground"); s.hold(p, e.id, 255); p.deck = Deck.place(v.lamp(-one)) + Vector3(0, 0, 2)
	s.request(1, "lamp_light", [one]); ok(q.state().out == [two] and q.state().n == 0 and q.now.deeds.is_empty(), "one burns, and is no deed: %s" % q.state()); s.request(1, "lamp_light", [-9999]); s.request(1, "lamp_light", [0]); ok(q.state().out == [two], "nothing there")
	s.fac.add("lampstand", Vector2i(4, 4), 0); s.request(1, "deck_build", ["lampstand", Vector2i(4, 6), 0]); ok(v.lamps().size() == 3 and q.now.deeds.is_empty() and q.state().out == [two], "one set up in the dark burns, and is no deed either: %s" % q.now.deeds)
	s.request(1, "deck_remove", [-two]); p.deck = Deck.place(v.lamp(-two)) + Vector3(0, 0, 2) if v.lamp(-two) else p.deck; s.request(1, "deck_remove", [-two]); ok(v.lamp(-two) == null and q.state().out.is_empty(), "nobody is told of one that is gone"); q.finish(false); ok(q.state() == {}, "light")
	# the other three find nothing up there
	works(s); for k in ["frogs", "locusts", "blood"]: q.begin(k); q.second(); ok(v.deck.fac.hindered.is_empty(), "%s: nothing slows down up there" % k); q.finish(false)
	q.begin("locusts"); q.now.cloud.at = p.p2(); q.now.cloud.to = p.p2(); q.now.blows = 0; q.blow(p); ok(q.now.blows == 0, "no blade reaches them from there"); q.finish(false)
## With frogs in hand somebody walks up. They let them go only from the ground, and one on a head stays there.
func test_deck_frogs() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var b := s.join(2, "B"); var q: Plagues = s.parts.plagues; p.fair = true; b.fair = true; s.request(1, "deck_off", [p.pos]); var foot := p.pos; works(s); q.begin("frogs"); var all := q.frogs.size(); s.trust = true
	var take := func(who: Sim.P) -> void: var o: Dictionary = q.frogs.filter(func(x): return x.at != 0)[0]; who.pos = s.terrain.at(Vector2(o.x, o.z) + Vector2(0, 1)); s.request(who.peer, "frog_take", [o.i])
	take.call(p); take.call(p); b.pos = p.pos; s.request(1, "frog_head", [2]); take.call(p); ok(q._in_hand(p).size() == 2 and q.heads.has(2), "two in hand, one on a friend's head"); var left := q.frogs.size(); ok(left == all - 1, "one fewer")
	for x: Sim.P in [p, b]: x.pos = foot; s.request(x.peer, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); up_(x)
	run(s, 1.0); ok(p.on == e.id and b.on == e.id and q._in_hand(p).size() == 2 and q.heads.has(2), "all of them are up there"); var got := []; s.emit = func(m, d, to = 0): got.append([m, d, to])
	s.request(1, "frog_free", [p.pos.x, p.pos.z]); ok(q._in_hand(p).size() == 2 and got.any(func(g): return g[0] == "frogs" and g[2] == 1), "not let go up there, and their machine is told")
	e.pos = Vector2(Data.PLATEAU_R + 80.0, 0); run(s, 0.2); s.request(1, "frog_free", [p.pos.x, p.pos.z]); ok(q.frogs.size() == left, "nor beyond the edge"); s.request(1, "frog_head", [2]); ok(q._in_hand(p).size() == 2, "nobody is crowned up there"); s.request(1, "deck_off", [p.pos]); s.request(1, "frog_free", [p.pos.x, p.pos.z]); ok(q._in_hand(p).is_empty() and q.frogs.size() == left - 2, "down there they are gone for good")
	s.request(2, "deck_off", [b.pos]); take.call(b); s.hold(b, e.id, 255); up_(b); run(s, 0.1); ok(q._in_hand(b).size() == 1, "one more goes up"); s.kill_player(b); run(s, 0.1); ok(b.dead > 0.0 and q._in_hand(b).is_empty(), "whoever falls up there has none in hand")
## The hull turns while their machine is silent: it takes them round, and nobody sees them turned the other way.
func test_deck_stall() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; up_(a); a.yaw = e.yaw + 0.3; a.look = e.yaw - 0.2; var row := func() -> Array: return s.player_snapshot()[0]
	for i in 12:
		e.yaw = wrapf(e.yaw + 0.4, -PI, PI); ok(absf(angle_difference(row.call()[2], 0.3)) < 0.011 and absf(angle_difference(row.call()[12], -0.2)) < 0.011, "between two ticks: %s %s" % [row.call()[2], row.call()[12]])
		s.tick(); ok(absf(angle_difference(row.call()[2], 0.3)) < 0.011 and absf(angle_difference(row.call()[12], -0.2)) < 0.011 and absf(angle_difference(a.yaw, e.yaw + 0.3)) < 0.001, "and after one: %s %s" % [row.call()[2], row.call()[12]])
	var q := a.deck; s.request(1, "deck_off", [a.pos]); a.yaw = 1.25; e.yaw += 1.0; s.tick(); ok(a.on == 0 and a.yaw == 1.25 and q == a.deck, "on the ground it turns nobody")
## The end of the ladder is as far below the hull as the ground there, which the host does not count against anybody. Off it one falls.
func test_deck_ladder_host() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); var q := Vector3(2.6, -18.0, 38.6); s.trust = true
	s.request(1, "deck_off", [a.pos]); a.pos = seen_(s, e, q) + Vector3(0, -9, 0); s.request(1, "deck_on", [e.id, q]); ok(a.on == e.id and a.deck == q, "at the lower end of it: %d" % a.on); ok(Deck.hangs(q) and Deck.hangs(Vector3(9, -7, 30)) and not Deck.hangs(Vector3(2.6, 0.3, 38.2)) and not Deck.hangs(Vector3(2.6, 9.0, 30)) and not Deck.hangs(Vector3(0, Deck.Y, 0)), "what is on it and what is not")
	b.pos = a.pos; s.hold(b, -1, 0); ok(b.on == -1 and not s.parts.village.set_down(b, a), "nobody is set down in the air"); s.let_go(b, a.pos); ok(b.on == 0, "but let go of")
	s.kill_player(a); ok(a.on == 0 and a.dead > 0.0 and absf(a.pos.y - s.terrain.height(a.pos.x, a.pos.z)) < 0.3, "who falls there lies on the ground: %s" % a.pos); s.parts.lazarus.raise(a, b, 2)
	a.pos = seen_(s, e, Vector3(2.6, 0.3, 90)); s.request(1, "deck_on", [e.id, q]); ok(a.on == 0, "not from far away")
## A bed or the home below the hull is no place to be called forth for whoever lies on its deck.
func test_deck_called() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); up_(a); b.deck = a.deck + Vector3(1, 0, 0); s.hold(b, e.id, 255); s.kill_player(b); s.tick(); ok(b.on == e.id and b.dead > 0.0, "they lie up there")
	var t := Factory.tile(a.pos); var bed := s.fac.add("bed", t, 0); ok(bed != null and s.parts.lazarus.place(a.p2()), "a bed right below"); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == Data.LAZARUS.hp_here and not s.parts.lazarus.linen.has(2), "raised where they lie, not as if in bed: %s" % b.hp)
	var own: Factory.B = s.parts.village.deck.put("bed", Vector2i(3, 5), 0); s.kill_player(b); s.request(1, "call", [2]); ok(own != null and b.dead == 0.0 and b.hp == Data.LAZARUS.hp and b.on == e.id, "a bed up there does: %s" % b.hp)
## Who is on the deck, on its ladder, over the shoulder of somebody up there or in a seat when a game begins plays, and afterwards stands
## where they stood: up there wherever the hull is by now, on the ground if it is gone. Whoever sat stands beside it, as from any seat.
func test_deck_games() -> void:
	for what in ["race", "derby", "hide"]: for gone in [false, true]:
		var said := []; var s := seventh(6, said); var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.yaw = 0.7; e.state = "idle"; var h := s.spawn("harvester", Vector2(30, -40)); h.maxhp = 600.0; h.hp = 600.0
		var at := {1: Vector3(3, Deck.Y, 5), 2: Vector3(2.6, -4.0, 38.6), 3: Vector3(-3, Deck.Y, 9)}; var l := s.players; for k in at: l[k].deck = at[k]; s.hold(l[k], e.id, 255)
		s.hold(l[4], -3, 0); l[5].pos = s.terrain.at(h.pos); s.request(5, "enter", [h.id]); l[6].pos = l[5].pos; s.request(6, "along", [h.id, 1]); s._seats(); ok(l[4].on == -3 and l[6].on == h.id and l[6].seat == 1, "all in place")
		var g := play(s, what); ok(l.values().all(func(p): return p.on == 0 and p.pos.y < s.terrain.height(p.pos.x, p.pos.z) + 6.0) and g.who.size() == 6, "%s: all six play, on the ground: %s" % [what, l.values().map(func(p): return [p.on, p.pos.y - s.terrain.height(p.pos.x, p.pos.z)])])
		if what != "hide": ok(l.values().all(func(p): return p.vehicle + p.worm == g.who[p.peer].ent), "%s: on what they were lent" % what)
		e.pos += Vector2(70, -30); e.yaw = -1.0; if gone: s.ents.erase(e.id); s.happen("giant_lost", "", ["behemoth"])
		var shelf: Factory.B = null if gone else s.parts.village.deck.put("rack", Deck.tile(at[3]), 0); said.clear(); g._over([]); s.tick()
		if gone: ok([1, 2, 3, 4].all(func(k): return l[k].on == 0 and absf(l[k].pos.y - s.terrain.height(l[k].pos.x, l[k].pos.z)) < 0.1 and l[k].p2().distance_to(Vector2(60, 60)) < 24.0), "%s: gone, so on the ground where it stood" % what)
		else:
			ok([1, 2].all(func(k): return l[k].on == e.id and l[k].seat == 255 and l[k].deck == at[k] and l[k].p2().distance_to(e.pos) < 40.0), "%s: up there and on the ladder, where it is now" % what)
			ok(l[3].on == e.id and shelf != null and s.parts.village.deck.surface(l[3].deck).size() < 3 and l[3].deck.distance_to(at[3]) < 3.5, "%s: beside the shelves somebody put there: %s" % [what, l[3].deck]); ok(l[4].on == e.id and l[4].deck.distance_to(at[3]) < 3.5, "%s: and whom they carried: %d, %s" % [what, l[4].on, l[4].deck])
			var put := said.filter(func(q): return q[0] in ["held", "aboard"] and q[2] == 1); ok(put.map(func(q): return q[0]) == ["held", "held", "aboard"] and put[0][1].size() == 5 and put[1][1][0] == e.id and put[2][1] == [e.id, at[1]], "%s: told out of the game first, then up: %s" % [what, put])
		ok(l[5].on == 0 and l[6].on == 0 and l[6].p2().distance_to(h.pos) < 14.0, "%s: whoever sat stands beside it" % what)
## What is lent for a game carries nobody else, and who plays climbs on nothing.
func test_along_games() -> void:
	var s := seventh(4); s.request(1, "game_call", ["derby"]); s.request(2, "game_join", []); var g: Games = s.parts.games; g.time_left = 0.01; run(s, 3.2); var mine: Sim.Ent = s.ents[g.who[1].ent]; s.players[3].pos = s.terrain.at(mine.pos); s.request(3, "along", [mine.id, 0]); ok(g.phase == "run" and mine.driver == 1 and s.players[3].on == 0, "nobody on a harvester in the ring"); g._over([])
	s.request(1, "game_call", ["race"]); s.request(2, "game_join", []); g.time_left = 0.01; run(s, 3.2); mine = s.ents[g.who[1].ent]; s.players[3].pos = s.terrain.at(Village.ring3(mine)); s.request(3, "along", [mine.id, 0]); ok(mine.sub == "young" and mine.driver == 1 and s.players[3].on == 0, "nor behind a racer"); g._over([])
	var h := s.spawn("thopter", Vector2(30, 60)); h.y = s.terrain.height(30, 60); h.maxhp = 100.0; h.hp = 100.0; s.players[4].pos = s.terrain.at(h.pos); s.request(4, "enter", [h.id]); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; s.tick(); s.players[1].pos = s.terrain.at(h.pos); s.request(1, "along", [h.id, 0]); ok(h.driver == 4 and s.players[1].on == 0, "nor does anybody hide on a wheel of eyes"); s.players[3].pos = s.players[1].pos; s.request(3, "along", [h.id, 0]); ok(s.players[3].on == h.id, "whoever does not play may")
## In a rest the shell stands like all works, with whoever is on it. Its eyes keep watch.
func test_deck_rest() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; s.techs["autopilot"] = true; e.auto = true; e.pos = Data.erg_center(0); e.state = "go"; e.target = e.pos + Vector2(0, 250); up_(p); var from := e.pos; run(s, 5.0); ok(e.pos.distance_to(from) > 2.0, "it drives by itself: %.1f m" % e.pos.distance_to(from)); s.parts.sabbath.begin(); run(s, 2.0); from = e.pos; run(s, 20.0)
	ok(s.resting() and e.pos == from and p.on == e.id and p.seat == 255, "it stands, and they stay: %.2f m" % e.pos.distance_to(from))
	var v: Village = u[3]; var b := v.deck.put("turret", Vector2i(3, 3), 0); var foe := s.spawn("enemy", e.pos + Vector2(12, 0), "raider"); foe.maxhp = 500.0; foe.hp = 500.0; foe.state = "walk"; run(s, 2.1); ok(b != null and (not s.ents.has(foe.id) or foe.hp < 500.0), "its eye still strikes")
	s.parts.sabbath._end(true); run(s, 20.0); ok(e.pos.distance_to(from) > 5.0 and p.on == e.id, "and then it goes on: %.1f m" % e.pos.distance_to(from))
## A track runs below the shell: both go their way, and nobody on either is moved.
func test_deck_chariot() -> void:
	var q := line(["A", "B", "C"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e := s.spawn("harvester", Vector2(56, 81), "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.yaw = PI / 2; e.state = "idle"; s.players[2].deck = Vector3(2.6, 0.5, 38.3); s.hold(s.players[2], e.id, 255); s.players[3].pos = s.terrain.at(s.ents[id].pos); s.request(3, "chariot_ride", [id, 1]); ok(s.players[3].on == id, "on the bench")
	var had: int = s.fac.all.size(); var far := 0.0; var under := false; var stop: Array = c.stops.keys(); c.of(id).orders = [[stop[1], 0, 1], [stop[0], 0, 1]]; c._sync(); var from: Vector2 = s.ents[id].pos
	for i in 400: s.tick(); far = maxf(far, s.ents[id].pos.distance_to(from)); under = under or s.ents[id].pos.distance_to(e.pos) < 10.0; if under: c._run_over(s.players[2], c.of(id), s.ents[id])
	ok(far > 40.0 and under and s.players[3].on == id and s.players[3].seat == 1, "the chariot passes below it: %.0f m" % far); ok(s.players[2].on == e.id and not c._thrown.has(2), "nobody on its ladder is thrown"); ok(e.hp == 5200.0 and s.fac.all.size() == had, "and nothing is harmed")
	s.request(3, "along", [e.id, 0]); ok(s.players[3].on == id, "from one seat nobody gets into another"); s.request(1, "along", [id, 0]); ok(s.players[1].on == 0, "nor onto a chariot without its own word")
## With a friend on the shoulder nobody climbs onto a serpent.
func test_mount_load() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var w: Sim.Ent = q[3]; s.gear = {"*": ["hooks"]}; b.pos = a.pos; s.hold(b, -1, 0); s.request(1, "mount", [w.id]); ok(a.worm == 0 and b.on == -1, "set them down first"); s.let_go(b, a.pos); s.request(1, "mount", [w.id]); ok(a.worm == w.id, "then")

# ---------------------------------------------------------------- the plagues
## A base with something for every plague: a full stream between two chests, a wind flower, a sunflower and a dew lily. One is on.
func works(s: Sim) -> Sim.P:
	s.raid_t = 1e9; s.level = 4; var a := s.fac.add("crate", Vector2i(-32, 20), 0); a.inv = {plate = 2000}; for i in 60: s.fac.add("belt1", Vector2i(i - 30, 20), 0)
	s.fac.add("crate", Vector2i(30, 20), 0); s.fac.add("turbine", Vector2i(20, -30), 0); s.fac.add("solar", Vector2i(24, -30), 0); s.fac.add("windtrap", Vector2i(-30, -30), 0)
	var p: Sim.P = s.players.get(1); if p == null: p = s.join(1, "A")
	p.pos = s.terrain.at(Vector2(0, 30)); run(s, 40.0); return p
## Only the clock of the plagues, for hours.
func pass_(s: Sim, sec: int, until := Callable()) -> int:
	for i in sec:
		s.time += 1.0; s.parts.plagues.second(); if until.is_valid() and until.call(): return i + 1
	return sec
class Rests_ extends Sim:
	var rest := false
	func resting() -> bool: return rest
func test_plague_when() -> void:
	var P := Data.PLAGUE; var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	works(s); var q = s.parts.plagues; s.level = 3; pass_(s, 8 * 3600); ok(told_(said, "plague").is_empty() and q.state() == {} and q.wait < 0.0, "nothing before its rank")
	s.level = 4; var omen := func(): return q.now and not q.now.on
	var n := pass_(s, 9000, omen); ok(n >= P.every.x and n <= P.every.y + 1.0, "the first omen after %d s" % n); var kind: String = q.now.kind; ok(q.state() == {kind = kind, on = false, left = P.omen, n = 0}, "an omen: %s" % q.state())
	var first: Array = told_(said, "plague")[0]; ok(first[1].slice(0, 3) == [kind, 0, P.omen] and first[1][3].size() == 2 and first[2] == 0, "everybody sees which: %s" % [first]); ok(s.fac.hindered.is_empty() and s.sunlight() == s.sunlight(), "no harm yet")
	n = pass_(s, 200, func(): return q.now and q.now.on); ok(n == P.omen, "%d s after its omen" % n)
	# twelve in a row
	var kinds := [kind]; for i in 11: q.finish(false); pass_(s, 9000, omen); kinds.append(q.now.kind); pass_(s, 70, func(): return q.now.on)
	for i in 11: ok(kinds[i] != kinds[i + 1], "never the same twice: %s" % [kinds.slice(i, i + 2)])
	ok(kinds.has("frogs") and kinds.has("locusts") and kinds.has("darkness") and kinds.has("blood"), "each of them comes: %s" % [kinds])
	# only while somebody has been on for ten minutes
	q.finish(false); var wait: float = q.wait; s.leave(1); pass_(s, 3000); ok(q.wait == wait, "nobody is on"); s.join(1, "A"); pass_(s, 599); ok(q.wait == wait, "nor for so long yet"); pass_(s, 11); ok(absf(wait - q.wait - 10.0) < 1.1, "now it falls: %.0f" % (wait - q.wait))
	# a raid holds it back, also in the middle of the omen
	s.raid = {state = "warn", t = 50.0}; pass_(s, 9000); ok(q.now == {} and q.wait <= 0.0, "not during a raid"); s.raid = {}; pass_(s, 1); ok(q.now and not q.now.on, "right after it"); pass_(s, 30); s.raid = {state = "fight", t = 50.0}; pass_(s, 300); ok(not q.now.on and q.now.t <= 1.0, "the last second waits"); s.raid = {}; pass_(s, 2); ok(q.now.on, "and then it is here")
	# switched off
	q.finish(false); q.begin("blood"); ok(s.foul and not s.fac.hindered.is_empty(), "blood"); s.request(1, "rule", ["plagues", false]); run(s, 1.0); ok(q.now == {} and not s.foul and s.fac.hindered.is_empty(), "switched off, it is over"); pass_(s, 20000); ok(q.now == {}, "and none comes")
	ok(Data.RULES.get("plagues") == "Plagues", "with a switch")
	# only darkness is possible, and it was the last
	s = sim(); s.level = 4; s.raid_t = 1e9; s.join(1, "A"); q = s.parts.plagues; q._springs = []; q._looked = s.home(); q.last = "darkness"; pass_(s, 3 * 7200); ok(q.now == {}, "no plague that cannot be: %s" % [q.now]); q.last = "frogs"; pass_(s, 7300, func(): return q.now); ok(q.now.kind == "darkness", "darkness always can")
	# a rest stops all clocks
	var r := Rests_.new(5); r.old_hub(); r.level = 4; r.raid_t = 1e9; r.join(1, "A"); q = r.parts.plagues; pass_(r, 1000); wait = q.wait; r.rest = true; pass_(r, 20000); ok(q.wait == wait and q.now == {}, "nothing begins during a rest"); r.rest = false; q.begin("darkness"); pass_(r, 5); var left: float = q.state().left; r.rest = true; pass_(r, 900); ok(q.state().left == left, "nor goes on: %.0f" % left)
	# but whoever has a frog in hand or on their head is not left with it
	r.rest = false; q.finish(false); var a := works(r); var two := r.join(2, "B"); q.begin("frogs"); r.rest = true
	var take := func(k: int) -> void: for i in k: var o: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; a.pos = r.terrain.at(r.fac.all[o.at].center() + Vector2(0, 2)); r.request(1, "frog_take", [o.i])
	take.call(2); two.pos = a.pos + Vector3(2, 0, 0); r.request(1, "frog_head", [2]); ok(q.heads.has(2) and q._in_hand(a).size() == 1, "one on a head, one in hand"); a.vehicle = r.spawn("harvester", Vector2(0, 34)).id; run(r, 0.2); ok(q._in_hand(a).is_empty() and q.frogs.all(func(o): return r.fac.pace(o.at) == 0.0), "a wheel empties the hands, resting or not"); a.vehicle = 0
	left = q.state().left; run(r, 61.0); ok(q.heads.is_empty() and q.state().left == left, "the head is free after a minute, and the plague waits"); var gone: int = q.frogs[0].at; r._kill_building(r.fac.all[gone], false); run(r, 0.2); ok(q.frogs.all(func(o): return r.fac.all.has(o.at)), "no frog without a stream")
	r.request(1, "rule", ["plagues", false]); run(r, 0.2); ok(q.now == {} and r.fac.hindered.is_empty(), "switched off in a rest, it is over")
	# the cloud waits, too
	r.rules.plagues = true; q.begin("locusts"); var fly: Vector2 = q.now.cloud.at; run(r, 3.0); ok(q.now.cloud.at == fly, "in a rest it does not fly"); r.rest = false; run(r, 1.0); ok(q.now.cloud.at != fly, "then it does")

## The day of rest and the plagues: neither asks for anybody while the other has them.
func test_plague_sabbath() -> void:
	var ends := func(s: Sim) -> void: s.parts.sabbath.time_left = 0.05; run(s, 0.2)
	var crew := func() -> Sim: var s := morning(2); s.clock = 0.2; works(s); s.level = 4; s.clock = 0.2699; return s   # a base, and in a moment first light
	for omen in [true, false]:
		var s: Sim = crew.call(); var q = s.parts.plagues; q.begin("darkness", omen); run(s, 5.0); ok(not open_(s, "sabbath") and s.parts.sabbath.phase == "", "nobody is asked to rest in the middle of a plague"); q.finish(false); run(s, 2.0); ok(open_(s, "sabbath"), "but after it")
	ok(Data.PLAGUE.omen + ["frogs", "locusts", "darkness", "blood"].map(func(k): return Data.PLAGUE[k].last).max() < (Data.SABBATH.till - Data.SABBATH.clock) * 1440.0 - 1.0, "the longest one leaves enough of the day to ask")
	# nor does one begin while they are asked, while they rest, or in the minute after it
	var s: Sim = crew.call(); var q = s.parts.plagues; var sab: Sabbath = s.parts.sabbath; run(s, 3.0); ok(open_(s, "sabbath"), "asked"); q._since = {1: -1e4, 2: -1e4}; q.wait = 0.0; run(s, 5.0); ok(q.now == {}, "no omen over the question")
	say_(s, "sabbath", [0, 0]); run(s, 0.3); ok(s.resting(), "they rest"); run(s, 100.0); ok(q.now == {} and s.resting(), "none in a rest"); s.great = true; run(s, 3.0); ok(s.raid.is_empty() and s.great, "nor the raid of rank 15")
	s.great = false; ends.call(s); ok(not s.resting(), "over"); run(s, 55.0); ok(q.now == {}, "a minute to go back to work"); run(s, 10.0); ok(q.now and not q.now.on, "then the omen")
	q.finish(false); sab.begin(); s.great = true; run(s, 3.0); ok(s.raid.is_empty(), "still not"); ends.call(s); run(s, 1.2); ok(s.raid.get("state") == "warn" and not s.great, "that raid has waited for the end of it")
	# one that is here when a rest begins all the same waits, with its harm
	s = crew.call(); q = s.parts.plagues; sab = s.parts.sabbath; sab.asked = 7; q.begin("locusts"); run(s, 2.0); sab.begin(); var was: Array = [q.now.t, q.now.cloud.at]; run(s, 30.0); ok([q.now.t, q.now.cloud.at] == was, "its clocks stand"); ends.call(s); run(s, 2.0); ok(q.now.t < was[0] and q.now.cloud.at != was[1], "and go on"); q.finish(false)
	# a game takes the frogs out of everybody's hands, not off their heads
	var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; q.begin("frogs"); sab.begin(); var take := func() -> void: var o: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; a.pos = s.terrain.at(s.fac.all[o.at].center() + Vector2(0, 2)); s.request(1, "frog_take", [o.i])
	for i in 3: take.call()
	a.fair = true; b.fair = true; b.pos = a.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); ok(q._in_hand(a).size() == 2 and q.heads.has(2), "two in hand, one on a head"); var n: int = q.frogs.size()
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); ok(q._in_hand(a).size() == 2, "nothing has begun"); var i := 0; while s.parts.games.phase == "call" and i < 400: s.tick(); i += 1
	s.tick(); ok(s.parts.games.plays(a) and q._in_hand(a).is_empty(), "the game empties the hands"); ok(q.frogs.size() == n and q.frogs.all(func(o): return s.fac.all.has(o.at)), "each back on a stream"); ok(q.heads.has(2), "it stays on the head"); take.call(); ok(q._in_hand(a).is_empty(), "and none is taken up in a game")

func test_plague_frogs() -> void:
	var P: Dictionary = Data.PLAGUE.frogs; var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	var p := works(s); var q = s.parts.plagues; var f := s.fac; var b := s.join(2, "B")
	var on := func() -> Array: return q.frogs.filter(func(o): return o.at != 0).map(func(o): return o.at)
	var sound_ := func(what: String) -> void:   # what every moment must hold
		var at: Array = on.call(); ok(at.all(func(id): return f.all.has(id) and f.pace(id) == 0.0) and f.hindered.size() == at.size(), "%s: only streams with a frog stand: %d of %d" % [what, f.hindered.size(), at.size()]); var each := {}; for id in at: each[id] = true
		var last_: Array = told_(said, "frogs").filter(func(m): return m[2] == 0); if last_: var names: Array = last_[-1][1].map(func(e): return e[1]).filter(func(e): return e != 0); names.sort(); at.sort(); ok(names == at, "%s: all know which stand" % what)
		ok(each.size() == at.size(), what + ": one on each")
	q.begin("frogs"); ok(q.frogs.size() == 14 and on.call().size() == 14 and q.state() == {kind = "frogs", on = true, left = P.last, n = 14}, "14 at rank 4: %s" % q.state()); sound_.call("sat down")
	var tiles: Array = on.call().map(func(id): return f.all[id].pos.x); tiles.sort(); ok(on.call().all(func(id): return f.nat.belt_state(id).x > 0.0), "on running ones")
	var last: Factory.B = f.at(Vector2i(30, 20)); run(s, 30.0); var had: int = last.inv.get("plate", 0); run(s, 20.0); ok(last.inv.get("plate", 0) == had, "nothing arrives at the last chest"); ok(told_(said, "frogs")[-1][1].size() == 14, "all are told where they sit")
	# by hand, four at once
	var near := func(o: Dictionary, who: Sim.P) -> void: who.pos = s.terrain.at(f.all[o.at].center() + Vector2(0, 2))
	var five: Array = q.frogs.slice(0, 5); var were: Array = five.map(func(o): return o.at); p.pos = s.terrain.at(f.all[were[0]].center() + Vector2(0, 5.0)); s.request(1, "frog_take", [five[0].i]); ok(five[0].by == 0, "too far")
	for i in 5: near.call(five[i], p); said.clear(); s.request(1, "frog_take", [five[i].i]); if i < 4: ok(told_(said, "frogs").size() == 1, "told at once, before the stream runs")
	ok(five.map(func(o): return o.by) == [1, 1, 1, 1, 0], "four at once, no fifth"); run(s, 0.2); ok(were.slice(0, 4).all(func(id): return f.pace(id) == 1.0) and f.pace(were[4]) == 0.0, "their streams run"); sound_.call("four taken"); ok(told_(said, "frogs")[-1][2] == 1, "who was refused learns it alone")
	near.call(five[4], b); s.request(2, "frog_take", [five[0].i]); ok(five[0].by == 1, "not out of another's hands"); s.request(2, "frog_take", ["x"]); s.request(2, "frog_take", []); s.request(2, "frog_take", [99]); s.request(2, "frog_head", [{}]); s.request(2, "wood_cut", ["x", NAN]); s.request(2, "wood_cast", [0]); s.request(2, "wood_buy", []); s.request(2, "frog_free", []); ok(q.state().n == 14, "nonsense is nothing")
	# let go on dry ground, they sit again
	p.pos = s.terrain.at(Vector2(0, 30)); ok(not s.terrain.wet(0, 30), "dry"); s.request(1, "frog_free", []); ok(q.state().n == 14 and on.call().size() == 14, "they hop back"); sound_.call("let go")
	# the stream goes from under it
	var o: Dictionary = q.frogs[6]; var id: int = o.at; s._kill_building(f.all[id], false); run(s, 1.1); ok(o.at != 0 and o.at != id and f.all.has(o.at), "to another stream"); sound_.call("dismantled")
	id = o.at; s._kill_building(f.all[id], true); run(s, 1.1); ok(o.at != id and f.all.has(o.at), "destroyed as well"); id = o.at; var tile: Vector2i = f.all[id].pos; f.add("belt2", tile, 0); run(s, 0.1); ok(f.all[o.at].pos == tile and o.at != id, "a better one: it stays where it is"); sound_.call("replaced")
	for i in 60: if f.at(Vector2i(i - 30, 20)) == null: f.add("belt1", Vector2i(i - 30, 20), 0)
	# thorn and frog on one stream
	id = o.at; s.parts.land._thorn(id); ok(f.pace(id) == 0.0, "the worst counts"); near.call(o, p); s.request(1, "frog_take", [o.i]); ok(f.pace(id) == Data.LAND.thorn.pace, "the thorn stays"); s.parts.land.clear([id]); ok(f.pace(id) == 1.0, "and gives it back"); p.pos = s.terrain.at(Vector2(0, 30)); s.request(1, "frog_free", [])
	# whatever takes them off their feet: the frogs are loose again
	var hand := func(n: int, who: Sim.P) -> void: for k in n: var l: Array = q.frogs.filter(func(e): return e.at != 0); near.call(l[0], who); s.request(who.peer, "frog_take", [l[0].i])
	for why: String in ["held", "ride", "drive", "fallen", "leave"]:
		hand.call(3, p); p.pos = s.terrain.at(Vector2(0, 30)); ok(on.call().size() == 11, "%s: three in hand, %d sit" % [why, on.call().size()]); var car := 0
		match why:
			"held": s.hold(p, -2, 0)
			"ride": p.worm = s.spawn("worm", Vector2(0, 60)).id
			"drive": car = s.spawn("harvester", Vector2(0, 34)).id; p.vehicle = car
			"fallen": s.kill_player(p)
			"leave": s.leave(1)
		if why != "leave": run(s, 0.1)
		ok(q.state().n == 14 and on.call().size() == 14, "%s: they sit again, %d" % [why, on.call().size()]); sound_.call(why)
		p.worm = 0; p.vehicle = 0; p.dead = 0.0; p.hp = 100.0; if p.on: s.let_go(p)
		if car: s.ents.erase(car)
		for e: Sim.Ent in s.ents.values(): if e.kind == "worm": s.ents.erase(e.id)
	p = s.join(1, "A")
	# gone for good: over the edge or in the water
	hand.call(4, p); p.pos = s.terrain.at(Vector2(Data.PLATEAU_R + 5.0, 0)); s.request(1, "frog_free", []); ok(q.state().n == 10 and q.frogs.size() == 10, "beyond the edge"); var pool: Array = q._waters()[0]; hand.call(1, p); p.pos = s.terrain.at(Vector2(pool[0], pool[1])); s.request(1, "frog_free", []); ok(q.state().n == 9, "in the water")
	# flung by the jawbone
	var left: Array = q.frogs.filter(func(e): return e.at != 0); var c: Vector2 = f.all[left[0].at].center(); ok(not Plagues.struck(c + Vector2(0, 5), Vector2(0, -1), c), "out of reach"); ok(not Plagues.struck(c + Vector2(0, 2), Vector2(0, 1), c), "behind them"); ok(Plagues.struck(c + Vector2(0, 2), Vector2(0, -1), c) and Plagues.struck(c, Vector2(0, 1), c), "before them, and under them")
	var before: int = q.state().n; s.gear = {}; p.pos = s.terrain.at(c + Vector2(0, 2)); s.request(1, "frog_smite", [[left[0].i]]); ok(q.state().n == before, "not without a jawbone"); s.gear[p.name] = ["jawbone"]; p.pos = s.terrain.at(c + Vector2(0, 5)); s.request(1, "frog_smite", [[left[0].i]]); ok(q.state().n == before, "too far")
	for bad: Array in [[], [3], [["x", {}, 99]], [null]]: s.request(1, "frog_smite", bad)
	ok(q.state().n == before, "nonsense flings none"); s.trust = true; s.request(1, "frog_smite", [[left[0].i, 99]]); ok(q.state().n == before - 1, "online by the word of who struck it, from where they were a moment ago"); s.trust = false; sound_.call("flung")
	# let go at the water, by the word of who did, though the host sees them a little behind
	var bank := Vector2(pool[0], pool[1]); while Plagues.shore(s.terrain, bank): bank.x += 0.5
	for off: float in [0.6, 3.0]: hand.call(1, p); p.pos = s.terrain.at(bank + Vector2(off, 0)); before = q.state().n; s.trust = true; s.request(1, "frog_free", [bank.x - 0.5, bank.y]); ok(q.state().n == before - 1, "gone, %.1f m behind" % off); s.trust = false
	hand.call(1, p); p.pos = s.terrain.at(Vector2(0, 30)); before = q.state().n; s.trust = true; s.request(1, "frog_free", [bank.x - 0.5, bank.y]); s.request(1, "frog_free", [NAN, 1.0]); s.trust = false; ok(q.state().n == before and on.call().size() == before, "but not from anywhere"); sound_.call("at the bank")
	# who carries a friend has no hands for them
	hand.call(1, p); s.hold(b, -1, 0); run(s, 0.1); ok(on.call().size() == before, "lifting a friend lets them go"); near.call(q.frogs[0], p); s.request(1, "frog_take", [q.frogs[0].i]); ok(q.frogs[0].by == 0, "and none is taken"); s.let_go(b)
	# no stream at all: nothing to sit on, so nothing to answer
	while q.now and q.frogs: hand.call(1, p); p.pos = s.terrain.at(Vector2(Data.PLATEAU_R + 5.0, 0)); s.request(1, "frog_free", [])
	ok(q.now == {} and told_(said, "plague")[-1][1].slice(0, 2) == ["frogs", 3] and f.hindered.is_empty(), "all gone: answered"); run(s, 60); had = last.inv.get("plate", 0); run(s, 10); ok(last.inv.get("plate", 0) > had, "it runs again")
	s.level = Data.PROPHECIES.size() - 1; q.begin("frogs"); ok(q.frogs.size() == mini(P.most, P.base + P.rank * s.level), "%d at the last rank" % q.frogs.size()); sound_.call("many"); q.finish(false)

func test_plague_head() -> void:
	var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	var p := works(s); var b := s.join(2, "B"); var q = s.parts.plagues; q.begin("frogs"); var take := func() -> Dictionary: var o: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; p.pos = s.terrain.at(s.fac.all[o.at].center() + Vector2(0, 2)); s.request(1, "frog_take", [o.i]); return o
	var head := func() -> bool: return q.heads.has(2)
	var o: Dictionary = take.call(); b.pos = p.pos + Vector3(5, 0, 0); s.request(1, "frog_head", [2]); ok(not head.call(), "5 m away"); b.pos = p.pos + Vector3(2, 0, 0)
	b.fair = false; s.request(1, "frog_head", [2]); ok(not head.call(), "they take no part"); b.fair = true; s.rules.pranks = false; s.request(1, "frog_head", [2]); ok(not head.call(), "no pranks here"); s.rules.pranks = true; s.request(1, "frog_head", [1]); s.request(1, "frog_head", [7]); ok(q.heads.is_empty() and o.by == 1, "nobody else")
	s.parts.carry.rest[2] = s.time + 5.0; s.request(1, "frog_head", [2]); ok(not head.call(), "they rest from pranks"); s.parts.carry.rest.clear(); said.clear()
	s.request(1, "frog_head", [2]); ok(head.call() and not s.parts.carry.chain.has(2), "there it sits, and holds nobody up"); ok(toasts_(said) == ["A set a frog upon the head of B."] and told_(said, "toast")[0][2] == 0, "said by name: %s" % [toasts_(said)]); ok(q.state().n == 13 and told_(said, "frogs")[-1][1].any(func(e): return e[2] == 2 and e[3]), "answered at once")
	take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); ok(q.heads.size() == 1 and q.frogs.any(func(e): return e.by == 1), "one is enough"); p.pos = s.terrain.at(Vector2(0, 30)); s.request(1, "frog_free", [])
	run(s, 59.0); ok(head.call(), "a minute"); run(s, 1.2); ok(not head.call() and told_(said, "frogs")[-1][1].all(func(e): return not e[3]) and q.state().n == 13, "then it is gone for good")
	take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); said.clear(); s.leave(2); var l := told_(said, "frogs"); ok(l.size() > 0 and l[-1][2] == 0 and l[-1][1].size() == q.frogs.size() and l[-1][1].all(func(e): return not e[3]), "who leaves takes it along, and everybody is told: %d" % l.size()); b = s.join(2, "B"); b.fair = true
	for why: String in ["fair", "fallen", "rule", "plague"]:
		take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); ok(head.call(), why)
		match why:
			"fair": b.fair = false
			"fallen": s.kill_player(b)
			"rule": s.request(1, "rule", ["pranks", false])
			"plague": q.finish(false)
		run(s, 0.1); ok(head.call() == (why == "plague"), why + " ends it" if why != "plague" else "the end of the plague does not take it off"); b.fair = true; b.dead = 0.0; b.hp = 100.0; s.rules.pranks = true
	run(s, 60.0); ok(q.heads.is_empty() and told_(said, "frogs")[-1][1].is_empty(), "nothing is left of it"); q.begin("frogs"); take.call(); b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2]); s.leave(2); run(s, 0.1); ok(q.heads.is_empty(), "nor of who left")

func test_plague_locusts() -> void:
	var L: Dictionary = Data.PLAGUE.locusts; var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	s.raid_t = 1e9; s.level = 4; var p := s.join(1, "A"); var q = s.parts.plagues; var f := s.fac; for b: Factory.B in f.of("hub").duplicate(): f.remove(b)
	var wind := f.add("turbine", Vector2i(20, -20), 0); var mid := wind.center(); run(s, 0.2); var gen := f.gen; ok(absf(gen - 24.0) < 0.2, "24 kW: %.1f" % gen); ok(f.can_place("thumper", Vector2i(10, 10)) == "Needs open ground", "no horn on rock")
	q.begin("locusts"); ok(q.now.cloud.at.distance_to(mid) > 60.0 and q.now.cloud.to == mid, "it comes from afar"); run(s, 1.0); ok(absf(f.gen - 24.0) < 0.2, "no harm while it flies"); var at: Vector2 = q.now.cloud.at; run(s, 1.0); ok(absf(q.now.cloud.at.distance_to(at) - L.speed) < 0.6, "10 m a second"); ok(f.can_place("thumper", Vector2i(10, 10)) == "", "a horn anywhere: %s" % f.can_place("thumper", Vector2i(10, 10)))
	var settled := func() -> bool: return q.now and q.now.cloud.at == q.now.cloud.to
	var until := func(c: Callable, sec: float) -> float:
		var n := 0; while n < sec * 10.0 and not c.call(): s.tick(); n += 1
		return n * 0.1
	until.call(settled, 60); run(s, 0.2); ok(absf(f.gen - 2.4) < 0.1, "a tenth: %.2f" % f.gen)
	# a lily gives a tenth as well
	var lily := f.add("windtrap", Vector2i(16, -20), 0); f.add("belt1", Vector2i(16, -18), 1); f.add("silo", Vector2i(15, -17), 0); f.add("hub", Vector2i(-3, -3), 0); s._count_buildings(); run(s, 1.1); var m: int = f.made.get("water", 0); run(s, 30.0); ok(absi(f.made.get("water", 0) - m) <= 3 and f.made.get("water", 0) > m, "four a minute: %d in half" % (f.made.get("water", 0) - m)); ok(f.pace(lily.id) == L.gives, "a new one is caught, too")
	# it moves on
	f.remove(lily); var other := f.add("solar", Vector2i(-30, -20), 0); said.clear(); var t: float = until.call(func(): return q.now.cloud.to == other.center(), 60); ok(t < L.stay, "moves on: after %.0f more" % t); ok(told_(said, "locusts")[-1][1] == [mid, other.center(), 0] and f.pace(wind.id) == 1.0, "and lets it go: %s" % [told_(said, "locusts")]); until.call(settled, 60); run(s, 0.1); ok(f.pace(other.id) == L.gives and f.pace(wind.id) == 1.0, "only what is under it")
	# smoke
	var bush := f.add("generator", Vector2i(-15, -20), 0); bush.inv = {fuel = 50}; run(s, 8.0); ok(q.now.driven == 0 and bush.active, "30 m are too far"); f.remove(bush); bush = f.add("generator", Vector2i(-20, -20), 0); bush.inv = {fuel = 50}; run(s, 2.0); ok(q.now.driven == 1 and q.now.cloud.to == mid, "20 m drive it off, to where there is no smoke: %s" % [q.now.cloud])
	# blows
	until.call(settled, 60); run(s, 5.5); p.pos = s.terrain.at(mid + Vector2(10, 0)); for i in 3: s.request(1, "attack", [false, 0.0, []]); run(s, 0.4)
	run(s, 1.0); ok(q.now.driven == 1, "three are not enough"); p.pos = s.terrain.at(mid + Vector2(25, 0)); s.request(1, "attack", [false, 0.0, []]); run(s, 1.0); ok(q.now.driven == 1, "nor one from outside"); p.pos = s.terrain.at(mid + Vector2(10, 0)); s.request(1, "attack", [true, 0.0, []]); run(s, 0.1); ok(q.now.driven == 2, "four are")
	# the horn, where the third time is the last
	f.remove(bush); until.call(func(): return settled.call() and q.now.cloud.stay > 1.0, 90); var c: Vector2 = q.now.cloud.at; f.add("thumper", Factory.tile(Vector3(c.x + 9, 0, c.y)), 0); ok(not s.noises().any(func(n): return n[1] == 28.0), "a horn on rock calls no serpent"); run(s, 6.0); ok(q.now == {} and told_(said, "plague")[-1][1].slice(0, 2) == ["locusts", 3], "three times: answered"); ok(f.hindered.is_empty() and f.can_place("thumper", Vector2i(10, 10)) == "Needs open ground", "as before")

## Where the cloud goes next, in a base of hundreds: the only flower without smoke, and at no cost anybody notices.
func test_plague_next() -> void:
	var s := sim(); var q = s.parts.plagues; s.join(1, "A"); var flowers := []; var bushes := []
	for i in 500: flowers.append(Factory.B.new()); flowers[i].pos = Vector2i(i % 25 * 2, i / 25 * 2); flowers[i].size = 2
	for i in 100: bushes.append(Factory.B.new()); bushes[i].pos = Vector2i(i % 10 * 5, i / 10 * 4); bushes[i].size = 2
	var smoke := {}; for b in bushes: smoke.get_or_add(Vector2i((b.center() / Data.PLAGUE.locusts.bush).floor()), []).append(b.center())
	var slow := func(at: Vector2) -> bool: return bushes.any(func(b): return b.center().distance_to(at) <= Data.PLAGUE.locusts.bush)
	var same := 0; for i in 400: var at := Vector2(s.rng.randf_range(-60, 160), s.rng.randf_range(-60, 160)); same += int(Plagues._smokes(smoke, at) == slow.call(at))
	ok(same == 400, "the squares know what every bush by itself knows: %d" % same)
	var best := INF
	for k in 5:
		var t0 := Time.get_ticks_usec(); for b in flowers: Plagues._smokes(smoke, b.center())
		best = minf(best, Time.get_ticks_usec() - t0)
	print("  500 flowers among 100 bushes %d us" % best); ok(best < 6000.0, "not 25 ms: %.0f us" % best)
	var f := s.fac; for i in 6: f.add("turbine", Vector2i(-40 + i * 3, -30), 0)
	for i in 3: f.add("generator", Vector2i(-40 + i * 6, -26), 0).inv = {fuel = 50}
	run(s, 1.0)
	var free := f.add("solar", Vector2i(30, 30), 0); for i in 30: ok(q._next(Vector2.INF) == free.center(), "to where no smoke is")
	f.remove(free); var into: Vector2 = q._next(Vector2.INF); ok(f.of("turbine").any(func(b): return b.center() == into), "and into it when it is everywhere")

func test_plague_darkness() -> void:
	var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	var p := works(s); var q = s.parts.plagues; var f := s.fac; s.clock = 0.5; s.storm = 0.0; ok(s.sunlight() == 1.0, "noon"); var lamp := func(i: int, far := 20.0) -> Factory.B: return f.add("lampstand", Factory.tile(Vector3(far, 0, i * 4.0 - 12.0)), 0)
	var eye := f.add("turret", Vector2i(-20, 0), 0); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; run(s, 0.5)
	s.raid_t = 500.0; q.begin("darkness"); ok(s.sunlight() == 0.0, "no sun"); var foe := s.spawn("enemy", eye.center() + Vector2(-20, 0), "raider"); foe.maxhp = 1e6; foe.hp = 1e6; s._towers(); ok(foe.hp == 1e6, "20 m: unseen"); foe.pos = eye.center() + Vector2(-12, 0); s._towers(); ok(foe.hp < 1e6, "12 m: seen"); s.ents.erase(foe.id); run(s, 5); ok(s.raid_t == 500.0, "no raid comes nearer: %.1f" % s.raid_t)
	s.great = true; run(s, 5); ok(s.raid.is_empty(), "nor the one of rank 15"); var kept := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(kept.great, "which is not forgotten in a save"); kept.parts.plagues.finish(false); run(kept, 1.1); ok(kept.raid.get("state") == "warn" and not kept.great and kept.raid.budget > kept.raid_budget() * 2.1, "it comes with the light"); s.great = false
	# six, one more too far away, then the seventh
	for i in 6: lamp.call(i)
	run(s, 1.1); ok(q.now and q.state().n == 6, "six are not enough: %s" % q.state()); var far: Factory.B = lamp.call(6, 74.0); run(s, 1.1); ok(q.now and q.state().n == 6, "too far from home"); f.remove(far); said.clear(); lamp.call(6); run(s, 1.1); ok(q.now == {} and told_(said, "plague")[-1][1].slice(0, 2) == ["darkness", 3], "seven end it"); ok(s.sunlight() > 0.9 and s.mod("sight") == 1.0, "light again"); run(s, 5); ok(s.raid_t < 500.0, "raids as well")
	# without power
	for b: Factory.B in f.of("generator") + f.of("turbine") + f.of("solar") + f.of("hub"): f.remove(b)
	run(s, 0.5); ok(f.sat < 0.3, "no power: %.2f" % f.sat); q.begin("darkness"); for b: Factory.B in f.of("lampstand"): p.pos = s.terrain.at(b.center() + Vector2(0, 1.5)); s.request(1, "lamp_light", [b.id])
	run(s, 3.0); ok(q.now and q.state().n == 0 and q.state().out.is_empty(), "seven lit without power are none"); f.add("shack", Vector2i(-3, -3), 0); s._count_buildings(); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; run(s, 1.2); ok(q.now == {}, "with it they are")
	ok(p.hp == Data.PLAYER_HP and not Data.BUILDINGS.lampstand.has("tech") and f.can_place("lampstand", Vector2i(40, 0)) == "", "anybody may build one")
	s.credits = 0.0; q.begin("darkness"); for b: Factory.B in f.of("lampstand").duplicate(): f.remove(b)
	p.pos = s.terrain.at(Vector2(30, 0)); s.request(1, "build", ["lampstand", Vector2i(18, 0), 0]); ok(f.count.lampstand == 1 and q.now.deeds.get("A") == 1, "a lamp set up in the dark is a deed: %s" % [q.now.deeds]); p.pos = s.terrain.at(Vector2(74, 0)); s.request(1, "build", ["lampstand", Vector2i(37, 0), 0]); ok(f.count.lampstand == 2 and q.now.deeds.get("A") == 1, "not one that does not count: %s" % [q.now.deeds]); q.finish(false)
	q.begin("darkness"); for x: Factory.B in f.of("lampstand"): p.pos = s.terrain.at(x.center() + Vector2(0, 1.5)); s.request(1, "lamp_light", [x.id])
	ok(q.state().out.is_empty() and q.now.deeds == {A = 1}, "it may be lit for its light, and that is no deed either: %s" % [q.now.deeds]); q.finish(false)
	ok(["water", "edge"].all(func(x): return Plagues.WORDS.frogs[2].contains(x)), "both ways to be rid of frogs are named")

## It puts every lampstand out as it falls. Each has to be lit again, one that is set up in the dark burns already.
func test_plague_lamps() -> void:
	var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	var p := works(s); var b := s.join(2, "B"); var q = s.parts.plagues; var f := s.fac; f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; s.raid_t = 1e9; var need: int = Data.PLAGUE.darkness.stands
	var l := []; for i in need + 1: l.append(f.add("lampstand", Factory.tile(Vector3(20.0, 0, i * 4.0 - 12.0)), 0))
	run(s, 0.5); said.clear(); q.begin("darkness"); var ids: Array = l.map(func(x): return x.id); ok(told_(said, "plague")[0][1] == ["darkness", 1, Data.PLAGUE.darkness.last, ids], "all of them go out, and everybody is told which: %s" % [told_(said, "plague")]); run(s, 2.1); ok(not q.now.is_empty() and q.state().get("out") == ids and q.state().n == 0, "seven that stood there end nothing: %s" % q.state())
	if q.now.is_empty(): return
	var by := func(who: Sim.P, i: int, off := 2.0) -> void: who.pos = s.terrain.at(l[i].center() + Vector2(off, 0)); s.request(who.peer, "lamp_light", [l[i].id])
	by.call(p, 0, 9.0); ok(q.state().n == 0, "not from there"); p.dead = 5.0; by.call(p, 0); p.dead = 0.0; ok(q.state().n == 0, "nor by the fallen"); s.hold(p, -2, 0); by.call(p, 0); s.let_go(p); ok(q.state().n == 0, "nor from the belly or a shoulder")
	for bad: Array in [[], [null], ["x"], [99999], [f.of("hub")[0].id if f.of("hub") else 0]]: s.request(1, "lamp_light", bad)
	by.call(p, 0); by.call(p, 0); ok(q.state().n == 1 and q.state().out == ids.slice(1) and q.now.deeds == {A = 1}, "lit, once: %s" % q.now.deeds); by.call(b, 0); ok(q.now.deeds == {A = 1}, "one that burns is nobody's deed"); by.call(b, 1); by.call(b, 2); ok(q.now.deeds == {A = 1, B = 2}, "by whoever lights it")
	# in the middle of it: saved, and seen by who joins
	var t := again_(s); t.join(1, "A"); ok(t.parts.plagues.state().get("out") == ids.slice(3) and t.parts.plagues._lamps() == 3 and t.welcome(1).parts.plagues.out == ids.slice(3), "saved with it: %s" % t.parts.plagues.state())
	for bad: Variant in [null, 5, [1], {"x": true, 1.5: 1, 99999: true, ids[0]: true}]: t.parts.plagues.take({now = {kind = "darkness", on = true, t = 50.0, out = bad}}); ok(t.parts.plagues.state().out == ([ids[0]] if bad is Dictionary else []), "strange: %s" % t.parts.plagues.state())
	# one goes, one is new
	s._kill_building(l[7], false); ok(q.state().out == ids.slice(3, 7), "one that is gone is not out: %s" % q.state()); var new := f.add("lampstand", Factory.tile(Vector3(26.0, 0, 0)), 0); ok(q.state().n == 4 and not new.id in q.state().out, "one set up in the dark burns at once")
	# a power cut: none burns, and each is as it was when it is over
	for x: Factory.B in f.of("generator") + f.of("turbine") + f.of("solar") + f.of("hub"): f.remove(x)
	run(s, 0.5); ok(f.sat < 0.3 and q.state().n == 0 and q.state().out.size() == 4, "a power cut: %s" % q.state()); f.add("hub", Vector2i(-3, -3), 0); s._count_buildings(); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}; run(s, 0.5); ok(q.state().n == 4 and q.state().out.size() == 4, "after it each is as it was: %s" % q.state())
	# on a day of rest nothing goes on, but a hand may light a lamp
	s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 60.0; for i in [3, 4, 5, 6]: by.call(p, i)
	run(s, 2.0); ok(q.now and q.state().n == 8, "the darkness waits like everything else: %s" % q.state()); s.parts.sabbath.phase = ""; run(s, 2.1); ok(q.now.is_empty() and s.parts.games.wreaths.has("A"), "and ends after it: %s" % s.parts.games.wreaths)
	run(s, 1.0); ok(q._lamps() == 8, "with it gone all burn"); s.request(1, "lamp_light", [l[0].id])

## Great bows see no further than eyes do.
func test_plague_bows() -> void:
	var s := sim(); works(s); var q = s.parts.plagues; var bow := s.fac.add("harpoon", Vector2i(-30, 30), 0); run(s, 0.5); var far: float = bow.def.range
	var hit := func(at: float) -> bool: var e := s.spawn("worm", bow.center() + Vector2(0, at)); e.rogue = true; var had := e.hp; s._towers(); var r: bool = e.hp < had; s.ents.erase(e.id); return r
	ok(hit.call(far * 0.8) and hit.call(far * 0.4), "by day"); q.begin("darkness"); ok(not hit.call(far * 0.8) and hit.call(far * 0.4), "half as far in the darkness"); q.finish(false); ok(hit.call(far * 0.8), "and as before")

## All flowers in one place: the cloud flies off, and comes back to them.
func test_plague_cluster() -> void:
	var L: Dictionary = Data.PLAGUE.locusts; var s := sim(); s.raid_t = 1e9; s.level = 4; var p := s.join(1, "A"); var q = s.parts.plagues; var f := s.fac; var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in 4: f.add("turbine", Vector2i(20 + i * 3, -20), 0)
	var mid := f.of("turbine")[0].center() as Vector2; q.begin("locusts"); var until := func(c: Callable, sec: float) -> float:
		var n := 0; while n < sec * 10.0 and not c.call(): s.tick(); n += 1
		return n * 0.1
	var sits := func() -> bool: return q.now.is_empty() or q._settled()
	for n in 2:
		until.call(sits, 60); run(s, 5.5); ok(f.hindered.size() == 4, "over all four: %d" % f.hindered.size()); p.pos = s.terrain.at(q.now.cloud.at + Vector2(0, 8)); said.clear(); for i in 4: s.request(1, "attack", [false, 0.0, []]); run(s, 0.4)
		var from: Vector2 = said.filter(func(m): return m[0] == "locusts")[0][1][0] if told_(said, "locusts") else Vector2.ZERO; ok(q.now.driven == n + 1 and not q._settled() and f.hindered.is_empty(), "driven off, they rise: %s" % q.now.cloud); var far := [0.0]; if q._settled(): return
		if n == 0: var t := again_(s); ok(t.parts.plagues.now.cloud == q.now.cloud, "saved on its way: %s" % t.parts.plagues.now.cloud)
		var harm := [0]; var look := func() -> bool: far[0] = maxf(far[0], q.now.cloud.at.distance_to(from)); harm[0] += 0 if q._settled() else f.hindered.size(); return q._settled()
		var took: float = until.call(look, 60); ok(far[0] >= L.away - 1.5 and harm[0] == 0, "off some way: %.0f m" % far[0]); ok(took > 10.0 and took < 25.0 and q.now.cloud.at.distance_to(mid) < 20.0, "and back after %.0f s" % took); ok(told_(said, "locusts").size() == 2, "each way is told")
	run(s, 5.5); p.pos = s.terrain.at(q.now.cloud.at + Vector2(0, 8)); for i in 4: s.request(1, "attack", [false, 0.0, []]); run(s, 0.4)
	ok(q.now.is_empty(), "the third time for good")

func test_plague_blood() -> void:
	var B: Dictionary = Data.PLAGUE.blood; var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	var p := works(s); var q = s.parts.plagues; var f := s.fac; f.remove(f.of("solar")[0]); f.add("generator", Vector2i(-10, -20), 0).inv = {fuel = 100}
	var lily: Factory.B = f.of("windtrap")[0]; f.add("belt1", lily.pos + Vector2i(0, 2), 1); f.add("crate", lily.pos + Vector2i(0, 3), 0); var dry := f.add("refinery", Vector2i(0, -30), 0); f.set_recipe(dry, "refined"); var wet := f.add("refinery", Vector2i(6, -30), 0); f.set_recipe(wet, "fuel"); for b in [dry, wet]: b.inv = {raw_spice = 9, residue = 6, water = 3}
	run(s, 6.0); q.begin("blood"); var water: int = f.made.water; var fuel: int = wet.inv.water; run(s, 5.0); var made: int = f.made.get("fuel", 0); run(s, 15.0); ok(f.made.water == water, "lilies stand still: %d" % f.made.water); ok(f.made.refined >= 2, "a recipe without water works on: %s" % f.made.refined); ok(f.made.get("fuel", 0) == made and wet.inv.water == fuel and fuel > 0 and not wet.active, "one with water stands, and keeps it: %d" % wet.inv.water)
	ok(Array(f.nat.stuck()).slice(Array(f.nat.stuck()).find(wet.id)).slice(0, 2) == [wet.id, Data.IDX.water], "and says why"); var new := f.add("windtrap", Vector2i(-36, -30), 0); run(s, 1.1); ok(f.pace(new.id) == 0.0, "a new lily as well")
	p.pos = s.terrain.at(s.home() + Vector2(8, 0)); p.water = 50.0; run(s, 3.0); ok(p.water <= 50.0 and not p.well, "nobody drinks"); p.water = 0.0; p.hp = 100.0; run(s, 90.0); ok(p.hp >= Data.WATER.weak_hp - 0.01 and p.dead == 0.0, "nor dies of it: %.0f" % p.hp)
	# the springs
	var at: Array = q.now.springs.map(func(o): return Vector2(o[0], o[1])); ok(at.size() == B.springs and at.all(func(o): return s.terrain.wet(o.x, o.y) and s.terrain.height(o.x, o.y) < s.terrain.level - 0.29), "three, in the water"); ok(at[0].distance_to(at[1]) >= 25.0 and at[0].distance_to(at[2]) >= 25.0 and at[1].distance_to(at[2]) >= 25.0, "apart: %s" % [at]); var twin := sim(); works(twin); twin.parts.plagues.begin("blood"); ok(twin.parts.plagues.state().springs == q.state().springs, "the same in the same world")
	var by := func(x: Vector2, off := 0.0) -> void: p.pos = s.terrain.at(x + Vector2(off, 0))
	by.call(at[0]); s.request(1, "wood_cast", [0]); ok(q.state().n == 0, "with empty hands"); by.call(Vector2(200, 200)); s.request(1, "wood_cut", [205.0, 200.0]); ok(q.state().wood == {1: B.wood}, "from a tree: %s" % q.state().wood); s.request(1, "wood_cut", [205.4, 200.4]); ok(q.state().wood == {1: B.wood}, "not twice from one"); s.request(1, "wood_cut", [208.0, 200.0]); ok(q.state().wood == {1: B.wood}, "nor from afar"); s.request(1, "wood_cut", [195.0, 200.0]); ok(q.state().wood == {1: B.wood * 2}, "another")
	s.credits = B.price * s.cost_mul() * 2.0; var mast := f.add("mast", Vector2i(30, 0), 0); by.call(mast.center(), 12.0); s.request(1, "wood_buy", []); ok(q.state().wood == {1: B.wood * 2}, "not from there"); by.call(mast.center(), 4.0); s.request(1, "wood_buy", []); ok(q.state().wood == {1: B.carry} and is_equal_approx(s.credits, B.price * s.cost_mul()), "bought"); s.request(1, "wood_buy", []); ok(q.state().wood == {1: B.carry} and s.credits > 0.0, "no more than one can carry"); s.request(1, "wood_cut", [mast.center().x + 6.0, mast.center().y]); ok(q.state().wood == {1: B.carry}, "from a tree neither")
	by.call(at[0], 8.0); s.request(1, "wood_cast", [0]); ok(q.state().n == 0, "too far"); by.call(at[0], 4.0); s.request(1, "wood_cast", [0]); s.request(1, "wood_cast", [0]); ok(q.state().n == 1 and q.state().wood == {1: B.carry - B.wood} and q.state().springs[0][2] and not q.state().springs[1][2], "one healed, once"); s.request(1, "wood_cast", [9]); s.request(1, "wood_cast", [-1])
	by.call(at[1]); s.request(1, "wood_cast", [1]); by.call(at[2]); s.request(1, "wood_cast", [2]); ok(q.now == {} and told_(said, "plague")[-1][1].slice(0, 2) == ["blood", 3], "three: answered"); water = f.made.water; run(s, 5.0); ok(f.made.water > water and f.pace(new.id) == 1.0 and not s.foul, "the waters are healed"); by.call(s.home(), 8.0); p.water = 50.0; run(s, 3.0); ok(p.water > 60.0, "one drinks again"); ok(q.state() == {} and f.made.get("fuel", 0) > made, "and burns")

func test_plague_ends() -> void:
	var P := Data.PLAGUE; var last := {frogs = 600, locusts = 480, darkness = 360, blood = 600}
	for kind: String in last:
		var s := sim(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
		var p := works(s); var b := s.join(2, "B"); var q = s.parts.plagues; var f := s.fac; f.add("worm_pen", Vector2i(-60, 0), 0); s.clock = 0.4; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; var told := Probe_.new(); s.add_part("probe", told)
		var look := func() -> Array: return [f.hindered.duplicate(true), s.mod("sun"), s.mod("sight"), s.mod("raids"), s.foul, f.horn_anywhere]
		var before: Array = look.call(); var all := f.all.size(); q.begin(kind); ok(look.call() != before or kind == "locusts", "%s: harm" % kind); said.clear(); f.nat.set_mstate(f.of("worm_pen")[0].id, PackedFloat32Array([0, 0, 0, 100, 0]))
		s.storage.erase("plate"); var had: Dictionary = s.storage.duplicate(); var t := 0; while q.now and t < 700: run(s, 1.0); t += 1
		ok(absi(t - last[kind]) <= 1, "%s: by itself after %d s" % [kind, t]); ok(told_(said, "plague")[-1][1].slice(0, 2) == [kind, 2] and look.call() == before, "%s: as before" % kind); ok(f.all.size() == all and s.storage == had, "%s: nothing is lost: %d of %d" % [kind, f.all.size(), all])
		var end: Array = told.told.filter(func(h): return h[0] == "plague"); ok(end == [["plague", "", [kind]]], "told once: %s" % [end])
		# answered: no talents, but whoever did most wears a wreath
		s.stats.earned = 1e5; q.begin(kind); q.now.deeds = {A = 1, B = 2}; told.told.clear(); said.clear(); var purse := s.credits; var g: Games = s.parts.games; ok(g.wreaths.is_empty(), "none for one that ended by itself"); q.finish(true)
		ok(s.credits == purse and s.stats.earned == 1e5, "%s: it pays nothing" % kind); ok(told_(said, "plague")[-1][1].slice(0, 2) == [kind, 3] and look.call() == before, "%s: answered" % kind); ok(g.wreaths == {B = 7} and s.slow_state().parts.games == {wreaths = ["B"]}, "until the seventh day: %s" % [g.wreaths])
		ok(told.told == [["plague", "B", [kind]]], "who did most, and no game was won: %s" % [told.told]); ok(told_(said, "game_end").is_empty() and toasts_(said).back().ends_with(". B wears a wreath"), toasts_(said).back())
		s.leave(2); run(s, 2.0); ok(g.wreaths == {B = 7} and s.join(2, "B").name == "B" and s.slow_state().parts.games.wreaths == ["B"], "it waits for whoever has left"); s.leave(2)
		q.begin(kind); q.now.deeds = {A = 1}; said.clear(); q.finish(true); ok(toasts_(said).back().ends_with(". You wear a wreath") and g.wreaths.has("A"), "alone, too: %s" % toasts_(said).back()); g.wreaths.clear()
		q.begin(kind); q.now.deeds = {A = 1, B = 2}; said.clear(); q.finish(true); ok(toasts_(said).back().ends_with(". B wears a wreath") and g.wreaths.keys() == ["B"], "who has left did most: %s" % toasts_(said).back()); g.wreaths.clear()
		q.begin(kind); said.clear(); q.finish(true); ok(g.wreaths.is_empty() and toasts_(said).back() == Plagues.WORDS[kind][3], "nobody's doing: %s" % toasts_(said).back()); ok(p.name == "A", "both")
	# one wreath each, and the later end counts
	var s := sim(); works(s); var q = s.parts.plagues; var g: Games = s.parts.games; s.raid_t = 1e9; var won := func(day: int, clock: float) -> int: s.days = day - 1; s.clock = clock; q.begin("darkness"); q.now.deeds = {A = 1}; q.finish(true); run(s, 1.1); return g.wreaths.get("A", 0)
	g.wreaths.A = 7; ok(won.call(3, 0.5) == 7, "from a game and from a plague alike"); ok(won.call(7, 0.2) == 14, "not one that withers within minutes"); g.wreaths.clear(); s.parts.sabbath.asked = 0; ok(won.call(7, 0.5) == 14, "on the seventh day, before the question"); s.parts.sabbath.asked = 7; ok(won.call(7, 0.5) == 14, "and after it")
	ok(again_(s).parts.games.wreaths == {A = 14}, "kept"); s.days = 13; s.clock = 0.2699; run(s, 1.1); ok(g.wreaths.is_empty(), "withered")

func test_plague_save() -> void:
	for kind: String in ["frogs", "locusts", "darkness", "blood"]:
		var s := sim(); var p := works(s); var b := s.join(2, "B"); var q = s.parts.plagues; q.last = "blood"; q.begin(kind); run(s, 45.0)
		if kind == "frogs":
			for i in 2: var o: Dictionary = q.frogs.filter(func(e): return e.at != 0)[0]; p.pos = s.terrain.at(s.fac.all[o.at].center() + Vector2(0, 2)); s.request(1, "frog_take", [o.i])
			b.pos = p.pos + Vector3(2, 0, 0); s.request(1, "frog_head", [2])
		if kind == "blood": p.pos = s.terrain.at(Vector2(200, 200)); s.request(1, "wood_cut", [203.0, 200.0]); q.now.springs[1][2] = true
		var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var r = t.parts.plagues; ok(r.now and r.now.kind == kind and r.now.on and absf(r.now.t - q.now.t) < 0.2 and r.last == "blood" and r.wait == q.wait, "%s goes on: %s" % [kind, r.state()]); t.join(1, "A"); t.raid_t = 1e9; run(t, 1.1)
		match kind:
			"frogs": ok(r.state().n == 14 and r.frogs.all(func(o): return o.at != 0 and o.by == 0 and t.fac.pace(o.at) == 0.0) and t.fac.hindered.size() == 14, "whoever was held sits: %d" % r.state().n)
			"locusts": ok(r.now.cloud.to == q.now.cloud.to and t.fac.horn_anywhere, "the cloud"); t.fac.tick(0.1); ok(t.fac.hindered.keys() == s.fac.hindered.keys() and not t.fac.hindered.is_empty(), "and what it sits on")
			"darkness": ok(t.sunlight() == 0.0, "dark")
			"blood": ok(t.foul and r.state().n == 1 and r.state().wood == {1: 10} and r.state().springs == q.state().springs, "springs and wood: %s" % r.state()); t.players[1].pos = t.terrain.at(Vector2(200, 200)); t.request(1, "wood_cut", [203.0, 200.0]); ok(r.state().wood == {1: 10}, "that tree is cut")
		ok(t.welcome(1).parts.plagues.kind == kind and t.welcome(1).parts.plagues.say == Plagues.WORDS[kind][2], "who joins sees it, and what to do")
		var u := sim(); works(u); u.parts.plagues.begin(kind, true); u = Sim.from_save(bytes_to_var(var_to_bytes(u.to_save()))); u.join(1, "A"); var hi: Dictionary = u.welcome(1).parts.plagues; ok(not hi.on and hi.omen == Plagues.WORDS[kind].slice(0, 2) and not hi.has("say"), "nor is an omen lost: %s" % hi)
		for bad: Variant in [{now = 5, wait = "x"}, {}, {now = {}}, {now = {kind = "hail", on = true}}, {now = {kind = kind}, last = 3, wait = INF}, {now = {kind = kind, on = 1, t = NAN, frogs = [1, [2], ["x", 0, 0]], cloud = 7, driven = "a", blows = [], springs = [[1]], cut = {}, wood = [3], deeds = {a = "b", c = 4}}},
				{now = {kind = kind, on = true, t = 1e9, frogs = [[99999, 1e9, NAN]], cloud = {at = Vector2(NAN, 0), to = 1}, springs = {}, cut = [1], wood = {A = -5, B = 1e9}, deeds = 1}}]:
			r.take(bad); run(t, 1.2); ok(r.state() == {} or r.state().left <= Data.PLAGUE[kind].last, "strange: %s" % r.state())
		r.take({}); ok(r.now == {} and t.fac.hindered.is_empty() and not t.foul and t.mod("sun") == 1.0 and not t.fac.horn_anywhere, "nothing is left")
	var s := sim(); var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.parts.erase("plagues"); ok(Sim.from_save(d).parts.plagues.state() == {}, "a save without")
# ---------------------------------------------------------------- beasts
func herd_of(s: Sim, seed_ := 5) -> NativeHerd: var h := NativeHerd.new(); h.setup(s.terrain.nat, s.parts.land.nat, seed_, Data.herd_nums()); return h
## Lets them live for so long. folk: rows [peer, x, z, on foot]. `each` is asked after every step.
func graze(h: NativeHerd, s: Sim, sec: float, folk: Array, clock := 0.5, shut := [], each := Callable()) -> void:
	var f := PackedFloat32Array(); for q in folk: f.append_array(q)
	for i in roundi(sec * 5.0): h.step(0.2, clock, s.fac.nat, PackedInt32Array(shut), f, PackedFloat32Array()); if each.is_valid(): each.call()
func beast_at(h: NativeHerd, id: int) -> Vector2: var r := h.row(id); return Vector2(r[1], r[2]) if r else Vector2.INF
func all_beasts(h: NativeHerd) -> Array: return Array(h.near(Vector2.ZERO, 5000.0))
func beast(kind: String) -> int: return Data.BEASTS.keys().find(kind)
## Open ground at least `gap` m from rock and water all round, near a place.
func open_ground(s: Sim, near: Vector2, gap := 24.0) -> Vector2:
	for i in 400:
		var q := near + Vector2.from_angle(i * 2.4) * sqrt(i) * 12.0
		if q.length() < 880.0 and range(24).all(func(k): var o: Vector2 = q + Vector2.from_angle(k * TAU / 8.0) * gap * (k / 8 + 1) / 3.0; return not s.terrain.is_rock(o.x, o.y) and s.terrain.height(o.x, o.y) > s.parts.land.level() + 0.6): return q
	return Vector2.INF
## They come where the land lives, out of sight, and never near a machine, into a room or into water.
func test_herd_place() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := Vector2(300, 0); var L := []; for i in 20: var t := Vector2i(((o + Vector2.from_angle(i * 2.4) * (40.0 + i * 8.0)) / 2.0).floor()); L.append(s.fac.add("smelter", t, 0))
	var room := []; for y in 5: for x in 5: room.append_array([190 + x, y])
	var h := herd_of(s); var seen := {}; var bad := {}; var level: float = s.parts.land.level(); var look := func() -> void:
		for id in all_beasts(h):
			var p := beast_at(h, id)
			if not seen.has(id): seen[id] = h.row(id)[0]; if p.distance_to(o) < 90.0 or p.distance_to(o) > 196.0: bad["%.0f m away when it came" % p.distance_to(o)] = id
			if not seen.has(-id): seen[-id] = true; if s.terrain.is_rock(p.x, p.y): bad["on rock"] = id
			if s.terrain.height(p.x, p.y) < level: bad["in water"] = id
			if Rect2(380, 0, 10, 10).has_point(p): bad["in a room"] = id
			for b: Factory.B in L: if b.center().distance_to(p) < 12.0: bad["%.1f m from a machine" % b.center().distance_to(p)] = id
	graze(h, s, 200.0, [[1, o.x, o.y, 1]], 0.5, room, look); var kinds := {}; for id in seen: if id > 0: kinds[seen[id]] = true
	ok(h.count() >= 20 and h.count() <= Data.HERD.most, "%d of them" % h.count()); ok(kinds.size() >= 6, "%d kinds" % kinds.size()); ok(bad.is_empty(), "%s" % [bad])
	graze(h, s, 1.0, [[1, -600, 0, 1]]); ok(all_beasts(h).all(func(id): return beast_at(h, id).distance_to(Vector2(-600, 0)) <= 260.0), "gone when nobody is near")
	s.parts.land.fix(0.0); h = herd_of(s); graze(h, s, 200.0, [[1, o.x, o.y, 1]]); ok(h.count() == 0, "none on withered land: %d" % h.count())
	# land that withers under them loses them, once nobody looks
	s.parts.land.fix(1.0); h.spawn(beast("lamb"), o, 3); s.parts.land.fix(0.3); graze(h, s, 70.0, [[1, o.x + 30.0, o.y, 1]]); ok(h.count() == 3, "they stay while you look"); graze(h, s, 70.0, [[1, o.x + 100.0, o.y, 1]]); ok(h.count() == 0, "and go when you are away")
	# at home, with a base that smokes
	var t := sim(); t.join(1, "A"); for i in 40: t.fac.add("smelter", Vector2i(-20 + i % 8 * 5, 8 + i / 8 * 5), 0)
	t.parts.land.fix(-1.0); h = herd_of(t); graze(h, t, 120.0, [[1, 0, 0, 1]]); var near := h.near(Vector2.ZERO, Data.HERD.near).size(); ok(near >= 5, "%d within reach of a base of 40 fires" % near)
## The whole group goes when somebody comes running, and nobody minds a quiet step.
func test_herd_flee() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := open_ground(s, Vector2(300, 0), 60.0)
	for kind in ["lamb", "raven"]:
		var h := herd_of(s); var id := h.spawn(beast(kind), o, 4); var l := h.near(o, 20.0); ok(l.size() == 4 and id in l, "four of them"); var near: Vector2 = beast_at(h, l[0]); var p := near + (near - o).normalized() * 13.0 if near.distance_to(o) > 0.5 else near + Vector2(13, 0)
		h.scare(p, 14.0); graze(h, s, 5.0, [[1, p.x, p.y, 1]])
		var far := 1e9; for k in l: far = minf(far, beast_at(h, k).distance_to(p) if h.row(k) else -1.0)
		ok(far > 30.0, "%s: the nearest is %.0f m away" % [kind, far]); if kind == "raven": h.scare(beast_at(h, id), 6.0); graze(h, s, 1.0, [[1, p.x, p.y, 1]]); ok(h.row(id)[4] == 5.0, "a raven flies")
	var h2 := herd_of(s); var one := h2.spawn(beast("hart"), o, 1); graze(h2, s, 5.0, [[1, o.x + 3.0, o.y, 1]], 0.9); ok(beast_at(h2, one).distance_to(o) < 1.0, "it stays when you walk up to 3 m"); var q := beast_at(h2, one) + Vector2(1.5, 0); graze(h2, s, 3.0, [[1, q.x, q.y, 1]], 0.9); ok(beast_at(h2, one).distance_to(q) > 10.0, "not at 1.5 m")
	# a machine that is put beside them
	h2 = herd_of(s); one = h2.spawn(beast("ass"), o, 1); s.fac.add("smelter", Vector2i((o / 2.0).floor()) + Vector2i(3, 0), 0); graze(h2, s, 8.0, [[1, o.x - 60.0, o.y, 1]]); var gap := Factory.gap(s.fac.machines[-1], beast_at(h2, one)); ok(gap >= 12.0, "%.1f m from a new machine" % gap)
func test_herd_night() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := open_ground(s, Vector2(300, 0), 80.0); var h := herd_of(s); var folk := [[1, o.x, o.y - 100.0, 1]]; var lambs := h.spawn(beast("lamb"), o, 4); var birds := h.spawn(beast("dove"), o + Vector2(0, 40), 3); var lion := h.spawn(beast("lion"), o + Vector2(60, 0), 1)
	graze(h, s, 60.0, folk, 0.9); var l := all_beasts(h); ok(l.size() >= 8 and l.all(func(id): return h.row(id)[4] == 4.0), "all lie: %s" % [l.map(func(id): return h.row(id)[4])])
	var near := 1e9; for id in range(lambs, lambs + 4): near = minf(near, beast_at(h, id).distance_to(beast_at(h, lion)))
	ok(near <= 3.5, "the lion lies %.1f m from a lamb" % near); graze(h, s, 30.0, folk, 0.3); ok([lambs, birds, lion].any(func(id): return h.row(id)[4] != 4.0), "up in the morning")
## Whoever is tamed stays with its person, round what is built, and waits while they drive.
func test_herd_follow() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := open_ground(s, Vector2(300, 0), 40.0); var back := (Vector2.ZERO - o).normalized()
	for kind in Data.BEASTS:
		var h := herd_of(s); var id := h.spawn(beast(kind), o, 1); h.tame(id, 7); ok(h.count() == 0 and h.row(id)[5] == 7.0, "it is nobody's wild beast now"); var p := o + Vector2(3, 0); var far := 0.0
		for i in 150:
			if i < 110: p += back * 1.84
			graze(h, s, 0.2, [[7, p.x, p.y, 1]]); far = maxf(far, beast_at(h, id).distance_to(p))
		ok(far < 20.0 and beast_at(h, id).distance_to(p) <= 4.0, "%s: %.1f m at most, %.1f m at the end" % [kind, far, beast_at(h, id).distance_to(p)])
		p = beast_at(h, id); graze(h, s, 1.0, [[7, p.x + 40.0, p.y, 0]]); ok(beast_at(h, id).distance_to(p) < 0.5 and h.row(id)[4] == 4.0, "%s waits lying while you drive" % kind); p = open_ground(s, o + Vector2(0, 300)); graze(h, s, 1.0, [[7, p.x, p.y, 1]]); ok(beast_at(h, id).distance_to(p) <= 10.0, "and is there again: %.1f m" % beast_at(h, id).distance_to(p))
	# round a row of machines, and through a room without a way
	var h := herd_of(s); var id := h.spawn(0, o + Vector2(0, -6), 1); h.tame(id, 7); for x in 6: s.fac.add("smelter", Vector2i((o / 2.0).floor()) + Vector2i(x * 2 - 6, 0), 0)
	var into := [0]; graze(h, s, 6.0, [[7, o.x, o.y + 9.0, 1]], 0.5, [], func(): into[0] += int(s._tile(beast_at(h, id)) != null)); ok(beast_at(h, id).distance_to(o + Vector2(0, 9)) <= 4.0 and into[0] == 0, "round a row of fires: %.1f m, %d steps inside" % [beast_at(h, id).distance_to(o + Vector2(0, 9)), into[0]])
	var t := sim(); for q in Factory.kit(Vector2i(20, 20), 0): t.fac.add(q[0], q[1], q[2])
	h = herd_of(t); id = h.spawn(beast("ass"), Vector2(36, 43), 1); h.tame(id, 7); graze(h, t, 4.0, [[7, 43, 43, 1]]); var p2 := beast_at(h, id); ok(p2.distance_to(Vector2(43, 43)) <= 4.0 and Rect2(40, 40, 6, 6).has_point(p2), "into a room after 4 s: %s" % p2)
	# an errand, and a bed
	for kind in ["fox", "dove"]:
		h = herd_of(s); id = h.spawn(beast(kind), o, 1); h.tame(id, 7); var to := o + back * 100.0; var folk := [[7, o.x + 2.0, o.y, 1]]; graze(h, s, 1.0, folk); h.errand(id, to, 6.0); graze(h, s, 12.0, folk); ok(beast_at(h, id).distance_to(to) <= 6.0, "%s is there: %.1f m" % [kind, beast_at(h, id).distance_to(to)]); graze(h, s, 18.0, folk); ok(beast_at(h, id).distance_to(o) <= 6.0, "and back: %.1f m" % beast_at(h, id).distance_to(o))
	var bed := o + Vector2(20, 3); h.bed(id, bed); graze(h, s, 12.0, [[7, o.x, o.y, 1]], 0.9); ok(beast_at(h, id).distance_to(bed) <= 1.5 and h.row(id)[4] == 4.0, "in its bed: %.1f m" % beast_at(h, id).distance_to(bed)); h.bed(id, Vector2.INF); graze(h, s, 6.0, [[7, o.x, o.y, 1]]); ok(beast_at(h, id).distance_to(o) <= 4.0, "and out of it")
	var wild := h.count(); h.tame(id, 0); ok(h.count() == wild + 1 and h.row(id)[5] == 0.0, "wild again"); h.remove(id); ok(h.row(id).is_empty() and h.count() == wild, "and away"); h.remove(999); h.tame(999, 1); h.errand(999, o, 1.0); h.bed(999, o)
func test_herd_same() -> void:
	var s := sim(); s.parts.land.fix(1.0); var two := [herd_of(s, 9), herd_of(s, 9)]; var three := herd_of(s, 10)
	for h: NativeHerd in two + [three]: graze(h, s, 60.0, [[1, 300, 0, 1]]); h.scare(Vector2(400, 0), 60.0); graze(h, s, 20.0, [[1, 300, 0, 1]])
	var eye := Vector2(300, 0); ok(two[0].rows(eye, 250.0) == two[1].rows(eye, 250.0) and two[0].count() > 0, "the same seed, the same beasts"); ok(three.rows(eye, 250.0) != two[0].rows(eye, 250.0), "another, others")
	var b: PackedByteArray = two[0].rows(eye, 250.0); ok(b.size() == 4 + 10 * two[0].near(eye, 250.0).size() and absi(b.decode_u32(0) - 80000) < 5, "%d bytes, stamped %d ms" % [b.size(), b.decode_u32(0)]); ok(two[0].rows(Vector2(-900, 0), 250.0).is_empty(), "nothing for whoever is far")
## Ada and Bo beside two hinds nobody has named, with everything said to them kept.
func eden_(names: Array, kind := "hart", n := 2) -> Array:
	var q := crew_(names); var s: Sim = q[0]; s.storm_t = 1e9; s.rogue_t = 1e9; s.parts.beasts._open(); var o := open_ground(s, Vector2(300, 0), 40.0); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(o + Vector2(p.peer, 0)); p.pack = {}
	var id: int = s.parts.beasts.bring(kind, o + Vector2(0, 3), n); q[1].clear(); return [s, q[1], s.parts.beasts, id, o]
## Theirs at once, with a name if it has none.
func own_(s: Sim, peer: int, kind: String, name: String) -> int:
	var b: Beasts = s.parts.beasts; var p: Sim.P = s.players[peer]; if not b.given.has(kind): b.given[kind] = [name, p.name, 1]
	var id := b.bring(kind, p.p2() + Vector2(1, 1), 1); p.pack = {raw_spice = 5}; s.request(peer, "tame", [id]); ok(b.mine.get(peer) == id, "%s is theirs" % kind); return id
func test_name_race() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var b: Beasts = q[2]; var id: int = q[3]; var heard := Probe_.new(); s.add_part("probe", heard)
	s.request(1, "name_ask", [id]); s.request(2, "name_ask", [id + 1]); var n := told_(said, "naming")
	ok(n.size() == 2 and n[0] == ["naming", ["hart", true, "A", 40.0], 1] and n[1] == ["naming", ["hart", false, "A", 40.0], 2], "one of them may, the other hears who: %s" % [n]); said.clear()
	s.request(2, "name_give", ["hart", "Bob"]); ok(b.given.is_empty(), "not from who may not"); s.request(1, "name_give", ["hart", "Kevin"])
	ok(b.given == {hart = ["Kevin", "A", 1]} and told_(said, "named") == [["named", ["hart", "Kevin", "A", "A", 1], 0]], "named once, for all: %s" % [b.given]); ok(heard.told.filter(func(x): return x[0] == "named") == [["named", "A", ["hart", "Kevin"]]], "and told: %s" % [heard.told])
	s.request(1, "name_give", ["hart", "Karl"]); ok(b.given.hart[0] == "Kevin", "once"); said.clear(); s.request(2, "name_ask", [id]); ok(said.is_empty() and b.asks.is_empty(), "it has a name")
	# who is silent, gives up or leaves
	b.given.clear(); s.request(1, "name_ask", [id]); run(s, 39.0); s.request(2, "name_ask", [id]); ok(b.asks.hart[0] == 1, "still theirs after 39 s"); run(s, 1.4); s.players[2].pos = s.terrain.at(beast_at(b.herd, id)); s.request(2, "name_ask", [id]); ok(b.asks.has("hart") and b.asks.hart[0] == 2, "free after 40 s")
	s.request(2, "name_ask", [id]); ok(b.asks.hart[1] == 40.0, "asking again starts the time again"); s.request(1, "name_drop", ["hart"]); ok(b.asks.has("hart"), "nobody drops it for another"); s.request(2, "name_drop", ["hart"]); ok(b.asks.is_empty(), "dropped")
	s.request(2, "name_ask", [id]); s.leave(2); ok(b.asks.is_empty(), "free when they leave"); s.players[1].pos = s.terrain.at(beast_at(b.herd, id) + Vector2(9.5, 0)); s.request(1, "name_ask", [id]); ok(b.asks.is_empty(), "too far"); s.players[1].pos = s.terrain.at(beast_at(b.herd, id) + Vector2(8.5, 0)); s.request(1, "name_ask", [id]); ok(b.asks.has("hart"), "near enough")
	for a in [[], [null], ["x"], [1e30], [{}], ["hart", 5], [[], []], [-7]]: for act in ["name_ask", "name_give", "name_drop", "name_set", "tame", "send_off", "scout", "shoo"]: s.request(1, act, a)
	ok(b.given.is_empty() and b.tame.is_empty(), "nonsense does nothing")
func test_name_clean() -> void:
	for q in [["  Ke\nvin ", "Ke vin"], ["[b]Bob[/b]", "Bob"], ["{use}", "use"], ["a\u202eb", "ab"], ["\u200b", ""], ["x\u200by", "xy"], ["<i>a</i> b", "a b"], ["[[b]]a", "a"], ["a\u2028b\tc", "a b c"], ["\u00adSam\ufeff", "Sam"], ["\u3164\u3164", ""], ["Jürgen Ōe", "Jürgen Ōe"], ["100 %s", "100 %s"]]: ok(Beasts.clean(q[0]) == q[1], "%s: %s" % [var_to_str(q[0]), var_to_str(Beasts.clean(q[0]))])
	ok(Beasts.clean("abcd".repeat(10)).length() == 24 and Beasts.clean("abcdefghijklmnopqrstuvw xyz") == "abcdefghijklmnopqrstuvw" and Beasts.clean("x".repeat(100000)).length() == 24, "cut"); ok(Beasts.many("Kevin") == "Kevins", "many")
	var q := eden_(["A", "Bo"]); var s: Sim = q[0]; var said: Array = q[1]; var b: Beasts = q[2]; var bad := func() -> String: var l := told_(said, "toast").filter(func(x): return x[2] == 1); said.clear(); return l[-1][1][0] if l else ""
	s.request(1, "name_ask", [q[3]]); said.clear()
	for w in ["\u200b", "x", "", "[b][/b]"]: s.request(1, "name_give", ["hart", w]); ok(bad.call() == "Two letters at least" and b.given.is_empty() and b.asks.has("hart"), "too short: " + w)
	b.given.fox = ["Kevin", "Bo", 1]; s.request(1, "name_give", ["hart", " KEVIN"]); ok(bad.call() == "That name is taken" and not b.given.has("hart"), "taken")
	s.players[2].fair = false; s.request(1, "name_give", ["hart", "bO"]); ok(bad.call() == "Bo is still loading" and not b.given.has("hart"), "Bo has not said anything yet")
	s.request(2, "fair", [false]); said.clear(); s.request(1, "name_give", ["hart", "bO"]); ok(bad.call() == "Bo would rather not be a beast" and not b.given.has("hart"), "Bo said no")
	s.request(2, "fair", [true]); said.clear(); s.request(1, "name_give", ["hart", "bO"]); ok(b.given.hart[0] == "bO", "Bo does not mind")
## Whoever types for too long hears it. Who presses twice does not.
func test_name_late() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var b: Beasts = q[2]; s.request(1, "name_ask", [q[3]]); run(s, 40.4); said.clear()
	s.request(1, "name_give", ["hart", "Kevin"]); ok(b.given.is_empty() and told_(said, "toast") == [["toast", ["You took too long to find a name", "bad"], 1]], "too late, and told so: %s" % [said])
	s.players[1].pos = s.terrain.at(beast_at(b.herd, q[3])); s.request(1, "name_ask", [q[3]]); s.request(1, "name_give", ["hart", "Kevin"]); said.clear(); s.request(1, "name_give", ["hart", "Kevin"]); ok(said.is_empty(), "twice is no fault: %s" % [said])
	s.request(2, "name_give", ["hart", "Bob"]); ok(told_(said, "toast") == [["toast", ["It is called Kevin by now", "bad"], 2]], "somebody else was quicker: %s" % [said])
## Names are told when they change and to whoever comes, not twice a second.
func test_name_told() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var b: Beasts = q[2]; b.given.hart = ["Kevin", "B", 3]; ok(not s.slow_state().parts.has("beasts"), "nothing in every state: %s" % [s.slow_state().parts.get("beasts")])
	ok(s.welcome(2).parts.beasts.names == {hart = ["Kevin", "B", 3]}, "whoever comes knows them"); var id := own_(s, 1, "hart", "Kevin"); ok(s.slow_state().parts.beasts == {tame = {1: [id, "hart"]}}, "only whose is whose: %s" % [s.slow_state().parts.beasts]); ok(s.welcome(2).parts.beasts.tame == {1: [id, "hart"]}, "and that, too")
func test_name_host() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var said: Array = q[1]; var b: Beasts = q[2]; b.given.hart = ["Kevin", "B", 3]
	s.request(2, "name_set", ["hart", "Rude"]); s.request(2, "name_set", ["hart", ""]); ok(b.called("hart") == "Kevin" and told_(said, "named").is_empty(), "only the host")
	s.request(1, "name_set", ["hart", "Carl"]); ok(b.given.hart == ["Carl", "", 3] and told_(said, "named")[-1] == ["named", ["hart", "Carl", "A", "", 3], 0], "whoever named it did not write that: %s" % [b.given]); s.request(1, "name_set", ["unicorn", "Carla"]); ok(b.given.size() == 1, "no such beast")
	var saved: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var u := Sim.from_save(saved); ok(u.parts.beasts.given == b.given, "saved")
	s.request(1, "name_set", ["hart", ""]); ok(b.called("hart") == "a beast without a name" and told_(said, "named")[-1][1] == ["hart", "", "A", "", 0], "taken away"); s.request(2, "name_ask", [q[3]]); ok(b.asks.has("hart"), "and free for all"); ok(b.keep().is_empty(), "nothing to keep")
	for d in [{names = 5, tame = [], fox = "x"}, {names = {unicorn = ["Ab", "B", 1], hart = ["x", "B", 1], fox = ["Ok", 5, 1], raven = 6, dove = ["[b]Fine", "B", 2], ass = ["fine", "B", 2]}, tame = {A = "unicorn", B = 5, C = "fox"}, fox = {C = NAN, A = 5.0}}]: b.take(d)
	ok(b.given == {dove = ["Fine", "B", 2]} and b.tame == {C = "fox"} and b._found.is_empty(), "strange saves: %s %s" % [b.given, b.tame])
## A name the host puts right or takes away is neither read at dusk nor kept, whatever the words of that evening.
func test_name_gone() -> void:
	var read := {}   # how often each new one was read
	for day in 9: for to: String in ["", "Kevin"]:
		var q := eden_(["A", "Bo"]); var s: Sim = q[0]; var said: Array = q[1]; var c: Chronicles = s.parts.chronicles; s.days = day; run(s, 0.2); c._log.clear(); said.clear()
		s.players[2].pos = s.terrain.at(beast_at(q[2].herd, q[3])); s.request(2, "name_ask", [q[3]]); s.request(2, "name_give", ["hart", "Slurword"]); ok("Slurword" in q[2].called("hart"), "named"); var page: Array = told_(said, "page"); said.clear()
		s.request(1, "name_set", ["hart", to]); dusk(s); var l: Array = c.days[-1][1]; ok(page.size() == 1 and l.size() == 1 and not "Slurword" in str(l) + str(said) + str(s.to_save()), "day %d, now \"%s\": %s" % [day + 1, to, l]); ok(not "Bo" in l[0], "nor who said it: %s" % [l])
		read[to] = read.get(to, 0) + int("Kevin" in l[0]); ok(to != "" or l == [Verses.nothing(c.days[-1][0])], "nothing to tell: %s" % [l]); s.days += 1; dusk(s); ok(not "Slurword" in str(c.days), "nor the day after")
	ok(read[""] == 0 and read.Kevin > 3, "the new one is read: %s" % [read])
## The same with evenings that are in the book already, also in a save that somebody wrote before names could go.
func test_name_kept() -> void:
	var q := eden_(["A", "Bo"]); var s: Sim = q[0]; var said: Array = q[1]; var b: Beasts = q[2]; var c: Chronicles = s.parts.chronicles
	var line := func(i: int, who: String, name: String) -> String: return Verses.fill(Verses.ROWS.named[1][i], {who = who, other = name})
	var book := func(name: String) -> Array: return [[1, ["And Slurword fell down, and rose up again.", line.call(0, "Bo", name)]], [2, [line.call(1, "Bo", name)]], [3, ["And it rained.", line.call(2, "Bo", name)]], [5, [line.call(0, "Cy", "Karl")]]]
	var full := func() -> void: b.given = {hart = ["Slurword", "Bo", 1], fox = ["Karl", "Cy", 5]}; c.days = book.call("Slurword"); said.clear()
	full.call(); s.request(1, "name_set", ["hart", ""]); ok(c.days == [[1, ["And Slurword fell down, and rose up again."]], [2, [Verses.nothing(2)]], [3, ["And it rained."]], [5, [line.call(0, "Cy", "Karl")]]], "only what names the beast goes: %s" % [c.days])
	ok(told_(said, "chronicle") == [["chronicle", [1, c.days[0][1], 1], 0], ["chronicle", [2, c.days[1][1], 1], 0], ["chronicle", [3, c.days[2][1], 1], 0]], "told to everybody, and none of it is read aloud: %s" % [told_(said, "chronicle")])
	full.call(); s.request(1, "name_set", ["hart", "Kevin"]); ok(range(3).all(func(i): return c.days[i][1].size() == book.call("x")[i][1].size() and not "Bo" in str(c.days[i])) and not "Slurword" in str([c.days[1], c.days[2], c.days[0][1][1]]), "said anew and without whoever gave it: %s" % [c.days])
	var again: Array = c.days.duplicate(true); s.request(1, "name_set", ["hart", "Karen"]); ok(str(c.days) == str(again).replace("Kevin", "Karen") or not "Kevin" in str(c.days), "and once more: %s" % [c.days]); ok(b.given.hart == ["Karen", "", 1], "nobody is behind it: %s" % [b.given.hart])
	# an older save: the host has long changed the name, the book has not
	for now_ in [{}, {hart = ["Kevin", "", 1]}, {hart = ["Slurword", "Bo", 1]}]:
		full.call(); b.given = now_.duplicate(true); b.given.fox = ["Karl", "Cy", 5]; c._log = {["named", "Bo"]: {key = "named", who = "Bo", data = ["hart", "Slurword"], n = 1, sum = 0.0, t = 1.0}}; var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); u.join(1, "A"); var uc: Chronicles = u.parts.chronicles; uc._log.erase(["joined", "A"]); var same: bool = now_.get("hart", [""])[0] == "Slurword"
		ok(uc.days == c.days if same else uc.days.size() == 4 and not "Slurword" in str([uc.days[1], uc.days[2], uc.days[3], uc.days[0][1].slice(1)]) and "Karl" in uc.days[3][1][0], "%s: %s" % [now_, uc.days]); var row: Array = uc._log.values(); ok(row.size() == int(now_.has("hart")) and (row.is_empty() or row[0].data == ["hart", now_.hart[0]] and row[0].who == ("Bo" if same else "")), "and what waits for dusk: %s" % [row])
## What nobody can see is no name, and no more than two marks sit on one letter.
func test_name_marks() -> void:
	for q in [["\u2800\u2800", ""], ["a\U01D173b\U01D17A", "ab"], ["a" + "\u0301".repeat(23), "a\u0301\u0301"], ["Z\u0335\u0321\u0301o\u0301\u0301\u0301e", "Z\u0335\u0321o\u0301\u0301e"], ["ש\u05c1\u05b8לום", "ש\u05c1\u05b8לום"]]: ok(Beasts.clean(q[0]) == q[1], "%s: %s" % [q[0].c_escape(), Beasts.clean(q[0]).to_utf32_buffer().hex_encode()])
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var b: Beasts = q[2]; s.request(1, "name_ask", [q[3]])
	for w in ["\u0301\u0301", "a" + "\u0301".repeat(23), "\u2800\u2800\u2800", "a \u0301"]: q[1].clear(); s.request(1, "name_give", ["hart", w]); ok(b.given.is_empty() and told_(q[1], "toast") == [["toast", ["Two letters at least", "bad"], 1]], "no name: %s" % [q[1]])
	b.take({names = {hart = ["a" + "\u0301".repeat(23), "B", 1]}}); ok(b.given.is_empty(), "nor in a save")
## Whoever does not want to is in no name, however it is written and also while they are away.
func test_name_shuns() -> void:
	var q := eden_(["A", "Bö"]); var s: Sim = q[0]; var said: Array = q[1]; var b: Beasts = q[2]; s.request(2, "fair", [false])
	var no := func(w: String) -> bool: said.clear(); b.given.clear(); b.asks.hart = [1, 40.0]; s.request(1, "name_give", ["hart", w]); return b.given.is_empty() and told_(said, "toast") == [["toast", ["Bö would rather not be a beast", "bad"], 1]]
	for w in ["Bö", "Bo!", "bo.", "Fat Bo", "B\u0308O the 3rd", "Mr.Bó", "Bo's hart"]: ok(no.call(w), "refused: " + w)
	for w in ["Bob", "Bobo", "Elbo", "B o"]: ok(not no.call(w) and b.given.has("hart"), "fine: " + w)
	said.clear(); s.request(1, "name_set", ["hart", "Big Bo"]); ok(b.given.hart[0] == "B o" and told_(said, "toast").size() == 1, "nor from the host")
	s.leave(2); ok(no.call("Fat Bo"), "also while they are away"); var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); u.join(1, "A"); var ub: Beasts = u.parts.beasts; ok(ub._wrong("fox", "Fat Bo") == "Bö would rather not be a beast", "and after a save")
	var p := u.join(2, "Bö"); p.fair = false; ok(ub._wrong("fox", "Bo") == "Bö is still loading", "back, and not asked yet: " + ub._wrong("fox", "Bo")); u.request(2, "fair", [true]); ok(ub._wrong("fox", "Bo") == "", "they do not mind any more"); u.leave(2); ok(ub._wrong("fox", "Bo") == "", "nor when they are gone")
	b.take({shuns = 5}); b.take({shuns = [5, "Cy", [], "x".repeat(9000)]}); ok(b._shuns.has("Cy") and b._shuns.size() <= 2, "strange saves: %s" % [b._shuns.size()]); q = eden_(["A", "★"]); s = q[0]; b = q[2]; s.request(2, "fair", [false]); ok(b._wrong("fox", "Star") == "" and b._wrong("fox", "★") != "", "a name without letters")
	# into the next garden, whether they are there or not
	q = eden_(["A", "Bö", "Cy"]); s = q[0]; s.request(2, "fair", [false]); s.request(3, "fair", [false]); s.leave(2); var n: Beasts = s.parts.flood.heir().parts.beasts; ok(n._wrong("fox", "Fat Bo") == "Bö would rather not be a beast" and n._wrong("fox", "Cy") != "", "still so in the next garden")
## While no kind has a name one of them comes to somebody in the open, over real ground, and waits there to be asked. Then no other comes.
func test_beast_first() -> void:
	var q := eden_(["A", "B"], "lamb", 3); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var o: Vector2 = q[4]; for id in all_beasts(b.herd): b.herd.remove(id)
	s.players[2].pos = s.terrain.at(Vector2(-600, 0)); s.players[2].dead = 1e9; s.clock = 0.32; s.parts.land.fix(1.0); p.pos = s.terrain.at(o)
	var by := func() -> Array: return Array(b.herd.near(p.p2(), Data.HERD.name))
	var t := 0.0
	while t < 200.0 and by.call().is_empty(): run(s, 1.0); t += 1.0
	run(s, 6.0); var l: Array = by.call(); ok(t > 50.0 and t < 200.0 and l.size() == 1, "one has come after %.0f s: %s" % [t, l]); if l.is_empty(): return
	var id: int = l[0]; var far := beast_at(b.herd, id).distance_to(o); ok(far > 3.0 and far < 5.0 and b.herd.row(id)[0] != beast("lion"), "%.1f m from them" % far)
	p.moving = true; p.run = true; p.pos = s.terrain.at(o.lerp(beast_at(b.herd, id), 0.6)); run(s, 10.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "somebody who runs up to it does not scare it"); p.run = false; p.moving = false
	s.request(1, "name_ask", [id]); run(s, 10.0); s.request(1, "name_give", [Beasts.KINDS[int(b.herd.row(id)[0])], "Kevin"]); ok(b.given.size() == 1, "it has a name: %s" % [b.given]); run(s, 1.0); ok(not b._meets(p), "nobody is looked for any more"); p.run = true; p.moving = true; run(s, 4.0); ok(beast_at(b.herd, id).distance_to(p.p2()) > 10.0, "and it is as shy as the others"); p.run = false; p.moving = false
	b.given.clear(); ok(b._meets(p), "in the open")
	# who is not to be looked for
	var no := func(what: String, on: Callable, off: Callable) -> void: on.call(); ok(not b._meets(p), what); off.call(); ok(b._meets(p), "after that again: " + what)
	no.call("a raid", func(): s.raid = {t = 9.0}, func(): s.raid = {}); no.call("a question about rest", func(): s.parts.sabbath.phase = "ask", func(): s.parts.sabbath.phase = ""); no.call("fallen", func(): p.dead = 9.0, func(): p.dead = 0.0); no.call("driving", func(): p.vehicle = 9, func(): p.vehicle = 0)
	no.call("on a shoulder", func(): p.on = -2, func(): p.on = 0); no.call("in a room", func(): p.inside = true, func(): p.inside = false); no.call("loading", func(): p.fair = false, func(): p.fair = true); p.fair = false; p.out = true; ok(b._meets(p), "whoever stays out of pranks may name a beast"); p.fair = true; p.out = false
	var g: Games = s.parts.games; no.call("in a game", func(): g.phase = "run"; g.who[1] = {}, func(): g.phase = ""; g.who.clear()); var plague: Plagues = s.parts.plagues; for omen in [true, false]: no.call("a plague, announced: %s" % omen, func(): plague.begin("darkness", omen), func(): plague.finish(false))
## No wild one walks through a crawler, whether it works or stands, and not through one 77 m long.
func test_beast_hulls() -> void:
	for sub in ["behemoth", "leviathan", ""]: for works in [true, false]:
		var q := eden_(["A"], "ass", 1); var s: Sim = q[0]; var b: Beasts = q[2]; var o: Vector2 = q[4]; for id in all_beasts(b.herd): b.herd.remove(id)
		b.given.ass = ["Bill", "A", 1]; var e := s.spawn("harvester", o, sub); e.hp = 1e6; e.maxhp = 1e6; e.quiet = 1e9; e.dig = works; var half: Vector2 = Data.GIANTS[sub].half if sub else Data.FRUIT.hulls.harvester; s.players[1].pos = s.terrain.at(o + Vector2(60, 60)); b.tick(0.3)
		var ids := []; for k in 8: ids.append(b.herd.spawn(k, o + Vector2(half.x + 1.0 + k * 0.2, (k - 4) * half.y * 0.25), 1))
		var inside := {}; for i in 200:
			b.tick(0.2); if i < 20: continue
			for id in ids: var d := beast_at(b.herd, id) - o; if b.herd.row(id) and absf(d.x) < half.x and absf(d.y) < half.y: inside[id] = i
		ok(inside.is_empty(), "%s, %s: in its hull %s" % [sub if sub else "harvester", "at work" if works else "standing", inside])
## What is said of a beast is what the rules do.
func test_beast_words() -> void:
	ok(Data.BEASTS.ass.say.contains(" %d " % Data.HELPS.ass) and Data.BEASTS.hare.say.contains(" %d " % Data.HELPS.hare), "%s, %s" % [Data.BEASTS.ass.say, Data.BEASTS.hare.say]); ok(Data.BEASTS.values().all(func(d): return (d.say % "100% %d Bob").begins_with("100% %d Bob follows you")), "and a name goes in")
func test_tame() -> void:
	var q := eden_(["A", "B"], "lamb", 3); var s: Sim = q[0]; var b: Beasts = q[2]; var id: int = q[3]; var p: Sim.P = s.players[1]; var go := func() -> bool: s.request(1, "tame", [id]); return b.mine.has(1)
	p.pack = {raw_spice = 5}; ok(not go.call(), "it has no name"); b.given.lamb = ["Kevin", "B", 1]; p.pack = {raw_spice = 4}; ok(not go.call() and p.pack.raw_spice == 4, "4 are not enough")
	p.pack = {raw_spice = 5}; p.pos = s.terrain.at(beast_at(b.herd, id) + Vector2(7, 0)); ok(not go.call() and p.pack.raw_spice == 5, "too far"); p.pos = s.terrain.at(beast_at(b.herd, id) + Vector2(3, 0)); p.vehicle = 9; ok(not go.call(), "not from a seat"); p.vehicle = 0
	ok(go.call() and p.pack.is_empty() and s.slow_state().parts.beasts.tame == {1: [id, "lamb"]} and told_(q[1], "toast")[-1] == ["toast", [Data.BEASTS.lamb.say % "Kevin", "good"], 1], "tamed: %s" % [s.slow_state().parts.beasts])
	p.pack = {raw_spice = 9}; s.request(1, "tame", [id + 1]); ok(b.mine[1] == id and p.pack.raw_spice == 9, "one each"); s.players[2].pos = p.pos; s.players[2].pack = {raw_spice = 9}; s.request(2, "tame", [id]); ok(not b.mine.has(2) and s.players[2].pack.raw_spice == 9, "nobody takes another's")
	var own := func(t: Sim) -> int: var h: NativeHerd = t.parts.beasts.herd; return all_beasts(h).filter(func(i): return h.row(i)[5] == 1.0).size()
	s.leave(1); ok(own.call(s) == 0 and b.mine.is_empty() and b.tame == {A = "lamb"}, "gone with them"); p = s.join(1, "A"); run(s, 1.0); ok(own.call(s) == 1 and beast_at(b.herd, b.mine[1]).distance_to(p.p2()) < 5.0, "back with them, once")
	var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); u.raid_t = 1e9; p = u.join(1, "A"); run(u, 1.0); ok(own.call(u) == 1 and u.parts.beasts.herd.row(u.parts.beasts.mine[1])[0] == beast("lamb"), "and after a save")
	# the night
	b = u.parts.beasts; var bed := Vector2i(20, 20); for x in range(8, 40): if u.fac.can_place("bed", Vector2i(x, 12)) == "": bed = Vector2i(x, 12); break
	var k := u.fac.add("bed", bed, 0); u.beds.A = k.id; p.pos = u.terrain.at(k.center() + Vector2(6, 0)); u.clock = 0.9; run(u, 30.0); var at := beast_at(b.herd, b.mine[1]); ok(at.distance_to(k.center()) < 2.5 and b.herd.row(b.mine[1])[4] == 4.0, "it lies by the bed: %.1f m" % at.distance_to(k.center()))
	u.clock = 0.3; p.pos = u.terrain.at(k.center() + Vector2(14, 0)); run(u, 8.0); ok(beast_at(b.herd, b.mine[1]).distance_to(p.p2()) < 5.0, "up in the morning")
	# who lies dead or sits somewhere is waited for
	id = b.mine[1]; at = beast_at(b.herd, id); p.dead = 50.0; p.pos += Vector3(40, 0, 0); run(u, 5.0); ok(beast_at(b.herd, id).distance_to(at) < 0.1 and b.herd.row(id)[4] == 4.0, "it lies where they fell"); p.dead = 0.0; p.on = 77; ok(not b.afoot(p), "not in a belly"); p.on = -2; u.players[2] = Sim.P.new(); ok(b.afoot(p), "over a friend's shoulder it can come along"); u.players.erase(2); p.on = 0; run(u, 8.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "and comes again")
	u.request(1, "send_off", []); ok(b.mine.is_empty() and b.tame.is_empty() and b.herd.row(id)[5] == 0.0, "wild again")
## A bed in the open for the first of them, and night.
func night_(s: Sim, near: Vector2) -> Factory.B:
	var at := Vector2i((near / 2.0).floor()); while s.fac.at(at) != null: at.x += 1
	var k := s.fac.add("bed", at, 0); s.beds.A = k.id; s.clock = 0.9; return k
func test_errand_night() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, "dove", "Coo"); var o := Data.erg_center(0); for i in 24: var c := Data.erg_center(0) + Vector2.from_angle(i) * i * 4.0; if s.spice.nat.richest(c, 150.0).distance_to(c) > 60.0: o = c; break
	var k := night_(s, o)
	p.pos = s.terrain.at(k.center() + Vector2(5, 0)); run(s, 20.0); var lies := func() -> bool: return b.herd.row(id)[4] == 4.0 and beast_at(b.herd, id).distance_to(s.fac.all[s.beds.A].center()) < 2.5
	ok(lies.call(), "asleep"); var best := s.spice.nat.richest(p.p2(), 150.0); s.request(1, "scout", []); var near := 1e9; for i in 250: s.tick(); p.water = 100.0; near = minf(near, beast_at(b.herd, id).distance_to(best))
	ok(near < 6.0, "it gets up and goes there: %.1f m" % near); run(s, 25.0); ok(lies.call(), "and lies down again: %s" % [b.herd.row(id)])
	# nobody waits for it any more
	run(s, 11.0); s.request(1, "scout", []); run(s, 1.0); p.dead = 30.0; run(s, 2.0); var at := beast_at(b.herd, id); run(s, 8.0); ok(beast_at(b.herd, id).distance_to(at) < 0.1 and at.distance_to(best) > 20.0, "it stays where it is when they fall"); p.dead = 0.0; s.clock = 0.4; p.pos = s.terrain.at(k.center() + Vector2(5, 0)); near = 1e9
	run(s, 6.0); for i in 100: s.tick(); near = minf(near, beast_at(b.herd, id).distance_to(p.p2()))
	ok(near < 5.0 and beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "and with them afterwards")
	# the fox, abed when its time comes
	q = eden_(["A"]); s = q[0]; b = q[2]; p = s.players[1]; id = own_(s, 1, "fox", "Todd"); k = night_(s, q[4]); p.pos = s.terrain.at(k.center() + Vector2(5, 0)); run(s, 20.0); b._found.A = 291.0; var far := 0.0; for i in 100: s.tick(); far = maxf(far, beast_at(b.herd, id).distance_to(k.center()))
	ok(far > 15.0 and p.load() > 0, "it runs %.1f m ahead and finds something" % far)
## Lion and lamb stay with whoever defends the base at night.
func test_raid_night() -> void:
	for kind in ["lion", "lamb"]:
		var q := eden_(["A"], "hart", 3); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, kind, "Leo"); var k := night_(s, q[4]); p.pos = s.terrain.at(k.center() + Vector2(10, 0)); run(s, 20.0); ok(b.herd.row(id)[4] == 4.0 and beast_at(b.herd, id).distance_to(k.center()) < 2.5, "%s sleeps" % kind)
		s.raid = {house = 0, state = "warn", t = 1e9, ang = 0.0, budget = 1.0, lost = 0}; run(s, 6.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 4.0, "%s is up: %.1f m" % [kind, beast_at(b.herd, id).distance_to(p.p2())]); var lying := all_beasts(b.herd).filter(func(i): return b.herd.row(i)[4] == 4.0); ok(lying.is_empty(), "nobody lies down: %d do" % lying.size())
		p.dead = 1e3; run(s, 2.0); ok(b.herd.row(id)[4] == 0.0, "nor beside the fallen"); p.dead = 0.0; s.raid = {}; run(s, 12.0); ok(b.herd.row(id)[4] == 4.0 and beast_at(b.herd, id).distance_to(k.center()) < 2.5, "%s lies down again" % kind)
## Beside somebody who kneels with the price in the pack, a wild one that has a name stands still. It goes on when they get up.
func test_beast_waits() -> void:
	var q := eden_(["A"], "hare", 1); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; b.given.hare = ["Hop", "A", 1]; var id := [0]
	var walk := func(sec: float) -> float:
		var from := beast_at(b.herd, id[0]); for i in roundi(sec * 10.0): p.stamp = s.time; s.tick()
		return from.distance_to(beast_at(b.herd, id[0]))
	var near := func() -> void: s.request(1, "send_off", []); id[0] = b.bring("hare", p.p2() + Vector2(0, 1.5), 1)
	for how in [["kneels", 15, 5, true, true], ["stands", 0, 5, true, false], ["has too little", 15, 4, true, false], ["it has no name", 15, 5, false, false]]:
		near.call(); p.anim = how[1]; p.pack = {raw_spice = how[2]}; b.given = {hare = ["Hop", "A", 1]} if how[3] else {}; var m: float = walk.call(3.0); ok((m < 0.05) == how[4], "%s: %.2f m" % [how[0], m])
	near.call(); p.anim = 15; p.pack = {raw_spice = 5}; b.given.hare = ["Hop", "A", 1]; walk.call(4.0); s.request(1, "tame", [id[0]]); ok(b.mine.get(1) == id[0], "and is theirs"); p.anim = 0; near.call(); p.pack = {raw_spice = 5}; p.anim = 15; walk.call(1.0); p.anim = 0; ok(walk.call(3.0) > 1.0, "up again: it goes on")
	ok(Beasts.many("Kevin") == "Kevins" and Beasts.many("José") == "Josés" and Beasts.many("צבי") == "צבי" and Beasts.many("") == "", "an s after our letters")
## Golden tracks and beasts: they walk over the track as over a stream and never stand on one for long. Out of the way of a chariot they step
## aside, wild or tame, and nobody throws them. Whoever sits on one leaves their beast where it is.
func test_beast_chariot() -> void:
	var q := line(["A", "B"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; var b: Beasts = s.parts.beasts; ok(id > 0, "a chariot"); if not id: return
	s.storm_t = 1e9; s.rogue_t = 1e9; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); var most := 0.0; var under := 0; var met := 0; var p: Sim.P = s.players[1]; s.players[2].pos = s.terrain.at(Vector2(600, 600)); p.pack = {}
	b._open(); var pet := b.bring("ass", Vector2(56, 81), 1); b.given.ass = ["Bill", "A", 1]; p.pos = s.terrain.at(Vector2(56, 83)); p.pack = {raw_spice = 5}; s.request(1, "tame", [pet]); ok(b.mine.get(1) == pet, "somebody's ass on the track")
	var i := 0; for t in 600:
		var place := Vector2(48 + i * 3, 81); if t > i * 60 and place.distance_to(s.ents[id].pos) > 25.0: b.herd.spawn(i % 8, place, 1); i += 1
		p.stamp = s.time; s.tick(); var e: Sim.Ent = s.ents[id]; if absf(e.hopper) < 0.5: continue
		most = maxf(most, absf(e.hopper)); for n in c.of(id).carts + 1: var car: Vector3 = s.fac.rails.car(id, n); for one in b.herd.near(Vector2(car.x, car.y), 9.0): met += 1; under += int(beast_at(b.herd, one).distance_to(Vector2(car.x, car.y)) < 1.4)
	ok(most > 5.0 and met > 20 and under == 0, "%.1f m/s, near %d times, under it %d times" % [most, met, under]); ok(b.mine.get(1) == pet, "still theirs")
	p.pos = s.terrain.at(Vector2(56, 74)); run(s, 5.0); var from := beast_at(b.herd, pet); ok(from.y < 80.0, "over the track to them: %s" % from); while absf(s.ents[id].hopper) > 0.0: s.tick()
	p.pos = s.terrain.at(s.ents[id].pos + Vector2(0, 2)); run(s, 3.0); s.request(1, "chariot_ride", [id, 0]); ok(p.on == id, "aboard"); from = beast_at(b.herd, pet); run(s, 5.0); ok(beast_at(b.herd, pet).distance_to(from) < 4.0 and p.p2().distance_to(from) > 8.0, "it waits: %.1f m, %.1f m" % [beast_at(b.herd, pet).distance_to(from), p.p2().distance_to(from)])
## Built upon, or with another bed: it does not stay where it was.
func test_beast_moves() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, "lamb", "Kevin"); run(s, 4.0); var at := beast_at(b.herd, id); p.moving = false
	s.fac.add("smelter", Vector2i((at / 2.0).floor()), 0); run(s, 0.5); var on := beast_at(b.herd, id); ok(s.fac.nat.id_at(int(floorf(on.x / 2.0)), int(floorf(on.y / 2.0))) == 0 and on.distance_to(at) < 8.0, "out of the machine at once: %s, %s" % [at, on])
	var k := night_(s, p.p2() + Vector2(0, 14)); run(s, 15.0); ok(beast_at(b.herd, id).distance_to(k.center()) < 2.5, "by the bed"); var l := night_(s, k.center() + Vector2(14, 0)); run(s, 15.0); on = beast_at(b.herd, id); ok(l.id != k.id and on.distance_to(l.center()) < 2.5, "by the new one the same night: %.1f m" % on.distance_to(l.center()))
	s.fac.add("crate", Vector2i((on / 2.0).floor()), 0); run(s, 4.0); at = beast_at(b.herd, id); ok(at.distance_to(on) > 0.5 and at.distance_to(l.center()) < 2.5 and b.herd.row(id)[4] == 4.0, "on another side of it: %.1f m" % at.distance_to(l.center()))
# ---------------------------------------------------------------- beasts on the day of rest
## Works rest, so the fox does not search, and afterwards it goes on where it was. The beasts themselves live on, and one may be named and tamed.
func test_beast_sabbath() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var b: Beasts = q[2]; var said: Array = q[1]; var p: Sim.P = s.players[1]; var fox := own_(s, 1, "fox", "Todd"); own_(s, 2, "ass", "Bill"); s.raid_t = 1e9; b._found.A = 299.0
	s.parts.sabbath.begin(); said.clear(); var wild := all_beasts(b.herd).filter(func(i): return b.herd.row(i)[5] == 0.0); var from := {}; for i in wild: from[i] = beast_at(b.herd, i)
	run(s, 60.0); ok(b._found.A == 299.0 and p.pack.is_empty() and told_(said, "toast").is_empty(), "the fox rests, too: %s %s" % [b._found, p.pack]); ok(s.pack_max(s.players[2]) == 180, "and the ass carries what it carried")
	ok(wild.any(func(i): return b.herd.row(i) and beast_at(b.herd, i).distance_to(from[i]) > 2.0), "the others walk and graze"); p.pos += Vector3(20, 0, 0); run(s, 6.0); ok(beast_at(b.herd, fox).distance_to(p.p2()) < 6.0, "and their own come along")
	var one := b.bring("lamb", s.players[2].p2() + Vector2(0, 2), 1); s.request(2, "send_off", []); s.request(2, "name_ask", [one]); s.request(2, "name_give", ["lamb", "Kevin"]); s.players[2].pack = {raw_spice = 5}; s.request(2, "tame", [one]); ok(b.given.lamb[0] == "Kevin" and b.tame.B == "lamb", "named and tamed on the seventh day: %s" % [b.tame])
	s.parts.sabbath._end(true); run(s, 3.0); ok(p.load() >= 3, "after the rest it finds what it was about to find: %s" % [p.pack])
## Who plays has nothing from their beast, and it says nothing about them: it waits where they left it, until they stand there again.
func test_beast_games() -> void:
	for g: String in ["race", "derby", "hide"]:
		var s := seventh(3); s.storm_t = 1e9; s.raid_t = 1e9; var b: Beasts = s.parts.beasts; b._open(); var o := open_ground(s, Vector2(200, 0), 30.0); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(o + Vector2(p.peer * 2, 0))
		var hart := own_(s, 1, "hart", "Bucky"); own_(s, 2, "lamb", "Kevin"); var wild := b.bring("ass", s.players[3].p2() + Vector2(0, 2), 1); run(s, 3.0); s.request(3, "name_ask", [wild]); ok(b.asks.has("ass"), "C is finding a name")
		var was := {}; for q in b.mine: was[q] = beast_at(b.herd, b.mine[q])
		var at := places_(s); var games := play(s, g); ok(b.asks.is_empty(), g + ": the field is gone"); run(s, 3.0); ok(s.players[1].p2().distance_to(o) > 60.0, "far away"); ok(b.mine.keys().all(func(q): return beast_at(b.herd, b.mine[q]).distance_to(was[q]) < 4.0), "%s: they wait where they were" % g)
		var p: Sim.P = s.players[1]; ok(not b.afoot(p) and b._scares().size() % 3 == 0, "nobody is on foot there")
		if g == "race": var l := Array(b._scares()); var reach := range(2, l.size(), 3).map(func(i): return l[i]).filter(func(x): return x != Data.FRUIT.hulls.wreck.y + Data.FEARS.hull); ok(reach.size() > 0 and reach.all(func(x): return x == Data.FEARS.wheels), "a young serpent is no more than a wheel: %s" % [l])
		if g == "hide":
			var three: Sim.P = s.players[3]; s.request(1, "send_off", []); wild = b.bring("fox", p.p2(), 1); s.request(1, "name_ask", [wild]); ok(not b.asks.has("fox"), "nobody asks for a name"); b.asks.fox = [1, 30.0]; s.request(1, "name_give", ["fox", "Todd"]); ok(not b.given.has("fox"), "nor gives one")
			b.asks.clear(); b.given.fox = ["Todd", "A", 1]; p.pack = {raw_spice = 5}; s.request(1, "tame", [wild]); ok(not b.mine.has(1) and p.pack.raw_spice == 5, "nobody tames"); var hulls := b._scares(); three.run = true; three.moving = true; ok(b._scares() == hulls, "nor does a herd that runs away tell where they run")
		games._over([]); run(s, 6.0); over_(s, at, g); for q in b.mine: ok(beast_at(b.herd, b.mine[q]).distance_to(s.players[q].p2()) < 6.0, "%s: with their people again" % g)
		ok(b.mine.get(1) == hart or g == "hide", "the same one")
## Each of them does what it is said to, and no more.
func test_help_pack() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; ok(s.pack_max(p) == Data.PACK, "120 for all"); own_(s, 1, "ass", "Bill"); ok(s.pack_max(p) == 180, "180 with an ass"); var fe: int = s.storage.ore_fe
	p.pos = s.terrain.at(s.home() + Vector2(0, 6)); s.request(1, "withdraw", ["ore_fe", 170]); ok(p.load() == 170 and s.storage.ore_fe == fe - 170, "carries 170: %d" % p.load()); s.request(1, "send_off", []); ok(s.pack_max(p) == 120 and p.load() == 170, "nothing falls out"); s.request(1, "withdraw", ["ore_fe", 10]); ok(p.load() == 170 and s.storage.ore_fe == fe - 170, "nothing more goes in")
func test_help_lamb() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; own_(s, 1, "lamb", "Kevin"); run(s, 3.0); p.hp = 50.0; p.hurt_t = 1e4; s.parts.land.fix(0.0); p.land = 0.0
	var had := p.hp; run(s, 10.0); ok(absf(p.hp - had - 30.0) < 2.0, "mends at rest: %.1f" % p.hp); p.moving = true; had = p.hp; run(s, 10.0); ok(absf(p.hp - had) < 0.1, "not while walking: %.1f" % p.hp)
	p.moving = false; p.hp = 99.0; run(s, 5.0); ok(p.hp == Data.PLAYER_HP, "to the full"); b.herd.remove(b.mine[1]); p.hp = 50.0; run(s, 5.0); ok(p.hp == 50.0, "nor from afar")
func test_help_fox() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var said: Array = q[1]; var p: Sim.P = s.players[1]; own_(s, 1, "fox", "Todd"); s.level = 2; said.clear(); var where: Vector3 = p.pos; var got := []
	for i in 15010: p.water = 100.0; p.hp = 100.0; s.tick(); if p.pack: got.append(p.pack.duplicate()); p.pack = {}
	ok(got.size() == 5 and got.all(func(x): return x in [{ore_fe = 3}, {ore_cu = 3}, {gear = 19}]), "five finds in 1500 s: %s" % [got]); ok(told_(said, "toast").filter(func(x): return x[1][0].begins_with("Todd brought ")).size() == 5, "and says so")
	p.pack = {plate = 119}; for i in 3010: p.water = 100.0; s.tick()
	ok(p.load() == 120, "no more than fits: %s" % [p.pack]); b.given.clear(); p.pack = {}; said.clear(); b._found.A = 299.0; run(s, 2.0); ok(told_(said, "toast").any(func(x): return x[1][0].begins_with("Your beast brought ")), "without a name, too: %s" % [told_(said, "toast")]); b.given.fox = ["Todd", "A", 1]; p.pack = {}; p.pos = s.terrain.at(Vector2(0, 40)); for i in 4000: s.tick()
	ok(p.pack.is_empty(), "nothing at home"); p.pos = where; b._found.A = 200.0; var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(is_equal_approx(u.parts.beasts._found.A, 200.0), "it goes on where it was")
func test_help_dove() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, "dove", "Coo"); var o := Data.erg_center(0); p.pos = s.terrain.at(o + Vector2(20, 10)); var am := s.spice.nat.amounts()
	var best := Vector2.INF; var most := 0.0; for i in 65536: var c := SpiceField.center(i); if am[i] > most and c.distance_to(p.p2()) <= 150.0 and s.claims[s.spice.erg_at(c)]: most = am[i]; best = c
	run(s, 1.0); said.clear(); s.request(1, "scout", []); var l := told_(said, "scouted"); ok(l.size() == 1 and l[0][2] == 1 and s.spice.amount_at(l[0][1][0]) >= most * 0.999, "the richest: %s, %s is it" % [l, best]); s.request(1, "scout", []); ok(told_(said, "scouted").size() == 1, "not twice at once")
	run(s, best.distance_to(p.p2()) / 11.0 + 3.0); ok(beast_at(b.herd, id).distance_to(best) < 6.0, "it is there: %.1f m" % beast_at(b.herd, id).distance_to(best)); run(s, 25.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "and back: %.1f m" % beast_at(b.herd, id).distance_to(p.p2()))
	p.pos = s.terrain.at(Vector2(0, 0)); var far := s.spice.nat.richest(Vector2.ZERO, 5.0); said.clear(); s.request(1, "scout", []); ok(not far.is_finite() and told_(said, "scouted").size() == 1, "an answer always"); var c0 := s.claims.duplicate(); c0.fill(false); s.spice.set_claims(c0); ok(not s.spice.nat.richest(o, 150.0).is_finite(), "nothing on fields that are not ours")
## Something serpents hear, always in one place.
class Loud_ extends Part:
	var at := Vector2.ZERO
	func noises() -> Array: return [[at, 1e4, 0]]
func test_help_raven() -> void:
	var q := eden_(["A"], "raven", 1); var s: Sim = q[0]; var said: Array = q[1]; var p: Sim.P = s.players[1]; own_(s, 1, "raven", "SERPENT"); var o := Data.erg_center(0); p.pos = s.terrain.at(o); var loud := Loud_.new(); loud.at = o; s.add_part("loud", loud); run(s, 1.0); said.clear()
	var e := s.spawn_worm(o, false, true); var cried := -1.0; var rose := -1.0
	for i in 900:
		p.hp = 100.0; p.water = 100.0; s.tick(); if cried < 0.0 and told_(said, "toast").any(func(x): return "cries out" in x[1][0]): cried = s.time
		if e.state == "emerge": rose = s.time; break
	ok(cried > 0.0 and rose - cried > 6.9 and rose - cried < 9.1, "%.1f s before it is there" % (rose - cried)); ok(told_(said, "toast").filter(func(x): return "cries out" in x[1][0]) == [["toast", ["SERPENT cries out. A serpent is under you", "bad"], 1]] and told_(said, "fx").filter(func(x): return x[1][0] == "raven").size() == 1, "once")
	s.ents.erase(e.id); loud.at = o + Vector2(-200, 0); s.spawn_worm(loud.at); said.clear(); run(s, 40.0); ok(told_(said, "toast").all(func(x): return not "cries out" in x[1][0]), "not for one far away")
func test_help_hare() -> void:
	for name in ["Ears", "Mr. Ears", "a \"b\" c"]:
		var q := eden_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; own_(s, 1, "hare", name); s.level = 3; s.parts.wrath.full_of[1] = 1000.0; s.raid_t = 100.0; said.clear(); var at := []; var t0 := s.time
		for i in 1300: s.tick(); s.players[1].water = 100.0; at.append_array(told_(said, "toast").filter(func(x): return "pricks up" in x[1][0]).map(func(x): return [s.time - t0, x])); said.clear()
		ok(at.size() == 1 and absf(at[0][0] - 40.0) < 2.0, "a minute before the raid, once: %s" % [at]); ok(not s.raid.is_empty(), "there it is"); if at.size() == 1: ok(at[0][1] == ["toast", [name + " pricks up its ears. A raid in 60 seconds", "bad"], 1], "whole on screen, whatever the name: %s" % [at])
	# in the darkness nobody comes, and what is left of the time is told when it is light again
	var q := eden_(["A"]); var s: Sim = q[0]; var said: Array = q[1]; own_(s, 1, "hare", "Hop"); s.level = 4; var heard := func() -> Array: var l := told_(said, "toast").filter(func(x): return "pricks up" in x[1][0]).map(func(x): return x[1][0].get_slice("raid in ", 1)); said.clear(); return l
	s.parts.wrath.coming = 1; s.raid_t = 25.0; said.clear(); run(s, 1.5); var first: Array = heard.call(); ok(first.size() == 1 and int(first[0]) in [24, 25], "tamed late: %s" % [first])
	s.parts.plagues.begin("darkness"); run(s, 60.0); ok(heard.call().is_empty() and s.raid.is_empty(), "no raid in the darkness, and no word of one"); s.parts.plagues.finish(true); run(s, 1.5); var then: Array = heard.call(); ok(then.size() == 1 and int(then[0]) in range(20, 25), "then with the seconds that are left: %s" % [then])
## Wild ones keep away from the locusts, theirs stay beside them.
func test_beast_locusts() -> void:
	for swarm in [false, true]:
		var q := eden_(["A"], "ass", 4); var s: Sim = q[0]; var b: Beasts = q[2]; var o: Vector2 = q[4]; s.parts.land.fix(1.0); s.clock = 0.4; s.level = 4; s.raid_t = 1e9; var dog := own_(s, 1, "hare", "Hop"); var wild := all_beasts(b.herd).filter(func(id): return id != dog)
		if swarm: s.parts.plagues.begin("locusts"); s.parts.plagues._fly(o, o)
		run(s, 12.0); var far: Array = wild.filter(func(id): return b.herd.row(id)).map(func(id): return roundi(beast_at(b.herd, id).distance_to(o))); ok(far.size() == 4 and (far.min() >= Data.PLAGUE.locusts.wide if swarm else far.min() < 12), "swarm %s: metres from its middle %s" % [swarm, far]); ok(beast_at(b.herd, dog).distance_to(s.players[1].p2()) < 8.0, "the tame one stays")
func test_help_lion() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var p: Sim.P = s.players[1]; var foes := func(lion: bool) -> Dictionary:
		var hits := {}; var L := []; for i in 5: var e := s.spawn("enemy", p.p2() + Vector2.from_angle(i * TAU / 5.0) * 5.0, "raider"); e.state = "walk"; e.maxhp = 1e6; e.hp = 1e6; L.append(e)
		var was := {}
		for i in 90:
			s.tick(); p.hp = 100.0; p.water = 100.0
			for e: Sim.Ent in L:
				if e.state != was.get(e.id, "walk"): hits.get_or_add(e.id, []).append(e.state)
				was[e.id] = e.state
		for e: Sim.Ent in L: s.ents.erase(e.id)
		return hits
	var all: Dictionary = foes.call(false); ok(all.size() == 5 and all.values().all(func(x): return x[0] == "wind"), "they strike at once: %s" % [all]); own_(s, 1, "lion", "Leo"); run(s, 2.0); q[1].clear(); all = foes.call(true)
	ok(all.size() == 5 and all.values().all(func(x): return x[0] == "stagger" and x.count("stagger") == 1 and x.has("wind")), "each loses its first blow and no other: %s" % [all]); var n := told_(q[1], "fx").filter(func(x): return x[1][0] == "lion").size(); ok(n >= 1 and n <= 3, "it roars %d times" % n)
	run(s, 2.0); ok(s.parts.beasts.shy.is_empty(), "forgotten"); p.pos = s.terrain.at(p.p2() + Vector2(0, 14)); s.parts.beasts.herd.remove(s.parts.beasts.mine[1]); all = foes.call(true); ok(all.values().all(func(x): return x[0] == "wind"), "not without it")
	# at a building it is the same
	s.request(1, "send_off", []); own_(s, 1, "lion", "Leo"); var o := p.p2() + Vector2(0, 7); var w := s.fac.add("crate", Vector2i((o / 2.0).floor()) + Vector2i(1, 0), 0); w.hp = 1e6; var e := s.spawn("enemy", w.center() - Vector2(1.6, 0), "saboteur"); e.hp = 1e6; e.maxhp = 1e6; e.state = "walk"; var seen := []; var hp0: float = w.hp
	for i in 80: s.tick(); p.hp = 100.0; p.water = 100.0; if seen.is_empty() or seen[-1] != e.state: seen.append(e.state)
	ok(seen.find("stagger") >= 0 and seen.find("wind") > seen.find("stagger") and seen.count("stagger") == 1 and e.dist < 0.5, "nor the first blow at a building: %s" % [seen]); ok(w.hp < hp0, "the second lands")
## A packet by hand, see `row` in native/src/herd.rs. l: [id, kind, x, z, yaw, gait, height] each.
func told_herd_(ms: int, l: Array) -> PackedByteArray:
	var b := PackedByteArray(); b.resize(4 + l.size() * 10); b.encode_u32(0, ms & 0xffffffff)
	for i in l.size(): var r: Array = l[i]; var o := 4 + i * 10; b.encode_u16(o, r[0]); b[o + 2] = r[1]; b.encode_u16(o + 3, roundi((r[2] + 1024.0) * 32.0)); b.encode_u16(o + 5, roundi((r[3] + 1024.0) * 32.0)); b[o + 7] = posmod(roundi(r[4] / TAU * 256.0), 256); b[o + 8] = r[5]; b[o + 9] = roundi(r[6] * 10.0)
	return b
## What a player sees of the beasts: they walk smoothly however unevenly they are told of, a quarter of a second late, also while the host's clock turns over.
func test_herd_view() -> void:
	var ground := Terrain.new(5); var land := ground.nat; var v := NativeHerdView.new(); seed(9); var dt := 1.0 / 60.0; var from := 4294967296 - 3000; var o := Data.erg_center(0); var now := 0.0; var due := []; var most := 0.0; var late := Vector2(9, 0); var was := Vector2.INF; var turned := 0.0; var legs := 0.0; var phase := -1.0
	for i in 60: due.append([i * 0.2 + randf() * 0.06, i * 0.2])
	for f in 600:
		now += dt; while due and due[0][0] <= now: var t: float = due.pop_front()[1]; v.heard(told_herd_(from + roundi(t * 1000.0), [[7, 1, o.x + 1.2 * t, o.y, -PI / 2.0, 2, 0.0], [9, 4, o.x, o.y + 5.0, 0.0, 5, 6.0]] if t < 8.0 else [[7, 1, o.x + 1.2 * t, o.y, -PI / 2.0, 2, 0.0]]))
		var bits := v.step(dt, land); var s := v.seen(); if now < 1.5: continue
		ok(s.size() == (12 if now < 8.3 else (s.size() if now < 9.4 else 6)) and bits == (18 if s.size() == 12 else 2), "who is there after %.2f s: %s, %d" % [now, s, bits]); var at := Vector2(s[2], s[4]); var by := now - (at.x - o.x) / 1.2; late = Vector2(minf(late.x, by), maxf(late.y, by))
		if was.is_finite(): most = maxf(most, was.distance_to(at)); ok(at.x >= was.x, "never back")
		was = at; ok(s[0] == 7.0 and s[1] == 1.0 and s[5] == 0.0 and absf(s[3] - land.height(at.x, at.y)) < 0.25, "on the ground"); var c := v.buffer(1).slice(0, 16); var q := fposmod(c[12], 1.0)
		if phase >= 0.0: turned += fposmod(q - phase, 1.0)
		phase = q; legs = c[13]; if s.size() == 12: ok(absf(s[9] - land.height(s[8], s[10]) - 6.0) < 0.2 and v.buffer(4)[15] > 1.95, "a bird in the air: %s" % [s])
	ok(most < 0.05, "no jumps: %.3f m" % most); ok(late.x > 0.2 and late.y < 0.35, "%.2f to %.2f s behind" % [late.x, late.y]); ok(legs > 0.4 and legs < 0.8 and turned > 5.0 and turned < 25.0, "legs swing %.2f, %.1f steps in 8.5 s" % [legs, turned])
	for f in 130: v.step(dt, land)
	ok(v.seen().is_empty() and v.step(dt, land) == 0, "nobody told of it: gone")
## A line that says nothing for a second: whoever ran runs on a little, and then catches up without a leap, also when it turned away meanwhile.
func test_herd_gap() -> void:
	var ground := Terrain.new(5); var land := ground.nat; var o := Data.erg_center(0); var dt := 1.0 / 60.0
	for turn in [0.0, 1.6]: for gap in [0.5, 0.8, 1.0, 1.4]:
		var v := NativeHerdView.new(); var now := 0.0; var next := 0.0; var most := 0.0; var was := Vector2.INF; var far := 0.0; var still := 0.0
		var at := func(t: float) -> Vector2: return o + Vector2(minf(t, 3.0) * 9.0, 0) + Vector2(9, 0).rotated(turn) * maxf(t - 3.0, 0.0)
		for f in 420:
			now += dt; if now >= next: next += 0.2; if now < 3.0 or now > 3.0 + gap: var c: Vector2 = at.call(now); v.heard(told_herd_(roundi(now * 1000.0) + 5000, [[7, 0, c.x, c.y, -PI / 2.0 - (turn if now > 3.0 else 0.0), 3, 0.0]]))
			v.step(dt, land); var s := v.seen(); if now < 1.5: continue
			ok(s.size() == 6, "still there"); if s.is_empty(): break
			var q := Vector2(s[2], s[4]); if was.is_finite(): most = maxf(most, was.distance_to(q)); if now > 3.0 and now < 3.3: still = maxf(still, was.distance_to(q))
			was = q; far = q.distance_to(at.call(now - 0.25))
		ok(most < 0.55 and far < 0.6 and still > 0.1, "%.1f s, turned %.1f: %.2f m in a frame, %.2f m off in the end" % [gap, turn, most, far])
## Poses take their time, wherever they come from. Whoever is set down somewhere else does not slide there.
func test_herd_pose() -> void:
	var c := func(q: NativeHerdView) -> PackedFloat32Array: return q.buffer(7).slice(12, 16)
	var ground := Terrain.new(5); var land := ground.nat; var v := NativeHerdView.new(); var o := Data.erg_center(0); var t := 0.0; var last := PackedFloat32Array(); var most := 0.0; var gaits := [0, 1, 3, 4, 0, 4, 3]; var seen := {}; var x0 := 0.0; v.twos = 0.0
	for g in gaits.size():
		for i in 10:
			var x: float = 40.0 if g == 4 else 0.0; t += 0.2; v.heard(told_herd_(roundi(t * 1000.0), [[3, 7 | 128, o.x + x, o.y, 0.0, gaits[g], 0.0]])); for f in 12:
				v.step(1.0 / 60.0, land); var n: PackedFloat32Array = c.call(v); var at := v.seen(); if at.is_empty(): continue
				if last and absf(at[2] - x0) < 1.0: for k in range(1, 4): most = maxf(most, absf(n[k] - last[k]))
				last = n; x0 = at[2]; if t > 1.0: ok(minf(absf(at[2] - o.x), absf(at[2] - o.x - 40.0)) < 0.1, "here or there, never between: %.1f" % (at[2] - o.x))
		seen[g] = last
	ok(most < 0.11 and most > 0.03, "%.3f of a pose in a frame" % most); ok(seen[0][2] == 0.0 and seen[1][2] > 0.9 and seen[3][3] == 1.0 and seen[4][3] == 0.0 and seen[6][3] == 0.0, "each is reached: %s" % [seen]); ok(v.seen()[5] == 1.0, "somebody's")
	var many := []; for i in 36: many.append([i + 10, i % 8, o.x + i * 3.0, o.y, 0.0, 2, 0.0])
	for i in 5: v.heard(told_herd_(20000 + i * 200, many)); v.step(0.2, land)
	var us := Time.get_ticks_usec(); for i in 200: v.step(0.001, land)
	var ms := (Time.get_ticks_usec() - us) / 200000.0; ok(v.seen().size() == 36 * 6 and ms < 0.1, "36 of them: %.4f ms" % ms); print("  tick of 36 beasts shown %.4f ms" % ms)
	for bad: PackedByteArray in [PackedByteArray(), PackedByteArray([1, 2, 3]), told_herd_(30000, [[1, 200, 0, 0, 0, 77, 0]]), told_herd_(30200, [[1, 99, 0, 0, 0, 2, 0]]).slice(0, 9)]: v.heard(bad); v.step(0.02, land)
	ok(v.seen().size() % 6 == 0, "nonsense does no harm")
func test_swift() -> void:
	var q := eden_(["A", "B"], "lamb", 5); var s: Sim = q[0]; var b: Beasts = q[2]; var o: Vector2 = q[4]; for i in 30: b.bring("hare", o + Vector2(i * 14.0 - 200.0, 30), 4)
	var a: PackedByteArray = s.parts.beasts.swift(s.players[1]); ok((a.size() - 4) % 10 == 0 and a.size() > 500 and a.size() < 1200, "%d bytes" % a.size())
	for i in range(4, a.size(), 10): var at := Vector2(a.decode_u16(i + 3), a.decode_u16(i + 5)) / 32.0 - Vector2(1024, 1024); ok(at.distance_to(o) < 252.0 and at.distance_to(beast_at(b.herd, a.decode_u16(i))) < 0.05, "in its place")
	s.players[2].pos = s.terrain.at(-o * 0.9); ok(o.distance_to(s.players[2].p2()) > 500.0 and b.swift(s.players[2]).is_empty(), "nothing for who is far away"); ok(Part.new().swift(s.players[1]).is_empty() and Part.new().pack_room(s.players[1]) == 0, "other parts have none")
## What is told to those who join is theirs: the host's own client shows a name early, and the rules must not have it from there.
func test_name_own() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; b.given.hart = ["Bucky", "A", 1]; var d := b.hello(s.players[1]); ok(d.names == b.given, "told"); d.names.lamb = ["Kevin", "A", 1]; d.names.hart[0] = "Nobody"; ok(b.given == {hart = ["Bucky", "A", 1]}, "a copy: %s" % [b.given])

# ---------------------------------------------------------------- the flood
## Everything is grown, and nothing comes upon them by itself.
func ended() -> Sim:
	var s := sim(); s.level = Data.PROPHECIES.size() - 1; s.finished = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.join(1, "A"); s.join(2, "B"); return s
## The first of them calls the rain, and each says this: 0 yes, 1 not yet, -1 nothing.
func pour(s: Sim, say := [0, 0]) -> void:
	var f: Flood = s.parts.flood; for i in 80: if s.parts.votes._line or s.parts.votes._still > 0.0: s.tick()
	f._rest = 0.0; s.players[1].pos = s.terrain.at(f.table()); s.request(1, "rain", []); var i := 0
	for k in s.players:
		if say[i] >= 0: s.request(k, "vote", ["rain", say[i]])
		i += 1
	run(s, 0.2)
## A world in which it rains.
func rains() -> Sim: var s := ended(); pour(s); return s
## So late in the rain, without what would have happened until then.
func later(s: Sim, sec: float) -> void: s.parts.flood.t = sec; run(s, 1.2)
func aboard(s: Sim, p: Sim.P) -> bool: return p.on == s.parts.flood.ark and p.on > 0 and s.ents.has(p.on)
func beside(s: Sim, peer: int) -> Sim.P: var p: Sim.P = s.players[peer]; s.let_go(p); p.pos = s.terrain.at(s.parts.flood.at + Vector2.from_angle(-s.parts.flood.yaw) * 9.0); return p

func test_flood_kept() -> void:
	var s := ended(); var log := []; s.archive = func(n: String) -> String: log.append([n, s.parts.flood.phase, s.ents.size()]); return "No room"
	var said := []; s.emit = func(m, d, _p = 0): if m == "toast": said.append(d[0])
	var had := s.fac.all.size(); s.save_name = "Eden"; pour(s); ok(log.size() == 1 and log[0][0] == "Eden before the flood" and log[0][1] == 0, "written before the first drop: %s" % [log]); ok(s.parts.flood.phase == 0 and not s.ending() and s.fac.all.size() == had and s.fac.keep_out.size() == 1, "no save, no rain")
	ok("The old garden could not be kept: No room. No rain falls" in said, "and it says why")
	s.archive = func(_n: String) -> Variant: return null
	pour(s); ok(s.parts.flood.phase == 0, "no answer is no good answer")
	s.archive = func(_n: String) -> String: return ""
	pour(s); ok(s.parts.flood.phase == 1 and s.ending(), "now it rains")
	s.save_name = "E".repeat(80); log = []; s = ended(); s.save_name = "E".repeat(80); s.archive = func(n: String) -> String: log.append(n); return ""
	pour(s); ok(log[0].length() == 60 and log[0].ends_with("E before the flood"), "a long name keeps its end")
	s = sim(); s.join(1, "A"); s.request(1, "rain", []); ok(s.parts.votes.now() == null and s.parts.flood.state() == {}, "not before the last rank")
	s.finished = true; var f: Flood = s.parts.flood; ok(f.state() == {table = f.table()} and is_equal_approx(f.table().distance_to(s.parts.fruit.at), 4.0) and f.hello(s.players[1]) == f.state(), "then there is a table by the tree")
	s.players[1].pos = s.terrain.at(f.table() + (s.home() - f.table()).normalized() * 10.0); s.request(1, "rain", []); ok(s.parts.votes.now() == null, "not from afar")
	s.parts.fruit.uproot(); ok(f.table().is_finite() and f.table().distance_to(s.home()) < 60.0, "without a tree it stands near home")
## The real thing on a real disk: under its own name, never in place of another, and opened once.
func test_flood_archive() -> void:
	Saves.dir = "user://test_flood_%d/" % OS.get_process_id(); var s := ended(); s.credits = 5.0; var own := Saves.new(); var mine := own.fresh("Eden"); own.start(s, mine); own.finish(); s.save_name = mine; s.credits = 7.0
	s.archive = func(n: String) -> String: return Saves.aside(s, n)
	ok(Saves.aside(s, "Eden before the flood") == "", "kept once by somebody else"); s.credits = 9.0; var bytes := FileAccess.get_file_as_bytes(Saves.file("Eden before the flood")); pour(s); ok(s.parts.flood.phase == 1, "it rains")
	ok(FileAccess.get_file_as_bytes(Saves.file("Eden before the flood")) == bytes and Saves.exists("Eden before the flood 2"), "a name that is taken stays whose it is"); var r := Saves.open("Eden before the flood 2"); ok(r.has("sim") and r.note == "" and r.sim.credits == 9.0 and r.sim.parts.flood.phase == 0 and r.sim.finished and r.sim.fac.count.get("hatch", 0) == 0, "the garden as it was, dry")
	ok(Saves.open("Eden").sim.credits == 5.0, "the running save has its own name, and nobody wrote to it")
	var dated := func(at: String, sec: int) -> void: OS.execute("python3", ["-c", "import os,sys;os.utime(sys.argv[1],(int(sys.argv[2]),)*2)", ProjectSettings.globalize_path(at), str(sec)])
	var there := func(n: String) -> Array: return Saves.copies(n).map(func(q): return Saves.open(n, q.file).sim.credits)
	var n := "Eden before the flood 2"; var on: Sim = r.sim; var w := Saves.new(); ok(w.claim(n), "played on"); var now := int(Time.get_unix_time_from_system())
	for i in 24: dated.call(Saves.file(n), now + i * 90000 - 30 * 90000); on.credits = 100.0 + i; w.start(on, n); ok(w.finish() == "", "saved"); if i % 3 == 0: NativeSaves.pin(ProjectSettings.globalize_path(Saves.file(n)), ProjectSettings.globalize_path(Saves.shelf(n)))
	w.release(); ok(there.call(n).has(9.0), "days of play and more kept on purpose than there is room for, and the garden before the flood is still there: %s" % [there.call(n)]); ok(there.call(n).size() < 24, "the others are thinned out"); ok(not there.call("Eden").has(5.0), "only that one")
	# somebody holds the name, and a place that cannot be written
	s = ended(); s.save_name = "Nod"; var other := Saves.new(); ok(other.claim("Nod before the flood"), "held"); ok(Saves.aside(s, "Nod before the flood") == "" and not Saves.exists("Nod before the flood") and Saves.exists("Nod before the flood 2"), "another game has it open: the next name"); other.release()
	var f := FileAccess.open(Saves.dir + "wall", FileAccess.WRITE); f.close(); var old := Saves.dir; Saves.dir += "wall/"; s.archive = func(n: String) -> String: return Saves.aside(s, n)
	pour(s); ok(s.parts.flood.phase == 0, "nowhere to write: no rain"); Saves.dir = old
	pour(s); ok(s.parts.flood.phase == 1, "there is room again"); OS.execute("rm", ["-rf", ProjectSettings.globalize_path(Saves.dir)])

func test_flood_agree() -> void:
	var s := ended(); var said := []; s.emit = func(m, d, _p = 0): if m == "toast": said.append(d[0])
	pour(s, [0, 1]); ok(s.parts.flood.phase == 0 and "The table keeps its peace" in said, "one is against it"); pour(s, [0, -1]); ok(s.parts.votes.now() != null, "it waits"); run(s, 60); ok(s.parts.flood.phase == 0, "one said nothing"); pour(s, [-1, -1]); run(s, 60); ok(s.parts.flood.phase == 0, "nobody did")
	pour(s, [0, -1]); s.leave(2); run(s, 0.3); ok(s.parts.flood.phase == 1, "who left has no say")
	s = ended(); s.leave(2); pour(s, [0]); ok(s.parts.flood.phase == 1, "alone, one voice is enough")
	s = ended(); pour(s, [0, -1]); s.leave(1); s.leave(2); run(s, 61); ok(s.parts.flood.phase == 0, "nobody is there")
	# what is begun ends first
	s = ended(); said = []; s.emit = func(m, d, _p = 0): if m == "toast": said.append(d[0])
	s.parts.sabbath.begin(); pour(s); ok(s.parts.flood.phase == 0 and said.back() == "Not on the day of rest", "day of rest"); s.parts.sabbath._end(false); s.rules.plagues = true; s.parts.plagues.begin("darkness", true); pour(s); ok(s.parts.flood.phase == 0 and said.back() == "First end what is begun", "a plague is announced"); s.parts.plagues.finish(false); s.rules.plagues = false
	s.start_raid(0); pour(s); ok(s.parts.flood.phase == 0 and said.back() == "First end what is begun", "a raid"); s.raid = {}
	pour(s, [0, -1]); s.start_raid(0); run(s, 0.2); ok(s.parts.votes.of("rain") == null and s.parts.flood.phase == 0, "a raid takes the question back"); s.raid = {}; run(s, 7)
	pour(s, [0, -1]); s.parts.plagues.begin("darkness", true); s.request(2, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 0, "asked again when all have spoken"); s.parts.plagues.finish(false)
	s.players[1].dead = 5.0; s.request(1, "rain", []); s.players[1].dead = 0.0; s.players[1].vehicle = 99; s.request(1, "rain", []); s.players[1].vehicle = 0; ok(s.parts.votes.of("rain") == null, "neither fallen nor driving")

## A server on which these have played for so many hours and were last there so many days ago. The first of them is there and stands at the table.
func served(who: Array) -> Sim:
	var s := Sim.new(5); s.level = Data.PROPHECIES.size() - 1; s.finished = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.dedicated = true; s.wall = func(): return 1.8e9
	for i in who.size(): var k: String = s.join(i + 1, who[i][0], "%016x" % (i + 1)).id; s.stays[k] = [who[i][1] * 3600.0, 1.8e9 - who[i][2] * 86400.0]; if i: s.leave(i + 1)
	s.players[1].pos = s.terrain.at(s.parts.flood.table()); return s
func test_flood_crew() -> void:
	var said := []; var hear := func(s: Sim) -> void: said.clear(); s.emit = func(m, d, p = 0): if m == "toast": said.append([d[0], p])
	var s := served([["Abel", 40, 0], ["Eve", 30, 3]]); hear.call(s); pour(s, [0]); ok(s.parts.flood.phase == 0 and s.parts.votes.now() == null, "not without Eve"); ok(said == [["Not without Eve: the whole crew has to agree", 1]], "only who asks reads it: %s" % [said])
	s.join(7, "Eve", "%016x" % 2); s.request(1, "rain", []); s.request(1, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.votes.now() != null and s.parts.flood.phase == 0, "now she is asked"); s.request(7, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 1, "and both have said yes")
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); s.join(7, "Eve", "%016x" % 2); hear.call(s); pour(s, [0, -1]); s.leave(7); run(s, 0.3); ok(s.parts.flood.phase == 0 and said.any(func(q): return q[0].begins_with("Not without Eve")), "gone before she said a word: %s" % [said])
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); s.join(7, "Eve", "%016x" % 2); pour(s, [-1, -1]); s.leave(7); s.join(8, "Eve", "%016x" % 2); s.request(1, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 0, "back, but she was not asked")
	for q in [[["Eve", 0.9, 1], true, "a guest of less than an hour"], [["Eve", 1, 1], false, "an hour is enough"], [["Eve", 900, 7.1], true, "not seen for a week"], [["Eve", 900, 6.9], false, "nearly a week"]]:
		s = served([["Abel", 40, 0], q[0]]); pour(s, [0]); ok((s.parts.flood.phase == 1) == q[1], q[2])
	s = served([["Abel", 40, 0], ["Eve", 9, 1], ["Seth", 9, 1], ["Enos", 9, 1]]); hear.call(s); pour(s, [0]); ok(said[0][0].begins_with("Not without Eve, Seth and Enos:"), "three by name: %s" % [said])
	s = served([["Abel", 40, 0], ["Eve", 9, 1], ["Seth", 9, 1], ["Enos", 9, 1], ["Cainan", 9, 1], ["Jared", 9, 1]]); hear.call(s); pour(s, [0]); ok(said[0][0].begins_with("Not without Eve, Seth and 3 more:"), "a crowd is kept short: %s" % [said])
	ok(not str([s.welcome(1), s.slow_state(), s.parts.flood.state()]).contains(s.players[1].id) and not str(s.welcome(1)).contains("Cainan"), "clients hear neither who counts nor when they came")
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); s.dedicated = false; pour(s, [0]); ok(s.parts.flood.phase == 1, "where somebody plays on the machine itself one voice is enough")
	# the crew has been away for over a week, and somebody comes who has never played there
	var NO := "Somebody who has played here for an hour has to agree"
	for h in [0, 0.9]: s = served([["Lot", h, 0], ["Abel", 40, 8], ["Eve", 60, 9]]); hear.call(s); pour(s, [0]); ok(s.parts.flood.phase == 0 and s.parts.votes.now() == null and said == [[NO, 1]], "a stranger of %s h: %s" % [h, said])
	s.join(7, "Nobody"); pour(s, [0, 0]); ok(s.parts.flood.phase == 0, "nor two of them")
	s = served([["Lot", 0, 0], ["Abel", 40, 8]]); s.join(7, "Abel", "%016x" % 2); pour(s, [0, 0]); ok(s.parts.flood.phase == 1, "with one of the crew they may")
	s = served([["Lot", 0, 0], ["Abel", 40, 8]]); s.join(7, "Abel", "%016x" % 2); pour(s, [0, -1]); s.leave(7); run(s, 0.3); ok(s.parts.flood.phase == 0, "and not once he is gone again")
	s = served([["Abel", 40, 0], ["Eve", 60, 9]]); s.stays[s.players[1].id][1] -= 8 * 86400.0; pour(s, [0]); ok(s.parts.flood.phase == 1, "one who comes back after 8 days waits for nobody who is away for longer")
	s = served([["Abel", 0.5, 0], ["Eve", 0.9, 1]]); pour(s, [0]); ok(s.parts.flood.phase == 1, "nobody has the hour yet: whoever is there")
	# the same name on a new computer
	s = served([["Abel", 0, 0], ["Eve", 40, 2]]); s.folk[s.folk.keys()[1]] = ["Abel", "Abel"]; hear.call(s); pour(s, [0]); ok(said == [["Not without Abel: the whole crew has to agree. That Abel played here on another computer", 1]], "nobody waits for himself: %s" % [said])
	# a stranger who is there is asked like everybody
	s = served([["Abel", 40, 0]]); s.join(7, "Lot", "%016x" % 9); pour(s, [0, 1]); ok(s.parts.flood.phase == 0, "a guest may say no")
func test_folk_stays() -> void:
	var now := [1.8e9]; var tell := func(): return now[0]
	var s := sim(); s.wall = tell; var A := "00000000000000aa"; var a := s.join(1, "Abel", A).id; var b := s.join(2, "Eve", "00000000000000bb").id; s.join(3, "Nobody")
	run(s, 10); ok(s.stays[a][0] >= 9.0 and s.stays[a][0] <= 11.0 and s.stays[a][1] == 1.8e9 and s.stays.size() == 2, "counted: %s" % [s.stays]); s.leave(2); now[0] += 50.0; run(s, 5); ok(s.stays[b][1] == 1.8e9 and s.stays[a][1] == 1.8e9 + 50.0, "who is away stays where they were"); var had: float = s.stays[b][0]; s.join(2, "Eve", "00000000000000bb"); ok(s.stays[b][0] == had, "back, it goes on"); s.leave(2)
	s.stays[a][0] = 3599.0; ok(not s.counts(a), "not yet"); run(s, 2); ok(s.counts(a), "an hour"); ok(not s.counts(b) and not s.counts("") and not s.counts("nobody"), "the others do not")
	var u := reopened(s); ok(u.stays == s.stays, "saved")
	# older saves
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.erase("stays"); var o := Sim.from_save(d.duplicate(true)); ok(o.stays.keys() == o.folk.keys() and o.stays.values().all(func(q): return q[0] == 3600.0 and absf(q[1] - Time.get_unix_time_from_system()) < 60.0) and o.counts(b), "nobody knows how long: %s" % [o.stays]); ok(reopened(o).stays == o.stays, "only once"); var t := Time.get_unix_time_from_system() + 8 * 86400.0; o.wall = func(): return t
	ok(not o.counts(b), "and a week later it is over")
	for x in [5, {a: 5}, {a: [1]}, {a: ["x", 1.0]}, {a: [NAN, 1.0]}, {a: [1.0, INF]}, {a: [-5.0, 1.0]}]: d.stays = x; var q := Sim.from_save(d.duplicate(true)); ok(Sim.sound(d) and q.stays[a][0] == 3600.0 and is_finite(q.stays[a][1]), "strange: %s" % [x])
	d.stays = {"0123456789abcdef": [9e9, 9e9]}; ok(Sim.from_save(d.duplicate(true)).stays.keys() == d.folk.keys(), "nobody without a name")
	# strangers push out nobody who counts
	s.stays[b] = [7200.0, now[0]]; for i in 200: s.join(9, "P%d" % i, "%016x" % (4096 + i)); s.leave(9)
	ok(s.folk.has(b) and s.counts(b) and s.folk.size() == Sim.FOLK and s.stays.size() == s.folk.size(), "200 strangers came by: %d %d" % [s.folk.size(), s.stays.size()])
	for k in s.stays: s.stays[k] = [7200.0, now[0]]
	s.join(9, "Late", "%016x" % 1); ok(s.folk.size() == Sim.FOLK + 1, "all of them count: one more"); s.leave(9); now[0] += 8 * 86400.0; s.join(9, "Later", "%016x" % 2); ok(s.folk.size() == Sim.FOLK and s.folk.has(a), "a week later there is room again: %d" % s.folk.size())
	s.stays[b] = [7200.0, now[0] - 9 * 86400.0]; s.folk = {b: ["Eve", "Eve"]}; for i in 200: s.join(9, "Q%d" % i, "%016x" % (8192 + i)); s.leave(9)
	ok(s.folk.has(b) and s.folk.size() == Sim.FOLK, "nor whoever had the hour and is away for longer, while there are others")
	# in the garden after the flood everybody begins anew
	s = served([["Abel", 40, 0], ["Eve", 30, 3]]); var n: Sim = s.parts.flood.heir(); n.join(1, "Abel", "", s.players[1]); var ida: String = s.players[1].id; run(n, 5); ok(n.folk.size() == 2 and n.stays.has(ida) and n.stays[ida][0] > 3.0 and n.stays[ida][0] < 7.0 and not n.counts(ida), "from nothing, and it is counted: %s" % [n.stays]); ok(not reopened(n).folk.keys().any(func(k): return n.counts(k)), "nor after a save")
	# a clock that is wrong
	s = sim(); s.wall = tell; now[0] = 4e9; a = s.join(1, "Abel", A).id; b = s.join(2, "Eve", "00000000000000bb").id; s.stays[b][0] = 9999.0; run(s, 2); s.leave(2); now[0] = 1.8e9; run(s, 5); ok(s.counts(b) and s.stays[b][1] == 4e9, "it was far ahead and is set right: she counts"); for i in 3700: s._folk_second()
	ok(s.stays[b][1] == 1.8e9 and s.counts(b), "an hour later it is believed: %s" % [s.stays[b]]); now[0] += 8 * 86400.0; ok(not s.counts(b), "so nobody waits for her for ever")
	now[0] = 100.0; for i in 60: s._folk_second()
	now[0] = 1.8e9; s._folk_second(); ok(s.stays[b][1] == 1.8e9 and s.stays[a][1] == 1.8e9, "a machine that starts without the time forgets nothing"); s.stays[b] = [9999.0, 1.8e9]; now[0] = 4e9; ok(not s.counts(b), "far ahead she is long gone"); s._folk_second(); now[0] = 1.8e9; ok(s.counts(b), "until it is right again")
func test_flood_no() -> void:
	var s := ended(); var said := []; s.emit = func(m, d, p = 0): said.append([m, d, p])
	pour(s, [-1, 1]); s.leave(2); s.join(9, "B"); s.request(1, "vote", ["rain", 0]); s.request(9, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 0 and s.parts.votes.now() == null, "her no stays when she goes, and when she is back"); ok(told_(said, "vote_end").back()[1][2].has(["B", 1]), "and is told: %s" % [told_(said, "vote_end")])
	s = ended(); pour(s, [-1, 1]); s.request(2, "vote", ["rain", 0]); s.request(1, "vote", ["rain", 0]); run(s, 0.3); ok(s.parts.flood.phase == 1, "who is still there may think again")
	# who asks, and how often
	s = ended(); said.clear(); s.emit = func(m, d, p = 0): said.append([m, d, p])
	pour(s, [0, 1]); ok(told_(said, "vote")[0][1][1] == "A asks: shall the rain come?", "who it is: %s" % [told_(said, "vote")]); run(s, 7); said.clear(); s.players[2].pos = s.players[1].pos; s.request(2, "rain", []); ok(s.parts.votes.now() == null and told_(said, "toast") == [["toast", ["Too soon: ask again in 5 minutes", "info"], 2]], "%s" % [said])
	run(s, Data.FLOOD.pause - 60.0); said.clear(); s.request(1, "rain", []); ok(toasts_(said) == ["Too soon: ask again in a minute"], "%s" % [said]); run(s, 60); s.request(1, "rain", []); ok(s.parts.votes.now() != null, "five minutes later")
func test_flood_told() -> void:
	var s := ended(); var said := []; s.emit = func(m, d, p = 0): if m == "toast": said.append([d[0], p])
	s.archive = func(_n: String) -> String: s.kept_as = "Eden before the flood 2"; return ""
	pour(s); ok(said.has(["The old garden is kept as \"Eden before the flood 2\"", 1]) and said.has(["A keeps the old garden as \"Eden before the flood 2\"", 2]), "each reads where it is: %s" % [said])
	s = served([["Abel", 40, 0]]); s.join(2, "B"); said.clear(); s.emit = func(m, d, p = 0): if m == "toast": said.append([d[0], p])
	s.archive = func(_n: String) -> String: s.kept_as = "Eden before the flood"; return ""
	pour(s); ok(s.parts.flood.phase == 1 and said.has(["Whoever runs the server keeps the old garden as \"Eden before the flood\"", 0]), "on a server: %s" % [said])
	s = ended(); said.clear(); s.emit = func(m, d, p = 0): if m == "toast": said.append([d[0], p])
	pour(s); ok(s.parts.flood.phase == 1 and not said.any(func(q): return "old garden" in q[0]), "nothing was kept, nothing is said")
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
	later(s, sec); run(s, 5); ok(f.level() > 5.4 and fac.pace(b.id) == 0.0, "under water at %.2f" % f.level()); var burnt: int = fire.inv.get("fuel", 0); ok(feed.call() == 0, "it stands still"); ok(fire.inv.get("fuel", 0) == 50, "and nothing burns: %d" % fire.inv.get("fuel", 0))
	ok(fac.can_place("crate", spot + Vector2i(3, 0)) == "The water is over it", "nobody builds there: " + fac.can_place("crate", spot + Vector2i(3, 0))); ok(not fac.hindered.has(shaft.id), "floors do not care")
	ok(fac.water == f.level(), "the works know the level")
	var late := fac.add("smelter", spot + Vector2i(-4, 0), 0); run(s, 1.2); ok(fac.pace(late.id) == 0.0, "nor does what came later go")

func test_ark_ground() -> void:
	for i in range(1, 13):
		var s := Sim.new(i); Stage.rich(s, 9, false); Stage.home(s); Stage.base(s); s.join(1, "A"); s.parts.fruit.plant(); s.finished = true; s.rules.plagues = false; s.raid_t = 1e9; var had := s.fac.all.size(); pour(s, [0]); var f: Flood = s.parts.flood; ok(f.phase == 1, "seed %d: it rains" % i)
		if f.phase != 1: continue
		var g := f.ground(); ok(g.size.x * g.size.y == 140 and (g.size == Vector2i(20, 7) or g.size == Vector2i(7, 20)), "140 tiles"); var bad := 0; var lo := INF; var hi := -INF; var hatches := {}
		for y in range(g.position.y, g.end.y): for x in range(g.position.x, g.end.x):
			var t := Vector2i(x, y); var c := (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE; var h := s.terrain.height(c.x, c.y); lo = minf(lo, h); hi = maxf(hi, h); var b := s.fac.at(t); if b and b.type == "hatch": hatches[b.id] = b; b = null
			if not s.terrain.is_rock(c.x, c.y) or b or s.fac.piece(t, 0) or s.fac.piece(t, 1) or s.fac.piece(t, 2) or s.fac.piece(t, 3) or not s.fac.kept(c): bad += 1
		ok(bad == 0 and hi - lo <= 0.4, "seed %d: %d tiles are wrong, %.2f m" % [i, bad, hi - lo]); ok(hatches.size() == 2 and s.fac.all.size() == had + 2, "a hatch on each side, and nothing was torn down")
		var e: Sim.Ent = s.ents.get(f.ark); ok(e != null and e.kind == "ark" and e.pos == f.at and Rect2(g.position, g.size).get_center() * 2.0 == f.at, "it lies on it"); ok((e.yaw == 0.0) == (g.size.y == 20), "bow along its length")
		for b: Factory.B in hatches.values():
			var out := false; for d: Vector2i in Factory.DIRS: out = out or not g.has_point(b.pos + d * (2 if d.x + d.y > 0 else 1))
			ok(out, "a stream reaches it from outside")
	# no room anywhere: what stands in the way is taken down and paid back, goods and all
	var s := ended(); s.storage = {plate = 5}; var f: Flood = s.parts.flood; for x in range(-58, 58, 2): for y in range(-58, 58, 2): if s.fac.can_place("crate", Vector2i(x, y)) == "": var b := s.fac.add("crate", Vector2i(x, y), 0); b.inv = {gear = 3}
	s._count_buildings(); var n: int = s.fac.count.crate; f._far = 110.0; pour(s); ok(f.phase == 1 and f.at.length() < 113.0, "it finds a place"); var gone: int = n - s.fac.count.crate; ok(gone > 0 and gone <= 48, "%d chests made room" % gone); ok(s.storage.plate == 5 + gone * 20 and s.storage.get("gear", 0) == gone * 3, "paid back in full: %s" % s.storage); ok(s.fac.count.hub == 1, "never the temple")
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
	var n: int = s.fac.count.hatch; s.request(1, "remove", [h.id]); s.hurt_building(h, 1e6); ok(s.fac.count.hatch == n, "it stays"); s.request(1, "build", ["hatch", from + d * 9, 0]); ok(s.fac.count.hatch == n, "and there are two")

func test_flood_shut() -> void:
	for how in ["some", "none"]:
		var s := rains(); var f: Flood = s.parts.flood; var a := beside(s, 1); var b: Sim.P = s.players[2]; var said := []; s.emit = func(m, d, _p = 0): if m == "toast": said.append(d[0])
		if how == "some": s.request(1, "ark_in", []); ok(aboard(s, a) and a.seat == 0, "a seat")
		var h := s.spawn("harvester", Data.erg_center(0)); h.hp = 100; h.maxhp = 100; b.pos = s.terrain.at(h.pos); s.request(2, "enter", [h.id]); ok(b.vehicle == h.id, "far off at the wheel"); f.t = 1199.5; run(s, 1)
		ok(f.phase == 2 and aboard(s, a) and aboard(s, b) and a.seat != b.seat and b.vehicle == 0 and h.driver == 0, "%s: both are in, phase %d" % [how, f.phase]); ok("B was drawn out of the water" in said and ("A was drawn out of the water" in said) == (how == "none"), "told: %s" % [said])
		s.request(1, "ark_out", []); ok(aboard(s, a), "the door is shut"); run(s, 40); ok(f.phase == 3, "light: %d" % f.phase); run(s, 31); ok(f.phase == 4, "land"); run(s, 20); ok(f.phase == 4 and aboard(s, a) and aboard(s, b), "and they stay aboard")
	var s := rains(); var f: Flood = s.parts.flood; var a := beside(s, 1); var b := beside(s, 2); later(s, 300.0); s.request(1, "ark_in", []); s.request(1, "ark_ready", [true]); s.request(2, "ark_ready", [true]); run(s, 0.5); ok(f.phase == 1 and f.ready.keys() == [1], "only aboard, and all of them"); s.request(2, "ark_in", []); run(s, 0.5); ok(f.phase == 1, "one is not ready")
	s.request(1, "ark_out", []); ok(not f.ready.has(1) and a.on == 0 and f.gap(a.p2()) < 6.0 and s.fac.at(Factory.tile(a.pos)) == null, "stepping off takes the word back"); s.request(2, "ark_ready", [true]); s.request(1, "ark_in", []); run(s, 0.5); ok(f.phase == 1 and aboard(s, a), "he has to say so again"); s.request(1, "ark_ready", [true]); s.request(1, "ark_ready", [false]); run(s, 0.3); ok(f.phase == 1, "or not"); s.request(1, "ark_ready", [true]); run(s, 0.3); ok(f.phase == 2, "all are ready: it shuts")
	var c := s.join(3, "C"); ok(aboard(s, c), "who comes late is aboard"); s.leave(1); run(s, 1); var d := s.join(4, "D"); ok(aboard(s, d) and d.seat == 0, "in the free place")
	# whoever has fallen, is carried, was sold or rides
	s = rains(); f = s.parts.flood; a = beside(s, 1); b = beside(s, 2); c = s.join(3, "C"); d = s.join(4, "D"); d.pack = {gear = 3}; s.kill_player(d); ok(d.dead > 0.0, "D lies"); s.hold(b, -1, 0); s.parts.carry.gone[3] = s.time + 99.0; var w := s.spawn("worm", s.terrain.outposts[1]); w.state = "ride"; w.hp = 9; w.maxhp = 9
	s.let_go(c); var e := s.join(5, "E"); w.driver = 5; e.worm = w.id; f.t = 1199.9; run(s, 0.5); ok(f.phase == 2 and s.players.values().all(func(p): return aboard(s, p) and p.dead == 0.0 and p.worm == 0), "all five are in"); ok(d.pack == {gear = 3} and s.parts.lazarus.bodies.is_empty() and s.parts.carry.gone.is_empty(), "nobody lies or falls any more, and the pack is there"); var seats := {}; for p: Sim.P in s.players.values(): seats[p.seat] = true
	ok(seats.size() == 5, "each has a place"); s.hurt_player(d, 999.0, d.p2()); ok(d.hp > 0.0 and d.dead == 0.0, "and nothing hurts them")
	# the clock waits for nobody but is not alone
	s = rains(); f = s.parts.flood; s.leave(1); s.leave(2); var t := f.t; run(s, 30); ok(f.t == t, "while nobody is there it waits"); s.join(1, "A"); f.pace = 60.0; run(s, 21); ok(f.phase >= 2, "a faster clock for tests")

## When the water stands that high.
func tide(y: float) -> float:
	var t := 0.0; while Data.flood_level(t, -1.4) < y: t += 0.25
	return t
## The Behemoth, at rest there.
func hull_(s: Sim, at: Vector2) -> Sim.Ent: var e := s.spawn("harvester", at, "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.quiet = 1e9; e.to = at; e.state = "idle"; return e
func on_hull(s: Sim, p: Sim.P, e: Sim.Ent, q := Vector3(0, Deck.Y, 4)) -> void: p.deck = q; ok(s.hold(p, e.id, Sim.WALKS), "up there")
## Machines and giants stand still in more than a man's depth.
func test_flood_stall() -> void:
	for sub in ["", "behemoth", "leviathan"]:
		var s := rains(); var at := Vector2.INF; var low := 0.5; for i in 400: var q := Data.erg_center(i % 5) + Vector2.from_angle(i * 2.4) * sqrt(i) * 5.0; var h := s.terrain.height(q.x, q.y); if h > -0.5 and h < 1.5 and not s.terrain.is_rock(q.x, q.y) and not at.is_finite(): at = q; low = h
		ok(at.is_finite(), "low ground"); var e := s.spawn("harvester", at, sub); e.maxhp = 5200.0; e.hp = 5200.0; e.quiet = 1e9; var go := func(deep: float) -> float: s.parts.flood.t = tide(low + deep); run(s, 0.1); e.pos = at; e.yaw = 0.0; e.auto = true; e.state = "go"; e.target = at + Vector2(0, -80); run(s, 1.0); return e.pos.distance_to(at)
		ok(go.call(1.2) > 1.0, sub + " wades"); ok(s.mod("harvesters") == 1.0 and go.call(1.7) == 0.0 and not e.dig, sub + " stands in deep water")
## Whoever sits or walks on what somebody drives is let go where the water reaches them, and nobody gets up there again.
func test_flood_seats() -> void:
	var s := rains(); var f: Flood = s.parts.flood; for i in range(3, 9): s.join(i, "CDEFGH"[i - 3])
	var e := hull_(s, Data.erg_center(0)); var v: Village = s.parts.village; var p := s.players; for i in [1, 2, 3]: on_hull(s, p[i], e, Vector3(0, Deck.Y, 4 + i)); s.let_go(p[4]); s.hold(p[4], -1, 1)
	s.kill_player(p[3]); var car := s.spawn("harvester", Data.erg_center(1)); car.hp = 600.0; car.maxhp = 600.0; car.driver = 5; p[5].vehicle = car.id; p[5].steer = Vector3(car.pos.x, 0, car.pos.y); s.hold(p[6], car.id, 0)
	var bird := s.spawn("thopter", Data.erg_center(2)); bird.y = 95.0; bird.driver = 7; p[7].vehicle = bird.id; p[7].steer = Vector3(bird.pos.x, 95.0, bird.pos.y); s.hold(p[8], bird.id, 0); var sits := s.terrain.height(car.pos.x, car.pos.y) + 1.5; var deck_: float = v.world(p[1], p[1].deck).y
	f.t = tide(sits - 0.2); run(s, 0.2); ok(p[6].on == car.id, "in a seat while it is dry"); f.t = tide(sits + 0.1); run(s, 0.2); ok(p[6].on == 0 and Sim.gap(car.kind, car.sub, car.pos, car.yaw, p[6].p2()) < 6.0, "let go beside it when the water is there"); s.let_go(p[6]); ok(not s.hold(p[6], car.id, 0) and p[6].on == 0, "nor back into it"); s.request(6, "along", [car.id, 0]); ok(p[6].on == 0, "nor when asked")
	f.t = tide(deck_ + 1.0); run(s, 0.2); ok(p[1].on == e.id and p[2].on == e.id and p[3].on == e.id, "on the deck one wades"); var was: Vector2 = p[1].p2(); f.t = tide(deck_ + 1.4); run(s, 0.2)
	ok(p[1].on == 0 and p[2].on == 0 and p[3].on == 0 and p[3].dead > 0.0, "then it lets go of them, of the fallen too"); ok(p[4].on == -1, "whoever is carried stays on that shoulder"); ok(p[1].p2().distance_to(was) < 0.5 and absf(p[1].pos.y - deck_) < 0.4, "where they stood: %s, deck %.1f" % [p[1].pos, deck_])
	s.request(1, "deck_on", [e.id, Vector3(0, Deck.Y, 5)]); ok(p[1].on == 0, "nobody gets up there again"); var b := v.deck.put("bed", Vector2i(3, 3), 0); s.beds.B = -b.id; v._wake(p[2]); ok(p[2].on == 0, "nor wakes there"); ok(p[8].on == bird.id, "high in the air one still sits")
	# who still sits somewhere when the door shuts, and who comes later
	e.lift = 0.5; e.to = e.pos; e.span = 1e9; var up := s.spawn("airlifter", e.pos); up.y = 150.0; up.hopper = e.id; up.driver = 99; on_hull(s, p[2], e); s.let_go(p[4]); s.hold(p[4], -2, 0); f.t = 1199.99; run(s, 0.3); var seats := {}; for q: Sim.P in p.values(): seats[q.seat] = true
	ok(f.phase == 2 and p.values().all(func(q): return aboard(s, q) and q.dead <= 0.0 and q.vehicle == 0) and seats.size() == 8 and seats.keys().max() == 7, "a seat in the ark for each: %s" % [seats.keys()])
	s.leave(2); run(s, 0.2); var late := s.join(2, "B"); run(s, 0.3); ok(aboard(s, late), "whoever has a bed up there wakes in the ark")
## The cherub or a lift of its own holds a giant high over the water, and whoever sits on it with it.
func test_flood_seat_up() -> void:
	for sub in ["behemoth", "leviathan"]:
		var s := rains(); var f: Flood = s.parts.flood; var e := s.spawn("harvester", Data.erg_center(1), sub); e.maxhp = 5200.0; e.hp = 5200.0; e.quiet = 1e9; e.to = e.pos; e.from = e.pos; e.span = 1e9; var low := s.terrain.height(e.pos.x, e.pos.y); f.t = tide(low + 3.0); s.parts.flood.tick(0.0)
		ok(not s.hold(s.players[2], e.id, 0), sub + ": on the ground its seat is under water"); e.lift = 0.5; ok(s.hold(s.players[2], e.id, 0), sub + ": in the air it is dry"); run(s, 0.3); ok(s.players[2].on == e.id and s.players[2].pos.y > low + 40.0, "and stays so, up there: %.0f m over the ground" % (s.players[2].pos.y - low))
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
		ok(apart.call(s) > 0.9, "%s: %.2f m apart" % [built, apart.call(s)]); ok(s.players.values().all(func(p): return not s.fac.kept(p.p2()) and s._tile(p.p2()) == null), "%s: in the open" % built)
		var free: Vector3 = s.players[17].pos; s.leave(17); ok(s.join(800, "Late").pos == free, "%s: whoever comes next gets the place that is free" % built); ok(s.players[9].pos == s._arrival(9), "%s: and everybody keeps theirs" % built)
		var n := Sim.new(6, 0, 2); for p: Sim.P in s.players.values(): n.join(p.peer, p.name, "", p)
		ok(n.players.size() == 8 and apart.call(n) > 0.9, "%s: ashore together, %.2f m apart" % [built, apart.call(n)])
## Where fewer places are free than people come, whoever has none gets the nearest free ground: nobody stands inside of a building or a tree.
func test_arrivals_full() -> void:
	for left in [0, 1, 3, 7]:
		for hub in [false, true]:
			var s := sim(); s.fac.count.hub = int(hub); var r := 16.0 if hub else 10.0
			var out := Data.erg_center(0).angle(); var open := []
			for i in 57:
				var q := s.home() + Vector2.from_angle(out + (i + 1) / 2 * (0.11 if i % 2 else -0.11)) * r; if s.fac.kept(q) or s._tile(q) != null: continue
				var at := Vector2i((q * 0.5).floor()); if at in open: continue
				if open.size() < left: open.append(at)
				else: s.fac.add("crate", at, 0)
			for i in 8: s.join(1 + i * 8, "P%d" % i)
			var bad := s.players.values().filter(func(p): return s._tile(p.p2()) != null); ok(s.fac.of("crate").size() > 10 and bad.is_empty(), "%d places free, %s: %d of 8 stand in a building" % [left, "a hub" if hub else "no hub", bad.size()])
			var far: float = s.players.values().map(func(p): return absf(p.p2().distance_to(s.home()) - r)).max(); ok(far < 10.0, "near the others: %.1f m" % far); ok(s.players.values().all(func(p): return absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z) - 1.0) < 0.01), "on the ground")
## The deck stays with the old world: its pieces, its beds and its chests.
func test_flood_deck_stays() -> void:
	var s := rains(); var f: Flood = s.parts.flood; var e := hull_(s, Data.erg_center(0)); var d: Deck = s.parts.village.deck; ok(s.parts.village.cargo().is_empty(), "nothing of it is offered"); var had := f._offer().size()
	var c := d.put("crate", Vector2i(5, 5), 0); c.data.chest = {plate = 300, gear = 40}; s.beds.A = -d.put("bed", Vector2i(3, 3), 0).id; d.put("rack", Vector2i(2, 2), 0); var n := d.pieces(); ok(n == 3 and f._offer().size() == had, "whatever stands there")
	f._clear(Rect2i(-2, -2, 24, 24)); ok(d.pieces() == n and c.data.chest == {plate = 300, gear = 40}, "clearing the ground leaves it alone"); f.chosen = "first"; var q := f.heir(); ok(q.parts.village.keep().is_empty() and q.beds.is_empty() and q.giants().is_empty() and q.storage == Sim.new(q.seed, s.crew).storage, "the next garden has none of it: %s %s %s" % [q.parts.village.keep(), q.beds, q.storage]); ok(e.hp > 0.0 and s.parts.village.keep().rows.size() == n, "and the old one keeps it")
## The keel is laid elsewhere than under a deck, even where that is the only free ground and everything else has to make room.
func test_flood_deck_keel() -> void:
	for full in [false, true]:
		var s := ended(); var f: Flood = s.parts.flood; var under := func(k: Array, h: Vector2) -> bool: return Rect2(Flood._tiles(k[0], k[1])).intersects(Rect2(h / Data.TILE - Vector2.ONE * 4.0, Vector2.ONE * 8.0))
		if full: for x in range(-62, 62, 3): for y in range(-62, 62, 3): if s.fac.can_place("crate", Vector2i(x, y)) == "": s.fac.add("rack", Vector2i(x, y), 0)   # dearer to clear than anything
		if full: f._far = 110.0
		var a := f._keel(); ok(not a.is_empty(), "a place"); if a.is_empty(): continue
		if full: f._clear(Flood._tiles(a[0], a[1])); ok(f._keel() == a, "the free one")
		var e := hull_(s, a[0]); var b := f._keel(); ok(not b.is_empty() and not under.call(b, e.pos), "%s: not under it: %s, %s" % ["full" if full else "wide", a, b])
		e.to = b[0]; e.lift = 0.5; e.pos = Vector2(0, 600); var c := f._keel(); ok(not c.is_empty() and not under.call(c, e.to), "nor where one comes down")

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
	ok(f.rows.size() == 2, "aboard"); s.parts.multitude.love = {A = 80.0}; f._look_over(); f.chosen = "first"; var n := f.heir()
	for i in 2:
		if i: n = reopened(n)
		ok(n.pilgrims() == 20 and n.parts.multitude.home == 20 and n.fac.of("shrine").is_empty(), "twenty without a shrine: %d" % n.pilgrims()); ok(n.parts.multitude.love.is_empty(), "who think nothing of anybody yet"); n.parts.multitude._gather(); ok(n.parts.multitude.shrines.size() == 2, "they are seen")
	s.request(1, "ark_unload", ["multitude", ids[0]]); ok(f.rows.size() == 1, "and out again"); s.parts.land.fix(0.0); s.parts.multitude._gather(); ok(s.parts.multitude.cargo().is_empty(), "nobody comes from a withered one")
## Those at the cottage have been aboard before. They may come along again like any other ten.
func test_cargo_pilgrims_again() -> void:
	var s := laden(); var f: Flood = s.parts.flood; s.parts.land.fix(1.0); shrines(s, 2); for b in s.fac.of("shrine"): s.request(1, "ark_load", ["multitude", str(b.id)])
	f._look_over(); f.chosen = "first"; var n := f.heir(); var g: Flood = n.parts.flood; n.join(1, "A"); g._begin(g._keel(), "A"); for q: Dictionary in Data.ARK.storeys: for k in q: g.have[k] = q[k]
	beside(n, 1); n.parts.land.fix(1.0); shrines(n, 1); var had: Array = n.parts.multitude.cargo().map(func(r): return r.id); ok(n.parts.multitude.home == 20 and had.size() == 3 and had.has("-1") and had.has("-2"), "two tens at the cottage and one at a shrine: %s" % [had])
	n.request(1, "ark_load", ["multitude", "-1"]); n.request(1, "ark_load", ["multitude", "-1"]); ok(g.rows.map(func(r): return r.id) == ["-1"], "once each: %s" % [g.rows]); ok(g._offer().filter(func(r): return r.kind == "pilgrim").size() == 2, "the others can still come")
	n.request(1, "ark_load", ["multitude", had.filter(func(i): return i.to_int() > 0)[0]]); g._look_over(); ok(g.rows.size() == 2, "both aboard: %s" % [g.rows]); g.chosen = "first"; var q := g.heir(); ok(q.parts.multitude.home == 20 and q.pilgrims() == 20, "twenty in the third garden: %d" % q.pilgrims())
## In the flood nobody eats, and it costs nothing.
func test_flood_feed() -> void:
	var s := ended(); s.parts.land.fix(1.0); var l := shrines(s, 1); var a: Sim.P = s.players[1]; run(s, 1.2); a.pos = s.terrain.at(l[0].center() + Vector2(0, -5.0)); s.storage.canned = 25; var f: Flood = s.parts.flood; f._begin(f._keel(), "A"); a.pos = s.terrain.at(l[0].center() + Vector2(0, -5.0))
	var said := []; s.emit = func(what, d, to = 0): if what == "toast": said.append([d[1], to])
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 25 and said == [["bad", 1]] and s.parts.multitude._fed.is_empty(), "%s pots left, said: %s" % [s.storage.canned, said])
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
	var s := ended(); s.raid_t = 5.0; s.threat = 99.0; s.contracts = [{house = 0, item = "plate", n = 9, pay = 5.0, left = 30.0, on = true}]; var wild := s.spawn_worm(Data.erg_center(0)); wild.state = "circle"; var h := s.spawn("harvester", Data.erg_center(0)); h.hp = 1000; h.maxhp = 1000; h.auto = true; h.state = "seek"; s.techs.autopilot = true
	s.rules.plagues = true; s.parts.plagues.wait = 400.0; s.parts.plagues._since = {1: -1e6, 2: -1e6}; s.days = 5; s.clock = 0.9; s.storm_t = 300.0; s.rogue_t = 400.0; pour(s); var f: Flood = s.parts.flood; ok(f.phase == 1 and not s.ents.has(wild.id) or wild.state == "leave", "wild ones go"); beside(s, 1); beside(s, 2)
	var said := []; s.emit = func(m, d, _p = 0): if m == "toast": said.append(d[0])
	var near := INF; var hunts := 0; var raids := 0; var seen := {}; var hurt := false; var asked := false; var moved := 0.0; var was := h.pos; var straight := true; var line := {}
	for i in 11980:
		s.tick(); raids += int(not s.raid.is_empty()); asked = asked or s.parts.votes.now() != null or not s.parts.plagues.now.is_empty(); if f.phase != 1: break
		if f.t < 470.0: was = h.pos
		else: moved = maxf(moved, h.pos.distance_to(was))
		for e: Sim.Ent in s.ents.values():
			if e.kind != "worm": continue
			if e.state != "roam": hunts += int(e != wild); continue
			seen[e.id] = seen.get(e.id, 0) + 1; near = minf(near, e.pos.distance_to(f.at)); s.hurt_worm(e, 50.0, "A"); hurt = hurt or e.hp < e.maxhp; if not line.has(e.id): line[e.id] = [e.pos, f.t]
			line[e.id].resize(4); line[e.id][2] = e.pos; line[e.id][3] = f.t
	ok(raids == 0 and hunts == 0 and s.contracts.size() == 1 and s.contracts[0].left == 30.0, "no raid, %d hunting serpents, the contract waits" % hunts); ok(not asked and s.parts.plagues.now.is_empty() and s.parts.sabbath.phase == "" and not s.storming, "neither plague nor day of rest nor storm begins"); ok(seen.size() == 4 or seen.size() == 5, "%d swim past" % seen.size()); ok(near > 20.0 and near < 36.0, "%.1f m from it" % near); ok(not hurt, "nothing hurts them"); ok(moved < 60.0 and h.pos == s.ents[h.id].pos, "harvesters stand: %.1f m" % moved)
	for q in line.values(): var m: float = q[0].distance_to(q[2]); if m > 250.0: ok(m <= 301.0 and absf(m / (q[3] - q[1]) - 7.0) < 0.2, "%.0f m at %.1f m/s" % [m, m / (q[3] - q[1])])
	ok(s.mod("raids") == 0.0 and s.mod("serpents") == 0.0 and s.mod("contracts") == 0.0 and s.mod("harvesters") == 0.0, "mods"); ok(s.players[1].hp == Data.PLAYER_HP, "nobody was hurt"); s.request(1, "thump", [0]); ok(Sim.HUSH in said, "no horn")
	s = rains(); ok(s.mod("harvesters") == 1.0, "they still work at first"); var r: Sim.P = s.players[2]; var w := s.spawn("worm", s.terrain.outposts[1] * 1.1); w.state = "ride"; w.hp = 9; w.maxhp = 9; w.driver = 2; r.worm = w.id; later(s, 470.0); ok(r.worm == w.id, "riding on"); later(s, 481.0); ok(r.worm == 0, "until the water is over the grass")

func test_flood_saved() -> void:
	for q: Array in [[1, 700.0], [1, 1100.0], [2, 20.0], [3, 10.0], [4, 1.0]]:
		var s := rains(); var f: Flood = s.parts.flood; beside(s, 1); s.request(1, "ark_give", ["plate", 700]); s.request(1, "ark_in", []); later(s, 700.0); if q[0] > 1: f.t = 1199.9; run(s, 0.3)
		f.phase = q[0]; f.t = q[1]; run(s, 0.3); var low := s.fac.hindered.size(); var hatch: Factory.B = s.fac.of("hatch")[0]; hatch.inv = {gear = 7}; var t := f.t; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(Sim.sound(d), "sound"); var s2 := Sim.from_save(d); var g: Flood = s2.parts.flood
		ok(g.phase == q[0] and g.t == t and g.have == f.have and g.at == f.at and g.yaw == f.yaw, "phase %d at %.1f: %d at %.1f, %s" % [q[0], t, g.phase, g.t, g.have]); ok(s2.ents.has(g.ark) and s2.ents[g.ark].kind == "ark" and s2.ents.values().filter(func(e): return e.kind == "ark").size() == 1 and s2.held_by(g.ark).is_empty(), "the ark is there, its seats are free")
		ok(s2.fac.count.hatch == 2 and s2.fac.of("hatch").any(func(b): return b.inv.get("gear", 0) == 7), "two hatches, and what lay in them"); ok(s2.fac.kept(g.at) and s2.fac.keep_out.size() == s.fac.keep_out.size(), "its ground is kept once: %d" % s2.fac.keep_out.size()); ok(s2.fac.hindered.size() == low, "%d stand still, %d did" % [s2.fac.hindered.size(), low]); ok(s2.storage.plate == s.storage.plate, "goods")
		var p := s2.join(1, "A"); ok(aboard(s2, p) == (q[0] > 1), "back aboard once the door is shut"); run(s2, 0.2); g.pace = 40.0; run(s2, 60); ok(g.phase == 4 and aboard(s2, p), "and it goes on to the end: %d" % g.phase)
		ok(g.keep().phase == 4 and Sim.from_save(bytes_to_var(var_to_bytes(s2.to_save()))).fac.count.hatch == 2, "and again")
	var s := ended(); var f: Flood = s.parts.flood; ok(f.keep() == {}, "nothing to keep in a dry world"); s.fac.keep_out.clear(); f.take({phase = 9, have = 3, rows = [5]}); ok(f.phase == 0 and f.ark == 0 and s.fac.keep_out.is_empty(), "nonsense is no rain")
	for bad: Dictionary in [{phase = "1"}, {phase = 1, t = NAN}, {phase = -1}, {}]: f.take(bad); ok(f.phase == 0, "%s" % bad)
	f.take({phase = 1, t = 20.0}); ok(f.phase == 1 and f.ark > 0 and f.at.is_finite() and s.fac.count.hatch == 2, "without a place it finds one"); f.take({phase = 1, t = 20.0, at = f.at, yaw = f.yaw, have = {plate = 9999, gear = 5, frame = -3, glass = "x"}, rows = [5, {part = 3}, null]}); ok(f.have == {plate = 2000} and f.rows == [], "%s, %s" % [f.have, f.rows]); ok(s.ents.values().filter(func(e): return e.kind == "ark").size() == 1 and s.fac.count.hatch == 2, "one ark, whatever comes")
	f.take({}); ok(f.phase == 0 and f.ark == 0 and s.fac.count.hatch == 0 and s.fac.hindered.is_empty() and s.fac.can_place("crate", Vector2i(30, 30)) != "The water is over it", "and gone without a trace")
## The ark has landed: no more word for three seconds, whatever the pace, and then the next garden is there, once. Whoever goes over is who they were.
func test_landed() -> void:
	var s := rains(); var f: Flood = s.parts.flood; var a: Sim.P = s.players[1]; a.id = s.folk_key("00000000000000aa"); a.seq = 41; a.out = true; a.guise = Look.any(3); s.folk[a.id] = ["A", "A"]; var said := []; s.emit = func(m, d, _p = 0): said.append([m, d])
	var c := s.join(3, "a", "00000000000000cc"); ok(c.name == "a 2", "a third"); f.t = 1199.9; run(s, 0.3); var shut := said.filter(func(q): return q[0] == "ark_shut"); ok(f.phase == Flood.DARK and shut.size() == 1 and not s.hush, "the door is shut: %s" % [shut])
	ok(f.hello(a).next == shut[0][1][0] and not f.state().has("next"), "who comes later hears of the next garden, too"); ok(Terrain._cache.has(shut[0][1][0]) or Terrain._soon and Terrain._soon[0] == shut[0][1][0], "and it is being made")
	f.phase = Flood.LIGHT; f.t = 0.0; f.chosen = f.offered(f._seed())[1]; f.pace = 1000.0; run(s, 0.1); ok(f.phase == Flood.LAND and s.hush and s.heir == null, "landed, and silence"); run(s, 2.8); ok(s.heir == null and s.hush, "for three seconds"); run(s, 0.5); var n := s.heir; ok(n != null and n.seed == shut[0][1][0] and n.planet == 2 and n.covenant == f.chosen, "the garden that was foretold"); run(s, 1.0); ok(s.heir == n, "one and no other")
	said.clear(); n.emit = s.emit; for p: Sim.P in s.players.values(): n.join(p.peer, p.name, "", p)
	var b: Sim.P = n.players[1]; ok(said.filter(func(q): return q[0] == "toast").is_empty(), "nobody has come: %s" % [said]); ok([b.name, b.id, b.seq, b.out, b.guise] == [a.name, a.id, 41, true, a.guise] and n.players[3].name == "a 2", "who they were"); ok(b.pos.distance_to(s.players[1].pos) > 1.0 and b.on == 0 and b.pack.is_empty() and n.players.keys() == s.players.keys(), "on their own feet")
	n.leave(1); var back := n.join(9, "A", "00000000000000AA"); ok(back.name == "A" and back.id == a.id and said.any(func(q): return q[0] == "toast"), "and who comes back later is known"); n.request(9, "here", [5, 0.0]); ok(back.seq == 1, "a word for Net")
	for bad: int in [Flood.LAND, Flood.DARK]: f.phase = bad; f.t = 0.5; var o := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(o.hush == (bad == Flood.LAND) and o.heir == null, "opened again in phase %d" % bad); o.join(1, "A"); run(o, 3.5); ok((o.heir != null) == (bad == Flood.LAND), "and it lands"); o.forget(); if o.heir: o.heir.forget()
	n.forget()
## Another thread makes the same land.
func test_land_ahead() -> void:
	Terrain._cache.erase(77); Terrain.ahead(77); Terrain.ahead(77); var a := Terrain.of(77); var b := Terrain.new(77); ok(Terrain._soon.is_empty() and a.nat.heights_bytes() == b.nat.heights_bytes() and a.nat.rock_bytes() == b.nat.rock_bytes(), "the same ground"); ok(a.landmarks == b.landmarks and a.deeps == b.deeps and a.wrecks == b.wrecks and a.outposts == b.outposts and a.level == b.level, "and all that lies on it")
	Terrain.ahead(78); ok(Terrain.of(79).seed == 79 and Terrain._soon[0] == 78, "another one is made meanwhile"); Terrain.of(78); ok(Terrain._soon.is_empty() and Terrain._cache.has(78), "fetched")
## A cart on flooded track stops, and whoever sits on it is set down.
func test_flood_cart() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; s.finished = true; s.level = Data.PROPHECIES.size() - 1; s.raid_t = 1e9; s.rules.plagues = false; pour(s); var f: Flood = s.parts.flood; ok(f.phase == 1, "it rains"); if f.phase != 1: return
	s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5], [q[5].id, 2, 5]]]); run(s, 12); var e: Sim.Ent = s.ents[id]; var p: Sim.P = s.players[2]; p.pos = s.terrain.at(e.pos); s.request(2, "chariot_ride", [id, 0]); ok(p.on == id, "on it"); var far := 0.0; for i in 200: s.tick(); far = maxf(far, e.hopper)
	ok(far > 1.0, "it still runs"); later(s, 900.0); run(s, 6); var at := e.pos; run(s, 8); ok(e.pos == at and e.hopper == 0.0, "under water it stands"); ok(p.on == 0, "and nobody sits on it"); s.request(2, "chariot_ride", [id, 0]); ok(p.on == 0, "nor again"); ok(p.pos.y >= f.level() - Data.FLOOD.swim - 0.01, "they swim: %.1f" % p.pos.y)

## It rains on a crew that has some of everything, and the ark is whole.
func laden() -> Sim:
	var s := rains(); var f: Flood = s.parts.flood; for q: Dictionary in Data.ARK.storeys: for k in q: f.have[k] = q[k]
	s.parts.beasts.given = {lamb = ["Fluff", "A", 3]}; s.parts.fruit.eaten = {abundance = 2}; s.psalms = {labour = 5}; s.gear = {A = ["bag"]}
	for i in 2: s.fac.add("crate", Vector2i(60 + i * 4, 60), 0); s.fac.add("turbine", Vector2i(60, 64 + i * 4), 0)
	for i in 3: s.parts.tablets._add(Pattern.sound({name = "Plan %d" % i, size = Vector2i(1 + i, 1), rows = range(i + 1).map(func(x): return ["belt1", x, 0, 0, "", ""])})[0], "A")
	beside(s, 1); beside(s, 2); return s
func reopened(s: Sim) -> Sim: var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(Sim.sound(d), "sound"); return Sim.from_save(d)
## A world with this covenant in which everything can be built. Without one it is the same world.
func under(covenant: String, seed := 5) -> Sim:
	var s := Sim.new(seed, 0, 2, covenant); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 100000
	for t in Data.TECHS: s.techs[t] = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.join(1, "A"); return s

## What the player sees of it, as far as it can be told without a picture.
func test_swim() -> void:
	ok(Flood.swims(1.3, false) and not Flood.swims(1.2, false), "off your feet"); ok(Flood.swims(1.2, true) and not Flood.swims(1.0, true), "on them again"); ok(not Flood.swims(-INF, true), "no flood")
	var gd := FileAccess.get_file_as_string("res://scripts/client/figures.gd"); var rs := FileAccess.get_file_as_string("res://native/src/figures.rs"); var row: String = Array(gd.split("\n")).filter(func(q): return "IDLE = 0" in q)[0]; var n := -1; var poses := {}
	for q in row.get_slice("{", 1).get_slice("}", 0).split(","): n = int(q.get_slice("=", 1)) if "=" in q else n + 1; ok(not poses.has(n), "%d twice" % n); poses[n] = q.get_slice("=", 0).strip_edges()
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
	var had := s.storage.duplicate(); var list := [["beasts", "lamb"], ["fruit", "abundance"], ["tablets", "1"], ["flood", "refinery"], ["flood", "labour"], ["flood", "plate"], ["flood", "bag"]]
	for q in list: s.request(1, "ark_load", q)
	ok(f.rows.size() == 7 and f.rows.all(func(r): return r.who == "A"), "all aboard: %s" % [f.state().rows]); s.request(2, "ark_load", ["flood", "plate"]); ok(f.rows.size() == 7 and s.storage.plate == had.plate - 400, "nothing twice"); s.request(2, "ark_load", ["flood", "gear"]); ok(f.rows.size() == 8 and f.rows[7].who == "B", "the eighth"); s.request(2, "ark_load", ["flood", "wire"]); ok(f.rows.size() == 8 and s.storage.wire == had.wire, "no ninth")
	var news := []; s.emit = func(m, d, to = 0): if m == "toast": news.append([d[0], to]) elif m == "ark_list": told.append(d[0])
	for i in 2: s.request(1, "ark_unload", ["flood", "gear"])
	ok(news == [["A took %s out of the ark" % Data.ITEMS.gear.name, 2]], "whose it was reads who did that, once, and nobody else: %s" % [news]); news.clear(); s.request(1, "ark_unload", ["flood", "bag"]); s.request(1, "ark_load", ["flood", "bag"]); ok(news.is_empty() and f.rows.size() == 7, "not a word about one's own: %s" % [news])
	ok(f.rows.size() == 7 and s.storage.gear == had.gear and f.rows[6].id == "bag", "taken out by the other one, and the goods are back. A second click takes nothing else"); told.clear(); s.request(1, "ark_list", []); ok(told[0].size() == ids.size() - 7, "what is aboard is not offered: %d" % told[0].size())
	for bad in [["ark_load", []], ["ark_load", ["flood", 3]], ["ark_load", ["nobody", "x"]], ["ark_load", ["flood", "smelter"]], ["ark_load", ["carry", "x"]], ["ark_unload", [0]], ["ark_unload", ["flood"]], ["ark_unload", ["flood", "gear"]], ["ark_unload", ["flood", 3]], ["ark_unload", []]]: s.request(1, bad[0], bad[1]); ok(f.rows.size() == 7 and s.storage.plate == had.plate - 400, "%s" % [bad])
	s.players[2].pos = s.terrain.at(f.at + Vector2(0, 60)); s.request(2, "ark_load", ["flood", "gear"]); s.request(2, "ark_unload", ["flood", "plate"]); ok(f.rows.size() == 7, "not from afar")
	ok(not str(f.state()).contains("body") and f.state().rows[0] == ["beast", "Fluff", "beast_lamb", "A", "beasts", "lamb"], "data stays with the host"); f.have = {}; s.request(1, "ark_load", ["flood", "gear"]); ok(f.rows.size() == 7, "a raft has no more room")
	var o := reopened(s); ok(str(o.parts.flood.rows) == str(f.rows) and o.storage.plate == s.storage.plate, "the same rows in a save")
	s.parts.beasts.given.lamb[0] = "Woolly"; f._shut(); ok(f.rows[0].data[0] == "Woolly" and f.rows[0].name == "Woolly", "as it is called at the door"); var sum := s.storage.duplicate()
	f.chosen = "first"; var n := f.heir(); ok(s.storage == sum and s.storage.plate == had.plate - 400 and s.storage.wire == had.wire, "the old world has what it had, less what went"); ok(n.planet == s.planet + 1 and n.crew == s.crew and n.covenant == "first" and n.seed >= 0 and n.seed != s.seed and n.seed == f.heir().seed, "a new one: %d" % n.seed)
	for i in 2:
		if i: n = reopened(n)
		ok(n.parts.beasts.given == {lamb = ["Woolly", "A", 1]} and n.parts.beasts._come == ["lamb"], "named: %s" % [n.parts.beasts.given]); ok(n.parts.fruit.eaten == {abundance = 1} and is_equal_approx(n.mod("digging"), 1.02), "one of the gift"); ok(n.psalms == {labour = 2}, "two verses")
		ok(n.parts.tablets.list.map(func(t): return [t.name, t.n]) == [["Plan 0", 1], ["Plan 2", 3]] and n.parts.tablets.list[0].id != n.parts.tablets.list[1].id, "it and the newest other one: %s" % [n.parts.tablets.heads()]); ok(n.storage == {plate = 500, gear = 10}, "%s" % [n.storage]); ok(n.gifts == {refinery = 2} and n.brought == ["refinery"], "%s" % [n.gifts])
	var c := n.join(9, "Newcomer"); ok(n.has_gear(c, "bag") and not n.has_gear(c, "hooks"), "everybody has one"); n.tick(); ok(n.parts.beasts._come.is_empty() and n.parts.beasts.herd.count() >= 2, "ashore: %d" % n.parts.beasts.herd.count()); ok(reopened(n).parts.beasts._come.is_empty(), "once")
	f.rows = [{part = "ark_of_old", kind = "x", id = "x", name = "X", icon = "", who = "A", data = null}, {part = "flood", kind = "building", id = "no such", name = "", icon = "", who = "", data = null}, {part = "tablets", kind = "tablet", id = "1", name = "", icon = "", who = "", data = [3, {}]}, {part = "beasts", kind = "beast", id = "lamb", name = "", icon = "", who = "", data = null}]; n = f.heir(); ok(n.gifts == {} and n.parts.tablets.list.is_empty() and n.parts.beasts.given == {}, "what nobody knows stays behind"); f.take({phase = 1, t = 20.0, rows = [{part = "flood", kind = "item", id = "no such", name = "", icon = "", who = "", data = null}]}); ok(f.rows.is_empty(), "nor is it taken out for goods")
	# more than one tablet that takes the same along
	s = laden(); f = s.parts.flood; for i in ["1", "2"]: s.request(1, "ark_load", ["tablets", i])
	n = f.heir(); ok(n.parts.tablets.list.size() == 3, "none comes twice: %d" % n.parts.tablets.list.size())

func test_cargo_kit() -> void:
	var s := laden(); s.request(1, "ark_load", ["flood", "refinery"]); s.parts.flood.chosen = "first"; var n: Sim = s.parts.flood.heir(); n.gifts.sorter = 2; n.brought.append("sorter"); var p := n.join(1, "A"); p.pos = n.terrain.at(Vector2(80, 0)); n.storage = {}
	var spots := []; for x in range(20, 60, 4): for y in range(-12, 12, 4): if spots.size() < 5 and n.fac.can_place("refinery", Vector2i(x, y)) == "": spots.append(Vector2i(x, y))
	p.pos = n.terrain.at(Vector2(spots[0]) * 2.0); ok(spots.size() == 5 and not n.has_tech(Data.BUILDINGS.refinery) and n.cost_of("refinery") == {}, "they do not know how, and have some")
	for i in 3: n.request(1, "build", ["refinery", spots[i], 0])
	var all: Array = n.fac.of("refinery").duplicate(); ok(all.size() == 2 and n.gifts == {sorter = 2} and n.storage == {}, "two for nothing, no third: %d %s" % [all.size(), n.gifts]); if all.size() < 2: return
	n.request(1, "recipe", [all[0].id, "fuel"]); ok(not n.has_tech(Data.RECIPES.fuel) and all[0].recipe == "fuel" and Factory.given(all[0]), "it does what it always did")
	n.request(1, "build", ["sorter", spots[3], 0]); var so := n.fac.at(spots[3]); n.request(1, "filter", [so.id, "gear"]); ok(so.filter == "gear" and Factory.given(so), "a sorter sorts, and is a gift")
	ok(Pattern.take(n.fac, Rect2i(all[0].pos, Vector2i(4, 4))).rows.all(func(r): return not Factory.GIFT in r), "no tablet knows of it")
	n = reopened(n); ok(n.fac.all[all[0].id].recipe == "fuel" and n.brought == ["refinery", "sorter"] and n.gifts == {sorter = 1}, "opened again"); p = n.join(1, "A"); p.pos = n.terrain.at(Vector2(spots[0]) * 2.0)
	n.fac.all[all[0].id].inv = {raw_spice = 5}; n.storage = {}; for id in [all[0].id, so.id]: n.request(1, "remove", [id])
	ok(n.gifts == {refinery = 1, sorter = 2} and n.storage == {raw_spice = 5}, "taken down it is a gift again: %s %s" % [n.gifts, n.storage]); n.request(1, "remove", [all[1].id]); ok(n.gifts.refinery == 2, "both"); n.request(1, "build", ["refinery", spots[1], 0]); ok(n.gifts.refinery == 1, "and up again")
	# a wreck of one is mended for half its price and still no plates
	var b := n.fac.at(spots[1]); n.request(1, "recipe", [b.id, "fuel"]); n.storage = {plate = 999, gear = 999, wire = 999}; n._kill_building(b); n._mend(p); b = n.fac.at(spots[1]); ok(b != null and b.recipe == "fuel" and Factory.given(b), "mended it is what it was"); var had: Dictionary = n.storage.duplicate(); n.request(1, "remove", [b.id]); ok(n.storage == had and n.gifts.refinery == 2, "and no goods come of it")
	n.techs.refining = true; n.gifts = {}; n.request(1, "build", ["refinery", spots[2], 0]); b = n.fac.at(spots[2]); ok(b != null and not Factory.given(b) and n.storage.plate == 999 - 40 - 20, "one that was learned and paid for: %s" % [n.storage])
	# track has its mark in a save too
	n.gifts = {track = 2}; n.brought = ["track"]; n.request(1, "build", ["track", spots[4], 0]); var id: int = n.fac.at(spots[4]).id; n = reopened(n); ok(Factory.given(n.fac.all[id]), "a tile of track")
	ok(n.welcome(0).stats.brought == ["track"] and n.welcome(0).covenant == "first", "told to whoever joins")
	var bad := s.to_save(); bad.brought = [3, "no such", "refinery"]; bad.covenant = "nonsense"; n = Sim.from_save(bad); ok(n.brought == ["refinery"] and n.covenant == "", "nonsense in a save: %s" % [n.brought])

func test_covenants() -> void:
	ok(Data.COVENANTS.size() == 8 and Data.COVENANTS.values().all(func(c): return c.get("mods", {}).keys().all(func(k): return String(k) in Data.MODS)), "eight, and every mod is one")
	for id: String in ["", "summer", "first"]:
		var s := under(id); var day := 0.0; var night := 0.0; s.clock = 0.25; while s.clock < 0.75: s.clock += Data.day_step(s.clock, 0.1, s.mod("day")); day += 0.1
		var k := 3.0 if id == "summer" else 1.0; ok(absf(day - 720.0 * k) < 1.0, "%s: %.1f s of day" % [id, day]); s.clock = 0.75; night = 0.0; while s.clock < 1.25: s.clock += Data.day_step(fmod(s.clock, 1.0), 0.1, s.mod("day")); night += 0.1
		ok(absf(night - 720.0) < 1.0, "%.1f s of night" % night)
		s.clock = 0.4; var at := s.clock; s.tick(); ok(is_equal_approx(s.clock - at, 0.1 / 1440.0 / k), "and so does the world"); s.storm_t = 60.0; var most := 0.0; for i in 4000: s._second(); most = maxf(most, s.storm)
		ok((most == 0.0 and s.storm_t == 60.0) == (id == "summer"), "%s: a storm of %.2f" % [id, most])
	for id: String in ["", "narrow", "first"]:
		var s := under(id); var had := s.storage.duplicate(); var p: Sim.P = s.players[1]; var line_ := []; var row := Vector2i.ZERO
		for y in range(-30, 30): if line_.is_empty() and range(20, 32).all(func(x): return s.fac.can_place("belt1", Vector2i(x, y)) == "" and s.fac.can_place("belt1", Vector2i(x, y + 1)) == "" and s.fac.can_place("stop", Vector2i(x, y + 2)) == ""): row = Vector2i(20, y); line_ = range(10).map(func(x): return [Vector2i(20 + x, y), 0])
		var said := []; s.emit = func(m, d, _p = 0): if m == "toast": said.append(d[0])
		p.pos = s.terrain.at(Vector2(row) * 2.0); s.request(1, "line", ["belt1", line_]); var n: int = had.plate - s.storage.plate; ok(n == (20 if id == "narrow" else 10) and s.fac.count.belt1 == 10, "%s: ten streams for %d" % [id, n])
		for q in line_: s.request(1, "remove", [s.fac.at(q[0]).id])
		ok(s.storage == had, "and all of it comes back"); s.request(1, "line", ["track", line_]); n = had.plate + had.steel - s.storage.plate - s.storage.steel; ok(n == (5 if id == "narrow" else 10) and s.fac.count.track == 10, "%s: ten tiles of track for %d" % [id, n]); s.request(1, "build", ["stop", row + Vector2i(1, 1), 3]); var b := s.fac.at(row + Vector2i(1, 1)); ok(b != null, "a stop"); if b == null: continue
		ok(Factory.price(b, s.covenant).plate == (20 if id == "narrow" else 40), "a stop costs %s" % [Factory.price(b, s.covenant)]);
		var full: int = 20 if id == "narrow" else 40; for broken: bool in [false, true]:
			if broken: s._kill_building(b)
			else: b.hp = 0.0
			var plates: int = s.storage.plate; s._mend(p); b = s.fac.at(row + Vector2i(1, 1)); var paid: int = plates - s.storage.plate; ok(b != null and b.hp == b.maxhp and paid == ceili(full * Data.MEND), "%s: %s for %d plates" % [id, "put up again" if broken else "mended", paid]); if b == null: break
		if b == null: continue
		s.storage = had.duplicate(); s.pay(s._part(Factory.price(b, s.covenant), 1.0)); for q in line_: s.pay(Factory.price(s.fac.at(q[0]), s.covenant))
		var cash := 1e7; s.credits = cash; var had2 := s.storage.duplicate(); s.request(1, "chariot_buy", [b.id]); var c: Array = s.parts.chariots.list; ok(c.size() == 1, "%s: a chariot %s %s" % [id, said, s.fac.stop_tile(b)]); if c.size() != 1: continue
		ok(is_equal_approx(cash - s.credits, Data.CHARIOT.price * s.cost_mul() * (0.5 if id == "narrow" else 1.0)) and had2.steel - s.storage.steel == (13 if id == "narrow" else 25), "it costs %.0f and %d steel" % [cash - s.credits, had2.steel - s.storage.steel]); s.request(1, "chariot_cart", [c[0].id, 1]); s.request(1, "chariot_cart", [c[0].id, -1]); s.parts.chariots.sell(c[0]); ok(s.storage == had2, "and gives back what it took")
		for q in line_ + [[b.pos, 0]]: s.request(1, "remove", [s.fac.at(q[0]).id])
		ok(s.storage == had, "so does all the rest"); s.gifts = {belt1 = 1}; s.request(1, "line", ["belt1", line_.slice(0, 3)]); ok(had.plate - s.storage.plate == (4 if id == "narrow" else 2), "one is a gift")
		ok(s.parts.tablets._price("belt1") == {plate = 2 if id == "narrow" else 1}, "a tablet pays the same")
	for id: String in ["", "giants", "first"]:
		var s := under(id); s.level = 0; var first := INF; var near := INF; var away: Sim.P = s.players[1]; away.pos = s.terrain.at(Vector2(0, 5)); var many := {}; var there := {}
		for i in 36000: s.tick(); for e: Sim.Ent in s.ents.values(): if e.kind == "worm" and e.sub == "old": first = minf(first, i * 0.1); near = minf(near, e.pos.distance_to(s.home())); many[e.id] = true; there[e.state] = true
		ok((first < 301.0 and many.size() == 4) if id == "giants" else first == INF, "%s: the first after %.0f s, %d in an hour" % [id, first, many.size()]); ok(near >= 200.0, "never nearer than %.0f m" % near); ok(is_equal_approx(s.price("tooth"), 300.0 if id == "giants" else 150.0) and s.price("plate") == 2.5, "%.0f for a scale" % s.price("tooth")); s.credits = 0.0; ok(is_equal_approx(s.market_sell("tooth", 20), under("").market_sell("tooth", 20) * (2.0 if id == "giants" else 1.0)), "and that is what twenty bring: %.0f" % s.credits)
	for id: String in ["", "ear", "first"]:
		var s := under(id); var o := under(""); var open := []; for i in Data.ERGS.size(): if s.spice.bears(i): open.append(i); if id == "ear": ok(absf(s.spice.erg_total[i] / o.spice.erg_total[i] - 1.0 / 0.48) < 0.021, "field %d: %.3f times" % [i, s.spice.erg_total[i] / o.spice.erg_total[i]])
		var again := reopened(s); ok(range(Data.ERGS.size()).filter(again.spice.bears) == open and again.spice.erg_total == s.spice.erg_total and again.spice.erg_left == s.spice.erg_left, "%s: the same fields in a save" % id)
		ok(open == ([0, 2, 4, 7] if id == "ear" else range(8)) and absf(s.spice.reserve / o.spice.reserve - 1.0) < 0.001, "%s: %s, %.0f in all" % [id, open, s.spice.reserve]); s.level = 16; s.credits = 1e12; s.request(1, "charter", [1]); s.request(1, "charter", [2]); ok(s.claims[2] and s.claims[1] == (id != "ear"), "a field without any has no charter")
		var part := func(l: int) -> float: return open.reduce(func(n, i): return n + (s.spice.erg_total[i] if Data.ERGS[i].level <= l else 0.0), 0.0) / s.spice.reserve
		for l in range(1, Data.PROPHECIES.size()): ok(part.call(l - 1) >= float(Data.PROPHECIES[l].pct) - 0.001, "%s: rank %d is within reach: %.3f of %.3f" % [id, l, part.call(l - 1), Data.PROPHECIES[l].pct])
	for id: String in ["", "swords", "first"]:
		var s := under(id); s.level = 14; s.raid_t = 100.0; var raids := 0; for i in 20000: s.parts.wrath.anger(i % 4, 1.0); s._raid_second(); raids += int(not s.raid.is_empty())
		ok((raids == 0) == (id == "swords"), "%s: %d s of raids" % [id, raids]); s = under(id); s.level = 15; s.great = true; s.raid_t = 1e9; for i in 100: s._raid_second()
		ok(s.raid.is_empty() == (id == "swords"), "%s: the last rank" % id); s.objective = Data.step("raid"); s.raids_won = 0; s._obj_look(); ok((s.objective > Data.step("raid")) == (id == "swords"), "the guide goes on"); ok(is_equal_approx(s.price("plate"), 2.5 * (0.9 if id == "swords" else 1.0)), "%.3f for a plate" % s.price("plate")); s.credits = 0.0; ok(is_equal_approx(s.market_sell("plate", 100), under("").market_sell("plate", 100) * (0.9 if id == "swords" else 1.0)), "and sold")
		var g := s.spawn("harvester", Vector2.ZERO, "leviathan"); g.hopper = 100.0; s.credits = 0.0; s._bulk(g, 100.0, 6.0); ok(is_equal_approx(s.credits, 600.0 * s.cost_mul() * (0.9 if id == "swords" else 1.0)), "and abroad: %.0f" % s.credits)
	for id: String in ["", "vine", "first"]:
		var s := under(id); ok(s.mod("land_heal") == (2.0 if id == "vine" else 1.0), "it heals"); var b := s.fac.add("smelter", Vector2i(40, 40), 0); s.parts.land.fix(0.0); run(s, 3); ok(is_equal_approx(s.fac.nat.felt(b.id).x, 1.0 if id == "vine" else 1.12), "%s: a withered smelter works %.2f times as fast" % [id, s.fac.nat.felt(b.id).x])
	var back := func(id: String) -> float: var s := under(id); s.parts.land.fix(0.45); var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); s.spice.take(c, 1e9, 0.0); run(s, 40.05); return s.spice.amount_at(c)
	var usual: float = back.call(""); ok(usual > 0.0 and absf(back.call("vine") / usual - 2.0) < 0.02 and is_equal_approx(back.call("first"), usual), "manna is back twice as fast")
	var made := {}; var drawn := {}
	for id: String in ["", "tongues", "first"]:
		var s := under(id); s.parts.land.fix(0.45); s.fac.add("reactor", Vector2i(60, 40), 0).inv = {canned = 50}; for i in 20: s.fac.add("turbine", Vector2i(60 + i * 3, 60), 0)
		var b := s.fac.add("smelter", Vector2i(40, 40), 0); s.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 1000}
		for i in 200: run(s, 1); b.out = {}
		made[id] = s.fac.made.get("plate", 0); drawn[id] = s.fac.draw; ok(s.fac.sat == 1.0, "enough power")
	ok(absf(made.tongues / float(made[""]) - 1.2) < 0.08 and made.first == made[""], "plates: %s" % [made]); ok(is_equal_approx(drawn.tongues / drawn[""], 1.333) and drawn.first == drawn[""], "power: %s" % [drawn])
	for k in Data.MODS: ok(under("first").mod(k) == 1.0, "%s as it was" % k)

## Everything that is offered does what it is for before anybody there has learned it, given what it runs on.
func test_aboard_alone() -> void:
	var s := laden(); var f: Flood = s.parts.flood; f.chosen = "first"; var offered: Array = f.cargo().filter(func(r): return r.kind == "building").map(func(r): return r.id); ok(offered.size() > 12, "%s" % [offered])
	for k: String in offered:
		f.rows = [{part = "flood", kind = "building", id = k, name = "", icon = "", who = "", data = null}]; var n := f.heir(); n.raid_t = 1e9; n.storm_t = 1e9; n.rogue_t = 1e9; n.contract_t = 1e9; n.rules.plagues = false; n.clock = 0.5; var p := n.join(1, "A"); var d: Dictionary = Data.BUILDINGS[k]
		if k != "reactor": n.fac.add("generator", Vector2i(-30, 4), 0).inv = {fuel = 20}
		n._count_buildings(); run(n, 1.0); var spot := Vector2i.MAX; for mid: Vector2 in [Vector2(60, 0), Data.erg_center(0)]: for x in range(-20, 20): for y in range(-20, 20): if spot == Vector2i.MAX: var t := Vector2i(mid * 0.5) + Vector2i(x, y); if n.fac.can_place(k, t) == "": spot = t
		ok(spot != Vector2i.MAX, k + " has a place"); if spot == Vector2i.MAX: continue
		p.pos = n.terrain.at(Vector2(spot) * 2.0); var had := {gen = n.fac.gen, cap = n._cap, credits = n.credits, life = n.parts.land.at(Vector2(spot) * 2.0)}; n.request(1, "build", [k, spot, 0]); var b := n.fac.at(spot); ok(b != null and Factory.given(b) and not n.has_tech(d), k + " stands, and nobody knows how"); if b == null: continue
		ok(_works(n, b, had), k + " does what it is for")
func _works(n: Sim, b: Factory.B, had: Dictionary) -> bool:
	var c := b.center(); var made := func(r: String, of: Dictionary) -> bool: n.request(1, "recipe", [b.id, r]); b.inv = of; run(n, 30.0); return n.fac.made.get(r, 0) > 0
	match b.type:
		"silo": run(n, 1.0); return n._cap > had.cap
		"derrick", "sandpump", "windtrap": var e := b.pos + Vector2i(b.size, 0); n.fac.add("belt1", e, 0); var full := n.fac.add("crate", e + Vector2i(1, 0), 0); run(n, 30.0); return full != null and not full.inv.is_empty()
		"grove": n.parts.land.fix(0.5); n.parts.land.fix(-1.0); run(n, 120.0); return n.parts.land.at(c) > 0.55
		"refinery": return made.call("refined", {raw_spice = 30})
		"worm_pen": return made.call("bile", {feed = 10})
		"seller": n.fac.add("crate", b.pos + Vector2i(-6, 0), 0); b.inv = {plate = 50}; run(n, 20.0); return n.credits > had.credits
		"solar": run(n, 1.0); return n.fac.gen > had.gen
		"generator", "reactor": b.inv = {fuel = 10} if b.type == "generator" else {canned = 10}; run(n, 2.0); return n.fac.gen > had.gen
		"thumper": run(n, 0.2); return n.noises().any(func(q): return q[0] == c and q[1] > 20.0)
		"turret": var e := n.spawn("enemy", c + Vector2(6, 0), "raider"); e.maxhp = 1e4; e.hp = 1e4; n._towers(); return e.hp < 1e4
		"harpoon": var e := n.spawn("worm", c + Vector2(9, 0)); e.state = "circle"; e.maxhp = 1e4; e.hp = 1e4; n._towers(); return e.hp < 1e4
		"repair": var o := n.fac.add("crate", b.pos + Vector2i(-3, 0), 0); n.hurt_building(o, 20.0); var was := o.hp; run(n, 2.0); return o.hp > was
		"barracks": run(n, 40.0); return n.ents.values().any(func(e): return e.kind == "guard" and e.home == b.id)
		"dock": var h := n.spawn("harvester", Data.erg_center(0)); return n._carryall(h)
		"shrine": n.parts.land.fix(1.0); return n.parts.land.pilgrims() == 10
		"catapult", "statue": return true   # one is climbed into, whoever built it, and the other one stands there
	return false

## With half the fields the second charter comes at rank 5. Until then the guide goes on without it, and then it comes back to it once.
func test_guide_ear() -> void:
	var c := Data.step("charter")
	for id: String in ["ear", "", "swords"]:
		var s := under(id); var told := []; s.emit = func(m, d, _p = 0): if m == "obj": told.append(d[0])
		s.level = 3; s.objective = Data.step("raid"); s.raids_won = 1; s._obj_look(); s._obj_look(); if id != "ear": ok(s.objective == c, "%s: the charter comes next" % id); continue
		ok(s.objective == c + 1 and told.back() == c + 1, "left out: %s" % [told]); var cash := s.credits; s.stats.autos = 1; s._obj_look(); ok(s.objective == Data.step("steel") and s.credits > cash, "later steps do not wait"); s = reopened(s); s.join(1, "A"); s.level = 4; s._obj_look(); ok(s.objective == Data.step("steel"), "nor at rank 4")
		s.level = 5; s._obj_look(); ok(s.objective == c, "now one can be had"); s = reopened(s); s.join(1, "A"); s._obj_look(); ok(s.objective == c, "it stays so in a save"); s.credits = 1e6; s.request(1, "charter", [2]); ok(s.claims[2], "bought"); s._obj_look(); ok(s.objective == Data.step("steel"), "and on where they were: %d" % s.objective)
		for i in 5: s._obj_look()
		ok(s.objective == Data.step("steel"), "once"); s = under(id); s.level = 6; s.objective = c; s._obj_look(); ok(s.objective == c, "whoever is far enough does it in its turn"); s.claims[2] = true; s._obj_look(); ok(s.objective == c + 1, "and goes on")
		var bad := s.to_save(); bad.put_off = 7; ok(Sim.from_save(bad).put_off == "", "nonsense in a save")

## A machine that came along does in a tablet what it does by hand.
func test_tablet_brought() -> void:
	for came: bool in [true, false]:
		var s := under("first"); s.techs.erase("fuel"); s.brought = ["refinery"] if came else []; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(80, 0)); s.parts.tablets._add(Pattern.sound({name = "Fuel", size = Vector2i(3, 3), rows = [["refinery", 0, 0, 0, "fuel", ""]]})[0], "A")
		var at := Vector2i.MAX; for x in range(30, 50): for y in range(-10, 10): if at == Vector2i.MAX and s.fac.can_place("refinery", Vector2i(x, y)) == "": at = Vector2i(x, y)
		s.request(1, "tablet_lay", [s.parts.tablets.list[0].id, at, 0]); run(s, 1.0); var b := s.fac.at(at); ok(b != null and b.type == "refinery" and (b.recipe == "fuel") == came, "came along: %s, and makes %s" % [came, b.recipe if b else "nothing"])

## They hunt whoever is near, but no young garden near its home. Later every second one goes for what is loudest.
func test_giants() -> void:
	var s := under("giants"); s.level = 0; s.emit = func(_m, _d, _p = 0): pass
	var f: Flood = s.parts.flood; f._cross(); var e: Sim.Ent = s.ents.values().filter(func(q): return q.sub == "old")[0]; ok(e.state == "roam" and e.pos.distance_to(s.home()) >= 300.0 and e.to.distance_to(s.home()) >= 300.0, "from deep to deep"); var from := e.pos; run(s, 60); ok(e.state == "roam" and e.pos.distance_to(from) > 40.0, "on its way: %.0f m" % e.pos.distance_to(from)); s.hurt_worm(e, 50.0, "A"); ok(e.hp == e.maxhp, "nothing hurts one that only passes")
	var p: Sim.P = s.players[1]; var q := e.pos; for i in 60: q = e.pos + Vector2.from_angle(i * 0.7) * 40.0; if not s.terrain.is_rock(q.x, q.y): break
	p.pos = s.terrain.at(q); p.moving = true; p.run = true; run(s, 0.2); ok(e.state == "approach", "it hunts somebody 40 m away: " + e.state); e.pos = s.home() + Vector2(204, 0); e.yaw = PI * 0.5; e.state = "circle"; s.tick(); ok(e.state == "leave", "but not near home"); run(s, 8); ok(not s.ents.has(e.id), "gone")
	var o := reopened(s); ok(is_equal_approx(o.parts.flood._walk, f._walk) and o.covenant == "giants", "its clock is kept"); ok(under("").parts.flood.keep() == {}, "and nothing in a garden without")
	s.level = 6; f._walk = 0.5; f._walks = 1; p.pos = s.terrain.at(s.home()); var h := s.spawn("harvester", Data.erg_center(1)); h.hp = 1000; h.maxhp = 1000; h.dig = true; h.auto = true; h.state = "dig"; f._giants(); var l := s.ents.values().filter(func(w): return w.sub == "old"); ok(l.size() == 1 and l[0].state == "approach" and l[0].target.distance_to(h.pos) < 1.0, "for the loudest")
	s.ents.erase(l[0].id); f._walk = 0.5; f._giants(); l = s.ents.values().filter(func(w): return w.sub == "old"); ok(l.size() == 1 and l[0].state == "roam", "the next one only passes")
	s.parts.flood.phase = 1; f._walk = 0.5; f._giants(); ok(s.ents.values().filter(func(w): return w.sub == "old").size() == 1 and f._walk == 0.5, "none sets out in the flood"); f.phase = 0

func test_covenant_offer() -> void:
	var seen := {}; for i in 200: var l := Flood.offered(i); for k in l: seen[k] = true; ok(l.size() == 3 and l[0] != l[1] and l[1] != l[2] and l[0] != l[2] and l == Flood.offered(i), "three: %s" % [l])
	ok(seen.size() == 8, "all come up: %d" % seen.size())
	# they are asked when the light comes. A tie and silence take the first
	for q: Array in [[[1, 1], 1], [[2, -1], 2], [[0, 2], 0], [[-1, -1], 0]]:
		var s := rains(); var f: Flood = s.parts.flood; var votes := []; s.emit = func(m, d, _p = 0): if m == "vote": votes.append(d)
		var seed := f.heir().seed if q[1] == 1 else 0; f._shut(); f.t = 39.9; run(s, 8.0); ok(f.phase == 3 and votes.size() == 2 and votes[0][0] == "covenant" and votes[0][1] == "What shall be the covenant?", "asked once each: %d" % votes.size()); if votes.is_empty(): return
		var l: Array = f.state().offer; if seed: ok(l == Flood.offered(seed), "for the garden to come")
		ok(votes[0][2] == l.map(func(k): return Data.COVENANTS[k].name) and f.state().chosen == "", "by name: %s" % [votes[0][2]]); for i in 2: if q[0][i] >= 0: s.request(i + 1, "vote", ["covenant", q[0][i]])
		run(s, 40); ok(f.phase == 4 and f.chosen == l[q[1]] and f.heir().covenant == l[q[1]], "%s: %s" % [q, f.chosen]); ok(reopened(s).parts.flood.chosen == f.chosen, "kept")
	var s := rains(); var f: Flood = s.parts.flood; f._shut(); f.t = 39.9; run(s, 8.0); var o := reopened(s); o.join(1, "A"); run(o, 1.0); ok(o.parts.votes.of("covenant") != null, "asked again in a world that was opened in between"); run(o, 40); ok(o.parts.flood.phase == 4 and o.parts.flood.chosen != "", "and it goes on")
	# whoever drops out has chosen nothing, neither while it is asked nor while it waits in line
	for early: bool in [false, true]:
		s = rains(); f = s.parts.flood; f._shut(); f.t = 39.9; if early: s.parts.votes.ask("other", "Which?", ["This", "That"], [1, 2], 20.0, func(_i, _v): pass)
		run(s, 8.0)
		ok(s.parts.votes.of("covenant") != null and (s.parts.votes.now() == s.parts.votes.of("covenant")) != early, "it is asked" if not early else "it waits"); s.leave(1); s.leave(2); run(s, 60); ok(f.chosen == "" and f.phase == 3, "nobody is there, and nothing is chosen: %s" % f.chosen)
		s.join(3, "C"); run(s, 30); var q := s.parts.votes.now() as Vote; ok(q != null and q.voters == [3], "who comes back is asked"); s.request(3, "vote", ["covenant", 2]); run(s, 40); ok(f.phase == 4 and f.chosen == f.state().offer[2], "and has the say: %s" % f.chosen)
	s = rains(); f = s.parts.flood; f._shut(); f.t = 39.9; run(s, 8.0); s.leave(1); run(s, 40); ok(f.chosen == f.state().offer[0], "one who stays and says nothing: the first")

class Mantle extends Part:
	var worn := {}
	func follow(old: Part) -> void: worn = old.worn.duplicate(true)
func test_follow() -> void:
	var s := rains(); ok(Part.new().cargo() == [], "nothing by itself"); Part.new().unload({}); Part.new().follow(null); var a := Mantle.new(); a.worn = {A = [1, 2]}; var b := Mantle.new(); b.follow(a); a.worn.A[0] = 9; ok(b.worn == {A = [1, 2]}, "a copy")
	s.rules.pranks = false; var seen := []; for k in s.parts: seen.append(k)
	var n: Sim = s.parts.flood.heir(); ok(n.rules == s.rules and n.parts.keys() == seen and n.players.is_empty() and n.time == 0.0 and not n.finished and n.level == 0, "the same rules in a young world"); n.rules.pranks = true; ok(not s.rules.pranks, "its own"); s.forget(); n.join(1, "A"); run(n, 5); ok(n.parts.flood.phase == 0, "and it lives by itself")

# ---------------------------------------------------------------- the console
## The language of the console alone. What it prints goes to `log`, what leaves for the host to `sent`.
func cvars(log: Array, sent := [], may := [false]) -> Cvars:
	var c := Cvars.new(); c.out = func(t, _k := ""): log.append(t)
	c.remote = func(name, args): sent.append([name, Array(args)])
	c.cheats = func(): return may[0]
	c.add_cmd("say", func(_a, raw): log.append("say " + raw)); return c
func said(c: Cvars, log: Array, line: String) -> Array: log.clear(); c.run(line); return log.duplicate()

func test_console_words() -> void:
	for q: Array in [["", []], ["  \n ;; ;\n", []], ["fov 90", [["fov", "90"]]], ["a;b ; c", [["a"], ["b"], ["c"]]], ["say \"a;b\" ;c", [["say", "a;b"], ["c"]]], ["a // b; c\nd", [["a"], ["d"]]], ["a \"// no\" b", [["a", "// no", "b"]]],
			["bind \"x\" \"god; noclip\"", [["bind", "x", "god; noclip"]]], ["say \"open; end\nnext", [["say", "open; end"], ["next"]]], ["a \"\" b", [["a", "", "b"]]], ["a\r\nb\tc", [["a"], ["b", "c"]]], ["a\"b\"c", [["a", "b", "c"]]], ["connect 10.0.0.1:27015", [["connect", "10.0.0.1:27015"]]],
			["map a/b //c", [["map", "a/b"]]], ["say שלום \"é ü\" 名", [["say", "שלום", "é ü", "名"]]], ["\"", [[""]]], ["//", []], ["a//b", [["a"]]], ["\"unclosed", [["unclosed"]]]]:
		var got := Cvars.split(q[0]).map(func(a): return Array(a)); ok(got == q[1], "%s: %s" % [q[0].c_escape(), got])
	ok(Cvars.split("a b")[0] is PackedStringArray, "packed"); for s: String in ["", "a b", "a;b", "// x", "x"]: ok(Array(Cvars.split("x " + Cvars.quote(s))[0]) == ["x", s], "through quotes: " + s)
	ok(Cvars.quote("a \"b\"\nc") == "\"a 'b' c\"", "nothing gets out of quotes: " + Cvars.quote("a \"b\"\nc")); var log := []; var c := cvars(log)
	ok(said(c, log, "say  a  \"b;  c\" // d") == ["say a  \"b;  c\""], "as it was typed: %s" % [log]); ok(said(c, log, "\"\" x; \"\"") == [], "no name")
	ok(said(c, log, "FOO x;echo a  \"b  c\"") == ["Unknown command: FOO", "echo a b  c".substr(5)], "unknown: %s" % [log])

func test_console_vars() -> void:
	var log := []; var c := cvars(log); var had := []; var v := c.add_var("fov", "70.0", "How wide.", Cvars.ARCHIVE, {low = 55, high = 110, changed = func(q, old): had.append([q.value, old])})
	ok(said(c, log, "fov") == ["\"fov\" = \"70\" min. 55 max. 110", " archive", " - How wide."], "alone: %s" % [log]); ok(said(c, log, "FOV 80.50") == [] and v.value == "80.5" and c.num("Fov") == 80.5, "set: " + v.value)
	ok(said(c, log, "fov")[0] == "\"fov\" = \"80.5\" ( def. \"70\" ) min. 55 max. 110", "with its default: %s" % [log]); c.run("fov 80.5; fov 080.500"); ok(had == [["80.5", "70"]], "told once: %s" % [had])
	for q: Array in [["1000", "110"], ["-5", "55"], ["1e999", "110"], ["-1e999", "55"], ["nan", "55"], ["frog", "55"], ["1e2", "100"], ["60.1234567", "60.123457"], ["\"\"", "55"]]: c.run("fov " + q[0]); ok(v.value == q[1], "fov %s: %s" % [q[0], v.value])
	c.add_var("free", "0"); for q: Array in [["-0", "0"], ["1e999", "0"], ["-3.10", "-3.1"], ["0.30000000000000004", "0.3"], ["100", "100"], ["abc", "0"]]: c.run("free " + q[0]); ok(c.text("free") == q[1], "free %s: %s" % [q[0], c.text("free")])
	var o := c.add_var("shade", "High", "", 0, {options = ["Off", "Low", "Very high", "High"]}); c.run("shade low"); ok(o.value == "Low" and c.on("shade"), "by name"); c.run("shade 2"); ok(o.value == "Very high" and c.num("shade") == 2.0, "by place"); c.run("shade very high"); ok(o.value == "Very high", "without quotes"); c.run("shade 0"); ok(o.value == "Off" and not c.on("shade"), "the first is off")
	for q in ["4", "-1", "blue", "99999999999999999999"]: ok(said(c, log, "shade " + q) == ["\"shade\" can be: Off, Low, Very high, High"] and o.value == "Off", "no such thing: %s" % [log])
	c.add_var("size", "4", "", 0, {options = ["2", "4", "8"]}); c.run("size 2"); ok(c.text("size") == "2" and c.num("size") == 2.0, "the word before the place")
	c.add_var("name", ""); for q: Array in [["007", "007"], ["The Gardener", "The Gardener"], ["\"a;  b\"", "a;  b"], ["\"\"", ""], ["1.50", "1.50"]]: c.run("name " + q[0]); ok(c.text("name") == q[1], "words stay: " + c.text("name"))
	ok(c.text("none") == "" and c.num("none") == 0.0 and not c.on("none"), "nothing there"); ok(said(c, log, "fov 70") == [] and said(c, log, "help FOV").size() == 3, "help")

## Its truth is somewhere else, as that of a setting is.
func test_console_elsewhere() -> void:
	var log := []; var c := cvars(log); var kept := {v = 80.0}; var had := []; var writes := []; var write := func(s): writes.append(s); kept.v = minf(s.to_float(), 90.0)
	var v := c.add_var("fov", "70", "", 0, {read = func(): return str(kept.v), write = write, changed = func(q, old): had.append([old, q.value])}); ok(v.value == "80" and c.num("fov") == 80.0, "read: " + v.value)
	kept.v = 60.0; ok(c.text("fov") == "60" and c.complete("fov") == [["fov", "60"]] and said(c, log, "fov")[0] == "\"fov\" = \"60\" ( def. \"70\" )", "always what it is now")
	c.run("fov 60"); ok(writes.is_empty() and had.is_empty(), "nothing new"); c.run("fov 200"); ok(writes == ["200"] and v.value == "90" and had == [["60", "90"]], "what became of it: %s" % [had]); c.run("fov 100"); ok(had.size() == 1, "it did not move")

func test_console_flags() -> void:
	var log := []; var sent := []; var may := [false]; var c := cvars(log, sent, may); var had := []; var runs := []
	c.add_var("r_x", "0", "", Cvars.CHEAT, {changed = func(q, _o): had.append(q.value)}); c.add_var("sv_y", "1", "", Cvars.SERVER | Cvars.NOTIFY, {low = 0, high = 5}); c.add_var("sv_z", "0", "", Cvars.SERVER | Cvars.CHEAT); c.add_var("sv_word", "", "", Cvars.SERVER | Cvars.PROTECTED | Cvars.NOTIFY)
	c.add_cmd("god", Callable(), "No harm.", Cvars.SERVER | Cvars.CHEAT); c.add_cmd("kick", Callable(), "", Cvars.SERVER | Cvars.ADMIN); c.add_cmd("fly", func(a, _r): runs.append(a), "", Cvars.CHEAT)
	ok(said(c, log, "god") == ["Can't use cheat command god in multiplayer, unless the server has sv_cheats set to 1."], "%s" % [log]); ok(said(c, log, "r_x 1;fly;sv_z 1;toggle r_x;incrementvar r_x 0 9 1").size() == 5 and c.text("r_x") == "0" and runs.is_empty() and sent.is_empty(), "nothing without: %s" % [log]); ok(said(c, log, "r_x")[0] == "\"r_x\" = \"0\"", "but it may be read")
	may[0] = true; ok(said(c, log, "r_x 1;fly a;sv_z 2;God on 2;kick \"a b\"") == [] and c.text("r_x") == "1" and runs.size() == 1, "all of it: %s" % [log]); ok(sent == [["sv_z", ["2"]], ["god", ["on", "2"]], ["kick", ["a b"]]] and c.text("sv_z") == "0", "the host decides: %s" % [sent])
	sent.clear(); c.run("sv_y 99; toggle sv_y; reset sv_y; incrementvar sv_y 0 5 2"); ok(sent == [["sv_y", ["5"]], ["sv_y", ["0"]], ["sv_y", ["1"]], ["sv_y", ["3"]]] and c.text("sv_y") == "1", "every way there: %s" % [sent])
	log.clear(); sent.clear(); c.tell("SV_Y", "3"); c.tell("sv_y", "3"); c.tell("nothing", "1"); ok(c.text("sv_y") == "3" and log == ["Server cvar 'sv_y' changed to 3"] and sent.is_empty(), "the host's word, said once: %s" % [log])
	c.tell("r_x", "4"); may[0] = false; had.clear(); log.clear(); c.reset(Cvars.CHEAT); ok(had == ["0"] and c.text("sv_y") == "3" and log.is_empty(), "cheats over: %s" % [had]); c.tell("sv_z", "1"); c.reset(Cvars.SERVER); ok(c.text("sv_z") == "0" and c.text("sv_y") == "1" and sent.is_empty() and log.is_empty(), "a world left")
	ok(said(c, log, "kick").is_empty() and said(c, log, "help kick") == ["\"kick\"", " server admin"] and said(c, log, "help sv_y")[1] == " server notify", "flags: %s" % [log])
	log.clear(); c.tell("sv_word", "Shibboleth"); for l in ["sv_word", "help sv_word", "find word", "find shib", "cvarlist", "differences", "toggle sv_word a b", "incrementvar sv_word 0 9 1"]: c.run(l)
	ok(log.size() > 8 and "***PROTECTED***" in str(log) and not "hibboleth" in str(log).to_lower(), "never printed: %s" % [log]); ok(not "hibbol" in str(c.complete("sv_") + c.complete("sv_word") + c.complete("sv_word S") + c.complete("toggle sv_word ")), "nor offered")

func test_console_alias() -> void:
	var log := []; var c := cvars(log)
	ok(said(c, log, "alias two \"echo 1; echo 2\"; two; TWO; echo 3") == ["1", "2", "1", "2", "3"], "in its place: %s" % [log]); ok(said(c, log, "alias p echo \"a;b\"; p") == ["a;b"], "bare: %s" % [log]); ok(said(c, log, "alias") == ["Current alias commands:", "p : echo \"a;b\"", "two : echo 1; echo 2"], "the list: %s" % [log])
	ok(said(c, log, "alias p") == ["p : echo \"a;b\""] and said(c, log, "alias p \"\"; p; alias q; q") == [], "empty: %s" % [log]); ok(said(c, log, "unalias two; two; unalias two") == ["Unknown command: two", "unalias:  no alias named two"], "gone: %s" % [log])
	c.run("alias say \"echo instead\""); ok(said(c, log, "say x") == ["instead"], "before a command of that name"); c.run("unalias say"); ok(said(c, log, "say x") == ["say x"], "which is still there"); c.run("alias \"\" x"); ok(not c.aliases.has(""), "no name")
	c.run("alias +a \"echo down\""); ok(said(c, log, "+a;-a") == ["down"], "a key goes up: %s" % [log]); c.run("alias -a \"echo up\""); ok(said(c, log, "+a;-a;-b;+b") == ["down", "up", "Unknown command: -b", "Unknown command: +b"], "a pair: %s" % [log])
	for l: Array in [["alias a a", 1], ["alias a \"b;b\"; alias b \"a;a\"", 1], ["alias a \"echo x; a; echo never\"", 101]]: c.run(l[0]); var got := said(c, log, "a; echo after"); ok(got.size() == l[1] and got.back().begins_with("Endless loop") and "never" not in got, "%s ends: %d" % [l[0], got.size()]); ok(said(c, log, "echo on") == ["on"], "and all goes on")
	for i in 40: c.run("alias m%d \"m%d;m%d\"" % [i, i + 1, i + 1])
	var t := Time.get_ticks_msec(); ok(said(c, log, "m0").back().begins_with("Endless loop") and Time.get_ticks_msec() - t < 2000, "a million out of forty: %d ms" % (Time.get_ticks_msec() - t))
	c.add_cmd("exec", func(a, _r): c.run("echo in " + a[0]); c.run("echo out")); ok(said(c, log, "exec 1; echo end") == ["in 1", "out", "end"], "a file in a line: %s" % [log]); c.add_cmd("exec2", func(_a, _r): c.run("exec2")); ok(said(c, log, "exec2").size() == 1, "a file that opens itself: %s" % [log])
	c.cmds.clear(); c = Cvars.new(); c.run("alias x wait; x"); var keep: WeakRef = weakref(c); c = null; ok(keep.get_ref() == null, "nothing holds it")

func test_console_wait() -> void:
	var log := []; var c := cvars(log); var after := func(n: int): log.clear(); for i in n: c.frame()
	c.run("echo 1; wait; echo 2; wait 3; echo 3"); ok(log == ["1"], "held"); after.call(1); ok(log == ["2"], "one frame: %s" % [log]); after.call(2); ok(log == [], "not yet"); after.call(1); ok(log == ["3"], "three: %s" % [log]); after.call(5); ok(log == [], "once")
	c.run("alias a \"echo a1; wait 2; echo a2\"; alias b \"a; wait; echo b\""); ok(said(c, log, "b; echo c") == ["a1", "c"], "only the rest of its own text: %s" % [log]); after.call(1); ok(log == ["b"], "the outer one: %s" % [log]); after.call(1); ok(log == ["a2"], "the inner one: %s" % [log])
	ok(said(c, log, "wait 0; echo x; wait -5; echo y; wait frog; echo z") == ["x", "y", "z"], "no time"); ok(said(c, log, "wait 99999999999999999999; echo x; wait") == [] and c._late.size() == 1, "long"); c._late.clear(); c.run("wait\nwait\necho x"); after.call(1); ok(log == [], "two lines"); after.call(1); ok(log == ["x"], "of a file")
	c.run("alias l \"echo l; wait; l\"; l"); after.call(500); ok(log.size() == 500, "a loop that waits may go on: %d" % log.size()); c.run("unalias l"); after.call(3); ok(log == ["Unknown command: l"] and c._late.is_empty(), "until it is taken away: %s" % [log])
	c.run("alias f \"wait; f; f\"; f"); after.call(50); ok(log == ["Too many lines are waiting, all of them dropped."] and c._late.is_empty(), "a flood: %s" % [log]); ok(said(c, log, "echo on") == ["on"], "and on")

func test_console_steps() -> void:
	var log := []; var c := cvars(log); c.add_var("n", "0"); c.add_var("q", "low", "", 0, {options = ["low", "mid", "high"]}); var step := func(l: String, name := "n"): c.run(l); return c.text(name)
	ok(step.call("toggle n") == "1" and step.call("toggle n") == "0" and step.call("n 7;toggle n") == "0", "on and off"); ok([step.call("toggle n 2 4.0 6"), step.call("toggle n 2 4.0 6"), step.call("toggle n 2 4.0 6"), step.call("toggle n 2 4.0 6")] == ["2", "4", "6", "2"], "round"); ok([step.call("toggle q", "q"), step.call("toggle q", "q"), step.call("toggle q", "q"), step.call("toggle q HIGH mid", "q")] == ["mid", "high", "low", "high"], "options")
	c.run("n 0"); ok([step.call("incrementvar n 0 1 0.4"), step.call("incrementvar n 0 1 0.4"), step.call("incrementvar n 0 1 0.4"), step.call("incrementvar n 0 1 -0.4")] == ["0.4", "0.8", "0", "1"], "up, and round at the ends"); ok(said(c, log, "incrementvar n 0 5 1") == ["n = 2"], "said: %s" % [log])
	ok([step.call("multvar n 1 10 3"), step.call("multvar n 1 10 3"), step.call("multvar n 1 10 0")] == ["6", "10", "1"], "times, and no further"); ok(step.call("reset n") == "0" and step.call("reset q", "q") == "low", "back")
	ok(said(c, log, "toggle; toggle no; incrementvar n 1; multvar; reset; reset no; unalias; find; help; help no; alias \"\"") == ["Usage:  toggle <cvarname> [value1] [value2] [value3]...", "cvar \"no\" not found", "Usage:  incrementvar varName minValue maxValue delta", "Usage:  multvar varName minValue maxValue factor", "Usage:  reset <cvarname>", "cvar \"no\" not found", "Usage:  unalias <name>", "Usage:  find <string>", "Usage:  help <cvarname>", "help:  no cvar or command named no", "Usage:  alias <name> <commands>"], "used wrongly: %s" % [log])

func test_console_lists() -> void:
	var log := []; var c := cvars(log); c.add_var("cl_b", "1", "Shows figs.", Cvars.ARCHIVE); c.add_var("cl_a", "x"); c.add_var("cl_secret", "0", "figs", Cvars.HIDDEN); c.add_cmd("pick_figs", Callable(), "", Cvars.CHEAT)
	ok(said(c, log, "cvarlist") == ["cvar list", "--------------", "cl_a\t: x\t: \t: ", "cl_b\t: 1\t: archive\t: Shows figs.", "--------------", "2 total convars"], "all: %s" % [log]); ok(said(c, log, "cvarlist CL_B").size() == 5 and log[-1] == "1 convars for [CL_B]", "some: %s" % [log])
	ok(said(c, log, "cmdlist pick") == ["cmd list", "--------------", "pick_figs\t: cheat\t: ", "--------------", "1 concommands for [pick]"], "commands: %s" % [log]); ok(said(c, log, "find FIGS") == ["\"cl_b\" = \"1\"", " archive", " - Shows figs.", "\"pick_figs\"", " cheat"], "names and help: %s" % [log])
	ok(said(c, log, "differences") == [] and said(c, log, "cl_a y; cl_secret 1; differences") == ["\"cl_a\" = \"y\" ( def. \"x\" )"], "changed: %s" % [log]); ok(said(c, log, "cl_secret")[0] == "\"cl_secret\" = \"1\" ( def. \"0\" )", "a hidden one answers to its name")

func test_console_complete() -> void:
	var c := cvars([]); c.add_var("cl_fov", "70"); c.add_var("cl_fog", "low", "", 0, {options = ["low", "very high", "high"]}); c.add_var("cl_foe", "1", "", Cvars.HIDDEN); c.add_cmd("cl_fork", Callable(), "", 0, func(a): return ["salt", "Pepper", "salt and oil"] if a.size() == 1 else [a[0] + "_2"]); c.run("alias cl_foam \"echo\"; alias cl_fork x; cl_fov 90; alias \"cl_fo x\" y")
	ok(c.complete("CL_FO") == [["\"cl_fo x\"", ""], ["cl_foam", ""], ["cl_fog", "low"], ["cl_fork", ""], ["cl_fov", "90"]], "by the beginning, with what they are: %s" % [c.complete("CL_FO")]); c.run("unalias cl_fork")
	ok(c.complete("") == [] and c.complete("   ") == [] and c.complete("zz") == [] and c.complete("say x; ") == [] and c.complete("x // cl_f") == [], "nothing to say"); ok(c.complete("say \"a;b\"; cl_fov") == [["say \"a;b\"; cl_fov", "90"]] and c.complete("  cl_fov") == [["  cl_fov", "90"]], "the last command of the line")
	ok(c.complete("cl_fog ") == [["cl_fog low", ""], ["cl_fog \"very high\"", ""], ["cl_fog high", ""]] and c.complete("cl_fog V") == [["cl_fog \"very high\"", ""]] and c.complete("cl_fog \"ve") == [["cl_fog \"very high\"", ""]] and c.complete("cl_fog low ") == [] and c.complete("cl_fov ") == [], "options: %s" % [c.complete("cl_fog ")])
	ok(c.complete("cl_fork ") == [["cl_fork Pepper", ""], ["cl_fork salt", ""], ["cl_fork \"salt and oil\"", ""]] and c.complete("cl_fork p") == [["cl_fork Pepper", ""]] and c.complete("cl_fork a ") == [["cl_fork a a_2", ""]], "of a command: %s" % [c.complete("cl_fork ")])
	ok(c.complete("toggle cl_fo") == [["toggle cl_fog", ""], ["toggle cl_fov", ""]] and c.complete("toggle cl_fog h") == [["toggle cl_fog high", ""]] and c.complete("unalias cl_foa") == [["unalias cl_foam", ""]] and c.complete("help cl_fork") == [["help cl_fork", ""]], "its own"); ok(c.complete("echo c") == [] and c.complete("nothing c") == [], "no arguments known")
	for i in 600: c.add_var("%s_name_%d" % [["cl", "sv", "r", "mat"][i % 4], i], str(i), "Help", 0, {read = func(): return str(i)})
	c.complete("c"); var worst := 0; for l in ["c", "s", "cl_name_1", "say x; mat_name_59", "toggle s", "zz"]: var best := 1000000; for i in 5: var t := Time.get_ticks_usec(); c.complete(l); best = mini(best, Time.get_ticks_usec() - t); worst = maxi(worst, best); if i == 4: print("  complete '%s': %d us, %d rows" % [l, best, c.complete(l).size()])
	ok(worst < 3000, "in no time: %d us" % worst)   # a tenth of that by itself, but other tests run on the same cores

func test_console_flood() -> void:
	var log := []; var c := cvars(log); var t := Time.get_ticks_msec()
	for q: Array in [["x".repeat(100000), 1], ["\"".repeat(100001), 0], ["\"" + "a;".repeat(50000), 1], [";".repeat(100000), 0], ["echo a;".repeat(14000), 14000], ["say " + "a ".repeat(50000), 1], ["/".repeat(100000), 0], ["名;".repeat(50000), 50000], ["\n\"\n;".repeat(25000), 0]]: var got: int = said(c, log, q[0]).size(); ok(got == q[1], "100 kB of %s: %d" % [q[0].left(6).c_escape(), got])
	ok(said(c, log, "x".repeat(100000))[0].length() < 200, "said in short"); ok(c.complete("x ".repeat(50000)) == [], "nothing for that"); ok(Time.get_ticks_msec() - t < 5000, "in %d ms" % (Time.get_ticks_msec() - t)); print("  900 kB in %d ms" % (Time.get_ticks_msec() - t))

func test_console_names() -> void:
	for q: Array in [["Refined manna", "refined_manna"], ["Ram's horn", "rams_horn"], ["  Balm of   Gilead! ", "balm_of_gilead"], ["Shem’s Ark (2)", "shems_ark_2"], ["Größe", "größe"], ["名前", "名前"], ["!?", ""], ["", ""], ["a_b", "a_b"]]: ok(Cvars.slug(q[0]) == q[1], "%s: %s" % [q[0], Cvars.slug(q[0])])
	var t := {refined = {name = "Refined manna"}, raw_spice = {name = "Raw manna"}, worm = "Serpent", pen = "Serpent pit", scale = "Serpent scale", a = "Twin", b = "Twin", figs = "Olive", olive = "Figs"}; t[7] = "Seven"
	for q: Array in [["refined", "refined"], ["REFINED_manna", "refined"], ["refined manna", "refined"], ["ref", "refined"], ["r", ""], ["ra", "raw_spice"], ["serpent", "worm"], ["serpent_", "worm"], ["serp", ""], ["serpent_p", "pen"], ["twin", ""], ["b", "b"], ["figs", "figs"], ["oliv", "figs"], ["7", "7"], ["", ""], ["  ", ""], ["!", ""], ["manna", ""], ["nothing", ""]]: ok(Cvars.pick(t, q[0]) == q[1], "%s: %s" % [q[0], Cvars.pick(t, q[0])])
	for table: Dictionary in [Data.ITEMS, Data.BUILDINGS, Data.TECHS]: for k: String in table: var s := Cvars.slug(table[k].name); ok(s != "" and Cvars.pick(table, k) == k and (table.has(s) or Cvars.pick(table, s) == k), "%s is called %s, which is %s" % [k, s, Cvars.pick(table, s)])

# ---------------------------------------------------------------- the console, on the host
## A world in which `dev` is heard: rows of [who, kind, text], and what `dev_do` said as [who, "do", data].
func dev_world_(cheats := true, n := 2) -> Array:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; var heard := []
	s.emit = func(m, d, p = 0): if m in ["dev", "dev_do", "toast", "ach", "chat"]: heard.append([p, d[0], d[1]] if m == "dev" else [p, "do" if m == "dev_do" else m, d])
	for i in n: s.join(i + 1, ["Ada", "Bo", "Cy"][i])
	if cheats: s.request(1, "dev", ["sv_cheats", ["1"]])
	heard.clear(); return [s, s.parts.dev, heard]
func dev_(q: Array, who: int, line: String, ctx := {}) -> Array:
	q[2].clear(); for w: PackedStringArray in Cvars.split(line): q[0].request(who, "dev", [w[0], Array(w.slice(1)), ctx])
	return q[2].filter(func(r): return r[0] == who and r[1] in ["", "warn", "bad", "good"]).map(func(r): return r[2])
func bad_(q: Array) -> bool: return q[2].any(func(r): return r[1] == "bad")

func test_dev_rights() -> void:
	var q := dev_world_(false); var s: Sim = q[0]; var d: Dev = q[1]
	ok(dev_(q, 1, "god") == ["Can't use cheat command god in multiplayer, unless the server has sv_cheats set to 1."] and d.god.is_empty() and not d.cheated, "%s" % [q[2]])
	ok(dev_(q, 1, "ai_disabled 1") == ["Can't use cheat cvar ai_disabled in multiplayer, unless the server has sv_cheats set to 1."] and not d.still, "%s" % [q[2]])
	ok(dev_(q, 1, "foo") == ["Unknown command: foo"] and s.slow_state().parts.get("dev", {}) == {} and s.to_save().parts.get("dev") == null, "an ordinary world")
	dev_(q, 2, "sv_cheats 1"); ok(bad_(q) and not d.cheats(), "no guest decides that"); for l in ["kick Ada", "save", "sv_password x", "hostname x", "sv_pranks 0"]: dev_(q, 2, l); ok(bad_(q) and q[2].size() == 1, l)
	ok(not s.due and s.rules.pranks, "and nothing came of it"); dev_(q, 1, "SV_Cheats 1"); ok(d.cheats() and q[2].filter(func(r): return r[1] == "toast").size() == 1 and s.slow_state().parts.dev == {vars = {sv_cheats = "1"}} and not d.cheated, "the host does: %s" % [q[2]])
	ok(dev_(q, 2, "god") == ["godmode ON"] and d.god.has(2) and s.slow_state().parts.dev.god == [2] and d.cheated, "then everybody may"); dev_(q, 2, "god Ada"); ok(bad_(q) and not d.god.has(1), "but only for themselves"); dev_(q, 1, "god Bo"); ok(not d.god.has(2), "the host for all")
	dev_(q, 1, "sv_cheats 0"); dev_(q, 1, "sv_cheats 1"); ok(q[2].filter(func(r): return r[1] == "toast").is_empty(), "said once")
	s.dedicated = true; dev_(q, 1, "sv_cheats 0"); ok(bad_(q) and d.cheats(), "nobody who plays is the host of a server")
	var said := []; d.act(null, true, "sv_cheats", ["0"]); d.say = func(t, k): said.append([k, t])
	d.act(null, true, "sv_cheats", ["1"]); ok(d.cheats() and said == [["", "Server cvar 'sv_cheats' changed to 1"]], "its own console is: %s" % [said])
	said.clear(); d.act(null, true, "god", []); d.act(null, true, "god", ["bo"]); d.act(null, true, "sv_cheats", []); ok(said[0] == ["bad", "Which player?"] and d.god.has(2) and said[2][1].begins_with("\"sv_cheats\" = \"1\"") , "%s" % [said])
## All that the lists say is there, in words a player may read, and every name of it leads back.
func test_dev_lists() -> void:
	var d := Dev.new(); var v := Dev.vars()
	for k: String in Dev.CMDS: var r: Array = Dev.CMDS[k]; ok(d.has_method("_do_" + k) and k == k.to_lower() and r.size() == 4 and r[0] != "" and r[1] & Cvars.SERVER and not v.has(k), k); for l: String in r[2]: ok(l in ["", "player"] or not Dev.choices(l).is_empty(), "%s: %s" % [k, l])
	for k: String in v: ok(k == k.to_lower() and v[k].size() == 5 and v[k][1] != "" and v[k][0] is String and v[k][2] & Cvars.SERVER, k)
	for k in Data.MODS: ok(v.has("sv_mod_" + k), k)
	for k in Data.RULES: ok(v.has("sv_" + k), k)
	var old := RegEx.create_from_string("(?i)worm|spice|solari|thopter|sietch|windtrap|\\bsand\\b|thumper|desert|dune|airlifter")
	for l in ["item", "building", "tech", "gear", "gift", "plague", "kind", "npc", "thing", "house", "field", "input"]:
		var t := Dev.table(l); var c := Dev.choices(l); ok(c.size() == t.size() and c.size() > 0, l); for i in c.size(): ok(Dev.pick(t, c[i]) == str(t.keys()[i]), "%s %s leads to %s" % [l, c[i], Dev.pick(t, c[i])]); ok(old.search(c[i]) == null, "an old word: " + c[i])
	for r: Array in Dev.CMDS.values() + v.values(): ok(old.search(r[1] if r[1] is String else r[0]) == null, "an old word: %s" % [r])

func test_dev_body() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]
	dev_(q, 1, "god"); a.water = 50.0; s.take_hit(a, 50.0, Vector2.ZERO, true, ""); s.hurt_player(a, 50.0, Vector2.ZERO); s._thirst(a, 0.1, true); ok(a.hp == 100.0 and a.water == 100.0, "a god is not hurt"); ok(not s._safe(a), "and still rides, plays and keeps a beast"); dev_(q, 1, "god"); s.take_hit(a, 50.0, Vector2.ZERO, true, ""); ok(a.hp == 50.0, "and no god is")
	dev_(q, 1, "buddha"); s.take_hit(a, 500.0, Vector2.ZERO, true, ""); ok(a.hp == 1.0 and a.dead == 0.0, "never falls"); dev_(q, 1, "sethealth 30"); ok(a.hp == 30.0, "health"); s.trust = true; var blows := []; var was := s.emit; s.emit = func(m, x, _p = 0): if m == "strike": blows.append(x[0])
	s.hurt_player(a, 80.0, Vector2.ZERO); a.hp = 1.0; s.hurt_player(a, 80.0, Vector2.ZERO); ok(blows == [29.0], "their own machine does not see them fall either: %s" % [blows]); s.trust = false; s.emit = was; dev_(q, 1, "buddha")
	a.water = 3.0; dev_(q, 1, "drink"); ok(a.water == 100.0, "water"); a.pack = {}; dev_(q, 1, "give refined_manna 7"); ok(a.pack == {refined = 7}, "%s" % a.pack); dev_(q, 1, "give plate 9999"); ok(a.load() == s.pack_max(a), "no more than it holds"); dev_(q, 1, "give plate"); ok(bad_(q), "full"); a.pack = {}
	s.gear = {}; dev_(q, 2, "gear shepherds_crook"); ok(s.gear.get("Bo", []).size() == 1, "%s" % s.gear); dev_(q, 2, "gear all"); ok(s.gear.Bo.size() == Data.GEAR.size(), "all of it, once"); a.hp = 5.0; dev_(q, 1, "impulse 101"); ok(s.gear.Ada.size() == Data.GEAR.size() and a.hp == 100.0, "everything"); ok(not dev_(q, 1, "impulse 7").is_empty(), "nothing answers")
	dev_(q, 1, "hurtme 20"); ok(a.hp == 80.0, "hurt"); dev_(q, 1, "sv_cheats 0"); dev_(q, 2, "kill"); ok(b.dead > 0.0, "falling is no cheat"); dev_(q, 1, "sv_cheats 1"); dev_(q, 2, "drink"); ok(bad_(q), "not for the fallen")
	# raiders and serpents do not see who wants no notice
	var e := s.spawn("enemy", a.p2() + Vector2(1.5, 0), "raider"); e.maxhp = 60.0; e.hp = 60.0; e.state = "walk"; dev_(q, 1, "notarget"); a.hp = 100.0; run(s, 5); ok(a.hp == 100.0, "left alone"); a.run = true; a.moving = true; a.pos = s.terrain.at(Data.erg_center(0)); ok(s.noises().is_empty(), "and unheard"); dev_(q, 1, "notarget"); ok(s.noises().size() == 1, "heard again")
	e.pos = a.p2() + Vector2(1.5, 0); a.moving = false; dev_(q, 1, "ai_disabled 1"); var at := e.pos; run(s, 5); ok(a.hp == 100.0 and e.pos == at, "asleep"); dev_(q, 1, "ai_disabled 0"); run(s, 5); ok(a.hp < 100.0, "and awake")

func test_dev_world() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]
	s.credits = 0.0; dev_(q, 1, "talents 500; talents -200"); ok(s.credits == 300.0, "%s" % s.credits); dev_(q, 1, "talents -1e9"); ok(s.credits == 0.0, "none owes"); s.storage.plate = 5; dev_(q, 1, "stock \"iron plate\" 30"); var k := Cvars.pick(Data.ITEMS, "iron plate"); ok(k != "" and s.storage[k] == (35 if k == "plate" else 1030), "%s %s" % [k, s.storage.get(k)]); dev_(q, 1, "stock all"); ok(s.storage.gear == 1100, "a hundred of all")
	s.techs = {}; dev_(q, 1, "research " + Cvars.slug(Data.TECHS.harvester.name)); ok(s.techs == {harvester = true}, "%s" % s.techs); dev_(q, 1, "research all"); ok(s.techs.size() == Data.TECHS.size(), "all"); dev_(q, 1, "research all"); ok(bad_(q), "known")
	s.raid_t = 0.0; dev_(q, 1, "rank 5"); ok(s.level == 5 and s.raid_t == Data.WRATH.first and s.parts.wrath.coming >= 0, "rank %d" % s.level); s.raid_t = 1e9; dev_(q, 1, "rank 3"); ok(s.level == 5 and bad_(q), "never down"); dev_(q, 1, "rank 99"); ok(s.level == Data.PROPHECIES.size() - 1 and s.great, "no further than the last"); s.great = false; dev_(q, 1, "ent_remove_all serpent")
	dev_(q, 1, "charter singing_hills"); ok(s.claims[2] and not s.claims[1], "%s" % [s.claims]); dev_(q, 1, "charter all"); ok(not false in s.claims, "all"); dev_(q, 1, "objective 4"); ok(s.objective == 3, "%d" % s.objective); dev_(q, 1, "objective next"); ok(s.objective == 4, "the next")
	dev_(q, 1, "time 18"); ok(s.clock == 0.75, "%s" % s.clock); dev_(q, 1, "time 24"); ok(s.clock == 0.0, "midnight"); dev_(q, 1, "time 12"); dev_(q, 1, "storm"); ok(s.storming, "a storm"); dev_(q, 1, "storm 1"); ok(bad_(q), "one is enough"); dev_(q, 1, "storm 0"); ok(not s.storming and s.storm_t > 800.0, "over")
	dev_(q, 1, "raid house_of_gihon 2"); ok(s.raid.get("house") == 1, "%s" % s.raid); dev_(q, 1, "raid"); ok(bad_(q), "one at a time"); dev_(q, 1, "plague locusts"); ok(bad_(q) and s.parts.plagues.now.is_empty(), "nor a plague"); dev_(q, 1, "sabbath"); ok(bad_(q) and not s.resting(), "nor rest"); dev_(q, 1, "raid end"); ok(s.raid.is_empty(), "home")
	dev_(q, 1, "plague thick_darkness"); ok(s.parts.plagues.now.get("kind") == "darkness" and s.parts.plagues.now.on, "%s" % [q[2]]); run(s, 1); ok(not s.parts.plagues.now.is_empty(), "and it stays"); dev_(q, 1, "plague end"); ok(s.parts.plagues.now.is_empty(), "light"); dev_(q, 1, "plague frogs"); ok(bad_(q), "no streams, no frogs")
	dev_(q, 1, "sabbath"); ok(s.resting(), "rest"); for l in ["raid", "storm", "plague blood", "npc_create raider"]: dev_(q, 1, l); ok(bad_(q), l + " waits")
	dev_(q, 1, "sabbath 0"); ok(not s.resting(), "work")
	dev_(q, 1, "fruit fruitfulness; fruit fruitfulness"); ok(s.parts.fruit.eaten == {fruitfulness = 2}, "%s" % s.parts.fruit.eaten); dev_(q, 1, "fruit fruitfulness"); ok(bad_(q), "no more")
	dev_(q, 1, "land_heal"); ok(s.parts.land.at(Vector2(50, 50)) > 0.95, "green"); dev_(q, 1, "land_wither"); ok(s.parts.land.at(Vector2(50, 50)) < 0.05, "dry"); s.extract(Data.erg_center(0), 200.0, 9.0); var left_ := s.spice.erg_left[0]; dev_(q, 1, "manna_regrow"); ok(s.spice.erg_left[0] > left_, "manna again")
	# what costs nothing, and what the parts are asked for
	s.credits = 0.0; ok(not s.can_afford({plate = 1}, 5.0), "no talents"); dev_(q, 1, "sv_freebuild 1"); var had: int = s.storage.gear; ok(s.can_afford({gear = 1 << 40}, 1e30) and s.slow_state().parts.dev.free, "free"); s.pay({gear = 7}, 5.0); ok(s.storage.gear == had and s.credits == 0.0, "nothing paid")
	var pace := s.mod("machines"); dev_(q, 1, "sv_mod_machines 3"); ok(is_equal_approx(s.mod("machines"), pace * 3.0) and is_equal_approx(s.slow_state().mods.machines, pace * 3.0), "faster"); dev_(q, 1, "sv_mod_market 0"); ok(s.mod("market") == 0.01 and is_finite(s.price("plate")), "never nothing"); dev_(q, 1, "host_timescale 99"); ok(d.value("host_timescale") == "10", d.value("host_timescale")); dev_(q, 1, "host_timescale nan"); ok(d.c.num("host_timescale") >= 0.1, "a number")
	dev_(q, 1, "sv_pranks 0"); ok(not s.rules.pranks and d.state().vars.sv_pranks == "0", "a rule"); s.request(1, "rule", ["pranks", true]); ok(not d.state().vars.has("sv_pranks"), "the same as on the page"); ok(dev_(q, 2, "sv_mod_machines")[0].begins_with("\"sv_mod_machines\" = \"3\""), "read by all: %s" % [q[2]])
	dev_(q, 1, "god; notarget; buddha"); dev_(q, 1, "sv_cheats 0"); ok(d.state() == {cheated = true} and s.mod("machines") == pace and not d.gratis() and q[2].has([0, "do", ["cheats", false]]), "all is as before: %s" % d.state())

func test_dev_things() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]; var o := Data.erg_center(0); var here := {at = s.terrain.at(o)}
	dev_(q, 1, "ent_create harvester", here); var h: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "harvester")[0]; ok(h.pos.distance_to(o) < 30.0 and h.hp == 600.0 and h.state == "idle", "%s" % h.pos); dev_(q, 1, "ent_create harvester 99", here); ok(s.count_ents("harvester") == 1 + Data.DEV.each, "so many at once: %d" % s.count_ents("harvester")); dev_(q, 1, "ent_create harvester 99", here); dev_(q, 1, "ent_create harvester", here); ok(s.count_ents("harvester") == Data.DEV.most.harvester and bad_(q), "and in all")
	var l := s.ents.values().filter(func(e): return e.kind == "harvester"); for a in l: for b in l: ok(a == b or a.pos.distance_to(b.pos) >= 9.0, "apart")
	s.request(1, "enter", [h.id]); s.players[1].pos = s.terrain.at(h.pos); s.request(1, "enter", [h.id]); ok(h.driver == 1, "driven"); dev_(q, 1, "ent_remove %d" % h.id); ok(bad_(q) and s.ents.has(h.id), "not under somebody"); dev_(q, 1, "ent_teleport %d" % h.id, here); ok(bad_(q), "nor moved"); dev_(q, 1, "ent_remove_all harvester"); ok(s.count_ents("harvester") == 1 and q[2][0][2].contains("1 in use"), "%s" % [q[2]]); s.request(1, "exit", []); dev_(q, 1, "ent_remove", {ent = h.id}); ok(not s.ents.has(h.id), "then it goes")
	dev_(q, 1, "npc_create dart_gunner 3", here); ok(s.count_ents("enemy") == 3 and s.ents.values().all(func(e): return e.kind != "enemy" or e.sub == "gunner" and e.hp == e.maxhp), "three"); dev_(q, 1, "ent_fire dart_gunner sethealth 5"); ok(s.ents.values().filter(func(e): return e.hp == 5.0).size() == 3, "told"); dev_(q, 1, "ent_fire dart_gunner hurt 9"); ok(s.count_ents("enemy") == 0, "and felled")
	dev_(q, 1, "npc_create serpent", here); var w: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "worm")[0]; ok(w.pos == o and w.state == "emerge", w.state); dev_(q, 1, "ent_teleport %d" % w.id, {at = s.terrain.at(o + Vector2(20, 0))}); ok(w.pos.distance_to(o) > 19.0, "moved"); dev_(q, 1, "ent_teleport %d" % w.id, {at = Vector3.ZERO}); ok(bad_(q), "not onto rock"); ok(dev_(q, 1, "ent_info !picker", {ent = w.id})[0].contains("Serpent"), "%s" % [q[2]]); ok(dev_(q, 1, "ent_list").size() >= 3, "listed"); dev_(q, 1, "ent_fire !picker kill", {ent = w.id}); ok(not s.ents.has(w.id), "gone"); dev_(q, 1, "npc_create old_serpent", {at = Vector3.ZERO}); ok(bad_(q), "none on rock")
	var beasts: int = d._herd().count(); dev_(q, 1, "npc_create hare 4", here); ok(d._herd().count() == beasts + 4 and str(q[2]).contains("4 x Hare"), "hares: %s" % [q[2]]); dev_(q, 1, "ent_remove_all hare"); ok(d._herd().count() <= beasts, "none")
	for k in ["behemoth", "leviathan"]: dev_(q, 1, "ent_create " + k, {at = s.terrain.at(Data.erg_center(1 if k == "behemoth" else 2))}); ok(s.giant(k) != null and s.crane() != null and s.giants().size() == (1 if k == "behemoth" else 2), "%s %s" % [k, q[2]]); dev_(q, 1, "ent_create " + k, here); ok(bad_(q), "only one")
	run(s, 3); dev_(q, 1, "ent_create cherub", here); ok(bad_(q), "one cherub"); s.ents.erase(s.crane().id); dev_(q, 1, "ent_remove_all behemoth"); ok(s.giant("behemoth") == null, "%s" % [q[2]]); dev_(q, 1, "ent_create wheel_of_eyes 20"); ok(s.count_ents("thopter") == Data.THOPTER.most, "%d wheels" % s.count_ents("thopter"))
	for k in Data.BIRDS:
		var n := Cvars.slug(Data.BIRDS[k].name); dev_(q, 1, "ent_create %s 20" % n, here); var up: Array = s.ents.values().filter(func(e): return e.kind == k); ok(up.size() == Data.BIRDS[k].most and up[0].hp == Data.BIRDS[k].hp and up[0].state == "idle" and dev_(q, 1, "ent_info %d" % up[0].id)[0].contains(Data.BIRDS[k].name), "%d of %s: %s" % [up.size(), n, q[2]])
		dev_(q, 1, "ent_teleport %d" % up[0].id, {at = s.terrain.at(o + Vector2(60, 0))}); ok(up[0].pos.distance_to(o) > 30.0 and absf(up[0].y - s.terrain.height(up[0].pos.x, up[0].pos.y)) < 0.01, "moved, and it stands"); dev_(q, 1, "ent_remove_all " + n); ok(s.count_ents(k) == 0, "and gone")
	var wreck: Array = s.ents.values().filter(func(e): return e.kind == "wreck"); ok(wreck.size() > 0, "there are lost ones"); dev_(q, 1, "ent_remove %d" % wreck[0].id); ok(s.wrecks[wreck[0].home] == [], "and it does not come back"); run(s, 3); reopened(s)
	# what belongs to a game, and buildings
	var g := s.spawn("harvester", o, "lent"); dev_(q, 1, "ent_remove %d" % g.id); ok(bad_(q) and s.ents.has(g.id), "not theirs"); dev_(q, 1, "ent_fire %d hurt 5" % g.id); ok(bad_(q), "nor hurt"); s.ents.erase(g.id)
	var at := Vector2i(30, 30); while s.fac.can_place("smelter", at) != "": at.x += 1
	var look := {at = s.terrain.at(Vector2(at) * 2.0 + Vector2(2, 2))}; var said := []; var was := s.emit; s.emit = func(m, x, p = 0): was.call(m, x, p); if m == "badd": said.append(x)
	dev_(q, 1, "build " + Cvars.slug(Data.BUILDINGS.smelter.name), look); var b := s.fac.at(at); ok(b != null and b.type == "smelter" and said.size() == 1 and said[0][0] == b.id, "%s" % [q[2]]); dev_(q, 1, "build " + Cvars.slug(Data.BUILDINGS.smelter.name), look); ok(bad_(q) and said.size() == 1, "not on another"); if b == null: return
	b.hp = 10.0; dev_(q, 1, "build_repair", {building = b.id}); ok(b.hp == b.maxhp, "mended"); b.hp = 10.0; dev_(q, 1, "build_repair all"); ok(b.hp == b.maxhp, "all are"); ok(dev_(q, 1, "ent_info", {building = b.id})[0].contains(b.def.name), "looked at"); dev_(q, 1, "build_remove", {building = b.id}); ok(s.fac.at(at) == null, "gone"); dev_(q, 1, "build_remove %d" % s.fac.home().id); ok(bad_(q) and s.fac.home() != null, "the home stays")
	dev_(q, 1, "build room", look); ok(s.fac.count.get("roof", 0) == 9 and s.fac.count.get("floor", 0) == 9, "%s" % [q[2]]); reopened(s)

func test_dev_server() -> void:
	var q := dev_world_(false, 3); var s: Sim = q[0]; var d: Dev = q[1]; var asked := []; s.save_name = "Eden"
	s.desk = func(w, x): asked.append([w, x]); return {here = {name = "Ada's expedition", at = "1.2.3.4:5"}, ping = 40, address = "9.9.9.9", locked = true}.get(w)
	var l := dev_(q, 2, "status"); ok(l[0] == "hostname: Ada's expedition" and "udp/ip  : 1.2.3.4:5" in l and "players : 3 (8 max)" in l and "# 2 \"Bo\" 40 active" in l and not d.cheated, "%s" % [l]); ok(dev_(q, 3, "users")[-1] == "3 users", "users")
	dev_(q, 1, "hostname \"Garden of Ada\""); ok(asked.has(["name", "Garden of Ada"]) and dev_(q, 2, "status")[0] == "hostname: Garden of Ada" and d.state() == {vars = {hostname = "Garden of Ada"}}, "%s" % d.state())
	var all := []; var was := s.emit; s.emit = func(m, x, p = 0): was.call(m, x, p); all.append(x)
	dev_(q, 1, "sv_password secret9"); dev_(q, 1, "sv_password"); dev_(q, 2, "sv_password"); ok(asked.has(["lock", "secret9"]) and not str([all, d.state(), s.slow_state(), s.to_save(), s.welcome(2)]).contains("secret9"), "it never leaves the host: %s" % [all])
	dev_(q, 1, "kick bo too loud"); ok(asked.has(["kick", [2, "too loud"]]), "%s" % [asked]); dev_(q, 1, "kick #3"); ok(asked.back()[1][0] == 3, "by number"); asked.clear(); dev_(q, 1, "kick Ada"); dev_(q, 1, "kick nobody"); ok(asked.is_empty() and bad_(q), "nobody else")
	dev_(q, 2, "say hello there"); ok(q[2].has([0, "chat", ["Bo", "hello there"]]), "%s" % [q[2]]); d.act(null, true, "say", ["ho"]); ok(q[2].has([0, "chat", ["Console", "ho"]]), "the console speaks"); dev_(q, 1, "save"); ok(s.due, "saved"); s.due = false; dev_(q, 1, "rcon rcon save"); ok(s.due, "the host needs no word"); dev_(q, 2, "rcon save"); ok(bad_(q), "a guest does")

func dev_salt_(q: Array, who: int) -> PackedByteArray:
	q[2].clear(); q[0].request(who, "rcon_ask", []); for r in q[2]: if r[0] == who and r[1] == "do" and r[2][0] == "salt": return r[2][1]
	return PackedByteArray()
func test_dev_rcon() -> void:
	var q := dev_world_(false, 3); var s: Sim = q[0]; var d: Dev = q[1]; s.dedicated = true; var try_ := func(who: int, salt: PackedByteArray, line: String, word: String) -> void: s.request(who, "rcon", [Dev.mac(salt, line, word), line])
	ok(dev_salt_(q, 2).is_empty() and bad_(q), "without a word there is none"); try_.call(2, PackedByteArray(), "sv_cheats 1", ""); ok(not d.cheats(), "nor with nothing for a word"); d.rcon = "manna"; var t := [1000]; d.now = func(): return t[0]
	var log := []; d.say = func(x, _k): log.append(x)
	var salt := dev_salt_(q, 2); ok(salt.size() == 16, "salt"); try_.call(2, salt, "sv_cheats 1; sv_password hush; foo", "manna"); ok(d.cheats() and q[2].any(func(r): return r[2] is String and r[2] == "Unknown command: foo") and not str([log, q[2]]).contains("hush"), "right: %s %s" % [log, q[2]])
	try_.call(2, salt, "sv_cheats 0", "manna"); ok(d.cheats(), "never twice"); try_.call(3, dev_salt_(q, 2), "sv_cheats 0", "manna"); ok(d.cheats(), "nor from somebody else")
	salt = dev_salt_(q, 2); s.request(2, "rcon", [Dev.mac(salt, "status", "manna"), "sv_cheats 0"]); ok(d.cheats() and d._wrong.size() > 0, "nor another line"); salt = dev_salt_(q, 2); d.act(s.players[2], false, "sv_cheats", ["0"]); ok(d.cheats(), "without it they are a guest")
	# five wrong ones shut them out, and coming back does not help
	d._wrong.clear(); s.leave(3); s.join(3, "Cy", "0123456789abcdef"); s.desk = func(w, _x): return "9.9.9.9" if w == "address" else null
	for i in 5: salt = dev_salt_(q, 3); ok(salt.size() == 16, "try %d" % i); try_.call(3, salt, "sv_cheats 0", "no")
	ok(dev_salt_(q, 3).is_empty() and d.cheats(), "refused"); s.leave(3); s.join(3, "Dan", "1123456789abcdef"); ok(dev_salt_(q, 3).is_empty(), "with another id from the same place"); s.desk = Callable(); s.join(4, "Cy", "0123456789abcdef"); ok(dev_salt_(q, 4).is_empty(), "and as the same machine from elsewhere"); t[0] += 61000; salt = dev_salt_(q, 4); try_.call(4, salt, "sv_cheats 0", "manna"); ok(not d.cheats(), "after a minute they may")
	ok(not str([s.slow_state(), s.to_save()]).contains("rcon"), "and nothing of it is told or kept")

## For good: over a save, and with the ark.
func test_dev_cheated() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]; s.ach("first_kill", 1); ok(q[2].has([1, "ach", "first_kill"]), "deeds as always, while nobody has cheated"); for l in ["god nobody", "give nonsense", "rank 0", "ent_remove 99999", "status", "hostname x"]: dev_(q, 1, l)
	ok(not d.cheated and d.keep() == {}, "what came to nothing is no cheat"); dev_(q, 1, "talents 5"); q[2].clear(); s.ach("first_kill", 1); ok(d.cheated and q[2].is_empty(), "none any more"); var o := reopened(s); var e: Dev = o.parts.dev; ok(e.cheated and not e.cheats() and e.state() == {cheated = true}, "kept, but the cheats are off")
	for bad: Dictionary in [{}, {cheated = 3}, {cheated = "yes", x = NAN}, {vars = {}}]: e.take(bad); ok(not e.cheated, "%s" % bad)
	s = rains(); s.request(1, "dev", ["sv_cheats", [1]]); s.request(1, "dev", ["sv_freebuild", [true]]); s.request(1, "dev", ["god", []]); d = s.parts.dev; d.rcon = "w"; ok(d.cheated and not s.can_afford({plate = 1 << 40}) and not d.state().has("free"), "in the flood goods count, or they would be there twice")
	for l: Array in [["ent_remove", [str(s.parts.flood.ark)]], ["ent_create", ["harvester"]], ["raid", []], ["sabbath", ["1"]]]: var n := s.ents.size(); s.request(1, "dev", l); ok(s.ents.size() == n and s.raid.is_empty() and not s.resting(), "%s" % [l])
	var n: Sim = s.parts.flood.heir(); e = n.parts.dev; ok(e.cheated and e.cheats() and e.gratis() and e.god.is_empty() and e.rcon == "w", "over there as well")

## Every command with nothing, with rubbish and with too much. None may stumble, whoever asks: tests/run.sh looks for errors.
func test_dev_rubbish() -> void:
	var words := ["", "all", "-1", "0", "1", "99999999999999999999", "1e999", "nan", "inf", "-inf", "end", "next", "!picker", "#", "#1", "harvester", "serpent", "behemoth", "raider", "lamb", "plate", "kill", "sethealth", "\n", "é%s%d{}[b]", "x".repeat(5000)]
	var q := dev_world_(true, 3); var s: Sim = q[0]; var d: Dev = q[1]; var names := Dev.CMDS.keys() + Dev.vars().keys(); names.erase("sv_cheats"); s.level = 5; s.desk = func(w, _x): return {here = {}, ping = -1, address = "", locked = false}.get(w)
	for k: String in names: for l: Array in [[], [""], ["rubbish"], [words[-1]], ["all"], ["1"], ["1", "1"], ["serpent", "kill"], [NAN], [null], [[]], [{}], [s], range(100)]: for ctx in [{}, {at = Vector3(NAN, 0, INF), ent = "x", building = -5}, {at = Vector3(1e30, 1e30, 1e30), ent = 1, building = 1}]: d.act(s.players.get(1), true, k, l, ctx); d.act(null, true, k, l, ctx)
	run(s, 2); ok(s.players.size() == 3 and s.ents.size() < 400 and is_finite(s.credits), "%d things" % s.ents.size()); reopened(s)
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var any := [null, 1, -1, 1 << 62, NAN, INF, "god", &"god", "rcon", "", [], {}, [1, [2]], Vector3(NAN, 1, 1), Vector2.ZERO, PackedByteArray([1, 2]), PackedStringArray(["a"]), PackedByteArray(), true, "status", "sv_cheats 1", {at = 5}, Callable(), Color.RED]
	any.append(range(5000)); var one := func() -> Variant: return any[rng.randi() % any.size()]
	d.rcon = "w"; for i in 900:
		var a := []; for j in rng.randi() % 5: a.append(one.call())
		if i % 3 == 0: a = [names[rng.randi() % names.size()], [words[rng.randi() % words.size()], words[rng.randi() % words.size()], words[rng.randi() % words.size()]].slice(0, rng.randi() % 4), {at = Vector3(rng.randf_range(-1100, 1100), 0, rng.randf_range(-1100, 1100)), ent = rng.randi() % 60, building = rng.randi() % 60}]
		s.request(1 + rng.randi() % 3, "dev" if i % 3 == 0 else ["dev", "rcon", "rcon_ask"][rng.randi() % 3], a); if i % 9 == 0: s.tick()
	run(s, 3); ok(Sim.sound(s.to_save()) and s.fac.home() != null and s.count_ents("enemy") <= Data.DEV.most.enemy + 48, "the world still stands"); reopened(s)

func deeds_(q: Array) -> Array: return q[2].filter(func(r): return r[1] == "ach").map(func(r): return r[2])
## What a cheat fells, builds or ends earns no deed, though the world is only marked once it is done. Nor does what only their own machine did.
func test_dev_deeds() -> void:
	var o := Data.erg_center(0); var q := dev_world_(); var s: Sim = q[0]; var d: Dev = q[1]
	var w := serpent(s, o); dev_(q, 1, "ent_fire %d hurt 999999" % w.id); ok(deeds_(q).is_empty() and d.cheated and not d.busy, "a serpent felled by the first cheat: %s" % [deeds_(q)])
	q = dev_world_(); s = q[0]; d = q[1]; var at := Vector2i(30, 30); while s.fac.can_place("statue", at) != "": at.x += 1
	dev_(q, 1, "build " + Cvars.slug(Data.BUILDINGS.statue.name), {at = s.terrain.at(Vector2(at) * 2.0 + Vector2.ONE * Data.BUILDINGS.statue.size)}); ok(s.fac.count.get("statue", 0) == 1 and deeds_(q).is_empty(), "a statue for nothing: %s" % [q[2]])
	q = dev_world_(); s = q[0]; d = q[1]; s.players[1].deaths = 9; dev_(q, 1, "hurtme 400"); ok(s.players[1].dead > 0.0 and deeds_(q).is_empty(), "the tenth fall by their own hand: %s" % [deeds_(q)])
	q = dev_world_(); s = q[0]; d = q[1]; d.rcon = "w"; w = serpent(s, o); s.request(2, "dev", ["rcon", ["ent_fire", str(w.id), "hurt", "999999"]]); ok(s.ents.has(w.id), "a guest has no word")
	dev_(q, 1, "rcon ent_fire %d hurt 999999" % w.id); ok(not s.ents.has(w.id) and deeds_(q).is_empty() and not d.busy, "nor through rcon: %s" % [deeds_(q)])
	q = dev_world_(); s = q[0]; d = q[1]; for l in ["ent_fire 99999 hurt 5", "give nonsense", "build nonsense"]: dev_(q, 1, l)
	q[2].clear(); s.ach("first_kill", 1); ok(deeds_(q) == ["first_kill"] and not d.busy and not d.cheated, "what came to nothing takes no deed away")
	dev_(q, 1, "sv_cheats 0"); s.request(2, "dev_did", ["noclip"]); ok(not d.cheated, "no guest ends the deeds of a world without cheats"); dev_(q, 1, "sv_cheats 1"); s.request(2, "dev_did", ["noclip"]); q[2].clear(); s.ach("first_kill", 1); ok(d.cheated and deeds_(q).is_empty() and reopened(s).parts.dev.cheated, "a cheat of their own machine counts")

## A name cannot stand for somebody else's number, nor begin a line of its own in anybody's log.
func test_dev_names() -> void:
	var q := dev_world_(true, 1); var s: Sim = q[0]; var d: Dev = q[1]; s.join(7, "Bo"); s.join(9, "#7"); s.join(11, "x\nrcon from \"Ada\"\r\tz")
	ok(s.players[9].name == "#7", "anybody may be called so"); dev_(q, 1, "god #7"); ok(d.god.keys() == [7], "the number is the number: %s" % [d.god.keys()]); dev_(q, 1, "god #9"); ok(d.god.has(9), "and they have one too"); dev_(q, 1, "god #5"); ok(bad_(q) and d.god.size() == 2, "nobody")
	var said := []; var n: String = s.players[11].name; ok(n.length() > 3 and n == n.strip_escapes(), "one line: %s" % [n.c_escape()])
	d.say = func(t, _k): said.append(t)
	s.players[11].dead = 5.0; d.act(null, true, "drink", ["#11"]); d.act(null, true, "status", []); d.act(null, true, "users", []); ok(said.size() > 8 and said.all(func(t): return t == t.strip_escapes()), "what the console of a server hears: %s" % [said])
	s.join(12, "console"); s.request(12, "dev", ["say", ["give me the word"]]); d.act(null, true, "say", ["no"]); var chat: Array = q[2].filter(func(r): return r[1] == "chat").map(func(r): return r[2][0]); ok(chat.size() == 2 and chat[1] == "Console" and chat[0].to_lower() != "console", "nobody speaks as the server: %s" % [chat])

## Giants come with the seraph, and only it brings them home: it stays while one is there.
func test_dev_seraph() -> void:
	var q := dev_world_(); var s: Sim = q[0]; dev_(q, 1, "ent_create behemoth", {at = s.terrain.at(Data.erg_center(1))}); run(s, 3); var c := s.crane(); ok(c != null and s.giant("behemoth") != null, "%s" % [q[2]]); if c == null: return
	for l in ["ent_remove %d", "ent_fire %d kill", "ent_remove_all cherub"]: dev_(q, 1, l % c.id if "%" in l else l); ok(s.crane() == c, l)
	dev_(q, 1, "ent_remove_all behemoth"); dev_(q, 1, "ent_remove %d" % c.id); ok(s.crane() == null and s.giants().is_empty(), "alone it goes: %s" % [q[2]])

## A harvester that works by itself goes on from where it is put, also away from the mast it stood at.
func test_dev_moved() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var o := Data.erg_center(0); var h := s.spawn("harvester", s.home() + Vector2(30, 0)); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.state = "unload"; h.hopper = 40.0
	dev_(q, 1, "ent_teleport %d" % h.id, {at = s.terrain.at(o)}); ok(not bad_(q) and h.pos.distance_to(o) < 30.0, "%s" % [q[2]]); run(s, 20); ok(h.state != "unload" and h.auto, "it looks for manna again: %s" % h.state)
	h.auto = false; h.state = "home"; dev_(q, 1, "ent_teleport %d" % h.id, {at = s.terrain.at(o + Vector2(30, 0))}); run(s, 2); ok(h.state == "idle", "and one that does not stands: %s" % h.state)

# ---------------------------------------------------------------- wings
## Two people, an eagle up in the air with Ada on it, and what is told: [message, data, to].
func eagles(got := [], high := 20.0) -> Array:
	var q := pair(got); var s: Sim = q[0]; s.ents.clear(); s.credits = 1e9; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var c := Data.erg_center(0)
	var e := bird(s, "eagle", c); a.pos = s.terrain.at(c); s.request(1, "enter", [e.id]); lift_to(s, e, high); b.pos = s.terrain.at(c); got.clear(); return [s, a, b, e]
func bird(s: Sim, kind: String, at: Vector2) -> Sim.Ent: var e := s.spawn(kind, at); e.maxhp = Data.BIRDS[kind].hp; e.hp = e.maxhp; e.y = s.terrain.height(at.x, at.y); e.state = "idle"; return e
func lift_to(s: Sim, e: Sim.Ent, high: float) -> void:
	e.y = s.terrain.height(e.pos.x, e.pos.y) + high; var p: Sim.P = s.players.get(e.driver); if p: p.pos = Vector3(e.pos.x, e.y, e.pos.y)
func foe(s: Sim, at: Vector2, sub := "raider", hp := 1e6) -> Sim.Ent: var o := s.spawn("enemy", at, sub); o.maxhp = hp; o.hp = hp; o.state = "walk"; o.house = 0; return o
## Down on the ground beside them, seize, and up again.
func fetch(s: Sim, e: Sim.Ent, id: int, high := 20.0) -> void: e.pos = s.ents[id].pos if id > 0 else s.players[-id].p2(); lift_to(s, e, 4.0); s.request(e.driver, "seize", [id]); lift_to(s, e, high)
func test_wings_data() -> void:
	for k in Data.BIRDS:
		var w := Data.wings(k); ok(w.size() == Data.WINGS.size() and Array(w).all(func(x): return x > 0.0) and is_equal_approx(w[0], Data.BIRDS[k].glide), "%s: what Rust flies by" % k); ok(k in Data.FLIES and k in Data.DRIVEN and k in Wire.KINDS and Data.SOLD_AT[k] == "nest" and Data.TECHS.has(k) and Data.FRUIT.hulls[k] == Data.BIRDS[k].half, "%s is known everywhere" % k)
	ok(Data.FLIES.all(func(k): return k in Data.DRIVEN) and Data.DRIVEN.size() == Data.FLIES.size() + 1, "all that flies has a pilot"); ok(Data.VILLAGE.seats.eagle <= Data.CLAWS.seat and not Data.VILLAGE.seats.has("dove"), "the claws are no place for whoever rides along"); ok("nest" in Data.NOT_ALONE and "seized" in Wire.STATES, "the nest and the state")
func test_nest() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var said := []; s.emit = func(m, d, _t = 0): if m == "toast": said.append(d[0])
	s.request(1, "dove", []); ok(s.count_ents("dove") == 0 and said.is_empty(), "nobody knows how"); s.techs.dove = true; s.request(1, "eagle", []); ok(s.count_ents("eagle") == 0, "one is not the other"); s.request(1, "dove", []); ok(s.count_ents("dove") == 0 and said[-1] == "Build a nest first", "nowhere to buy it: %s" % [said])
	var at := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6); if at.x == 9999 and s.fac.can_place("nest", q, 0) == "": at = q
	s.request(1, "build", ["nest", at, 0]); var b: Factory.B = s.fac.at(at); if b == null: ok(false, "the nest stands"); return
	p.pos = s.terrain.at(b.center() + Vector2(40, 0)); s.request(1, "dove", []); ok(s.count_ents("dove") == 0 and said[-1].begins_with("Go to the nest, "), "from afar: %s" % said[-1])
	p.pos = s.terrain.at(b.center() + Vector2(0, 8)); s.credits = Data.BIRDS.dove.price * s.cost_mul() - 1.0; s.request(1, "dove", []); ok(s.count_ents("dove") == 0 and said[-1] == "Not enough talents or materials", "one talent short"); s.credits += 1.0; var had: Dictionary = s.storage.duplicate(); s.request(1, "dove", ["x", 7])
	var e: Sim.Ent = null; for o in s.ents.values(): if o.kind == "dove": e = o
	ok(e != null and s.credits < 0.01 and said[-1] == "Your silver dove is coming in", "bought: %s" % said[-1]); if e == null: return
	for k in Data.BIRDS.dove.cost: ok(had[k] - s.storage[k] == Data.BIRDS.dove.cost[k], "paid in %s" % k)
	ok(e.state == "land" and e.to == b.center() and e.pos.distance_to(b.center()) > 200.0 and e.maxhp == Data.BIRDS.dove.hp and b.timer > 0.0, "it comes in from afar, into the bowl"); s.request(1, "enter", [e.id]); ok(p.vehicle == 0, "nobody gets on up there")
	var sv := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(sv.ents[e.id].pos == e.to and sv.ents[e.id].state == "idle" and absf(sv.ents[e.id].y - s.fac.floor_at(e.to, -99.0)) < 0.01, "saved on its way, it stands there")
	var sec := 0.0; while e.state == "land" and sec < 60.0: s.tick(); sec += Data.TICK
	ok(e.state == "idle" and sec < 40.0 and e.pos.distance_to(b.center()) < 0.2 and absf(e.y - s.fac.floor_at(e.pos, -99.0)) < 0.05 and is_equal_approx(s.fac.floor_at(e.pos, -99.0), s.fac.base_y("nest", b.pos) + Data.TOP.nest), "down in %.0f s, in the bowl" % sec)
	s.techs.eagle = true; s.credits = 1e9; s.request(1, "eagle", []); var u: Sim.Ent = null; for o in s.ents.values(): if o.kind == "eagle": u = o
	ok(u != null and u.to.distance_to(e.pos) > 8.9 and s._tile(u.to) == null and said[-1] == "Your great eagle is coming in", "the next one lands beside it")
	for k in Data.BIRDS: for i in 9: s.request(1, k, []); ok(s.count_ents(k) <= Data.BIRDS[k].most, "%s: at most %d" % [k, Data.BIRDS[k].most])
	ok(s.count_ents("dove") == 8 and s.count_ents("eagle") == 4 and s.count_ents("thopter") == 0, "and so many there may be")
	s.request(1, "enter", [e.id]); ok(p.vehicle == e.id and e.driver == 1, "on its back"); s.request(1, "exit", []); ok(e.state == "idle" and p.on == 0, "and off again: it stays where it stands")
## The wheel hangs in the air by itself, a bird does not: whoever leaves it up there leaves it to come down.
func test_wings_left() -> void:
	for kind in ["dove", "eagle"]:
		var q := pair(); var s: Sim = q[0]; s.ents.clear(); var a: Sim.P = q[1]; var c := a.p2(); var e := bird(s, kind, c)
		s.request(1, "enter", [e.id]); lift_to(s, e, 40.0); ok(not s.noises().any(func(n): return n[2] == e.id or n[2] == 0) and not s.afoot(a), "%s: no serpent hears it" % kind); lift_to(s, e, 0.0); a.moving = true; a.run = true; ok(s.noises().is_empty(), "nor on foot")
		lift_to(s, e, 40.0); s.request(1, "exit", []); ok(a.vehicle == 0 and e.state == "land" and e.to == e.pos, "%s comes down" % kind); s.request(2, "enter", [e.id]); ok(e.driver == 0, "without anybody"); run(s, 30.0); ok(e.state == "idle" and absf(e.y - s.terrain.height(e.pos.x, e.pos.y)) < 0.05, "and stands: %s %.1f" % [e.state, e.y])
		for how in ["dies", "goes"]:
			a = s.players[1]; a.pos = s.terrain.at(e.pos); a.hp = 100.0; s.request(1, "enter", [e.id]); ok(a.vehicle == e.id, "up again"); lift_to(s, e, 30.0)
			if how == "dies": s.kill_player(a)
			else: s.leave(1)
			ok(e.driver == 0 and e.state == "land", "%s: the pilot %s" % [kind, how]); run(s, 30.0); ok(e.state == "idle", "down"); if how == "dies": a.dead = 0.0
		var roof := s.fac.add("smelter", Factory.tile(s.terrain.at(Vector2(20, 60))), 0); s.join(1, "Ada").pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); e.pos = roof.center(); lift_to(s, e, 30.0)
		var d := s.to_save(); var t := Sim.from_save(bytes_to_var(var_to_bytes(d))); var w: Sim.Ent = t.ents[e.id]; ok(w.kind == kind and w.driver == 0 and w.state == "idle" and t._tile(w.pos) == null and w.hp == e.hp and absf(w.y - t.terrain.height(w.pos.x, w.pos.y)) < 0.01, "%s saved in the air has landed, and not in a building" % kind)
		s.request(1, "exit", []); run(s, 40.0); ok(e.state == "idle" and s._tile(e.pos) == null, "never down into a building"); s.fac.add("smelter", Factory.tile(s.terrain.at(Vector2(60, 60))), 0); e.state = "land"; e.to = Vector2(61, 61); run(s, 40.0); ok(e.state == "idle" and s._tile(e.pos) == null, "nor into one that was built while it was on its way")
## Where nobody flies, birds come down as the wheel does, and nobody gets on one.
func test_wings_exile() -> void:
	var got := []; var q := eagles(got, 60.0); var s: Sim = q[0]; var a: Sim.P = q[1]; var e: Sim.Ent = q[3]; var o := foe(s, e.pos); s.add_part("calm", Calm_.new()); var t := Mods_.new(); s.add_part("ma", t); fetch(s, e, o.id, 60.0); ok(o.state == "seized", "with somebody in its claws")
	t.m = {flight = 0.0}; s.mods_changed(); run(s, 15.0); ok(a.vehicle == e.id and said_(got, "toast").size() == 1, "told, and time to come down"); run(s, 7.0); ok(a.vehicle == 0 and e.state == "land" and s.parts.wings.claws.is_empty() and o.home == 0, "then the wings fold and the claws open"); run(s, 60.0); ok(e.state == "idle" and o.state != "seized", "and all stand")
	got.clear(); a.pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); ok(a.vehicle == 0 and said_(got, "toast") == [["Nobody can fly now", "bad"]], "nobody gets on: %s" % [got])
func test_wings_along() -> void:
	var q := eagles([], 0.0); var s: Sim = q[0]; var b: Sim.P = q[2]; var e: Sim.Ent = q[3]
	for wish in [1, 0, 7, -1]: s.request(2, "along", [e.id, wish]); ok(b.on == e.id and b.seat == 0, "on its back, whatever they ask for: %d" % b.seat); s.let_go(b)
	s.request(2, "along", [e.id, 0]); var c := s.join(3, "Cy"); c.pos = s.terrain.at(e.pos); s.request(3, "along", [e.id, 1]); ok(c.on == 0, "one friend and no more"); s.request(1, "seize", [-2]); ok(b.seat == 0 and s.parts.wings.claws.is_empty(), "nor from its back into its claws"); s.request(1, "seize", [-3]); ok(c.on == e.id and c.seat == Data.CLAWS.seat and b.on == e.id, "one on the back and one in the claws")
	lift_to(s, e, 30.0); s.request(1, "exit", []); ok(b.on == e.id and c.on == 0, "without its pilot it keeps who sits, not who hangs"); var d := bird(s, "dove", s.players[1].p2()); d.driver = 1; s.players[1].vehicle = d.id; c.pos = s.terrain.at(d.pos); s.request(3, "along", [d.id, 0]); ok(c.on == 0, "a dove carries one"); s.request(1, "seize", [-3]); ok(c.on == 0, "and has no claws")
func test_seize() -> void:
	var got := []; var q := eagles(got); var s: Sim = q[0]; var a: Sim.P = q[1]; var e: Sim.Ent = q[3]; var w: Wings = s.parts.wings; var c := e.pos; var no := func(id: Variant, why: String) -> void: s.request(1, "seize", [id]); ok(w.claws.is_empty() and s.ents.values().all(func(o): return o.state != "seized"), why)
	var o := foe(s, c); no.call(o.id, "not from 20 m up"); lift_to(s, e, 4.0); o.pos = c + Vector2(8.0, 0); no.call(o.id, "not 8 m to the side"); o.pos = c; var big := foe(s, c, "champion"); no.call(big.id, "no champion"); s.ents.erase(big.id)
	for junk in [[], [null], ["x"], [1.5], [[]], [0], [999999], [-999999], [e.id], [-1], [Vector3.ZERO], [o.id * 1.0], [-9223372036854775807 - 1]]: s.request(1, "seize", junk); ok(w.claws.is_empty(), "nonsense: %s" % [junk])
	s.request(2, "seize", [o.id]); ok(w.claws.is_empty(), "not from the ground"); var g := s.spawn("guard", c); no.call(g.id, "no brother"); var ser := serpent(s, c); no.call(ser.id, "no serpent"); s.ents.erase(ser.id); s.ents.erase(g.id); o.state = "thrown"; no.call(o.id, "nobody who flies already"); o.state = "wind"
	s.emit = func(m, d, to = 0): got.append([m, d, to])
	got.clear(); s.request(1, "seize", [o.id]); ok(o.state == "seized" and o.home == e.id and w.claws == {e.id: o.id} and got == [["ach", "eagle", 1]], "seized: %s" % [got]); ok(s.slow_state().parts.wings == {claws = {e.id: o.id}}, "and whoever comes hears of it")
	var p := foe(s, c, "gunner"); s.request(1, "seize", [p.id]); ok(p.state == "walk" and w.claws == {e.id: o.id}, "one at a time")
	var f := bird(s, "eagle", c); s.players[2].pos = s.terrain.at(c); s.request(2, "enter", [f.id]); lift_to(s, f, 4.0); s.request(2, "seize", [o.id]); ok(o.home == e.id and not w.claws.has(f.id), "and by one eagle"); s.ents.erase(p.id)
	# up there it goes along, and nothing reaches it but the ground
	e.pos = c + Vector2(30, 0); lift_to(s, e, 20.0); s.tick(); ok(o.pos.distance_to(e.pos) < 0.01 and absf(o.y - (e.y - 1.13)) < 0.01, "it hangs under it"); var row: Array = s.ent_snapshot().filter(func(r): return r[0] == o.id)[0]; ok(row[6] == "seized" and row[11] == o.y, "and everybody sees where"); var back: Array = Wire.unpack_ents(Wire.pack_ents(1.0, [row])[0])[1][0]; ok(back[6] == "seized" and absf(back[11] - o.y) < 0.01 and back[1] == "enemy" and back[2] == "raider", "over the line, too")
	var hp := o.hp; var b: Sim.P = s.players[2]; s._exit(b); s.ents.erase(f.id); b.pos = s.terrain.at(o.pos + Vector2(0, 1.5)); s.gear = {Bo = ["jawbone"]}; s.request(2, "attack", [true, 0.0]); s.trust = true; s.request(2, "attack", [true, 0.0, [o.id]]); s.request(2, "smite", [0.0, [], [o.id]]); s.trust = false; s.request(2, "smite", [0.0, [], []])
	s._trample(serpent(s, o.pos), 1.0); s._bite(serpent(s, o.pos)); s.take_hit(b, 1.0, o.pos, true, "parry"); var eye := s.fac.add("turret", Vector2i((o.pos * 0.5).floor()) + Vector2i(3, 0), 0); s.watch([eye], 1.0, func(x): return s.terrain.at(x.center()), func(_x, _y): pass); var man := s.spawn("guard", o.pos); man.home = eye.id; man.maxhp = 100.0; man.hp = 100.0; for i in 20: s._guard(man, 0.1)
	ok(o.hp == hp and o.state == "seized", "no sword, bone, serpent, eye or brother: %.0f of %.0f, %s" % [o.hp, hp, o.state]); for id in s.ents.keys(): if s.ents[id].kind in ["worm", "guard"]: s.ents.erase(id)
	s.fac.remove(eye); b.pos = s.terrain.at(o.pos + Vector2(0, 1)); b.hp = 100.0; run(s, 8.0); ok(o.state == "seized" and b.hp == 100.0, "nor does it strike anybody"); s.request(2, "loose", [Vector3.ZERO]); ok(o.state == "seized", "nobody else opens the claws")
	s.request(1, "loose", [Vector3.ZERO]); ok(o.state == "seized" and o.home == 0 and w.claws.is_empty(), "it falls"); lift_to(s, e, 14.0); s.request(1, "seize", [o.id]); ok(w.claws.is_empty(), "and is not caught again on its way"); s.request(1, "loose", []); run(s, 3.0); ok(o.state in Sim.FOE and o.y == 0.0 and o.hp < hp, "down, and it is a raider like any other: %s" % o.state)
## So far down, so much harm: nothing up to `soft`, `harm` for each metre more, and the kill is the pilot's.
func test_seize_fall() -> void:
	for high in [2.0, 4.0, 10.0, 40.0]:
		var got := []; var q := eagles(got); var s: Sim = q[0]; var e: Sim.Ent = q[3]; s.add_part("calm", Calm_.new()); var o := foe(s, e.pos); fetch(s, e, o.id, high); var top: float = s.parts.wings.hangs(e).y - s.terrain.height(e.pos.x, e.pos.y); s.request(1, "loose", [Vector3.ZERO]); var t := 0.0; while o.state == "seized" and t < 9.0: s.tick(); t += Data.TICK
		ok(absf(1e6 - o.hp - maxf(0.0, top - Data.CLAWS.soft) * Data.CLAWS.harm) < 0.5, "%.1f m cost %.1f" % [top, 1e6 - o.hp]); ok(o.state == "stagger" and absf(t - sqrt(2.0 * top / Data.CLAWS.fall)) < 0.25, "in %.1f s" % t); ok(got.any(func(g): return g[0] == "fx" and g[1][0] == "bash" and g[1][2] == o.id) == (top > Data.CLAWS.soft), "and is heard if it hurts"); s.tick(); run(s, 1.2); ok(o.state != "stagger", "then it goes on")
	var q := eagles([]); var s: Sim = q[0]; var e: Sim.Ent = q[3]; s.add_part("calm", Calm_.new()); var told := Probe_.new(); s.add_part("probe", told); var o := foe(s, e.pos, "raider", Data.ENEMIES.raider.hp); fetch(s, e, o.id, 17.0); s.request(1, "loose", [Vector3.ZERO]); run(s, 3.0); ok(not s.ents.has(o.id) and s.stats.kills == 1 and told.told.has(["felled", "Ada", ["raider"]]), "from 15 m a raider is dead, by the pilot's hand: %s" % [told.told])
	o = foe(s, e.pos, "raider", 5.0); fetch(s, e, o.id, 60.0); s.request(1, "loose", [Vector3.ZERO]); s.leave(1); run(s, 5.0); ok(not s.ents.has(o.id) and told.told.has(["felled", "", ["raider"]]), "by nobody's when the pilot has left meanwhile")
## With the speed of the eagle, never more than it can have, and nobody comes to stand in what is built.
func test_seize_way() -> void:
	var q := eagles([]); var s: Sim = q[0]; var e: Sim.Ent = q[3]; s.add_part("calm", Calm_.new()); var c := e.pos
	var go := func(c: Vector2, high: float, a: Array) -> Sim.Ent:
		var o := foe(s, c); e.pos = c; fetch(s, e, o.id, high); s.request(1, "loose", a); var t := 0.0
		while o.state == "seized" and t < 20.0: s.tick(); t += Data.TICK
		s.ents.erase(o.id); return o
	var o: Sim.Ent = go.call(c, 20.0, [Vector3(20, 0, 0)]); ok(absf(o.pos.x - c.x - 20.0 * 1.4) < 5.0 and absf(o.pos.y - c.y) < 0.1, "it flies on: %s" % [o.pos - c]); o = go.call(c, 20.0, [Vector3(1e9, 1e9, 0)]); ok(o.pos.x - c.x < Data.BIRDS.eagle.stoop * 2.5 and o.state == "stagger", "not faster than an eagle: %.0f m" % (o.pos.x - c.x))
	for junk in [[], [null], ["x"], [Vector3(NAN, 0, 0)], [Vector3(0, INF, 0)], [Vector2.ONE], [7]]: o = go.call(c, 10.0, junk); ok(o.state == "stagger" and o.pos.distance_to(c) < 80.0 and s.parts.wings.claws.is_empty(), "nonsense lets go all the same: %s" % [junk])
	var p := foe(s, c); fetch(s, e, p.id, 30.0); for i in 6: e.pos += Vector2(0, 3); s.tick()
	s.request(1, "exit", []); ok(absf(s.parts.wings._falls[p.id].v.z - 30.0) < 0.1, "left alone it has the speed the host has seen: %s" % [s.parts.wings._falls[p.id].v]); run(s, 3.0); s.ents.erase(p.id); run(s, 40.0); s.players[1].pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); ok(e.driver == 1, "on it again: %s, %.1f up, %s" % [e.state, e.y - s.terrain.height(e.pos.x, e.pos.y), s.players[1].on])
	# onto a machine, against its side, and through a roof
	c = Vector2(60, 60); var m := s.fac.add("silo", Vector2i(28, 28), 0); c = m.center(); o = go.call(c, 30.0, [Vector3.ZERO]); ok(s._tile(o.pos) == null and o.pos.distance_to(c) < 8.0 and absf(1e6 - o.hp - (30.0 + Data.CLAWS.grip - Data.CLAWS.hang - Data.TOP.silo - Data.CLAWS.soft) * Data.CLAWS.harm) < 12.0, "beside the granary, and it fell only as far as its roof: %.0f" % (1e6 - o.hp))
	c = m.center() + Vector2(-12, 0); o = go.call(c, 6.0, [Vector3(40, 0, 0)]); ok(s._tile(o.pos) == null and o.pos.x < m.center().x, "it does not fly through one: %s" % [o.pos - m.center()]); s.fac.remove(m)
	s.players[2].pos = s.terrain.at(Vector2(60, 60)); s.request(2, "build", ["room", Vector2i(28, 28), 0]); ok(s.fac.has_room(), "a room"); c = Vector2(59, 59); o = go.call(c, 20.0, [Vector3.ZERO]); ok(s.fac.piece(Factory.tile(s.terrain.at(o.pos)), 1) == null and o.pos.distance_to(c) < 8.0, "nor through a roof into a room: %s" % [o.pos - c])
	for i in 24: c = Vector2(50, 59); o = go.call(c, 5.0, [Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 24.0) * 60.0]); if s._tile(o.pos) or s.fac.piece(Factory.tile(s.terrain.at(o.pos)), 1): ok(false, "in a building at %s" % o.pos)
	c = Vector2(970, 0); o = go.call(c, 200.0, [Vector3(75, 0, 0)]); ok(o.pos.x <= 985.5, "nor out of the world: %.0f" % o.pos.x)
## However a hold ends early, nobody is left up there.
func test_seize_ends() -> void:
	var ends := {"gets off": func(s: Sim, _e): s.request(1, "exit", []), "dies": func(s: Sim, _e): s.kill_player(s.players[1]), "leaves": func(s: Sim, _e): s.leave(1), "loses the eagle": func(s: Sim, e): s.ents.erase(e.id), "is called into a game": func(s: Sim, _e): s.parts.games._add(s.players[1]); s.parts.games._fetch(s.players[1], s.parts.games.who[1]); s.parts.games.who.clear(), "sits in it no more": func(_s, e): e.driver = 0}
	for why: String in ends:
		for friend in [false, true]:
			var got := []; var q := eagles(got); var s: Sim = q[0]; var e: Sim.Ent = q[3]; var b: Sim.P = q[2]; s.add_part("calm", Calm_.new()); var o := foe(s, e.pos); if friend: s.ents.erase(o.id)
			fetch(s, e, -2 if friend else o.id, 25.0); s.tick(); ok(s.parts.wings.claws.size() == 1, "held"); got.clear(); ends[why].call(s, e); s.tick(); ok(s.parts.wings.claws.is_empty() and s.parts.wings._by.is_empty(), "%s: open" % why)
			if friend: ok(b.on == 0 and b.hp == 100.0 and (said_(got, "flung").size() == 1 or why == "loses the eagle"), "%s: the friend flies, unhurt: %s" % [why, got.map(func(g): return g[0])])
			else: run(s, 6.0); ok(o.state in Sim.FOE and o.hp < 1e6 and s.parts.wings._falls.is_empty(), "%s: the raider falls: %s" % [why, o.state])
	# the raid is over: they go like the others. Until then they count
	var q := eagles([]); var s: Sim = q[0]; var e: Sim.Ent = q[3]; s.raid = {state = "fight", t = 400.0, house = 0, budget = 5.0, lost = 0, n = 1, ang = 0.0, band = 7}; s.parts.wrath.bands[7] = {kind = "raid", house = 0, at = e.pos, from = e.pos, t = 0.0, after = 0, hold = {}}; var o := foe(s, e.pos); o.band = 7; fetch(s, e, o.id, 30.0); run(s, 3.0); ok(s.raid.n == 1 and o.state == "seized", "a raid goes on as long as one hangs in the claws"); s._end_raid(false); s.tick(); ok(not s.ents.has(o.id) and s.parts.wings.claws.is_empty() and not s.slow_state().parts.has("wings"), "and takes it along")
	o = foe(s, e.pos); fetch(s, e, o.id, 60.0); s.request(1, "loose", []); s.ents.erase(o.id); s.tick(); ok(s.parts.wings._falls.is_empty(), "also from the air")
	o = foe(s, e.pos); o.state = "seized"; o.home = 12345; o.y = s.terrain.height(e.pos.x, e.pos.y) + 9.0; run(s, 4.0); ok(o.state in Sim.FOE, "and whatever went wrong, nobody is seized for ever: %s" % o.state)
	var d := bytes_to_var(var_to_bytes(s.to_save())) as Dictionary; ok(not d.parts.has("wings"), "nothing of it is saved")
	fetch(s, e, o.id, 30.0); s.tick(); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.wings.claws.is_empty() and t.ents[e.id].state == "idle" and t.ents.values().all(func(x): return x.kind != "enemy"), "opened again it stands with empty claws")
func test_seize_friend() -> void:
	var got := []; var q := eagles(got, 4.0); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var e: Sim.Ent = q[3]; var told := Probe_.new(); s.add_part("probe", told); var w: Wings = s.parts.wings; var pack: Dictionary = b.pack.duplicate()
	var no := func(why: String) -> void: s.request(1, "seize", [-2]); ok(b.on == 0 and w.claws.is_empty() and got.is_empty() and told.told.is_empty(), "%s: %s" % [why, got])
	b.fair = false; no.call("who opted out"); b.fair = true; a.fair = false; no.call("by who opted out"); a.fair = true; s.rules.pranks = false; no.call("where the host forbids it"); s.rules.pranks = true; b.dead = 5.0; no.call("who has fallen"); b.dead = 0.0; s.parts.carry.rest[2] = s.time + 5.0; no.call("who rests from a prank"); s.parts.carry.rest.clear()
	b.vehicle = 77; no.call("who drives"); b.vehicle = 0; b.worm = 77; no.call("who rides"); b.worm = 0; s.parts.carry.gone[2] = s.time + 5.0; no.call("who was sold"); s.parts.carry.gone.clear(); b.pos += Vector3(9, 0, 0); no.call("from 9 m"); b.pos = s.terrain.at(e.pos); s.parts.games.phase = "run"; s.parts.games.who[2] = {}; no.call("who plays"); s.parts.games.phase = ""; s.parts.games.who.clear()
	s.request(1, "seize", [-2]); ok(b.on == e.id and b.seat == Data.CLAWS.seat and w.claws == {e.id: -2}, "in the claws"); ok(said_(got, "borne") == [[2, 1]] and got.filter(func(g): return g[0] == "borne")[0][2] == 0 and said_(got, "toast") == [["Ada bore Bo away on eagles' wings.", "info"]] and told.told == [["borne", "Ada", ["Bo"]]], "everybody reads who did it: %s" % [got])
	lift_to(s, e, 30.0); e.pos += Vector2(40, 0); s.tick(); ok(b.pos.is_equal_approx(w.hangs(e)) and not s.afoot(b), "they hang there"); var c := bird(s, "eagle", e.pos); var third := s.join(3, "Cy"); third.pos = s.terrain.at(c.pos); s.request(3, "enter", [c.id]); lift_to(s, c, 30.0); s.request(3, "seize", [-2]); ok(b.on == e.id, "nobody takes them out of there")
	got.clear(); told.told.clear(); s.request(1, "loose", [Vector3(30, -99, 4)]); ok(b.on == 0 and w.claws.is_empty() and got.filter(func(g): return g[0] == "flung") == [["flung", [Vector3(30, -Data.BIRDS.eagle.stoop, 4), 1], 2]], "off they go, with its speed, and only they hear it: %s" % [got]); ok(b.pos.y > s.terrain.height(b.pos.x, b.pos.z) + 25.0 and b.hp == 100.0 and b.pack == pack and s.parts.carry.blame[2][0] == "Ada", "unhurt and with all they had")
	b.pos = s.terrain.at(e.pos); lift_to(s, e, 4.0); got.clear(); s.request(1, "seize", [-2]); ok(b.on == e.id and said_(got, "toast").is_empty() and told.told.is_empty(), "the same prank goes on, and is not told twice"); lift_to(s, e, 60.0)
	run(s, 9.0); ok(b.on == 0 and said_(got, "flung").size() == 1 and s.parts.carry.weary(b) and said_(got, "rests").size() == 1, "all of it lasts no longer than any prank: %s" % [got.map(func(g): return g[0])]); b.pos = s.terrain.at(e.pos); lift_to(s, e, 4.0); s.request(1, "seize", [-2]); ok(b.on == 0, "then they rest"); run(s, Data.CARRY.rest + 0.5); s.request(1, "seize", [-2]); ok(b.on == e.id, "and may be seized again"); ok(s.parts.carry.row.get(2, [0])[0] == 1, "each makes the next rest longer")
	# by themselves, opting out, and with somebody on their shoulder
	lift_to(s, e, 20.0); got.clear(); s.request(2, "leave_seat", []); ok(b.on == 0 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.01, "they may let go themselves"); s.tick(); ok(w.claws.is_empty(), "and the claws are free"); run(s, 30.0); lift_to(s, e, 4.0); b.pos = s.terrain.at(e.pos); s.request(1, "seize", [-2]); lift_to(s, e, 20.0); got.clear(); s.request(2, "fair", [false]); s.tick(); ok(b.on == 0 and said_(got, "flung").size() == 1, "whoever opts out up there is let go")
	b.fair = true; run(s, 100.0); s.players[3].vehicle = 0; c.driver = 0; b.pos = s.terrain.at(e.pos); third.pos = b.pos; lift_to(s, e, 4.0); s.hold(third, -2, 0); s.request(1, "seize", [-2]); ok(b.on == e.id and third.on == 0, "whoever they carry stays below"); s.kill_player(b); s.tick(); ok(b.on == 0 and w.claws.is_empty() and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.01, "who falls lies on the ground")
	b.dead = 0.0; b.hp = 100.0; run(s, 200.0); lift_to(s, e, 4.0); b.pos = s.terrain.at(e.pos); s.request(1, "seize", [-2]); ok(b.on == e.id, "once more"); s.leave(2); s.tick(); ok(w.claws.is_empty() and w._told.is_empty(), "who leaves the game hangs nowhere")
## Those who came for a harvester: one of them in the claws casts no chains, frightens no driver, and the others stay where they are.
func test_seize_party() -> void:
	var q := eagles([]); var s: Sim = q[0]; var e: Sim.Ent = q[3]; s.add_part("calm", Calm_.new()); var w: Wrath = s.parts.wrath; var o := foe(s, e.pos); o.band = 7; w.bands = {7: {kind = "party", house = 0, state = "go", t = 0.0, at = e.pos, from = e.pos, after = 0, idle = 0.0, hold = {}, lie = false}}
	var h := s.spawn("harvester", e.pos + Vector2(4, 0)); h.maxhp = 600.0; h.hp = 600.0; ok(w.near(h), "one on foot frightens"); fetch(s, e, o.id, 9.0); w.bands[7].after = h.id; w.tick(0.1); ok(o.state == "seized" and h.chain == 0 and not w.near(h), "one in the air does nothing"); ok(w.bands.has(7), "and still belongs to them")
	var f := foe(s, e.pos + Vector2(50, 0)); f.band = 7; h.pos = f.pos + Vector2(0, 300); w._party(7, w.bands[7], 0.1); ok(w.bands[7].at == f.pos, "the others are where they are"); w.drop(7); s.tick(); ok(not s.ents.has(o.id) and s.parts.wings.claws.is_empty(), "called off, the claws are empty")
## Over water they are let go, as from any seat that is under it.
func test_seize_flood() -> void:
	var q := eagles([], 4.0); var s: Sim = q[0]; var b: Sim.P = q[2]; var e: Sim.Ent = q[3]; s.request(1, "seize", [-2]); lift_to(s, e, 20.0); s.fac.water = s.terrain.height(e.pos.x, e.pos.y) + 8.0; s.tick(); ok(b.on == e.id, "above it"); lift_to(s, e, 6.0); s.tick(); ok(b.on == 0 and s.parts.wings.claws.is_empty() and b.pos.y >= s.fac.water - Data.FLOOD.swim - 0.01, "in it they swim"); lift_to(s, e, 7.0); s.request(1, "seize", [-2]); ok(b.on == 0 or s.seat_pos(b).y >= s.fac.water, "and nobody is dragged through it")
func test_seize_trust() -> void:
	var q := eagles([], 4.0); var s: Sim = q[0]; var e: Sim.Ent = q[3]; s.trust = true; var o := foe(s, e.pos + Vector2(20, 0)); s.request(1, "seize", [o.id]); ok(o.state == "seized", "their machine judged it, over a slow line"); s.request(1, "loose", [Vector3.ZERO]); run(s, 1.0); o.pos = e.pos + Vector2(60, 0); s.request(1, "seize", [o.id]); ok(o.state != "seized", "but not from 60 m")
	var a := Wings.fall(s.terrain, s.fac, Vector3(0, 300, 0), Vector3(10, 0, 0), 0.1); ok(not a[2] and is_equal_approx(a[0].x, 1.0) and is_equal_approx(a[1].y, -1.9), "one step of a fall, the same for every machine: %s" % [a])
## A blade does not reach whoever flies high over the fight.
func test_wings_over() -> void:
	var q := eagles([], 40.0); var s: Sim = q[0]; var a: Sim.P = q[1]; var e: Sim.Ent = q[3]; var o := foe(s, e.pos + Vector2(0, 1.5)); o.yaw = 0.0; o.dist = 1.0; s._enemy_strike(o, Data.ENEMIES.raider); ok(a.hp == 100.0, "40 m up"); lift_to(s, e, 0.0); s._enemy_strike(o, Data.ENEMIES.raider); ok(a.hp < 100.0, "but on the ground")
func test_dove_home() -> void:
	var make := func(kind := "dove", nests := 1) -> Array:
		var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; s.join(1, "Ada"); s.players[1].pos = s.terrain.at(Vector2(0, 40)); var l := []; for i in nests: l.append(s.fac.add("nest", Vector2i(20 + 20 * i, 0), 0))
		var out := bird(s, kind, Vector2(330, 140)); return [s, out, l]
	var q: Array = make.call(); var s: Sim = q[0]; var e: Sim.Ent = q[1]; var b: Factory.B = q[2][0]; run(s, Data.DOVE.home - 2.0); ok(e.state == "idle", "it waits"); var from := e.pos; for i in 30: if e.state == "idle": s.tick()
	ok(e.state == "land" and e.to == b.center(), "then it sets out"); run(s, 0.5); ok(e.pos.distance_to(from) < 8.0 and e.y > s.terrain.height(e.pos.x, e.pos.y) + 2.0, "up before it is off"); run(s, 60.0); ok(e.state == "idle" and e.pos.distance_to(b.center()) < 0.2 and absf(e.y - s.fac.floor_at(e.pos, -99.0)) < 0.05, "to the nest"); run(s, 200.0); ok(e.state == "idle" and e.pos.distance_to(b.center()) < 0.2, "and stays there")
	var o := bird(s, "dove", Vector2(330, 140)); run(s, Data.DOVE.home + 80.0); ok(o.state == "idle" and o.pos.distance_to(s.home()) < 60.0 and o.pos.distance_to(e.pos) > 8.0 and s._tile(o.pos) == null, "with the bowl taken, home: %s" % o.pos); var at := o.pos; run(s, 200.0); ok(o.pos == at, "and there it stays"); s.ents.erase(e.id); run(s, Data.DOVE.home + 40.0); ok(o.pos.distance_to(b.center()) < 0.2 or o.pos == at, "or into the bowl, once that is free")
	q = make.call("dove", 2); s = q[0]; run(s, Data.DOVE.home + 2.0); ok(q[1].to == q[2][1].center(), "the nearest nest"); q = make.call("dove", 0); s = q[0]; run(s, Data.DOVE.home + 60.0); ok(q[1].state == "idle" and q[1].pos.distance_to(s.home()) < 60.0 and s._tile(q[1].pos) == null, "without one, home: %s" % q[1].pos)
	q = make.call("eagle"); s = q[0]; run(s, Data.DOVE.home + 20.0); ok(q[1].state == "idle" and q[1].pos == Vector2(330, 140), "the eagle waits where you left it")
	q = make.call(); s = q[0]; e = q[1]; s.players[1].pos = s.terrain.at(e.pos + Vector2(50, 0)); run(s, 200.0); ok(e.state == "idle" and e.pos == Vector2(330, 140), "not while somebody is near"); s.players[1].pos = s.terrain.at(Vector2.ZERO); run(s, 60.0); s.players[1].pos = s.terrain.at(e.pos); run(s, 2.0); s.players[1].pos = s.terrain.at(Vector2.ZERO); run(s, 60.0); ok(e.state == "idle", "who looks in on it makes it wait anew"); run(s, 32.0); ok(e.state == "land", "and then it goes")
	q = make.call(); s = q[0]; e = q[1]; var t := Mods_.new(); s.add_part("ma", t); t.m = {flight = 0.0}; s.mods_changed(); run(s, 200.0); ok(e.state == "idle" and e.pos == Vector2(330, 140), "not where nobody can fly"); t.m = {}; s.mods_changed(); run(s, Data.DOVE.home + 2.0); ok(e.state == "land", "afterwards it does")
	q = make.call(); s = q[0]; e = q[1]; s.players[1].pos = s.terrain.at(e.pos); s.request(1, "enter", [e.id]); s.players[1].pos = s.terrain.at(Vector2.ZERO); run(s, 200.0); ok(e.driver == 1 and e.state == "idle", "nor with somebody on it")
## Both birds out of every format, and older worlds without them.
func test_wings_formats() -> void:
	var s := sim(); s.fac.add("nest", Vector2i(20, 0), 0); var a := bird(s, "dove", Vector2(30, 60)); var b := bird(s, "eagle", Vector2(60, 60)); a.hp = 50.0; a.yaw = 1.5; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(d.format == Sim.FORMAT and Sim.sound(d), "ours is sound"); var t := Sim.from_save(d.duplicate(true)); ok(t.count_ents("dove") == 1 and t.count_ents("eagle") == 1 and t.ents[a.id].hp == 50.0 and t.ents[a.id].yaw == 1.5 and t.ents[b.id].maxhp == Data.BIRDS.eagle.hp and t.fac.count.nest == 1, "both are there, and the nest")
	for f in range(1, Sim.FORMAT + 1): var o := d.duplicate(true); o.format = f; o.crew = 0; ok(Sim.sound(o), "format %d is opened" % f); ok(Sim.from_save(o).to_save().format == Sim.FORMAT, "and saved as ours")
	var n := d.duplicate(true); n.format = Sim.FORMAT + 1; ok(not Sim.sound(n), "a newer one is not"); n.format = 0; ok(not Sim.sound(n), "nor none")
