## The larger happenings: signs and wonders, fruit, plagues, scapegoat, chronicle, law, temple, and the flood with its ark.
extends "res://scripts/data/people.gd"

## The flood, which ends a finished world. The ark: tiles it lies on, seats, reach: metres from its hull to climb aboard, draft: how deep it lies in the water. storeys: the goods of each.
## raft: places aboard without the first storey, most: with all of them.
const ARK := {size = Vector2i(20, 7), reach = 6.0, ramp = Vector3(12.75, 0.0, 7.0), pairs = Vector2(240.0, 40.0), draft = 1.6, seats = 8, raft = 3, most = 8,
	storeys = [{plate = 2000, frame = 400}, {glass = 1000, motor = 300}, {canned = 400, core = 100, elixir = 20}]}
## Seconds: ask: to agree on the rain, time: until the door shuts, dark, choose, hush: what comes after it, past: between two serpents that swim past. Metres: swim: how deep whoever swims
## lies in the water, stand: where whoever swims has ground under their feet again, stall: harvesters stand still in more. eyes: from the feet of whoever swims to the water. rise: [seconds, how high the water stands then]. NAN: the river's own height.
## ask: seconds the table waits for an answer, pause: until it may be asked again after a no. played, away: whoever was here for so many seconds in
## all, the last time not so many ago, has to agree on a server, see `Sim.roster.counts`.
const FLOOD := {ask = 60.0, pause = 300.0, played = 3600.0, away = 604800.0, time = 1200.0, dark = 40.0, choose = 30.0, hush = 3.0, swim = 1.25, stand = 1.1, eyes = 1.15, stall = 1.5, past = 90.0,
	rise = [[0.0, NAN], [480.0, 3.5], [840.0, 5.0], [1080.0, 8.0], [1200.0, 84.0]]}
## How high the water stands after t seconds of rain, straight between the rows and never lower than the river.
static func flood_level(t: float, river: float) -> float:
	var l: Array = FLOOD.rise.map(func(r): return [r[0], river if is_nan(r[1]) else maxf(river, r[1])])
	for i in range(1, l.size()): if t < l[i][0]: return remap(maxf(t, 0.0), l[i - 1][0], l[i][0], l[i - 1][1], l[i][1])
	return l.back()[1]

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

## The commandments, see the part `law`. most: on both tables. hold: seconds one is at least kept once it applies, so that nothing flutters. top: the largest amount it may name. ask: what is
## offered at first. rest: machines that may be told to rest, as many of them are called. many: goods that are counted, all others are weighed ("wire is", but "plates are"). fed: machines that are never stopped: what lives in them would break out.
const LAW := {most = 10, hold = 10.0, top = 1000000, ask = 500, fed = ["worm_pen"],
	rest = {smelter = "refiner's fires", assembler = "craftsmen's halls", refinery = "refineries", miner = "ore miners", sandpump = "whelk pumps", windtrap = "dew lilies", derrick = "manna spires", seller = "Towers of Babel"},
	many = {plate = "iron plates", gear = "gearsets", circuit = "circuits", canned = "pots of manna", motor = "motors", frame = "heavy frames", tooth = "serpent scales", core = "logic cores", brass = "brass fittings", goldwork = "gold fittings"}}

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
