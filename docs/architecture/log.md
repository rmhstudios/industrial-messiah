# The log

Godot writes `user://logs/godot.log` and keeps the last five. Every line is on the disk at once (`flush_stdout_on_print` in `project.godot`), or a game that crashes would leave an empty file.

- The early builds from `main` are made with the debug template of the engine (`ERRORS=1 tools/export.sh`), which writes down an error in a script with its place and has a crash handler. Numbered versions are made with the release one, which goes on with an empty value and says nothing: the debug one cost 14 % of the frames on a laptop with a Core i7-12700H and an RTX 3070 Ti (186 to 160 a second, January 2027). `tests/one.sh` makes a mistake on purpose (`--fault`) and looks for it in the log.
- Write with `Note.info`, `Note.warn` and `Note.error` (`scripts/note.gd`), never with a bare `print`: they put the time, the area and how bad it is in front, and keep the same warning to once a minute. Older lines go over to it bit by bit.
- The first line names the version, the commit (from `tools/ci/stamp.sh`, missing in a game that is run from the source), the time and the machine. Then one line for each thing that changes what the game is doing: the menu, a garden, the graphics preset, and why a game was over.
- A question to the site that comes to nothing says at which step, or what the site answered with its trace number (`Errand.why`), as `WARN SITE`. Ids and codes in the address are written as `*`.
- A server also says who joined and left and when it has saved. Names, no addresses.
- Players send logs to us and put them where everybody can read them. So never write a key, a token, a password, a code to join by or what somebody has said in the chat.

What a player can send of it is `Report` (`scripts/report.gd`), the page *Report* in the menu. `Report.plain` takes out the name of the user and every address. A running game holds a locked file in `user://running/` and takes it away when it ends, so the next start knows of one that broke off, however that came. Only in an exported build with a window.

What goes to RMH Studios by itself goes through `Tell` (`scripts/tell.gd`), and only with its switch in Settings on: crash reports (`crashes`) and statistics of a session (`statistics`, counted by `Smooth`). Everything waits as a file in `user://unsent/` and goes out when the menu comes up. A report is read out of the log of the game that broke off. It takes the errors of the engine, of scripts and of the Rust core, never lines of `Note`, and `Tell._cut` takes out names, worlds and whatever stands in quotes and is no word of the code. The site refuses any field it does not know: `docs/game-reports.md` in its repo.
