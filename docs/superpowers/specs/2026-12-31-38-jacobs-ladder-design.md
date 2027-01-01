# Jacob's ladder

Idea 38, approved by Michael on 2026-12-31. "And he dreamed, and behold a ladder set up on the earth, and the top of it reached to heaven" (Genesis 28:12).

Late in the game the crew raises a ladder into the clouds. Up there is a second place to build, bright and quiet. It gives the last ranks something new, as the caverns do for the middle ones.

## What a player finds

- **The ladder.** Research *Jacob's ladder* at rank 12, then raise it on solid rock under a cloud. The line at the bottom says how far the nearest cloud is. Whoever uses it stands at its head. Friends all use the same one.
- **Islands of cloud** hang over the landing, others in every garden. The largest is over the middle. Some hang together by a neck of cloud, to others one leaps: whoever is up there is light, falls at less than half the usual pace and leaps twice as far.
- **The way home is a leap.** Whoever goes over an edge falls through white and comes out of the sky over the same place in the garden. Falling never hurts.
- **Manna gathers before it falls.** On the islands lie drifts of it. A *golden pot* (Hebrews 9:4) on a drift gathers raw manna. No serpent hears it, no field gets emptier. It counts for the rank like any other.
- **Lightning.** A *brazen rod* catches bolts. Each fills it for some seconds, in which it gives much power. The sky has only so many bolts, in a storm three times as many: more rods than bolts are of use only then.
- **Over the edge.** A stream that ends at an edge pours what it brings into whatever takes it straight below in the garden: a stream, a chest, the stores. Where nothing takes it, it waits.
- **All is light.** Machines up there need half the power, wind flowers give twice as much.
- **Quiet.** No raider, no serpent, no storm and no sun reaches the clouds, and nothing there harms the land.

## What it is made of

- **Beside the planet, not above it**, like the caverns and for the same reason: every place keeps one height. The clouds are the same tiles `Data.CLOUD.aside` *less* along x. `Data.above(x)` says whether a place is up there, `Data.skyward(p)` and `Data.loft(tile)` lead there and back. `Data.apart(x)`: in the caverns or the clouds, so out of the garden.
- **`native/src/clouds.rs`**: the islands from the seed, a height a metre. They are towers of cloud: round on top, and beyond their edge the height falls so steeply that nobody stands there. Nothing is dug, so nothing is saved or sent but buildings.
- **Part `clouds`** (bolts, what pots count) and **feature `clouds`** (what is seen, ladder, leap).
- **Rust factory**: a stream that points over the edge has the tile straight below as its next one. A rod is a kind of its own with seconds of charge.

## Turned down

- *Islands really above the garden.* Every rule and message knows one height for each tile. The caverns settled that.
- *Gathering cloud to build bridges.* A mechanic of its own. Necks and leaps do without.
- *Goods that lie on the ground below.* Nothing in the game lies about loose. Waiting loses nothing.

## Steps

1. The place: islands, how one moves and falls there, map and pictures. No way leads there yet.
2. Ladder, golden pot, brazen rod and the pouring, research, wiki, news.
