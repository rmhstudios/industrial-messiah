class_name Deck extends RefCounted
## The back of the Behemoth: its shape as pure functions, and what the crew built up there. Host and clients both use it. Every place `q` is in
## the frame of the hull: origin on the ground under its middle, -Z ahead, +X right, metres.

const Y := 17.75; const AT := Vector3(-7.0, 0.0, -6.6); const TILES := Vector2i(7, 10)   ## height of the deck, corner of its tile (0, 0)
const RAIL := 1.0; const STEP := 0.55; const SLIDE := 9.0   ## the balustrade, less than a jump. What one steps up. m/s down the shell
const TOP_AXES := Vector2(9.58, 15.82); const SHELL_AXES := Vector2(17.2, 28.4); const MIDDLE := 2.6   ## half axes of garden and shell, z of their middle
const FEET := Vector2(13.75, 26.25)   ## from the middle to a track unit, right and back: how it leans on a slope, see NativeRide.sit
const STAIR_X := Vector2(1.4, 3.8)
const STAIR: Array[Vector2] = [Vector2(38.2, 0.3), Vector2(28.6, 12.0), Vector2(26.4, 14.3), Vector2(24.2, 15.9), Vector2(21.8, 17.0), Vector2(19.2, 17.9), Vector2(17.0, 18.05), Vector2(16.4, 17.75)]   ## z and height, from the tail up, over the rim and down into the garden
const LADDER := Vector3(2.6, 0.3, 38.22)   ## where it is tied to the lowest step. It hangs from there to the ground, however far that is
const POSTS: Array[Vector3] = [Vector3(0, -9.7, 2.6), Vector3(-8.3, -2.5, 0.3), Vector3(8.3, -2.5, 0.3), Vector3(-8.3, 7.6, 0.3), Vector3(8.3, 7.6, 0.3), Vector3(-4.6, -9.6, 0.3), Vector3(4.6, -9.6, 0.3), Vector3(-4.5, 13.9, 0.6), Vector3(4.5, 13.9, 0.6), Vector3(-8.2, 2.6, 0.6), Vector3(8.2, 2.6, 0.6)]   ## x, z and radius: temple, trees, rings
static var FULL := "It bears no more than %d pieces" % Data.VILLAGE.pieces
const FLOORS := 70   ## ids up to here are the deck itself: never drawn, sent, saved, counted or taken down

## The flat rock its factory believes to stand on.
class Flat:
	func height(_x: float, _z: float) -> float: return Y - 0.2
	func bed_height(x: float, z: float) -> float: return height(x, z)
	func frozen(_p: Vector2) -> bool: return false
	func is_rock(_x: float, _z: float) -> bool: return true
	func ore_at(_p: Vector2) -> String: return ""
class Ground:
	var terrain := Flat.new(); var spice; var claims := []
	func _init(s) -> void: spice = s

# ---------------------------------------------------------------- the shape
## From the middle of an ellipse to its edge: 0 to 1, more outside.
static func _out(q: Vector3, axes: Vector2) -> float: return Vector2(q.x / axes.x, (q.z - MIDDLE) / axes.y).length()
static func on_top(q: Vector3) -> bool: return _out(q, TOP_AXES) <= 1.0
static func strip(q: Vector3) -> bool: return q.x >= STAIR_X.x and q.x <= STAIR_X.y
## Height of the stair there, or -INF beside, before and behind it.
static func stair_y(q: Vector3) -> float:
	if not strip(q) or q.z > STAIR[0].x or q.z < STAIR[-1].x: return -INF
	for i in STAIR.size() - 1: if q.z >= STAIR[i + 1].x: return remap(q.z, STAIR[i].x, STAIR[i + 1].x, STAIR[i].y, STAIR[i + 1].y)
	return -INF
## Is somebody up there with that place on the ladder? Behind and below the lowest step nobody stands.
static func hangs(q: Vector3) -> bool: return q.z > STAIR[0].x or q.y < STAIR[0].y - 0.05
static func shell_y(q: Vector3) -> float: var o := _out(q, SHELL_AXES); return 5.4 + 14.2 * sqrt(1.0 - o * o) + 0.84 if o <= 1.0 else -INF
## What is under the feet there, without what was built. -INF: nothing any more, the ground is far below.
static func floor_y(q: Vector3) -> float:
	var s := stair_y(q); if q.y + STEP >= s and s > 0.0: return s
	return Y if on_top(q) else shell_y(q)
## Nobody stands on the shell: how fast it carries them outwards.
static func slides(q: Vector3) -> Vector3:
	if on_top(q) or _out(q, SHELL_AXES) > 1.0: return Vector3.ZERO
	var s := stair_y(q); if s > 0.0 and q.y + STEP >= s: return Vector3.ZERO
	return Vector3(q.x / (SHELL_AXES.x * SHELL_AXES.x), 0.0, (q.z - MIDDLE) / (SHELL_AXES.y * SHELL_AXES.y)).normalized() * SLIDE
## Does the balustrade stop that step? It is open where the stair arrives.
static func rail(a: Vector3, b: Vector3) -> bool: return b.y < Y + RAIL and on_top(a) != on_top(b) and not (b.z > 0.0 and strip(b) and strip(a))

# ---------------------------------------------------------------- what stands on it
var fac: Factory   ## apart from the one on the plateau: without power, streams, land or raiders. Its tiles count from AT
func _init(host) -> void:
	fac = Factory.new(Ground.new(host.spice)); for y in TILES.y: for x in TILES.x: fac.add("floor", Vector2i(x, y), 0)
static func tile(q: Vector3) -> Vector2i: return Factory.tile(q - AT)
static func holds(t: Vector2i) -> bool: return Rect2i(Vector2i.ZERO, TILES).has_point(t)
## The middle of a building, on the floor.
static func place(b: Factory.B) -> Vector3: var c := b.center(); return AT + Vector3(c.x, Y, c.y)
## What may stand there, as far as the game knows it.
static func kinds() -> Array: return Data.DECK_MAY.filter(func(k): return Data.BUILDINGS.has(k))
func pieces() -> int: return fac.all.size() - FLOORS
func piece(id: int) -> Factory.B: return fac.all.get(id) if id > FLOORS else null
func of(kind: String) -> Array: return fac.of(kind)

## "" if it may stand there, else the reason shown to the player.
func why(type: String, at: Vector2i, rot := 0) -> String:
	if not type in Data.DECK_MAY or not Data.BUILDINGS.has(type): return "This cannot stand on its back"
	var def: Dictionary = Data.BUILDINGS[type]; var on := holds(at) and holds(at + Vector2i.ONE * (int(def.size) - 1))
	if def.get("layer", 0) == 2: on = on or holds(at - (Vector2i(0, 1) if rot & 1 else Vector2i(1, 0)))   # a wall belongs to the tiles on both sides
	if not on: return "Off the deck"
	if pieces() >= Data.VILLAGE.pieces: return FULL
	return fac.can_place(type, at, rot)
func put(type: String, at: Vector2i, rot: int, id := 0, tier := 1) -> Factory.B:
	var b := fac.add(type, at, posmod(rot, 4), id); if tier > 1: fac.refit(b, tier)
	if b.kind == "crate": b.data.chest = {}
	return b
## Takes it away, and every roof that nothing holds any more.
func take(id: int) -> Array:
	var b := piece(id); if b == null: return []
	fac.remove(b); var r := [b]; if b.kind == "shell" and b.def.layer == 2: for o in fac.falling(): fac.remove(o); r.append(o)
	return r
func clear() -> void: for id: int in fac.all.keys(): if id > FLOORS: fac.remove(fac.all[id])
## [id, type, tile, rot, what a chest holds, tier], in the order they were built.
## In the order of `Rows.DeckPiece`.
func rows() -> Array:
	var ids := fac.all.keys().filter(func(i): return i > FLOORS); ids.sort(); return ids.map(func(i): var b: Factory.B = fac.all[i]; return [i, b.type, b.pos, b.rot, b.data.get("chest", {}).duplicate(), b.tier])
## In place of all that stands there. What cannot stand is left out: rows come from saves and over the line. A room may have lost a wall
## since the bed was put into it, the bed stays as it does on the ground.
func load(l: Array) -> void:
	clear(); var left := l.filter(_row); left.sort_custom(func(x, y): return [_order(x[Rows.DeckPiece.TYPE]), x[Rows.DeckPiece.ID]] < [_order(y[Rows.DeckPiece.TYPE]), y[Rows.DeckPiece.ID]]); var more := true
	while more:   # a roof may rest on one that comes later
		more = false; var wait := []
		for r in left:
			if fac.all.has(r[Rows.DeckPiece.ID]) or not why(r[Rows.DeckPiece.TYPE], r[Rows.DeckPiece.POS], r[Rows.DeckPiece.ROT]) in ["", "Needs a finished room"]: wait.append(r); continue
			var b := put(r[Rows.DeckPiece.TYPE], r[Rows.DeckPiece.POS], r[Rows.DeckPiece.ROT], r[Rows.DeckPiece.ID], _tier(r)); more = true; if b.data.has("chest"): b.data.chest = _goods(r[Rows.DeckPiece.CHEST], b.def.cap)
		left = wait
static func _order(type: String) -> int: return {0: 0, 2: 1, 1: 2}.get(Data.BUILDINGS[type].get("layer", -1), 3)
static func _row(r: Variant) -> bool: return r is Array and r.size() > Rows.DeckPiece.CHEST and r[Rows.DeckPiece.ID] is int and r[Rows.DeckPiece.ID] > FLOORS and r[Rows.DeckPiece.TYPE] is String and r[Rows.DeckPiece.TYPE] in Data.DECK_MAY and Data.BUILDINGS.has(r[Rows.DeckPiece.TYPE]) and r[Rows.DeckPiece.POS] is Vector2i and r[Rows.DeckPiece.ROT] is int
## Rows of an older game have none, and nonsense is the first.
static func _tier(r: Array) -> int: return r[Rows.DeckPiece.TIER] if r.size() > Rows.DeckPiece.TIER and r[Rows.DeckPiece.TIER] is int and Tiers.has(r[Rows.DeckPiece.TYPE]) and r[Rows.DeckPiece.TIER] > 1 and r[Rows.DeckPiece.TIER] <= Tiers.count(r[Rows.DeckPiece.TYPE]) else 1
static func _goods(d: Variant, n: int) -> Dictionary:
	var r := {}; if d is Dictionary: for k in d: if Data.ITEMS.has(k) and d[k] is int and d[k] > 0 and n > 0: r[k] = mini(d[k], n); n -= r[k]
	return r
static func filled(chest: Dictionary) -> int: return chest.values().reduce(func(n, k): return n + k, 0)

## The shapes of what stands there, in the frame of its tiles, on a client. null on the host, whose rules only need boxes.
var solid: NativeSolid
## As Player.ground.surface on the ground: [height, what stands there, whether it is in the way].
func surface(q: Vector3, step := STEP) -> Array:
	var p := q - AT; var k := fac.deck(p, step); if is_nan(k): return [-INF, null]
	var b := fac.at(Factory.tile(p)); if solid: var s := solid.ground(p, step); k = maxf(k, s.x); return [k, b, true] if s.y > 0.0 else [k, b]
	if b == null: return [k, null]
	var top: float = Y + Data.TOP.get(b.type, 2.0); return [maxf(k, top), b] if q.y + step >= top else [k, b, true]
## Where somebody can stand or lie there: on what is under them, else on the nearest tile that is free. Beside the garden: in it.
func rest(q: Vector3) -> Vector3:
	if not on_top(q):
		if stair_y(q) > 0.0: return Vector3(q.x, stair_y(q), q.z)
		var o := _out(q, TOP_AXES) * 1.1; q = Vector3(q.x / o, Y, (q.z - MIDDLE) / o + MIDDLE)
	var s := surface(q); if s.size() < 3: return Vector3(q.x, maxf(Y, s[0]), q.z)
	var best := q; var least := INF; for x in TILES.x: for y in TILES.y:
		var at := AT + Vector3(x * 2 + 1, Y, y * 2 + 1); var far := Vector2(at.x - q.x, at.z - q.z).length(); if far < least and fac.at(Vector2i(x, y)) == null: least = far; best = at
	return best
## The wall that stops somebody going from a to b, or null.
func wall(a: Vector3, b: Vector3) -> Factory.B: return fac.wall(a - AT, b - AT)
