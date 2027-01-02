class_name Votes extends Part
## Puts questions to the crew, one at a time. Other parts `ask`, everybody hears `vote`, `vote_left` when
## an answer or a voter falls away meanwhile, and `vote_end`. Nothing is saved: whoever asked,
## asks again.

var _line := []                    ## [key, Vote, done], the open one first
var _shown := []                   ## of the open one: which options are on the plate, in its order. What was void before is not, and all numbers sent are places on it
var _news := []                    ## of the open one: [void options, voters] as everybody knows them
var _open := false                 ## the first of them has been asked
var _still := 0.0                  ## seconds in which the last result is read, before the next is asked

## False: this very question is open or waiting. `done.call(result, vote)` comes once, unless it is dropped. The rest: see Vote.
func ask(key: String, question: String, options: Array, voters: Array, seconds: float, done: Callable, silent := -1, firm := -1, first := -1, take_ := Callable()) -> bool:
	if options.size() < 2 or options.size() > 9 or _line.any(func(q): return q[0] == key): return false
	var v := Vote.open(question, options, voters, seconds, silent, firm); v.first = first; v.take = take_; for p in voters: if s.players.has(p): v.names[p] = s.players[p].name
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
	_open = true; var v: Vote = _line[0][1]; _shown = range(v.options.size()).filter(func(i): return not i in v.void_vote); _news = _state(v); var said := _shown.map(func(i): return v.options[i]); for p: Sim.P in s.players.values(): s.emit.call("vote", [_line[0][0], v.question, said, v.left, p.peer in v.voters], p.peer)
static func _state(v: Vote) -> Array: return [v.void_vote.duplicate(), v.voters.duplicate()]
## No plate offers what the host would not count.
func _tell() -> void:
	var v := now(); var q := _state(v); if q == _news: return
	_news = q; var gone := range(_shown.size()).filter(func(i): return _shown[i] in v.void_vote); for p: Sim.P in s.players.values(): s.emit.call("vote_left", [_line[0][0], gone, p.peer in v.voters], p.peer)

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "vote": return false
	if _open and a.size() == 2 and a[0] is String and a[1] is int and a[0] == _line[0][0] and a[1] >= 0 and a[1] < _shown.size(): now().cast(p.peer, _shown[a[1]])
	return true
func left(p: Sim.P) -> void: for q in _line: q[1].leave(p.peer)
## What `done` asks for stands behind those who wait already.
func tick(dt: float) -> void:
	if _still > 0.0: _still -= dt; _next()
	if not _open: return
	if not now().tick(dt): _tell(); return
	var q: Array = _line.pop_front(); var v: Vote = q[1]; _open = false; _still = Data.VOTE_SHOWN; s.emit.call("vote_end", [q[0], _shown.find(v.result()), v.who().map(func(w): return [w[0], _shown.find(w[1])])], 0); q[2].call(v.result(), v)
