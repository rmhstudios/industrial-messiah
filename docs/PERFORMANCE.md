# Performance

**Rule: GDScript decides, Rust and shaders repeat.** Anything done per tile, cell, texel, item or joint is native.

| Cost | Approach |
|---|---|
| Factory tick | Rust, flat arrays, no allocation. 1500 belts and 120 smelters: 1.42 ms in GDScript, 0.062 ms in Rust |
| Belt items | Rust writes positions straight into MultiMesh buffers |
| Chariots | Rust, `rails.rs`: ways, blocks and movement about 0.06 ms a tick for 16 chariots. A search for a way may take several ticks (`STATES` each). Clients only move them. All cars, wheels and horses are written into seven MultiMesh buffers in one call |
| Machine animation | In the vertex shader, driven by an "active" value per instance. Nothing moves on the CPU |
| People | One welded mesh per type. Rust poses 16 joints each into a 48 x 128 texture, 0.03 ms for a raid |
| Pilgrims | Rust, `crowd.rs`: 240 of them, places and buffer in 0.02 ms, on every machine and never sent. One MultiMesh for each of three bodies by distance, 1478, 492 and, for shadows, 166 triangles: with all 240 in view 0.2 million at preset 2, shadows and all (`EXTRA="--preset 2 --shrines 24 --census --eye 0,34,60,0,0,-20 --fov 75"`, `vesper`). Their movements are baked into a texture while loading, 14 ms. With all else about them 0.2 ms a frame in `tests/frames.sh` |
| Capes | Rust, one list per axis so the processor does several points at once, limbs far from a row skipped, half rate beyond 10 m. 24 capes: 0.88 ms, was 2.32 |
| Vehicles, serpents | Rust, `ride.rs` and `worm.rs` |
| Lamps at night | 14 lights that move to the machines nearest to you |
| Terrain | Chunks with skirts. All 4 detail levels are built while loading, on all cores. Later only one is chosen, in Rust, and only what changes is told to the engine |
| Garden | Normals, hollows, bare ground (11 MB half floats with mips) and the hours of sun for every spot (0.5 MB) are worked out once while loading, about 1.5 s on 4 busy cores. Flowers and trees: one MultiMesh per kind and field, thinned by a setting. Trees lose leaves with the distance, see "Levels of detail" in RENDERING.md: no more triangles than with a ball on a stick for a far tree, 1.4 to 2.7 million all around at *Model detail* 1. Flow of rivers: 15 ms, once |
| Grass | The graphics card plants it (`shaders/grass.gdshader`). The processor only moves squares with one tuft per cell, all alike, to where they are needed. The shader reads height, what is left of the garden and `NativeGarden.room` (rock, buildings, trodden paths) and decides where each tuft stands, how tall it is and whether it is there. *Grass distance* takes it 2.2 times as far on Ultra at the same processor time |
| What is left of the land | Rust (`land.rs`), on the host: a twentieth of it with every tick, so each place has its turn every 2 s. What needs all of it (telling the clients, the machines, counting pilgrims, looking for streams that thorns may grow over, and a tenth of the thorns for what clears them) takes turns, too. On the largest base about 0.2 ms in the slowest of them. `test_land_speed` compares that with all of it done at once. A save takes it as it is, 64 KB, and packs it on the other thread |
| Beasts | Rust (`herd.rs`). The host moves all of them five times a second, 0.02 ms for 36. Clients play that back a quarter of a second late and pose them in the vertex shader, one MultiMesh for each kind. 30 in the picture (`tests/frames.sh --herd`): 0.10 ms a frame |
| Thorns | One row of one MultiMesh each, up to 512. A change writes that row, a blow asks the 25 tiles around you |
| Plagues | One MultiMesh each for frogs (48), locusts (900, on Potato and Low 300), bitter wood and flames. Locusts are seated once for each flower they come to, flight and wings are the vertex shader (`shaders/locusts.gdshader`). Darkness is the fog there is, blood a value in the river's shader. The nearest 8 lampstands have a light. What sits still is not asked every frame: a frog that does not hop only breathes, twelve times a second, and flames are drawn again when one is lit or goes out. Frogs, flames and wood keep their place in the MultiMesh as long as they are drawn (`PlagueView.Places`), or the motion of one picture would be a leap from another's place |
| What is left of the garden | Rust, goes after the land every 0.7 s, an eighth of it per frame. Which fields belong on screen is Rust too: 3.6 ms at worst before |
| Loose leaves | Rust, up to 1100 of them, 0.012 ms a frame |
| Moving water | Rust, 320 x 320 cells round the viewer, but only blocks of 16 x 16 with something going on in them. It runs beside the game on the other cores and is shown one picture later. After building, only the tiles that changed are worked out again |
| Under water | Above it one comparison and a look at who swims, 0.02 ms (`depths` in `tests/frames.sh`). Below, one more sheet, no pass of its own: the haze is the fog that is there anyway |
| What others move | Rust, `track.rs`: plays back everybody's positions at the pace of their own clock. 1.6 us each before, now 0.2 |
| Raiders | Rust, all at once (`foes.rs`): whom they see, what they burn, how they get round things and keep apart. Script only lands their blows. 60 of them: 4.5 ms a tick before, now 0.18 |
| Finding buildings | `Factory.of("pad")` hands out a kept list by kind or type, `fac.worn` and `fac.struck` what is damaged. Never go through `machines` to look for a few of them |
| Reactive ground | A window that wraps around the camera, in tiles. Only touched tiles are uploaded, at most 6 per frame |
| Buildings | Placing or removing one edits one entry of one MultiMesh. Neighbours change only when their shape does |
| Lights, beams, dust | Made once, then reused |
| Collision | Height map, walls on the tile grid, and buildings as columns of 12.5 cm in Rust (`NativeSolid`), made behind the loading cover. The physics server is switched off |
| Materials | Two packed textures, read once per axis that faces the camera. Plus one read for broad patches and two for close detail, only where it shows. With strokes on the world one more for each side that faces you, two where one size of dab gives way to the next, about a third of the picture |
| Textures | 77 MB: concrete, rock, cliff, sand and hide at 2048, the rest at 1024 or mixed. `strokes` adds 5.6 MB. *Texture detail: Half* leaves out the biggest level, 18 MB |
| Interface | Readouts update at 2 Hz. Windows are filled 2 ms per frame, the big ones are kept and shown again |
| Saving | Only a copy is made between two ticks, 1.8 ms for 2300 buildings, was 6. Rust hands over all belts and machines in one call, the rest of a building's row is kept and replaced only after a change (`Factory.capture`). Unpacking, packing and writing happen on another thread |

## No hitches

**Rule: nothing is made, loaded or compiled for the first time during play.** `Warm` shows every model, effect, window and letter once behind the loading cover. A new model or effect in the usual folders is covered by itself, a new big window goes into `Warm.TABS`. The window of a `Feature` is shown by itself, everything else it needs in `Feature.warm`. Builds carry compiled shaders (`shader_baker` in `export_presets.cfg`). **Export with `tools/export.sh` only.** A second export in the same folder leaves our shaders out, because Godot takes the materials from `.godot/exported` and does not look at them again.

**Every shader needs a saved material in `shaders/ready/`.** Export compiles the shaders of saved materials only, and this game makes its materials in code. Up to 0.4.12 nobody noticed: each download left 38 to 70 shaders to the player's computer, which compiled them on all cores a moment after the menu came up, and again after every update. The title froze, worst on a Mac. `tools/ready.sh` writes the materials, for plain and particle materials too. Run it after adding a shader or a new kind of `StandardMaterial3D` or `ParticleProcessMaterial`. `tools/check.sh` names a shader that has none, CI counts the shaders in every build (`tools/ci/pck.py`), and `tools/ci/fresh.sh BUILD` starts one with nothing stored and fails if anything was left out. Run that by hand after `tools/ready.sh`. What a model file calls a material is compiled as well and never drawn, so each `.glb.import` names an import script that takes it away, `scripts/plain_import.gd` or one that extends it. `tools/check.sh` looks. A shader put together in code (`Shader.code`) never reaches a build compiled: give it a file and a `#define`, as `shaders/arms.gdshader` has.

**What the game takes over time:** `--watch 4` prints frames, the worst one, memory, nodes and what became more. `--blind` leaves out the 3D picture, so a slow machine gets through thousands of frames.

`tests/frames.sh` finds what is left: it flies over a base of 2300 buildings, builds, demolishes, opens windows and saves, then prints each part's average, 99 %, 99.9 % and worst time and the slowest frames with their causes. Add `Probe.lap("name")` after new work.

`tests/frames.sh --deck` puts a Behemoth on its way under that flight, with 60 pieces and seven people walking about on its deck.

`tests/frames.sh --flood x` lets the water rise under it, with rain and the ark: 99.9 % of the frames under 15 ms, the worst 18.6. Without a flood its feature returns after a few comparisons, and the same flight takes no longer than before there was one.

`tests/frames.sh --lay` does the same with a tablet of 1024 pieces, a closed hall full of shelves among them: it hangs for five seconds and moves on by a tile every five frames, is laid and taken back. 99.9 % of the frames take 12.1 ms at most, 8.8 ms without it. That is the time of the scripts without drawing, and on free ground. `--hole` leaves a stream in the hall, so that it cannot be closed and 291 pieces are left out. The run fails when not all that can stand was laid, or not all of it taken back. Hanging it asks about 96 pieces a frame or for 1.5 ms (`SLICE`, `SLICE_US`). The host asks about 256 a tick and builds 64 (`Data.TABLET.ask`, `tick`). Asked in one go, a full one stopped the host's picture for 18 ms. A tick also stops asking after 4 ms (`patience`). `Factory.indoors` remembers its answer for the whole room, open or closed: a large hall that one stream kept open took 100 ms before.

| Script time, 4-core cloud machine | 0.1.0 | 0.2.0 |
|---|---|---|
| Average frame | 1.73 ms | 0.51 ms |
| Slowest 1 % | 9.1 ms | 1.5 ms |
| Opening the market | 41 ms | 0.5 ms |
| Opening research, build, map | 28, 24, 13.5 ms | under 0.2 ms |
| Crossing open ground on foot | 6.9 ms | 0.8 ms |

Since then people got capes, more joints in view and first person hands. In a battle over the same base the typical frame is 2.6 ms, the average 4 to 6 ms, most of it people. The slowest is 13 ms: a save, a newly opened window and a new goal in one frame.

Still there: 3 to 4 ms when the deeds open for the first time.

**The menu is one painting and costs one full-screen shader.** 3D is off (`Viewport.disable_3d`), no world exists. Started with an empty disk cache it is up after 2.5 s on four slow cores, and no picture takes longer than 0.09 s while `Ahead` reads the game behind it. A world made from there comes up in steps, 3D stays off until it stands.

The menu is held at 60 pictures a second, a window in the background at 15 (`Settings._cap`). Dynamic resolution looks at graphics time, not frame time (Apple's driver does not tell it: `Settings.felt` then takes a frame that arrives in time for a good one), has few steps and takes them rarely, because every change of size costs a frame itself. `rendering/driver/threads/thread_model` stays at Safe: Godot marks the separate thread as experimental, and it has open crash reports with particles and window resizing.

## The automatic preset

A new player starts with it, and so does everybody who never touched the preset. Up to 0.4.15 only the kind of card was looked at, so the strongest Apple chip started on *Low*.

1. The first start guesses from the name of the card (`Settings.guess`).
2. Behind the loading cover `Warm._try` times 14 pictures of the real world and takes the one in the middle. With a quarter of the time to spare for the next better preset it is switched on and timed as well, up to five times. What did not hold is remembered with the name of the card and tried again every sixth start.
3. In play the render scale moves in steps between 50 and 100 %, whatever the preset says, so that time left over becomes sharpness.
4. Whoever played below that for more than half of the time starts one preset lower next time.

It aims at the rate of the screen, 60 to 120. Apple's driver does not say how long the chip took, so there the pictures are timed without waiting for the screen. Ray tracing is never switched on by itself. A line `CARD` in the log says what was measured. Anything changed by hand ends it, *Automatic* on the settings page brings it back.

## The engine

Measured with a layer under Vulkan that lets the driver drop all drawing, so that only the processor's part is left: the benchmark at High, about 2000 draw calls at that time, one slow cloud core. The picture `hub` has 3600 today.

| Part of a frame | ms |
|---|---|
| Engine: draw lists, shadows included | 1.4 |
| Engine: handing the picture over | 0.65 |
| Engine: sorting, culling, particles, the rest | 1.2 |
| Game: scripts | 2.1 |
| Game: Rust | 0.7 |

- **Our own build of Godot is not faster** than the official one, function for function. So the engine is not forked. What helps is giving it less to do: fewer nodes, fewer draw calls, nothing told twice.
- **A thread of its own for drawing** (`--render-thread separate`) brings 20 to 30 % more pictures where the processor is the limit. Godot calls it experimental and it has open crash reports, so it is off. Who wants to try it starts the game with that flag.
- The benchmark takes `--plain`: without it the game asks for the times of every picture and waits for the answer. `--census` counts draw calls and triangles by kind of thing.
- GitHub's Macs are virtual and swing by a third from run to run. They only show that shadows cost most.

## Settings that matter most

Render scale with FSR 1, then shadows, volumetric haze, global illumination, sand detail. *Dynamic resolution* (always on with the automatic preset) holds a target frame rate by lowering render scale. *Potato* turns off everything optional and halves draw distance.

*Frame generation* shows 2 to 4 pictures for each drawn one, see docs/rendering/frames.md. Only limited by the processor (no graphics work, 320x180, High): 211 pictures a second without, 355 at 2x, 482 at 4x.

## Measuring

*Show performance* in settings prints frame, script and simulation time, draws and triangles. The staged scenes print the same for a fixed view:

```bash
tools/shot.sh /tmp/out 960x540 hub factory
```

`EXTRA="--census"` adds where the triangles come from: what is seen, what goes into shadow maps, the plants by kind, and the shadows of each group, found by hiding it. **Most triangles are shadows**, because every shadow map draws its casters again:

| Scene | Before | Now |
|---|---|---|
| A pilgrim in the lilies | 4.5 M | 1.5 M |
| Harvester at work | 5.1 M | 2.2 M |

The engine counts a MultiMesh whose mesh has steps of its own for far away as one piece, so take those out with `Mats.plainer(mesh, 0.0)` before you believe a number.

What made the difference: people are sorted into four batches by distance (`Figures.PLAIN`, `NativeFigures.watch`), the last of which is plain and only casts shadows, and trees cast the shadow of their far shape (`Garden.LAYERS`, `SHADE`). `Mats.plainer` makes the simpler meshes from what the import already worked out. Models are imported without shadow twins (`meshes/create_shadow_meshes`): Godot draws those only for materials that move no corner, ours all do, and they took up a third of the memory for models. A batch always draws its most detailed mesh, so anything with many triangles that stands in a crowd needs this.

A building has eleven materials on average, and its shadow none. `tools/shade_import.gd` joins all of a part that moves alike into one mesh while it is imported, and `BuildView` lets only that one cast. So a new building or trim gets this script as `import_script/path` in its `.import` file. In a large base that is a third of all draw calls.

The rules alone, in a late game with 2200 buildings and a raid of 60, part by part:

```bash
godot --headless --path . -s tests/late.gd
```

A tick took 6.8 ms on average and 85 at worst before raiders moved to Rust and buildings got lists, now 1.4 and, at the worst, 11 to 16.

For numbers to compare, the benchmark flies one lap over a full base with a battle in it:

```bash
tools/bench.sh 3 1920x1080 --set-rt 3
```

It prints average and 1 % low frame rate and the processor, graphics and simulation time. The first number is the graphics preset, 0 Potato to 4 Ultra.

Frame rates on real graphics cards have not been measured yet.
