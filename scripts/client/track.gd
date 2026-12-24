class_name Track
extends RefCounted
## Plays back something that moves on another machine. Every position carries the time at which it was true on the
## sender's clock, so it is shown at that pace however unevenly the packets arrive. See docs/NETWORKING.md.

## One sender's clock. Follows it at a small delay that grows with the unevenness of the line and shrinks again.
class Beat:
	var t := -1.0; var lag := 0.12   ## the moment being shown, on the sender's clock, and how far that is behind the newest
	var _now := 0.0; var _gap := 0.05; var _last := -1.0; var _base := 0.0; var _seen: Array[Vector2] = []; var _n := 0; var _pace := 0.0
	func heard(stamp: float) -> void:
		if stamp < _last - 1.0: _last = -1.0; _seen.clear()   # the sender started over
		if stamp <= _last: return
		if _last >= 0.0: _gap = lerpf(_gap, clampf(stamp - _last, 0.01, 0.3), 0.1)
		_last = stamp; _seen.append(Vector2(_now, _now - stamp)); while _seen.size() > 64 or _seen[0].x < _now - 4.0: _seen.pop_front()
		_n += 1; if _n % 4 != 0 and _n > 8: return
		var off := PackedFloat32Array(); for s in _seen: off.append(s.y)
		off.sort(); _base = off[0]; var late := off[int((off.size() - 1) * 0.95)] - _base; lag = lerpf(lag, clampf(_gap * 1.15 + late + 0.01, 0.03, 0.4), 0.25)
	func step(dt: float) -> void:
		_now += dt; if _seen.is_empty(): return
		var want := _now - _base - lag; if t < 0.0 or absf(want - t) > 0.6: t = want; return
		_pace = lerpf(_pace, clampf((want - t - dt) * 3.0, -0.08, 0.08), 1.0 - exp(-dt * 6.0)); t += dt + _pace * dt   # speed up or slow down by at most 8 %, and gently: a jet at full speed shows a sudden change

var beat: Beat; var pos := Vector3.ZERO; var yaw := 0.0
var _t := PackedFloat64Array(); var _p := PackedVector3Array(); var _y := PackedFloat64Array(); var _err := Vector3.ZERO; var _guess := false; var _fix := false; var _vel := Vector3.ZERO

## Start following another clock (someone took the wheel, or let go) from where it is shown right now.
func follow(b: Beat, at: Vector3, yw: float) -> void:
	if beat == b: return
	seat(b, at, yw)
func seat(b: Beat, at: Vector3, yw: float) -> void:
	beat = b; pos = at; yaw = yw; _t.clear(); _p.clear(); _y.clear(); _err = Vector3.ZERO; _guess = false; _fix = false; if b.t >= 0.0: _add(b.t, at, yw)
func push(stamp: float, at: Vector3, yw: float) -> void:
	var n := _t.size(); if n > 0 and stamp <= _t[n - 1]: return
	if n > 0 and at.distance_to(_p[n - 1]) > 60.0: _t.clear(); _p.clear(); _y.clear(); n = 0; _guess = false   # respawn or teleport: do not slide there
	if _guess: _fix = true
	_add(stamp, at, yw if n == 0 else _y[n - 1] + angle_difference(_y[n - 1], yw)); if n > 14: _t.remove_at(0); _p.remove_at(0); _y.remove_at(0)
func _add(stamp: float, at: Vector3, yw: float) -> void: _t.append(stamp); _p.append(at); _y.append(yw)

func play(dt: float) -> void:
	var n := _t.size(); if n == 0: return
	var t := beat.t; var p := _p[n - 1]; var i := n - 1; _guess = false; yaw = _y[n - 1]
	if n > 1 and t >= _t[i]:   # nothing newer yet: carry on for a moment
		var h := maxf(_t[i] - _t[i - 1], 0.001); var over := minf(t - _t[i], 0.25); p += _slope(i) * over; yaw += (_y[i] - _y[i - 1]) / h * minf(over, 0.1); _guess = true
	elif n > 1 and t > _t[0]:
		while _t[i] > t: i -= 1
		var h := _t[i + 1] - _t[i]; var k := (t - _t[i]) / h; var k2 := k * k; var k3 := k2 * k
		p = _p[i] * (2.0 * k3 - 3.0 * k2 + 1.0) + _slope(i) * h * (k3 - 2.0 * k2 + k) + _p[i + 1] * (3.0 * k2 - 2.0 * k3) + _slope(i + 1) * h * (k3 - k2); yaw = lerpf(_y[i], _y[i + 1], k)
	elif n > 1: p = _p[0]; yaw = _y[0]
	if _fix: _err = pos + _vel * dt - p; _fix = false   # the guess was a little off: slide to the truth, do not jump
	_err *= exp(-dt * 9.0); if _err.length_squared() > 100.0: _err = Vector3.ZERO
	var now := p + _err; _vel = (now - pos) / maxf(dt, 0.001); pos = now
func _slope(i: int) -> Vector3:
	var a := maxi(i - 1, 0); var b := mini(i + 1, _t.size() - 1); return (_p[b] - _p[a]) / maxf(_t[b] - _t[a], 0.001) if a != b else Vector3.ZERO
