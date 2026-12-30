extends Feature
## What is seen of the manna works: the wheel and what stands round it, what makes it that house's, what is left of one that was broken, and its smoke.
## Where each stands comes from `Diggings.places`, whether and how from the host. The rules are in scripts/sim/parts/diggings.gd.

const FAR := 90.0    ## metres from which the plain shapes show
const TURN := 0.35   ## radians a second the wheel goes round
var at := {}         ## field -> [broken, percent of its health], of those that stand or lie broken
var works := {}      ## field -> {q, root, whole, broken, smoke, wheel: [node, its place, the middle it turns about, the axle]}
var _dyed := {}      ## house -> material of its cloth
var _a := 0.0

func _ready() -> void:
	for q: Dictionary in Diggings.places(w.terrain):
		var root := Node3D.new(); root.position = w.terrain.at(q.at); root.rotation.y = q.yaw; root.visible = false; add_child(root)
		var e := {q = q, root = root, whole = _both("works", q.house), broken = _both("works_broken", q.house), wheel = []}
		for n: Node3D in [_both("works_%d" % q.house, q.house), e.whole, e.broken]: root.add_child(n)
		var m: MeshInstance3D = e.whole.find_child("wheel", true, false)
		if m: var box := m.mesh.get_aabb(); var thin := box.size.min_axis_index(); e.wheel = [m, m.transform, box.get_center(), Vector3(float(thin == 0), float(thin == 1), float(thin == 2))]
		e.smoke = w.fx.emitter("smoke", 24, w.fx.proc(3.6, 0.9, Vector2(0.8, 2.2), Vector3.UP, 20.0, Vector3(3.5, 0.2, 2.5), Vector3(0.5, 0.6, 0.2), 2.8, 0.7), 3.6); e.smoke.position = root.position + Vector3.UP; e.smoke.emitting = false; add_child(e.smoke)
		works[q.field] = e
static func _path(n: String) -> String:
	var p := "diggings/" + n
	if not ResourceLoader.exists("res://assets/models/%s.glb" % p): return "camps/tent_big"   # FALLBACK until the models of the works are in: take this line out
	return p
## A model and its plain shape for the distance, the cloth of both in the colour of the house.
func _both(n: String, house: int) -> Node3D:
	var r := Node3D.new(); r.name = n
	for far in [false, true]:
		var node := Mats.node(_path(n + ("_far" if far else ""))); r.add_child(node)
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
