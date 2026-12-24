# Rendering

Forward+ on Vulkan (Metal on Mac). `SkyView` sets light and haze, all other code reads it.

## Sand

`shaders/sand.gdshader`. Three scales of wind ripple that fade with distance, spice tint and depletion from a 256 x 256 map, glints toward the sun, soft streaks. Footprints, tracks and craters come from `NativeSand`: a wrapping height window around the camera. Red is depth, green is loose sand that catches light. Prints fill in with wind, faster in storms.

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

`RayTracing` mirrors the scene. Terrain, buildings and rocks are kept in cells of 64 m. Only cells that changed are listed again. Vehicles, worms and people (as simple boxes) are listed every frame. Meshes share one vertex and one index buffer.

Debug views: `--set-rt 7` normals, `8` ray distance against depth (green is right), `9` sun visibility. Set the environment variable `RT_DEBUG=1` to print the projection.

Limits: smoke and dust do not cast traced shadows. Lamps in shadow are dimmed slightly. Godot has no ray tracing on Metal, so the option is disabled on macOS.

## Upscaling

FSR 1, FSR 2.2 and MetalFX come with Godot. FSR 2.2 also replaces anti-aliasing. DLSS and XeSS are not in the engine.
