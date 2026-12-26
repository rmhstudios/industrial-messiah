# Contributing

1. Read `CLAUDE.md`, then the document for your area.
2. Make the change. Keep functions short and lines dense, as in the code around you. Comments say why.
3. Run `tools/check.sh` and `tests/run.sh`. Then, by area: numbers, `tests/balance.sh`. Client, `tests/opening.sh`. Messages, `tests/net.sh`. Visuals, `tools/shot.sh` and look at the picture.
4. Open a pull request. CI repeats all of this, builds for three systems and starts each build once.

## Trailer and store artwork

`tools/trailer/shots.gd` holds every shot as code, by name. `verse_plan.py` holds the cards, the order and the seconds, for picture and music alike. Two shots in a row melt into each other, so film each `MELT` seconds longer than the plan says. Look at the framing first, one picture per shot:

```bash
EXTRA="--probe 40" NORT=1 tools/trailer/film.sh /tmp/film 960x540 va_float va_feet
```

Then film. The *Trailer* workflow on GitHub gives every shot in the plan a machine of its own, cuts the film and puts it on the current release, where the README links to it. It runs when the plan, a shot or the music changes on `main`, or by hand on any branch. Raise the version in that link together with `VERSION` only once the newer release has a trailer. Here, shot by shot:

```bash
FPS=24 NORT=1 JOBS=1 tools/trailer/film.sh /tmp/film 1920x1080 va_float
```

The music needs the piano named in `docs/ASSETS.md`. The finished piece is `tools/trailer/score.ogg`:

```bash
PIANO=/tmp/piano/Samples python tools/trailer/verse_score.py /tmp/score.wav
```

`--still 12,53 DIR` writes single pictures instead of the film:

```bash
python tools/trailer/verse_cut.py /tmp/film /tmp/score.wav trailer.mp4
```

### Artwork

The pictures for Steam are the living title from other spots. `--view` places the camera, see `TitleScene.view`: metres towards the sun, left and up, the same for where it looks, its angle, then where the serpent rises. At second 23.1 the serpent has its wings open.

```bash
godot --path . --resolution 3840x2160 --fixed-fps 30 -- --nosave x --preset 3 --set-post 1 --set-dynres false --menushot home --at 23.1 --view VIEW --out wide.png
```

| Picture | Size | View |
|---|---|---|
| `wide_23.1.png` | 3840x2160 | `-4.6,2.15,1.5,0,1.85,1.42,48,70,3.4` |
| `tall_23.1.png` | 2250x2700 | `-5.6,1.1,1.75,0,0.25,1.45,58,70,4.5` |

The menu's still, `assets/ui/title.jpg`, is the first moment of the living title, so one fades into the other without a jump: `--at 1.4`, 3840x2160, view `-4.6,1.7,1.25,0,1.15,1.42,44,70,3.4`, quality 93. Take it again when the main character, the throne or the great harvesters change. Without a graphics card render the large ones one at a time, each needs about 5 GB.

Take the `_23.1` out of the names. `logo.py` draws the name and the icon, `art.py` cuts every size Steam asks for, `python tools/trailer/art.py media/steam` only the icons. The finished set is in `media/steam`, and `assets/icon.png` is its `shortcut_icon_512.png`.
