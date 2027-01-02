class_name Player
extends Node3D
## Local player: camera, movement, building, driving and fighting. Collision is done straight against the
## heightmap, the walls on the tile grid and the shapes of buildings (`Solid`), so there is no physics engine cost at
## all.
const G: float = Data.GAIT.fall
var w
var cam := Camera3D.new()
var pos := Vector3(0, 8, 13)
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := -0.15
var body_yaw := 0.0
var ground_speed := 0.0
var anim := 0
var weapon := 0
var grounded := true
var dead := false
var vehicle := 0
var worm := 0
var on := 0
var seat := 0
var sat := false
var control := true
var turning := false
var act := 0
var act_t := 0.0
var lmb := false
var lmb_t := 0.0
var rmb := false
var dodge_t := 0.0
var trauma := 0.0
var vpos := Vector2.ZERO
var vyaw := 0.0
var vspd := 0.0
var vy := 0.0
var dig := false
var clock := 0.0
var block_t := 0.0
var overview := false
var sky := SkyEye.new(self)
var sink := 0.0 ## metres the feet are let down, for scenes staged by hand
var target := {}
var running := false
var stopped_for := 0.0
var camera_owned := true
var cab := Cockpit.new()
var pose := -1
var puppet := false ## a director poses the figure, no input or physics
# what a feature does with the body. Whoever takes the body over anew ends all of it with `unbind`
var pace := 1.0 ## times the walking speed
var bound := false ## no running, fighting, building, dodging
var manner := 0 ## this action instead of the chosen one, with empty hands
var guide := Callable() ## func(dt: float) -> void: moves `pos` and `body_yaw` instead of `PlayerWalk.physics`
var focus := Vector3.INF ## what the camera follows instead of `pos`, from outside
## a scene is over your view, see Scene. filmed: you are seen from outside, whole
var film: Object
var filmed := false
var tumbling := false ## through the air without a say in it, see `fling`
var swims := false ## no ground under the feet, see PlayerSwim
var within := false ## in a closed room under the ground: seen through your own eyes whatever the options say
@warning_ignore(
		"unused_signal"
) signal came_down ## the end of a fling, before it is seen or heard. A listener may take over with `guide`
## Each subject of the body has its own part in scripts/client/player/. They know this node, and it calls them.
var swim := PlayerSwim.new(self)
var climbing := PlayerClimb.new(self)
var walls := PlayerWalls.new(self)
var ground := PlayerGround.new(self)
var walk := PlayerWalk.new(self)
var flight := PlayerFlight.new(self)
var builder := PlayerBuilder.new(self)
var line := PlayerLine.new(self)
var ghosts := PlayerGhosts.new(self)
var tools := PlayerTools.new(self)
var blade := PlayerBlade.new(self)
var signs := PlayerSigns.new(self)
var seating := PlayerSeating.new(self)
var riding := PlayerRiding.new(self)
var sight := PlayerSight.new(self)
var view := PlayerView.new(self)
var camera := PlayerCamera.new(self)
var aim := PlayerAim.new(self)
var use := PlayerUse.new(self)
var deeds := PlayerDeeds.new(self)
var input := PlayerInput.new(self)
var gamepad := PlayerGamepad.new(self)


## Everything the body was doing ends, too, and so does being unhurt: a horn would be planted wherever the ride goes.
func unbind() -> void:
	climbing.way_over = []
	gait.still()
	drop_deeds()
	pace = 1.0
	bound = false
	manner = 0
	guide = Callable()
	focus = Vector3.INF
	tumbling = false


func _ready() -> void:
	add_child(cam)
	cam.near = 0.08
	cam.far = 4200.0
	cam.current = true
	_opts()
	Settings.changed.connect(_opts)
	cab.w = w
	cab.p = self
	add_child(cab)
	sky.w = w
	ghosts.make()


func _opts() -> void:
	view.fov = Settings.v.fov
	view.first_person = Settings.v.eyes and not puppet


func _exit_tree() -> void:
	Pad.point(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		sky.let_go()


func key(action: String) -> bool:
	return control and Binds.down(action)


## The four keys to walk with: x to the right, y back.
func keys() -> Vector2:
	return Vector2(float(key("right")) - float(key("left")), float(key("back")) - float(key("forward")))


## The same for either device. A stick pressed in keeps you running until you stop, and so does the key for whoever
## wants to press it once.
var knelt := false
var went := false


func latch(dt: float, walks: bool) -> void:
	if walks:
		knelt = knelt and worm != 0
		went = true
		stopped_for = 0.0
	elif running and went:
		stopped_for += dt
		if stopped_for > 0.2:
			running = false


func held(action: String) -> bool:
	# they move the eye and not the body
	if action in ["run", "jump", "sneak", "kneel"] and sky.on():
		return false
	match action:
		"run":
			return key("run") and Settings.v.run_press == 0 or control and running
		"jump":
			return key("jump") or control and Pad.held("jump")
		"sneak":
			return key("sneak") or control and Pad.held("sneak")
		"kneel":
			return (
					key("kneel") and Settings.v.kneel_press == 0
					or control and knelt
					or control and Pad.held("sneak") and Pad.held("run")
			)
		"use":
			return key("use") or control and Pad.held("use")
		"climb":
			return key("jump") or control and Pad.held("jump")
		"descend":
			return key("descend") or control and Pad.held("sneak")
		"hurry":
			return key("run") or control and running
	return Pad.EXTRA.has(action) and (key(action) or control and Pad.held(action))


func p2() -> Vector2:
	return Vector2(pos.x, pos.z)


func fwd() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


## the door of the ark has fallen to: until the new land there is only the bench, the talk and the question
var shut := false


## Fallen, in a belly or behind that door: nothing is taken up, begun or chosen. What a feature offers meanwhile is
## its own.
func idle() -> bool:
	return dead or within or shut


func hands() -> bool:
	return able() and not w.full()


func drop_deeds() -> void:
	tools.mime = 0
	blade.only = 0
	act = 0
	blade.due = -1.0
	tools.do_t = 0.0
	tools.kneel_t = 0.0
	dodge_t = 0.0
	tools.stake = Vector2i(9999, 0)


## The same, whatever is in your hands.
func able() -> bool:
	return afoot() and not bound and not swims and not clings()


## In water one may go under in, with free hands and light feet. In the flood everybody stays on top.
func dives() -> bool:
	return control and loose()


func afoot() -> bool:
	return control and legs()


func legs() -> bool:
	return vehicle == 0 and worm == 0 and not dead and (on == 0 or aboard())


## the same while a window has your keys: who is under water stays there
func loose() -> bool:
	return swims and legs() and w.fac.water == -INF and not heavy()


## On a seat of something that takes you along: free to use what you hold and to get off, but not to walk, dig or
## build. Not on a
## friend's shoulder, nor inside of anything.
func aboard() -> bool:
	return on > 0 and not SimSeats.inner(seat)


## On your own feet: on the ground, or up on the deck of the Behemoth, where the village walks you.
func stands() -> bool:
	return SimSeats.stands(on, seat)


func decked() -> bool:
	return on > 0 and seat == Sim.WALKS


func _unhandled_input(event: InputEvent) -> void:
	input.take_event(event)


func fall() -> void:
	sky.show(false)
	dead = true
	unbind()
	builder.set_build("")
	if worm:
		riding.ride(0)
	if vehicle:
		riding.enter(0, vpos, vyaw)
	# who falls on the deck lies there
	if not stands():
		seating.be_held(0, 0, seating.off_at())


# ---------------------------------------------------------------- momentum
## The velocity is made by NativeGait, which knows no world. Here is what the body touches and where it may go: in
## pieces of 0.3 m at most, so
## nothing is passed through however fast one is.
## the longest step in one go, metres from feet to crown, m/s at which land may fall away under feet that stay on it
const PIECE := 0.3
const TALL := Solid.TALL
const STICK := 27.0
## breaths(), most(): what is left for dashes and jumps in the air, 2.4 while the third comes back
var gait := _new_gait()
var floor_below := 0.0


static func _new_gait() -> NativeGait:
	var made := NativeGait.new()
	made.setup(Data.GAIT, Data.SWIM)
	return made


## Then there is only walking, jumping and climbing over things.
func heavy() -> bool:
	return bound or pace < 1.0 or w.full() or w.mod("run") <= 0.0


# ---------------------------------------------------------------- hand over hand
## On a wall too high to get over in one go. Rock takes you as you walk into it, what is built when you jump at it and
## hold the key.
func clings() -> bool:
	return gait.mode() == NativeGait.CLIMB


const EDGE := 1000.0 ## metres to the end of the world
var solid := NativeSolid.new() ## where buildings are in the way, see World.solid
var feet: Solid:
	get = _get_feet ## what they walk on, see Solid.go


func _get_feet() -> Solid:
	if feet == null:
		feet = Solid.new(
				solid,
				w.fac,
				func(from: Vector3, to: Vector3) -> bool: return w.fac.wall(from, to) != null or _mouth(from, to)
		)
	return feet


## A stream presses whoever is in it against the machine it runs into, and not onto the narrow ledge at its foot.
func _mouth(from: Vector3, to: Vector3) -> bool:
	var tile := Factory.tile(from)
	var stream: Factory.B = w.fac.at(tile)
	if stream == null or stream.kind != "belt" or Factory.tile(to) != tile + Factory.DIRS[stream.rot]:
		return false
	var ahead := BuildView.dirv(stream.rot) * 0.6
	var machine: Factory.B = w.fac.at(Factory.tile(to))
	return (
			machine != null
			and machine.data.get("firm", false)
			and from.y < stream.data.xf.origin.y + 1.0
			and solid.ground(to + ahead, Solid.STEP).y > 0.0
	)


## Led along under the ground: nothing up there reaches you.
func below() -> bool:
	return guide.is_valid() and pos.y < w.terrain.height(pos.x, pos.z) - 1.5


## Somewhere else at once, a step away: the picture glides after.
func hop(to: Vector3) -> void:
	var shift := pos - to
	pos = to
	if shift.length() < 4.0:
		camera.eye += shift
		camera.slip += Vector3(shift.x, 0, shift.z)


const STEP := 0.05 ## seconds, see World.strides


func tick(dt: float) -> void:
	# what never comes to `PlayerSigns.pose_body`: a seat, the water, a fall
	if tools.mime and (vehicle or worm or not tools.may_stay()):
		tools.mime = 0
	input.watch()
	deeds.latches()
	sky.tick()
	clock += dt
	dt = minf(dt, STEP)
	block_t = block_t + dt if anim & 31 == Figures.BLOCK else 0.0
	# the fallen look round, too
	if not puppet:
		gamepad.update(dt)
	if not dead and not puppet:
		if vehicle:
			riding.drive(dt)
		elif worm:
			riding.steer_serpent(dt)
		elif on == 0:
			if guide.is_valid():
				act = 0
				guide.call(dt)
				anim = manner
			elif tumbling:
				flight.tumble(dt)
			else:
				walk.physics(dt)
	w.ents.wheel(dt)
	if puppet:
		pass
	elif decked():
		w.feature("village").walk(dt)
	elif on:
		seating.carried(dt)
	elif not (dead or vehicle or worm or guide.is_valid()):
		w.feature("village").reach(dt)
	if pose >= 0:
		anim = pose
	if vehicle or worm or on and not decked() or guide.is_valid() or tumbling or dead:
		gait.rest(dt)
	if camera_owned:
		if film:
			film.before()
		camera.update(dt)
		if film:
			film.shoot(dt)
	w.ents.own(dt)
	aim.update()
	if film or target.get("use", "") in PlayerAim.WORK and w.full():
		target = {}
	signs.send(dt)
