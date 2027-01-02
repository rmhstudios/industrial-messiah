class_name Watchmen extends Part
## Watchmen who come along: {use} at their tower, and its three go with you until you send them home, see
## docs/designs/2026-12-30-23-strife-and-the-garden-design.md section 1. Who follows whom is all that is kept. Numbers in Data.WATCH.

const W := Data.WATCH

var with := {}      ## name of a player -> id of their tower. One tower for each person, one person for each tower
var _down := {}     ## tower id -> [seconds until a fallen one stands there again, ...]
var _seen := {}     ## tower id -> ids of those of it who went along and lived
var _struck := {}   ## watchman id -> seconds he has stood against somebody who has nobody else before them

func leader(tower: int) -> Sim.P:
	var n: Variant = with.find_key(tower); if n == null: return null
	for p: Sim.P in s.players.values(): if p.name == n: return p
	return null
func _of(tower: int) -> Array: return s.ents.values().filter(func(e: Sim.Ent): return e.kind == "guard" and e.band == 0 and e.home == tower)
## How many of those near `at` bring watchmen: each three count as one more person when a garrison is measured, see Strongholds.
func counted(at: Vector2, far: float) -> int:
	var n := 0
	for p: Sim.P in s.players.values(): if p.dead <= 0.0 and with.has(p.name) and p.p2().distance_to(at) < far and not _of(with[p.name]).is_empty(): n += 1
	return n
## Who of this tower has fallen and is not back yet: the tower does not replace them sooner.
func down(tower: int) -> int: return _down.get(tower, []).size()

func request(p: Sim.P, act: String, a: Array) -> bool:
	if act != "watch": return false
	if a.is_empty() or not a[0] is int or p.dead > 0.0: return true
	var b: Factory.B = s.fac.all.get(a[0]); if b == null or b.kind != "barracks" or Factory.gap(b, p.p2()) > W.reach + W.slack: return true
	if with.get(p.name, 0) == b.id: _home(p.name); return true
	var other: Variant = with.find_key(b.id); if other != null and leader(b.id): s.toast("They go with %s" % other, "bad", p.peer); return true
	if other != null: _home(other)
	_home(p.name); with[p.name] = b.id; _seen[b.id] = _of(b.id).map(func(e): return e.id)
	return true
## Back to their post. Whoever is far off and seen by nobody is there at once: nothing is lost on the way.
func _home(name: String) -> void:
	if not with.has(name): return
	var bid: int = with[name]; with.erase(name); _seen.erase(bid); var b: Factory.B = s.fac.all.get(bid); if b == null: return
	for e: Sim.Ent in _of(bid):
		if e.pos.distance_to(b.center()) > W.jump and s.players.values().all(func(p: Sim.P): return p.p2().distance_to(e.pos) > W.unseen): e.pos = b.center() + Vector2(4.5, 0)

func renamed(from: String, to: String, shared: bool) -> void:
	if not shared: Part.pass_on(with, from, to)   # one tower each: else it stays with the old name
## One step of a watchman who goes with `p`, see Sim.raiders.guard_tick.
func go_with(e: Sim.Ent, dt: float, p: Sim.P) -> void:
	if p.dead > 0.0 or p.vehicle or p.worm: e.state = "idle"; return   # they wait until their friend stands on the ground again
	var at := p.p2(); var back := Vector2(sin(p.yaw), cos(p.yaw))
	if at.distance_to(e.pos) > W.jump: e.pos = at + back * W.behind; return
	var foe: Sim.Ent = null; var bd := INF
	for o: Sim.Ent in s.ents.values():   # whoever sits in a camp and has seen nobody is left alone, unless one walks right up to them
		if not SimFight.on_foot(o) or o.pos.distance_to(at) > (W.close if Strongholds.idle(o) else W.fight): continue
		var q := o.pos.distance_to(e.pos); if q < bd: bd = q; foe = o
	var to := foe.pos if foe else at + back.rotated(fposmod(e.id * 2.1, 2.4) - 1.2) * (2.4 + e.id % 2)
	var d: Vector2 = s.parts.strongholds.way(e.pos, to) - e.pos; if d.length() > 0.5: e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 7.0)
	if foe and bd < 2.6:
		e.state = "fight"
		if e.cd <= 0.0:
			e.cd = 1.2; e.state = "wind"
			s.fight.hurt_enemy(foe, (16.0 + s.level * 2.0) * Data.psalm(s.psalms, "shelter") * s.mod("strike") * float(Data.ARM_TIERS[maxi(1, s.parts.arms.tier(p.name, "sword")) - 1].factor))
		_answer(e, foe, dt)
	elif d.length() > 1.2: e.state = "walk"; e.pos += d.normalized() * minf(d.length(), (W.hurry if at.distance_to(e.pos) > 6.0 else 5.2) * dt)
	else: e.state = "idle"
## An enemy goes for people. Who has none within reach strikes the watchman before them.
func _answer(e: Sim.Ent, foe: Sim.Ent, dt: float) -> void:
	if not s.ents.has(foe.id) or foe.state in ["stagger", "thrown"] or s.players.values().any(func(p: Sim.P): return p.p2().distance_to(foe.pos) < W.answer_far): return
	_struck[e.id] = _struck.get(e.id, 0.0) + dt; if _struck[e.id] < W.answer: return
	_struck[e.id] = 0.0; e.hp -= float(Data.ENEMIES[foe.sub].dmg) * (1.0 + s.level * 0.045)
	if e.hp <= 0.0: s.ents.erase(e.id); s.fx("death", s.terrain.at(e.pos), [e.id, "guard", e.yaw])

func tick(dt: float) -> void:
	for bid: int in _down.keys():
		var l: Array = _down[bid]; var b: Factory.B = s.fac.all.get(bid)
		for i in range(l.size() - 1, -1, -1):
			l[i] -= dt; if l[i] > 0.0: continue
			l.remove_at(i)
			if b and _of(bid).size() < b.def.guards: var g := s.spawn("guard", b.center() + Vector2(4.5, 0)); g.home = bid; g.maxhp = 120.0 + s.level * 12.0; g.hp = g.maxhp
		if l.is_empty() or b == null: _down.erase(bid)
	for bid: int in with.values():
		if s.fac.all.get(bid) == null: with.erase(with.find_key(bid)); _seen.erase(bid); continue
		var now := _of(bid).map(func(e): return e.id)
		for was: int in _seen.get(bid, []): if not was in now and not s.ents.has(was): _down.get_or_add(bid, []).append(W.again); _struck.erase(was)
		_seen[bid] = now

func state() -> Dictionary: return {with = with.duplicate()} if with else {}
func keep() -> Dictionary: return {with = with.duplicate()} if with else {}
func take(d: Dictionary) -> void:
	with = {}; _down.clear(); _seen.clear(); var q: Variant = d.get("with"); if not q is Dictionary: return
	for n in q: if n is String and q[n] is int and not q[n] in with.values(): with[n] = q[n]
