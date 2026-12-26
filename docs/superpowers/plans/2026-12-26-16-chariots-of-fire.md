# Chariots of Fire Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Golden tracks, stops, signal lamps and burning chariots with carts that carry freight by orders, carry friends, and run them over.
**Architecture:** A native `Rails` core (graph, ways, blocks, movement) sits in `Factory.rails`, so host and clients own the same track. The part `chariots` keeps orders, loads and rules on the host, one `Ent` per chariot. The feature `chariots` runs the same core from track distance and speed, draws with MultiMeshes and judges on the victim's own machine who is run over.
**Tech Stack:** Rust (gdext), GDScript, Godot shaders, Blender as Python module, numpy sound synthesis.
**Spec:** docs/superpowers/specs/2026-12-26-16-chariots-of-fire-design.md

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
- Two chariots face each other on one line, or a track change joins two occupied blocks: nobody overlaps, each says whom it waits for (Task 1, `head_on`, `merged_blocks`).
- Track or stop is destroyed under or before a moving chariot: it stands with its load and goes on once the way is whole (Task 1 `broken_way`, Task 2 `test_chariot_broken`).
- Goods doubled or lost while loading, when the stop is full, on dismantling, or over a save (Task 2, `test_chariot_goods`, `test_chariot_save`).
- A slow line: the thrown person sees the chariot elsewhere than the host. The victim's own machine decides, the host only checks 12 m (Task 3, `tests/crew.sh chariots`).
- Somebody opted out, or already seated, carried, fallen or driving, stands on the track: pushed aside or left alone, never thrown or named (Task 2 `test_chariot_thrown`, Task 5).

---

### Task 1: `NativeRails`: track, ways, blocks, movement

**Files:**
- Create: `native/src/rails.rs` (a plain `struct Rails` with all logic and `#[cfg(test)] mod tests`, and `#[derive(GodotClass)] NativeRails` around it, base `RefCounted`)
- Modify: `native/src/lib.rs` (`mod rails;`)
- Test: `cargo test` in `native/`

**Interfaces:**
- Consumes: `NativeTerrain::height`.
- Produces. Headings are `0 = +x, 1 = +y, 2 = -x, 3 = -y`, as `Factory.DIRS`. Tiles are 2 m. Car 0 is the chariot, 1 to 4 its carts.
  - `lay(x: i64, y: i64, beacon: bool)`, `lift(x, y)`, `has_rail(x, y) -> bool`, `mask(x, y) -> i64` (bit `1 << heading` for each joined neighbour)
  - `shape(x, y) -> Vector2i`: `(kind, rot)`, kind 0 none, 1 end (also a lone tile), 2 straight, 3 curve, 4 switch, 5 crossing. rot = quarter turns of the model: end opens to `rot`, straight runs along `rot` (0 or 1), curve joins `rot` and `rot + 1`, the side missing in a switch is `rot`
  - `block(x, y) -> i64` (-1 none), `holder(x, y) -> i64` (chariot id that holds the tile's block, 0 none)
  - `put(id, x, y, carts) -> bool` (false when the block is held or the track behind that tile is shorter than the train, in both directions), `carts(id, n)`, `take_off(id)`
  - `send(id, x, y)` (goal tile), `halt(id)`, `turn(id)`, `still(id, on: bool)` (burns low: brakes, keeps everything), `reins(id, on: bool)`, `pull(id, throttle: f32, side: i64)` (-1 left, 0 ahead, 1 right at the next switch)
  - `tick(dt: f32) -> PackedInt32Array`: events as triples `[id, what, arg]`: 1 arrived, 2 way changed, 3 no way, 4 waits (arg = other id), 5 goes on, 6 way broken
  - `row(id) -> PackedFloat32Array`: `[dist, speed, x, z, yaw, rev]`, `start(id) -> Vector2i`, `way(id) -> PackedByteArray` (one heading per step from the tile under the tail), `ahead(id) -> f32` (metres it may still run)
  - `follow(id, carts, rev, start: Vector2i, way: PackedByteArray)` and `hear(id, rev, dist, speed)`, `run(dt, mine: i64)`: the client's side. Everybody but `mine` moves at the speed heard and closes `(heard + speed * age - own) * 2` per second. An error over 8 m, or a new way, jumps. `mine` moves as on the host by `pull`, limited by blocks, and closes at 0.5
  - `car(id, n) -> Vector3`: x, z, yaw. `touch(p: Vector2, r: f32) -> PackedFloat32Array`: empty or `[id, car, side, along, speed]` of the first car whose box, grown by `r`, holds `p`. Boxes: chariot with horses 1.2 m to each side, from 4.6 m before its middle to 1.4 behind, cart 1.1 by 1.8
  - `draw(clock: f32, land: Gd<NativeTerrain>) -> VarArray` of 7 MultiMesh buffers (`PackedFloat32Array`, transform plus custom data): chariot, wheel, horse, leg, cart, cartwheel, load

**Decided:**
- **Joining**: a tile joins each of its four neighbours that is rail. Two parallel lines therefore need a free tile between them. A switch lets any two of its three sides follow one another, a crossing goes straight only, an end is an end. No turn of 180 degrees while running.
- **Line**: 2 m for a straight or crossing tile, a quarter circle of radius 1 m (1.571 m) for a turn. `dist` is where the horses' noses are. Each car stands on two axles, 0.9 m before and behind its middle, its yaw from one to the other. Middles behind the noses: horses 1.6, chariot 4.6, cart n at `5.6 + 4 * n` m. Train length `7.4 + 4 * carts`. `x, z, yaw` of a row are the chariot's middle.
- **Blocks**: connected rail without the beacon tiles. Each beacon tile is a block of its own, and it is only entered together with the block behind it, both or neither. Recomputed in the first `tick` after a change.
- **Holding**: a chariot holds the blocks under it, from 1 m behind its tail to its noses, and those within its stopping distance plus 2 m ahead. A block goes to who has waited longest, then to the lower id. Not granted: it stops 1 m before the border. When a change merges blocks under two chariots both hold it, only the lower id moves until one is out. Besides that nobody drives nearer than 3 m to a car of another, whatever the blocks say.
- **Speed**: up 2, down 4 m/s², at most 14, on turns 7, `v = min(limit, sqrt(2 * 4 * way left))` for every limit ahead. Arrives when the noses are within 0.05 m of the middle of the goal tile, and stands exactly there.
- **Ways**: Dijkstra over (tile, heading). Cost metres, plus 40 for each block held by another when entered. A chariot that stands may also start from its tail with 30 m added: then it turns first. `turn` takes 2 s, the chariot changes to the other end of its carts, head and tail swap. Search is spread out: at most 1500 states a tick for all together, round robin. No way or a wait: searched again every 2 s and after a change of track. A better way is taken only while standing.
- **Under reins**: the way grows tile by tile ahead: `side` if that turn exists, else straight, else the only one. `throttle < 0` brakes. Held for 0.6 s while standing it turns the chariot round. Without a way ahead it stops at the last tile.
- **Broken**: a lifted tile under the train stops it at 4 m/s² where it is, event 6, `row` stays valid. Laid again, it goes on after the next search.

- [ ] **Step 1: Write the failing tests** (Rust, helper `line(&mut Rails, x0, y0, x1, y1)`):

```rust
#[test] fn shapes() { /* an L of 3+3 tiles, one tile added to its long leg, one more opposite */ }
// end (1, 0) and (1, 3); straight 2; curve 3 with rot such that it joins the two legs; switch 4 with the missing side; crossing 5; lift one: the crossing is a switch again
#[test] fn crossing_goes_straight() {} // a plus of 5 tiles: a way from west to north does not exist, from west to east it has 4 steps
#[test] fn shortest_way() {}   // ring of 40 by 10 tiles, goal nearer by the left: way().len() is the shorter side; with that side's block held by another by the longer one if it is less than 40 m longer
#[test] fn broken_way() {}     // tile lifted ahead: stops before it, event 3; laid again: event 2 within 2.2 s, arrives. Tile lifted under a cart: event 6, speed 0 within 14/4 + 0.1 s
#[test] fn never_too_fast() {} // speed <= 14, change per tick <= 2*dt up, 4*dt down, <= 7 on every turn, stands at the goal within 0.05 m
#[test] fn three_blocks_ten_minutes() {} // loop of 120 tiles, 3 beacons, 2 chariots with 2 carts, goals round and round, 6000 ticks of 0.1: at no tick a block with two holders, each arrives at least 8 times
#[test] fn two_blocks_wait() {} // the same loop with 2 beacons: no overlap, and within 60 s event 4 names the other
#[test] fn head_on() {}        // one line, a beacon in its middle, goals at the opposite ends: both get event 4, cars never nearer than 3 m
#[test] fn merged_blocks() {}  // beacon lifted between two running ones: no car nearer than 3 m for 60 s
#[test] fn turns_round() {}    // dead end: send it back: 2 s standing, then head and tail are swapped and it arrives
#[test] fn client_follows() {} // a second Rails fed by hear() every 0.2 s, 0.1 s late: within 0.5 m at an even 14 m/s, within 1.5 m always
#[test] fn fast_enough() {}    // 6000 tiles, 80 beacons, 16 chariots with 4 carts under way, 2000 ticks: prints the average; asserts < 0.2 ms with --release (skipped under debug_assertions)
```
- [ ] **Step 2: Run** `cd native && cargo test --locked rails`. Expected: does not compile, `Rails` missing.
- [ ] **Step 3: Implement** `Rails` with flat arrays: `tiles: FxHashMap<(i32, i32), u32>` to a slot with mask, beacon and block, scratch buffers for the search kept between calls, one `Vec<Train>`. No allocation in `tick` when nothing changes.
- [ ] **Step 4: Run** `cargo test --locked rails` and `cargo test --release --locked rails::tests::fast_enough -- --nocapture`. Expected: all pass, average printed below 0.2 ms.
- [ ] **Step 5:** `tools/build_native.sh`, `tools/check.sh`, commit.

---

### Task 2: Track, stops and chariots in the rules

**Files:**
- Create: `scripts/sim/parts/chariots.gd` (`extends Part`)
- Modify: `scripts/data.gd`; `scripts/sim/factory.gd` (`can_place`, `add`, `remove`, `worth`, `machines`, new `RAILS`, `low`, `rails`); `native/src/factory.rs` (`Kind::Rail`, `Kind::Stop`); `scripts/sim/sim.gd` (`PARTS`, `_build`, `remove`, `_bite`, `seat_pos`); `scripts/wire.gd` (`KINDS`, `STATES`); `scripts/client/world.gd` line of `badd` that replaces a belt
- Test: `tests/unit.gd`

**Interfaces:**
- Consumes: Task 1. Foundation: `Part`, `Sim.hold/let_go/held_by/holder_gone/may_prank/happen`.
- Produces:
  - `Data.CHARIOT := {max = 16, carts = 4, cart = 200, price = 4000, cost = {steel = 20, motor = 8, gear = 10}, cart_cost = {steel = 5, plate = 5}, load = 20.0, low = 60.0, noise = 3.0, out = 12.0, up = 7.0, hit = 200.0, wait = [5, 120], again = 3.0}`
  - `Data.STOP_NAMES := ["Bethel", "Shiloh", "Hebron", "Gilgal", "Shechem", "Ramah", "Beersheba", "Gibeon", "Zoar", "Carmel", "Mizpah", "Jericho", "Bethany", "Emmaus", "Joppa", "Tirzah"]`, `Data.CHARIOT_NAMES := ["Jehu", "Bidkar", "Rechab", "Naaman", "Zimri", "Asahel", "Ahimaaz", "Cushi", "Hadoram", "Josiah", "Joram", "Elika", "Ittai", "Benaiah", "Uriah", "Shammah"]`. The first free one is taken, after that with " II", " III"
  - `Data.TECHS.chariots = {name = "Chariots of fire", level = 6, cost = 60000, items = {steel = 200, motor = 60, gear = 100}, desc = ""}`
  - `Data.BUILDINGS`, all `cat = "Logistics"`, `tech = "chariots"`, `power = 0`:
    - `track = {name = "Golden track", size = 1, hp = 60, kind = "track", per = 2, cost = {steel = 1, plate = 1}, place = "rail", desc = "That is for 2 tiles. Tracks that touch join."}`
    - `beacon = {name = "Signal lamp", size = 1, hp = 60, kind = "track", cost = {plate = 2, wire = 2}, place = "track", desc = "Between two lamps there is room for one chariot."}`
    - `stop = {name = "Chariot stop", size = 4, hp = 400, kind = "stop", cap = 400, cost = {plate = 40, steel = 10}, desc = "Its front faces the track. Streams come in on the left and go out on the right, 300 items a minute each."}`
    - `Data.TOP` gains `track = 0.12, beacon = 0.12, stop = 0.5`
  - `Data.tile_cost(type: String, pos: Vector2i, cost: Dictionary) -> Dictionary`: `cost` as it is, but for a building with `per = n` only the item whose index is `posmod(pos.x + pos.y, n)`. So a steel and a plate take turns, every tile has a whole price, and dismantling gives back exactly that. `_build` and the ghost give it `cost_of(type)` of feature 01, `worth` the plain cost
  - `Factory.RAILS := ["track"]` (kinds), `Factory.low(b) -> bool` = `beltlike(b) or b.kind in RAILS`, `Factory.rails: NativeRails`
  - `NativeFactory.give(id: i64, item: i64, n: i64) -> i64` (up to the cap 400) and `fetch(id, item, n) -> i64`, both return what moved. item -1 in `fetch` is anything
  - `Wire.KINDS` + `"chariot"`, `Wire.STATES` + `"wait"`, `"low"`, both at the end
  - Entity `chariot`: `pos`, `yaw` = the chariot's middle, `y` = dist, `hopper` = speed, `t` = rev, `house` = carts, `state` = `idle` (at a stop or without orders), `go`, `wait`, `low`, `ride` (under reins). `maxhp = hp = 1`, never hurt. `driver` stays 0: `Net._apply_state` must not move it
  - Actions: `chariot_buy [stop_id]`, `chariot_cart [id, +1 | -1]`, `chariot_away [id]`, `chariot_orders [id, [[stop_id, how, sec], ...]]` (how 0 until full, 1 until empty, 2 for `sec`; at most 12), `chariot_name [id, text]`, `stop_set [stop_id, name, mode, item]` (mode 0 Load, 1 Unload; item "" is anything), `chariot_ride [id, seat]` (0 to 7 two on each cart, 8 the reins), `chariot_pull [id, throttle, side]`, `chariot_hit [id, thrown: bool]`
  - Message `chariot_way [id, carts, rev, start: Vector2i, way: PackedByteArray]`, reliable, when a way changes. `chariot_gone [id]`
  - `state()`: `{c = [[id, name, load: {item: n}, orders, at: int, say: String], ...], s = {stop_id: [name, mode, item]}}`. `hello()`: `{ways = [chariot_way, ...]}`
  - Happenings `run_over` (who = the driver, or the chariot's name) [victim], `chariot_bought` (who) [name], `chariot_bitten` ("") [name]. Feature 05 wants a row in `Verses.ROWS` for each new one, weights 30, 20, 25: run_over "And the chariot of {who} went over {other}, and stayed not to ask. / And {other} stood in the way of {who}, and stood there no more. / Behold, a chariot of fire; and {other} beheld it from beneath.", chariot_bought "And {who} made ready a chariot, and called it {what}. / And there was a noise of wheels, and it was {what}. / And {what} was come, and {who} would let no man drive.", chariot_bitten "And the serpent bit {what}, and was burned, and both repented. / And the fire of {what} was made low. / And {what} stood still in the grass, and the goods with it." `{other}` and `{what}` are the name in `data[0]`

**Decided:**
- `Kind::Rail` fills its tile and has no `Mach`, stands in no order and no belt list. `Factory.machines` leaves out `RAILS` as it does belts: 6000 tiles are never walked in a loop. `Factory.low` replaces `beltlike` where a raider or vehicle may cross: `sim.gd` in the raiders' way, `player.gd` in the vehicle's way and `_taken`.
- `can_place` `"rail"`: "Not in water" when the ground is lower than `Terrain.level - 0.05`, "Too steep" when a neighbouring rail tile lies more than 0.7 m higher or lower or the tile itself spans more than 0.7. Rock and open ground both do. `"track"`: "Needs a track". A lamp takes the place of a track tile as one stream does of another, and dismantling a lamp leaves the track.
- **`Terrain.level`**, shared with the plan of feature 12, use it if it is there: `NativeTerrain.sea(share: f32) -> f32` is the computation of the water's height in `NativeGarden::setup` (feature 17 has already taken it out as `water_level`: call that), `setup` uses the same, `Data.WATER_SHARE := 0.075`, `Terrain.level: float` asks once and keeps it, `Terrain.wet(x, z) -> bool` = `height(x, z) < level - 0.05`.
- Players cannot dismantle track under a car: "NAME stands on it". Raiders and serpents can break it.
- `Kind::Stop`, cap 400 in all: takes in only from belts whose last tile lies on its left side (seen from the building towards the track), puts out only to belts on its right, at 5 items a second each, by two timers. With a filter it takes in nothing else. No power.
- **Where it stops**: the rail tile next to its front side nearest to the middle, ties to the left: `stop_tile(b) -> Vector2i`, `Vector2i.MAX` without one.
- **Orders**: at a stop, 20 items a second (`load`) go from a Load stop into the carts or from the carts into an Unload stop, only the wanted item, through `fetch` and `give`. Until full: carts full. Until empty: nothing left that this stop takes. Then on to the next order, round and round. One order: it stays there. A dismantled stop falls out of all orders. Without orders it stands.
- `say`: "No way to %s" (stop), "Waiting for %s" (chariot), "Burns low, %d s", or "".
- Buying: at a stop with a rail, tech known, person within 30 m as at any station, fewer than 16, block free; price times `cost_mul()`. Starts with 1 cart, paid too. Carts change only while it stands, never below 1 or above 4, and a cart taken off must be empty enough: what no longer fits goes into the stores. `chariot_away` gives back materials of chariot and carts and puts the load into the stores over the cap, as leaving with a pack does.
- **Rest** (feature 09): while `s.mod("streams") <= 0` nothing is loaded and every chariot is `still`, without the low fire and without `say`.
- **Riding**: `Sim.hold(p, id, seat)`, reins only under 0.5 m/s. `Sim.seat_pos` asks the part for `chariot`, from `rails.car`, for seat 8 the chariot itself. Seat 8 left: `reins(id, false)` and on with the orders.
- **Run over**: `chariot_hit` is believed if the person is within 12 m of a car, the chariot faster than 1 m/s, the person not held, and 3 s (`again`) are over. `thrown` true needs the rule: with a driver `may_prank(driver, p)`, else `rules.pranks and p.fair and p.dead <= 0`. Then to all: "%s was taken by %s's chariot" or "The chariot stayed not for %s." Nothing changes in hp or pack.
- Raiders inside `rails.touch` of a car of a chariot over 2 m/s: `hurt_enemy(e, 200, driver)`, each once in 3 s.
- `_bite`: one line for `kind == "chariot"`: `parts.chariots.bitten(o)`: `still(id, true)` for 60 s, toast "The fire of %s burns low". A low one is not bitten again. `Part.noises() -> Array` (feature 04, add the virtual and its line in `Sim.noises` if it is not there): `[pos, 3.0, id, 0]` for each over 0.5 m/s on open ground. Ways alone make no noise.
- `keep()`: `{c = [[name, carts, load, orders, at, low, start, way, dist], ...], s = {stop_id: [name, mode, item]}}`. `take` lays them on again after the buildings are loaded. A row that is no array, a missing stop or missing track: that chariot stands where the track nearest to it is, or goes back into the stores. Stock of the stops is saved as every machine's.

- [ ] **Step 1: Write the failing tests** in `tests/unit.gd`, helper `rail(s, from: Vector2i, to: Vector2i)` and `line(s) -> Array` (40 tiles from (10, 40), stops at both ends, a chariot with one cart):

```gdscript
func test_track() -> void:   # drawn by request "line": 10 tiles cost 5 steel and 5 plates, all back on dismantling; a tile in water, one 0.8 m higher than its neighbour and a lamp without track are refused by their words; a lamp over track keeps the way, dismantled the track is still there; machines.size() is unchanged by 200 tiles
func test_stop() -> void:    # chest, belt3 into the left side, belt3 out of the right into a chest: 300 +- 10 in 60 s each side; from the right side nothing comes in; with item "gear" no plate goes in
func test_chariot_goods() -> void:   # first stop Load plates "until full", second Unload "until empty", 2 carts, chest of 2000 before, chest behind; run(s, 1800): every plate counted in chests, belts, stops and carts is still 2000 at every 10 s, and the last chest has over 1500
func test_chariot_orders() -> void:  # for 5 s leaves after 5 +- 0.2 s; at most 12 orders; a dismantled stop leaves the list; no way says "No way to Shiloh"; two on one line say "Waiting for Bidkar"
func test_chariot_buy() -> void:     # exactly 25 steel, 5 plates, 8 motors, 10 gears and 4000 talents; the 17th refused; before the technology refused; sent away: materials and load back
func test_chariot_thrown() -> void:  # chariot_hit [id, true] tells "B was taken by A's chariot" with A at the reins, "The chariot stayed not for B." without; hp 100 before and after; refused when fair is false, when pranks are off, when seated on it, 40 m away, and a second time within 3 s
func test_chariot_wrath() -> void:   # raider with 500 hp on the track has 300 after one pass; serpent at a chariot on open ground: state "low" for 60 +- 0.2 s, load equal; noises() has its row only while it runs there
func test_chariot_seats() -> void:   # 2 carts take 4 people, a fifth is refused; reins while it runs refused; reins left: state "go" within 3 s
func test_chariot_save() -> void:    # bytes_to_var(var_to_bytes(to_save())) half way: same dist within 0.1, load, orders, names; arrives; take({c = [5, [], ["x"]], s = 3}) does not fail
func test_chariot_broken() -> void:  # hurt_building on the tile below: stands, load kept; laid again: arrives
```
Add to `test_wire`: a chariot row with state `low`, `y = 1234.5`, `hopper = 13.9`, `t = 200`, `house = 4` arrives whole.
- [ ] **Step 2: Run** `tests/run.sh test_track test_stop test_chariot_goods`. Expected: FAIL, no building `track`.
- [ ] **Step 3: Implement** in the order data, `factory.rs`, `factory.gd`, `Terrain.level`, part, the one-line hooks. The part hears its own arrivals from `rails.tick` in `tick(dt)`.
- [ ] **Step 4: Run** `tests/run.sh` and `tests/balance.sh` (the bot buys the new technology). Expected: all pass, 30 to 75 h. Commit.

---

### Task 3: On screen and in the hand

**Files:**
- Create: `scripts/client/features/chariots.gd` (`extends Feature`)
- Modify: `scripts/client/world.gd` (`FEATURES`, `badd`), `scripts/client/builds.gd` (`shape`, `around`, `SMALL`), `scripts/client/player.gd` (`_ghost`: tile price and drag, `command` case `auto`), `scripts/client/ents.gd` (`_make`, `_one`: `"chariot": pass`; `seat_at`), `scripts/client/hud.gd` (`_draw_radar`: `chariot` among the friendly kinds; `_hint`), `scripts/client/sfx.gd` (`LOOPS`, `scene`)
- Test: `tests/unit.gd` (`test_chariot_ghost`), `tests/ui.sh`

**Interfaces:**
- Consumes: Tasks 1 and 2, `Player.fling(vel: Vector3)` from feature 02, `World.may_prank(on)`.
- Produces: `Feature` id `chariots`; `seat(id: int, n: int) -> Transform3D`; page `["chariots", "Chariots"]`; `at: int` (stop or chariot shown).

**Decided:**
- **Running**: `step(dt)` gives each `chariot` in `w.ents.view` to `w.fac.rails.hear` when a new row came, then `run(dt, mine)`. `mine` = the chariot whose seat 8 is ours. `chariot_way` and `hello.ways` go to `follow`.
- **Track pieces**: `BuildView.shape` returns `["", "track_end", "track", "track_curve", "track_switch", "track_cross"][kind]`, turned by `rot`, a lamp the same plus one `beacon` post. `around` touches neighbouring rails too. A curve, switch or crossing is a MultiMesh per shape as belts are.
- **Laying**: dragging works as for streams (one step per tile, one bend). The ghost adds up `Data.tile_cost` over the path. No arrows.
- **Seats**: `EntView.seat_at` asks the feature for `kind == "chariot"`: seats 0 to 7 at 0.55 m left or right on cart `n / 2`, 0.95 m up, looking ahead; 8 stands in the chariot.
- **Aim** within 4 m, own hands free: at a chariot under 0.5 m/s with free reins "Take the reins"; at a cart with a free seat "Climb on"; at a stop the panel "NAME". `use` sends and shows at once (`Player.held`).
- **Reins**: `player.wish` stays. The feature reads `w.player.key(KEY_W)`, S, A, D or `Pad.move()`, calls `rails.pull` at once and sends `chariot_pull` on a change, at most 10 a second. Hint: "{throttle} go     {auto} orders     {use} get out". `auto` (F) opens the page at this chariot.
- **Run over**: for the own person only, unless seated, held, fallen, in a vehicle or riding: `rails.touch(p, 0.35)`. Car 0 faster than 2 m/s: if allowed (driver: `w.may_prank(driver)`, none: rules and own `fair`) `player.fling(side * 12 + up * 7)`, side = away from the middle of the track, right when dead centre, and `chariot_hit [id, true]`. Not allowed, or any other car, or slower: moved out sideways at 4 m/s, nothing is sent. 3 s rest.
- **Window** (`draw_page`, 940 x 610, two columns, built with `UI.card`, `UI.tabs`, `UI.Chip`, `UI.button`, `UI.edit`): left the stops and chariots by name, right the chosen one. *Stop*: name (editable), tabs `Load | Unload`, the grid of items as in `_machine` with "Anything" first, stock, "Rotate", "Dismantle", and "Buy a chariot" with `UI.cost`. *Chariot*: name, `say` in `UI.BAD`, load per item of `carts * 200`, "Add a cart" with its price, "Take a cart off", orders as rows: stop name, tabs `Until full | Until empty | For`, with seconds in steps of 5 from 5 to 120, up, down, ✕; below the button "Add a stop". "Send away". Empty list of orders: "It stands until you give it a stop." No track at a stop: "No track before it." Every change goes through `w.guess.act`.
- **Overhead**: within 40 m `say` stands over the chariot by `hud._word`, nothing otherwise.
- **Sound**: `LOOPS.chariot = 120.0`, volume 0.7, pitch `0.8 + speed / 14 * 0.35`, only over 0.5 m/s. One shot `chariot_go` when it starts, `chariot_low` when bitten.

- [ ] **Step 1: Write the failing test** `test_chariot_ghost`: 7 tiles from an even one cost 4 steel and 3 plates, from an odd one 3 and 4; every new action of the feature is answered by `Sim.request`; `Wire.KINDS.back()` or an earlier index holds `chariot` and the first 7 are unchanged.
- [ ] **Step 2: Run** it, see it fail, implement, see it pass.
- [ ] **Step 3: Run** `tests/ui.sh` (add the page to `Warm.TABS` and to the staged windows), `tests/pad.sh`, `tests/opening.sh`. Expected: `UI OK`, as before. Commit.

---

### Task 4: Fire, gold and hoofs

**Files:**
- Create: `shaders/steed.gdshader`
- Modify: `tools/blender/eden.py`, `tools/audio/synth.py` (`chariot()` in the list of `__main__`), `scripts/client/features/chariots.gd` (`warm`, drawing), `scripts/client/stage.gd` (`chariots(s)`), `scripts/client/director.gd` (`SHOTS.chariots`, `prepare`), `docs/ART_GUIDE.md` (row in the table of shapes)

**Models** (`python tools/blender/eden.py NAME...`, front +Y, metres):
- `track`, `track_end`, `track_curve`, `track_switch`, `track_cross`: two thin `gild` rails 0.9 m apart, 0.10 high, on low `marble` sleepers with `stem` between them. The end closes with a small lily. One tile, 300 to 900 triangles: there are thousands.
- `beacon`: a slender `marble` post 1.7 m high beside the rail with a `glow` flame in a `gild` bowl. Lit coral when the block behind is held, gold when free (instance colour).
- `stop`: a low colonnade of `marble` 7.6 by 7.6 m on a coral kerb, `sail` and `lilac` awning over the front, jars and baskets in the middle that rise with the stock, an arch for streams on the left and one on the right.
- `chariot`: open car, `gild` and `white`, wing-shaped sides with `gleam` rims, tongues of flame from the axle (`tongues`). `chariot_wheel`: eight flame spokes. `steed`: a horse all of flame round a `gild` core, no eyes drawn but light, mane and tail as tongues, four legs as part `leg`. Two steeds draw. `cart`: a shallow boat of `barkwhite` and `gild` on two `chariot_wheel`, bench on each side. `cart_load`: a heap of tied gifts, scaled by the load.
- Icons: `python tools/blender/icons.py track beacon stop chariot`.
- `steed.gdshader`: `#define FIGURE`-free, colours of `flame.gdshader` (white, gold, coral), redrawn on twos, custom data = (gait phase, heat, seed). Heat 0.25 while it burns low: dull coral, short tongues.

**Sound** (`python tools/audio/synth.py chariot`): `chariot`, a loop of 8 s: four hoofs of `wood` and `thump` at a canter, wheels that hum in D and A as in `wings`, fire as soft high noise. `chariot_go`: a breath of fire that catches and rises from D to A, 1.2 s. `chariot_low`: the same falling, 1.5 s, no more than a sigh.

- [ ] **Step 1:** Models, icons, sounds. `tools/look.sh $TMP/look.png chariot steed cart stop beacon track_switch track_curve`, look, correct until the silhouette of horses and car reads at 10 m.
- [ ] **Step 2:** Draw the 7 buffers of `rails.draw` into 7 MultiMeshes (room 16, 32, 32, 128, 64, 128, 64, both kinds of wheel use `chariot_wheel`, those of carts at 0.8) made in `_ready`, shown in `warm`. Four `OmniLight3D` (range 16, colour of `builds.lamps`, energy `dark * 5 * heat`) go to the nearest four chariots. Flames get `fx` dust and sparks at the wheels over 4 m/s, at most 3 emitters.
- [ ] **Step 3:** `Stage.chariots(s)`: on the plateau one figure with every shape (end, curve, switch, crossing, slope), two stops, four lamps, three chariots with 1, 2 and 4 carts, one low, one with a rider. `tools/shot.sh $TMP 1280x720 chariots` and with `EXTRA="--clock 0.93"`; look at both, at `EXTRA="--hud x --open chariots"`, and at one close one each of curve and switch with `--eye`. Rails must meet without a gap on turns and slopes.
- [ ] **Step 4: Run** `tests/frames.sh`: average and slowest frame no more than 0.3 ms worse than before with `Stage.chariots` in the city. Commit.

---

### Task 5: Two people, docs, everything once

**Files:**
- Create: `tests/crew/chariots.gd`
- Modify: `docs/GAME_DESIGN.md`, `docs/NETWORKING.md` (messages), `docs/PERFORMANCE.md` (row "Chariots"), `docs/ARCHITECTURE.md` (table of native classes), `README.md` (keys at the reins)

- [ ] **Step 1: Write** `tests/crew/chariots.gd`. Host: `sim.techs.chariots`, 60 tiles, two stops, one chariot with 2 carts, orders `for 5`, `mark("ready")`. In turn, each with `ok`:
  1. Guest stands on the track 25 m from the stop: is over 3 m aside and was over 1 m up within 3 s of the touch, hp 100, both chats read "The chariot stayed not for GUEST."
  2. Host takes the reins with E, holds W: own `rails` speed over 1 m/s within 0.7 s on its own machine; guest on the track again: "GUEST was taken by HOST's chariot".
  3. Guest switches pranks off (`fair [false]`), stands there again: never higher than 0.5 m, over 1.2 m beside the middle afterwards, no new line.
  4. Guest climbs on a cart: 10 s within 1 m of `seat_at` on both machines while it runs, gets off with E and walks 5 m.
  5. Host leaves the reins: the chariot goes on and arrives.
- [ ] **Step 2: Run** `tests/crew.sh chariots` three times: exit 0.
- [ ] **Step 3: Docs.** GAME_DESIGN: one row under pillars: "Freight has a road | Golden tracks, stops, signal lamps, chariots by orders. Fast over distance, no faster than streams near home. They do not stop for friends". README: reins `W` `S`, `A` `D` at switches, `F` orders.
- [ ] **Step 4: Run** `tests/run.sh`, `tests/net.sh`, `tests/feel.sh`, `tests/saves.sh`, `tests/raid.sh`, `tests/tow.sh`, `tests/balance.sh`, `tests/ui.sh`, `python tools/lint_text.py`. Commit.

## Departures from the spec
- **Stop 4 by 4 instead of 3 by 5**: every building in `Factory`, `factory.rs`, ghosts and saves is square.
- **Two chariots on a loop with two blocks cannot both keep moving**: each would need the block the other stands in, and a chariot is always in one while it enters the next. The 10 minutes are tested with three blocks. With two they wait and say so, which is tested too.
- **Clients hear distance and speed 10 times a second, not 5**: they ride in the snapshot of entities, which already goes at that pace and costs no new packet.
- **Price of track**: costs are whole items per tile, so steel and plate take turns from tile to tile. Two tiles cost exactly one of each.
- **Turning round, 7 m/s in turns, backwards by turning instead of rolling back**: not in the spec. Without the first a line with two ends would need a loop at each.
- **"Slope up to 0.35 a tile"** is read as rise by run, so 0.7 m over a tile of 2 m.
