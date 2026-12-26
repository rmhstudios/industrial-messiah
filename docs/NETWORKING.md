# Networking

ENet over UDP 24545, up to 8 players. **Rule: nothing a player does may wait for the line.** This is a co-op game, so each machine is trusted with its own player. The host keeps the shared world: stores, factory, enemies, worms, research.

## Who decides

| Thing | Decided by |
|---|---|
| Walking, driving, flying, riding a worm | The player's machine. The host takes the position it is sent |
| Whether your sword hits | Your machine, by what you see (`EntView.cut`). The host takes the list of ids |
| Whether a blow hits you, or was dodged, blocked or parried | Your machine (`World._struck`). The host only announces a `strike` |
| Building, removing, turning, recipes, trade, unloading | Shown at once by `Guess`, confirmed or taken back by the host |
| Getting in and out, mounting, letting go | Happens at once. The host answers only if it disagrees |
| Where you are while a friend carries you or you sit on something | What holds you. The host ignores the place you send, but still takes view and pose |
| Everything else | The host |

`Sim.trust` turns this on. It is off in unit tests and scripted scenes, where the sim judges alone.

**Guesses** (`scripts/client/guess.gd`). Every request has a number, and `state` and `me` say how many the host has handled. A guess with a higher number is laid over the host's figures, one with a lower number is dropped. Buildings that are not confirmed have ids from `Guess.TEMP`. The host's own client does not guess.

A new action needs: a case in `Sim.request`, and if the player would notice a 150 ms wait, a case in `Guess.act`.

## Showing what others do

`Track` (`scripts/client/track.gd`). Every position carries the time at which it was true **on the sender's clock**. A `Beat` per sender plays those times back a little late, 60 to 150 ms depending on how uneven the line is, and changes pace by at most 8 %. Between positions the path is a curve. If a packet is missing it carries on for up to 0.25 s and then slides to the truth.

What a player drives or rides runs on that player's clock, so it moves as evenly as they do. Never set the position of something from a message directly, push it into its track.

## Messages

| Direction | What | Rate | Channel |
|---|---|---|---|
| client to host | `send_state`: position, view, pose, flags, what is steered, time | 30 Hz | 3, unreliable ordered |
| client to host | `request(action, args)` | on use | 0, reliable |
| host to client | people, what they steer and what holds them (`Wire.pack_people`), 61 bytes each | 30 Hz | 4, unreliable |
| host to client | everything else that moves (`Wire.pack_ents`) | once per tick, 10 Hz | 1, unreliable |
| host to client | belt items, packed by Rust | 5 Hz | 2, unreliable, zstd |
| host to client | `me`: your health, pack, water | when it changes, up to 10 Hz | 0, reliable |
| host to client | `state`: stores, prices, power, players | 2 Hz, and within 0.1 s of a request | 0, reliable |
| host to client | `held [on, seat, pos, seq]`: something gives you your place, or with `on` 0 you walk again from `pos`. Only to whom it concerns. `seq` is the number of your last request it takes in, older ones are dropped (`Player.told`) | when it happens | 0, reliable |
| client to host | `leave_seat []`: getting off a seat. Not off a friend, nor out of a serpent | on use | 0, reliable |
| client to host | `seated []`: asks for a `held`, whatever it says. `Player.climb` sends it after every request to get on or off | on use | 0, reliable |
| host to client | buildings, effects, toasts, spice changes | when they happen | 0, reliable |

Movement never shares a channel with reliable messages: a lost request would hold it back. Movement packets stay below 1200 bytes, so none is split on the way.

**Joining** sends the seed, the building list and compressed spice amounts. Terrain is rebuilt from the seed on every machine, so it must stay deterministic: no platform dependent maths in `native/src/terrain.rs` or `noise.rs`.

**Names** are what gear, beds, votes and messages go by, so `Sim.join` makes them distinct, whatever the case of the letters: the second Asher is "Asher 2". `Net.my_name` is only what somebody asked for. What you are called is in the state: `w.my_stat()[1]`.

**Different builds.** `_hello(name, version)` keeps its two arguments for good. Godot drops a call with another number of them, and the guest would hang on "Connecting". Anything new to say goes behind the version, separated by a space. Either side is told when the other is older or newer, `test_hello` in `tests/cockpit_test.gd` tries all four pairs.

**Coming back.** Every machine has a random id (`Settings.me`), sent with `_hello`, behind the version. Only the host hears it: with it one could take somebody's place. The world and its save keep a hash instead (`Sim.folk_key`), which is of no use for that. `Sim.folk` remembers for the last 64 which name was asked for and which was given, and it is saved, so "Asher 2" is "Asher 2" again and finds their gear. Nobody's name is kept free while they are away. If the id is still in the world and its connection has said nothing for 2 s, that game has crashed: it leaves, and the new one takes its place (`Net._again`). If it still speaks, somebody has started the game twice on one machine, and the second one is a stranger with a number. Games started with `--name` or `--nosave` have no id unless `--id` gives one.

**Belts** are simulated only on the host. Clients get each belt's items and move them forward between updates.

**Discovery**: the host broadcasts on UDP 24546 every 2 seconds. **UPnP** is optional and off by default.

**Saves** belong to the host. See `docs/ARCHITECTURE.md`, "Saves".

## Testing

These run through `tools/lag_proxy.py`, which delays, shuffles and drops packets. Default: 150 ms ping, uneven, 2 % lost. Change it with `LAG`, `JITTER` and `LOSS`.

- `tests/feel.sh`: how long actions take and how evenly others move. Before clients were trusted: 13 % stuttering frames and 200 to 225 ms per action. Now: 1 to 2 % and none.
- `tests/net.sh`: 8 clients build, fight and chat. All worlds must be identical and no guess may be left over.
- `tests/crew.sh [scene ...]`: a host and a guest play a scene from `tests/crew/` together. On a straight line unless `LAG` is set. Anything that two people do to each other gets a scene. What a scene can do: `tests/crew_bot.gd`.

## Discord

`native/src/discord.rs` owns the pipe to the Discord app on its own thread. `scripts/client/discord.gd` decides what to say. No SDK, and no invitations: Discord only opens those to approved applications.

| Line | Says |
|---|---|
| First | what you do and where, then the most pressing trouble: a worm close by, a raid, a storm. `doing()`, `danger()`, `place()` |
| Second | rank and the way to the next one, crew size when others can join. `rank()` |
| Over the large picture | planet, spice taken, buildings, harvesters, money. `works()` |
| Over the small picture | the vehicle's hopper, the pack, the machine or building in hand, raids won |

`doing()` goes from the most to the least urgent, first match wins. A new vehicle, window or activity needs a line there and one in `status()` of `tests/client_bot.gd`. Work counts for 12 s after the last move and windows after 2.5 s, so the text stays calm. `tests/discord.sh` takes a real game through every situation, beside a stand-in for the app.

**Setting it up.** Create an application at <https://discord.com/developers/applications>. Its name is what Discord shows after "Playing". Put its *Application ID* in `project.godot` under `discord/application_id`. The ID is public, it is not a key. While it is empty the feature and its setting are hidden. `MESSIAH_DISCORD_ID` overrides it for tests. The pictures come from `docs/discord/` and `assets/icons/` on `main`, so a renamed file there breaks the status of released builds.
