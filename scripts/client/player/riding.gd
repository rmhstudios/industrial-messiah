class_name PlayerRiding
extends RefCounted
## At the wheel, on a wing or on a serpent: getting in and out and where it goes.

var player: Player
var helm := Vector3.ZERO ## steering, throttle, lift as they are held now
var trot := Data.WORM_RIDE ## m/s of the serpent you ride. Held back it lets others climb on

var asked := 0 ## number of the last request for a seat at the wheel or on a serpent. Older answers do not know of it


func _init(body: Player) -> void:
	player = body


func ask(action: String, args := []) -> void:
	asked = Net.sent + 1
	Net.send(action, args)


## The wheel, as `PlayerSeating.told` has it for seats. What the host says mostly confirms what you did yourself, else it
## puts you in or throws you out. An answer to something you have done differently since would do that too. A last word
## more than usual: a game seats you, whatever you are in the middle of.
func driven(d: Array) -> void:
	if d[4] < asked and d.size() < 6:
		return
	if d[0] and player.vehicle != d[0]:
		enter(d[0], d[1], d[2])
	elif d[0] == 0 and player.vehicle == d[3]:
		enter(0, d[1], d[2])


## The same for the back of a serpent.
func ridden(d: Array) -> void:
	if d[2] < asked and d.size() < 4:
		return
	if d[0] and player.worm != d[0]:
		ride(d[0])
	elif d[0] == 0 and player.worm == d[1]:
		ride(0)


## Riding: you look, it follows. Runs here, so the worm answers at once. The server hears where it went.
func steer_serpent(dt: float) -> void:
	trot = move_toward(
			trot,
			Data.VILLAGE.held_back if player.key("rein") or player.control and Pad.move().y > 0.4 else Data.WORM_RIDE,
			dt * (Data.WORM_RIDE - Data.VILLAGE.held_back) / 1.5
	)
	var serpent: Dictionary = player.w.ents.view.get(player.worm, {})
	if serpent.is_empty():
		return
	var young: bool = serpent.sub == "young"
	var to := (
			Sim.steer_worm(
					player.w.terrain,
					serpent.pos,
					serpent.yaw,
					player.yaw,
					dt,
					not young,
					Data.WORM_RIDE if young else trot,
					Callable() if young else player.w.fac.kept
			) if not player.w.feature("games").still()
			else Vector3(serpent.pos.x, serpent.pos.y, serpent.yaw)
	)
	var spot := Vector2(to.x, to.y)
	# home
	if not young and spot.length() < Data.PLATEAU_R + 6.0 and player.w.terrain.is_rock(spot.x, spot.y):
		player.use.now()
		return
	serpent.pos = spot
	serpent.yaw = to.z
	player.vpos = serpent.pos
	player.vyaw = serpent.yaw
	player.vy = 0.0
	player.pos = player.w.ents.seat(serpent)
	player.body_yaw = serpent.yaw


func ride(id: int) -> void:
	var old := player.worm
	if id:
		player.sky.leave()
	player.worm = id
	trot = Data.WORM_RIDE
	player.unbind()
	if id:
		player.builder.set_build("")
		player.vpos = player.w.ents.view[id].pos if player.w.ents.view.has(id) else player.p2()
		player.camera.wyaw = player.yaw
		if player.w.ents.view.has(id):
			player.w.ents.mount(player.w.ents.view[id], player.pos)
	if id:
		return
	# you leap off with its speed
	player.w.ents.release(old)
	player.vel = Vector3(-sin(player.vyaw), 0, -cos(player.vyaw)) * Data.DISMOUNT.ahead + Vector3.UP * Data.DISMOUNT.up
	player.grounded = false


## On the seventh day no harvester of yours drives, unless a serpent that was on its way is near: nobody has to stay
## for that.
func rests(entity: Dictionary) -> bool:
	if not (player.w.resting() and entity.get("kind", "") == "harvester" and entity.sub != "lent"):
		return false
	return not player.w.ents.view.values().any(_on_the_way.bind(entity.pos))


## A serpent of the wild that comes, near enough to that place.
func _on_the_way(other: Dictionary, to: Vector2) -> bool:
	if other.kind != "worm" or other.sub == "young" or Brood.ours(other.sub):
		return false
	return other.state in ["approach", "emerge", "circle"] and other.pos.distance_to(to) < 200.0


func drive(dt: float) -> void:
	var machine: Dictionary = player.w.ents.view.get(player.vehicle, {})
	if machine.is_empty():
		return
	var stick := Pad.steer() if player.control else Vector2.ZERO
	var pull := Pad.trigger("rt") - Pad.trigger("lt") if player.control else 0.0
	var th := float(player.key("throttle")) - float(player.key("rein")) - stick.y
	var st := clampf(float(player.key("left")) - float(player.key("right")) - stick.x, -1.0, 1.0)
	if machine.kind == "harvester":
		th += pull
	# as Sim.stalled has it
	var stuck: bool = (
			machine.kind == "harvester"
			and player.w.fac.water - player.w.terrain.height(player.vpos.x, player.vpos.y) > Data.FLOOD.stall
	)
	if stuck:
		player.dig = false
	var halt: bool = machine.kind == "harvester" and (stuck or rests(machine) or player.w.feature("games").still())
	if halt:
		th = 0.0
		st = 0.0
	th = clampf(th, -1.0, 1.0)
	helm = Vector3(
			st,
			th,
			0.0 if machine.kind == "harvester"
			else clampf(float(player.key("climb")) - float(player.key("descend")) + pull, -1.0, 1.0)
	)
	var result: PackedFloat32Array
	if machine.kind == "harvester":
		if player.w.ents.aloft(machine):
			player.vpos = machine.pos
			player.vyaw = machine.yaw
			player.dig = false
			player.pos = machine.node.position
			player.vspd = 0.0
			player.w.ents.ride.take(player.vpos, player.vyaw, 0.0)
			return
		var ch = player.w.feature("wrath")
		if ch.holds(player.vehicle):
			_chained(machine, ch.place(machine), dt)
			return
		var big: bool = Data.GIANTS.has(machine.sub)
		var way := Vector2(-sin(player.vyaw), -cos(player.vyaw)) * (signf(th) if th else signf(player.vspd))
		var free := true
		var half: Vector2 = Data.GIANTS[machine.sub].half if big else Vector2.ZERO
		var nose := half.y - 1.0 if big else 5.0
		for x in [half.x * -0.64, 0.0, half.x * 0.64] if big else [0.0]:
			# what the crew built is met below
			free = free and not player.w.feature("forts").bars(player.vpos + way * nose + way.orthogonal() * x)
		result = (
				player
				.w
				.ents
				.ride
				.crawl(
						th,
						st,
						(
								Sim.pace(machine.sub, machine.hp)
								* (1.0 if not player.dig else Data.CRAWL.giant_digging)
						) if big
						else (
								(
										Data.CRAWL.digging if player.dig
										else (
												float(Data.TOW.speed) if player.w.ents.pulls(player.vehicle)
												else Data.CRAWL.road
										)
								)
								* (player.w.gift("drive") if machine.sub == "" else 1.0)
						),
						free,
						nose,
						dt
				)
		)
		player.vy = 0.0
		if player.dig:
			player.trauma = maxf(player.trauma, 0.10)
		if machine.sub not in Data.LENT:
			result = _met(machine, big, result)
		# and does not creep down a slope
		if halt and absf(result[3]) < 0.4:
			result = PackedFloat32Array([player.vpos.x, player.vpos.y, player.vyaw, 0.0])
			player.w.ents.ride.take(player.vpos, player.vyaw, 0.0)
	elif machine.kind == "airlifter" and player.w.ents.docking(machine, dt):
		return
	elif machine.kind == "boat":
		result = player.w.feature("boats").row(th, st, dt)
		player.vy = result[4]
	elif Data.BIRDS.has(machine.kind):
		result = player.w.feature("wings").soar(machine, dt)
		_over_keeps(result, dt)
		player.vy = result[4]
	else:
		result = (
				player
				.w
				.ents
				.ride
				.fly(
						th,
						-st,
						clampf(float(player.key("climb")) - float(player.key("descend")) + pull, -1.0, 1.0),
						player.yaw,
						player.pitch,
						0.0 if machine.kind == "thopter" else (2.0 if machine.hopper else 1.0),
						dt
				)
		)
		_over_keeps(result, dt)
		player.vy = result[4]
		machine.bank = result[5]
		machine.nose = result[6]
	player.vpos = Vector2(result[0], result[1])
	player.vyaw = wrapf(result[2], -PI, PI)
	player.vspd = result[3]
	machine.pos = player.vpos
	machine.yaw = player.vyaw
	machine.x = player.vy if machine.kind in Data.FLIES else machine.x
	player.pos = Vector3(
			player.vpos.x,
			maxf(player.vy, player.w.terrain.height(player.vpos.x, player.vpos.y)),
			player.vpos.y
	)


## A machine on wheels stops at what is built and at other machines. wanted: what `NativeRide.crawl` gave for this frame.
func _met(machine: Dictionary, big: bool, wanted: PackedFloat32Array) -> PackedFloat32Array:
	# how far it goes, how far it turns, and how much of its speed is left
	var step := Tracks.step(
			player.w.fac.roads(),
			player.vpos,
			player.vyaw,
			Vector2(wanted[0], wanted[1]),
			wanted[2],
			Tracks.half(machine.kind, machine.sub),
			big,
			player.w.ents.hulls(player.vehicle)
	)
	var to: Vector2 = step[0]
	var turned: float = step[1]
	var left: float = step[2]
	if left == 1.0 and turned == wanted[2]:
		return wanted
	if absf(wanted[3]) * (1.0 - left) > 2.5:
		player.trauma = maxf(player.trauma, 0.3)
	player.w.ents.ride.bump(to, turned, left)
	return PackedFloat32Array([to.x, to.y, turned, wanted[3] * left])


## Nobody flies low over a standing keep, see KeepWalls.flier. r: what `NativeRide.fly` gave for this frame.
func _over_keeps(flown: PackedFloat32Array, dt: float) -> void:
	var point := Vector3(flown[0], flown[4], flown[1])
	var kept := KeepWalls.flier(
			player.w.terrain,
			point,
			(point - Vector3(player.vpos.x, player.vy, player.vpos.y)) / maxf(dt, 0.001),
			dt
	)
	if kept != point:
		player.w.ents.ride.nudge(Vector2(kept.x, kept.z), kept.y)
		flown[0] = kept.x
		flown[4] = kept.y
		flown[1] = kept.z


## In chains: it is drawn the last step back to where the host holds it, and then stands like a rock. Its engine may
## pull as it likes.
func _chained(machine: Dictionary, to: Array, dt: float) -> void:
	player.w.feature("wrath").tug = absf(helm.y)
	player.dig = false
	player.vy = 0.0
	player.vspd = 0.0
	var part := 1.0 - exp(-dt * 9.0)
	player.vpos = player.vpos.lerp(to[0], part) if player.vpos.distance_to(to[0]) > 0.02 else to[0]
	player.vyaw = lerp_angle(player.vyaw, to[1], part) if absf(angle_difference(player.vyaw, to[1])) > 0.002 else to[1]
	player.w.ents.ride.take(player.vpos, player.vyaw, 0.0)
	machine.pos = player.vpos
	machine.yaw = player.vyaw
	player.pos = player.w.terrain.at(player.vpos)


## Where feet are there: on the ground, or in deep water.
func shore(at: Vector3) -> float:
	return maxf(player.w.terrain.height(at.x, at.z), player.swim.water(at) - Data.FLOOD.eyes)


## Out on the right, or on the next side where nothing is built and no cliff stands.
func beside(near := 6.0) -> Vector3:
	for far in [near, near + 3.0, near + 7.0]:
		for angle in [0.0, PI, 0.8, -0.8, PI - 0.8, PI + 0.8, PI * 0.5, -PI * 0.5]:
			var spot := Vector3(
					player.vpos.x + cos(player.vyaw + angle) * far,
					0,
					player.vpos.y - sin(player.vyaw + angle) * far
			)
			spot.y = player.w.terrain.height(spot.x, spot.z)
			if absf(spot.y - player.w.terrain.height(player.vpos.x, player.vpos.y)) > 4.0:
				continue
			if [Vector3.ZERO, Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)].all(
					func(offset): return player.ground.surface(spot + offset).size() < 3
			):
				return spot
	return Vector3(player.vpos.x + cos(player.vyaw) * near, 0, player.vpos.y - sin(player.vyaw) * near)


## Where one stands after leaving it: from a boat on the nearest bank if there is one.
func out_of(id: int) -> Vector3:
	if player.w.ents.view.get(id, {}).get("kind", "") != "boat":
		return beside(_half(id) + 2.0)
	var at: Vector3 = player.w.feature("boats").ashore(player.vpos)
	return at if at.is_finite() else beside(2.6)


## From the middle of a vehicle to its side.
func _half(id: int) -> float:
	var sub: String = player.w.ents.view.get(id, {}).get("sub", "")
	return Data.GIANTS[sub].half.x if Data.GIANTS.has(sub) else 4.0


func enter(id: int, at: Vector2, yw: float) -> void:
	var old := player.vehicle
	Sfx.play("hatch", player.pos)
	player.unbind()
	if id:
		player.sky.leave()
	if id:
		player.w.ents.set_down()
		player.swims = false
		player.vehicle = id
		player.vpos = at
		player.vyaw = yw
		player.yaw = yw
		player.vspd = 0.0
		player.dig = false
		player.vy = player.w.terrain.height(at.x, at.y)
		player.w.ents.ride.take(at, yw, player.vy)
		player.builder.set_build("")
	else:
		player.pos = out_of(old)
		player.pos.y = (
				shore(player.pos)
				+ (
						maxf(
								0.0,
								player.vy
								- maxf(
										player.w.terrain.height(player.vpos.x, player.vpos.y),
										player.swim.water(Vector3(player.vpos.x, 0, player.vpos.y))
								)
						) if player.vy > 1.0
						else 0.0
				)
		)
		player.vehicle = 0
		player.vel = Vector3.ZERO
		player.grounded = false
		# over a keep: down before its gate
		if player.w.ents.view.get(old, {}).get("kind", "") in Data.FLIES:
			var q := KeepWalls.landing(player.w.terrain, player.p2())
			player.pos.x = q.x
			player.pos.z = q.y
	if id == 0:
		player.w.ents.release(old)
