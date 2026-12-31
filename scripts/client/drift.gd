class_name Drift extends RefCounted
## The way of somebody who lies in a stream. They go where goods go, see `belts` in native/src/factory.rs, but at a parting they choose
## by where they look. Needs only the factory, so it runs without a picture. `step` says how it goes on, `at` and the rest where they are.

enum {RUN, OUT, SPIT, SOLD}
const DEEP := 6    ## tiles a burrow spans
const MOST := 12   ## tiles in one step: more than a second of the fastest stream

var at := Vector2.ZERO; var dir := Vector2.ZERO; var speed := 0.0   ## speed: m/s along `dir`
var under := false          ## below the ground, in a burrow
var into: Factory.B = null  ## what SPIT or SOLD ran into
var _fac: Factory; var _b: Factory.B; var _rot := 0
var _in := Vector2i.ZERO; var _way := Vector2i.ZERO   ## how they came onto this tile and how they leave it, ZERO: not chosen yet
var _s := 0.0               ## 0 to 1 along the tile, or along the burrow
var _came := false          ## through the stream, not by lying down right here
var _far := Vector2i.ZERO   ## where the burrow comes up

## Null if no stream runs there. A burrow has no water to lie in.
static func start(fac: Factory, p: Vector2) -> Drift:
	var b := fac.at(Vector2i(floori(p.x / Data.TILE), floori(p.y / Data.TILE))); if b == null or not _open(b): return null
	var d := Drift.new(); d._fac = fac; d._lie(b, p); return d
static func _open(b: Factory.B) -> bool: return Factory.beltlike(b) and b.kind not in ["tunnel", "hoist"]
func _lie(b: Factory.B, p: Vector2) -> void:
	_came = false; _onto(b, Factory.DIRS[b.rot]); _s = clampf((p - b.center()).dot(Vector2(_in)) * 0.5 + 0.5, 0.0, 1.0); _show()

## `look`: where they look, for the next parting.
func step(dt: float, look: Vector2) -> int:
	if not under:   # below, nobody touches them, and they always come up at the far end
		var b: Factory.B = _fac.all.get(_b.id); if b == null: return OUT
		_b = b
		if _b.rot != _rot:
			if not _open(_b): return OUT
			_lie(_b, at)
	var n := 0
	while true:
		var goal := 0.5 if _way == Vector2i.ZERO else 1.0; var pace: float = _b.def.speed * 10.0 / (Vector2(_far - _b.pos).length() if under else 1.0)
		var need := maxf(0.0, goal - _s) / pace; if need > dt: _s += dt * pace; break
		dt -= need; _s = maxf(_s, goal)
		if under:
			under = false; at = _mid(_far); var e := _fac.at(_far); if e == null or e.kind != "tunnel" or e.rot != _rot: return OUT
			_b = e; _in = _way; _s = 0.5
		elif _way == Vector2i.ZERO and _b.kind == "tunnel":
			var e := _mate(_b, 1); _show(); if e == null: return OUT
			_far = e.pos; _way = Factory.DIRS[_rot]; under = true; _s = 0.0
		elif _way == Vector2i.ZERO:
			_way = _choose(look); if _way != _in: _s = 0.5
			if _way == Vector2i.ZERO: _show(); return OUT
		else:
			if n == MOST: break
			n += 1; _show(); var q := _fac.at(_b.pos + _way); if q == null or q.kind == "hoist": return OUT   # its bucket is no place for anybody
			if not Factory.beltlike(q): into = q; return SOLD if q.kind == "seller" else SPIT
			if _shut(q, _way): return OUT
			_came = true; _onto(q, _way)
	_show(); return RUN

func _onto(b: Factory.B, way: Vector2i) -> void: _b = b; _rot = b.rot; _in = way; _way = Factory.DIRS[b.rot] if b.kind == "belt" else Vector2i.ZERO; _s = 0.0
static func _mid(t: Vector2i) -> Vector2: return (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE
## Straight to the middle and straight on, except in a bend: there a quarter circle from edge to edge.
func _show() -> void:
	var c := _mid(_b.pos); var a := Vector2(_in); var d := Vector2(_way) if _way != Vector2i.ZERO else a; speed = _b.def.speed * 10.0 * Data.TILE
	if under: at = c.lerp(_mid(_far), _s); dir = d
	elif _b.kind == "belt" and _in != _way: var q := _s * PI * 0.5; at = c - a * (1.0 - sin(q)) + d * (1.0 - cos(q)); dir = a * cos(q) + d * sin(q)
	else: dir = a if _s < 0.5 else d; at = c + dir * (2.0 * _s - 1.0)
## Where to from a parting or an eye: the exit they look at, else the first from its own direction on. Into a machine only if no stream leads away.
func _choose(look: Vector2) -> Vector2i:
	var wet: Array[Vector2i] = []; var dry: Array[Vector2i] = []
	for i in 4:
		var d: Vector2i = Factory.DIRS[(_rot + i) % 4]; var q := _fac.at(_b.pos + d); if q == null or _came and d == -_in: continue
		if not Factory.beltlike(q): dry.append(d)
		elif Factory.DIRS[q.rot] != -d and not _shut(q, d): wet.append(d)
	var all := wet if wet else dry; var best := all[0] if all else Vector2i.ZERO; var most := 0.5
	for d in all: var k := Vector2(d).dot(look.normalized()); if k > most: most = k; best = d
	return best
## No way in there: a stream that flows against them, the end of a burrow, or one without an end.
func _shut(q: Factory.B, way: Vector2i) -> bool:
	if q.kind not in ["belt", "tunnel"]: return false   # partings and eyes take from every side
	return Factory.DIRS[q.rot] == -way or q.kind == "tunnel" and (_ends(q) or _mate(q, 1) == null)
## The nearest mouth ahead (1) or behind (-1) that opens the same way.
func _mate(b: Factory.B, way: int) -> Factory.B:
	for k in range(1, DEEP + 1): var q := _fac.at(b.pos + Factory.DIRS[b.rot] * k * way); if q and q.kind == "tunnel" and q.rot == b.rot: return q
	return null
## Does a burrow come up here? Several in one line pair off from the back.
func _ends(b: Factory.B) -> bool: var q := _mate(b, -1); return q != null and not _ends(q)
