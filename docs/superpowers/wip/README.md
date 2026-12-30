# Work laid down half way, 2026-12-30

Paused to save usage. Neither patch is reviewed, tested or finished.

| Patch | What | Goes on |
|---|---|---|
| `weapon-animations.patch` | `native/src/arms.rs`, strokes, beats and holds for the four weapons. No script calls it yet, no picture has been looked at | This branch merged with `main` as of the pause |
| `wrath-on-screen.patch` | Feature `wrath`: chains, map, times, the driver's machine stands still while chained. Begun | a52ed74 |

`git apply --3way docs/superpowers/wip/NAME.patch`, then delete the patch here.

Next in the plan: 1. `wrath-on-screen`, without it a chained harvester drives on for its driver. 2. Task 2, held ground: nothing written yet. 3. `weapon-animations`. Og's keep (`tools/keep.sh OUT above court cell`) is done as a model and waits to be liked, then come the other three.
