extends CaptainWay
## What Tubal does that no other captain does, see `CaptainWay`: he heats his hammer at the anvil, his hot blows leave fire on the floor, a cold one that
## meets the anvil rings in his arms, at half the fire of the channels runs into the court, and water on the anvil spoils it for a while.

const C: Dictionary = Data.CAPTAINS.tubal
const HOT := {beat1 = "hot1", beat2 = "hot2", beat3 = "hot3", beat4 = "hot4"}
const LANE := 6.0    ## metres north and south of his seat at which the broken floor burns
var hot := 0.0       ## seconds the hammer stays hot
var wait := 8.0      ## seconds until he thinks of the anvil
var wet := 0.0       ## seconds the anvil is useless
var fires: Array = []   ## [x, z, metres, seconds left, seconds until it burns]
var broken := false  ## the floor is open: the hammer stays hot until somebody deals with the anvil
var burnt := {}      ## peer -> seconds until a fire bites again, only without `trust`
var knocks := 0      ## slow blows the anvil has taken, `C.knocks` of them break it for good
var knocked := -9.0  ## when the last one counted, so that nobody counts twice with one swing
var poured := {}     ## peer -> times they have watered the anvil in this fight, `C.pour` at most

func smashed() -> bool: return knocks >= C.knocks
static func beats(act: String) -> bool: return act.begins_with("beat") or act.begins_with("hot")
## With his anvil gone he is angry: the measure runs faster.
func pace() -> float: return C.angry if smashed() and beats(f.act) else 1.0

func anvil() -> Vector2: return Keeps.frame(s.terrain, f.id) * (Keeps.things(f.id, "tubal_anvil")[0][1] as Vector2)
func _east() -> Vector2: return (Keeps.frame(s.terrain, f.id).basis_xform(Vector2.RIGHT)).normalized()
func _ahead() -> Vector2: return Vector2(-sin(f.e.yaw), -cos(f.e.yaw))

func row(r: Array) -> Array: return r.map(func(n: String): return HOT.get(n, n)) if hot > 0.0 else r
func hurt(n: float, _peer: int) -> float: return n * C.weak if f.act in ["heat", "rung"] else n
func _heated(t: float) -> void: hot = t; tell(["hot", t])
func fire(at: Vector2, r: float, long: float, pause := 0.3) -> void:
	fires.append([at.x, at.y, r, long, pause]); tell(["fire", at.x, at.y, r, long, pause])
func begun(act: String) -> void:
	if act != "rage": return
	broken = true
	if not smashed(): wet = 0.0; _heated(1e6)
	var mid := part.seat(f.id); var east := _east(); var south := Vector2(-east.y, east.x)
	for side: float in [-LANE, LANE]: for i in range(-3, 4): fire(mid + east * (i * 2.2) + south * side, 1.2, 1e6, 1.6)

func tick(folk: Array, dt: float) -> void:
	wet = maxf(0.0, wet - dt)
	if hot > 0.0:
		hot -= dt; if hot <= 0.0: wait = C.cold; _heated(0.0)
	elif f.act != "heat": wait -= dt
	for q: Array in fires: q[3] -= dt; q[4] -= dt
	fires = fires.filter(func(q): return q[3] > 0.0)
	if not s.trust: _burn(folk, dt)
	var a: Dictionary = C.acts[f.act]
	for h: float in a.get("hit", []):
		if f.t >= h and f.t - dt < h: _landed()
	match f.act:
		"walk": if hot <= 0.0 and wait <= 0.0 and wet <= 0.0 and not smashed(): part.begin(f, "fetch")
		"fetch": _fetch(dt)
		"charge":
			if f.t > 1.15 and f.t < 1.75: part.walk(f, _ahead() * 9.0 * dt)
			if _rings(10.0, 1.6): part.begin(f, "rung")
		"beat4": if _rings(4.6, 1.4): part.begin(f, "rung")
## A cold hammer that has come down on the anvil, a moment after the blow so that it has been judged everywhere.
func _rings(far: float, side: float) -> bool:
	var h: float = C.acts[f.act].hit[0]
	if smashed() or hot > 0.0 or f.t < h + 0.25 or f.done.has("rung"): return false
	f.done["rung"] = true; var from: Vector2 = f.done.get("from", f.e.pos); var d := anvil() - from; var on := _ahead().dot(d)
	if on < 0.0 or on > far or absf(_ahead().cross(d)) > side: return false
	f.queue = []; return true
func _landed() -> void:
	f.done["from"] = f.e.pos
	if hot <= 0.0: return
	if f.act.begins_with("hot"): fire(f.e.pos + _ahead() * 3.0, C.fire[1], C.fire[0])
	elif f.act == "charge": for i in 3: fire(f.e.pos + _ahead() * (2.5 + i * 3.0), C.fire[1], C.fire[0])
## To the anvil, from the court's side of it, and there he turns his back on all of them.
func _fetch(dt: float) -> void:
	var goal := anvil() - _east() * 2.2; var d := goal - f.e.pos
	if wet > 0.0 or hot > 0.0 or smashed(): part.begin(f, "walk"); return
	if d.length() < 0.3 or f.t > 7.0:
		f.e.yaw = Captains.yaw_of(anvil() - f.e.pos); wait = C.cold; part.begin(f, "heat"); return
	var w := KeepWalls.of(s.terrain, f.id); var to := goal if w == null or w.sees(part.is_up(f.e.pos), part.is_up(goal)) else w.way(f.e.pos, goal)
	part.turn(f, to, C.turn * 2.0 * dt); part.walk(f, (to - f.e.pos).limit_length(C.step * 1.3 * s.parts.arms.pace(f.e) * dt))
func after(_folk: Array) -> bool:
	if f.act == "heat" and not smashed(): _heated(C.heat)
	return f.act == "fetch"
## Only where nobody's own machine judges.
func _burn(folk: Array, dt: float) -> void:
	for p: Sim.P in folk:
		burnt[p.peer] = burnt.get(p.peer, 0.0) - dt
		if burnt[p.peer] > 0.0 or p.pos.y - Keeps.floor_y(s.terrain, f.id) > 0.25 or p.dodge > 0.0: continue
		for q: Array in fires:
			if q[4] <= 0.0 and p.p2().distance_to(Vector2(q[0], q[1])) <= q[2]: burnt[p.peer] = 0.5; s.harm.take_hit(p, C.acts.fire.dmg, Vector2(q[0], q[1]), true, ""); break
## "water": water over the anvil. The hammer cools, broken floor or not, until he can heat it again.
## "strike": a slow blow of theirs has met it.
func request(p: Sim.P, a: Array) -> void:
	if smashed() or a.size() != 1 or p.p2().distance_to(anvil()) > 3.8: return
	if a[0] == "strike" and s.time >= knocked + 0.45:
		knocked = s.time; knocks += 1; tell(["knock", knocks])
		if smashed(): wet = 0.0; _heated(0.0)
	if a != ["water"] or wet > 0.0 or poured.get(p.peer, 0) >= C.pour: return
	poured[p.peer] = poured.get(p.peer, 0) + 1; wet = C.wet; wait = 0.0; _heated(0.0); tell(["wet", wet, p.peer])
func state() -> Dictionary: return {h = hot, w = wet, k = knocks, f = fires.map(func(q): return q.duplicate()), n = poured.duplicate()}
func over() -> void: fires = []; poured = {}; hot = 0.0; tell(["over"])
