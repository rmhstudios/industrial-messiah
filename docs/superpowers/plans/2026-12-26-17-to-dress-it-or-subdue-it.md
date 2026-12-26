# To Dress It or Subdue It Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The life of the land becomes a rule of the world: living land and withered land each give and take, place by place, and a crew can win with either.
**Architecture:** A native `NativeLand` (256 x 256 cells of 8 m) is stepped on the host in twenty slices every 2 s and sent as changes. `NativeFactory` reads it in one pass per 2 s and sets a pace and a gift per machine; single stream tiles are slowed through `NativeFactory.hinder`. The part `land` holds the rules (thorns, people, pilgrims), the feature `land` the pictures, and `NativeGarden` only follows the host's map.
**Tech Stack:** Rust (GDExtension), GDScript, Godot shaders, Blender as code, numpy sounds.
**Spec:** docs/superpowers/specs/2026-12-26-17-to-dress-it-or-subdue-it-design.md

## Global Constraints

- Rules live in `Sim` and its parts, clients only ask. Add an action by answering it in `Part.request`. Shared state changes only there.
- Nothing a player does waits for the line: the acting player's own machine shows the result at once (`Guess` or the feature itself), the host confirms.
- Numbers go in `scripts/data.gd`. After changing one that shapes the campaign run `tests/balance.sh`: 30 to 75 h for every crew size.
- What runs every frame or over many things is Rust (`native/src`) or a shader. GDScript is for rules, menus and glue.
- Nothing is loaded or made for the first time during play: models, shaders, windows and pools are shown once in `Feature.warm`.
- One MultiMesh, not many nodes, for repeated things.
- UI only from `UI` helpers in `scripts/client/ui.gd`. No raw colours or fonts elsewhere.
- No redundant text: no small label above a title, no line that repeats what a name, icon, number or control shows. `""` is the normal description. `tools/lint_text.py` checks it, the full rule is in `docs/ART_GUIDE.md`, "Words on screen".
- A new option is one row in `Settings.DEFS`.
- Eden, never Dune: King James wording or plain words. God is never shown and never speaks. Nobody says who the messiah is, and no joke is made of the messiah. Never put an old word (spice, sand as ground, worm, thumper, thopter, shield, solaris ...) on screen, see "Names in code and names on screen" in `CLAUDE.md`.
- Art: no black, plum lines, red with black only for wrath, no mouths on hostile things. All models are code in `tools/blender/`, all sounds code in `tools/audio/synth.py`. Look at a screenshot after every visual change (`tools/shot.sh`, `tools/strip.sh`, `tools/look.sh`).
- Record every outside asset and crate in `docs/ASSETS.md`. CC0, OFL, MIT, BSD, Apache or as free.
- `Sim.FORMAT` stays 3 and `Data.VERSION` is not touched, it goes up once when all features are in. What a part saves goes through `keep` and `take`, and `take` bears missing and strange keys.
- The three rules of a prank: it costs the victim seconds and never progress; the game says by name who did it, to everybody; it is refused through `Sim.may_prank(by, on)`, on the server and in the client's prompt.
- Solo players are never locked out of a gift.
- Traps: `if a: x; if b: y` followed by `else:` binds to the inner `if`. `:=` cannot infer from a Variant. A lambda inside a call must fit on one line. A Rust `#[func]` must not be called `set`, `get` or `free`. `.txt` shaders ship only through `include_filter`. After changing `native/src` run `tools/build_native.sh`. After adding a `class_name` file run `godot --headless --path . --import` once.
- Code style: dense lines joined with `;`, tabs, `##` comments that say why, like the files around it. No comment that only repeats the code.
- `tools/check.sh` after every edit, `tests/run.sh` before every commit. Never weaken or skip an existing test.
- Commit messages end with the two lines `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_017cuJ2TxLzUpu15pJfTL8vW`. No model name anywhere else. Never push.

## Review Focus
1. A crew that never builds a grove finds its home choked with thorns or dying of thirst while still learning the game (Task 1 `test_land_thorns`: cap and floor; Task 2 `test_land_people`: nights, rooms and full suits; Task 5: `tests/opening.sh`, `tests/play.sh`).
2. A world from before this opens with dead or empty land, or with every shrine empty (Task 1 `test_land_old_world`).
3. A stream stays slow after its thorn is gone, was rebuilt or replaced by a faster one, or the world was loaded again (Task 1 `test_hinder`, Task 2 `test_land_thorns_saved`).
4. Host and guest see different land, or a thorn that only one of them can strike (Task 2 `test_land_wire`, Task 5 scene `thorns`).
5. The pass over the largest base causes a hitch (Task 1 `test_land_speed`, Task 5 `tests/frames.sh`).

---

### Task 1: The land, and what machines feel of it (native)

**Files:**
- Create: `native/src/land.rs`
- Modify: `native/src/lib.rs` (`mod land;`), `native/src/garden.rs` (remove `tend`, add `follow`, `pub fn water_level`), `native/src/factory.rs` (`Mach`, `add`, `belts`, `power`, `craft`, `tick`, new functions), `native/src/spice.rs` (`grow_on`), `scripts/sim/factory.gd` (`add`, `remove`, new `hinder`), `scripts/data.gd` (`LAND`, `BUILDINGS.grove`, `TECHS.groves`, `TOP.grove`)
- Test: `tests/unit.gd`, `#[cfg(test)]` in `native/src/land.rs` for the plain functions (target, `green`, `dry`), which need no engine

**Interfaces:**
- Consumes: `NativeTerrain`, `NativeSpice.ratio(k)`, `noise::{smooth, Noise}`
- Produces, data:
```gdscript
const LAND := {alive = 0.65, dry = 0.25, more = 0.06, fast = 0.12, lily = 0.20, field = 0.25, heal = 600.0, wither = 240.0,
	grove = {reach = 26.0, full = 10.0, by = 0.6}, smoke = 0.8, clean = ["windtrap"], water = 0.5, mend = 1.0,
	thorn = {every = 240.0, per = 100.0, most = 0.06, pace = 0.5, reach = 2.6}}
# BUILDINGS
grove = {name = "Olive grove", cat = "Production", size = 2, hp = 200, power = 0, kind = "grove", cost = {plate = 10, water = 40}, tech = "groves", desc = "Heals the land within 26 m."}
# TECHS                                                            TOP: grove = 3.6
groves = {name = "Olive groves", level = 4, cost = 16000, items = {water = 200, plate = 200}, desc = ""}
```
- Produces, `NativeLand` (`RefCounted`): `setup(land: Gd<NativeTerrain>, seed: i64)`, `tend(slice: i64, spice: Gd<NativeSpice>, fac: Gd<NativeFactory>, spent: f32, dig: PackedFloat32Array, heal: f32, wither: f32)`, `settle(spice, fac, spent, dig)`, `fix(v: f32)` (sets every cell, stops nothing), `at(p: Vector2) -> f32` (bilinear, `sample` of `garden.rs` made `pub`), `#[var] level: f32` (height of open water), `bytes() -> PackedByteArray` (65536 bytes, `life * 255`), `fill(b: PackedByteArray)`, `drain(most: i64) -> PackedByteArray` (triples `u16 cell, u8 life` where `|life - sent| > 0.04`, at most `most`, carrying on where the last call stopped), `apply(b: PackedByteArray)`, `map_rgba(alive: Color, dry: Color) -> PackedByteArray`; in Rust `pub fn green(v: f32) -> f32` and `pub fn dry(v: f32) -> f32`
- Produces, `NativeFactory`: **`hinder(id: i64, factor: f32)`**, `feel(land: Gd<NativeLand>, n: PackedFloat32Array)`, `felt(id: i64) -> Vector2` (pace, gift), `dry_streams(land: Gd<NativeLand>, below: f32) -> PackedInt32Array`
- Produces, `NativeSpice.grow_on(part: f32, land: Gd<NativeLand>, more: f32)`; `NativeGarden.follow(land: Gd<NativeLand>) -> bool` (true when something changed enough to draw)
- Produces, GDScript: **`Factory.hinder(id: int, by: String, factor: float) -> void`** and `Factory.hindered := {}` (id -> {by: factor}). Plagues use `fac.hinder(id, "frog", 0.0)`, `fac.hinder(id, "locust", 0.1)`, `fac.hinder(id, "blood", 0.0)` and `1.0` to end it. Nobody else calls `nat.hinder`.

**What is reckoned** (one place, `land.rs`):
- Target of a cell = the formula of today's `NativeGarden.tend`, moved unchanged: `smooth(-0.55, 0.05, order + 0.62 - spent^0.7 * 1.05)`, on a manna field at most `0.10 + 0.90 * smooth(0, 0.65, ratio)`, times `1 - strength * smooth(reach, reach * 0.35, d)` for every source; then plus `Σ by * smooth(26, 10, d)` over all groves, at most 1.
- It moves toward the target by at most `2 / heal` up and `2 / wither` down per visit. `slice` 0 to 19 covers rows `slice * 256 / 20` until `(slice + 1) * 256 / 20`, so every cell is visited once in 20 ticks.
- `green(v) = smooth(0.45, 0.65, v)`, `dry(v) = smooth(0.45, 0.25, v)`. At 0.45 the land gives and takes nothing.
- Sources and groves come straight from `NativeFactory`, no loop in GDScript: `add` gets an eighth number `air`: `0.8` for `def.power < 0` unless the type is in `LAND.clean`, `-0.6` for kind `grove`, else 0. Reach of a source is `10 + size * 5`. `dig` is `[x, z, reach, strength]` per harvester that digs: 34 for `Data.GIANTS`, else 15, strength 0.9. A cell whose factor has fallen below 0.02 skips the remaining sources.

**What machines feel** (`feel`, after slice 19), `n = [more, fast, lily]`, by the life at the machine's middle:

| Kind | `pace` | `gift` |
|---|---|---|
| Crafter | `1 + fast * dry` | `more * green` |
| dew lily (Miner, product water), Wind | `1 + lily * (green - dry)` | 0 |
| all others | 1 | 0 |

`craft` gets `dt * k * pace * hinder`. A finished craft adds `gift` to `luck`, at 1 it gives one more of the recipe's first output and takes 1 off (counted in `made`). No dice, `luck` is not saved. So that 12 % is not lost to whole ticks, a finished craft takes 1 off `acc` instead of clearing it, and starting the next one no longer clears it; `acc` goes to 0 when the machine starves, is full or gets another recipe. Miner and Wind multiply rate and power. `hinder` also multiplies the gain of Solar, Derrick and Burner.
Streams: a parallel `slow: Vec<f32>` (1.0 by default, set back in `add`), `Bld` stays 32 bytes. In `belts()`: a tile with `slow == 0` is skipped even with `prog` at 1; else `prog += speed * slow`.

- [ ] **Step 1: Write the failing tests.** `sim()` in `tests/unit.gd` gains one line, `s.parts.land.fix(0.45)`, once Task 2 exists, so that every older test measures on neutral land; no older assertion changes.

```gdscript
func test_land_map() -> void:
	# two NativeLand, same terrain, spice, factory with 6 smelters at (300, 0): after settle() bytes() are equal; at((300, 0)) < 0.25; at((300, 120)) equal to a land without the smelters
	# after 100 passes (10 s) from fix(1.0) the cell at the smelters lost 10 / 240, within 0.01
	# a grove 6 m from them, settled: at least 0.55 more there, nothing changed 40 m from the grove. Taken down and settled: back to the old bytes
	# from fix(0.0), a grove on clean ground: 0.5 after 300 s, within 0.02, and full only after 590 s or more
func test_land_wire() -> void:
	# host land passes 60 s with drain(400) each 2 s, applied to a second land loaded from bytes(): no cell differs by more than 0.045, no message over 1200 bytes
func test_land_machines() -> void:
	# a smelter making plate, input kept full, full power, 600 s: crafts at fix(0.0) / fix(0.45) = 1.12 within 0.01, plates per craft 1.0; at fix(1.0) crafts equal, plates 1.06 within 0.005
	# dew lily: 48, 40 and 32 water a minute at 1.0, 0.45, 0.0. Wind flower: 28.8, 24, 19.2 kW
	# grow_on: a dug cell at 1.0 has 1.25 times what the same cell has at 0.45
func test_hinder() -> void:
	# 20 tiles of belt1: a tile at 0.5 lets half as many goods through in 60 s (within one), at 0.0 none, also when goods stood at its end already
	# hinder(id, "thorn", 0.5) and (id, "frog", 0.0): stands; frog 1.0: half; thorn 1.0: full, and hindered has no such id. belt2 laid over it runs at full speed. An unknown id does nothing
	# a smelter at 0.1 makes a tenth
func test_land_speed() -> void:
	# 4800 smelters, 1500 streams, 60 groves: the slowest of 20 slices plus feel and dry_streams under 0.3 ms, printed
```
- [ ] **Step 2: Run** `tests/run.sh test_land_map` and the other four. Expected: they fail, `NativeLand` is not declared.
- [ ] **Step 3: Implement** as above. `water_level` is the part of `NativeGarden.setup` that finds the height of the water; both call it, so host and clients agree. `Factory.hinder` keeps the causes and passes the smallest factor on; `Factory.remove` drops the id.
- [ ] **Step 4: Run** `tools/build_native.sh`, `cargo test --manifest-path native/Cargo.toml`, `tests/run.sh`. Expected: pass, `test_speed` prints no more than before.
- [ ] **Step 5: Commit** `The land lives and withers in the rules`.

### Task 2: The part `land`: thorns, people, pilgrims, saves

**Files:**
- Create: `scripts/sim/parts/land.gd`
- Modify: `scripts/sim/sim.gd`: `PARTS.land`, `_players` (healing), `_thirst`, `_suits`, `_count_buildings`, `_progress` (`spice.grow` becomes `spice.grow_on`), `P.land := 0.45`; `scripts/sim/spice.gd` (`grow_on(part, land)`)
- Test: `tests/unit.gd`

**Interfaces:**
- Consumes: Task 1; `Sim.mod(key: String) -> float` of feature 01, which knows only the keys in `Data.MODS`: add the rows `land_heal` and `dry_gift` there, in the form of its other rows; `Part`
- Produces, `class_name Land extends Part`: `var nat: NativeLand`, `var thorns := {}` (stream id -> true), `at(p: Vector2) -> float`, `fix(v: float)` (whole map at `v`, stands still until `fix(-1.0)`, which settles), `settle()`, `pilgrims() -> int`, `clear(ids: Array) -> int`, `level() -> float` (height of open water, for beasts and plagues)
- Action `thorns [ids: Array]`: clears at most 3 ids that are thorns within 8 m of the asker. Messages: `land [bytes]` (zero or more triples, every 2 s, to all, not sent when empty), `thorns [added: PackedInt32Array, gone: PackedInt32Array]`
- `hello() = {life = bytes ZSTD, thorns = ids}`, `keep()` the same, `take` bears a missing or wrongly sized `life` (settles) and drops ids that are not streams
- `Sim.mod` keys read here: `"land_heal"` (`tend` gets `LAND.heal / mod`, feature 19 gives 2.0) and `"dry_gift"` (`feel` gets `LAND.fast * mod`, feature 19 gives 0.0)

**Rules:**
- `_open()` runs once before the first `tick`, `hello` or `keep`: `nat.setup`, then the saved life or `settle()`, then `fac.hinder(id, "thorn", 0.5)` for saved thorns. So a new world, an old save and a loaded one all start with land that is at rest.
- `tick`: one slice; after slice 19 `fac.nat.feel`, `s._count_buildings()` when a shrine stands, and the message.
- `second()`: `streams = fac.nat.dry_streams(nat, 0.25)` (kind `belt` only, not splitters, sorters, burrows), without those indoors and those within 26 m of a grove. `_due += streams / 100.0 / 240.0`; at 1 it takes 1 off and a thorn grows on a stream picked by the part's own `RandomNumberGenerator` (seed `s.seed + 17`), if fewer than `floor(streams * 0.06)` stand. So under 17 withered tiles there is never a thorn. A thorn goes when its stream goes, when a grove stands within 26 m, or when a balm of Gilead with `fac.sat > 0.1` stands within its `range` (24 m).
- First thorn of a world (kept as `told`): toast `Thorns also and thistles. One blow clears them`, kind `info`.
- People: `_suits` sets `p.land = at(p.p2())`, 0.45 while `p.inside`, driving or riding. In `_thirst`: the drain in the sun is multiplied by `1 - 0.5 * green`; where today's rules drain nothing, on foot, not inside, not at a well, with `sunlight() > 0.3`, it drains `Data.WATER.walk * dry * mod("thirst") / _bag(p)`, so withered land dries in the shade and on rock too. In `_players`: `p.hp += 1.0 * green * dt` up to full, also right after a blow, but not above `WATER.weak_hp` while `p.water` is 0.
- `pilgrims()`: `Σ round(10 * (1 - dry(at(shrine))))`; `_count_buildings` uses it for `_pil`.
- Fields: `_progress` calls `spice.grow_on(_grow * mod("regrow") / Data.REGROW, parts.land.nat)`, which hands `LAND.field` on: 25 % more, times `green` of each cell.

- [ ] **Step 1: Write the failing tests.**
```gdscript
func test_land_thorns() -> void:
	# 400 belt1 in the open on fix(0.0): over 40 min with thorns cleared each second 39 to 41 grew (40 expected); left alone never more than 24. At fix(0.3) none. With 16 streams none in 60 min
	# goods pass at half speed under a thorn. request "thorns" from 5 m with 5 ids clears 3, from 20 m none. A balm with power clears its 24 m within 2 s, without power it does not. A grove: none within 26 m
func test_land_thorns_saved() -> void:
	# save and load: same thorns, still half speed, land bytes equal. A stream with a thorn removed: thorn gone, told in "thorns". Junk in keep (life of 5 bytes, thorns = ["x", -1, 1e9]) loads
func test_land_old_world() -> void:
	# a save without parts.land opens with bytes() equal to settle(); hello() has 65536 bytes unpacked; no thorn in the first second
func test_land_people() -> void:
	# clock 0.5, 10 s: in the open at 1.0 water falls by 1.0, at 0.45 by 2.0, at 0.0 by 2.0; on the plateau's rock at 0.0 by 2.0, at 0.45 by 0. At clock 0.0, inside or beside the shack nothing falls at 0.0
	# hp 50 with hurt_t = 9: 60 after 10 s at 1.0, 50 at 0.45. Water 0 and hp 20 at 1.0: rises to weak_hp and stays
func test_land_shrines() -> void:   # 5 shrines: 50 pilgrims at 0.45 and 1.0, 0 at 0.0
```
- [ ] **Step 2: Run** each. Expected: fail, `parts.land` missing.
- [ ] **Step 3: Implement**, then add the `fix(0.45)` line to `sim()`.
- [ ] **Step 4: Run** `tests/run.sh`, `tests/saves.sh`, `tests/net.sh`. Expected: pass.
- [ ] **Step 5: Commit** `Withered land bears thorns, living land keeps people`.

### Task 3: What a player sees and does

**Files:**
- Create: `scripts/client/features/land.gd`
- Modify: `scripts/client/world.gd` (`FEATURES.land`, `blow`, `of_machine`), `scripts/client/feature.gd` (four virtuals), `scripts/client/garden.gd` (`_tend` becomes `follow`), `scripts/client/player.gd` (`_cut`, the mining stroke in `_physics`), `scripts/client/hud.gd` (`_machine`, `_map`, `_draw_map`)
- Test: `tests/unit.gd`

**Interfaces:**
- Consumes: Task 2's messages; `Feature`
- Produces, `Feature` virtuals, all empty by default: `blow(at: Vector3, way: Vector3, most: int) -> void` (a blow of this player landed), `of_machine(b: Factory.B) -> Control` (something for the head of its window, else null), `on_map(m: Control, to_map: Callable, k: float) -> void`, `map_side(v: VBoxContainer) -> void`
- Produces, `World.blow(at: Vector3, way: Vector3, most := 1)`: asks every feature. The jawbone (04) calls it with `most = 3`. `World.of_machine(b) -> Control`: the first that is not null
- Produces, feature `land`: `nat: NativeLand` (the guest's copy, on the host's own client too), `thorns := {}`

**Behaviour:**
- `hello` loads the map and calls `w.garden.follow(nat, true)`; message `land` applies and lets the garden follow at its own pace (TICK 0.7 s). `Garden._tend`, its heat list and `_hot` go; `waste` for staged pictures stays. A garden set up before `hello` arrives shows full life behind the loading cover.
- `blow`: thorns whose stream's middle lies within `LAND.thorn.reach` 2.6 m of the player in the half plane in front (`cos > 0.2`), nearest first, at most `most`. They go at once (a burst of `w.fx.burst("step", at)`, `Sfx.play("thorn", at)`), `Net.send("thorns", [ids])`. An id cleared here is not drawn again if an older message names it, until the host's `gone` arrives or 3 s pass.
- `_cut` calls `w.blow(pos, fwd())` when the blade lands, whether or not it hits anybody. The mining stroke calls it at the moment its burst shows.
- Machine window: `_head(c, b.def.name, w.of_machine(b))`. A drawn leaf (`UI.GOOD`) or thorn (`UI.RUST`), 18 px, and beside it, from `nat.at(b.center())`: crafters `6 % more` or `12 % faster`, dew lily and wind flower `20 % more` or `20 % less`, a shrine `4 of 10 pilgrims` (leaf when full, else thorn). Rounded to whole per cent; at 0 nothing stands there.
- Map: under the legend a row `Land` with `UI.toggle`, off at first, kept while the game runs. On, `on_map` draws the map under the buildings: `map_rgba(UI.GOOD, UI.RUST)`, alpha `0.55 * green` or `0.55 * dry`, nothing between. The image is made when it is switched on and after each `land` message while the map is open.
- Thorns: one `MultiMesh` of the model `thorn`, capacity 512, rebuilt only when one comes or goes, standing on `b.data.xf` with a turn and size (0.85 to 1.15) from the id. A new one grows over 6 s, at most 8 grow at once, others stand at once. Shown once in `warm`.

- [ ] **Step 1: Write the failing test** `test_land_blow`: the choice of thorns is `static func reach(thorns: Array, at: Vector2, way: Vector2, most: int) -> Array` in the feature's script (`[[id, Vector2]]` in, ids out): one behind is left, one at 2.7 m is left, of four in front the nearest, with `most` 3 the nearest three.
- [ ] **Step 2: Run** `tests/run.sh test_land_blow`, see it fail, implement, see it pass.
- [ ] **Step 3: Run** `tools/check.sh`, `tests/opening.sh`, `tests/pad.sh`, `tests/title.sh`. Expected: as before.
- [ ] **Step 4: Commit** `Everybody sees the land the host sees`.

### Task 4: Grove, thorn, their sounds, and looking at them

**Files:** Modify `tools/blender/eden.py` (`grove`, `thorn`), `tools/audio/synth.py` (`sfx`), `scripts/client/stage.gd` (`tended`), `scripts/client/director.gd` (`SHOTS`, `prepare`), `docs/ART_GUIDE.md` (one row in the table of shapes) / Create `assets/models/grove.glb`, `thorn.glb`, `assets/icons/grove.png`, `assets/audio/thorn.ogg` through the tools

- [ ] **Step 1: Models**, `python tools/blender/eden.py grove thorn`.
  - `grove` (4 x 4 m, 3.6 m high, front +Y): a knee-high round wall of loose pale stones, open in front; three young olive trees with twisted `bark` trunks and light `leafcrown` crowns of different height; between them a clay jar with a little water (`sea`) and a woven straw hive (`wool` rings, `gild` rim round its hole), which says where the bees live.
  - `thorn` (2 m long, 0.9 m high): three briar canes in dark `stem` arching from bank to bank over a stream, pale `sail` spikes as long as a finger, two thistle heads in `petal`. The channel stays visible between them.
- [ ] **Step 2: Icon**, `python tools/blender/icons.py grove`. The technology uses the same picture.
- [ ] **Step 3: Sound**, `thorn` in `sfx()`: 0.4 s, a dry snap of `wood(.10, 880, 70, 21)`, two softer ones 40 and 90 ms later, over a rustle of filtered noise 1800 to 6500 Hz. `python tools/audio/synth.py sfx`.
- [ ] **Step 4: Staged pictures** `dressed` and `subdued`: `Stage.base(s)`, then `Stage.tended(s, true)`: groves on every free 2 x 2 place on a grid of 16 m within 80 m of home, or `false`: none, and 24 thorns on the first streams `dry_streams` names; both end with `parts.land.settle()`. Same camera as `factory`.
- [ ] **Step 5: Look.** `tools/look.sh /tmp/a.png grove grove:140 thorn`, then `tools/shot.sh /tmp/land 1600x900 dressed subdued`. Wanted: the same base reads at a glance as a garden or as a workshop on bare ground, thorns can be found from 20 m, no black, the marble streams still show which way they run. `EXTRA="--near grove:1.0,thorn:0.6 --count 1"` with `works` shows them beside other buildings. Then the window of a smelter on each land and the map with `Land` on, through `tests/ui.sh`. Correct until it holds.
- [ ] **Step 6: Commit** `Olive groves and thorns`.

### Task 5: Two clients, balance, docs

**Files:** Create `tests/crew/thorns.gd` / Modify `tests/balance_sim.gd`, `tests/balance.sh`, `docs/BALANCE.md`, `docs/GAME_DESIGN.md`, `docs/ARCHITECTURE.md`, `docs/NETWORKING.md`, `docs/PERFORMANCE.md`, `README.md`

- [ ] **Step 1: Scene `thorns`.** Host: `land.fix(0.0)`, a row of 40 streams, a thorn set on two neighbours through the part, `b.mark("grown")`. Guest: sees both within 3 s; its `nat.at` there is under 0.05; walks to them, looks at them, one blow with the pick's stroke: one thorn left on the guest at once, on the host within 1 s and at full speed there. A second blow: none. Then the host settles the land: the guest's map follows within 5 s, no cell off by more than 0.045. Run `tests/crew.sh thorns` three times.
- [ ] **Step 2: The bot.** `land=dress` and `land=subdue` are read as words before `c[...] = float(...)`. `alive = 0` for subdue; for dress, once `groves` is known, `min(1, groves * 12 / machines)`. Without `land=` nothing changes and the technology is not bought. With it: crafter output `* (1 + 0.06 * alive)`, `boost * (1 + 0.12 * (1 - alive)) * (1 - 0.04 * (1 - alive))`, wind flowers and dew lilies `* lerp(0.8, 1.2, alive)`. The dress bot buys the technology and builds a grove (its cost, one placement) whenever `groves * 12 < machines` and 40 water are there. In `subdue` shrines count `* smoothstep(0.25, 0.65, to)` with `to = smoothstep(-0.55, 0.05, 0.62 - spent^0.7 * 1.05)`.
  A trial of exactly this with the numbers above gave (hours): as now 32.6, 33.4, 31.9, 33.2; dress 32.3, 33.8, 32.1, 31.4; subdue 31.9, 34.1, 31.9, 31.9 for crews of 1, 2, 4, 8.
- [ ] **Step 3: The gate.** `tests/balance.sh` without arguments plays all three ways for all four crews, fails outside 30 to 75 h and when dress and subdue of a crew differ by more than 12 %. With arguments it plays what it is given, as before. If it fails, change `Data.LAND`, `more` and `fast` first, and the unit tests with them.
- [ ] **Step 4: Run** `tests/frames.sh` before and after: average frame and tick on the city at most 0.3 ms more. `tests/opening.sh`, `tests/play.sh`, `tests/net.sh`, `tests/feel.sh`, `tests/server.sh`, `tests/defence.sh`. Expected: all pass, `play.sh` within 10 % of its former time.
- [ ] **Step 5: Docs.** GAME_DESIGN: a short section "To dress it or to subdue it" with the table of the spec. BALANCE: the three-way table and `LAND` under "Levers". NETWORKING: rows for `land` and `thorns`. ARCHITECTURE: `NativeLand` is the host's, the garden follows; `Factory.hinder` for anything that slows one tile or machine. PERFORMANCE: the garden's line, now a slice per tick. README: one sentence on groves among the features.
- [ ] **Step 6: Commit** `Either way of living with the land can win`.

## Departures from the spec
- **The home is no longer spared.** Today's picture leaves out everything within 81 m of the middle, where nearly all machines stand. Kept, the choice would touch almost nothing. A new home withers under its first smelters, and the first groves are the answer.
- **Dew lilies do not smoke** (`LAND.clean`). They count as power users today, so every lily would sit on land it had killed itself and never give its 20 % more.
- **Smooth between the limits** goes through a neutral point at 0.45: bees fade out from 0.65 to 0.45, haste fades in from 0.45 to 0.25. A machine has one gift at a time, so its window can show one sign and one number.
- **Thirst "as in full sun" holds by day only.** Nights, rooms, wells and vehicles stay free. Otherwise nobody could work at a home without groves before the first dew lily, which comes a rank earlier than groves.
- **Thorns count from 17 withered stream tiles on**: 6 % of fewer is less than one.
