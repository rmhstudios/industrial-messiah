<!-- from: scripts/console.gd scripts/cvars.gd scripts/con_commands.gd scripts/sim/parts/dev.gd scripts/client/features/dev.gd Data.DEV -->
# Developer console

The key left of 1 opens and closes it, in the menu and while you play. *Settings, Game, Developer console* turns it off. It works as in games with the Source engine, down to the names of commands wherever this game has the same thing.

`find raid` searches names and descriptions, `help NAME` explains one, `cvarlist` and `cmdlist` show all of them, `differences` what is not at its default. The console completes as you type: up, down or Tab choose. On an empty line up and down go through what you typed before. Ctrl+C copies what is marked in the log.

A name alone shows a variable, a name and a value set it. `;` separates commands, `//` begins a comment, `"` holds words together. `reset NAME` puts one back to its default, `toggle NAME` switches it, `incrementvar` and `multvar` step through numbers.

`clear` empties the log, `history` lists what you typed, `echo` prints a line, `version` tells which game this is.

## Cheats

They need `sv_cheats 1`, which only the host can set. It is 0 again in every world that is opened. While it is on, everybody in the crew may cheat, but only the host may do it to others.

**A world in which a cheat has had an effect gives no more [deeds](deeds.md), for good**, as what was won is saved too. `sv_cheats 0` puts all cheat variables back and ends god and noclip.

| For yourself | |
|---|---|
| `god`, `buddha`, `notarget` | nothing hurts you, you never fall, raiders and serpents do not notice you |
| `noclip` | fly through everything. Shift is faster |
| `setpos x y z`, `setang pitch yaw`, `getpos` | `z` is the height. `getpos` prints a line that takes you back |
| `give ITEM NUMBER`, `gear all`, `impulse 101` | into your pack, tools, everything at once |
| `sethealth`, `hurtme`, `kill` | `kill` needs no cheats |
| `shake`, `fadeout`, `fadein` | the picture only. A time and a colour may follow a fade |

| For the world | |
|---|---|
| `talents`, `stock ITEM`, `research`, `rank`, `charter`, `fruit`, `objective` | what a crew earns. `all` where there is a list. A rank only goes up |
| `time`, `season NAME`, `storm`, `raid HOUSE SIZE`, `plague NAME`, `wonder NAME`, `sabbath`, `demand HOUSE`, `council RULE RULE`, `feud HOUSE HOUSE`, `fealty HOUSE`, `loyalty HOUSE NUMBER`, `relation HOUSE NUMBER`, `dream` | `season` goes on to the first day of the next spring, summer, autumn or winter. `raid end` and `plague end` stop them. A raid can be sent below rank 3, too. `demand` has a house ask something now. `council` has the houses meet now, with the two rules you name or two that are drawn. `feud` has the first house claim a field of the second, or any claim without names. `fealty` has a house swear to you at once, without conditions of favour or talents. `loyalty` sets the loyalty of a sworn house, 0 to 100, and 0 makes it rebel. `relation` takes -100 to 100, and `all` for every house. `wonder all` lets all four [wonders](wonders.md) wait to be called. `dream` again brings the fat years, then the lean ones, then their end |
| `land_heal`, `land_wither`, `manna_regrow` | |
| `ent_create KIND`, `npc_create KIND`, `ent_remove`, `ent_remove_all KIND`, `ent_teleport NUMBER`, `ent_fire WHAT INPUT`, `ent_info`, `ent_list` | where you look, or what you look at. `!picker` is that too |
| `build NAME`, `build_remove`, `build_repair all` | |
| `build_raise TIER` | the [tier](tiers.md) of what you look at, also a lower one, for nothing |

| Variable | |
|---|---|
| `sv_freebuild` | building, making and research cost nothing. It rests during the flood |
| `ai_disabled` | raiders, serpents and giants stand still |
| `host_timescale` | 0.1 to 10 |
| `sv_mod_...` | one for everything the world can be turned up or down in, 1 is as always. `cvarlist sv_mod` shows them. `sv_mod_raids 0`: no raid and no party |
| `ent_text`, `mat_debugdraw`, `r_drawviewmodel` | on your machine only |

## The host

`status`, `users`, `say` are for everybody. `kick`, `save`, `sv_password`, `hostname`, `sv_blades`, `sv_pranks`, `sv_plagues`, `sv_fruit_free` are the host's. How to command a server from afar with `rcon`: [the server guide](../SERVER.md#command-it-from-the-game).

## Sessions

`map NUMBER`, `maps`, `load NAME`, `saves_list`, `connect ADDRESS`, `password WORD`, `retry`, `disconnect`, `killserver`, `name WORD`, `ping`, `pause`, `unpause`, `quit`. `maps` tells the number of this garden. Only a world that is not open to others can be paused. A dedicated server refuses `map`, `load` and `connect`: its world is chosen when it starts.

## Keys

`bind KEY "commands"`, `unbind`, `unbindall`, `key_listboundkeys`, `key_findbinding WORD`. Any key but Escape and that of the console. A command with `+` lasts as long as the key is down: `bind mouse4 +attack`. A key bound here no longer does what it does under [*Settings, Keys*](controls.md#changing-keys-and-buttons), until you `unbind` it. `+attack`, `+forward` and the like do what the game does, whichever key you chose for it there.

`+forward +back +moveleft +moveright +jump +duck +speed +use +attack +attack2 +voicerecord +showscores`

A bind works while you walk about and no window is open, F keys always. `alias NAME "commands"` makes a command of your own, `unalias NAME` removes it, `wait 10` holds the rest of a line for ten frames.

## What you see

`cl_showfps`, `cl_showpos`, `net_graph 3`, `host_speeds`, `cl_drawhud 0`, `firstperson`, `thirdperson`, `cam_idealdist`, `stats`, `screenshot`. Every option of the settings page is a variable too, `fov` or `fps_max` for example. `soundlist` names every sound, `play NAME` plays one, `stopsound` ends them.

`benchmark`, from the menu, measures how fast the game runs on your computer. A second window flies two rounds over a base, with your settings. The result comes into the console and the clipboard, ready to paste to somebody. Nothing is sent by itself. `1% low` is the slowest picture in a hundred: a steady game has it close to the average.

`developer 1` also shows what the engine and the scripts print. `con_filter_enable 1` with `con_filter_text` keeps only rows with a text, with `con_filter_text_out` it leaves them out. `con_logfile NAME` and `condump` write the log to a file.

## Files

They are in the folder `cfg` of the game's user folder:

| | |
|---|---|
| Windows | `%APPDATA%\Godot\app_userdata\Industrial Messiah\cfg` |
| Linux | `~/.local/share/godot/app_userdata/Industrial Messiah/cfg` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Industrial Messiah/cfg` |

`config.cfg` is written by the game: binds, aliases and variables that are kept. `autoexec.cfg` is yours and runs at every start, `server.cfg` in every world that you host. `exec NAME` runs any other, `host_writeconfig NAME` writes one. `--exec "line; line"` behind `--` on the command line does the same once.

The folder above `cfg` also holds what `condump` and `con_logfile` write, your worlds in `saves` and your pictures in `shots`.

Passwords are never written there, nor into the log.

[All pages](README.md) · [Controls](controls.md) · [Settings](settings.md) · [Multiplayer](multiplayer.md)
