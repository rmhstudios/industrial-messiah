extends Feature
## Riding along with others. The seat is taken here at once, from what you see, and whoever gets off keeps the speed of what carried them.
## The rules are in scripts/sim/parts/village.gd.

const V := Data.VILLAGE; const FAST := 60.0   ## FAST: m/s, no leap is faster
var _on := 0; var _seat := 0; var _at := Vector3.INF; var _vel := Vector3.ZERO; var _sure := false   ## where you sat a frame ago, how fast that place moves, and has the host agreed that you sit there
var _yaw := 0.0; var _whip := 0.0; var _side := 0.0; var _rest := 0.0             ## the serpent you steer: where it looked, seconds of a hard turn, to which side
var _said := ""                                                                  ## who shook you off, while you fly

func busy() -> bool: return _said != "" and w.player.tumbling
func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	var p := w.player; if p.tumbling: return {text = _said} if _said else {}
	if w.playing(): return {}   # no seats, beds or chests in a game
	if p.decked(): return _offer() if p.hands() and w.ents.load_() == 0 else {}
	if p.on or p.vehicle or p.worm or not p.hands() or w.ents.load_(): return {}   # with a friend on your shoulder the prompt is to set them down, see Carry
	var best := {}; var least := INF
	for e: Dictionary in w.ents.view.values():
		if e.driver == 0 or e.driver == w.my_id or seats(e) == 0: continue
		var far := _far(e); if far < least and not _drowned(e) and place(e) >= 0: least = far; best = {use = "along", id = e.id, text = "Ride along", late = true, aside = true}   # a seat within reach, wherever you look: whatever you do look at goes first
	return best
static func seats(e: Dictionary) -> int: return 0 if e.sub in Data.LENT else Data.BROOD.seats - 1 if e.sub == "crooked" else V.seats.get(e.sub if Data.GIANTS.has(e.sub) else e.kind, 0)
## Metres to where one gets on, or INF.
func _far(e: Dictionary) -> float:
	var at := w.player.p2()
	if e.kind == "worm":
		if e.state != "ride" or e.spd > V.slow or not w.ents.worms.known(e.id): return INF
		var r: Vector3 = w.ents.worms.back(e.id, EntView.RING).origin; var far := Vector2(r.x, r.z).distance_to(at); return far if far < V.flank * EntView.girth(e.sub) else INF
	var up: float = e.x - w.player.pos.y if e.kind in Data.FLIES else w.ents.high(e); var gap := w.ents.gap(e, at); return gap if gap < V.near and up < V.high and not w.ents.aloft(e) else INF
## Do its seats lie under water? As Sim.seats.swamped sees it.
func _drowned(e: Dictionary) -> bool: return w.fac.water > -INF and not e.kind in ["worm", "boat"] and (e.x if e.kind in Data.FLIES else w.ents.ground(e.pos)) + 1.5 < w.fac.water
## The first place nobody has, or -1.
func place(e: Dictionary) -> int:
	var taken := w.ents.people.values().filter(func(p): return p.on == e.id).map(func(p): return p.seat)
	for i in seats(e): if i not in taken: return i
	return -1
func use(t: Dictionary) -> bool:
	match t.get("use", ""):
		"deck_bed":
			var c: Feature = w.feature("callings"); if c: c.bed = -t.b.id
			Net.send("deck_bed", [t.b.id]); return true
		"calling": w.hud.open("callings"); return true
		"deck_load": w.guess.act("deck_load", [t.b.id]); Sfx.play("drop", w.player.pos); return true
		"deck_market": w.hud.open("market"); return true
		"deck_stores": w.hud.open("stores"); return true
	var e: Dictionary = w.ents.view.get(t.get("id", 0), {}); var i := place(e) if e else -1; if t.get("use", "") != "along" or i < 0: return false
	w.player.seating.climb("along", [e.id, i], e.id, i, w.player.pos); Sfx.play("cloth", w.player.pos); return true

func state(d: Dictionary) -> void: w.fac.extra.store = float(d.get("store", 0.0)); w.fac.extra.mast = bool(d.get("mast", false))
## The same deck as on the host, for asking what may stand where. Most worlds never have one.
var deck: Deck: get = _get_deck
var _deck: Deck
func _get_deck() -> Deck:
	if _deck == null: _deck = Deck.new(w); _deck.solid = Solid.make(); _legs = Solid.new(_deck.solid, _deck.fac, _stops, Rect2i(Vector2i.ZERO, Deck.TILES))
	return _deck
func hello(d: Dictionary) -> void:
	if d.has("rows"): _load(d.rows)
	if d.has("aboard"): put(d.aboard[0], d.aboard[1])
func on(m: String, d: Variant) -> bool:
	match m:
		"flung": _flung(d)
		"dadd": _added(d)
		"dchest": var b := deck.piece(d[0]); if b and b.kind == "crate": b.data.chest = d[1]
		"ddel":
			var l := []; for i: int in d: _felled.erase(i); l.append_array(deck.take(i))
			_went(l)
		"deck": _load(d)
		"aboard": put(d[0], d[1])
		"dshot": view.shoot(d[0], d[1])
		_: return false
	return true
func _flung(d: Array) -> void:
	var p := w.player; var claws: bool = p.on > 0 and p.seat == Data.CLAWS.seat and w.ents.view.get(p.on, {}).get("kind", "") == "eagle"; p.seating.be_held(0, 0, p.pos); p.flight.fling(d[0]); _on = 0; if not p.tumbling: return
	_said = ("%s let go of you" if claws else "%s shook you off") % String(w.stat(d[1])[Rows.Crew.NAME]).replace("{", "").replace("}", ""); Pad.buzz(1.0, 1.0, 0.25); w.shake(0.4)

func step(dt: float) -> void:
	var p := w.player; if not p.tumbling: _said = ""
	_leap(p, dt); _steer(p, dt); _keep(p)
	var e: Dictionary = w.ents.view.get(w.ents.hull, {}); view.visible = e.get("node") != null; if not view.visible: rungs.visible = false; _long = 0.0; return
	_let_down(e, dt); if _stale: _stale = false; view.stand(_deck.fac.all.values().filter(func(b): return b.id > Deck.FLOORS) if _deck else [])
	view.transform = e.node.transform; if _deck == null or deck.pieces() == 0: return
	var who: Array[Vector3] = []; if view.doors:
		if p.decked(): who.append(q)
		for x: Dictionary in w.ents.people.values(): if x.has("at") and EntView.frame(x.on, x.seat) == e.id: who.append(view.transform.affine_inverse() * x.at)
	view.step(dt, who)
## A plan in your hand goes with you onto the deck and off it, if what it shows can stand there too.
func _keep(p: Player) -> void:
	var now := p.decked(); if now != _of and p.stands() and _plan_ != "" and not p.dead: p.builder.set_build(p.builder.build if p.builder.build else _plan_)   # anew, because it is drawn in another frame
	_of = now; _plan_ = p.builder.build
func _leap(p: Player, dt: float) -> void:
	if p.decked(): _on = 0; return
	var on_: int = p.on if p.on > 0 and p.seat < Sim.BELLY else 0
	if on_ == 0:
		if _on and _sure and p.on == 0 and not (p.dead or p.vehicle or p.worm or p.tumbling): p.vel = _vel.limit_length(FAST) + Vector3.UP * 2.0; p.grounded = false
		_on = 0; return
	if on_ != _on or p.seat != _seat: _on = on_; _seat = p.seat; _vel = Vector3.ZERO
	elif dt > 0.0 and p.pos.distance_to(_at) < 90.0 * dt: _vel = _vel.lerp((p.pos - _at) / dt, 1.0 - exp(-dt * 20.0))   # a longer step is no flight: you were only just put there
	_at = p.pos; _sure = p.sat
## Two seconds of a hard turn throw off the last one behind you. Who will not have it stays, the host knows.
func _steer(p: Player, dt: float) -> void:
	_rest = maxf(0.0, _rest - dt); var e: Dictionary = w.ents.view.get(p.worm, {}) if p.worm else {}; if e.is_empty(): _whip = 0.0; return
	var by := angle_difference(_yaw, e.yaw) / maxf(dt, 0.001); _yaw = e.yaw; if absf(by) < V.whip or signf(by) != _side: _whip = 0.0; _side = signf(by); return
	_whip += dt; if _whip < V.whip_t or _rest > 0.0 or not w.ents.people.values().any(func(other): return other.on == e.id and other.seat < Sim.BELLY): return
	_whip = 0.0; _rest = V.rest; Net.send("along_shake")

# ---------------------------------------------------------------- walking on the deck
## Up there you are where you are on the hull, and it takes you along: `q` is what counts, and what others are told. Your view and your
## body turn with it, your speed is what you have on it. Nobody presses a key for getting on or off, see `reach` and `leave`.
const LOW := 1.6; const LIFT := 5.0; const HALT := 1.0; const HOP := 0.2; const RIM := 18.5   ## metres the first step may be above your feet, m/s at which it lifts you, seconds until it is tried again after a refusal, longest step in one go, z behind which a hill can stand higher than stair and shell
var q := Vector3.ZERO                                                ## where you stand, in the frame of the hull
var _up := 0                                                         ## the hull `q` counts from. 0: you are not up there
var _low := 0.0; var _shy := 0.0                                     ## how far your feet still are below the step, seconds until you may get on again
var _hull := 0; var _was := Transform3D.IDENTITY; var _is := Transform3D.IDENTITY; var _then := 0.0; var _span := 0.016   ## the hull a frame ago and now, when that was, and the time between

func _follow(e: Dictionary) -> void:
	var t: Transform3D = (e.node as Node3D).transform; _was = t if _hull != e.id else _is; _is = t; _hull = e.id; _span = maxf(w.ents.now - _then, 0.001); _then = w.ents.now
func _turned() -> float: return _is.basis.get_euler().y
## How fast that place on the hull moves, in the world.
func drift(at := q) -> Vector3: return ((_is * at - _was * at) / _span).limit_length(FAST)
func on_deck(at: Vector3) -> Vector3: return _is.affine_inverse() * at
func off_deck(at: Vector3) -> Vector3: return _is * at
## [place, yaw of the hull, its id], for whoever is told where you are.
func place_() -> Array: return [q, _turned(), w.player.on]
## Up there from now on, says the host: you woke in your bed, were set down or lie there.
func put(eid: int, at: Vector3) -> void:
	var p := w.player; if p.on != eid or p.seat != Sim.WALKS: p.seating.be_held(eid, Sim.WALKS, p.pos)
	q = at; _up = eid; _low = 0.0; _down = -1.0; p.vel = Vector3.ZERO; p.grounded = true; var e: Dictionary = w.ents.view.get(eid, {}); if e and e.node: _follow(e); _grasp(); p.hop(_is * q)
## You hung on the ladder there: you do again, as far down as it reaches now. Where it is not let down you stand on the lowest step.
func _grasp() -> void:
	if not Deck.hangs(q): return
	var far := minf(_gap(), RUNG * RUNGS); if far > SHORT: _hold_on(clampf(-(_tie().affine_inverse() * (_is * q)).y, 0.0, far)); _slack = Vector3.ZERO; q = _rung(); return
	q = Vector3(Deck.LADDER.x, 0, Deck.STAIR[0].x - 0.05); q.y = Deck.stair_y(q)
func refused() -> void: _up = 0; _down = -1.0; _shy = HALT

## What is under the feet there, built or grown. -INF: nothing.
func _under(at: Vector3, most := Deck.STEP) -> float: return maxf(Deck.floor_y(at), deck.surface(at, most)[0] if Deck.on_top(at) else -INF)
## Where the tail stands in a slope, the slope is higher than its steps.
func _floor(at: Vector3, most := Deck.STEP) -> float:
	var f := _under(at, most); if at.z > RIM and f > -INF: var o := _is * Vector3(at.x, f, at.z); f += maxf(0.0, w.terrain.height(o.x, o.z) - o.y)
	return f
## Height of the deck, the stair or a roof just below a place in the world, or -INF.
func floor_at(at: Vector3) -> float:
	if not _here(): return -INF
	var o := on_deck(at); if not Deck.on_top(o) and Deck.stair_y(o) < 0.0: return -INF
	var f := _under(o); return (_is * Vector3(o.x, f, o.z)).y if o.y > f - 1.5 else -INF
## Is there a hull whose place is known in this frame?
func _here() -> bool: return _hull != 0 and w.ents.view.has(_hull)
## The first of these ways with a free place a step away, else where you stand.
func beside(ways: Array) -> Vector3:
	for d: Vector3 in ways:
		var o := q + d.rotated(Vector3.UP, -_turned()) * 0.9; var f := _under(o); if deck.surface(o).size() > 2 or deck.wall(q, o) or Deck.rail(q, o) or _post(o) or absf(f - q.y) > 1.2: continue
		return _is * Vector3(o.x, f, o.z)
	return w.player.pos
static func _post(at: Vector3) -> bool: return Deck.POSTS.any(func(c): return Vector2(at.x - c.x, at.z - c.y).length() < c.z + 0.3)
## Does something up there stand between the camera and whoever it follows?
func shut(from: Vector3, to: Vector3) -> bool:
	var a := on_deck(from); var b := on_deck(to); var f := Deck.Y if Deck.on_top(b) else maxf(Deck.shell_y(b), Deck.stair_y(b)); if b.y < f + 0.35 or Vector2(b.x - Deck.POSTS[0].x, b.z - Deck.POSTS[0].y).length() < Deck.POSTS[0].z + 0.4 and b.y < Deck.Y + 7.0: return true
	if deck.pieces() == 0 or not Deck.on_top(b): return false
	var r: Factory.B = deck.fac.piece(Deck.tile(b), 1); var far := a.distance_to(b); return deck.solid.reach(a - Deck.AT, (b - a) / maxf(far, 0.001), far) < far - 0.01 or deck.wall(a, b) != null or r != null and a.y < r.level + Data.ROOM_H and b.y > r.level + Data.ROOM_H - 0.2
func bed_by(at: Vector3, far: float) -> bool: return _here() and _deck != null and deck.of("bed").any(func(b): return Deck.place(b).distance_to(on_deck(at)) <= far)

## On the ground, after everything has moved: you walk up the stair, or come down on it or on the garden out of the air.
func reach(dt: float) -> void:
	var p := w.player; _up = 0; _down = -1.0; _shy = maxf(0.0, _shy - dt); var e: Dictionary = w.ents.view.get(w.ents.hull, {}); if e.is_empty() or e.node == null: _hull = 0; return
	_follow(e); var at := on_deck(p.pos); if _shy > 0.0 or w.playing() or absf(at.x) > 40.0 or absf(at.z - 5.0) > 60.0 or at.y > 60.0: return   # wider than the hull: on a slope the end of the ladder is far from under it
	var v := drift(at); var s := Deck.stair_y(at)
	if p.grounded:
		var way := p.walk.wish().rotated(Vector3.UP, -_turned()).z; if way > -0.1: return
		if s > 0.0 and at.z > RIM and at.y > s - LOW and at.y < s + 0.6: _board(e, at, s - at.y, v); return
		var o := _tie().affine_inverse() * p.pos; var far := _gap(); if way < -0.5 and far > SHORT and _lies() and absf(o.x) < WIDE and absf(o.z - 0.2) < 0.8 and o.y < -0.7 and o.y > -minf(far, RUNG * RUNGS) - 1.0: _board(e, at, 0.0, v); _hold_on(minf(-o.y, minf(far, RUNG * RUNGS)))
	elif p.vel.y < v.y:
		var f := _under(at); if (Deck.on_top(at) or s > 0.0) and at.y < f + 2.0 and at.y > f - (1.5 if Deck.on_top(at) else 0.6): _board(e, at, 0.0, v)
func _board(e: Dictionary, at: Vector3, low: float, v: Vector3) -> void:
	var p := w.player; if (_is * at).y < w.fac.water - Data.FLOOD.swim: return   # one swims over it
	q = at; _up = e.id; _low = maxf(0.0, low); p.vel -= v; p.seating.tread(e.id, "deck_on", [e.id, at])
## Over the edge or off the last step: in the world again, as fast as you were on the hull and it under you.
func leave() -> void:
	var p := w.player; var v := drift(); p.vel += v; _up = 0; _low = 0.0; p.grounded = p.vel.y <= v.y + 0.1 and p.pos.y - p.ground.surface(p.pos)[0] < 0.45; if p.grounded: p.vel.y = 0.0
	p.seating.tread(0, "deck_off", [p.pos])

## In place of what Player does on the ground.
func walk(dt: float) -> void:
	var p := w.player; var e: Dictionary = w.ents.view.get(p.on, {}); if e.is_empty() or e.node == null: p.vel = Vector3.ZERO; p.ground_speed = 0.0; return
	_follow(e); if _up != p.on: q = deck.rest(on_deck(p.pos)); _up = p.on; _low = 0.0; _down = -1.0
	var yaw := _turned(); var by := angle_difference(_was.basis.get_euler().y, yaw); p.yaw = wrapf(p.yaw + by, -PI, PI); p.body_yaw = wrapf(p.body_yaw + by, -PI, PI); p.vel = p.vel.rotated(Vector3.UP, by)
	if p.dead: p.vel = Vector3.ZERO; p.ground_speed = 0.0; p.act = 0; p.pos = _is * q; return
	if p.guide.is_valid(): p.act = 0; p.guide.call(dt); p.anim = p.manner; p.pos = _is * q; return
	if hangs(): _climb(dt); return
	q.y += _low; var flown := p.tumbling; var wd := Vector3.ZERO if flown else p.walk.wish(); var way := wd.rotated(Vector3.UP, -yaw); var sneak := p.held("sneak")
	if flown: p.vel.y -= Player.G * dt
	else: p.walk.is_heavy = p.heavy(); p.walk.wade = 0.0; p.walk.yaw_was = p.yaw; p.ground.built = true; p.walk.stride(dt, wd, p.walk.best(sneak), Deck.stair_y(q + way) - q.y)
	var v := p.vel.rotated(Vector3.UP, -yaw); var free := _go((Vector3(v.x, 0, v.z) + Deck.slides(q)) * dt); if free != Vector3.ONE: p.vel = (v * free).rotated(Vector3.UP, yaw)
	if flown: p.ground_speed = Vector2(v.x, v.z).length()
	if not flown and p.grounded and p.vel.y <= 0.0 and way.z > 0.1 and q.z > Deck.STAIR[0].x and Deck.strip(q) and _lies() and _gap() > SHORT:   # over the last step: only what is left of this picture's time counts on the ladder
		var left := clampf((q.z - Deck.STAIR[0].x) / maxf(v.z, 0.1), 0.0, dt); q.z = Deck.STAIR[0].x; q.y = Deck.STAIR[0].y; _low = 0.0; _hold_on(0.0); _climb(left); return
	var reach_up := _rise(p.vel.y * dt); var f := _floor(q, reach_up); var there := _is * Vector3(q.x, maxf(f, -50.0), q.z); p.floor_below = there.y   # a press in the air asks how near the floor is
	if flown:
		p.flight.roll_on(dt); if q.y <= f: q.y = f; p.pos = there; p.flight.alight()
	else:
		if q.y <= f or p.grounded and q.y - f < Deck.STEP and p.vel.y <= 0.0: p.ground.touch(there); q.y = f
		else: p.grounded = false
		p.walk.turn_hips(dt, wd); p.signs.pose_body(dt, sneak, wd.length() > 0.1, false, q.y - f if f > -INF else 9.0)
	q.y -= _low; _low = move_toward(_low, 0.0, dt * LIFT); p.pos = _is * q
	if f == -INF: p.vel += Deck.slides(q).rotated(Vector3.UP, yaw); leave()
	elif q.z > RIM and Deck.stair_y(q) > 0.0 and way.z > 0.1 and p.grounded and p.pos.y < w.terrain.height(p.pos.x, p.pos.z) + 0.2: leave()
var _legs: Solid   ## your own up there, as Player.feet on the ground
func _stops(a: Vector3, b: Vector3) -> bool: return deck.wall(a + Deck.AT, b + Deck.AT) != null or Deck.rail(a + Deck.AT, b + Deck.AT)
## As PlayerWalls.rise.
func _rise(by: float) -> float:
	if by > 0.0 and _deck != null and _legs.loose == 0:
		var most := maxf(deck.solid.head(q - Deck.AT) - Solid.TALL - q.y, 0.0); if by > most: by = most; w.player.vel.y = 0.0
	q.y += by; return Deck.STEP + maxf(0.0, -by)
## Along the deck in short steps, sliding along whatever is in the way as PlayerWalls.slide does it, so that no step of the stair is missed. In the
## frame of the hull. Says which ways were free, as 1 or 0.
func _go(mv: Vector3) -> Vector3:
	var back := deck   # made by now, and the legs with it
	var free := Vector3.ONE; var n := ceili(Vector2(mv.x, mv.z).length() / HOP)
	for i in n:
		var from := q; var went := _legs.go(q - Deck.AT, mv / n, Deck.Y, w.ents.now); q = went[0] + Deck.AT; free *= went[1]
		for c in Deck.POSTS:
			var d := Vector2(q.x - c.x, q.z - c.y); var r := c.z + 0.3; if d.length_squared() >= r * r: continue
			d = d.normalized() * r if d.length() > 0.01 else Vector2(0, r); var to := Vector3(c.x + d.x, q.y, c.y + d.y); q = from if Deck.rail(from, to) or back.surface(to).size() > 2 else to
		if w.player.grounded: var f := _floor(q); if absf(f - q.y) < Deck.STEP: q.y = f
	return free

# ---------------------------------------------------------------- the ladder
## On a hill the tail hangs in the air, so from the lowest step a ladder hangs down to the ground, however far that is, and straight down
## however the hull leans. Whoever walks into it climbs: towards the hull is up, away from it is down. `_down` is what counts there.
const RUNG := 0.4; const RUNGS := 110; const SHORT := 1.0; const WIDE := 1.5; const BACK := 0.38   ## metres from rung to rung, how many there are, up to how many metres one simply steps, how far to its side it is still grasped, how far behind it a body hangs
const CLIMB := 3.2; const ROLL := 14.0; const GRASP := 6.0                       ## m/s: hand over hand, letting it down and rolling it up, coming to its middle
var rungs: MultiMeshInstance3D; var _down := -1.0; var _slack := Vector3.ZERO   ## metres from the lowest step to your feet, below 0: you are not on it. What is left of the way to its middle
var _long := 0.0; var _trod := 0.0                                              ## how far it hangs down now, metres since a rung was heard
func hangs() -> bool: return _down >= 0.0
## Where it is tied. Z points away from the hull.
func _tie(x := _is) -> Transform3D: var r := Vector3(x.basis.x.x, 0, x.basis.x.z).normalized(); return Transform3D(Basis(r, Vector3.UP, r.cross(Vector3.UP)), x * Deck.LADDER)
## From there down to what one stands on.
func _gap(x := _is) -> float: var t := _tie(x); var o := t.origin + t.basis.z * BACK; return o.y - w.player.ground.surface(o, 0.0)[0]
## The i-th piece of it. Every other one is turned round, so that its leaves do not hang in rows.
static func _piece(i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, PI * (i & 1)), Vector3(0, -RUNG * i, 0)) * (Mats.model("ladder")[0].xf as Transform3D)
func _lies() -> bool: return w.ents.high(w.ents.view[_hull]) < 0.4
## Where a body hangs. At the upper end it leans in until it stands on the step.
func _rung() -> Vector3: return _is.affine_inverse() * (_tie() * Vector3(0, -_down, lerpf(-0.07, BACK, smoothstep(0.0, 1.0, _down))))
func _hold_on(down: float) -> void: _down = maxf(down, 0.0); _slack = q - _rung(); w.player.gait.still(); w.player.grounded = true; w.player.vel = Vector3.ZERO
func _climb(dt: float) -> void:
	var p := w.player; var t := _tie(); p.dodge_t = 0.0; p.gait.still(); p.tools.kneel_t = 0.0; p.ground_speed = 0.0; p.gait.rest(dt)
	if p.tumbling: _down = -1.0; leave(); return   # struck: off it, and through the air as from anywhere else
	if not p.grounded: _down = -1.0; p.vel = t.basis.z * 2.0; leave(); _shy = 0.4; return   # a jump lets go
	var wd := p.walk.wish(); var by := -wd.dot(t.basis.z) * CLIMB * (1.5 if p.held("run") else 1.0) * p.pace; var was := _down; var far := _gap()
	_down = minf(_down - by * dt, minf(far, RUNG * RUNGS) if _lies() else maxf(was, 0.0))   # lifted by a cherub it is rolled up to whoever hangs on it
	if _down <= 0.0 and by >= 0.0: _down = -1.0; q = Vector3(clampf(q.x, Deck.STAIR_X.x, Deck.STAIR_X.y), 0, minf(q.z, Deck.STAIR[0].x - 0.05)); q.y = Deck.stair_y(q); p.vel = wd * CLIMB; p.pos = _is * q; return
	_down = maxf(_down, 0.0); _slack = _slack.move_toward(Vector3.ZERO, GRASP * dt); q = _rung() + _slack; p.pos = _is * q; p.vel = Vector3.ZERO
	p.body_yaw = lerp_angle(p.body_yaw, t.basis.get_euler().y, 1.0 - exp(-dt * 14.0)); p.signs.pose_body(dt, false, false, false, 0.0); if p.act == 0: p.anim = Figures.CLIMB
	_trod += absf(was - _down); if _trod > RUNG * 2.0: _trod = 0.0; Sfx.play("step_rock", p.pos, 0.05)
	if by < -0.1 and _lies() and far - _down < 0.1: _down = -1.0; p.vel = wd * CLIMB; leave()
## It is let down and rolled up in time, never through the ground, and stays as long as anybody on it needs.
func _let_down(e: Dictionary, dt: float) -> void:
	var x: Transform3D = e.node.transform; var top := x * Deck.LADDER; var far := maxf(_gap(x), 0.0); var to := far if far > 0.8 and w.ents.high(e) < 0.4 else 0.0; if hangs(): to = maxf(to, _down + 0.8)
	for o: Dictionary in w.ents.people.values(): if o.has("at") and o.get("act", 0) == Figures.CLIMB and EntView.frame(o.on, o.seat) == e.id: to = maxf(to, top.y - o.at.y + 0.8)
	_long = minf(move_toward(_long, to, ROLL * dt), far); var n := clampi(floori(_long / RUNG + 0.01), 0, RUNGS); rungs.visible = n > 0; rungs.multimesh.visible_instance_count = n; rungs.transform = _tie(x)

## For the ray tracer: [model/part, where] of the pieces and of every rung, not further than so many metres from the eye `c`.
func traced(c: Vector3, far: float, near: float) -> Array:
	var r := view.traced().filter(func(rung): return rung[1].origin.distance_to(c) < far); if not rungs.visible: return r
	var p: Dictionary = Mats.model("ladder")[0]; for i in rungs.multimesh.visible_instance_count: var x := rungs.global_transform * _piece(i); if x.origin.distance_to(c) < near: r.append(["ladder/" + p.name, x])
	return r

# ---------------------------------------------------------------- what stands up there
var view: DeckView
var _of := false; var _plan_ := ""; var _mine := {}; var _felled := {}; var _undo := {}   ## did you stand on the deck a frame ago; what you built and the host has not confirmed: id -> request; what you took down: id -> [request, row], and what of it had no number yet

func _ready() -> void:
	view = DeckView.new(); view.w = w; view.name = "deck"; add_child(view); view.make(); rungs = Mats.multi(Mats.model("ladder")[0].mesh, RUNGS, false); rungs.name = "ladder"; rungs.visible = false; add_child(rungs)
	for i in RUNGS: rungs.multimesh.set_instance_transform(i, _piece(i))
var _stale := false   ## something came or went: drawn anew in the next frame, once for a whole line of pieces
func show_mast() -> void: w.fac.extra.mast = _deck != null and not deck.of("mast").is_empty(); _stale = true
## Somebody else's piece is seen and heard to come, your own you have seen already.
func _came(b: Factory.B, loud: bool) -> void:
	_firm(b); show_mast(); if not loud: return
	view.young[b.id] = 0.0; noise("build", b)
## Once for a whole line, and wherever you are yourself.
var _loud := -1.0
func noise(what: String, b: Factory.B) -> void:
	var at := view.transform * Deck.place(b); if not view.visible or at.distance_to(w.player.pos) > 150.0 or w.ents.now - _loud < 0.05: return
	_loud = w.ents.now; w.fx.burst("land", at); Sfx.play(what, at, 0.6 + b.size * 0.1)
func _went(l: Array) -> void:
	if l.is_empty(): return
	for b: Factory.B in l: view.forget(b.id); deck.solid.drop_it(b.id)
	show_mast(); noise("unbuild", l[0])
## The host says it stands. Whatever you put there yourself meanwhile gives way to it.
func _added(d: Array) -> void:
	if deck.piece(d[Rows.DeckAdded.ID]): return
	var same := false; var age := 1.0; var n: int = Data.BUILDINGS[d[Rows.DeckAdded.TYPE]].size; var shell: bool = Data.BUILDINGS[d[Rows.DeckAdded.TYPE]].kind == "shell"
	for i: int in _mine.keys():
		var piece := deck.piece(i); if piece == null: _mine.erase(i); continue
		var hit := piece.kind == "shell" and shell and Factory.key(piece.type, piece.pos, piece.rot) == Factory.key(d[Rows.DeckAdded.TYPE], d[Rows.DeckAdded.POS], d[Rows.DeckAdded.ROT]) or piece.kind != "shell" and not shell and Rect2i(piece.pos, Vector2i.ONE * piece.size).intersects(Rect2i(d[Rows.DeckAdded.POS], Vector2i.ONE * n)); if not hit: continue
		same = same or piece.type == d[Rows.DeckAdded.TYPE] and piece.pos == d[Rows.DeckAdded.POS]; age = view.young.get(i, 1.0); deck.fac.remove(piece); deck.solid.drop_it(i); view.forget(i); _mine.erase(i)
	var b := deck.put(d[Rows.DeckAdded.TYPE], d[Rows.DeckAdded.POS], d[Rows.DeckAdded.ROT], d[Rows.DeckAdded.ID], d[Rows.DeckAdded.TIER] if d.size() > Rows.DeckAdded.TIER else 1); _came(b, not same); if same and age < 1.0: view.young[b.id] = age
	if _gone_before(d): w.guess.act("deck_remove", [d[Rows.DeckAdded.ID]])
## Taken down again before the host had answered: it goes as soon as it has a number.
static func _name(d: Array) -> String: return "%s%s%d" % [d[Rows.DeckAdded.TYPE], d[Rows.DeckAdded.POS], d[Rows.DeckAdded.ROT]]
func _gone_before(d: Array) -> bool: return d[Rows.DeckAdded.PEER] == w.my_id and _undo.erase(_name(d))

# Your own hand, at once. Guess asks for these with the number of the request.
func raise(ask: int, type: String, at: Vector2i, rot: int, piece_id: int, tier := 1) -> bool:
	if not Data.knows(Data.BUILDINGS[type], w.st.techs) or deck.why(type, at, rot) != "": return false
	_mine[piece_id] = ask; _came(deck.put(type, at, rot, piece_id, tier), true); return true
## -> what falls with it, [] when there is nothing or it has no number yet.
func fell(ask: int, piece_id: int) -> Array:
	var b := deck.piece(piece_id); if b == null: return []
	# The list is a row of `Rows.DeckAdded`.
	if _mine.has(piece_id): _undo[_name([0, b.type, b.pos, b.rot])] = _mine[piece_id]
	var l := deck.take(piece_id); for x: Factory.B in l:
		# The inner list is a row of `Rows.DeckPiece`.
		if not _mine.erase(x.id): _felled[x.id] = [ask, [x.id, x.type, x.pos, x.rot, x.data.get("chest", {}), x.tier]]
	_went(l); return l
## The host has answered everything up to `ask`. What it did not confirm it refused.
func caught_up(ask: int) -> void:
	for i: int in _mine.keys(): if _mine[i] <= ask: _mine.erase(i); _went(deck.take(i))
	for k: String in _undo.keys(): if _undo[k] <= ask: _undo.erase(k)
	var back := []; for i: int in _felled.keys(): if _felled[i][0] <= ask: back.append(_felled[i][1]); _felled.erase(i)
	if back: deck.load(deck.rows() + back.filter(func(r): return deck.piece(r[Rows.DeckPiece.ID]) == null)); _firm_all(); show_mast()
## Bodies meet a piece where it stands, as `World._firm` has it on the ground.
func _firm(b: Factory.B) -> void: if not b.kind in Solid.NONE: b.data.firm = deck.solid.put(b.id, b.type, b.pos, b.size, DeckView.place(b.type, b.pos, b.rot).translated(-Deck.AT))
func _firm_all() -> void: deck.solid.wipe(); for b: Factory.B in deck.fac.all.values(): _firm(b)
func _load(a: Array) -> void: deck.load(a); _firm_all(); _mine.clear(); _felled.clear(); _undo.clear(); view.reset(); show_mast()

# ---------------------------------------------------------------- the hand up there: plans, taking down, using
func _eye() -> Array: var r := w.player.sky.ray(); return [on_deck(r[0]) - Deck.AT, (_is.basis.orthonormalized().inverse() * r[1]).normalized()]
## The plan in your hand, on the tiles of the deck. PlayerBuilder.cursor counts from the corner of the deck then, so its own ways to snap work as on the ground.
func ghost() -> void:
	var p := w.player; var d: Dictionary = Data.BUILDINGS[p.builder.build]; var e := _eye(); var high := Deck.Y + (Data.ROOM_H if d.get("layer", 0) == 1 else 0.0); p.builder.path = []; p.builder.why = ""; p.builder.cursor = Vector3.INF
	if absf(e[1].y) > 0.001: var t: float = (high - e[0].y) / e[1].y; var at: Vector3 = e[0] + e[1] * t; if t > 0.0 and at.distance_to(q - Deck.AT) < V.reach: p.builder.cursor = at
	if not p.builder.cursor.is_finite(): p.builder.why = "Too far away"; for g in p.ghosts.pieces: g.visible = false
	if not p.builder.cursor.is_finite(): return
	_plan(p, d); var cost: Dictionary = w.feature("trowel").build_cost(p.builder.build); var n := p.builder.path.size()
	for i in n: var no := deck.why(p.builder.build, p.builder.path[i][0], p.builder.path[i][1]); if no != "" and (i == 0 or d.get("layer", 0) != 1): p.builder.why = no; break   # the middle of a roof rests on the pieces laid before it
	var held := w.fac.holder(Vector2(_is.origin.x, _is.origin.z)); if held: p.builder.why = held
	if p.builder.why == "" and deck.pieces() + n > V.pieces: p.builder.why = Deck.FULL
	if p.builder.why == "": p.builder.why = w.cant_afford(cost, n)
	while p.ghosts.pieces.size() < n:
		var g := Mats.node(p.builder.build); view.add_child(g); p.ghosts.pieces.append(g); for m in g.find_children("*", "MeshInstance3D", true, false): m.material_override = p.ghosts.ghost_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.ghosts.tint()
	for i in p.ghosts.pieces.size():
		var g: Node3D = p.ghosts.pieces[i]; var seen := g.visible; g.visible = i < n; if not g.visible: continue
		var to := DeckView.place(p.builder.build, p.builder.path[i][0], p.builder.path[i][1]).translated(Vector3.UP * 0.02)
		if seen and n == 1: BuildView.glide(g, to, get_process_delta_time())
		else: g.transform = to
## Which tiles it covers: walls make a line along their edge, roofs fill a field, all else goes in a line or stands alone.
func _plan(p: Player, d: Dictionary) -> void:
	var t := p.builder.tile_at(p.builder.cursor); var from: Vector2i = p.builder.drag; var layer: int = d.get("layer", 0) if d.kind == "shell" else 0; var r := p.builder.rot
	if layer == 2: var e := p.builder.wall_at(p.builder.cursor); if e.is_empty(): return
	if layer == 2: r = p.builder.wall_at(p.builder.cursor)[1]
	elif layer == 1: r = 0
	if from.x == 9999 or d.size > 1:
		p.builder.path = [[t, r]]; if layer == 2: p.builder.line_side = r; p.builder.rot = r
	elif layer == 1:
		for y in absi(t.y - from.y) + 1: for x in absi(t.x - from.x) + 1: p.builder.path.append([from + Vector2i(x * signi(t.x - from.x), y * signi(t.y - from.y)), 0])
	else:
		var v := t - from; var down := r == 0 if layer == 2 else absi(v.y) > absi(v.x); var l := v.y if down else v.x
		for i in absi(l) + 1: p.builder.path.append([from + (Vector2i(0, i * signi(l)) if down else Vector2i(i * signi(l), 0)), r])
	if d.kind == "shell": var free := p.builder.path.filter(func(x): return not deck.fac.shell.has(Factory.key(p.builder.build, x[0], x[1]))); if free: p.builder.path = free
func lay() -> void:
	var p := w.player; var more: Array = w.feature("trowel").more(p.builder.build)
	if p.builder.path.size() > 1: w.guess.act("deck_line", [p.builder.build, p.builder.path] + more)
	elif p.builder.path: w.guess.act("deck_build", [p.builder.build, p.builder.path[0][0], p.builder.path[0][1]] + more)
## The first piece along your sight, or null.
func pointed(far := V.reach) -> Factory.B:
	if _deck == null or deck.pieces() == 0: return null
	var e := _eye(); var o: Vector3 = e[0]; var d: Vector3 = e[1]; var me := q - Deck.AT + Vector3.UP * 1.5; var a := o + d * maxf(0.0, (me - o).dot(d)); var f := deck.fac
	if w.player.sky.on() and d.y < -0.05: a = o + d * maxf(0.0, (o.y - Deck.Y - 6.0) / -d.y); far += 14.0   # from above: what stands there, not only what lies before your feet
	for i in int(far / 0.25):
		var b := a + d * 0.25; if b.y < Deck.Y: return null
		var t := Factory.tile(b); var x := f.edge(Factory.tile(a), t); if x and b.y < x.level + Data.ROOM_H: return x
		var top := f.piece(t, 1); if top and (a.y - top.level - Data.ROOM_H) * (b.y - top.level - Data.ROOM_H) <= 0.0: return top
		var s := f.at(t); if s and b.y < Deck.Y + Data.TOP.get(s.type, 2.0): return s
		a = b
	return null
const DO := {bed = ["deck_bed", "Make this bed yours"], mast = ["deck_market", "Open the market"]}
func _offer() -> Dictionary:
	var b := pointed(V.touch); if b == null: return {}
	var c: Feature = w.feature("callings"); if c and b.kind == "bed" and c.wakes(-b.id) and not w.feature("years").sleep: return {use = "calling", b = b, text = c.bed_text()}
	if DO.has(b.kind): return {use = DO[b.kind][0], b = b, text = "Sleep here" if b.kind == "bed" and w.feature("years").sleep else DO[b.kind][1]}
	if b.kind == "crate" and w.pack_load() > 0 and Deck.filled(b.data.chest) < b.def.cap: return {use = "deck_load", b = b, text = "Unload pack"}
	if b.kind == "rack" and w.fac.extra.store > 0.0: return {use = "deck_stores", b = b, text = "Open the stores"}
	return {}
## Where the lampstands up there are right now, by their number below zero: so the plagues know them.
func lamps() -> Dictionary:
	var r := {}; var e: Dictionary = w.ents.view.get(w.ents.hull, {}); if _deck == null or deck.of("lamp").is_empty() or e.get("node") == null: return r
	for b: Factory.B in deck.of("lamp"): if not view.young.has(b.id): r[-b.id] = e.node.transform * DeckView.place(b.type, b.pos, b.rot)
	return r
## What it is called, for whoever only looks at it or takes it down.
func label() -> Dictionary:
	var b := pointed(); if b == null: return {}
	return {b = b, text = b.def.name + ("   %d / %d" % [Deck.filled(b.data.chest), b.def.cap] if b.kind == "crate" else "")}

## Draws what stands on the deck. It is no child of the hull, because that is made anew whenever the Behemoth comes and would take this along,
## but goes where the hull goes, in the same frame. Everything is made while loading. A few dozen pieces: whatever changes, all of a kind is written anew.
class DeckView extends Node3D:
	const YOUNG := 0.25; const TURN := 0.2; const NEAR := 2.2; const SHUT := 0.45   ## seconds a piece grows, seconds an eye takes to turn, metres at which a door opens, seconds its leaf goes
	var w: World; var sets := {}       ## type, or a trim of a higher tier over it -> {parts, nodes, ids, own}
	var at := {}; var young := {}      ## id -> where it stands, id -> how far it has grown, 0 to 1
	var eyes := {}; var doors := {}    ## id -> {yaw, from, to, t, aim, shot, side}, id -> Color(from, to, 0, since) as BuildView.doors has it
	var lamps: Array[OmniLight3D] = []; var _clock := 0.0; var _knock := 0.0
	static func place(type: String, t: Vector2i, rot: int) -> Transform3D:
		var d: Dictionary = Data.BUILDINGS[type]; var l: int = d.layer if d.kind == "shell" else -1
		var c := Vector2(t) * 2.0 + (Vector2.ONE * float(d.size) if l < 2 else Vector2(0, 1) if rot & 1 == 0 else Vector2(1, 0))
		return Transform3D(Basis(Vector3.UP, BuildView.yaw(rot if l < 0 else rot & 1 if l == 2 else 0)), Deck.AT + Vector3(c.x, Deck.Y + (Data.ROOM_H if l == 1 else 0.0), c.y))
	var fresh := true                  ## write all of it, not only the kinds that changed
	func make() -> void:
		visible = false
		var all := []
		for k: String in Deck.kinds():
			all.append(k)
			for t in range(2, Tiers.count(k) + 1) if Tiers.has(k) else []: if Models.has(_trim(k, t)): all.append(_trim(k, t))
		for k: String in all:
			var shape := {parts = Mats.model(k), nodes = [], ids = [], own = -1}; sets[k] = shape; shape.own = shape.parts.find_custom(func(p): return p.name == "head" or p.name == "leaf")
			for p in shape.parts: var n := Mats.multi(p.mesh, Data.VILLAGE.pieces); n.visible = false; add_child(n); shape.nodes.append(n)
		for i in 2: var l := OmniLight3D.new(); l.visible = false; l.light_color = Color(1.0, 0.80, 0.56); l.omni_range = PlagueView.LAMP; l.omni_attenuation = 1.1; add_child(l); lamps.append(l)
	static func _trim(k: String, t: int) -> String: return "trim_%s_%d" % [k, t]   ## as BuildView.parts_of has them
	func reset() -> void:
		fresh = true; for k in sets: sets[k].ids = []
		young.clear(); eyes.clear(); doors.clear(); at.clear()
	func forget(id: int) -> void: young.erase(id); eyes.erase(id); doors.erase(id); at.erase(id)
	func stand(l: Array) -> void:
		var had := {}; for k in sets: had[k] = sets[k].ids; sets[k].ids = []
		for b: Factory.B in l:
			if not sets.has(b.type): continue
			sets[b.type].ids.append(b.id); if b.tier > 1 and sets.has(_trim(b.type, b.tier)): sets[_trim(b.type, b.tier)].ids.append(b.id)
			at[b.id] = place(b.type, b.pos, b.rot)
			if b.kind == "turret" and not eyes.has(b.id): eyes[b.id] = {yaw = 0.0, from = 0.0, to = 0.0, t = -1.0, aim = Vector3.ZERO, shot = -99.0, side = 1.0}
			if b.type == "door" and not doors.has(b.id): doors[b.id] = Color(0, 0, 0, -99.0)
		for k in sets: if sets[k].ids != had[k] or fresh: _write(k)
		fresh = false
	func _write(k: String) -> void:
		var s: Dictionary = sets[k]; var n: int = s.ids.size()
		for p in s.nodes.size():
			var m: MultiMesh = s.nodes[p].multimesh; s.nodes[p].visible = n > 0; m.visible_instance_count = n
			for i in n: m.set_instance_transform(i, _grown(s.ids[i]) * s.parts[p].xf); m.set_instance_custom_data(i, _own(s.ids[i]) if p == s.own else Color(0, 0, 1, -99))
	func _grown(id: int) -> Transform3D: var x: Transform3D = at[id]; return x.scaled_local(Vector3(1, 1.0 - pow(1.0 - young[id], 3.0) * 0.95, 1)) if young.has(id) else x
	func _own(id: int) -> Color:
		if doors.has(id): return doors[id]
		var g: Dictionary = eyes.get(id, {}); return Color(g.yaw, g.yaw, g.shot, -99.0) if g else Color(0, 0, 0, -99.0)
	func _tell(id: int) -> void:
		for s: Dictionary in sets.values(): var i: int = s.ids.find(id); if i >= 0 and s.own >= 0: s.nodes[s.own].multimesh.set_instance_custom_data(i, _own(id))
	## An eye saw something there: it turns to it and strikes.
	func shoot(id: int, to: Vector3) -> void:
		var g: Dictionary = eyes.get(id, {}); if g.is_empty() or not visible: return
		var d := transform.affine_inverse() * to - (at[id] as Transform3D).origin; g.from = g.yaw; g.to = g.yaw + angle_difference(g.yaw, atan2(-d.x, -d.z) - (at[id] as Transform3D).basis.get_euler().y); g.t = 0.0; g.aim = to
	func step(dt: float, who: Array[Vector3]) -> void:
		var now: float = w.builds.clock; var back := now < _clock; _clock = now
		if back:   # its seconds were wound back, see BuildView
			for id in doors: doors[id].a -= BuildView.WIND_BACK; _tell(id)
			for id in eyes: eyes[id].shot -= BuildView.WIND_BACK; _tell(id)
		if young:
			var k := {}; for id: int in young.keys():
				young[id] += dt / YOUNG; if young[id] >= 1.0: young.erase(id)
				for t in sets: if id in sets[t].ids: k[t] = true
			for t in k: _write(t)
		for id: int in eyes:
			var g: Dictionary = eyes[id]; if g.t < 0.0: continue
			g.t += dt; var x := clampf(g.t / TURN, 0.0, 1.0) if absf(g.to - g.from) > 0.05 else 1.0; g.yaw = lerpf(g.from, g.to, x * x * (3.0 - 2.0 * x))
			if x >= 1.0: g.t = -1.0; g.yaw = wrapf(g.yaw, -PI, PI); g.shot = now; g.side = -g.side; _strike(id, g)
			_tell(id)
		_knock -= dt; if _knock > 0.0: return
		_knock = 0.1
		for id: int in doors:
			var o: Vector3 = at[id].origin; var c: Color = doors[id]; var far := NEAR + (0.4 if c.g > 0.5 else 0.0); var open := who.any(func(v): return Vector2(v.x - o.x, v.z - o.z).length() < far and absf(v.y - o.y) < 3.0)
			if open != (c.g > 0.5) and now - c.a >= SHUT: doors[id] = Color(c.g, 1.0 if open else 0.0, 0, now); _tell(id)
		_shine()
	func _strike(id: int, g: Dictionary) -> void:
		var p := transform * (at[id] as Transform3D) * (Basis(Vector3.UP, g.yaw) * Vector3(0.19 * g.side, 0.12, -1.9) + Vector3(0, 1.6, 0))
		w.fx.beam(p, g.aim, Color(1.0, 0.5, 0.2), 0.04, 0.12); w.fx.flash(p, Color(1, 0.6, 0.3), 4.0, 9.0, 0.10); w.fx.sparks(g.aim, 8); Sfx.play("dart", p, 0.7)
	## Two lights for all the lampstands that burn: at those nearest to you. Their flames are drawn by PlagueView, as on the ground.
	func _shine() -> void:
		var dark: float = maxf(w.sky.dark, w.sky.gloom); var l: Array = sets.lampstand.ids.filter(func(i): return w.feature("plagues").burns(-i)) if sets.has("lampstand") and dark > 0.02 else []; var c := transform.affine_inverse() * w.cam_pos()
		if l.size() > 2: l.sort_custom(func(a, b): return at[a].origin.distance_squared_to(c) < at[b].origin.distance_squared_to(c))
		for i in 2: lamps[i].visible = i < l.size(); if i < l.size(): lamps[i].position = at[l[i]].origin + Vector3.UP * (PlagueView.FLAME + 0.45); lamps[i].light_energy = lerpf(1.1, 3.2, w.sky.gloom) * dark
	## For the ray tracer: [model/part, where] of every piece.
	func traced() -> Array:
		var r := []; if not visible: return r
		for k in sets: for p in sets[k].parts: for id in sets[k].ids: if at.has(id): r.append([k + "/" + p.name, global_transform * at[id] * p.xf])
		return r
