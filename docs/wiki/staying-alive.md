<!-- from: scripts/sim/sim.gd scripts/client/player.gd scripts/sim/terrain.gd scripts/sim/factory.gd scripts/sim/parts/lazarus.gd scripts/sim/parts/pins.gd scripts/client/chart.gd Data.LAZARUS scripts/sim/parts/tent.gd scripts/client/features/tent.gd Data.TENT Data.STORM_WARN Data.PLAYER_HP Data.WORLD Data.PLATEAU_R Data.PINS scripts/client/features/layers.gd -->
# Staying alive

Serpents and raiders are what wears you down. Dying costs you the pack you carry and nothing else.

## Health

You have 100 health. Six seconds after the last hit it comes back at 6 a second. On living [land](land.md) you also heal 1 a second, even right after a blow.

In the [caverns](caverns.md) the air is bad far from a shaft, and dug rock without a pillar comes down on you.

Falling never hurts, from any height. A hard landing only breaks a tablet in your hands.

Guard, dash and the halo are on the [Combat](combat.md) page.

## Day and night

A day lasts 24 minutes. It is light from 06:00 to 18:00 and dark for the other 12 minutes. A new world begins at 07:12.

![The base at night](../../media/night.jpg)

## Storms

The first storm comes after 15 minutes, the next ones 15 to 28 minutes apart. Each lasts 90 to 170 seconds.

You have a minute. Before each storm the wind rises and turns, the birds fall silent, and the clock counts down to it.

A storm makes manna grow five times as fast and wind flowers give more, while sunflowers lose 70 % of their power.

## Rooms

Beds and shelves can only stand in a finished room.

![Inside a room: shelves with cloth, jars and scrolls, a stained window](img/inside.jpg)

- It needs mosaic floor, a roof over every tile, and a wall, window or doorway on every open side, with at least one doorway.
- *Whole room* builds one of 6 × 6 m at once. Placed against another room, it shares the wall.
- Rooms stand on rock within 130 m of where you landed, and may have up to 400 tiles.
- A roof falls when no wall holds it any more.
- Within 6 m of the middle of the cottage you also count as indoors.

Press E on a bed to wake there from now on. A bed you build is yours at once. Far from home, pitch a [tent](#a-tent-in-the-field). When it says *Sleep here*, a [dream](trade.md#seven-fat-years-seven-lean) waits for you.

## Dying and waking

**Alone, or when everybody has fallen**, you wake after 8 seconds before your tent, in your bed or beside the cottage, with full health. The pack is lost.

**With a friend still standing** you lie where you fell for up to 120 seconds, with your pack.

| How you get up | Health | Pack |
|---|---|---|
| Carried within 8 m of a bed or 14 m of the cottage, friend kneels 2 seconds | 60 | kept |
| Friend kneels 10 seconds where you lie | 25 | half kept |
| You give up with E, or time runs out | 100 | lost |

While a raider or a surfaced serpent is within 12 m, nobody can be raised where they lie. By a bed or the cottage they can. Gear, talents, stores and research are never lost. More on this in [Pranks and rescue](pranks-and-rescue.md).

## A tent in the field

![A light linen tent with a blue hem on the rock of an outpost, its way in tied back over a mat and a rolled blanket](img/tent.jpg)

Pitch a **Tent** from the [build menu](buildings.md) on any flat rock, however far from your landing. It needs no research.

- Whoever pitches it wakes before it after a fall, and when they join. Others press **E** at it: *Wake here*.
- The crew has one. Pitching it again moves it, and the old one gives its price back. Those who woke at it wake at the new one.
- Your bed at home stays yours. Make a bed yours (**E**) and you give up the tent.
- When it is gone, everybody wakes in the bed they had before.
- It is no bed for rooms or [dreams](trade.md#seven-fat-years-seven-lean), and nobody is [raised](pranks-and-rescue.md) by it as by a bed.

It is torn down by:

| What | How near |
|---|---|
| Raiders of a [party](houses-and-raids.md) that have no harvester to take | within 45 m |
| Raiders of a [raid](raids.md) | when it is the nearest thing for them to burn |
| A [serpent](serpents.md) that comes up | within 16 m |
| A rogue serpent that only goes by | within 7 m |

## Safe ground

[Serpents](serpents.md) do not surface in rock. The rock you land on reaches 135 m out, and every other field has a rock outpost about 40 m wide to each side, on the side towards your base.

- Stay away from the edge: a serpent that surfaces bites up to 10 m around it, for 85 health.
- Noise on open ground draws them. Standing and broken steps make none, running makes nearly three times as much as walking, and digging machines far more. On [fertile ground](manna-and-ranks.md#fertile-ground) all of it counts for more. The arc round the compass shows how near one is to coming. Quiet lets it sink.
- From rank 4 on, rogue serpents come every 25 to 40 minutes and do cross the rock. They go for buildings, but come no closer than 70 m to its middle.

Open ground slows you by 12 %, wading by up to 42 %, and the river pushes you along. In deep water you [swim](movement.md#swimming).

## The world and the map

The world is 2,048 m across and you land in its middle. Eight manna fields lie around you. You can walk 1,000 m out and build up to 930 m out.

- The round radar shows 210 m around you: fields, ore, home, crew, harvesters, serpents and raiders.
- The map shows the whole world, how full each field is, deep grass, buildings, crew and vehicles. It rings each field in the colour of its [house](houses-and-raids.md#what-angers-them), marks [rubble](raids.md#what-they-broke) with a red cross, shows a banner where a party is on its way, and a red ring around a harvester in chains. Lost harvesters only appear once you have been within 260 m.
- Every kind of building has a colour of its own on the map. The [switches](#what-the-map-shows) beside it choose what you see.
- Turn the mouse wheel for a closer look and pull the map with the left button. [Keys and buttons](controls.md#on-the-map) do the same.
- The needle in the corner of the map points north. Press it, and the map turns with you, so that what lies ahead of you is up. Press it again for north up. The cross under it shows where you are and goes along with you until you move the map.
- The compass turns with you. *Compass turns with you* in the [settings](settings.md#all-settings), page Game, keeps north up there too.
- Press an empty [wheel of eyes](giants-and-flight.md#sending-it-home) or [great eagle](birds.md#the-nest) on the map to send it home.

![The map closer and turned: the needle in its corner points north, below it the buttons for closer, farther and where you are](img/map_turned.jpg)

### What the map shows

![The map close to a base: purple machines, golden power, blue streams, brown tracks, white defences, and red frames around what stands still](img/map_layers.jpg)

| On the map | What it is | Switch |
|---|---|:-:|
| Red frame | A machine that [stands still](factory.md#what-stands-still), or a harvester that waits | yes |
| White with a dark rim | Defences | yes |
| Gold | Power | |
| Purple | Machines: production, manna and serpents | |
| Green | Fields and flocks | |
| Brown | Golden tracks, signal lamps and chariot stops | yes |
| Blue | Streams, partings, eyes, burrows and hoists | yes |
| Dark | All other buildings | |
| Names | Names of fields, deep grass, pins, herds and merchants. Numbers stay | yes |

*Idle machines* is off until you switch it on. Come closer and rest the pointer on a red frame to read why the machine stands still. Press it, and you are led there.

The switches are yours alone, and you keep them from world to world.

### Pins

![The map with the plate of a pin: its name and eight signs](img/pins.jpg)

Press the ground on the map, without pulling it, to set a pin there, with a sign and a name of up to 24 letters. Press a pin to change it, follow it or remove it. *Pins* on the map lists them all, and *Pin this place* there sets one where you stand.

- *Crew* shows it to everybody, and anybody may change or remove it. *Only me* shows it to nobody else. Alone there is no such choice, and your pins are the crew's when friends join.
- *Follow* puts its mark on the compass. It ends when you are within 10 m.
- Radar and map show the pins, the names are only on the map.
- A crew can have 40 pins, and each player 20 of their own. They are saved with the world.

[All pages](README.md) · [Getting started](getting-started.md) · [Serpents](serpents.md) · [Combat](combat.md) · [Pranks and rescue](pranks-and-rescue.md)
