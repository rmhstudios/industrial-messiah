extends Part
## Tablets that are laid as a plan. Nothing is paid until a piece goes up: whenever the stores have what the next one costs, it is built, wherever everybody
## is. What comes earlier keeps its goods: a later piece only takes what no earlier one still waits for. All plans together put up Data.PLAN.pace pieces a
## second by themselves. Others may put up more with `next`, `where` and `put`.

const CORNER := 1024               ## tiles: no plan lies farther out
var list: Array = []               ## {id, name, by, at: corner, size, rows as in Pattern, left: which of them still have to go up, in this order, had: how many there were, first: what kind goes up before the others or "", hold, wait: row -> when it is asked again, floors: tile -> true, on which a floor is still to come}
var next_id := 1

# ---------------------------------------------------------------- what the crew asks
## A tablet was laid as a plan, and all of it has been asked. j: the job of the part `tablets`.
func begin(j: Dictionary) -> void:
	var missing := PackedInt32Array(); for i in j.plan.size(): if j.states[i] == Pattern.FREE: missing.append(i)
	if list.size() >= Data.PLAN.list: s.toast("%d plans are being built. Give one up first" % list.size(), "bad", j.peer); s.parts.tablets.refuse(s.players.get(j.peer), j.what); return
	var q := _add({name = j.title, by = j.name, at = j.what[1], size = j.size, rows = j.plan, left = missing, had = missing.size()})
	s.emit.call("plan", _full(q), 0); s.emit.call("tablet_planned", [j.what[0], j.what.slice(1), q.id, j.plan.size() - missing.size() - j.states.count(Pattern.SAME)], j.peer)
func _add(q: Dictionary) -> Dictionary:
	q.merge({id = next_id, first = "", hold = false, wait = {}, floors = {}}); next_id += 1; list.append(q); _sort(q)
	for i in q.left: if Pattern.layer(q.rows[i][0]) == 0: q.floors[Vector2i(q.rows[i][1], q.rows[i][2])] = true
	return q
func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act.begins_with("plan_"): return false
	var q := find(a[0]) if a and a[0] is int else {}; if q.is_empty() or p.dead > 0.0: _tell(p.peer); return true
	match act:
		"plan_up": var i := list.find(q); if i > 0: list.remove_at(i); list.insert(i - 1, q)
		"plan_hold": if a.size() > 1 and a[1] is bool: q.hold = a[1]
		"plan_first": if a.size() > 1 and a[1] is String and (a[1] == "" or a[1] in kinds(q)): q.first = a[1]; _sort(q)
		"plan_drop": list.erase(q); s.toast("%s gave up the plan %s" % [p.name, _said(q)], "info")
	_tell(); return true
func find(job: int) -> Dictionary:
	for q in list: if q.id == job: return q
	return {}
static func _said(q: Dictionary) -> String: return q.name.replace("{", "(").replace("}", ")")
## What can be chosen to go first: the groups of the build menu that still have a piece to come. Rooms are not among them, for they always do.
static func kinds(q: Dictionary) -> Array:
	var r := []; for i in q.left: var t: String = q.rows[i][0]; if Pattern.layer(t) < 0 and not Data.BUILDINGS[t].cat in r: r.append(Data.BUILDINGS[t].cat)
	return r
## Floors, walls and roofs, then what was chosen, then the rest, each as it lies in the rows.
static func _sort(q: Dictionary) -> void: q.left = sorted(q.rows, q.left, q.first)
static func sorted(rows: Array, open: PackedInt32Array, first: String) -> PackedInt32Array:
	var parts := [[], [], []]; var l := Array(open); l.sort()
	for i in l: var t: String = rows[i][0]; parts[0 if Pattern.layer(t) >= 0 else 1 if Data.BUILDINGS[t].cat == first else 2].append(i)
	return PackedInt32Array(parts[0] + parts[1] + parts[2])

# ---------------------------------------------------------------- building
func second() -> void:
	for n in Data.PLAN.pace: var k := next(Vector2.ZERO, INF); if k.is_empty() or put(k[0], k[1]) == null: return
## The first piece that can be paid for and can stand, with its middle within `reach` metres of `at`: [plan, row], or [] for none. skip: such pairs, for which
## somebody is on the way already. They keep their goods.
func next(at: Vector2, reach: float, skip := {}) -> Array:
	var stock := s.economy.stocks(); var free: bool = s.parts.dev.gratis(); var prices := {}; var poor := {}; var asks: int = Data.PLAN.look; var told := false; var out := []
	for q: Dictionary in list.duplicate():
		if q.hold: continue
		for i: int in q.left:
			if q.wait.get(i, -INF) > s.time: continue
			asks -= 1; if asks < 0: break
			var r: Array = q.rows[i]; var type: String = r[0]; var tk: int = Pattern.learnt(type, r[6], s.techs) if r.size() > 6 else 1; var kind := "%s %d" % [type, tk]; if not prices.has(kind): prices[kind] = s.parts.tablets.price(type, tk)
			var c: Dictionary = prices[kind]
			if not free and not poor.has(kind): for x in c: if stock.get(x, 0) < c[x]: poor[kind] = true; break
			if poor.has(kind) or skip.has([q.id, i]) or reach < INF and where(q.id, i).distance_to(at) > reach:
				for x in c: stock[x] = stock.get(x, 0) - c[x]
			elif not _waits_for_floor(q, r):
				match _state(q, r):
					Pattern.FREE: out = [q.id, i]
					Pattern.SAME: told = true; _gone(q, i)
					_: asks -= 8; told = told or not q.wait.has(i); q.wait[i] = s.time + Data.PLAN.again
			if out: break
		if out or asks < 0: break
	if told: _tell(); _finish()
	return out
func _waits_for_floor(q: Dictionary, r: Array) -> bool:
	if q.floors.is_empty() or Pattern.layer(r[0]) >= 0: return false
	var n: int = Data.BUILDINGS[r[0]].size; return range(n * n).any(func(j): return q.floors.has(Vector2i(r[1] + j % n, r[2] + j / n)))
func _state(q: Dictionary, r: Array) -> int:
	var at: Vector2i = q.at + Vector2i(r[1], r[2]); var o := s.fac.at(at) if r[0] in Tiers.ROADS else null
	if o and o.type in Tiers.ROADS and o.rot == r[3]: return Pattern.SAME   # a stream that was raised since
	return Pattern.state_of(s.fac, s.techs, r[0], at, r[3])
## The middle of a piece, INF once it is no longer to be built.
func where(job: int, i: int) -> Vector2:
	var q := find(job); if q.is_empty() or i < 0 or not q.left.has(i): return Vector2.INF
	var r: Array = q.rows[i]; return (Vector2(q.at + Vector2i(r[1], r[2])) + Vector2.ONE * (int(Data.BUILDINGS[r[0]].size) * 0.5)) * Data.TILE
## Pays for this piece and puts it up. null: not now, or not any more.
func put(job: int, i: int) -> Factory.B:
	var q := find(job); if q.is_empty() or q.hold or not q.left.has(i): return null
	var r: Array = q.rows[i]; var tier := Pattern.learnt(r[0], Pattern.tier(r), s.techs); var c: Dictionary = s.parts.tablets.price(r[0], tier)
	if not s.economy.can_afford(c) or _waits_for_floor(q, r) or _state(q, r) != Pattern.FREE: return null
	s.economy.pay(c); var b: Factory.B = s.parts.tablets.stand([r[0], q.at + Vector2i(r[1], r[2]), r[3], r[4], r[5], tier]); s.repair.clear_ruin(b.type, b.pos, b.rot)
	# the list is a row of `Rows.Built`
	s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, b.recipe, b.filter], 0); if tier > 1: s.parts.trowel.tell_raised([[b.id, tier]])
	s.construction.built(b); _gone(q, i); s.emit.call("plan_did", [q.id, i], 0); _finish(); return b
func _gone(q: Dictionary, i: int) -> void:
	q.left.remove_at(q.left.find(i)); q.wait.erase(i); if Pattern.layer(q.rows[i][0]) == 0: q.floors.erase(Vector2i(q.rows[i][1], q.rows[i][2]))
func _finish() -> void:
	var done := list.filter(func(q): return q.left.is_empty()); if done.is_empty(): return
	for q in done:
		list.erase(q); s.toast("%s is finished" % _said(q), "good"); var of := {}; for r in q.rows: of[r[0]] = of.get(r[0], 0) + 1
		s.happen("built", q.by, [_dearest(q), q.had, of])
	_tell()
func _dearest(q: Dictionary) -> String:
	var best := ""; var most := -1.0
	for r in q.rows: var v := 0.0; var c: Dictionary = Data.BUILDINGS[r[0]].cost; for k in c: v += c[k] * Data.ITEMS[k].value; if v > most: most = v; best = r[0]
	return best

# ---------------------------------------------------------------- told
## [id, name, by, corner, packed rows and their size, what is left, how many there were, first, hold, which of them have no room]
func _full(q: Dictionary) -> Array:
	var raw := Pattern.pack(q); return [q.id, q.name, q.by, q.at, raw.compress(FileAccess.COMPRESSION_DEFLATE), raw.size(), q.left, q.had, q.first, q.hold, _shut(q)]
func _shut(q: Dictionary) -> PackedInt32Array: return PackedInt32Array(q.wait.keys().filter(func(i): return Pattern.layer(q.rows[i][0]) != 1))   # a roof only waits for its wall
## All plans in their order: [id, what is left, first, hold, which have no room]. One that is missing is done or given up.
func _tell(peer := 0) -> void: s.emit.call("plans", list.map(func(q): return [q.id, q.left, q.first, q.hold, _shut(q)]), peer)
func hello(_p: Sim.P) -> Dictionary: return {plans = list.map(_full)} if list else {}

## What it builds counts for whoever laid it.
func renamed(from: String, to: String, shared: bool) -> void:
	if not shared: for q: Dictionary in list: if q.by == from: q.by = to

# ---------------------------------------------------------------- saved, with only what is still to come
func keep() -> Dictionary:
	if list.is_empty(): return {}
	return {list = list.map(func(q):
		var l := Array(q.left); l.sort(); var rows := l.map(func(i): return q.rows[i])
		return {name = q.name, by = q.by, at = q.at, had = q.had, first = q.first, hold = q.hold, body = Pattern.pack({name = q.name, size = q.size, rows = rows}).compress(FileAccess.COMPRESSION_DEFLATE)})}
func take(d: Dictionary) -> void:
	list = []
	for o in d.list if d.get("list") is Array else []:
		if list.size() >= Data.PLAN.list or not o is Dictionary or not o.get("body") is PackedByteArray or not o.get("at") is Vector2i or maxi(absi(o.at.x), absi(o.at.y)) > CORNER: continue
		var t: Dictionary = Pattern.unpack(o.body.decompress(Data.TABLET.raw, FileAccess.COMPRESSION_DEFLATE))[0]; if t.is_empty(): continue
		var n: int = t.rows.size(); var q := _add({name = t.name, by = Pattern.clean(o.by) if o.get("by") is String and o.by != "" else "", at = o.at, size = t.size, rows = t.rows, left = PackedInt32Array(range(n)), had = clampi(o.had, n, Data.TABLET.pieces) if o.get("had") is int else n})
		q.hold = o.get("hold") is bool and o.hold; if o.get("first") is String and o.first in kinds(q): q.first = o.first; _sort(q)
