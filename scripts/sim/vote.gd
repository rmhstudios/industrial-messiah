class_name Vote extends RefCounted
## One question to several people. Knows them by peer, and by the names it was given for the telling afterwards.

var question := ""; var options: Array = []; var voters: Array = []; var names := {}   ## names: peer -> name
var firm := -1                     ## the option that stays said when whoever said it goes, -1: none does
var left := 0.0; var silent := -1; var said := {}   ## silent: the option that counts for whoever says nothing, -1: they do not count. said: peer -> option
var _void := []; var _closed := false

static func open(question_: String, options_: Array, voters_: Array, seconds: float, silent_ := -1, firm_ := -1) -> Vote:
	var v := Vote.new(); v.question = question_; v.options = options_.duplicate(); v.voters = voters_.duplicate(); v.left = seconds; v.silent = silent_; v.firm = firm_; return v
## Saying something else later replaces what was said.
func cast(peer: int, i: int) -> bool:
	if _closed or not peer in voters or i < 0 or i >= options.size() or i in _void: return false
	said[peer] = i; return true
func leave(peer: int) -> void:
	if firm >= 0 and said.get(peer, -1) == firm: return
	voters.erase(peer); said.erase(peer)
## This one can no longer win. Whoever spoke for it has said nothing so far and may speak again.
func void_option(i: int) -> void:
	if not i in _void: _void.append(i)
	for p in voters: if said.get(p, -1) == i: said.erase(p)
## True once, when it closes: the time is up or nobody is left to wait for.
func tick(dt: float) -> bool:
	if _closed: return false
	left -= dt; _closed = left <= 0.0 or said.size() >= voters.size(); return _closed
## The option with the most voices. -1: a tie for the most, or no voice at all.
func result() -> int:
	var n := {}; for q in who(): if q[1] >= 0 and not q[1] in _void: n[q[1]] = n.get(q[1], 0) + 1
	if n.is_empty(): return -1
	var most: int = n.values().max(); return n.find_key(most) if n.values().count(most) == 1 else -1
func who() -> Array: return voters.map(func(p): return [names.get(p, ""), said.get(p, silent)])
