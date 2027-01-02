class_name SimSaving
extends RefCounted
## What goes with the saves: the world for another machine, what is kept for those aboard, and numbers that went bad.

var sim: Sim
var kept_t := 0.0


func _init(world: Sim) -> void:
	sim = world


## The whole world for another machine that takes over, while the peers in `staying` stay in it: what they carry and
## where they are goes along, see Passing, and so do the serpents. Everybody else leaves, so their things go to the
## stores as ever. It opens like any save.
func to_pass(staying: Array, whole := true) -> Dictionary:
	var data := sim.to_save(whole)
	var going := sim.aboard.duplicate(true)
	for key in going:
		take_out(data.storage, Passing.goods(going[key]))
	for player: Sim.P in sim.players.values():
		if player.peer in staying and player.id != "" and not going.has(player.id):
			going[player.id] = Passing.of(sim, player)
			take_out(data.storage, Passing.goods(going[player.id]))
	data.aboard = going
	data.now = Passing.now(sim)
	return data


static func take_out(from: Dictionary, goods: Dictionary) -> void:
	for key in goods:
		from[key] -= goods[key]


func second() -> void:
	kept_t -= 1.0
	if kept_t > 0.0:
		return
	for stay in sim.aboard.values():
		sim.economy.refund(Passing.goods(stay))
	sim.aboard = {}


## The numbers of `NUMBERS`, `MAYBE`, the standing and the stores, as a copy.
func numbers() -> Dictionary:
	var copy := { storage = sim.storage.duplicate(), rep = sim.rep.duplicate() }
	for key in SimSaveCheck.NUMBERS + SimSaveCheck.MAYBE:
		copy[key] = sim.spice.extracted if key == "extracted" else sim.get(key)
	return copy


## Puts those that went bad, as a fault in a calculation leaves them, back to what they are in `good`. True if there was
## one.
func mend() -> bool:
	var was := numbers()
	var mended := false
	for key in SimSaveCheck.NUMBERS + SimSaveCheck.MAYBE:
		if SimSaveCheck.number(was[key]):
			continue
		mended = true
		if key == "extracted":
			sim.spice.nat.extracted = sim.good[key]
		else:
			sim.set(key, sim.good[key])
	for key in sim.storage.keys():
		if not SimSaveCheck.number(sim.storage[key]):
			sim.storage[key] = sim.good.storage.get(key, 0)
			mended = true
	for i in sim.rep.size():
		if not SimSaveCheck.number(sim.rep[i]):
			sim.rep[i] = sim.good.rep[i]
			mended = true
	for player: Sim.P in sim.players.values():
		for key in player.pack.keys():
			if not SimSaveCheck.number(player.pack[key]):
				player.pack.erase(key)
				mended = true # they are saved with the stores
	return mended
