# Who decides and what others see

## Who decides

| Thing | Decided by |
|---|---|
| Walking, driving, flying, riding a worm | The player's machine. The host takes the position it is sent |
| Whether your sword hits | Your machine, by what you see (`EntView.cut`). The host takes the list of ids |
| Whether a blow hits you, or was dodged, blocked or parried | Your machine (`World._struck`). The host only announces a `strike`, with the moment it falls |
| Building, removing, turning, recipes, trade, unloading | Shown at once by `Guess`, confirmed or taken back by the host |
| Getting in and out, mounting, letting go | Happens at once. The host answers only if it disagrees |
| Who lifts whom, how long, what a sale pays | The host. The carrier sees the lift at once, and it falls back if the host says nothing |
| The way of somebody who was thrown or struck with the jawbone, or who lies in a stream | Their own machine |
| Whom your jawbone meets | Your machine, by what you see. The host takes the lists and refuses who rests or wants no pranks |
| Whether that blow was parried | The machine of whoever was struck. The host waits `Data.JAWBONE.answer` seconds for its word, then the blow is forgotten |
| Whether you pin bells from behind, on broken steps | Your machine. The host checks that you are close |
| Where a chariot is | The host. Every client has the same track (`Factory.rails`), is told each way once, and moves the chariot along it by itself |
| Where it is while you hold its reins | Your machine: `chariot_pull` tells the host, and the picture is drawn gently to its answer |
| Whether a chariot runs you over | Your machine, by what you see. The host refuses who is more than 12 m away, rests or wants no pranks |
| Whether a serpent swallows you or you rolled out of its jaws | The machine of whoever is bitten. The host waits 3 seconds for its word, then the bite is forgotten |
| How long you knelt to raise somebody or to make a serpent cough | Your machine. The host checks where you are, and whether an enemy is too near |
| Where you are while a friend carries you or you sit on something | What holds you. The host ignores the place you send, but still takes view and pose |
| Everything else | The host |

**A blow counts as you saw it** (`World.stood`). `strike` and `gulp` name the moment of the host in which they fall. Your machine waits until that moment is on your screen, then asks how you stood: where, whether you dodged, whether your blade was up. It remembers the last 1.5 seconds of that, because a lost packet is sent again and its blow then arrives after you saw the swing. Without that a dodge in time could be none. A blow older than that is forgotten: it is better to miss one than to be struck by nothing.

**Why the machines do not compute the same world.** Such a game (lockstep) sends only what everybody presses, and nobody may go on before the presses of all are there. So every step would wait for the slowest line, and a small difference in arithmetic between two processors would tear the worlds apart. Here nobody waits. The machines may differ for a moment, and the host's word sets them right.

`Sim.trust` turns this on. It is off in unit tests and scripted scenes, where the sim judges alone.

**Guesses** (`scripts/client/guess.gd`). Every request has a number, and `state` and `me` say how many the host has handled. A guess with a higher number is laid over the host's figures, one with a lower number is dropped. Buildings that are not confirmed have ids from `Guess.TEMP`. A signal lamp takes the place of a tile of track, so its guess keeps that tile (`repair._under`) and lays it again when the host refuses. The host's own client does not guess.

A new action needs: a case in `Sim.request`, and if the player would notice a 150 ms wait, a case in `Guess.act`.

### What is checked all the same

Trust ends where one player could spoil the game of another. Nobody is asked whether they cheat, but nobody's game may end and nothing impossible may stay in the world.

| Comes from | Checked |
|---|---|
| A guest, any request | `Wire.sane`: every number finite, every place within `FAR` of the middle. Else nothing happens |
| A guest, where they are | `Wire.stands`: the same, and the right kind in each place |
| A host, packed rows | The size it names before room is made for it, and whether all of it is there |
| A host, bytes for the Rust core | Only whole rows, and cells that exist |
| Anybody, voices | Size and order before the decoder sees them |

`tests/hostile.sh` sends both sides everything there is with anything in it.

**Saves** belong to the host. See `docs/architecture/saves.md`, "Saves".

## How much a guest may ask

`Allowance` counts for each guest what reaches `Net._req`: 60 requests a second and 600 at once, which is more than what a line held back for ten seconds. Words to everybody have 1 a second and 10 at once of their own, and no request is larger than 64 KiB. What is too much is not done, but `P.seq` goes up all the same, or the guesses of that guest would never settle. Whoever is 3000 requests over without a rest is sent away and reads why. Voices have a budget of their own, see `Talk.may`.

Something new that a client sends by itself and often belongs into `send_state` or has to stay far below this.

## Showing what others do

`NativeTrack` (`native/src/track.rs`). Every position carries the time at which it was true **on the sender's clock**. A `NativeBeat` per sender plays those times back a little late, 60 to 150 ms depending on how uneven the line is, and changes pace by at most 8 %. Between positions the path is a curve. If a packet is missing it carries on for up to 0.25 s and then slides to the truth.

What a player drives or rides runs on that player's clock, so it moves as evenly as they do. Never set the position of something from a message directly, push it into its track.

**Belts** are simulated only on the host. Clients get each belt's items and move them forward between updates.

## On the deck

**On the deck everything counts from the hull.** Seat 255 (`Sim.WALKS`) says that somebody walks on the Behemoth. Their place and view are then sent, relayed and buffered in the frame of its hull, never in that of the world. The hull is shown a moment late, by another delay than people are, and at 5 m/s 100 ms of that are half a metre: with places in the world everyone up there would slide to and fro and sink into the floor. So each machine sets people on the hull as it shows it, and whoever stands still stands still for all. Whoever climbs on or leaves changes the frame, and their track starts anew. As each machine has the hull at another moment of its way, their first place up there is up to half a metre or so from where you just saw them, so they slide over (`NativeTrack.enter`). Their own machine decides when, the host only checks that the hull is near. The host has no picture of the hull but needs to know where people are, for whoever carries, strikes or heals them, so it hangs its own on the same springs (`Village.hull`). Once it stands, place and heading alone decide how it leans (`HOME` in `native/src/ride.rs`), so within a few seconds all machines have the foot of its ladder within 0.3 m of each other, whatever way it came and whoever joined late. While it drives they are up to a metre or two apart, because each shows it at another moment, and under a cherub in flight several metres. So a distance between two on the same hull is measured in its frame (`P.apart`), and a place that a request names is sent in it (`throw`, `set_down`).

`deck_on` can get lost and then comes a third of a second late. So the first state with a place on the deck counts as getting on, too (`P.from`). Later ones do not, nor any in the half second after something let go of them (`P.left`): an old one may still be on its way and would pull them back up.

## Who judges a game

**Who judges a game.** Whoever it happens to, on their own machine, in that frame:

- **Gates**: your machine says when you went through and shows it at once. The host has only places of you, and none while the line is dead, so it looks at the way from one to the next, and at how far you may have come since the last (`Games._follow`, `_may`). A gate more than 40 m from all of that is refused, any other counts. It compares the times, not the moments they arrive: after the first one is home it waits a second, and up to ten for somebody who may be home too and cannot say so. A machine takes a gate back only when the host has said no for three seconds. Silence proves nothing, for the line may stand still.
- **Bumps**: each machine throws back its own harvester, by the speeds it sees. The two may differ a little. The host does it only for those that drive by themselves.
- **Out of the ring**: your machine says so after half a second outside. The host throws out by itself only whoever is 5 m past it.
- **Finds**: the seeker's machine decides who is in full view, the host checks that the two are within 8 m, and 12 m more for every second since, for after a dead line they have run on. Asked again until it agrees.

## Carrying and throwing

**One prank is a chain.** Lifted, or struck with the jawbone, again within `Data.CARRY.rest` after a throw or a blow, by whomever, somebody is still in the same prank: its `most` seconds run on from the first lift or blow and the kicks add up. Once they are over nobody lifts or strikes them until `rest` after the last throw or blow. Being set down or breaking free ends it and gives the rest at once. That is 6 s after the first prank and doubles with every one that follows, up to `longest`, until somebody had `forgive` seconds of peace after a rest (`row`). A game of the seventh day keeps to 6 s and counts for nothing outside it. The longer rest waits meanwhile and goes on after it. Going, a save and the next garden keep what is left (`away`). `rests [peer, seconds]` tells everybody the moment a rest begins. So a relay to the Tower works, and two friends cannot keep a third in the air. Every part that takes somebody's body from them for fun asks `weary` in the part `carry` before and calls `count` after. Help (`Sim.HELPED`) is no prank and counts nowhere. `state.parts.carry` carries `rest`, `chain` and `gone`, so whoever joins late, or missed a message, is not offered what the host would refuse.

**No stream holds anybody for ever.** At a machine's mouth you are flung aside, and there the next stream may run. For `dry` seconds after you have come down none takes you, and a movement key held as you come down, from whatever throw, keeps you on your feet. Lying down by yourself always works. Your own machine decides all of it.

**The news** says "A picked up B" once for a lift, and the throw and the stream after it say nothing more. The same two are named again only after `rest`, another carrier at once.

**A thrown person is flown by their own machine**, from the start and speed the thrower sends. The thrower sees them fly at once, by the same rule (`Player.walls.slid`), and that picture runs to its end: their own flight arrives a round trip later on the same path. It is handed over 1.5 s after the landing, or as soon as theirs has landed too or left the path, when they fell, and at `loose` or `missed`, when they were free before the throw arrived. Never show both one after the other, that looks like flying backwards.

**A raider who was thrown** is in the state `thrown` for `Data.JAWBONE.air` seconds, and the host moves them. The arc is only drawn. Everybody sees them where they were a moment ago, so the arc begins when that moment reaches the start of the throw (`_take_off`), or they would slide off upright and fly later. A second throw while they are in the air is the same state again: only its start, the time of the message less `t`, tells it from the first. Whoever struck sees them fly at once and lie at the end of the path until the host's own throw is over as well (`EntView.toss`), so nobody flies twice.
