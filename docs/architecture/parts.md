# Parts and features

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
| `noises()` | With everything else serpents hear. Rows `[place, loudness, id of an entity or 0]`. A fourth value, the peer who is a lure, keeps the row from the serpents of the works: they neither hear it nor does it raise the threat. A part that lures calls its own with `spawn_worm(..., home)`. Those hear nothing but lures (`Sim.serpents.noises(true)`) for their whole life, rush past and circle, and never come up under anybody |
| `spare(p, n, e)` | Before a serpent's blow of `n` reaches somebody, all parts in turn. What it returns is what is left of it. `e.home` is not 0 when a lure called that serpent |
| `heard(what, who, data)` | When something worth telling happened. The chronicle, the scapegoat and the multitude listen here |
| `state()` | For `slow_state().parts`, twice a second. Empty is left out |
| `swift(p)` | 5 times a second for one player, over a channel that may lose it (`Net.swift`). For what moves. At most 1200 bytes, empty is not sent |
| `pack_room(p)` | Whenever something goes into a pack: how many items more they can carry (`Sim.pack_max`) |
| `hello(p)` | For `welcome(peer).parts`, what somebody who joins must know in full |
| `mod(key)` | When a rule needs to know how much of something there is, see "Changing how the world runs" in `docs/architecture/world-changes.md` |
| `cargo()` | What could go into another garden with the ark, see "The flood" in `docs/architecture/flood.md`. Rows `{kind, id, name, icon, data}` |
| `unload(row)` | Such a row, in the new world, before anybody is in it |
| `follow(old)` | In the new world, for every part: what goes over without a place aboard. `old` is the same part of the world they leave |
| `keep()`, `take(d)` | What is saved, and back. Empty is left out. `take` comes last when a world is opened, so the rest of it already stands |
| `luggage(p)`, `unpack(p, d)` | What somebody has in this part that goes along when another machine takes over, see `Passing`. `unpack` gets it from a strange machine, so check it |

What a feature shows and asks is a `Feature` (`scripts/client/feature.gd`), a `Node3D`. `World.FEATURES` maps the same name to `scripts/client/features/NAME.gd`. Earlier rows are asked first. A test adds its own with `World.add_feature`, `World.feature(id)` finds one.

| Method | Called |
|---|---|
| `_ready()` | When the world is set up. `w` and `id` are there, other features may not be. Make every node here |
| `hello(d)`, `state(d)` | What its part said in `welcome`, once, and in each slow state. `{}` when the part says nothing |
| `ghost_word(type, at)` | While a building of that type is about to be placed, its middle at `at`: a word behind its name in the line at the bottom |
| `on(m, d)` | For a message `World.on_message` does not know. The first that answers true keeps it |
| `aim(o, dir)` | Every frame on foot, before vehicles and buildings, not while building or dismantling. `{use, text, ...}` or `{}`. World adds `by = id`. No `use` or `""` shows the text without a key. With `late` in it, a vehicle or a serpent within reach goes first, with `aside` as well also a machine under the crosshair, and what any other feature offers there. Whatever hangs on where you stand and not on where you look says both |
| `use(target)` | The use key on such a target. False: `PlayerUse.now` goes on as with any other. True: `released("use")` follows, so something can take holding it. Count the seconds in `step` and stop when the target is gone, see `features/fruit.gd` |
| `command(a)`, `released(a)` | For its key or button, by its name in `Pad.EXTRA`, see "A key for a feature" in `docs/architecture/keys.md`. `released` follows when it is let go or a window opens. `dropped(a)` comes instead when the controller is gone or the hand goes to the mouse. It calls `released` unless you say otherwise. `command("jump")` also comes while the body is not your own: on a friend's shoulder or `Player.bound` |
| `busy()` | True: the hands are this feature's. It gets `press()`, `release()` for the action `hit` (the left mouse button as the game comes) or the trigger and `guard(down)` for `guard` (the right one). What `press` or `guard` answer false to goes to sword, tools and building. Whoever took the button hears of the letting go, busy or not |
| `Player.tools.armful` | No method: the pose of both hands while they are full, else 0. `Player.hands()` is false then: no sword, tools, building or horn, what was held is put away and `busy()` should be true as well, so that one press empties them. Moving, the controller's run and windows go on, `Player.able()` asks for those |
| `pad_mode()`, `hint()` | While busy: the row of `Pad.MAP` the controller goes by, and the line at the bottom of the screen. `""` for the usual ones |
| `refusal()`, `refusal_card()` | While busy, every frame: why what you hold cannot go where you aim, for the plate under the crosshair (`HUD._no`, which does the same with `Player.builder.why` while you build), and a card of yours that the plate keeps off |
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
| `page()`, `draw_page(c)`, `page_size()` | `[id, title]` puts a button into the journal, which the pause menu opens. `hud.open(id)` opens the window whatever `page` says. `draw_page` starts with `w.hud.header(c, title)` and is also called once while loading |

## Gifts of a calling

**Gifts of a calling** (part `callings`) are asked where the number is used: `s.parts.callings.gift(p, what)` in a rule, `w.feature("callings").gift(what)` or `w.gift(what)` on the client. It gives the gift's number to who has it and what everybody else has to all others, so a rule needs no `if`. A new gift is a row `[its number, the usual one, its words]` in `Data.GIFTS`, its name at its step in one of `Data.CALLINGS`, the call where the number counts, on both sides if the player's machine shows or judges it, and a test in `tests/rules/callings.gd`.

## A body that is not its owner's

**A body that is not its owner's.** A feature may take the body for a while: `Player.pace` slows the walk, `bound` forbids running, fighting, building and rolling, `manner` is the pose instead of the chosen one, `guide(dt)` moves it instead of walking, `focus` is what the camera follows meanwhile. `unbind()` ends all of it, and falling, a wheel, a seat or a new hold do that by themselves. `flight.fling(v, from)` sends you head over heels and `came_down` says when the ground has you. What others look like is `EntView.over`, `[]` hides, and `claim` shows a lift before the host has heard of it.

## Adding one

**A feature with rules of its own**: a `Part` in `scripts/sim/parts/`, a row in `Sim.PARTS`, a `Feature` in `scripts/client/features/` and a row in `World.FEATURES`, see "Parts and features". Something it changes for the whole world: `Sim.mod`, see "Changing how the world runs" in `docs/architecture/world-changes.md`. A key: see `docs/architecture/keys.md`. A rule for the host: a row in `Data.RULES`, see "World rules" in `docs/architecture/rules.md`. Its keys go into the README with it. The new row in `Sim.PARTS` also keeps builds without the feature out of worlds that have it. A message or action that changes without a new part needs `Net.WIRE` raised by one, see "Same number, other build" in `docs/networking/joining.md`. Something worth telling: a call to `Sim.happen` and a row in the table of happenings in `docs/architecture/happenings.md`.

**Something of a feature that moves**: the part packs it for each player in `Part.swift`, at most 1200 bytes, 5 times a second, and only what is near them. `Feature.swift` gets the bytes, or never does: the line may lose a packet, so each must stand for itself and carry its own time. The beasts do (`native/src/herd.rs`): the host walks them, `NativeHerdView` plays them back. So do the servants of clay (`native/src/clay.rs`): their rules are in GDScript, `NativeFactory.way` finds their way round buildings, `NativeClayView` plays them back.

**Something that changes a person**: more room in the pack is `Part.pack_room`, asked by `Sim.pack_max` wherever something goes in. What the hud and `Guess` show comes from `World.pack_max`, which has to say the same. Running faster is `Feature.pace`, on their own machine only. **A place to find**: `Feature.marks`, for as long as it should stand in the picture.
