class_name WonderView extends Node3D
## What the four wonders look and sound like: waters that stand as walls, a rock that gives water, a cloud that goes with the crew. It draws what
## features/wonders.gd knows and decides nothing. `step` is called once for every picture of the world that is drawn.

const D := Data.WONDERS
const PARTS := 1.6; const SHUTS := 0.8                  ## seconds until the road is open, and until the waters are back
const FALLS := 8.0                                      ## seconds before they return in which the walls shake
const STEP := 0.75; const REACH := 2.4                  ## metres between two ribs of a wall, and how far it leans over the river behind it
const RIB := [Vector2(0.0, -1.0), Vector2(0.10, -0.6), Vector2(0.20, -0.25), Vector2(0.12, 0.35), Vector2(-0.10, 0.75), Vector2(0.12, 1.0), Vector2(0.65, 0.82), Vector2(1.45, 0.34), Vector2(REACH, -0.12)]   ## out from the wall, and height: below 0 of the depth there, above of the crest, the last one in metres
const HIGH := 13.0; const PUFFS := 64; const CANOPY := 44  ## metres over the ground, and how many puffs lie as a roof. The others stand on it as a pillar
const ROSE := 1.4                                       ## seconds until the rock stands
var w: World; var open := 0.0; var _heap := MeshInstance3D.new(); var _mat := ShaderMaterial.new(); var _ends: Array = []; var _hole := ArrayMesh.new(); var _calm: Mesh; var _calm_roof: Mesh
var cloud := MultiMeshInstance3D.new(); var _puff := ShaderMaterial.new(); var _lamp := OmniLight3D.new(); var _grown := 0.0; var _over := Vector3.INF
var rock: Node3D; var _rose := 0.0; var _stands := Vector2.INF; var _row := []; var _bare := []; var _spill := 0.0; var _way := 0.0

func _init(world: World) -> void:
	w = world; _mat.shader = load("res://shaders/heap.gdshader"); _mat.set_shader_parameter("noise_t", Mats.tex("noise")); _mat.set_shader_parameter("wide", D.waters.wide); _heap.material_override = _mat; _heap.visible = false; add_child(_heap)
	_puff.shader = load("res://shaders/cloud.gdshader"); _puff.set_shader_parameter("noise_t", Mats.tex("noise")); var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 28; ball.rings = 14
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = ball; mm.instance_count = PUFFS; cloud.multimesh = mm; cloud.material_override = _puff; cloud.custom_aabb = AABB(Vector3(-34, -4, -34), Vector3(68, 64, 68)); cloud.visible = false; add_child(cloud); _lay_puffs()
	_lamp.light_color = Color(1.0, 0.70, 0.40); _lamp.omni_range = 34.0; _lamp.omni_attenuation = 0.8; _lamp.light_specular = 0.2; _lamp.position.y = 8.0; _lamp.visible = false; cloud.add_child(_lamp)

# ---------------------------------------------------------------- the waters
func step(dt: float) -> void:
	var on: Dictionary = w.feature("wonders").on_; _waters(dt, on.get("waters", {})); _rock(dt, on.get("rock", {})); _cloud(dt, on.get("cloud", {}))
func _waters(dt: float, r: Dictionary) -> void:
	if r and (_ends.is_empty() or _ends[0] != r.a or _ends[1] != r.b): _raise(r.a, r.b); Sfx.play("thunder", _heap.position, 0.8)
	if _ends.is_empty(): return
	var wide: float = D.waters.wide; var was := open; open = move_toward(open, wide if r else 0.0, dt * wide / (PARTS if r else SHUTS)); var left: float = r.t if r else 0.0
	var k := open / wide; _mat.set_shader_parameter("shake", 1.0 - smoothstep(FALLS * 0.4, FALLS, left)); _mat.set_shader_parameter("blood", w.feature("plagues").view.red_at((_ends[0] + _ends[1]) * 0.5))
	if open == was and open > 0.0: return
	_mat.set_shader_parameter("open", open); _mat.set_shader_parameter("rise", smoothstep(0.0, 0.8, k)); _part(open)
	var l: float = _ends[0].distance_to(_ends[1]); _spill += dt * l * 0.9
	while _spill > 1.0:   # it splashes along the whole way
		_spill -= 1.0; var s := -1.0 if randf() < 0.5 else 1.0; var q := _heap.transform * Vector3(s * open, 0.0, randf() * l); if w.terrain.wet(q.x, q.z): w.fx.burst("splash" if randf() < 0.4 else "spray", q + Vector3.UP * randf_range(0.0, 0.9))
	if not r and was == wide: Sfx.play("splash", _heap.transform * Vector3(0, 0, l * 0.5), 1.0, 0.6); w.player.trauma = maxf(w.player.trauma, 0.5 * smoothstep(60.0, 10.0, w.player.pos.distance_to(_heap.transform * Vector3(0, 0, l * 0.5))))
	if open == 0.0: _ends = []; _heap.visible = false
## The road is as wide as it is seen: for feet, for the eye under water, for the river's picture and for what swims in it.
func _part(half: float) -> void:
	var g := w.garden; if half <= 0.0: w.road = []; g.nat.part(Vector2.ZERO, Vector2.ZERO, 0.0); g.water.mesh = _calm; w.depths.roof.mesh = _calm_roof; g.water.rotation.y = 0.0; w.depths.roof.rotation.y = 0.0; _place(Vector3(0, g.water.position.y, 0)); return
	if w.road.is_empty(): _calm = g.water.mesh; _calm_roof = w.depths.roof.mesh; g.water.mesh = _hole; w.depths.roof.mesh = _hole; g.nat.part(_ends[0], _ends[1], D.waters.wide); g.water.rotation.y = _heap.rotation.y; w.depths.roof.rotation.y = _heap.rotation.y; _place(_heap.position)
	w.road = [_ends[0], _ends[1], half]; _cut(half + REACH - 0.7, _ends[0].distance_to(_ends[1]))
func _place(at: Vector3) -> void: w.garden.water.position = at; w.depths.roof.position = Vector3(at.x, w.depths.roof.position.y, at.z)
## The river's surface with a hole in it, as x and z of the road: along z from 0 to l.
func _cut(half: float, l: float) -> void:
	const FAR := 3500.0; var e := REACH - 0.7; var o := [Vector2(-FAR, -FAR), Vector2(FAR, -FAR), Vector2(FAR, l + FAR), Vector2(-FAR, l + FAR)]; var i := [Vector2(-half, -e), Vector2(half, -e), Vector2(half, l + e), Vector2(-half, l + e)]
	var v := PackedVector3Array(); var n := PackedVector3Array(); for q: Vector2 in o + i: v.append(Vector3(q.x, 0, q.y)); n.append(Vector3.UP)
	var f := PackedInt32Array(); for k in 4: var m := (k + 1) % 4; f.append_array([k, m, 4 + k, m, 4 + m, 4 + k])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = f; _hole.clear_surfaces(); _hole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
## One ring of wall round the road from a to b, for its full width. Where the land is higher than the river it lies in the ground.
func _raise(a: Vector2, b: Vector2) -> void:
	if not _ends.is_empty(): _part(0.0); open = 0.0
	_ends = [a, b]; var d := b - a; _heap.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(a.x, w.garden.level, a.y)); _heap.mesh = _ring(d.length(), D.waters.wide, _deep); _heap.visible = true
func _deep(x: float, z: float) -> float: var q := _heap.transform * Vector3(x, 0, z); return w.garden.level - w.terrain.height(q.x, q.z)
## deep: how far the bed lies below the surface at (x, z).
func _ring(l: float, wide: float, deep: Callable) -> ArrayMesh:
	var path := []   # [share of the width, along, out]
	var n := maxi(2, ceili(l / STEP)); var m := ceili(wide * 2.0 / STEP)
	for i in n + 1: path.append([1.0, l * i / n, Vector2(1, 0)])
	for i in range(1, 4): path.append([1.0, l, Vector2.from_angle(i * PI / 8.0)])
	for i in m + 1: path.append([1.0 - 2.0 * i / m, l, Vector2(0, 1)])
	for i in range(1, 4): path.append([-1.0, l, Vector2.from_angle(PI * 0.5 + i * PI / 8.0)])
	for i in n + 1: path.append([-1.0, l * (n - i) / n, Vector2(-1, 0)])
	for i in range(1, 4): path.append([-1.0, 0.0, Vector2.from_angle(PI + i * PI / 8.0)])
	for i in m + 1: path.append([-1.0 + 2.0 * i / m, 0.0, Vector2(0, -1)])
	for i in range(1, 5): path.append([1.0, 0.0, Vector2.from_angle(PI * 1.5 + i * PI / 8.0)])
	var t := SurfaceTool.new(); t.begin(Mesh.PRIMITIVE_TRIANGLES); var run := 0.0; var was := Vector2.INF; var R := RIB.size()
	for p in path:
		var x: float = p[0] * wide; var z: float = p[1]; var o: Vector2 = p[2]; var dp := maxf(maxf(deep.call(x, z), deep.call(x + o.x, z + o.y)), -0.6); var foot: float = maxf(dp, -0.6) + 0.5; var crest := clampf(dp * 0.45, 0.0, 1.1)
		var here := Vector2(x, z) + o * 0.5; if was.is_finite(): run += was.distance_to(here)
		was = here
		for i in R:
			var q: Vector2 = RIB[i]; var y := q.y * (foot if i == 0 else dp) if q.y < 0.0 else q.y * crest
			if i == R - 1: y = q.y
			t.set_uv(Vector2(run, float(i) / R)); t.set_uv2(Vector2(p[0], dp)); t.set_smooth_group(0); t.add_vertex(Vector3(x + o.x * q.x, y, z + o.y * q.x))
	for k in path.size() - 1: for i in R - 1: var c := k * R + i; for j: int in [c, c + 1, c + R, c + 1, c + R + 1, c + R]: t.add_index(j)
	t.generate_normals(); return t.commit()
## The sound of it, for `Sfx.scene`: [metres, where], or [].
func heard(c: Vector3) -> Array:
	var best := []; if not w.road.is_empty():
		for s: float in [-1.0, 1.0]: var l: float = _ends[0].distance_to(_ends[1]); var q := _heap.transform.affine_inverse() * c; var p := _heap.transform * Vector3(s * open, clampf(q.y, -3.0, 0.5), clampf(q.z, 2.0, maxf(2.0, l - 2.0))); var d := p.distance_to(c); if not best or d < best[0]: best = [d, p]
	if rock and _stands.is_finite(): var d := rock.position.distance_to(c); if not best or d < best[0]: best = [d, rock.position + Vector3.UP * 0.4]
	return best

# ---------------------------------------------------------------- the rock
func _rock(dt: float, r: Dictionary) -> void:
	var at: Vector2 = r.get("at", Vector2.INF); if at != _stands: _set_rock(at, r)
	if not _stands.is_finite(): return
	if _rose < 1.0:
		_rose = minf(1.0, _rose + dt / ROSE); rock.position.y = w.terrain.height(at.x, at.y) - 0.08 - 2.8 * pow(1.0 - _rose, 2.0); w.player.trauma = maxf(w.player.trauma, 0.25 * smoothstep(25.0, 4.0, w.player.pos.distance_to(rock.position)))
		if _rose == 1.0: w.fx.burst("splash", _lip()); Sfx.play("splash", _lip(), 0.7)
	_spill += dt; if _spill > 0.45 and _rose == 1.0 and w.cam_pos().distance_to(rock.position) < 30.0: _spill = 0.0; w.fx.burst("drip", _lip())
func _lip() -> Vector3: return rock.transform * Vector3(0, 0.25, -0.75)
func _set_rock(at: Vector2, r: Dictionary) -> void:
	if _stands.is_finite(): w.statics.erase(_row); w.fac.keep_out.erase(_bare); w.garden.unroot(_stands); w.fx.burst("land", rock.position)
	_stands = at; if rock: rock.visible = at.is_finite()
	if at.is_finite():
		if rock == null: rock = Mats.node("horeb"); add_child(rock)
		rock.transform = Transform3D(Basis(Vector3.UP, r.yaw + PI), w.terrain.at(at) + Vector3.DOWN * 0.08); _row = ["horeb", rock.transform]; w.statics.append(_row); _bare = [at, D.rock.room, "Nothing may stand by the rock"]; w.fac.keep_out.append(_bare); w.garden.root(at, 0.0, 3); _rose = 1.0 if r.t < D.rock.last - 5.0 else 0.0
		if _rose < 1.0: Sfx.play("thunder", rock.position, 0.6); w.fx.burst("land", rock.position)
	if w.rt: w.rt._rocks.clear(); w.rt._key = []   # what stands still is told to the rays only once
## Where somebody of radius r ends up who comes to p.
func round(p: Vector2, r: float) -> Vector2:
	if not _stands.is_finite(): return p
	var m := rock.transform * Vector3(0, 0, 0.35); var o := Vector2(m.x, m.z); var d := p - o; var n := d.length(); return p if n >= 1.25 + r else o + (d / n if n > 0.01 else Vector2.RIGHT) * (1.25 + r)

# ---------------------------------------------------------------- the cloud
func _lay_puffs() -> void:
	var g := RandomNumberGenerator.new(); g.seed = 13; var wide: float = D.cloud.wide - 5.0
	for i in PUFFS:
		var roof := i < CANOPY; var u := (i + 0.5) / CANOPY if roof else float(i - CANOPY) / (PUFFS - CANOPY); var a := i * 2.39996; var r := sqrt(u) * wide if roof else (3.6 - 2.0 * u + 5.0 * maxf(0.0, u - 0.7)) * sqrt(g.randf()); var s := lerpf(7.0, 4.6, u) * g.randf_range(0.9, 1.12) if roof else lerpf(6.0, 4.4, u) * g.randf_range(0.9, 1.15)
		var at := Vector3(cos(a) * r, 2.6 * (1.0 - u) + g.randf_range(-0.6, 0.6) if roof else 4.0 + u * 40.0, sin(a) * r); cloud.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3(s, s * (0.52 if roof else 0.86), s)), at)); cloud.multimesh.set_instance_custom_data(i, Color(g.randf(), u * 0.6 if roof else 0.4 + u * 0.6, 0.25 if roof else 1.0, 0.0))
func _cloud(dt: float, r: Dictionary) -> void:
	_grown = move_toward(_grown, float(not r.is_empty()), dt / (2.5 if r else 4.0)); cloud.visible = _grown > 0.0; if _grown == 0.0: _over = Vector3.INF; return
	if r:
		var q: Vector2 = r.at; var p := Vector2.INF; if r.get("by", 0) == w.my_id: p = w.player.p2()
		elif w.ents.people.has(r.get("by", 0)): var o: Dictionary = w.ents.people[r.by]; if o.has("at"): p = Vector2(o.at.x, o.at.z)
		if p.is_finite(): q = q.move_toward(p, maxf(0.0, D.cloud.speed * 0.8))   # as near to who leads it as it can have come since the host said where it was
		var to := Vector3(q.x, maxf(w.terrain.height(q.x, q.y), w.garden.level) + HIGH, q.y); if not _over.is_finite() or _over.distance_to(to) > 200.0: _over = to
		_over = _over.lerp(to, 1.0 - exp(-dt * 1.6))
	cloud.position = _over; _puff.set_shader_parameter("grown", _grown); var aloft: bool = w.player.overview or w.cam_pos().y > _over.y + 6.0 and Vector2(w.cam_pos().x - _over.x, w.cam_pos().z - _over.z).length() < 30.0
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if aloft else GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # who looks down from above it sees the ground
	_lamp.light_energy = 2.2 * w.sky.dark * _grown * (0.92 + 0.08 * sin(Net.ms() * 0.006)); _lamp.visible = _lamp.light_energy > 0.02

func leave() -> void: if not _ends.is_empty(): _part(0.0)
## Behind the loading cover: each once, as it will be drawn.
func warm(stand: Node3D) -> void:
	var h := MeshInstance3D.new(); h.mesh = _ring(6.0, 2.0, func(_x: float, _z: float) -> float: return 1.0); h.material_override = _mat; h.scale = Vector3.ONE * 0.05; stand.add_child(h)
	var c := MultiMeshInstance3D.new(); c.multimesh = cloud.multimesh; c.material_override = _puff; c.scale = Vector3.ONE * 0.01; stand.add_child(c); var l: OmniLight3D = _lamp.duplicate(); l.visible = true; l.light_energy = 0.02; stand.add_child(l)
