class_name Levels
## How finely things are drawn at which distance. A plant is made of pieces, and the further off it is the fewer of them are left, each by itself and
## without a seam: shaders/levels.gdshaderinc says how many, for every plant by its own distance. The meshes here only leave out what is not to
## be seen any more from there on (native/src/levels.rs), so that far ones cost little.

const WHOLE := 24       ## a piece of more triangles than this is no leaf but the body they sit on, and stays
const FALL := 2.0       ## as in the shader
const FULL := 1.3334
## How a kind of plant gets plainer. near: metres up to which all of it is drawn, with Levels.reach 1. thin: surfaces whose pieces are counted. steps: for each mesh the share
## of pieces it holds, and how finely their own shape is kept, in metres. rest: the same for all other surfaces. late: a mesh waits until so many times `near`. trunk: from this mesh on bark is that of the shape for shadows
const TREE := {near = 32.0, thin = ["leafcrown", "leafdark", "blossom", "fruit"], trunk = 4, rest = [0.0, 0.02, 0.05, 0.08, 0.14, 0.2, 0.3, 0.4],
	steps = [Vector2(1.0, 0.0), Vector2(1.0, 0.03), Vector2(0.45, 0.07), Vector2(0.2, 0.12), Vector2(0.08, 0.25), Vector2(0.04, 0.4), Vector2(0.02, 0.5), Vector2(0.01, 0.6)]}
const FLOWER := {near = 20.0, thin = ["leaf", "petal", "petalwhite", "pistil", "gild"], rest = [0.0, 0.02, 0.04, 0.07, 0.12],   # heads with all that hangs on them: three are always left
	steps = [Vector2(1.0, 0.0), Vector2(1.0, 0.02), Vector2(0.7, 0.035), Vector2(0.45, 0.07), Vector2(0.3, 0.12)], late = [0.0, 0.0, 0.0, 0.0, 3.5]}
const SUN := {near = 20.0, thin = [], rest = FLOWER.rest, steps = FLOWER.steps, late = FLOWER.late}
const GRASS := {near = 6.5, thin = ["leaf"], rest = [0.0, 0.0, 0.0, 0.0], steps = [Vector2(1.0, 0.0), Vector2(0.45, 0.0), Vector2(0.2, 0.1), Vector2(0.08, 0.1)]}   # blades
const KINDS := {olive = TREE, cypress = TREE, pomegranate = TREE, deadtree = TREE, lily = FLOWER, lilywhite = FLOWER, sunflower = SUN, tuft = GRASS}
static var _made := {}
static var now := 1.0   ## `reach` of the picture being drawn, kept by Garden
static var lens := 1.0   ## the same without the setting, for what has one of its own

## Metres from which a plain model takes the place of a whole one: where the two can no longer be told apart at 1080p, so a long lens sends it further out.
static func plain(m: float) -> float: return m * now
## Something drawn only from so many metres and until so many, which go along with the lens. 0: no such limit.
static func between(n: GeometryInstance3D, near_end: float, to: float) -> void: n.set_meta("between", Vector2(near_end, to)); n.add_to_group(&"between"); _range(n)
static func _range(n: GeometryInstance3D) -> void: var q: Vector2 = n.get_meta("between") * now; n.visibility_range_begin = q.x; n.visibility_range_end = q.y
## The lens or a setting has changed.
static func turn(r: float, tree: SceneTree) -> void:
	now = r; RenderingServer.global_shader_parameter_set("reach", r); for n: GeometryInstance3D in tree.get_nodes_in_group(&"between"): _range(n)

## The share of pieces at this distance, with whole.x * reach = `near`. least: whole.y
static func share(d: float, near: float, least := 0.0) -> float: return clampf(FULL * pow(near / maxf(d, 0.1), FALL), least, FULL)
## From how many times `near` on a mesh is enough.
static func from(how: Dictionary, step: int) -> float: return maxf(pow(FULL / how.steps[step].x, 1.0 / FALL), how.late[step] if how.has("late") else 0.0) if step else 0.0
## The same in metres, for all meshes of a kind. r: what the shader reads as `reach`, and what it has for this kind alone.
static func starts(how: Dictionary, r: float) -> PackedFloat32Array: return PackedFloat32Array(range(how.steps.size()).map(func(k: int) -> float: return from(how, k) * how.near * r))
## How much further than usual everything is drawn finely: the setting, the lens and how large the picture is.
static func reach(c: Camera3D) -> float:
	var high := float(c.get_window().size.y) if c.is_inside_tree() else 1080.0
	lens = clampf(0.6 / tan(deg_to_rad(c.fov) * 0.5), 0.8, 3.0) * clampf(sqrt(high / 1080.0), 0.8, 1.4)
	return sqrt(float(Settings.v.lod)) * lens
## For the shader: metres, and the share that is always left. Of grass nothing is.
static func whole(n: String, r := 1.0) -> Vector2: var how: Dictionary = KINDS[n]; return Vector2(how.near * r, 0.0 if how == GRASS else how.steps[-1].x)
## The meshes of a model, the finest first.
static func of(n: String) -> Array[ArrayMesh]:
	if _made.has(n): return _made[n]
	var r: Array[ArrayMesh] = []; var how: Dictionary = KINDS[n]; var mesh: ArrayMesh = Mats.model(n)[0].mesh; var nat := NativeLevels.new(); var made := []; var heads := PackedVector4Array(); var kinds := range(mesh.get_surface_count()).map(func(i: int) -> String: return Mats.kind(mesh.surface_get_material(i)))
	if how == FLOWER: for i in kinds.size(): if kinds[i].begins_with("petal"): heads = nat.heads(mesh.surface_get_arrays(i))
	for i in kinds.size():
		var thin: bool = kinds[i] in how.thin; var steps := PackedVector2Array(how.steps if thin else how.rest.map(func(g: float) -> Vector2: return Vector2(1.0, g)))
		made.append(nat.thin(mesh.surface_get_arrays(i), steps, 0 if not thin else WHOLE if how == TREE and kinds[i] != "fruit" else 1000, how == GRASS, heads))
	for k: int in how.steps.size():
		var out := []
		for i in kinds.size():
			if k >= how.get("trunk", INF) and kinds[i] == "bark" and ResourceLoader.exists("res://assets/models/%sfar.glb" % n): out.append((Mats.model(n + "far")[0].mesh.get("_surfaces") as Array)[0]); continue
			if (made[i][k][Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty(): continue
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[i][k], [], {}, Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); m.surface_set_material(0, mesh.surface_get_material(i)); out.append((m.get("_surfaces") as Array)[0])
		var a := ArrayMesh.new(); a.set("_surfaces", out); r.append(a)
	_made[n] = r; return r
