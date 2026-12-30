<!-- from: scripts/tiers.gd scripts/sim/parts/trowel.gd scripts/client/features/trowel.gd Tiers.OF Tiers.WAYS Tiers.ROADS Tiers.FLEET Tiers.WORN -->
# Tiers

Most things you build come in tiers. A higher one does the same work better in the same place.

1. Learn the tier at the [scriptorium](research.md).
2. Press **Shift + X** to take the trowel.
3. Look at a building and click. It is raised where it stands.

Its goods, recipe, streams, settings and damage stay as they are. You pay the difference in goods from your [stores](factory.md#stores).

## The trowel

| Button | What it does |
|---|---|
| Shift + X | Takes the trowel, or puts it away |
| Left mouse | Raises what you look at |
| Hold left mouse and drag | Raises all that you draw over, up to 200 at once |
| Q | Chooses another tier, also a lower one |
| Right mouse or Shift + X | Done |

On a controller: hold View and press Menu to take it. A raises, Y chooses the tier, B or LT ends.

- You reach 60 m. You have to stand on the ground, not in a vehicle.
- The card under the crosshair shows the tier, what it does and what it costs. Gold light: it can be raised. Red: it cannot.
- If the goods do not reach for everything you marked, the nearest are raised first.
- Streams are drawn over on their own, apart from everything else.
- Without the research, nothing is raised.

**Other ways.** In the window of a machine (E), press the *Raise* button. To build a higher tier at once, press Q while the ghost is out. That does not work on the [Behemoth](behemoth-village.md), nor while you have a free one of that building. The build menu lists each building once.

## Lowering

Choose a lower tier with Q. You get back the goods of the steps you take away, less by what mending would cost if the building is damaged. The extra that the curse of [Toil](forbidden-fruit.md) adds does not come back. A chest or stop that holds more than the lower tier has room for must be emptied first. [Taking a building down](buildings.md#placing) gives back all of its tiers.

## What is cheapest

More of the first tier is always cheaper, in goods and in power. A higher tier saves what is short: ground, room, streams, fuel or steps. Burning bushes and pillars of fire are the exception: a higher tier makes more power out of the same fuel.

## Eyes and great bows

The third tier is a choice.

- The **far** one, *Far-seeing eye* or *Bow of Jonathan*, reaches further.
- The **fierce** one, *Burning eye* or *Bow of steel*, strikes harder. The Burning eye also goes through halos.

You can change your mind later with the trowel: choose the other one. See [Defence](defence.md).

## Every tier

Cost is what each step costs for itself. A crew with a [covenant](flood.md) may pay more or less.

### Deeper: veins

<!-- data:tiers:vein -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/miner.png" width="48" alt=""> | **Ore miner** | I | 60 a minute | -4 | 12 iron plate |  |
|  |  | II | 120 a minute | -10 | 6 gearset, 4 fireforged steel | [Deeper veins](research.md), 5 |
|  |  | III | 240 a minute | -26 | 3 motor, 2 heavy frame | [Deepest veins](research.md), 9 |
| <img src="../../assets/icons/sandpump.png" width="48" alt=""> | **Whelk pump** | I | 60 a minute | -4 | 14 iron plate, 4 gearset | [Glasswork](research.md), 3 |
|  |  | II | 120 a minute | -10 | 8 gearset, 4 fireforged steel | [Deeper veins](research.md), 5 |
|  |  | III | 240 a minute | -26 | 3 motor, 2 heavy frame | [Deepest veins](research.md), 9 |
| <img src="../../assets/icons/windtrap.png" width="48" alt=""> | **Dew lily** | I | 40 a minute | -3 | 20 iron plate, 10 copper wire | [Dew lilies](research.md), 3 |
|  |  | II | 80 a minute | -7 | 10 glass, 8 fireforged steel | [Deeper veins](research.md), 5 |
|  |  | III | 160 a minute | -18 | 4 motor, 2 heavy frame | [Deepest veins](research.md), 9 |

<!-- /data -->

### Quicker: fires, halls and baskets

Each tier works faster than the first by the number shown, and draws much more power.

<!-- data:tiers:works -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/smelter.png" width="48" alt=""> | **Refiner's fire** | I |  | -6 | 16 iron plate |  |
|  |  | II | 1.5 times as fast | -11 | 4 fireforged steel, 4 gearset | [Wrought works](research.md), 6 |
|  |  | III | 2.0 times as fast | -18 | 2 motor, 1 heavy frame, 2 circuit | [Skilful works](research.md), 10 |
|  |  | IV | 3.0 times as fast | -38 | 2 logic core, 2 manna essence | [Perfect works](research.md), 13 |
| <img src="../../assets/icons/assembler.png" width="48" alt=""> | **Craftsmen's hall** | I |  | -10 | 30 iron plate, 10 copper wire |  |
|  |  | II | 1.5 times as fast | -18 | 6 fireforged steel, 6 gearset, 2 circuit | [Wrought works](research.md), 6 |
|  |  | III | 2.0 times as fast | -30 | 3 motor, 2 heavy frame | [Skilful works](research.md), 10 |
|  |  | IV | 3.0 times as fast | -64 | 4 logic core, 3 manna essence | [Perfect works](research.md), 13 |
| <img src="../../assets/icons/refinery.png" width="48" alt=""> | **Refinery** | I |  | -14 | 40 iron plate, 10 gearset, 20 copper wire | [Refining](research.md), 2 |
|  |  | II | 1.5 times as fast | -25 | 10 fireforged steel, 2 motor, 10 glass | [Wrought works](research.md), 6 |
|  |  | III | 2.0 times as fast | -42 | 3 heavy frame, 10 circuit | [Skilful works](research.md), 10 |
|  |  | IV | 3.0 times as fast | -90 | 6 logic core, 5 manna essence | [Perfect works](research.md), 13 |
| <img src="../../assets/icons/worm_pen.png" width="48" alt=""> | **Serpent basket** | I |  | -20 | 60 fireforged steel, 60 glass, 8 motor | [Serpent baskets](research.md), 6 |
|  |  | II | 1.5 times as fast | -36 | 6 heavy frame, 6 motor | [Skilful works](research.md), 10 |
|  |  | III | 2.0 times as fast | -60 | 4 logic core, 8 heavy frame | [Perfect works](research.md), 13 |

<!-- /data -->

### Larger: stores

Nothing new to learn: the research is that of the material.

<!-- data:tiers:store -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/crate.png" width="48" alt=""> | **Treasure chest** | I | Holds 400 |  | 20 iron plate |  |
|  |  | II | Holds 800 |  | 6 fireforged steel | [Fireforged steel](research.md), 4 |
|  |  | III | Holds 1600 |  | 2 heavy frame | [Heavy frames](research.md), 7 |
| <img src="../../assets/icons/rack.png" width="48" alt=""> | **Shelves** | I | Holds 300 |  | 15 iron plate |  |
|  |  | II | Holds 600 |  | 5 fireforged steel | [Fireforged steel](research.md), 4 |
|  |  | III | Holds 1200 |  | 2 heavy frame | [Heavy frames](research.md), 7 |
| <img src="../../assets/icons/silo.png" width="48" alt=""> | **Granary** | I | Holds 1500 |  | 60 iron plate, 10 gearset | [Granaries](research.md), 2 |
|  |  | II | Holds 3000 |  | 24 fireforged steel | [Fireforged steel](research.md), 4 |
|  |  | III | Holds 6000 |  | 7 heavy frame | [Heavy frames](research.md), 7 |
|  |  | IV | Holds 12000 |  | 8 logic core | [Logic cores](research.md), 10 |
| <img src="../../assets/icons/pad.png" width="48" alt=""> | **Harvester pad** | I | Holds 2000 | -5 | 25 iron plate, 5 gearset | [Manna harvester](research.md), 1 |
|  |  | II | Holds 4000 | -5 | 12 fireforged steel | [Fireforged steel](research.md), 4 |
|  |  | III | Holds 8000 | -5 | 4 heavy frame | [Heavy frames](research.md), 7 |

<!-- /data -->

### Fuller: flowers

<!-- data:tiers:leaf -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/turbine.png" width="48" alt=""> | **Wind flower** | I | 24 kW | +24 | 16 iron plate, 8 copper wire |  |
|  |  | II | 36 kW | +36 | 10 glass, 4 gearset | [Grafted boughs](research.md), 7 |
|  |  | III | 60 kW | +60 | 3 motor, 4 circuit | [Boughs over the wall](research.md), 11 |
| <img src="../../assets/icons/solar.png" width="48" alt=""> | **Great sunflower** | I | 45 kW | +45 | 20 glass, 4 circuit, 10 iron plate | [Great sunflowers](research.md), 5 |
|  |  | II | 70 kW | +70 | 6 circuit, 4 fireforged steel | [Grafted boughs](research.md), 7 |
|  |  | III | 110 kW | +110 | 2 motor, 1 logic core | [Boughs over the wall](research.md), 11 |

<!-- /data -->

### Not consumed: fires

<!-- data:tiers:fire -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/generator.png" width="48" alt=""> | **Burning bush** | I | 160 kW, for the same fuel | +160 | 20 fireforged steel, 4 motor, 6 circuit | [Manna fuel](research.md), 5 |
|  |  | II | 240 kW, for the same fuel | +240 | 3 heavy frame, 6 circuit | [Not consumed](research.md), 9 |
|  |  | III | 360 kW, for the same fuel | +360 | 3 logic core, 4 heavy frame | [Light of the camp](research.md), 13 |
| <img src="../../assets/icons/reactor.png" width="48" alt=""> | **Pillar of fire** | I | 900 kW, for the same fuel | +900 | 30 heavy frame, 10 logic core, 30 motor | [Pillar of fire](research.md), 12 |
|  |  | II | 1350 kW, for the same fuel | +1350 | 12 logic core, 12 heavy frame | [Not consumed](research.md), 9 |
|  |  | III | 2000 kW, for the same fuel | +2000 | 20 logic core, 15 manna essence | [Light of the camp](research.md), 13 |

<!-- /data -->

### Harder: bulwarks

<!-- data:tiers:stone -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/wall.png" width="48" alt=""> | **Bulwark** | I | Withstands 500 |  | 8 iron plate |  |
|  |  | II | Withstands 1500 |  | 4 fireforged steel | [Fireforged steel](research.md), 4 |
|  |  | III | Withstands 3500 |  | 1 heavy frame | [Heavy frames](research.md), 7 |

<!-- /data -->

### Sharper: eyes and bows

<!-- data:tiers:watch -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/turret.png" width="48" alt=""> | **Watching eye** | I | Sees 26 m, strikes 14 a second | -5 | 20 iron plate, 8 gearset, 10 copper wire | [Watching eyes](research.md), 3 |
|  |  | II | Sees 28 m, strikes 18 a second | -5 | 6 gearset, 4 circuit | [Set a watch](research.md), 8 |
|  | **Far-seeing eye** | III | Sees 42 m, strikes 20 a second | -5 | 2 heavy frame, 8 circuit | [Watch in the night](research.md), 11 |
|  | **Burning eye** | III | Sees 28 m, strikes 30 a second. Shields do not help | -5 | 4 motor, 1 heavy frame | [Watch in the night](research.md), 11 |
| <img src="../../assets/icons/harpoon.png" width="48" alt=""> | **Great bow** | I | Sees 70 m, strikes 45 a second | -15 | 30 fireforged steel, 6 motor, 4 heavy frame | [Great bows](research.md), 8 |
|  |  | II | Sees 70 m, strikes 58 a second | -15 | 4 heavy frame | [Set a watch](research.md), 8 |
|  | **Bow of Jonathan** | III | Sees 110 m, strikes 62 a second | -15 | 3 logic core | [Watch in the night](research.md), 11 |
|  | **Bow of steel** | III | Sees 70 m, strikes 95 a second | -15 | 3 logic core | [Watch in the night](research.md), 11 |

<!-- /data -->

### Wider: help

<!-- data:tiers:reach -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/repair.png" width="48" alt=""> | **Balm of Gilead** | I | Reaches 24 m | -8 | 10 fireforged steel, 6 circuit, 2 motor | [Balm of Gilead](research.md), 7 |
|  |  | II | Reaches 32 m | -12 | 4 circuit, 6 fireforged steel | [Set a watch](research.md), 8 |
|  |  | III | Reaches 42 m | -20 | 1 logic core, 2 motor | [Watch in the night](research.md), 11 |
| <img src="../../assets/icons/barracks.png" width="48" alt=""> | **Watchmen's tower** | I | 3 guards | -5 | 80 iron plate, 20 fireforged steel, 20 pot of manna | [Watchmen](research.md), 7 |
|  |  | II | 4 guards | -5 | 30 fireforged steel, 15 pot of manna | [Set a watch](research.md), 8 |
|  |  | III | 5 guards | -5 | 6 heavy frame, 20 pot of manna | [Watch in the night](research.md), 11 |
| <img src="../../assets/icons/dock.png" width="48" alt=""> | **Seraph perch** | I | Lifts 3 harvesters at a time | -20 | 10 heavy frame, 12 motor, 20 circuit | [Seraph](research.md), 8 |
|  |  | II | Lifts 5 harvesters at a time | -35 | 4 logic core, 6 heavy frame | [Logic cores](research.md), 10 |

<!-- /data -->

### Swifter: streams, burrows and stops

<!-- data:tiers:road -->

|  |  | Tier | What it does | Power, kW | Cost of this step | Research, rank |
|---|---|---|---|--:|---|---|
| <img src="../../assets/icons/belt1.png" width="48" alt=""> | **Stream** | I | 120 items a minute |  | 1 iron plate |  |
|  | **Fast stream** | II | 300 items a minute |  | 1 gearset | [Fast streams](research.md), 3 |
|  | **Rushing stream** | III | 600 items a minute |  | 1 fireforged steel, 1 motor, and gives back 1 iron plate, 1 gearset | [Rushing streams](research.md), 9 |
| <img src="../../assets/icons/tunnel.png" width="48" alt=""> | **Burrow** | I | 300 items a minute |  | 6 iron plate, 1 gearset | [Eyes and burrows](research.md), 3 |
|  |  | II | 600 items a minute |  | 4 fireforged steel, 1 motor | [Rushing streams](research.md), 9 |
| <img src="../../assets/icons/stop.png" width="48" alt=""> | **Chariot stop** | I | Holds 400. 300 items a minute in, and as many out |  | 40 iron plate, 10 fireforged steel | [Chariots of fire](research.md), 6 |
|  |  | II | Holds 800. 600 items a minute in, and as many out |  | 20 fireforged steel, 4 motor, 2 heavy frame | [Rushing streams](research.md), 9 |

<!-- /data -->

## The whole fleet

Harvesters and manna spires are raised by research alone. Learn it once and every one of them has it. See [Harvesters](harvesters.md#stronger-harvesters).

<!-- data:fleet -->

|  | Tier | Research, rank |
|---|---|---|
| Harvester | I | [Manna harvester](research.md), 1 |
| Harvester | II | [Stronger harvesters](research.md), 6 |
| Harvester | III | [Mighty harvesters](research.md), 10 |
| Manna spire | I | [Manna spires](research.md), 6 |
| Manna spire | II | [Deep drilling](research.md), 13 |

<!-- /data -->

## Water skins

Water skins have three tiers as well. Each is made at the carpenter's shop after the one before it, and makes your water last longer. See [Gear](research.md#gear) and [Water](staying-alive.md#water).

## Tablets

A [tablet](tablets.md) keeps the tier of every piece. A tier you have not learned, or cannot pay for, is laid lower.

[All pages](README.md) · [Buildings](buildings.md) · [Factory](factory.md) · [Research](research.md) · [Tablets](tablets.md) · [Defence](defence.md)
