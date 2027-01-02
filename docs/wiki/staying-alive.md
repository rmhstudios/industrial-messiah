<!-- from: scripts/sim/sim.gd scripts/client/player.gd scripts/sim/terrain.gd scripts/sim/factory.gd scripts/sim/parts/lazarus.gd scripts/sim/parts/pins.gd scripts/sim/parts/tasks.gd scripts/client/features/tasks.gd scripts/client/chart.gd Data.LAZARUS Data.STORM_WARN Data.PLAYER_HP Data.WORLD Data.SQUARE Data.PLATEAU_R Data.PINS Data.TASKS scripts/client/features/layers.gd -->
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

A storm makes manna grow five times as fast and wind flowers give more, while sunflowers lose 70% of their power.

## Rooms

Beds and shelves can only stand in a finished room.

![Inside a room: shelves with cloth, jars and scrolls, a stained window](img/inside.jpg)

- It needs mosaic floor, a roof over every tile, and a wall, window or doorway on every open side, with at least one doorway.
- *Whole room* builds one of 6 × 6 m at once. Placed against another room, it shares the wall.
- Rooms stand on rock within 130 m of where you landed, and may have up to 400 tiles.
- A roof falls when no wall holds it any more.
- Within 6 m of the middle of the cottage you also count as indoors.

Press E on a bed to wake there from now on. At your bed you also change your [calling](callings.md). A bed you build is yours at once. Far from home, pitch a [tent](tent.md). When it says *Sleep here*, a [dream](trade.md#seven-fat-years-seven-lean) waits for you.

## Dying and waking

**Alone, or when everybody has fallen**, you wake after 8 seconds before your tent, in your bed or beside the cottage, with full health. The pack is lost.

**With a friend still standing** you lie where you fell for up to 120 seconds, with your pack.

| How you get up | Health | Pack |
|---|---|---|
| Carried within 8 m of a bed or 14 m of the cottage, friend kneels 2 seconds | 60 | kept |
| Friend kneels 10 seconds where you lie | 25 | half kept |
| You give up with E, or time runs out | 100 | lost |

While a raider or a surfaced serpent is within 12 m, nobody can be raised where they lie. By a bed or the cottage they can. Gear, talents, stores and research are never lost. More on this in [Pranks and rescue](pranks-and-rescue.md).

## Safe ground

[Serpents](serpents.md) do not surface in rock. The rock you land on reaches 135 m out. Every other field has a rock outpost on the side towards your base, about 40 m wide to each side.

- Stay away from the edge: a serpent that surfaces bites up to 10 m around it, for 85 health.
- Noise on open ground draws them. Standing and broken steps make none, running makes nearly three times as much as walking, and digging machines far more. On [fertile ground](manna-and-ranks.md#fertile-ground) all of it counts for more. The arc round the compass shows how near one is to coming. Quiet lets it sink.
- From rank 4 on, rogue serpents come every 25 to 40 minutes and do cross the rock. They go for buildings, but come no closer than 70 m to its middle.

Open ground slows you by 12%, wading by up to 42%, and the river pushes you along. In deep water you [swim](movement.md#swimming).

## The world and the map

The world is 4,096 m across and you land in its middle. The settled land, the inner 2,048 m, holds the eight manna fields, the herds and the merchants, and you can build up to 930 m out. Beyond it lies wild land, up to 2,000 m out: you can walk, ride and fly there, nothing withers there and no serpent digs there. In the south and east cliffs shut it in. In the west, from about 1,300 m out, lies the great sea, 12 to 25 m deep, with seven islands and a harbour bay due west of your home. It runs along the north too, and an arm of it down the east. There is no current in it, but at the end of the world the water carries you back. The map opens on the settled land, or around you if you are out in the wild. Farthest out it shows all of the land.

- The round radar shows 210 m around you: fields, ore, home, crew, harvesters, serpents and raiders.
- The map shows the whole world, how full each field is, deep grass, buildings, crew and vehicles. It draws a ring round each field in the colour of its [house](houses-and-raids.md#what-angers-them), marks [rubble](raids.md#what-they-broke) with a red cross, and puts a red ring around a harvester in chains. A banner shows where a party is on its way. Lost harvesters only appear once you have been within 260 m.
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

These are the usual colours. *Colours* and *Patterns* in the [settings](settings.md#colours-you-can-tell-apart) give others, and a sign for each kind.

*Idle machines* is off until you switch it on. Come closer and rest the pointer on a red frame to read why the machine stands still. Press it, and you are led there.

The switches are yours alone, and you keep them from world to world.

### Pins

![The map with the plate of a pin: its name and eight signs](img/pins.jpg)

Press the ground on the map, without pulling it, to set a pin there, with a sign and a name of up to 24 letters. Press a pin to change it, follow it or remove it. *Pins* on the map lists them all, and *Pin this place* there sets one where you stand. Pins are for the garden, so there are none to set in the caverns or the clouds.

- *Crew* shows it to everybody, and anybody may change or remove it. *Only me* shows it to nobody else. Alone there is no such choice, and your pins are the crew's when friends join.
- *Follow* puts its mark on the compass. It ends when you are within 10 m.
- Radar and map show the pins, the names are only on the map.
- A crew can have 40 pins, and each player 20 of their own. They are saved with the world.

### Tasks

![The page Tasks: open ones with who is on them, how far they are and their buttons, a finished one below](img/tasks.jpg)

A task is something to do, in your own words, up to 60 letters. *Journal*, *Tasks*, *New task*. Alone it is your notebook.

- A task can have a place: *Here* is where you stand, *On the map* lets you press the place. With a controller, move the map and choose *Here in the middle*. In the caverns and the clouds you can only write one without a place.
- *Take on* puts your name on it, and it stands on your screen under the crew's goals, the first 3 of them. *Put down* takes your name off. Several players can be on one task.
- Tick the box to finish it. Finished ones stay at the bottom, the last 12 of them. Tick again to open one.
- Anybody may change, finish or remove any task.
- Radar and map show an open task with a place as a square, filled and ticked if you are on it. Press it on the map to take it on, finish or change it.
- *Follow* puts its mark on the compass, until you are within 10 m. You follow a task or a pin, not both.
- A crew can have 40 open tasks. They are saved with the world.

[All pages](README.md) · [Getting started](getting-started.md) · [Serpents](serpents.md) · [Combat](combat.md) · [Pranks and rescue](pranks-and-rescue.md)
