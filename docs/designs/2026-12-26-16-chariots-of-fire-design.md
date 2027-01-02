# 16. Chariots of Fire

**Goal.** Freight over distance, and something large on rails that does not stop for your friends. (2 Kings 2:11)

**Approaches.** Longer streams (exist, dull), flying freight (seraph exists), **golden tracks with stations** (chosen).

## Track
`track`: cat "Logistics", 1 steel and 1 plate for 2 tiles, tech "chariots" at rank 6 (60000 talents, 200 steel, 60 motors, 100 gearsets). Laid by dragging like streams, on rock and on open ground, not in water, slope up to 0.35 a tile. Tiles join by themselves: straight, curve, and a switch where three meet. Crossing four ways is a plain crossing. Streams and tracks cross only by burrow. Track on open ground carries serpents' noise only while a chariot is on it.

## Stations
`stop`, 3 by 5 tiles beside a track, one side streams in, other side streams out, holds 400. A name. Mode for each: *Load* or *Unload*, and one wanted item or anything. `beacon`: a signal lamp on a track tile that divides it into blocks. One chariot in a block.

## Chariots
Bought at a stop: 20 steel, 8 motors, 10 gearsets, 4000 talents. Wheels and horses of flame, and 1 to 4 carts behind of 200 items each (5 steel, 5 plates each). At most 16.

- **Orders**: a list of stops, each with *until full*, *until empty* or *for 5 to 120 s*. Set in the stop's or the chariot's window. It finds its way over the shortest free track, tries again every 2 s, says "No way to NAME", "Waiting for NAME", or "NAME is broken" when raiders or serpents destroyed the stop.
- 14 m/s at best, 2 m/s² to speed up, 4 to stop. A block taken ahead: it stops before it. Without beacons all joined track is one block, so one chariot is always safe.
- **Several on one track** keep a way round by themselves: each loop, and all that hangs together in loops, gets one direction, the best for the trips they make. Only dead ends and single links go both ways. If some wait for each other in a ring, one steps aside. Nobody goes up to a dead end while another one is in there.
- **The whirlwind.** Where a ring lasts for 20 s, one of it goes up and passes over the others: "there appeared a chariot of fire, and horses of fire, and parted them both asunder; and Elijah went up by a whirlwind into heaven" (2 Kings 2:11). It rises within a second, 5.5 m high, with a whirl of fire beneath, follows its own way and comes down on the first free block with room. If there is none it waits above, and gets the next one before anybody on the ground. Only one waits so in a net, and after a minute a second one, if need be. It comes down only where it can still go on to its stop. It keeps trip, load, fuel and riders. Nobody is thrown or struck by it up there. Only a true ring calls it: not a queue behind one that loads, nor one without fire or without a way. A driver's chariot stays on the track, others may pass over it.
- **How many** a net carries: as many chariots as it has blocks minus two, counting only blocks in which one has room. Then somebody arrives every few minutes at the latest. One alone can still wait for longer, where lamps stand anyhow or many share two stops. More lamps, or fewer chariots, help, and carry far more than the whirlwind does.
- No power, no fuel: it burns by itself, brightly at night.
- Two places to ride on each cart, by the foundation's seats. Anybody can take the reins of a standing one and drive it along the track by W and S. When they leave, it goes on with its orders.

**It runs you over.** A person on the track in front of a moving one is thrown aside, 12 m/s and 7 up, unhurt. "NAME was taken by NAME's chariot" if somebody drove it, else "The chariot stayed not for NAME." Someone who opted out of pranks is stepped round: they are pushed gently aside. Raiders in front take 200 damage. Serpents bite chariots on open ground: it stands and burns low for 60 s, load kept.

## Engine
`native/src/rails.rs`, `NativeRails`: graph, ways, blocks, movement, for 16 chariots with 4 carts and 6000 tiles within 0.2 ms a tick on the server. Clients get track distance and speed 5 times a second and run them on themselves, like streams.

## Balance
The bot does not use them. They must not beat streams near home: a stop's own streams limit them to 300 items a minute each side.

## Tests
Joining, curves, switches, crossings. Way finding, broken way, station removed while under way, track removed beneath it. As many chariots as blocks minus two, for an hour: on any loop, with tracks across, sidings, stations and rows, somebody arrives at least every few minutes. One more chariot or track never costs more than a third in rows, when they go anywhere. Lamps at the ends of 40 rows carry more than none. A loop with a siding: two and three chariots carry clearly more than one. A ring opens by the whirlwind, a queue does not call it. Two chariots, one loop, 10 minutes: never in the same block. Opposed on one track: they wait and say so, no overlap. Loads and unloads exactly, nothing appears or vanishes over 30 minutes. Save in the middle of a trip. Thrown and refused. Screenshots of all shapes, by day and at night.
