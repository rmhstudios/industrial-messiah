## Building: what it costs, and what may be moved, copied, switched off, planned or offered where.
extends "res://scripts/data/buildings.gd"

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
const PORT_KEEP := [0, 60, 200, 1000]   ## what a storage port can leave in the hub for building, the second is the default. Any other number can be typed
const PORT_MOST := 99999           ## the highest of those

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

## A port keeps back what buildings are made of. Everything else is there to be sent out.
static func port_keep(item: String) -> int:
	for k in BUILDINGS: if BUILDINGS[k].get("cost", {}).has(item): return PORT_KEEP[1]
	return PORT_KEEP[0]
## Whether a port can have this word for how much it leaves. It may come from a stranger's tablet.
static func port_word(r: String) -> bool: return r.length() <= 5 and r.is_valid_int() and str(int(r)) == r and int(r) >= 0 and int(r) <= PORT_MOST

## What a building costs these people. Gifts cost nothing, see `Sim.gifts`.
static func build_cost(type: String, gifts: Dictionary, covenant := "") -> Dictionary: return {} if gifts.has(type) else cost_in(type, covenant)
## What one costs under this covenant, before anything that passes makes it dearer.
static func cost_in(type: String, covenant: String) -> Dictionary: return BUILDINGS[type].cost if BUILDINGS[type].get("per", 1) > 1 else share(BUILDINGS[type].cost, cost_factor(type, covenant))
static func cost_factor(type: String, covenant: String) -> float: return COVENANTS.get(covenant, {}).get("cost", {}).get(type, 1.0)
static func share(cost: Dictionary, k: float) -> Dictionary:
	if k == 1.0: return cost
	var r := {}; for i in cost: r[i] = ceili(cost[i] * k)
	return r

## For how many tiles its price is. At half the price for twice as many.
static func _tiles(type: String, covenant: String) -> int: return int(BUILDINGS[type].get("per", 1)) * _free(type, covenant)
static func _free(type: String, covenant: String) -> int: return maxi(1, roundi(1.0 / cost_factor(type, covenant)))
## What the build menu says of it.
static func about(type: String, covenant: String) -> String: return BUILDINGS[type].desc.replace("%d tiles" % BUILDINGS[type].get("per", 1), "%d tiles" % _tiles(type, covenant)) if BUILDINGS[type].get("per", 1) > 1 else BUILDINGS[type].desc
## What one building costs at this place. For a price that is for `per` tiles they take turns, one item each, so that every tile has a whole
## price and gives back just that. At half the price every other one is free.
static func tile_cost(type: String, pos: Vector2i, cost: Dictionary, covenant := "") -> Dictionary:
	var n: int = BUILDINGS[type].get("per", 1); if n < 2 or cost.is_empty(): return cost
	var free := _free(type, covenant); var i := posmod(pos.x + pos.y, n * free); if i % free: return {}
	@warning_ignore("integer_division")
	var k: Variant = cost.keys()[i / free % cost.size()]; return {k: cost[k]}
## A whole line of them, `path` holds [tile, rot].
static func line_cost(type: String, path: Array, cost: Dictionary, covenant := "") -> Dictionary:
	var r := {}; for q in path: var c := tile_cost(type, q[0], cost, covenant); for k in c: r[k] = r.get(k, 0) + c[k]
	return r
## The same, dearer or cheaper. Whoever makes building cheaper has to give back less as well, see `Sim.economy.back`.
static func scaled(cost: Dictionary, k: float) -> Dictionary:
	if k == 1.0: return cost
	var r := {}; for i in cost: r[i] = ceili(cost[i] * k)
	return r
## Where research, vehicles and gear come from. An old hub does the work of the first two.
const HUB_DOES := ["study", "garage", "airfield", "workshop"]

## Building, taking down and mending.
const BUILD_FAR_QUIET := 170.0   ## metres from which a piece of many may be built
const BUILD_FAR := 60.0   ## metres from which one building may be built
const HUB_LOSS := 0.08   ## share of the talents that are lost when the old hub is broken
const STATION_USE := 26.0   ## metres from a station at which somebody still counts as working at it
const STATION_LIT := 5.0   ## seconds a station is seen at work
const STATION_SLACK := 20.0   ## metres more from which a client the host trusts uses a station
const WHOLE_ENOUGH := 0.98   ## share of its health from which a building needs no mending
