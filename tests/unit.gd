extends SceneTree
## godot --headless --path . -s tests/unit.gd
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func sim() -> Sim:
	var s := Sim.new(5); s.storage = {}; for k in Data.ITEMS: s.storage[k] = 1000
	for t in Data.TECHS: s.techs[t] = true
	return s
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := OS.get_cmdline_user_args()
	for m in get_method_list():
		if m.name.begins_with("test_") and (only.is_empty() or m.name in only): var t := Time.get_ticks_msec(); call(m.name); print(m.name, " ", Time.get_ticks_msec() - t, "ms")
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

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
	for i in Data.ERGS.size() - 1: cum += Data.ERGS[i].share; ok(Data.PROPHECIES[Data.ERGS[i + 1].level].pct < cum, "%s reachable: rank at %.3f, spice available %.3f" % [Data.ERGS[i + 1].name, Data.PROPHECIES[Data.ERGS[i + 1].level].pct, cum])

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

func test_worm() -> void:
	var s := sim(); s.join(1, "A"); var h := s.spawn("harvester", Data.erg_center(0)); h.maxhp = 600; h.hp = 600; h.dig = true; h.auto = true; h.state = "dig"; h.target = h.pos; s.techs.erase("carryall")
	s.threat = 100.0; s.worm_cd = 0.0; run(s, 2); ok(s.count_ents("worm") == 1, "worm came"); run(s, 45); ok(h.hp < 600, "worm bites %.0f" % h.hp)
	var t := sim(); t.join(1, "A"); t.fac.add("dock", Vector2i(10, 10), 0); h = t.spawn("harvester", Data.erg_center(0)); h.maxhp = 600; h.hp = 600; h.dig = true; h.auto = true; h.state = "dig"; h.target = h.pos
	t.spawn_worm(h.pos); run(t, 40); ok(h.hp == 600, "carryall saves it")
	var r := sim(); var p := r.join(1, "A"); var w := r.spawn_worm(Data.erg_center(0)); w.state = "circle"; w.t = 0.0; w.pos = Data.erg_center(0); p.pos = r.terrain.at(w.pos); r.request(1, "mount", []); ok(p.worm == w.id, "ride"); var a := w.pos; run(r, 5); ok(w.pos.distance_to(a) > 25, "worm carries rider")

func test_combat() -> void:
	var s := sim(); var p := s.join(1, "A"); p.pos = Vector3(30, 5, 0); s.techs.erase("blade3"); s.techs.erase("blade2")
	var e := s.spawn("enemy", Vector2(30, -2), "duelist"); e.maxhp = 85; e.hp = 85; e.cd = 99
	s.request(1, "attack", [false, 0.0]); ok(e.hp == 85, "shield stops fast blade"); p.cd = 0; s.request(1, "attack", [true, 0.0]); ok(e.hp < 85, "slow blade cuts through")
	p.block = true; p.block_t = 0.1; p.yaw = 0.0; s.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 100, "parry"); p.block_t = 1.0; s.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 95, "block %.0f" % p.hp)
	p.block = false; s.hurt_player(p, 200, Vector2(30, -2)); ok(p.dead > 0, "dies"); run(s, 9); ok(p.dead == 0 and p.hp == 100, "comes back")
	var r := sim(); r.join(1, "A"); r.level = 4
	for i in 8: r.fac.add("turret", Vector2i(40 + i % 2 * 2, -8 + i * 2), 0); r.fac.add("generator", Vector2i(20, -20 + i * 2), 0).inv = {fuel = 20}
	r.start_raid(0); r.raid.ang = 0.0; run(r, 50); ok(r.count_ents("enemy") > 3, "raid spawned %d" % r.count_ents("enemy")); run(r, 110); ok(r.raids_won == 1, "turrets win: %d left" % r.count_ents("enemy"))

func test_save() -> void:
	var s := sim(); s.credits = 1234; s.fac.add("smelter", Vector2i(10, 10), 0).inv = {ore_fe = 4}; s.extract(Data.erg_center(0), 50, 20); s.spawn("harvester", Vector2(5, 60)); run(s, 5)
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var t := Sim.from_save(d)
	ok(t.credits == s.credits and t.fac.all.size() == s.fac.all.size() and absf(t.spice.extracted - s.spice.extracted) < 0.01 and t.count_ents("harvester") == 1, "save round trip"); run(t, 2)

func test_finish() -> void:
	var s := sim(); s.join(1, "A"); for i in s.claims.size(): s.claims[i] = true
	for e in Data.ERGS.size(): s.spice.sweep(e)
	run(s, 2); ok(s.level == Data.PROPHECIES.size() - 1 and s.finished, "finale at level %d" % s.level)

func test_speed() -> void:
	var s := sim()
	for y in 30: for x in 50: s.fac.add("belt2", Vector2i(-60 + x, -60 + y), 0 if y % 2 == 0 else 2).item = "plate"
	for y in 10: for x in 12: s.fac.add("smelter", Vector2i(-60 + x * 3, 5 + y * 3), 0)
	for i in 8: s.spawn("enemy", Vector2(200 + i, 0), "raider").hp = 50
	run(s, 1); var t := Time.get_ticks_usec(); run(s, 10); var ms := (Time.get_ticks_usec() - t) / 100000.0; ok(ms < 45.0, "tick with 1500 belts: %.1f ms (budget 100)" % ms); print("  tick ", ms, " ms")
