class_name Wings extends Part
## The silver dove and the great eagle: how they are bought, what the claws of an eagle hold, how it falls, and the dove's way home. Where a bird
## flies says its pilot's machine, as with every vehicle. Whoever hangs in the claws is out of everybody's reach but the ground's, see `SimFight.on_foot`.

const C := Data.CLAWS
const SLACK := 20.0   ## metres more that the host allows where the pilot's machine judges: at 75 m/s a slow line is that long
const HERE := 45.0    ## metres from home at which a dove is there already
var claws := {}       ## id of an eagle -> id of a raider, or minus the peer of a friend
var _by := {}         ## the same eagle -> peer who seized them
var _way := {}        ## id of an eagle somebody flies -> [where it was in the last tick, m/s since the one before]
var _falls := {}      ## id of a raider in the air -> {v: m/s, top: height it was let go at, by: peer}
var _alone := {}      ## id of a dove -> seconds in which nobody was near
var _told := {}       ## [pilot, friend] -> when everybody last read it

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"dove", "eagle": s.shop.buy_flyer(p, act, Data.BIRDS[act], Data.BIRDS[act].name.to_lower())
		"seize": if a and a[0] is int and may(s, p, a[0]): _seize(p, s.ents[p.vehicle], a[0])
		"loose": var e := _flown(s, p); if e: open(e, p.peer, a[0] if a and a[0] is Vector3 else Vector3.INF)
		_: return false
	return true
## The eagle somebody flies, or null.
static func _flown(sim: Sim, p: Sim.P) -> Sim.Ent: var e: Sim.Ent = sim.ents.get(p.vehicle); return e if e and e.kind == "eagle" and e.driver == p.peer else null

# ---------------------------------------------------------------- the claws
static func grip(e: Sim.Ent) -> Vector3: return Vector3(e.pos.x, e.y + C.grip, e.pos.y)
## Where the feet are of who hangs there. Never under the ground, also while the eagle stands.
func hangs(e: Sim.Ent) -> Vector3: var g := grip(e); return Vector3(g.x, maxf(g.y - C.hang, s.terrain.height(g.x, g.z)), g.z)
## Can their eagle seize this raider, or this friend by minus their peer? One at a time, and only who stands on their own feet: neither who flies
## already, nor out of another's claws. A champion is too heavy.
static func may(sim: Sim, p: Sim.P, eid: int) -> bool:
	var e := _flown(sim, p); if e == null or p.dead > 0.0 or sim.parts.wings.claws.has(e.id): return false
	var at: Vector3
	if eid < 0:
		var q: Sim.P = sim.players.get(-eid); if q == null or not sim.may_prank(p, q) or q.on or not sim.afoot(q) or sim.harm.safe(q) or sim.parts.games.plays(q) or sim.parts.carry.weary(q): return false
		at = q.pos
	else:
		var o: Sim.Ent = sim.ents.get(eid); if o == null or not SimFight.on_foot(o) or o.state == "thrown" or SimFight.steadfast(o.sub): return false
		at = sim.terrain.at(o.pos)
	return grip(e).distance_to(at + Vector3.UP) <= C.reach + (SLACK if sim.trust else 0.0)
func _seize(p: Sim.P, e: Sim.Ent, eid: int) -> void:
	if eid < 0:
		var q: Sim.P = s.players[-eid]; if not s.seats.hold(q, e.id, C.seat): return
		s.seats.holder_gone(-q.peer); s.parts.carry.count(q); s.parts.carry.blame[q.peer] = [p.name, s.time]; s.emit.call("borne", [q.peer, p.peer], 0); _tell(p, q)
	else: var o: Sim.Ent = s.ents[eid]; o.state = "seized"; o.home = e.id; o.t = 0.0
	claws[e.id] = eid; _by[e.id] = p.peer; _carry(e, eid); s.ach("eagle", p.peer)
## Once for each prank, not each time they are picked up again before it is over.
func _tell(p: Sim.P, q: Sim.P) -> void:
	var k := [p.peer, q.peer]; if s.time - _told.get(k, -1e9) < Data.CARRY.rest: return
	_told[k] = s.time; s.toast("%s bore %s away on eagles' wings." % [p.name, q.name]); s.happen("borne", p.name, [q.name])
func _carry(e: Sim.Ent, eid: int) -> void:
	var o: Sim.Ent = s.ents.get(eid); if o == null: return
	var at := hangs(e); o.pos = Vector2(at.x, at.z); o.y = at.y; o.yaw = e.yaw
## Lets go of whatever it holds. `v`: m/s it goes on with. Whoever does not say so, or nonsense, gets what the host has seen of its flight.
func open(e: Sim.Ent, by := 0, v := Vector3.INF) -> void:
	if not claws.has(e.id): return
	var eid: int = claws[e.id]; if by == 0: by = _by[e.id]
	claws.erase(e.id); _by.erase(e.id); if not v.is_finite(): v = _way.get(e.id, [null, Vector3.ZERO])[1]
	var most: float = Data.BIRDS.eagle.stoop; var flat := Vector2(v.x, v.z).limit_length(most); v = Vector3(flat.x, clampf(v.y, -most, Data.BIRDS.eagle.climb), flat.y)
	if eid > 0:
		var o: Sim.Ent = s.ents.get(eid); if o and o.state == "seized" and o.home == e.id: _carry(e, eid); _drop(o, by, v)
		return
	var q: Sim.P = s.players.get(-eid); if q == null or q.on != e.id or q.seat != C.seat: return
	var p: Sim.P = s.players.get(by); if p: s.parts.carry.blame[q.peer] = [p.name, s.time]
	s.seats.let_go(q, hangs(e)); s.emit.call("flung", [v, by], q.peer)   # their own machine flies them, and no fall hurts anybody

# ---------------------------------------------------------------- the fall of a raider
func _drop(o: Sim.Ent, by: int, v: Vector3) -> void:
	var low := s.terrain.height(o.pos.x, o.pos.y); o.y = maxf(o.y, low) if is_finite(o.y) else low
	o.home = 0; o.t = 0.0; _falls[o.id] = {v = Vector3(v.x, 0.0, v.z), top = o.y, by = by}
## One step of it: [where, m/s, does it stand]. Something built stops it if it is not yet over it, then it comes down before it.
static func fall(terrain: Terrain, fac: Factory, at: Vector3, v: Vector3, dt: float) -> Array:
	v.y -= C.fall * dt; var step := v * dt; var n := maxi(1, ceili(step.length() / 0.3)); step /= n
	for i in n:
		var next := at + step
		if absf(next.x) > 985.0 or absf(next.z) > 985.0 or next.y < top(terrain, fac, next) - 0.5 and _built(fac, next) or fac.wall(at, next, false): v = Vector3(0, v.y, 0); step = Vector3(0, step.y, 0); next = at + step
		at = next; var low := top(terrain, fac, at); if at.y <= low: return [Vector3(at.x, low, at.z), Vector3.ZERO, true]
	return [at, v, false]
static func _built(fac: Factory, at: Vector3) -> bool: var b := fac.at(Factory.tile(at)); return b != null and not Factory.low(b)
## What somebody who falls there comes down on: the ground, a machine, or a roof if they are not under it already.
static func top(terrain: Terrain, fac: Factory, at: Vector3) -> float:
	var y := terrain.height(at.x, at.z); var t := Factory.tile(at); if _built(fac, at): var b := fac.at(t); y = maxf(y, fac.base_y(b.type, b.pos) + Data.TOP.get(b.type, 2.0))
	var r := fac.piece(t, 1); return maxf(y, r.level + Data.ROOM_H) if r and at.y > r.level + Data.ROOM_H - 1.0 else y
## The nearest ground to there with nothing on it: nobody stays on a machine or a roof, nor in a room whose roof held them.
func _ground(at: Vector3) -> Vector2:
	for i in 600: var q := Vector2(at.x, at.z) + Vector2.from_angle(i * 2.4) * sqrt(i) * 0.8; var u := Vector3(q.x, 0, q.y); if not _built(s.fac, u) and s.fac.piece(Factory.tile(u), 1) == null: return q
	return Vector2(at.x, at.z)
func _down(o: Sim.Ent, d: Dictionary, at: Vector3) -> void:
	o.pos = _ground(at); o.y = 0.0; o.state = "stagger"; o.t = 0.0; o.cd = maxf(o.cd, 0.8)
	var harm: float = maxf(0.0, d.top - at.y - C.soft) * C.harm; if harm <= 0.0: return
	s.fx("bash", s.terrain.at(o.pos) + Vector3.UP, o.id); s.fight.hurt_enemy(o, harm, d.by if s.players.has(d.by) else 0)

func tick(dt: float) -> void:
	for e: Sim.Ent in s.ents.values():
		if e.kind != "eagle": continue
		if e.driver == 0: _way.erase(e.id); continue
		var at := Vector3(e.pos.x, e.y, e.pos.y); var was: Array = _way.get(e.id, [at]); _way[e.id] = [at, (at - was[0]) / dt]
	for eid: int in _way.keys(): if not s.ents.has(eid): _way.erase(eid)
	for eid: int in claws.keys(): _hold(eid)
	for eid: int in _falls.keys():
		var o: Sim.Ent = s.ents.get(eid); if o == null or o.state != "seized": _falls.erase(eid); continue
		var d: Dictionary = _falls[eid]; o.t += dt; var r := fall(s.terrain, s.fac, Vector3(o.pos.x, o.y, o.pos.y), d.v, dt); o.pos = Vector2(r[0].x, r[0].z); o.y = r[0].y; d.v = r[1]
		if r[2]: _falls.erase(eid); _down(o, d, r[0])
## Nobody hangs in the claws of a bird that nobody flies, nor does anybody who will not have it, or has hung there long enough.
func _hold(eid: int) -> void:
	var held: int = claws[eid]; var e: Sim.Ent = s.ents.get(eid); var p: Sim.P = s.players.get(e.driver) if e else null
	if held > 0:
		var o: Sim.Ent = s.ents.get(held); var has := o != null and o.state == "seized" and o.home == eid
		if e and has and p: _carry(e, held); return
		if e and has: open(e); return
		if has: _drop(o, _by[eid], Vector3.ZERO)
	elif e:
		var q: Sim.P = s.players.get(-held)
		if q and q.on == eid and q.seat == C.seat:
			if p == null or not s.may_prank(p, q) or s.parts.carry.weary(q): open(e)
			elif s.parts.carry.chain.has(q.peer): s.parts.carry.chain[q.peer][2] = s.time   # it goes on for as long as they hang there
			if claws.has(eid): return
	claws.erase(eid); _by.erase(eid)   # they let go themselves, fell or went, the raid is over, or the eagle is gone

# ---------------------------------------------------------------- the dove returns
func second() -> void:
	for eid: int in _alone.keys(): if not s.ents.has(eid): _alone.erase(eid)
	for e: Sim.Ent in s.ents.values():
		if e.kind == "dove": _wait(e)
		elif e.kind == "enemy" and e.state == "seized" and not _falls.has(e.id) and not e.id in claws.values(): _drop(e, 0, Vector3.ZERO)   # whatever went wrong, nobody hangs in the air for ever
	for k: Array in _told.keys(): if s.time - _told[k] >= Data.CARRY.rest: _told.erase(k)
func _wait(e: Sim.Ent) -> void:
	if e.driver or e.state != "idle" or s.ending() or s.mod("flight") <= 0.0 or s.players.values().any(func(p): return p.p2().distance_to(e.pos) <= Data.DOVE.near): _alone.erase(e.id); return
	_alone[e.id] = _alone.get(e.id, 0.0) + 1.0; if _alone[e.id] < Data.DOVE.home: return
	_alone.erase(e.id); var to := _nest(e); if to.is_finite(): e.state = "land"; e.to = to
## Where it goes: the nearest nest with room in its bowl, or somewhere at home. INF: it is there.
func _nest(e: Sim.Ent) -> Vector2:
	var there := s.building_at(e.pos); if there and there.type == "nest": return Vector2.INF
	var best: Factory.B = null; for b: Factory.B in s.fac.of("nest"): if s.shop.room_on(b, e) and (best == null or b.center().distance_to(e.pos) < best.center().distance_to(e.pos)): best = b
	if best: return best.center()
	return Vector2.INF if e.pos.distance_to(s.home()) < HERE else s.vehicles.apron(s.home() + Vector2(18, -18))

func left(p: Sim.P) -> void: for k: Array in _told.keys(): if p.peer in k: _told.erase(k)
func state() -> Dictionary: return {claws = claws.duplicate()} if claws else {}
