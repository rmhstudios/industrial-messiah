extends Node
## See tools/levels.sh.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var names := (a[1] if a.size() > 1 else "olive,cypress,pomegranate").split(","); var dists := Array((a[2] if a.size() > 2 else "40,60,90,140,240,400").split(",")).map(func(q): return float(q)); var near := OS.get_environment("REACH")
	RenderingServer.global_shader_parameter_set("reach", float(near) if near else 1.0); RenderingServer.global_shader_parameter_set("storm", 0.0); var root := get_window(); var cell := Vector2(root.size) / Vector2(dists.size(), names.size() * 2); var views := []
	for j in names.size():
		var n := names[j]; var plain := ResourceLoader.exists("res://assets/models/%s_far.glb" % n); var box := AABB(); for q: Dictionary in Mats.model(n): box = box.merge(q.xf * (q.mesh as Mesh).get_aabb()) if box.has_volume() else q.xf * (q.mesh as Mesh).get_aabb()
		var t0 := Time.get_ticks_msec(); var steps: Array = [] if plain else Levels.of(n); if not plain: print("LEVELS %s made in %d ms: %s thousand triangles" % [n, Time.get_ticks_msec() - t0, steps.map(func(m): return _count(m) / 1000.0)])
		for i in dists.size():
			var d: float = dists[i]; var see := maxf(box.size.y, box.size.x) * 1.2; var px := clampi(roundi(see * 899.0 / d), 8, 700)
			for k in 2:
				var vp := SubViewport.new(); vp.own_world_3d = true; vp.size = Vector2i(roundi(px * cell.x / cell.y), px); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; add_child(vp); var sky := SkyView.new(); vp.add_child(sky); sky.clock = 0.36; sky.update()
				var step := int(plain and k); if k: for s: int in steps.size(): if d >= Levels.from(Levels.KINDS[n], s) * Levels.KINDS[n].near * (float(near) if near else 1.0): step = s
				var m: MultiMeshInstance3D; if plain: vp.add_child(Mats.node(n + ("_far" if k else "")))
				else: m = Mats.multi(steps[step], 1, false); m.multimesh.set_instance_transform(0, Transform3D()); m.multimesh.visible_instance_count = 1; m.set_instance_shader_parameter("whole", Levels.whole(n, 1.0 if k else 1e5)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; vp.add_child(m)
				var c := Camera3D.new(); vp.add_child(c); c.fov = rad_to_deg(2.0 * atan(see * 0.5 / d)); c.far = 3000.0; c.look_at_from_position(box.get_center() + Vector3(0.5, 0.08, -0.85).normalized() * d, box.get_center()); c.current = true
				var t := TextureRect.new(); t.texture = vp.get_texture(); t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; t.position = cell * Vector2(i, j * 2 + k); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.set_deferred("size", cell); add_child(t); views.append([n, d, vp, step])
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0])
	for i in range(0, views.size(), 2):
		var x: Image = views[i][2].get_texture().get_image(); var y: Image = views[i + 1][2].get_texture().get_image(); var tone := [Color(0, 0, 0), Color(0, 0, 0)]; var off := 0.0; var n := x.get_width() * x.get_height()
		@warning_ignore("integer_division")
		for p in n: var q := Vector2i(p % x.get_width(), p / x.get_width()); var u := x.get_pixelv(q); var v := y.get_pixelv(q); tone[0] += u; tone[1] += v; off += absf(u.get_luminance() - v.get_luminance())
		print("LEVELS %s %d m: step %d, tone %s, %s, off by %.3f" % [views[i][0], views[i][1], views[i + 1][3], (tone[0] / n).to_html(false), (tone[1] / n).to_html(false), off / n])
	get_tree().quit()
static func _count(m: ArrayMesh) -> int:
	@warning_ignore("integer_division")
	var t := 0; for i in m.get_surface_count(): t += m.surface_get_array_index_len(i) / 3
	return t
