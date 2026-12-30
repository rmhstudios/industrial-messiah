<!-- from: scripts/sim/parts/raids.gd scripts/client/features/raids.gd scripts/sim/sim.gd scripts/sim/factory.gd native/src/foes.rs Data.ENEMIES Data.RAIDS Data.FIGHT -->
# Raids

How a raid on your base goes, how large it is and how it ends. What brings one is in [Houses](houses-and-raids.md).

## How big a raid is

A raid has a size, and each raider uses up a part of it. The table shows how much under "counts as".

| Rank | Solo | Group of four |
|---|---|---|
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
4. After 40 seconds, or once the first are down, a second band follows if two or more of you stand within 120 m of home. It is a third as strong as the first for every player beyond one.
5. The raid ends when all of them are down, when the cottage falls, or after 7 minutes.

## What raiders go for

Each raider picks the first of these that applies:

1. The [scapegoat](scapegoat-and-chronicle.md), within 45 m.
2. A person on foot within 26 m, or a watchman within 12 m if he is nearer. Saboteurs only notice you within 6 m.
3. The nearest building. Watching eyes, harvester pads, Towers of Babel, watchmen's towers, refineries and serpent baskets draw them from further away than anything else.

Raiders step over streams and golden track. They beat down bulwarks and the walls of houses that stand in their way, and doors do not let them in. They never touch beds, shelves, the scriptorium, the Ark, the carpenter's shop or the landing flower.

A saboteur does 90 damage to a building with every blow, where a common raider does 20. Each such blow costs him 25 of his own health. Dart gunners do half damage to buildings.

You do not have to kill them all by hand. [Watching eyes and watchmen](defence.md), the bite of a [serpent](serpents.md), a serpent you ride and a [chariot](chariots.md) at speed all harm raiders.

## Winning

You are paid talents for every raider that falls, whoever or whatever killed him, and a larger sum when the last one is down. Both grow steeply with rank. For a raid at rank 5 the final sum is about 3,400 talents for Solo, at rank 10 about 30,000. A raid less than an hour after the last leaves less: half of it after 30 minutes. Raiders of a party or a second band are worth a fifth of others. Raiders leave no goods behind.

## Losing

- **The cottage falls:** they take 8 % of your talents and leave. The cottage stands again with half its health.
- **7 minutes pass:** the raiders vanish and you get no final sum.

Buildings that were destroyed lie there as rubble. Stand within 14 m and use "Mend everything near" (E) to raise them again for half their price. Only the last 80 are kept.

[All pages](README.md) · [Houses and raids](houses-and-raids.md) · [Combat](combat.md) · [Defence](defence.md)
