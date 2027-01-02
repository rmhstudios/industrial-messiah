class_name PlayerDeeds
extends RefCounted
## What a key or a button does, whether it was only pressed or is held down.

## What a key or a button does. Everything that is held rather than pressed is asked for with `held`.
const DEEDS := [
	"turn",
	"turn_back",
	"swap",
	"remove",
	"auto",
	"shield",
	"plant",
	"lifter",
	"overview",
	"jump",
	"roll",
	"trowel",
	"copy",
	"undo",
]

var player: Player
var lmb_by: Feature
var rmb_by: Feature
# what was only pressed, see Settings.v.dig_press and guard_press
var dug := Vector3.INF ## where the digging began that goes on by itself
var warded := false ## the guard stays up by itself


func _init(body: Player) -> void:
	player = body


func command(action: String) -> void:
	if action in DEEDS and player.idle() or player.shut and action != "vote":
		return
	Settings.learn(action)
	match action:
		# on a controller the key of the weapon is the same stick, while the guard is up
		"overview" when Pad.on and player.rmb and player.weapon == 1:
			player.blade.only_press()
		"turn", "turn_back" when player.builder.build != "":
			player.builder.rot = (player.builder.rot + (1 if action == "turn" else 3)) % 4
		"trowel":
			player.w.command(action)
		# the tier, with the trowel or a plan in hand
		"swap" when player.w.command("swap") != null:
			pass
		# whatever comes into your hands, the digging ends
		"swap" when dug.is_finite():
			stop_dig()
			command(action)
		"swap" when player.hands() and player.weapon == 1 and player.blade.place == 0 and player.blade.carries_two():
			player.blade.place = 1
			Sfx.play(player.blade.wielded() + "_draw", player.pos)
		"swap":
			if player.hands():
				player.blade.place = 0
				var carried := [0, 1, 2, Figures.JAWBONE]
				player.weapon = carried[(carried.find(player.weapon) + 1) % (4 if player.w.has_gear("jawbone") else 3)]
				Sfx.play(player.blade.wielded() + "_draw" if player.weapon == 1 else "cloth", player.pos)
		# with a blade in hand the same button calls the sword of light
		"remove" when Pad.on and player.w.command("remove") != null:
			pass
		"remove":
			var was := player.builder.removing and player.builder.build == ""
			player.builder.set_build("")
			player.builder.removing = (
					not was
					and player.stands()
					and not player.bound
					and not player.swims
					and not player.clings()
					and not player.w.full()
			)
		"use":
			player.use.now()
		"auto":
			if player.vehicle:
				Net.send("auto", [player.vehicle])
			else:
				player.w.command("auto")
		"shield" when player.w.mod("halo") <= 0.0:
			player.w.hud.toast("Halos do not work now", "bad")
		"shield":
			Net.send("shield", [not player.w.me().get("shield_on", false)])
			player.w.me()["shield_on"] = not player.w.me().get("shield_on", false)
		"plant":
			player.tools.plant()
		"lifter":
			var picked_one: Dictionary = player.w.ents.pick()
			if picked_one:
				Net.send("lifter", [picked_one.id])
		"overview":
			if not player.view.only_eyes():
				player.sky.show(not player.overview)
		"run":
			if Settings.v.run_press:
				player.running = not player.running
				player.went = false
				player.stopped_for = 0.0
		"kneel":
			if Settings.v.kneel_press:
				player.knelt = not player.knelt
		"jump":
			if (player.bound or player.on < 0) and player.w.command("jump"):
				return
			if (
					player.afoot()
					and player.stands()
					and not player.tumbling
					and not player.guide.is_valid()
					and not player.sky.on()
			):
				player.walk.jump()
		"roll" when player.sky.on():
			pass
		"roll":
			if (
					(player.able() or player.dives())
					and player.stands()
					and not player.guide.is_valid()
					and not player.flight.launched
					and not player.climbing.way_over
					and not player.heavy()
					and player.gait.may_dash(player.grounded or player.swims)
			):
				if player.blade.holds_you():
					player.blade.dash_wanted = true
				else:
					player.walk.dash()
			else:
				player.w.hud.gasps()
		_:
			var feature: Feature = player.w.command(action)
			if feature:
				player.input.kept[action] = feature


func raise_guard(down: bool) -> void:
	if rmb_by:
		var guarding := rmb_by
		rmb_by = null
		guarding.guard(false)
	var feature: Feature = player.w.busy() if down else null
	if feature and feature.guard(true):
		rmb_by = feature
		return
	if Settings.v.guard_press and player.weapon == 1 and player.builder.build == "" and not player.builder.removing:
		if down:
			warded = not (warded and player.rmb)
			player.rmb = warded
			return
		if warded:
			return
	warded = false
	player.rmb = down


func stop_dig() -> void:
	if dug.is_finite():
		dug = Vector3.INF
		player.lmb = false


func unward() -> void:
	if warded:
		warded = false
		player.rmb = false


func latches() -> void:
	var up := player.control and not player.dead and not player.vehicle and not player.worm and not player.idle()
	if (
			dug.is_finite()
			and not (
					up
					and player.lmb
					and player.on == 0
					and player.weapon != 1
					and player.builder.build == ""
					and not player.builder.removing
					and Vector2(player.pos.x - dug.x, player.pos.z - dug.z).length() < Data.DIG_LEAVE
			)
	):
		stop_dig()
	if warded and not (up and player.rmb and player.weapon == 1 and player.hands()):
		unward()


## A short press of the right button while it turns the view: what is in your hands is done with.
func enough() -> void:
	raise_guard(true)
	if player.rmb and (player.builder.build != "" or player.builder.removing):
		player.builder.set_build("")
	player.rmb = false
	raise_guard(false)


## Something comes into your hands: what they did so far ends.
func drop_work() -> void:
	player.lmb = false
	player.rmb = false
	player.builder.drag = Vector2i(9999, 0)
	player.builder.removing = false
	lay_down()


func lay_down() -> void:
	var trowel = player.w.feature("trowel")
	if trowel:
		trowel.away()


func press() -> void:
	# whatever is in your hands
	var dye = player.w.feature("dye")
	if dye and dye.press():
		lmb_by = dye
		return
	var feature: Feature = player.w.busy()
	if feature and feature.press():
		lmb_by = feature
		return
	if player.vehicle:
		player.dig = not player.dig
		return
	if player.builder.build != "":
		player.builder.line_side = player.builder.rot
		player.builder.drag = (
				player.builder.tile_at(player.builder.cursor) if player.builder.cursor.is_finite()
				else Vector2i(9999, 0)
		)
		return
	if player.builder.removing:
		if player.target.has("b"):
			player.w.guess.act("deck_remove" if player.decked() else "remove", [player.target.b.id])
			player.tools.gesture(Figures.PLACE)
		return
	if player.sky.on():
		if player.target.get("use", "") == "panel":
			player.use.now()
	if dug.is_finite():
		stop_dig()
		return
	player.lmb = not player.idle() and not player.sky.on()
	player.lmb_t = 0.0
	if Settings.v.dig_press and player.lmb and player.weapon != 1 and player.on == 0:
		dug = player.pos


func release() -> void:
	if lmb_by:
		var holder := lmb_by
		lmb_by = null
		holder.release()
		return
	if dug.is_finite():
		return
	if player.builder.build != "":
		if player.builder.drag.x != 9999 and player.builder.cursor.is_finite():
			# the host would turn and replace the streams it meets
			var no := (
					player.line.blocked(
							false
					) if player.builder.path.size() > 1 and player.builder.build.begins_with("belt")
					else ""
			)
			if no:
				player.w.hud.toast(no, "bad")
			elif player.decked():
				player.w.feature("village").lay()
			elif player.builder.path.size() > 1:
				(
						player
						.w
						.guess
						.act(
								"line",
								[player.builder.build, player.builder.path]
								+ player.w.feature("copy").more(player.builder.build)
						)
				)
			elif player.builder.path:
				(
						player
						.w
						.guess
						.act(
								"build",
								[player.builder.build, player.builder.path[0][0], player.builder.path[0][1]]
								+ player.w.feature("copy").more(player.builder.build)
						)
				)
			if no == "":
				player.tools.gesture(Figures.PLACE)
		player.builder.drag = Vector2i(9999, 0)
		player.builder.path = []
		return
	if player.lmb and player.weapon == 1 and player.hands() and player.blade.may_strike():
		player.blade.attack(player.lmb_t > Data.ARMS.hold)
	player.lmb = false
