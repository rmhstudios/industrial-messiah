extends Node3D
## One of the four angels as it is seen, bound or free: its body from assets/models/captains over joints of its own, and what it wears and holds. It only ever holds
## a few gestures, so its poses are turns of joints written here. The node stays where the world is; `put` says where it stands.

const OF := {og = ["angel_mill", 1], agag = ["angel_sword", 2], nimrod = ["angel_camp", 3], tubal = ["angel_altar", 4]}   ## model and house of the tint
const PARENT := [0, 0, 1, 1, 1, 4, 0, 6, 1, 8, 0, 10, 9, 9, 7, 11]
const View := preload("res://scripts/client/captain_view.gd")
enum { BODY, TORSO, HEAD, ARML = 4, FOREL, ARMR = 8, FORER }

var one := "og"; var loosed := true; var c := 1.0; var house := 1
var _pivot: PackedVector3Array; var _img: Image; var _tex: ImageTexture; var _body: MultiMeshInstance3D
var _worn: Array = []   ## [node, joint, where on it, how turned, size]
var _things := {}       ## model -> [node, where, how turned, size]
var root := Transform3D.IDENTITY

func _init(one_ := "og", free_ := true) -> void:
	one = one_; loosed = free_; var n: String = OF[one][0]; house = OF[one][1]; c = View.build(n).get("scale", 1.0); _pivot = View.pivots(n)
	_img = Image.create_empty(55, 1, false, Image.FORMAT_RGBAF); _tex = ImageTexture.create_from_image(_img)
	var me: Mesh = Mats.model("captains/" + n, true)[0].mesh.duplicate()
	for i in me.get_surface_count(): var s: ShaderMaterial = me.surface_get_material(i).duplicate(); s.set_shader_parameter("joints", _tex); me.surface_set_material(i, s)
	_body = Mats.multi(me, 1); _body.multimesh.set_instance_custom_data(0, Color(0, house, 0, 0)); _body.multimesh.visible_instance_count = 1; _body.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 200, 2200)); add_child(_body)
	_wear(n + ("_wings" if loosed else "_shut"), TORSO, Vector3(0, 1.36, 0.10))
	match one:
		"og": if loosed: _thing("angel_stone", Vector3(0, 3.32, 0.0), Vector3(0.25, 0, 0))
		"agag":
			_thing("angel_blade", Vector3(0.02, 1.55, -0.55) if loosed else Vector3(0, 1.96, -0.95), Vector3(PI * 0.5 if loosed else -1.45, 0, 0))
			if loosed: _wear("angel_rays", HEAD, Vector3(0, 1.62, 0.10))
		"nimrod": _thing("angel_pillar", Vector3.ZERO, Vector3.ZERO, Vector3.ONE if loosed else Vector3(0.8, 0.62, 0.8))
		"tubal": _thing("angel_flame", Vector3.ZERO, Vector3.ZERO, Vector3.ONE if loosed else Vector3(0.75, 0.30, 0.75))
	if one == "og" and not loosed: _wear("angel_stone", TORSO, Vector3(0, 1.40, 0.22), Vector3(0.10, 0, 0))
func _make(model: String) -> Node3D:
	var r := Mats.node("captains/" + model)
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count(): if Mats.kind(mi.mesh.surface_get_material(i)) == "house": var h: ShaderMaterial = mi.mesh.surface_get_material(i).duplicate(); h.set_shader_parameter("tint", Data.HOUSES[house - 1].color); mi.set_surface_override_material(i, h)
	add_child(r); return r
func _wear(model: String, joint: int, at: Vector3, turn := Vector3.ZERO) -> void: _worn.append([_make(model), joint, at, turn])
func _thing(model: String, at: Vector3, turn: Vector3, size := Vector3.ONE) -> void: _things[model] = [_make(model), at, turn, size]
## The millstone leaves its hands and comes back.
func stone(shown: bool) -> void:
	if _things.has("angel_stone"): var n: Node3D = _things.angel_stone[0]; n.visible = shown

## The turns of its joints in what it is doing: [joint, about x, about z].
func _pose(t: float) -> Array:
	var b := sin(t * 1.3) * 0.04
	if not loosed: return [[TORSO, -0.2, 0.0], [HEAD, -0.35, 0.0], [ARMR, 0.0, 0.75], [ARML, 0.0, -0.75], [FORER, 0.2, 0.15], [FOREL, 0.2, -0.15]]
	match one:
		"og": return [[TORSO, 0.1 + b, 0.0], [ARMR, 0.0, 2.75], [ARML, 0.0, -2.75], [FORER, 0.0, 0.25], [FOREL, 0.0, -0.25]]
		"agag": return [[TORSO, b, 0.0], [ARMR, 0.55, -0.15], [ARML, 0.55, 0.15], [FORER, 1.25, -0.35], [FOREL, 1.25, 0.35]]
		"nimrod": return [[TORSO, -0.1 + b, 0.0], [ARMR, 1.55, 0.0], [ARML, 0.1, -0.5]]
	return [[TORSO, 0.14 + b, 0.0], [HEAD, 0.22, 0.0], [ARMR, 0.2, 2.5], [ARML, 0.2, -2.5], [FORER, 0.0, 0.5], [FOREL, 0.0, -0.5]]
## at: its feet.
func put(at: Vector3, yaw: float, t: float) -> void:
	var turns := {}; for q: Array in _pose(t): turns[q[0]] = Basis(Vector3.BACK, q[2]) * Basis(Vector3.RIGHT, q[1])
	var m: Array[Transform3D] = []; m.resize(16)
	for j in 16:
		var b: Basis = turns.get(j, Basis.IDENTITY); var x := Transform3D(b, _pivot[j] - b * _pivot[j])
		m[j] = x if j == 0 else m[PARENT[j]] * x
	for j in 16: _write(j * 3, m[j])
	_write(49, m[FORER]); _write(52, m[FOREL]); _tex.update(_img)
	root = Transform3D(Basis(Vector3.UP, yaw), at); _body.multimesh.set_instance_transform(0, root * Transform3D(Basis.from_scale(Vector3.ONE * c), Vector3.ZERO))
	for w: Array in _worn: var j: int = w[1]; w[0].transform = root * Transform3D(m[j].basis * Basis.from_euler(w[3]), m[j] * (w[2] as Vector3) * c)
	for k: String in _things: var q: Array = _things[k]; q[0].transform = root * Transform3D(Basis.from_euler(q[2]) * Basis.from_scale(q[3]), q[1])
func _write(at: int, x: Transform3D) -> void: for a in 3: _img.set_pixel(at + a, 0, Color(x.basis.x[a], x.basis.y[a], x.basis.z[a], x.origin[a]))
