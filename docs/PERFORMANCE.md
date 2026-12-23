# Performance

**Rule: GDScript decides, Rust and shaders repeat.** Anything done per tile, cell, texel, item or joint is native.

| Cost | Approach |
|---|---|
| Factory tick | Rust, flat arrays, no allocation. 1500 belts and 120 smelters: 1.42 ms in GDScript, 0.062 ms in Rust |
| Belt items | Rust writes positions straight into MultiMesh buffers |
| Machine animation | In the vertex shader, driven by an "active" value per instance. Nothing moves on the CPU |
| People | One welded mesh per type. Rust poses joints into a 42 x 128 texture |
| Terrain | Chunks with skirts and 4 detail levels, built by Rust when needed |
| Reactive sand | A window that wraps around the camera. Uploaded only on frames where something pressed into it |
| Collision | Height map and tile grid. The physics server is switched off |
| Materials | Roughness, normal and brightness share one texture, so triplanar costs one read per axis |
| Interface | Readouts update at 2 Hz. Windows rebuild only when their content key changes |

## Settings that matter most

Render scale with FSR 2.2, then shadows, volumetric haze, global illumination, sand detail. *Dynamic resolution* holds a target frame rate by lowering render scale. *Potato* turns off everything optional and halves draw distance.

## Measuring

*Show performance* in settings prints frame, script and simulation time, draws and triangles. The staged scenes print the same for a fixed view:

```bash
tools/shot.sh /tmp/out 960x540 hub factory
```

For numbers to compare, the benchmark flies one lap over a full base with a battle in it:

```bash
tools/bench.sh 3 1920x1080 --set-rt 3
```

It prints average and 1 % low frame rate and the processor, graphics and simulation time. The first number is the graphics preset, 0 Potato to 4 Ultra.

Frame rates on real graphics cards have not been measured yet. Script and simulation times above are from a 4-core cloud machine.
