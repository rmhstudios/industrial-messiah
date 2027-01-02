class_name Tasks extends Part
## Things to do, written in the players' own words, with a place on the map if it has one. Anybody may write one, change it, take it on, tick it off and
## remove it: the crew's goals are `Sim.goals` and another thing. The host keeps them and tells everybody all of them. What is seen is in
## scripts/client/features/tasks.gd, the numbers are `Data.TASKS`.

const C := Data.TASKS
const EDGE := 1024.0               ## metres from the middle to the rim of the map
var all := {}                      ## id -> {text, at (or null), by, on (rows [key, name]), done (0 or the world time), who}. A key is `Pins.key`, never told to anybody
var next := 1

## What somebody is told: [id, text, place or null, who wrote it, names of who is on it, are you on it, done at, done by].
## In the order of `Rows.Task`.
func rows(p: Sim.P) -> Array: var k := Pins.key(p); return all.keys().map(func(i): var q: Dictionary = all[i]; return [i, q.text, q.at, q.by, q.on.map(func(o): return o[1]), q.on.any(func(o): return o[0] == k), q.done, q.who])
func hello(p: Sim.P) -> Dictionary: return {rows = rows(p)} if all else {}
func _tell(p: Sim.P) -> void: s.emit.call("tasks", [rows(p), p.seq], p.peer)
## Whoever comes back under another name is still on what they took.
func joined(p: Sim.P) -> void:
	var changed := false
	for q: Dictionary in all.values(): for o: Array in q.on: if o[0] == Pins.key(p) and o[1] != p.name: o[1] = p.name; changed = true
	if changed: for q: Sim.P in s.players.values(): if q != p: _tell(q)

func request(p: Sim.P, act: String, a: Array) -> bool:
	if not act in ["task_put", "task_take", "task_done", "task_drop"]: return false
	var changed := false
	if act == "task_put": changed = a.size() == 3 and a[0] is int and a[1] is String and (a[2] == null or a[2] is Vector2 and _place(a[2])) and _put(p, a[0], a[1], a[2])
	elif act == "task_take": changed = a.size() == 2 and a[0] is int and a[1] is bool and _take_on(p, a[0], a[1])
	elif act == "task_done": changed = a.size() == 2 and a[0] is int and a[1] is bool and _done(p, a[0], a[1])
	elif a.size() == 1 and a[0] is int: changed = all.erase(a[0])
	for q: Sim.P in s.players.values(): if changed or q == p: _tell(q)   # whoever asked hears of it in any case, for their machine has already shown what they wanted
	return true
func _open() -> int: return all.values().filter(func(q): return q.done == 0.0).size()
func _full(p: Sim.P) -> bool:
	if _open() < C.most: return false
	s.toast("%d tasks are open already" % C.most, "bad", p.peer); return true
func _put(p: Sim.P, id_: int, text: String, at: Variant) -> bool:
	text = clean_text(text); if text == "": return false
	if id_ != 0:
		var was: Dictionary = all.get(id_, {}); if was.is_empty() or was.done > 0.0: return false
		was.text = text; was.at = at; return true
	if _full(p): return false
	all[next] = {text = text, at = at, by = p.name, on = [], done = 0.0, who = ""}; next += 1
	_news(p, "%s set a task: %s" % [p.name, text], at); return true
func _take_on(p: Sim.P, id_: int, on: bool) -> bool:
	var q: Dictionary = all.get(id_, {}); if q.is_empty() or q.done > 0.0: return false
	var k := Pins.key(p); var mine: Array = q.on.filter(func(o): return o[0] == k)
	if on == (mine.size() > 0) or on and q.on.size() >= SimRoster.FOLK: return false
	if on: q.on.append([k, p.name])
	else: q.on.erase(mine[0])
	return true
func _done(p: Sim.P, id_: int, on: bool) -> bool:
	var q: Dictionary = all.get(id_, {}); if q.is_empty() or on == (q.done > 0.0): return false
	if not on:
		if _full(p): return false
		q.done = 0.0; q.who = ""; return true
	q.done = maxf(s.time, 0.001); q.who = p.name; _trim(); _news(p, "%s has done: %s" % [p.name, q.text], q.at); return true
## The others hear of it.
func _news(p: Sim.P, t: String, at: Variant) -> void:
	for q: Sim.P in s.players.values(): if q != p: s.toast(t, "info", q.peer, at if at is Vector2 else Vector2.INF)
## Of the finished ones only the last few stay.
func _trim() -> void:
	var l := all.keys().filter(func(i): return all[i].done > 0.0); l.sort_custom(func(i, j): return all[i].done < all[j].done or all[i].done == all[j].done and i < j)
	for i in l.slice(0, maxi(0, l.size() - C.done)): all.erase(i)
static func clean_text(t: String) -> String: return Beasts.clean(t, C.letters)
static func _place(at: Vector2) -> bool: return at.is_finite() and maxf(absf(at.x), absf(at.y)) <= EDGE

func keep() -> Dictionary: return {next = next, all = all.keys().map(func(i): var q: Dictionary = all[i]; return [i, q.text, q.at, q.by, q.on, q.done, q.who])} if all else {}
func take(d: Dictionary) -> void:
	all = {}; next = 1; if not d.get("all") is Array: return
	var open := 0
	for q in d.all.slice(0, C.most + C.done):
		if not q is Array or q.size() != 7 or not q[0] is int or q[0] < 1 or all.has(q[0]) or not q[1] is String or not (q[2] == null or q[2] is Vector2 and _place(q[2])) or not q[3] is String or not q[4] is Array or not q[5] is float or not is_finite(q[5]) or q[5] < 0.0 or not q[6] is String: continue
		var text := clean_text(q[1]); if text == "" or q[5] == 0.0 and open >= C.most: continue
		var on := []; var keys := {}
		for o in q[4].slice(0, SimRoster.FOLK):
			if o is Array and o.size() == 2 and o[0] is String and o[1] is String and not keys.has(o[0].left(80)): keys[o[0].left(80)] = true; on.append([o[0].left(80), o[1].left(24)])
		if q[5] == 0.0: open += 1
		all[q[0]] = {text = text, at = q[2], by = q[3].left(24), on = on, done = q[5], who = q[6].left(24)}; next = maxi(next, q[0] + 1)
	_trim()
	if d.get("next") is int: next = maxi(next, d.next)
