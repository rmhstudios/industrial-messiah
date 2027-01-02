extends Node3D
## A whole fortress laid out from scripts/sim/forts.gd, to look at: tools/fort.sh OUT_PREFIX [view ...]. Without a view all of them, one picture each.
## HOUSE=1 (Gihon) or 2 (Pison). The view `check` only says what the whole of it costs and what is wrong. FAR=1: made of what stands for it in the distance.

## name: [camera x, y, z, looks at x, y, z, hour 0 to 1, angle, [[x, z, yaw in degrees, kind of figure], ...]], metres in the fortress's frame
const VIEWS := {
	field = [[-14, 1.75, -150], [0, 10, 0], 0.40, 30.0, []],
	side = [[150, 1.75, -40], [0, 10, 0], 0.40, 30.0, []],
	above = [[-34, 66, -58], [0, 0, 1], 0.40, 50.0, []],
	plan = [[0, 108, -1], [0, 0, 0], 0.40, 40.0, []],
	approach = [[-5.5, 1.75, -55], [0.3, 7.6, -30], 0.43, 62.0, [[-2.6, -33.0, 170, 1], [2.9, -32.6, 195, 1]]],
	between = [[21.5, 1.75, 8.0], [6, 3.6, 21], 0.40, 76.0, [[13, 16.5, 60, 1]]],
	between2 = [[-9.0, 1.75, -22.5], [-21, 3.8, -6], 0.40, 76.0, [[-14.0, -15.5, -40, 1]]],
	yard = [[5.6, 1.75, 8.0], [-2.0, 7.0, -8], 0.40, 80.0, [[-3, -3, 190, 1]]],
	hidden = [[20, 1.75, 38], [24.5, 3.0, 15], 0.40, 66.0, [[23, 27, 200, 1]]],
	night = [[-5.5, 1.75, -55], [0.3, 7.6, -30], 0.92, 62.0, [[-2.6, -33.0, 170, 1], [2.9, -32.6, 195, 1]]],
	nightin = [[-3.5, 1.75, -22.5], [-20, 3.6, -9], 0.92, 76.0, [[-10.5, -18.5, -60, 1]]],
}
## The same for the House of Pison.
const VIEWS2 := {
	field = [[-14, 1.75, -150], [0, 8, 0], 0.40, 30.0, []],
	side = [[150, 1.75, -40], [0, 8, 0], 0.40, 30.0, []],
	above = [[-34, 66, -58], [0, 0, 1], 0.40, 50.0, []],
	plan = [[0, 108, -1], [0, 0, 0], 0.40, 40.0, []],
	approach = [[-9.0, 1.75, -55], [0.5, 6.6, -30], 0.43, 62.0, [[-3.0, -33.0, 170, 1], [3.2, -32.6, 195, 1]]],
	yard = [[-2.5, 1.75, -22.0], [0.5, 4.6, 8.0], 0.40, 80.0, [[2, -12, 190, 1]]],
	market = [[-4.0, 1.75, -2.0], [-19, 3.4, -18], 0.40, 76.0, [[-13.0, -13.5, 30, 1]]],
	house = [[-6.0, 1.75, -7.0], [1.5, 6.0, 14], 0.40, 76.0, [[-3, 6, 190, 1]]],
	back = [[-24, 1.75, 50], [-4, 5.0, 24], 0.40, 66.0, [[-7.2, 31, 10, 1]]],
	night = [[-9.0, 1.75, -55], [0.5, 6.6, -30], 0.92, 62.0, [[-3.0, -33.0, 170, 1], [3.2, -32.6, 195, 1]]],
	nightin = [[-2.5, 1.75, -22.0], [0.5, 4.6, 8.0], 0.92, 80.0, [[2, -12, 190, 1]]],
}
const CELL := 0.25
const N := 296   ## cells across, 37 m to each side

var house := 1
var parts := {}   ## model -> [triangles near, triangles far]

func _rows() -> Array:
	return Forts.rows(house)
static func _xf(q: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(q[3])), Vector3(q[1], 0, q[2]))
## The three corners of every triangle of a model, in its own frame.
static func _faces(n: String) -> PackedVector3Array:
	var r := PackedVector3Array()
	for p: Dictionary in Mats.model(n):
		for i in p.mesh.get_surface_count():
			var a: Array = p.mesh.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for k: int in a[Mesh.ARRAY_INDEX]: r.append(p.xf * v[k])
	return r

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); house = int(OS.get_environment("HOUSE")) if OS.get_environment("HOUSE") != "" else 1
	var out: String = a[0]; var L := {}
	for q: Array in _rows(): L.get_or_add(q[0], []).append(_xf(q))
	var far := OS.get_environment("FAR") != ""; var draws := 0; var tris := [0, 0]; var pieces := 0
	for n: String in L:
		var has := ResourceLoader.exists("res://assets/models/%s_far.glb" % n)
		@warning_ignore("integer_division")
		var both := [_faces(n).size() / 3, _faces(n + "_far" if has else n).size() / 3]; parts[n] = both
		for k in 2: tris[k] += both[k] * L[n].size()
		pieces += L[n].size()
		for q: Dictionary in Mats.model(n + "_far" if far and has else n):
			var mesh: Mesh = q.mesh
			for i in mesh.get_surface_count():
				if Mats.kind(mesh.surface_get_material(i)) == "house": var m: ShaderMaterial = mesh.surface_get_material(i).duplicate(); m.set_shader_parameter("tint", Data.HOUSES[house].color); mesh.surface_set_material(i, m)
			var mm := Mats.multi(mesh, L[n].size()); add_child(mm); draws += mesh.get_surface_count()
			for i in L[n].size(): mm.multimesh.set_instance_transform(i, L[n][i] * q.xf); mm.multimesh.set_instance_custom_data(i, Color(0, 1, fmod(i * 0.618, 1.0), 0))
			mm.multimesh.visible_instance_count = L[n].size()
	print("LOOK %d kinds, %d pieces, %d draws, %d triangles near, %d far" % [L.size(), pieces, draws, tris[0], tris[1]])
	if a.has("check"):
		for n: String in L: print("LOOK   %-22s x%-3d %6d near %5d far  %s" % [n.trim_prefix("forts/"), L[n].size(), parts[n][0], parts[n][1], "+".join(_kinds(n))])
		for s: String in _flaws(L, tris): print("LOOK FLAW: ", s)
		print("LOOK checked")
		if a.size() == 2: get_tree().quit(); return
	_stage(out, a, L)

func _kinds(n: String) -> Array:
	var r := []
	for q: Dictionary in Mats.model(n): for i in q.mesh.get_surface_count(): r.append(Mats.kind(q.mesh.surface_get_material(i)))
	return r

@warning_ignore("integer_division")
static func _cell(p: Vector2) -> Vector2i: return Vector2i(floori(p.x / CELL) + N / 2, floori(p.y / CELL) + N / 2)
@warning_ignore("integer_division")
static func _mid(c: Vector2i) -> Vector2: return Vector2(c - Vector2i(N / 2, N / 2)) * CELL + Vector2(CELL, CELL) * 0.5
static func _mark(g: PackedByteArray, p: Vector2) -> void:
	var c := _cell(p)
	if c.x >= 0 and c.y >= 0 and c.x < N and c.y < N: g[c.y * N + c.x] = 1
## Every cell nearer than `r` to a set one.
static func _grown(g: PackedByteArray, r: float) -> PackedByteArray:
	var o := g.duplicate(); var n := ceili(r / CELL); var disc: Array[Vector2i] = []
	for y in range(-n, n + 1): for x in range(-n, n + 1): if Vector2(x, y).length() * CELL <= r: disc.append(Vector2i(x, y))
	for y in N:
		for x in N:
			if g[y * N + x] == 0: continue
			if x > 0 and x < N - 1 and y > 0 and y < N - 1 and g[y * N + x - 1] and g[y * N + x + 1] and g[y * N + x - N] and g[y * N + x + N]: continue
			for d in disc:
				var c := Vector2i(x, y) + d
				if c.x >= 0 and c.y >= 0 and c.x < N and c.y < N: o[c.y * N + c.x] = 1
	return o
static func _flood(g: PackedByteArray, from: Vector2) -> PackedByteArray:
	var seen := PackedByteArray(); seen.resize(N * N); var todo := [_cell(from)]; seen[todo[0].y * N + todo[0].x] = 1
	while todo:
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := c + d
			if q.x < 0 or q.y < 0 or q.x >= N or q.y >= N or seen[q.y * N + q.x] or g[q.y * N + q.x]: continue
			seen[q.y * N + q.x] = 1; todo.append(q)
	return seen
static func _in(seen: PackedByteArray, p: Vector2) -> bool:
	var c := _cell(p); return seen[c.y * N + c.x] == 1

func _flaws(L: Dictionary, tris: Array) -> Array:
	var r := []; var solid := PackedByteArray(); solid.resize(N * N)
	if tris[0] > 250000: r.append("%d triangles near" % tris[0])
	if tris[1] > 25000: r.append("%d triangles far" % tris[1])
	var reach := {}; var ore := {}; var mid := {}
	for n: String in L:
		var f := _faces(n)
		for t: Transform3D in L[n]:
			for i in range(0, f.size(), 3):
				var p := [t * f[i], t * f[i + 1], t * f[i + 2]]; var flat: Array = p.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z))
				var low: float = minf(p[0].y, minf(p[1].y, p[2].y)); var high: float = maxf(p[0].y, maxf(p[1].y, p[2].y))
				for k in 3:
					var v: Vector2 = flat[k]
					if v.length() > reach.get(n, 0.0): reach[n] = v.length()
					for o: float in [-20.0, 20.0]: if p[k].y > 0.12 and v.distance_to(Vector2(o, 0)) < ore.get(n, 7.5): ore[n] = v.distance_to(Vector2(o, 0))
					if p[k].y > 0.12 and p[k].y < 4.0 and v.length() < mid.get(n, 4.0): mid[n] = v.length()
				if high < 0.3 or low > 2.6: continue
				for k in 3:
					var u: Vector2 = flat[k]; var w: Vector2 = flat[(k + 1) % 3]; var steps := ceili(u.distance_to(w) / (CELL * 0.5)) + 1
					for s in steps + 1: _mark(solid, u.lerp(w, float(s) / steps))
				if absf((flat[1] - flat[0]).cross(flat[2] - flat[0])) > 0.05:
					var lo: Vector2i = _cell(flat[0].min(flat[1]).min(flat[2])); var hi: Vector2i = _cell(flat[0].max(flat[1]).max(flat[2]))
					for y in range(lo.y, hi.y + 1): for x in range(lo.x, hi.x + 1): if Geometry2D.point_is_inside_triangle(_mid(Vector2i(x, y)), flat[0], flat[1], flat[2]): _mark(solid, _mid(Vector2i(x, y)))
	for n: String in reach: if reach[n] > Forts.R: r.append("%s reaches %.2f m from the middle" % [n, reach[n]])
	for n: String in ore: r.append("%s stands on ore, %.2f m from its middle" % [n, ore[n]])
	for n: String in mid: r.append("%s stands %.2f m from the banner" % [n, mid[n]])
	var posts := Forts.posts(house); var near := _grown(solid, 1.0)
	for i in posts.size():
		if _in(near, posts[i]): r.append("post %d %s is nearer than 1 m to something" % [i, posts[i]])
		for j in i: if posts[i].distance_to(posts[j]) < 2.5: r.append("posts %d and %d are %.2f m apart" % [j, i, posts[i].distance_to(posts[j])])
	var wide := _grown(solid, 1.45); var start := Vector2(0, -36)
	var seen := _flood(wide, start)
	if not _in(seen, Vector2(0, 6)): r.append("no way 3 m wide from the field into the inner yard")
	for i in posts.size(): if not _in(seen, posts[i]) and not _in(_flood(_grown(solid, 0.6), start), posts[i]): r.append("post %d %s cannot be reached" % [i, posts[i]])
	## [name, middle of the way, how far round it one must bar]; through each of them 3.5 m: [name, middle, how far round it counts, from, to]
	var ways: Array = [["main gate", Forts.at(0, Forts.OUTER), 4.2], ["hidden gate", Forts.at(121, 28.9), 4.2]]
	var narrow: Array = [["main gate", Forts.at(0, Forts.OUTER), 5.0, Forts.at(0, 34), Forts.at(0, 26)], ["inner gate", Forts.at(180, Forts.INNER), 4.5, Forts.at(180, 15), Forts.at(180, 8.5)],
		["hidden gate", Forts.at(122, 29), 9.0, Forts.at(136, 31.5), Forts.at(107, 28)]]
	if house == 2:
		ways = [["toll house", Vector2(0, -28), 6.0], ["small door", Vector2(-7.2, 28), 4.2]]
		narrow = [["west way of the toll house", Vector2(-3, -28), 4.0, Vector2(-3, -31.5), Vector2(-3, -24.5)], ["east way of the toll house", Vector2(3, -28), 4.0, Vector2(3, -31.5), Vector2(3, -24.5)],
			["small door", Vector2(-7.2, 28), 4.0, Vector2(-7.2, 31.5), Vector2(-7.2, 24.5)]]
	for shut: Array in ways:
		var g := wide.duplicate()
		for y in N: for x in N: if _mid(Vector2i(x, y)).distance_to(shut[1]) < shut[2]: g[y * N + x] = 1
		if not _in(_flood(g, start), Vector2(0, 6)): r.append("no way in with the %s barred" % shut[0])
	var both := wide.duplicate()
	for w: Array in ways: for y in N: for x in N: if _mid(Vector2i(x, y)).distance_to(w[1]) < w[2]: both[y * N + x] = 1
	if _in(_flood(both, start), Vector2(0, 6)): r.append("there is a third way in")
	var gates := _grown(solid, 1.62)
	for q: Array in narrow:
		var g := gates.duplicate()
		for y in N: for x in N: if _mid(Vector2i(x, y)).distance_to(q[1]) > q[2]: g[y * N + x] = 1
		if _in(g, q[3]) or not _in(_flood(g, q[3]), q[4]): r.append("the %s is narrower than 3.5 m" % q[0])
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N: for x in N: img.set_pixel(x, y, Color.BLACK if solid[y * N + x] else Color(0.55, 0.55, 0.55) if wide[y * N + x] else Color(0.5, 1.0, 0.5) if seen[y * N + x] else Color.WHITE)
	for p: Vector2 in posts: var c := _cell(p); img.fill_rect(Rect2i(c - Vector2i(2, 2), Vector2i(5, 5)), Color.RED)
	img.resize(N * 3, N * 3, Image.INTERPOLATE_NEAREST); img.save_png(OS.get_cmdline_user_args()[0] + "ways.png")
	return r

func _stage(out: String, a: PackedStringArray, L: Dictionary) -> void:
	var lamps := []
	for t: Transform3D in L.get("forts/gihon_lamp", []) + L.get("forts/pison_lamp", []):
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.62, 0.30); l.omni_range = 9.0; l.light_energy = 3.0; l.position = t * Vector3(0, 2.7, 0); add_child(l); lamps.append(l)
	var sky := SkyView.new(); add_child(sky); sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 220.0; var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.far = 3000.0
	for q: Array in [[3000.0, "stem", -0.03], [34.0, "rock", -0.01]]:
		var g := MeshInstance3D.new(); var m: ShaderMaterial = Mats.slot(q[1]).duplicate()
		if q[1] == "stem":
			var pm := PlaneMesh.new(); pm.size = Vector2(q[0], q[0]); g.mesh = pm; for k in ["tint", "tint2", "through"]: m.set_shader_parameter(k, Color("4aa866"))
		else:
			var cm := CylinderMesh.new(); cm.top_radius = q[0]; cm.bottom_radius = q[0]; cm.height = 0.02; cm.radial_segments = 96; g.mesh = cm
		m.set_shader_parameter("rough", 1.0); g.material_override = m; g.position.y = q[2]; add_child(g)
	var figs := Figures.new(); add_child(figs)
	var ly := CanvasLayer.new(); ly.layer = 0; add_child(ly); var post := ColorRect.new(); var ps := ShaderMaterial.new(); ps.shader = load("res://shaders/post.gdshader"); ps.set_shader_parameter("noise_t", Mats.tex("noise")); post.material = ps; post.set_anchors_preset(Control.PRESET_FULL_RECT); ly.add_child(post)
	var qm := QuadMesh.new(); var im := ShaderMaterial.new(); im.shader = load("res://shaders/ink.gdshader"); im.set_shader_parameter("noise_t", Mats.tex("noise")); im.render_priority = -128; qm.material = im; var ink := MeshInstance3D.new(); ink.mesh = qm; ink.extra_cull_margin = 16384.0; ink.position.z = -1.0; cam.add_child(ink)
	var views: Dictionary = VIEWS2 if house == 2 else VIEWS
	var names: Array = Array(a.slice(1)).filter(func(v): return v != "check") if a.size() > 1 else views.keys()
	var first := true
	for v: String in names:
		var q: Array = views[v]; cam.fov = q[3]; cam.position = Vector3(q[0][0], q[0][1], q[0][2]); cam.look_at(Vector3(q[1][0], q[1][1], q[1][2]), Vector3.BACK if v == "plan" else Vector3.UP); sky.clock = q[2]
		var F := []; for f: Array in q[4]: F.append([figs.nat.spawn(f[3], 1.0), f])
		lamps.sort_custom(func(x, y): return x.position.distance_to(cam.position) < y.position.distance_to(cam.position))
		for i in lamps.size(): lamps[i].visible = i < 14 and sky.clock > 0.7; lamps[i].shadow_enabled = i < 5
		for k in 9 if first else 4:   # the sky lights the scene only after some frames
			for f in F: figs.nat.put(f[0], Vector3(f[1][0], 0, f[1][1]), -deg_to_rad(f[1][2]), -deg_to_rad(f[1][2]), Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
			figs.update(0.05, cam.position); sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; sky.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; sky._last = -1.0; sky.update()
			await get_tree().process_frame
		first = false
		await RenderingServer.frame_post_draw; get_window().get_texture().get_image().save_png("%s%s.png" % [out, v]); print("LOOK ", v)
		for f in F: figs.nat.put(f[0], Vector3(0, -50, 0), 0, 0, Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
	get_tree().quit()
