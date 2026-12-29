extends SceneTree
## One action as a film strip, so a blow can be judged drawing by drawing: tools/strip.sh OUT.png ACT WHO [first moment] [step].
## Two rows: from the side it goes to, and from the front quarter. Whoever sneaks: from behind, at 240 pictures a second. Each figure is the same one, a step further on.
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	if OS.get_cmdline_user_args()[2].begins_with("eyes"): _eyes(); return
	if OS.get_cmdline_user_args()[2] == "hand": _hand(); return
	var a := OS.get_cmdline_user_args(); var act: int = {idle = 0, walk = 1, run = 2, sneak = 3, light = 4, heavy = 5, block = 6, dodge = 7, mine = 8, stagger = 9, wind = 10, dead = 11, kneel = 15, aim = 16, carry = 19, carried = 20, tumble = 21, float = 22, smite = 23, sit = 14, pound = 24, swim = 26}[a[1]]; var who := a[2].get_slice(":", 0); var tool := int(a[2].get_slice(":", 1)) if ":" in a[2] else (2 if who == "gunner" else (6 if act == 23 else 0 if act > 18 else 1)); var t0 := float(a[3]) if a.size() > 3 else 0.0; var step := float(a[4]) if a.size() > 4 else 0.04; var near: bool = a.size() > 5
	root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X; root.use_taa = false; var n := 6; var F = load("res://scripts/client/figures.gd"); var figs = F.new(); root.add_child(figs); var ids := []; var m: int = F.KIND.get(who, 0)
	for i in n * 2: ids.append(figs.nat.spawn(m, 1.0))
	if a[1] == "light" and a.size() > 6: for i in ids: figs.nat.restart(i)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("efe6dc"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); sun.light_energy = 1.4; root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; var gap := 1.05 if near else 1.6; cam.size = gap * n * 9.0 / 16.0; root.add_child(cam); cam.look_at_from_position(Vector3(gap * (n - 1) * 0.5, cam.size * 0.5 - 0.25, 20), Vector3(gap * (n - 1) * 0.5, cam.size * 0.5 - 0.25, 0)); cam.make_current()
	var dt := 1.0 / (240.0 if act == 3 else 120.0); var last := 1.0 + t0 + step * n; var steps := int(last / dt)
	for k in steps:
		var now := (k + 1) * dt
		for i in n * 2:
			var row := i / n; var c := i % n; var begin := last - (t0 + step * c); var on := now >= begin; var p := Vector3(c * gap, cam.size * 0.5 * (1 - row), 0); var yaw := -PI * 0.5 if row == 0 else 0.0 if act == 3 else PI - 0.6; var sp := 0.0
			if act == 19: sp = 1.6
			if act == 26 and a.size() < 7: p += Vector3(-sin(yaw), 0, -cos(yaw)) * 2.6 * (now - last)   # with a seventh word it treads water
			if act <= 3 and act > 0:   # the ground under the feet moves the legs, so it runs up to its place, each one a step longer than the last
				var way := maxf(0.0, now - step * (n - 1 - c)) - (last - step * (n - 1 - c)); sp = [1.6, 7.5, 2.1][act - 1]; p += Vector3(-sin(yaw), 0, -cos(yaw)) * sp * way; if now < step * (n - 1 - c): sp = 0.0
			figs.nat.put(ids[i], p, yaw, yaw, act if act == 3 or on and act > 2 else 0, sp, 0.0, tool, 0.0 if m == 0 else 1.0, 0.0)
		figs.update(dt, Vector3(gap * 4, 3, 5))
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0]); print("STRIP ok"); quit()
## The same blow through the eyes of whoever strikes it, with a knight in reach: tools/strip.sh OUT.png heavy eyes[:tool] [first] [step]
func _eyes() -> void:
	var a := OS.get_cmdline_user_args(); var act: int = {idle = 0, light = 4, heavy = 5, block = 6, wind = 10, smite = 23}[a[1]]; var tool := int(a[2].get_slice(":", 1)) if ":" in a[2] else (6 if act == 23 else 1); var t0 := float(a[3]) if a.size() > 3 else 0.0; var step := float(a[4]) if a.size() > 4 else 0.04; root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X
	var figs = load("res://scripts/client/figures.gd").new(); root.add_child(figs); var me: int = figs.nat.spawn(0, 1.0); var foe: int = figs.nat.spawn(1, 1.0)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("cfe4f2"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); sun.light_energy = 1.4; root.add_child(sun); var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(60, 60); root.add_child(fl)
	var cam := Camera3D.new(); cam.fov = 70; cam.near = 0.035; root.add_child(cam); cam.make_current(); var out := Image.create_empty(1600, 1200, false, Image.FORMAT_RGB8); var dt := 1.0 / 120.0; var t := -1.0; var i := 0; if a.size() > 5: figs.nat.restart(me)
	while i < 12:
		figs.nat.eyes(me, true, 0.0, -0.06); figs.nat.put(me, Vector3.ZERO, 0.0, 0.0, act if t >= 0.0 else 0, 0.0, -0.06, tool, 0.0, 0.0); figs.nat.put(foe, Vector3(0.1, 0, -2.1), PI, PI, 0, 0.0, 0.0, 1, 1.0, 0.0); figs.update(dt, Vector3(0, 1.6, 0)); t += dt
		if t >= t0 + step * i:
			cam.look_at_from_position(figs.nat.neck(me) + Vector3(0, 0.125, -0.13), figs.nat.neck(me) + Vector3(0, 0.125 - 0.06, -1.13)); await process_frame; await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(533, 300, Image.INTERPOLATE_BILINEAR); out.blit_rect(im, Rect2i(0, 0, 533, 300), Vector2i(i % 3 * 533, i / 3 * 300)); i += 1
	out.save_png(a[0]); print("STRIP ok"); quit()
## The fist and what it holds, from six sides: tools/strip.sh OUT.png guard|raised|heavy hand [worker|raider]
func _hand() -> void:
	var a := OS.get_cmdline_user_args(); var act: int = {idle = 0, heavy = 5, block = 6, wind = 10, mine = 8, smite = 23}[a[1]]; root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X
	var figs = load("res://scripts/client/figures.gd").new(); root.add_child(figs); var me: int = figs.nat.spawn(0, 1.0); var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("cfe4f2"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); sun.light_energy = 1.4; root.add_child(sun); var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 0.42; cam.near = 0.01; root.add_child(cam); cam.make_current(); var out := Image.create_empty(1599, 600, false, Image.FORMAT_RGB8)
	for k in 180: figs.nat.put(me, Vector3.ZERO, 0.0, 0.0, act if k > 60 else 0, 0.0, 0.0, int(a[3]) if a.size() > 3 else 1, 0.0, 0.0); figs.update(1.0 / 120.0, Vector3(0, 1.6, 0))
	var h: Transform3D = figs.nat.hand(me); var b := h.basis.orthonormalized(); var i := 0
	for d: Vector3 in [b.x, -b.x, b.y, -b.y, -b.z, b.z]:
		cam.look_at_from_position(h.origin + d * 0.5, h.origin, b.y if absf(d.dot(b.y)) < 0.5 else b.z); await process_frame; await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(533, 300, Image.INTERPOLATE_BILINEAR); out.blit_rect(im, Rect2i(0, 0, 533, 300), Vector2i(i % 3 * 533, i / 3 * 300)); i += 1
	out.save_png(a[0]); print("STRIP ok"); quit()
