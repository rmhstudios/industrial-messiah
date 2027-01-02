class_name Away extends Part
## What happened in the garden while somebody was not in it, so that they are told when they come back. Counts out of `heard` and nothing else, one record
## for each who is gone: no copy of the world and no log that grows. Numbers are `Data.AWAY`, what is seen is in scripts/client/features/away.gd.

const C := Data.AWAY
const DEEDS := {built = "built", felled = "felled", worm_slain = "slain", research = "found", called = "raised", sold = "sold", fell = "fell"}   ## what happened -> what it counts for, under a name
var books := {}    ## `Sim.roster.folk_key` -> record of somebody who is not here
var _new := {}     ## folk_key -> [when they came, the record that was theirs until then]. Gone again within `C.sat`, and it goes on as if they had not been
var _due := {}     ## peer -> the record they are told with `hello`

func _blank() -> Dictionary: return {since = s.time, days = s.day(), rank = s.level, techs = [], built = {}, lost = {}, raids = [0, 0], giants = [], by = {}}
## Somebody came and went. Their record: what was theirs until a moment ago, or a fresh one.
func _record(k: String) -> Dictionary:
	var q: Array = _new.get(k, []); return q[1] if q and s.time - q[0] < C.sat else _blank()
func left(p: Sim.P) -> void:
	_due.erase(p.peer)
	if p.id == "": return
	books[p.id] = _record(p.id); _new.erase(p.id); _trim(books)
func joined(p: Sim.P) -> void:
	_due.erase(p.peer)
	if not books.has(p.id): return
	var r: Dictionary = books[p.id]; books.erase(p.id); _new[p.id] = [s.time, r]
	if s.time - r.since >= C.least and _something(r): var told := r.duplicate(true); told.merge({time = s.time - r.since, days = maxi(0, s.day() - r.days), to = s.level}, true); _due[p.peer] = told
func _something(r: Dictionary) -> bool: return r.rank != s.level or r.raids[0] + r.raids[1] > 0 or ["techs", "built", "lost", "giants", "by"].any(func(k): return not r[k].is_empty())
func hello(p: Sim.P) -> Dictionary: return {page = _due[p.peer]} if _due.has(p.peer) else {}

## Belts and walls are each one kind of news, whatever they are made of. "": nothing anybody would tell of.
static func kind(type: Variant) -> String:
	if not type is String or not Data.BUILDINGS.has(type): return ""
	var k: String = Data.BUILDINGS[type].kind; return "belt1" if k == "belt" else "wall" if k == "wall" else type
static func _bump(d: Dictionary, k: String, n: float) -> void: if k != "" and (d.has(k) or d.size() < C.kinds): d[k] = mini(int(d.get(k, 0)) + int(n), C.n)
## data: [type, how many, {type: how many}], the last two where many were built in one go. The type is the dearest of them then.
func heard(what: String, who: String, data: Array) -> void:
	if books.is_empty(): return
	var placed := what in ["built", "removed", "lost"]; var type := kind(data[0]) if placed and data else ""; var n := float(data[1]) if what in ["built", "removed"] and data.size() > 1 else 1.0
	var all: Dictionary = data[2] if data.size() > 2 else data[0] if what == "undone" else {data[0]: n} if placed and data else {}
	for k: String in books:
		var r: Dictionary = books[k]
		match what:
			"built": for t in all: _bump(r.built, kind(t), all[t])
			"removed", "undone":   # not new ones after all
				for t in all: var k_ := kind(t); if r.built.has(k_): r.built[k_] -= int(all[t]); if r.built[k_] <= 0: r.built.erase(k_)
			"lost": _bump(r.lost, type, 1.0)
			"research": if r.techs.size() < C.techs and data and not data[0] in r.techs: r.techs.append(data[0])
			"raid_won": r.raids[0] += 1
			"raid_lost": r.raids[1] += 1
			"giant_lost": if r.giants.size() < C.giants and data: r.giants.append(data[0])
		if not DEEDS.has(what) or who == "" or who == s.folk.get(k, ["", ""])[1]: continue
		if not r.by.has(who): if r.by.size() >= C.by: continue
		var d: Dictionary = r.by.get_or_add(who, {}); var deed: String = DEEDS[what]; var much := n if what == "built" else float(data[0]) if what == "sold" else 1.0
		d[deed] = minf(d.get(deed, 0.0) + much, C.n)

## The longest gone fall out.
func _trim(l: Dictionary) -> void:
	while l.size() > C.people:
		var old: String = l.keys()[0]; for k in l: if l[k].since < l[old].since: old = k
		l.erase(old)
## Whoever is here when it is saved may not be when it is opened and played on: for them it begins now.
func keep() -> Dictionary:
	var l := books.duplicate(true)
	for p: Sim.P in s.players.values(): if p.id != "": l[p.id] = _record(p.id).duplicate(true)
	_trim(l); return {books = l} if l else {}
## Out of a save that anybody may have written.
func take(d: Dictionary) -> void:
	books = {}; _new = {}; _due = {}
	if not d.get("books") is Dictionary: return
	for k in d.books: if s.folk.has(k) and d.books[k] is Dictionary: books[k] = _clean(d.books[k]); if books.size() > C.people: _trim(books)
func _clean(x: Dictionary) -> Dictionary:
	var r := _blank(); var int_ := func(v: Variant, most: int, other := 0) -> int: return int(Passing.num(v, 0.0, most, other))
	r.since = Passing.num(x.get("since"), 0.0, s.time, s.time); r.days = int_.call(x.get("days"), s.day(), s.day()); r.rank = int_.call(x.get("rank"), Data.PROPHECIES.size() - 1, s.level)
	if x.get("techs") is Array: for t in x.techs.slice(0, C.techs): if t is String and Data.TECHS.has(t) and not t in r.techs: r.techs.append(t)
	for key in ["built", "lost"]: if x.get(key) is Dictionary: for t in x[key]: if (t is String or t is StringName) and kind(String(t)) == String(t): var n: int = int_.call(x[key][t], C.n); if n > 0 and r[key].size() < C.kinds: r[key][String(t)] = n
	if x.get("raids") is Array and x.raids.size() == 2: r.raids = [int_.call(x.raids[0], C.n), int_.call(x.raids[1], C.n)]
	if x.get("giants") is Array: for g in x.giants.slice(0, C.giants): if g is String and Data.GIANTS.has(g): r.giants.append(g)
	if x.get("by") is Dictionary:
		for who in x.by:
			if not who is String or not x.by[who] is Dictionary or r.by.size() >= C.by: continue
			var name: String = who.strip_escapes().left(24); var of := {}
			for deed in DEEDS.values(): var n := Passing.num(x.by[who].get(deed), 0.0, C.n, 0.0); if n > 0.0: of[deed] = n
			if name != "" and of: r.by[name] = of
	return r
