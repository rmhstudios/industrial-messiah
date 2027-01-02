class_name SimBodies
extends RefCounted
## What happens to each player by themselves from tick to tick: healing, digging by hand, and how the land suits them.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


func tick(dt: float) -> void:
	for player: Sim.P in sim.players.values():
		if player.shield and sim.mod("halo") <= 0.0:
			player.shield = false
			player.shield_hp = 0.0
		if player.press != "":
			player.press_t -= dt
		if player.press != "" and player.press_t <= 0.0:
			sim.economy.refund({ player.press: Data.PRESS_MAKES })
			player.press = "" # it goes on while you do something else
		if player.dead > 0.0:
			player.dead -= dt
			if player.dead <= 0.0:
				player.hp = Data.PLAYER_HP
				player.dead = 0.0
				sim.seats.let_go(player)
				player.pack = {}
				player.pos = sim.roster.arrival(player.peer)
				sim.emit.call("spawn", player.pos, player.peer)
				sim.parts.lazarus.risen(player)
			continue
		player.cd = maxf(0.0, player.cd - dt)
		player.dodge = maxf(0.0, player.dodge - dt)
		player.block_t = player.block_t + dt if player.block else 0.0
		player.hurt_t = maxf(0.0, player.hurt_t - dt)
		if player.hurt_t <= 0.0:
			player.hp = minf(Data.PLAYER_HP, player.hp + dt * Data.HEAL * sim.mod("heal"))
			player.shield_hp = minf(Data.HALO_MOST, player.shield_hp + dt * Data.HALO_BACK) if player.shield else 0.0
		if player.hp < Data.PLAYER_HP:
			# living land heals, also right after a blow
			player.hp = minf(Data.PLAYER_HP, player.hp + Data.LAND.mend * NativeLand.green(player.land) * dt)
		var place := player.p2()
		var sand := not sim.terrain.is_rock(place.x, place.y)
		if player.mine and player.vehicle == 0 and player.on == 0 and player.load() < sim.pack_max(player):
			var ahead := place + Vector2(-sin(player.yaw), -cos(player.yaw)) * 2.0
			var ore := sim.terrain.ore_at(ahead)
			if ore != "":
				player.macc += Data.HAND_ORE * float(Data.ITEMS[ore].get("hard", 1.0)) * dt
				if player.macc >= 1.0:
					player.macc -= 1.0
					player.pack[ore] = player.pack.get(ore, 0) + 1
					sim.progress.advance("ore", 1)
					sim.fx("chip", sim.terrain.at(ahead))
			elif sand:
				var taken := sim.market.extract(ahead, Data.HAND_RATE * dt * sim.spice.fat_at(ahead), Data.SIFT_MOST)
				player.macc += taken
				if player.macc >= 1.0:
					player.macc -= 1.0
					player.pack["raw_spice"] = player.pack.get("raw_spice", 0) + 1
					sim.progress.advance("sift", 1)
					sim.ach("first_grain", player.peer)
		if player.worm:
			var serpent: Sim.Ent = sim.ents.get(player.worm)
			if serpent:
				var at := serpent.pos
				player.pos = Vector3(at.x, sim.terrain.height(at.x, at.y) + 5.0, at.y)


## Who is indoors and how the land under them does: both change slowly, so once a second is enough.
func suits() -> void:
	for player: Sim.P in sim.players.values():
		player.inside = sim.fac.indoors(Factory.tile(player.pos)) or Data.apart(player.pos.x)
		if sim.fac.count.get("shack", 0):
			var store := sim.fac.store_near(player.p2(), 3.0)
			if store and store.kind == "hub" and store.center().distance_to(player.p2()) < Data.HUB_INSIDE:
				player.inside = true
		if player.inside or player.vehicle or player.worm or player.on:
			player.land = Data.LAND.neither
		else:
			player.land = sim.parts.land.at(player.p2())


## A shield on open sand is louder than a harvester. It says so when that begins, not every second.
func hum(player: Sim.P) -> void:
	var on := (
			player.shield
			and player.dead <= 0.0
			and sim.afoot(player)
			and not sim.terrain.is_rock(player.pos.x, player.pos.z)
	)
	if on and not player.hum:
		sim.toast("Your halo calls serpents off the rock", "bad", player.peer)
	player.hum = on
