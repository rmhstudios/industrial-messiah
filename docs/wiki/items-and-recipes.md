<!-- from: scripts/reckon.gd scripts/client/features/recipes.gd scripts/sim/sim.gd Data.ITEMS Data.RECIPES Data.BUYABLE Data.BUY_MARKUP Data.PACK Data.HAND_RATE Data.HAND_ORE Data.HERD Data.HELPS -->
# Items and recipes

Every good, what it sells for and what it is made of. How to join machines into a line is on [Factory](factory.md), second recipes on [Writings](writings.md). Rest the mouse on the picture of a good in any window to read its name.

## The book of recipes

Press F2, or open *Journal, Recipes* in the menu. With the mouse on the picture of a good, in any window, F2 opens the book at that good.

![The book of recipes: goods on the left, and what ten motors a minute take on the right](img/recipes.jpg)

Choose a good on the left. On the right you see how it is made, what it goes into and which buildings cost it. Click any other good there to go on to it.

**The reckoner** tells what an amount a minute takes. Type the amount and read:

- how many machines each step needs. The pale number behind is the exact one, where a machine is not busy all the time,
- how much ore, sand, water and raw manna, and the miners, pumps and lilies for it,
- the power with all of them at work. Manna spires are not in it, since harvesters can bring the manna,
- what is left over, such as residue. Give it somewhere to go, or the refinery stops.

It counts with full power, the [Psalm of Labour](research.md#psalms), the seventh day's blessing, and what a covenant or the fruit does to machines. It takes every machine as you first build it, so with [raised](tiers.md) ones you need fewer. It goes by the usual recipe, not by [writings](writings.md). [Pilgrims](pilgrims.md) and the [land](land.md) a machine stands on can lower the numbers.

## Items

- **Price**: talents for one while nobody has sold any lately.
- **Depth**: how many you can sell before the price is down to about 37 %. It is deeper for larger crews and with some gifts and psalms, see [Trade](trade.md#prices).
- **Market sells at**: what one costs when you buy it, four times its price. The market sells only these four goods, so that nobody gets stuck.

Refined manna, pots of manna, manna essence and living water are what the market is for. Machine parts have shallow markets: make them to build with.

### Goods that raise

Brass fittings, gold fittings and cunning work are made one out of the other in the craftsmen's hall. They pay for [tiers](tiers.md), for the [offering](manna-and-ranks.md#the-offering) a rank asks for, and cunning work for the [Psalm of Skill](research.md#psalms). The market does not sell them.

### Other uses

Some goods have a use that the table does not show:

| | |
|---|---|
| Manna fuel | Burns in burning bushes, 12 a minute, 18 in [winter](seasons.md) |
| Pots of manna | Burn in pillars of fire, 6 a minute |
| Raw manna | Tames [beasts](beasts.md) |

<!-- data:items -->

| Item | Price | Depth | Market sells at | Made in | Goes into |
|---|--:|--:|--:|---|---|
| Raw manna | 2 | 1,500 |  |  | refined manna, manna flour |
| Iron ore | 0.5 | 300 |  |  | iron plate, copper wire, fireforged steel |
| Copper ore | 0.5 | 300 |  |  | copper wire, brass fittings |
| White sand | 0.2 | 300 |  |  | glass |
| Water | 0.8 | 300 |  |  | manna fuel, serpent feed, serpent scale, wheat, grapes, milk, bread |
| Iron plate | 2.5 | 160 | 10 | Refiner's fire | fireforged steel, gearset, pot of manna, circuit |
| Copper wire | 1.8 | 160 | 7.2 | Refiner's fire | circuit, motor, brass fittings |
| Glass | 2 | 160 | 8 | Refiner's fire | manna essence, circuit |
| Refined manna | 11 | 1,400 |  | Refinery | manna essence, pot of manna, logic core |
| Manna residue | 0.3 | 300 |  | Refinery | fireforged steel, manna fuel, serpent feed |
| Manna fuel | 3 | 200 |  | Refinery | fireforged steel, heavy frame, brass fittings |
| Gearset | 8 | 140 | 32 | Craftsmen's hall, Refiner's fire | motor, heavy frame |
| Circuit | 14 | 140 |  | Craftsmen's hall | logic core, motor |
| Fireforged steel | 11 | 140 |  | Refiner's fire | motor, heavy frame, brass fittings, gearset |
| Pot of manna | 30 | 1,100 |  | Craftsmen's hall | serpent feed |
| Serpent feed | 4 | 200 |  | Refinery | serpent gall, serpent scale |
| Motor | 46 | 80 |  | Craftsmen's hall | logic core, gold fittings |
| Heavy frame | 88 | 70 |  | Craftsmen's hall, Refiner's fire |  |
| Serpent gall | 40 | 160 |  | Serpent basket | manna essence |
| Serpent scale | 150 | 60 |  | Serpent basket | living water |
| Logic core | 190 | 90 |  | Craftsmen's hall | living water, cunning work |
| Manna essence | 135 | 700 |  | Refinery | living water, cunning work, logic core |
| Living water | 950 | 260 |  | Refinery |  |
| Brass fittings | 19 | 100 |  | Craftsmen's hall, Refiner's fire | gold fittings |
| Gold fittings | 110 | 60 |  | Craftsmen's hall | cunning work |
| Cunning work | 570 | 50 |  | Craftsmen's hall |  |
| Broken blade | 1 | 100 |  |  |  |
| Shroud | 2 | 100 |  |  |  |
| Black quill | 2 | 100 |  |  |  |
| Live ember | 3 | 100 |  |  |  |
| Seal of wrath | 10 | 50 |  |  |  |
| Serpent's tooth | 10 | 30 |  |  |  |
| Wheat | 0.8 | 300 |  | Wheat field | milk, bread |
| Grapes | 1.2 | 300 |  | Vineyard | wine |
| Honey | 7 | 150 |  | Beehives | honey cake, honey wafer |
| Milk | 5 | 150 |  | Sheepfold | honey cake |
| Bread | 5 | 180 |  | House of bread | honey cake |
| Wine | 12 | 180 |  | House of bread |  |
| Honey cake | 32 | 180 |  | House of bread |  |
| Manna flour | 2.6 | 200 |  | Manna mill | manna bread, honey wafer, oil cake |
| Olive oil | 1.8 | 120 |  | Olive grove | oil cake |
| Manna bread | 5.5 | 200 |  | House of bread |  |
| Honey wafer | 7.6 | 200 |  | House of bread |  |
| Oil cake | 6.8 | 200 |  | House of bread |  |
| Sapphire | 30 | 80 |  |  |  |
| Onyx | 42 | 60 |  |  |  |
| Fish | 5 | 200 |  | River net |  |
| Fish of the deep | 45 | 60 |  |  |  |
| The great fish | 8,000 | 4 |  |  |  |

<!-- /data -->

You carry up to 120 items in your pack, of any kinds, and 60 more with a tame [ass](beasts.md). By hand you dig 90 manna or 54 ore a minute. What lies in your stores has a limit for each item, see [Stores](factory.md#stores).

## Recipes

**A minute** is what one machine makes at normal speed with full power. Multiply its ingredients in the same way: a recipe of 2 seconds runs 30 times a minute. The last column names the research that opens it and the [rank](manna-and-ranks.md) for that. A recipe without one is there from the start, once you can build its machine.

<!-- data:recipes -->

| Makes | Machine | Out of | Seconds | A minute | Research, rank |
|---|---|---|--:|--:|---|
| 1 iron plate | <img src="../../assets/icons/smelter.png" width="28" alt=""> Refiner's fire | 2 iron ore | 2 | 30 |  |
| 1 copper wire | <img src="../../assets/icons/smelter.png" width="28" alt=""> Refiner's fire | 1 copper ore | 2 | 30 |  |
| 1 glass | <img src="../../assets/icons/smelter.png" width="28" alt=""> Refiner's fire | 2 white sand | 3 | 20 | [Glasswork](research.md), 3 |
| 1 fireforged steel | <img src="../../assets/icons/smelter.png" width="28" alt=""> Refiner's fire | 2 iron plate, 1 manna residue | 4 | 15 | [Fireforged steel](research.md), 4 |
| 1 refined manna, 1 manna residue | <img src="../../assets/icons/refinery.png" width="28" alt=""> Refinery | 3 raw manna | 2 | 30 |  |
| 1 manna fuel | <img src="../../assets/icons/refinery.png" width="28" alt=""> Refinery | 2 manna residue, 1 water | 3 | 20 | [Manna fuel](research.md), 5 |
| 1 serpent feed | <img src="../../assets/icons/refinery.png" width="28" alt=""> Refinery | 2 manna residue, 2 water | 3 | 20 | [Serpent baskets](research.md), 6 |
| 1 manna essence | <img src="../../assets/icons/refinery.png" width="28" alt=""> Refinery | 4 refined manna, 1 serpent gall, 1 glass | 6 | 10 | [Manna essence](research.md), 7 |
| 1 living water | <img src="../../assets/icons/refinery.png" width="28" alt=""> Refinery | 3 manna essence, 1 serpent scale, 1 logic core | 15 | 4 | [Living water](research.md), 11 |
| 1 gearset | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 2 iron plate | 3 | 20 |  |
| 1 circuit | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 3 copper wire, 1 glass | 4 | 15 | [Electronics](research.md), 4 |
| 1 pot of manna | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 2 refined manna, 1 iron plate | 3 | 20 | [Pots of manna](research.md), 4 |
| 1 motor | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 2 gearset, 4 copper wire, 1 fireforged steel | 6 | 10 | [Motors](research.md), 5 |
| 1 heavy frame | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 4 fireforged steel, 3 gearset | 10 | 6 | [Heavy frames](research.md), 7 |
| 1 logic core | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 5 circuit, 3 refined manna, 1 motor | 12 | 5 | [Logic cores](research.md), 10 |
| 1 brass fittings | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 1 fireforged steel, 3 copper wire | 12 | 5 | [Fireforged steel](research.md), 4 |
| 1 gold fittings | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 3 brass fittings, 1 motor | 60 | 1 | [Heavy frames](research.md), 7 |
| 1 cunning work | <img src="../../assets/icons/assembler.png" width="28" alt=""> Craftsmen's hall | 2 gold fittings, 1 logic core, 1 manna essence | 180 | 0.33 | [Logic cores](research.md), 10 |
| 1 serpent gall | <img src="../../assets/icons/worm_pen.png" width="28" alt=""> Serpent basket | 2 serpent feed | 6 | 10 | [Serpent baskets](research.md), 6 |
| 1 serpent scale | <img src="../../assets/icons/worm_pen.png" width="28" alt=""> Serpent basket | 10 serpent feed, 4 water | 24 | 2.5 | [Shed scales](research.md), 9 |
| 4 wheat | <img src="../../assets/icons/field.png" width="28" alt=""> Wheat field | 2 water | 30 | 8 | [Wheat and bread](research.md), 3 |
| 4 grapes | <img src="../../assets/icons/vineyard.png" width="28" alt=""> Vineyard | 3 water | 30 | 8 | [Vines and bees](research.md), 4 |
| 1 honey | <img src="../../assets/icons/hive.png" width="28" alt=""> Beehives | free | 20 | 3 | [Vines and bees](research.md), 4 |
| 1 fish | <img src="../../assets/icons/seine.png" width="28" alt=""> River net | free | 12 | 5 | [River nets](research.md), 4 |
| 2 milk | <img src="../../assets/icons/fold.png" width="28" alt=""> Sheepfold | 2 wheat, 2 water | 20 | 6 | [Flocks](research.md), 5 |
| 1 bread | <img src="../../assets/icons/bakehouse.png" width="28" alt=""> House of bread | 2 wheat, 1 water | 4 | 15 | [Wheat and bread](research.md), 3 |
| 1 wine | <img src="../../assets/icons/bakehouse.png" width="28" alt=""> House of bread | 4 grapes | 8 | 7.5 | [Vines and bees](research.md), 4 |
| 1 honey cake | <img src="../../assets/icons/bakehouse.png" width="28" alt=""> House of bread | 1 bread, 1 honey, 1 milk | 10 | 6 | [Flocks](research.md), 5 |
| 2 manna flour | <img src="../../assets/icons/mill.png" width="28" alt=""> Manna mill | 3 raw manna | 3 | 40 | [The manna mill](research.md), 3 |
| 1 olive oil | <img src="../../assets/icons/grove.png" width="28" alt=""> Olive grove | free | 30 | 2 | [Olive groves](research.md), 4 |
| 1 manna bread | <img src="../../assets/icons/bakehouse.png" width="28" alt=""> House of bread | 2 manna flour | 6 | 10 | [The manna mill](research.md), 3 |
| 2 honey wafer | <img src="../../assets/icons/bakehouse.png" width="28" alt=""> House of bread | 3 manna flour, 1 honey | 10 | 12 | [Vines and bees](research.md), 4 |
| 2 oil cake | <img src="../../assets/icons/bakehouse.png" width="28" alt=""> House of bread | 3 manna flour, 1 olive oil | 10 | 12 | [Olive groves](research.md), 4 |

<!-- /data -->

- One machine makes one thing at a time. Choose it with E.
- Times are for the first [tier](tiers.md). Higher ones are faster.
- Refining gives residue as well, and stops when that has nowhere to go: see [Residue](factory.md#residue).
- On [living land](land.md) up to 6 % of all pieces come out double, for the same goods. Refining gives no second residue then.
- A felled [serpent](serpents.md) leaves gall and scales, too.

[All pages](README.md) · [Factory](factory.md) · [Trade](trade.md) · [Research](research.md)
