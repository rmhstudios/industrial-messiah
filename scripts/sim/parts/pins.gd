class_name Pins extends Part
## Places somebody has marked on the map, with a name and a sign: for the crew or for themselves alone. The host keeps all of them and tells everybody those they
## may see. Not the goal of the crew, that is `Sim.pin`. What is seen of them is in scripts/client/features/pins.gd, the numbers are `Data.PINS`.

const C := Data.PINS
const EDGE := 1024.0               ## metres from the middle to the rim of the map
var all := {}                      ## id -> {at, name, sign, own, by, who}. by: whose it is, see `key`, never told to anybody. who: their name
var next := 1

## Who somebody is when they come back. A machine that has not said who it is goes by the name, as beds do.
static func key(p: Sim.P) -> String: return p.id if p.id != "" else "=" + p.name
static func seen(q: Dictionary, p: Sim.P) -> bool: return not q.own or q.by == key(p)
## What somebody may see: [id, where, name, sign, own, name of who set it, is it theirs].
## In the order of `Rows.Pin`.
func rows(p: Sim.P) -> Array: return all.keys().filter(func(i): return seen(all[i], p)).map(func(i): var q: Dictionary = all[i]; return [i, q.at, q.name, q.sign, q.own, q.who, q.by == key(p)])
func hello(p: Sim.P) -> Dictionary: return {rows = rows(p)} if all else {}
func _tell(p: Sim.P) -> void: s.emit.call("pins", [rows(p), p.seq], p.peer)

func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["pin_put", "pin_drop"]: return false
	var crew := false
	if act == "pin_put" and a.size() == 5 and a[0] is int and a[1] is Vector2 and a[2] is String and a[3] is String and a[4] is bool: crew = _put(p, a[0], a[1], a[2], a[3], a[4])
	elif act == "pin_drop" and a.size() == 1 and a[0] is int and all.has(a[0]) and seen(all[a[0]], p): crew = not all[a[0]].own; all.erase(a[0])
	for q: Sim.P in s.players.values(): if crew or q == p: _tell(q)   # whoever asked hears of it in any case, for their machine has already shown what they wanted
	return true
## True: the others have to hear of it.
func _put(p: Sim.P, id_: int, at: Vector2, name: String, symbol: String, own: bool) -> bool:
	if not _place(at) or not symbol in C.signs: return false
	var was: Dictionary = all.get(id_, {}); if id_ != 0 and (was.is_empty() or not seen(was, p)): return false
	if own and was and was.by != key(p): return false   # what another set for all is not taken away from them
	if was.is_empty() or was.own != own:
		var n := all.values().filter(func(q): return q.own == own and (not own or q.by == key(p))).size()
		if n >= (C.own if own else C.most): s.toast("You have %d pins of your own already" % n if own else "The crew has %d pins already" % n, "bad", p.peer); return false
	if was.is_empty(): was = {by = key(p), who = p.name}; id_ = next; next += 1; all[id_] = was
	var crew: bool = not own or not was.get("own", true); was.at = at; was.name = Beasts.clean(name).left(C.letters).strip_edges(); was.sign = symbol; was.own = own; return crew
static func _place(at: Vector2) -> bool: return at.is_finite() and maxf(absf(at.x), absf(at.y)) <= EDGE

func keep() -> Dictionary: return {next = next, all = all.keys().map(func(i): var q: Dictionary = all[i]; return [i, q.at, q.name, q.sign, q.own, q.by, q.who])} if all else {}
func take(d: Dictionary) -> void:
	all = {}; next = 1; if not d.get("all") is Array: return
	for q in d.all.slice(0, C.most + C.own * SimRoster.FOLK):
		if not q is Array or q.size() != 7 or not q[0] is int or q[0] < 1 or not q[1] is Vector2 or not _place(q[1]) or not q[2] is String or not q[3] in C.signs or not q[4] is bool or not q[5] is String or not q[6] is String: continue
		all[q[0]] = {at = q[1], name = Beasts.clean(q[2]).left(C.letters).strip_edges(), sign = q[3], own = q[4], by = q[5], who = q[6].left(24)}; next = maxi(next, q[0] + 1)
	if d.get("next") is int: next = maxi(next, d.next)
