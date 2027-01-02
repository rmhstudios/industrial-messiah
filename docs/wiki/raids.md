<!-- from: scripts/sim/parts/raids.gd scripts/client/features/raids.gd scripts/sim/parts/votes.gd scripts/sim/sim.gd scripts/sim/core/raiders.gd scripts/sim/core/repair.gd scripts/sim/factory.gd native/src/foes.rs scripts/sim/parts/damage.gd scripts/client/features/damage.gd Data.ENEMIES Data.RAIDS Data.FIGHT Data.RUINS Data.MEND Data.MEND_REACH Data.BLOW_ARC Data.GUARD_HARM Data.GUARD_PACE Data.GUARD_PAUSE Data.GUARD_POST Data.GUARD_RANK_HARM Data.GUARD_REACH Data.GUARD_SIGHT Data.GUARD_TURN Data.HEAVY_HELD Data.RAIDER_RANK_HARM Data.RAIDER_SIGHT Data.RAIDER_STRETCH Data.SAPPER_SELF Data.SAPPER_SIGHT Data.SHOT_AIM Data.SHOT_FROM Data.SHOT_WALLS -->
# Raids

How a raid on your base goes, how large it is and how it ends. What brings one is in [Houses](houses-and-raids.md).

## How big a raid is

A raid has a size, and each raider uses up a part of it. The table shows how much under "counts as".

| Rank | Alone | Four together |
|---|---|---|
| 3 | 3 | 6 |
| 5 | 6 | 12 |
| 8 | 11 | 21 |
| 12 | 17 | 33 |

- In a world that has grown, raids are made for four players. Each player fewer makes them about 8% smaller, each player more about 8% bigger.
- Every garden after the first adds 35% to the size, and to the health and damage of each raider.
- There are never more than 40 fighters awake at once, friends and shields on wheels included.
- Each camp of a house that you [hold](held-ground.md) makes its raids a fifth smaller, each of its [manna works](held-ground.md#manna-works) that lies broken 15%. Never below a fifth of the size.
- Champions and leaders come from rank 5. Nobody carries a halo until you have beaten one raid.

<!-- data:enemies -->

| Enemy | Health | Damage | Reach, m | Run, m/s | Halo | Counts as |
|---|--:|--:|--:|--:|---|--:|
| **Raider** | 60 | 11 | 2.4 | 4.6 |  | 1 |
| **Shrouded duelist** | 85 | 16 | 2.6 | 4.2 | yes | 2 |
| **Dart gunner** | 45 | 8 | 22 | 4 |  | 1.6 |
| **Saboteur** | 50 | 20 | 2.6 | 6 |  | 1.8 |
| **Champion of wrath** | 420 | 30 | 3.2 | 3.6 | yes | 6 |
| **Breaker of gates** | 540 | 24 | 3.2 | 3.6 | yes | 8 |
| **Thief in the night** | 440 | 22 | 2.8 | 4.6 | yes | 8 |
| **Master of the bow** | 480 | 12 | 22 | 4 |  | 6 |
| **Layer of snares** | 480 | 24 | 2.8 | 5.4 |  | 6 |
| **Shield on wheels** | 140 | 0 | 0 | 4 |  | 1 |

<!-- /data -->

Health grows by 7% and damage by 4.5% with every rank. How to fight each of them is in [Combat](combat.md).

Use the time after the horn to [pray](prayer-and-sword.md).

## How each house attacks

Your first raid is a plain one, no matter which house sends it. From the second on, every house fights in its own way.

| House | How it comes | What to do first |
|---|---|---|
| **Hiddekel** | A siege. Halos walk ahead side by side, slowly, and beat down bulwarks and watching eyes first | Fight before your wall, not behind it. Heavy blows and watchmen get through halos |
| **Gihon** | An ambush at night, without a horn. It hunts people, not buildings | Stand together, back to a wall, and hold out until dawn |
| **Pison** | It asks for a toll. Unpaid, archers come behind shields on wheels | Pay, or run round the shields and strike the archers |
| **Euphrates** | Three or four groups from different sides at once, at your machines | Leave the nearest group to your eyes and go where there are none |

### Hiddekel: the siege

You have time: they walk slower than any others. Meet the front from the side or from behind, so that few of them can strike at you. Bulwarks hold them up where your eyes reach.

### Gihon: the ambush

- They set out only in the dark. By day they wait for the night, but no longer than 20 minutes.
- Nothing on the screen tells of them. Somebody who carries a hare hears it: you are told 60 seconds before they come.
- 12 seconds before they come, lamps near you burn low. Draw your blade.
- They are a quarter fewer than in other raids, and rise 38 m from you. If you are several in different places, they rise around up to three of you.
- When the day breaks they flee. You get no final sum for those who got away.
- If nobody is on foot within 120 m of home, a weaker band comes for the nearest buildings.

### Pison: the toll

The house asks everybody for talents: 50% more than a gift to a house costs. You have 60 seconds.

- The first of you who pays settles it for all, and they go home. The house likes you neither more nor less for it.
- "Let them come", or no answer, sends the archers 45 seconds later.
- Without enough talents you cannot choose "Pay". Sell something in the meantime.

![The leader of Pison with a banner on his back beside shields on wheels, a friend with a green pennon before them](img/raid_shields.jpg)

One shield rolls ahead of every four archers, four shields at most. It takes the shots of your watching eyes until it breaks at 140 health and more with every rank. It harms nobody, and you do not have to break it to win.

### Euphrates: the sabotage

They pass you by on the way to your machines. A saboteur needs more than a second for a blow, so strike him in it. Eyes spread out over the whole base help more than many in one place.

## Their leader

From rank 5 a leader comes with every raid after the first. You know him by the banner on his back, in the colour of his house.

**Strike him first.** When he falls, none of the others guard or step aside any more, those of a second band neither.

| House | Leader | Beware |
|---|---|---|
| Hiddekel | Breaker of gates | Heavy blows, and a halo |
| Gihon | Thief in the night | Quick blows, and a halo |
| Pison | Master of the bow | Shoots from 22 m |
| Euphrates | Layer of snares | 80 damage to a building with every blow |

## Friends who help

If another house is your ally, 2 to 4 of its fighters come 20 seconds after the raiders, from the other side. They wear a pennon in the colour of their house, fight without your help and go home when it is over. How to make a friend is in [Houses](houses-and-raids.md).

## How a raid runs

1. A horn sounds. The top of the screen names the house and counts down 45 seconds. Gihon sends no horn, and Pison asks for its toll before.
2. The raiders appear about 215 m from the landing, on one side, Euphrates on several. The side is different each time.
3. The top of the screen shows how many are left, and red arcs round its middle point to them.
4. After 40 seconds, or once the first are down, a second band follows if two or more of you stand within 120 m of home. It is a third as strong as the first for every player beyond one.
5. The raid ends when all of them are down, when the cottage falls, at dawn after an ambush, or after 7 minutes.

The great raid at rank 15 is always announced and cannot be bought off.

## What raiders go for

Raiders of a plain raid, and those who run ahead of Pison's archers, pick the first of these that applies:

1. The [scapegoat](scapegoat-and-chronicle.md), within 45 m.
2. A person on foot within 26 m, or a watchman within 12 m if he is nearer. Archers pay watchmen no heed. Saboteurs only notice you within 6 m.
3. The nearest building. Watching eyes, harvester pads, Towers of Babel, watchmen's towers, refineries and serpent baskets draw them from further away than anything else.

Nobody who [swims](movement.md#swimming) or is over water deeper than 1.7 m counts for them: they turn to the next on this list, and come back to you once you are out. They cross deep water on its bed, and strike and shoot nobody from there.

Raiders step over streams and golden track. They beat down bulwarks and the walls of houses that stand in their way, and doors do not let them in. They never touch beds, shelves, the scriptorium, the Ark, the carpenter's shop, the [tables of stone](commandments.md) or the landing flower.

A saboteur does 90 damage to a building with every blow, where a common raider does 11. Each such blow costs him 25 of his own health. Dart gunners do half their damage to buildings, 4 with each dart. All of it grows with rank as above.

You do not have to kill them all by hand. [Watching eyes and watchmen](defence.md), the bite of a [serpent](serpents.md), a serpent you ride and a [chariot](chariots.md) at speed all harm raiders.

## Winning

You are paid talents for every raider that falls, no matter what killed him, and a larger sum when the last one is down. Both grow steeply with rank. For a raid at rank 5 the final sum is about 3,400 talents in a world of one, at rank 10 about 30,000. A raid less than an hour after the last leaves less: half of it after 30 minutes. Raiders of a party or a second band are worth a fifth of others. Raiders leave no goods behind.

## Losing

- **The cottage falls:** they take 8% of your talents and leave. The cottage stands again with half its health.
- **7 minutes pass, or the day breaks after an ambush:** the raiders are gone and you get no final sum.

## What they broke

Buildings that were destroyed lie there as rubble. Stand within 6 m of some and press **E**, "Mend everything near". It raises all rubble within 14 m again for half its price. Serpent baskets and ram's horns leave no rubble. The rest stays until you raise it or something else is built there, up to 4000 pieces.

After a raid that broke something, a card at the right names what is gone and what raising it costs. It stays 12 seconds. **8** opens the damage report at any time.

The map marks all rubble with a red cross, with a number where many lie together. While something is broken, a button *Damage* at the top of the map says how many pieces and opens the same report. It lists:

- everything broken or damaged, grouped by kind, the dearest first,
- what raising or mending it costs, in red where the stores have too little, and on top what all of it costs,
- how far the nearest one is. *Show* sets a mark to walk to, which goes once you are there or it stands again.

![The damage report: rubble and damaged buildings in rows, each with its cost, its distance and a button Show](img/damage.jpg)

[All pages](README.md) · [Houses and raids](houses-and-raids.md) · [Combat](combat.md) · [Defence](defence.md)
