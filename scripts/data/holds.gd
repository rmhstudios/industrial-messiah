## What is held against you and what lies in it: strongholds, manna works, keeps, angels, duels, banners, scrolls and trophies.
extends "res://scripts/data/raids.gd"

## Ground that is held, see the part `strongholds`. Three values in a row are for the three kinds: squatters, strongholds, keeps. Distances in metres, times in seconds.
## free: outer veins of the plateau nobody sits on, the nearest of each ore, so that the first machines go up as ever. squat: raiders on the four others, from the nearest on. fields: whose rocks a house holds.
## build: nobody builds that near a banner. wake, near: how near somebody must be for a garrison to stand there, and for it to count them. size: its share of `raid_size` at the level of the field, crew: more for each further person.
## see, creep, rest: when it notices somebody, on tiptoe, and on the day of rest. leash: how far from the banner it follows. whole: all back at their posts, then wounds are healed.
## refill: with everybody `far` away, then the fallen are replaced. back: nothing of the crew's on the ground, then it is held again. merchants: not while they camp within so many.
## reach, hold: to cut the banner. pay: what a raider there is worth of the usual. gives: what lies in the camp, by field, 0 for squatters. The first time only, times `reserve` of the crew.
## leaves: what each kind of enemy drops. share: how many of them do, a champion always. lie: until it is gone, pick: how near one walks to take it, most: at once. watch: how far from their tower watchmen go.
const HELD := {free = {ore_fe = 2, ore_cu = 1}, squat = [1, 2, 2, 3], fields = [1, 2, 3], build = 45.0, wake = [65.0, 110.0, 250.0], near = [45.0, 60.0, 60.0], size = 0.8, crew = 0.55,
	see = 26.0, creep = 12.0, rest = 10.0, leash = 45.0, whole = 10.0, far = 90.0, refill = 600.0, back = 1200.0, merchants = 60.0, reach = 3.0, hold = 3.0, pay = 0.2,
	slack = 1.5, hold_slack = 0.5,   ## for the line, to cut the banner: metres and seconds
	raid_wake = 0.6, sleep = 20.0,   ## share of `wake` while a raid is on, unless they have seen somebody. Metres beyond `wake` at which a garrison is numbers again
	post = 3.0, turn = 2.0,   ## metres from their post from which one is not back yet, and radians a second they turn towards home
	least = 2, spent = 0.4,   ## raiders at least in a stronghold made of a budget, and what is left of it when no more are picked
	champion_rank = 5, champion_budget = 6.0,   ## a champion is picked from this rank on, and only while so much budget is left
	## A house's stronghold is a fortress, see `Forts`. garrison: its guards for one person, never more than `most` (the posts). leash: how far from the banner they follow once
	## one has seen somebody. build: nobody builds nearer. wake: how near somebody must be for them to stand there, near: those so near are counted.
	fort = {garrison = 10, most = 14, leash = 45.0, build = 40.0, wake = 130.0, near = 100.0,
		own_ranks = 5.0, own_least = 0.5, own_most = 1.6,   ## how much of the house's own kinds: rank divided by own_ranks, held between the two
		unseen = 4.0, view = 0.3},   ## a late guard takes a post beyond these metres from everybody, and unseen: cosine of the angle to where one looks
	gives = [{plate = 30, gear = 10}, {steel = 90, circuit = 45}, {steel = 220, circuit = 120, motor = 30}, {steel = 300, circuit = 180, motor = 75}],
	leaves = {raider = "blade_shard", duelist = "shroud", gunner = "quill", saboteur = "ember", champion = "seal"}, share = 0.5, lie = 300.0, pick = 1.8, most = 60, watch = 60.0}

## A duel between friends, see the part `duel`. ask: metres at which one challenges, hold: seconds of {use} for it, answer: to raise the blade. ring: metres across. hp: of each, and `harm` times the plain number of the weapon, so ten quick or four heavy blows of the sword.
## ready: before blows count, kneel: after yielding. again: within so many seconds the same two meet for best of three. near: a raider or serpent within so many ends it. parried: seconds whoever was parried strikes nothing. wait: for the answer of the struck.
## The four angels in bonds, one for each keep, see the part `angels`. down: seconds it is gone once struck down. wear: seconds enemies must stand within `near` metres
## of it until then, it has no health bar. at_home: metres round its tower that it guards. every: seconds between two stones, far: how far it casts one, fall: how long
## the stone flies, ring: metres in which it throws down. again: seconds until it can stand before you once more. shows: metres. fifth: which blow burns, burn: share of a
## sword blow that goes on burning.
const ANGELS := {down = 120.0, wear = 8.0, near = 2.2, at_home = 40.0,
	og = {name = "The angel with the millstone", every = 20.0, far = 22.0, fall = 1.2, ring = 4.0, dmg = 30.0},
	agag = {name = "The angel that stood in the way", again = 180.0},
	nimrod = {name = "The angel that went before the camp", shows = 40.0},
	tubal = {name = "The angel in the flame", fifth = 5, burn = 0.8}}
const DUEL := {ask = 4.0, hold = 0.8, answer = 10.0, ring = 12.0, hp = 100.0, harm = 0.6, ready = 1.5, kneel = 4.0, again = 60.0, near = 30.0, parried = 0.8, wait = 1.5, slack = 2.5, whole = 10.0}
## The banner of a broken stronghold, see the part `bearer`. lie: seconds it lies before it is gone, time: of bearing it, on whoever. reach, hold: to take it up, slack: for the line.
const BEARER := {lie = 60.0, time = 300.0, reach = 3.0, hold = 1.0, slack = 1.0}
static var SPOILS: Array = HELD.leaves.values() + ["fang"]   ## nobody buys them in, asks for them or makes anything of them in a machine
## Scrolls in jars, see the part `scrolls`, their words in scripts/sim/riddles.gd. jars: how many lie before the treasury. rank: from which on the first riddle is known. reach: metres to open one,
## slack: for the line. near: metres from which a jar shines and hums. help: seconds after which the map shows a ring of `ring` metres in which the next one lies. room: nobody builds within that of a jar,
## hall: of the treasury. pay: talents in the treasury for each rank and one more, times the cost of the crew. relic, writ: what else lies in it. first: metres from the landing to the first jar, from least to most.
const SCROLLS := {jars = 5, rank = 2, reach = 3.0, slack = 4.0, near = 45.0, help = 1200.0, ring = 60.0, room = 2.5, hall = 6.0, pay = 4000.0, relic = "trophy_manna", writ = "fine_brass", first = Vector2(110, 320),
	edge = 960.0, clear = 12.0, apart = 60.0, more = 4.0,   ## metres: nothing lies further out to any side, from any building, from where one measures from, and beyond the flat ground round a keep
	inside = 0.85,   ## share of the ring within which its jar lies
	under = 4.0, over = 10.0,   ## metres below and above the ground of a jar from which it is opened
	ore = 2.0,   ## metres kept free round a seam of ore
	anywhere = 500.0, last = 80.0,   ## where nothing fits: at most so many metres away, and at last so many to one side
	best = 3,   ## one of so many of the best places is taken
	## What ground is fit for each kind of place. Three values in a row are for the three tries, less and less particular. bumps, drop, shallow, deep, rise, even: metres up and down.
	cliff = {bumps = [0.5, 0.9, 1.6], drop = [5.0, 3.0, 0.0]},
	lake = {far = 160.0, grow = 0.6, shallow = [2.0, 1.6, 0.6], deep = [7.0, 10.0, 30.0], bumps = [0.7, 1.5, 5.0]},   ## far: metres it is looked for at first, grow: more with each try
	grass = {nearest = 3, within = 0.8, wide = 500.0, bumps = [0.8, 1.5]},   ## nearest: deeps to pick from, within: share of a deep's radius, wide: metres round it at the last try
	keep = {nearest = 2, off = 6.0, out = 25.0, bumps = [1.0, 1.8, 4.0]},   ## nearest: keeps to pick from, off and out: metres beyond its flat ground, least and most
	cavern = {within = 0.75, bumps = [0.6, 1.2, 9.0]},   ## within: share of a hall's radius
	treasury = {far = Vector2(100, 500), wall = 7.0, rise = [4.5, 2.5, 1.0], even = [1.0, 1.6, 3.0]}}   ## far: metres away, least and most, wall: metres behind it at which the rock must rise
## Manna works, see the part `diggings`: one at the edge of each of the `fields` whose rock a house holds. It is looked for from near.x to near.y metres from the middle of that rock,
## at least `turn` radians to one side of the line to the field, on ground as flat as can be had within `level` metres. room: nobody builds within that of it.
## solid: what of a whole one nobody walks through, [x, z, metres] in its own frame, the field towards -z, as tools/blender/diggings.py builds it. wake: how near somebody must be for it and its guards to stand there. guards: their share of a camp of that field. hp: by field.
## pay: what a broken one gives, by field, times how full its store is and `reserve` of the crew. fill: seconds until the store is full again. down: seconds it stays broken,
## and after that until nobody is within `clear` metres. less: how much smaller the raids of its house are for each that is broken.
const DIGGINGS := {fields = [1, 2, 3, 4, 5, 6, 7], near = Vector2(44, 56), turn = 0.55, level = 7.0, room = 9.0, wake = 70.0, guards = 0.5,
	hp = [600.0, 800.0, 1000.0, 1300.0, 1600.0, 1900.0, 2300.0], fill = 2400.0, down = 1800.0, clear = 90.0, less = 0.15,
	solid = [[0.0, -1.4, 2.4], [-4.3, -0.5, 1.45], [4.3, -0.5, 1.45]],
	pay = {refined = [40, 70, 110, 150, 200, 260, 330], plate = [30, 40, 50, 60, 70, 80, 90], steel = [10, 20, 30, 50, 70, 90, 120]}}
## The keeps of the captains, by house, see the part `keep`. Where they stand and what stands in them is in scripts/sim/keeps.gd.
## garrison: how many for one person, the two keepers among them. crew: share more for each further person inside. keeper: his health against a champion's.
## hear, creep: metres from a door within which a chamber wakes, on foot and on tiptoe. see: how far they make out somebody to follow. sleep: metres beyond the walls
## at which all of them are numbers again. refill: seconds with nobody inside until it fills again. rise: seconds of play with nothing built until it stands again.
## Reaches are metres. hold: seconds beside the angel. margin: metres beyond the walls on which nobody builds. ask: seconds the crew has at the altar. seals: what a second
## fight costs. waking: seconds a captain takes to rise. gifts: what he leaves to each in the court, see the armoury. trophies: what goes home, once.
const KEEPS := {garrison = [16, 20, 23, 26], crew = 0.35, keeper = 1.6, pay = 0.2, hear = 6.0, creep = 2.0, see = 26.0, sleep = 30.0, refill = 600.0, rise = 1200.0,
	bond = 3.0, casket = 2.6, altar = 3.5, hold = 3.0, margin = 4.0, ask = 60.0, seals = 5, waking = 8.0,
	names = ["The king's bedchamber", "The house of veils", "The hunter's lodge", "The first forge"], captains = ["Og of Bashan", "Agag", "Nimrod", "Tubal-cain"],
	gifts = ["bed", "step", "eye", "furnace"], trophies = ["bed", "veils", "antlers", "anvil"],
	spoils = {blade_shard = 4, shroud = 4, quill = 4, ember = 4, seal = 2},
	parts = [{steel = 80, circuit = 40}, {steel = 120, circuit = 60, motor = 10}, {steel = 160, circuit = 100, motor = 25}, {steel = 220, circuit = 140, motor = 40}]}
## What beating a captain or the crooked serpent gives the crew for good, see the part `boons`. key: which of MODS, gain: what the first win adds to it or takes from it,
## say: how that is said, short: beside the map. later: how much of `gain` every further win adds on top. health: how much more of it a captain has who is called back, for each win over him.
const BOONS := {later = 0.25, health = 0.25, of = {
	og = {key = "stores", gain = 0.20, say = "Stores hold %d%% more", short = "Stores +%d%%"},
	agag = {key = "draw", gain = -0.15, say = "Everything needs %d%% less power", short = "Power need -%d%%"},
	nimrod = {key = "digging", gain = 0.10, say = "Harvesters and spires dig %d%% faster", short = "Digging +%d%%"},
	tubal = {key = "machines", gain = 0.10, say = "Machines work %d%% faster", short = "Machines +%d%%"},
	crooked = {key = "regrow", gain = 0.25, say = "Fields grow back %d%% faster", short = "Regrowth +%d%%"}}}

## What the captains, the crooked serpent and the lost treasury leave for the home: building -> which of `Keep.trophies()`, "skin" or "manna" brings it.
const TROPHIES := {trophy_bed = "bed", trophy_veils = "veils", trophy_antlers = "antlers", trophy_anvil = "anvil", trophy_skin = "skin", trophy_manna = "manna"}
