# Strife and the armoury

**Order, scope and state are in `2026-12-30-30-major-update.md` now.** Of this one "What the tasks agree on" still holds.

Designs: `specs/2026-12-30-21-strife-design.md`, `specs/2026-12-30-22-armoury-design.md` and `specs/2026-12-30-23-strife-and-the-garden-design.md`, how both join the game that is there, and `specs/2026-12-30-24-swords-and-works-design.md`, what fights and works give each other. `_constraints.md` holds for all of it, but for two lines: `Sim.FORMAT` and `Data.VERSION` go up once, in task 2, when buildings, items and messages have changed. Every task ends with `tools/check.sh` clean and `tests/run.sh` green, and with a commit.

| Task | What | Files it owns | After |
|---|---|---|---|
| 1 | Wrath, bands, parties, raids without a clock | `scripts/sim/**`, `native/src/foes.rs`, `scripts/data.gd`, `scripts/verses.gd`, `tests/*.gd`, `docs/ARCHITECTURE.md` | |
| A | Models of the four weapons | `tools/blender/arms.py`, `assets/models/arms/` | |
| B | Models of what stands on held ground | `tools/blender/camps.py`, `assets/models/camps/` | |
| 2 | Held ground and spoils: rules | as 1 | 1 |
| 2b | Writings, and defence that is supplied: rules, both runs of the balance bot | `scripts/data.gd`, `scripts/sim/**`, `native/src/factory.rs`, `tests/balance_sim.gd` | 2 |
| 3 | What is seen of 1, 2 and 2b: toasts, Standing, map, chains, banner, ghost, spoils on the ground, guide | `scripts/client/**` but `player.gd`, `figures.gd` | 1, B |
| 4 | Weapons: rules, tiers, imbuements as things that are made, the byte in the message | `scripts/sim/**`, `scripts/data.gd`, `scripts/wire.gd`, `scripts/net.gd` | 2 |
| 5 | Weapons in the hand: strokes, beats, specials, particles, the shop's window | `native/src/strokes.rs`, `tempo.rs`, `figures.rs`, `scripts/client/**`, `shaders/` | 3, 4, A |
| C | The keeps: pieces, and the first whole one, the king's bedchamber | `tools/blender/keeps.py`, `assets/models/keeps/`, `scripts/sim/keeps.gd` (the maps alone) | B |
| 5b | The garden joins in: watchmen with a leash who go along, the seraph and the hare against parties, plagues, pilgrims, scroll, covenant, deeds, guide, old worlds, `GAME_DESIGN.md` | `scripts/sim/**`, `scripts/data.gd`, `scripts/client/**`, `tests/` | 5 |
| 6 | Keeps: walls that hold people, blows and sight, the way through them, chambers that wake, gates, keepers, caskets | `scripts/sim/**`, `native/src/`, then `scripts/client/**` | 2, 3, C |
| 7 | The other three keeps | as C | the first has been seen and liked |
| 8 | The four captains, what they leave for people and for the works, and the four angels in bonds | to be laid out when 5 and 6 are played | 5, 6 |
| 9 | The crooked serpent: four guards that the captains' gifts break, the fight, taming, riding. Serpents of the grass flee and are ridden no more, `specs/2026-12-30-25-serpent-design.md`. Both in one step, so that nobody loses the ride before there is a way back to it | `scripts/sim/**`, `native/src/` (worms), `scripts/client/**`, `tools/blender/` | 8 |

Tasks A and B work in a worktree of their own. No two tasks that run at once share a file.

## What the tasks agree on

**Bands (task 1).** `Sim.Ent.band: int`, 0 for none. `Wrath.bands: {id: {kind = "party" | "raid" | "hold", house, at: Vector2, ...}}`. Whatever counts or clears enemies does it by band. Helper `Wrath.of_band(id) -> Array[Sim.Ent]`, `Wrath.muster(kind, house, at, budget, opts) -> int` makes one and returns its id. `raid.n` counts the raid's band alone.

**`raid_t`** keeps its name and place in the save, and means: seconds until another raid *may* come. So `s.raid_t = 1e9` still means that none does. The part has the same for parties, `party_t`.

**Wrath in `state`.** `{w = [4 whole numbers], full = what it takes for a raid now, bands = [[id, kind, house, x, z, how many live, what they are after], ...]}`, only parties and raids. A toast of kind `"raid"` stays a raid's alone, a party's is of kind `"bad"`.

**Raiders in Rust (task 1, used by 2).** A row grows by what it is after: post x, z and leash (0: none), and a goal of its own, x, z, that is not a building (a harvester). A post is kept: they walk back to it when nobody is within sight or it is further than the leash.

**Held ground in `state` (task 2 to 3).** Part `strongholds`: `{at = [[id, x, z, house, kind, how many live, broken], ...]}`, kind 0 squatters, 1 stronghold, 2 high place. Request `banner [id]` after 3 s of holding {use}, judged again by the host.

**Items (task 2).** Appended to `Data.ITEMS` in this order, never before the old ones: `blade_shard` Broken blade, `shroud` Shroud, `quill` Black quill, `ember` Live ember, `seal` Seal of wrath. Not in `Data.BUYABLE`, and no machine takes them.

**Weapons (tasks A, 4, 5).** Ids `sword`, `gideon`, `abishai`, `breaker`. A model lies in the frame of the blades in `people.py`: the hand's grip is the origin, x across the blade, y along it to the tip, z through it, metres. Files `arms/ID.glb`, at most 9000 corners, and `arms/ID_far.glb`, at most 1200. One model holds all five tiers: UV2 of a corner is (first tier, last tier) that shows it, 1 to 5. Vertex colour alpha is 1 at the edge that cuts and 0 at the grip, for heat and imbuements. `arms.py` prints for each: grip of the second hand, where the edge begins and ends. What somebody holds goes with their pose: one byte, weapon in bits 0 to 4 and tier in 5 to 7. Imbuements go with `gear`.

**Keeps (tasks C, 6).** `Keeps.MAPS: {og = [...]}`, rows of letters, one letter for a tile of 2 m, 36 x 36 at most, first row in the north (-z), middle of the map on `Terrain.outposts[i]` snapped to 2 m, the gate towards the field. `#` wall, `.` floor under the sky, `,` floor under a roof, `D` a door, `G` the gate, `I` the inner gate, `P` a pillar, `~` slime, `f` a fire, `c` a casket, `1` to `9` where the enemies of that chamber stand, `K` a keeper, `a` the angel in bonds, `B` the captain, `A` the altar. What is not on the map is outside.

**Watchmen (task 2 already).** `Sim._guard` gets its leash of 60 m from the tower together with the first camps, or they would walk into them. That they go along comes with 5b.
