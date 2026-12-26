# Sold into Egypt Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A friend can be lifted, carried, thrown, laid in a stream, floated through the factory and sold at the Tower of Babel for twenty pieces of silver.

**Architecture:** The part `carry` decides who holds whom, for how long, and what a sale pays, on top of the foundation's `hold` and `let_go`. The feature `carry` shows a lift and a throw at once on the carrier's machine, and moves the thrown or floating person on that person's own machine. The way through streams is a small class of its own, `Drift`, that needs only a `Factory` and is tested without a picture. Four new actions in `figures.rs` give the poses.

**Tech Stack:** Godot 4.8 GDScript, Rust GDExtension, numpy sound synthesis.

**Spec:** `docs/superpowers/specs/2026-12-26-02-sold-into-egypt-design.md`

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

- Somebody stays attached, hidden or without control for good, because the other side left, fell or a message crossed another (Task 1: `test_carry`; Task 4: crew scene, `tests/net.sh`).
- The thrown person jumps back or stands in the air on a bad line, because an old place arrives after the throw (Task 3: `EntView.over`; Task 4: crew scene).
- A float gets stuck: a stream turned or taken away underneath, two streams head on, a burrow without an end, a ring (Task 2: `test_drift`).
- Talents without end by two friends and one Tower, or a sale from across the map (Task 1: `test_sold`).
- Somebody who opted out, or has just broken free, is lifted after all (Task 1: `test_carry`).

---

### Task 1: Who carries whom, and what a sale pays

**Files:**
- Create: `scripts/sim/parts/carry.gd`
- Modify: `scripts/data.gd` (`CARRY`, `ACHIEVEMENTS.self_sold`), `scripts/sim/sim.gd` (`PARTS`; `take_hit`: after damage was done, let go; `hold`: the fallen; the foundation's leaving of a seat by `use` is not for `p.on < 0`)
- Test: `tests/unit.gd` (`test_carry`, `test_sold`)

**Interfaces:**
- Consumes: `Part`, `Sim.hold`, `Sim.let_go`, `Sim.held_by`, `Sim.may_prank`, `Sim.happen`, message `held [on, seat, pos]`.
- Produces:
  - `const CARRY := {reach = 2.2, pace = 0.7, kicks = 6, most = 8.0, rest = 6.0, throw = Vector2(11, 6), silver = 20, again = 120.0, gone = 3.0, height = 60.0, tower = 6.0, blame = 120.0, spit = 5.0, stand = 0.5}`
  - `self_sold = {name = "For a Mess of Pottage", desc = "Lie down in a stream and be sold."}`
  - `extends Part`, id `carry`. `lift(by: P, who: P, help := false) -> bool`: seat 0 of `-by.peer` for a prank, seat 1 for help. Help asks no `may_prank`, knows no kicks, no 8 s and no rest, and may lift the fallen: `Sim.hold` refuses a fallen `p` unless `on < 0 and seat == 1`. No action of this plan passes `help = true`; spec 7 calls it. `fling(who: P, by: P, start: Vector3, v: Vector3)`: lets go, notes the blame, sends `thrown`. `by` may be null. A push the victim's own machine decides (features 04, 16) uses `Player.fling` instead
  - Actions: `lift [peer]`, `kick []`, `throw [start: Vector3, v: Vector3]`, `set_down [pos: Vector3]`, `lay []` (lay down by oneself), `sell [building id]`
  - Messages, to everyone: `thrown [who, by, start, v]` (by 0: nobody), `kicked [who, count]`, `loose [who]` (broke free, rest begins), `sold [who, by name, building id]`. To one: `spat [building id]`
  - Happenings: `thrown` who = thrower, data `[victim]`; `friend_sold` who = seller or "" when they sold themselves, data `[victim]`

Rules:
- `lift`: refused unless both live, `by.on == 0`, no vehicle or serpent on either side, `held_by(-by.peer)` empty, `held_by(-who.peer)` empty (no chains), `who.on == 0`, not gone, distance at most `reach + 2.0` (the asker's machine judged the 2.2 m, this only stops nonsense), `may_prank`, rest over. A refusal sends nothing: the asker's own picture falls back by itself after 0.6 s, see Task 3.
- `kick`: only while carried on seat 0. Sixth kick, or 8.0 s since the lift: `let_go(who)`, `rest[who] = time + 6.0`, `loose`. `kicked` goes out with every kick but the last.
- `throw`: only by a carrier on seat 0. `start` is pulled to within 4 m of the carrier. `v.y` is clamped to 0 to 10, the flat part to length 20 (11 plus the fastest stream underfoot). Then `fling`.
- `set_down`: `pos` is pulled to within 4 m, blame is noted, `let_go(who, pos)`. Seat 1 may be set down, not thrown.
- `lay`: forgets the blame, so whoever lies down by themselves sells themselves.
- Blame: `[name, time]`, counts for 120 s.
- `sell`: the building must exist, be of kind `seller`, and `Factory.gap(b, p2) <= 6.0`; person neither fallen, seated nor gone. Within 120 s of this name's last payment: `spat` to that person. Else `credits += 20`, `paid[name] = time`, `gone[peer] = 3.0`, `sold`, toast to all: with blame `*And NAME sold NAME for twenty pieces of silver.*`, without `*And they sold NAME for twenty pieces of silver.*`. No blame: `ach("self_sold", peer)`. The pack is not touched.
- `tick`: `gone` runs out: `fling(p, null, top, Vector3.ZERO)`, `top` = the place of the first trade mast, else `home()`, on the ground there plus 60 m. A fling by nobody notes no blame.
- `take_hit` with damage: `for q in held_by(-p.peer): let_go(q)`, and `let_go(p)` if `p.on < 0`. Falling and leaving are the foundation's (`holder_gone`). `left(p)`: forget peer from every list but `paid`.
- Nothing is saved: `keep()` is `{}`.

- [ ] **Step 1: Write the failing tests** with three people A, B, C on open ground, A and B 2 m apart.

```gdscript
func test_carry() -> void:
	# a, b, c: P of peers 1, 2, 3. c.on, rest and messages are read as they are, `got` holds every message
	s.request(1, "lift", [2]); ok(b.on == -1 and b.seat == 0, "lifted")
	s.request(3, "lift", [2]); s.request(3, "lift", [1]); s.request(2, "lift", [3]); ok(b.on == -1 and a.on == 0 and c.on == 0, "no second lift, no chain")
	for i in 5: s.request(2, "kick", [])
	ok(b.on == -1, "five kicks hold"); s.request(2, "kick", []); ok(b.on == 0, "the sixth frees")
	run(s, 5.8); s.request(1, "lift", [2]); ok(b.on == 0, "six seconds of rest"); run(s, 0.4); s.request(1, "lift", [2]); ok(b.on == -1, "and then again")
	run(s, 7.8); ok(b.on == -1, "held for 7.8 s"); run(s, 0.4); ok(b.on == 0, "free after 8 s")
```

More in it: `throw [a.pos + UP * 1.5, Vector3(0, 6, -14.2)]` sends `thrown [2, 1, start, that same v]`; `v = Vector3(900, 900, 0)` is cut to 20 and 10; `start` 500 m away is within 4 m. Opted out (either side): refused, while carried: free. A is hit for 5: both stand. B is hit: free. A leaves, B leaves, A falls: nobody attached, and `carry` keeps no entry of them. `lift(a, b, true)` with B fallen and opted out: works, `kick` does nothing, 60 s change nothing. Requests with `[]`, `["x"]` and unknown ids do nothing.

`test_sold`: a `seller`, B thrown by A, B's place beside the Tower, `sell [id]`: `credits` + 20, `sold [2, "A", id]`, pack as before; after 3.0 s `thrown [2, 0, p, ZERO]` with `p.y` 60 above the ground at the mast; without a mast above `home()`. Again after 119 s: `spat`, no talents. After 121 s: 20 more, and the name is gone from the line, blame is 120 s old. Leave and join between: still `spat`. `lay []` then `sell`: `sold [2, "", id]` and `ach self_sold`. From 10 m away, on a crate, while fallen: nothing.
- [ ] **Step 2: Run** `tests/run.sh test_carry test_sold`, see them fail. Implement. See them pass.
- [ ] **Step 3: Run** `tests/run.sh`, `tests/balance.sh` (a sale is 600 talents an hour at most, the length must not move). Commit `Carry: lift, throw, set down, sell`.

### Task 2: The way through the streams

**Files:**
- Create: `scripts/client/drift.gd` (`class_name Drift extends RefCounted`)
- Test: `tests/unit.gd` (`test_drift`)

**Interfaces:**
- Consumes: `Factory.at`, `Factory.DIRS`, `Factory.beltlike`, `b.rot`, `b.kind`, `b.def.speed`. Tiles are 2 m.
- Produces:
  - `enum {RUN, OUT, SPIT, SOLD}`
  - `static func start(fac: Factory, p: Vector2) -> Drift`: null unless there is a belt, splitter or sorter at `p`. `s` begins where `p` lies along the tile's straight line
  - `func step(dt: float, look: Vector2) -> int`, afterwards `at: Vector2`, `dir: Vector2` (unit, the way of travel), `under: bool` (in a burrow), `into: Factory.B` (what SPIT or SOLD ran into), `speed: float` (m/s)

How it goes (goods do the same in `native/src/factory.rs`):
- A tile is run through with `s` from 0 to 1 at `def.speed * 10` tiles a second: 4, 10 and 20 m/s on the three streams. What is left of a step goes on into the next tile, at most 8 tiles a step.
- Coming from behind: a straight line from the middle of the entry edge to the exit edge. Coming from the side into a belt: the quarter circle between the middles of the two edges, `at = c + a * (1 - sin(s * PI / 2)) + d * (1 - cos(s * PI / 2))`, `a` and `d` the offsets of entry and exit edge (1 m from the centre `c`).
- Parting and discerning eye: straight to the centre, there the choice at `s = 0.5`, straight out. Exits: the four of `DIRS` beginning with the building's own `rot`, without the one it came from, where the neighbour is beltlike and does not flow back into it; if there is none, any neighbour that is a building. Of these the one whose direction has the largest dot product with `look`, if that is above 0.5, else the first. The eye's filter does not judge people.
- Burrow: the exit is the nearest tunnel of the same `rot` 1 to 6 tiles ahead. `under` from the centre of the entry to the centre of the exit, a straight line at the burrow's own 10 m/s. No exit: `OUT` at the entry. Coming in through an exit's end is `OUT`.
- At the exit edge: nothing there, or a beltlike one that flows against it: `OUT`. Beltlike: go on. A `seller`: `SOLD`. Any other building: `SPIT`.
- The tile under it is looked up afresh by id every step. Gone: `OUT`. Turned: `start` again at `at`.

- [ ] **Step 1: Write the failing test** `test_drift`. A ring of `belt1` 6 x 4 tiles with four bends: after 60 s of steps of 0.05 always `RUN`, never further than 1.01 m from a tile's centre, no jump above `4.0 * 0.05 * 1.05` m, and the round takes 16 tiles / 2 = 8.0 s ± 0.1. A parting with three exits: `look` left, right, ahead go left, right, ahead; `look` back goes to the first. Burrow of 6 tiles: `under` for 1.2 s ± 0.06 (12 m at 10 m/s), out at the exit; one of 7 tiles: `OUT`. Ends in the open: `OUT`. Into a crate: `SPIT` with `into` the crate. Into a `seller`: `SOLD`. Head on: `OUT`. Remove the tile underneath: `OUT`. Turn it: goes on the new way. One step of 1 s over `belt3` gives the same place as 20 of 0.05 within 0.05 m.
- [ ] **Step 2: See it fail, implement, `godot --headless --path . --import`, see it pass.** Commit `Carry: the way of a stream`.

### Task 3: Hands, legs and four poses

**Files:**
- Create: `scripts/client/features/carry.gd`
- Modify: `native/src/figures.rs` (`whole`, `quick`, `upper`, the lift from the ground, `limbs`), `scripts/client/figures.gd` (enum), `tools/strip.gd` (names), `scripts/client/world.gd` (`FEATURES`), `scripts/client/player.gd`, `scripts/client/ents.gd` (`over`, `_up_person`, `seat_at`), `scripts/client/hud.gd` (`_hint`, bar under the prompt), `tools/audio/synth.py` (`silver()`), `assets/audio/silver.ogg` (made), `scripts/client/director.gd` (shot `sold`)
- Test: `tests/unit.gd` (`test_poses`), strips and shots

**Interfaces:**
- Consumes: Tasks 1 and 2, `Player.held(on, seat, pos)`, `EntView.people[id].on/.seat`, `World.may_prank`, `Feature.busy/press`.
- Produces:
  - Actions `CARRY = 19, CARRIED = 20, TUMBLE = 21, FLOAT = 22`, the same in `figures.gd` and `figures.rs`. They fit the five bits of the people snapshot's `anim`, tool bits 0, so `Wire` does not change. **Later features begin at 23.**
  - `Player`: `var pace := 1.0` (times the walking speed), `var bound := false` (no running, fighting, building, dodging; `rmb` is ignored), `var manner := 0` (this action instead of the chosen one, tool 0), `var guide := Callable()` (`func(dt: float) -> void`, moves `pos`, `body_yaw` instead of `_physics` while valid), `var focus := Vector3.INF` (what the camera follows instead of `pos`), `func fling(vel: Vector3, from := Vector3.INF) -> void` (from INF: where they stand; features 04 and 16 call it), `var tumbling := false`
  - `EntView.over := {}`: id -> `[pos, yaw, look, action]` drawn instead of what the snapshots say, `[]` hides. Read in `_up_person` just before `nat.put`

**The poses** (angles `[bend, turn, tilt]`, first values, tune by strip):

| Action | whole | quick | Numbers |
|---|---|---|---|
| CARRY | no, legs walk on | .13 | torso −.10 with tilt .06 to the right against the load, left arm `[1.55, −.35, −.10]` with forearm 1.45 round the friend's knees, right arm from `calm` |
| CARRIED | yes | .10 | `off.y = −.92`, so `pos` is where the belly lies. Body −.90, torso −.95, head −.25, arms hanging `[1.9, 0, ∓.12]` swinging with `sin(life * 3.1) * .12`, legs .95, shins −.35. After a `restart`: both shins −1.2 and back within .35 s, body tilt ±.12, side by `combo` |
| TUMBLE | yes | .055 | body bend `−t * 6.5` about the hips, turn `sin(t * 2.1) * .5`, limbs flung: arms tilt ∓1.5 with `sin(t * 11 + side)` `* .35`, legs `[.5, 0, ±.35]` and `[−.2, 0, ∓.3]` by turns |
| FLOAT | yes | .16 | `off.y = −.92 + .06` and body +1.50: on the back, `pos` on the water, feet ahead. Arms tilt ∓1.15 with `sin(life * .9)` `* .12`, legs apart .16, toes up, all bobbing `sin(life * 1.6) * .02` |

CARRIED, TUMBLE and FLOAT are treated like RIDE in the three places where the body follows its carrier without steps, get no lift from the ground (`rest` 0, as FALL), and `limbs` skips CARRIED and FLOAT. TUMBLE leaves with the landing that FALL has (`was` TUMBLE counts as FALL for the knees). Head and eyes follow nothing in TUMBLE.

`seat_at` for `on < 0`: the left shoulder, point `(−.20, 1.50, .04)` of the torso joint, yaw the carrier's plus PI, so the head hangs behind. Through the carrier's own eyes the friend is drawn .22 m further left and .12 m back (by `over`), a hip and a knee at the edge of the picture and not a wall of wool.

**Feature `carry`:**
- `aim`: carrying: a wet stream tile (`w.pool.nat.deep > 0`) under the crosshair within 3 m gives `{use = "lay", text = "Lay in the stream", pos}`, else `{use = "set_down", text = "Set down"}`. Free hands, on foot, `w.may_prank(id)`, not resting: the nearest person within 2.2 m whose line from feet to 1.8 m the view passes within .45 m, not in a vehicle, on a serpent, attached or fallen: `{use = "lift", text = "Carry NAME"}`. Carried: `{text = "{jump} break free", bar = maxf(kicks / 6.0, t / 8.0)}` without `use`. Floating: `{text = "{walk} stand up"}` for the first 4 s.
- Prompt: `HUD._frame` shows a `UI.Gauge` of kind `BAR`, 180 x 8, under the prompt while the target has `bar`. `_hint` while carrying: `{hit} throw     {use} set down`.
- `use("lift")`: weapon away, `pace = CARRY.pace` (seat 1: 0.85), `bound`, `manner = CARRY`, `over[id]` at `seat_at(-me, 0)` with CARRIED every frame, `Net.send("lift", [id])`, sound `cloth`. If the snapshots do not say `on == -me` within 0.6 s, everything goes back. When they later stop saying so, too. The state of carrying is read from snapshots, never kept twice.
- `busy()` while carrying; `press()` throws: `start` = the shoulder, `v = flat look * 11 + UP * 6 + own flat speed + the push of a stream underfoot`. `Net.send("throw", [start, v])`, `over[id]` flies by the same formula as `fling` with `G` until their own `track` has moved 0.5 m away from the seat, at most 0.8 s, then 0.25 s of blending. Sound `swing1`.
- `set_down`: one step ahead is `pos + look * 0.9` on `surface`, or beside the carrier if a wall is between. `lay`: the middle of the tile.
- Carried (from `held` with `on < 0`): `manner = CARRIED`, `guide` puts `pos` at `seat_at`. Jump goes to the feature: `Net.send("kick", [])`, `nat.restart` on the own figure, sound `cloth`. At the sixth it stands up by itself at once, the host confirms. `use` does nothing. `kicked` from others: `nat.restart` on that figure. `loose`: notes the rest for the prompt.
- `thrown` for me: `player.fling(v, start)`. `fling`: sets `pos` (if given), `vel`, `grounded = false`, `launched = false`, `tumbling = true`, `manner = TUMBLE`. In `_physics` while tumbling: no steering, no change of flat speed, a blocked axis loses its speed (so they slide down walls), no `landed`, no blow to the camera above 0.3. On the ground: a wet stream under it: `float`. Else `tumbling = false`, sounds and dust of a landing.
- `float`: `drift = Drift.start(w.fac, p2)`, `manner = FLOAT`, `bound`, `guide`: `drift.step(dt, look)`, `pos.y` = the water of `_place` in `builds.gd` (deck + .30) interpolated between tile edges, `under`: 2.5 m below the ground and `focus` stays above it on the ground, `body_yaw` turns to `dir` with 8 a second. Sound `splash1..4` on lying down and at bends every 1.2 s at most. After 0.5 s any of `walk`, `jump`: stand (`vel.y = 2`). `OUT`: stand, with the stream's speed. `SPIT`: aside, to the right of `dir`, or left if that is built up, 4 m/s, up 5 m/s, by `fling`. `SOLD`: hide (`over[me] = []`), `focus` = 9 m above the Tower, `Net.send("sell", [id])`; no `sold` within 1 s, or `spat`: `SPIT` there. Being held, hit or fallen ends a float.
- Kneel (C, the action `kneel`) held for 0.5 s on a wet stream: `Net.send("lay", [])`, `float`.
- `sold` [who, by, id]: at the Tower burst `splash`, sound `silver`. `who` is hidden until `thrown` for them, at most 4 s.
- `warm(stand)`: one figure in each of the four poses.
- `silver.ogg`, 1.6 s, `python tools/audio/synth.py silver` (add `silver` to the dictionary at the file's end): a leather pouch set down (`filt(noise, 150, 900)`, 60 ms), then twenty coins at falling distance over 1.1 s, each two partials 3.1 and 5.2 kHz ± 8 % with `exp(-t * 28)`, `verb` 0.8 s, peak 0.5.

- [ ] **Step 1: Write the failing test** `test_poses`: a `NativeFigures` with one figure per action, `put` and 40 updates of 0.016 on flat ground: with CARRIED the hips (`joint` 0) are within 0.10 m of `pos`; with FLOAT the head is within 0.25 m of the height of `pos` and at least 0.5 m behind it against `yaw`; with TUMBLE the head is once above and once below the hips within 1.0 s; with CARRY at 3 m/s the feet still step (`steps` are reported), no number is NaN. `whole` actions report no steps.
- [ ] **Step 2: See it fail, implement Rust, `tools/build_native.sh`, see it pass.**
- [ ] **Step 3: Look** at `tools/strip.sh OUT.png carry worker`, `carried`, `tumble` (step 0.12), `float` (names added to the dictionary in `strip.gd`). Weight must show: the carrier leans, the carried folds over the shoulder and does not lie on air, nobody's arm goes through a chest.
- [ ] **Step 4: Implement the feature and the hooks**, `tools/check.sh`.
- [ ] **Step 5: Shot `sold`** in `director.gd`, like `_people`: `_carry` (from the side and through the carrier's eyes), `_throw` (0.4 s after), `_float` (in a bend, from above and through the floater's eyes), `_bar` (the prompt with half a bar). Look at each.
- [ ] **Step 6: Run** `tests/opening.sh`, `tests/pad.sh` (A six times frees, RT throws, X sets down), `tests/frames.sh`, `tests/run.sh`. Commit `Carry: hands, streams and four poses`.

### Task 4: Two friends, a loop and a Tower

**Files:**
- Create: `tests/crew/carry.gd`
- Modify: `tests/client_bot.gd` (`net`), `tests/net.sh`, `docs/GAME_DESIGN.md`, `docs/NETWORKING.md`, `docs/ART_GUIDE.md`, `README.md`
- Test: `tests/crew.sh carry`, `tests/net.sh`, `tests/feel.sh`

**Interfaces:**
- Consumes: everything above, `CrewScene`.
- Produces: scene `carry`; the bot's report gains `attached`: how many people it sees with `on < 0` whose carrier it does not see.

- [ ] **Step 1: Write the scene.** The host lays with `Stage.belt` a way of `belt1` with two bends to a parting, from there left into a dead end with a crate and right through a burrow of 5 tiles to a powered `seller`, and a mast 40 m off.
  1. The guest walks within 2 m, the host looks at it and presses E: within 0.1 s the host's own picture shows CARRIED, within 1 s `b.sim` has `on == -host`. The host walks 10 m: at most 3.3 m/s. The guest is always within 1 m of the shoulder on both machines.
  2. The guest presses jump six times: free on its own machine in the same frame as the sixth. E again at once: no prompt for 6 s.
  3. Lift, look at the stream 5 m away, LMB. The guest's place never jumps more than 1.5 m between two frames, on either machine. It lands in the stream and floats (`manner == FLOAT`).
  4. The guest looks right before the parting, goes through the burrow and is sold: `credits` + 20, toast with both names, 3 s later at 60 m above the mast, 10 s later on its feet beside it with the same pack and health.
  5. The guest lies down with kneel, looks left, is spat out beside the crate. Then right: `spat` at the Tower, no talents.
  6. The host turns `pranks` off: no prompt "Carry". On again, lifts, and the host is hit for 5 by `take_hit`: both stand.
- [ ] **Step 2: See it fail with one hook taken out, then pass** three times in a row, and once more with the bad line of `tests/feel.sh` between them.
- [ ] **Step 3: `tests/net.sh`:** from second 8 every second bot lifts whoever stands next to it, and throws after 2 s. The bot with the highest id leaves while it carries. The report must have `attached == 0`, and every bot can walk 1 m at the end.
- [ ] **Step 4: Run** `tests/net.sh`, `tests/feel.sh`, `tests/raid.sh`, `tests/play.sh`, `tests/run.sh`.
- [ ] **Step 5: Words.** `docs/GAME_DESIGN.md`, a line under "Bring friends": "A friend can be carried, thrown, laid in a stream and sold at the Tower of Babel. It costs them seconds, never progress". `README.md`, keys: E "carry a friend", LMB "throw them", hold C on a running stream "lie down in it". `docs/NETWORKING.md`: the actions and messages of Task 1, and "a thrown person is flown by their own machine". `docs/ART_GUIDE.md`, "Movement": the four actions and that 23 is the next free number. Commit `Sold into Egypt: a scene for two`.

## Departures from the spec

- **The line of the sale** reads "And NAME sold NAME for twenty pieces of silver.", with "And" as in the other wording, so both read as one sentence of a book.
- **Setting down onto a stream** has its own prompt, "Lay in the stream", when the crosshair is on running water within 3 m. One step ahead is hard to aim at a stream 2 m wide.
- **At a parting** the look decides only when it points within 60 degrees of an exit, else the first exit in the building's own order.
- **A sale through the Tower asks no power** and no research beyond having the Tower: the line says nothing about a dark Tower, and being stuck in front of one is no fun.
- **`use` does not free somebody carried by a friend**, though it leaves every other seat: otherwise six jumps would be pointless.
