class_name SimVehicles
extends RefCounted
## Getting on and off what is driven, flown or ridden, and what of it comes down by itself.

var sim: Sim
var _fold := {} ## id of what flies -> seconds until its wings fold


func _init(world: Sim) -> void:
	sim = world


func self_drive(entity: Sim.Ent, on: bool) -> void:
	entity.auto = on
	entity.state = "seek"
	entity.dig = false
	entity.pad = 0
	if on:
		sim.ach("autopilot")
		sim.stats.autos = 1


func leave_wheel(player: Sim.P) -> void:
	dismount(player)
	var vehicle_: Sim.Ent = sim.ents.get(player.vehicle)
	if vehicle_:
		vehicle_.driver = 0
		vehicle_.dig = false
		if vehicle_.kind == "harvester":
			vehicle_.state = "idle"
	if vehicle_ and Data.BIRDS.has(vehicle_.kind):
		sim.parts.wings.open(vehicle_, player.peer)
		if aloft(vehicle_):
			come_down(vehicle_) # it cannot hang in the air as the wheel does
	if player.vehicle:
		var id := player.vehicle
		player.vehicle = 0
		sim.emit.call("drive", [0, Vector2.ZERO, 0.0, id, player.seq], player.peer)


func dismount(player: Sim.P) -> void:
	var serpent: Sim.Ent = sim.ents.get(player.worm)
	if serpent:
		serpent.driver = 0
		serpent.state = "leave"
		serpent.t = 0.0
	if player.worm:
		var id := player.worm
		player.worm = 0
		sim.emit.call("ride", [0, id, player.seq], player.peer)


## What comes down by itself once nobody flies it. The cherub knows a way of its own.
static func lands(entity: Sim.Ent) -> bool:
	return entity.kind in Data.FLIES and entity.kind != "airlifter"


func come_down(entity: Sim.Ent) -> void:
	entity.state = "land"
	entity.to = clear_spot(entity.pos)


func aloft(entity: Sim.Ent) -> bool:
	return entity.y > sim.fac.floor_at(entity.pos, sim.terrain.height(entity.pos.x, entity.pos.y)) + 0.5


## Straight down, unless something stands there.
func clear_spot(spot: Vector2) -> Vector2:
	var building := sim.building_at(spot)
	if (
			building and building.type not in Factory.DECKS
			or sim.fac.piece(Vector2i((spot / Data.TILE).floor()), 0)
			or sim.fac.kept(spot)
	):
		return apron(spot)
	return spot


## Open ground for a delivery, as close to the wanted spot as it gets.
func apron(want: Vector2) -> Vector2:
	var turns := Tracks.half("harvester", "").length() + 0.5
	for i in 160:
		var spot := want + Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0
		var free := sim.terrain.is_rock(spot.x, spot.y)
		var tile := Vector2i(floori(spot.x * 0.5), floori(spot.y * 0.5))
		for y in range(-3, 4):
			for x in range(-3, 4):
				var cell := tile + Vector2i(x, y)
				if (
						sim.fac.at(cell)
						or sim.fac.piece(cell, 0)
						or sim.fac.kept((Vector2(cell) + Vector2(0.5, 0.5)) * Data.TILE)
				):
					free = false
		for other: Sim.Ent in sim.ents.values():
			if (
					other.pos.distance_to(spot)
					< maxf(
							Data.APRON_ROOM,
							Tracks.half(other.kind, other.sub).length() + turns if other.kind != "airlifter" else 0.0
					)
			):
				free = false # each can turn on the spot, or whoever boards the one behind is stuck
		if free:
			return spot
	return want


## Comes in by itself: fast and high from far away, slow over the spot, then straight down. From the ground it rises
## before it is off, and if somebody has built where it wants to stand it looks for another place.
func land(entity: Sim.Ent, dt: float) -> void:
	entity.to = KeepWalls.landing(sim.terrain, clear_spot(entity.to))
	var far := entity.pos.distance_to(entity.to)
	var low := sim.fac.floor_at(entity.pos, sim.terrain.height(entity.pos.x, entity.pos.y))
	var up := entity.y - low
	if far > 8.0 and Data.BIRDS.has(entity.kind):
		entity.yaw = rotate_toward(entity.yaw, atan2(entity.pos.x - entity.to.x, entity.pos.y - entity.to.y), dt * 1.5)
	var ease_off := clampf(up / 10.0, 0.05, 1.0) if far > 40.0 else 1.0
	var pace: float = dt * clampf(far * Data.LAND_EASE, Data.LAND_SLOW, Data.LAND_FAST) * ease_off
	entity.pos = entity.pos.move_toward(entity.to, pace)
	low = sim.fac.floor_at(entity.pos, sim.terrain.height(entity.pos.x, entity.pos.y))
	var above := 0.0 if far < 0.6 else clampf(2.5 + far * 0.4, 0.0, Data.LAND_HIGH)
	var sink: float = dt * (Data.LAND_DROP_FAR if far > 8.0 else Data.LAND_DROP)
	entity.y = maxf(low, move_toward(entity.y, low + above, sink))
	if far < 0.1 and entity.y <= low + 0.02:
		entity.state = "idle"


## Nobody can fly any more: whoever is up there gets time to come down. Then the wheel lands by itself, the cherub finds
## its own way.
func wings() -> void:
	if sim.mod("flight") > 0.0:
		_fold.clear()
		return
	for entity: Sim.Ent in sim.ents.values():
		var player: Sim.P = sim.players.get(entity.driver) if entity.kind in Data.FLIES else null
		if player == null:
			_fold.erase(entity.id)
			continue
		if not _fold.has(entity.id):
			_fold[entity.id] = Data.FOLD
			sim.toast("Wings fold in %d s. Come down" % Data.FOLD, "bad", player.peer)
			continue
		_fold[entity.id] -= 1.0
		if _fold[entity.id] > 0.0:
			continue
		_fold.erase(entity.id)
		leave_wheel(player)
		if lands(entity):
			come_down(entity)


func enter_request(peer: int, player: Sim.P, args: Array) -> void:
	var entity: Sim.Ent = sim.ents.get(args[0])
	var folded: bool = entity != null and entity.kind in Data.FLIES and sim.mod("flight") <= 0.0
	if folded:
		sim.toast("Nobody can fly now", "bad", peer)
	var busy: Sim.Ent = sim.air.lifted() if entity and entity.kind == "airlifter" and not folded else null
	if busy:
		sim.toast("The cherub is busy with the %s" % busy.sub, "bad", peer)
	if (
			entity
			and entity.kind in Data.DRIVEN
			and entity.sub not in Data.LENT
			and not folded
			and busy == null
			and entity.state not in ["out", "land"]
			and (entity.state != "away" or entity.kind == "harvester")
			and entity.driver == 0
			and player.vehicle == 0
			and player.on == 0
			and entity.pos.distance_to(player.p2())
			< (Data.ENTER_TRUSTED if sim.trust else Data.ENTER_REACH)
			+ (Data.ENTER_BIG if Data.GIANTS.has(entity.sub) or entity.kind == "airlifter" else 0.0)
	):
		sim.seats.holder_gone(-peer)
		entity.driver = peer
		entity.auto = false
		player.vehicle = entity.id
		player.steer = Vector3(entity.pos.x, entity.y, entity.pos.y)
		player.steer_yaw = entity.yaw
		sim.emit.call("drive", [entity.id, entity.pos, entity.yaw, entity.id, player.seq], peer)
		if entity.kind == "harvester":
			sim.ach("first_harvester", peer)
			sim.stats.drove = 1
		elif entity.kind == "thopter":
			sim.ach("thopter", peer)
	else:
		sim.emit.call("drive", [0, Vector2.ZERO, 0.0, args[0], player.seq], peer)


func exit_request(peer: int, player: Sim.P, args: Array) -> void:
	var entity: Sim.Ent = sim.ents.get(player.vehicle)
	if sim.trust and entity and entity.driver == peer and entity.lift <= 0.0 and args.size() > 2:
		entity.pos = (args[0] as Vector2).limit_length(1300.0)
		entity.y = clampf(args[1], -Wire.FAR, Wire.FAR)
		entity.yaw = args[2]
	leave_wheel(player)


func auto_request(peer: int, player: Sim.P, args: Array) -> void:
	var entity: Sim.Ent = sim.ents.get(args[0])
	if entity and entity.kind == "harvester" and entity.sub not in Data.LENT and entity.state != "out":
		if not sim.techs.has("autopilot"):
			sim.toast("Research the %s first" % Data.TECHS.autopilot.name.to_lower(), "bad", peer)
			return
		if entity.driver == peer:
			leave_wheel(player)
		self_drive(entity, not entity.auto)


func mount_request(peer: int, player: Sim.P, args: Array) -> void:
	for entity: Sim.Ent in sim.ents.values():
		if (
				entity.kind == "worm"
				and (Brood.ours(entity.sub) or entity.sub == "young")
				and sim.parts.brood.answers(player, entity)
				and entity.state in ["circle", "ride"]
				and sim.economy.has_gear(player, "hooks")
				and entity.driver == 0
				and player.on == 0
				and sim.seats.held_by(-peer).is_empty()
				and entity.pos.distance_to(player.p2())
				< (Data.MOUNT_TRUSTED if sim.trust else Data.MOUNT_REACH) * Brood.girth(entity.sub)
				and (args.is_empty() or args[0] == entity.id)
		):
			entity.driver = peer
			entity.state = "ride"
			entity.t = 0.0
			player.worm = entity.id
			player.vehicle = 0
			player.steer = Vector3(entity.pos.x, 0.0, entity.pos.y)
			player.steer_yaw = entity.yaw
			sim.emit.call("ride", [entity.id, entity.id, player.seq], peer)
			sim.ach("worm_ride", peer)
			sim.stats.rides = sim.stats.get("rides", 0) + 1
			sim.happen("worm_ridden", player.name)
			break
	if player.worm == 0 and args.size() > 0:
		sim.emit.call("ride", [0, args[0], player.seq], peer)
