class_name SimViews
extends RefCounted
## What the machines of the others are told about the world: to who joins, twice a second and many times a second.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## `peer`: who it is for. Without one the parts have nobody to greet.
func welcome(peer := 0) -> Dictionary:
	var player: Sim.P = sim.players.get(peer)
	var greetings := {}
	if player:
		for part: Part in sim.parts.values():
			greetings[part.id] = part.hello(player)
	var more := {}
	if player and player.view:
		more.view = player.view
		if player.vehicle and sim.ents.has(player.vehicle):
			var vehicle_: Sim.Ent = sim.ents[player.vehicle]
			more.wheel = [vehicle_.id, vehicle_.pos, vehicle_.yaw, vehicle_.y]
	return more.merged(
			{
				seed = sim.seed,
				crew = sim.crew,
				planet = sim.planet,
				covenant = sim.covenant,
				buildings = sim.fac.save(),
				amt = sim.spice.nat.amounts().to_byte_array().compress(FileAccess.COMPRESSION_ZSTD),
				extracted = sim.spice.extracted,
				stats = slow_state(),
				obj = [sim.objective, sim.obj_n],
				looks = looks(),
				parts = greetings,
			}
	)


## What everybody looks like, see Look. Who has not said so yet is not in it.
func looks() -> Dictionary:
	var all := {}
	for player: Sim.P in sim.players.values():
		if player.guise:
			all[player.peer] = player.guise
	return all


func slow_state() -> Dictionary:
	var prices := {}
	for key in sim.glut.keys() + (sim.parts.years.moved() if sim.parts.has("years") else []):
		prices[key] = snappedf(sim.market.price(key), 0.001)
	var people := []
	for player: Sim.P in sim.players.values():
		# the 100.0: a free place, others read the ones behind it
		# in the order of `Rows.Crew`
		people.append(
				[
					player.peer,
					player.name,
					player.hp,
					player.pack,
					player.dead,
					player.shield_hp,
					100.0,
					player.seq,
					player.press,
					snappedf(player.press_t, 0.1),
					player.fair,
				]
		)
	var states := {}
	for part: Part in sim.having(&"state"):
		var state := part.state()
		if state:
			states[part.id] = state
	var changed := {}
	for key in Data.MODS:
		var factor := sim.mod(key)
		if factor != 1.0:
			changed[key] = factor
	return {
		storage = sim.storage,
		credits = sim.credits,
		techs = sim.techs.keys(),
		psalms = sim.psalms,
		level = sim.level,
		claims = sim.claims,
		price = prices,
		gen = sim.fac.gen,
		draw = sim.fac.draw,
		sat = sim.fac.sat,
		shares = sim.fac.nat.shares(),
		clock = sim.clock,
		storm = sim.storm,
		omen = ceili(sim.storm_in()),
		threat = sim.threat,
		raid = sim.parts.raids.told() if sim.parts.has("raids") else sim.raid,
		raid_t = sim.raid_t,
		contracts = sim.contracts,
		rep = sim.rep,
		raids_won = sim.raids_won,
		gifts = sim.gifts,
		brought = sim.brought,
		gear = sim.gear,
		goals = sim.goals,
		hoard = sim.hoard,
		ext = sim.spice.extracted,
		reserve = sim.spice.reserve,
		left = sim.spice.erg_left,
		time = sim.time,
		cap = sim.cap,
		pil = sim.pil,
		made = sim.fac.made,
		players = people,
		won = sim.raids_won,
		done = sim.finished,
		parts = states,
		rules = sim.rules,
		mods = changed,
	}


func ent_snapshot() -> Array:
	var rows := []
	for entity: Sim.Ent in sim.ents.values():
		var high: float
		if entity.kind != "harvester":
			high = entity.y
		elif entity.queue > 0.0:
			high = 3.0
		elif entity.call > 0.0:
			high = 1.0 + entity.call / Data.AIRLIFTER.wait
		else:
			high = entity.lift
		var flag: bool
		if entity.kind == "harvester":
			flag = entity.dig and entity.t > 0.0
		elif entity.kind == "enemy":
			flag = entity.heart <= 0.0
		else:
			flag = entity.rogue
		# in the order of `Rows.Ent`
		rows.append(
				[
					entity.id,
					entity.kind,
					entity.sub,
					snappedf(entity.pos.x, 0.01),
					snappedf(entity.pos.y, 0.01),
					snappedf(entity.yaw, 0.001),
					entity.state,
					snappedf(entity.t, 0.01),
					snappedf(entity.hp / entity.maxhp, 0.01),
					entity.driver,
					entity.hopper,
					high,
					flag,
					entity.house,
					entity.auto,
				]
		)
	return rows


func player_snapshot() -> Array:
	var rows := []
	for player: Sim.P in sim.players.values():
		var holder: Sim.Ent = sim.ents.get(player.on) if player.on > 0 and player.seat == Sim.WALKS else null
		# on the deck all of it counts from the hull, so nobody hears of its turning twice
		var turn := player.turn if holder else 0.0
		# in the order of `Rows.Person`
		rows.append(
				[
					player.peer,
					player.deck if holder else player.pos,
					snappedf(player.yaw - turn, 0.01),
					snappedf(player.pitch, 0.01),
					player.anim,
					player.vehicle,
					player.worm,
					player.dead > 0.0,
					player.shield and player.shield_hp > 0.0,
					player.stamp,
					player.steer,
					player.steer_yaw,
					player.look - turn,
					player.on,
					player.seat,
					player.arm,
					player.only,
				]
		)
	return rows


## What a player sees of themselves. seq tells their machine which of its own guesses are now included.
func me(peer: int) -> Array:
	var player: Sim.P = sim.players.get(peer)
	return (
			# in the order of `Rows.Me`
			[ceilf(player.hp), player.pack, ceilf(player.dead), ceilf(player.shield_hp), 100.0, player.seq] if player
			else []
	)


func belt_snapshot() -> PackedByteArray:
	return sim.fac.nat.belt_bytes()


## Everything that moves for the eye: machines at work and stakes that drum.
func active_ids() -> PackedInt32Array:
	if sim.resting():
		return PackedInt32Array()
	var ids := sim.fac.nat.active_ids()
	for building: Factory.B in sim.fac.of("thumper") + sim.fac.of("station"):
		if building.timer > 0.0:
			ids.append(building.id)
	return ids
