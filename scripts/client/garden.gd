class_name Garden
extends Node3D
## What grows in Eden, what stands in it, and the water. Land that has been used up (`waste`: x, z, reach, border) is bare, its trees are dead.
var w: World; var waste: Array = []; var rng := RandomNumberGenerator.new(); var water := MeshInstance3D.new(); var level := -99.0; var last := Transform3D(); var clear: Array = []   ## clear: [x, z, r] nothing grows
func left(p: Vector2) -> float:
	var g := 1.0
	for q in waste: g = minf(g, smoothstep(-0.5, 1.0, (p.distance_to(Vector2(q[0], q[1])) - q[2]) / q[3]))
	return g
func soak(m: ShaderMaterial) -> void: m.set_shader_parameter("waste_n", waste.size()); var a := PackedVector4Array(); for q in waste: a.append(Vector4(q[0], q[1], q[2], q[3])); a.resize(8); m.set_shader_parameter("waste", a)
func plant(world: World, mid: Vector2, o: Dictionary) -> void:
	w = world; rng.seed = o.get("seed", 5); waste = o.get("waste", []); clear = o.get("clear", []); soak(w.tv.mat); for l in w.tv.lying: if l[3] != 0: l[0].visible_instance_count = 0
	var hs := []; for i in 1600: var a := i * 2.39996; var r := sqrt(i / 1600.0) * 420.0; hs.append(w.terrain.height(mid.x + cos(a) * r, mid.y + sin(a) * r))
	hs.sort(); level = hs[int(1600 * float(o.get("water", 0.16)))]; var pm := PlaneMesh.new(); pm.size = Vector2(6000, 6000); water.mesh = pm; water.position = Vector3(0, level, 0); var m := ShaderMaterial.new(); m.shader = load("res://shaders/river.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); soak(m); water.material_override = m; water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(water); water.visible = o.get("water", 0.16) > 0.0
	for q in o.get("stand", []): stand(q[0], Vector2(q[1], q[2]), q[3] if q.size() > 3 else 0.0, q[4] if q.size() > 4 else 1.0, q[5] if q.size() > 5 else 0.0)
	var T := {}; var at: Vector2 = o.get("near", mid)
	for i in int(o.get("trees", 420)):
		var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * 460.0; var c := mid + Vector2.from_angle(a) * r; var stand_n := rng.randi_range(2, 6)
		for k in stand_n:
			var p := c + Vector2(rng.randfn(), rng.randfn()) * 9.0; var g := left(p)
			if not ok(p, 0.86) or p.distance_to(at) < float(o.get("open", 14.0)): continue
			var n: String = ("deadtree" if g < 0.55 else ["cypress", "olive", "cypress", "pomegranate", "olive"][(i + (k & 1)) % 5]); if g < 0.55 and rng.randf() < 0.80: continue
			var s := rng.randf_range(0.75, 1.35) * (1.5 if n == "cypress" else 1.25); put(T, n, p, s, 64.0)
			if p.distance_to(at) < 160.0: w.statics.append([n, last])
	for i in int(o.get("grass", 26000)):
		var r := pow(rng.randf(), 0.72) * 95.0; var p := at + Vector2.from_angle(rng.randf() * TAU) * r; if left(p) < 0.62 or not ok(p, 0.80): continue
		var f := sin(p.x * 0.11) * sin(p.y * 0.13 + 1.0) + sin(p.x * 0.031 + p.y * 0.027); var n := "tuft" if r < 26.0 else "tuftfar"; var x := rng.randf()
		if f > 0.75 and x < 0.16: n = "lily"
		elif f < -0.8 and x < 0.14: n = "lilywhite"
		elif absf(f) < 0.16 and x < 0.10 and r > 5.0: n = "sunflower"
		put(T, n, p, rng.randf_range(0.7, 1.3) * (0.62 if n.begins_with("tuft") else (0.85 if n == "sunflower" else 1.0)) * (1.0 + r * 0.008), 48.0)
	for k in T:
		var L: Array = T[k]; var mm := Mats.multi(Mats.model(k.get_slice("/", 0))[0].mesh, L.size(), false); for i in L.size(): mm.multimesh.set_instance_transform(i, L[i])
		mm.multimesh.visible_instance_count = L.size(); if k.begins_with("tuft"): mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mm)
func ok(p: Vector2, flat: float) -> bool:
	for q in clear: if p.distance_to(Vector2(q[0], q[1])) < q[2]: return false
	return w.terrain.height(p.x, p.y) > level + 0.25 and not w.terrain.is_rock(p.x, p.y) and w.terrain.normal(p.x, p.y).y > flat
func put(T: Dictionary, n: String, p: Vector2, s: float, cell: float) -> void:
	var k := "%s/%d,%d" % [n, floori(p.x / cell), floori(p.y / cell)]; if not T.has(k): T[k] = []
	last = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), Vector3(p.x, w.terrain.height(p.x, p.y) - 0.03, p.y)); T[k].append(last)
func stand(n: String, p: Vector2, yaw: float, s: float, up: float, rays := true) -> Node3D:
	var x := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(p.x, w.terrain.height(p.x, p.y) + up, p.y)); var d := Mats.node(n); d.transform = x; add_child(d); if rays: w.statics.append([n, x])
	return d
