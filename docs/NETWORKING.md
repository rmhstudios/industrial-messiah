# Networking

ENet over UDP 24545, up to 8 players. **Rule: nothing a player does may wait for the line.** This is a co-op game, so each machine is trusted with its own player. The host keeps the shared world: stores, factory, enemies, worms, research.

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

**Guesses** (`scripts/client/guess.gd`). Every request has a number, and `state` and `me` say how many the host has handled. A guess with a higher number is laid over the host's figures, one with a lower number is dropped. Buildings that are not confirmed have ids from `Guess.TEMP`. A signal lamp takes the place of a tile of track, so its guess keeps that tile (`_under`) and lays it again when the host refuses. The host's own client does not guess.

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

## Showing what others do

`NativeTrack` (`native/src/track.rs`). Every position carries the time at which it was true **on the sender's clock**. A `NativeBeat` per sender plays those times back a little late, 60 to 150 ms depending on how uneven the line is, and changes pace by at most 8 %. Between positions the path is a curve. If a packet is missing it carries on for up to 0.25 s and then slides to the truth.

What a player drives or rides runs on that player's clock, so it moves as evenly as they do. Never set the position of something from a message directly, push it into its track.

## Carrying and throwing

**One prank is a chain.** Lifted, or struck with the jawbone, again within `Data.CARRY.rest` after a throw or a blow, by whomever, somebody is still in the same prank: its `most` seconds run on from the first lift or blow and the kicks add up. Once they are over nobody lifts or strikes them until `rest` after the last throw or blow. Being set down or breaking free ends it and gives the rest at once. That is 6 s after the first prank and doubles with every one that follows, up to `longest`, until somebody had `forgive` seconds of peace after a rest (`row`). A game of the seventh day keeps to 6 s and counts for nothing outside it. The longer rest waits meanwhile and goes on after it. Going, a save and the next garden keep what is left (`away`). `rests [peer, seconds]` tells everybody the moment a rest begins. So a relay to the Tower works, and two friends cannot keep a third in the air. Every part that takes somebody's body from them for fun asks `weary` in the part `carry` before and calls `count` after. Help (`Sim.HELPED`) is no prank and counts nowhere. `state.parts.carry` carries `rest`, `chain` and `gone`, so whoever joins late, or missed a message, is not offered what the host would refuse.

**No stream holds anybody for ever.** At a machine's mouth you are flung aside, and there the next stream may run. For `dry` seconds after you have come down none takes you, and a movement key held as you come down, from whatever throw, keeps you on your feet. Lying down by yourself always works. Your own machine decides all of it.

**The news** says "A picked up B" once for a lift, and the throw and the stream after it say nothing more. The same two are named again only after `rest`, another carrier at once.

**A thrown person is flown by their own machine**, from the start and speed the thrower sends. The thrower sees them fly at once, by the same rule (`Player.slid`), and that picture runs to its end: their own flight arrives a round trip later on the same path. It is handed over 1.5 s after the landing, or as soon as theirs has landed too or left the path, when they fell, and at `loose` or `missed`, when they were free before the throw arrived. Never show both one after the other, that looks like flying backwards.

**A raider who was thrown** is in the state `thrown` for `Data.JAWBONE.air` seconds, and the host moves them. The arc is only drawn. Everybody sees them where they were a moment ago, so the arc begins when that moment reaches the start of the throw (`_take_off`), or they would slide off upright and fly later. A second throw while they are in the air is the same state again: only its start, the time of the message less `t`, tells it from the first. Whoever struck sees them fly at once and lie at the end of the path until the host's own throw is over as well (`EntView.toss`), so nobody flies twice.

## Messages

| Direction | What | Rate | Channel |
|---|---|---|---|
| client to host | `send_state`: position, view, pose, flags, what is steered, time, and last (index 12, 0 for none) the id of the Behemoth on whose deck they walk: then position and view count from its hull | 30 Hz | 3, unreliable ordered |
| client to host | `request(action, args)` | on use | 0, reliable |
| host to client | people, what they steer and what holds them (`Wire.pack_people`): 25 bytes each on foot, one more while they do what only their weapon can, 14 to 18 more for what they steer, 5 for what holds them | 30 Hz | 4, unreliable ordered |
| host to client | everything else that moves (`Wire.pack_ents`), 17 to 30 bytes each | once per tick, 10 Hz | 1, unreliable ordered |
| host to client | belt items, packed by Rust | 5 Hz | 2, unreliable ordered, zstd |
| host to client | `me`: your health, pack | when it changes, up to 10 Hz | 0, reliable |
| client to host, host to those who listen | voices, 40 ms each | 25 Hz while someone speaks | 5, unreliable, not in order |
| host to client | `swift [part, bytes]`: what a part tells this player alone, see `Part.swift`. The beasts within 250 m (`Herd::rows`), 10 bytes each behind the herd's own milliseconds (u32), and at most 1194. Nothing is sent when there is nothing near, so the client forgets them by its own clock: after 1 s one that is no longer told of, after 2 s all when nothing comes. Until then they run on for half a second and catch up when the next word is there | every 2nd tick, 5 Hz | 6, unreliable ordered |
| both | who listens to voices (`_listen`, `ears`) | when it changes | 0, reliable |
| host to client | `state`: stores, prices, power, players, all of it once after somebody came. Then `since [new or other, gone, the same for every dictionary inside]`: what has changed (`Wire.diff`). The players go by their number in there, so that one row can go alone. Beyond `Net._msg` it is always a whole `state`, and they are a list | 2 Hz, and within 0.1 s of a request | 0, reliable |
| host to client | `_world_piece`: a `welcome`, compressed, 1000 bytes at a time. `_world_got` answers each. `_zip`: any other message of more than 400 bytes, compressed | when it happens | 0, reliable |
| host to client | `held [on, seat, pos, seq]`: something gives you your place, or with `on` 0 you walk again from `pos`. Only to whom it concerns. `seq` is the number of your last request it takes in, older ones are dropped (`Player.told`) | when it happens | 0, reliable |
| host to client | `drive [id or 0, pos, yaw, what you asked for or sat in, seq]`, `ride [id or 0, the same, seq]`: you are at the wheel or on the serpent, or not. Older ones are dropped here too (`Player.driven`, `Player.ridden`). One word more, `true`, and it counts whatever you have done since: a game seats you | when it happens | 0, reliable |
| client to host | `leave_seat []`: getting off a seat. Not off a friend, nor out of a serpent | on use | 0, reliable |
| client to host | `seated []`: asks for a `held`, whatever it says. `Player.climb` sends it after every request to get on or off | on use | 0, reliable |
| host to client | `vote [key, question, options, seconds, may]`: a question to the crew. `may`: whether you are asked, too. All numbers of answers are places in `options` | when its turn comes | 0, reliable |
| client to host | `vote [key, i]`: your answer. A later one replaces it | on use | 0, reliable |
| host to client | `vote_left [key, gone, may]`: these answers have fallen away, or you are no longer asked. Whoever stood for one of them may choose again | within a tick, while it is open | 0, reliable |
| host to client | `vote_end [key, i, who]`: the outcome, `-1` for none, `-2` when it is taken back. `who`: `[name, i]` of everyone who was asked | when it closes | 0, reliable |
| host to client | `chronicle [day, lines, from]`: a day as it now stands. From line `from` on it is new and read aloud. The host makes every sentence, so all read the same | at dusk, and when something is told at once | 0, reliable |
| host to client | `page [key, line, day]`: a great moment. Each client paints its own picture of it | when it happens | 0, reliable |
| client to host | `bite [rank]`: you ate the forbidden fruit that this rank ripened. The client hides it at once, and shows it again if the host still has it after 1.5 s | after holding the key | 0, reliable |
| host to client | `ate [name, gift, curse, seconds]`: whose bite was first. The slower one only hears that nothing was left | when it happens | 0, reliable |
| client to host | carrying: `lift [peer]`, `set_down [pos]`, `throw [from, v, peer]`, both places in the frame of the hull from up on the Behemoth, `kick []`, `lay []`, `sell [tower]`. See `scripts/sim/parts/carry.gd` | on use | 0, reliable |
| host to client | carrying: `kicked [peer, n]`, `loose [peer]`, `thrown [peer, by or 0, from, v]`, `sold [peer, by, tower]`. Only to whom it concerns: `missed [peer]`, the throw came too late, and `spat [tower]` | when it happens | 0, reliable |
| both ways | birds: a client asks `dove []`, `eagle []`, `seize [raider, or minus the peer of a friend]`, `loose [m/s they go on with]`. The host says `borne [peer, by]` to all and `flung [m/s, by]` to the friend who falls. A raider in the claws has `state` "seized", and the slow state of the part `wings` says which eagle holds whom. See `scripts/sim/parts/wings.gd` | when it happens | 0, reliable |
| client to host | jawbone: `smite [yaw, peers, ids]`, whom the swing met, friends and raiders. `smitten_as [by, "" or "parry"]`: how it went for you. See `scripts/sim/parts/jawbone.gd` | on use | 0, reliable |
| host to client | jawbone: `smitten [by, from, v, back]`, only to whoever flies. `back`: it was their own blow, turned upon them, and is neither parried nor answered. One swing is one line of news, so the host gathers the answers for up to a second | when it happens | 0, reliable |
| client to host | bells: `cast_bells []` at a carpenter's shop, `pin_bells [peer]`, your own number while you kneel. See `scripts/sim/parts/bells.gd` | on use | 0, reliable |
| host to client | bells: `bells [n]`, how many you have in hand. Only to you, because it would give away who pinned them. Answers both requests | when it happens | 0, reliable |
| client to host | games of the seventh day: `game_call [race, derby, hide or contest]`, `game_join []`, `game_leave []`, `gate [i, seconds]`, `derby_out []`, `found [peer, seconds since]`, `flag_take [seconds since]`, `flag_home [seconds since]`, and `work_on []` to end the rest. See `scripts/sim/parts/games.gd` | on use. `gate`, `derby_out`, `found` and the two of the flag again every half second until the host agrees | 0, reliable |
| host to client | `game [{id, phase, left, spot, seeker, who}]`: the game as it stands, `{}` when there is none. `who`: `[peer, score, out]` of everybody in it | when the phase, a player or a score changes | 0, reliable |
| host to client | `gate_no [i]`: you cannot have been at that gate, as the host sees it. Only to whoever said so | when it happens | 0, reliable |
| host to client | `game_end [id, names, seconds]`: who has won. Seconds only for a race that somebody finished, else 0 | when it ends | 0, reliable |
| client to host | cords: `cord_tie [tile, tile]`, `cord_untie [tile, tile]`. A new post is tied by the host itself, and each client foresees to which. Holding on, riding and letting go are never sent: a rider moves like anybody else, with the pose `HANG` | on use | 0, reliable |
| host to client | `cords [x, y, x, y, ...]`: all that are tied, four numbers each | when it changes, and in the welcome | 0, reliable |
| client to host | chariots: `chariot_buy [stop]`, `chariot_ride [id, seat]` (8: the reins), `chariot_pull [id, throttle, side]` at the reins, at most 10 Hz, `chariot_hit [id, true]`: it ran over you, `chariot_orders [id, [[stop, how, seconds], ...]]` (for all that share them), `chariot_copy [id, from, share]`, `chariot_own [id]`, `chariot_cart [id, 1 or -1]`, `chariot_name [id, name]`, `chariot_away [id]`, `stop_set [stop, name, mode, item]`. See `scripts/sim/parts/chariots.gd` | on use | 0, reliable |
| host to client | chariots: `chariot_way [id, carts, number of the way, first tile, turns, where it comes down or -1]`, `chariot_gone [id]`. How far along its way each is, and how fast, comes with everything else that moves (`route`, `x`, `hopper`) | when it changes, and in the welcome | 0, reliable |
| client to host | `feed [id]`: ten pots of manna for the pilgrims of a shrine | on use | 0, reliable |
| host to client | `multi [how many pilgrims, places of their shrines, whom they follow or 0, the shrines whose ten walk along, since when, time of the host, whether they hide, ids of the shrines that have eaten, seconds their own time is behind that of the host, whether it stands still in the darkness]` | when it changes, and in the welcome, there with the last 40 places of the way they follow | 0, reliable |
| host to client | `bring [what, how many carry it, where to]`: some of those who follow go to a store. The goods are there already | every 2 s while there is something to carry | 0, reliable |
| client to host | riding along: `along [id, seat]`, `leave_seat []`, and `along_shake []` from whoever steers a serpent through a long hard turn. See `scripts/sim/parts/village.gd` | on use | 0, reliable |
| client to host | the deck: `deck_on [id, place]`, `deck_off [place in the world]`, `deck_build [kind, tile, turn]`, `deck_line [kind, [[tile, turn], ...]]`, `deck_remove [piece]`, `deck_bed [piece]`, `deck_load [piece]`. The last five only from whoever is up there | on use | 0, reliable |
| host to client | the deck: `deck [rows]`, all of it, also in the welcome. `dadd [piece, kind, tile, turn, by, seq]`, `ddel [pieces]`, `dchest [piece, goods]`, `dshot [piece, at]`: an eye strikes | when it happens | 0, reliable |
| host to client | `aboard [id, place]`: you are on the deck there, after waking, a game, joining or coming off a friend's shoulder. `flung [v, by]`: the serpent threw you. Only to whom it concerns | when it happens | 0, reliable |
| host to client | `land [cells]`: how much life is left in the land where that changed by more than 0.04, 3 bytes for each 8 m, at most 1200 bytes. Whoever joins gets all of it as the others have it (`parts.land.life`) | every 2 s, while something changes | 0, reliable |
| client to host, and back to whoever asked | `flow [id]`: what a stream carries. The answer is `[id, [items a minute, how full from 0 to 1, number of an item, ...]]` | while somebody looks at it, every 0.7 s | 0, reliable |
| client to host, and back to whoever asked | `flow [id]` of a machine: `[id, gauge, what is inside, what waits to leave, how many altogether]`, goods as pairs of number and count, six kinds at most. `gauge` is described in `native/src/factory.rs` | while somebody looks at it, every 0.5 s | 0, reliable |
| host to client | `thorns [grown, gone]`: ids of the streams they grew over, and of those that are free again | when it happens | 0, reliable |
| client to host | beasts: `name_ask [id]`, `name_give [kind, text]`, `name_drop [kind]`, `tame [id]`, `send_off []`, `scout []`, `shoo []`, and from the host alone `name_set [kind, text]`, `""` takes a name away. See `scripts/sim/parts/beasts.gd` | on use | 0, reliable |
| host to client | beasts: `naming [kind, ok, who, seconds]` to whoever asked: `ok` off means that `who` is finding a name for it now. `named [kind, name, who, by, day]` to all at every change: `who` did it now, `by` named it and on that day, `""` once the host has changed it. `""` when it was taken away. Whoever joins gets all of them in `welcome` (`parts.beasts.names`), and `state` holds only whose beast is whose (`parts.beasts.tame`). `scouted [place]` to the dove's owner, `INF` for nothing found | when it happens | 0, reliable |
| client to host | servants of clay: `clay_wake [house]`, `clay_jobs [house, bits]`, `clay_chest [chest]` leaves it alone, `[chest, "", 0]` has it emptied, `[chest, item, amount]` kept filled. See `scripts/sim/parts/servants.gd` | on use | 0, reliable |
| host to client | servants of clay: `clay_mark [chest, [item, amount] or []]` to all at every change, `clay_woke [house]`, `clay_broke [place]`. In `state` each house: what its servants may do, how many, water. In `swift` those within 170 m: 10 bytes each behind the sim's milliseconds (u32), at most 119 | when it happens | 0, reliable |
| client to host | `thorns [ids]`: those your blow cleared, by what you see. They are gone at once, and stand again if the host has not said so after 3 s. It takes at most three of them, within 8 m of you | after a blow that met one | 0, reliable |
| host to client | plagues: `plague [kind, phase, seconds left, list]`, phase 0 an omen, the list is title and line, 1 it is here, the list is the lampstands that the darkness puts out, 2 over by itself, 3 answered. `frogs [[number, stream or 0, whose hands or head or 0, on a head, x, z], ...]`: all of them, and streams stand by it. `locusts [from, to, driven off]`: each client moves the cloud along that line by itself. How far they are is in `state` (`parts.plagues`) | when it happens | 0, reliable |
| client to host | plagues: `frog_take [number]`, `frog_free [x, z]`: all that you hold, in the water or beyond the edge for good, `frog_head [peer]`, `frog_smite [numbers]`: those your jawbone met, by what you see. `wood_cut [x, z]`: where the tree stands, any olive, cypress, pomegranate or dead tree, `wood_buy []` at the trade mast, `wood_cast [spring]`, `lamp_light [id]`: a lampstand that the darkness has put out, below zero one on the deck of the Behemoth. All of them show at once and give way to the host's word. See `scripts/sim/parts/plagues.gd` | on use | 0, reliable |
| both | `look`: what somebody looks like, the bytes of `Look` | when it changes, at most twice a second, the last one always (`World.wear`) | 0, reliable |
| host to client | `working [began, stopped]`: which machines are at work. Once somebody is new `stopped` holds -1, and `began` all of them. Beyond `Net._msg` it is always the whole list, `active` | 2 Hz, when it changed | 0, reliable |
| host to client | buildings, effects, toasts, spice changes | when they happen | 0, reliable |
| host to client | the belly: `gulp [serpent, reach, when, place]`, only to whoever stands in its jaws. `reach`: metres they get, 0 out of a vehicle, where nobody can roll. To all: `swallowed [peer, serpent]`, `writhe [serpent, peer]`, `coughed [peer, from, v, how]` | when it happens | 0, reliable |
| client to host | the belly: `gulped [serpent]`, it got you. `writhe []`, a blow on the wall, `cough [serpent]`, its rider has knelt long enough. See `scripts/sim/parts/jonah.gd` | on use | 0, reliable |
| client to host | the fallen: `wake []`, `bear [peer]`, `call [peer]` once you have knelt long enough. They are set down with `set_down`. See `scripts/sim/parts/lazarus.gd` | on use | 0, reliable |
| host to client | the fallen: `laid [peer, pos]`, once more when something was built where they lie and they had to be moved, `risen [peer, how, by]`. `how`: 1 called forth, 2 raised where they fell, 0 up in their bed | when it happens | 0, reliable |
| client to host | `here [seed, clock]`: which world this player is in now, as the first word after every `welcome`. `clock` is that of their movement. See "Passing over into another world" | after `welcome` | 0, reliable |
| client to host | the flood: `rain []` at the table, `ark_give [item, how many]`, `ark_load [part, id]`, `ark_unload [part, id]`, `ark_list []`: what could go aboard, `ark_in []`, `ark_out []`, `ark_ready [on]`: shut the door, once everybody aboard says so. See `scripts/sim/parts/flood.gd` | on use | 0, reliable |
| client to host | the console: `dev [name, words, {at, ent, building, yaw}]`, a command or a variable of the host and where you look. `dev_did [name]`: a cheat of your own machine had an effect, so this world gives no more deeds. `rcon_ask []` asks for a salt, `rcon [mac, line]` answers it: HMAC-SHA256 of the 16 bytes and the line, with the word as key, so the word never crosses the line and no answer counts twice. See `scripts/sim/parts/dev.gd` | on use | 0, reliable |
| host to client | the console: `dev [kind, text]`, a row of its log. `dev_do ["salt", bytes]` to whoever asked, `dev_do ["cheats", false]` to all. The variables are in the state, `parts.dev`: `vars` with what differs from the default, `god`, `buddha`, `notarget`, `free`, `cheated`. A guest believes only names that have the flag `SERVER`, and no more than 200 rows a second | on use | 0, reliable |
| host to client | `ark_list [rows]`: the answer, only to whoever asked. A row is `[part, kind, id, name, icon]`, the goods themselves stay with the host | when its window opens or somebody loads | 0, reliable |
| host to client | `ark_shut [seed]`: the door of the ark is shut, and this is the garden after the next light. Everybody begins to make its land (`Terrain.ahead`). Whoever joins later finds it as `next` in what the part `flood` greets them with | when the dark begins | 0, reliable |
| host to guest | an online world: `passing [peer, name]`, who takes over, 0 when nobody does, and `passing []` once a second as a sign of life while time stands still. `yours bytes`: the whole save, in pieces like a `welcome`, only to who takes over. `go [epoch]`: take it now. `moved []`: ask the site where the world is. `folk {peer: account}`: only to the owner, when somebody comes or goes | when hosts change | 0, reliable |
| guest to host | `_yours(took)`: they run the world now, or cannot | once | 0, reliable |

`state.parts.jawbone.rest` is `[[peer, seconds], ...]`, whom no jawbone strikes for how long. `state.parts.bells.worn` lists who wears bells, never by whom. `state.parts.lazarus` is there while it is needed: `bodies`, who lies and waits, and `linen`, who wears it for how many seconds. Who is in a belly is no state of its own: they sit on the serpent, on a seat from 100 on.

**On the deck everything counts from the hull.** Seat 255 (`Sim.WALKS`) says that somebody walks on the Behemoth. Their place and view are then sent, relayed and buffered in the frame of its hull, never in that of the world. The hull is shown a moment late, by another delay than people are, and at 5 m/s 100 ms of that are half a metre: with places in the world everyone up there would slide to and fro and sink into the floor. So each machine sets people on the hull as it shows it, and whoever stands still stands still for all. Whoever climbs on or leaves changes the frame, and their track starts anew. As each machine has the hull at another moment of its way, their first place up there is up to half a metre or so from where you just saw them, so they slide over (`NativeTrack.enter`). Their own machine decides when, the host only checks that the hull is near. The host has no picture of the hull but needs to know where people are, for whoever carries, strikes or heals them, so it hangs its own on the same springs (`Village.hull`). Once it stands, place and heading alone decide how it leans (`HOME` in `native/src/ride.rs`), so within a few seconds all machines have the foot of its ladder within 0.3 m of each other, whatever way it came and whoever joined late. While it drives they are up to a metre or two apart, because each shows it at another moment, and under a cherub in flight several metres. So a distance between two on the same hull is measured in its frame (`P.apart`), and a place that a request names is sent in it (`throw`, `set_down`).

`deck_on` can get lost and then comes a third of a second late. So the first state with a place on the deck counts as getting on, too (`P.from`). Later ones do not, nor any in the half second after something let go of them (`P.left`): an old one may still be on its way and would pull them back up.

**Who judges a game.** Whoever it happens to, on their own machine, in that frame:

- **Gates**: your machine says when you went through and shows it at once. The host has only places of you, and none while the line is dead, so it looks at the way from one to the next, and at how far you may have come since the last (`Games._follow`, `_may`). A gate more than 40 m from all of that is refused, any other counts. It compares the times, not the moments they arrive: after the first one is home it waits a second, and up to ten for somebody who may be home too and cannot say so. A machine takes a gate back only when the host has said no for three seconds. Silence proves nothing, for the line may stand still.
- **Bumps**: each machine throws back its own harvester, by the speeds it sees. The two may differ a little. The host does it only for those that drive by themselves.
- **Out of the ring**: your machine says so after half a second outside. The host throws out by itself only whoever is 5 m past it.
- **Finds**: the seeker's machine decides who is in full view, the host checks that the two are within 8 m, and 12 m more for every second since, for after a dead line they have run on. Asked again until it agrees.

**Tablets** (`scripts/sim/parts/tablets.gd`), all on channel 0, reliable, when they happen:

| Direction | What |
|---|---|
| client to host | `carve [name, rect]`, `tablet_paste [text]` (one a second), `tablet_erase [id]`: whoever may not gets the list again |
| client to host | `tablet_name [id, name]` and `tablet_redraw [id, rect]` (carved anew, same checks as `carve`): by whoever may erase it. Who may not, or is refused, gets the list again and `tablet_anew`, because their page shows it changed already |
| client to host | `tablet_read [id]`: asks for the pieces of one. The client asks for one a second until it has them all |
| client to host | `tablet_lay [id, corner, way]`: paid as one before the first piece is built. `way`, 0 to 7: quarter turns, and 4 more when it is mirrored before them (`Pattern.way`). `tablet_back []`: takes back what they laid last |
| client to host | the stone: `tablet_up [id]`, `tablet_down []`, `tablet_give [peer]`, `tablet_slip []` (a hard landing broke it), `tablet_kneel [id]` (begins to carve it again, `tablet_up` ends that). Who is lifted holds on to it, and it breaks when they are thrown |
| host to each | `tablets [[id, name, by, width, depth, pieces, whole, holder, may], ...]`: the list, without the pieces. Also in the welcome. `may`: this player may erase it. That is its carver, known by `Sim.folk_key` as in "Coming back", and the host. On a dedicated server, while the carver is away, it is whoever has played there for an hour (`Sim.settled`) |
| host to one | `tablet [id, body, size]`: the pieces, deflated. `size` is that of the unpacked body |
| host to one | `tablet_short [id, missing, [corner, way]]`: this one will not be laid. `missing`: what the stores lack, `{}` for any other reason, also when four of theirs wait already (`Data.TABLET.wait`). Every refused `tablet_lay` gets it, because the client already shows it as laid |
| host to one | `tablet_paid [id, [corner, way]]`: this one was paid just now. Between the request and that lie the ticks in which its pieces are asked and those before it are laid, so its price is not tied to the number of the request like any other (`Guess.owe`) |
| host to one | `tablet_laid [laid, left out, seconds to take it back, id, [corner, way]]`. The last two say which one: several can wait, and they need not end in order |
| host to one | `tablet_held [id]`: what is in your hands, 0 for nothing. Comes with every change, and answers every `tablet_up` and `tablet_give` |
| host to all | `tablet_broke [peer, pos]` |
| host to all, or to one | `tablet_anew [id]`: its pieces are others, or the client thinks so. It forgets them, reads them anew, and lets go if it hangs. The heads need not have changed |
| client to host | `rest [ids, off]`: machines to switch off or on, see the part `switches` |
| host to all | `rested [ids, who]`: these rest now, by whom. `""`: they do not. It names every machine that was asked for, as it stands afterwards. Also in the welcome |
| client to host | `move [ids, corner, way]`: set these down with the corner of all of them there, turned and mirrored as `Pattern.way` says, see the part `moving` |
| host to all | `resettled [peer, seq, bytes, size]`: where they stand now, whole places and not steps, so that it holds whatever a guest has shown already. Only to whoever asked and with nothing packed: they stay where they were |
| client to host | `clear [ids]`: all of these come down, as one deed. `cleared [number of the request, ids that are gone]` answers it |
| host to all | `blay [rows, size]`: buildings that came at once, up to 64 of a tablet, all of an area that is taken back, `rows` deflated: `[id, type, pos, turn, recipe, filter]`. `bunlay [ids]`: those that went in one tick, as many as there are |

Movement never shares a channel with reliable messages: a lost request would hold it back. Movement packets stay below 1200 bytes, so none is split on the way.

**A world arrives in pieces** (`Net._next`). 2500 buildings are 300 kB, compressed 50. ENet would send all of that at once, the router of a narrow line would throw most of it away, and ENet waits longer each time before it sends the rest again: 20 s on 256 kbit/s. Now there are six pieces under way at first and one more with every answer, until answers take 100 ms longer than the quickest did. That makes 3 to 5 s on 256 kbit/s, 5 to 9 on 128 and 2 on a wide line, as before. What the guest is told meanwhile waits behind it (`_after`). Until the first word on where they are, which means that their world stands, they get no movement either (`Net._stands`): they would throw it away.

**Joining** sends the seed, the building list and compressed spice amounts. Terrain is rebuilt from the seed on every machine, so it must stay deterministic: no platform dependent maths in `native/src/terrain.rs` or `noise.rs`.

**Names** are what gear, beds, votes and messages go by, so `Sim.join` makes them distinct, whatever the case of the letters: the second Asher is "Asher 2". `Net.my_name` is only what somebody asked for. What you are called is in the state: `w.my_stat()[1]`.

**Different builds.** `_hello(name, version)` keeps its two arguments for good. Godot drops a call with another number of them, and the guest would hang on "Connecting". Anything new to say goes behind the version, separated by a space. Either side is told when the other is older or newer, `test_hello` in `tests/cockpit_test.gd` tries all pairs.

**Same number, other build.** Several builds can carry one version number, and two that speak differently would play on in a broken world without a word. So the third word of the hello is `Net.build()`: a short hash over `Net.WIRE` and the names in `Sim.PARTS`. A host turns away whoever says another one or none, after the version and before the password. A host from before it lets everybody in, so the guest looks as well: when the parts in `welcome` are not its own it leaves. Both ways the guest reads that it is not the same build and that both should get the newest one. **Raise `Net.WIRE` by one when a message or an action is new, gone or different and no part came with it.** A new part changes the word by itself. This works only while `_hello`, `_answer` and `_msg` keep their numbers: Godot numbers `@rpc` functions by the alphabet, so a new one is named to sort behind `_voice` (`test_calls`).

**Who says nothing** is sent away. A server has `Data.MAX_PLAYERS + Net.SPARE` lines, and bare ENet connections that never call `_hello` would keep all of them. So a line that is neither in nor at the password door is closed after `Net.HELLO` (10 s, a hitch of the host does not count), also while the world rests. When no line is free, the one who has waited longest goes at once, from 1 s on: ENet refuses a caller at a full port before anybody hears of it, so one line has to fall free for somebody honest (`Net._close_mute`).

**Who is who.** Every machine has a random id (`Settings.me`) that it tells nobody: with it one could take somebody's place. A world reached by its address hears a word made of three things (`Net.word`): the id, the mark of the world (`Sim.mark`, a hash of its `salt`) and the address where the guest first came to it. So no two hosts hear the same, and none can use what it hears with another.

| Step | Says |
|---|---|
| Guest | `_hello`: name, version and build. No id |
| Host | `lock [16 random bytes, its mark]` |
| Guest, if it knows this mark from another address (`Settings.profile.met`) | `_answer`: `ASK`, 16 random bytes, and up to four hints, each a hash of the key under which such a world keeps it |
| Host, then | `lock [proof]`, made of those bytes and the key it found by a hint. Empty if it knows nobody of them |
| Guest | `_answer`: `SAY`, its word, and the proof of the password. The old word if the host has shown that it knows it, else a new one |

The guest learns its key with the `welcome` (`know`), and nobody else does. Anybody can show a mark that is not theirs, but not know the key behind it. What is left: whoever has a copy of the save, or passes our words on to the true host in that very moment, can pass for the world.

Up to 0.6.3 all hosts heard the id itself. In a world from then `Sim.claim` finds somebody by the name they ask for, each of those who were there once, and `Sim.kin` notes which word belongs to which of them. So nothing that is kept under a `folk_key` has to move. In a world of the site an account says who somebody is, and none of this is used.

**Coming back.** The world and its save keep only a hash of that word (`Sim.folk_key`). A random word of each world goes into it (`Sim.salt`), so two saves do not show that the same person played in both. `Sim.folk` remembers for the last 64 which name was asked for and which was given, and it is saved, so "Asher 2" is "Asher 2" again and finds their gear. `Sim.stays` keeps beside it how long each of them has played in this world and when they were last here, by the clock on the wall, for a server rests while nobody is there. Whoever counts by that as one of the crew (`Sim.counts`) is not pushed out by strangers: then there may be more than 64. Strangers also go before anybody who once had the hour (`Sim.settled`). A save from before that has everybody count from the day it is opened. If the clock is set back, the earlier time is believed after an hour of play, so nobody is waited for for ever. Nobody's name is kept free while they are away. If the id is still in the world and its connection has said nothing for 2 s, that game has crashed: it leaves, and the new one takes its place (`Net._again`). Its line stays with ENet for up to 40 s, so the host takes two more lines than there are places (`Net.SPARE`). A ninth person gets in on one of them just far enough to read that the crew is full. If it still speaks, somebody has started the game twice on one machine, and the second one is a stranger with a number. Games started with `--name` or `--nosave` have no id unless `--id` gives one.

**Building the world takes seconds in one go** (3 s alone, 7 to 12 s with eight games on one machine). `Net._meanwhile` answers the host from a thread during that time. Without it the host measures those seconds as the round trip. On a good line it gives up a guest who loads for more than 20 s. On a bad one it keeps the guest but sends a lost packet again only after 10 to 20 s, and nothing reliable arrives until then. Ask the host only through `Net.send` in there, or lock `_wire` as `Net.listen` does.

**A host who builds a world answers too**, in the same way. That matters when the ark lands: the guests are on the line already, and the host builds last. While it was deaf for 2.5 s its guests took a line of 1 ms for one of 1150, so what got lost then came 10 to 20 s later or never. What the host sends goes through `Net._emit`, which locks `_wire`. Who leaves meanwhile is taken out of the world when it stands: connect to `Net.left` for that, never to `peer_disconnected`, which comes on the thread.

**Standing still** for up to 20 s costs nobody the game, on either side (`Net.PATIENCE`). ENet by itself gives up after 5 s on a good line and does not tell the one it gave up. A line that is really dead is noticed after 21 to 40 s, as measured: ENet looks at the clock only when it sends something again.

**What a guest reads when it is over** (`Net._why_over`). ENet reports a host that closed and a line it gave up in the same way, so the guest goes by its own clock. Heard until now: "The host closed the session". Nothing for as long as `PATIENCE`: "The line to the host was lost". If its own game stood still that long, it says so, for how many seconds, because then the host has let go of it. That can come up to half a minute after it went on.

**Coming back by yourself.** When the line of a guest breaks, `Returning` (`scripts/client/returning.gd`) calls the same host again, in every game but those of the site, where `Online` sees to it. After 8 s without a word it tries a second line beside the silent one. If that one stands and the old one still says nothing a second later, only our line was dead, such as after a change of address, and the game goes on over the new one. If the host merely stood still, he speaks again on the old one, and nothing has happened. Once ENet has given the line up, the last picture stays under "Reconnecting", and we call for 90 s, with pauses that grow to 5 s. *Leave* and Escape end that. Then the guest says hello as ever: the host knows the id, lets go of the silent one and gives back name and gear (`Net._again`), and the world is built behind the picture (`_cross` in `main.gd`) and seen from where one stood (`Online.back`). Nobody comes back to a host who closed or sent them away.

**Nothing is held back** (`Net._be_patient`). When the round trip gets longer than it was, ENet by itself throws away up to 31 of 32 unreliable packets before they are sent, for seconds. The same brake narrows how much reliable data may be under way, so it slows orders and the world as well. We switch that off on both sides. With 8 guests on 256 kbit/s each, people used to stand still for more than 250 ms 97 times in four runs of `tests/net.sh`, now once. Orders arrived no later as far as the runs can tell: from guest to host 95 of 100 took up to 260 ms instead of 220, which is within the noise. The price is paid on a line that is really too narrow: nothing gives way there, and what is reliable comes late.

**Narrow lines.** Nothing in ENet slows down any more, so the host looks by itself (`Narrow`). What does not fit waits in a router, and the way there and back takes longer than it can. Is it 120 ms longer for a second, or 40 % if that is more, this guest gets every second word about what moves: people 15 times a second, the rest 5 times, streams and beasts half as often. Orders, `state` and voices go on as before. After 5 s of ease everything is sent again, and after twice as long each time that was too early, up to a minute. `NativeBeat` measures how far apart words come and shows what moves a little later.

**What a guest needs**, with a crew of 8 who all move, `tests/net.sh` with `LAG=75`. Voices come on top, see there. Young: 41 buildings. Full (`FULL=1`): 2500 buildings, 24 raiders, 3 serpents, both giants, 5 harvesters, 3 chariots, 24 shrines.

| kbit/s for each guest | Young | Full |
|---|---|---|
| people, 30 a second | 51 | 51 |
| everything else that moves, 10 a second | 14 | 65 |
| streams | 1 | 15 |
| beasts | 13 | 13 |
| `state` and `since` | 7 | 11 |
| the rest, reliable | 4 | 5 |
| together, as packed | 90 | 160 |
| on the line, with ENet's compression and all headers | 90 | 140 |
| the same in the busiest 5 s | 105 | 170 |

At 256 kbit/s all 8 are in a full world as soon as on a wide line, nobody stands still for 250 ms, and 95 of 100 reliable messages arrive within 0.4 s. At 128 they all get in and see each other move evenly, but half of all orders take more than 4 s: such a line is for a smaller crew or a younger world. A host needs that much upload for every guest. Before anything was packed closely a full world took 465 packed, on the line 240 and in the busiest 5 s 350, and at 256 orders took up to 25 s. `tests/net.sh` with 8 guests in a young world fails above 150 KB/s for all of them together in its busiest 5 s. When you add to a message that is sent many times a second, measure it with `FULL=1`: each byte in the row of a person is 2 kbit/s.

**Leaving.** A guest says goodbye and waits until the host has heard it, at most half a second (`Net._goodbye`), so a lost packet does not leave them standing there. That goes for *Leave world*, *Quit*, a closed window and a game that is told to end (`NativeEnd`: Ctrl+C, a closed terminal, SIGTERM on Linux and Mac, Ctrl+C and a closed console on Windows, which gives us 4 s). While the world is built it waits for that. The same signal again within a second counts as one, because `timeout` and a closing terminal send it twice. A later one ends the game at once, without a goodbye or a save. A game started with `nohup` goes on when its terminal closes. Only a crash, a killed game or a dead line are left to be found out by silence.

**The host is silent.** Something comes from it many times a second. After 3 s without a word the guest reads that the host does not answer (`Net.unanswered`), until the next word. It counts from the first `state` on, so not while the world is built. A host cannot pause while others are there: `Net.halt` is for who plays alone (`hud.alone`), while the menu is open.

**Belts** are simulated only on the host. Clients get each belt's items and move them forward between updates.

**Discovery**: the host broadcasts on UDP 24546 every 2 seconds, with the port it listens on.

**The way in.** `Net.reached` says how far a guest has come, and the menu shows it (`Net.way_in`): calling, connected, so many percent of the world here. After 15 s without an answer or 20 s without a word from who answered it gives up and says which of the two it was (`Net._patience`). Only time in which it listened counts: of a frame that takes longer, 100 ms. ENet alone would call for 31 s, and wait for a world without end.

**Getting in from outside.** Players come together by worlds online, see below. A world opened in the menu is for the own network only: no UPnP, and nobody is asked for our address. What follows is for `--host`. `Net.look_out` runs on a thread. It asks two public STUN servers for our address (`Invite.outside`), and with UPnP on, the default, the router to forward the port. The address is shown whether or not the router agreed: it may forward the port by hand, and then says no to us. Nobody can tell from inside whether a port is open, so nothing is promised. The port is `Settings.profile.port`, for servers `--port`. Dedicated servers and tests ask nobody. The router is asked to open the port for an hour, renewed every half hour, and for good only if it will not do that. Leaving the world or ending the game closes it again, if the router opened it for us (`Net._ask_router`).

**Saves** belong to the host. See `docs/ARCHITECTURE.md`, "Saves".

## How much a guest may ask

`Allowance` counts for each guest what reaches `Net._req`: 60 requests a second and 600 at once, which is more than what a line held back for ten seconds. Words to everybody have 1 a second and 10 at once of their own, and no request is larger than 64 KiB. What is too much is not done, but `P.seq` goes up all the same, or the guesses of that guest would never settle. Whoever is 3000 requests over without a rest is sent away and reads why. Voices have a budget of their own, see `Talk.may`.

Something new that a client sends by itself and often belongs into `send_state` or has to stay far below this.

## host_timescale

The host runs more or fewer ticks a second, and everybody's `Engine.time_scale` follows the variable. The line, saving, the beacon and the waits at the door go by the clock on the wall: a password must not be guessed ten times quicker. A host that cannot keep up falls behind, so guests take the pace from the stamps that arrive (`World._keep_pace`). At 10 a guest gets up to 60 snapshots a second, more than a narrow line carries.

## Voices

| Where | What |
|---|---|
| `native/src/voice.rs` | microphone to packets, packets to the ear, the wind, the hall |
| `native/src/tongue.rs` | the tongue of angels |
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

**Near and far.** Up to 9 m a voice comes from the body of the speaker at full strength, at 42 m it is gone. From 19 m on the wind carries it: thin and airy, a breath of wind around the words, a soft echo behind them, the same everywhere. A cabin between two people halves the voice and brings the wind closer, and so does the hide of a serpent that swallowed one of them. In the same vehicle or the same belly there is neither.

**Who speaks shines.** Halo and eyes brighten with the voice (`Figures.shine`), and under the needle a small golden flame stands beside each name.

### The tongue of angels

"Though I speak with the tongues of men and of angels." *Tongue of angels* turns a voice into a sung language of our own. **It happens on the machine of the speaker, before anything is packed.** The words never leave it, so no listener, host or changed client can get them back. That is also why nobody can choose to hear them plain.

No speech is recognised. Every 10 ms the voice gives its pitch, loudness and breath, and where a syllable begins. Each of those becomes a syllable of a word drawn by lot. It is spoken with the speaker's own vocal cords, taken from their sound, through a throat of their length. So tune, rhythm, pauses and voice stay, only the words change. A held vowel begins to sway, as in singing. It adds 60 ms.

The listener adds the hall, so it costs nothing on the line: the voice doubled a little beside itself, its octave above, and an echo of about a second. See `Hall` in `voice.rs`.

Light and flowing: l, m, n, y, v and one soft tap for r. No g, q, z or anything from the back of the throat. A syllable is mostly a consonant and one of five open vowels, and words glide into each other. The words are invented. Keep them clear of real languages and of other people's books.

| Small words | e *and*, la *of*, o *the*, vi *you hear*, an *in*, mu *not*, sha *towards* |
|---|---|
| Garden | a-mi-ye *garden*, lo-rin *tree*, ve-la *water*, su-ri *light*, fe-nu *leaf*, ho-lu *wind*, ni-ma *flower*, shu-lo *river*, me-ri-vo *manna*, o-ne-sil *serpent*, yu-ne *night*, li-fa *dew*, dho-ra *earth* |
| People | ta-mi *friend*, ne-so *stranger*, o-ra-vi *elder*, li-nu *child*, va-rosh *enemy*, se-li-ne *blade*, ma-ye *home*, i-lo *eye*, ha-ni *hand*, lu-dhe *heart*, nor *strong*, mil *quiet*, re-no *asleep* |
| Work | bo-lu-me *mill*, fa-ri-yo *promise*, a-lu-ve *song*, sho-re-na *journey*, du-mi-ra *danger*, yo-la-me *bell*, ke-lu *burden*, hu-ri *go*, me-lo *wait*, no-va *sow* |
| Rest | la-ru *great*, ti-ni *small*, be-ro *old*, o-ri *gold*, u-ne *one*, a-ma-li *many*, so-fe *under*, ri-ve *listen*, yal *yes* |

## Passing over into another world

When the ark lands the whole crew goes over into a new `Sim`, on the lines that are open. `Net.host` would call `stop`, and that closes them. Nobody joins again and nobody sees a menu.

1. **The land comes first.** `ark_shut` tells its seed 70 s ahead. A native thread makes it on one core (`NativeTerrain::begin`), and `Terrain.of` fetches it. Not the `WorkerThreadPool`: native classes may only be touched on the main thread.
2. **Hush.** With the landing `Sim.hush` is true for `FLOOD.hush` seconds, 3 of them, whatever `--flood-pace` says. The host sends one last `state` and then nothing by itself: no snapshots, `me`, `swift`, `ears` or spice. So no packet of the old world is under way any more when the new one begins. Requests are still done and answered, and people go on talking. A guest who knows of the landing does not count the silence (`Net.quiet`).
3. **`Net.pass_on(Sim.heir)`** takes everybody over: name, id, number of requests, looks. Each gets a second `welcome` with `over`, the host's own client last. Then the save is written, under the name it always had, also while the host's own world is still being made. There was one when the door shut as well (`Sim.due`), so a crash never costs more than what happened since.
4. **Deaf.** A guest who has not yet heard of it still asks for things in the old world. Until their `here` names the new seed, the host counts their requests, so that `Net.sent` stays right, and does none of them. It ignores their movement too, and sends them no snapshots, because a `welcome` that got lost once arrives after those. Movement whose clock is not past the one in `here` is dropped as well: it travels on another channel and may come late. That clock goes on from world to world (`Player.clock`).
5. **The client** (`_cross` in `main.gd`) says `here`, covers the screen with `Crossing`, frees the old `World` at once and builds the next in steps, as after the menu. If another `welcome` arrives before that one stands, it begins again.

What `Net` keeps about a line goes into `Net._lose`, `Net.stop` and `pass_on`, all three. What a view keeps outside its `World` (a `static var`, an autoload) has to be of no world, or be keyed by its seed.

Whoever joins during the hush gets the old world and seconds later the new one. Whoever drops out comes back into whichever there is, under their own name: `Flood.heir` copies `salt` and `folk`, but not `stays`: in the new garden nobody has built anything yet. On a dedicated server with nobody on it the flood stands still like everything else.

## Online worlds

A world can live on RMH Studios instead of on somebody's computer. It runs only while somebody is in it, on the machine of whoever came first, and goes from one to the next as they leave. The site keeps the save, the list, the codes and passwords, and says who hosts. Its half of the contract is `docs/hosted-worlds.md` in the repository of the site. Change both together.

| File | What |
|---|---|
| `scripts/account.gd` | The autoload `Account`: signing in through the browser, the key, and every question to the site (`api`), which says `User-Agent: IndustrialMessiah/0.6.3` with its own version: the site counts by it whom it turns away |
| `scripts/online.gd` | The autoload `Online`: the worlds, the way in, hosting, changing hosts |
| `scripts/cloud.gd` | The autoload `Cloud`: the player's own worlds on their account, see "Worlds on the account" |
| `scripts/crossing_line.gd` | The way through the crossing: `Host` for the one, `Way` for the others |
| `scripts/errand.gd` | One HTTPS request on a thread of its own |
| `scripts/net.gd` | Everything else, as in any other game. `Net.keeper` is set in an online world, and then `Online` decides who comes in, what becomes of a dead line and what happens before we leave |

**The key.** OAuth with PKCE, no secret in the game. The browser comes back to a port on 127.0.0.1 that only answers to the word that went out with the question. The key is in `user://account.json`, readable for the player alone, never in a log and never sent anywhere but to the site it came from. Each renews itself with a word that is good for one use, so all who need a key wait for the same renewal. `Account.step` drives everything that waits here, not `process_frame`: when the game ends it goes on while the window stands still.

**Who comes in.** The site checks code and password and gives a guest a ticket. It goes behind the build in `_hello`, and `Online.vouch` checks it without asking anybody: the proof, the world, the epoch, the time. The name and the id in it count, not those the guest says. So `Net.lock` is empty here. **Nobody ever reads an address**: `party.at` is empty, there is no beacon on the network at home, and the console of the host shows none either.

**The way in.** Every packet between two players goes through the crossing, a small service of the site (`web-rs/crates/crossing` there, UDP 24600 to 25000). It runs no world and reads nothing: whoever hosts decides what happens. `CrossingLine.Host` calls it every 5 s, so our own router stays open for it, each time with the newest pass: one holds for seven days, and every `beat` brings another. `CrossingLine.Way` asks for a line, says there who it is, and `Net.take` goes on from the same port. Every guest has a line with a port of its own, so ENet sees nothing unusual. Neither side is ever told where the other is, nobody opens a port, and UPnP is not asked. It costs the way over the site's server, for two players in one house too. Without a crossing nobody can join, and the game says so (`Online.CLOSED`). It is silent to whatever it does not know, so a closed firewall, a service that is off and a wrong `CROSSING_SECRET` all look alike: no word at all. `Way.far` keeps how far a guest got, and `Online.NO_WAY` says it. A host who has called for 10 s without an answer is told once, and so is one who was heard before and has had no answer for 20 s (`Host.unheard`). Both go to the log as well. So whoever puts a world online sees within 10 s whether the server can be reached.

**An address that changes** in the middle of a game, from Wi-Fi to cable or because a router binds anew, costs two or three seconds. Who has heard nothing from the other side for 2 s says again who they are, once a second and from the port the game runs on (`Way.again`, `Host.poll`), and the crossing sends everything there from then on. ENet sees nothing of it: for it the other side is the line's port, and that stays.

**Hosting.** A `beat` every 10 s keeps the world ours for 30 s. One without an answer is given up after 7 s and tried again 2 s later, so that two lost in a row do not cost the world. The save goes to `user://online/ID.sav` every minute like any other and from there to the site. Everything carries the epoch, and the site takes nothing from an old one. The answer `not_host` ends it at once (`_dethroned`): we slept too long, somebody else has the world, and we go in again as their guest.

**No save is lost.** Until the site has a save, `user://online/owed.json` says so. It is offered again with the next `beat`, at the next start and before the next way in, for as long as nobody else has gone on with the world. A save that cannot be read is never replaced by an empty garden: then nobody gets in, and the owner can go back to an older one.

**A copy for everybody.** Whoever has been in a world can have its save, as a file (`Online.download`) or among their own (`keep_copy`). Any of them may host and then holds the whole save anyway, so nothing is given away. The site gives out its newest one, at most a minute old, and none to somebody who was shut out or does not know a changed password. The host saves first and takes the file from the disk.

**Changing hosts, as planned.** Whoever hosts leaves, quits or closes the window:

1. Time stands still, everybody keeps the last picture with a line of words (`Crossing.say`), and `passing` tells them why.
2. One save is written, with what those who stay carry and where they are (`Sim.to_pass`). It goes to the site and, as `yours`, to the one with the shortest line whose world stands.
3. `pass` at the site, then `go`. That one joins, gets the next epoch, opens a port and says `_yours(true)`. If nothing comes for 12 s the next one is asked. If nobody can, the world rests.
4. `moved` to all. They ask the site, get a new ticket and connect. The old host goes once they have.
5. `_cross` in `main.gd` builds the world again behind the picture, as after a flood. The land is the same, so it is kept (`TerrainView.kept`), which is most of the work. Then everybody stands where they stood and looks where they looked (`Online.back`).

**When a guest hears nothing** for 8 s, it asks the site who runs the world, and keeps listening: if the host is heard again before it is settled, nothing has happened. Often only the guest's own line broke. So the first question goes without `lost`, and if the same host still holds the world, one new line to him is tried, for 5 s at most (`QUICK`). The site is asked with `lost` all that time, so a crashed host is replaced no later for it. If the new line does not come up, the guest goes on with `lost`, and after 20 s of `wait` asks without it again. After a crash the site waits until it has not heard the host for 13 s, then the first who asks opens the last save. Up to a minute of work is gone, never more.

Nothing here may wait for the disk, the site or a peer without an end. The longest a closed window can take is 45 s, with a site that does not answer and guests who do not go. It is usually under one.

**On your own machine**: `--site http://127.0.0.1:PORT` or `MESSIAH_SITE`. Without encryption only there. `MESSIAH_BROWSER` is a program that gets the page in place of the browser.

## Worlds on the account

A player's own worlds, not those above. They live on this computer, and `scripts/cloud.gd` keeps them on the account as well. The site's half of the contract is `docs/cloud-saves.md` in its repository. Change both together.

**Rule: the file here comes first, and no save is ever written over unseen.** `Net.saved` tells `Cloud` that a save is on the disk. It then sends the file as it is, with its SHA-256, while the game goes on. Nothing of it runs in a frame but the hash.

**Comparing, not remembering.** `user://cloud.json` says for each world which version of the site and which file here were last the same (`rev`, `sha`). Whether something has to go up or come down follows from that and the files (`Cloud.state`), so there is no queue that could be lost. If the file itself is lost, `_match` finds again what is equal, and the rest shows up twice instead of being mixed.

**The name is in the save**, and so are the picture and what everybody did there, see "Saves" in `docs/ARCHITECTURE.md`. So another name is a new version like any other, with the same answer to two computers that did it at once. The site only repeats the name for its list. Two worlds may have the same one, and what is equal is found by its hash, never by its name. For a world that is only on the account `Cloud.show` fetches the save to see its picture, one at a time and only for rows that are on screen.

| What happens | What `Cloud` does |
|---|---|
| The save of every minute | Goes up at most every 3 minutes (`Cloud.REST`), any other at once |
| No internet, the site is away or does not know such saves yet | Nothing goes up before the site has said what it has (`known`). Tries again after 15 s, up to 5 minutes, and at the next start |
| The answer to a save is lost | The hash was written down before it went (`sent`), so the save there is known as ours and the next one goes on from it |
| Two computers went on without each other | The site refuses what was not made from its newest version (`conflict`). The player chooses, and the other one stays among the copies as `-first` |
| What comes is damaged | The hash does not fit, and nothing here is replaced |
| What comes is from a newer game | It is opened once before it replaces anything. Refused, and both stay |
| What lies here is damaged | It does not go up |
| The account has no room left | It stays here, and the player is told once. No player gets there: the site takes 1,000 worlds |
| Two people sign in on one computer | A world of the one does not go to the other by itself, whether it is on their account or taken off (`_gather`) |
| Taken off or deleted on another computer | It stays here and does not go up by itself again (`off`) |
| Deleted here (`Cloud.remove`) | The account first, then the files. Without an answer of the site nothing goes, or it would come back |
| Its files here are gone, by hand or by a cleaner | What the account has is in the list again (`_match`) |
| The window is closed | The last save gets up to 4 s to go up, else it goes at the next start |

Whoever wants to land waits up to 4 s for the site to say whether there is a newer one (`Cloud.LOOK`). After that the save here is opened. A dedicated server, `--nosave`, worlds of the title and online worlds have nothing to do with it. Whoever signs in gets all the worlds of this computer sent up, one after the other (`Cloud._gather`).

## Ships between gardens

The site's half of the contract is `docs/harbours.md` in its repository, with all calls and codes. Change both together. `scripts/sim/parts/harbour.gd` decides, `scripts/ships.gd` asks, one question at a time: every 30 s, every 6 s while somebody stands at the harbour, and at once when there is something to say.

**Rule: goods are in one save or on one ship.** The site and a save cannot be written in one moment, so there is an order:

1. What goes away leaves `storage` and becomes a row in `say`, in the same moment. Each such change raises `serial`.
2. `Ships` speaks a word only when a save has its `serial` (`kept`). `Net.saving` says which one goes into a save, `Net.saved` that it is on the disk. In an online world the save has to be on the site as well (`Online.owes`), because the next host opens it from there.
3. The same word may be said any number of times. A ship has an id that we drew, an answer names the `rev` it answers. After a crash the save still has the word and it is said again.
4. What comes home is put into `storage` or `lying` and noted in `landed`, in the same moment. Once a save has that, the site is told and forgets the ship.

`hear` takes the site's whole word every time and works out what is new, so a lost answer needs no care. What is set aside for an offer (`aside`) comes back when the terms were changed, the ship turned round, or the site knows nothing of it any more.

| What happens | What it does |
|---|---|
| A copy of a world is played elsewhere, or put online | `settle` draws a new harbour, and words that were not yet spoken give back their goods |
| An older save is opened | The site still has what sailed after it. Goods loaded since then are in the stores and on the ship: that is a cheat we live with, as with any older save |
| Another machine takes over an online world | It opens the harbour with its own `epoch`. The site refuses the one before |
| The site is away or older than this | The window says so, the words wait |
| The friend's game sends nonsense | `_read` keeps only what we know, in numbers that can be |

What a friend is told of us (`about`): rank, what comes ashore in a minute and which goods we can use.

## Testing

`tests/feel.sh`, `tests/net.sh` and `tests/voice.sh` run through `tools/lag_proxy.py`, which delays, shuffles and drops packets. Default: 150 ms ping, uneven, 2 % lost. Change it with `LAG`, `JITTER` and `LOSS`. `KBIT=256` makes the line of every client that narrow, each way, with a queue of `QUEUE` (300) ms.

- `tests/feel.sh`: how long actions take and how evenly others move. Before clients were trusted: 13 % stuttering frames and 200 to 225 ms per action. Now: 1 to 2 % and none.
- `tests/voice.sh`: one speaks, two listen, one has voices off, one floods the host.
- `tests/net.sh`: 8 clients build, fight and chat. All worlds must be identical and no guess may be left over. Two of them fall: one is borne by a friend, set down and lies there, the other wakes, and all must see the same. Then every second one lifts and throws the one before it, and the last leaves with a friend on the shoulder. Nobody may hang on who is gone, and all must be able to walk.
- `tests/flood.sh`: four crews go over into the next garden with real games. A host with two guests on a bad line, the same with one who is killed, one who comes late and one who stands still, a dedicated server that is empty for a moment and started again afterwards, and a host alone. And a host that is killed between the landing and its own new world: what was done until the door shut is kept. All others must stand in the same new world without a menu, and the old one must still open.
- `tests/online.sh [scene ...]`: real games against a stand-in for the site and its crossing (`tests/online.py`), which keeps to the same rules about hosts and epochs. Three leave one after the other, a host is killed, a guest's line dies, addresses change, one sleeps too long, the site is away, and two find each other only through the crossing. `blocked`: nothing comes through to it. `CROSSING=/path/to/rmh-crossing` puts the real service (`web-rs/crates/crossing` of the site) in the place of the stand-in. `ships`: two gardens trade, an answer is lost, a game is killed in the middle, and all goods are counted. It measures how long nobody could play.
- `tests/crew.sh [scene ...]`: a host and a guest play a scene from `tests/crew/` together. In simulated time: every picture is 1/60 s however long it takes, the two real games take turns, one picture each, and the word that passes the turn carries the clock (`Net.clock`). What one sends is at the other in the same picture every time, and an answer takes three of them, 50 ms, so what has to be there at once cannot have waited for the host. So a scene hardly depends on how quick the machine is or which scene came before it, and a pair of games plays many. See `tests/crew_pair.gd`. ENet has the engine's clock and cannot be simulated: with `LAG` the two run side by side on the clock of the wall, and `still`, which is about ENet's patience, always does. Anything that two people do to each other or play together gets a scene. `naming`: both ask for the name of the same beast in the same moment. `helper`: a tame one while its person rides, is carried and falls. `flood`: the whole end of a garden by keys and mouse, from the table to what stands in the next one. What a scene can do: `tests/crew_bot.gd`. The scene `deck` compares where somebody walks on the Behemoth with where the host shows them at the same moment of their clock: at most 0.3 m apart, and whoever stands does not move at all. Two things it counts by themselves. In the 0.2 s after somebody got on they can be up to 1 m apart, because each machine has the hull at another moment of its way. And where one of the two machines falls silent for a third of a second, the other lets the person go on for up to 0.25 s and slides them back: about a metre after 0.35 s, 5 m at the 40 m/s of a wheel of eyes. Such pictures have limits of their own, and there may only be few of them (`CrewScene.silences`).
- `tests/goodbye.gd`: real games get SIGTERM while they play, load, knock or stand at the title, and a goodbye is lost once. A guest, a server and a game that hangs get it twice. Part of `tests/run.sh`.
- `tests/line.gd`: one side stands still for 12 s, a guest and a host who build a world for long, a host and a guest who leave meanwhile, and when a host counts as silent. Part of `tests/run.sh`.

## Discord

`native/src/discord.rs` owns the pipe to the Discord app on its own thread. `scripts/client/discord.gd` decides what to say. No SDK, and no invitations: Discord only opens those to approved applications.

| Line | Says |
|---|---|
| First | what you do and where, then the most pressing trouble: a worm close by, a raid, a storm. `doing()`, `danger()`, `place()` |
| Second | rank and the way to the next one, crew size when others can join. `rank()` |
| Over the large picture | planet, spice taken, buildings, harvesters, money. `works()` |
| Over the small picture | the vehicle's hopper, the pack, the machine or building in hand, raids won |

`doing()` goes from the most to the least urgent, first match wins. A new vehicle, window or activity needs a line there and one in `status()` of `tests/client_bot.gd`. Work counts for 12 s after the last move and windows after 2.5 s, so the text stays calm. `tests/discord.sh` takes a real game through every situation, beside a stand-in for the app.

**Setting it up.** The game's application lives at <https://discord.com/developers/applications>. Its name is what Discord shows after "Playing". Its *Application ID* is in `project.godot` under `discord/application_id`. The ID is public, it is not a key. Without one the feature and its setting are hidden. `MESSIAH_DISCORD_ID` overrides it for tests. The pictures come from `docs/discord/` and `assets/icons/` on `main`, so a renamed file there breaks the status of released builds.
