class_name SimSerpents
extends RefCounted
## What serpents hear, and when and where one comes: noise, threat, the horn and the baskets.

const QUIET := [Cords.HANG, Sim.SWIMS, Sim.CLIMBS] ## who does that is not heard by serpents

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## What serpents hear: the works and whoever is out there, or `lure`: what only those hear that a lure has called. Never
## both, see _worm.
func noises(lure := false) -> Array:
	var heard := []
	var more := []
	for part: Part in sim.having(&"noises"):
		more.append_array(part.noises().filter(func(noise): return (noise.size() > 3) == lure))
	if lure:
		return more
	for entity: Sim.Ent in sim.ents.values():
		if entity.kind == "wreck" and entity.hopper and not sim.terrain.is_rock(entity.pos.x, entity.pos.y):
			var tug: Sim.Ent = sim.ents.get(int(entity.hopper))
			if tug and tug.driver and tug.chain == 0:
				heard.append([entity.pos, Data.TOW.noise, tug.id])
	for entity: Sim.Ent in sim.ents.values():
		if (
				entity.kind == "harvester"
				and entity.sub not in Data.LENT
				and entity.lift <= 0.0
				and not sim.terrain.is_rock(entity.pos.x, entity.pos.y)
				and entity.chain == 0
				and (entity.dig or entity.driver or entity.auto)
		):
			var din
			if entity.sub == "":
				din = Data.NOISE_HARVESTER_DIG if entity.dig else Data.NOISE_HARVESTER
			else:
				din = Data.GIANTS[entity.sub].noise if entity.dig else Data.NOISE_GIANT
			heard.append([entity.pos, din, entity.id])
	for building: Factory.B in sim.fac.of("thumper"):
		if building.timer > 0.0 and not sim.terrain.is_rock(building.center().x, building.center().y):
			heard.append([building.center(), Data.NOISE_THUMPER, 0]) # one may stand on rock against locusts
	for building: Factory.B in sim.fac.of("derrick"):
		if building.active:
			heard.append([building.center(), Data.NOISE_DERRICK, 0])
	for building: Factory.B in sim.fac.of("worm_pen"):
		heard.append([building.center(), Data.NOISE_PEN, 0])
	for player: Sim.P in sim.players.values():
		if (
				player.dead <= 0.0
				and sim.afoot(player)
				and not sim.parts.dev.unseen.has(player.peer)
				and not sim.terrain.is_rock(player.pos.x, player.pos.z)
				and player.pos.y < sim.terrain.height(player.pos.x, player.pos.z) + Data.HEARD_LOW
				and not player.anim & 31 in QUIET
		):
			var loudness := (
					(0.0 if player.sneak or not player.moving else (Data.NOISE_RUN if player.run else Data.NOISE_WALK))
					+ (Data.NOISE_HALO if player.shield else 0.0)
			)
			if loudness > 0.0:
				heard.append([player.p2(), loudness, 0])
	heard.append_array(more)
	heard = heard.filter(func(noise): return not sim.parts.brood.keeps_off(noise[0])) if sim.parts.brood.kept else heard
	return sim.parts.wonders.hidden(heard) # where the crooked one has swum round


## The same, as loud as serpents here take it: a horn is a horn, the rest is more or less. In a world without serpents
## they heed nothing else.
func heeded(sounds: Array) -> Array:
	var factor := sim.measure("serpents")
	if factor == 1.0:
		return sounds
	var scaled := func(noise):
		return noise if thumping(noise[0]) else [noise[0], noise[1] * factor] + noise.slice(2)
	return sounds.map(scaled).filter(func(noise): return noise[1] > 0.0)


func pick_noise(sounds: Array) -> Array:
	var sum := 0.0
	for noise in sounds:
		sum += noise[1]
	var x := sim.rng.randf() * sum
	for noise in sounds:
		x -= noise[1]
		if x <= 0.0:
			return noise
	return sounds.back() if sounds.size() > 0 else []


## A called worm (a thumper) comes in over the side with the least rock in its way.
## `home`: peer whose lure calls it, or 0. It stays so for its whole life: it hears nothing but lures, never comes up
## under anybody, and only they are warned, as if by their own steps.
func spawn_worm(at: Vector2, rogue := false, called := false, sub := "", prey := "leviathan", lurer := 0) -> Sim.Ent:
	var angle := sim.rng.randf() * TAU
	if called:
		angle = open_side(at, angle)
	var far: float = Data.OLD_WORM.from if sub == "old" else Data.SERPENT_FROM
	var from := at + Vector2(cos(angle), sin(angle)) * far
	for i in 12:
		if absf(from.x) < 930.0 and absf(from.y) < 930.0 and not sim.terrain.is_rock(from.x, from.y):
			break
		angle += 0.6
		from = at + Vector2(cos(angle), sin(angle)) * far
	var serpent := sim.spawn("worm", from, sub)
	serpent.home = lurer
	serpent.rogue = rogue
	serpent.target = at
	serpent.state = "approach"
	serpent.maxhp = worm_hp(sub)
	serpent.hp = serpent.maxhp
	serpent.yaw = atan2(-(at.x - from.x), -(at.y - from.y))
	sim.fx("wormsign", sim.terrain.at(from), serpent.id)
	if lurer:
		sim.warn("serpent", [], lurer, at)
		return serpent
	if rogue:
		sim.warn("serpent_rogue", [], 0, at)
	elif called:
		sim.warn("serpent_called", [], 0, at)
	elif sub != "":
		sim.warn("serpent_old", [prey], 0, at)
	else:
		sim.warn("serpent", [], 0, at)
	return serpent


func worm_hp(sub := "") -> float:
	return (
			Data.WORM_HP
			* (1.0 + sim.level * Data.SERPENT_RANK_HP)
			* lerpf(1.0, float(sim.crew_def().raid), Data.SERPENT_CREW_HP)
			* (Data.OLD_WORM.hp if sub == "old" else 1.0)
	)


func open_side(at: Vector2, angle: float) -> float:
	var best := angle
	var least := 999
	for i in 16:
		var turned := angle + i * TAU / 16.0
		var rocky := 0
		for step_ in 40:
			var spot := at + Vector2.from_angle(turned) * (step_ + 1) * 8.25
			if sim.terrain.is_rock(spot.x, spot.y) or absf(spot.x) > 930.0 or absf(spot.y) > 930.0:
				rocky += 1
		if rocky < least:
			least = rocky
			best = turned
	return best


func thumping(at: Vector2) -> bool:
	for building: Factory.B in sim.fac.of("thumper"):
		if building.timer > 0.0 and building.center().distance_to(at) < Data.HORN_REACH:
			return true
	return false


## Those that a lure called take no place among these, nor those that only pass.
func count() -> int:
	var wild := func(e):
		return (
				e.kind == "worm"
				and e.home == 0
				and e.sub not in Data.LENT
				and not Brood.ours(e.sub)
				and e.hp > 0.0
				and e.state != "roam"
		)
	return sim.ents.values().filter(wild).size()


## In deep sand somebody is always listening. Each stake gets one worm at a time.
func drum(building: Factory.B) -> void:
	if sim.terrain.deep_at(building.center()) < 0 or sim.parts.brood.keeps_off(building.center()):
		return
	building.data.call = building.data.get("call", 0) + 1
	@warning_ignore("integer_division")
	if building.data.call < Data.DRUM_CALL or count() >= 2 + sim.level / 6:
		return
	building.data.call = -50
	sim.stats.called = sim.stats.get("called", 0) + 1
	spawn_worm(building.center())


## Horns that sound and pits that starve. On the day of rest and in the flood both wait where they are.
func beasts() -> void:
	for building: Factory.B in sim.fac.of("thumper").duplicate():
		if building.timer > 0.0:
			building.timer = maxf(0.0, building.timer - 1.0)
			drum(building)
	for building: Factory.B in sim.fac.of("worm_pen").duplicate():
		if building.idle > Data.PEN.out:
			sim.toast("A starving serpent broke out of its basket", "worm", 0, building.center())
			sim.construction.destroy(building)
		elif building.idle > Data.PEN.warn and building.idle <= Data.PEN.warn + 1.0:
			sim.toast(
					"A serpent basket has no feed. It breaks out in %d min"
					% roundi((Data.PEN.out - Data.PEN.warn) / 60.0),
					"worm",
					0,
					building.center()
			)


func second() -> void:
	# worms
	var sounds := heeded(noises())
	var loud := 0.0
	var wheels := 0.0
	for noise in sounds:
		if sim.ents.has(noise[2]):
			wheels += noise[1]
		else:
			loud += noise[1]
	loud += minf(wheels, Data.FLEET_NOISE) # what is louder than a harvester calls something else, see _giant
	sim.worm_cd -= 1.0
	@warning_ignore("integer_division")
	if count() < 1 + sim.level / 6:
		var stirred: float = (
				minf(loud, Data.THREAT_LOUDEST)
				* Data.THREAT_GAIN
				* sim.mod("serpent_ears")
				* sim.mod("serpents")
				* sim.parts.fertile.stir(sounds)
		)
		sim.threat += stirred
	sim.threat = maxf(0.0, sim.threat - (Data.THREAT_EASE if loud < Data.THREAT_QUIET and not sim.resting() else 0.0))
	if sim.threat >= 100.0 and sim.worm_cd <= 0.0 and sounds.size() > 0 and sim.mod("serpents") > 0.0:
		sim.threat = 0.0
		sim.worm_cd = Data.SERPENT_REST
		var at: Vector2 = pick_noise(sounds)[0]
		spawn_worm(at, false, thumping(at))
	sim.threat = minf(sim.threat, 100.0)
	if sim.level >= Data.ROGUE.rank:
		sim.rogue_t -= sim.mod("serpents") * sim.measure("serpents")
		if sim.rogue_t <= 0.0:
			sim.rogue_t = sim.rng.randf_range(Data.ROGUE.every.x, Data.ROGUE.every.y)
			var building := sim.worms.rogue_target(Sim.Ent.new())
			if building:
				spawn_worm(building.center(), true)


func thump_request(player: Sim.P, args: Array) -> void:
	var building: Factory.B = sim.fac.all.get(args[0])
	if building and building.kind == "thumper":
		building.timer = Data.DRUM_TIME
		building.data.call = 0
		building.hp = building.maxhp
		sim.happen("horn", player.name)
		sim.parts.brood.horn(player, building.center())
