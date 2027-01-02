# Passing over into another world

When the ark lands the whole crew goes over into a new `Sim`, on the lines that are open. `Net.host` would call `stop`, and that closes them. Nobody joins again and nobody sees a menu.

1. **The land comes first.** `ark_shut` tells its seed 70 s ahead. A native thread makes it on one core (`NativeTerrain::begin`), and `Terrain.of` fetches it. Not the `WorkerThreadPool`: native classes may only be touched on the main thread.
2. **Hush.** With the landing `Sim.hush` is true for `FLOOD.hush` seconds, 3 of them, whatever `--flood-pace` says. The host sends one last `state` and then nothing by itself: no snapshots, `me`, `swift`, `ears` or spice. So no packet of the old world is under way any more when the new one begins. Requests are still done and answered, and people go on talking. A guest who knows of the landing does not count the silence (`Net.quiet`).
3. **`Net.pass_on(Sim.heir)`** takes everybody over: name, id, number of requests, looks. Each gets a second `welcome` with `over`, the host's own client last. Then the save is written, under the name it always had, also while the host's own world is still being made. There was one when the door shut as well (`Sim.due`), so a crash never costs more than what happened since.
4. **Deaf.** A guest who has not yet heard of it still asks for things in the old world. Until their `here` names the new seed, the host counts their requests, so that `Net.sent` stays right, and does none of them. It ignores their movement too, and sends them no snapshots, because a `welcome` that got lost once arrives after those. Movement whose clock is not past the one in `here` is dropped as well: it travels on another channel and may come late. That clock goes on from world to world (`Player.clock`).
5. **The client** (`_cross` in `main.gd`) says `here`, covers the screen with `Crossing`, frees the old `World` at once and builds the next in steps, as after the menu. If another `welcome` arrives before that one stands, it begins again.

What `Net` keeps about a line goes into `Net._lose`, `Net.stop` and `pass_on`, all three. What a view keeps outside its `World` (a `static var`, an autoload) has to be of no world, or be keyed by its seed.

Whoever joins during the hush gets the old world and seconds later the new one. Whoever drops out comes back into whichever there is, under their own name: `Flood.heir` copies `salt` and `folk`, but not `stays`: in the new garden nobody has built anything yet. On a dedicated server with nobody on it the flood stands still like everything else.
