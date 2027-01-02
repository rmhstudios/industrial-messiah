# Tiers, ranks, temple, scrolls

## Tiers

`scripts/tiers.gd` holds every tier and what follows from it: `Tiers.OF` per type, `Tiers.ROADS` for streams, whose tiers are types of their own, `Tiers.FLEET` for what a lesson gives to all harvesters or spires. Tier I is the row of `Data.BUILDINGS`, number for number.

A tier belongs to one building: `Factory.B.tier`. Its `type` stays, and `b.def` is `Tiers.row(type, tier)`. Whoever asks for a type never has to know of tiers. Whoever wants a number of a standing building asks `b.def`, never `Data.BUILDINGS`, and for its price `Factory.price` or `Factory.worth`. `Factory.refit` changes it in place and `NativeFactory.refit` the numbers in Rust.

The part `trowel` answers `raise [ids, tier]` and tells everybody `raised [[[id, tier], ...], who, which request]`. It saves the tiers itself, so the rows of buildings in a save are as before. Who builds a higher one at once and has been paid calls `set_tier`, or `tell_raised` for many. On the deck of the Behemoth `Village` answers `deck_raise` with `draised` through the same `Trowel.work`, and the tier is the sixth element of a row in `Deck.rows`.

A ruin keeps the tier as a seventh entry. So does a row of a tablet, and only above the first. Packed it sits above the two bits of the turn, so a tablet without tiers is the same bytes as ever, and bits that are no tier stay in the turn, where `Pattern.sound` drops the row. `Pattern.pick` says at which tiers a tablet is laid, for the host and for the preview alike.

**A new tier** of something: one more step in `Tiers.OF`, with its cost and the lesson (a row in `Data.TECHS`). A step names `from` where it is a choice. A new number that grows has to reach `b.def`, and `_nums` in `factory.gd` if Rust needs it. Then `tools/wiki.sh` and `test_every_tier`.

The Psalm of Skill makes what is raised faster: `_nums` tells Rust which machine is above tier I, `NativeFactory.skill_by` how much faster those craft and dig. Streams, spires, eyes and power do not count, and power draw stays.

## The offering

From rank 5 on a rank asks for goods besides manna: `offer` in `Data.PROPHECIES`, `Data.offer(rank, crew)` for a crew. The part `offering` holds what is given for the next rank only. `Sim.progress.second` raises the rank when the manna is there and `lacks()` is empty. `Sim.progress.rank_up` asks for nothing, so the console and tests put a rank there at once. `offer [item]` is answered at the scriptorium, `""` for everything asked. Everybody hears `offered [given, the rank it is for]`, whoever joins gets `{given}`. It is saved by the part, with the rank it was given for, so `Sim.FORMAT` stays.

## The temple

One building, `temple`, whose part `scripts/sim/parts/temple.gd` keeps how many stages stand, what lies there for the next one, and the gifts. Numbers: `Data.TEMPLE`, and `Data.temple_cost(stage, crew)` for what a crew needs.

- **Goods come four ways**, and none can bring more than is missing. By stream: the core takes what `NativeFactory.set_want` names, and the part collects it once a second. Out of chariot stops that unload and touch it side by side (`Temple.touches`). Out of a pack at the plans (`Temple.desk`). And on the shoulders of pilgrims, out of what the stores hold over `keep` and over what the pinned technology costs.
- **Pilgrims who haul** are a sum, not people: so many a second for each that the shrines count. `temple_haul` says every 10 s how many set out, and `NativeCrowd.haul` shows them on every client.
- **It stays.** `b.data.begun`, once anything lies there, stops it from being turned (`Factory.turns`). `b.data.stays`, from the first stage on, stops it from being taken down (`Factory.held`). Before that, taking it down pays everything back. The feature sets both on the client's building from the state.
- **Gifts** go through `Sim.mod` like everything else that changes the world. Under water nothing is brought. It is no cargo: another garden begins without it.

## Scrolls in jars

`scripts/sim/parts/scrolls.gd`, words in `scripts/sim/riddles.gd`, numbers in `Data.SCROLLS`. From a rank on, five jars lie hidden one after the other, then the treasury. The order of the kinds of place comes from the seed, but the host picks each place only when it becomes the next one, keeps it in the save and tells it (`scrolls`, the same as in `hello`), so no client has to work out where it is. `place` never fails: a kind of which there is no spot becomes open grass. Its `keep_out` rows are round, so the ark, which ignores rows like that, weighs them itself. A new garden begins a new chain. The relic goes along with the other trophies. The writing in the treasury (`lost` in `Data.RECIPES`) has no `field` and nobody else teaches it.
