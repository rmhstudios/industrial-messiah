class_name Levels
## How finely things are drawn at which distance. A plant is made of pieces, and the further off it is the fewer of them are left, each by itself and
## without a seam: shaders/levels.gdshaderinc says how many, for every plant by its own distance. The meshes here only leave out what is not to
## be seen any more from there on (native/src/levels.rs), so that far ones cost little.

## For each mesh: the share of pieces it holds, and how finely their own shape is kept, in metres
const STEPS: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(1.0, 0.03), Vector2(0.45, 0.07), Vector2(0.2, 0.12), Vector2(0.08, 0.25), Vector2(0.04, 0.4), Vector2(0.02, 0.5), Vector2(0.01, 0.6)]
const BARK := [0.0, 0.02, 0.05, 0.08, 0.14, 0.2, 0.3, 0.4]   ## the same for bark
const TRUNK := 4        ## from this mesh on a tree with a crown has a plain trunk, that of its shape for shadows
const WHOLE := 24       ## a piece of more triangles than this is no leaf but the body they sit on, and stays
const FALL := 2.0       ## as in the shader
const FULL := 1.3334
const TREE := 48.0      ## metres to which a tree shows every leaf, with Levels.reach 1
## model: [metres up to which it is whole, surfaces whose pieces are counted]
const KINDS := {olive = [TREE, ["leafcrown"]], cypress = [TREE, ["leafdark"]], pomegranate = [TREE, ["blossom", "fruit"]], deadtree = [TREE, []]}
static var _made := {}

## The share of pieces at this distance, with whole.x * reach = `near`.
static func share(d: float, near: float) -> float: return clampf(FULL * pow(near / maxf(d, 0.1), FALL), STEPS[-1].x, FULL)
## From how many times `near` on a mesh is enough.
static func from(step: int) -> float: return pow(FULL / STEPS[step].x, 1.0 / FALL) if step else 0.0
static func starts(r: float) -> PackedFloat32Array: return PackedFloat32Array(range(STEPS.size()).map(func(k: int) -> float: return from(k) * TREE * r))
## How much further than usual everything is drawn finely: the setting, the lens and how large the picture is.
static func reach(c: Camera3D) -> float:
	var high := float(c.get_window().size.y) if c.is_inside_tree() else 1080.0
	return sqrt(float(Settings.v.lod)) * clampf(0.6 / tan(deg_to_rad(c.fov) * 0.5), 0.8, 3.0) * clampf(sqrt(high / 1080.0), 0.8, 1.4)
## For the shader: metres, and the share that is always left.
static func whole(n: String) -> Vector2: return Vector2(KINDS[n][0], STEPS[-1].x)
## The meshes of a model, the finest first.
static func of(n: String) -> Array[ArrayMesh]:
	if _made.has(n): return _made[n]
	var r: Array[ArrayMesh] = []; var mesh: ArrayMesh = Mats.model(n)[0].mesh; var nat := NativeLevels.new(); var thin := {}
	for i in mesh.get_surface_count():
		if Mats.kind(mesh.surface_get_material(i)) in KINDS[n][1]: thin[i] = nat.thin(mesh.surface_get_arrays(i), PackedVector2Array(STEPS), WHOLE if Mats.kind(mesh.surface_get_material(i)) != "fruit" else 1000)
	for i in mesh.get_surface_count(): if not thin.has(i): thin[i] = nat.thin(mesh.surface_get_arrays(i), PackedVector2Array(BARK.map(func(g: float) -> Vector2: return Vector2(1.0, g))), 0)
	for k in STEPS.size():
		var out := []
		for i in mesh.get_surface_count():
			if k >= TRUNK and Mats.kind(mesh.surface_get_material(i)) == "bark" and ResourceLoader.exists("res://assets/models/%sfar.glb" % n): out.append((Mats.model(n + "far")[0].mesh.get("_surfaces") as Array)[0]); continue
			if (thin[i][k][Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty(): continue
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, thin[i][k], [], {}, Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); m.surface_set_material(0, mesh.surface_get_material(i)); out.append((m.get("_surfaces") as Array)[0])
		var a := ArrayMesh.new(); a.set("_surfaces", out); r.append(a)
	_made[n] = r; return r
