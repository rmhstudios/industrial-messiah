extends Feature
## What is seen of the manna works: the wheel and what stands round it, what makes it that house's, what is left of one that was broken, and its smoke.
## Where each stands comes from `Diggings.places`, whether and how from the host. The rules are in scripts/sim/parts/diggings.gd.

const FAR := 90.0    ## metres from which the plain shapes show
const TURN := 0.35   ## radians a second the wheel goes round
const FOOT := Vector2(14.6, 11.6); const SINK := 0.4   ## metres of the stone footing under a works, and how far it goes into the lowest ground there
var at := {}         ## field -> [broken, percent of its health], of those that stand or lie broken
var works := {}      ## field -> {q, root, whole, broken, smoke, wheel: [node, its place, the middle it turns about, the axle]}
var _dyed := {}      ## house -> material of its cloth
var _a := 0.0

func _ready() -> void:
	for q: Dictionary in Diggings.places(w.terrain):
		var lie := _lie(q); var root := Node3D.new(); root.position = Vector3(q.at.x, lie.x, q.at.y); root.rotation.y = q.yaw; root.visible = false; add_child(root)
		var e := {q = q, root = root, whole = _both("works", q.house), broken = _both("works_broken", q.house), wheel = [], foot = lie.x - lie.y}
		if e.foot > 0.05: _footing(e)
		for n: Node3D in [_both("works_%d" % q.house, q.house), e.whole, e.broken]: root.add_child(n)
		var m: MeshInstance3D = e.whole.find_child("wheel", true, false)
		if m: var box := m.mesh.get_aabb(); var thin := box.size.min_axis_index(); e.wheel = [m, m.transform, box.get_center(), Vector3(float(thin == 0), float(thin == 1), float(thin == 2))]
		e.smoke = w.fx.emitter("smoke", 24, w.fx.proc(3.6, 0.9, Vector2(0.8, 2.2), Vector3.UP, 20.0, Vector3(3.5, 0.2, 2.5), Vector3(0.5, 0.6, 0.2), 2.8, 0.7), 3.6); e.smoke.position = root.position + Vector3.UP; e.smoke.emitting = false; add_child(e.smoke)
		works[q.field] = e
## On uneven rock it stands level with the highest ground under it: [its height, the lowest ground there].
func _lie(q: Dictionary) -> Vector2:
	var hi := -1e9; var lo := 1e9
	for i in range(-7, 8):
		for j in range(-6, 7): var o := (q.at as Vector2) + Vector2(i * FOOT.x / 14.0, j * FOOT.y / 12.0).rotated(-q.yaw); var y := w.terrain.height(o.x, o.y); hi = maxf(hi, y); lo = minf(lo, y)
	return Vector2(hi, lo)
## Stone under it down to the lowest ground, with a step around where that is deep, so that nothing floats. Bodies meet it.
func _footing(e: Dictionary) -> void:
	var deep: float = e.foot + SINK; var steps := [[FOOT, 0.0]]; if deep > 1.4: steps.append([FOOT + Vector2.ONE * 1.6, deep * 0.5])   # [size, how far its top lies under the works]
	var plain := PackedVector3Array(); var st := SurfaceTool.new(); var core := SurfaceTool.new(); var block := BoxMesh.new()   # plain boxes to stand on, courses of hewn blocks to see
	for q: Array in steps:
		var size := Vector3(q[0].x, deep - q[1], q[0].y); var mid_at := Vector3(0, -(deep + q[1]) * 0.5, 0)
		block.size = size; plain.append_array(Transform3D(Basis(), mid_at) * block.get_faces())
		block.size = size - Vector3(0.3, 0.02, 0.3); core.append_from(block, 0, Transform3D(Basis(), mid_at))
		var courses := maxi(1, roundi(size.y / 0.55)); var high := size.y / courses
		for c in courses:
			for side in 4:
				var turn := Basis(Vector3.UP, side * PI * 0.5); var run: float = q[0].x if side % 2 == 0 else q[0].y; var out: float = (q[0].y if side % 2 == 0 else q[0].x) * 0.5
				var n := maxi(1, roundi(run / 2.2)); var long := run / n
				for i in n + (c % 2):   # every other course is set off by half a block
					var from := maxf(-run * 0.5, -run * 0.5 + (i - 0.5 * (c % 2)) * long); var to := minf(run * 0.5, -run * 0.5 + (i + 1 - 0.5 * (c % 2)) * long)
					block.size = Vector3(to - from - 0.07, high - 0.07, 0.4 + 0.08 * ((i * 7 + c * 3 + side) % 3))
					st.append_from(block, 0, Transform3D(turn, Vector3(0, -q[1] - (c + 0.5) * high, 0) + turn * Vector3((from + to) * 0.5, 0, out - 0.2)))
	var mesh := st.commit(); core.commit(mesh); mesh.surface_set_material(0, Mats.slot("stone")); mesh.surface_set_material(1, Mats.slot("concrete2")); var node := MeshInstance3D.new(); node.mesh = mesh; e.root.add_child(node)
	var tris := Transform3D(Basis(Vector3.UP, e.q.yaw), Vector3.ZERO) * plain; var at: Vector3 = e.root.position
	var tile := Vector2i(floori(at.x / Data.TILE), floori(at.z / Data.TILE)) - Vector2i.ONE * 6; var mid := Vector2(tile * 2) + Vector2.ONE * 12.0
	for i in tris.size(): tris[i] += Vector3(at.x - mid.x, deep, at.z - mid.y)
	var shape := "footing/%d" % e.q.field; w.solid.shape(shape, 12, tris)
	e.solid = [-(90000 + e.q.field), shape, tile, Transform3D(Basis(), Vector3(mid.x, at.y - deep, mid.y))]
## A model and its plain shape for the distance, the cloth of both in the colour of the house.
func _both(n: String, house: int) -> Node3D:
	var r := Node3D.new(); r.name = n
	var both := ResourceLoader.exists("res://assets/models/diggings/%s_far.glb" % n)   # what lies broken is low: it needs none
	for far: bool in [false, true] if both else [false]:
		var node := Mats.node("diggings/" + n + ("_far" if far else "")); r.add_child(node)
		for m: MeshInstance3D in node.get_children():
			if far: m.visibility_range_begin = FAR
			else: m.visibility_range_end = FAR
			for i in m.mesh.get_surface_count():
				var mat := m.mesh.surface_get_material(i); if Mats.kind(mat) != "house": continue
				if not _dyed.has(house): _dyed[house] = mat.duplicate(); _dyed[house].set_shader_parameter("tint", (Data.HOUSES[house].color as Color).lightened(0.12))
				m.set_surface_override_material(i, _dyed[house])
	return r

func state(d: Dictionary) -> void:
	at = {}; for q: Array in d.get("at", []): at[q[0]] = [q[1], q[2]]
	for f: int in works:
		var e: Dictionary = works[f]; var here := at.has(f); var down: bool = here and at[f][0]; e.root.visible = here; e.whole.visible = not down; e.broken.visible = down
		if e.smoke.emitting != down: e.smoke.emitting = down
		if here != e.get("here", false):
			e.here = here
			if here: w.garden.root(e.q.at, 0.0, 9)   # nothing grows through it
			else: w.garden.unroot(e.q.at)
			if e.has("solid"):
				if here: w.solid.lay(e.solid[0], e.solid[1], e.solid[2], 12, e.solid[3])
				else: w.solid.drop_it(e.solid[0])
func step(dt: float) -> void:
	_a = fposmod(_a + dt * TURN, TAU); var cam := w.cam_pos()
	for f: int in at:
		var e: Dictionary = works[f]; if at[f][0] or e.wheel.is_empty() or e.root.position.distance_to(cam) > FAR + 10.0: continue
		var c: Vector3 = e.wheel[2]; e.wheel[0].transform = e.wheel[1] * Transform3D(Basis(e.wheel[3], _a), c - Basis(e.wheel[3], _a) * c)
## One walks round a whole one, and over what is left of a broken one.
func round(p: Vector2, r: float) -> Vector2:
	for f: int in at:
		var q: Dictionary = works[f].q; if at[f][0] or p.distance_to(q.at) > 12.0: continue
		var l := (p - (q.at as Vector2)).rotated(q.yaw)
		for c: Array in Data.DIGGINGS.solid:
			var o := Vector2(c[0], c[1]); var far: float = c[2] + r
			if l.distance_to(o) < far: l = o + (l - o).normalized() * far
		p = q.at + l.rotated(-q.yaw)
	return p
func warm(stand: Node3D) -> void:
	for h in 4: for n: String in ["works", "works_broken", "works_%d" % h]: var m := _both(n, h); m.scale = Vector3.ONE * 0.02; stand.add_child(m)
