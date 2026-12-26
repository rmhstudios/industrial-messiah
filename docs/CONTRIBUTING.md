# Contributing

1. Read `CLAUDE.md`, then the document for your area.
2. Make the change. Keep functions short and lines dense, as in the code around you. Comments say why.
3. Run `tools/check.sh` and `tests/run.sh`. Then, by area: numbers, `tests/balance.sh`. Client, `tests/opening.sh`. Messages, `tests/net.sh`. Visuals, `tools/shot.sh` and look at the picture.
4. Open a pull request. CI repeats all of this, builds for three systems and starts each build once.

## Trailer and store artwork

`tools/trailer/shots.gd` holds every shot as code, by name. `plan.py` holds the order and the seconds, for picture, music and voice alike. `film.sh` renders shots with ray tracing at full strength, `voice.py` speaks the narration, `score.py` plays the music, `cut.py` adds motion blur, colour, title and sound effects. Check the framing first with three frames per shot:

```bash
EXTRA="--probe x" tools/trailer/film.sh /tmp/film 640x268 stand taken
```

Then film everything `plan.py` lists. Without a graphics card that takes hours:

```bash
tools/trailer/film.sh /tmp/film 1920x804 $(cd tools/trailer && python -c "from plan import AT; print(*[n for n in AT if n != 'title'])")
```

```bash
python tools/trailer/voice.py kokoro-v1.0.onnx voices-v1.0.bin /tmp/voice
```

```bash
python tools/trailer/score.py /tmp/score.wav
```

```bash
python tools/trailer/cut.py /tmp/film /tmp/score.wav /tmp/voice trailer.mp4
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
| `eye_23.1.png` | 1024x1024 | `-4.6,4.4,3,70,3.6,17.4,11.5,70,3.4` |

The menu's still, `assets/ui/title.jpg`, is the first moment of the living title, so one fades into the other without a jump: `--at 1.4`, 3840x2160, view `-4.6,1.7,1.25,0,1.15,1.42,44,70,3.4`, quality 93. Take it again when the main character, the throne or the great harvesters change. Without a graphics card render the large ones one at a time, each needs about 5 GB.

Take the `_23.1` out of the names. `logo.py` draws the name, `art.py` cuts every size Steam asks for. The finished set is in `media/steam`, and `assets/icon.png` is its icon.
