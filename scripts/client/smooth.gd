class_name Smooth
extends Node
## How smoothly a game ran, as one line in the log when it is over and every ten minutes, for who reads the report of a player who says that it stutters:
##   21:14:07 GAME ran 600 s at 61 fps, the slowest 1 in 100 at 38, 3 pictures took over 50 ms
## Only pictures that somebody could see count: none behind a cover, or while the window is not in front.

const TELL := 600.0; const LATE := 50   ## seconds, ms
var took := PackedInt32Array()   ## how many pictures took that many half ms, the last one: that many or more
var _all := PackedInt32Array(); var _sum := 0.0; var _crew := 1; var _steps := {}; var _from := 0.0   ## of the whole session, for Tell. _steps: those of the guide, only on the machine that runs the garden, or one step of a crew would count once for each
var late := 0; var sum := 0.0; var _t := 0.0; var _last := 0
func _init() -> void: took.resize(401); _all.resize(401)
func _ready() -> void: if Net.sim: _steps = Net.sim.parts.tally.steps; _from = Net.sim.time
func _process(_d: float) -> void:
	var now := Time.get_ticks_usec(); var us := now - _last if _last > 0 else 0; _last = now
	if Net.hold or is_instance_valid(Loading.now) or not get_window().has_focus(): _last = 0; return
	if us > 0: count(us / 1000.0)
	_t += us / 1000000.0; if _t >= TELL: tell()
	var w := get_parent() as World; if w: _crew = maxi(_crew, w.st.get("players", []).size())
func count(ms: float) -> void: took[clampi(roundi(ms * 2.0), 0, 400)] += 1; sum += ms; late += int(ms > LATE)
func _exit_tree() -> void:
	tell(); var w := get_parent() as World; if w and _sum >= 60000.0 and Tell.on("statistics"): Tell.put("statistics", Tell.session(_sum / 1000.0, roundi(1000.0 * _count(_all) / _sum), slowest(_all), _crew, w.planet, _done()))
func _done() -> Dictionary:
	var d: Dictionary = _steps.duplicate(); for k in d.keys(): if d[k] < _from: d.erase(k)
	return d
func tell() -> void:
	var l := line(); if l != "": Note.info("GAME", l)
	for i in took.size(): _all[i] += took[i]
	_sum += sum; _t = 0.0; late = 0; sum = 0.0; took.fill(0)
## "" for too short a time to say anything.
func line() -> String:
	if sum < 20000.0: return ""
	return "ran %d s at %d fps, the slowest 1 in 100 at %d, %d pictures took over %d ms" % [int(sum / 1000.0), roundi(_count(took) * 1000.0 / sum), slowest(took), late, LATE]
static func _count(t: PackedInt32Array) -> int:
	var n := 0; for q in t: n += q
	return n
## The pictures a second of the slowest 1 in 100.
static func slowest(t: PackedInt32Array) -> int:
	var n := _count(t); var slow := t.size(); var k := 0; while k < n / 100.0: slow -= 1; k += t[slow]
	return roundi(2000.0 / maxi(slow, 1))
