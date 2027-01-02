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
 World.on_message(message) -> BuildView  EntView  TerrainView  Fx  Sfx  HUD
```

**Single player is a host with no open port.** The host's own client receives the same messages by direct call that others get over the wire, so there is one code path to test.

## Folders

| Path | What |
|---|---|
| `scripts/data.gd` | Numbers and names |
| `scripts/sim/` | The rules. No nodes, no rendering, no input. Runs on the server |
| `scripts/sim/core/` | The rules of `Sim` by subject, see [simulation](architecture/simulation.md) |
| `scripts/client/` | Everything visible |
| `scripts/` | The autoloads around both: network, saves, online, updates, console |
| `native/src/` | Rust, for what runs per tile, cell, texel or joint |
| `shaders/` | Godot shaders |
| `tools/` | Builds models, sounds and textures, checks and exports |
| `tests/` | The test suites |

## Sim, parts, features

`Sim` is the shared world and its rules. A larger feature has its rules in a `Part` (`scripts/sim/parts/`, listed in `Sim.PARTS`) and what is seen of it in a `Feature` (`scripts/client/features/`, listed in `World.FEATURES`), under the same name. See [parts and features](architecture/parts.md).

## A request and a message

1. A client asks with `Net.send(action, args)`. The host calls its own `Sim`, a guest sends it over the line.
2. `Sim.request` does it, or the first part whose `request` answers true.
3. The rules tell with `emit(message, data, peer)`. `Net` carries it to the clients, the host's own included.
4. `World.on_message` takes it, or the first feature whose `on` answers true.

Movement goes its own way, see [who decides](networking/trust.md).

Where to read on: [README.md](README.md) says which file to read when.
