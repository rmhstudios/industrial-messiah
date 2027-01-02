extends Part
## Who carries whom and for how long, who threw whom, and what the Tower of Babel pays for a friend. A carried person sits on seat 0 of
## minus the carrier's peer, or on seat HELPED if it is help. Refusals say nothing: the asker's own picture falls back by itself.

const C := Data.CARRY; const NEAR := 4.0   ## NEAR: metres from the carrier within which somebody is thrown from or set down
## peer -> [first lift or blow, kicks, when they were last on a shoulder or struck, does it count for `row`]. Lifted or struck again within C.rest
## is still the same prank, whoever does it, or two friends could keep a third in the air for ever. Its C.most run on from the first, except while
## help carries them. `weary` and `count` are for every part that takes somebody's body from them for fun, so that all of them share one measure.
var chain := {}
var rest := {}    ## peer -> until when nobody lifts them
var row := {}     ## peer -> [pranks one after the other, when the rest after the last one ends]. Each makes the next rest twice as long, up to C.longest, until C.forgive seconds are over in peace. For whoever plays its clock stands still, and `rest` is what counts in the game
var away := {}    ## who went with some of that left, by `_name` -> [until when they rest, pranks, when that rest ends]
var blame := {}   ## peer -> [name of whoever threw, smote or set them down last, when]
var gone := {}    ## peer who was sold -> when they come down again
var told := {}    ## [carrier, carried] -> when everybody last read it
var paid := {}    ## id of their machine, or name without one -> when the Tower last paid for them. Neither coming back nor another name makes anybody new

func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"lift": var q: Sim.P = s.players.get(a[0]) if a and a[0] is int else null; if q: lift(p, q)
		"kick": if p.on < 0 and p.seat == 0: _kick(p)
		"throw":
			if a.size() < 2 or not _place(a[0]) or not _place(a[1]): return true
			var q := _load(p); var who: int = a[2] if a.size() > 2 and a[2] is int else (q.peer if q else 0)
			if q == null or q.seat != 0 or q.peer != who:
				if who: s.emit.call("missed", [who], p.peer)   # hit or opted out just before. The thrower already sees them fly
				return true
			var flat := Vector2(a[1].x, a[1].z).limit_length(20.0); fling(q, p, _near(p, a[0]), Vector3(flat.x, clampf(a[1].y, 0.0, 10.0), flat.y))
		"set_down":
			var q := _load(p); if q == null or not a or not _place(a[0]): return true
			if q.seat == 0: _end(q.peer, s.time)   # else they would be lifted again at once, and never get free
			blame[q.peer] = [p.name, s.time]; if not s.parts.village.set_down(q, p, a[0]): s.seats.let_go(q, _near(p, a[0]))
		"lay": if p.on == 0: blame.erase(p.peer)   # whoever lies down by themselves sells themselves
		"sell": var b: Factory.B = s.fac.all.get(a[0]) if a and a[0] is int else null; if b and b.kind == "seller": _sell(p, b)
		_: return false
	return true
## Nobody may lift or strike them now: they rest, or this prank has lasted long enough.
func weary(who: Sim.P) -> bool: return s.time < rest.get(who.peer, 0.0) or s.time - chain.get(who.peer, [s.time])[0] > C.most - 0.001
## Something was done to them, right now.
func count(who: Sim.P) -> void:
	var c: Array = chain.get_or_add(who.peer, [s.time, 0, s.time, false]); c[2] = s.time; if c[3] or s.parts.games.plays(who): return   # who plays wanted it so
	c[3] = true; if row.has(who.peer) and s.time - row[who.peer][1] > C.forgive - 0.001: row.erase(who.peer)
## This prank is over, and they rest from `from` on. Everybody hears for how long.
func _end(k: int, from: float) -> void:
	var l := _after(k, from); chain.erase(k); rest[k] = l[0]; if l[1]: row[k] = [l[1], l[2]]
	if l[0] > s.time + 0.001: _rests(k)
func _rests(k: int) -> void: s.emit.call("rests", [k, rest[k] - s.time], 0)
## Until when they rest once no game holds it up.
func _till(k: int) -> float: return maxf(rest.get(k, 0.0), row.get(k, [0, 0.0])[1])
## [until when they rest, pranks, when that rest ends] if theirs is over at `from`.
func _after(k: int, from: float) -> Array:
	var l: Array = row.get(k, [0, 0.0]); var had := _till(k) if not s.parts.games.plays(s.players[k]) else rest.get(k, 0.0) as float; if not chain.get(k, [0, 0, 0, false])[3]: return [maxf(had, from + C.rest), l[0], l[1]]
	var till := maxf(_till(k), from + minf(C.rest * pow(2.0, l[0]), C.longest)); return [till, l[0] + 1, till]
## Somebody onto a friend's shoulder. `help`: whoever has fallen, or needs it. That is no prank, so nobody refuses it, kicks or gets
## heavy, and it only ends by being set down.
func lift(by: Sim.P, who: Sim.P, help := false) -> bool:
	if by == who or by.dead > 0.0 or not SimSeats.stands(by.on, by.seat) or by.vehicle or by.worm or not SimSeats.stands(who.on, who.seat) or who.vehicle or who.worm or gone.has(by.peer) or gone.has(who.peer): return false
	if s.seats.held_by(-by.peer) or s.seats.held_by(-who.peer) or by.apart(who) > C.reach + 2.0: return false   # their machine judged the reach, this only stops nonsense
	if not help and (not s.may_prank(by, who) or weary(who)): return false
	if not s.seats.hold(who, -by.peer, Sim.HELPED if help else 0): return false
	if not help: count(who); _tell(by, who)   # at once: they may be thrown before the next tick
	return true
## A prank says who did it. This one line stands for the throw and the stream after it as well, and for the same two not again and again.
func _tell(by: Sim.P, who: Sim.P) -> void:
	var k := [by.peer, who.peer]; if s.time - told.get(k, -1e9) < C.rest: return
	told[k] = s.time; s.toast("%s picked up %s" % [by.name, who.name])
## Off through the air. Their own machine flies them. `by`: whose doing it is, or null.
func fling(who: Sim.P, by: Sim.P, start: Vector3, v: Vector3) -> void:
	s.seats.let_go(who, start); who.pos = start; if by: blame[who.peer] = [by.name, s.time]
	s.emit.call("thrown", [who.peer, by.peer if by else 0, start, v], 0); if by: s.happen("thrown", by.name, [who.name])

func tick(dt: float) -> void:
	for k in chain.keys():
		var p: Sim.P = s.players[k]; var c: Array = chain[k]
		if p.on < 0 and p.seat == Sim.HELPED: c[0] += dt; c[2] += dt
		elif p.on < 0 and p.seat == 0:
			c[2] = s.time; if s.time - c[0] > C.most - 0.001: _loose(p)
		elif s.time - c[0] > C.most - 0.001 or s.time - c[2] > C.rest - 0.001: _end(k, c[2])
	for k in row:
		if s.parts.games.plays(s.players[k]): row[k][1] += dt
		elif row[k][1] > maxf(s.time, rest.get(k, 0.0)) + 0.001: rest[k] = row[k][1]; _rests(k)   # out of the game: what was left before it
	for k in rest.keys():
		if s.time > rest[k] - 0.001: rest.erase(k)
		elif rest[k] > s.time + C.rest + 0.001 and s.parts.games.plays(s.players[k]): rest[k] = s.time + C.rest; _rests(k)   # no long rest reaches into a game
	for k in gone.keys(): if s.time > gone[k] - 0.001: _fall(s.players[k])
## For whoever missed the message: nobody offers to lift who is resting, and who was sold is not standing before the Tower. `chain`: whom,
## how long already, kicks, how long yet until it is forgotten.
func state() -> Dictionary:
	var d := {}; var l := rest.keys().filter(func(k): return rest[k] > s.time).map(func(k): return [k, rest[k] - s.time]); if l: d.rest = l
	if gone: d.gone = gone.keys()
	if chain: d.chain = chain.keys().map(func(k): return [k, s.time - chain[k][0], chain[k][1], chain[k][2] + C.rest - s.time])
	return d
func safe(p: Sim.P) -> bool: return gone.has(p.peer)
## Neither going nor a save shortens a rest, and a prank they leave is over.
func joined(p: Sim.P) -> void:
	var l: Array = away.get(_name(p), []); if l.is_empty(): return
	away.erase(_name(p)); if l[1]: row[p.peer] = [l[1], l[2]]
	if l[0] > s.time: rest[p.peer] = l[0]; _rests(p.peer)
func left(p: Sim.P) -> void:
	_leave(p, away); for d: Dictionary in [chain, rest, row, blame, gone]: d.erase(p.peer)
	for k: Array in told.keys(): if p.peer in k: told.erase(k)

static func _name(p: Sim.P) -> String: return p.id if p.id != "" else p.name
func _leave(p: Sim.P, to: Dictionary) -> void:
	var l: Array = _after(p.peer, chain[p.peer][2]) if chain.has(p.peer) else [_till(p.peer)] + row.get(p.peer, [0, 0.0])
	if _lasts(l): to[_name(p)] = l
func _lasts(l: Array) -> bool: return l[0] > s.time or l[1] > 0 and s.time - l[2] < C.forgive
func second() -> void: for k in away.keys(): if not _lasts(away[k]): away.erase(k)
## Counted from now, for the clock of another world stands elsewhere.
func keep() -> Dictionary:
	var l := away.duplicate(); for p: Sim.P in s.players.values(): _leave(p, l)
	for k in l.keys():
		if _lasts(l[k]): l[k] = [l[k][0] - s.time, l[k][1], l[k][2] - s.time]
		else: l.erase(k)
	return {away = l} if l else {}
func take(d: Dictionary) -> void:
	var l: Variant = d.get("away"); if not l is Dictionary: return
	for k in l:
		var q: Variant = l[k]; if not k is String or k.length() > 40 or not q is Array or q.size() < 3 or not q[0] is float or not q[1] is int or not q[2] is float or not is_finite(q[0]) or not is_finite(q[2]) or away.size() >= SimRoster.FOLK: continue
		away[k] = [s.time + clampf(q[0], 0.0, C.longest), clampi(q[1], 0, 9), s.time + clampf(q[2], -C.forgive, C.longest)]
func follow(old: Part) -> void: take(old.keep())
func _load(p: Sim.P) -> Sim.P: var l := s.seats.held_by(-p.peer); return l[0] if l else null
static func _place(v: Variant) -> bool: return v is Vector3 and v.is_finite()
## Up on the Behemoth `at` counts from its hull, as their own place does: under a cherub two machines have it metres apart.
func _near(p: Sim.P, at: Vector3) -> Vector3: return s.parts.village.world(p, p.deck + (at - p.deck).limit_length(NEAR)) if p.on > 0 and p.seat == Sim.WALKS else p.pos + (at - p.pos).limit_length(NEAR)
func _kick(p: Sim.P) -> void:
	if not chain.has(p.peer): count(p)
	var u: Array = chain[p.peer]; u[1] += 1
	if u[1] >= C.kicks: _loose(p)
	else: s.emit.call("kicked", [p.peer, u[1]], 0)
func _loose(p: Sim.P) -> void: s.seats.let_go(p); s.emit.call("loose", [p.peer], 0); _end(p.peer, s.time)
func _sell(p: Sim.P, b: Factory.B) -> void:
	if p.dead > 0.0 or p.on or p.vehicle or p.worm or gone.has(p.peer) or Factory.gap(b, p.p2()) > C.tower: return
	var who := _name(p); if s.time - paid.get(who, -1e9) < C.again: s.emit.call("spat", [b.id], p.peer); return
	var l: Array = blame.get(p.peer, ["", 0.0]); var by: String = l[0] if s.time - l[1] <= C.blame else ""; if by: count(p)   # the same prank as the throw before it
	s.seats.holder_gone(-p.peer); s.credits += C.silver; paid[who] = s.time; gone[p.peer] = s.time + C.gone; s.emit.call("sold", [p.peer, by, b.id], 0)
	s.toast("And %s sold %s for twenty pieces of silver." % [by if by else "they", p.name], "faith"); s.happen("friend_sold", by, [p.name]); if by == "": s.ach("self_sold", p.peer)
## Out of the sky over the first trade mast, or over home. They rest from when they are down, or the next one would have them at once.
func _fall(p: Sim.P) -> void:
	gone.erase(p.peer); if p.dead > 0.0 or p.vehicle or p.worm: return
	var at := s.home(); for b: Factory.B in s.fac.machines: if b.kind == "mast": at = b.center(); break
	_end(p.peer, s.time + C.fall); fling(p, null, s.terrain.at(at) + Vector3.UP * C.height, Vector3.ZERO)
