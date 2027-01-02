# Raids, houses, held ground, weapons

## Who sends raiders

No clock does. What the crew decides moves what the house thinks of it whose land it touches, and `Wrath` answers there with a party, or at the base with a raid. A new decision is two calls: `deed(house, key)`, with its number in `Data.BONDS` and its cause in `Wrath.WHY`, and `anger(house, points, ask)`, with `ask` as `{what, id}` or `{what, at}` if it has a place, and its word in `WRATH.say`.

- **The relationship** is `Sim.rep`, -100 to 100, one number per house, and the only one a player is told. `Wrath.move` alone writes it: it keeps rivals apart, holds a truce and says when a level changes. Friends and houses in a truce send nobody, neutral ones only parties, hostile ones raids as well (`friendly`, `at_peace`, `hostile`).

- **Wrath** is `full_of`, one number per house, hidden from players: it only decides when somebody comes. A party comes for every `step` of it, once in `rest` seconds and only if what angered them is still there: somebody digs, tows or walks in the new field. A raid of a hostile house comes at `need(house)`, once in `raid_rest`. `Sim.raid_t` is what is left of that. `Wrath.coming` is the house that only waits for it, at least a minute, so that a hare can tell. A `raid_t` above `WRATH.never` keeps parties away as well: tests and films set it to 1e9.
- **A band** is `Ent.band`, given by `muster(kind, house, at, budget, opts)`. Whatever counts raiders, frees something when they fall or sends them home asks `of_band(id)`, never for all enemies. Never more than `WRATH.awake` are awake. A part that musters a kind of its own, neither `party` nor `raid`, looks after that band itself, `drop(id)` included.
- **What raiders are after** is in their row in `native/src/foes.rs`: somebody close by first, then a post they keep (`post`, `leash`), then a `goal` with the `reach` at which they stop, then buildings. `Ent.way` changes that order and how they walk, see `Raids.WAYS`. `Ent.heart` 0: they neither guard nor step aside.
- **The course of a raid** is in the part `raids`: a style for each house, its leader (`lead` in `Data.ENEMIES`), the toll, shields on wheels (`thing`, never counted) and friends who help. `Sim.raid` may be a secret: clients get `Raids.told()`.
- **A blow** goes through `SimFight.struck`, which knows guards and halos, and whoever staggers somebody calls `SimFight.reel`: nobody is staggered twice within `Data.FIGHT.firm` seconds, and those of `SimFight.steadfast` by a parry alone. The client asks the same two, so it sees at once what the host will say. In a snapshot of an enemy `auto` means that they crouch to step aside, and `flag` that they have no heart left.
- **Chains** are `Ent.chain`, the band that holds a harvester. `harvest.tick` and `crawlers.tick` stand still, `Wrath` puts it back where it was, since its driver's machine may not know yet. The feature of the same name keeps `chained` and tells the driver's own machine with `holds(id)`, from the word "hook" on, half a second before the state says so, until nobody of that house is left near it. `PlayerRiding._chained` then stands still, `tests/crew/chains.gd` plays it with two. `--shot chains` shows it.
- **What a player is told.** A band on its way is on the maps. One that lies in wait beside a wreck is not: maps, arrows and the music of a fight ask `hides(e)` of the feature first.

## Envoys and debts

`scripts/sim/parts/envoys.gd` keeps where each envoy is and how many debts each house owes, numbers in `Data.ENVOYS`. A debt is spent where it counts: the part `parley` for a bargain (`debt` in the terms), the part `demands` for a demand or a tribute. Whether somebody will be caught is settled as he leaves and never sent. `why_not` is static: host and client ask the same.

## Held ground

The part `strongholds` holds ground against the crew: squatters on four veins of the plateau, a house on the rock beside each of the fields 1 to 3. The numbers are in `Data.HELD`.

- **Where, and what stands there, is never sent.** `Strongholds.places(terrain)`, `camp(terrain, id)` and `posts(terrain, id)` are static and give the same on every machine. `state().at` says who lives there and what is broken, `Strongholds.bar(kind, house, at)` is the row for `keep_out` on both sides.
- **A garrison is numbers until somebody comes near** (`wake`), then a band of kind "hold" (`Wrath.muster`), each with a post and a leash. The part shortens that leash to `STILL` while nobody has been seen, so they stand. One who sees somebody lengthens it for all. It drops the band when everybody has gone and remembers who has fallen. No more than `Data.WRATH.awake` raiders are awake anywhere, so some may wait inside: they count as living.
- **What breaking one does to its house** is behind `parts.wrath.stronghold(house, at)`. `held_from(house)` counts those that are broken now.
- **The houses on fields 1 to 3 live in fortresses.** `scripts/sim/forts.gd` says which models of `assets/models/forts/` stand where. The feature `forts` draws them, one mesh for each material of a fortress near and far, lights their lamps, bakes their triangles into blocks of 16 m of `NativeSolid` (`lay`: they claim only tiles no building has) and brings them down when `broken` turns true. Nothing of this is sent.
- **Nobody holds ground** under *Swords into plowshares*, in the flood, and in a world whose `raid_t` lies beyond `Data.WRATH.never`, as in most tests and films.
- **Keeps** on the rocks 4 to 7 are a part of their own, `keep` (`KeepRules`), with its numbers in `Data.KEEPS` and tests in `tests/rules/keep.gd`. A garrison is a list per chamber until somebody comes or is heard, then a band of kind "hold" per chamber, never more awake than `Data.WRATH.awake`. Chambers are worked out from the map (`KeepRules.plan`). `KeepRules.rows(ter, id, flags)` gives the rows for `keep_out` on both sides. Whoever fells a captain calls `parts.keep.fallen(id, folk)`, who struck last first.

`Sim.fight.hurt_enemy` tells the part of everyone who falls. What they leave lies in `spoils` and goes out in `state` as whole numbers, four for each. It has its own dice, so nothing else in a world falls differently.

## Weapons

The part `arms` owns who has which weapon at what tier and what is set into it (`Arms.row(name)`), the shop's requests (`arm_make [weapon]`, `arm_raise [weapon]`, `arm_hold [first, second]`, `imbue_make [id]`, `imbue_set [weapon, place, id or ""]`) and every blow. Numbers: `Data.WEAPONS`, `ARM_TIERS`, `IMBUE`, `ARMS`.

- **Pose:** one byte beside the pose, `Arms.byte(weapon, tier)`: number in bits 0 to 4, tier in bits 5 to 7, 0 for none. A second, `only`, is sent only while it is not 0 (1: the spear is set). A client appends both to `Net.send_state` as entries 13 and 14, everybody gets them as entries 15 and 16 of a people row. The host takes the tier from what they own. The numbers from `Figures.WAVE` on are no weapon's: a gesture (`Player.tools.mime`, wheel in `features/gestures.gd`), taken from anybody, posed by `figures.rs` whatever they hold.
- **A blow:** `attack [heavy, yaw, hits, turned, weapon, blow]`, blows 0 to 2 quick, 3 heavy, 4 what only that weapon can. Without the last two it is the sword.
- **One rule for both:** `Arms.meet(e, weapon, blow, ctx, up, now)` answers "halo", "guard" or "" as `SimFight.struck` does, which it calls. `Arms.met` is reach and arc, `Arms.hit` the harm before imbuements.
- **State:** `{name: {own, hold, have}}` for everybody who is there, and under `Arms.LIT` and `Arms.EYE`, keys no name can be, what burns or is slowed (`id << 6 | bits`) and whom the hunter's eye marks.
