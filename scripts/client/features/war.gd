extends Feature
## War with the houses, as this machine knows it: which are at war with the crew, when a declared war begins, and who stands together against you.
## The rules are in scripts/sim/parts/war.gd, what is seen of it in the window of the great houses, see features/parley.gd. The seconds are counted down here.

const D := Data.WAR
const SURE := 3.0   ## seconds for which a war that you have just declared is believed before the host says so

var at: Array = []    ## houses at war with the crew
var soon := {}        ## house -> seconds until the war that was declared on it begins
var league: Array = []   ## [victim, seconds left, the others], [] : none
var _asked := {}      ## house -> seconds for which the host may still not know of it
var trial: Array = []    ## [house, seconds left] of the trial of arms that is agreed, [] : none
var _tried := 0.0        ## seconds for which the host may still not know of it

func declared(h: int) -> bool: return soon.has(h)
func fighting(h: int) -> bool: return h in at
func with(h: int) -> bool: return declared(h) or fighting(h)
## The houses that stand together against you, the one you wronged first.
func members() -> Array: return [league[0]] + league[2] if league else []
func declare(h: int) -> void:
	if with(h): return
	if w.feature("fealty").alone(): soon[h] = float(D.arm); _asked[h] = SURE; w.feature("fealty").oath.erase(h)   # else the crew votes first
	Net.send("war", [h])

## Alone a trial is agreed at once.
func agreed(h: int) -> void: trial = [h, Data.TRIAL.time]; _tried = SURE

## The host says whole seconds, rounded up: what is counted here stays as long as it fits with them.
static func _run(was: float, now: float) -> float: return was if was > 0.0 and was <= now and now - was < 1.5 else now
## The time of a trial comes in whole minutes.
static func _run_long(was: float, now: float) -> float: return was if was > 0.0 and was <= now and now - was < 60.0 else now
func state(d: Dictionary) -> void:
	at = d.get("at", []).duplicate()
	var l := {}
	for h: int in d.get("soon", {}): l[h] = _run(soon.get(h, 0.0), float(d.soon[h])); _asked.erase(h)
	for h: int in _asked: if not h in at and soon.has(h): l[h] = soon[h]
	soon = l
	var t: Array = d.get("trial", [])
	if t: _tried = 0.0; trial = [t[0], _run_long(trial[1] if trial and trial[0] == t[0] else 0.0, float(t[1]))]
	elif _tried <= 0.0: trial = []
	var q: Array = d.get("league", [])
	league = [q[0], _run(league[1] if league else 0.0, float(q[1])), q[2].duplicate()] if q else []
func step(dt: float) -> void:
	for h: int in soon: soon[h] = maxf(0.0, soon[h] - dt)
	for h: int in _asked.keys(): _asked[h] -= dt; if _asked[h] <= 0.0: _asked.erase(h)
	if league: league[1] = maxf(0.0, league[1] - dt)
	if trial: trial[1] = maxf(0.0, trial[1] - dt)
	_tried = maxf(0.0, _tried - dt)

## emit("war", [house, what, others]): declared, begun, treachery, over.
func on(m: String, d: Variant) -> bool:
	if m != "war": return false
	if d[1] == "over": soon.erase(d[0]); at.erase(d[0]); _asked.erase(d[0])
	w.feature("parley").on_war(d[0], d[1], d[2]); return true
