class_name SimHarvest
extends RefCounted
## The harvesters: where they dig, drive and unload.

var sim: Sim
var _parked: Array = []
var _parked_t := -1.0


func _init(world: Sim) -> void:
	sim = world


## Room there for the whole load, or for half of what it can hold at all. Never on a pad that is switched off.
func takes(building: Factory.B, amount: float) -> bool:
	if sim.fac.rested.has(building.id):
		return false
	var most: float = sim._cap if building.kind == "hub" else float(building.def.cap)
	return (
			most - (sim.storage.get("raw_spice", 0) if building.kind == "hub" else sim.fac.nat.out_of(building.id, 1))
			>= minf(amount, most * 0.5)
	)


## Where it unloads: a pad, or the cottage while no pad has room or none stands. sure: only what takes the load. Null if
## there is nothing.
func haven(harvester: Sim.Ent, sure: bool) -> Factory.B:
	var shut: Dictionary = harvester.trip.shut if harvester.trip else {}
	var own: Factory.B = sim.parts.orders.pad(harvester)
	if own:
		return own if shut.get(own.id, 0.0) <= sim.time and (not sure or takes(own, harvester.hopper)) else null
	var best: Factory.B = null
	var least := 1e18
	var busy := {}
	var room := false
	var cottage := sim.fac.home()
	if cottage and shut.get(cottage.id, 0.0) > sim.time:
		cottage = null
	for other: Sim.Ent in sim.ents.values():
		if other.kind == "harvester" and other != harvester and other.state in ["home", "unload", "wait"]:
			busy[other.pad] = busy.get(other.pad, 0) + 1
	for building: Factory.B in sim.fac.of("pad"):
		if (
				shut.get(building.id, 0.0) > sim.time
				or sim.fac.rested.has(building.id)
				or sure and not takes(building, harvester.hopper)
		):
			continue
		room = room or sim.fac.nat.out_of(building.id, 1) < building.def.cap
		var far: float = (
				building.center().distance_to(harvester.pos)
				+ busy.get(building.id, 0) * Data.HAUL_BUSY
				+ (
						Data.HAUL_FULL if sim.fac.nat.out_of(building.id, 1) > building.def.cap * Data.HAUL_FULL_SHARE
						else 0.0
				)
		)
		if far < least:
			least = far
			best = building
	return cottage if cottage and not room and (takes(cottage, harvester.hopper) or best == null and not sure) else best


func drive(entity: Sim.Ent, to: Vector2, speed: float, dt: float) -> bool:
	return Tracks.drive(sim, entity, to, speed, dt)


## Every vehicle that stands or rolls on the ground, looked up once a tick. Those of a game bump into each other by
## rules of their own, see the part `games`.
func parked() -> Array:
	if _parked_t != sim.time:
		_parked_t = sim.time
		var on_ground := func(e: Sim.Ent) -> bool:
			return (
					(
							e.kind == "harvester" and e.lift <= 0.0
							or e.kind == "wreck"
							or SimVehicles.lands(e) and not sim.vehicles.aloft(e)
					)
					and e.sub not in Data.LENT
					and e.state != "stage"
			)
		_parked = sim.ents.values().filter(on_ground)
	return _parked


## It got as near to where it unloads as it could, and that is not near enough: another place, or it waits and says why.
func shut_out(harvester: Sim.Ent, building: Factory.B) -> void:
	harvester.trip.shut[building.id] = sim.time + Tracks.SHUT
	harvester.pad = 0
	harvester.cd = 0.0
	if haven(harvester, false) == null:
		harvester.state = "wait"
		harvester.cd = Data.HAUL_SHUT_WAIT
		if sim.time - harvester.trip.said > Tracks.SHUT * 2.0:
			harvester.trip.said = sim.time
			sim.toast(
					"No way to the %s: leave a gap of 12 m for the harvester" % building.def.name.to_lower(),
					"bad",
					0,
					building.center()
			)


## Whatever drives stands still in deep water.
func stalled(entity: Sim.Ent) -> bool:
	return sim.fac.water - sim.terrain.height(entity.pos.x, entity.pos.y) > Data.FLOOD.stall


func tick(harvester: Sim.Ent, dt: float) -> void:
	if harvester.state == "stage":
		return # moved by the title screen
	if Data.GIANTS.has(harvester.sub):
		sim.crawlers.tick(harvester, dt)
		return
	harvester.cd = maxf(0.0, harvester.cd - dt)
	if harvester.lift > 0.0:
		harvester.lift = maxf(0.0, harvester.lift - dt / Data.SET_DOWN_TIME)
		return
	if harvester.state == "out": # the gate needs a moment, then it rolls
		if harvester.cd <= 0.0:
			harvester.pos = harvester.pos.move_toward(harvester.to, dt * Data.SET_DOWN_DRIFT)
			if harvester.pos.distance_to(harvester.to) < 0.1:
				harvester.state = "idle"
		return
	if harvester.chain or stalled(harvester):
		harvester.dig = false
		return
	if sim.mod("harvesters") <= 0.0 and harvester.state != "away" and sim.crawlers.hunter(harvester) == null:
		harvester.t = maxf(0.0, harvester.t - dt)
		return # only from a serpent that was on its way before does it still run
	var harvester_row := sim.economy.harv()
	var pad: Factory.B = sim.fac.all.get(harvester.pad)
	var own: Factory.B = sim.parts.orders.pad(harvester)
	if harvester.auto:
		if harvester.state in ["go", "dig"] and not sim.parts.orders.may(harvester, harvester.target):
			harvester.state = "seek"
			harvester.dig = false
			harvester.cd = 0.0
		if own and harvester.pad != own.id and harvester.hopper > 1.0 and harvester.state in ["home", "unload", "wait"]:
			harvester.state = "home"
			harvester.pad = 0
			pad = null
			harvester.cd = 0.0
		var hunts: bool = (
				harvester.state != "away"
				and not sim.terrain.is_rock(harvester.pos.x, harvester.pos.y)
				and (sim.crawlers.hunter(harvester) != null or sim.parts.wrath.near(harvester))
		)
		if hunts:
			harvester.state = "away"
			harvester.dig = false
			harvester.target = sim.crawlers.shore(harvester)
			harvester.cd = Data.FLEE_WAIT # nobody at the wheel who could be brave: it runs for the rock and waits there
		match harvester.state:
			"away":
				if (
						drive(harvester, harvester.target, Data.HARVESTER_ROAD, dt)
						and harvester.cd <= 0.0
						and sim.crawlers.hunter(harvester) == null
						and not sim.parts.wrath.near(harvester)
				):
					harvester.state = "seek"
			"seek", "idle":
				if harvester.hopper >= harvester_row.cap * Data.HOPPER_ENOUGH:
					harvester.state = "home"
				elif harvester.cd <= 0.0:
					var avoid := []
					for other: Sim.Ent in sim.ents.values():
						if other.kind == "harvester" and other != harvester and other.auto:
							avoid.append(other.target)
					if harvester.trip:
						avoid.append_array(harvester.trip.bad)
					var cell: int = sim.parts.orders.seek(harvester, avoid)
					if cell < 0:
						harvester.state = "home" if harvester.hopper > 1.0 else "idle"
						harvester.cd = Data.HAUL_IDLE_WAIT # the hud says why it is idle or waits
					else:
						harvester.target = SpiceField.center(cell)
						harvester.state = "go"
			"go":
				var at := harvester.pos
				harvester.dig = sim.spice.amount_at(at) > 0.0 and sim.parts.orders.may(harvester, at)
				if drive(harvester, harvester.target, Data.HARVESTER_SEEK, dt):
					harvester.state = "dig"
					# something is built round it: it digs right here, or looks elsewhere
					if (
							harvester.trip
							and harvester.trip.part
							and harvester.pos.distance_to(harvester.target) > Data.DIG_BUILT_ROUND
					):
						if harvester.trip.bad.size() > 7:
							harvester.trip.bad.pop_front()
						harvester.trip.bad.append(harvester.target)
						if (
								sim.spice.nat.rich_at(harvester.pos) >= Data.PATCH_SPENT
								and sim.parts.orders.may(harvester, harvester.pos)
						):
							harvester.target = harvester.pos
						else:
							harvester.state = "seek"
							harvester.dig = false
							harvester.cd = 1.0
			"dig":
				harvester.dig = true
				drive(harvester, harvester.target + Vector2(3, 0).rotated(sim.time * 0.4), Data.DIG_CREEP, dt)
				if sim.spice.nat.rich_at(harvester.target) < Data.PATCH_SPENT:
					harvester.state = "seek"
					harvester.dig = false
			"home":
				harvester.dig = false
				# what has room stays the goal, so that it never turns back and forth
				if harvester.cd <= 0.0 and not (pad and takes(pad, harvester.hopper)):
					pad = haven(harvester, false)
					harvester.pad = pad.id if pad else 0
					harvester.cd = Data.PAD_LOOK_WAIT
					if pad == null:
						harvester.state = "wait"
				if pad and pad.kind == "hub" and pad.center().distance_to(harvester.pos) < Data.HUB_UNLOAD_REACH:
					harvester.state = "unload"
					harvester.cd = Data.UNLOAD_HOLD
				elif (
						pad
						and (pad.kind == "hub" or not Tracks.queues(sim, harvester, pad))
						and drive(harvester, pad.center(), Data.HARVESTER_HOME, dt)
				):
					if Tracks.by_home(harvester, pad.center()) if pad.kind == "hub" else Tracks.docks(harvester, pad):
						harvester.state = "unload"
						harvester.cd = Data.UNLOAD_HOLD
					else:
						shut_out(harvester, pad)
			"unload", "wait":
				if harvester.hopper <= 1.0:
					harvester.state = "seek"
					harvester.pad = 0
					harvester.cd = 0.0
					if harvester.hopper > 0.0:
						sim.parts.wrath.brought(harvester) # a crumb found no room
				elif harvester.cd <= 0.0: # nothing was taken for 8 s
					var other_pad := haven(harvester, pad != null)
					harvester.cd = Data.HAUL_IDLE_WAIT
					harvester.state = "wait" if other_pad == null else ("unload" if other_pad == pad else "home")
					if other_pad:
						harvester.pad = other_pad.id
		if harvester.hopper >= harvester_row.cap and harvester.state in ["go", "dig"]:
			harvester.state = "home"
	if harvester.dig and harvester.hopper < harvester_row.cap:
		var taken := sim.market.extract(
				harvester.pos,
				minf(
						harvester_row.rate
						* Data.psalm(sim.psalms, "harvest")
						* sim.mod("digging")
						* sim.mod("harvesters")
						* sim.parts.callings.wheel(harvester, "dig")
						* dt
						* sim.spice.fat_at(harvester.pos),
						harvester_row.cap - harvester.hopper
				),
				Data.HARVESTER_BITE
		)
		harvester.hopper += taken
		if taken > 0.0:
			harvester.t = Data.DIG_SHOWN
			harvester.dug = harvester.pos
			if harvester.driver and not harvester.auto and not harvester.wroth:
				sim.parts.wrath.dug(harvester)
		if harvester.hopper >= harvester_row.cap - 0.01 and harvester.driver:
			sim.ach("full_hopper", harvester.driver)
	harvester.t = maxf(0.0, harvester.t - dt)
	if harvester.hopper > 0.0:
		for other_pad: Factory.B in sim.fac.of("pad"):
			if (
					(own == null or other_pad == own)
					and not sim.fac.rested.has(other_pad.id)
					and Tracks.docks(harvester, other_pad)
			):
				var room: float = other_pad.def.cap - sim.fac.nat.out_of(other_pad.id, 1)
				var taken := minf(
						minf(harvester.hopper, dt * maxf(Data.UNLOAD_LEAST, harvester_row.cap / Data.UNLOAD_TIME)),
						room
				)
				other_pad.acc += taken
				harvester.hopper -= taken
				if taken > 0.0 and harvester.state == "unload":
					harvester.cd = Data.UNLOAD_HOLD
				var whole := int(other_pad.acc)
				other_pad.acc -= whole
				sim.fac.nat.put_out(other_pad.id, 1, whole)
				sim.parts.ledger.got("raw_spice", whole)
				sim.stats.unloaded = sim.stats.get("unloaded", 0.0) + taken
		if own == null and sim.fac.home() and Tracks.by_home(harvester, sim.home()):
			var taken := clampf(
					minf(harvester.hopper, dt * Data.UNLOAD_LEAST),
					0.0,
					maxf(0.0, floorf(sim._cap) - sim.storage.get("raw_spice", 0) - harvester.dist)
			)
			harvester.hopper -= taken
			if taken > 0.0 and harvester.state == "unload":
				harvester.cd = Data.UNLOAD_HOLD
			harvester.dist += taken
			var whole := int(harvester.dist)
			harvester.dist -= whole
			sim.parts.ledger.got("raw_spice", sim.economy.deposit("raw_spice", whole))
		if harvester.hopper < 0.01:
			harvester.hopper = 0.0
			if harvester.auto:
				sim.parts.wrath.brought(harvester)
			harvester.wroth = false
