# Contributing

1. Read `CLAUDE.md`, then the document for your area.
2. Make the change. Keep functions short and lines dense, as in the code around you. Comments say why.
3. Run `tools/check.sh` and `tests/run.sh`. Then, by area: numbers, `tests/balance.sh`. Client, `tests/opening.sh`. Messages, `tests/net.sh`. Visuals, `tools/shot.sh` and look at the picture.
4. Open a pull request. CI repeats all of this, builds for three systems and starts each build once.
