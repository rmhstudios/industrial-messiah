<!-- from: scripts/sim/parts/raids.gd scripts/sim/sim.gd scripts/sim/core/defence.gd scripts/sim/core/raiders.gd scripts/sim/core/repair.gd scripts/sim/factory.gd native/src/factory.rs native/src/foes.rs docs/BALANCE.md Data.BUILDINGS Data.SUPPLY scripts/tiers.gd scripts/sim/parts/writings.gd scripts/sim/parts/watchmen.gd Data.WATCH scripts/client/features/reach.gd Data.BALM_BUILDING Data.BALM_HARVESTER Data.EYES_LEAST Data.EYES_RANK Data.GUARDS_EVERY Data.GUARD_HP Data.GUARD_RANK_HP -->
# Defence

Defences protect your base while you are out in the fields. Raiders and serpents each need their own answer, because no building can hurt both.

## What each one does

| Building | Rank | Range | Works against | Strength | Power |
|---|---|---|---|---|---|
| Watching eye | 3 | 26 m | Raiders | 14 damage a second, +6% per rank. Half against halos | 5 kW |
| Watchmen's tower | 7 | 70 m | Raiders | 3 watchmen, each 16 damage every 1.2 s, +2 per rank. Halos do not matter | 5 kW |
| Great bow | 8 | 70 m | Serpents | 45 damage a second | 15 kW |
| Balm of Gilead | 7 | 24 m | Wear | Each second mends 12 health on one building, 10 on every harvester and giant in reach | 8 kW |

The table shows the first [tier](tiers.md). Higher tiers see further, strike harder or reach wider. For eyes and great bows the third tier is a [choice](tiers.md#eyes-and-great-bows) of far or fierce. A watchmen's tower gets more watchmen and a bulwark more health. What they cost is in [Buildings](buildings.md). While you place an eye, a bow or a balm, a [ring on the ground](buildings.md#how-far-it-reaches) shows its range. When power runs short, eyes, bows and balms weaken with it. They are [first in line](factory.md#power) for it, so the rest of the factory slows down before they do. On the back of the [Behemoth](behemoth-village.md) eyes and balms need none.

## Supplying them

Lead a stream into an eye, a great bow or a watchmen's tower and it does more. Without one it works as above. [Servants of clay](servants.md) can bring it by hand.

| Building | Takes | While it has some |
|---|---|---|
| Watching eye | Glass | Sees 6 m further, 32 m at the first tier |
| Great bow | Fireforged steel | Strikes 50% harder, and strikes raiders in the open as well as serpents |
| Watchmen's tower | Pots of manna | Its watchmen strike 50% harder, and one who fell stands again after 5 seconds, not 20 |

- Each holds 20 and uses 6 a minute, only while an enemy is within reach. So a line fills up and rests, and one [parting of waters](factory.md) along the wall feeds them all.
- A column over the building shows how much it has: green and full, amber and low, red and empty. It shows once a stream lies beside the building or it holds something.
- Raiders in a [camp](held-ground.md) are left alone, and so are those under a roof.
- Eyes on the back of the [Behemoth](behemoth-village.md) take nothing.

## Watching eyes

Each eye strikes the nearest raider in range once a second. It strikes harder near a [watchman](callings.md). It reaches further than a dart gunner, who shoots from 22 m. Shrouded duelists and champions wear halos, so eyes do less against the [raids](houses-and-raids.md) of later ranks.

## Watchmen

A tower keeps three watchmen, more in a higher [tier](tiers.md). They go for raiders within 70 m of them, but never further than 60 m from their tower, and leave [camps](held-ground.md) alone. A missing one is replaced after 20 seconds.

### Take them along

Look at your tower from close by and press **E**: its watchmen go with you, also into [camps](held-ground.md), until you do it again. One tower for each person, one person for each tower.

- They go for enemies within 20 m of you. Those who sit in a camp and have seen nobody they leave alone until you walk up to them.
- They strike as hard as your best sword.
- A camp counts them as one more person, so more raiders stand there.
- One who falls stands at the tower again after 2 minutes. None is ever lost.
- While you drive, ride or have fallen they wait. Left far behind, they are beside you again.
- Meanwhile your base does without them.

- Each has 120 health and 12 more for every rank.
- They hit as hard as the best [weapon](weapons.md) of the crew: up to twice as hard.
- They fight on without power.
- The bite of a serpent kills them.

## Against each house

Every house [attacks in its own way](raids.md#how-each-house-attacks). A base that holds against all four has eyes on every side and two watchmen's towers.

| House | What helps |
|---|---|
| Hiddekel | Watchmen, whom halos do not stop. Bulwarks within reach of your eyes, for the siege beats them down first |
| Gihon | Eyes where you work at night. If nobody is at home, it is a weak raid on the nearest buildings |
| Pison | You. Eyes and watchmen go for the shields on wheels first, because those are nearer, and the archers shoot meanwhile |
| Euphrates | Eyes near your machines on all sides, not only where the last raid came from |

A leader falls to eyes and watchmen as well as to you, and then the others stop guarding.

## Great bows

Without steel a great bow shoots only [serpents](serpents.md). It shoots a rogue serpent whenever one is in range, and any other while it circles. It spares a serpent that passes by and one that somebody rides.

## Bulwarks

A bulwark costs 8 plates and has 500 health, much more in a higher [tier](tiers.md). Raiders never seek one out, but they do not walk around it either. If it stands between them and their target, they stop and beat it down. Put it where your eyes reach.

## Mending

- **By hand:** look at a damaged building or stand within 6 m of rubble, and press **E** for "Mend everything near". It does all within 14 m. A [smith](callings.md) reaches further, pays less and, in time, mends by standing near. Raising rubble costs half the price of the building, mending costs that half in proportion to the damage. Serpent baskets and ram's horns leave no rubble. The [damage report](raids.md#what-they-broke) lists all that is broken.
- **Balm of Gilead:** free and by itself. It does not raise rubble and does not heal people.

## Lampstands

A lampstand gives light for 6 kW and goes dark below 30% power. Set it to **First** and it keeps burning in a shortage. In thick darkness eyes and bows reach only half as far, and seven burning lampstands within 60 m of home end it. See [Plagues](plagues.md).

## Making it stronger

- Every verse of the Psalm of Shelter (rank 7, see [Research](research.md)) adds 10% to the damage of eyes, great bows and watchmen.
- Raise them to higher [tiers](tiers.md) with the trowel.
- The gift of Dominion adds 15%. See [Forbidden fruit](forbidden-fruit.md).

## Where to put it

- Raids come from any side, so defend all of them. Parties out in the fields never come to your base.
- Eyes, harvester pads, Towers of Babel, watchmen's towers, refineries and serpent baskets draw raiders first. Keep those within reach of your eyes.
- Two eyes less than 26 m apart cover each other.
- Rogue serpents go for harvester pads, manna spires and serpent baskets first. Put great bows near those.
- Rock within 70 m of the middle of the garden keeps even rogue serpents out.

## How much is enough

The game's own test sends raids at a base of 52 buildings with nobody at home. This many are lost on average:

| Rank | Nothing | 2 eyes | 4 eyes | 8 eyes | 12 eyes | 8 eyes and 2 watchmen's towers |
|---|---|---|---|---|---|---|
| 3 | 13 | 0 | 0 | 0 | 0 | |
| 5 | 38 | 11 | 8 | 2 | 0 | |
| 7 | 42 | 13 | 8 | 2 | 1 | 0 |
| 11 | 52 | 21 | 12 | 4 | 2 | 0 |
| 15 | 52 | 33 | 24 | 9 | 5 | 0 |

[All pages](README.md) · [Houses and raids](houses-and-raids.md) · [Combat](combat.md) · [Buildings](buildings.md)
