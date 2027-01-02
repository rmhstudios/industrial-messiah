## The garden itself: how much it holds, its sizes, weather, year and hour, its fields, the caverns below and the clouds above.
extends RefCounted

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

## The clock after dt seconds. k: how many times as long the light half of the day is.
static func day_step(clock: float, dt: float, k: float) -> float: return dt / 1440.0 / k if clock >= 0.25 and clock < 0.75 else dt / 1440.0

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

## Where the sun stands. The sky draws it there and shade falls from there.
static func sun_dir(clock: float) -> Vector3:
	var a := (clock - 0.25) * TAU; return Vector3(cos(a) * 0.92, sin(a) * 0.86, 0.42 + 0.10 * sin(a)).normalized()

static func erg_center(i: int) -> Vector2:
	var e: Dictionary = ERGS[i]
	return Vector2.from_angle(deg_to_rad(e.ang)) * float(e.dist)

## Weather and daylight.
const STORM_EASE := 0.05   ## of its strength a storm gains or loses in a second
## Seconds a storm lasts
const STORM_LEAST := 90.0
const STORM_MOST := 170.0
## Seconds from one storm to the next
const CALM_LEAST := 900.0
const CALM_MOST := 1700.0
const SUN_STEEP := 1.6   ## how quickly the day is at its full strength
const STORM_SHADE := 0.7   ## share of the light a storm takes
const PILGRIM_FAITH := 0.005   ## faster work for each pilgrim
const PILGRIM_FAITH_MOST := 0.5   ## and at the most
const PLANET_HARDER := 0.35   ## harder each further garden is, as a share
