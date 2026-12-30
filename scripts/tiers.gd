class_name Tiers extends RefCounted
## Better ones of the same thing, raised where they stand with the trowel (docs/superpowers/specs/2026-12-30-31-tiers-design.md). A tier belongs to one
## building, not to its type: `Factory.B.tier`, and `b.def` is what `row` makes of it. So whatever asks for `b.type` never has to know of tiers, and
## whatever wants a number asks `b.def` and not `Data.BUILDINGS`.
## Each kind of thing grows in its own way, for each has its own shortage. Tier 1 is always what stands in Data.BUILDINGS.

## say: what grows, for the line under a tier: how the number is written, and the key it stands in.
const WAYS := {
	vein = {name = "Deeper", key = "rate", say = "%d a minute"},                ## veins are few: twice as much out of the same ground
	works = {name = "Quicker", key = "rate", say = "%s times as fast"},         ## room and streams are short, and it asks for more power than it saves
	store = {name = "Larger", key = "", say = "Holds %d"},                      ## many small steps, of the material of the age, with nothing to learn
	leaf = {name = "Fuller", key = "power", say = "%d kW"},                     ## costs nothing to run, so more room is what it saves
	fire = {name = "Not consumed", key = "power", say = "%d kW, for the same fuel"},   ## fuel is short: more light of the same fire
	stone = {name = "Harder", key = "hp", say = "Withstands %d"},
	watch = {name = "Sharper", key = "", say = ""},                             ## the third is a choice: far or fierce. It can be changed
	reach = {name = "Wider", key = "", say = ""},                               ## help for more of the works
	road = {name = "Swifter", key = "speed", say = "%d items a minute"},
}
## from: the tier it is raised from, else the one before. cost: of this step alone. tech: what has to be learned. name: only where two stand side by side.
## Everything else takes the place of what the first tier has. More of the lower one is always cheaper in goods and power, tests/unit.gd reckons it.
const OF := {
	miner = {way = "vein", up = [{rate = 120.0, power = -10, cost = {gear = 6, steel = 4}, tech = "veins2"}, {rate = 240.0, power = -26, cost = {motor = 3, frame = 2}, tech = "veins3"}]},
	sandpump = {way = "vein", up = [{rate = 120.0, power = -10, cost = {gear = 8, steel = 4}, tech = "veins2"}, {rate = 240.0, power = -26, cost = {motor = 3, frame = 2}, tech = "veins3"}]},
	windtrap = {way = "vein", up = [{rate = 80.0, power = -7, cost = {glass = 10, steel = 8}, tech = "veins2"}, {rate = 160.0, power = -18, cost = {motor = 4, frame = 2}, tech = "veins3"}]},
	smelter = {way = "works", up = [{rate = 1.5, power = -11, cost = {steel = 4, gear = 4}, tech = "works2"}, {rate = 2.0, power = -18, cost = {motor = 2, frame = 1, circuit = 2}, tech = "works3"}, {rate = 3.0, power = -38, cost = {core = 2, essence = 2}, tech = "works4"}]},
	assembler = {way = "works", up = [{rate = 1.5, power = -18, cost = {steel = 6, gear = 6, circuit = 2}, tech = "works2"}, {rate = 2.0, power = -30, cost = {motor = 3, frame = 2}, tech = "works3"}, {rate = 3.0, power = -64, cost = {core = 4, essence = 3}, tech = "works4"}]},
	refinery = {way = "works", up = [{rate = 1.5, power = -25, cost = {steel = 10, motor = 2, glass = 10}, tech = "works2"}, {rate = 2.0, power = -42, cost = {frame = 3, circuit = 10}, tech = "works3"}, {rate = 3.0, power = -90, cost = {core = 6, essence = 5}, tech = "works4"}]},
	worm_pen = {way = "works", up = [{rate = 1.5, power = -36, cost = {frame = 6, motor = 6}, tech = "works3"}, {rate = 2.0, power = -60, cost = {core = 4, frame = 8}, tech = "works4"}]},
	crate = {way = "store", up = [{cap = 800, cost = {steel = 6}, tech = "steelwork"}, {cap = 1600, cost = {frame = 2}, tech = "frames"}]},
	rack = {way = "store", up = [{store = 600.0, cost = {steel = 5}, tech = "steelwork"}, {store = 1200.0, cost = {frame = 2}, tech = "frames"}]},
	silo = {way = "store", up = [{store = 3000.0, cost = {steel = 24}, tech = "steelwork"}, {store = 6000.0, cost = {frame = 7}, tech = "frames"}, {store = 12000.0, cost = {core = 8}, tech = "logic"}]},
	pad = {way = "store", up = [{cap = 4000, cost = {steel = 12}, tech = "steelwork"}, {cap = 8000, cost = {frame = 4}, tech = "frames"}]},
	turbine = {way = "leaf", up = [{power = 36, cost = {glass = 10, gear = 4}, tech = "grow2"}, {power = 60, cost = {motor = 3, circuit = 4}, tech = "grow3"}]},
	solar = {way = "leaf", up = [{power = 70, cost = {circuit = 6, steel = 4}, tech = "grow2"}, {power = 110, cost = {motor = 2, core = 1}, tech = "grow3"}]},
	generator = {way = "fire", up = [{power = 240, cost = {frame = 3, circuit = 6}, tech = "fire2"}, {power = 360, cost = {core = 3, frame = 4}, tech = "fire3"}]},
	reactor = {way = "fire", up = [{power = 1350, cost = {core = 12, frame = 12}, tech = "fire2"}, {power = 2000, cost = {core = 20, essence = 15}, tech = "fire3"}]},
	wall = {way = "stone", up = [{hp = 1500, cost = {steel = 4}, tech = "steelwork"}, {hp = 3500, cost = {frame = 1}, tech = "frames"}]},
	turret = {way = "watch", up = [{dps = 18.0, range = 28.0, cost = {gear = 6, circuit = 4}, tech = "watch2"},
		{name = "Far-seeing eye", dps = 20.0, range = 42.0, cost = {frame = 2, circuit = 8}, tech = "watch3"}, {name = "Burning eye", from = 2, dps = 30.0, range = 28.0, pierce = 1.0, cost = {motor = 4, frame = 1}, tech = "watch3"}]},
	harpoon = {way = "watch", up = [{dps = 58.0, cost = {frame = 4}, tech = "watch2"},
		{name = "Bow of Jonathan", dps = 62.0, range = 110.0, cost = {core = 3}, tech = "watch3"}, {name = "Bow of steel", from = 2, dps = 95.0, cost = {core = 3}, tech = "watch3"}]},
	repair = {way = "reach", up = [{range = 32.0, power = -12, cost = {circuit = 4, steel = 6}, tech = "watch2"}, {range = 42.0, power = -20, cost = {core = 1, motor = 2}, tech = "watch3"}]},
	barracks = {way = "reach", up = [{guards = 4, cost = {steel = 30, canned = 15}, tech = "watch2"}, {guards = 5, cost = {frame = 6, canned = 20}, tech = "watch3"}]},
	dock = {way = "reach", up = [{lifts = 5, power = -35, cost = {core = 4, frame = 6}, tech = "logic"}]},
	tunnel = {way = "road", up = [{speed = 1.0, cost = {steel = 4, motor = 1}, tech = "express_belts"}]},
	stop = {way = "road", up = [{rate = 10.0, cap = 800, cost = {steel = 20, motor = 4, frame = 2}, tech = "express_belts"}]},
}
## Things of which every tier has a name of its own since the first version. Raising one makes it the next.
const ROADS := ["belt1", "belt2", "belt3"]
## What a whole crew learns at once, and every one of them has it from then on: one lesson for each tier.
const FLEET := {harvester = ["harvester", "harvester2", "harvester3"], derrick = ["derricks", "deep_drill"]}
## What one has on, each made at the carpenter's shop: the names in Data.GEAR.
const WORN := {bag = ["bag", "bag2", "bag3"]}

static var _rows := {}
static func has(type: String) -> bool: return OF.has(type) or type in ROADS
static func count(type: String) -> int: return ROADS.size() if type in ROADS else 1 + (OF[type].up.size() if OF.has(type) else 0)
## What stands there: the row of Data.BUILDINGS with what this tier changes. `cost` is all of it, from nothing to here, `tier` and `from` are in it.
static func row(type: String, tier := 1) -> Dictionary:
	if type in ROADS or tier < 2 or not OF.has(type): return Data.BUILDINGS[type]
	tier = mini(tier, count(type)); var k := "%s%d" % [type, tier]; if _rows.has(k): return _rows[k]
	var up: Dictionary = OF[type].up[tier - 2]; var was := row(type, from(type, tier)); var r: Dictionary = Data.BUILDINGS[type].duplicate(); r.merge(up, true)
	r.erase("also"); r.cost = was.cost.duplicate(); for i in up.cost: r.cost[i] = r.cost.get(i, 0) + up.cost[i]
	r.desc = says(type, tier, r); r.tier = tier; r.from = from(type, tier); r.make_read_only(); _rows[k] = r; return r
static func from(type: String, tier: int) -> int: return tier - 1 if type in ROADS or not OF.has(type) or tier < 2 else int(OF[type].up[tier - 2].get("from", tier - 1))
## What it can be raised to from here in one step: one tier, two where it is a choice, or none.
static func next(type: String, tier: int) -> Array: return range(2, count(type) + 1).filter(func(t): return t > tier and from(type, t) == tier)
## How high it stands, whatever its number: both ends of a choice are III.
static func rank(type: String, tier: int) -> int: return 1 if tier < 2 else 1 + rank(type, from(type, tier))
## The type and tier of what stands there after it was raised, and which of its tiers a thing is.
static func become(type: String, tier: int) -> Array: return [ROADS[tier - 1], 1] if type in ROADS else [type, tier]
static func at(type: String, tier: int) -> int: return ROADS.find(type) + 1 if type in ROADS else tier
static func tech(type: String, tier: int) -> String: return Data.BUILDINGS[ROADS[tier - 1]].get("tech", "") if type in ROADS else ("" if tier < 2 else str(OF[type].up[tier - 2].tech))
## Whether a crew that knows these can make it.
static func known(type: String, tier: int, techs: Variant) -> bool: return tier < 2 or techs.has(tech(type, tier)) and known(type, from(type, tier), techs)
## The highest they know. Of a choice the first.
static func best(type: String, techs: Variant) -> int:
	var r := 1; for t in range(2, count(type) + 1): if known(type, t, techs) and rank(type, t) > rank(type, r): r = t
	return r
## All that it cost to get there, as a crew with this covenant pays it.
static func price(type: String, tier: int, covenant := "") -> Dictionary:
	if type in ROADS or tier < 2: return Data.cost_in(become(type, tier)[0], covenant)
	return Data.share(row(type, tier).cost, Data._less(type, covenant))
## What has to be paid to make the one out of the other. Below zero is given back.
static func step(type: String, was: int, to: int, covenant := "") -> Dictionary:
	var r := price(type, to, covenant).duplicate(); var a := price(type, was, covenant); for k in a: r[k] = r.get(k, 0) - a[k]
	for k in r.keys(): if r[k] == 0: r.erase(k)
	return r
## The one line that says what a tier does.
static func says(type: String, tier: int, r := {}) -> String:
	if type in ROADS: return Data.BUILDINGS[ROADS[tier - 1]].desc
	if r.is_empty(): r = row(type, tier)
	match type:
		"turret", "harpoon": return "Sees %d m, strikes %d a second%s" % [r.range, r.dps, ". Shields do not help" if r.get("pierce", 0.5) >= 1.0 else ""]
		"repair": return "Reaches %d m" % r.range
		"barracks": return "%d guards" % r.guards
		"dock": return "Lifts %d harvesters at a time" % r.get("lifts", 3)
		"stop": return "Holds %d. %d items a minute in, and as many out" % [r.cap, r.get("rate", 5.0) * 60.0]
	var w: Dictionary = WAYS[OF[type].way]
	match OF[type].way:
		"store": return w.say % (r.store if r.has("store") else r.cap)
		"works": var k: float = r.get("rate", 1.0); return w.say % (str(int(k)) if k == floorf(k) else String.num(k, 1))
		"road": return w.say % (r.speed * 600.0)
	return w.say % absf(r[w.key])
