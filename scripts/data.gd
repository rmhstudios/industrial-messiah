class_name Data
extends RefCounted
## Every number that shapes the game lives here.

static var VERSION := FileAccess.get_file_as_string("res://VERSION").strip_edges()   ## the file VERSION beside project.godot, which every export carries along. A release changes nothing but that
const RESERVE := 9000000.0        ## raw spice in the planet for a solo expedition when it lands. Ranks are shares of it
const REGROW := 28800.0           ## seconds until an emptied field is full again
const STORM_GROW := 5.0           ## how much faster in a sandstorm
const STORM_WARN := 60.0           ## seconds before one in which it is seen coming
const LEGEND := 0.05              ## share of RESERVE for every step after the last rank. There is no last step
const LEGEND_DEPTH := 0.03        ## how much more the market takes for each of them
const TILE := 2.0                ## metres per build tile
const CELL := 8.0                ## metres per spice cell
const WORLD := 2048.0            ## metres, square, centred on the hub
const PLATEAU_R := 135.0         ## rock around the hub: worms cannot surface here
const TICK := 0.1
## Deep sand: far from any rock, marked on the map. A drumstake there always calls a worm.
const DEEP_R := 60.0
const DEEPS := ["The Hollow", "Long Quiet", "Swallower", "Old Mother's Bed", "Mile of Nothing"]
const DRUM_TIME := 180.0             ## seconds a drumstake runs once wound
const DRUM_CALL := 12                ## seconds of drumming until a worm answers
const WORM_TURN := 0.9; const WORM_RIDE := 21.0; const WORM_TIRE := 150.0   ## rad/s, m/s, seconds until it throws you off
## What feet can do, in metres and seconds, read by native/src/gait.rs and `Player`. A speed is never capped, only what each move adds.
const DIG_LEAVE := 1.5   ## metres: digging that was only pressed for ends when you get this far from where it began, see Settings.v.dig_press
const GAIT := {
	fall = 19.0,                                       ## the pull of the ground, `Player.G`
	friction = 6.5, stop = 2.0, accel = 11.0,          ## share of its speed a foot loses in a second; below `stop` it loses as much as there. How many times its top speed it gains in one
	crest = 1.6, crest_from = 10.0,                    ## faster than this one flies over a hill that falls away quicker than so many times the pull of the ground
	air = 5.0, sway = 0.7,                             ## in the air: how many times the top speed is gained in a second, but never more than `sway` along the wish. So only turning gains
	stray = 4.6, stray_push = 14.0, thrown = 6.0,      ## slower than `stray` there is more say in the air. How much of one there is after the palm catapult
	jump = 6.8, early = 0.10, air_jump = 6.8, edge = 0.10, ## up; how long before the feet touch a press still counts; up by the second jump, out of the air; how long past an edge there still is a jump
	slide_from = 6.0, slide_to = 4.0, slide_push = 2.0, slide_most = 11.0, slide_rest = 1.5,   ## speeds at which a slide begins and ends, what it gives once in so many seconds and up to where
	slide_rub = 1.0, slide_drag = 0.25, slide_turn = 0.9,   ## what it loses in a second: metres a second, and that share of its speed. Radians a second it can be steered
	breaths = 3, breath = 4.5,                         ## what dashes and jumps in the air are paid with, one each, and seconds until another is back
	dash = 14.7, dash_time = 0.57, air_dash = 17.0, air_time = 0.495,   ## how fast and how long on the ground and in the air, 8 m each
	dash_ease = 0.12, dash_least = 8.2, air_least = 10.0, dash_keep = 0.85, unhurt = 0.42,   ## the last part of it in which it wears off, the least speed after it from the ground and from the air, what a jump out of it keeps, how long one is unhurt
	floor = 0.70, ramp = 0.38,                         ## what of the way out of the ground points up: from here on one stands, from here on one glides, below it is a wall
	surf_from = 9.0, surf_least = 3.5, surf_push = 48.0,   ## who runs into a ramp faster than this glides up it, who is slower than that stands. The pull of the keys on it
	wall_from = 5.0, wall_time = 1.75, wall_free = 0.8, wall_top = 9.5, wall_push = 12.0,   ## speed along a wall that is needed, how long it holds, how long without falling, up to which speed the feet push and how hard
	wall_out = 5.0, wall_up = 6.8, kick = 0.5, wall_again = 0.8, reach = 0.8,   ## a jump off it. What it costs without running, but for the first of a flight. Walls that face nearly the same way (the cosine) are one. Metres to it
	vault = Vector2(0.55, 2.4), vault_time = Vector2(0.25, 0.45), vault_out = 4.0,   ## how high something is that one climbs in one go, how long that takes, the least speed after it
	climb = 3.0, climb_run = 1.6, climb_ease = 14.0,   ## m/s hand over hand, how many times that in a hurry, how soon the hands stop what one comes with
	climb_cost = 0.2, climb_haste = 0.5, climb_hold = 0.05,   ## breaths a second it takes, in a hurry, and only to hold on to what is built. Rock has holds: there one gets breath back
	climb_least = 0.5, climb_tired = 0.6,              ## the breath it takes to get hold of what is built. Without any one falls off it, and in rock has this share of the speed left
	climb_from = 0.36, climb_to = 0.5, climb_tall = 2.0, climb_catch = 2.0, climb_reach = 1.15,   ## what of the way out of rock points up at most where walking becomes climbing, and where it ends, how much higher than the feet it has to be close ahead. m/s up below which a leap ends in a grip. Metres the arms reach from one hold to the next
	wade = 0.25, wade_drag = 4.0,                      ## deeper water brakes
	brace = 0.1,                                       ## what is left of a stream's push on whoever crouches in it
}
## The same body in deep water, read by the same two.
const SWIM := {
	pace = 3.6, run = 5.0,                             ## m/s one swims, and in a hurry. Whoever is heavy or carries somebody has only the first
	drag = 1.0, stop = 2.5, stroke = 3.0,              ## share of the speed beyond that which the water takes in a second, whatever the keys say, and of the rest without a key. How many times its top speed a body gains in one
	eyes = 1.15, foot = 0.15,                          ## from the feet to the surface of whoever rests at the top, as in the flood. How much deeper than others somebody wades whose feet have found a bank
	bob = 0.8, hold = 0.3,                             ## seconds the water takes to stop a fall and turn it, for who may dive and for who is held at the top. As long it takes with whoever is too high
	float = 4.0, rise = 0.7,                           ## m/s it carries up at most after a fall, and whoever dived and does nothing
	surge = 13.0, surge_time = 0.42,                   ## a dash in the water, how fast and how long
	near = 0.2, stay = 0.25, leap = 7.5, out = 4.2,    ## metres under the top from which one leaps out, seconds one is in the water before that, how fast upwards, and the speed upwards that takes one out by itself
	head = 1.7,                                        ## water deeper than this closes over a raider, who then strikes nobody
	eye = 0.12, cross = 0.08,                          ## metres no eye comes nearer to the surface, seconds from one side of it to the other
}
## How tall a building is to someone walking into it.
const TOP := {
	airfield = 0.3,
	altar = 1.7,
	assembler = 3.1,
	bakehouse = 3.4,
	barracks = 3.6,
	beacon = 0.12,
	bed = 0.55,
	belt1 = 0.32,
	belt2 = 0.32,
	belt3 = 0.32,
	catapult = 0.35,
	cord = 4.5,
	crate = 2.1,
	derrick = 0.35,
	dock = 0.4,
	field = 0.7,
	fold = 1.3,
	garage = 8.2,
	generator = 2.4,
	grove = 3.6,
	harbour = 0.6,
	harpoon = 1.6,
	hive = 1.7,
	hoist = 1.4,
	hub = 7.0,
	jacob = 0.66,
	jetty = 0.5,
	lampstand = 2.0,
	law = 2.3,
	mast = 7.0,
	miner = 2.2,
	nest = 0.9,
	pad = 0.25,
	pillar = 2.7,
	port = 1.5,
	pot = 2.25,
	potter = 4.2,
	rack = 2.3,
	reactor = 6.0,
	refinery = 3.1,
	repair = 3.0,
	rod = 6.4,
	sandpump = 2.0,
	seine = 2.0,
	seller = 0.4,
	shack = 2.7,
	shaft = 0.5,
	shrine = 0.7,
	silo = 6.0,
	smelter = 2.6,
	solar = 1.4,
	sorter = 1.3,
	splitter = 0.5,
	statue = 3.0,
	stop = 0.34,
	study = 2.9,
	table = 0.9,
	temple = 1.0,
	tent = 2.2,
	thumper = 2.0,
	track = 0.12,
	tunnel = 1.1,
	turbine = 1.0,
	turret = 2.0,
	vineyard = 2.0,
	wall = 2.9,
	windtrap = 6.4,
	workshop = 3.1,
	worm_pen = 2.4,
}

## What of a building is in the way of a body, see scripts/client/solid.gd: the part `body` of its model, and these, which move only within their
## own shape. Rotors, arms and bows that sweep about are not.
const BODY := ["derrick/drill", "miner/drill", "thumper/ram", "turret/head", "garage/gate", "seller/shaft"]
## Materials one walks through. all: in every model. some: model/material, where it is a flower, a feather, a flag or a flame. thin: only those
## pieces of it that are as thin as a leaf.
const SOFT := {all = ["leaf", "leafcrown", "leafdark", "leafgold", "blossom", "bloom", "petal", "petalwhite", "frond", "bough", "boughrose", "halo", "flame", "water", "spice"],
	some = ["airfield/glow", "airfield/white", "dock/lilac", "dock/peach", "dock/white", "generator/glow", "mast/cloth2", "mast/hull", "mast/sail", "reactor/glow", "shack/sail", "shack/white", "statue/sail", "statue/sun", "statue/white", "turret/lilac", "turret/peach", "turret/white",
		"field/tawny", "field/duck", "field/eye", "vineyard/gut", "vineyard/hull2", "hive/hull2", "hive/lilac", "table/band"],
	thin = ["stem", "statue/lilac"]}

## Rules of the world with a switch, by the name on it. A row comes with the first feature that reads the rule. No row: no switch, no
## window, no option. tests/unit.gd reminds you.
static var RULES := {blades = "Blades", pranks = "Pranks", plagues = "Plagues", fruit_free = "Anyone may eat of the forbidden fruit"}
## What the word alone does not tell whoever decides about it. Not every rule needs one.
const RULE_HELP := {blades = "Friends may fight. Each player opts in.", pranks = "Players may carry, throw and sell each other. Anyone may opt out."}
## What all are told when the host changes a rule of the world: off, on. See Sim.rules.
const RULE_SAID := {blades = ["No more duels", "Friends may cross blades"], pranks = ["No more pranks", "Pranks are allowed"], plagues = ["No plagues will come", "Plagues may come"], fruit_free = ["Only the host may eat of the forbidden fruit", "Anyone may eat of the forbidden fruit"]}

## How hard a world is: beside the switches in `Sim.rules`, by the word chosen. usual: what every other number here was made for. raids and serpents: how
## strong they are, none: none comes by itself. manna: how much the fields hold and a rank asks for. goods: what building and research take.
const MEASURES := {
	raids = {name = "Raids", steps = {none = 0.0, weak = 0.5, usual = 1.0, strong = 1.5}},
	serpents = {name = "Serpents", steps = {none = 0.0, weak = 0.5, usual = 1.0, strong = 1.5}},
	manna = {name = "Manna for a rank", steps = {less = 0.6, usual = 1.0, more = 1.5}},
	goods = {name = "Goods to build and research", steps = {less = 0.5, usual = 1.0, more = 1.5}},
}
## How much manna a garden holds.
static func reserve(crew: int, planet: int, rules: Dictionary) -> float: return RESERVE * float(CREWS[crew].reserve) * pow(1.7, planet - 1) * measure(rules, "manna")
static func measure(rules: Dictionary, k: String) -> float: return MEASURES[k].steps[rules.get(k, "usual")]

## What a feature can turn up or down for everybody, see `Sim.mod`. 1 is as always. docs/ARCHITECTURE.md says what each one multiplies.
const MODS := ["machines", "streams", "digging", "harvesters", "strike", "sight", "market", "pace", "run", "stores", "regrow", "research", "serpent_ears", "serpents", "raids", "contracts", "heal", "wane", "sun", "halo", "flight", "build_cost", "land_heal", "dry_gift", "day", "storm", "price", "scales", "draw"]
const FOLD := 20.0                 ## seconds to come down once nobody can fly
## The host's side of the console, see Dev. slow, quick: how the world may go. mod: how much of anything in MODS. each: things in one command, most: of a kind in the world at a time. pieces: buildings and
## pieces of rooms. goods, talents: what the stores take. small, large: of a raid. tries, wait: wrong words for rcon, and seconds until the next. words, letters, line: what one command may hold. name: letters of a world's name. lines: rows of a list.
const DEV := {slow = 0.1, quick = 10.0, mod = 10.0, each = 16, most = {harvester = 24, thopter = 8, dove = 8, eagle = 4, worm = 6, enemy = 64, beast = 48}, pieces = 30000, goods = 1000000, talents = 1e12, small = 0.1, large = 5.0,
	tries = 5, wait = 60.0, words = 16, letters = 160, line = 512, name = 40, lines = 60}

## Living and withered land, 0 to 1. At `alive` all gifts of the one are there, at `dry` all of the other, at `neither` none (native/src/land.rs knows
## the limits, too). more: part of crafts that give one more. fast: how much quicker machines are on withered land. lily: what dew lilies and wind flowers gain and lose.
## field: how much sooner manna is back. heal, wither: seconds from one end to the other. grove: metres it reaches, metres of full healing, how much.
## smoke: what a machine takes from the land. clean: those that take nothing. dig: the same for harvesters, with metres. mend: health a second. pilgrims: share of them that stays on withered land.
## thorn: seconds until one more grows on every `per` streams, share of them at once, speed that is left, metres a blow reaches, how far to the side (1: straight ahead), on: metres in which it does not matter where you look, all of its stream and what a lunge carries you past it. far, blow: the host believes a blow from that far, and so many at once.
const LAND := {alive = 0.65, neither = 0.45, dry = 0.25, more = 0.06, fast = 0.12, lily = 0.20, field = 0.25, heal = 600.0, wither = 240.0,
	grove = {reach = 26.0, full = 10.0, by = 0.6}, smoke = 0.8, clean = ["windtrap", "lampstand", "bakehouse"], dig = {by = 0.9, reach = 15.0, giant = 34.0}, mend = 1.0, pilgrims = 0.5,
	thorn = {every = 240.0, per = 100.0, most = 0.06, pace = 0.5, reach = 2.6, arc = 0.2, on = 1.5, far = 8.0, blow = 3}}

## Milk and honey: what grows only on living land, see the part `farm`. tend: pieces for which one visit by hand waters it, reach: metres from its side to do that, slack: from how far
## the host believes it. bees: metres from hive to blossom, full: how many blossoms a hive needs to work its fastest, alone: how fast a field or a vineyard grows without a hive, flowers: what blossoms.
## near: metres within which players are told what is ripe, every: ticks between two such words.
const FARM := {tend = 16, reach = 4.0, slack = 12.0, bees = 20.0, full = 4, alone = 0.75, flowers = ["field", "vineyard", "grove", "solar"], near = 90.0, every = 5}
## Callings, see the part `callings`. Each: name, icon, by: what it grows with, gifts: what is opened at each of the three steps, hears: what happens (`Sim.happen`) that teaches it.
const CALLINGS := {
	smith = {name = "Smith", icon = "repair", by = "Building, raising and mending", gifts = ["mend", "thrift", "forge"]},
	shepherd = {name = "Shepherd", icon = "gear_hooks", by = "Calming and riding serpents, naming beasts, feeding pilgrims", gifts = ["calm", "lull", "scales"], hears = ["worm_ridden", "serpent_tamed", "named", "fed"]},
	watchman = {name = "Watchman", icon = "turret", by = "Defeating raiders, parrying, winning raids", gifts = ["might", "eyes", "ward"], hears = ["felled", "parry", "captain", "stronghold"]},
	scribe = {name = "Scribe", icon = "study", by = "Laying tablets, research, carving commandments", gifts = ["lay", "back", "learn"], hears = ["research", "commanded"]},
	husbandman = {name = "Farmer", icon = "field", by = "Tending what grows, and feasts", gifts = ["tend", "glean", "feast"], hears = ["feast"]},
	pilot = {name = "Pilot", icon = "harvester", by = "Driving, digging and flying", gifts = ["drive", "dig", "hull"]},
}
## What a gift is: [its number, what everybody else has, its words].
const GIFTS := {
	mend = [28.0, MEND_REACH, "Mend everything within %d m"], thrift = [0.5, 1.0, "Mending costs half"], forge = [20.0, 0.0, "Damage within %d m of you mends by itself"],
	calm = [60.0, 0.0, "Calm a serpent within %d m"], lull = [120.0, 300.0, "Calm another after %d s"], scales = [2.0, 0.0, "Each serpent you calm leaves %d scales"],
	might = [1.1, 1.0, "Strike a tenth harder"], eyes = [1.25, 1.0, "Watching eyes within 30 m of you strike a quarter harder"], ward = [0.8, 1.0, "You take a fifth less damage"],
	lay = [330.0, TABLET.reach, "Lay tablets from %d m"], back = [120.0, TABLET.back, "Take back a tablet for %d s"], learn = [0.9, 1.0, "Your research costs a tenth fewer talents"],
	tend = [8.0, FARM.reach, "Tend from %d m"], glean = [0.25, 0.0, "A harvest by hand gives a quarter more"], feast = [1.5, 1.0, "Feasts you join last 50% longer"],
	drive = [1.2, 1.0, "Your harvester drives a fifth faster"], dig = [1.2, 1.0, "It digs a fifth faster while you drive it"], hull = [0.5, 1.0, "Serpent bites do it half the damage"],
}
## steps: what has to be learned for each step. pace: how much can be learned in a minute, bank: how much of that is saved up. bed: metres from one to change. post: metres round a
## watchman. metres: driven for one point, digs: points a second for digging. hint: seconds until somebody without a calling hears of them. most: people remembered. teach: points for what happens.
const CALLING := {steps = [0.0, 80.0, 320.0], pace = 4.0, bank = 12.0, bed = 8.0, post = 30.0, metres = 150.0, digs = 0.04, hint = 30, most = 512,
	teach = {built = 1.0, raised = 0.3, worm_ridden = 5.0, serpent_tamed = 40.0, named = 4.0, fed = 3.0, felled = 1.5, parry = 0.5, captain = 12.0, stronghold = 12.0, raid_won = 10.0, research = 8.0, commanded = 4.0, feast = 6.0}}
## A feast. cost: what each guest eats, out of the stores. time: seconds it does them good, more: for every further guest, together: seconds after the last one sat down in which
## another still joins the same feast. pace: how fast they run, might: how hard they strike.
const FEAST := {cost = {bread = 2, wine = 1, honey = 1}, time = 600.0, more = 150.0, together = 60.0, pace = 1.08, might = 1.15,
	fish = 2, longer = 300.0}   ## how many fish a guest eats as well if there are any, and how many seconds longer the feast does everybody good then

## Fish in the rivers and lakes, see the part `fish`. full: how many there are in a shoal on living land, least: the share of them where the land neither lives nor withers. On withered land there are none.
## back: seconds until one fish has come back, twice that where the land does not live. near: metres from where you look to the middle of a shoal, net: how far one throws a net, wide: how far around the
## place it falls it takes fish, haul: how many at most, line: how far one casts a line, away: how far from the cork one may walk, slack: metres the host allows on top. bite: seconds until one bites where all
## are there, pull: how long it holds on. run: m/s from which feet frighten them, hear: from how far. coin: the chance of a coin in the mouth of one taken with a line, worth: talents.
const FISH := {full = 8, least = 0.4, back = 60.0, near = 4.5, net = 7.0, wide = 2.6, haul = 5, line = 17.0, away = 22.0, slack = 12.0, bite = Vector2(3.0, 8.0), pull = 1.1, run = 4.5, hear = 7.0, coin = 0.04, worth = 60.0,
	deep = {full = 3, back = 240.0, bite = Vector2(6.0, 14.0)},   ## the same for the shoals that only a boat reaches. They take no net
	## The one great fish of a garden. It has to be tired out. tire: how much of its strength a second of pulling takes, help: so much more for each friend in the boat, calm: what comes back while nobody pulls.
	## Of what a line bears a second of pulling takes pull, or tear while the fish runs, and slack gives it back. rests, runs: for how many seconds. drag: how hard it draws the boat, beside the oars.
	## leap: seconds between two times that it leaps, heard: metres from which one sees it.
	great = {full = 1, least = 1.0, back = 5400.0, bite = Vector2(8.0, 16.0), tire = 0.085, help = 0.5, calm = 0.02, pull = 0.14, tear = 0.75, slack = 0.5, rests = Vector2(2.4, 4.2), runs = Vector2(1.6, 3.0), drag = 0.45, leap = Vector2(40.0, 80.0), heard = 260.0}}
## The fishing boat. top: m/s, draft: metres of water it needs, half: from its middle to its side and to its bow. home: seconds until one that nobody is near goes back to its jetty, near: metres that
## count as near. off: metres from the edge of a jetty where it lies at most, room: metres between two that lie there. full: how many fish the crew has to land for a deed.
const BOAT := {name = "Fishing boat", say = "Two friends come along. Left alone, it goes back to its jetty.", cost = {plate = 20, wire = 30}, price = 1200.0, most = 6, hp = 160.0, top = 6.5, draft = 0.45, half = Vector2(0.8, 2.7),
	home = 120.0, near = 60.0, off = 8.0, room = 6.0, full = 153}
## A net from bank to bank. far: metres of water it crosses at most, least: at the least, full: how wide the water has to be for it to fill its fastest, apart: metres between two nets that do not take each other's
## fish, before: how far from the water it may stand.
const SEINE := {far = 40.0, least = 4.0, full = 14.0, apart = 30.0, before = 3.0}

## The flood, which ends a finished world. The ark: tiles it lies on, seats, reach: metres from its hull to climb aboard, draft: how deep it lies in the water. storeys: the goods of each.
## raft: places aboard without the first storey, most: with all of them.
const ARK := {size = Vector2i(20, 7), reach = 6.0, ramp = Vector3(12.75, 0.0, 7.0), pairs = Vector2(240.0, 40.0), draft = 1.6, seats = 8, raft = 3, most = 8,
	storeys = [{plate = 2000, frame = 400}, {glass = 1000, motor = 300}, {canned = 400, core = 100, elixir = 20}]}
## Seconds: ask: to agree on the rain, time: until the door shuts, dark, choose, hush: what comes after it, past: between two serpents that swim past. Metres: swim: how deep whoever swims
## lies in the water, stand: where whoever swims has ground under their feet again, stall: harvesters stand still in more. eyes: from the feet of whoever swims to the water. rise: [seconds, how high the water stands then]. NAN: the river's own height.
## ask: seconds the table waits for an answer, pause: until it may be asked again after a no. played, away: whoever was here for so many seconds in
## all, the last time not so many ago, has to agree on a server, see `Sim.counts`.
const FLOOD := {ask = 60.0, pause = 300.0, played = 3600.0, away = 604800.0, time = 1200.0, dark = 40.0, choose = 30.0, hush = 3.0, swim = 1.25, stand = 1.1, eyes = 1.15, stall = 1.5, past = 90.0,
	rise = [[0.0, NAN], [480.0, 3.5], [840.0, 5.0], [1080.0, 8.0], [1200.0, 84.0]]}
## How high the water stands after t seconds of rain, straight between the rows and never lower than the river.
static func flood_level(t: float, river: float) -> float:
	var l: Array = FLOOD.rise.map(func(r): return [r[0], river if is_nan(r[1]) else maxf(river, r[1])])
	for i in range(1, l.size()): if t < l[i][0]: return remap(maxf(t, 0.0), l[i - 1][0], l[i][0], l[i - 1][1], l[i][1])
	return l.back()[1]

## Buildings that do nothing by themselves, or sell what has to be learned first. Two of them would be a place aboard for nothing, so they are not offered.
const NOT_ALONE := [
	"airfield",
	"beacon",
	"belt2",
	"belt3",
	"garage",
	"harbour",
	"hive",
	"hoist",
	"jacob",
	"jetty",
	"law",
	"nest",
	"pad",
	"pillar",
	"pot",
	"rod",
	"seine",
	"shaft",
	"sorter",
	"splitter",
	"stop",
	"table",
	"temple",
	"track",
	"tunnel",
	"workshop",
]
## What a crew can promise before the ark lands, one for each garden. mods: factors for keys in `MODS`. cost, chariot: what a building and a chariot
## cost there. fields: the only ones that bear manna, all of it. roam: old serpents come by, see `ROAM`.
const COVENANTS := {
	summer = {name = "Long summer", say = "Always summer, without storms. Days last three times as long, nights as before.", season = "summer", mods = {day = 3.0, storm = 0.0}},
	narrow = {name = "The narrow way", say = "Streams cost double, chariots half", cost = {belt1 = 2.0, belt2 = 2.0, belt3 = 2.0, track = 0.5, beacon = 0.5, stop = 0.5}, chariot = 0.5},
	giants = {name = "Giants in the earth", say = "Old serpents roam from the first day. Their scales sell for double.", mods = {scales = 2.0}, roam = true},
	ear = {name = "The full ear", say = "Half as many fields, each twice as rich", fields = [0, 2, 4, 7]},
	swords = {name = "Swords into plowshares", say = "No raids. Markets pay a tenth less.", mods = {raids = 0.0, price = 0.9}},
	vine = {name = "Every man under his vine", say = "Land and fields heal twice as fast. Machines gain nothing from withered land.", mods = {land_heal = 2.0, regrow = 2.0, dry_gift = 0.0}},
	tongues = {name = "Tongues of fire", say = "Machines a fifth faster, power a third dearer", mods = {machines = 1.2, draw = 1.333}},
	first = {name = "The first garden", say = "No changes"},
}
## The year, see the part `seasons`. days: of each season. glide: seconds until the look has turned. rows: the seasons in their order, a world begins in
## the first. grow: how fast fields, vineyards and beehives grow. rush: how fast rivers carry. sun: what great sunflowers give. harvest: how many times
## a field or vineyard brings it. fuel: how fast burning bushes eat. say: what a player has to know, in the toast when it turns and in the journal.
const SEASONS := {days = 3, glide = 60.0, rows = {
	spring = {name = "Spring", grow = 1.5, rush = 1.6, say = "Fields, vineyards and beehives grow 50% faster, and rivers carry you faster"},
	summer = {name = "Summer", sun = 1.25, say = "Great sunflowers give a quarter more"},
	autumn = {name = "Autumn", harvest = 2.0, say = "Every harvest of a field or vineyard is doubled"},
	winter = {name = "Winter", grow = 0.0, fuel = 1.5, say = "Fields, vineyards and beehives rest, burning bushes burn 50% more fuel, and you can walk on frozen ponds"}}}
const YEARLY := ["", "crop", "hive", "bush"]   ## `year` in the row of a building: what the year does to it, see `yearly` in native/src/factory.rs
## Which season a day is in. Days are counted from 0, see `Sim.days`.
static func season_of(day: int) -> String: return SEASONS.rows.keys()[posmod(floori(day / float(SEASONS.days)), SEASONS.rows.size())]
## Seconds until the first one, from one to the next and that it takes to cross. Metres: from home to where it comes and goes, how near it notices
## somebody, how near to home none comes before the rank `hunts`. From then on every second one goes for whatever is loudest.
const ROAM := {first = 300.0, every = 900.0, time = 240.0, from = 300.0, near = 60.0, shy = 200.0, hunts = 6}
## The clock after dt seconds. k: how many times as long the light half of the day is.
static func day_step(clock: float, dt: float, k: float) -> float: return dt / 1440.0 / k if clock >= 0.25 and clock < 0.75 else dt / 1440.0
const VOTE_SHOWN := 6.0             ## seconds everybody may read who voted for what, before the next question
## The chronicle. dusk: the hour it is read. lines: chosen then, most: kept of a day, days: kept in all, again: days before a kind is told
## anew. cut: seconds in which a stream taken away is the cause of cold fires, horn: in which the horn is to blame for the serpent. each:
## seconds a line is read.
const CHRONICLE := {dusk = 0.75, lines = 4, most = 6, days = 60, again = 3, cut = 60.0, horn = 180.0, each = 5.0, names = 300, rows = 300}

## The plagues. level: from which rank on. Seconds: here: how long somebody must have been on, every: from one to the next, omen: how long it is seen before, last: how long
## each stays by itself. frogs: base and rank: how many, hands: at once, head: seconds on a friend's, reach: metres. streams: with goods on them, or they find nothing to sit on.
## fling: metres a jawbone reaches among them, give: to a friend's head, shore: to the water.
## locusts: wide: metres from its middle, stay: seconds in one place, speed: m/s, gives: what is left of what a flower or lily gives under them, bush: metres of its smoke, swings: that drive them, driven: times until they leave.
## from: metres it comes from, away: how far it flies off when there is no other flower to go to. lands: seconds it sits before anything drives it, by: metres within which that is somebody's doing.
## darkness: sight: metres, light: metres round a lampstand, stands: that end it, near: metres from home, reach: to light one, eyes: how far eyes and bows still see. blood: springs, wood: for each, carry: at most, price: talents, reach: metres,
## mast: metres to the trade mast. Springs lie `apart` metres from each other, `deep` under the water and no more than `span` from home.
const PLAGUE := {names = {frogs = "frogs", locusts = "locusts", darkness = "thick darkness", blood = "blood"}, level = 4, here = 600.0, every = Vector2(4800, 6600), omen = 60.0,
	frogs = {last = 600.0, base = 6, rank = 2, most = 40, hands = 4, head = 60.0, reach = 4.0, streams = 10, fling = 3.0, give = 3.0, shore = 3.0},
	locusts = {last = 480.0, wide = 20.0, stay = 40.0, speed = 10.0, gives = 0.1, bush = 25.0, swings = 4, driven = 3, from = 150.0, away = 75.0, lands = 5.0, by = 25.0},
	darkness = {last = 360.0, sight = 9.0, light = 14.0, stands = 7, near = 60.0, reach = 4.0, eyes = 0.5},
	blood = {last = 600.0, springs = 3, wood = 10, carry = 30, price = 600.0, reach = 6.0, mast = 8.0, apart = 25.0, deep = 0.3, span = 700.0}}

## Signs and wonders. Each is offered for at the altar, and then called by anybody wherever they stand, at most once a day. cost: for one alone, times `CREWS.cost`. last: seconds.
## waters: a road through a river. shore: metres to the bank from whoever calls, long: to the other one at most, wide: from its middle to a wall. rock: ahead: metres before their feet, room: that nobody
## builds in, near: within which it heals, mend: health a second it gives there. cloud: wide: metres around whoever leads it, speed: m/s it follows at most, loud: what is louder than that is heard through it.
const WONDERS := {
	waters = {name = "Part the waters", cost = {glass = 40, canned = 10}, last = 60.0, shore = 8.0, long = 90.0, wide = 4.0, slack = 8.0},
	sun = {name = "The sun stands still", cost = {canned = 60, refined = 200}, last = 240.0},
	rock = {name = "Water from the rock", cost = {glass = 20, steel = 20}, last = 1440.0, ahead = 3.5, room = 2.0, near = 9.0, mend = 4.0, steep = 1.2, slack = 8.0},
	cloud = {name = "Pillar of cloud", cost = {canned = 30, fuel = 60}, last = 480.0, wide = 25.0, speed = 24.0, loud = 20.0}}

## The scapegoat. lost: buildings destroyed within `within` seconds that are a disaster. Seconds: vote, time: how long horns stay at most.
## near: metres from which raiders want whoever wears them. ward: what is left of a wound, might: what a blow is multiplied with.
const GOAT := {ask = "Who shall bear the blame?", lost = 8, within = 120.0, vote = 30.0, time = 3600.0, near = 45.0, ward = 0.75, might = 1.25, rest = 300.0, gather = 20.0}

## The beasts of the field. most: wild ones at once, all within `near` metres of somebody. alive: how much life the land they come to has. shy: metres
## they keep from machines and rooms. first: how far off they come. gone, hear: metres from everybody at which one is gone, and within which players
## are told of it. name, tame: metres. name_time: seconds to find a name. tame_time: seconds on the knees. price: raw manna.
## quiet: how near somebody may come who walks. flight: seconds they run. stroll, haste: m/s, wild and at leisure, and the most a tame one does.
## foot: no wild one sets its foot on land with less life. bare: where there is less than that, one is gone after bare_time seconds, if nobody is
## within `lost` metres. lost, stuck: metres from its person, or seconds without getting nearer, after which a tame one is put beside them.
## sits: metres from them at which it stops, and from which it gets up again. night: when they lie down and get up, share of the day. steep: metres up for a metre along that no wild one goes.
## As long as no kind has a name one of them comes to somebody by itself: after first_comes seconds, and again seconds after they went away from the one before, lets metres
## off. meets: how near it comes.
const HERD := {most = 28, near = 220.0, alive = 0.6, shy = 12.0, first = Vector2(90, 190), gone = 260.0, hear = 250.0, name = 7.0, name_time = 40.0, tame = 4.0, tame_time = 3.0, price = 5,
	quiet = 2.0, flight = 5.0, stroll = 1.2, haste = 12.5, foot = 0.45, bare = 0.5, bare_time = 60.0, lost = 60.0, stuck = 3.0, first_comes = 60.0, again = 90.0, meets = 4.0, lets = 14.0, sits = Vector2(3.0, 3.8), night = Vector2(0.80, 0.24), steep = 1.0}
## The order is the number on the wire. group: how many. run: m/s. say: told once when it is tamed, with the given name put in.
const BEASTS := {
	lamb = {group = [3, 5], run = 7.0, say = "%s follows you. Rest beside it to mend."},
	hart = {group = [2, 4], run = 11.0, say = "%s follows you. You run faster beside it."},
	fox = {group = [1, 2], run = 9.0, say = "%s follows you. On open land it finds things."},
	hare = {group = [2, 4], run = 10.0, say = "%%s follows you. It hears raids %d s early." % HELPS.hare},
	dove = {group = [3, 5], run = 11.0, say = "%s follows you. Kneel, and it shows you manna."},
	raven = {group = [1, 3], run = 11.0, say = "%s follows you. It cries before a serpent rises."},
	ass = {group = [1, 3], run = 7.0, say = "%%s follows you. It carries %d for you." % HELPS.ass},
	lion = {group = [1, 2], run = 9.0, say = "%s follows you. Raiders flinch at it."}}
## Metres from which they run: somebody who runs, a machine at work or in the air, a serpent, a raider, a blow, the hull of a crawler that stands.
const FEARS := {run = 14.0, wheels = 30.0, worm = 60.0, raider = 20.0, blow = 6.0, hull = 3.0}
## What a tame one does for its person. Metres and seconds. bed: how far from their bed it still goes to lie there. ass: how many items it carries.
## hare: how long before a raid it hears it. gear: worth 150 talents, as much as a serpent scale. rank, luck: from when on and how often the fox has
## that and not ore.
const HELPS := {bed = 40.0, ass = 60, hare = 60.0, hart = {near = 12.0, pace = 1.12}, lamb = {near = 4.0, mend = 3.0}, lion = {reach = 8.0, near = 12.0, every = 4.0},
	dove = {reach = 150.0, stay = 6.0, every = 10.0}, raven = {near = 120.0, before = 8.0},
	fox = {every = 300.0, away = 8.0, ahead = 25.0, stay = 3.0, ore = 3, gear = 19, rank = 2, luck = 0.15}}
## What native/src/herd.rs is given of these two.
static func herd_nums() -> PackedFloat32Array:
	var r := PackedFloat32Array([HERD.most, HERD.alive, HERD.shy, HERD.first.x, HERD.first.y, HERD.gone, HERD.quiet, HERD.flight, HERD.stroll, HERD.haste, HERD.foot, HERD.bare, HERD.bare_time,
		HERD.lost, HERD.stuck, HERD.sits.x, HERD.sits.y, HERD.night.x, HERD.night.y, HERD.steep, HERD.first_comes, HERD.again, HERD.meets, HERD.lets]); for k in BEASTS: var d: Dictionary = BEASTS[k]; r.append_array([d.group[0], d.group[1], d.run])
	return r

## The forbidden fruit. Metres: nearest and farthest from home, half the side of the ground nobody may build on, how near you must be to eat.
## Seconds: how long to hold, how long a curse lasts. `most`: how often a gift can be had. Gifts add up, a curse multiplies what it names in `MODS`.
## `never`: pairs that would only undo each other. `hulls`: half the width and length of what may be parked where it would grow.
const FRUIT := {away = 16.0, far = 90.0, room = 7.0, reach = 9.0, hold = 1.5, curse = 1200.0, most = 2,
	hulls = {harvester = Vector2(3.5, 6.5), wreck = Vector2(3.5, 6.5), thopter = Vector2(6, 6), dove = Vector2(2.5, 3.5), eagle = Vector2(3.5, 5.5), airlifter = AIRLIFTER.half, boat = Vector2(1.0, 3.0)},
	gifts = {
		fruitfulness = {name = "Fruitfulness", say = "Machines %d%% faster", key = "machines", gain = 0.03},
		abundance = {name = "Abundance", say = "Harvesters and spires dig %d%% faster", key = "digging", gain = 0.02},
		dominion = {name = "Dominion", say = "Eyes, bows and watchmen strike %d%% harder", key = "strike", gain = 0.15},
		discernment = {name = "Discernment", say = "The market takes %d%% more before prices fall", key = "market", gain = 0.01},
		lightness = {name = "Lightness", say = "Everybody walks and runs %d%% faster", key = "pace", gain = 0.06},
		increase = {name = "Increase", say = "Stores hold %d%% more", key = "stores", gain = 0.20},
		husbandry = {name = "Husbandry", say = "Fields grow back %d%% faster", key = "regrow", gain = 0.15},
		understanding = {name = "Understanding", say = "Research costs %d%% fewer talents", key = "research", gain = -0.02}},
	curses = {
		thorns = {name = "Thorns and thistles", say = "Machines a quarter slower", mods = {machines = 0.75}},
		sweat = {name = "Sweat of thy face", say = "Nobody can run", mods = {run = 0.0}},
		enmity = {name = "Enmity", say = "Serpents hear twice as well", mods = {serpent_ears = 2.0}},
		nakedness = {name = "Nakedness", say = "No halo works", mods = {halo = 0.0}},
		dust = {name = "Dust", say = "Harvesters a third slower", mods = {harvesters = 0.667}},
		exile = {name = "Exile", say = "Nobody can fly", mods = {flight = 0.0}},
		toil = {name = "Toil", say = "Building costs 50% more", mods = {build_cost = 1.5}},
		shame = {name = "Shame", say = "Robes turn to fig leaves", mods = {}}},
	never = [["fruitfulness", "thorns"], ["abundance", "dust"], ["lightness", "sweat"]]}

## The seventh day. every: days from one to the next. clock, till: the hours between which the crew is asked. Seconds: ask to answer, rest. bless: how much faster
## machines run until the next one, for whoever rested to the end. late: with fewer seconds left nobody asks any more whether to work on.
const SABBATH := {every = 7, clock = 0.27, till = 0.75, ask = 60.0, rest = 300.0, bless = 1.08, late = 15.0}
## The commandments, see the part `law`. most: on both tables. hold: seconds one is at least kept once it applies, so that nothing flutters. top: the largest amount it may name. ask: what is
## offered at first. rest: machines that may be told to rest, as many of them are called. many: goods that are counted, all others are weighed ("wire is", but "plates are"). fed: machines that are never stopped: what lives in them would break out.
const LAW := {most = 10, hold = 10.0, top = 1000000, ask = 500, fed = ["worm_pen"],
	rest = {smelter = "refiner's fires", assembler = "craftsmen's halls", refinery = "refineries", miner = "ore miners", sandpump = "whelk pumps", windtrap = "dew lilies", derrick = "manna spires", seller = "Towers of Babel"},
	many = {plate = "iron plates", gear = "gearsets", circuit = "circuits", canned = "pots of manna", motor = "motors", frame = "heavy frames", tooth = "serpent scales", core = "logic cores", brass = "brass fittings", goldwork = "gold fittings"}}
## The games of that day. Seconds: call to come together, soon when everybody has, set to stand in place, cover to hide, most a game may last. Metres: ring how far
## out the gates lie at least, wide a gate's half, from and to how large the ring of the derby is and how small it gets in `over` seconds,
## start where they stand in it, reach how near two harvesters push, area how far from home one may hide, for `out` seconds more. foes: who
## drives when somebody is alone. back: how much of a blow springs back, heavy: weight with the drum lowered, loose: seconds without grip after one.
## near: metres from a gate that the host still believes, last: seconds the others have after the first is home, wait: at most, for whoever the
## line cut off. agree: the same metres for a find, apart: how fast two may have run from each other since, in m/s.
## see, look, touch: how near a seeker finds somebody, for how long they look, and how near without looking. least: players. size: of a young serpent.
## The contest: apart between the two bases, take and home how near a banner is taken and brought, wins points that end it, slack and pace (m/s) what the host
## allows beyond that for somebody who has walked on.
const GAMES := {call = 20.0, soon = 3.0, set = 3.0,
	race = {name = "Serpent race", gates = 8, ring = 150.0, wide = 14.0, near = 40.0, last = 1.0, wait = 10.0, most = 150.0, size = 0.6},
	derby = {name = "Harvester derby", from = 45.0, to = 15.0, over = 90.0, most = 150.0, foes = 3, start = 0.7, reach = 5.6, back = 0.3, heavy = 1.6, loose = 0.8},
	hide = {name = "Hide and seek", cover = 25.0, most = 180.0, area = 60.0, out = 5.0, see = 5.0, look = 0.7, touch = 1.2, least = 2, agree = 8.0, apart = 12.0},
	contest = {name = "Contest of houses", least = 2, most = 240.0, apart = 44.0, wins = 3, take = 2.0, home = 3.0, slack = 4.0, pace = 10.0}}
const LENT := ["young", "lent"]   ## `sub` of the serpents and harvesters of a game: nobody owns them, and no other rule sees them

## A friend on the shoulder. reach: metres to lift from. pace: times the carrier's walk. kicks, most: what frees them, presses or seconds. rest: seconds until
## anybody may lift them again after the first prank, twice as long after each one that follows, longest at most, until they had forgive seconds of peace. throw: m/s ahead and up. silver, again: talents for a friend, and seconds until the same one is worth any. gone, height, fall:
## seconds until they fall from the sky, metres they fall, and seconds that takes. tower: metres from it that still count.
## blame: seconds a throw is remembered for the sale. spit: m/s up at a
## machine's mouth. stand: seconds in a stream before one can stand up. dry: seconds after such a mouth in which no stream takes them.
const CARRY := {reach = 2.2, pace = 0.7, help = 0.85, kicks = 6, most = 8.0, rest = 6.0, longest = 96.0, forgive = 60.0, throw = Vector2(11, 6), silver = 20, again = 120.0, gone = 3.0, height = 60.0, fall = 2.5, tower = 6.0, blame = 120.0, spit = 5.0, stand = 0.5, dry = 2.0}
## What somebody who was not here is told, see the part `away`. least: seconds of world time they were gone at the least. sat: seconds after coming in which going again changes nothing.
## people: records that are kept. techs, kinds, giants, by (names): entries of one record, n: the highest count. deeds: shown behind a name. worth: what one of a deed weighs when names are sorted.
const AWAY := {least = 600.0, sat = 60.0, people = 32, techs = 40, kinds = 24, giants = 4, by = 16, n = 1000000, deeds = 4, worth = {built = 1.0, felled = 3.0, slain = 25.0, found = 20.0, raised = 8.0, sold = 0.01, fell = 0.5}}
## A light where somebody points. life: seconds it stands, most: that many in `per` seconds, reach: metres, never more than one sees.
const BECKON := {life = 8.0, most = 3, per = 10.0, reach = 300.0}
## The wheel of signs, in its order, clockwise from the top. time: seconds each lasts, 0: until you move. The same as `LASTS` in figures.rs,
## and no more than a clip of the crowd holds. reach: how far the mouse goes to choose, and how far it must have gone.
const GESTURES := {names = ["Wave", "Nod", "Bow", "Cheer", "Beckon", "Sit"], time = [1.9, 1.4, 1.9, 1.8, 1.8, 0.0], reach = 100.0, least = 28.0}
## The jawbone of an ass. reach: metres. arc: the least cosine to where the striker looks. time, hit: seconds a swing takes, and until it meets anybody. out, up: m/s of a
## friend. rest: seconds until any jawbone strikes the same friend again. harm, throw: damage to a raider and metres they fly, heavy: a champion. wall:
## damage if something stands in their way. air: seconds they fly. answer: seconds a friend's machine has to say whether they parried.
const JAWBONE := {reach = 3.0, arc = 0.2, time = 0.5, hit = 0.28, out = 14.0, up = 8.0, rest = 5.0, harm = 6.0, throw = 9.0, heavy = 2.0, wall = 45.0, air = 0.5, answer = 3.0}
## Golden bells. cost: what gives `most` of them. pin: metres from behind a friend, back: the least cosine between the way they look and the way to them. hear: metres at
## which people hear them. noise: how loud they are to serpents. time: seconds until they fall off, call: seconds of steps on open ground that bring a serpent, kneel: seconds on the knees that take them off.
## spare: health a serpent leaves whoever wears them.
const BELLS := {cost = {plate = 2}, most = 3, pin = 1.6, back = 0.3, hear = 40.0, noise = 8.0, time = 180.0, call = 90.0, kneel = 2.0, spare = 25.0}
## In the belly of a serpent. time: seconds until it lets go by itself. slow: its pace meanwhile, near: metres it strays from where it swallowed. harm: damage
## that frees them, horn: metres at which a ram's horn does, kneel: seconds its rider kneels for it. cough: m/s at which they fly out. seat, places: the first seat
## in there and how many. blow: seconds between blows on the wall. grace: seconds afterwards in which no serpent hurts them. slime: seconds it clings to them, drip: and drips from them. deep: metres under the ground at which a player's machine builds the belly.
const JONAH := {time = 50.0, slow = 0.5, near = 90.0, harm = 80.0, horn = 60.0, kneel = 2.0, cough = 12.0, seat = 100, places = 8, blow = 0.5, grace = 4.0, slime = 20.0, drip = 12.0, deep = 14.0}
## The tent in the field, see the part `tent`. All in metres. reach: from its side to whoever makes it theirs. rises: a serpent that comes up so near
## flattens it, passes: so near does a rogue one that only goes by. raiders: a party that comes so near goes for it.
const TENT := {reach = 6.0, rises = 16.0, passes = 7.0, raiders = 45.0}
## Whoever falls beside a friend. soon: seconds until they are up in their bed if nobody can come, and until a serpent lets go of everybody when all are swallowed, wait: if somebody can. bed, home: metres from a bed and from the
## cottage where they are called forth. kneel, here: seconds a friend kneels for that, and to raise them where they fell. reach: metres from the body, clear: no enemy
## may stand so near it. hp, hp_here, share: health they rise with, and what is left of the pack where they fell. linen: seconds they wear it. offer: seconds until waking
## is offered, or a key meant for the fight would give up the body. How fast somebody carries them: CARRY.help. slack: metres the host allows for the line.
const LAZARUS := {soon = 8.0, wait = 120.0, bed = 8.0, home = 14.0, kneel = 2.0, here = 10.0, reach = 2.2, clear = 12.0, hp = 60.0, hp_here = 25.0, share = 0.5, linen = 60.0, offer = 1.0, slack = 1.5}

## What the Behemoth carries on its back. A name without a building is not offered.
const DECK_MAY := ["panel", "window", "door", "roof", "bed", "rack", "crate", "lampstand", "turret", "repair", "wall", "mast"]
## Friends ride along on everything that moves, and live on the back of the Behemoth. seats: how many places each has, by `sub` for the giants, else by kind.
## near: metres from its side, flank: metres from the third ring of a serpent, slow: m/s above which nobody gets onto one, held_back: m/s when its rider holds it back.
## high: metres up in the air from where nobody gets onto something. whip, whip_t: rad/s and seconds of a turn that shakes the last one off, off, up: m/s to the side and upwards at which they fly, rest: seconds until the next.
## below: metres under a seat that a blade still reaches. pieces: how many the back bears. loss: what is left of their price when the Behemoth falls.
## unload: pieces a second from each chest to the stores while it stands at home. mend: health a second it gets from its own balms, however many.
## Metres up there: reach, arm: to what one builds or takes down, as their own machine and as the host sees it, touch, hand: the same to a bed, a chest, shelves or the mast.
## Metres the host allows: slack, climb: more than near and flank on a slow line, stairs, lag: from where they get onto the deck, on a good line and a slow one, leap: from its side where they get off.
## late: seconds after they got off in which a place on the deck does not count as getting on.
const VILLAGE := {seats = {harvester = 3, boat = 2, thopter = 2, eagle = 1, airlifter = 3, worm = 4, leviathan = 6}, near = 5.0, high = 3.0, flank = 14.0, slow = 12.0, held_back = 9.0, whip = 0.8, whip_t = 2.0, off = 14.0, up = 7.0, rest = 3.0, below = 8.0, pieces = 60, loss = 0.5, unload = 20, mend = 10.0,
	reach = 14.0, arm = 22.0, touch = 8.0, hand = 10.0, slack = 15.0, climb = 60.0, stairs = 12.0, lag = 25.0, leap = 40.0, late = 0.5}

## What a world counts for. Every one begins as the first, and becomes the second for good once somebody else has played in it for `FLOOD.played`, see
## `Sim.grow`. More hands work faster, so the garden is bigger, research costs more and raids hit harder.
const MAX_PLAYERS := 8
const CREWS := [
	{name = "Alone", players = 1, reserve = 1.0, cost = 1.0, raid = 1.0, fleet = 10},
	{name = "Together", players = 4, reserve = 2.0, cost = 2.0, raid = 1.9, fleet = 26},
	{name = "Small crew", players = 3, reserve = 1.75, cost = 1.9, raid = 1.5, fleet = 16},   # this and the next: only in saves from 0.1.0
	{name = "Full crew", players = 8, reserve = 2.6, cost = 3.8, raid = 2.4, fleet = 26},
]

## The guild ship only really wants spice: machine parts have shallow markets on purpose.
## value = base market price. depth = units sold before the price has dropped by ~63 %.
const ITEMS := {
	raw_spice = {name = "Raw manna", value = 2.0, depth = 1500.0, color = Color("f2a25c"), stack = 200},
	ore_fe = {name = "Iron ore", value = 0.5, depth = 300.0, color = Color("c98a7c"), stack = 200},
	ore_cu = {name = "Copper ore", value = 0.5, depth = 300.0, color = Color("6cc2a4"), stack = 200},
	sand = {name = "White sand", value = 0.2, depth = 300.0, color = Color("f4e0b0"), stack = 200},
	water = {name = "Water", value = 0.8, depth = 300.0, color = Color("6cc0f0"), stack = 200},
	plate = {name = "Iron plate", value = 2.5, depth = 160.0, color = Color("b8bfd6"), stack = 200},
	wire = {name = "Copper wire", value = 1.8, depth = 160.0, color = Color("e88e6e"), stack = 200},
	glass = {name = "Glass", value = 2.0, depth = 160.0, color = Color("c8f0ea"), stack = 200},
	refined = {name = "Refined manna", value = 11.0, depth = 1400.0, color = Color("ffd45a"), stack = 200},
	residue = {name = "Manna residue", value = 0.3, depth = 300.0, color = Color("8e6ca6"), stack = 200},
	fuel = {name = "Manna fuel", value = 3.0, depth = 200.0, color = Color("c8d848"), stack = 200},
	gear = {name = "Gearset", value = 8.0, depth = 140.0, color = Color("a6a9c8"), stack = 100},
	circuit = {name = "Circuit", value = 14.0, depth = 140.0, color = Color("5fc083"), stack = 100},
	steel = {name = "Fireforged steel", value = 11.0, depth = 140.0, color = Color("7c8db4"), stack = 100},
	canned = {name = "Pot of manna", value = 30.0, depth = 1100.0, color = Color("f7b26a"), stack = 100},
	feed = {name = "Serpent feed", value = 4.0, depth = 200.0, color = Color("a8c268"), stack = 200},
	motor = {name = "Motor", value = 46.0, depth = 80.0, color = Color("6f9ad2"), stack = 50},
	frame = {name = "Heavy frame", value = 88.0, depth = 70.0, color = Color("8b94bc"), stack = 50},
	bile = {name = "Serpent gall", value = 40.0, depth = 160.0, color = Color("5a86f0"), stack = 100},
	tooth = {name = "Serpent scale", value = 150.0, depth = 60.0, color = Color("fff2d8"), stack = 50},
	core = {name = "Logic core", value = 190.0, depth = 90.0, color = Color("b07ae6"), stack = 50},
	essence = {name = "Manna essence", value = 135.0, depth = 700.0, color = Color("ff7f6e"), stack = 50},
	elixir = {name = "Living water", value = 950.0, depth = 260.0, color = Color("5ad6ff"), stack = 20},
	brass = {name = "Brass fittings", value = 19.0, depth = 100.0, color = Color("d9a441"), stack = 100},       ## what a tier II is made with, and of these the next, see Tiers
	goldwork = {name = "Gold fittings", value = 110.0, depth = 60.0, color = Color("ffcf3f"), stack = 50},
	cunning = {name = "Cunning work", value = 570.0, depth = 50.0, color = Color("fff0b8"), stack = 20},
	blade_shard = {name = "Broken blade", value = 1.0, depth = 100.0, color = Color("d9dee8"), stack = 100},   # from here on what fallen enemies leave, see HELD.leaves
	shroud = {name = "Shroud", value = 2.0, depth = 100.0, color = Color("8f7fb8"), stack = 100},
	quill = {name = "Black quill", value = 2.0, depth = 100.0, color = Color("4a4666"), stack = 100},
	ember = {name = "Live ember", value = 3.0, depth = 100.0, color = Color("ff8a3c"), stack = 100},
	seal = {name = "Seal of wrath", value = 10.0, depth = 50.0, color = Color("c8304a"), stack = 50},
	fang = {name = "Serpent's tooth", value = 10.0, depth = 30.0, color = Color("efe6d0"), stack = 20},   # one from every grown serpent that is put to flight, for Rahab's Fang
	wheat = {name = "Wheat", value = 0.8, depth = 300.0, color = Color("f0c850"), stack = 200},
	grape = {name = "Grapes", value = 1.2, depth = 300.0, color = Color("8a5ac8"), stack = 200},
	honey = {name = "Honey", value = 7.0, depth = 150.0, color = Color("ffb020"), stack = 100},
	milk = {name = "Milk", value = 5.0, depth = 150.0, color = Color("fff8ea"), stack = 100},
	bread = {name = "Bread", value = 5.0, depth = 180.0, color = Color("d89a58"), stack = 100},
	wine = {name = "Wine", value = 12.0, depth = 180.0, color = Color("b03a68"), stack = 100},
	cake = {name = "Honey cake", value = 32.0, depth = 180.0, color = Color("f4b866"), stack = 100},
	sapphire = {name = "Sapphire", value = 30.0, depth = 80.0, color = Color("2f5fe0"), stack = 100, hard = 0.2},   # hard: how much of the usual ore a miner or a hand gets out of a vein of it
	onyx = {name = "Onyx", value = 42.0, depth = 60.0, color = Color("3a3350"), stack = 100, hard = 0.2},
	fish = {name = "Fish", value = 5.0, depth = 200.0, color = Color("8fb4d8"), stack = 100},
	deepfish = {name = "Fish of the deep", value = 45.0, depth = 60.0, color = Color("d8a53a"), stack = 100},
	greatfish = {name = "The great fish", value = 8000.0, depth = 4.0, color = Color("3f6f8f"), stack = 1},
}

## time in seconds for one craft at speed 1.
const RECIPES := {
	plate = {machine = "smelter", time = 2.0, input = {ore_fe = 2}, output = {plate = 1}},
	wire = {machine = "smelter", time = 2.0, input = {ore_cu = 1}, output = {wire = 1}},
	glass = {machine = "smelter", time = 3.0, input = {sand = 2}, output = {glass = 1}, tech = "glasswork"},
	steel = {machine = "smelter", time = 4.0, input = {plate = 2, residue = 1}, output = {steel = 1}, tech = "steelwork"},
	refined = {machine = "refinery", time = 2.0, input = {raw_spice = 3}, output = {refined = 1, residue = 1}},
	fuel = {machine = "refinery", time = 3.0, input = {residue = 2, water = 1}, output = {fuel = 1}, tech = "fuel"},
	feed = {machine = "refinery", time = 3.0, input = {residue = 2, water = 2}, output = {feed = 1}, tech = "worm_pens"},
	essence = {machine = "refinery", time = 6.0, input = {refined = 4, bile = 1, glass = 1}, output = {essence = 1}, tech = "essence"},
	elixir = {machine = "refinery", time = 15.0, input = {essence = 3, tooth = 1, core = 1}, output = {elixir = 1}, tech = "elixir"},
	gear = {machine = "assembler", time = 3.0, input = {plate = 2}, output = {gear = 1}},
	circuit = {machine = "assembler", time = 4.0, input = {wire = 3, glass = 1}, output = {circuit = 1}, tech = "electronics"},
	canned = {machine = "assembler", time = 3.0, input = {refined = 2, plate = 1}, output = {canned = 1}, tech = "canning"},
	motor = {machine = "assembler", time = 6.0, input = {gear = 2, wire = 4, steel = 1}, output = {motor = 1}, tech = "motors"},
	frame = {machine = "assembler", time = 10.0, input = {steel = 4, gear = 3}, output = {frame = 1}, tech = "frames"},
	core = {machine = "assembler", time = 12.0, input = {circuit = 5, refined = 3, motor = 1}, output = {core = 1}, tech = "logic"},
	brass = {machine = "assembler", time = 12, input = {steel = 1, wire = 3}, output = {brass = 1}, tech = "steelwork"},
	goldwork = {machine = "assembler", time = 60, input = {brass = 3, motor = 1}, output = {goldwork = 1}, tech = "frames"},
	cunning = {machine = "assembler", time = 180, input = {goldwork = 2, core = 1, essence = 1}, output = {cunning = 1}, tech = "logic"},
	bile = {machine = "worm_pen", time = 6.0, input = {feed = 2}, output = {bile = 1}, tech = "worm_pens"},
	tooth = {machine = "worm_pen", time = 24.0, input = {feed = 10, water = 4}, output = {tooth = 1}, tech = "worm_teeth"},
	# Writings: another way to what is made already, never a better one. `of`: the usual recipe. `writ`: its own name, under which it is kept in `techs`
	# once it is found. `field`: whose stronghold holds it, or whose rank asks for it at the scriptorium. keep: a captain's keep holds it. See the part `writings`.
	cast_gear = {machine = "smelter", time = 5.0, input = {steel = 1}, output = {gear = 2}, writ = "cast_gear", of = "gear", field = 1, name = "Cast gearsets"},
	iron_wire = {machine = "smelter", time = 3.0, input = {ore_fe = 2}, output = {wire = 1}, writ = "iron_wire", of = "wire", field = 2, name = "Iron wire"},
	ore_steel = {machine = "smelter", time = 6.0, input = {ore_fe = 5, fuel = 1}, output = {steel = 2}, writ = "ore_steel", of = "steel", field = 3, name = "Steel from the ore"},
	mind_motor = {machine = "assembler", time = 5.0, input = {circuit = 1, steel = 1, gear = 1}, output = {motor = 1}, writ = "mind_motor", of = "motor", field = 4, keep = true, name = "Motors with a mind"},
	veiled_circuit = {machine = "assembler", time = 5.0, input = {glass = 2, plate = 1}, output = {circuit = 1}, writ = "veiled_circuit", of = "circuit", field = 5, keep = true, name = "Veiled circuits"},
	hunt_feed = {machine = "refinery", time = 3.0, input = {canned = 1}, output = {feed = 12}, writ = "hunt_feed", of = "feed", field = 6, keep = true, name = "Feed of the hunt"},
	forged_frame = {machine = "smelter", time = 12.0, input = {steel = 6, fuel = 2}, output = {frame = 1}, writ = "forged_frame", of = "frame", field = 7, keep = true, name = "Forged frames"},
	fire_core = {machine = "assembler", time = 10.0, input = {circuit = 3, essence = 1}, output = {core = 1}, writ = "fire_core", of = "core", field = 7, keep = true, name = "Cores of fire"},
	# lost: nobody teaches it, it lies in the treasury of the scrolls. More ore than the usual way, for no steel, no wire and no hall.
	fine_brass = {machine = "smelter", time = 14.0, input = {ore_cu = 12, fuel = 2}, output = {brass = 1}, writ = "fine_brass", of = "brass", lost = true, name = "Fine copper"},   # Ezra 8:27
	wheat = {machine = "field", time = 30.0, input = {water = 2}, output = {wheat = 4}, tech = "fields"},
	grape = {machine = "vineyard", time = 30.0, input = {water = 3}, output = {grape = 4}, tech = "vines"},
	honey = {machine = "hive", time = 20.0, input = {}, output = {honey = 1}, tech = "vines"},
	fish = {machine = "seine", time = 12.0, input = {}, output = {fish = 1}, tech = "seines"},
	milk = {machine = "fold", time = 20.0, input = {wheat = 2, water = 2}, output = {milk = 2}, tech = "flocks"},
	bread = {machine = "bakehouse", time = 4.0, input = {wheat = 2, water = 1}, output = {bread = 1}, tech = "fields"},
	wine = {machine = "bakehouse", time = 8.0, input = {grape = 4}, output = {wine = 1}, tech = "vines"},
	cake = {machine = "bakehouse", time = 10.0, input = {bread = 1, honey = 1, milk = 1}, output = {cake = 1}, tech = "flocks"},
}
## What a writing costs where it is learned at the scriptorium, by its field: talents and goods, scaled to the crew as research is.
const WRITING_PRICES := [{}, {cost = 9000, items = {plate = 200}}, {cost = 20000, items = {gear = 100}}, {cost = 42000, items = {steel = 150}}, {cost = 64000, items = {circuit = 150}},
	{cost = 90000, items = {circuit = 300}}, {cost = 130000, items = {motor = 150}}, {cost = 180000, items = {motor = 250, circuit = 300}}]
## Servants of clay. most: of one house. cost: of one. reach: metres from the middle of their house to what they do. carry: items at a time. Metres a second: pace, haste: from raiders,
## parched: share of the pace without water. work: seconds a deed takes. drink: seconds one filling lasts, thirsty: share of it at which they go and drink, sip: water in a full one, dry: how many times as fast it goes on withered
## land in the sun. crack: seconds there without water until one crumbles. Metres: fear: from raiders at which they run home, catch: at which one is broken. calm: seconds without raiders until they come out.
## full: pieces in a defence, jar: water in their house up to which they fill it, wade: the deepest water they walk through. again: seconds until what could not be done is tried anew. wake: metres from which players tell them something. first: jobs, a bit for each.
const CLAY := {most = 4, cost = {sand = 30, water = 20}, reach = 40.0, carry = 20, pace = 2.6, haste = 5.6, parched = 0.5, work = 1.5, drink = 240.0, thirsty = 0.25, sip = 4, dry = 4.0, crack = 60.0, fear = 30.0, catch = 1.6, calm = 6.0,
	full = 15, jar = 12, wade = 0.6, again = 20.0, wake = 12.0, jobs = ["haul", "build", "rubble", "supply"]}
## Defence that is led a stream does more while it has some and an enemy is within reach. The item and what it burns a minute stand with the building.
## more: metres a watching eye sees further. harm: how much harder a great bow and a tower's watchmen strike. again: seconds until one of them stands again.
## full: from so many it is shown as full.
const SUPPLY := {more = 6.0, harm = 1.5, again = 5, full = 10, high = {turret = 3.3, harpoon = 4.6, barracks = 7.4}}   ## high: metres above its foot at which the mark stands

## kind drives behaviour in sim/factory.gd. power > 0 generates, < 0 draws (kW).
const BUILDINGS := {
	hub = {name = "Garden temple", cat = "", size = 6, hp = 5000, power = 40, kind = "hub", store = 1500.0, reach = 22.0, cost = {}, desc = "Everything delivered here goes into your stores"},
	shack = {name = "Cottage", cat = "Base", size = 3, hp = 2000, power = 40, kind = "hub", store = 400.0, reach = 13.0, max = 1, place = "rock", cost = {}, desc = "Your stores and a bed. Take it down and pitch it elsewhere at any time."},
	room = {name = "Whole room", cat = "Base", size = 3, hp = 1, power = 0, kind = "kit", cost = {plate = 43}, desc = "Every piece for a room of 6 by 6 metres. Rooms side by side share a wall."},
	floor = {name = "Mosaic floor", cat = "Base", size = 1, hp = 400, power = 0, kind = "shell", layer = 0, cost = {plate = 1}, desc = "Machines may stand on it"},
	panel = {name = "Wall", cat = "Base", size = 1, hp = 420, power = 0, kind = "shell", layer = 2, cost = {plate = 2}, desc = ""},
	window = {name = "Stained window", cat = "Base", size = 1, hp = 360, power = 0, kind = "shell", layer = 2, cost = {plate = 2}, desc = ""},
	door = {name = "Doorway", cat = "Base", size = 1, hp = 420, power = 0, kind = "shell", layer = 2, cost = {plate = 3}, desc = ""},
	roof = {name = "Roof garden", cat = "Base", size = 1, hp = 400, power = 0, kind = "shell", layer = 1, cost = {plate = 1}, desc = "Falls when no wall holds it up"},
	bed = {name = "Bed", cat = "Base", size = 1, hp = 100, power = 0, kind = "bed", safe = true, indoor = true, cost = {plate = 8}, desc = "You wake here after you die. Raiders leave it alone."},
	tent = {name = "Tent", cat = "Base", size = 2, hp = 60, power = 0, kind = "tent", place = "solid", even = 1.2, one = true, cost = {plate = 6}, desc = "You wake here after you die. The crew has one, and pitching it again moves it. Serpents and raiders tear it down."},
	rack = {name = "Shelves", cat = "Base", size = 1, hp = 100, power = 0, kind = "rack", store = 300.0, reach = 6.0, safe = true, indoor = true, cost = {plate = 15}, desc = "Room for 300 more of every item. Raiders leave it alone."},
	mast = {name = "Trade mast", cat = "Base", size = 1, hp = 250, power = 0, kind = "mast", cost = {plate = 15}, desc = "Calls buyers and sellers. Without one nobody trades with you."},
	study = {name = "Scriptorium", cat = "Base", size = 2, hp = 400, power = 0, kind = "station", use = 6.0, safe = true, place = "solid", cost = {plate = 20, gear = 4}, prompt = "Research", desc = "All research happens here. Raiders leave it alone."},
	garage = {name = "Ark", cat = "Base", size = 6, hp = 900, power = 0, kind = "station", use = 6.0, safe = true, place = "solid", cost = {plate = 25, gear = 6}, tech = "harvester", prompt = "Open the ark", desc = "Buy harvesters here. They roll out at the gate, so leave room in front. Raiders leave it alone."},
	workshop = {name = "Carpenter's shop", cat = "Base", size = 2, hp = 400, power = 0, kind = "station", use = 6.0, safe = true, place = "solid", cost = {plate = 30, wire = 10, gear = 6}, tech = "blade2", also = ["shield", "blade3"], prompt = "Work at the bench", desc = "Make your own gear here. Raiders leave it alone."},
	airfield = {name = "Landing flower", cat = "Base", size = 6, hp = 900, power = 0, kind = "station", use = 6.0, safe = true, place = "solid", cost = {plate = 120, steel = 40, motor = 4}, tech = "thopter", also = ["behemoth", "leviathan"], prompt = "Open the landing flower", desc = "Buy wheels of eyes and giants here. Wheels land on the deck and the cherub stands beside it."},
	law = {name = "Tables of stone", cat = "Base", size = 2, hp = 400, power = 0, kind = "station", use = 6.0, max = 1, safe = true, place = "solid", cost = {plate = 40, glass = 20}, tech = "law", prompt = "Read the commandments", desc = "Carve up to ten rules that your machines keep. Raiders leave them alone."},
	nest = {name = "Nest", cat = "Base", size = 5, hp = 700, power = 0, kind = "station", use = 5.0, safe = true, place = "solid", cost = {plate = 80, steel = 20}, tech = "dove", also = ["eagle"], prompt = "Open the nest", desc = "Buy silver doves and great eagles here. A dove left alone flies back to it."},
	jetty = {name = "Jetty", cat = "Base", size = 2, hp = 400, power = 0, kind = "station", use = 6.0, safe = true, place = "mooring", cost = {plate = 40, wire = 10}, tech = "boat", prompt = "Open the jetty", desc = "Buy fishing boats here. Its front faces the water. A boat left alone goes back to it."},
	belt1 = {name = "Stream", cat = "Logistics", size = 1, hp = 40, power = 0, kind = "belt", speed = 0.2, cost = {plate = 1}, desc = "120 items a minute", panel = "Where streams meet, one side can go first"},
	belt2 = {name = "Fast stream", cat = "Logistics", size = 1, hp = 60, power = 0, kind = "belt", speed = 0.5, cost = {plate = 1, gear = 1}, tech = "fast_belts", desc = "300 items a minute", panel = "Where streams meet, one side can go first"},
	belt3 = {name = "Rushing stream", cat = "Logistics", size = 1, hp = 90, power = 0, kind = "belt", speed = 1.0, cost = {steel = 1, motor = 1}, tech = "express_belts", desc = "600 items a minute", panel = "Where streams meet, one side can go first"},
	splitter = {name = "Parting of waters", cat = "Logistics", size = 1, hp = 60, power = 0, kind = "splitter", speed = 1.0, cost = {plate = 4}, desc = "Shares items evenly between up to three exits, or fills one of them first", panel = "The first exit gets all it can take. The others share the rest."},
	sorter = {name = "Discerning eye", cat = "Logistics", size = 1, hp = 60, power = 0, kind = "sorter", speed = 1.0, cost = {plate = 4, gear = 2}, tech = "sorting", desc = "Up to 5 chosen items go straight on, or all but these. Everything else leaves by the sides."},
	shaft = {name = "Shaft", cat = "Production", size = 2, hp = 600, power = 0, kind = "shaft", safe = true, cost = {plate = 40, gear = 10}, tech = "steelwork", place = "solid", desc = "The way into the caverns. Mark it out, then dig it together with your picks."},
	pillar = {name = "Pillar", cat = "Production", size = 1, hp = 300, power = 0, kind = "pillar", cost = {plate = 6}, tech = "steelwork", desc = "Holds up the rock within 7 m"},
	tunnel = {name = "Burrow", cat = "Logistics", size = 1, hp = 80, power = 0, kind = "tunnel", speed = 0.5, cost = {plate = 6, gear = 1}, tech = "sorting", desc = "Place two in a line, up to 6 tiles apart. Items pass underneath."},
	hoist = {name = "Hoist", cat = "Logistics", size = 1, hp = 120, power = 0, kind = "hoist", speed = 0.5, cost = {steel = 6, gear = 6}, tech = "steelwork", desc = "Lifts goods from a stream out of the caverns, 300 items a minute. Its top stands straight above."},
	jacob = {name = "Jacob's ladder", cat = "Production", size = 3, hp = 900, power = 0, kind = "jacob", safe = true, cost = {frame = 100, brass = 400, core = 40}, tech = "ladder", place = "solid", desc = "The way up to the clouds. To get down, leap over any edge."},
	pot = {name = "Golden pot", cat = "Manna", size = 2, hp = 200, power = -20, kind = "miner", rate = 300.0, cost = {goldwork = 20, glass = 40, motor = 5}, tech = "ladder", desc = "Gathers 300 raw manna a minute from a drift in the clouds. No serpent hears it."},
	rod = {name = "Brazen rod", cat = "Power", size = 1, hp = 150, power = 1200, kind = "rod", cost = {brass = 60, core = 4}, tech = "ladder", desc = "Catches lightning in the clouds: 1,200 kW for 30 seconds a bolt. A bolt comes every 12 seconds, in a storm every 4."},
	crate = {name = "Treasure chest", cat = "Logistics", size = 2, hp = 200, power = 0, kind = "crate", cap = 400, cost = {plate = 20}, desc = "Holds 400 items"},
	port = {name = "Wellhouse", cat = "Logistics", size = 1, hp = 80, power = 0, kind = "port", cost = {plate = 10, gear = 2}, desc = "Puts one chosen item from your stores onto streams"},
	silo = {name = "Granary", cat = "Logistics", size = 3, hp = 500, power = 0, kind = "silo", store = 1500.0, cost = {plate = 60, gear = 10}, tech = "silos", desc = "Room for 1,500 more of every item"},
	cord = {name = "Scarlet cord", cat = "Logistics", size = 1, hp = 80, power = 0, kind = "cord", cost = {plate = 6, wire = 4}, desc = "Ties itself to the nearest one within 80 m"},
	track = {name = "Golden track", cat = "Logistics", size = 1, hp = 60, power = 0, kind = "track", per = 2, cost = {steel = 1, plate = 1}, tech = "chariots", place = "rail", desc = "The price is for 2 tiles. Tracks that touch join."},
	beacon = {name = "Signal lamp", cat = "Logistics", size = 1, hp = 60, power = 0, kind = "track", cost = {plate = 2, wire = 2}, tech = "chariots", place = "track", desc = "Only one chariot fits between two lamps. They pass each other only at a loop or a siding."},
	hatch = {name = "Gopher ark", cat = "", size = 2, hp = 9999, power = 0, kind = "crate", cap = 100, safe = true, cost = {}, desc = ""},
	stop = {name = "Chariot stop", cat = "Logistics", size = 4, hp = 400, power = 0, kind = "stop", cap = 400, cost = {plate = 40, steel = 10}, tech = "chariots", desc = "Its front faces the track. Streams come in on the left and go out on the right, 300 items a minute each."},
	pad = {name = "Harvester pad", cat = "Manna", size = 4, hp = 600, power = -5, kind = "pad", cap = 2000, cost = {plate = 25, gear = 5}, tech = "harvester", desc = "Harvesters unload here. Streams carry the manna away."},
	derrick = {name = "Manna spire", cat = "Manna", size = 2, hp = 300, power = -12, kind = "derrick", rate = 36.0, cost = {steel = 20, gear = 12, motor = 2}, tech = "derricks", place = "spice", desc = "Drains the manna under it, 36 a minute. Hums, and serpents can hear it."},
	dock = {name = "Seraph perch", cat = "Manna", size = 4, hp = 600, power = -20, kind = "dock", cost = {frame = 10, motor = 12, circuit = 20}, tech = "carryall", desc = "A seraph snatches up to 3 harvesters away from serpents"},
	miner = {name = "Ore miner", cat = "Production", size = 2, hp = 200, power = -4, kind = "miner", rate = 60.0, cost = {plate = 12}, place = "ore", desc = "60 ore a minute. Place it on an ore vein."},
	sandpump = {name = "Whelk pump", cat = "Production", size = 2, hp = 200, power = -4, kind = "miner", rate = 60.0, cost = {plate = 14, gear = 4}, tech = "glasswork", desc = "60 white sand a minute, anywhere"},
	windtrap = {name = "Dew lily", cat = "Production", size = 2, hp = 200, power = -3, kind = "miner", rate = 40.0, cost = {plate = 20, wire = 10}, tech = "windtraps", desc = "40 water a minute"},
	grove = {name = "Olive grove", cat = "Production", size = 2, hp = 200, power = 0, kind = "grove", cost = {plate = 10, water = 40}, tech = "groves", desc = "Heals the land within 26 m"},
	smelter = {name = "Refiner's fire", cat = "Production", size = 2, hp = 250, power = -6, kind = "crafter", cost = {plate = 16}, desc = "Plates, wire, glass, steel", panel = ""},
	assembler = {name = "Craftsmen's hall", cat = "Production", size = 3, hp = 300, power = -10, kind = "crafter", cost = {plate = 30, wire = 10}, desc = "Gears, circuits, motors, pots of manna and more", panel = ""},
	refinery = {name = "Refinery", cat = "Production", size = 3, hp = 350, power = -14, kind = "crafter", cost = {plate = 40, gear = 10, wire = 20}, tech = "refining", desc = "Refined manna, fuel, serpent feed, essence, living water", panel = ""},
	field = {name = "Wheat field", cat = "Farming", size = 3, hp = 120, power = 0, kind = "grower", year = "crop", cap = 48, cost = {plate = 8}, tech = "fields", desc = "6 wheat a minute on living land, 8 near beehives. Tend it by hand or lead a stream of water to it."},
	vineyard = {name = "Vineyard", cat = "Farming", size = 3, hp = 160, power = 0, kind = "grower", year = "crop", cap = 48, cost = {plate = 16, gear = 2}, tech = "vines", desc = "6 grapes a minute on living land, 8 near beehives. Tend it by hand or lead a stream of water to it."},
	hive = {name = "Beehives", cat = "Farming", size = 2, hp = 100, power = 0, kind = "grower", year = "hive", cap = 20, cost = {plate = 12}, tech = "vines", desc = "3 honey a minute on living land, if 4 fields, vineyards, olive groves or sunflowers blossom within 20 m"},
	fold = {name = "Sheepfold", cat = "Farming", size = 4, hp = 200, power = 0, kind = "grower", cap = 24, cost = {plate = 40, gear = 4}, tech = "flocks", desc = "6 milk a minute on living land, from wheat and water. Tend it by hand or by stream."},
	seine = {name = "River net", cat = "Farming", size = 2, hp = 150, power = 0, kind = "grower", cap = 40, place = "reach", cost = {plate = 20, wire = 20}, tech = "seines", desc = "5 fish a minute where the land lives. Its net reaches to the other bank, 40 m at most."},
	bakehouse = {name = "House of bread", cat = "Farming", size = 3, hp = 250, power = -6, kind = "crafter", cost = {plate = 24, gear = 4}, tech = "fields", desc = "Bread, wine, honey cakes. Does not wither the land.", panel = "Does not wither the land"},
	table = {name = "Feast table", cat = "Farming", size = 3, hp = 200, power = 0, kind = "table", cost = {plate = 20, gear = 2}, tech = "vines", desc = "Each guest eats 2 bread, 1 wine, 1 honey and up to 2 fish. They run faster and hit harder for 10 minutes or more."},
	harbour = {name = "Harbour", cat = "Trade", size = 4, hp = 900, power = 0, kind = "station", use = 8.0, safe = true, max = 1, place = "shore", cost = {plate = 120, gear = 20}, tech = "ships", prompt = "Open the harbour", desc = "Its front faces the water. Ships sail from here to the gardens of friends. Raiders leave it alone."},
	seller = {name = "Tower of Babel", cat = "Trade", size = 4, hp = 800, power = -15, kind = "seller", cost = {plate = 60, gear = 20, wire = 40}, tech = "orbital", desc = "Sells everything streams bring it, at the market price"},
	turbine = {name = "Wind flower", cat = "Power", size = 2, hp = 150, power = 24, kind = "wind", cost = {plate = 16, wire = 8}, desc = "24 kW, more in a storm"},
	solar = {name = "Great sunflower", cat = "Power", size = 2, hp = 120, power = 45, kind = "solar", cost = {glass = 20, circuit = 4, plate = 10}, tech = "solar", desc = "45 kW in full sun, nothing at night"},
	generator = {name = "Burning bush", cat = "Power", size = 2, hp = 300, power = 160, kind = "burner", year = "bush", burn = "fuel", burn_rate = 12.0, cost = {steel = 20, motor = 4, circuit = 6}, tech = "fuel", desc = "160 kW. Burns 12 manna fuel a minute."},
	reactor = {name = "Pillar of fire", cat = "Power", size = 4, hp = 900, power = 900, kind = "burner", burn = "canned", burn_rate = 6.0, cost = {frame = 30, core = 10, motor = 30}, tech = "reactor", desc = "900 kW. Burns 6 pots of manna a minute."},
	worm_pen = {name = "Serpent basket", cat = "Serpents", size = 6, hp = 900, power = -20, kind = "crafter", cost = {steel = 60, glass = 60, motor = 8}, tech = "worm_pens", place = "sand", desc = "Raises small serpents for gall and scales. A hungry one breaks out.", panel = "A hungry serpent breaks out"},
	thumper = {name = "Ram's horn", cat = "Serpents", size = 1, hp = 60, power = 0, kind = "thumper", cost = {plate = 10, gear = 4}, tech = "thumpers", place = "sand", desc = "Sounds for 3 minutes and draws serpents away from your harvesters. In deep grass one always comes."},
	wall = {name = "Bulwark", cat = "Defence", size = 1, hp = 500, power = 0, kind = "wall", cost = {plate = 8}, desc = ""},
	turret = {name = "Watching eye", cat = "Defence", size = 1, hp = 250, power = -5, kind = "turret", range = 26.0, dps = 14.0, burn = "glass", burn_rate = 6.0, cost = {plate = 20, gear = 8, wire = 10}, tech = "turrets", desc = "Halos stop half the damage. With glass it sees further."},
	harpoon = {name = "Great bow", cat = "Defence", size = 2, hp = 500, power = -15, kind = "harpoon", range = 70.0, dps = 45.0, burn = "steel", burn_rate = 6.0, cost = {steel = 30, motor = 6, frame = 4}, tech = "harpoons", desc = "The only defence that hurts a full grown serpent. With steel it strikes raiders too."},
	repair = {name = "Balm of Gilead", cat = "Defence", size = 1, hp = 200, power = -8, kind = "repair", range = 24.0, cost = {steel = 10, circuit = 6, motor = 2}, tech = "repair", desc = "Reaches 24 m. Mends harvesters too."},
	barracks = {name = "Watchmen's tower", cat = "Defence", size = 3, hp = 600, power = -5, kind = "barracks", guards = 3, burn = "canned", burn_rate = 6.0, cost = {plate = 80, steel = 20, canned = 20}, tech = "barracks", desc = "Three guards. With pots of manna they strike harder."},
	lampstand = {name = "Lampstand", cat = "Defence", size = 1, hp = 120, power = -6, kind = "lamp", cost = {plate = 12, wire = 6}, desc = ""},
	catapult = {name = "Palm catapult", cat = "Faith", size = 2, hp = 300, power = 0, kind = "catapult", cost = {plate = 30, gear = 12}, tech = "catapult", desc = "Throws you the way it faces"},
	potter = {name = "Potter's house", cat = "Logistics", size = 3, hp = 500, power = 0, kind = "potter", burn = "water", cost = {plate = 60, frame = 10, circuit = 20}, tech = "servants", desc = "Wake servants of clay here. They carry, build and raise rubble within %d m. Lead water to it." % CLAY.reach},
	shrine = {name = "Pilgrim shrine", cat = "Faith", size = 3, hp = 500, power = 0, kind = "shrine", cost = {glass = 40, canned = 30, steel = 20}, tech = "shrines", desc = "Houses 10 pilgrims. Every pilgrim makes machines 0.5% faster (up to 50%)."},
	temple = {name = "Temple of Solomon", cat = "Faith", size = 16, hp = 9999, power = 0, kind = "temple", safe = true, max = 1, place = "solid", even = 0.6, cost = {plate = 200, steel = 100}, tech = "temple", desc = "Raised in seven stages. Each gives a lasting gift. It stays where you put it."},
	altar = {name = "Altar", cat = "Faith", size = 2, hp = 600, power = 0, kind = "station", use = 6.0, safe = true, cost = {plate = 40, glass = 20, canned = 10}, tech = "wonders", prompt = "Make an offering", desc = "Offer goods for a wonder. Call it wherever you need it."},
	statue = {name = "Colossus of the Messiah", cat = "Faith", size = 6, hp = 3000, power = 0, kind = "statue", cost = {frame = 200, core = 60, elixir = 20, glass = 1000}, tech = "colossus", desc = "Subtle. Tasteful. Ninety feet tall."},
	trophy_bed = {name = "Og's bed", cat = "Base", size = 2, hp = 100, power = 0, kind = "bed", safe = true, indoor = true, max = 1, cost = {}, writ = "trophy_bed", desc = "You wake here after you die"},
	trophy_veils = {name = "The veils of Agag", cat = "Base", size = 3, hp = 100, power = 0, kind = "trophy", safe = true, max = 1, cost = {}, writ = "trophy_veils", desc = ""},
	trophy_antlers = {name = "The antlers of Nimrod", cat = "Base", size = 2, hp = 100, power = 0, kind = "trophy", safe = true, max = 1, cost = {}, writ = "trophy_antlers", desc = "Its hooks show the second weapon of whoever stands near"},
	trophy_anvil = {name = "The anvil of Tubal-cain", cat = "Base", size = 2, hp = 100, power = 0, kind = "trophy", safe = true, max = 1, cost = {}, writ = "trophy_anvil", desc = ""},
	trophy_skin = {name = "The skin of the crooked serpent", cat = "Base", size = 9, hp = 100, power = 0, kind = "trophy", safe = true, max = 1, cost = {}, writ = "trophy_skin", desc = ""},
	trophy_manna = {name = "The golden pot of manna", cat = "Base", size = 1, hp = 100, power = 0, kind = "trophy", safe = true, max = 1, cost = {}, writ = "trophy_manna", desc = ""},   # Exod 16:33, Heb 9:4
}
const CATS := ["Base", "Logistics", "Production", "Farming", "Manna", "Power", "Trade", "Serpents", "Defence", "Faith"]

const SUNG_RANK := 9   ## from this rank on each new one is answered by the song of the throne, see docs/wiki/songs.md
## The campaign's spine. pct = spice taken as a share of what the planet held at the start. After the last one come `LEGEND` steps, for ever.
## pct: of what the garden first held, taken out. offer: goods it asks for besides. captains: how many of the captains must have fallen in this garden, any of them. serpent: the crooked
## serpent must be tamed, unless fewer than so many captains can be fought there. What asks for a fight asks for no more than the garden can give, see `Offering.foe`.
## bond: a house has to stand at least there in `BONDS`, or be sworn, when the rank is reached.
const PROPHECIES := [
	{pct = 0.0, title = "Dust of the Ground", text = "Nobody knows your name. The lilies do not care."},
	{pct = 0.000012, title = "Gleaner", text = "You have learned what the garden is worth."},
	{pct = 0.00014, title = "Husbandman", text = "The temple has opened an account for you. With interest."},
	{pct = 0.000545, title = "Tiller", text = "Four rivers have tasted the smoke you raise."},
	{pct = 0.00117, title = "Manna Merchant", text = "Your prices are quoted in four accents."},
	{pct = 0.00257, offer = {gear = 150}, bond = "friend", title = "Foreman of the Field", text = "They sing about your streams. Badly."},
	{pct = 0.0064, offer = {steel = 200, circuit = 60}, title = "Serpent Keeper", text = "You feed what others flee."},
	{pct = 0.0148, offer = {brass = 500, motor = 60}, title = "Baron of Streams", text = "Four houses have sworn to stop you. That is flattering."},
	{pct = 0.0278, offer = {brass = 2000, canned = 400}, title = "Firstfruits", text = "The birds have stopped singing when you pass."},
	{pct = 0.0475, offer = {brass = 6000, frame = 100}, bond = "ally", title = "Voice in the Wilderness", text = "Pilgrims come. They ask about the refiner's fires."},
	{pct = 0.0752, offer = {goldwork = 2500}, captains = 1, title = "Prophet of Throughput", text = "It is written: the factory must grow."},
	{pct = 0.121, offer = {goldwork = 8000}, title = "Divider of Waters", text = "They send champions now."},
	{pct = 0.19, offer = {goldwork = 13000, core = 150}, captains = 2, title = "Rider of the Whirlwind", text = "Half the garden is in cans."},
	{pct = 0.29, offer = {cunning = 2000, brass = 12000}, title = "The Awaited", text = "The old serpent stirs in the Land of Nod."},
	{pct = 0.44, offer = {cunning = 6000}, captains = 3, title = "Shadow of the Messiah", text = "Your shadow falls on every hill."},
	{pct = 0.68, offer = {cunning = 14000}, title = "The Last Harvest", text = "All houses. All serpents. One final field."},
	{pct = 1.0, offer = {cunning = 20000}, serpent = 3, title = "Keeper of Eden", text = "To dress it, and to keep it. The garden keeps giving."},
]

## share must sum to 1. ang in degrees, dist and r in metres. level = prophecy needed for the charter.
const ERGS := [
	{name = "First Meadow", ang = 90, dist = 235, r = 78, share = 0.03, level = 0, charter = 0},
	{name = "Valley of Achor", ang = 205, dist = 285, r = 95, share = 0.05, level = 3, charter = 8000},
	{name = "Singing Hills", ang = 325, dist = 330, r = 110, share = 0.08, level = 5, charter = 30000},
	{name = "Sea of Glass", ang = 30, dist = 480, r = 125, share = 0.11, level = 7, charter = 70000},
	{name = "Vale of Siddim", ang = 150, dist = 560, r = 140, share = 0.15, level = 8, charter = 180000},
	{name = "Valley of Dry Bones", ang = 265, dist = 620, r = 150, share = 0.17, level = 10, charter = 420000},
	{name = "Field of Blood", ang = 350, dist = 740, r = 160, share = 0.19, level = 11, charter = 800000},
	{name = "Land of Nod", ang = 100, dist = 790, r = 180, share = 0.22, level = 13, charter = 1400000},
]

## How fertile the ground is: how many times as fast manna is dug in a place. It changes neither how much lies there nor how fast it
## grows back. base and noise: the land at large. meadow: the First Meadow all over. rich: by the stronghold rock beside every other
## field, in full up to full * the field's radius into the field, gone at none * the radius. held: the most a field yields while a
## house holds the stronghold beside it. ear: how much more serpents hear where the ground gives more. grades: name and lower bound.
const FERTILE := {base = 0.7, noise = 0.15, meadow = 1.07, meadow_noise = 0.07, rich = 1.5, rich_noise = 0.05, full = 0.35, none = 1.15,
	held = 0.85, ear = 1.2, grades = [{name = "Stony", from = 0.0}, {name = "Lean", from = 0.75}, {name = "Good", from = 1.0}, {name = "Rich", from = 1.35}]}

## Research. level = prophecy rank needed, cost in Solars, items from company storage.
const TECHS := {
	harvester = {name = "Manna harvester", level = 1, cost = 150, items = {plate = 20, gear = 5}, desc = "Build an ark to buy one, then a pad to unload it"},
	refining = {name = "Refining", level = 2, cost = 1500, items = {plate = 60, wire = 40}, desc = "Refined manna sells for far more than raw"},
	thumpers = {name = "Ram's horns", level = 2, cost = 900, items = {gear = 20}, desc = "Plant one in deep grass to call a serpent"},
	orbital = {name = "Tower of Babel", level = 2, cost = 3500, items = {plate = 120, gear = 40}, desc = "Sells whatever streams bring it"},
	fast_belts = {name = "Fast streams", level = 3, cost = 6500, items = {gear = 80}, desc = "300 items a minute"},
	sorting = {name = "Eyes and burrows", level = 3, cost = 4500, items = {gear = 60, plate = 100}, desc = "Sort goods, and lead streams under each other"},
	turrets = {name = "Watching eyes", level = 3, cost = 5000, items = {gear = 50, wire = 60}, desc = "Automatic defence against raiders"},
	blade2 = {name = "Tempered blade", level = 2, cost = 3500, items = {plate = 80}, desc = "+50% sword damage. Each of you makes one at a carpenter's shop."},
	glasswork = {name = "Glasswork", level = 3, cost = 4000, items = {plate = 100}, desc = "Whelk pumps and glass"},
	windtraps = {name = "Dew lilies", level = 3, cost = 4500, items = {plate = 80, wire = 60}, desc = "Water out of the morning air"},
	fishing = {name = "Nets and lines", level = 2, cost = 1800, items = {plate = 40, wire = 30}, desc = "Catch fish from the banks of rivers and lakes"},
	silos = {name = "Granaries", level = 2, cost = 3000, items = {plate = 120}, desc = ""},
	canning = {name = "Pots of manna", level = 4, cost = 12000, items = {refined = 150, plate = 200}, desc = "Packed for sale, and worth more than refined manna"},
	steelwork = {name = "Fireforged steel", level = 4, cost = 14000, items = {plate = 300, residue = 200}, desc = "Uses up manna residue. Also opens the caverns."},
	law = {name = "The law", level = 4, cost = 15000, items = {plate = 200, glass = 100}, desc = "Two tables of stone, and up to ten rules that your machines keep"},
	ships = {name = "Ships of Tarshish", level = 4, cost = 14000, items = {plate = 200, gear = 60}, desc = "A harbour, for trade with the gardens of friends"},
	electronics = {name = "Electronics", level = 4, cost = 18000, items = {wire = 300, glass = 150}, desc = ""},
	autopilot = {name = "Harvester autopilot", level = 3, cost = 5000, items = {wire = 60, gear = 40}, desc = "Harvesters drive themselves, and run for the rock when a serpent comes"},
	groves = {name = "Olive groves", level = 4, cost = 16000, items = {water = 200, plate = 200}, desc = ""},
	fields = {name = "Wheat and bread", level = 3, cost = 6000, items = {plate = 80, water = 100}, desc = "Grows on living land only"},
	vines = {name = "Vines and bees", level = 4, cost = 18000, items = {plate = 150, bread = 80}, desc = ""},
	seines = {name = "River nets", level = 4, cost = 12000, items = {wire = 150, plate = 120}, desc = "Nets from bank to bank that fill by themselves"},
	boat = {name = "Fishing boats", level = 5, cost = 20000, items = {steel = 80, wire = 200}, desc = "Fish of the deep bite only far from the banks. Build a jetty to buy a boat."},
	flocks = {name = "Flocks", level = 5, cost = 36000, items = {bread = 150, honey = 80, steel = 60}, desc = ""},
	motors = {name = "Motors", level = 5, cost = 30000, items = {steel = 150, wire = 400}, desc = ""},
	fuel = {name = "Manna fuel", level = 5, cost = 34000, items = {residue = 600, water = 300}, desc = "Lights the burning bush"},
	shield = {name = "Halo", level = 5, cost = 26000, items = {circuit = 80, glass = 80}, desc = "Stops fast attacks. Drives serpents mad in the open."},
	solar = {name = "Great sunflowers", level = 5, cost = 28000, items = {glass = 200, circuit = 50}, desc = "45 kW in full sun, nothing at night"},
	wonders = {name = "Signs and wonders", level = 5, cost = 24000, items = {canned = 40, glass = 100}, desc = "Part the river, stop the sun, bring water out of a rock, or walk under a cloud"},
	catapult = {name = "Palm catapult", level = 5, cost = 12000, items = {gear = 100}, desc = "Throws you the way it faces"},
	dove = {name = "Silver dove", level = 5, cost = 22000, items = {steel = 120, wire = 300}, desc = "Wings for one person. Build a nest to buy one."},
	worm_pens = {name = "Serpent baskets", level = 6, cost = 38000, items = {steel = 250, glass = 250, motor = 30}, desc = "Raise serpents for gall"},
	derricks = {name = "Manna spires", level = 6, cost = 45000, items = {steel = 300, motor = 50}, desc = "They take manna from a field without a harvester"},
	harvester2 = {name = "Stronger harvesters", level = 6, cost = 40000, items = {motor = 60, steel = 200}, desc = "All harvesters dig 60% faster and hold twice as much"},
	chariots = {name = "Chariots of fire", level = 6, cost = 60000, items = {steel = 200, motor = 60, gear = 100}, desc = ""},
	barracks = {name = "Watchmen", level = 7, cost = 56000, items = {steel = 200, canned = 300}, desc = ""},
	frames = {name = "Heavy frames", level = 7, cost = 76000, items = {steel = 600, gear = 400}, desc = "Parts for big machines"},
	essence = {name = "Manna essence", level = 7, cost = 100000, items = {refined = 1500, bile = 150}, desc = "Worth far more than pots of manna"},
	thopter = {name = "Wheel of eyes", level = 7, cost = 72000, items = {motor = 60, frame = 15}, desc = "Build a landing flower to buy one"},
	repair = {name = "Balm of Gilead", level = 7, cost = 64000, items = {circuit = 200, motor = 40}, desc = ""},
	carryall = {name = "Seraph", level = 8, cost = 130000, items = {frame = 60, motor = 150, circuit = 250}, desc = "Lifts harvesters away before a serpent rises"},
	harpoons = {name = "Great bows", level = 8, cost = 110000, items = {frame = 40, motor = 80}, desc = "They hurt even a full grown serpent"},
	shrines = {name = "Pilgrim shrines", level = 9, cost = 180000, items = {glass = 1000, canned = 800}, desc = "Every pilgrim makes your machines a little faster"},
	temple = {name = "Temple of Solomon", level = 9, cost = 160000, items = {steel = 500, plate = 1000}, desc = "Raised in seven stages. Each gives a lasting gift."},
	servants = {name = "Servants of clay", level = 9, cost = 160000, items = {water = 600, circuit = 200, frame = 40}, desc = "Build a potter's house and wake them there"},
	express_belts = {name = "Rushing streams", level = 9, cost = 230000, items = {motor = 300, steel = 800}, desc = "600 items a minute"},
	blade3 = {name = "Flaming sword", level = 9, cost = 150000, items = {steel = 400, bile = 300}, desc = "Double damage. Made at a carpenter's shop."},
	worm_teeth = {name = "Shed scales", level = 9, cost = 270000, items = {bile = 600, frame = 100}, desc = "Serpents in the basket give scales as well"},
	eagle = {name = "Great eagle", level = 9, cost = 190000, items = {motor = 200, frame = 60}, desc = "It seizes raiders, and friends. Buy one at a nest."},
	logic = {name = "Logic cores", level = 10, cost = 270000, items = {circuit = 1500, motor = 400}, desc = "Parts for the greatest machines"},
	harvester3 = {name = "Mighty harvesters", level = 10, cost = 380000, items = {frame = 300, core = 40}, desc = "All harvesters dig twice as fast again and hold far more"},
	elixir = {name = "Living water", level = 11, cost = 680000, items = {essence = 800, tooth = 60, core = 100}, desc = "The most valuable thing a refinery can make"},
	reactor = {name = "Pillar of fire", level = 12, cost = 540000, items = {frame = 400, core = 120}, desc = "900 kW from pots of manna"},
	ladder = {name = "Jacob's ladder", level = 12, cost = 700000, items = {frame = 400, core = 150}, desc = "A way up to the clouds, with manna and lightning to gather"},
	deep_drill = {name = "Deep drilling", level = 13, cost = 1000000, items = {frame = 600, core = 250, essence = 600}, desc = "Spires work three times faster"},
	behemoth = {name = "Behemoth", level = 11, cost = 600000, items = {frame = 350, motor = 300, core = 60}, desc = "Raw manna to refine, the rest is sold. Slow, survives an old serpent. Build on its back, up the stair at its tail."},
	leviathan = {name = "Leviathan", level = 14, cost = 1600000, items = {frame = 700, core = 300, motor = 400}, desc = "Refines as it digs, sells what stores cannot take. Wakes an old serpent: call the cherub, or lose it."},
	veins2 = {name = "Deeper veins", level = 5, cost = 20000, items = {steel = 120, gear = 150}, desc = "Miners, whelk pumps and dew lilies can be raised to II"},
	works2 = {name = "Wrought works", level = 6, cost = 30000, items = {steel = 250, circuit = 60}, desc = "Fires, halls and refineries can be raised to II"},
	grow2 = {name = "Grafted boughs", level = 7, cost = 36000, items = {glass = 400, gear = 200}, desc = "Wind flowers and sunflowers can be raised to II"},
	watch2 = {name = "Set a watch", level = 8, cost = 55000, items = {frame = 30, circuit = 200}, desc = "Eyes, bows, balms and watchmen can be raised to II"},
	veins3 = {name = "Deepest veins", level = 9, cost = 90000, items = {motor = 100, frame = 60}, desc = "Miners, whelk pumps and dew lilies can be raised to III"},
	fire2 = {name = "Not consumed", level = 9, cost = 90000, items = {frame = 60, circuit = 300}, desc = "Bushes and pillars of fire can be raised to II"},
	works3 = {name = "Skilful works", level = 10, cost = 140000, items = {motor = 150, frame = 80}, desc = "Fires, halls and refineries can be raised to III, serpent baskets to II"},
	grow3 = {name = "Boughs over the wall", level = 11, cost = 180000, items = {core = 20, motor = 200}, desc = "Wind flowers and sunflowers can be raised to III"},
	watch3 = {name = "Watch in the night", level = 11, cost = 200000, items = {core = 30, frame = 100}, desc = "The third tier of eyes, bows, balms and watchmen. An eye or a bow becomes far-seeing or fierce."},
	fire3 = {name = "Light of the camp", level = 13, cost = 180000, items = {core = 60, essence = 100}, desc = "Bushes and pillars of fire can be raised to III"},
	works4 = {name = "Perfect works", level = 13, cost = 200000, items = {core = 80, essence = 120}, desc = "Fires, halls and refineries can be raised to IV, serpent baskets to III"},
	colossus = {name = "The Colossus", level = 14, cost = 2400000, items = {elixir = 60, frame = 800}, desc = "A monument. It does nothing else."},
}

## Research without an end: each is learned again and again, a verse at a time, dearer every time. They fill the long roads between late ranks with
## small steps that can be felt. gain: per verse, of the first value. They add up, they do not multiply.
const PSALMS := {
	labour = {name = "Psalm of Labour", level = 6, cost = 26000, items = {steel = 80, motor = 20}, gain = 0.04, desc = "Machines work %d%% faster"},
	harvest = {name = "Psalm of Harvest", level = 7, cost = 34000, items = {refined = 400, steel = 120}, gain = 0.05, desc = "Harvesters and spires dig %d%% faster"},
	shelter = {name = "Psalm of Shelter", level = 7, cost = 30000, items = {steel = 200, circuit = 60}, gain = 0.10, desc = "Eyes, great bows and watchmen strike %d%% harder"},
	plenty = {name = "Psalm of Plenty", level = 8, cost = 48000, items = {canned = 500, glass = 200}, gain = 0.05, desc = "The market takes %d%% more before prices fall"},
	skill = {name = "Psalm of Skill", level = 11, cost = 60000, items = {cunning = 40}, gain = 0.05, desc = "Whatever is raised to II or higher works %d%% faster"},
}
const PSALM_GROWTH := 1.38
static func psalm_cost(id: String, had: int, crew: int) -> float: return snappedf(float(PSALMS[id].cost) * float(CREWS[crew].cost) * pow(PSALM_GROWTH, had), 1000.0)
static func psalm_items(id: String, had: int, crew: int, k := 1.0) -> Dictionary:
	var r := {}; for i in PSALMS[id].items: r[i] = maxi(5, int(snappedf(PSALMS[id].items[i] * pow(1.0 + (PSALM_GROWTH - 1.0) * 0.5, had) * lerpf(1.0, CREWS[crew].cost, 0.6) * k, 5.0)))
	return r
static func psalm(sung: Dictionary, id: String) -> float: return 1.0 + float(sung.get(id, 0)) * float(PSALMS[id].gain)

const HARVESTER_COST := {plate = 35, gear = 20}
## Personal gear. Research shows how, then everyone makes their own at a workshop, once. It is never lost and never wears out.
const GEAR := {
	shield = {name = "Halo", tech = "shield", cost = {circuit = 10, glass = 10}, say = "Stops fast blows and shots. {shield} turns it on. Serpents hear it."},
	hooks = {name = "Shepherd's crook", say = "A serpent of the brood lets you climb on"},   # nobody researches it, see Brood
	ephod = {name = "Ephod", tech = "steelwork", cost = {onyx = 2, sapphire = 12}, say = "Protects you from bad air in the caverns"},
	jawbone = {name = "Jawbone of an ass", tech = "blade2", cost = {gear = 20, steel = 10}, say = "Sends friends and raiders flying. Press {jawbone} to take it in hand."},
}
## What the two blades of worlds from before the weapons are worth. Only for those who ask what a crew's steel is like, see `Arms`.
static func sword(has: Callable) -> float: return 2.0 if has.call("blade3") else 1.5 if has.call("blade2") else 1.0

## The weapons, see the part `arms` and docs/superpowers/specs/2026-12-30-22-armoury-design.md. num: its number on the wire. gap: seconds between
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
const ARMS := {coal = 0.16, burn = 4.0, chill = 0.08, chill_most = 0.4, chilled = 4.0, leap = 4, leapt = 0.3, leap_far = 6.0, water = 8.0, swarm = 3, swarmed = 2.0,
	blossom = 5.0, healed = 6.0, gall = 0.75, galled = 5.0, shorn = 6.0, wave = 0.6, wave_far = 6.0, eye = 0.1, eye_most = 0.4, fury = 0.25, fury_far = 4.0,
	after = 0.5, stepped = 1.2, venom = 5, venom_in = 6.0, sick = 4.0 / 3.0, sick_for = 4.0, line = 1.2}

## The hand press in the shack: slow and wasteful, but it gets a crew going again that has spent its last plates.
const PRESS := {plate = {ore_fe = 15}, wire = {ore_cu = 10}, gear = {plate = 15}}
const PRESS_MAKES := 5
const PRESS_TIME := 10.0
const THOPTER := {cost = {motor = 6, frame = 2}, price = 4000.0, most = 8, hp = 200.0}
## The two made birds, see docs/superpowers/specs/2026-12-30-26-wings-design.md. What Rust flies by is `Data.wings`, in this order: glide, stoop: m/s at which it sinks slowest and with folded
## wings. slow: m/s below which the wings no longer carry it. sink: m/s it loses at `glide` in still air. push: m/s² of a full beat, climb: m/s it goes up by it. breath: seconds of full beats,
## rest: seconds of gliding until all of it is back. turn: rad/s at most. walk: m/s on the ground.
const BIRDS := {
	dove = {name = "Silver dove", say = "Left alone, it flies home", cost = {steel = 20, wire = 40}, price = 600.0, most = 8, hp = 120.0, half = Vector2(2.5, 3.5),
		glide = 22.0, stoop = 40.0, slow = 8.0, sink = 1.6, push = 9.0, climb = 7.0, breath = 16.0, rest = 22.0, turn = 1.5, walk = 2.5},
	eagle = {name = "Great eagle", say = "One friend rides on its back. Its claws seize raiders and friends, but no champion.", cost = {motor = 10, frame = 4}, price = 15000.0, most = 4, hp = 260.0, half = Vector2(3.5, 5.5),
		glide = 34.0, stoop = 75.0, slow = 12.0, sink = 1.8, push = 12.0, climb = 9.0, breath = 20.0, rest = 26.0, turn = 1.1, walk = 3.0},
}
const WINGS := ["glide", "stoop", "slow", "sink", "push", "climb", "breath", "rest", "turn", "walk"]
static func wings(kind: String) -> PackedFloat32Array: return PackedFloat32Array(WINGS.map(func(k): return BIRDS[kind][k]))
## home: seconds a dove waits while nobody is within `near` metres.
const DOVE := {home = 90.0, near = 60.0}
## reach: metres from the claws. soft: metres anybody falls unhurt, harm: health for each one more. seat: what a friend in the claws sits on, no place `along` ever gives away.
## grip: metres from where the bird stands up to what its claws hold somebody by, hang: from there down to their feet, fall: m/s² at which a raider falls, as people do.
const CLAWS := {reach = 7.0, soft = 3.0, harm = 5.0, seat = 1, grip = 0.22, hang = 1.35, fall = 19.0}
## Air that rises. wind: where it blows to, as the leaves have it. slope: how much of the wind a hillside turns upwards, most: m/s of that, over: metres above the ground where it ends.
## fires: m/s over what burns while it works, wide: metres round it, high: metres up. rest: how many times as fast breath comes back in it.
const UPDRAFT := {wind = Vector2(0.86, 0.34), slope = 14.0, most = 6.0, over = 70.0, fires = {smelter = 2.5, refinery = 3.0, generator = 4.5, reactor = 7.0}, wide = 24.0, high = 120.0, rest = 2.0}
const SOLD_AT := {harvester = "garage", boat = "jetty", thopter = "airfield", dove = "nest", eagle = "nest", behemoth = "airfield", leviathan = "airfield"}   ## which station sells it
const HOMES := {thopter = "airfield", eagle = "nest"}   ## flyers that can be sent home, and the station that is home to them, see the part `recall`. Another one is one more entry
const HOMING := {here = 45.0, room = 9.0}   ## metres from the cottage at which one is home where no station stands, and between two that stand
## Pins on the map: how many the crew has and each player for themselves, letters in a name, and the signs to choose from, by their names in `UI.SIGNS`.
const PINS := {most = 40, own = 20, letters = 24, signs = ["flag", "star", "warn", "home", "dig", "fight", "drop", "eye"], near = 10.0}   ## near: metres at which one that you follow is reached
## Tasks in the crew's own words: open ones at most, letters in one, finished ones that stay, lines of yours on the screen. near: as for pins.
const TASKS := {most = 40, letters = 60, done = 12, shown = 3, near = 10.0}
const HARVESTER_PRICE := 200.0
const HARVESTER_GROWTH := 2.1     ## each extra harvester costs this much more Solars
const HARVESTER := [{rate = 3.2, cap = 300.0}, {rate = 5.1, cap = 600.0}, {rate = 10.2, cap = 1400.0}]
## Harvesters lost long ago, nearest first. Towed home they give their old load, which counts as taken, and parts. dist from the landing, spice for a solo expedition.
const WRECKS := [
	{dist = 300.0, spice = 1200, items = {plate = 60, gear = 30}},
	{dist = 430.0, spice = 2200, items = {plate = 200, wire = 200, gear = 100}},
	{dist = 560.0, spice = 5000, items = {steel = 150, circuit = 60}},
	{dist = 690.0, spice = 11000, items = {steel = 400, circuit = 150, motor = 50}},
	{dist = 820.0, spice = 22000, items = {frame = 40, motor = 120, circuit = 300}},
]
const TOW := {rope = 15.0, speed = 6.5, noise = 7.0, hook = 30.0, home = 50.0}   ## metres of cable, top speed of who pulls, how loud on sand, how near the harvester must stand, how near the stores it is broken up
## The giants, one of each per crew. rate: raw spice a second. cap: what the hold takes, bagged if it refines on board, raw if not. unload, mend: a second, on the rock within `yard` metres of the shack. bulk: what one fetches off-planet when the stores are full, for a solo expedition.
## old: seconds of digging in one place until an old worm comes. bite: share of its health such a bite takes. see: how close a worm gets before the autopilot calls. home: it can also drive home.
## half: half its width and length for landing. Where the airlifter takes hold: Lifter.HOLD.
const GIANTS := {
	behemoth = {name = "Behemoth", say = "Raw manna for your refineries. Armoured, slow. Build on its back, up the stair at its tail.", refines = false, home = true, rate = 80.0, cap = 14000.0, radius = 30.0, hp = 5200.0, speed = 3.6, noise = 8.0, unload = 700.0, bulk = 1.0, mend = 26.0, old = [240.0, 380.0], bite = 0.4, see = 200.0, yard = 130.0, half = Vector2(17.5, 38.5), cost = {frame = 30, motor = 40, core = 5}, price = 110000.0},
	leviathan = {name = "Leviathan", say = "Refines on board. A single old serpent destroys it.", refines = true, home = false, rate = 60.0, cap = 3000.0, radius = 22.0, hp = 2400.0, speed = 5.0, noise = 20.0, unload = 160.0, bulk = 6.0, mend = 20.0, old = [90.0, 170.0], bite = 9.0, see = 230.0, yard = 130.0, half = Vector2(11, 28), cost = {frame = 60, motor = 60, core = 20}, price = 250000.0},
}
## The one airlifter of a crew. wait: seconds until it hooks on, near: the same with a liftwing dock that has power. fly: metres a second.
const AIRLIFTER := {wait = 20.0, near = 10.0, fly = 34.0, hook = 2.6, perch = 18.0, high = 28.5, reach = 16.0, half = Vector2(17, 20), yard = 150.0}   ## seconds to hook on, how high it stands on its arms and over a hull, how far off it may be to hook
const FLIES := ["thopter", "airlifter", "dove", "eagle"]   ## vehicles whose height the pilot decides
const DRIVEN := ["harvester", "thopter", "airlifter", "dove", "eagle", "boat"]   ## all that has a driver's seat, serpents and chariots aside
const FLEET_NOISE := 5.0   ## all vehicles together call worms no faster than one digging harvester, or a fleet would only feed them
## Seconds without feed until a pen warns and until its worm is out. empty: nobody has moved in yet.
const PEN := {warn = 180.0, out = 420.0, empty = 1e5}
const OLD_WORM := {size = 2.0, hp = 4.0, from = 480.0, bite = 28.0}
const BIG := ["leviathan", "old", "behemoth"]   ## kinds of harvester and worm that are not the usual one
const HAND_RATE := 1.5            ## raw spice a second with the hand sifter
const HAND_ORE := 0.9
const BUYABLE := ["plate", "wire", "gear", "glass"]   ## the market sells these at BUY_MARKUP x value, so nobody can get stuck
const BUY_MARKUP := 4.0
const EYE_MOST := 5                     ## goods that one discerning eye tells apart
const POWER := {groups = ["first", "normal", "last"], first = ["turret", "harpoon", "repair"]}   ## who gets power before whom, and the kinds that come first unless somebody says otherwise
const PORT_KEEP := [0, 60, 200, 1000]   ## what a storage port can leave in the hub for building, the second is the default. Any other number can be typed
const PORT_MOST := 99999           ## the highest of those
const HOARD_MOST := 999999         ## as many of a good can be kept from "All" in the market
const GOALS := 8                   ## so many goals a crew lines up
const PACK := 120                  ## items a person can carry
const BARE_CAP := 60.0             ## what you can keep before anything is built to hold it
const ROOM_H := 4.0                ## metres from foundation to roof
const MEND := 0.5                  ## share of a building's price that mending or rebuilding it costs
const MEND_REACH := 14.0
const RUINS := {most = 4000}       ## so many broken buildings are remembered
## Tablets laid as a plan, see the part `plans`. list: plans at a time. pace: pieces a second that all of them together put up by themselves. look: pieces
## the stores are asked about in a second. again: seconds until one whose place is taken is asked about once more.
const PLAN := {list = 8, pace = 2, look = 1024, again = 10.0}
## Low and high marks of a good, see the part `alerts`. gap: share of the mark that the stores have to go back over it before it can be told of again. pins: goods on one screen.
const ALERT := {gap = 0.05, pins = 6}
## Tablets, see Pattern. Side: tiles. Back: seconds in which a lay can be taken back. Tick: pieces laid at a time. Text and raw: the most a shared text
## may have, packed and unpacked. Reach: metres. Hard: a landing faster than this breaks the stone in your hands, m/s. Paste: seconds
## before the same person may paste another
## The free camera, see SkyEye. start: metres it begins from you, so that 32 tiles have room in the picture. pitch: how it looks then. reach: metres
## it goes from your body, a little further than one can build. low, high: over the ground, and over you. speed: m/s near the ground, more: for each metre above it. fast: times that. sight: metres it looks for the ground.
const SKY := {start = 34.0, pitch = -1.0, reach = 70.0, low = 2.0, high = 80.0, speed = 12.0, more = 0.5, fast = 2.5, sight = 260.0}
const TABLET := {side = 32, pieces = 1024, list = 40, letters = 32, tick = 64, ask = 256, wait = 4, back = 20.0, kneel = 5.0, text = 24576, raw = 16384, reach = 110.0, hard = 12.0, paste = 1.0, shelf = 400}
const CLEAR := {side = 48, pieces = 1024}   ## a frame around what is to come down: tiles across, and how many pieces go at once
## Kinds of machines that can be switched off one by one.
const RESTS := [
	"barracks",
	"burner",
	"crafter",
	"derrick",
	"dock",
	"harpoon",
	"lamp",
	"miner",
	"pad",
	"port",
	"repair",
	"rod",
	"seller",
	"solar",
	"turret",
	"wind",
]
const MOVE_NOT := [   ## what cannot be picked up and set down elsewhere, besides what no tablet takes: birds rest on it, or others hang from it
	"airfield",
	"cord",
	"nest",
]
## a tile of track is priced by where it lies, a lamp stands on one, and a stop has a name and its chariots
const TABLET_NOT := [
	"beacon",
	"harbour",
	"hatch",
	"hoist",
	"hub",
	"jacob",
	"pillar",
	"room",
	"shack",
	"shaft",
	"statue",
	"stop",
	"temple",
	"tent",
	"track",
]
const WATER_SHARE := 0.075         ## of the open ground lies under water
## The caverns, see the part `caverns`. aside: tiles they lie beside the planet, half: metres from their middle to the edge. may: what can be built down there.
## shaft: blows of a pick until it is open, for all of you together. blows: until a tile of rock is gone, dark: what one counts where no lamp burns, reach: metres to the rock.
## hold: metres of rock around a pillar that stay up, fall: seconds dug rock stands without one, creak: how long before that one hears it, crush: what it does to whoever is under it.
## air: metres around a shaft or a hoist in which one can breathe, choke: health a second beyond. lit: metres a lampstand lights. seams: how many there are.
const CAVERN := {aside = 1536, half = 128.0,
	may = ["belt1", "belt2", "belt3", "splitter", "sorter", "tunnel", "hoist", "crate", "miner", "assembler", "lampstand", "pillar", "wall"],
	shaft = 60, blows = 4.0, dark = 0.5, reach = 5.0,
	hold = 7.0, fall = 90, creak = 20, crush = 45.0,
	air = 45.0, choke = 2.5, lit = 11.0, seams = 8}
## Is that place in the caverns? See native/src/caverns.rs.
static func below(x: float) -> bool: return x > 2048.0
## Straight up from there, or straight down.
static func across(p: Vector2) -> Vector2: return p - Vector2(CAVERN.aside * TILE, 0) * (1.0 if below(p.x) else -1.0)
static func other_end(t: Vector2i) -> Vector2i: return t - Vector2i(CAVERN.aside, 0) * (1 if below(t.x * TILE) else -1)
## The clouds Jacob's ladder leads to, see native/src/clouds.rs. aside: tiles they lie beside the planet, half: metres from their middle to the edge, floor: how high they are.
## fall: the pull of the ground up there. gone: metres under the edge at which whoever fell comes out of the sky over the garden, `high` metres over it. drifts: places where manna gathers, r: metres of one.
## may: what can be built up there. light: share of the power that machines there need, wind: how much more wind flowers give. bolt, storm: seconds between two bolts, by
## fair weather and in a storm, charge: seconds a rod lives on one. near: metres from the ladder at which one can climb it.
const CLOUD := {aside = -1536, half = 128.0, floor = 160.0, fall = 8.0, gone = 26.0, high = 110.0, drifts = 8, r = 4.0,
	may = ["belt1", "belt2", "belt3", "splitter", "sorter", "tunnel", "crate", "pot", "rod", "smelter", "assembler", "refinery", "windtrap", "turbine", "solar", "lampstand", "wall"],
	light = 0.5, wind = 2.0, bolt = 12.0, storm = 4.0, charge = 30.0, near = 1.6}
static func above(x: float) -> bool: return x < -2048.0
## The place in the clouds over one of the garden, or the one in the garden below it.
static func skyward(p: Vector2) -> Vector2: return p - Vector2(CLOUD.aside * TILE, 0) * (1.0 if above(p.x) else -1.0)
static func loft(t: Vector2i) -> Vector2i: return t - Vector2i(CLOUD.aside, 0) * (1 if above(t.x * TILE) else -1)
## In the caverns or in the clouds, so not in the garden. `under_sun`: the place in the garden that belongs to it.
static func apart(x: float) -> bool: return below(x) or above(x)
static func under_sun(p: Vector2) -> Vector2: return across(p) if below(p.x) else skyward(p) if above(p.x) else p
## The scarlet cord. hook: metres from the foot of a post to where its cords hang. reach, least: of one cord, most: cords to a post. sag: how far the middle hangs down, share of its
## length. clear: metres it keeps from the ground. near: from the hand to a post, slack: what a slow line allows the host. hang: from the feet of whoever rides to the cord. grab: from their chest to where they take hold.
## speed, slow: m/s along it and at least uphill, for whoever came slower. pull, wear: how quickly they are that fast, and lose what they have more. turn, brake: degrees to the next cord at a post at most, m/s² of
## who wants to go back. leap: m/s up when letting go. lift: metres the legs are drawn up over what is in the way. past, wide: metres round a post on which one swings aside, and how far.
const CORD := {hook = 4.35, reach = 80.0, least = 5.0, most = 4, sag = 0.014, clear = 1.8, near = 3.0, slack = 20.0, hang = 2.25, grab = 3.5, speed = 14.0, slow = 8.0, pull = 2.6, wear = 0.35, turn = 100.0, brake = 34.0, leap = 4.0, lift = 1.3, past = 3.2, wide = 0.5}
## Chariots of fire. cart: items in one. load: items a second at a stop. low: seconds it burns low after a bite. out, up: how somebody in its
## way is thrown, m/s. hit: what it does to a raider. wait: seconds of an order "for". again: seconds between two throws of the same person.
## Where chariots wait for each other in a ring, one goes up after `whirl` seconds and passes over the others. A chariot throws nobody again within `again` seconds. How long all pranks together may go on is in CARRY.
const CHARIOT := {max = 16, tiles = 7, carts = 4, cart = 200, price = 4000, cost = {steel = 20, motor = 8, gear = 10}, cart_cost = {steel = 5, plate = 5}, load = 20.0, low = 60.0, noise = 3.0, out = 12.0, up = 7.0, hit = 200.0, wait = [5, 120], again = 3.0, orders = 12, whirl = 20.0}
const STOP_NAMES := ["Bethel", "Shiloh", "Hebron", "Gilgal", "Shechem", "Ramah", "Beersheba", "Gibeon", "Zoar", "Carmel", "Mizpah", "Jericho", "Bethany", "Emmaus", "Joppa", "Tirzah"]
const CHARIOT_NAMES := ["Jehu", "Bidkar", "Rechab", "Naaman", "Zimri", "Asahel", "Ahimaaz", "Cushi", "Hadoram", "Josiah", "Joram", "Elika", "Ittai", "Benaiah", "Uriah", "Shammah"]
## The pilgrims as people. top: no name holds more points, or a long day of feeding would lead for hours. What a deed gives beyond it is taken from the others, and nobody falls further below nothing. near: metres from a shrine within which they see a parry or are fed, the other deeds they are told of. lead: points ahead of everybody else that make
## them follow somebody. half: seconds until a deed counts half. call: metres from which a shrine's `each` join, `most` in all. Seconds: time they follow, rest after that,
## pause after any other end, every between two loads, fed until a shrine eats again, told between two lines on what they carried, wave from the first row to the last. foe, alarm: metres to a raider or serpent, from
## whom they follow and from a shrine. gone: how alive the land of a shrine must be for them to stay. They come where all ten do, see `Land.house`. withered: where they follow nobody. help: so many
## carry, to a store within `reach` metres more than its own. feed: pots. sing: the hours of the day.
const MULTITUDE := {top = 100.0, near = 60.0, lead = 10.0, half = 1200.0, call = 30.0, most = 50, each = 10, time = 720.0, rest = 180.0, pause = 10.0, foe = 40.0, alarm = 60.0,
	gone = 0.35, withered = 0.25, help = 10, reach = 80.0, every = 2.0, feed = 10, fed = 120.0, told = 10.0, wave = 1.5, sing = Vector2(0.74, 0.88),
	points = {raid_won = 30.0, felled = 10.0, parry = 2.0, worm_ridden = 20.0, rank = 25.0, called = 25.0, fed = 15.0, plague = 10.0, sold = -20.0, goat = -30.0}}
## The temple of Solomon. stages: what each wants, for one person, see `temple_cost`. gifts: each is given once, in the order the crew chooses, and adds `gain` to 1 for its key in `MODS`. None of them may
## touch a key that earns, or campaigns fall under 30 hours. Pilgrims who fetch: keep: of each good they leave in the stores, carry: items a second for each of them, most: how many go, every: seconds from one
## walk to the next. stop: goods a second of each kind out of a chariot stop that touches it. reach: metres from the desk to use it, desk: where that is from the middle, ahead and right.
const TEMPLE := {keep = 200, carry = 0.1, most = 100, every = 10.0, stop = 40, reach = 5.0, desk = Vector2(14.6, 5.0),
	stages = [
		{name = "The foundation", cost = {sand = 15000, steel = 2500}},
		{name = "The great court", cost = {plate = 25000, gear = 8000}},
		{name = "The molten sea", cost = {wire = 20000, water = 20000}},
		{name = "The porch", cost = {steel = 8000, frame = 1500}},
		{name = "The holy place", cost = {glass = 30000, canned = 12000}},
		{name = "The inner house", cost = {circuit = 18000, essence = 10000, core = 5000}},
		{name = "The golden roof", cost = {refined = 60000, frame = 5000, motor = 5000}}],
	gifts = {
		strength = {name = "Strength", say = "Eyes, bows and watchmen strike %d%% harder", key = "strike", gain = 0.15},
		storehouse = {name = "The storehouse", say = "Stores hold %d%% more", key = "stores", gain = 0.20},
		feet = {name = "Feet like hinds'", say = "Everybody walks and runs %d%% faster", key = "pace", gain = 0.05},
		waters = {name = "Still waters", say = "Wounds heal %d%% faster", key = "heal", gain = 0.50},
		pastures = {name = "Green pastures", say = "Withered land heals %d%% faster", key = "land_heal", gain = 0.50},
		quiet = {name = "Quiet resting places", say = "Serpents hear %d%% less", key = "serpent_ears", gain = -0.15},
		lamps = {name = "Lamps of gold", say = "Everything needs %d%% less power", key = "draw", gain = -0.10}}}
static func temple_cost(stage: int, crew: int, k := 1.0) -> Dictionary:
	var r := {}; if stage >= 0 and stage < TEMPLE.stages.size(): for i in TEMPLE.stages[stage].cost: r[i] = maxi(5, int(snappedf(TEMPLE.stages[stage].cost[i] * lerpf(1.0, CREWS[crew].cost, 0.6) * k, 5.0)))
	return r
static func temple_says(gift: String) -> String: var g: Dictionary = TEMPLE.gifts[gift]; return g.say % roundi(absf(g.gain) * 100.0)
const MARKET_RECOVERY := 540.0     ## seconds for a flooded price to recover by ~63 %
const MARKET_BACK := 0.01          ## a price this near to the full one counts as back, see `World.price_back`
## Merchants camped in the garden from rank `level` on. `sample` of one item raises its price as if `lift` of its depth had not been sold, less the more
## people there are (their number to the power of `crowd`), and never above `high` of its value. They stand near to far metres from home, `apart` from where they were, on ground no more than `flat` uneven.
const CARAVAN := {level = 2, sample = 20, high = 1.25, lift = 0.9, crowd = 0.85, reach = 7.0, near = 220.0, far = 600.0, apart = 250.0, room = 7.0, flat = 1.6}
## Seven fat years and seven lean ones, foretold in a dream, for two goods the crew has `made` so many of. From rank `level` on. Seconds: first, rest until a dream may come, wake from waking to the dream, soon from
## the dream to the fat years, seven for each kind. fat, lean: times the value that is paid then. thin: how much of a good
## the market takes in the lean years before its price falls, against other times, less the more people there are (their number to the power of `crowd`).
const YEARS := {level = 3, first = Vector2(900, 1800), rest = Vector2(5400, 7800), wake = 5.0, soon = 300.0, seven = 840.0, goods = 2, made = 60, fat = 0.4, lean = 3.0, thin = 0.5, crowd = 0.3}

## Trade with the gardens of friends, see the part `harbour`. A ship has `hold` stacks of room. What comes from friends is carried ashore for `ashore`
## talents' worth in a minute at rank 0, `grows` times as much with every rank and more in a larger crew, and `heap` minutes of it are made up for at
## once. So a finished world cannot flood a new one. Nor can those goods be sold, see `Sim.stock`.
const SHIPS := {hold = 8, ashore = 20.0, grows = 1.45, heap = 30.0, out = 12, friends = 16}
static func ashore(level: int, crew: int) -> float: return SHIPS.ashore * pow(SHIPS.grows, level) * float(CREWS[crew].cost)

const CONTRACT_WARN := 300.0       ## seconds before an accepted contract runs out: the crew is told, and its clock turns red

## Original great houses. comp = raid mix weights.
const HOUSES := [
	{name = "House of Hiddekel", color = Color("8f1d1d"), motto = "Thou art weighed, and found wanting.", wants = ["refined", "canned", "steel", "bread"], comp = {raider = 6, gunner = 1, champion = 2}},
	{name = "House of Gihon", color = Color("2c5aa0"), motto = "A time to keep silence.", wants = ["glass", "circuit", "core"], comp = {raider = 3, duelist = 4, saboteur = 1}},
	{name = "House of Pison", color = Color("c9a227"), motto = "The gold of that land is good.", wants = ["canned", "essence", "elixir", "wine"], comp = {raider = 3, gunner = 5}},
	{name = "House of Euphrates", color = Color("3d7a3a"), motto = "The roots break the stone.", wants = ["water", "bile", "motor", "cake"], comp = {raider = 3, saboteur = 5, duelist = 1}},
]
## shield: fast attacks bounce off, slow heavy attacks get through. lead: leads a raid of the house with that number. thing: nobody, it is only in the way, see `Raids`.
const ENEMIES := {
	raider = {name = "Raider", hp = 60.0, dmg = 11.0, speed = 4.6, range = 2.4, wind = 0.55, cd = 1.5, shield = false, cost = 1.0},
	duelist = {name = "Shrouded duelist", hp = 85.0, dmg = 16.0, speed = 4.2, range = 2.6, wind = 0.6, cd = 1.7, shield = true, cost = 2.0},
	gunner = {name = "Dart gunner", hp = 45.0, dmg = 8.0, speed = 4.0, range = 22.0, wind = 0.8, cd = 2.2, shield = false, cost = 1.6},
	saboteur = {name = "Saboteur", hp = 50.0, dmg = 20.0, burn = 90.0, speed = 6.0, range = 2.6, wind = 1.6, cd = 3.0, shield = false, cost = 1.8},
	champion = {name = "Champion of wrath", hp = 420.0, dmg = 30.0, speed = 3.6, range = 3.2, wind = 0.9, cd = 2.0, shield = true, cost = 6.0, firm = true},
	chief0 = {name = "Breaker of gates", hp = 540.0, dmg = 24.0, speed = 3.6, range = 3.2, wind = 0.9, cd = 2.0, shield = true, cost = 8.0, lead = true},
	chief1 = {name = "Thief in the night", hp = 440.0, dmg = 22.0, speed = 4.6, range = 2.8, wind = 0.7, cd = 1.5, shield = true, cost = 8.0, lead = true},
	chief2 = {name = "Master of the bow", hp = 480.0, dmg = 12.0, speed = 4.0, range = 22.0, wind = 0.7, cd = 1.8, shield = false, cost = 6.0, lead = true},
	chief3 = {name = "Layer of snares", hp = 480.0, dmg = 24.0, burn = 80.0, speed = 5.4, range = 2.8, wind = 1.3, cd = 2.6, shield = false, cost = 6.0, lead = true},
	cover = {name = "Shield on wheels", hp = 140.0, dmg = 0.0, speed = 4.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 1.0, firm = true, thing = true},
	## a captain is an enemy to every weapon, the rest of him is in CAPTAINS. His health here is out of reach, so that nobody's own machine decides that he falls
	agag = {name = "Agag", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	agag_shade = {name = "Shrouded one", hp = 10.0, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 0.0, firm = true, captain = true},
	og = {name = "Og of Bashan", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	tubal = {name = "Tubal-cain", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	nimrod = {name = "Nimrod", hp = 1e6, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 20.0, firm = true, captain = true},
	works = {name = "Manna works", hp = 600.0, dmg = 0.0, speed = 0.0, range = 0.0, wind = 1.0, cd = 9.0, shield = false, cost = 1.0, firm = true, thing = true, girth = 4.0},   # last: see `Wire.SUBS`. It stands still, see the part `diggings`, which has its `hp` by field. girth: metres from its middle at which a blow meets it
}
const PLAYER_HP := 100.0
## Steps climbed after the last rank.
static func legend(taken: float, reserve: float) -> int: return maxi(0, floori((taken / reserve - 1.0) / LEGEND + 0.000001))
## Spice taken at the current rank or step, and at the next: [from, to].
static func climb(rank: int, taken: float, reserve: float) -> Array:
	if rank + 1 < PROPHECIES.size(): return [PROPHECIES[rank].pct * reserve, PROPHECIES[rank + 1].pct * reserve]
	var n := legend(taken, reserve); return [(1.0 + n * LEGEND) * reserve, (1.0 + (n + 1) * LEGEND) * reserve]
## What a crew has to give, besides digging, for this rank: see the part `offering`.
static func offer(rank: int, crew: int, k := 1.0) -> Dictionary:
	var r := {}; if rank < 1 or rank >= PROPHECIES.size(): return r
	for i in PROPHECIES[rank].get("offer", {}): r[i] = maxi(5, int(snappedf(PROPHECIES[rank].offer[i] * float(CREWS[crew].cost) * k, 5.0)))
	return r
static func title(rank: int, taken: float, reserve: float) -> String: var n := legend(taken, reserve) if rank + 1 >= PROPHECIES.size() else 0; return PROPHECIES[rank].title + (" %d" % (n + 1) if n > 0 else "")
## What a decision of the crew stirs up in the house whose land it touches, see the part `wrath`. At first field i belongs to house i % 4, see the part `feuds`.
## Points: dig: the first manna of a load that somebody digs by hand. giant: of one a giant digs where it was set down. load: a load that an autopilot
## brings home, for all of them together never more than one point in `loads` seconds. charter. wreck: a lost harvester hooked on. stronghold: one broken. works: manna works broken.
## filled: a contract, with the rival of whoever is glad of it. failed: a contract. gift: what one takes away again. friend: what is left of all that for a friend.
## Parties: step: wrath that sends one. rest: seconds from one to the next. least, size, crew: how strong, in raiders, in shares of `raid_size`, and for each person
## more within `near` metres. delay: seconds until they are there, off: metres from which they come. lie: metres at which those who lie in wait for a wreck get up.
## cast: metres from the side of a harvester at which chains reach it, hold: seconds until they take its load. linger: seconds they look about once what they came
## for is gone, stay: seconds they are after it at the most, away: seconds they walk off. flee: metres at which an autopilot runs. pay: what is left of what one of them is worth.
## Raids: raid: wrath that sends one, more: for each further person. raid_rest: seconds from one to the next. first: seconds from rank 3 to the first. warn: seconds from full wrath to the
## horn, never less than a hare needs. wave: seconds into the fight until the second wave, wave_size: its share for each further person within `home` metres.
## fair: seconds after which one leaves its whole salvage again, less if it comes sooner: then nobody lives off raids better than when a clock sent them.
## awake: raiders that fit into the messages. never: a `raid_t` above that sends no party either.
const WRATH := {works = 12.0, dig = 16.0, giant = 25.0, load = 0.5, loads = 60.0, charter = 30.0, wreck = 15.0, stronghold = 20.0, filled = 10.0, failed = 15.0, gift = 25.0, friend = 0.5,
	step = 16.0, rest = 300.0, least = 2.0, size = 0.35, crew = 0.55, near = 150.0, delay = Vector2(20, 40), off = 120.0, lie = 30.0, cast = 3.5, hold = 180.0, linger = 30.0, stay = 240.0, away = 40.0, flee = 40.0, pay = 0.2,
	raid = 130.0, more = 0.35, raid_rest = 1800.0, first = 240.0, warn = 60.0, wave = 40.0, wave_size = 0.35, home = 120.0, fair = 3600.0, awake = 40, never = 1e6,
	say = {dig = "The %s saw your %s dig", load = "The %s has counted your loads", charter = "The %s has heard of your charter", wreck = "The %s lies in wait for what you tow", stronghold = "The %s comes to avenge its stronghold", works = "The %s comes for its manna works"}}
## What a house thinks of the crew, -100 to 100, `Sim.rep`. levels: from which number on each begins. gift: what one adds, dearer: how much more the next one to that house costs,
## cool: seconds until that falls back by a step. rival: what is good for one takes this from its rival.
## pays: contracts of a friend and of an ally, of the usual. sworn: how full the measure has to be for a sworn enemy, rest: seconds between two of their raids, large: how much larger they are.
## truce: seconds of peace after a captain has fallen. held: how much smaller a raid is for each stronghold taken from them. A share of these is spent in `Wrath`.
const BONDS := {levels = {sworn = -100.0, hostile = -60.0, neutral = -20.0, friend = 20.0, ally = 60.0}, names = {sworn = "Sworn enemy", hostile = "Hostile", neutral = "Neutral", friend = "Friend", ally = "Ally"},
	works = -6.0, dig = -3.0, giant = -5.0, load = -1.0, loads = 300.0, charter = -8.0, wreck = -4.0, stronghold = -12.0, failed = -8.0, filled = 10.0, gift = 15.0, rival = -8.0, dearer = 2.0, cool = 3600.0,
	pays = {friend = 1.15, ally = 1.3}, sworn = 0.6, rest = 1200.0, large = 1.25, truce = 10800.0, held = 0.2}
## Who leads each house, see the part `leaders`. Each has one of the `aims`, all four different in one garden, and two `traits`, never both of a pair (`against`), which nobody knows at first.
## does: a key of BONDS -> how many times that counts with him, "lower" stands for every deed that lowers what he thinks of you. word: chance that he keeps his word, nerve: how willing he is to go to war,
## each as given here unless a trait says another. In `does`, "heal" is how fast wrongs are forgotten, see OPINIONS. deals: a row of `Parley.weigh` -> how many times it is worth to him.
## broke: when he breaks a pact, as a share of its time. proven: pacts that a faithful one keeps to the end until that is known. notice: deeds that touch a trait until it is known. learned: what the crew is told then.
const LEADERS := {notice = 3, word = 0.8, nerve = 1.0, broke = Vector2(0.3, 0.8), proven = 2, learned = "Now you know the leader of the %s better: %s",
	aims = {
		hoard = {name = "Hoarder", text = "Filled contracts please him more, gifts less.", does = {gift = 0.5, filled = 1.5}, deals = {goods = 1.25, give = 0.85}},
		land = {name = "Landholder", text = "He resents charters and digging on his land more.", does = {charter = 1.5, dig = 1.25, giant = 1.25, load = 1.25}, deals = {passage = 1.5}},
		honour = {name = "Man of honour", text = "Broken works, broken strongholds and failed contracts anger him more.", does = {works = 1.5, stronghold = 1.5, failed = 1.5}, deals = {oath = 1.5}},
		splendour = {name = "Lover of splendour", text = "Gifts please him more, filled contracts less.", does = {gift = 1.5, filled = 0.75}, deals = {give = 1.15}}},
	traits = {
		greedy = {name = "Greedy", text = "Gifts please him more.", against = "proud", does = {gift = 1.5}},
		proud = {name = "Proud", text = "Gifts please him less.", against = "greedy", does = {gift = 0.5}},
		faithful = {name = "Faithful", text = "He nearly always keeps his word.", against = "faithless", word = 0.98},
		faithless = {name = "Faithless", text = "He breaks his word as often as he keeps it.", against = "faithful", word = 0.5},
		vengeful = {name = "Vengeful", text = "Wrongs anger him more and are forgotten slowly.", against = "forgiving", does = {lower = 1.25, heal = 0.5}},
		forgiving = {name = "Forgiving", text = "Wrongs anger him less and are soon forgotten.", against = "vengeful", does = {lower = 0.75, heal = 2.0}},
		bold = {name = "Bold", text = "His house raids sooner.", against = "cautious", nerve = 1.3},
		cautious = {name = "Cautious", text = "His house waits longer before it raids.", against = "bold", nerve = 0.7}}}
## Why a house thinks what it does, see the part `opinions`. last: a reason, by its key in `Wrath.WHY` -> seconds until it has faded away, good and bad alike. default: for the rest.
const OPINIONS := {last = {default = 7200.0, dig = 3600.0, load = 3600.0, giant = 3600.0, wreck = 3600.0, charter = 10800.0, gift = 10800.0, filled = 14400.0, bargain = 10800.0,
	war = 14400.0, treachery = 21600.0, works = 14400.0, stronghold = 14400.0, greeted = 10800.0, slighted = 10800.0, defied = 10800.0, met = 7200.0, refused = 7200.0, silence = 10800.0, stood = 10800.0, against = 10800.0, aside = 7200.0, won = 10800.0, released = 7200.0, courted = 10800.0, caught = 10800.0, trial = 10800.0, captain = 21600.0, broken = 21600.0, told = 7200.0, before = 14400.0}}
## What the houses ask of the crew unasked, see the part `demands`. The greeting: `greet` seconds after rank `from`, `answer` seconds to answer it, counted as done in a world that is above rank `done` without one.
## Demands from rank `level` on: `first` seconds until the first, `every` from the end of one to the next, `time` to answer, a warning `warn` seconds before the end, `retry` if no house can ask.
## share: what is asked is worth, of a first gift. goods: share of demands that ask for goods, of which more than `made` were ever made. neutral: how much likelier a neutral house is to ask.
## The rest: points that an answer, or silence, adds to its favour. rival: what the rival of a house makes of it when you honour or defy it.
const DEMANDS := {from = 1, greet = 20.0, answer = 600.0, done = 3, level = 2, first = Vector2(300, 600), every = Vector2(1500, 2100), time = 900.0, warn = 120.0, retry = 60.0,
	share = 0.5, goods = 0.5, made = 30, neutral = 2, honour = 10.0, plain = 3.0, defy = -10.0, rival = {honour = -5.0, defy = 5.0}, give = 8.0, refuse = -6.0, silence = -12.0}
## The houses fight over fields, see the part `feuds`. From rank `level` on and after the first raid of all: `first` seconds until the first claim, `every` from the end of one to the next, `retry` if
## nothing can be claimed or a matter is open. A house never holds more than `most` fields nor less than `least`. rival: how much likelier the rival of the attacker is to be the one it claims from.
## march: seconds from the crew's answer to the end. help: what taking a side costs, of a first gift. stood, against, aside, silence: favour, the last two with both houses. won: favour more, and the
## pact `pact` for free, once the side that the crew backed has won. chance: of the attacker: even, backed more or less by whom the crew helps, field more for each field it holds more, within least and most.
## From rank `tribute_rank` on a house with `strong` fields asks for `tribute` in place of a demand, worth so much of a first gift, and is `likelier` times as likely to be the one that asks.
const FEUDS := {level = 3, first = Vector2(600, 1200), every = Vector2(2400, 3600), retry = 60.0, most = 4, least = 1, rival = 2, march = 180.0, help = 1.0, stood = 12.0, against = -12.0,
	aside = -3.0, silence = -8.0, won = 6.0, pact = "passage", chance = {even = 0.5, backed = 0.3, field = 0.05, least = 0.1, most = 0.9}, tribute_rank = 4, strong = 3, tribute = 1.0, likelier = 2}
## Envoys of the crew, see the part `envoys`. ranks: one envoy more from each of them. share: what sending one costs, of a first gift. time: seconds a job takes. court: favour for winning a house over, caught: for a
## spy who is found out. jobs: catch: the chance of that. owed: the most debts a house can owe. term: points that a debt is worth in a bargain.
const ENVOYS := {ranks = [3, 6, 9], share = 0.5, time = 1440.0, court = 7.0, caught = -10.0, owed = 3, term = 12.0,
	jobs = {
		court = {name = "Court them", catch = 0.0},
		learn = {name = "Spy on them", catch = 0.2},
		sow = {name = "Stir up a fight", catch = 0.4},
	}}
## Houses that are sworn to the crew, see the part `fealty`. rank: from which one on, most: of the four at once. One swears during the truce for its captain, or as an ally of `favour` for `gifts` first gifts in talents.
## Loyalty runs from 0 to `loyalty` and starts at `start`. It falls by `fall` a minute, times the leader's nerve, and at `warn` the crew is told. rise: what a deed adds. against, rival: when the crew sides against it,
## when its rival swears too. release: points of favour that letting it go costs. shun: seconds in which a house that broke its oath swears none. Every `day` seconds it pays `share` of a first gift. ask: seconds the crew has for a yes or no.
const FEALTY := {rank = 7, most = 3, favour = 60.0, gifts = 3.0, loyalty = 100.0, start = 60.0, warn = 25.0, fall = 0.5, rise = {gift = 25.0, filled = 10.0, side = 15.0, debt = 30.0, helped = 5.0},
	against = -25.0, rival = -15.0, release = -10.0, shun = 7200.0, share = 0.02, day = 1440.0, ask = 30.0}
## The council of the houses, see the part `council`. From rank `rank` on the houses meet every `every` days, on the day after the day of rest, and the first time one day after the crew reached it.
## Two rules are put up for `open` seconds of play, one good for the crew and one a burden, with a warning `warn` seconds before the end. vote: seconds the crew has for its question, if it is more than one.
## A house votes for the burden below a favour of `burden`, for the good rule from `good` on. In between it votes for whichever its leader's aim ranks first in `likes`. silence: favour of every house, if the crew gave no vote.
## decrees: good: for the crew. mods: factors for keys in `MODS`. say: what a player has to know. No two of a pair may name the same key.
const COUNCIL := {rank = 6, every = SABBATH.every, open = 900.0, warn = 120.0, vote = 30.0, burden = -20.0, good = 20.0, silence = -3.0,
	decrees = {
		mills = {name = "Busy mills", say = "Machines work 10% faster", good = true, mods = {machines = 1.1}},
		scribes = {name = "Cheap learning", say = "Research costs 15% less", good = true, mods = {research = 0.85}},
		spades = {name = "Deep spades", say = "Harvesters, giants and spires dig 15% faster", good = true, mods = {digging = 1.15}},
		watch = {name = "Sharp watch", say = "Watching eyes, great bows and watchmen strike 20% harder", good = true, mods = {strike = 1.2}},
		cheap = {name = "Poor market", say = "The market pays 15% less", good = false, mods = {price = 0.85}},
		yoke = {name = "Heavy yoke", say = "Everything needs 10% more power", good = false, mods = {draw = 1.1}},
		wild = {name = "Restless serpents", say = "Serpents come 25% more often", good = false, mods = {serpents = 1.25}},
		barren = {name = "Thin fields", say = "Manna grows back 20% slower", good = false, mods = {regrow = 0.8}},
	},
	likes = {
		hoard = ["mills", "cheap", "spades", "barren", "scribes", "wild", "watch", "yoke"],
		land = ["wild", "scribes", "yoke", "watch", "cheap", "mills", "barren", "spades"],
		honour = ["watch", "yoke", "scribes", "barren", "mills", "wild", "cheap", "spades"],
		splendour = ["scribes", "barren", "spades", "cheap", "mills", "wild", "watch", "yoke"]}}
## Bargains with the houses, see the part `parley`. level: rank from which on they listen. gift: points that one first gift is worth, and `take` the same for what they pay. wants: how much more goods they want are worth to them.
## pacts: cost: points it costs them, peace by how they stand. last: seconds. from: how they must stand at least. foe: what holding back another house does to its favour. again: share of its time from which on a pact can be renewed.
## mood: points for each point of favour. fear: for each fortress held, works broken, their captain down, and the most of it. rival: their rival is your friend. oath: you broke your word, `shame` seconds long, and `broken` is what the one it was given to takes ill.
## purse: gifts' worth of talents a house has to give, back after `refill` seconds. kind: favour for a bargain, once in `calm` seconds. beg: for taking only. quit: for ending a pact.
## pays: of a contract under a trade pact. offers: seconds from one offer of theirs to the next, stands: how long it does, cheap: how much cheaper. goods: share of offers that ask for goods, of which more than `made` were ever made.
const PARLEY := {level = 2, gift = 10.0, take = 11.0, wants = 1.3,
	pacts = {
		peace = {name = "Peace", desc = "No parties and no raids from them", cost = {sworn = 30.0, hostile = 14.0, neutral = 5.0}, last = 3600.0, from = "sworn"},
		passage = {name = "Right to dig", desc = "Digging on their fields costs no favour", cost = 12.0, last = 3600.0, from = "sworn"},
		trade = {name = "Trade pact", desc = "Their contracts pay 15% more and come twice as often", cost = -4.0, last = 5400.0, from = "neutral"},
		aid = {name = "Help in raids", desc = "Their fighters come when another house raids you", cost = 12.0, last = 5400.0, from = "friend"},
		hold = {name = "Hold back a house", desc = "That house sends nobody, and thinks 10 less of you", cost = 20.0, last = 3600.0, from = "neutral"},
	},
	again = 0.25, foe = -10.0, mood = 0.2, fear = {fort = 4.0, works = 3.0, captain = 6.0, most = 15.0}, rival = -8.0, oath = -15.0, shame = 7200.0, broken = -10.0,
	purse = 1.5, refill = 7200.0, kind = 3.0, calm = 1800.0, beg = -5.0, quit = -5.0, pays = 1.15, offers = Vector2(900, 1500), stands = 600.0, cheap = 0.1, goods = 0.34, made = 30}
## War with a house, see the part `war`. arm: seconds from declaring it to its beginning. declared: where their favour is at most once it is. glad: what their rival makes of it. peace: points that peace costs them more in a war.
## treachery: an attack without a war: what it takes from their favour, and worst: where that is at most, by how they stood. others: what every other house takes ill.
## league: seconds for which those who join them stand together, joins: below which favour a house does, and their rival below hostile. share: of a raid that comes along from another house, after: seconds into the fight.
## warn: metres from works, a fortress or a gate at which one is told, again: seconds until the next time.
const WAR := {arm = 120.0, declared = -30.0, glad = 5.0, peace = 10.0, treachery = -50.0, worst = {sworn = -40.0, hostile = -40.0, neutral = -40.0, friend = -55.0, ally = -70.0}, others = -15.0,
	league = 7200.0, joins = 0.0, share = 0.5, after = 25.0, warn = 70.0, again = 600.0}
## How raiders fight, see native/src/foes.rs. firm: seconds in which a slow blow does not stagger again whom one has staggered.
## guard: quick blows in a row that make a raider raise theirs, up: seconds it stays up, open: seconds they are open after it. aside: metres they step from a slow blow they see coming,
## again: seconds until they can once more. ring: how many strike at one person at once, the others go round to the back at `round` metres.
const FIGHT := {firm = 4.0, guard = 2, up = 1.1, open = 0.9, aside = 2.4, again = 5.0, ring = 2, round = 4.5}
## How each house attacks, by its number: way: see `Raids.WAYS`. Leaders come from rank `lead` on. toll: seconds to pay, price: of what a gift costs. ally: seconds until those who help are there, and how many.
## warn: seconds from the horn to the raiders. front: share of a siege that walks ahead with halos. behind: archers for each shield on wheels, covers: how many of those at most.
## Ambush: near: seconds from setting out to the blow, no horn tells of them, low: the last of these, in which lamps within `dim` metres burn low. night: hours between which they set out,
## dawn: when they flee, wait: seconds they wait for a night at most. off: metres from whom they hunt to where they rise. few: how large they are if nobody is at home, ambush: if somebody is.
const RAIDS := {lead = 5, way = ["wall", "hunt", "shoot", "sap"], toll = 60.0, price = 1.5, ally = 20.0, allies = Vector2i(2, 4), warn = 45.0, front = 0.4, behind = 4, covers = 4,
	near = 60.0, low = 12.0, dim = 32.0, night = Vector2(0.78, 0.10), dawn = 0.25, wait = 1200.0, off = 38.0, few = 0.6, ambush = 0.75, leave = 20.0}
## Raiders' worth of trouble for one person at a rank. Two come to look at a newcomer, three at rank 3, a finished planet draws two dozen.
## The prayer before a raid, see the part `prayer`. hold: seconds on the knees, near: metres from home, late: seconds of an ambush in which one still can. ward: how much less
## harm, might: how much harder a blow, more: what each friend who prayed adds to both, most: all of them together.
const PRAYER := {hold = 8.0, near = 120.0, late = 20.0, ward = 0.15, might = 0.1, more = 0.03, most = 0.09}
## The sword of light. rest: seconds until the same player can call it again, crew: more of them for every friend. reach: metres. fall: seconds from the call to the blow. great: the
## share it takes of the health of champions, leaders and shields on wheels, captain: a blow against a captain. near: metres in which others lose their footing, next: in which it takes another when he fell before it.
const SWORD := {cost = {refined = 10}, rest = 30.0, crew = 4.0, reach = 45.0, fall = 0.55, great = 0.35, captain = 120.0, near = 4.0, next = 8.0}
static func raid_size(rank: int) -> float: return 3.0 + (rank - 3) * (1.6 if rank > 3 else 0.5)
## Serpents that nobody called and that want your buildings: from which rank on, and seconds from one to the next.
const ROGUE := {rank = 4, every = Vector2(1500, 2400)}
const LIGHT_DMG := 18.0
const HEAVY_DMG := 42.0
const WORM_HP := 900.0

static func ach() -> Dictionary: return ACHIEVEMENTS
## A trial of arms: the captain of an ally or a sworn house is fought without war and without treachery, see the part `war`. favour: from which on they agree,
## time: seconds of play for which it holds, honour: what they think more of you when he has lost.
const TRIAL := {favour = 60.0, time = 1800.0, honour = 5.0}
## The three ways to win the game of houses, see the part `crowns`. sworn: houses sworn at once, rank: from which one on peace is counted, days: how many of them,
## later: how much of `gain` every further garden adds on top. Of each way key: which of MODS, gain, say: how that is said, deed: one of ACHIEVEMENTS.
const CROWNS := {sworn = 3, rank = 9, days = 7.0, later = 0.25, of = {
	sword = {name = "Won by the sword", key = "machines", gain = 0.08, say = "Machines work %d%% faster", deed = "crown_sword"},
	gold = {name = "Won by gold", key = "price", gain = 0.10, say = "The market pays %d%% more", deed = "crown_gold"},
	peace = {name = "Won by peace", key = "digging", gain = 0.08, say = "Harvesters and spires dig %d%% faster", deed = "crown_peace"}}}

const ACHIEVEMENTS := {
	first_grain = {name = "It Gets Everywhere", desc = "Sift your first manna"},
	first_plate = {name = "Man of Steel", desc = "Technically it is iron"},
	first_belt = {name = "The Factory Must Grow", desc = "Place a stream"},
	belts_500 = {name = "Pasta Night", desc = "Have 500 streams running"},
	first_sale = {name = "Capitalism Finds a Way", desc = "Sell something"},
	one_grain = {name = "Priced to Move", desc = "Sell exactly one unit of raw manna"},
	million = {name = "Parable of the Talents", desc = "Hold 1,000,000 talents"},
	first_harvester = {name = "Heavy Machinery Licence", desc = "Drive a harvester"},
	full_hopper = {name = "Topped Off", desc = "Fill a hopper to the brim by hand"},
	eaten = {name = "Business Expense", desc = "Lose a harvester to a serpent"},
	leviathan_eaten = {name = "Material Write-Off", desc = "Lose a giant to the old serpent"},
	close_call = {name = "Not Today", desc = "Get a harvester to rock with a serpent right behind"},
	autopilot = {name = "Look, No Hands", desc = "Put a harvester on autopilot"},
	fleet = {name = "Convoy", desc = "Run 10 harvesters at once"},
	first_kill = {name = "First Blood, Second Shift", desc = "Defeat a raider"},
	slow_blade = {name = "Slow to Anger", desc = "Break through a halo with a heavy attack"},
	parry = {name = "En Garde, Supply Chain", desc = "Parry an attack"},
	parry_10 = {name = "Untouchable", desc = "Parry 10 attacks without being hit"},
	champion = {name = "Regime Change", desc = "Defeat a house champion"},
	raid_clean = {name = "Not a Scratch", desc = "Win a raid without losing a building"},
	raids_25 = {name = "They Never Learn", desc = "Win 25 raids"},
	worm_seen = {name = "More Subtil", desc = "See a serpent surface. Survive."},
	worm_ride = {name = "Public Transit", desc = "Ride a serpent"},
	worm_ride_far = {name = "Frequent Rider", desc = "Ride a serpent for 2 kilometres"},
	worm_kill = {name = "Bruise Thy Head", desc = "Overcome the crooked serpent"},
	worm_pen = {name = "Domesticated, Sort Of", desc = "Raise serpents in a basket"},
	worm_escape = {name = "Free-Range", desc = "Let a hungry serpent break out"},
	catapult = {name = "Assisted Migration", desc = "Get launched by a catapult"},
	catapult_far = {name = "Lawn Dart", desc = "Fly more than 150 metres"},
	thopter = {name = "Wheel Within a Wheel", desc = "Fly a wheel of eyes"},
	dove = {name = "And Be at Rest", desc = "Glide 500 metres without one beat of the wings"},
	eagle = {name = "On Eagles' Wings", desc = "Seize somebody with the great eagle"},
	self_sold = {name = "For One Morsel of Meat", desc = "Lie down in a stream and be sold"},
	pilgrims = {name = "Cult Following", desc = "House 50 pilgrims"},
	half = {name = "Glass Half Empty", desc = "Take half of what the garden held when you landed"},
	statue = {name = "Humble", desc = "Build the Colossus"},
	solomon = {name = "Exceeding Magnifical", desc = "Finish the temple of Solomon"},
	messiah = {name = "The Whole Garden", desc = "Take as much as the garden held when you landed"},
	ng_plus = {name = "Not My First Garden", desc = "Begin a second garden"},
	fishing = {name = "I Go a Fishing", desc = "Take a fish out of the river"},
	stater = {name = "The Tribute Money", desc = "Open the mouth of the right fish", secret = true},
	draught = {name = "And Yet the Net Was Not Broken", desc = "Land 153 fish by hand between you", secret = true},
	fishers = {name = "Fishers of Men", desc = "Take a friend out in a fishing boat"},
	great_fish = {name = "Drawn Out with an Hook", desc = "Land the great fish"},
	feast = {name = "My Cup Runneth Over", desc = "Keep a feast with a friend"},
	eight = {name = "Full Crew", desc = "Play with 8 people at once"},
	clock_30 = {name = "Shift Lead", desc = "Work the same garden for 30 hours"},
	egg_rhythm = {name = "Out of Step", desc = "Sneak across open ground for a full minute. The serpents are confused.", secret = true},
	egg_duck = {name = "Fowl of the Air", desc = "Kneel before true nobility", secret = true},
	egg_pyramid = {name = "So That's How", desc = "Find the tiny pyramid. 23,426 bricks. Somebody counted.", secret = true},
	egg_box = {name = "Touch Not the Ark", desc = "Keep your hand in the ark for 20 seconds", secret = true},
	egg_monkey = {name = "Default Deity", desc = "Find the shrine to the first model", secret = true},
	egg_ghola = {name = "Lazarus", desc = "Die 10 times. Get back to work.", secret = true},
	egg_code = {name = "Up Up Down Down", desc = "Some rituals are older than the garden", secret = true},
	egg_name = {name = "In the Book", desc = "Arrive with a name the garden remembers", secret = true},
	egg_night = {name = "Moonlighting", desc = "Stand on the highest rock at midnight", secret = true},
	treasury = {name = "Treasures of Darkness", desc = "Open the lost treasury"},
	crown_sword = {name = "They That Take the Sword", desc = "Have three houses sworn to you at once"},
	crown_gold = {name = "The Borrower Is Servant", desc = "Have all four houses owe you a debt at once"},
	crown_peace = {name = "Peace, Be Still", desc = "Keep seven days of peace with the great houses"},
}

## The guide: one new idea per step, each at the moment it is needed. `why` is the one thing the step cannot show by itself.
## goal: how much of it. mark: what the marker in the world and on the radar points at.
## rank: needed first (steps about research take it from there), until then the card counts the spice that is missing. to: draws a dotted way from the mark to there. pick: the building, item or tech to
## light up in the window the step opens. Finished steps are recognised in `Sim._done`, so order of play is free.
const OBJECTIVES := [
	{id = "shack", text = "Pitch your cottage on rock with {build}", why = "Stores and a bed. Build the rest yourself.", goal = 1, mark = "", pick = "shack"},
	{id = "reach", text = "Walk to the golden field", why = "", goal = 1, mark = "spice"},
	{id = "sift", text = "Hold {hit} to sift manna", why = "", goal = 40, mark = ""},
	{id = "deposit", text = "Unload at your cottage with {use}", why = "", goal = 1, mark = "hub"},
	{id = "mast", text = "Build a trade mast with {build}", why = "Without one nobody buys from you", goal = 1, mark = "hub", pick = "mast"},
	{id = "sell", text = "Sell the manna with {market}", why = "", goal = 1, mark = "", pick = "raw_spice"},
	{id = "ore", text = "Hold {hit} on the iron vein", why = "", goal = 20, mark = "ore_fe"},
	{id = "miner", text = "Place an ore miner on the vein with {build}", why = "", goal = 1, mark = "ore_fe", pick = "miner"},
	{id = "smelter", text = "Place a refiner's fire near the miner", why = "A few steps towards your cottage", goal = 1, mark = "miner", pick = "smelter"},
	{id = "belt", text = "Draw a stream from the miner to the fire", why = "Items run the way the arrows point", goal = 1, mark = "miner", to = "smelter", pick = "belt1"},
	{id = "feed_hub", text = "Draw a stream from the fire to your cottage", why = "Buildings are paid from your stores", goal = 10, mark = "smelter", to = "hub", pick = "belt1"},
	{id = "wire", text = "Build the same line on copper, set to wire with {use}", why = "", goal = 16, mark = "ore_cu", pick = "miner"},
	{id = "more", text = "Build a second iron line, for three fires in all", why = "Waiting for something? Build its line twice.", goal = 3, mark = "ore_fe", pick = "miner"},
	{id = "port", text = "Place a wellhouse and set it to plates with {use}", why = "It sends goods from your stores onto streams", goal = 1, mark = "hub", pick = "port"},
	{id = "gear", text = "Lead a stream from the wellhouse through a craftsmen's hall and home", why = "One machine's product feeds the next", goal = 10, mark = "port", pick = "assembler"},
	{id = "squat", text = "Drive the squatters from the vein", why = "Defeat them all, then hold {use} at their banner", goal = 1, mark = "squat"},
	{id = "room", text = "Build a whole room against your cottage", why = "Shelter for a bed and shelves", goal = 1, mark = "hub", pick = "room"},
	{id = "study", text = "Build a scriptorium with {build}", why = "All research happens there", goal = 1, mark = "hub", pick = "study"},
	{id = "power", text = "Build a wind flower", why = "Without enough power, machines run slower", goal = 1, mark = "", pick = "turbine"},
	{id = "tech_harvester", text = "Research the harvester at the scriptorium with {use}", why = "", goal = 1, mark = "study", pick = "harvester"},
	{id = "garage", text = "Build an ark near your cottage", why = "Leave open ground in front of its gate", goal = 1, mark = "hub", pick = "garage"},
	{id = "harvester", text = "Buy a harvester at the ark and drive it with {use}", why = "", goal = 1, mark = "harvester", pick = "harvester"},
	{id = "pad", text = "Dig 300 manna and unload on a harvester pad", why = "Serpent coming? Drive onto rock.", goal = 300, mark = "pad", pick = "pad"},
	{id = "wreck", text = "Hook the lost harvester with {use} and tow it home", why = "Follow the smoke. Its load is yours, but towing is loud.", goal = 1, mark = "wreck"},
	{id = "refine", text = "Lead manna through a refinery to your cottage", why = "Research it first. 3 raw sell for 6, refined for 11.", goal = 50, mark = "pad", pick = "refinery"},
	{id = "lift", text = "Lead refined manna into a Tower of Babel", why = "Research it first. Selling a lot lowers the price.", goal = 1, mark = "", pick = "seller"},
	{id = "stake", text = "Plant a ram's horn in deep grass with {plant}", why = "Research it first. Stand clear of it.", goal = 1, mark = "deep", pick = "thumpers"},
	{id = "raid", rank = 3, text = "Survive a raid. {swap} draws your sword", why = "Hold {hit}: a slow blade passes halos", goal = 1, mark = ""},
	{id = "charter", rank = 3, text = "Buy the charter for a second field with {market}", why = "Fields run dry spot by spot", goal = 1, mark = "hub"},
	{id = "auto", text = "Research the autopilot and switch it on with {auto}", why = "Rogue serpents still catch its harvesters", goal = 1, mark = "harvester", pick = "autopilot"},
	{id = "steel", text = "Smelt 50 steel", why = "It uses up residue, which blocks refineries", goal = 50, mark = "", pick = "steelwork"},
	{id = "house", rank = 3, text = "Break the hold of a house", why = "Nobody can build there while its banner stands", goal = 1, mark = "hold"},
	{id = "circuit", text = "Make 40 circuits", why = "Make glass from white sand", goal = 40, mark = "", pick = "electronics"},
	{id = "captain", rank = 8, text = "Defeat a captain in his keep", why = "It makes your works stronger for good. Declare war on his house first", goal = 1, mark = "keep"},
	{id = "serpent", rank = 6, text = "Wake the crooked serpent and overcome it", why = "What the captains leave breaks its guards", goal = 1, mark = ""},
	{id = "messiah", text = "Take all the manna this garden first held", why = "", goal = 1, mark = ""},
]
## The first rank at which one of these fields can be had by charter.
static func charter_rank(fields: Array) -> int: return fields.filter(func(i): return ERGS[i].charter > 0).reduce(func(n, i): return mini(n, ERGS[i].level), PROPHECIES.size())
## The rank a step needs first: that of the research it is about, or its own.
static func step_rank(i: int) -> int:
	var d: Dictionary = OBJECTIVES[i]; var k: String = d.get("pick", ""); if BUILDINGS.has(k) and not TECHS.has(k): k = BUILDINGS[k].get("tech", "")
	return maxi(d.get("rank", 0), TECHS[k].level if TECHS.has(k) else 0)
## A port keeps back what buildings are made of. Everything else is there to be sent out.
static func port_keep(item: String) -> int:
	for k in BUILDINGS: if BUILDINGS[k].get("cost", {}).has(item): return PORT_KEEP[1]
	return PORT_KEEP[0]
## Whether a port can have this word for how much it leaves. It may come from a stranger's tablet.
static func port_word(r: String) -> bool: return r.length() <= 5 and r.is_valid_int() and str(int(r)) == r and int(r) >= 0 and int(r) <= PORT_MOST
static func _word(x: Variant) -> bool: return x is String or x is StringName   # the keys of a table are the second
## What a crew can save up for, see Sim.goals. kind: "tech", "build" for one building, "buy" for a vehicle.
static func is_goal(kind: Variant, id: Variant) -> bool:
	if not _word(kind) or not _word(id): return false
	match kind:
		"tech": return TECHS.has(id)
		"build": return BUILDINGS.has(id) and id not in ["hub", "hatch"] and BUILDINGS[id].kind != "belt" and BUILDINGS[id].get("per", 1) < 2   # nobody saves up for a length of stream
		"buy": return SOLD_AT.has(id)
	return false
static func goal_name(kind: String, id: String) -> String: return TECHS[id].name if kind == "tech" else BUILDINGS[id].name if kind == "build" else ware(id).name
## The technology it needs first, or "".
static func goal_needs(kind: String, id: String) -> String: return BUILDINGS[id].get("tech", "") if kind == "build" else id if kind == "buy" else ""
## A vehicle, as the market offers it. The price is for one alone, and a harvester's grows with the fleet.
static func ware(k: String) -> Dictionary:
	match k:
		"harvester": return {name = "Manna harvester", cost = HARVESTER_COST, price = HARVESTER_PRICE}
		"thopter": return {name = "Wheel of eyes", cost = THOPTER.cost, price = THOPTER.price}
		"boat": return BOAT
	return BIRDS[k] if BIRDS.has(k) else GIANTS[k]
static func step(id: String) -> int:
	for i in OBJECTIVES.size(): if OBJECTIVES[i].id == id: return i
	return OBJECTIVES.size()
## The steps of saves from before 0.3.0, which counted positions.
const OLD_STEPS := ["sift", "deposit", "ore", "sell", "miner", "smelter", "feed_hub", "power", "gear", "tech_harvester", "harvester", "pad", "refine", "lift", "raid", "auto", "messiah"]

## Item names <-> 1-based numbers used by the Rust core and the network.
static var KEYS: Array = [""] + ITEMS.keys()
static var IDX := _index()
static func _index() -> Dictionary:
	var r := {"": 0}; var i := 1
	for k in ITEMS: r[k] = i; i += 1
	return r

## Where the sun stands. The sky draws it there and shade falls from there.
static func sun_dir(clock: float) -> Vector3:
	var a := (clock - 0.25) * TAU; return Vector3(cos(a) * 0.92, sin(a) * 0.86, 0.42 + 0.10 * sin(a)).normalized()

static func erg_center(i: int) -> Vector2:
	var e: Dictionary = ERGS[i]
	return Vector2.from_angle(deg_to_rad(e.ang)) * float(e.dist)

static func harvester_price(owned: int, crew: int) -> float:
	return HARVESTER_PRICE * pow(HARVESTER_GROWTH, owned * 10.0 / float(CREWS[crew].fleet))

static func tech_cost(id: String, crew: int) -> float: return float(TECHS[id].cost) * float(CREWS[crew].cost)
## Whether the crew may build or make this. "also" names other research that will do.
static func knows(d: Dictionary, techs: Variant) -> bool: return techs.has(d.writ) if d.has("writ") else not d.has("tech") or techs.has(d.tech) or d.get("also", []).any(func(t): return techs.has(t))
## What a building costs these people. Gifts cost nothing, see `Sim.gifts`.
static func build_cost(type: String, gifts: Dictionary, covenant := "") -> Dictionary: return {} if gifts.has(type) else cost_in(type, covenant)
## What one costs under this covenant, before anything that passes makes it dearer.
static func cost_in(type: String, covenant: String) -> Dictionary: return BUILDINGS[type].cost if BUILDINGS[type].get("per", 1) > 1 else share(BUILDINGS[type].cost, _less(type, covenant))
static func _less(type: String, covenant: String) -> float: return COVENANTS.get(covenant, {}).get("cost", {}).get(type, 1.0)
static func share(cost: Dictionary, k: float) -> Dictionary:
	if k == 1.0: return cost
	var r := {}; for i in cost: r[i] = ceili(cost[i] * k)
	return r
## `CHARIOT` with what one costs under this covenant.
static func chariot(covenant: String) -> Dictionary:
	var k: float = COVENANTS.get(covenant, {}).get("chariot", 1.0); if k == 1.0: return CHARIOT
	return CHARIOT.merged({price = CHARIOT.price * k, cost = share(CHARIOT.cost, k), cart_cost = share(CHARIOT.cart_cost, k)}, true)
## For how many tiles its price is. At half the price for twice as many.
static func _tiles(type: String, covenant: String) -> int: return int(BUILDINGS[type].get("per", 1)) * _free(type, covenant)
static func _free(type: String, covenant: String) -> int: return maxi(1, roundi(1.0 / _less(type, covenant)))
## What the build menu says of it.
static func about(type: String, covenant: String) -> String: return BUILDINGS[type].desc.replace("%d tiles" % BUILDINGS[type].get("per", 1), "%d tiles" % _tiles(type, covenant)) if BUILDINGS[type].get("per", 1) > 1 else BUILDINGS[type].desc
## What one building costs at this place. For a price that is for `per` tiles they take turns, one item each, so that every tile has a whole
## price and gives back just that. At half the price every other one is free.
static func tile_cost(type: String, pos: Vector2i, cost: Dictionary, covenant := "") -> Dictionary:
	var n: int = BUILDINGS[type].get("per", 1); if n < 2 or cost.is_empty(): return cost
	var free := _free(type, covenant); var i := posmod(pos.x + pos.y, n * free); if i % free: return {}
	var k: Variant = cost.keys()[i / free % cost.size()]; return {k: cost[k]}
## A whole line of them, `path` holds [tile, rot].
static func line_cost(type: String, path: Array, cost: Dictionary, covenant := "") -> Dictionary:
	var r := {}; for q in path: var c := tile_cost(type, q[0], cost, covenant); for k in c: r[k] = r.get(k, 0) + c[k]
	return r
## The same, dearer or cheaper. Whoever makes building cheaper has to give back less as well, see `Sim.back`.
static func scaled(cost: Dictionary, k: float) -> Dictionary:
	if k == 1.0: return cost
	var r := {}; for i in cost: r[i] = ceili(cost[i] * k)
	return r
## Where research, vehicles and gear come from. An old hub does the work of the first two.
const HUB_DOES := ["study", "garage", "airfield", "workshop"]
static func charter_cost(e: int, crew: int) -> float: return float(ERGS[e].charter) * float(CREWS[crew].cost)
static func tech_items(id: String, crew: int, k := 1.0) -> Dictionary:
	var r := {}; var m := lerpf(1.0, float(CREWS[crew].cost), 0.6)
	for i in TECHS[id].items: r[i] = ceili(ceilf(TECHS[id].items[i] * m) * k)
	return r

static func recipes_for(machine: String) -> Array:
	var r := []
	for k in RECIPES:
		if RECIPES[k].machine == machine: r.append(k)
	return r

static func fmt(n: float) -> String:
	var s := str(int(round(absf(n)))); var o := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: o += ","
		o += s[i]
	return ("-" if n < 0 else "") + o

## Ground that is held, see the part `strongholds`. Three values in a row are for the three kinds: squatters, strongholds, keeps. Distances in metres, times in seconds.
## free: outer veins of the plateau nobody sits on, the nearest of each ore, so that the first machines go up as ever. squat: raiders on the four others, from the nearest on. fields: whose rocks a house holds.
## build: nobody builds that near a banner. wake, near: how near somebody must be for a garrison to stand there, and for it to count them. size: its share of `raid_size` at the level of the field, crew: more for each further person.
## see, creep, rest: when it notices somebody, on tiptoe, and on the day of rest. leash: how far from the banner it follows. whole: all back at their posts, then wounds are healed.
## refill: with everybody `far` away, then the fallen are replaced. back: nothing of the crew's on the ground, then it is held again. merchants: not while they camp within so many.
## reach, hold: to cut the banner. pay: what a raider there is worth of the usual. gives: what lies in the camp, by field, 0 for squatters. The first time only, times `reserve` of the crew.
## leaves: what each kind of enemy drops. share: how many of them do, a champion always. lie: until it is gone, pick: how near one walks to take it, most: at once. watch: how far from their tower watchmen go.
const HELD := {free = {ore_fe = 2, ore_cu = 1}, squat = [1, 2, 2, 3], fields = [1, 2, 3], build = 45.0, wake = [65.0, 110.0, 250.0], near = [45.0, 60.0, 60.0], size = 0.8, crew = 0.55,
	see = 26.0, creep = 12.0, rest = 10.0, leash = 45.0, whole = 10.0, far = 90.0, refill = 600.0, back = 1200.0, merchants = 60.0, reach = 3.0, hold = 3.0, pay = 0.2,
	## A house's stronghold is a fortress, see `Forts`. garrison: its guards for one person, never more than `most` (the posts). leash: how far from the banner they follow once
	## one has seen somebody. build: nobody builds nearer. wake: how near somebody must be for them to stand there, near: those so near are counted.
	fort = {garrison = 10, most = 14, leash = 45.0, build = 40.0, wake = 130.0, near = 100.0},
	gives = [{plate = 30, gear = 10}, {steel = 90, circuit = 45}, {steel = 220, circuit = 120, motor = 30}, {steel = 300, circuit = 180, motor = 75}],
	leaves = {raider = "blade_shard", duelist = "shroud", gunner = "quill", saboteur = "ember", champion = "seal"}, share = 0.5, lie = 300.0, pick = 1.8, most = 60, watch = 60.0}
## Visions, see the part `visions`. rank: from which on, every: nights from one to the next at least, dusk, dawn: when the light stands. near: metres from the crew, wide, even: how
## flat the ground is there. Seconds: knees: to kneel until it begins, time: of each, pause: until it can begin again. Metres: reach: to begin it, circle: for friends, leave: too far, danger: no enemy nearer.
## bones: full: how full the measure of a house must be, hour: they come no earlier the next day. men: of light for each player, most, stand: metres from home, hp, harm: of those of an ally.
## wheels: near: metres to the jars, dig: seconds, gives: from a rank on, for a crew of one. statue: blows, reach. writing: power: share of it below which it is wanting, least: machines that wait,
## still: seconds they do, keep: seconds it must be right, fast: all machines for a day. ladder: far: metres to a bed, kneel, reach, quiet: no enemy so near.
const VISIONS := {rank = 3, every = 3, dusk = 0.80, dawn = 0.22, near = Vector2(60, 150), wide = 12.0, even = 7.0, knees = 0.8, reach = 5.0, circle = 14.0, leave = 32.0, danger = 32.0, pause = 3.0,
	time = {bones = 12.0, wheels = 11.0, statue = 12.0, writing = 10.0, ladder = 11.0},
	bones = {full = 0.6, hour = 0.5, men = 2, most = 8, stand = 62.0, hp = 0.8, harm = 0.6},
	wheels = {near = Vector2(120, 260), reach = 3.5, dig = 6.0, gives = [[3, {plate = 30, gear = 10}], [5, {steel = 30, circuit = 12}], [8, {steel = 60, circuit = 30, motor = 8}], [11, {circuit = 80, motor = 25}]]},
	statue = {blows = 4, reach = 4.5}, writing = {power = 0.9, least = 3, still = 15.0, keep = 45.0, fast = 1.06}, ladder = {far = 300.0, kneel = 2.0, reach = 3.5, quiet = 30.0}}
## Watchmen who come along, see the part `watchmen`. reach: from the tower one takes them, slack: what the line adds. fight: how far from their friend they go for somebody, close: for one who sits and has seen nobody.
## jump: from so far behind they are set down `behind` metres after their friend, and on the way home where nobody is within `unseen`. hurry: m/s when they have fallen behind. again: seconds until a fallen one stands at the tower.
## answer: seconds between the blows of an enemy who has nobody else within `answer_far` metres.
const WATCH := {reach = 3.5, slack = 2.0, fight = 20.0, close = 8.0, jump = 60.0, behind = 14.0, unseen = 50.0, hurry = 9.5, again = 120.0, answer = 2.5, answer_far = 3.5}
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
const SCROLLS := {jars = 5, rank = 2, reach = 3.0, slack = 4.0, near = 45.0, help = 1200.0, ring = 60.0, room = 2.5, hall = 6.0, pay = 4000.0, relic = "trophy_manna", writ = "fine_brass", first = Vector2(110, 320)}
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
## The fights of the captains, see the part `captains`. hp: for one person, crew: share more for each further one. step: m/s, turn: rad/s, size: metres round him that walls
## and posts keep clear. acts: len: seconds, hit: after its beginning, shape: ["arc", metres, half angle] | ["line", metres, half width] | ["ring", metres, m/s] |
## ["spot", metres], high: what gets under or over it, guard, parry: whether that holds it, next: seconds to the following one of the row, step: metres he comes nearer
## first, stuck: the weapon stays in the ground after the last of them. rows: [weight, near, far, acts], raged: what an act becomes at half health (`rage`).
## behind, grab: what meets whoever stays at his back, or behind a guard, `near` him for so many seconds. weak: harm while stuck. resist: seconds after a stagger
## in which no parry staggers him. rest: seconds between rows. stop: how near he walks up.
const CAPTAINS := {
	og = {hp = 5500.0, crew = 0.75, step = 2.2, turn = 1.6, size = 1.1, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.4, stop = 3.5, near = 6.0,
		behind = "stamp", behind_after = 2.0, grab = "hand", guard_after = 2.5,
		acts = {
			sweep1 = {len = 1.1, hit = [0.9], shape = ["arc", 5.0, 1.75], high = "low", guard = false, parry = false, dmg = 28.0, next = 1.1},
			sweep2 = {len = 1.8, hit = [0.7], shape = ["arc", 5.0, 1.75], high = "breast", guard = true, parry = true, dmg = 30.0, next = 1.8},
			great = {len = 1.8, hit = [1.4], shape = ["line", 7.0, 0.9], high = "all", guard = false, parry = false, dmg = 60.0, next = 1.8, stuck = true},
			great3 = {len = 1.6, hit = [1.1], shape = ["line", 11.0, 0.9], high = "all", guard = false, parry = false, dmg = 45.0, next = 1.6, step = 2.0, stuck = true},
			stamp = {len = 2.2, hit = [1.1], shape = ["ring", 7.0, 9.0], high = "ground", guard = false, parry = false, dmg = 25.0, next = 2.2},
			hand = {len = 2.4, hit = [1.5], shape = ["arc", 4.2, 0.5], high = "all", guard = false, parry = true, dmg = 35.0, next = 2.4},
			sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, stuck = {len = 3.0}, free = {len = 1.0}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 5.0, ["sweep1", "sweep2"]], [1.0, 0.0, 5.0, ["sweep1", "sweep2", "great"]], [2.0, 2.0, 7.0, ["great"]]],
		raged = {great = ["great3", "great3", "great3"]}},
	## Tubal-cain: the measure of the forge. heat: seconds his hammer stays hot, cold: from one heating to the next, fire: seconds and metres of what it leaves,
	## wet: seconds the anvil is useless with water on it, pour: times each may water it in one fight. See parts/captains/tubal.gd.
	tubal = {hp = 5500.0, crew = 0.75, step = 2.4, turn = 1.8, size = 0.9, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.1, stop = 3.0, near = 5.0,
		behind = "spin", behind_after = 2.0, grab = "beat1", guard_after = 2.5, heat = 25.0, cold = 14.0, fire = [4.0, 1.3], wet = 20.0, pour = 3, knocks = 8, angry = 1.2,
		acts = {
			beat1 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 22.0, next = 0.9, step = 0.8},
			beat2 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 22.0, next = 0.9, step = 0.8},
			beat3 = {len = 1.5, hit = [0.7], shape = ["arc", 4.6, 1.6], high = "low", guard = false, parry = false, dmg = 24.0, next = 1.4, step = 0.8},
			beat4 = {len = 2.0, hit = [1.0], shape = ["arc", 4.4, 0.8], high = "all", guard = true, parry = true, dmg = 36.0, next = 2.0, step = 0.8},
			hot1 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 24.0, next = 0.9, step = 0.8},
			hot2 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 24.0, next = 0.9, step = 0.8},
			hot3 = {len = 1.5, hit = [0.7], shape = ["arc", 4.6, 1.6], high = "low", guard = false, parry = false, dmg = 26.0, next = 1.4, step = 0.8},
			hot4 = {len = 2.0, hit = [1.0], shape = ["arc", 4.4, 0.8], high = "all", guard = false, parry = false, dmg = 36.0, next = 2.0, step = 0.8},
			spin = {len = 2.0, hit = [1.0], shape = ["arc", 4.0, 3.15], high = "low", guard = false, parry = false, dmg = 24.0, next = 2.0},
			tongs = {len = 1.8, hit = [1.1], shape = ["line", 18.0, 0.7], high = "all", guard = false, parry = true, dmg = 24.0, next = 1.8},
			charge = {len = 2.4, hit = [1.0], shape = ["line", 10.0, 1.1], high = "all", guard = false, parry = false, dmg = 40.0, next = 2.4},
			fire = {len = 0.0, guard = false, parry = false, dmg = 7.0},
			sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, fetch = {len = 0.0}, heat = {len = 3.0}, rung = {len = 2.5}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 5.5, ["beat1", "beat2", "beat3", "beat4"]], [1.5, 3.5, 10.0, ["charge"]], [2.0, 6.0, 22.0, ["tongs"]]],
		raged = {}},
	## Nimrod keeps his distance. A line with a fourth number is an arrow: metres a second, so it takes its time. `rain` falls where his way says, `leap` is his jump back.
	nimrod = {hp = 3800.0, crew = 0.75, step = 2.6, turn = 2.4, size = 0.7, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.0, stop = 15.0, near = 6.0,
		behind = "", behind_after = 1e9, grab = "", guard_after = 1e9, close = 5.0, leap = 8.0, leap_wait = 6.0, reach = 4.5, back = 12.0,
		rain_r = 2.0, rain_after = 1.2, rain_wait = 3.5,
		hunt_wait = 2.4, hunt_fly = 1.0, pinned = 1.7, shove = 0.2,
		acts = {
			mark = {len = 1.2, next = 1.2, aim = 8.0},
			arrow1 = {len = 1.0, hit = [0.45], shape = ["line", 32.0, 0.55, 90.0], high = "all", guard = true, parry = true, dmg = 20.0, next = 0.8, aim = 8.0},
			arrow2 = {len = 0.8, hit = [0.25], shape = ["line", 32.0, 0.55, 90.0], high = "all", guard = true, parry = true, dmg = 20.0, next = 0.6, aim = 8.0},
			arrow3 = {len = 1.5, hit = [0.7], shape = ["line", 32.0, 0.55, 90.0], high = "all", guard = true, parry = true, dmg = 30.0, next = 1.1, aim = 8.0},
			long = {len = 2.8, hit = [2.0], shape = ["line", 32.0, 0.8, 60.0], high = "all", guard = false, parry = false, dmg = 55.0, next = 2.8, aim = 8.0},
			rain = {len = 1.6, hit = [0.7], dmg = 25.0},
			hunt = {len = 1.0, guard = true, parry = false, dmg = 10.0},
			staff1 = {len = 1.0, hit = [0.7], shape = ["arc", 3.4, 1.4], high = "breast", guard = true, parry = true, dmg = 22.0, next = 1.0},
			staff2 = {len = 1.1, hit = [0.7], shape = ["arc", 3.4, 1.6], high = "low", guard = false, parry = false, dmg = 24.0, next = 1.1},
			push = {len = 1.4, hit = [0.8], shape = ["line", 3.6, 1.0], high = "all", guard = true, parry = false, dmg = 18.0, next = 1.4},
			leap = {len = 0.9}, sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, stuck = {len = 2.0}, free = {len = 0.6}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 5.0, ["staff1", "staff2", "push"]], [4.0, 4.0, 32.0, ["mark", "arrow1", "arrow2", "arrow3"]], [2.0, 7.0, 32.0, ["long"]]],
		raged = {arrow1 = ["arrow1", "arrow2", "arrow1"]}},
	## answer: what a quick blow (`quick` harm at most) gets while his left blade is ready, which takes `turned` of it, and `lowered` seconds after it nothing is ready. shade: a shrouded one's blow
	agag = {hp = 4200.0, crew = 0.75, step = 2.4, turn = 2.6, size = 0.55, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.3, stir = 0.8, stop = 2.4, near = 4.0, quick = 27.0, turned = 0.25, lowered = 4.0, up = 20.0,
		behind = "three", behind_after = 2.0, grab = "thrust", guard_after = 3.0,
		acts = {
			one = {len = 0.85, hit = [0.6], shape = ["arc", 3.0, 1.4], high = "all", guard = true, parry = false, dmg = 18.0, next = 0.85},
			two = {len = 1.5, hit = [0.45], shape = ["arc", 3.0, 1.4], high = "all", guard = true, parry = false, dmg = 18.0, next = 1.5},
			three = {len = 1.2, hit = [0.8], shape = ["arc", 3.0, 3.15], high = "all", guard = false, parry = true, dmg = 34.0, next = 1.2, stuck = true},
			thrust = {len = 2.0, hit = [1.3], shape = ["line", 6.5, 0.7], high = "all", guard = false, parry = false, dmg = 45.0, next = 2.0, aim = 1.0},
			answer = {len = 1.1, hit = [0.5], shape = ["arc", 3.2, 1.0], high = "all", guard = true, parry = true, dmg = 16.0, next = 1.1},
			shade = {len = 1.2, hit = [0.7], shape = ["arc", 3.0, 0.9], high = "all", guard = true, parry = true, dmg = 8.0, next = 1.2},
			sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, stuck = {len = 1.6}, free = {len = 0.4}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 3.6, ["one", "two", "three"]], [1.0, 0.0, 3.6, ["one", "two", "thrust"]], [2.0, 2.8, 8.0, ["thrust"]]],
		raged = {}},
}

## The crooked serpent, see the part `serpent` and docs/superpowers/plans/2026-12-30-32-crooked-serpent.md. big: times a serpent of the grass. ring: metres from the
## middle of its deep to the body that lies round it. near: metres from the middle within which somebody fights. empty: seconds with nobody there until it lies down again.
## hp: for one, crew: share more for each further one. body: share of a blow that lands anywhere but on the head. rung: the same while its scales are shut. mend: share
## of its health it wins back in a second, by how many of its guards nobody there can break. shy: seconds in which it leans away from whoever struck it.
## open, pinned: seconds its scales stand up after a heavy blow, and that it bears blows after one out of a dash. heal: what a dive gives back. dive: seconds between two.
## fed: share it wins a second from each line of coals, douse: metres within which a blow puts them out, coals: seconds they burn, most: how many lines.
## under, burns: share of its health below which it dives, and breathes. tame: seconds of {use}, reach: metres from its head. gifts: which breaks which guard.
const SERPENT := {big = 2.2, ring = 62.0, near = 100.0, empty = 20.0, hp = 14000.0, crew = 0.7, body = 0.5, rung = 0.05, mend = [0.0004, 0.0006, 0.03, 0.04, 0.05],
	shy = 2.5, open = 8.0, pinned = 5.0, heal = 0.04, dive = 35.0, fed = 0.0004, douse = 5.0, coals = 40.0, most = 4, under = 0.65, burns = 0.30, tame = 3.0, reach = 16.0,
	gifts = ["bed", "step", "eye", "furnace"],
	acts = {
		wake = {len = 6.0},                                                                                       # it comes up all round them. Nothing hurts yet
		circle = {len = 5.0, pace = 14.0},
		strike = {len = 4.8, aim = 0.7, hit = [1.8], lies = [1.8, 3.3], shape = ["line", 0.0, 6.0], over = 8.0, dmg = 65.0},     # its head comes down upon somebody and lies there
		sweep = {len = 3.4, aim = 0.5, hit = [1.2, 2.2], shape = ["arc", 56.0, 1.2], safe = 16.0, high = 0.9, dmg = 45.0},     # along the ground from one side to the other. Jump, or stand by its neck
		swim = {len = 2.5, legs = 4, pace = 13.0, half = 3.0, dmg = 20.0},                                                # under the ground after somebody, a new way each leg
		burst = {len = 5.5, aim = 0.2, hit = [1.8], lies = [2.5, 4.5], shape = ["spot", 7.0], dmg = 70.0},                  # up in a ring of teeth
		caught = {len = 5.0, lies = [0.5, 4.5]},                                                                   # driven up by a blow where it swam
		breathe = {len = 5.0, aim = 0.6, hit = [1.3, 3.3], shape = ["line", 60.0, 3.5], turn = 0.45, dmg = 12.0, every = 0.25},   # a flame that goes from side to side
		coil = {len = 10.0, hit = [9.0], ring = 24.0, gap = 1.0, dmg = 75.0},                                         # it closes round them. Out by the gap before it draws tight
		lay = {len = 0.0}},                                                                                     # it has bowed
	coal = 8.0, spoil = {tooth = 24, bile = 60}}
## Serpents that carry you. near: metres from a horn. come: seconds until one is there. waits: seconds it circles for its rider. again: seconds until one that dived hurt comes back.
## seats: places on the crooked one. keeps: seconds in which serpents of the grass stay away from a field it swam round, wide: metres beyond that field that still count.
const BROOD := {near = 60.0, come = 8.0, waits = 60.0, again = 300.0, seats = 8, keeps = 3600.0, wide = 70.0, hp = 6.0,
	ring = 18.0, skin = 120.0, old = 200.0,   # ring: metres round its rider for one of the usual size. skin: seconds a shed one lies. old: so near the ridden crooked one no old serpent comes
	names = ["Rahab", "Tannin", "Nehushtan", "Ophir", "Shiloah", "Bezer", "Zohar", "Jachin"]}
## What the captains, the crooked serpent and the lost treasury leave for the home: building -> which of `Keep.trophies()`, "skin" or "manna" brings it.
const TROPHIES := {trophy_bed = "bed", trophy_veils = "veils", trophy_antlers = "antlers", trophy_anvil = "anvil", trophy_skin = "skin", trophy_manna = "manna"}
