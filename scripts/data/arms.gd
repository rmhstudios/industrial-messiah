## Gear, weapons with their tiers and imbuements, and what a blow does.
extends "res://scripts/data/items.gd"

## The jawbone of an ass. reach: metres. arc: the least cosine to where the striker looks. time, hit: seconds a swing takes, and until it meets anybody. out, up: m/s of a
## friend. rest: seconds until any jawbone strikes the same friend again. harm, throw: damage to a raider and metres they fly, heavy: a champion. wall:
## damage if something stands in their way. air: seconds they fly. answer: seconds a friend's machine has to say whether they parried.
const JAWBONE := {reach = 3.0, arc = 0.2, time = 0.5, hit = 0.28, out = 14.0, up = 8.0, rest = 5.0, harm = 6.0, throw = 9.0, heavy = 2.0, wall = 45.0, air = 0.5, answer = 3.0}

## Personal gear. Research shows how, then everyone makes their own at a workshop, once. It is never lost and never wears out.
const GEAR := {
	shield = {name = "Halo", tech = "shield", cost = {circuit = 10, glass = 10}, say = "Stops fast blows and shots. {shield} turns it on. Serpents hear it."},
	hooks = {name = "Shepherd's crook", say = "A serpent of the brood lets you climb on"},   # nobody researches it, see Brood
	ephod = {name = "Ephod", tech = "steelwork", cost = {onyx = 2, sapphire = 12}, say = "Protects you from bad air in the caverns"},
	jawbone = {name = "Jawbone of an ass", tech = "blade2", cost = {gear = 20, steel = 10}, say = "Sends friends and raiders flying. Press {jawbone} to take it in hand."},
}
## What the two blades of worlds from before the weapons are worth. Only for those who ask what a crew's steel is like, see `Arms`.
static func sword(has: Callable) -> float: return 2.0 if has.call("blade3") else 1.5 if has.call("blade2") else 1.0

## The weapons, see the part `arms` and docs/designs/2026-12-30-22-armoury-design.md. num: its number on the wire. gap: seconds between
## quick blows, slow: after a heavy one. quick, heavy: harm at tier 1. reach: metres. arc: the least cosine to where the striker looks. two: both hands.
## pattern: the stronghold whose first fall shows how it is made. teeth: it is cut from a serpent's tooth. Damage a second is within a tenth for all.
const WEAPONS := {   ## rows in the long form: `class` is a word of the language
	sword = {"num": 1, "name": "Sword", "top": "Flaming sword", "class": "sword", "gap": 0.34, "slow": 0.8, "quick": 18.0, "heavy": 42.0, "reach": 3.2, "arc": 0.35, "two": false},
	gideon = {"num": 2, "name": "Sword of Gideon", "class": "sword", "gap": 0.55, "slow": 0.95, "quick": 27.0, "heavy": 55.0, "reach": 3.5, "arc": 0.0, "two": true, "pattern": 6},
	abishai = {"num": 3, "name": "Spear of Abishai", "class": "spear", "gap": 0.55, "slow": 1.0, "quick": 26.5, "heavy": 46.0, "reach": 4.4, "arc": 0.75, "two": true, "pattern": 4},
	breaker = {"num": 4, "name": "Rock breaker", "class": "breaker", "gap": 0.95, "slow": 1.5, "quick": 46.0, "heavy": 80.0, "reach": 2.9, "arc": 0.35, "two": true, "pattern": 5},
	fang = {"num": 5, "name": "Rahab's Fang", "class": "dagger", "gap": 0.26, "slow": 0.6, "quick": 12.5, "heavy": 28.0, "reach": 2.2, "arc": 0.35, "two": false, "teeth": true},
}
## Tiers 1 to 5. factor: times the harm. goods: what this step costs, the first being what a new weapon costs. rank, tech: from when it can be made.
const ARM_TIERS := [
	{name = "Rough", factor = 1.0, goods = {plate = 20, gear = 5}, rank = 1},
	{name = "Tempered", factor = 1.25, goods = {plate = 15, gear = 4}, rank = 2, tech = "blade2"},
	{name = "Fireforged", factor = 1.5, goods = {steel = 12, gear = 6}, rank = 4, tech = "blade2"},
	{name = "Graven", factor = 1.75, goods = {circuit = 12, tooth = 6}, rank = 7, tech = "blade3"},
	{name = "Anointed", factor = 2.0, goods = {motor = 8, tooth = 8, seal = 3}, rank = 10, tech = "blade3"},
]
## What can be set into a weapon of tier 3, a second at tier 5. The first eight are made of spoils, the four `won` are left by the captains.
const IMBUE := {
	coal = {num = 1, name = "Coal from the altar", say = "Burns on for 4 s, past any halo", goods = {ember = 12, blade_shard = 10, seal = 1}},
	frost = {num = 2, name = "Hoary frost", say = "Each blow slows by 8%, up to 40%", goods = {shroud = 12, blade_shard = 10, seal = 1}},
	lightning = {num = 3, name = "Lightning", say = "Every fourth blow leaps to two more enemies within 6 m", goods = {quill = 12, blade_shard = 10, seal = 1}},
	water = {num = 4, name = "Living water", say = "Each enemy you defeat restores 8 health", goods = {shroud = 10, ember = 10, seal = 1}},
	bees = {num = 5, name = "Bees and honey", say = "The third blow on the same enemy stops them striking for 2 s", goods = {quill = 10, shroud = 10, seal = 2}},
	blossom = {num = 6, name = "Almond blossom", say = "A parry heals you and friends within 5 m by 6", goods = {blade_shard = 30, seal = 2}},
	gall = {num = 7, name = "Serpent gall", say = "Enemies you strike deal a quarter less damage for 5 s", goods = {bile = 20, ember = 10, seal = 1}},
	stars = {num = 8, name = "The stars in their courses", say = "A heavy blow puts a halo out", goods = {quill = 15, ember = 15, seal = 3}},
	bed = {num = 9, name = "The iron bed", say = "A heavy blow sends a wave ahead", won = true},
	step = {num = 10, name = "The delicate step", say = "The first blow after a dash strikes twice and cannot be guarded", won = true},
	eye = {num = 11, name = "The hunter's eye", say = "Each blow on the same enemy does more. You see them through walls.", won = true},
	furnace = {num = 12, name = "The first furnace", say = "Enemies you defeat burst into fire that spreads to the next", won = true},
}
## What the imbuements and the ways past a halo do, in numbers. coal: share of a blow that burns after it, burn: seconds. chill: a blow and most, chilled: seconds.
## leap: every so many blows, share of the blow, metres. water: health. swarm: blows, seconds. blossom: metres, health. gall: share left, seconds.
## shorn: seconds a halo is out. wave: share of the blow, metres. eye: more a blow and most. fury: share of the fallen one's health, metres. after: seconds after a parry
## or a dash in which the blow counts. venom: drops, within seconds, seconds they take `sick` times as much. set: metres a spear set against the ground stops at, beyond its reach.
## parry: seconds after raising the blade in which a blow is parried, guard_arc: radians to either side it is met. hold: seconds the button is held for the slow
## blow, wind: from then on others see it coming. thrust_wait: seconds a stroke of its own adds to a slow blow, chain: seconds past a blow in which the next
## follows on. lunge: m/s above a run that a blow carries you at most. quick, quick_fang: quick blows in a row before it begins anew.
const ARMS := {coal = 0.16, burn = 4.0, chill = 0.08, chill_most = 0.4, chilled = 4.0, leap = 4, leapt = 0.3, leap_far = 6.0, water = 8.0, swarm = 3, swarmed = 2.0,
	blossom = 5.0, healed = 6.0, gall = 0.75, galled = 5.0, shorn = 6.0, wave = 0.6, wave_far = 6.0, eye = 0.1, eye_most = 0.4, fury = 0.25, fury_far = 4.0,
	after = 0.5, stepped = 1.2, venom = 5, venom_in = 6.0, sick = 4.0 / 3.0, sick_for = 4.0, line = 1.2,
	parry = 0.28, guard_arc = 1.3, hold = 0.24, wind = 0.20, thrust_wait = 0.24, chain = 0.5, lunge = 1.4, quick = 3, quick_fang = 5}
const PLAYER_HP := 100.0
const LIGHT_DMG := 18.0
const HEAVY_DMG := 42.0
