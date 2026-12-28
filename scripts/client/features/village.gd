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
	if p.on or p.vehicle or p.worm or not p.hands() or w.ents.load_(): return {}   # with a friend on your shoulder the prompt is to set them down, see Carry
	var best := {}; var least := INF
	for e: Dictionary in w.ents.view.values():
		if e.driver == 0 or e.driver == w.my_id or seats(e) == 0: continue
		var far := _far(e); if far < least and place(e) >= 0: least = far; best = {use = "along", id = e.id, text = "Ride along"}
	return best
static func seats(e: Dictionary) -> int: return V.seats.get(e.sub if Data.GIANTS.has(e.sub) else e.kind, 0)
## Metres to where one gets on, or INF.
func _far(e: Dictionary) -> float:
	var at := w.player.p2()
	if e.kind == "worm":
		if e.state != "ride" or e.spd > V.slow or not w.ents.worms.known(e.id): return INF
		var r: Vector3 = w.ents.worms.back(e.id, EntView.RING).origin; var far := Vector2(r.x, r.z).distance_to(at); return far if far < V.flank else INF
	var up: float = e.x - w.player.pos.y if e.kind in Data.FLIES else w.ents.high(e); var gap := w.ents.gap(e, at); return gap if gap < V.near and up < V.high and not w.ents.aloft(e) else INF
## The first place nobody has, or -1.
func place(e: Dictionary) -> int:
	var taken := w.ents.people.values().filter(func(p): return p.on == e.id).map(func(p): return p.seat)
	for i in seats(e): if i not in taken: return i
	return -1
func use(t: Dictionary) -> bool:
	var e: Dictionary = w.ents.view.get(t.get("id", 0), {}); var i := place(e) if e else -1; if t.get("use", "") != "along" or i < 0: return false
	w.player.climb("along", [e.id, i], e.id, i, w.player.pos); Sfx.play("cloth", w.player.pos); return true

func state(d: Dictionary) -> void: w.fac.extra.store = float(d.get("store", 0.0)); w.fac.extra.mast = bool(d.get("mast", false))
## The same deck as on the host, for asking what may stand where. Most worlds never have one.
var deck: Deck: get = _get_deck
var _deck: Deck
func _get_deck() -> Deck:
	if _deck == null: _deck = Deck.new(w)
	return _deck
func hello(d: Dictionary) -> void:
	if d.has("rows"): deck.load(d.rows)
	if d.has("aboard"): put(d.aboard[0], d.aboard[1])
func on(m: String, d: Variant) -> bool:
	match m:
		"flung": _flung(d)
		"dadd": if deck.piece(d[0]) == null: deck.put(d[1], d[2], d[3], d[0])
		"dchest": var b := deck.piece(d[0]); if b and b.kind == "crate": b.data.chest = d[1]
		"ddel": for i: int in d: deck.take(i)
		"deck": deck.load(d)
		"aboard": put(d[0], d[1])
		"dshot": pass   # nothing of it is drawn yet
		_: return false
	return true
func _flung(d: Array) -> void:
	var p := w.player; p.be_held(0, 0, p.pos); p.fling(d[0]); _on = 0; if not p.tumbling: return
	_said = "%s shook you off" % String(w.stat(d[1])[1]).replace("{", "").replace("}", ""); Pad.buzz(1.0, 1.0, 0.25); w.shake(0.4)

func step(dt: float) -> void:
	var p := w.player; if not p.tumbling: _said = ""
	_leap(p, dt); _steer(p, dt)
func _leap(p: Player, dt: float) -> void:
	if p.decked(): _on = 0; return
	var on_: int = p.on if p.on > 0 and p.seat < Sim.BELLY else 0
	if on_ == 0:
		if _on and _sure and p.on == 0 and not (p.dead or p.vehicle or p.worm or p.tumbling): p.vel = _vel.limit_length(FAST) + Vector3.UP * 2.0; p.grounded = false
		_on = 0; return
	if on_ != _on or p.seat != _seat: _on = on_; _seat = p.seat; _vel = Vector3.ZERO
	elif dt > 0.0: _vel = _vel.lerp((p.pos - _at) / dt, 1.0 - exp(-dt * 20.0))
	_at = p.pos; _sure = p.sat
## Two seconds of a hard turn throw off the last one behind you. Who will not have it stays, the host knows.
func _steer(p: Player, dt: float) -> void:
	_rest = maxf(0.0, _rest - dt); var e: Dictionary = w.ents.view.get(p.worm, {}) if p.worm else {}; if e.is_empty(): _whip = 0.0; return
	var by := angle_difference(_yaw, e.yaw) / maxf(dt, 0.001); _yaw = e.yaw; if absf(by) < V.whip or signf(by) != _side: _whip = 0.0; _side = signf(by); return
	_whip += dt; if _whip < V.whip_t or _rest > 0.0 or not w.ents.people.values().any(func(q): return q.on == e.id and q.seat < Sim.BELLY): return
	_whip = 0.0; _rest = V.rest; Net.send("along_shake")

# ---------------------------------------------------------------- walking on the deck
## Up there you are where you are on the hull, and it takes you along: `q` is what counts, and what others are told. Your view and your
## body turn with it, your speed is what you have on it. Nobody presses a key for getting on or off, see `reach` and `_leave`.
const FOOT := 35.5; const LIFT := 5.0; const HALT := 1.0; const HOP := 0.2   ## z from where on one steps onto the stair, m/s at which the first step lifts you, seconds until it is tried again after a refusal, longest step in one go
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
func put(id: int, at: Vector3) -> void:
	var p := w.player; if p.on != id or p.seat != Sim.WALKS: p.be_held(id, Sim.WALKS, p.pos)
	q = at; _up = id; _low = 0.0; p.vel = Vector3.ZERO; p.grounded = true; var e: Dictionary = w.ents.view.get(id, {}); if e and e.node: _follow(e); p.hop(_is * q)
func refused() -> void: _up = 0; _shy = HALT

## What is under the feet there, built or grown. -INF: nothing.
func _under(at: Vector3) -> float: return maxf(Deck.floor_y(at), deck.surface(at)[0] if Deck.on_top(at) else -INF)
## Where the stair meets the ground a slope may stand higher than its steps.
func _floor(at: Vector3) -> float:
	var f := _under(at); if at.z > 30.0 and f > -INF: var o := _is * Vector3(at.x, f, at.z); f += maxf(0.0, w.terrain.height(o.x, o.z) - o.y)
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
	var r: Factory.B = deck.fac.piece(Deck.tile(b), 1); return deck.surface(b, 0.0).size() > 2 or deck.wall(a, b) != null or r != null and a.y < r.level + Data.ROOM_H and b.y > r.level + Data.ROOM_H - 0.2
func bed_by(at: Vector3, far: float) -> bool: return _here() and _deck != null and deck.of("bed").any(func(b): return Deck.place(b).distance_to(on_deck(at)) <= far)

## On the ground, after everything has moved: you walk up the stair, or come down on it or on the garden out of the air.
func reach(dt: float) -> void:
	var p := w.player; _up = 0; _shy = maxf(0.0, _shy - dt); var e: Dictionary = w.ents.view.get(w.ents.hull, {}); if e.is_empty() or e.node == null: _hull = 0; return
	_follow(e); var at := on_deck(p.pos); if _shy > 0.0 or absf(at.x) > 20.0 or absf(at.z - 5.0) > 40.0 or at.y > 60.0: return
	var v := drift(at); var s := Deck.stair_y(at)
	if p.grounded:
		if s > 0.0 and at.z > FOOT and at.y > s - 1.2 and at.y < s + 0.6 and p.wish().rotated(Vector3.UP, -_turned()).z < -0.1: _board(e, at, s - at.y, v)
	elif p.vel.y < v.y:
		var f := _under(at); if (Deck.on_top(at) or s > 0.0) and at.y < f + 2.0 and at.y > f - (1.5 if Deck.on_top(at) else 0.6): _board(e, at, 0.0, v)
func _board(e: Dictionary, at: Vector3, low: float, v: Vector3) -> void:
	var p := w.player; q = at; _up = e.id; _low = maxf(0.0, low); p.vel -= v; p.tread(e.id, "deck_on", [e.id, at])
## Over the edge or off the last step: in the world again, as fast as you were on the hull and it under you.
func _leave() -> void:
	var p := w.player; var v := drift(); p.vel += v; _up = 0; _low = 0.0; p.grounded = p.vel.y <= v.y + 0.1 and p.pos.y - p.surface(p.pos)[0] < 0.45; if p.grounded: p.vel.y = 0.0
	p.tread(0, "deck_off", [p.pos])

## In place of what Player does on the ground.
func walk(dt: float) -> void:
	var p := w.player; var e: Dictionary = w.ents.view.get(p.on, {}); if e.is_empty() or e.node == null: p.vel = Vector3.ZERO; p.ground_speed = 0.0; return
	_follow(e); if _up != p.on: q = deck.rest(on_deck(p.pos)); _up = p.on; _low = 0.0
	var yaw := _turned(); var by := angle_difference(_was.basis.get_euler().y, yaw); p.yaw = wrapf(p.yaw + by, -PI, PI); p.body_yaw = wrapf(p.body_yaw + by, -PI, PI); p.vel = p.vel.rotated(Vector3.UP, by); p.dodge_dir = p.dodge_dir.rotated(Vector3.UP, by)
	if p.dead: p.vel = Vector3.ZERO; p.ground_speed = 0.0; p.act = 0; p.pos = _is * q; return
	if p.guide.is_valid(): p.act = 0; p.guide.call(dt); p.anim = p.manner; p.pos = _is * q; return
	q.y += _low; var flown := p.tumbling; var wd := Vector3.ZERO if flown else p.wish(); var way := wd.rotated(Vector3.UP, -yaw); var sneak := p.held("sneak")
	if flown: p.vel.y -= Player.G * dt
	else: p._stride(dt, wd, p._best(sneak), Deck.stair_y(q + way) - q.y)
	var v := p.vel.rotated(Vector3.UP, -yaw); var free := _go((Vector3(v.x, 0, v.z) + Deck.slides(q)) * dt); if flown: p.vel = (v * free).rotated(Vector3.UP, yaw); p.ground_speed = Vector2(v.x, v.z).length()
	q.y += p.vel.y * dt; var f := _floor(q); var there := _is * Vector3(q.x, maxf(f, -50.0), q.z)
	if flown:
		p._roll_on(dt); if q.y <= f: q.y = f; p.pos = there; p._alight()
	else:
		if q.y <= f or p.grounded and q.y - f < Deck.STEP and p.vel.y <= 0.0: p._touch(there); q.y = f
		else: p.grounded = false
		p._face(dt, wd); p._pose(dt, sneak, wd.length() > 0.1, false, q.y - f if f > -INF else 9.0)
	q.y -= _low; _low = move_toward(_low, 0.0, dt * LIFT); p.pos = _is * q
	if f == -INF: p.vel += Deck.slides(q).rotated(Vector3.UP, yaw); _leave()
	elif q.z > FOOT - 1.5 and way.z > 0.1 and p.grounded and p.pos.y < w.terrain.height(p.pos.x, p.pos.z) + 0.2: _leave()
## Along the deck in short steps, one way at a time as Player.slid does it, so that rail and walls are slid along and no step of the stair
## is missed. In the frame of the hull. Says which ways were free, as 1 or 0.
func _go(mv: Vector3) -> Vector3:
	var free := Vector3.ONE; var n := ceili(Vector2(mv.x, mv.z).length() / HOP)
	for i in n:
		var from := q; var caught := deck.surface(q).size() > 2   # inside something solid: nothing may hold you there
		for ax: Vector3 in [Vector3(mv.x / n, 0, 0), Vector3(0, 0, mv.z / n)]:
			if ax == Vector3.ZERO: continue
			var probe := q + ax + ax.normalized() * 0.32
			if not Deck.rail(q, probe) and (caught or deck.surface(probe).size() < 3 and deck.wall(q, probe) == null): q += ax
			elif ax.x: free.x = 0.0
			else: free.z = 0.0
		for c in Deck.POSTS:
			var d := Vector2(q.x - c.x, q.z - c.y); var r := c.z + 0.3; if d.length_squared() >= r * r: continue
			d = d.normalized() * r if d.length() > 0.01 else Vector2(0, r); var to := Vector3(c.x + d.x, q.y, c.y + d.y); q = from if Deck.rail(from, to) or deck.surface(to).size() > 2 else to
		if w.player.grounded: var f := _floor(q); if absf(f - q.y) < Deck.STEP: q.y = f
	return free
