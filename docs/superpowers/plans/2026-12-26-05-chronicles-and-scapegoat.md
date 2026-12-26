# Chronicles and the Scapegoat Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The game remembers who did what and reads it out at dusk, and after a disaster the crew votes somebody into a pair of horns.

**Architecture:** Three parts on the server: `votes` (hosts one `Vote` at a time, also for later features), `chronicles` (counts happenings, joins causes, picks lines from `Verses`), `scapegoat` (disasters, horns, whom raiders prefer). Three features of the same names on the client: the vote panel, the evening reading with the window and the illuminated pages, the horns. The host makes every sentence, so all read the same words.

**Tech Stack:** Godot 4.8, GDScript, `RenderingDevice.texture_get_data_async`, Python with Pillow for the page frame, Blender for the horns.

**Spec:** docs/superpowers/specs/2026-12-26-05-chronicles-and-scapegoat-design.md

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

- Pressing 1 to 4 in a fight while a vote is open: the first press votes, after that the keys must be weapons again (Task 1).
- A player whose name is empty, 40 letters long or holds `{who}` or `[b]`: the line must neither break nor fill the name again (Task 2).
- The scapegoat leaves, renames, opts out or falls in the raid: horns end by the rules and nobody else inherits them (Task 3).
- A raid lost with 20 buildings gone fires three disasters at once: one vote, not three (Task 3).
- Two great moments within a second, or no graphics device: pages queue, no frame over 4 ms, headless makes none and does not fail (Task 4).

---

### Task 1: A vote anybody can use

**Files:**
- Create: `scripts/sim/vote.gd`, `scripts/sim/parts/votes.gd`, `scripts/client/features/votes.gd`
- Modify: `scripts/sim/sim.gd` (`PARTS.votes`), `scripts/client/world.gd` (`FEATURES.votes`), `scripts/client/hud.gd` (`pad_root`, `pad_back`), `scripts/client/pad.gd` (`MAP.more.b = "vote"`, `KEYS.vote = "1-9"`), `scripts/client/feature.gd` (`ACTIONS` gains `vote`)
- Test: `tests/unit.gd` (`test_vote`, `test_votes_part`)

**Interfaces:**
- Consumes: `Part`, `Feature`, `Sim.add_part`.
- Produces:
  - `class_name Vote extends RefCounted`: `question: String`, `options: Array` (of String, 2 to 9), `voters: Array` (of peer), `names: Dictionary` (peer -> name, given by the part), `left: float`, `silent: int`, `said: Dictionary` (peer -> index)
  - `static Vote.open(question: String, options: Array, voters: Array, seconds: float, silent := -1) -> Vote`. `silent` is the option counted for everybody who said nothing, -1 counts them not at all
  - `cast(peer: int, i: int) -> bool` (false for a stranger, a wrong index or a closed vote; a second cast replaces the first), `leave(peer: int)` (drops voter and voice), `void_option(i: int)` (it can no longer win, voices for it count as silent), `tick(dt: float) -> bool` (true exactly once, when it closes: time up, or every voter has cast), `result() -> int` (index with most voices, -1 on a tie for most or without any voice), `who() -> Array` of `[name, index]` in the order of `voters`, index `silent` for the silent
  - Part `votes`: `ask(key: String, question: String, options: Array, voters: Array, seconds: float, done: Callable, silent := -1) -> bool` (false when `key` is open or waiting; others wait in line and open when the one before has closed), `drop(key: String)` (closes without calling `done`), `now() -> Vote` or null. `done.call(result: int, v: Vote)` once. Nothing of it is saved: who asked, asks again
  - Action `vote [key: String, i: int]`
  - Messages `vote [key, question, options, seconds, may: bool]` to each player with their own `may`, `vote_end [key, result: int, who: Array]` to all (result -2 when dropped)
  - Feature `votes`: `panel: Control`, `open_ -> bool`

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_vote() -> void:
	var v := Vote.open("Q", ["A", "B", "Nobody"], [1, 2, 3], 30.0, 2); ok(v.cast(1, 0) and v.cast(2, 0), "cast"); ok(not v.cast(9, 0) and not v.cast(1, 3) and not v.cast(1, -1), "strangers and wrong options")
	ok(v.result() == 0, "two against one silent"); v.cast(2, 1); ok(v.result() == -1, "1 1 1 is a tie"); ok(not v.tick(29.0) and v.tick(1.1) and not v.tick(1.0), "closes once"); ok(not v.cast(1, 1), "closed")
	v = Vote.open("Q", ["Yes", "No"], [1, 2, 3], 60.0); ok(v.result() == -1, "silence decides nothing"); v.cast(1, 0); ok(v.result() == 0, "one yes, two silent"); v.leave(1); ok(v.result() == -1, "a leaver takes the voice along")
	v.cast(2, 0); v.cast(3, 1); ok(v.tick(0.1) and v.result() == -1, "all have spoken: closes early, a tie")
	v = Vote.open("Q", ["Yes", "No"], [1], 60.0); v.cast(1, 1); ok(v.tick(0.1) and v.result() == 1, "one alone"); v = Vote.open("Q", ["A", "B"], [1, 2], 9.0); v.cast(1, 0); v.void_option(0); ok(v.result() == -1, "a void option cannot win")
```

`test_votes_part`: two players; `ask("a", …)` true, again false, `ask("b", …)` waits and sends its `vote` message only after "a" closed; a third player who joins in the middle gets `may == false` for the next message only and cannot cast in "a"; `leave` of the last one who had not cast closes it; `drop("a")` sends result -2 and does not call `done`; request `vote ["a", "x"]` and `vote []` change nothing.
- [ ] **Step 2: Run** `tests/run.sh test_vote` : fails, `Vote` unknown.
- [ ] **Step 3: Implement** the class and the part (`tick` runs the open vote, `left(p)` calls `leave`). `vote_end` lists names, never peers.
- [ ] **Step 4: The panel.** `UI.Plate` hung from the left edge at half height, 300 wide: the question as `UI.title` 24, one row per option (`UI.Keys` digit, name, 18), a thin line that runs out with the time. No heading above it. Digits are read in `Feature._input` (it runs before `Player._unhandled_input`): only while open, `may`, nothing cast yet, `hud.chat` hidden and no `LineEdit` has the focus. Then `set_input_as_handled()`, show the choice at once, send `vote`, and fold the panel to its question and the chosen row. From then on digits are weapons again. A click on a row votes too and may change it while a window is open (the pointer is free then). Controller: View + B (`vote`) lets `hud.pad_root()` return the panel until A chose or B went back. Who may not vote sees the question and rows without digits.
- [ ] **Step 5: The end.** For 6 s the panel shows the names of the voters behind each option, the winner in `UI.AMBER`; on -1 no row is marked. Sounds: `click` for a choice, `note` at the end. `warm` draws the panel once with 9 rows.
- [ ] **Step 6: Run** `tools/check.sh`, `tests/run.sh`, `tests/pad.sh`: pass. Commit "A vote for the whole crew".

### Task 2: The chronicle

**Files:**
- Create: `scripts/verses.gd`, `scripts/sim/parts/chronicles.gd`
- Modify: `scripts/sim/sim.gd`: `tick` (counts days), `SAVE_KEYS` (`days`), `from_save` (old worlds), `_bite` (`eaten`), action `"thump"` (`horn`), `PARTS.chronicles`; `scripts/data.gd` (`CHRONICLE`)
- Test: `tests/unit.gd` (`test_days`, `test_verses`, `test_chronicle`, `test_causes`)

**Interfaces:**
- Consumes: `Sim.happen`, all happenings of the foundation; `ate [gift, curse]` of feature 01, `smote [victim]` and `belled [wearer]` of 04, whatever 02 and 03 emit.
- Produces:
  - `Sim.days := 0`, one more each time `clock` wraps past 1.0; `Sim.day() -> int` is `days + 1` (the world begins in day 1 at clock 0.30). An old save without `days`: `roundi(time / 1440.0 + 0.30 - clock)`
  - Happenings `eaten [sub]` (a serpent cast down a harvester that is no giant, who = driver or "") and `horn []` (who sounded it)
  - `Data.CHRONICLE := {dusk = 0.75, lines = 4, most = 6, days = 60, again = 3, cut = 60.0, horn = 180.0, each = 5.0}`
  - `class_name Verses`: `const ROWS` (below), `const QUIET := ["rose", "ripe", "swung"]` (never told, not even counted), `const GREAT := ["rank", "raid_won", "worm_slain", "worm_ridden", "ate", "friend_sold", "named", "flood"]`, `static fill(line: String, d: Dictionary) -> String`, `static ordinal(n: int) -> String` ("first" to "ninety-ninth", then "101st"), `static count(n: int) -> String` ("one" to "twelve", then digits), `static clean(name: String) -> String`, `static what(key: String, data: Array) -> String`, `static say(key: String, who: String, data: Array, n: int, day: int, r: RandomNumberGenerator) -> String`
  - Part `chronicles`: `days: Array` of `[day: int, lines: Array]`, newest last; `tell(key: String, who: String, data: Array)` adds a line to today at once and has it read; `hello` = `{days}`; `keep` = `{days, told, log, met, now}`
  - Messages `chronicle [day, lines, from]` (lines from index `from` on are new and are read), `page [key, line, day]`

**Verses.** `{who}` name, `{what}` thing, `{n}` how often, `{day}` ordinal, `{other}` second name. What stands before a * is quoted and must stay letter for letter (the * is not part of the line, the reference goes into a comment). Wordings are parted by /. "tell" means: said at once through `tell`, never picked at dusk.

| key (weight) | wordings |
|---|---|
| starved (100) | And it came to pass in the {day} day, that {who} removed the stream, and the fires went cold. / And {who} took away the water, and knew not what drank thereof; and the hearths were still. / Then said the smelters one to another, Where is our bread? For {who} had removed it. |
| horn_eaten (100) | And {who} sounded the ram's horn, and the serpent hearkened; and it had respect unto the harvester. / And {who} called, and he that was called came hungry. / There was a horn, and there was a serpent, and there was a harvester; and {who} had the horn. |
| ate (100) | And {who} did eat, and {what} came upon them all. / And {who} saw that the fruit was pleasant to the eyes; and they that ate not paid also. / And they said unto {who}, What is this that thou hast done? * |
| flood (90) | And the rain was upon the earth forty days and forty nights. * / And {who} said, It will be but a shower. / And the waters prevailed, and the cottage was a boat, and not a good one. |
| giant_lost (70) | And {what} went down into the deep grass, and came not up. / And they mourned for {what} many days, for the price thereof was great. / How are the mighty fallen in the midst of the battle! * |
| friend_sold (65) | And {who} sold {other} for twenty pieces of silver, and thought it a fair price. / And {other} was brought down to the Tower; and {who} counted the silver twice. / And {who} knew not {other}, for there was silver in the matter. |
| named (60) | And {who} called it {other}; and that was the name thereof. / And the beast was brought unto {who}, and answered to {other} ever after, having no choice. / And {who} looked upon it and said, {other}. And no man could unsay it. |
| rank (55) | And they were called {what} from that day. / And it was told in the four lands that these were {what}. / In the {day} day they were exalted, and {who} asked whether there was a hat. |
| worm_slain (55) | And {who} smote the serpent, and the grass had peace. / And the serpent lay a hundred cubits long, and {who} stood upon it to be seen. / And {who} slew it, and spake of it at supper, and the day after also. |
| called (50) | And {who} cried with a loud voice; and {other} came forth, and asked what day it was. / And {other} was carried home of {who}, who complained of the weight. / And {other} lived; and {who} will not let it be forgotten. |
| swallowed (50) | And the serpent swallowed up {who}, and liked it not. / And {who} was in the belly, and spake much, and the serpent was troubled. / And they sought {who}, and found the serpent smiling. |
| freed (40) | And {who} was cast out upon the dry land, and no man stood near. / And the serpent repented of {who}. / And {who} came forth, and washed, and washed again. |
| raid_lost (50) | And {what} went through the garden as through standing corn. / And they fled, and called it a going back. / Pride goeth before destruction, and an haughty spirit before a fall. * |
| worm_ridden (45) | And {who} sat upon the serpent, and it went whither {who} would, for the most part. / And {who} rode, and the beasts of the field stood still to see it. / And {who} said, It is quite tame; and was seen no more until evening. |
| game (45) | And {who} had the wreath, and wore it to meat. / The race is not to the swift, nor the battle to the strong: * but {who} had it. / And {who} prevailed, and was humble for the space of an hour. |
| raid_won (40) | And {what} came up against them, and went home fewer. / And they were scattered before {who}, who had been at supper. / And {what} came one way, and fled seven ways. |
| plague (40) | And there was {what} in all the garden, and {who} stood in the midst of it. / And {what} came, and stayed not for asking. / And they said, This is {what}; and no man wondered any more. |
| rested (35) | And on the seventh day they laid down their tools, and the garden was heard. / To every thing there is a season. * / And they rested; and {who} slept until noon. |
| eaten (35) | And the serpent took a harvester at noonday, and left not a wheel. / And {who} went out full and came home on foot. / And there was one harvester fewer, and one serpent content. |
| fell (16) | And {who} fell {n} times, and rose, and said it was the ground. / For a just man falleth seven times, and riseth up again: * and {who} is not yet at seven. / And {who} stood in the way of a sword, and was moved. |
| research (14) | And they sought out {what}, and found it. / And he that increaseth knowledge increaseth sorrow: * and they knew {what}. / And {who} read by night, and in the morning there was {what}. |
| joined (14) | And there came one out of the east whose name was {who}, and asked where the water was. / And {who} was added unto them. / And {who} came into the garden, and touched all things. |
| horn (10) | And {who} blew the horn, that the serpent might know the hour. / And the horn was sounded of {who}, and it was not music. / And {who} lifted up the horn {n} times. |
| lost (9) | And {what} was thrown down, and there was smoke. / And they counted what was left, and it was soon done. / The smoke of the country went up as the smoke of a furnace. * |
| raid (7) | And {what} stood afar off, and sharpened that which they had. / And a noise was heard, and it was {what}. / And {what} came uninvited, as is their way. |
| smote (18) | And {who} smote {other} with the jawbone of an ass, and {other} flew. / And {other} had said a thing, and {who} had a jawbone. / With the jawbone of an ass, heaps upon heaps: * and {other} was the heap. |
| belled (22) | And {who} had hanged bells upon {other}, and {other} knew it not. / And {other} went forth with a sound of bells, and marvelled at the silence of men. / And all heard {other} coming; and {who} said nothing. |
| parry (6) | And {who} turned aside the blade {n} times, and smiled. / And they struck at {who}, and struck brass. / And {who} was not where the sword was. |
| removed (5) | Remove not the ancient landmark, which thy fathers have set. * / And {who} pulled down {what}, and said, It was in the way. / And that which was built was unbuilt; ask of {who}. |
| sold (5) | It is naught, it is naught, saith the buyer: but when he is gone his way, then he boasteth. * / And {who} went up to market with {what} talents, and down again richer. / And {who} sold, and the merchants smiled also. |
| built (4) | And {who} set up {what}, and saw that it leaned but a little. / Go to, let us build us a city and a tower. * / And {who} builded {n} works, and swept up after none. |
| goat (tell) | And the lot fell upon {who}; and they put horns upon the head of {who}. / And they laid it all upon {who}, who had it coming, or had not. / And all the hands pointed one way, and {who} stood at the end of them. |
| vindicated (tell) | And the goat bore their iniquities, and was not found wanting. / And the horns fell from {who}, and no man met the eyes of {who}. / And they that had pointed at {who} looked upon their sandals. |
| nothing | And there was evening, and there was morning. |

References: flood Gen 7:12, ate Gen 3:13 ("What is this that thou hast done?"), giant 2 Sam 1:25, raid_lost Prov 16:18, game Eccl 9:11, rested Eccl 3:1, fell Prov 24:16, research Eccl 1:18, smote Judg 15:16, lost Gen 19:28, removed Prov 22:28, sold Prov 20:14, built Gen 11:4.

- [ ] **Step 1: Write the failing tests.**
  - `test_days`: new world is day 1; `run` over clock 1.0 gives day 2; a save without `days`, with `time = 8208.0` and `clock = 0.0`, opens with `days == 6`, `day() == 7`.
  - `test_verses`: every row has 3 or more wordings, 30 or more rows; for each wording and each name in `["", "A".repeat(40), "{who}", "[b]x{n}", "Dana"]` the result has no `{` that was not in the name, is not empty, starts with a capital, and holds the name at most as often as the wording; `ordinal(9) == "ninth"`, `ordinal(21) == "twenty-first"`. Every `happen("NAME"` found by RegEx in the files under `res://scripts/sim/` has a row or stands in `QUIET`.
  - `test_chronicle`: two sims with the same seed and calls have equal `days`; with `built` ×40, `parry` ×3, `rank`, `worm_slain "Dana"`, `raid_won`, `fell` the four told are `worm_slain, rank, raid_won, fell` in the order they happened; the same calls the next two days tell none of these kinds again and on the third they may; an empty day has the one line of `nothing`; 70 days keep the last 60; saved in the middle of a day and opened, dusk gives the same lines; `take({days = "x", told = 3})` keeps defaults; one player alone gets lines with their name.
  - `test_causes`: a smelter row with 6 active machines, `belt1` removed by A, `active_ids()` falls to 2 within 60 s: dusk's first pick is `starved` with A and no `removed` line; after 61 s it is not joined. `horn` by B, `eaten` 100 s later: `horn_eaten` with B and neither `horn` nor `eaten`; after 181 s two separate entries.
- [ ] **Step 2: Run** them: fail, `Verses` unknown.
- [ ] **Step 3: Implement.**
  - `fill` walks the wording once from left to right and copies values in, so nothing inside a name is ever filled again. `clean` cuts control characters and everything after 24 letters (then "…"); an empty name is "a certain labourer". The first letter of the line is made large.
  - `what`: `built`, `removed`, `lost`: "the " + `BUILDINGS[type].name.to_lower()`; `rank`: `PROPHECIES[level].title`; `research`: `TECHS[id].name`; `raid*`: "the men of " + `HOUSES[house].name` (`raid_won` and `raid_lost` take the house of the last `raid`); `sold`: `Data.fmt(sum)`; `giant_lost`: "the " + sub; `ate`: `Data.FRUIT.curses[data[1]].name`; `plague`: the name of `data[-1]` in that feature's table, the text itself as long as there is none; `named`, `friend_sold`, `called`, `smote`, `belled`: `{other} = clean(data[-1])`.
  - The log holds one entry per `[key, who]`: `{key, who, data, n, sum, t}`. `joined` counts only for a name not yet in `met`. Score at dusk = `weight × (1.5 if who != "") × (1 + 0.1 × min(n - 1, 10))`; per key only the best entry; keys with `day - told[key] < again` are left out; ties go to the earlier one. The best four are put in order of `t`.
  - The dice are `RandomNumberGenerator` with `seed = hash([s.seed, day, key])`, never `s.rng`: a chronicle must not change what happens in the world.
  - Causes: on `removed` of a type of kind `belt`, `splitter` or `sorter` remember `[time, who, active_ids().size()]`; `second()` compares for 60 s: from 4 or more down to half or fewer makes `starved` once and takes back the `removed` entry. `eaten` within 180 s after a `horn` makes `horn_eaten` and takes back both.
  - Dusk is when `clock` passes 0.75 (`tick` compares with the last clock). A day runs from dusk to dusk. A happening in `GREAT` also sends `page [key, line, day]` at once; the line is the same `say` gives at dusk. `bed` or any jump of the clock past 0.75 counts as passing it.
- [ ] **Step 4: Run** `tests/run.sh`, `tests/balance.sh`: pass, table unchanged. Commit "The chronicle remembers".

### Task 3: The scapegoat

**Files:**
- Create: `scripts/sim/parts/scapegoat.gd`, `scripts/client/features/scapegoat.gd`, `scripts/client/crowns.gd`, `assets/models/horns.glb` (by `tools/blender/eden.py horns`), `assets/audio/bleat.ogg`
- Modify: `scripts/sim/sim.gd`: `_enemy` (choice of a target), top of `hurt_player`, `dmg` in `_player_attack`, `PARTS.scapegoat`; `scripts/client/ents.gd` `cut` (same factor on `dmg`); `scripts/client/world.gd` (`FEATURES.scapegoat`); `scripts/data.gd` (`GOAT`); `tools/blender/eden.py`; `tools/audio/synth.py`
- Test: `tests/unit.gd` (`test_disaster`, `test_goat`)

**Interfaces:**
- Consumes: part `votes` (`ask`, `drop`), part `chronicles` (`tell`), `P.fair`, `rules.pranks`.
- Produces:
  - `Data.GOAT := {lost = 8, within = 120.0, vote = 30.0, time = 3600.0, near = 45.0, ward = 0.75, might = 1.25}`
  - Part `scapegoat`: `goat := ""` (name), `left := 0.0`, `prey(at: Vector2) -> Sim.P` (or null), `ward(p: Sim.P) -> float`, `might(p: Sim.P) -> float`; `state()` = `{goat, left}` only while somebody wears horns; `keep()` = `{goat, left}`
  - `class_name Crowns extends Node3D`: `Crowns.new(w: World, model: String)`, `wear(ids: Array)`, `step()`: one MultiMesh of 8 on the head joint, for horns here and the wreath of the Sabbath

- [ ] **Step 1: Write the failing tests.**
  - `test_disaster`: two fair players: `happen("raid_lost")` opens one vote "Who shall bear it?" with options `["A", "B", "Nobody"]`, 30 s, silent = 2; 7 `lost` within 120 s open none, the 8th does, 8 spread over 121 s do not; `giant_lost` does; `raid_lost` + 8 `lost` in one tick open one; none with one player, with `rules.pranks = false`, or with fewer than two fair players there; an opted out player is neither option nor voter; `rule ["pranks", false]` during the vote drops it.
  - `test_goat`: A by 2 of 3 voices: `goat == "A"`; tie and "Nobody" give `""`; option of a player who left meanwhile is void. With A at 40 m and B at 5 m from a raider, `_enemy` goes for A; at 46 m for B; A in a vehicle or fallen: B. `hurt_player` of 40 takes 30 from A and 40 from B; a light blow of A takes 1.25 times that of B. `_end_raid(true)` and `(false)` with A up: goat gone, `vindicated` told; A fallen or away: goat gone, nothing told. Horns end after 3600 s, at once when A opts out or the rule goes off. No second vote while somebody wears horns. Saved and opened: still A, same time left. Leaving and coming back under the same name: still A.
- [ ] **Step 2: See them fail, implement, see them pass.** A disaster clears the list of `lost` and is ignored while a vote is open or a goat exists. The raid that ends next is the one that counts, also one already under way. In `_enemy` the goat wins before all other targets: `var q := goat_part.prey(e.pos)` first, then the usual choice. Everything goes by name, so a new peer id changes nothing.
- [ ] **Step 3: Horns and sound.** `horns` in `eden.py`: a ram's pair, one full turn outwards, 0.34 m across, ridged by 9 rings, `stem` to pale tips, held by a thin coral cord: honest and a little too large, funny from behind and dignified from the front. `python tools/blender/eden.py horns`, look with `tools/look.sh OUT.png horns`. `bleat` in `synth.py` (`breathe` with a 7 Hz shake, D4, 0.7 s), `python tools/audio/synth.py bleat`: once when they are put on, once as they fall (pitch 0.8).
- [ ] **Step 4: Client.** `Crowns.step` sets each transform from `figs.nat.joint(fig, 2)` after `World._process` has updated the figures (if `Feature.step` runs earlier, move that call behind `figs.update`). Own horns are hidden while `player.inside()`; you see two tips at the upper edge of the picture instead: the same model fixed to the camera at `(0, 0.13, -0.16)`, scale 0.6. When they fall, one pair drops as a body on an arc of 0.8 s, lies 6 s and fades. Prompt and name plate say nothing more: horns are the message. `EntView.cut` multiplies by the same `might`, so a blow you see is the blow that counts.
- [ ] **Step 5: Run** `tests/run.sh`, `tests/raid.sh`, `tests/defence.sh`: pass, defence table unchanged. Commit "The scapegoat".

### Task 4: Reading aloud, the window and illuminated pages

**Files:**
- Create: `scripts/client/features/chronicles.gd`, `scripts/client/leaf.gd` (one page), `tools/art/page.py`, `assets/textures/page.png`, `assets/audio/vesper.ogg`
- Modify: `scripts/client/world.gd` (`FEATURES.chronicles`), `scripts/client/director.gd` (shots `chronicle`, `leaf`, `horns`), `tools/audio/synth.py`, `tools/lint_text.py` only if a new `UI.caps` is needed (it is not planned)
- Test: `tests/unit.gd` (`test_leaf`), `tests/frames.sh`

**Interfaces:**
- Consumes: messages `chronicle`, `page`; `hello.days`.
- Produces: `class_name Leaf extends Control` (1600 by 2000, drawn at any scale): `Leaf.new(pic: Texture2D, line: String, day: int)`, `static Leaf.write(img: Image, path: String) -> Error` (brings any image to 1600×2000 RGB8 and saves PNG), `static Leaf.file(day: int, key: String) -> String` = `user://pages/day-009-worm_slain-153012.png` (time of the clock on the wall at the end)

- [ ] **Step 1: Write the failing test** `test_leaf`: `Leaf.write` of a 320×200 image into a folder that does not exist yet returns OK, and `Image.load_from_file` gives 1600×2000; `Leaf.file(9, "worm_slain")` begins with `user://pages/day-009-worm_slain-`; a key with `/` or `..` in it leaves neither in the name; the feature keeps 12 of 14 pages, newest first. See it fail, implement, see it pass.
- [ ] **Step 2: Reading.** Lines wait in a queue, 5 s each (0.6 s in and out), centred 170 px above the lower edge, at most 900 wide, `UI.title` letters 26 in `UI.BONE` with the pale edge used for letters straight on the garden, no plate. `vesper` with each line: one low bell, D2 with its fifth, 4 s, `python tools/audio/synth.py vesper`. Nothing is read over a `big()` message or while a window is open: it waits. It does not take part in `Settings.guide`.
- [ ] **Step 3: The window.** `page()` = `["chronicles", "Chronicles"]`, so it stands in the pause list below Deeds. 1040×640 like the others: left 620 wide the days, newest first, each `UI.title` "The ninth day" 20 and its lines 16; right the pages, two in a row, each a `Leaf` at scale 0.12 with the button "Keep". Clicking one shows it at the height of the window, a click or B closes it. No pages yet: "Great moments are painted here and stay until you close the game." No days yet: "The first evening is yet to come."
- [ ] **Step 4: The picture**, read as `CoatEye` of feature 03 does, only larger. A `SubViewport` of 1320×990 (made in `warm`) holds a `TextureRect` with the root viewport's texture, cut to 4:3 round the middle: the card does the resizing. On `page`: wait 0.35 s (the moment stands then), hide `hud.root` and the reading for one frame; in the next frame show them again and draw the small viewport with `UPDATE_ONCE`, which now sees the frame without gauges; a paper-coloured flash (alpha 0.35 to 0 in 0.25 s) hides the blink. Then `RenderingDevice.texture_get_data_async` on its texture; the callback hands the bytes to `WorkerThreadPool` (to RGB8), and the main thread only makes the `ImageTexture`. No rendering device: no page, no error. One picture at a time, at most 3 wait, equal `[key, day]` within 10 s are one.
- [ ] **Step 5: The frame.** `tools/art/page.py` paints `page.png` (1600×2000, RGBA): warm vellum with fibre, a border 100 wide of vine, lily and pomegranate with dots of gold, plum outlines of uneven width, a clear window at (140, 170) of 1320×990, a gilded square at (140, 1230) of 300 for the drop capital. No figure, no face. `Leaf` puts the first letter there in Grenze Gotisch 300 plum on gold, the rest of the line at (470, 1230), 990 wide, 64 high, more lines below the capital use the full width, and "the ninth day" small at the foot. A line too long for the space steps down to 52, then 44. Record nothing in `docs/ASSETS.md`: it is all code.
- [ ] **Step 6: Keep.** A `SubViewport` of 1600×2000 (made in `warm`, `UPDATE_ONCE`) draws the `Leaf`, the same asynchronous read fetches it, `Leaf.write` runs on the pool. The button turns to "Kept" and a toast names the folder (`ProjectSettings.globalize_path`). A failed write: toast "This page could not be written" in "bad", the button stays.
- [ ] **Step 7: Look and measure.** Shots `chronicle` (window with 5 days and 3 pages), `leaf` (one page large), `horns` (three people, one with horns, front and back, and the vote panel): `tools/shot.sh OUT 1600x900 chronicle leaf horns`. Letters must not touch the border with the longest wording. `tests/frames.sh` with a page every 10 s: no frame more than 4 ms over the run without. Commit "Illuminated pages".

### Task 5: Together, and the papers

**Files:**
- Create: `tests/crew/goat.gd`
- Modify: `docs/GAME_DESIGN.md`, `docs/NETWORKING.md` (messages), `docs/ARCHITECTURE.md` (how a feature asks for a vote and adds a verse), `README.md` (keys), `tests/unit.gd` (`Pad` test if it lists actions)

- [ ] **Step 1: Scene** `tests/crew/goat.gd`, both parts: the host calls `sim._end_raid(false)` on a staged raid; both wait for the panel; the guest presses `KEY_1` and sees its weapon unchanged, then `KEY_2` changes the weapon; the host votes the same name; `b.until` both clients show horns on that player within 3 s; the host sets the clock to 0.7499 and both read the same lines; `sim.happen("rank", …)` leaves no error on a headless client. Run `tests/crew.sh goat` three times.
- [ ] **Step 2: Run** `tools/check.sh`, `tests/run.sh`, `tests/net.sh`, `tests/saves.sh`, `tests/pad.sh`, `tests/title.sh` (the title world must not read or ask).
- [ ] **Step 3: Docs.** GAME_DESIGN: four lines under a heading "The chronicle and the goat". README: 1 to 9 vote, View + B. ARCHITECTURE: "New happening: a row in `Verses.ROWS`, `test_verses` asks for it." Commit.

## Departures from the spec

- Names of happenings of features built later (`friend_sold`, `named`, `called`, `swallowed`, `freed`, `plague`, `flood`, `rested`, `game`) are fixed here, because the verses need them. A feature that uses another name renames the row, the test finds it.
- "A bite and a curse" is the one happening `ate` of feature 01 with both names, not two joined by time.
- The panel gives digits back to the weapons after your first vote. Changing your mind needs the pointer (any window open) or the controller. Otherwise a vote in a fight would take the sword away for 30 s.
- The gauges are hidden for one frame, covered by a pale flash. A second picture without them would cost a whole second render, far over 4 ms.
