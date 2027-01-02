# Simulation and client

## Simulation (`scripts/sim`)

`Sim` holds players (`P`), moving things (`Ent`: harvester, thopter, worm, enemy, guard; see "Names in code and names on screen" in `CLAUDE.md`) and campaign state. Everything a player can do goes through `request(peer, act, args)`. Everything clients learn goes through `emit(message, data, peer)`; in tests `emit` is a function that collects messages.

The rules stand by subject in `scripts/sim/core`, one helper of the world each, reached as `s.subject.thing()`: `s.economy.pay(...)`, `s.crawlers.giant("behemoth")`, `s.seats.hold(p, id, seat)`. What needs no world is static on the class, such as `SimFight.struck` and `SimSaveClean.cleaned`. `sim.gd` keeps the shared state, which the helpers read and write through their `sim`, and what is of the whole: `request`, `tick`, `emit`, `toast`, `spawn`, `join` and `leave`, the parts, the weather, `to_save` and `from_save`. A helper keeps no state that is saved. `Sim.P` and `Sim.Ent` are `core/player_state.gd` and `core/ent.gd`. A new helper gets a `var` in `sim.gd` and a line in `Sim.forget`.

`Terrain`, `SpiceField` and `Factory` wrap native classes. `Factory.B` looks like a plain object, but `item`, `inv`, `out`, `active` and `prog` read from Rust. Set `recipe` and `filter` through `set_recipe` and the property, so the native side sees it.

`Factory.hinder(id, cause, factor)` slows a single building or stream tile, 1.0 lets it go again. Several causes may hold the same one, the slowest counts. Use it for anything that slows one thing and not all of a kind: thorns do. A chariot stop loads and unloads at that pace too, tracks and lamps have none. What it held is forgotten with the building. Clients have to hear of it in a message of yours and call `w.builds.hinder` with the same cause and factor: between two reports the view of the goods goes on by the host's rule, and with another pace goods vanish and pop up on a full stream. Send word of a full stop (factor 0) no later than the stop itself.

`NativeLand` knows how much life is left in every 8 m of the land. The host's (`sim.parts.land.nat`) is the one that counts: a twentieth of it moves on with every tick, machines are told what they stand on (`feel`), and only what changed is sent. A client has a copy (`w.feature("land").nat`), and the garden you see goes after that copy (`Garden.follow`) a little at a time. It never works out for itself what withers. To ask about a place: `sim.parts.land.at(p)`, in a test hold it with `fix(0.0)` and let it go with `fix(-1.0)`.

Walls, floors and roofs live beside the tiles, in `Factory.shell`: one entry per tile and slot (floor, roof, west edge, north edge), so a machine and the room round it share a tile. `Factory.indoors` flood-fills from a tile, `Factory.kit` lists the pieces of a ready-made room. `Sim.ruins` remembers what was broken until someone mends it. Worlds from before 0.3 keep their hub, which counts as home.

## Client (`scripts/client`)

`World` is created when `welcome` arrives. It rebuilds terrain from the seed (nothing is downloaded), loads the building list into its own un-ticked `Factory`, and then only applies changes. Clients can therefore answer "can I build here?" instantly, and the server still decides.

| View | Job |
|---|---|
| `TerrainView` | Chunked terrain with distance levels, manna tint map, the window of footprints and tracks |
| `Garden` | Grass, flowers, trees, rivers, loose leaves. `shake` for anything that hits the ground |
| `BuildView` | One MultiMesh per model part and 32-tile cell, belt items drawn from Rust |
| `EntView` | Interpolates snapshots, animates vehicles, serpents (`native/src/worm.rs`), people |
| `Figures` | Posed people. Rust writes joints to a texture, a shader bends one welded mesh. Capes are cloth in `native/src/cloth.rs` |
| `Fx`, `Sfx` | Pooled dust, sparks, beams, sound |
| `SkyView` | Sun, moons, haze, day cycle. The only place that decides light colours |
| `Player` | Camera, movement and collision against the height map, the walls of rooms and the shapes of buildings, each subject in a part of its own in `scripts/client/player/`. There is no physics engine. Vehicles are solved in `native/src/ride.rs`. To move one from outside, also call `ents.ride.take(pos, yaw, speed)`, or it drives back |
| `Solid` | What of a building is in the way, see "Buildings are solid where their models are" in `docs/architecture/solid-buildings.md` |
| `SkyEye` | The free camera, one for looking from above, carving and laying tablets. The body stays, the pointer is free. Whatever asks what is pointed at takes `Player.sky.ray()`, never the middle of the camera. A feature that wants the view from above calls `sky.show(true)`, see `Tablets._rise` |
| `AreaFrame` | The frame around tiles that is drawn from above, for tablets and for taking down an area. `follow` says when it lies around something else |
| `Cockpit` | The seat of every vehicle: interiors (`cab_*` models), needles, levers, gloves and the camera inside. All stand ready from the loading cover on. The hull leaves out a box (`surf_cut.gdshader`) for the cab |

## What a client is told about machines

`active` lists the machines that work right now, `stuck` those that do not and the reason. Both are sent only when they change. The guide, the marker above a stopped machine and the machine window read them, so no view works out reasons of its own.
