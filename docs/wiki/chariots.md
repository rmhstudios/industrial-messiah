<!-- from: scripts/sim/parts/chariots.gd scripts/client/features/chariots.gd native/src/rails.rs native/src/rails/round.rs Data.CHARIOT -->
# Chariots of fire

Chariots carry goods over golden tracks from stop to stop, by orders you give once. Near home a [stream](factory.md) is as good. Over a long way a chariot is faster, and people can ride on it.

![A horse of fire draws a chariot and a loaded cart along a golden track](img/chariot.jpg)

## What you need

[Research](research.md) *Chariots of fire* at rank 6. It gives you three things to build and the chariot itself:

- **Golden track.** 1 fireforged steel and 1 iron plate for 2 tiles. Not in water, and no more than 0.7 m up or down from tile to tile.
- **Chariot stop.** 4 × 4 tiles, 40 iron plates and 10 fireforged steel. Its front has to face a track that runs along it.
- **Signal lamp.** 2 iron plates and 2 copper wire. It is set on a tile of track. Take it down and the track stays.
- **Chariot.** Bought at a stop: 4,000 talents for a crew of one, more for a bigger [crew](multiplayer.md), and 25 fireforged steel, 8 motors, 10 gearsets and 5 iron plates. The first cart is included. A garden holds 16 chariots.

## Your first line

1. Build a stop at the place the goods come from and one at home. Turn them so that their fronts face the line you have in mind.
2. Drag a golden track along both fronts. A plain line from one stop to the other is enough for one chariot. For more than one, lead it back to where it began, so that it makes a loop.
3. Press **E** at the first stop, set it to *Load* and choose the item. Run a stream into its left side.
4. Set the second stop to *Unload*. Run a stream out of its right side to your machines or a granary.
5. Press *Buy a chariot* at one of the stops. You have to be within 30 m, and there must be 7 free tiles of track to one side of it.
6. In the window of the chariot press *Add a stop* and choose the first stop, then the same for the second. It sets off by itself.
7. Add carts when the load gets too big for one.

## Tracks

- Tiles that touch join. A tile with three neighbours is a switch. One with four is a crossing, where chariots only go straight on.
- A chariot runs 14 m/s on a straight and 7 m/s in a bend. Long straights pay.
- A line of track may go on over track that is already there, which costs nothing. It cannot cross a stream.
- You cannot take down a tile while a chariot stands on it.

![Golden tracks between two chariot stops. On the right a chariot with four carts](img/chariot_far.jpg)

## Stops

Goods come in by stream on the left and leave by stream on the right, 300 items a minute each way. A stop holds 400 items. Its second [tier](tiers.md) takes and gives 600 a minute and holds 800. Between stop and chariot 20 items a second change place.

Press **E** to give a stop a name and to choose *Load* or *Unload*, and *Anything* or one item. If raiders break a stop, it keeps its name and its place in the orders until you mend it.

A stop set to *Unload* that touches the [temple of Solomon](temple.md#bringing-goods) also hands over what the temple wants.

## Orders

A chariot has up to 12 orders and goes through them again and again. Each one is a stop and how long to wait there:

| Order | At a loading stop | At an unloading stop |
|---|---|---|
| Until full | Leaves when all carts are full | Leaves when it is empty, or when the stop is full |
| Until empty | Leaves when all carts are full, or when the stop has nothing more | Leaves when it has nothing left to unload |
| For 5 to 120 s | Leaves after that time, full or not | Leaves after that time, empty or not |

A new order at a loading stop begins as *Until full*, one at an unloading stop as *Until empty*.

A cart holds 200 items and a chariot pulls up to 4. Another cart costs 5 fireforged steel and 5 iron plates. You add and remove carts while the chariot stands, and there has to be free track behind it. With four carts it is about 23 m long. You can give it a name of its own. *Send away* gives back the materials and the load, but not the talents.

A chariot that does not move says why above itself, once you are within 40 m:

| It says | What to do |
|---|---|
| *Waiting for* another chariot | Nothing, or add a signal lamp between the two |
| *No way to* a stop | Join the tracks, or free the way |
| A stop *is broken* | Mend the stop |
| *Bitten, 42 s left* | Wait. A serpent bit it |

Without orders it stands until you give it a stop. *No stop unloads* in its window means that its carts are full and all its stops are set to *Load*.

### Orders of another chariot

Press *Copy orders* and pick a chariot:

| Button | What it does |
|---|---|
| *Copy* | Takes its orders once. Later changes to either leave the other alone |
| *Share* | From now on the two have one list. A change in any window changes it for all who share it, and more chariots can join |

*Own orders* leaves the shared list and keeps the orders. Each chariot still goes through them at its own place. If you *Copy* into a chariot that shares, the whole shared list changes.

## Several chariots

Signal lamps part the track into stretches, and each stretch has room for one chariot. Without any lamp the whole net holds one. A lamp glows gold while the track behind it is free and coral while a chariot has it ([other colours or bands](settings.md#colours-you-can-tell-apart)).

A loop where each stop stands on a siding works well. Here `o` is a signal lamp:

```
             [ stop ]                       [ stop ]
           ┌o────────o┐                   ┌o────────o┐
   ┌──────o┴o────────o┴o────────o────────o┴o────────o┴o──────┐
   │                                                         │
   o                                                         o
   │                                                         │
   └─────────────────o───────────────────o───────────────────┘
```

- Have at least two stretches more than chariots.
- A chariot never waits on a lamp. A stretch in which one shall wait needs 8 tiles, and 12 for a chariot with four carts.
- Where several run, they agree on one direction for each stretch between switches. Only dead ends, and the only link between two parts of a net, are used both ways.
- A dead end with one lamp at its mouth lets nobody in while somebody is inside. A chariot whose stops all lie in there keeps every other one out. So lead the track past a stop and back to the loop.
- If a stretch is taken and there is a short way round, a chariot takes that.
- It turns round only while it stands. That takes 2 seconds.

If chariots still wait for each other in a ring, a whirlwind takes one of them up after 20 seconds. It passes over the others and comes down on the next free place. You need not do anything, but more lamps or a siding keep it from happening again.

## Driving by hand

Press **E** at a standing chariot to take the reins.

| Key | What it does |
|---|---|
| W | Go |
| S | Brake. Hold it while you stand to turn round |
| A, D | Choose the way at a switch |
| F | Open its orders |
| E | Get off. It goes back to its orders |

Signal lamps hold for you as well. The orders wait while you have the reins and go on afterwards.

## Riding along

Each cart has two seats. Look at one and press **E**, also while it runs. Nobody can get on while a whirlwind holds it.

## What it meets

- **People.** A chariot does not stop for you. Above 2 m/s it throws you aside, which costs you no health. The carts and a slow chariot only push. Who has opted out of [pranks](pranks-and-rescue.md) is not thrown.
- **[Raiders](houses-and-raids.md)** take 200 damage when it hits them.
- **[Beasts](beasts.md)** step out of its way.
- **[Serpents](serpents.md)** hear it while it runs off the rock, but less than a harvester that digs. A bite makes its fire burn low: it stands for 60 seconds and goes on. It keeps its load, and riders are not hurt.

On the [seventh day](seventh-day.md) chariots rest.

[All pages](README.md) · [Factory](factory.md) · [Harvesters](harvesters.md) · [Trade](trade.md)
