extends SceneTree
## godot --headless --path . -s tests/captain_nimrod_test.gd: the fight of Nimrod, see parts/captains/nimrod.gd. tests/run.sh runs it with the unit tests.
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
const N := "nimrod"
var said: Array = []
func run(s: Sim, sec: float) -> void: for i in int(round(sec / Data.TICK)): s.tick()
## His keepers fallen, the chambers empty, and `players_` in his court: the keep shuts the gate and wakes him.
func court_(players_ := 1) -> Sim:
	var s := Sim.new(5, 0, 2, ""); s.old_hub(); s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.level = 8; s.raids_won = 1; s.rules.plagues = false
	said = []; s.emit = func(m, d, _to = 0): said.append([m, d])
	for i in players_: s.join(i + 1, char(65 + i))
	run(s, 0.1)
	var k: KeepRules.Held = s.parts.keep.list[Keeps.IDS.find(N)]; k.bars = 3; for c: int in KeepRules.plan(N).chambers: k.living[c] = []
	for p: Sim.P in s.players.values(): put_(s, p, seat_(s) + toward_(s) * 10.0 + Vector2(p.peer - 1, 0))
	run(s, 0.2); return s
func seat_(s: Sim) -> Vector2: return s.parts.captains._seat(N)
func toward_(s: Sim) -> Vector2: return ((Keeps.frame(s.terrain, N) * (Keeps.pairs(N, "I")[0][0] as Vector2)) - seat_(s)).normalized()
func put_(s: Sim, p: Sim.P, at: Vector2, air := 0.0) -> void: p.pos = Vector3(at.x, Keeps.floor_y(s.terrain, N) + air, at.y)
func f_(s: Sim) -> Captains.Fight: return s.parts.captains.fights.get(N)
func acts_() -> Array: return said.filter(func(q): return q[0] == "captain").map(func(q): return q[1][1])
func met_(act: String, since: float, at: Vector2, how := {}) -> bool: return Captains.meets(N, act, since, Vector2.ZERO, 0.0, Vector3(at.x, float(how.get("air", 0.0)), at.y), how)
func when_(act: String, far: float) -> float: var l := Captains.when(N, act, far); return l[0] if l else -1.0

func test_nimrod_blows() -> void:
	for a: String in ["arrow1", "arrow2", "arrow3", "long"]:
		var t := when_(a, 14.0); var h: float = Data.CAPTAINS.nimrod.acts[a].hit[0]
		ok(t > h and met_(a, t, Vector2(0, -14)) and not met_(a, h - 0.2, Vector2(0, -14)), a + " takes its time to who stands still")
		ok(not met_(a, t, Vector2(1.5, -14)) and not met_(a, t, Vector2(0, -14), {dash = true}), a + ": a step aside, or a dash")
		ok(float(Data.CAPTAINS.nimrod.acts[a].next) > when_(a, 30.0) if a != "long" else float(Data.CAPTAINS.nimrod.acts[a].len) > when_(a, 30.0), a + " arrives before the next act begins")
	ok(Captains.answer(N, "arrow3", "parry") == "parry" and Captains.answer(N, "long", "parry") == "" and Captains.answer(N, "long", "block") == "", "parry the third, the long one holds nothing")
	var front := Vector2(0, -2.5)
	ok(met_("staff1", 0.7, front) and Captains.answer(N, "staff1", "block") == "block" and not met_("staff1", 0.7, front, {sneak = true}), "guard the first")
	ok(met_("staff2", 0.7, front) and not met_("staff2", 0.7, front, {air = 1.0}), "jump the second")
	ok(met_("push", 0.8, front) and Captains.answer(N, "push", "block") == "block" and not met_("push", 0.8, Vector2(1.6, -2)), "guard the push")

func test_nimrod_wakes_keeps_away_and_leaps() -> void:
	var s := court_(); ok(f_(s) != null, "woken by the keep"); if f_(s) == null: return
	var p: Sim.P = s.players[1]; s.parts.dev.god[1] = true; run(s, Data.KEEPS.waking + 0.2); var f := f_(s); var e := f.e
	ok(e.sub == N and not f.act in ["sit", "rise"], "he fights: %s" % f.act)
	said.clear(); for i in 200: put_(s, p, e.pos + toward_(s) * 3.0 if i < 5 else p.p2()); s.tick()
	ok("leap" in acts_(), "he leaps back from who is near: %s" % [acts_()])
	said.clear(); run(s, 20.0); ok(acts_().filter(func(a): return a == "mark").size() >= 1 and "arrow3" in acts_(), "the mark and three arrows: %s" % [acts_()])

func test_nimrod_string_rain_kneel_and_fall() -> void:
	var s := court_(2); run(s, 1.0); for q: Sim.P in s.players.values(): s.parts.dev.god[q.peer] = true
	run(s, Data.KEEPS.waking); var f := f_(s); var e := f.e; var way: CaptainWay = f.way
	ok(is_equal_approx(e.maxhp, Data.CAPTAINS.nimrod.hp * 1.75 * s.difficulty), "more for two: %d" % e.maxhp)
	way.since_leap = 99.0; way._leap(s.players[1]); ok(f.act == "leap", "a leap")
	said.clear(); for i in 60: if f.act == "leap": put_(s, s.players[1], e.pos + (seat_(s) - e.pos).normalized() * 2.0); s.tick()
	ok(f.act == "stuck", "who reaches him finds the string empty: %s" % f.act)
	var h := e.hp; s.hurt_enemy(e, 100.0, 1); ok(is_equal_approx(h - e.hp, 150.0), "half as much again")
	run(s, 3.0); f = f_(s); f.queue = []; part_(s)._begin(f, "long", 1); h = e.hp; s.hurt_enemy(e, 100.0, 1); ok(is_equal_approx(h - e.hp, 150.0), "and while he kneels")
	for q: Sim.P in s.players.values(): s.parts.dev.god.erase(q.peer)
	part_(s)._begin(f, "walk"); said.clear(); var p: Sim.P = s.players[1]; p.hp = 100.0; put_(s, p, seat_(s) + toward_(s) * 8.0); way._rain(p)
	ok(said.any(func(q): return q[0] == "captain_x" and q[1][1] == "rain") and way.state().r.size() == 1, "rain is told, and to who joins")
	var mark_ := p.p2(); run(s, 2.2); ok(p.hp < 100.0, "who stays in the ring is hit: %.0f" % p.hp)
	p.hp = 100.0; put_(s, p, mark_); way._rain(p); put_(s, p, mark_ + toward_(s) * 3.0); way.rings[0][1] = s.time; way.tick([p], Data.TICK); ok(p.hp == 100.0, "who leaves it is not")
	e.hp = e.maxhp * 0.4; said.clear(); for q: Sim.P in s.players.values(): s.parts.dev.god[q.peer] = true
	part_(s)._begin(f, "walk"); run(s, 40.0); ok("rage" in acts_(), "at half: %s" % [acts_().slice(0, 8)])
	s.hurt_enemy(e, 1e9, 2); run(s, 0.3); ok(f_(s) == null and s.parts.captains.done(N) and "fall" in acts_(), "he falls")
func part_(s: Sim) -> Captains: return s.parts.captains

func test_nimrod_shields_hunters_and_walls() -> void:
	var s := court_(); s.parts.dev.god[1] = true; run(s, Data.KEEPS.waking + 0.2); var f := f_(s); var way: CaptainWay = f.way; var p: Sim.P = s.players[1]; var W = load("res://scripts/sim/parts/captains/nimrod.gd")
	var to := Keeps.frame(s.terrain, N); var h: Array = W.shield({}, 6); var m: Vector2 = h[0]   # a shield in the court, broad side to north and south
	put_(s, p, to * (m + Vector2(0, -1.0))); f.e.pos = to * (m + Vector2(0, 8.0)); said.clear()
	s.request(1, "captain", [N, "push", 6, 0, 1]); ok(way.shields.has(6) and is_equal_approx(way.shields[6][0].y, m.y + Data.CAPTAINS.nimrod.shove) and said.any(func(q): return q[0] == "captain_x" and q[1][1] == "shield"), "walked against, it rolls and all are told: %s" % [way.shields])
	ok(way.state().s.has(6), "and who joins")
	var now: Vector2 = way.shields[6][0]; put_(s, p, to * (now + Vector2(0, -4.0))); s.request(1, "captain", [N, "push", 6, 0, 1]); ok(way.shields[6][0] == now, "not from afar")
	ok(W.between(s.terrain, f.e.pos, p.p2(), way.shields) == 6 and not way.may(to * (now + Vector2(0, 6.0))), "he does not step where it is between them")
	f.e.yaw = Captains._yaw(p.p2() - f.e.pos); f.queue = []; part_(s)._begin(f, "long", 1); said.clear(); var kept := f.e.pos
	for i in 58: f.e.pos = kept; put_(s, p, to * (now + Vector2(0, -4.0))); s.tick()
	ok(way.shields[6][2] == false and W.between(s.terrain, f.e.pos, p.p2(), way.shields) != 6, "it stops the long arrow once, then breaks: %s %s" % [way.shields, f.act])
	said.clear(); part_(s)._begin(f, "walk"); f.rest = 99.0; way.since_hunt = 99.0; f.prey = 1; part_(s)._begin(f, "mark", 1); run(s, 0.1)
	ok(said.any(func(q): return q[0] == "captain_x" and q[1][1] == "hunt") and way.hunts.size() == 1, "a hunter shoots at the marked one")
	var w := KeepWalls.of(s.terrain, N); var open := 0
	for hatch: int in W.HATCHES: open += int(w.sees(W.hatch(s.terrain, hatch), part_(s)._up(seat_(s))))
	ok(open >= 1, "from a hatch he sees into the court: %d" % open)
	part_(s)._begin(f, "push"); f.e.pos = seat_(s); put_(s, p, seat_(s) + Vector2(2.5, 0)); ok(way.harm(p) == 1.0, "in the open")
	var wall := w.reach(part_(s)._up(seat_(s)), Vector3(1, 0, 0), 40.0); f.e.pos = seat_(s) + Vector2(wall - 3.0, 0); put_(s, p, seat_(s) + Vector2(wall - 0.6, 0)); ok(way.harm(p) > 1.5, "against a wall it hurts more: %.1f m" % wall)
	s.players[1].dead = 100.0; run(s, 0.3); ok(W.shield({}, 6)[2] and said.any(func(q): return q[0] == "captain_x" and q[1][1] == "whole"), "when the keep fills again they are back")

## A bot that dashes from what will meet it, jumps what runs low, leaves the rings and walks up to him. One that only stands dies.
func test_nimrod_bot() -> void:
	var s := court_(); var p: Sim.P = s.players[1]; run(s, Data.KEEPS.waking); var t := 0.0; var dashed := -9.0; var struck := 0.0
	while f_(s) != null and p.dead <= 0.0 and t < 480.0:
		var f := f_(s); var e := f.e; var at := p.p2(); var air := 0.0;
		var want := e.pos + toward_(s).rotated(t * 0.1) * 2.2; if not part_(s)._in_court(N, want): want = e.pos + (seat_(s) - e.pos).limit_length(2.2)
		for r: Array in f.way.rings:
			if at.distance_to(r[0]) < 2.6: want = r[0] + (at - r[0] if at != r[0] else toward_(s)).normalized() * 3.2
		var to := at.move_toward(want, 5.5 * Data.TICK); if part_(s)._in_court(N, to): at = to
		for w: float in Captains.when(N, f.act, at.distance_to(e.pos)):
			if f.t + Data.TICK >= w and f.t - Data.TICK < w and Captains.meets(N, f.act, w, e.pos, e.yaw, Vector3(at.x, 0, at.y), {}):
				if Data.CAPTAINS.nimrod.acts[f.act].high == "low": air = 1.2
				elif t - dashed >= 1.0 or t - dashed < 0.25: p.dodge = 0.35; if t - dashed >= 1.0: dashed = t
		put_(s, p, at, air); struck -= Data.TICK
		if struck <= 0.0 and air == 0.0 and p.dodge <= 0.0 and at.distance_to(e.pos) < 3.0:
			struck = 0.5; p.cd = 0.0; p.yaw = Captains._yaw(e.pos - at); s.request(1, "attack", [false, p.yaw, [], null, 1, 0])
		s.tick(); t += Data.TICK
	print("  the bot: %.0f s, health %.0f, %s, his %.2f" % [t, p.hp, "he fell" if part_(s).done(N) else "he stands", f_(s).e.hp / f_(s).e.maxhp if f_(s) else 0.0])
	ok(part_(s).done(N) and p.dead <= 0.0 and t > 120.0 and t < 420.0, "the bot wins in 2 to 7 minutes: %.0f s" % t)
	s = court_(); p = s.players[1]; t = 0.0
	while p.dead <= 0.0 and t < 120.0: s.tick(); t += Data.TICK
	ok(p.dead > 0.0, "who stands still dies: %.0f s" % t)
