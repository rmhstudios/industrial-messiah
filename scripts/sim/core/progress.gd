class_name SimProgress
extends RefCounted
## How far the crew has come: the steps of the guide, the ranks, and the fields that run low.

var sim: Sim
## Seconds of wind not yet used, fields already called empty, steps already told.
var grow_wind := 0.0
var _thin := {}
var legend_told := -1


func _init(world: Sim) -> void:
	sim = world


func advance(id: String, count: float) -> void:
	if count <= 0.0 or sim.objective >= Data.OBJECTIVES.size() or Data.OBJECTIVES[sim.objective].id != id:
		return
	advance_to(sim.obj_n + count)


func advance_to(count: float) -> void:
	var was := sim.obj_n
	sim.obj_n = count
	if sim.obj_n >= Data.OBJECTIVES[sim.objective].goal:
		sim.parts.tally.step(Data.OBJECTIVES[sim.objective].id)
		sim.credits += Data.GUIDE_REWARD * (sim.objective + 1)
		sim.fx("objective", Vector3.ZERO)
		step_to(Data.step(sim.put_off) if sim.put_off != "" else sim.objective + 1)
		sim.put_off = ""
		look()
	elif int(sim.obj_n) != int(was):
		sim.emit.call("obj", [sim.objective, sim.obj_n], 0)


## `put_off`: where the guide goes on after a step it came back to, or "".
func step_to(i: int) -> void:
	sim.objective = i
	sim.obj_n = 0.0
	sim.emit.call("obj", [sim.objective, 0.0], 0)


## Looks at the world once a second: a step counts however and whenever it was done.
func look() -> void:
	if sim.objective >= Data.OBJECTIVES.size():
		return
	# With fewer fields the second charter comes later. Until then the guide leaves it out, and then it comes back to
	# it.
	if sim.promise().has("fields") and sim.claims.count(true) < 2:
		var charter := Data.step("charter")
		var can: bool = sim.level >= Data.charter_rank(sim.promise().fields)
		if sim.objective == charter and not can:
			step_to(charter + 1)
		elif sim.objective > charter and can:
			sim.put_off = Data.OBJECTIVES[sim.objective].id
			step_to(charter)
	var done := step_done(Data.OBJECTIVES[sim.objective].id)
	if done > sim.obj_n:
		advance_to(done)


func step_done(id: String) -> float:
	match id:
		"reach":
			for player: Sim.P in sim.players.values():
				if sim.spice.amount_at(player.p2()) > 0.05:
					return 1.0
			return float(sim.spice.extracted > 0.0)
		"sift":
			return sim.spice.extracted
		"deposit":
			return float(sim.storage.get("raw_spice", 0) > 0 or sim.stats.get("sold", 0) > 0)
		"sell":
			return float(sim.stats.get("sold", 0) > 0)
		"ore":
			return 99.0 * int(sim.fac.count.get("miner", 0) > 0)
		"shack", "mast", "study", "garage":
			return float(sim.fac.count.get(id, 0) + sim.fac.count.get("hub", 0) > 0)
		"room":
			return float(sim.fac.has_room() or sim.fac.count.get("hub", 0) > 0)
		"miner", "smelter":
			return float(sim.fac.count.get(id, 0) > 0)
		"more":
			return float(sim.fac.count.get("smelter", 0))
		"wreck":
			return float(sim.wrecks.get(0, [0]).is_empty())
		"port":
			for building: Factory.B in sim.fac.of("port"):
				if building.filter != "":
					return 1.0
		"belt":
			return float(sim.fac.made.get("plate", 0) > 0)
		"wire", "steel", "circuit":
			return float(sim.fac.made.get(id, 0))
		"gear":
			return float(sim.fac.made.get("gear", 0))
		"tech_harvester":
			return float(sim.techs.has("harvester"))
		"harvester":
			return float(sim.stats.get("drove", 0))
		"pad":
			return sim.stats.get("unloaded", 0.0)
		"power":
			return float(sim.fac.count.get("turbine", 0) > 0)
		"refine":
			return float(sim.fac.made.get("refined", 0))
		"lift":
			return float(sim.stats.get("auto_sold", 0) > 0)
		"raid":
			# none will ever come
			return float(
					sim.raids_won > 0
					or sim.measure("raids") <= 0.0
					or sim.promise().get("mods", {}).get("raids", 1.0) <= 0.0
			)
		"stake":
			return float(sim.stats.get("called", 0) > 0)
		"auto":
			return float(sim.stats.get("autos", 0))
		"charter":
			return float(sim.claims.count(true) > 1)
		"serpent":
			# also where no rank asks for it
			var asked: bool = sim.parts.keep.foes() >= Data.PROPHECIES[-1].serpent
			return float(sim.parts.serpent.tamed or not asked)
		"captain":
			return float(not sim.parts.keep.felled().is_empty() or sim.parts.keep.foes() == 0)
		"squat", "house":
			var camps: Array = sim.parts.strongholds.list
			var broke: bool = camps.any(
					func(camp): return (camp.q.kind == Strongholds.SQUATTERS) == (id == "squat") and camp.broken
			)
			return float(broke or sim.promise().get("mods", {}).get("raids", 1.0) <= 0.0)
	return 0.0


## `loud` off: for all but the last of many at once.
func rank_up(loud := true) -> void:
	sim.level += 1
	if loud:
		sim.emit.call("prophecy", sim.level, 0)
	sim.parts.offering.ranked()
	sim.happen("rank", "", [sim.level])
	if sim.level == 3:
		sim.parts.wrath.grown_up()
	if sim.level == 15:
		sim.great = true
		if sim.measure("serpents") > 0.0:
			sim.serpents.spawn_worm(Data.erg_center(7), true)


func second() -> void:
	sim.spice.set_claims(sim.claims)
	sim.stats.extracted = sim.spice.extracted
	grow_wind += Data.STORM_GROW if sim.storming else 1.0
	if grow_wind >= 4.0:
		sim.spice.grow_on(grow_wind * sim.mod("regrow") / Data.REGROW, sim.parts.land.nat)
		grow_wind = 0.0
	for field in sim.claims.size():
		if not sim.claims[field]:
			continue
		var share := sim.spice.erg_left[field] / sim.spice.erg_total[field]
		if share > Data.FIELD_FRESH:
			_thin.erase(field)
		if share < Data.FIELD_THIN and not _thin.has(field):
			_thin[field] = true
			if legend_told >= 0:
				sim.toast(
						"%s is nearly empty. Dew and storms refill it" % Data.ERGS[field].name,
						"faith",
						0,
						Data.erg_center(field)
				)
	var taken := sim.spice.fraction() if sim.spice.extracted < sim.spice.reserve - 1.0 else 1.0
	# the last rank brings what may not come now
	while (
			sim.level + 1 < Data.PROPHECIES.size()
			and taken >= Data.PROPHECIES[sim.level + 1].pct
			and not (sim.level == 14 and sim.resting())
	):
		if sim.parts.offering.lacks() or sim.parts.offering.wanted(sim.level + 1):
			sim.parts.offering.want()
			break # goods or a fight are wanting, see the part `offering`
		rank_up()
	if taken >= 0.5:
		sim.ach("half")
	var legend := Data.legend(sim.spice.extracted, sim.spice.reserve)
	if legend > legend_told and legend_told >= 0:
		sim.toast(
				"%s. The market takes %d %% more"
				% [
					Data.title(sim.level, sim.spice.extracted, sim.spice.reserve),
					roundi(legend * Data.LEGEND_DEPTH * 100.0),
				],
				"faith"
		)
	legend_told = legend
	if taken >= 1.0 and not sim.finished:
		sim.finished = true
		sim.ach("messiah")
		sim.emit.call(
				"finale",
				{
					time = sim.time,
					earned = sim.stats.get("earned", 0.0),
					kills = sim.stats.get("kills", 0),
					made = sim.fac.made,
				},
				0
		)
