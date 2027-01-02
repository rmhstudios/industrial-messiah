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

## Stonework on player-built rooms

Rooms get parapets (`crest`), splayed feet (`talus`) and buttresses (`bastion`) by themselves, wherever a roof ends. `Factory.stonework` decides where, `BuildView._trims` draws it. It is only looks: no cost, no health, no collision. A new wall piece needs nothing extra.

## Where to read on

| Read | When |
|---|---|
| [art/models.md](art/models.md) | A building, plant or beast |
| [art/people.md](art/people.md) | Poses, pilgrims, looks, cloth |
| [art/interface.md](art/interface.md) | Windows, gauges, words on screen |
