class_name PlayerSeating
extends RefCounted
## On a seat that takes you along, or on the deck: getting on and off, what the host says of it, and being carried.

const NEAR := 40.0

var player: Player
var asked := 0 ## number of the request whose answer counts. An older one does not know yet what you did since
var from_carrier := Vector3.INF ## the seat, from the feet of whoever carries you. INF: just got there


func _init(body: Player) -> void:
	player = body


## Something gives you your place from now on, or with `what` 0 no longer: then you walk again from `at`. The host
## says so in `held`.
## What the numbers mean: Sim.seats.hold.
func be_held(what: int, seat_no: int, at: Vector3) -> void:
	if what == player.on and (what == 0 or seat_no == player.seat):
		return
	# you walked there and walk on, whatever you are doing
	if what == 0 and player.decked() and not player.dead and player.pos.is_equal_approx(at):
		player.on = 0
		player.seat = 0
		player.grounded = false
		player.w.feature("village").refused()
		return
	player.unbind()
	from_carrier = Vector3.INF
	if what == 0:
		player.on = 0
		player.seat = 0
		player.hop(at)
		player.vel = Vector3.ZERO
		player.grounded = false
		return
	if player.vehicle:
		player.riding.enter(0, player.vpos, player.vyaw)
	if player.worm:
		player.riding.ride(0)
	player.builder.set_build("")
	player.gamepad.pad_let_go()
	player.on = what
	player.seat = seat_no
	player.target = {}
	player.swims = false
	player.flight.launched = false


## Climbing on or off by yourself: shows it at once, sends the request, then asks the host how things stand. So a
## feature that refuses
## need not say so. `sat`: it has agreed. `at` is where you stand afterwards when getting off.
func climb(action: String, args: Array, what: int, seat_no: int, at: Vector3) -> void:
	# get off first: the host would keep you at the wheel
	if player.vehicle or player.worm or player.dead:
		return
	be_held(what, seat_no, at)
	_say(action, args)


func _say(action: String, args: Array) -> void:
	player.sat = player.sat and player.on == 0
	asked = Net.sent + 2
	Net.send(action, args)
	Net.send("seated")


## Onto the deck and off it on your own feet, see Village.walk. Nothing you are doing ends by that, so it is no
## climbing.
func tread(what: int, action: String, args: Array) -> void:
	player.climbing.way_over = []
	player.on = what
	player.grounded = player.grounded and not (player.swims and what)
	player.swims = player.swims and what == 0
	player.seat = Sim.WALKS if what else 0
	player.sat = false
	from_carrier = Vector3.INF
	_say(action, args)


func told(d: Array) -> void:
	if d.size() > 4:
		put_at(d[2])
		return
	if d[3] < asked:
		return
	# the host knows only about where your seat was, so you let go right there. The dead do not fall: they lie where
	# it says
	var spot = d[2]
	if (
			d[0] == 0
			and not player.dead
			and (player.sat and player.aboard() or player.decked())
			and player.pos.distance_to(d[2]) < NEAR
	):
		spot = player.pos
	be_held(d[0], d[1], spot)
	player.sat = player.on != 0


## The host puts you there whatever you are in the middle of: a game begins or is over.
func put_at(at: Vector3) -> void:
	asked = 0
	if player.vehicle:
		player.riding.enter(0, player.vpos, player.vyaw)
	if player.worm:
		player.riding.ride(0)
	be_held(0, 0, at)
	player.unbind()
	player.hop(at)
	player.vel = Vector3.ZERO
	player.grounded = false
	player.flight.launched = false
	player.body_yaw = player.yaw


## After everything else has moved, before the camera looks. Turning round is free.
func carried(dt: float) -> void:
	var seat_frame: Transform3D = player.w.ents.seat_at(player.on, player.seat, player.w.my_id)
	var root: Vector3 = (
			player.w.ents.people.get(-player.on, {}).get("at", Vector3.ZERO) if player.on < 0
			else seat_frame.origin
	)
	var rel := seat_frame.origin - root
	# a back sways on twos, eyes must not
	if from_carrier.is_finite():
		from_carrier = from_carrier.lerp(rel, 1.0 - exp(-dt * 14.0))
		player.pos = root + from_carrier
	else:
		from_carrier = rel
		player.hop(seat_frame.origin)
	player.vel = Vector3.ZERO
	player.ground_speed = 0.0
	player.grounded = false
	player.body_yaw = lerp_angle(
			player.body_yaw,
			player.yaw if player.act or player.lmb or player.rmb else seat_frame.basis.get_euler().y,
			1.0 - exp(-dt * 20.0)
	)
	if player.dead:
		return
	if player.aboard():
		player.signs.pose_body(dt, false, false, false, 0.0)
	else:
		player.act = 0
		if player.manner:
			player.anim = player.manner
		elif player.on < 0:
			player.anim = Figures.CARRIED | (player.tools.extra << 5 if player.tools.extra == Figures.TABLETS else 0)
		else:
			player.anim = 0


## Where you stand after getting off: beside a vehicle, in the air at the height of the seat. From anything else you
## drop as you are.
func off_at() -> Vector3:
	var carrier: Dictionary = player.w.ents.view.get(player.on, {})
	if carrier.get("kind", "") == "chariot":
		return player.w.feature("chariots").beside(player.on, player.seat)
	if carrier.is_empty() or carrier.kind not in Data.DRIVEN:
		return player.pos
	player.vpos = carrier.pos
	player.vyaw = carrier.yaw
	var at := player.riding.out_of(player.on)
	at.y = player.riding.shore(at)
	if carrier.kind in Data.FLIES or player.w.ents.high(carrier) > 1.0:
		at.y = maxf(at.y, player.pos.y)
	return at
