extends Node3D
## The manna works as they stand: the body with what a house lays over it, on rock at the edge of a field, a soldier beside a vat.
## tools/diggings.sh OUT_PREFIX [view ...]. Without a view all of them. FAR=1: what stands for them in the distance.
const COLORS := 4
## name: [which stand side by side (0 to 3 a house, 4 broken, 5 the body alone), metres apart, camera, looks at, angle]. Metres, the field lies to -z
const VIEWS := {
	four = [[0, 1, 2, 3], 19.0, [0.0, 14.0, -62.0], [0.0, 3.0, 0.0], 42.0],
	far = [[0, 1, 2, 3], 24.0, [-22.0, 2.2, -84.0], [0.0, 4.0, 0.0], 50.0],
	side = [[0, 1, 2, 3], 21.0, [-62.0, 9.0, -30.0], [0.0, 2.0, 0.0], 46.0],
	n0 = [[0], 0.0, [-10.5, 5.5, -15.0], [0.0, 3.4, 0.0], 52.0],
	n1 = [[1], 0.0, [-10.5, 5.5, -16.0], [0.0, 4.6, 0.0], 56.0],
	n2 = [[2], 0.0, [-10.5, 5.5, -15.0], [0.0, 3.0, 0.0], 52.0],
	n3 = [[3], 0.0, [-10.5, 5.5, -15.0], [0.0, 3.0, 0.0], 52.0],
	eye = [[0], 0.0, [8.6, 1.75, -6.4], [1.5, 2.4, 1.0], 68.0],
	eye1 = [[1], 0.0, [-8.6, 1.75, -7.4], [0.0, 3.0, 1.0], 68.0],
	eye3 = [[3], 0.0, [-8.6, 1.75, -6.4], [-1.0, 2.6, 1.0], 68.0],
	back = [[2], 0.0, [9.0, 7.0, 14.0], [0.0, 2.0, 0.0], 55.0],
	bare = [[5], 0.0, [-11.0, 7.0, -13.0], [0.0, 2.2, 0.0], 52.0],
	above = [[5], 0.0, [0.0, 22.0, -9.0], [0.0, 0.0, 0.0], 50.0],
	wheel = [[5], 0.0, [-19.0, 3.5, -1.0], [0.0, 3.0, -0.5], 40.0],
	broken = [[4], 0.0, [-9.0, 7.0, -13.0], [0.0, 0.6, 0.0], 55.0],
	brokeneye = [[4], 0.0, [-7.0, 1.75, -10.0], [0.0, 1.2, 0.0], 68.0],
	brokenfar = [[2, 4], 22.0, [0.0, 9.0, -62.0], [0.0, 2.0, 0.0], 36.0],
}
func _house(node: Node3D, i: int) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			if Mats.kind(mi.mesh.surface_get_material(s)) == "house":
				var h: ShaderMaterial = mi.mesh.surface_get_material(s).duplicate(); h.set_shader_parameter("tint", Data.HOUSES[i].color); mi.set_surface_override_material(s, h)
func _stand(at: Vector3, which: int, far: String) -> Node3D:
	var r := Node3D.new(); r.position = at; add_child(r)
	var names := ["works_broken"] if which == 4 else ["works" + far] if which == 5 else ["works" + far, "works_%d%s" % [which, far]]
	for n: String in names:
		var m := Mats.node("diggings/" + n); r.add_child(m); _house(m, which % 4)
	var g := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = Vector3(17.0, 1.0, 11.4); g.mesh = box; g.material_override = Mats.slot("rock"); g.position = Vector3(0, -0.53, 0.7); r.add_child(g)
	return r
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var far := "_far" if OS.get_environment("FAR") != "" else ""
	var sky := SkyView.new(); add_child(sky); sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 140.0; var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.far = 3000.0
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); g.mesh = pm; var m: ShaderMaterial = Mats.slot("stem").duplicate(); for k in ["tint", "tint2", "through"]: m.set_shader_parameter(k, Color("7fbe5a"))
	m.set_shader_parameter("rough", 1.0); g.material_override = m; g.position.y = -0.12; add_child(g); var figs := Figures.new(); add_child(figs)
	var ly := CanvasLayer.new(); ly.layer = 0; add_child(ly); var post := ColorRect.new(); var ps := ShaderMaterial.new(); ps.shader = load("res://shaders/post.gdshader"); ps.set_shader_parameter("noise_t", Mats.tex("noise")); post.material = ps; post.set_anchors_preset(Control.PRESET_FULL_RECT); ly.add_child(post)
	var qm := QuadMesh.new(); var im := ShaderMaterial.new(); im.shader = load("res://shaders/ink.gdshader"); im.set_shader_parameter("noise_t", Mats.tex("noise")); im.render_priority = -128; qm.material = im; var ink := MeshInstance3D.new(); ink.mesh = qm; ink.extra_cull_margin = 16384.0; ink.position.z = -1.0; cam.add_child(ink)
	@warning_ignore("incompatible_ternary")
	for v: String in a.slice(1) if a.size() > 1 else VIEWS.keys():
		var q: Array = VIEWS[v]; var stood := []; var F := []; var n: int = q[0].size()
		for i in n:
			var at := Vector3(((n - 1) * 0.5 - i) * q[1], 0, 0); stood.append(_stand(at, q[0][i], far))
			F.append([figs.nat.spawn(1, 1.0), at + Vector3(4.6, 0, -2.1), 0.0])   # in front of a vat
		cam.fov = q[4]; cam.position = Vector3(q[2][0], q[2][1], q[2][2]); cam.look_at(Vector3(q[3][0], q[3][1], q[3][2])); sky.clock = 0.4
		for k in 6:
			for f in F: figs.nat.put(f[0], f[1], f[2], f[2], Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
			figs.update(0.05, cam.position); sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; sky.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; sky._last = -1.0; sky.update(); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_window().get_texture().get_image().save_png("%s%s.png" % [out, v]); print("LOOK ", v)
		for s: Node3D in stood: s.queue_free()
		for f in F: figs.nat.put(f[0], Vector3(0, -50, 0), 0, 0, Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
	get_tree().quit()
