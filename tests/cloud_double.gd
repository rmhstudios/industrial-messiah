extends RefCounted
## Stands in for Cloud: says at once what it would say, and keeps what the menu asked for.
@warning_ignore("unused_signal")
signal changed
var busy := ""; var known := true; var up := true; var did := []; var fail := {}   ## up: somebody is signed in. fail: what it answers to, by the name of the question
var own := [r("The Long River", "same", 1798600000), r("First Expedition", "both", 1798500000), r("W".repeat(60), "down", 1798400000), r("Bethel", "up", 1798300000), r("Shiloh", "here", 1798200000), r("Kidron", "there", 1798100000)]
static func r(n: String, st: String, at: int) -> Dictionary: return {name = n, title = n, state = st, at = at, born = 1790000000 - at % 1000000, time = 51234.0, v = "0.5.7", id = n.md5_text(), device = "Windows", view = seen() if n not in ["Shiloh", "Kidron"] else PackedByteArray(), sum = {built = 2247, days = 12, rank = 5, planet = 1, won = 3, folk = 3, who = [["Adam", 51000.0, at, {built = 812.0, slain = 4.0, felled = 31.0, fell = 2.0, walked = 48211.0}], ["W".repeat(20), 9000.0, at - 90000, {walked = 830.0}], ["Seth", 40.0, at, {}]]} if n != "Shiloh" else {}}
func show(s: Dictionary) -> void: if not ["show", s.name] in shown: shown.append(["show", s.name])
var shown := []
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
func _find(s: Dictionary) -> Dictionary: return own.filter(func(q): return q.name == s.name)[0]
func rename(s: Dictionary, t: String) -> Dictionary:
	var a := _say_(["rename", s.name, t], {name = s.name}); if not a.has("error"): _find(s).title = t
	return a
func twice(s: Dictionary) -> Dictionary: return _say_(["twice", s.name], {name = s.name + " 2", title = s.title + " 2"})
func export(s: Dictionary, path: String) -> Dictionary: return _say_(["export", s.name, path], {name = s.name})
func bring_in(path: String) -> Dictionary: return _say_(["bring_in", path], {name = "Bethany", title = "Bethany"})
func remove(s: Dictionary) -> Dictionary:
	var a := _say_(["remove", s.name], {name = s.name}); if not a.has("error"): own.erase(_find(s))
	return a
func versions(s: Dictionary) -> Array: did.append(["versions", s.name]); return range(15).map(func(i): return {id = s.id, name = s.name, rev = 15.0 - i, savedAt = "2026-12-%02dT10:00:00.000Z" % (28 - i), playedSeconds = 51234.0 - 3000 * i}) if s.state not in ["", "here"] else []
func earlier(s: Dictionary, v: Dictionary) -> Dictionary: return _say_(["earlier", s.name, int(v.rev)], {name = s.name, copy = "user://online/earlier.sav"})

static var _seen := PackedByteArray()
static func seen() -> PackedByteArray:
	if _seen.is_empty():
		var i: Image = load("res://assets/ui/title.jpg").get_image(); if i.is_compressed(): i.decompress()
		_seen = Saves.small(i)
	return _seen
