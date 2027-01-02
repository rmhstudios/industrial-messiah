## All that is driven, flown or ridden on: harvesters, wrecks, giants, wings, boats, cords and chariots.
extends "res://scripts/data/building.gd"

## The fishing boat. top: m/s, draft: metres of water it needs, half: from its middle to its side and to its bow. home: seconds until one that nobody is near goes back to its jetty, near: metres that
## count as near. off: metres from the edge of a jetty where it lies at most, room: metres between two that lie there. full: how many fish the crew has to land for a deed.
const BOAT := {name = "Fishing boat", say = "Two friends come along. Left alone, it goes back to its jetty.", cost = {plate = 20, wire = 30}, price = 1200.0, most = 6, hp = 160.0, top = 6.5, draft = 0.45, half = Vector2(0.8, 2.7),
	home = 120.0, near = 60.0, off = 8.0, room = 6.0, full = 153}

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

const HARVESTER_COST := {plate = 35, gear = 20}
const THOPTER := {cost = {motor = 6, frame = 2}, price = 4000.0, most = 8, hp = 200.0}
## The two made birds, see docs/designs/2026-12-30-26-wings-design.md. What Rust flies by is `Data.wings`, in this order: glide, stoop: m/s at which it sinks slowest and with folded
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
const BIG := ["leviathan", "old", "behemoth"]   ## kinds of harvester and worm that are not the usual one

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

## A vehicle, as the market offers it. The price is for one alone, and a harvester's grows with the fleet.
static func ware(k: String) -> Dictionary:
	match k:
		"harvester": return {name = "Manna harvester", cost = HARVESTER_COST, price = HARVESTER_PRICE}
		"thopter": return {name = "Wheel of eyes", cost = THOPTER.cost, price = THOPTER.price}
		"boat": return BOAT
	return BIRDS[k] if BIRDS.has(k) else GIANTS[k]

static func harvester_price(owned: int, crew: int) -> float:
	return HARVESTER_PRICE * pow(HARVESTER_GROWTH, owned * 10.0 / float(CREWS[crew].fleet))

## `CHARIOT` with what one costs under this covenant.
static func chariot(covenant: String) -> Dictionary:
	var k: float = COVENANTS.get(covenant, {}).get("chariot", 1.0); if k == 1.0: return CHARIOT
	return CHARIOT.merged({price = CHARIOT.price * k, cost = share(CHARIOT.cost, k), cart_cost = share(CHARIOT.cart_cost, k)}, true)
