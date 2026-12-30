# 31. Tiers for every item

**Goal.** The garden is an incremental game, like Satisfactory: whatever you make can be made better, step after step, from the first miner to the last rank. "Seest thou a man diligent in his business? he shall stand before kings." (Proverbs 22:29)

**Status.** Asked for on 30 December: tiers for every item, each with the system that fits its gameplay and balance. Takes the place of design 26.

## Decided

- Direct upgrades are tiers of one thing. Goods (ore, plates and all others) have none: each is an ingredient. Whatever does work of its own stays: nothing useful goes away.
- Tier I is what stands today, number for number.
- **Not one ladder for all.** Each kind of thing is short of something else, so each grows in its own way.

## The systems

| System | What is short | What grows | Steps | How it opens |
|---|---|---|---|---|
| **Deeper**: miner, whelk pump, dew lily | Veins are few | Twice as much out of the same ground, each step | III | *Deeper veins* (rank 5), *Deepest veins* (9) |
| **Quicker**: refiner's fire, craftsmen's hall, refinery, serpent basket | Room and streams | 1.5, 2 and 3 times as fast, for much more power | IV, basket III | *Wrought* (6), *Skilful* (10), *Perfect works* (13) |
| **Larger**: chest, shelves, granary, harvester pad | Stores | Twice as much, each step | III, granary IV | With the material of the age: steel, heavy frames, logic cores. Nothing to learn |
| **Fuller**: wind flower, great sunflower | Land that catches wind and sun | More kW from the same tiles | III | *Grafted boughs* (7), *Boughs over the wall* (11) |
| **Not consumed**: burning bush, pillar of fire | Fuel | More kW from the same fuel | III | *Not consumed* (9), *Light of the camp* (13) |
| **Harder**: bulwark | Time under a raid | Plate, then steel, then heavy frame | III | With its material |
| **Sharper**: watching eye, great bow | The right answer to who comes | II is better in all. III is **a choice** between far and fierce, and can be changed | III | *Set a watch* (8), *Watch in the night* (11) |
| **Wider**: balm, watchmen's tower, seraph perch | Things in need of help | Reach, guards, harvesters lifted at once | III, perch II | The same two, the perch with logic cores |
| **Swifter**: streams, burrow, chariot stop | Goods waiting | Items a minute | Streams III, the others II | *Fast* and *Rushing streams*, as now |
| **For the whole fleet**: harvesters, manna spires | Manna | One lesson, and all of them have it | III, spires II | As now |
| **Worn**: water skin | Time in the sun | 1.5, 2 and 3 times as long | III | Made at the carpenter's shop, one after the other |
| **Made**: weapons | | Five tiers and imbuements | | Design 22, built apart from this |

**No tier:** parting, discerning eye, wellhouse, Tower of Babel, tracks and lamps (a stream III is their limit, or the market is), stations, home, pieces of rooms, bed, trade mast, lampstand, ram's horn, olive grove, shrine, catapult, Colossus.

## What keeps it fair

1. **More of the lower one is always the cheaper way**, in goods and in power (fires are the exception for fuel, that is their point). What a tier saves is what is short: ground, room, streams, fuel, steps. A wide works of I stays right.
2. The price is of goods of its age, so the works always have a use for what they make.
3. The eleven lessons cost talents and goods. They are the lever that keeps every campaign over 30 hours. `tests/balance.sh` plays with tiers, with a bot that raises what it can.
4. Fires fed by fuel do not eat more, so a tier there is worth its high price. Stores have many cheap steps, so something is always within reach.
5. Raising makes no raid larger.

## The trowel

- **Shift + X** takes it in hand. Look at a building: what the next tier does and costs stands there. Click raises it, holding and drawing raises all that is drawn over, and the price of all is shown before letting go. **Q** chooses another tier, also a lower one, which gives back what taking it down would.
- What stands goes on working: goods, recipe, streams, settings and wear stay.
- Short of goods it raises as many as there is enough for, the nearest first.
- **In the build menu** each thing stands once, and Q while the ghost is out builds a higher tier at once.
- Tablets carry tiers. What is not known or cannot be paid is laid a tier lower.

## How it is seen

Same body, same room. II has bands of bronze and a white lamp, III gold and blossoms, IV gold with a slow light. Pips in all menus, made by one helper in `UI`.

## Underneath

- `scripts/tiers.gd`: all numbers and what follows from them. A tier belongs to one building (`Factory.B.tier`), its `type` stays, and `b.def` is `Tiers.row(type, tier)`. Whoever asks for a type never has to know of tiers, whoever wants a number asks `b.def`.
- A new tier of anything is one more row in `Tiers.OF`. A step says `from` where it is a choice.
- `Factory.refit` changes it in place, `NativeFactory.refit` the numbers in Rust.
- Part `trowel`: `raise [ids, tier]`, message `raised [[[id, tier], ...], who, which request]`. It saves the tiers as well, so the rows of buildings in a save are as before and `Sim.FORMAT` stays.
