class_name Ark
extends Node3D
## The gopher ark as it lies and swims there: the stage it has come to, its ramp, the two hatches in it and the eight seats. Names, places and angles of the
## models are those of tools/blender/eden.py. Where the hull ends is told in metres here and drawn there.

const A := Data.ARK; const HALF := 13.0; const ROUND := 7.0   ## the hull from above: a line that long to both sides of the middle, and so far round it
const LAMPS := [Vector3(0, 10.85, -22.85), Vector3(7.54, 4.85, 7)]
var w: World; var at := Vector2.INF; var yaw := 0.0; var stage := -1; var floor_ := 0.0; var afloat := 0.0   ## floor_: the ground under its keel, afloat: metres over it
var _stages: Array[Node3D] = []; var _seats := []; var _t := 0.0; var _lamps: Array[OmniLight3D] = []; var _hatches: Array[Node3D] = []
func _init(world: World) -> void: w = world; visible = false
## Made when there is an ark. The models themselves were loaded behind the cover.
func _make() -> void:
	if _stages: return
	for i in 4:
		var n := "ark%d" % i; var m := Mats.node(n); m.visible = false; add_child(m); _stages.append(m); var l := places(n, "seat"); _seats.append(l)
	for x in [-5.0, 5.0]: var h := Mats.node("hatch"); h.position = Vector3(x, 0, 0); add_child(h); _hatches.append(h)
	for q: Vector3 in LAMPS: var o := OmniLight3D.new(); o.position = q; o.light_color = Color(1.0, 0.74, 0.42); o.omni_range = 11.0; o.light_energy = 0.0; o.shadow_enabled = false; add_child(o); _lamps.append(o)
## The eight places of that name in a model, which `Mats.node` leaves out because nothing is drawn there.
static func places(model: String, what: String) -> Array:
	var root: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate(); var r := range(1, 9).map(func(i): var n := root.get_node_or_null(what + str(i)) as Node3D; return n.transform if n else Transform3D.IDENTITY); root.free(); return r
func lay(c: Vector2, turn: float) -> void:
	if visible and at == c and yaw == turn: return
	_make(); at = c; yaw = turn; visible = true; floor_ = -INF; var g := ground()
	for y in range(g.position.y, g.end.y + 1): for x in range(g.position.x, g.end.x + 1): floor_ = maxf(floor_, w.terrain.bed_height(x * Data.TILE, y * Data.TILE))
	basis = Basis(Vector3.UP, yaw); position = Vector3(at.x, floor_, at.y)
func gone() -> void: visible = false; at = Vector2.INF; stage = -1
func ground() -> Rect2i: return Flood._tiles(at, yaw)
## storeys: which of the three stand. Without the first it stays a raft, whatever else has been brought.
func build(storeys: Array) -> void:
	var n: int = storeys.count(true) if storeys[0] else 0; if n == stage: return
	if stage >= 0 and n > stage: Sfx.play("build", global_position + Vector3.UP * 4.0); for i in 5: w.fx.burst("land", to_global(Vector3(0, 3.0 + n * 1.6, -14.0 + i * 7.0)))
	stage = n; for i in 4: _stages[i].visible = i == n
	for h in _hatches: h.visible = n < 2   # deeper in it than one can look
	_lamps[1].visible = n >= 2
## Every frame, once the water stands where it does.
func swim(dt: float, water: float) -> void:
	if not visible: return
	_t += dt; afloat = maxf(0.0, water - A.draft - floor_); var k := smoothstep(0.0, 0.6, afloat)
	position.y = floor_ + afloat + sin(_t * 0.8) * 0.07 * k; basis = Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(sin(_t * 0.53) * 0.006, 0.0, sin(_t * 0.71) * 0.014) * k)
	var ramp: Node3D = _stages[stage].get_node_or_null("ramp"); if ramp: ramp.rotation.z = lerpf(0.0, 0.42, smoothstep(0.05, 0.6, afloat))   # drawn up level once she floats. From then on one comes aboard out of the water
	for l in _lamps: l.light_energy = 1.4 * w.sky.dark
func bobs() -> float: return smoothstep(0.0, 0.6, afloat)
func seat(i: int) -> Transform3D: return transform * (_seats[maxi(stage, 0)][i % 8] as Transform3D) if visible else Transform3D(Basis(), w.player.pos)
func _in(p: Vector2) -> Vector2: return (p - at).rotated(yaw)
## Metres from the hull, and where somebody ends up who walks into it. On the ground the ramp is in the way as well.
func gap(p: Vector2) -> float: var q := _in(p); return maxf(0.0, Vector2(q.x, maxf(absf(q.y) - HALF, 0.0)).length() - ROUND)
func round(p: Vector2, r: float) -> Vector2:
	if not visible or absf(p.x - at.x) > 23.0 or absf(p.y - at.y) > 23.0: return p
	var q := _in(p); var mid := Vector2(0.0, clampf(q.y, -HALF, HALF)); var d := q - mid; var n := d.length()
	if n < ROUND + r: q = mid + (d / n if n > 0.01 else Vector2.RIGHT) * (ROUND + r)
	if afloat < 0.7:
		var s := q - Vector2(9.8, A.ramp.z); var h := Vector2(3.0, 1.5) + Vector2.ONE * r
		if absf(s.x) < h.x and absf(s.y) < h.y: q = Vector2(q.x, A.ramp.z + h.y * (1.0 if s.y >= 0.0 else -1.0)) if h.y - absf(s.y) < h.x - s.x else Vector2(9.8 + h.x, q.y)
	return at + q.rotated(-yaw)
## Where the way into the hold is, in the world.
func door() -> Vector3: return transform * Vector3(8.0, 3.2, A.ramp.z)
## How far along that look the hull is met, INF: not at all.
func seen(o: Vector3, d: Vector3) -> float:
	var i := transform.affine_inverse(); var a := i * o; var hit: Variant = AABB(Vector3(-7.4, 0.0, -20.5), Vector3(14.8, 11.0, 41.0)).intersects_ray(a, i.basis * d); return INF if hit == null else a.distance_to(hit)
