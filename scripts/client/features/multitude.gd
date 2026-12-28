extends Feature
## The multitude as one sees and hears it. Where each of them is and what they do is reckoned here, by every machine for itself and alike, in native/src/crowd.rs, from
## the few words of scripts/sim/parts/multitude.gd: how many, where their shrines are, and whom they follow since when. Whoever that is they copy as you see them.

const M := Data.MULTITUDE
const ROOM := 240
const REACH := 4.0                  ## metres from which one feeds them
const ROUND := 10                   ## tiles round a shrine in which somebody may want to stand
const LAMPS := 4
const GLOW := 1.5                   ## how bright one of those is at night
const TRACED := 60.0                ## metres in which rays see them
const BESIDE := 3                   ## tiles, how wide the way of a race is kept free

var crowd := NativeCrowd.new()
var shrines := PackedVector2Array(); var lead := 0; var alarm := false
var _count := 0; var _seen := -1; var _now := 0.0; var _mm: MultiMeshInstance3D; var _drawn := PackedFloat32Array(); var _lamps: Array[OmniLight3D] = []
var _built := -1; var _todo := []; var _solid := {}; var _paths := {}; var _race := PackedInt32Array(); var _game := ""   ## what stands round the shrines, looked at one shrine a frame. _solid, _paths: which one -> [x, y, size]

func _ready() -> void:
	crowd.setup(w.terrain.nat, w.terrain.seed); crowd.water(w.terrain.level); _mm = Mats.multi(Mats.model("pilgrim")[0].mesh, ROOM, true, true); _mm.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 400, 2400)); _mm.visible = false; add_child(_mm)
	for i in LAMPS: var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.76, 0.46); l.omni_range = 7.0; l.omni_attenuation = 1.2; l.light_specular = 0.2; l.light_energy = 0.0; l.visible = false; add_child(l); _lamps.append(l)

# ---------------------------------------------------------------- what the host says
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
	_now = maxf(_now, d[5]); if d[0] != _count or d[1] != shrines: _count = d[0]; shrines = d[1].duplicate(); _seen = -1; _built = -1; _gather()
	lead = d[2]; crowd.follow(lead, d[3]); alarm = d[6]; crowd.alarm(alarm)
func _gather() -> void: var n := int(Settings.DEFS.pilgrims[4][clampi(Settings.v.pilgrims, 0, 3)]); if n != _seen: _seen = n; crowd.gather(_count, n, shrines)

# ---------------------------------------------------------------- what stands in their way
## The next shrine, and once all have had their turn the crowd hears of it. False: nothing has changed since.
func _look() -> bool:
	if _todo.is_empty():
		if _built == w.builds.changes: return false
		_built = w.builds.changes; _solid = {}; _paths = {}; for p in shrines: var t := Factory.tile(Vector3(p.x, 0, p.y)); if not t in _todo: _todo.append(t)
	if not _todo.is_empty():
		var mid: Vector2i = _todo.pop_back()
		for y in range(mid.y - ROUND, mid.y + ROUND + 1): for x in range(mid.x - ROUND, mid.x + ROUND + 1):
			var t := Vector2i(x, y); var b: Factory.B = w.fac.at(t)
			if b: (_paths if Factory.low(b) else _solid)[b.id] = [b.pos.x, b.pos.y, b.def.size]
			elif not is_nan(w.fac.level_at(t)): _solid[t] = [x, y, 1]   # the floor of a room
		if not _todo.is_empty(): return true
	crowd.solid(_flat(_solid)); crowd.paths(_flat(_paths) + _race); return true
static func _flat(d: Dictionary) -> PackedInt32Array:
	var l := PackedInt32Array(); for q: Array in d.values(): l.append_array(PackedInt32Array(q))
	return l
## Nobody of them stands on the way of a race, nor where somebody hides or harvesters drive into each other.
func _make_room() -> void:
	var g: Dictionary = w.feature("games").now; var now: String = g.id if g.get("phase", "") in ["set", "run"] else ""; if now == _game: return
	_game = now; _race = PackedInt32Array(); _built = -1
	if now in ["hide", "derby"]: crowd.clear(g.spot, float(Data.GAMES.hide.area if now == "hide" else Data.GAMES.derby.from) + 3.0)
	else: crowd.clear(Vector2.ZERO, 0.0)
	if now == "race":
		var l := Games.gates(w.terrain); var n := l.size(); for i in n: var a := l[i]; var b := l[(i + 1) % n]; var k := ceili(a.distance_to(b) / 4.0); for j in k: var t := (a.lerp(b, float(j) / k) * 0.5).floor(); _race.append_array([int(t.x) - BESIDE, int(t.y) - BESIDE, BESIDE * 2 + 1])

# ---------------------------------------------------------------- what they see somebody do
## Which of their movements that is. high: metres over whatever is below. The numbers are those of crowd.rs.
static func act_of(anim: int, spd: float, high: float) -> int:
	var pose := anim & 31; var tool := anim >> 5
	match pose:
		Figures.KNEEL: return 5
		Figures.FLOAT: return 6
		Figures.FALL: return 7
		Figures.SMITE: return 9
		Figures.BLOCK: if tool == Figures.JAWBONE: return 9
	if pose > Figures.POUND: return 0
	if high >= 0.25: return 7
	if pose == Figures.SNEAK: return 8
	return 2 if spd > 3.4 else 1 if spd > 0.3 else 0
func _afoot(p: Dictionary) -> bool: return p.has("at") and not p.vehicle and not p.worm and not p.on

func step(dt: float) -> void:
	_now += dt; if _seen != -1: _gather()
	_make_room(); _look(); var n := crowd.count(); _mm.visible = n > 0; if n == 0: _glow(dt, []); return
	var c: float = w.sky.clock; crowd.sing(c >= M.sing.x and c < M.sing.y and w.sky.storm < 0.15 and not alarm)
	var all := PackedVector3Array(); var me: Dictionary = w.me(); if me and _afoot(me): all.append(me.at)
	for id: int in w.ents.people: if id != w.my_id and _afoot(w.ents.people[id]): all.append(w.ents.people[id].at)
	var at := Vector3.INF; var yaw := 0.0; var act := 0; var p: Dictionary = w.ents.people.get(lead, {})
	if p and _afoot(p): at = p.at; yaw = p.yaw; act = act_of(p.anim, p.spd, at.y - float(w.player.surface(at)[0]))
	crowd.step(dt, _now, at, yaw, act, all); _drawn = crowd.picture(ROOM); _mm.multimesh.buffer = _drawn; _mm.multimesh.visible_instance_count = n; _glow(dt, crowd.choirs() if w.sky.dark > 0.02 else [])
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
	var r := []; if not _mm.visible: return r
	for i in crowd.count():
		var p := crowd.place(i); if p.distance_squared_to(c) > TRACED * TRACED: continue
		var k := i * 20; if _drawn[k + 5] < 0.5: continue   # gone where people play, see `NativeCrowd.clear`
		var x := Transform3D(Vector3(_drawn[k], 0, _drawn[k + 8]), Vector3.UP, Vector3(_drawn[k + 2], 0, _drawn[k + 10]), Vector3(_drawn[k + 3], _drawn[k + 7], _drawn[k + 11]))
		match crowd.act_of(i):
			3: x = x.scaled_local(Vector3(1.2, 0.54, 1.5))
			5: x = x.scaled_local(Vector3(1.1, 0.76, 1.5))
			6: x = x * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.16, 0.85))
		r.append(x)
	return r

# ---------------------------------------------------------------- ten pots of manna
func aim(_o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if shrines.is_empty() or p.bound or p.on or not p.hands() or w.playing(): return {}
	var b: Factory.B = null; for i in int(REACH / 0.25) + 1: var q := p.pos + Vector3.UP * 1.2 + dir * i * 0.25; b = w.fac.at(Factory.tile(q)); if b: break
	if b == null or b.type != "shrine" or b.id >= Guess.TEMP or b.hp < b.maxhp * 0.98 or not b.center() in shrines: return {}
	return {use = "feed", what = b.id, text = "Feed the pilgrims", cost = {canned = M.feed}}
func use(t: Dictionary) -> bool:
	if t.use != "feed": return false
	w.player.gesture(Figures.USE); w.guess.act("feed", [t.what]); return true

## One of each kind of movement, all with what they can have in their hands, and the light they sing by.
func warm(stand: Node3D) -> void:
	var m := Mats.multi(_mm.multimesh.mesh, ROOM, true, true); m.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40)); m.multimesh.visible_instance_count = ROOM; stand.add_child(m)
	for i in ROOM: m.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), Vector3(i % 24 * 0.3 - 3.4, i / 24 * 0.4 - 2.0, 0))); m.multimesh.set_instance_color(i, Color(i % 12 / 12.0, 1.0, 0.75, 1.0)); m.multimesh.set_instance_custom_data(i, Color(i % 12 * 24, i % 12 * 24 + 1, 0.5, 0.0))
	var l: OmniLight3D = _lamps[0].duplicate(); l.light_energy = 0.02; l.visible = true; stand.add_child(l)
