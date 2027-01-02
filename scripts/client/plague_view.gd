class_name PlagueView extends Node3D
## What the four plagues look and sound like: frogs that hop, a cloud of locusts, darkness with lampstands in it, a river of blood. It draws
## what features/plagues.gd knows and decides nothing. `step` is called once for every picture of the world that is drawn, see Between.

const D := Data.PLAGUE
const HUE := {frogs = Color("9ccb7c"), locusts = Color("cf9a40"), blood = Color("e67480"), darkness = Color("2c1d3d")}   ## what the sky turns to
const COMING := 0.80; const HERE := 0.40                       ## how much of it: at the end of an omen, and while it lasts
const FALLS := 3.0; const REDDENS := 4.0; const HEALS := 5.0   ## seconds until it is dark, the river red, the water round a spring clear
const CLEAR := 14.0                                            ## metres of that water
const WINGS := [Color("b98a2e"), Color("7d6a3a"), Color("f0d9a4")]   ## body, legs and face, wings: the surfaces of the model
const EATS := {turbine = Vector2(0.26, 4.6), solar = Vector2(0.45, 1.3), windtrap = Vector2(1.3, 3.2), field = Vector2(2.2, 1.0), vineyard = Vector2(2.0, 1.7)}   ## how far from its middle and how high a flower is sat on
const HOP := 0.5; const ARC := 0.9; const TWOS := 12.0         ## seconds and metres of a hop, pictures in a second of it
const HELD := 0.60; const WORN := 0.72                         ## how big a frog is on somebody's arms and on a head: at full size nobody would see past it
const MANY := 48; const LAMPS := 8; const FIRES := 64
const FLUNG := 9; const PACKS := 18; const BOUGHS := PACKS + 3 * 8   ## places of the bitter wood: three boughs in each spring, three on their way to each, then three on every back
const STIR := 0.55                                             ## seconds the swarm rises for after a blow at it
const LAMP := 14.0; const FLAME := 1.55                        ## metres the light of a lampstand reaches, and the height of its flames
var w: World; var f: Feature
## Places in a MultiMesh. What has one keeps it as long as it is drawn: with another's its motion would be that of a leap from there, and the pictures in
## between are made from motion. Whatever comes or goes does so where it is, one picture long too small to be seen.
class Places:
	var mm: MultiMesh; var _top := 0; var _at := {}; var _now := {}; var _of := {}   ## place -> where it was drawn last, and this time. Who -> their place
	var _rest := {}   ## place -> where it stays until `rise`, without being put there each time
	func _init(m: MultiMesh) -> void: mm = m
	func put(n: int, x: Transform3D) -> void:
		if n >= mm.instance_count: return
		_now[n] = x.origin; mm.set_instance_transform(n, x if _at.has(n) else _nil(x.origin))
	func rest(n: int, x: Transform3D) -> void: put(n, x); _now.erase(n); _at.erase(n); _rest[n] = x.origin
	func rise(n: int) -> void: if _rest.has(n): _at[n] = _rest[n]; _rest.erase(n)
	static func _nil(o: Vector3) -> Transform3D: return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), o)
	func close() -> void:
		for n: int in _at: if not _now.has(n): mm.set_instance_transform(n, _nil(_at[n]))
		var was := _at; _at = _now; _now = was; _now.clear(); var top := 0
		for l: Dictionary in [_at, _rest]: for n: int in l: top = maxi(top, n + 1)
		mm.visible_instance_count = maxi(top, _top); _top = top   # what is not visible never gets to the graphics card: they are seen to go first
	func drawn() -> int: return _at.size() + _rest.size()
	func has(n: int) -> bool: return _at.has(n)
	func still() -> bool: return _at.is_empty() and mm.visible_instance_count == _top   ## all that is left of them rests, and who went has been seen to go
	func idle() -> bool: return mm.visible_instance_count == 0
	## The place of whoever has none is the first free one. `all`: everybody who is there now.
	func of(who: Variant, all: Dictionary) -> int:
		if _of.has(who): return _of[who]
		for k: Variant in _of.keys(): if not all.has(k): _of.erase(k)
		var n := 0; while n in _of.values(): n += 1
		_of[who] = n; return n
var frogs := {}                                                ## number -> {t, from, key, yaw, seed, x, end, n}: t: seconds of its hop, below 0: it waits. x: where it was drawn. end: it leaves. n: its place
var _lively := {}; var _calm := []; var _turns := -1; var _breath := 0.0; var _next := 0   ## those that hop, are carried or leave, and the numbers of those that sit on a stream. Which state of `f.frogs` that is. Whose turn it is to breathe
var _frogs: MultiMeshInstance3D; var _swarm: MultiMeshInstance3D; var _coat: Array[ShaderMaterial] = []; var _fires: MultiMeshInstance3D; var _boughs: MultiMeshInstance3D; var _lamps := []
var _now := 0.0; var _croak := 2.0; var _pens := 0.0; var _worn := 1.0; var _look := 0.0; var _was := {}
var _amount := 0.0; var _hue := Color.BLACK; var _lift := 1.0; var _thick := 0.0; var _high := 0.0; var _way := Vector2.RIGHT; var _mid := Vector2.ZERO; var _sat := Vector2.INF; var _dice: Array[Color] = []
var _red := 0.0; var _heal := [0.0, 0.0, 0.0]; var _spots := []; var _done := {}; var _thrown := []   ## [from, seconds, spring]
var _seats: Places; var _flames: Places; var _halos: Places; var _wood: Places; var _stir := 0.0; var _kindled := {}   ## lampstand -> seconds since you lit it
var _lit := {}; var _warm := true; var _find := 0.0; var _drawn := 0; var _by := []; var _glow: MultiMeshInstance3D   ## round every lampstand in the darkness, as round a pilgrim

func _init(world: World, feature: Feature) -> void:
	w = world; f = feature; var box := AABB(Vector3(-1200, -80, -1200), Vector3(2400, 400, 2400))
	for q in [["frog", MANY], ["locust", 900], ["lampfire", FIRES], ["bitterwood", BOUGHS]]:
		var mm := Mats.multi(Mats.model(q[0])[0].mesh, q[1]); mm.custom_aabb = box; add_child(mm); mm.name = q[0]
	_frogs = get_node("frog"); _swarm = get_node("locust"); _fires = get_node("lampfire"); _boughs = get_node("bitterwood"); _swarm.visible = false; _fires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_locusts()
	var q := QuadMesh.new(); q.size = Vector2(4.0, 4.4); var m := ShaderMaterial.new(); m.shader = load("res://shaders/aura.gdshader"); q.material = m; _glow = Mats.multi(q, FIRES); _glow.custom_aabb = box; _glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_glow); _seats = Places.new(_frogs.multimesh); _flames = Places.new(_fires.multimesh); _halos = Places.new(_glow.multimesh); _wood = Places.new(_boughs.multimesh)
	for i in MANY: _frogs.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
	for i in FIRES: _fires.multimesh.set_instance_custom_data(i, Color(0, 1, 0, 0)); _glow.multimesh.set_instance_custom_data(i, Color(0, 0.37 * i, 0, 0))
	for i in LAMPS: var l := OmniLight3D.new(); l.visible = false; l.light_color = Color(1.0, 0.80, 0.56); l.omni_range = LAMP; l.omni_attenuation = 1.1; l.light_specular = 0.6; add_child(l); _lamps.append({l = l, at = Vector3.INF, k = 0.0, stay = false})
## The same mesh, painted by a shader that lets it fly.
func _locusts() -> void:
	var mesh: Mesh = _swarm.multimesh.mesh.duplicate(); _swarm.multimesh.mesh = mesh; _swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mesh.get_surface_count():
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/locusts.gdshader"); m.set_shader_parameter("tint", WINGS[i]); mesh.surface_set_material(i, m); _coat.append(m)
	var r := RandomNumberGenerator.new(); r.seed = 8; for i in 900: _dice.append(Color(r.randf(), r.randf(), r.randf(), r.randf())); _swarm.multimesh.set_instance_custom_data(i, _dice[i])
	_settle(Vector2(1e9, 1e9))
## Seats round the next middle: two of five on the stalks and leaves they came for, others in the grass, and those that never sit whirl round the flowers. Height above the ground, below zero in the grass.
func _settle(at: Vector2) -> void:
	_sat = at; var r := RandomNumberGenerator.new(); r.seed = 9; var wide: float = D.locusts.wide; var food := []
	for k: String in EATS: for b: Factory.B in w.fac.of(k): if b.center().distance_to(at) < wide: food.append([b.center() - at, EATS[k]])
	for i in 900:
		var a := r.randf() * TAU; var d := sqrt(r.randf()) * wide; var x := Vector3(cos(a) * d, -1.0, sin(a) * d)
		if food and i % 5 < 2: var q: Array = food[i % food.size()]; var e: Vector2 = q[1]; var on := r.randf(); x = Vector3(q[0].x + cos(a) * e.x, lerpf(0.4, e.y, on), q[0].y + sin(a) * e.x)
		elif food and _dice[i].a > 0.5: var q: Vector2 = food[i % food.size()][0]; x = Vector3(q.x + cos(a) * d * 0.25, -1.0, q.y + sin(a) * d * 0.25)
		_swarm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, x))
static func _thin() -> bool: return Settings.v.particles < 0.5
## Behind the loading cover: each once, as it will be drawn.
func warm(stand: Node3D) -> void:
	for x: MultiMeshInstance3D in [_frogs, _swarm, _fires, _boughs]: var m := Mats.multi(x.multimesh.mesh, 1); m.multimesh.visible_instance_count = 1; m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.02), Vector3.ZERO)); m.cast_shadow = x.cast_shadow; stand.add_child(m)
	var l: OmniLight3D = _lamps[0].l; l.light_energy = 0.01; l.visible = true; _wet(0.02); w.sky.tint(HUE.darkness, 0.02)
	for g: float in [0.02, 1.0]:
		w.sky.gloom = g
		for i in 3:
			if is_instance_valid(stand): l.position = stand.position
			await get_tree().process_frame; if w.director and not Probe.on: return   # a staged picture has its own
	w.sky.gloom = 0.0; w.sky.tint(HUE.darkness, 0.0); _wet(0.0)

## For staged pictures: as if it had been here for a while.
func settle() -> void:
	var k := _kind(); _hue = HUE[k]; _amount = 1.0 if k == "darkness" else HERE; w.sky.gloom = float(k == "darkness"); _red = float(k == "blood"); _wet(_red); _lift = 0.0; _thick = 1.0; if k == "blood": _heal = [0, 1, 2].map(func(i): return float(f.healed(i)))
	for i: int in _calm: _seats.rise(frogs[i].n)
	frogs.clear(); _lively.clear(); _calm.clear(); _turns = -1
func _kind() -> String: return f.seen.get("kind", "")
func step(dt: float) -> void:
	_now += dt; _tint(dt); _leap(dt); _fly(dt); _shine(dt); _blood(dt)
## An omen grows in the sky for a minute, and while the plague is here a part of it stays.
func _tint(dt: float) -> void:
	var k := _kind(); var on: bool = f.seen.get("on", false); var to := 0.0
	if k: if _amount < 0.01: _hue = HUE[k]
	if k and _hue == HUE[k]: to = (1.0 if k == "darkness" else HERE) if on else COMING * clampf(1.0 - f.left() / D.omen, 0.0, 1.0)
	_amount = move_toward(_amount, to, dt * (1.0 / FALLS if _hue == HUE.darkness else 0.15)); w.sky.tint(_hue, _amount); w.sky.gloom = move_toward(w.sky.gloom, float(k == "darkness" and on), dt / FALLS)

# ---------------------------------------------------------------- frogs
## Where one sits, in whatever size it has there. Null: it cannot be seen.
func _seat(i: int, q: Dictionary, me: Dictionary) -> Variant:
	if not q.by: return Transform3D(Basis(Vector3.UP, me.yaw), q.pos)
	var p: Dictionary = w.ents.people.get(q.by, {}); if p.is_empty() or p.fig < 0 or p.get("vehicle", 0) or not p.has("at"): return null
	if q.head:
		if q.by == w.my_id and w.player.view.inside(): return null
		var seated := Crowns.seat(w.figs, p.fig, w.figs.look_of(p.fig)); return Transform3D(seated.basis.orthonormalized() * Basis(Vector3.BACK, deg_to_rad(12.0)), seated * Vector3(0.0, 0.185, 0.0)).scaled_local(Vector3.ONE * WORN)
	var n := 0
	for j: int in f.frogs:
		if j == i: break
		if f.frogs[j].by == q.by and not f.frogs[j].head: n += 1
	var s := -1.0 if n % 2 else 1.0
	if q.by == w.my_id and w.player.view.inside():   # in a row below the middle of the picture, and they look back at you
		var cam: Transform3D = w.player.cam.global_transform; return Transform3D(cam.basis * Basis(Vector3.UP, PI - s * (0.50 if n < 2 else 0.25)), cam * Vector3(s * (0.34 if n < 2 else 0.12) , -0.60 if n < 2 else -0.52, -1.05 if n < 2 else -1.30)).scaled_local(Vector3.ONE * HELD)
	var x: Transform3D = w.figs.nat.shown(p.fig, 9 if s > 0.0 else 5); var along := 0.98 if n < 2 else 0.30
	var b := Basis(Vector3.UP, p.yaw + s * (0.30 if n < 2 else -0.25))
	return Transform3D(b, x * Vector3(0.0, -0.345 * along, -0.045 * along) + Vector3.UP * 0.045).scaled_local(Vector3.ONE * HELD)
## Forty may hop, but most only sit there: only what moves is worked out with every picture. The others breathe, a few at a time, each twelve times a second.
func _leap(dt: float) -> void:
	if _turns != f.turns: _turns = f.turns; _changed()
	if _lively: _hop(dt)
	elif not _seats.still(): _seats.close()
	_breath = minf(_breath + dt * TWOS * _calm.size(), _calm.size())
	while _breath >= 1.0: _breath -= 1.0; _next = (_next + 1) % _calm.size(); var me: Dictionary = frogs[_calm[_next]]; _seats.mm.set_instance_transform(me.n, _breathes(me, me.x))
	_croak -= dt; if _croak <= 0.0 and frogs: var near := _heard(); if near: _croak = randf_range(3.0, 6.0); Sfx.play("croak", frogs[near.pick_random()].x.origin, 0.8)
	_worn -= dt; if _worn <= 0.0: _worn = 4.0; for i: int in _heard(): if f.frogs[i].head: Sfx.play("croak", frogs[i].x.origin, 0.6, 1.12)
func _heard() -> Array: var c := w.cam_pos(); return frogs.keys().filter(func(i): var me: Dictionary = frogs[i]; return not me.end and me.t >= 0.0 and me.x.origin.distance_squared_to(c) < 1600.0)
func _breathes(me: Dictionary, x: Transform3D) -> Transform3D: var b := 0.5 + 0.5 * sin(_now * (2.6 + 1.4 * me.seed) + me.seed * 40.0); return x.scaled_local(Vector3(1.0 + 0.02 * b, 1.0 + 0.04 * b, 1.0))
## The feature knows of others than before, or has them elsewhere.
func _changed() -> void:
	var new: bool = frogs.is_empty() and f.frogs.size() > 4 and f.left() > D.frogs.last - 3.0
	for i: int in f.frogs:
		var q: Dictionary = f.frogs[i]; var key := [q.at, q.by, q.head]; var me: Dictionary = frogs.get(i, {})
		if me.is_empty():
			var a := fposmod(i * 2.399, TAU); me = {t = HOP, from = q.pos, key = key, yaw = a, seed = fposmod(i * 0.618, 1.0), x = Transform3D(Basis.IDENTITY, q.pos), end = false, n = 0}; frogs[i] = me; _lively[i] = me
			if new: me.from = q.pos + Vector3(cos(a), -0.25, sin(a)) * 2.0; me.t = -1.6 * me.seed; me.x.origin = me.from   # they come up out of the grass, one here, one there
			me.n = _seats.of(i, frogs)
		elif me.end or me.key != key:
			_wake(i); me.key = key; me.from = me.x.origin; me.t = 0.0; me.end = false; var d: Vector3 = q.pos - me.from; if q.at and Vector2(d.x, d.z).length() > 0.2: me.yaw = atan2(-d.x, -d.z)
	for i: int in frogs: if not f.frogs.has(i) and not frogs[i].end: _wake(i); _away(frogs[i])
func _wake(i: int) -> void: if not _lively.has(i): _lively[i] = frogs[i]; _calm.erase(i); _seats.rise(frogs[i].n)
func _hop(dt: float) -> void:
	for i: int in _lively.keys():
		var me: Dictionary = _lively[i]; if me.end and me.t >= HOP: frogs.erase(i); _lively.erase(i); continue
		me.t += dt; if me.t < 0.0: continue
		var to: Variant = Transform3D(Basis(Vector3.UP, me.yaw), me.to) if me.end else _seat(i, f.frogs[i], me); if to == null: me.t = HOP; me.x.origin = f.frogs[i].pos; continue
		var x: Transform3D = to; var k := clampf(floorf(me.t * TWOS) / TWOS / HOP, 0.0, 1.0)
		if me.t < HOP:   # long in the air, flat where it lands
			var up := 4.0 * k * (1.0 - k); x.origin = (me.from as Vector3).lerp(x.origin, k) + Vector3.UP * ARC * up; x.basis = x.basis * Basis(Vector3.RIGHT, (0.5 - k) * 1.1 * float(k > 0.0)) * Basis.from_scale(Vector3(1.0 - 0.10 * up, 1.0 - 0.08 * up, 1.0 + 0.28 * up))
			if me.end: x.basis = x.basis.scaled(Vector3.ONE * minf(1.0, (1.0 - k) * 2.5 + 0.02))
		elif not me.end and not f.frogs[i].by and _seats.has(me.n): me.x = x; _seats.rest(me.n, _breathes(me, x)); _calm.append(i); _lively.erase(i); continue
		else: x = _breathes(me, x)
		me.x = x; _seats.put(me.n, x)
	_seats.close()
## It is gone for good: a last great leap, away from whoever stands there, into the water if there is any.
func _away(me: Dictionary) -> void:
	var o: Vector3 = me.x.origin; var d := Vector3(cos(me.yaw), 0.0, sin(me.yaw)); var best := 5.0
	for p: Dictionary in w.ents.people.values(): if p.has("at") and p.at.distance_to(o) < best: best = p.at.distance_to(o); d = Basis(Vector3.UP, p.yaw + (me.seed - 0.5)) * Vector3.FORWARD if best < 1.4 else (o - p.at)
	d.y = 0.0; d = d.normalized() * 2.6; me.end = true; me.from = o; me.t = 0.0; me.yaw = atan2(-d.x, -d.z); me.to = o + d; me.to.y = maxf(w.terrain.height(me.to.x, me.to.z), w.terrain.level) - 0.15
	if w.terrain.wet(me.to.x, me.to.z): var at: Vector3 = me.to + Vector3.UP * 0.15; get_tree().create_timer(HOP * 0.9).timeout.connect(func(): w.fx.burst("spray", at); Sfx.play("splash", at, 0.5))

# ---------------------------------------------------------------- locusts
## All of them move in the shader. Here is only where their middle is, and whether they fly.
func _fly(dt: float) -> void:
	var at: Vector2 = f.swarm(); var here := at.is_finite(); _thick = move_toward(_thick, float(here), dt / 2.5); _swarm.visible = _thick > 0.0; if not _swarm.visible: _lift = 1.0; return
	if here:
		var left: float = at.distance_to(f.cloud.to) / D.locusts.speed; _stir = maxf(0.0, _stir - dt); _lift = move_toward(_lift, float(left > 1.2 or _stir > 0.0), dt / (1.4 if left > 1.2 or _stir > 0.0 else 2.4)); var h := w.terrain.height(at.x, at.y); _high = h if not is_finite(_high) or _was.is_empty() else lerpf(_high, h, 1.0 - exp(-dt)); _was = {at = at}
		if left > 0.0: _way = at.direction_to(f.cloud.to)
		if _sat != f.cloud.to and (_lift > 0.95 or left < 1.0): _settle(f.cloud.to)
		_mid = at
	else: _was = {}; _lift = move_toward(_lift, 1.0, dt / 1.4); _mid += _way * dt * 14.0   # they leave: up and off
	_swarm.multimesh.visible_instance_count = 300 if _thin() else 900
	_swarm.position = Vector3(_mid.x, 0.0, _mid.y)   # by the node and not by a uniform, or the pictures in between would not know that they move
	for m in _coat: m.set_shader_parameter("lift", _lift); m.set_shader_parameter("thick", _thick); m.set_shader_parameter("high", _high); m.set_shader_parameter("yaw", atan2(-_way.x, -_way.y)); m.set_shader_parameter("off", _sat - _mid); m.set_shader_parameter("tall_t", w.garden.tall)
	_look -= dt; if here and _lift < 0.3 and _look <= 0.0: _look = 0.35; var r := randf() * TAU; var q := at + Vector2(cos(r), sin(r)) * sqrt(randf()) * D.locusts.wide; w.fx.burst("nibble", w.terrain.at(q) + Vector3.UP * randf_range(0.8, 3.0))

## A blade among them: those it meets fly up, and the others rise a little and sink again.
func stir(at: Vector3) -> void: _stir = STIR; w.fx.burst("nibble", at + Vector3.UP * 1.1); Sfx.play("whirr", at)

# ---------------------------------------------------------------- lampstands and darkness
## They burn while there is power, by day too, and then nothing about them changes: they are drawn anew only while something does. _drawn: how often since then.
## Light falls from the nearest, at night and in the darkness.
func _shine(dt: float) -> void:
	var c := w.cam_pos(); var p := w.player; var o := p.pos; var best := INF; _find -= dt
	if _find <= 0.0:
		_find = 0.25; var now := _burning(o); if now.size() != _lit.size() or not now.has_all(_lit.keys()): _drawn = 0
		_lit = now; _by = _lit.keys().filter(func(i): return i > 0).slice(0, LAMPS).map(func(i): return _lit[i].origin)   # on the deck the village has lights of its own
	if w.sky.gloom > 0.0 or _kindled: _drawn = 0
	var deck: Dictionary = w.feature("village").lamps(); for id: int in deck: if _lit.has(id) and _lit[id] != deck[id]: _lit[id] = deck[id]; _drawn = 0   # they ride along
	_murk(); if _lit.is_empty() and w.sky.gloom == 0.0 and not _warm: _glow.visible = false; if not _flames.idle(): _flames.close(); _halos.close()
	if _lit.is_empty() and w.sky.gloom == 0.0 and not _warm: return   # most of the time
	_drawn += 1; var due := _drawn <= 3
	if due: for id: int in _lit:   # in the darkness they do not shrink with the distance as all else does: points of light that show the way home
		var at: Transform3D = _lit[id]; var d := at.origin.distance_to(c); best = minf(best, at.origin.distance_to(o)); var k := lerpf(1.0, maxf(1.0, d / 26.0), w.sky.gloom); var n := _flames.of(id, _lit)
		if _kindled.has(id): _kindled[id] += dt; var up := smoothstep(0.0, 0.5, _kindled[id]); k *= 0.15 + 0.85 * up + 0.35 * sin(up * PI); if up >= 1.0: _kindled.erase(id)
		_flames.put(n, at * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.UP * FLAME * (1.0 - k))); _halos.put(n, Transform3D(Basis.IDENTITY, at.origin + Vector3.UP * (FLAME - 0.65)))
	if due: _flames.close(); _halos.close(); _glow.visible = w.sky.gloom > 0.0; (_glow.multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("strength", 1.3 * w.sky.gloom); w.sky.sight = _sees(best) + _behind(c)
	var dark: float = maxf(w.sky.dark, w.sky.gloom)
	if dark <= 0.02 and not _lamps.any(func(q): return q.k > 0.0): _warm = not _lit.is_empty(); return   # by day
	var near := _by if dark > 0.02 else []
	for q: Dictionary in _lamps: q.stay = q.at in near
	for at: Vector3 in near:
		if _lamps.any(func(q): return q.stay and q.at == at): continue
		for q: Dictionary in _lamps: if not q.stay and q.k <= 0.0: q.at = at; q.stay = true; q.l.position = at + Vector3.UP * (FLAME + 0.45); break
	_warm = not _lit.is_empty(); for q: Dictionary in _lamps: _warm = _warm or q.k > 0.0; q.k = move_toward(q.k, float(q.stay), dt * 2.5); q.l.visible = q.k > 0.0 and dark > 0.02; q.l.light_energy = lerpf(1.1, 3.2, w.sky.gloom) * dark * q.k * (1.0 + 0.05 * sin(_now * 9.0 + q.at.x) * sin(_now * 5.3 + q.at.z)) if q.l.visible else 0.0

## Metres one sees, with the nearest light so far away.
static func _sees(best: float) -> float: return lerpf(D.darkness.sight, D.darkness.light, smoothstep(LAMP + 1.5, LAMP - 1.5, best))
## Sight begins at the person. The way there from a camera that stands behind them, or behind what they drive, comes on top of it,
## and with a giant the way from its middle to its bow.
func _behind(c: Vector3) -> float:
	var p := w.player; if p.view.inside() or p.cab.on: return 0.0
	var sub: String = w.ents.view.get(p.vehicle, {}).get("sub", ""); return c.distance_to(p.pos + Vector3.UP * 1.6) + (Data.GIANTS[sub].half.y if Data.GIANTS.has(sub) else 0.0)
## You have lit one: it shows with the next picture.
func kindle(id: int) -> void: _find = 0.0; _kindled[id] = 0.0; var at: Vector3 = f.stand_at(id) + Vector3.UP * FLAME; if at.is_finite(): w.fx.sparks(at, 8); Sfx.play("kindle", at)

## Those that burn, by their number, the nearest first, as many as there are flames for.
func _burning(c: Vector3) -> Dictionary:
	var l := []; for b: Factory.B in w.fac.of("lamp"): if w.fed(b) > 0.3 and b.data.has("xf") and not w.builds.young.has(b.id) and f.burns(b.id): l.append([b.data.xf.origin.distance_squared_to(c), b.data.xf, b.id])
	var up: Dictionary = w.feature("village").lamps(); for i: int in up: if f.burns(i): l.append([up[i].origin.distance_squared_to(c), up[i], i])
	l.sort_custom(func(x, y): return x[0] < y[0]); var r := {}; for x in l.slice(0, FIRES): r[x[2]] = x[1]
	return r
## Drawn outlines go under in it, and in the haze of a lake, like the things they are drawn round.
func _murk() -> void:
	var x: float = w.sky.env.fog_density * maxf(w.sky.gloom, w.sky.sunk) * float(w.sky.env.fog_enabled); if x != _pens: _pens = x; w.ink.set_shader_parameter("murk", x)

# ---------------------------------------------------------------- blood
func _wet(x: float) -> void: for m: ShaderMaterial in [w.garden.wet_material, w.fx.dust_for.water]: m.set_shader_parameter("blood", x); m.set_shader_parameter("level", w.terrain.level)
## How red the water is there, 0 to 1: as river.gdshader has it, without the clouds.
func red_at(p: Vector2) -> float:
	var r := smoothstep(0.0, 1.0, _red); if r > 0.0: for i in mini(3, _spots.size()): if _heal[i] > 0.0: r *= smoothstep(-1.5, 1.5, p.distance_to(Vector2(_spots[i][0], _spots[i][1])) - CLEAR * (1.0 - (1.0 - _heal[i]) * (1.0 - _heal[i])))
	return r
func _blood(dt: float) -> void:
	var on: bool = f.here("blood"); var was := _red; _red = move_toward(_red, float(on), dt / REDDENS); if was != _red: _wet(_red)
	if on: _spots = f.seen.springs
	if not on and _red <= 0.0 and _thrown.is_empty(): _spots = []; _heal = [0.0, 0.0, 0.0]; _done.clear(); if not _wood.idle(): _wood.close()
	if not on and _red <= 0.0 and _thrown.is_empty(): return
	var spots := PackedVector4Array()
	for i in mini(3, _spots.size()):
		if f.healed(i) if on else _heal[i] > 0.0: _heal[i] = minf(1.0, _heal[i] + dt / HEALS)
		var k: float = _heal[i]; spots.append(Vector4(_spots[i][0], _spots[i][1], CLEAR * (1.0 - (1.0 - k) * (1.0 - k)), 0.0))
		if k <= 0.0 or _thrown.any(func(q): return q[2] == i): continue
		for j in 3: _wood.put(i * 3 + j, _float(i, j))
	for i in mini(3, f.seen.springs.size() if on else 0):   # somebody else has cast it: it comes from whoever stands nearest
		if f.healed(i) == _done.has(i): continue
		if not f.healed(i): _done.erase(i); continue
		_done[i] = true; if _thrown.any(func(q): return q[2] == i) or f.left() < 1.0: continue
		var c := w.terrain.at(Vector2(_spots[i][0], _spots[i][1])); var from := Vector3.INF
		for p: Dictionary in w.ents.people.values(): if p.has("at") and p.at.distance_to(c) < minf(D.blood.reach + 4.0, from.distance_to(c) if from.is_finite() else INF): from = p.at + Vector3.UP * 1.2
		if from.is_finite(): cast(i, from)
	if not on: _done.clear()
	while spots.size() < 3: spots.append(Vector4.ZERO)
	if _red > 0.0: for m: ShaderMaterial in [w.garden.wet_material, w.fx.dust_for.water]: m.set_shader_parameter("healed", spots)
	for q: Array in _thrown.duplicate():
		q[1] += dt; var k := minf(q[1] / 0.75, 1.0); if k >= 1.0: _thrown.erase(q); var c := Vector3(_spots[q[2]][0], w.garden.level, _spots[q[2]][1]); w.fx.burst("splash", c); Sfx.play("splash", c)
		for j in 3: var to := _float(q[2], j); var x := to; x.origin = (q[0] as Vector3).lerp(to.origin, k) + Vector3.UP * 5.0 * k * (1.0 - k); x.basis = to.basis * Basis(Vector3.RIGHT, (1.0 - k) * (5.0 + j)); _wood.put(FLUNG + int(q[2]) * 3 + j, x)
	_packs(); _wood.close()
## Three boughs that turn slowly in the healed water.
func _float(i: int, j: int) -> Transform3D:
	var a := j * 2.1 + i + _now * 0.05; var b := sin(_now * 1.1 + j * 2.0 + i); var c: Array = _spots[i] if i < _spots.size() else [0.0, 0.0]
	return Transform3D(Basis(Vector3.UP, a * 1.7 + j) * Basis(Vector3.RIGHT, 0.06 * b), Vector3(c[0] + cos(a) * (0.8 + 0.5 * j), w.garden.level + 0.01 + 0.025 * b, c[1] + sin(a) * (0.8 + 0.5 * j)))
func cast(i: int, from: Vector3) -> void: _spots = f.seen.springs; _done[i] = true; _thrown.append([from, 0.0, i])
## What somebody has cut they carry across the back, so that the hands stay free. One bough for each ten of wood.
func _packs() -> void:
	if not f.here("blood"): return
	for id: int in w.ents.people:
		var p: Dictionary = w.ents.people[id]; var much: int = f.wood() if id == w.my_id else f.seen.get("wood", {}).get(id, 0); if much < D.blood.wood or p.fig < 0 or p.get("vehicle", 0) or id == w.my_id and w.player.view.inside(): continue
		var x: Transform3D = w.figs.nat.shown(p.fig, 1)
		@warning_ignore("integer_division")
		for j in mini(3, much / int(D.blood.wood)): _wood.put(PACKS + _wood.of(id, w.ents.people) * 3 + j, x * Transform3D(Basis(Vector3.BACK, 0.9 + 0.35 * j) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.85), Vector3(0.0, 0.22 + 0.03 * j, 0.25 + 0.05 * j)))
