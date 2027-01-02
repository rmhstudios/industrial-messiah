extends Node
## Export compiles the shaders of saved materials only, but the game makes nearly all of its materials in code. This writes one
## small material of every kind into shaders/ready/, so that no computer has to compile them at the first start. Run by tools/ready.sh.
const TO := "res://shaders/ready/"
var seen := {}; var letters := Node3D.new()   ## letters: one of every kind of writing in the world
func _init() -> void: letters.name = "Letters"; _write(Label3D.new())
func _ready() -> void:
	var w: World = get_parent().world; while w.get_children().any(func(c): return c is Warm): await get_tree().process_frame
	for f in ResourceLoader.list_directory("res://shaders"): if f.ends_with(".gdshader"): var m := ShaderMaterial.new(); m.shader = load("res://shaders/" + f); _put(f.get_basename(), m)
	# what is only shown later: everything that is warmed up behind the loading cover, and the stage of the menu
	var stand := Node3D.new(); add_child(stand); for f: Feature in w.features.values(): f.warm(stand)
	w.player.cab.rehearse(stand); PlayerGhosts.rehearse(stand); add_child(Booth.new()); await get_tree().process_frame
	_look(get_tree().root); var ps := PackedScene.new(); ps.pack(letters); ResourceSaver.save(ps, TO + "letters.tscn")
	var at := TO + "letters.tscn"; var t := FileAccess.get_file_as_string(at); var x := RegEx.create_from_string(' unique_id=\\d+'); var out := FileAccess.open(at, FileAccess.WRITE); out.store_string(x.sub(t, "", true)); out.close()   # another number every time: two branches would conflict
	print("READY ", seen.size()); get_tree().quit()
func _put(n: String, m: Material) -> void: seen[n] = true; ResourceSaver.save(m, TO + n + ".tres")
## Like _plain: the switches of a label make its shader.
func _write(l: Label3D) -> void:
	var c := Label3D.new(); var key := "Label3D"
	for p in ["alpha_cut", "billboard", "double_sided", "fixed_size", "no_depth_test", "shaded", "texture_filter"]: c.set(p, l.get(p)); key += " %s" % l.get(p)
	if l.font: c.font = load("res://assets/fonts/Nunito.ttf"); key += " ours"   # the engine's own is drawn another way
	c.name = key.md5_text().left(8); if letters.has_node(NodePath(c.name)): c.free(); return
	letters.add_child(c); c.owner = letters
func _look(n: Node) -> void:
	if n is Label3D: _write(n)
	for c in n.get_children(true): _look(c)
	for p in n.get_property_list(): if p.type == TYPE_OBJECT and p.usage & PROPERTY_USAGE_STORAGE: _take(n.get(p.name))
func _take(r: Variant) -> void:
	if r is MultiMesh: r = r.mesh
	if r is Mesh: for i in r.get_surface_count(): _take(r.surface_get_material(i))
	if r is BaseMaterial3D or r is ParticleProcessMaterial: _plain(r)
## Only switches decide what the shader looks like, so sizes, colours and pictures stay out.
## What the engine hides on a material has no effect, is not saved and still makes another shader, such as a glow on one without shading: leave it off.
func _plain(r: Material) -> void:
	var m: Material = ClassDB.instantiate(r.get_class()); var key: String = r.get_class()
	for p in r.get_property_list():
		if not p.usage & PROPERTY_USAGE_STORAGE or p.name in ["resource_local_to_scene", "render_priority", "script"]: continue
		var v = r.get(p.name); if v == m.get(p.name): continue
		if p.type in [TYPE_BOOL, TYPE_INT]: m.set(p.name, v); key += " %s=%s" % [p.name, v]
		elif p.type == TYPE_OBJECT and v and r is ParticleProcessMaterial: m.set(p.name, ClassDB.instantiate(v.get_class())); key += " " + p.name
	var n := ("grains_" if r is ParticleProcessMaterial else "plain_") + key.md5_text().left(8); if not seen.has(n): _put(n, m)
