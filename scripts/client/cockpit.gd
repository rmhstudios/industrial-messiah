class_name Cockpit
extends Node3D
## The inside of whatever you drive, or the back of what you fly, seen from the seat. Only a picture and a camera: nothing here changes how a machine moves.
## All interiors stand ready behind the loading cover (models cab_* in tools/blender/models.py), the one you sit in is shown.
## It hangs on the hull. The hull leaves out the piece that is in its place, the rest of it is what you see through the glass.

## at: floor of the cab on the hull. eye: over that floor. cut: what the hull leaves out, two corners in its own space. wheel: axis of the steering wheel. follow: how much
## of the hull's nod and roll the head takes along. dust: from how far away clouds are drawn, so that none drifts through the cab. lamp: where the roof lamp hangs, how far it shines, how bright.
const CABS := {
	harvester = {at = Vector3(0, 3.77, -2.5), eye = Vector3(0, 1.18, 0), cut = [Vector3(-1.6, 3.7, -3.9), Vector3(1.6, 5.75, -0.9)], wheel = Vector3.BACK, follow = Vector2(0.9, 0.85), dust = 1.6, lamp = [Vector3(0.1, 1.42, -0.1), 2.6, 0.55], peer = 0.05, top = 9.5},
	behemoth = {at = Vector3(0, 5.9, -28.9), eye = Vector3(0, 1.62, 0), cut = [Vector3(-2.5, 5.75, -31.5), Vector3(2.5, 8.3, -26.0)], wheel = Vector3(0, 0.471, 0.882), follow = Vector2(0.9, 0.9), dust = 2.4, lamp = [Vector3(0.3, 1.95, 0.3), 4.5, 1.3], peer = 0.12, top = 3.6},
	leviathan = {at = Vector3(0, 9.3, -11.3), eye = Vector3(0, 1.62, 0), cut = [Vector3(-4.8, 8.95, -13.25), Vector3(4.8, 13.2, -3.0)], wheel = Vector3(0, 0.908, 0.419), follow = Vector2(0.9, 0.9), dust = 2.4, lamp = [Vector3(0.6, 2.1, 0.4), 6.0, 1.5], peer = 0.12, top = 5.0},
	thopter = {at = Vector3(0, 1.3, 2.14), eye = Vector3(0, 2.20, -2.34), cut = [Vector3(-2.0, 1.6, -3.4), Vector3(2.0, 5.4, 2.4)], wheel = Vector3.BACK, follow = Vector2(0.35, 0.55), dust = 3.0, lamp = [Vector3(0, 2.05, -2.75), 1.6, 0.16], peer = 0.10, top = 46.0},
	dove = {at = Vector3.ZERO, eye = Vector3(0, 3.86, -0.16), cut = [Vector3(-0.42, 2.62, -1.35), Vector3(0.42, 3.5, -0.45)], wheel = Vector3.BACK, follow = Vector2(0.45, 0.6), dust = 3.0, lamp = [Vector3(0, 3.9, -0.4), 1.4, 0.10], peer = 0.16, top = 40.0},
	eagle = {at = Vector3.ZERO, eye = Vector3(0, 5.05, -1.07), cut = [Vector3(-0.42, 3.82, -2.4), Vector3(0.42, 4.75, -1.4)], wheel = Vector3.BACK, follow = Vector2(0.45, 0.6), dust = 4.0, lamp = [Vector3(0, 5.1, -1.3), 1.4, 0.10], peer = 0.16, top = 75.0},
	airlifter = {at = Vector3(0, -5, 0), eye = Vector3(0, 4.70, -25.0), cut = [Vector3(-4.2, -3.6, -25.75), Vector3(4.2, 2.7, -17.55)], wheel = Vector3(0, 0.431, 0.902), follow = Vector2(0.35, 0.55), dust = 7.0, lamp = [Vector3(0, 4.9, -24.7), 3.2, 0.4], peer = 0.34, top = 38.0}}
const RED := 0.66   ## how far a needle shakes along with the engine at full load, in degrees
const LINE := 72; const RATE := 16.0   ## readings on the paper, and how many a second

var w; var p; var on := false; var kind := ""; var eye := Transform3D.IDENTITY   ## p: the player. eye: where the head is, for tests
var _cab: Node3D; var _part := {}; var _cabs := {}; var _cuts := {}; var _body: MeshInstance3D; var _id := 0; var _x := {}; var _t := 0.0; var _lamp := OmniLight3D.new(); var _lid := ColorRect.new(); var _shut := 0.0
var _new := true; var _dt := 0.0; var _hy := 0.0; var _was := Vector3.ZERO; var _v := Vector3.ZERO; var _tip := Vector2.ZERO; var _lean := Vector3.ZERO; var _bob := Vector2.ZERO; var _bobv := Vector2.ZERO; var _spin := 0.0
var _line := PackedFloat32Array(); var _turn := 0.0; var _n := 0

func _ready() -> void:
	for k in CABS:
		var c := Mats.node("cab_" + k); c.visible = false; add_child(c); _cabs[k] = c; var cut := []; var hull: Mesh = _hull_mesh(k); for i in hull.get_surface_count(): var m: ShaderMaterial = hull.surface_get_material(i).duplicate(); m.shader = load("res://shaders/surf_cut.gdshader"); m.set_shader_parameter("cut_lo", CABS[k].cut[0]); m.set_shader_parameter("cut_hi", CABS[k].cut[1]); cut.append(m)
		_cuts[k] = cut; for q in ["panes", "tubes"]: if c.has_node(q): c.get_node(q).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.get_node(q).layers = 2   # the lamp inside does not light up the dust on the glass
	_lamp.light_color = Color(1.0, 0.74, 0.46); _lamp.visible = false; _lamp.shadow_enabled = false; _lamp.light_cull_mask = 1; _lamp.omni_attenuation = 1.1; _lamp.light_specular = 0.4; add_child(_lamp); _line.resize(LINE)
	var l := CanvasLayer.new(); l.layer = 0; add_child(l); _lid.color = Color(0.012, 0.009, 0.007); _lid.set_anchors_preset(Control.PRESET_FULL_RECT); _lid.mouse_filter = Control.MOUSE_FILTER_IGNORE; _lid.visible = false; l.add_child(_lid)
static func _hull_mesh(k: String) -> Mesh: return Mats.model(k).filter(func(q): return q.name == "body")[0].mesh
## Hulls with a piece missing, for the loading cover. The interiors are models like all others and get there by themselves.
func rehearse(to: Node3D) -> void:
	for k in CABS: var m := MeshInstance3D.new(); m.mesh = _hull_mesh(k); m.scale = Vector3.ONE * 0.01; to.add_child(m); for i in _cuts[k].size(): m.set_surface_override_material(i, _cuts[k][i])

static func which(e: Dictionary) -> String: return e.sub if e.get("sub", "") in Data.GIANTS else e.get("kind", "")
## Runs instead of the camera behind the machine. False: nobody sits here, or he looks from outside.
func look(dt: float) -> bool:
	var e: Dictionary = w.ents.view.get(p.vehicle, {}); var want: bool = p.vehicle != 0 and CABS.has(which(e)) and Settings.v.cab and not p.overview and not p.dead and not p.puppet
	if want != on or want and e.id != _id: leave(); if want: _enter(e)
	_shut = maxf(0.0, _shut - dt / 0.28); _lid.visible = _shut > 0.0; _lid.color.a = smoothstep(0.0, 1.0, _shut)
	if not on: return false
	var c: Dictionary = CABS[kind]; _t += dt; var hull: Transform3D = e.node.global_transform.orthonormalized(); var hy := hull.basis.get_euler().y
	if _new: _hy = hy; _was = hull.origin; _v = Vector3.ZERO; _dt = dt
	if e.kind == "harvester": p.yaw = wrapf(p.yaw + angle_difference(_hy, hy), -PI, PI)   # you turn with the machine, unlike in the air, where it turns after your eyes
	_spin = lerpf(_spin, angle_difference(_hy, hy) / maxf(_dt, 0.001), 1.0 - exp(-dt * 6.0)); _hy = hy
	# the machine moved by what the last frame decided, so that frame's length tells how fast
	var go := (hull.origin - _was) / maxf(_dt, 0.001); if go.length() > 120.0: go = _v   # it was set down elsewhere: an eagle that stoops makes 75
	_was = hull.origin; _dt = dt; if _new: _v = go
	var push := hull.basis.inverse() * (go - _v); _v = _v.lerp(go, 1.0 - exp(-dt * 5.0)); var level := Basis(Vector3.UP, hy); var tilt := (level.inverse() * hull.basis).orthonormalized(); var tip := tilt.get_euler(); var to := Vector2(tip.x * c.follow.x, tip.z * c.follow.y)
	_tip = to if _new else _tip.lerp(to, 1.0 - exp(-dt * 8.0)); var calm: float = Settings.v.shake; var lean := Vector3(clampf(-push.x * 0.004, -0.016, 0.016), clampf(-push.y * 0.004, -0.014, 0.014), clampf(-push.z * 0.004, -0.02, 0.02)) * calm; _lean = Vector3.ZERO if _new else _lean.lerp(lean, 1.0 - exp(-dt * 6.0))
	var turn := Basis.from_euler(Vector3(p.pitch, angle_difference(hy, p.yaw), 0)); var neck := Vector3(0, 0.09, -0.10); var at: Vector3 = c.eye + _lean + turn * neck - neck + Vector3(0, -0.4, -1.0) * c.peer * smoothstep(0.55, 1.35, -p.pitch)
	var sh: float = p.trauma * p.trauma * calm * 0.45; var shake := Vector3(sin(_t * 23.0) * 0.022, sin(_t * 19.0 + 2.0) * 0.022, sin(_t * 15.0) * 0.03) * sh
	eye = Transform3D(level * Basis.from_euler(Vector3(_tip.x, 0, _tip.y)) * turn * Basis.from_euler(shake + Vector3(0, 0, _lean.x * -0.35)), hull * (c.at + at))
	_values(e, dt, push); var strain: float = _x.power.x; global_transform = Transform3D(hull.basis, hull * (c.at + Vector3(sin(_t * 13.7), sin(_t * 17.3 + 1.0), sin(_t * 11.1)) * 0.0011 * calm * (0.25 + strain)))
	_move(tilt, hy, dt, push); _new = false; var cam: Camera3D = p.cam; cam.near = 0.035; cam.global_transform = eye; var fov: float = p.view.fov + minf(absf(p.vspd), 75.0) * 0.10; cam.fov = fov if _shut > 0.9 else lerpf(cam.fov, fov, 1.0 - exp(-dt * 5.0)); cam.far = Settings.v.view * 1.6 + 400.0
	var night: float = 1.0 - smoothstep(0.05, 0.45, w.sky.sun_dir().y); _lamp.light_energy = c.lamp[2] * lerpf(0.4, 0.8, night)   # by day it stands for the light that comes back from the sand
	return true

func _enter(e: Dictionary) -> void:
	kind = which(e); on = true; _id = e.id; _new = true; _shut = 1.0; _cab = _cabs[kind]; _cab.visible = true; _x = {}; _part = {}; _bob = Vector2.ZERO; _bobv = Vector2.ZERO
	for m in _cab.get_children(): _part[String(m.name)] = m; if not m.has_meta("rest"): m.set_meta("rest", m.transform)
	_body = (e.node.body if e.node is Lifter else e.node).get_node("body"); for i in _cuts[kind].size(): _body.set_surface_override_material(i, _cuts[kind][i])
	var l: Array = CABS[kind].lamp; _lamp.position = l[0]; _lamp.omni_range = l[1]; _lamp.visible = true; _clouds(CABS[kind].dust)
	if _part.has("paper"): Mats.slot("paper").set_shader_parameter("half_w", _part.paper.get_aabb().size.x * 0.5)
func leave() -> void:
	if not on: return
	on = false; _shut = 1.0; _cab.visible = false; _lamp.visible = false; _clouds(0.4); if is_instance_valid(_body): for i in _body.get_surface_override_material_count(): _body.set_surface_override_material(i, null)
	p.view.own_blend = float(p.vehicle == 0 and p.view.first_person); p.camera.eye = Vector3.UP * 1.55
func _clouds(near: float) -> void: for k in ["soft", "thin", "smoke", "spice"]: w.fx.dust_for[k].set_shader_parameter("near", near)

## What the glasses should show and where the levers should stand.
func _values(e: Dictionary, dt: float, push: Vector3) -> void:
	var c: Dictionary = CABS[kind]; var st: float = p.riding.helm.x; var th: float = p.riding.helm.y; var up: float = p.riding.helm.z; var air: bool = e.kind in Data.FLIES; var top: float = c.top if e.kind != "harvester" or Data.GIANTS.has(e.sub) or not p.dig else 9.5; if e.kind == "harvester" and e.sub == "": top *= w.gift("drive")
	var g: Dictionary = w.ents.view.get(int(e.hopper), {}) if e.kind == "airlifter" else {}
	var by: Dictionary = g if g else e; var cap: float = (Data.GIANTS[by.sub] if Data.GIANTS.has(by.sub) else Data.HARVESTER[2 if w.st.techs.has("harvester3") else (1 if w.st.techs.has("harvester2") else 0)]).cap if by.kind == "harvester" else 1.0; var full: float = clampf(by.hopper / cap, 0.0, 1.0) if by.kind == "harvester" else 0.0; var nose: Vector2 = p.vpos + Vector2(-sin(p.vyaw), -cos(p.vyaw)) * (Data.GIANTS[e.sub].half.y - 6.0 if Data.GIANTS.has(e.sub) else 5.0)
	var near := 0.0; for o in w.ents.view.values(): if o.kind == "worm" and not Brood.ours(o.sub) and o.state != "pen": near = maxf(near, 1.0 - o.pos.distance_to(p.vpos) / (520.0 if o.sub == "old" else 340.0))
	var work := clampf(absf(th) * 0.45 + float(p.dig) * 0.35 + absf(p.vspd) / c.top * 0.15 + (up * 0.25 + 0.3 if air else 0.08) + (0.15 if g else 0.0), 0.0, 1.0); var high: float = hull_high(e)
	var v := {breath = e.get("breath", 1.0), speed = clampf(absf(p.vspd) / top, 0.0, 1.05), power = work, hull = clampf(e.hp, 0.0, 1.0), spice = w.spice.nat.rich_at(nose) if not air else 0.0, alt = clampf(high / 160.0, 0.0, 1.05), climb = clampf(0.5 + (_v.y if air else 0.0) / 36.0, -0.02, 1.02), load = (0.25 + 0.6 * full + 0.1 * float(p.dig) if e.kind != "airlifter" else (e.get("dock", 0.0) * (0.55 + 0.35 * full))),
		hold = full, left = clampf(th - st * 0.8, -1.0, 1.0), right = clampf(th + st * 0.8, -1.0, 1.0), throttle = th, steer = st, lift = up, dig = 1.0 if p.dig else -1.0, hook = 1.0 if g else -1.0, stick_x = st, stick_y = th, go = maxf(th, 0.0), back = maxf(-th, 0.0)}
	if air: v.steer = clampf(_spin * 0.9 + st * 0.4, -1.0, 1.0); v.go = clampf(-_spin, 0.0, 1.0); v.back = clampf(_spin, 0.0, 1.0)
	for i in 4: v["engine%d" % i] = clampf(work * 1.6 - 0.8, -1.0, 1.0)
	for k in v:
		if _new or not _x.has(k): _x[k] = Vector2(v[k], 0.0); continue
		var lever: bool = k in ["left", "right", "throttle", "steer", "lift", "dig", "hook", "stick_x", "stick_y", "go", "back"] or k.begins_with("engine"); _x[k] = spring(_x[k], v[k], (15.0 if lever else 8.5) if k != "steer" else 7.5, 0.80 if lever else 0.52, dt) if k not in ["hold", "breath"] else Vector2(lerpf(_x[k].x, v[k], 1.0 - exp(-dt * 2.0)), 0.0)
	# the pen: what comes through the ground, and what the machine does itself
	_turn += dt * RATE; while _turn >= 1.0:
		_turn -= 1.0; _n += 1; var a := near * near * 0.85 + work * 0.05 + minf(push.length() * 0.06, 0.25); var y := sin(_n * 2.41) * 0.62 + sin(_n * 1.13 + 0.7) * 0.38 * sin(_n * 0.19); _line = _line.slice(0, LINE - 1); _line.insert(0, clampf(y * a, -0.92, 0.92))
		Mats.slot("paper").set_shader_parameter("line", _line)
func hull_high(e: Dictionary) -> float: return maxf(0.0, e.get("yy", e.node.position.y) - w.terrain.height(e.pos.x, e.pos.y)) if e.kind in Data.FLIES else 0.0
## A needle or lever on a spring, in small steps, so that it swings the same at any frame rate. x: where it is, y: how fast it goes.
static func spring(s: Vector2, to: float, hz: float, damp: float, dt: float) -> Vector2:
	var n := maxi(1, ceili(dt / 0.006)); var h := dt / n
	for i in n: s.y += ((to - s.x) * hz * hz - s.y * 2.0 * damp * hz) * h; s.x += s.y * h
	return s

func _move(tilt: Basis, hy: float, dt: float, push: Vector3) -> void:
	var c: Dictionary = CABS[kind]; var focus: Vector3 = c.eye + Vector3(0, 0, 1.1); var buzz: float = _x.power.x
	for k: String in _part:
		var m: MeshInstance3D = _part[k]; var rest: Transform3D = m.get_meta("rest"); var id := k.substr(2)
		match k.get_slice("_", 0):
			"n": var f := (focus - rest.origin).normalized(); m.basis = Basis(f, -deg_to_rad(lerpf(-135.0, 135.0, _x[id].x) + sin(_t * 21.0 + rest.origin.x * 40.0) * RED * buzz))
			"l":
				var r := 0.0
				match id:
					"left", "right": r = -0.28 * _x[id].x
					"stick": m.basis = Basis.from_euler(Vector3(-0.20 * _x.stick_y.x, 0, 0.22 * _x.stick_x.x))
					"lift": r = 0.24 * _x.lift.x
					"throttle": r = -0.62 * _x.throttle.x
					"dig", "hook": r = -0.42 * _x[id].x
					_: r = -0.45 * _x[id].x
				if id != "stick": m.basis = Basis(Vector3.RIGHT, r)
			"w": m.basis = Basis(c.wheel, _x.steer.x * (0.95 if kind != "airlifter" else 0.7))
			"p": m.basis = Basis(Vector3.RIGHT, -0.30 * _x["go" if id == "r" else "back"].x)
	for k in ["f_hold", "f_hold2", "f_hold3", "f_breath"]:
		if not _part.has(k): continue
		var q: float = _x.breath.x if k == "f_breath" else _x.hold.x; var parts := 3.0 if _part.has("f_hold3") else (2.0 if _part.has("f_hold2") else 1.0); if k.begins_with("f_hold"): q = clampf(q * parts - (0.0 if k == "f_hold" else float(k.right(1)) - 1.0), 0.0, 1.0)
		_part[k].visible = q > 0.004; _part[k].basis = Basis.from_scale(Vector3(1, maxf(q, 0.004), 1))
	if _part.has("ball"): _part.ball.basis = tilt.inverse()
	if _part.has("card"): _part.card.basis = Basis(Vector3.UP, -hy)
	if _part.has("pen"): var s: ShaderMaterial = Mats.slot("paper"); s.set_shader_parameter("turned", _turn); s.set_shader_parameter("rolled", fmod(_n + _turn, 8.0)); _part.pen.position.x = _part.pen.get_meta("rest").origin.x + lerpf(_line[1], _line[0], _turn) * _part.paper.get_aabb().size.x * 0.5
	if _part.has("bob"):   # hangs plumb, swings on when the machine turns or brakes
		var down := tilt.inverse() * Vector3.DOWN; var to := Vector2(clampf(down.x - push.x * 0.05, -0.8, 0.8), clampf(down.z - push.z * 0.05, -0.8, 0.8)); var a := spring(Vector2(_bob.x, _bobv.x), to.x, 7.0, 0.13, dt); var b := spring(Vector2(_bob.y, _bobv.y), to.y, 7.0, 0.13, dt); _bob = Vector2(a.x, b.x); _bobv = Vector2(a.y, b.y); _part.bob.basis = Basis(Quaternion(Vector3.DOWN, Vector3(_bob.x, -1.0, _bob.y).normalized()))
