class_name EntView
extends Node3D
## Harvesters, ornithopters, worms, raiders, guards and other players. Track plays back what others move.

const SEGS := 24; const WS := 1.75; const GAP := 3.3 * WS; const WR := 3.05 * WS
var w; var _waves: Array[Vector4] = []; var view := {}; var people := {}; var worm_mm: MultiMeshInstance3D; var _worms := 0; var worm_xf: Array[Transform3D] = []; var stamp_t := 0.0; var corpses: Array = []; var now := 0.0; var beat := Track.Beat.new(); var fallen := {}; var _stamp := -1.0; var _parts := 0; var _seen := {}   ## beat: the server's clock. fallen: enemies you cut down before the server said so

var ride := NativeRide.new()   ## how vehicles move and hang on their springs

func _ready() -> void:
	ride.setup(w.terrain.nat); worm_mm = Mats.multi(Mats.model("worm_seg")[0].mesh, SEGS * 8); worm_mm.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 300, 2400)); add_child(worm_mm)

## Things the server moves, once per tick. A big raid comes in several parts.
func snapshot(stamp: float, es: Array, part: int, parts: int) -> void:
	beat.heard(stamp); var own: int = steered(); if stamp != _stamp: _stamp = stamp; _parts = 0; _seen = {}
	_parts += 1
	for a in es:
		var id: int = a[0]; _seen[id] = true; if fallen.has(id): continue
		var e: Dictionary = view.get(id, {}); if e.is_empty(): e = _make(a); view[id] = e; e.track = Track.new(); e.track.seat(beat, _p3(a), a[5])
		e.srv = Vector2(a[3], a[4]); e.srv_yaw = a[5]; e.hp = a[8]; e.driver = a[9]; e.hopper = a[10]; e.flag = a[12]; e.auto = a[14]; if id != own or e.kind == "harvester": e.x = a[11]
		if e.state != a[6] and now > e.get("sure", 0.0): e.state = a[6]; e.t = a[7]
		if id == own and not aloft(e):
			e.driver = w.my_id; if e.kind == "worm": e.state = "ride"
		elif e.get("hold", 0.0) > 0.0 and a[9] == w.my_id: e.driver = 0   # you let go, the server does not know yet
		elif _by_player(e): pass
		else: e.hold = 0.0; e.track.follow(beat, _at3(e), e.yaw); e.track.push(stamp, _p3(a), a[5])
	if _parts == parts: for id in view.keys(): if not _seen.has(id): _drop(view[id]); view.erase(id)
	for id in fallen.keys(): if now > fallen[id]: fallen.erase(id)
func _p3(a: Array) -> Vector3: return Vector3(a[3], a[11] if a[1] == "thopter" else 0.0, a[4])
func _at3(e: Dictionary) -> Vector3: return Vector3(e.pos.x, e.x if e.kind == "thopter" else 0.0, e.pos.y)
## How far somebody on foot is from the side of a vehicle.
func gap(e: Dictionary, p: Vector2) -> float:
	if e.sub != "leviathan": return e.pos.distance_to(p) - 4.0
	var f := Vector2(-sin(e.yaw), -cos(e.yaw)); return p.distance_to(e.pos + f * clampf((p - e.pos).dot(f), -20.0, 18.0)) - 8.5
## What this player steers right now. Nothing from outside may move it.
func steered() -> int: return 0 if w.player.puppet else (w.player.vehicle if w.player.vehicle else w.player.worm)
## Hanging under a carryall. A leviathan that still waits for its airlifter counts down from 2 to 1 instead.
func aloft(e: Dictionary) -> bool: return e.kind == "harvester" and e.get("x", 0.0) > 0.0 and e.x <= 1.0
## What an own vehicle in the air shows comes from the host.
func high(e: Dictionary) -> float: var q: float = e.x; return (minf(smoothstep(0.0, 0.22, q), 1.0 - smoothstep(0.78, 1.0, q)) * 58.0 if e.sub == "leviathan" else sin(q * PI) * 34.0) if aloft(e) else 0.0
func _by_player(e: Dictionary) -> bool:
	if e.driver == 0 or aloft(e): return false
	var p: Dictionary = people.get(e.driver, {}); return not p.is_empty() and p.stamp > 0.0 and e.id in [p.vehicle, p.worm]
## You let go of a vehicle or worm: from here on it moves as the server says, starting where you left it.
func release(id: int) -> void: var e: Dictionary = view.get(id, {}); if e: e.hold = 3.0; e.driver = 0; e.track.seat(beat, _at3(e), e.yaw)

## People and what they steer, each on the clock of their own machine.
func crowd(ps: Array) -> void:
	var seen := {}; var own := steered()
	for a in ps:
		var id: int = a[0]; seen[id] = true; var p: Dictionary = people.get(id, {})
		if p.is_empty(): p = {fig = w.figs.nat.spawn(0, 1.0), pos = a[1], yaw = a[2], look = a[12], shield = null, spd = 0.0, vel = Vector3.ZERO, tag = null, beat = Track.Beat.new(), track = Track.new()}; people[id] = p; p.track.seat(p.beat, a[1], a[2])
		p.pitch = a[3]; p.anim = a[4]; p.vehicle = a[5]; p.worm = a[6]; p.dead = a[7]; p.sh = a[8]; p.stamp = a[9]; p.look = a[12]; if id == w.my_id or a[9] <= 0.0: continue
		p.beat.heard(a[9]); p.track.push(a[9], a[1], a[2]); var e: Dictionary = view.get(p.vehicle if p.vehicle else p.worm, {})
		if e and e.id != own and e.driver == id and _by_player(e): e.track.follow(p.beat, _at3(e), e.yaw); e.track.push(a[9], Vector3(a[10].x, a[10].y if e.kind == "thopter" else 0.0, a[10].z), a[11])
	for id in people.keys(): if not seen.has(id): w.figs.nat.release(people[id].fig); if people[id].shield: people[id].shield.queue_free()
	for id in people.keys(): if not seen.has(id): people.erase(id)

## Your sword, judged by what you see. Shows the result and returns the ids for the host.
func cut(heavy: bool, yaw: float) -> Array:
	var o: Vector2 = w.player.p2(); var f := Vector2(-sin(yaw), -cos(yaw)); var ids := []; var techs: Array = w.st.techs
	var dmg := (Data.HEAVY_DMG if heavy else Data.LIGHT_DMG) * (2.0 if techs.has("blade3") else (1.5 if techs.has("blade2") else 1.0))
	for e in view.values():
		var d: Vector2 = e.pos - o; var far := d.length()
		if e.kind == "worm" and e.state in ["circle", "emerge"] and far < 13.0: ids.append(e.id); w._fx("hit", w.terrain.at(o + d.limit_length(3.0)) + Vector3.UP * 1.2, e.id)
		if e.kind != "enemy" or far > (3.6 if heavy else 3.2) or (far > 1.0 and f.dot(d / far) < 0.35): continue
		ids.append(e.id); var at: Vector3 = w.terrain.at(e.pos) + Vector3.UP * 1.2; var k: Dictionary = Data.ENEMIES[e.sub]
		if k.shield and not heavy: w._fx("shield", at, 0); continue
		w._fx("hit", at, e.id); e.hp -= dmg / (k.hp * (1.0 + w.st.level * 0.07) * (1.0 + 0.35 * (w.planet - 1))); if heavy: _stagger(e)
		if e.hp <= 0.001: w._fx("death", w.terrain.at(e.pos), [e.id, e.sub, e.yaw]); fallen[e.id] = now + 1.5; _drop(e); view.erase(e.id)
	return ids
func _stagger(e: Dictionary) -> void: e.state = "stagger"; e.t = 0.0; e.sure = now + 0.4
func parried(from: Vector2) -> void: for e in view.values(): if e.kind == "enemy" and e.pos.distance_to(from) < 2.0: _stagger(e)

func _make(a: Array) -> Dictionary:
	var e := {id = a[0], kind = a[1], sub = a[2], state = "", t = 0.0, pos = Vector2(a[3], a[4]), yaw = a[5], house = a[13], fig = -1, step = 0.0, flash = 0.0, spd = 0.0, node = null}
	match e.kind:
		"harvester":
			if e.sub == "leviathan": _leviathan(e)
			else: _harvester(e)
		"thopter": e.node = Mats.node("thopter"); add_child(e.node); e.dust = w.fx.emitter("soft", 50, w.fx.proc(1.8, 1.4, Vector2(3, 8), Vector3(0, 0.1, 0), 88.0, Vector3(2, 0.1, 2), Vector3.ZERO, 2.4), 1.8); add_child(e.dust); e.dust.emitting = false
		"worm":
			e.node = Mats.node("worm_head"); add_child(e.node); e.trail = []; e.y3 = -30.0; e.dust = w.fx.emitter("soft", 130, w.fx.proc(4.5, 4.2, Vector2(1.5, 6), Vector3.UP, 70.0, Vector3(5, 0.4, 5), Vector3(0.7, -0.5, 0.4), 2.4), 4.5); e.dust.visibility_aabb = AABB(Vector3(-90, -10, -90), Vector3(180, 60, 180)); add_child(e.dust)
		"enemy", "guard": e.fig = w.figs.nat.spawn(Figures.KIND.get(e.sub, 0), 1.18 if e.sub == "champion" else 1.0); if e.sub == "duelist" or e.sub == "champion": e.shield = _bubble(Color(0.35, 0.55, 1.0) if e.sub == "duelist" else Color(1.0, 0.3, 0.15))
	return e
func _bubble(c: Color) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new(); m.mesh = Mats.model("shield")[0].mesh.duplicate(); var s := ShaderMaterial.new(); s.shader = load("res://shaders/shield.gdshader"); s.set_shader_parameter("noise_t", Mats.tex("noise")); s.set_shader_parameter("col", c); s.set_shader_parameter("power", 0.45); m.material_override = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.scale = Vector3(0.62, 1.05, 0.62); add_child(m); return m
func _harvester(e: Dictionary) -> void:
	e.node = Mats.node("harvester"); add_child(e.node); e.vel = 0.0; e.odo = 0.0
	e.dust = w.fx.emitter("soft", 90, w.fx.proc(3.4, 1.9, Vector2(1.5, 5), Vector3(0, 1, 0.4), 62.0, Vector3(2.6, 0.2, 1.0), Vector3(0.8, 0.15, 0.5), 2.5), 3.4); e.node.add_child(e.dust); e.dust.position = Vector3(0, 0.6, -5.2)
	e.trail = w.fx.emitter("thin", 70, w.fx.proc(3.0, 1.6, Vector2(0.4, 1.6), Vector3.UP, 70.0, Vector3(2.9, 0.1, 3.0), Vector3(0.6, 0.1, 0.4), 2.4), 3.0); e.node.add_child(e.trail); e.trail.position = Vector3(0, 0.3, 2.5)
	e.smoke = w.fx.emitter("smoke", 34, w.fx.proc(2.8, 0.55, Vector2(2, 4), Vector3(0, 1, 0.3), 12.0, Vector3(1.1, 0.05, 0.1), Vector3(0.9, 0.3, 0.6), 2.8, 0.7), 2.8); e.node.add_child(e.smoke); e.smoke.position = Vector3(0, 6.6, 4.4)
	e.lamps = []
	for x in [-1.8, 1.8]: var l := SpotLight3D.new(); l.position = Vector3(x, 3.1, -4.2); l.rotation_degrees = Vector3(-12, 0, 0); l.spot_range = 45.0; l.spot_angle = 34.0; l.light_color = Color(1.0, 0.78, 0.5); l.light_energy = 0.0; l.spot_attenuation = 1.2; l.distance_fade_enabled = true; l.distance_fade_begin = 180.0; e.node.add_child(l); e.lamps.append(l)
## The big crawler. Its bogies are parts of their own and follow the ground one by one.
func _leviathan(e: Dictionary) -> void:
	e.node = Mats.node("leviathan"); add_child(e.node); e.vel = 0.0; e.odo = 0.0; e.lamps = []; e.wait = 1.0; e.off = 0.0
	e.dust = w.fx.emitter("soft", 170, w.fx.proc(5.0, 4.2, Vector2(2, 8), Vector3(0, 1, 0.5), 60.0, Vector3(6.5, 0.4, 2.0), Vector3(1.0, 0.1, 0.6), 2.6), 5.0); e.dust.position = Vector3(0, 1.0, -23.5)
	e.trail = w.fx.emitter("thin", 120, w.fx.proc(4.5, 3.0, Vector2(0.4, 2.0), Vector3.UP, 75.0, Vector3(8.0, 0.1, 18.0), Vector3(0.7, 0.1, 0.4), 2.4), 4.5); e.trail.position = Vector3(0, 0.4, 0)
	e.smoke = w.fx.emitter("smoke", 90, w.fx.proc(6.0, 1.7, Vector2(3, 6), Vector3(0, 1, 0.3), 9.0, Vector3(3.6, 0.1, 4.0), Vector3(1.2, 0.4, 0.8), 3.2, 0.7), 6.0); e.smoke.position = Vector3(0, 19.6, 13.2)
	for q in [e.dust, e.trail, e.smoke]: e.node.add_child(q); q.visibility_aabb = AABB(Vector3(-70, -25, -70), Vector3(140, 90, 140))
	for x in [-6.6, 6.6]: var l := SpotLight3D.new(); l.position = Vector3(x, 5.5, -21.9); l.rotation_degrees = Vector3(-11, 0, 0); l.spot_range = 95.0; l.spot_angle = 36.0; l.light_color = Color(1.0, 0.78, 0.5); l.light_energy = 0.0; l.spot_attenuation = 1.1; l.distance_fade_enabled = true; l.distance_fade_begin = 320.0; e.node.add_child(l); e.lamps.append(l)
	e.bogies = e.node.get_children().filter(func(q): return String(q.name).begins_with("bogie")).map(func(q): return [q, q.position])
func _drop(e: Dictionary) -> void:
	ride.forget(e.id)
	for k in ["node", "dust", "shield", "lift"]: if e.get(k): e[k].queue_free()
	if e.fig >= 0: w.figs.nat.release(e.fig)
func died(id: int, sub: String, pos: Vector3, yaw: float) -> void:
	var f: int = w.figs.nat.spawn(Figures.KIND.get(sub, 0), 1.18 if sub == "champion" else 1.0); if f >= 0 and view.has(id): w.figs.nat.adopt(f, view[id].fig)
	if f >= 0: corpses.append([f, pos, yaw, 6.0, view.get(id, {}).get("house", 0)])
	if corpses.size() > 14: w.figs.nat.release(corpses[0][0]); corpses.pop_front()

func ground(p: Vector2) -> float: return w.terrain.height(p.x, p.y)
func update(dt: float) -> void:
	var own := steered(); beat.step(dt); for id in people: people[id].beat.step(dt)
	now += dt; stamp_t += dt; var stamping := stamp_t > 0.12; if stamping: stamp_t = 0.0
	_worms = 0; worm_xf.clear(); _waves.clear(); var night: float = 1.0 - smoothstep(0.0, 0.25, w.sky.sun_dir().y); var rum := Vector4.ZERO; var cam: Vector3 = w.cam_pos()
	for e in view.values():
		var old: Vector2 = e.get("was", e.pos); e.hold = maxf(0.0, e.get("hold", 0.0) - dt)
		if e.id != own or aloft(e): var tr: Track = e.track; tr.play(dt); e.pos = Vector2(tr.pos.x, tr.pos.z); e.yaw = tr.yaw; if e.kind == "thopter": e.x = tr.pos.y
		e.was = e.pos
		e.t += dt; e.spd = lerpf(e.spd, minf((e.pos - old).length() / maxf(dt, 0.001), 40.0), 1.0 - exp(-dt * 8.0))
		match e.kind:
			"harvester":
				var big: bool = e.sub == "leviathan"; if big: _up_leviathan(e, dt, night, stamping)
				else: _up_harvester(e, dt, night, stamping)
				var d: float = cam.distance_to(e.node.position); var s := (0.9 if e.flag else (0.35 if e.spd > 1.0 else 0.0)) * (1.0 - d / (180.0 if big else 60.0)); if s > rum.w: rum = Vector4(e.node.position.x, e.node.position.y, e.node.position.z, s)
			"thopter": _up_thopter(e, dt)
			"worm": _up_worm(e, dt, stamping)
			_: _up_fighter(e, dt, stamping)
	worm_mm.multimesh.visible_instance_count = _worms; var wn := _waves.size(); w.tv.mat.set_shader_parameter("wave_n", wn)
	if wn > 0: _waves.resize(4); w.tv.mat.set_shader_parameter("wave", _waves)
	RenderingServer.global_shader_parameter_set("rumble", rum)
	for id in people: _up_person(id, people[id], dt)
	for i in range(corpses.size() - 1, -1, -1):
		var c: Array = corpses[i]; c[3] -= dt; w.figs.nat.put(c[0], c[1] - Vector3.UP * maxf(0.0, 1.5 - c[3]) * 0.4, c[2], c[2], Figures.DEAD, 0.0, 0.0, 0, c[4] + 1.0, 0.0); if c[3] <= 0.0: w.figs.nat.release(c[0]); corpses.remove_at(i)

func _up_harvester(e: Dictionary, dt: float, night: float, stamping: bool) -> void:
	var lift := high(e)
	var g := ground(e.pos); var up := Vector3.UP * (lift + sin(now * 23.0) * 0.012 * (1.0 if e.flag else 0.3))
	if lift < 0.5: var on: Transform3D = ride.sit(e.id, e.pos, e.yaw, Vector2(3.0, 4.2), dt); e.node.transform = on.translated(up)
	else: ride.forget(e.id); e.node.position = Vector3(e.pos.x, g, e.pos.y) + up; e.node.basis = e.node.basis.orthonormalized().slerp(Basis(Vector3.UP, e.yaw), 1.0 - exp(-dt * 6.0))
	if lift > 0.5 and not e.get("lift"): e.lift = Mats.node("carryall"); add_child(e.lift)
	if e.get("lift"): e.lift.position = e.node.position + Vector3(0, 8.5 + (0.0 if lift > 0.5 else 30.0), 0); e.lift.rotation.y = e.yaw; if e.x <= 0.0: e.lift.queue_free(); e.lift = null
	var drum: Node3D = e.node.get_node("drum"); e.drum_v = lerpf(e.get("drum_v", 0.0), 7.0 if e.flag else (1.2 if e.spd > 1.0 else 0.0), dt * 2.0); drum.rotate_x(-e.drum_v * dt)
	var work: bool = e.driver or e.auto; e.dust.emitting = e.flag; e.trail.emitting = e.spd > 1.2 and lift < 0.5 and not w.terrain.is_rock(e.pos.x, e.pos.y); e.smoke.emitting = work
	for l in e.lamps: l.light_energy = (7.0 * night + 0.0) if work else 0.0
	e.odo += e.spd * dt
	if e.odo > 0.55 and lift < 0.5:
		e.odo = 0.0; var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var r := Vector3(cos(e.yaw), 0, -sin(e.yaw)); var at := Vector3(e.pos.x, g, e.pos.y)
		if w.cam_pos().distance_to(at) < 90.0:
			for s in [-1, 1]: w.tv.stamp(at + r * s * 2.75 + f * 2.2, e.yaw, 0.52, 0.36, 0.16, 0.07); w.tv.stamp(at + r * s * 2.75 - f * 3.0, e.yaw, 0.52, 0.16, 0.10, 0.02)
			if e.flag: w.tv.stamp(at + f * 4.6, e.yaw, 2.7, 0.8, 0.34, 0.16)
		w.tv.scuff(at, 4.0, 0.10)

func _up_leviathan(e: Dictionary, dt: float, night: float, stamping: bool) -> void:
	var up := high(e); var g := ground(e.pos); var air := up > 0.4; var work: bool = (e.driver or e.auto) and not air; var node: Node3D = e.node; var at := Vector3(e.pos.x, g, e.pos.y)
	if not air: node.transform = ride.sit(e.id, e.pos, e.yaw, Vector2(7.2, 16.4), dt).translated(Vector3.UP * sin(now * 17.0) * (0.014 if e.flag else 0.004))
	else: ride.forget(e.id); node.position = at + Vector3.UP * up; node.basis = node.basis.orthonormalized().slerp(Basis.from_euler(Vector3(sin(now * 0.7) * 0.018, e.yaw, cos(now * 0.9) * 0.02)), 1.0 - exp(-dt * 2.0))
	var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var r := Vector3(cos(e.yaw), 0, -sin(e.yaw)); var k := 1.0 - exp(-dt * 9.0)
	for q in e.bogies:
		var b: Node3D = q[0]; var rest: Vector3 = q[1]; var o: Vector3 = node.transform * rest; var y := -0.9; var tip := 0.0
		if not air: y = clampf(ground(Vector2(o.x, o.z)) - o.y, -1.3, 1.3); tip = clampf(atan2(ground(Vector2(o.x + f.x * 2.2, o.z + f.z * 2.2)) - ground(Vector2(o.x - f.x * 2.2, o.z - f.z * 2.2)), 4.4) - node.basis.get_euler().x, -0.35, 0.35)
		b.position.y = lerpf(b.position.y, rest.y + y, k); b.rotation.x = lerp_angle(b.rotation.x, tip, k)
	e.drum_v = lerpf(e.get("drum_v", 0.0), 3.4 if e.flag else (0.6 if e.spd > 0.5 and not air else 0.0), dt * 1.2); node.get_node("drum").rotate_x(-e.drum_v * dt); node.get_node("drum2").rotate_x(e.drum_v * 1.6 * dt)
	e.dust.emitting = e.flag; e.trail.emitting = e.spd > 0.6 and not air and not w.terrain.is_rock(e.pos.x, e.pos.y); e.smoke.emitting = work or e.hopper > 1.0 and not air
	for l in e.lamps: l.light_energy = 16.0 * night if work or air else 0.0
	_airlifter(e, dt); e.odo += e.spd * dt; var d: float = w.cam_pos().distance_to(at)
	if e.odo < 1.3 or air: return
	e.odo = 0.0; w.tv.scuff(at + f * 12.0, 9.0, 0.12); w.tv.scuff(at - f * 12.0, 9.0, 0.12)
	if d < 170.0: for s in [-1, 1]: for z in [14.6, -18.4]: w.tv.stamp(at + r * s * 7.25 + f * z, e.yaw, 1.1, 0.8, 0.24, 0.12)
	if d < 170.0 and e.flag: w.tv.stamp(at + f * 22.0, e.yaw, 6.6, 1.6, 0.5, 0.25)
## Comes from the hub, hooks on, carries, and leaves upwards.
func _airlifter(e: Dictionary, dt: float) -> void:
	if e.x <= 0.0 and not e.get("lift"): return
	if not e.get("lift"):
		e.lift = Mats.node("carryall"); e.lift.scale = Vector3.ONE * 3.0; add_child(e.lift); e.wait = e.x - 1.0 if e.x > 1.0 else 0.0
		var rope := CylinderMesh.new(); rope.top_radius = 0.04; rope.bottom_radius = 0.04; rope.radial_segments = 6; rope.rings = 0; rope.height = 1.0; rope.material = Mats.slot("dark"); e.ropes = Node3D.new(); e.lift.add_child(e.ropes)
		for x in [-1.0, 1.0]: for z in [0.47, 4.5]: var a := Vector3(x * 1.9, -3.6, z); var b := Vector3(x * 1.4, -0.1, clampf(z - 2.4, -2.0, 2.0)); var m := MeshInstance3D.new(); m.mesh = rope; m.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())) * Basis.from_scale(Vector3(1, a.distance_to(b), 1)), (a + b) * 0.5); e.ropes.add_child(m)
	e.off = 0.0 if e.x > 0.0 else e.off + dt; e.wait = lerpf(e.wait, maxf(0.0, e.x - 1.0), 1.0 - exp(-dt * 5.0)); e.ropes.visible = e.wait < 0.06 and e.off <= 0.0
	var q: float = maxf(e.wait, 0.0); var from := Vector3(-e.pos.x, 0, -e.pos.y).limit_length(1.0); e.lift.position = e.node.position + Vector3.UP * (27.0 + q * 90.0 + e.off * e.off * 7.0) + from * (q * 420.0 + e.off * e.off * 9.0); e.lift.rotation = Vector3(0.12 * minf(q * 6.0, 1.0), e.yaw, sin(now * 0.8) * 0.02)
	if e.off > 6.0: e.lift.queue_free(); e.lift = null

func _up_thopter(e: Dictionary, dt: float) -> void:
	var g := ground(e.pos); var y := maxf(g + 0.05, e.x if e.driver else g + 0.05); e.yy = lerpf(e.get("yy", y), y, 1.0 - exp(-dt * 9.0)); e.node.position = Vector3(e.pos.x, e.yy, e.pos.y); var up: bool = e.driver != 0
	e.power = move_toward(e.get("power", 0.0), 1.0 if up else 0.0, dt * 0.7); var v: float = e.spd / 45.0; var bank: float = e.get("bank", 0.0) if e.id == w.player.vehicle else clampf(angle_difference(e.get("ly", e.yaw), e.yaw) / maxf(dt, 0.001) * 0.10 * e.spd, -0.8, 0.8); e.roll = lerpf(e.get("roll", 0.0), bank, 1.0 - exp(-dt * 3.5)); e.ly = e.yaw; e.dip = lerpf(e.get("dip", 0.0), e.get("nose", 0.0) if e.id == w.player.vehicle else 0.0, 1.0 - exp(-dt * 3.0))
	e.node.basis = Basis.from_euler(Vector3(-v * 0.24 - e.dip, e.yaw, e.roll)); var pw: float = e.power; e.beat = e.get("beat", 0.0) + dt * lerpf(17.0, 10.0, clampf(v, 0.0, 1.0)) * pw
	for s in [-1.0, 1.0]:   # two sails: the tip follows the root a moment later. At rest they fold back
		var n := "L" if s < 0.0 else "R"; var a: Node3D = e.node.get_node("wing" + n); var b: Node3D = e.node.get_node("tip" + n); if not e.has("arm"): e.arm = b.position - a.position; e.arm.x = absf(e.arm.x)
		var wide := lerpf(0.40, 0.22, clampf(v, 0.0, 1.0)); a.basis = Basis.from_euler(Vector3(cos(e.beat) * 0.10 * pw, -s * (1.0 - pw) * 1.05, s * (sin(e.beat) * wide * pw + 0.10 - (1.0 - pw) * 0.16)))
		b.position = a.position + a.basis * Vector3(e.arm.x * s, e.arm.y, e.arm.z); b.basis = a.basis * Basis.from_euler(Vector3(cos(e.beat - 1.1) * 0.12 * pw, -s * (1.0 - pw) * 0.25, s * (sin(e.beat - 1.1) * wide * 1.15 * pw - (1.0 - pw) * 0.10)))
	e.dust.emitting = up and e.yy - g < 14.0 and e.power > 0.5 and not w.terrain.is_rock(e.pos.x, e.pos.y); e.dust.position = Vector3(e.pos.x, g + 0.2, e.pos.y)

func _up_worm(e: Dictionary, dt: float, stamping: bool) -> void:
	var k: float = Data.OLD_WORM.size if e.sub == "old" else 1.0; var ws := WS * k; var wr := WR * k; var gap_ := GAP * k
	var g := ground(e.pos); var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var p := Vector3(e.pos.x, g, e.pos.y); var y := -wr * 1.5; var look := f; var t: float = e.t
	match e.state:
		"approach": y = -wr * 1.55
		"emerge":
			if t < 1.4: y = lerpf(-30.0 * k, 21.0 * k, 1.0 - pow(1.0 - t / 1.4, 2.2)); look = (Vector3.UP * 3.0 + f * 0.25).normalized()
			elif t < 3.2: var q := (t - 1.4) / 1.8; y = 21.0 * k + sin(q * PI) * 2.0; look = (Vector3.UP * lerpf(1.6, -0.25, smoothstep(0.0, 0.7, q)) + f).normalized(); p += f * smoothstep(0.0, 1.0, q) * 9.0
			else: var q := clampf((t - 3.2) / 1.6, 0.0, 1.0); y = lerpf(21.0 * k, wr * 0.45, q * q); look = (f + Vector3.UP * lerpf(-0.25, -0.75, sin(q * PI * 0.9))).normalized(); p += f * (9.0 + q * 7.0)
		"circle", "ride": y = wr * (0.55 if e.state == "circle" else 0.62) + sin(now * 0.9 + e.id) * 0.8; look = (f + Vector3.UP * cos(now * 0.9 + e.id) * 0.06).normalized()
		"leave": y = wr * 0.5 - t * 3.2; look = (f - Vector3.UP * 0.35).normalized()
	e.y3 = lerpf(e.y3, y, 1.0 - exp(-dt * (9.0 if e.state == "emerge" else 3.0))); var head := Vector3(p.x, g + e.y3, p.z); e.look = (e.get("look", look) as Vector3).slerp(look, 1.0 - exp(-dt * 5.0)).normalized()
	var up := Vector3.UP if absf(e.look.y) < 0.93 else -f; var bz: Vector3 = -e.look; var bx := up.cross(bz).normalized(); e.node.transform = Transform3D(Basis(bx, bz.cross(bx), bz).scaled(Vector3.ONE * ws), head); e.head = head; _jaws(e, dt)
	var tr: Array = e.trail
	if tr.is_empty(): for i in 60: tr.append(head - (e.look if e.state != "emerge" else Vector3.UP) * i * 3.0 * k)
	if tr[0].distance_to(head) > 1.4 * k: tr.push_front(head)
	if tr.size() > 160: tr.resize(160)
	# older body settles into the sand so the tail reads as half buried
	var need := 5.0 * ws; var acc := 0.0; var prev := head; var idx := 0; var last := head
	for s in SEGS:
		while idx < tr.size() and acc + prev.distance_to(tr[idx]) < need: acc += prev.distance_to(tr[idx]); prev = tr[idx]; idx += 1
		if idx >= tr.size(): break
		var q: Vector3 = prev + (tr[idx] - prev).normalized() * (need - acc); var gg: float = w.terrain.height(q.x, q.z); if e.state != "approach": q.y = maxf(q.y, gg - wr * 1.2)
		q.y += sin(s * 0.55 - now * 1.7) * 0.7 * minf(1.0, s * 0.2); var dir := (last - q).normalized(); if dir.length() < 0.5: dir = e.look
		var u := Vector3.UP if absf(dir.y) < 0.93 else -f; var x := u.cross(-dir).normalized(); var taper := (1.0 - 0.72 * pow(maxf(0.0, (s - SEGS * 0.45) / (SEGS * 0.55)), 1.5)) * ws
		if _worms < SEGS * 8: worm_xf.append(Transform3D(Basis(x, (-dir).cross(x), -dir).scaled(Vector3.ONE * taper), q)); worm_mm.multimesh.set_instance_transform(_worms, worm_xf[-1]); worm_mm.multimesh.set_instance_custom_data(_worms, Color(0, 0, 0, 0)); _worms += 1
		if s == 2: e.seat = q + (-dir).cross(x).normalized() * wr * 0.90   # riders stand on this ring
		last = q; need += gap_ * taper / ws * 0.98
		if stamping and s % 3 == 0 and q.y - gg < wr: w.tv.scuff(q, 7.0, 0.20); if w.cam_pos().distance_to(q) < 80.0: w.tv.stamp(q, atan2(-dir.x, -dir.z), wr * 0.8, 3.0, 0.45, 0.25)
	var under: bool = e.state == "approach"; e.dust.position = Vector3(p.x, g + 0.5, p.z); e.dust.emitting = e.state in ["approach", "circle", "ride", "leave"]; e.wave = move_toward(e.get("wave", 0.0), 1.0 if under else 0.0, dt * (0.7 if under else 1.6)); if e.wave > 0.0 and _waves.size() < 4: _waves.append(Vector4(p.x, p.z, e.yaw, e.wave))
	if stamping and under: w.tv.scuff(p, 9.0, 0.35)
	var d: float = w.cam_pos().distance_to(p); if e.state != "leave" and d < 160.0: w.shake((1.0 - d / 160.0) * (0.5 if e.state != "emerge" else 1.6) * dt * 6.0)

## The beak: wide open as it bursts out, shut when it comes down, breathing while it travels.
func _jaws(e: Dictionary, dt: float) -> void:
	var t: float = e.t; var o := 0.06 + 0.05 * sin(now * 1.3 + e.id)
	match e.state:
		"emerge": o = 1.05 * smoothstep(0.15, 0.8, t) * (1.0 - smoothstep(2.9, 3.4, t))
		"circle": o = 0.22 + 0.16 * sin(now * 1.7 + e.id)
	e.jaw = lerpf(e.get("jaw", o), o, 1.0 - exp(-dt * 7.0))
	for i in 4: var a := (i + 0.5) * PI * 0.5; e.node.get_node("jaw%d" % i).basis = Basis(Vector3.FORWARD.cross(Vector3(cos(a), sin(a), 0.0)), e.jaw + 0.03 * sin(now * 2.1 + i * 1.9))

func _up_fighter(e: Dictionary, dt: float, _s: bool) -> void:
	var g := ground(e.pos); e.flash = maxf(0.0, e.flash - dt * 5.0); var an := 0; var gun: bool = e.sub == "gunner"
	match e.state:
		"stagger": an = Figures.STAGGER
		"wind": an = Figures.AIM if gun else (Figures.WIND if e.kind == "enemy" else Figures.LIGHT)
		"walk", "fight", "idle", "": an = Figures.AIM if gun and e.spd < 0.4 else Figures.IDLE
	if e.kind == "enemy" and e.get("ls", "") == "wind" and e.state == "walk": e.swing = 0.3
	e.ls = e.state; e.swing = maxf(0.0, e.get("swing", 0.0) - dt); if e.swing > 0.0 and not gun: an = Figures.LIGHT if e.sub != "champion" else Figures.HEAVY
	w.figs.nat.put(e.fig, Vector3(e.pos.x, g, e.pos.y), e.yaw, _watch(e), an, e.spd, 0.0, 2 if gun else 1, float(e.house + 1) if e.kind == "enemy" else 0.0, e.flash)
	if e.get("shield"): e.shield.position = Vector3(e.pos.x, g + 1.0, e.pos.y); e.shield.visible = e.state != "stagger"; e.shield.material_override.set_shader_parameter("power", 0.35 + e.flash * 2.0)
## Heads follow you when you come close.
func _watch(e: Dictionary) -> float: var d: Vector2 = w.player.p2() - e.pos; return atan2(-d.x, -d.y) if d.length_squared() < 500.0 and not w.player.dead else float(e.yaw)
## Prints, dust and sound exactly where and when a foot comes down.
func footfalls() -> void:
	var a: PackedFloat32Array = w.figs.nat.landed(); var cam: Vector3 = w.cam_pos()
	for i in range(0, a.size(), 7): var p := Vector3(a[i + 1], a[i + 2], a[i + 3]); if p.distance_squared_to(cam) < 4900.0: w.foot(p, a[i + 4], a[i + 5], a[i + 6] > 0.5)

func _up_person(id: int, p: Dictionary, dt: float) -> void:
	var me: bool = id == w.my_id; var pl = w.player
	if me and not pl.puppet: p.vehicle = pl.vehicle; p.worm = pl.worm; p.dead = pl.dead
	if me: p.pos = pl.pos; p.yaw = pl.body_yaw; p.pitch = pl.pitch; p.look = pl.yaw if not pl.puppet else pl.body_yaw; p.anim = pl.anim; p.spd = pl.ground_speed; p.vel = pl.vel
	else:
		var o: Vector3 = p.pos; p.track.play(dt); p.pos = p.track.pos; p.yaw = p.track.yaw; p.spd = lerpf(p.spd, minf(Vector2(p.pos.x - o.x, p.pos.z - o.z).length() / maxf(dt, 0.001), 14.0), 1.0 - exp(-dt * 8.0))
	var at: Vector3 = p.pos; var an: int = p.anim & 31; var wp: int = p.anim >> 5; var hide: bool = p.vehicle != 0
	if p.worm and view.has(p.worm): var e: Dictionary = view[p.worm]; at = seat(e); p.yaw = e.yaw; an = Figures.RIDE; p.spd = 0.0
	if p.dead: an = Figures.DEAD
	w.figs.nat.put(p.fig, at if not hide else Vector3(0, -500, 0), p.yaw, p.look, an, p.spd, p.pitch, wp, 0.0, 0.0)
	if me: w.figs.nat.eyes(p.fig, pl.inside() and pl._in > 0.5, pl.yaw, pl.pitch)
	if p.sh and not hide: if p.shield == null: p.shield = _bubble(Color(0.25, 0.6, 1.0))
	if p.shield: p.shield.visible = p.sh and not hide and not (me and pl._in > 0.5); p.shield.position = at + Vector3.UP
	p.at = at
func seat(e: Dictionary) -> Vector3: return e.seat if e.has("seat") else (e.get("head", Vector3.ZERO) as Vector3) - Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * 9.0 + Vector3.UP * WR * 0.97
