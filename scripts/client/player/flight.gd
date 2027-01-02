class_name PlayerFlight
extends RefCounted
## Through the air with no say in it, or thrown by the palm catapult, until the ground stops you.

var player: Player
var air_from := Vector3.INF
var launched := false


func _init(body: Player) -> void:
	player = body


func launch(catapult: Factory.B) -> void:
	var direction := BuildView.dirv(catapult.rot)
	player.w.builds.throw(catapult.center())
	player.pos = Vector3(catapult.center().x, catapult.data.xf.origin.y + 2.4, catapult.center().y)
	player.vel = direction * Data.CATAPULT.ahead + Vector3.UP * Data.CATAPULT.up
	player.grounded = false
	launched = true
	player.gait.still()
	player.climbing.way_over = []
	air_from = player.pos
	player.yaw = atan2(-direction.x, -direction.z)
	player.trauma = 0.8
	Net.send("launch")
	player.w.fx.burst("land", player.pos)


## The flight from a palm catapult is over.
func ended(at: Vector3) -> void:
	launched = false
	Net.send("landed", [Vector2(at.x - air_from.x, at.z - air_from.z).length()])


## Off through the air, head over heels and unhurt, until the ground stops it. from INF: from where you stand.
func fling(velocity: Vector3, from := Vector3.INF) -> void:
	if player.dead or player.vehicle or player.worm:
		return
	# struck on the deck you fly over the deck
	player.unbind()
	if from.is_finite() or not player.decked():
		player.on = 0
		player.seat = 0
	player.builder.set_build("")
	player.gamepad.pad_let_go()
	if from.is_finite():
		player.hop(from)
	player.vel = velocity
	player.grounded = false
	launched = false
	player.tumbling = true
	player.bound = true
	player.manner = Figures.TUMBLE
	player.target = {}


func tumble(dt: float) -> void:
	player.vel.y -= Player.G * dt
	var pieces := maxi(1, ceili(player.vel.length() * dt / Player.PIECE))
	var span := dt / pieces
	var floor_y := -INF
	for i in pieces:
		# the water catches who falls into it, not who is under it
		var top := player.swim.water() - Data.FLOOD.eyes
		if player.pos.y < top - Data.SWIM.near:
			top = -INF
		player.vel *= player.walls.slide(Vector3(player.vel.x, 0, player.vel.z) * span)
		floor_y = maxf(player.ground.surface(player.pos, player.walls.rise(player.vel.y * span))[0] - player.sink, top)
		if player.pos.y > floor_y:
			continue
		var face: Vector4 = player.w.terrain.nat.face(player.pos.x, player.pos.z)
		var out := Vector3(face.x, face.y, face.z)
		if floor_y - player.pos.y < 0.3 or face.y > Data.GAIT.ramp or player.vel.length() < 3.0:
			break
		# off a cliff, not up it
		var deep := minf((floor_y - player.pos.y) * face.y, 1.0)
		player.walls.slide(Vector3(face.x, 0, face.z) * deep)
		player.pos.y += deep * face.y
		player.vel -= out * minf(player.vel.dot(out), 0.0)
		floor_y = player.ground.surface(player.pos)[0]
		if player.pos.y <= floor_y:
			player.pos.y = maxf(player.pos.y, floor_y - 0.3)
	player.ground_speed = Vector2(player.vel.x, player.vel.z).length()
	roll_on(dt)
	if player.pos.y <= floor_y:
		player.pos.y = floor_y
		alight()


func roll_on(dt: float) -> void:
	player.anim = player.manner
	if player.ground_speed > 0.5:
		player.body_yaw = lerp_angle(player.body_yaw, atan2(-player.vel.x, -player.vel.z), 1.0 - exp(-dt * 8.0))


## The end of a flight, on the ground or on the deck.
func alight() -> void:
	var fast := -player.vel.y
	var wet: bool = (
			player.on == 0
			and (
					player.pos.y > player.ground.surface(player.pos)[0] + 0.1
					or player.pos.y < player.swim.water() - Data.FLOOD.stand
			)
	)
	player.vel.y = 0.0
	player.grounded = true
	player.unbind()
	player.anim = 0
	player.came_down.emit()
	if player.guide.is_valid() or wet:
		return
	player.w.fx.burst("land", player.pos)
	if player.on == 0:
		player.w.tv.stamp(player.pos, player.yaw, 0.5, 0.5, 0.14, 0.06)
	Sfx.play("land", player.pos)
	player.trauma = maxf(player.trauma, minf(0.3, fast * 0.02))
