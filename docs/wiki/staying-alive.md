<!-- from: scripts/sim/sim.gd scripts/client/player.gd scripts/sim/terrain.gd scripts/sim/factory.gd scripts/sim/parts/lazarus.gd scripts/sim/parts/pins.gd scripts/client/chart.gd Data.LAZARUS Data.WATER Data.STORM_WARN Data.PLAYER_HP Data.WORLD Data.SQUARE Data.PLATEAU_R Data.PINS -->
# Staying alive

Sun, serpents and raiders are what wears you down. Dying costs you the pack you carry and nothing else.

## Health

You have 100 health. Six seconds after the last hit it comes back at 6 a second, as long as you have water. On living [land](land.md) you also heal 1 a second, even right after a blow.

Falling never hurts, from any height. A hard landing only breaks a tablet in your hands.

Guard, dash and the halo are on the [Combat](combat.md) page.

## Water

You have 100 water and lose it in the sun on open ground.

| Where | A full supply lasts |
|---|---|
| Open ground by day, walking | 8 minutes |
| Open ground by day, running | 5½ minutes |
| On foot outside in a storm, day or night, even on rock | 5½ minutes |
| Without a storm: on rock, in shade or at night. Always: indoors or in a vehicle | for ever |

- Living land dries you up to half as fast. Withered land dries you by day even in shade and on rock. Only a room, a vehicle or the night helps there.
- Riding a serpent does not shade you.
- Below 25 you cannot run.
- At 0 you stop healing and lose 1.5 health a second, down to 40. Thirst alone never kills.
- You drink by standing within 16 m of the cottage or 9 m of a dew lily that has power, or of the [rock that gives water](wonders.md#water-from-the-rock). A full drink takes 7 seconds. In a [river of blood](plagues.md) only that rock still gives water.
- A water skin from the carpenter's shop makes water last one and a half times as long. Its second and third [tier](tiers.md#water-skins), twice and three times. A [feast](farming.md#a-feast) adds half as much again.

Shade comes from hills up to 90 m away and buildings up to 14 m away. Trees do not count. A [pillar of cloud](wonders.md#pillar-of-cloud) brings its own.

## Day and night

A day lasts 24 minutes. It is light from 06:00 to 18:00 and dark for the other 12 minutes. The sun dries you from about 06:45 to 17:15. A new world begins at 07:12.

![The base at night](../../media/night.jpg)

## Storms

The first storm comes after 15 minutes, the next ones 15 to 28 minutes apart. Each lasts 90 to 170 seconds. Get indoors or into a vehicle.

You have a minute. Before each storm the wind rises and turns, the birds fall silent, and the clock counts down to it.

A storm also makes manna grow five times as fast and wind flowers give more, while sunflowers lose 70 % of their power.

## Rooms

A finished room is shade and shelter, and beds and shelves can only stand in one.

![Inside a room: shelves with cloth, jars and scrolls, a stained window](img/inside.jpg)

- It needs mosaic floor, a roof over every tile, and a wall, window or doorway on every open side, with at least one doorway.
- *Whole room* builds one of 6 × 6 m at once. Placed against another room, it shares the wall.
- Rooms stand on rock within 130 m of where you landed, and may have up to 400 tiles.
- A roof falls when no wall holds it any more.
- Within 6 m of the middle of the cottage you also count as indoors.

Press E on a bed to wake there from now on. A bed you build is yours at once. When it says *Sleep here*, a [dream](trade.md#seven-fat-years-seven-lean) waits for you.

## Dying and waking

**Alone, or when everybody has fallen**, you wake after 8 seconds in your bed or beside the cottage, with full health and water. The pack is lost.

**With a friend still standing** you lie where you fell for up to 120 seconds, with your pack.

| How you get up | Health | Pack |
|---|---|---|
| Carried within 8 m of a bed or 14 m of the cottage, friend kneels 2 seconds | 60 | kept |
| Friend kneels 10 seconds where you lie | 25 | half kept |
| You give up with E, or time runs out | 100 | lost |

While a raider or a surfaced serpent is within 12 m, nobody can be raised where they lie. By a bed or the cottage they can. Gear, talents, stores and research are never lost. More on this in [Pranks and rescue](pranks-and-rescue.md).

## Safe ground

[Serpents](serpents.md) do not surface in rock. The rock you land on reaches 135 m out, and every other field has a rock outpost about 40 m wide to each side, on the side towards your base.

- Stay away from the edge: a serpent that surfaces bites up to 10 m around it, for 85 health.
- Noise on open ground draws them. Standing and broken steps make none, running makes nearly three times as much as walking, and digging machines far more. On [fertile ground](manna-and-ranks.md#fertile-ground) all of it counts for more. The arc round the compass shows how near one is to coming. Quiet lets it sink.
- From rank 4 on, rogue serpents come every 25 to 40 minutes and do cross the rock. They go for buildings, but come no closer than 70 m to its middle.

Open ground slows you by 12 %, wading by up to 42 %, and the river pushes you along. In deep water you [swim](movement.md#swimming).

## The world and the map

The world is 4,096 m across and you land in its middle. The settled land, the inner 2,048 m, holds the eight manna fields, the herds and the merchants, and you can build up to 930 m out. Beyond it lies wild land, up to 2,000 m out: you can walk, ride and fly there, nothing withers there and no serpent digs there. In the south and east cliffs shut it in. In the west, from about 1,300 m out, lies the great sea, 12 to 25 m deep, with seven islands and a harbour bay due west of your home. It runs along the north too, and an arm of it down the east. There is no current in it, but at the end of the world the water carries you back. The map opens on the settled land, or around you if you are out in the wild. Farthest out it shows all of the land.

- The round radar shows 210 m around you: fields, ore, home, crew, harvesters, serpents and raiders.
- The map shows the whole world, how full each field is, deep grass, buildings, crew and vehicles. It rings each field in the colour of its [house](houses-and-raids.md#what-angers-them), marks [rubble](raids.md#what-they-broke) with a red cross, shows a banner where a party is on its way, and a red ring around a harvester in chains. Lost harvesters only appear once you have been within 260 m.
- Turn the mouse wheel for a closer look and pull the map with the left button. [Keys and buttons](controls.md#on-the-map) do the same.
- The needle in the corner of the map points north. Press it, and the map turns with you, so that what lies ahead of you is up. Press it again for north up. The cross under it shows where you are and goes along with you until you move the map.
- The compass turns with you. *Compass turns with you* in the [settings](settings.md#all-settings), page Game, keeps north up there too.
- Press an empty [wheel of eyes](giants-and-flight.md#sending-it-home) or [great eagle](birds.md#the-nest) on the map to send it home.

![The map closer and turned: the needle in its corner points north, below it the buttons for closer, farther and where you are](img/map_turned.jpg)

### Pins

![The map with the plate of a pin: its name and eight signs](img/pins.jpg)

Press the ground on the map, without pulling it, to set a pin there, with a sign and a name of up to 24 letters. Press a pin to change it, follow it or remove it. *Pins* on the map lists them all, and *Pin this place* there sets one where you stand.

- *Crew* shows it to everybody, and anybody may change or remove it. *Only me* shows it to nobody else. Alone there is no such choice, and your pins are the crew's when friends join.
- *Follow* puts its mark on the compass. It ends when you are within 10 m.
- Radar and map show the pins, the names are only on the map.
- A crew can have 40 pins, and each player 20 of their own. They are saved with the world.

[All pages](README.md) · [Getting started](getting-started.md) · [Serpents](serpents.md) · [Combat](combat.md) · [Pranks and rescue](pranks-and-rescue.md)
