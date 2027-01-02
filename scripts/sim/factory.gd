class_name Factory
extends RefCounted
## Buildings: placement rules, metadata and saves. Belts, machines and power run in native/src/factory.rs.
## The server ticks it. Clients keep an un-ticked mirror for placement checks and belt order.

const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const LOGISTICS := ["belt", "splitter", "sorter", "tunnel", "hoist"]
const RAILS := ["track"]               ## kinds that carry chariots. Thousands of tiles, so they are no machines: nothing walks over them in a loop

## One building. Fast-changing numbers are read through to the native core on demand.
class B:
	var nat: NativeFactory
	var id := 0; var type := ""; var def: Dictionary; var kind := ""
	var pos := Vector2i.ZERO; var rot := 0: set = _sr
	var size := 1; var maxhp := 1.0; var touched = null   ## ids whose saved row is out of date, shared by the factory
	var worn = null      ## the same for Factory.worn
	var hp := 1.0: set = _sh
	var recipe := "": set = _sc
	var filter := "": set = _sf
	var timer := 0.0; var acc := 0.0; var data := {}
	var item: String: get = _gi, set = _si
	var inv: Dictionary: get = _gv, set = _sv
	var out: Dictionary: get = _go, set = _so
	var active: bool: get = _ga
	var idle: float: get = _gd
	var prog: float: get = _gp
	var tier := 1                      ## see Tiers. `def` is the row of this very tier
	var level := 0.0                   ## height of the foundation, for pieces of a room
	func center() -> Vector2: return Vector2(pos) * Data.TILE + (Vector2(0, 1) if rot == 0 else Vector2(1, 0)) if def.get("layer", 0) == 2 else (Vector2(pos) + Vector2(size, size) * 0.5) * Data.TILE
	func _touch() -> void: if touched != null: touched[id] = true
	func _sr(v: int) -> void: rot = v; _touch()
	func _sh(v: float) -> void:
		hp = v; _touch()
		if worn != null:
			if v < maxhp: worn[id] = true
			else: worn.erase(id)
	func _sc(v: String) -> void: recipe = v; _touch()
	func _sf(v: String) -> void: filter = v; _touch(); if nat: Factory.heed(self)
	func _gi() -> String: return Data.KEYS[int(nat.belt_state(id).x)]
	func _si(v: String) -> void: nat.put_belt(id, Data.IDX[v], 0.0)
	func _gv() -> Dictionary: return Factory.unpack(nat.inv(id))
	func _sv(v: Dictionary) -> void: nat.set_inv(id, Factory.pack(v))
	func _go() -> Dictionary: return Factory.unpack(nat.out(id))
	func _so(v: Dictionary) -> void: nat.set_out(id, Factory.pack(v))
	func _ga() -> bool: return nat.status(id).x > 0.0
	func _gd() -> float: return nat.status(id).z
	func _gp() -> float: return nat.status(id).y

static func pack(d: Dictionary) -> PackedInt32Array:
	var r := PackedInt32Array(); r.resize(Data.KEYS.size())
	for k in d: r[Data.IDX[k]] = int(d[k])
	return r
static func unpack(a: PackedInt32Array) -> Dictionary:
	var r := {}
	for i in a.size(): if a[i] != 0: r[Data.KEYS[i]] = a[i]
	return r

static var RECIPE_IDS: Array = Data.RECIPES.keys()
var nat := NativeFactory.new()
var rails := NativeRails.new()         ## what lies as track, and on the host what runs on it
var sim                                ## Sim or client world: needs .terrain .spice .claims
var all := {}                          ## id -> B
var machines: Array = []               ## everything that is not a conveyor
var count := {}                        ## type -> how many
var lists := {}                        ## the machines again, by kind and by type, see `of`
var worn := {}                         ## ids of what could be mended
var struck := {}                       ## id -> B: hit since the crew was last told
var belts := 0
var shell := {}                        ## Vector3i(x, y, slot) -> B. Slot 0 foundation, 1 roof, 2 wall on the tile's west edge, 3 on its north edge
var vents := {}                         ## id -> hoist that stands in the caverns: air comes down through it
var stores: Array = []                 ## buildings that open the company's stores to whoever stands near
var keep_out: Array = []              ## [middle, metres] or [middle, metres, why]: squares where nothing may be built, with a fourth value that is true a circle. Whoever puts something there says so, it is not saved here
var water := -INF                      ## how high the flood stands, on both sides. What lies deeper than DROWN under it stands still, and nothing is built there
const DROWN := 0.4
var _rooms := {}                       ## tile -> is it indoors. Emptied when a piece changes
var walked := 0                      ## tiles gone through to find that out, ever. Tests count these: a time in milliseconds is as long as the machine is busy
var next_id := 1
var _roads := NativeRoads.new(); var _laid := false   ## the ground plan for vehicles, laid anew when something they cannot roll over was built or taken down
## Where vehicles on tracks can go, see `Tracks`.
func roads() -> NativeRoads:
	if _laid: return _roads
	_laid = true; var l := PackedFloat32Array(); var t := Data.TILE
	for b: B in machines: if not low(b) and b.kind != "cord": l.append_array([b.pos.x * t, b.pos.y * t, (b.pos.x + b.size) * t, (b.pos.y + b.size) * t, 1.0 if b.kind == "pad" else 0.0])
	for k: Vector3i in shell: if not k in _dreamt: l.append_array([k.x * t, k.y * t, k.x * t + (0.3 if k.z == 2 else t), k.y * t + (0.3 if k.z == 3 else t), 0.0])
	_roads.lay(l); return _roads
var gen: float: get = _gen
var draw: float: get = _draw
var sat: float: get = _sat
var made: Dictionary: get = _made      ## lifetime production per item

func _gen() -> float: return nat.gen_kw
func _draw() -> float: return nat.draw_kw
func _sat() -> float: return nat.sat
func _made() -> Dictionary:
	var r := {}; var a := nat.made_all()
	for i in a.size(): if a[i] > 0: r[Data.KEYS[i]] = a[i]
	return r
func load_made(d: Dictionary) -> void:
	var a := PackedInt64Array(); a.resize(Data.KEYS.size())
	for k in d: a[Data.IDX[k]] = d[k]
	nat.load_made(a)

func _init(s) -> void:
	sim = s; var rs := []
	for k in RECIPE_IDS:
		var r: Dictionary = Data.RECIPES[k]; var i := PackedInt32Array(); var o := PackedInt32Array()
		for q in r.input: i.append_array([Data.IDX[q], r.input[q]])
		for q in r.output: o.append_array([Data.IDX[q], r.output[q]])
		rs.append([float(r.time), i, o])
	nat.setup(Data.ITEMS.size(), rs, s.spice.nat, Data.IDX.raw_spice); nat.wet_item = Data.IDX.water
	if s.terrain is Terrain: nat.clouds(s.terrain.nat)   # where a stream ends over an edge

func kept(p: Vector2) -> bool:
	for k in keep_out: if _in(k, p): return true
	return false
static func _in(k: Array, p: Vector2) -> bool: return absf(p.x - k[0].x) < k[1] and absf(p.y - k[0].y) < k[1] and (k.size() < 4 or not k[3] or k[0].distance_to(p) < k[1])
## Why nothing may be built there, or "".
func _barred(p: Vector2) -> String:
	for k in keep_out: if _in(k, p): return k[2] if k.size() > 2 else "Nothing may stand by the tree"
	var t = sim.terrain; var h := Data.TILE * 0.5; if [Vector2.ZERO, Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)].any(func(o): return t.frozen(p + o)): return "Not on ice"
	return ""
## Who holds the ground there, told in full, or "".
func holder(p: Vector2) -> String:
	for k in keep_out: if k.size() > 3 and k[3] and _in(k, p): return k[2]
	return ""
## Machines of a kind, or of a type. Ask this instead of going through all of them.
func of(kind: String) -> Array: return lists.get(kind, [])
func at(t: Vector2i) -> B: var id := nat.id_at(t.x, t.y); return all.get(id) if _apart.is_empty() or not _apart.has(id) else null

# ---------------------------------------------------------------- rooms: foundations and roofs lie on tiles, walls on the edges between them
static func key(type: String, pos: Vector2i, rot: int) -> Vector3i: var l: int = Data.BUILDINGS[type].layer; return Vector3i(pos.x, pos.y, l + (rot & 1 if l == 2 else 0))
static func tile(p: Vector3) -> Vector2i: return Vector2i(floori(p.x * 0.5), floori(p.z * 0.5))
func piece(t: Vector2i, slot: int) -> B: return shell.get(Vector3i(t.x, t.y, slot))
## The wall between two neighbouring tiles.
func edge(a: Vector2i, b: Vector2i) -> B: return null if shell.is_empty() or a == b else (piece(Vector2i(maxi(a.x, b.x), a.y), 2) if a.y == b.y else piece(Vector2i(a.x, maxi(a.y, b.y)), 3))
func edges(t: Vector2i) -> Array: return [piece(t, 2), piece(t, 3), piece(t + Vector2i(1, 0), 2), piece(t + Vector2i(0, 1), 3)]
## The wall that stops somebody going from a to b, or null. You fit through a doorway unless you walk into its frame.
func wall(a: Vector3, b: Vector3, doors := true) -> B:
	if shell.is_empty(): return null
	var t := tile(a); var u := tile(b); if t == u: return null
	for s in [[t, Vector2i(u.x, t.y)], [Vector2i(u.x, t.y), u]]:
		var w := edge(s[0], s[1]); if w == null or b.y > w.level + Data.ROOM_H or b.y < w.level - 2.0: continue
		if w.type != "door" or not doors: return w
		var c := w.center(); if absf(b.z - c.y if w.rot == 0 else b.x - c.x) > 0.72: return w
	return null
## What something that flies may come down on.
const DECKS := ["airfield", "nest"]
## Height of what you stand on there, if it is part of a room, else NAN. Under a roof it is the foundation.
## Where wheels and feet of something that lands stand: on an airfield, in the bowl of a nest, or on the ground.
func floor_at(p: Vector2, ground: float) -> float:
	var b := at(Vector2i(floori(p.x * 0.5), floori(p.y * 0.5))); if b == null or b.type not in DECKS: return ground
	if not b.data.has("floor"): b.data.floor = base_y(b.type, b.pos) + Data.TOP[b.type]
	return b.data.floor
## The height at which a building stands on uneven rock.
func base_y(type: String, pos: Vector2i) -> float:
	var f := level_at(pos); if not is_nan(f): return f
	var n: int = Data.BUILDINGS[type].size; var s := 0.0; var hi := -1e9; var c := 0
	for y in n + 1: for x in n + 1: var h: float = sim.terrain.bed_height((pos.x + x) * 2.0, (pos.y + y) * 2.0); s += h; hi = maxf(hi, h); c += 1
	return lerpf(s / c, hi, 0.35)
func deck(p: Vector3, step := 0.55) -> float:
	if shell.is_empty(): return NAN
	var t := tile(p); var r := piece(t, 1); if r and p.y + step >= r.level + Data.ROOM_H: return r.level + Data.ROOM_H + 0.25
	var f := piece(t, 0); return f.level if f else NAN
## Does somebody at that height stand on a roof?
func roof_at(p: Vector2, y: float) -> bool: var r := piece(Vector2i(floori(p.x * 0.5), floori(p.y * 0.5)), 1); return r != null and y + 0.55 >= r.level + Data.ROOM_H
func level_at(t: Vector2i) -> float: var f := piece(t, 0); return f.level if f else NAN
## Foundations, a roof over each, and something on every open side, with a doorway among it.
func indoors(t: Vector2i) -> bool:
	if _rooms.has(t): return _rooms[t]
	var seen := {t: true}; var q := [t]; var open := false; var door := false
	while q and not open:
		walked += 1; var c: Vector2i = q.pop_back(); if piece(c, 0) == null or piece(c, 1) == null or seen.size() > 400: open = true; break
		for d in DIRS:
			var w := edge(c, c + d); if w: door = door or w.type == "door"
			elif not seen.has(c + d): seen[c + d] = true; q.append(c + d)
	for c in seen: _rooms[c] = not open and door   # an open one is open for all of it. Asked anew for every tile, a large hall took 100 ms
	return _rooms[t]
func has_room() -> bool:
	for k in shell: if k.z == 0 and indoors(Vector2i(k.x, k.y)): return true
	return false
## Roofs hang together. A stretch of them that no wall touches comes down.
func falling() -> Array:
	var r := []; var seen := {}
	for k in shell:
		if k.z != 1 or seen.has(k): continue
		var cells := []; var q := [k]; var edged := false; seen[k] = true
		while q:
			var c: Vector3i = q.pop_back(); cells.append(shell[c]); edged = edged or edges(Vector2i(c.x, c.y)).any(func(e): return e != null)
			for d in DIRS: var n := c + Vector3i(d.x, d.y, 0); if shell.has(n) and not seen.has(n): seen[n] = true; q.append(n)
		if not edged: r.append_array(cells)
	return r
## A whole room as single pieces: [type, tile, rot]. The doorway is always the tenth and faces the way the room is turned.
static func kit(pos: Vector2i, rot: int) -> Array:
	var r := []; var sides := [[Vector2i(3, 1), 0], [Vector2i(1, 3), 1], [Vector2i(0, 1), 0], [Vector2i(1, 0), 1]]; var way: Array = sides[posmod(rot, 4)]
	for y in 3: for x in 3: r.append(["floor", pos + Vector2i(x, y), 0])
	r.append(["door", pos + way[0], way[1]])
	for s in sides: if s != way: r.append(["window", pos + s[0], s[1]])
	for i in [0, 2]: for q in [[Vector2i(0, i), 0], [Vector2i(3, i), 0], [Vector2i(i, 0), 1], [Vector2i(i, 3), 1]]: r.append(["panel", pos + q[0], q[1]])
	for y in 3: for x in 3: r.append(["roof", pos + Vector2i(x, y), 0])
	return r
func can_shell(type: String, pos: Vector2i, rot: int) -> String:
	if shell.has(key(type, pos, rot)): return "Something is already here"
	if is_finite(water) and level_for(type, pos, rot) < water - DROWN: return FLOODED
	match int(Data.BUILDINGS[type].layer):
		0:
			if at(pos): return "Something is already here"
			if (Vector2(pos) + Vector2(0.5, 0.5)).length() * Data.TILE > Data.PLATEAU_R - 5.0: return "Too far from your landing"
			var no := _barred((Vector2(pos) + Vector2(0.5, 0.5)) * Data.TILE); if no: return no
			return _flat(pos, 1)
		1:
			if piece(pos, 0) == null: return "Needs a mosaic floor"
			if edges(pos).all(func(e): return e == null) and DIRS.all(func(d): return piece(pos + d, 1) == null): return "Needs a wall to rest on"
		2:
			var o := pos - (Vector2i(1, 0) if rot & 1 == 0 else Vector2i(0, 1)); if piece(pos, 0) == null and piece(o, 0) == null: return "Needs a mosaic floor"
			var a := at(pos); if a and a == at(o): return "Something is already here"
	return ""
func _flat(pos: Vector2i, n: int) -> String:
	var lo := 1e9; var hi := -1e9
	for y in n + 1: for x in n + 1:
		var p := Vector2(pos + Vector2i(x, y)) * Data.TILE; var h: float = sim.terrain.bed_height(p.x, p.y); lo = minf(lo, h); hi = maxf(hi, h); if not sim.terrain.is_rock(p.x, p.y): return "Needs solid rock"
	return "" if hi - lo < 0.35 else "Needs flat rock"
## The foundation height a piece takes: that of what it joins, else its own from the ground.
func level_for(type: String, pos: Vector2i, rot: int) -> float:
	var l: int = Data.BUILDINGS[type].get("layer", 0); var f := piece(pos, 0); if f == null and l == 2: f = piece(pos - (Vector2i(1, 0) if rot & 1 == 0 else Vector2i(0, 1)), 0)
	if f: return f.level
	for d in DIRS: var o := piece(pos + d, 0); if o and l == 0: return o.level
	@warning_ignore("integer_division")
	var hi := -1e9; for i in 4: hi = maxf(hi, sim.terrain.bed_height((pos.x + i % 2) * 2.0, (pos.y + i / 2) * 2.0))
	return snappedf(hi + 0.2, 0.05)
## As if this piece of a room stood there, so that what is meant to stand on, in or beside it can be asked about. Never without `wake` after it.
func suppose(type: String, pos: Vector2i, rot: int) -> void:
	var k := key(type, pos, rot); if shell.has(k): return
	var b := B.new(); b.id = -1; b.type = type; b.def = Data.BUILDINGS[type]; b.kind = b.def.kind; b.pos = pos; b.rot = rot & 1 if b.def.layer == 2 else rot; b.level = level_for(type, pos, rot)
	shell[k] = b; _dreamt.append(k); _rooms.clear()
## Gives back what was dreamt, for `recall`.
func wake() -> Dictionary:
	if _dreamt.is_empty(): return {}
	var dream := {shell = {}, rooms = _rooms}; for k in _dreamt: dream.shell[k] = shell[k]; shell.erase(k)
	_dreamt.clear(); _rooms = {}; return dream
## Dreams the same again, for a question that is asked in slices. Call `stir` first when something was built or taken down since.
func recall(dream: Dictionary) -> void: shell.merge(dream.shell); _dreamt.assign(dream.shell.keys()); _rooms = dream.rooms
## Something was built or taken down since: what stands there now need not be dreamt, and rooms may have changed.
func stir(dream: Dictionary) -> void:
	if dream.is_empty(): return
	dream.rooms = {}; for k in dream.shell.keys(): if shell.has(k): dream.shell.erase(k)
var _dreamt: Array[Vector3i] = []      ## keys in `shell` that are only supposed
## Whether it can still be turned. A harbour looks at the water. What has begun of a temple lies where it lies, and the crew has chosen the way it looks. `begun` and `stays` are written by the part `temple`
## and, on clients, by its feature.
static func turns(b: B) -> bool: return b.type not in ["hub", "hatch"] and not b.def.get("place", "") in ["shore", "reach", "mooring"] and not b.data.get("begun", false)
## Why this cannot be taken down yet, or "".
func held(b: B) -> String: return "The temple stays" if b.data.get("stays", false) else "Take down what stands on it first" if b.kind == "shell" and b.def.layer == 0 and (at(b.pos) or piece(b.pos, 1) or edges(b.pos).any(func(e): return e != null)) else ""
static func part(cost: Dictionary, f: float) -> Dictionary:
	var r := {}; for k in cost: r[k] = ceili(cost[k] * f)
	return r
## Everything that is in it: goods to be used, goods that are done, what the piece it is at was begun with, and what lies on a stream.
static func goods(b: B) -> Dictionary:
	if b.kind == "shell" or b.kind in RAILS: return {}
	if beltlike(b): return {b.item: 1} if b.item != "" else {}
	var r := b.inv.duplicate(); var from: Array = [b.out]; if b.kind == "crafter" and Data.RECIPES.has(b.recipe) and b.nat.mstate(b.id)[0] > 0.5: from.append(Data.RECIPES[b.recipe].input)
	for q: Dictionary in from: for k in q: r[k] = r.get(k, 0) + q[k]
	return r
## The same, of what is given back: never more than there was.
static func part_down(cost: Dictionary, f: float) -> Dictionary:
	var r := {}; for k in cost: var n := floori(cost[k] * f + 0.0001); if n > 0: r[k] = n
	return r
## What it cost where it stands.
static func price(b: B, covenant := "") -> Dictionary: return Tiers.price(b.type, b.tier, covenant) if b.tier > 1 else Data.tile_cost(b.type, b.pos, Data.cost_in(b.type, covenant), covenant)
## What taking it down gives back: its price, less what mending it would cost.
static func worth(b: B, covenant := "") -> Dictionary:
	if given(b) and b.tier < 2: return {}   # it goes back to being a gift, see Sim.gifts
	var r := (Tiers.step(b.type, 1, b.tier, covenant) if given(b) else price(b, covenant)).duplicate(); var hurt := 1.0 - b.hp / b.maxhp; if hurt < 0.02: return r
	var less := part(r, Data.MEND * hurt); for k in r: r[k] -= less[k]
	return r
## What it takes to build this here, and what is left over: [items, items]. Drawn over a stream of another kind, that one counts towards the price. kept: as in Trowel.bill.
func bill(type: String, pos: Vector2i, cost: Dictionary, covenant := "", fraction := 1.0) -> Array:
	var o := at(pos); if o == null or o.kind != "belt" or Data.BUILDINGS[type].kind != "belt" or o.type == type: return [cost, {}]
	var due := cost.duplicate(); var left := Data.scaled(worth(o, covenant), fraction).duplicate()
	for k in left.keys(): var n: int = mini(left[k], due.get(k, 0)); left[k] -= n; if n: due[k] -= n
	for d: Dictionary in [due, left]: for k in d.keys(): if d[k] <= 0: d.erase(k)
	return [due, left]
static func _stand(foot: Vector3, out: Vector3, k := Vector3.ONE) -> Transform3D: return Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)).scaled_local(k), foot)
## Stonework that a room gets for free at this tile: [model, where]. See BuildView.
func stonework(p: Vector2i) -> Array:
	var r := []; var here := piece(p, 1) != null; var v := Vector3(p.x * 2.0, 0, p.y * 2.0)
	for s in 2:   # the walls on two sides of this tile
		var w := piece(p, 2 + s); var step := Vector2i(1 - s, s); if w == null or here == (piece(p - step, 1) != null): continue
		var out := Vector3(step.x, 0, step.y) * (-1.0 if here else 1.0); var foot := v + Vector3(s, 0, 1 - s) + Vector3.UP * w.level
		r.append(["crest", _stand(foot, out)]); if w.type != "door" and at(p - step if here else p) == null: r.append(["talus", _stand(foot, out)])
	var q := []; var mid := Vector2.ZERO   # the corner of this tile
	for d in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]: if piece(p + d, 1): q.append(d); mid += Vector2(d) + Vector2(0.5, 0.5)
	var side := [piece(p, 2), piece(p + Vector2i(0, -1), 2), piece(p, 3), piece(p + Vector2i(-1, 0), 3)]; var o := Vector3(-signf(mid.x), 0, -signf(mid.y))
	if q.size() == 1:
		var a: B = side[0 if q[0].y == 0 else 1]; var b: B = side[2 if q[0].x == 0 else 3]
		if a and b and at(p + Vector2i(-1 - q[0].x, -1 - q[0].y)) == null: r.append(["bastion", _stand(v + o * 0.36 + Vector3.UP * a.level, Vector3.BACK)])
	elif q.size() == 2 and mid.length() > 0.5:   # a straight wall, held where another one meets it from inside
		var run := [side[0], side[1]] if mid.y == 0.0 else [side[2], side[3]]; var joint: B = (side[2] if mid.x > 0.0 else side[3]) if mid.y == 0.0 else (side[0] if mid.y > 0.0 else side[1])
		if joint and run.all(func(w): return w != null and w.type != "door"): r.append(["bastion", _stand(v + o * 0.30 + Vector3.UP * joint.level, Vector3.BACK, Vector3(0.80, 0.93, 0.80))])
	return r
## What a room still costs there, less the pieces it shares with its neighbours.
## `k`: what building costs just now. Where that is less than usual every piece rounds up for itself, as it will when it is taken down.
func kit_cost(pos: Vector2i, rot: int, k := 1.0) -> Dictionary:
	var cost := {}
	for q in kit(pos, rot): if not shell.has(key(q[0], q[1], q[2])): var c := Data.scaled(Data.BUILDINGS[q[0]].cost, minf(1.0, k)); for i in c: cost[i] = cost.get(i, 0) + c[i]
	return Data.scaled(cost, maxf(1.0, k))
## The first piece of a room along a line of sight.
func look(from: Vector3, way: Vector3, reach := 12.0) -> B:
	if shell.is_empty(): return null
	var a := from
	for i in int(reach / 0.25):
		var b := a + way * 0.25; var t := tile(b); var w := edge(tile(a), t); if w and b.y > w.level and b.y < w.level + Data.ROOM_H: return w
		var r := piece(t, 1); if r and (a.y - r.level - Data.ROOM_H) * (b.y - r.level - Data.ROOM_H) <= 0.0: return r
		var f := piece(t, 0); if f and b.y <= f.level: return f
		a = b
	return null
## Near enough to load and unload? The closest store, or null.
func store_near(p: Vector2, more := 0.0) -> B:
	var best: B = null; var bd := 0.0
	for b: B in stores:
		var d: float = b.center().distance_to(p) - float(b.def.reach) - more; if d < bd: bd = d; best = b
	return best
func home() -> B:
	for b: B in stores: if b.kind == "hub": return b
	return null
func trading() -> bool: return extra.mast or count.get("mast", 0) > 0 or count.get("hub", 0) > 0
var extra := {store = 0.0, mast = false}   ## what the Behemoth carries of both, see the part `village`
func cap() -> float:
	var c: float = extra.store; for k in ["hub", "rack", "silo"]: for b: B in of(k): c += b.def.store   # the cottage is a hub, too
	return maxf(c, Data.BARE_CAP)

const GIFT := "gift"
## One that cost nothing. The word stands in the place of what it makes, or, where somebody can choose that, in the place of its item, so it stays.
## A storage port has it in front of what it leaves.
static func given(b: B) -> bool: return b.recipe.begins_with(GIFT) or b.filter.begins_with(GIFT)
## What stands in the place of the item, for the core. Of a sorter "gear,wire", or "!gear,wire" for all but these. Of a splitter or a conveyor the side that
## comes first, "0" to "3", in quarter turns to the right of where it runs. Of what needs power its group, behind the word for a gift. "" is what nobody chose.
static func heed(b: B) -> void:
	match b.kind:
		"sorter": b.nat.set_pick(b.id, PackedInt32Array(picks(b.filter).map(func(k): return Data.IDX.get(k, 0))), b.filter.begins_with(BUT))
		"splitter", "belt": b.nat.set_first(b.id, first(b.filter))
		_:
			if draws(b.type): b.nat.set_group(b.id, group(b))
			else: b.nat.set_filter(b.id, Data.IDX.get(b.filter, 0))
const BUT := "!"
static func picks(filter: String) -> Array: return Array(filter.trim_prefix(BUT).split(",", false))
static func first(filter: String) -> int: return int(filter) if filter in _SIDES else -1
const _SIDES := ["0", "1", "2", "3"]
## Somebody can choose what stands there.
static func minds(type: String) -> bool: return Data.BUILDINGS[type].kind in ["port", "sorter", "splitter", "belt"] or draws(type)
static func draws(type: String) -> bool: return Data.BUILDINGS[type].power < 0
static func group(b: B) -> int: var n: int = Data.POWER.groups.find(b.filter.trim_prefix(GIFT)); return n if n >= 0 else 0 if b.kind in Data.POWER.first else 1
## The same without what this type cannot have there. Believes nothing of it.
static func proper(type: String, filter: String) -> String:
	var kind: String = Data.BUILDINGS[type].kind
	match kind:
		"port": return filter if Data.ITEMS.has(filter) else ""
		"splitter": return filter if filter in _SIDES else ""
		"belt": return filter if filter in _SIDES and filter != "0" else ""
		"sorter":
			if filter.length() > 200: return ""
			var l := []; for k in picks(filter): if Data.ITEMS.has(k) and not k in l and l.size() < Data.EYE_MOST: l.append(k)
			return (BUT if filter.begins_with(BUT) else "") + ",".join(l)
	return filter if draws(type) and filter in Data.POWER.groups else ""
## Left for right: a side that comes first changes over.
static func flipped(type: String, filter: String) -> String: return str(posmod(-int(filter), 4)) if Data.BUILDINGS[type].kind in ["splitter", "belt"] and filter in _SIDES else filter
## How much of the power it needs it gets, 1.0: all of it. Never less than 0.12, `share` says how much there really is.
func fed(b: B) -> float: return 0.0 if rested.has(b.id) else maxf(0.12, share(b))
func share(b: B) -> float: return 0.0 if rested.has(b.id) else nat.shares()[group(b)]
## Whether one of a type has enough to do its work.
func lit(type: String) -> bool: return of(type).any(func(b): return fed(b) > 0.3)
static func mark(kind: String) -> Array: return ["", GIFT] if kind in ["crafter", "grower"] else [GIFT, ""]
## How many of its item a storage port leaves.
static func keeps(b: B) -> int: var n := b.recipe.trim_prefix(GIFT); return int(n) if n != "" else Data.PORT_KEEP[1]
func present(b: B) -> void:
	var q := mark(b.kind); if b.kind != "grower": b.recipe = q[0]
	b.filter = q[1]
const FLOODED := "The water is over it"
const RISE := 0.7                      ## metres a track may climb from one tile to the next, and within one
## The station of this kind closest to p, or null. An old hub stands in for some of them.
func station(type: String, p: Vector2) -> B:
	if count.get(type, 0) + count.get("hub", 0) == 0: return null
	var best: B = null; var bd := INF
	for t: String in [type, "hub"] if type in Data.HUB_DOES else [type]:
		for b: B in of(t): if b.type == t: var d := gap(b, p) - use(b); if d < bd: bd = d; best = b   # a list may be that of a kind: the cottage is a hub, too
	return best
## Metres from the edge of a building.
static func gap(b: B, p: Vector2) -> float: var h := b.size * Data.TILE * 0.5; return ((p - b.center()).abs() - Vector2(h, h)).max(Vector2.ZERO).length()
static func use(b: B) -> float: return b.def.get("use", 16.0)
## Burrows. SPAN: tiles from one end to the other at most, as in `rebuild` in native/src/factory.rs. near_burrow: the nearest end ahead (1) or behind (-1) that
## opens this way. comes_up: whether that one is the end where goods come up. Several in one line pair off from the back.
const SPAN := 6
static func near_burrow(f: Factory, at_: Vector2i, rot: int, way: int) -> B:
	for k in range(1, SPAN + 1): var q := f.at(at_ + DIRS[rot] * k * way); if q and q.kind == "tunnel" and q.rot == rot: return q
	return null
static func comes_up(f: Factory, b: B) -> bool: var q := near_burrow(f, b.pos, b.rot, -1); return q != null and not comes_up(f, q)
static func beltlike(b: B) -> bool: return b.kind in LOGISTICS
## (kind, quarter turns) of a tile of track by what it joins, one bool for each of DIRS. The same as `NativeRails.shape`, for tiles nobody has laid yet.
static func track_shape(has: Array) -> Vector2i:
	var n := has.count(true); if n == 0: return Vector2i(1, 0)
	if n == 4: return Vector2i(5, 0)
	if n == 3: return Vector2i(4, has.find(false))
	if n == 1: return Vector2i(1, has.find(true))
	if has[0] == has[2]: return Vector2i(2, has.find(true))
	return Vector2i(3, range(4).filter(func(h): return has[h] and has[(h + 1) % 4])[0])
## Where a chariot halts at this stop: the track before the middle of its front, rather to the left. MAX: there is none.
func stop_tile(b: B) -> Vector2i:
	var front: Vector2i = DIRS[b.rot]; var right: Vector2i = DIRS[(b.rot + 1) % 4]; var n: int = b.size
	var from := b.pos + Vector2i(maxi(0, front.x) * n - maxi(0, -front.x), maxi(0, front.y) * n - maxi(0, -front.y)) + Vector2i(maxi(0, -right.x), maxi(0, -right.y)) * (n - 1)   # the leftmost tile before it
	@warning_ignore("integer_division")
	for i in n: var k := (n - 1) / 2 + (i + 1) / 2 * (1 if i % 2 else -1); var t := from + right * k; if rails.has_rail(t.x, t.y): return t
	return Vector2i.MAX
## So low that whoever comes on foot or on wheels goes over it.
static func low(b: B) -> bool: return beltlike(b) or b.kind in RAILS

## Where the ship lies that belongs to a harbour there: its middle, seen from above. It lies along the quay.
static func berth(pos: Vector2i, rot: int, n: int) -> Vector2: return (Vector2(pos) + Vector2(n, n) * 0.5 + Vector2(DIRS[posmod(rot, 4)]) * (n * 0.5 + 2.2)) * Data.TILE

## Why it may not stand in the caverns, or may not lead there. "" if nothing of them is against it.
func _cave(type: String, pos: Vector2i, deep: bool) -> String:
	var native: NativeTerrain = sim.terrain.nat; var n: int = Data.BUILDINGS[type].size
	if deep and not type in Data.CAVERN.may: return "Not under the rock"
	if not deep and type == "pillar": return "Only under the rock"
	for y in n: for x in n:
		var t := pos + Vector2i(x, y); var o := Data.other_end(t); var c := (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE; var there := at(o)
		if deep:
			if not native.hollow(t): return "Dig here first"
			if native.ceiling(c.x, c.y) - sim.terrain.height(c.x, c.y) < Data.TOP.get(type, 2.0): return "The rock is too low"
			if there and there.kind == "shaft": return "The ladder stands here"
		if type == "shaft":
			if not native.solid(o) and not native.hollow(o): return "Too far from your landing"
			if there: return "Something stands below it"
		elif type == "hoist":
			if not deep and not native.hollow(o): return "Nothing is dug below it"
			if there: return "Something stands %s it" % ("above" if deep else "below")
			if deep: var no := _barred((Vector2(o) + Vector2(0.5, 0.5)) * Data.TILE); if no: return no
			if deep and sim.terrain.wet(c.x - Data.CAVERN.aside * Data.TILE, c.y): return "Water stands above it"
	return ""
## The same for the clouds.
func _cloudy(type: String, pos: Vector2i, up: bool) -> String:
	var native: NativeTerrain = sim.terrain.nat; var n: int = Data.BUILDINGS[type].size
	if up and not type in Data.CLOUD.may: return "Not in the clouds"
	if not up and type != "jacob": return "Only in the clouds"
	for y in n: for x in n:
		var o := Data.loft(pos + Vector2i(x, y))
		if not native.cloud(pos + Vector2i(x, y) if up else o): return "There is no cloud here" if up else "No cloud hangs over this place"
		var there := at(o); if there and (there.kind == "jacob" or not up): return "The ladder stands here" if up else "Something stands above it"
	if type != "pot": return ""
	var c := (Vector2(pos) + Vector2(n, n) * 0.5) * Data.TILE; if sim.terrain.ore_at(c) != "raw_spice": return "Needs a drift of manna"
	return "One pot gathers all of a drift" if of("pot").any(func(b): return not _apart.has(b.id) and b.center().distance_to(c) < Data.CLOUD.r * 2.0) else ""
## "" if the building may stand here, otherwise the reason shown to the player.
func can_place(type: String, pos: Vector2i, rot := 0) -> String:
	var def: Dictionary = Data.BUILDINGS[type]
	if def.kind == "shell": return can_shell(type, pos, rot)
	if def.kind == "kit":
		var some := false
		for q in kit(pos, rot): if not shell.has(key(q[0], q[1], q[2])): some = true; if q[0] == "floor": var no := can_shell("floor", q[1], 0); if no != "": return no
		return "" if some else "Something is already here"
	if count.get(type, 0) >= def.get("max", 1 << 30): return "You already have one. Take it down first"
	var decks := 0; var deep := Data.below(pos.x * Data.TILE)
	if deep or def.kind in ["shaft", "pillar", "hoist"]: var no := _cave(type, pos, deep); if no: return no
	var up := Data.above(pos.x * Data.TILE)
	if up or type in ["jacob", "pot", "rod"]: var no := _cloudy(type, pos, up); if no: return no
	var lo := 1e9; var hi := -1e9; var sand := 0; var n: int = def.size
	for ty in n: for tx in n:
		var t := pos + Vector2i(tx, ty); var o := at(t)
		if o and not (def.kind == "belt" and o.kind == "belt" and o.type != type or type == "beacon" and o.type == "track"): return "Something is already here"
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE
		if not deep and not up and absf(p.x) > 930.0 or absf(p.y) > 930.0: return "Outside the survey area"
		var no := _barred(p); if no: return no
		var y: float = sim.terrain.bed_height(p.x, p.y); lo = minf(lo, y); hi = maxf(hi, y)
		if not sim.terrain.is_rock(p.x, p.y): sand += 1
		if shell.is_empty(): continue
		var f := piece(t, 0); if f: decks += 1; if def.get("indoor", false) and not indoors(t): return "Needs a finished room"
		if tx > 0 and piece(t, 2) or ty > 0 and piece(t, 3): return "A wall is in the way"
	if def.get("indoor", false) and decks == 0: return "Needs a finished room"
	if decks > 0 and decks < n * n: return "Half on a mosaic floor"
	if is_finite(water) and base_y(type, pos) < water - DROWN: return FLOODED
	if hi - lo > 0.9 * n: return "Too steep"
	var c := (Vector2(pos) + Vector2(n, n) * 0.5) * Data.TILE
	match def.get("place", ""):
		"ore": if sim.terrain.ore_at(c) == "": return "Needs an ore vein"
		"spice":
			if sim.spice.amount_at(c) <= 0.0: return "Needs a manna field"
			if not sim.claims[sim.spice.erg_at(c)]: return "Buy the charter for this field first"
		"rock":
			if c.length() > Data.PLATEAU_R - 12.0: return "Too far from your landing"
			return _flat(pos, n)
		"solid":
			if sand > 0: return "Needs solid rock"
			if decks == 0 and hi - lo > def.get("even", 0.3 * n): return "Needs flat rock"
		"shore":
			var d := Vector2(DIRS[posmod(rot, 4)]); var side := Vector2(-d.y, d.x); var at_ := berth(pos, rot, n); if lo < sim.terrain.level: return "Too far out"
			for a in [-1.0, 1.5]: for b in [-4.0, 0.0, 4.0]: var q: Vector2 = at_ + d * a + side * b; if not sim.terrain.open(q.x, q.y): return "Its front needs open water"
		"mooring": return "Too far out" if lo < sim.terrain.level else Boats.bars(sim.terrain, pos, rot)
		"reach": return "Too far out" if lo < sim.terrain.level else Fish.bars(sim.terrain, pos, rot)
		"sand": if sand < n * n * 0.9 and not (horn_anywhere and type == "thumper"): return "Needs open ground"
		"rail":
			if sim.terrain.wet(c.x, c.y): return "Not in water"
			var h: float = sim.terrain.bed_height(c.x, c.y); var low_ := INF; var high := -INF
			@warning_ignore("integer_division")
			for i in 4: var y: float = sim.terrain.bed_height((pos.x + i % 2) * Data.TILE, (pos.y + i / 2) * Data.TILE); low_ = minf(low_, y); high = maxf(high, y)
			if high - low_ > RISE: return "Too steep"
			for d in DIRS: if rails.has_rail(pos.x + d.x, pos.y + d.y) and absf(sim.terrain.bed_height(c.x + d.x * Data.TILE, c.y + d.y * Data.TILE) - h) > RISE: return "Too steep"
		"track": if at(pos) == null: return "Needs a track"
	return ""

## What a machine takes or gives there: in the clouds all is light, and the wind strong.
static func kw(def: Dictionary, pos: Vector2i) -> float: return float(def.power) * (1.0 if not Data.above(pos.x * Data.TILE) else Data.CLOUD.light if def.power < 0 else Data.CLOUD.wind if def.kind == "wind" else 1.0)
## What the native core is told of a machine: see `add` in native/src/factory.rs.
func _nums(b: B, product: int) -> PackedFloat32Array:
	var deep := Data.apart(b.pos.x * Data.TILE); var out_: bool = b.def.get("safe", false) or deep
	return PackedFloat32Array([b.size, b.def.get("speed", 0.0), kw(b.def, b.pos), b.def.get("rate", b.def.get("burn_rate", 0.0)) * float(Data.ITEMS[Data.KEYS[product]].get("hard", 1.0) if product else 1.0), b.def.get("cap", 0), product, Data.IDX.get(b.def.get("burn", ""), 0),
		0.0 if b.kind == "wall" or out_ else (0.6 if b.kind in ["turret", "pad", "seller", "barracks"] or b.type in ["refinery", "worm_pen"] else 1.0), 0.0 if b.kind == "hub" or out_ else (0.4 if b.type in ["worm_pen", "derrick", "pad"] else 1.0), float(out_), 0.0 if deep else _air(b), float(b.tier > 1), maxi(0, Data.YEARLY.find(b.def.get("year", "")))])
var raised := {}                       ## id -> tier, of all that are not the first. A stream has its tier in its type
## Another tier of the same thing, in place: what is in it, on it and set stays, and so does how worn it is. `to` as in Tiers.at. hp: false while a world is
## opened, where the health of it is already known.
func refit(b: B, to: int, hp := true) -> void:
	var q := Tiers.become(b.type, to); var ratio := b.hp / b.maxhp
	if q[0] != b.type:   # a stream
		count[b.type] -= 1; b.type = q[0]; count[b.type] = count.get(b.type, 0) + 1; _touched[b.id] = true
	b.tier = q[1]; b.def = Tiers.row(b.type, b.tier); b.maxhp = b.def.hp; b.hp = b.maxhp * ratio if hp else b.hp
	if b.tier > 1: raised[b.id] = b.tier
	else: raised.erase(b.id)
	if b.kind != "shell": nat.refit(b.id, _nums(b, Data.IDX.get(b.data.get("item", ""), 0)))

func add(type: String, pos: Vector2i, rot: int, id := 0) -> B:
	var b := B.new(); b.nat = nat; b.def = Data.BUILDINGS[type]; b.type = type; b.kind = b.def.kind; b.pos = pos; b.rot = rot; b.size = b.def.size
	b.maxhp = b.def.hp; b.hp = b.maxhp; _laid = _laid and low(b)
	if id == 0: id = next_id
	elif id < next_id: again += 1
	b.id = id; next_id = maxi(next_id, id + 1); var keep := Vector2.ZERO; var side := ""
	if b.kind == "shell":
		if b.def.layer == 2: b.rot = rot & 1
		_enter(b); return b
	if b.kind == "belt" or type == "beacon": var o := at(pos); if o: keep = nat.belt_state(o.id); side = o.filter if o.kind == b.kind and o.rot == rot else ""; remove(o)
	_enter(b); if keep.x > 0.0: nat.put_belt(id, int(keep.x), keep.y)
	if b.kind in Data.POWER.first: heed(b)
	if b.kind in ["crafter", "grower"]: set_recipe(b, Data.recipes_for(type)[0])
	elif b.kind == "belt" and side: b.filter = side
	elif b.kind == "port": set_recipe(b, str(Data.PORT_KEEP[1]))
	elif b.kind == "thumper": b.timer = Data.DRUM_TIME
	return b
## It stands where its `pos` and `rot` say from now on, in all the lists and in the core.
func _enter(b: B) -> void:
	var id := b.id; var pos := b.pos; all[id] = b; b.touched = _touched; b.worn = worn; _touched[id] = true; count[b.type] = count.get(b.type, 0) + 1; if b.tier > 1: raised[id] = b.tier
	if b.kind == "shell":
		b.level = level_for(b.type, pos, b.rot); var k := key(b.type, pos, b.rot); shell[k] = b; _rooms.clear()
		if b.def.layer == 2: nat.add_wall(id, pos.x, pos.y, b.rot == 1, b.level)
		nat.piece(pos.x, pos.y, k.z, b.type == "door", true); return
	var product := 0
	if b.kind == "miner": product = Data.IDX[{"miner": sim.terrain.ore_at(b.center()), "sandpump": "sand", "windtrap": "water", "pot": "raw_spice"}[b.type]]; b.data.item = Data.KEYS[product]
	var nums := _nums(b, product); if b.kind == "tent": nums[8] = 0.0   # no serpent is drawn to it
	nat.add(id, b.kind, pos.x, pos.y, b.rot, nums)
	if b.kind == "hoist" and Data.below(pos.x * Data.TILE): vents[id] = b
	if beltlike(b): belts += 1
	elif b.kind in RAILS: rails.lay(pos.x, pos.y, b.type == "beacon")
	else:
		machines.append(b)
		for k in [b.kind] if b.kind == b.type else [b.kind, b.type]:
			if not lists.has(k): lists[k] = []
			lists[k].append(b)
	if b.def.has("reach"): stores.append(b)

# ---------------------------------------------------------------- moving what stands
var _apart := {}; var _off := {}       ## what is only thought away, see `part_with`: ids, and pieces of rooms by their keys
## As if these were not there, to ask what could stand in their place. Never without `rejoin` after it, before anything else happens.
func part_with(l: Array) -> void:
	for b: B in l:
		count[b.type] -= 1
		if b.kind == "shell": var k := key(b.type, b.pos, b.rot); _off[k] = b; shell.erase(k)
		else: _apart[b.id] = true
	if _off: _rooms.clear()
func rejoin() -> void:
	for id in _apart: count[all[id].type] += 1
	for k in _off: count[_off[k].type] += 1
	if _off: shell.merge(_off); _rooms = {}
	_apart.clear(); _off.clear()
## All of these stand somewhere else at once, `to`: [tile, turn, filter] for each. They stay who they are, with their goods, tier, settings, wear and whatever slows them. Whether there is room is asked
## before, see `Moving`. l: floors first, then walls, as for building.
func move(l: Array, to: Array) -> void:
	var had := []; again += 1
	for b: B in l: had.append([hindered.get(b.id, {})] + ([] if b.kind == "shell" or b.kind in RAILS else [nat.belt_state(b.id)] if beltlike(b) else [nat.inv(b.id), nat.out(b.id), nat.mstate(b.id)])); remove(b)
	for i in l.size():
		var b: B = l[i]; var h: Array = had[i]; b.pos = to[i][0]; b.rot = to[i][1]; b.data.erase("floor"); _enter(b); b.hp = b.hp
		if h.size() == 1: continue
		if b.recipe != "": set_recipe(b, b.recipe)
		b.filter = to[i][2]
		if h.size() == 2: if h[1].x > 0.0: nat.put_belt(b.id, int(h[1].x), h[1].y)
		if h.size() == 4: nat.set_inv(b.id, h[1]); nat.set_out(b.id, h[2]); nat.set_mstate(b.id, h[3])
		if h[0]: hindered[b.id] = h[0]; nat.hinder(b.id, pace(b.id))

## How much life it takes out of the land around it. Below zero it gives.
static func _air(b: B) -> float: return -float(Data.LAND.grove.by) if b.kind == "grove" else (float(Data.LAND.smoke) if b.def.power < 0 and not b.type in Data.LAND.clean else 0.0)
var horn_anywhere := false             ## a ram's horn may stand on rock, as long as there are locusts to drive off
var rested := {}                       ## id -> who switched it off, see the part `switches`
var hindered := {}                     ## id -> {cause: factor}
## Something slows a stream or a machine, 0: it stands, 1: it does not any more. The worst of all causes counts. Gone with the building, not saved: whoever slows it says so again.
func hinder(id: int, by: String, factor: float) -> void:
	if not all.has(id): return
	var h: Dictionary = hindered.get(id, {}); if factor < 1.0: h[by] = factor
	else: h.erase(by)
	if h: hindered[id] = h
	else: hindered.erase(id)
	nat.hinder(id, pace(id))
func slowed(id: int, by: String) -> bool: return hindered.get(id, {}).has(by)
## How often something came back under the number it had before: taken down and undone, raised out of its rubble, or moved. What slowed it may be gone or not hold there, so whoever slows buildings looks at this, too.
var again := 0
func pace(id: int) -> float: return hindered[id].values().min() if hindered.has(id) else 1.0

func remove(b: B) -> void:
	if not all.has(b.id): return
	hindered.erase(b.id); raised.erase(b.id); _laid = _laid and low(b)
	_rows.erase(b.id); worn.erase(b.id); b.worn = null
	if b.kind == "shell": nat.drop_wall(b.id); var k := key(b.type, b.pos, b.rot); nat.piece(k.x, k.y, k.z, false, false); shell.erase(k); all.erase(b.id); count[b.type] -= 1; _rooms.clear(); return
	stores.erase(b)
	nat.remove(b.id); all.erase(b.id); count[b.type] -= 1
	if beltlike(b): belts -= 1; vents.erase(b.id)
	elif b.kind in RAILS: rails.lift(b.pos.x, b.pos.y)
	else:
		machines.erase(b); for k in [b.kind] if b.kind == b.type else [b.kind, b.type]: lists[k].erase(b)
func set_rot(b: B, r: int) -> void:
	if b.kind == "shell": return
	b.rot = r; nat.set_rot(b.id, r)
## For a storage port the recipe is how many of the item it leaves in the hub.
func set_recipe(b: B, r: String) -> void:
	if b.kind == "port": b.recipe = GIFT + r if given(b) and not r.begins_with(GIFT) else r; nat.set_keep(b.id, keeps(b)); return
	b.recipe = Data.recipes_for(b.type)[0] if b.kind == "grower" else r   # it bears one thing, whatever anybody says
	nat.set_recipe(b.id, RECIPE_IDS.find(b.recipe))
func set_filter(b: B, item: String) -> void: b.filter = GIFT + item if b.filter.begins_with(GIFT) and not item.begins_with(GIFT) else item
## The rules of the requests "recipe" and "filter", for the host and for a guess alike. False: it may not be, and nothing changed.
func ask_recipe(b: B, r: Variant, can: Callable) -> bool:
	if not (r is String or r is StringName): return false   # a name straight out of Data.RECIPES is a StringName
	r = String(r)
	if b.kind == "port":
		if not Data.port_word(r): return false
		r = str(int(r))
	elif not Data.RECIPES.has(r) or Data.RECIPES[r].machine != b.type or not can.call(r): return false
	set_recipe(b, r); return true
func ask_filter(b: B, item: Variant) -> bool:
	if not item is String or not minds(b.type) or b.kind == "port" and not Data.ITEMS.has(item): return false
	if b.kind == "port" and b.filter != item and keeps(b) == Data.port_keep(b.filter if b.filter else "plate"): set_recipe(b, str(Data.port_keep(item)))
	set_filter(b, proper(b.type, item)); return true
## What a new building is asked to be at once, [recipe, filter]. The filter first: it brings its own number to keep, which the recipe of a port then sets.
func set_up(b: B, more: Array, can: Callable) -> void:
	if more.size() > 1: ask_filter(b, more[1])
	if more: ask_recipe(b, more[0], can)

var _asks := 1.0   ## how much more power everything asks for
var _skill := 1.0  ## how much faster what is raised works, see the Psalm of Skill
func tick(dt: float) -> void:
	if sim.mod("streams") <= 0.0: return
	var due: float = sim.mod("draw"); if due != _asks: _asks = due; nat.draw_by(due)
	var skill := Data.psalm(sim.psalms, "skill"); if skill != _skill: _skill = skill; nat.skill_by(skill)
	var before := pack(sim.storage); var plates: int = before[Data.IDX.plate]
	var after := nat.tick(dt, before, sim._cap, sim.faith_boost(), sim.storm, sim.sunlight(), (3.0 if sim.techs.has("deep_drill") else 1.0) * Data.psalm(sim.psalms, "harvest") * sim.mod("digging") / (Data.psalm(sim.psalms, "labour") * maxf(0.01, sim.mod("machines"))))   # a spire digs, it does not craft
	if after != before:
		for i in range(1, after.size()): if after[i] != before[i]: sim.storage[Data.KEYS[i]] = after[i]
		if after[Data.IDX.plate] > plates: sim.progress.advance("feed_hub", after[Data.IDX.plate] - plates)
	var sold := nat.take_sold()
	for i in sold.size(): if sold[i] > 0: sim.market.sell(Data.KEYS[i], sold[i]); sim.stats.auto_sold = nat.auto_sold

func save() -> Array: return rows(capture())
## A copy of this moment, as cheap as it gets. `rows` turns it into what is saved, on any thread.
func capture() -> Array:
	for id in _touched:
		var b: B = all.get(id); if b: _rows[id] = [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter]
	_touched.clear(); var clocks := {}; for b: B in machines: clocks[b.id] = [b.acc, b.timer]
	return [all.keys(), _rows.duplicate(), clocks, nat.snapshot()]
var _rows := {}; var _touched := {}   ## id -> what is saved of it, never changed, only replaced
static func rows(c: Array) -> Array:
	var s: Array = c[3]; var belt := {}; var mach := {}; var n: int = s[3].size() / maxi(1, s[2].size()); var r := []; for i in s[0].size(): belt[s[0][i]] = s[1][i]
	for i in s[2].size(): mach[s[2][i]] = i
	for id in c[0]:
		var q: Array = c[1][id]; var w := q.duplicate(); var m: int = mach.get(id, -1); var k: Array = c[2].get(id, [0.0, 0.0])
		if m < 0 and Data.BUILDINGS[q[1]].kind in ["shell", "track"]: w.append_array([0, 0.0])   # pieces of a room and track have no goods
		elif Data.BUILDINGS[q[1]].kind in LOGISTICS: var cell: Vector2 = belt.get(id, Vector2.ZERO); w.append_array([int(cell.x), cell.y])
		elif m < 0: w.append_array([{}, {}, PackedFloat32Array(), k[0], k[1]])
		else: w.append_array([unpack(s[3].slice(m * n, m * n + n)), unpack(s[4].slice(m * n, m * n + n)), s[5].slice(m * 5, m * 5 + 5), k[0], k[1]])
		r.append(w)
	return r

func load_from(a: Array) -> void:
	for d in a:
		var b := add(d[1], d[2], d[3], d[0]); b.hp = d[4]; if b.kind == "shell" or b.kind in RAILS: b.recipe = d[5]; continue
		if d[5] != "": set_recipe(b, d[5])
		if d[6] != "": set_filter(b, d[6])
		if beltlike(b): nat.put_belt(b.id, d[7], d[8])
		else: b.inv = d[7]; b.out = d[8]; nat.set_mstate(b.id, d[9]); b.acc = d[10]; b.timer = d[11]
	for b: B in all.values(): if beltlike(b) and at(b.pos) != b: remove(b)   # something else stands on its ground: nobody could see, use or take down this one
	capture()   # so the first save has nothing to catch up on
