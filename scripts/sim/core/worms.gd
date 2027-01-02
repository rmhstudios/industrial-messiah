class_name SimWorms
extends RefCounted
## What a serpent does once it is there: it comes, circles, carries a rider and leaves.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


static func open_ground(ter: Terrain, spot: Vector2, plateau := true) -> bool:
	return (
			absf(spot.x) < 925.0
			and absf(spot.y) < 925.0
			and (plateau and spot.length() < Data.PLATEAU_R + 6.0 or not ter.is_rock(spot.x, spot.y))
	)


## One step of a ridden worm: turns to where the rider looks, but goes round rock and the edge of the map instead of
## stopping at it. The plateau counts as open, because riding home is how you get off, unless `home` is off. Returns x,
## y, yaw. `bar`: asks whether a place is shut to it besides, a keep for one.
static func steer_worm(
		ter: Terrain,
		pos: Vector2,
		yaw: float,
		want: float,
		dt: float,
		plateau := true,
		speed := Data.WORM_RIDE,
		bar := Callable()
) -> Vector3:
	if bar.is_valid() and bar.call(pos):
		bar = Callable() # already in: nothing holds it there
	var open_ := func(spot: Vector2) -> bool:
		return open_ground(ter, spot, plateau) and not (bar.is_valid() and bar.call(spot))
	var free := func(y: float) -> float: # metres until something is in the way, 28 at most
		for ahead_ in [speed * dt * 0.45, 0.4, 0.9, 1.5, 4.0, 7.0, 10.0, 13.5, 17.0, 21.0, 25.0]:
			if not open_.call(pos + Vector2(-sin(y), -cos(y)) * ahead_):
				return ahead_
		return 28.0
	var goal := want
	if free.call(want) < 28.0:
		var least := 1e9
		for i in 24:
			var y := want + i * TAU / 24.0
			var cost: float = (
					absf(angle_difference(y, want))
					+ 0.6 * absf(angle_difference(y, yaw))
					+ (28.0 - free.call(y)) * 0.4
			)
			if cost < least:
				least = cost
				goal = y
	var ahead: bool = free.call(yaw) > 13.0
	yaw = rotate_toward(yaw, yaw + angle_difference(yaw, goal), dt * (Data.WORM_TURN if ahead else 2.6))
	var next := pos + Vector2(-sin(yaw), -cos(yaw)) * speed * dt * (1.0 if ahead else 0.45)
	if not open_.call(next): # nose against the rock: slide off sideways, or turn on the spot
		next = pos + Vector2(-sin(goal), -cos(goal)) * speed * dt * 0.45
		if not open_.call(next) and open_.call(pos):
			next = pos
	return Vector3(next.x, next.y, yaw)


func rogue(at: Vector2) -> void:
	sim.ach("worm_escape")
	var serpent := sim.serpents.spawn_worm(at, true)
	serpent.pos = at
	serpent.state = "emerge"
	serpent.t = 0.0


func tick(serpent: Sim.Ent, dt: float) -> void:
	if sim.parts.dev.still and serpent.state != "ride":
		return
	serpent.t += dt
	var ahead := Vector2(-sin(serpent.yaw), -cos(serpent.yaw))
	if Brood.ours(serpent.sub) and serpent.state not in ["ride", "leave"]:
		sim.parts.brood.moves(serpent, dt)
		return
	match serpent.state:
		"roam": # it swims by, `span` metres a second: hears, bites and is hurt by nothing
			if serpent.sub == "old":
				sim.parts.flood.roam(serpent, dt)
				return
			serpent.pos = serpent.pos.move_toward(serpent.to, serpent.span * dt)
			if serpent.pos == serpent.to:
				sim.ents.erase(serpent.id)
		"approach":
			if not serpent.rogue or serpent.tid == 0:
				var best := []
				var loudest := 0.0
				for noise in sim.serpents.noises(serpent.home != 0):
					var pull: float = noise[1] / (Data.HEARING_NEAR + noise[0].distance_to(serpent.pos))
					if pull > loudest:
						loudest = pull
						best = noise
				if best.size() > 0:
					serpent.target = best[0]
					serpent.tid = 0 if serpent.rogue else best[2]
				elif (
						not serpent.rogue
						and serpent.t > Data.CIRCLE_AFTER
						and serpent.pos.distance_to(serpent.target) < Data.CIRCLE_WITHIN
				):
					serpent.state = "circle"
					serpent.t = 0.0
					return
			if serpent.rogue:
				var building := rogue_target(serpent)
				if building:
					serpent.target = building.center()
					serpent.tid = building.id
			var harvester: Sim.Ent = sim.ents.get(serpent.tid) if not serpent.rogue else null
			if (
					harvester
					and harvester.kind == "harvester"
					and harvester.sub == ""
					and harvester.pos.distance_to(serpent.pos) < Data.HARVESTER_NOTICED
					and harvester.lift <= 0.0
					and carryall(harvester)
			):
				harvester.lift = 1.0
				sim.fx("carryall", sim.terrain.at(harvester.pos), harvester.id)
				sim.toast("Seraph inbound. Harvester lifted", "good")
				serpent.tid = 0
				serpent.state = "circle"
				serpent.t = 0.0
				return
			var speed := (
					Data.SERPENT_FAR_SPEED if serpent.pos.distance_to(serpent.target) > Data.SERPENT_FAR
					else Data.SERPENT_NEAR_SPEED
			)
			var way := serpent.target - serpent.pos
			serpent.yaw = rotate_toward(serpent.yaw, atan2(-way.x, -way.y), dt * Data.SERPENT_STEER)
			var next := serpent.pos + ahead * speed * dt
			if sim.terrain.is_rock(next.x, next.y) and not (serpent.rogue and next.length() > 70.0):
				serpent.yaw += dt * Data.SERPENT_SKIRT
				serpent.dist += dt
			else:
				serpent.pos = next
			if way.length() < 5.0 and serpent.home != 0:
				serpent.state = "circle"
				serpent.t = 0.0
				sim.fx("roar", sim.terrain.at(serpent.pos), serpent.id) # a lure called it: it rushes past
			elif way.length() < 5.0:
				serpent.state = "emerge"
				serpent.t = 0.0
				serpent.hit = false
				sim.fx("emerge", sim.terrain.at(serpent.pos), serpent.id)
			elif serpent.t > Data.APPROACH_LONGEST or serpent.dist > Data.APPROACH_BLOCKED:
				if harvester and harvester.driver:
					sim.ach("close_call", harvester.driver)
				if not serpent.rogue and serpent.home == 0 and sim.serpents.thumping(serpent.target):
					sim.threat = 100.0
					sim.worm_cd = Data.SERPENT_RETRY # it could not get here. The thumper still beats, so another tries
				serpent.state = "leave"
				serpent.t = 0.0
		"emerge":
			if serpent.t > Data.EMERGE_BITE and serpent.dist >= 0.0:
				serpent.dist = -1.0
				sim.jaws.bite(serpent)
			if serpent.t > Data.EMERGE_TIME:
				serpent.dist = 0.0
				serpent.t = 0.0
				serpent.tid = 0
				serpent.state = "approach" if serpent.rogue and serpent.kills < Data.ROGUE_KILLS else "circle"
				for player: Sim.P in sim.players.values():
					if player.p2().distance_to(serpent.pos) < Data.SERPENT_SEEN:
						sim.ach("worm_seen", player.peer)
		"circle":
			serpent.yaw += dt * Data.CIRCLE_TURN
			var next := (
					serpent.pos
					+ ahead * Data.CIRCLE_SPEED * (Data.JONAH.slow if sim.parts.jonah.full(serpent.id) else 1.0) * dt
			)
			if sim.terrain.is_rock(next.x, next.y):
				serpent.yaw += dt * 2.0
			else:
				serpent.pos = next
			for player: Sim.P in sim.players.values():
				if (
						sim.exposed(player)
						and not sim.parts.dev.unseen.has(player.peer)
						and player.p2().distance_to(serpent.pos) < Data.CIRCLE_BUMP
						and not sim.economy.has_gear(player, "hooks")
						and int(serpent.t * 2.0) != int((serpent.t - dt) * 2.0)
				):
					sim.jaws.maul(player, Data.CIRCLE_HURT, serpent)
			if serpent.t > Data.CIRCLE_TIME:
				serpent.state = "leave"
				serpent.t = 0.0
		"ride":
			var rider: Sim.P = sim.players.get(serpent.driver)
			if not rider:
				serpent.state = "leave"
				serpent.t = 0.0
				return
			if sim.trust: # steered by the rider's machine, see Net._apply_state
				if serpent.pos.length() < Data.PLATEAU_R + 4.0:
					sim.vehicles.dismount(rider)
					return
				trample(serpent, dt)
				return
			var to := steer_worm(
					sim.terrain,
					serpent.pos,
					serpent.yaw,
					rider.yaw,
					dt,
					true,
					Data.WORM_RIDE,
					sim.fac.kept if Brood.ours(serpent.sub) else Callable()
			)
			var next := Vector2(to.x, to.y)
			if next.length() < Data.PLATEAU_R + 6.0 and sim.terrain.is_rock(next.x, next.y):
				sim.vehicles.dismount(rider)
				return
			serpent.dist += next.distance_to(serpent.pos)
			serpent.pos = next
			serpent.yaw = to.z
			trample(serpent, dt)
		"leave":
			serpent.pos += ahead * Data.LEAVE_SPEED * dt
			if serpent.t > Data.LEAVE_TIME:
				sim.ents.erase(serpent.id)


func trample(serpent: Sim.Ent, dt: float) -> void:
	if serpent.dist > Data.RIDE_FAR:
		sim.ach("worm_ride_far", serpent.driver)
	for other: Sim.Ent in sim.ents.values():
		if (
				SimFight.on_foot(other)
				and other.pos.distance_to(serpent.pos) < Data.TRAMPLE_REACH * Brood.girth(serpent.sub)
		):
			sim.fight.hurt_enemy(other, Data.TRAMPLE * dt)
			if other.hp <= 0.0:
				sim.ach("first_kill", serpent.driver)
	var rider: Sim.P = sim.players.get(serpent.driver)
	if not rider or Brood.ours(serpent.sub):
		return # those of the brood never tire
	if serpent.t > Data.WORM_TIRE:
		sim.vehicles.dismount(rider)
	elif serpent.t > Data.WORM_TIRE - Data.TIRE_WARN and serpent.t - dt <= Data.WORM_TIRE - Data.TIRE_WARN:
		sim.toast("The serpent tires. It dives in 15 s", "bad", rider.peer)


func rogue_target(serpent: Sim.Ent) -> Factory.B:
	var cur: Factory.B = sim.fac.all.get(serpent.tid)
	if cur:
		return cur
	return sim.fac.all.get(sim.fac.nat.lured(serpent.pos.x, serpent.pos.y))


func docks() -> int:
	var lifts := 0
	for building: Factory.B in sim.fac.of("dock"):
		lifts += building.def.get("lifts", 3)
	return lifts


func carryall(_harvester_: Sim.Ent) -> bool:
	var up := 0
	for other: Sim.Ent in sim.ents.values():
		if other.lift > 0.0 and other.sub == "":
			up += 1
	return up < docks() and sim.fac.lit("dock")
