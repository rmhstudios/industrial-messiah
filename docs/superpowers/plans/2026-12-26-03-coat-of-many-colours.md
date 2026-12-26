# Coat of Many Colours Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every player has a look of ten bytes that all others see, chosen on a page and dyed in play.

**Architecture:** `Look` (GDScript) owns the bytes and every palette and turns a look into 16 numbers. `NativeFigures.dress` keeps them with the figure and writes them behind its joints in the texture the vertex shader already reads, so there is no new draw, texture or instance number. Hair and beards are welded into the one worker mesh with a tag in the vertex colour's alpha, and the vertex shader folds away what was not chosen. The part `coat` keeps looks by name, the feature `coat` dresses figures, samples colours and draws the page.

**Tech Stack:** Godot 4.8 GDScript, Rust GDExtension, Godot shaders, Blender as a Python module (`bpy`), numpy sound synthesis.

**Spec:** `docs/superpowers/specs/2026-12-26-03-coat-of-many-colours-design.md`

## Global Constraints

- Rules live in `Sim` and its parts, clients only ask. Add an action by answering it in `Part.request`. Shared state changes only there.
- Nothing a player does waits for the line: the acting player's own machine shows the result at once (`Guess` or the feature itself), the host confirms.
- Numbers go in `scripts/data.gd`. After changing one that shapes the campaign run `tests/balance.sh`: 30 to 75 h for every crew size.
- What runs every frame or over many things is Rust (`native/src`) or a shader. GDScript is for rules, menus and glue.
- Nothing is loaded or made for the first time during play: models, shaders, windows and pools are shown once in `Feature.warm`.
- One MultiMesh, not many nodes, for repeated things.
- UI only from `UI` helpers in `scripts/client/ui.gd`. No raw colours or fonts elsewhere.
- No redundant text: no small label above a title, no line that repeats what a name, icon, number or control shows. `""` is the normal description. `tools/lint_text.py` checks it, the full rule is in `docs/ART_GUIDE.md`, "Words on screen".
- A new option is one row in `Settings.DEFS`.
- Eden, never Dune: King James wording or plain words. God is never shown and never speaks. Nobody says who the messiah is, and no joke is made of the messiah. Never put an old word (spice, sand as ground, worm, thumper, thopter, shield, solaris ...) on screen, see "Names in code and names on screen" in `CLAUDE.md`.
- Art: no black, plum lines, red with black only for wrath, no mouths on hostile things. All models are code in `tools/blender/`, all sounds code in `tools/audio/synth.py`. Look at a screenshot after every visual change (`tools/shot.sh`, `tools/strip.sh`, `tools/look.sh`).
- Record every outside asset and crate in `docs/ASSETS.md`. CC0, OFL, MIT, BSD, Apache or as free.
- `Sim.FORMAT` stays 3 and `Data.VERSION` is not touched, it goes up once when all features are in. What a part saves goes through `keep` and `take`, and `take` bears missing and strange keys.
- The three rules of a prank: it costs the victim seconds and never progress; the game says by name who did it, to everybody; it is refused through `Sim.may_prank(by, on)`, on the server and in the client's prompt.
- Solo players are never locked out of a gift.
- Traps: `if a: x; if b: y` followed by `else:` binds to the inner `if`. `:=` cannot infer from a Variant. A lambda inside a call must fit on one line. A Rust `#[func]` must not be called `set`, `get` or `free`. `.txt` shaders ship only through `include_filter`. After changing `native/src` run `tools/build_native.sh`. After adding a `class_name` file run `godot --headless --path . --import` once.
- Code style: dense lines joined with `;`, tabs, `##` comments that say why, like the files around it. No comment that only repeats the code.
- `tools/check.sh` after every edit, `tests/run.sh` before every commit. Never weaken or skip an existing test.
- Commit messages end with the two lines `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_017cuJ2TxLzUpu15pJfTL8vW`. No model name anywhere else. Never push.

## Review Focus

- Two cuts of hair at once, or a bald patch, in the plainer meshes from 4.5 m on or in the shadow, because detail levels were welded across tags (Task 3: assertion in `people.py`, shot `coats`).
- Guards, raiders, the title and the trailer change although nobody dressed them (Task 2: `test_dress`, pictures before and after).
- Dyeing stalls the picture while K is held, or samples the interface instead of the world (Task 5: async read, shot `dye`).
- A guest who joins late, or comes back, sees somebody in the wrong robe (Task 1: `test_coat`; Task 5: crew scene, `tests/net.sh`).
- A strange client sends 0, 3 or 5000 bytes, or sixty looks a second (Task 1: `test_look`, `test_coat`).

---

### Task 1: The look, and the part that keeps it

**Files:**
- Create: `scripts/look.gd`, `scripts/sim/parts/coat.gd`
- Modify: `scripts/sim/sim.gd` (`PARTS` gains `coat = "res://scripts/sim/parts/coat.gd"`), `scripts/client/settings.gd` (`profile` gains `look = PackedByteArray()`)
- Test: `tests/unit.gd` (`test_look`, `test_coat`)

**Interfaces:**
- Consumes: `Part`, `Sim.PARTS`, `Sim.emit`.
- Produces: `class_name Look extends RefCounted`, all static:
  - `const SIZE := 10`, `enum {SKIN, FACE, BUILD, HAIR, SHADE, BEARD, R, G, B, TRIM}` (index in the bytes; SHADE is the hair's colour), `const MAX := [7, 5, 3, 7, 7, 3, 255, 255, 255, 7]`
  - `sane(b: Variant) -> PackedByteArray`: always ten bytes. Not a `PackedByteArray`: all zeros. Too short is filled with 0, too long is cut, each of the first six and TRIM is `mini(v, MAX)`, then the robe goes through `robe`
  - `robe(c: Color) -> Color`, `robe_of(b) -> Color`, `with(b, at: int, v: int) -> PackedByteArray`, `dyed(b, c: Color) -> PackedByteArray` (both sane)
  - `of(name: String) -> PackedByteArray`
  - `texels(b: PackedByteArray) -> PackedFloat32Array`: 16 numbers, four texels: `[skin rgb, hair cut]`, `[hair rgb, beard]`, `[robe rgb, build]`, `[trim rgb, face]`, colours by `Color.srgb_to_linear()`
  - `const SKINS := ["f9d3b4", "f1b78d", "ea9f74", "d08556", "b26a45", "8f5238", "6f3f30", "553030"]`, `SHADES := ["f3dfae", "e0b266", "c97b45", "ab6a46", "7f4b3c", "5e3a44", "b9b0c4", "f1ece6"]` (the darkest is plum brown, none is black), `TRIMS := ["fff3da", "d9a441", "ff8371", "c9784a", "6fb36a", "7cc4ee", "b9a3ee", "7a5590"]`, `ROBES` = 16: `["f4e6cc", "f0c36a", "e58d4e", "e4745f", "ee9db0", "c45a78", "c69be0", "8d6bc0", "6f7fd6", "5aa9de", "4fb8b0", "8fcf9a", "5e9e5c", "a9ac4e", "a5795a", "8b8597"]`
  - `const FACES`, `const BUILDS` are in the shader (Task 2). `const NAMES := {build = ["Slim", "Plain", "Broad", "Stout"], hair = ["Tousled", "Cropped", "Curls", "Long", "Braids", "Knot", "Tonsure", "Bald"], beard = ["None", "Short", "Full", "Long"]}`
- Produces: `extends Part`, id `coat`, `var looks := {}` (name -> bytes)
  - action `look [bytes, dyed: bool]`
  - message `look [name, bytes, dyed]` to everyone (peer 0)
  - `hello(p)` -> `{looks = {name: bytes}}` of those who are in the world, `state()` empty, `keep()` -> `{looks = looks}`

Decisions:
- `robe(c)` in HSV, wide enough that a second pass changes nothing after rounding to bytes: value below 0.295 becomes 0.30 (off black). Saturation below 0.06 with value above 0.935 becomes value 0.93 (off pure white). Hue within 0.045 of 0 or 1 and saturation above 0.725 becomes saturation 0.72, value at least 0.45 (off wrath red). Near black does not exist among `TRIMS`, so the wrath pair is impossible twice over.
- `of(name)`: `RandomNumberGenerator` seeded with `hash(name.strip_edges().to_lower()) + SALT`. Skin, face, build, cut 0 to 7, shade 0 to 7, beard 0 to 3, robe from `ROBES`, trim, in this order. `const SALT` is the first whole number from 0 up with which the test below passes.
- A world remembers at most 64 names. The 65th pushes out the oldest that is not in the world (a dictionary keeps the order of entry).

- [ ] **Step 1: Write the failing tests.**

```gdscript
func test_look() -> void:
	var g := RandomNumberGenerator.new(); g.seed = 3
	for i in 400:
		var r := PackedByteArray(); for k in g.randi_range(0, 30): r.append(g.randi() % 256)
		var b := Look.sane(r); ok(b.size() == 10 and Look.sane(b) == b, "ten bytes, and stable"); for k in 10: ok(b[k] <= Look.MAX[k], "byte %d in range" % k)
		var c := Look.robe_of(b); ok(c.v >= 0.29 and not (c.s < 0.05 and c.v > 0.94) and not ((c.h < 0.04 or c.h > 0.96) and c.s > 0.74), "robe %s is allowed" % c.to_html())
	for x in [null, 7, "red", [], PackedByteArray()]: ok(Look.sane(x).size() == 10, "bears %s" % [x])
	var eight := ["Asher", "Ilyra", "Tahn", "Sefa", "Odrin", "Keziah", "Worker", "Host"]
	for a in eight: for b in eight: if a < b: var p := Look.robe_of(Look.of(a)); var q := Look.robe_of(Look.of(b)); ok(Vector3(p.r - q.r, p.g - q.g, p.b - q.b).length() > 0.18, "%s and %s differ" % [a, b])
	ok(Look.of("Ruth") == Look.of(" ruth ") and Look.texels(Look.of("Ruth")).size() == 16, "stable, sixteen numbers")
```

`test_coat`: catch `emit` in a list. `join(1, "A")`: one message `look ["A", Look.of("A"), false]`. `request(1, "look", [bytes, true])`: `looks.A` is the sane form, one message. The same bytes again: no message. Ten different looks within one tick: one message at once, one more after 0.5 s of ticks, and it carries the tenth. `request(1, "look", [])` and `[5]`: nothing breaks, nothing changes. Leave, join again as peer 9: `hello` of the new `P` has the old look. `Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))` has it too. `take({looks = 5})` and `take({looks = {A = "x", 7: 1}})` leave a sane dictionary. After 70 names only 64 are kept, among them everyone present.
- [ ] **Step 2: Run** `tests/run.sh test_look test_coat`, see both fail for want of `Look`.
- [ ] **Step 3: Implement.** `request`: a look that is not a `PackedByteArray` is ignored (answered `true`). `_told` holds `s.time` of the last message per name: 0.5 s or longer ago sends at once, else the name goes into `_due`, which `tick` empties when its time has come. So the last look always arrives. `joined(p)` fills a missing look with `Look.of` and sends. Run `godot --headless --path . --import` once for the new class.
- [ ] **Step 4: Run** `tests/run.sh`, `tests/saves.sh`. Commit `Looks: ten bytes, kept by name`.

### Task 2: From the look to the vertex

**Files:**
- Create: `scripts/client/features/coat.gd`
- Modify: `native/src/figures.rs` (`ROW`, `Fig`, `spawn`, `update`, new `dress`), `scripts/client/figures.gd` (`WIDTH`, `_ready`), `scripts/client/mats.gd` (`slot`), `shaders/surf.gdshaderinc` (vertex and fragment inside `#ifdef FIGURE`), `scripts/client/world.gd` (`FEATURES`), `scripts/client/director.gd` (`start`, new `_coats`)
- Test: `tests/unit.gd` (`test_dress`), `docs/ART_GUIDE.md`, `docs/PERFORMANCE.md`

**Interfaces:**
- Consumes: Task 1, `Feature`.
- Produces:
  - Rust `#[func] fn dress(&mut self, i: i64, look: PackedFloat32Array)`: any length but 16 undresses. `Fig` gains `look: [f32; 16]` and `dressed: bool`. `adopt` clones both, `spawn` starts undressed with zeros except `look[7] = 1.0` (beard 1) and `look[11] = 1.0` (build plain), which is how the worker has looked until now
  - `const ROW: usize = (J + 2) * 12 + 4 + 16` = 236 numbers, `Figures.WIDTH := 59` texels. Texel 48.y is 1 when dressed (x stays the tool). Texels 55 to 58 are the four of `Look.texels`
  - uniform `int part` on every figure material, set in `Mats.slot`: `maxi(0, ["", "skin", "stubble", "lip", "hair", "hairlight", "cloth", "wool"].find(n))`
  - Feature `coat`: `worn(id: int) -> PackedByteArray`, `wear(b: PackedByteArray, dyed := false)`, `var looks := {}`
  - `var over := {}`: id -> `PackedFloat32Array` of 16 that is shown instead of that person's look while the entry stands. Not sent, not saved, `worn` does not know it. For spec 7 (linen strips for a minute)

How it travels: `Look.texels` -> `figs.nat.dress(people[id].fig, …)` -> `Fig.look` -> `update` copies it behind the joints of the row it draws (row numbers change every frame, so it is written each frame, 16 numbers) -> `Mats.joints` -> `texelFetch(joints, ivec2(55..58, row))`. `INSTANCE_CUSTOM` stays as it is.

**Vertex shader** (right after `op = VERTEX; on = NORMAL; limb = …`; `op` stays the rest position, so grain and bands do not move):
- `vec4 w0 = texelFetch(joints, ivec2(48, row), 0)`, `l0..l3` the four texels.
- Colour of the part, in a new `varying flat vec4 dye` (a = dressed) and `varying flat vec4 hem` (trim rgb, a = 1 where bands may be drawn): 1 skin `l0`. 2 stubble: `l0 * vec3(.64, .67, .72)`, mixed 0.25 toward the hair, or plain `l0` with beard 0. 3 lip `l0 * vec3(.73, .62, .83)`. 4 hair `l1`. 5 hairlight `min(l1 * 1.35, 1.0)`. 6 cloth `l2`. 7 wool `l2 * 0.80`, a step deeper than the robe, so the wrap still reads and both hide you. `hem.a` is 1 for 6 and 7, but 0 for the simulated cape.
- Folding: `int tag = int(COLOR.a * 32.0 + 0.5); if (!cloth && tag < 32) { away = away || (tag <= 8 ? tag - 1 != int(l0.a + 0.5) : tag - 8 != int(l1.a + 0.5)); }`. Tags are made in Task 3. Until then every alpha is 1 and nothing is folded.
- Build, on `VERTEX` before the joints are applied, for `UV.y < 1.5` and `!cloth` only: `const vec3 BUILD[4]` = girth at (skirt, belly, shoulder): `(-.07, -.13, -.09)`, `(0)`, `(.05, .06, .20)`, `(.14, .28, .10)`. `g(y)` runs smoothly from skirt (y ≤ 0.70) to belly (0.95 to 1.15) to shoulder (1.30 to 1.42) and to 0 from 1.44 to 1.50. Vertices with `limb == 1.0` use `g(1.38) * smoothstep(0.93, 1.17, y)` instead, so arms move outward whole and hands stay where the tools are. `VERTEX.x += sign(x) * min(abs(x), 0.17) * g; VERTEX.z += (z - 0.02) * g * 0.9 * (limb == 1.0 ? 0.0 : 1.0)`. Height never changes.
- Face, for `skull` and `part` 1 to 5: `const vec3 FACE[6]` = brow, nose, jaw in metres: `(0, 0, 0)`, `(.004, .008, -.005)`, `(-.002, -.005, .006)`, `(.005, .003, .009)`, `(0, .009, .004)`, `(.002, -.003, -.007)`. With `front = smoothstep(-.07, -.09, z)`: `z -= brow * exp(-pow((y - 1.682) / .014, 2)) * front`, `z -= nose * exp(-pow(x / .014, 2) - pow((y - 1.625) / .022, 2)) * front`, `x += sign(x) * jaw * smoothstep(1.60, 1.55, y) * smoothstep(1.50, 1.53, y) * smoothstep(0., .03, abs(x))`. It is a function of the place alone, so beard and brows go along and nothing tears. `skull` has to be worked out before this block: move its line up.

**Fragment shader:** `vec3 c = tint` becomes `vec3 base = dye.a > 0.5 ? dye.rgb : tint; vec3 c = base;`. Bands of trim where `hem.a > 0.5`: cloth with `limb < 0.5`: `op.y < 0.105`. Cloth with `limb == 1` (sleeves): `op.y < 1.030`. Wool: `op.y < 0.535`. Each with an edge of 0.004 by `smoothstep`, mixed into `c` before detail, not on undressed figures. `EMISSION` of parts 1 to 3 is multiplied by `clamp(luminance(dye.rgb) / luminance(tint), 0.25, 1.2)`, or dark skin glows. Sleeves are cloth on the joints `foreL` and `foreR` and are drawn for your own eyes already, so they show the robe without more work. All five modes of *Your hands* stay.

`Figures._ready`: make `Mats.joints` and `Mats.capes` only if they are null or have another size. Materials are cached in `Mats._mat` and hold the texture they were made with, and a second world in one run would write into another.

- [ ] **Step 1: Write the failing test** `test_dress`: `f.setup(2)`, spawn models 0 and 1, `dress(0, Look.texels(b))`, `put` both, `var a := f.update(0.016, Vector3.ZERO, 50.0, [], 2).to_float32_array()`: `a.size() == 2 * 236`; row 0 has `[193] == 1.0` and `[220..235]` equal to the texels; row 1 has `[193] == 0.0`, `[227] == 1.0`, `[231] == 1.0`; `dress(0, PackedFloat32Array())` undresses; a released slot spawned again is undressed; `adopt` takes the look along; `dress(99, …)` does nothing. `Figures.WIDTH * 4 == 236`.
- [ ] **Step 2: Take pictures before:** `tools/shot.sh /tmp/before 960x540 people figure fight`, `tools/shot.sh /tmp/before 960x540 arms`.
- [ ] **Step 3: See it fail, implement Rust, `tools/build_native.sh`, see it pass**, then the shader and `Mats`.
- [ ] **Step 4: Feature `coat`** (`FEATURES.coat = "res://scripts/client/features/coat.gd"`):
  - `hello(d)`: `looks = d.looks`. If `Settings.profile.look` has ten bytes and differs from the one kept for my name, `wear` it. Without one of my own the world's stays.
  - `on("look", d)`: `looks[d[0]] = Look.sane(d[1])`, not for my own name while something of mine is still to be sent. `d[2]` and not me: splash and sound (Task 5) at that person.
  - `step`: for each id in `w.ents.people`, name from `w.stat(id)[1]`; when `[fig, over.get(id, bytes)]` differs from what was dressed last, `figs.nat.dress`. No name yet: leave it undressed. In the title world (`Net.title`) dress the one figure in `Settings.profile.look`, if there is one.
  - `wear(b, dyed)`: `Look.sane`, `looks[mine]` at once, `Settings.profile.look = b`, `Settings.save()`, and `Net.send("look", [b, dyed])` at most once in 0.5 s, the last one always.
  - `worn(id)`: what is dressed on that person, or `Look.of(name)`.
- [ ] **Step 5: Shot `coats`** in `director.gd`, like `_people`: eight undriven figures 1.1 m apart in a row, looks `Look.of` of the eight usual names with cuts 0 to 7, beards 0 to 3, builds 0 to 3 dealt out in turn. Pictures `_front`, `_back`, `_far` (10 m), `_sleeves` (own eyes, sword in hand). Prints `SHOT coats gpu %.1f ms` as `_desert` does.
- [ ] **Step 6: Look:** `tools/shot.sh OUT 1280x720 coats people figure fight arms`. Undressed people, raiders and guards are the same as in step 2. Robes differ at 10 m, no seam opens at armpit, neck or wrist, stout and broad read at once. Tune the constants above by eye, keep within ±50 %.
- [ ] **Step 7: Run** `tests/run.sh`, `tests/title.sh`, `tests/frames.sh` (slowest frames within 5 % of before). In `docs/PERFORMANCE.md` the texture becomes 59 x 128. In `docs/ART_GUIDE.md`, "People": where a look lives, that a new colour goes into `Look` and never into the shader. Commit `Looks: from ten bytes to the figure`.

### Task 3: Hair and beards

**Files:**
- Modify: `tools/blender/people.py` (`Person.add`, `Person.save`, `hair`, `beard`, `worker`), `assets/models/worker.glb` (made)
- Test: assertions in `people.py`, `tests/unit.gd` (`test_tags`)

**Interfaces:**
- Consumes: the folding of Task 2.
- Produces: `Person.tag = 0`, copied by `add` into each layer (fifth entry of `s.l`), written by `save` as alpha: 0 -> 1.0, else `tag / 32`. Tags 1 to 7: cut 0 to 6. Bald is cut 7, which no tag matches. Tags 9, 10, 11: beard 1, 2, 3. Brows, skin, robe, tools: 0. The cape keeps its own alpha. The tags are made in `hair` and `beard` themselves, so any other person built from them (`shamed` in feature 01) has every cut too.

What each looks like (locks and clumps by the helpers there, scalp under all of them is the body's own skin):

| Id | Cut | Shape |
|---|---|---|
| 0 | Tousled | today's `hair`, unchanged |
| 1 | Cropped | `dome` 4 mm thick, 220 short clumps lying forward, clear hairline |
| 2 | Curls | dome plus 150 coils of two turns, radius 9 to 14 mm, a round cloud 5 cm deep |
| 3 | Long | middle parting, 44 broad clumps straight to y 1.28, behind the shoulders |
| 4 | Braids | drawn back from the brow, two plaits of three strands over the shoulders to y 1.22, an end tied in the hair's light tone |
| 5 | Knot | drawn up, a knot of 4 cm behind the crown at y 1.72 that stays under and behind the halo, loose strands at the neck |
| 6 | Tonsure | a wreath of short hair round a bare crown, thick over the ears |

Beards: 1 is today's `beard`, unchanged. 2 Full: clumps along the jaw, 3.5 cm at the chin, moustache joined. 3 Long: to y 1.36, three broad locks that part at the end, moustache falling beside the mouth.

- Budget: all new pieces together at most 100 000 triangles in the full mesh (the worker has 304 000 now, 138 000 of them hair), none over 16 000. The file stays under 12 MB.
- Detail levels are made at import by welding points of equal place inside a surface. So `save` asserts that no two vertices of different tags in one material share a place rounded to 0.01 mm, and prints the triangles of each tag. Where it fails, push the later piece out by 0.05 mm. `Mats.plainer` keeps the vertex data and only picks shorter index lists, so tags survive in all four meshes. The hair surface passes 65 536 vertices: `plainer` already reads wide indices then.
- Joints: everything on `head` except what falls below y 1.42 (Long, Braids, Long beard), which is added with `joint=None` and gets the weights of the skin below it, like the neck locks today. All variants are ghosts for the baked shade, as hair is now.

- [ ] **Step 1: Write the failing test** `test_tags`: load `worker.glb`, collect `int(alpha * 32 + 0.5)` over the vertices of all surfaces but the cape's (UV.x ≥ 0.999). The set is exactly `{1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 32}`. The same for `Mats.plainer(mesh, off)` with each of `Figures.PLAIN[1..3]`, over the vertices its index lists still use. No triangle there joins two tags. `trooper` and `champion` hold only 32.
- [ ] **Step 2: Implement**, `DRAFT=1 python tools/blender/people.py worker` for shapes, then without `DRAFT`, then `godot --headless --path . --import` twice. See the test pass.
- [ ] **Step 3: Look:** `tools/look.sh OUT.png worker:180 worker:0`, then shot `coats`: every cut from front and back, at 3 m and 10 m, nobody with two cuts, no hair through the wrap, brows with every face. In your own eyes no hair hangs in the picture. The shadow has the chosen cut.
- [ ] **Step 4: Compare** `SHOT coats gpu` with the number of Task 2 on the same machine: at most 15 % more. If more, thin the clumps (`kids`) first. Run `tests/run.sh`. Commit `Looks: seven cuts and three beards`.

### Task 4: Your likeness

**Files:**
- Create: `scripts/client/look_view.gd` (`class_name LookView extends SubViewportContainer`), `scripts/client/look_page.gd` (`class_name LookPage extends HBoxContainer`)
- Modify: `scripts/client/ui.gd` (`swatches`, `turner`), `scripts/client/menu.gd` (`go`: the list on the first page and a case `"likeness"`), `scripts/client/features/coat.gd` (`page`, `draw_page`, `warm`), `scripts/client/director.gd` (`_ui`: the page joins the windows shown)
- Test: `tests/unit.gd` (`test_likeness`), `tests/ui.sh`, `tests/pad.sh`

**Interfaces:**
- Consumes: Tasks 1 to 3, `hud.open(id)`, pages in the pause menu.
- Produces:
  - `UI.swatches(colors: Array, i: int, f: Callable, s := 30.0) -> Control`: a row of plates with a plum line, the chosen one raised with a coral ring; `f(index)`; each is a focusable button, so controllers reach it. `i = -1`: none chosen
  - `UI.turner(names: Array, i: int, f: Callable, w := 150.0) -> Control`: arrow, name, arrow, runs in a circle
  - `LookView.new()`, `show_look(b: PackedByteArray)`: a `SubViewport` with its own world, 4x MSAA, one light, one `NativeFigures.setup(1)`, its own 59 x 1 joint image and copies of the worker's materials with `joints` set to it, so it works in the main menu without any world and never touches `Mats.joints`. The figure stands, breathes and turns once in 14 s; dragging turns it by hand
  - `LookPage.new(b: PackedByteArray, changed: Callable)`: left the view, 340 x 480, right the rows; `changed(bytes)` on every choice
  - `Feature.page()` -> `["coat", "Your likeness"]`

Rows, in this order, label left, control right: Skin (swatches), Face (turner "1" to "6"), Build, Hair (turners), Hair colour (swatches), Beard (turner), Robe (two rows of eight swatches of `ROBES`), Trim (swatches). Changing the colour of a robe worn after dyeing shows no swatch as chosen. No line of explanation. Window 876 x 604. In the main menu it is saved to `Settings.profile.look` by `Settings.save()`, in a world it goes through `wear`. The first time it opens it shows `Look.of(Settings.profile.name)`, or in a world what is worn.

- [ ] **Step 1: Write the failing test** `test_likeness`: `LookPage` with a list as `changed`: choosing swatch 3 of Skin gives bytes with `[0] == 3` and nothing else changed; the turner of Hair at 7 goes on to 0; Robe swatch 9 gives `Look.robe(Color(ROBES[9]))`.
- [ ] **Step 2: See it fail, implement, see it pass.** Menu: `["Your likeness", "likeness"]` between "Join a crew" and "Settings". `warm(stand)`: one `LookView` for the length of the cover, and the page through `Warm.TABS`' way.
- [ ] **Step 3: Look:** `--menushot likeness` and `tools/shot.sh OUT 1600x900 ui` with `EXTRA="--hud x --only coat"`. Nothing cut off, the figure stands on nothing but paper, light from the left like the rest of the interface.
- [ ] **Step 4: Run** `tests/ui.sh`, `tests/pad.sh` (the bot opens the page, moves over every row, changes one), `tools/check.sh`. Commit `Your likeness: a page to choose it on`.

### Task 5: Dye, two clients, words

**Files:**
- Create: `scripts/client/features/coat_eye.gd` (`class_name CoatEye extends SubViewport`), `tests/crew/coat.gd`
- Modify: `scripts/client/features/coat.gd` (`command`, `released`, `step`), `scripts/client/hud.gd` (`var bare := false`; `_draw_overlay` draws no dot and ring while it is true), `scripts/client/fx.gd` (`BURSTS.dye`), `tools/audio/synth.py` (`coat()`), `assets/audio/dye.ogg` (made), `tests/client_bot.gd` (`net`), `tests/net.sh`, `scripts/client/director.gd` (shot `dye`), `docs/GAME_DESIGN.md`, `docs/NETWORKING.md`, `README.md`
- Test: `tests/crew.sh coat`, `tests/net.sh`, `tests/unit.gd` (`test_dye`)

**Interfaces:**
- Consumes: `Feature.command("dye")` on press, `Feature.released("dye")` on letting go, `wear`, `worn`.
- Produces: `CoatEye.color` (last average), `CoatEye.look(on: bool)`; `Look.mean(px: PackedByteArray) -> Color` (RGBA8, any number of pixels); shot `dye`; sound `dye`; burst `dye`.

Sampling, without ever waiting for the card:
- `CoatEye` is a 9 x 9 viewport holding a `TextureRect` with the root viewport's texture, one texel to one, moved so that the middle of the window fills it. It is drawn only while K is held. Ten times a second `RenderingDevice.texture_get_data_async` on its texture; the callback averages 81 pixels into `color`. The answer is two or three frames old, which nobody sees. No `get_image()` during play.
- While K is held `hud.bare` is true, so nothing of the interface lies in the middle. The feature draws, on a control of its own over the interface, a ring of radius 11 with an empty middle and right above it a drop 26 px tall in the sampled colour (after `Look.robe`, so you see what you will get) with a line in `UI.BONE`. The prompt under the crosshair stays hidden.
- A person under the crosshair (the ray from the camera passes within 0.45 m of the line from their feet to 1.8 m, nearer than the ground and buildings, up to 40 m): the drop is `Look.robe_of(worn(id))`, never the picture.
- No screen (`DisplayServer.get_name() == "headless"` or no `RenderingDevice`): the building aimed at gives `Mats.SLOTS[slot][1]` of the material with most triangles in `Mats.model(b.type)`; ground gives `Color("8fbf6a")` on grass and `Color("fbe0c0")` on rock, sky `Color("9fd0f2")`.
- Letting go: less than 0.12 s held or no colour yet does nothing. Else `wear(Look.dyed(worn(me), color), true)`, burst `dye` at the chest, sound `dye`. Dyeing works while seated, not while fallen or with a window open.
- `BURSTS.dye`: 14 drops of `water` with the numbers of `splash`, half as fast. `dye.ogg`, 0.7 s, by `python tools/audio/synth.py coat` (add `coat` to the dictionary at the file's end): a small splash, three rising `drop`s, and wet linen wrung once (`filt(noise, 400, 2200)` under a `sin²`), peak 0.45.

- [ ] **Step 1: Write the failing tests.** `test_dye`: `Look.mean` of 81 pixels, 40 white and 41 plum, within 1/255 of the average, empty gives white; `Look.dyed` changes bytes 6 to 8 only; pure white, black and `ff0000` come out allowed. Crew scene `tests/crew/coat.gd`: the host holds K at a building until `CoatEye.color` stands and lets go; within 1 s the guest's `feature("coat").worn(host)` equals the host's own; the guest aims at the host with K and wears the host's robe; the host sees it; the guest sends 12 looks in 1 s, and the host's world ends with the twelfth.
- [ ] **Step 2: See them fail, implement, see them pass:** `tests/run.sh test_dye`, `tests/crew.sh coat` three times.
- [ ] **Step 3: `tests/net.sh`:** each bot wears `Look.dyed(Look.of(name), <a random colour>)` at second 6 of `net()`; its report gains `looks` = hash of `[name, worn as hex]` sorted by name; the Python part fails with "people look different" if they are not all equal.
- [ ] **Step 4: Look:** shot `dye`: own view of a lily with K held (drop beside the middle, colour of the petals), then after letting go from behind, robe and wrap in that colour, splash in the air.
- [ ] **Step 5: Run** `tests/net.sh`, `tests/frames.sh`, `tests/feel.sh`, `tests/opening.sh`, `tests/pad.sh`, `tests/run.sh`.
- [ ] **Step 6: Words.** `README.md`, keys: "K | hold: pick a colour, let go: dye your robe" and `X (Square)` under View. `docs/GAME_DESIGN.md`, a line in the table of pillars: "Bring friends: everybody has a likeness and may dye their robe to match a wall, a lily or a friend". `docs/NETWORKING.md`: message `look`, action `look`. Commit `Dye: hold K, let go`.

## Departures from the spec

- **Sampling on another player** gives the colour of their robe and not of the wool wrap that covers half of it: the wrap is always a step deeper than the robe (`× 0.80`), so both follow one colour.
- **A look sent on joining** wins over the one the world kept, but only from players who have chosen one. Whoever never opened the page nor dyed keeps what the world knows, or `Look.of(name)`.
- **The third person's drop of dye** (burst and sound) needs to know that a look came from dyeing: action and message carry one bool more than ten bytes.
- **`Look.of` differs for the eight usual names** in the robe by a tested distance. For any two other names it may give the same robe: there are 16.
