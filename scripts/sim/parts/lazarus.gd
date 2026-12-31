extends Part
## Whoever falls while a friend stands lies where they fell, with their pack. The friend carries them home and calls them forth, or raises
## them on the spot. Alone, or when all have fallen, it is as ever: up in their bed after L.soon, the pack lost.

const L := Data.LAZARUS
var bodies := {}   ## peer -> true
var linen := {}    ## peer who was called forth -> seconds they still wear it

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"wake": if bodies.has(p.peer): shorten(p)
		"bear": var q := _body(p, a); if q: s.parts.carry.lift(p, q, true)
		"call": var q := _body(p, a); if q: _call(p, q)
		_: return false
	return true
## The one they mean, if they are on their own feet beside them or carry them. Not in a game, which takes them away again.
func _body(p: Sim.P, a: Array) -> Sim.P:
	var q: Sim.P = s.players.get(a[0]) if a and a[0] is int and bodies.has(a[0]) else null
	return q if q and p.dead <= 0.0 and Sim.stands(p.on, p.seat) and p.vehicle == 0 and p.worm == 0 and not s.parts.games.plays(p) and (q.on == -p.peer or p.apart(q) <= L.reach + L.slack) else null
## Their machine counted how long they knelt.
func _call(p: Sim.P, q: Sim.P) -> void:
	var by := p if q.on < 0 else q; if by.on == 0 and place(by.p2()) or by.on and s.parts.village.bed_by(by.deck, L.bed + L.slack): raise(q, p, 1); return
	if q.on < 0: return
	if q.on == 0 and s.ents.values().any(func(e): return (Sim.on_foot(e) and e.sub != "works" or e.kind == "worm" and not Brood.ours(e.sub) and e.state in ["emerge", "circle", "leave"]) and e.pos.distance_to(q.p2()) <= L.clear): s.toast("Not while an enemy stands so near", "bad", p.peer); return
	raise(q, p, 2)
## Can somebody who lies there be called forth?
func place(at: Vector2) -> bool:
	var home := s.fac.home(); if home and home.center().distance_to(at) <= L.home + L.slack: return true
	return s.fac.of("bed").any(func(b): return b.center().distance_to(at) <= L.bed + L.slack)

## Somebody fell. False: nobody is left to raise them, nor anybody else who lies.
func lay(p: Sim.P) -> bool:
	if s.has_friend(p): bodies[p.peer] = true; _rest(p); _tell(p); return true
	_give_up(); return false
## On the ground or on the deck, beside whatever is built there. The deck takes them along.
func _rest(p: Sim.P) -> bool:
	if Village.up(p): var was := p.deck; p.deck = s.parts.village.deck.rest(p.deck); p.pos = s.seat_pos(p); return not was.is_equal_approx(p.deck)
	if p.on: return false
	var at := s._unbuilt(p.pos); if Vector2(at.x - p.pos.x, at.z - p.pos.z).length() < 0.01 and absf(at.y - p.pos.y) < (0.01 if s.fac.water == -INF else 0.25): return false   # the flood lifts them all the time
	p.pos = at; return true
func _tell(p: Sim.P) -> void: s.emit.call("laid", [p.peer, p.deck, p.on] if p.on else [p.peer, p.pos], 0)
func _give_up() -> void: for k: int in bodies.keys(): shorten(s.players[k])
## No body any more: up as early as ever, counted from when they fell, and the pack is lost.
func shorten(p: Sim.P) -> void:
	if p.on < 0: s.let_go(p)
	bodies.erase(p.peer); p.pack = {}; p.dead = minf(p.dead, maxf(0.05, L.soon - (L.wait - p.dead)))
func left(p: Sim.P) -> void:
	bodies.erase(p.peer); linen.erase(p.peer); if not s.has_friend(p): _give_up()

func luggage(p: Sim.P) -> Dictionary: return {linen = linen[p.peer]} if linen.has(p.peer) else {}
func unpack(p: Sim.P, d: Dictionary) -> void: var t := Passing.num(d.get("linen"), 0.0, L.linen, 0.0); if t > 0.0: linen[p.peer] = t

## how: 1 called forth, with the whole pack, 2 where they fell, with half of it.
func raise(who: Sim.P, by: Sim.P, how: int) -> void:
	if who.on < 0: var p: Sim.P = s.players[-who.on]; if not s.parts.village.set_down(who, p): s.let_go(who, _before(p))
	if how == 2: for k in who.pack.keys(): who.pack[k] = floori(who.pack[k] * L.share); if who.pack[k] == 0: who.pack.erase(k)
	who.dead = 0.0; who.hp = L.hp if how == 1 else L.hp_here; who.water = maxf(50.0, who.water); who.parched = 0; s.emit.call("spawn", who.pos, who.peer); if who.on: s.emit.call("aboard", [who.on, who.deck], who.peer)
	if how == 1: linen[who.peer] = L.linen; s.toast("%s, come forth." % who.name, "faith")
	else: s.toast("%s raised %s up" % [by.name, who.name], "good")
	s.happen("called", by.name, [who.name]); risen(who, how, by.peer)
## They are up, by whomever. how 0: in their bed.
func risen(p: Sim.P, how := 0, by := 0) -> void: bodies.erase(p.peer); s.emit.call("risen", [p.peer, how, by], 0); s.happen("rose", p.name); if how == 0: s.parts.years.woke(p)
## One step ahead of whoever carries, or where they stand if there is no room.
func _before(p: Sim.P) -> Vector3:
	var q := p.pos + Vector3(-sin(p.yaw), 0.0, -cos(p.yaw)); var b := s.fac.at(Factory.tile(q)); return s.ground(p.pos if b and not Factory.low(b) or s.fac.wall(p.pos, q, false) else q)

func tick(dt: float) -> void:
	for k: int in linen.keys(): linen[k] -= dt; if linen[k] < 0.001: linen.erase(k)
	for k: int in bodies:
		var p: Sim.P = s.players[k]; if p.on >= 0 and _rest(p): _tell(p)   # somebody built there, or took away the floor
func state() -> Dictionary: return {bodies = bodies.keys(), linen = linen.duplicate()} if bodies or linen else {}
