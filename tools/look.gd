extends Node
## Models under the game's own light, side by side: tools/look.sh OUT.png name[:yaw[:pitch[:zoom[:pose[:height]]]]] ...  height 0 to 1: what to look at. pose of the wheel of eyes: fly, turn (a stroke later), dive. Of the two birds also up, land, stand. Of a flying crane: hold, open, tuck, wide
## @slot shows a material on a wall, a ball and a drum instead. cliff and sand, which only the ground wears, count as slots here.
## Of a beast: stand, graze, walk, run, lie, fly, and with a number from 0 to 99 after it how far the step has gone, as in walk25.
static func _pose(m: Node3D, q: PackedStringArray) -> void:
	if q[0].begins_with("beast_"):
		var how := q[4].rstrip("0123456789"); var at := q[4].trim_prefix(how).to_float() / 100.0; var c: Array = {stand = [0.0, 0.0, 0.0], graze = [0.0, 1.0, 0.0], walk = [0.5, 0.0, 0.0], run = [1.0, 0.0, 0.0], lie = [0.0, 0.0, 1.0], fly = [0.0, 0.0, 2.0]}[how]
		var one: MeshInstance3D = m.get_child(0); var mm := Mats.multi(one.mesh, 1); mm.multimesh.set_instance_transform(0, Transform3D()); mm.multimesh.set_instance_custom_data(0, Color(floorf(at * 64.0) + minf(at, 0.99), c[0], c[1], c[2])); mm.multimesh.visible_instance_count = 1; one.add_sibling(mm); one.transparency = 1.0; one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return
	if q[0] in Flyer.BIRDS: var b: Array = {fly = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], up = [1.0, 0.2, 0.0, 0.0, 0.0, 0.0], turn = [1.0, 3.3, 0.0, 0.0, 0.0, 0.0], dive = [0.0, 0.0, 1.0, 0.0, 0.0, 0.0], land = [0.3, 0.0, 0.0, 1.0, 0.0, 1.0], stand = [0.0, 0.0, 0.0, 0.0, 1.0, 1.0]}[q[4]]; Flyer.wings(m, b[0], b[1], b[2], b[3], b[4], b[5], Vector2.ZERO); return
	if q[0] == "thopter": Flyer.pose(m, 1.0, {fly = 0.6, turn = 3.4, dive = 1.0}[q[4]], float(q[4] == "dive"), 1.0, 1.0); return
	var t: Array = {hold = [1.0, 1.0, 1.0, 0.0], open = [1.0, 0.0, 0.5, 0.0], tuck = [0.0, 0.0, 0.0, -0.3], wide = [1.0, 1.0, 1.0, 0.0]}[q[4]]; Lifter.pose(m, Lifter.hold(24.0, 14.5, 9.0, -13.0, 17.0, [Vector3(9.0, 12.5, 1.4), Vector3(9.0, 12.5, 13.6)]) if q[4] == "wide" else Lifter.HOLD.leviathan if q[0] == "airlifter" else Lifter.HOLD.harvester, t[0], t[1], t[2], t[3], 0.4)
static func swatch(n: String) -> Node3D:
	var r := Node3D.new(); var s: ShaderMaterial = Mats.slot({cliff = "rock", sand = "spice", noise = "white", metal = "hull", rust = "steel", hide = "worm"}.get(n, n)); s = s.duplicate(); s.set_shader_parameter("settle", 0.0)
	if n == "cliff": s.set_shader_parameter("det", Mats.tex("cliff")); s.set_shader_parameter("det_n", Mats.tex("cliff_n")); s.set_shader_parameter("tint", Color("a07a58"))
	elif n == "sand": s.set_shader_parameter("tint", Color("c9a67e"))
	elif n == "noise": s.set_shader_parameter("det", Mats.tex("noise")); s.set_shader_parameter("bump", 0.0); s.set_shader_parameter("detail", 1.0)
	var w := BoxMesh.new(); w.size = Vector3(2.4, 2.0, 0.4); var b := SphereMesh.new(); b.radius = 0.55; b.height = 1.1; var d := CylinderMesh.new(); d.top_radius = 0.42; d.bottom_radius = 0.42; d.height = 1.2
	for q in [[w, Vector3(0, 1.0, 0.5)], [b, Vector3(0.62, 0.55, 1.35)], [d, Vector3(-0.66, 0.6, 1.25)]]:   # vertex colours: open sky, no wear, no hollow
		var a: Array = q[0].get_mesh_arrays(); var c := PackedColorArray(); c.resize(a[Mesh.ARRAY_VERTEX].size()); c.fill(Color(1, 0, 0, 1)); a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TANGENT] = null
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var m := MeshInstance3D.new(); m.mesh = am; m.material_override = s; m.position = q[1]; r.add_child(m)
	return r
func _ready() -> void:
	var root := get_window()
	@warning_ignore("integer_division")
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var names := a.slice(1); var n := names.size(); var cols := ceili(sqrt(n)); var rows := ceili(float(n) / cols); var cell := Vector2i(root.size.x / cols, root.size.y / rows)
	for k in ["storm"]: RenderingServer.global_shader_parameter_set(k, 0.0)
	for i in n:
		var q: PackedStringArray = names[i].split(":"); var vp := SubViewport.new(); vp.own_world_3d = true; vp.size = cell; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
		var sky := SkyView.new(); vp.add_child(sky); sky.clock = 0.36; sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 120.0; sky.update(); sky.env.ssao_enabled = true
		var m := swatch(q[0].substr(1)) if q[0].begins_with("@") else Mats.node(q[0]); vp.add_child(m); if q.size() > 4 and q[4] != "-": _pose(m, q)
		var box := AABB(); var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false): var b := mi.global_transform * mi.get_aabb(); box = b if first else box.merge(b); first = false
		var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); g.mesh = pm; var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.70, 0.545, 0.395); sm.roughness = 1.0; g.material_override = sm; g.position.y = minf(0.0, box.position.y) if box.position.y > -1.5 else 0.0; vp.add_child(g)
		var c := Camera3D.new(); vp.add_child(c); c.fov = 32.0; var yaw := deg_to_rad(float(q[1]) if q.size() > 1 else 35.0); var pit := deg_to_rad(float(q[2]) if q.size() > 2 else 12.0); var z := float(q[3]) if q.size() > 3 else 1.0
		if box.position.y < -1.5: g.visible = false
		var mid := box.get_center(); if q.size() > 5: mid.y = box.position.y + box.size.y * float(q[5])
		var r := box.size.length() * 1.15 / z; c.position = mid + Vector3(sin(yaw) * cos(pit), sin(pit), -cos(yaw) * cos(pit)) * r; c.look_at(mid); c.current = true
		@warning_ignore("integer_division")
		var t := TextureRect.new(); t.texture = vp.get_texture(); t.position = Vector2(cell.x * (i % cols), cell.y * (i / cols)); t.size = cell; add_child(t)
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(out); print("LOOK ", out); get_tree().quit()
