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
| client to host, host to those who listen | voices, 40 ms each | 25 Hz while someone speaks | 5, unreliable, not in order |
| both | who listens to voices (`_listen`, `ears`) | when it changes | 0, reliable |
| host to client | `state`: stores, prices, power, players | 2 Hz, and within 0.1 s of a request | 0, reliable |
| host to client | buildings, effects, toasts, spice changes | when they happen | 0, reliable |

Movement never shares a channel with reliable messages: a lost request would hold it back. Movement packets stay below 1200 bytes, so none is split on the way.

**Joining** sends the seed, the building list and compressed spice amounts. Terrain is rebuilt from the seed on every machine, so it must stay deterministic: no platform dependent maths in `native/src/terrain.rs` or `noise.rs`.

**Belts** are simulated only on the host. Clients get each belt's items and move them forward between updates.

**Discovery**: the host broadcasts on UDP 24546 every 2 seconds. **UPnP** is optional and off by default.

**Saves** belong to the host. See `docs/ARCHITECTURE.md`, "Saves".

## Voices

| Where | What |
|---|---|
| `native/src/voice.rs` | microphone to packets, packets to the ear, the radio |
| `native/src/tongue.rs` | Zhurakh |
| `native/src/mic.rs` | the microphone of a Mac. On other systems Godot opens it |
| `scripts/client/voice.gd` | when the microphone is open, what is played where |
| `scripts/talk.gd`, `scripts/net.gd` | what the host lets through |

**The microphone** opens with the first press of the key and closes 20 s after the last word, so that not every sentence waits for it. It never opens while voices are off or nobody in the crew listens. While it is open and the key is up, the sound is thrown away in the same frame. Nothing is written down anywhere, on any machine. *Hear yourself* in the settings opens it too, and then nothing is sent.

**A packet** is 40 ms of Opus at 16 kHz behind 3 bytes: flags with the number of the sentence, and the place in it. It carries a rough copy of the one before, which fills the gap when that is lost. Pauses are not sent. The listener waits 60 ms before the first sound, up to 240 ms on an uneven line, and goes back when it calms down. What comes too late is dropped, what is missing is carried over with the last tone, never waited for.

**The host** never opens a packet. It checks size (160 bytes at most) and kind, puts the sender's number on it itself, and passes it to those who listen. Everyone has a budget of 32 packets a second and 16 at once, everything above is dropped, and no more than 4 speak at the same time. So one player can cost another at most 55 kbit/s, whatever they send. The decoder of a listener is fed only what passes the same check, and has been tried with 400,000 broken packets.

| Crew of 8 | From the host | To the host | To a player | From a player |
|---|---|---|---|---|
| one speaks | 200 kbit/s | 28 | 28 | 28 |
| four speak, the most there can be | 790 kbit/s | 110 | 110 | 28 |

With all headers. 100 bytes of the 140 in a packet are voice. Measured by `tests/voice.sh`. Voice costs a speaker 1 to 3 % of one core, and a listener 0.2 to 0.5 % per voice.

**Near and far.** Up to 9 m a voice comes from the body of the speaker at full strength, at 42 m it is gone. From 19 m on the radio takes over: narrow, pressed, with dust in it, the same everywhere. A cabin between two people halves the voice and brings the radio closer. In the same vehicle there is neither distance nor radio.

### Zhurakh

*Speak Zhurakh* turns a voice into an old desert tongue. **It happens on the machine of the speaker, before anything is packed.** The words never leave it, so no listener, host or changed client can get them back. That is also why nobody can choose to hear them plain.

No speech is recognised. Every 10 ms the voice gives its pitch, loudness and breath, and where a syllable begins. Each of those becomes a syllable of a Zhurakh word drawn by lot. It is spoken with the speaker's own vocal cords, taken from their sound, through a throat of their length. So tune, rhythm, pauses and voice stay, only the words change. It adds 60 ms.

Throat and sand: q, kh and gh far back, rolled r, no f, l, p, v or w. A syllable is a consonant, one of five vowels and sometimes one more consonant. Small words stand between the large ones.

| Small words | ka *and*, ur *of*, zha *the*, eh *you hear*, im *in*, na *not*, ghu *towards* |
|---|---|
| Land | rakh *sand*, zhu *breath*, khar *rock*, zho-qu *spice*, mu-rokh *worm*, teq *water*, ghar *cave*, a-khem *sun*, zu-rakh *dune*, dhu-ma *night*, qa-shin *wind*, he-rukh *storm*, sha-ghur *deep sand* |
| People | to-kha *brother*, ne-qash *stranger*, ba-rukh *elder*, i-zhem *child*, ghu-rosh *enemy*, qe-tekh *blade*, ha-zhar *home*, mi-ruq *eye*, u-khar *hand*, za-ghen *blood*, tor *strong*, qosh *silent*, dhakh *dead* |
| Work | gha-ra-qu *harvester*, khu-re-sham *promise*, a-zhu-rekh *prayer*, to-gha-rim *journey*, ne-khu-ra *danger*, sho-ra-keq *drumstake*, du-gha-mesh *burden*, hu-ra *go*, ke-zhu *wait*, ma-gho *dig* |
| Rest | qu-ram *great*, sha-ze *small*, bo-rekh *old*, ghe-ruz *red*, ta-qom *one*, zhe-khan *many*, o-ghar *under*, re-khu *listen*, khim *yes* |

Zhu-rakh is *breath of the sand*.

## Testing

These tests run through `tools/lag_proxy.py`, which delays, shuffles and drops packets. Default: 150 ms ping, uneven, 2 % lost. Change it with `LAG`, `JITTER` and `LOSS`.

- `tests/feel.sh`: how long actions take and how evenly others move. Before clients were trusted: 13 % stuttering frames and 200 to 225 ms per action. Now: 1 to 2 % and none.
- `tests/voice.sh`: one speaks, two listen, one has voices off, one floods the host.
- `tests/net.sh`: 8 clients build, fight and chat. All worlds must be identical and no guess may be left over.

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
