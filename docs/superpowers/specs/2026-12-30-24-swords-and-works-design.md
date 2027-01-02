# 24. Swords and works

**Goal.** This is a game about building works. Fighting is what exploring is in other factory games: you go out, take a place, and come home with something that changes how you build. And what you build decides how you fight. "They which builded on the wall ... every one with one of his hands wrought in the work, and with the other hand held a weapon." (Nehemiah 4:17)

**Status.** Agreed. Numbers are a beginning, `tests/balance.sh` has the last word.

## Rules it stands on

- **No levels, no points, no classes of people.** All strength comes from what the works make. Whoever has the better lines has the better sword.
- ~~**Nothing needed is behind a fight.**~~ Revoked by the maintainer. Every product can still be made as today, and what a fight brings to the works is another way to make it. But ranks 10, 12 and 14 ask for one, two and three captains beaten, and rank 16 for the crooked serpent tamed, besides manna and the offering. Each captain and the serpent also strengthen the works for good. Where a garden cannot give a fight, no rank asks for it.
- **Another way is not a better way.** It takes something else, so it is right for one garden and wrong for the next.
- What enemies leave is never made by machines, and what machines make is never left by enemies.
- Whoever stays at home is left alone (see `21`, wrath).

## 1. What fights give the works

**The ground and its ore**, as in `21`. And **writings**: a second recipe for something that is made already. Today each product has exactly one.

| Writing | Found | Where it is made | Takes | Gives | Today for the same |
|---|---|---|---|---|---|
| Cast gearsets | Stronghold by field 1 | Refiner's fire, 5 s | 1 steel | 2 gearsets | 4 plates in the hall |
| Iron wire | Field 2 | Refiner's fire, 3 s | 2 iron ore | 1 wire | 1 copper ore, 2 s |
| Steel from the ore | Field 3 | Refiner's fire, 6 s | 5 iron ore, 1 fuel | 2 steel | 8 iron ore, 2 residue, four times the fires |
| Motors with a mind | Og's keep | Craftsmen's hall, 5 s | 1 circuit, 1 steel, 1 gearset | 1 motor | 2 gearsets, 4 wire, 1 steel |
| Veiled circuits | Agag's | Craftsmen's hall, 5 s | 2 glass, 1 plate | 1 circuit | 3 wire, 1 glass |
| Feed of the hunt | Nimrod's | Refinery, 3 s | 1 pot of manna | 12 feed | 24 residue, 24 water |
| Forged frames | Tubal-cain's | Refiner's fire, 12 s | 6 steel, 2 fuel | 1 heavy frame | 4 steel, 3 gearsets |
| Cores of fire | Tubal-cain's | Craftsmen's hall, 10 s | 3 circuits, 1 essence | 1 logic core | 5 circuits, 3 refined, 1 motor |

A writing belongs to the crew, like research, and is in the machine's window beside the usual recipe from then on. A machine that ran goes on as it was.

**Each captain also leaves one thing for the works**, for good:

| Captain | For the works |
|---|---|
| Og | Stores hold a fifth more |
| Agag | Streams run a tenth faster |
| Nimrod | A perch bears 5 harvesters, not 3 |
| Tubal-cain | **The first forge**: the refiner's fire has a fourth tier, see `26` |

## 2. What the works give fights

- **Weapons are made of products**: plates and gearsets, steel, circuits, motors, tier by tier (`22`). Only imbuements ask for spoils.
- **Defence can be supplied.** Lead a stream in and it does more. Without one it is what it is today, so no base becomes weaker.

| | Takes | While it has some |
|---|---|---|
| Watching eye | glass | Sees 32 m, not 26 |
| Great bow | steel | Strikes half as hard again, and raiders in the open as well |
| Watchmen's tower | pots of manna | Its three strike half as hard again, and one who fell stands again after 5 s, not 20 |

Each holds 20 and uses 6 a minute, **only while an enemy is within reach**. So it is a line that fills and rests, and one splitter along the wall feeds them all. A small mark on the building shows full, low and empty.

- **Whoever builds well need not draw a sword.** From rank 8 on a field with eyes, a bow and a line that feeds them holds against its parties, and the base against its raids. The way to a keep stays a matter for people.

## 3. Peaceful gardens

Under *Swords into plowshares* writings are learned at the scriptorium, at the rank of the field that would have held them, for a research price. The gifts of the captains likewise. So a peaceful garden has all of the works.

## What changes underneath

- `Data.RECIPES` gets the eight at its end (saves know a recipe by its name, Rust by its place). A row has `of`, the product it is another way for, and `writ = true`. What has been found is kept in `techs` under the recipe's own name, so `Data.knows`, the save and the messages are as they are. The scriptorium does not list them, but under the covenant.
- Everything that takes the name of a recipe for the name of its product has to ask `output` instead: guide, statistics, `balance_sim.gd`, icons.
- Eyes, bows and towers take an item as a `Burner` does (`native/src/factory.rs`), burning only while told so. Eyes on the Behemoth have no streams and stay as they are.
- `balance.sh` plays once with none and once with all writings from their rank on. Both within 30 to 75 h, and less than a tenth apart. Fighting stays near 13 % of the time.

## Tests

Each writing makes what it says and is refused before it is found. No writing is better in everything: for each there is a price of ore, power and ground at which the old one wins, counted in a test. A supplied eye uses nothing while nobody is there. An empty one does what it does today. The covenant offers all of them. Patterns carved into tablets with a writing are laid with the usual recipe where it is not known.
