# Architecture

One process can be server, client or both. The rules never know which.

```
 input -> Player ----- send_state (30 Hz, unreliable) ----.
          HUD    ----- request(action, args) -----------.  |
                                                         v  v
                                                    Net (transport)
                                                         |
                                     Sim.tick() at 10 Hz (server only)
                                     Terrain  Spice  Factory   <- thin GDScript over Rust
                                                         |
          people 30 Hz, others 10 Hz, belts 5 Hz, state 2 Hz, events as they happen
                                                         v
 World._on(message) -> BuildView  EntView  TerrainView  Fx  Sfx  HUD
```

**Single player is a host with no open port.** The host's own client receives the same messages by direct call that others get over the wire, so there is one code path to test.

## Simulation (`scripts/sim`)

`Sim` holds players (`P`), moving things (`Ent`: harvester, thopter, worm, enemy, guard; see "Names in code" in `CLAUDE.md`) and campaign state. Everything a player can do goes through `request(peer, act, args)`. Everything clients learn goes through `emit(message, data, peer)`; in tests `emit` is a function that collects messages.

`Terrain`, `SpiceField` and `Factory` wrap native classes. `Factory.B` looks like a plain object, but `item`, `inv`, `out`, `active` and `prog` read from Rust. Set `recipe` and `filter` through `set_recipe` and the property, so the native side sees it.

`Factory.hinder(id, cause, factor)` slows a single building or stream tile, 1.0 lets it go again. Several causes may hold the same one, the slowest counts. Use it for anything that slows one thing and not all of a kind: thorns do. A chariot stop loads and unloads at that pace too, tracks and lamps have none. What it held is forgotten with the building. Clients have to hear of it in a message of yours and call `w.builds.hinder` with the same cause and factor: between two reports the view of the goods goes on by the host's rule, and with another pace goods vanish and pop up on a full stream. Send word of a full stop (factor 0) no later than the stop itself.

`NativeLand` knows how much life is left in every 8 m of the land. The host's (`sim.parts.land.nat`) is the one that counts: a twentieth of it moves on with every tick, machines are told what they stand on (`feel`), and only what changed is sent. A client has a copy (`w.feature("land").nat`), and the garden you see goes after that copy (`Garden.follow`) a little at a time. It never works out for itself what withers. To ask about a place: `sim.parts.land.at(p)`, in a test hold it with `fix(0.0)` and let it go with `fix(-1.0)`.

Walls, floors and roofs live beside the tiles, in `Factory.shell`: one entry per tile and slot (floor, roof, west edge, north edge), so a machine and the room round it share a tile. `Factory.indoors` flood-fills from a tile, `Factory.kit` lists the pieces of a ready-made room. `Sim.ruins` remembers what was broken until someone mends it. Worlds from before 0.3 keep their hub, which counts as home.

## Client (`scripts/client`)

`World` is created when `welcome` arrives. It rebuilds terrain from the seed (nothing is downloaded), loads the building list into its own un-ticked `Factory`, and then only applies changes. Clients can therefore answer "can I build here?" instantly, and the server still decides.

| View | Job |
|---|---|
| `TerrainView` | Chunked terrain with distance levels, manna tint map, the window of footprints and tracks |
| `Garden` | Grass, flowers, trees, rivers, loose leaves. `shake` for anything that hits the ground |
| `BuildView` | One MultiMesh per model part and 32-tile cell, belt items drawn from Rust |
| `EntView` | Interpolates snapshots, animates vehicles, serpents (`native/src/worm.rs`), people |
| `Figures` | Posed people. Rust writes joints to a texture, a shader bends one welded mesh. Capes are cloth in `native/src/cloth.rs` |
| `Fx`, `Sfx` | Pooled dust, sparks, beams, sound |
| `SkyView` | Sun, moons, haze, day cycle. The only place that decides light colours |
| `Player` | Camera, movement and collision against the height map, the walls of rooms and the shapes of buildings. There is no physics engine. Vehicles are solved in `native/src/ride.rs`. To move one from outside, also call `ents.ride.take(pos, yaw, speed)`, or it drives back |
| `Solid` | What of a building is in the way, see "Buildings are solid where their models are" |
| `SkyEye` | The free camera, one for looking from above, carving and laying tablets. The body stays, the pointer is free. Whatever asks what is pointed at takes `Player.sky.ray()`, never the middle of the camera. A feature that wants the view from above calls `sky.show(true)`, see `Tablets._rise` |
| `AreaFrame` | The frame around tiles that is drawn from above, for tablets and for taking down an area. `follow` says when it lies around something else |
| `Cockpit` | The seat of every vehicle: interiors (`cab_*` models), needles, levers, gloves and the camera inside. All stand ready from the loading cover on. The hull leaves out a box (`surf_cut.gdshader`) for the cab |

### Buildings are solid where their models are

`Solid.tris` takes the triangles of a model, `NativeSolid` (`native/src/solid.rs`) turns them into columns of 12.5 cm, once per game and behind the loading cover. Whoever changes a model changes its shape with it, there is nothing to set by hand. What no body can get to is filled, and a shape ends at the tiles of its building.

- **What counts.** The part `body`, and those in `Data.BODY` that move only within their own shape. Leaves, flowers, cloth and flames are listed in `Data.SOFT`, by material, or by model and material where the same material is solid elsewhere. `thin` is for stalk and leaves in one surface: only pieces as thin as a leaf are left out.
- **Who asks.** `World.solid` holds what stands on the ground and hears of it by `BuildView.changed`, `Deck.solid` what stands on the Behemoth. The feature `village` puts it there. The host has neither: its rules (sight, where somebody lies) ask `Data.TOP`, one height for a whole building.
- **`Player.surface(p)`** gives `[height, building of the tile]`, and a third entry where no body can stand. `Player.slid` moves any body, `Solid.go` your own.
- **Nobody gets stuck.** Whoever is in something solid, or in a pocket without a way out, walks through everything until they stand on a tile without a building. Walls of rooms still hold, unless there is no way between them.
- Streams, tracks and the pieces of rooms have no shape. Streams are waded in, the others go by `Factory.wall` and `Factory.deck`.

### The walls of a keep

A keep is no building: `NativeKeep` (`native/src/keep.rs`) takes its walls from the letters of its map and everything else as blocks that can be switched and moved. `KeepWalls` (`scripts/client/keep_walls.gd`) puts it into the world and is what both sides ask; it leans on nothing of the client. `Terrain.level_keep(id)` makes the ground flat and raises the walls, `KeepWalls.fall` and `raise` take them down and up. Its static functions are the hooks: each does nothing where no keep stands. Raiders there see and walk by it, see `native/src/foes.rs`.

## Parts and features

A feature that is more than a number or a building brings its own rules, in a `Part` (`scripts/sim/part.gd`) and not in `sim.gd`. `Sim.PARTS` maps its name to its script, `scripts/sim/parts/NAME.gd`, and `Sim._init` makes one of each. A test adds its own with `Sim.add_part`.

A world and its parts hold each other. When it is over, `Net.stop` lets go of it with `Sim.forget`, or it would stay in memory. Whatever else a part makes must not hold the world by itself: go through the part, or keep a `weakref`, as `CaptainWay` does. After each test `tests/tidy.gd` looks whether every world has gone.

| Method | Called |
|---|---|
| `request(p, act, a)` | For an action `Sim.request` does not know. The first part that answers true keeps it. Check the arguments and whether `p` has fallen yourself |
| `tick(dt)` | 10 times a second, after everything else moved |
| `second()` | At the end of `Sim._second` |
| `joined(p)`, `left(p)` | After somebody came, before anything of theirs is given back |
| `renamed(from, to, shared)` | Before `joined`, when somebody comes back from the same machine and asks for another name: what is stored by name goes along, `Part.pass_on` moves it. `shared`: another goes by `from`, so nothing is taken from under it. Every part that stores anything by a player's name has it |
| `safe(p)` | Before every blow. True: they are out of everybody's reach and nothing hurts them |
| `noises()` | With everything else serpents hear. Rows `[place, loudness, id of an entity or 0]`. A fourth value, the peer who is a lure, keeps the row from the serpents of the works: they neither hear it nor does it raise the threat. A part that lures calls its own with `spawn_worm(..., home)`. Those hear nothing but lures (`Sim.noises(true)`) for their whole life, rush past and circle, and never come up under anybody |
| `spare(p, n, e)` | Before a serpent's blow of `n` reaches somebody, all parts in turn. What it returns is what is left of it. `e.home` is not 0 when a lure called that serpent |
| `heard(what, who, data)` | When something worth telling happened. The chronicle, the scapegoat and the multitude listen here |
| `state()` | For `slow_state().parts`, twice a second. Empty is left out |
| `swift(p)` | 5 times a second for one player, over a channel that may lose it (`Net.swift`). For what moves. At most 1200 bytes, empty is not sent |
| `pack_room(p)` | Whenever something goes into a pack: how many items more they can carry (`Sim.pack_max`) |
| `hello(p)` | For `welcome(peer).parts`, what somebody who joins must know in full |
| `mod(key)` | When a rule needs to know how much of something there is, see "Changing how the world runs" |
| `cargo()` | What could go into another garden with the ark, see "The flood". Rows `{kind, id, name, icon, data}` |
| `unload(row)` | Such a row, in the new world, before anybody is in it |
| `follow(old)` | In the new world, for every part: what goes over without a place aboard. `old` is the same part of the world they leave |
| `keep()`, `take(d)` | What is saved, and back. Empty is left out. `take` comes last when a world is opened, so the rest of it already stands |
| `luggage(p)`, `unpack(p, d)` | What somebody has in this part that goes along when another machine takes over, see `Passing`. `unpack` gets it from a strange machine, so check it |

**Gifts of a calling** (part `callings`) are asked where the number is used: `s.parts.callings.gift(p, what)` in a rule, `w.feature("callings").gift(what)` or `w.gift(what)` on the client. It gives the gift's number to who has it and what everybody else has to all others, so a rule needs no `if`. A new gift is a row `[its number, the usual one, its words]` in `Data.GIFTS`, its name at its step in one of `Data.CALLINGS`, the call where the number counts, on both sides if the player's machine shows or judges it, and a test in `tests/callings_test.gd`.

**Fertile land** is a grid beside the manna's, made by `native/src/fertile.rs` from the seed and `Data.FERTILE` alone, so host and clients build the same one and it is neither saved nor sent. Only which fields are held travels, as the part's `state()`. `SpiceField.fat_at` is what digging yields, `rich_soil` what the ground is by nature.

What a feature shows and asks is a `Feature` (`scripts/client/feature.gd`), a `Node3D`. `World.FEATURES` maps the same name to `scripts/client/features/NAME.gd`. Earlier rows are asked first. A test adds its own with `World.add_feature`, `World.feature(id)` finds one.

| Method | Called |
|---|---|
| `_ready()` | When the world is set up. `w` and `id` are there, other features may not be. Make every node here |
| `hello(d)`, `state(d)` | What its part said in `welcome`, once, and in each slow state. `{}` when the part says nothing |
| `ghost_word(type, at)` | While a building of that type is about to be placed, its middle at `at`: a word behind its name in the line at the bottom |
| `on(m, d)` | For a message `World._on` does not know. The first that answers true keeps it |
| `aim(o, dir)` | Every frame on foot, before vehicles and buildings, not while building or dismantling. `{use, text, ...}` or `{}`. World adds `by = id`. No `use` or `""` shows the text without a key. With `late` in it, a vehicle or a serpent within reach goes first, with `aside` as well also a machine under the crosshair, and what any other feature offers there. Whatever hangs on where you stand and not on where you look says both |
| `use(target)` | The use key on such a target. False: `Player._use` goes on as with any other. True: `released("use")` follows, so something can take holding it. Count the seconds in `step` and stop when the target is gone, see `features/fruit.gd` |
| `command(a)`, `released(a)` | For its key or button, by its name in `Pad.EXTRA`, see "A key for a feature". `released` follows when it is let go or a window opens. `dropped(a)` comes instead when the controller is gone or the hand goes to the mouse. It calls `released` unless you say otherwise. `command("jump")` also comes while the body is not your own: on a friend's shoulder or `Player.bound` |
| `busy()` | True: the hands are this feature's. It gets `press()`, `release()` for the action `hit` (the left mouse button as the game comes) or the trigger and `guard(down)` for `guard` (the right one). What `press` or `guard` answer false to goes to sword, tools and building. Whoever took the button hears of the letting go, busy or not |
| `Player.armful` | No method: the pose of both hands while they are full, else 0. `Player.hands()` is false then: no sword, tools, building or horn, what was held is put away and `busy()` should be true as well, so that one press empties them. Moving, the controller's run and windows go on, `Player.able()` asks for those |
| `pad_mode()`, `hint()` | While busy: the row of `Pad.MAP` the controller goes by, and the line at the bottom of the screen. `""` for the usual ones |
| `refusal()`, `refusal_card()` | While busy, every frame: why what you hold cannot go where you aim, for the plate under the crosshair (`HUD._no`, which does the same with `Player.why` while you build), and a card of yours that the plate keeps off |
| `foot(fig, at)` | A foot of a figure came down there, within 70 m of the camera |
| `bench(type, card list)` | The window of the carpenter's shop (`"workshop"`) is built: cards of the feature under the usual ones |
| `blow(at, way, most)` | A blade, a pick or a jawbone of yours came down, whether or not it met anybody. `w.blow` tells every feature |
| `of_machine(b)`, `word(b)` | What stands in the head of the window of a machine, or null, and what stands behind the name of a building without one |
| `on_map(m, to_map, k)`, `map_side(v)` | Something under the fields and buildings of the map, and rows under its legend. The map can be closer and turned (`Chart`, `scripts/client/chart.gd`): what lies on the ground is drawn in metres between `Chart.ground` and `Chart.done`, a picture of all of it with `Chart.sheet`. Names and signs go to `to_map` and stay upright |
| `spots()`, `touched(at)` | On the large map: what can be pressed, rows `[where, what one reads under the pointer, Callable]` with the pixels from there to the mark as a fourth entry where they differ, and a press on the ground where there is none of them. Whoever marks something in `map` that leads somewhere gives it a row here |
| `swift(bytes)` | For what its part packs with `Part.swift`, five times a second. Nothing comes while there is nothing near, so forget by your own clock |
| `marks()` | Places to be found from afar, every frame: `[where, one or two words, colour]` |
| `goal()` | Where you have to go right now: `[place, a word]`. Takes the place of the guide's mark, on the radar and at the edge of the picture as well |
| `treads(c)` | Who bends the grass besides people and vehicles, the nearest first, `Vector4(x, y, z, metres)`. The shaders know twelve at a time, four of them are always left for this |
| `pace()` | How much faster you run, 1.0 for as usual. All features are multiplied |
| `line()` | What everybody has to know while it lasts, where a raid is announced. The first one that is not `""` shows, and a raid goes first |
| `tip()` | On foot with free hands: one more key for the end of that usual row, where it makes sense, or `""` |
| `map(c, at)` | While the radar or the large map is drawn: marks of its own on the control `c`. `at` turns a place into a point on it, or into `INF` outside of it |
| `step(dt)` | Every frame, after `figs.update`: what is pinned to a head or hand does not lag |
| `warm(stand)` | Behind the loading cover. Not without a screen nor for staged pictures, so only show here what `_ready` made |
| `rehearse(on)` | Before and after the window is drawn once behind that cover: pretend to have something to show, so that every control is made then |
| `page()`, `draw_page(c)`, `page_size()` | `[id, title]` puts a button into the journal, which the pause menu opens. `hud.open(id)` opens the window whatever `page` says. `draw_page` starts with `w.hud._head(c, title)` and is also called once while loading |

**A body that is not its owner's.** A feature may take the body for a while: `Player.pace` slows the walk, `bound` forbids running, fighting, building and rolling, `manner` is the pose instead of the chosen one, `guide(dt)` moves it instead of walking, `focus` is what the camera follows meanwhile. `unbind()` ends all of it, and falling, a wheel, a seat or a new hold do that by themselves. `fling(v, from)` sends you head over heels and `came_down` says when the ground has you. What others look like is `EntView.over`, `[]` hides, and `claim` shows a lift before the host has heard of it.

**No world runs behind the menu.** It is a painting (`shaders/title.gdshader`) with 3D switched off, so it is there at once. Meanwhile `Ahead` reads the files of the game, one at a time. *Your likeness* stands on a `Booth`: figures, sky and light, nothing else. From the menu a world comes up in steps (`World.up`) so that the window never stops answering: `Net.hold` keeps messages in order until it stands, and our own simulation waits. Put `if soft: await _next` between long parts of `setup`. Bots, films and `--host` build it in one go.

In a world for artwork (`World.title`, `tools/trailer/still.gd`) features are there and may show things, but are never asked for a target, a key or a window and get no input. Hang controls on `w.hud`, which is hidden there.

**Happenings.** `Sim.happen(what, who, data)` tells every part. `who` is a player's name, or `""`. Parts record and count what they hear. No rule may hang on it, but five: a disaster makes the scapegoat ask the crew, what somebody did decides whom the pilgrims follow, so also whose goods they carry (`points` in `Data.MULTITUDE`), `swung` counts as a blow at the locusts, the part `village` hears that the Behemoth is lost and that somebody woke in a bed on its back, and the part `callings` learns from what somebody did (`Data.CALLINGS.*.hears`, `Data.CALLING.teach`). What the part `away` tells those who were gone is made of happenings and of nothing else: what they should hear of needs its line there.

| What | `data` | When |
|---|---|---|
| `joined` | | Somebody came |
| `grown` | | The world became one for a group. `who`: the second person who has played here for an hour |
| `crown` | which way of `Data.CROWNS` | The crew won a way of the game of houses |
| `built`, `removed` | type, and for tablets how many | By a player. A whole room is one `built`, of type `room` |
| `raised` | how many | Somebody raised or lowered buildings with the trowel |
| `lost` | type | A building was destroyed, nobody is named |
| `rank` | level | A new rank |
| `research` | technology | |
| `sold` | talents | A player sold at the market. What the Tower of Babel sells by itself is not told |
| `raid`, `raid_won`, `raid_lost` | house, nothing, nothing | Raiders who flee at dawn have lost, though nobody is paid for it |
| `toll` | house | `who` paid a raid to go away |
| `pact` | house | `who` struck a bargain with that house, see the part `parley` |
| `demand` | house | `who` answered a greeting, a demand, a tribute or a call for help of that house, see the part `demands` |
| `council` | rule | The council of the houses passed that rule. Nobody is named, see the part `council` |
| `war` | house | `who` declared war on that house, see the part `war` |
| `war_on` | house | That house declared war on the crew, for a tribute refused |
| `field_taken`, `field_held` | house | The house that won a field from another, or kept it, see the part `feuds` |
| `treachery` | house | That house was struck without a war. Nobody is named |
| `works` | house | `who` broke the manna works of a house, `""` if nobody can say |
| `party`, `party_won` | house | A house sent a party to where the crew is, the crew felled it |
| `ship_sent` | [name of the garden] | `who` loaded a ship for a friend |
| `ship_traded` | [name of the garden] | A trade with that garden is done. Nobody is named: it may have been agreed while nobody was here |
| `robbed` | house | A party took a load of manna |
| `squatters`, `stronghold` | nothing, house | `who` drove a camp out of the plateau, a house off its rock |
| `retaken` | house | The house is back on it, for nothing was built there |
| `fell`, `rose` | | A player died, and stands again |
| `vision` | the kind, as in `Data.VISIONS.time` | `who`: whoever knelt first |
| `wall` | the house | `who`: the last to strike the wall that stood on clay |
| `worm_slain` | | `who`: the last player who struck it, `""` if none did |
| `worm_ridden` | | Somebody climbed on |
| `giant_lost` | sub | Behemoth or Leviathan |
| `parry` | | |
| `felled` | kind of raider | `who` struck them down, `""` if it was nobody's blow |
| `fed` | | `who` fed the pilgrims of a shrine |
| `run_over` | [name of who was thrown] | `who`: the driver of the chariot, or the chariot's name when nobody had the reins |
| `chariot_bought` | [its name] | |
| `chariot_bitten` | [its name] | `who` is `""`. A serpent let its fire burn low |
| `eaten` | `""` | A serpent cast down a harvester that is no giant. `who`: its driver or `""` |
| `horn` | | Somebody sounded a ram's horn |
| `ripe` | gift | A forbidden fruit hangs. Only the gift is told |
| `ate` | gift, curse | Somebody ate it |
| `thrown` | name | `who` threw that friend |
| `smote` | name | `who` sent that friend flying with the jawbone, or turned it upon who struck. One for each friend, though one swing is one line on screen |
| `borne` | name | `who` seized that friend with the great eagle. Once for each pair within `Data.CARRY.rest` |
| `swung` | yaw | A jawbone was swung, whether it met anybody or not |
| `belled` | name | Bells came off that friend, and `who` had pinned them. Never told before, nor when they were one's own |
| `named` | kind, name | `who` was the first to name that kind of beast. Not told when the host puts a name right: then `Beasts` tells the chronicle, which rewrites its lines (`Chronicles.beast_renamed`) |
| `rested` | | The crew rested to the end |
| `season` | [spring, summer, autumn or winter] | The year turned. `who` is `""` |
| `flood` | | The first drop falls. `who` called for it at the table |
| `game` | race, derby, hide or contest | `who` has won it. One for each winner |
| `swallowed` | | A serpent swallowed them whole |
| `freed` | how | They came out of it again: `wound`, `horn`, `rider`, `slain`, or `land` when it let them go by itself |
| `called` | name | `who` called that friend forth or raised them where they fell. Their `rose` follows |
| `plague` | kind | A plague is over, answered or by itself. `who` did most against it, `""` if nobody did anything |
| `feast` | guests | `who` sat down at a table, as the last of so many |
| `dreamed` | | `who` dreamed of fat and lean years |
| `famine` | [both goods] | `who` is `""`. The lean years begin |
| `shaft` | | A shaft into the caverns is through. `who` struck the last blow |
| `cavein` | | Dug rock without a pillar came down |
| `scroll` | how many jars are open | `who` opened a sealed jar |
| `treasury` | | `who` opened the lost treasury |
| `friend_sold` | name | `who` sold that friend to the Tower of Babel, `""` if they went by themselves |
| `temple` | [how many stages stand] | Another stage of the temple stands. `who` is `""` |
| `commanded` | what it asks, in words | `who` carved a commandment, or gave one new words |

**Pictures without a hitch.** `features/chronicles.gd` turns a great moment into a page: the gauges are not drawn for one frame, a small viewport sees that frame one later, `texture_get_data_async` fetches it, a worker makes the picture. Its class `Press` does this for any viewport. Never call `get_image()` during play, it waits for the graphics card.

**A window of the HUD** is a `Page` (`scripts/client/windows/page.gd`), one file each, named in `HUD.WINDOWS`, and the hud makes one of each when it is ready. `draw` fills it, `size` says afterwards how big it is, `key` when a kept one is out of date, `slot` which of its tabs it is, `back` that it leads back, `keeps` that it stays when closed. What one window alone needs lives in its page (`hud.pages.market.tab`), what several windows or features use stays on the hud. A page that holds a lambda of its own in a variable is never let go. The settings are also the main menu's: it makes that page alone and calls `build`. Any tab without a page is the window of the feature of that name.

**Something over a window.** What lies on top of an open window goes into `hud.over`. Escape and B take it away first, and the controller moves through it meanwhile.

**Asking the crew.** `s.parts.votes.ask(key, question, options, voters, seconds, done, silent)` from any part. `options` 2 to 9, `voters` are peers, `silent` is the option that counts for whoever says nothing. False: the same key is already open or in line. Questions come one at a time, and each outcome stands for `Data.VOTE_SHOWN` seconds, so `true` does not mean that it is on screen yet: `votes.now()` is what is open, `votes.of(key)` yours wherever it stands. `done.call(result, vote)` comes once, with the place in your `options` or -1. `drop(key)` takes the question back, then `done` never comes. An answer that can no longer be given: `votes.of(key).void_option(i)`, somebody who may no longer answer: `.leave(peer)`. The part tells the plates (`vote_left`), and one that is void before its turn is not offered at all. Nothing of it is saved. Whoever wants it asked again after loading keeps that themselves, as `scapegoat.gd` does with `due`. It also knows how not to be a nuisance: nothing during a raid, one question after it, `Data.GOAT.rest` between two elsewhere.

**A new happening**: a row in `Verses.ROWS` with a weight and at least three wordings, or a place in `Verses.QUIET`. `test_verses` asks for it. If it is worth a page, also in `Verses.GREAT`. Something to be said at once and not at dusk: weight 0 and `s.parts.chronicles.tell(key, who, data)`.

**World rules.** `Sim.rules` is saved, and `rule [key, on]` changes it for whoever `Sim.chief()` is: the host, on a dedicated server the player there longest. `Sim.may_prank(by, on)` is the only place that decides whether one player may do something to another unasked. It honours the rule `pranks` and `P.fair`, which each player sets for themselves with `fair [on]`. The client sends it from the option *Pranks* when its world stands and on every change. Until that first word `fair` is false (`Net._welcome`), so nobody is lifted while they load. So false is not always a wish: what would last, like giving up a role, must not follow from it in those seconds. Everybody hears of it in the last column of `players`, and `World.may_prank(on)` is the mirror a prompt has to ask.

**How hard a world is.** `Data.MEASURES` are rules with a word instead of a switch: `usual` is 1, what every number is made for. `Sim.measure(key)` and `Data.measure(rules, key)` give the factor. `raids` scales the budget of a band, `serpents` the noise they heed and their bite, `manna` the reserve and with it every rank, `goods` the materials for buildings, technologies, psalms, chariots and the stages of the temple (`Sim.cost_of`, `tech_items`, `psalm_items`, on a client those of `World`). What is given back goes through `back(cost)`, never more than the usual price, or changing the rule would make goods out of nothing. `Sim.take_rules` takes rules from a save or the menu and leaves out what it does not know.

**News that can be read again.** Whatever `HUD.toast`, `prophecy` or `achievement` shows goes into `Tidings.lines` too. A toast about a place names it: `toast(text, kind, peer, at)`, and the line then leads there.

**Large warnings.** `Sim.warn(code, about, peer, at)` tells of a danger by a code and what it is about, never by a sentence. `scripts/client/warning.gd` has the words: with `big` they stand large under the lintel, without it at the side. A new one gets a row there.

**Captions.** A sound that warns needs a row in `Sfx.CAPTIONS`. `Sfx.play` tells `heard` of it, also with the sound off, and the feature `captions` shows it.

**Before a storm.** `Sim.storm_in()` is told as `omen` for the last `Data.STORM_WARN` seconds. `World.omen` goes from 0 to 1 with it: the sky, the way cloth blows (`Figures.turned`), the singing of pilgrims and `World.birdsong()` follow it.

**A rule shows once a feature uses it.** `Data.RULES` is a row for each rule with a switch, name in `Sim.rules` to the word on the switch. `pranks` is there since friends can be carried. The first feature that reads `rules.plagues` adds `plagues = "Plagues"`, in the same commit. With the row come its switch under *New expedition* and in *World rules* in the pause menu of whoever is chief, and with `pranks` also the option *Pranks* in the settings. Without any row there is no *World rules*. What the word alone does not tell a host goes into `Data.RULE_HELP` as one short line, which stands below it in both places. What is told when it is switched is in `Data.RULE_SAID`. `test_features` fails when a script in `scripts/sim/parts/` uses a rule that has no row.

## Tiers

`scripts/tiers.gd` holds every tier and what follows from it: `Tiers.OF` per type, `Tiers.ROADS` for streams, whose tiers are types of their own, `Tiers.FLEET` for what a lesson gives to all harvesters or spires. Tier I is the row of `Data.BUILDINGS`, number for number.

A tier belongs to one building: `Factory.B.tier`. Its `type` stays, and `b.def` is `Tiers.row(type, tier)`. Whoever asks for a type never has to know of tiers. Whoever wants a number of a standing building asks `b.def`, never `Data.BUILDINGS`, and for its price `Factory.price` or `Factory.worth`. `Factory.refit` changes it in place and `NativeFactory.refit` the numbers in Rust.

The part `trowel` answers `raise [ids, tier]` and tells everybody `raised [[[id, tier], ...], who, which request]`. It saves the tiers itself, so the rows of buildings in a save are as before. Who builds a higher one at once and has been paid calls `set_tier`, or `_said` for many. On the deck of the Behemoth `Village` answers `deck_raise` with `draised` through the same `Trowel.work`, and the tier is the sixth element of a row in `Deck.rows`.

A ruin keeps the tier as a seventh entry. So does a row of a tablet, and only above the first. Packed it sits above the two bits of the turn, so a tablet without tiers is the same bytes as ever, and bits that are no tier stay in the turn, where `Pattern.sound` drops the row. `Pattern.pick` says at which tiers a tablet is laid, for the host and for the preview alike.

**A new tier** of something: one more step in `Tiers.OF`, with its cost and the lesson (a row in `Data.TECHS`). A step names `from` where it is a choice. A new number that grows has to reach `b.def`, and `_nums` in `factory.gd` if Rust needs it. Then `tools/wiki.sh` and `test_every_tier`.

The Psalm of Skill makes what is raised faster: `_nums` tells Rust which machine is above tier I, `NativeFactory.skill_by` how much faster those craft and dig. Streams, spires, eyes and power do not count, and power draw stays.

## The offering

From rank 5 on a rank asks for goods besides manna: `offer` in `Data.PROPHECIES`, `Data.offer(rank, crew)` for a crew. The part `offering` holds what is given for the next rank only. `Sim._progress` raises the rank when the manna is there and `lacks()` is empty. `Sim.rank_up` asks for nothing, so the console and tests put a rank there at once. `offer [item]` is answered at the scriptorium, `""` for everything asked. Everybody hears `offered [given, the rank it is for]`, whoever joins gets `{given}`. It is saved by the part, with the rank it was given for, so `Sim.FORMAT` stays.

## Who sends raiders

No clock does. What the crew decides moves what the house thinks of it whose land it touches, and `Wrath` answers there with a party, or at the base with a raid. A new decision is two calls: `deed(house, key)`, with its number in `Data.BONDS` and its cause in `Wrath.WHY`, and `anger(house, points, ask)`, with `ask` as `{what, id}` or `{what, at}` if it has a place, and its word in `WRATH.say`.

- **The relationship** is `Sim.rep`, -100 to 100, one number per house, and the only one a player is told. `Wrath.move` alone writes it: it keeps rivals apart, holds a truce and says when a level changes. Friends and houses in a truce send nobody, neutral ones only parties, hostile ones raids as well (`friendly`, `at_peace`, `hostile`).

- **Wrath** is `full_of`, one number per house, hidden from players: it only decides when somebody comes. A party comes for every `step` of it, once in `rest` seconds and only if what angered them is still there: somebody digs, tows or walks in the new field. A raid of a hostile house comes at `need(house)`, once in `raid_rest`. `Sim.raid_t` is what is left of that. `Wrath.coming` is the house that only waits for it, at least a minute, so that a hare can tell. A `raid_t` above `WRATH.never` keeps parties away as well: tests and films set it to 1e9.
- **A band** is `Ent.band`, given by `muster(kind, house, at, budget, opts)`. Whatever counts raiders, frees something when they fall or sends them home asks `of_band(id)`, never for all enemies. Never more than `WRATH.awake` are awake. A part that musters a kind of its own, neither `party` nor `raid`, looks after that band itself, `drop(id)` included.
- **What raiders are after** is in their row in `native/src/foes.rs`: somebody close by first, then a post they keep (`post`, `leash`), then a `goal` with the `reach` at which they stop, then buildings. `Ent.way` changes that order and how they walk, see `Raids.WAYS`. `Ent.heart` 0: they neither guard nor step aside.
- **The course of a raid** is in the part `raids`: a style for each house, its leader (`lead` in `Data.ENEMIES`), the toll, shields on wheels (`thing`, never counted) and friends who help. `Sim.raid` may be a secret: clients get `Raids.told()`.
- **A blow** goes through `Sim.struck`, which knows guards and halos, and whoever staggers somebody calls `Sim.reel`: nobody is staggered twice within `Data.FIGHT.firm` seconds, and those of `Sim.steadfast` by a parry alone. The client asks the same two, so it sees at once what the host will say. In a snapshot of an enemy `auto` means that they crouch to step aside, and `flag` that they have no heart left.
- **Chains** are `Ent.chain`, the band that holds a harvester. `_harvester` and `_giant` stand still, `Wrath` puts it back where it was, since its driver's machine may not know yet. The feature of the same name keeps `chained` and tells the driver's own machine with `holds(id)`, from the word "hook" on, half a second before the state says so, until nobody of that house is left near it. `Player._chained` then stands still, `tests/crew/chains.gd` plays it with two. `--shot chains` shows it.
- **What a player is told.** A band on its way is on the maps. One that lies in wait beside a wreck is not: maps, arrows and the music of a fight ask `hides(e)` of the feature first.

## Held ground

The part `strongholds` holds ground against the crew: squatters on four veins of the plateau, a house on the rock beside each of the fields 1 to 3. The numbers are in `Data.HELD`.

- **Where, and what stands there, is never sent.** `Strongholds.places(terrain)`, `camp(terrain, id)` and `posts(terrain, id)` are static and give the same on every machine. `state().at` says who lives there and what is broken, `Strongholds.bar(kind, house, at)` is the row for `keep_out` on both sides.
- **A garrison is numbers until somebody comes near** (`wake`), then a band of kind "hold" (`Wrath.muster`), each with a post and a leash. The part shortens that leash to `STILL` while nobody has been seen, so they stand. One who sees somebody lengthens it for all. It drops the band when everybody has gone and remembers who has fallen. No more than `Data.WRATH.awake` raiders are awake anywhere, so some may wait inside: they count as living.
- **What breaking one does to its house** is behind `parts.wrath.stronghold(house, at)`. `held_from(house)` counts those that are broken now.
- **The houses on fields 1 to 3 live in fortresses.** `scripts/sim/forts.gd` says which models of `assets/models/forts/` stand where. The feature `forts` draws them, one mesh for each material of a fortress near and far, lights their lamps, bakes their triangles into blocks of 16 m of `NativeSolid` (`lay`: they claim only tiles no building has) and brings them down when `broken` turns true. Nothing of this is sent.
- **Nobody holds ground** under *Swords into plowshares*, in the flood, and in a world whose `raid_t` lies beyond `Data.WRATH.never`, as in most tests and films.
- **Keeps** on the rocks 4 to 7 are a part of their own, `keep` (`KeepRules`), with its numbers in `Data.KEEPS` and tests in `tests/keep_test.gd`. A garrison is a list per chamber until somebody comes or is heard, then a band of kind "hold" per chamber, never more awake than `Data.WRATH.awake`. Chambers are worked out from the map (`KeepRules.plan`). `KeepRules.rows(ter, id, flags)` gives the rows for `keep_out` on both sides. Whoever fells a captain calls `parts.keep.fallen(id, folk)`, who struck last first.

`Sim.hurt_enemy` tells the part of everyone who falls. What they leave lies in `spoils` and goes out in `state` as whole numbers, four for each. It has its own dice, so nothing else in a world falls differently.

## Changing how the world runs

A part that makes something faster, dearer or impossible for everybody does not touch the rule. It answers `mod(key)` with a factor, 1.0 being as always, and calls `Sim.mods_changed()` whenever an answer changes. `Sim.mod(key)` multiplies what all parts say and remembers it for the tick, so it may be asked for every machine. Clients get those that are not 1 in the slow state `mods` and ask `World.mod(key)`.

`Data.MODS` is the whole list. A feature that needs another key adds it there, with its place in the rules and a row here, in one commit.

| Key | Multiplies | Where |
|---|---|---|
| `machines` | Speed of everything that crafts, mines and pumps | `Sim.faith_boost` |
| `streams` | 0: belts, machines and power stand still. Only 0 or 1 | `Factory.tick` |
| `digging` | Harvesters, giants and spires | `_harvester`, `_giant`, `Factory.tick`. `machines` does not touch a spire: it digs |
| `harvesters` | Harvesters and giants without spires. 0: they fill no more | `_harvester`, `_giant` |
| `strike` | How hard eyes, bows and watchmen strike | `_towers`, `_guard` |
| `sight` | How far eyes see | `_towers` |
| `market` | Goods sold before the price falls | `Sim.depth`, `Guess` |
| `pace` | Walking and running | Client: `Player._physics` |
| `run` | 0: nobody runs | Client: `Player._physics`, `Player.tick` |
| `stores` | What stores hold | `Sim.hub_cap` |
| `regrow` | Manna that falls again | `_progress` |
| `research` | Talents a technology costs. Items, psalms and charters stay | `Sim.tech_cost`, `World.tech_cost` |
| `serpent_ears` | How fast noise calls serpents, old ones too | `_second`, `_giant` |
| `serpents` | 0: noise calls none and no rogue comes. The ram's horn and a digging giant still do | `_second` |
| `raids` | Wrath that decisions stir up, and the time until another raid or party may come. 0: neither comes | The part `wrath`, `_raid_second` |
| `contracts` | Clocks of contracts | `_contracts_second` |
| `heal` | How fast health comes back by itself. Living land heals as always | `_players` |
| `wane` | How fast curses pass. 0: they neither pass nor act | The part `fruit` |
| `sun` | Light for sunflowers | `Sim.sunlight` |
| `halo` | 0: no player's halo works. Raiders keep theirs | `_players`, request `shield`, `Player.command` |
| `flight` | 0: nobody flies. Whoever is aloft has `Data.FOLD` seconds to come down | Request `enter`, `Sim._wings`, `Player._aim` |
| `build_cost` | Materials to build, chariots and carts among them, rounded up, never below the usual price because taking down gives that back. Mending stays | `Sim.cost_of`, `_build_room`, `World.build_cost`, the part `chariots` |
| `land_heal` | How fast withered land heals | The part `land` |
| `dry_gift` | What withered land gives machines. 0: it makes none faster | The part `land` |
| `day` | How long the light half of the day is. Nights stay | `Data.day_step`, for `Sim.tick` and `World._process` |
| `storm` | Clock to the next whirlwind | `_second` |
| `price` | What the market pays, and what giants sell abroad. Contracts keep their price | `Sim.value`, `World.value`, `_bulk` |
| `scales` | The same for serpent scales alone | `Sim.value`, `World.value` |
| `draw` | Power that everything asks for | `NativeFactory.draw_by` |

**The day of rest.** `Sim.resting()` and `World.resting()` say whether it is on. A new thing that works, threatens or runs out by itself has to stand still meanwhile: give it one of the keys the part `sabbath` sets to 0 (`Sabbath.STILL`), or ask `resting()` where none fits. A Callable in `s.parts.sabbath.on_end` is called when the rest is over, however it ended.

**The commandments.** The part `law` keeps up to ten rules that the crew carves. A rule is `[when, good, amount, act, aim]`, and `Law.sound` says whether something is one, `Law.says` puts it into words, `Law.aims` whether it is about a machine: host and clients ask the same. Once a second it stops what has to stand with `Factory.hinder(id, "law", 0.0)`. For power it asks only `fac.gen` and `fac.draw`, so whatever divides the power that is there gets along with it. A new kind of machine that may be told to rest goes into `Data.LAW.rest`.

**Lent for a game.** Serpents and harvesters whose `sub` is in `Data.LENT` belong to a game of the seventh day. They go over the wire like any other, but nobody owns them. Whatever counts, saves, hears, tows, bites or sells animals and vehicles leaves them out, on the client too.

What differs from place to place or from recipe to recipe is not a mod. The feature changes that in its own part.

**Ground nobody may build on**: append `[middle, metres]` to `Factory.keep_out`, on the host in the part and on clients in the feature. It is a square, tested against the middle of each tile, and the factory does not save it. Deliveries and giants keep off it, too. Two more values, a reason and `true`, make it a circle that somebody holds: `Factory.holder(place)` gives that reason, and lines, ruins and the deck of the Behemoth ask it, for they are silent about everything else. Whatever puts something down goes through `can_place` or `can_shell`, and so refuses it.

**A tree of a feature**: `w.garden.root(where, thickness, side)` makes its trunk solid and keeps grass and trees off a square of `side` tiles, `unroot` takes that back. The feature draws it, and adds `[model, transform]` to `w.statics` for the rays.

**A way through the water**: `Sim.tide(at)` says on the host how high the water stands at a place, `Player.water(at)` on clients. Both know the dry road of the part `wonders`, so ask them and never `Terrain.level` or `Factory.water` when somebody might stand there. What is drawn follows `World.road`, which is as wide as the walls of water stand apart at that moment: `Depths.covers` asks it, `NativeGarden.part` tells the living water, and the river's plane and its underside get a hole there (`WonderView._cut`). Whoever calls a wonder sees it at once, the host answers `wonder` to all or `wonder_no` to them.

**Beside the gauges**: add to `hud.vitals`, the row on the sill, and set `hud.keep_vitals` while it is to be seen, for new players have no gauges yet.

## The flood

The part `flood` ends a finished world and makes the next one. At the table by the tree the whole crew has to say yes. `phase` then goes from RAIN over DARK and LIGHT to LAND.

- **Who has to agree.** Everybody who is there. A "not yet" stays when its voter goes (`Vote.firm`), also when they come back as another peer. On a dedicated server (`Sim.dedicated`) everybody for whom `Sim.counts` says so has to be among the voters too, when the question is put and when it is answered (`Flood._without`). That is `Data.FLOOD.played` seconds in this world and seen within `Data.FLOOD.away`, see "Coming back" in `docs/NETWORKING.md`. When all of them have been away for longer nobody waits for them, but one of the voters has to have had those seconds (`Sim.settled`), however long ago: else a stranger who comes by could drown it alone. Only a world in which nobody has them yet is free to whoever is there. Whoever asks reads the names that are missing, and when somebody went during the vote everybody does. A client hears no more than those.
- **First the old garden is kept.** `Sim.archive`, given by `Net.host`, calls `Saves.aside`: it writes the world under a name of its own, waits until it is on the disk, opens it once and compares. Any answer but `""` and no drop falls. `Sim.kept_as` is the name it found, which can have a number behind it, and that is what everybody reads. Nothing else in the flood may touch a save.
- **Nothing begins in it.** `Sim.ending()` is true from the first drop on, `Sim.calm()` then and on the day of rest. Whatever comes upon the crew by itself or by a vote asks `calm()`, once, where it begins.
- **Water** is `Factory.water`, and `Data.flood_level` says how high it is after how many seconds. What stands more than `DROWN` under it is held at 0 with `Factory.hinder`. Under water nothing can be built.
- **The ark** is an entity, and `hold` keeps people in it. It lies on the nearest free rock. If there is none, what stands in the way is taken down and paid back whole, but never what is in `Flood.STAYS`: the hub and the temple.
- **Whatever drives** stands still in more than `FLOOD.stall`, giants too (`Sim.stalled`). `Sim.swamped` lets go of whoever sits under water, or walks on a deck so deep in it that they swim, and `hold` takes nobody back there. The village stays behind: only what the ark has a place for goes along. The keel is never laid under the Behemoth.
- **Cargo.** A part offers rows in `cargo`. Buildings that do nothing by themselves are in `Data.NOT_ALONE` and are not offered. `test_aboard_alone` fails for any other that cannot be used without its technology. `id` tells those of one part apart, `data` never goes to a client. Goods are paid for when they go aboard and paid back when they are taken out. When the door shuts, each row is read once more. `Flood.heir()` makes the new `Sim`, calls `follow` on every part and `unload` for each row. A row whose part no longer exists stays behind.
- **Landing.** `Sim.hush` for 3 s, then `Sim.heir` is there and `Net.pass_on` takes everybody over, see "Passing over into another world" in `docs/NETWORKING.md`. Alone in a `Sim`, as in tests, nothing comes of it: whoever drives it looks at `heir`.
- **The guide** leaves out the second charter where a covenant takes away fields, until `Data.charter_rank`. Then it goes back to it, and on from `Sim.put_off`.
- **Covenants** are `Data.COVENANTS`, one for each garden, in `Sim.covenant` and `World.covenant`. Factors go through `Sim.mod`. Prices start from `Data.cost_in` and `Data.tile_cost`, never from `BUILDINGS[type].cost`, or taking something down gives back more than it cost. `SpiceField.bears(i)` says whether a field has manna at all.
- **Gifts.** `Sim.gifts` counts buildings that cost nothing, `Factory.given(b)` knows one that stands. The mark is in its recipe or its item, on a storage port in front of the number it leaves (`gift200`), so read that with `Factory.keeps(b)`. Whoever lacks the technology can build those all the same, and `Sim.brought` lets them make everything they always made (`Sim.can_make`, `World.can_make`).

**What the client does** is in `scripts/client/features/flood.gd`: `Ark` (the hull, its swell, where it can be climbed), `ArkPage` (its window), `Hold` (behind the shut door, 400 m under the ground) and `Rain`.

- The water rises by the client's own clock from the same `Data.flood_level`, a `state` only puts that right. `Factory.water` is `-INF` without a flood, and everything that has to do with water asks for that first.
- What you hand over, load or shut is shown at once and laid over what the host says for 2 s (`_mine`).
- Everything in the hold follows from `phase` and `t` alone (`Hold.show_at`), so whoever joins there sees the same dove in the same place. From the moment the door falls to, `hud.still` leaves only chat, notices, the vote and the pause menu on screen, and `Player.shut` takes every key that would do something or get up. The host refuses `leave_seat` as well (`Flood.keeps`). Whoever joins now is seated by `held` a second later.
- At the end the light fills the picture before the crossing takes its last one, so its cover begins in the same white.

## Ice

Still water freezes. `native/src/ice.rs` says which: the water lies in many separate bodies (heights under `Terrain.level` that touch, corners too), and a body whose mean run is below `STILL` freezes whole, so there is no edge in the middle of a lake. It is reckoned with the land, on the same thread, from the seed alone, before any keep levels its ground: host, guests and a loaded save agree without a message.

`Terrain.freeze(on)` only flips a switch. While it is on, `height`, `normal`, `face`, `wall` and `raycast` answer with max(land, level) on still water, so everything that walks does so on ice by the rule it has. `bed_height` (`bed` in Rust) is the land itself. **Ask `bed_height` for anything that is built or made from the land**, or that must come out the same in winter: heights of buildings, where a camp or a spring is looked for, meshes, plants. `wet` is "water there, under ice or not", `open` is water one can get into. Nobody builds where `frozen` is true.

The picture is separate: the water's sheet is the surface of the ice, `Garden.ice(k)` paints it from the banks inwards, with the still mask in the alpha of `flow_t`. `NativeWater` works its cells out anew after a freeze or thaw and finds them dry. Somebody under the ice as it forms is lifted onto it by their own machine (`Player._surface_up`); after a thaw they simply fall in. Whoever freezes takes care that there is no ice in the flood.

## Swift feet

How a body on foot moves, in three layers. Design and reasons: `docs/superpowers/specs/2026-12-30-20-movement-design.md`. Every number: `Data.GAIT`.

- **`native/src/gait.rs` (`NativeGait`)** makes the velocity and knows no world. It is told the wish, the way out of what the feet or a wall beside them touch, and which keys count (`LOW`, `HEAVY`, `FLOWN`, `HOP`: the jump key is held, so every landing leaps at once, after a dash), and says the new velocity, the way gone (`way()`) and the move: `AIR`, `GROUND`, `SLIDE`, `SURF`, `WALL`. It works in steps of 1/480 s with the wish turning in between, so 30 and 240 pictures a second win the same. It also keeps the `breaths`, which dashes, jumps in the air and further wall jumps without a run are paid with. A dash (`dashing()`) lasts longer than one is unhurt in it (`Player.dodge_t`).
- **`Player._physics`** finds what is touched and where the body may go, in pieces of 0.3 m at most, so nothing is passed through at any speed. `slid` is for what is built, `_steep` for land one cannot stand on, `_beside_wall` for walls, `_climbs` and `_vault` for ledges.
- **`NativeTerrain.face`, `clear`, `wall`** give the land rounded over a few metres. Its triangles would throw a fast body about.

`_stride` is shared with the deck of the Behemoth, where all of it counts from the hull. Whatever else moves the body (`guide`, `unbind`, a saddle) calls or leads to `gait.still()`, and sets `vel` when it lets go: that speed is kept. A new limit of speed would be a mistake; what holds somebody back is `heavy()`.

**Deep water** is another mode of the same body, `SWIM`. `Player._swim` decides by `water()`, the height of all open water, less the ground (`Flood.swims`), and asks `NativeGait.swim` for the velocity with a wish that may point up and down and the metres from the feet to the surface. `_go` finds the contacts as on land, but its floor is `_bed`, along which one glides. A fall changes over in the middle of a picture, and who leaves the water flies for the rest of theirs. `_loose()` says who may go under: nobody in the flood, and nobody who is `heavy()`. `dives()` says the same of those who have their keys, which no window does. Every entry costs speed: no leap before `Data.SWIM.stay`, and `want()` waits for it. For raiders whoever swims is out of reach (`Sim._out_of_reach`). The camera is never less than `Data.SWIM.eye` from the surface (`_beside_top`). Numbers: `Data.SWIM`, tests: `test_swim_*`, design: `docs/superpowers/specs/2026-12-30-21-swimming-design.md`.

**Hand over hand** is one more, `CLIMB`, and `clings()` says so. `Player._grips` decides when the hands take hold: of rock by walking into it (`climb_from`, only where it is really high), of what is built by a leap with the key held. `_climb` feels for the wall in every piece (`_beside_wall(false, true)`, which asks `NativeSolid.hold`: narrower than what one runs along, and past joints), asks `NativeGait.climb` for the velocity and lets `_go` find the contacts. A step that would leave the hands empty is taken back, except where rock gets so flat that feet stand on it. Under a ledge the body leans out (`_out_by`) to get past. The end at the top is an ordinary `_vault`. Whoever is `heavy()` does not climb and walks up cliffs as before, so no place is out of anybody's reach. Without breath one falls only off what is built, for the same reason. The pose is the one of the ladder. On the way down it lets go where the feet touch rock that `climb_to` no longer calls a wall, for one cannot stand there, and the hands would hold on to the last of the wall for good.

A pose is a number of five bits (`anim & 31`), and all 32 are taken. The next one needs another bit in the state message.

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

## Scarlet cords

`scripts/sim/parts/cords.gd` owns which posts are tied, by the tiles they stand on, so a tablet, balm or an old save that brings posts needs to know nothing of it: whatever stands untied and is new gets tied. All sums about a cord are static there (`ring`, `along`, `way`, `bars`), and host and clients use the same.

- **The tie is shared, the ride is your own.** The host ties and checks, clients see their own tie at once and take it back when the host has not agreed. Riding is `Player.guide` in `scripts/client/features/cords.gd`, nobody is asked. Others see the pose `Figures.HANG` and a place like of anybody who walks.
- **What bars a cord** is land and water, never a building. What bars a rider is a building: they draw up their legs over a low one and let go before a high one or a wall.
- **A post that breaks** remembers its cords (`fallen`) and has them back when it is mended. One that is taken down forgets them.
- **Drawing.** One MultiMesh, one tube for each cord, bent by the shader. It is written when something was built or tied, never by the frame.

## Vehicles and what is in their way

`Factory.roads()` is the ground plan of everything built that nothing can roll over, laid anew after such a thing was built or taken down. `native/src/roads.rs` answers two questions on it: how deep a hull is in something (`depth`), and the way round it all (`way`). `scripts/sim/tracks.gd` drives by that: `drive` for the autopilot on the host, `step` for whoever sits at the wheel, so both meet the same walls. A hull that is in something already, because it was built over, may move wherever it is less deep. The feature `hulls` keeps people on foot out of them.

## Scrolls in jars

`scripts/sim/parts/scrolls.gd`, words in `scripts/sim/riddles.gd`, numbers in `Data.SCROLLS`. From a rank on, five jars lie hidden one after the other, then the treasury. The order of the kinds of place comes from the seed, but the host picks each place only when it becomes the next one, keeps it in the save and tells it (`scrolls`, the same as in `hello`), so no client has to work out where it is. `place` never fails: a kind of which there is no spot becomes open grass. Its `keep_out` rows are round, so the ark, which ignores rows like that, weighs them itself. A new garden begins a new chain. The relic goes along with the other trophies. The writing in the treasury (`lost` in `Data.RECIPES`) has no `field` and nobody else teaches it.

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

## Golden tracks

`native/src/rails.rs` owns tracks, blocks and chariots, on the host and on each client. The host decides (`tick`), clients follow (`follow`, `hear`, `run`). What is saved of a chariot is its way and how far along it stands.

- **Blocks.** Lamps part the track. A chariot takes the blocks ahead that it needs to stop in, and waits before one that somebody else has. Who has not arrived for longest asks first. Nobody goes up to a dead end while another one is in there.
- **Direction.** `rails/round.rs` gives each stretch between two points one direction, the best it finds for the trips that are made. Going against it costs so much that only the first and the last stretch of a trip see it, while nobody else is there. A chariot turns round only where it stands. If it has no way from there, it runs on to the nearest place from which there is one and comes back. That is how it gets to a stop nearer than it is long.
- **Stepping aside.** Of those who wait for each other in a ring, the one who arrived last goes to a block that none of the others needs next. So does one who never leaves a block for which another waits. Once a trip each.
- **Beasts.** They walk over track and never choose a place on it. `Herd::aside` takes them out of the way of a chariot, so none is ever thrown.
- **The whirlwind.** Where a ring lasts all the same, one of it goes up after `Data.CHARIOT.whirl` seconds: who has not arrived for longest, but first who has a place to come down at once. Without one it hangs over where it rose and holds nothing, so that the others can move, and who stood in the ring goes on first. What comes free on its way is its own before anybody on the ground gets it. After a while it looks for a place beside its way too, but only where it could go on to its goal, forward or turned round. Only one hangs in a net: another one goes up only if it leaves the first one its place, or as the second when the first has hung for a minute. The place is looked at again in every tick. If it is torn or taken, the search begins anew, and only where no track is left at all it comes down as it is, broken. If no place on its way has come free after 5 seconds, it comes down where it rose as soon as that is free, whether or not it has a goal or a way to it. Its state is `fly`, `height(id, car)` says how far a car is up, and clients hear of the place with the way. It is saved where it will come down, or as hanging. A driver's chariot never goes up, and nobody gets on or takes the reins up there.

Every rule was measured on 2700 nets of up to 20 rows. Before you add one, do the same: most that looked right cost more than they gave.

## Ships

The part `harbour` decides which goods go where, the feature shows it, and `scripts/ships.gd` (autoload `Ships`) carries words between the part and RMH Studios. The part never waits and never calls the site. How nothing gets lost is told in "Ships between gardens" in `docs/NETWORKING.md`.

- **Two places for goods of friends.** `lying` is at the quay, `yard` is ashore. `second` carries from one to the other for `Data.ashore(level, crew)` talents' worth a minute. Only `Sim.can_afford` and `Sim.pay` know of the yard, and `World.have` and `World.stock` on the client. So a rule that costs goods asks these and never `storage`. Selling, streams, withdrawing, offerings for a rank and loading ships look at `storage` alone.
- **`place = "shore"`** asks for dry ground under all of it and open water at `Factory.berth`, along the length of a ship. `Factory.turns` says that such a building stays as it stands.
- **The ship is a picture.** It lies there when a friend's offer waits or none of ours is out, and finds its way along the river by itself (`_course`).

## The multitude

**Nothing is sent per person.** `scripts/sim/parts/multitude.gd` decides how many pilgrims there are, whom they look up to and whose ten walk along, and tells that in one short message, `multi`. Every client works out the rest by itself (`native/src/crowd.rs`): where each of them stands and what they do follows from the seed, the time of the host less the seconds they stood still in a darkness, and the way of whoever they follow. Two machines agree to about a step.

`scripts/client/features/multitude.gd` draws them in one call. What they see somebody do becomes one of seventeen baked movements in `act_of`, the last five of them gestures (`Player.mime`), which are made once and not round and round. Buildings in their way are looked up round one shrine a frame after something was built. A game of the seventh day clears its ground (`NativeCrowd.clear`), a race its way.

**In the flood** they follow nobody and do not sing, and no deed counts (`Sim.ending()`). The feature `flood` reckons on each client how high the water stands (`Factory.water`) and the crowd hears it (`NativeCrowd.flood`): when it is a metre below a shrine its people leave, those within 160 m of the ark with the first drop. First they go to the ark, and once their feet are wet there to the highest ground within 60 m of their shrine. Whoever stands in the water fades. When all that is follows from when the rain began and not from when a machine hears of the water, so whoever joins sees them on their way. Nobody eats then. The ten of a living shrine are a row of `cargo`, and so are those at the cottage. Over there they are `home`, live at the cottage and look up to nobody.

## The temple

One building, `temple`, whose part `scripts/sim/parts/temple.gd` keeps how many stages stand, what lies there for the next one, and the gifts. Numbers: `Data.TEMPLE`, and `Data.temple_cost(stage, crew)` for what a crew needs.

- **Goods come four ways**, and none can bring more than is missing. By stream: the core takes what `NativeFactory.set_want` names, and the part collects it once a second. Out of chariot stops that unload and touch it side by side (`Temple.touches`). Out of a pack at the plans (`Temple.desk`). And on the shoulders of pilgrims, out of what the stores hold over `keep` and over what the pinned technology costs.
- **Pilgrims who haul** are a sum, not people: so many a second for each that the shrines count. `temple_haul` says every 10 s how many set out, and `NativeCrowd.haul` shows them on every client.
- **It stays.** `b.data.begun`, once anything lies there, stops it from being turned (`Factory.turns`). `b.data.stays`, from the first stage on, stops it from being taken down (`Factory.held`). Before that, taking it down pays everything back. The feature sets both on the client's building from the state.
- **Gifts** go through `Sim.mod` like everything else that changes the world. Under water nothing is brought. It is no cargo: another garden begins without it.

## What a client is told about machines

`active` lists the machines that work right now, `stuck` those that do not and the reason. Both are sent only when they change. The guide, the marker above a stopped machine and the machine window read them, so no view works out reasons of its own.

## Weapons

The part `arms` owns who has which weapon at what tier and what is set into it (`Arms.row(name)`), the shop's requests (`arm_make [weapon]`, `arm_raise [weapon]`, `arm_hold [first, second]`, `imbue_make [id]`, `imbue_set [weapon, place, id or ""]`) and every blow. Numbers: `Data.WEAPONS`, `ARM_TIERS`, `IMBUE`, `ARMS`.

- **Pose:** one byte beside the pose, `Arms.byte(weapon, tier)`: number in bits 0 to 4, tier in bits 5 to 7, 0 for none. A second, `only`, is sent only while it is not 0 (1: the spear is set). A client appends both to `Net.send_state` as entries 13 and 14, everybody gets them as entries 15 and 16 of a people row. The host takes the tier from what they own. The numbers from `Figures.WAVE` on are no weapon's: a gesture (`Player.mime`, wheel in `features/gestures.gd`), taken from anybody, posed by `figures.rs` whatever they hold.
- **A blow:** `attack [heavy, yaw, hits, turned, weapon, blow]`, blows 0 to 2 quick, 3 heavy, 4 what only that weapon can. Without the last two it is the sword.
- **One rule for both:** `Arms.meet(e, weapon, blow, ctx, up, now)` answers "halo", "guard" or "" as `Sim.struck` does, which it calls. `Arms.met` is reach and arc, `Arms.hit` the harm before imbuements.
- **State:** `{name: {own, hold, have}}` for everybody who is there, and under `Arms.LIT` and `Arms.EYE`, keys no name can be, what burns or is slowed (`id << 6 | bits`) and whom the hunter's eye marks.

## Saves

`user://saves/NAME.sav`, every minute (in the next frame that has time for it, `Net.calm`), on leaving, on quitting and when the system ends the game (Ctrl+C, service manager, logout). `Sim.to_save()` copies the world between two ticks, `scripts/saves.gd` packs it on another thread, `native/src/saves.rs` puts it on disk.

**Rule: at every moment one complete save exists.** Written beside the old one, forced onto the disk, read back, then the names are swapped. A failed write leaves the old one alone, tells the player and is tried again a minute later. Leaving with a failed save needs a second click, and so does closing the window (`Net._may_close`). Two copies are at least 3 minutes apart (`Saves.gap`).

| What goes wrong | What happens |
|---|---|
| Crash, kill, power cut while writing | The last save is still whole |
| File damaged (CRC-32 over everything) or gone | The newest copy that can be read is opened, and the player is told. The damaged file is set aside, not deleted |
| A fault in the Rust core | The call that ran into it gives nothing back and the game goes on (`native/src/faults.rs`). The player is told once, and the last save from before is kept for good, as the world may no longer be whole |
| Player regrets something | *Continue*, *…*, *Earlier saves*: any copy. The save it replaces is kept too |
| A number in the world went bad (a fault in a calculation made it `nan` or `inf`) | Every save is checked with `Sim.fault` on the worker before it is written. One that could not be opened is never written. The numbers of `Sim.NUMBERS`, `Sim.MAYBE`, the standing with the houses and the stores go back to what they were at the last good save, or to what the world was begun or opened with (`Sim.good`, `Sim.mend`), the crew is told, and it is saved once more |
| Something else that `Sim.fault` refuses | Nothing is written, the last save stays, and the player is told it could not save. The log names the key (`SAVE check failed`) |
| A single entry inside a save is wrong (a building's direction is no number, an item nobody knows, a vehicle of a wrong kind) | `Sim.cleaned` drops that entry and keeps the world. The log names each one, the file is kept as it was (`-first`), and the player is told. What can be put right without losing anything, such as a direction of 7, is only logged |
| File whole, but this version cannot open it | Not called damaged. It is kept for good (`-first`), the newest copy that opens is used, and the player and the log are told |
| New version of the game | The last save of the old version is kept on purpose, see `-keep` below. Also when only `Sim.FORMAT` has gone up and both builds have the same number, and when it was a copy because the main file is damaged or gone |
| Save from a newer version | Refused and left untouched. Also one with our format and a building we do not know |
| New expedition with a name in use | Becomes "NAME 2" |
| Two games, one save | The second is refused |
| Server started again | Goes on with the world of its `--name`. `--fresh` starts a new one |

**What a world is called** stands in the save, in the small part before the packed world that lists can read without opening it: `{v, format, time, part, name, born, at, sum, view}`, at most 64 KB. A player may type anything there. The file has a name of its own, made from that one once (`Saves.key`): plain letters, digits and a few signs, nothing Windows keeps for itself. It never changes, so another name moves no file and no copy. In the code a world goes by its file (`Net.save_name`), and people read the title (`Saves.title`, `Sim.save_name`). A save from 0.5.7 or before has none and goes by its file. `Saves.called` cleans a name as the site does.

**What stands beside a world** in the list comes from there too. `sum` is `Tally.sum`: the day, the rank, how much is built, how far the guide is, and for the 16 who played longest their time and what `parts/tally.gd` has counted for them. Nothing hangs on these numbers. Inside the save it also keeps `steps`: after how much playing time each step of the guide was first finished, which shows where people get stuck. `view` is how the world looked last, 320 by 180 points as WebP, usually 5 to 15 KB (`Saves.small`). `chronicles.gd` takes it when the pause menu opens, with every great moment, once in a new world, and when the window is closed out of the game. Never at an autosave: the gauges are gone for one frame, and nobody should see them blink. Both may have been written by a stranger, so `Tally.read` and `Saves.seen` take nothing of another kind or size.

Small files besides the settings go through `Saves.put` (`NativeSaves.put_small`: the tablet shelf, the account's key, `owed.json`, the console's files): written as `NAME.PID.part`, forced onto the disk, read back and swapped in while the caller waits, so never every frame. The key can only be read by its owner from its first byte.

A file from elsewhere (`Cloud.bring_in`) is opened and checked like one from the site before it becomes a world. A deleted world goes to the bin of the system if there is one.

Copies are in `user://saves/backups/NAME/TIME.sav`: the last 4, the last of each of the latest 6 hours and 7 days that were played, and up to 5 kept on purpose (`-keep`). `-first` is the garden as it was before the flood (`Saves.aside`), one of two that went on without each other (`Cloud`) or a save that this version could not open (`Saves.open`), and is never removed. Autosaves never push out one of those. A sixth does, the oldest goes: every load of an earlier save keeps the save it replaces that way, and so does every new version. The copy that is just being opened never makes room for another (`pin_but`). `user://settings.cfg`, which also holds achievements, is written the same way and has a `.bak`.

**Online worlds** have their save on the site, see "Online worlds" in `docs/NETWORKING.md`. What the host wrote last lies in `user://online/ID.sav` with copies like any other, but not in the list of saves: it is there so that nothing is lost while the site is away. `owed.json` beside it names those the site has not got yet. A save that comes from the site or from another player is checked like one from the disk (`Saves._open`): the checksum, the size, `Sim.sound`, which is `Sim.fault` finding nothing, and single bad entries are dropped as above.

**Your own worlds are on your account too**, see "Worlds on the account" in `docs/NETWORKING.md`. The file here comes first, and nothing about writing it waits for the site.

**Settings.** Every value of `settings.cfg` is read by itself: one that is missing or of the wrong kind comes from the `.bak`, else it is as the game comes. If the whole file cannot be read, `Settings.lost` says so, and the menu shows it once. Two games on one computer share the file, so it is read again before it is written (`Settings.merge`): what this game has not changed since stays as the disk says, achievements and what only grows (`GROWN`) are joined, and all key bindings count as one value.

**Size.** A new world is about 1 KB, 2,247 buildings on a whole planet 14 KB, and 22 KB with 1,240 places dug. Until format 5 it was 27 and 40 KB: every save had the spice of all 65,536 places in it. Since 6 it has only those where some is gone (`dug`), as the ground follows from the seed. Think of that before you save an array of the whole map.

**The shelf** (`scripts/client/shelf.gd`) is tablets of the player's own, outside every world: `user://tablets/`, one text file each as `Pattern.to_text` writes it, a folder being a directory one level deep. It is read once on a thread, from then on all of it is in memory, and writes are single ones on the main thread, under a name on the side first. A file that does not read as a tablet is never changed or deleted. The host knows nothing of it: "Carve here" is a `tablet_paste`.

**What is checked.** `tools/lint_saves.gd` (run by `tools/check.sh`) fails on a new building without a higher `Sim.FORMAT`, and on an id of `data.gd` that saves hold and that is gone, against `tests/data/published.json`. `tests/old_worlds_test.gd` opens a world of every published version. Neither asks what the current number is: right after a release, `tools/published.sh VERSION` writes that file and the new world, in a pull request of its own.

What a part saves needs no new format: `Sim.FORMAT` stays, `keep` returns a dictionary, and `take` bears a missing or strange key by leaving its default. What was saved by a part this version does not have is kept and saved again.

**A new key in a save gets its check** in `Sim.cleaned`, which runs on the dictionary before anything is built from it. A table of entries gets a line with `_entries` and a rule for one entry, a list one with `_elements` and a function that says why an element is dropped, a plain number a row in `RANGES`. A value that `from_save` already filters needs none, and what a part saves is checked by its `take`. Refuse whatever `from_save`, the first ticks or the Rust core would index or compute with, and nothing that any published version has written: what data.gd no longer has is translated or dropped and named in `Older.GONE`. Keys and names in a live world can be a `StringName` (`Data._word`). Add a row to `test_save_cleaned`. Every test fails in which a save that the game wrote loses anything on opening (`Sim.strays`, `tests/tidy.gd`). `Sim.fault` is only for what leaves no world to open.

A new building needs one, also when a part brings it, but only one for each version that is published. Without it the last save that the older game can open is not kept on purpose. And 0.4.19 takes a save of its own format with a building it does not know for damaged, and goes on with an older copy.

A building that the crew has only one of and that is moved by building it again (the tent): `one = true` in its row, see `Sim.outlay` and `Guess._moved`.

**Older saves are translated in one place.** `scripts/sim/older.gd` brings the dictionary of a save from any published version to today's layout, between `Sim.fault` and `Sim.cleaned`, so that `cleaned`, `from_save` and the parts know only today's. It has one step for each format that laid something out anew, run in order from the file's format on, and then those for changes that came without a higher format, which go by a key that is missing or still there. The steps see a save that only `fault` has looked at, so they leave what they do not understand to `cleaned` and the parts. What needs the built world stays in `from_save`, which asks for a key that `Older` leaves: `amt`, the whole ground of formats below 6, and `settle`, no camp has been pitched yet. `Older.bring` works on a copy, and `Saves._open` still says which format the file had.

Changing anything else that is saved: raise `Sim.FORMAT`, add the step to `Older`, teach `Sim.fault` and `Sim.cleaned` what must be there, add a test beside `test_old_save`. `tests/saves.sh` kills a real server in the middle of writing, fills its disk and takes its files away.

## Envoys and debts

`scripts/sim/parts/envoys.gd` keeps where each envoy is and how many debts each house owes, numbers in `Data.ENVOYS`. A debt is spent where it counts: the part `parley` for a bargain (`debt` in the terms), the part `demands` for a demand or a tribute. Whether somebody will be caught is settled as he leaves and never sent. `why_not` is static: host and client ask the same.

## The council of the houses

`scripts/sim/parts/council.gd` puts up two rules of `Data.COUNCIL.decrees` on the day after every day of rest. The rule that passes answers `mod(key)` until the next council, so a new rule is a row of keys in `Data.MODS`. `lean` is static: host and client ask the same, so the screen says who votes how before the host does.

## The console

| File | What |
|---|---|
| `scripts/cvars.gd` | The language: variables, commands, aliases, `wait`, completion. Knows nothing of the game |
| `scripts/console.gd`, `scripts/client/con_view.gd` | The autoload `Con`: log, history, keys, what the engine writes. The window |
| `scripts/con_commands.gd`, `scripts/client/features/dev.gd` | What happens on this machine: settings, binds, files, sessions, noclip, readings |
| `scripts/sim/parts/dev.gd` | What changes the shared world, and who may |

**A setting** is a variable by itself, made from its row in `Settings.DEFS`. Where Source has a name for it, add that to `ConCommands.NAMES`.

**A variable or command of this machine**: `Con.c.add_var(name, default, help, flags, {low, high, options, changed})`, `Con.c.add_cmd(name, run, help, flags, complete)`, from a `_ready` at the start. What comes later is not in `config.cfg` yet when that is read. Names are small letters.

**A command of the host**: a row in `Dev.CMDS` and a function `_do_NAME(q)`. It answers with `_did` when it had an effect, which marks the world, and with `_no` when not. A variable: a row in `Dev.VARS`. Every key of `Data.MODS` has one already, `sv_mod_KEY`.

`CHEAT` needs `sv_cheats 1`. `SERVER` is decided by the host. `ADMIN` only the host, the console of a server or `rcon` may do. `PROTECTED` is never shown, logged or written down. With `sv_cheats 0` every cheat variable goes back to its default.

**Cheats and deeds.** `Dev.cheated` is saved, goes over with the flood and silences `Sim.ach` for good. Whatever a client awards by itself has to ask for it, as `World.onward` does.

**Names.** The console says and completes the words on screen, through `Cvars.slug`, never those of the code.

## The wiki in the game

`Wiki` (`scripts/wiki.gd`) reads `docs/wiki` itself: `page` cuts a page into blocks, `search` looks through all of them, `about(kind, what)` says which page and heading tell of a thing. It knows no nodes. `WikiView` draws the blocks, in the window of the feature `wiki` and on the title screen. The heading that was asked for is made first and shown, what stands above it follows out of sight, a few milliseconds in each frame.

Godot does not export Markdown. `addons/wiki` puts the pages and their pictures into every build, the pictures as WebP of at most 960 pixels under their old names, about 9 MB. `tools/ci/pck.py has` fails if they are missing.

A page needs nothing to appear, only its row in `docs/wiki/README.md`. **A new building, window or creature** gets a row in the tables on top of `scripts/wiki.gd`, so that F4 finds its page. `tools/lint_wiki.py` fails for a building without one and for a place that is gone. Markdown that no page has used yet needs a case in `Wiki.parse`.

## The log
Godot writes `user://logs/godot.log` and keeps the last five. Every line is on the disk at once (`flush_stdout_on_print` in `project.godot`), or a game that crashes would leave an empty file.

- The early builds from `main` are made with the debug template of the engine (`ERRORS=1 tools/export.sh`), which writes down an error in a script with its place and has a crash handler. Numbered versions are made with the release one, which goes on with an empty value and says nothing: the debug one cost 14 % of the frames on a laptop with a Core i7-12700H and an RTX 3070 Ti (186 to 160 a second, January 2027). `tests/one.sh` makes a mistake on purpose (`--fault`) and looks for it in the log.
- Write with `Note.info`, `Note.warn` and `Note.error` (`scripts/note.gd`), never with a bare `print`: they put the time, the area and how bad it is in front, and keep the same warning to once a minute. Older lines go over to it bit by bit.
- The first line names the version, the commit (from `tools/ci/stamp.sh`, missing in a game that is run from the source), the time and the machine. Then one line for each thing that changes what the game is doing: the menu, a garden, the graphics preset, and why a game was over.
- A question to the site that comes to nothing says at which step, or what the site answered with its trace number (`Errand.why`), as `WARN SITE`. Ids and codes in the address are written as `*`.
- A server also says who joined and left and when it has saved. Names, no addresses.
- Players send logs to us and put them where everybody can read them. So never write a key, a token, a password, a code to join by or what somebody has said in the chat.

What a player can send of it is `Report` (`scripts/report.gd`), the page *Report* in the menu. `Report.plain` takes out the name of the user and every address. A running game holds a locked file in `user://running/` and takes it away when it ends, so the next start knows of one that broke off, however that came. Only in an exported build with a window.

What goes to RMH Studios by itself goes through `Tell` (`scripts/tell.gd`), and only with its switch in Settings on: crash reports (`crashes`) and statistics of a session (`statistics`, counted by `Smooth`). Everything waits as a file in `user://unsent/` and goes out when the menu comes up. A report is read out of the log of the game that broke off. It takes the errors of the engine, of scripts and of the Rust core, never lines of `Note`, and `Tell._cut` takes out names, worlds and whatever stands in quotes and is no word of the code. The site refuses any field it does not know: `docs/game-reports.md` in its repo.

## Updates

A published game keeps itself up to date: `scripts/update.gd` fetches, `scripts/core.gd` swaps, `native/src/install.rs` has the locks and the renaming. `main.update` is null in the editor, in tests, under Steam (`SteamAppId`) and where there is no build for the system. The menu shows its `state`. A server does it only with `--update x`.

1. **Ask.** 2 s after the menu is up and every hour, for the newest numbered release on GitHub. The build from `main` is a pre-release and never counts. Versions are compared number by number.
2. **Load**, in a thread, also while somebody plays: at full speed alone, at most 500 KB/s with others in the game. A line that was cut goes on where it stopped. Most of a new version is the old one, so `scripts/pieces.gd` puts the file together from what the game here already holds and loads only the rest, by the list `.parts` beside it: from 0.6.2 to 0.6.3 that would have been about 50 MB. Then the SHA-256 of the whole file has to be the one that GitHub names, and without one nothing is loaded. The list is not trusted and need not be.
3. **Unpack** beside the game, never over it. The new version is started once from there without a window (`--trial FILE`, answered at the top of `core.gd`) and has to write that file. Then `ready`, last of all.
4. **Swap** at the next start, or when the player says so: `core.gd` runs before everything else, moves the old files to `old/` and the new ones into their place, and starts the game again with the same arguments. Names that the player gave to the game stay. The `.pck` goes last: until then the old rules are the ones that start, and they finish the work. The new version tidies up.

**Rule: whatever happens, a game can be started, and it is the old one or the new one**, with one gap on Windows, see below. A version that does not answer `--trial` never reaches anybody by itself, so keep that as it is: the one that asks is always older. A player never hears of a failure, it goes to the log.

| What goes wrong | What happens |
|---|---|
| No line, GitHub does not answer, the line is cut | Five tries without a byte, then again in an hour. What has come is kept, also when the game ends |
| There is no list of pieces, it is wrong, or the line gives only whole files | All of it is loaded, as before there were lists |
| The file is not what GitHub says it is | Thrown away. The next start of the game tries again |
| The new version does not run on this machine | It fails its trial, is thrown away and not loaded again. What the system still holds after a minute goes at the next look. The menu says *Get* |
| The folder may not be written, or macOS runs the app from a hidden copy (`AppTranslocation`) | Nothing is loaded. The menu says *Get* and opens the page |
| Disk nearly full | Three times the size has to be free, else nothing is loaded |
| Another game or server runs from the same folder | No swap: it would read its new `.pck` at the old places. The next start tries again |
| A file cannot be moved (virus scanner) | Tried for a second, then all of it is undone. This version is not loaded again, the menu says *Get* |
| Power cut in the middle of a swap | The next start finishes it. The gap: Windows cannot exchange a program that runs in one step. Cut just between its two names, the `.exe` lies in `IndustrialMessiah-update\old` and has to be moved back by hand |
| Automatic updates are switched off | What was loaded is thrown away |
| The player has put another version there by hand | What was staged is thrown away |
| A release whose files say another number than its tag | Loaded once and not again: what was put in is noted by its tag |

| Where | What |
|---|---|
| `IndustrialMessiah-update/` beside the game (macOS: beside the `.app`) | `HASH.part`, `new/`, `old/`, `ready`, `trial.log`, and `lock`, held by the one game that loads. On the same disk, so that moving is instant. Gone after a swap |
| `user://installs/HASH.txt` | Which tag was put in or failed, for each place a game runs from. `.lock` beside it is held by every running game, on Linux and a Mac the program itself too |

**The number** of a build is made by CI: `tools/ci/version.sh` takes what the file `VERSION` says if it is higher than all that is published, and then the merge is a release. Else it takes the newest published number, and the build is only the pre-release *Latest build from main*. `tools/ci/stamp.sh` writes it into that file before the export, which goes into every build and is where `Data.VERSION` reads it, and into `project.godot`, which has none in the repository, and puts the files in `scripts/news/` into `scripts/news.gd`, sorted by the versions whose tags already hold them (`tools/ci/news.py`). `tools/ci/release.sh` puts those that are in no version yet on the Releases page as the list of changes. The repository is not changed by that. A build from `main` and the version published before it have the same number and yet are different builds: they do not get into each other's games. `main` builds and tests nothing: `.github/workflows/publish.yml` looks for the run of `build.yml` that passed with exactly the files of this commit (`tools/ci/built.sh`), a pull request's or the merge queue's, and publishes what that one packed (`tools/ci/pack.sh`). It puts the tag there, too. A tag pushed by hand publishes nothing, and while a number has its tag on another commit, only the pre-release is made. Releases are immutable on GitHub: files that are out can never be replaced, and a tag that was taken away can never be used again. So each pre-release has a tag of its own, `main-` and the commit, and once it is out the one before is deleted. `tests/number.sh` tries all of it.

**The files of a release**, packed by `tools/ci/pack.sh`, published by `tools/ci/release.sh`: people take `IndustrialMessiah-1.2.3.exe`, `.dmg` or `.tar.gz`. The game takes `IndustrialMessiah-v1.2.3-windows.exe`, `windows.zip`, `macos.zip` or `linux.tar.gz`, shown on the page as *for updates*. Games out there look for exactly these four, so they stay: without them nobody gets the next version. Beside them lie the lists of pieces (`tools/ci/parts.py`) of `windows.exe`, `macos.zip` and `linux.tar`, which is there because nothing can be put together inside of a `.tar.gz`. For the same reason the big files in `macos.zip` are not packed. Who plays the unpacked `windows.zip` loads all of it. The disk image is made on Linux (`tools/ci/dmg.sh`), because GitHub often has no Mac to give and drops the job after a quarter of an hour. A real Mac opens one and starts the game from it only when that script changes (`disk` in `.github/workflows/build.yml`). Pictures of the menu: `--menushot home --update coming`, `ready` or `byhand`. `tests/update.sh BUILD` plays all of it with an exported build and a stand-in for GitHub (`tests/update.py`), which `MESSIAH_UPDATE_FEED` points the game to.

## A crash inside the Rust core
A hard one leaves addresses in the log of an early build, or in the report of the system: `messiah_native.dll+0x1a2b3c`. `tools/symbols.sh v0.6.4 windows 0x1a2b3c` turns them into functions and lines. CI keeps a table of them for 90 days for each core it builds, players get the core without it.

## Adding things

**A building**: a row in `Data.BUILDINGS`, a function with the same name in `tools/blender/eden.py`, an icon (`tools/blender/icons.py NAME`), its height in `Data.TOP`. Where a body meets it follows from the model. Leaves or cloth in a material that is solid elsewhere need an entry in `Data.SOFT`. If it does something new, a `kind` branch in `Sim` or in `native/src/factory.rs`.

**A recipe or item**: a row in `Data.RECIPES` or `Data.ITEMS`. The interface, network and saves follow.

**Something that can go aboard the ark**: `cargo` and `unload` in its part, see "The flood". What belongs to a person and needs no place: `follow`.

**A covenant**: a row in `Data.COVENANTS`, whose `say` is all that anybody reads of it, so it names every number it changes, good and bad. `tests/balance.sh covenants` compares them, if you want to know how one changes the hours. Of a row the bot reads `fields`, `roam`, what `belt1` costs, and those `mods` that it asks for with `_v` or `f_` in `tests/balance_sim.gd`. It does not know `chariot`, the other costs or `land_heal`. What it does not ask for does nothing there: teach it first, or the table says that the covenant is like none.

**A place to sit**: a row in `EntView.SEATS`, then `Sim.hold(p, entity, seat)` from the part that allows it. A friend's shoulder is `Sim.hold(p, -peer, seat)`. `Sim.let_go` ends either. On the client, whoever climbs on or off by themselves goes through `Player.climb(request, args, entity, seat, at)`: it shows the result at once and then asks the host how things stand, so a part that refuses need not say so. Never call `be_held` for that, a refusal would leave them sitting there for good. Who drives carries nobody, getting in sets them down. Riders and those who sit may. Falling, leaving and opting out of pranks end it by themselves, so a part only cleans up what it added.

Riding along is the part `village`: `along` takes the first free of the `Data.VILLAGE.seats` on whatever somebody else drives, and that number must be the number of rows in `EntView.SEATS`. A new vehicle needs both rows, and one in `EntView.POSES` if nobody stands on it. A serpent has no row, `NativeWorms.back(id, ring)` says where its places are. Look at every place with `tools/shot.sh OUT 960x540 along`: what is drawn may be larger than its model. Whoever leaves a seat keeps its speed.

Seats from `Sim.BELLY`, 100, on are in the belly of a serpent (`Data.JONAH.places` of them). They have no row: the feature `jonah` says where they are, in a room under the ground, and nobody outside sees who sits there. `Sim.in_belly(p)` asks for it, and `Sim.inner(seat)` for the bare number: 255, `Sim.WALKS`, is not in there. `Sim.held_by(id)` of a serpent gives those in it and those on its back alike.

Seat 255, `Sim.WALKS`, is the deck on the back of the Behemoth. `P.deck` says where somebody is on it, in the frame of the hull: origin on the ground under its middle, -Z ahead, +X right. `Village.hull(e) * p.deck` is the place in the world for the host, with the lean of the hull on its springs, and clients use the transform of the hull they draw. Never leave out the lean: on a slope it is up to 15 m. Whoever falls up there lies in the same frame and goes with it, is raised there and can be carried from there: ask `p.stands()` on the client and `Sim.stands` on the host, not `on == 0`. The other way round, whatever asks for the ground by x and z alone, such as water, thorns or a bed, has to ask `on == 0` first: it lies 18 m below. So no plague reaches the deck, only the lampstands there go out in the darkness: for the part `plagues` they have the number below zero, as a bed there has in `Sim.beds`, burn without power and are none of the seven. Frogs in hand may be carried up and are let go only on the ground. The beast of whoever goes up stays below and does nothing for them, except that they keep the room its bags gave their pack. The tail can hang many metres over a slope, so from its lowest step a ladder hangs to the ground. Who is on it counts as up there, see `Deck.hangs`. The host checks loosely how far they are from what they build and use (`arm`, `hand` in `Data.VILLAGE`). `EntView.frame(on, seat)` says which frame somebody's track counts in: 0 the world, else the id of the hull, and a change of frame starts the track anew. What is built there stands in a second `Factory`, `Deck.fac`, on a flat floor of its own. It has 70 floors that are the deck itself and is never ticked: no power, no streams, no land, no raiders, and `fac.of(...)` of the plateau knows nothing of it. Ask `s.parts.village.deck`, and `Factory.extra` for what of it counts at home: shelves while the Behemoth stands on the plateau, a mast anywhere. A bed up there is a negative id in `Sim.beds`. New buildings for it: `Data.DECK_MAY`. `DeckView` in the feature `village` draws them, one MultiMesh for each part of each kind, and a kind with a part that moves by itself needs a line there. Clients keep the same `Deck`, goods in the chests included: `dchest` tells all when they change.

**A danger for people on the ground**: ask `Sim.afoot(p)`. True for who stands on their own feet or hangs over the shoulder of a friend who does, not for who drives, rides, sits or was swallowed. Sun and raiders ask `Sim.exposed(p)`: they reach who steers a serpent too.

**Other words than a name over somebody**: `World.titles[peer] = [text, metres above them, colour]`, and `erase` it again. The features `jonah` and `lazarus` do.

**A feature with rules of its own**: a `Part` in `scripts/sim/parts/`, a row in `Sim.PARTS`, a `Feature` in `scripts/client/features/` and a row in `World.FEATURES`, see "Parts and features". Something it changes for the whole world: `Sim.mod`, see "Changing how the world runs". A key: see below. A rule for the host: a row in `Data.RULES`, see "World rules". Its keys go into the README with it. The new row in `Sim.PARTS` also keeps builds without the feature out of worlds that have it. A message or action that changes without a new part needs `Net.WIRE` raised by one, see "Same number, other build" in `docs/NETWORKING.md`. Something worth telling: a call to `Sim.happen` and a row in the table of happenings.

**Something of a feature that moves**: the part packs it for each player in `Part.swift`, at most 1200 bytes, 5 times a second, and only what is near them. `Feature.swift` gets the bytes, or never does: the line may lose a packet, so each must stand for itself and carry its own time. The beasts do (`native/src/herd.rs`): the host walks them, `NativeHerdView` plays them back. So do the servants of clay (`native/src/clay.rs`): their rules are in GDScript, `NativeFactory.way` finds their way round buildings, `NativeClayView` plays them back.

**Something that changes a person**: more room in the pack is `Part.pack_room`, asked by `Sim.pack_max` wherever something goes in. What the hud and `Guess` show comes from `World.pack_max`, which has to say the same. Running faster is `Feature.pace`, on their own machine only. **A place to find**: `Feature.marks`, for as long as it should stand in the picture.

**A key for the game itself**: one row in `Binds.ACTIONS` (`scripts/client/keys.gd`) and its name in `Player.command` or `HUD.command`. Never ask for a `KEY_`: the player may have chosen another. `Binds.action(event)` says what a key, mouse button or turn of the wheel is for, `Player.key(a)` and `Player.held(a)` whether it is down. Only what the player has changed is saved.

**A key for a feature**: one row in `Pad.EXTRA`, in the same commit as the feature, and its name in the feature's `command`. Nothing else: `Player`, `HUD`, the controller, hints with `{dye}` and the page *Keys* of the settings read the row, and the player can move it.

```gdscript
static var EXTRA := {
	dye = [KEY_U, "x", false, "Dye your robe"],  # U, or View + X. The fourth entry names it on the page, where the name itself reads badly
	tablets = [KEY_O, "l3", true],     # opens a window, so it also counts while another is open
	jawbone = [KEY_4, "swap", false],  # no button of its own: Y does it too, hints say Y
}
```

`Player.held("dye")` is true while it is held, and `released` says when that ends. A key that is only ever held goes into `Binds.HELD` too, so that nobody puts two keys on it. `test_features` fails for a key that another action has where both count, for a button that is taken, and for a row that no script in `scripts/client/features/` answers. A key without a feature does nothing, and its button under View still opens the map. Tests put rows of their own into `Pad.EXTRA`.

**Keys that can be changed** (`scripts/client/keys.gd`, `Binds`): the one table of what a key, a mouse button and the wheel do, with where each action counts (on foot, at a wheel or mount, both). An action has a first and an optional second code (`code(a, i)`, `codes(a)`); `SECOND` gives the preset second ones, which give way to whoever takes them. A mouse code is its `MouseButton`. `fits` keeps the wheel from what is held, and the left and right button from what the HUD does over windows. Menus, dragging and the map read the left button and the wheel directly. Ask `Binds.down("jump")` or `Player.key("jump")` for what is held and `Binds.action(event)` for a press, never `KEY_` itself: the player may have moved it. Two keys together go before one alone. A new action of the game's own is one row in `Binds.ACTIONS` and a branch in `Player._unhandled_input` or `HUD._unhandled_input`. The controller keeps `Pad.MAP` as it is and exchanges buttons in front of it, one exchange table each for on foot, vehicles and View held. `settings.cfg` holds only what differs, in the sections `keys` (first), `keys2` (second, 0 for emptied) and `pad`, and leaves out what it does not know.

**A window** that belongs to no feature: a file in `scripts/client/windows/` that extends `Page`, and its row in `HUD.WINDOWS`. One that turns with the shoulder buttons also stands in `HUD.ORDER`, one that leads back in `HUD.UP`.

**An achievement**: a row in `Data.ACHIEVEMENTS` and a call to `Sim.ach(id, peer)` or, for local ones, `Settings.unlock(id)`.
