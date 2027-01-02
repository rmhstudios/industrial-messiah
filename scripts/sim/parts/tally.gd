class_name Tally extends Part
## Counts what everybody has done in this world. Nothing hangs on it: it stands beside the world under Continue. How long somebody has played is `Sim.stays`.

const TOLD := {built = "built", fell = "fell", worm_slain = "slain", felled = "felled", parry = "parried", worm_ridden = "rides", research = "found", called = "raised"}   ## what happened -> what it counts for
const COUNTS := ["built", "fell", "slain", "felled", "parried", "rides", "found", "raised", "earned", "walked", "rode"]
const WHOLE := ["built", "days", "rank", "planet", "won", "guide"]; const MOST := 16; const STEP := 6.0   ## players in the summary, and metres in a tenth of a second. More is no way but a leap
var by := {}                       ## `Sim.roster.folk_key` -> {one of COUNTS: how much}
var steps := {}                    ## step of the guide -> `Sim.time` when it was first finished. A world from before this was counted lacks the early ones
var _was := {}                     ## peer -> where they were

func _add(k: String, what: String, n: float) -> void: if s.folk.has(k) and n > 0.0: var d: Dictionary = by.get_or_add(k, {}); d[what] = d.get(what, 0.0) + n
## Things are told by the name somebody has here. Whoever ordered them may be gone by now.
func _key(who: String) -> String:
	for p: Sim.P in s.players.values(): if p.name == who: return p.id
	for k in s.folk: if s.folk[k][1] == who: return k
	return ""
func heard(what: String, who: String, data: Array) -> void:
	if who == "": return
	if what == "sold": _add(_key(who), "earned", float(data[0]))
	elif TOLD.has(what): _add(_key(who), TOLD[what], float(data[1]) if what == "built" and data.size() > 1 else 1.0)
func tick(_dt: float) -> void:
	for p: Sim.P in s.players.values():
		var d: float = p.p2().distance_to(_was.get(p.peer, p.p2())); _was[p.peer] = p.p2()
		if d > 0.01 and d < STEP and p.dead <= 0.0: _add(p.id, "walked" if p.vehicle == 0 and p.worm == 0 and p.on == 0 else "rode", d)
func step(what: String) -> void: if not steps.has(what): steps[what] = s.time
func left(p: Sim.P) -> void: _was.erase(p.peer)
func keep() -> Dictionary:
	var r := {}; for k in by: if s.folk.has(k): r[k] = by[k].duplicate()
	var d := {}; if r: d.by = r
	if steps: d.steps = steps.duplicate()
	return d
func take(d: Dictionary) -> void:
	by = {}; if d.get("by") is Dictionary: for k in d.by: if s.folk.has(k) and d.by[k] is Dictionary: by[k] = _numbers(d.by[k], COUNTS)
	steps = {}; if d.get("steps") is Dictionary: for o in Data.OBJECTIVES: var t: Variant = d.steps.get(o.id); if (t is float or t is int) and is_finite(t) and t >= 0 and t <= s.time: steps[o.id] = float(t)
static func _numbers(d: Dictionary, l: Array) -> Dictionary:
	var r := {}; for k in l: var x = d.get(k); if (x is float or x is int) and is_finite(x) and x > 0: r[k] = minf(x, 1e15)
	return r

## The world in a few numbers. It stands in the save outside of the packed world, so that a list can read it, see "Saves" in docs/architecture/saves.md.
func sum() -> Dictionary:
	var l := s.stays.keys().filter(func(k): return s.folk.has(k)); l.sort_custom(func(a, b): return s.stays[a][0] > s.stays[b][0])
	return {built = s.fac.all.size(), days = s.day(), rank = s.level, planet = s.planet, won = s.raids_won, guide = s.objective, folk = s.folk.size(), who = l.slice(0, MOST).map(func(k): return [s.folk[k][1], s.stays[k][0], s.stays[k][1], by.get(k, {}).duplicate()])}
## The same out of a file that anybody may have written. {} if it says nothing.
static func read(x: Variant) -> Dictionary:
	if not x is Dictionary or not x.get("who") is Array: return {}
	var r := {folk = 0}; for k in WHOLE: r[k] = 0
	for k in _numbers(x, WHOLE + ["folk"]): r[k] = int(x[k])
	r.who = []; for q in x.who.slice(0, MOST): if q is Array and q.size() == 4 and Saves.called(q[0]) != "" and q[3] is Dictionary: var t := _numbers({a = q[1], b = q[2]}, ["a", "b"]); r.who.append([Saves.called(q[0]), t.get("a", 0.0), int(t.get("b", 0)), _numbers(q[3], COUNTS)])
	return r
