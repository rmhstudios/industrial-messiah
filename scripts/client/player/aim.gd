class_name PlayerAim
extends RefCounted
## What you point at or stand beside, and what the use key would do with it.

const WORK := ["deposit", "mend", "tow", "thump", "bed", "tent", "tend", "feast"] ## what nobody does with full hands
const PANELS := ["crafter", "sorter", "port", "stop"] ## a window that opens from anywhere

var player: Player


func _init(body: Player) -> void:
	player = body


func update() -> void:
	if player.builder.under:
		player.builder.under = []
		player.ghosts.show_dive()
	player.target = {}
	if player.dead:
		player.target = player.w.feature("lazarus").offer()
		return
	var ray := player.sky.ray()
	var origin := ray[0]
	var direction := ray[1]
	var fly := player.sky.on()
	var hit: Vector3 = player.w.terrain.nat.raycast(origin, direction, Data.SKY.sight if fly else Data.OFFER.sight)
	player.builder.cursor = hit if hit.is_finite() and hit.distance_to(player.pos) < Data.BUILD_REACH else Vector3.INF
	if player.builder.build != "":
		if player.decked():
			player.w.feature("village").ghost()
		else:
			player.ghosts.draw()
			player.ghosts.show_dive()
		return
	for piece in player.ghosts.pieces:
		piece.visible = false
	# nothing to reach for, but whoever has you may have something to say
	if player.on < 0 or player.tumbling or player.guide.is_valid():
		if not player.w.title:
			for feature: Feature in player.w.features.values():
				if feature.busy():
					player.target = feature.aim(origin, direction)
					if player.target:
						player.target.by = feature.id
						break
		return
	if player.vehicle or player.worm:
		return
	if not player.stands():
		if player.w.feature("flood").sits():
			player.target = player.w.aim(origin, direction)
		return
	var trowel = player.w.feature("trowel")
	if trowel and trowel.out:
		trowel.look(origin, direction)
		return
	if not player.builder.removing:
		player.target = player.w.aim(origin, direction)
		if player.target and (player.on or not player.target.has("late")):
			return
	# what stands and drives down there is out of reach
	if player.on:
		player.target = player.w.feature("village").label()
		return
	var late := player.target
	player.target = {}
	var best := 9.0
	var aimed: Factory.B = player.sky.pick(hit, player.builder.removing) if fly else null
	if (
			fly
			and not player.builder.removing
			and aimed
			and aimed.kind in PANELS
			and late.get("use", "") == ""
			and not player.w.playing()
	):
		_name(aimed)
		player.target.use = "panel"
		if aimed.kind == "stop":
			player.target.text = player.w.feature("chariots").called(aimed)
	# what you point at comes before what stands beside your body
	if player.target:
		return
	# no doors, wheels or boards in a game
	if player.w.playing():
		player.target = late
		return
	for entity in player.w.ents.view.values():
		if entity.sub in Data.LENT:
			continue
		if (
				entity.kind in Data.DRIVEN
				and entity.driver == 0
				and (entity.kind == "harvester" or entity.state not in ["away", "home"])
				and entity.state not in ["out", "land"]
		):
			var reach_to: float = player.w.ents.gap(entity, player.p2())
			if reach_to < Data.OFFER.machine and reach_to < best:
				best = reach_to
				player.target = (
						{
							use = "",
							text = "Nobody can fly now",
						} if entity.kind in Data.FLIES and player.w.mod("flight") <= 0.0
						else { use = "enter", id = entity.id, text = EntView.offer(entity) }
				)
		elif (
				entity.kind == "wreck"
				and entity.pos.distance_to(player.p2()) < Data.OFFER.wreck
				and entity.pos.distance_to(player.p2()) - 4.0 < best
		):
			best = entity.pos.distance_to(player.p2()) - 4.0
			var near: bool = (
					player
					.w
					.ents
					.view
					.values()
					.any(
							func(other):
								var hooked: bool = other.pos.distance_to(entity.pos) < Data.TOW.hook
								return other.kind == "harvester" and other.sub == "" and hooked,
					)
			)
			player.target = (
					{
						use = "tow",
						id = entity.id,
						text = "Let go of the cable" if entity.hopper else "Hook it to your harvester",
					} if near or entity.hopper
					else { use = "", text = "Too heavy. Bring a harvester" }
			)
		elif (
				entity.kind == "worm"
				and entity.state == "circle"
				and entity.driver == 0
				and entity.pos.distance_to(player.p2()) < Data.OFFER.serpent * EntView.girth(entity.sub)
				and player.w.has_gear("hooks")
				and player.w.feature("brood").answers(entity)
		):
			player.target = { use = "mount", id = entity.id, text = "Climb on" }
			return
	var usable: bool = late.get("use", "") != "" # what can only be read hides nothing
	if usable and player.target.get("use", "") == "" and (player.target or not late.get("aside", false)):
		player.target = late
	if player.target:
		return
	var building := aimed
	if not fly:
		for i in 14:
			var reach_to := player.pos + Vector3.UP * 1.2 + direction * i * 0.6
			building = player.w.fac.at(Vector2i(floori(reach_to.x * 0.5), floori(reach_to.z * 0.5)))
			if building:
				break
	if player.builder.removing and player.builder.cursor.is_finite() and not fly:
		building = (
				player
				.w
				.fac
				.at(
						Vector2i(floori(player.builder.cursor.x * 0.5), floori(player.builder.cursor.z * 0.5))
				) if building == null
				else building
		)
	var shell: Factory.B = player.w.fac.look(origin, direction, 14.0) if not fly else null
	if player.builder.removing and shell and (building == null or shell.def.layer):
		building = shell
	elif building == null and shell and shell.hp < shell.maxhp * 0.98:
		building = shell
	if building:
		_name(building)
		# the body has to be there for these
		if not player.builder.removing and (not fly or Factory.gap(building, player.p2()) < 8.0):
			if building.kind in ["crafter", "sorter", "port"]:
				player.target.use = "panel"
			elif building.kind == "stop":
				player.target.use = "panel"
				player.target.text = player.w.feature("chariots").called(building)
			elif building.kind == "thumper":
				player.target.use = "thump"
				player.target.text = "Sound the ram's horn"
			elif building.kind == "catapult":
				player.target.use = "launch"
				player.target.text = "Climb in"
			elif building.kind == "bed":
				var callings: Feature = player.w.feature("callings")
				var sleep: bool = player.w.feature("years").sleep
				if callings and callings.wakes(building.id) and not sleep:
					player.target.use = "calling"
					player.target.text = callings.bed_text()
				else:
					player.target.use = "bed"
					player.target.text = "Sleep here" if sleep else "Make this bed yours"
			elif building.kind == "tent":
				player.target.merge(player.w.feature("tent").offer(building), true)
			elif building.kind == "station" and Factory.gap(building, player.p2()) < Factory.use(building):
				player.target.use = "station"
				player.target.text = building.def.prompt
			elif building.kind in ["grower", "table"]:
				player.target.merge(player.w.feature("farm").offer(building), true)
			elif building.kind == "mast":
				player.target.use = "hub"
				player.target.text = "Open the market"
			elif (
					not usable
					and not player.w.near_ruin(player.p2())
					and (
							Factory.draws(building.type)
							or Switches.may(building)
							or player.w.feature("flow").forks(building)
					)
			):
				player.target.use = "panel"
	if usable and not player.target.has("use") and not late.get("aside", false):
		player.target = late
		return
	var home: Factory.B = null
	if not player.builder.removing and (building == null or building.def.has("reach")):
		home = player.w.fac.store_near(player.p2())
	if home:
		player.target = (
				{ use = "deposit", text = "Unload pack" } if player.w.can_unload()
				else (
						{
							use = "hub" if home.type == "hub" else "stores",
							text = "Open the market" if home.type == "hub" else "Open the stores",
						} if building or home.center().distance_to(player.p2()) < Data.OFFER.stores
						else {}
				)
		)
	if (
			not player.builder.removing
			and (
					(
							building
							and building.hp < building.maxhp * 0.98
							and (not fly or building.center().distance_to(player.p2()) < player.w.gift("mend"))
					)
					or not player.target.has("use") and player.w.near_ruin(player.p2())
			)
	):
		player.target = {
			b = building,
			use = "mend",
			text = "Mend everything near"
			+ ("   %s %d%%" % [building.def.name, building.hp / building.maxhp * 100.0] if building else ""),
		}
	# beside the crosshair: after all that, but before a window that opens from anywhere near home
	var from_anywhere: bool = building == null and player.target.get("use", "") in ["hub", "stores"]
	if late and not player.target or usable and (player.target.get("use", "") == "" or from_anywhere):
		player.target = late
	if player.p2().distance_to(player.w.terrain.landmarks.box) < 3.0:
		player.target = { use = "", text = "Put your hand in the box (hold)" }


func _name(building: Factory.B) -> void:
	var bad: String = player.w.trouble(building)
	var said: String = building.def.name + player.w.feature("trowel").numeral(building) + ("   " + bad if bad else "")
	player.target = { b = building, text = said }
	if not bad:
		for feature: Feature in player.w.features.values():
			var word := feature.word(building)
			if word:
				player.target.text += "   " + word
