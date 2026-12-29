class_name Lifter
extends Node3D
## A flying crane that fetches a crawler: the airlifter for giants, the liftwing for harvesters. Only a picture, Sim decides when
## a crawler is in the air. Arms, claws and cables reach for numbers, see `hold`, so one machine can take hulls of any size.

## Where things hang on each model, right side, front is -Z. arm: length of thigh and shin. claw: its size. See crane_* in tools/blender/models.py.
const KIT := {
	airlifter = {pods = [Vector3(17.1, 0.35, -12.0), Vector3(17.1, 0.35, 12.0)], fans = [-3.45, 3.45], hips = [Vector3(4.2, -1.1, -15.0), Vector3(4.2, -1.1, 14.5)], arm = Vector2(7.5, 15.5), claw = 1.0, winch = [Vector3(3.1, -4.4, 1.4), Vector3(3.1, -4.4, 13.6)], spin = 11.0, hover = 6.4, gap = 17.0, far = 460.0, dust = 1.0},
	liftwing = {pods = [Vector3(4.85, 0.1, -0.1)], fans = [-1.25, 1.25], hips = [Vector3(1.0, -0.3, -2.5), Vector3(1.0, -0.3, 3.0)], arm = Vector2(2.6, 4.9), claw = 0.306, winch = [], spin = 17.0, hover = 1.2, gap = 6.0, far = 120.0, dust = 0.4}}
static var HOLD := {
	leviathan = hold(22.8, 6.16, 4.96, -9.76, 11.4, [Vector3(3.2, 11.8, 1.12), Vector3(3.2, 10.9, 10.88)]).merged({back = Vector2(4.5, 5.2), bite = [0.0, 0.62], size = 1.25}, true),
	perch = hold(14.4, 13.0, 0.2, -15.0, 14.5).merged({size = 1.25}, true),
	behemoth = hold(22.8, 11.4, 5.2, -12.0, 15.0, [Vector3(6.56, 14.6, 2.1), Vector3(3.6, 14.6, 11.1)]).merged({back = Vector2(11.8, 5.4), size = 1.25}, true),
	harvester = hold(9.3, 2.72, 2.95, -1.75, 3.75)}
## What an arm needs to know about a hull, in metres from the crawler's origin. high: how far above it the crane hangs. half: half the
## width where the claws bite. grip: height of the bite. front, back: along the hull, front is negative. lugs: eyes for the cables, right side. size: how much bigger the crane is for this hull, the rest is before that.
## Reach: half up to 16 and high - grip from 13 to 21 for the airlifter.
static func hold(high: float, half: float, grip: float, front: float, back: float, lugs := []) -> Dictionary: return {high = high, front = Vector2(half, grip), back = Vector2(half, grip), z = [front, back], lugs = lugs, bite = [0.0, 0.0]}

var kind := ""; var body: Node3D; var grab := {}; var total := 0.0; var off := 0.0   ## seconds since it let go
var _begin := Vector3.ZERO; var _way := Vector3.FORWARD; var _vel := Vector3.ZERO; var _pace := Vector3.ZERO; var _lean := 0.0; var _tilt := 0.0; var _roll := 0.0; var _spin := 0.0; var _yaw := 0.0; var _last := Transform3D.IDENTITY; var _dust: GPUParticles3D; var _lamp := SpotLight3D.new(); var _new := true; var _extra := Vector3.ZERO; var _since := 0.0; var _turn := 0.0

static func make(k: String, w) -> Lifter:
	var r := Lifter.new(); r.kind = k; r.name = k; r.visible = false; r.body = Mats.node(k); r.add_child(r.body); var s: float = KIT[k].dust
	r._dust = w.fx.emitter("soft", int(220 * s), w.fx.proc(3.4, 5.0 * s + 0.6, Vector2(7, 21) * (0.5 + 0.5 * s), Vector3(0, 0.12, 0), 86.0, Vector3(20, 0.3, 20) * s, Vector3(0.6, 0.5, 0.4), 2.6), 3.4); r._dust.visibility_aabb = AABB(Vector3(-90, -10, -90), Vector3(180, 60, 180)); r._dust.top_level = true; r._dust.emitting = false; r.add_child(r._dust)
	var l := r._lamp; l.rotation_degrees = Vector3(-78, 0, 0); l.position = Vector3(0, -4.2, -20.0) * minf(1.0, s * 0.8 + 0.2) * (1.0 if s == 1.0 else 0.5); l.spot_range = 80.0; l.spot_angle = 44.0; l.light_color = Color(1.0, 0.80, 0.54); l.spot_attenuation = 0.8; l.light_energy = 0.0; l.distance_fade_enabled = true; l.distance_fade_begin = 380.0; r.add_child(l); return r

## Replaces the single arm, claw, pod and fan of the model by as many as it carries.
static func dress(n: Node3D) -> void:
	var k: Dictionary = KIT[String(n.name)]; var one := {}
	for q in ["pod", "fan", "thigh", "shin", "claw", "thumb", "hook", "rope"]: if n.has_node(q): one[q] = n.get_node(q); n.remove_child(one[q])
	var add := func(part: String, id: String) -> void: var m: MeshInstance3D = one[part].duplicate(); m.name = part + id; m.set_meta("part", part); n.add_child(m)
	for s in ["L", "R"]:
		for i in k.pods.size(): add.call("pod", s + str(i)); for j in k.fans.size(): add.call("fan", "%s%d%d" % [s, i, j])
		for i in 2: for q in ["thigh", "shin", "claw", "thumb"]: add.call(q, s + str(i))
		for i in k.winch.size(): add.call("hook", s + str(i)); add.call("rope", s + str(i))
	for q in one.values(): q.free()
	pose(n, HOLD.leviathan if k.winch else HOLD.harvester, 1.0, 1.0, 1.0, 0.0, 0.0)

## reach 0 arms folded under the belly .. 1 spread around the hull. grip 0 open .. 1 shut. line 0 hooks wound up .. 1 on the lugs. tilt of the housings, spin of the fans in radians.
static func pose(n: Node3D, h: Dictionary, reach: float, grip: float, line: float, tilt: float, spin: float) -> void:
	var k: Dictionary = KIT[String(n.name).rstrip("0123456789")]; var c: float = k.claw
	for s in [-1.0, 1.0]:
		var id := "L" if s < 0.0 else "R"; var m := Vector3(s, 1, 1)
		var up: Node3D = n.get_node("wing" + id); up.basis = Basis(Vector3.BACK, s * (0.10 * sin(spin * 0.11) - 0.05 - 0.35 * absf(tilt)))   # beats slowly, lies lower the faster it goes
		for i in k.pods.size():
			var x := Transform3D(Basis(Vector3.RIGHT, tilt), k.pods[i] * m); n.get_node("pod%s%d" % [id, i]).transform = x
			for j in k.fans.size(): n.get_node("fan%s%d%d" % [id, i, j]).transform = x * Transform3D(Basis(Vector3.UP, (spin + i * 0.3) * (s if (i + j) % 2 else -s)), Vector3(0, 0, k.fans[j]))
		for i in 2:
			var hip: Vector3 = k.hips[i] * m; var at: Vector2 = h.back if i else h.front; var bite := Vector3(at.x * s, at.y - h.high, h.z[i]) + Vector3(1.7 * s, 1.7, 0) * c
			var tuck := hip + Vector3(1.9 * s, -4.6, -8.2 if i else 8.2) * c * (1.0 if c == 1.0 else 1.15); var wide := bite + Vector3(3.4 * s, 1.0, 0) * c; var to := tuck.lerp(wide, reach).lerp(bite, grip)
			var d := to - hip; var l := clampf(d.length(), absf(k.arm.y - k.arm.x) + 0.02, k.arm.x + k.arm.y - 0.02); var u := d.normalized(); var pole := Vector3(s, lerpf(0.1, 0.35, reach), 0.0); var out := (pole - u * pole.dot(u)).normalized()
			var p: float = (k.arm.x * k.arm.x + l * l - k.arm.y * k.arm.y) / (2.0 * l); var knee := hip + u * p + out * sqrt(maxf(0.0, k.arm.x * k.arm.x - p * p)); var foot := hip + u * l
			n.get_node("thigh%s%d" % [id, i]).transform = Transform3D(_along(knee - hip, Vector3(s, 0.3, 0)), hip); var shin := _along(foot - knee, Vector3(s, 0.3, 0)); n.get_node("shin%s%d" % [id, i]).transform = Transform3D(shin, knee)
			var hand := shin.slerp(Basis(Vector3(s, 0, 0), Vector3.UP, Vector3(0, 0, s)), smoothstep(0.3, 1.0, reach)); n.get_node("claw%s%d" % [id, i]).transform = Transform3D(hand, foot); n.get_node("thumb%s%d" % [id, i]).transform = Transform3D(hand * Basis(Vector3.BACK, lerpf(-1.15, h.bite[i], grip) + 0.5 * (1.0 - reach)), foot)
		for i in k.winch.size():
			var from: Vector3 = k.winch[i] * m; var eye: Vector3 = (h.lugs[i] - Vector3(0, h.high, 0)) * m if i < h.lugs.size() else from; var at := (from + Vector3.DOWN * 1.6).lerp(eye, line if i < h.lugs.size() else 0.0); var d := from - at - Vector3.UP * 1.3; var hook: Node3D = n.get_node("hook%s%d" % [id, i]); var rope: Node3D = n.get_node("rope%s%d" % [id, i])
			hook.position = at; var b := _along(-d, Vector3.RIGHT); rope.transform = Transform3D(Basis(b.x, b.y * maxf(d.length(), 0.05), b.z), from)
static func _along(d: Vector3, out: Vector3) -> Basis: var y := -d.normalized(); var x := (out - y * out.dot(y)).normalized(); return Basis(x, y, x.cross(y))

## Sent out: `left` seconds until it must have hooked on. Comes from the direction `way` lies, or from where it is if it is still leaving.
## dt: how long ago it was seen there.
func fetch(g: Dictionary, left: float, hull: Transform3D, way: Vector3, dt: float) -> void:
	var k: Dictionary = KIT[kind]; var dock: Vector3 = hull.origin + Vector3.UP * g.high * g.get("size", 1.0); body.scale = Vector3.ONE * g.get("size", 1.0); var f := way.normalized() if way.length() > 1.0 else hull.basis.z
	if _new: _begin = f * minf(k.far, 55.0 * left) + Vector3.UP * (k.far * 0.16); position = dock + _begin; _yaw = atan2(f.x, f.z); _vel = Vector3.ZERO; _turn = 0.0; _extra = Vector3.ZERO
	else: _begin = position - dock; left += dt; _extra = _pace + (_begin * 1.5 - Vector3.UP * 2.0 * k.gap) / maxf(left - k.hover, 1.0)   # it was still leaving: swings round from the speed it has, less what the way in `fly` begins with
	_since = 0.0; grab = g; total = left; off = 0.0; _way = f; visible = true; _new = false
## left > 0: on its way. held: carries the hull. Otherwise it lets go and leaves; false once it is gone.
func fly(dt: float, left: float, held: bool, hull: Transform3D, ground: float, sand: bool, night: float) -> bool:
	var k: Dictionary = KIT[kind]; var hov: float = k.hover; var was := position; var level := hull.basis.get_euler().y; var reach := 1.0; var grip := 1.0; var line := 1.0; var turn := level; var at: Vector3 = hull.origin + hull.basis.y * grab.high * grab.get("size", 1.0); var on := 1.0
	if held: _last = Transform3D(hull.basis, at)
	elif left > 0.0:
		var u := clampf((left - hov) / maxf(total - hov, 0.1), 0.0, 1.0); var drop := smoothstep(0.28, 0.85, left / hov) * float(k.gap); on = 1.0 - smoothstep(0.02, 0.3, left / hov); grip = on; line = 1.0 - smoothstep(0.12, 0.75, left / hov); reach = 1.0 - smoothstep(0.8, 1.7, left / hov)
		_since += dt; at += _extra * _since * exp(-_since * 0.9) * (1.0 - on)
		at += _begin * u * u * (1.5 - 0.5 * u) + Vector3.UP * drop * (1.0 - u * u) + Vector3(sin(left * 0.9), sin(left * 1.7) * 0.6, cos(left * 0.7)) * (1.0 - on) * (1.0 - u) * k.claw * 0.5; turn = lerp_angle(level, atan2(_way.x, _way.z), smoothstep(0.03, 0.45, u)); _last = Transform3D(hull.basis, at)
	else:
		off += dt; var free := off / (hov * 0.4); on = 1.0 - smoothstep(0.3, 1.0, free); grip = 1.0 - smoothstep(0.0, 0.8, free); line = 1.0 - smoothstep(0.1, 1.6, free); reach = 1.0 - smoothstep(1.6, 3.2, free); var s := maxf(0.0, off - hov * 0.32); var go := Vector3(_way.x, 0, _way.z)
		at = _last.origin + Vector3.UP * (4.5 * s * s / (1.0 + 0.10 * s)) * lerpf(1.0, 0.8, k.claw) * 0.6 + go * 3.4 * maxf(0.0, s - 1.0) * maxf(0.0, s - 1.0); turn = lerp_angle(_last.basis.get_euler().y, atan2(-go.x, -go.z), smoothstep(1.0, 6.0, s))
	var v: Vector3 = (at - was) / maxf(dt, 0.001); if dt <= 0.0 or v.length() > 300.0: v = _vel
	_pace = v
	var mid := _vel.lerp(v, 1.0 - exp(-dt * 5.0)); var push := (mid - _vel) / maxf(dt, 0.001); _vel = mid; var f := Vector3(-sin(_yaw), 0, -cos(_yaw)); var way := angle_difference(_yaw, turn)
	if held or on >= 1.0: _yaw = turn; _turn = 0.0
	else:
		var h := dt; while h > 0.0: var d := minf(h, 0.01); h -= d; _turn += (angle_difference(_yaw, turn) * 5.0 - _turn * 4.5) * d; _yaw = wrapf(_yaw + _turn * d, -PI, PI)
		way = _turn * dt
	_lean = lerpf(_lean, clampf(-push.dot(f) * 0.016 - push.y * 0.004, -0.20, 0.20), 1.0 - exp(-dt * 2.2)); _tilt = lerpf(_tilt, clampf(-_vel.dot(f) * 0.013, -0.55, 0.40), 1.0 - exp(-dt * 2.5))
	_roll = lerpf(_roll, clampf(way / maxf(dt, 0.001) * 0.35, -0.22, 0.22), 1.0 - exp(-dt * 2.0)); var free_ := Basis.from_euler(Vector3(_lean, _yaw, _roll)); position = at; basis = free_.slerp(hull.basis.orthonormalized() if left > 0.0 or held else _last.basis.orthonormalized(), on)
	_spin = fmod(_spin + dt * float(k.spin) * (1.15 if held else 1.0), TAU * 10.0); pose(body, grab, reach, grip, line, _tilt, _spin)
	var low: bool = position.y - ground < 58.0 * (0.35 + 0.65 * k.dust); _dust.emitting = low and sand; _dust.position = Vector3(position.x, ground + 0.4, position.z); _lamp.light_energy = 26.0 * k.dust * night
	return held or left > 0.0 or off < hov * 0.4 + 11.0
## Flown by somebody, or parked: this machine is told where it is and what its arms do.
func pilot(dt: float, at: Vector3, yaw: float, bank: float, nose: float, h: Dictionary, reach: float, grip: float, line: float, power: float, ground: float, sand: bool, night: float) -> void:
	var v := (at - position) / maxf(dt, 0.001); if dt <= 0.0 or v.length() > 200.0: v = Vector3.ZERO
	_vel = _vel.lerp(v, 1.0 - exp(-dt * 5.0)); _yaw = yaw; body.scale = Vector3.ONE * h.get("size", 1.0); var f := Vector3(-sin(yaw), 0, -cos(yaw))
	_lean = lerpf(_lean, clampf(-nose * 0.6 - _vel.dot(f) * 0.003, -0.16, 0.16), 1.0 - exp(-dt * 2.0)); _roll = lerpf(_roll, clampf(bank * 0.5, -0.22, 0.22), 1.0 - exp(-dt * 2.0)); _tilt = lerpf(_tilt, clampf(-_vel.dot(f) * 0.013, -0.55, 0.40) * power, 1.0 - exp(-dt * 2.5))
	position = at; basis = Basis.from_euler(Vector3(_lean, yaw, _roll) * minf(1.0, power)); if power <= 0.0: basis = Basis(Vector3.UP, yaw)
	_spin = fmod(_spin + dt * float(KIT[kind].spin) * power, TAU * 10.0); pose(body, h, reach, grip, line, _tilt, _spin); _new = false; off = 0.0
	_dust.emitting = power > 0.4 and at.y - ground < 48.0 and sand; _dust.position = Vector3(at.x, ground + 0.4, at.z); _lamp.light_energy = 26.0 * night * power
func rest() -> void: visible = false; _new = true; off = 0.0; _dust.emitting = false; _vel = Vector3.ZERO; _lean = 0.0; _tilt = 0.0
