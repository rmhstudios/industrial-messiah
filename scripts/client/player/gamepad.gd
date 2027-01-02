class_name PlayerGamepad
extends RefCounted
## The controller: what its buttons and sticks do to the body and the view.

# ---------------------------------------------------------------- controller
const CODE := { up = KEY_UP, down = KEY_DOWN, left = KEY_LEFT, right = KEY_RIGHT, a = KEY_A, b = KEY_B }

var player: Player
var turned := 0.0


func _init(body: Player) -> void:
	player = body


func pad_mode() -> String:
	if player.vehicle:
		return { harvester = "drive", boat = "row", dove = "soar", eagle = "soar" }.get(
				player.w.ents.view.get(player.vehicle, {}).get("kind", ""),
				"fly"
		)
	if player.worm:
		return "ride"
	var feature: Feature = player.w.busy() if player.builder.build == "" and not player.builder.removing else null
	if feature and feature.pad_mode():
		return feature.pad_mode()
	if player.builder.build != "":
		return "plan" if player.w.feature("trowel").choosable(player.builder.build) else "place"
	return "remove" if player.builder.removing else "foot"


func pad_do(action: String, press: bool, button := "") -> void:
	if press and CODE.has(button):
		player.input.secret(CODE[button])
	if not player.control:
		return
	match action:
		"hit", "dig":
			if press:
				player.deeds.press()
			else:
				player.deeds.release()
		"guard":
			player.deeds.raise_guard(press)
			player.rmb = player.rmb and not player.sky.on()
		"done": # the same button with a plan in hand, where it guards nobody
			player.deeds.raise_guard(press)
			if player.rmb:
				player.rmb = false
				player.builder.set_build("")
		"run":
			if press and not player.held("sneak") and not player.worm:
				player.running = true
		"closer":
			if press and player.view.dist < 2.3:
				player.view.see(true)
		"farther":
			if press and player.view.seeing():
				player.view.see(false)
		_:
			if press:
				player.deeds.command(action)


## The controller was put down, taken away or a window opened: nothing stays pressed.
func pad_let_go() -> void:
	for action in player.input.kept.keys():
		if not player.held(action):
			var feature: Feature = player.input.kept[action]
			player.input.kept.erase(action)
			feature.dropped(action)
	player.input.let_go()
	player.deeds.stop_dig()
	player.lmb = false
	player.rmb = false
	player.running = false
	player.knelt = false
	player.builder.drag = Vector2i(9999, 0)
	player.builder.path = []


## Frame generation: the stick turns the view in every frame, and the next `update` leaves out what was turned already.
func turn(dt: float) -> void:
	if not Pad.on or not player.control:
		turned = 0.0
		return
	var look := Pad.look(dt)
	turned += dt
	if player.tools.picking:
		return
	player.yaw = wrapf(player.yaw - look.x, -PI, PI)
	player.pitch = clampf(player.pitch - look.y, -1.45, 1.3)


func update(dt: float) -> void:
	if not Pad.on:
		player.latch(dt, player.keys() != Vector2.ZERO or player.key("jump"))
	if not Pad.on or not player.control:
		return
	var look := Pad.look(maxf(dt - turned, 0.0))
	turned = 0.0
	if player.tools.picking:
		look = Vector2.ZERO
	player.yaw = wrapf(player.yaw - look.x - (Pad.steer().x * dt * 1.6 if player.worm else 0.0), -PI, PI)
	player.pitch = clampf(player.pitch - look.y, -1.45, 1.3)
	if Pad.held("closer"):
		player.view.zoom(exp(-dt * 1.7))
	elif Pad.held("farther"):
		player.view.zoom(exp(dt * 1.7))
	# a flick from left to right does not count as stopping
	player.stopped_for = player.stopped_for + dt if Pad.move().length() < 0.3 else 0.0
	if player.stopped_for > 0.2 or not (player.able() or player.swims):
		player.running = false
	Pad.hum(minf(0.55, player.trauma * player.trauma) + (0.10 if player.vehicle and player.dig else 0.0))
