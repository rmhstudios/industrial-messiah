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

## The harvesters: how they drive, dig and unload.
## Metres that every harvester already bound for a landing counts as, when one chooses where to unload
const HAUL_BUSY := 160.0
const HAUL_FULL := 400.0   ## metres that a landing counts as, once it is fuller than HAUL_FULL_SHARE
const HAUL_FULL_SHARE := 0.8   ## share of its room from which a landing counts as nearly full
const HAUL_SHUT_WAIT := 10.0   ## seconds a harvester waits when it cannot get to where it unloads
const SET_DOWN_TIME := 22.0   ## seconds from the height of the flight until a harvester that is let down stands
const SET_DOWN_DRIFT := 4.0   ## m/s it drifts over the spot meanwhile
const FLEE_WAIT := 12.0   ## seconds between looks of one that ran for the rock by itself
const HARVESTER_ROAD := 9.5   ## m/s by itself on the way out to a field
const HARVESTER_SEEK := 7.0   ## m/s by itself from one patch of manna to the next
const DIG_BUILT_ROUND := 6.0   ## metres: something is built round its target, and it is still further off than this
const HOPPER_ENOUGH := 0.97   ## share of a hopper that counts as full, for harvesters and giants
const HAUL_IDLE_WAIT := 5.0   ## seconds an idle harvester waits before it looks again
const PATCH_SPENT := 0.03   ## how rich a patch has to be for a harvester to stay on it
const DIG_CREEP := 1.2   ## m/s it circles at while it digs
const PAD_LOOK_WAIT := 4.0   ## seconds between looks for a place to unload
const HUB_UNLOAD_REACH := 14.0   ## metres from an old hub at which a harvester unloads
const HARVESTER_HOME := 8.0   ## m/s on the way to where it unloads
const UNLOAD_HOLD := 8.0   ## seconds it stands on after the last of its load went over
const HARVESTER_BITE := 9.0   ## what one takes of a patch at once
const DIG_SHOWN := 0.6   ## seconds for which it is seen to dig after it took something
const UNLOAD_LEAST := 60.0   ## raw manna a second that goes over at the very least
const UNLOAD_TIME := 6.0   ## seconds in which a full hopper goes over onto a pad
const HARVESTER_HP := 600   ## health of a harvester as it is bought

## The giants.
const AIRLIFTER_GIRTH := 15.0   ## metres from the middle of the cherub to its side
const VEHICLE_GIRTH := 4.0   ## the same for a small vehicle
const MAULED_PACE := 0.45   ## share of its speed a giant keeps at no health
const MAULED_FROM := 1.4   ## its pace falls once its health is below one by this number
const FIELD_INWARD := 18.0   ## metres from the nearest rich cell further into the field where a giant is set down
const LIFT_LOW := 0.3   ## of the height of a flight: below this one counts as nearly down
const LIFT_BEGIN := 0.8   ## share of the way still to go as a flight begins: the rest of the lift is already over
const LIFT_TIME := 10.0   ## seconds that taking off and setting down add to a flight
const GIANT_TURN := 0.35   ## radians a second a giant turns in the air
const CLOSE_CALL := 70.0   ## metres from a serpent at which a lift counts as a close call
const GIANT_SEEK_WAIT := 5.0   ## seconds between looks of a giant for a field
const GIANT_LIFT_FROM := 90.0   ## metres from which it calls the cherub instead of crawling
const GIANT_CREEP := 0.7   ## share of its pace while it digs
const GIANT_HOME_WAIT := 6.0   ## seconds between looks of a giant for a place at the shack
const GIANT_HEALED := 0.95   ## share of its health at which it leaves the shack again
const GIANT_SAID_EVERY := 12.0   ## seconds until the same is said again of a giant with nowhere to go
const YARD_NEAR := 30   ## metres round the shack from which a place for a giant is looked for
const YARD_CLEAR := 36.0   ## metres a giant keeps from the shack
const YARD_ROOM := 6.0   ## metres it keeps from a building, beyond half its width
const YARD_APART := 22.0   ## metres it keeps from another giant, beyond half its width
const YARD_LEVEL := 2.5   ## metres the ground may rise or fall under one
const GIANT_LIFT_HIGH := 58.0   ## metres a giant is lifted
const HARVESTER_LIFT_HIGH := 34.0   ## metres a harvester is lifted
const HOOK_SLACK := 8.0   ## metres more from which the cherub hooks on, for whoever's own machine flies it
const HOOK_HIGH := 45.0   ## metres above the ground from which the hook no longer reaches
const SET_DOWN_HIGH := 4.0   ## metres above the ground from which the cherub sets nothing down
const HOOK_TEARS := 40.0   ## metres between the two at which the hook lets go
const AIRLIFTER_AWAY := 9.0   ## seconds
const AIRLIFTER_ALOFT := 1.5   ## metres above the ground from which it counts as flying
const AIRLIFTER_SLOW_FROM := 60.0   ## metres from its goal at which it begins to slow down
const AIRLIFTER_HEIGHT := 40.0   ## metres above the ground it flies at by itself
const AIRLIFTER_SINK_FROM := 12.0   ## metres from its goal at which it begins to come down
const AIRLIFTER_CLIMB := 9.0   ## m/s up and down
const GIANT_FROM := 420.0   ## metres from beyond which a bought giant is flown in
const GIANT_FLOWN := 16.0   ## seconds that takes

## What is delivered, driven and got into.
const GATE_ROLL := 2.2   ## seconds a new harvester takes out through the gate
const GATE_OPEN := 9.0   ## seconds the gate of the ark stays open
const FLYER_BUSY := 16.0   ## seconds a landing flower stays lit for one that comes in
const FLYER_FROM := 260.0   ## metres from beyond which a bought flyer comes in
const FLYER_FROM_HIGH := 60.0   ## metres above the ground it comes in at
const PRESS_SLACK := 20.0   ## metres more from the stores at which the press answers, for a client the host trusts
const APRON_ROOM := 9.0   ## metres a delivery keeps from what stands there at the least
const LAND_EASE := 0.45   ## share of the way still to go that one coming in by itself flies in a second
const LAND_SLOW := 1.5   ## m/s over the ground at the least
const LAND_FAST := 34.0   ## and at the most
const LAND_DROP_FAR := 16.0   ## m/s up and down while it is still far off
const LAND_DROP := 3.0   ## and over the spot
const LAND_HIGH := 60.0   ## metres above the ground one comes in at, at the most
const ENTER_TRUSTED := 40.0   ## metres from which one gets in, for a client the host trusts
const ENTER_REACH := 11.0   ## and for any other
const ENTER_BIG := 20.0   ## metres more for a giant or the cherub
const MOUNT_TRUSTED := 60.0   ## metres from which one gets onto a serpent, for a client the host trusts
const MOUNT_REACH := 24.0   ## and for any other
const HITCH_TRUSTED := 40.0   ## metres from which the cable is made fast, for a client the host trusts
const HITCH_REACH := 14.0   ## and for any other
