class_name Pattern extends RefCounted
## What is carved into a tablet: a piece of a factory without its goods, to be laid again elsewhere. Only pure functions, for both sides.
## A tablet is {name: String, size: Vector2i, rows: Array}, a row [type, x, y, rot, recipe, filter], and a seventh only where it is above the first: the
## tier, see Tiers. A wall stands on the west (rot 0) or north (rot 1) edge of its tile, so one on the far border has x == size.x or y == size.y.

enum {FREE, SAME, TAKEN, UNKNOWN}
const HEAD := "EDEN1."
const _ROW := 6                        ## bytes a row takes in the packed form
static var _fit := RegEx.create_from_string("\\A[A-Za-z0-9_-]++\\z")
static var _crcs := _crc_table()

static func layer(type: String) -> int: return Data.BUILDINGS[type].get("layer", -1)
## The tier a piece was carved with.
static func tier(r: Array) -> int: return r[6] if r.size() > 6 else 1
## The highest on the way to this one that these know.
static func learnt(type: String, t: int, techs: Variant) -> int:
	while t > 1 and not Tiers.known(type, t, techs): t = Tiers.from(type, t)
	return t
## What laying one piece costs. The only place that looks it up. dearer: Sim.mod("build_cost").
static func price(type: String, t := 1, covenant := "", dearer := 1.0) -> Dictionary: return Data.scaled(Tiers.price(type, t, covenant) if t > 1 else Data.cost_in(type, covenant), dearer)

## Everything wholly inside the rectangle, walls on its border too.
static func take(fac: Factory, rect: Rect2i) -> Dictionary:
	var rows := []
	for y in rect.size.y + 1: for x in rect.size.x + 1:
		var t := rect.position + Vector2i(x, y); var here := []; var on := x < rect.size.x and y < rect.size.y
		if on: var b := fac.at(t); here = [b if b and b.pos == t and x + b.size <= rect.size.x and y + b.size <= rect.size.y else null, fac.piece(t, 0), fac.piece(t, 1)]
		if y < rect.size.y: here.append(fac.piece(t, 2))
		if x < rect.size.x: here.append(fac.piece(t, 3))
		for b: Factory.B in here: if b and b.type not in Data.TABLET_NOT: rows.append(_row([b.type, x, y, b.rot, b.recipe.trim_prefix(Factory.GIFT), "" if b.filter == Factory.GIFT else b.filter], b.tier))
	return {name = "", size = rect.size, rows = rows}
static func _row(r: Array, t: int) -> Array:
	if t > 1: r.append(t)
	return r

## A quarter round, the way R turns a building.
static func turn(t: Dictionary) -> Dictionary:
	var h: int = t.size.y; var rows := []
	for r in t.rows:
		var x: int = r[1]; var y: int = r[2]; var rot: int = r[3]; var d: Dictionary = Data.BUILDINGS[r[0]]
		if layer(r[0]) == 2: rows.append(_row([r[0], h - y - (1 if rot == 0 else 0), x, 1 - rot, r[4], r[5]], tier(r)))
		else: rows.append(_row([r[0], h - y - int(d.size), x, (rot + 1) % 4, r[4], r[5]], tier(r)))
	return {name = t.name, size = Vector2i(h, t.size.x), rows = rows}
## Left for right. The rows keep their order.
static func mirror(t: Dictionary) -> Dictionary:
	var w: int = t.size.x; var rows := []
	for r in t.rows:
		var x: int = r[1]; var rot: int = r[3]
		if layer(r[0]) == 2: rows.append(_row([r[0], w - x - rot, r[2], rot, r[4], r[5]], tier(r)))
		else: rows.append(_row([r[0], w - x - int(Data.BUILDINGS[r[0]].size), r[2], posmod(2 - rot, 4), r[4], r[5]], tier(r)))
	return {name = t.name, size = t.size, rows = rows}
## The ways to lay one, 0 to 7: quarters it is turned by, and 4 more when it was mirrored before that.
const WAYS := 8
static func way(t: Dictionary, k: int) -> Dictionary:
	if k & 4: t = mirror(t)
	for i in k & 3: t = turn(t)
	return t
static func turned(k: int, by: int) -> int: return k & 4 | posmod(k + by, 4)
## The way that lays the mirror image of what this one lays. wide: x is what changes sides, else y.
static func flipped(k: int, wide: bool) -> int: return (k ^ 4) & 4 | posmod((0 if wide else 2) - k, 4)

## So that each piece has what it stands on when its turn comes: floors, walls, roofs from the walls inwards, everything else.
static func order(rows: Array) -> Array:
	var floors := []; var walls := []; var rest := []; var over := {}; var edge := {}
	for r in rows:
		match layer(r[0]):
			0: floors.append(r)
			1: over[Vector2i(r[1], r[2])] = r
			2: walls.append(r); edge[Vector3i(r[1], r[2], r[3])] = true
			_: rest.append(r)
	var q := over.keys().filter(func(t): return edge.has(Vector3i(t.x, t.y, 0)) or edge.has(Vector3i(t.x, t.y, 1)) or edge.has(Vector3i(t.x + 1, t.y, 0)) or edge.has(Vector3i(t.x, t.y + 1, 1)))
	var seen := {}; var i := 0; for t in q: seen[t] = true
	while i < q.size():
		for d in Factory.DIRS: var n: Vector2i = q[i] + d; if over.has(n) and not seen.has(n): seen[n] = true; q.append(n)
		i += 1
	for t in over: if not seen.has(t): q.append(t)   # they rest on what stands there already, if on anything
	return floors + walls + q.map(func(t): return over[t]) + rest

## Whether each of up to n ordered rows from `from` on can stand with the pattern's corner at `at`. Gives where it stopped, so that a big one
## can be asked a slice at a time. dream: the same dictionary for all slices spares them supposing its rooms anew, `us`: a slice ends after so many microseconds.
static func check(fac: Factory, techs: Variant, rows: Array, at: Vector2i, states: PackedByteArray, from: int, n: int, dream := {}, us := 0) -> int:
	if states.size() != rows.size(): states.resize(rows.size())
	var end := mini(from + n, rows.size()); var t := Time.get_ticks_usec()
	if dream and from > 0: fac.recall(dream)
	else: for i in from: var r: Array = rows[i]; if layer(r[0]) >= 0 and states[i] == FREE: fac.suppose(r[0], at + Vector2i(r[1], r[2]), r[3])
	for i in range(from, end):
		var r: Array = rows[i]; var pos := at + Vector2i(r[1], r[2]); states[i] = _state(fac, techs, r[0], pos, r[3])
		if layer(r[0]) >= 0 and states[i] == FREE: fac.suppose(r[0], pos, r[3])
		if us and i & 3 == 3 and Time.get_ticks_usec() - t > us: end = i + 1; break
	var had := fac.wake(); dream.clear(); dream.merge(had); return end
static func _state(fac: Factory, techs: Variant, type: String, pos: Vector2i, rot: int) -> int:
	var l := layer(type); var o: Factory.B = fac.at(pos) if l < 0 else fac.shell.get(Factory.key(type, pos, rot))
	if o and o.type == type and o.pos == pos and (l >= 0 or o.rot == rot): return SAME
	if not Data.knows(Data.BUILDINGS[type], techs): return UNKNOWN
	return FREE if fits(fac, type, pos, rot) else TAKEN
## A tablet never replaces a stream that lies there, as building by hand does: taking it back could not bring that one back.
static func fits(fac: Factory, type: String, pos: Vector2i, rot: int) -> bool: return fac.can_place(type, pos, rot) == "" and (layer(type) >= 0 or fac.at(pos) == null)
## Each type and tier is asked for its price once. tiers: what each row is laid at, else what was carved.
static func cost(rows: Array, states: PackedByteArray, prices: Callable = price, tiers := PackedByteArray()) -> Dictionary:
	var many := {}; var sum := {}
	for i in rows.size(): if states[i] == FREE: var k := [rows[i][0], tiers[i] if tiers else tier(rows[i])]; many[k] = many.get(k, 0) + 1
	for k in many: var c: Dictionary = prices.call(k[0], k[1]); for item in c: sum[item] = sum.get(item, 0) + c[item] * many[k]
	return sum
## What would be laid with these stores: [what it costs, the tier of every row]. Each at its own, or the highest learned on the way there. Where the
## stores do not reach for all of that, every piece is first counted at the first tier and then raised again, in the order of laying, as high as they reach.
static func pick(rows: Array, states: PackedByteArray, techs: Variant, stores: Dictionary, prices: Callable = price) -> Array:
	var tiers := PackedByteArray(); tiers.resize(rows.size()); tiers.fill(1); var high := []
	for i in rows.size(): if states[i] == FREE and tier(rows[i]) > 1: var t := learnt(rows[i][0], tier(rows[i]), techs); if t > 1: tiers[i] = t; high.append(i)
	var sum := cost(rows, states, prices, tiers)
	if high.is_empty() or sum.keys().all(func(k): return stores.get(k, 0) >= sum[k]): return [sum, tiers]
	var want := tiers.duplicate(); tiers.fill(1); sum = cost(rows, states, prices, tiers); var memo := {}
	if not sum.keys().all(func(k): return stores.get(k, 0) >= sum[k]): return [sum, tiers]   # not even so
	for i: int in high:
		var type: String = rows[i][0]; var t: int = want[i]
		while t > 1:
			var k := [type, t]; if not memo.has(k): memo[k] = _more(prices.call(type, t), prices.call(type, 1))
			var more: Dictionary = memo[k]; var enough := true; for item in more: if stores.get(item, 0) < sum.get(item, 0) + more[item]: enough = false
			if enough: tiers[i] = t; for item in more: sum[item] = sum.get(item, 0) + more[item]
			t = 1 if enough else Tiers.from(type, t)
	return [sum, tiers]
static func _more(a: Dictionary, b: Dictionary) -> Dictionary:
	var r := {}; for k in a: var n: int = a[k] - b.get(k, 0); if n > 0: r[k] = n
	return r

# ---------------------------------------------------------------- shared with strangers: nothing below may trust what it is given
## [a tablet in which everything is as it must be, how many rows were left out], or [{}, 0].
static func sound(t: Dictionary) -> Array:
	var none := [{}, 0]; var size: Variant = t.get("size"); var all: Variant = t.get("rows"); var most: int = Data.TABLET.side
	if not size is Vector2i or size.x < 1 or size.y < 1 or size.x > most or size.y > most or not all is Array or all.size() < 1 or all.size() > Data.TABLET.pieces: return none
	var rows := []; var used := {}
	for r in all:
		if not r is Array or r.size() < 6 or r.size() > 7 or not (r[0] is String and r[1] is int and r[2] is int and r[3] is int and r[4] is String and r[5] is String): continue
		var type: String = r[0]; if not Data.BUILDINGS.has(type) or type in Data.TABLET_NOT: continue
		var d: Dictionary = Data.BUILDINGS[type]; var l := layer(type); var x: int = r[1]; var y: int = r[2]; var rot: int = r[3]; var n: int = d.size
		if rot < 0 or rot > (1 if l == 2 else 3) or x < 0 or y < 0 or x > most or y > most or x + n > size.x + int(l == 2 and rot == 0) or y + n > size.y + int(l == 2 and rot == 1): continue
		var keys := [Factory.key(type, Vector2i(x, y), rot)] if l >= 0 else []
		if l < 0: for i in n * n: keys.append(Vector2i(x + i % n, y + i / n))
		if keys.any(func(k): return used.has(k)): continue
		for k in keys: used[k] = true
		var recipe: String = r[4]; var filter: String = r[5]
		if not (Data.RECIPES.has(recipe) and Data.RECIPES[recipe].machine == type or d.kind == "port" and Data.port_word(recipe)): recipe = ""
		if d.kind not in ["sorter", "port"] or not Data.ITEMS.has(filter): filter = ""
		var up: Variant = r[6] if r.size() > 6 else 1   # a tier that is none is taken off, the piece stays
		rows.append(_row([type, x, y, rot, recipe, filter], up if up is int and _tiered(type, up) else 1))
	return [{name = clean(t.get("name")), size = size, rows = rows}, all.size() - rows.size()] if rows else none
static func _tiered(type: String, t: int) -> bool: return Tiers.OF.has(type) and t > 1 and t <= Tiers.count(type)
## Without line breaks, marks that turn the writing round or hide in it, and the brackets that rich text reads.
static func clean(name: Variant) -> String:
	var r := seen((name as String).left(Data.TABLET.letters * 8)).replace("[", "").replace("]", "") if name is String else ""
	r = r.strip_edges().left(Data.TABLET.letters).strip_edges(); return r if r else "Tablet"
## Without what nobody sees: control characters, and those that turn the line around for everybody who reads it.
static func seen(text: String) -> String:
	var r := ""; for c in text:
		var u := c.unicode_at(0); if u < 32 or u >= 127 and u < 160 or u >= 0x200B and u <= 0x200F or u >= 0x2028 and u <= 0x202E or u >= 0x2060 and u <= 0x206F or u >= 0xD800 and u < 0xE000 or u == 0xFEFF or u > 0x10FFFF: continue
		r += c
	return r

## A byte counts the words, so a tablet with hundreds of different numbers in its wellhouses loses the last ones: those leave what every new one leaves.
## Little endian: name, size, table of types, table of words (recipes and filters, 0 is none), rows of six bytes. The tier sits above the two
## bits of the turn, so a tablet without tiers packs to the same bytes as before there were any.
static func pack(t: Dictionary) -> PackedByteArray:
	var types := {}; var words := {}; var b := PackedByteArray(); var body := PackedByteArray()
	for r in t.rows:
		if not types.has(r[0]): types[r[0]] = types.size()
		for w in [r[4], r[5]]: if w != "" and not words.has(w) and words.size() < 255: words[w] = words.size() + 1
		body.append_array([types[r[0]], r[1], r[2], r[3] | (tier(r) - 1) << 2, words.get(r[4], 0), words.get(r[5], 0)])
	_say(b, t.name); b.append_array([t.size.x, t.size.y])
	for table: Dictionary in [types, words]: b.append(table.size()); for w in table: _say(b, w)
	b.append_array([t.rows.size() & 255, t.rows.size() >> 8]); b.append_array(body); return b
static func _say(b: PackedByteArray, w: String) -> void: var u := w.to_utf8_buffer(); b.append(u.size()); b.append_array(u)

## Reads no further than there is. After `lost` everything it gave is worth nothing.
class Reader:
	var b: PackedByteArray; var i := 0; var lost := false
	func byte() -> int: return take(1)[0]
	func take(n: int) -> PackedByteArray:
		if i + n > b.size(): lost = true; var z := PackedByteArray(); z.resize(n); return z
		i += n; return b.slice(i - n, i)
	func word(ascii: bool) -> String:
		var u := take(byte()); if lost or (Array(u).any(func(c): return c < 33 or c > 126) if ascii else not Pattern._utf8(u)): lost = true; return ""
		return u.get_string_from_utf8()
	func table() -> Array:
		var r := []; for k in byte(): r.append(word(true)); if lost: break
		return r
## The engine reads broken UTF-8 too, but complains about it in the log.
static func _utf8(b: PackedByteArray) -> bool:
	var i := 0
	while i < b.size():
		var c := b[i]; var n := 0 if c < 0x80 else (1 if c >= 0xC2 and c < 0xE0 else (2 if c >= 0xE0 and c < 0xF0 else (3 if c >= 0xF0 and c < 0xF5 else -1)))
		if n < 0 or i + n >= b.size() or c == 0: return false
		var u := c if n == 0 else c & (0x3F >> n)
		for k in n: var m := b[i + k + 1]; u = u << 6 | (m & 0x3F); if m & 0xC0 != 0x80: return false
		if u < [0, 0x80, 0x800, 0x10000][n] or u >= 0xD800 and u < 0xE000 or u > 0x10FFFF: return false
		i += n + 1
	return true
## known: it was sound when it was packed and nobody had it since. Looking again would take longer than all the rest.
static func unpack(b: PackedByteArray, known := false) -> Array:
	var none := [{}, 0]; if b.size() > Data.TABLET.raw: return none
	var f := Reader.new(); f.b = b; var name := f.word(false); var size := Vector2i(f.byte(), f.byte()); var types := f.table(); var words := [""] + f.table(); var n := f.byte() | f.byte() << 8
	if f.lost or n < 1 or n > Data.TABLET.pieces or f.i + n * _ROW != b.size(): return none
	var rows := []
	for i in n:
		var r := f.take(_ROW); if r[0] >= types.size() or r[4] >= words.size() or r[5] >= words.size(): return none
		var type: String = types[r[0]]; var t: int = (r[3] >> 2) + 1; var has := _tiered(type, t)   # bits that are no tier stay in the turn, and `sound` drops the row
		rows.append(_row([type, r[1], r[2], r[3] & 3 if has else r[3], words[r[4]], words[r[5]]], t if has else 1))
	return [{name = name, size = size, rows = rows}, 0] if known else sound({name = name, size = size, rows = rows})

static func to_text(t: Dictionary) -> String:
	var b := pack(t).compress(FileAccess.COMPRESSION_DEFLATE); var c := crc(b); b.resize(b.size() + 4); b.encode_u32(b.size() - 4, c); return HEAD + _base(b)
static func _base(b: PackedByteArray) -> String: return Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")
## As `sound`. Each step only sees what the one before let through, and none gets to work long, whatever the text claims.
static func from_text(s: String) -> Array:
	var none := [{}, 0]; if s.length() > Data.TABLET.text * 2: return none   # chats break lines, but nothing doubles it
	for c in [" ", "\n", "\r", "\t"]: s = s.replace(c, "")
	if s.length() > Data.TABLET.text or not s.begins_with(HEAD): return none
	var body := s.substr(HEAD.length()); if body.length() % 4 == 1 or _fit.search(body) == null: return none
	var b := Marshalls.base64_to_raw(body.replace("-", "+").replace("_", "/") + "=".repeat(-body.length() & 3)); if b.size() < 5 or _base(b) != body: return none
	var sum := b.decode_u32(b.size() - 4); b.resize(b.size() - 4); if crc(b) != sum: return none
	b = b.decompress(Data.TABLET.raw, FileAccess.COMPRESSION_DEFLATE); return unpack(b) if b else none
static func crc(b: PackedByteArray) -> int:
	var c := 0xFFFFFFFF; for v in b: c = _crcs[(c ^ v) & 255] ^ (c >> 8)
	return c ^ 0xFFFFFFFF
static func _crc_table() -> PackedInt64Array:
	var r := PackedInt64Array()
	for i in 256:
		var c := i; for k in 8: c = 0xEDB88320 ^ (c >> 1) if c & 1 else c >> 1
		r.append(c)
	return r
