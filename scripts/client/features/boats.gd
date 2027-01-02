extends Feature
## Fishing boats as you see them, and what one does in them. How they move is `NativeRide.row`, the rules are in scripts/sim/parts/boats.gd. From a boat the button that strikes
## throws the net or casts the line, see the feature `fish`.

const B := Data.BOAT
const STROKE := 1.9                   ## strokes a second at full speed, in radians: a third of a turn
var _t := 0.0; var _have := {}        ## what the button would do now, see Fish.beside

func mine() -> Dictionary: var p := w.player; var e: Dictionary = w.ents.view.get(p.vehicle if p.vehicle else maxi(p.on, 0), {}); return e if e.get("kind", "") == "boat" else {}
func aboard() -> bool: return not mine().is_empty()
func busy() -> bool: return aboard() and not w.player.dead
func pad_mode() -> String: return "row" if w.player.vehicle else ""
func press() -> bool:
	var f := w.feature("fish")
	if f.drawn(): f.pull()
	elif _have: f.use(_have)
	return true
func release() -> void: w.feature("fish").release()
func hint() -> String:
	var f := w.feature("fish"); var t := "{walk} row     " if w.player.vehicle else ""
	if f.fights(): return "It runs: let go of {hit}" if f.fights().runs else "Hold {hit} to pull"
	if f.bites(): t += "{hit} pull it in     "
	elif f.drawn(): t += "{hit} take in the line     "
	elif _have: t += ("{hit} %s     " if _have.has("use") else "%s     ") % _have.text
	return t + "{use} get out"

func high() -> float: return maxf(w.garden.level, w.fac.water)
## One frame of the one you row, for PlayerRiding.drive.
func row(throttle: float, steer: float, dt: float) -> PackedFloat32Array:
	var p := w.player; if w.terrain.frozen(p.vpos): throttle = 0.0; steer = 0.0   # it lies fast in the ice
	var to: Vector2 = w.feature("fish").draws(p.vpos); if to.is_finite():   # the great fish draws the boat after it
		var turn := angle_difference(p.vyaw, atan2(p.vpos.x - to.x, p.vpos.y - to.y)); throttle = clampf(throttle + Data.FISH.great.drag * cos(turn), -1.0, 1.0); steer = clampf(steer + Data.FISH.great.drag * sin(turn), -1.0, 1.0)
	var way := Vector2(-sin(p.vyaw), -cos(p.vyaw)) * (signf(throttle) if throttle else signf(p.vspd)); var b: Factory.B = w.fac.at(Factory.tile(Vector3(p.vpos.x + way.x * B.half.y, 0, p.vpos.y + way.y * B.half.y)))
	return w.ents.ride.row(throttle, steer, B.top, B.draft, B.half, b == null or Factory.low(b), w.garden.level, dt)
## The nearest bank or ice one can step out onto, or INF.
func ashore(at: Vector2) -> Vector3:
	for k in 14: for i in 16:
		var q := at + Vector2.from_angle(i * TAU / 16.0) * (2.5 + k * 0.5); if w.terrain.open(q.x, q.y): continue
		if w.fac.at(Factory.tile(Vector3(q.x, 0, q.y))) == null: return w.terrain.at(q)
	return Vector3.INF
func step(dt: float) -> void: _t += dt; _have = w.feature("fish").beside() if busy() else {}

## How it lies on the water, and its oars. Your own goes by what you do, the others by what one sees of them.
func draw(e: Dictionary, dt: float) -> void:
	var n: Node3D = e.node; var at := Vector3(e.pos.x, high(), e.pos.y); var turn := angle_difference(e.get("ly", e.yaw), e.yaw) / maxf(dt, 0.001); e.ly = e.yaw; e.lean = lerpf(e.get("lean", 0.0), clampf(turn * e.spd * 0.05, -0.16, 0.16), 1.0 - exp(-dt * 3.0))
	var own: float = e.id * 1.7; at.y += 0.035 * sin(_t * 1.3 + own); n.transform = Transform3D(Basis.from_euler(Vector3(0.018 * sin(_t * 1.1 + own) + minf(e.spd, 6.0) * 0.006, e.yaw, e.lean + 0.022 * sin(_t * 0.9 + own * 2.0))), at)
	var works: float = maxf(absf(w.player.riding.helm.y), absf(w.player.riding.helm.x) * 0.6) if e.id == w.player.vehicle else clampf(e.spd / 2.5 + absf(turn), 0.0, 1.0) if e.driver else 0.0
	e.oar = move_toward(e.get("oar", 0.0), works, dt * 2.0); var was: float = e.get("beat", 0.0); e.beat = fmod(was + dt * STROKE * (0.7 + 0.8 * e.oar) * float(e.oar > 0.02) * TAU / 3.0, TAU)
	for s: float in [-1.0, 1.0]:   # drawn through the water, lifted, and brought forward again. At rest they lie on its sides
		var o: Node3D = n.get_node("oar_r" if s > 0.0 else "oar_l"); o.basis = Basis(Vector3.UP, s * (0.55 * cos(e.beat) * e.oar + 0.95 * (1.0 - e.oar))) * Basis(Vector3.BACK, s * (0.20 * sin(e.beat) * e.oar + 0.10 * (1.0 - e.oar)))
	if was < PI and e.beat >= PI and e.oar > 0.3 and w.cam_pos().distance_to(at) < 45.0:
		Sfx.play("splash", at, 0.10); for s: float in [-1.0, 1.0]: w.fx.burst("drip", n.transform * Vector3(s * 2.3, 0.0, -0.4) * Vector3(1, 0, 1) + Vector3.UP * high())
