extends Node
## Each captain in the middle of a blow in his own court, from a player's eyes, with his bar up, and Agag's veils, a bound angel and a free one beside its
## friend, all in one start of the game: tools/fights.sh OUT_DIR [og agag nimrod tubal_cain veils bound_angel angel_beside_you]. SIZE=1280x720

class NoWarm extends RefCounted:   ## the world takes it for a director, and so does not show every model once before the first picture
	var a := {}
	func tick(_dt: float) -> void: pass

## Places in map metres of the keep, the middle of its court is near (0, 0). at: the captain, eye: the player, act and t: the blow and the second of it.
const SHOTS := {
	og = {keep = "og", at = Vector2(-2.6, -0.8), eye = Vector2(-9.6, 0.8), act = "sweep2", t = 0.86, up = 0.12},
	agag = {keep = "agag", at = Vector2(1.5, 0.0), eye = Vector2(-5.2, 0.6), act = "three", t = 0.66, up = 0.0},
	nimrod = {keep = "nimrod", at = Vector2(2.0, -0.8), eye = Vector2(-4.0, 0.7), act = "arrow3", t = 0.6, up = 0.02, turn = 0.75},
	tubal_cain = {keep = "tubal", at = Vector2(-4.0, -1.0), eye = Vector2(3.0, 1.6), act = "hot4", t = 0.78, up = -0.06, from_anvil = true},
	veils = {keep = "agag", eye = Vector2(-15.6, -19.0), to = Vector2(0.0, -19.0), up = 0.02},
	bound_angel = {keep = "og", up = 0.14},
	angel_beside_you = {keep = "og", at = Vector2(-2.6, -0.8), eye = Vector2(-10.0, 0.6), act = "sweep1", t = 0.55, up = 0.0, friend = true},
}
const FRAMES := 24   ## of the act that run before the picture, so that dust and arrows are on their way; only the last few are drawn

var w: World; var k: Feature; var f: Feature; var angel: Feature; var up := {}

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[0]; var names: Array = Array(a.slice(1)) if a.size() > 1 else SHOTS.keys()
	DirAccess.make_dir_recursive_absolute(out); Settings.temp = true
	Net.host({seed = 5, crew = 0, name = "scene"}, false); var s: Sim = Net.sim; s.raid_t = 1e9; var q := s.welcome(1); q.you = 1; q.pos = s.players[1].pos; w = World.new(); w.director = NoWarm.new(); add_child(w); w.setup(q)
	var keeps := []; for n: String in names: if not SHOTS[n].keep in keeps: keeps.append(SHOTS[n].keep); w.terrain.level_keep(SHOTS[n].keep)
	RenderingServer.render_loop_enabled = false; print("SHOT world up %.0f s" % (Time.get_ticks_msec() / 1000.0))
	k = w.feature("keep"); f = w.feature("captains"); angel = w.feature("angels")
	up = {k = keeps.map(func(n): return [Keeps.IDS.find(n), 1, 0, 0, 0, 20, 2])}; k.state(up); for n: String in keeps: k._at_gate[n] = true
	for i in 150: s.ents.clear(); w.ents.view.clear(); k.state(up); await get_tree().process_frame   # until the loading cover is gone
	print("SHOT settled %.0f s" % (Time.get_ticks_msec() / 1000.0))
	Net.process_mode = Node.PROCESS_MODE_DISABLED; w.ents.view.clear(); k.state(up); w.ward = 2; s.clock = 0.4; w.st.clock = 0.4; w.sky.clock = 0.4   # the host says no more, and no blow of the picture counts
	for n in w.find_children("merchants*", "Node3D", true, false): n.visible = false
	for n: String in names: await _take(n, out); print("SHOT %s" % n)
	get_tree().quit()

func _yaw(d: Vector3) -> float: return atan2(-d.x, -d.z)

func _take(name_: String, out: String) -> void:
	var o: Dictionary = SHOTS[name_]; var keep: String = o.keep; var v: KeepView = k.props(keep); var p := w.player
	var at := Vector3.ZERO; var eye := Vector3.ZERO; var to := Vector3.ZERO
	if name_ == "bound_angel":
		var x := v.angel_at(); at = x.origin; eye = x.origin - x.basis.z * 4.4 + x.basis.x * 0.7; to = at + Vector3.UP * 0.4
	elif o.has("from_anvil"):
		var an: Vector2 = Keeps.things(keep, "tubal_anvil")[0][1]; at = v.world_at(an + o.at); eye = v.world_at(an + Vector2(1.9, 1.7)); to = at.lerp(v.world_at(an), 0.25)
	else: at = v.world_at(o.get("at", o.get("to", Vector2.ZERO))); eye = v.world_at(o.eye); to = at
	p.control = true; p.camera_owned = true; p.yaw = _yaw(to - eye); p.pitch = o.up; angel.state({})
	var id := 900 + SHOTS.keys().find(name_); var x_ := {}
	var friend: Camera3D = null; var me := -1
	if o.has("friend"):   # what a friend sees: you, the angel at your back, the captain before you
		friend = Camera3D.new(); friend.fov = 68.0; add_child(friend); var way := (at - eye).normalized(); var side := way.cross(Vector3.UP)
		friend.look_at_from_position(eye - way * 3.2 + side * -5.0 + Vector3.UP * 1.9, eye.lerp(at, 0.42) + Vector3.UP * 1.8)
		me = w.figs.nat.spawn(1, 1.0); angel.state({h = ["og"], c = "og", w = angel._name(), t = 0, d = 0, r = 0, n = {}})
	for i in FRAMES + 4:
		RenderingServer.render_loop_enabled = i >= FRAMES
		k.state(up); p.pos = eye; p.vel = Vector3.ZERO
		var left := (FRAMES + 3 - i) / 30.0
		if o.has("act") and i == 0:
			f.act(id, o.act, at, _yaw(eye - at) + o.get("turn", 0.0), maxf(o.t - left - 1.0 / 30.0, 0.0)); f.hold(id, true); f.list[id].met = {0: true, 1: true, 2: true}
			if keep == "tubal": f.shows.tubal.on(["hot", 25.0]); for q: Array in [[1.8, 3.4, 1.2], [-3.2, -2.6, 1.3], [-1.0, 3.8, 0.9]]: var c := eye.lerp(at, 0.5) + v.transform.basis * Vector3(q[0], 0, q[1]); f.shows.tubal.on(["fire", c.x, c.z, q[2], 6.0, 0.0])
			if keep == "nimrod":
				for q: Array in [[0.45, 2.6], [0.62, -2.4]]: var c := eye.lerp(at, q[0]) + v.transform.basis * Vector3(0, 0, q[1]); f.shows.nimrod.on(["rain", c.x, c.z, FRAMES / 30.0 + 0.25])
			if keep == "agag": f.shows.agag.on(["others", false, [9001, 9002]])
		if name_ == "agag" and i == FRAMES - 6:
			for n in 2: var side := (at - eye).normalized().cross(Vector3.UP) * (3.0 if n == 0 else -3.0); var c := at + side - (at - eye).normalized() * 0.8; f.shows.agag.on(["strike", 9001 + n, c.x, c.z, _yaw(eye - c)])
		if name_ == "veils" and i == 0: v.veil(11, "cut", true); v.veil(12, "burn", true)
		if o.has("friend"):
			w.figs.nat.put(me, eye, _yaw(at - eye), _yaw(at - eye), Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0); friend.make_current()
			if i == FRAMES - 22: angel.on("angel", ["stone", at])
		await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name_], 0.88); RenderingServer.render_loop_enabled = false
	if f.list.has(id): var c: Dictionary = f.list[id]; f.shows[c.who].gone(c); c.view.queue_free(); f.list.erase(id)
	if friend: friend.queue_free(); w.figs.nat.release(me); p.cam.make_current()
	angel.state({})
