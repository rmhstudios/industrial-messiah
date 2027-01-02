extends Feature
## The belly of a serpent, from inside and from outside. Your own machine says whether you got away from its jaws, and flies you when it
## coughs you up. The rules are in scripts/sim/parts/jonah.gd.
## Whoever is swallowed sits in a room that hangs under the ground below the serpent, so places stay right for sounds and marks, and nobody
## outside sees it. The room is closed, so nothing of the world is seen from it either: the sky's light is turned down while you are in there.

const J := Data.JONAH; const SHUT := 0.18; const OPEN := 0.5   ## seconds the picture takes to close and to open again
const PLACES := [0, 4, 6, 2, 7, 3, 5, 1]   ## which eighth of the round is taken next: whoever comes second sits across
var _jaws := []        ## what has closed on us and is not yet on screen: [serpent id, reach, when, where the serpent was]
var _full := {}        ## serpent id -> {yaw, tip, roll, lag: how the lamp hangs, hit: seconds since it was struck, way, k: how far it has swollen, run: seconds since it coughed, or -1, n: how many are in it}
var _where := {}       ## peer -> the serpent they are in
var _slime := {}       ## peer -> [seconds it still sticks to them, until the next drop]
var _room := Node3D.new(); var _lamp := OmniLight3D.new(); var _bulb: Node3D; var _rest := Transform3D.IDENTITY
var _lid := ColorRect.new(); var _shut := 0.0; var _then := Callable()   ## _then: what happens behind the closed lid
var _in := 0; var _from := Vector3.ZERO; var _sure := false; var _wait := 0.0   ## the serpent whose belly you see, where you stood before, has the host said so, seconds you have been in there
var _pound := 0.0; var _t := 0.0; var _kneel := 0.0; var _asked := false

func _ready() -> void:
	var n := Mats.node("belly"); _room.add_child(n); _bulb = n.get_node("lamp"); _rest = _bulb.transform; for m: MeshInstance3D in n.get_children(): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.light_color = Color(1.0, 0.74, 0.46); _lamp.omni_range = 6.0; _lamp.light_specular = 0.4; _lamp.shadow_enabled = false; _room.add_child(_lamp); _room.visible = false; add_child(_room)
	var l := CanvasLayer.new(); l.layer = 0; add_child(l); _lid.color = UI.BONE.darkened(0.6); _lid.set_anchors_preset(Control.PRESET_FULL_RECT); _lid.mouse_filter = Control.MOUSE_FILTER_IGNORE; _lid.visible = false; l.add_child(_lid)
func _exit_tree() -> void: Sfx.inner = 0.0; Sfx.still("belly")
func warm(stand: Node3D) -> void: var r := _room.duplicate(); r.visible = true; r.scale = Vector3.ONE * 0.05; stand.add_child(r)
func _me() -> bool: var p := w.player; return p.on > 0 and SimSeats.inner(p.seat)
## Somebody is in that one.
func full(worm: int) -> bool: return _full.has(worm) and _full[worm].n > 0

func on(m: String, d: Variant) -> bool:
	match m:
		"gulp": _jaws.append(d)   # as with every blow, see World.stood
		"swallowed":
			_open(d[1]); if d[0] == w.my_id: _sure = true
			else: var b: Transform3D = w.ents.worms.belly(d[1]); Sfx.play("gulp", b.origin)
		"writhe":
			if d[1] != w.my_id: _throw(d[0])   # your own you have seen already
		"coughed": _coughed(d[0], d[1], d[2])
		_: return false
	return true

# ---------------------------------------------------------------- in
## reach 0: out of a vehicle, there is no way to roll.
func _close(of: int, reach: float, at: Vector2, then: Array) -> void:
	var p := w.player; var e: Dictionary = w.ents.view.get(of, {}); if p.dead or w.playing() or p.below() or e.is_empty() or _me() or _then.is_valid(): return
	if reach > 0.0 and (then[2] or at.distance_to(then[1]) > reach + 1.0): return
	if p.vehicle or p.worm: Net.send("gulped", [of]); return   # the host takes you out of it first
	Sfx.play("gulp"); p.unbind(); p.act = 0; p.bound = true; p.guide = func(_dt: float) -> void: p.vel = Vector3.ZERO; p.ground_speed = 0.0
	_then = _swallow.bind(of)
func _swallow(of: int) -> void:
	var p := w.player; if p.dead or w.playing() or p.vehicle or p.worm or not w.ents.view.has(of): p.unbind(); return
	var taken := w.ents.people.values().filter(func(o): return o.on == of).map(func(o): return o.seat); var place: int = J.seat; while place in taken: place += 1
	_sure = false; _from = p.pos; p.seating.climb("gulped", [of], of, place, p.pos); _enter(of)
## Behind the lid: the room, and you in it.
func _enter(of: int) -> void:
	var p := w.player; var h := _open(of); _in = of; _wait = 0.0; _pound = 0.0; p.within = true; p.view.own_blend = 1.0; p.camera.eye = Vector3.UP * 1.1; p.overview = false; p.manner = Figures.SIT; h.k = maxf(h.k, 0.01)
	var s := seat(of, p.seat); p.pos = s.origin; p.yaw = s.basis.get_euler().y; p.body_yaw = p.yaw; p.pitch = -0.05; _room.visible = true; w.sky.dim = 0.10; Sfx.inner = 1.0; w.hud.big("SWALLOWED", "The waters compassed me about, even to the soul.", UI.STAMP)
func _leave() -> void: _in = 0; w.player.within = false; _room.visible = false; w.sky.dim = 1.0; Sfx.inner = 0.0
func _open(worm: int) -> Dictionary:
	if not _full.has(worm): _full[worm] = {yaw = w.ents.worms.belly(worm).basis.get_euler().y, tip = 0.0, roll = 0.0, lag = Vector2.ZERO, hit = 9.0, way = 1.0, k = 0.0, run = -1.0, n = 0}
	return _full[worm]
## Where the room is: the middle of its floor.
func room(worm: int) -> Transform3D:
	var b: Transform3D = w.ents.worms.belly(worm); var h: Dictionary = _full.get(worm, {}); var turn := Basis(Vector3.UP, h.yaw) * Basis.from_euler(Vector3(h.tip, 0, h.roll)) if h else b.basis
	return Transform3D(turn, Vector3(b.origin.x, w.terrain.height(b.origin.x, b.origin.z) - J.deep, b.origin.z))
## The place of a seat from J.seat on: round the pool, looking inwards.
func seat(worm: int, n: int) -> Transform3D:
	var a: float = (PLACES[clampi(n - J.seat, 0, PLACES.size() - 1)] + 0.5) * TAU / PLACES.size(); return room(worm) * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * 1.35)

# ---------------------------------------------------------------- meanwhile
func busy() -> bool: return _me() or _then.is_valid() or full(w.player.worm)
func press() -> bool:
	if _then.is_valid(): return true
	if not _me(): return false
	if _pound <= 0.0: _pound = J.blow; Sfx.play("slap"); _throw(w.player.on); Net.send("writhe")
	return true
func guard(_down: bool) -> bool: return _me()
func hint() -> String:
	if _me(): return "{hit} strike"
	return w.hud.RIDING + "     {kneel} make it cough" if full(w.player.worm) else ""
## It was struck from inside: whoever is in there is thrown about, whoever stands beside it sees and feels it.
func _throw(worm: int) -> void:
	w.ents.worms.writhe(worm); if _full.has(worm): _full[worm].hit = 0.0; _full[worm].way = -_full[worm].way
	if worm == _in and _in: w.shake(0.22); Pad.buzz(0.6, 0.3, 0.16); return
	var at: Vector3 = w.ents.worms.belly(worm).origin; if not w.ents.worms.known(worm): return
	at.y = w.terrain.height(at.x, at.z); var side: Vector3 = w.ents.worms.belly(worm).basis.x * EntView.WR; for s: float in [-1.0, 1.0]: w.fx.burst("land", at + side * s)
	Sfx.play("land", at, 0.7); var far := w.cam_pos().distance_to(at); if far < 30.0: w.shake(0.15)
	w.rumble(0.3 * (1.0 - clampf(far / 60.0, 0.0, 1.0)))

# ---------------------------------------------------------------- and out
func _coughed(who: int, from: Vector3, v: Vector3) -> void:
	var worm: int = _where.get(who, 0); if _full.has(worm) and _full[worm].run < 0.0: _full[worm].run = 0.0; Sfx.play("cough", from)
	w.fx.burst("splash", from); w.fx.burst("splash", from + v * 0.05); _slime[who] = [J.slime, 0.0]; w.figs.soil(who, true); if who != w.my_id: return
	_then = Callable(); if _in: _leave(); _shut = 1.0
	w.player.flight.fling(v, from); w.player.yaw = atan2(-v.x, -v.z); w.player.pitch = -0.1; w.shake(0.4); Pad.buzz(1.0, 0.8, 0.3)

func step(dt: float) -> void:
	_t += dt; for j: Array in _jaws.duplicate(): var then: Variant = w.stood(j[2]); if then != null: _jaws.erase(j); if then: _close(j[0], j[1], j[3], then)
	if _in: _place()   # as everybody in it was drawn just now
	var p := w.player; var l := {}
	for who: int in w.ents.people:
		var a: Dictionary = w.ents.people[who]; if a.on > 0 and SimSeats.inner(a.seat): l.get_or_add(a.on, []).append(who); _where[who] = a.on
	for worm: int in l: _open(worm).n = l[worm].size()
	for worm: int in _full.keys(): if not l.has(worm): _full[worm].n = 0
	for worm: int in _full.keys(): _live(worm, dt)
	_name(l); _stick(dt); _rider(dt)
	# you
	if _me() and _in == 0 and not _then.is_valid(): _sure = true; _then = _enter.bind(p.on); Sfx.play("gulp")   # the host's doing
	if _me() and _in and p.on != _in: _enter(p.on)
	if _in:
		_wait += dt; _pound = maxf(0.0, _pound - dt); p.overview = false; if _me(): p.manner = Figures.POUND if _pound > 0.05 else Figures.SIT
		if not _sure and _wait > 1.5: p.seating.be_held(0, 0, _from)
		if not _me(): _shut = 1.0; _leave(); if not p.dead and not p.tumbling and not w.playing() and (not _sure or p.pos.y < w.terrain.height(p.pos.x, p.pos.z) - 1.0): p.hop(_from)   # the host did not see it so
	if _then.is_valid():
		_shut = minf(1.0, _shut + dt / SHUT); if _shut >= 1.0: var f := _then; _then = Callable(); f.call()
	else: _shut = maxf(0.0, _shut - dt / OPEN)
	_lid.visible = _shut > 0.0; _lid.color.a = smoothstep(0.0, 1.0, _shut)
## One serpent with somebody in it, or lately.
func _live(worm: int, dt: float) -> void:
	var h: Dictionary = _full[worm]; if not w.ents.worms.known(worm): if h.n == 0: _full.erase(worm)
	if not _full.has(worm): return
	var was: float = h.yaw; h.yaw = lerp_angle(h.yaw, w.ents.worms.belly(worm).basis.get_euler().y, 1.0 - exp(-dt * 3.0)); if worm == _in: w.player.yaw = wrapf(w.player.yaw + angle_difference(was, h.yaw), -PI, PI)   # you turn with it
	h.hit += dt; var hit: float = sin(PI * minf(h.hit / 0.5, 1.0)) * deg_to_rad(9.0) * h.way; h.roll = deg_to_rad(4.0) * sin(_t * 1.1) + hit; h.tip = deg_to_rad(2.0) * sin(_t * 0.7 + 1.0) + hit * 0.4
	h.lag = h.lag.lerp(Vector2(h.tip, h.roll) * 1.6, 1.0 - exp(-dt * 2.5))
	if h.run >= 0.0:   # what it swallowed runs up to its throat and is gone
		h.run += dt; w.ents.worms.bulge(worm, h.k * (1.0 - smoothstep(0.4, 0.5, h.run)), 11.0 * (1.0 - minf(h.run / 0.5, 1.0))); if h.run >= 0.5: _full.erase(worm)
		return
	h.k = move_toward(h.k, float(h.n > 0), dt / 1.2); w.ents.worms.bulge(worm, smoothstep(0.0, 1.0, h.k), 11.0); if h.n == 0 and h.k <= 0.0: _full.erase(worm)
func _place() -> void:
	_room.global_transform = room(_in); var h: Dictionary = _open(_in); _bulb.transform = Transform3D(Basis.from_euler(Vector3(h.lag.x - h.tip * 0.6, 0, h.lag.y - h.roll * 0.6)) * _rest.basis, _rest.origin)
	_lamp.position = _bulb.transform * Vector3(0, 2.02 - _rest.origin.y, 0); _lamp.light_energy = 1.3 * (1.0 + 0.1 * sin(_t * 1.7) + 0.03 * sin(_t * 11.0) * sin(_t * 3.1))
## What stands over whoever is in there, instead of a name under the ground.
func _name(l: Dictionary) -> void:
	for who: int in _where.keys():
		if l.get(_where[who], []).has(who): w.titles[who] = ["%s, swallowed" % w.stat(who)[Rows.Crew.NAME], J.deep + 6.0, UI.SPICE] if _where[who] != _in else [w.stat(who)[Rows.Crew.NAME], 1.6, UI.EYES]
		elif not _full.has(_where[who]) or _full[_where[who]].run < 0.0: _where.erase(who); w.titles.erase(who)
		else: w.titles.erase(who)
func _stick(dt: float) -> void:
	for who: int in _slime.keys():
		var q: Array = _slime[who]; q[0] -= dt; q[1] -= dt; var a: Dictionary = w.ents.people.get(who, {}); if q[0] <= 0.0 or a.is_empty(): _slime.erase(who); w.figs.soil(who, false); continue
		if q[1] <= 0.0 and q[0] > J.slime - J.drip and a.has("at"): q[1] = 0.25; w.fx.burst("drip", a.at + Vector3(randf_range(-0.25, 0.25), randf_range(0.5, 1.5) if not EntView.lies(a) else 0.2, randf_range(-0.2, 0.2)))
## Whoever rides one with somebody in it kneels on its neck until it coughs. Here, because PlayerAim.update offers riders nothing.
func _rider(dt: float) -> void:
	var p := w.player; if not p.worm or not full(p.worm) or not p.held("kneel"): _kneel = 0.0; _asked = false; return
	if _asked: return
	_kneel += dt; p.target = {text = "Make it cough", bar = minf(_kneel / J.kneel, 1.0)}
	if _kneel >= J.kneel: _asked = true; Net.send("cough", [p.worm])
