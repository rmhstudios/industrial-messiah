class_name SimCrawlers
extends RefCounted
## The giants, factories on tracks: how they crawl, dig, refine and unload.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## Factories on tracks, see Data.GIANTS. Too big for roads and pads: an airlifter carries them between field and shack,
## where they unload straight into the stores. An old worm always comes for them in the end. There is one airlifter, so
## with two of them out somebody waits.
func giant(sub: String) -> Sim.Ent:
	for entity: Sim.Ent in sim.ents.values():
		if entity.sub == sub and entity.kind == "harvester":
			return entity
	return null


func leviathan() -> Sim.Ent:
	return giant("leviathan")


## The rock a harvester reaches soonest, turning included.
func shore(harvester: Sim.Ent) -> Vector2:
	var best := sim.home()
	var least := INF
	for radius in range(12, 204, 12):
		for i in 16:
			var way := Vector2.from_angle(i * TAU / 16.0)
			var spot := harvester.pos + way * radius
			var far := radius + absf(angle_difference(harvester.yaw, atan2(-way.x, -way.y))) * 8.0
			if far < least and sim.terrain.is_rock(spot.x, spot.y):
				least = far
				best = spot + way * 8.0
		if least < radius:
			break
	return best


func giants() -> Array:
	return sim.ents.values().filter(func(entity): return Data.GIANTS.has(entity.sub))


static func sub_name(entity: Sim.Ent) -> String:
	return entity.sub


## The worm that is on its way to it.
func hunter(crawler: Sim.Ent) -> Sim.Ent:
	for other: Sim.Ent in sim.ents.values():
		if other.kind == "worm" and other.tid == crawler.id and other.state == "approach":
			return other
	return null


## How far somebody is from the side of a vehicle.
static func gap(kind: String, sub: String, at: Vector2, yaw: float, point: Vector2) -> float:
	if kind == "airlifter":
		return at.distance_to(point) - Data.AIRLIFTER_GIRTH
	if not Data.GIANTS.has(sub):
		return at.distance_to(point) - Data.VEHICLE_GIRTH
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var half_: Vector2 = Data.GIANTS[sub].half
	return (
			point.distance_to(at + ahead * clampf((point - at).dot(ahead), 8.0 - half_.y, half_.y - 10.0)) - half_.x
			+ 1.0
	)


## A mauled one crawls.
static func pace(sub: String, health: float) -> float:
	return Data.GIANTS[sub].speed * lerpf(Data.MAULED_PACE, 1.0, clampf(health * Data.MAULED_FROM, 0.0, 1.0))


func no_place(crawler: Sim.Ent) -> String:
	var half_: Vector2 = Data.GIANTS[crawler.sub].half
	return "The %s needs %d by %d m of flat rock near home" % [crawler.sub, half_.y * 2, half_.x * 2]


## A little into the field from the nearest rich cell, so that it does not come down on the rocks beside it. Not where
## the other one works.
func field(crawler: Sim.Ent) -> Vector2:
	var avoid := []
	for other: Sim.Ent in giants():
		if other != crawler:
			avoid.append(other.to if other.lift > 0.0 else other.pos)
	var cell: int = sim.parts.orders.seek(crawler, avoid)
	if cell < 0:
		return Vector2.INF
	var middle := SpiceField.center(cell)
	middle += (Data.erg_center(sim.spice.erg_at(middle)) - middle).limit_length(Data.FIELD_INWARD)
	for i in 60:
		var spot := middle + Vector2.from_angle(i * 2.4) * sqrt(i) * 9.0
		if (
				not sim.terrain.is_rock(spot.x, spot.y)
				and sim.air.fits(spot, across(spot), Data.GIANTS[crawler.sub], false, crawler)
		):
			return spot
	return Vector2.INF


## It comes down with its side to the shack, so that it lies along the rim.
func across(spot: Vector2) -> float:
	return (spot - sim.home()).angle()


func tick(crawler: Sim.Ent, dt: float) -> void:
	var def: Dictionary = Data.GIANTS[crawler.sub]
	crawler.cd = maxf(0.0, crawler.cd - dt)
	crawler.t = maxf(0.0, crawler.t - dt)
	crawler.said = maxf(0.0, crawler.said - dt)
	if crawler.lift > 0.0 and sim.air.flown(crawler) or crawler.lift <= 0.0 and sim.parts.dev.still:
		return
	if crawler.lift > 0.0:
		# somebody built there in the meantime: another place, or it waits in the air
		if crawler.lift < Data.LIFT_LOW and crawler.cd <= 0.0:
			crawler.cd = 2.0
			if not sim.parts.orders.may(crawler, crawler.to): # its goal was closed while it hung in the air
				var other := field(crawler)
				if not other.is_finite():
					other = sim.air.yard(def, Vector2.INF, crawler)
				if other.is_finite():
					crawler.from = crawler.pos
					crawler.to = other
					crawler.lift = Data.LIFT_BEGIN
					crawler.span = Data.LIFT_TIME + crawler.pos.distance_to(other) / Data.AIRLIFTER.fly
					return
			var rocky := sim.terrain.is_rock(crawler.to.x, crawler.to.y)
			if not sim.air.fits(crawler.to, across(crawler.to), def, rocky, crawler):
				var to := sim.air.yard(def, Vector2.INF, crawler) if rocky else field(crawler)
				if to.is_finite():
					crawler.from = crawler.pos
					crawler.to = to
					crawler.lift = Data.LIFT_BEGIN
					crawler.span = Data.LIFT_TIME + crawler.pos.distance_to(to) / Data.AIRLIFTER.fly
				else:
					crawler.cd = 0.0
					crawler.lift += dt / crawler.span
					if crawler.said <= 0.0:
						crawler.said = Data.GIANT_SAID_EVERY
						sim.toast(no_place(crawler), "bad", 0, crawler.pos)
		crawler.lift = maxf(0.0, crawler.lift - dt / crawler.span)
		var share := 1.0 - crawler.lift
		crawler.pos = crawler.from.lerp(crawler.to, smoothstep(0.14, 0.9, share))
		var way := crawler.to - crawler.from
		if share >= 0.6:
			way = (crawler.to - sim.home()).orthogonal()
			way *= signf(way.dot(Vector2(-sin(crawler.yaw), -cos(crawler.yaw))) + 0.001)
		crawler.yaw = rotate_toward(crawler.yaw, atan2(-way.x, -way.y), dt * Data.GIANT_TURN)
		if crawler.lift <= 0.0:
			crawler.state = "unload" if sim.terrain.is_rock(crawler.pos.x, crawler.pos.y) else "go"
			crawler.wroth = false
			crawler.target = crawler.to
			crawler.quiet = sim.rng.randf_range(def.old[0], def.old[1])
			sim.fx("landed", sim.terrain.at(crawler.pos), crawler.id)
		return
	if crawler.chain:
		crawler.dig = false # the cherub still lifts it out
	if (crawler.chain or sim.harvest.stalled(crawler)) and crawler.call <= 0.0:
		crawler.dig = false
		return
	if sim.mod("harvesters") <= 0.0 and crawler.call <= 0.0 and hunter(crawler) == null:
		return # the cherub that was called still comes
	var rock := sim.terrain.is_rock(crawler.pos.x, crawler.pos.y)
	var full: bool = crawler.hopper >= def.cap * Data.HOPPER_ENOUGH or def.home and crawler.hp < crawler.maxhp * 0.5
	var top := pace(crawler.sub, crawler.hp / crawler.maxhp)
	if crawler.queue > 0.0 and rock and sim.terrain.is_rock(crawler.to.x, crawler.to.y):
		crawler.queue = 0.0 # it came home by itself
	if not sim.parts.orders.may(crawler, crawler.to):
		crawler.call = 0.0
		crawler.queue = 0.0
		crawler.to = crawler.pos if sim.parts.orders.may(crawler, crawler.pos) else sim.home()
		if crawler.state != "unload":
			crawler.state = "seek"
			crawler.cd = 0.0 # nobody fetches it for a field it may not work on
	if crawler.queue > 0.0:
		sim.air.next_lift()
	if crawler.call > 0.0:
		crawler.call -= dt
		if crawler.call <= 0.0:
			crawler.call = 0.0
			crawler.lift = 1.0
			crawler.dig = false
			crawler.from = crawler.pos
			crawler.span = Data.LIFT_TIME + crawler.pos.distance_to(crawler.to) / Data.AIRLIFTER.fly
			var serpent := hunter(crawler)
			if serpent and serpent.pos.distance_to(crawler.pos) < Data.CLOSE_CALL:
				sim.ach("close_call", crawler.driver)
	elif crawler.auto:
		var serpent := hunter(crawler)
		var flee: bool = (
				serpent != null and serpent.pos.distance_to(crawler.pos) < def.see
				or not rock and sim.parts.wrath.near(crawler)
		)
		if flee and crawler.said <= 0.0 and crawler.queue <= 0.0:
			sim.air.summon(crawler, sim.air.yard(def))
		if flee and crawler.queue > 0.0 and not rock:
			crawler.state = "home" # nobody comes yet: stop digging, and drive if it can
		if crawler.state in ["go", "dig"] and not sim.parts.orders.may(crawler, crawler.target):
			crawler.state = "seek"
			crawler.cd = 0.0
		match crawler.state:
			"seek", "idle":
				crawler.dig = false
				if full:
					crawler.state = "home"
				elif crawler.cd <= 0.0 and crawler.queue <= 0.0:
					crawler.cd = Data.GIANT_SEEK_WAIT
					var to := field(crawler)
					if not to.is_finite():
						var back: bool = (crawler.hopper > 0.0 or sim.parts.orders.binds(crawler)) and not rock
						crawler.state = "home" if back else "idle"
					elif rock or to.distance_to(crawler.pos) > Data.GIANT_LIFT_FROM:
						sim.air.summon(crawler, to)
					else:
						crawler.target = to
						crawler.state = "go"
			"go":
				crawler.dig = sim.spice.amount_at(crawler.pos) > 0.0 and sim.parts.orders.may(crawler, crawler.pos)
				if sim.harvest.drive(crawler, crawler.target, top * Data.GIANT_CREEP, dt):
					crawler.state = "dig"
					crawler.t = 1.0
			"dig":
				crawler.dig = true
				if crawler.t <= 0.0:
					crawler.state = "seek"
			"home":
				crawler.dig = false
				if rock and crawler.pos.distance_to(sim.home()) < def.yard:
					crawler.state = "unload"
				elif def.home and crawler.queue > 0.0: # the airlifter is taken: it sets out on its own tracks
					if crawler.cd <= 0.0:
						crawler.cd = Data.GIANT_HOME_WAIT
						crawler.target = sim.air.yard(def, crawler.pos, crawler)
					if crawler.target.is_finite():
						sim.harvest.drive(crawler, crawler.target, top, dt)
			"unload":
				crawler.dig = false
				if crawler.hopper <= 0.5 and crawler.hp >= crawler.maxhp * Data.GIANT_HEALED:
					crawler.state = "seek"
		if full and crawler.state in ["go", "dig"]:
			crawler.state = "home"
		if crawler.state == "home" and not rock and crawler.said <= 0.0 and crawler.queue <= 0.0:
			sim.air.summon(crawler, sim.air.yard(def))
	if crawler.dig and crawler.hopper < def.cap:
		var per: float = float(Data.RECIPES.refined.input.raw_spice) if def.refines else 1.0
		var taken := sim.market.extract(
				crawler.pos,
				minf(
						def.rate
						* Data.psalm(sim.psalms, "harvest")
						* sim.mod("digging")
						* sim.mod("harvesters")
						* dt
						* sim.spice.fat_at(crawler.pos),
						(def.cap - crawler.hopper) * per
				),
				def.radius
		)
		crawler.hopper += taken / per
		if taken > 0.0:
			crawler.t = Data.DIG_SHOWN
			crawler.quiet -= dt * sim.mod("serpent_ears") * sim.measure("serpents")
			if not crawler.wroth:
				sim.parts.wrath.dug(crawler)
		if (
				crawler.quiet <= 0.0
				and not sim.parts.brood.keeps_off(crawler.pos)
				and not sim.parts.brood.ridden_near(crawler.pos, Data.BROOD.old)
		):
			crawler.quiet = sim.rng.randf_range(def.old[0], def.old[1])
			sim.serpents.spawn_worm(crawler.pos, false, false, "old", crawler.sub)
	if rock and sim.fac.home() and crawler.pos.distance_to(sim.home()) < def.yard + 10.0:
		var item := "refined" if def.refines else "raw_spice"
		crawler.hp = minf(crawler.maxhp, crawler.hp + def.mend * dt)
		var all := minf(crawler.hopper, def.unload * dt)
		var taken := clampf(all, 0.0, maxf(0.0, floorf(sim._cap) - sim.storage.get(item, 0) - crawler.dist))
		if sim.fac.count.get("mast", 0) > 0 or sim.fac.extra.mast:
			bulk(crawler, all - taken, def.bulk)
		crawler.hopper -= taken
		crawler.dist += taken
		var whole := int(crawler.dist)
		crawler.dist -= whole
		sim.parts.ledger.got(item, sim.economy.deposit(item, whole))
		if def.refines:
			sim.parts.ledger.got("residue", sim.economy.deposit("residue", whole))
		if crawler.hopper < 0.01:
			crawler.wroth = false


## Full stores do not stop a giant: the airlifter takes the rest off-planet at a fixed price, which the market does not
## feel.
func bulk(crawler: Sim.Ent, amount: float, rate: float) -> void:
	crawler.hopper -= amount
	var gain := amount * rate * sim.cost_mul() * sim.mod("price")
	sim.credits += gain
	sim.stats.earned = sim.stats.get("earned", 0.0) + gain
	crawler.bulk += gain
	if crawler.hopper < 0.5 and crawler.bulk >= 1.0:
		sim.toast("Stores full: %s sold the rest for %s" % [crawler.sub, Data.fmt(crawler.bulk)], "good")
		crawler.bulk = 0.0
