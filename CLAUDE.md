# Industrial Messiah

The industrialization of paradise: an automation sandbox in a painted Garden of Eden. Godot 4.8, GDScript for rules and UI, Rust (GDExtension) for anything per tile, cell, texel or joint. 1 to 8 players. The host keeps the shared world, each player's own machine decides what that player does.

## Commands

```bash
tools/build_native.sh          # build the Rust core. Needed once after cloning and after any change in native/src
tools/ci/mac_core.sh          # link it for the Mac as CI does, 2 to 3 minutes. Before pushing Rust with new maths or new calls to the system (files, processes): an "undefined symbol" goes into tools/ci/mac_symbols.txt
godot --headless --path . --import   # run twice on a fresh clone: first registers native classes, then uses them
tools/ready.sh                 # after adding a shader or kind of material: writes shaders/ready/, so that exports carry it compiled. 1 minute
tools/check.sh                 # parse every script, plus lints for the dangling else trap, lines that go past the log, `_` names used from other files, redundant on-screen text and dead pointers into the docs. ~2 s. Run after every edit. A GDScript warning is an error, set in `project.godot`, see "Traps"
tests/all.sh [suite ...]       # everything below that needs neither Windows nor a Mac, side by side, or some by name. With --mine those that CI will run for your branch: before every pull request, see "Pull requests"
cargo clippy --manifest-path native/Cargo.toml --release --locked --all-targets -- -D warnings  # after a change in native/src. What is allowed everywhere: native/Cargo.toml
cargo fmt --manifest-path native/Cargo.toml   # writes native/src as native/rustfmt.toml says, which the suite `rust` of tests/all.sh checks
ruff check                     # after a change to a Python script. Only mistakes, not style: ruff.toml
shellcheck -S warning $(git ls-files '*.sh')   # after a change to a shell script
tools/wiki.sh                 # after a change to a number, name or rule: writes the tables in docs/wiki, finds dead links and rules that no page tells of. 2 s. tools/check.sh only checks
tests/run.sh [test_name ...]   # all unit tests on all cores, about a minute. The game's rules: tests/rules/. What needs a world, windows, settings or the network: tests/view/. A new test goes into the file of its topic there, a new file there is found by itself
tests/balance.sh               # by hand only, never needed for a merge: a bot plays the campaign for one person and groups of 2, 4 and 8 and says how long it takes. No length is wrong
tests/balance.sh covenants     # the second garden with each covenant, alone and as four, compared with the others. `all`: every order of the fruit
tests/defence.sh [all]          # raids on a base nobody is at: automatic defence must hold. all: the whole table
tests/opening.sh [seed]        # a bot plays the opening through the real client: keys, mouse aim, build ghosts, windows
tests/tow.sh [seed ...]        # out to the lost harvester and home with it on the cable, on several worlds
tests/pad.sh                   # the same with a made-up controller, from the main menu through every window
tests/ui.sh                    # opens every window without a screen, in seven sizes: nothing cut off, no letters over each other
tests/title.sh                 # the menu: no world behind it, your likeness on its own stage, a newer version, into a game and back
tests/leviathan.sh             # both giants: a whole round through the real client, then host and client must see it in the same place
tests/raid.sh                  # two bots alone against raids. The one that only swings wins the first and loses most from rank 5 on, the one that guards and parries wins 4 of 5. 2 minutes. `all`: every rank, judged strictly, 6 minutes: after a change to raids, raiders or blades. RANKS, WHO, HOUSES, TRIES, JOBS
tests/play.sh [seed]           # a bot follows the guide from an empty base to calling a worm. Run after touching progression
tests/server.sh                # a server rests while nobody is on it and goes on where it stopped
tests/password.sh              # who does not know the password stays out, and it never crosses the network
tests/net.sh [clients]         # dedicated server + 8 clients on a bad line, compares everyone's world. FULL=1 for a world late in the game, KBIT=256 for narrow lines
tests/crew.sh [scene ...]      # two real clients play the scenes in tests/crew/ together, in simulated time: all of them take 7 minutes on four cores, SHARE=1/2 takes every other one. LAG=75 for a bad line, on the wall. New scene: see tests/crew_bot.gd
tests/hostile.sh               # what a hostile guest can send to a host and a hostile host to a guest: 420,000 messages, always the same. Nobody's game ends, nothing impossible stays in the world. 1 minute. SEEDS=7 for others
tests/flood.sh                 # four crews let it rain and go over into the next garden: on a bad line, with one killed and one late, on a server, alone. One host is killed on the way. RUNS="crew" picks some
tests/online.sh [scene ...]     # worlds online: real games against a stand-in for the site and its crossing. Sign in, codes, hosts who leave, crash or freeze, ships between two gardens. JOBS=1 LOUD=1
tests/voice.sh                 # five games talking on a bad line, one of them floods the host
tests/feel.sh                  # response times and smoothness on a bad line, what a player notices
tests/frames.sh                # finds hitches: slowest frames over a huge base and what caused them
tests/blink.sh OUT hub faces    # finds spots that blink dark or break, see docs/RENDERING.md
tests/dye.sh                   # the dye reads exactly the pixels in the middle of the window, at every size. Needs a screen or xvfb
tests/one.sh GAME.exe          # the Windows build as one single file starts with nothing beside it. On Linux with RUN=wine
tests/update.sh BUILD          # an exported build updates itself from a stand-in for GitHub: line cut, wrong file, second game, folder that cannot be written
tests/saves.sh                 # kills a server while it writes, fills its disk, takes files away. No world may be lost
tests/metal.sh                 # the stand-in for Apple's shader compiler that makes Mac builds quick
tools/published.sh 1.2.3       # after a release, in a pull request of its own: writes tests/data/published.json and a world of that version
tests/number.sh                # which number a build gets, and what goes to the Releases page under it
tests/discord.sh               # the Discord status in every situation, with real games and a stand-in for the app
tools/shot.sh OUT 960x540 hub sand worm2 fight   # staged screenshots, works on software Vulkan. EXTRA="--set-rt 3" adds flags
```

Look at a screenshot after any visual change. `--shot eyes` shows every first person tool and blow, `ride` and `drum` the serpent camera and the ram's horn, `duel` a whole fight in pictures, `readout` what is said of machines you look at, `grove` and `river` the wind and the water, `seasons` the garden in each time of the year, `stream` somebody wading, `along` friends on everything that takes them, `village` the deck of the Behemoth, `tower` the Tower of Babel from its foot to heaven, `mirror` the screen where you choose your looks. `tools/strip.sh OUT.png ACT WHO` lays one movement out as a strip. `tools/look.sh OUT.png NAME` shows one model, `tools/looks.sh` everything a pilgrim can wear. Do not judge a shader or model from code.

## Where things are

| Path | What |
|---|---|
| `scripts/data/` | Every number and name in the game, one file for each subject. All of it is read as `Data.X`, and a file knows only those before it. Start here |
| `scripts/sim/` | The rules. No nodes, no rendering, no input. Runs on the server |
| `scripts/sim/sim.gd`, `scripts/sim/core/` | `Sim`, the world: its state, `request`, `tick`, joining, saving. The rules by subject in `core`, reached as `s.market.sell(...)`. Read "Simulation and client" in `docs/architecture/simulation.md` |
| `scripts/sim/parts/`, `scripts/client/features/` | Every larger feature on its own: its rules in a `Part`, what is seen of it in a `Feature`, by the same name. Read "Parts and features" in `docs/architecture/parts.md` |
| `scripts/sim/pattern.gd`, `scripts/sim/deck.gd` | What is carved into a tablet, and the back of the Behemoth with what is built there |
| `scripts/verses.gd` | What the chronicle says. A new happening gets a row here |
| `scripts/news/`, `scripts/news.gd` | What each version brought, one file for each piece of news, and up to 0.6.3 in the script. Shown once after an update, and under *What's new* in the menu |
| `scripts/wiki.gd`, `scripts/client/wiki_view.gd`, `addons/wiki/` | The wiki inside the game: pages read from `docs/wiki`, search, which page F4 opens. Read "The wiki in the game" in `docs/architecture/wiki.md` |
| `scripts/net.gd`, `scripts/invite.gd` | Transport, LAN discovery, addresses for friends |
| `scripts/online.gd`, `scripts/account.gd`, `scripts/crossing_line.gd`, `scripts/errand.gd` | Worlds that live on RMH Studios and pass from host to host, signing in there, the way through the site's crossing, one request. Read "Online worlds" in `docs/networking/online.md`. The site's side: `docs/hosted-worlds.md` in its repo |
| `scripts/sim/passing.gd` | What goes along when another machine takes over a world that people are in |
| `scripts/core.gd`, `tools/ci/pck.py one` | Windows as one single exe: the Rust core inside it, and how it gets onto the disk |
| `scripts/update.gd` | The game updates itself: asks GitHub, loads, unpacks. `scripts/core.gd` swaps at the next start. `scripts/pieces.gd`: only what is new is loaded. Read "Updates" in `docs/architecture/updates.md` |
| `scripts/sim/parts/harbour.gd`, `scripts/ships.gd` | Ships that trade goods with the gardens of friends, and who speaks of them with the site. Read "Ships between gardens" in `docs/networking/ships.md` first. The site's side: `docs/harbours.md` in its repo |
| `scripts/cloud.gd` | The player's own worlds on their account, so that they go on with them on any computer. Read "Worlds on the account" in `docs/networking/cloud.md` first |
| `scripts/note.gd` | The log: one function for every line. Read "Logs and errors" below |
| `scripts/saves.gd` | Saves, their copies, which one to open. Read "Saves" in `docs/architecture/saves.md` before changing what is saved |
| `scripts/sim/older.gd` | Brings a save of any published version to today's layout, before anything reads it |
| `scripts/client/` | Everything visible. `world.gd` routes server messages to views |
| `staging/` | What is not the game: `stage.gd` (`Stage`) builds showcase situations, for pictures, tests and `--rich --flood --giants --full`, and `director.gd` (`Director`) takes the picture of `--shot NAME`. New picture: a function in the file of its subject in `staging/scenes/` and a row in that file's `serves()`, see `staging/scene.gd`. `scenes/` is not in exported games, so what the finished game takes (`fight`, `bench`) stays in `director.gd`. The game's scripts load both by path and only when a flag asks, see `_staging` in `scripts/client/main.gd` |
| `native/src/gait.rs`, `PlayerWalk.physics` | How feet, momentum and slopes make a speed: hops, slides, dashes, ramps, walls. Numbers in `Data.GAIT`, tests in `tests/view/gait.gd`. Read "Swift feet" in `docs/architecture/movement.md` |
| `scripts/client/player.gd`, `scripts/client/player/` | Your own body: `Player`, and one part for each subject of it (`walk`, `climb`, `swim`, `blade`, `camera` and so on). What is about the player as a whole stays in `player.gd` |
| `scripts/client/windows/` | One file for each window of the HUD, a `Page`. New window: a file here and a row in `HUD.WINDOWS`. What lies over the picture and the handling of windows stay in `hud.gd` |
| `scripts/client/solid.gd`, `native/src/solid.rs` | Where bodies and the camera meet buildings: shapes made from the models. What counts as leaf or cloth: `Data.SOFT`. See "Buildings are solid where their models are" in `docs/architecture/solid-buildings.md` |
| `scripts/client/keys.gd`, `scripts/client/keys_page.gd` | `Binds`: every key by the name of its action, and the page where players choose their own. New key: one row in `ACTIONS`, never a `KEY_` in the game's code. Read "A key for the game itself" in `docs/architecture/keys.md` |
| `scripts/client/pad.gd` | Controllers: which device is in use, what each button does (`MAP`), the highlight in menus. New action: add it to `MAP` and to `command` in `player/deeds.gd` or `hud.gd`. For a feature: one row in `EXTRA`. New window: `hud.pad_root` already covers it. Write hints with `UI.Keys` and `{action}` |
| `scripts/console.gd`, `scripts/cvars.gd`, `scripts/con_commands.gd`, `scripts/sim/parts/dev.gd` | The developer console: its window and keys, its language, what it does on this machine, what the host lets it do. Read "The console" in `docs/architecture/console.md` before adding a command |
| `scripts/client/voice.gd`, `scripts/talk.gd` | Voice chat and the tongue of angels. The sound itself is `native/src/voice.rs` and `tongue.rs`. See "Voices" in `docs/networking/voices.md` |
| `scripts/rt/` | Hardware ray tracing. GLSL lives in `.txt` files. On a Mac `mac_rays.metal` traces, a copy to keep in step |
| `native/src/` | Rust: terrain, spice, factory, belts, ground, figures, `strokes` (sword paths), `tempo` (time in a fight), cloth, `garden` (plants, flow of water), `leaves` (loose ones), `water` (what bodies do to it), `rails` (tracks and chariots), `land` (what lives and withers), `herd` (beasts), `crowd` (pilgrims), `track` (how others move), `faults` (a panic is an error and not the end), worms, vehicles, `install` (locks and names while an update takes over), rays on a Mac |
| `shaders/` | Godot shaders. `surf.gdshaderinc` is shared by all solid surfaces, `post.gdshader` paints the finished picture |
| `scripts/client/daubs.gd`, `shaders/daubs.glsl` | Paint texture *Screen*: keeps every dab on its place in the world. See "The painter" in `docs/RENDERING.md` |
| `scripts/client/levels.gd`, `native/src/levels.rs`, `shaders/levels.gdshaderinc` | How plants get plainer with the distance, piece by piece. Nothing may swap or shrink before one's eyes. Read "Levels of detail" in `docs/RENDERING.md`, and look with `tools/levels.sh` |
| `assets/models/`, `scripts/models.gd` | Models lie in folders by what they are (`buildings`, `vehicles`, `beasts` ...) and code names them by name alone, through `Models`. Names are unique across those folders. The `.import` of a new building or trim needs `tools/shade_import.gd` as its import script |
| `scripts/look.gd`, `scripts/client/likeness.gd` | What a pilgrim looks like, and the screen to choose it. Read "Your likeness" in `docs/art/people.md` before adding hair or raiment |
| `tools/blender/models.py`, `eden.py`, `people.py`, `wear.py` | All models as code: buildings, creatures and plants, people, what people wear. `tools/audio/synth.py` sound effects, `tools/audio/music.py` the music, `tools/art/` textures |
| `tests/crew/`, `tests/data/` | Scenes for two real clients, and worlds as older versions left them |
| `docs/` | Read the one for the area you touch, `docs/README.md` says which. `docs/ARCHITECTURE.md` first |
| `docs/TEXT.md` | How words on screen are written, and which word we use for what |
| `docs/wiki/` | The wiki for players, one page for each part of the game. Read "The wiki" below |

## Names in code and names on screen

The game used to be set in a desert. Ids, message names and saves keep the old words, so old worlds still load. Players only ever read the new ones. Never put an old word on screen.

| In code | On screen |
|---|---|
| `spice`, `raw_spice`, `refined` | manna |
| `sand` (terrain, views) | the ground, grass. The item is white sand |
| `worm`, `worm_pen`, `old` | serpent, serpent basket, the old serpent |
| `thumper`, `drum` | ram's horn |
| `hooks` | shepherd's crook |
| `thopter` | wheel of eyes |
| `dove`, `eagle`, `nest` (part `wings`) | silver dove, great eagle, nest. Never "ornithopter", and never only "dove": that is a beast players name |
| `carryall`, `dock` | seraph, seraph perch |
| `airlifter`, `lifter` | cherub, which carries the giants |
| `orbital`, `seller` | Tower of Babel |
| `tarshish` (model), tech `ships` | ship, Ships of Tarshish |
| `shield` | halo |
| `blade3` | flaming sword |
| `windtrap`, `turbine`, `solar` | dew lily, wind flower, great sunflower |
| `generator`, `reactor` | burning bush, pillar of fire |
| `turret`, `harpoon`, `repair` | watching eye, great bow, balm of Gilead |
| `silo`, `sandpump`, `catapult` | granary, whelk pump, palm catapult |
| `bile`, `tooth` | serpent gall, serpent scale |
| `garage` | Ark, where harvesters come from |
| `ark`, `hatch` (part `flood`) | gopher ark, always both words |
| `track`, `beacon`, `stop` | golden track, signal lamp, chariot stop |
| `deck` (part `village`) | the back of the Behemoth |
| `crowd`, part `multitude` | pilgrims |
| `sabbath`, `games` | the seventh day, the day of rest |
| `erg`, `deep` | field, deep grass |
| `solaris`, money | talents |

## Rules

1. **Rules live in `Sim`, clients only ask.** Add an action to `Sim.request`, tell clients with `emit`. Shared state changes only there. `sim` never names anything of the client, which `tools/lint_layers.py` checks. A name with a leading `_` is for its own file and those that extend it: in `scripts/` nobody else reaches for one, not by a string either, which `tools/lint_private.py` checks. What others need is named without it. That every request the client sends is looked for in `sim` or `net.gd`, and every message of the rules in the client, `tools/lint_names.py` checks: both are plain strings, and a mistyped one does nothing.
2. **Nothing a player does waits for the line.** Co-op, so the client is trusted: it moves, hits, dodges, drives and rides by itself, and `Guess` shows the result of requests at once. Others' movement goes through `NativeTrack`. See `docs/networking/trust.md`.
3. **Numbers go in `scripts/data/`.**
4. **What runs every frame or over many things is Rust or a shader.** Physics, cloth, animation, worms, belts, sand. GDScript is for rules, menus and glue, where Rust gains nothing. Measure with `tests/frames.sh` before and after a move. See `docs/PERFORMANCE.md`.
5. **Nothing for the first time during play.** Models, shaders, windows and pools are made behind the loading cover, see `Warm` and `docs/PERFORMANCE.md`.
6. **One MultiMesh, not many nodes.** Repeated machines, belts, rocks and people never get their own node.
7. **UI is built only from `UI` helpers** in `scripts/client/ui.gd`. No raw colours or fonts elsewhere.
8. **No redundant text.** No small label above a title (eyebrow), and no line that repeats what a name, icon, number or control already shows. A description is optional and `""` is the normal value. Write one only for what a player could not guess: a cost, a limit, a side effect, a unit, a place. Full rule with examples: `docs/art/interface.md`, "Words on screen". `tools/lint_text.py` checks it.
9. **New option?** Add one row to `Settings.DEFS`. The settings page builds itself. Leave its help empty unless rule 8 calls for one.
10. **Eden, never Dune.** Names and quotes come from scripture in King James wording, or are plain words. Nothing from desert novels or films. God is never shown, and nobody says who the messiah is.
11. **Record every outside asset** in `docs/ASSETS.md`. CC0, OFL or a font licence that is as free.
12. **Changed messages or saves need no new version.** Raise `Net.WIRE` by one when network messages change without a new part. For saves and `Sim.FORMAT`, see "Saves".
13. **A higher number is a release.** Whatever is merged into `main` replaces the pre-release *Latest build from main*, whose tag is `main-` and the commit, for people who want to try it early. Everybody else gets it once the number in `VERSION` is raised, the only place that holds it (`Data.VERSION` reads it from there): that merge is published under the number and every player's game goes over to it by itself, see "Updates" in `docs/architecture/updates.md`. Raise it only when the maintainer asks for a release, by the last part if they name no number, and in a pull request that does nothing else, see "Releases". Main has to work at any time all the same. Anything players should hear of gets a file of its own, `scripts/news/what-it-is-about.txt`, in words for players: its name on the first line, and below it what they could not guess from that, if there is anything. The same text is the list of changes on the Releases page, so it is short and factual: what changed, where it is, how to use it. No imagery, no verse, no jokes. No list has to be touched, so no two features conflict. A release touches none of them: each build sorts them by the versions that are out (`tools/ci/news.py`), and the menu shows what is new once after the update. The text can still be mended once it is out, but leave the file its name.
14. **The wiki is part of every change.** Whatever a player can see, do or run into is in `docs/wiki`, and the pages change in the same commit as the game. A change that leaves them wrong or incomplete is not finished. See "The wiki".

15. **Lists that many add to have one entry on each line**, by the alphabet: `TOP` in `data/bodies.gd`, `NOT_ALONE` and `TABLET_NOT` in `data/building.gd`, `OWN` in `staging/director.gd` and `UI_OF` in `staging/scenes/ui_windows.gd`. Put yours in its place, never at the end: two features that both add there would conflict. The same goes for any list you see growing with every feature, and where the order matters, as in `UI_WINDOWS`, put yours beside what it belongs to.

## Code standards

What is in brackets checks it, and `tools/check.sh` runs all of it. The last two have their commands at the top. A rule that turns out wrong is changed here and in its check, in the same commit.

- **One statement on each line, 120 columns at most** (`lint_style.py`, for the folders in its `DONE`). `tools/format.py FILE` does it. A comment stands above what it speaks of.
- **Names are words.** `building`, not `b`. Short ones only for what lives three lines: `i`, `x`, `dt`. Call a thing what it is called elsewhere, see "Names in code and names on screen".
- **Every variable has a type**, by `:=` or written out where the value does not tell it. Without one a wrong name is only found while playing.
- **No warnings.** Godot's are errors, set in `project.godot`. An `@warning_ignore` stands on the one line that needs it, never over a file.
- **Dependencies go one way**: `data` ← `sim` ← `client` ← `staging` and `tests`. Nothing in the game knows the staging (`lint_layers.py`).
- **A leading `_` is private** to the file and those that extend it (`lint_private.py`).
- **Parts and features ask each other through `sim.parts.NAME` and `w.feature("NAME")`**, and what they ask for has to be there (`lint_ties.py`). To tell many, `emit` or a signal, never a list of who wants to know.
- **Requests and messages are spoken by both sides** (`lint_names.py`), and a change of what goes over the line is written down with `tools/lint_wire.py --write`.
- **Rows that go over the line are read by name**: `row[Rows.Pin.ID]`, never `row[0]`. A new field goes at the end of its enum in `scripts/rows.gd`.
- **Numbers that decide how the game plays go in `scripts/data/`**, by what they are about. A number of one drawing or one sum may stand where it is used, with a name if it stands there twice.
- **One file, one subject.** Past about 600 lines look for the second subject and move it out, as `sim/core/` and `client/player/` do.
- **No dead code and no second copy.** What nobody calls goes. What two need gets one place.
- **No `TODO`.** Do it, or write it into an issue.
- **Tests stand by topic** in `tests/rules/` and `tests/view/` (`lint_tests.py` sees that each is run).
- **Rust** passes `cargo fmt --check` and `cargo clippy` without a warning.
- **Python** passes `ruff check`, shell scripts `shellcheck`.

## Security

People play with strangers, so whatever comes off the line, out of a file or from the site may have been made to do harm.

- **Check it where it comes in, once.** Every number finite and in range, every size against a largest one that stands in the code, every key and index looked up before it is used. What is wrong is left out without a word. `Wire.sane` has done the numbers and places of a request before `Sim.request` hands it on: a new kind of value is named there.
- **Trusted is where a player is and what they hit, and nothing more.** What it costs and whether it may be is for the host to say.
- **Rust never indexes with a number from outside.** `get`, `chunks_exact`, `rem_euclid`. Sizes are checked before room is made.
- **Nothing that runs is ever unpacked.** `bytes_to_var`, never `bytes_to_var_with_objects`. No `load()` of a path and no `Expression` from a message, a save or the site.
- **No secret in the repository, in a log or in the arguments of a command.** Passes lie in files only their owner can read.
- **A host is a stranger too.** `Settings.me` goes to nobody. Tell a host nothing that it could use with another host or the site, see "Who is who" in `docs/networking/joining.md`.
- **A fault in the Rust core ends one call, not the game.** That is the last net, not a check: see `native/src/faults.rs`.
- **A new request** is tried by `tests/hostile.sh` by itself. **New bytes that are read** get a row in its `host`.
- A hole is told in private, see `SECURITY.md`, and its mend brings the test that finds it.

## The wiki

`docs/wiki/README.md` lists all pages. It must always be **up to date**, **complete** (every mechanic, item, key, window and option) and **concise**. For every change to the game:

1. **Find the pages.** The first line of each names what it was written from: `<!-- from: scripts/sim/parts/fruit.gd Data.FRUIT -->`. Search `docs/wiki` for the file, the constant, the old number and the name on screen. One rule is often told on several pages.
2. **Correct the text** after the code, not after memory or a design document. Take out what no longer holds. A removed feature leaves no trace.
3. **New feature or part?** It gets a page, or a section where a player would look for it. A new page gets a `from` line, a row in `docs/wiki/README.md`, and links from and to the pages near it. A new building, window or creature also gets a row in `scripts/wiki.gd`, so that F4 finds its page in the game.
4. **Never write down by hand what `Data` lists.** Tables between `<!-- data:NAME -->` and `<!-- /data -->` come out of `tools/wiki.gd`. A new kind of list gets a function there.
5. **Looks different now?** Take its picture again with `tools/shot.sh`, 1280x720, as JPEG under 250 KB in `docs/wiki/img`, and look at it. A picture is there to explain something, and its alt text says what is seen.
6. **Run `tools/wiki.sh`** and commit what it writes. `tools/check.sh` fails on old tables, dead links, pages without a way to them, unused pictures, and on parts and constants of `Data` that no page names. Only what no player can notice goes into `SKIP` in `tools/lint_wiki.py`. The check cannot read: whether the words are true is up to you.

The [wiki on GitHub](https://github.com/rmhstudios/industrial-messiah/wiki) is a copy: `.github/workflows/wiki.yml` writes it anew from `docs/wiki` after every merge that touches a page. Never edit it over there, the next copy writes over it.

How it is written: what to do or know comes first. Second person, short sentences, words as they stand on screen, tables for what one looks up. Every sentence is of use to a player: no history, no code, no praise. What the game keeps secret goes under `<details>` with a warning.

## Saves

- **Every version ever published must open**, and nothing is lost without a word.
- **What is saved is never trusted.** Each new key gets its check in `SimSaveClean.cleaned`, or in the part's `take`.
- **Raise `Sim.FORMAT`** for a new building or a save laid out anew, once for each published version (`tools/check.sh` looks). The translation of the old layout is one step in `scripts/sim/older.gd`.
- **Never remove or rename an id of `data.gd` that saves hold** without naming it in `Older`.
- **Files the game writes** go through `Saves` or `Saves.put`, never straight through `FileAccess`.
- **Whatever is stored by a player's name** implements `Part.renamed`.
- **After each release**, `tools/published.sh VERSION` in a pull request of its own.

## Text

`docs/TEXT.md` says how words on screen are written, with one word for each thing. Read it before you write or change any.

- **Plain English for what a player has to understand or act on.** King James wording belongs in the chronicle, riddles, dreams, mottos, commandments, and the names of ranks and deeds.
- **Warnings and errors say what to do.** Too little of a good says of which, and how much.
- **Whole sentences with gaps, never glued together,** and nothing is decided by what a text says: both make translation impossible.
- `tools/lint_text.py` checks what can be checked, in every window and message.

## Logs and errors

Read `docs/architecture/log.md` first.

- **Every line goes through `Note`**: `Note.info("SERVER", "...")`, `warn` when the game goes on without something, `error` when somebody loses something or has to act. `tools/lint_note.py` finds a bare `print`. `push_error` is for a mistake in our own code, as it adds where it was made.
- **Nothing fails in silence.** A file that cannot be written, a request without an answer, a value nobody expected: one line that says what was tried and why it did not work (`error_string`, the status, the step). What the player has to know they are told as well.
- **A line says what happened, to what, and with which number**, so that somebody who was not there understands it. Not once a frame, and nothing that only says that all is well.
- **No secrets and nobody's life in it:** no key, token, password, code to join by, chat, network address or folder with a user's name.
- **Nothing is sent without being asked for.** Whatever leaves the computer for us is off until the player turns it on, shown to them beforehand, without a name, address, account or lasting id, and listed in the wiki.
- **Tests read the log.** Search `tests/` before you reword a line.

## Fast and small

The aim is 60 pictures a second at 1080p on a middling PC that is five years old. Measured numbers and how to get them: `docs/PERFORMANCE.md`.

| What | At most | Who checks |
|---|---|---|
| A frame of the scripts over the big base, on a cloud machine | 12 ms on average, 30 ms for one in a thousand | `tests/frames.sh` in CI |
| A build | 420 MB for Linux, 450 for Windows, 460 for the Mac | `fits` in `tools/export.sh` in CI |
| Draw calls in the picture `hub` | 4,000 | You: `tools/shot.sh OUT 960x540 hub` prints them, before and after anything that is drawn in a new way |

- **A limit is raised on purpose**, in the pull request that needs it, with the reason in its description. First look whether it can be had for less.
- **A new model:** its `.import` is a copy of one of the same kind. No shadow twins (`create_shadow_meshes=false`, `tools/check.sh`), and for a building, trim or track `tools/shade_import.gd` (`test_one_shadow`). It keeps that when it moves to another folder.
- **A new texture:** no bigger than it is ever seen, and 1024 unless most of a picture shows it.
- **A batch without anything in it is hidden**, not drawn with zero pieces. Its bounds are those of what is in it, never the whole map, or the engine can leave nothing out.
- **Nobody walks through all machines or buildings every frame or tick.** `Factory.of` has them by kind. What stands still is not worked out again.
- **What is made by hand is freed by hand:** a node that never gets a parent stays for ever. `test_menu_leaves_nothing` shows how to find one.

## Network

Read `docs/NETWORKING.md` before changing what is sent. What holds for everything in it:

- **The host bounds how often and how much a guest asks** (`Allowance`). What a client sends by itself and often belongs into `send_state`, or stays far below the allowance. What the values may be: see "Security".
- **Every answer names its request.** It carries `P.seq`, so that a late one cannot undo what the player has done since. A refused request counts as well, or guesses never settle.
- **Whatever waits has an end**, and the player reads why it ended. A line may break at any moment: who is gone leaves nothing behind (`Net._lose`), and may come back as the same person.
- **Trying again is done with growing pauses**, never every picture and never for ever without a word on the screen.
- **Only what has changed is sent**, and nothing that nobody reads. What is sent many times a second is measured in a full world (`FULL=1 tests/net.sh`), and `tests/net.sh` holds the budget of a young one.
- **Two builds that say something else must not meet.** When messages change, `tools/check.sh` fails until `tools/lint_wire.py --write` has run. It says if `Net.WIRE` has to go up first. A value that means something else than before it cannot see: then raise it yourself.
- **Each fault of a line gets a test that makes it**: cut, slow, lossy, flooded, another address. See "Testing" in `docs/networking/testing.md`.

## Branches

- **A name says what the work is.** `claude/keybind-menu`, not `claude/magical-fermi-spve59`. If you were given a random name, make a branch with a real one before the first push. The same goes for the title of a thread.
- **Merged means gone.** Once the pull request is merged, delete its branch on the remote: `git push origin --delete NAME`. Look first that nothing was pushed to it after the merge.
- **More work after the merge gets a new branch** with a name of its own, off a fresh `origin/main`: `git fetch origin main && git switch -c NAME --no-track origin/main`. Never go on with the merged one.

## Pull requests

- **Small, and whole in itself.** One feature, one fix or one step of a feature, off a fresh `origin/main` and back into `main` as soon as it is done, best on the same day. A pull request that changes the rules and also tidies up elsewhere is two.
- **A big feature goes in by steps.** Each step works, is tested and leaves the game whole. What is not finished yet stays out of a player's reach: not in the build menu, no research that leads to it, no key. The last step opens it, with its page in the wiki and its file in `scripts/news/`. Until then the parts (`ships`) and constants (`SHIPS`) that no page can name yet go into `SKIP` in `tools/lint_wiki.py`, and the last step takes them out.
- **No branch that gathers features.** No release branch, no branch for the next version, no pull request into another feature's branch. Everything goes into `main` by itself. Work that needs another pull request waits until that one is in, or is cut so that it does not.
- **Open it only when you are certain that CI will be green.** Its run is a formality: it confirms what you already know. Never open one, a draft neither, to find out what CI says. The same holds for every later push. You are certain once all of this is true:
  - `tests/all.sh --mine` passed, whole, on the very commit you push. It runs those tests that CI will run for your branch, and none twice that passed with the same files. Some tests picked by hand, or a full run from before your last edit or merge, are not enough.
  - What it cannot run is looked after as well. Rust with new maths or new calls to the system: `tools/ci/mac_core.sh`. Export, packing or the updater: an export with `tools/export.sh`, and `tests/update.sh` on it. For what only a real Windows or Mac can show, say in the pull request what it is and why you expect it to pass.
  - No failure is explained away. "Only on this machine", "only when it is busy" and "`main` has it too" are red in CI as well. If `main` has it, mend that first, in a pull request of its own. If luck decides, mend the test. If your machine cannot run it, mend the machine.
- **Red all the same?** Then something was missed. Read the log, get the same failure on your machine, mend it, and be certain again before you push. No push to try something out, no second run in the hope of better luck. If `--mine` could not have found it, mend that too: the row in `tests/all.sh`, or the list above.
- **`ci-passed` decides.** It is green only once every check in CI is. Nothing is merged without it, and no other check has to be read.
- **Merging is putting it into the merge queue.** Once `ci-passed` is green and nothing conflicts: `gh api -X PUT repos/rmhstudios/industrial-messiah/pulls/N/ccr/auto_merge -f merge_method=merge`, or the button *Merge when ready*. The queue builds and tests `main` with your change and with those ahead of it, and `main` then moves to exactly that. Every other way is refused. Look afterwards whether it is in: a pull request that fails there drops out, and then it does not get along with what came in before it. Mend that, do not just queue it again.
- **`main` has moved? That alone is no reason to do anything.** The queue tests the mix. Merge `main` in only if GitHub reports a conflict, or if what came in changes the very thing you build on.
- **Something is broken in `main` all the same?** Then no test sees it. The mend brings the test that would have, or the missing file in the row of one that is there.

## Checks in CI

- **A test runs when its files have changed, and then it decides.** Every suite is a row in `tests/all.sh` with the files it depends on. If your change touches one of them, or the suite's own script, CI runs it, and nothing is merged while it is red. Else it is skipped. `tests/all.sh --mine` runs the same ones on your machine.
- **The whole game is built in the merge queue.** A pull request only runs its tests. It exports, packs, starts and updates the builds too if it touches one of the files in `WHOLE` in `.github/workflows/build.yml`. Whatever the builds or the updater hang on belongs into that list. The queue starts the game on a real Mac if the Rust core or the way it is built has changed.
- **Mind the list of files.** It names what the suite puts to the test, not all that it loads. Too wide, and it runs for nothing. Too narrow, and a fault gets through. New code that a suite is about goes into its row in the same pull request.
- **What it guards must be worth a merge.** The game could not be started, played alone or together, saved or updated without it, or only far worse. A check for anything less stays out of `tests/all.sh`.
- **Fast.** Five minutes, ten at the very most, and then it is cut off. One that takes seven is made faster or shared out over more machines, before it gets there.
- **About one thing.** Its name says what is broken when it is red. Two things are two rows.
- **A failure leaves its logs.** CI keeps all that the games of a failed suite wrote for 7 days, as `logs-NAME` on the page of the run. `LOGS=FOLDER tests/all.sh NAME` does the same here. So a new suite puts its logs under `mktemp -d` and removes them only when it has passed.
- **Red only if something is broken.** Nothing that hangs on luck or on the network. A check that fails without a fault in the game is mended at once. None is allowed to fail.
- **Every night all of `main` is tested**, most suites three times, and the long ones that no merge waits for: `.github/workflows/nightly.yml`, at 9:37 UTC or somewhat later. It blocks nothing and writes what fails into one issue, *Nightly run: something fails on main*. Whoever sees it open mends that before anything else: a suite that fails once in three is broken, and one that only fails there has too few files in its row. Its page also says how long the builds of the day took.
- **All of them are in `needs` of `ci-passed`** in `.github/workflows/build.yml`. What may be skipped, and the one reason for it, stands there. No other workflow holds up a merge. `queue.yml` only stops the runs of merge groups that the queue has thrown away.
- **No test is forgotten.** `tools/lint_tests.py`, part of `tools/check.sh`, fails for a test file that nothing runs, a path in `tests/all.sh` that does not exist, and an action in `Sim.request` that no test asks for. Workflows are checked by `tools/ci/lint.sh`.
- **Everything from outside has a fixed version.** Actions by the SHA of their commit with the version behind it, Godot and every other download by a checksum (`tools/ci/godot.sha512`), Rust in `native/rust-toolchain.toml`, crates in `Cargo.lock`. Dependabot proposes newer ones once a week. Its pull requests are merged like any other, a new Rust only after `tools/ci/mac_core.sh`.

## Releases

- **A release is a number and a tag on `main`, nothing else.** What goes into it is what is in `main` at that moment. What is not ready waits for the next one, and no pull request waits for a release.
- **How:** the maintainer asks for it or approves it. Then a pull request of its own raises the number in the file `VERSION` to the next one, one line, and changes nothing else. **Somebody other than its author approves it on GitHub**, on its last commit. Anybody with write access may do either. Then it goes through the merge queue like any other. `tools/ci/bump.sh` holds all of this up in CI, and `.github/CODEOWNERS` names who can approve. A pull request opened by a thread has the account behind that thread as its author, so that person cannot approve it. Once it is in, *Publish* puts the files that were built and tested there on the Releases page, a few minutes later, and the tag `v1.2.3` on that commit. Nothing is built or tested again. It also starts the workflow *Trailer*, which films that version and publishes it as *Trailer 1.2.3* with the tag `trailer-v1.2.3`, within an hour or so. If that number has no tag after the run of *Publish*, look there for why.
- **No tag by hand.** It publishes nothing, and it keeps that number from ever going out.
- **A mistake in a release** is mended in `main` like any other, and goes out with the next number.

## Who does the work

- **Opus plans and orchestrates.** It reads the code, writes the plan, splits the work, checks what comes back and commits.
- **Subagents on Sonnet 5.6 implement.** Say so when starting one (`model: sonnet`), else it runs on the model of whoever starts it. Those that work at the same time never share a file.
- **Fable 5.2 helps with hard edge cases** and with problems that the others struggle to solve.

## Traps that have bitten us

- `if a: x; if b: y` followed by `else:` on the next line: the `else` belongs to the *inner* `if`. It fails silently. `tools/lint_else.py` catches it.
- An exported build does not report GDScript errors: a missing key or a call on null gives null and it goes on. Only the editor build, in which the tests run, says so and stops the function. So "no errors in the log of a release" proves nothing.
- A GDScript warning fails `tools/check.sh`. The usual ones and what mends them: *shadowing* or *declared below*, give the local variable a name of its own. *Integer division*, `@warning_ignore("integer_division")` on the line above if the rest is meant to go, else divide by `2.0`. *Narrowing conversion*, `int()`, `roundi()` or `floori()`. *Never used*, take it out, or put `_` before a parameter that has to stay.
- `:=` cannot infer a type from a Variant (dictionary values, `load()`). Write the type.
- A lambda inside a call must fit on one line. Otherwise make a named function and `.bind()` it.
- Rust `#[func]` names must not clash with `Object` methods (`set`, `get`, `free`), or the class will not load.
- `RenderSceneData.get_cam_projection()` is already reversed-Z. Its near and far values are useless, use the camera's.
- `.txt` shader files ship only because `export_presets.cfg` has them in `include_filter`.
- Several games starting at once on a cold shader cache can crash the software Vulkan driver. Start one first.
- Materials from `Mats` live as long as the game runs. A texture they hold must be made once and written to, never replaced: with a second world or the mirror of the menu everybody froze and held nothing.
