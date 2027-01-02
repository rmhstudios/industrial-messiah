extends SceneTree
## One action as a film strip, so a blow can be judged drawing by drawing: tools/strip.sh OUT.png ACT WHO [first moment] [step].
## Two rows: from the side it goes to, and from the front quarter. Whoever sneaks: from behind, at 240 pictures a second. Each figure is the same one, a step further on.
## What goes somewhere (slide, wall_l, wall_r, vault, hang, dash, fall, and in the water float, dive, down, deep, hover, rise, glide, leap) has the ground, the wall, the crate or the cord it needs. ACT may be a chain with seconds:
## run+slide:0.8+run, moments count from the second one. After [near], `-` for the usual: metres a second, degrees between where it goes and where it looks, slope of the ground in degrees,
## and a word for a cloak. On a slope it is real land, seen from two sides, and the degrees say whether it goes down (0) or across (90) or up (180).
const SIGNS := ["wave", "nod", "bow", "cheer", "beckon", "rest"]   ## with a sign for ACT, the strip goes through the whole of it: tools/strip.sh OUT.png wave worker [first] [step]
const PLAY := {idle = [0, 0.0], walk = [0, 1.6], run = [0, 7.5], slide = [27, 9.0], wall_l = [28, 8.0], wall_r = [29, 8.0], vault = [30, 3.6], hang = [31, 14.0], dash = [7, 13.0], fall = [13, 8.0], cut = [4, 8.0], heavy = [5, 8.0], block = [6, 8.0], float = [26, 3.6], dive = [26, 2.2, -2.8], down = [26, 0.0, -3.4], deep = [26, 3.4], hover = [26, 0.0], rise = [26, 1.6, 3.0], glide = [26, 9.0], leap = [13, 5.0]}   ## the third number: metres a second up
func _play(a: PackedStringArray) -> void:
	var L := []; for q in a[1].split("+"): var k := q.get_slice(":", 0); L.append([PLAY[k][0], PLAY[k][1], float(q.get_slice(":", 1)) if ":" in q else 9.0, k, PLAY[k][2] if PLAY[k].size() > 2 else 0.0])
	if a.size() > 8 and float(a[8]) > 0.0: _slope(a, L[0]); return
	if L.size() == 1: L.push_front(PLAY.run.duplicate() + [1.0, "run", 0.0] if a[1] != "hang" else PLAY.fall.duplicate() + [1.0, "fall", 0.0])
	else: L[0][2] = 1.0
	var num := func(i: int, d: float) -> float: return float(a[i]) if a.size() > i and a[i] != "-" else d
	var t0: float = num.call(3, 0.0); var step: float = num.call(4, 0.08); var gap := 1.25 if a.size() > 5 and a[5] == "near" else 1.9; var fast: float = num.call(6, 0.0); var off: float = deg_to_rad(num.call(7, 0.0))
	var who := a[2].get_slice(":", 0); var tool := int(a[2].get_slice(":", 1)) if ":" in a[2] else 0; var n := 6; var F = load("res://scripts/client/figures.gd"); var figs = F.new(); root.add_child(figs); var ids := []; var m: int = F.KIND.get(who, 0); root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X
	if a.size() > 9: F.cloaks = 1
	@warning_ignore("standalone_ternary")
	for i in n * 2: ids.append(figs.nat.spawn(m, 1.0)); figs.wear(ids[i], load("res://scripts/look.gd").plain(), i) if a.size() > 9 else null
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("efe6dc"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); sun.light_energy = 1.4; root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = gap * n * 9.0 / 16.0; root.add_child(cam); var mid := Vector3(gap * (n - 1) * 0.5, cam.size * 0.5 - 0.25, 0); cam.look_at_from_position(mid + Vector3.BACK * 20, mid); cam.make_current()
	var kind: String = L[1][3]; var wall := kind.begins_with("wall"); var dt := 1.0 / 120.0
	# How far it has gone and how high it is, t seconds after the second movement began.
	var place := func(t: float) -> Vector2:
		var v: float = fast if fast else float(L[1][1]); var x := 0.0; var y := 0.0; var s := 0.0
		for i in range(1, L.size()):
			var l: float = minf(maxf(t - s, 0.0), L[i][2]); var sp: float = v if i == 1 or fast else float(L[i][1]); if i == 1 and t < 0: x += float(L[0][1]) * t; y += L[0][4] * t
			x += sp * l; y += L[i][4] * l; if L[i][3] in ["fall", "leap"]: y += 6.6 * l - 9.0 * l * l
			if L[i][3] == "vault": y += 1.1 * minf(l / 0.31, 1.0)
			s += L[i][2]
		return Vector2(x, y)
	for i in n * 2:
		@warning_ignore("integer_division")
		var row := i / n; var at := Vector3((i % n) * gap, cam.size * 0.5 * (1 - row), 0); var yaw := (-PI * 0.5 if kind != "wall_r" else PI * 0.5) if row == 0 else (PI if wall else PI - 0.6); var b := MeshInstance3D.new(); b.mesh = BoxMesh.new(); var mt := StandardMaterial3D.new(); mt.albedo_color = Color("d9b98c"); b.material_override = mt; root.add_child(b); b.rotation.y = yaw + off; b.position = at
		if L.any(func(q): return q[0] == 26): b.mesh.size = Vector3(0.9, 0.02, gap * 0.94); mt.albedo_color = Color("7fb6d9"); b.position += Vector3.UP * (1.15 - (place.call(t0 + step * (i % n)) as Vector2).y)
		elif wall: b.mesh.size = Vector3(0.05, 2.0, gap * 0.94 if row == 0 else 0.5); b.position += b.basis * Vector3((-1.0 if kind == "wall_l" else 1.0) * 0.445, 0.9, 0)
		elif kind == "hang": b.mesh.size = Vector3(0.03, 0.03, gap); b.position += Vector3.UP * 2.25
		elif kind == "vault": var h: Vector2 = place.call(t0 + step * (i % n)); b.mesh.size = Vector3(1.0, 0.04, 0.7); b.position += b.basis * Vector3(0, 1.1 - h.y - 0.02, h.x - 0.55 - 0.35)
		else: b.mesh.size = Vector3(0.9, 0.02, gap * 0.94); b.position -= Vector3.UP * (0.01 + (place.call(t0 + step * (i % n)) as Vector2).y)
	var last := 1.0 + t0 + step * n
	for k in int(last / dt):
		for i in n * 2:
			@warning_ignore("integer_division")
			var row := i / n; var c := i % n; var t := (k + 1) * dt - last + t0 + step * c; var yaw := (-PI * 0.5 if kind != "wall_r" else PI * 0.5) if row == 0 else (PI if wall else PI - 0.6); var h: Vector2 = place.call(t) - place.call(t0 + step * c); var act: Array = L[0]; var s := 0.0
			for j in range(1, L.size()): if t >= s: act = L[j]; s += L[j][2]
			var p := Vector3(c * gap, cam.size * 0.5 * (1 - row) + h.y, 0) + Vector3(-sin(yaw + off), 0, -cos(yaw + off)) * h.x; figs.nat.put(ids[i], p, yaw, yaw, act[0], fast if fast else act[1], 0.0, 0 if act[0] == 31 else tool, 0.0 if m == 0 else 1.0, 0.0)
		figs.update(dt, Vector3(gap * 4, 3, 5))
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0]); print("STRIP ok"); quit()
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	if OS.get_cmdline_user_args()[1] in SIGNS: _signs(OS.get_cmdline_user_args()); return
	if OS.get_cmdline_user_args()[2].begins_with("arm") or OS.get_cmdline_user_args()[2].begins_with("own"): _arms(OS.get_cmdline_user_args()); return
	if OS.get_cmdline_user_args()[2].begins_with("eyes"): _eyes(); return
	if OS.get_cmdline_user_args()[2] == "hand": _hand(); return
	if "+" in OS.get_cmdline_user_args()[1] or OS.get_cmdline_user_args()[1] in ["float", "dive", "down", "deep", "hover", "rise", "glide", "leap", "slide", "wall_l", "wall_r", "vault", "hang", "dash", "fall"]: _play(OS.get_cmdline_user_args()); return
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
			@warning_ignore("integer_division")
			var row := i / n; var c := i % n; var begin := last - (t0 + step * c); var on := now >= begin; var p := Vector3(c * gap, cam.size * 0.5 * (1 - row), 0); var yaw := -PI * 0.5 if row == 0 else 0.0 if act == 3 else PI - 0.6; var sp := 0.0
			if act == 19: sp = 1.6
			if act == 26 and a.size() < 7: p += Vector3(-sin(yaw), 0, -cos(yaw)) * 2.6 * (now - last)   # with a seventh word it treads water
			if act <= 3 and act > 0:   # the ground under the feet moves the legs, so it runs up to its place, each one a step longer than the last
				var way := maxf(0.0, now - step * (n - 1 - c)) - (last - step * (n - 1 - c)); sp = [1.6, 7.5, 2.1][act - 1]; p += Vector3(-sin(yaw), 0, -cos(yaw)) * sp * way; if now < step * (n - 1 - c): sp = 0.0
			figs.nat.put(ids[i], p, yaw, yaw, act if act == 3 or on and act > 2 else 0, sp, 0.0, tool, 0.0 if m == 0 else 1.0, 0.0)
		figs.update(dt, Vector3(gap * 4, 3, 5))
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0]); print("STRIP ok"); quit()
func _slope(a: PackedStringArray, L: Array) -> void:
	var t0 := float(a[3]) if a[3] != "-" else 0.6; var step := float(a[4]) if a[4] != "-" else 0.1; var v: float = float(a[6]) if a[6] != "-" and float(a[6]) > 0.0 else L[1]; var off := deg_to_rad(float(a[7])) if a[7] != "-" else 0.0; var want := deg_to_rad(float(a[8])); var gap := 1.7; var n := 6
	var ter = load("res://scripts/sim/sim.gd").new(5).terrain; var at := Vector2.INF; var best := 9.0; var go := Vector2.ZERO; seed(3)
	for i in 60000:   # where it stays as steep for the whole way
		var q := Vector2(randf_range(-700, 700), randf_range(-700, 700)); var m: Vector3 = ter.nat.normal(q.x, q.y); if absf(acos(m.y) - want) > 0.05: continue
		var d := Vector2(m.x, m.z).normalized().rotated(off); var bad := 0.0; for k in range(-6, 7): var m2: Vector3 = ter.nat.normal(q.x + d.x * k, q.y + d.y * k); bad += absf(acos(m2.y) - want) + (1.0 - m2.dot(m)) * 2.0
		if bad < best: best = bad; at = q; go = d
	print("STRIP slope at %s, off by %.2f" % [at, best]); var F = load("res://scripts/client/figures.gd"); if a.size() > 9: F.cloaks = 1
	var figs = F.new(); root.add_child(figs); figs.nat.walk_on(ter.nat); var tool := int(a[2].get_slice(":", 1)) if ":" in a[2] else 0; var ids := []; for i in n: ids.append(figs.nat.spawn(0, 1.0)); figs.wear(ids[i], load("res://scripts/look.gd").plain(), i)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("cfe4f2"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var side := Vector3(-go.y, 0, go.x); var mid := Vector3(at.x, ter.nat.height(at.x, at.y), at.y); var sun := DirectionalLight3D.new(); sun.light_energy = 1.2; root.add_child(sun); sun.look_at_from_position(mid + Vector3(3, 9, 2), mid)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); for z in range(-40, 40): for x in range(-40, 40): for c in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]: var q := at + Vector2(x + c[0], z + c[1]) * 0.25; st.set_normal(ter.nat.normal(q.x, q.y)); st.add_vertex(Vector3(q.x, ter.nat.height(q.x, q.y), q.y))
	var fl := MeshInstance3D.new(); fl.mesh = st.commit(); var mt := StandardMaterial3D.new(); mt.albedo_color = Color("b9c98c"); mt.cull_mode = BaseMaterial3D.CULL_DISABLED; fl.material_override = mt; root.add_child(fl); var dt := 1.0 / 120.0; var last := t0 + step * n; var yaw := atan2(-go.x, -go.y); var lean: float = cos(want) if absf(sin(off)) < 0.7 else 1.0
	for k in int(last / dt):
		for i in n: var q := at + go * (gap * (i - 2.5) + v * lean * ((k + 1) * dt - last)); var since := (k + 1) * dt - last + t0 + step * i; figs.nat.put(ids[i], Vector3(q.x, ter.nat.height(q.x, q.y), q.y), yaw, yaw, L[0] if since > 0.0 else 0, v, 0.0, tool, 0.0, 0.0)
		figs.update(dt, mid + Vector3.UP * 2)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 6.2 if want < 0.4 or absf(sin(off)) > 0.7 else 8.5; root.add_child(cam); cam.make_current(); var out := Image.create_empty(1600, 1800, false, Image.FORMAT_RGB8); var r := 0
	for d: Vector3 in [side * (1.0 if ter.nat.normal(at.x, at.y).dot(side) >= -0.05 else -1.0) + Vector3.UP * 0.25, Vector3(go.x, 0, go.y) * 0.9 + side * (0.5 if ter.nat.normal(at.x, at.y).dot(side) >= -0.05 else -0.5) + Vector3.UP * 0.5]:
		cam.look_at_from_position(mid + Vector3.UP * 0.5 + d.normalized() * 20.0, mid + Vector3.UP * 0.5); for i in 5: await process_frame
		await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); out.blit_rect(im, Rect2i(0, 0, 1600, 900), Vector2i(0, 900 * r)); r += 1
	out.save_png(a[0]); print("STRIP ok, neck at %.2f" % figs.nat.neck(ids[5]).y); quit()
## A sign from beginning to end in eight drawings, from the front, from the front quarter and from the side. With `eyes` for WHO: through your own.
func _signs(a: PackedStringArray) -> void:
	var k := SIGNS.find(a[1]); var own := a[2].begins_with("eyes"); var long: float = load("res://scripts/data.gd").GESTURES.time[k]; if long == 0.0: long = 1.3
	var n := 8; var t0 := float(a[3]) if a.size() > 3 else 0.06; var step := float(a[4]) if a.size() > 4 else (long - t0) / float(n - 1); root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X
	var figs = load("res://scripts/client/figures.gd").new(); root.add_child(figs); var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("efe6dc"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); sun.light_energy = 1.4; root.add_child(sun); var cam := Camera3D.new(); root.add_child(cam); cam.make_current(); var dt := 1.0 / 120.0; var gap := 1.55
	if own:
		var out := Image.create_empty(1600, 900, false, Image.FORMAT_RGB8); var me: int = figs.nat.spawn(0, 1.0); var other: int = figs.nat.spawn(0, 1.0); var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(60, 60); root.add_child(fl); cam.fov = 75; cam.near = 0.035; var t := -1.0; var i := 0; var look := -0.06
		while i < 9:
			RenderingServer.render_loop_enabled = false; figs.nat.eyes(me, true, 0.0, look); figs.nat.only(me, 16 + k if t >= 0.0 else 0); figs.nat.put(me, Vector3.ZERO, 0.0, 0.0, 0, 0.0, look, 0, 0.0, 0.0); figs.nat.put(other, Vector3(0.6, 0, -3.0), PI, PI, 0, 0.0, 0.0, 0, 0.0, 0.0); figs.update(dt, Vector3(0, 1.6, 0)); t += dt
			if t >= t0 + (long - t0) / 8.0 * i:
				cam.position = figs.nat.neck(me) + Vector3(0, 0.125, -0.13); cam.rotation = Vector3(look, 0, 0); RenderingServer.render_loop_enabled = true; await process_frame; await RenderingServer.frame_post_draw
				@warning_ignore("integer_division")
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(533, 300, Image.INTERPOLATE_BILINEAR); out.blit_rect(im, Rect2i(0, 0, 533, 300), Vector2i(i % 3 * 533, i / 3 * 300)); i += 1
		out.save_png(a[0]); print("STRIP ok"); quit(); return
	var rows := 3; var ids := []; for i in n * rows: ids.append(figs.nat.spawn(0, 1.0))
	var wide := gap * n; var tall := wide * 9.0 / 16.0; var high := tall / rows; cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = tall; var mid := Vector3(gap * (n - 1) * 0.5, tall * 0.5 - 0.12, 0); cam.look_at_from_position(mid + Vector3.BACK * 20, mid)
	@warning_ignore("integer_division")
	for i in n * rows: var fl := MeshInstance3D.new(); fl.mesh = BoxMesh.new(); fl.mesh.size = Vector3(gap * 0.85, 0.02, 0.8); var mt := StandardMaterial3D.new(); mt.albedo_color = Color("d9b98c"); fl.material_override = mt; root.add_child(fl); fl.position = Vector3((i % n) * gap, high * (rows - 1 - i / n) - 0.01, 0)
	var last := 1.0 + t0 + step * n
	for f in int(last / dt):
		for i in n * rows:
			@warning_ignore("integer_division")
			var t := (f + 1) * dt - last + t0 + step * (i % n); var yaw: float = [PI, PI - 0.7, -PI * 0.5][i / n]
			@warning_ignore("integer_division")
			figs.nat.only(ids[i], 16 + k if t >= 0.0 else 0); figs.nat.put(ids[i], Vector3((i % n) * gap, high * (rows - 1 - i / n), 0), yaw, yaw, 0, 0.0, 0.0, 0, 0.0, 0.0)
		figs.update(dt, Vector3(gap * 4, 3, 5))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0]); print("STRIP ok"); quit()
## The same blow through the eyes of whoever strikes it, with a knight in reach: tools/strip.sh OUT.png heavy eyes[:tool] [first] [step]
func _eyes() -> void:
	var a := OS.get_cmdline_user_args(); var act: int = {idle = 0, light = 4, heavy = 5, block = 6, wind = 10, smite = 23}.get(a[1], PLAY.get(a[1], [0])[0]); var tool := int(a[2].get_slice(":", 1)) if ":" in a[2] else (6 if act == 23 else 1); var go := Vector3.ZERO if act in [0, 4, 5, 6, 10, 23] else Vector3(0, PLAY[a[1]][2] if PLAY[a[1]].size() > 2 else 0.0, -PLAY[a[1]][1]); var look := -0.06 if go.y == 0.0 else atan2(go.y, -go.z)   # who moves takes the floor and the knight along
	var t0 := float(a[3]) if a.size() > 3 else 0.0; var step := float(a[4]) if a.size() > 4 else 0.04; root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X
	var figs = load("res://scripts/client/figures.gd").new(); root.add_child(figs); var me: int = figs.nat.spawn(0, 1.0); var foe: int = figs.nat.spawn(1, 1.0)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("cfe4f2"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); sun.light_energy = 1.4; root.add_child(sun); var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(60, 60); root.add_child(fl)
	var cam := Camera3D.new(); cam.fov = 70; cam.near = 0.035; root.add_child(cam); cam.make_current(); var out := Image.create_empty(1600, 1200, false, Image.FORMAT_RGB8); var dt := 1.0 / 120.0; var t := -1.0; var i := 0; if a.size() > 5: figs.nat.restart(me)
	while i < 12:
		var at := go * maxf(t, -0.5); figs.nat.eyes(me, true, 0.0, look); figs.nat.put(me, at, 0.0, 0.0, act if t >= 0.0 else 0, -go.z, look, tool, 0.0, 0.0); figs.nat.put(foe, Vector3(0.1, 0, -2.1 if act != 26 else -3.5) + at, PI, PI, 0, 0.0, 0.0, 1, 1.0, 0.0); figs.update(dt, at + Vector3(0, 1.6, 0)); fl.position = at; t += dt
		if t >= t0 + step * i:
			cam.position = at + figs.nat.neck(me) + Vector3(0, 0.125, -0.13 - 0.15 * smoothstep(0.35, 1.2, -look)); cam.rotation = Vector3(look, 0, 0); await process_frame; await RenderingServer.frame_post_draw
			@warning_ignore("integer_division")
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
		@warning_ignore("integer_division")
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(533, 300, Image.INTERPOLATE_BILINEAR); out.blit_rect(im, Rect2i(0, 0, 533, 300), Vector2i(i % 3 * 533, i / 3 * 300)); i += 1
	out.save_png(a[0]); print("STRIP ok"); quit()
## The armoury, one strip for one movement of one weapon: tools/strip.sh OUT.png ACT arm:N[:tier] from the side and the front quarter, own:N[:tier] through your own
## eyes. N as in Data.WEAPONS. ACT: stand run sneak guard wind dash slide swim wall stagger back draw light light2 light3 light4 light5 heavy only. [first moment] [step]
const MOVES := {stand = 0, run = 0, sneak = 3, guard = 6, wind = 10, dash = 7, slide = 27, swim = 26, wall = 28, stagger = 9, back = 0, draw = 0, light = 4, light2 = 4, light3 = 4, light4 = 4, light5 = 4, heavy = 5, only = 4}
func _arms(a: PackedStringArray) -> void:
	@warning_ignore("integer_division")
	var moves := a[1].split(","); var own := a[2].begins_with("own"); var cell := Vector2i(800, 600 if own else 450); var page := Image.create_empty(cell.x * mini(2, moves.size()), cell.y * ((moves.size() + 1) / 2), false, Image.FORMAT_RGB8)
	for k in moves.size():
		var im: Image = await _arm(a, moves[k]); if moves.size() == 1: page = im; break
		@warning_ignore("integer_division")
		im.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS); page.blit_rect(im, Rect2i(Vector2i.ZERO, cell), Vector2i(k % 2 * cell.x, k / 2 * cell.y))
		for q in root.get_children(): if q is Node3D or q is Label or q is WorldEnvironment: q.free()
	page.save_png(a[0]); print("STRIP ok"); quit()
func _arm(a: PackedStringArray, move: String) -> Image:
	var act: int = MOVES[move]
	var tag := Label.new(); tag.text = "%s  %s" % [Data.WEAPONS.keys()[int(a[2].get_slice(":", 1)) - 1], move]; tag.add_theme_font_size_override("font_size", 40); tag.add_theme_color_override("font_color", Color("4a2b55")); tag.position = Vector2(20, 8); root.add_child(tag); var num := int(a[2].get_slice(":", 1)); var tier := int(a[2].get_slice(":", 2)) if a[2].get_slice_count(":") > 2 else 3; var own := a[2].begins_with("own")
	var stage := maxi(0, int(move.substr(5)) - 1) if move.begins_with("light") else 0; var beats := NativeTempo.beats(num, 3 if act == 5 else 4 if move == "only" else stage if stage < 3 else stage + 2, tier)
	var long: float = beats[2] if act in [4, 5] else 0.4 if move == "draw" else 0.7; var n := 12 if own else 6
	var t0 := float(a[3]) if a.size() > 3 else (0.02 if act in [4, 5] or move == "draw" else 0.6); var step := float(a[4]) if a.size() > 4 else long / float(n - 1) * 0.96
	root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_2X; var figs = load("res://scripts/client/figures.gd").new(); root.add_child(figs)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("9fc4dd" if own else "c4b7a8"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("cfd4ff"); env.environment.ambient_light_energy = 0.7; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.7, 0); sun.light_energy = 1.4; root.add_child(sun); var cam := Camera3D.new(); root.add_child(cam); cam.make_current()
	var gap := 3.0 if num == 3 else 2.5; var count := 1 if own else n * 2; var ids := []
	for i in count: var f: int = figs.nat.spawn(0, 1.0); ids.append(f); figs.nat.bear(f, num, tier)
	var dt := 1.0 / 120.0; var lead := 1.2
	var put := func(f: int, t: float, base: Vector3, yaw: float, look: float, tcap: float) -> void:   # t: seconds since the movement began
		var on := t >= 0.0; var sp := 7.5 if move == "run" else 9.0 if move in ["slide", "wall"] else 13.0 if move == "dash" and on else 3.6 if move == "swim" else 0.0
		var at := base + Vector3(-sin(yaw), 0, -cos(yaw)) * sp * (t - tcap) * float(sp > 0.0)
		var tool := 1
		if move == "back" or move == "draw" and not on: tool = 2
		if on and act == 4 and move != "only": figs.nat.lead(f, stage)
		figs.nat.only(f, 1 if move == "only" and on else 0); figs.nat.put(f, at, yaw, yaw, act if on or move in ["run", "sneak", "swim"] else 0, sp, look, tool, 0.0, 0.0)
	if own:
		var out := Image.create_empty(1600, 1200, false, Image.FORMAT_RGB8); var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(60, 60); root.add_child(fl); cam.fov = 70; cam.near = 0.035
		var foe: int = figs.nat.spawn(1, 1.0); var me: int = ids[0]; var t := -lead; var i := 0
		while i < 12:
			RenderingServer.render_loop_enabled = false; figs.nat.eyes(me, true, 0.0, -0.06); put.call(me, t, Vector3.ZERO, 0.0, -0.06, t0 + step * i); var go := -7.5 * (t - t0 - step * i) if move == "run" else 0.0; figs.nat.put(foe, Vector3(0.1, 0, -2.4 - go), PI, PI, 0, 0.0, 0.0, 1, 1.0, 0.0); figs.update(dt, Vector3(0, 1.6, 0)); t += dt
			if t >= t0 + step * i:
				var me_at := Vector3(0, 0, -go); cam.position = me_at + figs.nat.neck(me) + Vector3(0, 0.125, -0.13); cam.rotation = Vector3(-0.06, 0, 0); RenderingServer.render_loop_enabled = true; await process_frame; await RenderingServer.frame_post_draw
				@warning_ignore("integer_division")
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(533, 300, Image.INTERPOLATE_BILINEAR); out.blit_rect(im, Rect2i(0, 0, 533, 300), Vector2i(i % 3 * 533, i / 3 * 300)); i += 1
		return out
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = gap * n * 9.0 / 16.0; var mid := Vector3(gap * (n - 1) * 0.5, cam.size * 0.5 - 0.5, 0); cam.look_at_from_position(mid + Vector3.BACK * 30, mid)
	for i in count:
		@warning_ignore("integer_division")
		var fl := MeshInstance3D.new(); fl.mesh = BoxMesh.new(); fl.mesh.size = Vector3(gap * 0.8, 0.02, 0.9); var mt := StandardMaterial3D.new(); mt.albedo_color = Color("d9b98c"); fl.material_override = mt; root.add_child(fl); fl.position = Vector3((i % n) * gap, cam.size * 0.5 * (1 - i / n) - 0.01, 0)
	var last := lead + t0 + step * n; RenderingServer.render_loop_enabled = false
	for k in int(last / dt):
		for i in count:
			@warning_ignore("integer_division")
			var row := i / n; var c := i % n; var t := (k + 1) * dt - last + t0 + step * c; var yaw := -PI * 0.5 if row == 0 else PI - 0.6
			put.call(ids[i], t, Vector3(c * gap, cam.size * 0.5 * (1 - row), 0), yaw, 0.0, t0 + step * c)
		figs.update(dt, Vector3(gap * 4, 3, 5))
	RenderingServer.render_loop_enabled = true
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw; var shot := root.get_texture().get_image(); shot.convert(Image.FORMAT_RGB8); return shot
