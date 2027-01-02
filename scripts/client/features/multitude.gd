extends Feature
## The multitude as one sees and hears it. Where each of them is and what they do is reckoned here, by every machine for itself and alike, in native/src/crowd.rs, from
## the few words of scripts/sim/parts/multitude.gd: how many, where their shrines are, and whom they follow since when. Whoever that is they copy as you see them.

const M := Data.MULTITUDE
const MODELS := ["pilgrim", "pilgrim_far", "pilgrim_shade"]   ## see `Crowd::show`: in full, plain, and only for shadows
const NEAR := 12.0                  ## metres up to which they are drawn in full. More with the detail and with a long lens, as for all people
const REACH := 4.0                  ## metres from which one feeds them
const ROUND := 10                   ## tiles round a shrine in which somebody may want to stand
const LAMPS := 4
const GLOW := 1.5                   ## how bright one of those is at night
const TRACED := 60.0                ## metres in which rays see them
const BESIDE := 3                   ## tiles, how wide the way of a race is kept free

var crowd := NativeCrowd.new()
var shrines := PackedVector2Array(); var lead := 0; var alarm := false
var _dark := false; var _behind := 0.0; var _t := 0.0   ## in a plague of darkness their time stands still, and is so many seconds behind that of the host. _t: one that never does
var _called := Vector2.INF   ## where the ark is that they go to, INF: nowhere
var _wet := -INF   ## how high the crowd knows the flood to stand
var _count := 0; var _seen := -1; var _now := 0.0; var _mms: Array[MultiMeshInstance3D] = []; var _lamps: Array[OmniLight3D] = []
var _todo: Array[Vector2i] = []; var _solid := {}; var _paths := {}; var _new := false; var _ate := {}; var _race := PackedInt32Array(); var _game := ""   ## what stands round the shrines, looked at one shrine a frame. _solid, _paths: tile of a shrine -> x, y, size of each. _new: the crowd has not heard of it. _ate: id of a shrine -> until when nobody feeds it

func _ready() -> void:
	crowd.setup(w.terrain.nat, w.terrain.seed, M.wave); crowd.water(w.terrain.level); w.builds.changed.connect(_changed)
	for i in MODELS.size(): var m := _body(i, NativeCrowd.holds(i)); m.multimesh.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 400, 2400)); m.visible = false; add_child(m); _mms.append(m)   # or the engine looks for all of them in every buffer
	for i in LAMPS: var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.76, 0.46); l.omni_range = 7.0; l.omni_attenuation = 1.2; l.light_specular = 0.2; l.light_energy = 0.0; l.visible = false; add_child(l); _lamps.append(l)

static func _body(i: int, n: int) -> MultiMeshInstance3D:
	var m := Mats.multi(Mats.plainer(Mats.model(MODELS[i])[0].mesh, 0.0), n, true, true); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if i == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return m

# ---------------------------------------------------------------- what the host says
## The clock runs by itself in between. The line only ever makes the word of the host late, so whatever is ahead of it is right at once, and behind it is right only when it is by more
## than the line can be. Or whoever joined on a bad one would see them behind all others for ever.
func state(_d: Dictionary) -> void: if not _dark: var t: float = w.st.time - _behind; if t > _now or t < _now - 0.5: _now = t
func hello(d: Dictionary) -> void:
	if d.has("m"): _take(d.m); if d.has("way"): crowd.trail(d.way)
	while _look(): pass
func on(m: String, d: Variant) -> bool:
	match m:
		"multi": _take(d)
		"bring": crowd.bring(d[1], d[2])
		_: return false
	return true
func _take(d: Array) -> void:
	var clock: float = d[5] - d[8]; _now = clock if d[9] and not _dark else maxf(_now, clock); _behind = d[8]; _dark = d[9]; crowd.dark(_dark)
	if d[0] != _count or d[1] != shrines: _count = d[0]; shrines = d[1].duplicate(); _seen = -1; _gather(); _look_at(d[1])
	lead = d[2]; crowd.follow(lead, d[3]); alarm = d[6]; crowd.alarm(alarm); _ate = {}; for bid in d[7]: _ate[bid] = INF
func _gather() -> void: var n := int(Settings.DEFS.pilgrims[4][clampi(Settings.v.pilgrims, 0, 3)]); if n != _seen: _seen = n; crowd.gather(_count, n, shrines)

# ---------------------------------------------------------------- what stands in their way
## Round all of these, and round the others no more. Where nobody was before at once, or they would set out as if nothing stood there.
func _look_at(l: PackedVector2Array) -> void:
	_todo.clear(); for p in l: var t := Factory.tile(Vector3(p.x, 0, p.y)); if not t in _todo: _todo.append(t)
	for t in _solid.keys(): if not t in _todo: _solid.erase(t); _paths.erase(t)
	var fresh := _todo.filter(func(t): return not _solid.has(t)); for t: Vector2i in fresh: _todo.erase(t); _round(t)
	_new = true; if fresh: _tell()
## Something came, turned or goes. When they look, it has.
func _changed(b: Factory.B, _there: bool) -> void:
	for t: Vector2i in _solid: if b.pos.x <= t.x + ROUND and b.pos.y <= t.y + ROUND and b.pos.x + b.def.size > t.x - ROUND and b.pos.y + b.def.size > t.y - ROUND and not t in _todo: _todo.append(t)
func _hull() -> PackedInt32Array:
	if not _called.is_finite(): return PackedInt32Array()
	var g: Rect2i = w.feature("flood").ship.ground(); var n := mini(g.size.x, g.size.y); var l := PackedInt32Array(); var way := Vector2i(1, 0) if g.size.x > n else Vector2i(0, 1)
	for i in [0, n, maxi(g.size.x, g.size.y) - n]: var o: Vector2i = g.position + way * i; l.append_array([o.x, o.y, n])
	return l
## The next shrine, and once all have had their turn the crowd hears of it. False: nothing has changed since.
func _look() -> bool:
	if _todo: _round(_todo.pop_back())
	elif not _new: return false
	if _todo.is_empty() and _new: _new = false; _tell()
	return true
func _round(mid: Vector2i) -> void:
	var standing := PackedInt32Array(); var by := PackedInt32Array(); var had := {}
	for y in range(mid.y - ROUND, mid.y + ROUND + 1): for x in range(mid.x - ROUND, mid.x + ROUND + 1):
		var t := Vector2i(x, y); var b: Factory.B = w.fac.at(t)
		if b:
			if not had.has(b.id): had[b.id] = true; (by if Factory.low(b) else standing).append_array([b.pos.x, b.pos.y, b.def.size])
		elif not is_nan(w.fac.level_at(t)): standing.append_array([x, y, 1])   # the floor of a room
	if standing != _solid.get(mid) or by != _paths.get(mid): _solid[mid] = standing; _paths[mid] = by; _new = true
func _tell() -> void: crowd.solid(_flat(_solid) + _hull()); crowd.paths(_flat(_paths) + _race)
static func _flat(d: Dictionary) -> PackedInt32Array:
	var l := PackedInt32Array(); for q: PackedInt32Array in d.values(): l.append_array(q)
	return l
## Nobody of them stands on the way of a race, nor where somebody hides or harvesters drive into each other.
func _make_room() -> void:
	var g: Dictionary = w.feature("games").now; var now: String = g.id if g.get("phase", "") in ["set", "run"] else ""; if now == _game: return
	_game = now; _race = PackedInt32Array(); _new = true
	if now in ["hide", "derby"]: crowd.clear(g.spot, float(Data.GAMES.hide.area if now == "hide" else Data.GAMES.derby.from) + 3.0)
	else: crowd.clear(Vector2.ZERO, 0.0)
	if now == "race":
		var l := Games.gates(w.terrain); var n := l.size(); for i in n: var a := l[i]; var b := l[(i + 1) % n]; var k := ceili(a.distance_to(b) / 4.0); for j in k: var t := (a.lerp(b, float(j) / k) * 0.5).floor(); _race.append_array([int(t.x) - BESIDE, int(t.y) - BESIDE, BESIDE * 2 + 1])

# ---------------------------------------------------------------- what they see somebody do
## Which of their movements that is. high: metres over whatever is below. only: the sign they make, see `Data.GESTURES`. The numbers are those of crowd.rs.
static func act_of(anim: int, spd: float, high: float, only := 0) -> int:
	var pose := anim & 31; var tool := anim >> 5
	if pose == Figures.IDLE and only >= Figures.WAVE and spd <= 0.3 and high < 0.25: return 3 if only == Figures.REST else 12 + only - Figures.WAVE   # who walks does not copy
	match pose:
		Figures.KNEEL: return 5
		Figures.FLOAT: return 6
		Figures.FALL: return 7
		Figures.SMITE: return 9
		Figures.HANG: return 9   # hands up, and they come along underneath
		Figures.VAULT: return 7
		Figures.SLIDE, Figures.WALL_L, Figures.WALL_R: return 2 if spd > 3.4 else 1 if spd > 0.3 else 0   # they keep to the ground, and to their feet
		Figures.BLOCK: if tool == Figures.JAWBONE: return 9
	if pose > Figures.POUND: return 0
	if high >= 0.25: return 7
	if pose == Figures.SNEAK: return 8
	return 2 if spd > 3.4 else 1 if spd > 0.3 else 0
func _afoot(p: Dictionary) -> bool: return p.has("at") and not p.vehicle and not p.worm and not p.on

func step(dt: float) -> void:
	_t += dt; if not _dark: _now += dt
	if _seen != -1: _gather()
	if w.fac.water != _wet or _called != w.feature("flood").calls(): _wet = w.fac.water; _rains()
	_make_room(); _look(); if crowd.count() + crowd.leaving() == 0:
		for m in _mms: m.visible = false
		_glow(dt, []); return
	var c: float = w.sky.clock; crowd.sing(c >= M.sing.x and c < M.sing.y and w.sky.storm < 0.15 and w.omen < 0.5 and not alarm and not _dark and _wet == -INF)
	var all := PackedVector3Array(); var me: Dictionary = w.me(); if me and _afoot(me): all.append(me.at)
	for who: int in w.ents.people: if who != w.my_id and _afoot(w.ents.people[who]): all.append(w.ents.people[who].at)
	var at := Vector3.INF; var yaw := 0.0; var act := 0; var p: Dictionary = w.ents.people.get(lead, {})
	if p and _afoot(p): at = p.at; yaw = p.yaw; act = act_of(p.anim, p.spd, at.y - float(w.player.ground.surface(at)[0]), p.get("only", 0))
	@warning_ignore("incompatible_ternary")
	crowd.step(dt, _now, at, yaw, act, all); _show(); _glow(dt, crowd.choirs() if w.sky.dark > 0.02 else [])
## The water rises to them. When they leave hangs on when the rain began, by their clock, and so whoever joins sees them on their way as everybody does.
func _rains() -> void:
	var f: Feature = w.feature("flood"); if _called != f.calls(): _called = f.calls(); _new = true   # round the hull and not through it
	var l := PackedVector2Array(); for q in Data.FLOOD.rise: l.append(Vector2(q[0] / f.hurry, Data.flood_level(q[0], w.terrain.level)))
	crowd.flood(_wet, w.st.time - _behind - f.rained, l, _called)
func _show() -> void:
	var cam := get_viewport().get_camera_3d(); var lens := Figures.lens(cam); crowd.show(w.cam_pos(), -cam.global_basis.z if cam else Vector3.FORWARD, lens.x, NEAR * lens.y, Settings.v.shadow_dist)
	for i in _mms.size(): var m := _mms[i]; var n := crowd.used(i); m.visible = n > 0; m.multimesh.buffer = crowd.buffer(i); m.multimesh.visible_instance_count = n; m.custom_aabb = crowd.room(i)
	Mats.slot("pilgrim").set_shader_parameter("odd", crowd.odd())
## A light stands at each of the nearest groups that sing. It goes out before it stands elsewhere.
func _glow(dt: float, l: Array) -> void:
	var c := w.cam_pos(); var want := Array(l); want.sort_custom(func(a: Vector4, b: Vector4): return Vector3(a.x, a.y, a.z).distance_squared_to(c) < Vector3(b.x, b.y, b.z).distance_squared_to(c)); want.resize(mini(want.size(), LAMPS)); var free := []
	for q in _lamps:
		var i := want.find_custom(func(a: Vector4): return Vector3(a.x, q.position.y, a.z).distance_to(q.position) < 3.0); var to := 0.0
		if i >= 0: to = GLOW * minf(1.0, want[i].w / 6.0) * w.sky.dark; want.remove_at(i)
		elif q.light_energy < 0.01: free.append(q)
		q.light_energy = move_toward(q.light_energy, to, dt * 0.8); q.visible = q.light_energy > 0.005
	for q: OmniLight3D in free: if want: var a: Vector4 = want.pop_front(); q.position = Vector3(a.x, a.y + 1.3, a.z); q.visible = true
## Where one hears them sing and where they talk, and how loud: [[place, 0 to 1], [place, 0 to 1]]. INF: nowhere.
func heard_at() -> Array:
	var c := w.cam_pos(); var best := Vector3.INF; var many := 0.0
	for a in crowd.choirs(): var q := Vector3(a.x, a.y + 1.5, a.z); if q.distance_to(c) < Sfx.LOOPS.choir: many += a.w; if q.distance_to(c) < best.distance_to(c): best = q
	var near: Vector4 = crowd.around(c, Sfx.LOOPS.murmur); return [[best, minf(1.0, many / 20.0)], [Vector3(near.x, near.y + 1.4, near.z) if near.w > 0.0 else Vector3.INF, minf(1.0, near.w / 10.0)]]
## What rays meet instead of them, see RayTracing: the same boxes as for everybody on two legs, as low as whoever kneels, sits or lies.
func bodies(c: Vector3) -> Array:
	var r := []
	for i in crowd.count():
		var p := crowd.place(i); if p.distance_squared_to(c) > TRACED * TRACED: continue
		var x := crowd.stand(i); if x.basis.y.y < 0.5: continue   # gone where people play, see `NativeCrowd.clear`
		x = Transform3D(x.basis.x, Vector3.UP, x.basis.z, x.origin)
		match crowd.act_of(i):
			3: x = x.scaled_local(Vector3(1.2, 0.54, 1.5))
			5: x = x.scaled_local(Vector3(1.1, 0.76, 1.5))
			6: x = x * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.16, 0.85))
		r.append(x)
	return r

# ---------------------------------------------------------------- ten pots of manna
func aim(_o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if shrines.is_empty() or p.bound or p.on or not p.hands() or w.playing() or w.fac.water > -INF: return {}
	var b: Factory.B = null; for i in int(REACH / 0.25) + 1: var q := p.pos + Vector3.UP * 1.2 + dir * i * 0.25; b = w.fac.at(Factory.tile(q)); if b: break
	if b == null or b.type != "shrine" or b.id >= Guess.TEMP or _ate.get(b.id, -INF) > _t or b.hp < b.maxhp * 0.98 or not b.center() in shrines: return {}
	return {use = "feed", what = b.id, text = "Feed the pilgrims", cost = {canned = M.feed}}
func use(t: Dictionary) -> bool:
	if t.use != "feed": return false
	w.player.tools.gesture(Figures.USE); w.guess.act("feed", [t.what]); _ate[t.what] = _t + 3.0; return true   # until the host has said so

## One of each kind of movement, all with what they can have in their hands, and the light they sing by.
func warm(stand: Node3D) -> void:
	for j in MODELS.size():
		var m := _body(j, 48); m.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40)); m.multimesh.visible_instance_count = 48; stand.add_child(m)
		@warning_ignore("integer_division")
		for i in 48: m.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), Vector3(i % 24 * 0.3 - 3.4, i / 24 * 0.4 - 2.0 + j, 0))); m.multimesh.set_instance_color(i, Color(i % 12 / 12.0, 1.0, 0.75, 1.0)); m.multimesh.set_instance_custom_data(i, Color(i % 12 * 24, i % 12 * 24 + 1, 0.5, 0.0))
	var l: OmniLight3D = _lamps[0].duplicate(); l.light_energy = 0.02; l.visible = true; stand.add_child(l)
