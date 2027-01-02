class_name PlayerView
extends RefCounted
## Through which eyes you look: your own, from behind or from above, and how mouse and wheel move them.

var player: Player
var first_person := true
var own_blend := 0.0
var dist := 4.4
var fov := 0.0
var lens := 1.0
## while you look at yourself, see Likeness
var glass: Likeness
var glass_blend := 0.0
var pane := []
## degrees the camera sees while nothing widens its view: no speed, no blow. 0: as many as it has. Dabs of paint keep
## to this, see World._lens
var rest := 0.0


func _init(body: Player) -> void:
	player = body


func turn_by(motion: Vector2) -> void:
	if player.tools.picking:
		player.tools.picked = (player.tools.picked + motion).limit_length(Data.GESTURES.reach)
		return
	var sensitivity: float = 0.0024 * Settings.v.sens
	player.yaw = wrapf(player.yaw - motion.x * sensitivity, -PI, PI)
	var upside_down := -1.0 if Settings.v.invert else 1.0
	player.pitch = clampf(player.pitch - motion.y * sensitivity * Settings.v.sens_y * upside_down, -1.45, 1.3)


## Does the view go exactly where the mouse goes? Not on a serpent, which drags it along.
func steers() -> bool:
	return (
			player.control
			and player.camera_owned
			and glass_blend <= 0.0
			and not player.dead
			and player.worm == 0
			and player.camera.sit <= 0.0
			and (only_eyes() or glass == null and not player.overview and not player.focus.is_finite())
	)


## What the view turns around: your own head, or yourself from behind.
func hub(at: Vector3) -> Vector3:
	return (
			at if player.cab.on or seeing() and own_blend >= 1.0 and player.vehicle == 0
			else player.pos + Vector3.UP * (1.58 if player.vehicle == 0 else 5.0 if player.vy == 0.0 else 2.6)
	)


## Whoever seeks has nothing but their own eyes: from above or behind they would look over every wall. Asked, never
## kept: what you chose stays
## as it is and is back the moment the game is gone, however it went.
func only_eyes() -> bool:
	var feature: Feature = player.w.feature("games") if player.w else null
	return feature != null and feature.seeks()


func zoom(factor: float) -> void:
	if player.sky.on():
		player.sky.zoom(factor)
	elif not only_eyes() and not player.shut:
		dist = clampf(dist * factor, 2.2, 60.0)


## From your own eyes or from behind: on foot and in the saddle or seat are remembered apart.
func seeing() -> bool:
	return player.within or only_eyes() or (Settings.v.cab if player.vehicle or player.worm else first_person)


func see(own: bool) -> void:
	if player.idle() or only_eyes():
		return
	if player.vehicle or player.worm:
		Settings.put("cab", own)
	else:
		first_person = own
		Settings.put("eyes", own)


## Is the picture taken through your own eyes? In a vehicle the cockpit takes it.
func inside() -> bool:
	return (
			player.vehicle == 0
			and not player.dead
			and not player.puppet
			and (
					player.within
					or only_eyes()
					or seeing() and glass == null and not player.overview and not player.focus.is_finite()
			)
			and not player.filmed
	)
