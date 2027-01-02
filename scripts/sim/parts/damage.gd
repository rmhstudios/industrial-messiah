extends Part
## What lies in rubble, `Sim.ruins`, told to everybody whenever it changes, and after a raid what it broke. Raising it again is `Sim.repair.raise_ruin`.

const EVERY := 0.5                 ## seconds between two words about it at least
const LOOK := 64                   ## a second so many are looked at, whether something else stands in their place
var _told := {}                    ## [type, tile, rot] -> its row, as everybody knows it
var _seen := [-1, -1]; var _t := 0.0; var _i := 0
var lost := {}                     ## type -> how many of it this raid has broken
var _bill := {}                    ## and what it costs to raise them again

func tick(dt: float) -> void:
	_t -= dt; if _t > 0.0 or _seen == [s.wrecked, s.ruins.size()]: return
	_t = EVERY; _seen = [s.wrecked, s.ruins.size()]; var now := {}; for r in s.ruins: now[[r[0], r[1], r[2]]] = r
	var gone := _told.keys().filter(func(k): return not now.has(k)); var new := now.keys().filter(func(k): return _told.get(k) != now[k]).map(func(k): return now[k]); _told = now
	if gone or new: s.emit.call("ruins", _pack([new, gone]), 0)
## As [bytes, their size]: after a bad raid these are hundreds of rows. The size is another machine's word, and that much room is made at once.
const MOST := 1 << 22
static func _pack(x: Array) -> Array: var raw := var_to_bytes(x); return [raw.compress(FileAccess.COMPRESSION_DEFLATE), raw.size()]
static func opened(d: Array) -> Array:
	var none := [[], []]; if d.size() != 2 or not d[0] is PackedByteArray or not d[1] is int or d[1] < 1 or d[1] > MOST: return none
	var x: Variant = bytes_to_var((d[0] as PackedByteArray).decompress(d[1], FileAccess.COMPRESSION_DEFLATE)); return x if x is Array and x.size() == 2 and x[0] is Array and x[1] is Array else none
## All that they have been told of. What comes after it follows with the next word.
func hello(_p: Sim.P) -> Dictionary: return {ruins = _pack([_told.values(), []])} if _told else {}
## Rubble in whose place something else stands by now is forgotten, as when it is mended.
func second() -> void:
	for n in mini(LOOK, s.ruins.size()):
		_i = (_i + 1) % s.ruins.size(); var r: Array = s.ruins[_i]; if not _built_over(r): continue
		s.repair.clear_ruin(r[0], r[1], r[2]); if s.ruins.is_empty(): return
func _built_over(r: Array) -> bool:
	if Data.BUILDINGS[r[0]].kind == "shell": return s.fac.shell.has(Factory.key(r[0], r[1], r[2]))
	var n: int = Data.BUILDINGS[r[0]].size
	@warning_ignore("integer_division")
	for j in n * n: var o := s.fac.at(r[1] + Vector2i(j % n, j / n)); if o and not (r[0] == "beacon" and o.type == "track"): return true
	return false

func heard(what: String, _who: String, data: Array) -> void:
	match what:
		"raid": lost = {}; _bill = {}
		"lost":
			if s.raid.is_empty(): return
			lost[data[0]] = lost.get(data[0], 0) + 1
			if s.ruins and s.ruins[-1][0] == data[0]: var c := SimRepair.mend_cost(s.ruins[-1], s.covenant, s.economy.kept()); for k in c: _bill[k] = _bill.get(k, 0) + c[k]
		"raid_won", "raid_lost":
			if lost: s.emit.call("damage", [lost, _bill], 0)
			lost = {}; _bill = {}

# ---------------------------------------------------------------- saved: a raid goes on when its world is opened again
func keep() -> Dictionary: return {lost = lost.duplicate(), bill = _bill.duplicate()} if lost else {}
func take(d: Dictionary) -> void: lost = _counts(d.get("lost"), Data.BUILDINGS); _bill = _counts(d.get("bill"), Data.ITEMS)
static func _counts(d: Variant, known: Dictionary) -> Dictionary:
	var r := {}; if d is Dictionary: for k in d: if (k is String or k is StringName) and known.has(k) and (d[k] is int or d[k] is float) and d[k] > 0: r[String(k)] = d[k]
	return r
