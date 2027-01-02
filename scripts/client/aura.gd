class_name Aura
extends MultiMeshInstance3D
## The light around everyone who is on the pilgrims' side. Two quads each, see aura.gdshader.
const MOST := 16; const FAR := 90.0
var w: World
func _init(world: World) -> void:
	w = world; var q := QuadMesh.new(); q.size = Vector2(4.0, 4.4); var m := ShaderMaterial.new(); m.shader = load("res://shaders/aura.gdshader"); q.material = m
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_custom_data = true; multimesh.mesh = q; multimesh.instance_count = MOST * 2; multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## How strong it is, 1 as always.
func shine(k: float) -> void: ((multimesh.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("strength", k)
func _process(_d: float) -> void:
	if w.between and w.between.n > 1 and not w.between.fresh: return
	var n := 0; var c := w.cam_pos(); var faces := PackedVector3Array(); faces.resize(MOST)
	for id in w.ents.people:
		var p: Dictionary = w.ents.people[id]; if n >= MOST or not p.has("at") or not w.ents.over.get(id, [0]) or w.hidden(id) or p.at.distance_to(c) > FAR or p.at.distance_to(c - Vector3(0, 1.6, 0)) < 0.8: continue
		for k in 2: multimesh.set_instance_transform(n * 2 + k, Transform3D(Basis.IDENTITY, w.ents.middle(p))); multimesh.set_instance_custom_data(n * 2 + k, Color(k, fmod(float(id) * 0.37, 1.0), 0, 0))
		faces[n] = w.ents.face(p); n += 1
	multimesh.visible_instance_count = n * 2
	var cam := get_viewport().get_camera_3d(); var f := PackedVector4Array(); f.resize(6); var S := get_viewport().get_visible_rect().size; var i := 0   # where faces are, for the brush
	for k in n:
		var at := faces[k]; if i >= 6 or cam == null or cam.is_position_behind(at): continue
		var q := cam.unproject_position(at); var r := cam.unproject_position(at + cam.global_basis.y * 0.62).distance_to(q) / S.y; if r < 0.03: continue
		f[i] = Vector4(w.between.across(q.x / S.x) if w.between else q.x / S.x, q.y / S.y, r, 0.0); i += 1
	w.post_material.set_shader_parameter("faces", f)
