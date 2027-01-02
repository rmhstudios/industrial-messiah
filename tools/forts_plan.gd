extends SceneTree
## Bakes the walls of the houses' fortresses from their models into assets/forts/plans.txt, for the raiders: after every change to the models of
## assets/models/forts or to the tables in scripts/sim/forts.gd. `godot --headless --path . -s tools/forts_plan.gd`, 5 s. tests/rules/forts.gd compares.
## One block for each house, 1 to 3, a line for each half metre from -z to +z. '#' shut and high, 'o' shut and low, '.' free, see native/src/fort.rs.

## Three corners for each triangle of what stops a body, in the model's frame.
static func tris(model: String) -> PackedVector3Array:
	var r := PackedVector3Array(); var model_root: Node = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
	for mi: MeshInstance3D in model_root.find_children("*", "MeshInstance3D", true, false):
		var x := mi.transform; var q := mi.get_parent()
		while q is Node3D and q != model_root: x = q.transform * x; q = q.get_parent()
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if Forts.soft(model, m.resource_name if m else ""): continue
			var a: Array = mi.mesh.surface_get_arrays(i); var at: PackedVector3Array = x * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for k: int in (a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else range(at.size())): r.append(at[k])
	model_root.free(); return r

## The plan of one house as text.
static func bake(house: int) -> String:
	var grid := PackedByteArray(); var known := {}
	for q: Array in Forts.rows(house):
		if not known.has(q[0]): known[q[0]] = tris(q[0])
		grid = NativeFort.bake(Transform3D(Basis(Vector3.UP, deg_to_rad(q[3])), Vector3(q[1], 0, q[2])) * (known[q[0]] as PackedVector3Array), grid)
	var lines := PackedStringArray(); var n := Forts.CELLS
	for y in n:
		var line := ""; for x in n: line += ".o#"[grid[y * n + x]]
		lines.append(line)
	return "\n".join(lines) + "\n"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(Forts.PLANS.get_base_dir())
	var f := FileAccess.open(Forts.PLANS, FileAccess.WRITE); f.store_string("\n".join([1, 2, 3].map(bake))); f.close(); print("baked ", Forts.PLANS); quit()
