<!-- from: scripts/sim/factory.gd scripts/sim/sim.gd scripts/sim/core/building.gd scripts/sim/parts/flow.gd scripts/client/readout.gd scripts/sim/parts/ledger.gd scripts/client/features/ledger.gd native/src/ledger.rs scripts/client/player.gd scripts/client/player/line.gd scripts/client/player/ghosts.gd scripts/client/dive.gd native/src/factory.rs Data.PORT_KEEP Data.PORT_MOST Data.EYE_MOST Data.POWER Data.BARE_CAP Data.BUILDINGS Data.RECIPES Data.LAND Data.HAND_ORE scripts/sim/parts/alerts.gd scripts/client/features/alerts.gd Data.ALERT scripts/client/features/idle.gd -->
# Factory

Streams carry goods from machine to machine and into your stores. Everything you build, learn and sell is paid out of those stores, so a line that ends at your cottage pays for the next one.

![The buildings side by side, with streams in front](img/works.jpg)

## Streams

| | A minute | Tiles a second |
|---|--:|--:|
| Stream | 120 | 2 |
| Burrow | 300 | |
| Fast stream | 300 | 5 |
| Parting of waters, discerning eye | 600 | |
| Rushing stream | 600 | 10 |

- A tile holds one item. There are no lanes: whatever joins a stream shares the same 120, 300 or 600.
- A burrow passes 300 a minute, also on a rushing stream. Its second [tier](tiers.md) passes 600.
- The trowel makes a stream the next faster one and keeps what is on it.
- Streams need no power, and nothing that speeds up machines speeds up streams. They run through walls.
- Draw a line from machine to machine in one drag. The parts on top of the machines fall away. A line that ends beside a machine turns into it, and one that ends on another stream joins it from the side. A line that starts on a stream turns that tile, even where the game warns you that it led somewhere else.
- Partings and eyes in the way of a line stay as they are, and the stream goes on behind them. So do burrows that run the same way. Begin the line beside one, not on it.
- To turn a tile that lies there, point at it with the same stream in hand, rotate with R and click. That is free.
- Draw a line over an old one, the same way round, to replace it with another kind. What floats on it stays. You pay only the difference: the old one counts towards the price, less when it is damaged, and what the new kind does not need comes back to your stores.
- Two streams cannot cross on the ground. Once you know [Eyes and burrows](research.md), a line you draw [goes under](#going-under) whatever is in its way. Before that it is not laid.
- [Thorns](land.md#thorns) halve the speed of a stream on withered land.

**Reading a stream.** Look at it from close by. You see its goods, how many pass in a minute out of how many could, and how full it is. The numbers are for the last seconds and the whole stretch between two forks. Full, but few pass: it is held up further on. Nearly empty: what feeds it is too slow.

**Merging.** A stream takes goods from behind and from both sides, never from the front. When both lines are full, one goes first and the other waits. They do not take turns. To say which, press E on the tile where they meet and choose a side. The others then only fill its gaps.

**Splitting.** A stream has one way out. To branch off, set a parting of waters into it.

An arrow floats over every side that goes first, at a meeting and at a parting.

![Copper wire joins a stream from the side that goes first, under its arrow. The line below the middle reads: Stream, copper wire, 120 of 120 a minute, 100% full](img/flows.jpg)

![Goods float down a stream between the workshops](../../media/streams.jpg)

## Parting of waters, discerning eye, burrow

- **Parting of waters**: gives to up to three sides in turn. A side that is full or blocked is skipped. It never gives back to where the item came from. A machine that touches it is a way out, too. Press E and choose a side that is first: it gets all it can take, and the others share the rest. So fuel reaches the fires before the surplus is sold.
- **Discerning eye**: press E and choose up to five items. They go straight on, everything else leaves by the two sides in turn. **All but these** turns it round: what you chose leaves by the sides. If the way of the item in front is blocked, all wait. With nothing chosen under **Only these**, everything leaves by the sides.
- **Burrow**: place two that face the same way, the second at most six tiles further on. The first is the way in, the second the way out. A stream that you draw over something [sets them by itself](#going-under).

All three take goods straight from a machine only if they face away from it. You cannot see which way a parting faces, so put a tile of stream between it and the machine.

### Going under

Draw a stream straight across other streams, machines, tracks or walls. Before you let go you see both ends of each burrow, and golden arrows for the way below. The price in goods is that of the burrows and the stream together, and Ctrl + Z takes all of it back at once.

![A stream being drawn across another stream and a smelter: both ends of each burrow are seen, and golden arrows show the way below](img/dive.jpg)

The line is red and says why if it cannot go under:

- What is in the way is wider than five tiles. Between two obstacles it comes up only where there is room for both ends.
- There has to be a free tile in front of it and one behind it, both in a straight line. A stream does not turn below the ground, and it does not go down on a tile where a stream lies already.
- Another burrow that faces the same way would join up with the new one.

For a rushing stream the burrow gets its second [tier](tiers.md), which lets as much through.

## Machines

- A machine takes goods from any stream that leads into it, on any side.
- It gives goods to every stream that leads away from it, in turn. A stream that only begins beside it and runs along its side counts as well. One that merely passes by does not.
- Press E on a refiner's fire, craftsmen's hall, refinery or serpent basket to choose what it makes. You see what you have learned, each [writing](writings.md) right after the usual recipe. If you change it, everything inside goes back to your stores, also above the limit: what it had taken in, the piece it was at and what was finished.
- It takes only what its recipe needs, and of each good at most three pieces' worth, or four items if that is more. Anything else at the end of a stream blocks that stream for good. Give each ingredient its own stream, or separate mixed goods with a discerning eye first.
- **Ore miners** stand on a vein, 60 ore a minute. By hand you dig 54. Sapphire and onyx in the [caverns](caverns.md) come at a fifth of that. Veins never run dry. Whelk pumps give sand and dew lilies give water anywhere. A miner stops when no stream leads away.

**Reading a machine.** Look at it from close by, or point at it from above. A card under its name shows:

- **What it makes** from what, and how many a minute out of how many it could with full power and all its goods. The number is the mean of the last 20 seconds, so it follows a change slowly.
- **What is inside**, on the left what it takes in, on the right what waits to leave. A red number is too little for the next piece.
- **Its power.** In red when it gets less than it asks for. Flowers and fires show what they give, fires also how long their fuel lasts.
- **Whether something slows it**, such as a plague.

Fields, vineyards, beehives and sheepfolds show the same. Chests, chariot stops, harvester pads and supplied defences show what they hold, and a wellhouse how much of its good is in your stores.

![A craftsmen's hall that needs glass. The card below the name shows copper wire and glass turned into circuits, 0 of 17 a minute, 9 wire and no glass inside, power 2 kW](img/readout.jpg)

A sign floats over a machine that has stood still for a few seconds, and looking at it says why:

| Sign | Meaning |
|---|---|
| A small picture of a good | It waits for that good |
| Three bars | No room for what it makes. On a manna spire also: no manna left within reach |
| → | No stream leads away |
| ? | Nothing chosen yet |
| … | A wellhouse that has come down to what it leaves in your stores |
| Two upright bars in an amber ring, with a name | [Switched off](#rest-a-machine) by that player |

### Rest a machine

Press E at a machine and choose **Rest**. It stands still, takes no power and gives none, burns nothing and keeps what is inside. **Wake** in the same window sets it going again, even if somebody else switched it off.

**Rest more** puts the switch in your hand. Click machines, or hold the left mouse button and sweep along a row. The one you point at glows if a click would change it. Q changes between rest and wake, on a controller Y. The right mouse button puts the switch away. It works [from above](controls.md#from-above), too: there you see the signs of all machines that rest, and the name when you point at one.

- It works on everything that makes, digs, sells, defends, or takes or gives power, and on wellhouses and harvester pads.
- Not on streams, fields and pastures, nor on the back of the Behemoth.
- A resting watching eye or great bow does not shoot, and a balm of Gilead does not mend.
- It lasts until somebody wakes the machine, also after it was wrecked and mended.
- A [commandment](commandments.md) rests whole kinds of machines, and only as long as it applies.

### Residue

Refining makes one residue with every refined manna, and both leave on the same streams. When the residue has nowhere to go, the refinery stops at four pieces of it. Lead both into your cottage at first. Once the stores are full of residue the line stops, so use it up in fireforged steel, manna fuel or serpent feed, or lead it into a [Tower of Babel](trade.md#tower-of-babel).

## Making machines better

Miners, fires, halls, refineries, stores, flowers and more have higher [tiers](tiers.md). More of the first tier is cheaper in goods and power. A higher tier saves ground, streams, fuel and steps.

## Stores

*Search* above the list, or /, narrows *Stores*, the [*Ledger*](#the-ledger) and [*Marks*](#marks) to the goods whose names fit.

The *Ledger* and *Marks* show first what matters here, and keep the rest under a row **N more**. Click it to unfold them. A good matters if your stores hold some, or you have marked or pinned it, and in the *Ledger* also if it was made or used in the time shown. Power and talents are always shown. What stands above is chosen when the page opens and when you change the time, so no row moves while the numbers change. A search looks through all of them.

Your stores are one, wherever you are. The limit counts for each item by itself.

| | Room for each item |
|---|--:|
| Nothing built yet | 60 |
| Cottage | 400 |
| Shelves | +300 |
| Granary | +1,500 |
| Shelves on the back of the [Behemoth](behemoth-village.md) | +300 while it is at home |

Shelves, granaries, chests and harvester pads grow with their [tier](tiers.md).

A [world that has grown](multiplayer.md#a-world-grows-with-its-crew) has twice that room. The gift of Increase adds to it, see [Forbidden fruit](forbidden-fruit.md).

- **Streams** put goods into your stores only at the cottage. A granary only adds room.
- **By hand** you unload with E within 13 m of the middle of the cottage or 6 m of shelves. There you also take goods out, 20 at a time, and use the [hand press](getting-started.md#the-hand-press). A granary does not count.
- **Building, research and trade** take from the stores at any distance.
- **When an item is full**, the cottage refuses it, and the stream stops with everything behind it. By hand, what does not fit stays in your pack. A harvester keeps it in its hold.
- What you take down comes back in full, also above the limit.

All these numbers are for the first tier.

**Wellhouse.** It puts one chosen item from the stores onto every stream that leads away from it, anywhere in the garden and without power. Press E to choose the item and how many it leaves in your stores: 0, 60, 200, 1,000, or any number up to 99,999 that you type. For goods that buildings are made of it leaves 60 unless you say otherwise, for all others 0.

**Treasure chest.** Holds 400 items of any kind, apart from your stores. It passes them on, 600 a minute and one kind after the other, as soon as a stream leads away. Take it down and its goods go to your stores. If raiders break it, they are gone. [Servants of clay](servants.md) can empty it or keep it filled.

## The ledger

The second page of your stores window: press I, then **Ledger**. It counts for the whole crew, for every good you have ever made, used or stored, and for talents and power.

![The ledger: the row of iron plates is open with the fires that make them, one of them still for want of iron ore](img/ledger.jpg)

| Column | |
|---|---|
| **Made** | Crafted, dug, pumped, and what harvesters and giants bring in from the fields. What you carry in by hand does not count |
| **Used** | Taken by machines that craft, burnt as fuel, sold by sellers. Building, research and selling by hand do not count |
| **Last minute** | A minute of it. Power shows the kW made and asked for right now |
| **10 min**, **1 h**, **10 h**, **All** | Choose how far back the second pair of columns and the line look: what was made and used a minute, on average. **All** is the whole garden. Power shows the mean kW |
| **Stored** | What your stores hold |
| The line | The span you chose, the newest at the right. Made is a whole line, used a broken one |

For talents, **Made** is what you earn and **Used** what you spend.

- **A red point** marks a row that used more than it made in the last ten minutes, whatever span you look at. Those rows stand first.
- **Open a row** to see which machines make it, how many stand still and why. **Show** closes the window and marks the nearest of them, until you are there or a minute has passed.
- The count is saved with the world. Only **Last minute** begins anew when you open it. A new garden starts with an empty ledger.
- In a world from an older version, **All** begins when you first open it with this one.
- What the Behemoth builds on its back is not in it.

## Marks

The third page of your stores window: press I, then **Marks**. It has a row for every good the crew has, has made or has marked. Type a number under **Low**, under **High**, or both. An empty field means no mark. **Low** must be below **High**.

![The Marks page: a row for each good with its low and high mark, and the pinned goods under the compass](img/marks.jpg)

- **The crew is told once** when a good falls below its low mark, and once when it reaches its high mark. Everybody hears it.
- It is told again only after the stores have gone back over the mark by 5%: above it for a low mark, below it for a high one.
- Full stores count as reaching the high mark, however high you set it.
- **On screen** pins a good under your compass, with what the stores hold. The number is red below the low mark and green at the high one. You can pin 6 goods. Pins show only on your screen, and you keep them from world to world.

The marks are the same for the whole crew, and anybody can change them.

## What stands still

The fourth page of your stores window: press I, then **Idle**. It lists every machine that does nothing and every harvester that waits, by cause.

![The Idle page: a card for each cause, with the machines that stand still for it and a Show button beside each](img/idle.jpg)

The worst causes stand first:

1. What you may lose: a serpent basket without feed, a harvester chained by raiders
2. Fires that make power and have run out of fuel
3. Whatever lacks goods, a stream that leads away, a recipe, manna in reach or living land, and harvesters that wait
4. Machines that are full, and wellhouses that leave a last amount in your stores
5. Machines that somebody [switched off](#rest-a-machine), and those that rest by one of your [commandments](commandments.md)

Among equals, the cause that stops the most machines comes first. **Show** closes the window and marks the nearest machine of that kind, until you are there or a minute has passed.

A machine is listed after it has stood still for 4 seconds. Streams are not listed.

## Power

There are no cables. All sources feed all machines. At the top right you read how much is drawn and how much there is, while there is too little and while you build.

- **Shortage** slows machines down. Whatever is set to **First** gets its power before all others, then **Normal**, and **Last** gets what is left. Within a group all slow down alike: with 60% of the power it needs, all of it works at 60%. Nothing falls below 12%, so a dark factory still creeps on. You can [rest single machines](#rest-a-machine), and a [commandment](commandments.md) can do it by itself, so that the others keep their speed.
- Press E on anything that needs power to choose its group. Watching eyes, great bows and balms of Gilead start as first, everything else as normal. A tablet keeps the group.
- A machine that waits draws a fifth of its power, and a harvester pad never more than that. Watching eyes, great bows, balms, watchmen's towers, lampstands and seraph perches always draw all of it.
- Nothing stores power. Plan for the night.

| Source | kW | |
|---|--:|---|
| Cottage | 40 | Always |
| Wind flower | 24 | Up to 43 in a storm. 20% more on living land, 20% less on withered |
| Great sunflower | 45 | Full from about 8:30 to 15:30, nothing at night, 30% in a storm. About 18 on average over a day. A quarter more in [summer](seasons.md) |
| Burning bush | 160 | 12 manna fuel a minute, 18 in [winter](seasons.md) |
| Pillar of fire | 900 | 6 pots of manna a minute |
| Brazen rod | 1200 | In the [clouds](clouds.md), for 30 seconds after a bolt |

Bushes and pillars burn less when less power is asked for, down to 15% of their fuel. Each holds 20 pieces of it.

## What makes machines faster

| | |
|---|---|
| [Pilgrims](pilgrims.md) | 0.5% each, up to 50%. Miners and spires as well |
| [Psalm of Labour](research.md#psalms) | 4% a verse |
| [Fruitfulness](forbidden-fruit.md) | 3% |
| A kept [seventh day](seventh-day.md) | 8% until the next one |
| [Withered land](land.md) | Up to 12% for fires, halls, refineries and baskets |

Living land does not make these faster. There, up to 6% of all pieces come out double. Dew lilies are the other way round: up to 20% more water on living land, up to 20% less on withered. Faster machines eat more, so check that the streams keep up. The Tower of Babel sells at the same speed whatever you have learned, it only needs its power.

## Ratios

At normal speed, with enough power and in the first [tier](tiers.md):

| To make, a minute | Machines | Fed by |
|---|---|---|
| 60 iron plates | 2 refiner's fires | 2 miners on iron, one full stream |
| 120 copper wire | 4 fires | 2 miners on copper, one full stream |
| 60 glass | 3 fires | 2 whelk pumps |
| 60 gearsets | 3 craftsmen's halls | 120 plates: 4 fires, 4 miners |
| 60 circuits | 4 halls | 180 wire: 6 fires, 3 miners. 60 glass: 3 fires, 2 pumps |
| 120 refined manna, 120 residue | 4 refineries | 360 raw manna |
| 60 pots of manna | 3 halls | 120 refined manna, 60 plates |
| 60 manna fuel | 3 refineries | 120 residue, 60 water: 2 dew lilies |

So the residue of four refineries lights five burning bushes, 800 kW, in [winter](seasons.md) only three. For any other line, divide what you need by the "A minute" column under [recipes](items-and-recipes.md#recipes).

## From ore to living water

```mermaid
flowchart LR
  FE[Iron ore] --> PL[Iron plate]
  CU[Copper ore] --> WI[Copper wire]
  SA[White sand] --> GL[Glass]
  RM[Raw manna] --> RF[Refined manna]
  RM --> RE[Manna residue]
  PL --> GE[Gearset]
  PL --> ST[Fireforged steel]
  RE --> ST
  WI --> CI[Circuit]
  GL --> CI
  GE --> MO[Motor]
  WI --> MO
  ST --> MO
  CI --> CO[Logic core]
  RF --> CO
  MO --> CO
  RE --> FD[Serpent feed]
  WA[Water] --> FD
  FD --> BI[Serpent gall]
  FD --> TO[Serpent scale]
  WA --> TO
  RF --> ES[Manna essence]
  BI --> ES
  GL --> ES
  ES --> LW[Living water]
  TO --> LW
  CO --> LW
```

[All pages](README.md) · [Items and recipes](items-and-recipes.md) · [Buildings](buildings.md) · [Trade](trade.md) · [Chariots](chariots.md)
