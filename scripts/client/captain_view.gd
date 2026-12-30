extends Node3D
## One captain as he is seen: his body and weapon from assets/models/captains, moved by NativeCaptain over his own joint table. He is not one of the crowd in Figures,
## so he has joints of his own, one row of them. The node stays where the world is; `put` says where he stands.

const WHO := {og = [1, "og_post", "Og of Bashan"], agag = [2, "agag_blade", "Agag"], nimrod = [3, "nimrod_bow", "Nimrod"], tubal = [4, "tubal_hammer", "Tubal-cain"]}   ## house of the tint, weapon, name
const FAR := 45.0   ## metres at which the plainer models take over
var nat := NativeCaptain.new(); var c := 1.0; var img: Image; var tex: ImageTexture; var root := Transform3D.IDENTITY
const TWIN := ["agag"]   ## those with a weapon in each hand
var _body: Array[MultiMeshInstance3D] = []; var _weapon: Array[Node3D] = []; var _second: Array[Node3D] = []; var _far := false

## Where the joints of that build sit, out of build.json, as `pivots` in tools/captain.gd.
static func pivots(who: String) -> PackedVector3Array:
	var p := PackedVector3Array([Vector3(0, 0.95, 0), Vector3(0, 1.05, 0), Vector3(0, 1.58, 0), Vector3(0, 1.5, 0.02), Vector3(-0.208, 1.44, 0), Vector3(-0.238, 1.16, 0), Vector3(-0.095, 0.95, 0), Vector3(-0.10, 0.52, -0.01), Vector3(0.208, 1.44, 0), Vector3(0.238, 1.16, 0), Vector3(0.095, 0.95, 0), Vector3(0.10, 0.52, -0.01), Vector3(0.24, 0.815, -0.045), Vector3(0.24, 0.815, -0.045), Vector3(-0.10, 0.10, 0.01), Vector3(0.10, 0.10, 0.01)])
	var b := build(who); var g := func(a: Array, s: float) -> Vector3: return Vector3(a[0] * s, a[2], -a[1])
	if b.has("head"): p[2] = g.call(b.head, 1.0)
	for q in [["arm", 4, 8], ["fore", 5, 9]]: if b.has(q[0]): p[q[1]] = g.call(b[q[0]], -1.0); p[q[2]] = g.call(b[q[0]], 1.0)
	if b.has("hand"): p[12] = g.call(b.hand, 1.0); p[13] = p[12]
	return p
static var _build := {}
static func build(who: String) -> Dictionary:
	if _build.is_empty(): _build = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/captains/build.json"))
	return _build.get(who, {})

func _init(who := "og") -> void:
	var of := who.trim_suffix("_shade"); var kit: Array = WHO[of]; c = build(of).get("scale", 1.0); nat.setup(of, pivots(of), c)   # a shade has his build and his movements
	img = Image.create_empty(55, 1, false, Image.FORMAT_RGBAF); tex = ImageTexture.create_from_image(img)
	for tail: String in ["", "_far"]:
		var me: Mesh = Mats.model("captains/" + who + tail, true)[0].mesh.duplicate()
		for i in me.get_surface_count(): var s: ShaderMaterial = me.surface_get_material(i).duplicate(); s.set_shader_parameter("joints", tex); me.surface_set_material(i, s)
		var mm := Mats.multi(me, 1); mm.multimesh.set_instance_custom_data(0, Color(0, kit[0], 0, 0)); mm.multimesh.visible_instance_count = 1; mm.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(mm); _body.append(mm)
		for hand in (2 if of in TWIN else 1): _hold("captains/" + String(kit[1]) + tail, kit, _weapon if hand == 0 else _second)
	show_far(false)
func _hold(model: String, kit: Array, into: Array[Node3D]) -> void:
		var w := Mats.node(model)
		for mi: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
			if mi.name.begins_with("hot"): mi.visible = false
			for i in mi.mesh.get_surface_count(): if Mats.kind(mi.mesh.surface_get_material(i)) == "house": var h: ShaderMaterial = mi.mesh.surface_get_material(i).duplicate(); h.set_shader_parameter("tint", Data.HOUSES[kit[0] - 1].color); mi.set_surface_override_material(i, h)
		add_child(w); into.append(w)
func show_far(far: bool) -> void:
	_far = far
	for i in 2: _body[i].visible = (i == 1) == far; _weapon[i].visible = (i == 1) == far
	for i in _second.size(): _second[i].visible = (i == 1) == far

## at: his feet. The rest as NativeCaptain.pose.
func put(at: Vector3, yaw: float, act: String, t: float, len: float, hits: PackedFloat32Array, far_walked: float, going: float, dt: float, again := false) -> void:
	var b := nat.pose(act, t, len, hits, far_walked, going, dt, again); img.set_data(55, 1, false, Image.FORMAT_RGBAF, b); tex.update(img)
	root = Transform3D(Basis(Vector3.UP, yaw), at); var big := root * Transform3D(Basis.from_scale(Vector3.ONE * c), Vector3.ZERO)
	for m in _body: m.multimesh.set_instance_transform(0, big)
	var w := nat.weapon(); for n in _weapon: n.transform = root * Transform3D(w.basis.orthonormalized(), w.origin * c)
	if _second: var l := nat.second(); for n in _second: n.transform = root * Transform3D(l.basis.orthonormalized(), l.origin * c)
## Joint j in the world, the numbers of figures.rs.
func joint(j: int) -> Transform3D: var x := nat.joint(j); return root * Transform3D(x.basis.orthonormalized(), x.origin * c)
## The hollow of a fist in the world, the right one or the left.
func fist(right: bool) -> Vector3: return root * (nat.fist(right) * c)
## A point of the weapon in the world, metres from the fist towards its end.
func reach(metres: float) -> Vector3: var w: Transform3D = _weapon[0].transform; return w * Vector3(0, 0, -metres)
