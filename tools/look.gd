extends Node
## Models under the game's own light, side by side: tools/look.sh OUT.png name[:yaw[:pitch[:zoom[:pose]]]] ...  pose of a flying crane: hold, open, tuck, wide
func _ready() -> void:
	var root := get_window()
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var names := a.slice(1); var n := names.size(); var cols := ceili(sqrt(n)); var rows := ceili(float(n) / cols); var cell := Vector2i(root.size.x / cols, root.size.y / rows)
	for k in ["storm"]: RenderingServer.global_shader_parameter_set(k, 0.0)
	for i in n:
		var q: PackedStringArray = names[i].split(":"); var vp := SubViewport.new(); vp.own_world_3d = true; vp.size = cell; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
		var sky := SkyView.new(); vp.add_child(sky); sky.clock = 0.36; sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 120.0; sky.update(); sky.env.ssao_enabled = true
		var m := Mats.node(q[0]); vp.add_child(m); if q.size() > 4: var t: Array = {hold = [1.0, 1.0, 1.0, 0.0], open = [1.0, 0.0, 0.5, 0.0], tuck = [0.0, 0.0, 0.0, -0.3], wide = [1.0, 1.0, 1.0, 0.0]}[q[4]]; Lifter.pose(m, Lifter.hold(24.0, 14.5, 9.0, -13.0, 17.0, [Vector3(9.0, 12.5, 1.4), Vector3(9.0, 12.5, 13.6)]) if q[4] == "wide" else Lifter.HOLD.leviathan if q[0] == "airlifter" else Lifter.HOLD.harvester, t[0], t[1], t[2], t[3], 0.4)
		var box := AABB(); var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false): var b := mi.global_transform * mi.get_aabb(); box = b if first else box.merge(b); first = false
		var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); g.mesh = pm; var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.70, 0.545, 0.395); sm.roughness = 1.0; g.material_override = sm; g.position.y = minf(0.0, box.position.y) if box.position.y > -1.5 else 0.0; vp.add_child(g)
		var c := Camera3D.new(); vp.add_child(c); c.fov = 32.0; var yaw := deg_to_rad(float(q[1]) if q.size() > 1 else 35.0); var pit := deg_to_rad(float(q[2]) if q.size() > 2 else 12.0); var z := float(q[3]) if q.size() > 3 else 1.0
		if box.position.y < -1.5: g.visible = false
		var mid := box.get_center(); var r := box.size.length() * 1.15 / z; c.position = mid + Vector3(sin(yaw) * cos(pit), sin(pit), -cos(yaw) * cos(pit)) * r; c.look_at(mid); c.current = true
		var t := TextureRect.new(); t.texture = vp.get_texture(); t.position = Vector2(cell.x * (i % cols), cell.y * (i / cols)); t.size = cell; add_child(t)
	for i in 8: await get_tree().process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(out); print("LOOK ", out); get_tree().quit()
