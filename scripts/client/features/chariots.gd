extends Feature
## Chariots of fire: how they run, look and sound here, how one climbs on and drives, whom they throw, and the window with their orders.
## The rules are in scripts/sim/parts/chariots.gd. Every client runs the same `Factory.rails` as the host and only hears where each
## chariot is on its way. Yours, while you hold its reins, goes by your hand at once. Whether one takes you is decided here, on your machine.

const D := Data.CHARIOT
const Rules := preload("res://scripts/sim/parts/chariots.gd")
const REINS := 8
const REACH := 4.0                  ## metres from which one climbs on
const FAST := 2.0                   ## m/s from which it throws people instead of pushing them aside
const ASIDE := 4.0                  ## m/s with which it pushes
const SAID := 40.0                  ## metres from which one reads what is wrong with it
const TURN := {hold = 0.16, glide = 0.55, fire = 0.95, far = 260.0, own = 0.55, over = 1.3}   ## head and tail change places. Seconds: until one sees it, until whoever rides is there, that the fire stands. Metres from which one sees the fire; how high it is round your own, others' are 1; metres one rises on the way
const MODELS := ["chariot", "chariot_wheel", "steed", "steed", "cart", "chariot_wheel", "cart_load"]; const ROOM := [16, 32, 32, 128, 64, 128, 64]   ## in the order of `NativeRails.draw`. The fourth is the leg of a steed
enum {FULL, EMPTY, WAIT}
enum {LOAD, UNLOAD}

var list := {}                      ## id -> {name, load, orders, at, say, with}
var _rise := []                     ## stops whose heap has not yet come to where its stock is
var stops := {}                     ## id of the building -> [name, mode, item]
var stock := {}                     ## id of the building -> item -> n
var at := 0                         ## what the window shows, a stop or a chariot
var _spot := Vector2i.MAX           ## where the stop stands that was opened, until the host has named it
var _new := {}                      ## id you gave a stop the host has not named yet -> its tile
var _real := {}                     ## the same id -> the one the host gave it. A page that is still open asks with the old one
var _later := []                    ## [what, of what] that was asked about such a stop. The host hears of it once it has a number
var _asked := 0                     ## number of your last request here. Until the host has handled it, its word is older than yours
var _now := 0.0; var _clock := 0.0; var _frame := -1
var _thrown := -INF; var _free := 0.0; var _said := ""   ## when one last threw you, until when none does because you just got off, and whose it was
var _pull := [0.0, 0]; var _pulled := 0.0; var _mine := 0; var _turn := 0.0; var _yaw := 0.0
var _ways := {}                     ## ids of all whose way we know
var _was := {}                      ## id -> [state, on the move] a moment ago, for what is heard once
var _stood := {}                    ## id -> its row in the last picture, see `_swap`
var _turned := {}                   ## id -> {t, from: seat -> where it was, own: which of them is yours, walls: where fire stands, w the yaw and y metres over the ground, rows}: those that have just changed head and tail
var _sat := {}                      ## id * 16 + seat -> where that was last. Whoever sits on a chariot that is gone stays there until the host lets go
var _seen := {}                     ## the same -> `_clock` when it was asked for last
var _adding := false; var _copying := false; var _key := []   ## which of the two choosers is open
var _reveal := false                 ## the one for copying has just been opened, and the orders above may hide it
var _mm: Array[MultiMeshInstance3D] = []; var _lamp: MultiMeshInstance3D; var _wall: MultiMeshInstance3D; var _rein: MultiMeshInstance3D; var _twist: MultiMeshInstance3D; var _drawn: Array = []
var _lights: Array[OmniLight3D] = []; var _trails := []; var _whirls: Array[GPUParticles3D] = []   ## four lights, three trails of dust and sparks and the sparks of two whirlwinds go to the nearest

func _ready() -> void:
	for i in 7: var m := Mats.multi(Mats.model(MODELS[i])[1 if i == 3 else 0].mesh, ROOM[i]); m.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 400, 2400)); add_child(m); _mm.append(m)
	_lamp = Mats.multi(Mats.model("beacon")[0].mesh, 64); _lamp.custom_aabb = _mm[0].custom_aabb; add_child(_lamp)
	_rein = Mats.multi(Mats.model("rein")[0].mesh, 32); _rein.custom_aabb = _mm[0].custom_aabb; add_child(_rein)
	_twist = Mats.multi(_funnel(), 32); _twist.custom_aabb = _mm[0].custom_aabb; add_child(_twist)
	_wall = Mats.multi(_blaze(), 64); _wall.custom_aabb = _mm[0].custom_aabb; add_child(_wall)
	for i in 4: var l := OmniLight3D.new(); l.visible = false; l.light_color = Color(1.0, 0.80, 0.56); l.omni_range = 16.0; l.omni_attenuation = 1.3; l.light_specular = 0.6; add_child(l); _lights.append(l)
	var dust: ParticleProcessMaterial = w.fx.proc(1.6, 0.7, Vector2(0.4, 1.6), Vector3(0, 0.6, 0), 80.0, Vector3(1.0, 0.05, 1.2), Vector3(0.4, 0.1, 0.2), 2.6, 0.7); var spark: ParticleProcessMaterial = w.fx.proc(0.7, 0.045, Vector2(0.8, 2.6), Vector3.UP, 60.0, Vector3(0.95, 0.1, 0.3), Vector3(0, -3.0, 0), 1.0)
	for i in 3: var q := [w.fx.emitter("thin", 34, dust, 1.6), w.fx.emitter("spark", 26, spark, 0.7)]; _trails.append(q); for e: GPUParticles3D in q: e.emitting = false; add_child(e)
	var whirl: ParticleProcessMaterial = w.fx.proc(0.9, 0.06, Vector2(3.0, 5.5), Vector3.UP, 14.0, Vector3(1.5, 0.1, 2.4), Vector3(0, 1.0, 0), 1.6); whirl.tangential_accel_min = 9.0; whirl.tangential_accel_max = 16.0; whirl.radial_accel_min = -7.0; whirl.radial_accel_max = -4.0
	for i in 2: var e: GPUParticles3D = w.fx.emitter("spark", 60, whirl, 0.9); e.emitting = false; add_child(e); _whirls.append(e)
func _rails() -> NativeRails: return w.fac.rails
func _asleep() -> bool: return w.title or w.player.puppet
func _is(id: int) -> bool: return w.ents.view.get(id, {}).get("kind", "") == "chariot"
## Whose reins are in your hands, 0 for nobody's.
func mine() -> int: var p := w.player; return p.on if p.on > 0 and p.seat == REINS and _is(p.on) else 0
func driver(id: int) -> int:
	for q: int in w.ents.people: if w.ents.people[q].get("on", 0) == id and w.ents.people[q].seat == REINS: return q
	return 0

# ---------------------------------------------------------------- where they are
func on(m: String, d: Variant) -> bool:
	match m:
		"chariot_way": _follow(d)
		"chariot_gone": _rails().take_off(d[0]); for q: Dictionary in [list, _was, _ways, _stood, _turned]: q.erase(d[0])
		_: return false
	if m == "chariot_gone": _changed()
	return true
func hello(d: Dictionary) -> void: for q in d.get("ways", []): _follow(q)
func _follow(q: Array) -> void: _ways[q[0]] = true; _rails().follow(q[0], q[1], q[2], q[3], q[4], q[5])
func state(d: Dictionary) -> void:
	_named(); stock = d.get("n", {}); if (list or stops) and w.my_stat()[7] < _asked: return
	list.clear(); for c: Array in d.get("c", []): list[c[0]] = {name = c[1], load = c[2], orders = c[3].duplicate(true), at = c[4], say = c[5], with = c[6]}
	stops.clear(); for id: int in d.get("s", {}): stops[id] = d.s[id].duplicate()
	_rise = stops.keys()
	for id: int in list: var e: Dictionary = w.ents.view.get(id, {}); if e: _rails().dress(id, float(_sum(list[id].load)) / maxf(1.0, e.house * D.cart), e.state == "low")
	_changed()
static func _sum(load: Dictionary) -> int: return load.values().reduce(func(a, b): return a + b, 0)
## Once each time the world moves on, before anybody is drawn who sits on one. In frames that `Between` makes nothing here may move.
func _run() -> void:
	if _frame == w.moves: return
	_frame = w.moves; var r := _rails(); var dt := w.passed; _clock += dt
	for id: int in _ways: var e: Dictionary = w.ents.view.get(id, {}); if e.get("fresh", false): e.fresh = false; r.hear(id, int(e.route), e.x, e.hopper, e.state == "fly")
	var own := mine(); if own: r.still(own, w.resting() or w.ents.view[own].state == "low")   # or it would run ahead of the host, who has it stand
	r.run(dt, own); _swap(dt)
## Head and tail change places from one picture to the next. Fire stands up along the whole train before one sees that and burns on for a moment, and
## whoever rides glides to the other end. The rails say nothing of it, but nothing else looks the other way all of a sudden.
func _swap(dt: float) -> void:
	for id: int in _turned.keys(): _turned[id].t += dt; if _turned[id].t > TURN.fire: _turned.erase(id)
	for id: int in _ways:
		var row := _rails().row(id); var old: PackedFloat32Array = _stood.get(id, PackedFloat32Array()); _stood[id] = row; if row.is_empty() or old.is_empty() or absf(angle_difference(old[4], row[4])) < 2.0: continue
		var q := {t = 0.0, from = {}, walls = [], rows = [], own = w.player.seat if w.player.on == id else -1}; _turned[id] = q; for n: int in _riders(id): if _seen.get(id * 16 + n, -1.0) >= _clock - dt - 0.001: q.from[n] = _sat[id * 16 + n]
		var there := w.terrain.at(Vector2(row[2], row[3])); if there.distance_to(w.cam_pos()) > TURN.far: continue
		var up := func(n: int, c: Vector3) -> Vector4: return Vector4(c.x, _rails().height(id, n), c.y, c.z)   # it may be passing over others
		q.walls.append(up.call(0, Vector3(old[2], old[3], old[4]))); for n in int(w.ents.view.get(id, {}).get("house", 1)) + 1: q.walls.append(up.call(n, _rails().car(id, n)))
		for k in 2: var c: Vector4 = q.walls[k]; q.walls.append(c - Vector4(sin(c.w), 0.0, cos(c.w), 0.0) * 3.0)   # where the horses were and are
		Sfx.play("chariot_go", there + Vector3.UP * (1.5 + _rails().height(id, 0)))
## The seats that are taken now. Where the others were last says nothing: that may have been a ride ago. As little does that of who has only just sat down.
func _riders(id: int) -> Array:
	var r := [w.player.seat] if w.player.on == id else []; for k: int in w.ents.people: var a: Dictionary = w.ents.people[k]; if k != w.my_id and a.get("on", 0) == id: r.append(a.seat)
	return r
## How high the fire of a turn stands, 0 to 1.
static func _flare(t: float) -> float: return smoothstep(0.0, TURN.hold, t) * (1.0 - smoothstep(TURN.hold * 1.6, TURN.fire, t))
## Where somebody stands or sits, looking ahead.
func seat(id: int, n: int) -> Transform3D:
	_run(); var key := id * 16 + n; if not _ways.has(id): return _sat.get(key, Transform3D(Basis(), w.player.pos))
	var f := _car(id, 0 if n == REINS else n / 2 + 1); var s := Transform3D(Basis(Vector3.UP, f.basis.get_euler().y), f * (Vector3(0, 0.62, 0.32) if n == REINS else Vector3(-0.55 if n % 2 == 0 else 0.55, 0.38, 0.0)))
	if _turned.has(id) and _turned[id].from.has(n): s = _over(s, _turned[id], n, w.player.on == id and w.player.seat == n)
	_sat[key] = s; _seen[key] = _clock; return s   # where one sees it, so that a second turn goes on from there
## The same while it turns: whoever sat there stays until the fire stands, you glide over the carts. Who has just climbed on does neither.
func _over(s: Transform3D, q: Dictionary, n: int, you: bool) -> Transform3D:
	var t: float = q.t; var old: Transform3D = q.from[n]; if not you: return old if t < TURN.hold else s
	if t >= TURN.glide or q.own != n: return s
	var k := smoothstep(0.0, 1.0, t / TURN.glide); var o := old.origin.lerp(s.origin, k); o.y = maxf(o.y, w.terrain.height(o.x, o.z) + 0.6) + sin(k * PI) * minf(TURN.over, old.origin.distance_to(s.origin) * 0.2); return Transform3D(s.basis, o)
## The middle of a car on the rails, tilted as the ground is.
func _car(id: int, n: int) -> Transform3D:
	var c := _rails().car(id, n); var f := Vector3(-sin(c.z), 0, -cos(c.z)); var g := f * 0.8
	var a := w.terrain.height(c.x + g.x, c.y + g.z); var b := w.terrain.height(c.x - g.x, c.y - g.z); var z := -(f + Vector3.UP * (a - b) / 1.6).normalized(); var x := Vector3.UP.cross(z).normalized(); return Transform3D(Basis(x, z.cross(x), z), Vector3(c.x, (a + b) * 0.5 + 0.12 + _rails().height(id, n), c.y))
## Beside it, on the side with room.
func beside(id: int, n: int) -> Vector3:
	var s := seat(id, n); var p := w.player
	for k: float in [2.1, -2.1] if n % 2 else [-2.1, 2.1]: var q := s.origin + s.basis.x * k; if p.surface(q).size() < 3: return Vector3(q.x, maxf(s.origin.y - 0.4, p.surface(q)[0]), q.z)
	return s.origin

# ---------------------------------------------------------------- what you see and press
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if p.tumbling: return {text = _said} if _said else {}
	if p.extra or p.on or not p.able() or list.is_empty(): return {}
	var best := {}; var near := INF; o += dir * maxf(0.0, (p.pos - o).dot(dir)); var far := dir * (REACH + 1.5)
	for id: int in list:
		var e: Dictionary = w.ents.view.get(id, {}); if e.is_empty() or e.pos.distance_to(p.p2()) > 40.0: continue
		for n: int in e.house + 1:
			var c := _car(id, n); var to := p.pos - c.origin; var along := clampf(-to.dot(c.basis.z), -1.1, 3.6 if n == 0 else 1.1); var q := c.origin - c.basis.z * along; if q.distance_to(p.pos) > REACH: continue
			var off := _off(o, far, q, 1.6); if off > 1.1 or off >= near: continue
			var free := _seat(id, n, e); if free < 0: continue
			near = off; best = {use = "chariot", id = id, seat = free, text = "Take the reins" if n == 0 else "Climb on"}
	if best: for a: Dictionary in w.ents.people.values(): if a.has("at") and a.get("on", 0) == 0 and a.at.distance_to(p.pos) < Data.CARRY.reach and _off(o, far, a.at, 1.8) < minf(0.45, near): return {}   # a friend stands before it
	return best
static func _off(o: Vector3, way: Vector3, to: Vector3, tall: float) -> float: var l := Geometry3D.get_closest_points_between_segments(o, o + way, to, to + Vector3.UP * tall); return l[0].distance_to(l[1])
## The place you would take on that car: the reins, or the bench on your side, else the other. -1: none is free, or it passes overhead.
func _seat(id: int, n: int, e: Dictionary) -> int:
	if _rails().height(id, n) > 0.0: return -1
	var taken := w.ents.people.values().filter(func(a): return a.get("on", 0) == id).map(func(a): return a.seat)
	if n == 0: return REINS if absf(e.hopper) < 0.5 and not REINS in taken else -1
	var c := _car(id, n); var side := int((w.player.pos - c.origin).dot(c.basis.x) > 0.0); for k: int in [side, 1 - side]: if not n * 2 - 2 + k in taken: return n * 2 - 2 + k
	return -1
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "chariot": return false
	Sfx.play("cloth", w.player.pos); w.player.climb("chariot_ride", [t.id, t.seat], t.id, t.seat, w.player.pos); return true
func busy() -> bool: return mine() != 0 or _said != "" and w.player.tumbling
func press() -> bool: return true
func guard(down: bool) -> bool: return down
func pad_mode() -> String: return "reins" if mine() else ""
func hint() -> String:
	if mine() and w.resting(): return "{auto} orders     {use} get out\nRests for another " + UI.clock(w.feature("sabbath").rest)
	return "{walk} drive, steer     {auto} orders     {use} get out" if mine() else ""
func command(a: String) -> bool:
	if a != "auto" or not mine(): return false
	open(mine()); return true
func _reins(dt: float) -> void:
	var id := mine(); var p := w.player; if id != _mine: _mine = id; _pull = [0.0, 0]; _pulled = 0.0
	if id == 0: return
	var v := Vector2(float(p.key("right")) - float(p.key("left")), float(p.key("throttle")) - float(p.key("rein"))); if p.control: v += Pad.move() * Vector2(1, -1)
	var now := [snappedf(clampf(v.y, -1.0, 1.0), 0.1), int(signf(v.x)) if absf(v.x) > 0.4 else 0]; _rails().pull(id, now[0], now[1]); _pulled -= dt
	if now != _pull and _pulled <= 0.0: _pull = now; _pulled = 0.1; Net.send("chariot_pull", [id, now[0], now[1]])
## Whoever rides looks where it goes: a turn of the track turns the view along, gently.
func _look(dt: float) -> void:
	var p := w.player; if p.on <= 0 or not _is(p.on) or p.seat > REINS: _yaw = INF; _turn = 0.0; return
	var y := seat(p.on, p.seat).basis.get_euler().y; var by := angle_difference(_yaw, y) if is_finite(_yaw) else 0.0; if absf(by) < 2.0: _turn += by   # head and tail changed places: you go on looking where you look
	_yaw = y; var k := _turn * (1.0 - exp(-dt * 4.0)); _turn -= k; p.yaw = wrapf(p.yaw + k, -PI, PI); _free = _now + 1.5
	p.manner = (Figures.SIT if p.seat < REINS else Figures.RIDE) if p.act == 0 and not p.lmb and not p.rmb else 0

# ---------------------------------------------------------------- whom they throw
func _meet(dt: float) -> void:
	var p := w.player; if p.on or p.vehicle or p.worm or p.dead or p.tumbling or p.guide.is_valid() or p.pos.y > w.terrain.height(p.pos.x, p.pos.z) + 2.2: return
	var t := _rails().touch(p.p2(), 0.35); if t.is_empty(): return
	var id := int(t[0]); var yaw := _rails().car(id, int(t[1])).z; var out := Vector3(cos(yaw), 0, -sin(yaw)) * (1.0 if t[2] > -0.02 else -1.0); var by := driver(id)
	if t[1] < 0.5 and t[4] > FAST and not w.playing() and _now > _free and _now - _thrown >= D.again and not w.feature("carry").weary(w.my_id) and _may(by): _throw(id, by, out)
	else: p.pos = p.slid(p.pos, out * ASIDE * dt)[0]
func _may(by: int) -> bool: return w.may_prank(by) if by else w.st.rules.pranks and Settings.v.pranked and w.my_stat().size() > 10 and w.my_stat()[10]
func _throw(id: int, by: int, out: Vector3) -> void:
	var p := w.player; var c := w.feature("carry"); _thrown = _now; c.chain.get_or_add(w.my_id, [c._now, 0, 0.0])[2] = c._now + Data.CARRY.rest
	var whose := String(w.stat(by)[1]) if by else ""; _said = "%s's chariot took you" % whose.replace("{", "").replace("}", "") if by else "The chariot did not stop for you"
	p.fling(out * D.out + Vector3.UP * D.up); Net.send("chariot_hit", [id, true]); Sfx.play("chariot_hit", p.pos); w.fx.burst("land", p.pos); Pad.buzz(1.0, 1.0, 0.25); w.shake(0.5)

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	_now += dt; _run(); _named(); if not w.player.tumbling: _said = ""
	_draw(); _posts(dt); _noise(); _glow(); _heap(dt); if _asleep(): return
	_reins(dt); _look(dt); _meet(dt)
func _draw() -> void:
	if list.is_empty() and _mm[0].multimesh.visible_instance_count == 0: return
	var b := _rails().draw(_clock, w.terrain.nat); var l: PackedFloat32Array = b[6]
	for k in range(0, l.size(), 16): var up := 0.26 / maxf(0.01, Vector3(l[k + 1], l[k + 5], l[k + 9]).length()); for q in [k, k + 4, k + 8]: l[q + 3] += l[q + 1] * up   # onto the floor of the cart, however low the heap is
	b[6] = l; _burn(b); _straps(b); _drawn = b.duplicate()
	for i in 7: var v: PackedFloat32Array = b[i]; var n := mini(v.size() / 16, ROOM[i]); v.resize(ROOM[i] * 16); _mm[i].multimesh.buffer = v; _mm[i].multimesh.visible_instance_count = n
## Two reins from the breast of each chariot to the bits of its horses, which gallop and in a bend look elsewhere than it does.
func _straps(b: Array) -> void:
	var m := _rein.multimesh; var n := 0; var eye := w.cam_pos()
	for k in range(0, mini(b[0].size(), 256), 16):
		var car := _at(b[0], k); if car.origin.distance_to(eye) > 90.0: continue
		for i in 2: var from := car * Vector3(0.285 * (2 * i - 1), 1.52, -0.80); var to := _at(b[2], (k / 16 * 2 + i) * 16) * Vector3(0.09 * (1 - 2 * i), 1.62, -1.47); var z := from - to; var x := Vector3.UP.cross(z).normalized(); m.set_instance_transform(n, Transform3D(Basis(x, z.cross(x).normalized(), z), from)); m.set_instance_custom_data(n, Color(0, 1, i * 0.4, 0)); n += 1
	m.visible_instance_count = n
static func _at(v: PackedFloat32Array, k: int) -> Transform3D: return Transform3D(Vector3(v[k], v[k + 4], v[k + 8]), Vector3(v[k + 1], v[k + 5], v[k + 9]), Vector3(v[k + 2], v[k + 6], v[k + 10]), Vector3(v[k + 3], v[k + 7], v[k + 11]))
## Those that have just turned burn high. Until their fire stands one sees them as they were.
func _burn(b: Array) -> void:
	var walls := []; for id: int in _turned:
		var q: Dictionary = _turned[id]; var up := _flare(q.t); var c := _rails().car(id, 0); for x: Vector4 in q.walls: walls.append([x, up * (TURN.own if w.player.on == id else 1.0)])
		var now := []; for k in range(0, b[0].size(), 16): if absf(b[0][k + 3] - c.x) < 0.02 and absf(b[0][k + 11] - c.y) < 0.02: now = _rows(b, k / 16)
		if now.is_empty(): continue
		if q.rows.is_empty() and _drawn: for k in range(0, _drawn[0].size(), 16): if _drawn[0][k + 14] == b[0][now[0][0] + 14]: q.rows = _rows(_drawn, k / 16).map(func(o): return o); for i in 7: q.rows[i] = q.rows[i].map(func(o): return _drawn[i].slice(o, o + 16))
		for i in 7:
			var v: PackedFloat32Array = b[i]; for n: int in now[i].size():
				var o: int = now[i][n]; if q.t < TURN.hold and q.rows and q.rows[i].size() == now[i].size(): for f in 12: v[o + f] = q.rows[i][n][f]
				v[o + 13] = lerpf(v[o + 13], 2.0, up)
			b[i] = v
	var m := _wall.multimesh; m.visible_instance_count = mini(walls.size(), m.instance_count)
	for i in m.visible_instance_count: var x: Vector4 = walls[i][0]; m.set_instance_transform(i, Transform3D(Basis(Vector3.UP, x.w) * Basis.from_scale(Vector3(1.0, maxf(0.01, walls[i][1]), 1.0)), w.terrain.at(Vector2(x.x, x.z)) + Vector3.UP * x.y)); m.set_instance_custom_data(i, Color(0, 1, fposmod(i * 0.37, 1.0), 0))
## Where in each of the seven buffers the numbers of the k-th chariot begin. Carts and loads differ in number and are told by the seed all parts share.
static func _rows(b: Array, k: int) -> Array:
	var seed_: float = b[0][k * 16 + 14]; return range(7).map(func(i): return range(0, b[i].size(), 16).filter(func(o): return o / 128 == k if i == 3 else o / 32 == k if i == 2 else b[i][o + 14] == seed_))
## A ring of flames as wide as a car, 3.2 m high. What its numbers mean says steed.gdshader.
static func _blaze() -> ArrayMesh:
	const N := 28; const H := 3.2; var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var no := PackedVector3Array(); var ix := PackedInt32Array(); var run := 0.0
	for i in N + 1:
		var a := TAU * i / N; var p := Vector3(cos(a) * 1.25, 0, sin(a) * 1.75); if i: run += p.distance_to(Vector3(cos(TAU * (i - 1) / N) * 1.25, 0, sin(TAU * (i - 1) / N) * 1.75))
		for j in 7: var l := j / 6.0; v.append(p * (1.0 - 0.25 * l * l) + Vector3.UP * H * l); u.append(Vector2(5, run)); u2.append(Vector2(l, -H)); no.append(p.normalized())
		if i: for j in 6: var o := i * 7 + j; ix.append_array([o - 7, o, o + 1, o - 7, o + 1, o - 6])
	return _sheet(v, no, u, u2, ix)
const HIGH := 5.5   ## metres, as in rails.rs
## The whirlwind under one that passes over others: three sheets of fire that wind up from the track to its wheels.
static func _funnel() -> ArrayMesh:
	const N := 30; var v := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var no := PackedVector3Array(); var ix := PackedInt32Array()
	for arm in 3:
		var run := arm * 7.0; var last := Vector3.INF
		for i in N + 1:
			var t := float(i) / N; var a := (arm / 3.0 + t * 1.3) * TAU; var out := Vector3(cos(a), 0, sin(a)); var p := out * lerpf(0.30, 1.15, t * t * 0.4 + t * 0.6) + Vector3.UP * t * (HIGH - 0.7); var high := 1.5 - 0.7 * t; if i: run += p.distance_to(last)
			last = p; for j in 5: var l := j / 4.0; v.append(p + (Vector3.UP + out * 0.25) * high * l); u.append(Vector2(5, run)); u2.append(Vector2(l, -high)); no.append(out)
			if i: for j in 4: var o := (arm * (N + 1) + i) * 5 + j; ix.append_array([o - 5, o, o + 1, o - 5, o + 1, o - 4])
	return _sheet(v, no, u, u2, ix)
static func _sheet(v: PackedVector3Array, no: PackedVector3Array, u: PackedVector2Array, u2: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var d := []; d.resize(Mesh.ARRAY_MAX); d[Mesh.ARRAY_VERTEX] = v; d[Mesh.ARRAY_NORMAL] = no; d[Mesh.ARRAY_TEX_UV] = u; d[Mesh.ARRAY_TEX_UV2] = u2; d[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d); m.surface_set_material(0, Mats.slot("steed")); return m
## [model, where] of all that throws a shadow, for the ray tracer.
func bodies() -> Array:
	var r := []; for i in [0, 1, 4, 5, 6]: if i < _drawn.size(): for k in range(0, _drawn[i].size(), 16): var v: PackedFloat32Array = _drawn[i]; r.append([MODELS[i], _at(v, k)])
	return r
## The posts of the lamps: coral while a chariot holds the track behind them, gold while it is free, or as Hues has it. Each is asked seven times a second, a few in every picture.
var _posts_ := []; var _held := PackedByteArray(); var _next := 0
func _posts(dt: float) -> void:
	var m := _lamp.multimesh; if w.builds.posts_new:
		w.builds.posts_new = false; _posts_ = w.builds.posts.values(); _held.resize(_posts_.size()); _next = 0; if _posts_.size() > m.instance_count: m.instance_count = _posts_.size() + 32
		m.visible_instance_count = _posts_.size(); for i in _posts_.size(): _held[i] = int(_holds(i)); m.set_instance_transform(i, w.builds.post_at(_posts_[i].pos)); _light(i)
	for k in mini(_posts_.size(), ceili(_posts_.size() * dt / 0.15)):
		_next = (_next + 1) % _posts_.size(); var now := int(_holds(_next)); if now != _held[_next]: _held[_next] = now; _light(_next)
func _holds(i: int) -> bool: var p: Vector2i = _posts_[i].pos; return _rails().holder(p.x, p.y) != 0
func _light(i: int) -> void: _lamp.multimesh.set_instance_custom_data(i, Color(0, 1, fposmod(_posts_[i].id * 0.618, 1.0), _held[i]))
## At night their fire lights the ground, and whoever goes fast leaves dust and sparks behind its wheels.
func _glow() -> void:
	var cam := w.cam_pos(); var near := []; for id: int in list: var e: Dictionary = w.ents.view.get(id, {}); if e: near.append([Vector2(cam.x, cam.z).distance_squared_to(e.pos), id, "fly" if _rails().height(id, 0) > 0.0 else e.state])
	near.sort_custom(func(a, b): return a[0] < b[0]); var dark: float = w.builds.dark
	for i in 4:
		var l := _lights[i]; l.visible = i < near.size() and dark > 0.01 and near[i][0] < 40000.0; if l.visible: l.position = _car(near[i][1], 0) * Vector3(0, 1.9, -1.4); l.light_energy = dark * 5.0 * (0.25 if near[i][2] == "low" else 1.0)
	var up := near.filter(func(q): return q[2] == "fly" and q[0] < 90000.0)   # beneath whoever passes over the others, from the track to its wheels
	var m := _twist.multimesh; var n := 0; for q in up: for k: int in int(w.ents.view[q[1]].get("house", 1)) + 1:
		var h := _rails().height(q[1], k); if h < 0.05 or n >= m.instance_count: continue
		var c := _car(q[1], k); var wide := 0.62 if k else 1.0; m.set_instance_transform(n, Transform3D(Basis(Vector3.UP, c.basis.get_euler().y) * Basis.from_scale(Vector3(wide, h / HIGH, wide * 1.4)) * Basis(Vector3.UP, _clock * -5.0 + k), c.origin + Vector3.DOWN * h)); m.set_instance_custom_data(n, Color(0, 1, fposmod(q[1] * 0.618 + k * 0.37, 1.0), 0)); n += 1
	m.visible_instance_count = n
	for i in 2: var e := _whirls[i]; e.emitting = i < up.size() and Settings.v.particles >= 0.05; if e.emitting: var c := _car(up[i][1], 0); e.transform = Transform3D(Basis(Vector3.UP, c.basis.get_euler().y), c.origin + Vector3.DOWN * _rails().height(up[i][1], 0))
	near = near.filter(func(q): return speed(q[1]) > 4.0 and q[0] < 14400.0 and q[2] != "fly")
	for i in 3: for e: GPUParticles3D in _trails[i]: e.emitting = i < near.size() and Settings.v.particles >= 0.05; if e.emitting: e.position = _car(near[i][1], 0) * Vector3(0, 0.15, 0.4)
## What lies in a stop rises and falls with its stock.
func _heap(dt: float) -> void:
	for id: int in _rise.duplicate():
		var b: Factory.B = w.fac.all.get(id); if b == null: continue
		var full: float = b.data.get("full", 0.0); var to := clampf(float(_sum(stock.get(id, {}))) / b.def.cap, 0.0, 1.0); if full != to: b.data.full = move_toward(full, to, dt * 0.4); w.builds._act(id)
		else: _rise.erase(id)
func _noise() -> void:
	for id: int in list:
		var e: Dictionary = w.ents.view.get(id, {}); if e.is_empty(): continue
		var now: String = "fly" if _rails().height(id, 0) > 0.0 else e.state; var old: Array = _was.get(id, [now, false]); var goes := speed(id) > (0.2 if old[1] else 0.7); if goes == old[1] and now == old[0] and _was.has(id): continue
		var there := Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 1.5, e.pos.y)
		if now == "low" and old[0] != "low": Sfx.play("chariot_low", there)
		elif now == "fly" and old[0] != "fly": Sfx.play("chariot_go", there, 1.2); w.fx.burst("blast", there + Vector3.DOWN * 1.5)
		elif old[0] == "fly" and now != "fly": Sfx.play("land", there); w.fx.burst("land", there + Vector3.DOWN * 1.5)
		elif goes and not old[1] and now != "fly": Sfx.play("chariot_go", there)
		_was[id] = [now, goes]
func speed(id: int) -> float: var r := _rails().row(id); return r[1] if r else 0.0
## What is wrong with those near you, and where to write it.
func says() -> Array:
	var r := []; for id: int in list: var e: Dictionary = w.ents.view.get(id, {}); if e and list[id].say and e.pos.distance_to(w.player.p2()) < SAID: r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 3.6 + _rails().height(id, 0), e.pos.y), list[id].say])
	return r

# ---------------------------------------------------------------- the window
func open(id := 0) -> void: at = id if id else at; _adding = false; _copying = false; var b: Factory.B = w.fac.all.get(at); _spot = b.pos if b else Vector2i.MAX; w.hud.open("chariots")
## What a stop is called. One that has just been built has no name yet.
func called(b: Factory.B) -> String: return _called(b.id)
func _called(id: int) -> String: var n: String = stops[id][0] if stops.has(id) else ""; return n if n else Data.BUILDINGS.stop.name
## Stays with what was opened: a stop that the host has not named yet has its page all the same, and keeps it when it gets another number.
func _find() -> void:
	if list.has(at) or stops.has(at): return
	var b := _building(at); if b == null and _spot != Vector2i.MAX: b = w.fac.at(_spot)
	if b == null or b.kind != "stop": at = (list.keys() + stops.keys() + [0])[0]; return
	at = b.id; if at >= Guess.TEMP: _new[at] = b.pos
	if not stops.has(at): stops[at] = ["", LOAD, b.filter]
## The host has named or refused what you built: what was asked of it goes out now, in the same order. Of one that is not there nothing is left to ask.
func _named() -> void:
	if _new.is_empty(): return
	for id: int in _new.keys():
		if w.fac.all.has(id): continue
		var b: Factory.B = w.fac.at(_new[id]); _new.erase(id); var q: Array = stops.get(id, []); stops.erase(id); if b == null or b.kind != "stop": continue
		_real[id] = b.id; if q: stops[b.id] = [q[0] if q[0] else stops.get(b.id, q)[0], q[1], q[2]]
		if at == id: at = b.id
	var wish := _later; _later = []; for a: Array in wish: _ask(a[0], a[1])
	_changed()
## The numbers in a request that the host has not given yet, those of its rows as well. Puts in every one it has given.
func _guessed(d: Array) -> Array:
	var r := []; for i in d.size():
		if d[i] is Array: r.append_array(_guessed(d[i]))
		elif d[i] is int: d[i] = _real.get(d[i], d[i]); if d[i] >= Guess.TEMP: r.append(d[i])
	return r
func _building(id: int) -> Factory.B: return w.fac.all.get(_real.get(id, id)) if _sham == null or id != _sham.id else _sham
func page() -> Array: return ["chariots", "Chariots"] if list or stops else []
func page_size() -> Vector2: return Vector2(996, 610)
func _here() -> bool: return w.hud.win != null and w.hud.tab == "chariots"
## Draws the window again when something in it came, went or changed its place. What only counts up and down does so by itself.
func _changed() -> void:
	if not _here(): return
	var f := get_viewport().gui_get_focus_owner(); if f is LineEdit and f.is_visible_in_tree(): return   # somebody is writing a name
	if _sign() != _key: w.hud._rebuild.call_deferred()
func _sign() -> Array: var here := _building(at); return [at, here.tier if here else 0, _adding, _copying, w.mod("build_cost"), stops.duplicate(true), list.keys().map(func(id): return [id, list[id].name, list[id].orders.duplicate(true), list[id].at, list[id].with, w.ents.view.get(id, {}).get("house", 0)])]
func _ask(act: String, d: Array) -> void:
	var wait := _guessed(d); if d[0] in wait and not _new.has(d[0]): return   # it was refused or taken down
	if act == "stop_set": stops[d[0]] = [d[1] if d[1] or not stops.has(d[0]) else stops[d[0]][0], d[2], d[3]]
	if act == "stop_set": _later = _later.filter(func(a): return a[0] != act or a[1][0] != d[0])   # the last word counts, whichever goes out first
	if act == "chariot_orders": _unsay(d[0])
	var whole := ["chariot_copy", "chariot_own"]; var behind := whole if act == "chariot_orders" else whole + ["chariot_orders"] if act in whole else []   # these go out in the order they were asked
	if wait.any(func(id): return _new.has(id)) or _later.any(func(a): return a[0] in behind): _later.append([act, d])
	else: w.guess.act(act, d)
	_asked = Net.sent; _again()
## Orders that wait and that newer ones for the same chariot, or one that shares with it, make nothing of. Not from before a copy, which needs them.
func _unsay(id: int) -> void:
	var share: int = list.get(id, {}).get("with", 0)
	for i in range(_later.size() - 1, -1, -1):
		var a: Array = _later[i]; if a[0] in ["chariot_copy", "chariot_own"]: return
		if a[0] == "chariot_orders" and (a[1][0] == id or share and list.get(a[1][0], {}).get("with", 0) == share): _later.remove_at(i)
func _again() -> void: if _here(): w.hud._rebuild.call_deferred()
func _show(id: int) -> void: at = _real.get(id, id); _adding = false; _copying = false; _again()
func draw_page(c: Control) -> void:
	_find(); _key = _sign()
	w.hud._head(c, "Chariots"); if at == 0: c.add_child(UI.label("Lay a golden track and build a chariot stop beside it.", 16, UI.DIM)); return
	var r := UI.h(22); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(r); var names := UI.v(6); var side := UI.scroll(names, Vector2(214, 470)); r.add_child(side); var v := UI.v(12); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(v)
	for id: int in _sorted(list): names.add_child(_name(id, list[id].name, "chariot"))
	if list and stops: names.add_child(UI.line())
	for id: int in _sorted(stops): names.add_child(_name(id, _called(id), "stop"))
	if list.has(at): _chariot(v, at)
	if stops.has(at) or _sham: _stop(v, at if stops.has(at) else _sham.id)
func _sorted(d: Dictionary) -> Array: var k := d.keys(); k.sort_custom(func(a, b): return _known(a).naturalnocasecmp_to(_known(b)) < 0); return k
func _known(id: int) -> String: return list[id].name if list.has(id) else _called(id)
func _name(id: int, name: String, icon: String) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(200, 42); UI.faces(b, id == at); b.pressed.connect(func(): Sfx.play("click"); _show(id)); if id == at: w.hud._making.win.set_meta("first", b)
	var r := UI.h(9); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = 12; r.offset_right = -8; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(r); r.add_child(UI.icon(icon, 26)); var l := UI.label(name, 15, UI.BONE, "body", 600 if id == at else 400); l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(l)
	if list.has(id): w.hud.live.append(func(): l.add_theme_color_override("font_color", UI.BAD if list.has(id) and list[id].say else UI.BONE)); w.hud.live.back().call()
	return b
func _title(name: String, set_: Callable) -> LineEdit:
	var e := UI.edit(name, "", func(_t): pass, 250); e.max_length = 20; var done := func() -> void: var t := Rules.named(e.text, name); if t != name: set_.call(t)
	e.text_submitted.connect(func(_t): e.release_focus()); e.focus_exited.connect(done); return e
## What lies somewhere, of how much. `what` gives item -> n.
func _goods(what: Callable, room: Callable) -> Control:
	var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 14); f.add_theme_constant_override("v_separation", 6); var was := [null]
	w.hud.live.append(func():
		var d: Dictionary = what.call(); var key := [d.duplicate(), room.call()]; if key == was[0]: return
		was[0] = key; for q in f.get_children(): f.remove_child(q); q.queue_free()
		f.add_child(UI.label("%s / %s" % [Data.fmt(_sum(d)), Data.fmt(key[1])], 15, UI.BONE, "body", 600))
		for k in d: var h := UI.h(4); h.add_child(UI.Chip.make(k, 20)); h.add_child(UI.label(Data.fmt(d[k]), 14)); h.tooltip_text = Data.ITEMS[k].name; f.add_child(h)); w.hud.live.back().call()
	return f

func _stop(v: Control, id: int) -> void:
	var q: Array = stops[id]; var b := _building(id); var top := UI.h(12); v.add_child(top); top.add_child(_title(_called(id), func(t): q[0] = t; _ask("stop_set", [id, t, q[1], q[2]])))
	top.add_child(UI.gap()); top.add_child(UI.tabs(["Load", "Unload"], q[1], func(i: int): q[1] = i; _ask("stop_set", [id, q[0], i, q[2]]))); if b == null: v.add_child(UI.label("Broken. It waits to be mended.", 15, UI.BAD)); return
	w.feature("trowel").window(v, b, w.hud, v.get_child(0), 1)
	if w.fac.stop_tile(b) == Vector2i.MAX: v.add_child(UI.label("There is no track in front of the stop.", 15, UI.BAD))
	var pick := func(k: String) -> void: q[2] = k; _ask("stop_set", [id, q[0], q[1], k])
	var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var any := UI.button("Anything", pick.bind(""), q[2] == ""); any.custom_minimum_size = Vector2(108, 50); g.add_child(any)
	for k in Data.ITEMS: var bt := UI.button("", pick.bind(k), q[2] == k); bt.custom_minimum_size = Vector2(50, 50); bt.tooltip_text = Data.ITEMS[k].name; var ch := UI.Chip.make(k, 28); ch.position = Vector2(11, 11); ch.size = Vector2(28, 28); bt.add_child(ch); g.add_child(bt)
	v.add_child(g); var row := UI.h(12); v.add_child(row); if q[2]: row.add_child(UI.label(Data.ITEMS[q[2]].name, 15))
	var goods := _goods(func(): return stock.get(id, {}), func(): return b.def.cap); goods.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(goods); v.add_child(UI.gap())
	var f := UI.h(12); v.add_child(f); var cost := Rules.price(w.mod("build_cost"), w.covenant)
	var price: float = Data.chariot(w.covenant).price * float(Data.CREWS[w.crew].cost); var buy := UI.button("Buy a chariot", func(): _ask("chariot_buy", [id]), true); f.add_child(buy); var full := UI.label("%d / %d" % [D.max, D.max], 15, UI.BAD); f.add_child(full); f.add_child(UI.cost(cost, w.stock(), price, w.st.credits)); f.add_child(UI.gap())
	w.hud.live.append(func(): buy.disabled = w.fac.stop_tile(b) == Vector2i.MAX or w.st.credits < price or w.cant_afford(cost) != "" or list.size() >= D.max; full.visible = list.size() >= D.max); w.hud.live.back().call()
	f.add_child(UI.button("Rotate", func(): _ask("rotate", [id]))); f.add_child(UI.button("Dismantle", func(): w.guess.act("remove", [_real.get(id, id)]); w.hud.close()))

func _chariot(v: Control, id: int) -> void:
	var c: Dictionary = list[id]; var e: Dictionary = w.ents.view.get(id, {}); var carts: int = e.get("house", 1); var top := UI.h(12); v.add_child(top); top.add_child(_title(c.name, func(t): c.name = t; _ask("chariot_name", [id, t])))
	var say := UI.label("", 15, UI.BAD); say.size_flags_horizontal = Control.SIZE_EXPAND_FILL; say.clip_text = true; say.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; top.add_child(say); w.hud.live.append(func(): say.text = _wrong(id)); w.hud.live.back().call()
	var load := UI.h(12); v.add_child(load); var goods := _goods(func(): return list[id].load if list.has(id) else {}, func(): return carts * D.cart); goods.size_flags_horizontal = Control.SIZE_EXPAND_FILL; load.add_child(goods)
	if carts < D.carts: var due := Data.scaled(Data.chariot(w.covenant).cart_cost, w.mod("build_cost")); load.add_child(UI.cost(due, w.stock())); var b := UI.button("Add a cart", func(): Net.send("chariot_cart", [id, 1])); load.add_child(b); w.hud.live.append(func(): b.disabled = w.cant_afford(due) != "" or speed(id) > 0.0); w.hud.live.back().call()
	if carts > 1: var b := UI.button("Take a cart off", func(): Net.send("chariot_cart", [id, -1])); load.add_child(b); w.hud.live.append(func(): b.disabled = speed(id) > 0.0); w.hud.live.back().call()
	v.add_child(UI.line()); var rows := UI.v(6); var choosing := _adding or _copying
	var mates := Rules.group(list.values(), c).filter(func(q): return not is_same(q, c)).map(func(q): return q.name)
	if mates:
		var h := UI.h(12); v.add_child(h); var l := _clipped("Shared with %s" % ", ".join(mates), UI.EYES.darkened(0.35)); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.tooltip_text = ", ".join(mates); l.mouse_filter = Control.MOUSE_FILTER_PASS; h.add_child(l); h.add_child(UI.button("Own orders", _own.bind(id), false, 13))
	if c.orders.is_empty() and not choosing: rows.add_child(UI.label("It waits until you give it a stop.", 15, UI.DIM))
	for i: int in c.orders.size(): rows.add_child(_row(id, c, i))
	if _adding: rows.add_child(_choose(id, c))
	var copies: Control = _copies(id) if _copying else null; if copies: rows.add_child(copies)
	w.hud._scroll(v, rows, Vector2(656, 226 if mates else 270)); var sc: ScrollContainer = w.hud.scroller; if copies: w.hud.live.append(func(): if _reveal and copies.position.y > 0.0: _reveal = false; sc.scroll_vertical = int(copies.position.y))
	var f := UI.h(12); v.add_child(f)
	if _copying: f.add_child(UI.button("✕", func(): _copying = false; _again()))   # below the list, which may be long
	if not choosing:
		var add := UI.button("Add a stop", func(): _adding = true; _again(), c.orders.is_empty()); add.disabled = stops.is_empty() or c.orders.size() >= D.orders; f.add_child(add)
		if _givers(id): f.add_child(UI.button("Copy orders", func(): _copying = true; _reveal = true; _again()))
	f.add_child(UI.gap()); var away := UI.button("Send away", func(): pass); away.pressed.connect(_away.bind(id, away)); f.add_child(away)
## What keeps it from being of use. That it goes to and fro with the same load the host does not mind.
func _wrong(id: int) -> String:
	if not list.has(id): return ""
	var c: Dictionary = list[id]; if c.say: return c.say
	return "No stop unloads" if c.orders and c.orders.all(func(o): return stops.has(o[0]) and stops[o[0]][1] == LOAD) and _sum(c.load) >= int(w.ents.view.get(id, {}).get("house", 1)) * D.cart else ""
## Asks once when somebody rides on it or it has somewhere to go.
func _away(id: int, b: Button) -> void:
	if b.text != "Send away?" and list.has(id) and (list[id].orders or w.ents.people.values().any(func(a): return a.get("on", 0) == id)): b.text = "Send away?"; return
	Net.send("chariot_away", [id]); at = 0
## New orders for a chariot and all that share with it, seen at once.
func _order(id: int, rows: Array) -> void:
	for q: Dictionary in Rules.group(list.values(), list[id]): _give(q, rows)
	_ask("chariot_orders", [id, rows])
## The same as the host does it: it goes on to the stop it was going to while that is still among them.
static func _give(c: Dictionary, rows: Array) -> void: var i := Rules.going(c.orders, c.at, rows); c.orders = rows.duplicate(true); c.at = maxi(0, i)
## A change in the orders of one, by `what`, which works on a copy of them.
func _edit(id: int, what: Callable) -> void: var rows: Array = list[id].orders.duplicate(true); what.call(rows); _order(id, rows)
## Takes the orders of another, once or from now on.
func _copy(id: int, from: int, share: bool) -> void:
	var c: Dictionary = list[id]; var q: Dictionary = list[from]; _copying = false
	if not share:
		for m: Dictionary in Rules.group(list.values(), c): _give(m, q.orders)
	elif c.with == 0 or c.with != q.with: Rules.join(list.values(), c, q); _give(c, q.orders)
	_ask("chariot_copy", [id, from, share])
func _own(id: int) -> void: list[id].with = 0; Rules.lone(list.values()); _ask("chariot_own", [id])
## Those that have orders to give to this one: none of those that have the same already because they share them.
func _givers(id: int) -> Array:
	var mine_: int = list[id].with; return _sorted(list).filter(func(k): return k != id and list[k].orders and not (mine_ and list[k].with == mine_))
static func _clipped(t: String, c := UI.BONE, size := 15, weight := 400) -> Label: var l := UI.label(t, size, c, "body", weight); l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; return l
func _row(id: int, c: Dictionary, i: int) -> Control:
	var o: Array = c.orders[i]; var p := UI.card(5, i == c.at); var r := UI.h(6); p.add_child(r); r.add_child(Control.new()); var l := UI.label(_called(o[0]) if stops.has(o[0]) else "", 15, UI.BONE, "body", 600 if i == c.at else 400); l.custom_minimum_size.x = 130; l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(l)
	if o[1] == WAIT:
		for k in [["−", -5], ["", 0], ["+", 5]]:
			if k[1] == 0: var s := UI.label("%d s" % o[2], 14); s.custom_minimum_size.x = 40; s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; r.add_child(s); continue
			var b := UI.button(k[0], _put.bind(clampi(o[2] + k[1], D.wait[0], D.wait[1]), 2, id, i), false, 13); b.disabled = o[2] == D.wait[int(k[1] > 0)]; r.add_child(b)
	r.add_child(UI.tabs(["Until full", "Until empty", "For"], o[1], _put.bind(1, id, i), 12))
	for k in [["▲", -1], ["▼", 1]]: var b := UI.button(k[0], _edit.bind(id, _trade.bind(i, i + k[1])), false, 12); b.disabled = i + k[1] < 0 or i + k[1] >= c.orders.size(); r.add_child(b)
	r.add_child(UI.button("✕", _edit.bind(id, func(rows): rows.remove_at(i)), false, 12)); return p
## One thing in one order: `k` 1 how long, 2 the seconds.
func _put(x: int, k: int, id: int, i: int) -> void: _edit(id, func(rows): rows[i][k] = x)
static func _trade(rows: Array, i: int, k: int) -> void: var o: Array = rows[i]; rows[i] = rows[k]; rows[k] = o
## Which stop to add. What a stop is for says how long one stays there, until somebody changes it.
func _choose(id: int, c: Dictionary) -> Control:
	var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 6); f.add_theme_constant_override("v_separation", 6); f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s: int in _sorted(stops): f.add_child(UI.button(_called(s), func(): _adding = false; _edit(id, func(rows): rows.append([s, FULL if stops[s][1] == LOAD else EMPTY, 30])), true))
	f.add_child(UI.button("✕", func(): _adding = false; _again())); return f
## Whose orders to take: each with where it goes, in short.
func _copies(id: int) -> Control:
	var v := UI.v(6); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k: int in _givers(id):
		var p := UI.card(5); var r := UI.h(8); p.add_child(r); r.add_child(Control.new()); var n := _clipped(list[k].name, UI.BONE, 15, 600); n.custom_minimum_size.x = 170; r.add_child(n)
		var way := _clipped(", ".join(list[k].orders.map(func(o): return _called(o[0]))), UI.DIM, 14); way.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(way)
		r.add_child(UI.button("Copy", _copy.bind(id, k, false), false, 13)); r.add_child(UI.button("Share", _copy.bind(id, k, true), false, 13)); v.add_child(p)
	return v

## Seen once behind the loading cover: all seven kinds, the fire of a turn and the lamp, and a page with everything on it.
func warm(stand: Node3D) -> void:
	for x in _mm + [_wall, _twist, _rein, _lamp]: var m := Mats.multi(x.multimesh.mesh, 1); m.multimesh.visible_instance_count = 1; m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO)); m.multimesh.set_instance_custom_data(0, Color(0, 1, 0, 1)); stand.add_child(m)
var _sham: Factory.B; var _kept := []   ## a stop that is only there while the window is rehearsed, and what was known before
func rehearse(on: bool) -> void:
	if not on: list = _kept[0]; stops = _kept[1]; at = _kept[2]; _sham = null; return
	_kept = [list, stops, at]; list = {}; stops = {}
	_sham = Factory.B.new(); _sham.id = -2; _sham.type = "stop"; _sham.def = Data.BUILDINGS.stop; _sham.kind = "stop"; stops[-2] = [Data.STOP_NAMES[0], LOAD, Data.ITEMS.keys()[0]]; at = -1
	list[-1] = {name = Data.CHARIOT_NAMES[0], load = {Data.ITEMS.keys()[0]: 1}, orders = [[-2, FULL, 30], [-2, WAIT, 30]], at = 0, with = 0, say = Data.STOP_NAMES[0]}
