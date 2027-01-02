<!-- from: scripts/sim/sim.gd scripts/sim/core/harvest.gd scripts/sim/core/salvage.gd scripts/sim/core/shop.gd scripts/client/player.gd scripts/client/player/riding.gd scripts/client/player/aim.gd native/src/spice.rs Data.FERTILE Data.HARVESTER Data.HARVESTER_COST Data.HARVESTER_PRICE Data.HARVESTER_GROWTH Data.WRECKS Data.TOW Data.FLEET_NOISE Data.GIANTS Data.THOPTER Data.AIRLIFTER Data.WRATH scripts/sim/parts/wrath.gd scripts/sim/parts/orders.gd scripts/client/hud.gd scripts/client/windows/fleet.gd scripts/client/windows/wares.gd Data.CRAWL Data.DIG_BUILT_ROUND Data.DIG_CREEP Data.DIG_SHOWN Data.FLEE_WAIT Data.FLYER_BUSY Data.FLYER_FROM Data.FLYER_FROM_HIGH Data.GATE_OPEN Data.GATE_ROLL Data.GIANT_FLOWN Data.GIANT_FROM Data.HARVESTER_BITE Data.HARVESTER_HOME Data.HARVESTER_HP Data.HARVESTER_ROAD Data.HARVESTER_SEEK Data.HAUL_BUSY Data.HAUL_FULL Data.HAUL_FULL_SHARE Data.HAUL_IDLE_WAIT Data.HAUL_SHUT_WAIT Data.HITCH_REACH Data.HITCH_TRUSTED Data.HOPPER_ENOUGH Data.HUB_UNLOAD_REACH Data.LIFT_BEGIN Data.PAD_LOOK_WAIT Data.PATCH_SPENT Data.PRESS_SLACK Data.SET_DOWN_DRIFT Data.SET_DOWN_TIME Data.UNLOAD_HOLD Data.UNLOAD_LEAST Data.UNLOAD_TIME -->
# Harvesters

A harvester digs far more manna than you can with your hands. It also calls serpents, so somebody has to keep an eye on it.

![A harvester digging in a field of manna](../../media/harvester.jpg)

## Buying one

1. Research the manna harvester at rank 1.
2. Build the Ark on solid rock. Leave a lane of bare rock 9 m wide and 17 m long in front of its gate, or the harvester is set down somewhere near. With 12 m more, the next one fits behind it.
3. Buy the harvester at the Ark. It costs 35 plates, 20 gearsets and talents.

| | Alone | [Together](multiplayer.md#a-world-grows-with-its-crew) |
|---|---|---|
| Most you can own | 10 | 26 |
| Talents for the first | 200 | 400 |
| Talents for each further one | 2.1 times the last | 1.33 times the last |

The parts stay the same for every one. If you lose a harvester, the next one is cheaper again.

## All vehicles

The two [giants](giants-and-flight.md) dig as well.

<!-- data:vehicles -->

|  | Vehicle | Research, rank | Manna a minute | Hold | Parts | Talents |
|---|---|---|--:|--:|---|--:|
| <img src="../../assets/icons/harvester.png" width="48" alt=""> | **Harvester** | [Manna harvester](research.md), 1 | 192 | 300 | 35 iron plate, 20 gearset | 200 |
| <img src="../../assets/icons/harvester.png" width="48" alt=""> | **Stronger** | [Stronger harvesters](research.md), 6 | 306 | 600 | all of them at once |  |
| <img src="../../assets/icons/harvester.png" width="48" alt=""> | **Mighty** | [Mighty harvesters](research.md), 10 | 612 | 1,400 | all of them at once |  |
| <img src="../../assets/icons/behemoth.png" width="48" alt=""> | **Behemoth** | [Behemoth](research.md), 11 | 4,800 | 14,000 | 30 heavy frame, 40 motor, 5 logic core | 110,000 |
| <img src="../../assets/icons/leviathan.png" width="48" alt=""> | **Leviathan** | [Leviathan](research.md), 14 | 3,600 | 3,000 | 60 heavy frame, 60 motor, 20 logic core | 250,000 |
| <img src="../../assets/icons/thopter.png" width="48" alt=""> | **Wheel of eyes** | [Wheel of eyes](research.md), 7 |  |  | 6 motor, 2 heavy frame | 4,000 |

<!-- /data -->

## Driving and digging

- E gets you in and out, the left mouse button starts and stops digging.
- It drives at 9.5 m/s and digs at 4.2 m/s. It takes up manna within 9 m of it.
- It digs only on fields your crew holds the charter for. See [Manna and ranks](manna-and-ranks.md).
- The digging speeds above are those where Good ground begins. On Rich [ground](manna-and-ranks.md#fertile-ground) it takes about one and a half times as much a minute, on Stony ground less than three quarters.
- It needs no fuel. Buildings, walls and other vehicles stop it, but not streams, golden tracks and harvester pads. Nobody walks through it either.
- Up to three friends can [ride along](giants-and-flight.md#taking-friends-along).
- A [pilot](callings.md) drives and digs faster.
- It has 600 health. Only a [balm of Gilead](defence.md) mends it, 10 health a second within 24 m.
- In the [flood](flood.md) it stops in water deeper than 1.5 m.
- *Hopper full* over a parked one says that its hold is full.
- Digging withers the [land](land.md) within 15 m.

## On autopilot

- It goes round your buildings and keeps about 8 m away from them wherever there is room.
- To reach a pad it needs a gap at least 12 m wide. If everything round the pad is built up, it tells you, tries another pad or the cottage, and looks again after a minute.
- At a pad the next harvester waits a little way off until the one before it has left.
- Two that meet get out of each other's way. If one is stuck, it rolls back a bit and tries another way.

## Unloading

- **At a harvester pad:** drive onto it, or up to its edge with the nose or the tail. It unloads 60 manna a second, the stronger kinds 100 and 233. A pad holds 2000, more in a higher [tier](tiers.md), and passes it on by [stream](factory.md). When it is full, unloading stops.
- **At the cottage:** within 16 m the hold empties straight into your stores, 60 manna a second. What finds no room stays in the hold.

## Stronger harvesters

Stronger harvesters (rank 6) and mighty harvesters (rank 10) are the higher [tiers](tiers.md#the-whole-fleet). They improve every one you own at once. Each verse of the Psalm of Harvest adds 5% to the digging rate. See [Research](research.md).

## Autopilot

Research it at rank 3. At the wheel, F hands the harvester over and you get out. You can also switch it on from afar, under [Orders](#orders). It looks for a spot away from the others that is near, holds much manna and is [fertile](manna-and-ranks.md#fertile-ground), digs until it is full, unloads and starts again.

- It unloads at a pad that is near, not busy and not full. If there is no pad, or all are full, it goes to the cottage.
- If it stands still, a marker over it says why: *No room to unload*, *Needs a harvester pad*, *No manna left on your fields*, or that its [orders](#orders) leave it nothing to do. It goes on by itself once there is room.
- When a serpent is after it, it runs for the nearest rock and waits there. It does not run from a [rogue serpent](serpents.md#rogue-serpents), which goes for buildings.
- Taking the wheel or tying a cable to it switches the autopilot off. Press F at the wheel, or switch it on under [Orders](#orders), to send it off again.
- If you drive, you have to watch for serpents yourself.

## Orders

![The page Harvesters: a switch for each field, and a harvester with its autopilot on, its own field and its own pad](img/orders.jpg)

*Harvesters* on the map, or *Orders* at the Ark, lists every harvester and giant you own. Orders are for autopilots, not for a driver.

- **Open fields:** switch a field off, and no autopilot digs there or crosses it digging, not even one that has it as its own. A giant's cherub turns away from it too.
- **Field:** the harvester digs only there. *Any field* lets it choose by itself.
- **Pad:** the harvester unloads only there, not even at the cottage, and waits when the pad is full. While somebody has [switched that pad off](factory.md#rest-a-machine), it goes to any other. *Any pad* lets it choose. With two pads or more, the large map shows their numbers.
- Giants take a field but no pad. If none of their fields is open, they stay at home.

- **Autopilot:** the switch sends a harvester off or stops it where it is, from any distance. It is pale while somebody else is at the wheel. At your own wheel it hands the harvester over, as F does.
- **All on autopilot** sends off every harvester and giant that nobody drives and that does not tow a wreck.

Anybody in the crew can give orders. They hold at once, are kept while somebody drives, and are saved with the world. If you take a pad down, its harvesters go to any pad again.

| Over a harvester that stands still | |
|---|---|
| Its field is closed | Open it, or give the harvester another one |
| No manna left on its field | It goes on when manna has grown back |
| All your fields are closed | Open one |
| No manna left on your open fields | Open another, or wait |
| No room on its pad | Empty the pad, or let the harvester use any |

## Noise and serpents

A harvester on open ground is loud. One that digs calls a [serpent](serpents.md) in about 4 minutes, on Rich ground in about 2.5. All vehicles together count as no more than that, so ten harvesters call serpents no faster than one.

- A serpent swims at 15 to 20 m/s, so you cannot outrun it. Leave for the rock as soon as the warning comes.
- One bite takes 380 of its 600 health and three quarters of the manna in its hold. A second bite destroys it. A [pilot](callings.md) can learn to take less.
- The driver of a destroyed harvester loses 60 health, or is swallowed if a friend is near enough to help. Friends who ride along are not hurt.

## Chains

Every load you dig at the wheel angers the house whose field it is, and unless that house is a friend it may send a [party](houses-and-raids.md#parties). If they reach the harvester, they lay it in chains:

- It stands still and does not dig, even with a driver. It takes no damage from them.
- *Chains 2:58* at the wheel, or over a harvester that you do not drive, says how long you have. Then its load is gone.
- Get out (E) and fell all of them, and it drives on with its load. Friends can do that for you.
- The chains also fall off when a serpent comes for the harvester.
- An autopilot runs for the rock before they are near.

## Seraph perch

From rank 8 you can build a perch for seraphs. When a serpent comes within 130 m of a harvester it hunts, a seraph lifts the harvester into the air. After 22 seconds it sets it down in the same place. Each perch can hold up three at a time.

Its second [tier](tiers.md) holds up five and draws more. It draws 20 kW and does nothing below 30% power. It does not lift giants, but the [cherub](giants-and-flight.md#the-cherub) comes sooner when you have one.

## Lost harvesters

Five broken harvesters lie out in the grass, marked by smoke. Their manna counts towards your [rank](manna-and-ranks.md), and their parts go into your stores.

<!-- data:wrecks -->

| Metres from home | Manna on board | Parts |
|--:|--:|---|
| 300 | 1,200 | 60 iron plate, 30 gearset |
| 430 | 2,200 | 200 iron plate, 200 copper wire, 100 gearset |
| 560 | 5,000 | 150 fireforged steel, 60 circuit |
| 690 | 11,000 | 400 fireforged steel, 150 circuit, 50 motor |
| 820 | 22,000 | 40 heavy frame, 120 motor, 300 circuit |

<!-- /data -->

The numbers are for a world of one. In a [world that has grown](multiplayer.md#a-world-grows-with-its-crew) there is twice as much.

![A harvester in front of a lost one, which smokes](img/tow.jpg)

1. Bring a harvester to within 30 m of the wreck and get out.
2. Press E at the wreck to tie the cable. One harvester pulls one wreck.
3. Drive home at 6.5 m/s. Towing fills the serpent gauge as fast as digging, and a serpent goes for your harvester, not for the wreck.
4. On the way home a house [lies in wait](houses-and-raids.md#parties) for what you tow.
5. Within 50 m of the cottage the wreck is taken apart by itself, even if your stores are full.

E at the wreck lets it go again. It stays where you leave it. The cable also breaks when a seraph lifts your harvester. Giants cannot tow.

[All pages](README.md) · [Giants and flight](giants-and-flight.md) · [Serpents](serpents.md) · [Manna and ranks](manna-and-ranks.md)
