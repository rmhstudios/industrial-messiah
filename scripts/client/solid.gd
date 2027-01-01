class_name Solid
extends RefCounted
## Buildings are solid where their models are. The shapes are made here, once per game, from the very triangles that are drawn (native/src/solid.rs
## keeps them and answers). Each `Solid` is a pair of legs: it goes where nothing is in the way, and always finds a way out.

const STEP := 0.55; const TALL := 1.7; const HOP := 1.05; const NEAR := 0.32   ## metres: what one steps up, a body, what one gets onto with an easy jump, so that nobody has to search for the one spot in a basket where a good one leads out, how far ahead walls stop it
const LEAF := 0.04   ## of what is in `Data.SOFT.thin`: a piece with less flesh under its skin, in metres, is a leaf and not a stalk
const NONE := ["belt", "track", "cord", "shell", "kit", "tent"]   ## kinds one walks over, the tent, whose cloth gives way, so that nobody is ever caught in it, posts, round which the feature `cords` leads, so that whoever rides past them never meets one, and the pieces of rooms, which Factory.wall and Factory.deck know

# ---------------------------------------------------------------- the shapes
static var _all: NativeSolid; static var _left := []
## The temple is so wide that its shape takes longer than many others together, and it changes as it grows: its feature makes it where there is one.
static func kinds() -> Array: return Data.BUILDINGS.keys().filter(func(k): return not Data.BUILDINGS[k].kind in NONE and k != "temple")
## One more shape. False once all are there.
static func next() -> bool:
	if _all == null: _all = NativeSolid.new(); _left = kinds()
	if _left.is_empty(): return false
	var k: String = _left.pop_back(); _all.shape(k, Data.BUILDINGS[k].size, tris(k)); return true
static func make() -> NativeSolid:
	while next(): pass
	var r := NativeSolid.new(); r.share(_all); return r
## What of a model is in the way, three corners for each triangle. soft: more kinds of material that are not.
static func tris(k: String, soft: Array = []) -> PackedVector3Array:
	var r := PackedVector3Array()
	for p: Dictionary in Mats.model(k):
		if p.name != "body" and not "%s/%s" % [k, p.name] in Data.BODY: continue
		for i in p.mesh.get_surface_count():
			var m := Mats.kind(p.mesh.surface_get_material(i)); if m in Data.SOFT.all or "%s/%s" % [k, m] in Data.SOFT.some or m in soft: continue
			var a: Array = p.mesh.surface_get_arrays(i); var at: PackedVector3Array = p.xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(at.size()))
			if m in Data.SOFT.thin or "%s/%s" % [k, m] in Data.SOFT.thin: ix = _thick(at, ix)
			var from := r.size(); r.resize(from + ix.size()); for j in ix.size(): r[from + j] = at[ix[j]]
	return r
## Leaves out every piece that is as thin as a leaf: stalk and leaves of a flower are one surface.
static func _thick(at: PackedVector3Array, ix: PackedInt32Array) -> PackedInt32Array:
	var who := {}; var up := PackedInt32Array(); up.resize(at.size())   # corners at one place are one
	for i in at.size(): var k := Vector3i(at[i] * 2000.0); up[i] = who.get_or_add(k, i)
	for j in range(0, ix.size(), 3):
		var a := _root(up, ix[j]); up[_root(up, ix[j + 1])] = a; up[_root(up, ix[j + 2])] = a
	var skin := {}; var flesh := {}; var r := PackedInt32Array(); var whose := PackedInt32Array()
	for j in range(0, ix.size(), 3):
		var o := _root(up, ix[j]); var a := at[ix[j]] - at[o]; var b := at[ix[j + 1]] - at[o]; var c := at[ix[j + 2]] - at[o]; whose.append(o)
		skin[o] = skin.get(o, 0.0) + (b - a).cross(c - a).length() * 0.5; flesh[o] = flesh.get(o, 0.0) + a.dot(b.cross(c)) / 6.0
	for j in whose.size(): var o := whose[j]; if absf(flesh[o]) > skin[o] * LEAF: r.append_array([ix[j * 3], ix[j * 3 + 1], ix[j * 3 + 2]])
	return r
static func _root(up: PackedInt32Array, i: int) -> int:
	while up[i] != i: up[i] = up[up[i]]; i = up[i]
	return i

# ---------------------------------------------------------------- the legs
var nat: NativeSolid; var fac: Factory; var stops: Callable; var field: Rect2i   ## stops(from, to) -> bool: does something else stand in the way, the wall of a room or a rail? field: the only tiles there are, or nothing for all
var loose := 0   ## 1: caught in something, so that nothing solid holds you until you stand on a free tile. 2: walls neither, because there is no other way out
var _ask := -1e9
func _init(n: NativeSolid, f: Factory, s: Callable, all := Rect2i()) -> void: nat = n; fac = f; stops = s; field = all
## A step of somebody who stands at `at`: [where they come to, which ways were free, as 1 or 0]. low: height of the ground there. now: seconds,
## to look for a way out twice a second at most.
func go(at: Vector3, mv: Vector3, low: float, now: float) -> Array:
	if loose and not _built(Factory.tile(at)): loose = 0
	if loose == 0 and nat.caught(at, STEP): _let(at)
	var r := by(at, mv, loose); if loose or r[1] == Vector3.ONE or absf(now - _ask) < 0.5 or not _built(Factory.tile(at)): return r
	_ask = now; if nat.pent(at, low, minf(HOP, _over(at))) or _walled(at, low): _let(at); return by(at, mv, loose)
	return r
## The same for anybody, by how loose they are.
func by(at: Vector3, mv: Vector3, free := 0) -> Array:
	var d := Vector3(mv.x, 0, mv.z); if free < 2: d = _kept(at, d)
	var to := at + d
	if free == 0:
		to = nat.slide(at, d, STEP); var off := to - at; var in_ := _kept(at, off)   # what one slides along may push towards a wall
		if in_ != off: to = at + in_; if nat.ground(to, STEP).y > 0.0 and nat.ground(at, STEP).y == 0.0: to = at
	var way := to - at; return [to, Vector3(_made(way.x, mv.x), 1.0, _made(way.z, mv.z))]
static func _made(way: float, wish: float) -> float: return 0.0 if wish and way * signf(wish) < absf(wish) / 3.0 else 1.0
## What walls and rails leave of a way, one axis after the other.
func _kept(at: Vector3, d: Vector3) -> Vector3:
	if d.x and stops.call(at, at + Vector3(d.x + signf(d.x) * NEAR, 0, 0)): d.x = 0.0
	at.x += d.x; if d.z and stops.call(at, at + Vector3(0, 0, d.z + signf(d.z) * NEAR)): d.z = 0.0
	return d
## Metres to the roof of a room over the head: nobody hops out of a hollow into it.
func _over(at: Vector3) -> float: var r := fac.piece(Factory.tile(at), 1); return maxf(r.level + Data.ROOM_H - TALL - at.y, 0.0) if r and at.y + STEP < r.level + Data.ROOM_H else INF
func _built(t: Vector2i) -> bool: var b := fac.at(t); return b != null and b.data.get("firm", false)
func _let(at: Vector3) -> void:
	var q: Array[Vector2i] = [Factory.tile(at)]; var seen := {q[0]: true}; var i := 0; loose = 2
	while i < q.size() and i < 400:
		if not _built(q[i]): loose = 1; return
		for d: Vector2i in Factory.DIRS: var t := q[i] + d; var e := fac.edge(q[i], t); if not seen.has(t) and (e == null or e.type == "door") and (not field.has_area() or field.has_point(t)): seen[t] = true; q.append(t)
		i += 1
## `NativeSolid.pent` knows nothing of walls and rails: is there no way between them either?
func _walled(at: Vector3, low: float) -> bool:
	if fac.shell.is_empty(): return false
	var q: Array[Vector3] = [at]; var seen := {Vector2i.ZERO: true}; var i := 0
	while i < q.size():
		if i > 600: return false
		for d: Vector3 in [Vector3(0.35, 0, 0), Vector3(-0.35, 0, 0), Vector3(0, 0, 0.35), Vector3(0, 0, -0.35)]:
			var n := q[i] + d; var k := Vector2i(roundi((n.x - at.x) / 0.35), roundi((n.z - at.z) / 0.35)); if seen.has(k) or stops.call(q[i], n + d.normalized() * NEAR): continue
			var g := nat.ground(n, HOP); if g.y > 0.0: g = nat.ground(n, STEP)
			if g.y > 0.0: continue
			if not _built(Factory.tile(n)): return false
			seen[k] = true; n.y = maxf(low, g.x); q.append(n)
		i += 1
	return true
