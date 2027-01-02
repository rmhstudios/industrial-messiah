# Ships between gardens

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
