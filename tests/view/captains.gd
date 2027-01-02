extends "res://tests/view_spec.gd"
## Og as he is seen: the poses of NativeCaptain, and the feature `captains` in a world.

const View := preload("res://scripts/client/captain_view.gd")
const OG: Dictionary = Data.CAPTAINS.og
func hit(act: String) -> float: return OG.acts[act].hit[0]
const ACTS := ["sit", "rise", "walk", "sweep1", "sweep2", "great", "stuck", "great3", "stamp", "hand", "free", "rage", "stagger", "fall"]

func pose(v: Node3D, act: String, t: float, again := false, far := 0.0, going := 0.0) -> void:
	var a: Dictionary = OG.acts[act]; v.put(Vector3.ZERO, 0.0, act, t, a.len, PackedFloat32Array(a.get("hit", [])), far, going, 1.0 / 60.0, again)
## Runs an act from its beginning to `t`, a picture at a time.
func to(v: Node3D, act: String, t: float) -> void: for i in int(t * 60.0) + 1: pose(v, act, minf(i / 60.0, t), i == 0)
func finite(v: Node3D) -> bool: return range(16).all(func(j): return v.joint(j).is_finite()) and v.reach(2.0).is_finite()

func test_captain_poses() -> void:
	var v: Node3D = View.new("og"); add_child(v)
	for a: String in ACTS:
		var span: float = OG.acts[a].len; var good := true; var jump := 0.0; var was := []
		for i in int(span * 60.0) + 2:
			pose(v, a, i / 60.0, i == 0); good = good and finite(v)
			var at_now := []; for j in 16: at_now.append(v.joint(j).origin)
			if was: for j in 16: jump = maxf(jump, (at_now[j] as Vector3).distance_to(was[j]))
			was = at_now
		ok(good, a + " is whole"); ok(jump < 1.8, "%s never leaps: %.2f m in a picture" % [a, jump])
	to(v, "walk", 0.5); ok(v.joint(2).origin.y > 3.0 and v.joint(2).origin.y < 4.4, "he stands, his head at %.1f m" % v.joint(2).origin.y)
	to(v, "sweep1", hit("sweep1")); var tip: Vector3 = v.reach(2.6); ok(tip.z < -1.5 and tip.y < 1.1, "the first sweep passes before him at the knee: %s" % tip)
	to(v, "sweep2", hit("sweep2")); var high: Vector3 = v.reach(2.6); ok(high.z < -1.5 and high.y > tip.y + 0.4 and high.y < 2.2, "the second at the breast: %s" % high)
	to(v, "great", hit("great") - 0.3); ok(v.reach(2.6).z > 0.0 and v.reach(2.6).y > 3.5, "the post stands behind his head: %s" % v.reach(2.6))
	to(v, "great", hit("great")); ok(v.reach(2.6).z < -2.0 and v.reach(2.6).y < 0.8, "and it comes down into the earth: %s" % v.reach(2.6))
	to(v, "stamp", hit("stamp") - 0.2); var up: float = v.joint(15).origin.y; to(v, "stamp", hit("stamp")); ok(up > 1.0 and v.joint(15).origin.y < 0.5, "a foot high, then down: %.2f then %.2f" % [up, v.joint(15).origin.y])
	to(v, "hand", hit("hand")); ok(v.joint(5).origin.z < -0.6, "the left hand goes out: %s" % v.joint(5).origin)
	to(v, "fall", OG.acts.fall.len); ok(v.joint(2).origin.y < 1.6 and v.joint(2).origin.z < -1.5, "he lies on the ground: head %s" % v.joint(2).origin)
	# His mantle does not go into the floor, whatever he does.
	for a: String in ACTS:
		var deep := 9.0
		for i in int(OG.acts[a].len * 20.0) + 1:
			pose(v, a, i / 20.0, i == 0); var hem: Vector3 = v.joint(3).origin + v.joint(3).basis * (Vector3(0, -1.5, 0.45) * v.c); deep = minf(deep, hem.y)
		ok(deep > -0.05, "%s: his mantle stays on the floor: %.2f m" % [a, deep])
	# Going, a foot that is down stays where it was set.
	var slid := 0.0; var last := Vector3.INF; var far := 0.0
	for i in 240:
		far += 1.6 / 60.0; pose(v, "walk", 0.0, i == 0, far, 1.0)
		var f: Vector3 = v.joint(14).origin + Vector3(0, 0, -far)
		if i > 40 and f.y < 0.25: if last.is_finite(): slid = maxf(slid, Vector2(f.x - last.x, f.z - last.z).length())
		last = f if f.y < 0.25 else Vector3.INF
	ok(slid < 0.02, "his feet do not slide: %.3f m" % slid)
	v.free()

func test_captain_seen() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.views.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); ok(f != null, "the feature is there")
	var p := w.player.pos; var hp: float = w.my_stat()[Rows.Crew.HP]; w.on_message("captain", [99, "great", p.x, p.z - 4.0, PI, 0.0, 1])
	ok(f.list.has(99), "he is there")
	for i in 150: f.step(1.0 / 60.0)
	ok(f.crowns() and f._bar.visible and f._bar.size.x <= 420.0 and f._bar.size.y <= 44.0, "his bar is up: %s" % (f._bar.size if f._bar else Vector2.ZERO))
	ok(w.my_stat()[Rows.Crew.HP] < hp, "and it hurts: %s from %s" % [w.my_stat()[Rows.Crew.HP], hp])
	var after: float = w.my_stat()[Rows.Crew.HP]; for i in 60: f.step(1.0 / 60.0)
	ok(w.my_stat()[Rows.Crew.HP] == after, "once")
	f.hold(99, true); var here: Vector3 = f.at(99).origin; w.on_message("captain", [99, "stamp", p.x + 9.0, p.z, 0.0, 0.0, 1]); f.step(0.02); ok(f.at(99).origin == here, "held for a scene, the messages do not move him")
	f.hold(99, false); f.act(99, "fall", here, 0.0, 3.0); for i in 30: f.step(0.02)
	ok(f.joint(99, 2).origin.y - here.y < 2.0 and not f.crowns(), "fallen he lies, and the bar is gone")
	# What no guard holds: the great blow meets who holds up theirs. A dash at the moment, and it misses.
	f.act(99, "walk", here, 0.0, 0.0); w.my_stat()[Rows.Crew.HP] = hp; w.on_message("captain", [99, "great", p.x, p.z - 4.0, PI, 0.0, 1])
	for i in 150: w.player.dodge_t = 0.2; f.step(1.0 / 60.0)
	ok(w.my_stat()[Rows.Crew.HP] == hp, "a dash goes under it"); w.player.dodge_t = 0.0
	ok(Captains.answer("og", "great", "block") == "" and Captains.answer("og", "sweep2", "parry") == "parry", "which blows a guard holds")
	f.state({c = [["og", 98, "stamp", p.x + 20.0, p.z, 0.0, 0.5, 0, false]]}); ok(f.list.has(98) and f.list[98].who == "og", "who joins sees him")
	Net.set_process(true); Net.stop(false); w.free()
