# Contributing

1. Read `CLAUDE.md`, then the document for your area.
2. Make the change. Keep functions short and lines dense, as in the code around you. Comments say why.
3. Run `tools/check.sh` and `tests/run.sh`. Then, by area: numbers, `tests/balance.sh`. Client, `tests/opening.sh`. Messages, `tests/net.sh`. Visuals, `tools/shot.sh` and look at the picture.
4. Open a pull request. CI repeats all of this, builds for three systems and starts each build once.

## Trailer

`tools/trailer/shots.gd` holds every shot as code. `film.sh` renders them, `cut.py` grades, titles and mixes. Check framing first with three frames per shot:

```bash
NORT=1 EXTRA="--probe x" tools/trailer/film.sh /tmp/film 480x201 3 12
```

Then film all of it (about an hour without a graphics card) and cut:

```bash
tools/trailer/film.sh /tmp/film 1280x536 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17
```

```bash
python tools/trailer/cut.py /tmp/film trailer.mp4
```
