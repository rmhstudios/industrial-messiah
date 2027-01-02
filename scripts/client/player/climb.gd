class_name PlayerClimb
extends RefCounted
## Over what ends near enough above the feet in one go, and hand over hand up what does not.

var player: Player
## [from, to, seconds of it, how long, velocity after it, where you are] while you climb over something
var way_over := []
var _reached := 0.0 ## metres since the last hold
var _out_by := 0.45 ## metres from the wall. Under a ledge the body hangs out as far as the arms go, to get past it


func _init(body: Player) -> void:
	player = body


## Does what you go towards end so near above the feet that you climb over it? pressed: with a jump, else only in the
## air or while the key is held.
func climbs(wd: Vector3, pressed := false) -> bool:
	if (
			player.bound
			or player.flight.launched
			or wd.length() < 0.1
			or player.gait.mode() == NativeGait.SURF and not player.grounded
			or (player.grounded or player.swims) and not pressed and not player.held("jump")
	):
		return false
	var way := wd.normalized()
	if (player.gait.mode() == NativeGait.WALL or player.clings()) and way.dot(player.walls.way) > -0.7:
		return false
	for far: float in [0.45, 0.85]:
		var ahead := player.pos + way * far
		var top: float = player.solid.ground(Vector3(ahead.x, player.pos.y + Data.GAIT.vault.y, ahead.z), 0.0).x
		if not player.w.fac.shell.is_empty():
			var wall_piece: Factory.B = player.w.fac.wall(player.pos + Vector3.UP * 0.1, ahead + Vector3.UP * 0.1)
			if wall_piece:
				top = maxf(top, wall_piece.level + Data.ROOM_H)
			var room: Factory.B = player.w.fac.piece(Factory.tile(ahead), 1)
			if room and player.walls.ceiling(ahead) < INF and player.walls.ceiling(player.pos) == INF:
				top = maxf(top, room.level + Data.ROOM_H + 0.25)
		# the lip of a cliff
		var y: float = player.w.terrain.height(ahead.x, ahead.z)
		if (
				y > top
				and y - player.pos.y > Data.GAIT.vault.x
				and (
						(player.w.terrain.nat.face(ahead.x + way.x * 0.45, ahead.z + way.z * 0.45) as Vector4).y
						> Data.GAIT.floor
				)
				and (
						(
								(
										player
										.w
										.terrain
										.nat
										.face(
												player.pos.x + way.x * far * 0.5,
												player.pos.z + way.z * far * 0.5
										) as Vector4
								).y
						)
						< Data.GAIT.ramp
				)
		):
			top = y
		var rise := top - player.pos.y
		if rise < Data.GAIT.vault.x or rise > Data.GAIT.vault.y:
			continue
		var to := ahead + way * 0.45
		to.y = top + 0.1
		var landing := player.ground.surface(to)
		if landing.size() > 2 or landing[0] > top + 0.6:
			continue
		to.y = landing[0] if landing[0] > top - 0.3 else top + 0.02
		if (
				(
						minf(player.walls.above(player.pos), minf(player.walls.above(ahead), player.walls.above(to)))
						< to.y + Player.TALL
				)
				or player.w.fac.wall(Vector3(player.pos.x, to.y + 0.3, player.pos.z), to + Vector3.UP * 0.3)
		):
			continue
		var part := inverse_lerp(Data.GAIT.vault.x, Data.GAIT.vault.y, rise)
		var hv := Vector3(player.vel.x, 0, player.vel.z)
		if hv.dot(way) < Data.GAIT.vault_out:
			hv = way * float(Data.GAIT.vault_out)
		# straight over it, or up first and then over
		var bend := 1.5
		if not _free(player.pos, to, bend):
			bend = 3.0
			if not _free(player.pos, to, bend):
				continue
		way_over = [
			player.pos,
			to,
			0.0,
			lerpf(Data.GAIT.vault_time.x, Data.GAIT.vault_time.y, part),
			hv,
			player.pos,
			bend,
		]
		player.swims = false
		player.gait.let_go()
		player.gait.forget()
		Sfx.play("cloth", player.pos)
		return true
	return false


## Where a body that climbs from a to b is after that part of the time. bend: how much later it goes over than up.
static func _arch(from: Vector3, to: Vector3, part: float, bend: float) -> Vector3:
	var point := from.lerp(to, pow(part, bend))
	point.y = lerpf(from.y, to.y, sin(part * PI * 0.5))
	return point


## Nothing solid on that way? Who is in something already may always get out.
func _free(from: Vector3, to: Vector3, bend: float) -> bool:
	return (
			player.feet.loose != 0
			or not range(1, 24).any(func(i): return player.solid.caught(_arch(from, to, i / 24.0, bend), Solid.STEP))
	)


## A part of the way over it. -> the seconds that took.
func vault(dt: float) -> float:
	# something else took you elsewhere
	var crossing := way_over
	if player.pos.distance_to(crossing[5]) > 0.5:
		way_over = []
		return 0.0
	var by := minf(dt, crossing[3] - crossing[2])
	crossing[2] += by
	var part: float = crossing[2] / crossing[3]
	var from: Vector3 = crossing[0]
	var to: Vector3 = crossing[1]
	player.pos = _arch(from, to, part, crossing[6])
	player.pos.y = maxf(player.pos.y, player.w.terrain.height(player.pos.x, player.pos.z))
	crossing[5] = player.pos
	player.vel = crossing[4]
	player.grounded = false
	player.dodge_t = maxf(0.0, player.dodge_t - by)
	player.floor_below = player.pos.y
	if part >= 1.0:
		way_over = []
		player.pos = to
		var floor_y: float = player.ground.surface(player.pos)[0]
		player.grounded = player.pos.y - floor_y < 0.05
		player.floor_below = floor_y
		player.ground.built = true
		player.vel = player.gait.touch(player.vel, Vector3.UP, player.walk.ask()) if player.grounded else player.vel
		Sfx.play("step_rock", player.pos, 0.5)
	return by


## Do the hands have hold of a wall, or get it now?
func grips(wd: Vector3) -> bool:
	if player.clings():
		return true
	if (
			wd.length() < 0.5
			or player.walk.is_heavy
			or player.bound
			or player.flight.launched
			or player.swims
			or player.ground.built and player.grounded
			or player.act
			or player.lmb
			or player.rmb
			or player.builder.build != ""
			or player.builder.removing
			or player.gait.dashing()
			or player.tools.do_t > 0.0
			or player.tools.kneel_t > 0.0
			or player.held("sneak")
	):
		return false
	var way := wd.normalized()
	_out_by = 0.45
	if player.grounded:
		var face: Vector4 = player.w.terrain.nat.wall(player.pos, Data.GAIT.reach, Data.GAIT.climb_from)
		if (
				face.w == 0.0
				or way.x * face.x + way.z * face.z > -0.7
				or (
						player.w.terrain.height(player.pos.x - face.x * 1.2, player.pos.z - face.z * 1.2)
						< player.pos.y + Data.GAIT.climb_tall
				)
				or player.solid.beside(player.pos, face.y)
		):
			return false
		player.walls.way = Vector3(face.x, 0, face.z)
		player.walls.on_land = true
	else:
		if (
				player.gait.mode() not in [NativeGait.AIR, NativeGait.WALL]
				or player.vel.y > Data.GAIT.climb_catch
				or not player.held("jump")
				or player.pos.y - player.ground.surface(player.pos)[0] < 0.2
		):
			return false
		player.walls.way = player.walls.beside(false, true)
		if player.walls.way == Vector3.ZERO or way.dot(player.walls.way) > -0.7:
			return false
	# the rock of the caverns is there to be dug, and cloud holds no hand
	if player.walls.on_land and Data.apart(player.pos.x) or not player.gait.grab(player.walls.on_land):
		return false
	player.grounded = false
	player.walk.climbed = player.held("jump")
	player.deeds.drop_work()
	Sfx.play("cloth", player.pos)
	return true


## A part of the way along a wall. -> the seconds until that was over.
func along(dt: float, wd: Vector3) -> float:
	var pieces := maxi(1, ceili(dt * 120.0 - 0.01))
	var span := dt / pieces
	player.walls.way = player.walls.beside(false, true)
	for i in pieces:
		if player.walls.way == Vector3.ZERO or player.walk.is_heavy or player.bound or player.held("sneak"):
			player.gait.let_go()
			return span * i
		# who looks a little aside still goes straight up
		var into := -wd.dot(player.walls.way)
		var side := wd + player.walls.way * into
		if side.length() < absf(into) * 0.6:
			side = Vector3.ZERO
			into = wd.length() * signf(into)
		var was := player.pos
		var rock := player.walls.on_land
		var out := player.walls.way
		# up along the rock, which leans
		if rock:
			var face: Vector4 = (
					player
					.w
					.terrain
					.nat
					.face(
							player.pos.x - player.walls.way.x * player.walls.wall_gap,
							player.pos.z - player.walls.way.z * player.walls.wall_gap
					)
			)
			out = Vector3(face.x, face.y, face.z)
		player.vel = player.gait.climb(
				span,
				player.vel,
				out,
				side + (Vector3.UP - out * out.y).normalized() * into,
				player.held("run"),
				rock
		)
		if not player.clings():
			player.w.hud.gasps()
			return span * i
		player.ground.go(
				player.gait.way()
				- (
						player.walls.way
						* clampf((player.walls.wall_gap - _out_by) * minf(span * 14.0, 1.0), -3.0 * span, 3.0 * span)
				),
				span
		)
		# the steep foot of a cliff: too steep to stand on, but no wall any more, and the hands would hold one above
		# it for good
		if (
				rock
				and into < 0.0
				and player.pos.y - player.floor_below < 0.05
				and (player.w.terrain.nat.face(player.pos.x, player.pos.z) as Vector4).y > Data.GAIT.climb_to
		):
			player.gait.let_go()
			return span * (i + 1)
		var stuck: bool = into > 0.3 and player.pos.y - was.y < player.gait.way().y * 0.3
		_out_by = move_toward(_out_by, 0.95 if stuck else 0.45, span * (2.0 if stuck else 0.6))
		if player.grounded:
			if into <= 0.0:
				return span * (i + 1)
			# past a ledge under the feet, or off the ground
			player.grounded = false
			player.gait.grab(true)
		player.walls.way = player.walls.beside(false, true)
		# there is nothing to hold on to. Where rock gets less steep the feet take over
		if (
				player.walls.way == Vector3.ZERO
				and not (rock and player.pos.y - player.w.terrain.height(player.pos.x, player.pos.z) < 1.2)
		):
			player.pos = was
			player.vel = Vector3.ZERO
			player.walls.way = player.walls.beside(false, true)
		_reached += player.pos.distance_to(was)
		if _reached > 0.8:
			_reached = 0.0
			Sfx.play("step_rock", player.pos, 0.25)
	return dt
