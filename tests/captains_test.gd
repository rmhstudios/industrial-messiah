extends SceneTree
## godot --headless --path . -s tests/captains_test.gd: the fights of the captains, see the part `captains`. tests/run.sh runs it with the unit tests.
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
const O := "og"
var said: Array = []
func run(s: Sim, sec: float) -> void: for i in int(round(sec / Data.TICK)): s.tick()
## A world where both keepers of Og have fallen, all chambers are empty and `players_` stand in his court. The keep shuts the gate and wakes him.
func court_(players_ := 1) -> Sim:
	var s := Sim.new(5, 0, 2, ""); s.old_hub(); s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.level = 8; s.raids_won = 1; s.rules.plagues = false
	said = []; s.emit = func(m, d, _to = 0): said.append([m, d])
	for i in players_: s.join(i + 1, char(65 + i))
	run(s, 0.1)
	var k: KeepRules.Held = s.parts.keep.list[0]; k.bars = 3; for c: int in KeepRules.plan(O).chambers: k.living[c] = []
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
## Og at a place with a yaw of 0: what is north of him, towards -z, is before him.
func met_(act: String, since: float, at: Vector2, how := {}) -> bool: return Captains.meets(O, act, since, Vector2.ZERO, 0.0, Vector3(at.x, float(how.get("air", 0.0)), at.y), how)

func test_og_blows() -> void:
	var front := Vector2(0, -3); var back := Vector2(0, 3)
	ok(met_("sweep1", 0.9, front) and not met_("sweep1", 0.9, front, {air = 1.0}) and not met_("sweep1", 0.9, front, {dash = true}), "jump the first")
	ok(met_("sweep2", 0.7, front, {air = 1.0}) and not met_("sweep2", 0.7, front, {sneak = true}) and Captains.answer(O, "sweep2", "block") == "block", "under or guard the second")
	ok(met_("great", 1.4, Vector2(0, -6)) and not met_("great", 1.4, Vector2(1.5, -4)) and Captains.answer(O, "great", "block") == "" and Captains.answer(O, "great", "parry") == "", "a step to the side")
	ok(met_("stamp", 1.1 + 6.0 / 9.0, Vector2(0, 6)) and not met_("stamp", 1.1 + 6.0 / 9.0, Vector2(0, 6), {air = 1.0}) and not met_("stamp", 1.1, Vector2(0, 6)) and not met_("stamp", 2.0, Vector2(0, 8)), "jump the ring")
	ok(met_("hand", 1.5, front) and Captains.answer(O, "hand", "block") == "" and Captains.answer(O, "hand", "parry") == "parry" and not met_("hand", 1.5, back), "the hand")
	ok(not met_("sweep1", 0.3, front) and not met_("walk", 0.0, front), "nothing between the blows")

func test_og_wakes_and_sleeps() -> void:
	var s := court_(); ok(f_(s) != null and s.parts.keep.list[0].shut, "woken by the keep"); if f_(s) == null: return
	var e := f_(s).e; var h := e.hp; s.hurt_enemy(e, 100.0, 1); ok(e.hp == h and e.sub == O, "nothing takes from him while he rises")
	run(s, 5.0); ok(f_(s).act == "rise", "he rises: %s" % f_(s).act); run(s, 3.2); ok(not f_(s).act in ["sit", "rise"] and acts_().slice(0, 2) == ["sit", "rise"], "and fights")
	s.hurt_enemy(e, 100.0, 1); ok(e.hp < h and s.ent_snapshot().any(func(r): return r[0] == e.id and r[2] == O), "every blow takes from him, and he is told as others are")
	ok(s.parts.captains.state().c[0][1] == e.id, "who joins hears of him")
	var saved := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(saved.parts.captains.fights.is_empty() and not saved.ents.values().any(func(q): return q.sub == O), "no fight is saved")
	s.players[1].dead = 100.0; run(s, 0.3); ok(f_(s) == null and not s.ents.has(e.id), "all dead: he sits again")
	s.players[1].dead = 0.0; put_(s, s.players[1], seat_(s) + toward_(s) * 6.0); run(s, 0.3); ok(f_(s) != null and f_(s).e.hp == f_(s).e.maxhp, "whole")

func test_og_stagger_rage_stuck_and_fall() -> void:
	var s := up_(2); var f := f_(s); var e := f.e; ok(is_equal_approx(e.maxhp, Data.CAPTAINS.og.hp * 1.75 * s.difficulty), "more for two: %d" % e.maxhp)
	Sim.reel(e, true, s.time); run(s, 0.1); ok(f.act == "stagger", "a parry staggers him: %s" % f.act); run(s, 2.4)
	Sim.reel(e, true, s.time); run(s, 0.1); ok(f.act != "stagger" and e.state != "stagger", "and then he resists")
	f.act = "stuck"; f.t = 0.0; var h := e.hp; s.hurt_enemy(e, 100.0, 1); ok(is_equal_approx(h - e.hp, 150.0), "half as much again while the post sticks")
	e.hp = e.maxhp * 0.4; said.clear(); run(s, 30.0); var l := acts_(); ok("rage" in l, "rage at half")
	f.raged = true; f.queue = []; s.parts.captains._start(f, ["great"], s.players[1]); said.clear(); run(s, 9.0)
	ok(acts_().slice(0, 3) == ["great3", "great3", "stuck"] or acts_().slice(0, 4) == ["great3", "great3", "stuck", "free"], "after the first, two more and then stuck: %s" % [acts_()])
	s.hurt_enemy(e, 1e9, 2); run(s, 0.3); ok(f_(s) == null and s.parts.captains.done(O) and "fall" in acts_(), "he falls")
	var k: KeepRules.Held = s.parts.keep.list[0]; ok(k.fallen and not k.shut and k.striker == "B", "and the keep hears it: %s" % k.striker)

func test_og_stays_in_his_court() -> void:
	var s := up_(); var p: Sim.P = s.players[1]; var far := 0.0
	for k in 600:
		var f := f_(s); if f == null: break
		put_(s, p, seat_(s) + Vector2.from_angle(k * 0.05) * 16.0)
		if not s.parts.captains._in_court(O, p.p2()): put_(s, p, seat_(s))
		s.tick(); far = maxf(far, f.e.pos.distance_to(seat_(s))); ok(s.parts.captains._in_court(O, f.e.pos), "in the court")
		if not s.parts.captains._in_court(O, f.e.pos): break
	ok(far > 2.0, "and he walks: %.1f" % far)

func test_og_answers_what_somebody_does() -> void:
	var s := up_(); var p: Sim.P = s.players[1]; var f := f_(s); said.clear()
	for k in 80: put_(s, p, f.e.pos + Vector2(sin(f.e.yaw), cos(f.e.yaw)) * 3.0); s.tick()
	ok("stamp" in acts_(), "the step for who stays behind him: %s" % [acts_()])
	said.clear(); p.block = true
	for k in 120: put_(s, p, f.e.pos + Vector2(-sin(f.e.yaw), -cos(f.e.yaw)) * 3.0); s.tick()
	p.block = false; ok("hand" in acts_(), "the hand for who guards: %s" % [acts_()])

## A bot with the first sword that answers each blow as `meets` says: the jump for what runs low, the dash for the rest. It dashes once a second at most
## and strikes every half second. One that only stands dies.
func test_og_bot() -> void:
	var s := court_(); var p: Sim.P = s.players[1]; run(s, Data.KEEPS.waking); var t := 0.0; var dashed := -9.0; var struck := 0.0
	while f_(s) != null and p.dead <= 0.0 and t < 420.0:
		var f := f_(s); var e := f.e; var at := p.p2(); var air := 0.0; p.dodge = maxf(0.0, p.dodge);
		var want := e.pos + toward_(s).rotated(t * 0.1) * 2.6; if not s.parts.captains._in_court(O, want): want = e.pos + (seat_(s) - e.pos).limit_length(2.6)
		at = at.move_toward(want, 5.0 * Data.TICK); if not s.parts.captains._in_court(O, at): at = p.p2()
		for w: float in Captains.when(O, f.act, at.distance_to(e.pos)):
			if f.t + Data.TICK >= w and f.t - Data.TICK < w and Captains.meets(O, f.act, w, e.pos, e.yaw, Vector3(at.x, 0, at.y), {}):
				if Data.CAPTAINS.og.acts[f.act].high in ["low", "ground"]: air = 1.2
				elif t - dashed >= 1.0 or t - dashed < 0.25: p.dodge = 0.35; if t - dashed >= 1.0: dashed = t
		put_(s, p, at, air); struck -= Data.TICK
		if struck <= 0.0 and air == 0.0 and p.dodge <= 0.0 and at.distance_to(e.pos) < 3.2:
			struck = 0.5; p.cd = 0.0; p.yaw = Captains._yaw(e.pos - at); s.request(1, "attack", [false, p.yaw, [], null, 1, 0])
		s.tick(); t += Data.TICK
	print("  the bot: %.0f s, health %.0f, %s" % [t, p.hp, "he fell" if s.parts.captains.done(O) else "he stands"])
	ok(s.parts.captains.done(O) and p.dead <= 0.0 and t > 120.0 and t < 360.0, "the bot wins in 2 to 6 minutes: %.0f s" % t)
	s = court_(); p = s.players[1]; t = 0.0
	while p.dead <= 0.0 and t < 120.0: s.tick(); t += Data.TICK
	ok(p.dead > 0.0, "who stands still dies: %.0f s" % t)
## The host leaves in mid fight: the world goes on elsewhere with no second captain left over, and he rises as hurt as they left him.
func test_og_passes_to_another_machine() -> void:
	var ids := ["00000000000000a1", "00000000000000a2"]
	var s := Sim.new(5, 0, 2, ""); s.old_hub(); s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.level = 8; s.raids_won = 1; s.rules.plagues = false; s.emit = func(_m, _d, _to = 0): pass
	for i in 2: s.join(i + 1, char(65 + i), ids[i])
	run(s, 0.1); var k: KeepRules.Held = s.parts.keep.list[0]; k.bars = 3; for c: int in KeepRules.plan(O).chambers: k.living[c] = []
	for p: Sim.P in s.players.values(): s.parts.dev.god[p.peer] = true; put_(s, p, seat_(s) + toward_(s) * 6.0 + Vector2(p.peer - 1, 0))
	run(s, Data.KEEPS.waking + 0.5); var f := f_(s); f.e.hp = f.e.maxhp * 0.5
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_pass([2])))); t.raid_t = 0.0; t.emit = func(_m, _d, _to = 0): pass
	var his := func(): return t.ents.values().filter(func(e): return e.sub == O).size()
	ok(his.call() == 0, "nothing of him comes over by itself: %d" % his.call())
	t.join(1, "B", ids[1]); t.parts.dev.god[1] = true; run(t, Data.KEEPS.waking + 1.0); var g := f_(t)
	ok(his.call() == 1 and g != null and t.parts.keep.list[0].shut, "one of him, awake again behind the shut gate: %d" % his.call())
	ok(g != null and absf(g.e.hp / g.e.maxhp - 0.5) < 0.02, "as hurt as they left him: %s" % (g.e.hp / g.e.maxhp if g else 0.0)); s.forget(); t.forget()
