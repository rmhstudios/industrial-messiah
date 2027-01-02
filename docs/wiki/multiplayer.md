<!-- from: scripts/client/features/gestures.gd Data.GESTURES native/src/figures.rs scripts/sim/parts/beckon.gd scripts/client/features/beckon.gd Data.BECKON scripts/sim/parts/votes.gd scripts/sim/vote.gd scripts/net.gd scripts/invite.gd scripts/account.gd scripts/online.gd scripts/sim/passing.gd scripts/client/voice.gd scripts/talk.gd scripts/client/menu.gd Data.CREWS Data.MAX_PLAYERS Data.RULES Data.FEALTY Data.MEASURES Data.VOTE_SHOWN scripts/crossing_line.gd scripts/client/hud.gd scripts/client/windows/crew.gd scripts/client/windows/invite.gd scripts/client/windows/rules.gd scripts/client/features/wire.gd -->
# Multiplayer

Up to 8 players share one garden, one store and one purse. Anybody can come in at any time.

A world lies either **on your computer** or **online**. An online world belongs to your RMH Studios account. It runs while at least one person is in it, on the computer of one of the players. When that one leaves, another takes over and everybody plays on.

![The page Worlds with your own worlds, who is in them and a field for a code](img/worlds.jpg)

## Sign in

Choose *Worlds* in the title menu, then *Sign in with RMH Studios*. Your browser opens. Say yes there within 5 minutes and go back to the game. *Sign out* is on the same page.

## Join a world

- **With a code or a link:** put it into *Code or link* and choose *Join*. A code looks like `KQ7M-2XHD`.
- **From the list:** *Everybody's* shows worlds that are open to all, those with people in them first. *Yours* shows your own and those you have been in. A lock means that there is a password.

Once you have been in a world, you need neither code nor password again, until the owner changes the password. *Manage*, *Remove* takes a world of somebody else off your list, and does not delete it.

## Start a world online

*Worlds*, *New world*:

| | |
|---|---|
| Open to | *Anyone with the code*, or *Everybody*: then it is in the list |
| Password | Asked of everybody who comes in for the first time, also in the list |
| Begin with | A new garden or one of your own saves. The save itself stays as it is |

To put a world online that you are playing, open the pause menu, *Crew, Invite friends*, *Put this world online*.

**Invite:** the pause menu, *Crew, Invite friends*, shows the code. *Copy link* copies an address of the website that does the same.

![Invite friends in an online world: the code and a button that copies the link](img/invite.jpg)

## Your online world

*Manage* beside one of your worlds:

- *Open to*, *Name* and *Password* can be changed. A new name or password counts once you choose *Save*. *Remove password* lets everybody in without one.
- *New code* makes the old code and its links worthless. Players who have been in stay welcome.
- *Earlier saves* goes back to one of the last ten, while nobody is in the world.
- *Delete* takes the world away for everybody, with its saves.

In the game, *Crew* in the pause menu has two more buttons for the owner. *Send away* is there while your computer runs the world, and that player can come back. *Ban* shuts somebody out of this world for good.

## Download a world

Everybody who has been in an online world can have a copy of it, not only the owner:

- **While you play:** the pause menu, *Crew*, *Download this world*. Choose where the file goes.
- **From the title menu:** *Worlds*, *Yours*, *Manage*, then *Download* for a file, or *Save a copy* to have it under *Continue* at once.

The host gets the world as it is at that moment. Everybody else gets its last save, at most a minute old. To play the file, choose *Continue*, *Import*, or drop it on the window there. It is then a world of your own, and nothing you do in it changes the online one. Come in under the same name as online to find your bed and gear.

You get no copy once the owner has shut you out. After a new password, join once with it first.

## When the host leaves

Everybody else sees a short pause and goes on where they stood, with what they carried. Vehicles, raids and serpents go on too. If somebody does not come back within a minute, what they carried goes into the stores.

If the host's game or line breaks off, the world goes on from its last save, which is at most a minute old.

If only your own line broke, you are back with the same host after some ten seconds, where you stood. What you carried is then in the stores.

## Without an account

- **Same network:** in a world on your computer open the pause menu, *Crew, Invite friends*, *Only your network*, *Open*. You can set a password. The others find it under *Worlds*. It ends when you leave.
- **A [dedicated server](#dedicated-server):** *Worlds*, then type its address, such as `203.0.113.9:24545`. If you are signed in, the field is behind *By address*.

If your line breaks, the game calls again by itself for a minute and a half and puts you back where you stood. *Leave* ends the wait. What you carried is then in the stores.

## A world grows with its crew

Every world begins with the numbers for one person. When a second person has played in it for an hour, it grows for good:

<!-- data:crews -->

|  | Raids reckon with | Manna in the garden | Talents for research, charters | Raids | Harvesters |
|---|--:|--:|--:|--:|--:|
| **Alone** | 1 | 9,000,000 | ×1 | ×1 | 10 |
| **Together** | 4 | 18,000,000 | ×2 | ×1.9 | 26 |

<!-- /data -->

What is taken doubles with what lies in the ground, so your rank and the way to the next stay as they are. A friend who only looks in for less than an hour changes nothing. Up to 8 players can be in any world. Raids also grow a little with the number of players who are there, and the houses bear more before they raid.

## If a friend cannot get in

Everybody needs the same version of the game. It [updates itself](settings.md#updates) at the next start, and if they differ, the message says who has the older one.

| Message | Meaning |
|---|---|
| Wrong password | Ask the owner. Capitals count |
| This crew has a password | Type it below the address |
| This crew is full | 8 players are in |
| Worlds of other players cannot be joined at the moment | The service of RMH Studios that connects players is off. Your own worlds work |
| The server that connects players does not answer | The service of RMH Studios is off, or your router or firewall blocks UDP ports 24600 to 25000. If nobody can join, it is the service. Try another network, or play [on your own network](#without-an-account) |
| Nobody can join: the server that connects players does not answer | The same, said to the host. Playing alone works |
| The host of this world cannot reach the server that connects players | It is the host's router or firewall that blocks these ports |
| The host of this world does not answer | The host's game or line has just broken off. Try again |
| This world is changing hosts | Another computer is taking it over. Try again in a moment |
| The owner of this world has banned you | It holds for this world only |
| You and the host both have the same version, but not the same build of it | Both should get the newest one |
| You joined this world from another computer | Your account is in this world on another computer, and that one goes on |
| No answer, by address | The server is off, or a router or firewall blocks UDP port 24545 |

Nobody has to forward a port for an online world, and no player ever learns the address of another. The world runs on the host's computer, and RMH Studios passes on what the games tell each other.

## Passwords

A password has up to 60 characters. The password of an online world goes to RMH Studios over an encrypted line. The one of a server or of a world on your network is never sent, only a proof that you know it. What the games tell each other while you play is not encrypted.

A [calling](callings.md) lets each of you be good at something else.

## Talking

| What | Key | Controller |
|---|---|---|
| Talk | hold **N** or the rear thumb button of the mouse | View + right trigger |
| Tongue of angels | **K** | View + B |
| Chat | **Enter** | View + A |

- Voices are at full loudness up to 9 m and fade until 42 m. Beyond that you hear them faintly on the wind. Two in the same serpent hear each other at full loudness. If only one of you is inside one, or somebody sits at a wheel, the voice is half as loud and fades within 17 m.
- A chat line has up to 160 letters. You can send ten at once, then one each second.
- Up to 4 people are heard at once. A player who speaks shines.
- With the **tongue of angels** the others hear your voice singing in a made-up language. Your words never leave your computer.
- *Settings*, *Sound* has push to talk, open microphone and off, the choice of microphone and a way to hear yourself. Use headphones with an open microphone.
- To mute somebody, open *Crew* in the pause menu. It lasts until you leave. *Voice off* there means that this person does not hear voices.

Write down who does what under [Tasks](staying-alive.md#tasks).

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

## Gestures

Hold **9** (View + D-pad left on a controller) for a wheel: **Wave**, **Nod**, **Bow**, **Cheer**, **Beckon** and **Sit**. Point at one with the mouse or the right stick and let go. A number from 1 to 6 picks at once.

- Your hands go empty while you make it, then take back what they held.
- You can wave, nod, cheer and beckon while you walk. Walking ends a bow and gets you up from sitting.
- You stay sitting until you move or do something else. Everything else ends by itself.
- You cannot gesture in deep water, in a vehicle or on a mount, while you carry somebody, or fallen. On the back of the Behemoth you can.
- [Pilgrims](pilgrims.md) who follow you copy you while you stand still.
- To cancel, let go with nothing picked, or press the right mouse button.

## The host

The host is the player who has the world on their computer. The host sets the world rules in the pause menu, under *Crew*, at any time, and everybody is told. All switches are on at first. You can also set them under *New expedition*.

| Rule | Off means |
|---|---|
| Pranks | Nobody can carry, throw or strike a friend, and nobody is made the [scapegoat](scapegoat-and-chronicle.md). See [Pranks and rescue](pranks-and-rescue.md) |
| Plagues | No [plagues](plagues.md) come |
| Anyone may eat of the forbidden fruit | Only the host may eat. See [Forbidden fruit](forbidden-fruit.md) |

### How hard the world is

Four more rules have strengths. *Usual* is what every number in this wiki is about.

| Rule | Choices | What it changes |
|---|---|---|
| Raids | None, Weak, Usual, Strong | How many raiders come, half as many to half as many again. *None*: no raid and no party comes |
| Serpents | None, Weak, Usual, Strong | How fast noise calls serpents and rogues, and how hard they bite. *None*: only a ram's horn calls one, and it bites as a weak one does |
| Manna for a rank | Less, Usual, More | 60% or 150% of the manna each [rank](manna-and-ranks.md) takes |
| Goods to build and research | Less, Usual, More | Half or one and a half times the goods for buildings, raising them, research, psalms, chariots, the stages of the [temple](temple.md) and the [offering](manna-and-ranks.md) for a rank. Talents stay the same |

- Your rank stays when *Manna for a rank* changes. You are then nearer to the next one, or farther from it.
- Taking a building down gives back what it costs now, but never more than the usual price.

The host can also rename [beasts](beasts.md) that others have named. On a dedicated server all this belongs to the player who has been there longest.

## Votes

A question appears at the left edge. Press the number of your answer. After that the number keys are for tools again. Only one question is asked at a time. To change your answer, open any window and click another one. With a controller hold View and press B.

A vote ends when everybody has answered or the time is up. Then you see for 6 seconds who chose what.

| Question | Time | Decided by |
|---|---|---|
| Keep the [seventh day](seventh-day.md) | 60 seconds | More yes than no |
| Work on during the rest | 60 seconds | More yes than no, silence is a no |
| Who shall bear the blame, see [Scapegoat](scapegoat-and-chronicle.md) | 30 seconds | Most votes, a tie means nobody |
| Let the [flood](flood.md) come | 60 seconds | Everybody has to agree |
| Declare war, ask for a [trial of arms](negotiations.md#a-trial-of-arms), ask a house for an oath or release it, see [Negotiations and war](negotiations.md#houses-sworn-to-you) | 30 seconds | More yes than no, silence does not count, a tie is a no |
| What the crew votes for in the [council of the houses](negotiations.md#the-council-of-the-houses) | 30 seconds | Most votes, a tie or silence leaves the vote as it was |
| Covenant for the next garden | 30 seconds | Most votes, a tie or silence takes the first one |

## Coming and going

- Join and leave at any time. You arrive at your [tent](tent.md) if you wake there, else at your bed, or at the cottage if you have none.
- A name has up to 20 letters. A second player of the same name gets a number behind it. Online you have the name of your account.
- When you leave, your pack goes into the stores.
- Your gear and bed stay yours. Online your account tells who you are, elsewhere your computer and name.
- Change your name, and what is yours comes along: gear, weapons, bed, tamed beast, watchmen. If another player goes by the old name too, you take copies of your gear and weapons, and the rest stays with that name.
- If the host of a world on their own computer leaves, it ends for everybody. An online world [goes on](#when-the-host-leaves).
- If a line breaks, the game notices after 20 to 40 seconds.
- Come back after a while, and a page tells you [what happened without you](while-you-were-away.md).

## A slow connection

What you do yourself happens at once on any connection. What the others do comes later the slower it is.

- **On the Crew page** in the pause menu the number beside a name is how long their line takes to the host and back. Beside the host it is yours. Up to about 150 ms you notice nothing.
- **Under the radar** *Slow connection* appears while your own line takes more than 400 ms, or far longer than it does at its best. A download or a video on the same line is the usual cause.
- *The host does not answer* means that nothing has come from the host for 3 seconds.

## Dedicated server

A server keeps a world open without a host. It rests while nobody is on it.

```bash
./IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Garden"
```

`--crew 1` begins as a world that has grown, `--crew 0` as one for one person. The same name goes on with the same world. Everything else is in [the server guide](../SERVER.md).

[All pages](README.md) · [Pranks and rescue](pranks-and-rescue.md) · [Scapegoat and chronicle](scapegoat-and-chronicle.md) · [Settings](settings.md) · [Controls](controls.md)
