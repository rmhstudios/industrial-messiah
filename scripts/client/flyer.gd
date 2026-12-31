class_name Flyer
extends RefCounted
## How the wheel of eyes moves: three pairs of wings that beat one after the other, and three wheels that turn within each other. Hinges come from the model, tools/blender/eden.py.

const LAG := [0.0, 0.9, 1.8]
const REST := [0.24, 0.52, 0.98]   ## how far each pair is raised while it waits just over the ground, so that no feather touches it
const STROKE := [0.26, 0.34, 0.22]; const SWEEP := [0.95, 1.15, 0.75]   ## how far each pair beats, and folds back in a dive
const TILT := [0.10, 0.38, 0.50]; const SPIN := [0.55, -0.85, 1.25]; const NOD := [0.31, 0.43, -0.37]   ## how far each wheel leans, how fast it turns, how fast its lean goes round

## power 0 waiting .. 1 beating. beat: phase in radians. fold 0 spread .. 1 swept back. high 0 at the ground .. 1 in the air. turn: seconds of wheels turning.
static func pose(n: Node3D, power: float, beat: float, fold: float, high: float, turn: float) -> void:
	var up := smoothstep(0.0, 1.0, high)
	for k in 3:
		var ph: float = beat + LAG[k]; var rise: float = lerpf(REST[k], 0.0, up) + 0.22 * fold + lerpf(0.035, STROKE[k], power) * (1.0 - 0.8 * fold) * (sin(ph) + 0.22 * sin(ph * 2.0 + 0.6)); var back: float = SWEEP[k] * fold + 0.10 * power * cos(ph)
		for s in [-1.0, 1.0]: (n.get_node("wing%d%s" % [k, "L" if s < 0.0 else "R"]) as Node3D).basis = Basis(Vector3.UP, -s * back) * Basis(Vector3.BACK, s * rise)
		var a: float = turn * NOD[k] + k * 2.1; (n.get_node("ring%d" % k) as Node3D).basis = Basis(Vector3(cos(a), sin(a), 0.0), TILT[k]) * Basis(Vector3.BACK, turn * SPIN[k])

# ---------------------------------------------------------------- the silver dove and the great eagle
## pilot: where whoever flies it sits between the wings. claws: the place of what hangs in them. back: where a friend rides. view: how much further away than from a harvester the camera stands, and metres over the bird it looks at. rate: strokes a second, beating hard.
const BIRDS := {
	dove = {pilot = Transform3D(Basis.IDENTITY, Vector3(0, 2.41, -0.12)), claws = Vector3(0, 0.3, 0.2), view = Vector2(0.72, 1.6), rate = 1.75, sweep = 1.0},
	eagle = {pilot = Transform3D(Basis.IDENTITY, Vector3(0, 3.60, -1.03)), claws = Vector3(0, 0.22, 0.22), view = Vector2(1.05, 2.6), rate = 1.05, sweep = 1.0}}
const BACK := Transform3D(Basis.IDENTITY, Vector3(0, 3.63, 0.47))
const ARM := {glide = 0.07, up = 0.13, beat = 0.60, fold = 0.73, down = -1.29, rest = 0.49}; const HAND := {glide = -0.04, beat = 0.42, lag = 0.95, fold = 0.66, down = -0.10, rest = 0.94}   ## radians, up and back in the plane of the wing. lag: how far the hand comes behind the arm. down and rest: let down along the flank

## Everything about a bird that moves. It never points down as steeply as it flies: people stay upright, whatever they sit on.
## high: metres over the ground. pilot: the person on it, its head looks where they look. reach: 0 to 1, the claws go for somebody.
static func soar(e: Dictionary, dt: float, high: float, mine: bool, pilot: Dictionary, reach: float) -> void:
	var b: Dictionary = Data.BIRDS[e.kind]; var was: float = e.get("yv", e.yy); var up: float = clampf((e.yy - was) / maxf(dt, 0.0001), -80.0, 40.0); e.yv = e.yy; e.climb = lerpf(e.get("climb", 0.0), up, 1.0 - exp(-dt * 12.0))
	var gain: float = clampf((e.spd - e.get("sv", e.spd)) / maxf(dt, 0.0001), -30.0, 30.0); e.sv = e.spd; e.gain = lerpf(e.get("gain", 0.0), gain, 1.0 - exp(-dt * 3.0))
	var stands: bool = high < 0.25; var power: float; var fold: float; var flare: float; var bank: float; var nose: float
	if mine and e.has("stroke"): stands = e.stands; power = e.stroke; fold = e.folds; flare = e.flares; bank = e.get("bank", 0.0); nose = -e.get("nose", 0.0)
	else:   # height won and speed won are the same work: who gets more of both than a glide gives beats the wings
		power = clampf((e.climb + e.spd * e.gain / 9.8 + b.sink * 0.4) / b.climb, 0.0, 1.0) if not stands else 0.0; fold = smoothstep(b.glide * 0.9, b.stoop * 0.8, e.spd) * smoothstep(-5.0, -14.0, e.climb); flare = (1.0 - smoothstep(b.slow * 0.9, b.slow * 1.6, e.spd)) * float(not stands and e.climb < 1.0)
		bank = clampf(atan(angle_difference(e.get("ly", e.yaw), e.yaw) / maxf(dt, 0.0001) * e.spd / 9.8), -1.1, 1.1) * float(not stands); nose = (atan2(e.climb, maxf(e.spd, 1.0)) + 0.2 * clampf((b.glide - Vector2(e.spd, e.climb).length()) / (b.glide - b.slow), 0.0, 1.0) * (1.0 - fold)) * float(not stands)   # as NativeRide.soar has it: whoever sits up there sits where the pilot sees them
	e.ly = e.yaw; var near := (1.0 - smoothstep(2.0, 7.0, high)) * float(not stands); flare = maxf(flare, near * smoothstep(0.0, -3.0, e.climb)) * (1.0 - fold)   # before the ground it stops itself with everything it has
	e.beats = move_toward(e.get("beats", 0.0), power, dt * (4.0 if power > e.get("beats", 0.0) else 1.8)); e.fold = lerpf(e.get("fold", 0.0), fold, 1.0 - exp(-dt * 6.0)); e.flare = lerpf(e.get("flare", 0.0), flare, 1.0 - exp(-dt * 5.0)); e.rest = lerpf(e.get("rest", 1.0 if stands else 0.0), 1.0 if stands and power < 0.05 else 0.0, 1.0 - exp(-dt * (4.0 if stands else 9.0)))
	e.gear = lerpf(e.get("gear", 1.0 if stands else 0.0), 1.0 if stands else maxf(near, reach), 1.0 - exp(-dt * 6.0)); e.roll = lerpf(e.get("roll", 0.0), bank * (1.0 - e.rest), 1.0 - exp(-dt * 5.0)); e.dip = lerpf(e.get("dip", 0.0), clampf(nose, -0.9, 0.7) * (1.0 - e.rest) + 0.18 * e.flare, 1.0 - exp(-dt * (7.0 if mine else 10.0)))
	var phase: float = e.get("beat", 0.0); e.beat = fmod(phase + dt * TAU * BIRDS[e.kind].rate * lerpf(0.45, 1.0, e.beats) * float(e.beats > 0.02 or phase > 0.3), TAU); e.struck = e.beat < phase and e.beats > 0.05   # a stroke begun is carried to its end, and it begins at the top
	var walk: float = e.get("walk", 0.0) + e.spd * dt * 1.9 * float(stands); e.walk = fmod(walk, TAU); var look := Vector2(clampf(angle_difference(e.yaw, pilot.look), -0.9, 0.9), clampf(pilot.get("pitch", 0.0), -0.7, 0.5)) if pilot and pilot.has("look") else Vector2(0.35 * sin(e.t * 0.7 + e.id) * smoothstep(0.2, 0.6, absf(sin(e.t * 0.23 + e.id))), 0.0); e.eye = (e.get("eye", Vector2.ZERO) as Vector2).lerp(look, 1.0 - exp(-dt * 5.0))
	(e.node as Node3D).basis = Basis.from_euler(Vector3(e.dip, e.yaw, e.roll)); wings(e.node, e.beats, e.beat, e.fold, e.flare, e.rest, e.gear, e.eye - Vector2(0, e.dip * 0.6), e.walk * float(stands and e.spd > 0.3), reach)
## power 0 gliding .. 1 beating with all it has. beat: phase in radians, 0 with the wings up. fold 0 spread .. 1 swept back in a stoop. flare: spread wide against the air. rest: let down, standing. gear 0 legs drawn in .. 1 down. look: head, across and up. walk: phase of its steps. held: 1 with somebody in the claws, the legs then hang straight down.
static func wings(n: Node3D, power: float, beat: float, fold: float, flare: float, rest: float, gear: float, look: Vector2, walk := 0.0, held := 0.0) -> void:
	if not n.has_node("armR"): return
	var open := (1.0 - fold) * (1.0 - rest); var stroke: float = (cos(beat) + 0.18 * cos(beat * 2.0 + 0.5)) * power * open
	var up: float = lerpf(lerpf(ARM.glide, ARM.up, power) + ARM.beat * stroke + 0.20 * flare + 0.14 * fold, ARM.down, rest); var back: float = lerpf(ARM.fold * fold - 0.14 * flare * open + 0.10 * power * open * sin(beat), ARM.rest, rest)
	var tip: float = lerpf(HAND.glide + HAND.beat * power * open * cos(beat - HAND.lag) - 0.10 * fold + 0.05 * flare, HAND.down, rest); var bend: float = lerpf(HAND.fold * fold - 0.10 * flare * open + 0.38 * power * open * maxf(0.0, -sin(beat)), HAND.rest, rest)   # drawn in while the wing comes up again
	var twist: float = (0.42 * flare - 0.18 * power * sin(beat)) * open
	for s: float in [-1.0, 1.0]:
		var q := "L" if s < 0.0 else "R"; var arm: Node3D = n.get_node("arm" + q); var hand: Node3D = n.get_node("hand" + q); var ra := _rest(arm); var rh := _rest(hand)
		arm.transform = Transform3D(Basis(Vector3.BACK, s * up) * Basis(Vector3.UP, -s * back) * Basis(Vector3.RIGHT, twist) * ra.basis, ra.origin)
		hand.transform = arm.transform * (ra.affine_inverse() * rh) * Transform3D(Basis(Vector3.BACK, s * tip) * Basis(Vector3.UP, -s * bend), Vector3.ZERO)
	_turn(n, "head", Basis.from_euler(Vector3(look.y, look.x, 0.0))); _turn(n, "tail", Basis(Vector3.RIGHT, -0.34 * flare - 0.05 * power * cos(beat) + 0.10 * rest)); _turn(n, "legs", Basis(Vector3.RIGHT, -1.40 * (1.0 - gear) + 0.45 * gear * flare * (1.0 - held) + 0.20 * sin(walk)))
static func _turn(n: Node3D, part: String, b: Basis) -> void: if n.has_node(part): var m: Node3D = n.get_node(part); var r := _rest(m); m.transform = Transform3D(r.basis * b, r.origin)
static func _rest(m: Node3D) -> Transform3D:   # as it was built, wings spread
	if not m.has_meta("rest"): m.set_meta("rest", m.transform)
	return m.get_meta("rest")
## Where somebody hangs in the claws. They swing with it, but hang down whichever way it leans.
static func grip(e: Dictionary) -> Transform3D:
	if e.get("node") == null: return Transform3D(Basis(Vector3.UP, e.yaw), Vector3(e.pos.x, e.x, e.pos.y))
	return Transform3D(Basis(Vector3.UP, e.yaw), e.node.transform * (BIRDS[e.kind].claws as Vector3))
