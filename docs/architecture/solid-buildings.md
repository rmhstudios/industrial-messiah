# Solid buildings

## Buildings are solid where their models are

`Solid.tris` takes the triangles of a model, `NativeSolid` (`native/src/solid.rs`) turns them into columns of 12.5 cm, once per game and behind the loading cover. Whoever changes a model changes its shape with it, there is nothing to set by hand. What no body can get to is filled, and a shape ends at the tiles of its building.

- **What counts.** The part `body`, and those in `Data.BODY` that move only within their own shape. Leaves, flowers, cloth and flames are listed in `Data.SOFT`, by material, or by model and material where the same material is solid elsewhere. `thin` is for stalk and leaves in one surface: only pieces as thin as a leaf are left out.
- **Who asks.** `World.solid` holds what stands on the ground and hears of it by `BuildView.changed`, `Deck.solid` what stands on the Behemoth. The feature `village` puts it there. The host has neither: its rules (sight, where somebody lies) ask `Data.TOP`, one height for a whole building.
- **`Player.ground.surface(p)`** gives `[height, building of the tile]`, and a third entry where no body can stand. `Player.walls.slid` moves any body, `Solid.go` your own.
- **Nobody gets stuck.** Whoever is in something solid, or in a pocket without a way out, walks through everything until they stand on a tile without a building. Walls of rooms still hold, unless there is no way between them.
- Streams, tracks and the pieces of rooms have no shape. Streams are waded in, the others go by `Factory.wall` and `Factory.deck`.

## The walls of a keep

A keep is no building: `NativeKeep` (`native/src/keep.rs`) takes its walls from the letters of its map and everything else as blocks that can be switched and moved. `KeepWalls` (`scripts/sim/keep_walls.gd`) puts it into the world and is what both sides ask; it leans on nothing of the client. `Terrain.level_keep(id)` makes the ground flat and raises the walls, `KeepWalls.fall` and `raise` take them down and up. Its static functions are the hooks: each does nothing where no keep stands. Raiders there see and walk by it, see `native/src/foes.rs`.
