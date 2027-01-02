class_name PlayerUse
extends RefCounted
## The use key: what was aimed at is done, here first and then the host hears of it.

var player: Player


func _init(body: Player) -> void:
	player = body


## Everything below happens here first. The host is told, and only speaks up if it disagrees.
func now() -> void:
	if player.shut:
		return
	var feature: Feature = player.w.feature(player.target.get("by", ""))
	if feature and feature.use(player.target):
		player.input.kept["use"] = feature
		return
	feature = player.w.feature("games")
	if feature and feature.playing():
		feature.use({})
		player.input.kept["use"] = feature
		return
	if player.idle():
		return
	if (
			player.vehicle
			and player.w.ents.view.get(player.vehicle, {}).get("sub", "") in Data.GIANTS
			and player.w.ents.high(player.w.ents.view[player.vehicle]) > 1.0
	):
		return
	if player.vehicle and player.w.ents.view.get(player.vehicle, {}).get("kind", "") == "airlifter":
		var machine: Dictionary = player.w.ents.view[player.vehicle]
		var below_it: Dictionary = player.w.ents.beneath(machine)
		if machine.hopper:
			Net.send("drop")
			return
		if below_it:
			Net.send("hook", [below_it.id])
			return
		# it is a long way down
		if (
				(
						player.vy
						- maxf(
								player.w.terrain.height(player.vpos.x, player.vpos.y),
								player.swim.water(Vector3(player.vpos.x, 0, player.vpos.y))
						)
				)
				> 2.0
		):
			return
	if player.vehicle:
		# the host of this very machine has put you out already
		player.riding.ask("exit", [player.vpos, player.vy, player.vyaw])
		if player.vehicle:
			player.riding.enter(0, player.vpos, player.vyaw)
		return
	if player.worm:
		player.riding.ask("dismount")
		player.riding.ride(0)
		return
	if not player.stands():
		if player.aboard():
			player.seating.climb("leave_seat", [], 0, 0, player.seating.off_at())
		return
	if player.target.get("use", "") in ["deposit", "hub", "panel", "station", "thump", "tow"]:
		player.tools.gesture(Figures.USE)
	match player.target.get("use", ""):
		"enter":
			var machine: Dictionary = player.w.ents.view[player.target.id]
			player.riding.enter(machine.id, machine.pos, machine.yaw)
			player.riding.ask("enter", [machine.id])
		"mount":
			var id: int = player.target.id
			player.riding.ride(id)
			player.riding.ask("mount", [id])
		"deposit":
			player.w.guess.act("deposit")
			Sfx.play("drop", player.pos)
		"hub":
			player.w.hud.open("market")
		"panel":
			player.w.hud.open_machine(player.target.b)
		"stores":
			player.w.hud.open("stores")
		"station":
			player.w.hud.open_station(player.target.b)
		"bed":
			Net.send("bed", [player.target.b.id])
			var callings: Feature = player.w.feature("callings")
			if callings:
				callings.bed = player.target.b.id
		"calling":
			player.w.hud.open("callings")
		"tent":
			player.w.feature("tent").wake_here(Net.send("tent", [player.target.b.id]))
		"mend":
			Net.send("mend")
			player.tools.kneel_t = Data.PLANT.mend
		"tow":
			Net.send("tow", [player.target.id])
		"thump":
			Net.send("thump", [player.target.b.id])
		"launch":
			player.flight.launch(player.target.b)
