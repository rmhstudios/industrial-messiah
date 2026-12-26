# The Forbidden Fruit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One tree near the landing ripens a fruit at every rank, and whoever bites first gives everybody a gift for good and a curse for 20 minutes.
**Architecture:** `Sim.mod(key)` multiplies what every part answers, at named places in the rules, and reaches clients as slow state `mods`. The part `fruit` owns tree, fruit, gifts and curses and answers `mod`. The feature `fruit` shows them and turns a held E into the action `bite`.
**Tech Stack:** Godot 4.8, GDScript, Blender Python (models, icons), numpy (sounds). No change in Rust.
**Spec:** docs/superpowers/specs/2026-12-26-01-forbidden-fruit-design.md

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

- Two bites in the same tick, or a bite that arrives after the next rank has replaced the fruit: one bite counts, nobody eats a fruit they did not see (Task 2).
- An old world whose plateau is built full: the tree overlaps nothing, and with no free ground there is no tree and no error (Task 2).
- *Exile* while somebody is high in the air: they come down unhurt and the wheel stands on the ground (Task 1).
- A client that still works with old prices under *Toil* or *Discernment*: the ghost says yes and the host says no (Task 1).
- Saved in the middle of a curse, opened, saved again: the same time is left, the same fruit hangs (Task 2).

---

### Task 1: Sim.mod, one way to change how the world runs

**Files:**
- Modify: `scripts/sim/part.gd`, `scripts/sim/sim.gd`, `scripts/sim/factory.gd` (`tick`, `can_place`, `can_shell`), `scripts/data.gd`, `scripts/client/world.gd`, `scripts/client/guess.gd` (`sell`, `_put`), `scripts/client/player.gd` (`_physics`, `_ghost`, `_ghost_room`, `command`, `_aim`), `scripts/client/hud.gd` (`_build`, the two `Data.tech_cost` calls)
- Test: `tests/unit.gd`, `docs/ARCHITECTURE.md` ("Adding things")

**Interfaces:**
- Consumes: `Part`, `Sim.parts`, `Sim.add_part`, slow state (foundation).
- Produces:
  - `Part.mod(key: String) -> float`, default `1.0`
  - `Sim.mod(key: String) -> float`: product over all parts, kept in `_mods`, which is emptied at the start of `tick()` and by `mods_changed()`. A key missing from `Data.MODS` is a `push_error` and answers 1.0
  - `Sim.mods_changed()`: a part calls it whenever one of its answers changed. Empties `_mods`; when `mod("stores")` differs from the last one, `_cap = hub_cap()`
  - `Sim.cost_of(type: String) -> Dictionary`, `World.build_cost(type: String) -> Dictionary`, `World.tech_cost(id: String) -> float`, `World.mod(key: String) -> float` (`st.get("mods", {}).get(key, 1.0)`)
  - `Data.scaled(cost: Dictionary, k: float) -> Dictionary`: every amount `ceili(n * maxf(1.0, k))`, the same dictionary when `k <= 1.0`. Never cheaper, because dismantling refunds the full price
  - `Factory.keep_out: Array` of `[Vector2 centre, float metres]` and `Factory.kept(p: Vector2) -> bool` (`absf(p.x - c.x) < m and absf(p.y - c.y) < m`), set on the host by parts and on clients by features. Never saved by the factory
  - Slow state `mods`: only the keys that are not 1.0
- `Data.MODS`, a constant array of keys. **These and no others.** A feature that needs a new one adds it here with its hook in the same commit:

| Key | Multiplies | Exact place |
|---|---|---|
| `machines` | speed of everything that crafts, mines, pumps | `Sim.faith_boost()`, last factor |
| `streams` | 0: belts, machines and power stand still | `Factory.tick`: `if sim.mod("streams") <= 0.0: return` before `nat.tick`. Only 0 or 1 |
| `digging` | harvesters, giants and spires | `_harvester` and `_giant` beside `Data.psalm(psalms, "harvest")`, and the last argument of `nat.tick` |
| `harvesters` | harvesters and giants, not spires. 0: they stand | the same two lines of `_harvester` and `_giant` |
| `strike` | eyes, bows, watchmen | `_towers` (turret, harpoon) and `_guard`, beside `Data.psalm(psalms, "shelter")` |
| `sight` | how far eyes see | `_towers`, turret: `bd = b.def.range * mod("sight")` |
| `market` | goods sold before the price falls | `Sim.depth()`. Client: `deep` in `Guess` `sell` |
| `pace` | walking and running | client only, `Player._physics`: `sp *= w.mod("pace")` after the first line |
| `run` | 0: nobody runs | client only, first line of `_physics` and bit 0 of the flags in `Player.tick`: `and w.mod("run") > 0.0` |
| `stores` | what stores hold | `Sim.hub_cap()` |
| `regrow` | manna that falls again | `_progress`: `spice.grow(_grow * mod("regrow") / Data.REGROW)` |
| `research` | talents a technology costs | `Sim.tech_cost()`. Client: `World.tech_cost`. Items, psalms and charters stay |
| `serpent_ears` | how fast noise calls serpents | `_second`: `threat += minf(loud, 14.0) * 0.083 * mod("serpent_ears") * mod("serpents")`; `_giant`: `e.quiet -= dt * mod("serpent_ears")` |
| `serpents` | 0: none begins | the line above, and `rogue_t -= mod("serpents")` |
| `raids` | clock to the next raid | `_raid_second`: `raid_t -= hostility() * mod("raids")` |
| `contracts` | clock of contracts | `_contracts_second`: `c.left -= mod("contracts")`, `contract_t -= mod("contracts")` |
| `thirst` | water lost | the two `maxf(0.0, p.water - ...)` in `_thirst` |
| `wane` | how fast curses pass. 0: they neither pass nor act | asked by the part `fruit`. The Sabbath answers 0 and calls `mods_changed()` when it begins and ends |
| `sun` | light for sunflowers | `Sim.sunlight()` |
| `halo` | 0: no player's halo works | see below |
| `flight` | 0: nobody flies | see below |
| `build_cost` | materials to build | `cost_of`, see below |

- `nat.tick`'s last argument becomes `(3.0 if deep_drill else 1.0) * harvest psalm * sim.mod("digging") / (labour psalm * maxf(0.01, sim.mod("machines")))`: Rust multiplies it with the boost, and a spire digs, it does not craft.
- What differs from place to place or recipe to recipe is **not** a mod (withered land, locusts, blood in the lilies, water over the ground). Those features change it in their own part.
- `halo`: in `_players`, `if p.shield and mod("halo") <= 0.0: p.shield = false; p.shield_hp = 0.0`. Request `shield [true]` with `mod("halo") <= 0.0` answers the asker with `toast("No halo works now", "bad")`. `Player.command("shield")` shows the same toast by itself and sends nothing. `World` turns `me().shield_on` off when `mods.halo` arrives as 0. Raiders keep theirs.
- `flight`: request `enter` for a kind in `Data.FLIES` with `mod("flight") <= 0.0`: `toast("Nobody can fly now", "bad", peer)` and the refusing `drive [0, ...]` that exists. The target in `Player._aim` for such a kind becomes `{use = "", text = "Nobody can fly now"}`. Whoever is aloft: `Sim._second` keeps `_fold := {}` (entity id to seconds). First sight sets `Data.FOLD := 20.0` and tells the pilot "The wings fold in 20 seconds. Come down" (`bad`). At 0 `_exit(p)`, and a thopter gets `state = "land"`, `to = e.pos`; the cherub finds its own way as it does without a pilot. The table is emptied when `flight` is back. A fall hurts nobody already.
- `build_cost`: `cost_of(type)` is `Data.scaled(Data.build_cost(type, gifts), mod("build_cost"))`, used in `_build`, and `Data.scaled(fac.kit_cost(pos, rot), mod("build_cost"))` in `_build_room`. `World.build_cost` does the same from `st` for `Guess._put`, `Player._ghost`, `Player._ghost_room` (also its plain `d.cost` and `kit_cost`) and `hud._build`, where the live line becomes a named function that asks anew each refresh instead of binding a price once. Mending stays as it is.
- `keep_out`: `can_place` in its loop over tiles and `can_shell` in layer 0 answer "Nothing may stand by the tree" when `kept()` the middle of the tile. `_lands` and `_apron` count a kept point as taken.

- [ ] **Step 1: Write the failing tests** with an inner `class Mods_ extends Part` whose `mod` reads a dictionary `m`:

```gdscript
func test_mods() -> void:
	var s := sim(); var t := Mods_.new(); var u := Mods_.new(); s.add_part("ma", t); s.add_part("mb", u); s.raid_t = 1e9; s.join(1, "A")
	var f := s.faith_boost(); var c := s.hub_cap(); var d := s.depth("plate"); var r := s.tech_cost("refining")
	t.m = {machines = 0.5, stores = 1.2, market = 1.08, research = 0.95, build_cost = 1.5}; u.m = {machines = 0.5}; s.mods_changed()
	ok(is_equal_approx(s.faith_boost(), f * 0.25), "parts multiply"); ok(is_equal_approx(s._cap, c * 1.2), "stores follow at once")
	ok(is_equal_approx(s.depth("plate"), d * 1.08) and is_equal_approx(s.tech_cost("refining"), r * 0.95), "market and research")
	ok(s.slow_state().mods == {machines = 0.25, stores = 1.2, market = 1.08, research = 0.95, build_cost = 1.5}, "only what is not one is sent")
	ok(Data.scaled({plate = 5}, 1.5) == {plate = 8} and Data.scaled({plate = 5}, 0.5) == {plate = 5}, "dearer rounds up, never cheaper")
```

  `test_mods_work`: a smelter with `machines = 0.5` makes half as many plates in 60 s (within 1), a spire (`derrick`) digs the same with `machines = 0.5` and twice as much with `digging = 2.0` (within 2 %); `streams = 0`: nothing moves in 10 s and no error; `harvesters = 0.667`: a digging harvester's hopper grows by 0.667 (within 1 %); `serpent_ears = 2`: `threat` after 10 s doubles; `raids = 0`, `serpents = 0`, `contracts = 0`, `thirst = 0`: the clocks and the water stand still; `strike = 1.15`: a turret takes 1.15 times the health in one second; `sight = 0.5`: it does not see a raider at 0.6 of its range.
  `test_mods_people`: `halo = 0` drops a raised halo within a tick and refuses the next; `flight = 0`: `enter` on a thopter is refused; a pilot at 30 m is out after 21 s, the thopter `idle` on the ground within 60 s, the pilot's health unchanged; with `build_cost = 1.5` building costs `ceil(1.5 n)` and dismantling pays back `n`.
  `test_keep_out`: with `fac.keep_out = [[Vector2(41, 41), 7.0]]` a crate and a mosaic floor are refused on tile (20, 20) and on (23, 20), allowed on (24, 20).
- [ ] **Step 2: Run** `tests/run.sh test_mods test_mods_work test_mods_people test_keep_out`. Expected: fails, `mod` does not exist.
- [ ] **Step 3: Implement** as listed. `slow_state` gains `mods`.
- [ ] **Step 4: Run** the four again, then `tests/run.sh`, `tests/balance.sh` (numbers unchanged: every mod is 1), `tests/opening.sh`. Expected: pass.
- [ ] **Step 5: Document** `Sim.mod`, the table above and `keep_out` in `docs/ARCHITECTURE.md`. Commit "One way for parts to change how the world runs".

### Task 2: The tree, the fruit, the bite

**Files:**
- Create: `scripts/sim/parts/fruit.gd` (`class_name Fruit extends Part`)
- Modify: `scripts/data.gd` (`FRUIT`, row `fruit_free = "Anyone may eat"` in `RULES`), `scripts/sim/sim.gd` (one row in `PARTS`)
- Test: `tests/unit.gd`

**Interfaces:**
- Consumes: Task 1, happening `rank [level]`, `Sim.rules.fruit_free`, `Sim.chief()`.
- Produces:
  - `Data.FRUIT := {away = 16.0, far = 90.0, room = 7.0, reach = 9.0, hold = 1.5, curse = 1200.0, most = 2, gifts = {...}, curses = {...}, never = [["fruitfulness", "thorns"], ["abundance", "dust"], ["lightness", "sweat"]]}`
  - `gifts`, each `{name, say, key, gain}`, where `say` holds one `%d` for the percent, so the words follow the number:

| id | name | say | key, gain |
|---|---|---|---|
| fruitfulness | Fruitfulness | Machines %d %% faster | machines, 0.06 |
| abundance | Abundance | Harvesters and spires dig %d %% faster | digging, 0.08 |
| dominion | Dominion | Eyes, bows and watchmen strike %d %% harder | strike, 0.15 |
| discernment | Discernment | The market takes %d %% more before prices fall | market, 0.08 |
| lightness | Lightness | Everybody walks and runs %d %% faster | pace, 0.06 |
| increase | Increase | Stores hold %d %% more | stores, 0.20 |
| husbandry | Husbandry | Fields grow back %d %% faster | regrow, 0.15 |
| understanding | Understanding | Research costs %d %% fewer talents | research, -0.05 |

  - `curses`, each `{name, say, mods}`: `thorns` "Thorns and thistles", "Machines a quarter slower", `{machines = 0.75}`; `sweat` "Sweat of thy face", "Nobody can run", `{run = 0.0}`; `enmity` "Enmity", "Serpents hear twice as well", `{serpent_ears = 2.0}`; `nakedness` "Nakedness", "No halo works", `{halo = 0.0}`; `dust` "Dust", "Harvesters a third slower", `{harvesters = 0.667}`; `exile` "Exile", "Nobody can fly", `{flight = 0.0}`; `toil` "Toil", "Building costs half as much again", `{build_cost = 1.5}`; `shame` "Shame", "Robes turn to fig leaves", `{}`
  - `Fruit`: `at := Vector2.INF`, `turn := 0.0`, `hang := []` (`[gift, curse, ripe]`, `ripe` is the rank that ripened it), `eaten := {}` (gift to count), `curses := {}` (id to seconds left; several may run, the same one starts again at 1200)
  - `static Fruit.draw(rng: RandomNumberGenerator, eaten: Dictionary) -> Array` (`[gift, curse]`, or `[]` when every gift was eaten twice), `static Fruit.of(eaten: Dictionary, curses: Dictionary, key: String) -> float` (gifts: `1.0 + count * gain`, times every running curse's `mods[key]`). Both are also used by the balance bot
  - `Fruit.give(gift: String) -> bool`: one more of that gift without fruit or curse, false at two. For the Flood
  - Action `bite [ripe: int]`. Message `ate [name, gift, curse, seconds]` to everybody. Happenings `ripe [gift]` and `bite [gift, curse]` (ids, `who` = who bit)
  - `state()`: `{at, turn, hang = [gift, ripe] or [], eaten, curses (whole seconds), only = chief's peer id when fruit_free is off, else 0}`. The curse of a hanging fruit never leaves the host. `hello()` is the same
  - `keep()`: `{at, turn, hang, eaten, curses}`; `take` drops unknown ids and wrong types, clamps counts to 0..2 and seconds to 0..1200

Rules decided:
- **Place.** `_place()` runs in `joined` and once a minute in `second` while `at` is not finite. Centre is `s.home()`, which is the landing in a new world. Rings from 16 m (half a cottage and 12 m) to 90 m in steps of 2 m, 24 directions each, beginning at `fposmod(s.seed * 2.399963, TAU)`. The first point wins that is rock with its four neighbours at 3 m, less than 1.2 m of height between them, at least 8 m from every `terrain.ores` and landmark, and with no building, floor or piece of any layer within 3 tiles. `turn` lets the bough point at the centre. Then `s.fac.keep_out.append([at, 7.0])`. `take` appends it too.
- **Ripening.** `heard("rank", _, [level])`: a generator of its own with `seed = hash([s.seed, s.planet, level])` draws, so an older save gives the same fruit and no other die in the world is moved. It replaces what hangs.
- **Biting.** Refused in silence when `p.dead > 0`, `p.vehicle`, `p.worm`, or farther than 9 m from `at` (14 m with `trust`). `fruit_free` off and `p != s.chief()`: `toast("Only the host may eat", "bad", peer)`. Nothing hangs or `ripe` differs: `toast("Nothing was left", "info", peer)`. Else empty `hang`, count the gift, start the curse, `mods_changed()`, emit `ate`, `s.happen("bite", p.name, [gift, curse])`.
- **Waning.** `second()`: every curse loses `s.mod("wane")`. At 0 it is erased, `mods_changed()`, `toast("The curse is lifted", "good")`. Nothing else ends one. `Fruit.mod("wane")` is always 1.0; for every other key it is `Fruit.of(eaten, curses, key)`, with `{}` in place of `curses` while `s.mod("wane") <= 0.0`: a resting curse does not act, gifts go on.

- [ ] **Step 1: Write the failing tests.** `test_fruit`: nothing hangs at the start; `s.happen("rank", "", [1])` hangs one with `ripe == 1`, rank 2 replaces it; two sims of one seed hang the same pair; over 2000 draws no pair of `never` comes and every gift and curse does; with all eight eaten twice `draw` answers `[]`, and sixteen ranks each eaten at once end with every gift at exactly 2.
  `test_fruit_bite`: two players send `bite [1]` in one tick: one `ate`, the other gets "Nothing was left", `eaten` counts 1; `bite [1]` after rank 2 eats nothing; from 40 m nothing; `fruit_free = false`: refused for peer 2, allowed for peer 1. Forced `hang = ["fruitfulness", "toil", 3]`: `s.mod("machines") == 1.06`, `s.mod("build_cost") == 1.5` until 1200 s, then 1.0 and one toast, the gift stays; a part answering `wane = 0.0` stops the time and `s.mod("build_cost")` is 1.0 as long, the gift still acts; the biter leaving and falling changes nothing.
  `test_fruit_save`: saved with 700 s left through `bytes_to_var(var_to_bytes(...))`: same `at`, `hang`, `eaten`, 700 s, and the mods act before the first tick; `take({at = 5, eaten = {x = 9, dominion = 7}, curses = "no"})` gives `eaten == {dominion = 2}`, no curses.
  `test_fruit_ground`: for seeds 1 to 12 in a new world: rock, 16 m or more from the landing, `can_place("crate", tile)` refused at the tree; for `old_world()`, a `Stage.base` world and one with every rock tile within 90 m built on: no building inside 3 tiles, in the last one `at` is not finite and nothing breaks.
- [ ] **Step 2: Run** them with `tests/run.sh`. Expected: fails, `Fruit` does not exist (after `godot --headless --path . --import`).
- [ ] **Step 3: Implement.** Then `tests/run.sh`. A bot or test that builds where the tree now stands takes the nearest tile that `can_place` allows; no assertion is changed.
- [ ] **Step 4: Run** `tests/opening.sh 1`, `tests/play.sh`, `tests/defence.sh`, `tests/saves.sh`. Expected: pass. Commit "A tree whose fruit gives and curses".

### Task 3: What it looks and sounds like

**Files:**
- Create: `scripts/client/features/fruit.gd` (`extends Feature`), `assets/models/{knowledge,forbidden,shamed}.glb`, `assets/icons/curse_*.png` (8), `assets/audio/{bite,ripe}.ogg`
- Modify: `tools/blender/eden.py`, `tools/blender/people.py`, `tools/blender/icons.py`, `tools/audio/synth.py`, `scripts/client/world.gd` (row in `FEATURES`), `scripts/client/garden.gd`, `scripts/client/figures.gd`, `scripts/client/hud.gd`, `scripts/client/warm.gd` and `scripts/rt/ray_tracing.gd` (`shamed` in the list of people), `scripts/client/director.gd`

**Interfaces:**
- Consumes: Task 2's state and message, `Player.held("use")`, 03's `Look` pieces in `people.py`.
- Produces: `Garden.plant(at: Vector2, bole: float, side: int)` (a tree set by hand: `_boles` counts its trunk, `_built` and `_rebuilt` treat `side` tiles as built, so grass and other trees keep away), `Figures.dress(bare: bool)`, `HUD.vitals: HBoxContainer` (the row of gauges, until now the local `vh`), `HUD.keep_vitals := false` (true shows the plate although no gauge asks for it)

- [ ] **Step 1: Models.** In `eden.py`:
  - `knowledge`: 9 m high, crown 11 m wide. Three old stems grown into one leaning trunk (0.9 m thick at the knee), bark furrowed deep, roots that show 2.5 m around, a flat broad crown of `leafcrown` with a little `blossom`. One low bough reaches out by itself to `(2.4, 0, 2.6)` and ends bare there. About 40000 triangles.
  - `forbidden`: the fruit, 0.42 m, like a fig and a pomegranate at once, material `fruit`, split on one side with `glow` seeds showing, two leaves on the stem, a `gleam` round it. Origin at the top of its stem.
  - In `people.py` `shamed(P)`: `worker` without `robe`, `himation` and cloak. All of the body's skin below the neck, a vine round the hips at 0.98 m with two rows of large five-lobed fig leaves (material `stem`) down to 0.62 m, one trail of leaves over the left shoulder. Head, hair, beard, halo, sandals and every tool come from the same functions as `worker`.
  - `python tools/blender/eden.py knowledge forbidden && python tools/blender/people.py shamed`. Look: `tools/look.sh /tmp/a.png knowledge forbidden shamed worker`. Nothing under the leaves may show from any side: turn `shamed` by yaw 0, 90, 180, 270.
- [ ] **Step 2: Icons**, `icons.py` learns names that begin with `curse_` through a function like `gear(n)`: `thorns` a bramble twig, `sweat` three drops under a brow band, `enmity` a serpent's head beside a heel, `nakedness` a broken halo ring, `dust` a heap with a handful falling, `exile` a flaming sword upright before a gate, `toil` a spade with a cracked handle, `shame` one fig leaf. `python tools/blender/icons.py curse_thorns curse_sweat ...`. Look at all eight at 46 px on the plate.
- [ ] **Step 3: Sounds**, group `fruit` in `synth.py`: `ripe` 2.4 s, four `brass` tones D A D F sharp going up with a leafy `breathe`; `bite` 1.8 s, a crisp crack (`filt(noise)`, 1500 to 7000 Hz, 60 ms, two teeth), then a low D `brass` that bends down a half tone, with `verb`. `python tools/audio/synth.py fruit`.
- [ ] **Step 4: Feature.** `state` and `hello` plant the tree once `at` is finite: `Mats.node("knowledge")`, `w.garden.plant(at, 0.9, 3)`, `w.statics.append(["knowledge", xf])`, `w.fac.keep_out.append([at, 7.0])`. The fruit is a node made in `warm`, shown while `hang` is not empty, swaying 4 degrees, with an `OmniLight3D` of `UI.SPICE`, range 9 m, no shadow. Over 40 m away the gleam grows with the distance to stay 5 pixels wide, so it is seen from afar.
  `aim`: within 5 m of the fruit on the ground and less than 14 degrees off: `{by = "fruit", use = "bite", text = "Eat (hold)"}`, or `{by = "fruit", use = "", text = "Only the host may eat"}` when `only` is set and is not you. While it is the target, a `UI.Plate` right of the crosshair shows the gift's name (22 px), its words (15 px) and below them, in italics, "and a curse".
  `use` starts the clock, `step` runs it while E is held and the target stays, a `UI.Ring` of 54 px round the key fills up. At 1.5 s: hide the fruit, `Sfx.play("bite", at)`, `Net.send("bite", [ripe])`, never twice for one `ripe`. If `state` still shows that `ripe` after 1.5 s, the fruit is shown again.
  `on("ate")`: `hud.big("%s did eat." % name, "", UI.BONE, 2.6)`, then `hud.big(gift.name, words, UI.GOOD, 3.0)`, then `hud.big(curse.name, "%s, for 20 minutes" % curse.say, UI.BAD, 3.0)`, each when the one before has gone up (kept in a queue in `step`, 3.7 s and 4.1 s apart). `Sfx.play("bite")` for the others. A newly hanging fruit plays `ripe` at the tree. No line announces it.
  Beside the gauges: for each running curse, longest first, a `UI.Ring` (value = left / 1200, colour `UI.BAD`) with the icon at 34 px in it and `m:ss` under it, counted down between states with `w.mod("wane")`. `hud.keep_vitals` is true while there is one. No name: the message has said it.
- [ ] **Step 5: Fig leaves.** `Figures._ready` also makes `shamed` in its four `PLAIN` shapes. `dress(true)` puts them on the four MultiMeshes of `worker`, `dress(false)` puts the robes back. Only the `mesh` changes, the buffer stays. The feature calls it with `curses.has("shame") and w.mod("wane") > 0.0` whenever that changes, and on `hello`.
- [ ] **Step 6: Pictures.** Four names in `Director`: `fruit` (morning, tree and landing, player 6 m away), `fruit_night` (clock 0.93, from 60 m), `fruit_eat` (`--hud`, the plate, the ring half full), `fruit_shame` (three people, `dress(true)`, the curse beside the gauges). `tools/shot.sh OUT 960x540 fruit fruit_night fruit_eat fruit_shame hub`, and `fruit` with `EXTRA="--set-rt 3"`. Look: no black, the bough points to the landing, the fruit is the brightest thing at night, text stays inside the plates at 960x540.
- [ ] **Step 7: Run** `tools/check.sh`, `tests/run.sh`, `tests/ui.sh`, `tests/pad.sh`, `tests/frames.sh` (no slower frame, no hitch at the bite). Commit "The tree, the fruit and the fig leaves".

### Task 4: Two people, the balance, the words

**Files:**
- Create: `tests/crew/fruit.gd`
- Modify: `tests/balance_sim.gd`, `tests/balance.sh`, `docs/GAME_DESIGN.md`, `docs/BALANCE.md`, `docs/ASSETS.md` if a font or tool was added (none is planned)

- [ ] **Step 1: Scene.** `host`: `b.sim.happen("rank", "", [1])`, both walk to the tree, `b.mark("ripe")`. Host and guest press E together and hold. Each asserts: exactly one `ate` arrived with a name that is one of the two, the same gift and curse on both sides, the fruit is gone for both within 2 s, `w.mod()` of the gift is the same on both. Then the host forces `hang = ["increase", "sweat", 2]`, the guest eats: the guest holding Shift walks slower than 5.5 m/s, and after `curses.sweat = 1.0` faster than 7 m/s. Run `tests/crew.sh fruit` three times. Expected: pass each time.
- [ ] **Step 2: Bot.** `balance_sim.gd` reads `fruit` from the options. On every rank it draws with `Fruit.draw` (generator seeded with `n`), counts the gift, runs the curse for 20 of its minutes, and uses `Fruit.of(eaten, curses, key)` at: `boost` (`machines`), `rate()` (`digging` for harvesters, giants and spires, `harvesters` without spires), `cap()` (`stores`), depth in `sell` and `_market` (`market`), regrowth (`regrow`), the money in `_goals` (`research`), item costs in `build` (`build_cost`), and `labour` times `1.0 + 0.25 * (pace - 1.0)`, times 0.9 under `sweat`. `balance.sh` runs each of the four crews twice, plain and with `fruit=1`, and prints which is which.
- [ ] **Step 3: Run** `tests/balance.sh`. Plain: as before (31.9 to 33.4 h). With fruit: 30 to 75 h, every line `BALANCE OK`. If a crew falls under 30 h, lower gains in this order, one step at a time, until all four pass: `abundance` 0.08, 0.06, 0.04; `fruitfulness` 0.06, 0.05, 0.04; `discernment` 0.08, 0.05; `understanding` -0.05, -0.03. Never the curses, never `RESERVE`. The words follow by themselves.
- [ ] **Step 4: Words.** `GAME_DESIGN.md`, a section "The tree" of six lines: one fruit a rank, one gift for good, one curse for 20 minutes, any one person decides for all, the host may keep it for himself, nothing in the guide speaks of curses. `BALANCE.md`: the four lines with fruit under the table and the gains among the levers. No key is new, so `README.md` stays.
- [ ] **Step 5: Run** `tests/run.sh`, `tests/crew.sh`, `tests/net.sh`, `tests/saves.sh`. Expected: pass. Commit "The fruit in the balance and between two players".

## Departures from the spec

- "The world's own dice": a generator seeded from seed, planet and rank, not `Sim.rng`. Same promise (an older save gives the same fruit), and raids and contracts of existing tests stay as they were.
- "12 m from the first cottage": in a new world no cottage stands yet, so it is measured from the landing (16 m from its middle). A cottage put elsewhere is only kept 3 tiles away.
- Two curses can overlap when ranks come fast. Each has its own ring beside the gauges.
- *Shame* also undresses the watchmen: they share the pilgrims' model, and one mesh for all costs nothing.
- *Exile* gives whoever is in the air 20 seconds to come down.
