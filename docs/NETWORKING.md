# Networking

ENet over UDP 24545. Server authoritative, up to 8 players. Movement is trusted to the client (this is a co-op game), everything else is validated.

| Direction | What | Rate | Channel |
|---|---|---|---|
| client to server | `send_state`: position, view, pose, flags, driven vehicle | 15 Hz | unreliable ordered |
| client to server | `request(action, args)` | on use | reliable |
| server to client | entities and players | 10 Hz | unreliable, zstd |
| server to client | belt items, packed by Rust | 5 Hz | unreliable, zstd |
| server to client | `state`: storage, prices, power, players | 2 Hz | reliable |
| server to client | buildings, effects, toasts, spice changes | when they happen | reliable |

**Joining** sends the seed, the building list and compressed spice amounts. Terrain is rebuilt from the seed on every machine, so it must stay deterministic: no platform dependent maths in `native/src/terrain.rs` or `noise.rs`.

**Belts** are simulated only on the server. Clients get each belt's items and move them forward between updates.

**Discovery**: the host broadcasts on UDP 24546 every 2 seconds. **UPnP** is optional and off by default.

**Saves** are `user://saves/NAME.sav`: a magic number, a size and a zstd block of `Sim.to_save()`. They are written to a temporary file and renamed, so a crash cannot leave half a save. Autosave is every 3 minutes and on exit.

`tests/net.sh` runs a server and 8 clients that build, fight and chat, then checks that all worlds are identical.
