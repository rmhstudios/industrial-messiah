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

`logo.py` draws the logo and the icon. `art.py` makes every picture Steam asks for from the stills `art_hero`, `art_wide` and `art_tall`. The finished set is in `media/steam`.
