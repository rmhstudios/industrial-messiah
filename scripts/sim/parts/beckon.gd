extends Part
## Somebody points at something, and everybody sees where. Only ids, kinds and a place travel: what it is called, every machine works out.

const B := Data.BECKON
enum { PLACE, BUILDING, THING, FRIEND, BEAST }
const PAST := 80.0   ## metres more than one sees: the camera stands behind its pilgrim, and the host's word on them is a moment old
var marks := {}      ## peer -> {what, id, pos, until}, one each
var _said := {}      ## peer -> when they pointed

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "beckon": return false
	if p.dead > 0.0 or s.seats.in_belly(p) or not _sane(p, a): return true
	var l: Array = _said.get_or_add(p.peer, []); while l and s.time - l[0] >= B.per * 0.9: l.pop_front()   # packets bunch up on a bad line
	if l.size() >= B.most: return true
	l.append(s.time); marks[p.peer] = {what = a[0], id = a[1], pos = a[2], until = s.time + B.life}
	s.emit.call("beckon", [p.peer, a[0], a[1], a[2]], -p.peer)
	return true
func _sane(p: Sim.P, a: Array) -> bool:
	if a.size() != 3 or not a[0] is int or not a[1] is int or not a[2] is Vector3: return false
	var at: Vector3 = a[2]; if not at.is_finite() or absf(at.y) > 1000.0 or Vector2(at.x, at.z).distance_to(p.p2()) > B.reach + PAST: return false
	match a[0]:
		PLACE: return true
		BUILDING: return s.fac.all.has(a[1])
		THING: return s.ents.has(a[1])
		FRIEND: return a[1] != p.peer and s.players.has(a[1])
		BEAST: return a[1] >= 0 and a[1] < Beasts.KINDS.size()
	return false
func tick(_dt: float) -> void:
	for q: int in marks.keys():
		var m: Dictionary = marks[q]
		if s.time >= m.until or m.what == THING and not s.ents.has(m.id) or m.what == BUILDING and not s.fac.all.has(m.id) or m.what == FRIEND and not s.players.has(m.id): marks.erase(q)
func left(p: Sim.P) -> void: marks.erase(p.peer); _said.erase(p.peer)
