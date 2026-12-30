# Keeps, captains and the crooked serpent: how the pieces fit

Belongs to `2026-12-30-30-major-update.md`, parts 4, 5 and 7. Designs: `specs/…-21-strife` (section 3), `…-23` (angels), `…-25-serpent`, `…-27-entrances`, `…-28-captains`, `…-29` (keep the keep, spoils of kings). This file is the contract between builders who work at the same time. Whoever needs it otherwise says so instead of changing it alone.

## Who owns what

| Piece | Files |
|---|---|
| **walls** | `native/src/keep.rs`, `scripts/client/keep_walls.gd`, hooks in `player.gd`, `solid.gd`, `foes.rs`, `terrain.gd`/`terrain.rs` (levelling), bird rule |
| **view** | `scripts/client/features/keep.gd`, `scripts/client/keep_view.gd` (what `tools/keep.gd` lays out moves there, the tool uses it), hooks in `sky.gd` |
| **rules** | `scripts/sim/parts/keep.gd`, `Data.KEEPS`, `tests/keep_test.gd` |
| **captains** | `scripts/sim/parts/captains.gd`, `scripts/client/features/captains.gd`, `Data.CAPTAINS`, `native/src/captain.rs` (poses) |
| **scenes** | `scripts/client/scene.gd`, `scripts/client/scenes/*.gd`, `tools/scene.sh` |
| **serpent** | `tools/blender/serpent.py`, `assets/models/serpent/`, `scripts/sim/parts/serpent.gd`, `scripts/client/features/serpent.gd`, `native/src/leviathan…` as needed |

`scripts/sim/keeps.gd` is shared and read only: maps, props, and since now where a keep stands (`middle`, `turn`, `frame`, `to_map`, `floor_y`, `here`). In `data.gd`, `sim.gd`, `world.gd`, `lib.rs` everybody adds rows and blocks of their own and touches nothing else. `parts/strongholds.gd`, weapons and imbuements (`parts/arms.gd`), `pad.gd` and the key matching belong to other threads. A key is a row in `Pad.EXTRA`, hints say `{action}`.

## Places

- A keep `id` (`og`, `agag`, `nimrod`, `tubal`) stands on the rock of field 4 to 7. Map metres to the world: `Keeps.frame(ter, id) * p`. Its floor is flat at `Keeps.floor_y`. The rock under it is up to 7 m uneven, so the ground is **levelled** at runtime under a keep that stands: `Terrain.level(id)`, the same on both sides, blended out over 14 m beyond the walls. A world where something is built on that rock keeps its ground and never gets that keep.
- **`NativeKeep`** (`native/src/keep.rs`), one per keep, on host and client, in map metres (x, z) and height above the floor:
  - `lay(rows: PackedStringArray, blocks: PackedFloat32Array, high: f32)`: `blocks` are solids `[id, x, z, half x, half z, quarter turns, from, to]` (props with a `SIZE`, posts of hammer frames, gates and leaves, veils and mantlets), `set_block(id, on)`, `move_block(id, x, z, turn)`.
  - `slide(from: Vector3, mv: Vector3, r: f32, step: f32) -> Vector3`, swept, so that 60 m/s never passes a wall. `floor(p: Vector3) -> f32` (ledge, stair, 0), `head(p) -> f32` how high the ceiling is or INF.
  - `reach(from: Vector3, way: Vector3, far: f32) -> f32` for camera and blows, `sees(a: Vector3, b: Vector3) -> bool`.
  - `way(from: Vector2, to: Vector2) -> Vector2` the next corner to walk to on a grid of 1 m round walls and blocks, `from` itself if there is none. Flow fields are cached per target tile. `gone(from, to) -> f32` its length.
- `KeepWalls` (`scripts/client/keep_walls.gd`, plain class used by both sides, no nodes) wraps it in world coordinates: `static func at(ter, p) -> KeepWalls`, `slide`, `floor_y`, `sees`, `way`, `reach`, `block(id, on)`.

## Rules (`sim.parts.keep`)

- Requests: `bond [id]` frees the angel (3 s of {use}, judged by the host as `banner` is), `casket [id, n]`, `altar [id, what]` with `what` in `call`, `stand`, `fall`.
- `state()`: `{k = [[house, flags, awake, cleared, caskets, living, captain], ...]}`, masks by chamber 1 to 9 (bit n), flags: 1 stands, 2 first bar off, 4 second bar off, 8 inner gate shut, 16 angel free, 32 captain has fallen, 64 it is the crew's own. captain: 0 sleeps, 1 waking, 2 fights, 3 fallen.
- `holds(field) -> bool` for `fertile`. `keep_out` row while it stands. Birds: nobody lands within its walls, and whoever flies lower than 14 m over a standing keep is turned aside at its edge. A rider who jumps off over it comes down before the gate.
- Calls out: `parts.captains.wake(id)`, `parts.captains.done(id) -> bool`, `parts.wrath.captain(house)`, `parts.arms.grant(p, gift)` with gifts `bed`, `step`, `eye`, `furnace` (only if `parts.has("arms")`). In: `keep.fallen(id, folk: Array)` from captains.
- Garrisons are bands of kind `"hold"` with `Ent.post` and leash. In a keep a raider's way goes over `NativeKeep.way`, one chamber far for whoever flees.
- Watchmen who go along (another thread) ask `parts.keep.way(from: Vector2, to: Vector2) -> Vector2` in the world.

## Captains (`sim.parts.captains`)

- A captain is an `Ent` of kind `"enemy"` with `sub` = its id, so every weapon strikes him as it does others, but `NativeFoes` never moves him.
- The host chooses row, target and turn and says each blow once, `{m = "blow", id, n, x, z, yaw, at}`, `at` seconds from now. **Whether it hits you your own machine judges** by the shape in `Data.CAPTAINS[id].moves[n]` and by guard, parry, dash and jump of that moment, as with raiders.
- Numbers, times and shapes only in `Data.CAPTAINS`. Poses come from rows as in `tools/captain.gd`, through the joint table `assets/models/captains/build.json`.

## Scenes

`Scene.play(name, at: Transform3D, folk: Array)`, `Scene.running() -> bool`, signal `ended`. A scene is data. Rules in `27`. Started by the features `keep` (gate, first time) and `captains` (waking).

## How builders work

Own worktree and branch, English comments in the style of the file beside, `tools/check.sh` after each edit, tests for each rule, wiki pages with each rule a player meets. No campaign simulations. Commit often, small. No `Data.VERSION`, `Sim.FORMAT`, `Net.WIRE`.

## Second wave: Og. What rules, picture and scenes agree on

**`Data.CAPTAINS`** (rules own it), one row for each captain: `{hp, step (m/s), turn (rad/s), size (m), acts = {NAME: {...}}, rows = [[weight, near, far, [NAME, ...]], ...], rage = 0.5}`. An act: `{len, hit = [seconds after its beginning, ...], shape = ["arc", metres, half angle] | ["line", metres, half width] | ["ring", metres, m/s] | ["spot", metres], high = "low" | "breast" | "ground" | "all", guard = bool, parry = bool, dmg, next (seconds to the following one of the row)}`. Og's acts: `sweep1` (low), `sweep2` (breast), `great` (line, no guard), `stamp` (ring along the ground), `hand` (grabs who guards), `great3` (rage), and those that hurt nobody: `sit`, `rise`, `walk`, `stuck`, `free` (tears the post out), `rage`, `stagger`, `fall`.

**One message for all he does.** `emit("captain", [id of the Ent, act, x, z, yaw, seconds it has been going on, whom])`, for every act that begins. The client shows it from there and judges by itself whether it hits its own player. His place also comes with the snapshots as that of every enemy, whose `sub` is his id. Who joins gets the running act in `state()`.

**`Captains.meets(id, act, since, from, yaw, at: Vector3, how: Dictionary) -> bool`** is static and pure: does the blow meet somebody there at that moment, `how` with `air` (metres over the floor), `guard`, `dash`. Host and client ask it. What follows (`hurt`, guard broken, parried) goes the way of raiders' blows.

**`w.feature("captains")`** (picture owns it): `act(id, name, at, yaw, since)`, `at(id) -> Transform3D`, `joint(id, n) -> Transform3D`, `pose(id, name, since)` for scenes, `hold(id, on)`: a scene moves him, not the messages. Bar: top middle, at most 420 x 44, name and one bar, `crowns()` true while it shows.

**Scenes.** `Scene` asks the features `keep` (`props(id)`) and `captains` (`pose`, `hold`) and nothing else about them. `sim.parts.captains.wake(id)` waits `Data.KEEPS.waking` seconds, so a scene never delays the host.
