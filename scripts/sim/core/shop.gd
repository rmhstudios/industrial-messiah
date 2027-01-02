class_name SimShop
extends RefCounted
## What is bought, learned and made at the stations: research, psalms, gear and vehicles.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


func research(player: Sim.P, id: String) -> void:
	if sim.techs.has(id) or not Data.TECHS.has(id) or sim.level < Data.TECHS[id].level:
		return
	if not sim.economy.station_for(player, "study"):
		return
	var it := sim.economy.tech_items(id)
	var talents: float = sim.economy.tech_cost(id) * sim.parts.callings.gift(player, "learn")
	if not sim.economy.can_afford(it, talents):
		sim.toast("Not enough talents or materials", "bad", player.peer)
		return
	sim.economy.pay(it, talents)
	sim.techs[id] = true
	sim.market.reached("tech", id)
	var said: String
	if sim.players.size() < 2:
		said = "Learned " + Data.TECHS[id].name + (". Make it at a carpenter's shop" if Data.GEAR.has(id) else "")
	else:
		said = "%s learned %s" % [player.name, Data.TECHS[id].name]
	sim.toast(said, "good")
	sim.fx("research", Vector3.ZERO, id)
	sim.happen("research", player.name, [id])


func psalm(player: Sim.P, id: String) -> void:
	if not Data.PSALMS.has(id) or sim.level < Data.PSALMS[id].level or not sim.economy.station_for(player, "study"):
		return
	var had: int = sim.psalms.get(id, 0)
	var it := sim.economy.psalm_items(id, had)
	var talents := Data.psalm_cost(id, had, sim.crew)
	if not sim.economy.can_afford(it, talents):
		sim.toast("Not enough talents or materials", "bad", player.peer)
		return
	sim.economy.pay(it, talents)
	sim.psalms[id] = had + 1
	sim.toast("%s, verse %d" % [Data.PSALMS[id].name, had + 1], "good")
	sim.fx("research", Vector3.ZERO, id)


func craft(player: Sim.P, id: String) -> void:
	var def: Dictionary = Data.GEAR.get(id, {})
	if def.is_empty() or not def.has("tech") or not sim.techs.has(def.tech) or sim.economy.has_gear(player, id):
		return
	if sim.economy.station_for(player, "workshop") == null:
		return
	if not sim.economy.can_afford(def.cost):
		sim.toast("Not enough materials", "bad", player.peer)
		return
	sim.economy.pay(def.cost)
	if not sim.gear.has(player.name):
		sim.gear[player.name] = []
	sim.gear[player.name].append(id)
	sim.toast("%s is yours" % def.name, "good", player.peer)
	sim.fx("gear", player.pos, id)


func buy_harvester(player: Sim.P) -> void:
	var owned := sim.count_ents("harvester")
	var talents := Data.harvester_price(owned, sim.crew) * sim.cost_mul()
	if not sim.techs.has("harvester") or owned >= int(sim.crew_def().fleet):
		return
	var ark := sim.economy.station_for(player, "garage")
	if ark == null:
		return
	if not sim.economy.can_afford(Data.HARVESTER_COST, talents):
		sim.toast(
				"A harvester costs %s talents, %d plates, %d gearsets"
				% [Data.fmt(talents), Data.HARVESTER_COST.plate, Data.HARVESTER_COST.gear],
				"bad",
				player.peer
		)
		return
	sim.economy.pay(Data.HARVESTER_COST, talents)
	sim.market.reached("buy", "harvester")
	var harvester := sim.spawn("harvester", Vector2.ZERO)
	harvester.maxhp = Data.HARVESTER_HP
	harvester.hp = Data.HARVESTER_HP
	harvester.state = "idle"
	roll_out(harvester, ark)
	sim.toast(
			"Your harvester rolls out of the ark" if harvester.state == "out" else "Your harvester stands outside",
			"good"
	)
	if owned + 1 >= 10:
		sim.ach("fleet")


## Out of the gate and far enough that the next one has room behind it. With something in the way it stands where there
## is room.
func roll_out(entity: Sim.Ent, building: Factory.B) -> void:
	var ahead := Vector2(Factory.DIRS[building.rot])
	var middle := building.center()
	entity.pos = Vector2(-9999, 0)
	if building.type == "garage":
		for far: int in [28, 22, 16]: # as far as it gets, so that the next one fits behind it
			if not lane(middle, ahead, far):
				continue
			entity.pos = middle - ahead * 1.25
			entity.yaw = atan2(-ahead.x, -ahead.y)
			entity.to = middle + ahead * far
			entity.state = "out"
			entity.cd = Data.GATE_ROLL
			building.timer = Data.GATE_OPEN
			return
		entity.pos = sim.vehicles.apron(middle + ahead * 16.0)
	else:
		entity.pos = sim.vehicles.apron(sim.home() + Vector2(-16.0, 18.0))


func lane(middle: Vector2, ahead: Vector2, far: int) -> bool:
	for other: Sim.Ent in sim.ents.values():
		var away := other.pos - middle
		if (
				(other.kind in Data.DRIVEN or other.kind == "wreck")
				and away.dot(ahead) > -2.0
				and away.dot(ahead) < far + 11.0
				and absf(away.cross(ahead)) < (16.0 if other.sub != "" or other.kind == "airlifter" else 7.0)
		):
			return false
	for i in range(7, far + 7):
		for j in range(-4, 5):
			var spot := middle + ahead * i + ahead.orthogonal() * j
			var tile := Vector2i(floori(spot.x * 0.5), floori(spot.y * 0.5))
			if not sim.terrain.is_rock(spot.x, spot.y) or sim.fac.at(tile) or sim.fac.piece(tile, 0):
				return false
	return true


## What flies and is sold at a station, see `Data.SOLD_AT`. d: its row, with cost, price, most and hp.
func buy_flyer(player: Sim.P, kind: String, def: Dictionary, name: String) -> void:
	if not sim.techs.has(kind) or sim.count_ents(kind) >= def.most:
		return
	var at: String = Data.SOLD_AT[kind]
	var station := sim.economy.station_for(player, at)
	if station == null:
		return
	var talents: float = def.price * sim.cost_mul()
	if not sim.economy.can_afford(def.cost, talents):
		sim.toast("Not enough talents or materials", "bad", player.peer)
		return
	sim.economy.pay(def.cost, talents)
	sim.market.reached("buy", kind)
	var flyer := sim.spawn(kind, Vector2.ZERO)
	flyer.maxhp = def.hp
	flyer.hp = flyer.maxhp
	flyer.state = "idle"
	if station.type != at:
		flyer.pos = sim.vehicles.apron(sim.home() + Vector2(18, -18))
		sim.toast("%s ready on the apron" % (name.left(1).to_upper() + name.substr(1)), "good")
		return
	var middle := station.center()
	if room_on(station, flyer):
		flyer.to = middle
	else:
		flyer.to = sim.vehicles.apron(middle + Vector2(Factory.DIRS[station.rot]) * 14.0)
	var way := (middle - sim.home()).normalized() if middle.distance_to(sim.home()) > 1.0 else Vector2.RIGHT
	flyer.pos = flyer.to + way * Data.FLYER_FROM
	flyer.y = sim.terrain.height(flyer.pos.x, flyer.pos.y) + Data.FLYER_FROM_HIGH
	flyer.yaw = atan2(way.x, way.y)
	flyer.state = "land"
	station.timer = Data.FLYER_BUSY
	sim.toast("Your %s is coming in" % name, "good")


## Whether nothing but `e` stands there or is on its way there.
func room_on(building: Factory.B, entity: Sim.Ent) -> bool:
	var clear := func(o):
		return (
				o == entity
				or o.kind not in Data.DRIVEN
				or (o.to if o.state == "land" else o.pos).distance_to(building.center()) > 9.0
		)
	return sim.ents.values().all(clear)


func buy_giant(player: Sim.P, sub: String) -> void:
	var def: Dictionary = Data.GIANTS[sub]
	var talents: float = def.price * sim.cost_mul()
	if not sim.techs.has(sub) or sim.crawlers.giant(sub):
		return
	if sim.economy.station_for(player, "airfield") == null:
		return
	if not sim.economy.can_afford(def.cost, talents):
		sim.toast("Not enough talents or materials", "bad", player.peer)
		return
	if sim.air.lifted():
		sim.toast("The cherub is busy with the %s" % SimCrawlers.sub_name(sim.air.lifted()), "bad", player.peer)
		return
	if sim.air.pilot():
		sim.toast("%s is flying the cherub" % sim.air.pilot().name, "bad", player.peer)
		return
	var to := sim.air.yard(def) if sim.fac.home() else Vector2.INF
	if not to.is_finite():
		sim.toast(
				"Needs %d by %d m of flat rock by your cottage" % [def.half.y * 2, def.half.x * 2],
				"bad",
				player.peer
		)
		return
	sim.economy.pay(def.cost, talents)
	sim.market.reached("buy", sub)
	var crawler := sim.spawn("harvester", Vector2.ZERO, sub)
	crawler.maxhp = def.hp
	crawler.hp = crawler.maxhp
	crawler.state = "idle"
	crawler.to = to
	crawler.from = to + (to - sim.home()).normalized() * Data.GIANT_FROM
	crawler.pos = crawler.from
	crawler.span = Data.GIANT_FLOWN
	crawler.lift = Data.LIFT_BEGIN
	sim.toast("The %s is coming in by air" % sub, "good")
	if sim.air.crane() == null:
		sim.spawn("airlifter", crawler.from).state = "away"


func press_request(peer: int, player: Sim.P, args: Array) -> void:
	var key := str(args[0])
	if (
			player.press != ""
			or not Data.PRESS.has(key)
			or sim.fac.store_near(player.p2(), Data.PRESS_SLACK if sim.trust else 0.0) == null
	):
		return
	if not sim.economy.can_afford(Data.PRESS[key]):
		sim.toast("Not enough materials", "bad", peer)
		return
	sim.economy.pay(Data.PRESS[key])
	player.press = key
	player.press_t = Data.PRESS_TIME
