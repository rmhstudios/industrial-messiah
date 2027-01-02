# Rendering

Forward+ on Vulkan (Metal on Mac). `SkyView` sets light and haze, all other code reads it.

## The painter

`shaders/post.gdshader`, a full-screen pass after everything else: strokes along the shapes, thin plum lines from depth and normals, softened colour, paper. *Painting* in the settings scales it. *Paint texture* says where the patterned part comes from: dabs, relief, canvas and chalk.

- **Off:** nowhere. Colours and lines stay. The normal choice on every preset: strokes on everything are a restless picture
- **Screen:** this pass lays it over the whole picture. Whatever hides behind a stroke need not be drawn finely
- **World:** the pass leaves it out, and surface shaders show strokes of their own, as strong as the global `strokes` says (0 to 1, set in `Settings.apply`).

**The picture holds still.** Players got headaches from it. While nothing moves, no pixel changes: the pen has one even line with no wobble, there is no film grain that changes from picture to picture, and no drawing changes in steps of its own. Far things are only a few pixels wide, so there anything of that kind flips whole houses on and off. Judge a change to `ink.gdshader` or `post.gdshader` with `--shot clear --still 8 --walk 8`, never by one picture. `test_calm` keeps the clock out of both.

**With *Screen*, dabs still keep to the world.** `Daubs` (`scripts/client/daubs.gd`, `shaders/daubs.glsl`) remembers for every dab the place in the world it was set down on, and says each picture where that is seen now. So strokes stay on the ground, a wall or a passing harvester while you walk, and near ones go by faster than far ones.

- Dabs keep their size on the screen. Where they drift apart a new one grows in between, where two share a tile the younger shrinks away
- What moves by itself takes its dabs along, by the motion the engine notes for upscaling. The sky only turns
- A dab whose place is hidden by now lets go. Depth is compared with everything around the place, or waving grass would shake them all off
- It runs right after the world is drawn, before `post.gdshader`, on whatever camera is looked through (`World.drift` puts it there, for *Screen* only). Without it (the mirror) dabs lie on a grid that turns with the view
- Nothing else in the painter may be fixed to the screen: specks belong to a dab (`grit`), only the rim and the finest noise are the lens

**Strokes on the world.** `shaders/strokes.gdshaderinc`, for when `paint` in the finish is 0: solid things, ground, cliffs, sky, pilgrims and bark carry the dabs themselves. The global `strokes` (0 off, 1 full) switches it, one question per pixel when off. Everything comes from `assets/textures/strokes.png`: tone and warmth of each dab colour the surface, the slope of its bristles goes into the normal, so the sun lights them.

- **Where a dab lies** is worked out from the thing as it was made (`op` in `surf.gdshaderinc`), so paint stays on a limb that moves. The ground takes metres of the world, the sky a ball round the viewer seen from three sides, which has no seam and no pole. Never use the place on the screen.
- **How large it is** follows the distance over `PROJECTION_MATRIX[1][1]`, not the pixels, so render scale does not change the picture. Sizes are powers of two, and where one gives way to the next each dab comes in on its own. Every size has its own offset, or the change would look like a zoom. The lens counts as it is at rest: speed and blows widen the view for a moment, and `World._lens` takes that out again (`strokes_lens`), or dabs would change all over the picture with every sprint. The sky gets the same lens, so its dabs are as large as those on the ground at any field of view.
- **What holds back:** white things take less tone, or they look dirty. People get dabs half as large, faces and hands a quarter of the strength (`keen`). `ROUGHNESS` stays as it is, it tells the pen what grows. The slope in the picture ends at a value that the pen does not take for a fold: whoever raises `rise` looks at the outlines.

## Ground

`shaders/sand.gdshader`. Meadow colours, manna tint and depletion from a 256 x 256 map. Footprints, tracks and craters come from `NativeSand`: a wrapping height window around the camera. Red is depth, green is loose ground that catches light. Prints fill in with wind, faster in storms.

## Plants, leaves, water

See "Garden" in `docs/ART_GUIDE.md`. All movement is in the vertex shaders. The processor only moves loose leaves and the water near the viewer. For that see "Moving water" there: a shallow water simulation in Rust, 320 x 320 cells of 12.5 cm, read by the shaders as one small texture.

**Thick grass, flowers and full trees stand around `World.middle()`**, not around the camera: from behind that is you. The shaders read it as the global `middle`. A change from your own eyes to the view from behind therefore plants nothing anew. `Player._away` lets the camera go 60 m off, `Garden.BACK` allows for that.

## Levels of detail

**Nothing is swapped for something else, and nothing shrinks away to make room for it.** A tree used to be 30,000 triangles up close and a ball on a stick from 16 to 100 m on, and where one gave way to the other both changed their size before your eyes.

- **Trees lose leaves, one at a time.** Every leaf has a rank. The vertex shader (`levels.gdshaderinc`) works out from the distance of each tree to the camera how many of them it shows, and makes those that stay larger, so that the crown is as full as before. At twice the distance it is a quarter of them: as many on each spot of the picture as up close. At any moment a few are on their way out, each a pixel or two in size.
- **Meshes only save work.** `native/src/levels.rs` gives the leaves their ranks, spread evenly and from the outside in, and makes eight meshes that hold fewer and fewer. A field of trees gets the plainest one that still holds everything its nearest tree shows (`NativeGarden.step`), so going from one to the next changes no pixel. Leaves become two triangles instead of four, bark and the body of a cypress lose corners below the size of a pixel.
- **Three layers of fields** (`Garden.LAYERS`, `NEXT`), small ones close by, draw the same trees. Which of them draws a tree is decided by its distance alone, and it looks the same in each.
- **Flowers and tufts of grass do the same**, flowers by the head with all that hangs on it, tufts by the blade. What stays gets wider and no taller. Numbers for each kind: `Levels.KINDS`.
- **Where plants end altogether**, each goes at a distance of its own (`shown` in `levels.gdshaderinc`), so that no ring of them comes or goes round whoever walks.
- **`Levels.reach`** says how much further than usual all this happens: *Model detail* (its root, so that low settings keep their trees), a long lens, a tall picture.
- The plain shapes (`olivefar` and so on) only cast shadows.
- **Where there are two models, the plain one waits until nobody can tell them apart** (`NAME_far`: forts, camps, keeps, diggings, captains, serpents), about 300 m. Give its metres to `Levels.between` or ask `Levels.plain`: both go along with the lens, so nobody sees it through a spyglass.
- **People** have five meshes, each used from where it is a pixel and a half off (`Figures.PLAIN`, `UNTIL`).
- **The ground** is changed chunk by chunk from where the surface would be three pixels off at most. `NativeTerrain.relief` measures that, so cliffs stay whole for far longer than meadows.
- **Stones** lie in the order of their size, and the small ones are left out first (`TerrainView._stones`).

`tools/levels.sh OUT.png olive,cypress 60,120,300` lays plants out at each distance, above with every leaf and below as the game draws them, and says how much differs. For something with a `_far` model, `forts/pison_wall`, it shows that one below: look there before you choose a distance. `tools/shot.sh OUT 960x540 levels` with `EXTRA="--trees olive --dists 200,60"` shows one in the garden. `test_levels_of_plants` walks about and asks whether a mesh ever lacks something.

## The time of year

The global `season` holds a weight for spring, summer, autumn and winter. All zero draws the garden as it always was. `World.season_look` sets it, and with it the sky and sun (`SkyView.season`), the falling leaves (`NativeLeaves.season`), petals and flakes in the air, and what rays bounce off the ground (not on a Mac). Shaders include `season.gdshaderinc`, ask `year_at(x)`, which is zero in the caverns, and leave everything alone without a season. Snow lies in `sand.gdshader` on what is flat, above the water, thinner where people walked and where manna lies. `--shot seasons` shows all of it.

## Under water

`Depths` (`scripts/client/depths.gd`) asks one thing: does the camera lie lower than `garden.level`, and the land lower than the camera? So lakes, rivers, the flood and every kind of camera are covered, a dug gallery is not, and nobody has to report going in or out. Everything else hangs on its `under`, 0 to 1 in 0.12 s. At 0 it draws, plays and sets nothing.

- **The haze is the fog of the engine.** Open water is one flat sheet that nobody sees through, so whatever is visible from below is in the water, and no pixel has to ask on which side it lies. `SkyView.sink` mixes it over the air of the moment and gives that back exactly. Rays and the pen know fog already.
- **The surface from below** is a second sheet, `under.gdshader`, drawn only while the eye is under: the sky in a round window straight above, a dark mirror outside. It shares its strokes with `river.gdshader` through `current.gdshaderinc`. Its normal points up, or ray tracing would light it as a ceiling.
- **Shaders read the global `sunk`** (how far, height of the surface, light coming down): the net of light on the bed in `sand.gdshader`, no streaks of rain, specks instead of dust. The shafts of light are in `post.gdshader`, so without post-processing they are missing. The haze is not.
- **Who is below, seen from above**, is a shade painted by `river.gdshader` (`diver`, up to 16 people), because the water itself is opaque.
- **The parted river** is a hole and a ring. The plane of the river gets a rectangular hole, eight triangles made anew while it opens (`WonderView._cut`), so `river.gdshader` discards nothing. Round it stands one mesh, made once for the whole road: `heap.gdshader` pushes its two sides apart, heaps them up over the surface and lets strokes run up them. `cloud.gdshader` draws the pillar of cloud, 64 puffs in one MultiMesh with real shadows. A puff draws back from a camera that comes near.
- **Sound**: a low-pass on the buses *Effects* and *Music*, switched off, not just opened, while nobody is under. *Voice* has none. `Sfx.leave` opens them in any case.

`tools/shot.sh OUT 960x540 depths` shows all of it, `EXTRA="--only day,up"` some. Tests: `tests/depths_test.gd`.

## Surfaces

`shaders/surf.gdshaderinc` draws every solid thing from two textures per material: `NAME` holds brightness and roughness, `NAME_n` the slope in two directions. `tools/art/textures.py` builds them.

- **Two channels per map, never four.** Graphics memory keeps pairs of unrelated channels well (BC5, EAC). Four in one map (BC3, BC7) come out in blocks of 4 x 4 texels, and that reads as low resolution whatever the size. The one exception is `strokes.png`: it stays uncompressed (5.6 MB), because one read has to do for all four. Of a pair, blue must be 0 and *Channel Pack* set to *Optimized*, that is how the importer recognises a pair.
- **Rows are stored bottom up.** The shaders use height as v, so this keeps the picture upright and its slopes right on a wall. A map stored the usual way lights bumps from the side and dents from above, and reads as mush.
- **Two layers.** The texture, then the same one 5.7 times finer where the camera runs out of texels. `sand.gdshader` does this for cliffs and ground.
- **No two alike.** Every instance shifts its texture by its number, and `macro` lays broad patches over it.
- **Joints** (`seams`, `joint`) are drawn, not modelled: tie holes with streaks on concrete, rivets on plate. Their width is measured along the surface, so they stay sharp on curves.
- Shade and wear are baked per vertex. The texture breaks them up, so they do not look like airbrush.

`tools/look.sh OUT.png @concrete @metal` shows materials on a wall, a ball and a drum.

## Ray tracing (`scripts/rt`)

Hybrid: the frame is rasterized without shadows, then *re-lit*. For each pixel

```
new colour = colour x (traced irradiance / assumed raster irradiance)
```

Albedo cancels out, so no G-buffer is needed. The fog share of the colour is left alone.

| Level | Rays per pixel | Replaces |
|---|---|---|
| Shadows | 1 to the sun disc | shadow maps |
| + ambient | + 1 to the sky or a surface, + sun from there | SSAO, SSIL, SDFGI |
| Full | + 1 reflection on smooth surfaces | SSR |

*Rays per pixel* at Half traces every other pixel in a checkerboard that swaps each frame. The filters fill the gaps, and the picture is hard to tell from Full.

Passes: `raygen` traces and packs depth and normal into one guide texture that all later passes read, `temporal` reprojects and clamps history, `blur` is a 3 to 4 step wavelet filter with 12 taps in a diamond, `composite` applies. Shadow rays stop at the first hit and run no hit shader. It runs at internal resolution, before FSR, so upscaling makes it cheaper.

`RayTracing` mirrors the scene. Terrain, buildings and rocks are kept in cells of 64 m. Only cells that changed are listed again. Vehicles, serpents, people and beasts are listed every frame, and what is not on that list throws no shadow with rays on, for then there are no shadow maps. A feature that draws something of its own gives it out in `bodies()` (chariots, beasts, pilgrims, the ark). The flood is the river's surface at another height (`fx.sea`), and none in the hold. People are simple boxes in a layer of their own that only shadow rays look at, from 70 cm on: the drawn body is inside its boxes. Pilgrims within 60 m have the same boxes, lower for whoever kneels, sits or lies, so they cast shadows and are not seen in reflections, like everybody else. Mills, small wheels, trees and flowers have such a layer too. Meshes share one vertex and one index buffer.

Debug views: `--set-rt 7` normals, `8` ray distance against depth (green is right), `9` sun visibility. Set the environment variable `RT_DEBUG=1` to print the projection.

Limits: smoke and dust do not cast traced shadows. Lamps in shadow are dimmed slightly.

### On a Mac

Godot 4.8 traces only with Vulkan. Its Metal driver refuses, but hands out its own device, command queue and textures (`get_driver_resource`). So on a Mac `MacRays` (`native/src/mac_rays.rs`, shader `mac_rays.metal`) builds the acceleration structures and traces with Apple's own interface, on Godot's queue. M3 and later do it in dedicated hardware, M1 and M2 on the normal cores. The three filters stay with Godot.

- **One frame late.** While effects run, Godot only takes notes and draws later. Depth and normals still hold the last frame, so that is what is traced, with last frame's camera and scene. `temporal.txt` with `LATE` looks up where each spot was. `RT_LATE=1` does the same on Vulkan, to compare. The pictures match
- **Order.** Godot leaves its textures untracked. An event makes the trace wait for the last frame and this frame wait for the trace
- **A late pass is skipped.** Its time limit runs while it waits for the last frame. Up to six in a row may run out of time (`PATIENCE`), after that, or with any other error, rays are off for the session
- **`mac_rays.metal` is `raygen.txt`, `hit.txt` and `common.txt` once more.** Change them together
- **Testing.** By hand on a real Mac: CI only builds, and GitHub's Macs are virtual and cannot trace. `MAC_RAYS_SOFT=1` puts our own box tree (`native/src/tree.rs`) in place of Apple's on such a machine. After changing `find`, `load` or `plan`, take a picture with rays and one without and compare

### Mac builds without a Mac

Free Macs at GitHub are rare, so only one job needs one. The job *Rust core (mac)* cross-compiles on Linux (`tools/ci/mac_core.sh`), and Godot exports and signs there too. Only shaders need a Mac: Godot files each under a fingerprint of its code, so `tools/ci/mac_shaders.sh` takes them from the newest build of `main` and `addons/mac_shaders` packs them.

Godot packs every texture twice into a build for Apple chips, for the graphics of a PC (s3tc, bptc) and for those of a phone (etc2, astc), and then a Mac reads the first that it can. That is always the one for a PC. `addons/mac_textures` leaves the other out, and `tools/ci/pck.py has` fails on a build that holds both.

*Builds complete* counts what the Mac build lacks. Only if that is something, as after a change to a shader or a new Godot version, *Shaders (mac)* builds it again on a real Mac, and that build is the one that is released. By hand: *Actions, Build, Run workflow*.

- **Only new shaders are compiled there.** Godot starts Apple's compiler twice for each of 2400 pieces, every time. `tools/ci/metal/xcrun` stands in for it: it looks up the source among the pieces of the last build (`pck.py keep`) and calls Apple only for what is new. Apple's own `xcrun` accepts no other compiler, so a small library (`turn.c`), loaded beside Godot for this one export, sends Godot's call to the script. Engine and Xcode stay as they are. The job ends with *Shader pieces: … compiled, … used again*. `tests/metal.sh` tests it without a Mac
- **Godot does not compile for itself.** `GODOT_MTL_SHADER_LOAD_STRATEGY=lazy` keeps it from building its whole renderer only to show a window during the export, which took every core for as long as the packing
- **The job turns red if a piece was packed as source only**, because every player's Mac would compile it then. Also if its library is cut short, or is another than the stand-in has for that source. It says which, and what Apple's compiler makes of it
- **One piece at a time.** Godot names temporary files by date and microsecond (`FileAccess.create_temp`) and packs shaders on several threads. Two that pack the same source in the same microsecond share a name, one then reads a file that is no longer in its place: *Metal compiler created empty library*, with no word from the compiler. The editor takes no setting for its threads, so `addons/mac_shaders` keeps all but one busy while that job exports. *… while another was at work* above 0 or *Two pieces at once share the file …* mean that this no longer works, as after a new Godot version. Do not mend it with a clock of our own in `turn.c`: with more than `popen` replaced there Godot died at the start, without a word
- **"with flags … does not know":** a new Godot version calls the compiler differently. Put the flags the job prints into `FLAGS` in `tools/ci/metal/xcrun`, or every shader is compiled each time
- **"undefined symbol" in *Rust core (mac)*:** the core calls a system function it did not call before, or the Rust version in `native/rust-toolchain.toml` was raised. Add it to `tools/ci/mac_symbols.txt`

## When something blinks or turns black

`tests/blink.sh OUT hub faces works` plays a scene frame by frame, counts broken pixels (`tests/sick.gd`) and marks every spot that goes dark and comes back in `OUT/<scene>_blinks.png`. Scenes are in `BLINK` in `director.gd`. `EXTRA="--set-post 0.0 --ink"` shows the outlines without the paint, `--set-rt 1` to `3` traces, `--set-rt 7` and `9` show directions and sunlight, `--day 1` runs through a day.

What it has found so far, and the rules that follow:

- **Outlines read whole pixels.** `ink.gdshader` compares depths. `snap` puts every sample in the middle of a pixel, `lean` is how the surface itself falls away. Without them a floor or wall seen at a low angle is one long edge and turns black
- **`pow` needs a base of at least 0, `normalize` a length above 0.** `1 - abs(dot(NORMAL, VIEW))` may round to just below 0. Use `max(..., 0.0)`, and `unit` in `surf.gdshaderinc`. On Apple chips the result is not a number, and one such pixel becomes a black dab
- **The paint and the tracer's memory refuse broken pixels** with `bad`, which reads the bits. `isnan` may be optimized away
- **Do not turn `NORMAL` round on back faces.** With `cull_disabled` the engine has done so already. Only a direction worked out in the fragment part itself needs it
- **The light glides.** `SkyView._light` runs every frame, the colours of the sky in steps. The clock is drawn towards the server's, and only jumps when it is off by more than half a minute
- **What turns or sways is not traced against itself.** In the tracer it stands still, in the layer `MOV`, which rays only see from 70 cm on. Beasts have a layer of their own, `LOW`, which a ray from a drawn surface to the sun sees from 25 cm on. So the lamb throws a shadow on the grass, and fox, hare, dove and raven, who hardly rise above it, still next to none. The copy of one that lies is let down with it. Frogs, locusts, bitter wood and the flames of lampstands are in no layer: rays do not see them, and with rays they throw no shadow. A frog is 35 cm high, so even in `LOW` almost nothing of it would

## Upscaling

FSR 1, FSR 2.2 and MetalFX come with Godot. FSR 2.2 also replaces anti-aliasing. No preset uses it, nor MetalFX Temporal or TAA: they shift the picture by a part of a pixel from frame to frame, and outlines, which are drawn after the solid things, jump with it. With the camera still 2.4 % of a distant view changed by more than 30 of 255 from one picture to the next, 0.6 % with SMAA. At full size `Settings.view` takes SMAA in their place. DLSS, XeSS and FSR 4 are not in the engine, and an extension cannot add them: the engine calls its own upscaler between the last effect and the tone curve, so they need a changed engine.

## Frame generation

`Between` makes 2, 3 or 4 pictures out of each drawn one, on every card and system. It is ours: no maker's kit covers Windows, Linux and Mac.

- The world and its paint go into a `SubViewport` that is drawn every nth frame. `between.gdshader` moves that painting to the eye of now, from the depth and the motion that `between.glsl` notes. The HUD is drawn on top every frame, so letters are never bent
- **It looks ahead, not back.** The next drawn picture is not waited for, so nothing arrives later than without it. The view turns with the mouse in every frame. Only what moves by itself is a guess, for at most three frames
- **Nothing in the world moves in between.** The engine takes motion from one frame to the next, and upscaling needs all of it. `World._process` asks `Between.step` first; anything else with a `_process` that moves things in the world must look at `between.fresh`
- **What moves by itself goes on across the screen as it did**, and only what the mouse did since is added. It is not moved as part of the world with its own motion taken out again: that is a straight line through a curve, and a dashboard 70 cm away jumped 10 pixels
- In a vehicle the world's step turns the view as well (`_carry`). The mouse alone would leave that out
- **It rests while it cannot keep the beat.** With vsync each picture stands for one refresh. When the next drawn one takes longer than n of them, the made ones rush by and the screen stands still: at 4x and 280 Hz a picture has to be drawn every 14 ms. `Pace` averages the real time between drawn pictures over 2 s, and after two stretches beyond n + 0.5 refreshes `Settings.rests` turns it off (`Settings.made`). Under a frame rate limit nothing queues up, so there the graphics time of the world counts as well. It tries again after 20 s with room to spare, twice as long after each rest, up to 10 minutes. A changed graphics option starts anew
- `Settings.fit` moves the render scale a little: the engine shifts the picture by parts of a pixel in a round, and every second frame would only meet half of a round of even length
- The engine loses the graphics time of a picture that is not drawn every frame. `Between._clock` reads it from the `RenderingDevice`, and `Settings.spent` is what each shown picture costs
- The painting is 3 % wider on both sides, for what a turn brings in
- Look at it: `--shot glide` with and without `--set-gen 1`, then `tests/between.py`. Without paint (`--set-post 0`) a made picture was 6.5 of 255 away from the drawn one, two drawn runs 5.4 from each other, and the last picture held still 13.4. In a cab: `--shot cab --only harvester/turn --row 12`

## Low latency

NVIDIA Reflex (`VK_NV_low_latency2`, Windows and Linux) and AMD Anti-Lag 2 (`VK_AMD_anti_lag`, Windows) let the driver say how long to wait before the next picture is begun, so that nothing queues up in front of the graphics card. Godot offers neither, so `native/src/swift.rs` is a small Vulkan layer between the engine and the driver.

- The setting writes `user://swift`. The next start finds it before the graphics card is opened and tells Vulkan's loader about the layer. Without the file nothing is loaded and nothing changes
- The wait is at the end of `vkQueuePresentKHR`: the engine reads the mouse right after it
- A driver that refuses gets the engine's own request again. `user://swift.try` lies there until 30 pictures were shown. A start that finds it knows that the last one crashed, and does without
- It rests while frame generation is on, and works again while that rests: there one picture in n is heavy, and the driver would pace all of them after it
- **Never run on a real card so far.** `tests/latency/run.sh` checks every call against a pretend driver of each maker, which knows the order and the numbers the specifications ask for
