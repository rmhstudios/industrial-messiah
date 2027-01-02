class_name PlayerWalk
extends RefCounted
## Feet: how fast they go, what NativeGait makes of the keys, jumps, dashes and where the hips turn.

var player: Player
## where you looked a frame ago; see `heavy`; water over the feet; height of the floor below; way out of the wall
## beside you, metres to it
var yaw_was := 0.0
var is_heavy := false
var wade := 0.0
## The held key jumps at every landing, but only where a press would get through, see command("jump").
## One that brought you up a wall does so again only once it was let go, or you would hop off the top.
var climbed := false
var legs_pace: float = Data.PACE.walk ## how fast the legs go now
var _dust := 0.0 ## metres since the last cloud
var push := Vector3.ZERO ## what the water underfoot adds, m/s


func _init(body: Player) -> void:
	player = body


func wish() -> Vector3:
	if player.sky.on():
		return Vector3.ZERO
	var stick := Pad.move() if player.control else Vector2.ZERO
	var walked := player.keys()
	var direction := Vector3(walked.x + stick.x, 0, walked.y + stick.y).rotated(Vector3.UP, player.yaw)
	return direction.limit_length(1.0) if direction.length() > 0.1 else Vector3.ZERO


## How fast you go at most.
func best(sneak: bool) -> float:
	var run: bool = (
			player.held("run")
			and not sneak
			and not player.bound
			and player.act == 0
			and player.w.mod("run") > 0.0
	)
	var sp: float = (
			(Data.PACE.sneak if sneak else (Data.PACE.run if run else Data.PACE.walk))
			* player.pace
			* player.w.mod("pace")
	)
	if run:
		for feature: Feature in player.w.features.values():
			sp *= feature.pace()
	return sp


func physics(dt: float) -> void:
	var wd := wish()
	var sneak := player.held("sneak")
	var stood_on := player.ground.surface(player.pos)
	var swerve := angle_difference(yaw_was, player.yaw)
	var whole := dt
	yaw_was = player.yaw
	is_heavy = player.heavy()
	if (
			player.on == 0
			and not player.climbing.way_over
			and player.pos.y < player.w.terrain.level - 0.05
			and player.w.terrain.frozen(player.p2())
			and not player.w.dry(player.pos)
	):
		surface_up(whole, sneak)
		return
	if not player.climbing.way_over and player.swim.update(dt, wd, swerve, stood_on[0]):
		return
	if player.climbing.way_over or player.climbing.climbs(wd):
		dt -= player.climbing.vault(dt)
		stood_on = player.ground.surface(player.pos)
	elif player.climbing.grips(wd):
		dt -= player.climbing.along(dt, wd)
		stood_on = player.ground.surface(player.pos)
	if dt <= 0.0:
		turn_hips(whole, wd)
		player.signs.pose_body(whole, sneak, false, false, 0.0)
		return
	var slow := (
			sneak
			and player.grounded
			and player.gait.mode() != NativeGait.SLIDE
			and Vector2(player.vel.x, player.vel.z).length() <= Data.GAIT.slide_from
	)
	var sp := best(slow)
	var sand: bool = not player.w.terrain.is_rock(player.pos.x, player.pos.z) and stood_on[1] == null
	if sand and player.grounded and not slow:
		sp *= Data.PACE.sand
	wade = clampf(player.w.pool.deep(player.pos), 0.0, 1.4) if player.grounded else 0.0
	if wade > 0.0:
		sp *= 1.0 - Data.PACE.wading * minf(wade, 1.0)
	push = Vector3.ZERO
	# crouched one holds against it, in a slide the feet hold nothing
	if player.grounded and stood_on[1] and stood_on[1].kind == "belt":
		push = (
				BuildView.dirv(stood_on[1].rot)
				* float(stood_on[1].def.speed)
				* Data.PACE.belt
				* (1.0 if player.w.pool.nat.deep(player.pos).x > 0.0 else 0.0)
				* (Data.GAIT.brace if slow else 1.0)
		)
	# a river takes you along
	elif wade > 0.25:
		var current: Vector2 = player.w.garden.nat.stream_at(Vector2(player.pos.x, player.pos.z))
		push = Vector3(current.x, 0, current.y) * minf(wade, 1.0) * Data.PACE.river * player.w.garden.rush
	var pieces := maxi(ceili(dt * 120.0 - 0.01), ceili((player.vel + push).length() * dt / Player.PIECE))
	var up: float = player.w.terrain.height(player.pos.x + wd.x, player.pos.z + wd.z) - player.pos.y
	var sea := player.swim.water()
	for i in pieces:
		piece(dt / pieces, wd.rotated(Vector3.UP, -swerve * (pieces - 1 - i) / pieces), swerve / pieces, sp, up)
		# in the middle of a picture, so a fall goes as deep at every rate
		if (
				not player.grounded
				and player.pos.y < sea - Data.FLOOD.stand
				and i < pieces - 1
				and player.swim.update(
						dt * (pieces - 1 - i) / pieces,
						wd,
						swerve * (pieces - 1 - i) / pieces,
						player.ground.surface(player.pos)[0]
				)
		):
			return
	turn_hips(whole, wd)
	player.signs.pose_body(whole, sneak, wd.length() > 0.1, sand, player.pos.y - player.floor_below)
	if player.gait.mode() in [NativeGait.SLIDE, NativeGait.SURF]:
		_scrape(dt, sand)


## Under the ice, which only happens to whoever was in the water as it formed, or came into a corner of it: up onto
## it, gently.
func surface_up(dt: float, sneak: bool) -> void:
	player.swims = false
	player.gait.let_go()
	player.vel = Vector3.ZERO
	push = Vector3.ZERO
	wade = 0.0
	var top: float = player.w.terrain.level
	player.pos.y = move_toward(player.pos.y, top, maxf(1.5, (top - player.pos.y) * 3.0) * dt)
	player.grounded = player.pos.y >= top - 0.05
	player.floor_below = player.pos.y
	player.ground_speed = 0.0
	turn_hips(dt, Vector3.ZERO)
	player.signs.pose_body(dt, sneak, false, false, 0.0)


func ask() -> int:
	return (
			(NativeGait.LOW if player.held("sneak") else 0)
			| (NativeGait.HEAVY if is_heavy else 0)
			| (NativeGait.FLOWN if player.flight.launched else 0)
			| (NativeGait.HOP if _hops() else 0)
	)


func _hops() -> bool:
	if not player.held("jump"):
		climbed = false
	return (
			player.held("jump")
			and not climbed
			and player.afoot()
			and player.stands()
			and not player.bound
			and not player.idle()
			and not player.tumbling
			and not player.guide.is_valid()
			and not player.sky.on()
	)


func jump() -> void:
	if player.climbing.way_over:
		return
	if player.clings():
		climbed = false
		player.vel = player.gait.kick(player.vel, player.walls.way)
		Sfx.play("cloth", player.pos)
		return
	if player.swims:
		if (player.gait.dived() or not player.climbing.climbs(wish(), true)) and player.dives():
			player.gait.want()
		return
	var may := not player.decked() and not player.bound
	is_heavy = player.heavy()
	if may and not player.flight.launched and player.climbing.climbs(wish(), true):
		return
	if player.grounded or player.gait.late() and not player.flight.launched:
		player.vel = player.gait.leap(player.vel, wade, Data.PACE.run)
		_left()
		return
	# or it is for the ground, which is near
	if (
			not player.bound
			and not is_heavy
			and not player.flight.launched
			and player.vel.y * float(Data.GAIT.early) + player.pos.y > player.floor_below
	):
		if may:
			var wall_way := player.walls.way if player.gait.mode() == NativeGait.WALL else player.walls.beside()
			var kicked: Vector3 = player.gait.kick(player.vel, wall_way) if wall_way else player.vel
			if kicked != player.vel:
				player.vel = kicked
				Sfx.play("cloth", player.pos)
				player.w.fx.burst("step", player.pos - wall_way * player.walls.wall_gap)
				return
		# over water a press on the way in is for the leap out of it
		if player.vel.y * float(Data.GAIT.early) + player.pos.y > player.swim.water():
			if player.gait.may_air():
				player.vel = player.gait.air_jump(player.vel)
				Sfx.play("cloth", player.pos)
				player.w.fx.burst("step", player.pos)
				return
			if not player.gait.aired():
				player.w.hud.gasps()
	player.gait.want()


func _left() -> void:
	player.grounded = false
	Sfx.play("cloth", player.pos)


func dash() -> void:
	var wd := wish()
	if player.swims:
		player.swim.surge(wd)
	else:
		player.vel = player.gait.dash(player.vel, wd if wd.length() > 0.1 else -player.fwd(), player.grounded)
	player.deeds.unward()
	player.dodge_t = Data.GAIT.unhurt
	player.act = 0
	Sfx.play("cloth", player.pos)
	Sfx.play("swing", player.pos, 0.35, 0.8)
	if player.grounded and not player.swims:
		player.w.fx.burst("land", player.pos)


## A blow carries you forward, but nobody gets faster than a run by hitting the air.
func lunge(by: float) -> void:
	player.vel += player.fwd() * clampf(Data.PACE.run + Data.ARMS.lunge - player.vel.dot(player.fwd()), 0.0, by)


func piece(span: float, wd: Vector3, yawed: float, sp: float, up: float) -> void:
	var floor_way := Vector3.ZERO
	var mode := player.gait.mode()
	var surfs := not player.grounded and mode == NativeGait.SURF
	player.walls.way = Vector3.ZERO
	if player.grounded and player.ground.built:
		floor_way = Vector3.UP
	elif player.grounded or surfs:
		var face: Vector4 = player.w.terrain.nat.face(player.pos.x, player.pos.z)
		floor_way = Vector3(face.x, face.y, face.z)
		# who stands on a ramp does not slide on it
		if player.grounded and face.y < Data.GAIT.floor:
			floor_way = Vector3(face.x, 0.0, face.z).normalized() * 0.72 + Vector3.UP * 0.6939
	elif (
			not is_heavy
			and not player.flight.launched
			and Vector2(player.vel.x, player.vel.z).length() > Data.GAIT.wall_from * 0.7
	):
		player.walls.way = player.walls.beside(true)
	stride(span, wd, sp, up, floor_way, player.walls.way, yawed)
	if surfs and player.gait.mode() == NativeGait.GROUND:
		player.grounded = true
	var mv: Vector3 = player.gait.way() + push * span
	# it bends, you keep to it
	if player.gait.mode() == NativeGait.WALL:
		mv -= (
				player.walls.way
				* clampf((player.walls.wall_gap - 0.45) * minf(span * 14.0, 1.0), -3.0 * span, 3.0 * span)
		)
	player.ground.go(mv, span)


## What a slide leaves behind.
func _scrape(dt: float, sand: bool) -> void:
	_dust += player.ground_speed * dt
	if _dust < 1.1:
		return
	_dust = 0.0
	player.w.fx.burst("step", player.pos)
	player.w.tv.stamp(player.pos, atan2(-player.vel.x, -player.vel.z), 0.5, 1.2, 0.07, 0.04)
	Sfx.play("sift" if sand else "cloth", player.pos, 0.4)


## What the legs make of a wish, the same on the ground and on the deck. up: metres it rises within the next one.
## floor, wall: the way out of what is touched.
func stride(
		dt: float,
		wd: Vector3,
		sp: float,
		up: float,
		floor_ := Vector3.UP,
		wall := Vector3.ZERO,
		yawed := 0.0
) -> void:
	if player.blade.only == Arms.SPEAR_SET:
		sp *= Data.PACE.spear_set
	elif player.act == Figures.HEAVY or player.anim & 31 == Figures.MINE or player.tools.kneel_t > 0.0:
		sp *= Data.PACE.laden
	elif player.anim & 31 == Figures.BLOCK or player.act:
		sp *= Data.PACE.guarded
	legs_pace = sp
	if player.grounded:
		sp /= 1.0 + maxf(0.0, up) * Data.PACE.uphill
	player.dodge_t = maxf(0.0, player.dodge_t - dt)
	if not player.grounded and floor_ == Vector3.UP:
		floor_ = Vector3.ZERO
	if player.grounded and player.gait.mode() == NativeGait.SURF:
		player.vel = player.gait.touch(player.vel, floor_, ask())
	player.vel = player.gait.step(dt, player.vel, wd, yawed, sp, floor_, wall, wade, ask())
	if player.grounded and player.gait.mode() == NativeGait.AIR:
		_left()


## Where hips and chest turn to.
func turn_hips(dt: float, wd: Vector3) -> void:
	player.ground_speed = Vector2(player.vel.x, player.vel.z).length()
	if player.clings():
		player.body_yaw = lerp_angle(
				player.body_yaw,
				atan2(player.walls.way.x, player.walls.way.z),
				1.0 - exp(-dt * 14.0)
		)
		return
	# a slide, a ramp, a wall: the way one goes
	var face := wd if player.act == 0 and not player.rmb and not player.lmb else player.fwd()
	if face == wd and player.ground_speed > 1.0 and player.gait.mode() >= NativeGait.SLIDE:
		face = player.vel / player.ground_speed
	if face.length() > 0.1:
		player.body_yaw = lerp_angle(player.body_yaw, atan2(-face.x, -face.z), 1.0 - exp(-dt * 20.0))
	elif player.view.seeing(): # standing: the hips follow once the eyes have gone far enough
		var off := absf(angle_difference(player.body_yaw, player.yaw))
		if off > 0.7:
			player.turning = true
		if player.turning:
			player.body_yaw = rotate_toward(player.body_yaw, player.yaw, dt * (3.0 + off * 6.0))
			player.turning = off > 0.08
	elif player.weapon == 1: # sword drawn and standing: turn on the spot once the eyes have gone far enough
		var off := absf(angle_difference(player.body_yaw, player.yaw))
		if off > 1.0:
			player.turning = true
		if player.turning:
			player.body_yaw = rotate_toward(player.body_yaw, player.yaw, dt * 5.0)
			player.turning = off > 0.12
