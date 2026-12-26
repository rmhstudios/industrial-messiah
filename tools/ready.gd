extends Node
## Export compiles the shaders of saved materials only, but the game makes nearly all of its materials in code. This writes one
## small material of every kind into shaders/ready/, so that no computer has to compile them at the first start. Run by tools/ready.sh.
const TO := "res://shaders/ready/"
var seen := {}
func _ready() -> void:
	var w: World = get_parent().world; while w.get_children().any(func(c): return c is Warm): await get_tree().process_frame
	for f in ResourceLoader.list_directory("res://shaders"): if f.ends_with(".gdshader"): var m := ShaderMaterial.new(); m.shader = load("res://shaders/" + f); _put(f.get_basename(), m)
	_look(get_tree().root); var l := Label3D.new(); l.name = "Letters"; var ps := PackedScene.new(); ps.pack(l); ResourceSaver.save(ps, TO + "letters.tscn")
	print("READY ", seen.size()); get_tree().quit()
func _put(n: String, m: Material) -> void: seen[n] = true; ResourceSaver.save(m, TO + n + ".tres")
func _look(n: Node) -> void:
	for c in n.get_children(true): _look(c)
	for p in n.get_property_list(): if p.type == TYPE_OBJECT and p.usage & PROPERTY_USAGE_STORAGE: _take(n.get(p.name))
func _take(r: Variant) -> void:
	if r is MultiMesh: r = r.mesh
	if r is Mesh: for i in r.get_surface_count(): _take(r.surface_get_material(i))
	if r is BaseMaterial3D or r is ParticleProcessMaterial: _plain(r)
## Only switches decide what the shader looks like, so sizes, colours and pictures stay out.
func _plain(r: Material) -> void:
	var m: Material = ClassDB.instantiate(r.get_class()); var key: String = r.get_class()
	for p in r.get_property_list():
		if not p.usage & PROPERTY_USAGE_STORAGE or p.name in ["resource_local_to_scene", "render_priority", "script"]: continue
		var v = r.get(p.name); if v == m.get(p.name): continue
		if p.type in [TYPE_BOOL, TYPE_INT]: m.set(p.name, v); key += " %s=%s" % [p.name, v]
		elif p.type == TYPE_OBJECT and v and r is ParticleProcessMaterial: m.set(p.name, ClassDB.instantiate(v.get_class())); key += " " + p.name
	var n := ("grains_" if r is ParticleProcessMaterial else "plain_") + key.md5_text().left(8); if not seen.has(n): _put(n, m)
