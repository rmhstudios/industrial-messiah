extends Feature
## Flying the silver dove and the great eagle, and the eagle's claws. The rules are in scripts/sim/parts/wings.gd, the flight itself in
## native/src/ride.rs, how the birds move in flyer.gd. You see at once whom you seize and whom you let go. What the host makes of it
## arrives later, and only a refusal shows.

const C := Data.CLAWS; const SURE := 1.0   ## seconds the host has to answer before what it says counts
const FAR := 420.0         ## metres round you within which a fire is felt
const FREE := 500.0        ## metres without a beat, for the deed
var held := {}             ## eagle -> raider, or minus the peer of a friend, as the host has it
var mine := 0              ## what is in the claws of the eagle you fly
var gauge: UI.Gauge        ## the breath
var rising := 0.0          ## m/s of the air under you
var _sure := 0.0; var _now := 0.0; var _holds := false; var _reach := 0.0   ## _holds: the button is down and seizes whoever comes near
var _fell := {}            ## raider -> their fall from the claws as you see it: {at, v, down, since}
var _seen := {}            ## raider -> the eagle they hang on, to hear it once
var _fires := 0.0; var _free := 0.0; var _bird := 0; var _hung := false
var _air: GPUParticles3D   ## leaves that climb where the air does
var _rows := {}            ## kind -> its numbers as the core wants them

func _ready() -> void:
	gauge = UI.Gauge.new(UI.Gauge.FEATHER, Vector2(22, 40), UI.STRAW); gauge.visible = false; w.hud.vitals.add_child(gauge)
	for k in Data.BIRDS: _rows[k] = Data.wings(k)
	var u := Data.UPDRAFT; var p := w.fx.proc(7.0, 0.30, Vector2(3.5, 6.0), Vector3.UP, 9.0, Vector3(5, 3, 5), Vector3(u.wind.x * 0.5, 0.25, u.wind.y * 0.5), 1.0); p.damping_min = 0.0; p.damping_max = 0.2
	_air = w.fx.emitter("leaf", 90, p, 7.0); _air.local_coords = false; _air.emitting = false; _air.visibility_aabb = AABB(Vector3(-300, -120, -300), Vector3(600, 260, 600)); add_child(_air)
	var ride: Variant = w.ents.ride; if ride.has_method("air"): ride.air(u.wind, u.slope, u.most, u.over, u.wide, u.high, u.rest)
func warm(stand: Node3D) -> void: _air.global_position = stand.global_position; _air.emitting = true; gauge.visible = true

# ---------------------------------------------------------------- flying
## The bird you fly, or {}.
func bird() -> Dictionary: var e: Dictionary = w.ents.view.get(w.player.vehicle, {}); return e if e and Data.BIRDS.has(e.kind) else {}
## One frame of it, called by PlayerRiding.drive. -> as NativeRide.soar says, but at 3 the speed along its path: over the ground a stoop would seem slow.
func soar(e: Dictionary, dt: float) -> PackedFloat32Array:
	var p := w.player; var h: Vector3 = p.riding.helm; p.yaw = wrapf(p.yaw + h.x * float(Data.BIRDS[e.kind].turn) * 0.5 * dt, -PI, PI)   # A and D take the eyes along, or the bird would stop where they look
	var fold := maxf(-h.z, 0.0); var brake := maxf(-h.y, 0.0); var beat := maxf(h.z, 0.0); var light := maxf(h.y, 0.0)
	var ride: Variant = w.ents.ride; var r: PackedFloat32Array = ride.soar(_rows[e.kind], beat, light, fold, brake, h.x, p.yaw, p.pitch, _floor(e.pos), dt)
	if r.size() < 12: return PackedFloat32Array([p.vpos.x, p.vpos.y, p.vyaw, 0.0, p.vy, 0.0, 0.0])   # the core has no land yet
	e.bank = r[5]; e.nose = r[6]; rising = r[8]; e.stands = r[9] > 0.5; e.on = r[3]; e.fast = r[11]; r[3] = r[11]; e.stroke = r[10]; e.folds = fold * float(not e.stands); e.flares = brake * float(not e.stands); e.breath = r[7]; gauge.value = r[7]
	_free = 0.0 if e.stands or e.stroke > 0.01 or e.kind != "dove" else _free + Vector2(r[0] - p.vpos.x, r[1] - p.vpos.y).length()
	if _free > FREE: _free = -INF; if not Net.title and Settings.unlock("dove"): w.hud.achievement("dove")
	return r
## The height of what is built there, a landing flower or a nest, or of the flood. The core itself knows the ground.
func _floor(at: Vector2) -> float: return maxf(w.fac.floor_at(at, -1000.0), w.fac.water)
func busy() -> bool: return not bird().is_empty() or _hung
func pad_mode() -> String: return "soar" if bird() else ""
func hint() -> String:
	if _hung: return "{use} let go"
	var e := bird(); if e.is_empty(): return ""
	return "{beat} flap     {wings} slow down     {stoop} stoop     " + ("{hit} let go     " if mine else "{hit} seize     " if e.kind == "eagle" else "") + "{use} get off"

# ---------------------------------------------------------------- the claws
func press() -> bool:
	if _hung: return true
	var e := bird(); if e.is_empty(): return false
	if e.kind != "eagle": return true
	if mine: _loose()
	else: _holds = true; _try(e)
	return true
func release() -> void: _holds = false
## The raider in its claws, minus the peer of a friend, or 0.
func carries(eagle: int) -> int: return mine if eagle == w.player.vehicle else held.get(eagle, 0)
## How far the legs of that bird are stretched out for somebody, 0 to 1.
func reaches(eagle: int) -> float: return _reach if eagle == w.player.vehicle else float(held.has(eagle))
## Who the claws would meet now, judged by what you see: a raider's id, minus the peer of a friend, or 0.
func near() -> int:
	var e := bird(); if e.is_empty() or e.kind != "eagle" or mine or e.get("stands", true): return 0
	var at := Flyer.grip(e).origin; var best := 0; var d: float = C.reach
	for x: Dictionary in w.ents.view.values():
		if x.kind != "enemy" or SimFight.steadfast(x.sub) or x.state in ["seized", "thrown"] or _fell.has(x.id): continue
		var far := at.distance_to(Vector3(x.pos.x, w.ents.ground(x.pos) + 1.0, x.pos.y)); if far < d: d = far; best = x.id
	for q: int in w.ents.people:
		var a: Dictionary = w.ents.people[q]; if q == w.my_id or not a.has("at") or not SimSeats.stands(a.on, a.seat) or a.dead or a.vehicle or a.worm or w.ents.over.has(q): continue
		var far := at.distance_to(a.at + Vector3.UP); if far < d and w.may_prank(q) and not w.feature("carry").weary(q): d = far; best = -q
	return best
func _try(e: Dictionary) -> void:
	var q := near(); if q == 0: return
	mine = q; _sure = _now + SURE; _holds = false; Net.send("seize", [q]); Sfx.play("cry", Flyer.grip(e).origin); Pad.buzz(0.7, 0.5, 0.15); w.shake(0.10)
	if q < 0: w.ents.claim(-q, e.id, C.seat); w.fx.burst("puff", Flyer.grip(e).origin)
	else: var x: Dictionary = w.ents.view[q]; x.state = "seized"; x.sure = w.ents.now + SURE; x.from = [Vector3(x.pos.x, w.ents.ground(x.pos), x.pos.y), 0.0]; _seen[q] = e.id
## What you hold falls with the speed of the eagle.
func _loose() -> void:
	var e := bird(); if e.is_empty() or mine == 0: return
	var v := _speed(e); Net.send("loose", [v]); Sfx.play("swing", Flyer.grip(e).origin); _drop(e, v)
func _speed(e: Dictionary) -> Vector3: return Vector3(-sin(e.yaw) * e.get("on", 0.0), e.get("climb", 0.0), -cos(e.yaw) * e.get("on", 0.0))
func _drop(e: Dictionary, v: Vector3) -> void:
	var at := Flyer.grip(e).origin; _sure = _now + SURE
	if mine < 0: w.feature("carry").hurl(-mine, at, v)
	elif w.ents.view.has(mine): at.y = maxf(at.y - C.hang, w.terrain.height(at.x, at.z)); _fell[mine] = {at = at, v = Vector3(v.x, 0, v.z), down = 0.0}; var x: Dictionary = w.ents.view[mine]; x.state = "seized"; x.sure = w.ents.now + SURE
	mine = 0
## The eagle a raider hangs on, or 0. The host says it twice a second, so before that whoever they are close to has them.
func _holder(e: Dictionary) -> int:
	if e.id == mine: return w.player.vehicle
	for k: int in held: if held[k] == e.id and w.ents.view.has(k) and (k != w.player.vehicle or _now > _sure): return k
	for x: Dictionary in w.ents.view.values(): if x.kind == "eagle" and x.id != w.player.vehicle and not held.has(x.id) and x.get("node") and Flyer.grip(x).origin.distance_to(Vector3(e.pos.x, e.get("up", 0.0), e.pos.y)) < 3.0: return x.id
	return 0
## [where, yaw, how] for a raider in claws or on the way down, [] for all others. Asked by EntView for each it draws.
func hung(e: Dictionary, dt: float) -> Array:
	if _fell.has(e.id): return _falls(e, dt)
	if e.state != "seized": _seen.erase(e.id); return []
	var by := _holder(e)
	if by == 0: e.erase("from"); return [Vector3(e.pos.x, maxf(e.get("up", 0.0), w.ents.ground(e.pos)), e.pos.y), e.yaw, Figures.TUMBLE]
	if _seen.get(e.id, 0) != by: _seen[e.id] = by; Sfx.play("cry", Flyer.grip(w.ents.view[by]).origin); e.from = [Vector3(e.pos.x, e.get("up", 0.0), e.pos.y), 0.0]
	var g := Flyer.grip(w.ents.view[by]); var at := g.origin
	if e.has("from"): e.from[1] += dt * 5.0; at = (e.from[0] as Vector3).lerp(at, smoothstep(0.0, 1.0, e.from[1])); if e.from[1] >= 1.0: e.erase("from")
	return [at, g.basis.get_euler().y, Figures.CARRIED]
## By the host's own rule. Down, they lie there until the host has them down as well, and slide to where it says.
func _falls(e: Dictionary, dt: float) -> Array:
	var f: Dictionary = _fell[e.id]
	if f.down > 0.0: f.down += dt
	else:
		var r := Wings.fall(w.terrain, w.fac, f.at, f.v, dt); f.at = r[0]; f.v = r[1]
		if r[2]: f.down = dt; Sfx.play("drop", f.at); w.fx.burst("land", f.at)
	if f.down > 0.0 and e.state != "seized" or f.down > 1.5: _fell.erase(e.id); _seen.erase(e.id); var off: Vector2 = Vector2(f.at.x, f.at.z) - e.pos; if off.length() < 30.0: e.slip = off
	return [f.at, e.yaw, Figures.TUMBLE if f.down == 0.0 else Figures.STAGGER]
func state(d: Dictionary) -> void:
	held = {}; for k: Variant in d.get("claws", {}): held[int(k)] = int(d.claws[k])
	var e := bird(); if e and mine == 0 and _now > _sure: mine = held.get(e.id, 0)   # the answer came later than anybody waits
func on(m: String, d: Variant) -> bool:
	if m != "borne": return false
	if d[1] != w.my_id: var a: Dictionary = w.ents.people.get(d[0], {}); Sfx.play("cry", a.get("at", w.player.pos))
	if d[0] == w.my_id: Pad.buzz(1.0, 0.8, 0.3); w.shake(0.3)
	return true

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	_now += dt; var p := w.player; var e := bird(); gauge.visible = not e.is_empty(); _hangs()
	if e.get("id", 0) != _bird:   # on another, or off: whoever gets off lets go
		if mine and w.ents.view.has(_bird): var x: Dictionary = w.ents.view[_bird]; _drop(x, _speed(x))
		mine = 0; _bird = e.get("id", 0); _holds = false; _free = 0.0; _fires = 0.0; gauge.shown = gauge.value
	for q: int in _fell.keys(): if not w.ents.view.has(q): _fell.erase(q)
	for q: int in _seen.keys(): if not w.ents.view.has(q): _seen.erase(q)
	if e.is_empty(): _air.emitting = false; _reach = 0.0; return
	_fires -= dt; if _fires <= 0.0: _fires = 1.0; _burns(p.vpos)
	_climbs(p.vpos); if e.kind != "eagle": return
	if mine and _now > _sure and not _has(e.id): mine = 0   # it is as the host says
	elif mine > 0 and not w.ents.view.has(mine): mine = 0
	var q := near(); if _holds and q: _try(e); q = 0
	_reach = move_toward(_reach, float(mine != 0 or q != 0 or _holds), dt * 4.0); if q and not p.dead: p.target = {text = "{hit} seize" + (" " + String(w.stat(-q)[Rows.Crew.NAME]).replace("{", "").replace("}", "") if q < 0 else "")}
func _has(eagle: int) -> bool:
	if mine < 0: var a: Dictionary = w.ents.people.get(-mine, {}); return a and a.on == eagle and a.seat == C.seat
	return held.get(eagle, 0) == mine or w.ents.view.has(mine) and w.ents.view[mine].state == "seized"
## You hang in somebody's claws: no blade, no tools, only the way out.
func _hangs() -> void:
	var p := w.player; var on_: bool = p.on > 0 and p.seat == C.seat and w.ents.view.get(p.on, {}).get("kind", "") == "eagle" and not p.dead
	if on_: p.bound = true; p.manner = Figures.CARRIED
	elif _hung and p.manner == Figures.CARRIED: p.unbind()
	_hung = on_
## What burns near you and works: the core lifts you over it.
func _burns(at: Vector2) -> void:
	var a := PackedVector3Array(); var F: Dictionary = Data.UPDRAFT.fires
	for b: Factory.B in w.fac.machines: if F.has(b.type) and b.active: var c := b.center(); if c.distance_squared_to(at) < FAR * FAR: a.append(Vector3(c.x, c.y, F[b.type]))
	var ride: Variant = w.ents.ride; ride.fires(a)
## A few leaves go up where the air does, ahead of you, so that it can be seen before it is felt.
func _climbs(at: Vector2) -> void:
	var ride: Variant = w.ents.ride; var f := Vector2(-sin(w.player.yaw), -cos(w.player.yaw)); _air.emitting = false
	for i in 5:
		var q := at + (f * randf_range(10.0, 170.0)).rotated(randf_range(-0.75, 0.75)); var g: float = w.terrain.height(q.x, q.y); var y := g + randf_range(3.0, 45.0); if absf(y - w.player.vy) > 60.0 or ride.rise(q, y) < 1.4: continue
		_air.global_position = Vector3(q.x, y, q.y); _air.emitting = true; return
## The strokes of a bird, called by EntView after it is posed: heard, and near the ground felt by the grass.
func heard(e: Dictionary, high: float) -> void:
	if not e.get("struck", false): return
	var big: bool = e.kind == "eagle"; var at: Vector3 = e.node.position + Vector3.UP * 2.0; Sfx.play("wing", at, (0.9 if big else 0.6) * (0.4 + 0.6 * e.beats), 0.8 if big else 1.15)
	if high < (12.0 if big else 6.0): w.garden.shake(Vector3(at.x, at.y - high - 2.0, at.z), 11.0 if big else 6.0, (1.0 if big else 0.6) * (1.0 - high / 14.0))
