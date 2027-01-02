# Places

## Fertile land

**Fertile land** is a grid beside the manna's, made by `native/src/fertile.rs` from the seed and `Data.FERTILE` alone, so host and clients build the same one and it is neither saved nor sent. Only which fields are held travels, as the part's `state()`. `SpiceField.fat_at` is what digging yields, `rich_soil` what the ground is by nature.

## The caverns

`native/src/caverns.rs` makes the rock, `scripts/sim/parts/caverns.gd` has the rules, `scripts/client/features/caverns.gd` what one sees and does.

- **They lie beside the planet, not under it.** The ground has one height for each place, and feet, tiles, streams, messages and saves count on that. So the caverns are the same tiles `Data.CAVERN.aside` further along x. `Data.below(x)` says whether a place is down there, `Data.across(p)` and `Data.other_end(tile)` give what is straight above or below it. `Terrain.height` answers for both.
- **Rock is two heights**, a floor that rises and a ceiling that comes down, a point a metre. `hem` keeps a body out of it, by the metres each point has to the next wall, so there are no shapes to collide with.
- **What is saved is what was dug**, pairs of tiles. The halls come out of the seed. The host decides when a tile is gone or falls (`rock`, `cavein`), whoever digs sees it at once.
- **A hoist is two buildings** in the core's list of streams, linked like the ends of a tunnel. The part sets and removes the second.
- **Only one of the two worlds is drawn.** While the eye is below, land, plants and sky are off. The rock is 64 pieces, drawn anew when something in them was dug, and only as far as one can walk from an open shaft: neither the view from above nor the map gives a hall away that nobody has found.
- **What may stand there** is `Data.CAVERN.may`. Machines there are no prey, make no noise that serpents hear and do nothing to the land.

## The clouds

`native/src/clouds.rs` makes the islands out of the seed, `scripts/client/features/clouds.gd` has what one sees and how one gets up and home, `scripts/sim/parts/clouds.gd` the bolts and what pots gather. Of all that only the buildings are saved.

- **They lie beside the planet, like the caverns**, `Data.CLOUD.aside` tiles along x, which is the other way. `Data.above(x)` says whether a place is up there, `Data.skyward(p)` and `Data.loft(tile)` give what is straight above or below it. **Whoever asks "is this the garden?" asks `Data.apart(x)`**, which is true for both places. `Data.under_sun(p)` turns any place into the one of the garden that it belongs to.
- **Every island can be walked or leapt to.** `clouds.rs` sets the gaps for a body that falls as slowly as `CLOUD.fall` says, and `test_gait_clouds` runs and leaps to every one of them. Whoever changes jumps, speed or gaps has to keep that test green.
- **Over the edge is home.** A few metres below the islands the view turns white, and at `CLOUD.gone` the player's own machine sets the body high over the same place of the garden. Falling never hurts.
- **Drifts of manna** are ore veins of `raw_spice` in `Terrain.ores`. Whoever goes over that list for the garden leaves out all that are `Data.apart`.
- **The ladder is one building**, `jacob` (the model `ladder` is a rung of the Behemoth's). Its head is only drawn, but `Factory._cloudy` keeps its place free. That function has all that may stand up there or leads there, `Data.CLOUD.may` the list.
- **A stream that ends over an edge** has the tile straight below for its next one, see `over` in `factory.rs`. `pours` says what catches it.
- **What a machine takes or gives** depends on where it stands: `Factory.kw`. Nothing up there is prey, makes a noise or touches the land.
- **Only one of the places is drawn**, as with the caverns, buildings included. Neither storm nor rain reaches up there.

## Ice

Still water freezes. `native/src/ice.rs` says which: the water lies in many separate bodies (heights under `Terrain.level` that touch, corners too), and a body whose mean run is below `STILL` freezes whole, so there is no edge in the middle of a lake. It is reckoned with the land, on the same thread, from the seed alone, before any keep levels its ground: host, guests and a loaded save agree without a message.

`Terrain.freeze(on)` only flips a switch. While it is on, `height`, `normal`, `face`, `wall` and `raycast` answer with max(land, level) on still water, so everything that walks does so on ice by the rule it has. `bed_height` (`bed` in Rust) is the land itself. **Ask `bed_height` for anything that is built or made from the land**, or that must come out the same in winter: heights of buildings, where a camp or a spring is looked for, meshes, plants. `wet` is "water there, under ice or not", `open` is water one can get into. Nobody builds where `frozen` is true.

The picture is separate: the water's sheet is the surface of the ice, `Garden.ice(k)` paints it from the banks inwards, with the still mask in the alpha of `flow_t`. `NativeWater` works its cells out anew after a freeze or thaw and finds them dry. Somebody under the ice as it forms is lifted onto it by their own machine (`PlayerWalk.surface_up`); after a thaw they simply fall in. Whoever freezes takes care that there is no ice in the flood.
