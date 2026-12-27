# 16. Chariots of Fire

**Goal.** Freight over distance, and something large on rails that does not stop for your friends. (2 Kings 2:11)

**Approaches.** Longer streams (exist, dull), flying freight (seraph exists), **golden tracks with stations** (chosen).

## Track
`track`: cat "Logistics", 1 steel and 1 plate for 2 tiles, tech "chariots" at rank 6 (60000 talents, 200 steel, 60 motors, 100 gearsets). Laid by dragging like streams, on rock and on open ground, not in water, slope up to 0.35 a tile. Tiles join by themselves: straight, curve, and a switch where three meet. Crossing four ways is a plain crossing. Streams and tracks cross only by burrow. Track on open ground carries serpents' noise only while a chariot is on it.

## Stations
`stop`, 3 by 5 tiles beside a track, one side streams in, other side streams out, holds 400. A name. Mode for each: *Load* or *Unload*, and one wanted item or anything. `beacon`: a signal lamp on a track tile that divides it into blocks. One chariot in a block.

## Chariots
Bought at a stop: 20 steel, 8 motors, 10 gearsets, 4000 talents. Wheels and horses of flame, and 1 to 4 carts behind of 200 items each (5 steel, 5 plates each). At most 16.

- **Orders**: a list of stops, each with *until full*, *until empty* or *for 5 to 120 s*. Set in the stop's or the chariot's window. It finds its way over the shortest free track, tries again every 2 s, says "No way to NAME" or "Waiting for NAME".
- 14 m/s at best, 2 m/s² to speed up, 4 to stop. A block taken ahead: it stops before it. Without beacons all joined track is one block, so one chariot is always safe.
- **Several on one track** keep a way round by themselves: each loop, and all that hangs together in loops, gets one direction, the best for the trips they make. A siding goes the same way as the main track beside it, for against each other the two would be a small ring of their own. Only dead ends and single links go both ways. While blocks are few, nobody goes against the way but on the last stretch to its stop, when nobody else is there. Where there are five blocks for each chariot and more, anybody may wherever no other one is or is about to be, so lamps at the ends of the rows pay. On a wide net, with twelve or more tracks side by side and three of them for every two chariots, that holds with fewer blocks as well: there each may also leave its row as it came, and nobody stops on the track that all share. A block round a switch in which nobody fits is only entered when the next one is free too. If some wait for each other in a ring, one steps aside. A loop carries as many chariots as it has blocks minus two, counting only blocks in which one has room on some way through: the short ones round a switch hold nobody, however many tiles they have. With tracks across, a lamp in the middle of each one is needed for that. Without it, or with five and more close together, one can still wait minutes for another. It then says "Waiting for NAME", and more lamps, or fewer chariots, help.
- No power, no fuel: it burns by itself, brightly at night.
- Two places to ride on each cart, by the foundation's seats. Anybody can take the reins of a standing one and drive it along the track by W and S. When they leave, it goes on with its orders.

**It runs you over.** A person on the track in front of a moving one is thrown aside, 12 m/s and 7 up, unhurt. "NAME was taken by NAME's chariot" if somebody drove it, else "The chariot stayed not for NAME." Someone who opted out of pranks is stepped round: they are pushed gently aside. Raiders in front take 200 damage. Serpents bite chariots on open ground: it stands and burns low for 60 s, load kept.

## Engine
`native/src/rails.rs`, `NativeRails`: graph, ways, blocks, movement, for 16 chariots with 4 carts and 6000 tiles within 0.2 ms a tick on the server. Clients get track distance and speed 5 times a second and run them on themselves, like streams.

## Balance
The bot does not use them. They must not beat streams near home: a stop's own streams limit them to 300 items a minute each side.

## Tests
Joining, curves, switches, crossings. Way finding, broken way, station removed while under way, track removed beneath it. As many chariots as blocks minus two, for an hour: on any loop, and with a stop on one or two sidings, lamps at the points or three tiles off them, nobody goes 5 minutes without an arrival. A loop with a siding: two and three chariots carry clearly more than one. Lamps at the ends of 40 rows carry more than none, wherever they stand in the first five tiles, also without any others in the rows: at least 300 arrivals an hour with 16 chariots, and nobody goes 10 minutes without one. Two chariots, one loop, 10 minutes: never in the same block. Opposed on one track: they wait and say so, no overlap. Loads and unloads exactly, nothing appears or vanishes over 30 minutes. Save in the middle of a trip. Thrown and refused. Screenshots of all shapes, by day and at night.
