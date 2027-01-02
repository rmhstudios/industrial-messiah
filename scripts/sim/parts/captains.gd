class_name Captains extends Part
## The fights of the captains, see Data.CAPTAINS. A captain is an enemy like any other to every weapon, but NativeFoes never moves him: this chooses
## what he does, where he stands and where he looks, and says each act once: emit("captain", [id of the Ent, act, x, z, yaw, seconds, whom]).
## Whether a blow hits is judged by each player's own machine with `meets`. Without `trust` the host judges by the same. The keep says when, see KeepRules.

const C := Data.CAPTAINS
const WAYS := {og = "res://scripts/sim/parts/captains/way.gd", agag = "res://scripts/sim/parts/captains/agag.gd", nimrod = "res://scripts/sim/parts/captains/nimrod.gd", tubal = "res://scripts/sim/parts/captains/tubal.gd"}
const WINDOW := 0.15     ## seconds round the moment of a blow in which `meets` answers yes
const BAND := 0.45       ## half the width of a ring that runs along the ground

class Fight:
	var id := ""; var e: Sim.Ent; var act := ""; var t := 0.0; var whom := 0; var queue: Array = []; var done := {}   ## done: which moment has met whom
	var prey := 0; var striker := 0; var rest := 0.0; var raged := false; var folk := 1; var tough := 1.0; var resist := 0.0; var behind := 0.0; var way: CaptainWay; var guarded := {}   ## way: what he alone can do. guarded: peer -> seconds behind their guard near him
var fights := {}         ## id of the captain -> Fight
var fallen := {}         ## id -> he fell at the last waking
var _carried := {}       ## id -> [share of his health, has raged, until when]: from a world that passed to another machine in mid fight

# ---------------------------------------------------------------- the blows, the same on host and client
static func _off(from: Variant) -> Vector2: return Vector2(from.x, from.z) if from is Vector3 else from
## Seconds after its beginning at which an act asks whether it meets somebody so many metres away. A ring takes its time to get there.
static func when(captain: String, act: String, far: float) -> Array:
	var a: Dictionary = C[captain].acts.get(act, {}); if not a.has("shape"): return []
	var speed: float = a.shape[2] if a.shape[0] == "ring" else a.shape[3] if a.shape[0] == "line" and a.shape.size() > 3 else 0.0   # a ring runs, an arrow flies
	if speed <= 0.0: return a.hit
	return [a.hit[0] + far / speed] if far <= a.shape[1] else []
## Does the blow meet somebody at `at` at that moment? since: seconds since the act began. from, yaw: as the message said them. how: {air: metres over the floor,
## sneak: they crouch, guard, dash}. A guard does not make it miss: what a guard or a parry is worth against it, `answer` says.
static func meets(captain: String, act: String, since: float, from: Variant, yaw: float, at: Vector3, how: Dictionary) -> bool:
	var d := Vector2(at.x, at.z) - _off(from); var far := d.length()
	if how.get("dash", false) or not when(captain, act, far).any(func(t): return absf(since - t) <= WINDOW): return false
	var a: Dictionary = C[captain].acts[act]; var sh: Array = a.shape; var f := Vector2(-sin(yaw), -cos(yaw)); var air: float = how.get("air", 0.0)
	match a.high:
		"low": if air > 0.5: return false
		"ground": if air > 0.25: return false
		"breast": if air > 2.4 or how.get("sneak", false): return false   # under his arm
	match sh[0]:
		"arc": return far <= sh[1] and (far < C[captain].size or absf(f.angle_to(d)) <= sh[2])
		"line": var on := f.dot(d); return on >= 0.0 and on <= sh[1] and absf(f.cross(d)) <= sh[2]
		_: return far <= sh[1]   # ring, spot
## What "block" or "parry" is worth against that act: "" where it does not help.
static func answer(captain: String, act: String, how: String) -> String:
	var a: Dictionary = C[captain].acts[act]
	if how == "parry" and a.get("parry", false): return "parry"
	return "block" if how != "" and a.get("guard", false) else ""

# ---------------------------------------------------------------- asked by the keep
## He sits, rises and fights: `Data.KEEPS.waking` seconds from now. A captain who has no row in Data.CAPTAINS yet does not wake.
func wake(captain: String) -> void:
	if not C.has(captain) or fights.has(captain): return
	var f := Fight.new(); f.id = captain; fallen.erase(captain)
	var e := s.spawn("enemy", seat(captain), captain); e.house = Keeps.IDS.find(captain); f.tough = s.parts.boons.tough(captain) if s.parts.has("boons") else 1.0
	e.maxhp = C[captain].hp * s.difficulty * f.tough; e.hp = e.maxhp; e.heart = 0.0
	var gate: Vector2 = Keeps.frame(s.terrain, captain) * (Keeps.pairs(captain, "I")[0][0] as Vector2); e.yaw = yaw_of(gate - e.pos)
	f.e = e; f.way = load(WAYS[captain]).new(self, f); fights[captain] = f; begin(f, "sit")
## All are dead or gone: he sits again, whole.
func sleep(captain: String) -> void:
	var f: Fight = fights.get(captain); if f == null: return
	f.way.over(); begin(f, "sit"); s.ents.erase(f.e.id); fights.erase(captain)
func done(captain: String) -> bool: return fallen.has(captain)

# ---------------------------------------------------------------- where
func seat(captain: String) -> Vector2:
	var l := Keeps.all(captain, "B"); var sum := Vector2.ZERO; for t: Vector2i in l: sum += KeepRules.spot(s.terrain, captain, t)
	return sum / l.size()
static func yaw_of(d: Vector2) -> float: return atan2(-d.x, -d.y)
func in_court(captain: String, q: Vector2) -> bool:
	var t := Keeps.tile(Keeps.to_map(s.terrain, captain, q)); return KeepRules.plan(captain).of.get(t, KeepRules.OUT) == KeepRules.COURT and Keeps.at(captain, t.x, t.y) != "I"
func court_folk(f: Fight) -> Array:
	return s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and s.exposed(p) and not s.parts.dev.unseen.has(p.peer) and in_court(f.id, p.p2()))
func is_up(q: Vector2) -> Vector3: return s.terrain.at(q) + Vector3.UP * 1.2
## A step of his, held by the walls and posts, and never out of the court.
func walk(f: Fight, mv: Vector2) -> void:
	var to := f.e.pos + mv; var w := KeepWalls.of(s.terrain, f.id)
	if w: var q := w.slide(s.terrain.at(f.e.pos), Vector3(mv.x, 0.0, mv.y), C[f.id].size, 0.5); to = Vector2(q.x, q.z)
	if in_court(f.id, to) and f.way.may(to): f.e.pos = to
func turn(f: Fight, at: Vector2, by: float) -> void: f.e.yaw = rotate_toward(f.e.yaw, yaw_of(at - f.e.pos), by)

# ---------------------------------------------------------------- what he does
func begin(f: Fight, act: String, whom := 0) -> void:
	f.act = act; f.t = 0.0; f.whom = whom; f.done.clear(); var e := f.e
	e.state = "walk" if act == "walk" else "stagger" if act == "stagger" else "open" if act == "stuck" else "wind" if C[f.id].acts[act].has("shape") else "idle"; e.t = 0.0
	# The list is a row of `Rows.Captain`.
	s.emit.call("captain", [e.id, act, e.pos.x, e.pos.y, e.yaw, 0.0, whom], 0); f.way.begun(act)
## The next blow of a row. He turns to its target only so far, and before some he takes a step.
func strike_at(f: Fight, act: String, p: Sim.P) -> void:
	var a: Dictionary = C[f.id].acts[act]
	if p and act != C[f.id].behind:
		turn(f, p.p2(), C[f.id].turn * a.get("aim", 0.6))
		var d := p.p2() - f.e.pos; walk(f, d.limit_length(clampf(d.length() - 2.5, 0.0, a.get("step", 0.0))))
	begin(f, act, p.peer if p else 0)
func _start(f: Fight, row: Array, p: Sim.P) -> void:
	f.queue = []; for n: String in row: f.queue.append_array(C[f.id].raged.get(n, [n]) if f.raged else [n])
	f.queue = f.way.row(f.queue)
	f.prey = p.peer; strike_at(f, f.queue.pop_front(), p)
## After each row another, whoever struck him last or stands nearest: friends share him.
func _pick(f: Fight, folk: Array) -> Sim.P:
	var l := folk.filter(func(p: Sim.P): return p.peer != f.prey); if l.is_empty(): l = folk
	for p: Sim.P in l: if p.peer == f.striker: f.striker = 0; return p
	l.sort_custom(func(a, b): return a.p2().distance_squared_to(f.e.pos) < b.p2().distance_squared_to(f.e.pos)); return l[0]
## Between rows: turn, walk up, and choose by what somebody does, how far they stand and whether he faces them.
func _choose(f: Fight, folk: Array, dt: float) -> void:
	var c: Dictionary = C[f.id]; var e := f.e
	if not f.raged and e.hp <= e.maxhp * c.rage: f.raged = true; begin(f, "rage"); return
	var seen: Array = f.way.seen(folk); if seen.is_empty(): f.way.unseen(folk, dt); return
	folk = seen
	var p: Sim.P = s.players.get(f.prey); if p == null or not p in folk: p = _pick(f, folk); f.prey = p.peer
	var d := p.p2() - e.pos; var far := d.length(); turn(f, p.p2(), c.turn * dt)
	if far > c.stop:
		var w := KeepWalls.of(s.terrain, f.id); var goal: Vector2 = p.p2() if w == null or w.sees(is_up(e.pos), is_up(p.p2())) else w.way(e.pos, p.p2())
		walk(f, (goal - e.pos).limit_length(c.step * s.parts.arms.pace(e) * dt))
	f.rest -= dt; if f.rest > 0.0 or f.way.choose(folk, dt): return
	if f.behind >= c.behind_after: f.behind = 0.0; _start(f, [c.behind], p); return
	for q: Sim.P in folk:
		if f.guarded.get(q.peer, 0.0) >= c.guard_after: f.guarded.erase(q.peer); turn(f, q.p2(), PI); _start(f, [c.grab], q); return
	if absf(angle_difference(e.yaw, yaw_of(d))) > 0.5: return
	var rows: Array = c.rows.filter(func(r): return far >= r[1] and far <= r[2]); if rows.is_empty(): return
	var sum := 0.0; for r: Array in rows: sum += r[0]
	var x := s.rng.randf() * sum
	for r: Array in rows: x -= r[0]; if x <= 0.0: _start(f, r[3], p); return
## Who stays at his back, and who hides behind their guard.
func _watch(f: Fight, folk: Array, dt: float) -> void:
	var c: Dictionary = C[f.id]; var at_back := false
	for p: Sim.P in folk:
		var d := p.p2() - f.e.pos; var near: bool = d.length() < c.near
		if near and absf(angle_difference(f.e.yaw, yaw_of(d))) > 1.9: at_back = true
		f.guarded[p.peer] = f.guarded.get(p.peer, 0.0) + dt if near and p.block else 0.0
	f.behind = f.behind + dt if at_back else 0.0
## More who have come mean more of him, and what was struck away stays away.
func _scale(f: Fight, n: int) -> void:
	if n <= f.folk: return
	var more: float = C[f.id].hp * s.difficulty * C[f.id].crew * (n - f.folk) * f.tough; f.folk = n; f.e.maxhp += more; f.e.hp += more
## From `Sim.fight.hurt_enemy`: what a blow of `n` takes from him. While he rises nothing does, while his post sticks half as much again.
func hurt(e: Sim.Ent, n: float, peer: int) -> float:
	var f: Fight = fights.get(e.sub); if f == null or f.e != e: return n
	if f.act in ["sit", "rise"]: return 0.0
	if peer: f.striker = peer
	return f.way.hurt(n * C[f.id].weak if f.act == "stuck" else n, peer)
func tick(dt: float) -> void:
	for captain: String in fights.keys():
		var f: Fight = fights[captain]; var c: Dictionary = C[captain]; var e := f.e
		if not s.ents.has(e.id):
			if e.hp <= 0.0: _fall(f); continue
			s.ents[e.id] = e   # whatever sweeps the enemies away, he stays until the keep puts him to sleep
		if s.parts.dev.still: continue
		f.t += dt * f.way.pace(); e.t = f.t; var folk := court_folk(f); var a: Dictionary = c.acts[f.act]
		if f.act in ["sit", "rise"]:
			if f.act == "sit" and f.t >= Data.KEEPS.waking - c.acts.rise.len: begin(f, "rise")
			elif f.act == "rise" and f.t >= a.len: _risen(f, folk)
			continue
		_scale(f, folk.size()); _watch(f, folk, dt); f.way.tick(folk, dt); if fights.get(captain) != f: continue
		a = c.acts[f.act]   # his way may have begun another
		if e.state == "stagger" and f.act != "stagger":   # a parry has reached him, see `SimFight.reel`
			if s.time >= f.resist: f.resist = s.time + c.acts.stagger.len + c.resist; f.queue = []; f.way.staggered(); begin(f, "stagger"); continue
			e.state = "walk" if f.act == "walk" else "wind"
		if not s.trust and a.has("shape"): _judge(f, folk)
		if f.act == "walk":
			if not folk.is_empty(): _choose(f, folk, dt)
		elif f.t >= (a.next if not f.queue.is_empty() else a.len): _after(f, folk)
func _risen(f: Fight, folk: Array) -> void:
	_scale(f, folk.size())
	var had: Array = _carried.get(f.id, []); _carried.erase(f.id)
	if had and s.time < had[2]: f.e.hp = f.e.maxhp * had[0]; f.raged = had[1]
	f.rest = C[f.id].rest; f.way.risen(); begin(f, "walk")
## What follows an act: the post sticks, the next blow of the row, or a breath.
func _after(f: Fight, folk: Array) -> void:
	if f.way.after(folk): return
	var a: Dictionary = C[f.id].acts[f.act]
	if a.get("stuck", false) and (f.queue.is_empty() or f.queue[0] != f.act): f.queue = []; begin(f, "stuck")
	elif f.act == "stuck": begin(f, "free")
	elif not f.queue.is_empty():
		var p: Sim.P = s.players.get(f.prey); strike_at(f, f.queue.pop_front(), p if p and p in folk else null)
	else: f.prey = _pick(f, folk).peer if not folk.is_empty() else 0; f.rest = C[f.id].rest; begin(f, "walk")
## Only where nobody's own machine judges, as raiders' blows in `Sim.harm.hurt_player`. A post or a wall between stops it.
func _judge(f: Fight, folk: Array) -> void:
	var e := f.e; var w := KeepWalls.of(s.terrain, f.id); var floor_ := Keeps.floor_y(s.terrain, f.id)
	for p: Sim.P in folk:
		var times := when(f.id, f.act, p.p2().distance_to(e.pos))
		for i in times.size():
			var key := p.peer * 16 + i; if f.t < times[i] or f.done.has(key): continue
			f.done[key] = true
			var how := {air = p.pos.y - floor_, sneak = p.sneak, guard = p.block, dash = p.dodge > 0.0}
			if not meets(f.id, f.act, times[i], e.pos, e.yaw, p.pos, how) or w and not w.sees(is_up(e.pos), is_up(p.p2())): continue
			var up: bool = p.block and absf(angle_difference(p.yaw, yaw_of(e.pos - p.p2()))) < 1.3
			s.harm.take_hit(p, C[f.id].acts[f.act].dmg * s.parts.arms.dulled(e) * f.way.harm(p), e.pos, true, answer(f.id, f.act, "" if not up else "parry" if p.block_t < 0.28 else "block"))
func _fall(f: Fight) -> void:
	f.way.over(); fights.erase(f.id); fallen[f.id] = true; f.e.hp = 0.0; begin(f, "fall")
	var folk := court_folk(f).map(func(p: Sim.P): return p.peer)
	if f.striker in folk: folk.erase(f.striker); folk.push_front(f.striker)
	elif s.players.has(f.striker): folk.push_front(f.striker)
	if s.parts.has("keep"): s.parts.keep.fallen(f.id, folk)

# ---------------------------------------------------------------- told and kept
## Nothing of a fight is saved: a world that is opened again finds him asleep and whole.
func take(_d: Dictionary) -> void:
	for f: Fight in fights.values(): f.way.over(); s.ents.erase(f.e.id)
	fights.clear(); fallen.clear()
## x: what each of them tells of his own, see `CaptainWay.state`. c: [id, id of the Ent, act, x, z, yaw, seconds it has been going on, whom, has raged] for each who is awake.
func state() -> Dictionary:
	var l := []
	for captain: String in fights:
		# In the order of `Rows.CaptainState`.
		var f: Fight = fights[captain]; l.append([captain, f.e.id, f.act, snappedf(f.e.pos.x, 0.01), snappedf(f.e.pos.y, 0.01), snappedf(f.e.yaw, 0.001), snappedf(f.t, 0.1), f.whom, f.raged])
	var x := {}; for captain: String in fights: var own: Dictionary = fights[captain].way.state(); if own: x[captain] = own
	return {c = l, x = x} if l else {}
func request(p: Sim.P, act: String, a: Array) -> bool:
	if act == "captain" and a and a[0] is String and fights.has(a[0]) and p.dead <= 0.0 and p in court_folk(fights[a[0]]): fights[a[0]].way.request(p, a.slice(1))
	return act == "captain"
func hello(_p: Sim.P) -> Dictionary: return state()
func luggage(p: Sim.P) -> Dictionary:
	var d := {}
	for captain: String in fights: var f: Fight = fights[captain]; if in_court(captain, p.p2()) and not f.act in ["sit", "rise"]: d[captain] = [f.e.hp / f.e.maxhp, f.raged]
	return d
## The new host shuts the gate on them again, and he rises as hurt as they left him, if that is soon.
func unpack(_p: Sim.P, d: Dictionary) -> void:
	for captain in d:
		var v: Variant = d[captain]
		if not captain is String or not C.has(captain) or not v is Array or v.size() != 2 or not v[0] is float or not is_finite(v[0]) or not v[1] is bool: continue
		var had: Array = _carried.get(captain, []); _carried[captain] = [minf(clampf(v[0], 0.05, 1.0), had[0] if had else 1.0), v[1], s.time + 120.0]
