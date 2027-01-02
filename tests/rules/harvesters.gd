extends "res://tests/rules_spec.gd"
## Harvesters, their autopilots and orders, and where they come from.

func test_harvester() -> void:
	var s := sim(); s.credits = 1e6; s.join(1, "A"); s.request(1, "harvester", []); ok(s.count_ents("harvester") == 1, "bought")
	s.fac.add("pad", Vector2i(-6, 34), 0)
	var h: Sim.Ent = null
	for e in s.ents.values(): h = e
	s.request(1, "auto", [h.id]); ok(h.auto, "autopilot"); s.threat = -1e6; run(s, 240)
	ok(s.spice.extracted > 250.0, "extracted %.0f" % s.spice.extracted); ok(s.stats.get("unloaded", 0.0) > 200.0, "unloaded %.0f state %s" % [s.stats.get("unloaded", 0.0), h.state])

## On autopilot they run for the rock when a worm hunts them, work on afterwards, and a fleet calls no more worms than one of them.
func test_autopilot() -> void:
	var lost := 0; var fled := 0; var mined := 0.0; var worms := []
	for count in [1, 5]:
		var s := sim(); s.credits = 1e6; s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.techs.autopilot = true; s.fac.add("pad", Vector2i(-6, 34), 0); var hs := []; var came := {}; var ran := {}
		for i in count: var h := s.spawn("harvester", Data.erg_center(0) + Vector2.from_angle(i * 1.3) * 30.0); h.hp = 1000; h.maxhp = 1000; h.auto = true; h.state = "seek"; hs.append(h)
		for i in 24000:
			s.tick(0.1); if i % 5: continue
			for e: Sim.Ent in s.ents.values(): if e.kind == "worm": came[e.id] = true
			for h: Sim.Ent in hs: if h.state == "away": ran[h.id] = true
		for h: Sim.Ent in hs: if not s.ents.has(h.id): lost += 1
		worms.append(came.size()); fled += ran.size(); mined += s.spice.extracted
	ok(lost == 0, "%d of 6 lost in 40 minutes, %d ran" % [lost, fled]); ok(fled > 0, "they do run"); ok(worms[1] <= worms[0] + 3, "serpents: %d for one, %d for five" % worms); ok(mined > 6000.0, "and they still dig: %.0f" % mined)
	var t := sim(); t.join(1, "A"); t.credits = 1e6; var d := t.spawn("harvester", Data.erg_center(0)); d.auto = true; d.state = "away"; var q: Sim.P = t.players[1]; q.pos = t.terrain.at(d.pos + Vector2(4, 0)); t.request(1, "enter", [d.id]); ok(q.vehicle == d.id, "you can climb into one that runs")

## An autopilot that cannot go on finds another way or says why: the hud reads it from the states "idle" and "wait".
## Drives a harvester by itself for so many seconds. Gives how deep it ever was in anything and how near its middle came to a wall.
func _rolls(s: Sim, l: Array, span: float, until := Callable()) -> Array:
	var deep := 0.0; var near := INF; var ticks := 0
	while ticks < span / Data.TICK:
		ticks += 1; s.tick(); if until.is_valid() and until.call(): break
		for h: Sim.Ent in l:
			if h.state == "out": continue
			deep = maxf(deep, s.fac.roads().depth(h.pos, h.yaw, Tracks.half(h.kind, h.sub), Data.GIANTS.has(h.sub), Tracks.others(s, h)))
			if ticks % 5 == 0: for b: Factory.B in s.fac.machines: if not Factory.low(b) and b.kind != "pad": near = minf(near, Factory.gap(b, h.pos))
	return [deep, near, ticks * Data.TICK]
func _tracked(s: Sim, at: Vector2, yaw := 0.0) -> Sim.Ent: var h := s.spawn("harvester", at); h.maxhp = 600.0; h.hp = 600.0; h.yaw = yaw; h.state = "idle"; return h
## A piece of rock near the cottage where a square of so many metres is free of everything.
func _bare(s: Sim, wide: int) -> Vector2:
	for i in 900:
		var q := (Vector2.from_angle(i * 2.4) * sqrt(i) * 5.0 / 4.0).round() * 4.0; var free := true
		@warning_ignore("integer_division")
		for y in range(-wide / 2, wide / 2 + 1, 4): for x in range(-wide / 2, wide / 2 + 1, 4): if free: var u := q + Vector2(x, y); free = s.terrain.is_rock(u.x, u.y) and s.fac.at(Factory.tile(Vector3(u.x, 0, u.y))) == null
		if free: return q
	return Vector2.INF
func test_tracks_round() -> void:
	var s: Sim = calm_()[0]; var c := _bare(s, 60); ok(c.is_finite(), "room for it"); if not c.is_finite(): return
	var t := Vector2i((c / Data.TILE).round()); for x in range(-3, 3): s.fac.add("silo", t + Vector2i(x * 3, -1), 0)
	var h := _tracked(s, c + Vector2(0, 26)); var to := c - Vector2(0, 26); var there := [false]
	var r := [0.0, INF]; for i in int(60.0 / Data.TICK): there[0] = Tracks.drive(s, h, to, 8.0, Data.TICK); s.time += Data.TICK; r[0] = maxf(r[0], s.fac.roads().depth(h.pos, h.yaw, Vector2(3.5, 6.5), false, PackedFloat32Array())); for b: Factory.B in s.fac.machines: if b.type == "silo": r[1] = minf(r[1], Factory.gap(b, h.pos)); if there[0]: break
	ok(there[0] and h.pos.distance_to(to) < 3.0, "round a row of silos to the other side"); ok(r[0] == 0.0, "touching none of them, %.2f m" % r[0]); ok(r[1] > 8.0, "with room to spare, %.1f m from its middle" % r[1])
func test_tracks_pad() -> void:
	var s: Sim = calm_()[0]; var c := _bare(s, 92); if not c.is_finite(): ok(false, "room for it"); return
	var t := Vector2i((c / Data.TILE).round()); var pad := s.fac.add("pad", t + Vector2i(-2, -2), 0); s.fac.add("silo", t + Vector2i(2, -2), 0); s.fac.add("silo", t + Vector2i(-5, -2), 0); s.fac.add("silo", t + Vector2i(-1, -5), 0)
	var h := _tracked(s, c - Vector2(0, 36)); h.auto = true; h.hopper = 200.0; h.state = "home"
	var r := _rolls(s, [h], 90.0, func() -> bool: return h.hopper <= 1.0); ok(h.hopper <= 1.0, "it unloads on a pad with silos on three sides, %.0f left after %.0f s" % [h.hopper, r[2]]); ok(r[0] == 0.0, "through none of them, %.2f m" % r[0])
	h.state = "away"; h.target = c - Vector2(0, 36); r = _rolls(s, [h], 60.0, func() -> bool: h.state = "away"; h.target = c - Vector2(0, 36); return h.pos.distance_to(h.target) < 4.0); ok(h.pos.distance_to(c - Vector2(0, 36)) < 5.0 and r[0] == 0.0, "and gets out again the way it came, %.2f m" % r[0])
	# nobody gets in any more: it says so and goes to the cottage, or waits outside
	for i in range(-3, 3): for q: Vector2i in [Vector2i(i * 3, 9), Vector2i(i * 3, -11), Vector2i(-11, i * 3), Vector2i(9, i * 3)]: if s.fac.at(t + q) == null: s.fac.add("silo", t + q, 0)
	h.pos = c - Vector2(0, 36); h.auto = true; h.hopper = 200.0; h.state = "home"; h.pad = pad.id; h.trip = null; r = _rolls(s, [h], 60.0); ok(r[0] == 0.0, "a pad that is walled in is not driven into, %.2f m" % r[0]); ok(h.trip.shut.has(pad.id), "and it knows"); ok(h.pos.distance_to(c) > 24.0, "it stands outside")
func test_tracks_meet() -> void:
	var s: Sim = calm_()[0]; var c := _bare(s, 60); if not c.is_finite(): ok(false, "room for it"); return
	var a := _tracked(s, c + Vector2(0, 24)); var b := _tracked(s, c - Vector2(0, 24), PI); var deep := 0.0; var done := [false, false]; var ticks := 0
	while ticks < 90.0 / Data.TICK and not (done[0] and done[1]):
		ticks += 1; s.time += Data.TICK; if not done[0]: done[0] = Tracks.drive(s, a, c - Vector2(0, 26), 8.0, Data.TICK)
		if not done[1]: done[1] = Tracks.drive(s, b, c + Vector2(0, 26), 8.0, Data.TICK)
		deep = maxf(deep, s.fac.roads().depth(a.pos, a.yaw, Vector2(3.5, 6.5), false, Tracks.others(s, a)))
	ok(done[0] and done[1], "two that meet get past each other, in %.0f s" % (ticks * Data.TICK)); ok(deep < 0.01, "and not through each other, %.2f m" % deep)
	# built over, it still gets out
	s.fac.add("silo", Vector2i((a.pos / Data.TILE).floor()) - Vector2i(1, 1), 0); var to := c + Vector2(20, 0); b.pos = c + Vector2(-20, 20); for i in int(40.0 / Data.TICK): s.time += Data.TICK; if Tracks.drive(s, a, to, 8.0, Data.TICK): break
	ok(a.pos.distance_to(to) < 5.0, "one that was built over drives out of it")
## Bought one after another without a garage: nobody is boxed in, whichever one they board.
func test_tracks_parked() -> void:
	for world in 4:
		var s := Sim.new(world + 1); s.join(1, "A"); var l: Array[Sim.Ent] = []
		for i in 5: var e := s.spawn("harvester", Vector2(-9999, 0)); e.pos = s.vehicles.apron(s.home() + Vector2(-16.0, 18.0)); l.append(e)
		for e in l:
			var deep := 0.0; for i in 16: deep = maxf(deep, s.fac.roads().depth(e.pos, i * TAU / 16.0, Tracks.half("harvester", ""), false, Tracks.others(s, e)))
			ok(deep <= 0.0, "world %d: number %d turns where it stands, %.2f m in the way" % [world + 1, e.id, deep])
func test_tracks_fleet() -> void:
	var s: Sim = calm_()[0]; var c := _bare(s, 60); if not c.is_finite(): ok(false, "room for it"); return
	s.fac.add("pad", Vector2i((c / Data.TILE).round()) - Vector2i(2, 2), 0); s.fac.add("silo", Vector2i((c / Data.TILE).round()) + Vector2i(4, -1), 0); var l := []; var brought := {}
	for i in 5: var h := _tracked(s, c + Vector2.from_angle(i * TAU / 5.0 + 0.3) * 24.0, i); h.auto = true; h.hopper = 200.0; h.state = "home"; l.append(h)
	var pad: Factory.B = s.fac.of("pad")[0]; s.fac.all[pad.id].filter = ""; s.storage.clear()
	var r := _rolls(s, l, 170.0, func() -> bool:
		for h: Sim.Ent in l:
			if h.hopper <= 1.0 and not brought.has(h.id): brought[h.id] = true
			if brought.has(h.id): h.auto = true; h.state = "away"; h.target = c + (h.pos - c).normalized() * 60.0; h.cd = 9.0
		return brought.size() == l.size())
	ok(brought.size() == l.size(), "five at one pad all get rid of their load, %d in %.0f s" % [brought.size(), r[2]]); ok(r[0] < 0.01, "and none drives through another, %.2f m" % r[0])
func test_autopilot_stops() -> void:
	var heard := []; var told := func(m: String, d: Variant, to := 0) -> void: if m == "toast": heard.append([d[0], to])
	var new := func(pads: Array, cottage: bool) -> Array:
		var world := Sim.new(7); world.join(1, "A"); world.raid_t = 1e9; world.storm_t = 1e9; world.rogue_t = 1e9; world.threat = -1e6; world.techs.autopilot = true; world.techs.harvester = true; world.emit = told
		if cottage: world.fac.add("shack", Vector2i(-1, -1), 0); world.construction.recount()
		for q in pads: world.fac.add("pad", q, 0)
		var ent := world.spawn("harvester", Data.erg_center(0)); ent.maxhp = 1e6; ent.hp = 1e6; return [world, ent]
	var full := func(world: Sim, built: Factory.B) -> void: world.fac.nat.put_out(built.id, 1, built.def.cap - world.fac.nat.out_of(built.id, 1))
	# not researched: only who pressed is told
	var w: Array = new.call([], true); var s: Sim = w[0]; var h: Sim.Ent = w[1]; s.techs.erase("autopilot"); s.join(2, "B"); heard.clear(); s.request(1, "auto", [h.id]); ok(not h.auto and heard.size() == 1 and heard[0][1] == 1 and heard[0][0].contains("esearch"), "it says what to research: %s" % [heard])
	# only a cottage: a load comes home, and with full stores it waits and loses nothing
	s.techs.autopilot = true; s.request(1, "auto", [h.id]); run(s, 200); ok(s.storage.get("raw_spice", 0) >= 299 and h.hopper < 200.0 * s.spice.fat_at(h.pos) and h.state != "wait", "the load is in the stores: %d, %s" % [s.storage.get("raw_spice", 0), h.state])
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

## What the crew orders binds autopilots and nobody else: a field, a pad, closed fields.
func test_orders() -> void:
	var f := SpiceField.new(Terrain.new(5), 100000.0); f.set_claims([true, true, true]); var c := Data.erg_center(0); var on := func(k: int) -> int: return f.erg_at(SpiceField.center(k)) if k >= 0 else -1
	ok(on.call(f.seek(c, [])) == 0 and on.call(f.seek(c, [], 2)) == 2 and on.call(f.seek(c, [], -1, 1)) in [1, 2] and on.call(f.seek(c, [], -1, 3)) == 2, "one field only, or none that is closed"); ok(f.seek(c, [], 0, 1) == -1 and f.seek(c, [], 5) == -1 and f.seek(c, [], -1, 7) == -1, "closed beats chosen")
	var heard := []; var new := func() -> Array:
		var world := sim(); world.join(1, "A"); world.raid_t = 1e9; world.storm_t = 1e9; world.rogue_t = 1e9; world.threat = -1e6; world.parts.wrath.full_of.fill(-1e6); for i in 3: world.claims[i] = true
		world.spice.set_claims(world.claims); for q in [Vector2i(-6, 34), Vector2i(-26, 30)]: world.fac.add("pad", q, 0)
		var ent := world.spawn("harvester", Data.erg_center(0)); ent.maxhp = 1e6; ent.hp = 1e6; ent.auto = true; ent.state = "seek"; return [world, ent]
	var w: Array = new.call(); var s: Sim = w[0]; var h: Sim.Ent = w[1]; var o: Orders = s.parts.orders; var a: Factory.B = s.fac.of("pad")[0]; var b: Factory.B = s.fac.of("pad")[1]; var taken := func(i: int) -> float: return s.spice.erg_total[i] - s.spice.erg_left[i]
	run(s, 5); ok(h.state in ["go", "dig"] and s.spice.erg_at(h.target) == 0 and o.state().is_empty() and not s.to_save().parts.has("orders"), "without orders all is as ever")
	# nonsense is no order
	for q in [["order", []], ["order", [h.id, 9, 0]], ["order", [h.id, 4, 0]], ["order", [h.id, -2, 0]], ["order", [h.id, 0, 999999]], ["order", [77777, 0, 0]], ["order", [h.id, "1", 0]], ["shut", [4, true]], ["shut", [-1, true]], ["shut", [0, 1]], ["shut", [0]]]: s.request(1, q[0], q[1])
	ok(o.of.is_empty() and o.shut.is_empty(), "nonsense changes nothing: %s %s" % [o.of, o.shut])
	# a field of its own: it leaves at once and digs nothing on the way
	run(s, 20); var had: float = taken.call(0); s.request(1, "order", [h.id, 1, 0]); s.tick(); ok(s.spice.erg_at(h.target) == 1 and h.state == "go", "it sets out at once: %s" % h.state); run(s, 15); ok(taken.call(0) - had < 1.0, "and leaves the rest of the first field")
	run(s, 150); ok(taken.call(1) > 50.0, "it digs on its own: %.0f" % taken.call(1))
	# closed beats its own field, then it says why
	s.request(1, "shut", [1, true]); had = taken.call(1); run(s, 30); ok(taken.call(1) - had < 1.0 and h.state in ["home", "unload", "idle"], "a closed field is left: %s" % h.state); h.hopper = 0.0; h.state = "seek"; h.cd = 0.0; run(s, 1); ok(h.state == "idle" and o.why(h) == "Its field is closed", "%s: %s" % [h.state, o.why(h)])
	s.request(1, "order", [h.id, -1, 0]); ok(not o.of.has(h.id), "free again"); run(s, 6); ok(h.state != "idle" and s.spice.erg_at(h.target) != 1, "it takes an open field")
	for i in 3: s.request(1, "shut", [i, true])
	ok(o.why(h) == "All your fields are closed", o.why(h)); s.request(1, "shut", [0, false]); ok(o.why(h) == "No manna left on your open fields", o.why(h))
	# across a closed field on the way to another one
	h.pos = Data.erg_center(1); h.hopper = 0.0; h.state = "go"; h.target = Data.erg_center(0); h.cd = 0.0; had = taken.call(1); run(s, 8); ok(absf(taken.call(1) - had) < 1.0 and h.hopper == 0.0 and h.pos.distance_to(Data.erg_center(1)) > 20.0, "it digs nothing there on its way")
	# whoever sits at the wheel digs where they like
	h.pos = Data.erg_center(1); h.auto = false; h.driver = 1; s.players[1].vehicle = h.id; h.dig = true; s.request(1, "order", [h.id, 0, 0]); run(s, 5); ok(taken.call(1) - had > 5.0, "a driver digs on a closed field"); h.driver = 0; s.players[1].vehicle = 0
	# said once to everybody, and only where there is somebody to hear it
	s.emit = func(m: String, row: Variant, _to := 0) -> void: if m == "toast": heard.append(row[0])
	s.request(1, "shut", [0, true]); ok(heard.is_empty(), "alone it says nothing"); s.join(2, "B"); heard.clear(); s.request(2, "shut", [0, false]); s.request(2, "shut", [0, false]); ok(heard == ["B opened First Meadow to harvesters"], str(heard))
	# its own pad, though the other one is nearer
	w = new.call(); s = w[0]; h = w[1]; o = s.parts.orders; a = s.fac.of("pad")[0]; b = s.fac.of("pad")[1]; var full := func(x: Factory.B) -> void: s.fac.nat.put_out(x.id, 1, x.def.cap - s.fac.nat.out_of(x.id, 1))
	h.hopper = 300.0; h.pos = a.center() + Vector2(3, 0); h.state = "home"; h.pad = a.id; s.request(1, "order", [h.id, -1, b.id]); run(s, 50); ok(s.fac.nat.out_of(a.id, 1) == 0 and s.fac.nat.out_of(b.id, 1) >= 299, "past the near pad to its own: %d, %d" % [s.fac.nat.out_of(a.id, 1), s.fac.nat.out_of(b.id, 1)])
	full.call(b); h.hopper = 1e4; h.state = "home"; h.cd = 0.0; run(s, 60); ok(h.state == "wait" and h.pos.distance_to(b.center()) < 7.0 and s.fac.nat.out_of(a.id, 1) == 0, "full, it waits there: %s" % h.state); h.hopper = 300.0
	s.fac.nat.put_out(b.id, 1, -int(b.def.cap)); run(s, 20); ok(s.fac.nat.out_of(b.id, 1) > 200, "until there is room")
	full.call(b); h.hopper = 300.0; h.state = "home"; run(s, 40); ok(h.state == "wait", h.state); s.request(1, "order", [h.id, -1, a.id]); s.tick(); ok(h.state == "home" and h.pad == a.id, "another pad counts at once: %s" % h.state)
	# while its own pad is switched off it goes to any other, also from halfway there, and comes back once that works again
	s.fac.nat.put_out(a.id, 1, -s.fac.nat.out_of(a.id, 1)); s.fac.nat.put_out(b.id, 1, -s.fac.nat.out_of(b.id, 1)); s.request(1, "order", [h.id, -1, b.id]); h.hopper = 300.0; h.pos = a.center() + Vector2(0, 30); h.state = "home"; h.pad = b.id; h.cd = 0.0; run(s, 0.5); s.players[1].pos = s.terrain.at(b.center()); s.request(1, "rest", [[b.id], true]); ok(s.fac.rested.has(b.id), "switched off")
	run(s, 40); ok(s.fac.nat.out_of(a.id, 1) >= 299 and s.fac.nat.out_of(b.id, 1) == 0 and o.of[h.id] == [-1, b.id], "it unloads at the other, and the order stands: %d, %d, %s" % [s.fac.nat.out_of(a.id, 1), s.fac.nat.out_of(b.id, 1), h.state])
	full.call(a); h.hopper = 1e4; h.state = "home"; h.cd = 0.0; run(s, 40); ok(h.state == "wait", "no room anywhere: %s" % h.state); h.hopper = 300.0; s.request(1, "rest", [[b.id], false]); run(s, 40); ok(s.fac.nat.out_of(b.id, 1) >= 299, "back at its own: %d, %s" % [s.fac.nat.out_of(b.id, 1), h.state])
	# saved, and gone with what it was about
	s.request(1, "order", [h.id, 2, b.id]); s.request(1, "shut", [1, true]); var t := reopened(s); ok(t.parts.orders.of == {h.id: [2, b.id]} and t.parts.orders.shut == [1] and not t.parts.orders.may(t.ents[h.id], Data.erg_center(1)), "saved: %s" % [t.parts.orders.keep()])
	s.fac.remove(b); run(s, 1.1); ok(o.of == {h.id: [2, 0]} and o.pad(h) == null, "the pad is gone: %s" % [o.of]); s.ents.erase(h.id); run(s, 1.1); ok(o.of.is_empty(), "and so is the harvester")
	var d: Dictionary = bytes_to_var(var_to_bytes(t.to_save()))
	for bad in [{shut = [1, 1, 99, -1, "x", 4, null], of = {"x": [1, 0], h.id: [1], 5: 3, 88888: [0, 0]}}, {shut = 3, of = []}, {of = {h.id: [77, 0]}}, {of = {h.id: [0.5, {}]}}]: d.parts.orders = bad; var q: Orders = Sim.from_save(d).parts.orders; ok(q.of.is_empty() and q.shut == ([1] if bad.get("shut") is Array else []), "rubbish is dropped: %s" % [q.keep()])
## Giants keep to the fields too, and none stays behind on one that was closed.
## The autopilots switched from the page: one by one, or all that nobody is busy with.
func test_orders_pilots() -> void:
	var s := Sim.new(5); var heard := []; s.emit = func(m, row, to := 0): if m == "toast": heard.append([row[0], to])
	var p := s.join(1, "Ada", "a1".repeat(8)); s.join(2, "Ben", "b2".repeat(8)); s.worm_cd = 1e9; s.raid_t = 1e9
	var new := func(at: Vector2) -> Sim.Ent: var e := s.spawn("harvester", at); e.hp = 600; e.maxhp = 600; e.state = "idle"; return e
	var a: Sim.Ent = new.call(Vector2(20, 60)); var b: Sim.Ent = new.call(Vector2(40, 60)); var c: Sim.Ent = new.call(Vector2(60, 60)); var d: Sim.Ent = new.call(Vector2(80, 60)); var giant := s.spawn("harvester", Vector2(-60, 60), "behemoth"); giant.hp = 5200; giant.maxhp = 5200
	s.request(1, "pilot", [a.id, true]); s.request(1, "pilots", []); ok(not a.auto and not b.auto, "nothing without the research"); s.techs.autopilot = true
	s.request(1, "pilot", [a.id, true]); ok(a.auto and s.stats.get("autos", 0) == 1, "on"); a.state = "dig"; s.request(1, "pilot", [a.id, true]); ok(a.auto and a.state == "dig", "asked twice it goes on with its work"); s.request(2, "pilot", [a.id, false]); ok(not a.auto and not a.dig, "off, by anybody")
	b.driver = 2; s.players[2].vehicle = b.id; heard.clear(); s.request(1, "pilot", [b.id, true]); ok(not b.auto and b.driver == 2 and heard == [["Somebody is at the wheel", 1]], "not from under its driver: %s" % [heard])
	var wreck := s.spawn("wreck", Vector2(65, 60)); wreck.hopper = float(c.id); d.auto = true; d.state = "dig"; heard.clear(); s.request(1, "pilots", [])
	ok(a.auto and giant.auto and not b.auto and not c.auto and d.state == "dig", "all, but for who drives or tows, and nobody at work starts over"); ok(heard.size() == 1 and heard[0][1] == 0, "the crew hears it: %s" % [heard]); heard.clear(); s.request(1, "pilots", []); ok(heard.is_empty(), "nothing left to say")
	s.request(2, "pilot", [b.id, true]); ok(b.auto and b.driver == 0 and s.players[2].vehicle == 0, "one's own wheel is handed over"); s.request(1, "pilot", [c.id, true]); ok(c.auto, "and one that tows if it is asked for by name")
	for x in [[], [1], ["x", true], [999, true], [wreck.id, true], [a.id, 1]]: s.request(1, "pilot", x)
	ok(a.auto and not wreck.auto and p.vehicle == 0, "nonsense changes nothing")

func test_orders_giants() -> void:
	for sub: String in ["behemoth", "leviathan"]:
		var s := sim(); s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.parts.wrath.full_of.fill(-1e6); for i in 3: s.claims[i] = true
		s.spice.set_claims(s.claims); var o: Orders = s.parts.orders; var pad := s.fac.add("pad", Vector2i(-6, 34), 0); s.spawn("airlifter", s.home()).state = "away"; s.spawn("harvester", s.air.yard(Data.GIANTS[sub]), sub); var g := s.crawlers.giant(sub); g.maxhp = 1e6; g.hp = 1e6; g.quiet = 1e9; g.auto = true; g.state = "seek"; g.to = g.pos
		s.request(1, "order", [g.id, 1, pad.id]); ok(o.of.is_empty(), "a giant has no pad"); s.request(1, "order", [g.id, 1, 0]); run(s, 1); ok(g.call > 0.0 and s.spice.erg_at(g.to) == 1, "%s is fetched for its field" % sub)
		s.request(1, "shut", [1, true]); s.tick(); ok(g.call == 0.0 and o.may(g, g.to), "nobody comes for a closed one"); run(s, 12); ok(g.state == "idle" and g.call == 0.0 and g.lift == 0.0, "it waits at home: %s" % g.state)
		s.request(1, "order", [g.id, 2, 0]); run(s, 90); ok(s.spice.erg_at(g.pos) == 2 and g.state in ["go", "dig"], "on to the next: %s on %d" % [g.state, s.spice.erg_at(g.pos)]); run(s, 5)
		s.request(1, "shut", [2, true]); s.tick(); s.tick(); ok(not g.dig, "it stops at once"); g.hopper = 0.0; run(s, 100); ok(s.terrain.is_rock(g.pos.x, g.pos.y) and g.state == "idle", "%s comes home though it is empty: %s" % [sub, g.state])
		s.request(1, "shut", [2, false]); run(s, 29); ok(g.lift > 0.0 and s.spice.erg_at(g.to) == 2, "opened again, it flies"); s.request(1, "shut", [2, true]); run(s, 70); ok(g.lift <= 0.0 and s.terrain.is_rock(g.pos.x, g.pos.y), "closed while it hung in the air, it turns back: %s" % g.state)
		s.request(1, "order", [g.id, -1, 0]); run(s, 90); ok(s.spice.erg_at(g.pos) == 0, "free, it finds the open field: %d" % s.spice.erg_at(g.pos))
func test_garage() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var heard := []; s.emit = func(m, d, _t = 0): if m == "toast": heard.append(d[0])
	s.request(1, "build", ["garage", Vector2i(6, 6), 1]); ok(s.fac.count.get("garage", 0) == 0, "first the research"); s.techs.harvester = true
	s.request(1, "build", ["mast", Vector2i(-6, -6), 0]); s.request(1, "harvester", []); ok(s.count_ents("harvester") == 0, "the mast alone sells none")
	var g: Factory.B = null
	for r in 4: for i in 200: if g == null: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 2.0); if s.fac.can_place("garage", q, r) == "" and s.shop.lane((Vector2(q) + Vector2(3, 3)) * 2.0, Vector2(Factory.DIRS[r]), 28): g = s.fac.add("garage", q, r)
	ok(g != null, "room for a garage and its lane"); if g == null: return
	var f := Vector2(Factory.DIRS[g.rot]); p.pos = s.terrain.at(g.center() + f * 9.0); s.request(1, "harvester", []); var h: Sim.Ent = null; for e in s.ents.values(): if e.kind == "harvester": h = e
	ok(h != null and h.state == "out" and Factory.gap(g, h.pos) == 0.0, "it starts inside"); if h == null: return
	ok(absf(angle_difference(h.yaw, atan2(-f.x, -f.y))) < 0.01 and g.id in s.views.active_ids(), "looks out, and the gate opens"); s.request(1, "enter", [h.id]); ok(p.vehicle == 0, "nobody climbs in behind the gate"); s.techs.autopilot = true; s.request(1, "auto", [h.id]); ok(not h.auto, "nor sends it off")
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
