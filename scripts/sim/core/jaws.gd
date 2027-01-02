class_name SimJaws
extends RefCounted
## The bite of a serpent: whom and what it reaches.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## A serpent's blow, as much of it as the parts let through.
func maul(player: Sim.P, amount: float, serpent: Sim.Ent, by := 0, reach := 0.0) -> void:
	for part: Part in sim.having(&"spare"):
		amount = part.spare(player, amount, serpent)
	if amount > 0.0:
		sim.harm.hurt_player(player, amount, serpent.pos, true, by, reach)


## How far from it people are still between them.
func maw(serpent: Sim.Ent) -> float:
	return Data.OLD_WORM.bite if serpent.sub == "old" else Data.MAW


func bite(serpent: Sim.Ent) -> void:
	var reach := maw(serpent)
	var hard := maxf(sim.measure("serpents"), Data.MEASURES.serpents.steps.weak) # one that was called bites, too
	for other: Sim.Ent in sim.ents.values():
		if (
				other == serpent
				or other.sub in Data.LENT
				or other.lift > 0.0
				or other.pos.distance_to(serpent.pos)
				> maxf(reach, Data.MAW_GIANT if Data.GIANTS.has(other.sub) else 0.0)
		):
			continue
		if other.kind == "harvester":
			var bitten: float
			if serpent.sub == "":
				bitten = Data.BITE_HARVESTER * hard * sim.parts.callings.wheel(other, "hull")
			elif Data.GIANTS.has(other.sub):
				bitten = other.maxhp * Data.GIANTS[other.sub].bite * hard
			else:
				bitten = Data.BITE_SMALL
			other.hp -= bitten
			other.hopper *= Data.BITE_KEEPS if other.sub == "" else Data.BITE_KEEPS_GIANT
			if other.hp <= 0.0:
				var driver_: Sim.P = sim.players.get(other.driver)
				if driver_:
					sim.vehicles.leave_wheel(driver_)
					if not sim.parts.jonah.sweep(driver_, serpent):
						maul(driver_, Data.BITE_DRIVER, serpent)
				sim.ents.erase(other.id)
				sim.toast(
						"A serpent cast down a harvester" if other.sub == ""
						else "The old serpent cast down the %s" % other.sub,
						"bad",
						0,
						other.pos
				)
				sim.ach("eaten" if other.sub == "" else "leviathan_eaten")
				sim.fx("eaten", sim.terrain.at(other.pos))
				if Data.GIANTS.has(other.sub):
					sim.happen("giant_lost", "", [other.sub])
				else:
					sim.happen("eaten", driver_.name if driver_ else "", [other.sub])
			elif Data.GIANTS.has(other.sub) and serpent.sub == "old":
				sim.toast("The %s limps. Bring it home to mend" % other.sub, "bad", 0, other.pos)
		elif other.kind == "chariot":
			sim.parts.chariots.bitten(other)
		elif SimFight.on_foot(other):
			sim.fight.hurt_enemy(other, Data.BITE_RAIDER)
		elif other.kind == "guard":
			sim.ents.erase(other.id)
	for player: Sim.P in sim.players.values():
		if (
				sim.afoot(player)
				and not sim.parts.dev.unseen.has(player.peer)
				and player.p2().distance_to(serpent.pos) < reach - 2.0
		):
			maul(player, minf(Data.BITE_PLAYER * hard, Data.BITE_PLAYER_MOST), serpent, serpent.id, reach)
	for building: Factory.B in sim.fac.all.values():
		if (
				building.kind != "hub"
				and not building.kind in Factory.RAILS
				and building.center().distance_to(serpent.pos)
				< (Data.BITE_BUILDING if serpent.sub == "" else reach * Data.BITE_BUILDING_OLD) + building.size
		):
			sim.construction.hurt(building, Data.BITE_WALLS * hard if building.kind != "thumper" else 999.0)
			if serpent.rogue:
				serpent.kills += 1
	sim.seats.tick() # whoever was on what it cast down stands on the ground now, after the blow
