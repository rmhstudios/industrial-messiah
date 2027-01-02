# Online worlds

A world can live on RMH Studios instead of on somebody's computer. It runs only while somebody is in it, on the machine of whoever came first, and goes from one to the next as they leave. The site keeps the save, the list, the codes and passwords, and says who hosts. Its half of the contract is `docs/hosted-worlds.md` in the repository of the site. Change both together.

| File | What |
|---|---|
| `scripts/account.gd` | The autoload `Account`: signing in through the browser, the key, and every question to the site (`api`), which says `User-Agent: IndustrialMessiah/0.6.3` with its own version: the site counts by it whom it turns away |
| `scripts/online.gd` | The autoload `Online`: the worlds, the way in, hosting, changing hosts |
| `scripts/cloud.gd` | The autoload `Cloud`: the player's own worlds on their account, see "Worlds on the account" in `docs/networking/cloud.md` |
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
2. One save is written, with what those who stay carry and where they are (`Sim.saving.to_pass`). It goes to the site and, as `yours`, to the one with the shortest line whose world stands.
3. `pass` at the site, then `go`. That one joins, gets the next epoch, opens a port and says `_yours(true)`. If nothing comes for 12 s the next one is asked. If nobody can, the world rests.
4. `moved` to all. They ask the site, get a new ticket and connect. The old host goes once they have.
5. `_cross` in `main.gd` builds the world again behind the picture, as after a flood. The land is the same, so it is kept (`TerrainView.kept`), which is most of the work. Then everybody stands where they stood and looks where they looked (`Online.back`).

**When a guest hears nothing** for 8 s, it asks the site who runs the world, and keeps listening: if the host is heard again before it is settled, nothing has happened. Often only the guest's own line broke. So the first question goes without `lost`, and if the same host still holds the world, one new line to him is tried, for 5 s at most (`QUICK`). The site is asked with `lost` all that time, so a crashed host is replaced no later for it. If the new line does not come up, the guest goes on with `lost`, and after 20 s of `wait` asks without it again. After a crash the site waits until it has not heard the host for 13 s, then the first who asks opens the last save. Up to a minute of work is gone, never more.

Nothing here may wait for the disk, the site or a peer without an end. The longest a closed window can take is 45 s, with a site that does not answer and guests who do not go. It is usually under one.

**On your own machine**: `--site http://127.0.0.1:PORT` or `MESSIAH_SITE`. Without encryption only there. `MESSIAH_BROWSER` is a program that gets the page in place of the browser.
