# True Shapes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Buildings block, carry and let through exactly where their models do.

**Architecture:** `native/src/solid.rs` turns a model into columns of solid spans (`Shape`) and keeps where each building stands (`NativeSolid`). `Solid` in GDScript makes the shapes once per process from `Mats.model`. `Player` and the deck of the Behemoth ask it instead of `Data.TOP`.

**Tech Stack:** Rust (GDExtension, no new crate), GDScript, Godot 4.8.

**Spec:** `docs/superpowers/specs/2026-12-30-true-shapes-design.md`

## Global Constraints

All of `docs/superpowers/plans/_constraints.md`, `CLAUDE.md`, and: `Data.VERSION`, `Net.WIRE`, `Sim.FORMAT` untouched. No message changes. `Data.TOP` stays for the host's rules, labels and sight. Cell 0.125 m, body radius 0.30 m, body height 1.7 m, step 0.55 m.

## Review Focus

1. A machine is built on top of somebody: they walk out in every direction.
2. Falling fast onto a roof: one lands on it, does not go through.
3. Jumping under something low: the head stops, the body does not end up inside.
4. Pockets between round buildings, the bowl of the serpent basket: there is a way out.
5. Furniture right beside a room wall: sliding along it never pushes anybody through the wall.

### Task 1: The shapes, `native/src/solid.rs`

**Files:** Create `native/src/solid.rs`, modify `native/src/lib.rs` (`mod solid;`). Tests in the module, `cargo test --release solid`.

**Interfaces, produces** `NativeSolid` (RefCounted):
- `shape(name: GString, size: i64, tris: PackedVector3Array) -> i64` makes the shape for a model with a square of `size` tiles, frame of the model (y up, middle at 0,0). Returns how many cells of the square are solid at any height, 0: nothing to collide with, then nothing is kept. `share(other: Gd<NativeSolid>)` takes over all shapes of another one (`Arc`, no copy).
- `put(id: i64, name: GString, tile: Vector2i, size: i64, xf: Transform3D) -> bool` stands it there or moves it, false without a shape. `drop_it(id: i64)`, `wipe()`.
- `ground(p: Vector3, step: f32) -> Vector2`: x is the highest top under the feet not above `p.y + step`, -INF for none. y is 1.0 when a body cannot stand there.
- `slide(from: Vector3, mv: Vector3, step: f32) -> Vector3`: where a body gets to, y unchanged.
- `caught(p: Vector3, step: f32) -> bool`: the middle of the body is in something solid.
- `pent(p: Vector3, floor: f32, hop: f32) -> bool`: no way from there to a tile without a shape. `floor`: height of the ground, `hop`: how high one jumps.
- `head(p: Vector3) -> f32`: height of the lowest thing over the head's 0.2 m, INF for none.
- `reach(from: Vector3, way: Vector3, far: f32) -> f32`: how far the camera can go. `far` when nothing is in between.

Algorithms:
- *Spans.* Clip each triangle to every cell it touches, keep lowest and highest y per cell. Drop what is under y = 0. Merge spans less than 0.125 m apart.
- *Fill.* Voxels of 0.125 m. A place is free for the body if a disc of 0.25 m and 1.7 m height meets nothing solid. Flood the free places from outside the square and from above. What the bodies in flooded places cover is open, every other gap between two spans of a column, and under the lowest one, becomes solid. Floats of the tops stay exact.
- *Frame.* `xf` is a turn by quarters plus a shear on slopes (`Basis.z.y`): turn x and z back, local y = world y - origin.y - x * basis.x.y - z * basis.z.y.
- *Blocked.* At `q` with the floor `f = max(p.y, top under the feet within step)`: a span with `hi > p.y + step` and `lo < f + 1.7` in a cell nearer than 0.30 m.
- *Slide.* Steps of at most 0.1 m. After each push the disc out of the nearest blocking cell, up to 4 times and at most 0.1 m beyond the step. Keep it if the overlap is gone or has not grown, else try x alone, then z alone, else stop there.
- *Pent.* Flood on a 0.25 m grid from `p` over places that are not blocked, up by at most `hop`, down any height. True only if the flood ends without meeting a tile without a shape or going further than 16 m.
- *Reach.* March in 0.1 m. A point counts if it is solid and so are 2 of its 4 neighbours at 0.25 m.

- [ ] Tests first, on shapes built in the test: a box stops at 0.30 m from its face and carries on top. A round pillar is slid round. A gate 1.2 m wide and 2.2 m high lets through, one 1.2 m high does not and is filled. A ledge of 0.5 m is stepped on, 0.7 m is not. A hollow box is solid inside. All four turns and a shear agree with the first. A bowl is `pent`, with a gap it is not, four round towers around a pocket are, a free tile walled in is not. `head` under a beam. `reach` passes a pole of 0.15 m, stops at a wall of 0.3 m. Thousands of random walks among random shapes never end nearer than 0.28 m to a solid cell and never jump further than the step plus 0.1 m. NaN, empty and huge input do no harm.
- [ ] Implement, `cargo test --release solid`, `cargo clippy` as CI has it, `tools/build_native.sh`.
- [ ] Time `shape` for a model of 60 000 triangles on 6 tiles: under 60 ms.

### Task 2: The game asks them

**Files:** Create `scripts/client/solid.gd`. Modify `scripts/data.gd`, `scripts/client/player.gd`, `scripts/client/world.gd`, `scripts/sim/deck.gd`, `scripts/client/features/village.gd`. Test `tests/client_test.gd`.

**Interfaces, produces:** `Solid.make() -> NativeSolid` (static: one library per process, a fresh instance per call that shares it), `Data.BODY`, `Data.SOFT` (materials without collision), `World.solid: NativeSolid`, `Deck.solid: NativeSolid` (null on the host: boxes as before).

- Only parts called `body` are taken, plus `ram` of the ram's horn if it stands still enough, minus surfaces whose material is in `Data.SOFT`. Kinds without a shape: streams, rails, `shell`, `kit`. Without a shape the box of `Data.TOP` holds.
- `World` keeps `solid` in step through `BuildView.changed`. The deck does the same with what stands on it, in its own frame.
- `Player.surface` keeps its answer: `[height, building or null]`, a third entry when a body cannot stand there.
- `Player.slid`: room walls take away one axis as before, then `slide`, and nobody is ever pushed across a room wall. `caught` or `pent` (asked at most twice a second, only when the way is blocked) lets through until on a free tile. Which ways were free: that axis made less than a third of its way.
- `_physics` and `_tumble`: the head stops at `head`. Landing looks as far down as one fell in that picture.
- `_room` and `village.shut` ask `reach`.

- [ ] Tests first in `tests/client_test.gd`: into the Tower of Babel from four sides, one stays outside. Past the trade mast at 0.8 m. Under every building with an opening listed by the test itself. **For every kind with a shape, in all four turns, on flat and sloping ground:** dropped on a grid of places all over it, a body that walks and jumps gets to a free tile. The five of Review Focus.
- [ ] Implement, `tools/check.sh`, tests, screenshots, `docs/ARCHITECTURE.md` (row `Player`, "Where things are" in `CLAUDE.md`), `docs/PERFORMANCE.md` (row Collision).
- [ ] `tests/run.sh`, `tests/opening.sh`, `tests/play.sh`, `tests/crew.sh`, `tests/ui.sh`, `tests/frames.sh` before and after.
