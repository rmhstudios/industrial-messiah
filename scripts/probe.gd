class_name Probe
extends RefCounted
## Finds hitches: how long each part of a frame takes, and what the slowest frames were busy with. See tests/frames.sh.
## Usage: `Probe.go()` at the top of a function, `Probe.lap("name")` after each part. Free while `on` is false.

static var on := false; static var parts := {}; static var frame := {}; static var worst: Array = []; static var _t := 0
static func go() -> void: if on: _t = Time.get_ticks_usec()
static func lap(n: String) -> void:
	if not on: return
	var t := Time.get_ticks_usec(); if not parts.has(n): parts[n] = PackedInt32Array()
	parts[n].append(t - _t); frame[n] = frame.get(n, 0) + t - _t; _t = t
## Call once per frame.
static func next(at: float) -> void:
	if not on: return
	var sum := 0; for k in frame: sum += frame[k]
	if not parts.has("FRAME"): parts.FRAME = PackedInt32Array()
	parts.FRAME.append(sum); worst.append([sum, at, frame]); frame = {}; if worst.size() > 200: _cut()
static func _cut() -> void: worst.sort_custom(func(a, b): return a[0] > b[0]); worst.resize(mini(worst.size(), 8))
static func report() -> void:
	print("%-12s %8s %8s %8s %8s   ms" % ["part", "average", "99 %", "99.9 %", "worst"])
	for k in parts:
		var p: PackedInt32Array = parts[k].duplicate(); p.sort(); var s := 0; for x in p: s += x
		print("%-12s %8.3f %8.3f %8.3f %8.3f" % [k, s / 1000.0 / p.size(), p[int(p.size() * 0.99)] / 1000.0, p[int(p.size() * 0.999)] / 1000.0, p[-1] / 1000.0])
	_cut()
	for q in worst:
		var big: Array = q[2].keys(); big.sort_custom(func(a, b): return q[2][a] > q[2][b]); print("  %.2f ms at %.2f s: " % [q[0] / 1000.0, q[1]], ", ".join(big.slice(0, 3).map(func(k): return "%s %.2f" % [k, q[2][k] / 1000.0])))
