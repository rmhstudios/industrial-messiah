# Industrial Messiah

A desert automation sandbox for 1 to 8 players. Sift spice by hand, then drive a harvester, then build the factory that does it for you. Feed the sandworms or fight them. Hold off four great houses. The desert fills up again behind you, so the factory can grow for as long as you like. Become the one they were waiting for.

![A harvester at work](media/harvester.jpg)

| | |
|---|---|
| ![A sandworm rises](media/worm.jpg) | ![Refinery row](media/refinery.jpg) |
| ![Riding a worm](media/ride.jpg) | ![Night raid](media/raid.jpg) |

Rendered in the engine. These pictures use ray tracing.

## Play

Download a build from [Releases](../../releases). Numbered versions are the ones to play. `latest` is rebuilt after every change to `main`.

- **Windows**: unzip, run `IndustrialMessiah.exe`. SmartScreen will warn because the build is not signed. Choose *More info*, *Run anyway*.
- **macOS** 13 or newer on Apple silicon: unzip, right click the app, *Open*. If macOS still refuses, allow it under *Privacy & Security*.
- **Linux**: unpack, run `./IndustrialMessiah.x86_64`.

Needs a graphics card with Vulkan 1.2 (Metal on Mac). Ray tracing needs an RTX 20, RX 6000, Arc or newer card on Windows or Linux, or any Apple chip. M3 and later have hardware for it.

| Key | | Key | |
|---|---|---|---|
| WASD, Shift, Space | walk, run, jump | B | build |
| Ctrl | sandwalk, attracts no worms | R / X | rotate / dismantle |
| Left mouse | dig, cut. Hold for a slow blade | T, P, M, I, J | research, market, map, stores, deeds |
| Right mouse | guard. Late guards parry | E | use, enter, leave |
| Alt | roll | F | autopilot, in a harvester |
| N, or the thumb button of the mouse | hold to talk | K | speak Zhurakh |
| 1, 2, 3 or Q | sword, tool, hands | V, Tab | first or third person, overview |
| H | plant a drumstake | L | call the airlifter for a giant harvester |

**You start with nothing but a shack in a box.** Press B, choose *Base*. Everything you own fits in what you build: racks and silos for stores, a mast to trade, a bunk to wake in. Rubble can be mended for half the price.

**Work happens at stations.** You can read the research list anywhere, but learning needs a research station. Harvesters come out of a garage, ornithopters and giants land at an airfield, and at a workshop everyone makes their own blade, shield, water bag and worm hooks.

**Shields stop fast blades.** Hold the attack for a slow one.

**With a controller** everything works too, menus included. Press any button and the hints change over. PlayStation names are in brackets where they differ.

| Button | On foot | Building | Harvester | Ornithopter |
|---|---|---|---|---|
| Left stick | walk, gently or fast | walk | drive | throttle, sideways |
| Right stick | look | aim | look | look, steer |
| Left stick, pressed | run until you stop | run | | |
| Right stick, pressed | overview | overview | | |
| A (Cross) | jump | place. Hold and look for a line | dig | |
| B (Circle) | roll | done | | |
| X (Square) | use, enter, leave | rotate | leave | leave |
| Y (Triangle) | sword, tool, hands | rotate back | autopilot | |
| RT (R2) | dig, cut. Hold for a slow blade | place | forward | climb |
| LT (L2) | guard. Late guards parry | done | back | descend |
| LB (L1) | build menu | build menu | build menu | build menu |
| RB (R1) | sandwalk. With the left stick pressed: kneel | sandwalk | | |
| D-pad up, down | camera closer, farther. Closest is first person | same | same | same |
| D-pad left, right | dismantle, shield | dismantle, shield | airlifter (giants), shield | shield |
| Start (Options) | menu | menu | menu | menu |
| View (Create) | map | map | map | map |

While dismantling, RT or A takes a building away and B ends it. On a worm, either stick steers and X lets go. Hold View for more: D-pad for research (up), market (right), stores (down) and deeds (left), A to chat, Y to hide the interface, RB for a picture, LT to call the airlifter, RT to talk for as long as you hold it, B to speak Zhurakh.

| In windows | |
|---|---|
| D-pad, left stick | move, change a slider or option |
| A, B | choose, back |
| LB, RB | tabs |
| LT, RT | next window |
| Right stick | scroll. On the map: zoom, and the left stick moves it |
| Start | close |

A on a text field opens letters to type with. If the controller comes loose while you play alone, the world waits.

### With friends

*New expedition*, switch on *Let others join*. People on your network see you under *Join a crew*. Over the internet, forward UDP 24545 or switch on UPnP and share your address.

**Talk to each other** with N. Close by you hear a voice from where it is, further off by radio. With *Zhurakh* on, the others hear an old desert tongue in your voice instead of your words. Turning the microphone off, leaving it open and hearing yourself are under *Settings*, *Sound*. Mute someone under *Crew* in the pause menu.

In a running expedition, *Invite friends* in the pause menu shows the address.

For an always-on world:

```bash
./IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Erg"
```

Started again with the same name, it goes on with the same world. `--fresh` starts a new one. While nobody is on it, the world waits. Setting one up: [docs/SERVER.md](docs/SERVER.md).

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
