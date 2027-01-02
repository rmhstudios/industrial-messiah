# Fortresses and manna works

**Asked by Alex, 2026-12-30:** the houses' strongholds are "like a large fortress you can attack", each house's its own. And manna works, where a house digs and refines manna, "that you can attack". Everything below is how; none of the numbers was shown to him.

## Fortresses

On the rocks of the fields 1 to 3 (Gihon, Pison, Euphrates), in place of the tents. Fields 4 to 7 have the dungeons, squatters keep their tents. The banner stays in the middle, the rules of `Strongholds` stay as they are: fell the garrison, hold {use} at the banner, the ground is yours. Then the fortress falls down, since that is where the crew builds.

- **The ground.** Flat (5.0 m) to 30 m from the middle, within 0.5 m at 34, falling away after that. So nothing reaches further than 33 m, and whatever stands beyond 28 m goes 2.5 m into the ground. Two ore veins, 7 m round, lie 20 m to the left and to the right of the middle: nothing stands on them.
- **Frame.** The middle is (0, 0), the field lies towards -z, x to the right, metres. A piece looks to -z as all models do (+Y in Blender). `scripts/sim/forts.gd` has a table for each house: rows of [model, x, z, yaw in degrees]. Host and client read the same, nothing is sent.
- **Open to the sky**, walls 6 m and more, two ways in at least: a gate towards the field that is watched, and another that has to be found. Everything one can walk on is the rock itself: no stairs, no upper floors, since raiders have no height of their own.
- **Read as a black cut-out** each is another shape: Gihon round, Pison square with towers, Euphrates grown.

| House | Shape | Way of fighting it echoes |
|---|---|---|
| Gihon, blue, "A time to keep silence" | Two round walls, one within the other. Outer wall 30 m from the middle, eight slender towers with crescents. The gate of the inner wall (12 m) lies at the back, so one walks half round between the walls. Inside a needle of a tower, 26 m. Few lamps, all with shutters. Long blue cloths | Ambush |
| Pison, gold, "The gold of that land is good" | A square of 58 m, terraces and pillars, four broad towers for archers at its corners, a gate like a toll house with two passages, a counting house with a golden roof, awnings | Toll and archers |
| Euphrates, green, "The roots break the stone" | A ruin that a garden has broken: leaning walls held by roots as thick as a man, halls of bundled reeds with round roofs, a channel of water through the yard, two gaps in the wall as well as the gate | Sabotage from many sides |

Pieces are MultiMeshes, each with a `_far`. A whole fortress stays under 250 000 triangles near and 25 000 far.

## Manna works

`Data.DIGGINGS`, part `diggings`, feature `diggings`. On screen: *manna works*. One at the edge of every field from 1 to 7 whose rock a house holds, outside the walls, on the rock beside the way from gate to field. A great wheel that dips into the grass, a channel, vats, jars. Its looks are its house's.

- **Attack it** with whatever hurts a raider. It is a thing among the enemies as `cover` is: `works`, firm, no blow of its own. Its guards are a band of kind "hold", fewer than in the fortress, and come out when somebody is near.
- **Broken, it pays** what it has stored: manna, more on later fields, and some plate and steel. The store fills in 40 minutes, so whoever comes back early finds little.
- **While it is broken** (30 minutes, and until nobody is within 90 m), the house takes no share of what you dig on that field, though its fortress stands, and its raids are 15 % smaller. So breaking works is the small step before a fortress, and worth repeating.
- **The house minds:** relationship -6, and it is stirred up by 12 points, with the works as the reason. Its rival is not pleased by that: nobody is paid for a raid.
- With the fortress taken the works are gone, and are back when the house is.
