# Industrial Messiah

Dune-inspired automation sandbox. Godot 4.8, GDScript for rules and UI, Rust (GDExtension) for anything per tile, cell, texel or joint. 1 to 8 players, server authoritative.

## Commands

```bash
tools/build_native.sh          # build the Rust core. Needed once after cloning and after any change in native/src
godot --headless --path . --import   # run twice on a fresh clone: first registers native classes, then uses them
tools/check.sh                 # parse every script, plus lints for the dangling else trap and redundant on-screen text. ~2 s. Run after every edit
tests/run.sh [test_name]       # unit tests, parallel
tests/balance.sh               # campaign length per crew size, must stay 30 to 75 h
tests/opening.sh [seed]        # a bot plays the opening through the real client: keys, mouse aim, build ghosts, windows
tests/net.sh [clients]         # dedicated server + 8 clients, compares everyone's world
tools/shot.sh OUT 960x540 hub sand worm2 fight   # staged screenshots, works on software Vulkan. EXTRA="--set-rt 3" adds flags
```

Look at a screenshot after any visual change. Do not judge a shader or model from code.

## Where things are

| Path | What |
|---|---|
| `scripts/data.gd` | Every number and name in the game: items, recipes, buildings, tech, ranks, houses, achievements. Start here |
| `scripts/sim/` | The rules. No nodes, no rendering, no input. Runs on the server |
| `scripts/net.gd` | Transport, saves, LAN discovery |
| `scripts/client/` | Everything visible. `world.gd` routes server messages to views |
| `scripts/rt/` | Hardware ray tracing. GLSL lives in `.txt` files |
| `native/src/` | Rust: terrain, spice, factory, belts, sand, figures |
| `shaders/` | Godot shaders. `surf.gdshaderinc` is shared by all solid surfaces |
| `tools/blender/models.py` | All models as code. `tools/audio/synth.py` all sound, `tools/art/` textures |
| `docs/` | Read the one for the area you touch. `docs/ARCHITECTURE.md` first |

## Rules

1. **Rules live in `Sim`, clients only ask.** Add an action to `Sim.request`, validate everything there, tell clients with `emit`. Never change game state in `scripts/client/`.
2. **Numbers go in `data.gd`.** After changing one, run `tests/balance.sh`.
3. **No per-item or per-tile loops in GDScript at frame rate.** Put them in Rust or a shader. See `docs/PERFORMANCE.md`.
4. **One MultiMesh, not many nodes.** Repeated machines, belts, rocks and people never get their own node.
5. **UI is built only from `UI` helpers** in `scripts/client/ui.gd`. No raw colours or fonts elsewhere.
6. **No redundant text.** No small label above a title (eyebrow), and no line that repeats what a name, icon, number or control already shows. A description is optional and `""` is the normal value. Write one only for what a player could not guess: a cost, a limit, a side effect, a unit, a place. Full rule with examples: `docs/ART_GUIDE.md`, "Words on screen". `tools/lint_text.py` checks it.
7. **New option?** Add one row to `Settings.DEFS`. The settings page builds itself. Leave its help empty unless rule 6 calls for one.
8. **Original names only.** Common desert words are fine. Do not add names, logos or quotes from the books or films.
9. **Record every outside asset** in `docs/ASSETS.md`. CC0 or OFL only.
10. Bump `Data.VERSION` when the network messages or save layout change. The next merge to `main` then publishes that version under Releases.

## Traps that have bitten us

- `if a: x; if b: y` followed by `else:` on the next line: the `else` belongs to the *inner* `if`. It fails silently. `tools/lint_else.py` catches it.
- `:=` cannot infer a type from a Variant (dictionary values, `load()`). Write the type.
- A lambda inside a call must fit on one line. Otherwise make a named function and `.bind()` it.
- Rust `#[func]` names must not clash with `Object` methods (`set`, `get`, `free`), or the class will not load.
- `RenderSceneData.get_cam_projection()` is already reversed-Z. Its near and far values are useless, use the camera's.
- `.txt` shader files ship only because `export_presets.cfg` has them in `include_filter`.
- Several games starting at once on a cold shader cache can crash the software Vulkan driver. Start one first.
