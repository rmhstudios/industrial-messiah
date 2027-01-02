<!-- from: scripts/sim/sim.gd scripts/sim/spice.gd native/src/spice.rs scripts/sim/parts/offering.gd scripts/client/features/offering.gd scripts/sim/parts/keep.gd scripts/sim/parts/fertile.gd scripts/client/features/fertile.gd native/src/fertile.rs Data.FERTILE Data.RESERVE Data.REGROW Data.STORM_GROW Data.LEGEND Data.LEGEND_DEPTH Data.PROPHECIES Data.ERGS Data.CREWS -->
# Manna and ranks

All the manna your crew has ever taken out of the ground is one number at the top of the screen. It makes your rank, and rank opens research, fields and trouble. It never falls: selling, refining or losing manna afterwards changes nothing. From rank 5 on a rank also asks for an [offering](#the-offering) of goods, ranks 5 and 9 for a [friend among the houses](#friends-that-ranks-ask-for), and some ranks for a [fight](#fights-that-ranks-ask-for).

![A harvester gathers manna](../../media/harvester.jpg)

## Ways to gather

These are the speeds where Good [ground](#fertile-ground) begins. Rich ground is faster, Stony ground slower.

| | Manna a minute | |
|---|--:|---|
| By hand | 90 | Hold the left mouse with the tool in hand. Your pack holds 120 |
| Manna spire | 36 | Works by itself, on a field you have the charter for |
| [Harvester](harvesters.md) | 192 and more | Autopilot comes with research |
| [Behemoth and Leviathan](giants-and-flight.md) | 4,800 and 3,600 | From rank 11 and 14 |
| Golden pot | 300 | From rank 12, by itself on a drift in the [clouds](clouds.md), of which there are 8 |

The load of a lost harvester that you tow home counts as well. Harvesters, spires and your own steps on open ground draw [serpents](serpents.md).

## Fields

![The map: the eight fields, each ringed in the colour of its house, and the deep grass as light blue circles](img/map.jpg)

There are eight fields. The first is yours. For each of the others you buy a **charter**: P, *Charters*, for which you need a [trade mast](trade.md#the-mast). It takes the rank and the talents, and the order is up to you, so you may leave one out. Without its charter nobody can take manna from a field. The house whose land it is [does not like it](houses-and-raids.md#what-angers-them).

<!-- data:fields -->

| Field | Rank | Charter, talents | Metres from home | Share of the manna |
|---|--:|--:|--:|--:|
| **First Meadow** | 0 | yours | 235 | 3% |
| **Valley of Achor** | 3 | 8,000 | 285 | 5% |
| **Singing Hills** | 5 | 30,000 | 330 | 8% |
| **Sea of Glass** | 7 | 70,000 | 480 | 11% |
| **Vale of Siddim** | 8 | 180,000 | 560 | 15% |
| **Valley of Dry Bones** | 10 | 420,000 | 620 | 17% |
| **Field of Blood** | 11 | 800,000 | 740 | 19% |
| **Land of Nod** | 13 | 1,400,000 | 790 | 22% |

<!-- /data -->

The share says how much of the garden's manna lies in a field. A garden holds 9,000,000, and twice that once the [world has grown](multiplayer.md#a-world-grows-with-its-crew). Then a charter costs twice the talents too. After a [flood](flood.md) the next garden holds 1.7 times the manna of the one before.

**Running dry.** A field is richest near its middle and thins out towards the edge. Digging is as fast as ever as long as there is manna within reach: about 5 m by hand, 9 m for a harvester, 20 m for a spire. Then that spot is empty, and you move on. So a field that runs dry means more driving and shorter stops, not slower digging. Harvesters on autopilot look for a good spot: near, with much manna, on fertile ground. They pass by what is nearly bare. The ring under *Charters* and on the map (M) shows how much a field has left, in per cent.

**Growing back.** Every spot fills up again, from empty to full in 8 hours of play, and never beyond what it held at the start.

- In a storm it grows 5 times as fast. With the usual storms 8 hours become about 6.
- On [living land](land.md) it grows 25% faster, and the gift of [Husbandry](forbidden-fruit.md) adds 15%.
- It grows on fields without a charter, too.
- Manna that has grown back counts for your rank like any other.

A bare spot grows no faster than one that is nearly full, so several fields in use give more than one.

## Fertile ground

Some ground gives up its manna faster than other ground. This goes for your hands, harvesters, giants and manna spires alike.

<!-- data:soil -->

| Ground | Digs this many times as fast |
|---|---|
| **Stony** | under 0.75 |
| **Lean** | 0.75 to 1 |
| **Good** | 1 to 1.35 |
| **Rich** | 1.35 and more |

<!-- /data -->

- **First Meadow** is Good all over.
- **Every other field** is poor for the most part. It is Rich beside the flat rock at the near side of the field.
- Fertile ground is dug faster. It holds no more manna and grows back no faster, so a spot there is empty sooner.
- A manna spire stays where you put it, so look for good ground first. The line at the bottom says the grade while you place one, and looking at a spire says it too.
- While a house [holds the rock beside a field](held-ground.md), nothing in that field digs faster than Lean ground. Cut the banner and all of it is yours, or break its [manna works](held-ground.md#manna-works) there for a while.
- Rich ground is loud: [serpents](serpents.md#what-calls-them) come sooner for noise made on it.

![The map with Fertility on: each field shaded from dark, Stony, to light, Rich, with the light patches on the side towards the middle](img/fertility.jpg)

To see it all, open the map and switch on *Fertility*. The darker a spot, the poorer. It and *Land* show one at a time.

## Ranks

Ranks go by share of what the garden held when you landed, so larger crews need more. The columns say how much manna a rank takes in the first garden.

<!-- data:ranks -->

| Rank | Title | Alone | Together | House | Fight | Opens |
|--:|---|--:|--:|---|---|---|
| 0 | **Dust of the Ground** | 0 | 0 |  |  |  |
| 1 | **Gleaner** | 108 | 216 |  |  | manna harvester |
| 2 | **Husbandman** | 1,260 | 2,520 |  |  | refining, ram's horns, tower of babel, tempered blade, nets and lines, granaries |
| 3 | **Tiller** | 4,905 | 9,810 |  |  | charter for the Valley of Achor, fast streams, eyes and burrows, watching eyes, glasswork, dew lilies, harvester autopilot, wheat and bread |
| 4 | **Manna Merchant** | 10,530 | 21,060 |  |  | pots of manna, fireforged steel, the law, ships of tarshish, electronics, olive groves, vines and bees, river nets |
| 5 | **Foreman of the Field** | 23,130 | 46,260 | a friend |  | charter for the Singing Hills, fishing boats, flocks, motors, manna fuel, halo, great sunflowers, signs and wonders, palm catapult, silver dove, deeper veins |
| 6 | **Serpent Keeper** | 57,600 | 115,200 |  |  | serpent baskets, manna spires, stronger harvesters, chariots of fire, wrought works, Psalm of Labour |
| 7 | **Baron of Streams** | 133,200 | 266,400 |  |  | charter for the Sea of Glass, watchmen, heavy frames, manna essence, wheel of eyes, balm of gilead, grafted boughs, Psalm of Harvest, Psalm of Shelter |
| 8 | **Firstfruits** | 250,200 | 500,400 |  |  | charter for the Vale of Siddim, seraph, great bows, set a watch, Psalm of Plenty |
| 9 | **Voice in the Wilderness** | 427,500 | 855,000 | an ally |  | pilgrim shrines, temple of solomon, servants of clay, rushing streams, flaming sword, shed scales, great eagle, deepest veins, not consumed |
| 10 | **Prophet of Throughput** | 676,800 | 1,353,600 |  | 1 captain | charter for the Valley of Dry Bones, logic cores, mighty harvesters, skilful works |
| 11 | **Divider of Waters** | 1,089,000 | 2,178,000 |  |  | charter for the Field of Blood, living water, behemoth, boughs over the wall, watch in the night, Psalm of Skill |
| 12 | **Rider of the Whirlwind** | 1,710,000 | 3,420,000 |  | 2 captains | pillar of fire, jacob's ladder |
| 13 | **The Awaited** | 2,610,000 | 5,220,000 |  |  | charter for the Land of Nod, deep drilling, light of the camp, perfect works |
| 14 | **Shadow of the Messiah** | 3,960,000 | 7,920,000 |  | 3 captains | leviathan, the colossus |
| 15 | **The Last Harvest** | 6,120,000 | 12,240,000 |  |  |  |
| 16 | **Keeper of Eden** | 9,000,000 | 18,000,000 |  | the crooked serpent tamed |  |

<!-- /data -->

## The offering

From rank 5 on the manna alone is not enough: the next rank also asks for goods. Give them at the **scriptorium**, out of your stores, all at once or a part at a time.

- The rank comes when both are there, the manna and the goods, in either order.
- Manna goes on counting while the goods are wanting. If the manna is there first, you are told once.
- Only the next rank can be given for. What is given does not come back.
- A larger crew is asked for more.

[Brass fittings, gold fittings and cunning work](items-and-recipes.md#goods-that-raise) are made in the craftsmen's hall.

<!-- data:offering -->

| Rank | Title | Alone | Together |
|--:|---|---|---|
| 5 | **Foreman of the Field** | 150 gearset | 300 gearset |
| 6 | **Serpent Keeper** | 200 fireforged steel, 60 circuit | 400 fireforged steel, 120 circuit |
| 7 | **Baron of Streams** | 500 brass fittings, 60 motor | 1,000 brass fittings, 120 motor |
| 8 | **Firstfruits** | 2,000 brass fittings, 400 pot of manna | 4,000 brass fittings, 800 pot of manna |
| 9 | **Voice in the Wilderness** | 6,000 brass fittings, 100 heavy frame | 12,000 brass fittings, 200 heavy frame |
| 10 | **Prophet of Throughput** | 2,500 gold fittings | 5,000 gold fittings |
| 11 | **Divider of Waters** | 8,000 gold fittings | 16,000 gold fittings |
| 12 | **Rider of the Whirlwind** | 13,000 gold fittings, 150 logic core | 26,000 gold fittings, 300 logic core |
| 13 | **The Awaited** | 2,000 cunning work, 12,000 brass fittings | 4,000 cunning work, 24,000 brass fittings |
| 14 | **Shadow of the Messiah** | 6,000 cunning work | 12,000 cunning work |
| 15 | **The Last Harvest** | 14,000 cunning work | 28,000 cunning work |
| 16 | **Keeper of Eden** | 20,000 cunning work | 40,000 cunning work |

<!-- /data -->

## Friends that ranks ask for

Two ranks also ask for a great house that thinks well of you:

| Rank | Title | What you need |
|--:|---|---|
| 5 | **Foreman of the Field** | A house that is your [friend or ally](houses-and-raids.md#how-they-think-of-you) |
| 9 | **Voice in the Wilderness** | A house that is your ally |

- A house that is [sworn to you](negotiations.md#houses-sworn-to-you) counts for both.
- [Gifts](trade.md#gifts), [contracts](houses-and-raids.md#contracts) and [met demands](negotiations.md#when-a-house-asks-something-of-you) raise favour. In a war a house takes no gifts: [offer it peace](negotiations.md#pacts) first.
- It is checked when you reach the rank, and nothing is spent. A rank you have stays, whatever the house thinks later.
- The rank comes as soon as the manna, the offering and the friend are all there.
- Favour and oaths do not go along into a new garden after a [flood](flood.md): there you win a friend again.

## Fights that ranks ask for

Four ranks also ask you to have won a fight:

| Rank | Title | What must be done |
|--:|---|---|
| 10 | **Prophet of Throughput** | Defeat 1 [captain](keeps.md) |
| 12 | **Rider of the Whirlwind** | Defeat 2 captains |
| 14 | **Shadow of the Messiah** | Defeat 3 captains |
| 16 | **Keeper of Eden** | Tame the [crooked serpent](crooked-serpent.md) |

- [Declare war](negotiations.md#declaring-war) on a captain's house before you go to him. Without a war his fall counts all the same, but it is [treachery](negotiations.md#treachery).
- Any captains count, in any order, also a friend's or an ally's. Beating one again does not count twice, and no rank asks for the fourth.
- Only what you have done in this garden counts. After a [flood](flood.md) you fight again.
- A rank you already have stays. The rank comes as soon as the manna, the offering and the fight are all there.
- Where a garden has fewer captains than a rank asks for, it asks only for those there are. With fewer than three, nobody asks for the serpent.
- Under the covenant Swords into plowshares no rank asks for a fight, nor in a world to which no enemy ever comes.

A [world from an older version](keeps.md#where-there-are-none) that had built on a keep's rock has no captain there.

## With each rank

With rank come other things:

| Rank | |
|---|---|
| 1 and each one after | A fruit ripens on the [forbidden tree](forbidden-fruit.md) |
| 2 | Houses send [contracts](trade.md#contracts), and [merchants](trade.md#merchants) camp in the garden |
| 3 | The first [raid](houses-and-raids.md#when-raids-come) comes 4 minutes later. Raids grow with every rank. [Dreams](trade.md#seven-fat-years-seven-lean) foretell plenty and famine |
| 4 | [Plagues](plagues.md) may come, and rogue [serpents](serpents.md) come for your base now and then |
| 15 | A rogue serpent rises at once, and a raid more than twice as large sets out |
| 16 | The [stone table](flood.md) appears. The garden goes on for as long as you like |

## After the last rank

Every further 5% of the garden's first manna is a step: 450,000, or 900,000 in a world that has grown. Your title gets a number, and with each step the [market](trade.md#prices) takes 3% more before prices fall. There is no last step.

[All pages](README.md) · [Harvesters](harvesters.md) · [Research](research.md) · [Trade](trade.md) · [Living and withered land](land.md)
