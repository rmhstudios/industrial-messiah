class_name Jawbone extends Part
## The jawbone of an ass sends friends and raiders flying. A friend loses nothing by it: their own machine judges whether they parried,
## and flies them. A raider comes to harm at what stands in the way, and that never does.

const J := Data.JAWBONE; const FAR := 14.0; const GATHER := 1.0   ## FAR: metres at which the host still believes the striker's machine, on a slow line. GATHER: seconds in which the answers to one swing become one line
var _swung := {}    ## peer -> when they last swung
var _rest := {}     ## peer -> until when no jawbone strikes them, on top of what all pranks share, see `weary` in the part `carry`
var _open := {}     ## peer who was struck -> {by, dir, t, swing}: their machine has t seconds left to say how it went
var _swings := []   ## {by, smote, turned, t, back}: swings at friends of which something is still to be said: names, seconds since the first, has the striker flown. hold: the swing is still under way
var _flying := {}   ## id of a raider in the air -> [does something stand in their way, peer who struck them]

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"smite": if a.size() > 2 and (a[0] is float or a[0] is int) and is_finite(a[0]) and a[1] is Array and a[2] is Array: _smite(p, a[0], a[1], a[2])
		"smitten_as": if a.size() > 1 and a[0] is int and a[1] in ["", "parry"]: _answered(p, a[0], a[1] == "parry")
		_: return false
	return true
func _smite(p: Sim.P, yaw: float, peers: Array, ids: Array) -> void:
	if not s.economy.has_gear(p, "jawbone") or p.dead > 0.0 or not (_afoot(p) or p.on > 0 and not s.harm.safe(p)) or s.time - _swung.get(p.peer, -1e9) < J.time - 0.101: return   # a tenth of a second for the line
	_swung[p.peer] = s.time; s.happen("swung", p.name, [yaw]); var f := Vector2(-sin(yaw), -cos(yaw)); var o := p.p2()
	var w := {by = p.name, smote = [], turned = [], t = 0.0, back = false, hold = true}; _swings.append(w)   # who plays where the world is kept answers at once, before the others are struck
	if SimSeats.stands(p.on, p.seat): for q: Sim.P in s.players.values():   # from a seat only raiders are struck
		if s.may_prank(p, q) and _afoot(q) and s.time >= _rest.get(q.peer, 0.0) and not s.parts.carry.weary(q) and _meets(o, f, q.p2(), q.peer in peers) and (s.trust or s.fac.wall(p.pos, q.pos, false) == null): _strike(p, q, way_of(o, f, q.p2()), w)
	w.hold = false; _said(w)
	for e: Sim.Ent in s.ents.values(): if SimFight.on_foot(e) and _meets(o, f, e.pos.move_toward(o, Data.ENEMIES[e.sub].get("girth", 0.0)), e.id in ids):
			if Data.ENEMIES[e.sub].get("captain", false): s.fight.hurt_enemy(e, J.harm, p.peer)   # nobody throws such a one
			else: _throw(p, e, way_of(o, f, e.pos))
func _afoot(p: Sim.P) -> bool: return p.vehicle == 0 and p.worm == 0 and SimSeats.stands(p.on, p.seat) and not s.harm.safe(p)
func _meets(o: Vector2, f: Vector2, at: Vector2, named: bool) -> bool: return named and o.distance_to(at) < FAR if s.trust else o.distance_to(at) <= J.reach and f.dot(way_of(o, f, at)) >= J.arc
## From one to the other, or where the striker looks when both stand in one place.
static func way_of(o: Vector2, f: Vector2, at: Vector2) -> Vector2: return f if o.distance_to(at) < 0.1 else o.direction_to(at)

# ---------------------------------------------------------------- friends
func _strike(p: Sim.P, q: Sim.P, dir: Vector2, w: Dictionary) -> void:
	_rest[q.peer] = s.time + J.rest; s.parts.carry.count(q)
	if s.trust: _open[q.peer] = {by = p.peer, dir = dir, t = J.answer, swing = w}; _send(q, p, dir, false); return
	if q.block and q.block_t < 0.28 and absf(angle_difference(q.yaw, atan2(dir.x, dir.y))) < 1.3: _parried(p, q, dir, w)
	else: _send(q, p, dir, false); _flew(q, p, w.smote)
func _answered(q: Sim.P, by: int, parried: bool) -> void:
	var o: Dictionary = _open.get(q.peer, {}); if not o or o.by != by: return
	_open.erase(q.peer); var p: Sim.P = s.players.get(by); if p == null or not s.may_prank(p, q): return
	var w: Dictionary = o.swing; if not _swings.any(func(l): return is_same(l, w)): w.t = 0.0; _swings.append(w)   # the others have been spoken of already
	if parried: _parried(p, q, o.dir, w)
	else: _flew(q, p, w.smote)
	_said(w)
## However many turn one swing, whoever struck flies once.
func _parried(p: Sim.P, q: Sim.P, dir: Vector2, w: Dictionary) -> void:
	if not w.back and not _afoot(p): return
	s.fx_others("parry", q.pos, 0, q.peer); w.turned.append(q.name); if w.back: return
	w.back = true; s.parts.carry.count(p); _send(p, q, -dir, true); _flew(p, q, [])
## `back`: turned upon who struck. That is not parried again, nor answered.
func _send(who: Sim.P, by: Sim.P, dir: Vector2, back: bool) -> void: s.emit.call("smitten", [by.peer, by.p2(), Vector3(dir.x * J.out, J.up, dir.y * J.out), back], who.peer)
## Everybody else sees the blow, and the Tower of Babel remembers whose it was, should they land in a stream. Whoever has climbed on
## something before their answer was here did not fly, and nothing is said. `names`: where to note theirs for the line.
func _flew(who: Sim.P, by: Sim.P, struck: Array) -> void:
	if not _afoot(who): return
	s.seats.holder_gone(-who.peer); s.parts.carry.blame[who.peer] = [by.name, s.time]; struck.append(who.name); s.fx_others("smite", who.pos, who.peer, by.peer); s.happen("smote", by.name, [who.name])
## One swing is one line, whoever it met. Online their machines answer one after the other, so it waits for them, but not for long.
func _said(w: Dictionary) -> void:
	if w.hold or w.t < GATHER - 0.001 and _open.values().any(func(o): return is_same(o.swing, w)): return
	if w.smote: s.toast("%s smote %s with the jawbone of an ass." % [w.by, names(w.smote)])
	if w.turned: s.toast("%s turned the jawbone upon %s." % [names(w.turned), w.by])
	w.smote = []; w.turned = []; _swings = _swings.filter(func(l): return not is_same(l, w))

# ---------------------------------------------------------------- raiders
func _throw(p: Sim.P, e: Sim.Ent, dir: Vector2) -> void:
	s.fight.hurt_enemy(e, J.harm, p.peer); if e.hp <= 0.0 or e.sub == "works": return
	var way := path(s.terrain, s.fac, e.pos, dir, J.heavy if SimFight.steadfast(e.sub) else J.throw); e.state = "thrown"; e.t = 0.0; e.from = e.pos; e.to = way[0]; _flying[e.id] = [way[1], p.peer]
## How far something thrown gets: [the last free place, does anything stand behind it].
static func path(terrain: Terrain, fac: Factory, from: Vector2, dir: Vector2, metres: float) -> Array:
	var at := from; var n := ceili(metres / 0.3 - 0.001)
	for i in n:
		var next := from + dir * minf((i + 1) * 0.3, metres); if next.length() > 1300.0: break
		var a := terrain.at(at); var b := terrain.at(next); var there := fac.at(Factory.tile(b)); if there and not Factory.low(there) or fac.wall(a, b, false) or not KeepWalls.clear(terrain, a, next): return [at, true]
		at = next
	return [at, false]

## For how long yet no jawbone strikes them, so that nobody is shown a blow that never came.
func state() -> Dictionary:
	var l := _rest.keys().filter(func(k): return _rest[k] > s.time + 0.001).map(func(k): return [k, _rest[k] - s.time]); return {rest = l} if l else {}

func tick(dt: float) -> void:
	for k: int in _open.keys():
		var o: Dictionary = _open[k]; o.t -= dt; var p: Sim.P = s.players.get(o.by); if o.t <= 0.0 or p == null or not s.may_prank(p, s.players[k]): _open.erase(k)
	for w: Dictionary in _swings.duplicate(): w.t += dt if w.smote or w.turned else 0.0; _said(w)
	for eid: int in _flying.keys():
		var e: Sim.Ent = s.ents.get(eid); if e == null or e.state != "thrown": _flying.erase(eid); continue
		e.t += dt; e.pos = e.from.lerp(e.to, minf(e.t / J.air, 1.0)); if e.t < J.air - 0.001: continue
		var hit: Array = _flying[eid]; _flying.erase(eid); e.pos = e.to; e.state = "walk"; e.cd = maxf(e.cd, 0.8)
		if hit[0]: SimFight.reel(e, false, s.time); s.fx("bash", s.terrain.at(e.pos) + Vector3.UP, e.id); s.fight.hurt_enemy(e, J.wall, hit[1] if s.players.has(hit[1]) else 0)
func left(p: Sim.P) -> void:
	for d: Dictionary in [_swung, _rest, _open]: d.erase(p.peer)
	for k: int in _open.keys(): if _open[k].by == p.peer: _open.erase(k)
