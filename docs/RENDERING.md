# Rendering

Forward+ on Vulkan (Metal on Mac). `SkyView` sets light and haze, all other code reads it.

## The painter

`shaders/post.gdshader`, a full-screen pass after everything else: strokes along the shapes, thin plum lines from depth and normals, softened colour, paper. *Painting* in the settings scales it. Whatever hides behind a stroke need not be drawn finely.

## Ground

`shaders/sand.gdshader`. Meadow colours, manna tint and depletion from a 256 x 256 map. Footprints, tracks and craters come from `NativeSand`: a wrapping height window around the camera. Red is depth, green is loose ground that catches light. Prints fill in with wind, faster in storms.

## Plants, leaves, water

See "Garden" in `docs/ART_GUIDE.md`. All movement is in the vertex shaders. The processor only moves loose leaves and the water near the viewer. For that see "Moving water" there: a shallow water simulation in Rust, 320 x 320 cells of 12.5 cm, read by the shaders as one small texture.

## Surfaces

`shaders/surf.gdshaderinc` draws every solid thing from two textures per material: `NAME` holds brightness and roughness, `NAME_n` the slope in two directions. `tools/art/textures.py` builds them.

- **Two channels per map, never four.** Graphics memory keeps pairs of unrelated channels well (BC5, EAC). Four in one map (BC3, BC7) come out in blocks of 4 x 4 texels, and that reads as low resolution whatever the size. Blue must be 0 and *Channel Pack* set to *Optimized*, that is how the importer recognises a pair.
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

`RayTracing` mirrors the scene. Terrain, buildings and rocks are kept in cells of 64 m. Only cells that changed are listed again. Vehicles, serpents and people are listed every frame. People are simple boxes in a layer of their own that only shadow rays look at, from 70 cm on: the drawn body is inside its boxes. Mills, small wheels, trees and flowers have such a layer too. Meshes share one vertex and one index buffer.

Debug views: `--set-rt 7` normals, `8` ray distance against depth (green is right), `9` sun visibility. Set the environment variable `RT_DEBUG=1` to print the projection.

Limits: smoke and dust do not cast traced shadows. Lamps in shadow are dimmed slightly.

### On a Mac

Godot 4.8 traces only with Vulkan. Its Metal driver refuses, but hands out its own device, command queue and textures (`get_driver_resource`). So on a Mac `MacRays` (`native/src/mac_rays.rs`, shader `mac_rays.metal`) builds the acceleration structures and traces with Apple's own interface, on Godot's queue. M3 and later do it in dedicated hardware, M1 and M2 on the normal cores. The three filters stay with Godot.

- **One frame late.** While effects run, Godot only takes notes and draws later. Depth and normals still hold the last frame, so that is what is traced, with last frame's camera and scene. `temporal.txt` with `LATE` looks up where each spot was. `RT_LATE=1` does the same on Vulkan, to compare. The pictures match
- **Order.** Godot leaves its textures untracked. An event makes the trace wait for the last frame and this frame wait for the trace
- **A late pass is skipped.** Its time limit runs while it waits for the last frame. Up to six in a row may run out of time (`PATIENCE`), after that, or with any other error, rays are off for the session
- **`mac_rays.metal` is `raygen.txt`, `hit.txt` and `common.txt` once more.** Change them together
- **Testing.** GitHub's Macs are virtual and cannot trace. `tools/ci/mac_rays.sh` compiles the shader and compares traced distances with the screen and the finished picture with one without rays. Those Macs cannot do volumetric fog either and draw everything black with it, so it is off there. There `MAC_RAYS_SOFT=1` puts our own box tree (`native/src/tree.rs`) in place of Apple's, everything else stays the same. Apple's part is only compiled there, so after changing `find`, `load` or `plan`, run `SOFT= tools/ci/mac_rays.sh` on a real Mac

### Mac builds without a Mac

Free Macs at GitHub are rare, so only one job needs one. The job *Rust core (mac)* cross-compiles on Linux (`tools/ci/mac_core.sh`), and Godot exports and signs there too. Only shaders need a Mac: Godot files each under a fingerprint of its code, so `tools/ci/mac_shaders.sh` takes them from the newest build of `main` and `addons/mac_shaders` packs them.

The job *Mac* starts the build of a pull request on a real one. If shaders are missing, as after a change to a shader or a new Godot version, it compiles them, about 20 minutes, and its build is the one that is released. By hand: *Actions, Build, Run workflow*.

- **"undefined symbol" in *Rust core (mac)*:** the core calls a system function it did not call before, or the Rust version in `mac_core.sh` was raised. Add it to `tools/ci/mac_symbols.txt`

## When something blinks or turns black

`tests/blink.sh OUT hub faces works` plays a scene frame by frame, counts broken pixels (`tests/sick.gd`) and marks every spot that goes dark and comes back in `OUT/<scene>_blinks.png`. Scenes are in `BLINK` in `director.gd`. `EXTRA="--set-post 0.0 --ink"` shows the outlines without the paint, `--set-rt 1` to `3` traces, `--set-rt 7` and `9` show directions and sunlight, `--day 1` runs through a day.

What it has found so far, and the rules that follow:

- **Outlines read whole pixels.** `ink.gdshader` compares depths. `snap` puts every sample in the middle of a pixel, `lean` is how the surface itself falls away. Without them a floor or wall seen at a low angle is one long edge and turns black, in patches that change 8 times a second
- **`pow` needs a base of at least 0, `normalize` a length above 0.** `1 - abs(dot(NORMAL, VIEW))` may round to just below 0. Use `max(..., 0.0)`, and `unit` in `surf.gdshaderinc`. On Apple chips the result is not a number, and one such pixel becomes a black dab
- **The paint and the tracer's memory refuse broken pixels** with `bad`, which reads the bits. `isnan` may be optimized away
- **Do not turn `NORMAL` round on back faces.** With `cull_disabled` the engine has done so already. Only a direction worked out in the fragment part itself needs it
- **The light glides.** `SkyView._light` runs every frame, the colours of the sky in steps. The clock is drawn towards the server's, and only jumps when it is off by more than half a minute
- **What turns or sways is not traced against itself.** In the tracer it stands still, in the layer `MOV`, which rays only see from 70 cm on

## Upscaling

FSR 1, FSR 2.2 and MetalFX come with Godot. FSR 2.2 also replaces anti-aliasing. DLSS and XeSS are not in the engine.
