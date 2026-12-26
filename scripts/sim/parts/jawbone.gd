class_name Jawbone extends Part
## The jawbone of an ass sends friends and raiders flying. A friend loses nothing by it: their own machine judges whether they parried,
## and flies them. A raider comes to harm at what stands in the way, and that never does.

const J := Data.JAWBONE; const FAR := 14.0   ## FAR: metres at which the host still believes the striker's machine, on a slow line
var _swung := {}    ## peer -> when they last swung
var _rest := {}     ## peer -> until when no jawbone strikes them, on top of what all pranks share, see `weary` in the part `carry`
var _open := {}     ## peer who was struck -> {by, dir, t}: their machine has t seconds left to say how it went
var _flying := {}   ## id of a raider in the air -> [does something stand in their way, peer who struck them]

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"smite": if a.size() > 2 and (a[0] is float or a[0] is int) and is_finite(a[0]) and a[1] is Array and a[2] is Array: _smite(p, a[0], a[1], a[2])
		"smitten_as": if a.size() > 1 and a[0] is int and a[1] in ["", "parry"]: _answered(p, a[0], a[1] == "parry")
		_: return false
	return true
func _smite(p: Sim.P, yaw: float, peers: Array, ids: Array) -> void:
	if not s.has_gear(p, "jawbone") or p.dead > 0.0 or not _afoot(p) or s._safe(p) or s.time - _swung.get(p.peer, -1e9) < J.time - 0.101: return   # a tenth of a second for the line
	_swung[p.peer] = s.time; s.happen("swung", p.name, [yaw]); var f := Vector2(-sin(yaw), -cos(yaw)); var o := p.p2()
	for q: Sim.P in s.players.values():
		if s.may_prank(p, q) and _afoot(q) and not s._safe(q) and s.time >= _rest.get(q.peer, 0.0) and not s.parts.carry.weary(q) and _meets(o, f, q.p2(), q.peer in peers) and (s.trust or s.fac.wall(p.pos, q.pos, false) == null): _strike(p, q, _way(o, f, q.p2()))
	for e: Sim.Ent in s.ents.values(): if e.kind == "enemy" and _meets(o, f, e.pos, e.id in ids): _throw(p, e, _way(o, f, e.pos))
static func _afoot(p: Sim.P) -> bool: return p.vehicle == 0 and p.worm == 0 and p.on == 0
func _meets(o: Vector2, f: Vector2, at: Vector2, named: bool) -> bool: return named and o.distance_to(at) < FAR if s.trust else o.distance_to(at) <= J.reach and f.dot(_way(o, f, at)) >= J.arc
## From one to the other, or where the striker looks when both stand in one place.
static func _way(o: Vector2, f: Vector2, at: Vector2) -> Vector2: return f if o.distance_to(at) < 0.1 else o.direction_to(at)

# ---------------------------------------------------------------- friends
func _strike(p: Sim.P, q: Sim.P, dir: Vector2) -> void:
	_rest[q.peer] = s.time + J.rest; s.parts.carry.count(q)
	if s.trust: _open[q.peer] = {by = p.peer, dir = dir, t = J.answer}; _send(q, p, dir, false); return
	if q.block and q.block_t < 0.28 and absf(angle_difference(q.yaw, atan2(dir.x, dir.y))) < 1.3: _parried(p, q, dir)
	else: _send(q, p, dir, false); _flew(q, p, "%s smote %s with the jawbone of an ass.")
func _answered(q: Sim.P, by: int, parried: bool) -> void:
	var o: Dictionary = _open.get(q.peer, {}); if not o or o.by != by: return
	_open.erase(q.peer); var p: Sim.P = s.players.get(by); if p == null or not s.may_prank(p, q): return
	if parried: _parried(p, q, o.dir)
	else: _flew(q, p, "%s smote %s with the jawbone of an ass.")
func _parried(p: Sim.P, q: Sim.P, dir: Vector2) -> void: s.parts.carry.count(p); _send(p, q, -dir, true); s.fx_others("parry", q.pos, 0, q.peer); _flew(p, q, "%s turned the jawbone upon %s.")
## `back`: turned upon who struck. That is not parried again, nor answered.
func _send(who: Sim.P, by: Sim.P, dir: Vector2, back: bool) -> void: s.emit.call("smitten", [by.peer, by.p2(), Vector3(dir.x * J.out, J.up, dir.y * J.out), back], who.peer)
## Everybody reads who did it, and the Tower of Babel remembers it, should they land in a stream.
func _flew(who: Sim.P, by: Sim.P, line: String) -> void:
	s.holder_gone(-who.peer); s.parts.carry.blame[who.peer] = [by.name, s.time]; s.toast(line % [by.name, who.name]); s.happen("smote", by.name, [who.name])

# ---------------------------------------------------------------- raiders
func _throw(p: Sim.P, e: Sim.Ent, dir: Vector2) -> void:
	s.hurt_enemy(e, J.harm, p.peer); if e.hp <= 0.0: return
	var way := path(s.terrain, s.fac, e.pos, dir, J.heavy if e.sub == "champion" else J.throw); e.state = "thrown"; e.t = 0.0; e.from = e.pos; e.to = way[0]; _flying[e.id] = [way[1], p.peer]
## How far something thrown gets: [the last free place, does anything stand behind it].
static func path(terrain: Terrain, fac: Factory, from: Vector2, dir: Vector2, metres: float) -> Array:
	var at := from; var n := ceili(metres / 0.3 - 0.001)
	for i in n:
		var next := from + dir * minf((i + 1) * 0.3, metres); if next.length() > 1300.0: break
		var a := terrain.at(at); var b := terrain.at(next); var there := fac.at(Factory.tile(b)); if there and not Factory.beltlike(there) or fac.wall(a, b, false): return [at, true]
		at = next
	return [at, false]

func tick(dt: float) -> void:
	for k: int in _open.keys():
		var o: Dictionary = _open[k]; o.t -= dt; var p: Sim.P = s.players.get(o.by); if o.t <= 0.0 or p == null or not s.may_prank(p, s.players[k]): _open.erase(k)
	for id: int in _flying.keys():
		var e: Sim.Ent = s.ents.get(id); if e == null or e.state != "thrown": _flying.erase(id); continue
		e.t += dt; e.pos = e.from.lerp(e.to, minf(e.t / J.air, 1.0)); if e.t < J.air - 0.001: continue
		var hit: Array = _flying[id]; _flying.erase(id); e.pos = e.to; e.state = "walk"; e.cd = maxf(e.cd, 0.8)
		if hit[0]: e.state = "stagger"; e.t = 0.0; s.hurt_enemy(e, J.wall, hit[1] if s.players.has(hit[1]) else 0)
func left(p: Sim.P) -> void:
	for d: Dictionary in [_swung, _rest, _open]: d.erase(p.peer)
	for k: int in _open.keys(): if _open[k].by == p.peer: _open.erase(k)
