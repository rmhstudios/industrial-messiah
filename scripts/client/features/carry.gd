extends Feature
## A friend on your shoulder, through the air, in a stream and in the Tower of Babel. The rules are in scripts/sim/parts/carry.gd.
## Whom you carry is read from what the snapshots say (`EntView.load_`), your own machine flies and floats you, everybody else sees that
## as they see you walk.

const C := Data.CARRY
var drift: Drift               ## the way down the stream you lie in, or null
var _t := 0.0; var _lie := false; var _bend := 0.0; var _slide := Vector3.ZERO   ## seconds in it, was it your own wish, until the next splash, what a turned stream has yet to make good
var _was := 0                  ## what you hung on a frame ago
var _bore := 0                 ## whom you carried a frame ago
var _kneel := 0.0; var _hurt := 0.0; var _dry := 0.0   ## _dry: until when no stream takes you, on `clock`. INF: a machine spat you out and you are still in the air
var rest := {}                 ## peer -> until when the host lets nobody lift them, on `clock`
var chain := {}                ## peer -> [first lift, kicks, when it is forgotten], on `clock`: one prank, however often they are caught. See the rules
var gone := {}                 ## peer who was sold -> until when they are hidden at most
var _shop := 0; var _shop_t := 0.0   ## the Tower you floated into, and how long you have waited for its answer
var _air := {}                 ## peer you threw -> their flight as you see it, see _fly
var clock := 0.0

func _ready() -> void: w.player.came_down.connect(_down)
func _me() -> Player: return w.player
func _asleep() -> bool: return w.title or w.player.puppet

# ---------------------------------------------------------------- what you see and press
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var p := _me(); var q := w.ents.load_()
	if p.on < 0: return {text = "{jump} break free from " + String(w.stat(-p.on)[Rows.Crew.NAME]).replace("{", "").replace("}", ""), bar = _spent()} if p.seat == 0 else {}
	if _shop: return {}
	if drift: return {text = "{walk} stand up"} if _t < 4.0 and not drift.under else {}
	if p.tumbling or p.guide.is_valid(): return {}
	if q and w.feature("village").hangs(): return {}   # there is nothing to set them down on
	if q:
		var at := _stream(o, dir) if p.seat == 0 else Vector3.INF
		return {use = "lay", text = "Lay in the stream", pos = at} if at.is_finite() else {use = "set_down", text = "Set down"}
	if p.bound or p.tools.extra or not p.hands(): return {}   # what another feature puts in them fills them
	# from where you stand on, not from the camera behind you. That one looks past your shoulder, so whoever is straight ahead of you counts too
	var best := {}; var near := C.reach as float; o += dir * maxf(0.0, (p.pos - o).dot(dir)); var eyes := p.pos + Vector3.UP * 1.7; var far := near + 1.0
	for who: int in w.ents.people:
		var a: Dictionary = w.ents.people[who]; if who == w.my_id or not SimSeats.stands(a.on, a.seat) or a.dead or a.vehicle or a.worm or not a.has("at") or w.ents.over.has(who): continue
		var d: float = p.pos.distance_to(a.at); if d > near or weary(who) or not w.may_prank(who) or (a.at - p.pos).dot(p.fwd()) <= d * 0.3: continue
		var there := _off(o, dir * far, a.at) < 0.45; if not there and (p.view.inside() or _off(eyes, dir * far, a.at) > 0.45): continue
		near = d; best = {use = "lift", id = who, text = "Carry %s" % w.stat(who)[Rows.Crew.NAME], late = true, aside = not there}   # who wants to drive off does not lift whoever stands in the way
	return best
## The host would refuse: free from the last prank, or this one has lasted long enough.
func weary(q: int) -> bool: var c: Array = chain.get(q, [clock, 0, 0.0]); return rest.get(q, 0.0) > clock or clock < c[2] and clock - c[0] >= C.most
## How much of the prank with you is over, 0 to 1.
func _spent() -> float: var c: Array = chain.get(w.my_id, [clock, 0, 0.0]); return maxf(float(c[1]) / C.kicks, (clock - c[0]) / C.most)
static func _off(o: Vector3, way: Vector3, at: Vector3) -> float: var l := Geometry3D.get_closest_points_between_segments(o, o + way, at, at + Vector3.UP * 1.8); return l[0].distance_to(l[1])
func use(t: Dictionary) -> bool:
	match t.get("use", ""):
		"lift": take_up(t.id, "lift", C.pace)
		"set_down": _put(_step_ahead())
		"lay": _put(t.pos)
	return true
func busy() -> bool: var p := _me(); return p.on < 0 or p.tumbling or drift != null or _shop != 0 or w.ents.load_() != 0
func press() -> bool:
	var q := w.ents.load_(); if q and _me().stands() and w.ents.people[q].seat == 0: _throw(q)
	return true
func guard(down: bool) -> bool: return down
func hint() -> String:
	var q := w.ents.load_(); if q == 0: return ""
	return "{hit} throw" if w.ents.people[q].seat == 0 else ""   # how to set them down stands below the crosshair
## Only `jump`, while the body is not your own, see PlayerDeeds.command.
func command(a: String) -> bool:
	if a != "jump": return false
	if _me().on < 0: _kick(); return true
	if drift: if _t > C.stand and not drift.under: _stand(Vector3.UP * 2.0)
	return drift != null or _shop != 0 or _me().guide.is_valid()

# ---------------------------------------------------------------- carrying
## Somebody onto your shoulder, seen at once. `act`: the request that asks for it, `how`: your pace meanwhile, `place`: Sim.HELPED for help.
func take_up(q: int, act: String, how: float, place := 0) -> void:
	var p := _me(); p.unbind(); p.builder.set_build(""); p.gamepad.pad_let_go(); p.act = 0; w.ents.claim(q, -w.my_id, place); p.pace = how; p.bound = true; p.manner = Figures.CARRY; _bore = q; Sfx.play("cloth", p.pos); Net.send(act, [q])
func _put(at: Vector3) -> void:
	var q := w.ents.load_(); if q == 0: return
	if w.ents.people[q].seat == 0: rest[q] = clock + C.rest; chain.erase(q)
	_down_at(q, at); _empty(); Sfx.play("cloth", at); Net.send("set_down", [_told(at)])
## A place as the host wants it: up on the Behemoth in the frame of its hull.
func _told(at: Vector3) -> Vector3: return w.feature("village").on_deck(at) if _me().decked() else at
## They stand there now, on the ground or on the deck you walk on.
func _down_at(q: int, at := Vector3.INF) -> void:
	if _me().decked(): w.ents.claim(q, _me().on, Sim.WALKS, at)
	else: w.ents.claim(q, 0, 0, at)
## Where somebody stands who is set down: a step ahead, or beside you if there is a wall.
func _step_ahead() -> Vector3:
	var p := _me(); var f := p.fwd(); var r := f.cross(Vector3.UP); if p.decked(): return w.feature("village").beside([f, r, -r, -f])
	for d: Vector3 in [f, r, -r, -f]:
		var at := p.pos + d * 0.9; var s := p.ground.surface(at + d * 0.2); if s.size() > 2 or w.fac.wall(p.pos, at + d * 0.2) or absf(s[0] - p.pos.y) > 1.2: continue
		at.y = p.ground.surface(at)[0]; return at
	return p.pos
func _throw(q: int) -> void:
	var p := _me(); var from: Vector3 = w.ents.people[q].at; var v: Vector3 = p.fwd() * C.throw.x + Vector3.UP * C.throw.y + Vector3(p.vel.x, 0, p.vel.z) + (w.feature("village").drift() if p.decked() else p.walk.push)
	_empty(); hurl(q, from, v); Sfx.play("swing", from); Net.send("throw", [_told(from), v, q])
## You let go of them there with that speed: their flight is seen at once. The great eagle does it too, see features/wings.gd.
func hurl(q: int, from: Vector3, v: Vector3) -> void: w.ents.claim(q, 0, 0, from); _air[q] = {at = from, v = v, from = from, path = PackedVector3Array(), down = 0.0, flew = 0.0, fell = 0.0, ease = 0.0, pace = 0.0}; _fly(q, 0.0)
func _empty() -> void: _bore = 0; if _me().manner == Figures.CARRY: _me().unbind()
## You see your throw at once, by the same rule as PlayerFlight.fling. What their own machine makes of it arrives a round trip or two later, on the
## same path. So yours runs to its end, and theirs takes over once it has come down as well, or has left the path: then they hit something you do not see.
func _fly(q: int, dt: float) -> void:
	var a: Dictionary = _air[q]; var b: Dictionary = w.ents.people.get(q, {}); var p := _me()
	if b.is_empty() or not SimSeats.stands(b.on, b.seat) or b.vehicle or b.worm or gone.has(q): _air.erase(q); w.ents.over.erase(q); return
	if a.down == 0.0:
		a.v.y -= Player.G * dt; var s := p.walls.slid(a.at, Vector3(a.v.x, 0, a.v.z) * dt); a.v *= s[1]; a.at = s[0]; a.at.y += a.v.y * dt; a.path.append(a.at)
		var f: float = p.ground.surface(a.at, Solid.STEP + maxf(0.0, -a.v.y * dt))[0]; var deck: float = w.feature("village").floor_at(a.at); if a.at.y <= maxf(f, deck): a.at.y = maxf(f, deck); a.down = dt; if deck > f: a.spot = w.feature("village").on_deck(a.at)
	else: a.down += dt; if a.has("spot"): a.at = w.feature("village").off_deck(a.spot)
	if a.ease == 0.0:
		var shown: float = b.beat.lag + 0.1   # what they say is drawn that much later
		if b.anim & 31 == Figures.TUMBLE: a.flew += dt; a.fell = 0.0
		elif a.flew > 0.0: a.flew += dt; a.fell += dt
		if b.dead or a.fell > shown or a.down > 1.5 or a.flew > shown and _astray(a, b.pos): _over(a, b)
	a.ease += a.pace * dt; if a.ease >= 1.0: _air.erase(q); w.ents.over.erase(q); return
	w.ents.over[q] = [a.at.lerp(b.pos, smoothstep(0.0, 1.0, a.ease)), b.yaw, b.yaw, Figures.DEAD if b.dead else Figures.TUMBLE if a.down == 0.0 else (b.anim & 31 if a.pace > 0.0 else (Figures.FLOAT if not a.has("spot") and _wet(a.at) else 0))]
## From here on the picture goes over to where they really are.
static func _over(a: Dictionary, b: Dictionary) -> void: if a.pace == 0.0: a.pace = 1.0 / clampf(a.at.distance_to(b.pos) / 8.0, 0.25, 1.0)
## Off the path you see them on. Before their own flight begins they are still where they hung on you.
static func _astray(a: Dictionary, at: Vector3) -> bool:
	for q: Vector3 in a.path: if q.distance_to(at) < 0.8: return false
	return a.from.distance_to(at) > 0.8

# ---------------------------------------------------------------- being carried
func _kick() -> void:
	var p := _me(); if p.seat != 0 or p.dead: return
	var c: Array = chain.get_or_add(w.my_id, [clock, 0, clock + C.rest]); c[1] += 1; Sfx.play("cloth", p.pos); if w.me(): w.figs.nat.restart(w.me().fig)
	if c[1] < C.kicks: Net.send("kick"); return
	var by: Dictionary = w.ents.people.get(-p.on, {}); var at := p.pos; if by: var side := Basis(Vector3.UP, by.yaw) * Vector3(-0.5, 0, 0); if p.ground.surface(at + side).size() < 3: at += side
	_was = 0; chain.erase(w.my_id); p.seating.climb("kick", [], 0, 0, at)   # free at once, and the host is asked how it sees that

# ---------------------------------------------------------------- the stream
## Running water in a stream there. Its burrows have none.
func _wet(at: Vector3) -> bool: return w.pool.nat.deep(at).x > 0.0 and Drift.start(w.fac, Vector2(at.x, at.z)) != null
## The middle of the running stream you look at within 3 m, or INF.
func _stream(o: Vector3, dir: Vector3) -> Vector3:
	for i in 60:
		var q := o + dir * i * 0.2; var b: Factory.B = w.fac.at(Factory.tile(q)); if b == null or not Factory.beltlike(b): continue
		var c := b.center(); var at := Vector3(c.x, _level(b, c, Vector2.ZERO), c.y); if q.y > at.y + 0.1 or q.y < at.y - 0.6: continue
		return at if at.distance_to(_me().pos) < 3.0 and _wet(at) else Vector3.INF
	return Vector3.INF
## Height of the water, as BuildView._place lays it. `along`: which way it runs there.
func _level(b: Factory.B, at: Vector2, along: Vector2) -> float:
	var deck := w.fac.level_at(b.pos); if not is_nan(deck): return deck + 0.30
	var c := b.center(); var d := along if along else Vector2(Factory.DIRS[b.rot]); return lerpf(w.terrain.height(c.x - d.x, c.y - d.y), w.terrain.height(c.x + d.x, c.y + d.y), clampf((at - c).dot(d) * 0.5 + 0.5, 0.0, 1.0)) + 0.30
func _into(wish: bool) -> void:
	if clock < _dry and not wish: return
	var p := _me(); drift = Drift.start(w.fac, p.p2()); if drift == null: return
	p.unbind(); p.builder.set_build(""); p.gamepad.pad_let_go(); p.act = 0; p.dodge_t = 0.0; p.manner = Figures.FLOAT; p.bound = true; p.guide = _float; p.ground_speed = 0.0; _t = 0.0; _bend = 1.2; _slide = Vector3.ZERO; _lie = wish; _hurt = w.hurt
	p.hop(_afloat()); _splash(); if wish: Net.send("lay")
func _afloat() -> Vector3: var b: Factory.B = w.fac.at(Factory.tile(Vector3(drift.at.x, 0, drift.at.y))); return Vector3(drift.at.x, _level(b, drift.at, drift.dir) if b and Factory.beltlike(b) else _me().pos.y, drift.at.y)
func tip() -> String: return "hold {kneel} lie down" if can_lie() else ""
## On your own feet in running water.
func can_lie() -> bool: var p := _me(); return p.on == 0 and p.grounded and p.hands() and p.builder.build == "" and not busy() and _wet(p.pos) and w.feature("lazarus").beside() == 0
func _splash() -> void: var p := _me().pos; w.fx.burst("splash", p); Sfx.play("splash", p, 0.5)
func _float(dt: float) -> void:
	var p := _me(); _t += dt; if _t > C.stand and p.walk.wish().length() > 0.3 and not drift.under: _stand(Vector3.UP * 2.0); return
	var from := drift.at; var turned := drift.dir; var below := drift.under; var how := drift.step(dt, Vector2(-sin(p.yaw), -cos(p.yaw)))
	var jump := drift.at - from; if jump.length() > drift.speed * dt + 0.1 and not below: _slide -= Vector3(jump.x, 0, jump.y)   # a stream was turned underneath: they are there, the picture follows
	_slide *= exp(-dt * 8.0); _bend -= dt; if _bend <= 0.0 and absf(turned.angle_to(drift.dir)) > 0.02 and not drift.under: _bend = 1.2; _splash()
	var ground := w.terrain.height(drift.at.x, drift.at.y); var at := Vector3(drift.at.x, ground - 2.5, drift.at.y) if drift.under else _afloat()
	at.y = lerpf(p.pos.y, at.y, 1.0 - exp(-dt * 20.0))   # into a burrow and out of it as well
	p.pos = at + _slide; p.vel = Vector3.ZERO; p.grounded = false; p.focus = _above(ground, dt)
	p.body_yaw = lerp_angle(p.body_yaw, atan2(-drift.dir.x, -drift.dir.y), 1.0 - exp(-dt * 8.0))
	match how:
		Drift.OUT: _stand(Vector3(drift.dir.x, 0, drift.dir.y) * drift.speed)
		Drift.SPIT: _spit()
		Drift.SOLD: _enter()
## What the picture follows through a burrow, a moment before it and a moment after: over the ground, over the mounds at both ends and what
## stands between them, or the camera would be in them, or in the earth with the body. INF anywhere else: then it follows the body.
func _above(ground: float, dt: float) -> Vector3:
	var p := _me(); var top := ground; var hole := drift.under; var way := Vector3(drift.dir.x, 0, drift.dir.y)
	for i in range(-6, 5):   # half a second ahead, and back to where the camera is
		var q := p.pos + way * (drift.speed * 0.1 * i if i > -3 else p.view.dist * (i + 2) * 0.25); var b: Factory.B = w.fac.at(Factory.tile(q)); if b == null or Factory.beltlike(b) and b.kind != "tunnel": continue
		if b.kind == "tunnel" and i > -3: hole = true
		top = maxf(top, maxf(b.data.xf.origin.y + Data.TOP.get(b.type, 2.0), w.solid.ground(Vector3(q.x, q.y + 12.0, q.z), 0.0).x))
	return Vector3(p.pos.x, lerpf(p.focus.y if p.focus.is_finite() else p.pos.y, top, 1.0 - exp(-dt * 8.0)), p.pos.z) if hole else Vector3.INF
## Up, wherever they are: just out of a burrow the body is still coming up.
func _stand(v: Vector3) -> void: var p := _me(); drift = null; p.unbind(); _rise(); p.vel = v; p.grounded = false; p.anim = 0
func _rise() -> void: var p := _me(); p.pos.y = maxf(p.pos.y, w.terrain.height(p.pos.x, p.pos.z))
## No machine takes people: aside, where nothing is built, and up.
func _spit() -> void:
	_rise(); var p := _me(); var d := Vector3(drift.dir.x, 0, drift.dir.y); drift = null; var r := d.cross(Vector3.UP); var from := p.pos - d * 0.4 + Vector3.UP * 0.2
	for side: Vector3 in [r, -r, -d]: if p.ground.surface(from + side * 1.6).size() < 3: r = side; break
	p.flight.fling(r * 4.0 + Vector3.UP * C.spit, from); _dry = INF; _splash()   # or two streams side by side would throw them to and fro for ever

# ---------------------------------------------------------------- the Tower
func _enter() -> void:
	var p := _me(); _shop = drift.into.id; _shop_t = 0.0; var c := drift.into.center(); w.ents.over[w.my_id] = []; p.focus = Vector3(c.x, w.terrain.height(c.x, c.y) + 9.0, c.y); p.guide = _wait; Net.send("sell", [_shop])
func _wait(dt: float) -> void:
	var p := _me(); p.vel = Vector3.ZERO; p.ground_speed = 0.0; _shop_t += dt; if _shop_t > 1.0 and not gone.has(w.my_id): _refused()
func _refused() -> void:
	_shop = 0; _show(w.my_id); if drift: _spit()
	else: _me().unbind()
func _hide(q: int) -> void: gone[q] = clock + C.gone + 1.0; w.ents.over[q] = []; _air.erase(q)
func _show(q: int) -> void:
	gone.erase(q); if w.ents.over.get(q, [0]).is_empty(): w.ents.over.erase(q)

func on(m: String, d: Variant) -> bool:
	match m:
		"kicked": if d[0] != w.my_id and w.ents.people.has(d[0]): w.figs.nat.restart(w.ents.people[d[0]].fig); Sfx.play("cloth", w.ents.people[d[0]].get("at", Vector3.ZERO))
		"loose": chain.erase(d[0]); _never(d[0])
		"rests": rest[d[0]] = clock + d[1]; chain.erase(d[0])   # exactly so long: in a game it gets shorter
		"missed": _never(d[0])
		"thrown":
			_show(d[0]); if d[0] == w.my_id: _thrown(d[1], d[2], d[3])
			elif d[1] and d[1] != w.my_id: Sfx.play("swing", d[2])
		"sold":
			_hide(d[0]); var b: Factory.B = w.fac.all.get(d[2]); if b: var at := w.terrain.at(b.center()) + Vector3.UP * 3.0; w.fx.burst("splash", at); Sfx.play("silver", at)
		"spat": if _shop == d[0]: _refused()
		_: return false
	return true
## They were free before your throw arrived: it never was.
func _never(q: int) -> void: if _air.has(q) and w.ents.people.has(q): _over(_air[q], w.ents.people[q])
func _thrown(by: int, from: Vector3, v: Vector3) -> void:
	var p := _me(); drift = null; _shop = 0; _was = 0
	if by == 0: v += _clear(from)
	p.flight.fling(v, from)
## Out of the sky they come down over a trade mast: a little to the side, on free ground.
func _clear(from: Vector3) -> Vector3:
	for i in 8: var d := Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)); if _me().ground.surface(w.terrain.at(Vector2(from.x + d.x * 5.0, from.z + d.z * 5.0)))[1] == null: return d * 5.0 / C.fall
	return Vector3.ZERO
## Who is resting and who is gone, for those who missed the message or whose message went astray.
func state(d: Dictionary) -> void:
	for q: Array in d.get("rest", []): rest[q[0]] = maxf(rest.get(q[0], 0.0), clock + q[1])
	var own: Array = chain.get(w.my_id, []); chain.clear(); for q: Array in d.get("chain", []): chain[q[0]] = [clock - q[1], q[2], clock + q[3]]
	if own and _me().on < 0:   # your own kicks are ahead of what the host has counted, unless it counts another prank
		var c: Array = chain.get_or_add(w.my_id, own); if absf(c[0] - own[0]) < C.rest * 0.5: own[1] = maxi(own[1], c[1]); own[2] = c[2]; chain[w.my_id] = own
	for q: int in d.get("gone", []): if not gone.has(q) and q != w.my_id: _hide(q)

## The end of a fling, whoever flung you, if it is on the ground: running water takes you along, unless you are walking already.
func _down() -> void: if not _asleep() and _me().on == 0 and _me().walk.wish().length() <= 0.3 and _wet(_me().pos): _into(false)

func step(dt: float) -> void:
	clock += dt; for q in _air.keys(): _fly(q, dt)
	for q in gone.keys():   # nobody stays hidden, whatever message was lost
		var b: Dictionary = w.ents.people.get(q, {}); if clock > gone[q] or b.is_empty() or b.dead or b.vehicle or b.worm or b.on: _show(q)
	for q in w.ents.over.keys(): if not w.ents.people.has(q): w.ents.over.erase(q); _air.erase(q)
	if _asleep(): return
	var p := _me(); var mine := w.ents.load_(); if _dry == INF and not p.tumbling: _dry = clock + C.dry
	# whom you carry
	if mine and (p.dead or p.vehicle or p.worm or not p.stands() or p.tumbling): _down_at(mine); mine = 0
	if mine and _bore == 0: p.unbind(); p.builder.set_build(""); p.gamepad.pad_let_go(); p.bound = true; p.manner = Figures.CARRY; p.pace = C.pace if w.ents.people[mine].seat == 0 else C.help   # the host's doing
	elif mine == 0 and _bore: _empty()
	_bore = mine
	# who carries you
	if p.on < 0 and p.seat == 0:
		if not chain.has(w.my_id) or _was != p.on and clock >= chain[w.my_id][2]: chain[w.my_id] = [clock, 0, 0.0]
		chain[w.my_id][2] = clock + C.rest
	elif p.on < 0: pass
	elif _was < 0 and not p.tumbling and not p.dead and p.on == 0 and _wet(p.pos): _into(false)   # laid down there
	_was = p.on
	# what ends a float or a sale from outside: held, fallen, at a wheel, flung by somebody else
	if (drift or _shop) and not p.guide.is_valid(): drift = null; _shop = 0; _show(w.my_id)
	if _shop and gone.is_empty() and _shop_t > 1.5: _refused()
	if drift and not drift.under and not _shop and w.hurt > _hurt + 0.001: _stand(Vector3.UP * 2.0)
	_hurt = w.hurt
	# lying down by yourself
	_kneel = _kneel + dt if p.held("kneel") and can_lie() else 0.0
	if _kneel > 0.5: _kneel = 0.0; _into(true)

## The four poses need nothing of their own but the bodies, which are there. What they do to cloaks and hair is seen here once.
func warm(stand: Node3D) -> void:
	var n := w.figs.nat; var ids := []; for a in 4: ids.append(n.spawn(0, 0.01)); n.put(ids[a], stand.position + Vector3(a, 0, 0), 0.0, 0.0, Figures.CARRY + a, 0.0, 0.0, 0, 0.0, 0.0)
	stand.tree_exiting.connect(func(): for i in ids: n.release(i))
