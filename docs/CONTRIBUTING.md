# Contributing

1. Read `CLAUDE.md`, then the document for your area.
2. Make the change. Keep functions short and lines dense, as in the code around you. Comments say why.
3. Bring `docs/wiki` in line with what you changed and run `tools/wiki.sh`, see "The wiki" in `CLAUDE.md`.
4. Run `tools/check.sh` and `tests/run.sh`. Then, by area: client, `tests/opening.sh`. Messages, `tests/net.sh`. What players do to each other, `tests/crew.sh`. Saves, `tests/saves.sh`. How the game updates itself, `tests/update.sh BUILD`. Visuals, `tools/shot.sh` and look at the picture.
5. Keep it small, see "Pull requests" in `CLAUDE.md`. Commit and run `tests/all.sh --mine`: the tests that CI will run for what you changed. Push and open a pull request only once you are certain that CI will be green: all of them pass, and nothing that failed was explained away. CI runs the tests whose files you have changed, see "Checks in CI" in `CLAUDE.md`. The check `ci-passed` is green once all of that is. Then put it into the merge queue, also if `main` has moved meanwhile, as long as nothing conflicts. The queue runs them again with `main` and your change together, unless a run has already passed with exactly these files, and there the game is built for three systems and tried out. After the merge nothing is done again: *Publish* takes its builds (`tools/ci/built.sh`). A new job in `build.yml` goes into the `needs` of `ci-passed`. A new suite gets a row in `tests/all.sh` with the files it depends on. What can be checked without a screen belongs into a unit test. Run `blink` yourself when you touch what it looks at.
6. A merge is in the pre-release *Latest build from main* at once. With a higher number in `VERSION`, which needs somebody else's approval, it goes to every player by itself, see rule 13 and "Releases" in `CLAUDE.md` and "Updates" in `docs/architecture/updates.md`. A mistake in it is mended only by a higher version. If the updater itself is broken, nobody gets that one either: try it with `tests/update.sh` first.

## Trailer and store artwork

`tools/trailer/shots.gd` holds every shot as code, by name. `verse_plan.py` holds the cards, the order and the seconds, for picture and music alike. Two shots in a row melt into each other, so film each `MELT` seconds longer than the plan says. Look at the framing first, one picture per shot:

```bash
EXTRA="--probe 40" NORT=1 tools/trailer/film.sh /tmp/film 960x540 va_float va_feet
```

Then film. The *Trailer* workflow on GitHub gives every shot in the plan a machine of its own, and cuts the film. It runs by itself for each new version and puts the film on the Releases page as *Trailer 1.2.3*, with the tag `trailer-v1.2.3`. Watch it, then put the link that the run names into the README. To see a change before a release, start it by hand on your branch without a version: nothing is published, the film is the artifact `trailer` of the run. If it failed for a version, start it by hand on `main` with that number. A version that is out takes no more files, so the trailer is not among those of the game. Here, shot by shot:

```bash
FPS=24 NORT=1 JOBS=1 tools/trailer/film.sh /tmp/film 1920x1080 va_float
```

The music needs the piano named in `docs/ASSETS.md`. The finished piece is `tools/trailer/score.ogg`:

```bash
PIANO=/tmp/piano/Samples python tools/trailer/verse_score.py /tmp/score.wav
```

The four songs with words also need the voice model named there, and `pip install onnx onnxruntime pyworld`:

```bash
PIANO=/tmp/piano/Samples KOKORO=/tmp/kokoro-multi-lang-v1_0 python tools/audio/songs.py
```

`--still 12,53 DIR` writes single pictures instead of the film:

```bash
python tools/trailer/verse_cut.py /tmp/film /tmp/score.wav trailer.mp4
```

### Artwork

`tools/trailer/still.gd` is the seat under the old tree as a small world of its own, for artwork only. `--at` takes pictures at these seconds. `--view` places the camera: metres towards the sun, left and up, the same for where it looks, its angle, then where the serpent rises. At second 23.1 the serpent has its wings open.

```bash
godot --path . --resolution 3840x2160 --fixed-fps 30 -- --nosave x --preset 3 --set-post 1 --set-dabs 1 --set-dynres false --menushot home --at 23.1 --view VIEW --out wide.png
```

| Picture | Size | View |
|---|---|---|
| `wide_23.1.png` | 3840x2160 | `-4.6,2.15,1.5,0,1.85,1.42,48,70,3.4` |
| `tall_23.1.png` | 2250x2700 | `-5.6,1.1,1.75,0,0.25,1.45,58,70,4.5` |

Take the menu's painting again when the throne or the tree change, whole and with only the sky, then cut it into its layers:

```bash
VIEW=-7.2,11.0,5.0,0,4.85,2.55,40,70,3.4
```

```bash
godot --path . --resolution 3840x2160 --fixed-fps 30 -- --nosave x --preset 3 --set-post 1 --set-dabs 1 --set-dynres false --menushot home --at 1.4 --bare x --view $VIEW --out whole.png
```

```bash
godot --path . --resolution 3840x2160 --fixed-fps 30 -- --nosave x --preset 3 --set-post 1 --set-dabs 1 --set-dynres false --menushot home --at 1.4 --bare x --sky x --view $VIEW --out sky.png
```

```bash
python tools/trailer/title.py whole_1.4.png sky_1.4.png
```

Without a graphics card each of these takes minutes and about 5 GB. The name is `assets/ui/logo_words.webp`, the star behind it `logo_star.webp`, both drawn by `tools/trailer/emblem.py`.

The two in the table are `media/steam/art/`. `python tools/trailer/art.py media/steam` cuts every size Steam asks for from the painting of the menu, with the name by `emblem.py` and the icon by `logo.py`. The finished set is in `media/steam`, and `assets/icon.png` is its `shortcut_icon_512.png`.
