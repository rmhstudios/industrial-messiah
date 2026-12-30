extends Node
## Og as he is seen: the poses of NativeCaptain, and the feature `captains` in a world, with a stand-in for his rows and for `Captains.meets` as long as the rules
## are not there to be asked.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
const View := preload("res://scripts/client/captain_view.gd")
## The row of Og, in the schema of the contract.
const OG := {hp = 4000, step = 1.6, turn = 1.2, size = 4.4, rage = 0.5, rows = [], acts = {
	sweep1 = {len = 1.6, hit = [1.1], shape = ["arc", 5.0, 1.6], high = "low", guard = false, parry = true, dmg = 30, next = 0.9},
	sweep2 = {len = 1.6, hit = [0.9], shape = ["arc", 5.0, 1.6], high = "breast", guard = true, parry = true, dmg = 30, next = 1.6},
	great = {len = 2.0, hit = [1.4], shape = ["line", 6.0, 1.2], high = "all", guard = false, parry = false, dmg = 60, next = 2.0},
	great3 = {len = 4.6, hit = [1.4, 2.6, 3.9], shape = ["line", 6.0, 1.2], high = "all", guard = false, parry = false, dmg = 50, next = 4.6},
	stamp = {len = 2.0, hit = [1.0], shape = ["ring", 7.0, 9.0], high = "ground", guard = false, parry = false, dmg = 25, next = 2.0},
	hand = {len = 2.0, hit = [1.2], shape = ["arc", 3.0, 0.7], high = "breast", guard = false, parry = true, dmg = 35, next = 2.0},
	sit = {len = 3.0}, rise = {len = 3.0}, walk = {len = 1.0}, stuck = {len = 3.0}, free = {len = 2.0}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 3.0},
}}
const ACTS := ["sit", "rise", "walk", "sweep1", "sweep2", "great", "stuck", "great3", "stamp", "hand", "free", "rage", "stagger", "fall"]

func pose(v: Node3D, act: String, t: float, again := false, far := 0.0, going := 0.0) -> void:
	var a: Dictionary = OG.acts[act]; v.put(Vector3.ZERO, 0.0, act, t, a.len, PackedFloat32Array(a.get("hit", [])), far, going, 1.0 / 60.0, again)
## Runs an act from its beginning to `t`, a picture at a time.
func to(v: Node3D, act: String, t: float) -> void: for i in int(t * 60.0) + 1: pose(v, act, minf(i / 60.0, t), i == 0)
func finite(v: Node3D) -> bool: return range(16).all(func(j): return v.joint(j).is_finite()) and v.reach(2.0).is_finite()

func test_captain_poses() -> void:
	var v: Node3D = View.new("og"); add_child(v)
	for a: String in ACTS:
		var len: float = OG.acts[a].len; var good := true; var jump := 0.0; var was := []
		for i in int(len * 60.0) + 2:
			pose(v, a, i / 60.0, i == 0); good = good and finite(v)
			var now := []; for j in 16: now.append(v.joint(j).origin)
			if was: for j in 16: jump = maxf(jump, (now[j] as Vector3).distance_to(was[j]))
			was = now
		ok(good, a + " is whole"); ok(jump < 1.8, "%s never leaps: %.2f m in a picture" % [a, jump])
	to(v, "walk", 0.5); ok(v.joint(2).origin.y > 3.0 and v.joint(2).origin.y < 4.4, "he stands, his head at %.1f m" % v.joint(2).origin.y)
	to(v, "sweep1", 1.1); var tip: Vector3 = v.reach(2.6); ok(tip.z < -1.5 and tip.y < 1.1, "the first sweep passes before him at the knee: %s" % tip)
	to(v, "sweep2", 0.9); var high: Vector3 = v.reach(2.6); ok(high.z < -1.5 and high.y > tip.y + 0.4 and high.y < 2.2, "the second at the breast: %s" % high)
	to(v, "great", 1.1); ok(v.reach(2.6).z > 0.0 and v.reach(2.6).y > 3.5, "the post stands behind his head: %s" % v.reach(2.6))
	to(v, "great", 1.4); ok(v.reach(2.6).z < -2.0 and v.reach(2.6).y < 0.8, "and it comes down into the earth: %s" % v.reach(2.6))
	to(v, "stamp", 0.8); var up: float = v.joint(15).origin.y; to(v, "stamp", 1.0); ok(up > 1.0 and v.joint(15).origin.y < 0.5, "a foot high, then down: %.2f then %.2f" % [up, v.joint(15).origin.y])
	to(v, "hand", 1.2); ok(v.joint(5).origin.z < -0.6, "the left hand goes out: %s" % v.joint(5).origin)
	to(v, "fall", 3.0); ok(v.joint(2).origin.y < 1.6 and v.joint(2).origin.z < -1.5, "he lies on the ground: head %s" % v.joint(2).origin)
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
	var h := s.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("captains"); ok(f != null, "the feature is there"); f.rows = {og = OG}
	var asked := []; f.judge = func(id, act, since, _from, _yaw, _at, how): asked.append([id, act, how.keys()]); return since >= 1.4
	var p := w.player.pos; var hp: float = w.my_stat()[2]; w._on("captain", [99, "great", p.x, p.z - 4.0, PI, 0.0, 1])
	ok(f.list.has(99), "he is there")
	for i in 150: f.step(1.0 / 60.0)
	ok(f.crowns() and f._bar.visible and f._bar.size.x <= 420.0 and f._bar.size.y <= 44.0, "his bar is up: %s" % (f._bar.size if f._bar else Vector2.ZERO))
	ok(asked.size() > 0 and asked[0][0] == "og" and str(asked[0][2]) == str([&"air", &"guard", &"dash"]), "this machine asks whether it meets you: %s" % [asked.slice(0, 2)])
	ok(w.my_stat()[2] < hp, "and it hurts: %s from %s" % [w.my_stat()[2], hp])
	var after: float = w.my_stat()[2]; for i in 60: f.step(1.0 / 60.0)
	ok(w.my_stat()[2] == after, "once")
	f.hold(99, true); var here: Vector3 = f.at(99).origin; w._on("captain", [99, "stamp", p.x + 9.0, p.z, 0.0, 0.0, 1]); f.step(0.02); ok(f.at(99).origin == here, "held for a scene, the messages do not move him")
	f.hold(99, false); f.act(99, "fall", here, 0.0, 3.0); for i in 30: f.step(0.02)
	ok(f.joint(99, 2).origin.y - here.y < 2.0 and not f.crowns(), "fallen he lies, and the bar is gone")
	Net.set_process(true); Net.stop(false); w.free()
