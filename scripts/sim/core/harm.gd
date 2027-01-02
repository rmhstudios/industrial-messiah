class_name SimHarm
extends RefCounted
## What hurts a person: blows, shields and parries, falling and where they lie then.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## Something swings at a player. Their own machine judges whether they dodged or blocked in time, by what they saw.
func hurt_player(player: Sim.P, amount: float, from: Vector2, melee := true, by := 0, reach := 0.0) -> void:
	if player.dead > 0.0 or safe(player) or sim.parts.dev.god.has(player.peer):
		return
	amount *= sim.parts.scapegoat.ward(player) * float(sim.parts.prayer.ward(player))
	amount *= sim.parts.callings.gift(player, "ward")
	if sim.parts.dev.buddha.has(player.peer):
		amount = minf(amount, player.hp - 1.0)
		if amount <= 0.0:
			return # or their own machine would see them fall
	if sim.trust:
		# The list is a row of `Rows.Strike`.
		sim.emit.call("strike", [amount, from, melee, by, reach, sim.time], player.peer)
		return
	if player.dodge > 0.0:
		return
	var up := (
			player.block
			and absf(angle_difference(player.yaw, atan2(-(from.x - player.pos.x), -(from.y - player.pos.z))))
			< Data.BLOCK_ARC
	)
	var answer := ""
	if up:
		answer = "parry" if player.block_t < Data.PARRY_WINDOW else "block"
	take_hit(player, amount, from, melee, answer)


func take_hit(player: Sim.P, amount: float, from: Vector2, melee: bool, how: String) -> void:
	if safe(player) or sim.parts.dev.god.has(player.peer):
		return # their own machine may not know it yet
	if not sim.trust and amount >= player.hp and how != "parry" and sim.parts.angels.ward(player):
		return # in a real game their own machine decides that, see World.struck
	if how != "":
		if how == "parry":
			player.parries += 1
			sim.ach("parry", player.peer)
			if player.parries >= 10:
				sim.ach("parry_10", player.peer)
			sim.fx_others("parry", player.pos, 0, player.peer)
			sim.parts.arms.parried(player)
			for entity: Sim.Ent in sim.ents.values():
				if SimFight.on_foot(entity) and entity.pos.distance_to(from) < 1.0:
					SimFight.reel(entity, true, sim.time)
			sim.happen("parry", player.name)
			return
		amount *= Data.BLOCKED
		sim.fx_others("block", player.pos, 0, player.peer)
	if player.shield and player.shield_hp > 0.0 and (not melee or amount < Data.HALO_STOPS_MELEE):
		var soaked := minf(player.shield_hp, amount)
		player.shield_hp -= soaked
		amount -= soaked
		sim.fx_others("shield", player.pos, 0, player.peer)
	if amount <= 0.0:
		return
	sim.parts.jonah.struck(player, from)
	player.hp = maxf(player.hp - amount, 1.0 if sim.parts.dev.buddha.has(player.peer) else -INF)
	player.hurt_t = Data.HURT_REST
	player.parries = 0
	if not sim.trust:
		sim.emit.call("hurt", [amount, from], player.peer)
	sim.seats.holder_gone(-player.peer)
	if player.on < 0:
		sim.seats.let_go(player) # a blow parts whoever carries and is carried
	if player.hp <= 0.0:
		kill_player(player)


func safe(player: Sim.P) -> bool:
	for part: Part in sim.having(&"safe"):
		if part.safe(player):
			return true
	return false


func kill_player(player: Sim.P) -> void:
	var under: Sim.Ent = sim.ents.get(player.vehicle if player.vehicle else player.worm)
	sim.vehicles.leave_wheel(player)
	if player.seat != Sim.WALKS:
		sim.seats.let_go(player)
	elif Deck.hangs(player.deck):
		sim.seats.let_go(player, player.pos) # off the ladder one falls
	sim.seats.holder_gone(-player.peer)
	if player.on == 0:
		player.pos = lies(player, under)
	player.hp = 0.0
	player.deaths += 1
	if sim.parts.lazarus.lay(player):
		player.dead = Data.LAZARUS.wait
	else:
		player.dead = Data.LAZARUS.soon
		player.pack = {}
	sim.toast(player.name + " fell", "bad", 0, player.p2())
	sim.emit.call("died", player.deaths, player.peer)
	if player.deaths >= 10:
		sim.ach("egg_ghola", player.peer)
	sim.happen("fell", player.name)


## Where a friend can get at them: on the ground, beside what they drove or rode. That may break just now, and they are
## no longer in it.
func lies(player: Sim.P, under: Sim.Ent) -> Vector3:
	if under == null:
		for entity: Sim.Ent in sim.ents.values():
			if entity.kind in Data.DRIVEN and entity.pos.distance_to(player.p2()) < 1.0:
				under = entity
				break
	return (
			sim.seats.unbuilt(sim.terrain.at(under.pos) + sim.seats.aside(under, 1.5)) if under
			else sim.seats.ground(player.pos)
	)


func shield_request(peer: int, player: Sim.P, args: Array) -> void:
	if args[0] and sim.mod("halo") <= 0.0:
		sim.toast("Halos do not work now", "bad", peer)
		return
	player.shield = args[0] and sim.economy.has_gear(player, "shield")
	if args[0] and not player.shield and sim.techs.has("shield"):
		sim.toast("Make a halo at a carpenter's shop first", "bad", peer)
