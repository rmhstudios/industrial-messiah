@tool
extends EditorScenePostImport
## Models bring only the names of their materials, Mats dresses them. What the file calls a material would be compiled at start and never drawn.
func _post_import(scene: Node) -> Object:
	var bare := {}
	for m: Node in scene.find_children("*", "", true, false):
		var mesh = m.get("mesh"); if not mesh is Mesh and not mesh is ImporterMesh: continue
		for i in mesh.get_surface_count():
			var o: Material = mesh.surface_get_material(i) if mesh is Mesh else mesh.get_surface_material(i); var n := o.resource_name if o else "hull"
			if not bare.has(n): var b := ShaderMaterial.new(); b.resource_name = n; bare[n] = b
			if mesh is Mesh: mesh.surface_set_material(i, bare[n])
			else: mesh.set_surface_material(i, bare[n])
	return scene
