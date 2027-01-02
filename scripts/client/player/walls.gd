class_name PlayerWalls
extends RefCounted
## What stands beside and over the body: the wall within reach, the roof, and what one slides along on the way past.

const PANE := 0.15 ## metres from the edge of its tile to the face of such a wall

var player: Player
var way := Vector3.ZERO
var wall_gap := 0.0
var on_land := false ## it is land and not built


func _init(body: Player) -> void:
	player = body


## Metres from there to the face of the wall of a room at the edge of the tile that way, INF for none.
func panel(at: Vector3, direction: Vector3) -> float:
	var x := at.x if direction.x else at.z
	var gap := absf((floorf(x * 0.5) + (1.0 if direction.x + direction.z > 0.0 else 0.0)) * 2.0 - x)
	var walled: bool = player.w.fac.wall(at + Vector3.UP, at + Vector3.UP + direction * (gap + 0.05), false) != null
	return maxf(gap - PANE, 0.0) if walled else INF


## The way out of the nearest wall within reach of a body in the air, or ZERO: rooms as squarely as they stand,
## buildings as they look, cliffs rounded.
## aside: only what one could run along. hands: what they hold on to, which may be narrower and less steep.
func beside(aside := false, by_hands := false) -> Vector3:
	var far: float = Data.GAIT.climb_reach if by_hands and player.clings() else Data.GAIT.reach
	on_land = false
	var best := Vector3.ZERO
	wall_gap = far
	var hv := Vector3(player.vel.x, 0, player.vel.z).normalized()
	if player.feet.loose:
		return best
	if not player.w.fac.shell.is_empty():
		for direction: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			if aside and absf(hv.dot(direction)) > 0.8:
				continue
			var gap := panel(player.pos, direction)
			if gap < wall_gap:
				best = -direction
				wall_gap = gap
	var found: Vector3 = (
			player.solid.hold(player.pos, wall_gap) if by_hands
			else player.solid.beside(player.pos, wall_gap)
	)
	var normal := Vector3(found.x, 0, found.z)
	if found and not (aside and absf(hv.dot(normal)) > 0.8):
		best = normal
		wall_gap = found.y
	var rock: Vector4 = player.w.terrain.nat.wall(player.pos, far, Data.GAIT.climb_to if by_hands else Data.GAIT.ramp)
	if rock.w > 0.0 and rock.y < wall_gap:
		best = Vector3(rock.x, 0, rock.z)
		wall_gap = rock.y
		on_land = true
	return best


## How high the roof of a room over that place is, for whoever is below it. Buildings: `NativeSolid.head`.
func ceiling(point: Vector3) -> float:
	if player.w.fac.shell.is_empty() or Data.below(point.x):
		return player.w.terrain.nat.ceiling(point.x, point.z)
	var room: Factory.B = player.w.fac.piece(Factory.tile(point), 1)
	return room.level + Data.ROOM_H if room and point.y + 0.55 < room.level + Data.ROOM_H else INF


## The same with whatever hangs or stands there.
func above(point: Vector3) -> float:
	return minf(ceiling(point), player.solid.head(point))


## Up or down by so much, and up no further than what is over the head. -> how high above the feet the floor may be now:
## as high as it was for the way along the ground before. Else an edge one just came over is a wall after a fall of a
## few centimetres, and one is in it.
func rise(by: float) -> float:
	if by > 0.0 and player.feet.loose == 0:
		var most := maxf(
				KeepWalls.head_at(player.w.terrain, player.pos, player.solid.head(player.pos))
				- Solid.TALL
				- player.pos.y,
				0.0
		)
		if by > most:
			by = most
			player.vel.y = 0.0
	player.pos.y += by
	return Solid.STEP + maxf(0.0, -by)


## Along the ground, sliding along whatever is in the way. Says which ways were free, as 1 or 0.
func slide(mv: Vector3) -> Vector3:
	var gone := round_about(
			KeepWalls.body(
					player.w.terrain,
					player.pos,
					player.feet.go(player.pos, mv, player.ground.low_at(player.pos), player.w.ents.now)
			)
	)
	player.pos = gone[0]
	return gone[1]


## The same for a body at `from`, whoever it belongs to: [where it comes to, which ways were free]. Caught in
## something solid nothing holds it.
func slid(from: Vector3, mv: Vector3) -> Array:
	return round_about(
			KeepWalls.body(
					player.w.terrain,
					from,
					player.feet.by(from, mv, 2 if player.solid.caught(from, Solid.STEP) else 0)
			)
	)


## Round what grows and stands about.
func round_about(gone: Array) -> Array:
	var at: Vector3 = gone[0]
	var free: Vector3 = gone[1]
	var past: Vector2 = player.w.garden.nat.round(Vector2(at.x, at.z), 0.30)
	for feature: Feature in player.w.features.values():
		past = feature.round(past, 0.30)
	past = player.w.terrain.nat.hem(past, Player.EDGE)
	return [Vector3(past.x, at.y, past.y), free]
