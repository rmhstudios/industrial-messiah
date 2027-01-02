class_name SkyEye extends RefCounted
## The free camera: looking from above, carving a tablet and laying one all go through it. Your body stays where it stands, the eye flies, and the
## pointer is free, so that everything on the ground is built, taken down, framed and opened where it points. Holding the
## guard, the right mouse button as the game comes, turns the view. A short press of it still means "enough", as everywhere else, see `PlayerDeeds.enough`. With a controller there is no pointer: the middle of the picture counts.

const SLIP := 5.0            ## pixels the mouse may move with it held and still be a press
var p: Player; var w
var at := Vector3.INF        ## where the eye is. INF: it starts anew, behind and above you
var last := Vector3.ZERO     ## where it was seen last, so that the picture can glide home from there
var look := Basis(); var up := 0.0   ## up: how far the picture has gone from your body to the eye, 0 to 1
var turns := false           ## the key of the guard is held and turns the view. The pointer is away meanwhile
var _tilts := false; var _slid := 0.0; var _from := Vector2.ZERO; var _v := Vector3.ZERO; var _pos := Vector3.ZERO; var _before := []   ## _before: where you looked when it began

func _init(who: Player) -> void: p = who
## Whoever is on their own feet can send the eye out. In a vehicle, a saddle or a seat the keys steer that, and the view from above stays behind you.
func on() -> bool: return p.overview and p.stands() and p.vehicle == 0 and p.worm == 0 and not (p.idle() or p.puppet or p.tumbling or p.swims or p.view.glass or p.guide.is_valid() or p.focus.is_finite() or p.view.only_eyes())
## Does the pointer say what is meant, or the middle of the picture?
func points() -> bool: return on() and p.camera_owned and not Pad.on
func show(yes: bool) -> void:
	if p.overview == yes: return
	p.overview = yes; at = Vector3.INF
	if yes: if on(): _before = [p.yaw, p.pitch]; p.pitch = Data.SKY.pitch
	if not yes and _before: p.yaw = _before[0]; p.pitch = _before[1]
	if not yes: _before = []
## The body goes somewhere where the view is its own.
func leave() -> void: _before = []; show(false)

# ---------------------------------------------------------------- what the hands do
func input(e: InputEvent) -> bool:
	if not on(): return false
	if e is InputEventMouseMotion:
		if _tilts and not turns: _slid += e.relative.length(); turns = _slid > SLIP; if turns: Pad.point(false)
		if turns: p.view.turn_by(e.relative)
		return true
	if not (e is InputEventMouseButton or e is InputEventKey) or e.is_echo(): return false
	if not e.is_pressed() and not (_tilts and (e.button_index if e is InputEventMouseButton else e.physical_keycode) in Binds.codes("guard")): return false   # what was held before the eye went up ends with the hands
	if e.is_pressed() and Binds.action(e) != "guard": return false
	if e.is_pressed(): _tilts = true; _slid = 0.0; _from = p.get_viewport().get_mouse_position(); return true
	var short := _tilts and not turns; let_go(); if short: p.deeds.enough()
	return true
## The pointer comes back where it was.
func let_go() -> void:
	_tilts = false; if not turns: return
	turns = false; Pad.point(points()); if points(): p.get_viewport().warp_mouse(_from)
## Every frame, before anything asks where the pointer is.
func tick() -> void:
	if _tilts and not (on() and p.control): let_go()
	Pad.point(points() and not turns)
## The wheel: towards what the pointer is on, or away from it. The nearer the ground, the finer.
func zoom(k: float) -> void:
	var r := ray(); var hit: Vector3 = w.terrain.nat.raycast(r[0], r[1], Data.SKY.sight); var far := maxf(r[0].distance_to(hit), 6.0) if hit.is_finite() else 40.0; _v += r[1] * far * (1.0 - k) * EASE
const EASE := 10.0           ## how fast the eye gets going and comes to rest, 1/s

# ---------------------------------------------------------------- where it is
func step(dt: float) -> void:
	var fly := on(); up = 0.0 if p.view.only_eyes() else move_toward(up, float(fly), dt * 3.2); if not fly: return
	var S: Dictionary = Data.SKY
	if not at.is_finite() or Vector2(at.x - p.pos.x, at.z - p.pos.z).length() > S.reach + 20.0:
		p.pitch = minf(p.pitch, -0.75); at = p.pos + Vector3.UP * 2.0 + Basis.from_euler(Vector3(p.pitch, p.yaw, 0)).z * maxf(S.start, p.view.dist); _v = Vector3.ZERO; _pos = p.pos
	if p.decked(): at += p.pos - _pos   # the village walks on
	_pos = p.pos; var m := Pad.move() if p.control else Vector2.ZERO; var q := p.keys(); var to := Vector3(q.x + m.x, 0, q.y + m.y).limit_length(1.0).rotated(Vector3.UP, p.yaw)
	to.y = float(p.held("climb")) - float(p.held("descend")); var high := at.y - p.sight.dry(at)
	_v = _v.lerp(to * (S.speed + maxf(high, 0.0) * S.more) * (S.fast if p.held("hurry") else 1.0), 1.0 - exp(-dt * EASE)); at += _v * dt
	var off := Vector2(at.x - p.pos.x, at.z - p.pos.z).limit_length(S.reach); at = Vector3(p.pos.x + off.x, at.y, p.pos.z + off.y)
	at.y = maxf(minf(at.y, p.pos.y + S.high), p.sight.dry(at) + S.low); last = at; look = Basis.from_euler(Vector3(p.pitch, p.yaw, 0))

# ---------------------------------------------------------------- what it points at
## In the picture. While the view turns the pointer is away, and what you hold stays at the place it had.
func point() -> Vector2:
	var v := p.get_viewport(); return v.get_visible_rect().size * 0.5 if not points() else _from if turns else v.get_mouse_position()
## [from, direction] of what you mean: under the pointer, or in the middle of the picture.
func ray() -> Array[Vector3]:
	if not points(): return p.sight.gaze()
	var q := point(); return [p.cam.project_ray_origin(q), p.cam.project_ray_normal(q)]
## The building there, whatever stands before your feet. `ground`: where the sight meets the land, or INF. shells: parts of rooms, too.
func pick(ground: Vector3, shells: bool) -> Factory.B:
	var r := ray(); var land := r[0].distance_to(ground) if ground.is_finite() else float(Data.SKY.sight); var far: float = minf(p.solid.reach(r[0], r[1], land), land); var q := r[0] + r[1] * (far + 0.1); if q.distance_to(p.pos) > Data.BUILD_REACH: return null
	var b: Factory.B = w.fac.at(Factory.tile(q)); if not shells: return b
	var s: Factory.B = w.fac.look(r[0] + r[1] * maxf(far - 14.0, 0.0), r[1], 14.5); return s if s and (b == null or s.def.layer) else b
