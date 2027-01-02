class_name SimRaiders
extends RefCounted
## Raiders and guards: how they think, whom they go for and what their blows do.

## Raiders think in Rust, all of them at once, see native/src/foes.rs. Their blows are judged here.
## Whoever is thrown thinks nothing: the part `jawbone` flies them. They go along as a sort Rust does not know, so it
## leaves them as they are and the others still keep out of their way. Whoever hangs in the claws of an eagle, or falls
## from there, is not among them at all, see the part `wings`.
const FOE := ["walk", "wind", "stagger", "", "", "guard", "open", "aside"]
static var SORTS: Array = Data.ENEMIES.keys()
const ROW := 25 ## numbers in a row there

var sim: Sim
var wits: NativeFoes
var in_file := false
## What a wall of raiders and saboteurs go for, looked up once a second while there are such: bulwarks, eyes and bows,
## and what works.
var _aim := [PackedVector3Array(), PackedVector3Array()]
var _aim_t := [-1e9, -1e9]


func _init(world: Sim) -> void:
	sim = world


func tick(dt: float) -> void:
	var raiders := []
	var posts := PackedVector2Array()
	for player: Sim.P in sim.players.values():
		player.heavy = player.heavy + dt if player.anim & 31 == 5 else 0.0
	for entity: Sim.Ent in sim.ents.values():
		if SimFight.on_foot(entity) and entity.sub != "works" and not Data.ENEMIES[entity.sub].get("captain", false):
			raiders.append(entity) # a captain thinks in the part `captains`
		elif entity.kind == "guard":
			posts.append(entity.pos)
	if raiders.is_empty() or sim.parts.dev.still:
		return
	var alone := sim.raids_won == 0 and not sim.raid.is_empty() # in the very first raid they come one after the other
	if wits == null or alone != in_file:
		in_file = alone
		wits = NativeFoes.new()
		var table := PackedFloat32Array()
		for sort in SORTS:
			var def: Dictionary = Data.ENEMIES[sort]
			var sight: float
			if def.get("thing", false):
				sight = 0.0
			elif sort in ["saboteur", "chief3"]:
				sight = Data.SAPPER_SIGHT
			else:
				sight = Data.RAIDER_SIGHT
			table.append_array(
					[
						def.speed,
						def.range,
						def.wind,
						def.cd,
						sight,
						float(SimFight.fences(sort) and not SimFight.steadfast(sort)),
						float(sort != "saboteur" and def.range > 0.0),
						float(SimFight.steadfast(sort)),
					]
			)
		var fight := Data.FIGHT
		wits.setup(
				table,
				PackedFloat32Array(
						[fight.up, fight.open, fight.aside, fight.again, 1 if alone else fight.ring, fight.round]
				)
		)
		wits.forts(sim.parts.strongholds.fort)
	var prey := PackedVector3Array()
	var draws := PackedByteArray()
	var ups := PackedFloat32Array()
	for player: Sim.P in sim.players.values():
		if (
				player.dead <= 0.0
				and sim.exposed(player)
				and not sim._out_of_reach(player)
				and not sim.parts.dev.unseen.has(player.peer)
		):
			prey.append(Vector3(player.pos.x, player.pos.z, player.look))
			ups.append(player.pos.y)
			# Figures.WIND, and HEAVY until the blade is down
			var winding: bool = player.anim & 31 == 10 or player.heavy > 0.0 and player.heavy < Data.HEAVY_HELD
			draws.append(int(winding))
	# a gunner under water comes as close as a raider: there is nothing to shoot at from there
	var rows := PackedFloat32Array()
	for entity: Sim.Ent in raiders:
		var sort_number: int
		if entity.state == "thrown":
			sort_number = SORTS.size()
		elif Data.ENEMIES[entity.sub].range > 6.0 and sim._over_head(entity.pos):
			sort_number = 0
		else:
			sort_number = SORTS.find(entity.sub)
		rows.append_array(
				[
					entity.id,
					sort_number,
					entity.pos.x,
					entity.pos.y,
					entity.yaw,
					maxi(FOE.find(entity.state), 0),
					entity.t,
					entity.cd,
					entity.target.x,
					entity.target.y,
					entity.tid,
					entity.dist,
					entity.veer,
					entity.post.x,
					entity.post.y,
					entity.leash,
					entity.goal.x,
					entity.goal.y,
					entity.reach,
					entity.way,
					entity.heart,
					entity.again,
					float(entity.owes),
					entity.turn,
					0.0,
				]
		)
	var bait: Vector3 = sim.parts.scapegoat.bait()
	if bait.z > 0.0 and not Array(prey).any(func(spot): return spot.x == bait.x and spot.y == bait.y):
		bait.z = -1.0
	aims(raiders)
	wits.walls(sim.terrain.standing, ups)
	var lions = sim.parts.beasts.lions()
	var shy := PackedInt32Array(sim.parts.beasts.shy.keys())
	rows = wits.step(dt, rows, prey, draws, posts, bait, lions, shy, _aim[0], _aim[1], sim.fac.nat, sim.terrain.nat)
	var i := 0
	var blows := []
	for entity: Sim.Ent in raiders:
		if entity.state == "thrown":
			i += ROW
			continue
		var next := int(rows[i + 5])
		var step_to := entity.pos.lerp(Vector2(rows[i + 2], rows[i + 3]), sim.parts.arms.pace(entity))
		entity.pos = sim.parts.strongholds.past(entity, entity.pos, step_to)
		entity.yaw = rows[i + 4]
		entity.t = rows[i + 6]
		entity.cd = rows[i + 7]
		entity.target = Vector2(rows[i + 8], rows[i + 9])
		entity.tid = int(rows[i + 10])
		entity.dist = rows[i + 11]
		entity.veer = rows[i + 12]
		entity.again = rows[i + 21]
		entity.owes = rows[i + 22] > 0.0
		entity.turn = rows[i + 23]
		entity.auto = rows[i + 24] > 0.0
		i += ROW
		if next == 3:
			next = 6 if entity.owes else 0
			entity.owes = false
			blows.append(entity)
		elif next == 4:
			next = 2
			sim.parts.beasts.flinched(entity)
		entity.state = FOE[next]
	for entity: Sim.Ent in blows:
		if sim.ents.has(entity.id):
			strike(entity, Data.ENEMIES[entity.sub])


func aims(raiders: Array) -> void:
	for which in 2:
		if absf(sim.time - _aim_t[which]) < 1.0 or not raiders.any(func(raider): return raider.way == [1, 4][which]):
			continue
		_aim_t[which] = sim.time
		var marks := PackedVector3Array()
		for building: Factory.B in sim.fac.machines:
			if (
					building.kind in ["wall", "turret", "harpoon"] if which == 0
					else building.def.cat in ["Production", "Manna", "Power"]
			):
				var middle := building.center()
				marks.append(Vector3(middle.x, middle.y, building.id))
		_aim[which] = marks


func strike(raider: Sim.Ent, def: Dictionary) -> void:
	var dmg: float = (
			def.dmg
			* (1.0 + sim.level * Data.RAIDER_RANK_HARM)
			* sim.difficulty
			* sim.parts.arms.dulled(raider)
	)
	if raider.dist > 0.5 and sim._over_head(raider.pos):
		return
	if def.range > Data.SHOT_FROM:
		sim.fx("dart", sim.terrain.at(raider.pos) + Vector3.UP * 1.4, sim.terrain.at(raider.target) + Vector3.UP * 1.1)
	var done := false
	if raider.dist > 0.5:
		var ahead := Vector2(-sin(raider.yaw), -cos(raider.yaw))
		for player: Sim.P in sim.players.values():
			var away := player.p2() - raider.pos
			if (
					player.dead <= 0.0
					and (player.vehicle and not over(player, def.range) or sim.exposed(player))
					and not sim._out_of_reach(player)
					and not sim.parts.dev.unseen.has(player.peer)
					and away.length() < def.range + Data.RAIDER_STRETCH
					and sim.fac.wall(sim.terrain.at(raider.pos), player.pos, false) == null
					and KeepWalls.between(sim.terrain, KeepWalls.feet(sim.terrain, raider.pos), player.pos)
					and sim.parts.strongholds.sees(raider.pos, player.p2())
					and ahead.dot(away.normalized()) > (Data.SHOT_AIM if def.range > 6.0 else Data.BLOW_ARC)
			):
				sim.harm.hurt_player(
						player,
						dmg,
						raider.pos,
						def.range < 6.0,
						raider.id,
						def.range if def.range < 6.0 else 0.0
				)
				done = true
				break
		if not done:
			for guard_: Sim.Ent in sim.ents.values():
				if (
						guard_.kind == "guard"
						and guard_.pos.distance_to(raider.pos) < def.range + Data.RAIDER_STRETCH
						and KeepWalls.clear(sim.terrain, KeepWalls.feet(sim.terrain, raider.pos), guard_.pos)
						and sim.parts.strongholds.sees(raider.pos, guard_.pos)
				):
					guard_.hp -= dmg
					if guard_.hp <= 0.0:
						sim.ents.erase(guard_.id)
						sim.fx("death", sim.terrain.at(guard_.pos), [guard_.id, "guard", guard_.yaw])
					break
	else:
		var building: Factory.B = sim.fac.all.get(raider.tid)
		if building:
			sim.construction.hurt(
					building,
					dmg * float(def.get("burn", def.dmg)) / float(def.dmg)
					* (1.0 if def.range < 6.0 else Data.SHOT_WALLS)
			)
			sim.fx("bash" if raider.sub != "saboteur" else "explode", sim.terrain.at(raider.target) + Vector3.UP)
			if raider.sub == "saboteur":
				sim.fight.hurt_enemy(raider, Data.SAPPER_SELF)


## Whoever flies so high above it that no blow of that reach gets there.
func over(player: Sim.P, reach: float) -> bool:
	var vehicle_: Sim.Ent = sim.ents.get(player.vehicle)
	return (
			vehicle_ != null
			and vehicle_.kind in Data.FLIES
			and vehicle_.y - sim.terrain.height(vehicle_.pos.x, vehicle_.pos.y) > reach + 2.0
	)


func guard_tick(guard_: Sim.Ent, dt: float) -> void:
	guard_.t += dt
	guard_.cd = maxf(0.0, guard_.cd - dt)
	if guard_.band:
		sim.parts.raids.ally(guard_, dt)
		return
	var station: Factory.B = sim.fac.all.get(guard_.home)
	if not station:
		sim.ents.erase(guard_.id)
		return
	var lead: Sim.P = sim.parts.watchmen.leader(guard_.home)
	if lead:
		sim.parts.watchmen.go_with(guard_, dt, lead)
		return # they went along
	var foe: Sim.Ent = null
	var least := Data.GUARD_SIGHT
	var post := station.center() # nobody lures them off, and they pick no fight with a camp that keeps to itself
	for other: Sim.Ent in sim.ents.values():
		if (
				SimFight.on_foot(other)
				and other.sub != "works"
				and other.pos.distance_to(post) < Data.HELD.watch
				and not Strongholds.home(other)
		):
			var far := other.pos.distance_to(guard_.pos)
			if far < least:
				least = far
				foe = other
	var to := foe.pos if foe else station.center() + Vector2.from_angle(guard_.id * 2.1) * Data.GUARD_POST
	var way := to - guard_.pos
	if way.length() > 0.5:
		guard_.yaw = rotate_toward(guard_.yaw, atan2(-way.x, -way.y), dt * Data.GUARD_TURN)
	if foe and least < Data.GUARD_REACH:
		guard_.state = "fight"
		if guard_.cd <= 0.0:
			guard_.cd = Data.GUARD_PAUSE
			guard_.state = "wind"
			sim.fight.hurt_enemy(
					foe,
					(Data.GUARD_HARM + sim.level * Data.GUARD_RANK_HARM)
					* Data.psalm(sim.psalms, "shelter")
					* sim.mod("strike")
					* sim.parts.arms.best()
					* sim.parts.writings.harm(station)
			)
	elif way.length() > 1.5:
		guard_.state = "walk"
		guard_.pos += way.normalized() * Data.GUARD_PACE * dt
	else:
		guard_.state = "idle"
