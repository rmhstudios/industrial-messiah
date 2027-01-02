# Rendering

Forward+ on Vulkan (Metal on Mac). `SkyView` sets light and haze, all other code reads it.

## The painter

`shaders/post.gdshader`, a full-screen pass after everything else: strokes along the shapes, thin plum lines from depth and normals, softened colour, paper. *Painting* in the settings scales it. *Paint texture* says where the patterned part comes from: dabs, relief, canvas and chalk.

- **Off:** nowhere. Colours and lines stay. The normal choice on every preset: strokes on everything are a restless picture
- **Screen:** this pass lays it over the whole picture. Whatever hides behind a stroke need not be drawn finely
- **World:** the pass leaves it out, and surface shaders show strokes of their own, as strong as the global `strokes` says (0 to 1, set in `Settings.apply`).

**The picture holds still.** Players got headaches from it. While nothing moves, no pixel changes: the pen has one even line with no wobble, there is no film grain that changes from picture to picture, and no drawing changes in steps of its own. Far things are only a few pixels wide, so there anything of that kind flips whole houses on and off. Judge a change to `ink.gdshader` or `post.gdshader` with `--shot clear --still 8 --walk 8`, never by one picture. `test_calm` keeps the clock out of both.

**With *Screen*, dabs still keep to the world.** `Daubs` (`scripts/client/daubs.gd`, `shaders/daubs.glsl`) remembers for every dab the place in the world it was set down on, and says each picture where that is seen now. So strokes stay on the ground, a wall or a passing harvester while you walk, and near ones go by faster than far ones.

- Dabs keep their size on the screen. Where they drift apart a new one grows in between, where two share a tile the younger shrinks away
- What moves by itself takes its dabs along, by the motion the engine notes for upscaling. The sky only turns
- A dab whose place is hidden by now lets go. Depth is compared with everything around the place, or waving grass would shake them all off
- It runs right after the world is drawn, before `post.gdshader`, on whatever camera is looked through (`World.drift` puts it there, for *Screen* only). Without it (the mirror) dabs lie on a grid that turns with the view
- Nothing else in the painter may be fixed to the screen: specks belong to a dab (`grit`), only the rim and the finest noise are the lens

**Strokes on the world.** `shaders/strokes.gdshaderinc`, for when `paint` in the finish is 0: solid things, ground, cliffs, sky, pilgrims and bark carry the dabs themselves. The global `strokes` (0 off, 1 full) switches it, one question per pixel when off. Everything comes from `assets/textures/strokes.png`: tone and warmth of each dab colour the surface, the slope of its bristles goes into the normal, so the sun lights them.

- **Where a dab lies** is worked out from the thing as it was made (`op` in `surf.gdshaderinc`), so paint stays on a limb that moves. The ground takes metres of the world, the sky a ball round the viewer seen from three sides, which has no seam and no pole. Never use the place on the screen.
- **How large it is** follows the distance over `PROJECTION_MATRIX[1][1]`, not the pixels, so render scale does not change the picture. Sizes are powers of two, and where one gives way to the next each dab comes in on its own. Every size has its own offset, or the change would look like a zoom. The lens counts as it is at rest: speed and blows widen the view for a moment, and `World.lens` takes that out again (`strokes_lens`), or dabs would change all over the picture with every sprint. The sky gets the same lens, so its dabs are as large as those on the ground at any field of view.
- **What holds back:** white things take less tone, or they look dirty. People get dabs half as large, faces and hands a quarter of the strength (`keen`). `ROUGHNESS` stays as it is, it tells the pen what grows. The slope in the picture ends at a value that the pen does not take for a fold: whoever raises `rise` looks at the outlines.

## Ground

`shaders/sand.gdshader`. Meadow colours, manna tint and depletion from a 256 x 256 map. Footprints, tracks and craters come from `NativeSand`: a wrapping height window around the camera. Red is depth, green is loose ground that catches light. Prints fill in with wind, faster in storms.

## Plants, leaves, water

See "Garden" in `docs/ART_GUIDE.md`. All movement is in the vertex shaders. The processor only moves loose leaves and the water near the viewer. For that see "Moving water" there: a shallow water simulation in Rust, 320 x 320 cells of 12.5 cm, read by the shaders as one small texture.

**Thick grass, flowers and full trees stand around `World.middle()`**, not around the camera: from behind that is you. The shaders read it as the global `middle`. A change from your own eyes to the view from behind therefore plants nothing anew. `PlayerView.zoom` lets the camera go 60 m off, `Garden.BACK` allows for that.

## Levels of detail

**Nothing is swapped for something else, and nothing shrinks away to make room for it.** A tree used to be 30,000 triangles up close and a ball on a stick from 16 to 100 m on, and where one gave way to the other both changed their size before your eyes.

- **Trees lose leaves, one at a time.** Every leaf has a rank. The vertex shader (`levels.gdshaderinc`) works out from the distance of each tree to the camera how many of them it shows, and makes those that stay larger, so that the crown is as full as before. At twice the distance it is a quarter of them: as many on each spot of the picture as up close. At any moment a few are on their way out, each a pixel or two in size.
- **Meshes only save work.** `native/src/levels.rs` gives the leaves their ranks, spread evenly and from the outside in, and makes eight meshes that hold fewer and fewer. A field of trees gets the plainest one that still holds everything its nearest tree shows (`NativeGarden.step`), so going from one to the next changes no pixel. Leaves become two triangles instead of four, bark and the body of a cypress lose corners below the size of a pixel.
- **Three layers of fields** (`Garden.LAYERS`, `NEXT`), small ones close by, draw the same trees. Which of them draws a tree is decided by its distance alone, and it looks the same in each.
- **Flowers and tufts of grass do the same**, flowers by the head with all that hangs on it, tufts by the blade. What stays gets wider and no taller. Numbers for each kind: `Levels.KINDS`.
- **Where plants end altogether**, each goes at a distance of its own (`shown` in `levels.gdshaderinc`), so that no ring of them comes or goes round whoever walks.
- **`Levels.reach`** says how much further than usual all this happens: *Model detail* (its root, so that low settings keep their trees), a long lens, a tall picture.
- The plain shapes (`olivefar` and so on) only cast shadows.
- **Where there are two models, the plain one waits until nobody can tell them apart** (`NAME_far`: forts, camps, keeps, diggings, captains, serpents), about 300 m. Give its metres to `Levels.between` or ask `Levels.plain`: both go along with the lens, so nobody sees it through a spyglass.
- **People** have five meshes, each used from where it is a pixel and a half off (`Figures.PLAIN`, `UNTIL`).
- **The ground** is changed chunk by chunk from where the surface would be three pixels off at most. `NativeTerrain.relief` measures that, so cliffs stay whole for far longer than meadows.
- **Stones** lie in the order of their size, and the small ones are left out first (`TerrainView._stones`).

`tools/levels.sh OUT.png olive,cypress 60,120,300` lays plants out at each distance, above with every leaf and below as the game draws them, and says how much differs. For something with a `_far` model, `forts/pison_wall`, it shows that one below: look there before you choose a distance. `tools/shot.sh OUT 960x540 levels` with `EXTRA="--trees olive --dists 200,60"` shows one in the garden. `test_levels_of_plants` walks about and asks whether a mesh ever lacks something.

## The time of year

The global `season` holds a weight for spring, summer, autumn and winter. All zero draws the garden as it always was. `World.season_look` sets it, and with it the sky and sun (`SkyView.season`), the falling leaves (`NativeLeaves.season`), petals and flakes in the air, and what rays bounce off the ground (not on a Mac). Shaders include `season.gdshaderinc`, ask `year_at(x)`, which is zero in the caverns, and leave everything alone without a season. Snow lies in `sand.gdshader` on what is flat, above the water, thinner where people walked and where manna lies. `--shot seasons` shows all of it.

## Under water

`Depths` (`scripts/client/depths.gd`) asks one thing: does the camera lie lower than `garden.level`, and the land lower than the camera? So lakes, rivers, the flood and every kind of camera are covered, a dug gallery is not, and nobody has to report going in or out. Everything else hangs on its `under`, 0 to 1 in 0.12 s. At 0 it draws, plays and sets nothing.

- **The haze is the fog of the engine.** Open water is one flat sheet that nobody sees through, so whatever is visible from below is in the water, and no pixel has to ask on which side it lies. `SkyView.sink` mixes it over the air of the moment and gives that back exactly. Rays and the pen know fog already.
- **The surface from below** is a second sheet, `under.gdshader`, drawn only while the eye is under: the sky in a round window straight above, a dark mirror outside. It shares its strokes with `river.gdshader` through `current.gdshaderinc`. Its normal points up, or ray tracing would light it as a ceiling.
- **Shaders read the global `sunk`** (how far, height of the surface, light coming down): the net of light on the bed in `sand.gdshader`, no streaks of rain, specks instead of dust. The shafts of light are in `post.gdshader`, so without post-processing they are missing. The haze is not.
- **Who is below, seen from above**, is a shade painted by `river.gdshader` (`diver`, up to 16 people), because the water itself is opaque.
- **The parted river** is a hole and a ring. The plane of the river gets a rectangular hole, eight triangles made anew while it opens (`WonderView._cut`), so `river.gdshader` discards nothing. Round it stands one mesh, made once for the whole road: `heap.gdshader` pushes its two sides apart, heaps them up over the surface and lets strokes run up them. `cloud.gdshader` draws the pillar of cloud, 64 puffs in one MultiMesh with real shadows. A puff draws back from a camera that comes near.
- **Sound**: a low-pass on the buses *Effects* and *Music*, switched off, not just opened, while nobody is under. *Voice* has none. `Sfx.leave` opens them in any case.

`tools/shot.sh OUT 960x540 depths` shows all of it, `EXTRA="--only day,up"` some. Tests: `tests/view/depths.gd`.

## Surfaces

`shaders/surf.gdshaderinc` draws every solid thing from two textures per material: `NAME` holds brightness and roughness, `NAME_n` the slope in two directions. `tools/art/textures.py` builds them.

- **Two channels per map, never four.** Graphics memory keeps pairs of unrelated channels well (BC5, EAC). Four in one map (BC3, BC7) come out in blocks of 4 x 4 texels, and that reads as low resolution whatever the size. The one exception is `strokes.png`: it stays uncompressed (5.6 MB), because one read has to do for all four. Of a pair, blue must be 0 and *Channel Pack* set to *Optimized*, that is how the importer recognises a pair.
- **Rows are stored bottom up.** The shaders use height as v, so this keeps the picture upright and its slopes right on a wall. A map stored the usual way lights bumps from the side and dents from above, and reads as mush.
- **Two layers.** The texture, then the same one 5.7 times finer where the camera runs out of texels. `sand.gdshader` does this for cliffs and ground.
- **No two alike.** Every instance shifts its texture by its number, and `macro` lays broad patches over it.
- **Joints** (`seams`, `joint`) are drawn, not modelled: tie holes with streaks on concrete, rivets on plate. Their width is measured along the surface, so they stay sharp on curves.
- Shade and wear are baked per vertex. The texture breaks them up, so they do not look like airbrush.

`tools/look.sh OUT.png @concrete @metal` shows materials on a wall, a ball and a drum.

## When something blinks or turns black

`tests/blink.sh OUT hub faces works` plays a scene frame by frame, counts broken pixels (`tests/sick.gd`) and marks every spot that goes dark and comes back in `OUT/<scene>_blinks.png`. Scenes are in `BLINK` in `staging/scenes/measuring.gd`. `EXTRA="--set-post 0.0 --ink"` shows the outlines without the paint, `--set-rt 1` to `3` traces, `--set-rt 7` and `9` show directions and sunlight, `--day 1` runs through a day.

What it has found so far, and the rules that follow:

- **Outlines read whole pixels.** `ink.gdshader` compares depths. `snap` puts every sample in the middle of a pixel, `lean` is how the surface itself falls away. Without them a floor or wall seen at a low angle is one long edge and turns black
- **`pow` needs a base of at least 0, `normalize` a length above 0.** `1 - abs(dot(NORMAL, VIEW))` may round to just below 0. Use `max(..., 0.0)`, and `unit` in `surf.gdshaderinc`. On Apple chips the result is not a number, and one such pixel becomes a black dab
- **The paint and the tracer's memory refuse broken pixels** with `bad`, which reads the bits. `isnan` may be optimized away
- **Do not turn `NORMAL` round on back faces.** With `cull_disabled` the engine has done so already. Only a direction worked out in the fragment part itself needs it
- **The light glides.** `SkyView._light` runs every frame, the colours of the sky in steps. The clock is drawn towards the server's, and only jumps when it is off by more than half a minute
- **What turns or sways is not traced against itself.** In the tracer it stands still, in the layer `MOV`, which rays only see from 70 cm on. Beasts have a layer of their own, `LOW`, which a ray from a drawn surface to the sun sees from 25 cm on. So the lamb throws a shadow on the grass, and fox, hare, dove and raven, who hardly rise above it, still next to none. The copy of one that lies is let down with it. Frogs, locusts, bitter wood and the flames of lampstands are in no layer: rays do not see them, and with rays they throw no shadow. A frog is 35 cm high, so even in `LOW` almost nothing of it would

## Where to read on

| Read | When |
|---|---|
| [rendering/ray-tracing.md](rendering/ray-tracing.md) | Traced light, on Vulkan and on a Mac |
| [rendering/mac-builds.md](rendering/mac-builds.md) | How CI builds for the Mac and compiles its shaders |
| [rendering/frames.md](rendering/frames.md) | Upscaling, frame generation, latency |
