# Fellowship Foundation Implementation Plan

> **Changed since:** keys of features go through `Pad.EXTRA` now, not `Feature.ACTIONS`, `Pad.MAP` and `Pad.KEYS`, and `speak` is gone: voice chat from `main` replaced it. See "A key for a feature" in `docs/ARCHITECTURE.md`.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The hooks sixteen features hang into: server parts, client features, being held or seated, world rules, one save format, and a test in which two real clients play a scene together.

**Architecture:** `Sim.parts` holds one `Part` per feature, `World.features` one `Feature`. Both are plain objects called from a few fixed places. Being attached to something else is two numbers on `Sim.P`, sent with the people snapshot and resolved to a place on every client.

**Tech Stack:** Godot 4.8 GDScript, `StreamPeerBuffer` wire format, bash test runners.

**Spec:** `docs/superpowers/specs/2026-12-26-00-fellowship-foundation-design.md`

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

## Review Focus

- A save of format 1 or 2 opened now, saved, and opened again: nothing lost, every part at its default (Task 1).
- A save whose `parts` holds a key of the wrong type, or a part this version does not have: opens, and keeps the unknown part's data for the next save (Task 1).
- The holder leaves, dies or is removed while somebody is attached, in the same tick as the attached person leaves (Task 3).
- A client that sends a move while it is attached, or claims `on` for itself: the host ignores it (Task 3).
- Opting out while being pranked: whatever is on you ends (Task 3 for holding; later features for theirs).

---

### Task 1: Parts, happenings, rules, save format 3

**Files:**
- Create: `scripts/sim/part.gd`
- Modify: `scripts/sim/sim.gd`, `scripts/data.gd` (`VERSION`), `scripts/net.gd` (nothing but what the version bump needs)
- Test: `tests/unit.gd`, `docs/ARCHITECTURE.md` (section "Parts and features")

**Interfaces:**
- Produces:
  - `class_name Part extends RefCounted` with `var s: Sim`, `var id := ""` and the virtual methods, all with an empty default body: `request(p: Sim.P, act: String, a: Array) -> bool`, `tick(dt: float)`, `second()`, `joined(p: Sim.P)`, `left(p: Sim.P)`, `heard(what: String, who: String, data: Array)`, `state() -> Dictionary`, `hello(p: Sim.P) -> Dictionary`, `keep() -> Dictionary`, `take(d: Dictionary)`
  - `Sim.PARTS := {}`: `const` dictionary id -> script path, empty for now. `Sim.parts := {}`: id -> `Part`. `Sim.add_part(id: String, part: Part)` for tests and `_init`
  - `Sim.happen(what: String, who := "", data := [])`
  - `Sim.rules := {pranks = true, plagues = true, fruit_free = true}` in `SAVE_KEYS`; on load, missing keys get their default
  - `P.fair := true` (takes part in pranks), `Sim.may_prank(by: P, on: P) -> bool`: `rules.pranks and by != on and by.fair and on.fair and by.dead <= 0.0 and on.dead <= 0.0`
  - actions `"fair" [bool]` and `"rule" [key, bool]` (only peer 1 or, on a dedicated server, the player there longest: `Sim.chief() -> P`), told to all with a toast that names the rule in plain words
  - `Sim.FORMAT := 3`, save key `parts`, `Data.VERSION` is not touched
  - `slow_state()` gains `parts` (id -> `state()`, only those not empty) and `rules`; `welcome()` gains `parts` (id -> `hello()`), so `welcome` takes `peer := 0`. Every caller is adapted

- [ ] **Step 1: Write the failing tests** in `tests/unit.gd`: `test_parts`, `test_rules`, `test_format3`. A test part class (inner class extending `Part`) counts what it gets.

```gdscript
func test_parts() -> void:
	var s := sim(); var t := Probe_.new(); s.add_part("probe", t); s.raid_t = 1e9; s.join(1, "A"); s.request(1, "poke", [7]); run(s, 2.0)
	ok(t.asked == [["poke", [7]]], "an unknown action goes to the parts"); ok(t.ticks == 20 and t.seconds == 2, "tick and second"); ok(t.came == ["A"], "joined")
	s.request(1, "build", ["belt1", Vector2i(12, 12), 0]); ok(["built", "A", ["belt1"]] in t.told, "building is a happening")
	ok(s.slow_state().parts.probe == {n = 1}, "its state"); ok(s.welcome(1).parts.probe == {all = 2}, "its hello"); s.leave(1); ok(t.gone == ["A"], "left")
```

`test_rules`: may_prank true for two fair living players, false for oneself, with the rule off, with either opted out, with either fallen; `rule` from peer 2 refused while peer 1 is there, granted to the longest there when peer 1 is not. `test_format3`: `to_save()` has format 3; a save made from it with `format = 2` and no `parts` and no `rules` opens with default rules; a save with `parts = {ghost = {a = 1}, probe = 5}` opens, and `to_save().parts.ghost == {a = 1}`; `Sim.sound` refuses `parts` that is not a Dictionary when format is 3.
- [ ] **Step 2: Run** `tests/run.sh test_parts` and see it fail for want of `Part`.
- [ ] **Step 3: Implement.** Hooks: `request` falls to the parts in its last case (`_:`), `tick` after the entity loop, `_second` at its end, `join` and `leave` (left before the player is erased), `slow_state`, `welcome`, `to_save`, `from_save`. A part never sees a player who is not in `players`.
- [ ] **Step 4: Put `happen` calls** once each at: `join` (`joined`), `_build` and `_build_room` (`built` [type]), removal by a player (`removed` [type]), `_kill_building` when violent (`lost` [type]), `_progress` rank (`rank` [level]), `_research` (`research` [id]), market sale by a player (`sold` [talents]), `start_raid` (`raid` [house]), `_end_raid` (`raid_won` / `raid_lost`), `kill_player` (`fell`), rising (`rose`), serpent slain (`worm_slain`, who: last to hurt it or ""), `mount` (`worm_ridden`), a giant lost (`giant_lost` [sub]), a parry (`parry`). `who` is the player's name or "".
- [ ] **Step 5: Run** `tests/run.sh` (all), `tests/saves.sh`, `tests/balance.sh`: all pass, the numbers of the table in `docs/BALANCE.md` unchanged.
- [ ] **Step 6: Document** parts, happenings and the save rule in `docs/ARCHITECTURE.md`, under "Adding things" too. Commit.

### Task 2: Features, keys, options, world rules

**Files:**
- Create: `scripts/client/feature.gd`
- Modify: `scripts/client/world.gd`, `scripts/client/player.gd`, `scripts/client/hud.gd`, `scripts/client/pad.gd`, `scripts/client/warm.gd`, `scripts/client/settings.gd`, `scripts/client/menu.gd`, `scripts/net.gd` if the opt-out is sent on joining
- Test: `tests/unit.gd`, `tests/pad.sh`, `tests/opening.sh`, `docs/ARCHITECTURE.md`, `README.md` (keys)

**Interfaces:**
- Consumes: Task 1.
- Produces:
  - `class_name Feature extends Node3D` with `var w: World`, `var id := ""` and virtuals: `on(m: String, d: Variant) -> bool`, `hello(d: Dictionary)`, `state(d: Dictionary)`, `aim(o: Vector3, dir: Vector3) -> Dictionary`, `use(target: Dictionary) -> bool`, `command(a: String) -> bool`, `released(a: String)`, `step(dt: float)`, `warm(stand: Node3D)`, `page() -> Array` ([] or `[id, title]`), `draw_page(c: Control)`, `busy() -> bool` (true takes LMB away from sword and building: `press() -> bool`, `release()` are then asked)
  - `World.FEATURES := {}` id -> script path, `World.features := {}` id -> `Feature`, `World.feature(id) -> Feature`
  - A target made by a feature carries `by = id`; `Player._use` gives it to that feature first
  - `World.may_prank(on: int) -> bool`: the mirror of the rule from `st.rules` and the `fair` flag, appended as the last column of `st.players`
  - Action names for keys: `dye` (K, held), `speak` (Y, held), `tablets` (O), `jawbone` (4). `Player` and `HUD` pass a command neither knows to the features. `Pad.MAP.more` gains `x = "dye"`, `rt = "speak"`, `l3 = "tablets"`; `Pad.KEYS` the letters
  - `Settings.DEFS.pranked = ["Pranks", "Game", "bool", true, [], [], "Friends may carry you, throw you and worse. Off: nobody can, and you cannot either."]`, sent as `fair` on joining and on change
  - Pages of features open with `hud.open(id)`, are warmed with `Warm.TABS`' way, and are reached from the pause menu's list (one button each, in the order of `FEATURES`)
  - Pause menu, host only: "World rules" with one switch per key of `Data.RULES := {pranks = "Pranks", plagues = "Plagues", fruit_free = "Anyone may eat"}`. A row whose feature does not exist yet is not shown (`Data.RULES` starts with `pranks` only; each feature adds its row)
- [ ] **Step 1: Write the failing test** `test_features` in `tests/unit.gd`: a small fake world is not possible without nodes, so test the pure parts: `Pad.MAP.more` has the actions and no button twice; every action of `Pad.MAP` is answered by `player.gd`, `hud.gd` or listed in `Feature.ACTIONS`; `Data.RULES` keys are in `Sim.new(1).rules`.
- [ ] **Step 2: See it fail, implement, see it pass.**
- [ ] **Step 3: Run** `tests/opening.sh`, `tests/pad.sh`, `tests/frames.sh`: as before.
- [ ] **Step 4: Look** at the pause menu and World rules: add a shot name `rules` to the staged pictures if the way windows are staged allows it, else through `tests/ui.sh`. Commit.

### Task 3: Held and seated

**Files:**
- Modify: `scripts/sim/sim.gd` (`P.on`, `P.seat`, `hold`, `let_go`, snapshot, tick), `scripts/wire.gd`, `scripts/net.gd` (`_apply_state` ignores the place of the attached), `scripts/client/ents.gd`, `scripts/client/player.gd`
- Test: `tests/unit.gd`, `docs/NETWORKING.md`

**Interfaces:**
- Consumes: Tasks 1 and 2.
- Produces:
  - `P.on := 0`, `P.seat := 0`; `Sim.hold(p: P, on: int, seat: int) -> bool` (false when that place is taken, the holder is gone, `p` drives, rides, is fallen or would hold in a circle), `Sim.let_go(p: P, pos := Vector3.INF)`, `Sim.held_by(on: int) -> Array` of `P`, `Sim.holder_gone(on: int)`
  - Message `held [on, seat, pos]` to the person concerned; `Player.held(on, seat, pos)` stops or starts walking there
  - People snapshot gains two columns at the end: `on` (i32), `seat` (u8). `EntView.people[id].on/.seat`
  - `EntView.seat_at(on: int, seat: int, who := 0) -> Transform3D`: for a peer (`on < 0`) the carrier's shoulder from `figs.nat.joint`, for an entity `EntView.SEATS[kind_or_sub]`, an array of `Transform3D` in the vehicle's frame, empty for now except `harvester` with one test seat at the roof. Seat 255 is reserved: the person walks by themselves in the holder's frame (spec 14)
  - While attached: `Sim._apply_state` takes look, pitch and anim, but not the place; `P.pos` follows the holder on the host (`Sim.seat_pos(p) -> Vector3`, rough is enough: the holder's place plus 1.5 m)
- [ ] **Step 1: Write the failing tests** `test_held` and an addition to `test_wire` (13 old columns plus `on = -3`, `seat = 7`, and `on = 70000`, `seat = 255` survive the round trip).

`test_held` asserts: hold works once per seat; second person on the same seat is refused; circle refused (A carries B, B cannot carry A); a sent position does not move the attached; removing the entity frees at its last place; the carrier leaving, dying, and the attached leaving leave nobody attached; `join` with a former peer id starts with `on == 0`; opting out (`fair` false) while carried by a peer frees at once.
- [ ] **Step 2: See them fail, implement, see them pass.**
- [ ] **Step 3: Run** `tests/net.sh`, `tests/feel.sh`: as before. Packets stay under 1200 bytes with 8 people: assert it in `test_wire`.
- [ ] **Step 4: Update** the table of messages in `docs/NETWORKING.md`. Commit.

### Task 4: Two clients play a scene

**Files:**
- Create: `tests/crew.sh`, `tests/crew_bot.gd`, `tests/crew/seat.gd`
- Modify: `scripts/client/main.gd` (how a bot is started, like the others), `.github/workflows/build.yml` (suite `crew`), `CLAUDE.md` (the command list)

**Interfaces:**
- Produces: `tests/crew.sh [scene]` runs every scene in `tests/crew/`, or one: a real host client and a real guest client, both headless, started one after the other, each with `--bot crew --scene NAME --part host|guest`, at most 120 s. A scene is `extends CrewScene` (inner to `crew_bot.gd` as `class_name CrewScene`) with `func host(b) -> void` and `func guest(b) -> void`, both coroutines. The bot `b` gives: `b.w` (World), `b.sim` (host only), `b.wait(sec)`, `b.until(callable, sec, what)` (fails the test by name when time runs out), `b.ok(cond, what)`, `b.key(code, down)`, `b.press(code)`, `b.click()`, `b.look_at(pos)`, `b.walk_to(pos)`, `b.friend() -> int` (the other's peer id), `b.mark(name)` and `b.wait_mark(name)` to keep the two in step (over chat messages, not files). Exit 1 and the failed names when anything failed on either side, or a script error was printed.
- [ ] **Step 1: Write** `tests/crew/seat.gd`: the host puts a harvester beside both, `sim.hold(guest, harvester, 0)`, drives 30 m, the guest sees itself within 1 m of the seat the whole way and the host sees the guest there; the guest leaves with use and walks 5 m.
- [ ] **Step 2: Run** `tests/crew.sh seat`, see it fail, build the runner, see it pass three times in a row.
- [ ] **Step 3: Make it fail on purpose** once (wrong seat) and see exit 1, then undo. Commit.
