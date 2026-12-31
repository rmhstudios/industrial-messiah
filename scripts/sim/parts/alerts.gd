extends Part
## Marks that the crew sets on its goods: one below which it wants to hear that a good runs low, one from which on it wants to hear that there is enough.
## Each is told once when it is crossed, and again only after the stores have clearly gone back over it.

var marks := {}                    ## item -> [low, high], -1 for none
var _side := {}                    ## item -> -1: told that it is low, 1: told that it is full

func request(_p: Sim.P, act: String, a: Array) -> bool:
	if act != "alert": return false
	if a.size() == 3 and a[0] is String and Data.ITEMS.has(a[0]) and a[1] is int and a[2] is int and _mark(a[0], a[1], a[2]): pass
	s.emit.call("alerts", marks, 0); return true
func _mark(k: String, low: int, high: int) -> bool:
	low = -1 if low < 1 else mini(low, 1 << 40); high = -1 if high < 1 else mini(high, 1 << 40); if low > 0 and high > 0 and low >= high: return false
	marks.erase(k); _side.erase(k); if low < 0 and high < 0: return true
	marks[k] = [low, high]; _side[k] = _now(k); return true   # whoever sets one sees how it stands
## Where the stores are: -1 below the low mark, 1 at the high one. Full stores are full, however high the mark.
func _now(k: String) -> int:
	var n: float = s.storage.get(k, 0); var m: Array = marks[k]
	return -1 if m[0] > 0 and n < m[0] else 1 if m[1] > 0 and n >= minf(m[1], floorf(s.hub_cap())) else 0
func second() -> void:
	for k: String in marks:
		var now := _now(k); var was: int = _side.get(k, 0); if now == was: continue
		if now == 0:
			var n: float = s.storage.get(k, 0); var gap: float = Data.ALERT.gap
			if was < 0 and n >= marks[k][0] * (1.0 + gap) or was > 0 and n < minf(marks[k][1], floorf(s.hub_cap())) * (1.0 - gap): _side[k] = 0
			continue
		_side[k] = now; s.toast("%s: only %s left" % [Data.ITEMS[k].name, Data.fmt(s.storage.get(k, 0))] if now < 0 else "%s: %s in the stores" % [Data.ITEMS[k].name, Data.fmt(s.storage.get(k, 0))], "bad" if now < 0 else "good")

func hello(_p: Sim.P) -> Dictionary: return {marks = marks} if marks else {}
func keep() -> Dictionary: return {marks = marks.duplicate(true), side = _side.duplicate()} if marks else {}
func take(d: Dictionary) -> void:
	marks = {}; _side = {}; var m: Variant = d.get("marks"); if not m is Dictionary: return
	for k in m:
		if k is String and Data.ITEMS.has(k) and m[k] is Array and m[k].size() == 2 and m[k][0] is int and m[k][1] is int and _mark(k, m[k][0], m[k][1]):
			var q: Variant = d.side.get(k) if d.get("side") is Dictionary else null; if marks.has(k) and q is int: _side[k] = clampi(q, -1, 1)
