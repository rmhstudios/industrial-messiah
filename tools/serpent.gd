extends Node3D
## The crooked serpent outside any fight: tools/serpent.sh OUT_PREFIX [shot ...]
## Every pose comes from NativeCrooked, the same that a fight will ask, and beside it stand a person, and at 200 m a serpent of the grass to tell it from.

const BIG := 3.0; const UNIT := 1.75 * BIG
## does, t: a pose of native/src/crooked.rs and how long it has been at it. cam: [yaw, pitch, metres, fov, what it looks at]. 0 is in front of it, 90 its right side.
const SHOTS := {
	rear = {does = "rear", t = 0.6, cam = [66, 3, 320, 36, Vector3(0, 52, 18)], man = [Vector3(14, 0, -38)]},
	strike = {does = "strike", t = 0.0, cam = [52, 9, 190, 34, Vector3(0, 14, -28)], man = [Vector3(17, 0, -82), Vector3(20, 0, -79), Vector3(15, 0, -77)]},
	breathe = {does = "breathe", t = 0.5, cam = [64, 11, 300, 34, Vector3(0, 14, -48)], man = [Vector3(34, 0, -120)], breath = true, clock = 0.722},
	coil = {does = "coil", t = 0.0, ring = 62.0, cam = [25, 35, 330, 36, Vector3(0, 0, 4)], man = [Vector3(4, 0, 6), Vector3(-5, 0, 2)]},
	swim = {does = "swim", t = 4.0, cam = [55, 14, 340, 36, Vector3(0, 2, 55)], man = [Vector3(22, 0, -46)]},
	lay = {does = "lay", t = 8.0, cam = [58, 9, 190, 34, Vector3(0, 9, -68)], man = [Vector3(9, 0, -128), Vector3(17, 0, -112)]},
	circle = {does = "circle", t = 3.0, cam = [180, 20, 340, 36, Vector3(28, 14, 0)], man = [Vector3(0, 0, -20)]},
	head = {does = "rear", t = 0.6, cam = [72, -2, 120, 30, Vector3(0, 93, -38)]},
	front = {does = "breathe", t = 0.5, cam = [12, 4, 130, 34, Vector3(0, 30, -70)]},
	lay_near = {does = "lay", t = 0.0, cam = [112, 6, 62, 40, Vector3(0, 9, -82)], man = [Vector3(21, 0, -92)]},
	open = {does = "lay", t = 0.0, open = true, cam = [72, 18, 230, 34, Vector3(20, 6, -5)], man = [Vector3(30, 0, -48)]},
	dist200 = {does = "rear", t = 0.6, at = Vector3(55, 0, 0), yaw = -75, cam = [0, 1.5, 200, 66, Vector3(0, 48, 0)], worm = Vector3(-90, 0, -5), man = [Vector3(-40, 0, -5)]},
	dist200_low = {does = "swim", t = 4.0, at = Vector3(40, 0, 0), yaw = -90, cam = [0, 2.5, 200, 55, Vector3(0, 14, 0)], worm = Vector3(-70, 0, 0)},
	dist200_mask = {does = "rear", t = 0.6, at = Vector3(55, 0, 0), yaw = -75, cam = [0, 1.5, 200, 66, Vector3(0, 48, 0)], worm = Vector3(-90, 0, -5), mask = true},
	dist200_far = {does = "rear", t = 0.6, at = Vector3(55, 0, 0), yaw = -75, cam = [0, 1.5, 200, 66, Vector3(0, 48, 0)], worm = Vector3(-90, 0, -5), far = true, mask = true},
	sloughed = {does = "", skin = true, cam = [58, 34, 46, 38, Vector3(0, 0, 0)], man = [Vector3(5.5, 0, -8), Vector3(-4, 0, 9)]},
}
var sky: SkyView; var cam: Camera3D; var figs: Figures; var post: ColorRect; var ink: MeshInstance3D; var ground: MeshInstance3D; var nodes: Array[Node] = []

func model(n: String) -> Node3D:
	var r := Mats.node("serpent/" + n); add_child(r); nodes.append(r); return r
func many(n: String, L: Array) -> void:
	for q: Dictionary in Mats.model(n):
		var mm := Mats.multi(q.mesh, maxi(1, L.size())); mm.custom_aabb = AABB(Vector3(-900, -80, -900), Vector3(1800, 400, 1800)); add_child(mm); nodes.append(mm)
		for i in L.size(): mm.multimesh.set_instance_transform(i, L[i] * q.xf); mm.multimesh.set_instance_custom_data(i, Color(0, 1, fmod(i * 0.618, 1.0), 0))
		mm.multimesh.visible_instance_count = L.size()

func crooked(s: Dictionary) -> void:
	var c := NativeCrooked.new(); var tail := "_far" if s.get("far", false) else ""; var at: Vector3 = s.get("at", Vector3.ZERO); var open := "_open" if s.get("open", false) else ""
	var head := model("head" + tail); head.transform = c.pose(s.does, s.t, Vector2(at.x, at.z), deg_to_rad(s.get("yaw", 0.0)), BIG, s.get("ring", 0.0), 0.0)
	for k in head.get_children():
		if k.name == "jaw": k.basis = c.jaw()
		elif String(k.name).begins_with("lid"): k.basis = c.lid(String(k.name).to_int())
	var body: Array = c.body(); var rings := body.slice(1); many("serpent/neck" + open + tail, [body[0]]); many("serpent/seg" + open + tail, rings); many("serpent/tail" + tail, [c.tail()])
	many("serpent/scar" + tail, [body[4], body[13] * Transform3D(Basis(Vector3.BACK, PI * 0.9), Vector3.ZERO)]); many("serpent/mound" + tail, c.mounds())
	if s.get("breath", false): fire(c.mouth())
## Its breath kindleth coals (Job 41:21): tongues from its mouth, and lines of coals where they fell.
func fire(mouth: Transform3D) -> void:
	var b := model("breath"); b.transform = Transform3D(mouth.basis * Basis.from_scale(Vector3(UNIT * 1.5, UNIT * 1.5, UNIT * 1.3)), mouth.origin)
	var way := -mouth.basis.z; way.y = 0.0; way = way.normalized(); var side := way.cross(Vector3.UP); var from := Vector3(mouth.origin.x, 0, mouth.origin.z) + way * 36.0; var L := []; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for line in [-0.55, -0.08, 0.48]:
		var far := 0.0; var i := 0
		while far < 75.0:
			far += rng.randf_range(2.5, 7.5); i += 1
			var q: Vector3 = from + (way + side * line).normalized() * far + side * (rng.randf_range(-1.5, 1.5) + 3.0 * sin(far * 0.11 + line * 9.0)); L.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(2.5, 8.5) * (1.0 - far / 130.0)), q))
			if i % 4 == 2: lamp(q + Vector3.UP * 3.0, Color("ff8a3a"), 4.0, 18.0)
	many("serpent/coal", L); lamp(mouth.origin + way * 8.0, Color("ffb060"), 6.0, 45.0)
func lamp(at: Vector3, colour: Color, power: float, reach: float) -> void:
	var l := OmniLight3D.new(); l.position = at; l.light_color = colour; l.light_energy = power; l.omni_range = reach; add_child(l); nodes.append(l)
## A serpent of the grass as the game draws it, circling, its head at `spot`.
func grass_serpent(spot: Vector3) -> void:
	var land := NativeTerrain.new(); land.generate(3, 0.0, 0.0, 0.0, PackedFloat32Array()); var worms := NativeWorms.new(); worms.setup(land); var head := Mats.node("serpent_head"); add_child(head); nodes.append(head); var r := 24.0; var x := Transform3D()
	var mid := Vector2(spot.x, spot.z + r)
	for i in 600:
		var a := (i - 599) * (9.0 / 60.0) / r; var p := mid + Vector2(sin(a), -cos(a)) * r; worms.begin(); x = worms.step(1, "circle", i / 60.0, p, atan2(-cos(a), -sin(a)), 1.0, 1.0 / 60.0)
	head.transform = x.translated(Vector3.DOWN * land.height(x.origin.x, x.origin.z))   # that land has dunes and ours is flat: each part is let down by what lies under it; EntView.wings(head, 0.42, 0.04, 2.0); EntView.lids(head, 0.14, 2.0)
	var L := []; for t: Transform3D in worms.rings(): L.append(t.translated(Vector3.DOWN * land.height(t.origin.x, t.origin.z)))
	many("serpent_seg", L)

## The garden round about, so that there is something to measure it by.
func garden(clear: float) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for kind in [["cypress", 70], ["olive", 60], ["pomegranate", 30]]:
		var L := []
		while L.size() < kind[1]:
			var p := Vector3(rng.randf_range(-420, 420), 0, rng.randf_range(-420, 420))
			if Vector2(p.x, p.z).length() > clear and rng.randf() < 0.9: L.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.15)), p))
		for q: Dictionary in Mats.model(kind[0]):
			var mm := Mats.multi(q.mesh, L.size()); add_child(mm); for i in L.size(): mm.multimesh.set_instance_transform(i, L[i] * q.xf)
			mm.multimesh.visible_instance_count = L.size(); nodes.append(mm)

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var want := a.slice(1); if want.is_empty(): want = PackedStringArray(SHOTS.keys())
	figs = Figures.new(); add_child(figs); sky = SkyView.new(); add_child(sky); sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 700.0; cam = Camera3D.new(); add_child(cam); cam.current = true; cam.far = 4000.0
	ground = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(4000, 4000); ground.mesh = pm; var gm: ShaderMaterial = Mats.slot("stem").duplicate(); for k in ["tint", "tint2", "through"]: gm.set_shader_parameter(k, Color("4aa866"))
	gm.set_shader_parameter("rough", 1.0); ground.material_override = gm; add_child(ground)
	var ly := CanvasLayer.new(); ly.layer = 0; add_child(ly); post = ColorRect.new(); var ps := ShaderMaterial.new(); ps.shader = load("res://shaders/post.gdshader"); ps.set_shader_parameter("noise_t", Mats.tex("noise")); post.material = ps; post.set_anchors_preset(Control.PRESET_FULL_RECT); ly.add_child(post)
	var qm := QuadMesh.new(); var im := ShaderMaterial.new(); im.shader = load("res://shaders/ink.gdshader"); im.set_shader_parameter("noise_t", Mats.tex("noise")); im.render_priority = -128; qm.material = im; ink = MeshInstance3D.new(); ink.mesh = qm; ink.extra_cull_margin = 16384.0; ink.position.z = -1.0; cam.add_child(ink)
	for v: String in want:
		var s: Dictionary = SHOTS[v]; for n in nodes: n.free()
		nodes.clear(); var mask: bool = s.get("mask", false)
		if s.does != "": crooked(s)
		if s.get("skin", false): model("sloughed")
		if s.has("worm"): grass_serpent(s.worm)
		if not mask: garden(150.0 if not s.get("skin", false) else 40.0)
		var men := []; for p: Vector3 in s.get("man", []): men.append([figs.nat.spawn(0, 1.0), p])
		ground.visible = not mask; sky.visible = not mask; post.visible = not mask; ink.visible = not mask
		var c: Array = s.cam; var t: Vector3 = c[4]; var y := deg_to_rad(c[0]); var p_ := deg_to_rad(c[1]); cam.fov = c[3]; cam.position = t + Vector3(sin(y) * cos(p_), sin(p_), -cos(y) * cos(p_)) * c[2]; cam.look_at(t); sky.clock = s.get("clock", 0.40)
		if mask:
			var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("f4ecdf"); cam.environment = e; for n in nodes: blacken(n)
		else: cam.environment = null
		for k in 16:   # the light and the eye need a while after a change of the hour
			for f in men: var face := atan2(f[1].x, f[1].z); figs.nat.put(f[0], f[1], face, face, 0, 0.0, 0.0, 1, 0.0, 0.0)
			figs.update(0.05, cam.position); sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; sky.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; sky._last = -1.0; sky.update(); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_window().get_texture().get_image().save_png("%s%s.png" % [out, v]); print("LOOK ", v); for f in men: figs.nat.release(f[0])
	get_tree().quit()
## The outline alone, in plum.
func blacken(n: Node) -> void:
	var flat := StandardMaterial3D.new(); flat.albedo_color = Color("3a2349"); flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for g in ([n] if n is GeometryInstance3D else n.find_children("*", "GeometryInstance3D", true, false)): (g as GeometryInstance3D).material_override = flat
