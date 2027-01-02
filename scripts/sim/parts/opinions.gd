class_name Opinions extends Part
## Why each house thinks of the crew what it does: a list of reasons that fade. `Sim.rep` stays the one number everybody reads, and the reasons of a house add up
## to it: `Wrath.move` notes what it changes, and whatever else was written to it stands as how you stood before. How long a reason lasts is in Data.OPINIONS.

const O := Data.OPINIONS
const SMALL := 0.05                  ## a reason under this is none
var why := [{}, {}, {}, {}]          ## of each house: key of Wrath.WHY -> [what is left of it, seconds until it is gone]
var still := false                    ## for tests that count in plain numbers: nothing fades

## A deed changed what that house thinks by so much. `Sim.rep` says it already.
func note(house: int, key: String, change: float) -> void: _mend(house, s.rep[house] - change); _add(house, key, change)
## All that was is forgotten, and this is the one reason for how it stands now.
func only(house: int, key: String) -> void: why[house].clear(); _add(house, key, s.rep[house])
## The reasons add up to `to`, or what is missing is how you stood before.
func _mend(house: int, to: float) -> void:
	var x: float = to; for q: Array in why[house].values(): x -= q[0]
	if absf(x) > 1e-6: _add(house, "before", x)
## The same reason once more: they count as one, which fades from the start. A wrong is forgotten as fast as his temper lets him.
func _add(house: int, key: String, n: float) -> void:
	var l: Dictionary = why[house]; if l.has(key): n += l[key][0]
	if absf(n) >= SMALL:
		var t: float = O.last.get(key, O.last.default); l[key] = [n, t / s.parts.leaders.weigh(house, "heal") if n < 0.0 else t]; return
	l.erase(key)   # what is left of it goes to the weightiest, so that the sum stays
	if l: var most: Array = l.values().reduce(func(a, b): return a if absf(a[0]) >= absf(b[0]) else b); most[0] += n
	elif absf(s.rep[house]) < SMALL: s.rep[house] = 0.0

## Every reason loses its share. One that would push past what `Wrath.clamped` allows waits.
func second() -> void:
	var w: Wrath = s.parts.wrath
	for h in 4:
		_mend(h, s.rep[h]); var was: float = s.rep[h]; if still: continue
		for key: String in why[h].keys():
			var q: Array = why[h][key]; var step: float = q[0] if q[1] <= 1.0 or absf(q[0] - q[0] / q[1]) < SMALL else q[0] / q[1]
			var to: float = s.rep[h] - step; var may := w.clamped(h, to)
			if to < s.rep[h] and may > to or to > s.rep[h] and may < to: continue
			s.rep[h] = to; q[0] -= step; q[1] -= 1.0; if q[0] == 0.0: why[h].erase(key)
		if why[h].is_empty() and absf(s.rep[h]) < SMALL: s.rep[h] = 0.0
		var k := Wrath.bond(s.rep[h]); var up: bool = s.rep[h] > was
		if k != Wrath.bond(was): s.toast("%s is now %s: %s" % [Data.HOUSES[h].name, Wrath.CALLED.get(k, k), Wrath.WHY["heal" if up else "fade"]], "good" if up else "bad")
		if up and s.rep[h] >= Data.BONDS.levels.neutral and s.parts.has("war"): s.parts.war.ease(h)   # a war that is forgotten is over

## why: of each house [[key of Wrath.WHY, points, minutes until it is gone], ...], the weightiest first, eight at most.
func state() -> Dictionary:
	var l := why.map(_told); return {} if l.all(func(x): return x.is_empty()) else {why = l}
static func _told(l: Dictionary) -> Array:
	var keys := l.keys().filter(func(k): return roundi(l[k][0]) != 0); keys.sort_custom(func(a, b): return absf(l[a][0]) > absf(l[b][0]))
	return keys.slice(0, 8).map(func(k): return [k, roundi(l[k][0]), ceili(l[k][1] / 60.0)])
func keep() -> Dictionary: return {} if why.all(func(l): return l.is_empty()) else {why = why.duplicate(true)}
func take(d: Dictionary) -> void:
	why = [{}, {}, {}, {}]; var x = d.get("why")
	for h in 4:
		if x is Array and h < x.size() and x[h] is Dictionary:
			for k in x[h]:
				var q = x[h][k]; if not (k is String and Wrath.WHY.has(k) and q is Array and q.size() == 2): continue
				var n: float = Wrath._num(q[0], -200.0, 200.0, 0.0); var t: float = Wrath._num(q[1], 0.0, 1e6, 0.0); if absf(n) >= SMALL and t > 0.0: why[h][k] = [n, t]
		_mend(h, s.rep[h])
