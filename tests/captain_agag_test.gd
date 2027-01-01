extends SceneTree
## godot --headless --path . -s tests/captain_agag_test.gd: the fight of Agag, see parts/captains/agag.gd. tests/run.sh runs it with the unit tests.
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
const A := "agag"
const C: Dictionary = Data.CAPTAINS.agag
var said: Array = []
func run(s: Sim, sec: float) -> void: for i in int(round(sec / Data.TICK)): s.tick()
func court_() -> Sim:
	var s := Sim.new(5, 0, 2, ""); s.old_hub(); s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.level = 8; s.raids_won = 1; s.rules.plagues = false
	said = []; s.emit = func(m, d, _to = 0): said.append([m, d])
	s.join(1, "A"); run(s, 0.1)
	var k: KeepRules.Held = s.parts.keep.list[Keeps.IDS.find(A)]; k.bars = 3; for c: int in KeepRules.plan(A).chambers: k.living[c] = []
	put_(s, s.players[1], seat_(s) + toward_(s) * 5.0); run(s, 0.2); return s
func seat_(s: Sim) -> Vector2: return s.parts.captains._seat(A)
func toward_(s: Sim) -> Vector2: return ((Keeps.frame(s.terrain, A) * (Keeps.pairs(A, "I")[0][0] as Vector2)) - seat_(s)).normalized()
func put_(s: Sim, p: Sim.P, at: Vector2) -> void: p.pos = Vector3(at.x, Keeps.floor_y(s.terrain, A), at.y)
func f_(s: Sim) -> Captains.Fight: return s.parts.captains.fights.get(A)
func up_() -> Sim:
	var s := court_(); s.parts.dev.god[1] = true; run(s, Data.KEEPS.waking + 0.2); return s
func acts_() -> Array: return said.filter(func(q): return q[0] == "captain").map(func(q): return q[1][1])
func shades_(s: Sim) -> Array: return s.ents.values().filter(func(e): return e.sub == "agag_shade")
func met_(act: String, at: Vector2, how := {}) -> bool: return Captains.meets(A, act, C.acts[act].hit[0], Vector2.ZERO, 0.0, Vector3(at.x, 0.0, at.y), how)

func test_agag_blows() -> void:
	var front := Vector2(0, -2.5); var back := Vector2(0, 2.5)
	for a: String in ["one", "two"]: ok(met_(a, front) and not met_(a, back) and not met_(a, Vector2(0, -3.5)) and Captains.answer(A, a, "block") == "block", "guard " + a)
	ok(met_("three", front) and met_("three", back) and not met_("three", Vector2(0, -3.3)) and Captains.answer(A, "three", "block") == "" and Captains.answer(A, "three", "parry") == "parry", "parry the third, or stand off")
	ok(met_("thrust", Vector2(0, -6)) and not met_("thrust", Vector2(1.2, -4)) and Captains.answer(A, "thrust", "parry") == "", "to the side")
	for a: String in ["one", "two", "three", "thrust", "answer", "shade"]: ok(met_(a, front) and not met_(a, front, {dash = true}), "a dash goes under " + a)

func test_agag_answers_quick_blows() -> void:
	var s := up_(); var f := f_(s); var e := f.e; ok(shades_(s).size() == 2, "two beside him")
	f.act = "walk"; f.queue = []; f.rest = 9.0; said.clear(); var h := e.hp; s.hurt_enemy(e, 18.0, 1); ok(is_equal_approx(h - e.hp, 4.5), "the blade takes a quick blow: %.1f" % (h - e.hp)); run(s, 0.1); ok("answer" in acts_(), "and answers it: %s" % [acts_()])
	f.act = "walk"; f.rest = 9.0; said.clear(); h = e.hp; s.hurt_enemy(e, 18.0, 1); run(s, 0.1); ok(is_equal_approx(h - e.hp, 18.0) and not "answer" in acts_(), "he has lowered it")
	run(s, 4.1); f.act = "walk"; f.queue = []; f.rest = 9.0; said.clear(); h = e.hp; s.hurt_enemy(e, 42.0, 1); run(s, 0.1); ok(is_equal_approx(h - e.hp, 42.0) and not "answer" in acts_(), "a slow blow goes through")

func test_agag_shrouded_ones_and_weak_moment() -> void:
	var s := up_(); var f := f_(s); said.clear(); s.parts.captains._start(f, ["one", "two", "three"], s.players[1]); run(s, 6.0)
	ok(acts_().slice(0, 5) == ["one", "two", "three", "stuck", "free"], "after the third he stands on one foot: %s" % [acts_()])
	ok(said.filter(func(q): return q[0] == "captain_x" and q[1][1] == "strike").size() == 2, "and the two strike once each")
	var a: Sim.Ent = shades_(s)[0]; s.hurt_enemy(a, 18.0, 1); run(s, 0.2); ok(shades_(s).size() == 1, "one blow and a veil falls"); run(s, C.up); ok(shades_(s).size() == 2, "and stands up")
	f.act = "stuck"; f.t = 0.0; var h := f.e.hp; s.hurt_enemy(f.e, 18.0, 1); ok(is_equal_approx(h - f.e.hp, 27.0), "half as much again, and no answer")

func test_agag_veils() -> void:
	var s := up_(); var f := f_(s); var way: CaptainWay = f.way; var p: Sim.P = s.players[1]; var W = load("res://scripts/sim/parts/captains/agag.gd")
	var q: Array = W.ends(s.terrain, 26); var mid: Vector2 = (q[0] + q[1]) * 0.5; var n_: Vector2 = (q[1] - q[0]).orthogonal().normalized()
	f.e.pos = mid + n_ * 2.0; put_(s, p, mid - n_ * 2.0)
	ok(way.seen([p]).is_empty() and KeepWalls.of(s.terrain, A).sees(s.parts.captains._up(f.e.pos), s.parts.captains._up(p.p2())), "behind a veil he does not see them, and a blow still goes through")
	f.queue = []; f.rest = 0.0; s.parts.captains._begin(f, "walk"); said.clear(); var at := p.p2(); var first := -1
	for i in 40:
		f.e.pos = mid + n_ * 2.0 if f.act == "walk" else f.e.pos; put_(s, p, at); s.tick()
		if first < 0 and "thrust" in acts_(): first = i
	var stir := said.filter(func(x): return x[0] == "captain_x" and x[1][1] == "stir")
	ok(stir.size() >= 1 and stir[0][1][2] == 26 and first * Data.TICK > 0.6, "the cloth moves first, then the thrust: %d %s" % [first, acts_()])
	s.request(1, "captain", [A, "veil", 26, "sword"]); ok(way.down.get(26) == "cut" and way.seen([p]).size() == 1 and way.state().v[26] == "cut", "a blade cuts it, he sees them, who joins is told")
	s.request(1, "captain", [A, "veil", 27, "sword"]); ok(not way.down.has(27) or W.ends(s.terrain, 27)[0].distance_to(p.p2()) < 5.5, "not from afar")
	said.clear(); s.players[1].dead = 100.0; run(s, 0.3); ok(said.any(func(x): return x[0] == "captain_x" and x[1][1] == "whole") and way.down.is_empty(), "when the keep fills again they hang whole")

func test_agag_half_and_fall() -> void:
	var s := up_(); var f := f_(s); var e := f.e; e.hp = e.maxhp * 0.4; said.clear(); run(s, 12.0)
	ok("rage" in acts_() and s.parts.captains.state().x.agag.three and shades_(s).size() == 2, "three of him: %s" % [acts_()])
	s.players[1].dead = 100.0; run(s, 0.3); ok(f_(s) == null and shades_(s).is_empty(), "all dead: he sits, nothing stands about")
	s.players[1].dead = 0.0; put_(s, s.players[1], seat_(s) + toward_(s) * 5.0); run(s, Data.KEEPS.waking + 0.5)
	s.hurt_enemy(f_(s).e, 1e9, 1); run(s, 0.3); ok(f_(s) == null and s.parts.captains.done(A) and shades_(s).is_empty(), "he falls")

## A bot with the first sword that guards one and two, parries the third, dashes from the rest, and strikes every half second. One that only stands dies.
func test_agag_bot() -> void:
	var s := court_(); var p: Sim.P = s.players[1]; run(s, Data.KEEPS.waking); var t := 0.0; var dashed := -9.0; var struck := 0.0
	while f_(s) != null and p.dead <= 0.0 and t < 420.0:
		var f := f_(s); var e := f.e; var at := p.p2(); p.block = false
		var want := e.pos + toward_(s).rotated(t * 0.1) * 2.0; if not s.parts.captains._in_court(A, want): want = e.pos + (seat_(s) - e.pos).limit_length(2.0)
		at = at.move_toward(want, 5.0 * Data.TICK); if not s.parts.captains._in_court(A, at): at = p.p2()
		for w: float in Captains.when(A, f.act, at.distance_to(e.pos)):
			if f.t + Data.TICK >= w - 0.15 and f.t - Data.TICK < w:
				if f.act in ["thrust"]:
					if t - dashed >= 1.0 or t - dashed < 0.3: p.dodge = 0.35; if t - dashed >= 1.0: dashed = t
				else: p.block = true; p.block_t = 0.1; p.yaw = Captains._yaw(e.pos - at)
		put_(s, p, at); struck -= Data.TICK
		if struck <= 0.0 and not p.block and p.dodge <= 0.0 and at.distance_to(e.pos) < 3.0:
			struck = 0.5; p.cd = 0.0; p.yaw = Captains._yaw(e.pos - at); s.request(1, "attack", [false, p.yaw, [], null, 1, 0])
		s.tick(); t += Data.TICK; p.dodge = maxf(0.0, p.dodge)
	print("  the bot: %.0f s, health %.0f, %s" % [t, p.hp, "he fell" if s.parts.captains.done(A) else "he stands"])
	ok(s.parts.captains.done(A) and p.dead <= 0.0 and t > 120.0 and t < 360.0, "the bot wins in 2 to 6 minutes: %.0f s" % t)
	s = court_(); p = s.players[1]; t = 0.0
	while p.dead <= 0.0 and t < 120.0: s.tick(); t += Data.TICK
	ok(p.dead > 0.0, "who stands still dies: %.0f s" % t)
