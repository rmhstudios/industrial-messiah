# Worlds on the account

A player's own worlds, not those of `docs/networking/online.md`. They live on this computer, and `scripts/cloud.gd` keeps them on the account as well. The site's half of the contract is `docs/cloud-saves.md` in its repository. Change both together.

**Rule: the file here comes first, and no save is ever written over unseen.** `Net.saved` tells `Cloud` that a save is on the disk. It then sends the file as it is, with its SHA-256, while the game goes on. Nothing of it runs in a frame but the hash.

**Comparing, not remembering.** `user://cloud.json` says for each world which version of the site and which file here were last the same (`rev`, `sha`). Whether something has to go up or come down follows from that and the files (`Cloud.state`), so there is no queue that could be lost. If the file itself is lost, `_match` finds again what is equal, and the rest shows up twice instead of being mixed.

**The name is in the save**, and so are the picture and what everybody did there, see "Saves" in `docs/architecture/saves.md`. So another name is a new version like any other, with the same answer to two computers that did it at once. The site only repeats the name for its list. Two worlds may have the same one, and what is equal is found by its hash, never by its name. For a world that is only on the account `Cloud.show` fetches the save to see its picture, one at a time and only for rows that are on screen.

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
