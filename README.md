# Industrial Messiah

A desert automation sandbox for 1 to 8 players. Sift spice by hand, then drive a harvester, then build the factory that does it for you. Feed the sandworms or fight them. Hold off four great houses. Sell every last grain on the planet, and become the one they were waiting for.

![A harvester at work](media/harvester.jpg)

| | |
|---|---|
| ![A sandworm rises](media/worm.jpg) | ![Refinery row](media/refinery.jpg) |
| ![Riding a worm](media/ride.jpg) | ![Night raid](media/raid.jpg) |

Rendered in the engine. The harvester and refinery pictures use ray tracing.

## Play

Download a build from [Releases](../../releases). Numbered versions are the ones to play. `latest` is rebuilt after every change to `main`.

- **Windows**: unzip, run `IndustrialMessiah.exe`. SmartScreen will warn because the build is not signed. Choose *More info*, *Run anyway*.
- **macOS** 13 or newer on Apple silicon: unzip, right click the app, *Open*. If macOS still refuses, allow it under *Privacy & Security*.
- **Linux**: unpack, run `./IndustrialMessiah.x86_64`.

Needs a graphics card with Vulkan 1.2 (Metal on Mac). Ray tracing needs an RTX 20, RX 6000, Arc or newer card on Windows or Linux.

| Key | | Key | |
|---|---|---|---|
| WASD, Shift, Space | walk, run, jump | B | build |
| Ctrl | sandwalk, attracts no worms | R / X | rotate / dismantle |
| Left mouse | dig, cut. Hold for a slow blade | T, P, M, I, J | research, market, map, stores, deeds |
| Right mouse | guard. Late guards parry | E | use, enter, leave |
| Alt | roll | F | autopilot, in a harvester |
| 1, 2, 3 or Q | sword, tool, hands | V, Tab | first or third person, overview |
| H | plant a drumstake | | |

**Shields stop fast blades.** Hold the attack for a slow one.

### With friends

*New expedition*, switch on *Let others join*. People on your network see you under *Join a crew*. Over the internet, forward UDP 24545 or switch on UPnP and share your address.

In a running expedition, *Invite friends* in the pause menu shows the address. With Discord open, friends can join from your status.

For an always-on world:

```bash
./IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Erg"
```

Started again with the same name, it goes on with the same world. `--fresh` starts a new one.

Every expedition keeps earlier copies of itself: *Load*, *Earlier*.

## Develop

You need [Godot 4.8](https://godotengine.org) and [Rust](https://rustup.rs).

```bash
tools/build_native.sh
```

```bash
godot --path . -e
```

Then read [CLAUDE.md](CLAUDE.md) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). To publish a new version, raise `VERSION` in `scripts/data.gd` and merge to `main`: CI puts builds for all three systems under Releases.
