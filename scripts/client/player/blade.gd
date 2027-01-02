class_name PlayerBlade
extends RefCounted
## The weapon in hand: which of the two it is, its blows, the guard and the parry, see features/arms.gd.

## places in NativeTempo.beats
const LANDS := 0
const NEXT := 1
const DONE := 2
const PUSH := 5
const SPEED := 6
const RAISE := 7
const BOUND := 3
const FREE := 4
## -- what only the weapon in hand can, see Data.WEAPONS. `only` goes with the pose while it is going on: the spear set
## against the ground, or the stroke of its own
const STRIKE := 2 ## a stroke of its own, `Arms.SPEAR_SET` is the other kind

var player: Player
# the weapon in hand, see features/arms.gd. The key of the blade takes it up, and again changes between the two that
# are carried
var place := 0
var stage := 0
var only := 0
var parried_at := -1e9
var _blow := 0.0
var _struck := -1e9
var beat := NativeTempo.beats(1, 0, 1)
var chain_gap := 0.0
var pushed := true
var blade_clock := 0.0
var _special := false
var dash_wanted := false
## when the blade reaches what stands before you
var due := -1.0
var lean := 1.0
## where you stood when the blow began. A stream carries you metres on before a slow one lands
var swung := Vector3.ZERO


func _init(body: Player) -> void:
	player = body


func take(which: int) -> void:
	if player.idle():
		return
	player.deeds.stop_dig()
	if which == 1 and player.weapon == 1 and player.hands() and carries_two():
		place = 1 - place
	if which == 1 and (player.weapon != 1 or carries_two()):
		Sfx.play(wielded() + "_draw", player.pos)
	player.weapon = which


func carries_two() -> bool:
	return player.w.feature("arms").held(player.w.my_id, 1) != ""


func only_press() -> void:
	if (
			not player.control
			or player.idle()
			or player.shut
			or player.dead
			or player.sky.on()
			or player.weapon != 1
			or player.builder.build != ""
			or not player.hands()
	):
		return
	if only == Arms.SPEAR_SET:
		only = 0
		return
	if not may_strike():
		return
	var weapon_name := wielded()
	if weapon_name == "abishai" and player.grounded and player.act == 0:
		player.deeds.unward()
		only = Arms.SPEAR_SET
		Sfx.play("abishai_draw", player.pos)
	# the thrust only answers a parry
	elif weapon_name != "abishai" and (weapon_name != "sword" or player.w.ents.now - parried_at <= Data.ARMS.after):
		attack(true, true)


## The weapon has you: neither the dash nor anything else cuts this part of a blow short, see NativeTempo.beats.
func holds_you() -> bool:
	return player.act in [Figures.LIGHT, Figures.HEAVY] and player.act_t >= beat[BOUND] and player.act_t < beat[FREE]


## The spear stays set only while you stand behind it.
func still_set() -> bool:
	return (
			player.act == 0
			and not player.gait.dashing()
			and player.grounded
			and not player.rmb
			and player.weapon == 1
			and player.hands()
			and not player.dead
			and wielded() == "abishai"
	)


func wielded() -> String:
	var arms: Feature = player.w.feature("arms")
	var held_name: String = arms.held(player.w.my_id, place)
	return held_name if held_name else arms.held(player.w.my_id, 0)


## The byte that goes with the pose.
func arm() -> int:
	return player.w.feature("arms").byte(player.w.my_id, place) if player.tools.tool() == 1 else 0


## Nothing in hand is at work, or the quick blow is far enough along for the next.
func may_strike() -> bool:
	return player.act == 0 or player.act == Figures.LIGHT and player.act_t >= beat[NEXT]


func attack(strong: bool, special := false) -> void:
	player.deeds.unward()
	_special = special
	only = STRIKE if special else 0
	var weapon_name := wielded()
	var spec: Dictionary = Data.WEAPONS[weapon_name]
	var quick := Data.ARMS.quick_fang if weapon_name == "fang" else Data.ARMS.quick
	stage = (stage + 1) % quick if not strong and blade_clock - _struck < _blow else 0
	beat = NativeTempo.beats(
			spec.num,
			4 if special else 3 if strong else stage if stage < 3 else stage + 2,
			player.w.feature("arms").tier(player.w.my_id, weapon_name)
	)
	# it spares the wind-up, so it comes no more often than a held blow
	if special:
		beat[NEXT] = maxf(beat[NEXT], float(spec.slow) + Data.ARMS.thrust_wait)
	_struck = blade_clock
	_blow = beat[NEXT] + Data.ARMS.chain
	# The one before is still being drawn: the others are told of a breath between the two, or they would see one blow
	# that never ends.
	if player.act == Figures.LIGHT:
		chain_gap = 0.07
	var me: Dictionary = player.w.ents.people.get(player.w.my_id, {})
	if me and not strong:
		player.w.figs.nat.lead(me.fig, stage)
	if me and player.anim & 31 == Figures.LIGHT and not strong:
		player.w.figs.nat.restart(me.fig)
	player.act = Figures.HEAVY if strong else Figures.LIGHT
	player.act_t = 0.0
	due = beat[LANDS]
	swung = player.pos
	pushed = beat[PUSH] <= 0.0 and not strong
	player.body_yaw = player.yaw
	Sfx.play(weapon_name + "_swing", player.pos, 1.0, 0.85 if strong else 1.0)
	if pushed and not strong:
		player.walk.lunge(beat[SPEED])


func cut(strong: bool) -> void:
	if player.dead:
		return
	var weapon_name := wielded()
	var blow := 4 if _special else 3 if strong else mini(stage, 2)
	var hits: Array = player.w.ents.cut(strong, player.yaw, weapon_name, blow)
	Net.send("attack", [strong, player.yaw, hits, player.w.ents.turned, weapon_name, blow])
	player.w.blow(player.pos, player.fwd())
	if weapon_name == "breaker":
		_ground(strong)
	if hits:
		Sfx.play(
				weapon_name + "_hit",
				player.w.terrain.at(player.p2() + Vector2(-sin(player.yaw), -cos(player.yaw)) * 1.5) + Vector3.UP
		)
	var shake := (0.05 if hits else 0.0) + (0.05 if strong else 0.0) + (0.07 if weapon_name == "breaker" else 0.0)
	player.trauma = maxf(player.trauma, shake)
	lean = -lean if absf(lean) > 0.5 else 1.0
	if hits:
		Pad.buzz(0.5, 0.9 if strong else 0.45, 0.14 if strong else 0.09)


## The head of the rock breaker comes down: the ground cracks and dust stands.
func _ground(strong: bool) -> void:
	for i in 3 if strong else 1:
		var at: Vector3 = (
				player
				.w
				.terrain
				.at(
						player.p2() + Vector2(-sin(player.yaw), -cos(player.yaw)) * (1.9 + i * 1.9)
				)
		)
		if absf(at.y - player.pos.y) > 1.5:
			return
		player.w.fx.burst("land", at)
		player.w.tv.stamp(at, player.yaw + i * 1.3, 0.9, 0.7, 0.09, 0.04)


## How you meet a blow from there: "parry" if you raised the blade just in time, "block", or "" for not at all.
func guard(from: Vector2) -> String:
	var result := met(from, player.p2(), player.yaw, player.block_t if shields() else -1.0)
	if result == "parry":
		parried_at = player.w.ents.now
	return result


func shields() -> bool:
	return player.anim & 31 == Figures.BLOCK


## up: seconds since the blade was raised, below zero while it is not.
static func met(from: Vector2, at: Vector2, yaw_: float, up: float) -> String:
	if up < 0.0 or absf(angle_difference(yaw_, atan2(-(from.x - at.x), -(from.y - at.y)))) > Data.ARMS.guard_arc:
		return ""
	return "parry" if up < Data.ARMS.parry else "block"
