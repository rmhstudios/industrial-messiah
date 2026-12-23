# Rendering

Forward+ on Vulkan (Metal on Mac). `SkyView` sets light and haze, all other code reads it.

## Sand

`shaders/sand.gdshader`. Three scales of wind ripple that fade with distance, spice tint and depletion from a 256 x 256 map, glints toward the sun, soft streaks. Footprints, tracks and craters come from `NativeSand`: a wrapping height window around the camera. Red is depth, green is loose sand that catches light. Prints fill in with wind, faster in storms.

## Ray tracing (`scripts/rt`)

Hybrid: the frame is rasterized without shadows, then *re-lit*. For each pixel

```
new colour = colour x (traced irradiance / assumed raster irradiance)
```

Albedo cancels out, so no G-buffer is needed. The fog share of the colour is left alone.

| Level | Rays per pixel | Replaces |
|---|---|---|
| Shadows | 1 to 2 to the sun disc | shadow maps |
| + ambient | + 1 to the sky or a surface, + sun from there | SSAO, SSIL, SDFGI |
| Full | + 1 reflection on smooth surfaces | SSR |

Passes: `raygen` traces, `temporal` reprojects and clamps history, `blur` is a 3 to 4 step wavelet filter, `composite` applies. It runs at internal resolution, before FSR, so upscaling makes it cheaper.

`RayTracing` mirrors the scene. Terrain, buildings and rocks are listed when something changes or the camera moves 24 m. Vehicles, worms and people (as simple boxes) are listed every frame. Meshes share one vertex and one index buffer.

Debug views: `--set-rt 7` normals, `8` ray distance against depth (green is right), `9` sun visibility. Set the environment variable `RT_DEBUG=1` to print the projection.

Limits: smoke and dust do not cast traced shadows. Lamps in shadow are dimmed slightly. Godot has no ray tracing on Metal, so the option is disabled on macOS.

## Upscaling

FSR 1, FSR 2.2 and MetalFX come with Godot. FSR 2.2 also replaces anti-aliasing. DLSS and XeSS are not in the engine.
