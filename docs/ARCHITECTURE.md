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

`Sim` holds players (`P`), moving things (`Ent`: harvester, thopter, worm, enemy, guard; see "Names in code" in `CLAUDE.md`) and campaign state. Everything a player can do goes through `request(peer, act, args)`. Everything clients learn goes through `emit(message, data, peer)`; in tests `emit` is a function that collects messages.

`Terrain`, `SpiceField` and `Factory` wrap native classes. `Factory.B` looks like a plain object, but `item`, `inv`, `out`, `active` and `prog` read from Rust. Set `recipe` and `filter` through `set_recipe` and the property, so the native side sees it.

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
| `Player` | Camera, movement and collision against the height map and tile grid. There is no physics engine. Vehicles are solved in `native/src/ride.rs`. To move one from outside, also call `ents.ride.take(pos, yaw, speed)`, or it drives back |
| `Cockpit` | The seat of every vehicle: interiors (`cab_*` models), needles, levers, gloves and the camera inside. All stand ready from the loading cover on. The hull leaves out a box (`surf_cut.gdshader`) for the cab |

## Parts and features

A feature that is more than a number or a building brings its own rules, in a `Part` (`scripts/sim/part.gd`) and not in `sim.gd`. `Sim.PARTS` maps its name to its script, `scripts/sim/parts/NAME.gd`, and `Sim._init` makes one of each. A test adds its own with `Sim.add_part`.

| Method | Called |
|---|---|
| `request(p, act, a)` | For an action `Sim.request` does not know. The first part that answers true keeps it. Check the arguments and whether `p` has fallen yourself |
| `tick(dt)` | 10 times a second, after everything else moved |
| `second()` | At the end of `Sim._second` |
| `joined(p)`, `left(p)` | After somebody came, before anything of theirs is given back |
| `heard(what, who, data)` | When something worth telling happened |
| `state()` | For `slow_state().parts`, twice a second. Empty is left out |
| `hello(p)` | For `welcome(peer).parts`, what somebody who joins must know in full |
| `keep()`, `take(d)` | What is saved, and back. `take` comes last when a world is opened, so the rest of it already stands |

**Happenings.** `Sim.happen(what, who, data)` tells every part. `who` is a player's name, or `""`. Parts record and count what they hear. No rule may hang on it.

| What | `data` | When |
|---|---|---|
| `joined` | | Somebody came |
| `built`, `removed` | type | By a player. A whole room is one `built`, of type `room` |
| `lost` | type | A building was destroyed, nobody is named |
| `rank` | level | A new rank |
| `research` | technology | |
| `sold` | talents | A player sold at the market. What the Tower of Babel sells by itself is not told |
| `raid`, `raid_won`, `raid_lost` | house, nothing, nothing | |
| `fell`, `rose` | | A player died, and stands again |
| `worm_slain` | | `who`: the last player who struck it, `""` if none did |
| `worm_ridden` | | Somebody climbed on |
| `giant_lost` | sub | Behemoth or Leviathan |
| `parry` | | |

**World rules.** `Sim.rules` is saved, and `rule [key, on]` changes it for whoever `Sim.chief()` is: the host, on a dedicated server the player there longest. `Sim.may_prank(by, on)` is the only place that decides whether one player may do something to another unasked. It honours the rule `pranks` and `P.fair`, which each player sets for themselves with `fair [on]`.

## What a client is told about machines

`active` lists the machines that work right now, `stuck` those that do not and the reason. Both are sent only when they change. The guide, the marker above a stopped machine and the machine window read them, so no view works out reasons of its own.

## Saves

`user://saves/NAME.sav`, every 3 minutes, on leaving, on quitting and when the system ends the game (Ctrl+C, service manager, logout). `Sim.to_save()` copies the world between two ticks, `scripts/saves.gd` packs it on another thread, `native/src/saves.rs` puts it on disk.

**Rule: at every moment one complete save exists.** Written beside the old one, forced onto the disk, read back, then the names are swapped. A failed write leaves the old one alone, tells the player and is tried again a minute later. Leaving with a failed save needs a second click.

| What goes wrong | What happens |
|---|---|
| Crash, kill, power cut while writing | The last save is still whole |
| File damaged (CRC-32 over everything) or gone | The newest copy that can be read is opened, and the player is told. The damaged file is set aside, not deleted |
| Player regrets something | *Load*, *Earlier*: any copy. The save it replaces is kept too |
| New version of the game | The last save of the old version is kept for good |
| Save from a newer version | Refused and left untouched |
| New expedition with a name in use | Becomes "NAME 2" |
| Two games, one save | The second is refused |
| Server started again | Goes on with the world of its `--name`. `--fresh` starts a new one |

Copies are in `user://saves/backups/NAME/TIME.sav`: the last 4, the last of each of the latest 6 hours and 7 days that were played, and up to 5 kept on purpose (`-keep`). `user://settings.cfg`, which also holds achievements, is written the same way and has a `.bak`.

What a part saves needs no new format: `Sim.FORMAT` stays, `keep` returns a dictionary, and `take` bears a missing or strange key by leaving its default. What was saved by a part this version does not have is kept and saved again.

Changing anything else that is saved: raise `Sim.FORMAT`, translate older saves in `Sim.from_save`, teach `Sim.sound` what must be there, add a test beside `test_old_save`. `tests/saves.sh` kills a real server in the middle of writing, fills its disk and takes its files away.

## Adding things

**A building**: a row in `Data.BUILDINGS`, a function with the same name in `tools/blender/eden.py`, an icon (`tools/blender/icons.py NAME`), its height in `Player.TOP`. If it does something new, a `kind` branch in `Sim` or in `native/src/factory.rs`.

**A recipe or item**: a row in `Data.RECIPES` or `Data.ITEMS`. The interface, network and saves follow.

**A feature with rules of its own**: a `Part` in `scripts/sim/parts/`, a row in `Sim.PARTS`, see "Parts and features". Something worth telling: a call to `Sim.happen` and a row in the table of happenings.

**An achievement**: a row in `Data.ACHIEVEMENTS` and a call to `Sim.ach(id, peer)` or, for local ones, `Settings.unlock(id)`.
