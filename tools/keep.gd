extends Node3D
## A whole keep laid out from its map, to walk through with the camera: tools/keep.sh OUT_PREFIX [view ...]. Without a view all of them, one picture each.
## OPEN=1: the bars gone, the inner gate and the cell open, the bonds broken. FAR=1: made of what stands for it in the distance. `lay` is where every piece goes. The game's own view of a keep can take it as it is.

## name: [camera x, y, z, looks at x, y, z, hour 0 to 1, angle, [[x, z, yaw in degrees, kind of figure], ...]], metres from the middle of the keep
const VIEWS := {
	above = [[-46, 62, 34], [-2, 0, 1], 0.40, 50.0, []],
	field = [[-185, 3.2, 26], [0, 7, 0], 0.40, 26.0, []],
	approach = [[-53, 1.75, 5.5], [-30, 4.6, 0], 0.43, 62.0, [[-39, -3.0, 90, 1], [-39.5, 3.2, 80, 1]]],
	forecourt = [[-28, 1.75, 4], [-15, 2.9, -0.4], 0.40, 70.0, [[-19, -5, 100, 1]]],
	pits = [[-19.2, 1.75, -21.5], [-31, 0.9, -26], 0.40, 72.0, [[-20, -17.5, -60, 1]]],
	keeper = [[-15.2, 1.75, -22.4], [-1, 2.6, -24.5], 0.40, 74.0, [[-4, -26.6, 90, 2], [-9.3, -20.8, 100, 1]]],
	cell = [[-0.6, 1.75, 17.4], [0.2, 2.3, 30.0], 0.40, 66.0, [[-3.6, 23.5, 160, 2]]],
	bonds = [[0.7, 1.75, 29.9], [0, 2.1, 33.0], 0.40, 72.0, []],
	passage = [[24.7, 1.75, -26.2], [23.5, 2.0, -10], 0.40, 74.0, [[23.4, -19.5, 170, 1]]],
	plan = [[-6, 74, 34], [-1.5, 0, 1.5], 0.40, 50.0, []],   # with the roofs taken off
	hall = [[17.4, 1.75, -10.6], [26, 2.3, 5], 0.40, 76.0, [[20.6, -5.4, 150, 1], [25.9, -3.4, 190, 1], [17.2, -1.5, 175, 1], [18.2, 5.0, 170, 1]]],
	skypits = [[21, 1.75, 22.6], [11, 0.6, 19], 0.40, 72.0, [[11.5, 24.5, -70, 1]]],
	court = [[-11.8, 1.75, 2.6], [6, 3.0, -0.4], 0.40, 74.0, [[-4.5, 0, 90, 2]]],
	bed = [[4.4, 1.75, 4.2], [9.8, 1.9, 0.2], 0.40, 66.0, []],
	casket = [[-25.0, 1.75, -21.6], [-27, 0.7, -25], 0.40, 60.0, []],
	altar = [[-3.2, 1.75, 7.5], [8.5, 2.2, -0.6], 0.40, 66.0, []],
	night = [[-53, 1.75, 5.5], [-30, 4.6, 0], 0.90, 62.0, [[-39, -3.0, 90, 1], [-39.5, 3.2, 80, 1]]],
}
const FACES := ["wall_a", "wall_a", "wall_a", "wall_b", "wall_c", "wall_a", "wall_d", "wall_a"]
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]   ## north, and on to the left
static func dice(c: int, r: int, of: int) -> int: return absi(hash(Vector3i(c, r, 7))) % of
static func put(o: Dictionary, n: String, p: Vector2, turn: float, y := 0.0, k := Vector3.ONE) -> void:
	if not o.has(n): o[n] = []
	o[n].append(Transform3D(Basis(Vector3.UP, turn * PI * 0.5) * Basis.from_scale(k), Vector3(p.x, y, p.y)))
## How many tiles to the nearest wall, up to 3: the ceiling climbs with it.
static func deep(id: String, c: int, r: int) -> int:
	for w in range(1, 3): for b in range(-w, w + 1): for a in range(-w, w + 1): if Keeps.at(id, c + a, r + b) in ["#", " ", "D"]: return w
	return 3
## -> {model: [where each stands]}, and under "keeps/fire" where the flames are.
static func lay(id: String) -> Dictionary:
	var o := {}
	for r in Keeps.N:
		for c in Keeps.N:
			var k := Keeps.at(id, c, r); var p := Keeps.spot(c, r); var d := dice(c, r, 840)
			if k == " ": continue
			if k == "#": _wall(o, id, c, r, d); continue
			var roof := Keeps.roofed(id, c, r); var lift := 0.7 * (deep(id, c, r) - 1)
			if k == "~":
				put(o, "keeps/slime", p, d % 4)
				for s in 4: if not Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y) in ["~"]: put(o, "keeps/brink", p, s)
			elif Keeps.at(id, c + (1 if c < 8 else 0), r) != " ": put(o, "keeps/floor_b" if d % (9 if roof else 3) == 0 else "keeps/floor_a", p, d % 4)
			if roof and k != "D": put(o, "keeps/roof_gap" if d % 23 == 0 and lift > 0.0 else "keeps/roof", p, d % 4, lift)
			if roof and k != "D" and r % 3 == 0: put(o, "keeps/beam", p, 0.0, lift)
			for i in 4: if Keeps.at(id, c + SIDES[i].x, r + SIDES[i].y) == "#" and Keeps.at(id, c + SIDES[(i + 1) % 4].x, r + SIDES[(i + 1) % 4].y) == "#": put(o, "keeps/post", p + Vector2(SIDES[i] + SIDES[(i + 1) % 4]) * 1.04, 0.0)
			if k == "P" and roof: put(o, "keeps/pillar", p, 0.0, 0.0, Vector3(1.0, (5.25 + lift) / 5.25, 1.0))
			elif k == "P": put(o, "keeps/horn", p, 1.0 if p.x < Keeps.spot(17, 0).x else -1.0)
			elif k == "f": _fire(o, id, c, r)
			elif k == "c": put(o, "keeps/casket", p, _away(id, c, r))
	for q: Array in Keeps.pairs(id, "D"): put(o, "keeps/door", q[0], 0.0 if q[1] else 1.0)
	for q: Array in Keeps.pairs(id, "G"): put(o, "keeps/door", q[0], 1.0); put(o, "camps/gate", q[0] + Vector2(-2.1, 0), 1.0)
	for q: Array in Keeps.pairs(id, "I"): put(o, "keeps/door", q[0], 1.0); put(o, "keeps/leaf", q[0], 1.0); put(o, "keeps/bar", q[0], 1.0, 1.55); put(o, "keeps/bar", q[0], 1.0, 3.25)
	for q: Array in Keeps.pairs(id, "A"): put(o, "camps/altar", q[0], 1.0)
	for q: Array in Keeps.pairs(id, "a"):
		var door: Array = Keeps.cell(id); var s := 0; for i in 4: if (door[0] - q[0]).normalized().dot(Vector2(SIDES[i])) > 0.9: s = i
		put(o, "keeps/bonds", q[0], s); for e in [-1.0, 1.0]: put(o, "keeps/grate", door[0] + Vector2(SIDES[s]).orthogonal() * -1.76 * e, s + (0.0 if e > 0.0 else 2.0))
	for q: Array in Keeps.PROPS[id]: put(o, "keeps/" + q[0], Keeps.spot(q[1], q[2]), q[3], q[4] if q.size() > 4 else 0.7 * (deep(id, roundi(q[1]), roundi(q[2])) - 1) if q[0] == "chain" else 0.0, Vector3.ONE * (q[5] if q.size() > 5 else 1.0))
	return o
static func _away(id: String, c: int, r: int) -> int:   ## the side that looks away from a wall, or -1
	for s in 4: if Keeps.at(id, c - SIDES[s].x, r - SIDES[s].y) == "#": return s
	return -1
static func _fire(o: Dictionary, id: String, c: int, r: int) -> void:
	var s := _away(id, c, r); var p := Keeps.spot(c, r)
	if s < 0 or not Keeps.roofed(id, c, r): put(o, "keeps/hearth", p, 0.0); put(o, "keeps/fire", p, 0.0, 2.10, Vector3(1.35, 1.25, 1.35)); return
	put(o, "keeps/wallfire", p, s); put(o, "keeps/fire", p - Vector2(SIDES[s]) * 0.38, 0.0, 2.72, Vector3.ONE * 0.75)
static func _wall(o: Dictionary, id: String, c: int, r: int, d: int) -> void:
	var p := Keeps.spot(c, r); var open := []; var out := false; var under := false
	for s in 4: var n := Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y); open.append(n != "#"); out = out or n == " "; under = under or n != "#" and n != " " and Keeps.roofed(id, c + SIDES[s].x, r + SIDES[s].y) or n in ["D", "G", "I"]
	var torn: bool = not under and open[0] == open[2] and open[1] == open[3] and open[0] != open[1] and d % 5 == 0
	if not torn: put(o, "keeps/cap", p, d % 4)
	for s in 4:
		if not open[s]: continue
		var n := Keeps.at(id, c + SIDES[s].x, r + SIDES[s].y); put(o, "keeps/wall_torn" if torn else "keeps/" + (FACES[(d + s) % 8] if n != " " else ["wall_a", "wall_a", "wall_c"][d % 3]), p, s)
		if open[(s + 1) % 4]: put(o, "keeps/post", p + (Vector2(SIDES[s]) + Vector2(SIDES[(s + 1) % 4])) * 0.88, 0.0)
		if n == " " and (c + r) % 3 == 0 and not torn and absf(p.y) > 8.0: put(o, "keeps/horn", p, s)

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var id := "og"; var out: String = a[0]; var L := lay(id); var open := OS.get_environment("OPEN") != ""; if open: _opened(L)
	var draws := 0; var tris := 0; var corners := 0; var kinds := 0
	for n: String in L:
		var m_ := n + "_far" if OS.get_environment("FAR") != "" and ResourceLoader.exists("res://assets/models/%s_far.glb" % n) else n
		for q: Dictionary in Mats.model(m_):
			var mesh: Mesh = q.mesh
			for i in mesh.get_surface_count(): if Mats.kind(mesh.surface_get_material(i)) == "house": var h: ShaderMaterial = mesh.surface_get_material(i).duplicate(); h.set_shader_parameter("tint", Data.HOUSES[0].color); mesh.surface_set_material(i, h)
			var mm := Mats.multi(mesh, L[n].size()); add_child(mm); if n.contains("roof") or n in ["keeps/beam", "keeps/chain"]: mm.add_to_group("roof")
			draws += mesh.get_surface_count(); kinds += 1
			for i in L[n].size(): mm.multimesh.set_instance_transform(i, L[n][i] * q.xf * (Transform3D(Basis(Vector3.RIGHT, deg_to_rad(105.0)), Vector3.ZERO) if open and q.name == "lid" else Transform3D.IDENTITY)); mm.multimesh.set_instance_custom_data(i, Color(0, 1, fmod(i * 0.618, 1.0), 0))
			if n == "keeps/fire": mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mm.multimesh.visible_instance_count = L[n].size(); for i in mesh.get_surface_count(): var ar := mesh.surface_get_arrays(i); corners += ar[Mesh.ARRAY_VERTEX].size() * L[n].size(); tris += (ar[Mesh.ARRAY_INDEX].size() / 3) * L[n].size()
	print("LOOK %d kinds of mesh, %d draws, %d pieces, %d corners, %d triangles, %d fires" % [kinds, draws, L.values().reduce(func(s, v): return s + v.size(), 0), corners, tris, L["keeps/fire"].size()])
	var lamps := []
	for i in L["keeps/fire"].size():
		var t: Transform3D = L["keeps/fire"][i]
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.62, 0.32); l.omni_range = 15.0; l.omni_attenuation = 1.1; l.light_energy = 5.0; l.light_specular = 0.4; l.position = t.origin + Vector3.UP * (1.6 if t.basis.y.length() > 1.0 else 0.7)   # over the tusks of a hearth, or they shade half the chamber
		add_child(l); lamps.append(l)
	for q: Array in Keeps.pairs(id, "a"): var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.93, 0.78); l.omni_range = 13.0; l.light_energy = 5.0; l.position = Vector3(q[0].x, 2.6, q[0].y - 0.9); add_child(l); lamps.append(l); var st := MeshInstance3D.new(); var cy := CapsuleMesh.new(); cy.radius = 0.36; cy.height = 2.4; st.mesh = cy; st.material_override = Mats.slot("holy"); st.position = Vector3(q[0].x, 1.26, q[0].y); add_child(st)   # somebody else models the angel: this only stands in for its height and light
	var sky := SkyView.new(); add_child(sky); sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 130.0; var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.far = 3000.0
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); g.mesh = pm; var m: ShaderMaterial = Mats.slot("stem").duplicate(); for k in ["tint", "tint2", "through"]: m.set_shader_parameter(k, Color("4aa866"))
	m.set_shader_parameter("rough", 1.0); g.material_override = m; add_child(g); var figs := Figures.new(); add_child(figs)
	var ly := CanvasLayer.new(); ly.layer = 0; add_child(ly); var post := ColorRect.new(); var ps := ShaderMaterial.new(); ps.shader = load("res://shaders/post.gdshader"); ps.set_shader_parameter("noise_t", Mats.tex("noise")); post.material = ps; post.set_anchors_preset(Control.PRESET_FULL_RECT); ly.add_child(post)
	var qm := QuadMesh.new(); var im := ShaderMaterial.new(); im.shader = load("res://shaders/ink.gdshader"); im.set_shader_parameter("noise_t", Mats.tex("noise")); im.render_priority = -128; qm.material = im; var ink := MeshInstance3D.new(); ink.mesh = qm; ink.extra_cull_margin = 16384.0; ink.position.z = -1.0; cam.add_child(ink)
	for v: String in a.slice(1) if a.size() > 1 else VIEWS.keys():
		var q: Array = VIEWS[v]; cam.fov = q[3]; cam.position = Vector3(q[0][0], q[0][1], q[0][2]); cam.look_at(Vector3(q[1][0], q[1][1], q[1][2])); sky.clock = q[2]; get_tree().set_group("roof", "visible", v != "plan"); var F := []; for f in q[4]: F.append([figs.nat.spawn(f[3], 1.0), f])
		var t := Keeps.tile(Vector2(q[0][0], q[0][2])); var within := Keeps.inside(Keeps.at(id, t.x, t.y)) and Keeps.roofed(id, t.x, t.y); lamps.sort_custom(func(x, y): return x.position.distance_to(cam.position) < y.position.distance_to(cam.position))
		for i in lamps.size(): lamps[i].visible = i < 14; lamps[i].shadow_enabled = i < 6
		for k in 4 if v != (a[1] if a.size() > 1 else "above") else 9:   # the sky lights the scene only after some frames
			for f in F: figs.nat.put(f[0], Vector3(f[1][0], 0, f[1][1]), -deg_to_rad(f[1][2]), -deg_to_rad(f[1][2]), Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
			figs.update(0.05, cam.position); sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; sky.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; sky._last = -1.0; sky.update()
			if within: _shade(sky)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_window().get_texture().get_image().save_png("%s%s.png" % [out, v]); print("LOOK ", v); for f in F: figs.nat.put(f[0], Vector3(0, -50, 0), 0, 0, Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
	get_tree().quit()
static func _opened(L: Dictionary) -> void:
	L["keeps/bonds_broken"] = L["keeps/bonds"]; for n in ["keeps/bonds", "keeps/bar"]: L.erase(n)
	for i in L["keeps/leaf"].size(): L["keeps/leaf"][i].origin.y = -4.65
	for i in L["keeps/grate"].size(): L["keeps/grate"][i].basis = L["keeps/grate"][i].basis * Basis(Vector3.UP, deg_to_rad(-96.0 if i % 2 == 0 else 96.0))
## Under a roof the sky gives almost nothing. SkyView knows only the open air and the closed hold of the ark, so this is what the keep still asks of it.
func _shade(sky: SkyView) -> void:
	if OS.get_environment("RAW") != "": return
	sky._last = -1.0; sky.update(); var e := sky.env; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.50, 0.95); e.ambient_light_energy = 0.26; e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; e.tonemap_exposure = 0.85; e.ssao_enabled = true
