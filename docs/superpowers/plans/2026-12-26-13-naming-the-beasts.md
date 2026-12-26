# Naming the Beasts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eight kinds of beasts live where the land is alive, whoever meets one first names its kind for everybody, and a named one can be tamed and helps in its own way.
**Architecture:** `NativeHerd` in Rust walks all beasts on the host, over feature 17's land map, and packs them per player. The part `beasts` holds names, taming and the eight helpers. The feature `beasts` gives the packets to `NativeHerdView`, which fills one MultiMesh per kind; a case in the surface shader moves legs, necks and wings.
**Tech Stack:** Rust (GDExtension), GDScript, Godot shaders, Blender as code, numpy sounds.
**Spec:** docs/superpowers/specs/2026-12-26-13-naming-the-beasts-design.md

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
1. Two people press E at the same beast in the same moment: both see the field, one loses what they typed, or both names land (Task 2 `test_name_race`, Task 5 scene `naming`).
2. A name with line breaks, brackets, braces or invisible letters breaks a prompt, the chronicle or the key hints (Task 2 `test_name_clean`).
3. The pack is over its limit after the ass is sent off, or goods vanish (Task 2 `test_helpers`).
4. A tame beast is stuck behind a wall, lost after a flight, or doubled after leaving and coming back (Task 1 `test_herd_follow`, Task 2 `test_tame`).
5. No beast is ever met, because a grown home has withered everything around it (Task 1 `test_herd_place`, Task 5 `tests/play.sh`).

---

### Task 1: The herd walks (native)

**Files:**
- Create: `native/src/herd.rs`
- Modify: `native/src/lib.rs` (`mod herd;`), `native/src/factory.rs` (`pub fn built(&self, x: i32, y: i32) -> bool`, `pub fn machine_near(&self, x: f32, z: f32, r: f32) -> bool` for anything but streams), `scripts/data.gd` (`BEASTS`, `HERD`)
- Test: `tests/unit.gd`, `#[cfg(test)]` in `native/src/herd.rs`. The walking itself is a plain struct that asks the world through a small trait (height, life, water, building at), so Rust tests need no engine

**Interfaces:**
- Consumes (feature 17): `NativeLand.at(p: Vector2) -> f32`, `NativeLand.level` (height of open water), `Land.fix(v)`, `Land.nat`
- Produces, data:
```gdscript
const HERD := {most = 28, near = 220.0, alive = 0.6, shy = 12.0, first = Vector2(90, 190), gone = 260.0, hear = 250.0, name = 7.0, name_time = 40.0, tame = 4.0, tame_time = 3.0, price = 5}
# order is the number on the wire. group: how many. run: m/s. say: told once when it is tamed, with the given name put in
const BEASTS := {
	lamb = {group = [3, 5], run = 7.0, say = "%s follows you. Rest beside it and it mends you"},
	hart = {group = [2, 4], run = 11.0, say = "%s follows you. You run faster beside it"},
	fox = {group = [1, 2], run = 9.0, say = "%s follows you. On open land it finds things"},
	hare = {group = [2, 4], run = 10.0, say = "%s follows you. It hears raids a minute early"},
	dove = {group = [3, 5], run = 11.0, say = "%s follows you. Kneel, and it shows you manna"},
	raven = {group = [1, 3], run = 11.0, say = "%s follows you. It cries before a serpent rises"},
	ass = {group = [1, 3], run = 7.0, say = "%s follows you. It carries 60 for you"},
	lion = {group = [1, 2], run = 9.0, say = "%s follows you. Raiders flinch at it"}}
```
- Produces, `NativeHerd` (`RefCounted`): `setup(terrain, land, seed: i64)`, `step(dt: f32, clock: f32, fac: Gd<NativeFactory>, shut: PackedInt32Array, folk: PackedFloat32Array, scares: PackedFloat32Array)`, `spawn(kind: i64, at: Vector2, n: i64) -> i64` (id of the first), `tame(id: i64, peer: i64)` (0 frees it), `remove(id: i64)`, `errand(id: i64, at: Vector2, stay: f32)`, `bed(id: i64, at: Vector2)` (`Vector2.INF`: none), `scare(at: Vector2, reach: f32)`, `near(at: Vector2, reach: f32) -> PackedInt32Array`, `row(id: i64) -> PackedFloat32Array` (`[kind, x, z, yaw, gait, tame peer]`, empty if unknown), `count() -> i64` (wild ones), `rows(eye: Vector2, reach: f32) -> PackedByteArray`
- `folk`: `[peer, x, z, on foot 0/1, clean 0/1]` per person, `shut`: tiles `x, y` of rooms, passed when they changed; `scares`: `[x, z, reach]`
- **Row on the wire**, 10 bytes: `u16 id`, `u8 kind` (bit 7: tame), `u16 x`, `u16 z` (`(v + 1024) * 32`), `u8 yaw` (256 to a turn), `u8 gait` (0 stand, 1 graze, 2 walk, 3 run, 4 lie, 5 fly), `u8 height` over the ground in 0.1 m. In front of all rows `f32 stamp`. At most 36 rows are 364 bytes

**How they live** (step of 0.2 s, own `Dice` from the seed, so tests repeat):
- **Coming.** Once a second, if fewer than 28 wild ones live: a random person, a random place 90 to 190 m away that is no nearer than 90 m to anybody, `land.at > 0.6`, not rock, 0.4 m above `level`, slope under 0.5, no machine or room within 12 m; up to 12 tries. Kind: the one with the fewest alive, a tie by dice, so all eight are met. Number from `group`, never above 28 in all. They stand 2 to 5 m apart.
- **Being.** A group has a middle that wanders 10 to 25 m every 20 to 60 s, over ground that a group may be spawned on. Each beast grazes 6 to 20 s, looks up, walks at 1.2 m/s to a place within 6 m of the middle. Doves and ravens hop on the ground and fly 3 to 9 m high when they flee or move more than 8 m.
- **Night** (clock over 0.80 or under 0.24): they lie down. A group of lions within 80 m of lambs goes to them first and lies within 3 m.
- **Fleeing.** `scares` are given by the part: a running person 14 m, a harvester or flyer 30, a serpent 60, a raider 20, a blow 6. The whole group runs away from it for 5 s at `run`, bending round machines, and its middle moves 40 m that way. Somebody who walks may come up to 2 m.
- **Going.** A wild beast is removed when it is more than 260 m from everybody, or stands on land under 0.5 for 60 s and nobody is within 60 m. New machines within 12 m scare it.
- **Never** does a wild step end within 12 m of a machine, in a room, in water or on land under 0.45 (it turns by 40 degrees, up to 8 times, then stands).
- **Tame.** On foot its person is followed: 2.5 m behind and to one side, at most 12.5 m/s, sitting still once within 3 m. It goes round tiles with buildings, not round rooms' doors. Is the person not on foot, it lies down where it is. Farther than 60 m from somebody on foot, or stuck for 3 s, it is put 8 m behind them. With a `bed`, it goes there and lies down, and is put there when stuck. `errand`: goes there (birds fly, 6 m high, and circle), stays, comes back.

- [ ] **Step 1: Write the failing tests.** Rust: `row_fits` (every field survives, x of -1023.9 and 1023.9), `step_is_quick` (36 beasts among 4800 made-up machines, under 0.1 ms a step in release, printed).
```gdscript
func test_herd_place() -> void:
	# fix(1.0), person at (300, 0), 200 s: 20 to 28 beasts, at least 6 kinds, none ever spawned within 90 m of the person. All steps: none within 12 m of any of 20 machines, none in water, none on rock when it appeared
	# fix(0.0): none in 200 s. A base with 40 smelters at home, land settled, person at home: at least 5 within 220 m after 120 s
func test_herd_flee() -> void:   # a running person at 13 m: the whole group is over 30 m away after 5 s. Walking up to 3 m: it stays
func test_herd_night() -> void:   # clock 0.9, 60 s: all lie (gait 4). A lion spawned 60 m from lambs lies within 3.5 m of one
func test_herd_follow() -> void:
	# tame, the person runs 200 m: never over 20 m behind, ends within 4 m. Through a wall without a way: beside them within 4 s. Vehicle: it stays and lies. Back on foot 300 m away: within 10 m after 1 s
	# errand 100 m away for 6 s: there within 12 s, back within 30 s. bed: within 1.5 m of it, lying
func test_herd_same() -> void:   # two herds, same seed and steps: equal rows()
```
- [ ] **Step 2: Run** `tests/run.sh test_herd_place` and the rest. Expected: fail, `NativeHerd` unknown.
- [ ] **Step 3: Implement**, `tools/build_native.sh`. **Step 4: Run** `cargo test --manifest-path native/Cargo.toml`, `tests/run.sh`. Expected: pass.
- [ ] **Step 5: Commit** `Beasts walk where the land lives`.

### Task 2: Names, taming, helpers, saves

**Files:**
- Create: `scripts/sim/parts/beasts.gd`
- Modify: `scripts/sim/part.gd` (`swift`, `pack_room`), `scripts/sim/sim.gd` (`PARTS.beasts`, `pack_max`, both uses of `Data.PACK`, `_enemy` before `e.state = "wind"`), `scripts/net.gd` (channel 5 beside `_tb`), `native/src/spice.rs` (`richest`)
- Test: `tests/unit.gd`

**Interfaces:**
- Consumes: `Part`, `Sim.happen`, `Sim.chief()`, `Sim.mod("raids")` (01), `Land` (17)
- Produces: `Part.swift(p: Sim.P) -> PackedByteArray` (5 times a second, may be lost, default empty) and `signal swift(id: String, b: PackedByteArray)` in `Net` (own client by call, others by an `unreliable_ordered` RPC on channel 5; not sent when empty); `Part.pack_room(p: Sim.P) -> int` (default 0) and `Sim.pack_max(p: Sim.P) -> int` = `Data.PACK` plus all of them
- Produces, `class_name Beasts extends Part`: `herd: NativeHerd`, `names := {}` (kind -> `[name, by, day]`), `asks := {}` (kind -> `[peer, seconds left]`), `tame := {}` (person's name -> kind), `mine := {}` (peer -> beast id), `static clean(t: String) -> String`, `called(kind: String) -> String` (the name or `a beast without a name`), `static many(n: String) -> String` (`n + "s"`), `bring(kind: String, at: Vector2, n: int)` (feature 19 uses it), `flinch(e: Sim.Ent) -> bool`
- `NativeSpice.richest(p: Vector2, reach: f32) -> Vector2`: middle of the cell with the most manna on a claimed field, `Vector2.INF` if all are under 6 % of what they held

| Action | Does |
|---|---|
| `name_ask [id]` | Beast within 9 m, its kind without a name. Nobody asks: the kind is theirs for 40 s. The same person asking again starts the time again |
| `name_give [kind, text]` | Only from the one who asked, within the time |
| `name_drop [kind]` | The field was closed, the kind is free at once |
| `name_set [kind, text]` | Only from `Sim.chief()`. `""` takes the name away. Keeps `by` and `day` if there was one |
| `tame [id]` | Beast within 6 m, named, wild; 5 `raw_spice` in the pack; on foot; no beast yet |
| `send_off []` | Theirs is wild again, where it stands |
| `scout []` | Dove only, once in 10 s |
| `shoo []` | A blow: `herd.scare(p.p2(), 6)`. Beasts take no harm |

| Message | Layout |
|---|---|
| `naming` | `[kind, ok: bool, who: String, left: float]` to the asker. Not ok: `who` is finding a name now |
| `named` | `[kind, name, who]` to all. `name = ""`: taken away |
| `scouted` | `[at: Vector2]` to the dove's owner, `INF`: nothing within 150 m |

- `state() = {names, tame = {peer: [id, kind]}}`, `hello` the same. `keep() = {names, tame, fox}`; `take` drops unknown kinds and names that `clean` changes to under 2 letters.
- **`clean`**: control characters, line and paragraph breaks become a space; zero width and direction marks (U+200B to 200F, 202A to 202E, 2060 to 2069, FEFF) go; `[...]` and `<...>` tags go, then every left `[ ] < > { }`; runs of spaces become one; ends stripped; cut to 24 letters and stripped again.
- **Refused** with a toast to the asker, the kind stays theirs until the time is over: under 2 letters `Two letters at least`; another kind has it, whatever the case, `That name is taken`; it is the name of somebody in the crew with `fair == false`, `%s would rather not be a beast`.
- **Given**: `names[kind] = [name, p.name, day]` with `day = int(s.time / 1440.0 + 0.30) + 1`, message `named`, `s.happen("named", p.name, [kind, name])` (the chronicle reads the last entry). When the asker leaves, the kind is free.
- **Taming** takes the 5 manna, `herd.tame`, toast `BEASTS[kind].say % name` to the owner. `left` removes the beast and keeps `tame[name]`; `joined` spawns one beside the arrival and tames it. At clock over 0.80 or under 0.24, with the owner within 40 m of their bed: `herd.bed(id, beside the bed)`; in the morning `INF`.
- **Scares** each step: people with `run and moving` (not towards their own beast), vehicles with somebody in them and digging harvesters, serpents, enemies.

**Helpers** (all in the part unless a hook is named; owner = whoever has that kind):

| Kind | Rule |
|---|---|
| ass | `pack_room` 60. Sent off with more than 120 in the pack: nothing is lost, nothing more goes in |
| dove | `scout`: `richest(p.p2(), 150)`, `errand(id, at, 6)`, message `scouted` |
| raven | Each tick, for every serpent in `approach` whose `target` is within 120 m of the owner: `eta = max(0, d - 60) / 15 + (min(d, 60) - 5) / 20`. At 8 s or less, once per serpent: toast `%s cries out. A serpent is under you`, kind `worm`, `fx("raven", place of the raven)` |
| fox | Time runs while the owner is on foot, out of doors and over 135 m from home. At 300 s: `errand` 25 m ahead for 3 s, then 3 `ore_fe` or `ore_cu` by dice, or, from rank 2 on in 15 of 100, 19 `gear` (150 talents, as much as a scale). Into the pack, no more than fits. Toast `%s brought %d %s` |
| hart | client: 12 % faster while running within 12 m of it |
| hare | `raid` empty, `level >= 3`, `raid_t / (hostility() * mod("raids")) <= 60`, once per raid: toast to the owner `%s pricks up its ears. A raid in a minute` |
| lamb | Beast within 4 m, owner not moving, on foot, alive: `hp += 3 * dt` to the full, also right after a blow |
| lion | `_enemy`, where a blow at a person or building begins: `if parts.beasts.flinch(e): e.state = "stagger"; e.t = 0.0; e.cd = d.cd; return`. True once for each enemy id within 8 m of an owner who is on foot with the lion within 12 m. `fx("lion", ...)` at most every 4 s |

- [ ] **Step 1: Write the failing tests.**
```gdscript
func test_name_race() -> void:
	# A and B ask for one kind in one tick: A gets [kind, true, ..., 40], B [kind, false, "A", <= 40]. B gives a name: refused. A gives "Kevin": names[kind] == ["Kevin", "A", 1], everybody gets "named" once, happen "named" once
	# silent for 40.2 s: B can ask. A leaves or drops: B can ask at once. A named kind cannot be asked for
func test_name_clean() -> void:
	# "  Ke\nvin " -> "Ke vin"; "[b]Bob[/b]" -> "Bob"; "{use}" -> "use"; "a\u202eb" -> "ab"; 40 letters -> 24; "\u200b" and "x" refused; "KEVIN" for a second kind refused; the name of B with fair false refused, with fair true allowed
func test_name_host() -> void:   # peer 2 sending name_set changes nothing; the chief renames, then takes it away: called() == "a beast without a name", and it can be asked for again. Saved and loaded: equal
func test_tame() -> void:
	# without a name, with 4 manna, from 7 m, with a beast already: refused, nothing taken. With 5: pack empty, state has it. leave and join: exactly one beast of theirs, beside them. Save, load, join: the same
	# at clock 0.9 beside their bed within 30 s. send_off: wild, tame empty
func test_helpers() -> void:
	# pack_max 180 with an ass, 120 after send_off with 170 still in the pack, withdraw then gives 0
	# lamb: hp 50 to 80 in 10 s at rest with hurt_t = 20, 50 when moving. Fox: 1500 s outside: five finds, each 3 ore or 19 gears, none at home. Dove: the richest cell within 150 m by a full search
	# raven: a serpent sent at the owner: warned once, 7 to 9 s before "emerge". Hare: raid_t set to 100 * hostility(): told at 60 s, within 1.1, once. Lion: 5 raiders around the owner: each first blow is missing, each second one lands
func test_swift() -> void:   # swift(p) holds only beasts within 250 m, is under 1200 bytes, and is empty for somebody 600 m away
```
- [ ] **Step 2: Run** them. Expected: fail. **Step 3: Implement.**
- [ ] **Step 4: Run** `tests/run.sh`, `tests/net.sh`, `tests/raid.sh`, `tests/saves.sh`. Expected: pass.
- [ ] **Step 5: Commit** `Whoever meets a beast first names it`.

### Task 3: Meeting them

**Files:**
- Create: `scripts/client/features/beasts.gd`
- Modify: `native/src/herd.rs` (`NativeHerdView`), `scripts/client/feature.gd` (`swift(b)`, `pace() -> float` = 1, `marks() -> Array` = []), `scripts/client/world.gd` (`FEATURES.beasts`, `pack_max()`, `Net.swift`), `scripts/client/player.gd` (`_physics`: `sp *=` every `pace()` when `run`), `scripts/client/guess.gd` (`withdraw`), `scripts/client/hud.gd` (`Data.PACK` in `r_pack.value` and `GAUGES.pack`, `_marks`, a button in the head of `_deeds`), `scripts/client/warm.gd` (`TABS`)
- Test: `tests/unit.gd`

**Interfaces:**
- Consumes: Task 2; `Feature.blow`, `Feature.on_map` (17)
- Produces: `NativeHerdView.heard(b: PackedByteArray)`, `step(dt: f32, terrain: Gd<NativeTerrain>) -> i64` (bit per kind with something to draw), `buffer(kind: i64) -> PackedFloat32Array` (16 numbers each: 3x4 matrix, then `[stride phase, stride 0..1, neck -1..1, lying 0..1 or flying 1..2]`), `seen() -> PackedFloat32Array` (`[id, kind, x, y, z, tame]`); shown 0.25 s behind the newest stamp, smooth between rows, legs by the way covered, every change of pose over 0.35 s. `World.pack_max() -> int`

**Behaviour:**
- **Aim**: a beast within 7 m and 12 degrees of the view, nearest to the middle. No name, not running: `{use = "name", id, kind, text = "Name this beast"}`. No name and `asks` refused it: `{use = "", text = "%s is finding a name for it"}` while it lasts. Named, wild, no beast of one's own: `{use = "", text = "%s   {kneel} beside it with 5 raw manna"}`. Own: `{use = "send", text = "Send %s away"}`. Otherwise only its name.
- **Naming**: E opens the field at once and sends `name_ask`. A plate in the middle of the lower half: the picture of the beast, `UI.edit("", "Its name", ..., 260)` with `max_length = 24`, a `UI.Ring` that runs down 40 s, `Name it` and a cross; Enter gives, Escape or walking 12 m away drops. With a controller `Pad.type`. `naming` not ok closes it with the toast `%s is finding a name for it`. While it is open `busy()` is true. A refusal leaves the field and its text.
- **Everybody reads** on `named`: `And %s called it %s; and that was the name thereof.`, a toast of kind `faith`, and `Sfx.play("named")`. When a name is taken away: nothing but the name goes.
- **Taming**: kneeling within 4 m of a named wild beast with 5 `raw_spice` and no own beast: a ring (`UI.Ring`, 44 px) under the crosshair fills in 3 s, then `tame [id]`. Standing up ends it.
- **Dove**: kneeling for 1 s with nothing to tame near: `scout`, and at once the own `w.spice.nat.richest` puts a mark `[place, name of the dove, UI.SPICE]` through `marks()`, gone after 60 s or within 10 m. Nothing found: `No manna near`.
- **Hart**: `pace()` is 1.12 while running with the own hart within 12 m.
- **Map**: for each group of wild beasts seen, a dot of 2.6 px in `UI.GOOD` and the plural of its name; without a name only the dot.
- **Page "Beasts"**, `page()` = `["beasts", "Beasts"]`, also a button `Beasts` in the head of Deeds: eight cards in two columns with the picture (128 px). Named: the name, `by %s, day %d`, and what it does tame (the second sentence of `say`). Not named: the picture in one flat plum tone and `a beast without a name`. For `chief`: each named card has the field with its name and `Take the name away`. Own beast: its card is lit, with `Send away`.
- **Blows**: `blow` within 4 m of a beast sends `shoo []`.
- Pack: `r_pack.value` over `w.pack_max()`, the hint says the same number.

- [ ] **Step 1: Write the failing test** `test_herd_view`: rows of a beast walking at 1.2 m/s, heard every 0.2 s with 60 ms of jitter: never jumps over 0.05 m a frame at 60 frames, 0.2 to 0.35 s behind; an id that is missing for 1 s is gone; 36 beasts step in under 0.1 ms.
- [ ] **Step 2: Run**, fail, implement, pass. Then `tools/check.sh`, `tests/ui.sh` (with the page and the naming field among the staged windows), `tests/pad.sh`, `tests/opening.sh`.
- [ ] **Step 3: Commit** `A page of beasts and a field for a name`.

### Task 4: Eight beasts to look at

**Files:** Modify `tools/blender/eden.py`, `tools/blender/icons.py` (accept `beast_*`), `shaders/surf.gdshaderinc` (`clockwork` case 27), `scripts/client/mats.gd` (`ANIM`, four `SLOTS`), `tools/audio/synth.py`, `tools/look.gd` (pose for beasts), `scripts/client/director.gd`, `scripts/client/stage.gd`, `docs/ART_GUIDE.md` / Create the eight `assets/models/beast_*.glb` and `assets/icons/beast_*.png`, sounds

- [ ] **Step 1: Models**, one part `body` each, front +Y, 3000 to 8000 triangles, `python tools/blender/eden.py beast_lamb beast_hart beast_fox beast_hare beast_dove beast_raven beast_ass beast_lion`. Round, calm toys carved with care: big soft shapes, thin legs, plain dark eyes, no mouths drawn. Only surface slots, never leaf ones (they do not run `clockwork`): `wool`, `white`, `sail`, `gild`, and new in the form of `wool`: `fawn` c98f5e, `russet` e0764a, `dusk` 5b4678, `tawny` f0bd62.
  - lamb 0.7 m, a cloud of curls, fawn face and legs. hart 1.5 m and antlers like bare olive boughs in `gild`, pale spots. fox 0.5 m, russet, a tail as long as itself with a white tip. hare 0.4 m, ears half its height. dove 0.25 m, white, fan tail. raven 0.4 m, `dusk` with a violet shine, never black. ass 1.3 m, grey violet, a pale cross on its back. lion 1.2 m, tawny, a mane like the petals of a sunflower.
  - Moving pieces through `M.rig(code, at)`: 31 and 32 front legs, 33 and 34 hind legs (left, right), 35 neck and head, 36 tail, 37 and 38 wings, `at` = hip, base of the neck, root of the tail, shoulder.
- [ ] **Step 2: Shader**, `case 27` (added to `own`): `c.x` phase, `c.y` stride, `c.z` neck, `c.w` lying or flying. A leg swings about its hip by `0.55 * stride * sin(phase + quarter of the leg)`, walking in the order 33, 31, 34, 32, trotting in pairs over 0.6, and bends back below its middle while it comes forward. The neck goes down by `1.1 * c.z` to graze, up when it looks. Lying: legs fold under, the body sinks by the height of the hip, the neck stays up by 0.4. Flying: legs tucked, wings beat by `0.9 * sin`, closed at the body otherwise. `Mats.ANIM["beast_*/body"] = 27`. The body bobs with the stride, on twos like people, its path stays smooth.
- [ ] **Step 3: Sounds** in `synth.py`, soft, in D or A: `lamb`, `hart`, `fox`, `hare`, `dove`, `raven`, `ass`, `lion`, each 0.4 to 1.6 s from `breathe` and a voiced tone (raven: two dry knocks of reed; lion: a low breath out, no roar), and `named` (three bells D, A, D over a page turning). A wild beast within 25 m calls every 20 to 50 s by day, one at a time. `python tools/audio/synth.py sfx`.
- [ ] **Step 4: Icons** `python tools/blender/icons.py beast_lamb ...`, all eight.
- [ ] **Step 5: Pictures.** `tools/look.sh` poses `stand`, `graze`, `walk`, `run`, `lie`, `fly` set `INSTANCE_CUSTOM` through a one-piece MultiMesh. Shot `beasts`: `Stage.beasts(s)` puts all eight kinds, named, in a meadow 6 to 16 m from the camera, half walking, half standing; `beasts_night`: lion beside lambs, lying; `naming`: the field open over a hart.
- [ ] **Step 6: Look** at `tools/look.sh /tmp/b.png` of all eight standing, then all eight walking, then `tools/shot.sh /tmp/beasts 1600x900 beasts beasts_night naming`, and the page through `tests/ui.sh`. Wanted: each kind known by its outline at 20 m, feet on the ground and not sliding, nothing black, no piece torn off at the hips. Correct until it holds.
- [ ] **Step 7: Commit** `Eight kinds, and not one of them has a name`.

### Task 5: Two clients, budget, docs

**Files:** Create `tests/crew/naming.gd` / Modify `scripts/client/stage.gd` (`city` gets 28 beasts), `docs/GAME_DESIGN.md`, `docs/NETWORKING.md`, `docs/ARCHITECTURE.md`, `docs/PERFORMANCE.md`, `README.md`

- [ ] **Step 1: Scene `naming`.** Host spawns two harts between both. Both walk to 5 m, look, press E in the same second: both see the field at once, within 1 s exactly one still has it, the other read who is naming. The winner types `Kevin` and Enter: both read the sentence, both prompts say Kevin. The other kneels 3 s with 5 raw manna: both clients see that beast follow for 20 m, within 5 m. The host renames it to `Karen` on the page: the guest's prompt says Karen within 1 s. The guest leaves and comes back: one Karen beside them. Run `tests/crew.sh naming` three times.
- [ ] **Step 2: Budget.** `tests/frames.sh` with 28 beasts in view against without: under 0.3 ms a frame. If over, halve triangles of the near kinds before touching their number.
- [ ] **Step 3: Run** `tests/net.sh`, `tests/feel.sh`, `tests/raid.sh`, `tests/opening.sh`, `tests/play.sh`, `tests/pad.sh`, `tests/title.sh`, `tests/server.sh`, `tests/balance.sh` (numbers unchanged). `play.sh` prints how many beasts were met; at least one within 220 m in the first ten minutes.
- [ ] **Step 4: Docs.** GAME_DESIGN: a section "The beasts" with naming and the table of helpers, and that code words never show. NETWORKING: channel 5, `Part.swift`, the three messages. ARCHITECTURE: `Part.swift`, `Part.pack_room`, `Feature.pace` and `marks` under "Adding things". PERFORMANCE: one line with the measured time. README: a sentence on naming and taming.
- [ ] **Step 5: Commit** `The beasts of the field`.

## Departures from the spec
- **"Whoever opted out of pranks is not asked about"** is read as: their name cannot be given to a beast. Everybody may name, opted out or not, for naming is a gift and nobody may be locked out of it.
- **Two kinds cannot have one name**, whatever the case. Otherwise a prompt or the map could not say which is meant.
- **28 is a limit for all wild beasts together**, tame ones (at most one per person) come on top. Beasts live only near people, so for one person it is the spec's number.
- **The raven cannot warn of a serpent that breaks out of its pit**: it does not come from anywhere, it is there at once.
- **The hare and the raven tell their owner only**, who can shout. The lamb, hart, lion and ass need no words.
- **Clients stay 0.25 s behind** on beasts and nothing predicts them, as nothing a player does depends on their exact place: distances are asked for at 7 and 4 m and believed at 9 and 6 m.
