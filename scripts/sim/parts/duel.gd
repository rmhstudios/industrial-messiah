class_name Duel extends Part
## Friends who cross blades, see docs/superpowers/specs/2026-12-30-21-strife-design.md section 5. It costs seconds and never progress: a duel
## has health of its own, whoever has none left yields, kneels and stands again. Nothing else of theirs is touched.
## Whoever is struck says on their own machine whether they blocked, parried or were gone, as with the jawbone. Numbers in Data.DUEL.

const D := Data.DUEL
var _in := {}       ## peer -> they have *Blades* on
var offers := {}    ## peer asked -> [peer who asks, seconds left]
var duels := []      ## {a, b, c: Vector2, hp: [a, b], won: [a, b], of, phase: "ready"|"fight"|"kneel", t, lost}
var _open := {}     ## peer struck -> [peer, blow, weapon, seconds left]: their machine has yet to say how it went
var _next := {}     ## peer -> from when their next blow counts
var _again := {}    ## "a b" -> until when the two have met, a second meeting is best of three

func of(peer: int) -> Dictionary:
	for d: Dictionary in duels: if peer in [d.a, d.b]: return d
	return {}
## May the one strike the other, or ask them to? Behind `Sim.may_fight`.
func may(by: Sim.P, on: Sim.P) -> bool: return s.rules.blades and by != on and _in.get(by.peer, false) and _in.get(on.peer, false) and _stands(by) and _stands(on)
func _stands(p: Sim.P) -> bool: return p.dead <= 0.0 and p.vehicle == 0 and p.worm == 0 and p.on == 0
## A raider or a serpent close by: there is better to do, and nobody has lost.
func _troubled(at: Vector2) -> bool: return s.ents.values().any(func(e: Sim.Ent): return e.kind in ["enemy", "worm"] and e.pos.distance_to(at) < D.near)

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"blades": if a.size() > 0 and a[0] is bool: _in[p.peer] = a[0]
		"duel_offer": if a.size() > 0 and a[0] is int: _offer(p, s.players.get(a[0]))
		"duel_take": if a.size() > 0 and a[0] is int: _take(p, a[0])
		"duel_hit": if a.size() > 2 and a[0] is int and a[1] is int and a[2] is int: _hit(p, s.players.get(a[0]), clampi(a[1], 0, 4), Arms.named(a[2]))
		"duel_took": if a.size() > 1 and a[0] is int and a[1] in ["", "block", "parry", "dodge"]: _took(p, a[0], a[1])
		_: return false
	return true
func _offer(p: Sim.P, q: Sim.P) -> void:
	if q == null or not may(p, q) or of(p.peer) or of(q.peer) or p.pos.distance_to(q.pos) > D.ask + D.slack or offers.has(q.peer) or _troubled(p.p2()): return
	offers[q.peer] = [p.peer, D.answer]; _tell()
func _take(q: Sim.P, from: int) -> void:
	var o: Array = offers.get(q.peer, []); var p: Sim.P = s.players.get(from)
	if o.is_empty() or o[0] != from or p == null or not may(p, q) or of(p.peer) or of(q.peer) or p.pos.distance_to(q.pos) > D.ring: return
	offers.erase(q.peer); offers.erase(p.peer); var key := _key(p.peer, q.peer)
	duels.append({a = p.peer, b = q.peer, c = (p.p2() + q.p2()) * 0.5, hp = [D.hp, D.hp], won = [0, 0], of = 3 if s.time < _again.get(key, -1e9) else 1, phase = "ready", t = D.ready, lost = -1}); _tell()
static func _key(a: int, b: int) -> String: return "%d %d" % [mini(a, b), maxi(a, b)]
func _hit(p: Sim.P, q: Sim.P, blow: int, weapon: String) -> void:
	var d := of(p.peer); if q == null or d.is_empty() or d.phase != "fight" or not q.peer in [d.a, d.b] or weapon == "" or not may(p, q) or _open.has(q.peer): return
	var w: Dictionary = Data.WEAPONS[weapon]
	if s.time < _next.get(p.peer, -1e9) or p.pos.distance_to(q.pos) > float(w.reach) + D.slack: return
	_next[p.peer] = s.time + float(w.slow if blow >= 3 else w.gap) * 0.6   # a bad line brings blows in bunches
	if s.trust: _open[q.peer] = [p.peer, blow, weapon, D.wait]; s.emit.call("duel_struck", [p.peer, p.p2(), blow], q.peer); return
	var up := q.block and absf(angle_difference(q.yaw, atan2(-(p.pos.x - q.pos.x), -(p.pos.z - q.pos.z)))) < 1.3
	_land(p, q, blow, weapon, "dodge" if q.dodge > 0.0 else "" if not up else "parry" if q.block_t < 0.28 else "block")
func _took(q: Sim.P, by: int, how: String) -> void:
	var o: Array = _open.get(q.peer, []); if o.is_empty() or o[0] != by: return
	_open.erase(q.peer); var p: Sim.P = s.players.get(by); if p: _land(p, q, o[1], o[2], how)
## Plain numbers for everybody: no tier and no imbuement counts between friends.
func _land(p: Sim.P, q: Sim.P, blow: int, weapon: String, how: String) -> void:
	var d := of(q.peer); if d.is_empty() or d.phase != "fight" or how == "dodge": return
	if how == "parry": _next[p.peer] = s.time + D.parried; s.fx_others("parry", q.pos, 0, q.peer); return
	var n := Arms.hit(weapon, 1, blow) * D.harm; if how == "block": n *= 0.25
	s.fx_others("block" if how == "block" else "hit", q.pos + Vector3.UP * (0.0 if how == "block" else 1.2), 0, q.peer)
	var i := 0 if q.peer == d.a else 1; d.hp[i] = maxf(0.0, d.hp[i] - n)
	if d.hp[i] <= 0.0:
		d.won[1 - i] += 1; d.lost = q.peer; d.phase = "kneel"; d.t = D.kneel; _open.clear()
		if d.won[1 - i] >= (2 if d.of == 3 else 1): s.toast("%s overcame %s with the %s" % [p.name, q.name, Data.WEAPONS[weapon].name])
	_tell()
func _end(d: Dictionary) -> void:
	duels = duels.filter(func(x): return not is_same(x, d)); _again[_key(d.a, d.b)] = s.time + D.again; _open.erase(d.a); _open.erase(d.b); _tell()

func tick(dt: float) -> void:
	for q: int in offers.keys():
		var o: Array = offers[q]; o[1] -= dt; var p: Sim.P = s.players.get(o[0]); var on: Sim.P = s.players.get(q)
		if o[1] <= 0.0 or p == null or on == null or not may(p, on) or _troubled(on.p2()): offers.erase(q); _tell()
	for q: int in _open.keys(): _open[q][3] -= dt; if _open[q][3] <= 0.0: _open.erase(q)
	for d: Dictionary in duels.duplicate():
		var p: Sim.P = s.players.get(d.a); var q: Sim.P = s.players.get(d.b)
		if p == null or q == null or not may(p, q) or _troubled(p.p2()) or _troubled(q.p2()): _end(d); continue
		if d.phase == "kneel":
			d.t -= dt; if d.t > 0.0: continue
			if d.won.max() >= (2 if d.of == 3 else 1): _end(d)
			else: d.hp = [D.hp, D.hp]; d.lost = -1; d.phase = "ready"; d.t = D.ready; _tell()
			continue
		var out: Array = [p, q].filter(func(x: Sim.P): return x.p2().distance_to(d.c) > D.ring * 0.5)
		if out:
			if out.size() == 1: s.toast("%s left the ring before %s" % [out[0].name, (q if out[0] == p else p).name])
			_end(d); continue
		if d.phase == "ready": d.t -= dt; if d.t <= 0.0: d.phase = "fight"; _tell()
func left(p: Sim.P) -> void:
	_in.erase(p.peer); offers.erase(p.peer); _next.erase(p.peer)
	for q: int in offers.keys(): if offers[q][0] == p.peer: offers.erase(q)
	var d := of(p.peer); if d: _end(d)

## Another machine takes over: the duel is off and nobody has lost it, but who has *Blades* on still has.
func luggage(p: Sim.P) -> Dictionary: return {on = true} if _in.get(p.peer, false) else {}
func unpack(p: Sim.P, d: Dictionary) -> void: _in[p.peer] = d.get("on") is bool and d.on
func _tell() -> void: s.emit.call("duel", state(), 0)
func state() -> Dictionary: return {d = duels.duplicate(true), o = offers.duplicate(true)} if duels or offers else {}
