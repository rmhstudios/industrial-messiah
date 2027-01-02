## Research and the psalms, and what they cost.
extends "res://scripts/data/signs.gd"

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

static func tech_cost(id: String, crew: int) -> float: return float(TECHS[id].cost) * float(CREWS[crew].cost)
## Whether the crew may build or make this. "also" names other research that will do.
static func knows(d: Dictionary, techs: Variant) -> bool: return techs.has(d.writ) if d.has("writ") else not d.has("tech") or techs.has(d.tech) or d.get("also", []).any(func(t): return techs.has(t))
static func tech_items(id: String, crew: int, k := 1.0) -> Dictionary:
	var r := {}; var m := lerpf(1.0, float(CREWS[crew].cost), 0.6)
	for i in TECHS[id].items: r[i] = ceili(ceilf(TECHS[id].items[i] * m) * k)
	return r
