# How goods move

## Streams, right of way and power

What somebody chose at a building is one string, `B.filter`. It goes through saves, messages, ruins, balms and tablets as it is, so a new choice needs no new field. `Factory.minds` says which buildings have one, `Factory.proper` cleans what a client sends, and `Factory.heed` tells the core.

| Building | `filter` |
|---|---|
| Discerning eye | `gear,wire` straight on, `!gear,wire` all but these. At most `Data.EYE_MOST` |
| Parting of waters | The exit that is first, `0` to `3` quarter turns right of its `rot` |
| Stream | The side it takes from first, `1` to `3`. A tablet that is mirrored turns it round (`Factory.flipped`) |
| What draws power | `first`, `normal` or `last`, behind `gift` where a machine has the gift. Empty: `Data.POWER.first` are first, all others normal |

- **Power** is given out group by group in `NativeFactory.power`, each at least 12 %. Never ask `fac.sat` how well a building is fed, that is the whole garden: ask `fac.fed(b)` on the host and `World.fed(b)` on a client, which hears of the three `shares` in `state`.
- **Reading a stream.** The core keeps a `Meter` for each tile and answers with the mean of the stretch between two forks. A client that looks at one asks with `flow [id]`, nobody else is told.
- **Reading a machine.** The same question about a machine is answered from `gauge` in the core: pace, power, progress and what is inside. `Readout` (`scripts/client/readout.gd`) shows it under the name. A kind it does not know shows what it holds and its power, so a new building needs nothing there unless it has more to say.

## Golden tracks

`native/src/rails.rs` owns tracks, blocks and chariots, on the host and on each client. The host decides (`tick`), clients follow (`follow`, `hear`, `run`). What is saved of a chariot is its way and how far along it stands.

- **Blocks.** Lamps part the track. A chariot takes the blocks ahead that it needs to stop in, and waits before one that somebody else has. Who has not arrived for longest asks first. Nobody goes up to a dead end while another one is in there.
- **Direction.** `rails/round.rs` gives each stretch between two points one direction, the best it finds for the trips that are made. Going against it costs so much that only the first and the last stretch of a trip see it, while nobody else is there. A chariot turns round only where it stands. If it has no way from there, it runs on to the nearest place from which there is one and comes back. That is how it gets to a stop nearer than it is long.
- **Stepping aside.** Of those who wait for each other in a ring, the one who arrived last goes to a block that none of the others needs next. So does one who never leaves a block for which another waits. Once a trip each.
- **Beasts.** They walk over track and never choose a place on it. `Herd::aside` takes them out of the way of a chariot, so none is ever thrown.
- **The whirlwind.** Where a ring lasts all the same, one of it goes up after `Data.CHARIOT.whirl` seconds: who has not arrived for longest, but first who has a place to come down at once. Without one it hangs over where it rose and holds nothing, so that the others can move, and who stood in the ring goes on first. What comes free on its way is its own before anybody on the ground gets it. After a while it looks for a place beside its way too, but only where it could go on to its goal, forward or turned round. Only one hangs in a net: another one goes up only if it leaves the first one its place, or as the second when the first has hung for a minute. The place is looked at again in every tick. If it is torn or taken, the search begins anew, and only where no track is left at all it comes down as it is, broken. If no place on its way has come free after 5 seconds, it comes down where it rose as soon as that is free, whether or not it has a goal or a way to it. Its state is `fly`, `height(id, car)` says how far a car is up, and clients hear of the place with the way. It is saved where it will come down, or as hanging. A driver's chariot never goes up, and nobody gets on or takes the reins up there.

Every rule was measured on 2700 nets of up to 20 rows. Before you add one, do the same: most that looked right cost more than they gave.

## Scarlet cords

`scripts/sim/parts/cords.gd` owns which posts are tied, by the tiles they stand on, so a tablet, balm or an old save that brings posts needs to know nothing of it: whatever stands untied and is new gets tied. All sums about a cord are static there (`ring`, `along`, `way`, `bars`), and host and clients use the same.

- **The tie is shared, the ride is your own.** The host ties and checks, clients see their own tie at once and take it back when the host has not agreed. Riding is `Player.guide` in `scripts/client/features/cords.gd`, nobody is asked. Others see the pose `Figures.HANG` and a place like of anybody who walks.
- **What bars a cord** is land and water, never a building. What bars a rider is a building: they draw up their legs over a low one and let go before a high one or a wall.
- **A post that breaks** remembers its cords (`fallen`) and has them back when it is mended. One that is taken down forgets them.
- **Drawing.** One MultiMesh, one tube for each cord, bent by the shader. It is written when something was built or tied, never by the frame.

## Vehicles and what is in their way

`Factory.roads()` is the ground plan of everything built that nothing can roll over, laid anew after such a thing was built or taken down. `native/src/roads.rs` answers two questions on it: how deep a hull is in something (`depth`), and the way round it all (`way`). `scripts/sim/tracks.gd` drives by that: `drive` for the autopilot on the host, `step` for whoever sits at the wheel, so both meet the same walls. A hull that is in something already, because it was built over, may move wherever it is less deep. The feature `hulls` keeps people on foot out of them.

## Ships

The part `harbour` decides which goods go where, the feature shows it, and `scripts/ships.gd` (autoload `Ships`) carries words between the part and RMH Studios. The part never waits and never calls the site. How nothing gets lost is told in "Ships between gardens" in `docs/networking/ships.md`.

- **Two places for goods of friends.** `lying` is at the quay, `yard` is ashore. `second` carries from one to the other for `Data.ashore(level, crew)` talents' worth a minute. Only `Sim.economy.can_afford` and `Sim.economy.pay` know of the yard, and `World.have` and `World.stock` on the client. So a rule that costs goods asks these and never `storage`. Selling, streams, withdrawing, offerings for a rank and loading ships look at `storage` alone.
- **`place = "shore"`** asks for dry ground under all of it and open water at `Factory.berth`, along the length of a ship. `Factory.turns` says that such a building stays as it stands.
- **The ship is a picture.** It lies there when a friend's offer waits or none of ours is out, and finds its way along the river by itself (`_course`).

## The multitude

**Nothing is sent per person.** `scripts/sim/parts/multitude.gd` decides how many pilgrims there are, whom they look up to and whose ten walk along, and tells that in one short message, `multi`. Every client works out the rest by itself (`native/src/crowd.rs`): where each of them stands and what they do follows from the seed, the time of the host less the seconds they stood still in a darkness, and the way of whoever they follow. Two machines agree to about a step.

`scripts/client/features/multitude.gd` draws them in one call. What they see somebody do becomes one of seventeen baked movements in `act_of`, the last five of them gestures (`Player.tools.mime`), which are made once and not round and round. Buildings in their way are looked up round one shrine a frame after something was built. A game of the seventh day clears its ground (`NativeCrowd.clear`), a race its way.

**In the flood** they follow nobody and do not sing, and no deed counts (`Sim.ending()`). The feature `flood` reckons on each client how high the water stands (`Factory.water`) and the crowd hears it (`NativeCrowd.flood`): when it is a metre below a shrine its people leave, those within 160 m of the ark with the first drop. First they go to the ark, and once their feet are wet there to the highest ground within 60 m of their shrine. Whoever stands in the water fades. When all that is follows from when the rain began and not from when a machine hears of the water, so whoever joins sees them on their way. Nobody eats then. The ten of a living shrine are a row of `cargo`, and so are those at the cottage. Over there they are `home`, live at the cottage and look up to nobody.
