class_name SimAirlift
extends RefCounted
## The cherub that carries the giants: calling it, flying it and setting down.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## The one the airlifter carries or is on its way to.
func lifted() -> Sim.Ent:
	for crawler: Sim.Ent in sim.crawlers.giants():
		if crawler.call > 0.0 or crawler.lift > 0.0:
			return crawler
	return null


## From sand to the shack, from rock to the nearest good field. If the airlifter is taken, it waits its turn.
func summon(crawler: Sim.Ent, to := Vector2.INF) -> void:
	if crawler.call > 0.0 or crawler.lift > 0.0:
		return
	if not to.is_finite():
		if not sim.terrain.is_rock(crawler.pos.x, crawler.pos.y):
			to = yard(Data.GIANTS[crawler.sub])
		else:
			to = sim.crawlers.field(crawler)
	if not to.is_finite():
		if crawler.said <= 0.0:
			crawler.said = Data.GIANT_SAID_EVERY
			var why: String
			if sim.terrain.is_rock(crawler.pos.x, crawler.pos.y):
				why = sim.parts.orders.why(crawler)
			else:
				why = sim.crawlers.no_place(crawler)
			sim.toast(why, "bad", 0, crawler.pos)
		return
	var other := lifted()
	crawler.to = to
	var by := pilot()
	if by:
		if crawler.queue <= 0.0:
			crawler.queue = sim.time + 1.0
			sim.toast("The %s waits: %s is flying the cherub" % [crawler.sub, by.name], "bad", 0, crawler.pos)
	if by:
		return
	if other:
		if crawler.queue <= 0.0:
			crawler.queue = sim.time + 1.0
			sim.toast("Cherub busy with the %s. The %s is next" % [other.sub, crawler.sub], "bad", 0, crawler.pos)
	if other:
		return
	crawler.queue = 0.0
	crawler.call = Data.AIRLIFTER.near if sim.fac.lit("dock") else Data.AIRLIFTER.wait
	sim.toast("Cherub at the %s in %d s" % [crawler.sub, crawler.call], "good")
	sim.fx("carryall", sim.terrain.at(crawler.pos), crawler.id)


## The airlifter is free again: first whoever has a worm after it, then whoever has waited longest.
func next_lift() -> void:
	if lifted() or pilot():
		return
	var best: Sim.Ent = null
	for crawler: Sim.Ent in sim.crawlers.giants():
		if (
				crawler.queue > 0.0
				and (
						best == null
						or [sim.crawlers.hunter(crawler) == null, crawler.queue]
						< [sim.crawlers.hunter(best) == null, best.queue]
				)
		):
			best = crawler
	if best:
		best.queue = 0.0
		summon(best, Vector2.INF if sim.crawlers.hunter(best) else best.to)


## Flat rock around the shack, long enough for the hull and clear of everything built. INF if there is none. `near`:
## rather on that side.
func yard(def: Dictionary, near := Vector2.INF, skip: Sim.Ent = null) -> Vector2:
	var cottage := sim.home()
	var first := (near - cottage).angle() if near.is_finite() else 0.0
	for radius in range(Data.YARD_NEAR, int(def.yard) - 8, 9):
		for i in 28:
			@warning_ignore("integer_division") var angle := first + (i + 1) / 2 * (1 if i % 2 else -1) * TAU / 28.0
			var middle := cottage + Vector2.from_angle(angle) * radius
			if fits(middle, angle, def, true, skip):
				return middle
	return Vector2.INF


## Whether the hull fits there, lying across the direction a.
func fits(middle: Vector2, angle: float, def: Dictionary, rock := true, skip: Sim.Ent = null) -> bool:
	var y := sim.terrain.height(middle.x, middle.y)
	var wide := int(def.half.x)
	var long := int(def.half.y)
	for other: Sim.Ent in sim.crawlers.giants():
		if other == skip:
			continue
		var to := (other.to if other.lift > 0.0 else other.pos) - middle
		var ahead := Vector2(-sin(other.yaw), -cos(other.yaw))
		var hull: Vector2 = Data.GIANTS[other.sub].half
		if (
				to.length() < Data.YARD_CLEAR
				or Vector2(absf(to.cross(ahead)) - hull.x, absf(to.dot(ahead)) - hull.y).max(Vector2.ZERO).length()
				< def.half.x + Data.YARD_ROOM
		):
			return false # a Behemoth is 77 m long: from its middle alone the airlifter would stand over its nose
	var up := crane()
	if (
			up
			and rock
			and up != skip
			and up.state != "away"
			and up.driver == 0
			and up.pos.distance_to(middle) < def.half.x + Data.YARD_APART
	):
		return false
	if rock:
		for x in [0, -wide + 1, wide - 1]:
			@warning_ignore("integer_division")
			for z in [0, -long, long, -long / 2, long / 2]:
				var spot := middle + Vector2(x, z).rotated(angle)
				if (
						not sim.terrain.is_rock(spot.x, spot.y)
						or absf(sim.terrain.height(spot.x, spot.y) - y) > Data.YARD_LEVEL
				):
					return false
	var i := ceili(wide / 1.4)
	var j := ceili(long / 1.4) # at 1.4 m a step no tile slips through
	for x in range(-i, i + 1):
		for z in range(-j, j + 1):
			var spot := middle + Vector2(x, z).rotated(angle) * 1.4
			var tile := Vector2i(floori(spot.x * 0.5), floori(spot.y * 0.5))
			if (
					sim.fac.at(tile)
					or sim.fac.piece(tile, 0)
					or sim.fac.piece(tile, 1)
					or sim.fac.piece(tile, 2)
					or sim.fac.piece(tile, 3)
					or sim.fac.kept(spot)
			):
				return false
	return true


## The airlifter itself. It stands on its arms near the shack and anybody may fly it, see Data.AIRLIFTER. While nobody
## does it comes when called, and then this one is "away". What it carries: hopper is the id of the giant, whose lift
## stays at one half.
## How high the airlifter or liftwing holds a crawler: q runs from 1 to 0 on the way.
static func rise(sub: String, share: float) -> float:
	if share <= 0.0 or share > 1.0:
		return 0.0
	if Data.GIANTS.has(sub):
		return minf(smoothstep(0.0, 0.26, share), 1.0 - smoothstep(0.74, 1.0, share)) * Data.GIANT_LIFT_HIGH
	return minf(smoothstep(0.05, 0.30, share), 1.0 - smoothstep(0.66, 0.86, share)) * Data.HARVESTER_LIFT_HIGH


func crane() -> Sim.Ent:
	for entity: Sim.Ent in sim.ents.values():
		if entity.kind == "airlifter":
			return entity
	return null


func pilot() -> Sim.P:
	var airlifter := crane()
	return sim.players.get(airlifter.driver) if airlifter else null


func flown(crawler: Sim.Ent) -> bool:
	var airlifter := crane()
	return airlifter != null and int(airlifter.hopper) == crawler.id and airlifter.driver != 0


## Beside the airfield if there is room, else on the closest flat rock round the shack.
func perch(airlifter: Sim.Ent) -> Vector2:
	var field := sim.fac.station("airfield", airlifter.pos)
	if field and field.type == "airfield":
		for radius: int in [46, 52, 40, 32]:
			for i in 16:
				var angle := i * TAU / 16.0
				var middle := field.center() + Vector2.from_angle(angle) * radius
				if fits(middle, sim.crawlers.across(middle), Data.AIRLIFTER, true, airlifter):
					return middle
	var spot := yard(Data.AIRLIFTER, airlifter.pos, airlifter)
	return spot if spot.is_finite() else sim.home() + Vector2(0, 40)


func hook(player: Sim.P, crawler: Sim.Ent) -> void:
	var airlifter: Sim.Ent = sim.ents.get(player.vehicle)
	if (
			airlifter == null
			or airlifter.kind != "airlifter"
			or airlifter.hopper
			or crawler == null
			or not Data.GIANTS.has(crawler.sub)
			or crawler.lift > 0.0
	):
		return
	if (
			crawler.pos.distance_to(airlifter.pos) > Data.AIRLIFTER.reach + (Data.HOOK_SLACK if sim.trust else 0.0)
			or airlifter.y - sim.terrain.height(crawler.pos.x, crawler.pos.y) > Data.HOOK_HIGH
	):
		return
	airlifter.hopper = float(crawler.id)
	airlifter.cd = Data.AIRLIFTER.hook
	crawler.call = 0.0
	crawler.queue = 0.0
	sim.fx("hook", sim.terrain.at(crawler.pos), crawler.id)


func set_down(player: Sim.P) -> void:
	var airlifter: Sim.Ent = sim.ents.get(player.vehicle)
	var crawler: Sim.Ent = sim.ents.get(int(airlifter.hopper)) if airlifter and airlifter.kind == "airlifter" else null
	if crawler == null:
		return
	if crawler.lift <= 0.0:
		airlifter.hopper = 0.0
		return # let go before it held
	var y := sim.terrain.height(airlifter.pos.x, airlifter.pos.y)
	var rock := sim.terrain.is_rock(airlifter.pos.x, airlifter.pos.y)
	var def: Dictionary = Data.GIANTS[crawler.sub]
	if airlifter.y - y > Data.SET_DOWN_HIGH:
		sim.toast("Come down first", "bad", player.peer)
		return
	if not fits(airlifter.pos, -airlifter.yaw, def, rock, crawler):
		sim.toast("Clear %d by %d m of flat rock or grass" % [def.half.y * 2, def.half.x * 2], "bad", player.peer)
		return
	airlifter.hopper = 0.0
	airlifter.y += Data.AIRLIFTER.high - Data.AIRLIFTER.perch
	crawler.pos = airlifter.pos
	crawler.yaw = airlifter.yaw
	crawler.lift = 0.0
	crawler.to = crawler.pos
	crawler.target = crawler.pos
	crawler.state = "unload" if rock else "go"
	crawler.wroth = false
	crawler.quiet = sim.rng.randf_range(def.old[0], def.old[1])
	sim.fx("landed", sim.terrain.at(crawler.pos), crawler.id)
	sim.stats.flown = sim.stats.get("flown", 0) + 1


func tick(airlifter: Sim.Ent, dt: float) -> void:
	var crawler: Sim.Ent = sim.ents.get(int(airlifter.hopper)) if airlifter.hopper else null
	airlifter.cd = maxf(0.0, airlifter.cd - dt)
	var y := sim.terrain.height(airlifter.pos.x, airlifter.pos.y)
	if crawler == null:
		airlifter.hopper = 0.0
	if airlifter.driver:
		airlifter.state = "fly"
		if crawler == null:
			return
		if crawler.lift > 0.0:
			crawler.pos = airlifter.pos
			crawler.yaw = airlifter.yaw
			return
		if crawler.pos.distance_to(airlifter.pos) > Data.HOOK_TEARS:
			airlifter.hopper = 0.0
			return
		if airlifter.cd > 0.0:
			return
		var worm := sim.crawlers.hunter(crawler)
		if worm and worm.pos.distance_to(crawler.pos) < Data.CLOSE_CALL:
			sim.ach("close_call", airlifter.driver)
		crawler.lift = 0.5
		crawler.dig = false
		crawler.from = crawler.pos
		crawler.to = crawler.pos
		return
	if crawler: # the pilot is gone: it finds its own way with what it holds
		airlifter.hopper = 0.0
		if crawler.lift > 0.0:
			var to := yard(Data.GIANTS[crawler.sub], airlifter.pos, crawler)
			crawler.from = airlifter.pos
			crawler.to = to if to.is_finite() else crawler.to
			crawler.lift = Data.LIFT_BEGIN
			crawler.span = Data.LIFT_TIME + airlifter.pos.distance_to(crawler.to) / Data.AIRLIFTER.fly
			sim.toast("The cherub brings the %s home" % crawler.sub)
	var other := lifted()
	if other:
		airlifter.state = "away"
		airlifter.t = Data.AIRLIFTER_AWAY
		airlifter.pos = other.pos
		return
	if airlifter.state == "away":
		airlifter.t -= dt
		if airlifter.t <= 0.0:
			airlifter.pos = perch(airlifter)
			airlifter.y = sim.terrain.height(airlifter.pos.x, airlifter.pos.y)
			airlifter.yaw = -sim.crawlers.across(airlifter.pos)
			airlifter.state = "idle"
		return
	if airlifter.state != "home" and airlifter.y > y + Data.AIRLIFTER_ALOFT:
		airlifter.state = "home"
		airlifter.to = perch(airlifter) # left in the air
	if airlifter.state != "home":
		airlifter.state = "idle"
		airlifter.y = y
		return
	var way := airlifter.to - airlifter.pos
	if way.length() > 1.0:
		airlifter.yaw = rotate_toward(airlifter.yaw, atan2(-way.x, -way.y), dt * 0.5)
	var pace: float = dt * Data.AIRLIFTER.fly * clampf(way.length() / Data.AIRLIFTER_SLOW_FROM, 0.1, 1.0)
	airlifter.pos = airlifter.pos.move_toward(airlifter.to, pace)
	y = sim.terrain.height(airlifter.pos.x, airlifter.pos.y)
	var height: float = y + (Data.AIRLIFTER_HEIGHT if way.length() > Data.AIRLIFTER_SINK_FROM else 0.0)
	airlifter.y = maxf(y, move_toward(airlifter.y, height, dt * Data.AIRLIFTER_CLIMB))
	if way.length() < 0.5 and airlifter.y <= y + 0.1:
		airlifter.state = "idle"
	return
