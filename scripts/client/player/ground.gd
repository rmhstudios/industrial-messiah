class_name PlayerGround
extends RefCounted
## Where the body gets to: the floor under it, what is built and the land that is too steep to stand on.

## metres a head may be in a roof before somebody must have built it into them. Nobody gets that far by themselves
const HAIR := 0.005

var player: Player
var built := false ## the floor under the feet is built


func _init(body: Player) -> void:
	player = body


## [height of the floor, the building of that tile or null], and a third entry where no body can stand: in or too
## close to something solid.
func surface(point: Vector3, step := Solid.STEP) -> Array:
	var floor_y: float = player.w.terrain.height(point.x, point.z)
	var building: Factory.B = player.w.fac.at(Vector2i(floori(point.x * 0.5), floori(point.z * 0.5)))
	var mosaic: float = player.w.fac.deck(point, step)
	if not is_nan(mosaic) and (point.y + step >= mosaic or building == null):
		floor_y = maxf(floor_y, mosaic)
	if building and not building.data.has("xf"):
		building = null
	# you wade in a stream and step up on its banks
	if building and building.kind == "belt":
		floor_y = maxf(floor_y, building.data.xf.origin.y + (0.07 if player.w.pool.nat.deep(point).x > 0.0 else 0.40))
	var shape: Vector2 = player.solid.ground(point, step)
	floor_y = KeepWalls.floor_at(player.w.terrain, point, step, maxf(floor_y, shape.x))
	return [floor_y, building, true] if shape.y > 0.0 else [floor_y, building]


## Height of the ground or of a mosaic floor there, whatever stands on it.
func low_at(point: Vector3) -> float:
	var mosaic: float = player.w.fac.deck(point)
	return maxf(player.w.terrain.height(point.x, point.z), -INF if is_nan(mosaic) else mosaic)


## Where the body gets to and what it meets there.
func go(mv: Vector3, span: float) -> void:
	var was := player.pos
	var level := Vector3(mv.x, 0, mv.z)
	var to: Vector3 = player.walls.round_about(
			player.feet.go(player.pos, level, low_at(player.pos), player.w.ents.now)
	)[0]
	player.vel = turned(player.vel, to - was - level, span)
	# a beam
	if mv.y > 0.0 and player.feet.loose == 0:
		var most := maxf(player.solid.head(to) - Player.TALL - was.y, 0.0)
		if mv.y > most:
			mv.y = most
			player.vel.y = minf(player.vel.y, 0.0)
	to.y += mv.y
	var top := player.walls.ceiling(to)
	var free := was.y + Player.TALL > player.walls.ceiling(was) + HAIR
	# a roof somebody built into you lets you go wherever that is not up
	if free:
		player.vel.y = minf(player.vel.y, 0.0)
		to.y = minf(to.y, was.y)
	elif to.y + Player.TALL > top + HAIR:
		# the edge of a roof
		if player.vel.y <= 0.0 or was.y + Player.TALL > top + HAIR or player.walls.ceiling(was) > top:
			to = Vector3(was.x, to.y, was.z)
			player.vel.x = 0.0
			player.vel.z = 0.0
			top = player.walls.ceiling(to)
		if to.y + Player.TALL > top:
			to.y = maxf(top - Player.TALL, minf(was.y, to.y))
			player.vel.y = minf(player.vel.y, 0.0)
	var floor_y: float = surface(to, Solid.STEP + maxf(was.y - to.y, 0.0))[0]
	var land: bool = floor_y <= player.w.terrain.height(to.x, to.z) + 0.001
	var surfs := not player.grounded and player.gait.mode() == NativeGait.SURF
	if player.swims:
		player.swim.bed(was, to, floor_y, free, span)
		return
	if land:
		var face: Vector4 = player.w.terrain.nat.face(to.x, to.z)
		if face.y < Data.GAIT.floor + (0.03 if surfs else 0.0):
			built = false
			steep(was, to, face, floor_y, span)
			return
	# no step up into a roof
	if (
			not free
			and floor_y > was.y + 0.01
			and floor_y - player.sink + Player.TALL > player.walls.ceiling(to) + HAIR * 0.5
	):
		to = Vector3(was.x, minf(was.y, to.y), was.z)
		player.vel.x = 0.0
		player.vel.z = 0.0
		floor_y = surface(to)[0]
		land = floor_y <= player.w.terrain.height(to.x, to.z) + 0.001
	player.floor_below = floor_y - player.sink
	var drop := to.y - player.floor_below
	if (
			drop <= 0.0
			or player.grounded and player.vel.y <= 0.0 and drop < 0.45 and (not land or drop < Player.STICK * span)
	):
		built = not land
		player.pos = Vector3(to.x, player.floor_below, to.z)
		touch(player.pos)
	else:
		player.pos = to
		player.grounded = false


## What is left of a velocity when something put the body `by` beside where it would have been, within so many
## seconds: it loses what led into that, and no more.
static func turned(velocity: Vector3, by: Vector3, span: float) -> Vector3:
	var far := by.length()
	if far < 0.0001:
		return velocity
	var direction := by / far
	return velocity - direction * clampf(velocity.dot(direction), -far / span, 0.0)


## A few centimetres aside, off a face.
func aside(from: Vector3, by: Vector3) -> Vector3:
	return player.walls.round_about(player.feet.by(from, by, player.feet.loose))[0]


## On land too steep to stand on. Who comes fast or through the air meets it as a face, who walks climbs it slowly.
func steep(was: Vector3, to: Vector3, face: Vector4, floor_y: float, span: float) -> void:
	var nat: NativeTerrain = player.w.terrain.nat
	var out := Vector3(face.x, 0, face.z).normalized()
	var hv := Vector3(player.vel.x, 0, player.vel.z)
	if (
			player.grounded
			and not player.gait.dashing()
			and hv.length() < maxf(Data.GAIT.surf_from, player.walk.legs_pace + 1.0)
			and not (hv.length() > Data.GAIT.slide_from and not player.walk.is_heavy and player.held("sneak"))
	):
		var tan_ := sqrt(1.0 - face.y * face.y) / face.y
		var into := -hv.dot(out)
		var most := player.walk.legs_pace / (1.0 + 1.1 * tan_)
		if into > most:
			var back := out * (into - most)
			player.vel += back
			to = aside(to, back * span)
			floor_y = surface(to)[0]
		player.floor_below = floor_y - player.sink
		if to.y - player.floor_below > minf(0.45, Player.STICK * span):
			player.grounded = false
			player.pos = to
			return
		player.pos = Vector3(to.x, player.floor_below, to.z)
		touch(player.pos)
		return
	var surfs := not player.grounded and player.gait.mode() == NativeGait.SURF
	var way := Vector2(player.vel.x, player.vel.z)
	var touched := false
	var normal := Vector3(face.x, face.y, face.z)
	var y := maxf(face.w + nat.clear(to.x, to.z, way) / face.y, floor_y)
	for i in 4:
		var deep := y - to.y
		if deep <= 0.001:
			break
		touched = true
		to = aside(to, Vector3(face.x, 0, face.z) * deep * face.y)
		to.y += deep * face.y * face.y
		face = nat.face(to.x, to.z)
		normal = Vector3(face.x, face.y, face.z)
		y = maxf(face.w + nat.clear(to.x, to.z, way) / face.y, surface(to)[0])
	player.floor_below = y
	if not touched:
		# it stays on the face over its bumps
		if surfs and (to.y - y) * face.y < 0.3 and player.vel.dot(normal) < 0.5:
			to.y = y
			touched = true
		else:
			player.pos = to
			player.grounded = false
			return
	# a corner: no further
	if y - to.y > 0.4:
		to = Vector3(was.x, maxf(was.y, surface(was)[0]), was.z)
	else:
		to.y = maxf(to.y, y)
	player.pos = to
	floor_y = surface(player.pos)[0] - player.sink
	var near := player.pos.y - floor_y < 0.45
	player.vel = player.gait.meet(player.vel, normal, near)
	if player.flight.launched:
		player.flight.ended(player.pos)
	if near and player.gait.mode() == NativeGait.GROUND:
		player.floor_below = floor_y
		player.pos.y = floor_y
		touch(player.pos)
	else:
		player.grounded = false


## Feet on the floor at `at`.
func touch(at: Vector3) -> void:
	if not player.grounded:
		if player.vel.y < -7.0:
			player.w.fx.burst("land", at)
			Sfx.play("land", player.pos)
			player.trauma = maxf(player.trauma, minf(0.6, -player.vel.y * 0.02))
			if player.on == 0:
				player.w.tv.stamp(at, player.yaw, 0.5, 0.5, 0.14, 0.06)
		player.sight.dip_speed -= minf(-player.vel.y * 0.16, 3.0)
		var face: Vector4 = (
				player.w.terrain.nat.face(at.x, at.z) if player.on == 0 and not built
				else Vector4(0, 1, 0, 0)
		)
		player.vel = player.gait.touch(player.vel, Vector3(face.x, face.y, face.z), player.walk.ask())
	if player.flight.launched:
		player.flight.ended(at)
	player.vel.y = 0.0
	player.grounded = true
