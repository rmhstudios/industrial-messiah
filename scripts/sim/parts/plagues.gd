class_name Plagues extends Part
## Frogs, locusts, darkness and blood come over a grown base now and then, each with its own harm and its own answer. The harm is only ever
## a lever on the works, never a building or goods, and `_apply` alone sets them all from what is saved. So nothing stays slowed, red or dark.
## None happens on the deck of the Behemoth. Only the lampstands there go out in the darkness like all others.

const D := Data.PLAGUE
const WORDS := {   ## what is read before one comes, what to do about it, and its end
	frogs = ["Frogs", "And the frogs came up, and covered the land.", "Frogs stop streams. Carry them to water or an edge", "The frogs are gone"],
	locusts = ["Locusts", "They covered the face of the whole earth, so that the land was darkened.", "Smoke, horn or blade drives them off", "The locusts are gone"],
	darkness = ["Darkness", "And there was a thick darkness in all the land.", "Light 7 lampstands near home", "It is light"],
	blood = ["Blood", "And all the waters that were in the river were turned to blood.", "Cast bitter wood (trees, mast) into 3 springs", "The waters are healed"]}
var now := {}                     ## the plague that is here or announced: {kind, on, t, cloud, driven, blows, fourth, out, springs, cut, wood, deeds}. out: lampstands that wait to be lit
var frogs := []                   ## {i, at, by, x, z}: number, the stream it sits on or 0, whose hands it is in or 0, where it was last
var heads := {}                   ## peer -> {i, t, by}: a frog on a friend's head, seconds left, who set it there
var wait := -1.0; var last := ""   ## seconds until the next, below zero: not drawn yet. The one before
var _since := {}; var _held := {}; var _dark := false; var _hunger := {}   ## peer -> when they came.  id -> the cause we slow it for. Pens -> how hungry they were
var _springs := []; var _looked := Vector2.INF

func joined(p: Sim.P) -> void: _since[p.peer] = s.time
func luggage(p: Sim.P) -> Dictionary: return {here = s.time - _since.get(p.peer, s.time)}
func unpack(p: Sim.P, d: Dictionary) -> void: _since[p.peer] = s.time - Passing.num(d.get("here"), 0.0, D.here, 0.0)
func left(p: Sim.P) -> void: _loose(p); _since.erase(p.peer); if heads.erase(p.peer): _told()
func is_plague(kind: String) -> bool: return not now.is_empty() and now.on and now.kind == kind
## On the ground, and free.
static func _feet(p: Sim.P) -> bool: return p.dead <= 0.0 and p.vehicle == 0 and p.worm == 0 and p.on == 0
## Online the host sees a person where they were a moment ago.
func _reach(p: Sim.P, at: Vector2, metres: float) -> bool: return p.p2().distance_to(at) <= metres + (4.0 if s.trust else 0.0)

# ---------------------------------------------------------------- when
func second() -> void:
	if s.calm(): return
	if now.is_empty(): _waiting(); return
	now.t -= 1.0
	if not now.on:
		if now.t > 0.0: return
		if s.raid.is_empty() and s.players: _come()
		else: now.t = 1.0
		return
	match now.kind:
		"locusts": _drive_look()
		"darkness": if _lamps() >= D.darkness.stands: finish(true)
	if now and now.t <= 0.0: finish(false)
	if now: _feed(); _apply()   # what was built meanwhile
func _waiting() -> void:
	if not s.rules.plagues or s.level < D.level or not s.players.keys().any(func(k): return s.time - _since.get(k, s.time) >= D.here): return
	if wait < 0.0: wait = _draw()
	if s.parts.sabbath.phase != "": wait = maxf(wait, D.omen)   # they are asked whether they rest: no omen over that, nor in the minute after the rest
	wait = maxf(0.0, wait - 1.0); if wait > 0.0 or not s.raid.is_empty(): return
	var l := D.names.keys().filter(func(k): return k != last and can_come(k)); if l.is_empty(): wait = _draw(); return
	begin(l[s.rng.randi() % l.size()], true)
func _draw() -> float: return s.rng.randf_range(D.every.x, D.every.y)
func can_come(kind: String) -> bool:
	match kind:
		"frogs": return s.fac.nat.laden().size() >= D.frogs.streams
		"locusts": return not _food().is_empty()
		"blood": return _waters().size() >= D.blood.springs
	return true
## Announced a minute ago. The streams may have been taken away since.
func _come() -> void:
	if can_come(now.kind): begin(now.kind); return
	s.emit.call("plague", [now.kind, 2, 0.0, []], 0); now = {}; wait = _draw()
func begin(kind: String, omen := false) -> void:
	if not D.names.has(kind) or kind == "blood" and _waters().is_empty(): return
	var w: Array = WORDS[kind]; frogs = []
	now = {kind = kind, on = not omen, t = float(D.omen if omen else D[kind].last), cloud = {}, driven = 0, blows = 0, fourth = "", out = {}, springs = [], cut = {}, wood = {}, deeds = {}}
	if omen: _apply(); s.emit.call("plague", [kind, 0, now.t, [w[0], w[1]]], 0); return
	if kind == "darkness": 
		for b: Factory.B in s.fac.of("lampstand"): now.out[b.id] = true   # as it falls, it puts them all out
		for b: Factory.B in s.parts.village.lamps(): now.out[-b.id] = true
	s.emit.call("plague", [kind, 1, now.t, now.out.keys()], 0); s.toast(w[2], "worm")
	match kind:
		"frogs": _sit_down(mini(D.frogs.most, D.frogs.base + D.frogs.rank * s.level)); _told()
		"locusts": var to := _next(Vector2.INF); var way := s.home().direction_to(to); _fly(to + (way if way else Vector2.RIGHT) * D.locusts.from, to)
		"blood": now.springs = _waters().map(func(q): return [q[0], q[1], false])
	_apply()
## The end of it: answered, or by itself.
func finish(answered: bool) -> void:
	if now.is_empty(): return
	var was := now; var kind: String = was.kind; var most := _most(); now = {}; last = kind; wait = _draw(); _hunger.clear(); _apply()
	if frogs: frogs = []; _told()
	s.emit.call("plague", [kind, 3 if answered else 2, 0.0, []], 0); if not was.on: return
	var won := answered and most != ""; if won: s.parts.games.crown(most); s.parts.multitude.praise(most, Data.MULTITUDE.points.plague)
	s.toast(WORDS[kind][3] + ("" if not won else ". %s a wreath" % ("You wear" if s.players.size() == 1 and s.players.values()[0].name == most else most + " wears")), "good" if answered else "info"); s.happen("plague", most, [kind])
func _deed(who: String) -> void: if who != "": now.deeds[who] = now.deeds.get(who, 0) + 1
## Who did most, and first.
func _most() -> String:
	var best := ""; for k: String in now.deeds: if now.deeds[k] > now.deeds.get(best, 0): best = k
	return best

# ---------------------------------------------------------------- the levers
## Everything a plague does to the works, from what it is right now.
func _apply() -> void:
	var on := {}; var why: String = now.kind if now and now.on else ""
	match why:
		"frogs": for f in frogs: if f.at: on[f.at] = why
		"locusts": if _settled(): for b: Factory.B in _food(): if b.center().distance_to(now.cloud.at) <= D.locusts.wide: on[b.id] = why
		"blood": for b: Factory.B in s.fac.of("windtrap"): if not Data.apart(b.center().x): on[b.id] = why
	for bid: int in _held: if on.get(bid) != _held[bid]: s.fac.hinder(bid, _held[bid], 1.0)
	for bid: int in on: if not s.fac.slowed(bid, why): s.fac.hinder(bid, why, D.locusts.gives if why == "locusts" else 0.0)
	_held = on; s.fac.nat.forbid(Data.IDX.water, is_plague("blood")); s.fac.horn_anywhere = is_plague("locusts")
	if _dark != is_plague("darkness"): _dark = not _dark; s.mods_changed()
func mod(key: String) -> float:
	if not _dark: return 1.0
	return {sun = 0.0, raids = 0.0, sight = D.darkness.eyes}.get(key, 1.0)
## A serpent whose feed stops for a plague does not break out for that: none costs a building.
func _feed() -> void:
	for b: Factory.B in s.fac.of("worm_pen"):
		var m := s.fac.nat.mstate(b.id); if m[3] <= _hunger.get(b.id, INF): _hunger[b.id] = m[3]
		else: m[3] = _hunger[b.id]; s.fac.nat.set_mstate(b.id, m)

## During a rest nothing goes on, but nobody is left with a frog: they still end up in a belly, at a wheel or on the ground.
func tick(dt: float) -> void:
	for k: int in heads.keys():
		var h: Dictionary = heads[k]; h.t -= dt; var p: Sim.P = s.players[k]; if h.t > 0.0 and p.dead <= 0.0 and p.fair and s.rules.pranks and s.rules.plagues: continue
		heads.erase(k); _told()
	if now.is_empty(): return
	if not s.rules.plagues or s.level < D.level: finish(false); return
	if is_plague("frogs"): _look_after()
	elif is_plague("locusts") and not s.resting(): _swarm(dt)

# ---------------------------------------------------------------- frogs
func _streams() -> PackedInt32Array: return PackedInt32Array(frogs.map(func(f): return f.at))
## On streams with goods on them, apart from each other as long as there is room.
func _sit_down(n: int) -> void:
	var l: PackedInt32Array = s.fac.nat.laden(); var some := mini(l.size(), 400); for i in some: var j := s.rng.randi_range(i, l.size() - 1); var x := l[i]; l[i] = l[j]; l[j] = x
	for gap: float in [6.0, 0.5]:
		for i in some:
			var t := Vector2(s.fac.all[l[i]].pos); if frogs.size() < n and frogs.all(func(f): return Vector2(s.fac.all[f.at].pos).distance_to(t) >= gap): _frog(l[i], s.fac.all[l[i]].center())
	while frogs.size() < n: var f := _frog(0, s.home()); if not _hop(f): return
func _frog(at: int, c: Vector2) -> Dictionary: var f := {i = frogs.size() + 1, at = at, by = 0, x = c.x, z = c.y}; frogs.append(f); return f
## Onto the nearest stream that has none yet. Without any it is no trouble to anybody any more.
func _hop(f: Dictionary) -> bool:
	f.by = 0; f.at = 0; var stream: int = s.fac.nat.stream_by(f.x, f.z, _streams()); if stream == 0: frogs.erase(f); return false
	f.at = stream; var c: Vector2 = s.fac.all[stream].center(); f.x = c.x; f.z = c.y; return true
## With frogs in hand one may walk up onto the Behemoth. Streams are taken away, and people fall, drive off, are swallowed or called to a game. Asked all the time, because all of that happens in many places.
func _look_after() -> void:
	var moved := false; var hands := {}
	for f: Dictionary in frogs.duplicate():
		if f.by: hands[f.by] = true
		elif not s.fac.all.has(f.at): _hop(f); moved = true
	if moved: _changed()
	for k: int in hands: var p: Sim.P = s.players[k]; if not (_feet(p) or p.dead <= 0.0 and Village.up(p)) or s.harm.safe(p) or _carries(p) or s.parts.games.plays(p): _loose(p)
	if now and frogs.is_empty(): finish(true)
func _carries(p: Sim.P) -> bool: return s.players.values().any(func(q): return q.on == -p.peer)
## All clients are told in the same moment: a stream that stands before they know it swallows goods before their eyes.
func _changed() -> void: _apply(); _told()
func _told(peer := 0) -> void: s.emit.call("frogs", _list(), peer)
func _list() -> Array: return frogs.map(func(f): return [f.i, f.at, f.by, false, f.x, f.z]) + heads.keys().map(func(k): var p: Sim.P = s.players[k]; return [heads[k].i, 0, k, true, p.pos.x, p.pos.z])
func _in_hand(p: Sim.P) -> Array: return frogs.filter(func(f): return f.by == p.peer)
## Out of the hands. In the water or beyond the edge they are gone for good. `at`: where, by the word of who had them.
func _loose(p: Sim.P, at := Vector2.INF) -> void:
	var l := _in_hand(p); if l.is_empty(): return
	if not at.is_finite() or not _reach(p, at, 0.5): at = p.p2()
	var away := at.length() > Data.PLATEAU_R or shore(s.terrain, at)
	for f: Dictionary in l:
		if away: frogs.erase(f); _deed(p.name)
		else: f.x = at.x; f.z = at.y; _hop(f)
	_changed(); if frogs.is_empty(): finish(true)
## Is there open water within reach of whoever stands there?
static func shore(t: Terrain, at: Vector2) -> bool:
	if t.wet(at.x, at.y): return true
	for r: float in [D.frogs.shore * 0.5, D.frogs.shore]: for i in 12: var q := at + Vector2.from_angle(i * TAU / 12.0) * r; if t.wet(q.x, q.y): return true
	return false
func _take(p: Sim.P, i: Variant) -> void:
	for f: Dictionary in frogs:
		if not i is int or f.i != i or not f.at or not _feet(p) or _carries(p) or s.parts.games.plays(p) or _in_hand(p).size() >= D.frogs.hands or not _reach(p, Vector2(f.x, f.z), D.frogs.reach): continue
		f.at = 0; f.by = p.peer; _changed(); return
	_told(p.peer)   # their machine has it in hand already, and is wrong
func _head(p: Sim.P, q: Sim.P) -> void:
	var l := _in_hand(p)
	if l.is_empty() or q == null or heads.has(q.peer) or not _feet(p) or not s.may_prank(p, q) or s.harm.safe(q) or s.parts.carry.weary(q) or not _reach(p, q.p2(), D.frogs.give): _told(p.peer); return
	frogs.erase(l[0]); heads[q.peer] = {i = l[0].i, t = D.frogs.head, by = p.name}; _deed(p.name); _changed(); s.toast("%s set a frog upon the head of %s." % [p.name, q.name]); if frogs.is_empty(): finish(true)
## Does a jawbone swung from there that way meet a frog at that place?
static func struck(from: Vector2, dir: Vector2, at: Vector2) -> bool: return from.distance_to(at) <= D.frogs.fling and Jawbone.way_of(from, dir, at).dot(dir) > 0.2
## Those that somebody struck with the jawbone go for good. Their own machine says which, as they saw them there.
func _smite(p: Sim.P, ids: Variant) -> void:
	if not ids is Array or not is_plague("frogs") or not _feet(p) or not s.economy.has_gear(p, "jawbone"): _told(p.peer); return
	var l := frogs.filter(func(f): return f.at and f.i in ids and _reach(p, Vector2(f.x, f.z), D.frogs.fling)); if l.is_empty(): _told(p.peer); return
	for f: Dictionary in l: frogs.erase(f); _deed(p.name)
	_changed(); if frogs.is_empty(): finish(true)
func heard(what: String, who: String, data: Array) -> void:
	if now.is_empty(): return
	match what:
		"swung": for p: Sim.P in s.players.values(): if p.name == who: blow(p); return
		"built": if is_plague("darkness") and data and data[0] == "lampstand" and counts(s.fac.of("lampstand").reduce(func(x, y): return y if y.id > x.id else x), s.home()) and s.players.values().any(func(p): return p.name == who and not Village.up(p)): _deed(who)   # the newest is the one

# ---------------------------------------------------------------- locusts
func _food() -> Array: return (s.fac.of("turbine") + s.fac.of("solar") + s.fac.of("windtrap") + s.fac.of("field") + s.fac.of("vineyard")).filter(func(b): return not Data.apart(b.center().x))   # none fly up to the clouds
func _settled() -> bool: return now.cloud.at == now.cloud.to
func _smoke(at: Vector2) -> bool: return s.fac.of("generator").any(func(b): return b.active and b.center().distance_to(at) <= D.locusts.bush)
static func _by(a: Vector2, b: Vector2) -> bool: return a.distance_to(b) <= D.locusts.wide * 2.0
## Where they go from there: not next door if there is anything else, and away from smoke if there is such a place.
func _next(from: Vector2) -> Vector2:
	var all := _food().map(func(b): return b.center()); var l := all; if from.is_finite(): l = all.filter(func(q): return not _by(q, from)); if l.is_empty(): l = all
	if l.is_empty(): return from if from.is_finite() else s.home()
	var smoke := {}; for b: Factory.B in s.fac.of("generator"): if b.active: smoke.get_or_add(Vector2i((b.center() / D.locusts.bush).floor()), []).append(b.center())
	for i in l.size():   # in any order, and the first without smoke will do
		var j := s.rng.randi_range(i, l.size() - 1); var q: Vector2 = l[j]; l[j] = l[i]; l[i] = q; if not _smokes(smoke, q): return q
	return l[0]
## `smoke`: burning bushes by the square they stand in, whose side is as long as smoke reaches. A base has hundreds of flowers and of bushes, and each against each took 25 ms.
static func _smokes(smoke: Dictionary, at: Vector2) -> bool:
	var k := Vector2i((at / D.locusts.bush).floor())
	for y in range(-1, 2): for x in range(-1, 2): for c: Vector2 in smoke.get(k + Vector2i(x, y), []): if c.distance_to(at) <= D.locusts.bush: return true
	return false
func _fly(from: Vector2, to: Vector2) -> void: now.cloud = {at = from, to = to, stay = 0.0, back = false}; now.blows = 0; _apply(); s.emit.call("locusts", [from, to, now.driven], 0)
func _swarm(dt: float) -> void:
	if _settled() and not now.cloud.back: now.cloud.stay += dt; return
	now.cloud.at = now.cloud.at.move_toward(now.cloud.to, D.locusts.speed * dt); if not _settled(): return
	if now.cloud.back: _fly(now.cloud.at, _next(now.cloud.at))
	else: _apply()
func _drive_look() -> void:
	if not _settled(): return
	var at: Vector2 = now.cloud.at
	if now.cloud.stay >= D.locusts.lands:
		if now.blows >= D.locusts.swings: _driven(now.fourth); return
		if _smoke(at) or s.fac.of("thumper").any(func(b): return b.timer > 0.0 and b.center().distance_to(at) <= D.locusts.wide): _driven(_nearest(at)); return
	if now.cloud.stay >= D.locusts.stay: _fly(at, _next(at))
func _nearest(at: Vector2) -> String:
	var who := ""; var near: float = D.locusts.by; for p: Sim.P in s.players.values(): var d := p.p2().distance_to(at); if d <= near: near = d; who = p.name
	return who
func _driven(who: String) -> void:
	now.driven += 1; _deed(who); if now.driven >= D.locusts.driven: finish(true); return
	var at: Vector2 = now.cloud.at; var to := _next(at); if not _by(to, at): _fly(at, to); return
	var way := s.home().direction_to(at); _fly(at, at + (way if way else Vector2.RIGHT) * D.locusts.away); now.cloud.back = true   # nothing but those flowers: off some way, and back to them
## Anybody struck with any blade.
func blow(p: Sim.P) -> void:
	if not is_plague("locusts") or p.on or not _settled() or p.p2().distance_to(now.cloud.at) > D.locusts.wide: return
	now.blows += 1; if now.blows == D.locusts.swings: now.fourth = p.name
	if now.blows >= D.locusts.swings: _drive_look()

# ---------------------------------------------------------------- darkness
## Only lampstands near home end it, and only those are marked and a deed.
static func counts(b: Factory.B, home: Vector2) -> bool: return b != null and b.center().distance_to(home) <= D.darkness.near
## Those of them that burn. Without power none does.
func _lamps() -> int: var h := s.home(); return s.fac.of("lampstand").filter(func(b): return not _out(b.id) and counts(b, h) and s.fac.fed(b) > 0.3).size()
func _out(bid: int) -> bool: return now and now.out.has(bid)
## By hand. With no power it burns as soon as there is some.
func _light(p: Sim.P, bid: Variant) -> void:
	if not is_plague("darkness") or not bid is int or not _out(bid): return
	if bid < 0 and p.dead <= 0.0 and Village.up(p) and s.parts.village.lamp(-bid) and s.parts.village.piece_of(p, [-bid], D.darkness.reach + (4.0 if s.trust else 0.0)): now.out.erase(bid)
	if bid < 0 or not _feet(p): return
	var b: Factory.B = s.fac.all.get(bid); if b and _reach(p, b.center(), D.darkness.reach): now.out.erase(bid); if counts(b, s.home()): _deed(p.name)

# ---------------------------------------------------------------- blood
## The springs: the open water nearest home, a little apart. The same ones every time, as long as home is where it is.
func _waters() -> Array:
	var h := s.home(); if h == _looked: return _springs
	_looked = h; _springs = []; var low: float = s.terrain.level - D.blood.deep; var r := 6.0
	while r <= D.blood.span and _springs.size() < D.blood.springs:
		for i in 24:
			var q := h + Vector2.from_angle(i * TAU / 24.0) * r
			if _springs.size() < D.blood.springs and s.terrain.bed_height(q.x, q.y) <= low and _springs.all(func(o): return Vector2(o[0], o[1]).distance_to(q) >= D.blood.apart): _springs.append([q.x, q.y])
		r += 6.0
	return _springs
func _wood(p: Sim.P) -> int: return now.wood.get(p.name, 0)
func _room(p: Sim.P) -> bool: return is_plague("blood") and _feet(p) and _wood(p) + D.blood.wood <= D.blood.carry
## Two numbers from a client, INF when they are none.
static func _place(a: Array) -> Vector2: return Vector2(a[0], a[1]) if a.size() > 1 and a.slice(0, 2).all(func(v): return (v is float or v is int) and is_finite(v)) else Vector2.INF
func _cut(p: Sim.P, a: Array) -> void:
	var at := _place(a); if not _room(p) or not at.is_finite(): return
	var t := Vector2i((at / Data.TILE).floor()); if now.cut.has(t) or not _reach(p, at, D.blood.reach): return
	now.cut[t] = true; now.wood[p.name] = _wood(p) + D.blood.wood
func _buy(p: Sim.P) -> void:
	if not _room(p) or not s.fac.of("mast").any(func(b): return _reach(p, b.center(), D.blood.mast)): return
	var c: float = D.blood.price * s.cost_mul(); if s.economy.lacks(p, {}, c): return
	s.credits -= c; now.wood[p.name] = _wood(p) + D.blood.wood
func _cast(p: Sim.P, i: Variant) -> void:
	if not is_plague("blood") or not _feet(p) or _wood(p) < D.blood.wood or not i is int or i < 0 or i >= now.springs.size(): return
	var q: Array = now.springs[i]; if q[2] or not _reach(p, Vector2(q[0], q[1]), D.blood.reach): return
	q[2] = true; now.wood[p.name] -= D.blood.wood; _deed(p.name); if now.springs.all(func(o): return o[2]): finish(true)

# ---------------------------------------------------------------- what others are told
func request(p: Sim.P, act: String, a: Array) -> bool:
	match act:
		"frog_take": _take(p, a[0] if a else null)
		"frog_free":
			if _in_hand(p) and not (Village.up(p) and p.dead <= 0.0): _loose(p, _place(a))   # up there they have nowhere to go
			else: _told(p.peer)
		"frog_smite": _smite(p, a[0] if a else null)
		"frog_head": _head(p, s.players.get(a[0]) if a and a[0] is int else null)
		"lamp_light": _light(p, a[0] if a else null)
		"wood_cut": _cut(p, a)
		"wood_buy": _buy(p)
		"wood_cast": _cast(p, a[0] if a else null)
		_: return false
	return true
func state() -> Dictionary:
	if now.is_empty(): return {}
	var r := {kind = now.kind, on = now.on, left = now.t, n = 0}; if not now.on: return r
	match now.kind:
		"frogs": r.n = frogs.size()
		"locusts": r.n = now.driven
		"darkness": r.n = _lamps(); r.out = now.out.keys().filter(func(k): return s.fac.all.has(k) or k < 0 and s.parts.village.lamp(-k))
		"blood":
			r.n = now.springs.filter(func(q): return q[2]).size(); r.springs = now.springs; r.cut = now.cut.keys(); r.wood = {}
			for p: Sim.P in s.players.values(): if _wood(p): r.wood[p.peer] = _wood(p)
	return r
func hello(_p: Sim.P) -> Dictionary:
	var r := state(); if frogs or heads: r.frogs = _list()
	if is_plague("locusts"): r.cloud = [now.cloud.at, now.cloud.to, now.driven]
	if now: r["say" if now.on else "omen"] = WORDS[now.kind][2] if now.on else WORDS[now.kind].slice(0, 2)
	return r

# ---------------------------------------------------------------- saves
## The wood in their arms and what they have done against it.
func renamed(from: String, to: String, shared: bool) -> void:
	if shared or now.is_empty(): return
	for d: Dictionary in [now.wood, now.deeds]: Part.pass_on(d, from, to, func(a, b): return maxi(a, b))
	if now.fourth == from: now.fourth = to
func keep() -> Dictionary:
	if now.is_empty() and wait < 0.0 and last == "": return {}
	var r := {wait = wait, last = last, now = now.duplicate(true)}
	if now: r.now.frogs = frogs.map(func(f): return [f.at, f.x, f.z]) + heads.keys().map(func(k): return [0, s.players[k].pos.x, s.players[k].pos.z])
	return r
static func _num(x: Variant, low: float, high: float, other: float) -> float: return clampf(x, low, high) if (x is float or x is int) and is_finite(x) else other
static func _at(x: Variant, other: Vector2) -> Vector2: return x.limit_length(1300.0) if x is Vector2 and x.is_finite() else other
static func _names(x: Variant, most: int) -> Dictionary:
	var r := {}; if x is Dictionary: for k in x: if k is String and (x[k] is int or x[k] is float) and x[k] > 0: r[k] = mini(int(x[k]), most)
	return r
func take(d: Dictionary) -> void:
	now = {}; frogs = []; heads = {}; _hunger.clear(); wait = _num(d.get("wait"), -1.0, D.every.y, -1.0); last = d.last if d.get("last") is String and D.names.has(d.last) else ""
	var n: Dictionary = d.now if d.get("now") is Dictionary else {}; if n.get("kind") is String and D.names.has(n.kind): _again(n, n.kind)
	_apply()
## The plague that was under way when the world was saved.
func _again(n: Dictionary, kind: String) -> void:
	var on: bool = n.on if n.get("on") is bool else true; var most: float = D[kind].last if on else D.omen
	now = {kind = kind, on = on, t = _num(n.get("t"), 0.0, most, most), cloud = {}, driven = int(_num(n.get("driven"), 0, D.locusts.driven - 1, 0)), blows = int(_num(n.get("blows"), 0, D.locusts.swings, 0)), fourth = n.fourth if n.get("fourth") is String else "", out = {}, springs = [], cut = {}, wood = _names(n.get("wood"), D.blood.carry), deeds = _names(n.get("deeds"), 1000)}
	if not on: return
	match kind:
		"frogs":
			if n.get("frogs") is Array: for q in n.frogs.slice(0, D.frogs.most):
				if not q is Array or q.size() < 3: continue
				var c := Vector2(_num(q[1], -1300.0, 1300.0, 0.0), _num(q[2], -1300.0, 1300.0, 0.0)); var b: Factory.B = s.fac.all.get(q[0]) if q[0] is int else null; var f := _frog(0, c)
				if b and b.kind == "belt" and not b.id in _streams(): f.at = b.id
				else: _hop(f)
			for i in frogs.size(): frogs[i].i = i + 1
			if frogs.is_empty(): now = {}
		"locusts":
			var c: Dictionary = n.cloud if n.get("cloud") is Dictionary else {}; var to := _at(c.get("to"), Vector2.INF); if not to.is_finite(): to = _next(Vector2.INF)
			now.cloud = {at = _at(c.get("at"), to), to = to, stay = _num(c.get("stay"), 0.0, D.locusts.stay, 0.0), back = c.get("back") is bool and c.back}
		"darkness": if n.get("out") is Dictionary: for k in n.out: if k is int and (k < 0 or s.fac.all.has(k) and s.fac.all[k].kind == "lamp"): now.out[k] = true   # what stands on the Behemoth is read later, see `state`
		"blood":
			if n.get("springs") is Array: for q in n.springs: if q is Array and q.size() == 3 and q[2] is bool and _num(q[0], -1300, 1300, NAN) == q[0] and _num(q[1], -1300, 1300, NAN) == q[1]: now.springs.append([q[0], q[1], q[2]])
			if now.springs.size() != D.blood.springs: now.springs = _waters().map(func(q): return [q[0], q[1], false])
			if n.get("cut") is Dictionary: for k in n.cut: if k is Vector2i: now.cut[k] = true
			if now.springs.is_empty(): now = {}
