extends SceneTree
## Pilgrims in a row, to judge what they can wear: tools/looks.sh OUT.png KIND [close] [MODEL]. MODEL: something on their heads, see Crowns: horns. KIND: linen (see Figures.wrap) icons (assets/ui/likeness.png) hair beard robe crown light trim skin hairc face any
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame; var a := OS.get_cmdline_user_args(); var F = load("res://scripts/client/figures.gd"); var L = load("res://scripts/look.gd"); var figs = F.new(); root.add_child(figs); root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X; root.use_taa = false
	if a[1] == "icons": await _icons(a[0], figs, L); quit(); return
	var all := []; var base: PackedByteArray = L.plain(); var kind := a[1]; var at := {hair = L.HAIR, beard = L.BEARD, robe = L.ROBE, crown = L.CROWN, light = L.LIGHT, trim = L.TRIM, skin = L.SKIN, hairc = L.HAIRC}
	if kind == "linen":
		for i in 10: all.append(L.any(i + 1))
	elif kind == "any":
		for i in 12: all.append(L.any(i + 1))
	elif kind == "face":
		for i in range(L.WIDE, L.SIZE): for v in [0, 20]: var b := base.duplicate(); b[i] = v; b[L.BEARD] = 6 if i < L.BROW else 1; b[L.HAIR] = 1 if i >= L.VOLUME else 5; all.append(b)
	else:
		for v in L.span(at[kind]):
			var b := base.duplicate(); b[at[kind]] = v; if kind == "hair": b[L.BEARD] = 6
			if kind == "crown": b[L.BANDC] = 4
			if kind == "trim": b[L.ROBE] = 1
			all.append(b)
	var close := a.size() > 2; var n: int = all.size(); var cols := mini(n, 12 if close else 10) if kind != "face" else 10; var rows := ceili(n / float(cols)); if kind != "any" and kind != "face" and rows == 1 and not close: rows = 2
	var gap := 0.62 if close else 1.1; var high := 0.66 if close else 2.15; root.size = Vector2i(1920, int(1920 * high * rows / (gap * cols))); var ids := []
	for i in cols * rows: var id: int = figs.nat.spawn(0, 1.0); ids.append(id); figs.wear(id, all[i % n] if n > cols or i % cols < n else base, i); if kind == "linen": figs.wrap(i, true)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("cfe4f2"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("dfe0ff"); env.environment.ambient_light_energy = 0.75; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.light_energy = 1.3; sun.shadow_enabled = true; root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = high * rows; root.add_child(cam); var mid := Vector3(gap * (cols - 1) * 0.5, high * rows * 0.5, 0); cam.look_at_from_position(mid + Vector3(0, 0, 20), mid); cam.make_current()
	var top: Array = []; if a.size() > 3: for i in ids.size(): var h: Node3D = load("res://scripts/client/mats.gd").node(a[3]); root.add_child(h); top.append(h)
	for k in 400:
		@warning_ignore("integer_division")
		for i in ids.size(): var row := i / cols; figs.nat.put(ids[i], Vector3((i % cols) * gap, high * (rows - 1 - row) + (-1.38 if close else 0.10), 0), (PI + 0.45) if row % 2 == 0 or kind in ["any", "face"] else 0.5, (PI + 0.45) if row % 2 == 0 or kind in ["any", "face"] else 0.5, 0, 0.0, 0.0, 0, 0.0, 0.0)
		figs.update(1.0 / 60.0, Vector3(gap * cols * 0.5, 1, 3)); for i in top.size(): top[i].transform = load("res://scripts/client/crowns.gd").seat(figs, ids[i], figs.look_of(ids[i]))
		if k > 30 and figs.dressed(): break
		if not figs.dressed(): await process_frame
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0]); print("LOOKS ok ", n); quit()

## Every choice as a small picture on nothing, all in one file, see Look.picture.
func _icons(out: String, figs, L) -> void:
	var S: int = L.CELL * 2; var sv := SubViewport.new(); sv.size = Vector2i(S, S); sv.transparent_bg = true; sv.own_world_3d = false; sv.msaa_3d = Viewport.MSAA_4X; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(sv); root.size = Vector2i(64, 64); root.disable_3d = true
	var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("e6e2ff"); env.ambient_light_energy = 0.85
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.light_energy = 1.25; root.add_child(sun); var cam := Camera3D.new(); cam.environment = env; cam.projection = Camera3D.PROJECTION_ORTHOGONAL; sv.add_child(cam); cam.make_current()
	# middle of the picture above the ground, how much of it is seen, turned by
	var frame := {L.HAIR: [1.52, 0.74, -0.5], L.BEARD: [1.55, 0.40, -0.35], L.ROBE: [0.86, 1.62, 0.35], L.CROWN: [1.68, 0.46, -0.4], L.LIGHT: [1.70, 0.92, -0.25], L.CLOAK: [0.92, 1.80, 2.5], L.TRIM: [0.17, 0.30, 0.1], L.SIZE: [1.56, 0.74, -0.35]}
	var most := 0; for r: int in L.ROWS: most = maxi(most, L.SAINTS.size() if r == L.SIZE else L.span(r))
	var sheet := Image.create_empty(most * L.CELL, L.ROWS.size() * L.CELL, false, Image.FORMAT_RGBA8); var id: int = figs.nat.spawn(0, 1.0); var n := 0
	for r in L.ROWS.size():
		var i: int = L.ROWS[r]
		for v in (L.SAINTS.size() if i == L.SIZE else L.span(i)):
			var b: PackedByteArray = L.plain(); if i == L.SIZE: b = L.saint(v)
			else: b[i] = v
			if i == L.HAIR: b[L.BEARD] = 6; b[L.LIGHT] = 5
			if i == L.BEARD or i == L.CROWN: b[L.LIGHT] = 5; b[L.HAIR] = 0
			if i == L.CROWN: b[L.BANDC] = 4; b[L.BEARD] = 0
			if i in [L.TRIM, L.ROBE, L.CLOAK]: b[L.LIGHT] = 5; b[L.TRIMC] = 9
			if i == L.TRIM: b[L.ROBE] = 1
			figs.wear(id, b, 1); var f: Array = frame[i]; cam.size = f[1]; cam.look_at_from_position(Vector3(0, f[0], -6), Vector3(0, f[0], 0))
			for k in 400:
				figs.nat.put(id, Vector3.ZERO, f[2], f[2], 0, 0.0, 0.0, 2 if f[0] > 1.0 else 0, 0.0, 0.0); figs.update(1.0 / 60.0, Vector3(0, 1.6, -1.5)); if k > (45 if i == L.CLOAK or v == 0 else 8) and figs.dressed(): break
				if k < 3 or not figs.dressed(): await process_frame
			for q in 2: await process_frame
			await RenderingServer.frame_post_draw; var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(L.CELL, L.CELL, Image.INTERPOLATE_LANCZOS)
			if i == L.LIGHT: var sky := Image.create_empty(L.CELL, L.CELL, false, Image.FORMAT_RGBA8); sky.fill(Color("8ea3d6")); sky.blend_rect(im, Rect2i(0, 0, L.CELL, L.CELL), Vector2i.ZERO); im = sky   # light needs dusk
			sheet.blit_rect(im, Rect2i(0, 0, L.CELL, L.CELL), Vector2i(v * L.CELL, r * L.CELL)); n += 1
	sheet.save_png(out); print("LOOKS ok ", n)
