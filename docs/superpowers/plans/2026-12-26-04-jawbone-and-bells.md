# The Jawbone and the Bells Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A bone that sends friends and raiders flying, and bells that make a friend ring until serpents come.
**Architecture:** Two parts, `jawbone` and `bells`, hold the rules. The striker's machine judges what it hits, the victim's machine judges the parry and flies itself with `Player.fling`, the host checks who may and says who did it. Bells enter the world through two small hooks, `Part.noises()` and `Part.spare()`.
**Tech Stack:** Godot 4.8, GDScript, Rust (`native/src/figures.rs`: one pose, one tool), Blender Python, numpy (sounds).
**Spec:** docs/superpowers/specs/2026-12-26-04-jawbone-and-bells-design.md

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

- The victim's answer to a blow is lost, late or comes twice, or the victim leaves in between: one line at most, nobody flies twice (Task 1).
- A belled player with little health meets a serpent whose next blow is already on its way: 25 health stay (Task 2).
- A raider thrown at a wall, over a stream, off the plateau, or dying in the air: it never ends inside a machine and never hangs in state `thrown` (Task 1).
- Pinning on oneself while kneeling, and still kneeling two seconds later: the bells stay until you have stood up once (Task 2).
- The rule for pranks switched off, or the victim opting out, in the middle of either (Tasks 1 and 2).

---

### Task 1: The jawbone, rules

**Files:**
- Create: `scripts/sim/parts/jawbone.gd` (`class_name Jawbone extends Part`)
- Modify: `scripts/data.gd` (`GEAR.jawbone`, `JAWBONE`), `scripts/sim/sim.gd` (row in `PARTS`; first line of `_enemy`: `if e.state == "thrown": return`), `scripts/wire.gd` (`STATES`: `"thrown"` appended as the last entry; whoever merges later appends after it, never between), `scripts/client/ents.gd` only in Task 3
- Test: `tests/unit.gd`

**Interfaces:**
- Consumes: `Part`, `Sim.may_prank(by, on)`, `P.on`, `Sim.happen` (foundation); `hurt_enemy`, `Factory.wall`, `Sim._tile`, `Factory.beltlike`, `_craft` (existing).
- Produces:
  - `Data.GEAR.jawbone = {name = "Jawbone of an ass", tech = "blade2", cost = {gear = 20, steel = 10}, say = "Sends friends and raiders flying. {jawbone} takes it in hand"}` as the last row. Made by the existing `_craft`. Old worlds do not get it for nothing, because its id is not the name of a technology
  - `Data.JAWBONE := {reach = 3.0, arc = 0.2, time = 0.5, hit = 0.28, out = 14.0, up = 8.0, rest = 5.0, harm = 6.0, throw = 9.0, heavy = 2.0, wall = 45.0, air = 0.5, answer = 3.0}`. `arc` is the smallest cosine to where the striker looks, 78 degrees to each side
  - Action `smite [yaw: float, peers: Array, ids: Array]`, action `smitten_as [by: int, how: String]` with `how` `""` or `"parry"`
  - Message `smitten [by: int, from: Vector2, vel: Vector3, back: bool]` to one person. `back` is true for the striker who was parried: that one cannot be parried again and is not answered
  - Happening `smote [victim's name]` (`who` = who struck, also for a parry, with the names the other way round), and `swung [yaw]` at every swing, for features whose things a swing can move (thorns, frogs)
  - `static Jawbone.path(terrain: Terrain, fac: Factory, from: Vector2, dir: Vector2, metres: float) -> Array` `[to: Vector2, blocked: bool]`
  - Wire state `thrown` for raiders

Rules decided:
- **`smite`** needs the gear, `p.dead <= 0`, no vehicle, no serpent, `p.on == 0`, and 0.4 s since that player's last swing.
- **A friend** `q` counts when `s.may_prank(p, q)`, `q` is on foot (`vehicle`, `worm` and `on` all 0), its rest is over, and it is near: with `trust` listed in `peers` and within 14 m, without `trust` within 3.0 m, inside `arc` and with no `fac.wall` between. Rest: `_rest[q.peer] = s.time + 5.0`, set at the blow, parried or not.
- Direction: from striker to victim, the striker's yaw when they stand closer than 0.1 m. `vel = Vector3(dir.x * 14.0, 8.0, dir.y * 14.0)`. Health, pack and water are not touched.
- With `trust` the host sends `smitten` and keeps `_open[q.peer] = {by, dir, t = 3.0}`. `smitten_as [by, how]` that fits an open blow closes it; anything else is ignored. `""`: everybody reads `"%s smote %s with the jawbone of an ass." % [striker, victim]` (`info`). `"parry"`: the striker gets `smitten [q.peer, q.p2(), -dir at 14 and 8 up, true]`, `fx_others("parry", q.pos, 0, q.peer)`, everybody reads `"%s turned the jawbone upon %s." % [victim, striker]`. An open blow without an answer ends after 3 s, when either leaves, or when `may_prank` has become false: no line. Nor is there one for somebody who sits on something by the time the answer is here.
- One swing is one line, `"Ada smote Bo, Cid and Dan with the jawbone of an ass."`, and one for all who turned it. With `trust` the answers are gathered until the last is here, at most 1 s from the first. Everybody but the striker gets `fx smite` at each friend who flies, with their peer. However many turn one swing, the striker flies once.
- `state()`: `{rest = [[peer, seconds left]]}` while there are any, so that nobody is shown a blow that never came.
- Without `trust` the host judges the parry as `hurt_player` does (`block`, `block_t < 0.28`, angle below 1.3) and goes on at once.
- **A raider** counts like in `_player_attack`: listed and within 14 m, or without `trust` within 3.0 m and inside `arc`. Halos do not stop it, it is slow. `hurt_enemy(e, 6.0, p.peer)`; no blade and no mod changes that number. If it lives: `path` with 9 m, a `champion` 2 m; `e.state = "thrown"`, `e.t = 0`, `e.from`, `e.to`, `_flying[e.id] = blocked`.
- `path` steps 0.3 m from `from`. It stops at the last free point before a `fac.wall(at, next, false)` or a `_tile(next)` that is not `beltlike`, and says blocked. Safe buildings block too. Never past 1300 m.
- `tick` moves the thrown along `from` to `to` in 0.5 s. Then blocked: `fx("bash")` to all, the striker too, `hurt_enemy(e, 45.0, striker)` and, if it lives, `state = "stagger"`, `t = 0`; free: `state = "walk"`, `cd = maxf(cd, 0.8)`. A thrown one that is gone is dropped from `_flying`. Buildings lose nothing, ever. A raider in the deep grass is already prey for `_bite` and `_trample`.

- [ ] **Step 1: Write the failing tests** `test_jawbone` (friends), `test_jawbone_raider`, additions to `test_wire` and `test_workshop`:

```gdscript
func test_jawbone() -> void:
	var s := sim(); s.raid_t = 1e9; var got := []; s.emit = func(m, d, p = 0): if m == "smitten" or m == "toast" and "jawbone" in d[0]: got.append([m, d, p])
	var a := s.join(1, "Ada"); var b := s.join(2, "Bo"); a.pos = s.terrain.at(Vector2(60, 60)); b.pos = s.terrain.at(Vector2(60, 58)); got.clear()
	s.request(1, "smite", [0.0, [], []]); var v: Vector3 = got[0][1][2]
	ok(got[0][0] == "smitten" and got[0][2] == 2 and is_equal_approx(Vector2(v.x, v.z).length(), 14.0) and v.y == 8.0 and v.z < 0.0, "14 away and 8 up")
	ok(got[1][1][0] == "Ada smote Bo with the jawbone of an ass." and b.hp == 100.0, "said by name, unhurt")
	got.clear(); run(s, 4.0); s.request(1, "smite", [0.0, [], []]); ok(got.is_empty(), "five seconds of rest"); run(s, 1.2); s.request(1, "smite", [0.0, [], []]); ok(got.size() == 2, "and again")
	got.clear(); run(s, 6.0); b.block = true; b.block_t = 0.1; b.yaw = PI; s.request(1, "smite", [0.0, [], []])
	ok(got[0][2] == 1 and got[0][1][2].z > 0.0 and got[0][1][3], "a parry throws the striker")
```

  Also: behind the striker and at 3.4 m nothing; `b.fair = false`, `rules.pranks = false`, `b` driving, riding, carried or fallen: nothing; without the gear nothing. With `s.trust = true`: the toast only after `smitten_as [1, ""]`, a second answer or one with the wrong `by` says nothing, no answer for 4 s says nothing and leaves `_open` empty, `smite` with a peer 20 m away or an unknown peer does nothing.
  `test_jawbone_raider`: a raider (60 health) in the open: 54 left, 9 m away (within 0.3) after 0.6 s, state `walk`; with a `wall` building, a crate and a `panel` 4 m behind it in turn: 9 left, `stagger`, its tile free, the building's health unchanged; over a `belt1`: 9 m; a champion: 2 m; a raider with 5 health dies of the blow and `_flying` is empty; one killed in the air leaves no trace.
  `test_wire`: a row with state `thrown` survives. `test_workshop`: 20 gear and 10 steel gone, never twice, not without `blade2`.
- [ ] **Step 2: Run** `tests/run.sh test_jawbone test_jawbone_raider`. Expected: fails, unknown action.
- [ ] **Step 3: Implement.** Run `tests/run.sh`, `tests/raid.sh`, `tests/defence.sh`. `test_workshop` wants the picture of Task 4: put in the finished icon first (Task 4, step 2). Expected: pass. Commit "The jawbone of an ass".

### Task 2: The bells, rules

**Files:**
- Create: `scripts/sim/parts/bells.gd` (`class_name Bells extends Part`)
- Modify: `scripts/sim/part.gd`, `scripts/sim/sim.gd` (`PARTS`, `noises`, `_worm`, `_bite`), `scripts/data.gd` (`BELLS`), `scripts/client/world.gd` (`_fx`: `"roar"` plays `worm_roar` at the place, volume 1.0)
- Test: `tests/unit.gd`, one line each for the two hooks in `docs/ARCHITECTURE.md`

**Interfaces:**
- Consumes: `Sim._at(p, "workshop")`, `Sim.can_afford`, the way `_craft` pays, `may_prank`.
- Produces:
  - `Part.noises() -> Array`, default `[]`: rows `[pos: Vector2, loudness: float, entity id or 0]`, with the wearer's peer as a fourth value for a lure. `Sim.noises()` appends the ordinary ones, `Sim.noises(true)` gives the lures alone. *Corrected after the review: lures in the common list drew every serpent off the harvesters*
  - `Part.spare(p: Sim.P, n: float, e: Sim.Ent) -> float`, default `n`: how much of a serpent's blow reaches a person. Asked of all parts in turn before `hurt_player` in `_bite` (85) and in `_worm` state `circle` (15). A result of 0 hurts nobody and sends nothing
  - `Data.BELLS := {cost = {plate = 2}, most = 3, pin = 1.6, back = 0.3, hear = 40.0, noise = 8.0, time = 180.0, call = 90.0, kneel = 2.0, spare = 25.0}`
  - Actions `cast_bells []`, `pin_bells [peer: int]`
  - `state()`: `{worn = [peers]}`, empty without any. Who pinned them is in no message before the end, so nobody else is told how many somebody has left either: `bells [n]` goes to the owner alone, after every `cast_bells` and `pin_bells`, refused or not, and `hello` is `{n}` for whoever joins. *Corrected: `have` in the state gave the pinner away*
  - Happening `belled [wearer's name]` (`who` = who pinned) when they come off, not before, so that no chronicle gives it away
  - `keep()` is `{}`: neither bells in the hand nor bells on a robe are saved

Rules decided:
- **Casting**: at the carpenter's shop, 2 plates, only when you carry none: then you have 3. Otherwise `toast("You carry bells already", "bad", peer)`. With too few plates the line `_craft` uses.
- **Pinning on a friend**: `may_prank(p, q)`, at least one bell, both on foot, `q` wears none, `p.sneak`, within 1.6 m and behind: the cosine between the way `q` looks and the way from `p` to `q` above 0.3. With `trust` within 4.0 m and without asking for behind: the pinner's machine saw it. Refused in silence. Costs one bell. **No toast, no effect, no sound, to anybody**, only `bells [n]` to the pinner.
- **On yourself**: `pin_bells` with your own peer while `p.anim & 31` is 15 (kneeling), rules for pranks or not.
- **Noise**: a wearer who is `moving`, on foot, on open ground and not more than 3 m above it gives `[p.p2(), 8.0, 0, p.peer]`, sneaking or not. Steps ring, broken steps too.
- **The serpent** (*corrected: called by the bells or by something else, for its whole life*): the bells keep a meter of their own, the seconds in which somebody rings. It stays where it is while they stand, and is 0 when nobody wears any. At `BELLS.call`, 90, it calls one serpent, from the side with the least rock, with `home` = the wearer (`home` is the watchmen's field, other serpents have 0), unless one of theirs is about. `home` is never changed. In `approach` a serpent with `home != 0` hears only lures, all others, the old one too, only the rest. `Sim.threat`, and how many serpents the works may have at once, know nothing of the bells. Only the wearer reads "SERPENT", as after steps of their own. At `d.length() < 5.0` with `e.home != 0`: `state = "circle"`, `t = 0`, `fx("roar", terrain.at(e.pos), e.id)` instead of `emerge`. It has rushed past, circles 32 s like any other, can be mounted with the crook, and leaves. It bites neither harvesters nor buildings on its way.
- **Spare**: for everybody, belled or not, when `e.home != 0`, and only then (*corrected: an ordinary serpent bites a wearer like anybody else*), `clampf(p.hp - owed - 25.0, 0.0, n)`, where `owed` is the sum of what this part let through in the last 30 s with `trust`: the client's word on earlier blows may still be on its way, for as long as a line may stand still. Raiders, thirst and falls are not softened.
- **End**: 180 s (counted in `tick`), kneeling 2 s without a break after having stood at least once since the pin, falling, leaving, opting out, `rules.pranks` off (not for bells you pinned yourself). Then `"%s had hanged bells upon %s." % [by, wearer]` to all (`info`) and the happening. Pinned on yourself: neither. Names are kept as strings, the pinner may be long gone.

- [ ] **Step 1: Write the failing tests.** `test_bells`: 2 plates give 3, a second time refused and nothing paid, away from the shop refused; pinned from behind sneaking: `worn == [2]`, two left, not one message but `bells [2]` to the pinner; from the front, upright, at 2.0 m, on somebody belled, on an opted-out friend, with the rule off: refused, still three. `noises()` holds `[_, 8.0, 0, 2]` only while `moving` on open ground, sneaking too, not on rock, standing or driving. They end at 180 s (there at 179), after 2 s of kneeling (there after 1.5 s, and after 1.5 s, standing, 1.5 s), on `leave`, on `kill_player`, on `fair` false, each with exactly `"Ada had hanged bells upon Bo."` once. Pinned on oneself while kneeling: still there after 5 s of kneeling, gone 2 s after kneeling again, no line. `to_save()` holds nothing of them.
  `test_bells_serpent`: on open ground with the wearer walking a serpent comes within 160 s and `threat` stays as it was; it goes from `approach` to `circle` and never to `emerge`; bells ended at any moment, a friend beside, with and without `trust`: nobody dies of it; `s._bite(w)` of the serpent the bells called leaves somebody with 30 health 25 and the pack, with 20 health 20; one of the works hurts a wearer as before; with `trust` two `_bite` in one tick announce 5 and then nothing. With `gear` holding `hooks` the wearer can `mount` it.
- [ ] **Step 2: Run** `tests/run.sh test_bells test_bells_serpent`. Expected: fails.
- [ ] **Step 3: Implement**, `tests/run.sh`, commit "Golden bells".

### Task 3: Hands, prompts, sound

**Files:**
- Create: `scripts/client/features/jawbone.gd`, `scripts/client/features/bells.gd`
- Modify: `native/src/figures.rs`, `scripts/client/figures.gd` (`SMITE = 23`, `JAWBONE = 6`), `scripts/client/player.gd` (`command("swap")`, end of an act), `scripts/client/ents.gd` (`_up_fighter`, `footfalls`), `scripts/client/feature.gd` (`foot`, `bench`), `scripts/client/hud.gd` (`_workshop`), `scripts/client/world.gd` (`FEATURES`), `tools/strip.gd` (`smite = 23`, tool as an option)
- Test: `tests/unit.gd` (`test_figures` covers every action number), `tests/pad.sh`

**Interfaces:**
- Consumes: `Player.fling(vel: Vector3) -> void` and action `TUMBLE = 21` (feature 02), `Feature.busy/press/command`, `Player.guard(from)`, `World.may_prank(on)`.
- Produces:
  - `Feature.foot(fig: int, at: Vector3)`: every footfall of a figure within 70 m. `EntView.footfalls` calls it for all features with `int(a[i])`
  - `Feature.bench(type: String, v: Control)`: a feature may add cards to the window of a station. `hud._workshop` calls it with `"workshop"` after its own rows
  - Tool number 6 in `P.anim >> 5` (7 is the last one free), `P.anim & 31 == 23` for the swing

- [ ] **Step 1: The pose** in `figures.rs`: `const SMITE: i32 = 23; const JAWBONE: i32 = 6;`. The bone hangs on `W2`. `stance` like `HEAVY`, `quick` 0.045, `calm` and `ready` like tool 2 with the wrist at -0.30 and -0.70, `upper` with `k = s(0.0, 0.24, t)`, `w = s(0.24, 0.34, t)`, `o = s(0.38, 0.50, t)`: `TORSO = [-0.05k - 0.20w + 0.15o, 0.85k - 1.60w + 0.55o, 0]`, `BODY[1] = 0.30k - 0.70w + 0.30o`, `ARMR = [0.95k + 0.10w - 0.45o, -0.90k + 1.50w - 0.50o, 0.90k - 0.60w]`, `FORER[0] = 1.25k - 0.95w + 0.50o`, `W2 = [-0.60 - 0.50w, 0, 0.90k - 1.40w]`, `ARML = [0.30k + 0.45w, -0.30, -0.70k + 0.30w]`, `HEAD[1]` against torso and body times 0.8, hips 0.22 m forward with `w`. A flat swing from behind the right shoulder round to the left hip, the whole back in it. These are where to begin; the strip decides.
  `tools/build_native.sh`, `tools/strip.sh OUT.png smite worker 0.0 0.1` and `smite eyes 0.0 0.045`. Look: wind-up readable from afar, bone never through the head, crosses the picture in first person.
- [ ] **Step 2: Jawbone feature.** `command("jawbone")` (key 4): with the gear, on foot and not building `w.player.weapon = 6`, sound `cloth`; without it `hud.toast("Make a jawbone at a carpenter's shop first", "bad")` when `blade2` is known, else nothing. `swap` goes through 0, 1, 2 and, when `w.has_gear("jawbone")`, 6. `busy()` while `weapon == 6`, on foot, no plan in hand.
  `press()`: when `act == 0`: `act = Figures.SMITE`, `act_t = 0`, `body_yaw = yaw`, sound `swing_heavy`. The player's act ends for `SMITE` after 0.5 s; holding the button swings again. In `step`, once per swing at `act_t >= 0.28`: friends within 3.0 m, inside the arc, `w.may_prank`, on foot, no wall between; raiders by the same measure as in `ents.cut`. `Net.send("smite", [yaw, peers, ids])` even when it met nothing. For what it met at once and without waiting: sound `smite` there, `Pad.buzz(0.8, 0.8, 0.15)`, `w.tempo.strike(2)`, raiders' `state = "thrown"` with `sure = now + 0.4` and their flash.
  `on("smitten", [by, from, vel, back])`: `back` or `player.guard(from) != "parry"`: `player.fling(vel)`, sound `smite` at you. Parried: the parry's own effect, sound and `tempo.strike(3)` as in `World._struck`. Not `back`: `Net.send("smitten_as", [by, how])` with `"parry"` or `""`. On a vehicle, serpent or shoulder by now: only the answer `""` without flying.
  Whom `state.parts.jawbone.rest` names, or `weary` by the state of `carry`, meets no blow: neither sound nor buzz nor stop. `fx smite [place, peer]` is a blow on somebody else: sound `smite` there, unless the peer is your own.
- [ ] **Step 3: Thrown raiders** in `_up_fighter`: state `thrown` counts `e.air` up in seconds, draws `Figures.TUMBLE` and lifts `g` by `4.0 * 1.4 * u * (1.0 - u)`, `u = clampf(e.air / 0.5, 0, 1)`; leaving the state sets `e.air = 0` and puffs `land` at its feet.
- [ ] **Step 4: Bells feature.** `aim`, before anything else in the hands' reach: carrying bells, sneaking, a friend with `w.may_prank`, unbelled, within 1.6 m, in front of you (cosine 0.6) and with their back to you: `{by = "bells", use = "pin", peer = id, text = "Pin the bells"}`. Kneeling with bells and no other target: the same with your own peer. For somebody who opted out there is no prompt and no word why. `use`: `gesture(Figures.PLACE)`, `Net.send("pin_bells", [peer])`, the count falls at once, no sound. `on("bells", [n])` and `hello` say how many you really have.
  `bench("workshop")`: one card like those of the gear: icon `gear_bells`, "Golden bells", "Pin them on a friend from behind, on broken steps. Serpents hear them", cost 2 plates, "3 bells" at the right while you carry some ("2 bells", "1 bell"), else the button "Press" (or where to go, `hud._off_text`), which sends `cast_bells`.
  `foot(fig, at)`: is `fig` the figure of somebody in `worn`: others within 40 m play `bell` at `at + 1 m`, volume `0.9 * (1.0 - d / 40.0)`. Your own: volume 0.3, from 6 m beside you, left or right, the side drawn anew every 8 s, never straight ahead: it sounds like somebody else.
  `step`: one MultiMesh of `bells` with 8 places at `figs.nat.joint(fig, 0)`, 0.17 m behind the hips at 0.86 m, swinging with the step. Hidden for whoever is not drawn, drives or has fallen.
- [ ] **Step 5: Run** `tools/check.sh`, `tests/run.sh`, `tests/pad.sh`, `tests/feel.sh`, `tests/frames.sh`. Expected: pass, no slower frame. Commit "Swing, prompt and ring".

### Task 4: Models, pictures, sounds

**Files:**
- Modify: `tools/blender/people.py` (`TOOLS`: `j6=('w2',6)`, `jawbone(P)`, called in `worker` and wherever another body carries the pilgrims' tools, such as `shamed` of 01), `tools/blender/icons.py` (`gear_jawbone`, `gear_bells`), `tools/blender/eden.py` (`bells`), `tools/audio/synth.py` (group `bone`), `scripts/client/director.gd`
- Create: `assets/models/bells.glb`, `assets/icons/gear_jawbone.png`, `assets/icons/gear_bells.png`, `assets/audio/{smite,bell1,bell2,bell3,bell4}.ogg`

- [ ] **Step 1: Models.** The jawbone: 0.62 m, one half of an ass's jaw, a long flat bow of bone (`marble`) that rises at the back into the broad hinge, seven worn cheek teeth (`white`) along the inner edge and three front teeth at the tip, the thin end wound with leather as the grip (`GRIP`, joint `j6`). It must read as a jaw in silhouette, not as a club. The bells: three golden bells (`gild`), 0.06 m, one a little bigger, with a slit and a clapper, between them a small pomegranate of blue wool (`cloth2`), as in Exodus 28:33, on one ring. `python tools/blender/people.py worker && python tools/blender/eden.py bells`, also `shamed` when 01 is in. `tools/look.sh OUT.png bells worker`, `tools/strip.sh OUT.png guard hand` for the fist.
- [ ] **Step 2: Icons.** `gear_jawbone` upright, teeth to the left; `gear_bells` three bells on their ring from the front. `python tools/blender/icons.py gear_jawbone gear_bells`. Look at them at 84 px in the workshop's window.
- [ ] **Step 3: Sounds.** `smite`: `wood(.2, 220, 26)` and a dull `blow`, a short rattle of teeth (`wood` at 900 to 1400 Hz, five ticks in 90 ms), 0.5 s, comic and dry, not cruel. `bell1..4`: 0.7 s, `brass` at 1760, 2349, 1976 and 2637 Hz with `dec` 7, two strokes 40 ms apart. `python tools/audio/synth.py bone`.
- [ ] **Step 4: Pictures.** Two names in `Director`: `smite` (one pilgrim at 0.30 s of the swing, a friend 3 m off the ground in `TUMBLE`, a raider thrown against a wall) and `bells` (a pilgrim sneaking up behind another who wears them, `--hud`). `tools/shot.sh OUT 960x540 smite bells arms st_win_workshop`. Look: the jaw reads at 10 m, the bells catch light but do not shout, the card fits.
- [ ] **Step 5: Run** `tools/check.sh`, `tests/run.sh`, `tests/ui.sh`. Commit "Bone, bells and how they sound".

### Task 5: Two people, the words

**Files:**
- Create: `tests/crew/smite.gd`, `tests/crew/bells.gd`
- Modify: `README.md` (keys: `4` beside `1, 2, 3 or Q`; the line on the carpenter's shop), `docs/GAME_DESIGN.md`, `docs/NETWORKING.md` (the messages of both parts, state `thrown`), `docs/ART_GUIDE.md` (tool 6, bone and bells among the sounds)

- [ ] **Step 1: `smite`.** Host has the gear, stands 2 m before the guest on flat rock with 20 m free, presses 4 and clicks. Guest: `until` it is off the ground within 1 s, lands 8 to 26 m away, health 100, the line with both names arrived on both sides, exactly once. Again within 2 s: the guest does not move. After 6 s the guest looks at the host and holds the guard from 0.1 s before the blow (`b.mark` keeps them in step): the host flies, the guest stays, "turned the jawbone upon". Then the guest opts out: nothing.
- [ ] **Step 2: `bells`.** The guest has bells (`sim.parts.bells.have` at the host, `bells [n]` at the guest), sneaks up behind the host and presses E: no toast on either side within 2 s, `worn` holds the host for both, the host walks 5 m and both count `foot` calls for the host's figure. The host kneels 2 s: gone, the same line on both.
- [ ] **Step 3: Run** `tests/crew.sh smite` and `tests/crew.sh bells`, three times each. Expected: pass.
- [ ] **Step 4: Words.** `GAME_DESIGN.md`, "Fighting is timing": the jawbone throws, a wall does the harm. "Bring friends": bells, who may be belled, and that a crew that wants a serpent sends somebody with bells into the grass.
- [ ] **Step 5: Run** `tests/run.sh`, `tests/crew.sh`, `tests/net.sh`, `tests/raid.sh`, `tests/pad.sh`. Expected: pass. `tests/balance.sh` is not touched by any of this. Commit "Two scenes with bone and bells".

## Departures from the spec

- "At most 3 carried": pressing is refused while you still carry one, so 2 plates always buy 3 bells.
- A serpent that comes for bells goes from its approach straight into circling, with a roar. "Rushes past" is that approach at 20 m/s, not a movement of its own.
- Bells pinned on oneself end without the line: there is no secret to tell.
- The pomegranate between the bells is new. The verse has it.
