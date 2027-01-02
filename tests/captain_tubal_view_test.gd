extends Node
## Tubal-cain as he is seen: the poses of NativeCaptain, and what his CaptainShow draws and judges.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
const View := preload("res://scripts/client/captain_view.gd")
const T: Dictionary = Data.CAPTAINS.tubal

func test_tubal_poses() -> void:
	var v: Node3D = View.new("tubal"); add_child(v)
	for a: String in T.acts:
		if a == "fire": continue
		var span: float = maxf(T.acts[a].len, 2.0); var good := true; var jump := 0.0; var was := []
		for i in int(span * 60.0) + 2:
			v.put(Vector3.ZERO, 0.0, a, i / 60.0, span, PackedFloat32Array(T.acts[a].get("hit", [])), 0.0, 0.0, 1.0 / 60.0, i == 0)
			good = good and range(16).all(func(j): return v.joint(j).is_finite()) and v.reach(1.36).is_finite()
			var now := []; for j in 16: now.append(v.joint(j).origin)
			if was: for j in 16: jump = maxf(jump, (now[j] as Vector3).distance_to(was[j]))
			was = now
		ok(good, a + " is whole"); ok(jump < 1.2, "%s never leaps: %.2f m in a picture" % [a, jump])
	var to := func(a: String, t: float) -> Vector3:
		for i in int(t * 60.0) + 1: v.put(Vector3.ZERO, 0.0, a, minf(i / 60.0, t), T.acts[a].len, PackedFloat32Array(T.acts[a].get("hit", [])), 0.0, 0.0, 1.0 / 60.0, i == 0)
		return v.reach(1.36)
	var down: Vector3 = to.call("beat4", 1.0); ok(down.z < -1.5 and down.y < 0.9, "the fourth comes down before him: %s" % down)
	var up: Vector3 = to.call("beat4", 0.8); ok(up.y > 2.8, "from over his head: %s" % up)
	var low: Vector3 = to.call("beat3", 0.7); ok(low.z < -1.3 and low.y < 1.0, "the third at the knee: %s" % low)
	v.free()

func test_tubal_seen() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); var show: CaptainShow = f.shows.tubal; show.set_process(false)
	w.player.pos = w.terrain.at(Vector2(w.player.pos.x, w.player.pos.z)); var p := w.player.pos; var hp: float = w.my_stat()[2]; f._new(99, "tubal", p + Vector3(0, 0, -6), PI)
	w._on("captain_x", ["tubal", "hot", 25.0]); w._on("captain_x", ["tubal", "fire", p.x, p.z, 1.3, 4.0, 0.0]); f.step(0.02)
	show._process(0.05); ok(w.my_stat()[2] < hp, "fire under your feet burns: %s from %s" % [w.my_stat()[2], hp]); ok(show._mm.multimesh.visible_instance_count == 1, "and is seen")
	for i in 100: show._process(0.05)
	ok(show.fires.is_empty() and show._mm.multimesh.visible_instance_count == 0, "and goes out")
	show.state({h = 9.0, w = 0.0, f = [[p.x, p.z, 1.3, 4.0, 0.0]]}); ok(show.hot == 9.0 and show.fires.size() == 1, "who joins sees it")
	Net.set_process(true); Net.stop(false); w.free()

## The hint at the anvil, and the water and the heavy blow from a real client through `ask` to the host.
func test_tubal_pours_from_the_client() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); var show: CaptainShow = f.shows.tubal; show.set_process(false)
	s.parts.captains.wake("tubal"); var fight: Captains.Fight = s.parts.captains.fights.tubal; var way: CaptainWay = fight.way; var a: Vector3 = show.anvil()
	var by: Vector2 = Vector2(a.x, a.z) - way._east() * 2.0; var p: Sim.P = s.players[1]; p.pos = Vector3(by.x, a.y, by.y); w.player.pos = p.pos
	f._new(fight.e.id, "tubal", s.terrain.at(fight.e.pos), 0.0); show.who = fight.e.id
	var dir: Vector3 = (a - w.player.pos).normalized(); var t: Dictionary = f.aim(w.player.pos, dir)
	ok(t.get("use", "") == "pour" and f.aim(w.player.pos, -dir).is_empty(), "a hint at the anvil, only when you look at it: %s" % [t])
	f.use(t); ok(way.wet > 0.0 and way.poured == {1: 1} and show.poured == 1, "the water reaches the host: %s %s" % [way.wet, way.poured])
	show.poured = 3; show.wet = 0.0; var none: Dictionary = f.aim(w.player.pos, dir); ok(none.get("text", "") == "No water left" and none.use == "", "used up: %s" % [none])
	w.player.act = Figures.HEAVY; f.blow(w.player.pos, dir, 1); ok(way.knocks == 1, "a heavy blow on the anvil counts: %d" % way.knocks)
	w.player.act = Figures.LIGHT; s.time += 1.0; f.blow(w.player.pos, dir, 1); ok(way.knocks == 1, "a light one does not")
	Net.set_process(true); Net.stop(false); w.free()
