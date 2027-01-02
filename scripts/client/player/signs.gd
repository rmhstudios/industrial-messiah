class_name PlayerSigns
extends RefCounted
## What the figure shows and what is said of you to the others: the pose, the secrets it keeps, and where you are.

var player: Player
var since_told := 0.0
var crouch_t := 0.0
var rhythm := 0.0
var box_t := 0.0


func _init(body: Player) -> void:
	player = body


## Running as serpents hear it: fast on open ground, whatever the legs do. The leaps between two steps count, a wall
## or a slope one glides down does not.
func loud() -> bool:
	if (
			player.ground_speed <= 5.0
			or not player.stands()
			or player.vehicle
			or player.worm
			or player.dead
			or player.tumbling
			or player.flight.launched
			or player.guide.is_valid()
	):
		return false
	return (
			player.gait.mode() in [NativeGait.GROUND, NativeGait.SLIDE]
			or player.gait.mode() == NativeGait.AIR and player.gait.aloft() < 1.0
	)


## What the body does with it. drop: how far the feet are above the floor.
func pose_body(dt: float, sneak: bool, walking: bool, sand: bool, drop: float) -> void:
	var before := player.act_t
	player.act_t += dt * player.w.slow
	player.blade.blade_clock += dt * player.w.slow
	player.blade.chain_gap = maxf(0.0, player.blade.chain_gap - dt)
	# the breath before it falls
	if (
			player.act == Figures.HEAVY
			and before < player.blade.beat[PlayerBlade.RAISE]
			and player.act_t >= player.blade.beat[PlayerBlade.RAISE]
	):
		player.w.tempo.strike(5)
	if (
			player.act in [Figures.LIGHT, Figures.HEAVY]
			and not player.blade.pushed
			and player.act_t >= player.blade.beat[PlayerBlade.PUSH]
	):
		player.blade.pushed = true
		player.walk.lunge(player.blade.beat[PlayerBlade.SPEED])
	if player.blade.due >= 0.0 and player.act and player.act_t >= player.blade.due:
		player.blade.due = -1.0
		player.blade.cut(player.act == Figures.HEAVY)
	player.tools.do_t = maxf(0.0, player.tools.do_t - dt)
	player.tools.kneel_t = maxf(0.0, player.tools.kneel_t - dt)
	if player.tools.stake.x != 9999 and player.tools.kneel_t < Data.PLANT.stands:
		player.w.guess.act("build", ["thumper", player.tools.stake, 0])
		player.w.fx.burst("land", player.w.terrain.at((Vector2(player.tools.stake) + Vector2(0.5, 0.5)) * 2.0))
		player.trauma = maxf(player.trauma, 0.12)
		player.tools.stake = Vector2i(9999, 0)
	if (
			player.act in [Figures.LIGHT, Figures.HEAVY] and player.act_t > player.blade.beat[PlayerBlade.DONE]
			or player.act == Figures.SMITE and player.act_t > Data.JAWBONE.time
	):
		player.act = 0
		player.blade.due = -1.0
	if (
			player.blade.only == PlayerBlade.STRIKE and player.act != Figures.HEAVY
			or player.blade.only == Arms.SPEAR_SET and not player.blade.still_set()
	):
		player.blade.only = 0
	if player.blade.dash_wanted and not player.blade.holds_you():
		player.blade.dash_wanted = false
		player.deeds.command("roll")
	var action := 0
	var mining := false
	if player.act:
		action = player.act
	elif player.climbing.way_over:
		action = Figures.VAULT
	elif player.gait.dashing():
		action = Figures.DODGE
	elif player.clings():
		action = Figures.CLIMB
	# from the push off until the feet touch down
	elif (
			not player.grounded
			and player.gait.mode() == NativeGait.AIR
			and player.stands()
			and (
					drop > 0.7
					or player.flight.launched
					or not (player.rmb and player.weapon == 1)
					and (player.vel.y > 2.0 or player.anim & 31 == Figures.FALL)
			)
	):
		action = Figures.FALL
	elif player.rmb and player.weapon == 1 and player.builder.build == "":
		action = Figures.BLOCK
	# held for the slow blade: others see it coming
	elif player.lmb and player.weapon == 1 and player.builder.build == "" and player.lmb_t > Data.ARMS.wind:
		action = Figures.WIND
	elif player.gait.mode() == NativeGait.WALL and player.on == 0:
		action = Figures.WALL_R if player.vel.cross(Vector3.UP).dot(player.walls.way) < 0.0 else Figures.WALL_L
	elif player.gait.mode() in [NativeGait.SLIDE, NativeGait.SURF]:
		action = Figures.SLIDE
	elif (
			player.lmb
			and player.weapon != 1
			and player.builder.build == ""
			and not player.builder.removing
			and player.on == 0
	):
		player.weapon = 2
		action = Figures.MINE
		mining = true
	elif player.held("kneel") or player.tools.kneel_t > 0.0:
		action = Figures.KNEEL
	elif player.tools.do_t > 0.0:
		action = player.tools.doing
	elif sneak:
		action = Figures.SNEAK
	if player.tools.mime:
		player.tools.mimes(dt, action, walking)
	if player.weapon == 2 and not mining and player.on == 0:
		var there := player.p2() + Vector2(-sin(player.yaw), -cos(player.yaw)) * 1.2
		player.tools.work = Figures.PICK if player.w.terrain.ore_at(there) != "" else 2
	if action == Figures.WIND and player.anim & 31 != action:
		player.w.ents.drawn(player.yaw)
	player.anim = player.manner if player.manner else action | (player.tools.tool() << 5)
	if player.lmb:
		player.lmb_t += dt
	player.tools.mine_t = player.tools.mine_t + dt if mining else 0.0
	if mining and fmod(player.tools.mine_t + 0.17, 0.6) < dt:
		var hit := player.pos + player.fwd() * 1.1
		player.w.fx.burst("spice" if player.w.spice.amount_at(Vector2(hit.x, hit.z)) > 0.0 else "step", hit)
		player.w.tv.stamp(hit, player.yaw, 0.35, 0.3, 0.06, 0.03)
		Sfx.play("sift", player.pos)
		player.w.blow(player.pos, player.fwd())
	eggs(dt, sneak and walking and sand, action == Figures.KNEEL)


func eggs(dt: float, walking: bool, kneel: bool) -> void:
	rhythm = rhythm + dt if walking else maxf(0.0, rhythm - dt * 3.0)
	if rhythm > Data.EGG.rhythm:
		rhythm = -1e9
		Net.send("egg", ["egg_rhythm"])
	var landmarks: Dictionary = player.w.terrain.landmarks
	var here := player.p2()
	if kneel and here.distance_to(landmarks.duck) < 4.0:
		Net.send("egg", ["egg_duck"])
	if here.distance_to(landmarks.monkey) < 5.0:
		Net.send("egg", ["egg_monkey"])
	if here.distance_to(landmarks.pyramid) < 4.0:
		Net.send("egg", ["egg_pyramid"])
	if here.distance_to(landmarks.peak) < 9.0 and (player.w.sky.clock < 0.02 or player.w.sky.clock > 0.98):
		Net.send("egg", ["egg_night"])
	if here.distance_to(landmarks.box) < 3.0 and player.held("use"):
		box_t += dt
		if box_t > Data.EGG.box:
			box_t = -1e9
			Net.send("egg", ["egg_box"])
	elif box_t > 0.0:
		box_t = 0.0


## 30 times a second the others hear where you are and what you do.
func send(dt: float) -> void:
	since_told += dt
	if since_told >= 0.0333:
		since_told = fmod(since_told, 0.0333)
		var action := player.anim & 31
		var fl := (
				int(loud())
				| (int(action == Figures.SNEAK) << 1)
				| (int(action == Figures.BLOCK) << 2)
				| (int(player.ground_speed > 0.3) << 4)
				| (int(action == Figures.MINE) << 5)
				| (int(player.dodge_t > 0.0) << 6)
		)
		var hull: Array = (
				player.w.feature("village").place_() if player.decked() and not player.puppet
				else [player.pos, 0.0, 0]
		)
		var seen := player.anim & ~31 if player.blade.chain_gap > 0.0 else player.anim
		var turned: float = player.body_yaw
		if action in [Figures.MINE, Figures.BLOCK, Figures.LIGHT, Figures.HEAVY, Figures.SMITE]:
			turned = player.yaw
		# in the order of `Rows.Stands`
		Net.send_state(
				[
					hull[0],
					turned - hull[1],
					player.pitch,
					seen,
					fl,
					player.vpos,
					player.vy,
					player.vyaw,
					player.dig,
					player.clock,
					player.vehicle if player.vehicle else player.worm,
					player.yaw - hull[1],
					hull[2],
					player.blade.arm(),
					player.tools.pose_only(),
				]
		)
