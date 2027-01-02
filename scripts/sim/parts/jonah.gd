extends Part
## A serpent swallows somebody whole instead of biting, when a friend is there who can get them out again: the first time in a world, then
## every second time. Their seats are those from BELLY on. Their own machine judges whether they rolled out of it.

const J := Data.JONAH; const BITE := 85.0; const ONE := 4.0; const ANSWER := 3.0   ## BITE: a blow as large as this comes from its jaws. ONE: seconds in which the same serpent's blows are one bite. ANSWER: seconds a machine has to say `gulped`
const WAYS := [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, PI]   ## where it coughs somebody to, from straight ahead on
var bites := 0      ## how often one swallowed or hurt somebody who had a friend there. Even: the next one swallows
var _turn := {}     ## the last bite: {id, t, swallow, told: is it in `bites`}
var _asked := {}    ## [peer, serpent id] -> [when, which bite]: their machine has not said yet that it got them
var _bitten := {}   ## peer -> [where the blow came from, which bite]: counts once it has hurt them
var _full := {}     ## serpent id -> {left, at, moved, harm, horns}: seconds yet, where it stays, is that a new place, damage since, horn id -> its timer a tick ago
var _grace := {}    ## peer -> until when no serpent hurts them
var _beat := {}     ## peer -> when they last struck the wall
var _none := 0.0    ## seconds since the last living player outside a belly was gone: nobody can help any more

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"gulped": if a and a[0] is int: _gulped(p, a[0])
		"writhe": if s.seats.in_belly(p) and s.time - _beat.get(p.peer, -1e9) > J.blow - 0.001: _beat[p.peer] = s.time; s.emit.call("writhe", [p.on, p.peer], 0)
		"cough": if a and a[0] is int and p.worm == a[0]: out(p.worm, "rider")   # their machine counted the kneeling
		_: return false
	return true

# ---------------------------------------------------------------- in
func full(eid: int) -> bool: return _full.has(eid)
## Whom it swallowed. Those who ride on its back are held by it too.
func _inside(eid: int) -> Array: return s.seats.held_by(eid).filter(func(p): return SimSeats.inner(p.seat))
func spare(p: Sim.P, n: float, e: Sim.Ent) -> float:
	if s.time < _grace.get(p.peer, 0.0) - 0.001: return 0.0
	return 0.0 if n >= BITE and _takes(p, e, s.jaws.maw(e)) else n
## Out of a vehicle that it cast down. False: it does not swallow them.
func sweep(p: Sim.P, e: Sim.Ent) -> bool: return _takes(p, e, 0.0)
## The serpent of the bells takes nobody, that would be a cheap prank, and none takes anybody out of a game.
func _may(p: Sim.P, e: Sim.Ent) -> bool: return e.home == 0 and p.dead <= 0.0 and s.afoot(p) and s.has_friend(p) and not s.harm.safe(p) and not s.parts.games.plays(p)
## True: this blow is no bite. `reach`: 0 if there is no way to roll out of it.
func _takes(p: Sim.P, e: Sim.Ent, reach: float) -> bool:
	if not _may(p, e): return false
	if _turn.get("id", 0) != e.id or s.time - _turn.t > ONE: _turn = {id = e.id, t = s.time, swallow = bites % 2 == 0, told = false}
	var k := [p.peer, e.id]; if _waits(k): return true   # swept from a harvester, and now on foot before it
	if not _turn.swallow or _inside(e.id).size() + _asked.keys().filter(func(o): return o[1] == e.id and _waits(o)).size() >= J.places: _bitten[p.peer] = [e.pos, _turn]; return false
	if s.trust: _asked[k] = [s.time, _turn]; s.emit.call("gulp", [e.id, reach, s.time, e.pos], p.peer)
	elif reach == 0.0 or p.dodge <= 0.0: _swallow(p, e, _turn)
	return true
func _waits(k: Array) -> bool: return _asked.has(k) and s.time - _asked[k][0] < ANSWER + 0.001
func _gulped(p: Sim.P, eid: int) -> void:
	var k := [p.peer, eid]; var e: Sim.Ent = s.ents.get(eid); if not _waits(k): return
	var bite: Dictionary = _asked[k][1]; _asked.erase(k); if e and _may(p, e): _swallow(p, e, bite)
func _swallow(p: Sim.P, e: Sim.Ent, bite: Dictionary) -> void:
	var taken := _inside(e.id).map(func(o): return o.seat); var seat: int = J.seat; while seat in taken: seat += 1
	s.seats.holder_gone(-p.peer); if not s.seats.hold(p, e.id, seat): return
	if not _full.has(e.id): _full[e.id] = {left = J.time, at = e.pos, moved = false, harm = 0.0, horns = _horns()}
	_count(bite); s.emit.call("swallowed", [p.peer, e.id], 0); s.happen("swallowed", p.name)
	var horn := "" if s.resting() else " or sound a horn"   # none sounds on the day of rest
	for o: Sim.P in s.players.values(): if not s.seats.in_belly(o): s.toast("%s is swallowed. Wound it%s" % [p.name, horn], "bad", o.peer)   # whoever is in there can do neither
	s.toast("Wait, or friends wound it%s" % horn, "info", p.peer)
func _count(bite: Dictionary) -> void: if not bite.told: bite.told = true; bites += 1
## A blow from there has hurt them. Whoever rolled out of a bite or turned it aside was not bitten.
func struck(p: Sim.P, from: Vector2) -> void:
	var o: Array = _bitten.get(p.peer, []); if o and o[0].is_equal_approx(from): _bitten.erase(p.peer); _count(o[1])
func safe(p: Sim.P) -> bool: return s.seats.in_belly(p)
func left(p: Sim.P) -> void:
	for d: Dictionary in [_bitten, _grace, _beat]: d.erase(p.peer)
	for k: Array in _asked.keys(): if k[0] == p.peer: _asked.erase(k)

# ---------------------------------------------------------------- meanwhile
## It circles where it swallowed them, until somebody gets them out, nobody is left who could, or it is tired of it. When all who live are in
## a belly they wait no longer than somebody alone who fell.
func tick(dt: float) -> void:
	for k: Array in _asked.keys(): if not _waits(k): _asked.erase(k)
	_none = 0.0 if s.players.values().any(func(p): return p.dead <= 0.0 and not s.seats.in_belly(p)) else _none + dt; var nobody := _none > Data.LAZARUS.soon - 0.001
	for eid: int in _full.keys():
		var b: Dictionary = _full[eid]; var e: Sim.Ent = s.ents.get(eid); var l := _inside(eid)
		if e == null or l.is_empty(): _full.erase(eid); _leave(e); continue
		b.left -= dt; if b.left < 0.001 or nobody or l.any(func(p): return not s.has_friend(p)): out(eid, "land"); continue
		var was: Dictionary = b.horns; b.horns = _horns(); if b.horns.keys().any(func(k): return b.horns[k] > was.get(k, 0.0) and s.fac.all[k].center().distance_to(e.pos) <= J.horn): out(eid, "horn"); continue
		if e.state not in ["approach", "leave", "circle"]: continue
		var d: Vector2 = b.at - e.pos; var next := e.pos + Vector2(-sin(e.yaw), -cos(e.yaw)); var away := d.length() > J.near
		var rock := s.terrain.is_rock(e.pos.x, e.pos.y); if not rock: b.moved = false
		if (rock or away and s.terrain.is_rock(next.x, next.y)) and not b.moved: b.at = _field(e.pos); b.moved = true; d = b.at - e.pos; away = false   # let go of at the plateau: from now on it stays on the nearest grass, where they can get at it
		if rock:   # it cannot circle there, so it dives
			if e.state != "leave": e.state = "leave"; e.t = 0.0
			e.t = minf(e.t, 6.0); e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 3.0); continue
		if e.state != "circle": e.state = "circle"; e.t = 0.0
		if e.t > 10.0: e.t -= 1.0   # a whole second, so that whoever stands in its way is hurt as often as ever
		if away: e.yaw = rotate_toward(e.yaw, atan2(-d.x, -d.y), dt * 1.2)
## The nearest grass wide enough to circle on.
func _field(at: Vector2) -> Vector2:
	for i in 1200: var q := at + Vector2.from_angle(i * 2.4) * sqrt(i) * 5.0; if range(9).all(func(k): var o := q + Vector2.from_angle(k * TAU / 8.0) * 24.0 * float(k < 8); return SimWorms.open_ground(s.terrain, o) and not s.terrain.is_rock(o.x, o.y)): return q
	return at
func _horns() -> Dictionary:
	var r := {}; for b: Factory.B in s.fac.of("thumper"): r[b.id] = b.timer
	return r
## Before a serpent loses `n`.
func hurt(e: Sim.Ent, n: float) -> void:
	if not _full.has(e.id): return
	if e.hp - n <= 0.0: out(e.id, "slain"); return
	_full[e.id].harm += n; if _full[e.id].harm > J.harm - 0.001: out(e.id, "wound")

# ---------------------------------------------------------------- and out
## All whom it swallowed, and it goes. how: wound, horn, rider, slain or land.
func out(eid: int, how: String) -> void:
	var l := _inside(eid); var e: Sim.Ent = s.ents.get(eid); _full.erase(eid); if e == null or l.is_empty(): return
	var f := Vector2(-sin(e.yaw), -cos(e.yaw)); var at := e.pos; var up := 6.9; var flat := sqrt(J.cough * J.cough - up * up)
	if how == "land": at = _dry(s.crawlers.shore(e)); f = e.pos.direction_to(at); up = 4.0; flat = 3.0
	else: for k in [6.0, 4.5, 3.0, 1.5]: if _bars(e.pos, e.pos + f * k) < (2 if s.terrain.is_rock(e.pos.x, e.pos.y) else 1): at = e.pos + f * k; break
	var start := s.terrain.at(at) + Vector3.UP * 3.0; var gone := []
	for p: Sim.P in l:
		var best := 0.0; var least := 99
		for i in WAYS.size():
			var a: float = f.angle() + WAYS[i] + 0.25 * (gone.size() - (l.size() - 1) * 0.5)
			var bar := _bars(at, at + Vector2.from_angle(a) * 9.0); if how == "land": var down := at + Vector2.from_angle(a) * 2.5; bar = 2 if bar == 2 else int(not s.terrain.is_rock(down.x, down.y))   # they are to come down on the rock
			var n := bar * 2 + int(gone.any(func(o): return absf(angle_difference(o, a)) < 0.249)); if n < least: least = n; best = a
		gone.append(best); var v := Vector2.from_angle(best) * flat; s.seats.let_go(p, start); _grace[p.peer] = s.time + J.grace; s.emit.call("coughed", [p.peer, start, Vector3(v.x, up, v.y), how], 0)
	var who := names(l.map(func(p): return p.name)); if how == "land": s.toast("And it vomited out %s upon the dry land." % who, "faith")
	else: s.toast("The serpent coughed up %s" % who, "good")
	for p: Sim.P in l: s.happen("freed", p.name, [how])
	_leave(e)
func _leave(e: Sim.Ent) -> void: if e and e.driver == 0: e.state = "leave"; e.t = 0.0
## What stands between two places: 0 nothing, 1 rock, 2 something built.
func _bars(a: Vector2, b: Vector2) -> int:
	var r := 0; var n := ceili(a.distance_to(b) / 1.5); var was := s.terrain.at(a)
	for i in n:
		var q := s.terrain.at(a.lerp(b, (i + 1.0) / n)); if not _free(q) or s.fac.wall(was, q, false): return 2
		r = maxi(r, int(s.terrain.is_rock(q.x, q.z))); was = q
	return r
func _free(q: Vector3) -> bool: var t := Factory.tile(q); return s.fac.at(t) == null and s.fac.piece(t, 0) == null and s.fac.piece(t, 1) == null
## The nearest bare rock to there.
func _dry(at: Vector2) -> Vector2:
	for i in 200: var q := at + Vector2.from_angle(i * 2.4) * sqrt(i); if s.terrain.is_rock(q.x, q.y) and _free(s.terrain.at(q)): return q
	return at

func keep() -> Dictionary: return {bites = bites} if bites else {}
func take(d: Dictionary) -> void: bites = d.bites if d.get("bites") is int and d.bites > 0 else 0
