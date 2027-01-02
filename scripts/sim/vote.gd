class_name Vote extends RefCounted
## One question to several people. Knows them by peer, and by the names it was given for the telling afterwards.

var question := ""; var options: Array = []; var voters: Array = []; var names := {}   ## names: peer -> name
var firm := -1                     ## the option that stays said when whoever said it goes, -1: none does
var left := 0.0; var silent := -1; var said := {}   ## silent: the option that counts for whoever says nothing, -1: they do not count. said: peer -> option
var first := -1; var take := Callable(); var settled := 0   ## first: the option that is chosen as soon as one says it. take.call(peer) is asked before that and does what it costs, false: it cannot be. settled: who said it
var void_vote := []; var _closed := false; var _over := false

static func open(question_: String, options_: Array, voters_: Array, seconds: float, silent_ := -1, firm_ := -1) -> Vote:
	var v := Vote.new(); v.question = question_; v.options = options_.duplicate(); v.voters = voters_.duplicate(); v.left = seconds; v.silent = silent_; v.firm = firm_; return v
## Saying something else later replaces what was said.
func cast(peer: int, i: int) -> bool:
	if _closed or not peer in voters or i < 0 or i >= options.size() or i in void_vote: return false
	if i == first and take.is_valid() and not take.call(peer): return false
	said[peer] = i; if i == first: settled = peer; _closed = true
	return true
func leave(peer: int) -> void:
	if _closed: return
	if firm >= 0 and said.get(peer, -1) == firm: return
	voters.erase(peer); said.erase(peer)
## This one can no longer win. Whoever spoke for it has said nothing so far and may speak again.
func void_option(i: int) -> void:
	if not i in void_vote: void_vote.append(i)
	for p in voters: if said.get(p, -1) == i: said.erase(p)
## The same for as long as it cannot be, and it may win again afterwards.
func bar(i: int, on: bool) -> void:
	if on: void_option(i)
	else: void_vote.erase(i)
## True once, when it closes: the time is up or nobody is left to wait for.
func tick(dt: float) -> bool:
	if _over: return false
	left -= dt; _over = _closed or left <= 0.0 or said.size() >= voters.size(); _closed = _over; return _over
## The option with the most voices. -1: a tie for the most, or no voice at all.
func result() -> int:
	if settled: return first
	var n := {}; for q in who(): if q[1] >= 0 and not q[1] in void_vote: n[q[1]] = n.get(q[1], 0) + 1
	if n.is_empty(): return -1
	var most: int = n.values().max(); return n.find_key(most) if n.values().count(most) == 1 else -1
func who() -> Array: return voters.map(func(p): return [names.get(p, ""), said.get(p, silent)])
