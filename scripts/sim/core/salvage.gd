class_name SimSalvage
extends RefCounted
## The harvesters lost long ago: where they lie, towing them home and breaking them up.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## Everything making noise on open sand: [pos, loudness, ent id or 0]
## The nearest harvester that can pull. One pulls one.
func nearest_tug(at: Vector2) -> Sim.Ent:
	var best: Sim.Ent = null
	for harvester: Sim.Ent in sim.ents.values():
		var towed := func(other): return other.kind == "wreck" and int(other.hopper) == harvester.id
		if (
				harvester.kind == "harvester"
				and harvester.sub == ""
				and harvester.lift <= 0.0
				and harvester.pos.distance_to(at) < Data.TOW.hook
				and (best == null or harvester.pos.distance_to(at) < best.pos.distance_to(at))
				and not sim.ents.values().any(towed)
		):
			best = harvester
	return best


func lay_wrecks() -> void:
	for i in Data.WRECKS.size():
		var was: Array = sim.wrecks.get(i, [sim.terrain.wrecks[i], i * 1.9 + 0.6])
		sim.wrecks[i] = was
		if was:
			var wreck := sim.spawn("wreck", was[0])
			wreck.yaw = was[1]
			wreck.home = i


## Pulled on a cable: it follows, never pushes. `hopper` is who pulls.
static func trail(at: Vector2, yaw: float, by: Vector2, dt: float) -> Array:
	var away := at - by
	if away.length() <= Data.TOW.rope:
		return [at, yaw]
	var to := by + away.normalized() * float(Data.TOW.rope)
	return [to, rotate_toward(yaw, atan2(away.x, away.y), minf(1.0, to.distance_to(at) * 0.25 + dt * 0.2))]


func tick(wreck: Sim.Ent, dt: float) -> void:
	if wreck.hopper == 0.0:
		return
	var tug: Sim.Ent = sim.ents.get(int(wreck.hopper))
	if tug == null or tug.lift > 0.0:
		wreck.hopper = 0.0
		return
	var pulled := trail(wreck.pos, wreck.yaw, tug.pos, dt)
	wreck.pos = pulled[0]
	wreck.yaw = pulled[1]
	sim.wrecks[wreck.home] = [wreck.pos, wreck.yaw]
	var cottage := sim.fac.home()
	if cottage and wreck.pos.distance_to(cottage.center()) < Data.TOW.home:
		scrap(wreck)


func scrap(wreck: Sim.Ent) -> void:
	var def: Dictionary = Data.WRECKS[wreck.home]
	var raw := roundi(def.spice * float(sim.crew_def().reserve))
	var got := { raw_spice = raw }
	for key in def.items:
		got[key] = roundi(def.items[key] * float(sim.crew_def().reserve))
	sim.economy.refund(got)
	sim.spice.nat.extracted += raw
	sim.wrecks[wreck.home] = []
	sim.ents.erase(wreck.id)
	sim.fx("scrap", sim.terrain.at(wreck.pos), wreck.id)
	var lines := got.keys().map(func(key): return "%s %s" % [Data.fmt(got[key]), Data.ITEMS[key].name.to_lower()])
	sim.toast("Salvaged: %s" % ", ".join(lines), "good")
	sim.progress.advance("wreck", 1)


func tow_request(peer: int, player: Sim.P, args: Array) -> void:
	var entity: Sim.Ent = sim.ents.get(args[0])
	if (
			entity
			and entity.kind == "wreck"
			and player.vehicle == 0
			and entity.pos.distance_to(player.p2()) < (Data.HITCH_TRUSTED if sim.trust else Data.HITCH_REACH)
	):
		if entity.hopper:
			entity.hopper = 0.0
			sim.fx("hook", sim.terrain.at(entity.pos), entity.id)
		else:
			var tug := nearest_tug(entity.pos)
			if tug == null:
				sim.toast("Bring a harvester closer", "bad", peer)
			else:
				tug.auto = false
				tug.state = "idle"
				entity.hopper = float(tug.id)
				sim.fx("hook", sim.terrain.at(entity.pos), entity.id)
				sim.parts.wrath.hooked(entity)
