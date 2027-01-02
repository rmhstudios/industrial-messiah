class_name Sabbath extends Part
## Every seventh day the crew is asked whether it rests. Then whatever works by itself stands still, and serpents, raids, contracts
## and curses with it: their clocks go on afterwards where they stood. Whoever rests to the end has faster machines until the next one.

const C := Data.SABBATH; const KEY := "sabbath"; const WORK := "work_on"
const STILL := ["streams", "harvesters", "digging", "serpents", "serpent_ears", "raids", "contracts", "wane"]   ## in Data.MODS
var phase := ""                    ## "ask": the question is open or waits for its turn, "rest", or neither
var time_left := 0.0               ## seconds of rest
var asked := 0                     ## the last day that had its answer, silence included
var till := 0                      ## the seventh day on which the blessing ends, 0: there is none
var on_end: Array = []             ## Callables. A rest is over, however it ended

func mod(key: String) -> float:
	if phase == "rest" and key in STILL: return 0.0
	return C.bless if key == "machines" and blessed() else 1.0
## What it costs and what it gives: nobody has been asked it before. A number stays with its unit.
static func question() -> String: return "The seventh day. Let the machines rest %d\u00a0minutes, and run %d%% faster for a week?" % [roundi(C.rest / 60.0), faster()]
static func work_on() -> String: return "Work on, and lose the %d%% blessing?" % faster()
static func faster() -> int: return roundi((C.bless - 1.0) * 100.0)   ## percent
func blessed() -> bool: return till > 0 and (s.day() < till or s.day() == till and s.clock < C.clock)
## The next one that may still be kept.
@warning_ignore("integer_division")
func next_day() -> int: var d := s.day(); return d if d % C.every == 0 and asked != d and s.clock < C.till else (d / C.every + 1) * C.every

# ---------------------------------------------------------------- the question
func second() -> void:
	if till > 0 and not blessed(): till = 0; s.mods_changed()
	if phase != "" or s.day() % C.every != 0 or asked == s.day() or s.clock < C.clock or s.clock >= C.till or not s.raid.is_empty() or s.parts.wrath.fighting() or s.parts.plagues.now or s.players.is_empty() or s.ending(): return   # what is under way ends first
	if _ask(KEY, question(), _answered): phase = "ask"
func _ask(key: String, prompt: String, done: Callable, silent := -1) -> bool: return s.parts.votes.ask(key, prompt, ["Yes", "No"], s.players.keys(), C.ask, done, silent)
func _answered(i: int, _v: Vote) -> void:
	phase = ""; asked = s.day(); if i == 0: begin()
func request(_p: Sim.P, act: String, _a: Array) -> bool:
	if act == "work_on" and phase == "rest" and time_left > C.late: _ask(WORK, work_on(), _worked, 1)   # silence is No: one alone does not take the blessing from all
	return act == "work_on"
func _worked(i: int, _v: Vote) -> void: if i == 0 and phase == "rest": finish(false)
## Nobody is left to answer: that is no answer, and whoever comes next is asked anew.
func left(p: Sim.P) -> void:
	for key in [KEY, WORK]: var v: Vote = s.parts.votes.of(key); if v and v.voters.all(func(q): return q == p.peer): take_back(key)
## Nobody is asked while they fight. When the raid is over the question comes again. In a world that ends it does not.
func heard(what: String, _who: String, _data: Array) -> void: if what in ["raid", "flood"] and phase == "ask": take_back(KEY)
func take_back(key: String) -> void:
	s.parts.votes.drop(key); if key == KEY: phase = ""

# ---------------------------------------------------------------- the rest
func begin() -> void: phase = "rest"; time_left = C.rest; asked = s.day(); s.mods_changed()
func tick(dt: float) -> void:
	if phase == "rest": time_left -= dt; if time_left < 0.001: finish(true)
## The blessing counts from the day they began, for a rest may last past midnight.
func finish(whole: bool) -> void:
	phase = ""; time_left = 0.0; take_back(WORK); if whole: till = asked + C.every
	s.mods_changed(); for f: Callable in on_end: f.call()
	if whole: s.happen("rested")

# ---------------------------------------------------------------- told and kept
func state() -> Dictionary:
	if phase == "rest": return {rest = time_left}
	return {days = maxi(1, till - s.day())} if blessed() else {}
## An open question is not kept, it is put again.
func keep() -> Dictionary: return {phase = "rest" if phase == "rest" else "", left = time_left, asked = asked, till = till} if phase == "rest" or asked or till else {}
func take(d: Dictionary) -> void:
	var t: float = d.left if d.get("left") is float or d.get("left") is int else 0.0; time_left = clampf(t, 0.0, C.rest) if is_finite(t) and d.get("phase") is String and d.phase == "rest" else 0.0; phase = "rest" if time_left > 0.0 else ""
	asked = d.asked if d.get("asked") is int and d.asked > 0 and d.asked <= s.day() else 0; till = d.till if d.get("till") is int and d.till > 0 and d.till <= s.day() + C.every else 0; s.mods_changed()
