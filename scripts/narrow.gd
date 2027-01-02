class_name Narrow
## Whether the line to one guest can keep up. See "Narrow lines" in docs/networking/line.md.
## What does not fit waits in a router, so the way there and back takes longer than it can. That is all there is to see of it from here.

const MORE := 120.0; const SHARE := 0.4   ## ms longer than the quickest, or so much of it if that is more: a long way is also an uneven one
const SURE := 1.0                         ## seconds it has to last
const REST := 5.0; const LONGEST := 60.0  ## seconds of ease before everything is sent again. Twice as long each time it was too early
const FORGET := 300.0                     ## seconds after which a way that has become longer counts as the way it is
var slim := false                         ## it gets half of what moves
var _least := INF; var _last := 0.0; var _for := 0.0; var _rest := REST; var _freed := -INF

## ms: there and back, as the line says now.
func feel(ms: float, now: float) -> bool:
	var dt := clampf(now - _last, 0.0, 2.0); _last = now
	_least = ms if ms < _least else _least + (ms - _least) * minf(1.0, dt / FORGET)
	var late := ms - _least; var much := maxf(MORE, _least * SHARE)
	_for = _for + dt if (late < much * 0.5 if slim else late > much) else 0.0
	if not slim and _for >= SURE:
		_rest = minf(LONGEST, _rest * 2.0) if now - _freed < LONGEST else REST; slim = true; _for = 0.0
	elif slim and _for >= _rest: slim = false; _for = 0.0; _freed = now
	return slim
