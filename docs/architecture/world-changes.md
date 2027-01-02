# Changing how the world runs

A part that makes something faster, dearer or impossible for everybody does not touch the rule. It answers `mod(key)` with a factor, 1.0 being as always, and calls `Sim.mods_changed()` whenever an answer changes. `Sim.mod(key)` multiplies what all parts say and remembers it for the tick, so it may be asked for every machine. Clients get those that are not 1 in the slow state `mods` and ask `World.mod(key)`.

`Data.MODS` is the whole list. A feature that needs another key adds it there, with its place in the rules and a row here, in one commit.

| Key | Multiplies | Where |
|---|---|---|
| `machines` | Speed of everything that crafts, mines and pumps | `Sim.faith_boost` |
| `streams` | 0: belts, machines and power stand still. Only 0 or 1 | `Factory.tick` |
| `digging` | Harvesters, giants and spires | `harvest.tick`, `crawlers.tick`, `Factory.tick`. `machines` does not touch a spire: it digs |
| `harvesters` | Harvesters and giants without spires. 0: they fill no more | `harvest.tick`, `crawlers.tick` |
| `strike` | How hard eyes, bows and watchmen strike | `defence.second`, `raiders.guard_tick` |
| `sight` | How far eyes see | `defence.second` |
| `market` | Goods sold before the price falls | `Sim.market.depth`, `Guess` |
| `pace` | Walking and running | Client: `PlayerWalk.physics` |
| `run` | 0: nobody runs | Client: `PlayerWalk.physics`, `Player.tick` |
| `stores` | What stores hold | `Sim.hub_cap` |
| `regrow` | Manna that falls again | `progress.second` |
| `research` | Talents a technology costs. Items, psalms and charters stay | `Sim.economy.tech_cost`, `World.tech_cost` |
| `serpent_ears` | How fast noise calls serpents, old ones too | `_second`, `crawlers.tick` |
| `serpents` | 0: noise calls none and no rogue comes. The ram's horn and a digging giant still do | `_second` |
| `raids` | Wrath that decisions stir up, and the time until another raid or party may come. 0: neither comes | The part `wrath`, `_raid_second` |
| `contracts` | Clocks of contracts | `deals.second` |
| `heal` | How fast health comes back by itself. Living land heals as always | `bodies.tick` |
| `wane` | How fast curses pass. 0: they neither pass nor act | The part `fruit` |
| `sun` | Light for sunflowers | `Sim.sunlight` |
| `halo` | 0: no player's halo works. Raiders keep theirs | `bodies.tick`, request `shield`, `PlayerDeeds.command` |
| `flight` | 0: nobody flies. Whoever is aloft has `Data.FOLD` seconds to come down | Request `enter`, `Sim.vehicles.wings`, `PlayerAim.update` |
| `build_cost` | Materials to build, chariots and carts among them, rounded up, never below the usual price because taking down gives that back. Mending stays | `Sim.economy.cost_of`, `construction.build_room`, `World.build_cost`, the part `chariots` |
| `land_heal` | How fast withered land heals | The part `land` |
| `dry_gift` | What withered land gives machines. 0: it makes none faster | The part `land` |
| `day` | How long the light half of the day is. Nights stay | `Data.day_step`, for `Sim.tick` and `World._process` |
| `storm` | Clock to the next whirlwind | `_second` |
| `price` | What the market pays, and what giants sell abroad. Contracts keep their price | `Sim.market.value`, `World.value`, `crawlers.bulk` |
| `scales` | The same for serpent scales alone | `Sim.market.value`, `World.value` |
| `draw` | Power that everything asks for | `NativeFactory.draw_by` |

**The day of rest.** `Sim.resting()` and `World.resting()` say whether it is on. A new thing that works, threatens or runs out by itself has to stand still meanwhile: give it one of the keys the part `sabbath` sets to 0 (`Sabbath.STILL`), or ask `resting()` where none fits. A Callable in `s.parts.sabbath.on_end` is called when the rest is over, however it ended.

**The commandments.** The part `law` keeps up to ten rules that the crew carves. A rule is `[when, good, amount, act, aim]`, and `Law.sound` says whether something is one, `Law.says` puts it into words, `Law.aims` whether it is about a machine: host and clients ask the same. Once a second it stops what has to stand with `Factory.hinder(id, "law", 0.0)`. For power it asks only `fac.gen` and `fac.draw`, so whatever divides the power that is there gets along with it. A new kind of machine that may be told to rest goes into `Data.LAW.rest`.

**Lent for a game.** Serpents and harvesters whose `sub` is in `Data.LENT` belong to a game of the seventh day. They go over the wire like any other, but nobody owns them. Whatever counts, saves, hears, tows, bites or sells animals and vehicles leaves them out, on the client too.

What differs from place to place or from recipe to recipe is not a mod. The feature changes that in its own part.

**Ground nobody may build on**: append `[middle, metres]` to `Factory.keep_out`, on the host in the part and on clients in the feature. It is a square, tested against the middle of each tile, and the factory does not save it. Deliveries and giants keep off it, too. Two more values, a reason and `true`, make it a circle that somebody holds: `Factory.holder(place)` gives that reason, and lines, ruins and the deck of the Behemoth ask it, for they are silent about everything else. Whatever puts something down goes through `can_place` or `can_shell`, and so refuses it.

**A tree of a feature**: `w.garden.root(where, thickness, side)` makes its trunk solid and keeps grass and trees off a square of `side` tiles, `unroot` takes that back. The feature draws it, and adds `[model, transform]` to `w.statics` for the rays.

**A way through the water**: `Sim.tide(at)` says on the host how high the water stands at a place, `Player.swim.water(at)` on clients. Both know the dry road of the part `wonders`, so ask them and never `Terrain.level` or `Factory.water` when somebody might stand there. What is drawn follows `World.road`, which is as wide as the walls of water stand apart at that moment: `Depths.covers` asks it, `NativeGarden.part` tells the living water, and the river's plane and its underside get a hole there (`WonderView._cut`). Whoever calls a wonder sees it at once, the host answers `wonder` to all or `wonder_no` to them.

**Before a storm.** `Sim.storm_in()` is told as `omen` for the last `Data.STORM_WARN` seconds. `World.omen` goes from 0 to 1 with it: the sky, the way cloth blows (`Figures.turned`), the singing of pilgrims and `World.birdsong()` follow it.
