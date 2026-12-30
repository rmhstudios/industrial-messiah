extends RefCounted
## Stands in for Cloud: says at once what it would say, and keeps what the menu asked for.
signal changed
var busy := ""; var most := 4; var known := true; var up := true; var did := []; var fail := {}   ## up: somebody is signed in. fail: what it answers to, by the name of the question
var own := [r("The Long River", "same", 1798600000), r("First Expedition", "both", 1798500000), r("W".repeat(60), "down", 1798400000), r("Bethel", "up", 1798300000), r("Shiloh", "here", 1798200000), r("Kidron", "there", 1798100000)]
static func r(n: String, st: String, at: int) -> Dictionary: return {name = n, state = st, at = at, time = 51234.0, v = "0.5.7", id = n.md5_text(), device = "Windows"}
func on() -> bool: return up
func used() -> int: return 4 if up else 0
func state(n: String) -> String: return own.filter(func(q): return q.name == n)[0].state
func rows() -> Array: return own.duplicate(true) if up else own.filter(func(q): return q.state != "there").map(func(q): return q.merged({state = ""}, true))
func _say_(q: Array, a: Dictionary) -> Dictionary: did.append(q); return fail.get(q[0], a)
func fetch(s: Dictionary) -> Dictionary: return _say_(["fetch", s.name], {name = s.name})
func look() -> Dictionary: return {}
func other(n: String) -> Dictionary: return r(n, "", 1798550000)
func choose(n: String, ours: bool) -> Dictionary: return _say_(["choose", n, ours], {name = n})
func put(n: String) -> Dictionary: own.filter(func(q): return q.name == n)[0].state = "same"; return _say_(["put", n], {})
func take_off(s: Dictionary) -> Dictionary: own.filter(func(q): return q.name == s.name)[0].state = "here"; return _say_(["take_off", s.name], {name = s.name})
func versions(s: Dictionary) -> Array: did.append(["versions", s.name]); return range(15).map(func(i): return {id = s.id, name = s.name, rev = 15.0 - i, savedAt = "2026-12-%02dT10:00:00.000Z" % (28 - i), playedSeconds = 51234.0 - 3000 * i}) if s.state not in ["", "here"] else []
func earlier(s: Dictionary, v: Dictionary) -> Dictionary: return _say_(["earlier", s.name, int(v.rev)], {name = s.name, copy = "user://online/earlier.sav"})
