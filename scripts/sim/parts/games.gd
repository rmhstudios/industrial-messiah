class_name Games extends Part
## Four games for the day of rest: a race on young serpents, a derby of harvesters in a ring that closes, hide and seek, and the contest of houses,
## in which two sides take each other's banner and blades count, see `Duel.FRAYS`. Whoever wins
## wears a wreath until the next seventh day. Serpents and harvesters are lent for the game (`Data.LENT`), nobody owns them and nothing
## hears, bites, counts or saves them. Afterwards everybody stands again where the game took them from.

const G := Data.GAMES; const KEPT := 64   ## names in `best` and `wreaths`
const ALONE := {hide = "This game needs two players", contest = "This game needs two players"}
var game := ""                     ## which of them, "" for none
var phase := ""                    ## "call": who wants to may join, "set": everybody is in place and waits, "run"
var time_left := 0.0               ## of this phase
var who := {}                      ## peer -> {name, score, t, out, back, ent, was, at, when, by, hull, deck}. t: when they had their last gate, was: their best before. at, when, by: see _follow. hull, deck: the Behemoth they stood on, and where
var spot := Vector2.ZERO           ## where it takes place
var seeker: Array = []             ## peers. The first was drawn, the others were found
var houses: Array = []             ## the contest, by side: its house, where its base is, who carries its banner (0: it stands there), its points
var bases: Array = []; var bear := [0, 0]; var points := [0, 0]
var wreaths := {}                  ## name -> day it withers
var best := {}                     ## name -> seconds for the race
var _began := 0; var _gates := PackedVector2Array(); var _last := -1.0   ## how many began. _last: seconds since the first one came home, -1 before. Others may still turn out to have been faster
var _marks := {}                   ## id of a harvester in the ring -> {at, v, loose, out, over, wob, pace}

## They joined it of their own will, so what they do to each other in there is fair.
func both(a: Sim.P, b: Sim.P) -> bool: return plays(a) and plays(b)
## Two who may strike each other with blades in it, and what happens when one yields, see Duel.FRAYS.
func foes(by: Sim.P, on: Sim.P) -> bool: return game == "contest" and phase == "run" and who.has(by.peer) and who.has(on.peer) and who[by.peer].score != who[on.peer].score
func yielded(_by: Sim.P, on: Sim.P) -> void:
	_drop(on.peer); _place(on, _stead(on.peer)); _tell()
func plays(p: Sim.P) -> bool: return phase in ["set", "run"] and who.has(p.peer)
func spare(p: Sim.P, n: float, _e: Sim.Ent) -> float: return 0.0 if plays(p) else n

# ---------------------------------------------------------------- calling and coming together
func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"game_call": if a and a[0] is String and G.get(a[0]) is Dictionary: _call(p, a[0])
		"game_join": if phase == "call" and not who.has(p.peer) and can_play(p): _add(p); _tell()
		"game_leave": _leave(p)
		"gate": if a.size() > 1 and a[0] is int and (a[1] is float or a[1] is int): _gate(p, a[0], a[1])
		"derby_out": if game == "derby" and phase == "run" and who.has(p.peer) and not who[p.peer].out: _marks[who[p.peer].ent].out = true
		"flag_take", "flag_home": _flag(p, act, _ago(a, 0))
		"found": if a and a[0] is int and phase == "run" and p.peer in seeker and s.players.has(a[0]) and s.players[a[0]].p2().distance_to(p.p2()) <= G.hide.agree + G.hide.apart * _ago(a): _found(a[0])
		_: return false
	return true
## Seconds since they found them, by their own machine: over a line that stood still two may be far apart again.
static func _ago(a: Array, i := 1) -> float: return clampf(a[i], 0.0, 10.0) if a.size() > i and a[i] is float and is_finite(a[i]) else 0.0
func can_play(p: Sim.P) -> bool: return p.dead <= 0.0 and not s.harm.safe(p)   # on a seat or a shoulder one may: they are set down when it begins
func _add(p: Sim.P) -> void: who[p.peer] = {name = p.name, score = 0, t = 0.0, out = false, back = Vector3.ZERO, ent = 0, was = best.get(p.name, INF), at = Vector2.INF, when = 0.0, stamp = 0.0, by = {}, hull = 0, deck = Vector3.ZERO}
func _call(p: Sim.P, g: String) -> void:
	if phase != "" or not s.resting() or s.parts.sabbath.time_left <= G.call or not can_play(p): return
	if s.players.size() < G[g].get("least", 1): s.toast(ALONE[g], "info", p.peer); return
	if g == "contest" and not s.rules.blades: return
	var hook: Array = s.parts.sabbath.on_end; if not _rest_over in hook: hook.append(_rest_over)
	game = g; phase = "call"; time_left = G.call; _add(p); _tell()
## The wheel, the back of a serpent and the ring belong to the game: nobody gets in or out by themselves, nor on a chariot. Their machine has shown it already
## and hears here how it is.
func refuses(p: Sim.P, act: String, a: Array) -> bool:
	if not plays(p) or act not in ["enter", "exit", "mount", "dismount", "chariot_ride", "along"]: return false
	var e: Sim.Ent = s.ents.get(who[p.peer].ent)
	if e: _seat(p, e)
	elif act == "enter" and a: s.emit.call("drive", [0, Vector2.ZERO, 0.0, a[0], p.seq], p.peer)
	elif act == "mount" and a: s.emit.call("ride", [0, a[0], p.seq], p.peer)
	return true

# ---------------------------------------------------------------- beginning
func _start() -> void:
	for peer: int in who.keys(): var p: Sim.P = s.players[peer]; if p.dead > 0.0 or s.harm.safe(p): who.erase(peer)
	if who.is_empty() or who.size() < G[game].get("least", 1) or game == "contest" and not s.rules.blades:
		if who and ALONE.has(game): s.toast(ALONE[game])
		_clear(); _tell(); return
	phase = "set"; time_left = G.hide.cover if game == "hide" else G.set; _began = who.size(); _last = -1.0
	for peer: int in who: _fetch(s.players[peer], who[peer])
	call("_set_" + game); _tell()
## Out of everything they are in, and remembers where they stood.
func _fetch(p: Sim.P, w: Dictionary) -> void:
	s.seats.holder_gone(-p.peer); if p.on < 0: s.seats.let_go(p)   # off the shoulder of somebody on a deck they stand up there too
	if p.on and p.seat == Sim.WALKS: w.hull = p.on; w.deck = p.deck
	if p.on: s.seats.let_go(p)
	var y := s.terrain.height(p.pos.x, p.pos.z); var d := s.fac.deck(p.pos); var up := p.pos.y - (y if is_nan(d) else maxf(y, d))
	w.back = p.pos if s.afoot(p) and up < 2.5 else s.seats.footing(p)
	var e: Sim.Ent = s.ents.get(p.vehicle); s.vehicles.leave_wheel(p); if e and SimVehicles.lands(e): s.vehicles.come_down(e)   # it comes down by itself
func _place(p: Sim.P, at: Vector3) -> void: p.pos = at; s.emit.call("held", [0, 0, at, p.seq, true], p.peer)
func _lend(kind: String, at: Vector2, to: Vector2, p: Sim.P = null) -> Sim.Ent:
	var e := s.spawn(kind, at, "young" if kind == "worm" else "lent"); e.maxhp = 600.0; e.hp = 600.0; e.yaw = atan2(at.x - to.x, at.y - to.y); e.state = "ride" if kind == "worm" else "idle"
	if p: who[p.peer].ent = e.id; e.driver = p.peer; _seat(p, e)
	return e
func _seat(p: Sim.P, e: Sim.Ent) -> void:
	var y := s.terrain.height(e.pos.x, e.pos.y); p.pos = Vector3(e.pos.x, y, e.pos.y); p.steer = Vector3(e.pos.x, y, e.pos.y); p.steer_yaw = e.yaw
	if e.kind == "worm": p.worm = e.id; s.emit.call("ride", [e.id, e.id, p.seq, true], p.peer)
	else: p.vehicle = e.id; s.emit.call("drive", [e.id, e.pos, e.yaw, e.id, p.seq, true], p.peer)

# ---------------------------------------------------------------- ending
func tick(dt: float) -> void:
	if phase == "": return
	if phase != "call": for peer: int in who.keys(): if who.has(peer) and (s.players[peer].dead > 0.0 or who[peer].ent and not s.ents.has(who[peer].ent)): _leave(s.players[peer])
	if phase == "": return
	if phase == "call" and time_left > G.soon and s.players.keys().all(func(q): return who.has(q)): time_left = G.soon; _tell()   # nobody is left to wait for
	time_left -= dt; if phase == "run": call("_run_" + game, dt)
	if time_left > 0.001: return
	match phase:
		"call": _start()
		"set": phase = "run"; time_left = G[game].most; _tell()
		"run": _over(_lead())
func _rest_over() -> void:
	if phase == "call": _clear(); _tell()
	elif phase: _over(_lead() if phase == "run" else [])
## Who wins if it ends right now.
func _lead() -> Array:
	match game:
		"race":
			var home := who.keys().filter(func(q): return who[q].score == G.race.gates)
			if home: home.sort_custom(func(a, b): return who[a].t < who[b].t); return [home[0]] if _began > 1 or who[home[0]].t < who[home[0]].was else []
			if _began == 1: return []
			var entrants := who.keys(); var way := func(q): return s.ents[who[q].ent].pos.distance_to(_gates[who[q].score])
			entrants.sort_custom(func(a, b): return who[a].score > who[b].score or who[a].score == who[b].score and way.call(a) < way.call(b)); return [entrants[0]]
		"derby": var entrants := _ring(); entrants.sort_custom(func(a, b): return a.pos.distance_to(spot) < b.pos.distance_to(spot)); return [entrants[0].driver] if entrants and entrants[0].driver else []
	if game == "contest": return [] if points[0] == points[1] else _side(0 if points[0] > points[1] else 1)
	var l := _hidden(); return l if l else seeker.slice(0, 1)
func _over(winners: Array) -> void:
	var g := game; var champions := winners.map(func(q): return who[q].name); var t: float = who[winners[0]].t if g == "race" and winners and who[winners[0]].score == G.race.gates else 0.0
	if g == "derby" and winners.is_empty() and who and phase == "run": s.toast("Nobody won the derby")
	if g == "contest":
		if winners.is_empty() and phase == "run": s.toast("Nobody won")
		for peer: int in who: s.parts.duel.mend(peer)
	var l := who; _clear(); for peer: int in l: _send_back(s.players[peer], l[peer])
	for e: Sim.Ent in s.ents.values(): if e.sub in Data.LENT: s.ents.erase(e.id)
	s.seats.end_pranks(); for n in champions: crown(n)
	_tell(); s.emit.call("game_end", [g, champions, t], 0); for n in champions: s.happen("game", n, [g])
## Until the next seventh day, or the one after it on such a day. For whoever did most against a plague, too.
func crown(winner: String) -> void: var d: int = s.parts.sabbath.next_day(); wreaths[winner] = d if d > s.day() else d + Data.SABBATH.every
func _clear() -> void: game = ""; phase = ""; time_left = 0.0; who = {}; seeker = []; houses = []; bases = []; bear = [0, 0]; points = [0, 0]; _marks.clear(); _last = -1.0
func _send_back(p: Sim.P, w: Dictionary) -> void:
	s.seats.holder_gone(-p.peer); if p.on: s.seats.let_go(p, w.back)
	s.parts.carry.gone.erase(p.peer)   # sold a moment ago: they stand here now and do not fall from the sky
	s.vehicles.leave_wheel(p); s.ents.erase(w.ent); if p.dead > 0.0: return
	_place(p, w.back); if w.hull: s.parts.village.back(p, w.hull, w.deck)   # and if it is gone, on the ground where it stood
func left(p: Sim.P) -> void: _leave(p)
func _leave(p: Sim.P) -> void:
	if not who.has(p.peer): return
	var w: Dictionary = who[p.peer]; _drop(p.peer); who.erase(p.peer); seeker.erase(p.peer); _marks.erase(w.ent)
	if game == "contest": s.parts.duel.mend(p.peer)
	if phase == "call" and who.is_empty(): _clear()
	if phase in ["set", "run"]:
		_send_back(p, w); if who.is_empty(): _over([]); return
		if _began > 1 and who.size() == 1 or game == "contest" and (_side(0).is_empty() or _side(1).is_empty()): _over(who.keys()); return
		if game == "hide" and seeker.is_empty(): _draw()
	_tell()

# ---------------------------------------------------------------- the race
## Eight gates round the plateau, the last one in the First Meadow, where it starts. As near to the rock as there is room for them.
static func gates(ter: Terrain) -> PackedVector2Array:
	var r := PackedVector2Array(); for i in G.race.gates:
		var f := Vector2.from_angle(deg_to_rad(90.0 + 45.0 * (i + 1))); var q: float = G.race.ring; while q < 230.0 and not _wide(ter, f * q): q += 4.0
		r.append(f * minf(q, 230.0))
	return r
static func _wide(ter: Terrain, c: Vector2) -> bool:
	for r in 3: for i in 24: var q := c + Vector2.from_angle(i * TAU / 24.0) * G.race.wide * r * 0.5; if ter.is_rock(q.x, q.y): return false
	return true
func _set_race() -> void:
	_gates = gates(s.terrain); spot = _gates[-1]; var f := (_gates[0] - spot).normalized(); var row := func(slot: int): return who.size() * 0.5 - 0.5 - slot
	var off := 0.0; while off < 60.0 and range(who.size()).any(func(slot): var q: Vector2 = spot * (1.0 + off / spot.length()) - f * 26.0 + f.orthogonal() * 9.0 * row.call(slot); return s.terrain.is_rock(q.x, q.y)): off += 4.0
	var k := 0; for peer: int in who: var q: Vector2 = spot * (1.0 + off / spot.length()) - f * 26.0 + f.orthogonal() * 9.0 * row.call(k); _lend("worm", q, q + f, s.players[peer]); k += 1
## What the host knows of a rider are places, and none while the line is dead. `by`: the gates that lie near the way from one to the next, or
## near any way as long as they had time for. Kept, for word of the gate comes later than the place behind it. Whoever stands still says so with
## every word of theirs (`stamp`), and is no further than that.
func _follow(p: Sim.P, w: Dictionary) -> void:
	var to: Vector2 = s.ents[w.ent].pos; var from: Vector2 = w.at; var moved: bool = p.stamp != w.stamp; w.stamp = p.stamp
	if to == from:
		if moved: w.when = s.time
		return
	if not from.is_finite(): from = to; w.when = s.time
	for i in range(w.score, mini(w.score + 4, G.race.gates if w.score > 3 else G.race.gates - 1)):   # two or three in one outage. The last one stands where they begin
		var g := _gates[i]; if Geometry2D.get_closest_point_to_segment(g, from, to).distance_to(g) <= G.race.near or from.distance_to(g) + g.distance_to(to) <= Data.WORM_RIDE * (s.time - w.when) + G.race.near: w.by[i] = true
	w.at = to; w.when = s.time
## Can they have been through all gates up to this one? In doubt they have: it is their machine that knows.
func _may(w: Dictionary, last: int) -> bool:
	var d := 0.0; var at: Vector2 = w.at; for i in range(w.score, last + 1): if not w.by.has(i): d += at.distance_to(_gates[i]); at = _gates[i]
	return d <= G.race.near + Data.WORM_RIDE * (s.time - w.when)
## Their own machine says when they went through: a bad line costs nobody the race. That is also why it waits a little for the others, and longer
## for whoever may be home and could not say so.
func _gate(p: Sim.P, i: int, t: float) -> void:
	if game != "race" or phase != "run" or not who.has(p.peer) or not is_finite(t): return
	var w: Dictionary = who[p.peer]; _follow(p, w); if i != w.score or i >= G.race.gates or t <= w.t or not _may(w, i):
		if i == w.score: s.emit.call("gate_no", [i], p.peer)   # or their machine could not tell a no from a line that stands still
		return
	w.score += 1; w.t = t
	if w.score == G.race.gates:
		if t < w.was: best.erase(w.name); best[w.name] = t; if best.size() > KEPT: best.erase(best.keys()[0])
		if _last < 0.0: _last = 0.0
	_tell()
func _run_race(dt: float) -> void:
	for peer: int in who: _follow(s.players[peer], who[peer])
	if _last < 0.0: return
	_last += dt; if _last > G.race.wait - 0.001 or _last > G.race.last - 0.001 and not who.values().any(func(w): return w.score < G.race.gates and _may(w, G.race.gates - 1)): time_left = 0.0

# ---------------------------------------------------------------- the derby
static func ring(t: float) -> float: return lerpf(G.derby.from, G.derby.to, clampf(t / G.derby.over, 0.0, 1.0))
## What `a` gets when it stands too near to `b`: added to its speed. m: weight, G.derby.heavy with the drum lowered.
static func bump(a: Vector2, b: Vector2, va: Vector2, vb: Vector2, ma: float, mb: float) -> Vector2:
	var n := (a - b).normalized() if a != b else Vector2.RIGHT; return n * (maxf(0.0, (vb - va).dot(n)) * (1.0 + G.derby.back) * mb / (ma + mb) + maxf(0.0, G.derby.reach - a.distance_to(b)) * 2.0)
func _set_derby() -> void:
	spot = _field(); var l := who.keys(); if l.size() == 1: for i in G.derby.foes: l.append(0)
	for i in l.size():
		var at := spot + Vector2.from_angle(i * TAU / l.size()) * G.derby.from * G.derby.start; var e := _lend("harvester", at, spot, s.players.get(l[i]))
		_marks[e.id] = {at = at, v = Vector2.ZERO, loose = 0.0, out = false, over = 0.0, wob = 0.0, pace = 1.0}
## The middle of the First Meadow, or of a stretch of deep grass where less is in the way.
func _field() -> Vector2:
	var to := Vector2.ZERO; var least := 1 << 30
	for q: Vector2 in [Data.erg_center(0)] + Array(s.terrain.deeps):
		var n := 0; for b: Factory.B in s.fac.all.values(): if b.center().distance_to(q) < 50.0: n += 1
		for e: Sim.Ent in s.ents.values(): if e.pos.distance_to(q) < 50.0: n += 1
		if n < least: least = n; to = q
	return to
func _ring() -> Array: return _marks.keys().map(func(k): return s.ents[k])
func _run_derby(dt: float) -> void:
	var r := ring(G.derby.most - time_left); var l := _ring()
	for e: Sim.Ent in l: if e.driver: e.t = float(e.dig); var m: Dictionary = _marks[e.id]; m.v = m.v.lerp(((e.pos - m.at) / dt).limit_length(12.0), 0.5); m.at = e.pos   # t: others see the drum lowered
	for e: Sim.Ent in l: if e.driver == 0: _foe(e, l, r, dt)
	var past := l.filter(func(e): var m: Dictionary = _marks[e.id]; var d: float = e.pos.distance_to(spot) - r; m.over = m.over + dt if d > 1.0 else 0.0; return m.out or d > 5.0 or e.driver == 0 and m.over > 0.499)
	past.sort_custom(func(a, b): return a.pos.distance_to(spot) > b.pos.distance_to(spot)); var some := false
	for e: Sim.Ent in past: if _marks.size() > 1: _put_out(e); some = true
	if _marks.size() <= 1: _over(_lead())
	elif some: _tell()
func _put_out(e: Sim.Ent) -> void:
	_marks.erase(e.id); var p: Sim.P = s.players.get(e.driver); if p == null: s.ents.erase(e.id); return
	var w: Dictionary = who[p.peer]; w.out = true; w.ent = 0; s.vehicles.leave_wheel(p); s.ents.erase(e.id); _place(p, s.seats.unbuilt(s.terrain.at(spot + (e.pos - spot).normalized() * (G.derby.from + 6.0))))
## One that drives by itself: at the nearest other, back inwards at the edge, and not too straight, so that it is anybody's game.
func _foe(e: Sim.Ent, l: Array, r: float, dt: float) -> void:
	var m: Dictionary = _marks[e.id]; var mine := l.filter(func(o): return o != e); mine.sort_custom(func(a, b): return a.pos.distance_to(e.pos) < b.pos.distance_to(e.pos))
	if s.rng.randf() < dt: m.wob = s.rng.randf_range(-0.6, 0.6); m.pace = s.rng.randf_range(0.6, 1.0)
	var edge := r - e.pos.distance_to(spot) < 6.0; var d: Vector2 = (spot if edge or mine.is_empty() else mine[0].pos) - e.pos; var want := atan2(-d.x, -d.y) + float(m.wob) * (0.3 if edge else 1.0)
	e.yaw = rotate_toward(e.yaw, want, dt * 0.9); var f := Vector2(-sin(e.yaw), -cos(e.yaw)); var side := f.orthogonal(); var v: float = m.v.dot(f); var slip: float = m.v.dot(side)
	v = move_toward(v, 8.0 * float(m.pace) * (maxf(0.2, cos(angle_difference(e.yaw, want))) if edge else 1.0), dt * 5.2); slip -= slip * minf(1.0, (1.2 if m.loose > 0.0 else 5.0) * dt); m.loose -= dt; m.v = f * v + side * slip
	for o: Sim.Ent in mine: if o.pos.distance_to(e.pos) < G.derby.reach: m.v += bump(e.pos, o.pos, m.v, _marks[o.id].v, 1.0, G.derby.heavy if o.dig else 1.0); m.loose = G.derby.loose
	m.v = m.v.limit_length(14.0); e.pos += m.v * dt; m.at = e.pos

# ---------------------------------------------------------------- hide and seek
func _set_hide() -> void:
	spot = s.home(); var i := 0; _draw(); for peer: int in who: _place(s.players[peer], s.seats.unbuilt(s.terrain.at(spot + Vector2.from_angle(i * TAU / who.size()) * 5.0))); i += 1
func _draw() -> void: seeker = [who.keys()[s.rng.randi() % who.size()]]
func _hidden() -> Array: return who.keys().filter(func(q): return not q in seeker)
func _found(peer: int) -> void: if who.has(peer) and not peer in seeker: seeker.append(peer); _tell()
func _run_hide(dt: float) -> void:
	for peer: int in _hidden():
		var w: Dictionary = who[peer]; w.t = w.t + dt if s.players[peer].p2().distance_to(spot) > G.hide.area else 0.0   # here: seconds out of the garden
		if w.t > G.hide.out - 0.001: _found(peer); s.toast(w.name + " went too far away")
	if _hidden().is_empty(): _over(_lead())

# ---------------------------------------------------------------- the contest of houses
## Two houses, dealt in turn to all who came, two bases either side of the field. `score` is the side.
func _set_contest() -> void:
	var l := who.keys(); for i in range(l.size() - 1, 0, -1): var j := s.rng.randi() % (i + 1); var q: int = l[i]; l[i] = l[j]; l[j] = q
	for i in l.size(): who[l[i]].score = i % 2
	var first := s.rng.randi() % Data.HOUSES.size(); houses = [first, (first + 1 + s.rng.randi() % (Data.HOUSES.size() - 1)) % Data.HOUSES.size()]
	spot = _field(); var way := _across(); bases = [spot - way * G.contest.apart * 0.5, spot + way * G.contest.apart * 0.5]
	for peer: int in who: _place(s.players[peer], _stead(peer))
## Which way the two bases lie from the middle: the first on which both, and the way between, are free of rock, water and buildings.
func _across() -> Vector2:
	for i in 16:
		var way := Vector2.from_angle(i * PI / 16.0)
		if [-0.5, 0.0, 0.5].all(func(k: float):
			var q: Vector2 = spot + way * G.contest.apart * k; var at := s.terrain.at(q)
			return (k == 0.0 or _wide(s.terrain, q)) and s.seats.unbuilt(at).distance_to(at) < 0.5 and maxf(s.fac.water, s.terrain.level) - at.y < 0.2): return way
	return Vector2.RIGHT
func _side(k: int) -> Array: return who.keys().filter(func(q): return who[q].score == k)
## Where somebody of a side stands at home: beside one another, behind their banner.
func _stead(peer: int) -> Vector3:
	var k: int = who[peer].score; var l := _side(k); var back: Vector2 = (bases[k] - spot).normalized()
	return s.seats.unbuilt(s.terrain.at(bases[k] + back * 1.5 + back.orthogonal() * 1.4 * (l.find(peer) - (l.size() - 1) * 0.5)))
## Their own machine says they took or brought a banner, so many seconds ago: the host allows for what they walked since.
func _flag(p: Sim.P, act: String, ago: float) -> void:
	if game != "contest" or phase != "run" or not who.has(p.peer) or p.vehicle or p.worm or p.on or p.dead > 0.0 or s.parts.duel.kneels(p.peer): return
	var k: int = who[p.peer].score; var near: float = G.contest.slack + G.contest.pace * ago
	if act == "flag_take":
		if bear[1 - k] == 0 and p.p2().distance_to(bases[1 - k]) <= G.contest.take + near: bear[1 - k] = p.peer; _tell()
	elif bear[1 - k] == p.peer and p.p2().distance_to(bases[k]) <= G.contest.home + near:
		bear[1 - k] = 0; points[k] += 1
		if points[k] >= G.contest.wins: _over(_side(k))
		else: _tell()
## The banner they carry stands at its base again.
func _drop(peer: int) -> void: for k in 2: if bear[k] == peer: bear[k] = 0
func _run_contest(_dt: float) -> void:
	if not s.rules.blades: _over([]); return
	for k in 2:
		var p: Sim.P = s.players.get(bear[k])
		if p and (p.vehicle or p.worm or p.on): bear[k] = 0; _tell()

# ---------------------------------------------------------------- told and kept
func _said() -> Dictionary:
	if phase == "": return {}
	var d := {id = game, phase = phase, left = time_left, spot = spot, seeker = seeker, who = who.keys().map(func(q): return [q, who[q].score, who[q].out])}
	if game == "contest": d.merge({houses = houses, bases = bases, bear = bear, points = points})
	return d
func _tell() -> void: s.emit.call("game", [_said()], 0)
func hello(_p: Sim.P) -> Dictionary: return {game = _said(), best = best}
func state() -> Dictionary: return {wreaths = wreaths.keys()} if wreaths else {}
func second() -> void: for n: String in wreaths.keys(): if s.day() > wreaths[n] or s.day() == wreaths[n] and s.clock >= Data.SABBATH.clock: wreaths.erase(n)
## The wreath that lasts longer and the better time.
func renamed(from: String, to: String, shared: bool) -> void:
	if shared: return
	Part.pass_on(wreaths, from, to, func(a, b): return maxi(a, b)); Part.pass_on(best, from, to, func(a, b): return minf(a, b))
func keep() -> Dictionary: return {wreaths = wreaths, best = best} if wreaths or best else {}
func take(d: Dictionary) -> void:
	if phase: _over([])
	wreaths = {}; best = {}
	if d.get("wreaths") is Dictionary: for k in d.wreaths: var v = d.wreaths[k]; if k is String and v is int and v >= s.day() and v <= s.day() + Data.SABBATH.every and wreaths.size() < KEPT: wreaths[k] = v
	if d.get("best") is Dictionary: for k in d.best: var v = d.best[k]; if k is String and v is float and is_finite(v) and v > 0.0 and best.size() < KEPT: best[k] = v
