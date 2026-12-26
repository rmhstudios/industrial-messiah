# Tablets of the Pattern Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Carve a part of the factory into a tablet, lay it again anywhere in any of four turns, share it as text, and drop the stone on your foot.
**Architecture:** `Pattern` is a set of pure static functions both sides use: take, turn, order, check, pack, text. The part `tablets` keeps the list, takes the pay, lays 64 pieces a tick and knows who holds a stone. The feature `tablets` draws the hanging pattern as a few MultiMeshes, checks it a slice per frame, and has the page.
**Tech Stack:** Godot 4.8 GDScript, one Rust pose change in `native/src/figures.rs`, bpy models, numpy sounds.
**Spec:** docs/superpowers/specs/2026-12-26-15-tablets-of-the-pattern-design.md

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
1. Two people lay over each other in one tick, or somebody builds there while it is being laid: nothing is paid for that does not stand (Task 2).
2. Text from strangers: changed, cut, enormous when unpacked, right in form and wrong in meaning (Task 1).
3. Walls and burrows after a turn: a wall sits on the west or north edge of a tile, so its tile changes with the turn (Task 1).
4. Take back after others built upon it, took part of it down, or its machines were filled (Task 2).
5. 1024 ghosts under a moving crosshair, and 1024 pieces arriving, cause no hitch (Tasks 3 and 5).

---

### Task 1: The pattern itself

**Files:** Create `scripts/sim/pattern.gd` · Modify `scripts/data.gd` (constants), `scripts/sim/factory.gd` (`suppose`, `wake`) · Test `tests/unit.gd`

**Interfaces:**
- `Data.TABLET := {side = 32, pieces = 1024, list = 40, letters = 32, tick = 64, back = 20.0, kneel = 5.0, text = 24576, raw = 16384, reach = 110.0, hard = 12.0}` · `Data.TABLET_NOT := ["hub", "shack", "statue", "room"]`
- `class_name Pattern extends RefCounted`, only static functions. A tablet is `{name: String, size: Vector2i, rows: Array}`, a row is `[type: String, x: int, y: int, rot: int, recipe: String, filter: String]`. For a wall `x, y` is its key tile (rot 0: west edge, rot 1: north edge), so a wall may stand at `x == size.x` (rot 0) or `y == size.y` (rot 1)
  - `take(fac: Factory, rect: Rect2i) -> Dictionary` rows of everything wholly inside, `name = ""`. Walks the tiles of the rectangle (`fac.at(t)` counts when `b.pos == t` and it fits; `fac.piece(t, slot)` for floors, roofs, and walls including those on the border), never `fac.all`. `recipe` is `""` for `Factory.GIFT`
  - `turn(t: Dictionary) -> Dictionary` one quarter, the way R turns a building. With size `(w, h)` and a building of n tiles: `(x, y, r) -> (h - y - n, x, (r + 1) % 4)`. Walls: rot 0 `-> (h - y - 1, x)` rot 1; rot 1 `-> (h - y, x)` rot 0. Floors and roofs like buildings of 1. The new size is `(h, w)`
  - `order(rows: Array) -> Array` floors, walls, roofs, the rest. Roofs: first those with a wall of the pattern on one of their edges, then outward from those, so each has something to rest on when its turn comes
  - `enum {FREE, SAME, TAKEN, UNKNOWN}` and `check(fac: Factory, techs: Dictionary, rows: Array, at: Vector2i, states: PackedByteArray, from: int, n: int) -> int` fills `states[from ..]` for up to `n` ordered rows and returns where it stopped. SAME: the same type at the same tile with the same `rot` (floors and roofs: any rot). UNKNOWN: `Data.knows` is false. TAKEN: `fac.can_place` gives a reason, or any other stream lies there (a lay never replaces a stream, or take back would not be exact). Floors, walls and roofs that are FREE are supposed to stand while later rows are asked
  - `cost(rows, states) -> Dictionary` full `def.cost` of the FREE rows. Gifts are not used up by tablets
  - `sound(t: Dictionary) -> Array` `[tablet, dropped: int]`, or `[{}, 0]`. Everything below under "trust"
  - `pack(t) -> PackedByteArray`, `unpack(b) -> Array` (as `sound`), `to_text(t) -> String`, `from_text(s) -> Array`, `crc(b: PackedByteArray) -> int` (CRC-32, polynomial 0xEDB88320, table built once)
- `Factory.suppose(type, pos, rot)`: puts a `B` with id -1 only into `shell` (level from `level_for`), so that `can_place`, `indoors` and `level_for` answer as if it stood. `Factory.wake()`: takes all of these out again and empties `_rooms`. `check` calls `wake` before it returns, always

**Packed form** (little endian): u8 length and UTF-8 name · u8 w, u8 h · u8 count and [u8 length, ASCII] for types · the same for words (recipes and filters; index 0 means none, so the first word is 1) · u16 rows · per row u8 type, x, y, rot, recipe, filter.
**Text**: `EDEN1.` + base64url without `=` of (deflate of the packed form + CRC-32 of the deflated bytes, 4 bytes).
**Trust**, in this order: spaces and line breaks taken out; at most 24 576 characters; starts with `EDEN1.`; only `A-Z a-z 0-9 - _` and length % 4 != 1 (checked before `Marshalls`, which prints an error); encoding the decoded bytes again gives the same text (else a changed last letter could pass); CRC right; `decompress(16384, COMPRESSION_DEFLATE)`, which stops at that size whatever the text claims, not empty; every read of the packed form is bounds checked and ends exactly at the last byte. Then `sound`: w and h 1 to 32, rows 1 to 1024, name cleaned of control characters and `[ ]` and cut to 32, `""` becomes "Tablet"; a type not in `Data.BUILDINGS` or in `Data.TABLET_NOT` is dropped and counted; rot 0 to 3 (walls 0 to 1); it lies wholly inside; no tile or shell key twice; recipe must be in `Data.recipes_for(type)`, for a wellhouse the text of a number in `Data.PORT_KEEP`, else `""`; filter in `Data.ITEMS` for sorter and wellhouse, else `""`. Nothing left: refused. Words are never looked up as code, paths or classes.

- [ ] **Step 1: Write the failing tests.** A helper `eden(s: Sim, at: Vector2i)` builds with `s.fac.add`: 3 by 3 floors with `Factory.kit` (door, windows, roofs), a bed and a rack in it, a line of wellhouse (filter `ore_fe`, keep `Data.PORT_KEEP[0]`), 4 streams with one bend, smelter (`plate`), 2 streams, chest, a splitter, a sorter (filter `plate`), a pair of burrows with 3 tiles between, all inside 20 by 14. A second helper `still(s, at)` builds only what moves nothing in or out of the stores: the room with bed and rack, an empty chest, 4 bulwarks, inside 8 by 8. Tests that count the stores use this one, because a wellhouse draws ore from them.

```gdscript
func test_tablet_turn() -> void:
	var s := sim(); eden(s, Vector2i(10, 10)); var t := Pattern.take(s.fac, Rect2i(10, 10, 20, 14)); var u := t; ok(t.rows.size() > 40, "%d pieces" % t.rows.size())
	for i in 4: u = Pattern.turn(u); ok(Pattern.sound(u)[1] == 0 and Pattern.sound(u)[0].rows.size() == t.rows.size(), "turn %d is whole" % (i + 1))
	var key := func(q: Dictionary) -> Array: var r: Array = q.rows.map(func(x): return var_to_str(x)); r.sort(); return r
	ok(key.call(u) == key.call(t) and u.size == t.size, "four turns are none")
	ok(Pattern.take(s.fac, Rect2i(10, 10, 20, 14)).rows.all(func(r): return r[0] not in Data.TABLET_NOT), "no cottage, no statue")
```
  `test_tablet_order`: every roof in `order` has, when reached, a wall on an edge or a neighbour roof before it; a machine on a floor comes after its floor. `test_tablet_check`: on free rock all FREE and `s.fac.shell` is empty afterwards; over itself all SAME; one tile on, some TAKEN; without the tech `sorting` sorters and burrows UNKNOWN; `check` in slices of 7 gives the same bytes as at once. `test_tablet_text`: `from_text(to_text(t))` has the same rows; for 200 places in the text one letter changed (each to the next letter of the alphabet) is refused every time, the last letter too; 200 random texts of 0 to 2000 characters with and without `EDEN1.`, and the text cut at 200 places, give `[{}, 0]`; a text made by hand with right CRC whose body unpacks to 20 MB (it fits the 24 kB) is refused in under 50 ms, a 100 MB one by its length (the engine prints one line of its own for the first, that is allowed, `SCRIPT ERROR` is not); types `["hub", "nonsense", "belt1"]` leave one row and `dropped == 2`; rot 9, x 40, two on a tile, 1025 rows, 0 rows: refused or dropped as above; a name with a line break, `[b]` and 60 letters comes out clean with 32.
- [ ] **Step 2: Run** `tests/run.sh test_tablet_turn test_tablet_order test_tablet_check test_tablet_text`: parse error, `Pattern` is not known.
- [ ] **Step 3: Implement** as above. In `check`: suppose the FREE shell rows of `states[0 .. from)` again first, then go on. Run `godot --headless --path . --import` once for the class name.
- [ ] **Step 4: Run** the same four, then `tests/run.sh`: all pass. Largest text of 1024 pieces from a mixed base is printed by the test and stays under 24 kB.
- [ ] **Step 5: Commit** "Tablets: take, turn, check and share a pattern".

### Task 2: The list, the pay, the laying, the stone

**Files:** Create `scripts/sim/parts/tablets.gd` · Modify `scripts/sim/sim.gd` (`PARTS`: `tablets = "res://scripts/sim/parts/tablets.gd"`; `_built(b, count := true)` skips `_count_buildings` when false) · Test `tests/unit.gd`

**Interfaces:** Consumes `Part`, `Sim.happen`, `Pattern`. Listens in `heard` to `smote [name of the one struck]` (feature 04, `who` = who struck), `thrown [name of the one thrown]` (feature 02, `who` = who threw) and `fell` (foundation).
- `list: Array` of `{id: int, name: String, by: String, size: Vector2i, n: int, body: PackedByteArray, whole: bool}` (`body` is `Pattern.pack` deflated), `up := {}` peer -> tablet id, `jobs: Array`, `last := {}` name -> `{ids: Array, until: float}`
- Actions: `carve [name, rect: Rect2i]` · `tablet_paste [text]` · `tablet_read [id]` · `tablet_erase [id]` · `tablet_lay [id, corner: Vector2i, turns 0..3]` · `tablet_back []` · `tablet_kneel [id]` · `tablet_up [id]` · `tablet_down []` · `tablet_give [peer]` · `tablet_slip []`
- Messages: `tablets [[id, name, by, w, h, n, whole, holder peer or 0], ...]` to all on every change of list or holder, also under `hello(p).heads` · `tablet [id, body, raw size]` to the one who asked · `tablet_held [id or 0]` to the one whose hands changed · `blay [bytes, raw size]`: deflated `var_to_bytes` of up to 64 rows `[id, type, pos, rot, recipe, filter]` · `bunlay [PackedInt32Array ids]` · `tablet_short [id, {item: how many more}]` to the asker · `tablet_laid [n, left out, seconds for take back]` to the asker · `tablet_broke [peer, pos: Vector3]` to all
- `keep()`: `{next, list, debt}`: `debt` is the price of what is paid and not yet laid, `take` gives it to `s.refund`. `take` runs each body through `Pattern.unpack` and leaves out what is not sound, more than 40 and wrong types. Stones in hands come back as lying in the list

**Rules**
- `carve`: rectangle at most 32 by 32, its middle within 110 m, 1 to 1024 pieces, fewer than 40 tablets, else a toast: "Nothing is wholly inside", "Too much for one tablet: %d of 1024 pieces", "40 tablets are carved. Erase one first". `tablet_paste` answers "This is no tablet" or, with pieces left out, "%d pieces were unknown and left out"
- `tablet_lay`: turns the pattern, orders it, checks all of it at once on the host, corner within 110 m. No FREE row: toast "Nothing of it can stand here". `not s.can_afford(cost)`: `tablet_short`, nothing is paid or built. Else `s.pay(cost)` and a job of the FREE rows
- `tick`: 64 rows in all per tick, jobs in turn, first come first. Each row asks `fac.can_place` again: a reason, or a stream lying there, gives its `def.cost` back through `s.refund` and counts as left out. Else `fac.add`, `set_recipe` (only if the recipe's tech is known), `set_filter`, `s._clear_ruin`, `s._built(b, false)`. A bed laid this way does not become anybody's bed. After the 64: one `blay`, one `_count_buildings`. At a job's end `last[name] = {ids, until = s.time + 20.0}` (it replaces the earlier one), `tablet_laid`, and one `s.happen("built", name, [type of the dearest piece])` for all of it
- `tablet_back`: `last` of that person, at most 21 s old (1 s for the line), or their running job, whose unlaid rows are refunded at once. The ids go in reverse order of laying, 64 a tick, `bunlay`: a building that still stands gives back its full `def.cost` and what is in `inv` and `out`; one that is gone gives nothing; a floor for which `fac.held(b) != ""` stays, unpaid. Roofs that fall because of it go through `fac.falling()` as in `_kill_building` with their worth
- The stone: `tablet_up` on a whole one nobody holds puts it in the hands of a person on foot (`vehicle`, `worm`, `on` all 0), at once. A broken one needs `tablet_kneel [id]` at least 4.5 s before, then it is whole again. `tablet_give`: receiver alive, on foot, hands free of a tablet, within 6 m (20 m with `s.trust`). `tablet_down`, leaving and entering anything put it back whole
- `brake(p: Sim.P, by: String)`: `whole = false`, `up` erased, `tablet_broke`, toast to all "And %s brake them beneath the mount." with `by`. Called by `thrown` and `smote` with the doer's name, by `fell` and `tablet_slip` (a landing faster than 12 m/s) with the holder's own

- [ ] **Step 1: Write the failing tests.** `test_tablets`: carve, one in the list with the right count; lay it 40 tiles on with turn 1 after `Pattern`-carving the smelter line, `run(s, 40)`: the new chest holds plates. Laying the `still` pattern lets the stores fall by exactly the summed `def.cost`. Lay over itself shifted by 3: the red ones are left out, the paid sum fits the laid ones. Without `sorting` sorter and burrows are missing, the rest stands. With 0 wire: `tablet_short` names exactly what is missing and neither stores nor `fac.all` changed. 1025 streams: refused; 1024: laid, and after 1 tick exactly 64, after 16 ticks 1024.

```gdscript
func test_tablets_twice() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); s.join(2, "B"); still(s, Vector2i(10, 10)); s.request(1, "carve", ["House", Rect2i(10, 10, 8, 8)]); var had := s.storage.duplicate(); var n0 := s.fac.all.size()
	for i in 2: s.request(i + 1, "tablet_lay", [1, Vector2i(-40, 10), 0])
	run(s, 2.0); var paid := {}; for b in s.fac.all.values().slice(n0): for k in b.def.cost: paid[k] = paid.get(k, 0) + b.def.cost[k]
	ok(Data.ITEMS.keys().all(func(k): return had.get(k, 0) - s.storage.get(k, 0) == paid.get(k, 0)), "paid once for what stands")
	for i in 2: s.request(i + 1, "tablet_back", [])
	run(s, 2.0); ok(s.fac.all.size() == n0 and s.storage == had, "taken back to the last plate")
```
  Also: take back after 21 s does nothing; with a chest filled by 30 plates it returns them; with one stream removed by hand before (refunded there) nothing is paid twice; with B's own chest on A's floor that floor stays. `test_tablet_stone`: up, a second person cannot take the same; give moves it; `s.happen("smote", "B", ["A"])` breaks A's: list still has it, `whole` false, the toast says "And B brake them beneath the mount."; `tablet_up` refused without kneeling, granted 5 s after `tablet_kneel`; `kill_player` breaks it with the holder's own name; leaving puts it back whole. `test_tablet_save`: 3 tablets survive `to_save`; saved in the middle of laying, the reopened world has laid pieces plus refund equal to the pay; `take({list = 7})`, `take({list = [{body = PackedByteArray([1, 2])}]})` open empty.
- [ ] **Step 2: Run** them: fail, "tablets" is no part. **Step 3: Implement. Step 4: Run** `tests/run.sh`, `tests/saves.sh`: pass. **Step 5: Commit** "Tablets: carve, lay, take back, break".

### Task 3: Hanging, carving and the page

**Files:** Create `scripts/client/features/tablets.gd` · Modify `scripts/client/world.gd` (`FEATURES`: `tablets`, as the first row, so that its hand-over comes before other things done to a friend with E), `scripts/client/player.gd` (four hook points below), `shaders/ghost.gdshader`

**Hook points in `player.gd`**
1. `var extra := 0` "what a feature puts in the hands"; `tool()` returns it after the `build`/`removing` line and before the weapon, when not 0
2. `command`: `"turn"` and `"turn_back"` with `build == ""` go on to the features
3. RMB pressed in `_unhandled_input` and `"done"`, `"guard"` in `pad_do`: while a feature is `busy()` the features get `command("done")` and `rmb` stays false
4. `pad_mode()` is `"place"` while a feature is `busy()` on foot

**Interfaces:** Produces `hang(id)`, `unhang()`, `up: int` (tablet in your hands, 0 none), `mode: enum {NONE, CARVE, HANG}`. `busy()` is `mode != NONE or up != 0`.

- [ ] **Step 1: Ghosts.** `ghost.gdshader`: `varying vec4 tint;`, in `vertex()` `tint = INSTANCE_CUSTOM;`, in `fragment()` the colour is `mix(col.rgb, tint.rgb, tint.a)`. Plain ghosts have zero there and stay as they are. The feature has one root `Node3D` at the pattern's corner and one `MultiMesh` with custom data per (type, part of `Mats.model(type)`), the player's `ghost_mat` colours: free `Color(0.35, 0.75, 1.0)`, red `Color(1.0, 0.25, 0.12)`, the same thing already there: scale 0. Streams, partings and burrows also show `arrow` as in `Player._ghost`. Buffers are written whole (`multimesh.buffer`), once per change. Instance place: `Transform3D(Basis(UP, BuildView.yaw(rot)), centre)` with `y = w.builds.base_y(type, tile) + 0.03`; for rooms the level of the first floor of the pattern
- [ ] **Step 2: Slices.** When the tile under the crosshair or the turn changes, `Pattern.check` starts again and runs 96 rows a frame; heights and colours of a slice are written when it is done, the rest keeps what it had. LMB finishes the rest in that frame before it asks. The corner is `player.tile_at(player.cursor) - size / 2`; no cursor: hidden
- [ ] **Step 3: Laying.** `press()` in HANG: gesture `Figures.PLACE`, sound `tablet_lay`, and if `Pattern.cost` can be paid from `w.st.storage` request `tablet_lay`, else sound `click` and the card's short rows shake once (0.3 s). At once the FREE ghosts stay where they are as a second root "asked" (one at a time per lay, at most 4) while the first goes on following the crosshair. `on("blay")` unpacks with the bounded `decompress` and `bytes_to_var` (no objects, from the host), calls `w.placed([id, type, pos, rot, hp of the type, recipe, filter], false)` per row, hides the asked ghosts on those tiles, plays `build` once per message. An asked root goes on `tablet_laid`, `tablet_short` or after 6 s. `on("bunlay")`: `w.gone(id, false, true)` each and one `unbuild`
- [ ] **Step 4: Card and hint.** While hanging, right of the crosshair a `UI.card`: one row per item, icon, needed, in the stores; short ones in `UI.BAD` with "%d short". Under it only when not 0: "%d cannot stand here". Hint line: `{hit} lay     {turn} turn     {done} done` and the tablet's name. `tablet_laid` with some left out: toast "%d laid, %d left out"
- [ ] **Step 5: Carving.** `mode = CARVE` turns `player.overview` on (and back to what it was at the end). `press()` sets the corner at the tile of the crosshair, held the other corner follows, held to 32 by 32. A frame of four thin bars in the free colour lies 0.15 m over the highest ground of the rectangle, over it a label "%d x %d   %d / 1024" from `Pattern.take(w.fac, rect)`, taken again only when the rectangle changes; over 1024 the frame is red. `release()` with 1 to 1024 pieces opens the page with a name field (`UI.edit`, placeholder "Name", 32 letters) and "Carve"; that sends `carve`, and the row stands in the list at once, grey until `tablets` comes. RMB ends it. Hint: `{hit} drag over what to carve     {done} done`
- [ ] **Step 6: The page.** `page()` = `["tablets", "Tablets"]`, command `tablets` toggles `hud.open("tablets")`. Top row: "Carve new", "Paste", "%d / 40", and for 20 s after laying first of all "Take back" with the seconds running down. Then a grid of cards: a plan drawn by code (inner class `Plan extends Control`, 150 x 110, one rectangle per piece in the colour of its `cat` from `UI`, walls as lines), the name, "%d pieces", who carved it; buttons "Lay", "Take it up", "Copy text", and "Erase", which asks once ("Erase?") . Held by a friend: "In NAME's hands" instead of "Take it up"; broken: "Carve the stone again". Empty list: "Carve what you have built, and build it again." Copy uses `DisplayServer.clipboard_set` and the button says "Copied" for 2 s. Paste reads the clipboard, runs `Pattern.from_text` here first and says "This is no tablet" without asking the host
- [ ] **Step 7: Bodies.** Heads come with `hello` and `tablets`. Missing bodies are asked for with `tablet_read`, one at a time, newest first, 1 a second, so that "Lay" never waits; the one pressed on is asked for at once
- [ ] **Step 8: The stone in hand.** `up` sets `player.extra = 7`. LMB with nothing hanging hangs that pattern, RMB with nothing hanging, another weapon, a vehicle, a serpent or being held puts it down (`tablet_down`). `aim`: a friend on foot within 2.6 m of the line of sight whose tool is not 7: `{by = "tablets", use = "give", id = peer, text = "Give NAME the tablets"}`. A broken stone: `player.kneel_t = 5.0`, `tablet_kneel`, `tablet_carve` every 1.1 s, `tablet_up` at the end; moving 1 m or jumping ends it. In `step`, landing with a fall of more than 12 m/s the frame before sends `tablet_slip` and shows the breaking at once
- [ ] **Step 9: Warm.** `warm(stand)`: one ghost MultiMesh of `belt1`, the frame, the shards; the page is drawn like the other pages
- [ ] **Step 10: Test.** `tests/unit.gd` `test_features` stays green (every action has a taker). `tools/check.sh`, `tests/opening.sh`, `tests/pad.sh`: as before. **Commit** "Tablets: page, hanging pattern, carving from above".

### Task 4: The stone, the hands, the sounds

**Files:** Modify `tools/blender/people.py`, `tools/blender/eden.py`, `native/src/figures.rs`, `scripts/client/figures.gd`, `tools/audio/synth.py`, `scripts/client/director.gd` · Create `assets/models/tablets.glb`, `assets/audio/tablet_{lay,carve,break}.ogg`

- [ ] **Step 1: In the hands.** `people.py`: `TOOLS` gains `t7 = ('w2', 7)`, and `def tablets(P)` after `stake`: two slabs side by side like an open book, each 0.21 wide, 0.32 high, 0.028 thick with a round head, material `marble`, a thin `gild` rim, eight sunken lines each (`hull2`), a sapphire (`glowblue`) at the top of the left one. Centre at `GRIP + (-0.12, 0.17, 0)`, so the right hand has the lower right corner. `figures.gd`: `TABLETS = 7`, the same in `figures.rs`. Calm carry beside `LAMP`: `ARMR [0.55, 0.0, 0.12]`, `FORER 1.45`, `W2 -0.35`, left arm mirrored; `ready` the same 0.12 higher and 0.10 lower while running. The left hand holds on through the arm solver with `(_, TABLETS) => (0.0, 1.0)` and for this tool the hand's goal 0.24 further left. Look at it, then set the last centimetres by eye. Build: `python tools/blender/people.py worker`, `tools/build_native.sh`
- [ ] **Step 2: Broken.** `eden.py`: `@model def tablets(M)`: parts `s0` to `s4`, five wedges of the same two slabs, broken edges in `white`. Build: `python tools/blender/eden.py tablets`. On `tablet_broke` three pooled copies: the pieces leave the hands' place with 1.5 to 3 m/s, fall with `Player.G`, turn, lie, sink after 20 s; `fx.burst("land")`
- [ ] **Step 3: Sounds.** `synth.py`: `def tablets()` in the table of `__main__`: `tablet_lay` 0.9 s, three low stone thuds (`thump` 95 Hz) under a short `brass` fifth on D; `tablet_carve` 1.0 s, two chisel ticks (`metal` at 2100 and 1900 Hz, very short) with stone grit; `tablet_break` 1.4 s, a crack (noise 800 to 6000 Hz) and five falling shards (`wood` at 700 to 1500 Hz) with `verb`. Build: `python tools/audio/synth.py tablets`
- [ ] **Step 4: Pictures.** `director.gd`: rows `["tablets", 7, 0, 1.0, -0.15, 0.0]` and `["tablets_run", 7, 0, 1.2, -0.05, 8.0]` in `EYES`; shot `tablet` (on `Stage.base`: the camera of `factory`, a pattern of the smelter line hanging so that a third is red, the card visible with `--hud`); the page in `ui`. Run and look: `tools/shot.sh OUT 960x540 tablet eyes`, `tools/shot.sh OUT 1600x900 ui` with `EXTRA="--hud x --only tablets"`, `tools/strip.sh OUT.png` with idle and run and tool 7. Right when: both hands touch stone, the face stays free, blue and red are told apart at once, the plans on the page read as plans. **Commit** "Tablets: stone, hands, sounds".

### Task 5: Two people, frame times, documents

**Files:** Create `tests/crew/tablets.gd` · Modify `tests/frames.sh`, `scripts/client/director.gd` (`frames` with `--lay`), `docs/GAME_DESIGN.md`, `docs/NETWORKING.md`, `docs/PERFORMANCE.md`, `README.md`

- [ ] **Step 1: The scene.** Host: `b.sim.old_hub()`, 1000 of everything, all techs, a small line of 12 pieces near both. Host carves it through the page (O, "Carve new", drag, name, "Carve"), marks `carved`. Guest: sees one tablet, hangs it with the page's "Lay", turns once, lays it by click, `b.until(all 12 in b.w.fac, 3, "laid")`, opens the page and takes it back, `b.until(gone, 3, ...)`, takes the stone up, walks to the host, gives it with E, marks `given`. Host: `b.w.feature("tablets").up != 0`; then `b.sim.happen("smote", guest's name, [host's name])`: both see `whole == false` and read the line with the guest's name; the list still has it. Run `tests/crew.sh tablets` three times.
- [ ] **Step 2: Frame times.** `--lay` in the `frames` shot: a pattern of 1024 mixed pieces hangs and moves by a tile every 5 frames for 5 s, then is laid. `tests/frames.sh` and `tests/frames.sh --lay`: the 99.9 % time of the second at most 4 ms above the first. If the check is the cause make the slice smaller, if the arriving pieces are, hand `BuildView` 32 a frame from a queue in the feature. Write both numbers into `docs/PERFORMANCE.md`
- [ ] **Step 3: Documents.** `GAME_DESIGN.md`, under "Pillars and how they are served", three lines: what tablets are for, that the pattern is never lost and only the stone breaks. `NETWORKING.md`: the messages of Task 2. `README.md`: O in the table of keys, one line under "With friends" on sharing as text
- [ ] **Step 4: Run** `tools/check.sh`, `tests/run.sh`, `tests/crew.sh`, `tests/net.sh`, `tests/pad.sh`, `tests/saves.sh`. No number of the campaign changed, `tests/balance.sh` is not needed. **Commit** "Tablets: scene for two, frame times, documents".

## Departures from the spec
- A stream of another kind or direction that lies there already is red and left out, although building by hand would replace it: otherwise "Take back" could not restore what was there.
- "Take back" leaves a floor on which somebody has built since. It and its price stay where they are.
- "Fall while holding it" is both losing your life and landing faster than 12 m/s (about 3.8 m).
- When nobody else caused it, the line names the holder.
- The hanging pattern reaches 60 m from you, like every ghost.
