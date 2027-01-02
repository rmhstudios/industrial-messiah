extends Feature
## The scarlet cord: how it hangs, how one ties it from post to post, and the ride along it. Which posts are tied the host says, see
## scripts/sim/parts/cords.gd, what you tie yourself shows at once. The ride is your own machine's alone: it leads the body with `Player.guide`,
## and everybody else sees where you are, as when you walk. Nothing asks the host whether you may.

const D := Data.CORD
const NONE := Vector2i.MAX
const RINGS := 28; const ROUND := 6   ## of the tube that all of them are drawn with
const LOOK := {foot = 1.7, off = 0.42, cone = 0.93, shown = 4.0}   ## metres up a post where one takes up a cord, how far beside it one may look. cos of how far beside a cord. Seconds one reads how to let go
const EASE := Vector2(0.18, 0.42)     ## seconds until you hang, from close by and from as far as one reaches
const FREE := 0.25                    ## seconds after letting go in which no cord is offered, or one press would do both
const LATE := 0.4                     ## seconds a cord of yours stays drawn after the host has dealt with it. Its own word on cords may come a moment later

var ties := {}                        ## as the host has it, see Cords.key
var _wish := {}                       ## key -> [tied or not, number of the request, when it is forgotten]
var posts := {}                       ## tile -> its ring
var lines := []                       ## what hangs there: [key, ring, ring]
var _due := true; var now := 0.0; var _free := 0.0
var _mm: MultiMeshInstance3D; var _dream: MultiMeshInstance3D
var _from := NONE                     ## the post you hold a cord of
var _seen := []                       ## the last answer for a post that is only wished for: [tile, how many changes ago, other post]
var _turn := 0                        ## counts what may change such an answer

func _ready() -> void:
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/cord.gdshader"); mat.set_shader_parameter("col", Mats.SLOTS.scarlet[1])
	_mm = _strings(tube(mat), 32); _dream = _strings(_mm.multimesh.mesh, 4); w.builds.changed.connect(_built)
func _strings(mesh: Mesh, n: int) -> MultiMeshInstance3D:
	var m := Mats.multi(mesh, n); m.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 600, 2400)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); return m
## One metre of cord, straight. The shader does the rest.
static func tube(mat: Material) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for i in RINGS + 1: for k in ROUND + 1: var q := Vector3(0, sin(k * TAU / ROUND), cos(k * TAU / ROUND)); v.append(Vector3(float(i) / RINGS, 0, 0) + q * 0.02); n.append(q); uv.append(Vector2(float(i) / RINGS, float(k) / ROUND))
	for i in RINGS: for k in ROUND: var o := i * (ROUND + 1) + k; ix.append_array([o, o + 1, o + ROUND + 1, o + 1, o + ROUND + 2, o + ROUND + 1])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, mat); return m
static func _hang(m: MultiMesh, i: int, a: Vector3, b: Vector3, dream := false) -> void:
	var d := b - a; m.set_instance_transform(i, Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP).normalized() if absf(d.x) + absf(d.z) > 0.01 else Vector3.RIGHT), a)); m.set_instance_custom_data(i, Color(D.sag * d.length(), fposmod(a.x * 0.137 + b.z * 0.071, 1.0), float(dream), 0.0))

# ---------------------------------------------------------------- which there are
func hello(d: Dictionary) -> void: ties = Cords.read(d.get("ties")); _due = true
func on(m: String, d: Variant) -> bool:
	if m != "cords": return false
	ties = Cords.read(d); _due = true; return true
func state(_d: Dictionary) -> void: for q: Array in _wish.values(): if q[2] == INF and w.my_stat()[Rows.Crew.SEQ] >= q[1]: q[2] = now + LATE
## Yours, before the host has said so. Whoever hosts has heard of it already.
func _want(k: Vector4i, want: bool) -> void:
	if not Net.sim: _wish[k] = [want, Net.sent, INF]
	_due = true
func _built(b: Factory.B, there: bool) -> void:
	if b.kind == "shell" and posts: _due = true   # a floor lifts what stands on it
	if b.kind != "cord": return
	_due = true; if not there or b.id < Guess.TEMP: return
	_fresh(); var to := Cords.pick(w.fac, w.terrain, posts.keys(), _all(), b.pos); if to != NONE: _want(Cords.key(b.pos, to), true)
func _all() -> Dictionary:
	var r := {}; for q in lines: r[q[0]] = true
	return r
func tied(k: Vector4i) -> bool: return lines.any(func(q): return q[0] == k)
func _fresh() -> void:
	_due = false; _turn += 1; posts.clear(); for b: Factory.B in w.fac.of("cord"): posts[b.pos] = Cords.ring(w.fac, b.pos)
	lines.clear(); var l := ties.duplicate()
	for k: Vector4i in _wish:
		if _wish[k][0]: l[k] = true
		else: l.erase(k)
	for k: Vector4i in l: var e := Cords.ends(k); if posts.has(e[0]) and posts.has(e[1]): lines.append([k, posts[e[0]], posts[e[1]]])
	var m := _mm.multimesh; if m.instance_count < lines.size(): m.instance_count = lines.size() + 32
	m.visible_instance_count = lines.size(); for i in lines.size(): _hang(m, i, lines[i][1], lines[i][2])
## Nobody walks through the foot of a post, but round it.
func round(p: Vector2, r: float) -> Vector2:
	if posts.is_empty(): return p
	var t := Vector2i((p * 0.5).floor()); if not posts.has(t): return p
	var c := Vector2(t) * 2.0 + Vector2.ONE; var far := r + 0.18; var d := p - c; return p if d.length() >= far else c + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * far

# ---------------------------------------------------------------- tying
func _asleep() -> bool: return w.title or w.player.puppet
func _me() -> Player: return w.player
## The post whose stem you look at from close by. high: how far up that counts.
func _post(o: Vector3, dir: Vector3, high: float) -> Vector2i:
	var p := _me(); o += dir * maxf(0.0, (p.pos - o).dot(dir)); var best := NONE; var closest: float = D.near
	for t: Vector2i in posts:
		var r: Vector3 = posts[t]; var d := Vector2(r.x - p.pos.x, r.z - p.pos.z).length(); if d > closest or absf(r.y - D.hook - p.pos.y) > 2.0: continue
		var f := r + Vector3.DOWN * D.hook; var q := Geometry3D.get_closest_points_between_segments(o, o + dir * (D.near + 2.0), f, f + Vector3.UP * high); if q[0].distance_to(q[1]) < LOOK.off: closest = d; best = t
	return best
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var p := _me(); if _key != Vector4i.ZERO: return {use = "cord_off", text = "Let go"} if _t < LOOK.shown else {use = "cord_off"}
	if posts.is_empty() or p.on or p.tools.extra or not (p.hands() or p.swims and _may()): return {}
	var t := NONE if p.swims else _post(o, dir, LOOK.foot if _from == NONE else D.hook + 0.2)
	if _from != NONE:
		if t == NONE: return {}
		if t == _from: return {use = "cord_end", text = "Leave it"}
		var k := Cords.key(_from, t); if tied(k): return {use = "cord_untie", key = k, text = "Untie"}
		var no := _bars(_from, t); return {use = "", text = no} if no else {use = "cord_tie", key = k, text = "Tie it here"}
	if t != NONE: return {use = "cord_from", tile = t, text = "Tie a cord"}
	if now < _free or not _may(): return {}
	var q := near(p.pos + Vector3.UP * 1.2); if q.is_empty(): return {}
	var r := {use = "cord_hold", key = q[0], u = q[1], text = "Take hold"}; var to: Vector3 = q[2] - o; if p.grounded and not p.swims: r.late = true; r.aside = to.normalized().dot(dir) < LOOK.cone
	return r
func _bars(a: Vector2i, b: Vector2i) -> String:
	var l := _all(); return "%d cords to a post at most" % D.most if Cords.count(l, a) >= D.most or Cords.count(l, b) >= D.most else Cords.bars(w.terrain, posts[a], posts[b])
func use(t: Dictionary) -> bool:
	var p := _me()
	match t.get("use", ""):
		"cord_from": _from = t.tile; p.builder.set_build(""); p.tools.gesture(Figures.USE); Sfx.play("cloth", p.pos)
		"cord_end": _leave()
		"cord_tie": Net.send("cord_tie", Cords.ends(t.key) as Array); _want(t.key, true); _tied()
		"cord_untie": Net.send("cord_untie", Cords.ends(t.key) as Array); _want(t.key, false); _tied()
		"cord_hold": hold(t.key, t.u)
		"cord_off": let_go(true)
	return true
func _tied() -> void: _from = NONE; _me().tools.gesture(Figures.USE); Sfx.play("cord_take", _me().pos)
func _leave() -> void: _from = NONE; Sfx.play("cloth", _me().pos)
func busy() -> bool: return _from != NONE or _key != Vector4i.ZERO
func press() -> bool:
	if _from != NONE: _leave()
	return true
func guard(down: bool) -> bool:
	if down and _from != NONE: _leave()
	return down
func hint() -> String: return "{use} tie     {hit} leave" if _from != NONE else ""
func command(a: String) -> bool:
	if a != "jump" or _key == Vector4i.ZERO: return false
	let_go(true); return true

# ---------------------------------------------------------------- the ride
var _key := Vector4i.ZERO             ## the cord you hang on, ZERO: none. Two posts never stand on one tile
var _to := NONE; var _a: Vector3; var _b: Vector3   ## the post you come to, the ring behind you and the one ahead
var _s := 0.0; var _v := 0.0; var _pace := 0.0      ## metres along it, m/s, and those it goes back to
var _t := 0.0; var _ease := 0.0; var _off := Vector3.ZERO   ## since when you hang, seconds until you do, and from where you came
var _side := Vector3.ZERO; var _legs := 0.0   ## aside round a post, how far your legs are drawn up

func _may() -> bool:
	var p := _me(); return p.control and not p.idle() and not p.vehicle and not p.worm and p.on == 0 and not p.bound and not p.tumbling and not p.guide.is_valid() and not w.full() and w.ents.load_() == 0 and not w.feature("games").still()
## The nearest cord within reach of a chest at `c` on which there is room: [key, how far along, where], or [].
func near(c: Vector3) -> Array:
	var best := []; var far: float = D.grab
	for q in lines:
		var a: Vector3 = q[1]; var b: Vector3 = q[2]; if c.y < minf(a.y, b.y) - 12.0 or c.y > maxf(a.y, b.y) + D.grab: continue
		var d := b - a; var u := clampf((c - a).dot(d) / d.length_squared(), 0.0, 1.0); var at := Cords.along(a, b, u); var m := at.distance_to(c)
		if m < far and _legs_at(at) <= D.lift and not _shut(c, at): far = m; best = [q[0], u, at]
	return best
## How far one has to draw up the legs there, INF where no legs would do.
func _legs_at(at: Vector3) -> float: var y: float = at.y - D.hang; var up := _under(Vector3(at.x, y, at.z)) + 0.1 - y; return maxf(up, 0.0) if up <= D.lift else INF
## What is under feet at `p`: the land or a lake, a floor or a roof, whatever stands there. INF where no body has room.
func _under(p: Vector3) -> float:
	var g: float = maxf(w.terrain.height(p.x, p.z), w.terrain.level); var k: float = w.fac.deck(p, D.lift); if not is_nan(k): g = maxf(g, k)
	var s: Vector2 = w.solid.ground(p, D.lift); return INF if s.y > 0.0 else maxf(g, s.x)
## A wall, a roof or a machine between two places. Walls are asked for from tile to tile.
func _shut(a: Vector3, b: Vector3) -> bool: var n := maxi(1, ceili(a.distance_to(b) / 1.5)); return range(n).any(func(i): return _bar(a.lerp(b, float(i) / n), a.lerp(b, (i + 1.0) / n)))
func _bar(a: Vector3, b: Vector3) -> bool: var r: Factory.B = w.fac.piece(Factory.tile(b), 1); var far := a.distance_to(b); return w.solid.reach(a, b - a, far) < far - 0.05 or w.fac.wall(a, b) != null or r != null and minf(a.y, b.y) < r.level + Data.ROOM_H and maxf(a.y, b.y) > r.level + Data.ROOM_H
func hold(k: Vector4i, u: float) -> void:
	var p := _me(); var q := lines.filter(func(row): return row[0] == k); if q.is_empty() or not _may(): return
	var came := p.vel; var a: Vector3 = q[0][1]; var b: Vector3 = q[0][2]; var l := a.distance_to(b); var d := Cords.way(a, b, u); var flat := Vector3(d.x, 0, d.z).normalized(); var ahead := p.fwd().dot(flat); if absf(ahead) < 0.15 and absf(came.dot(d)) > 1.0: ahead = came.dot(d)
	var e := Cords.ends(k); var there := ahead >= 0.0
	if (l * (1.0 - u) if there else l * u) < 3.0 and _next(e[1] if there else e[0], k, flat if there else -flat).is_empty(): there = not there   # who takes hold at the last post looking out goes back along it, or would fall off at once
	_from = NONE; _key = k; _to = e[1] if there else e[0]; _a = a if there else b; _b = b if there else a; _s = l * (u if there else 1.0 - u); if not there: d = -d
	_pace = maxf(D.speed, came.dot(d)); _v = maxf(D.slow, came.dot(d)); _t = 0.0; _side = Vector3.ZERO; _legs = _legs_at(Cords.along(_a, _b, _s / l)); if _legs == INF: _legs = 0.0
	p.unbind(); p.builder.set_build(""); p.gamepad.pad_let_go(); p.flight.launched = false; p.swims = false; p.grounded = false; p.bound = true; p.manner = Figures.HANG; p.guide = _glide
	_off = p.pos - _body(); _ease = lerpf(EASE.x, EASE.y, clampf(_off.length() / D.grab, 0.0, 1.0)); Sfx.play("cord_take", p.pos); Pad.buzz(0.3, 0.2, 0.10)
## Where your feet are when you hang there.
func _body() -> Vector3: return Cords.along(_a, _b, _s / _a.distance_to(_b)) + Vector3.UP * (_legs - D.hang) + _side
func _glide(dt: float) -> void: var n := maxi(1, ceili(_v * dt / Player.PIECE)); for i in n: if _key != Vector4i.ZERO: _piece(dt / n)
func _piece(dt: float) -> void:
	var p := _me(); if p.dead: return
	if not tied(_key): let_go(false); return
	_t += dt; var l := _a.distance_to(_b); var way := Cords.way(_a, _b, _s / l); var flat := Vector3(way.x, 0, way.z).normalized(); var wd := p.walk.wish()
	if wd.length() > 0.5 and wd.normalized().dot(flat) < -0.6:   # pulls the other way: brakes, stops and turns round
		_v -= D.brake * dt; _pace = D.speed; if _v <= 0.0: _turn_back(); way = -way; flat = -flat; _v = 1.0
	else:   # a weight on a slope that comes back to its pace, worked out whole, so that the number of pictures does not matter
		var k: float = D.pull if _v < _pace else D.wear; var to: float = _pace - Player.G * way.y / k; _v = to + (_v - to) * exp(-k * dt); if _v < D.slow: _v = move_toward(_v, D.slow, D.brake * 2.0 * dt)
	var was := p.pos; _s += _v * dt; var over := 0
	while _s >= l and over < 8:
		over += 1; var n := _next(_to, _key, flat); if n.is_empty(): _s = l; p.pos = _body() + _off * _left(); _speed(dt, flat, way); let_go(false); return
		_s -= l; _key = n[0]; _to = Cords.other(_key, _to); _a = n[1]; _b = n[2]; l = _a.distance_to(_b); way = Cords.way(_a, _b, _s / l); flat = Vector3(way.x, 0, way.z).normalized(); Sfx.play("cord_take", p.pos, 0.15); Pad.buzz(0.15, 0.1, 0.05)
	var gap := minf(_s, l - _s); _side = _side.lerp(flat.cross(Vector3.UP) * D.wide * (1.0 - smoothstep(0.0, D.past, gap)), 1.0 - exp(-dt * maxf(12.0, _v)))
	var here := 0.0; var soon := 0.0
	for x: float in [0.0, 0.35 + _v * dt, _v * 0.12, _v * 0.25]:
		var up := _legs_at(Cords.along(_a, _b, minf(_s + x, l) / l))
		if x <= 0.35 + _v * dt: here = maxf(here, up)
		elif up < INF: soon = maxf(soon, up)
	_speed(dt, flat, way); if here == INF or _shut(was + Vector3.UP, _body() + _off * _left() + Vector3.UP): let_go(false); return   # nobody goes through a machine: who comes against one drops before it
	_legs = maxf(here, move_toward(_legs, maxf(here, soon), dt * 7.0)); p.pos = _body() + _off * _left(); var g: float = w.terrain.height(p.pos.x, p.pos.z); p.pos.y = maxf(p.pos.y, g)
	if p.swim.water() > p.pos.y + D.hang * 0.8: let_go(false)   # the water is up to your neck
func _speed(dt: float, flat: Vector3, way: Vector3) -> void:
	var p := _me(); p.vel = way * _v; p.ground_speed = Vector2(p.vel.x, p.vel.z).length(); p.grounded = false; p.body_yaw = lerp_angle(p.body_yaw, atan2(-flat.x, -flat.z), 1.0 - exp(-dt * 11.0))
## How much is left of the way from where you took hold.
func _left() -> float: return 1.0 - smoothstep(0.0, 1.0, _t / _ease)
func _turn_back() -> void: _s = _a.distance_to(_b) - _s; _to = Cords.other(_key, _to); var a := _a; _a = _b; _b = a
## The cord on which you go on at a post: the one that lies most nearly ahead of where you look. Who only looks back over their shoulder goes straight on. [] if there is none.
func _next(t: Vector2i, but: Vector4i, flat: Vector3) -> Array:
	var see := _me().fwd(); if see.dot(flat) < -0.2: see = flat
	var best := []; var least: float = cos(deg_to_rad(D.turn))
	for q in lines:
		if q[0] == but or not Cords.has(q[0], t): continue
		var a: Vector3 = posts[t]; var b: Vector3 = q[2] if q[1] == a else q[1]; var k := Vector3(b.x - a.x, 0, b.z - a.z).normalized().dot(see); if k > least: least = k; best = [q[0], a, b]
	return best
## Off it, with all the speed you have. leap: because you want to.
func let_go(leap: bool) -> void:
	var p := _me(); _key = Vector4i.ZERO; _free = now + FREE; p.unbind(); p.grounded = false; if leap: p.vel.y = maxf(p.vel.y, 0.0) + D.leap
	Sfx.play("cloth", p.pos)

# ---------------------------------------------------------------- every frame
var _hung := {}   ## others who hang on one
func step(dt: float) -> void:
	now += dt; for k: Vector4i in _wish.keys(): if now > _wish[k][2]: _wish.erase(k); _due = true
	if _due: _fresh()
	var p := _me()
	if _key != Vector4i.ZERO and (p.guide != _glide or p.dead): _key = Vector4i.ZERO   # something else has your body now
	if _from != NONE and (not posts.has(_from) or not p.hands() or p.on or p.builder.build != "" or p.builder.removing or p.pos.distance_to(posts[_from]) > D.reach + 8.0): _from = NONE
	_dreams()
	for who: int in w.ents.people:
		var a: Dictionary = w.ents.people[who]; var hangs: bool = who != w.my_id and a.get("act", 0) == Figures.HANG; if hangs == _hung.has(who): continue
		if hangs: _hung[who] = true; Sfx.play("cord_take", a.at)
		else: _hung.erase(who)
## The cords that are not there yet: from the post you would put up, and the one in your hand.
func _dreams() -> void:
	var p := _me(); var l := []
	if p.builder.build == "cord" and p.builder.why == "" and p.builder.path and not _asleep():
		var t: Vector2i = p.builder.path.back()[0]; if _seen.is_empty() or _seen[0] != t or _seen[1] != _turn: _seen = [t, _turn, Cords.pick(w.fac, w.terrain, posts.keys(), _all(), t)]
		if _seen[2] != NONE: l.append([Cords.ring(w.fac, t), posts[_seen[2]]])
	if _from != NONE:
		var to: Vector2i = Cords.other(p.target.key, _from) if p.target.get("use", "") in ["cord_tie", "cord_untie"] else NONE; l.append([posts[_from], posts[to] if to != NONE else p.pos + Vector3.UP * 1.15 + p.fwd() * 0.45 + p.fwd().cross(Vector3.UP) * 0.25])
	_dream.multimesh.visible_instance_count = l.size(); for i in l.size(): _hang(_dream.multimesh, i, l[i][0], l[i][1], true)
## Who rides nearest to an ear at `c`, for the whirr: [metres, where, null, how high it sounds], or [].
func heard_at(c: Vector3) -> Array:
	var p := _me(); if _key != Vector4i.ZERO: return [0.0, p.pos + Vector3.UP * D.hang, null, _pitch(_v)]
	var best := []; for who: int in _hung: var a: Dictionary = w.ents.people.get(who, {}); if a and a.has("at") and (best.is_empty() or c.distance_to(a.at) < best[0]): best = [c.distance_to(a.at), a.at + Vector3.UP * D.hang, null, _pitch(a.spd)]
	return best
static func _pitch(v: float) -> float: return clampf(0.62 + v * 0.028, 0.6, 2.2)
func warm(stand: Node3D) -> void:
	var m := Mats.multi(_mm.multimesh.mesh, 2); stand.add_child(m); m.custom_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18)); m.multimesh.visible_instance_count = 2; for i in 2: _hang(m.multimesh, i, Vector3(-1, i, 0), Vector3(1, i, 0), i == 1)
## On the maps they are paths like any other.
func map(c: Control, at: Callable) -> void:
	for q in lines: var a: Vector2 = at.call(Vector2(q[1].x, q[1].z)); var b: Vector2 = at.call(Vector2(q[2].x, q[2].z)); if a.is_finite() and b.is_finite(): c.draw_line(a, b, Mats.SLOTS.scarlet[1], 1.5, true)
