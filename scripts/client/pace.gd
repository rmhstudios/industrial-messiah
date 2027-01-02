class_name Pace extends RefCounted
## Can frame generation keep the beat of the screen? Each picture stands for one beat. When the next drawn one takes longer than the n of them, the made
## ones rush by and the screen then stands still, which is worse than no frame generation. Only arithmetic: `Between` measures. See docs/rendering/frames.md.

const LOOK := 2000.0      ## ms of drawn pictures that one judgement is made of
const HITCH := 250.0      ## a single longer cycle is loading or a dragged window, and says nothing. Several in a row are a slow machine
const WAIT := 20000.0; const LONGEST := 600000.0   ## ms of rest before another try, twice as long with each rest

var resting := false
var seen := 0.0; var world := 0.0   ## ms: average cycle and graphics time of the world in the last stretch that was judged. 0: unknown
var _sum := 0.0; var _k := 0; var _took := 0.0; var _told := 0; var _bad := 0; var _rests := 0; var _late := false

func reset(at_rest := false) -> void: resting = at_rest; _rests = int(at_rest); pause()
## Drops what is being looked at, for a time that must not count. A rest and how long it lasts stay.
func pause() -> void: _bad = 0; _clear()
func wait() -> float: return minf(WAIT * pow(2.0, maxi(_rests - 1, 0)), LONGEST)
func _clear() -> void: _sum = 0.0; _k = 0; _took = 0.0; _told = 0
## Once for each drawn picture. ms: since the one before. n: pictures wanted for each. beat: ms between two that are shown. capped: the frame rate
## limit sets the beat, then nothing queues up and a slow world does not show in the cycle. Returns 0: nothing, 1: rest now, 2: try again.
func feed(ms: float, n: int, beat: float, world_ms: float, capped: bool) -> int:
	var once := ms > HITCH and not _late; _late = ms > HITCH; if n < 2 or once: return 0
	_sum += ms; _k += 1
	if world_ms > 0.0: _took += world_ms; _told += 1
	if _sum < (wait() if resting else LOOK): return 0
	seen = _sum / _k; world = _took / _told if _told else 0.0; _clear()
	if resting:
		if seen >= 0.8 * n * beat or capped and world >= beat: return 0
		resting = false; return 2
	_bad = _bad + 1 if seen > (n + 0.5) * beat or capped and world > 1.2 * beat else 0
	if _bad < 2: return 0
	resting = true; _rests += 1; _bad = 0; return 1
