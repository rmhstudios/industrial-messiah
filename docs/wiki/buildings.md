<!-- from: scripts/sim/parts/moving.gd scripts/client/features/moving.gd Data.MOVE_NOT scripts/client/features/clear.gd scripts/sim/region.gd Data.CLEAR scripts/client/features/copy.gd scripts/sim/factory.gd scripts/sim/sim.gd scripts/sim/core/building.gd scripts/sim/core/repair.gd scripts/sim/parts/undo.gd scripts/client/features/undo.gd scripts/client/player.gd scripts/client/player/builder.gd scripts/client/player/line.gd scripts/client/player/ghosts.gd scripts/client/player/use.gd scripts/client/favourites.gd Data.RUINS Data.BUILDINGS Data.TILE Data.ROOM_H Data.MEND Data.MEND_REACH Data.BODY Data.SOFT Data.FERTILE Data.FRUIT Data.CARAVAN Data.BUILD_REACH Data.BUILD_FAR Data.BUILD_FAR_QUIET Data.HUB_LOSS Data.STATION_LIT Data.STATION_USE Data.WHOLE_ENOUGH -->
# Buildings

Press B to build. Everything is paid from your [stores](factory.md#stores), wherever you stand, and stands at once. Taking it down gives the full price back, so trying things out costs nothing.

![The build menu: tabs for each kind, a field to search, nine favourites, and cards with the price below the name](img/build.jpg)

## Search and favourites

**Search.** Press / anywhere, or click the field, and type. It looks through all tabs, by the name of a building or of a good its machine makes: *gear* finds the craftsmen's hall. Enter takes the first one you can build, Esc empties the field.

The same field is in [research](research.md), in [stores](factory.md#stores) and [marks](factory.md#marks), and in the market under [*Sell* and *Buy parts*](trade.md). There / goes into it, it narrows what the page shows, and Esc empties it first and closes the window the second time. On a controller press the left stick, or A on the field, and pick the letters.

**Favourites.** Nine buildings have a place on the keys 1 to 9.

| | Mouse and keyboard | Controller |
|---|---|---|
| Keep one | Point at its card and press 1 to 9, or right-click it for the first free number | Y on its card |
| Take it out | The same again | Y again |
| Build it | Its number, with the pointer on no card. Or click it in the row | A in the row |
| Change to it while placing | Its number | |

They are kept with your settings on this computer and hold in every world. One you have not researched there is pale.

## Placing

| | |
|---|---|
| Place | Left mouse, up to 60 m away |
| Rotate before placing | R, Shift+R for the other way |
| Take one like what stands there | Middle mouse button, see [below](#take-one-like-it) |
| Draw a line | Hold the left mouse and drag. Everything of one tile goes in lines of up to 80, walls up to 40, floors and roofs in fields of up to 9 by 9 |
| Turn what stands | E, *Turn*, on machines with a window: those where you choose something. [Pick up](#pick-up-and-set-down) any other and press R |
| [Move](#pick-up-and-set-down) what stands, one or many | X, then Q. Or *Move* in the machine's window |
| Take down | X, then left mouse. What will go glows red. Or *Take down* in the machine's window |
| Take down a [whole area](#take-down-an-area) | Tab, then X, and drag a frame |
| [Switch off](factory.md#rest-a-machine) one machine | *Rest* in its window |
| Raise to a higher [tier](tiers.md) | Shift + X for the trowel. Q while building |
| [Take back](#taking-back) your last deed | Ctrl + Z |
| Stop | Right mouse |

A tile is 2 by 2 metres. The picture in your hand is blue where the building may stand and red where it may not, and a plate just under the crosshair says why. From above it stands beside the pointer. A stream [goes under](factory.md#going-under) what is in its way, and where it cannot it is not laid at all. Any other red line is still built where it can be, without the tiles that are blocked.

**Taking down** also brings back the goods inside, what a machine was just working on what lay on a stream, and all that its tiers cost. A damaged building gives less, by what mending it would cost. Take down what stands on a floor before the floor itself.

If you cannot tell blue from red well, choose [other colours or stripes](settings.md#colours-you-can-tell-apart).

Prices are the same for every size of crew. The curse of [Toil](forbidden-fruit.md) makes them half as high again while it lasts, and what it adds does not come back.

## Take down an area

1. Press Tab to [look from above](controls.md#from-above), then X.
2. Hold the left mouse button and drag a frame. What goes glows red, and beside the frame you read how many pieces that is and what comes back.
3. Let go, and all of it comes down. The right mouse button lets it stand.

![A red frame around a row of furnaces with their streams, all glowing red. A plate above it says how many come down and which goods come back](img/clear-area.jpg)

- One press of Ctrl + Z [puts all of it up again](#taking-back).
- Only what lies wholly inside goes. A roof beside the frame falls if it rested on nothing else, and glows with the rest.
- The garden temple, the gopher ark, a begun temple of Solomon, a track with a chariot on it and a floor that still carries something stay.
- The frame is up to 48 by 48 tiles and takes 1,024 pieces, within 60 m of you.
- On a controller hold RT and move the view.

## Pick up and set down

1. Press X, then Q, on a controller Y. You look from above. *Move* in the window of a machine does the same for that one.
2. Click a building, or hold the left mouse button and drag a frame around many.
3. Its light hangs at the pointer. R turns it, Z mirrors it. What finds no room is red.
4. Click to set it down. The right mouse button leaves it where it stands.

![Three machines glow blue where they stand. Their light hangs over the grass below, with the streams that feed them and the main stream](img/move.jpg)

- It costs nothing, and everything comes along: goods, what lies on streams, tier, recipe, filter, damage, and whether it [rests](factory.md#rest-a-machine).
- All of it finds room, or none of it moves. It may overlap where it stood.
- A room moves with its floor, walls and roof if the frame holds all of them. A floor on which something is left stays. A roof beside the frame comes along if it rested on nothing else.
- These cannot be moved: the garden temple, the cottage, Jacob's ladder, the gopher ark, the temple of Solomon, the Colossus, harbours, landing flowers, nests, scarlet cords, shafts, hoists and pillars, golden tracks with their lamps and stops, and what stands on the Behemoth.
- One frame takes 1,024 pieces, within 60 m of you. Ctrl + Z [puts them back](#taking-back).

## Take one like it

Look at a building up to 60 m away and click the middle mouse button. One like it is in your hand, with the same tier, turn, recipe or filter. A wellhouse also keeps its number. Beside the name in your hand you read what comes along.

- On empty ground you get the last thing you had in hand, with its settings.
- It costs nothing until you place it.
- It works while you build, take down or hold the trowel.
- What you have not learned, and what nobody builds, cannot be taken.
- What comes along stays until you hold something else. Chosen in the build menu, a building is a fresh one.
- On the [deck of the Behemoth](behemoth-village.md) it takes the pieces that stand up there.

On a controller press X while taking down or with the trowel.

## Paint settings onto machines

Copy a machine that has a recipe or a chosen item. Then point at another of the same kind and click the left mouse button: it gets the same. Hold the button and sweep along a row to paint every one you touch. The machine you point at lights up.

- It costs nothing. What the other machine was working on goes back into your stores.
- A wellhouse also takes the number it leaves in your stores. One that was never set gives nothing.
- It reaches 60 m, like building. Elsewhere the same button builds as usual.
- It does not work on the back of the Behemoth.

On a controller it is A, as for placing.

## Taking back

Ctrl + Z, on a controller RB while building, taking down or holding the trowel, takes back the last thing **you** did. Press again for the one before, ten in all.

| What you did | Taking it back |
|---|---|
| Built one thing, a line or a room, or turned or replaced a stream | It goes, and you get what you paid and what is in it. A belt you replaced lies there again |
| Raised or lowered with the trowel | The old [tier](tiers.md) again, and what you paid or got is undone |
| Took something down, or a whole area | It stands there again as it was, and you pay what you got for it. What was in it returns as far as your stores have it |
| Moved something | All of it stands where it was, if there is still room |
| Laid a [tablet](tablets.md) | As long as the tablet itself can be taken back |

- You are never better off than before. If somebody else has changed the tier since, you get only what taking it down gives.
- What cannot come back is said: the ground is taken, something stands on it, or the stores do not hold the price. Press once more to give it up and go on to the deed before.
- What is already gone is passed over. What raiders break is not your deed.
- You must be within 60 m, 170 m for a line. It does not work while you are fallen or in a game, nor for what is built on the Behemoth.
- The host remembers your deeds only until you leave.

## How far it reaches

A ring on the ground shows the reach while you place one of these, or look at one that stands. All that it covers is lit at its foot.

![A balm of Gilead about to be built among smelters and streams: a golden ring round it, and gold at the foot of every building and stream within](img/reach.jpg)

| Building | What is lit |
|---|---|
| Watching eye, great bow | All buildings in range. With [glass](defence.md#supplying-them) in it an eye has a wider ring |
| Balm of Gilead | All that it mends, streams and tracks as well |
| Olive grove | Streams that [thorns](land.md#thorns) stay away from |
| Beehive | All that blossoms for its [bees](farming.md) |
| Potter's house | Stores, chests and defences that its [servants](servants.md) reach |

Your building counts once its middle is within the ring. Rooms themselves are not lit. The ring has the [tier](tiers.md) that you are about to build, and is smaller while the [plague of darkness](plagues.md) shortens sight.

## Tiers

Many buildings can be made better where they stand, see [Tiers](tiers.md). The tables on this page show the first tier.

## Where things may stand

| Building | Needs |
|---|---|
| Cottage | Flat rock, within 123 m of your landing. One at a time |
| [Tent](tent.md) | Flat rock, anywhere. The crew has one |
| Mosaic floor, and with it every room | Flat rock, within 130 m of your landing |
| Scriptorium, Ark, carpenter's shop, landing flower | Flat rock or a floor |
| [Temple of Solomon](temple.md) | Rock that is almost level, 16 × 16 tiles. One in a garden, and it stays |
| Bed, shelves | A finished room |
| Ore miner | An ore vein |
| Manna spire | A manna field you have the [charter](manna-and-ranks.md#fields) for |
| Serpent basket, ram's horn | Open ground, not rock |
| Golden track | Gentle ground out of the water |
| Signal lamp | A golden track |
| Everything else | Any ground that is not too steep |

- A building stands on a floor with all of its tiles or with none, and no wall may run through it.
- Nothing may stand within 7 m of the [forbidden tree](forbidden-fruit.md) or the [merchants](trade.md#merchants).
- An Ark needs open rock in front of its gate, or the harvester is set down elsewhere.

There are four veins of iron and three of copper on the rock where you land. In front of every other field lies a rock with one of each. Four of the veins and three of the rocks are [held by others](held-ground.md) until you drive them out.

## Walking among them

- Buildings are solid where you see them. You can walk under arches and between pillars, step onto low ledges and stand on top.
- Leaves, flowers, cloth and flames let you through, and so do turning wings and swinging arms.
- If something is built on top of you, you can walk out through it.

## Rooms and roofs

The quick way is a **whole room**: 6 by 6 metres with floor, walls, windows, roof and one doorway, which faces the way you turn it. Rooms side by side share a wall, and you pay only for the pieces that are missing.

Piece by piece:

1. Lay the floor.
2. Close every outer edge with a wall, a window or a doorway. They stand on the edge nearest to where you look. At least one must be a doorway.
3. Lay the roof, 4 m up. It needs a wall under it or a roof beside it. When no wall holds a stretch of roof any more, all of it falls.

A room is finished when it has floor and roof throughout and no gap round it. It may be up to 400 tiles large and hold inner walls. Then:

- beds and shelves can stand in it, see [Staying alive](staying-alive.md#rooms),
- no thorns grow on the streams inside, see [Living and withered land](land.md).

Streams run through walls. Raiders do not come in through doorways, they have to break in, see [Defence](defence.md).

## Damage and mending

- Raiders and serpents never harm beds, shelves, the scriptorium, the ark, the carpenter's shop or the landing flower. Your stores are safe as well.
- The cottage cannot be destroyed. If raiders break it, it stands again with half its health, you lose 8% of your talents, and the raid is lost.
- What was in a broken machine or chest is gone. Rubble shows what stood there. Baskets, ram's horns and tents leave none.
- **Mend** with E beside damage or rubble. It puts right everything within 14 m that your stores can pay for. A [smith](callings.md) reaches further and pays less. Rebuilding costs half the price, mending the same share of the damage: a wall at 50% costs a quarter. What a machine made and how it was set comes back with it, and a stream runs the way it ran last. The [damage report](raids.md#what-they-broke) on the map says where everything broken lies and what it costs.
- A balm of Gilead mends by itself and for free, but does not raise rubble. [Servants of clay](servants.md) raise it for the same goods.

## Base

<!-- data:buildings:Base -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/shack.png" width="48" alt=""> | **Cottage** | 3×3 | free | +40 | 2,000 |  | Your stores and a bed. Take it down and pitch it elsewhere at any time. |
| <img src="../../assets/icons/room.png" width="48" alt=""> | **Whole room** | 3×3 | 43 iron plate |  |  |  | Every piece for a room of 6 by 6 metres. Rooms side by side share a wall. |
| <img src="../../assets/icons/floor.png" width="48" alt=""> | **Mosaic floor** | 1×1 | 1 iron plate |  | 400 |  | Machines may stand on it |
| <img src="../../assets/icons/panel.png" width="48" alt=""> | **Wall** | 1×1 | 2 iron plate |  | 420 |  |  |
| <img src="../../assets/icons/window.png" width="48" alt=""> | **Stained window** | 1×1 | 2 iron plate |  | 360 |  |  |
| <img src="../../assets/icons/door.png" width="48" alt=""> | **Doorway** | 1×1 | 3 iron plate |  | 420 |  |  |
| <img src="../../assets/icons/roof.png" width="48" alt=""> | **Roof garden** | 1×1 | 1 iron plate |  | 400 |  | Falls when no wall holds it up |
| <img src="../../assets/icons/bed.png" width="48" alt=""> | **Bed** | 1×1 | 8 iron plate |  | 100 |  | You wake here after you die. Raiders leave it alone. |
| <img src="../../assets/icons/tent.png" width="48" alt=""> | **Tent** | 2×2 | 6 iron plate |  | 60 |  | You wake here after you die. The crew has one, and pitching it again moves it. Serpents and raiders tear it down. |
| <img src="../../assets/icons/rack.png" width="48" alt=""> | **Shelves** | 1×1 | 15 iron plate |  | 100 |  | Room for 300 more of every item. Raiders leave it alone. |
| <img src="../../assets/icons/mast.png" width="48" alt=""> | **Trade mast** | 1×1 | 15 iron plate |  | 250 |  | Calls buyers and sellers. Without one nobody trades with you. |
| <img src="../../assets/icons/study.png" width="48" alt=""> | **Scriptorium** | 2×2 | 20 iron plate, 4 gearset |  | 400 |  | All research happens here. Raiders leave it alone. |
| <img src="../../assets/icons/garage.png" width="48" alt=""> | **Ark** | 6×6 | 25 iron plate, 6 gearset |  | 900 | [Manna harvester](research.md), 1 | Buy harvesters here. They roll out at the gate, so leave room in front. Raiders leave it alone. |
| <img src="../../assets/icons/workshop.png" width="48" alt=""> | **Carpenter's shop** | 2×2 | 30 iron plate, 10 copper wire, 6 gearset |  | 400 | [Tempered blade](research.md), 2 | Make your own gear here. Raiders leave it alone. |
| <img src="../../assets/icons/airfield.png" width="48" alt=""> | **Landing flower** | 6×6 | 120 iron plate, 40 fireforged steel, 4 motor |  | 900 | [Wheel of eyes](research.md), 7 | Buy wheels of eyes and giants here. Wheels land on the deck and the cherub stands beside it. |
| <img src="../../assets/icons/law.png" width="48" alt=""> | **Tables of stone** | 2×2 | 40 iron plate, 20 glass |  | 400 | [The law](research.md), 4 | Carve up to ten rules that your machines keep. Raiders leave them alone. |
| <img src="../../assets/icons/nest.png" width="48" alt=""> | **Nest** | 5×5 | 80 iron plate, 20 fireforged steel |  | 700 | [Silver dove](research.md), 5 | Buy silver doves and great eagles here. A dove left alone flies back to it. |
| <img src="../../assets/icons/jetty.png" width="48" alt=""> | **Jetty** | 2×2 | 40 iron plate, 10 copper wire |  | 400 | [Fishing boats](research.md), 5 | Buy fishing boats here. Its front faces the water. A boat left alone goes back to it. |
| <img src="../../assets/icons/trophy_bed.png" width="48" alt=""> | **Og's bed** | 2×2 | free |  | 100 |  | You wake here after you die |
| <img src="../../assets/icons/trophy_veils.png" width="48" alt=""> | **The veils of Agag** | 3×3 | free |  | 100 |  |  |
| <img src="../../assets/icons/trophy_antlers.png" width="48" alt=""> | **The antlers of Nimrod** | 2×2 | free |  | 100 |  | Its hooks show the second weapon of whoever stands near |
| <img src="../../assets/icons/trophy_anvil.png" width="48" alt=""> | **The anvil of Tubal-cain** | 2×2 | free |  | 100 |  |  |
| <img src="../../assets/icons/trophy_skin.png" width="48" alt=""> | **The skin of the crooked serpent** | 9×9 | free |  | 100 |  |  |
| <img src="../../assets/icons/trophy_manna.png" width="48" alt=""> | **The golden pot of manna** | 1×1 | free |  | 100 |  |  |

<!-- /data -->

The scriptorium, ark, carpenter's shop and landing flower are stations. Go there for [research](research.md), [harvesters](harvesters.md), [gear](research.md#gear), and [wheels of eyes and giants](giants-and-flight.md). They need no power.

## Logistics

How they work together: [Factory](factory.md) and [Chariots](chariots.md).

<!-- data:buildings:Logistics -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/belt1.png" width="48" alt=""> | **Stream** | 1×1 | 1 iron plate |  | 40 |  | 120 items a minute |
| <img src="../../assets/icons/belt2.png" width="48" alt=""> | **Fast stream** | 1×1 | 1 iron plate, 1 gearset |  | 60 | [Fast streams](research.md), 3 | 300 items a minute |
| <img src="../../assets/icons/belt3.png" width="48" alt=""> | **Rushing stream** | 1×1 | 1 fireforged steel, 1 motor |  | 90 | [Rushing streams](research.md), 9 | 600 items a minute |
| <img src="../../assets/icons/splitter.png" width="48" alt=""> | **Parting of waters** | 1×1 | 4 iron plate |  | 60 |  | Shares items evenly between up to three exits, or fills one of them first |
| <img src="../../assets/icons/sorter.png" width="48" alt=""> | **Discerning eye** | 1×1 | 4 iron plate, 2 gearset |  | 60 | [Eyes and burrows](research.md), 3 | Up to 5 chosen items go straight on, or all but these. Everything else leaves by the sides. |
| <img src="../../assets/icons/tunnel.png" width="48" alt=""> | **Burrow** | 1×1 | 6 iron plate, 1 gearset |  | 80 | [Eyes and burrows](research.md), 3 | Place two in a line, up to 6 tiles apart. Items pass underneath. |
| <img src="../../assets/icons/hoist.png" width="48" alt=""> | **Hoist** | 1×1 | 6 fireforged steel, 6 gearset |  | 120 | [Fireforged steel](research.md), 4 | Lifts goods from a stream out of the caverns, 300 items a minute. Its top stands straight above. |
| <img src="../../assets/icons/crate.png" width="48" alt=""> | **Treasure chest** | 2×2 | 20 iron plate |  | 200 |  | Holds 400 items |
| <img src="../../assets/icons/port.png" width="48" alt=""> | **Wellhouse** | 1×1 | 10 iron plate, 2 gearset |  | 80 |  | Puts one chosen item from your stores onto streams |
| <img src="../../assets/icons/silo.png" width="48" alt=""> | **Granary** | 3×3 | 60 iron plate, 10 gearset |  | 500 | [Granaries](research.md), 2 | Room for 1,500 more of every item |
| <img src="../../assets/icons/cord.png" width="48" alt=""> | **Scarlet cord** | 1×1 | 6 iron plate, 4 copper wire |  | 80 |  | Ties itself to the nearest one within 80 m |
| <img src="../../assets/icons/track.png" width="48" alt=""> | **Golden track** | 1×1 | 1 fireforged steel, 1 iron plate |  | 60 | [Chariots of fire](research.md), 6 | The price is for 2 tiles. Tracks that touch join. |
| <img src="../../assets/icons/beacon.png" width="48" alt=""> | **Signal lamp** | 1×1 | 2 iron plate, 2 copper wire |  | 60 | [Chariots of fire](research.md), 6 | Only one chariot fits between two lamps. They pass each other only at a loop or a siding. |
| <img src="../../assets/icons/stop.png" width="48" alt=""> | **Chariot stop** | 4×4 | 40 iron plate, 10 fireforged steel |  | 400 | [Chariots of fire](research.md), 6 | Its front faces the track. Streams come in on the left and go out on the right, 300 items a minute each. |
| <img src="../../assets/icons/potter.png" width="48" alt=""> | **Potter's house** | 3×3 | 60 iron plate, 10 heavy frame, 20 circuit |  | 500 | [Servants of clay](research.md), 9 | Wake servants of clay here. They carry, build and raise rubble within 40 m. Lead water to it. |

<!-- /data -->

## Production

<!-- data:buildings:Production -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/shaft.png" width="48" alt=""> | **Shaft** | 2×2 | 40 iron plate, 10 gearset |  | 600 | [Fireforged steel](research.md), 4 | The way into the caverns. Mark it out, then dig it together with your picks. |
| <img src="../../assets/icons/pillar.png" width="48" alt=""> | **Pillar** | 1×1 | 6 iron plate |  | 300 | [Fireforged steel](research.md), 4 | Holds up the rock within 7 m |
| <img src="../../assets/icons/jacob.png" width="48" alt=""> | **Jacob's ladder** | 3×3 | 100 heavy frame, 400 brass fittings, 40 logic core |  | 900 | [Jacob's ladder](research.md), 12 | The way up to the clouds. To get down, leap over any edge. |
| <img src="../../assets/icons/miner.png" width="48" alt=""> | **Ore miner** | 2×2 | 12 iron plate | -4 | 200 |  | 60 ore a minute. Place it on an ore vein. |
| <img src="../../assets/icons/sandpump.png" width="48" alt=""> | **Whelk pump** | 2×2 | 14 iron plate, 4 gearset | -4 | 200 | [Glasswork](research.md), 3 | 60 white sand a minute, anywhere |
| <img src="../../assets/icons/windtrap.png" width="48" alt=""> | **Dew lily** | 2×2 | 20 iron plate, 10 copper wire | -3 | 200 | [Dew lilies](research.md), 3 | 40 water a minute |
| <img src="../../assets/icons/grove.png" width="48" alt=""> | **Olive grove** | 2×2 | 10 iron plate, 40 water |  | 200 | [Olive groves](research.md), 4 | Heals the land within 26 m |
| <img src="../../assets/icons/smelter.png" width="48" alt=""> | **Refiner's fire** | 2×2 | 16 iron plate | -6 | 250 |  | Plates, wire, glass, steel |
| <img src="../../assets/icons/assembler.png" width="48" alt=""> | **Craftsmen's hall** | 3×3 | 30 iron plate, 10 copper wire | -10 | 300 |  | Gears, circuits, motors, pots of manna and more |
| <img src="../../assets/icons/refinery.png" width="48" alt=""> | **Refinery** | 3×3 | 40 iron plate, 10 gearset, 20 copper wire | -14 | 350 | [Refining](research.md), 2 | Refined manna, fuel, serpent feed, essence, living water |

<!-- /data -->

What the machines can make: [Items and recipes](items-and-recipes.md#recipes). What an olive grove does: [Living and withered land](land.md).

## Farming

<!-- data:buildings:Farming -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/field.png" width="48" alt=""> | **Wheat field** | 3×3 | 8 iron plate |  | 120 | [Wheat and bread](research.md), 3 | 6 wheat a minute on living land, 8 near beehives. Tend it by hand or lead a stream of water to it. |
| <img src="../../assets/icons/vineyard.png" width="48" alt=""> | **Vineyard** | 3×3 | 16 iron plate, 2 gearset |  | 160 | [Vines and bees](research.md), 4 | 6 grapes a minute on living land, 8 near beehives. Tend it by hand or lead a stream of water to it. |
| <img src="../../assets/icons/hive.png" width="48" alt=""> | **Beehives** | 2×2 | 12 iron plate |  | 100 | [Vines and bees](research.md), 4 | 3 honey a minute on living land, if 4 fields, vineyards, olive groves or sunflowers blossom within 20 m |
| <img src="../../assets/icons/fold.png" width="48" alt=""> | **Sheepfold** | 4×4 | 40 iron plate, 4 gearset |  | 200 | [Flocks](research.md), 5 | 6 milk a minute on living land, from wheat and water. Tend it by hand or by stream. |
| <img src="../../assets/icons/seine.png" width="48" alt=""> | **River net** | 2×2 | 20 iron plate, 20 copper wire |  | 150 | [River nets](research.md), 4 | 5 fish a minute where the land lives. Its net reaches to the other bank, 40 m at most. |
| <img src="../../assets/icons/bakehouse.png" width="48" alt=""> | **House of bread** | 3×3 | 24 iron plate, 4 gearset | -6 | 250 | [Wheat and bread](research.md), 3 | Bread, wine, honey cakes. Does not wither the land. |
| <img src="../../assets/icons/table.png" width="48" alt=""> | **Feast table** | 3×3 | 20 iron plate, 2 gearset |  | 200 | [Vines and bees](research.md), 4 | Each guest eats 2 bread, 1 wine, 1 honey and up to 2 fish. They run faster and hit harder for 10 minutes or more. |

<!-- /data -->

How to tend them, and what a feast gives: [Farming and feasts](farming.md).

## Manna

<!-- data:buildings:Manna -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/pot.png" width="48" alt=""> | **Golden pot** | 2×2 | 20 gold fittings, 40 glass, 5 motor | -20 | 200 | [Jacob's ladder](research.md), 12 | Gathers 300 raw manna a minute from a drift in the clouds. No serpent hears it. |
| <img src="../../assets/icons/pad.png" width="48" alt=""> | **Harvester pad** | 4×4 | 25 iron plate, 5 gearset | -5 | 600 | [Manna harvester](research.md), 1 | Harvesters unload here. Streams carry the manna away. |
| <img src="../../assets/icons/derrick.png" width="48" alt=""> | **Manna spire** | 2×2 | 20 fireforged steel, 12 gearset, 2 motor | -12 | 300 | [Manna spires](research.md), 6 | Drains the manna under it, 36 a minute. Hums, and serpents can hear it. |
| <img src="../../assets/icons/dock.png" width="48" alt=""> | **Seraph perch** | 4×4 | 10 heavy frame, 12 motor, 20 circuit | -20 | 600 | [Seraph](research.md), 8 | A seraph snatches up to 3 harvesters away from serpents |

<!-- /data -->

A spire takes manna from about 20 m around it, so several side by side share the same ground. Its 36 a minute is where Good ground begins: it gets more on [Rich ground](manna-and-ranks.md#fertile-ground) and less on poor, and it stays where you put it. Deep drilling is its second [tier](tiers.md#the-whole-fleet) and makes it three times as fast.

## Power

<!-- data:buildings:Power -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/rod.png" width="48" alt=""> | **Brazen rod** | 1×1 | 60 brass fittings, 4 logic core | +1200 | 150 | [Jacob's ladder](research.md), 12 | Catches lightning in the clouds: 1,200 kW for 30 seconds a bolt. A bolt comes every 12 seconds, in a storm every 4. |
| <img src="../../assets/icons/turbine.png" width="48" alt=""> | **Wind flower** | 2×2 | 16 iron plate, 8 copper wire | +24 | 150 |  | 24 kW, more in a storm |
| <img src="../../assets/icons/solar.png" width="48" alt=""> | **Great sunflower** | 2×2 | 20 glass, 4 circuit, 10 iron plate | +45 | 120 | [Great sunflowers](research.md), 5 | 45 kW in full sun, nothing at night |
| <img src="../../assets/icons/generator.png" width="48" alt=""> | **Burning bush** | 2×2 | 20 fireforged steel, 4 motor, 6 circuit | +160 | 300 | [Manna fuel](research.md), 5 | 160 kW. Burns 12 manna fuel a minute. |
| <img src="../../assets/icons/reactor.png" width="48" alt=""> | **Pillar of fire** | 4×4 | 30 heavy frame, 10 logic core, 30 motor | +900 | 900 | [Pillar of fire](research.md), 12 | 900 kW. Burns 6 pots of manna a minute. |

<!-- /data -->

A plus gives power, a minus takes it. How it is shared: [Power](factory.md#power).

## Trade

<!-- data:buildings:Trade -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/harbour.png" width="48" alt=""> | **Harbour** | 4×4 | 120 iron plate, 20 gearset |  | 900 | [Ships of Tarshish](research.md), 4 | Its front faces the water. Ships sail from here to the gardens of friends. Raiders leave it alone. |
| <img src="../../assets/icons/seller.png" width="48" alt=""> | **Tower of Babel** | 4×4 | 60 iron plate, 20 gearset, 40 copper wire | -15 | 800 | [Tower of Babel](research.md), 2 | Sells everything streams bring it, at the market price |

<!-- /data -->

See [Tower of Babel](trade.md#tower-of-babel).

## Serpents

<!-- data:buildings:Serpents -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/worm_pen.png" width="48" alt=""> | **Serpent basket** | 6×6 | 60 fireforged steel, 60 glass, 8 motor | -20 | 900 | [Serpent baskets](research.md), 6 | Raises small serpents for gall and scales. A hungry one breaks out. |
| <img src="../../assets/icons/thumper.png" width="48" alt=""> | **Ram's horn** | 1×1 | 10 iron plate, 4 gearset |  | 60 | [Ram's horns](research.md), 2 | Sounds for 3 minutes and draws serpents away from your harvesters. In deep grass one always comes. |

<!-- /data -->

See [Serpents](serpents.md).

## Defence

<!-- data:buildings:Defence -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/wall.png" width="48" alt=""> | **Bulwark** | 1×1 | 8 iron plate |  | 500 |  |  |
| <img src="../../assets/icons/turret.png" width="48" alt=""> | **Watching eye** | 1×1 | 20 iron plate, 8 gearset, 10 copper wire | -5 | 250 | [Watching eyes](research.md), 3 | Halos stop half the damage. With glass it sees further. |
| <img src="../../assets/icons/harpoon.png" width="48" alt=""> | **Great bow** | 2×2 | 30 fireforged steel, 6 motor, 4 heavy frame | -15 | 500 | [Great bows](research.md), 8 | The only defence that hurts a full grown serpent. With steel it strikes raiders too. |
| <img src="../../assets/icons/repair.png" width="48" alt=""> | **Balm of Gilead** | 1×1 | 10 fireforged steel, 6 circuit, 2 motor | -8 | 200 | [Balm of Gilead](research.md), 7 | Reaches 24 m. Mends harvesters too. |
| <img src="../../assets/icons/barracks.png" width="48" alt=""> | **Watchmen's tower** | 3×3 | 80 iron plate, 20 fireforged steel, 20 pot of manna | -5 | 600 | [Watchmen](research.md), 7 | Three guards. With pots of manna they strike harder. |
| <img src="../../assets/icons/lampstand.png" width="48" alt=""> | **Lampstand** | 1×1 | 12 iron plate, 6 copper wire | -6 | 120 |  |  |

<!-- /data -->

See [Defence](defence.md). Lampstands matter in the thick darkness, see [Plagues](plagues.md).

## Faith

The temple is raised in stages, see [Temple of Solomon](temple.md).

<!-- data:buildings:Faith -->

|  | Building | Tiles | Cost | Power, kW | Health | Research, rank |  |
|---|---|--:|---|--:|--:|---|---|
| <img src="../../assets/icons/catapult.png" width="48" alt=""> | **Palm catapult** | 2×2 | 30 iron plate, 12 gearset |  | 300 | [Palm catapult](research.md), 5 | Throws you the way it faces |
| <img src="../../assets/icons/shrine.png" width="48" alt=""> | **Pilgrim shrine** | 3×3 | 40 glass, 30 pot of manna, 20 fireforged steel |  | 500 | [Pilgrim shrines](research.md), 9 | Houses 10 pilgrims. Every pilgrim makes machines 0.5% faster (up to 50%). |
| <img src="../../assets/icons/temple.png" width="48" alt=""> | **Temple of Solomon** | 16×16 | 200 iron plate, 100 fireforged steel |  | 9,999 | [Temple of Solomon](research.md), 9 | Raised in seven stages. Each gives a lasting gift. It stays where you put it. |
| <img src="../../assets/icons/altar.png" width="48" alt=""> | **Altar** | 2×2 | 40 iron plate, 20 glass, 10 pot of manna |  | 600 | [Signs and wonders](research.md), 5 | Offer goods for a wonder. Call it wherever you need it. |
| <img src="../../assets/icons/statue.png" width="48" alt=""> | **Colossus of the Messiah** | 6×6 | 200 heavy frame, 60 logic core, 20 living water, 1,000 glass |  | 3,000 | [The Colossus](research.md), 14 | Subtle. Tasteful. Ninety feet tall. |

<!-- /data -->

See [Pilgrims](pilgrims.md) and, for the catapult, [Giants and flight](giants-and-flight.md).

[All pages](README.md) · [Factory](factory.md) · [Items and recipes](items-and-recipes.md) · [Defence](defence.md) · [Tablets](tablets.md)
