extends SceneTree
## godot --headless --path . -s tests/serpent_test.gd: the rules of the crooked serpent, see the part `serpent`. tests/run.sh runs it with the unit tests.
const D := Data.SERPENT
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; preload("res://tests/tidy.gd").start(); if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t]); preload("res://tests/tidy.gd").up()
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

# ---------------------------------------------------------------- helpers
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func world_(players_ := 1) -> Array:
	var s := Sim.new(5, 0, 2, ""); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 1000
	for t in Data.TECHS: s.techs[t] = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; s.level = 8
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in players_: s.join(i + 1, char(65 + i)); s.parts.dev.god[i + 1] = true
	s.trust = true; return [s, said, s.parts.serpent]
func to_(s: Sim, at: Vector2, peer := 1) -> void: s.players[peer].pos = s.ground(s.terrain.at(at))
func horn_(s: Sim, at: Vector2) -> Factory.B: var b := s.fac.add("thumper", Vector2i((at / Data.TILE).floor()), 0); b.timer = Data.DRUM_TIME; return b
## Everybody stands beside a horn on its bed, and the first of them wakes it.
func woken_(players_ := 1, gifts: Array = []) -> Array:
	var q := world_(players_); var s: Sim = q[0]; var sp: Serpent = q[2]; var at := sp.middle() + Vector2(20, 0); var b := horn_(s, at)
	for p: Sim.P in s.players.values():
		to_(s, b.center() + Vector2(2, 0), p.peer); for g: String in gifts: s.parts.arms.gift(p, g)
	s.request(1, "serpent_wake", [b.id]); q[1].clear(); return q
## It circles, and nobody has struck it for long.
func ready_(sp: Serpent, what := "circle") -> void:
	sp._look(sp._near()); sp._do(what, sp.middle()); sp.s.time += 100.0; sp.open_t = 0.0; sp.pinned_t = 0.0; sp.since = 0.0; sp.share = 1.0
## What a blow takes of its health.
func blow_(sp: Serpent, part := "body", blow := 0, dashed := false, peer := 1, weapon := "sword") -> float:
	var was := sp.share; sp.struck(sp.s.players[peer], weapon, blow, part, dashed); return (was - sp.share) * sp.max_hp()
func msgs_(said: Array) -> Array: return said.filter(func(m): return m[0] == "serpent").map(func(m): return m[1])

# ---------------------------------------------------------------- waking
func test_serpent_wake() -> void:
	var q := world_(); var s: Sim = q[0]; var sp: Serpent = q[2]; var at := sp.middle() + Vector2(20, 0); var b := horn_(s, at); var id := b.id
	ok(sp.state() == {} and sp.keep() == {}, "it sleeps")
	to_(s, b.center() + Vector2(30, 0)); s.request(1, "serpent_wake", [id]); ok(not sp.awake() and s.storage.seal == 1000, "only from beside the horn")
	to_(s, b.center() + Vector2(2, 0)); b.timer = 0.0; s.request(1, "serpent_wake", [id]); ok(not sp.awake(), "only a horn that sounds"); b.timer = Data.DRUM_TIME
	var far := horn_(s, sp.middle() + Vector2(Data.DEEP_R + 20.0, 0)); to_(s, far.center() + Vector2(2, 0)); s.request(1, "serpent_wake", [far.id]); ok(not sp.awake(), "only in its deep")
	to_(s, b.center() + Vector2(2, 0)); s.parts.flood.phase = 1; s.request(1, "serpent_wake", [id]); ok(not sp.awake() and s.storage.seal == 1000, "not in the flood"); s.parts.flood.phase = 0
	s.parts.sabbath.phase = "rest"; s.request(1, "serpent_wake", [id]); ok(not sp.awake(), "not on the seventh day"); s.parts.sabbath.phase = ""
	s.storage.seal = 0; q[1].clear(); s.request(1, "serpent_wake", [id]); ok(not sp.awake() and q[1].any(func(m): return m[0] == "toast" and m[1][0] == "It wants a seal of wrath"), "without a seal")
	s.storage.seal = 3; s.request(1, "serpent_wake", [id]); ok(sp.act == "wake" and s.storage.seal == 2 and not s.fac.all.has(id), "one seal, and the horn goes: %s" % sp.act)
	var st := sp.state(); ok(st.a.size() == 7 and st.a[0] == "wake" and st.hp == 1.0 and st.missing == D.gifts and st == sp.hello(s.players[1]), "%s" % [st])
	ok(msgs_(q[1]).size() == 1 and msgs_(q[1])[0][0] == "wake", "told")
	ok(blow_(sp) == 0.0, "nothing hurts it while it comes up"); run(s, D.acts.wake.len + 0.3); ok(sp.act in ["circle", "strike", "sweep"], "then it begins: %s" % sp.act)
	s.parts.flood.phase = 1; run(s, 0.2); ok(not sp.awake() and sp.state() == {} and msgs_(q[1]).back()[0] == "", "it lies down when the flood begins")
func test_serpent_near() -> void:
	var q := woken_(); var s: Sim = q[0]; var sp: Serpent = q[2]; s.trust = false; ready_(sp, "swim")
	s.parts.arms.gift(s.players[1], "eye"); to_(s, sp.middle() + Vector2(D.near + 10.0, 0)); s.request(1, "serpent_hit", ["sword", 0, "back", false]); ok(sp.act == "swim", "a claim from beyond near does nothing")
	ready_(sp); to_(s, sp.middle() + Vector2(D.near + 10.0, 0)); ok(blow_(sp) == 0.0, "nor a blow on the body")
	to_(s, sp.middle()); ok(blow_(sp) == 0.0, "nor one from far off the ring"); to_(s, sp.middle() + Vector2(0, D.ring - 2.0)); ok(blow_(sp) > 0.0, "beside the ring it lands")
	ready_(sp); s.request(1, "serpent_hit", ["sword", 0, "body", false]); var had := sp.share; s.time += 0.01; sp.pinned_t = 5.0; for i in 20: s.request(1, "serpent_hit", ["sword", 0, "body", false])
	ok(had < 1.0 and had - sp.share < (1.0 - had) * 3.0, "no faster than the weapon goes")

# ---------------------------------------------------------------- the guards
func test_serpent_guards() -> void:
	var q := woken_(2); var s: Sim = q[0]; var sp: Serpent = q[2]; var a: Sim.P = s.players[1]
	var full := Arms.hit("sword", 1, 0) * D.body
	ready_(sp); ok(is_equal_approx(blow_(sp), full * D.rung), "shut scales")
	ready_(sp); ok(is_equal_approx(blow_(sp, "body", 3), Arms.hit("sword", 1, 3) * D.body * D.rung), "a heavy blow without the bed opens nothing")
	ready_(sp, "strike"); sp.since = 2.0; ok(is_equal_approx(blow_(sp, "head"), Arms.hit("sword", 1, 0)), "but the head while it lies")
	ready_(sp); ok(blow_(sp) > 0.0 and blow_(sp) == 0.0, "it leans away"); ok(blow_(sp, "body", 0, false, 2) > 0.0, "from each by himself")
	s.time += D.shy + 0.1; ok(blow_(sp) > 0.0, "until shy is past")
	ready_(sp); blow_(sp); ok(blow_(sp, "body", 0, true) == 0.0, "a dash without the step is as any")
	s.parts.arms.gift(a, "step"); ready_(sp); blow_(sp, "body"); ok(blow_(sp) == 0.0, "with the step it shies until the dash")
	ok(is_equal_approx(blow_(sp, "body", 0, true), full * 2.0 * D.rung) and sp.pinned_t == D.pinned, "out of a dash: twice, and pinned")
	ok(blow_(sp) > 0.0 and blow_(sp, "body", 0, false, 2) > 0.0 and blow_(sp, "body", 0, false, 2) > 0.0, "pinned for everybody")
	s.parts.arms.gift(a, "bed"); ready_(sp); ok(is_equal_approx(blow_(sp), full * D.rung), "with the bed still shut")
	s.time += 10.0; ok(is_equal_approx(blow_(sp, "body", 3), Arms.hit("sword", 1, 3) * D.body) and sp.open_t == D.open, "the heavy blow opens")
	ok(is_equal_approx(blow_(sp, "body", 0, false, 2), full), "for everybody")
	ready_(sp); ok(is_equal_approx(blow_(sp, "body", 0, false, 2), full * D.rung), "shut again")
	for w: String in Data.WEAPONS:
		s.parts.arms.equip(a, w, 5)
		for blow in [0, 3]:
			ready_(sp, "strike"); sp.since = 2.0; ok(is_equal_approx(blow_(sp, "head", blow, false, 1, w), Arms.hit(w, 5, blow)), "%s %d" % [w, blow])
	# the earth
	ready_(sp, "swim"); ok(blow_(sp, "back") == 0.0 and sp.act == "swim", "nothing drives it up"); ok(blow_(sp, "body") == 0.0, "nothing of it lies there")
	sp.share = 0.5; sp._legs = 0; sp._end(); ok(sp.act == "burst" and is_equal_approx(sp.share, 0.5 + D.heal), "a dive heals: %f" % sp.share)
	s.parts.arms.gift(a, "eye"); ready_(sp, "swim"); sp.share = 0.5; sp.whom = 1; sp._legs = 2
	sp.struck(a, "sword", 0, "back", false); ok(sp.act == "caught" and sp.share == 0.5, "driven up")
	sp._dive = 0.0; run(s, D.acts.caught.len + 0.2); ok(sp.act in ["circle", "strike", "sweep"] and sp.share < 0.5 + D.heal, "and it has not healed: %s %f" % [sp.act, sp.share])
	# its breath
	ready_(sp); var c := sp.middle() + Vector2(0, 30); sp.coals = [[c.x - 4, c.y, c.x + 4, c.y, 1, D.coals]]; to_(s, c + Vector2(0, D.douse - 1.0))
	ok(not sp.struck(a, "sword", 0, "coal", false) and sp.coals.size() == 1, "coals without the furnace")
	sp.share = 0.5; run(s, 1.0); var fed := sp.share - 0.5; ok(is_equal_approx(snappedf(fed, 1e-6), snappedf(D.mend[sp.missing()] + D.fed, 1e-6)), "a line feeds it: %f" % fed)
	s.parts.arms.gift(a, "furnace"); to_(s, c + Vector2(0, D.douse + 4.0)); ok(not sp.struck(a, "sword", 0, "coal", false), "from too far")
	to_(s, c + Vector2(0, D.douse - 1.0)); ok(sp.struck(a, "sword", 0, "coal", false) and sp.coals.is_empty(), "doused")
	ok(Serpent.missing_of(["eye", "bed", "gall"]) == ["step", "furnace"], "what is missing")
func test_serpent_course() -> void:
	var q := woken_(); var s: Sim = q[0]; var sp: Serpent = q[2]; to_(s, sp.middle())
	var seen := {}; var row := []
	for share_ in [0.9, 0.5, 0.2]:
		ready_(sp); for i in 4000:
			sp.share = share_; var was := sp.since; to_(s, sp.middle().lerp(Serpent.base(sp.middle(), sp.gone), 0.5)); s.tick()
			if sp.since < was or sp.since == 0.0: seen[[share_, sp.act]] = true; row.append(sp.act)
		ok(seen.has([share_, "strike"]) and seen.has([share_, "sweep"]), "%s" % [seen.keys()])
	ok(not seen.has([0.9, "swim"]) and not seen.has([0.9, "breathe"]) and seen.has([0.5, "swim"]) and seen.has([0.5, "burst"]) and not seen.has([0.5, "coil"]), "below under it dives: %s" % [seen.keys()])
	ok(seen.has([0.2, "breathe"]) and seen.has([0.2, "coil"]), "below burns it breathes and coils: %s" % [seen.keys()])
	var bad := 0; for i in range(2, row.size()): if row[i] == row[i - 1] and row[i] == row[i - 2] and row[i] != "swim": bad += 1
	ok(bad == 0, "never the same three times: %d" % bad)
	ready_(sp); sp.coals.clear(); sp._do("breathe", sp.middle()); run(s, D.acts.breathe.hit[0] + 0.3); ok(sp.coals.size() >= 2 and sp.coals.size() <= 3 and sp.coals[0].size() == 6, "its breath leaves coals: %d" % sp.coals.size())
	# each leg of a dive ends where the next begins
	sp.share = 0.5; sp._legs = 4; var from := Serpent.base(sp.middle(), sp.gone)
	for i in 4:
		sp._leg(from, s.players[1]); var began := Serpent.head(sp.middle(), "swim", sp.gone, sp.to, sp.ring, 0.0)
		ok(began.distance_to(from) < 0.1 and sp.to.distance_to(sp.middle()) <= D.ring, "leg %d begins at %s, not %s" % [i, from, began]); from = sp.to
func test_serpent_crew() -> void:
	var q := woken_(); var s: Sim = q[0]; var sp: Serpent = q[2]; ready_(sp)
	ok(sp.max_hp() == D.hp, "for one"); sp.share = 0.5
	for i in [2, 3]: s.join(i, "P%d" % i); s.parts.dev.god[i] = true; to_(s, sp.middle(), i)
	run(s, 0.2); ok(is_equal_approx(sp.max_hp(), D.hp * (1.0 + D.crew * 2)) and absf(sp.share - 0.5) < 0.02, "more of it, the same share: %f" % sp.share)
	for i in [2, 3]: to_(s, sp.middle() + Vector2(500, 0), i)
	run(s, 0.2); ok(sp.crew == 3, "it stays as great")
	to_(s, sp.middle() + Vector2(500, 0)); run(s, D.empty - 1.0); ok(sp.awake(), "not yet"); run(s, 1.5); ok(not sp.awake() and sp.share == 1.0 and sp.coals.is_empty(), "it lies down whole")

# ---------------------------------------------------------------- saving and bowing
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
func test_serpent_save() -> void:
	var q := woken_(); var s: Sim = q[0]; var sp: Serpent = q[2]; ok(s.storage.seal == 999, "paid")
	var t := again_(s); ok(t.storage.seal == 1000 and not t.parts.serpent.awake() and not t.parts.serpent.tamed, "a save in the fight gives the seal back: %s" % t.storage.seal)
	ready_(sp); sp.share = 0.00001; var teeth: int = s.storage.tooth; to_(s, sp.middle()); sp.struck(s.players[1], "sword", 0, "body", false)
	ok(sp.act == "lay" and s.storage.tooth == teeth + D.spoil.tooth and sp.to.distance_to(sp.middle()) < D.ring, "it bows: %s" % sp.act)
	t = again_(s); var u: Serpent = t.parts.serpent; ok(u.act == "lay" and u.to.distance_to(sp.to) < 0.1 and u.fought.has("A") and t.storage.seal == 999, "bowed stays bowed")
	run(s, D.empty + 5.0); ok(sp.act == "lay", "also with nobody there")
func test_serpent_tame() -> void:
	var q := woken_(3); var s: Sim = q[0]; var sp: Serpent = q[2]; ready_(sp); run(s, 0.2)
	s.join(4, "Late"); to_(s, sp.middle(), 4); sp.share = 0.00001; sp._do("circle", sp.middle()); sp.fought.erase("Late")
	sp._bow(); to_(s, sp.to + Vector2(3, 0), 1); s.request(1, "serpent_tame", []); ok(sp.act == "lay" and not sp.tamed, "not without a crook")
	s.gear["*"] = ["hooks"]; to_(s, sp.to + Vector2(D.reach + 5.0, 0), 1); s.request(1, "serpent_tame", []); ok(not sp.tamed, "not from far off")
	to_(s, sp.to + Vector2(3, 0), 1); s.request(1, "serpent_tame", []); ok(sp.tamed and not sp.awake() and s.parts.brood.folk.keys().size() == 3 and not s.parts.brood.folk.has("Late"), "all who fought: %s" % [s.parts.brood.folk])
	var b := horn_(s, sp.middle()); to_(s, b.center() + Vector2(2, 0)); s.request(1, "serpent_wake", [b.id]); ok(not sp.awake(), "not twice in one garden")
	var t := again_(s); ok(t.parts.serpent.tamed, "and saved so")

# ---------------------------------------------------------------- what each machine asks
func test_serpent_meets() -> void:
	var mid := Vector2.ZERO; var tried := 0
	for act: String in ["strike", "sweep", "burst", "swim", "breathe", "coil"]:
		var a: Dictionary = D.acts[act]
		for at: Vector2 in [Vector2(10, 0), Vector2(20, 10), Vector2(40, 30), Vector2(30, -25)]:
			var to := at; var round_: float = a.get("ring", D.ring)
			if act == "swim": to = at + Serpent.base(mid, 0.0).direction_to(at) * 8.0
			ok(struck_(mid, act, to, round_, at, -1.0, Vector2.ZERO, false), "%s hits who stands at %s" % [act, at])
			var out := false
			for i in 16:
				for jump in [false, true]:
					for late in 16:
						if out: break
						var t0 := float(a.get("aim", 0.0)) + 0.5 + late * 0.1
						out = not struck_(mid, act, to, round_, at, t0, Vector2.from_angle(TAU * i / 16.0), jump)
			ok(out, "%s can be escaped from %s" % [act, at]); tried += 1
	ok(tried == 24 and not Serpent.meets(mid, "circle", 0.0, mid, D.ring, 0.0, 9.0, mid, 0.0) and not Serpent.meets(mid, "lay", 0.0, mid, D.ring, 0.0, 9.0, mid, 0.0), "the rest hurt nobody")
	ok(Serpent.lies("strike", 2.0) and not Serpent.lies("strike", 1.0) and not Serpent.lies("sweep", 2.0), "lies")
## Somebody stands at `at`. From t0 on they run that way, after a dash that makes them safe, or jump where they are and run. t0 < 0: they stand.
func struck_(mid: Vector2, act: String, to: Vector2, round_: float, at: Vector2, t0: float, way: Vector2, jump: bool) -> bool:
	var dt := 0.05; var t := 0.0
	while t < D.acts[act].len:
		t += dt; var p := at; var air := 0.0; var u := t - t0
		if t0 >= 0.0 and u > 0.0:
			if jump: air = maxf(0.0, 6.8 * u - 9.5 * u * u); p += way * 6.5 * u
			else: p += way * (5.0 * minf(u / 0.3, 1.0) + 6.5 * maxf(0.0, u - 0.3))
		if (t0 < 0.0 or jump or u <= 0.0 or u > 0.42) and Serpent.meets(mid, act, 0.0, to, round_, t - dt, t, p, air): return true
	return false

# ---------------------------------------------------------------- how hard it is
## Arithmetic, not a fight: the strongest weapon at tier 5, never a miss, never a pause, the head all the time, out of a dash and as the scapegoat.
func test_serpent_reckoning() -> void:
	var best := 0.0; for w: Dictionary in Data.WEAPONS.values(): best = maxf(best, maxf(w.quick / w.gap, w.heavy / w.slow))
	best *= float(Data.ARM_TIERS[4].factor) * Data.GOAT.might * 2.0
	for p in [1, 2, 4, 8]:
		var hp: float = D.hp * (1.0 + D.crew * (p - 1)); var most: float = best * p
		for m in [2, 3, 4]: ok(most < D.mend[m] * hp, "%d with %d missing: %.0f a second, it mends %.0f" % [p, m, most, D.mend[m] * hp])
		for m in [0, 1]: ok(most > D.mend[m] * hp * 4.0, "%d with %d missing: %.0f a second, it mends %.0f" % [p, m, most, D.mend[m] * hp])
## One fight of one person who brings all four, by a bot that runs to what lies on the ground and strikes whenever it can reach it.
func test_serpent_fight() -> void:
	var q := woken_(1, D.gifts); var s: Sim = q[0]; var sp: Serpent = q[2]; var p: Sim.P = s.players[1]; s.parts.arms.equip(p, "sword", 5)
	var cd := 0.0; var dash := 0.0; var t := 0.0
	while sp.fighting() and t < 1800.0:
		s.tick(); t += Data.TICK; cd -= Data.TICK; dash -= Data.TICK; if not sp.fighting(): break
		var at := p.p2(); var mid := sp.middle(); var head := Serpent.head(mid, sp.act, sp.gone, sp.to, sp.ring, sp.since)
		var part := "head"; var goal := head
		if sp.act == "swim": part = "back"
		elif not Serpent.lies(sp.act, sp.since): part = "body"; goal = mid + mid.direction_to(at if at != mid else mid + Vector2.RIGHT) * D.ring
		to_(s, at.move_toward(goal, 6.5 * Data.TICK)); at = p.p2()
		if not sp.coals.is_empty() and sp.struck(p, "sword", 0, "coal", false): continue
		if cd > 0.0 or at.distance_to(goal) > (6.0 if part == "back" else 3.5): continue
		var heavy := sp.open_t <= 0.0 and part != "back"; var out := dash <= 0.0 and part != "back"; if out: dash = Data.GAIT.breath
		sp.struck(p, "sword", 3 if heavy else 0, part, out); cd = Data.WEAPONS.sword.slow if heavy else Data.WEAPONS.sword.gap
	print("  one person, no guard missing: %.1f minutes" % (t / 60.0))
	ok(sp.act == "lay" and t >= 240.0 and t <= 840.0, "between 4 and 14 minutes: %.1f, %.2f left" % [t / 60.0, sp.share])
