# The temple of Solomon

One great building, raised over many hours in seven stages. Approved by Michael as idea 4 of the brainstorm of 2026-12-31. Part and feature are both called `temple`.

## What a player does

1. Learns *Temple of Solomon* (tech `temple`, rank 9) and places the site with the build menu, 16 by 16 tiles on flat rock, one per garden.
2. Opens the plans at the desk beside the front stair. They show the seven stages, what the one at work still wants, and the seven gifts.
3. Chooses which gift this stage shall give. Any player may, and may change it until the stage stands. Without a choice a stage is not finished.
4. Brings goods: a stream that runs into the edge of the site, a chariot stop set to unload that touches it, their own pack at the desk, and pilgrims, who fetch from the stores when that switch is on.
5. Watches scaffolding and walls rise. A finished stage opens, can be walked through, and gives its gift for good.

The stages come in the order of the building, the gifts in the order the crew chooses. Nothing hurts the temple. Once a stage stands it cannot be taken down. The flood takes it like everything else, gifts included: the next garden begins without.

| # | Name | What rises |
|---|---|---|
| 1 | The foundation | paved platform, front stair, raised floor of the house |
| 2 | The great court | the wall round it with gates, cloisters along both sides |
| 3 | The molten sea | the great basin on twelve oxen, the altar of brass |
| 4 | The porch | the tower before the house, the pillars Jachin and Boaz |
| 5 | The holy place | the hall, open to the sky, with lampstands and table |
| 6 | The inner house | the cube behind it with the two cherubim |
| 7 | The golden roof | roofs and battlements of gold |

## Interface between the pieces

**Data** (`scripts/data.gd`)

- `BUILDINGS.temple`: size 16, `kind = "temple"`, `safe`, `max = 1`, `place = "solid"`, cat Faith, tech `temple`.
- `TEMPLE = {stages = [{name, cost}, ... 7], gifts = {id: {name, say, key, gain}, ... 7}, keep, carry, most, load, reach, desk}`. `gain` is added to 1 for the key in `MODS`. `Data.temple_cost(stage, crew)` scales like `tech_items`.

**Part `temple`** (`scripts/sim/parts/temple.gd`): `stage` 0 to 7 (how many stand), `have` {item: n} for the stage at work, `given` [gift id per finished stage], `next` gift id or `""`, `haul` bool.

- Requests: `temple_gift [id]`, `temple_give []` (all in the pack that is wanted), `temple_haul [on]`.
- `state()`: `{id, stage, have, given, next, haul}` while there is a site or gifts, else empty.
- Messages: `temple_up [stage]` when one stands, `temple_haul [n, to: Vector2]` when pilgrims set out with goods.
- `s.happen("temple", "", [number of the stage, 1 to 7])`.

**Native**: `Kind::Temple` takes from streams only what `NativeFactory.set_want(id, PackedInt32Array)` still allows, and never gives anything out. `NativeCrowd.haul(n, to)`: up to n who are at their shrine walk there with a basket and back.

**Models** (`tools/blender/temple.py`, all sharing one origin, the middle of the site on the ground, front stair towards +Y in Blender):

- `temple`: the bare site, what the build menu shows, and the desk with the plans.
- `temple1` ... `temple7`: what each stage adds, only that.
- `temple_works1` ... `temple_works7`: scaffolding, cranes, heaps of stone while that stage rises.

**Feature `temple`** (`scripts/client/features/temple.gd`, window in `scripts/client/temple_page.gd`) draws the stages as nodes over the site. The rising one is cut off at a height that follows the share of goods brought (`surf_cut`), with its works around it. Shapes for bodies come from the same models, made on a worker.

## Balance

No gift touches a key that earns: `strike`, `stores`, `pace`, `thirst`, `land_heal`, `serpent_ears`, `draw`. `tests/balance_sim.gd` learns `temple=N` (N: order of the gifts) and `temple=N gifts=1` (nothing to pay, to show how safe the limit is).
