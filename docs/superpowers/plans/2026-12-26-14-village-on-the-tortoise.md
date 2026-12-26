# The Village on the Tortoise Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Friends ride along on everything that moves, and the Behemoth carries a deck where people walk, build and sleep.
**Architecture:** The part `village` seats riders with `Sim.hold` and keeps the deck. `Deck` is a second small `Factory` on a flat floor plus the shape of shell, rail and stair as pure functions, and both sides use it. Whoever walks on the deck is simulated by their own machine in the frame of the hull, and only those shell coordinates go over the line, in the columns that carried the world place.
**Tech Stack:** Godot 4.8 GDScript, one Rust function in `native/src/worm.rs`, bpy models.
**Spec:** docs/superpowers/specs/2026-12-26-14-village-on-the-tortoise-design.md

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
1. A place in shell coordinates read as a world place, or the other way round, in the moment of getting on or off: somebody flashes to the middle of the map (Task 3 `test_deck_wire`, Task 5).
2. The hull turns, tilts, digs or is lifted under somebody who stands, jumps or builds: they tremble, sink in or slide off (Tasks 3 and 5).
3. The Behemoth is lost, or the world saved and opened, with pieces, goods and people on it (Task 2).
4. Raiders, serpents, thirst and storms still count a rider or deck dweller as somebody on foot at the hull's place (Task 1).
5. The driver goes while others ride: vehicles keep them, a serpent does not (Task 1).

## The frame, for all tasks
The hull frame is the transform of the Behemoth's node (`EntView.view[id].node`): origin on the ground under its middle, −Z ahead, +X right, metres. It holds the tilt of `ride.sit` and the flight under a cherub, so nothing special is needed for either. The host has no node: it uses `Deck.world(e, q) = (e.pos, terrain height there) + q turned by e.yaw`, good enough for who is near.
| Thing | In the hull frame |
|---|---|
| Top of the shell (garden) | ellipse, half axes 9.58 (x) and 15.82 (z), middle z = 2.6 |
| Deck | 7 by 10 tiles, x −7 to 7, z −6.6 to 13.4, height `Y = 17.75`. Tile (0, 0) has its corner at `AT = (-7, 0, -6.6)` |
| Balustrade | on the ellipse, 1.0 high (a jump clears 1.21), open where the stair arrives |
| Stair | x 1.4 to 3.8, beside the tail; (z, height): (38.2, 0.3) (28.6, 12.0) (26.4, 14.3) (24.2, 15.9) (21.8, 17.0) (19.2, 17.9) (17.0, 18.05) (16.4, 17.75) |
| Shell | ellipsoid, height `5.4 + 14.2 * sqrt(1 - (x/17.2)² - ((z-2.6)/28.4)²) + 0.84` |
| Posts (x, z, radius) | temple (0, −9.7, 2.6) ; trees (±8.3, −2.5) (±8.3, 7.6) (±4.6, −9.6) each 0.3, aft rings (±4.5, 13.9) 0.6, front rings (±8.2, 2.6) 0.6 |

---

### Task 1: Ride along

**Files:** Create `scripts/sim/parts/village.gd`, `scripts/client/features/village.gd` · Modify `scripts/data.gd` (`VILLAGE`), `scripts/sim/sim.gd` (`PARTS`, `afoot`, `steer_worm`), `native/src/worm.rs` (`back`), `scripts/client/ents.gd` (`SEATS`, `seat_at`, `wheel`, `cut`), `scripts/client/player.gd` (`hands`, `_ride`), `scripts/client/world.gd` (`FEATURES`), `tools/blender/eden.py` (`thopter`, `leviathan`) · Test `tests/unit.gd`

**Interfaces:** Consumes `Sim.hold / let_go / held_by / holder_gone / may_prank`, message `held`, `EntView.seat_at`, `Player.fling(vel: Vector3)` (feature 02), the foundation's leaving with E.
- `Data.VILLAGE := {seats = {harvester = 3, thopter = 2, airlifter = 3, worm = 4, leviathan = 6}, near = 5.0, flank = 14.0, slow = 12.0, held_back = 9.0, whip = 0.8, whip_t = 2.0, below = 8.0, pieces = 60, loss = 0.5, unload = 20, mend = 10.0}`. The key is `sub` for giants, else `kind`
- `Sim.afoot(p: P) -> bool`: `p.vehicle == 0 and p.worm == 0 and p.on <= 0`. It replaces that question in `_enemy` (choice of target), `_enemy_strike`, `_bite`, the circle's harm and `_thirst`
- Actions: `along [ent id, seat]`, `along_shake []`. Message `flung [vel: Vector3]` to the one shaken off
- `EntView.SEATS` (origin where the feet are, facing −Z) and the pose each holds:

| Key | Origins | Pose |
|---|---|---|
| `harvester` | (0, 5.20, −0.3) (−1.0, 5.25, 1.6) (1.0, 5.25, 1.6) | standing |
| `thopter` | (−0.75, 0.50, −1.2) (0.75, 0.50, −1.2) | `SIT` |
| `airlifter` | (0, 3.75, 6.0) (0, 3.55, 8.4) (0, 3.35, 10.8) | `KNEEL` |
| `leviathan` | (∓1.3, 14.95, 1.5) (∓1.3, 14.95, 5.0) (∓1.3, 14.95, 8.5) | standing |
| `worm` | from the body: rings 3, 4, 5, 6, behind the rider on ring 2 | `RIDE` |

- `NativeWorms.back(id: i64, ring: i64) -> Transform3D`: top of that ring, as `seat` does for `RIDER`, axes from the ring's own direction and up, not scaled. `seat_at` uses it for `worm`
- `Sim.steer_worm(ter, pos, yaw, want, dt, speed := Data.WORM_RIDE)`

**Rules**
- `along`: on foot, alive, within `gap < 5` of the hull (20 with `trust`), and `e.driver != 0`; a serpent only in state `ride` with a rider, within 14 m of ring 3 (60 with `trust`). The wished seat if free, else the first free one, else toast "No room left" and `held [0, 0, pos]`. No gear is asked for
- Each tick: whoever sits on a serpent with `driver == 0` is let go at their place. On vehicles riders stay when the driver goes
- `along_shake`: only from the rider of a serpent. The last seat taken, `who`: if `may_prank(rider, who)`: `let_go`, `flung` with 14 m/s to the outer side and 7 up plus the serpent's 21 ahead, toast to all "%s shook %s off the serpent.". Not allowed: nothing happens and the next one is not asked either. Then 3 s rest

- [ ] **Step 1: Write the failing tests.**

```gdscript
func test_along() -> void:
	var s := sim(); s.raid_t = 1e9; for i in 6: s.join(i + 1, "P%d" % (i + 1))
	var e := s.spawn("harvester", Vector2(60, 60)); for p in s.players.values(): p.pos = s.terrain.at(Vector2(63, 60))
	s.request(2, "along", [e.id, 0]); ok(s.players[2].on == 0, "nobody at the wheel, no ride"); s.request(1, "enter", [e.id])
	for i in [2, 3, 4, 5]: s.request(i, "along", [e.id, 0])
	ok(s.held_by(e.id).map(func(p): return p.seat) == [0, 1, 2] and s.players[5].on == 0, "three on the roof, the fourth walks")
	e.pos += Vector2(200, 0); run(s, 0.2); ok(s.players[3].p2().distance_to(e.pos) < 3.0, "carried along"); s.request(1, "exit", [e.pos, 0.0, 0.0]); run(s, 0.2); ok(s.players[2].on == e.id, "they stay when the driver goes")
	s.ents.erase(e.id); s.holder_gone(e.id); run(s, 0.2); ok(s.held_by(e.id).is_empty() and s.players[2].p2().distance_to(e.pos) < 6.0, "set down where it was")
```
  Also: every key of `Data.VILLAGE.seats` has as many places in `EntView.SEATS` (serpent: four rings); `along` when driving, carried, fallen, 40 m away: nothing; a raider beside a harvester with a rider never strikes the rider, and `water` of a rider stays; a serpent with rider and four: the fifth finds no room, `dismount` frees all in one tick; `along_shake` frees seat 3, not seat 0, nobody with `fair = false` on seat 3, and again only after 3 s; `steer_worm` with speed 9 moves 0.9 m in a tick. Rust test in `worm.rs`: rings 3 to 6 are in a line behind ring 2, 5 to 6.5 m apart.
- [ ] **Step 2: Run** `tests/run.sh test_along`: `along` is unknown. **Step 3: Implement** part, `back` (`tools/build_native.sh`), `afoot`.
- [ ] **Step 4: Client.** `aim`: vehicle with somebody else at the wheel, `gap < 5`, `w.ents.high(e) < 3`, a free seat among `people` (`on`, `seat`); the ridden serpent within 14 m of ring 3 and slower than 12 m/s by its track: `{by = "village", use = "along", id, text = "Ride along"}`. `use`: `player.held(id, seat, pos)` at once with the first free seat, then `along`
  - `Player.hands()` is true with `on > 0` in any seat (sword, dye, speech and jawbone work); `set_build` and digging are refused in a seat below 255. The own `pos` is `seat_at(on, seat).origin` each frame, `body_yaw` the vehicle's until an act turns it, then the look's. `_up_person` sets the poses of the table when `anim` has no act
  - Getting off: `step` sees `player.on` go from an entity to 0 and sets `player.vel = v + (0, 2, 0)`, `grounded = false`; `v = (T * q - T_before * q) / dt` for the seat's place `q` in the vehicle's frame, limited to 60 m/s
  - A rider is drawn after what carries them: `EntView.update` leaves out people whose `on` is `steered()`, `wheel()` draws them at its end. Otherwise they tremble for the driver
  - `EntView.cut` leaves out enemies more than 8 m below the player
  - In `_ride`: S or the stick back holds the serpent back: its speed goes to 9 m/s within 1.5 s and back to 21. Hint while riding: `{use} leap off     S hold it back`. Turning more than 0.8 rad/s for 2 s with somebody behind sends `along_shake`. `on("flung", v)`: `player.held(0, 0, pos)`, `player.fling(v)`
- [ ] **Step 5: Places to sit.** `eden.py thopter`: in `body` a bench under the eye, `gild` board 3.0 by 0.5 by 0.08 with its top at z = 1.0, y = 1.2, hung on two gold cords from the eye at x ±0.9, a cushion in `sail`. `eden.py leviathan`: a gallery along the back: marble floor 4.4 wide, z = 14.95, y = −0.2 to −10.2, on six short columns, gold rail 1.0 high all round, open behind. Build: `python tools/blender/eden.py thopter leviathan`, icons `python tools/blender/icons.py thopter leviathan`
- [ ] **Step 6: Run** `tools/check.sh`, `tests/run.sh`, `tests/crew.sh seat`, `tests/leviathan.sh`, `tests/feel.sh`: pass. **Commit** "Ride along on everything that moves".

### Task 2: The deck, its rules and its save

**Files:** Create `scripts/sim/deck.gd` · Modify `scripts/sim/parts/village.gd`, `scripts/sim/factory.gd` (`extra`), `scripts/data.gd` (`DECK_MAY`) · Test `tests/unit.gd`

**Interfaces**
- `class_name Deck extends RefCounted`; constants `Y, AT, TILES = Vector2i(7, 10), STAIR, STAIR_X, RAIL = 1.0, POSTS, TOP_AXES, SHELL_AXES` from the table above
  - static: `floor_y(q: Vector3) -> float` (stair if `q` is in its strip and `q.y + 0.55` reaches it, inside the ellipse `Y`, else the shell, beyond the shell `-INF`), `slides(q) -> Vector3` (outside the balustrade on the shell: 9 m/s outward, else zero), `rail(a, b) -> bool` (the step crosses the ellipse below `Y + RAIL`, and not in the stair's strip at z > 0), `world(at: Vector2, y: float, yaw: float, q: Vector3) -> Vector3`
  - `Deck.new(host)`, `host` is `Sim` or `World`. `fac`: a `Factory` made with a small object `{terrain = Flat, spice = host.spice, claims = []}`; inner class `Flat` answers `height` with `Y - 0.2`, `is_rock` true, `ore_at` "". 70 floors with ids 1 to 70 are put in at the start, so `level_for` gives `Y`, and rooms, `indoors`, walls and roofs work by the rules that exist. They are never drawn, sent, saved, counted or removed
  - `why(type, tile, rot) -> String`: not in `Data.DECK_MAY` "This cannot stand on its back"; off the 7 by 10 "Off the deck"; 60 pieces "It bears no more than 60 pieces"; else `fac.can_place`
  - `put(type, tile, rot, id := 0) -> Factory.B`, `take(id) -> Array` of `B` (with roofs that lose their hold), `rows() -> Array` of `[id, type, tile, rot, chest]`, `load(rows)`, `pieces() -> int`, `surface(q, step := 0.55) -> Array` as `Player.surface` but on the deck, `wall(a, b)`
- `Data.DECK_MAY := ["panel", "window", "door", "roof", "bed", "rack", "crate", "lampstand", "turret", "repair", "wall", "mast"]`. A name that is not in `Data.BUILDINGS` (the lampstand comes with feature 12) is simply never offered
- `Factory.extra := {store = 0.0, mast = false}`: `cap()` adds `store` before its `maxf`, `trading()` is also true with `mast`. The part sets it on the host, the feature on the client's `w.fac` from `state()`
- `P.deck: Vector3`: where somebody with seat 255 is, in the hull frame
- Actions: `deck_on [ent id, q]`, `deck_off [pos: Vector3]`, `deck_build [type, tile, rot]`, `deck_line [type, [[tile, rot], ...]]`, `deck_remove [id]`, `deck_bed [id]`, `deck_load [id]`
- Messages to all: `dadd [id, type, tile, rot, peer, seq]`, `ddel [id, ...]`, `dshot [id, to: Vector3]`, `deck [rows]` (whole). To one: `aboard [ent id, q]`. `state()`: `{store, mast}`. `hello(p)`: `{rows, chests, aboard}`

**Rules**
- `deck_on`: alive, on foot, a Behemoth, `Deck.world(q)` within 12 m (25 with `trust`): `s.hold(p, id, 255)`, `p.deck = q`. `deck_off`: `s.let_go(p, pos)` with `pos` within 40 m of the hull
- Building needs seat 255 on it. Price, technology and words as in `_build` (`Data.build_cost(type, {})`, `has_tech`); taking down gives the full price and what the chest holds
- Eye, each second: nearest enemy within 26 m on the ground of `Deck.world` of its tile, harm as in `_towers` with full power, `dshot`. Balm, each second: one damaged building within 24 m by 12, harvesters by 10 as in `_towers`; the Behemoth itself gets 10 a second however many stand on it. The lampstand always burns. Nothing on the deck can be hurt
- On the plateau means `lift <= 0`, `terrain.is_rock` at the middle and within `Data.PLATEAU_R`. Then `extra.store = Data.BUILDINGS.rack.store * shelves` and each chest gives up to 20 pieces a second to the stores as far as they have room; elsewhere `extra.store = 0`. When it changes: `s._count_buildings()`. What the stores hold above the limit stays theirs, as always. A trade mast counts anywhere
- `deck_load`: the pack goes into the chest, 400 in all
- `deck_bed` and laying a bed: `s.beds[p.name] = -id`. `heard("rose", name)` with a negative bed that still stands: `s.hold`, `p.deck` one metre beside the bed at `Y`, `aboard`. Somebody who joins gets the same through `hello`. Bed or Behemoth gone: home, as for a bed that burned. Taking a bed down removes the entry
- `giant_lost ["behemoth"]`: half of all prices, each item rounded down after adding up, and all of what chests hold go to the stores with `s.refund`, the deck is empty, `deck []`, toast "The village fell. Half its price is in the stores". A bite that leaves it alive changes nothing
- `keep()`: `{next, rows}`, `take` checks each row (type in `DECK_MAY`, tile on the deck, `why == ""` in the order floors, walls, roofs, rest). A save with pieces and without a Behemoth: at the first `second()` as if it had just been lost

- [ ] **Step 1: Write the failing tests.** `test_deck_shape`: `floor_y` is 17.75 at (0, 0, 0) and (6.9, 0, 13.3); every corner of the deck is within the ellipse; the stair is unbroken: from (2.6, 0.3, 38.2) in steps of 0.25 m towards z = 14 the floor never rises more than 0.55 and ends at 17.75; outside the ellipse it is nowhere more than 0.25 m under the shell; `rail` stops (9.0, 17.75, 2) to (9.7, 17.75, 2), not with y = 18.8, not at (2.6, 18, 17.5); `slides` is zero on deck and stair and points outward at (14, 14, 2).

```gdscript
func test_deck() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = 5200; e.hp = 5200; e.yaw = 0.7; var v = s.parts.village; var p: Sim.P = s.players[1]
	p.pos = Deck.world(e.pos, s.terrain.height(60, 60), e.yaw, Vector3(2.6, 0.3, 38.0)); s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); ok(p.on == e.id and p.seat == 255, "up the stair")
	var had := s.storage.duplicate(); s.request(1, "deck_build", ["belt1", Vector2i(3, 3), 0]); s.request(1, "deck_build", ["wall", Vector2i(7, 3), 0]); ok(v.deck.pieces() == 0 and s.storage == had, "no streams, nothing beyond the edge")
	for x in 7: for y in 9: s.request(1, "deck_build", ["wall", Vector2i(x, y), 0])
	ok(v.deck.pieces() == 60 and had.plate - s.storage.plate == 480, "60 pieces, paid for"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == v.deck.rows(), "saved")
	e.hp = 1000.0; s._bite(s.spawn("worm", e.pos, "old")) ; ok(s.giant("behemoth") == null and s.storage.plate == had.plate - 240 and p.on == 0, "lost: half of it in the stores, people on their feet")
```
  `test_deck_room`: walls, door and roofs over 2 by 2 tiles, a bed inside is accepted, outside refused with "Needs a finished room"; `deck.wall` stops a step through the wall and not one through the doorway; taking the wall down that holds the roofs gives back their price too. `test_deck_bed`: fall and rise, `aboard` names the Behemoth and a place within 2 m of the bed; after its loss they wake at home. `test_deck_goods`: two shelves on the plateau raise the capacity by 600 times the crew's factor, at (0, 400) by none; a chest with 100 plates is empty after 5 s on the plateau and keeps them outside; a mast on the deck lets the market sell. `test_deck_watch`: an eye kills a raider 20 m from its tile with `fac.sat == 0`, one 40 m away lives; three balms mend the Behemoth 100 in 10 s, not 300. A bite with `hp` left: `rows()` unchanged. Lift: `e.lift = 0.5` for 5 s, people stay `on`.
- [ ] **Step 2: Run** them: `Deck` is unknown. **Step 3: Implement. Step 4: Run** `tests/run.sh`, `tests/saves.sh`, `tests/defence.sh`: pass, `tests/balance.sh` numbers unchanged. **Step 5: Commit** "The deck: rules, village, save".

### Task 3: The model, walking on it, the line

**Files:** Modify `tools/blender/eden.py` (`behemoth`), `scripts/client/lifter.gd` (`HOLD.behemoth`), `scripts/client/features/village.gd`, `scripts/client/player.gd`, `scripts/client/ents.gd`, `scripts/net.gd`, `scripts/sim/sim.gd` (`player_snapshot`, `seat_pos`) · Test `tests/unit.gd`

- [ ] **Step 1: The model** (Blender y = −z of the frame above). The garden cap flat at 17.6 inside the deck; the deck a floor of 7 by 10 marble tiles with thin `gild` joints and a `lilac` border, top at 17.75; temple at y = 9.7 and 0.78 of its size; the six trees at the posts of the table, 3.0 m high with crowns no wider than 1.6; the 46 flowers only outside the deck; front crane rings at x ±8.2, aft ones stay; the balustrade open from x 1.4 to 3.8 behind; the stair along the polyline: `marble` steps every 0.3 m of height, 2.4 wide, two `gild` strings, posts with garlands (`_swag`) every fifth step, its foot free of the ground. `HOLD.behemoth` front lug `Vector3(6.56, 14.6, 2.1)`. Build `python tools/blender/eden.py behemoth`, `python tools/blender/icons.py behemoth`; look: `tools/look.sh OUT.png behemoth:200:-15`, `tools/shot.sh OUT 960x540 behemoth_back behemoth_up` and `lift_carry` with `EXTRA="--giant behemoth"`: cables end in the rings, no tree stands on the deck, the stair does not touch the tail
- [ ] **Step 2: The line, test first.** `test_deck_wire`: a row with `on = 70000`, `seat = 255`, `pos = (-6.25, 17.75, 13.1)` survives `Wire`; `Net`'s state for somebody on the deck: element 12 (`frame`) equal to `p.on` sets `p.deck`, `frame` 0 or another id changes neither `p.deck` nor `p.pos`; for somebody on foot a state with `frame != 0` does not move them
  - `send_state` gets a 13th element `frame`: `on` if `seat == 255`, else 0. With `frame` set, element 0 is the place in the hull frame, and elements 1 (yaw) and 11 (look) are relative to the hull's yaw. `_apply_state` takes a place only if `frame` fits what the host knows, then `p.deck = s[0]`, `p.pos = Sim.seat_pos(p)`, `p.yaw = s[1] + e.yaw`. `player_snapshot` sends `p.deck` in the `pos` column and yaw and look less `e.yaw` for seat 255. No byte more per person and tick than on foot, and turning hulls cost nothing
  - `EntView.crowd`: when `on` or `seat` of a person changes to or from 255, `track.seat(beat, last shown place turned into the new frame, yaw likewise)` before the push. `_up_person` with seat 255: `at = node.transform * track.pos`, yaw plus the hull's yaw. The figure stands upright however the shell tilts
- [ ] **Step 3: Walking.** Cut `Player._physics` at `# choose the pose` into `_pose(dt, sneak, walking, sand, drop)`, called by both ways of walking, behaviour unchanged. `Player.tick` leaves movement to the feature when `on > 0 and seat == 255`: `walk(dt)`
  - State `q`, `qv` in the hull frame. Each frame first `yaw += turn`, `body_yaw += turn`, `turn` = change of the hull's yaw, so the view goes with the shell. Wish, speeds, dodge, jump 6.8, `G`, steps of 0.55 and `launched` as on foot, turned into the frame; no wading, no streams, no slope
  - Per axis: refused by `Deck.rail`, by a post, by `deck.wall`, by a solid piece whose top is more than 0.55 above the feet. Floor = the higher of `Deck.floor_y` and `deck.surface`. On the shell outside the rail add `slides`, you cannot stand there. In the air you stay in the frame until `floor_y` is `-INF`, or the feet are under 0.2 m above the ground at the stair's foot
  - After it `pos = node.transform * q`, so camera, sword, voice and all others see an ordinary place
  - **Getting on** needs no key: on foot, `q = node.transform.affine_inverse() * pos`; in the stair's strip at z 35.5 to 38.6, feet from 1.2 below to 0.6 above the step, wishing towards −z; or coming down on stair, garden or deck from above. Then `q` and `qv` are set, `player.on, seat` at once, `deck_on`
  - **Getting off**: beyond the edge, or at the stair's foot walking out: world speed = hull basis × `qv` + speed of the hull at that point as in Task 1, `player.held(0, 0, pos)`, `deck_off [pos]`. No tumble. E does nothing special on the deck, it uses what you look at
  - `held [id, 255, ...]` for a deck you stand on already changes nothing. `held [0, ...]` sets you down where you are. `aboard [id, q]` and `hello` put you on at `q`
  - Mining and the ram's horn do not work on the deck (`_pose` is told so); kneeling and sneaking do
- [ ] **Step 4: Run** `tests/run.sh`, `tests/opening.sh`, `tests/feel.sh`, `tests/leviathan.sh`, `tests/net.sh`: as before. **Commit** "Walking on the Behemoth".

### Task 4: Building the village

**Files:** Modify `scripts/client/features/village.gd`, `scripts/client/player.gd` (`_aim`, `_press`, `_release`), `scripts/client/guess.gd` (`act`: `deck_build`, `deck_line`, `deck_remove`), `scripts/client/hud.gd` (build menu), `scripts/rt/ray_tracing.gd` (`_frame`)

- [ ] **Step 1: Seeing it.** Inner class `DeckView extends Node3D`, a child of the Behemoth's node: one `MultiMesh` of 60 per part of each model in `DECK_MAY`, all made in `warm`, buffers written whole when a piece comes or goes. A piece stands at `AT` + its tile, walls on their edge as `BuildView.piece_at` puts them, height `Y`, roofs `Y + ROOM_H`, turned by `BuildView.yaw(rot)`. Only these move, by instance: the head of an eye turns towards the last `dshot` within 0.2 s and shoots `fx.beam` from its muzzle as `tracer` does; a door leaf opens while somebody stands within 2.2 m; a new piece grows in 0.25 s. The lampstands share two lights of the pool. When the Behemoth's node is made anew, or it is cast down, the view goes with it
- [ ] **Step 2: Ray tracing.** After the loop over `ents` in `_frame`, `dyn.append_array(w.feature("village").traced())`: `[model/part, hull transform * instance]` of every piece. `tests/client_bot.gd` `rays` gets a deck with one of each kind and must find no unknown part
- [ ] **Step 3: Ghosts.** With seat 255 `_aim`, `_press` and `_release` hand building and taking down to the feature: `ghost()`, `lay()`, `pointed()`. The ray of the camera goes into the hull frame and meets the plane `Y` (roofs: `Y + 4`), within 14 m; walls snap to the nearest edge as `_ghost_room` does. Ghost nodes are children of the hull node, so they turn and tilt with it. Colours, drag for a line, `R`, words in the hint and costs are those of the ground, `why` comes from `Deck.why`, then `w.cant_afford`. `pointed()` finds the piece along the ray for taking down and for prompts
- [ ] **Step 4: At once.** `Guess.act("deck_build", …)` puts the piece with a temporary id, spends the price as `_put` does, sends, and gives way to `dadd` with its `peer, seq`; a refusal takes it out again
- [ ] **Step 5: The menu.** On the deck the build menu shows only `DECK_MAY` that `Data.BUILDINGS` knows, in one page. Top line: "%d / 60". Getting on or off with a piece in hand that cannot stand there puts it away
- [ ] **Step 6: Prompts.** Bed "Make this bed yours" (`deck_bed`), mast "Open the market", chest with something in the pack "Unload pack" (`deck_load`), shelves "Open the stores" only while `state().store > 0`. Footsteps `step_rock`, laying `build`, taking down `unbuild`, the eye `dart`: no new sound is needed
- [ ] **Step 7: Run** `tools/check.sh`, `tests/run.sh`, `tests/pad.sh`, `tests/frames.sh` before and after: no slower. **Commit** "Building on the Behemoth".

### Task 5: Two people, a bad line, pictures, documents

**Files:** Create `tests/crew/along.gd`, `tests/crew/village.gd` · Modify `tests/crew.sh` (`LAG`), `scripts/client/stage.gd`, `scripts/client/director.gd`, `docs/GAME_DESIGN.md`, `docs/NETWORKING.md`, `docs/ART_GUIDE.md`, `README.md`

- [ ] **Step 1: `along`.** Host drives, in turn harvester, wheel of eyes (up to 30 m), serpent (held back, the guest climbs on from its flank with E). Guest rides each for 10 s: within 0.1 m of its seat on its own screen, within 1.5 m on the host's; strikes a raider beside the harvester with the sword; leaps from the wheel of eyes and keeps more than 70 % of its speed. On the serpent the host holds a hard turn: the guest is thrown, both read the line; with `fair` off the guest stays
- [ ] **Step 2: `village`,** also as `LAG=75 tests/crew.sh village`: with `LAG` set `tests/crew.sh` starts `tools/lag_proxy.py` on the next port with that delay, 30 ms jitter and 2 % loss, and the guest joins there. Host drives the Behemoth in a wide curve over hills. Guest walks up the stair, then for 60 s round the deck with a stop, a jump and a sprint every 10 s, and writes `[clock, q]` each frame. The host writes `[people[guest].beat.t, track.pos]`. Measured after the run: the host's place against the guest's at the same clock differs by less than 0.3 m, `q` never leaves the deck, while standing it moves less than 0.01 m, and between two frames nobody's shown place jumps by more than 0.6 m in the hull frame, getting on included
  - Then: guest builds four walls, a door, roofs and a bed while it moves; the host sees them within 1 s and its own ghost from the ground hits nothing. The Cherub lifts the Behemoth with the guest on it (as `wing` in `client_bot.gd`), carries it 200 m and sets it down: still on deck. Guest falls (`sim.kill_player`) and wakes beside the bed while it drives. Guest jumps over the rail and lands on the ground beside it with `on == 0`. `sim` removes the Behemoth: both see nobody attached
- [ ] **Step 3: Pictures.** `Stage.riders(s, key)` and `Stage.village(s)` (room of 3 by 3 with bed and shelves, chest, two eyes, balm, mast, bulwarks along the rim, lampstands if they exist, four people). Shots `along_harvester`, `along_thopter`, `along_airlifter`, `along_worm`, `along_leviathan`, `village` (from 60 m, morning), `village_in` (eye height on the deck, looking aft to stair and horizon), `village_night`, `village_up` (under the Cherub). `tools/shot.sh OUT 960x540 …` and look: feet touch what they stand on, nobody sits in a feather or a wheel, the village reads as a village on a tortoise from afar, nothing of it reaches into the Cherub, floor and walls do not flicker
- [ ] **Step 4: Documents.** `GAME_DESIGN.md`: in "Pillars" two lines on riding along and the village. `NETWORKING.md`: element 12 `frame`, seat 255, the messages, why shell coordinates. `ART_GUIDE.md`: row of `behemoth`: deck and stair. `README.md`: E beside a vehicle somebody drives, S on a serpent
- [ ] **Step 5: Run** `tests/run.sh`, `tests/crew.sh`, `LAG=75 tests/crew.sh village` three times, `tests/net.sh`, `tests/feel.sh`, `tests/leviathan.sh`, `tests/saves.sh`, `tests/frames.sh`. **Commit** "Village: two people, a bad line, pictures, documents".

## Departures from the spec
- A ridden serpent always runs 21 m/s, so nobody could climb on "at under 12 m/s". New: its rider holds it back with S to 9 m/s.
- "Lower rim" of the wheel of eyes: the rims turn within each other and would pass through people. A bench hangs under the eye, in the lower rim's opening. The Leviathan had no gallery: it gets one.
- When the rider of a serpent goes, those behind go too. On vehicles they stay.
- "Vehicle sold": nothing in the game sells vehicles. The case is covered by the vehicle going away.
- The deck uses the class `Factory` a second time, on a flat floor of its own and apart from the plateau's, for its rules of rooms, walls and roofs. It has no power and no streams.
- The deck, its stair and rail come with every Behemoth, so the temple is smaller and further forward, and the trees stand along the rim.
- The Behemoth itself mends by at most 10 a second from its own balms, else a dozen would make it immortal.
