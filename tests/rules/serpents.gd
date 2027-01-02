extends "res://tests/rules_spec.gd"
## Serpents, what calls them and what keeps them.

func test_worm() -> void:
	var s := sim(); s.join(1, "A"); var h := s.spawn("harvester", Data.erg_center(0)); h.maxhp = 600; h.hp = 600; h.dig = true; h.driver = 1; s.players[1].vehicle = h.id; s.techs.erase("carryall")   # one on autopilot would run, see test_autopilot
	s.threat = 100.0; s.worm_cd = 0.0; run(s, 2); ok(s.count_ents("worm") == 1, "serpent came"); run(s, 45); ok(h.hp < 600, "serpent bites %.0f" % h.hp)
	var t := sim(); t.join(1, "A"); t.fac.add("dock", Vector2i(10, 10), 0); h = t.spawn("harvester", Data.erg_center(0)); h.maxhp = 600; h.hp = 600; h.dig = true; h.auto = true; h.state = "dig"; h.target = h.pos
	t.serpents.spawn_worm(h.pos); run(t, 40); ok(h.hp == 600, "carryall saves it")
	var r := sim(); var p := r.join(1, "A"); var w := r.serpents.spawn_worm(Data.erg_center(0)); w.sub = "brood"; w.state = "circle"; w.t = 0.0; w.pos = Data.erg_center(0); p.pos = r.terrain.at(w.pos); r.request(1, "mount", []); ok(p.worm == w.id, "ride"); var a := w.pos; run(r, 5); ok(w.pos.distance_to(a) > 25, "serpent carries rider")
func test_worm_ride() -> void:
	var s := sim(); var ter := s.terrain; var worst := 0.0; var inside := 0; var spin := 0.0; var rides := 0
	for k in 48:
		var pos := Vector2.from_angle(k * 0.7) * (200.0 + k * 14.0); if ter.is_rock(pos.x, pos.y): continue
		var yaw := k * 1.3; var want := yaw; var calm := 0.0; rides += 1; var last := pos
		for i in 60 * 30:
			if i % 300 == 0: want = yaw + sin(k * 7.0 + i) * 2.5
			var to := SimWorms.steer_worm(ter, pos, yaw, want, 1.0 / 60.0); spin = maxf(spin, absf(angle_difference(yaw, to.z)) * 60.0); pos = Vector2(to.x, to.y); yaw = to.z
			if pos.length() < Data.PLATEAU_R + 6.0: break
			if ter.is_rock(pos.x, pos.y): inside += 1
			if i % 60 == 59: calm = calm + 1.0 if pos.distance_to(last) < 4.0 else 0.0; worst = maxf(worst, calm); last = pos
	ok(rides > 25, "%d rides" % rides); ok(worst < 2.0, "never stuck, worst %.0f s" % worst); ok(inside < 60, "%d frames inside rock" % inside); ok(spin < 3.0, "turns at %.1f rad/s at most" % spin)
	var p := s.join(1, "A"); var w := s.serpents.spawn_worm(Data.erg_center(0)); w.sub = "brood"; w.state = "circle"; w.pos = Data.erg_center(0); p.pos = ter.at(w.pos); s.request(1, "mount", []); var heard := []; s.emit = func(m, d, _q = 0): if m == "toast": heard.append(d[0])
	s.trust = true; s.storm_t = 1e9; w.t = Data.WORM_TIRE - 16.0; run(s, 3); run(s, 14); ok(p.worm == w.id and not heard.any(func(t): return t.contains("tires")), "one of the brood never tires")

## A wound thumper on open sand must bring a worm, wherever the rocks are.
func test_thumper() -> void:
	var came := 0; var tried := 0
	for i in 12:
		var s := sim(); s.raid_t = 1e9; var at := Data.erg_center(i % 5) + Vector2.from_angle(i * 1.9) * 60.0; var b := s.fac.add("thumper", Vector2i(floori(at.x * 0.5), floori(at.y * 0.5)), 0); b.timer = 180.0; tried += 1
		for k in 1800: s.tick(); if s.ents.values().any(func(e): return e.kind == "worm" and e.state in ["emerge", "circle"]): came += 1; break
	ok(came == tried, "%d of %d thumpers brought a serpent in 3 minutes" % [came, tried])
## Swinging while spinning round, at every frame rate and past the half turn: nobody falls apart or disappears.
## A worm that bursts out, circles, is ridden and dives: no ring ever jumps, tears off or turns over, and the rider stands still on it.
func test_worm_body() -> void:
	var land := Terrain.new(7); var b := NativeWorms.new(); b.setup(land.nat); var dt := 1.0 / 60; var mid := Data.erg_center(0); var at := mid; var yaw := 0.3; var now := 0.0; var old: Array = []; var jump := 0.0; var tear := 0.0; var roll := 1.0; var shake := 0.0; var seat := Vector3.ZERO; var sv := Vector3.ZERO; var count := 0; var mean := 0.0; var below := -99.0; var when := 0.0
	for part in [["emerge", 5.0, 0.0], ["circle", 6.0, 9.0], ["ride", 14.0, 21.0], ["leave", 3.0, 12.0]]:
		var t := 0.0
		while t < part[1]:
			t += dt; now += dt; var home := mid - at; yaw = rotate_toward(yaw, atan2(-home.x, -home.y), 0.7 * dt) if home.length() > 45.0 else yaw + sin(now * 0.7) * 0.8 * dt; at += Vector2(-sin(yaw), -cos(yaw)) * float(part[2]) * dt; b.begin(); var us := Time.get_ticks_usec(); b.step(1, part[0], t, at, yaw, 1.0, dt); b.buffer(); mean += Time.get_ticks_usec() - us; count += 1; var r: Array = b.rings()
			for i in r.size():
				if not old.is_empty() and part[0] != "emerge": jump = maxf(jump, r[i].origin.distance_to(old[i].origin) / dt)
				if i > 0: tear = maxf(tear, r[i].origin.distance_to(r[i - 1].origin))
				if part[0] == "ride" and t > 7.0: roll = minf(roll, r[i].basis.y.normalized().y)
			var q := b.seat(1); var v := (q - seat) / dt; if part[0] == "ride" and t > 1.0 and (v - sv).length() > shake: shake = (v - sv).length(); when = t
			if part[0] == "ride": below = maxf(below, land.height(q.x, q.z) - q.y)
			seat = q; sv = v; old = r
	ok(jump < 45.0, "rings move with the animal, fastest %.0f m/s" % jump); ok(tear < 8.2, "no gap between rings, widest %.1f m" % tear); ok(roll > 0.55, "back stays up while it is ridden, %.2f" % roll); ok(shake < 2.0, "the rider's place moves evenly, %.2f m/s in one frame at %.1f s" % [shake, when]); ok(below < 0.0, "the rider stands above the sand")
	var cam := b.clear(b.seat(1) - Vector3.UP * 3.0, 1.6); ok(cam.distance_to(b.seat(1)) < 12.0 and cam.distance_to(b.rings()[2].origin) >= 6.8, "a camera inside the serpent is put outside")
	print("    one serpent: %.0f us a frame" % (mean / count))

## A pen nobody has fed yet holds no worm. A hungry one warns first, and a save does not forget which it is.
func test_pen() -> void:
	var heard := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.join(1, "A"); s.techs.worm_pens = true; s.emit = func(m, d, _p): if m == "toast": heard.append(d[0])
	var b := s.fac.add("worm_pen", Vector2i(60, 60), 0); s.construction.built(b); ok(b.idle < -9e4, "new pen: %.0f" % b.idle); s.fac.nat.set_mstate(b.id, PackedFloat32Array([0, 0, 0, -5000.0, 0])); run(s, 5); ok(s.fac.all.has(b.id) and heard.is_empty(), "an empty pen stays: %s" % [heard])
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.fac.all[b.id].idle < -4000.0, "a save knows that nobody lives there: %.0f" % t.fac.all[b.id].idle)
	var warned := 0; for i in range(170, 440): s.fac.nat.set_mstate(b.id, PackedFloat32Array([0, 0, 0, float(i), 0])); s._second(); warned = heard.filter(func(x): return "no feed" in x).size(); if not s.fac.all.has(b.id): break
	ok(warned == 1, "warned %d times" % warned); ok(not s.fac.all.has(b.id), "and out it comes")
func test_hum() -> void:
	var heard := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.join(1, "A"); s.techs.shield = true; s.emit = func(m, d, _p): if m == "toast": heard.append(d[0])
	var p: Sim.P = s.players[1]; p.shield = true; p.pos = s.terrain.at(Vector2(4, 4)); for i in 3: s.bodies.hum(p)
	ok(heard.is_empty(), "quiet on rock"); p.pos = s.terrain.at(Data.erg_center(0)); for i in 3: s.bodies.hum(p)
	ok(heard.size() == 1, "says it once off the rock: %s" % [heard]); p.shield = false; s.bodies.hum(p); p.shield = true; s.bodies.hum(p); ok(heard.size() == 2, "and again when it is switched on there")

# ---------------------------------------------------------------- stations: learning, vehicles and gear need their place
func test_stations() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var heard := []; s.emit = func(m, d, _t = 0): if m == "toast": heard.append(d[0])
	s.request(1, "research", ["harvester"]); ok(s.techs.is_empty() and "Build a scriptorium" in heard[-1], "nothing is learned without a station: %s" % [heard])
	s.request(1, "build", ["study", Vector2i(4, -1), 1]); var st: Factory.B = s.fac.at(Vector2i(4, -1)); ok(st != null and st.type == "study", "it stands"); if st == null: return
	p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 6.5)); s.request(1, "research", ["harvester"]); ok(s.techs.is_empty() and "7 m away" in heard[-1] or "6 m away" in heard[-1], "half a metre too far: %s" % heard[-1])
	p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 5.5)); var had: float = s.credits; s.request(1, "research", ["harvester"]); ok(s.techs.has("harvester") and s.credits < had, "learned at the station"); ok(st.id in s.views.active_ids(), "and it is seen working"); run(s, 8); ok(not st.id in s.views.active_ids(), "for a while")
	s.trust = true; p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 25.0)); s.request(1, "research", ["refining"]); ok(s.techs.has("refining"), "with a slow line there is a margin"); p.pos = s.terrain.at(st.center() + Vector2(0, 2.0 + 27.0)); s.request(1, "research", ["orbital"]); ok(not s.techs.has("orbital"), "but it ends"); s.trust = false
	# raiders leave it alone, taking it down gives everything back, it works without power and more than one may stand
	s.construction.hurt(st, 1e9); ok(s.fac.all.has(st.id), "raiders and serpents cannot break it"); had = s.storage.plate; s.request(1, "remove", [st.id]); ok(s.storage.plate == had + Data.BUILDINGS.study.cost.plate, "full refund"); ok(s.fac.station("study", p.p2()) == null, "gone")
	p.pos = s.terrain.at(Vector2(0, 8)); for q in [Vector2i(4, -1), Vector2i(8, -1)]: s.request(1, "build", ["study", q, 0])
	ok(s.fac.count.study == 2 and s.fac.station("study", Vector2(18, -2)).pos.x == 8, "two of them, the closer one counts"); ok(s.fac.station("airfield", p.p2()) == null, "the cottage is no landing flower"); var old := Sim.new(5); old.old_hub(); ok(old.fac.station("airfield", Vector2.ZERO).type == "hub" and old.fac.station("nest", Vector2.ZERO) == null, "an old hub stands in for some")
	s.join(2, "Bo"); s.players[2].pos = s.terrain.at(Vector2(10, 4)); s.players[1].pos = s.terrain.at(Vector2(10, 4)); s.request(2, "research", ["orbital"]); ok(heard[-1] == "Bo learned Tower of Babel", "a crew hears who it was: %s" % heard[-1])
	# an outpost far beyond the plateau
	var far := Vector2i(9999, 0)
	for i in 4000: var q := Vector2i.ZERO + Vector2i(Vector2.from_angle(i * 2.4) * (80.0 + i * 0.09)); if s.fac.can_place("study", q) == "": far = q; break
	ok(far.x < 9999, "stands on rock outside the landing plateau, too"); ok(s.fac.can_place("study", Vector2i(Data.erg_center(0) * 0.5)) == "Needs solid rock", "but not off the rock")
	# two people press Learn at the same time
	var count: int = s.storage.gear; s.request(1, "research", ["thumpers"]); s.request(2, "research", ["thumpers"]); ok(s.storage.gear == count - Data.tech_items("thumpers", 0).gear, "paid once")
