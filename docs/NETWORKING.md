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
| host to client | people and what they steer (`Wire.pack_people`) | 30 Hz | 4, unreliable |
| host to client | everything else that moves (`Wire.pack_ents`) | once per tick, 10 Hz | 1, unreliable |
| host to client | belt items, packed by Rust | 5 Hz | 2, unreliable, zstd |
| host to client | `me`: your health, pack, water | when it changes, up to 10 Hz | 0, reliable |
| host to client | `state`: stores, prices, power, players | 2 Hz, and within 0.1 s of a request | 0, reliable |
| host to client | buildings, effects, toasts, spice changes | when they happen | 0, reliable |

Movement never shares a channel with reliable messages: a lost request would hold it back. Movement packets stay below 1200 bytes, so none is split on the way.

**Joining** sends the seed, the building list and compressed spice amounts. Terrain is rebuilt from the seed on every machine, so it must stay deterministic: no platform dependent maths in `native/src/terrain.rs` or `noise.rs`.

**Belts** are simulated only on the host. Clients get each belt's items and move them forward between updates.

**Discovery**: the host broadcasts on UDP 24546 every 2 seconds. **UPnP** is optional and off by default.

**Saves** are `user://saves/NAME.sav`: a magic number, a size and a zstd block of `Sim.to_save()`. They are written to a temporary file and renamed, so a crash cannot leave half a save. Autosave is every 3 minutes and on exit.

## Testing

Both tests run through `tools/lag_proxy.py`, which delays, shuffles and drops packets. Default: 150 ms ping, uneven, 2 % lost. Change it with `LAG`, `JITTER` and `LOSS`.

- `tests/feel.sh`: how long actions take and how evenly others move. Before clients were trusted: 13 % stuttering frames and 200 to 225 ms per action. Now: 1 to 2 % and none.
- `tests/net.sh`: 8 clients build, fight and chat. All worlds must be identical and no guess may be left over.

## Discord

`native/src/discord.rs` owns the pipe to the Discord app on its own thread. `scripts/client/discord.gd` decides what to say: rank, spice sold, what you are doing and where, the vehicle, raids, crew size, time played. No SDK. `tests/discord.sh` runs two real games against a stand-in for the app.

**Setting it up.** Create an application at <https://discord.com/developers/applications>. Its name is what Discord shows after "Playing". Put its *Application ID* in `project.godot` under `discord/application_id`. The ID is public, it is not a key. While it is empty the feature and its setting are hidden. `MESSIAH_DISCORD_ID` overrides it for tests. The pictures come from `docs/discord/` and `assets/icons/` on `main`, so a renamed file there breaks the status of released builds.

**Invitations.** Discord hands a text of at most 128 letters from the host to whoever accepts. Ours is the list of the host's addresses, public one first, sent to the crew as `party`, so everyone in it can invite. `Net.join_any` tries them in turn, starting with those on a shared home network. `Invite.read` lets nothing but addresses through. Joining a friend saves and leaves the running expedition.

The public address comes from the router (UPnP). If the port was opened by hand, one question to `stun.cloudflare.com` finds it, only while invites are on. Nothing relays traffic: without UPnP, a hand-made port rule or a VPN, friends outside your home cannot connect.

**Starting from an invitation.** `DiscordPipe.register` tells Windows, macOS or Linux how to start the game for this user account. Discord then repeats the invitation once the game has connected.
