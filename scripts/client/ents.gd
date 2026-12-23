class_name EntView
extends Node3D
## Harvesters, ornithopters, worms, raiders, guards and other players, smoothed between 10 Hz snapshots.

const SEGS := 24; const WS := 1.75; const GAP := 3.3 * WS; const WR := 3.05 * WS
var w; var view := {}; var people := {}; var worm_mm: MultiMeshInstance3D; var _worms := 0; var worm_xf: Array[Transform3D] = []; var stamp_t := 0.0; var corpses: Array = []; var local_vehicle := 0; var now := 0.0; var interval := 0.1; var _last := 0.0

func _ready() -> void:
	worm_mm = Mats.multi(Mats.model("worm_seg")[0].mesh, SEGS * 8); worm_mm.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 300, 2400)); add_child(worm_mm)

func snapshot(es: Array, ps: Array) -> void:
	interval = lerpf(interval, clampf(now - _last, 0.05, 0.3), 0.2); _last = now; var seen := {}
	for a in es:
		var id: int = a[0]; seen[id] = true; var e: Dictionary = view.get(id, {})
		if e.is_empty(): e = _make(a); view[id] = e
		e.pa = e.pos if e.has("pos") else Vector2(a[3], a[4]); e.pb = Vector2(a[3], a[4]); e.ya = e.get("yaw", a[5]); e.yb = a[5]; e.st = now; e.hp = a[8]; e.driver = a[9]; e.hopper = a[10]; e.x = a[11]; e.flag = a[12]; e.auto = a[14]
		if e.state != a[6]: e.state = a[6]; e.t = a[7]
	for id in view.keys(): if not seen.has(id): _drop(view[id]); view.erase(id)
	seen = {}
	for a in ps:
		var id: int = a[0]; seen[id] = true; var p: Dictionary = people.get(id, {})
		if p.is_empty(): p = {fig = w.figs.nat.spawn(0, 1.0), pos = a[1], yaw = a[2], step = 0.0, shield = null, spd = 0.0, vel = Vector3.ZERO, tag = null}; people[id] = p
		p.pa = p.pos; p.pb = a[1]; p.ya = p.yaw; p.yb = a[2]; p.st = now; p.pitch = a[3]; p.anim = a[4]; p.vehicle = a[5]; p.worm = a[6]; p.dead = a[7]; p.sh = a[8]
	for id in people.keys(): if not seen.has(id): w.figs.nat.release(people[id].fig); if people[id].shield: people[id].shield.queue_free()
	for id in people.keys(): if not seen.has(id): people.erase(id)

func _make(a: Array) -> Dictionary:
	var e := {id = a[0], kind = a[1], sub = a[2], state = "", t = 0.0, pos = Vector2(a[3], a[4]), yaw = a[5], house = a[13], fig = -1, step = 0.0, flash = 0.0, spd = 0.0, node = null}
	match e.kind:
		"harvester": _harvester(e)
		"thopter": e.node = Mats.node("thopter"); add_child(e.node); e.dust = w.fx.emitter("soft", 50, w.fx.proc(1.8, 1.4, Vector2(3, 8), Vector3(0, 0.1, 0), 88.0, Vector3(2, 0.1, 2), Vector3.ZERO, 2.4), 1.8); add_child(e.dust); e.dust.emitting = false
		"worm":
			e.node = Mats.node("worm_head"); add_child(e.node); e.trail = []; e.y3 = -30.0; e.dust = w.fx.emitter("soft", 130, w.fx.proc(4.5, 4.2, Vector2(1.5, 6), Vector3.UP, 70.0, Vector3(5, 0.4, 5), Vector3(0.7, -0.5, 0.4), 2.4), 4.5); e.dust.visibility_aabb = AABB(Vector3(-90, -10, -90), Vector3(180, 60, 180)); add_child(e.dust)
			e.mound = MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 1; s.height = 2; s.radial_segments = 40; s.rings = 20; e.mound.mesh = s; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.79, 0.62, 0.45); m.roughness = 1.0; m.proximity_fade_enabled = false; e.mound.material_override = w.tv.mat; add_child(e.mound)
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
func _drop(e: Dictionary) -> void:
	for k in ["node", "dust", "mound", "shield", "lift"]: if e.get(k): e[k].queue_free()
	if e.fig >= 0: w.figs.nat.release(e.fig)
func died(id: int, sub: String, pos: Vector3, yaw: float) -> void:
	var f: int = w.figs.nat.spawn(Figures.KIND.get(sub, 0), 1.18 if sub == "champion" else 1.0); if f >= 0: corpses.append([f, pos, yaw, 6.0, view.get(id, {}).get("house", 0)])
	if corpses.size() > 14: w.figs.nat.release(corpses[0][0]); corpses.pop_front()

func ground(p: Vector2) -> float: return w.terrain.height(p.x, p.y)
func align(p: Vector2, yaw: float, span: float) -> Basis:
	var f := Vector2(-sin(yaw), -cos(yaw)); var r := Vector2(cos(yaw), -sin(yaw)); var a := ground(p + f * span); var b := ground(p - f * span); var c := ground(p + r * span * 0.6); var d := ground(p - r * span * 0.6)
	var fw := Vector3(f.x * span * 2.0, a - b, f.y * span * 2.0).normalized(); var ri := Vector3(r.x * span * 1.2, c - d, r.y * span * 1.2).normalized(); var up := ri.cross(fw).normalized(); return Basis(fw.cross(up).normalized(), up, -fw)

func update(dt: float) -> void:
	now += dt; stamp_t += dt; var stamping := stamp_t > 0.12; if stamping: stamp_t = 0.0
	_worms = 0; worm_xf.clear(); var night: float = 1.0 - smoothstep(0.0, 0.25, w.sky.sun_dir().y); var rum := Vector4.ZERO; var cam: Vector3 = w.cam_pos()
	for e in view.values():
		var k := clampf((now - e.st) / interval, 0.0, 1.25); var old: Vector2 = e.pos; if e.id != local_vehicle: e.pos = (e.pa as Vector2).lerp(e.pb, k); e.yaw = lerp_angle(e.ya, e.yb, minf(k, 1.0))
		e.t += dt; e.spd = lerpf(e.spd, minf((e.pos - old).length() / maxf(dt, 0.001), 40.0), 1.0 - exp(-dt * 8.0))
		match e.kind:
			"harvester":
				_up_harvester(e, dt, night, stamping); var d: float = cam.distance_to(e.node.position); var s := (0.9 if e.flag else (0.35 if e.spd > 1.0 else 0.0)) * (1.0 - d / 60.0); if s > rum.w: rum = Vector4(e.node.position.x, e.node.position.y, e.node.position.z, s)
			"thopter": _up_thopter(e, dt)
			"worm": _up_worm(e, dt, stamping)
			_: _up_fighter(e, dt, stamping)
	worm_mm.multimesh.visible_instance_count = _worms; RenderingServer.global_shader_parameter_set("rumble", rum)
	for id in people: _up_person(id, people[id], dt)
	for i in range(corpses.size() - 1, -1, -1):
		var c: Array = corpses[i]; c[3] -= dt; w.figs.nat.put(c[0], c[1] - Vector3.UP * maxf(0.0, 1.5 - c[3]) * 0.4, c[2], Figures.DEAD, 0.0, 0.0, 0, c[4] + 1.0, 0.0); if c[3] <= 0.0: w.figs.nat.release(c[0]); corpses.remove_at(i)

func _up_harvester(e: Dictionary, dt: float, night: float, stamping: bool) -> void:
	var lift := 0.0; if e.x > 0.0: lift = sin(clampf(e.x, 0.0, 1.0) * PI) * 34.0
	var g := ground(e.pos); e.node.position = Vector3(e.pos.x, g + lift + sin(now * 23.0) * 0.012 * (1.0 if e.flag else 0.3), e.pos.y); var b := align(e.pos, e.yaw, 3.6) if lift < 0.5 else Basis(Vector3.UP, e.yaw); e.node.basis = e.node.basis.orthonormalized().slerp(b, 1.0 - exp(-dt * 6.0))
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

func _up_thopter(e: Dictionary, dt: float) -> void:
	var g := ground(e.pos); var y := maxf(g + 0.05, e.x if e.driver else g + 0.05); e.yy = lerpf(e.get("yy", y), y, 1.0 - exp(-dt * 9.0)); e.node.position = Vector3(e.pos.x, e.yy, e.pos.y); var up: bool = e.driver != 0
	e.power = move_toward(e.get("power", 0.0), 1.0 if up else 0.0, dt * 0.7); var v: float = e.spd / 45.0; e.roll = lerpf(e.get("roll", 0.0), clampf(angle_difference(e.get("ly", e.yaw), e.yaw) / maxf(dt, 0.001) * 0.35, -0.6, 0.6), dt * 3.0); e.ly = e.yaw
	e.node.basis = Basis.from_euler(Vector3(-v * 0.30, e.yaw, e.roll)); var beat := now * 62.0
	for i in 4: for s in [["L", -1.0], ["R", 1.0]]: var n: Node3D = e.node.get_node("wing%d%s" % [i, s[0]]); n.rotation = Vector3(0, 0, s[1] * (sin(beat + i * 1.7) * 0.30 * e.power - (1.0 - e.power) * 0.12)); n.rotation.y = s[1] * (1.0 - e.power) * 0.35
	e.dust.emitting = up and e.yy - g < 14.0 and e.power > 0.5 and not w.terrain.is_rock(e.pos.x, e.pos.y); e.dust.position = Vector3(e.pos.x, g + 0.2, e.pos.y)

func _up_worm(e: Dictionary, dt: float, stamping: bool) -> void:
	var g := ground(e.pos); var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); var p := Vector3(e.pos.x, g, e.pos.y); var y := -WR * 1.5; var look := f; var t: float = e.t
	match e.state:
		"approach": y = -WR * 1.55
		"emerge":
			if t < 1.4: y = lerpf(-30.0, 21.0, 1.0 - pow(1.0 - t / 1.4, 2.2)); look = (Vector3.UP * 3.0 + f * 0.25).normalized()
			elif t < 3.2: var q := (t - 1.4) / 1.8; y = 21.0 + sin(q * PI) * 2.0; look = (Vector3.UP * lerpf(1.6, -0.25, smoothstep(0.0, 0.7, q)) + f).normalized(); p += f * smoothstep(0.0, 1.0, q) * 9.0
			else: var q := clampf((t - 3.2) / 1.6, 0.0, 1.0); y = lerpf(21.0, WR * 0.45, q * q); look = (f + Vector3.UP * lerpf(-0.25, -0.75, sin(q * PI * 0.9))).normalized(); p += f * (9.0 + q * 7.0)
		"circle", "ride": y = WR * (0.55 if e.state == "circle" else 0.62) + sin(now * 0.9 + e.id) * 0.8; look = (f + Vector3.UP * cos(now * 0.9 + e.id) * 0.06).normalized()
		"leave": y = WR * 0.5 - t * 3.2; look = (f - Vector3.UP * 0.35).normalized()
	e.y3 = lerpf(e.y3, y, 1.0 - exp(-dt * (9.0 if e.state == "emerge" else 3.0))); var head := Vector3(p.x, g + e.y3, p.z); e.look = (e.get("look", look) as Vector3).slerp(look, 1.0 - exp(-dt * 5.0)).normalized()
	var up := Vector3.UP if absf(e.look.y) < 0.93 else -f; var bz: Vector3 = -e.look; var bx := up.cross(bz).normalized(); e.node.transform = Transform3D(Basis(bx, bz.cross(bx), bz).scaled(Vector3.ONE * WS), head); e.head = head
	var tr: Array = e.trail
	if tr.is_empty(): for i in 60: tr.append(head - (e.look if e.state != "emerge" else Vector3.UP) * i * 3.0)
	if tr[0].distance_to(head) > 1.4: tr.push_front(head)
	if tr.size() > 160: tr.resize(160)
	# older body settles into the sand so the tail reads as half buried
	var need := 5.0 * WS; var acc := 0.0; var prev := head; var idx := 0; var last := head
	for s in SEGS:
		while idx < tr.size() and acc + prev.distance_to(tr[idx]) < need: acc += prev.distance_to(tr[idx]); prev = tr[idx]; idx += 1
		if idx >= tr.size(): break
		var q: Vector3 = prev + (tr[idx] - prev).normalized() * (need - acc); var gg: float = w.terrain.height(q.x, q.z); if e.state != "approach": q.y = maxf(q.y, gg - WR * 1.2)
		q.y += sin(s * 0.55 - now * 1.7) * 0.7 * minf(1.0, s * 0.2); var dir := (last - q).normalized(); if dir.length() < 0.5: dir = e.look
		var u := Vector3.UP if absf(dir.y) < 0.93 else -f; var x := u.cross(-dir).normalized(); var taper := (1.0 - 0.72 * pow(maxf(0.0, (s - SEGS * 0.45) / (SEGS * 0.55)), 1.5)) * WS
		if _worms < SEGS * 8: worm_xf.append(Transform3D(Basis(x, (-dir).cross(x), -dir).scaled(Vector3.ONE * taper), q)); worm_mm.multimesh.set_instance_transform(_worms, worm_xf[-1]); worm_mm.multimesh.set_instance_custom_data(_worms, Color(0, 0, 0, 0)); _worms += 1
		last = q; need += GAP * taper / WS * 0.98
		if stamping and s % 3 == 0 and q.y - gg < WR: w.tv.scuff(q, 7.0, 0.20); if w.cam_pos().distance_to(q) < 80.0: w.tv.stamp(q, atan2(-dir.x, -dir.z), WR * 0.8, 3.0, 0.45, 0.25)
	var under: bool = e.state == "approach"; e.dust.position = Vector3(p.x, g + 0.5, p.z); e.dust.emitting = e.state in ["approach", "circle", "ride", "leave"]; e.mound.visible = under; e.mound.position = Vector3(p.x, g - 0.3, p.z); e.mound.scale = Vector3(7.5, 2.3 + sin(now * 5.0) * 0.25, 13.0); e.mound.rotation.y = e.yaw
	if stamping and under: w.tv.scuff(p, 9.0, 0.35); w.tv.stamp(p, e.yaw, 5.0, 4.0, -0.5, 0.0)
	var d: float = w.cam_pos().distance_to(p); if e.state != "leave" and d < 160.0: w.shake((1.0 - d / 160.0) * (0.5 if e.state != "emerge" else 1.6) * dt * 6.0)

func _up_fighter(e: Dictionary, dt: float, _s: bool) -> void:
	var g := ground(e.pos); e.flash = maxf(0.0, e.flash - dt * 5.0); var an := 0; var gun: bool = e.sub == "gunner"
	match e.state:
		"stagger": an = Figures.STAGGER
		"wind": an = Figures.AIM if gun else (Figures.WIND if e.kind == "enemy" else Figures.LIGHT)
		"walk", "fight", "idle", "": an = Figures.AIM if gun and e.spd < 0.4 else Figures.IDLE
	if e.kind == "enemy" and e.get("ls", "") == "wind" and e.state == "walk": e.swing = 0.3
	e.ls = e.state; e.swing = maxf(0.0, e.get("swing", 0.0) - dt); if e.swing > 0.0 and not gun: an = Figures.LIGHT if e.sub != "champion" else Figures.HEAVY
	w.figs.nat.put(e.fig, Vector3(e.pos.x, g, e.pos.y), e.yaw, an, e.spd, 0.0, 2 if gun else 1, float(e.house + 1) if e.kind == "enemy" else 0.0, e.flash); _steps(e, Vector3(e.pos.x, g, e.pos.y), e.yaw, dt, e.spd)
	if e.get("shield"): e.shield.position = Vector3(e.pos.x, g + 1.0, e.pos.y); e.shield.visible = e.state != "stagger"; e.shield.material_override.set_shader_parameter("power", 0.35 + e.flash * 2.0)
func _steps(e: Dictionary, p: Vector3, yaw: float, dt: float, spd: float) -> void:
	if spd < 0.4 or p.distance_squared_to(w.cam_pos()) > 4900.0: return
	e.step += spd * dt; var stride := 0.95 if spd < 4.0 else 1.35
	if e.step > stride:
		e.step = 0.0; e.side = -e.get("side", 1.0); var r: Vector3 = Vector3(cos(yaw), 0, -sin(yaw)) * 0.12 * e.side; w.foot(p + r, yaw, spd)

func _up_person(id: int, p: Dictionary, dt: float) -> void:
	var me: bool = id == w.my_id; var pl = w.player
	if me: p.pos = pl.pos; p.yaw = pl.body_yaw; p.pitch = pl.pitch; p.anim = pl.anim; p.spd = pl.ground_speed; p.vel = pl.vel
	else:
		var k := clampf((now - p.st) / interval, 0.0, 1.2); var o: Vector3 = p.pos; p.pos = (p.pa as Vector3).lerp(p.pb, k); p.yaw = lerp_angle(p.ya, p.yb, minf(k, 1.0)); p.spd = lerpf(p.spd, minf(Vector2(p.pos.x - o.x, p.pos.z - o.z).length() / maxf(dt, 0.001), 14.0), 1.0 - exp(-dt * 8.0))
	var at: Vector3 = p.pos; var an: int = p.anim & 31; var wp: int = p.anim >> 5; var hide: bool = p.vehicle != 0 or (me and pl.first_person and not p.worm)
	if p.worm and view.has(p.worm): var e: Dictionary = view[p.worm]; at = seat(e); p.yaw = e.yaw; an = Figures.RIDE; p.spd = 0.0
	if p.dead: an = Figures.DEAD
	w.figs.nat.put(p.fig, at if not hide else Vector3(0, -500, 0), p.yaw, an, p.spd, p.pitch, wp, 0.0, 0.0)
	if p.sh and not hide: if p.shield == null: p.shield = _bubble(Color(0.25, 0.6, 1.0))
	if p.shield: p.shield.visible = p.sh and not hide; p.shield.position = at + Vector3.UP
	if not hide and not p.worm and not p.dead and at.y < w.terrain.height(at.x, at.z) + 0.3 and an < 7: _steps(p, at, p.yaw, dt, p.spd)
	p.at = at
func seat(e: Dictionary) -> Vector3: return (e.get("head", Vector3.ZERO) as Vector3) - Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * 9.0 + Vector3.UP * WR * 0.97
