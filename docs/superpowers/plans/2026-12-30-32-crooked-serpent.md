# The crooked serpent, the brood and the trophies: how the pieces fit

Design: `specs/2026-12-30-25-serpent-design.md`, `29` (spoils of kings). Where this file differs from them, this file holds. It is the contract between builders who work at the same time. If it cannot be kept, say so in your report instead of changing it alone.

## Who owns what

| Piece | Files |
|---|---|
| **rules** | `scripts/sim/parts/serpent.gd`, `Data.SERPENT`, `tests/serpent_test.gd`, one line in `strike()` of `scripts/sim/parts/arms.gd`, `docs/wiki/crooked-serpent.md` |
| **picture** | `scripts/client/features/serpent.gd`, `native/src/crooked.rs`, `tools/serpent.gd`, one line in `cut()` of `scripts/client/ents.gd`, sounds, a shot in `director.gd`/`stage.gd`, `tests/serpent_view_test.gd` |
| **brood** | `scripts/sim/parts/brood.gd`, `scripts/client/features/brood.gd`, `native/src/worm.rs`, `_worm`, `mount`, `hurt_worm`, `_drum` in `sim.gd`, everything else about worms in `ents.gd` and `player.gd`, `village.gd`, the hooks (tech, gear, guide), `Verses`, `docs/wiki/serpents.md`, existing tests that ride |
| **trophies** | `scripts/sim/parts/trophies.gd`, `scripts/client/features/trophies.gd`, `Data.BUILDINGS` rows `trophy_*`, their models and icons, `tests/trophies_test.gd`, `docs/wiki/trophies.md` |

Parts, features and number blocks stand already, as stubs. In shared files (`data.gd`, `sim.gd`, `world.gd`, `news.gd`, `lib.rs`) change only rows of your own. New tests go into files of their own, which `tests/run.sh` gets as one more word.

## What it is, in short

It sleeps under one deep, `Serpent.bed(ter)`. Its body, once awake, lies as a ring of `ring` metres round the middle, so everybody fights **inside** it. From wherever its head is on that ring it strikes inward. It never leaves the place.

**Waking.** A ram's horn that sounds within `DEEP_R` of the bed, somebody beside it who holds {use} on it while the crew has a seal of wrath: request `serpent_wake [horn id]`. Costs one seal. Not while `calm()` or the flood. The horn goes. Without a seal the prompt says only `It wants a seal of wrath`.

**Guards.** `gifts`: bed, step, eye, furnace. Whoever has won a gift (`parts.arms.row(name).have`) brings it to this fight in **any** weapon, set or not: that alone keeps it possible for one person. `missing()` is how many of the four nobody within `near` has. Mending is `mend[missing()]` a second, always. With two missing nobody wins, ever.

| Guard | Broken by | While nobody has the gift |
|---|---|---|
| scales | a heavy blow of someone with `bed`: open `open` seconds, for everybody | blows do `rung`, except on the head while it lies (`lies` of the act) |
| it turns | a blow out of a dash of someone with `step`: pinned for `pinned` seconds, for everybody | only one blow of each person in `shy` seconds counts |
| the earth | a blow on its back where it swims, by someone with `eye`: act `caught` | nothing drives it up, and each dive gives `heal` back |
| its breath | a blow of someone with `furnace` within `douse` of a line of coals puts it out | each line feeds it `fed` a second |

With the gift in the crew the guard still stands until the deed is done: scales are shut until the heavy blow, it shies until the dash. Damage: `Arms.hit(weapon, tier, blow)`, times `parts.scapegoat.might(p)`, twice for a blow out of a dash with `step`, times `body` unless on the head. No other imbuement counts.

**Course.** Above `under`: circle, strike, sweep, never the same three times. Below: also a dive every `dive` seconds, `legs` legs of `swim`, then `burst`; below half of its health the furrow changes whom it is after with each leg. Below `burns`: also `breathe`, which leaves two or three lines of coals, and `coil`. Its health is `hp * (1 + crew * (n - 1))` for the most people that were there, growing with them and keeping its share. Nobody within `near` alive for `empty` seconds: it lies down, whole. At 0 health: `lay`, and `spoil` goes to the stores.

**Taming.** Within `reach` of its head with a crook (`s.has_gear(p, "hooks")`) hold {use} for `tame`: request `serpent_tame`. Then everybody who was within `near` during the fight and is still here has tamed: `parts.brood.tamed(names)`, `tamed = true`, `happen("serpent_tamed", name)`, `ach("worm_kill")` for each, `act = ""`. Not fought twice in one garden. A save or a change of host during a fight gives the seal back; one that lies bowed stays so.

## Between host and clients

`emit("serpent", [act, gone, to.x, to.y, ring, since, whom])` for every act that begins. `gone`: metres its head has gone along the ring, so its base is `mid + Vector2.from_angle(gone / D.ring) * D.ring`, frozen but for `circle`, during which it grows by `pace`. `to`: where on the ground the act goes. It is fixed at the beginning; the client shows it from `aim` on. For `swim` one message each leg, `to` where that leg ends and `ring` unused. For `coil` `to` is the middle it closes round and `ring` the metres it closes to.

`state()` (only while it is awake): `{a = [the same seven], hp = share, open = bool, pinned = bool, missing = [names of gifts], coals = [[x, z, x2, z2, id, seconds left], ...]}`. `hello()` the same.

Static and pure in `Serpent`, asked by both sides, all in ground coordinates:
- `head(mid, act, gone, to, ring, since) -> Vector2`: roughly where its head is.
- `meets(mid, act, gone, to, ring, since_a, since_b, at: Vector2, air: float) -> bool`: does it hurt somebody standing there between those two moments. `air`: metres over the ground.
- `lies(act, since) -> bool`.

**Blows on people**: each machine asks `meets` for its own player every frame, `Net.send("took", [dmg, from, true, how])` through the same way as raiders' blows (`World._blow`/`guess`, see how `blows` are handled in `world.gd`). A dash makes safe for as long as it does with raiders; guard and parry do nothing. Where `s.trust` is off the host asks it.

**Blows on it**: `EntView.cut` asks the feature `w.feature("serpent").cut(o, yaw, weapon, blow) -> String`, "" or the part, and sends `"serpent_hit" [weapon, blow, part, dashed]` itself. The host believes the part, and that `p` is within `near`. Where `trust` is off the host judges by `head` and the ring.

`serpent_hit`, `serpent_wake`, `serpent_tame` are answered by the part `serpent`.

## Picture

`NativeCrooked.fight(what, t, gone, mid: Vector2, ring: float, to: Vector2, dt) -> Transform3D`: as `pose`, but the body lies on the ring from its base on, going under the ground after about 220 m of it or where it would meet its own head, and only the front quarter rises, strikes, sweeps and breathes towards `to`. `big` from `setup`. Times of an act come from `Data.SERPENT.acts`, handed in once. `part_at(p: Vector3, reach) -> int`: 0 none, 1 head, 2 body, 3 back where it swims. `aside(p: Vector2, r) -> Vector2`: pushed out of what lies on the ground, for `Feature.round`.

All that moves is one `MultiMesh` per model, far models beyond 150 m. Bar: top middle, at most 420 x 44, name `The crooked serpent` and one bar, `crowns()` true. Missing gifts are not written; what stops you is seen and heard: a blow rings and sparks on shut scales, the head leans away, the furrow mends, the coals glow in its sides. From the first day: a great furrow and bones round the bed, and a word on the map.

## The brood

Serpents of the grass (`sub` "" and "old", rogue or not) no longer die: at 0 health they drop what they drop today, shed their skin (`serpent/sloughed`, one MultiMesh, gone after 120 s) and go, state `leave`, and nothing hurts them any more. Nobody mounts them. `mount` takes `sub` "brood", "crooked" and "young".

Sounding any ram's horn (`thump`, or planting one) on open ground by somebody with a crook for whom `may(p)`: within `come` seconds one `Ent` "worm" with `sub = "brood"`, or "crooked" for whoever `folk` names, comes up beside them and circles for `waits` seconds. It answers nobody else, bites nothing, calls no alarm, is heard by no rule about serpents (not in `_serpents()`, `spook`, turrets). `WORM_TIRE` does not count for it. Hurt to the end it dives and comes again after `again`. It goes neither on rock nor into keeps, but home over the plateau as today.

`sub = "crooked"` rides at `Data.SERPENT.big` with `BROOD.seats` places. Its bones are those of `NativeWorms`; `serpent/head`, `serpent/neck`, `serpent/seg` and `serpent/tail` are drawn over them by the feature `brood`, and the usual rings leave it out.

When a ridden crooked one has gone right round a field (its angle about the middle sums to a full turn while within the field's radius + `wide`), noises in that field call no serpent for `keeps` seconds.

The crook: no research any more. Whoever knew it keeps it. It comes to everybody (`gear["*"]`) when three captains have fallen (`parts.keep.trophies().size() >= 3`), or when the crooked serpent has bowed. The guide's step `ride` goes and nothing takes its place but `serpent`: `Wake the crooked serpent and overcome it`, before `messiah`. A saved world on a later step must keep its place, see `OLD_STEPS`.

`stats.rides > 0` in a save without a `brood`: `open = true`.

## Trophies

`parts.keep.trophies()` says which captains have fallen, `parts.serpent.tamed` the skin. Each `trophy_*` is a building: no cost, no power, safe from everything, movable like others, one of each at a time, shown in the build menu only when won. Bed: four can sleep in it (as `bed`). Veils: three lengths, cloth in the wind. Antlers: over a door, show the second weapon of whoever is near on their hooks. Anvil: rings when something is made at the shop. Skin: 40 m, lies on any ground. They make nothing stronger. Pilgrims stop before them.

## How builders work

Own worktree and branch. English comments and dense style like the files beside. `tools/check.sh` after each edit. Run single tests by name, never `tests/run.sh` whole, never `tests/balance.sh`. The numbers in `data.gd` stand: change one only where a test of this contract fails, and say so. No tuning beyond that. No `Data.VERSION`, `Sim.FORMAT`, `Net.WIRE`. Commit every working piece.
