# Ray tracing (`scripts/rt`)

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

## On a Mac

Godot 4.8 traces only with Vulkan. Its Metal driver refuses, but hands out its own device, command queue and textures (`get_driver_resource`). So on a Mac `MacRays` (`native/src/mac_rays.rs`, shader `mac_rays.metal`) builds the acceleration structures and traces with Apple's own interface, on Godot's queue. M3 and later do it in dedicated hardware, M1 and M2 on the normal cores. The three filters stay with Godot.

- **One frame late.** While effects run, Godot only takes notes and draws later. Depth and normals still hold the last frame, so that is what is traced, with last frame's camera and scene. `temporal.txt` with `LATE` looks up where each spot was. `RT_LATE=1` does the same on Vulkan, to compare. The pictures match
- **Order.** Godot leaves its textures untracked. An event makes the trace wait for the last frame and this frame wait for the trace
- **A late pass is skipped.** Its time limit runs while it waits for the last frame. Up to six in a row may run out of time (`PATIENCE`), after that, or with any other error, rays are off for the session
- **`mac_rays.metal` is `raygen.txt`, `hit.txt` and `common.txt` once more.** Change them together
- **Testing.** By hand on a real Mac: CI only builds, and GitHub's Macs are virtual and cannot trace. `MAC_RAYS_SOFT=1` puts our own box tree (`native/src/tree.rs`) in place of Apple's on such a machine. After changing `find`, `load` or `plan`, take a picture with rays and one without and compare
