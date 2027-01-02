class_name SimEconomy
extends RefCounted
## The stores: what goes in and out of them, and what things cost to build, learn and make.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


func deposit(item: String, count: int) -> int:
	var take := mini(count, int(sim._cap - sim.storage.get(item, 0)))
	if take <= 0:
		return 0
	sim.storage[item] = sim.storage.get(item, 0) + take
	sim.progress.advance("feed_hub", take if item == "plate" else 0)
	return take


## Gives back what the crew already owned. It never vanishes because the stores are full: they hold it above the limit
## until it is used.
func refund(items: Dictionary) -> void:
	for key in items:
		if items[key] > 0:
			sim.storage[key] = sim.storage.get(key, 0) + items[key]


## What there is of something to build, learn and make with: the stores, and what friends sent.
func stock(item: String) -> int:
	return sim.storage.get(item, 0) + sim.parts.harbour.yard.get(item, 0)


func stocks() -> Dictionary:
	var all := sim.storage.duplicate()
	for key in sim.parts.harbour.yard:
		all[key] = stock(key)
	return all


func can_afford(items: Dictionary, solars := 0.0) -> bool:
	if sim.parts.dev.gratis():
		return true
	if sim.credits < solars:
		return false
	for key in items:
		if stock(key) < items[key]:
			return false
	return true


## What is short of that price, for the player.
func missing(items: Dictionary, solars := 0.0) -> String:
	var short := []
	var talents := ceilf(solars - sim.credits)
	if talents > 0.0:
		short.append("1 talent" if talents == 1.0 else "%s talents" % Data.fmt(talents))
	for key in items:
		if stock(key) < items[key]:
			short.append("%s %s" % [Data.fmt(items[key] - stock(key)), Data.ITEMS[key].name.to_lower()])
	return "Missing: " + ", ".join(short)


## Whether the stores are short of that price, and the player is told of what.
func lacks(player: Sim.P, items: Dictionary, solars := 0.0) -> bool:
	if can_afford(items, solars):
		return false
	sim.toast(missing(items, solars), "bad", player.peer)
	return true


func pay(items: Dictionary, solars := 0.0) -> void:
	if sim.parts.dev.gratis():
		return
	sim.credits -= solars
	for key in items:
		# what friends sent goes first
		sim.storage[key] = (
				sim.storage.get(key, 0)
				- (items[key] - sim.parts.harbour.spend(key, items[key]))
		)


func tech_items(id: String) -> Dictionary:
	return Data.tech_items(id, sim.crew, sim.measure("goods"))


func offer(rank: int) -> Dictionary:
	return Data.offer(rank, sim.crew, sim.measure("goods"))


func psalm_items(id: String, had: int) -> Dictionary:
	return Data.psalm_items(id, had, sim.crew, sim.measure("goods"))


func tech_cost(id: String) -> float:
	return Data.tech_cost(id, sim.crew) * sim.mod("research")


## What the crew pays to build one.
func cost_of(type: String) -> Dictionary:
	return Data.scaled(Data.build_cost(type, sim.gifts, sim.covenant), sim.mod("build_cost"))


## What taking something down gives back of its price: all that was paid where goods are cheaper than usual, and no more
## than the usual where they are dearer.
func kept() -> float:
	return minf(1.0, sim.measure("goods"))


func back(cost: Dictionary) -> Dictionary:
	return Data.scaled(cost, kept())


func charter_cost(field: int) -> float:
	return Data.charter_cost(field, sim.crew)


func has_tech(def: Dictionary) -> bool:
	return Data.knows(def, sim.techs)


## Whether a machine may be told to make this.
func can_make(recipe: String) -> bool:
	return (
			has_tech(Data.RECIPES[recipe])
			or Data.RECIPES[recipe].machine in sim.brought and not Data.RECIPES[recipe].has("writ")
	)


func harv() -> Dictionary:
	return Data.HARVESTER[2 if sim.techs.has("harvester3") else (1 if sim.techs.has("harvester2") else 0)]


func gift_cost() -> float:
	return snappedf(Data.WORKS_GIFT * pow(Data.WORKS_GIFT_GROWTH, minf(sim.level, 12)) * sim.cost_mul(), 10.0)


func has_gear(player: Sim.P, id: String) -> bool:
	return id in sim.gear.get(player.name, []) or id in sim.gear.get("*", [])


## The station they stand at. If there is none within reach it says where to go and gives null.
func station_for(player: Sim.P, type: String) -> Factory.B:
	var station := sim.fac.station(type, player.p2())
	var title: String = Data.BUILDINGS[type].name.to_lower()
	if station == null:
		sim.toast(
				"Build %s%s first" % ["" if type == "law" else "an " if title[0] == "a" else "a ", title],
				"bad",
				player.peer
		)
		return null
	var far := Factory.gap(station, player.p2())
	if far > Factory.use(station) + (Data.STATION_SLACK if sim.trust else 0.0):
		sim.toast("Go to the %s, %d m away" % [title, far], "bad", player.peer)
		return null # a bad line never says no to someone who stands there
	station.timer = Data.STATION_LIT
	return station


func deposit_request(peer: int, player: Sim.P) -> void:
	if sim.fac.store_near(player.p2()) and player.load() > 0:
		var count := 0
		var left := {}
		for key in player.pack:
			var took := deposit(key, player.pack[key])
			count += took
			if player.pack[key] > took:
				left[key] = player.pack[key] - took
		player.pack = left
		if count == 0:
			sim.toast("Your stores are full of what you carry", "bad", peer)
			return
		sim.parts.multitude.put(player)
		sim.toast(
				"Unloaded %d items" % count + ("" if left.is_empty() else ". No room for %d" % player.load()),
				"good",
				peer
		)
		sim.progress.advance("deposit", 1)


func withdraw_request(player: Sim.P, args: Array) -> void:
	if sim.fac.store_near(player.p2()):
		var count := mini(args[1], mini(sim.storage.get(args[0], 0), sim.pack_max(player) - player.load()))
		if count > 0:
			sim.storage[args[0]] -= count
			player.pack[args[0]] = player.pack.get(args[0], 0) + count
			sim.parts.multitude.took(player, args[0], count)
