class_name PlayerSwim
extends RefCounted
## Deep water: how high it stands, when you swim, and where strokes and a dash take the body.

var player: Player
var _strokes := 0.0 ## seconds, for what one hears of them
## the feet of whoever rests at the top have found a bank or a cliff: they walk up it as on land, and out into a
## little deeper water than others before they swim again. Without both one would swim and stand by turns
var _foots := false


func _init(body: Player) -> void:
	player = body


## How high open water stands, that of the flood too. -INF: there is none, or `at` is on the dry road through it. What
## runs in belts is another thing.
func water(at := player.pos) -> float:
	return (
			-INF if player.w.dry(at)
			else maxf(player.w.fac.water, player.w.garden.level if player.w.garden.level > -90.0 else -INF)
	)


## In deep water. low: how high the ground is there, or the roof. Says whether you swim: then nothing else moves you,
## and your hands are busy.
func update(dt: float, wd: Vector3, yawed: float, low: float) -> bool:
	var y := water()
	var was := player.swims
	_foots = _foots and (was or player.grounded and y - low > Data.FLOOD.stand)
	player.swims = (
			Flood.swims(y - low - (Data.SWIM.foot if _foots and not was else 0.0), was and not _foots)
			and (was or player.pos.y < y - Data.FLOOD.stand and player.vel.y <= 0.0)
	)
	if not player.swims or was and not player.gait.dived() and player.climbing.climbs(wd):
		return false
	if not was:
		player.climbing.way_over = []
		player.builder.set_build("")
		player.deeds.drop_work()
		player.drop_deeds()
		if player.flight.launched:
			player.flight.ended(player.pos)
	_foots = false
	var swimming := Data.SWIM
	var free := player.loose()
	var runs := player.held("run") and not player.walk.is_heavy
	var top: float = (swimming.run if runs else swimming.pace) * float(player.pace > 0.0) * player.w.mod("pace")
	var to := strokes_to(wd)
	player.walk.push = Vector3.ZERO
	player.walk.wade = 0.0
	# a river takes you along
	if player.w.fac.water == -INF:
		var current: Vector2 = player.w.garden.nat.stream_at(Vector2(player.pos.x, player.pos.z))
		player.walk.push = Vector3(current.x, 0, current.y) * Data.PACE.river * player.w.garden.rush
	var pieces := maxi(ceili(dt * 120.0 - 0.01), ceili((player.vel + player.walk.push).length() * dt / Player.PIECE))
	var span := dt / pieces
	for i in pieces:
		# out of the water by now
		var back := -yawed * (pieces - 1 - i) / pieces
		if not player.swims:
			player.walk.piece(span, wd.rotated(Vector3.UP, back), yawed / pieces, player.walk.best(false), 0.0)
			continue
		player.vel = player.gait.swim(span, player.vel, to.rotated(Vector3.UP, back), top, y - player.pos.y, free)
		if player.gait.mode() != NativeGait.SWIM:
			player.swims = false
			player.grounded = false
		player.ground.go(player.gait.way() + player.walk.push * span, span)
	if player.swims:
		player.grounded = true
	player.dodge_t = maxf(0.0, player.dodge_t - dt)
	player.ground_speed = Vector2(player.vel.x, player.vel.z).length()
	_strokes += dt
	var face := wd if wd.length() > 0.1 else player.fwd()
	player.body_yaw = lerp_angle(
			player.body_yaw,
			atan2(-face.x, -face.z),
			1.0 - exp(-dt * (6.0 if wd.length() > 0.1 or player.view.seeing() else 0.0))
	)
	player.anim = player.manner if player.manner else Figures.SWIM
	if player.ground_speed > 1.0 and fmod(_strokes, 1.45) < dt:
		Sfx.play("splash", player.pos, 0.07 if player.gait.dived() else 0.16)
	return true


## Where somebody in the water wants to go: level at the top, where they look below it, and up and down by the keys.
func strokes_to(wd: Vector3) -> Vector3:
	if not player.dives():
		return wd
	var to := wd
	if player.gait.dived():
		var along := wd.dot(player.fwd())
		to += player.fwd() * along * (cos(player.pitch) - 1.0) + Vector3.UP * along * sin(player.pitch)
	return (to + Vector3.UP * (float(player.held("jump")) - float(player.held("sneak")))).limit_length(1.0)


func surge(wd: Vector3) -> void:
	var to := strokes_to(wd)
	var downward: bool = player.gait.dived() or to.y < -0.1
	if downward and to.length() < 0.1:
		to = player.fwd() * cos(player.pitch) + Vector3.UP * sin(player.pitch)
	player.vel = player.gait.surge(player.vel, to if downward else wd if wd.length() > 0.1 else player.fwd(), downward)


## A floor is only something in the way of whoever swims: one glides along it, and off whatever is steep.
func bed(was: Vector3, to: Vector3, floor_y: float, free: bool, _h: float) -> void:
	var from := to
	var top := (
			not player.gait.dived()
			and to.y > water() - Data.FLOOD.swim
			and Vector2(player.vel.x, player.vel.z).length() < Data.GAIT.surf_from
	)
	for i in 0 if top else 4:
		var face: Vector4 = player.w.terrain.nat.face(to.x, to.z)
		var deep := face.w - to.y
		if deep <= 0.001:
			break
		var normal := Vector3(face.x, face.y, face.z)
		to = player.ground.aside(to, Vector3(face.x, 0, face.z) * deep * face.y)
		to.y += deep * face.y * face.y
		player.vel -= normal * minf(player.vel.dot(normal), 0.0)
	if to != from:
		floor_y = player.ground.surface(to)[0]
	_foots = top and floor_y > maxf(to.y, water() - Data.SWIM.eyes) - 0.02
	if floor_y > to.y:
		to.y = floor_y
		player.vel.y = maxf(player.vel.y, 0.0)
	# a corner, or no room over it
	if (
			to.y > was.y + 0.6
			or (
					not free
					and player.feet.loose == 0
					and to.y > was.y + 0.01
					and to.y + Player.TALL > player.walls.above(to) + PlayerGround.HAIR * 0.5
			)
	):
		to = Vector3(was.x, maxf(was.y, player.ground.surface(was)[0]), was.z)
		player.vel = Vector3.ZERO
	player.pos = to
	player.floor_below = floor_y
