# Architecture

One process can be server, client or both. The rules never know which.

```
 input -> Player ----- send_state (30 Hz, unreliable) ----.
          HUD    ----- request(action, args) -----------.  |
                                                         v  v
                                                    Net (transport)
                                                         |
                                     Sim.tick() at 10 Hz (server only)
                                     Terrain  Spice  Factory   <- thin GDScript over Rust
                                                         |
          people 30 Hz, others 10 Hz, belts 5 Hz, state 2 Hz, events as they happen
                                                         v
 World._on(message) -> BuildView  EntView  TerrainView  Fx  Sfx  HUD
```

**Single player is a host with no open port.** The host's own client receives the same messages by direct call that others get over the wire, so there is one code path to test.

## Simulation (`scripts/sim`)

`Sim` holds players (`P`), moving things (`Ent`: harvester, thopter, worm, enemy, guard) and campaign state. Everything a player can do goes through `request(peer, act, args)`. Everything clients learn goes through `emit(message, data, peer)`; in tests `emit` is a function that collects messages.

`Terrain`, `SpiceField` and `Factory` wrap native classes. `Factory.B` looks like a plain object, but `item`, `inv`, `out`, `active` and `prog` read from Rust. Set `recipe` and `filter` through `set_recipe` and the property, so the native side sees it.

## Client (`scripts/client`)

`World` is created when `welcome` arrives. It rebuilds terrain from the seed (nothing is downloaded), loads the building list into its own un-ticked `Factory`, and then only applies changes. Clients can therefore answer "can I build here?" instantly, and the server still decides.

| View | Job |
|---|---|
| `TerrainView` | Chunked terrain with distance levels, spice tint map, the reactive sand window |
| `BuildView` | One MultiMesh per model part and 32-tile cell, belt items drawn from Rust |
| `EntView` | Interpolates snapshots, animates vehicles, worms, people |
| `Figures` | Posed people. Rust writes joints to a texture, a shader bends one welded mesh |
| `Fx`, `Sfx` | Pooled dust, sparks, beams, sound |
| `SkyView` | Sun, moons, haze, day cycle. The only place that decides light colours |
| `Player` | Camera, movement and collision against the height map and tile grid. There is no physics engine |

## Adding things

**A building**: a row in `Data.BUILDINGS`, a function with the same name in `tools/blender/models.py`, an icon (`tools/blender/icons.py NAME`), its height in `Player.TOP`. If it does something new, a `kind` branch in `Sim` or in `native/src/factory.rs`.

**A recipe or item**: a row in `Data.RECIPES` or `Data.ITEMS`. The interface, network and saves follow.

**An achievement**: a row in `Data.ACHIEVEMENTS` and a call to `Sim.ach(id, peer)` or, for local ones, `Settings.unlock(id)`.
