<!-- from: scripts/sim/sim.gd scripts/sim/factory.gd native/src/foes.rs Data.HOUSES Data.ENEMIES Data.WRATH scripts/sim/parts/wrath.gd scripts/client/features/wrath.gd -->
# Houses and raids

Four houses buy your goods, and the fields are theirs. What you do there angers them. They send a party after your harvester, and when one of them has had enough, a raid on your base.

![Raiders round a pilgrim on open grass, one of them with a halo](../../media/raid.jpg)

## The four houses

<!-- data:houses -->

| House | Wants | Sends most |
|---|---|---|
| **House of Hiddekel** | refined manna, pot of manna, fireforged steel | raider 67 %, champion of wrath 22 %, dart gunner 11 % |
| **House of Gihon** | glass, circuit, logic core | shrouded duelist 50 %, raider 38 %, saboteur 13 % |
| **House of Pison** | pot of manna, manna essence, living water | dart gunner 63 %, raider 38 % |
| **House of Euphrates** | water, serpent gall, motor | saboteur 56 %, raider 33 %, shrouded duelist 11 % |

<!-- /data -->

Your standing with each house starts at 0 and runs from -40 to 100. You see it in the market (P) under Contracts.

| What you do | Standing |
|---|---|
| Deliver a contract | +10 |
| Send a gift | +15 |
| Accept a contract and miss its time | -8 |
| Ignore an offer | no change |

A gift costs 200 talents at rank 0 and about twice as much with every rank. In a [world that has grown](multiplayer.md#a-world-grows-with-its-crew) it costs double.

## Contracts

From rank 2 a house makes an offer every 5 to 9 minutes. Up to three lie in the market at once, each for 10 minutes. Once you accept, you have 20 minutes to deliver from your stores, in as many parts as you like.

A contract pays 1.6 times the base price, whatever the [market](trade.md) does at the time. Houses ask for goods from their own list that you have already made more than 30 of. If you make none of them, they ask for plates or gearsets.

## What angers them

Every field belongs to a house, and what you do there angers it. Nobody comes without a reason, except for the raids at ranks 3 and 15.

| House | Its fields |
|---|---|
| Hiddekel | First Meadow, Vale of Siddim |
| Gihon | Valley of Achor, Valley of Dry Bones |
| Pison | Singing Hills, Field of Blood |
| Euphrates | Sea of Glass, Land of Nod |

The map (M) rings each field in the colour of its house. The market (P) shows under *Contracts* how angry each house is. At *Wrath 100 %* it raids.

| What you do | Wrath, with one of you there | Whom it angers |
|---|--:|---|
| Buy a [charter](manna-and-ranks.md#fields) | 23 % | the house of that field |
| Set a [giant](giants-and-flight.md) digging | 19 % | the house of the field |
| Dig a load with a [harvester](harvesters.md) you drive | 12 % | the house of the field |
| Miss the time of a contract you accepted | 12 % | the house that made the offer |
| Tie a lost harvester to yours, the first time | 12 % | the house of the nearest field |
| Deliver a contract | 8 % | the rival: Hiddekel and Pison, Gihon and Euphrates |
| Loads that the autopilot brings home | under 1 % a minute, all together | the house of the field |
| Send a gift | 19 % less | |

- A house at a standing of 40 or more is angered only half as easily. One you have offended is angered more easily, at -40 by half.
- For every further player who is there, a house bears 35 % more before it raids.
- Sifting by hand, building and trading anger nobody.
- Wrath does not fade by itself. A raid takes that of the house that comes back to nothing.

## Parties

A party comes out to where you angered a house, at any rank. It wants your harvester and its load, not your base.

1. A line tells you which house, and what it saw. The party appears 20 to 40 seconds later, 120 m away, and marches on you. The map and the radar show a banner in its colour. Those who come for a lost harvester lie in wait beside your way home, and nothing shows them.
2. If they reach the harvester, they lay it in chains. It neither drives nor digs, but nobody damages it, and it calls no serpent.
3. Fell them all within 3 minutes and it is free with its load. The chains also fall off if a [seraph or cherub](giants-and-flight.md) lifts it out, or if a serpent comes for it. Otherwise they take the load and go.

- They run at 3.6 to 6 m/s, a harvester drives at 9.5: leave in time and they do not catch you. They give up after 4 minutes, or after 30 seconds in which they find no harvester. Autopilots run for the rock by themselves.
- For a new charter they come once one of you is within 150 m of the middle of that field.
- No party follows you onto the rock at home.
- A party is about a third as strong as a raid for one person, never counts less than 2, and is half as strong again for each further person near. The very first one is two common raiders.
- At least 5 minutes lie between two parties. About 12 % of new wrath, one load you drove yourself, is enough for the next. With a house that is your friend it takes two.

## When raids come

- The first horn sounds 4 minutes after you reach rank 3, whatever you have done. Below rank 3 there is no raid.
- After that a house raids when its wrath is full. The horn sounds about a minute later, but not while a party is still out in the fields. At least 30 minutes lie between two raids.
- A raid more than twice as large comes when you reach rank 15, from any of the houses.

Neither raids nor parties come on the [seventh day](seventh-day.md), in thick darkness ([plagues](plagues.md)), during the [flood](flood.md) or under the covenant Swords into plowshares.

## How big a raid is

A raid has a size, and each raider uses up a part of it. The table shows how much under "counts as".

| Rank | Alone | Four together |
|---|---|---|
| 3 | 3 | 6 |
| 5 | 6 | 12 |
| 8 | 11 | 21 |
| 12 | 17 | 33 |

- In a world that has grown, every player fewer than four makes a raid about 8 % smaller, and every one more makes it as much bigger.
- Every garden after the first adds 35 % to the size, and to the health and damage of each raider.
- There are never more than 40 raiders at once.
- Champions come from rank 5. Nobody carries a halo until you have beaten one raid.

<!-- data:enemies -->

| Enemy | Health | Damage | Reach, m | Run, m/s | Halo | Counts as |
|---|--:|--:|--:|--:|---|--:|
| **Raider** | 60 | 11 | 2.4 | 4.6 |  | 1 |
| **Shrouded duelist** | 85 | 16 | 2.6 | 4.2 | yes | 2 |
| **Dart gunner** | 45 | 8 | 22 | 4 |  | 1.6 |
| **Saboteur** | 50 | 20 | 2.6 | 6 |  | 1.8 |
| **Champion of wrath** | 420 | 30 | 3.2 | 3.6 | yes | 6 |

<!-- /data -->

Health grows by 7 % and damage by 4.5 % with every rank. How to fight each of them is in [Combat](combat.md).

## How a raid runs

1. A horn sounds. The top of the screen names the house and counts down 45 seconds.
2. All raiders appear together about 215 m from the landing, on one side. The side is different each time.
3. They run for their targets. The top of the screen shows how many are left, and red arcs round its middle point to them.
4. After 40 seconds, or once the first are down, a second band follows if two or more of you stand within 120 m of home. It is a third as strong as the first for every player beyond one.
5. The raid ends when all of them are down, when the cottage falls, or after 7 minutes.

## What raiders go for

Each raider picks the first of these that applies:

1. The [scapegoat](scapegoat-and-chronicle.md), within 45 m.
2. A person on foot within 26 m, or a watchman within 12 m if he is nearer. Saboteurs only notice you within 6 m.
3. The nearest building. Watching eyes, harvester pads, Towers of Babel, watchmen's towers, refineries and serpent baskets draw them from further away than anything else.

Nobody who [swims](movement.md#swimming) or is over water deeper than 1.7 m counts for them: they turn to the next on this list, and come back to you once you are out. They cross deep water on its bed, and strike and shoot nobody from there.

Raiders step over streams and golden track. They beat down bulwarks and the walls of houses that stand in their way, and doors do not let them in. They never touch beds, shelves, the scriptorium, the Ark, the carpenter's shop, the [tables of stone](commandments.md) or the landing flower.

A saboteur does 90 damage to a building with every blow, where a common raider does 11. Each such blow costs him 25 of his own health. Dart gunners do half their damage to buildings, 4 with each dart. All of it grows with rank as above.

You do not have to kill them all by hand. [Watching eyes and watchmen](defence.md), the bite of a [serpent](serpents.md), a serpent you ride and a [chariot](chariots.md) at speed all harm raiders.

## Winning

You are paid talents for every raider that falls, whoever or whatever killed him, and a larger sum when the last one is down. Both grow steeply with rank. For a raid at rank 5 the final sum is about 3,400 talents in a world of one, at rank 10 about 30,000. A raid less than an hour after the last leaves less: half of it after 30 minutes. Raiders of a party or a second band are worth a fifth of others. Raiders leave no goods behind.

## Losing

- **The cottage falls:** they take 8 % of your talents and leave. The cottage stands again with half its health.
- **7 minutes pass:** the raiders vanish and you get no final sum.

Buildings that were destroyed lie there as rubble. Stand within 6 m of some and press **E**, "Mend everything near". It raises all rubble within 14 m again for half its price. Only the last 80 are kept. Serpent baskets and ram's horns leave no rubble.

[All pages](README.md) · [Combat](combat.md) · [Defence](defence.md) · [Trade](trade.md)
