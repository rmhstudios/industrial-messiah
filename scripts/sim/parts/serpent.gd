class_name Serpent extends Part
## The crooked serpent: its waking, its fight and how it bows. Contract: docs/designs/2026-12-30-25-serpent-design.md, "As built". Numbers in Data.SERPENT.

const D := Data.SERPENT
var act := ""                     ## what it does, a key of Data.SERPENT.acts. "": it sleeps
var since := 0.0                  ## seconds it has been doing that
var tamed := false                ## once in a garden, for everybody
var gone := 0.0                   ## metres its head has gone along the ring when the act began
var to := Vector2.ZERO            ## where on the ground the act goes
var ring := D.ring                ## metres `coil` closes to, else the ring it lies on
var whom := 0                     ## the peer the act is after, or 0
var share := 1.0                  ## of its health that is left
var crew := 1                     ## the most people that were there at once
var open_t := 0.0; var pinned_t := 0.0   ## seconds its scales still stand up, and that it bears every blow
var coals: Array = []             ## [x, z, x2, z2, id, seconds left]
var fought := {}                  ## name -> true, whoever was near while it was awake
var lacks: Array = D.gifts.duplicate()   ## gifts nobody near has
var _mid := Vector2.INF; var _empty := 0.0; var _dive := D.dive; var _legs := 0; var _acts: Array = []   ## _acts: the last two chosen
var _shy := {}; var _debt := {}; var _dashed := {}; var _dashing := {}; var _coal_t := 0.0; var _coal_id := 0

## The middle of the deep it lies under: the one with the most open ground about it, the farther of two alike. The same on every machine.
static func bed(ter: Terrain) -> Vector2:
	var best := Vector2.ZERO; var most := -1.0
	for d: Vector2 in ter.deeps:
		var n := d.length() * 0.0001; for i in 96: var q := d + Vector2.from_angle(i * 2.4) * sqrt(i / 96.0) * 130.0; n += float(not ter.is_rock(q.x, q.y))
		if n > most: most = n; best = d
	return best

# ---------------------------------------------------------------- the same on every machine
## Where its body leaves the ring and the neck begins.
static func base(mid: Vector2, gone_: float) -> Vector2: return mid + Vector2.from_angle(gone_ / D.ring) * D.ring
## Roughly where its head is.
static func head(mid: Vector2, act_: String, gone_: float, to_: Vector2, ring_: float, since_: float) -> Vector2:
	var a: Dictionary = D.acts.get(act_, {}); var from := base(mid, gone_)
	var dir := from.direction_to(to_)
	match act_:
		"circle": return base(mid, gone_ + a.pace * clampf(since_, 0.0, a.len))
		"strike":
			var end: Vector2 = to_ + dir * a.over
			if since_ < a.hit[0]: return from.lerp(end, clampf((since_ - a.aim) / (a.hit[0] - a.aim), 0.0, 1.0))
			return end if since_ <= a.lies[1] else end.lerp(from, clampf((since_ - a.lies[1]) / (a.len - a.lies[1]), 0.0, 1.0))
		"sweep": return from + dir.rotated(_front(since_)) * a.shape[1]
		"swim": return to_ - dir * a.pace * (a.len - clampf(since_, 0.0, a.len))   # a leg is a straight run of pace * len that points away from its base
		"coil": return to_ + to_.direction_to(from) * ring_
		"burst", "caught", "lay": return to_
	return from
## The way the sweep has got to, from the line to `to`.
static func _front(since_: float) -> float:
	var a: Dictionary = D.acts.sweep; return lerpf(-a.shape[2], a.shape[2], clampf((since_ - a.hit[0]) / (a.hit[1] - a.hit[0]), 0.0, 1.0))
static func _off(at: Vector2, from: Vector2, end: Vector2) -> float: return at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, end))
## Does a blow of it land on somebody who stands there, after `since_a` and up to `since_b`? Each true is one blow of the act's `dmg`: asked for moment after
## moment it is true once, only its breath burns again every `every` seconds. air: metres over the ground.
static func meets(mid: Vector2, act_: String, gone_: float, to_: Vector2, ring_: float, since_a: float, since_b: float, at: Vector2, air: float) -> bool:
	var a: Dictionary = D.acts.get(act_, {}); var from := base(mid, gone_); var dir := from.direction_to(to_)
	var now := func(t: float) -> bool: return t > since_a and t <= since_b
	match act_:
		"strike": return now.call(a.hit[0]) and _off(at, from, to_ + dir * a.over) < a.shape[2]
		"burst": return now.call(a.hit[0]) and at.distance_to(to_) < a.shape[1]
		"coil": return now.call(a.hit[0]) and at.distance_to(to_) < ring_
		"sweep":
			var d := at - from; var r := d.length(); if r < a.safe or r > a.shape[1] or air >= a.high: return false
			var ang := dir.angle_to(d); var wide: float = 1.5 / r; var half: float = a.shape[2]
			if absf(ang) > half + wide: return false
			return now.call(lerpf(a.hit[0], a.hit[1], clampf((ang - wide + half) / (2.0 * half), 0.0, 1.0)))
		"breathe":
			var t: float = a.hit[0]
			while t <= a.hit[1] + 0.001:
				if now.call(t):
					var f := dir.rotated(lerpf(-a.turn, a.turn, (t - a.hit[0]) / (a.hit[1] - a.hit[0])))
					if _off(at, from, from + f * a.shape[1]) < a.shape[2] * 0.5: return true
				t += a.every
		"swim":   # the furrow is a moment old before it hurts
			var d: Vector2 = at - (to_ - dir * a.pace * a.len); var side := absf(dir.cross(d)); if side >= a.half or air >= 1.0: return false
			var reach := sqrt(a.half * a.half - side * side); var t := maxf((dir.dot(d) - reach) / a.pace, 0.6)
			return t <= minf((dir.dot(d) + reach) / a.pace, a.len) and now.call(t)
	return false
## Does it lie where a blow reaches its head?
static func lies(act_: String, since_: float) -> bool:
	var l: Array = D.acts.get(act_, {}).get("lies", []); return not l.is_empty() and since_ >= l[0] and since_ <= l[1]
## Which of the four guards nobody can break, by what those who are there have won.
static func missing_of(gifts: Array) -> Array: return D.gifts.filter(func(g): return not g in gifts)
func missing() -> int: return lacks.size()
func middle() -> Vector2:
	if _mid == Vector2.INF: _mid = bed(s.terrain)
	return _mid
func max_hp() -> float: return D.hp * (1.0 + D.crew * (crew - 1))
func awake() -> bool: return act != ""
func fighting() -> bool: return act != "" and act != "lay"

# ---------------------------------------------------------------- who is there
func _near() -> Array: return s.players.values().filter(func(p: Sim.P): return p.dead <= 0.0 and p.p2().distance_to(middle()) <= D.near)
func _has(p: Sim.P, gift: String) -> bool: return gift in s.parts.arms.row(p.name).have
## Who is there now: more of them make it greater, and what they have won says which guards hold.
func _look(folk: Array) -> void:
	var have := []
	for p: Sim.P in folk: have.append_array(s.parts.arms.row(p.name).have); fought[p.name] = true
	lacks = missing_of(have); crew = maxi(crew, folk.size())
func _on_foot(p: Sim.P, at: Vector2, reach: float) -> bool: return p.dead <= 0.0 and p.on == 0 and s.afoot(p) and p.p2().distance_to(at) <= reach + (1.5 if s.trust else 0.0)

# ---------------------------------------------------------------- what it does
# In the order of `Rows.SerpentWord`.
func _message() -> Array: return [act, gone, to.x, to.y, ring, since, whom]
func _do(what: String, where := Vector2.ZERO, who := 0, round_ := D.ring) -> void:
	act = what; to = where; whom = who; ring = round_; since = 0.0; s.emit.call("serpent", _message(), 0)
## Within so many metres of the middle.
func _within(q: Vector2, r: float) -> Vector2: return middle() + (q - middle()).limit_length(r)
func _end() -> void:
	if act == "circle": gone = fposmod(gone + D.acts.circle.pace * D.acts.circle.len, TAU * D.ring)
	if act == "swim" and _legs > 0: _leg(to); return
	if act == "swim": _burst(); return
	_choose()
func _prey(folk: Array, other := 0) -> Sim.P:
	var l := folk.filter(func(p: Sim.P): return not s.parts.dev.unseen.has(p.peer))
	if other and l.size() > 1: l = l.filter(func(p: Sim.P): return p.peer != other)
	return l[s.rng.randi() % l.size()] if l else null
func _choose() -> void:
	var folk := _near(); var q := _prey(folk)
	if q == null: _do("circle", middle()); return
	if share < D.under and _dive >= D.dive: _dive = 0.0; _legs = D.acts.swim.legs; _leg(base(middle(), gone), q); return
	var l := ["circle", "strike", "sweep"]; if share < D.burns: l += ["breathe", "coil"]
	var far := base(middle(), gone).distance_to(q.p2())   # its sweep and its breath do not reach right across
	if far > D.acts.sweep.shape[1]: l.erase("sweep")
	if far > D.acts.breathe.shape[1]: l.erase("breathe")
	if _acts.size() == 2 and _acts[0] == _acts[1]: l.erase(_acts[0])
	var what: String = l[s.rng.randi() % l.size()]; _acts = (_acts + [what]).slice(-2)
	if what == "coil": _do(what, _within(q.p2(), D.ring - D.acts.coil.ring), q.peer, D.acts.coil.ring)
	else: _do(what, q.p2(), q.peer)
## One leg of a dive, from where the last one ended. Its base is where the line, drawn backwards, meets the ring, so that both sides know where the leg began.
func _leg(from: Vector2, q: Sim.P = null) -> void:
	if q == null:
		var folk := _near(); q = s.players.get(whom)
		if q == null or not q in folk or share < 0.5: q = _prey(folk, whom if share < 0.5 else 0)
	var mid := middle(); var long: float = D.acts.swim.pace * D.acts.swim.len; var aim: Vector2 = q.p2() if q else mid
	var dir := from.direction_to(aim) if from.distance_to(aim) > 0.5 else from.direction_to(mid)
	for i in 32:
		if (from + dir * long).distance_to(mid) <= D.ring - 4.0: break
		var turn := dir.angle_to(from.direction_to(mid)); dir = dir.rotated(clampf(turn, -0.2, 0.2))
	var d := from - mid; var along := d.dot(dir); var back := along + sqrt(maxf(along * along + D.ring * D.ring - d.length_squared(), 0.0))
	gone = fposmod((d - dir * back).angle() * D.ring, TAU * D.ring); _legs -= 1; _do("swim", from + dir * long, q.peer if q else 0)
## Uncaught, it has healed in the earth.
func _burst() -> void:
	share = minf(1.0, share + D.heal); var q: Sim.P = s.players.get(whom)
	_do("burst", to + (q.p2() - to).limit_length(12.0) if q and q.dead <= 0.0 else to, whom)
func _burn() -> void:
	var from := base(middle(), gone); var dir := from.direction_to(to); var turn: float = D.acts.breathe.turn
	for i in s.rng.randi_range(2, 3):
		var at := _within(from + dir.rotated(s.rng.randf_range(-turn, turn)) * s.rng.randf_range(20.0, 50.0), D.ring - 6.0); var side := Vector2.from_angle(s.rng.randf() * TAU) * 5.0
		_coal_id += 1; coals.append([at.x - side.x, at.y - side.y, at.x + side.x, at.y + side.y, _coal_id, D.coals])
	while coals.size() > D.most: coals.pop_front()

# ---------------------------------------------------------------- each tick
func tick(dt: float) -> void:
	if not awake(): return
	if fighting() and s.ending(): lie_down(); return
	since += dt
	if act == "lay": return
	var folk := _near(); _look(folk)
	_empty = 0.0 if folk else _empty + dt
	if _empty >= D.empty: lie_down(); return
	for p: Sim.P in s.players.values():
		if p.dodge > 0.0 and not _dashing.get(p.name, false): _dashed[p.name] = s.time
		_dashing[p.name] = p.dodge > 0.0
	open_t = maxf(0.0, open_t - dt); pinned_t = maxf(0.0, pinned_t - dt)
	for c: Array in coals: c[5] -= dt
	coals = coals.filter(func(c): return c[5] > 0.0)
	share = minf(1.0, share + (D.mend[lacks.size()] + D.fed * coals.size()) * dt)
	if share < D.under: _dive += dt
	_hurt(folk, dt)
	if act == "breathe" and since - dt < D.acts.breathe.hit[0] and since >= D.acts.breathe.hit[0]: _burn()
	if since >= D.acts[act].len - 0.001: _end()
## The coals burn whoever stands in them. Where players are not trusted the host also judges what the acts hit.
func _hurt(folk: Array, dt: float) -> void:
	_coal_t += dt; var bite := _coal_t >= 1.0; if bite: _coal_t = 0.0
	for p: Sim.P in folk:
		var air := p.pos.y - s.seats.ground(p.pos).y
		if bite and air < 0.5:
			for c: Array in coals:
				var q := Geometry2D.get_closest_point_to_segment(p.p2(), Vector2(c[0], c[1]), Vector2(c[2], c[3]))
				if q.distance_to(p.p2()) < 1.5: s.harm.hurt_player(p, D.coal, q, false); break
		if not s.trust and p.dodge <= 0.0 and meets(middle(), act, gone, to, ring, since - dt, since, p.p2(), air): s.harm.take_hit(p, D.acts[act].dmg, head(middle(), act, gone, to, ring, since), true, "")

# ---------------------------------------------------------------- waking and lying down
func wake(p: Sim.P, horn: int) -> bool:
	if awake() or tamed: return false
	var b: Factory.B = s.fac.all.get(horn)
	if b == null or b.kind != "thumper" or b.timer <= 0.0 or b.center().distance_to(middle()) > Data.DEEP_R or not _on_foot(p, b.center(), 4.0): return false
	if s.calm(): s.toast(Sim.HUSH, "info", p.peer); return false
	if s.economy.lacks(p, {seal = 1}): return false
	s.economy.pay({seal = 1}); gone = fposmod((b.center() - middle()).angle() * D.ring, TAU * D.ring); s.construction.destroy(b, false)
	_fresh(); _look(_near()); _do("wake", middle()); s.happen("serpent_woken", p.name); return true
func _fresh() -> void:
	share = 1.0; crew = 1; open_t = 0.0; pinned_t = 0.0; coals.clear(); fought.clear(); lacks = D.gifts.duplicate(); _empty = 0.0; _dive = D.dive; _legs = 0; _acts.clear(); _shy.clear(); _debt.clear(); _coal_t = 0.0
## Whole again, as though nobody had come.
func lie_down() -> void:
	_fresh(); _do(""); s.toast("The crooked serpent lies down again", "info")
func _bow() -> void:
	share = 0.0; coals.clear(); open_t = 0.0; pinned_t = 0.0
	var at := _within(head(middle(), act, gone, to, ring, since), D.ring - 10.0)
	s.economy.refund(D.spoil); _do("lay", at); s.toast("The crooked serpent bows its head", "good")
## Somebody with a crook has held on by its head: it is theirs, and of all who fought.
func tame(p: Sim.P) -> bool:
	if act != "lay" or tamed or not s.economy.has_gear(p, "hooks") or not _on_foot(p, to, D.reach): return false
	var who: Array = s.players.values().filter(func(q: Sim.P): return fought.has(q.name))
	if who.is_empty(): who = [p]
	s.parts.brood.tamed(who.map(func(q: Sim.P): return q.name)); tamed = true; s.happen("serpent_tamed", p.name)
	if s.parts.has("boons"): s.parts.boons.win("crooked")
	for q: Sim.P in who: s.ach("worm_kill", q.peer)
	fought.clear(); _do(""); return true

# ---------------------------------------------------------------- blows on it
## A blow of somebody: `part` is where their machine saw it land, "head", "body" or "back" where it swims, "coal" beside its coals. -> did it do anything.
func struck(p: Sim.P, weapon: String, blow: int, part: String, dashed: bool) -> bool:
	if not fighting() or act == "wake" or p.dead > 0.0 or p.p2().distance_to(middle()) > D.near: return false
	if not s.trust: dashed = dashed and s.time - _dashed.get(p.name, -1e9) <= Data.ARMS.stepped
	if part == "coal":
		if not _has(p, "furnace"): return false
		for c: Array in coals:
			if _off(p.p2(), Vector2(c[0], c[1]), Vector2(c[2], c[3])) <= D.douse + (1.5 if s.trust else 0.0): coals.erase(c); return true
		return false
	if not s.trust:
		var w: Dictionary = Data.WEAPONS[weapon]
		if part == "body" and absf(p.p2().distance_to(middle()) - D.ring) > w.reach + 3.0: return false
		if part != "body" and p.p2().distance_to(head(middle(), act, gone, to, ring, since)) > w.reach + 4.0: return false
	if act == "swim":
		if part != "back" or not _has(p, "eye"): return false
		_legs = 0; _do("caught", head(middle(), act, gone, to, ring, since), p.peer); return true
	if part != "head" and part != "body": return false
	if blow >= 3 and _has(p, "bed"): open_t = D.open
	var step := dashed and _has(p, "step"); if step: pinned_t = D.pinned
	if pinned_t <= 0.0:
		if s.time < _shy.get(p.name, -1e9): return false
		_shy[p.name] = s.time + D.shy
	var on_head := part == "head"
	var n := Arms.hit(weapon, maxi(1, s.parts.arms.tier(p.name, weapon)), blow) * float(s.parts.scapegoat.might(p)) * float(s.parts.farm.might(p)) * float(s.parts.callings.gift(p, "might")) * (2.0 if step else 1.0)
	n *= (1.0 if on_head else D.body) * (1.0 if open_t > 0.0 or on_head and lies(act, since) else D.rung)
	share -= n / max_hp()
	if share <= 0.0: _bow()
	return true
## No faster than the weapon goes. A bad line brings blows in bunches, so some are owed.
func _paced(p: Sim.P, weapon: String, blow: int) -> bool:
	var was: Array = _debt.get(p.name, [0.0, s.time]); var owe := maxf(0.0, was[0] - (s.time - was[1])); if owe > (3.0 if s.trust else 0.3): return false
	_debt[p.name] = [owe + float(Data.WEAPONS[weapon].slow if blow >= 3 else Data.WEAPONS[weapon].gap) * 0.6, s.time]; return true

# ---------------------------------------------------------------- requests, told and kept
func request(p: Sim.P, what: String, a: Array) -> bool:
	match what:
		"serpent_wake": if a.size() > 0 and a[0] is int: wake(p, a[0])
		"serpent_tame": tame(p)
		"serpent_hit":
			if a.size() > 3 and (a[1] is int or a[1] is float) and a[2] is String and a[3] is bool:
				var w := Arms.named(a[0]); if w == "" or s.parts.arms.tier(p.name, w) == 0: w = "sword"
				var blow := clampi(int(a[1]), 0, 4)
				if _paced(p, w, blow): struck(p, w, blow, a[2], a[3])
		_: return false
	return true
func state() -> Dictionary:
	if not awake(): return {tamed = true} if tamed else {}
	return {a = _message(), hp = share, open = open_t > 0.0, pinned = pinned_t > 0.0, missing = lacks, coals = coals}
func hello(_p: Sim.P) -> Dictionary: return state()
func renamed(old: String, now: String, shared: bool) -> void:
	if not shared: Part.pass_on(fought, old, now, func(a, _b): return a)
## A fight is not saved, only that the seal is owed: so a save or another host gives it back.
func keep() -> Dictionary:
	if tamed: return {tamed = true}
	if act == "lay": return {bowed = [gone, to], fought = fought.keys()}
	return {called = true} if awake() else {}
func take(d: Dictionary) -> void:
	_fresh(); act = ""; _mid = Vector2.INF
	tamed = d.get("tamed") is bool and d.tamed
	if tamed: return
	if d.get("called") is bool and d.called: s.economy.refund({seal = 1})
	var b: Variant = d.get("bowed")
	if b is Array and b.size() == 2 and b[0] is float and is_finite(b[0]) and b[1] is Vector2 and b[1].is_finite():
		act = "lay"; gone = b[0]; to = _within(b[1], D.ring); share = 0.0; since = 0.0; whom = 0; ring = D.ring
		if d.get("fought") is Array: for n in d.fought: if n is String and fought.size() < 64: fought[n] = true
