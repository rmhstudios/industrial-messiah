class_name SimBuilding
extends RefCounted
## Putting buildings up and taking them down, by whoever asks for it and by what breaks them.

var sim: Sim
## While this is a list, whoever is taken down is only written into it: whoever made it one tells everybody of all of
## them together, and looks after the roofs. See `Undo.clear`.
var as_one: Variant = null


func _init(world: Sim) -> void:
	sim = world


func update(building: Factory.B, by: Sim.P = null) -> void:
	# the list is a row of `Rows.Changed`
	sim.emit.call(
			"bupd",
			[
				building.id,
				building.rot,
				building.hp,
				building.recipe,
				building.filter,
				by.peer if by else 0,
				by.seq if by else 0,
			],
			0
	)


## `piece`: part of a room, which is paid for and told of as one.
func build(
		p: Sim.P,
		type: String,
		pos: Vector2i,
		rot: int,
		quiet := false,
		piece := false,
		tier: Variant = 1,
		set_up: Array = []
) -> bool:
	if not Data.BUILDINGS.has(type) or type in ["hub", "hatch"]:
		return false # neither is built by anybody
	if type == "room":
		return build_room(p, pos, rot)
	var def: Dictionary = Data.BUILDINGS[type]
	if not sim.economy.has_tech(def) and not sim.gifts.has(type) or not sim.parts.trowel.may(type, tier):
		return false
	var middle: Vector2 = (Vector2(pos) + Vector2.ONE * def.size * 0.5) * Data.TILE
	if middle.distance_to(p.p2()) > (Data.BUILD_FAR_QUIET if quiet else Data.BUILD_FAR):
		return false
	var there := sim.fac.at(pos)
	if there and there.type == type and there.kind == "belt": # drawn over again: it turns, for nothing
		if there.rot != posmod(rot, 4):
			var was := there.rot
			sim.fac.set_rot(there, posmod(rot, 4))
			update(there, p)
			sim.parts.undo.turned(p, there, was, quiet)
		return true
	if quiet and type == "track" and there and there.kind == "track":
		return true # a line goes on over what lies there, that is how tracks cross
	var why := sim.fac.can_place(type, pos, rot)
	if why != "":
		if not quiet:
			sim.toast(why, "bad", p.peer)
		return quiet
	var list_price := (
			{} if piece
			else Data.tile_cost(type, pos, sim.economy.cost_of(type), sim.covenant) if tier == 1
			else Data.scaled(Tiers.price(type, tier, sim.covenant), sim.mod("build_cost"))
	)
	var bill := sim.fac.bill(type, pos, list_price, sim.covenant, sim.economy.kept())
	var cost: Dictionary = bill[0]
	# what the crew has one of moves, and the old one gives its price back
	var old: Array = []
	if def.get("one", false):
		old = sim.fac.of(def.kind).duplicate()
	if not sim.economy.can_afford(outlay(type, cost)):
		sim.toast("Not enough materials", "bad", p.peer)
		return false
	for other: Factory.B in old:
		take_down(other)
	if there and there.kind == "belt" and Factory.given(there):
		sim.gifts[there.type] = sim.gifts.get(there.type, 0) + 1 # as if it was taken down
	sim.economy.pay(cost)
	sim.economy.refund(bill[1])
	var building := sim.fac.add(type, pos, posmod(rot, 4))
	if sim.gifts.has(type):
		sim.fac.present(building)
		sim.gifts[type] -= 1
		if sim.gifts[type] < 1:
			sim.gifts.erase(type)
	sim.fac.set_up(building, set_up, sim.economy.can_make)
	# the list is a row of `Rows.Built`
	sim.emit.call("badd", [building.id, type, pos, building.rot, building.hp, building.recipe, building.filter], 0)
	if building.kind == "bed":
		sleeps(p.name, building.id)
	elif building.kind == "tent":
		sim.parts.tent.pitched(p, building)
	sim.repair.clear_ruin(type, pos, building.rot)
	built(building)
	sim.parts.trowel.set_tier(building, tier)
	var turned: Factory.B = there if building.kind == "belt" or type == "beacon" else null
	sim.parts.undo.built(p, building, cost, quiet, turned, bill[1])
	if not piece:
		sim.market.reached("build", type)
		sim.happen("built", p.name, [type])
	if building.kind == "thumper" and sim.calm():
		sim.toast(Sim.HUSH, "info", p.peer)
	elif building.kind == "thumper":
		sim.parts.brood.horn(p, building.center())
	return true


## What building one costs: of what the crew has one of, the one that stands gives its price back.
func outlay(type: String, cost: Dictionary) -> Dictionary:
	if not Data.BUILDINGS[type].get("one", false):
		return cost
	var bill := cost.duplicate()
	for other: Factory.B in sim.fac.of(Data.BUILDINGS[type].kind):
		var had := sim.economy.back(Factory.worth(other, sim.covenant))
		for key in had:
			bill[key] = bill.get(key, 0) - had[key]
	return bill


## Every piece that is not there yet, paid for as one.
func build_room(player: Sim.P, pos: Vector2i, rot: int) -> bool:
	var why := sim.fac.can_place("room", pos, rot)
	if ((Vector2(pos) + Vector2(1.5, 1.5)) * Data.TILE).distance_to(player.p2()) > Data.BUILD_FAR:
		return false
	var cost := sim.fac.kit_cost(pos, rot, sim.mod("build_cost"))
	if why == "" and not sim.economy.can_afford(cost):
		why = "Not enough materials"
	if why != "":
		sim.toast(why, "bad", player.peer)
		return false
	sim.economy.pay(cost)
	var share := minf(1.0, sim.mod("build_cost"))
	var whole_cost := sim.fac.kit_cost(pos, rot, share) # the whole price now. What failed is still missing afterwards
	for piece in Factory.kit(pos, rot):
		if not sim.fac.shell.has(Factory.key(piece[0], piece[1], piece[2])):
			build(player, piece[0], piece[1], piece[2], false, true)
	var gone := sim.fac.kit_cost(pos, rot, share)
	for key in gone:
		whole_cost[key] -= gone[key]
	var paid := Data.scaled(whole_cost, maxf(1.0, sim.mod("build_cost")))
	for key in paid:
		cost[key] -= paid[key]
	sim.economy.refund(cost) # what was charged for the pieces that failed
	sim.parts.undo.room(player, paid)
	sim.market.reached("build", "room")
	sim.happen("built", player.name, ["room"])
	return true


## Gives back what it cost and what lay in it. Why it has to stay, or "". Nobody takes down the hub or a hatch.
func take_down(building: Factory.B) -> String:
	if sim.fac.held(building) != "":
		return sim.fac.held(building)
	if building.kind == "shaft" and sim.parts.caverns.needed(building):
		return "Somebody is still down there"
	if building.type == "track" and sim.fac.rails.over(building.pos.x, building.pos.y):
		var chariot = sim.parts.chariots.of(sim.fac.rails.over(building.pos.x, building.pos.y))
		return "%s stands on it" % chariot.get("name", "")
	if building.type in ["hub", "hatch"]:
		return ""
	if Factory.given(building):
		sim.gifts[building.type] = sim.gifts.get(building.type, 0) + 1
	sim.economy.refund(sim.economy.back(Factory.worth(building, sim.covenant)))
	sim.economy.refund(Factory.goods(building))
	destroy(building, false)
	if building.type == "temple":
		sim.parts.temple.undone()
	return ""


## `count` off: whoever builds many at a time counts once, after the last of them.
func built(building: Factory.B, count := true) -> void:
	match building.kind:
		"belt":
			sim.ach("first_belt")
		"statue":
			sim.ach("statue")
			sim.toast("The Colossus stands. Very humble.", "faith")
	if building.kind == "thumper" and sim.calm():
		building.timer = 0.0
	if building.type == "worm_pen":
		sim.ach("worm_pen")
		# its worm moves in with the first feed, until then nothing can starve
		sim.fac.nat.set_mstate(building.id, PackedFloat32Array([0, 0, 0, -Data.PEN.empty, 0]))
	if building.kind == "belt" and sim.fac.belts >= 500:
		sim.ach("belts_500")
	if building.kind in ["shaft", "pillar", "hoist"]:
		sim.parts.caverns.built(building)
	if count:
		recount()


func recount(known := true) -> void:
	sim.pil = sim.parts.land.pilgrims() + sim.parts.multitude.home
	sim.cap = sim.hub_cap()
	if known and sim.pil >= 50:
		sim.ach("pilgrims")


## Everybody hears of many new buildings at once. rows: [id, type, tile, rot, recipe, filter]. higher: [id, tier] of
## those that are not of the first.
func tell_many(rows: Array, higher := []) -> void:
	if rows:
		var raw := var_to_bytes(rows)
		sim.emit.call("blay", [raw.compress(FileAccess.COMPRESSION_DEFLATE), raw.size()], 0)
		recount()
	if higher:
		sim.parts.trowel.tell_raised(higher) # after they are told of, so that there is something to raise


func destroy(building: Factory.B, violent := true) -> void:
	if violent and building.type not in ["worm_pen", "thumper", "tent"]:
		sim.repair.to_rubble(
				[
					building.type,
					building.pos,
					building.rot,
					building.recipe,
					building.filter,
					building.center(),
					building.tier,
					building.id,
				]
		)
	sim.fac.remove(building)
	if as_one == null or building.type == "beacon":
		sim.emit.call("bdel", [building.id, violent], 0)
		recount()
	else:
		as_one.append(building.id)
	if building.kind in ["shaft", "pillar", "hoist"]:
		sim.parts.caverns.gone(building)
	if building.type == "beacon":
		var track := sim.fac.add("track", building.pos, 0)
		# the list is a row of `Rows.Built`
		sim.emit.call("badd", [track.id, track.type, track.pos, track.rot, track.hp, "", ""], 0) # it stood on one
	if violent:
		sim.stats.lost = sim.stats.get("lost", 0) + 1
		if not sim.raid.is_empty():
			sim.raid.lost = sim.raid.get("lost", 0) + 1
		sim.happen("lost", "", [building.type])
		if building.type == "worm_pen":
			sim.worms.rogue(building.center())
	if as_one == null and building.kind == "shell" and building.def.layer == 2:
		for roof in sim.fac.falling():
			destroy(roof, violent)
			if not violent:
				sim.economy.refund(sim.economy.back(Factory.worth(roof, sim.covenant)))


func hurt(building: Factory.B, amount: float) -> void:
	if building.def.get("safe", false) or not sim.fac.all.has(building.id):
		return # a roof may have come down with its wall a moment ago
	building.hp -= amount
	if building.kind == "hub" and building.hp < 1.0:
		building.hp = building.maxhp * 0.5
		var lost := sim.credits * Data.HUB_LOSS
		sim.credits -= lost
		sim.toast("Home ransacked: %s talents lost" % Data.fmt(lost), "bad")
		sim.end_raid(false)
		return
	if building.hp <= 0.0:
		destroy(building)
	else:
		sim.fac.struck[building.id] = building


## Makes a bed theirs, and with that they no longer wake at the tent in the field.
func sleeps(name: String, id: int) -> void:
	sim.beds[name] = id
	sim.parts.tent.leave(name)


func line_request(peer: int, player: Sim.P, args: Array) -> void:
	var no := ""
	for step_ in (args[1] as Array).slice(0, 80):
		if no == "":
			no = sim.fac.holder((Vector2(step_[0]) + Vector2(0.5, 0.5)) * Data.TILE)
	if no:
		sim.toast(no, "bad", peer) # once, not for every tile
	# a third value: the stream goes under something there, by a burrow of that tier, see Dive
	for step_ in (args[1] as Array).slice(0, 80):
		var laid: bool
		if step_.size() > 2:
			laid = build(player, "tunnel", step_[0], step_[1], true, false, step_[2])
		else:
			var tier: Variant = args[2] if args.size() > 2 else 1
			laid = build(player, args[0], step_[0], step_[1], true, false, tier, args.slice(3))
		if not laid:
			break


func remove_request(peer: int, player: Sim.P, args: Array) -> void:
	var building: Factory.B = sim.fac.all.get(args[0])
	var no: String = sim.parts.undo.dismantle(player, building) if building else ""
	if no != "":
		sim.toast(no, "bad", peer)
	elif building and building.type not in ["hub", "hatch"]:
		sim.happen("removed", player.name, [building.type])


func recipe_request(player: Sim.P, args: Array) -> void:
	var building: Factory.B = sim.fac.all.get(args[0])
	if building and building.kind != "port" and building.recipe == str(args[1]):
		update(building, player)
		return # the same again: it goes on
	var had: Dictionary = Factory.goods(building) if building and building.kind != "port" else {}
	if building and sim.fac.ask_recipe(building, args[1], sim.economy.can_make):
		if building.kind != "port":
			sim.economy.refund(had)
			building.out = {} # what is done of the old kind would lie there for ever
		update(building, player)


func filter_request(player: Sim.P, args: Array) -> void:
	var building: Factory.B = sim.fac.all.get(args[0])
	if building and sim.fac.ask_filter(building, args[1]):
		update(building, player)


func rotate_request(player: Sim.P, args: Array) -> void:
	var building: Factory.B = sim.fac.all.get(args[0])
	if building and Factory.turns(building):
		sim.fac.set_rot(building, (building.rot + 1) % 4)
	if building:
		update(building, player) # also when it stays as it is: their own machine may have turned it already


func use_request(player: Sim.P, args: Array) -> void:
	var building: Factory.B = sim.fac.all.get(args[0])
	if building and building.kind == "station" and Factory.gap(building, player.p2()) < Data.STATION_USE:
		building.timer = Data.STATION_LIT # somebody works at it, for everyone to see


func bed_request(peer: int, player: Sim.P, args: Array) -> void:
	var building: Factory.B = sim.fac.all.get(args[0])
	if building and building.kind == "bed":
		sleeps(player.name, building.id)
		sim.toast("You will wake here", "good", peer)
		sim.parts.years.slept(player)
