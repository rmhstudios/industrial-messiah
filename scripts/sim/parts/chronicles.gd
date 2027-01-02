class_name Chronicles extends Part
## Remembers who did what and says at dusk what was worth it. A day of the chronicle runs from dusk to dusk. What it says hangs on the
## seed of the world, the day and what happened, and never on Sim.rng: no raid falls otherwise because somebody listened.

var days := []                     ## [day, lines], newest last
var told := {}                     ## key -> day it was last told
var met := []                      ## names of everyone who ever came
var now := 0                       ## the day it is writing at. 0: it has not begun
var _log := {}                     ## [key, who] -> {key, who, data, n, sum, t}, in the order they first happened
var _house := []                   ## [house] of the last raid
var _horn := []                    ## [time, who] of the last horn
var _cuts := []                    ## [time, who, machines at work then] of streams taken away lately

## After dusk the next day has begun.
func today() -> int: return s.day() + int(s.clock >= Data.CHRONICLE.dusk)
func _dice(day: int, key: String) -> RandomNumberGenerator: var r := RandomNumberGenerator.new(); r.seed = hash([s.seed, day, key]); return r

# ---------------------------------------------------------------- what happens
func joined(_p: Sim.P) -> void:
	if now == 0: now = today()
	_check()
func heard(what: String, who: String, data: Array) -> void:
	if not Verses.ROWS.has(what) or Verses.ROWS[what][0] == 0: return
	_turn()
	match what:
		"joined":
			if who in met: return
			met.append(who); if met.size() > Data.CHRONICLE.names: met.pop_front()   # on a server strangers come and go for months
		"raid": _house = data.duplicate()
		"raid_won", "raid_lost": data = _house
		"horn": _horn = [s.time, who]
		"eaten": if _horn and s.time - _horn[0] <= Data.CHRONICLE.horn: who = _horn[1]; what = "horn_eaten"; data = []; _log.erase(["horn", who])
		"removed": if Data.BUILDINGS.get(data[0], {}).get("kind", "") in ["belt", "splitter", "sorter"]: _cuts.append([s.time, who, s.views.active_ids().size()])
	_count(what, who, data)
	if what in Verses.GREAT: s.emit.call("page", [what, Verses.say(what, who, data, 1, today(), _dice(today(), what)), today()], 0)
func _count(key: String, who: String, data: Array) -> void:
	var k := [key, who]; if not _log.has(k) and _log.size() >= Data.CHRONICLE.rows: _drop()
	if not _log.has(k): _log[k] = {key = key, who = who, data = [], n = 0, sum = 0.0, t = s.time}
	var e: Dictionary = _log[k]; e.n += 1; e.data = data.duplicate(); if key == "sold": e.sum += data[0]
## Makes room for one more. Who came goes first, for everybody does that.
func _drop() -> void:
	for k in _log: if k[0] == "joined": _log.erase(k); return
	_log.erase(_log.keys()[0])
## The machines stood still soon after a stream was gone: the last who took one away has done it.
func second() -> void:
	if _cuts.is_empty() or s.resting(): return   # then all stand still, whoever took what away
	_cuts = _cuts.filter(func(c): return s.time - c[0] <= Data.CHRONICLE.cut); var n := s.views.active_ids().size()
	for i in range(_cuts.size() - 1, -1, -1):
		var c: Array = _cuts[i]; if c[2] < 4 or n * 2 > c[2]: continue
		_cuts = []; _log.erase(["removed", c[1]]); _count("starved", c[1], []); return

# ---------------------------------------------------------------- dusk
## Also when the clock jumped over it. Set back, it lives that day once more.
func tick(_dt: float) -> void: _check(); _turn()
## Also before anything new is written: others may speak in the tick that crosses dusk, and the old day comes first.
func _turn() -> void:
	var t := today(); if t > now and now > 0: _dusk()
	now = t
func _dusk() -> void:
	var best := {}; var i := 0
	for e: Dictionary in _log.values():
		if absi(now - told.get(e.key, -99)) < Data.CHRONICLE.again: continue
		var score: float = Verses.ROWS[e.key][0] * (1.5 if e.who != "" else 1.0) * (1.0 + 0.1 * mini(e.n - 1, 10)); i += 1
		if not best.has(e.key) or score > best[e.key][0]: best[e.key] = [score, e.t, i, e]
	var had := _lines(now).size(); var l := best.values(); l.sort_custom(func(a, b): return [-a[0], a[1], a[2]] < [-b[0], b[1], b[2]])
	l = l.slice(0, mini(Data.CHRONICLE.lines, Data.CHRONICLE.most - had)); l.sort_custom(func(a, b): return [a[1], a[2]] < [b[1], b[2]])
	var said: Array = l.map(func(q): var e: Dictionary = q[3]; told[e.key] = now; return Verses.say(e.key, e.who, [e.sum] if e.key == "sold" else e.data, e.n, now, _dice(now, e.key)))
	if said.is_empty() and had == 0: said = [Verses.nothing(now)]
	_log.clear(); if said: _read(now, said)
## Says something at once and keeps it with the day. When that is full, its first line goes.
func tell(key: String, who: String, data: Array) -> void: _turn(); _read(today(), [Verses.say(key, who, data, 1, today(), _dice(today(), key))])
func _lines(day: int) -> Array: var i := _at(day); return days[i][1] if i < days.size() and days[i][0] == day else []
## Where this day stands or belongs. Not always at the end: a clock can be set back.
func _at(day: int) -> int:
	var i := days.size(); while i > 0 and days[i - 1][0] >= day: i -= 1
	return i
func _read(day: int, new: Array) -> void:
	var l := (_lines(day) + new).slice(-Data.CHRONICLE.most); var i := _at(day)
	if i < days.size() and days[i][0] == day: days[i] = [day, l]
	else: days.insert(i, [day, l])
	if days.size() > Data.CHRONICLE.days: days = days.slice(-Data.CHRONICLE.days)
	s.emit.call("chronicle", [day, l.duplicate(), l.size() - new.size()], 0)

# ---------------------------------------------------------------- names of beasts that are none any more
var _old := false                  ## a save that may still say them
func _check() -> void: if _old: _old = false; beast_renamed("", "")
## What a line of that day becomes, "" if it goes.
func _anew(t: String, day: int, was: String, name: String) -> String:
	if was != "" and Verses.speaks("named", t, was): return Verses.say("named", "", ["", name], 1, day, _dice(day, "named")) if name != "" else ""
	return t if not Verses.speaks("named", t, "") or s.parts.beasts.given.values().any(func(g): return Verses.speaks("named", t, g[0])) else ""
## The host has put the name of a beast right or taken it away: "". Then neither what waits for dusk nor the book says the old one, and the new
## one without whoever gave the first. A line about a name that no beast bears goes as well.
func beast_renamed(was: String, name: String) -> void:
	var given: Dictionary = s.parts.beasts.given
	for k in _log.keys():
		var e: Dictionary = _log[k]; if k[0] != "named" or e.data.size() != 2: continue
		var g: Array = given.get(e.data[0], [""]); if g[0] == e.data[1]: continue
		_log.erase(k); if g[0] != "": e.who = ""; e.data = [e.data[0], g[0]]; _log[["named", ""]] = e
	for d in days:
		var l: Array = d[1].map(func(t): return _anew(t, d[0], was, name)).filter(func(t): return t != "")
		if l == d[1]: continue
		d[1] = l if l else [Verses.nothing(d[0])]; s.emit.call("chronicle", [d[0], d[1].duplicate(), d[1].size()], 0)   # nothing of it is read aloud

# ---------------------------------------------------------------- told and kept
func hello(_p: Sim.P) -> Dictionary: return {days = days.duplicate(true)}
func keep() -> Dictionary:
	if days.is_empty() and told.is_empty() and met.is_empty() and _log.is_empty(): return {}
	return {days = days.duplicate(true), told = told.duplicate(), log = _log.values().duplicate(true), met = met.duplicate(), now = now}
func take(d: Dictionary) -> void:
	_old = true
	var list := func(k: String) -> Array: return d[k] if d.get(k) is Array else []
	days = []; for q in list.call("days"): if q is Array and q.size() == 2 and q[0] is int and (days.is_empty() or q[0] > days[-1][0]) and q[1] is Array and q[1].all(func(l): return l is String): days.append([q[0], q[1].slice(-Data.CHRONICLE.most)])
	days = days.slice(-Data.CHRONICLE.days); met = list.call("met").filter(func(n): return n is String).slice(-Data.CHRONICLE.names)
	told = {}; if d.get("told") is Dictionary: for k in d.told: if Verses.ROWS.has(k) and d.told[k] is int: told[k] = d.told[k]
	_log = {}; for e in list.call("log").slice(-Data.CHRONICLE.rows): if e is Dictionary and Verses.ROWS.has(e.get("key")) and e.get("who") is String and e.get("data") is Array and e.get("n") is int and e.get("sum") is float and e.get("t") is float: _log[[e.key, e.who]] = {key = e.key, who = e.who, data = e.data.duplicate(), n = e.n, sum = e.sum, t = e.t}
	now = d.now if d.get("now") is int else today()
