class_name Moving extends Part
## Buildings are picked up and set down elsewhere, one or many together, with all that is in them and set. All of them find room, or none is moved.
## It costs nothing, but a stream takes along what its tiles are worth: only every so many of them cost something, see `Data.tile_cost`.
## All hear `resettled`: [who asked, their request number, the pieces packed, how large that is]. Where nothing was moved only they do, and nothing is packed.

## For Pattern.check: what stands somewhere may stand elsewhere, whatever the crew has learnt.
class Everything:
	func has(_k: Variant) -> bool: return true
static var ALL := Everything.new()

static func may(b: Factory.B) -> bool: return b.type not in Data.TABLET_NOT and b.type not in Data.MOVE_NOT and not b.data.get("stays", false)
## The tiles they take, and what lies on them as a pattern, a row for each in the same order.
static func box(l: Array) -> Rect2i:
	var a := Vector2i.MAX; var z := Vector2i.MIN
	for b: Factory.B in l: a = a.min(b.pos)
	for b: Factory.B in l: z = z.max(b.pos + (Vector2i.ONE * b.size if Pattern.layer(b.type) != 2 else Vector2i(b.rot, 1 - b.rot)))   # a wall stands on an edge
	return Rect2i(a, (z - a).max(Vector2i.ONE))
static func pattern(l: Array) -> Dictionary: var r := box(l); return {name = "", size = r.size, rows = l.map(func(b): return [b.type, b.pos.x - r.position.x, b.pos.y - r.position.y, b.rot, "", b.filter])}
## Where each of them comes to stand with their corner there: [tile, turn, filter]. way: see Pattern.way.
static func places(l: Array, corner: Vector2i, way: int) -> Array: return Pattern.way(pattern(l), way).rows.map(func(r): return [corner + Vector2i(r[1], r[2]), r[3], r[5]])
## The rows of a pattern in the order in which they are set down, each with its number among those that were picked up as the seventh.
static func ordered(rows: Array) -> Array: return Pattern.order(range(rows.size()).map(func(i): return (rows[i] as Array).slice(0, 6) + [i]))
## Why these cannot be picked up, or "".
static func why(fac: Factory, l: Array) -> String:
	if fac.shell.is_empty(): return ""
	fac.part_with(l); var no := "Something still stands on it" if l.any(func(b): return b.kind == "shell" and b.def.layer == 0 and Undo.held(fac, b) != "") else "A roof rests on it" if fac.falling() else ""
	fac.rejoin(); return no
## [l, to] in the order in which they are set down, or [] where one of them has no room.
static func fit(fac: Factory, l: Array, to: Array) -> Array:
	var rows := ordered(range(l.size()).map(func(i): return [l[i].type, to[i][0].x, to[i][0].y, to[i][1], "", ""])); var states := PackedByteArray()
	fac.part_with(l); Pattern.check(fac, ALL, rows, Vector2i.ZERO, states, 0, rows.size()); fac.rejoin()
	return [] if states.count(Pattern.FREE) < rows.size() else [rows.map(func(r): return l[r[6]]), rows.map(func(r): return to[r[6]])]
## What the stores give for it, below zero: get. back: `Sim.economy.back`, what taking down gives of a price.
static func owed(l: Array, to: Array, covenant: String, back: Callable) -> Dictionary:
	var r := {}
	for i in l.size():
		var b: Factory.B = l[i]; if Data.BUILDINGS[b.type].get("per", 1) < 2 or b.tier > 1 or Factory.given(b): continue
		var c := Data.cost_in(b.type, covenant); var a: Dictionary = back.call(Data.tile_cost(b.type, to[i][0], c, covenant)); var z: Dictionary = back.call(Data.tile_cost(b.type, b.pos, c, covenant))
		for k in a: r[k] = r.get(k, 0) + a[k]
		for k in z: r[k] = r.get(k, 0) - z[k]
	return r

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "move": return false
	var no := _ask(p, a) if p.dead <= 0.0 and not s.parts.games.plays(p) and p.seat != Sim.WALKS else ""
	if no != "yes":
		if no: s.toast(no, "bad", p.peer)
		s.emit.call("resettled", [p.peer, p.seq, PackedByteArray(), 0], p.peer)
	return true
func _ask(p: Sim.P, a: Array) -> String:
	if a.size() != 3 or not (a[0] is Array or a[0] is PackedInt32Array) or not a[1] is Vector2i or not a[2] is int or a[2] < 0 or a[2] >= Pattern.WAYS: return ""
	var ids := Array(a[0]); if ids.is_empty() or ids.size() > Data.CLEAR.pieces: return ""
	var l := []; var seen := {}; var far := Undo.REACH + Undo.SLACK + (20.0 if s.trust else 0.0)
	for bid in ids:
		var b: Factory.B = s.fac.all.get(bid) if bid is int else null; if b == null or seen.has(bid) or not may(b): return "It is gone" if b == null else ""
		if b.center().distance_to(p.p2()) > far: return "Too far away"
		seen[bid] = true; l.append(b)
	var to := places(l, a[1], a[2]); if to.any(func(q): return (Vector2(q[0]) * Data.TILE).distance_to(p.p2()) > Data.TABLET.reach + 2.0 * Data.CLEAR.side): return "Too far away"
	return go(p, l, to, true)
## "yes", or why not. deed: they can take it back.
func go(p: Sim.P, l: Array, to: Array, deed: bool) -> String:
	var no := why(s.fac, l); if no: return no
	var q := fit(s.fac, l, to); if q.is_empty(): return "It does not fit there"
	l = q[0]; to = q[1]; var due := {} if s.parts.dev.gratis() else owed(l, to, s.covenant, s.economy.back); var from := l.map(func(b): return [b.pos, b.rot, b.filter]); var flat := PackedInt32Array(); var words := {}
	s.fac.move(l, to); var pay := {}; var get_ := {}
	for k in due: if due[k] > 0: pay[k] = mini(due[k], s.storage.get(k, 0))
	for k in due: if due[k] < 0: get_[k] = -due[k]
	s.economy.pay(pay); s.economy.refund(get_); var where := {}
	for i in l.size():
		var b: Factory.B = l[i]; flat.append_array([b.id, b.pos.x, b.pos.y, b.rot]); if b.filter != from[i][2]: words[b.id] = b.filter
		s.repair.clear_ruin(b.type, b.pos, b.rot); where[b.id] = [from[i][0], b.pos]
	s.parts.undo.shifted(where); if deed: s.parts.undo.moved(p, l, from)
	s.parts.farm.recount(); s.parts.land.forget_balms(); s.construction.recount()
	var raw := var_to_bytes([flat, words]); s.emit.call("resettled", [p.peer, p.seq, raw.compress(FileAccess.COMPRESSION_DEFLATE), raw.size()], 0); return "yes"
## What was packed: [[id, tile, turn, filter or null], ...].
static func read(bytes: PackedByteArray, size: int) -> Array:
	var d: Variant = bytes_to_var(bytes.decompress(mini(size, 1 << 20), FileAccess.COMPRESSION_DEFLATE)) if size > 0 else null; if not d is Array or d.size() != 2 or not d[0] is PackedInt32Array or not d[1] is Dictionary: return []
	return range(d[0].size() / 4).map(func(i): return [d[0][i * 4], Vector2i(d[0][i * 4 + 1], d[0][i * 4 + 2]), d[0][i * 4 + 3], d[1].get(d[0][i * 4])])
