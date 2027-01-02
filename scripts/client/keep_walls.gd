class_name KeepWalls extends RefCounted
## The walls of one standing keep, in world coordinates, the same on host and client. native/src/keep.rs answers in map metres, this puts them into
## the world and knows which blocks there are. No nodes. Who stands where is told by `Terrain.walls`, the walls that stand.
##
## Blocks that are switched with `block(id, on)`: a prop of `Keeps.PROPS[id]` by its place in that list (veils and shields on wheels among them), and these.
## INNER the inner gate (on), GATE the outer one (off), CELL the bars before the angel (on), ALTAR, CASKET - n the n-th casket, FIRE - n a fire that stands free.
const INNER := -1; const GATE := -2; const CELL := -3; const ALTAR := -4; const CASKET := -10; const FIRE := -100
const STEP := 0.55   ## as `Solid.STEP`. Nothing here may lean on the client: the rules ask it too
const R := 0.3; const EYE := 1.5; const CEILING := 14.0   ## a body, the eyes of whoever walks, metres above the floor below which nothing flies over a keep
## How high each prop with a `Keeps.SIZE` is, and the veils, which hide but hold nobody until `block` says so: whoever cuts them does that.
const HIGH := {bed = 1.0, table = 1.7, stool = 0.9, agag_couch = 1.2, agag_screen = 2.4, agag_tower = 9.0, nimrod_mantlet = 2.2, nimrod_cage = 2.2, nimrod_hides = 3.0,
	tubal_anvil = 1.1, tubal_furnace = 6.0, tubal_bellows = 2.6, tubal_trough = 0.9, tubal_ingots = 0.8, tubal_crucible = 1.4}
const VEIL := Vector2(1.6, 0.14); const POST := Vector2(0.2, 0.55); const POSTS := 2.5   ## half a veil, half a post of a hammer frame, and how far each post stands from its middle

var id := ""; var nat := NativeKeep.new(); var mid := Vector2.ZERO; var y := 0.0; var turn := 0
var _to := Transform2D(); var _from := Transform2D()   ## map to world and back

static func make(ter: Terrain, keep: String) -> KeepWalls:
	var k := KeepWalls.new(); k.id = keep; k.mid = Keeps.middle(ter, keep); k.turn = Keeps.turn(keep); k.y = Keeps.floor_y(ter, keep); k._to = Keeps.frame(ter, keep); k._from = k._to.affine_inverse()
	k.nat.lay(PackedStringArray(Keeps.MAPS[keep]), blocks(keep), Keeps.HIGH[keep]); k.nat.place(k.mid, k.turn, k.y); k.nat.set_block(GATE, false)
	for i in Keeps.PROPS[keep].size(): if Keeps.PROPS[keep][i][0] == "agag_veil": k.nat.set_block(i, false)
	return k
## Everything solid that is no wall: [id, x, z, half x, half z, quarter turns, from, to] each, see `NativeKeep.lay`.
static func blocks(keep: String) -> PackedFloat32Array:
	var o := PackedFloat32Array(); var add := func(i: int, m: Vector2, h: Vector2, q: int, from: float, to: float) -> void: o.append_array([i, m.x, m.y, h.x, h.y, q, from, to])
	var props: Array = Keeps.PROPS[keep]
	for i in props.size():
		var p: Array = props[i]; var name_: String = p[0]; var m := Keeps.spot(p[1], p[2]); var q: int = p[3]; var up: float = p[4] if p.size() > 4 else 0.0; var big: float = p[5] if p.size() > 5 else 1.0
		if up > 2.5: continue   # hangs over the heads
		if name_ == "agag_veil":
			add.call(i, m, VEIL, q, 0.0, 5.0)
		elif name_ == "tubal_hammerframe":
			for e in [-POSTS, POSTS]: add.call(i, m + (Vector2(e, 0.0) if q % 2 == 0 else Vector2(0.0, e)), POST, q, 0.0, 5.4)
		elif Keeps.SIZE.has(name_):
			add.call(i, m, Keeps.SIZE[name_] * big, q, up, up + HIGH.get(name_, 2.0))
	for d: Array in [["G", GATE], ["I", INNER]]: for q: Array in Keeps.pairs(keep, d[0]): add.call(d[1], q[0], Vector2(2.0, 0.4) if q[1] else Vector2(0.4, 2.0), 0, 0.0, Keeps.HIGH[keep])
	var door := Keeps.cell(keep); add.call(CELL, door[0], Vector2(2.0, 0.2) if door[1] else Vector2(0.2, 2.0), 0, 0.0, 5.0)
	for q: Array in Keeps.pairs(keep, "A"): add.call(ALTAR, q[0], Keeps.SIZE.altar, 0 if q[1] else 1, 0.0, 1.0)
	var caskets := Keeps.all(keep, "c")
	for n in caskets.size(): var t := caskets[n]; add.call(CASKET - n, Keeps.spot(t.x, t.y), Keeps.SIZE.casket, maxi(_away(keep, t), 0), 0.0, 0.8)
	# fires on the floor: those that are a thing of their own, see tools/keep.gd
	var fire: Vector2 = Keeps.SIZE.get({nimrod = "nimrod_fire", tubal = "tubal_crucible"}.get(keep, ""), Vector2.ZERO)
	if fire != Vector2.ZERO:
		var n := 0
		for t in Keeps.all(keep, "f"): if _away(keep, t) < 0 or not Keeps.roofed(keep, t.x, t.y): add.call(FIRE - n, Keeps.spot(t.x, t.y), fire, 0, 0.0, 1.2); n += 1
	return o
## The side of a tile that looks away from a wall, as quarter turns, or -1.
static func _away(keep: String, t: Vector2i) -> int:
	var sides := [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]
	for s in 4: if Keeps.at(keep, t.x - sides[s].x, t.y - sides[s].y) == "#": return s
	return -1

# ---------------------------------------------------------------- which keep
## The standing keep whose walls are round p or nearer than `more` metres, or null. p: Vector2 or Vector3 in the world.
static func at(ter: Terrain, p: Variant, more := 8.0) -> KeepWalls:
	if ter.walls.is_empty(): return null
	var q: Vector2 = Vector2(p.x, p.z) if p is Vector3 else p
	for k: KeepWalls in ter.walls.values(): var d := (q - k.mid).abs(); if maxf(d.x, d.y) < Keeps.N * Keeps.TILE * 0.5 + more: return k
	return null
static func of(ter: Terrain, keep: String) -> KeepWalls: return ter.walls.get(keep)
## The walls stand from now on. `Terrain.level_keep` does it the first time, so this is for a keep that rises again.
static func raise(ter: Terrain, keep: String) -> KeepWalls:
	if not ter.walls.has(keep): ter.walls[keep] = make(ter, keep); _list(ter)
	return ter.walls[keep]
## The ground is level under every keep that stands or has been beaten in this world. told: what the part `keep` says to whoever joins.
static func ground(ter: Terrain, told: Dictionary) -> void:
	for r: Array in told.get("k", []): if r[1] & (1 | 32): ter.level_keep(Keeps.IDS[r[0]])
## The walls have fallen. The ground stays level.
static func fall(ter: Terrain, keep: String) -> void: if ter.walls.erase(keep): _list(ter)
## The native ones in a list that is made only when it changes, for those who take all of them every tick.
static func _list(ter: Terrain) -> void:
	ter.standing.clear(); for k: KeepWalls in ter.walls.values(): ter.standing.append(k.nat)

# ---------------------------------------------------------------- in the world
func local(p: Vector3) -> Vector3: var q := _from * Vector2(p.x, p.z); return Vector3(q.x, p.y - y, q.y)
func world(p: Vector3) -> Vector3: var q := _to * Vector2(p.x, p.z); return Vector3(q.x, p.y + y, q.y)
func _way(v: Vector3) -> Vector3: var q := _from.basis_xform(Vector2(v.x, v.z)); return Vector3(q.x, v.y, q.y)
## Where a body comes to that wants to go from `from` by `mv`: swept, so that no speed takes it through, and sliding along. step: what it steps up on.
func slide(from: Vector3, mv: Vector3, r := R, step := STEP) -> Vector3: return world(nat.slide(local(from), _way(mv), r, step))
func floor_y(p: Vector3, step := STEP) -> float: return y + nat.floor_under(local(p), step)
## The height of the lowest thing over the head, INF for none.
func head(p: Vector3) -> float: return y + nat.head(local(p))
func reach(from: Vector3, way: Vector3, far: float) -> float: return nat.reach(local(from), _way(way), far)
func sees(a: Vector3, b: Vector3) -> bool: return nat.sees(local(a), local(b))
## The next corner to walk to, `from` itself if there is no way, and how long it is.
func way(from: Vector2, to: Vector2) -> Vector2: var f := _from * from; var w := nat.way(f, _from * to); return from if w == f else _to * w
func gone(from: Vector2, to: Vector2) -> float: return nat.gone(_from * from, _from * to)
func block(i: int, on: bool) -> void: nat.set_block(i, on)
## A shield on wheels is pushed: its middle in map metres.
func move(i: int, at_: Vector2, turns: int) -> void: nat.move_block(i, at_.x, at_.y, turns)

# ---------------------------------------------------------------- the hooks: each is one line where it is called, and does nothing far from a keep
static func _made(way_: float, wish: float) -> float: return 0.0 if wish and way_ * signf(wish) < absf(wish) / 3.0 else 1.0
## A step of a body from `from`, after buildings have had their say: [where it comes to, which ways were free, as 1 or 0], as `Solid.go` gives it.
static func body(ter: Terrain, from: Vector3, r: Array) -> Array:
	var to: Vector3 = r[0]; var k := at(ter, from); if k == null: k = at(ter, to)
	if k == null: return r
	var mv := to - from; var q := k.slide(from, mv); var free: Vector3 = r[1]; var way_ := q - from
	to.y = maxf(to.y, q.y); to.x = q.x; to.z = q.z   # up a stair even at a run
	return [to, free * Vector3(_made(way_.x, mv.x), 1.0, _made(way_.z, mv.z))]
## The floor, ledge, stair, roof or wall top under feet at p, or `g` where that is higher.
static func floor_at(ter: Terrain, p: Vector3, step: float, g: float) -> float: var k := at(ter, p); return g if k == null else maxf(g, k.floor_y(p, step))
static func head_at(ter: Terrain, p: Vector3, h: float) -> float: var k := at(ter, p); return h if k == null else minf(h, k.head(p))
static func reach_at(ter: Terrain, from: Vector3, way_: Vector3, far: float) -> float: var k := at(ter, from, 40.0); return far if k == null else k.reach(from, way_, far)
## The camera that wants to be at `eye` and looks from the head at `head_`: no further than the walls let it.
static func eye(ter: Terrain, head_: Vector3, eye_: Vector3) -> Vector3:
	var k := at(ter, head_, 40.0); if k == null: return eye_
	var d := eye_ - head_; var l := d.length(); if l < 0.01: return eye_
	var r := k.reach(head_, d / l, l); return eye_ if r >= l else head_ + d / l * maxf(r - 0.25, 0.0)
## Where the feet of somebody are who is only known by their place: on the floor, the ledge or the stair there.
static func feet(ter: Terrain, p: Vector2) -> Vector3: var k := at(ter, p); return ter.at(p) if k == null else Vector3(p.x, k.y + k.nat.height(k._from * p), p.y)
## Is there no wall between two who stand with their feet there? For blows and darts.
static func between(ter: Terrain, a: Vector3, b: Vector3) -> bool:
	var k := at(ter, a); if k == null: k = at(ter, b)
	return k == null or k.sees(a + Vector3.UP * 1.2, b + Vector3.UP * 1.2)
static func clear(ter: Terrain, from: Vector3, to: Vector2) -> bool: return (ter.fort == null or ter.fort.sees(Vector2(from.x, from.z), to)) and (ter.walls.is_empty() or between(ter, from, feet(ter, to)))
## Whoever flies comes to p with the velocity v: where they are let be. Lower than `CEILING` over a standing keep nobody flies: at its edge one is
## turned aside, and whoever comes down on it from above is held at that height. For the wheel of eyes, the cherub and birds.
static func flier(ter: Terrain, p: Vector3, v: Vector3, dt: float) -> Vector3:
	var half := Keeps.N * Keeps.TILE * 0.5 + 1.0; var k := at(ter, p, 1.0); if k == null or p.y - k.y >= CEILING: return p
	var q := k._from * Vector2(p.x, p.z); if maxf(absf(q.x), absf(q.y)) >= half: return p
	var was := p - v * dt; var o := k._from * Vector2(was.x, was.z)
	if was.y - k.y >= CEILING - 0.01 and maxf(absf(o.x), absf(o.y)) < half: p.y = k.y + CEILING; return p
	if absf(o.x) >= half - 0.01: q.x = half if o.x > 0.0 else -half
	elif absf(o.y) >= half - 0.01: q.y = half if o.y > 0.0 else -half
	elif absf(q.x) > absf(q.y): q.x = half if q.x > 0.0 else -half
	else: q.y = half if q.y > 0.0 else -half
	var out := k._to * q; return Vector3(out.x, p.y, out.y)
## Where somebody comes down who would within the walls of a standing keep: before its gate. Anywhere else, there.
static func landing(ter: Terrain, p: Vector2) -> Vector2:
	var k := at(ter, p, 1.0); return p if k == null else k._to * (Keeps.pairs(k.id, "G")[0][0] + Vector2(-5.0, 0.0))
