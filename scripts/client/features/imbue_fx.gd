class_name ImbueFx extends MultiMeshInstance3D
## What the imbuements look like: on the blade in somebody's hand, in what falls from it, and on whom it meets. Held and fed by the feature `arms`.
## One batch for everybody, made once. What moves is moved by shaders/imbue.gdshader: here only the blades are told and new motes are born.
## With two in a weapon the first is on the blade and the second is what falls from it, so any pair is told apart.

const HELD := 320; const LOOSE := 1024      ## places for what rides on blades and marks, and for what has left them
const FULL := 15.0                          ## metres up to which motes are shown, beyond it only the light along the blade
const ON := {coal = 5, frost = 5, lightning = 3, water = 4, bees = 3, blossom = 4, gall = 4, stars = 6, bed = 3, step = 3, eye = 1, furnace = 6}   ## how many ride on a blade
const BIG := {1: 0.040, 2: 0.055, 3: 0.055, 4: 0.040, 5: 0.050, 6: 0.048, 7: 0.042, 8: 0.050, 9: 0.048, 10: 0.052, 11: 0.075, 12: 0.050, 13: 0.050, 14: 0.11}
const RATE := {1: 9.0, 2: 7.0, 3: 5.0, 4: 6.0, 5: 3.0, 6: 6.0, 7: 6.0, 8: 7.0, 9: 4.0, 10: 5.0, 11: 2.0, 12: 9.0}   ## motes a second that leave a blade
## What a raider shows: bit of Arms.LIT, kind, motes a second, how high they begin.
const ILLS := [[Arms.BURNS, 12, 9.0, 0.9], [Arms.SLOWED, 2, 5.0, 0.5], [Arms.VENOM, 13, 4.0, 1.3], [Arms.GALLED, 7, 4.0, 1.9], [Arms.OUT, 14, 2.0, 1.2]]

var w: World
var lit := {}        ## id of a raider -> bits of Arms.LIT
var eyes: Array = [] ## ids that somebody's eye is on
var held := {}       ## id -> [figure, imbues, step it was last said in]
var now := 0.0; var spent := 0; var told := {}   ## spent: microseconds the last step took. told: how often each kind was put, a screen or none
var _n := 0; var _next := 0; var _used := 0; var _tip := {}; var _owe := {}; var _mat := ShaderMaterial.new(); var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_mat.shader = load("res://shaders/imbue.gdshader"); _mat.render_priority = 2
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = _mat
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = HELD + LOOSE
	for i in HELD + LOOSE: mm.set_instance_transform(i, _none())
	multimesh = mm; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200))
static func _none() -> Transform3D: return Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
static func _num(id: String) -> int: return Data.IMBUE[id].num

## Somebody holds this weapon this frame. Called again each frame for as long as they do.
func hold(id: int, fig: int, imbues: Array) -> void:
	if imbues: held[id] = [fig, imbues.map(_num), _n]
	else: held.erase(id)
## -> [guard, tip] of their blade in the world, empty without one.
func _edge(id: int) -> PackedVector3Array:
	if not held.has(id): return PackedVector3Array()
	return w.figs.nat.edge(held[id][0])

# ---------------------------------------------------------------- the two kinds of place
func _put(i: int, o: Vector3, v: Vector3, born: float, life: float, size: float, kind: int, seed_: float, way: int, power: float) -> void:
	told[kind] = told.get(kind, 0) + 1
	multimesh.set_instance_transform(i, Transform3D(v, Vector3(born, life, size), Vector3.ZERO, o)); multimesh.set_instance_custom_data(i, Color(kind, seed_, way, power))
## One that has left: it flies by itself and is forgotten.
func mote(kind: int, at: Vector3, vel: Vector3, life: float, size := 0.0, power := 1.0) -> void:
	_put(HELD + _next, at, vel, now, life, size if size > 0.0 else float(BIG[kind]), kind, _rng.randf(), 0, power); _next = (_next + 1) % LOOSE
## A fork from one place to another.
func bolt(a: Vector3, b: Vector3, life := 0.28, width := 0.22) -> void:
	_put(HELD + _next, a, b - a, now, life, width, 3, _rng.randf(), 3, 1.0); _next = (_next + 1) % LOOSE
func _ride(kind: int, a: Vector3, v: Vector3, size: float, seed_: float, way := 1, power := 1.0) -> void:
	if _used >= HELD: return
	_put(_used, a, v, now - 0.3 if way == 0 else now, 1.0, size, kind, seed_, way, power); _used += 1   # a loose one here is born anew every frame, so it keeps its place
func _spray(amount: float) -> int:
	return int(amount) + int(_rng.randf() < amount - int(amount))
func _scatter(r: float) -> Vector3: return Vector3(_rng.randf_range(-r, r), _rng.randf_range(-r, r), _rng.randf_range(-r, r))

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec(); now += dt; _n += 1; _mat.set_shader_parameter("now", now)
	var before := _used; _used = 0
	var share: float = clampf(Settings.v.particles, 0.0, 1.5); var cam := w.cam_pos()
	for id: int in held.keys():
		var h: Array = held[id]
		if _n - h[2] > 2: held.erase(id); _tip.erase(id); continue
		var e: PackedVector3Array = w.figs.nat.edge(h[0]); if e.size() < 2: continue
		var a := e[0]; var v := e[1] - a; var l: Array = h[1]; var first: int = l[0]; var far := cam.distance_to(a)
		var swung: float = minf((e[1] - _tip.get(id, e[1])).length() / maxf(dt, 0.001), 30.0); var from: Vector3 = _tip.get(id, e[1]); _tip[id] = e[1]
		_ride(15, a, v, 0.17, first, 2, 1.0 if far < FULL else 1.4)
		if far > FULL or share < 0.05: continue
		var key: String = Data.IMBUE.keys()[first - 1]
		if first == 3:
			for i in 2:
				var at := fposmod(now * 2.6 + i * 0.5 + id * 0.37, 1.0)
				if at < 0.45: _ride(3, a, v, 0.20 if i == 0 else 0.13, i * 0.41 + floorf(now * 2.6 + i * 0.5) * 0.13, 3)
		for i in ceili(int(ON[key]) * minf(share, 1.0)): _ride(first, a, v, BIG[first], fposmod(i * 0.6180339 + id * 0.137 + 0.05, 1.0))
		var falls: int = l[1] if l.size() > 1 else first
		var rate: float = RATE[falls] * share * (1.0 if l.size() > 1 else 0.6) * (1.0 + minf(swung * 0.45, 5.0))
		for i in _spray(rate * dt):
			var s := _rng.randf_range(0.15, 1.0); var p := a + v * s
			if swung > 3.0: p = p.lerp(from, _rng.randf() * s)
			mote(falls, p + _scatter(0.03), _scatter(0.25) + (Vector3(0, -0.2, 0) if falls in [4, 7] else Vector3(0, 0.15, 0)), _rng.randf_range(0.5, 0.95), float(BIG[falls]) * 0.9)
	_ills(dt, cam, share)
	for i in range(_used, before): multimesh.set_instance_transform(i, _none())
	spent = Time.get_ticks_usec() - t0
## Where somebody of the enemy stands, or nowhere.
func _feet(id: int) -> Vector3:
	var e: Dictionary = w.ents.view.get(id, {})
	return Vector3(e.pos.x, w.ents.ground(e.pos), e.pos.y) if e else Vector3.INF
func _ills(dt: float, cam: Vector3, share: float) -> void:
	for id: int in lit:
		var at := _feet(id); if at == Vector3.INF or cam.distance_to(at) > FULL * 2.5: continue
		var bits: int = lit[id]
		for q: Array in ILLS:
			if bits & q[0] == 0: continue
			var kind: int = q[1]
			for i in _spray(q[2] * maxf(share, 0.35) * dt):
				var an := _rng.randf() * TAU; var out := Vector3(cos(an), 0, sin(an))
				var vel := Vector3(0, 0.5, 0) if kind == 12 else Vector3(0, -0.15, 0) if kind == 7 else out * 0.2 + Vector3(0, 0.3, 0)
				mote(kind, at + out * _rng.randf_range(0.2, 0.45) + Vector3(0, q[3] + _rng.randf_range(-0.35, 0.25), 0), vel, _rng.randf_range(0.6, 1.0), float(BIG[kind]) * (2.0 if kind == 12 else 1.7))
		if bits & Arms.SLOWED:   # rime underfoot, keeping its places
			for i in 5: var an := i * TAU / 5.0 + id; _ride(2, at + Vector3(cos(an) * 0.5, 0.1, sin(an) * 0.5), Vector3.ZERO, 0.11, i * 0.2 + 0.01, 0)
	for id: int in eyes:
		var at := _feet(id); if at != Vector3.INF: _ride(11, at + Vector3(0, 2.25, 0), Vector3.ZERO, 0.2, 0.3, 0)
# ---------------------------------------------------------------- what happens once
## Their blade has met somebody: a burst of what is in it, at the tip.
func struck(id: int) -> void:
	var e := _edge(id); if e.size() < 2 or Settings.v.particles < 0.05: return
	for kind: int in held[id][1]:
		for i in ceili(9 * minf(Settings.v.particles, 1.0)):
			var d := _scatter(1.0).normalized()
			mote(kind, e[0].lerp(e[1], 0.85), d * _rng.randf_range(0.8, 2.2) + Vector3(0, 0.6, 0), _rng.randf_range(0.35, 0.6), float(BIG[kind]) * 1.4)
		if kind == 3: for i in 3: bolt(e[1], e[1] + _scatter(0.8), 0.18, 0.12)
## The fourth blow leaps from one to another.
func leap(a: Vector3, b: Vector3) -> void:
	bolt(a, b, 0.4, 0.34); bolt(a, b, 0.3, 0.16)
	for i in 8: mote(3, b, _scatter(2.0), 0.4, 0.09)
## Almond blossom goes out from whoever turned a blow aside, as far as it heals.
func blossom(at: Vector3) -> void:
	for i in 36:
		var an := i * TAU / 36.0; var out := Vector3(cos(an), 0, sin(an))
		mote(6, at + out * 0.6 + Vector3(0, 0.5 + (i % 3) * 0.3, 0), out * float(Data.ARMS.blossom) * 1.1, 0.95, 0.10)
