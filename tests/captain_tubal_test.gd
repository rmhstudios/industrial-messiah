extends SceneTree
## godot --headless --path . -s tests/captain_tubal_test.gd: the fight of Tubal-cain, see parts/captains/tubal.gd. tests/run.sh runs it with the unit tests.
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
const O := "tubal"
var said: Array = []
func run(s: Sim, sec: float) -> void: for i in int(round(sec / Data.TICK)): s.tick()
## A world where both keepers of Og have fallen, all chambers are empty and `players_` stand in his court. The keep shuts the gate and wakes him.
func court_(players_ := 1) -> Sim:
	var s := Sim.new(5, 0, 2, ""); s.old_hub(); s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.level = 8; s.raids_won = 1; s.rules.plagues = false
	said = []; s.emit = func(m, d, _to = 0): said.append([m, d])
	for i in players_: s.join(i + 1, char(65 + i))
	run(s, 0.1)
	var k: KeepRules.Held = s.parts.keep.list[Keeps.IDS.find(O)]; k.bars = 3; for c: int in KeepRules.plan(O).chambers: k.living[c] = []
	for p: Sim.P in s.players.values(): put_(s, p, seat_(s) + toward_(s) * 6.0 + Vector2(p.peer - 1, 0))
	run(s, 0.2); return s
func seat_(s: Sim) -> Vector2: return s.parts.captains._seat(O)
func toward_(s: Sim) -> Vector2: return ((Keeps.frame(s.terrain, O) * (Keeps.pairs(O, "I")[0][0] as Vector2)) - seat_(s)).normalized()
func put_(s: Sim, p: Sim.P, at: Vector2, air := 0.0) -> void: p.pos = Vector3(at.x, Keeps.floor_y(s.terrain, O) + air, at.y)
func f_(s: Sim) -> Captains.Fight: return s.parts.captains.fights.get(O)
## He is up and about to choose.
func up_(players_ := 1) -> Sim:
	var s := court_(players_); for p: Sim.P in s.players.values(): s.parts.dev.god[p.peer] = true
	run(s, Data.KEEPS.waking + 0.2); return s
func acts_() -> Array: return said.filter(func(q): return q[0] == "captain").map(func(q): return q[1][1])
## Tubal at a place with a yaw of 0: what is north of him, towards -z, is before him.
func met_(act: String, since: float, at: Vector2, how := {}) -> bool: return Captains.meets(O, act, since, Vector2.ZERO, 0.0, Vector3(at.x, float(how.get("air", 0.0)), at.y), how)
const T: Dictionary = Data.CAPTAINS.tubal

func test_tubal_blows() -> void:
	var front := Vector2(0, -3)
	for a in ["beat1", "beat2", "hot1", "hot2"]:
		ok(met_(a, 0.7, front) and not met_(a, 0.7, front, {dash = true}) and not met_(a, 0.7, Vector2(0, 3)) and Captains.answer(O, a, "block") == "", a + ": dodge it")
	for a in ["beat3", "hot3", "spin"]: ok(met_(a, T.acts[a].hit[0], front) and not met_(a, T.acts[a].hit[0], front, {air = 1.0}), a + ": jump it")
	ok(met_("spin", 1.0, Vector2(0, 3)), "the spin reaches behind him")
	ok(met_("beat4", 1.0, front) and Captains.answer(O, "beat4", "parry") == "parry" and Captains.answer(O, "hot4", "parry") == "" and Captains.answer(O, "hot4", "block") == "", "parry the fourth, unless it glows")
	ok(met_("tongs", 1.1, Vector2(0, -12)) and not met_("tongs", 1.1, Vector2(1.2, -12)) and Captains.answer(O, "tongs", "parry") == "parry", "a step or parry the tongs")
	ok(met_("charge", 1.0, Vector2(0, -8)) and not met_("charge", 1.0, Vector2(1.8, -8)), "to the side of the charge")

func test_tubal_heats_burns_and_rings() -> void:
	var s := up_(); var p: Sim.P = s.players[1]; var f := f_(s); var w: CaptainWay = f.way; var seen := {}
	for i in 900:
		if f.act == "heat" or w.hot > 0.0: break
		put_(s, p, seat_(s) + toward_(s) * 6.0); s.tick(); seen[f.act] = true
	ok(seen.has("fetch") and f.act == "heat" and w.anvil().distance_to(f.e.pos) < 3.5, "he goes to the anvil: %s, %s %.1f, hot %s wait %s" % [seen.keys(), f.act, w.anvil().distance_to(f.e.pos), w.hot, w.wait])
	var h := f.e.hp; s.hurt_enemy(f.e, 100.0, 1); ok(f.act == "heat" and is_equal_approx(h - f.e.hp, 150.0), "his back to you, half as much again")
	run(s, 3.3); ok(w.hot > 20.0 and w.row(["beat1", "beat4", "tongs"]) == ["hot1", "hot4", "tongs"], "hot: %.0f" % w.hot)
	f.queue = []; s.parts.captains._start(f, ["beat1"], p); run(s, 1.0); ok(f.act == "hot1" and w.fires.size() == 1, "a hot blow leaves fire")
	s.parts.dev.god.erase(1); s.trust = false; p.hp = 100.0; var at := Vector2(w.fires[0][0], w.fires[0][1]); f.queue = []; f.rest = 99.0; part_walk_(s)
	for i in 30: put_(s, p, at); f.rest = 99.0; s.tick()
	ok(p.hp < 100.0, "who stands in it burns: %.0f" % p.hp); run(s, 5.0); ok(w.fires.is_empty(), "4 seconds")
	s.trust = true; put_(s, p, w.anvil() - w._east() * 2.0); s.request(1, "captain", [O, "water"]); ok(w.wet > 19.0 and w.hot == 0.0 and w.poured == {1: 1}, "water on the anvil")
	s.parts.dev.god[1] = true; run(s, 25.0); ok(w.hot == 0.0 or w.wet == 0.0, "none while it is wet")
	# cold, and the anvil before him
	s = up_(); p = s.players[1]; f = f_(s); w = f.way; f.e.pos = w.anvil() - w._east() * 3.0; f.e.yaw = Captains._yaw(w._east()); f.queue = []; put_(s, p, seat_(s) + toward_(s) * 12.0)
	s.parts.captains._begin(f, "beat4"); var rang := false
	for i in 60: s.tick(); rang = rang or f.act == "rung"
	ok(rang, "a cold hammer on the anvil rings: %s" % f.act)
func part_walk_(s: Sim) -> void: s.parts.captains._begin(f_(s), "walk")

func test_tubal_water_runs_out() -> void:
	var s := up_(2); var w: CaptainWay = f_(s).way; var by: Vector2 = w.anvil() - w._east() * 2.0; for p: Sim.P in s.players.values(): put_(s, p, by)
	for i in int(T.pour): w.wet = 0.0; s.request(1, "captain", [O, "water"])
	ok(w.wet > 19.0 and w.poured == {1: 3}, "three each: %s" % [w.poured]); w.wet = 0.0; s.request(1, "captain", [O, "water"]); ok(w.wet == 0.0, "the fourth is refused")
	s.request(2, "captain", [O, "water"]); ok(w.wet > 19.0 and w.poured == {1: 3, 2: 1} and w.state().n == w.poured, "a friend still has theirs")
	w.over(); w.wet = 0.0; s.request(1, "captain", [O, "water"]); ok(w.poured == {1: 1}, "the next fight")

func test_tubal_anvil_breaks() -> void:
	var s := up_(); var p: Sim.P = s.players[1]; var f := f_(s); var w: CaptainWay = f.way
	w.hot = 20.0; put_(s, p, w.anvil() - w._east() * 2.0); said.clear()
	s.request(1, "captain", [O, "strike"]); s.request(1, "captain", [O, "strike"]); ok(w.knocks == 1, "one swing counts once: %d" % w.knocks)
	for i in int(T.knocks) - 2: s.time += 0.5; s.request(1, "captain", [O, "strike"])
	ok(not w.smashed() and w.pace() == 1.0 and w.hot > 0.0, "seven are not enough")
	s.time += 0.5; s.request(1, "captain", [O, "strike"]); ok(w.smashed() and w.hot == 0.0 and said.filter(func(q): return q[0] == "captain_x" and q[1][1] == "knock").size() == int(T.knocks), "the eighth breaks it")
	f.queue = []; s.parts.captains._begin(f, "beat1"); var t := f.t; s.tick(); ok(is_equal_approx(f.t - t, Data.TICK * 1.2), "his beat is a fifth quicker: %.4f" % (f.t - t))
	s.parts.captains._begin(f, "walk"); w.wait = 0.0; said.clear(); run(s, 20.0); ok(not "fetch" in acts_() and not "heat" in acts_() and w.hot == 0.0, "and never heated again")
	s.parts.captains._begin(f, "walk"); w.begun("rage"); ok(w.hot == 0.0, "not by the broken floor either")

func test_tubal_half_and_fall() -> void:
	var s := up_(2); var f := f_(s); var e := f.e; var w: CaptainWay = f.way; ok(is_equal_approx(e.maxhp, T.hp * 1.75 * s.difficulty), "more for two")
	e.hp = e.maxhp * 0.4; said.clear(); f.queue = []; s.parts.captains._begin(f, "walk"); f.rest = 0.0; w.wait = 99.0
	for i in 200: s.tick()
	ok("rage" in acts_() and w.broken and w.hot > 100.0 and w.fires.size() > 10, "the floor opens: %s" % [acts_()])
	ok(said.any(func(q): return q[0] == "captain_x") and s.parts.captains.state().x.tubal.f.size() == w.fires.size(), "told, and to who joins")
	s.hurt_enemy(e, 1e9, 2); run(s, 0.3); ok(f_(s) == null and s.parts.captains.done(O) and w.fires.is_empty(), "he falls and the fire is out")

## A bot with the first sword that answers each blow as `meets` says: the jump for what runs low, the dash for the rest, and that stays off the fire. One that only stands dies.
func test_tubal_bot() -> void:
	var s := court_(); var p: Sim.P = s.players[1]; run(s, Data.KEEPS.waking); var t := 0.0; var struck := 0.0; var until := -1.0; var air := 0.0
	while f_(s) != null and p.dead <= 0.0 and t < 420.0:
		var f := f_(s); var e := f.e; var at := p.p2()
		var want := e.pos + toward_(s).rotated(t * 0.1) * 2.6; if not s.parts.captains._in_court(O, want): want = e.pos + (seat_(s) - e.pos).limit_length(2.6)
		for q: Array in f.way.fires: var off := want - Vector2(q[0], q[1]); if off.length() < q[2] + 0.5: want = Vector2(q[0], q[1]) + off.normalized() * (q[2] + 0.7)
		var next := at.move_toward(want, 5.0 * Data.TICK); if s.parts.captains._in_court(O, next): at = next
		p.dodge = 0.0; air = 0.0
		for w: float in Captains.when(O, f.act, at.distance_to(e.pos)):
			if absf(f.t - w) <= 0.2 and Captains.meets(O, f.act, w, e.pos, e.yaw, Vector3(at.x, 0, at.y), {}):
				if T.acts[f.act].high == "low": air = 1.2
				else: p.dodge = 0.35
		put_(s, p, at, air); struck -= Data.TICK
		if struck <= 0.0 and air == 0.0 and p.dodge <= 0.0 and at.distance_to(e.pos) < 3.2:
			struck = 0.5; p.cd = 0.0; p.yaw = Captains._yaw(e.pos - at); s.request(1, "attack", [false, p.yaw, [], null, 1, 0])
		s.tick(); t += Data.TICK
	print("  the bot: %.0f s, health %.0f, %s" % [t, p.hp, "he fell" if s.parts.captains.done(O) else "he stands"])
	ok(s.parts.captains.done(O) and p.dead <= 0.0 and t > 120.0 and t < 360.0, "the bot wins in 2 to 6 minutes: %.0f s" % t)
	s = court_(); p = s.players[1]; t = 0.0
	while p.dead <= 0.0 and t < 120.0: s.tick(); t += Data.TICK
	ok(p.dead > 0.0, "who stands still dies: %.0f s" % t)
