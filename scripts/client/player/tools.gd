class_name PlayerTools
extends RefCounted
## What the hands hold and do beside fighting: pan and pick, gestures, the ram's horn, and signs to the others.

var player: Player
## do_t: a short gesture runs, `doing` says which. _work: pan or pick, whatever the ground asks for
var kneel_t := 0.0
var do_t := 0.0
var doing := 0
var stake := Vector2i(9999, 0)
var work := 2
var mine_t := 0.0
var extra := 0 ## what a feature puts in the hands
## what they hold while a feature needs both, or 0: no sword, building, digging or horn until they are empty, and what
## they held is put away. Moving and windows go on. Whoever sets it takes it back
var armful := 0

# ---- signs to the others, see features/gestures.gd
## the sign you are making, `Figures.WAVE` and on, 0: none. It goes with the pose as `only` does, which a weapon fills
var mime := 0
var mime_t := 0.0
## while the wheel is open the mouse moves this and not the view
var picking := false
var picked := Vector2.ZERO


func _init(body: Player) -> void:
	player = body


## What the hands hold now. The job decides, and the tool you chose comes back after it.
func tool() -> int:
	if player.w.full():
		return armful
	if mime:
		return 0
	if kneel_t > 0.0:
		return Figures.STAKE if stake.x != 9999 else 0
	if player.builder.build != "" or player.builder.removing:
		return Figures.LAMP
	if extra:
		return extra
	return work if player.weapon == 2 else player.weapon


## Where one can stay as one is: on one's own feet, with free hands.
func may_stay() -> bool:
	return (
			player.legs()
			and not player.bound
			and not player.swims
			and not player.clings()
			and not player.w.full()
			and player.stands()
			and not player.idle()
			and not player.tumbling
			and not player.guide.is_valid()
			and player.manner == 0
	)


func make_mime(kind: int) -> void:
	if (
			kind == mime
			or not (
					player.control
					and may_stay()
					and player.grounded
					and player.anim & 31 == Figures.IDLE
					and player.act == 0
			)
	):
		return
	if player.builder.build != "" or player.builder.removing:
		player.builder.set_build("")
	player.blade.only = 0
	mime = kind
	mime_t = 0.0
	Sfx.play("cloth", player.pos)


func pose_only() -> int:
	return player.blade.only if player.blade.only else mime


## It ends with anything else the body does, after its time, and the bow and the seat as soon as you walk.
func mimes(dt: float, action: int, walking: bool) -> void:
	mime_t += dt
	var long: float = Data.GESTURES.time[mime - Figures.WAVE]
	var over_time := long > 0.0 and mime_t >= long
	if action or player.blade.only or not may_stay() or walking and mime in [Figures.BOW, Figures.REST] or over_time:
		mime = 0


## A short movement of the hands for something that happens at once.
func gesture(action: int) -> void:
	doing = action
	do_t = 0.36 if action == Figures.PLACE else 0.48
	if player.anim & 31 == action and player.w.ents.people.has(player.w.my_id):
		player.w.figs.nat.restart(player.w.ents.people[player.w.my_id].fig)


## A drumstake goes into the sand right in front of you.
func plant() -> void:
	if not player.hands() or not player.grounded or player.on or not player.w.st.techs.has("thumpers"):
		return
	var at := player.p2() + Vector2(-sin(player.yaw), -cos(player.yaw)) * Data.PLANT.ahead
	var tile := Vector2i(floori(at.x * 0.5), floori(at.y * 0.5))
	var no: String = player.w.fac.can_place("thumper", tile)
	if no == "":
		no = player.w.cant_afford(player.w.build_cost("thumper"))
	if no:
		player.w.hud.toast(no, "bad")
		return
	if kneel_t > 0.0:
		return
	# it stands when the hands have pushed it in
	player.builder.set_build("")
	player.builder.removing = false
	kneel_t = Data.PLANT.kneel
	stake = tile
	Sfx.play("cloth", player.pos)
