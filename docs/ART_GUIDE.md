# Art guide

Paradise, painted in oil by a gentle hand, with a factory growing in it. Bright pastel, soft shade, thin tinted lines. It should feel like a dream you do not want to wake from. Only the wrath is dark: ink, bone and blood red.

## Colour

Cream paper `#fffaf0`, plum ink `#3a2349`, coral `#ff8371`, gold, lilac, leaf green, sky. `Mats` holds the colours of every material.

- **Nothing is black** and no line is: lines are plum, thin, and thinner still far away.
- **Things must stand out.** Neighbours differ in lightness first, then in hue. Grass steps back behind what stands on it.
- **Red with black means wrath**, nothing else.

**Colour that tells things apart** (can or cannot, free or held, which house, enough or too little) is never written down where it is used: it comes from `Hues` (`scripts/client/hues.gd`), which holds the usual set and those for colour-blind eyes. Cloth of a house is dyed with `Hues.dye` and a ghost lit with `Hues.ghost`, so that both follow the setting. Whatever colour alone would say gets a pattern, shape or sign while *Patterns* is on (`Hues.fill`, `ring`, `pip`, `lack`).

## Form

- Read the shape as a black cut-out first. Detail comes last
- Everything a crew builds grows or was written of: a wind mill is a flower, a granary a pomegranate, a generator the bush that is not consumed. Pick the image first, then make it work: something on it has to turn, rise, drip or burn while it runs
- White marble, gold and stem green on a coral kerb. Lilac and coral cloth for what moves in the wind
- What must turn or flicker is made of materials that `surf.gdshader` paints. Leaves and bark (`LEAF` in mats.gd) cannot: use `stem` and `leather` there
- Creatures follow scripture, not zoology: wheels within wheels full of eyes, six wings, a serpent with one plain eye
- **No mouths, on anything hostile.** Soldiers have no eyes either: shadows in the shape of knights
- The messiah is gentle, thin and calm, in a scholar's wrap. Never comic
- Our own designs. Nothing from desert novels or films

## The painter

`shaders/post.gdshader` softens the colours and adds plum lines. It is the look of the game, so judge everything through it. *Painting* in the settings sets its strength. *Paint texture* sets where strokes come from: with *World* surfaces show their own, with *Screen* the painter lays strokes and canvas over the whole picture, with *Off* there are none. Colours and lines always stay. *Off* is what everybody starts with. **Calm before pretty:** the picture gave players headaches, so surfaces are plain, edges are clear and unbroken, and nothing blinks, twinkles or is drawn anew unless it means something. *Wiggling outlines* is there for who wants it.

- Fine texture is wasted: with *Screen* a stroke swallows it. Put the work into colour and silhouette.
- It holds bright greens back a little. Do not make up for that in a material.

## Models

`tools/blender/eden.py` builds plants, creatures and most machines, `farm.py` what a crew sows, keeps and eats at, `models.py` the rest, all from code with the helpers in `kit.py` (box, lathe, tube, cloth, ball). Units are metres, Z up, front is +Y. Material names (`concrete`, `hull`, `glow`, ...) map to game materials in `Mats.SLOTS`. Parts that move are separate objects made with `M.part(name, pivot)`.

```bash
python tools/blender/eden.py serpent_head serpent_seg
```

Needs `pip install bpy numpy`.

`detail.py` holds what makes a building look built: `mass` (a leaning block of masonry with recessed openings), `plates` on a `Drum`, `Quad` or `Loft`, `slab`, `pipe`, `rail`, `ladder`, `cage`, `walk`. `sculpt.py` carves smooth bodies such as the statue from blended volumes. Keep a building between 5k and 30k triangles, the statue under 40k, the Tower of Babel under 50k. Rails thinner than 6 cm across break up from afar.

### Machines are creatures, plants and small buildings

Nothing in the garden looks like a factory. Names on screen follow the shape, keys in `Data` and file names keep the old word.

| Key | Shape | Name |
|---|---|---|
| `belt1` `belt2` `belt3` | marble channel on arches, goods float on lily leaves, waves like arrowheads show the way (Genesis 2:10) | Stream |
| `track` `beacon` `stop` | two rails of gold on sleepers of marble in the grass, a lamp of fire on a slender post, a marble hall with a striped awning | Golden track, Signal lamp, Chariot stop |
| `cord` | a white bough on loose stones that forks like a lyre, a golden ring between its arms, scarlet wound about its stem (Joshua 2:18). The cords themselves are `shaders/cord.gdshader`: never thinner than a stroke, so one follows them across a field | Scarlet cord |
| `chariot` | an open car of gold with wings for sides, drawn by two horses of fire (2 Kings 2:11). Its carts are white boats | Chariot of fire |
| `harvester` | ladybird, a reel of petals in front, lilies for chimneys | Manna harvester |
| `behemoth` | tortoise with a garden on its shell (Job 40:15). A deck in the garden, a stair down over its tail, and from its last step a ladder of marble rungs between two vines where the ground falls away (`ladder`, one rung) | Behemoth |
| `leviathan` | whale with stars on its back, riding on two waves (Job 41:1) | Leviathan |
| `dove` | a silver dove of linen over ribs of pale wood, every flight feather edged in gold, a leaf of olive in its beak (Psalm 68:13, Genesis 8:11). One saddle | Silver dove |
| `eagle` | layers of feathers in five pastels over gilt spars, white head, hooked beak kept shut, claws that close round a person (Ezekiel 17:3). Two saddles | Great eagle |
| `nest` | a bowl of woven boughs in a ring of marble full of small windows, a tower for the doves (Isaiah 60:8) | Nest |
| `garage` `airfield` `study` `workshop` | the ark, a flower to land on, an open scroll, the carpenter's shop | Ark, Landing flower, Scriptorium, Carpenter's shop |
| `seller` | five steps of arches, on them a shaft of brick with one ramp round it, 290 m up into a cloud of its own with golden light in it (Genesis 11:4). Baskets of light go up through the middle while it sells. The cloud hangs above the 260 m to which people fly, so nobody sees an end. It is the part `cloud`: it gathers up there while the tower rises, and throws no shadow. `--shot tower` | Tower of Babel |
| `temple` | the house of Solomon in seven pieces, `temple1` to `temple7`, that are drawn over each other, and `temple_works1` to `temple_works7`, the scaffolding of each (1 Kings 6 and 7). Marble with cedar and gold, its porch in lilac, brass in `copper`. `temple` is the staked-out site with the desk. All from `tools/blender/temple.py`, whose numbers on top say where doors and floors are | Temple of Solomon |
| `tent` | two short poles, a ridge that sags, bone linen with one blue hem, a flap tied back, a mat and a rolled blanket (Genesis 12:8). Never the goat hair of the houses' camps. All of it is in `Data.SOFT` | Tent |
| `field` `vineyard` | six ridges of wheat in a frame of loose stones with a runnel of water before them; three rows of vines on wires between posts of marble, grapes under the leaves and in baskets. The part `crop` is as high as it has grown | Wheat field, Vineyard |
| `hive` `fold` | three hives of coiled straw on a bench of marble among lavender, honey running over a lip of gold into a jar, and the part `bees`, big enough to be counted from 10 m; a yard of dry stone, its gate ajar, a roof of straw and five sheep | Beehives, Sheepfold |
| `bakehouse` | a white room under a dome of coral, an oven like a beehive whose fire sinks without work, and a press whose beam goes round over the grapes | House of bread |
| `jacob` `ladder_head` | a dais of three round steps and on it a ladder of pale wood, marble and gold, 60 m up into the light (Genesis 28:12), with lights going up and down it; its upper end between two posts under an arch of lilies. The model `ladder` is the Behemoth's | Jacob's ladder |
| `pot` `rod` | a round pot of gold with a wide mouth (Hebrews 9:4); a rod of twisted brass, three horns curled about a crystal that shines after a bolt (Numbers 21:9) | Golden pot, Brazen rod |
| `table` | linen on marble for eight, cushions, candles at the corners, a fig tree at each end (Psalm 23:5). All that is eaten is the part `dishes`, there only while a feast lasts | Feast table |
| `grove` `thorn` | three young olives in a ring of loose stones, with a water jar and the straw hive of the bees; briars with pale spikes and thistles from bank to bank (Genesis 3:18) | Olive grove, Thorns |
| `law` | two round-headed tables of marble with a gilt rim, as tall as a man, on a step in a small paved court. Beside them the pot of manna, the rod that budded (Hebrews 9:4) and an old olive. The game writes on their fronts, so these stay bare between 0.45 and 1.95 m | Tables of stone |
| `lampstand` | a shaft of gold and six branches out of its sides, cups like almond blossoms, on each a flame at one height, on a foot of coral (Exodus 25:31). It burns while there is power, by day too | Lampstand |
| `scroll_jar` `scroll_jar_open` | a tall jar of clay as in the caves by the Salt Sea, a bowl for a lid sealed with pitch and cord, a broad band of gold between scarlet so that it is known from afar, tilted in a heap of earth and stones. Open: the lid leans on it, linen hangs out of the dark mouth. From `tools/blender/scrolls.py` | Sealed jar |
| `treasury` | a face hewn in a mound of boulders, two pillars with lily work, a lintel with pomegranates (1 Kings 7), a lit room of gold behind a millstone. The millstone is the part `stone`, radius 1.42 m, and rolls 2.3 m to +x | Treasury |
| `trophy_manna` | a golden pot with two handles on a table of acacia with its staves, the lid resting on manna heaped over the rim (Exodus 16:33) | The golden pot of manna |
| `frog` `locust` `bitterwood` | round and pleased with itself, eyes of gold on top of its head, no mouth; a sliver of gold with two pairs of wings; a crooked branch with a few leaves left on it | Frogs, Locusts, Bitter wood |

- The open eyes of whoever is holy (the main character, angels, watchers) are white all over, without iris or pupil, and light goes out from them: material `holy`, and around it a shell of `gleam` that only adds light. On a face keep it soft enough to see the lids. Large eyes get a thin `gild` rim. The statue sleeps, soldiers have no eyes, the serpent keeps its gold eye with a slit, machines that are creatures have gold ones, the beasts of the field plain dark ones with a point of light.
- Nothing at home is as red as the forbidden fruit (`rind`), so keep that red for it. Its light (`ripe.gdshader`) lies behind it like a gold rim up close, is a red star with a gold heart from 13 m on and stands over the crown from 45 m on, where no roof hides it.
- Layers of cloth are pressed under each other with `tuck` in `people.py`. Without it linen shows through wool.
- `tools/shot.sh OUT 1280x720 works` with `EXTRA="--near shrine:1.0,veins:1.6 --count 1"` pictures buildings and what lies in the land: `veins`, `rock1` to `rock3`, `ribs`, `stones`, `rubble`.
- A pattern on the ground must not be turned by a direction that changes from place to place: far from the middle of the map it shears. `river.gdshader` blends sixteen fixed directions.
- Large bodies wear plain pastels (`sail`, `white`, `peach`, `sea`, `stem`) with thin `gild` rims. `hull` and `armour` carry rivets, so keep them for small parts.
- Leaves on anything that drives need `leafcrown` or `blossom`. `leaf` bends away from vehicles like grass does. On a giant itself use `bough` or `boughrose`: every other tree folds up before one, also those on its own back.
- The two birds are built with their wings spread. Hinges: `armL/R` at the shoulder, `handL/R` at the wrist, `head`, `tail`, `legs`. An arm first swings back in the plane of the wing, then turns up or down about the body: the other way round a folded wing goes through the rider. All feathers are `quill` in `eden.py`, closed and a little thick, so none vanishes edge on. After moving a hinge look at `stand` and `dive` in `tools/look.sh`.
- Twigs, straw and the like need a smooth body of their own colour behind them. Alone they sparkle from afar.
- Cabins are built by `models.cab_*` and dressed by `eden.dressed`, which swaps materials. The parts that move keep their names.

### Tiers

A building of a higher tier keeps its body, its room and its shape to walk against. What it gains is a model of its own drawn over it, `trim_<key>_<tier>.glb`, and it has to tell the tier from 30 m.

| Tier | What it wears |
|---|---|
| II | bands of polished bronze (`bronze`) and a small white lamp |
| III | gold at the edges (`gilt`) and blossoms (`rose`, `bloom2`, `bloom3`) |
| IV | gold, blossoms, four lamps and a ring of light over it that slowly swells and fades |
| Watching eye and great bow that see far | a long white sighting tube, plumes, lamps of white-blue (`glowblue`) |
| Watching eye and great bow that are fierce | thorns (`thorn`), spikes of gold, lamps of ember (`ember`) |

`tools/blender/trims.py [key ...]` builds them from the building's own model, so that bands lie on its body. A part named `lamp` shines and a part named `light` breathes, a part named like a moving part of the building moves with it. These materials are painted without edge wear, which washes thin bands out. A trim is about 600 triangles and never over 900: blossoms few and large, rings of few corners. A ghost of a higher tier wears it too (`_dress` in `features/trowel.gd`). `tools/shot.sh OUT 1600x900 tiers` lines all of them up.

### The beasts of the field

`beast_lamb` and seven more in `eden.py`: toys somebody carved with care. Big soft shapes, thin legs, eyes like buttons, no mouths, nothing black. Each has one thing by which it is known 20 m away: curls, boughs, a tail as long as the rest, ears, a fan, a beak, a long face with long ears, a sunflower. Put that into the outline before anything else.

- All are one part `body`, so a kind is one MultiMesh. What moves in it is a piece of its own, begun with `Beast.rig`: 30 trunk, 31 to 34 legs, 35 neck, 39 head, 36 tail, 37 and 38 wings, odd is left. `beast()` in `surf.gdshaderinc` (case 32 of `clockwork`) turns them.
- Pieces overlap instead of being sewn together. A thigh is a flat egg inside the flank (`Beast.legs`), so nothing opens at the hip and no joint shows.
- Every neck points along `UP_`. The shader knows from that where the head sits and how far it has to go down to the grass.
- At night a coat keeps a little of its colour by itself (`moon` in `surf.gdshaderinc`, set in `Mats`): the lion among white lambs is the picture of this feature. It must not glow.
- Fox, hare, dove and raven do not graze in beds of lilies (`garden::bed`), for nobody would see them there.
- Length and place of the legs stand in `BUILD` in `native/src/herd.rs` too. They decide how fast a leg goes for the way that is covered. Change both or feet slide.
- Coats are `fawn`, `russet`, `dusk`, `tawny`, `ash`, and `band` for white. Colours lie on the body as thin second skins cut from the same shape (`smax(body - 0.004, where)`), not as paint.
- `tools/look.sh OUT.png beast_hart:90:5:1:walk25` shows one in a pose: `stand`, `graze`, `walk`, `run`, `lie`, `fly`, with how many hundredths of the step have gone. `tools/shot.sh OUT 1600x900 beasts beasts_night naming` shows them outside, `EXTRA="--only slope,steps,far,lawn"` on a hill, in six moments of one step, and from 20 m among flowers and on open grass.

## Movement

Poses change as often as the picture. *Drawn movement* in the settings puts them **on twos**, twelve times a second as in an animated film, while the camera and the body's path stay smooth. It is off by default: players took it for a low frame rate. So do not step new movement by `floor(TIME * 12.0)` either. Never put the camera, the ground under a foot or your own aim on twos.

People have no recorded clips. `native/src/figures.rs` works out every pose from what the body is doing.

- **Feet first.** A foot stays where it was put down until its next step, legs are solved to reach it. Stride, rhythm and time in the air follow the speed. Standing people step when they turn or change stance. Never move a planted foot.
- **Two halves.** `walk` owns hips and legs, `upper` owns torso, arms and weapon. So every action works while walking, sideways and backwards. Only the actions in `whole` move all of the body.
- **Eyes lead.** `look` turns head and torso first, `yaw` turns the body.
- **Every change blends.** `Blend` keeps the motion of the old action and fades it. `quick` sets how fast: short for a cut, long for kneeling.
- **Legs start where they were.** A leap, a dash or a fall takes over the real pose of the legs, not the one planned for them.
- **Weight.** `squat` is how far the knees give: a landing pushes it, standing up again starts from it.
- **Nobody moves alike.** `habit` gives each person their own stride, swing and stoop. Use it for anything a crowd would do in step.
- **Two hands.** `second_hand` puts the left hand on the handle, so an action only has to pose the right one.
- **Swords are drawn, not swung.** `strokes.rs` holds the path of every blow as keys: where the hilt is and where the blade points. The hilt sits in the hollow of the fist (`PALM`), and the arm follows the sword. Every blow has a path of its own in first person (`_VIEW`), so that arms never cover the view and the blade never leaves the picture. `test_blade_in_view` measures it.
- **Time is part of a blow.** `tempo.rs`: the world stops for a blink on a hit, crawls, then rushes on. Only near you, never for others.
- **Prints, dust and sound** come from `landed`, the moment a foot comes down.
- **Carrying takes four actions.** `CARRY` (19) holds somebody over the shoulder, `CARRIED` (20) hangs there and kicks when `restart` is called, `TUMBLE` (21) is head over heels, `FLOAT` (22) lies on the water. `CARRIED` folds in the hips as much as in the waist, else the robe tears open at the back.

- **Swift feet have their own.** All of them go by the way the body really moves, so give them the true position every frame.
  - `DODGE` (7) is a dash, upright: the body leans into the way, one leg is driven out, the other trails, and the feet skim the ground. The hips keep facing where they look. In the air the legs are tucked.
  - `SLIDE` (27) lies on one hip, on the side of the hill, and tilts with the ground. It serves for steep slopes too.
  - `WALL_L` (28) and `WALL_R` (29) have the wall at that hand. The feet are planted on it.
  - `VAULT` (30) has the hands on the edge and the knees drawn up. It lasts 0.25 to 0.45 s, as high as the edge is.
  - `HANG` (31) holds a cord 2.25 m above the feet with both hands. The tool is put away.
  - `CLIMB` (25) goes hand over hand on a ladder and on walls, a rung for every 0.4 m up, down or aside. The tool is put away.
  - `SWIM` (26) lies along its way, head first up, down and level, and hangs from the neck, so that the eye stays steady. Beyond 6 m/s it glides with the arms at the sides.
- **A blow does not end a slide.** Whoever strikes, blocks or aims while sliding or on a wall sends that action, and `goes_on` keeps hips and legs where they were for as long as the body moves like it.
- **`meet` is a hint.** After `put` it says how far the wall is, how high the edge or how deep the water over the feet. Without it a cliff is found, any other wall is 0.42 m away, the edge is guessed from how fast they rise, and the surface is where the swimmer was highest.

All numbers from 0 to 31 are given away, and `anim & 31` has no more. What is new has to share one, as swimming and diving do: it tells the difference by how the body moves. An action is a number in `Figures`, a pose in `upper`, a line in `stance` (how low, how wide, which foot in front) and one in `quick`. Around knees, ankles, elbows and hips the models share vertices between two joints, see `export_figure` in `kit.py`. `tests/run.sh test_figures test_swift_poses` checks sliding, jumps and sinking. `tools/strip.sh` draws one movement as a strip, or several in a row: `run+slide:0.8+run`.

### The multitude

240 pilgrims cannot each have legs that are solved. Their twelve movements are baked from those of everybody else (`NativeFigures.bake`): 24 drawings each, 16 joints, in one texture that `crowd.gdshader` reads. Their body (`pilgrim` in `people.py`) has 900 corners at most and the joints of all people. From about 12 m on they are drawn as `pilgrim_far`, with a third of the triangles, and `pilgrim_shade` casts their shadows. Whoever changes the robe or the arms of one changes all three. The shader lets the robe hang and lie on the ground, whatever the knees do under it.

- **No sliding.** A clip of walking goes as far as `WAY` in `crowd.rs` says. So they are drawn at one length and width and only differ in height.
- **No two alike side by side.** Twelve robes from the colours of the game, five cloths for the head, their own shade and skin.
- **A new movement:** one more in `bake` in `figures.rs`, its number at the same place in `crowd.rs`, and what sets it off in `act_of`. The texture has 24 rows for each, so its height in `Mats.slot` grows. `tests/run.sh test_crowd_clips` checks that it runs in a circle.

### In your own view

Through your own eyes you see what you hold and never your hands, arms or sleeves, on foot and in the cabs. `surf.gdshaderinc` drops them within half a metre of the eye. A weapon of the armoury is the exception: its forearms and hands are drawn, the sleeve lying close about the forearm and beginning short of the elbow, and nothing of an arm nearer to the eye than about 0.37 m (`surf.gdshaderinc`, whatever the raiment). No sleeve may take more than about a tenth of the picture. Climbing is the other exception: both forearms reach up in front of you, or there would be nothing but rock, and the head leans back to see them (`eyes` under `CLIMB` in `figures.rs`, `Player._camera`). Both hands of a two-handed weapon are on the haft: through your own eyes the left one holds ahead of the right. A heavy blow keeps the head or the blade in the lower part of the picture. At rest it stands in the lower right with its end just below and right of the crosshair (`tests/arms_test.gd`), and the view keys in `arms.rs` are drawn for that. Everybody else sees them. You hold the tool that fits the job: sword, pan, rock pick, lamp and slate, ram's horn. `Player.tool()` picks it, `Player.gesture()` plays the movement.

- **A tool changes out of sight.** `stow` lowers the hands, swaps at the bottom and raises them. Never swap a tool in view.
- **The act happens when the hand gets there.** A building appears as the lamp comes down, not on the click.
- **One set of poses.** Others see the same action from outside, so a new tool needs a carrying pose in `ready` and a look from both sides.
- **The jawbone (tool 6)** is swung with `SMITE` (23): one flat blow from behind the right shoulder to the left hip, so that it is seen coming. It is pale bone with a row of teeth, so nobody takes it for a blade.
- A tool is part of the worker model in `tools/blender/people.py` (`TOOLS`). The shader hides all but the one in use.

### Your likeness

Everybody chooses what they look like, in the title or in the menu while on foot (`likeness.gd`), and sees it on the pilgrim itself, in the garden. The brothers who guard you are a dozen strangers from `Look.any`.

- **A look is a short row of bytes** (`scripts/look.gd`): what is worn, the colours, how the face is shaped. It is kept in the profile, not in the save, and goes over the wire as `look`. `Look.clean` makes anything that arrives valid. Add to the END of a list or of the row, never in between.
- **Parts are models of their own** in `tools/blender/wear.py`: hair, beard, raiment, crown, light, cloak. `people.py` keeps face, hands, sandals and tools. A part is loaded when somebody first wears it, and one batch draws all who do, so a crew of eight costs no more than eight of the same.
- **A crown that is earned** (`crown_pure`, `Look.LOCKED`) is made like the others and only finer: gold, lilies and a few stones.
- **What the game puts on a head** (horns, a wreath) is not part of a look: model it round the head joint, wide enough for `RIM` in `scripts/client/crowns.gd`, and `Crowns` sets it over any hair, wrap or hood.
- **What the game puts on everybody** (fig leaves) is a part in `wear.py` too, but in no list of `Look`: `Figures.dress(true)` draws it in place of robe and cloak. Nothing of it is kept or sent, so each has back what they wore, also who changed meanwhile.
- **What it puts on one person** goes through `Figures.wrap` (the linen of whoever was called forth: a robe and a crown in `wear.py`, in no list of `Look`, with colours of its own in `_row`) and `Figures.soil` (slime, a colour laid over all they wear). Linen wins over fig leaves, and no slime sticks to it.
- **Colours are not materials.** The shader reads them from a small texture, one row for each person (`Figures.wear`). A model uses the dyed names in `Mats.DYE`: `skin`, `hair`, `hairlight`, `cloth` (linen), `wool`, `leather` (cord), `band`, `cape`, `halo`.
- **Faces are bent in the shader** (`likeness` in `surf.gdshaderinc`), the same way for face, beard and crown, so nothing comes apart. Hair under a wrap or a hood is pressed flat there, too.
- **Hems** carry a second UV: along the cloth, and the height above the edge. A new pattern is a case in `hem`.
- **Something new**: model in `wear.py`, entry in `Look`, `tools/looks.sh OUT.png hair close` to judge it beside the others, `tools/looks.sh assets/ui/likeness.png icons` for its small picture. Then look at it in the game: `--shot mirror --tab 2 --saint 3 --clock 0.95`.
- Eyes stay white and shining whatever is chosen. Enemies are never dressed with these parts.

### Cloth

Capes hang from the shoulders and collide with torso, arms, legs and ground. They are solved after the pose, in parallel, at half rate more than 10 m away. `tests/run.sh test_cape` checks that none goes through the body.

## Garden

The heights are rules: saves, physics and the network depend on them. Everything else about the garden is looks.

- **Ground** is `shaders/sand.gdshader`, plants are `scripts/client/garden.gd` over `native/src/garden.rs`: the same for everyone, without collision.
- **Plants come in fields**, one MultiMesh each, larger ones further out. How finely a tree is drawn goes by its own distance, see "Levels of detail" in `docs/RENDERING.md`. Every field takes one slot for its own shader values and there are 4096, so keep fields few.
- **Trees move like hair in water**: gusts run through them, boughs lag behind, leaves flutter (`leaf.gdshader`). `Garden.shake(where, reach, power)` makes them tremble and drop leaves. Call it for anything that hits the ground.
- **Trees make way for giants.** They bow aside, fold up small and open again behind a harvester, a behemoth or a serpent. `Garden.GIANT` says how wide and long each is. People slide round trunks (`Garden.BOLE`, `NativeGarden.round`).
- **Loose leaves** (`leaves.rs`) fall, slide downhill, pile up, float down rivers and fly up from feet.
- **Rivers** follow the slope. `NativeGarden.stream` works out the flow around banks once, `river.gdshader` drags strokes and foam along it.
- **`NativeTerrain.sunlit`** knows when the sun reaches and leaves every spot. Beyond the shadow map this makes the long shadows, on every preset. Change it together with `Data.sun_dir`.
- **Haze** is brighter than the land and as bright as the sky above it. The global `haze` is that colour. If a far mountain stands out lighter than the sky, the two have drifted apart.
- **The factory costs paradise.** Grass and flowers go where you build and dig.

`tools/shot.sh OUT 1280x720 farm` shows fields, vines, hives and a feast from near and far, `EXTRA="--only table,bees"` some of it. `tools/shot.sh OUT 960x540 along village village_in village_night village_up` shows friends on everything they ride and a village on the tortoise. `tools/shot.sh OUT 1600x900 grove river` shows wind and water, `bow` with `EXTRA="--what behemoth"` a giant in the wood.

## Seasons

Winter is a feast for the eye, never grey: snow is blue in the shade with a rose in it, broken into painted patches, and pale straw pokes through. In autumn every tree has its own gold, amber or wine red and some stay green. Cypresses are evergreen and the golden crown knows no time. Manna stays readable in every season.

## Moving water

- **One water for all.** `native/src/water.rs` works out the 40 m round the viewer: height, current, foam. River and streams are the same water, in the same strokes.
- **Everything that enters it pushes it**: feet, shins, robe, hands, blade, goods, harvesters, serpents. `scripts/client/pool.gd` hands them over, the first person body like any other. New things that wade belong there.
- **Shaders read it** through `shaders/pool.gdshaderinc`. It moves the surface, bends the light, carries strokes along and adds foam.
- **Splashes** come from how fast something goes in, drops from what comes out wet.

`tools/shot.sh OUT 1600x900 stream` with `EXTRA="--walk x,z,x2,z2,seconds"` sends somebody through a stream, `--self x` shows it through his eyes, `--river x` in a river.

## The flood

- **The rain is grey blue and the water the river's own blue green**, deeper as the light goes, never black. The day grows duskier as the water rises (`sky.deep`), in a storm and towards evening, and swimmers and shores stay readable. Lightning is one soft swell of light, seldom, never two in a row. Where the water meets the land there is foam and no line.
- **The hold is brown and dark, lit by two lanterns.** The light round the crew steps back there (`Aura.shine`), or it would outshine them. White belongs to the dove and to the moment the land is there.

`tools/shot.sh OUT 960x540 flood_rain flood_half flood_hold flood_dove flood_land` shows all of it, `flood_page` the window. `EXTRA="--sec 900"` picks the moment.

## Plagues

- **Each has one colour, and the sky says it first**: green for frogs, ochre for locusts, rose for blood, plum for darkness. It grows for a minute, then half of that stays. Red with black is still the raids' alone.
- **None of them is ugly.** Frogs breathe and hop on twos. Locusts sit on the flowers they came for, and leaves fall below them. Blood runs over the river in clouds, splashes out of it are red as well, and a healed spring stands in it as a round of clear water. People's own streams stay clear.
- **The darkness is a fog the colour of plums, never black.** One sees 9 m, near a burning lampstand 14, counted from the person: the way from a camera behind them comes on top, with a giant also half its length, so whoever drives with the camera outside is not blind. And outlines go under in it with the things they belong to (`murk` in `shaders/ink.gdshader`). Only what gives light by itself shows through: the light around a pilgrim, and the lampstands, which are points on the way home.

`tools/shot.sh OUT 1280x720 frogs locusts darkness blood lampstand` shows them, `plagues` with `EXTRA="--only behind,signs --hud x"` the darkness from behind, lampstands to be lit and the map. `--eye` moves the camera, `--stand x,z,yaw` whoever is in the picture.

## Work that flows

- **The paradise works like it grows.** Machines swell, sway and turn. No shaking, no steps, no sudden stops: work ebbs and rises over a few seconds (`clockwork()` in `shaders/surf.gdshaderinc`).
- **What grows or is laid out** is a part of its own with its pivot at the soil, number 34 in `Mats.ANIM`: `BuildView.fill(b, 0..1)` says how high it stands, and at 0 it is not there. 35 goes round its pivot, like the bees. Neither may hold a material of `Mats.LEAF`, which moves by rules of its own.
- **Full streams slow down and bank up.** They never freeze.
- **The way it runs must be clear at a glance**, from any distance: arrowhead waves, petals and goods all go with it.

## Sounds

- **What you see is what sounds**: wood knocks, clay and stone thud, brass rings, bellows and creatures breathe, water runs. No engines, no electricity, no sheet metal.
- **Bone and bells.** The jawbone is a hollow knock, a little of something dull, and the teeth rattling after it. The bells are four small ones that take turns with the steps. Their wearer hears them from beside, as if somebody else wore them.
- **Anything with a pitch is in the key of the music**, D or A.
- **The beasts of the field speak softly and seldom**: one voice in half a minute, by day, and the lion only breathes out.
- `tools/audio/synth.py` has a voice for each: `wood`, `brass`, `breathe`, `drop`. Loops run in a circle (`ring`), so no seam is heard.

## Interface

Pages of an illuminated book, not a computer.

- **Paper carries, plum writes.** `UI.INK` is the paper and `UI.BONE` the ink: the names are older than the look. Coral marks what is chosen, and always carries dark letters.
- **Orange letters are a figure that matters**: the counter, money, a title. Use `UI.AMBER`. `UI.SPICE` and `UI.EYES` are too light to write with on paper: letters take `UI.SPICE_PEN` and `UI.EYES_PEN`. Disabled letters and the line round a field are `UI.FADED`. `tests/hues_test.gd` holds the pairs.
- Manna is grain in a hopper. The serpent is an arc that comes round the compass. Health is a tally of blocks. See `UI.Gauge`.
- **A thing is on screen only while it matters.** Health while hurt or armed, a key until it is known. F1 shows everything (`HUD.whole`). A new gauge or plate says when it matters, in `_show_known`.
- **Plates hang from the edges**, never float. News comes down from the top. The middle of the view stays free. While a window is open the plates step aside.
- **Letters.** Forum for titles and the words of the menu, the letters of the name of the game. Nunito for everything else. Nothing under 13. Letters straight on the garden have a pale edge.
- **Everything holds still** unless its value moves. Shaders move water, needle and grain (`shaders/gauge.gdshader`), scripts only pass new values. Plates (`plate.gdshader`) are one quad each. Buttons and cards are `UI.box`, one mesh each and sharp at every size.
- **Loading screens** are black with a white verse, a quiet clock underneath.
- Sounds are small wooden ticks, never beeps.

**Goods are told apart by shape, never by colour alone:** many share a colour, and some players see fewer. Each has its own drawing in `scripts/client/goods.gd`, a few large flat shapes that still read at 14 px, and `tests/goods_test.gd` fails for a good without one, or one whose shadow is nearly that of another. A new good: a row in `Data.ITEMS`, then its shapes under the same key, then look at it small and large.

`tools/shot.sh OUT 1600x900 ui` shows every situation and every window. `EXTRA="--hud x --only main,map --bg OUT/x.png"` takes a few of them over a picture, which is much quicker. Menu pictures come from `tools/blender/icons.py`, which reads the colours from `Mats`.

### Windows and letters

- **One frame.** `hud._fit` makes a window as large as its page wishes (`Page.size`, `Feature.page_size`) and its content needs, at most as large as there is room. Then the lists in scroll containers give way and scroll. Only what still does not fit is shrunk, and `tests/ui.sh` fails below 0.9 of the set size. So a page states a wish, not a height that must be.
- **Five sizes of letters:** `UI.NOTE` (15, the smallest), `TEXT`, `LEAD`, `TITLE`, `GREAT`. Colours are named in `ui.gd`. `tools/lint_ui.py` checks both. A figure across the whole picture may be larger and says `# sign`.

### Words on screen

How words are written, and which word is used for what: `docs/TEXT.md`. Here is which of them to leave out.

Most things need no explanation. Add words only when a player would otherwise get something wrong or miss it.

- **No eyebrows.** Do not put a small label above a title, a card or a line of text. `UI.caps` is for naming a group in a list, or a number that means nothing alone. Each use is listed in `HEADINGS` in `tools/lint_text.py`.
- **Do not restate.** If the name, icon, value or control already says it, leave the description `""`. This goes for buildings, technologies, settings, windows, tooltips and placeholders.
- **Do explain what cannot be guessed:** rates, limits, costs, side effects, where something must stand, what else it needs, and jargon such as SDFGI.
- **Put units on the value** ("260 m"), not in a sentence below it.
- **Prefer a control to an instruction.** The map has a *Charters* button, not a line that says where charters are.
- **Say it once.** A window does not repeat the tooltip. If only part of a description is useful there, set `panel` next to `desc` in `data.gd`.
- **Tutorial goals, warnings, empty states and errors stay.** They say what to do next. Keep them to one short sentence.
- **A good is always `UI.Chip.make(item)`.** It says its name to the mouse by itself, and `recipes` opens the book at it. So it needs no `tooltip_text`, in no window.
- **A joke or a line of lore is fine** in ranks and deeds. Research says what it gives.

| Element | Redundant | Better |
|---|---|---|
| Granaries (research) | More room in your stores. | *(empty)* |
| Bulwark | Raiders have to cut through it. | *(empty)* |
| View distance | Metres. | *(empty, the value reads "1600 m")* |
| Watching eye | Shoots raiders. Halos stop half the damage. | Halos stop half the damage. |
| Manna derrick | | Drains the manna under it, 36 a minute. Hums, and serpents can hear it. *(keep)* |

## Stonework on player-built rooms

Rooms get parapets (`crest`), splayed feet (`talus`) and buttresses (`bastion`) by themselves, wherever a roof ends. `Factory.stonework` decides where, `BuildView._trims` draws it. It is only looks: no cost, no health, no collision. A new wall piece needs nothing extra.
