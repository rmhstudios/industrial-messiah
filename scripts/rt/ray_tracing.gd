class_name RayTracing
extends Node
## Mirrors the scene for hardware rays and drives RTEffect. Costs nothing while the setting is off.
## Main thread: collects meshes once, instance transforms every frame. Render thread: everything on the GPU.

const NEAR_BUILD := 260.0; const NEAR_BELT := 70.0; const NEAR_ROCK := 200.0; const MAX := 4000
var w: World; var fx: RTEffect; var comp: Compositor; var ids := {}; var stat: Array = []; var _key := []; var on := false
func _ready() -> void: process_priority = 100; Settings.changed.connect(_opts); _opts()
func _opts() -> void:
	on = Settings.v.rt > 0 and RT.supported(); if on and fx == null: _build()
	if w.player.cam: w.player.cam.compositor = comp if on else null
	if fx: fx.level = Settings.v.rt; fx.reset = true
func _exit_tree() -> void: if fx: RenderingServer.call_on_render_thread(fx.release)

func _build() -> void:
	fx = RTEffect.new(); comp = Compositor.new(); comp.compositor_effects = [fx]; var t: Array = w.terrain.nat.rt_mesh(2); var sand := Color("c9a57a").srgb_to_linear(); var rock := Color("7a5c44").srgb_to_linear()
	fx.add_mesh("terrain", [[t[0], t[1], t[2], sand, 1.0, Color.BLACK, 0.0, 1]]); fx.mats.append([rock, 1.0, Color.BLACK, 0.0, 1, 0, 0]); fx.add_mesh("person", [_person()])
	for f in ResourceLoader.list_directory("res://assets/models"):
		var n := f.get_basename(); if not f.ends_with(".glb") or n in ["worker", "trooper", "champion"]: continue
		var parts := Mats.model(n)
		for p in parts:
			var geo := []; for i in p.mesh.get_surface_count():
				var a: Array = p.mesh.surface_get_arrays(i); var m: ShaderMaterial = p.mesh.surface_get_material(i); var gl = m.get_shader_parameter("glow"); var e: Color = (gl * float(m.get_shader_parameter("glow_power"))) if gl is Color else Color.BLACK
				geo.append([a[Mesh.ARRAY_VERTEX].to_byte_array(), a[Mesh.ARRAY_NORMAL].to_byte_array(), a[Mesh.ARRAY_INDEX].to_byte_array(), (m.get_shader_parameter("tint") as Color).srgb_to_linear() * 1.25, m.get_shader_parameter("rough"), e, m.get_shader_parameter("metallic"), 0])
			fx.add_mesh(n + "/" + p.name, geo)
func _person() -> Array:
	var st := SurfaceTool.new(); for b in [[Vector3(0, 1.62, 0), Vector3(0.24, 0.30, 0.26)], [Vector3(0, 1.18, 0), Vector3(0.44, 0.62, 0.28)], [Vector3(-0.12, 0.44, 0), Vector3(0.18, 0.88, 0.2)], [Vector3(0.12, 0.44, 0), Vector3(0.18, 0.88, 0.2)], [Vector3(-0.31, 1.1, 0), Vector3(0.12, 0.66, 0.14)], [Vector3(0.31, 1.1, 0), Vector3(0.12, 0.66, 0.14)], [Vector3(0, 0.95, 0.16), Vector3(0.52, 1.1, 0.05)]]: var q := BoxMesh.new(); q.size = b[1]; st.append_from(q, 0, Transform3D(Basis(), b[0]))
	var a := st.commit_to_arrays(); return [a[0].to_byte_array(), a[1].to_byte_array(), a[Mesh.ARRAY_INDEX].to_byte_array(), Color("4a3c30").srgb_to_linear(), 0.9, Color.BLACK, 0.0, 0]

func _process(_d: float) -> void:
	if not on: return
	var c := w.cam_pos(); var key := [w.fac.nat.version, Vector3i(c / 24.0)]; if key != _key: _key = key; _statics(c)
	var dyn: Array = []
	for e in w.ents.view.values():
		if e.get("node"): _node(dyn, e.node.name if fx.first.has(String(e.kind)) else {harvester = "harvester", thopter = "thopter", worm = "worm_head"}[e.kind], e.node)
		if e.get("lift"): _node(dyn, "carryall", e.lift)
		if not e.get("node") and e.pos.distance_to(Vector2(c.x, c.z)) < 120.0: dyn.append(["person/", Transform3D(Basis(Vector3.UP, e.yaw).scaled(Vector3.ONE * (1.18 if e.sub == "champion" else 1.0)), Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y), e.pos.y))])
	for x in w.ents.worm_xf: if x.origin.distance_to(c) < 500.0: for p in Mats.model("worm_seg"): dyn.append(["worm_seg/" + p.name, x * p.xf])
	for p in w.ents.people.values(): if p.has("at") and p.at.distance_to(c) < 120.0: dyn.append(["person/", Transform3D(Basis(Vector3.UP, p.yaw), p.at)])
	var cm := get_viewport().get_camera_3d(); fx.near_far = Vector2(cm.near, cm.far); fx.submit(stat, dyn, w.sky)
func _node(out: Array, model: String, n: Node3D) -> void:
	for p in Mats.model(model): var k: Node3D = n.get_node_or_null(NodePath(p.name)); if k: out.append([model + "/" + p.name, k.global_transform])
func _statics(c: Vector3) -> void:
	stat = [["terrain", Transform3D.IDENTITY]]; var c2 := Vector2(c.x, c.z)
	for b: Factory.B in w.fac.all.values():
		if stat.size() > MAX - 400: break
		var d := b.center().distance_to(c2); if d > (NEAR_BELT if b.kind == "belt" else NEAR_BUILD): continue
		var n := w.builds.shape(b); var x := w.builds.transform_of(b); for p in Mats.model(n): stat.append([n + "/" + p.name, x * p.xf])
	for s in w.statics: if stat.size() < MAX - 200 and s[1].origin.distance_to(c) < (NEAR_ROCK if String(s[0]).begins_with("rock") else 400.0): for p in Mats.model(s[0]): stat.append([s[0] + "/" + p.name, s[1] * p.xf])
	fx.static_dirty = true
