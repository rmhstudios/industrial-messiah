# The console

| File | What |
|---|---|
| `scripts/cvars.gd` | The language: variables, commands, aliases, `wait`, completion. Knows nothing of the game |
| `scripts/console.gd`, `scripts/client/con_view.gd` | The autoload `Con`: log, history, keys, what the engine writes. The window |
| `scripts/con_commands.gd`, `scripts/client/features/dev.gd` | What happens on this machine: settings, binds, files, sessions, noclip, readings |
| `scripts/sim/parts/dev.gd` | What changes the shared world, and who may |

**A setting** is a variable by itself, made from its row in `Settings.DEFS`. Where Source has a name for it, add that to `ConCommands.NAMES`.

**A variable or command of this machine**: `Con.c.add_var(name, default, help, flags, {low, high, options, changed})`, `Con.c.add_cmd(name, run, help, flags, complete)`, from a `_ready` at the start. What comes later is not in `config.cfg` yet when that is read. Names are small letters.

**A command of the host**: a row in `Dev.CMDS` and a function `_do_NAME(q)`. It answers with `_did` when it had an effect, which marks the world, and with `_no` when not. A variable: a row in `Dev.VARS`. Every key of `Data.MODS` has one already, `sv_mod_KEY`.

`CHEAT` needs `sv_cheats 1`. `SERVER` is decided by the host. `ADMIN` only the host, the console of a server or `rcon` may do. `PROTECTED` is never shown, logged or written down. With `sv_cheats 0` every cheat variable goes back to its default.

**Cheats and deeds.** `Dev.cheated` is saved, goes over with the flood and silences `Sim.ach` for good. Whatever a client awards by itself has to ask for it, as `World.onward` does.

**Names.** The console says and completes the words on screen, through `Cvars.slug`, never those of the code.
