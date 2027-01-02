# Updates

A published game keeps itself up to date: `scripts/update.gd` fetches, `scripts/core.gd` swaps, `native/src/install.rs` has the locks and the renaming. `main.update` is null in the editor, in tests, under Steam (`SteamAppId`) and where there is no build for the system. The menu shows its `state`. A server does it only with `--update x`.

1. **Ask.** 2 s after the menu is up and every hour, for the newest numbered release on GitHub. The build from `main` is a pre-release and never counts. Versions are compared number by number.
2. **Load**, in a thread, also while somebody plays: at full speed alone, at most 500 KB/s with others in the game. A line that was cut goes on where it stopped. Most of a new version is the old one, so `scripts/pieces.gd` puts the file together from what the game here already holds and loads only the rest, by the list `.parts` beside it: from 0.6.2 to 0.6.3 that would have been about 50 MB. Then the SHA-256 of the whole file has to be the one that GitHub names, and without one nothing is loaded. The list is not trusted and need not be.
3. **Unpack** beside the game, never over it. The new version is started once from there without a window (`--trial FILE`, answered at the top of `core.gd`) and has to write that file. Then `ready`, last of all.
4. **Swap** at the next start, or when the player says so: `core.gd` runs before everything else, moves the old files to `old/` and the new ones into their place, and starts the game again with the same arguments. Names that the player gave to the game stay. The `.pck` goes last: until then the old rules are the ones that start, and they finish the work. The new version tidies up.

**Rule: whatever happens, a game can be started, and it is the old one or the new one**, with one gap on Windows, see below. A version that does not answer `--trial` never reaches anybody by itself, so keep that as it is: the one that asks is always older. A player never hears of a failure, it goes to the log.

| What goes wrong | What happens |
|---|---|
| No line, GitHub does not answer, the line is cut | Five tries without a byte, then again in an hour. What has come is kept, also when the game ends |
| There is no list of pieces, it is wrong, or the line gives only whole files | All of it is loaded, as before there were lists |
| The file is not what GitHub says it is | Thrown away. The next start of the game tries again |
| The new version does not run on this machine | It fails its trial, is thrown away and not loaded again. What the system still holds after a minute goes at the next look. The menu says *Get* |
| The folder may not be written, or macOS runs the app from a hidden copy (`AppTranslocation`) | Nothing is loaded. The menu says *Get* and opens the page |
| Disk nearly full | Three times the size has to be free, else nothing is loaded |
| Another game or server runs from the same folder | No swap: it would read its new `.pck` at the old places. The next start tries again |
| A file cannot be moved (virus scanner) | Tried for a second, then all of it is undone. This version is not loaded again, the menu says *Get* |
| Power cut in the middle of a swap | The next start finishes it. The gap: Windows cannot exchange a program that runs in one step. Cut just between its two names, the `.exe` lies in `IndustrialMessiah-update\old` and has to be moved back by hand |
| Automatic updates are switched off | What was loaded is thrown away |
| The player has put another version there by hand | What was staged is thrown away |
| A release whose files say another number than its tag | Loaded once and not again: what was put in is noted by its tag |

| Where | What |
|---|---|
| `IndustrialMessiah-update/` beside the game (macOS: beside the `.app`) | `HASH.part`, `new/`, `old/`, `ready`, `trial.log`, and `lock`, held by the one game that loads. On the same disk, so that moving is instant. Gone after a swap |
| `user://installs/HASH.txt` | Which tag was put in or failed, for each place a game runs from. `.lock` beside it is held by every running game, on Linux and a Mac the program itself too |

**The number** of a build is made by CI: `tools/ci/version.sh` takes what the file `VERSION` says if it is higher than all that is published, and then the merge is a release. Else it takes the newest published number, and the build is only the pre-release *Latest build from main*. `tools/ci/stamp.sh` writes it into that file before the export, which goes into every build and is where `Data.VERSION` reads it, and into `project.godot`, which has none in the repository, and puts the files in `scripts/news/` into `scripts/news.gd`, sorted by the versions whose tags already hold them (`tools/ci/news.py`). `tools/ci/release.sh` puts those that are in no version yet on the Releases page as the list of changes. The repository is not changed by that. A build from `main` and the version published before it have the same number and yet are different builds: they do not get into each other's games. `main` builds and tests nothing: `.github/workflows/publish.yml` looks for the run of `build.yml` that passed with exactly the files of this commit (`tools/ci/built.sh`), a pull request's or the merge queue's, and publishes what that one packed (`tools/ci/pack.sh`). It puts the tag there, too. A tag pushed by hand publishes nothing, and while a number has its tag on another commit, only the pre-release is made. Releases are immutable on GitHub: files that are out can never be replaced, and a tag that was taken away can never be used again. So each pre-release has a tag of its own, `main-` and the commit, and once it is out the one before is deleted. `tests/number.sh` tries all of it.

**The files of a release**, packed by `tools/ci/pack.sh`, published by `tools/ci/release.sh`: people take `IndustrialMessiah-1.2.3.exe`, `.dmg` or `.tar.gz`. The game takes `IndustrialMessiah-v1.2.3-windows.exe`, `windows.zip`, `macos.zip` or `linux.tar.gz`, shown on the page as *for updates*. Games out there look for exactly these four, so they stay: without them nobody gets the next version. Beside them lie the lists of pieces (`tools/ci/parts.py`) of `windows.exe`, `macos.zip` and `linux.tar`, which is there because nothing can be put together inside of a `.tar.gz`. For the same reason the big files in `macos.zip` are not packed. Who plays the unpacked `windows.zip` loads all of it. The disk image is made on Linux (`tools/ci/dmg.sh`), because GitHub often has no Mac to give and drops the job after a quarter of an hour. A real Mac opens one and starts the game from it only when that script changes (`disk` in `.github/workflows/build.yml`). Pictures of the menu: `--menushot home --update coming`, `ready` or `byhand`. `tests/update.sh BUILD` plays all of it with an exported build and a stand-in for GitHub (`tests/update.py`), which `MESSIAH_UPDATE_FEED` points the game to.

## A crash inside the Rust core
A hard one leaves addresses in the log of an early build, or in the report of the system: `messiah_native.dll+0x1a2b3c`. `tools/symbols.sh v0.6.4 windows 0x1a2b3c` turns them into functions and lines. CI keeps a table of them for 90 days for each core it builds, players get the core without it.
