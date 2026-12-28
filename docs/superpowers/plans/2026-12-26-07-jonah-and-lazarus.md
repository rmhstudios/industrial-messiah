# Jonah and Lazarus Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Being bitten or falling beside friends becomes a rescue: out of the serpent's belly, or home over somebody's shoulder.

**Architecture:** Two parts on the server. `jonah` answers `Part.spare` of feature 04 and turns a bite into a swallow, keeps the serpent circling and lets people out. `lazarus` keeps a fallen friend's pack and time, and raises them. Two features on the client show the belly, the bulge, the body, the prompts and the linen. The serpent stays in its state `circle` and seats use the foundation's `on` and `seat`, so nothing on the wire changes.

**Tech Stack:** Godot 4.8, Rust (`native/src/worm.rs`), Blender (`eden.py`, `people.py`), `synth.py`.

**Spec:** docs/superpowers/specs/2026-12-26-07-jonah-and-lazarus-design.md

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

- Somebody stays in a serpent that is gone, or lies as a body nobody can raise, because the last friend left or fell in the same tick (Task 1: `test_jonah_ends`; Task 2: `test_lazarus_ends`).
- A solo player, or the last one standing, waits longer or keeps more than today (Task 1: `test_jonah`; Task 2: `test_lazarus_ends`).
- A pack counted twice or lost: saving, leaving, raising and the 120 s all touch it (Task 2: `test_lazarus_pack`).
- Coughed up into a wall, a rock or under the ground, or hurt by the serpent's body the moment they land (Task 1: `test_jonah_out`).
- On a bad line the bite comes while you roll away: your own machine must decide, as for every blow (Task 1: `test_jonah_trust`; Task 5: scene).

---

### Task 1: Swallowed, and out again

**Files:** Create `scripts/sim/parts/jonah.gd` · Modify `scripts/data.gd` (`JONAH`), `scripts/sim/sim.gd` (`PARTS`, new `afoot`, `_bite`, `_worm`, `hurt_worm`, `_enemy`, `_enemy_strike`, `_thirst`) · Test `tests/unit.gd`

**Interfaces:**
- Consumes `Part.spare(p, n, e) -> float` (feature 04, built before this one, asked in `_bite` with 85 and in `circle` with 15), `Sim.hold / let_go / held_by`, `Sim.happen`, `Sim._shore`.
- `Data.JONAH := {time = 50.0, slow = 0.5, near = 90.0, harm = 80.0, horn = 60.0, kneel = 2.0, cough = 12.0, seat = 100, places = 8, blow = 0.5, grace = 4.0, slime = 20.0, deep = 14.0}`
- `Sim.afoot(p: P) -> bool`: `p.vehicle == 0 and p.worm == 0 and p.on <= 0`, asked instead of the same question in `_enemy` (whom it chooses), `_enemy_strike`, `_bite`, the harm in `circle` and `_thirst`. Feature 14 uses this function as it is
- Part `jonah`: `var bites := 0` · `full(id: int) -> bool` · `sweep(p: Sim.P, e: Sim.Ent) -> bool` · `hurt(e: Sim.Ent, n: float)` · `out(id: int, how: String)`, `how` one of `wound horn rider slain land` · `keep() -> {bites = n}`
- Actions `gulped [serpent id]`, `writhe []`, `cough [serpent id]`. Messages: `gulp [serpent id, reach]` to one, `swallowed [peer, serpent id]`, `writhe [serpent id]`, `coughed [peer, start: Vector3, vel: Vector3, how]` to all. Seats 100 to 107 of a serpent are its belly
- Happenings `swallowed` (who: the swallowed, `[]`) and `freed` (who: the swallowed, `[how]`), as the verses of feature 05 expect them

**Rules:**
- **When:** `spare` with `n >= 85` for somebody `afoot` and alive (whoever wears feature 04's bells has a smaller `n` by then: `jonah` stands after `bells` in `PARTS`), while another living player is connected, and `bites` is even. All who stand in one bite share one turn: the turn is decided once for each bite (`s.time` more than 4 s after the last). `bites` goes up by one when somebody was really swallowed or really bitten with a friend there, once for each bite. A bite that everybody rolled out of does not count.
- `_bite`, harvester lost: `if d: _exit(d)`, then `if not parts.jonah.sweep(d, e): hurt_player(d, 60.0, e.pos)`. `sweep` asks the same questions without the 85.
- **Who decides:** without `trust` at once, and not while `p.dodge > 0`. With `trust`: `gulp [id, reach]` (0 for a sweep: no way to roll out of it) and `spare` returns 0. The host waits 3 s for `gulped`; only somebody who was asked is believed.
- **Swallow:** whoever they carry is let go, they are let go by whoever carries them, `hold(p, e.id, 100 + first free)`. A ninth is bitten as today. The belly's record: 50 s left, place, harm 0, the timer of every horn. Toast to all: `The serpent swallowed %s whole. Wound it or sound a ram's horn` (`bad`).
- **The serpent**, each tick while full: state `approach` or `leave` becomes `circle`; `e.t` is held at 10 or less, so it does not leave; more than 90 m from the place it turns toward it with 1.2 a second. In `_worm`, `circle` moves with 9.0 times `slow`. It can be mounted as ever; let go by its rider it circles on. Nobody in the belly is thirsty, seen by raiders or hurt.
- **Freed:** `hurt(e, n)` is the first line of `hurt_worm`: sum 80 or more: `out(id, "wound")`; if this blow kills it, `out(id, "slain")` before it is gone. A horn within 60 m whose `timer` grew since the last tick: `horn` (the horn that called the serpent already sounded and does not count). `cough [id]` from its rider: `rider`, the 2 s were counted on the rider's machine. 50 s: `land`. No other living player connected any more: `land`, at once.
- **Out:** start = 6 m ahead of `e.pos`, 3 m above the ground. Direction: the first of heading +0, ±0.5, ±1, ±1.6, PI at whose 9 m lies neither rock nor building. 12 m/s: 9.8 flat and 6.9 up; several people 0.25 rad apart. `land`: the place is `_shore(e)`, 3 flat and 4 up, inland. First `let_go(p, start)`, then `coughed`. For 4 s after that `spare` gives them 0 for everything. Then the serpent leaves (`leave`, `t = 0`), if nobody rides it. Toast: `land`: `*And it vomited out %s upon the dry land.*`, else `The serpent coughed up %s` (`good`).
- `writhe`: only from a belly, at most every 0.5 s, passed on to all.
- `left(p)`: the foundation frees them; pack to the stores like everybody's. The record ends with the last one out. Nothing but `bites` is saved: a world opened again has everybody at home, the packs in the stores.

- [ ] **Step 1: Write the failing tests.** `pair()` gives A and B 80 m apart on open ground with full packs, a serpent `w` beside A.

```gdscript
func test_jonah() -> void:
	# solo first: s._bite(w): hp 15, on == 0, jonah.bites == 0
	s._bite(w); ok(a.on == w.id and a.seat == 100 and a.hp == 100.0 and a.load() == had, "the first bite swallows, unhurt"); ok(b.on == 0, "not the friend far away")
	run(s, 40.0); ok(w.state == "circle" and w.pos.distance_to(at) < 90.0 and a.on == w.id, "it stays near"); run(s, 10.5); ok(a.on == 0 and s.terrain.is_rock(a.pos.x, a.pos.z), "after 50 s on dry land")
	s._bite(w2); ok(a.on == 0 and a.hp < 100.0, "the second bites"); s._bite(w3); ok(a.on == w3.id, "the third swallows")
```

  Also: a harvester swept away: driver swallowed with 100 health. Two beside each other in one bite: seats 100 and 101, `bites == 1`. Friend fallen: bitten. Somebody with bells: `bites` stays, harm as in feature 04. A rolling (`dodge > 0`): nothing, `bites == 0`, and the next one swallows.
  `test_jonah_out`: 79 damage nothing, 1 more free, `coughed` with `vel.length()` 12 ± 0.01; death of the serpent frees before it is gone; `thump` on a horn at 59 m frees, at 61 m not, a horn already sounding not; rider's `cough` frees, anybody else's not; start over open ground, 9 m on neither rock nor building, with a wall ahead it goes sideways; within 4 s the circling body does not hurt them, after 5 s it does. The old serpent does all this too.
  `test_jonah_ends`: B leaves, or B falls: A on the shore in the same second. A leaves: serpent is empty and goes, pack in the stores, back again: at the bed. `Sim.from_save` in the middle: pack in the stores, `bites` kept, nobody attached. `take({bites = "x"})` gives 0.
  `test_jonah_trust`: with `trust` only `gulp [w.id, 12.0]` goes out, nothing else changes; `gulped` within 3 s swallows, after 3.2 s, twice, or from B does not.
- [ ] **Step 2: See them fail, implement, see them pass.** Older tests with two people in one bite, `test_bells_serpent` among them, set `s.parts.jonah.bites = 1` first: the rule before it has changed, what they assert stays.
- [ ] **Step 3: Run** `tests/run.sh`, `tests/defence.sh`, `tests/balance.sh`. Commit `Jonah: swallowed and let out`.

### Task 2: The body, the bed and the call

**Files:** Create `scripts/sim/parts/lazarus.gd` · Modify `scripts/data.gd` (`LAZARUS`), `scripts/sim/sim.gd` (`PARTS`, `kill_player`, `_players`) · Test `tests/unit.gd`

**Interfaces:**
- Consumes `parts.carry.lift(by, who, true)` of feature 02 (seat 1, no kicks, no 8 s), `set_down`, `Sim.let_go`, `Sim.happen`.
- `Data.LAZARUS := {soon = 8.0, wait = 120.0, bed = 8.0, home = 14.0, kneel = 2.0, here = 10.0, reach = 2.2, clear = 12.0, hp = 60.0, hp_here = 25.0, share = 0.5, linen = 60.0, pace = 0.85, slack = 1.5}`
- Part `lazarus`: `var bodies := {}` (peer -> true), `lay(p: Sim.P) -> bool`, `shorten(p: Sim.P)`, `raise(who: Sim.P, by: Sim.P, how: int)`, `place(at: Vector2) -> bool` (within 8 m of a bed or 14 m of `fac.home()`, plus 1.5), `state() -> {bodies = [peers], linen = {peer: seconds left}}`, `keep() -> {}`
- Actions `wake []`, `bear [peer]`, `call [peer]`. Messages to all: `laid [peer, pos: Vector3]`, `risen [peer, how, by peer]`, `how` 0 bed, 1 called forth, 2 where they fell
- Happening `called` (who: the friend, `[name of the raised]`); every rising also tells `rose`

**Rules:**
- `kill_player`: before `_exit` note what they drove or rode. After it: from a seat first let go. The place becomes the ground (`fac.deck` indoors) under them, beside a vehicle: its half width plus 1.5 m to the right. Then `if parts.lazarus.lay(p): p.dead = 120.0` and the pack stays, `else: p.dead = 8.0; p.pack = {}`. The rest of the function as it is.
- `lay`: true when another living player is connected. It sends `laid`. In any case it looks at all other bodies: if nobody living is left, each is shortened.
- `shorten(p)`: carried: let go. `p.pack = {}`, `p.dead = minf(p.dead, maxf(0.05, 8.0 - (120.0 - p.dead)))`, no body any more. So they are up 8 s after the fall at the earliest, or at once. `wake` is `shorten` of oneself. `left(p)` of the last living friend shortens all.
- `_players`, `p.dead` runs out: `if p.on: let_go(p)`, `p.pack = {}`, then as today: bed, 100 health, `spawn`, `risen [peer, 0, 0]`.
- `bear`: the asker is afoot, alive, carries nobody, within 3.7 m; `who` is a body: `lift(p, who, true)`. Opting out of pranks does not matter: this is help.
- `call`: the asker is afoot and alive, carries `who` or stands within 3.7 m of them. `place(who)`: `raise` with 1. Else, only if `who` is not being carried: an enemy or a serpent on the surface within 12 m: toast to the asker `Not while an enemy stands so near` (`bad`), else `raise` with 2. The kneeling, 2 s or 10 s, was counted on the friend's machine.
- `raise`: carried: `let_go(who, one step ahead of the bearer)`. `dead = 0`, health 60 or 25, water at least 50, `parched = 0`. With 2 of each kind `floori(n * 0.5)` stays, nothing of a kind is no entry. `spawn` to them, `risen` to all, `linen[peer] = 60` with 1. Toast: 1: `*%s, come forth.*` (`faith`), 2: `%s raised %s up` (`good`).
- Raiders choose nobody who is fallen and `_bite` hurts nobody who is, today already: a test keeps it so. Saving and leaving put every pack into the stores, today already.

- [ ] **Step 1: Write the failing tests.**

```gdscript
func test_lazarus() -> void:
	# A and B 3 m apart on open ground 200 m from home, B with {plate = 7, gear = 1}
	s.kill_player(b); ok(b.dead == 120.0 and b.pack.plate == 7 and s.parts.lazarus.bodies.has(2), "the body stays, the pack on it")
	s.request(1, "bear", [2]); ok(b.on == -1 and b.seat == 1, "carried"); s.request(2, "kick", []); run(s, 20.0); ok(b.on == -1, "for as long as it takes")
	a.pos = beside_bed; run(s, 0.2); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == 60.0 and b.pack == {plate = 7, gear = 1} and b.on == 0, "come forth")
	ok(b.p2().distance_to(a.p2()) < 1.5 and s.parts.lazarus.state().linen[2] > 59.0, "beside the friend, in linen")
```

  Also: set down 7 m from a bed and called: 60 health. 9.4 m from a bed with nothing else near is a place, 9.6 m is not; 15.4 and 15.6 m from the cottage. Where they fell: 25 health, `{plate = 3}`; with a raider at 11.9 m: refused, at 12.1 m: raised. `may_prank` off on both sides: all the same. A raider beside a body and a building goes for the building; `_bite` on a body changes nothing. A driver whose harvester is cast down with 60 health lies beside its place, on the ground. Fallen in the air on a wheel of eyes: on the ground.
  `test_lazarus_ends`: `wake` after 3 s: up at 8.0 s ± 0.1, bed, pack `{}`; after 30 s: at once; nothing done: 120 s ± 0.1. Alone: `dead == 8.0`, pack gone, no `laid`. B falls, then A: B up 8 s after its own fall or at once, A after 8 s, no bodies. A leaves instead: the same for B. A leaves while carrying. B leaves while lying: no entry left, pack in the stores once.
  `test_lazarus_pack`: the sum of an item in stores and packs stays the same through falling, saving and opening, being called; `to_save` while B lies and A sits in a belly holds both packs once.
- [ ] **Step 2: See them fail, implement, see them pass.** `tests/run.sh`, `tests/raid.sh`, `tests/net.sh`. Commit `Lazarus: the body, the bed, the call`.

### Task 3: The belly, and the serpent from outside

**Files:** Create `scripts/client/features/jonah.gd` · Modify `native/src/worm.rs`, `scripts/client/world.gd` (`FEATURES`, `var titles := {}`), `scripts/client/ents.gd` (`seat_at`, `_up_worm`), `scripts/client/player.gd` (`seeing`, `_camera`), `scripts/client/sky_view.gd` (line of `ambient_light_energy`), `scripts/client/hud.gd` (`_marks`), `scripts/client/sfx.gd` (`scene`), `scripts/client/pad.gd` (`KEYS`, `find`), `tools/blender/eden.py` (`belly`), `tools/audio/synth.py` (`jonah()`), `scripts/client/director.gd` · Test `tests/unit.gd`

**Interfaces:**
- `NativeWorms.bulge(id: i64, k: f32, ring: f32)`: for the next frames; ring `i` becomes `1 + 0.45 * k * bell((i - ring) / 2.2)` times as wide and rises by 0.4 of what it gained, so it still lies on the ground. Lengths and gaps stay. `writhe(id: i64)`: sets `throw = 1`, falling with `exp(-2.2 t)`; each ring goes sideways by `sin(9 t - 0.8 i) * 1.1 * big * throw * bell((i - 11) / 6)` before directions are worked out. `belly(id: i64) -> Transform3D`: middle and heading of ring 11
- `World.titles`: id -> `[text, metres above]`, read in `HUD._marks` instead of the name and the 2.3 m
- `Player.within := false`: true: own eyes whatever the options say, and no lifting of the camera to the ground. `SkyView.dim := 1.0`: factor on the ambient light. `Sfx.inner := 0.0`: wind and storm by `1 - 0.9 * inner`, loop `belly` with `0.7 * inner`
- `Pad.KEYS.kneel = "C"`, `Pad.find("kneel")` is `["rb", "l3"]` (hold both, as `Player.held` has it)
- `seat_at(on, seat)` for seats from 100: `feature("jonah").room(on) * place`, eight places in a ring of 1.35 m, looking inward, pose `SIT`

**Decided:**
- **The room** hangs 14 m under the ground below ring 11 and follows it, so places stay right for sound and marks and nobody outside sees it. It turns with the serpent's heading (3 a second), sways ±4 degrees with `sin(t * 1.1)` and tilts 9 degrees more for 0.5 s at a `writhe`. One lantern: `OmniLight3D`, `Color(1.0, 0.74, 0.46)`, range 6, 1.3, breathing by a tenth. `dim = 0.10` inside.
- **Model `belly`** (`python tools/blender/eden.py belly`, then import twice): a closed egg, 5.4 m long, 4.6 m wide, 3.4 m high, seen from inside. Walls `wormin` in deep violet `7a4f9a` with rose folds `e58fb0` (two new rows in `Mats.SLOTS`: `gut` and `gutrose`, both `hide`, with a faint glow of 0.12 like `lilac`). Eleven pairs of ribs in `tooth`, softened to rose at the root, meet overhead; the floor is a soft hollow with a shallow pool in `water`. Ahead a ring of four folds, shut: the throat. A lantern (`lantern` of `eden.py`) hangs from the fifth rib as part `lamp`. No mouth, no teeth, nothing that drips on the picture. At most 60 000 triangles.
- **Being swallowed:** on `gulp` wait `ents.beat.lag` as `blows` do. Rolled away (`dodge_t > 0`), or, with a reach, further than reach + 1: nothing. Else at once: sound `gulp`, the picture shuts to `UI.BONE.darkened(0.6)` (a lid like `Cockpit._lid`; `UI.INK` is the paper's white) in 0.18 s and opens in 0.5 s inside; `gulped [id]`. Without `on == id` in the snapshots within 1.5 s everything goes back. `big("SWALLOWED", "The waters compassed me about, even to the soul.", UI.STAMP)`.
- **Inside:** looking round is free. `busy()`; `press()`: fist forward (`gesture(Figures.PLACE)`), sound `slap`, tilt and `writhe` at once, at most every 0.5 s. No sword, no building, no leaving with E: the foundation's exception for a belly, narrowed to seats from 100. `_hint`: `{hit} strike the wall`.
- **`coughed` for me:** picture shuts and opens, `player.fling(vel, start)`; sound `cough`. For all: burst `splash` twice at the start, `drip` from them every 0.25 s for 12 s. Slime for 20 s through `feature("coat").over[id]`: `Look.texels(worn)` with all four colours 0.45 toward `Color("b58ad8")`; taken away only if it is still this one.
- **Outside:** a serpent with somebody on a seat from 100: `bulge` grows in 1.2 s at ring 11, on `coughed` the swelling runs to ring 0 in 0.5 s and is gone. `writhe`: also dust (`land`) and `rumble` at the middle, shake 0.15 within 30 m. `titles[id] = ["NAME, swallowed", 20.0]` for each of them in `UI.SPICE`.
- **The rider** of a full serpent: `_hint` `{kneel} make it cough`, while kneel is held the target `{text = "Make it cough", bar = k}` for 2 s, `cough [id]`. Set in `step`, because `_aim` ends early for riders.
- **Sounds** (`python tools/audio/synth.py jonah`): `gulp` 1.3 s, a wet fall from 180 to 50 Hz and a lid closing. `belly` 12 s loop: a heart at 40 beats of 48 Hz, slow breath, single drops with much room. `slap` 0.4 s, a palm on wet leather. `cough` 1.5 s, one breath from 150 to 1800 Hz that bursts, then a splash.

- [ ] **Step 1: Write the failing test** `test_worm_full`: serpent 1 in `circle` for 3 s, then `bulge(1, 1, 11)`: ring 11 is 1.45 ± 0.03 times as wide as before, rings 0 and 23 within 2 %, distances between rings within 3 %. `writhe(1)`: ring 11 moves at least 0.5 m sideways within 0.5 s and less than 0.05 m a second later than 3 s; no number is NaN; an unknown id does nothing. `Pad.say("{kneel}")` is `C`, and two buttons with a controller.
- [ ] **Step 2: See it fail, implement, `tools/build_native.sh`, see it pass.** The feature's `warm` shows the room, the lamp and both kinds of slime once.
- [ ] **Step 3: Shots** in `director.gd`, `belly` (own eyes with a friend across, a look at the throat, one blow later) and `bulge` (from 40 m: a full and an empty serpent circling side by side, the cough in flight, somebody slimed on the grass). Look: the ribs read as a round room, it is dark but every face can be seen, the swelling is seen from 60 m and does not look like a fault, no black.
- [ ] **Step 4: Run** `tools/check.sh`, `tests/run.sh`, `tests/frames.sh` (no hitch at the first swallow), `tests/leviathan.sh`. Commit `Jonah: the belly and the bulge`.

### Task 4: The body in your hands, and the linen

**Files:** Create `scripts/client/features/lazarus.gd` · Modify `scripts/client/world.gd` (`FEATURES`: `lazarus` stands before `carry`), `scripts/client/features/carry.gd`, `scripts/client/player.gd` (`_aim`, `_use`, `_camera`), `scripts/client/ents.gd` (`_up_person`), `tools/blender/people.py` (`worker`), `assets/models/worker.glb` (made), `tools/audio/synth.py` (`jonah()`: `rise`), `scripts/client/director.gd` · Test `tests/unit.gd` (`test_tags`, `test_linen`)

**Interfaces:**
- Consumes from 02: `pace`, `bound`, `manner`, `over`, target key `bar`; what `use("lift")` does there becomes `take_up(id: int, act: String, pace: float)`, called by it with `"lift", 0.7` and here with `"bear", 0.85`. From 03: `coat.over`, `coat.worn`, `Look.texels`, the folding by tags.
- `static func linen(look: PackedByteArray) -> PackedFloat32Array`

**Decided:**
- **You are the body** (`laid` with my peer): `player.pos` = the place. `_camera`: 7 m away, looking down at least 0.9 rad, round the body, turning with the mouse, also while carried. `_aim` when fallen: `target = {use = "wake", by = "lazarus", text = "Wake in your bed"}` while the body lies, else as today. `_use` when fallen: only that. After E the number under `DUST THOU ART` falls to what is left of the 8 s at once, `wake []` goes out, the prompt is gone. The number is today's, now from 120.
- **Others:** fallen and carried is drawn with `CARRIED`, fallen on the ground with `DEAD`. `titles[id] = ["NAME, fallen", 1.2]` in `UI.BAD`.
- **Aim:** a body within 2.2 m, measured as feature 02 measures friends: `{use = "bear", by = "lazarus", id, text = "Carry NAME"}`.
- **Kneeling** (`held("kneel")`, on the ground, nobody else's hands on them): carrying a body, or a body within 2.2 m. In a place: 2 s, text `Call NAME forth`; else beside one that lies: 10 s, text `Raise NAME up`; both with `bar`. Carrying outside a place: nothing. An enemy seen within 12 m: `An enemy is too near`, the bar starts over. `manner = KNEEL` meanwhile, also with a body on the shoulder. Letting go starts over. At the end `call [peer]`. If `risen` is not there after 1.5 s the bar may be filled again.
- `_hint` beside a body: `{use} carry     {kneel} raise here, half the pack is lost`; carrying, in a place: `{kneel} call forth`; carrying elsewhere: `Kneel at a bed or at home     {use} set down`.
- **`risen`:** burst `soul` and sound `rise` at the place. The raised one kneels 0.8 s and stands (`manner`). For me: the view goes back in 0.6 s.
- **Linen:** `linen(look)` = `Look.texels(look)` with hair cut 7 (bald), beard 4, robe `Color("efe2c8")` and trim `Color("d8c6a2")`, both linear. Beard 4 is tag 12 of feature 03's shader and `Look.sane` never lets anybody choose it. It lies in `coat.over` for the seconds of `state().linen`, slime gives way to it.
- **Tag 12 in `people.py`:** strips of `wool`, which is drawn a step darker than the robe: seven tilted bands round the head that leave eyes, nose and mouth free, `wraps` round both forearms and shins, two crossing the chest, three loose ends of 18 cm at a wrist, the hip and the nape that hang. At most 9000 triangles, joints as the skin below them. `python tools/blender/people.py worker`.
- **`rise`** 2.8 s: a stone moved aside (low grind, 0.5 s), one breath in, then D4, A4, D5 from `voice` softly one after the other, `verb` 2.2 s.

- [ ] **Step 1: Write the failing tests.** `test_tags` of feature 03 now finds `{1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 32}`. `test_linen`: 16 numbers, `[3] == 7`, `[7] == 4`, skin and build as worn; `Look.sane` of ten bytes 255 never gives beard 4.
- [ ] **Step 2: See them fail, implement, see them pass.** Shot `linen` in `director.gd`: a body on the grass, the bearer from the side, kneeling beside a bed with the bar, the raised one from front and back, the own view from above with the prompt.
- [ ] **Step 3: Look** at all five and at `coats` of feature 03: nobody else wears a strip, the strips read at 10 m, no skin comes through, the face is free, the body lies on the ground and not in it. `SHOT coats gpu` at most 3 % more.
- [ ] **Step 4: Run** `tools/check.sh`, `tests/run.sh`, `tests/opening.sh`, `tests/pad.sh`, `tests/frames.sh`. Commit `Lazarus: the body, the call and the linen`.

### Task 5: Two friends, a serpent and a grave

**Files:** Create `tests/crew/jonah.gd`, `tests/crew/lazarus.gd` · Modify `tests/net.sh` and `tests/client_bot.gd` (`net`), `docs/GAME_DESIGN.md`, `docs/NETWORKING.md`, `docs/ARCHITECTURE.md`, `README.md`

- [ ] **Step 1: Scene `jonah`.** The host sets a serpent into `emerge` under the guest, 60 m away. The guest is in the belly within 0.3 s of the strike on its own machine, `sim` has seat 100 within 1 s, both see the bulge. The guest clicks: the host's `writhe` within 0.5 s. The host cuts the serpent until `coughed`: the guest flies, lands on open ground, on its own feet, health 100, the same pack, never moved more than 1.5 m between two frames apart from the two moments the picture is shut. Again with `bites = 0` and the guest rolling at the strike: nothing. Again, and the host rides and holds C for 2 s: free.
- [ ] **Step 2: Scene `lazarus`.** The guest falls 30 m from a bed: prompt there, 7 m above itself. The host presses E: carrying within 0.1 s on its own screen, at most 0.85 of walking speed, walks to the bed, holds C: after 2 s the guest stands with 60 health and its pack on both machines and wears linen on both. It falls again: raised where it lies after 10 s. It falls again and presses E after 1 s: at the bed 8 s after the fall, pack empty.
- [ ] **Step 3: `tests/net.sh`:** at second 12 Bot3 and Bot4 send `took [200.0, own place, false, ""]` and fall; Bot5 bears Bot3 for 4 s, Bot4 wakes. The report gains `lying`: how many it sees as fallen at the end. It must be the same for all, and nobody is attached to anybody who is gone.
- [ ] **Step 4: Run** `tests/crew.sh jonah`, `tests/crew.sh lazarus` three times each, `tests/crew.sh carry`, `tests/net.sh`, `tests/feel.sh`, `tests/raid.sh`, `tests/play.sh`, `tests/defence.sh`, `tests/saves.sh`.
- [ ] **Step 5: Words.** GAME_DESIGN, "Bring friends": "A serpent swallows before it bites: wound it, sound a horn, or ride it and kneel. Whoever falls can be carried home and called forth with the whole pack, or raised where they lie with half. Alone all is as before." README, keys: E "carry somebody fallen", hold C "raise them", E "wake in your bed". NETWORKING: the actions and messages of Tasks 1 and 2, and that the bitten one's machine decides whether it is swallowed. ARCHITECTURE: `Sim.afoot`, `World.titles`, belly seats from 100. Commit `Jonah and Lazarus: scenes for two`.

## Departures from the spec

- **Who leaves while swallowed or fallen** finds the pack in the stores, not on them: that is what leaving does to every pack today, and a pack kept for a name that never returns would be lost.
- **A horn frees when it is blown**, not while it still sounds: the horn that called the serpent would otherwise free everybody in the same second.
- **Bells win over the belly:** somebody whom feature 04's bells already spare is not swallowed.
- **When nobody living is left outside or inside but the swallowed one**, they are on land at once and do not wait out the 50 s.
- **When all who live are swallowed**, in one serpent or several, each is a friend of the other and yet nobody can help. They are let out after `Data.LAZARUS.soon`, the 8 s of a lone player who fell, counted from the moment the last one outside was gone; whoever has less left keeps less. A pair side by side is normally swallowed together, and would have sat there for 50 s. Somebody who comes in the meantime gives the time back, somebody who lies outside does not count.
- **"Wake in your bed" is offered after 1 s** (`Data.LAZARUS.offer`), not at any time: the key is pressed a lot in a fight, and the pack would be gone.
- **A body lying within 8 m of a bed** can be called forth without being on a shoulder at that moment: whoever set it down first did the same work.
- **On the shore** they come out at the edge of the rock that is nearest to the serpent, up to 200 m away. The serpent does not swim there first.
