# Models

`tools/blender/eden.py` builds plants, creatures and most machines, `farm.py` what a crew sows, keeps and eats at, `models.py` the rest, all from code with the helpers in `kit.py` (box, lathe, tube, cloth, ball). Units are metres, Z up, front is +Y. Material names (`concrete`, `hull`, `glow`, ...) map to game materials in `Mats.SLOTS`. Parts that move are separate objects made with `M.part(name, pivot)`.

Every model lies in a folder of `assets/models`, and code names it by its name alone, which `scripts/models.gd` finds: `buildings` (tiers in `buildings/trims`), `temple`, `trophies`, `vehicles`, `beasts`, `people`, `garden` (plants and rocks), `goods` (what rides on streams), `visions` and `things` (all else). Folders that belong to one part of the game, such as `wear` or `captains`, are named with it: `captains/nimrod`. A tool writes a model where it lies already and a new one to `buildings` (`tools/blender/places.py`): move it if it is something else, and give a new building or trim `tools/shade_import.gd` as `import_script/path` in its `.import` file.

```bash
python tools/blender/eden.py serpent_head serpent_seg
```

Needs `pip install bpy numpy`.

`detail.py` holds what makes a building look built: `mass` (a leaning block of masonry with recessed openings), `plates` on a `Drum`, `Quad` or `Loft`, `slab`, `pipe`, `rail`, `ladder`, `cage`, `walk`. `sculpt.py` carves smooth bodies such as the statue from blended volumes. Keep a building between 5k and 30k triangles, the statue under 40k, the Tower of Babel under 50k. Rails thinner than 6 cm across break up from afar.

## Machines are creatures, plants and small buildings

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

## Tiers

A building of a higher tier keeps its body, its room and its shape to walk against. What it gains is a model of its own drawn over it, `trim_<key>_<tier>.glb`, and it has to tell the tier from 30 m.

| Tier | What it wears |
|---|---|
| II | bands of polished bronze (`bronze`) and a small white lamp |
| III | gold at the edges (`gilt`) and blossoms (`rose`, `bloom2`, `bloom3`) |
| IV | gold, blossoms, four lamps and a ring of light over it that slowly swells and fades |
| Watching eye and great bow that see far | a long white sighting tube, plumes, lamps of white-blue (`glowblue`) |
| Watching eye and great bow that are fierce | thorns (`thorn`), spikes of gold, lamps of ember (`ember`) |

`tools/blender/trims.py [key ...]` builds them from the building's own model, so that bands lie on its body. A part named `lamp` shines and a part named `light` breathes, a part named like a moving part of the building moves with it. These materials are painted without edge wear, which washes thin bands out. A trim is about 600 triangles and never over 900: blossoms few and large, rings of few corners. A ghost of a higher tier wears it too (`_dress` in `features/trowel.gd`). `tools/shot.sh OUT 1600x900 tiers` lines all of them up.

## The beasts of the field

`beast_lamb` and seven more in `eden.py`: toys somebody carved with care. Big soft shapes, thin legs, eyes like buttons, no mouths, nothing black. Each has one thing by which it is known 20 m away: curls, boughs, a tail as long as the rest, ears, a fan, a beak, a long face with long ears, a sunflower. Put that into the outline before anything else.

- All are one part `body`, so a kind is one MultiMesh. What moves in it is a piece of its own, begun with `Beast.rig`: 30 trunk, 31 to 34 legs, 35 neck, 39 head, 36 tail, 37 and 38 wings, odd is left. `beast()` in `surf.gdshaderinc` (case 32 of `clockwork`) turns them.
- Pieces overlap instead of being sewn together. A thigh is a flat egg inside the flank (`Beast.legs`), so nothing opens at the hip and no joint shows.
- Every neck points along `UP_`. The shader knows from that where the head sits and how far it has to go down to the grass.
- At night a coat keeps a little of its colour by itself (`moon` in `surf.gdshaderinc`, set in `Mats`): the lion among white lambs is the picture of this feature. It must not glow.
- Fox, hare, dove and raven do not graze in beds of lilies (`garden::bed`), for nobody would see them there.
- Length and place of the legs stand in `BUILD` in `native/src/herd.rs` too. They decide how fast a leg goes for the way that is covered. Change both or feet slide.
- Coats are `fawn`, `russet`, `dusk`, `tawny`, `ash`, and `band` for white. Colours lie on the body as thin second skins cut from the same shape (`smax(body - 0.004, where)`), not as paint.
- `tools/look.sh OUT.png beast_hart:90:5:1:walk25` shows one in a pose: `stand`, `graze`, `walk`, `run`, `lie`, `fly`, with how many hundredths of the step have gone. `tools/shot.sh OUT 1600x900 beasts beasts_night naming` shows them outside, `EXTRA="--only slope,steps,far,lawn"` on a hill, in six moments of one step, and from 20 m among flowers and on open grass.
