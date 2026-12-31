# 26. Tiers and the trowel

**Goal.** Whatever is only a better one of the same thing is a tier of it, and is raised where it stands. "Seest thou a man diligent in his business? he shall stand before kings." (Proverbs 22:29)

**Status.** Asked for: tiers for every item, direct upgrades become tiers of the original, a tool to raise them, nothing with a purpose of its own taken away, nothing out of balance. The numbers wait for the sums (piece 0.2).

## Approaches

Every building gets a level that grows with use (no decision in it). Modules put into machines (a second game in the game, and every machine a puzzle). **Three tiers, bought with goods, raised in place** (chosen: it is what streams, blades and harvesters do already, under three different names).

## What is a tier, and what is not

The test: **would anybody who can afford the second ever build the first again?** If not, it is a tier. If there is a reason, both stay.

| Becomes one thing | Tiers |
|---|---|
| Stream, fast stream, rushing stream | Stream I, II, III. 120, 300, 600 items a minute as now, at the prices of now |
| Sword, tempered, flaming | Tiers of weapons, see design 22: five, and they stay five |
| Harvester, stronger, mighty | Harvester I, II, III. Learned once for the whole fleet as now, nobody has to walk from one to the next |
| Manna spire and deep drilling | Spire I and II, for all of them at once as now |
| Refiner's fire and **the first forge** | The forge is the refiner's fire IV, which only Tubal-cain leaves. Not a building of its own any more |

| Stays what it is | Because |
|---|---|
| Shelves, treasure chest, granary | One is for a room and left alone by raiders, one takes streams, one is for the yard |
| Wind flower, sunflower, burning bush, pillar of fire | Night and day, room, fuel |
| Watching eye, great bow, watchmen | Raiders, serpents, and those who walk |
| Behemoth and Leviathan, wheel, chariots | Different work |
| Miner, whelk pump, dew lily, spire | Different things |
| **Goods**: ore, plates, gearsets and all others | None is a better one of another. Each is an ingredient. A second grade of plates would double every line for nothing |

## What each building gains

I is always **exactly what stands today**. Nothing is weaker, dearer or gone.

| | II, from rank 6 | III, from rank 11 |
|---|---|---|
| Miner, whelk pump, dew lily | half as fast again | twice as fast |
| Refiner's fire, craftsmen's hall, refinery | half as fast again | twice as fast |
| Serpent basket | half as fast again, and as much hungrier | |
| Wind flower, great sunflower | half as much again | twice as much |
| Burning bush, pillar of fire | half as much again, for half as much fuel again | twice, for twice |
| Burrow | 600 items a minute, as a stream III | |
| Treasure chest, shelves, granary, harvester pad | half as much again | twice as much |
| Watching eye, great bow | a quarter stronger | half stronger |
| Balm of Gilead | 6 m further | 12 m further |
| Bulwark | twice as hard | four times |
| Water skin (made at the shop) | lasts twice as long as none | three times |

**No tier:** splitter, discerning eye, wellhouse, tracks, stations, bed, floor, walls of a room, lamps, ram's horn, grove, shrine, statue, Tower of Babel, tower of the watchmen, seraph perch, halo, crook, jawbone, bells. They do what they do, and a number more would not be felt or would break something: raids are measured by the towers there are, pilgrims by the shrines.

## What keeps it fair

1. **More of the lower one is always cheaper in goods and power.** Half as fast again costs at least 1.75 times the power, twice as fast 2.5 times. In goods II costs more than a second I, III more than a third and a fourth. What you win is **room, fewer streams, and fewer steps**. So a wide works of I stays right for whoever has land, and a narrow one of III on the back of the Behemoth.
2. Its price is of goods of its rank: steel and gearsets for II, frames, motors and circuits for III. So the works have a use for what they make, all the way up.
3. Two things to learn, *Wrought works* (rank 6) and *Perfect works* (rank 11), at the scriptorium. *Fast* and *rushing streams* stay where they are, ranks 3 and 9.
4. Campaigns with and without tiers are less than a tenth apart, for every crew, land and covenant, none under 30 h. The price of the two lessons is the lever.
5. Raised eyes and bows make no raid larger. `defence.sh` stays true for tier I.
6. Blessings, psalms, pilgrims and smoke count on top as now, and are reckoned at III with all of them on.

## The trowel

"With one of his hands wrought in the work, and with the other hand held a weapon." (Nehemiah 4:17)

- **Shift + X** takes it in hand, X alone dismantles as now. On the pad it is in the wheel of further actions.
- Look at something: its next tier stands over it as a ghost, with what changes and the price. **Click** raises it. **Hold and draw** over many, or hold on a stream for the whole of it up to the next parting. What it will cost altogether stands beside the hand before anybody lets go.
- It raises to the highest tier you know, one step at a click. **Q** chooses a lower one. It can lower, too, and gives back what dismantling would.
- **The building goes on.** Recipe, what is in it, streams, settings and health stay, nothing stops. You pay the difference to what is given back for the old.
- Short of goods it raises as many as there is enough for, nearest first, and says what is wanting.
- Anybody in the crew may, as with building. Not on held ground, nor what a raider is just striking.
- **In the build menu** each thing stands once. Q while the ghost is out chooses the tier, it remembers the last. So a rushing stream is laid at once as today.
- Tablets carry tiers. Laid where one is not known or not affordable, the thing is laid a tier lower.

## How it is seen

- One language for all: II has bands of polished bronze and a small white lamp, III gold at the edges, blossoms and a slow light. Same body, same room, same shape to walk against. From 30 m one can say which is which.
- Pips in the menus, as on weapons, made by one helper in `UI`. No number in a name on screen but where two tiers stand side by side.

## Underneath

- **Each tier is a row of its own** in `Data.BUILDINGS`, as the three streams are now, with `of` (the thing it is a tier of) and `tier`. So Rust, saves, messages and tablets know it as they know anything. `belt1`, `belt2`, `belt3` stay as ids. `Data.of(id)` is asked wherever something asks what a thing *is*: recipes, the guide, covenants, limits, sounds, `mark`. New rows are made from the first by `Data.TIERS`, not written out.
- `Sim.request("raise", [[ids], tier])`. The slot in Rust keeps its store, its streams and its progress.
- Old saves load as they are.

## Tests

Tier I is number for number what stands in 0.5.2. For every row: goods and power for each unit of work rise with the tier. A smelter half through a plate is raised and finishes it, nothing in it is lost, and streams keep what they carry. Two raise the same thing at once: paid once. Raised and lowered a hundred times nobody has gained anything. All that asks for an id is asked with II and III as well, by a loop over all buildings: recipe, tablet, save, covenant, dismantling, guide, plague, rubble. `balance.sh all` with tiers.
