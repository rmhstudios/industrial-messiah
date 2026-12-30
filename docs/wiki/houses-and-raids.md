<!-- from: scripts/sim/sim.gd scripts/sim/factory.gd native/src/foes.rs Data.HOUSES Data.ENEMIES Data.RAID_EVERY Data.RAID_FIRST -->
# Houses and raids

Four houses buy your goods and watch what you build. Keep them content and they stay away. Neglect them and they come with swords, the first time after half an hour.

![Raiders of a house attacking the settlement](../../media/raid.jpg)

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

A gift costs 200 talents at rank 0 and about twice as much with every rank. In a world for a [Group](multiplayer.md#crew-size) it costs double.

## Contracts

From rank 2 a house makes an offer every 5 to 9 minutes. Up to three lie in the market at once, each for 10 minutes. Once you accept, you have 20 minutes to deliver from your stores.

A contract pays 1.6 times the base price, whatever the [market](trade.md) does at the time. Houses ask for goods from their own list that you have already made more than 30 of. If you make none of them, they ask for plates or gearsets.

## When raids come

- The first raid comes after 30 minutes, whatever your rank. If you reach rank 3 without having beaten a raid, the next one is no more than 4 minutes away.
- After that there are 20 to 30 minutes between raids if no house is your friend.
- Good standing slows that clock. It runs on the average of all four houses, and never slower than a quarter of its speed.
- The house that comes is drawn by its grudge. A house at 40 is half as likely as one at 0. A house near 80 hardly ever comes. A house at -40 is half as likely again.
- A stronger raid comes at once when you reach rank 15.

No raid starts on the [seventh day](seventh-day.md), in thick darkness ([plagues](plagues.md)), during the [flood](flood.md) or under the covenant Swords into plowshares.

## How big a raid is

A raid has a size, and each raider uses up a part of it. The table shows how much under "counts as".

| Rank | Solo | Group of four |
|---|---|---|
| 1 | 2 | 4 |
| 3 | 3 | 6 |
| 5 | 6 | 12 |
| 8 | 11 | 21 |
| 12 | 17 | 33 |

- In a Group, every player fewer than four makes a raid about 8 % smaller, and every one more makes it as much bigger.
- Every garden after the first adds 35 % to the size, and to the health and damage of each raider.
- There are never more than 48 raiders.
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
3. They run for their targets. The top of the screen shows how many are left.
4. The raid ends when all of them are down, when the cottage falls, or after 7 minutes.

## What raiders go for

Each raider picks the first of these that applies:

1. The [scapegoat](scapegoat-and-chronicle.md), within 45 m.
2. A person on foot within 26 m, or a watchman within 12 m if he is nearer. Saboteurs only notice you within 6 m.
3. The nearest building. Watching eyes, harvester pads, Towers of Babel, watchmen's towers, refineries and serpent baskets draw them from further away than anything else.

Raiders step over streams and golden track. They beat down bulwarks and the walls of houses that stand in their way, and doors do not let them in. They never touch beds, shelves, the scriptorium, the Ark, the carpenter's shop or the landing flower.

A saboteur does 90 damage to a building with every blow, where a common raider does 20. Each such blow costs him 25 of his own health. Dart gunners do half damage to buildings.

You do not have to kill them all by hand. [Watching eyes and watchmen](defence.md), the bite of a [serpent](serpents.md), a serpent you ride and a [chariot](chariots.md) at speed all harm raiders.

## Winning

You are paid talents for every raider that falls, whoever or whatever killed him, and a larger sum when the last one is down. Both grow steeply with rank. For a raid at rank 5 the final sum is about 3,400 talents for Solo, at rank 10 about 30,000. Raiders leave no goods behind.

## Losing

- **The cottage falls:** they take 8 % of your talents and leave. The cottage stands again with half its health.
- **7 minutes pass:** the raiders vanish and you get no final sum.

Buildings that were destroyed lie there as rubble. Stand within 14 m and use "Mend everything near" (E) to raise them again for half their price. Only the last 80 are kept.

[All pages](README.md) · [Combat](combat.md) · [Defence](defence.md) · [Trade](trade.md)
