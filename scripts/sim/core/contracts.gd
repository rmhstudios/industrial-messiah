class_name SimContracts
extends RefCounted
## The contracts of the houses: offered, accepted, delivered and failed.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


func second() -> void:
	for contract in sim.contracts.duplicate():
		var was: float = contract.left
		contract.left -= sim.mod("contracts")
		if contract.on and was > Data.CONTRACT_WARN and contract.left <= Data.CONTRACT_WARN and contract.left > 0.0:
			warn(contract) # crossed just now, so not again after loading
		if contract.left <= 0.0:
			sim.contracts.erase(contract)
			sim.economy.refund({ contract.item: contract.get("got", 0) })
			if contract.on:
				sim.toast(
						"%s is offended: contract failed%s"
						% [
							Data.HOUSES[contract.house].name,
							". What you delivered is back" if contract.get("got", 0) else "",
						],
						"bad"
				)
				sim.parts.wrath.failed(contract.house)
	sim.contract_t -= sim.mod("contracts")
	if sim.contract_t <= 0.0 and sim.level >= 2:
		sim.contract_t = sim.rng.randf_range(Data.CONTRACT_EVERY_LEAST, Data.CONTRACT_EVERY_MOST)
		if sim.contracts.size() >= 3:
			return
		var houses := range(4)
		if sim.parts.has("parley"):
			houses += sim.parts.parley.traders() # a trade pact: drawn twice as often
		var house: int = houses[sim.rng.randi_range(0, houses.size() - 1)]
		var opts := []
		for want in Data.HOUSES[house].wants:
			if sim.fac.made.get(want, 0) > Data.CONTRACT_MADE:
				opts.append(want)
		if sim.fac.made.get("plate", 0) > Data.CONTRACT_PLATES and opts.is_empty():
			opts = ["plate", "gear"] if sim.fac.made.get("gear", 0) > Data.CONTRACT_MADE else ["plate"]
		if opts.is_empty():
			return
		var it: String = opts[sim.rng.randi() % opts.size()]
		var count := int(
				clampf(
						sim.fac.made[it] * Data.CONTRACT_SHARE + Data.CONTRACT_LEAST,
						Data.CONTRACT_LEAST,
						float(Data.ITEMS[it].depth) * 0.5
				)
		)
		sim.contracts.append(
				{
					house = house,
					item = it,
					n = count,
					pay = snappedf(
							count * float(Data.ITEMS[it].value) * Data.CONTRACT_PAY * sim.parts.wrath.pays(house),
							1.0
					),
					left = Data.CONTRACT_OPEN,
					on = false,
				}
		)
		sim.toast("%s offers a contract" % Data.HOUSES[house].name)


## An accepted contract is about to run out. What is missing is what the house still wants, unless the stores hold it
## all.
func warn(contract: Dictionary) -> void:
	var left: int = contract.n - contract.get("got", 0)
	var what: String = Data.ITEMS[contract.item].name.to_lower()
	var who: String = Data.HOUSES[contract.house].name
	var what_ := (
			"deliver your %s to %s" % [what, who] if sim.storage.get(contract.item, 0) >= left
			else "%s still wants %d %s" % [who, left, what]
	)
	sim.toast("%d minutes left: %s" % [roundi(Data.CONTRACT_WARN / 60.0), what_], "bad")


## Which contract they mean: [place in the list, item, house]. The list may have moved up while the word was on its way.
## -1: it is gone.
func which(word: Array) -> int:
	var fits := func(i: int) -> bool:
		return word.size() < 3 or sim.contracts[i].item == word[1] and sim.contracts[i].house == word[2]
	var count := sim.contracts.size()
	if word[0] is int and word[0] >= 0 and word[0] < count and fits.call(word[0]):
		return word[0]
	if word.size() < 3:
		return -1
	return range(count).filter(fits).reduce(func(x, i): return i if x < 0 else x, -1)


## As much as there is, as often as they like: the house pays once it has all of it. What came too little for goes back
## when the time is up.
func deliver(player: Sim.P, i: int) -> void:
	if i < 0:
		return
	var contract: Dictionary = sim.contracts[i]
	var count := mini(sim.storage.get(contract.item, 0), contract.n - contract.get("got", 0))
	if not contract.on or count < 1:
		sim.toast("Not enough %s" % Data.ITEMS[contract.item].name.to_lower(), "bad", player.peer)
		return
	sim.storage[contract.item] -= count
	contract.got = contract.get("got", 0) + count
	if contract.got < contract.n:
		sim.toast(
				"Delivered %d %s, %d to go"
				% [count, Data.ITEMS[contract.item].name.to_lower(), contract.n - contract.got],
				"good",
				player.peer
		)
		return
	sim.credits += contract.pay
	sim.contracts.erase(contract)
	sim.toast("Contract filled: +%s talents" % Data.fmt(contract.pay), "good")
	sim.parts.wrath.filled(contract.house)


func accept_request(args: Array) -> void:
	var i := which(args)
	if i >= 0 and not sim.contracts[i].on:
		sim.contracts[i].on = true
		sim.contracts[i].left = Data.CONTRACT_TIME
