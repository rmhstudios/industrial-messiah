class_name SimDefence
extends RefCounted
## What the base does for itself: watching eyes, balm, and guards from the barracks.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


func second() -> void:
	for building: Factory.B in sim.fac.struck.values():
		if sim.fac.all.has(building.id):
			sim.construction.update(building)
	sim.fac.struck.clear()
	for group in 3:
		var turrets := sim.fac.of("turret")
		var eyes := turrets.filter(
				func(building): return Factory.group(building) == group and not sim.fac.rested.has(building.id)
		)
		var power := maxf(Data.EYES_LEAST, sim.fac.nat.shares()[group])
		var foot := func(building: Factory.B): return sim.terrain.at(building.center())
		var shot := func(building: Factory.B, to: Vector3):
			sim.fx("tracer", sim.terrain.at(building.center()) + Vector3.UP * 2.2, to)
		watch(eyes, power, foot, shot, sim.parts.writings.fed)
	sim.parts.writings.bows()
	for building: Factory.B in sim.fac.of("repair"):
		if not sim.fac.rested.has(building.id):
			balm(building.center(), building.def.range, sim.fac.fed(building))


## Watching eyes, on the ground and on the back of the Behemoth, see Village: each strikes the nearest enemy it sees.
## power: how much of what they need they get, place: where one of them is, shot: called with it and what it strikes.
## fed: has this one been led glass? Those on the deck have no streams.
func watch(eyes: Array, power: float, place: Callable, shot: Callable, fed := Callable()) -> void:
	if eyes.is_empty():
		return
	var raiders := []
	var at := PackedVector2Array()
	for entity: Sim.Ent in sim.ents.values():
		if SimFight.on_foot(entity) and entity.sub != "works":
			raiders.append(entity)
			at.append(entity.pos)
	var dps := power * (1.0 + sim.level * Data.EYES_RANK) * Data.psalm(sim.psalms, "shelter") * sim.mod("strike")
	var sight := sim.mod("sight")
	var posts: Array = sim.parts.callings.posts()
	for eye: Factory.B in eyes.duplicate():
		if raiders.is_empty():
			return
		var middle: Vector3 = place.call(eye)
		var more: bool = fed.is_valid() and fed.call(eye)
		var i := NativeFoes.nearest(
				at,
				Vector2(middle.x, middle.z),
				(eye.def.range + (Data.SUPPLY.more if more else 0.0)) * sight
		)
		if i < 0:
			continue
		if more:
			sim.fac.nat.burn(eye.id, 1.0)
		var entity: Sim.Ent = raiders[i]
		shot.call(eye, sim.terrain.at(entity.pos) + Vector3.UP * 1.2)
		sim.fight.hurt_enemy(
				entity,
				eye.def.dps
				* dps
				* Callings.watched(Vector2(middle.x, middle.z), posts)
				* (eye.def.get("pierce", 0.5) if Data.ENEMIES[entity.sub].shield else 1.0)
		)
		if not sim.ents.has(entity.id):
			raiders.remove_at(i)
			at.remove_at(i)


## One balm for a second: the first worn piece in reach and every harvester but `not_`.
func balm(middle: Vector2, far: float, power: float, not_: Sim.Ent = null) -> void:
	for piece: Factory.B in sim.fac.worn.keys().map(func(key): return sim.fac.all[key]):
		if piece.center().distance_to(middle) < far:
			piece.hp = minf(piece.maxhp, piece.hp + Data.BALM_BUILDING * power)
			sim.construction.update(piece)
			break
	for entity: Sim.Ent in sim.ents.values():
		if entity != not_ and entity.kind == "harvester" and entity.pos.distance_to(middle) < far:
			entity.hp = minf(entity.maxhp, entity.hp + Data.BALM_HARVESTER * power)


func muster() -> void:
	sim.guards_t -= 1.0
	if sim.guards_t <= 0.0:
		sim.guards_t = Data.GUARDS_EVERY
		var have := {}
		for entity: Sim.Ent in sim.ents.values():
			if entity.kind == "guard":
				have[entity.home] = have.get(entity.home, 0) + 1
		for building: Factory.B in sim.fac.of("barracks"):
			if (
					not sim.fac.rested.has(building.id)
					and have.get(building.id, 0) + sim.parts.watchmen.down(building.id) < building.def.guards
			):
				var guard_ := sim.spawn("guard", building.center() + Vector2(4.5, 0))
				guard_.home = building.id
				guard_.maxhp = Data.GUARD_HP + sim.level * Data.GUARD_RANK_HP
				guard_.hp = guard_.maxhp
