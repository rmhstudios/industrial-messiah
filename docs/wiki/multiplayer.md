<!-- from: scripts/sim/parts/beckon.gd scripts/client/features/beckon.gd Data.BECKON scripts/sim/parts/votes.gd scripts/sim/vote.gd scripts/net.gd scripts/invite.gd scripts/client/voice.gd scripts/talk.gd scripts/client/menu.gd Data.CREWS Data.MAX_PLAYERS Data.RULES Data.VOTE_SHOWN -->
# Multiplayer

Up to 8 players share one garden, one store and one purse. One of you hosts, and the world is saved on that computer.

## Host a world

1. Choose *New expedition* or load a world, and switch on *Let others join*. Choosing *Group* switches it on by itself.
2. Or open a running world: pause menu, *Invite friends*, *Open to friends*. Here you can also set a password and the port.
3. Copy the address that is shown and send it to your friends.

*Continue* starts a world closed. Open it from the pause menu.

## Join a world

Choose *Join a crew*, enter the address and, if there is one, the password. An address looks like `203.0.113.9:24545`. Games in your own network are listed and need no address.

Everybody needs the same version and build of the game. If they differ, the message says who has the older one. The game [updates itself](settings.md#updates) at the next start.

## Crew size

<!-- data:crews -->

| Size | Players | Manna in the garden | Talents for research, charters | Raids | Harvesters |
|---|--:|--:|--:|--:|--:|
| **Solo** | 1 | 9,000,000 | ×1 | ×1 | 10 |
| **Group** | 4 | 18,000,000 | ×2 | ×1.9 | 26 |

<!-- /data -->

You choose the size when you start a world, and it cannot be changed later. Any world still takes up to 8 players. Raids also grow a little with the number of players who are there, and the houses bear more before they raid.

## If a friend cannot get in

The game uses **UDP port 24545**. TCP is not needed.

1. Leave *Open the port on my router (UPnP)* on. Many routers then open the port by themselves.
2. If that fails, forward UDP 24545 in your router to the address of your computer. *Invite friends* names it.
3. Allow the game in your firewall. On Windows: Windows Security, Firewall, Allow an app.
4. Check that you all have the same version.
5. If a second router stands in front of yours, it has to forward the port too.
6. If your provider shares one address between several customers, no port can be opened. Use a VPN such as Tailscale, or a [dedicated server](#dedicated-server).

| Message | Meaning |
|---|---|
| No answer | The world is closed, or a router or firewall blocks the port |
| Answered, but sent no world | Usually different versions |
| This crew is full | 8 players are in |
| Wrong password | Ask the host. Capitals count |

Your own public address often does not work from inside your own network. Use the list of games there.

## Passwords

A password has up to 60 characters. It is never sent over the network, only a proof that you know it. The rest of the traffic is not encrypted.

## Talking

| What | Key | Controller |
|---|---|---|
| Talk | hold **N** or a thumb button of the mouse | View + right trigger |
| Tongue of angels | **K** | View + B |
| Chat | **Enter** | View + A |

- Voices are at full loudness up to 9 m and fade until 42 m. Beyond that you hear them faintly on the wind. In the same vehicle you always hear each other well.
- Up to 4 people are heard at once. Whoever speaks shines.
- With the **tongue of angels** the others hear your voice singing in a made-up language. Your words never leave your computer.
- *Settings*, *Sound* has push to talk, open microphone and off, the choice of microphone and a way to hear yourself. Use headphones with an open microphone.
- To mute somebody, open *Crew* in the pause menu. It lasts until you leave. *Voice off* there means that this person does not hear voices.

## Look here

Hold **5** (View + RB on a controller), look at what you mean and let go. A light stands there for 8 seconds in your colour, with your name and what it is. It shows on the map and the radar too.

- You can point at the ground, a building, a raider, a serpent, a vehicle, a beast or a friend. A machine that stands still says why.
- While you hold the key you read what you would point at.
- You cannot point through ground, walls or roofs, nor further than you see, 300 m at most.
- A light on something that moves goes with it, and goes out when it is gone.
- You have one light at a time, and can point three times in ten seconds.
- Your colour is that of your robe. If it has none, or somebody wears the same, you get another.
- Fallen or swallowed you cannot point.
- To cancel, open a window while you hold the key.

## The host

The host sets the world rules in the pause menu at any time, and everybody is told. All are on at first.

| Rule | Off means |
|---|---|
| Pranks | Nobody can carry, throw or strike a friend. See [Pranks and rescue](pranks-and-rescue.md) |
| Plagues | No [plagues](plagues.md) come |
| Anyone may eat of the forbidden fruit | Only the host may eat. See [Forbidden fruit](forbidden-fruit.md) |

The host can also rename [beasts](beasts.md) that others have named. On a dedicated server all this belongs to whoever has been there longest.

## Votes

A question appears at the left edge. Press the number of your answer. After that the number keys are for tools again. To change your answer, open any window and click another one. With a controller hold View and press B.

A vote ends when everybody has answered or the time is up. Then you see for 6 seconds who chose what.

| Question | Time | Decided by |
|---|---|---|
| Keep the [seventh day](seventh-day.md) | 60 seconds | More yes than no |
| Work on during the rest | 60 seconds | More yes than no |
| Who shall bear the blame, see [Scapegoat](scapegoat-and-chronicle.md) | 30 seconds | Most votes, a tie means nobody |
| Let the [flood](flood.md) come | 60 seconds | Everybody has to agree |
| Covenant for the next garden | 30 seconds | Most votes, a tie or silence takes the first one |

## Coming and going

- Join and leave at any time. You arrive at your bed, or at the cottage if you have none.
- When you leave, your pack goes into the stores.
- Come back from the same computer with the same name, and your gear and bed are still yours.
- If the host leaves, the session ends for everybody. The world stays with the host.
- If a line breaks, the game notices after 20 to 40 seconds.

## Dedicated server

A server keeps a world open without a host. It rests while nobody is on it.

```bash
./IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Garden"
```

`--crew 0` is Solo, `--crew 1` is Group. The same name goes on with the same world. Everything else is in [the server guide](../SERVER.md).

[All pages](README.md) · [Pranks and rescue](pranks-and-rescue.md) · [Scapegoat and chronicle](scapegoat-and-chronicle.md) · [Settings](settings.md) · [Controls](controls.md)
