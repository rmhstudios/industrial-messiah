# The Developer Console Implementation Plan

> **How this is built:** Opus plans and orchestrates, subagents implement one lane each, Fable 5.2 takes the hard edge cases and problems. Each lane owns its files. Read `_constraints.md` and `CLAUDE.md` first.

**Goal:** A console as in Valve's Source engine: the key left of 1 opens a window that can be moved and resized, with a scrolling log, an entry line with completion and history, console variables with defaults and flags, cheats behind `sv_cheats`, aliases, binds, `.cfg` files and `rcon`. It works in the menu, alone, as host, as guest, and on a dedicated server without a window.

**What is Source and what is ours:** Behaviour, wording of the log and names of commands are Source's wherever this game has the thing. What only this game has gets a name in the same manner. The look is the game's own, from `UI`.

## Decisions

- `sv_cheats` is 0 in every world that is opened, and only the host changes it. On a dedicated server nobody who plays is the host: there it takes `rcon`, or `server.cfg`.
- With `sv_cheats 1` every player may use cheats, as in Source. What decides about the server itself stays with the host (`ADMIN`).
- `sv_cheats 0` puts every variable marked cheat back to its default and ends god, noclip and the like, for everybody.
- A world in which a cheat has had an effect gives no more deeds (achievements), for good: the gains are saved, so the mark is too. It is said once, when `sv_cheats` goes to 1.
- Nobody reads an old word. The console says and completes the names on screen (`refined_manna`, `serpent`), made by `Cvars.slug` from the name in `Data`. It also takes the id from the code, but never shows it.
- The option *Developer console* is on by default. Without `sv_cheats` the console changes nothing that the settings page could not.
- The world does not stop while the console is open. `pause` does that, alone only.
- A controller cannot type here: taking one up closes the console.

## The pieces and who owns them

| Lane | Files | |
|---|---|---|
| A, language | `scripts/cvars.gd`, tests under "the console" in `tests/unit.gd` | Variables, commands, parser, aliases, `wait`, completion, `find`, help. No nodes, no `Net`, no `Settings` |
| B, host | `scripts/sim/parts/dev.gd`, small hooks in `sim.gd`, `net.gd` (`--rcon`, `eject`), a row `DEV` in `data.gd`, tests in `tests/unit.gd` | Everything that changes the shared world, and who may |
| C, window | `scripts/console.gd` (autoload `Con`), `scripts/client/con_view.gd`, helpers in `ui.gd`, one row in `Settings.DEFS`, gates in `hud.gd`, `player.gd`, `menu.gd`, the stage `console` in `director.gd`, tests in `tests/client_test.gd` | Window, log, keys, engine messages |
| D, client | `scripts/con_commands.gd`, `scripts/client/features/dev.gd`, `World.FEATURES`, `world.gd` (time scale), `main.gd` (`--exec`), tests in `tests/client_test.gd` | Commands of this machine: session, settings, binds, configs, views, noclip |

Nobody edits a file of another lane. What is missing there is reported, not worked around. `CLAUDE.md`, `README.md`, `docs/`, `Data.VERSION` are done at the end by the orchestrator.

## The contract

The stubs in the tree have these signatures. Bodies change, signatures only by agreement.

### `Cvars` (A)

```gdscript
enum {CHEAT = 1, SERVER = 2, ARCHIVE = 4, NOTIFY = 8, ADMIN = 16, PROTECTED = 32, HIDDEN = 64}
class Var: name, value (String), def, flags, help, low, high (NAN: none), options (Array of String), changed (Callable(Var, old: String)), read (Callable() -> String), write (Callable(String))
class Cmd: name, help, flags, run (Callable(args: PackedStringArray, raw: String)), complete (Callable(args: PackedStringArray) -> Array)
var out: Callable        # (text: String, kind: String): kind is "", "echo", "warn", "bad", "dev", "good"
var cheats: Callable     # () -> bool
var remote: Callable     # (name: String, args: PackedStringArray): a SERVER command or a change to a SERVER variable leaves through here
func add_var(name, def, help := "", flags := 0, o := {}) -> Var     # o: low, high, options, changed, read, write
func add_cmd(name, run, help := "", flags := 0, complete := Callable()) -> Cmd
func run(text: String) -> void         # one or many lines, `;` between commands, quotes, // comments
func frame() -> void                   # once a frame: goes on after `wait`
func complete(text: String) -> Array   # rows [what the entry line becomes, value shown behind it or ""]
func tell(name: String, value: String) -> void   # the host's word on a SERVER variable: no permission asked, no `remote`
func reset(flag: int) -> void          # every variable with that flag to its default
func num(name) -> float; func on(name) -> bool; func text(name) -> String
func describe(name) -> void            # what Source prints for a name without a value
static func split(line: String) -> Array         # of PackedStringArray, one for each command
static func quote(s: String) -> String
static func slug(name: String) -> String         # "Refined manna" -> "refined_manna"
static func pick(table: Dictionary, word: String) -> String   # id for an id or a slug of its name, "" when none or several fit
```

The rules of Source that matter: names ignore case. A variable alone prints `"fov" = "80" ( def. "70" ) min. 55 max. 110`, its flags and ` - help`. An unknown name prints `Unknown command: foo`. A cheat without `sv_cheats` prints `Can't use cheat command god in multiplayer, unless the server has sv_cheats set to 1.` and changes nothing. A `PROTECTED` value is never printed, saved or logged. `alias` that runs itself must end (count, with a message), `wait n` holds only the rest of the text it stands in, a `+name` alias has its `-name`.

A itself registers what needs nobody else: `alias unalias echo wait help find cvarlist cmdlist differences toggle incrementvar multvar reset`.

### `Dev`, the part `dev` (B)

```gdscript
const CMDS: Dictionary   # name -> [help, flags, arguments]. arguments: Array of "" or the name of a list `choices` knows
const VARS: Dictionary   # name -> [default, help, flags, low, high]
static func vars() -> Dictionary                    # VARS and what is generated: one for each rule and each key of Data.MODS
static func choices(list: String) -> Array          # slugs for completion: "item", "building", "tech", "gear", "gift", "plague", "kind", "house", "field"
func act(p: Sim.P, admin: bool, name: String, args: Array, ctx := {}) -> void   # p may be null: the console of a server
var cheated: bool
```

Request `dev [name, args, ctx]`, where `ctx` is `{at = Vector3 the player looks at, ent = id or 0, building = id or 0, yaw = float}`. Requests `rcon_ask []` and `rcon [mac, line]`. Message `dev [kind, text]` to one player, and `dev_do [what, data]` for what their own machine has to do. `state()` is `{vars = {name: value} without defaults, god = [peers], ...}` and empty in an ordinary world.

Everything from a client is checked: type, length, count, finite. A guest can send anything.

`rcon`: the password never crosses the network, as with the password of a crew. The host sends 16 random bytes, the guest returns HMAC-SHA256 of salt and line with the password as the key. Each salt works once and for one peer. Five wrong ones and that machine is refused for a minute. Without `--rcon WORD` or `MESSIAH_RCON` there is none. Only names in `CMDS` and `vars()` run through it.

### `Con` (C)

```gdscript
extends Node          # autoload, after Voice. PROCESS_MODE_ALWAYS
signal printed(text: String, kind: String)
var c := Cvars.new()
var w: World          # set and cleared by World, null in the menu
var log: Array        # rows [text, kind], at most Con.KEEP
func say(text: String, kind := "") -> void
func run(line: String) -> void      # echoes "] line", remembers it in the history, runs it
func open() -> void; func close() -> void; func toggle() -> void; func shown() -> bool
func typing() -> bool               # true while the console takes the keyboard
```

### `ConCommands` (D)

```gdscript
static func add(con: Node) -> void  # called once by Con._ready, on a server too
static func key(con: Node, e: InputEvent) -> bool   # called by Con._input for keys and mouse buttons while nobody types: a bind answered it
static func frame(con: Node, dt: float) -> void
```

## Commands

**B.** Of the player: `god buddha notarget kill hurtme sethealth give gear impulse` (101: everything) `drink`. Of the world: `talents stock research rank charter objective time storm raid plague sabbath fruit land_heal land_wither manna_regrow`. Things: `ent_create ent_remove ent_remove_all ent_fire ent_teleport ent_info ent_list npc_create build build_remove build_repair`. Server: `status users kick say save sv_password` and `rcon` (host side). Variables: `sv_cheats host_timescale sv_freebuild ai_disabled sv_password hostname sv_pranks…` from `Data.RULES`, `sv_mod_*` from `Data.MODS`.

**C.** `clear toggleconsole showconsole hideconsole condump con_logfile con_filter_enable con_filter_text con_filter_text_out con_enable developer`, `history`.

**D.** Session: `map maps load save saves_list disconnect connect retry password killserver ping name quit exit version pause unpause setpause`. Keys: `bind unbind unbindall key_listboundkeys key_findbinding exec host_writeconfig` and the pairs `+forward +back +moveleft +moveright +jump +duck +speed +use +attack +attack2 +voicerecord +showscores`. Settings: every row of `Settings.DEFS` under the name Source has for it (`sensitivity fov fps_max mat_vsync volume snd_musicvolume voice_enable …`, else `cl_`, `r_`, `mat_`, `snd_`, `joy_` and the id). Views: `noclip setpos setang getpos thirdperson firstperson cam_idealdist cl_drawhud cl_showfps cl_showpos net_graph ent_text mat_debugdraw r_drawviewmodel host_speeds stats screenshot play stopsound soundlist fadein fadeout shake`. Movement variables (`sv_gravity` and so on) belong to the work on movement and are registered there with `Con.c.add_var`.

## How it looks and behaves

What settled each line is in brackets.

- [ ] Holder: `UI.frame()` with the title *Console* by `UI.title` and a close button, as the other windows have (12 windows use `UI.frame`, `hud._head`).
- [ ] Moved by its band, resized at its lower right corner, never off the picture. Place and size are remembered. (Source. No window here does it yet, so it is new and lives in `con_view.gd`.)
- [ ] The log is a sunk field, `UI.box(UI.SUNK, …, "down")`, scrolled with `UI.bars`. It follows the last line unless somebody has scrolled up. Its text can be marked and copied. (Fields: `UI.edit`, `UI.lit`.)
- [ ] Letters `UI.font("num", …)`, 14, columns by tab stops. No new font. (Fonts are Forum and Nunito only.)
- [ ] Kinds by colour from `UI`: plain `BONE`, echo `DIM`, warn `AMBER`, bad `BAD`, good `GOOD`, dev `EYES`. All of them readable on `SUNK`: contrast at least 4.5.
- [ ] Entry by `UI.edit` without a placeholder, beside it `UI.button("Submit", …, true)`. (Source has the button. `lint_text` forbids a placeholder that repeats the title.)
- [ ] Completion in a plate over the entry line, at most 12 rows, names with their value. Up, down and Tab choose, a click takes one. With an empty line up and down go through the history.
- [ ] Escape closes completion first, then the console. The key left of 1 always closes it and never types itself.
- [ ] While it is open nothing under it hears a key, and the mouse is free. When it closes, whatever was open before has its state back.
- [ ] No word that explains what is seen (`docs/ART_GUIDE.md`, "Words on screen"). The help of the option names the key.
- [ ] Everything is made behind the loading cover or in the menu, nothing at the first press in play. A thousand lines of log at once cost no visible hitch: add in batches, keep at most `Con.KEEP`.

## Edge cases to look for (Fable 5.2)

1. A guest who sends `dev` or `rcon` with anything at all: wrong types, huge arrays, NaN, somebody else's id, a replayed `mac`, before the world stands, after falling, in the flood.
2. `host_timescale` with guests, together with the slow blows (`World._process` sets `Engine.time_scale` every frame) and with `Net.PATIENCE`.
3. Keys that a bind presses for the game: no loop through `Con._input`, no key stuck when a window opens, the console opens or the focus goes.
4. Noclip while carried, seated, swallowed, dead, on the deck, in the flood, through the passing over into another world.
5. The console open while the world goes, comes or is replaced, and a logger called from another thread.
6. Godot numbers `@rpc` functions by the alphabet: none is added here, all goes through `_req` and `_msg`.

## Done when

`tools/check.sh`, `tests/run.sh`, `tests/ui.sh`, `tests/pad.sh`, `tests/title.sh`, `tests/server.sh`, `tests/password.sh`, `tests/net.sh 2` pass, and pictures of the console in the menu and in the world have been looked at.
