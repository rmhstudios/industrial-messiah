class_name Flyer
extends RefCounted
## How the ornithopter holds its six blades and four legs. Hinges come from the model, tools/blender/models.py.

const LAG := [0.0, 2.0, 4.0]   ## the pairs beat one after the other, so the hull stays calm
const OPEN := [-0.26, 0.04, 0.34]; const SHUT := [1.20, 1.31, 1.42]   ## sweep of each pair, spread and folded along the tail
const RISE := [0.16, 0.12, 0.08]; const REST := [0.085, 0.045, 0.0]   ## how far each pair is raised, spread and folded
const SPAN := [8.2, 8.8, 7.8]; const COPIES := 18
const FOLD := {A = [Vector3(0.05, -0.02, 1.0), Vector3(-0.03, -0.05, -1.0)], B = [Vector3(-0.22, 0.10, 1.0), Vector3(-0.22, 0.10, 1.0)]}   ## where thigh and shin point when tucked in, right side
const STAND := {A = [Vector3(0.92, 0.46, -0.50), Vector3(0.45, -1.93, -0.60)], B = [Vector3(0.96, 0.30, 0.65), Vector3(0.53, -1.97, 0.75)]}   ## and when they carry the machine
static var _fan: ArrayMesh; static var _smear: ShaderMaterial

## Adds the blurred strokes. Made with the model, so the loading cover warms them too.
static func dress(n: Node3D) -> void:
	if _fan == null: _build()
	for k in 3:
		for s in [-1.0, 1.0]: var m := MeshInstance3D.new(); m.name = "smear%d%s" % [k, "L" if s < 0.0 else "R"]; m.mesh = _fan; m.material_override = _smear; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-9, -5, -1), Vector3(18, 10, 2)); m.set_instance_shader_parameter("blade", Vector2(s, SPAN[k])); n.add_child(m)
	pose(n, 0.0, 0.0, 0.0, 0.0)
static func _build() -> void:
	const E := [Vector3(0.05, 0.10, 0.10), Vector3(0.17, 0.25, 0.44), Vector3(0.55, 0.22, 0.41), Vector3(0.90, 0.13, 0.26), Vector3(1.0, -0.06, 0.17)]   # share of the length, reach forward, reach back
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in COPIES:
		for i in E.size() - 1:
			var a: Vector3 = E[i]; var b: Vector3 = E[i + 1]
			for q in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]: var e: Vector3 = q[0]; st.set_uv(Vector2(e.x, q[1])); st.set_uv2(Vector2(float(c) / (COPIES - 1), 0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(e.x, 0, lerpf(-e.y, e.z, q[1])))
	for c in COPIES - 1:   # and the air between the copies, seen from the front or the side
		for z in [-0.12, 0.10, 0.30]:
			for i in 4:
				for q in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 0], [i + 1, 1], [i, 1]]: var u := lerpf(0.05, 0.98, q[0] / 4.0); st.set_uv(Vector2(u, 0.5)); st.set_uv2(Vector2(float(c + q[1]) / (COPIES - 1), 1)); st.set_normal(Vector3.BACK); st.add_vertex(Vector3(u, 0, z * (1.15 - 0.6 * u)))
	_fan = st.commit(); _smear = ShaderMaterial.new(); _smear.shader = load("res://shaders/smear.gdshader")

## power 0 parked .. 1 beating. beat: phase in radians. fold 0 spread .. 1 swept back. tuck 0 standing .. 1 legs away.
static func pose(n: Node3D, power: float, beat: float, fold: float, tuck: float) -> void:
	var out := smoothstep(0.0, 0.65, power) * (1.0 - fold); var go := smoothstep(0.45, 1.0, power) * (1.0 - 0.93 * fold); var wide := 0.30 * go
	for k in 3:
		var ph: float = beat + LAG[k]; var mid := lerpf(REST[k], RISE[k], out); var sweep := lerpf(SHUT[k], OPEN[k], out)
		for s in [-1.0, 1.0]:
			var id := "%d%s" % [k, "L" if s < 0.0 else "R"]; var a: MeshInstance3D = n.get_node("wing" + id); var b: MeshInstance3D = n.get_node("smear" + id); var turn := Basis(Vector3.UP, -s * sweep)
			a.basis = turn * Basis(Vector3.BACK, s * (mid + wide * sin(ph))) * Basis(Vector3.RIGHT, 0.30 * go * cos(ph) - 0.05); a.transparency = 0.5 * smoothstep(0.1, 0.8, go)
			b.visible = go > 0.02; b.transform = Transform3D(turn, a.position); b.set_instance_shader_parameter("stroke", Vector4(ph, wide, mid, smoothstep(0.1, 0.8, go)))
	var t := smoothstep(0.0, 1.0, tuck)
	for l in FOLD:
		for s in [-1.0, 1.0]:
			var id: String = l + ("L" if s < 0.0 else "R"); var thigh: Node3D = n.get_node("thigh" + id); var shin: Node3D = n.get_node("shin" + id); var m := Vector3(s, 1, 1); var hip: Vector3 = STAND[l][0] * m
			thigh.basis = _toward(hip, FOLD[l][0] * m, t); shin.basis = _toward(STAND[l][1] * m, FOLD[l][1] * m, smoothstep(0.0, 1.0, tuck * 1.25)); shin.position = thigh.position + thigh.basis * hip
static func _toward(a: Vector3, b: Vector3, t: float) -> Basis: return Basis(Quaternion.IDENTITY.slerp(Quaternion(a.normalized(), b.normalized()), t))
