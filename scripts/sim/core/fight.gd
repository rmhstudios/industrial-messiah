class_name SimFight
extends RefCounted
## The rules of blades: guards, staggers, and what a blow does to raiders and serpents.

const ROW_GAP := Data.ROW_GAP ## seconds after which the next quick blow begins a new row

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## Such a one only a parry staggers: champions, leaders, and whoever has `firm` in `Data.ENEMIES`.
static func steadfast(sub: String) -> bool:
	return sub == "champion" or Data.ENEMIES[sub].get("firm", false) or Data.ENEMIES[sub].get("lead", false)


## Those raise a guard against a row of quick blows. A halo needs none.
static func guards(sub: String) -> bool:
	return fences(sub) and not Data.ENEMIES[sub].shield


## They fight hand to hand with whoever stands before them: they wait for their turn, and those who are not steadfast
## step aside.
static func fences(sub: String) -> bool:
	return sub != "saboteur" and Data.ENEMIES[sub].range > 0.0 and Data.ENEMIES[sub].range < 6.0


## The one rule for whatever staggers a raider, host and client alike: `e` is an Ent or what the client keeps of it,
## `now` their clock. A parry always does. A blow does not while they stand firm: `Data.FIGHT.firm` seconds from the
## last stagger on.
static func reel(raider: Variant, parry: bool, now: float) -> bool:
	if not parry and (steadfast(raider.sub) or now < raider.firm):
		return false
	raider.state = "stagger"
	raider.t = 0.0
	raider.cd = maxf(raider.cd, Data.REEL_PARRIED if parry else Data.REEL_HIT)
	raider.firm = now + Data.FIGHT.firm
	raider.row = 0
	raider.owes = false
	return true


## What a blow with a blade does to them besides the harm, by the same rule for both. up: was their guard up, as whoever
## struck saw it. past: what the blow gets past, `Arms.HALO` and `Arms.GUARD`, -1: what a sword does. A halo that is out
## stops nothing. -> what turned it: "halo", "guard", or "" and it went through.
static func struck(raider: Variant, heavy: bool, up: bool, now: float, past := -1) -> String:
	if past < 0:
		past = Arms.HALO if heavy else 0
	var halo: bool = Data.ENEMIES[raider.sub].shield and not past & Arms.HALO and not Arms.shorn(raider, now)
	if heavy:
		if halo:
			return "halo"
		if not reel(raider, false, now) and raider.state == "guard":
			raider.state = "open"
			raider.t = 0.0
			raider.owes = false
		return ""
	if halo:
		return "halo"
	if past & Arms.GUARD:
		if raider.state == "guard":
			raider.state = "open"
			raider.t = 0.0
			raider.owes = false
	elif up:
		if raider.state == "guard":
			raider.owes = true
		return "guard"
	if raider.heart <= 0.0 or not guards(raider.sub) or not raider.state in ["walk", "wind", "aside"]:
		return ""
	raider.row = (raider.row if now - raider.row_t < ROW_GAP else 0) + 1
	raider.row_t = now
	if raider.row >= Data.FIGHT.guard and raider.state == "walk":
		raider.state = "guard"
		raider.t = 0.0
		raider.row = 0
		raider.owes = false
	return ""


## turned: whose guard was up, as they saw it. with: the number of the weapon. blow: 0 1 2 quick, 3 heavy, 4 what only
## that weapon can. Without them it is the sword.
func player_attack(
		p: Sim.P,
		heavy: bool,
		yaw: float,
		hits: Array,
		turned: Variant = null,
		with: Variant = 1,
		blow: Variant = -1
) -> void:
	if p.vehicle or sim.seats.in_belly(p) or (p.cd > 0.0 and not sim.trust):
		return
	sim.parts.arms.strike(p, heavy, yaw, hits, turned, with, blow)
	sim.parts.angels.struck(p, hits)


## A raider whom a blow can reach. All of them are aimed by x and z alone, so nobody but the ground touches one whom an
## eagle has seized.
static func on_foot(entity: Sim.Ent) -> bool:
	return entity.kind == "enemy" and entity.state != "seized"


func hurt_enemy(raider: Sim.Ent, amount: float, peer := 0) -> void:
	if sim.time < sim.parts.arms.sick.get(raider.id, 0.0):
		amount *= Data.ARMS.sick
	if Data.CAPTAINS.has(raider.sub):
		amount = sim.parts.captains.hurt(raider, amount, peer)
	raider.hp -= amount
	raider.hit = true
	sim.fx_others("hit", sim.terrain.at(raider.pos) + Vector3.UP * 1.2, raider.id, peer)
	if raider.hp <= 0.0:
		sim.ents.erase(raider.id)
		if raider.sub == "works":
			sim.parts.diggings.broke(raider, peer)
			return
		sim.fx("death", sim.terrain.at(raider.pos), [raider.id, raider.sub, raider.yaw])
		if Raids.thing(raider):
			return # nobody has fallen
		sim.stats.kills = sim.stats.get("kills", 0) + 1
		var bounty = Data.BOUNTY + sim.level * sim.level * Data.BOUNTY_RANK
		sim.credits += bounty * Data.ENEMIES[raider.sub].cost * raider.pay
		if peer:
			sim.ach("first_kill", peer)
			if raider.sub == "champion":
				sim.ach("champion")
		sim.happen("felled", sim.players[peer].name if sim.players.has(peer) else "", [raider.sub])
		sim.parts.strongholds.fell(raider)


## No serpent dies. At the end of its health one of the grass leaves its skin and flees, one that carries dives and
## comes again.
func hurt_worm(serpent: Sim.Ent, amount: float, by := "") -> void:
	if serpent.state == "roam" or serpent.hp <= 0.0:
		return
	if not Brood.ours(serpent.sub):
		sim.parts.jonah.hurt(serpent, amount)
	serpent.hp -= amount
	serpent.hit = true
	if by != "":
		serpent.by = by
	if serpent.hp > 0.0:
		return
	var rider: Sim.P = sim.players.get(serpent.driver)
	if rider:
		sim.vehicles.dismount(rider)
	serpent.hp = 0.0
	serpent.state = "leave"
	serpent.t = 0.0
	if Brood.ours(serpent.sub):
		sim.parts.brood.dived(serpent)
	elif serpent.sub != "young":
		var scales := int(Data.SCALES * maxf(1.0, sim.level / Data.SCALES_RANK))
		var got := [sim.economy.deposit("tooth", scales), sim.economy.deposit("bile", scales * Data.BILE_EACH)]
		var fang := sim.economy.deposit("fang", 1)
		var over: int = scales * (1 + Data.BILE_EACH) + 1 - got[0] - got[1] - fang
		sim.toast(
				"The serpent sheds its skin and flees: %d scales, %d gall" % got
				+ (", and a tooth" if fang else "")
				+ (". No room for %d" % over if over else ""),
				"good",
				0,
				serpent.pos
		)
		sim.fx("worm_death", sim.terrain.at(serpent.pos))
		sim.parts.brood.shed(serpent)
		sim.happen("worm_slain", serpent.by)
