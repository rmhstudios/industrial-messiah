class_name PlayerSight
extends RefCounted
## Where an eye may be: short of walls, beside the top of the water, and how the picture leans and dips.

var player: Player
var stand_off := 0.0
var pivot := Vector3.ZERO ## what the camera turns round
var _back_v := 0.0
## how the picture leans in a slide and on walls and how fast that changes, how far a landing presses it down
var bank := Vector2.ZERO
var dip := 0.0
var dip_speed := 0.0
var _side := 1.0
var _over_top := true


func _init(body: Player) -> void:
	player = body


## The way out of the wall one runs along or of the ramp one glides along, level, or ZERO.
func leans_off() -> Vector3:
	if player.gait.mode() == NativeGait.WALL:
		return player.walls.way
	if player.gait.mode() != NativeGait.SURF:
		return Vector3.ZERO
	var face: Vector4 = player.w.terrain.nat.face(player.pos.x, player.pos.z)
	return Vector3(face.x, 0, face.z)


## From behind the picture leans away from a wall and a ramp and a little in a slide, and a landing presses it down:
## springs, so that nothing begins with a
## jolt. Through your own eyes the view stays steady. Turned down with the shaking. -> metres up.
func sway(dt: float) -> float:
	var to := 0.0
	var mode := player.gait.mode()
	var free: bool = (
			player.vehicle == 0
			and player.worm == 0
			and player.stands()
			and not player.dead
			and not player.guide.is_valid()
	)
	if free and not player.grounded and mode >= NativeGait.SURF:
		to = (
				leans_off().dot(Vector3(cos(player.yaw), 0, -sin(player.yaw)))
				* (-0.17 if mode == NativeGait.WALL else -0.085)
		)
	elif free and mode == NativeGait.SLIDE:
		to = 0.035
	bank.y += ((to * Settings.v.shake - bank.x) * 81.0 - bank.y * 18.0) * dt
	bank.x += bank.y * dt
	dip_speed += (-dip * 256.0 - dip_speed * 32.0) * minf(dt, 0.03)
	dip += dip_speed * minf(dt, 0.03)
	return dip * Settings.v.shake


## No eye stands in the surface of the water, half below it: it keeps to the side it is on, and when it has to change
## it is quickly on the other. -> its height.
func beside_top(at: Vector3, dt: float) -> float:
	var y := player.swim.water(at)
	if player.within or y == -INF or player.w.terrain.height(at.x, at.z) > y - Data.SWIM.eye:
		_side = 1.0
		return at.y
	var by := at.y - y
	var least: float = Data.SWIM.eye
	if absf(by) > 3.0:
		_side = signf(by)
		_over_top = by > 0.0
	elif by < -least * 0.5:
		_over_top = false
	elif by > least * 0.5:
		_over_top = true
	_side = move_toward(_side, 1.0 if _over_top else -1.0, dt * 2.0 / Data.SWIM.cross)
	return y + lerpf(minf(by, -least), maxf(by, least), _side * 0.5 + 0.5)


## No eye is under the ground, or under the flood.
func dry(at: Vector3) -> float:
	return maxf(player.w.terrain.height(at.x, at.z), player.w.fac.water)


## How many steps back the camera can go from there before it meets ground or a building.
func free_steps(from: Vector3, back: Vector3, step: float) -> int:
	var far: float = (
			KeepWalls.reach_at(player.w.terrain, from, back, player.solid.reach(from, back, step * 12.0 + 0.3))
			- 0.29
	)
	for i in 12:
		var spot := from + back * step * (i + 1)
		if (
				step * (i + 1) > far
				or player.ground.surface(spot, 0.0)[0] + 0.35 > spot.y
				or not player.overview and player.w.terrain.nat.ceiling(spot.x, spot.z) < spot.y + 0.3
				or player.w.fac.wall(from + back * step * i, spot + back * 0.3)
				or _roof(from + back * step * i, spot + Vector3.UP * 0.3)
				or player.decked() and player.w.feature("village").shut(from + back * step * i, spot)
		):
			return i
	return 12


## Does the camera come closer when something is in between? Else it stays back and looks past it, see `farthest`. Under
## a roof, in the temple, in the caverns, on the Behemoth and within a keep it always does: out there is nothing to see
## but the other side of a wall.
func tied() -> bool:
	return (
			Settings.v.seen
			or player.decked()
			or Data.below(player.pos.x)
			or _under_roof(player.pos)
			or _in_temple(player.pos)
			or KeepWalls.at(player.w.terrain, player.pos) != null
	)


func _under_roof(spot: Vector3) -> bool:
	var room: Factory.B = player.w.fac.piece(Factory.tile(spot), 1)
	return room != null and spot.y < room.level + Data.ROOM_H


func _in_temple(spot: Vector3) -> bool:
	var building: Factory.B = player.w.fac.at(Factory.tile(spot))
	return building != null and building.type == "temple"


## Metres from there to where the camera stands, `most` at most.
func free_way(from: Vector3, back: Vector3, most: float, is_tied: bool) -> float:
	return most / 12.0 * free_steps(from, back, most / 12.0) if is_tied else farthest(from, back, most)


## The farthest place on the way back where a camera can be, whatever lies before it. Searched from the far end, where
## it nearly always is.
func farthest(from: Vector3, back: Vector3, most: float) -> float:
	var step := maxf(most / 48.0, 0.3)
	var way := most
	while way > 0.0 and not _open(from + back * way):
		way -= step
	if way == most:
		return most
	way = maxf(way, 0.0)
	var blocked := minf(way + step, most)
	for i in 5:
		var middle := (way + blocked) * 0.5
		if _open(from + back * middle):
			way = middle
		else:
			blocked = middle
	return way


## Room for a camera: not in the ground, in a building, in or against the wall of a room, under its roof, in the halls
## of the temple or in a keep.
func _open(spot: Vector3) -> bool:
	if (
			player.ground.surface(spot, 0.0)[0] + 0.35 > spot.y
			or player.solid.fills(spot, 0.3)
			or KeepWalls.at(player.w.terrain, spot) != null
			or _in_temple(spot) and player.solid.head(spot) < INF
	):
		return false
	var fac: Factory = player.w.fac
	if fac.shell.is_empty():
		return true
	var one := Vector3(0.3, 0, 0.3)
	var other := Vector3(0.3, 0, -0.3)
	return (
			not (
					_under_roof(spot + Vector3.DOWN * 0.3)
					or fac.wall(spot - one, spot + one, false)
					or fac.wall(spot - other, spot + other, false)
			)
	)


## [from, direction] of the middle of the picture. From behind it begins beside your head: what stands between the
## camera and you is not what you point at.
func gaze() -> Array[Vector3]:
	var from := player.cam.global_position
	var to := -player.cam.global_basis.z
	if (
			not (
					Settings.v.seen
					or player.view.inside()
					or player.vehicle
					or player.worm
					or player.puppet
					or player.dead
					or player.filmed
					or player.view.glass
			)
	):
		from += to * maxf((pivot - from).dot(to), 0.0)
	return [from, to]


func _roof(from: Vector3, to: Vector3) -> bool:
	var room: Factory.B = player.w.fac.piece(Factory.tile(to), 1)
	return room != null and from.y < room.level + Data.ROOM_H and to.y > room.level + Data.ROOM_H - 0.2


## How far the camera stands off. Behind a vehicle it glides on a spring as the way opens or closes, on foot it goes
## there at once.
func ease_back(to: float, dt: float) -> void:
	if not player.vehicle or stand_off <= 0.0:
		stand_off = to
		_back_v = 0.0
		return
	var left := dt
	while left > 0.0:
		var part := minf(left, 0.01)
		left -= part
		_back_v += ((to - stand_off) * 4.0 - _back_v * 4.0) * part
		stand_off += _back_v * part
