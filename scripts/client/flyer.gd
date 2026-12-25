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
