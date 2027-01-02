@tool
extends "res://scripts/plain_import.gd"
## For what people build: keeps beside each part what casts its shadow, root meta `shades`, {name of the part: mesh}. A shadow has no material, so all that moves alike is one
## surface. A building has eleven, and each was drawn once more for every cascade of the sun. Made here and not when it is needed, because reading a mesh back from the graphics
## card makes the frame wait. Set as `import_script/path` in the .import file of a new building or trim.
const NONE := ["gleam", "flame", "steed", "wick"]   ## casts no shadow, see their shaders
const OWN := ["pistil", "sun", "seed", "leaf", "leafdark", "leafcrown", "petal", "petalwhite", "fruit", "bloom", "blossom", "bark", "bough", "boughrose", "feather", "featherdark", "frond", "leafgold", "pane", "tube", "paper"]   ## sways or is seen through by a shader of its own, and stays by itself
func _post_import(scene: Node) -> Object:
	super(scene); var all := {}
	for m: Node in scene.find_children("*", "", true, false):
		var mesh: Variant = m.get("mesh"); if not mesh is Mesh and not mesh is ImporterMesh or m.name == "cloud": continue   # nobody builds in the shade of a cloud
		var l := {}   # the material it stands for -> surfaces
		for i: int in mesh.get_surface_count():
			var n: String = (mesh.surface_get_material(i) if mesh is Mesh else mesh.get_surface_material(i)).resource_name; if n in NONE: continue
			var k := n if n in OWN else ""; if not l.has(k): l[k] = []
			l[k].append([n, mesh.surface_get_arrays(i) if mesh is Mesh else mesh.get_surface_arrays(i)])
		var r := ArrayMesh.new()
		for k: String in l:
			var names: Array = l[k].map(func(q: Array) -> String: return q[0]).filter(func(n: String) -> bool: return n != "belt"); var mat := ShaderMaterial.new(); mat.resource_name = names[0] if names else "belt"   # the water of a stream ripples, its bed does not
			r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _joined(l[k].map(func(q: Array) -> Array: return q[1]), k != "")); r.surface_set_material(r.get_surface_count() - 1, mat)
		if r.get_surface_count() < mesh.get_surface_count(): all[String(m.name)] = r
	scene.set_meta("shades", all); return scene
## whole: with all that its shader reads. Else only the places, and the UVs of what has wheels of its own, see `clockwork` in surf.gdshaderinc: most corners then fall together.
func _joined(l: Array, whole: bool) -> Array:
	var t := SurfaceTool.new(); t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a: Array in l:
		if not whole: for k in Mesh.ARRAY_MAX: if not k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]: a[k] = null
		var one := ArrayMesh.new(); one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); t.append_from(one, 0, Transform3D.IDENTITY)
	t.deindex(); t.index(); return t.commit_to_arrays()
