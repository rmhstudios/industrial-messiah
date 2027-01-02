extends Feature
## Visions as they are seen: the light in the open, the five things it shows, and what stands there afterwards. The rules are in scripts/sim/parts/visions.gd.
## Everything is made while loading, hidden, and stands about the origin of `_set`: whoever kneels is there, what they see lies towards -Z. While it lasts the
## world draws back behind `_veil`, so each vision has a sky of its own, whatever the weather does.

const V := Data.VISIONS; const Rules := preload("res://scripts/sim/parts/visions.gd")
const TONES := {gild = "ffc24d", white = "ffe3a0", steel = "d9e4ff", copper = "ff9a5c", dark = "8f86c8", brick = "ff7f5e"}
## Skies: near the ground, above, clouds, the dusk over what is near and how much, from how near to how far the world fades, stars.
const SKIES := {bones = ["a08088", "2f2238", "6f5a68", "20101f", 0.42, Vector2(34, 58), 0.0], wheels = ["3f3f8e", "0d1040", "c97f4a", "100f2c", 0.55, Vector2(30, 56), 1.0], statue = ["b8402f", "34102e", "dd6448", "2a0c1a", 0.55, Vector2(40, 74), 0.0],
	writing = ["2e161e", "120a18", "3c1d22", "140812", 0.62, Vector2(12, 26), 0.0], ladder = ["cda88a", "5f64a4", "e6d2b8", "2e2342", 0.45, Vector2(30, 60), 0.35]}
const FORE := ["wheels", "statue", "ladder"]   ## nothing of the world stands before these: they are seen, not there
const FREE := 22.0   ## metres before it where nothing should stand
const PITCH := {bones = -0.05, wheels = 0.26, statue = 0.31, writing = 0.06, ladder = 0.24}
const BONES := ["pelvis", "chest", "skull", "upperarm", "upperarm", "forearm", "forearm", "thigh", "thigh", "shin", "shin", "spear", "shield"]
const RANKS := Vector2i(13, 8); const STEPS := 150; const ANGELS := 12; const HIGH := 13.0; const BIG := 2.1; const FAR := -52.0   ## the wheels hang, the statue's size and how far off
const FOUND := 25.0   ## seconds the jars stand there after they were dug up

var now := {}                      ## what the part says
var kind := ""; var t := 0.0; var where := Vector3.ZERO; var _fade := 0.0; var _gone := false   ## which is seen, for how long, and whether it breaks off
var _set: Node3D; var _all := {}; var _mats := {}; var _veil: MeshInstance3D; var _vm: ShaderMaterial; var _lamp: OmniLight3D; var _bits := {}; var _sound: AudioStreamPlayer
var _glows: Array[ShaderMaterial] = []; var _way := Vector2.UP; var _bare: Array[Vector3i] = []; var _turned := [0.0, 0.0, 0.0]; var _time := 0.0
var _light: Node3D; var _shines: Array[Node3D] = []; var _jars: Node3D; var _stone: Node3D; var _found := 0.0; var _known := Vector3.ZERO; var _glow_: OmniLight3D

# ---------------------------------------------------------------- made while loading
func _ready() -> void:
	_set = Node3D.new(); _set.visible = false; add_child(_set)
	_vm = _mat("vision_veil", 40); _veil = MeshInstance3D.new(); var q := QuadMesh.new(); q.material = _vm; _veil.mesh = q; _veil.extra_cull_margin = 16384.0; _veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _veil.visible = false; add_child(_veil)
	_lamp = _omni(self, 30.0); _glow_ = _omni(self, 12.0); _sound = AudioStreamPlayer.new(); _sound.bus = "Effects"; add_child(_sound)
	_light = Node3D.new(); _light.visible = false; add_child(_light); var r := _light; _bits.shaft = _shaft(r, 0.0, 26.0, 1.5, 0.5, 0.42, 0.75); _bits.orb = _glow(r, Vector3(0, 1.7, 0), 3.4, 0.55); _bits.star = _glow(r, Vector3(0, 1.7, 0), 0.9, 0.9, "fff2cf"); _bits.dust = _motes(r, Vector3(0, 2.4, 0), Vector3(2.2, 2.4, 2.2), 46, {size = 0.045, up = 0.7})
	for i in 3: var s := Node3D.new(); s.visible = false; add_child(s); _glow(s, Vector3(0, 0.5, 0), 2.6, 0.22); _motes(s, Vector3(0, 0.9, 0), Vector3(1.6, 1.0, 1.6), 22, {size = 0.035, up = 0.8}); _shines.append(s)
	_jars = Mats.node("vision_jars"); _stone = Mats.node("vision_stone"); for n: Node3D in [_jars, _stone]: n.visible = false; add_child(n)
	for k: String in Rules.KINDS: var n := Node3D.new(); n.visible = false; _set.add_child(n); _all[k] = n; _mats[k] = []; call("_make_" + k, n, _mats[k])
func warm(stand: Node3D) -> void:
	for o: Node in [_set, _light, _shines[0], _jars, _stone]:
		for g in o.find_children("*", "GeometryInstance3D", true, false) + ([o] if o is GeometryInstance3D else []):
			var c: GeometryInstance3D
			if g is MultiMeshInstance3D: c = MeshInstance3D.new(); c.mesh = g.multimesh.mesh; var m := MultiMeshInstance3D.new(); m.multimesh = g.multimesh; m.material_override = g.material_override; m.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0); m.scale = Vector3.ONE * 0.001; stand.add_child(m)
			else: c = MeshInstance3D.new(); c.mesh = g.mesh
			c.material_override = g.material_override; c.scale = Vector3.ONE * 0.001; stand.add_child(c)
	var v := MeshInstance3D.new(); v.mesh = _veil.mesh; v.extra_cull_margin = 16384.0; stand.add_child(v)
func _mat(sh: String, first: int, over := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % sh); m.render_priority = first; m.set_shader_parameter("noise_t", Mats.tex("noise"))
	for k: String in over: var x: Variant = over[k]; m.set_shader_parameter(k, Color(x) if x is String else x)
	if sh in ["vision_light", "vision_motes"]: _glows.append(m)
	return m
func _omni(n: Node3D, far: float) -> OmniLight3D: var l := OmniLight3D.new(); l.light_color = Color("ffc060"); l.omni_range = far; l.light_specular = 0.2; l.visible = false; n.add_child(l); return l
func _glow(n: Node3D, p: Vector3, size: float, power: float, tone := "ffd07a", first := 60) -> MeshInstance3D: var q := QuadMesh.new(); q.size = Vector2(2, 2); var m := _put(n, q, p); m.material_override = _mat("vision_light", first, {disc = true, power = power, tone = tone}); m.scale = Vector3(size, size, 1.0); return m
func _shaft(n: Node3D, y: float, high: float, r0: float, r1: float, power: float, low := 0.0) -> MeshInstance3D: var c := CylinderMesh.new(); c.height = high; c.bottom_radius = r0; c.top_radius = r1; c.radial_segments = 40; c.rings = 1; c.cap_top = false; c.cap_bottom = false; var m := _put(n, c, Vector3(0, y + high * 0.5, 0)); m.material_override = _mat("vision_light", 58, {power = power, low = low, tone = "ffd07a"}); return m
func _put(n: Node3D, mesh: Mesh, p := Vector3.ZERO) -> MeshInstance3D: var m := MeshInstance3D.new(); m.mesh = mesh; m.position = p; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 8.0; n.add_child(m); return m
func _many(n: Node3D, mesh: Mesh, count: int) -> MultiMesh: var m := Mats.multi(mesh, count); m.multimesh.visible_instance_count = count; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-90, -30, -200), Vector3(180, 200, 260)); n.add_child(m); return m.multimesh
func _motes(n: Node3D, p: Vector3, box: Vector3, count: int, over := {}) -> ShaderMaterial:
	var q := QuadMesh.new(); q.size = Vector2.ONE; over.box = box; var m := _mat("vision_motes", 62, over); q.material = m; var mm := _many(n, q, count); var r := RandomNumberGenerator.new(); r.seed = count
	(n.get_child(-1) as Node3D).position = p; for i in count: mm.set_instance_transform(i, Transform3D()); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	return m
## {part: [mesh, where]} of a model, painted as a vision: each kind of surface as `by` says, over what `over` says.
func _model(n: String, l: Array, over := {}, by := {}, sh := "vision") -> Dictionary:
	var d := {}; var root: Node = (load("res://assets/models/vision_%s.glb" % n) as PackedScene).instantiate(); var paint := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
		if mi.mesh == null or mi.mesh.get_surface_count() == 0: continue
		var mesh: Mesh = mi.mesh.duplicate()
		for i in mesh.get_surface_count():
			var k: String = mi.mesh.surface_get_material(i).resource_name
			if not paint.has(k): var o := {tone = TONES.get(k, TONES.gild)}; o.merge(over, true); o.merge(by.get(k, {}), true); paint[k] = _mat(sh, 50, o); l.append(paint[k])
			mesh.surface_set_material(i, paint[k])
		d[String(mi.name)] = [mesh, mi.position]
	root.free(); return d
func _tell(l: Array, k: String, x: Variant) -> void: for m: ShaderMaterial in l: m.set_shader_parameter(k, x)
static func ease_(x: float) -> float: return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))

func _make_bones(n: Node3D, l: Array) -> void:
	var P := _model("bones", [], {}); _bits.host = []
	var paint := {white = {tone = "ffe9c4", deep = "a5637a", body = 0.96, power = 1.08}, gild = {tone = "ffae3a", deep = "a04a3a", body = 0.9, metal = 0.6}, dark = {tone = "2c1838", edge = "6a3c5c", body = 1.0, power = 0.8}}
	for i in BONES.size():
		var mesh: Mesh = P[BONES[i]][0].duplicate()
		for j in mesh.get_surface_count():
			var k := "white"; for q: String in paint: if mesh.surface_get_material(j).get_shader_parameter("tone") == Color(TONES[q]): k = q
			var o: Dictionary = paint[k].duplicate(); o.part = i; o.grain = 5.0; var m := _mat("vision_bones", 50, o); l.append(m); mesh.surface_set_material(j, m)
		_bits.host.append(_many(n, mesh, RANKS.x * RANKS.y))
	_motes(n, Vector3(0, 1.4, -17), Vector3(17, 1.8, 14), 150, {size = 0.03, up = 1.0, tone = "ffd9a0"}); _bits.breath = _glow(n, Vector3(0, 1.0, -44), 30.0, 0.0, "ffcf9a", 45)
func _make_wheels(n: Node3D, l: Array) -> void:
	var by := {gild = {tone = "e8982a", metal = 0.9, body = 0.97, deep = "7a2c24"}, dark = {tone = "3a2349", edge = "6a3c5c", body = 1.0, power = 0.9}, white = {tone = "fff2cc", body = 0.97}}; var P := _model("wheels", l, {grain = 0.6, tone = "e8982a"}, by); var hang := Node3D.new(); n.add_child(hang); _bits.hang = hang; _bits.rims = []
	for k: String in ["outer", "outer", "inner", "inner"]: var h := Node3D.new(); hang.add_child(h); _put(h, P[k][0]); _bits.rims.append(h)
	_bits.core = _glow(hang, Vector3.ZERO, 3.2, 0.6, "ffe2a0"); _bits.halo = _glow(hang, Vector3.ZERO, 15.0, 0.14); _bits.beam = _shaft(n, -0.3, HIGH, 2.6, 0.9, 0.3, 0.6); _bits.pool = _glow(n, Vector3.ZERO, 5.0, 0.2); _motes(n, Vector3(0, 5, -24), Vector3(4, 5, 4), 90, {size = 0.05, up = 1.5})
	var j := []; var J := _model("jars", j, {grain = 1.2, tone = "ff9c58", deep = "8a3a4a", body = 0.96}, {gold = {tone = "ffc24d", metal = 1.0}, cloth = {tone = "ffe9c8"}}); _bits.jar_mats = j; _bits.jars = _put(n, J.body[0]); (l as Array).append_array(j)
func _make_statue(n: Node3D, l: Array) -> void:
	var by := {gild = {tone = "e39a1e", deep = "8a3414", metal = 1.0}, steel = {tone = "9aa6c8", deep = "4a4a80", edge = "ffffff", metal = 1.0}, copper = {tone = "b8552c", deep = "6a2028", edge = "ffd9a0", metal = 1.0}, dark = {tone = "5b5670", deep = "4a3a66", edge = "cfc6ec", metal = 1.0}, brick = {tone = "c8694a", deep = "6a2a34", edge = "e8a07c", grit = 1.0}, white = {tone = "e9d8d0", deep = "8c6a86", grit = 0.55}}
	var P := _model("statue", l, {grain = 0.35, body = 1.0, haze = "b8402fa0"}, by); var king := Node3D.new(); n.add_child(king); _bits.king = king; _bits.body = _put(king, P.body[0]); _bits.bits = []; _bits.rock = _put(n, P.rock[0]); king.scale = Vector3.ONE * BIG
	_bits.town_mats = []; var T := _model("town", _bits.town_mats, {body = 1.0, grain = 0.5}, {clay = {tone = "5a2a44", deep = "7a4a80", edge = "c8604a"}, leaf = {tone = "2c3a4e", deep = "7a4a80", edge = "8a4a52"}, dark = {tone = "22101f", edge = "22101f"}, gild = {tone = "ffc45e", power = 1.3}}); _bits.town = _put(n, T.body[0]); _bits.town.scale = Vector3.ONE * BIG; l.append_array(_bits.town_mats); _bits.wisps = []
	for q: Array in [[Vector3(-9, 32, 9), Vector2(34, 2.6), 0.20], [Vector3(10, 27, 11), Vector2(26, 2.0), 0.16], [Vector3(3, 44, 8), Vector2(30, 2.2), 0.14], [Vector3(-14, 12, 10), Vector2(30, 2.4), 0.12]]: var g := _glow(n, Vector3.ZERO, 1.0, q[2], "ffa684"); g.scale = Vector3(q[1].x, q[1].y, 1.0); _bits.wisps.append([g, q[0], q[2]])
	var i := 0; for k: String in P:
		if not (k.begins_with("p") and k.substr(1).is_valid_int()): continue
		var m := _put(king, P[k][0], P[k][1]); m.visible = false; i += 1; var d := fmod(i * 0.618, 1.0); var e := fmod(i * 0.381 + 0.2, 1.0)
		_bits.bits.append({n = m, at = P[k][1], wait = P[k][1].y * 0.040 + d * 0.22, turn = Vector3(d - 0.5, e - 0.5, fmod(i * 0.73, 1.0) - 0.5) * 5.0, push = Vector3((e - 0.5) * 3.0, 0.8 * d, 2.2 * d)})
	_bits.blow = _glow(n, Vector3.ZERO, 7.0, 0.0, "ff9a62"); _bits.crown = _glow(n, Vector3.ZERO, 30.0, 0.12, "ffb27a", 45); _bits.chaff = _motes(n, Vector3.ZERO, Vector3(10, 22, 5), 520, {size = 0.13, wind = Vector3(3.2, 0.9, 0.7), tone = "ffcf8a"}); _bits.chaff_at = n.get_child(-1); _motes(n, Vector3(0, 9, FAR + 6), Vector3(14, 10, 6), 70, {size = 0.08, up = 1.2, tone = "ffb080"})
func _make_writing(n: Node3D, l: Array) -> void:
	var q := QuadMesh.new(); q.size = Vector2(10.6, 4.3); _bits.pane_mat = _mat("vision_pane", 46, {metres = q.size}); q.material = _bits.pane_mat; _bits.pane = _put(n, q, Vector3(0, 2.35, -7.0)); _bits.lines = []
	var P := _model("words", [], {}); for i in 2: var m := _mat("vision", 50, {along = Vector4(-1, 0, 0, 9.0), from = -4.4, body = 1.0, power = 1.7, grain = 2.0, tone = "ffd060", deep = "ffb070"}); l.append(m); var mesh: Mesh = P["line%d" % i][0]; mesh.surface_set_material(0, m); var o := _put(n, mesh, Vector3(0, 1.05, -6.9)); o.rotation.y = PI; o.scale = Vector3.ONE * 0.9; _bits.lines.append(m)
	var H := _model("hand", l, {grain = 2.5, body = 0.97, thin = Vector4(0.86, 0, -0.5, 0.75), thin_at = 1.15, tone = "ffdcae", deep = "a8566a"}); _bits.hand = _put(n, H.body[0]); _bits.spark = _glow(n, Vector3.ZERO, 0.6, 0.8, "ffe6b0"); _motes(n, Vector3(0, 1.8, -6.2), Vector3(5, 1.6, 0.5), 60, {size = 0.02, up = 0.6})
func _make_ladder(n: Node3D, l: Array) -> void:
	var P := _model("step", l, {many = true, grain = 1.2, body = 0.98, spread = 14.0}, {white = {tone = "ffe6bc", deep = "a88ab8"}, steel = {tone = "e9b878", deep = "8a5a8a"}, gild = {tone = "ffc24d", metal = 0.7}}); _bits.steps = l.duplicate(); var mm := _many(n, P.body[0], STEPS)
	for i in STEPS: mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI).scaled_local(Vector3(lerpf(1.0, 1.25, float(i) / STEPS), 1, 1)), step_at(i))); mm.set_instance_custom_data(i, Color(i, fmod(i * 0.37, 1.0), 0, 0))
	var A := _model("angel", l, {many = true, grain = 1.5, body = 1.0}, {white = {tone = "fff4e2", deep = "8f7cc0", edge = "ffffff"}, steel = {tone = "d5ccf2", deep = "7a6ab0", edge = "ffffff"}, gild = {tone = "ffd890", deep = "a06a7a"}}); _bits.angels = [_many(n, A.body[0], ANGELS), _many(n, A.wing0[0], ANGELS), _many(n, A.wing1[0], ANGELS)]; _bits.hinge = [A.wing0[1], A.wing1[1]]
	_bits.gate = _glow(n, step_at(STEPS) + Vector3.UP * 5.0, 48.0, 0.0, "ffe3ae", 45); _bits.gate2 = _glow(n, step_at(STEPS) + Vector3.UP * 4.0, 17.0, 0.0, "fff4d8", 46); _motes(n, Vector3(0, 4, -10), Vector3(5, 5, 9), 100, {size = 0.045, up = 0.9})
static func step_at(i: float) -> Vector3: return Vector3(sin(i * 0.026) * 4.5 * smoothstep(20.0, 90.0, i), 0.62 + i * 0.52 + i * i * 0.0011, -7.0 - i * 0.86)

# ---------------------------------------------------------------- it begins and ends
func on(m: String, d: Variant) -> bool:
	match m:
		"vision": begin(d[0], d[1], d[2], d[3])
		"vision_off": _gone = true
		_: return false
	return true
## How high the ground lies at x, z of the set, over where it stands.
func _y(x: float, z: float) -> float: var p := _set.transform * Vector3(x, 0, z); return w.terrain.height(p.x, p.z) - _set.position.y
## Which way they look: where the ground lies even, and of such ways the one that means something. The same on every machine.
func _choose(k: String, at: Vector2, d: Dictionary) -> Vector2:
	var to := Vector2.ZERO
	match k:
		"bones": to = Vector2.from_angle(d.get("ang", 0.0))
		"wheels": to = (d.get("place", at) as Vector2) - at
		"statue": to = w.terrain.outposts[d.get("field", 0)] - at
		"ladder": to = -at
	to = to.normalized(); var best := INF; var r := Vector2.UP; var h := w.terrain.height(at.x, at.y); var wide := 14.0 if k == "bones" else 5.0
	for i in 24:
		var v := Vector2.from_angle(i * TAU / 24.0); var off := 2.0 * (1.0 - v.dot(to)) * float(to != Vector2.ZERO)
		for j in range(1, 9): for x: float in [-wide, 0.0, wide]: var q := at + v * j * (4.5 if k in ["bones", "wheels"] else 2.0) + v.orthogonal() * x; var y := w.terrain.height(q.x, q.y); off += absf(y - h) * 0.12 + 2.0 * float(w.terrain.wet(q.x, q.y))
		if off >= best: continue
		for x: float in [-7.0, -2.5, 2.5, 7.0]: var q := at + v * 2.0 + v.orthogonal() * x; var e: Vector3 = w.solid.slide(Vector3(q.x, h, q.y), Vector3(v.x, 0, v.y) * FREE, 0.4); off += maxf(0.0, FREE - 2.0 - Vector2(e.x, e.z).distance_to(q)) * 0.25   # no tree and no wall in between
		if off < best: best = off; r = v
	return r
func begin(k: String, at: Vector2, d: Dictionary, from := 0.0) -> void:
	_stop(); if not _all.has(k): return
	if k in FORE: _tell(_mats[k], "fore", 1.0); _tell(_glows, "fore", 1.0)
	else: _tell(_glows, "fore", 0.0)
	if k == "wheels": _tell(_bits.jar_mats, "fore", 0.0)
	kind = k; t = from; _gone = false; _fade = 0.0; where = w.terrain.at(at); _way = _choose(k, at, d); _set.transform = Transform3D(Basis(Vector3.UP, atan2(-_way.x, -_way.y)), where); _set.visible = true; for q: String in _all: _all[q].visible = q == k
	var s: Array = SKIES[k]; for i in 4: _vm.set_shader_parameter(["low", "high", "cloud", "dusk"][i], Color(s[i]))
	_vm.set_shader_parameter("shade", s[4]); _vm.set_shader_parameter("reach", s[5]); _vm.set_shader_parameter("stars", s[6]); _vm.set_shader_parameter("heart", where); _vm.set_shader_parameter("bare", Vector4.ZERO); _vm.set_shader_parameter("amount", 0.0); _veil.visible = true; _lamp.visible = true
	call("_lay_" + k); _clear(); var p := w.player; _turned = [0.0, p.yaw, p.pitch]
	var a: AudioStream = Sfx.bank.get("vision_" + k, [null])[0]; if a and not Sfx.muted: _sound.stream = a; _sound.play(from)
	_pose(0.0)
func _stop() -> void:
	if kind == "": return
	kind = ""; _tell(_glows, "fore", 0.0); _set.visible = false; _veil.visible = false; _lamp.visible = false; _sound.stop(); for q in _bare: w.garden._turf(q, 0)
	_bare.clear()
## No plants stand where it is seen, for as long. Where somebody has built the ground is theirs already.
func _clear() -> void:
	var size: Vector2 = {bones = Vector2(17, 32), wheels = Vector2(6, 30), statue = Vector2(9, 48), writing = Vector2(6, 9), ladder = Vector2(5, 22)}[kind]; var seen := {}
	for z in range(0, ceili(size.y / 3.0) + 1): for x in range(-ceili(size.x / 3.0), ceili(size.x / 3.0) + 1):   # closer than the squares are wide, for they lie askew
		var p := _set.transform * Vector3(x * 3.0, 0, -z * 3.0); var c := Vector3i(floori(p.x / 8.0) * 4, floori(p.z / 8.0) * 4, 4); if seen.has(c): continue
		seen[c] = true; if not w.fac.all.values().any(func(b): return b.center().distance_to(Vector2(c.x + 2, c.y + 2) * Data.TILE) < 9.0): _bare.append(c); w.garden._turf(c, 1)
func _lay_bones() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 4; _vm.set_shader_parameter("bare", Vector4(where.x + _way.x * 18.0, where.z + _way.y * 18.0, 27.0, 0))
	for i in RANKS.x * RANKS.y:
		@warning_ignore("integer_division")
		var x := (i % RANKS.x - RANKS.x / 2) * 2.6 + r.randf_range(-0.3, 0.3); var z := -4.6 - (i / RANKS.x) * 3.3 + r.randf_range(-0.3, 0.3); var row := i / RANKS.x
		var c := Color(row * 0.20 + r.randf_range(0.0, 0.7), r.randf(), (_y(x + 0.5, z) - _y(x - 0.5, z)), (_y(x, z + 0.5) - _y(x, z - 0.5))); var o := Transform3D(Basis.from_scale(Vector3.ONE * r.randf_range(0.95, 1.08)), Vector3(x, _y(x, z), z))
		for m: MultiMesh in _bits.host: m.set_instance_transform(i, o); m.set_instance_custom_data(i, c)
	_lamp.position = _set.transform * Vector3(0, 7, -14); _lamp.omni_range = 30.0
func _lay_wheels() -> void:
	var y := _y(0, -24); _bits.hang.position = Vector3(0, y + HIGH, -24); _bits.beam.position = Vector3(0, y - 0.3 + HIGH * 0.5, -24); _bits.pool.position = Vector3(0, y + 0.6, -24); _bits.jars.position = Vector3(0, y, -24); _lamp.position = _set.transform * Vector3(0, y + 9.0, -24); _lamp.omni_range = 34.0
func _lay_statue() -> void:
	var y := maxf(_y(-6, FAR), -1.0); for i in range(1, 9): y = maxf(y, 1.6 + (_y(-5.0 * i / 8.0, FAR * i / 8.0) - 1.6) * 8.0 / i - 1.0)   # no rise of the ground hides the feet
	_bits.king.position = Vector3(-6, minf(y, 9.0), FAR); var base_y := where.y + minf(y, 9.0); _tell(_mats.statue, "haze_up", Vector2(base_y, base_y + 50.0)); _bits.town.position = _bits.king.position + Vector3.DOWN * 0.3; for q: Array in _bits.wisps: q[0].position = _bits.king.position + q[1]
	_bits.crown.position = _bits.king.position + Vector3(0, 47, -4); _bits.blow.position = _bits.king.position + Vector3(0, 3.0, 9); _bits.chaff_at.position = _bits.king.position + Vector3(0, 22, 2); _lamp.position = _set.transform * Vector3(0, 6, -8); _lamp.omni_range = 26.0; _lamp.light_color = Color("ff9a6a")
func _lay_writing() -> void: _all.writing.position.y = clampf(_y(0, -7), -1.0, 1.5) + 0.25; _lamp.omni_range = 11.0
func _lay_ladder() -> void: _all.ladder.position.y = clampf(_y(0, -7), -1.5, 2.0); _lamp.position = _set.transform * Vector3(0, 4, -6); _lamp.omni_range = 24.0

# ---------------------------------------------------------------- each second of it
func step(dt: float) -> void:
	_time += dt; _signs(dt); if kind == "": return
	t += dt; var last: float = V.time[kind]; _fade = move_toward(_fade, 0.0 if _gone or t > last - 1.3 else 1.0, dt / (0.5 if _gone else 1.3)); if (_fade <= 0.0 and t > 0.3) or t > last + 0.5: _stop(); return
	if _gone: _sound.volume_db = linear_to_db(maxf(_fade, 0.01))
	else: _sound.volume_db = 0.0
	_look(dt); _pose(dt)
## The eyes go to it by themselves, once. Whoever moves theirs keeps them.
func _look(dt: float) -> void:
	var p := w.player; if _turned[0] >= 1.0 or p.dead: return
	if absf(angle_difference(p.yaw, _turned[1])) > 0.02 or absf(p.pitch - _turned[2]) > 0.02: _turned[0] = 1.0; return
	_turned[0] += dt / 1.6; var k := 1.0 - exp(-dt * 3.2); p.yaw = lerp_angle(p.yaw, atan2(-_way.x, -_way.y), k); p.pitch = lerpf(p.pitch, PITCH[kind], k); _turned[1] = p.yaw; _turned[2] = p.pitch
func _pose(_dt: float) -> void:
	var f := ease_(_fade); var dim := _dim(); _tell(_glows, "dim", dim); _tell(_mats[kind], "dim", dim); _bits.pane_mat.set_shader_parameter("dim", dim); _vm.set_shader_parameter("amount", f); _vm.set_shader_parameter("power", dim); _tell(_mats[kind], "fade", f); call("_" + kind, f)
## The eye stands wide open at night. What is seen is as bright then as by day.
func _dim() -> float: return clampf(1.0 / maxf(w.sky.env.tonemap_exposure, 0.1), 0.2, 1.6)
func _p(n: GeometryInstance3D, x: float) -> void: n.material_override.set_shader_parameter("power", x)
func _bones(f: float) -> void:
	_tell(_mats.bones, "t", t); _vm.set_shader_parameter("bared", 0.42 * f); _p(_bits.breath, 0.22 * ease_((t - 6.5) / 2.5) * f); _lamp.light_energy = (0.1 + 0.3 * ease_((t - 3.0) / 3.0)) * f
func _wheels(f: float) -> void:
	var s := ease_(t / 1.8); var h: Node3D = _bits.hang; var y: float = _bits.pool.position.y - 0.6; h.position.y = y + HIGH + sin(t * 1.1) * 0.35 + (1.0 - s) * 3.0; h.rotation.y = 0.35 + t * 0.16
	_tell(_mats.wheels, "show", s); _bits.rims[0].basis = Basis(Vector3.BACK, t * 0.62); _bits.rims[1].basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, -t * 0.62); _bits.rims[2].basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, t * 1.1); _bits.rims[3].basis = Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.BACK, t * 1.1)
	var k := ease_((t - 3.6) / 1.4); _p(_bits.beam, 0.34 * k * f); _p(_bits.pool, 0.24 * k * f); _p(_bits.core, 0.6 * s * f); _p(_bits.halo, 0.14 * s * f)
	var j := ease_((t - 5.0) / 2.2); _tell(_bits.jar_mats, "show", j); _bits.jars.position.y = y - 1.4 + 1.45 * j; _bits.jars.scale = Vector3.ONE * 1.35; _lamp.light_energy = (0.7 * s + 0.6 * k) * f
func _statue(f: float) -> void:
	var up := ease_(t / 2.6); var hit := t - 5.0; var whole := hit < 0.75; var K: Node3D = _bits.king; _bits.body.visible = whole; var l: Array = _mats.statue
	_tell(l, "along", Vector4(0, 1, 0, 26) if t < 3.0 else Vector4.ZERO); _tell(l, "from", -1.0); _tell(l, "show", up); K.rotation = Vector3(0, PI, sin(t * 40.0) * 0.004 * float(hit > 0.0 and whole))
	for b: Dictionary in _bits.bits:   # the feet break first and all of it comes after them, from below
		var n: MeshInstance3D = b.n; n.visible = not whole; if whole: continue
		var a := maxf(0.0, hit - 0.75 - b.wait); var from: Vector3 = b.at; var push: Vector3 = b.push; var spot := from + push * a + Vector3.DOWN * 5.2 * a * a; var low := 0.35 + 0.05 * absf(push.x); if spot.y < low: spot.y = low
		n.position = spot; n.rotation = b.turn * a * 0.5; var small := 1.0 - ease_((a - 1.2) / 2.2); n.scale = Vector3.ONE * maxf(small, 0.001); n.visible = small > 0.01
	var q := clampf((t - 3.9) / 1.1, 0.0, 1.0); var foot_at: Vector3 = K.position + Vector3(-2.8, 2.0, 7.5); var rock: Node3D = _bits.rock; rock.visible = q > 0.0; var grow := ease_((hit - 1.6) / 3.4)   # Daniel 2:35: and it filled the whole earth
	rock.position = (foot_at + Vector3(-46, 26, 24)).lerp(foot_at, q) + Vector3.UP * (sin(q * PI) * 9.0 - 1.0 * grow); rock.rotation = Vector3(t * 3.0, t * 2.0, 0) if q < 1.0 else Vector3(15.0, 10.0, 0); rock.scale = Vector3.ONE * (2.2 + 6.5 * grow)
	_p(_bits.blow, 0.9 * exp(-maxf(hit, 0.0) * 1.6) * float(hit > 0.0) * f); _p(_bits.crown, 0.13 * up * f * (1.0 - ease_((hit - 0.8) / 2.0))); (_bits.chaff as ShaderMaterial).set_shader_parameter("t", maxf(0.0, hit - 1.2)); _bits.chaff_at.visible = hit > 1.2; _tell(_bits.town_mats, "show", up * (1.0 - ease_((hit - 1.0) / 1.6))); _tell(_bits.town_mats, "along", Vector4.ZERO); for g: Array in _bits.wisps: _p(g[0], g[2] * up * f); (_bits.chaff as ShaderMaterial).set_shader_parameter("power", f); _lamp.light_energy = 0.8 * f
func _writing(f: float) -> void:
	var u := [clampf((t - 1.8) / 2.2, 0.0, 1.0), clampf((t - 4.5) / 2.8, 0.0, 1.0)]; var k := 0.9; var row := 0 if t < 4.25 else 1; var half := [3.14, 4.27]
	for i in 2: _bits.lines[i].set_shader_parameter("from", -half[i] - 0.2); _bits.lines[i].set_shader_parameter("along", Vector4(-1, 0, 0, half[i] * 2.0 + 0.4)); _bits.lines[i].set_shader_parameter("show", u[i])
	var top := 1.05 + (1.1 + 0.42) * k; var x: float = lerpf(-half[row], half[row], u[row]) * k; var busy_: bool = u[row] > 0.0 and u[row] < 1.0; var y: float = top - row * 1.05 * k + sin(t * 9.0) * 0.30 * float(busy_); var lift := 0.0
	if t > 4.0 and t < 4.5: var e := ease_((t - 4.0) / 0.5); x = lerpf(half[0], -half[1], e) * k; y = top - e * 1.05 * k; lift = sin(e * PI) * 0.5
	if t < 1.8: lift = 1.0 - ease_((t - 0.7) / 1.1)
	if t > 7.4: lift = ease_((t - 7.4) / 1.0) * 0.9
	var p := Vector3(x, y, -6.82 + lift); _bits.hand.transform = Transform3D(Basis(Vector3.UP, PI).scaled_local(Vector3(-1.15, 1.15, 1.15)), p); _bits.hand.visible = t > 0.6 and t < 8.6; _bits.spark.position = p + Vector3(0, 0, 0.08); _bits.spark.visible = busy_
	var pm: ShaderMaterial = _bits.pane_mat; pm.set_shader_parameter("show", ease_(t / 1.6)); pm.set_shader_parameter("fade", f); pm.set_shader_parameter("candle", Vector2(0.5 + x / 14.0, 0.5)); _lamp.position = _set.transform * (_all.writing.position + Vector3(x * 0.6, 1.8, -4.6)); _lamp.light_energy = (0.5 + 0.12 * sin(t * 7.0) * sin(t * 3.1)) * ease_(t / 2.0) * f
func _ladder(f: float) -> void:
	var lit := t * 36.0; _tell(_bits.steps, "come", lit)
	for i in ANGELS:   # they go up on the one side and come down on the other
		var up := i % 2 == 0; var q := fposmod((3.0 if up else 13.0) + i * 9.0 + (1.0 if up else -1.0) * t * 1.35, 108.0); var p := step_at(q) + Vector3(1.45 if up else -1.45, 0.02 + 0.08 * absf(sin(q * PI)), 0); var s := ease_((lit - q - 24.0) / 24.0); var b := Transform3D(Basis(Vector3.UP, 0.0 if up else PI).scaled(Vector3.ONE * 1.25), p); var c := Color(s, i * 0.13, 0, 0)
		_bits.angels[0].set_instance_transform(i, b); _bits.angels[0].set_instance_custom_data(i, c)
		for k in 2: var e := -1.0 if k == 0 else 1.0; _bits.angels[1 + k].set_instance_transform(i, b * Transform3D(Basis(Vector3.UP, e * (0.45 + 0.16 * sin(t * 1.9 + i))) * Basis(Vector3.BACK, e * 0.10 * sin(t * 1.9 + i)), _bits.hinge[k])); _bits.angels[1 + k].set_instance_custom_data(i, c)
	var g := ease_((t - 3.0) / 3.0) * f; _p(_bits.gate, 0.32 * g); _p(_bits.gate2, 0.7 * g); _lamp.light_energy = ease_(t / 1.5) * f

# ---------------------------------------------------------------- what stands there
func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	var was: float = now.get("wheels", [0, 0, 0.0])[2]; now = d; var h: float = d.get("wheels", [0, 0, 0.0])[2]
	if h > was: var p := w.terrain.at(Vector2(d.wheels[0], d.wheels[1])); w.fx.burst("land", p); Sfx.play("land", p, 0.6)
func _at(k: String) -> Vector2: var q: Array = now.get(k, []); return Vector2(q[0], q[1]) if q else Vector2.INF
func _bed() -> Vector2: var b: Factory.B = w.fac.all.get(now.get("ladder", [0, 0, {}])[2].get(w.my_id, 0)); return b.center() if b else Vector2.INF
func _wall() -> Vector2: var q: Array = now.get("statue", []); return Forts.out(w.terrain, q[0], Forts.WEAK[q[0] % Data.HOUSES.size()][0]) if q and not q[2] else Vector2.INF
func _signs(dt: float) -> void:
	var l := _at("light"); var cam := w.cam_pos(); _light.visible = l.is_finite() and kind == ""; _found = maxf(0.0, _found - dt)
	if (_light.visible or _shines.any(func(s): return s.visible)) and kind == "": _tell(_glows, "dim", _dim())
	if _light.visible:
		_light.position = w.terrain.at(l); var seen: bool = now.light[3]; var k := (1.0 + 0.10 * sin(_time * 1.7)) * (1.7 if seen else 1.0); _p(_bits.shaft, 0.26 * k); _p(_bits.orb, 0.42 * k); _p(_bits.star, 0.9 * k); _glow_.position = _light.position + Vector3.UP * 2.0
	_glow_.visible = _light.visible and cam.distance_to(_light.position) < 60.0; _glow_.light_energy = 1.6
	var i := 0; for q: Vector2 in [_at("wheels"), _wall(), _at("ladder")]: var s := _shines[i]; i += 1; s.visible = q.is_finite() and kind == ""; if s.visible: s.position = w.terrain.at(q)
	var o := _at("ladder"); _stone.visible = o.is_finite(); if _stone.visible: _stone.position = w.terrain.at(o)
	_jars.visible = _found > 0.0; if _jars.visible: _jars.position = _known + Vector3.DOWN * 1.5 * (1.0 - ease_((FOUND - _found) / 1.2) * ease_(_found / 2.0))
func fx(n: String, p: Vector3, _x: Variant) -> bool:
	match n:
		"light_up": w.fx.burst("soul", p + Vector3.UP * 0.9); w.fx.flash(p + Vector3.UP, Color("ffe2a0"), 2.0, 7.0, 0.6); Sfx.play("vision_gift", p, 0.5)
		"light_dust": w.fx.burst("soul", p + Vector3.UP); w.fx.burst("land", p)
		"jars": _known = p; _found = FOUND; w.fx.burst("land", p); Sfx.play("vision_gift", p); Sfx.play("land", p)
		"ladder": w.fx.burst("soul", p + Vector3.UP); w.fx.flash(p + Vector3.UP * 1.2, Color("ffe8b8"), 2.5, 8.0, 0.5); Sfx.play("vision_gift", p, 0.9)
		_: return false
	return true
## Your stroke at the wall that stands on clay.
func blow(_o: Vector3, _d: Vector3, _most: int) -> void:
	var q: Array = now.get("statue", []); if q.is_empty() or q[2] or not Forts.at_weak(w.terrain, q[0], w.player.p2(), V.statue.reach): return
	Net.send("vision_blow", []); var p := w.terrain.at(_wall()); p = p.lerp(w.player.pos, 0.3); w.fx.burst("land", p + Vector3.UP); Sfx.play("land", p, 1.0, 0.7)
## Does a stretch of the wall of that fortress lie on the ground? See features/forts.gd.
func breached(field: int) -> bool: var q: Array = now.get("statue", []); return not q.is_empty() and q[2] and q[0] == field
func tip() -> String:
	var p := w.player.p2(); if kind != "" or w.player.vehicle: return ""
	if now.has("light") and _at("light").distance_to(p) < V.reach: return "{kneel} kneel and see"
	if now.has("wheels") and _at("wheels").distance_to(p) < V.wheels.reach: return "{hit} dig for the jars"
	if now.has("ladder"):
		if _at("ladder").distance_to(p) < V.ladder.reach: return "{kneel} kneel: to your bed"
		if _bed().distance_to(p) < V.ladder.reach: return "{kneel} kneel: back to the stone"
	if _wall().is_finite() and Forts.at_weak(w.terrain, now.statue[0], p, V.statue.reach): return "{hit} this wall stands on clay"
	return ""

# ---------------------------------------------------------------- the map
func _spots() -> Array:   # [where, a word]
	var r := []; for q: Array in [["light", "A light"], ["wheels", "Jars"], ["ladder", "Stone"]]: var p := _at(q[0]); if p.is_finite(): r.append([p, q[1]])
	if _wall().is_finite(): r.append([_wall(), "Weak wall"])
	if now.has("bones") and not now.bones[2]: r.append([(w.fac.home().center() if w.fac.home() else Vector2.ZERO) + Vector2.from_angle(now.bones[1]) * 120.0, "They come here"])
	return r
func map(c: Control, to: Callable) -> void: for q: Array in _spots(): var p: Vector2 = to.call(q[0]); if p.is_finite(): c.draw_circle(p, 5.0, Color(UI.INK, 0.85), true, -1, true); c.draw_circle(p, 3.6, UI.SPICE, true, -1, true)
func on_map(m: Control, to_map: Callable, _k: float) -> void: for q: Array in _spots(): w.hud._name(m, to_map.call(q[0]) + Vector2(0, 12), q[1], 13, UI.SPICE)
func marks() -> Array: var p := _at("light"); return [[w.terrain.at(p) + Vector3.UP * 4.0, "A light", UI.SPICE]] if p.is_finite() and kind == "" and p.distance_to(w.player.p2()) > 18.0 else []
