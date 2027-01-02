class_name SimRepair
extends RefCounted
## What raiders and serpents broke, and mending it.

const HELD := "Others hold the ground it stood on"
const POOR := "Not enough materials"

var sim: Sim
## [type, tile, rot] of each of them, and how many there were when that was written down.
var _rubble := {}
var _rubble_n := -1
var _under := {} ## the ground each lies on, see `SimRepair.ground_of` -> its [type, tile, rot]


func _init(world: Sim) -> void:
	sim = world


func lying() -> Dictionary:
	if _rubble_n != sim.ruins.size():
		_rubble = {}
		_under = {}
		_rubble_n = sim.ruins.size()
		for ruin in sim.ruins:
			lay(ruin)
	return _rubble


func lay(ruin: Array) -> void:
	var key := [ruin[0], ruin[1], ruin[2]]
	_rubble[key] = true
	for cell in ground_of(ruin[0], ruin[1], ruin[2]):
		_under[cell] = key


## What a building takes up for itself: its tiles, or its place in a room. A lamp shares its tile with the track under
## it.
static func ground_of(type: String, pos: Vector2i, rot: int) -> Array:
	var def: Dictionary = Data.BUILDINGS[type]
	if def.kind == "shell":
		return [Factory.key(type, pos, rot)]
	if type == "beacon":
		return [Vector3i(pos.x, pos.y, -1)]
	var size: int = def.get("size", 1)
	return range(size * size).map(func(j): return pos + Vector2i(j % size, j / size))


## Whatever lay there before was built over, so it is forgotten: else a stream laid another way since would come back as
## it ran at first.
func to_rubble(ruin: Array) -> void:
	lying()
	for cell in ground_of(ruin[0], ruin[1], ruin[2]):
		var old: Array = _under.get(cell, [])
		if old:
			clear_ruin(old[0], old[1], old[2])
	sim.ruins.append(ruin)
	lay(ruin)
	_rubble_n = sim.ruins.size()
	sim.wrecked += 1
	if sim.ruins.size() > Data.RUINS.most:
		clear_ruin(sim.ruins[0][0], sim.ruins[0][1], sim.ruins[0][2])


func clear_ruin(type: String, pos: Vector2i, rot: int) -> void:
	var key := [type, pos, rot]
	if not lying().erase(key):
		return
	for cell in ground_of(type, pos, rot):
		if _under.get(cell) == key:
			_under.erase(cell)
	for i in range(sim.ruins.size() - 1, -1, -1):
		if sim.ruins[i][0] == type and sim.ruins[i][1] == pos and sim.ruins[i][2] == rot:
			sim.ruins.remove_at(i)
	_rubble_n = sim.ruins.size()
	sim.wrecked += 1


## What raising one of `ruins` again costs.
static func mend_cost(ruin: Array, covenant_ := "", kept_ := 1.0) -> Dictionary:
	var tier: int = ruin[6] if ruin.size() > 6 else 1
	var price: Dictionary
	if tier > 1:
		price = Tiers.price(ruin[0], tier, covenant_)
	else:
		price = Data.tile_cost(ruin[0], ruin[1], Data.cost_in(ruin[0], covenant_), covenant_)
	return Factory.part(Data.scaled(price, kept_), Data.MEND)


## Pays for one of `ruins` and raises it as it was, or says why not. It gets its old number back: by that burrows know
## which of them belong together. One in whose place something else stands by now is forgotten.
func raise_ruin(ruin: Array, share := 1.0) -> String:
	if (
			sim.fac.holder(
					(Vector2(ruin[1]) + Vector2.ONE * int(Data.BUILDINGS[ruin[0]].get("size", 1)) * 0.5) * Data.TILE
			)
			!= ""
	):
		return HELD # it waits until the ground is free again
	var no := sim.fac.can_place(ruin[0], ruin[1], ruin[2])
	if no != "":
		if Data.BUILDINGS[ruin[0]].get("layer", -1) != 1 and (ruin[0] != "beacon" or sim.fac.at(ruin[1])):
			clear_ruin(ruin[0], ruin[1], ruin[2]) # a roof may only be waiting for its wall, a lamp for its track
		return no
	var cost := mend_cost(ruin, sim.covenant, sim.economy.kept() * share)
	if not sim.economy.can_afford(cost):
		return POOR
	sim.economy.pay(cost)
	clear_ruin(ruin[0], ruin[1], ruin[2])
	var id: int = ruin[7] if ruin.size() > 7 else 0
	var building := sim.fac.add(ruin[0], ruin[1], ruin[2], 0 if sim.fac.all.has(id) else id)
	sim.parts.land.clear([id])
	if ruin[3] != "":
		sim.fac.set_recipe(building, ruin[3])
	if ruin[4] != "":
		sim.fac.set_filter(building, ruin[4])
	# the list is a row of `Rows.Built`
	sim.emit.call(
			"badd",
			[building.id, building.type, building.pos, building.rot, building.hp, building.recipe, building.filter],
			0
	)
	if ruin.size() > 6 and ruin[6] > 1:
		sim.parts.trowel.set_tier(building, ruin[6])
	sim.construction.recount()
	if building.kind in ["shaft", "pillar", "hoist"]:
		sim.parts.caverns.built(building)
	return ""


static func hurt_cost(building: Factory.B, covenant_ := "", kept_ := 1.0) -> Dictionary:
	return Factory.part(
			Data.scaled(Factory.price(building, covenant_), kept_),
			Data.MEND * (1.0 - building.hp / building.maxhp)
	)


## Mends one that stands and is damaged, or says why not.
func mend_one(building: Factory.B, share := 1.0) -> String:
	var cost := hurt_cost(building, sim.covenant, sim.economy.kept() * share)
	if not sim.economy.can_afford(cost):
		return POOR
	sim.economy.pay(cost)
	building.hp = building.maxhp
	sim.construction.update(building)
	return ""


## Puts right everything within reach that the stores can pay for: rebuilds what was broken, then mends what is damaged.
func mend_around(player: Sim.P) -> void:
	var up := 0
	var fixed := 0
	var spent := {}
	var short := false
	var barred := false
	var far: float = sim.parts.callings.gift(player, "mend")
	var share: float = sim.parts.callings.gift(player, "thrift")
	var order := func(ruin: Array) -> int:
		var otherwise := 4 if ruin[0] == "beacon" else 3 # a lamp stands on track
		return { 0: 0, 2: 1, 1: 2 }.get(Data.BUILDINGS[ruin[0]].get("layer", -1), otherwise)
	var near := sim.ruins.filter(func(ruin): return (ruin[5] as Vector2).distance_to(player.p2()) < far)
	near.sort_custom(func(x, y): return order.call(x) < order.call(y))
	for ruin in near:
		var cost := mend_cost(ruin, sim.covenant, sim.economy.kept() * share)
		match raise_ruin(ruin, share):
			"":
				up += 1
				for key in cost:
					spent[key] = spent.get(key, 0) + cost[key]
			HELD:
				barred = true
			POOR:
				short = true
	for building: Factory.B in sim.fac.all.values():
		if building.hp >= building.maxhp * Data.WHOLE_ENOUGH or building.center().distance_to(player.p2()) > far:
			continue
		var cost := hurt_cost(building, sim.covenant, sim.economy.kept() * share)
		if mend_one(building, share) != "":
			short = true
			continue
		fixed += 1
		for key in cost:
			spent[key] = spent.get(key, 0) + cost[key]
	if up + fixed == 0:
		var said := "Nothing here needs mending"
		if short:
			said = "Not enough materials to mend"
		elif barred:
			said = "Others hold the ground it stood on"
		sim.toast(said, "bad" if short or barred else "info", player.peer)
		return
	sim.parts.callings.learn(player, "smith", up * 2.0 + fixed)
	var done := []
	if up:
		done.append("%d rebuilt" % up)
	if fixed:
		done.append("%d mended" % fixed)
	var bill := []
	for key in spent:
		if spent[key] > 0:
			bill.append("%d %s" % [spent[key], Data.ITEMS[key].name.to_lower()])
	sim.toast(", ".join(done) + (" for " + ", ".join(bill) if bill else ""), "good", player.peer)
