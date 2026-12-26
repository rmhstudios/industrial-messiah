class_name Votes extends Part
## Puts questions to the crew, one at a time. Other parts `ask`, everybody hears `vote` and `vote_end`. Nothing is saved: whoever asked,
## asks again.

var _line := []                    ## [key, Vote, done], the open one first
var _open := false                 ## the first of them has been asked
var _still := 0.0                  ## seconds in which the last result is read, before the next is asked

## False: this very question is open or waiting. `done.call(result, vote)` comes once, unless it is dropped. `silent`: see Vote.
func ask(key: String, question: String, options: Array, voters: Array, seconds: float, done: Callable, silent := -1) -> bool:
	if options.size() < 2 or options.size() > 9 or _line.any(func(q): return q[0] == key): return false
	var v := Vote.open(question, options, voters, seconds, silent); for p in voters: if s.players.has(p): v.names[p] = s.players[p].name
	_line.append([key, v, done]); _next(); return true
## Takes a question back, and nobody hears a result.
func drop(key: String) -> void:
	for i in _line.size():
		if _line[i][0] != key: continue
		_line.remove_at(i); if i == 0 and _open: _open = false; s.emit.call("vote_end", [key, -2, []], 0); _next()
		return
## The question with this key, open or waiting, or null.
func of(key: String) -> Vote:
	for q in _line: if q[0] == key: return q[1]
	return null
func now() -> Vote: return _line[0][1] if _open else null
func _next() -> void:
	if _open or _still > 0.0 or _line.is_empty(): return
	_open = true; var v: Vote = _line[0][1]; for p: Sim.P in s.players.values(): s.emit.call("vote", [_line[0][0], v.question, v.options, v.left, p.peer in v.voters], p.peer)

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "vote": return false
	if _open and a.size() == 2 and a[0] is String and a[1] is int and a[0] == _line[0][0]: now().cast(p.peer, a[1])
	return true
func left(p: Sim.P) -> void: for q in _line: q[1].leave(p.peer)
## What `done` asks for stands behind those who wait already.
func tick(dt: float) -> void:
	if _still > 0.0: _still -= dt; _next()
	if not _open or not now().tick(dt): return
	var q: Array = _line.pop_front(); var v: Vote = q[1]; _open = false; _still = Data.VOTE_SHOWN; s.emit.call("vote_end", [q[0], v.result(), v.who()], 0); q[2].call(v.result(), v)
