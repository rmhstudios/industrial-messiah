extends CaptainWay
## What Agag does that no other captain does, see `CaptainWay`: the left blade that answers a quick blow, the two shrouded ones that strike after his row, and at
## half his health two of himself. Shades and false ones are enemies that one blow fells, and they stand up again.

var others: Array = []   ## [id of the Ent or 0 while down, until when it lies, seconds until it strikes (< 0: not), seconds since it struck (< 0: not), whom it has met]
var three := false       ## at half: the two are of him, with gold
var _low := 0.0          ## until then his left blade is not ready
var _owed := 0           ## who struck quickly into it
var down := {}           ## veil by its place in Keeps.things -> "cut" or "burn", for the whole fight
var last := Vector2.INF  ## where he last saw somebody
var _through := [0.0, 0]  ## seconds until the blow through the cloth, and whom it is for

const VEILS := "agag_veil"
const HALF := 1.6        ## metres from the middle of a veil to its edge, as `KeepWalls.VEIL`
## The ends of veil `k` in the world. It hides but holds nobody, so it is no block of `KeepWalls` and is asked about here.
static func ends(ter: Terrain, k: int) -> Array:
	var t: Array = Keeps.things("agag", VEILS)[k]; var half := Vector2(HALF, 0.0) if int(t[2]) % 2 == 0 else Vector2(0.0, HALF); var to := Keeps.frame(ter, "agag")
	return [to * (t[1] - half), to * (t[1] + half)]
## The first hanging veil between two places, or -1.
static func veil_between(ter: Terrain, a: Vector2, b: Vector2, gone: Dictionary) -> int:
	for k in Keeps.things("agag", VEILS).size():
		if gone.has(k): continue
		var q := ends(ter, k); if Geometry2D.segment_intersects_segment(a, b, q[0], q[1]) != null: return k
	return -1
func seen(folk: Array) -> Array:
	var o := folk.filter(func(p: Sim.P): return veil_between(s.terrain, f.e.pos, p.p2(), down) < 0)
	if o: last = o[0].p2()
	return o
## He goes where he saw one, and when somebody hidden is in reach, the cloth stirs and the thrust comes through it.
func unseen(folk: Array, dt: float) -> void:
	var c: Dictionary = Data.CAPTAINS.agag; var p := _near(folk); if p == null: return
	var far := p.p2().distance_to(f.e.pos)
	f.rest -= dt; part.turn(f, p.p2(), c.turn * dt)
	if far > c.stop: part.walk(f, (((last if last.is_finite() else p.p2()) if far > 5.5 else p.p2()) - f.e.pos).limit_length(c.step * dt))
	if f.rest <= 0.0 and far < 5.5 and _through[0] <= 0.0: _through = [c.stir, p.peer]; f.rest = c.stir + c.rest; tell(["stir", veil_between(s.terrain, f.e.pos, p.p2(), down)])
func _near(folk: Array) -> Sim.P:
	var o: Sim.P = null
	for p: Sim.P in folk: if o == null or p.p2().distance_squared_to(f.e.pos) < o.p2().distance_squared_to(f.e.pos): o = p
	return o
## "veil" [which, the weapon in their hand]: a blade has met it. Coals on it burn the cloth away.
func request(p: Sim.P, a: Array) -> void:
	if a.size() != 3 or a[0] != "veil" or not a[1] is int or not a[2] is String: return
	var k: int = a[1]; if k < 0 or k >= Keeps.things("agag", VEILS).size() or down.has(k): return
	var q := ends(s.terrain, k); if Geometry2D.get_closest_point_to_segment(p.p2(), q[0], q[1]).distance_to(p.p2()) > 3.5: return
	down[k] = "burn" if "coal" in s.parts.arms.imbues(p.name, a[2]) else "cut"; tell(["veil", k, down[k]])

func risen() -> void:
	tell(["whole"])
	others = [_new(0), _new(1)]; three = three or f.raged
	_tell_others()
func _spot(i: int) -> Vector2:
	var side := Vector2.from_angle(-f.e.yaw) * (2.6 if i == 0 else -2.6); var at := f.e.pos + side + Vector2(sin(f.e.yaw), cos(f.e.yaw)) * (-0.6 if three else 1.4)
	return at if part.in_court(f.id, at) else f.e.pos
func _new(i: int) -> Array:
	var e := s.spawn("enemy", _spot(i), "agag_shade"); e.house = f.e.house; e.hp = 10.0; e.maxhp = 10.0; e.heart = 0.0; e.yaw = f.e.yaw
	return [e.id, 0.0, -1.0, -1.0, {}]
func _tell_others() -> void: tell(["others", three, others.map(func(o): return o[0])])
func begun(act: String) -> void:
	if act == "rage" and not three:
		three = true; _clear(); others = [_new(0), _new(1)]
		var i := s.rng.randi() % 3; if i < 2: var e: Sim.Ent = s.ents[others[i][0]]; var at := e.pos; e.pos = f.e.pos; f.e.pos = at   # which of the three is he
		_tell_others()
func hurt(n: float, peer: int) -> float:
	var c: Dictionary = Data.CAPTAINS.agag
	if f.act != "walk" or n > c.quick or peer == 0 or s.time < _low: return n
	_owed = peer; return n * c.turned
func _strike(o: Array, pause: float) -> void: if o[0] and o[2] < 0.0 and o[3] < 0.0: o[2] = pause
func tick(folk: Array, dt: float) -> void:
	var c: Dictionary = Data.CAPTAINS.agag
	if _through[0] > 0.0:
		_through[0] -= dt
		if _through[0] <= 0.0 and f.act == "walk":
			var q: Sim.P = s.players.get(_through[1]); if q and q in folk: f.prey = q.peer; part.turn(f, q.p2(), PI); part.strike_at(f, "thrust", q)
	if _owed and f.act == "walk":
		var p: Sim.P = s.players.get(_owed); if p and p in folk: f.queue = []; part.turn(f, p.p2(), PI); _low = s.time + c.lowered; part.strike_at(f, "answer", p)
	_owed = 0
	var prey: Sim.P = s.players.get(f.prey)
	for i in others.size():
		var o: Array = others[i]
		if o[0] == 0:
			if s.time >= o[1]: var m := _new(i); o[0] = m[0]; _tell_others()
			continue
		var e: Sim.Ent = s.ents.get(o[0])
		if e == null:   # one blow, and a veil falls to the ground
			o[0] = 0; o[1] = s.time + c.up; o[2] = -1.0; o[3] = -1.0; _tell_others()
			if three: for q: Array in others: _strike(q, 0.1)   # who strikes a false one is answered by all
			if three and f.act == "walk" and prey and prey in folk: part.strike_at(f, "answer", prey)
			continue
		if o[3] >= 0.0:
			o[3] += dt; if not s.trust: _judge(o, e, folk)
			if o[3] >= c.acts.shade.len: o[3] = -1.0
		elif o[2] >= 0.0:
			o[2] -= dt
			if o[2] < 0.0 and prey:
				e.yaw = Captains.yaw_of(prey.p2() - e.pos); var by := prey.p2() - e.pos; var to := e.pos + by.limit_length(maxf(by.length() - 2.0, 0.0))
				if part.in_court(f.id, to): e.pos = to
				o[3] = 0.0; o[4] = {}; tell(["strike", o[0], e.pos.x, e.pos.y, e.yaw])
		else:
			e.pos = e.pos.move_toward(_spot(i), c.step * 1.4 * dt); if prey: e.yaw = Captains.yaw_of(prey.p2() - e.pos)
func _judge(o: Array, e: Sim.Ent, folk: Array) -> void:
	var a: Dictionary = Data.CAPTAINS.agag.acts.shade
	for p: Sim.P in folk:
		if o[4].has(p.peer) or o[3] < a.hit[0]: continue
		o[4][p.peer] = true
		if not Captains.meets("agag", "shade", a.hit[0], e.pos, e.yaw, p.pos, {guard = p.block, dash = p.dodge > 0.0}): continue
		var up: bool = p.block and absf(angle_difference(p.yaw, Captains.yaw_of(e.pos - p.p2()))) < 1.3
		s.harm.take_hit(p, a.dmg, e.pos, true, Captains.answer("agag", "shade", "" if not up else "parry" if p.block_t < 0.28 else "block"))
## His row is over: the two strike once each.
func after(_folk: Array) -> bool:
	if f.queue.is_empty() and f.act in ["three", "thrust"]:
		for i in others.size(): _strike(others[i], 0.3 + 0.9 * i)
	return false
func _clear() -> void:
	for o: Array in others: if o[0]: s.ents.erase(o[0])
	others = []
## Fallen, the cut cloth stays as it is. Does he only sit down again, the keep fills and every veil hangs.
func over() -> void:
	_clear(); three = false; tell(["over"])
	if f.e.hp > 0.0: down.clear(); tell(["whole"])
func state() -> Dictionary: return {three = three, others = others.map(func(o): return o[0]), v = down}
