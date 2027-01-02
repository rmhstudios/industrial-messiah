# Movement and people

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

All numbers from 0 to 31 are given away, and `anim & 31` has no more. What is new has to share one, as swimming and diving do: it tells the difference by how the body moves. An action is a number in `Figures`, a pose in `upper`, a line in `stance` (how low, how wide, which foot in front) and one in `quick`. Around knees, ankles, elbows and hips the models share vertices between two joints, see `skin` and `save` in `people.py`. `tests/run.sh test_figures test_swift_poses` checks sliding, jumps and sinking. `tools/strip.sh` draws one movement as a strip, or several in a row: `run+slide:0.8+run`.

## The multitude

240 pilgrims cannot each have legs that are solved. Their twelve movements are baked from those of everybody else (`NativeFigures.bake`): 24 drawings each, 16 joints, in one texture that `crowd.gdshader` reads. Their body (`pilgrim` in `people.py`) has 900 corners at most and the joints of all people. From about 12 m on they are drawn as `pilgrim_far`, with a third of the triangles, and `pilgrim_shade` casts their shadows. Whoever changes the robe or the arms of one changes all three. The shader lets the robe hang and lie on the ground, whatever the knees do under it.

- **No sliding.** A clip of walking goes as far as `WAY` in `crowd.rs` says. So they are drawn at one length and width and only differ in height.
- **No two alike side by side.** Twelve robes from the colours of the game, five cloths for the head, their own shade and skin.
- **A new movement:** one more in `bake` in `figures.rs`, its number at the same place in `crowd.rs`, and what sets it off in `act_of`. The texture has 24 rows for each, so its height in `Mats.slot` grows. `tests/run.sh test_crowd_clips` checks that it runs in a circle.

## In your own view

Through your own eyes you see what you hold and never your hands, arms or sleeves, on foot and in the cabs. `surf.gdshaderinc` drops them within half a metre of the eye. A weapon of the armoury is the exception: its forearms and hands are drawn, the sleeve lying close about the forearm and beginning short of the elbow, and nothing of an arm nearer to the eye than about 0.37 m (`surf.gdshaderinc`, whatever the raiment). No sleeve may take more than about a tenth of the picture. Climbing is the other exception: both forearms reach up in front of you, or there would be nothing but rock, and the head leans back to see them (`eyes` under `CLIMB` in `figures.rs`, `PlayerCamera.update`). Both hands of a two-handed weapon are on the haft: through your own eyes the left one holds ahead of the right. A heavy blow keeps the head or the blade in the lower part of the picture. At rest it stands in the lower right with its end just below and right of the crosshair (`tests/arms_test.gd`), and the view keys in `arms.rs` are drawn for that. Everybody else sees them. You hold the tool that fits the job: sword, pan, rock pick, lamp and slate, ram's horn. `Player.tools.tool()` picks it, `Player.tools.gesture()` plays the movement.

- **A tool changes out of sight.** `stow` lowers the hands, swaps at the bottom and raises them. Never swap a tool in view.
- **The act happens when the hand gets there.** A building appears as the lamp comes down, not on the click.
- **One set of poses.** Others see the same action from outside, so a new tool needs a carrying pose in `ready` and a look from both sides.
- **The jawbone (tool 6)** is swung with `SMITE` (23): one flat blow from behind the right shoulder to the left hip, so that it is seen coming. It is pale bone with a row of teeth, so nobody takes it for a blade.
- A tool is part of the worker model in `tools/blender/people.py` (`TOOLS`). The shader hides all but the one in use.

## Your likeness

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

## Cloth

Capes hang from the shoulders and collide with torso, arms, legs and ground. They are solved after the pose, in parallel, at half rate more than 10 m away. `tests/run.sh test_cape` checks that none goes through the body.
