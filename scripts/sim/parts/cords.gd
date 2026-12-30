class_name Cords extends Part
## The scarlet cord: which posts are tied to each other. A post is a building like any other, and its cords belong to the tile it stands on, so
## it does not matter how it came there: by hand, from a tablet, or raised again out of its rubble. The host alone ties and unties. Riding is
## no matter of the rules: whoever rides moves themselves, see the feature `cords`. What is static here both sides reckon with.

const D := Data.CORD
const HANG := 31                   ## what a body does that hangs on one, `Figures.HANG`. The rules know nothing of figures

var ties := {}                     ## Vector4i(tile, tile) -> true. The lesser tile comes first, see `key`
var fallen := {}                   ## the same for those that hung on a post which lies in rubble now. They come back with it
var _known := {}                   ## tile -> true: posts that have been seen to. A new one ties itself once
var _due := true

# ---------------------------------------------------------------- the shape of it
static func key(a: Vector2i, b: Vector2i) -> Vector4i: return Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)
static func ends(k: Vector4i) -> Array[Vector2i]: return [Vector2i(k.x, k.y), Vector2i(k.z, k.w)]
static func other(k: Vector4i, t: Vector2i) -> Vector2i: return Vector2i(k.z, k.w) if t == Vector2i(k.x, k.y) else Vector2i(k.x, k.y)
static func has(k: Vector4i, t: Vector2i) -> bool: return Vector2i(k.x, k.y) == t or Vector2i(k.z, k.w) == t
## The foot of a post there, and where its cords hang.
static func foot(f: Factory, t: Vector2i) -> Vector3: return Vector3(t.x * 2.0 + 1.0, f.base_y("cord", t), t.y * 2.0 + 1.0)
static func ring(f: Factory, t: Vector2i) -> Vector3: return foot(f, t) + Vector3.UP * D.hook
## A place on the cord from a to b, u from 0 to 1, and which way it runs there. It hangs in a parabola.
static func along(a: Vector3, b: Vector3, u: float) -> Vector3: return a.lerp(b, u) + Vector3.DOWN * (4.0 * D.sag * a.distance_to(b) * u * (1.0 - u))
static func way(a: Vector3, b: Vector3, u: float) -> Vector3: return (b - a + Vector3.DOWN * (4.0 * D.sag * a.distance_to(b) * (1.0 - 2.0 * u))).normalized()
## "" if a cord can be tied from ring to ring, or why not. Land is in its way, buildings are not. Over a lake it keeps clear of the water.
static func bars(land: Terrain, a: Vector3, b: Vector3) -> String:
	var l := a.distance_to(b); if l > D.reach: return "%d m is too far. A cord reaches %d m" % [ceili(l), D.reach]
	if l < D.least: return "Too close"
	var n := ceili(l / 1.5); for i in range(1, n): var p := along(a, b, float(i) / n); if p.y - maxf(land.height(p.x, p.z), land.level) < D.clear and minf(i, n - i) * l / n > 2.0: return "The land is in the way"   # by the posts it is as high as they are
	return ""
static func count(l: Dictionary, t: Vector2i) -> int: return l.keys().reduce(func(n, k): return n + int(has(k, t)), 0)
## Which of `posts` a new one at `t` ties itself to: the nearest that has room and that it sees. Vector2i.MAX: none.
static func pick(f: Factory, land: Terrain, posts: Array, l: Dictionary, t: Vector2i) -> Vector2i:
	var a := ring(f, t); var near := []; for q: Vector2i in posts: var d := Vector2(q - t).length() * Data.TILE; if q != t and d <= D.reach: near.append([d, q])
	near.sort(); for q in near: if count(l, q[1]) < D.most and bars(land, a, ring(f, q[1])) == "": return q[1]
	return Vector2i.MAX

# ---------------------------------------------------------------- posts come and go
func heard(what: String, _who: String, _data: Array) -> void: if what in ["built", "removed", "lost"]: _due = true
func second() -> void: _due = true
func tick(_dt: float) -> void: if _due or s.fac.count.get("cord", 0) != _known.size(): sync()   # tablets and balm say little of what they raise
## New posts tie themselves, in the order they were put up. Those that were broken keep their cords in mind for as long as their rubble lies there.
func sync() -> void:
	_due = false; var l := s.fac.of("cord"); if l.is_empty() and _known.is_empty() and fallen.is_empty(): return
	var here := {}; for b: Factory.B in l: here[b.pos] = b.id
	var lies := {}; for r in s.ruins: if r[0] == "cord" and not here.has(r[1]): lies[r[1]] = true
	var was := hash(ties)
	for t: Vector2i in _known.keys(): if not here.has(t): _known.erase(t)
	for k: Vector4i in ties.keys(): if not ends(k).all(func(t): return here.has(t)): ties.erase(k); fallen[k] = true
	for k: Vector4i in fallen.keys():
		var e := ends(k); if e.any(func(t): return not here.has(t) and not lies.has(t)): fallen.erase(k); continue
		if e.any(func(t): return lies.has(t)): continue
		fallen.erase(k); if _fits(e[0], e[1]) == "": ties[k] = true
		for t in e: _known[t] = true
	var fresh := here.keys().filter(func(t): return not _known.has(t)); fresh.sort_custom(func(a, b): return here[a] < here[b])
	for t: Vector2i in fresh:
		var to := Vector2i.MAX if count(ties, t) or count(fallen, t) else pick(s.fac, s.terrain, _known.keys(), ties, t); _known[t] = true
		if to != Vector2i.MAX: ties[key(t, to)] = true
	if hash(ties) != was: _tell()
func _tell() -> void: s.emit.call("cords", flat(ties), 0)
## Why two posts cannot be tied, "" if they can.
func _fits(a: Vector2i, b: Vector2i) -> String:
	if a == b: return "Too close"
	if count(ties, a) >= D.most or count(ties, b) >= D.most: return "%d cords to a post at most" % D.most
	return bars(s.terrain, ring(s.fac, a), ring(s.fac, b))

# ---------------------------------------------------------------- what players ask for
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "cord_tie" and act != "cord_untie": return false
	if a.size() != 2 or not a[0] is Vector2i or not a[1] is Vector2i or p.dead > 0.0: return true
	sync(); var k := key(a[0], a[1]); var posts := ends(k).map(func(t): return s.fac.at(t)); if posts.any(func(b): return b == null or b.kind != "cord"): return true
	if posts.all(func(b): return Factory.gap(b, p.p2()) > D.near + D.slack): return true
	if act == "cord_untie" and ties.erase(k): _tell()
	if act == "cord_untie" or ties.has(k): return true
	var no := _fits(a[0], a[1]); if no: s.toast(no, "bad", p.peer)
	else: ties[k] = true; _tell()
	return true

# ---------------------------------------------------------------- who joins, saves
static func flat(l: Dictionary) -> PackedInt32Array:
	var r := PackedInt32Array(); for k: Vector4i in l: r.append_array([k.x, k.y, k.z, k.w])
	return r
## Back again, without what is no cord. Whoever asks looks whether the posts are there.
static func read(v: Variant) -> Dictionary:
	var r := {}; if not v is PackedInt32Array: return r
	for i in range(0, v.size() - 3, 4): var a := Vector2i(v[i], v[i + 1]); var b := Vector2i(v[i + 2], v[i + 3]); if a != b: r[key(a, b)] = true
	return r
func hello(_p: Sim.P) -> Dictionary: return {ties = flat(ties)} if ties else {}
func keep() -> Dictionary: sync(); return {ties = flat(ties), fallen = flat(fallen)} if _known or fallen else {}
func take(d: Dictionary) -> void:
	_known.clear(); ties.clear(); fallen.clear(); for b: Factory.B in s.fac.of("cord"): _known[b.pos] = true
	for k: Vector4i in read(d.get("ties")): if ends(k).all(func(t): return _known.has(t)) and _fits(Vector2i(k.x, k.y), Vector2i(k.z, k.w)) == "": ties[k] = true
	var lies := {}; for r in s.ruins: if r[0] == "cord": lies[r[1]] = true
	for k: Vector4i in read(d.get("fallen")): if not ties.has(k) and ends(k).all(func(t): return _known.has(t) or lies.has(t)): fallen[k] = true
