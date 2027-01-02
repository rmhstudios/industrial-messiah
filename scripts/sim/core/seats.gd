class_name SimSeats
extends RefCounted
## Who is held or seated where, and where somebody comes to stand when that ends.

var sim: Sim


func _init(world: Sim) -> void:
	sim = world


## On the ground or on the deck of the Behemoth, held by nothing: free to walk there, or where they fell. The numbers
## are those of `hold`.
static func stands(on_: int, place: int) -> bool:
	return on_ == 0 or on_ > 0 and place == Sim.WALKS


## Is that seat inside of what it belongs to, where nothing reaches anybody?
static func inner(seat: int) -> bool:
	return seat >= Sim.BELLY and seat < Sim.WALKS


## Whoever is held already changes places. False: that place is taken, there is nobody and nothing there, they drive,
## ride or have fallen, the friend drives, or they would end up carrying themselves. Whether one player may do this to
## another is for whoever asks, see `may_prank`.
func hold(player: Sim.P, on: int, seat: int) -> bool:
	if (
			not holds(on)
			or seat < 0
			or seat > Sim.WALKS
			or player.vehicle
			or player.worm
			or player.dead > 0.0 and seat != Sim.WALKS and not (on < 0 and seat == Sim.HELPED)
	):
		return false
	if seat != Sim.WALKS and held_by(on).any(func(other: Sim.P): return other != player and other.seat == seat):
		return false
	var by := on
	while by < 0:
		if by == -player.peer:
			return false
		by = (sim.players[-by] as Sim.P).on
	var was := [player.on, player.seat]
	player.on = on
	player.seat = seat
	if swamped(player):
		player.on = was[0]
		player.seat = was[1]
		return false
	if seat == Sim.WALKS:
		player.turn = sim.ents[on].yaw
	player.pos = seat_pos(player)
	player.land = Data.LAND.neither
	tell(player)
	return true


## Sets them down at `pos`, or without one on the nearest free ground. Whoever has fallen cannot fall any further, so
## they always lie on it.
func let_go(player: Sim.P, pos := Vector3.INF) -> void:
	if player.on == 0:
		return
	var by: Sim.P = sim.players.get(-player.on)
	if not pos.is_finite() and by and by.on > 0 and by.seat == Sim.WALKS and sim.parts.village.set_down(player, by):
		return # their friend stands up there, so do they
	player.pos = (unbuilt(pos) if player.dead > 0.0 else pos) if pos.is_finite() else footing(player)
	player.on = 0
	player.seat = 0
	player.left = sim.time
	tell(player)


## With the number of the last request this takes in, so that their machine can tell an old answer from a new one. Their
## own request `seated` asks for it after every climbing on or off, see Player.seating.climb: that way a refusal is
## heard, whoever refused and why.
func tell(player: Sim.P) -> void:
	sim.emit.call("held", [player.on, player.seat, player.pos, player.seq], player.peer)


func held_by(on: int) -> Array:
	return sim.players.values().filter(func(player: Sim.P): return player.on == on)


## It vanished, fell or left. What simply disappears from `ents` is noticed within a tick.
func holder_gone(on: int) -> void:
	for player: Sim.P in held_by(on):
		let_go(player)


## Is their seat under water, or the deck they walk on so deep that they swim? The ark floats, and a chariot looks for
## itself.
func swamped(player: Sim.P) -> bool:
	var holder: Sim.Ent = sim.ents.get(player.on)
	if sim.fac.water == -INF or holder == null or holder.kind in ["ark", "chariot"] or inner(player.seat):
		return false
	return seat_pos(player).y < sim.fac.water - (Data.FLOOD.swim if player.seat == Sim.WALKS else 0.0)


func in_belly(player: Sim.P) -> bool:
	var holder: Sim.Ent = sim.ents.get(player.on)
	return inner(player.seat) and holder != null and holder.kind == "worm"


## Whoever drives is out of sight, so is their shoulder. Riders and those who sit are not.
func holds(on: int) -> bool:
	return (
			sim.ents.has(on) if on >= 0
			else sim.players.has(-on)
			and (sim.players[-on] as Sim.P).dead <= 0.0
			and (sim.players[-on] as Sim.P).vehicle == 0
	)


## Where they are, roughly. The exact place is drawn by every client for itself, see EntView.seat_at.
func seat_pos(player: Sim.P) -> Vector3:
	if player.on == 0 or not holds(player.on):
		return player.pos
	if player.on < 0:
		return sim.players[-player.on].pos + Vector3.UP * 1.5
	var holder: Sim.Ent = sim.ents[player.on]
	if holder.kind == "chariot":
		return sim.parts.chariots.seat_at(holder, player.seat)
	if holder.kind == "worm" and player.seat < Sim.BELLY:
		var ring := Village.ring3(holder, player.seat)
		return Vector3(ring.x, sim.terrain.height(ring.x, ring.y) + 8.0 * Brood.girth(holder.sub), ring.y)
	if player.seat == Sim.WALKS:
		return sim.parts.village.hull(holder) * player.deck
	if holder.kind == "eagle" and player.seat == Data.CLAWS.seat:
		return sim.parts.wings.hangs(holder)
	var height: float
	if holder.kind in Data.FLIES or holder.kind in ["ark", "boat"]:
		height = holder.y
	elif holder.lift > 0.0:
		height = sim.parts.village.hull(holder).origin.y
	else:
		height = sim.terrain.height(holder.pos.x, holder.pos.y)
	return Vector3(holder.pos.x, height + 1.5, holder.pos.y)


## Beside a vehicle that is still there, behind a friend, else right below. Not inside a building.
func footing(player: Sim.P) -> Vector3:
	var at := seat_pos(player)
	var vehicle_: Sim.Ent = sim.ents.get(player.on if player.on else player.vehicle)
	if vehicle_:
		at = (at if player.seat < Sim.WALKS else sim.terrain.at(vehicle_.pos)) + aside(vehicle_, 2.0)
	var by: Sim.P = sim.players.get(-player.on)
	if by:
		at += Vector3(sin(by.yaw), 0, cos(by.yaw))
	return unbuilt(at)


## To its right, so many metres from its side.
func aside(entity: Sim.Ent, margin: float) -> Vector3:
	var half: float
	if Data.GIANTS.has(entity.sub):
		half = Data.GIANTS[entity.sub].half.x
	elif entity.kind == "ark":
		half = float(Data.ARK.size.y)
	else:
		half = 4.0
	return Vector3(cos(entity.yaw), 0, -sin(entity.yaw)) * (half + margin)


## The ground there or as near as nothing is built on it. A roof under their feet carries them over whatever stands
## below it.
func unbuilt(at: Vector3) -> Vector3:
	for i in 90:
		var spot := Vector2(at.x, at.z) + Vector2.from_angle(i * 2.4) * sqrt(i)
		var building := sim.building_at(spot)
		if building == null or Factory.low(building) or sim.fac.roof_at(spot, at.y):
			return ground(Vector3(spot.x, at.y, spot.y))
	return ground(at)


## What somebody at that height stands on: indoors the floor. In the flood they swim over it.
func ground(at: Vector3) -> Vector3:
	var y := sim.terrain.height(at.x, at.z)
	var floor_ := sim.fac.deck(at)
	return afloat(Vector3(at.x, y if is_nan(floor_) else maxf(y, floor_), at.z))


func afloat(at: Vector3) -> Vector3:
	return Vector3(at.x, maxf(at.y, sim.tide(Vector2(at.x, at.z)) - Data.FLOOD.swim), at.z)


func tick() -> void:
	for player: Sim.P in sim.players.values():
		if player.on == 0:
			continue
		if not holds(player.on):
			let_go(player)
			continue
		if swamped(player):
			let_go(player, afloat(seat_pos(player)) if player.seat == Sim.WALKS else Vector3.INF)
			continue
		player.pos = seat_pos(player)
		if player.seat == Sim.WALKS:
			var by: float = sim.ents[player.on].yaw - player.turn
			player.turn += by
			player.yaw += by
			player.look += by # it takes them round, also while their own machine is silent


## Somebody opted out, or the host forbade pranks: whoever is carried for fun stands again.
func end_pranks() -> void:
	for player: Sim.P in sim.players.values():
		if player.on < 0 and player.seat != Sim.HELPED and not sim.may_prank(sim.players[-player.on], player):
			let_go(player)
