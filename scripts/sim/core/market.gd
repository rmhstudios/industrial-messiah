class_name SimMarket
extends RefCounted
## The market: prices, selling and buying, what the crew saves up for, and the charters of new fields.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


func can_trade(peer: int) -> bool:
	if sim.fac.trading():
		return true
	sim.toast("Raise a trade mast first", "bad", peer)
	return false


func depth(item: String) -> float:
	return (
			float(Data.ITEMS[item].depth)
			* sim.cost_mul()
			* (1.0 + Data.LEGEND_DEPTH * Data.legend(sim.spice.extracted, sim.spice.reserve))
			* Data.psalm(sim.psalms, "plenty")
			* sim.mod("market")
			* sim.parts.years.deep(item)
	)


## What one is worth while nobody has sold any.
func value(item: String) -> float:
	return float(Data.ITEMS[item].value) * sim.mod("price") * (sim.mod("scales") if item == "tooth" else 1.0)


## How many times its value is paid just now, see the part `years`.
func season(item: String) -> float:
	return sim.parts.years.season(item)


func price(item: String) -> float:
	return value(item) * season(item) * exp(-sim.glut.get(item, 0.0) / depth(item))


func sell(item: String, count: int) -> float:
	var deep := depth(item)
	var sold: float = sim.glut.get(item, 0.0)
	var worth := value(item) * season(item)
	var gain := worth * deep * (exp(-sold / deep) - exp(-(sold + count) / deep))
	sim.glut[item] = sold + count
	sim.credits += gain
	sim.stats.earned = sim.stats.get("earned", 0.0) + gain
	sim.stats.sold = sim.stats.get("sold", 0) + count
	return gain


func extract(place: Vector2, want: float, radius: float) -> float:
	var taken := sim.spice.take(place, want, radius)
	if taken > 0.0:
		sim.stats.extracted = sim.spice.extracted
	return taken


## The list with this goal added at the end, moved to the front (`first`) or taken out.
static func aimed(list: Array, goal: Array, on: bool, first := false) -> Array:
	var rest := list.filter(func(other): return other[0] != goal[0] or other[1] != goal[1])
	if not on:
		return rest
	if rest.size() < list.size():
		return list.filter(func(other): return not other in rest) + rest if first else list
	return list + [goal] if list.size() < Data.GOALS else list


func reached(kind: String, id: String) -> void:
	if sim.goals:
		sim.goals = aimed(sim.goals, [kind, id], false)


func goal_items(goal: Array) -> Dictionary:
	if goal[0] == "tech":
		return sim.economy.tech_items(goal[1])
	if goal[0] == "build":
		return sim.economy.cost_of(goal[1])
	return Data.ware(goal[1]).cost


## So many of a good are not for sale when somebody sells all of it.
func kept_back(item: String) -> int:
	return sim.goals.reduce(
			func(sum, goal): return sum + int(goal_items(goal).get(item, 0)),
			int(sim.hoard.get(item, 0))
	)


func second() -> void:
	for key in sim.glut.keys():
		sim.glut[key] *= exp(-1.0 / Data.MARKET_RECOVERY)
		if absf(sim.glut[key]) < 0.5:
			sim.glut.erase(key)


func charter_request(args: Array) -> void:
	var field: int = args[0]
	if (
			field > 0
			and field < sim.claims.size()
			and not sim.claims[field]
			and sim.level >= Data.ERGS[field].level
			and sim.credits >= sim.economy.charter_cost(field)
			and sim.spice.bears(field)
	):
		sim.credits -= sim.economy.charter_cost(field)
		sim.claims[field] = true
		sim.spice.set_claims(sim.claims)
		sim.toast("Charter signed: " + Data.ERGS[field].name, "good", 0, Data.erg_center(field))
		sim.fx("charter", sim.terrain.at(Data.erg_center(field)))
		sim.parts.wrath.chartered(field)


func sell_request(peer: int, player: Sim.P, args: Array) -> void:
	var count: int = mini(
			args[1],
			sim.storage.get(args[0], 0) - (kept_back(args[0]) if args.size() > 2 and args[2] else 0)
	)
	if not can_trade(peer):
		return # the third: only what is to spare
	if count > 0:
		sim.storage[args[0]] -= count
		var gain := sell(args[0], count)
		sim.toast("Sold %d %s for %s" % [count, Data.ITEMS[args[0]].name.to_lower(), Data.fmt(gain)], "good", peer)
		sim.ach("first_sale")
		sim.progress.advance("sell", 1)
		sim.happen("sold", player.name, [gain])
		if count == 1 and args[0] == "raw_spice":
			sim.ach("one_grain", peer)


func buy_request(peer: int, args: Array) -> void:
	if not can_trade(peer) or args.size() < 2 or not args[1] is int:
		return # nobody buys half of one
	var cost: float = (
			Data.ITEMS[args[0]].value * Data.BUY_MARKUP * args[1] if args[0] in Data.BUYABLE and args[1] > 0
			else INF
	)
	if sim.credits >= cost and sim.storage.get(args[0], 0) + args[1] <= sim._cap:
		sim.credits -= cost
		sim.storage[args[0]] = sim.storage.get(args[0], 0) + args[1]
	else:
		sim.toast("Cannot buy that much", "bad", peer)


func goal_request(peer: int, player: Sim.P, args: Array, act: String) -> void:
	if args.size() < 2 or not Data.is_goal(args[0], args[1]) or args[0] == "tech" and sim.techs.has(args[1]):
		return
	var had := sim.goals.size()
	sim.goals = aimed(
			sim.goals,
			[str(args[0]), str(args[1]), player.name],
			act == "goal_first" or args.size() < 3 or args[2] == true,
			act == "goal_first"
	)
	if sim.goals.size() > had and sim.players.size() > 1:
		sim.toast("%s set a goal: %s" % [player.name, Data.goal_name(args[0], args[1])])
	elif (
			sim.goals.size() == Data.GOALS
			and not sim.goals.any(func(goal): return goal[0] == args[0] and goal[1] == args[1])
	):
		sim.toast("The crew has %d goals already" % had, "bad", peer)


func hoard_request(args: Array) -> void:
	if args.size() < 2 or not Data.ITEMS.has(args[0]) or not args[1] is int:
		return
	var key := str(args[0])
	sim.hoard[key] = clampi(args[1], 0, Data.HOARD_MOST)
	if sim.hoard[key] == 0:
		sim.hoard.erase(key)
