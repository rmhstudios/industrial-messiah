@tool
extends "res://scripts/plain_import.gd"
## Keeps of a model what `Solid.tris` would take from it: root meta `firm`, {material: three corners for each triangle}. For models that are first loaded while
## people play: reading a mesh back from the graphics card makes every frame wait. Set as `import_script/path` in the .import file of the model.
func _post_import(root: Node) -> Object:
	var all := {}
	for mi: Node in root.find_children("*", "", true, false):
		if not (mi is MeshInstance3D or mi is ImporterMeshInstance3D) or mi.name != "body": continue
		var x: Transform3D = mi.transform; var q := mi.get_parent()
		while q is Node3D and q != root: x = q.transform * x; q = q.get_parent()
		var m: Resource = mi.mesh
		for i in m.get_surface_count():
			var a: Array = m.surface_get_arrays(i) if m is ArrayMesh else m.get_surface_arrays(i); var om: Material = m.surface_get_material(i) if m is ArrayMesh else m.get_surface_material(i)
			var at: PackedVector3Array = x * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array); var ix: Variant = a[Mesh.ARRAY_INDEX]; var k: String = om.resource_name if om else "hull"; var r: PackedVector3Array = all.get(k, PackedVector3Array())
			if ix == null or ix.is_empty(): r.append_array(at)
			else: var from := r.size(); r.resize(from + ix.size()); for j in ix.size(): r[from + j] = at[ix[j]]
			all[k] = r
	root.set_meta("firm", all); return super(root)
