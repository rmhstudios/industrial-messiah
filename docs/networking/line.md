# A slow or silent line

**Standing still** for up to 20 s costs nobody the game, on either side (`Net.PATIENCE`). ENet by itself gives up after 5 s on a good line and does not tell the one it gave up. A line that is really dead is noticed after 21 to 40 s, as measured: ENet looks at the clock only when it sends something again.

**What a guest reads when it is over** (`Net._why_over`). ENet reports a host that closed and a line it gave up in the same way, so the guest goes by its own clock. Heard until now: "The host closed the session". Nothing for as long as `PATIENCE`: "The line to the host was lost". If its own game stood still that long, it says so, for how many seconds, because then the host has let go of it. That can come up to half a minute after it went on.

**Coming back by yourself.** When the line of a guest breaks, `Returning` (`scripts/client/returning.gd`) calls the same host again, in every game but those of the site, where `Online` sees to it. After 8 s without a word it tries a second line beside the silent one. If that one stands and the old one still says nothing a second later, only our line was dead, such as after a change of address, and the game goes on over the new one. If the host merely stood still, he speaks again on the old one, and nothing has happened. Once ENet has given the line up, the last picture stays under "Reconnecting", and we call for 90 s, with pauses that grow to 5 s. *Leave* and Escape end that. Then the guest says hello as ever: the host knows the id, lets go of the silent one and gives back name and gear (`Net._again`), and the world is built behind the picture (`_cross` in `main.gd`) and seen from where one stood (`Online.back`). Nobody comes back to a host who closed or sent them away.

**Nothing is held back** (`Net._be_patient`). When the round trip gets longer than it was, ENet by itself throws away up to 31 of 32 unreliable packets before they are sent, for seconds. The same brake narrows how much reliable data may be under way, so it slows orders and the world as well. We switch that off on both sides. With 8 guests on 256 kbit/s each, people used to stand still for more than 250 ms 97 times in four runs of `tests/net.sh`, now once. Orders arrived no later as far as the runs can tell: from guest to host 95 of 100 took up to 260 ms instead of 220, which is within the noise. The price is paid on a line that is really too narrow: nothing gives way there, and what is reliable comes late.

**Narrow lines.** Nothing in ENet slows down any more, so the host looks by itself (`Narrow`). What does not fit waits in a router, and the way there and back takes longer than it can. Is it 120 ms longer for a second, or 40 % if that is more, this guest gets every second word about what moves: people 15 times a second, the rest 5 times, streams and beasts half as often. Orders, `state` and voices go on as before. After 5 s of ease everything is sent again, and after twice as long each time that was too early, up to a minute. `NativeBeat` measures how far apart words come and shows what moves a little later.

**What a guest needs**, with a crew of 8 who all move, `tests/net.sh` with `LAG=75`. Voices come on top, see "Voices" in `docs/networking/voices.md`. Young: 41 buildings. Full (`FULL=1`): 2500 buildings, 24 raiders, 3 serpents, both giants, 5 harvesters, 3 chariots, 24 shrines.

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

## host_timescale

The host runs more or fewer ticks a second, and everybody's `Engine.time_scale` follows the variable. The line, saving, the beacon and the waits at the door go by the clock on the wall: a password must not be guessed ten times quicker. A host that cannot keep up falls behind, so guests take the pace from the stamps that arrive (`World._keep_pace`). At 10 a guest gets up to 60 snapshots a second, more than a narrow line carries.
