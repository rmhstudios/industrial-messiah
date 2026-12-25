# Art guide

The mood is a desert film shot in natural light: bleached days, long amber evenings, blue nights. Monuments are huge, plain and matte. People are small.

## Colour

Bone `#efe3cf`, umber ink `#0f0c09`, spice `#e8843c`, spice-eye blue `#6fb1ff`. Blue is rare and means *alive* or *powered by spice*. Greens and saturated reds belong to houses only.

## Form

- Brutalist mass: wide foot, tapering walls, one dark opening, deep ribs. No bolts-everywhere clutter
- Machines are heavy and low. Flying things are insects
- Worms are geology that moves: overlapping rings, lengthwise folds, a ring of baleen. No eyes
- Our own designs. Take scale, haze, weight and wear from the great desert films, never a shape, suit, vehicle or creature
- Dust settles on everything facing up. The surface shader does this, do not paint it

## Models

`tools/blender/models.py` builds every model from code with the helpers in `kit.py` (box, lathe, tube, cloth, ball). Units are metres, Z up, front is +Y. Material names (`concrete`, `hull`, `glow`, ...) map to game materials in `Mats.SLOTS`. Parts that move are separate objects made with `M.part(name, pivot)`.

```bash
python tools/blender/models.py worm_head worm_seg
```

Needs `pip install bpy numpy`.

`detail.py` holds what makes a building look built: `mass` (a leaning block of masonry with recessed openings), `plates` on a `Drum`, `Quad` or `Loft`, `slab`, `pipe`, `rail`, `ladder`, `cage`, `walk`. `sculpt.py` carves smooth bodies such as the statue from blended volumes. Keep a building between 5k and 30k triangles, the statue under 40k. Rails thinner than 6 cm across break up from afar.

## Movement

People have no recorded clips. `native/src/figures.rs` works out every pose from what the body is doing.

- **Feet first.** A foot stays where it was put down until its next step, legs are solved to reach it. Stride, rhythm and time in the air follow the speed. Standing people step when they turn or change stance. Never move a planted foot.
- **Two halves.** `walk` owns hips and legs, `upper` owns torso, arms and weapon. So every action works while walking, sideways and backwards. Only the actions in `whole` move all of the body.
- **Eyes lead.** `look` turns head and torso first, `yaw` turns the body.
- **Every change blends.** `Blend` keeps the motion of the old action and fades it. `quick` sets how fast: short for a cut, long for kneeling.
- **Legs start where they were.** A leap, a roll or a fall takes over the real pose of the legs, not the one planned for them.
- **Weight.** `squat` is how far the knees give: a landing pushes it, standing up again starts from it.
- **Nobody moves alike.** `habit` gives each person their own stride, swing and stoop. Use it for anything a crowd would do in step.
- **Two hands.** `second_hand` puts the left hand on the handle, so an action only has to pose the right one.
- **Prints, dust and sound** come from `landed`, the moment a foot comes down.

A new action is a number in `Figures`, a pose in `upper`, a line in `stance` (how low, how wide, which foot in front) and one in `quick`. Around knees, ankles, elbows and hips the models share vertices between two joints, see `export_figure` in `kit.py`. `tests/run.sh test_figures` checks sliding, jumps and sinking.

### Hands

On foot you see your own arms, with the tool that fits the job: sword, pan, rock pick, lamp and slate, drumstake. `Player.tool()` picks it, `Player.gesture()` plays the movement.

- **A tool changes out of sight.** `stow` lowers the hands, swaps at the bottom and raises them. Never swap a tool in view.
- **The act happens when the hand gets there.** A building appears as the lamp comes down, not on the click.
- **One set of poses.** Others see the same action from outside, so a new tool needs a carrying pose in `ready` and a look from both sides.
- A tool is part of the worker model in `tools/blender/people.py` (`TOOLS`). The shader hides all but the one in use.

### Cloth

Capes hang from the shoulders and collide with torso, arms, legs and ground. They are solved after the pose, in parallel, at half rate more than 10 m away. `tests/run.sh test_cape` checks that none goes through the body.

## Desert

The heights are rules: saves, physics and the network depend on them. Everything else about the desert is looks, in `shaders/sand.gdshader`, one function per thing.

- **At your feet** (`near_*`, to about 9 m) and **from there to the horizon** are separate, and blend between 4 and 9 m.
- **Ripples** are one grown pattern (`ripple.png`) in three sizes. Mip maps calm it with distance, so it neither shimmers nor needs a fade of its own.
- **`NativeTerrain.ground`** gives shading its normals, hollows, the height of a wall above the sand, and bare ground. It stays sharp where the mesh is coarse.
- **`NativeTerrain.sunlit`** knows when the sun reaches and leaves every spot. Beyond the shadow map this makes the long shadows, on every preset. Change it together with `Data.sun_dir`.
- **Sand never clings to a wall.** It lies on ledges and against the foot.
- **Haze** is brighter than the land and as bright as the sky above it. The global `haze` is that colour. If a far mountain stands out lighter than the sky, the two have drifted apart.
- **Stones, scrub, bones and blowing crests** come from `NativeTerrain.scatter`: the same for everyone, without collision.

`tools/shot.sh OUT 1600x900 desert` takes the tour.

## Interface

Instruments made of the world. No thinking machines, so nothing looks like a computer: no neon, no glass panes, no thin lines that draw themselves.

- **Three materials.** Cast iron carries (`UI.Plate`), sandstone carries letters that name something (title plates, ranks), copper and glass hold what flows. Corners are cut, sides lean like the bunkers, sand lies on upper rims.
- **Light is amber and means a figure that matters**: the counter, money, a lamp on a machine that runs. Everything else is bone on iron.
- **Water is water.** It stands in a glass tube. Spice is glowing grain in a hopper. The worm is a needle on a strip of paper. Health is a tally of blocks. See `UI.Gauge`.
- **Plates hang from the edges**, never float. News comes down from behind the lintel at the top. The middle of the view stays free. While a window is open the plates step aside.
- **A window is the front of a machine** (`UI.frame()`): title stamped in stone beside a pilot lamp, the workings in a sunk screen.
- **Letters.** Saira for reading, broad Saira for figures, Saira Stencil for what is stamped. Nothing under 13. Letters straight on the desert always have a dark edge, bright sand swallows them otherwise.
- **Everything holds still** unless its value moves. Shaders move water, needle and grain (`shaders/gauge.gdshader`), scripts only pass new values. Plates (`plate.gdshader`) are one quad each and read one small texture. Buttons and cards are `UI.box`, one mesh each and sharp at every size.
- Sounds are small wooden ticks, never beeps.

`tools/shot.sh OUT 1600x900 ui` shows every situation and every window. `EXTRA="--hud x --only main,map --bg OUT/x.png"` takes a few of them over a picture, which is much quicker.

### Words on screen

Most things need no explanation. Add words only when a player would otherwise get something wrong or miss it.

- **No eyebrows.** Do not put a small label above a title, a card or a line of text. `UI.caps` is for naming a group in a list, or a number that means nothing alone. Each use is listed in `HEADINGS` in `tools/lint_text.py`.
- **Do not restate.** If the name, icon, value or control already says it, leave the description `""`. This goes for buildings, technologies, settings, windows, tooltips and placeholders.
- **Do explain what cannot be guessed:** rates, limits, costs, side effects, where something must stand, what else it needs, and jargon such as SDFGI.
- **Put units on the value** ("260 m"), not in a sentence below it.
- **Prefer a control to an instruction.** The map has a *Charters* button, not a line that says where charters are.
- **Say it once.** A window does not repeat the tooltip. If only part of a description is useful there, set `panel` next to `desc` in `data.gd`.
- **Tutorial goals, warnings, empty states and errors stay.** They say what to do next. Keep them to one short sentence.
- **A joke or a line of lore is fine** in ranks, deeds and research, as long as it is not posing as an explanation.

| Element | Redundant | Better |
|---|---|---|
| Storage silos (research) | More room in your stores. | *(empty)* |
| Bulwark | Raiders have to cut through it. | *(empty)* |
| View distance | Metres. | *(empty, the value reads "1600 m")* |
| Dart turret | Shoots raiders. Shields stop half the damage. | Shields stop half the damage. |
| Spice derrick | | Drains the spice under it, 36 a minute. Hums, and worms can hear it. *(keep)* |

## Stonework on player-built rooms

Rooms get parapets (`crest`), splayed feet (`talus`) and buttresses (`bastion`) by themselves, wherever a roof ends. `Factory.stonework` decides where, `BuildView._trims` draws it. It is only looks: no cost, no health, no collision. A new wall piece needs nothing extra.
