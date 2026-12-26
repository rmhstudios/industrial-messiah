class_name Look
## What a pilgrim looks like, as a short row of numbers: small enough for the wire and the settings file, and whatever arrives can be made
## valid with `clean`. New choices go to the END of a list, or everybody's hair changes. The models are made in tools/blender/wear.py.

const VERSION := 1
enum { VER, HAIR, BEARD, ROBE, CROWN, LIGHT, CLOAK, SKIN, HAIRC, LINEN, WOOL, CORD, CLOAKC, BANDC, LIGHTC, TRIM, TRIMC, TALL, BROAD, WIDE, JAW, CHIN, CHEEK, NOSE, EYES, LIPS, BROW, VOLUME, LENGTH, BEARDL, SIZE }
const MID := 10   ## sliders run from 0 to 20, the middle is the shape as modelled

## model ("" for none), what it is called, and for hair: how much thicker than usual it lies under a crown, and the height its length hangs from (0: it does not)
const HAIRS := [["hair_waves", "Waves", 0.0, 1.60], ["hair_long", "Long", 0.0, 1.455], ["hair_bob", "Bob", 0.003, 1.62], ["hair_curls", "Curls", 0.015, 0.0], ["hair_crop", "Cropped", -0.008, 0.0], ["hair_knot", "Knot", -0.010, 0.0], ["hair_braid", "Plait", -0.009, 1.46], ["hair_locks", "Locks", 0.0, 1.62], ["hair_coils", "Coils", 0.030, 0.0], ["hair_tonsure", "Tonsure", -0.007, 0.0], ["", "Bare", -0.023, 0.0]]
const BEARDS := [["beard_short", "Short"], ["beard_full", "Full"], ["beard_long", "Long"], ["beard_moustache", "Moustache"], ["beard_goatee", "Goatee"], ["", "Shadow"], ["", "Smooth"]]
const ROBES := [["robe_scholar", "Scholar"], ["robe_plain", "Linen"], ["robe_sash", "Sash"], ["robe_stole", "Stole"], ["robe_coat", "Coat"], ["robe_shepherd", "Shepherd"]]
const CROWNS := [["", "None"], ["crown_cord", "Cord"], ["crown_olive", "Olive"], ["crown_blossom", "Blossom"], ["crown_circlet", "Circlet"], ["crown_wrap", "Wrap"], ["crown_hood", "Hood"]]
const LIGHTS := [["light_cross", "Rays"], ["light_ring", "Ring"], ["light_twin", "Twin"], ["light_sun", "Sun"], ["light_stars", "Stars"], ["", "None"]]
const CLOAKS := [["", "None"], ["cloak", "Cloak"]]
const TRIMS := [["", "Plain"], ["", "Band"], ["", "Lines"], ["", "Key"], ["", "Waves"], ["", "Stars"], ["", "Leaves"]]
const PARTS := {HAIR: HAIRS, BEARD: BEARDS, ROBE: ROBES, CROWN: CROWNS, LIGHT: LIGHTS, CLOAK: CLOAKS}   ## in the order NativeFigures.dress wants them

const SKINS := ["ea9f74", "eec3a8", "eeb08c", "dc9562", "c27c50", "9c5f42", "774736", "573329", "d9cbc8", "f0c879"]
const HAIRCS := ["ab6a46", "40313c", "603f36", "7d4a35", "b96440", "e0905a", "eac583", "f7f0e6", "c3c4d2", "c9b4ee", "f2acba", "9fc6ea", "a2cba6"]
const CLOTHS := ["fff6e6", "f7c496", "f7bac3", "aecff3", "cebcf3", "b9dab4", "ffe5a2", "ace2d5", "f4a592", "858cca", "a581ac", "a9a86e", "c07f62", "cfc7bf", "8d6656", "5b5e82"]
const LIGHTCS := ["ffe6a0", "fffaf0", "ffc4cd", "bfe0ff", "dccaff", "c9f5dd"]
const COLOURS := {SKIN: SKINS, HAIRC: HAIRCS, LINEN: CLOTHS, WOOL: CLOTHS, CORD: CLOTHS, CLOAKC: CLOTHS, BANDC: CLOTHS, TRIMC: CLOTHS, LIGHTC: LIGHTCS}
const CHOICES := {HAIR: HAIRS, BEARD: BEARDS, ROBE: ROBES, CROWN: CROWNS, LIGHT: LIGHTS, CLOAK: CLOAKS, TRIM: TRIMS}

## The pilgrim everybody begins as.
static func plain() -> PackedByteArray:
	var b := PackedByteArray(); b.resize(SIZE); for i in range(TALL, SIZE): b[i] = MID
	b[VER] = VERSION; b[WOOL] = 1; b[CORD] = 12; b[CLOAKC] = 4; b[BANDC] = 1; b[TRIMC] = 9; return b
## Whatever came in, as a look that exists. Never fails.
static func clean(v: Variant) -> PackedByteArray:
	var r := plain(); if not v is PackedByteArray or v.is_empty() or v[VER] > VERSION: return r
	for i in range(1, mini(v.size(), SIZE)): r[i] = mini(v[i], span(i) - 1)
	return r
static func span(i: int) -> int: return CHOICES[i].size() if CHOICES.has(i) else COLOURS[i].size() if COLOURS.has(i) else 21
static func to_text(b: PackedByteArray) -> String: return clean(b).hex_encode()
static func from_text(s: Variant) -> PackedByteArray: return clean((s as String).hex_decode() if s is String and s.length() % 2 == 0 and s.is_valid_hex_number() else null)
## Pilgrims to begin from.
const SAINTS := [["Pilgrim", {}],
	["Shepherd", {HAIR: 3, HAIRC: 2, BEARD: 1, ROBE: 5, SKIN: 3, CROWN: 1, WOOL: 11, CORD: 14, LIGHT: 1}],
	["Gardener", {HAIR: 6, HAIRC: 4, BEARD: 6, ROBE: 2, SKIN: 1, CROWN: 3, WOOL: 5, TRIM: 6, TRIMC: 11, LIGHT: 0, JAW: 5, CHIN: 6, LIPS: 14, EYES: 13, BROAD: 5, TALL: 6, BROW: 5}],
	["Scribe", {HAIR: 9, HAIRC: 7, BEARD: 2, ROBE: 3, SKIN: 2, WOOL: 9, TRIM: 3, TRIMC: 6, LIGHT: 3, CHEEK: 5, NOSE: 14}],
	["Singer", {HAIR: 7, HAIRC: 1, BEARD: 4, ROBE: 4, SKIN: 6, CROWN: 4, WOOL: 4, CORD: 6, TRIM: 5, TRIMC: 6, LIGHT: 4, LIPS: 14}],
	["Weaver", {HAIR: 8, HAIRC: 1, BEARD: 6, ROBE: 0, SKIN: 5, CROWN: 5, BANDC: 8, WOOL: 8, CORD: 6, TRIM: 2, TRIMC: 12, LIGHT: 1, JAW: 6, CHIN: 7, LIPS: 15, EYES: 13, BROAD: 6, TALL: 8, BROW: 6}]]
static func saint(i: int) -> PackedByteArray:
	var b := plain(); for k: int in SAINTS[i][1]: b[k] = SAINTS[i][1][k]
	return b
## Small pictures of the choices, made with tools/looks.sh: a row for each list, the ready-made pilgrims (SIZE) in the last.
const ROWS := [HAIR, BEARD, ROBE, CROWN, LIGHT, CLOAK, TRIM, SIZE]; const CELL := 128
static func picture(i: int, k: int) -> Texture2D:
	var a := AtlasTexture.new(); a.atlas = load("res://assets/ui/likeness.png"); a.region = Rect2(k * CELL, ROWS.find(i) * CELL, CELL, CELL); return a
## -1 to 1
static func slide(b: PackedByteArray, i: int) -> float: return (b[i] - MID) / float(MID)
## How much thicker than usual the hair lies under a crown, in metres.
static func bulk(b: PackedByteArray) -> float: return HAIRS[b[HAIR]][2] + (0.010 * slide(b, VOLUME) if b[HAIR] != 10 else 0.0)
static func tall(b: PackedByteArray) -> float: return 1.0 + 0.07 * slide(b, TALL)
static func broad(b: PackedByteArray) -> float: return 1.0 + (0.16 if b[BROAD] > MID else 0.09) * slide(b, BROAD)

## Any pilgrim at all, but one whose colours go together. seed: the same number gives the same one.
static func any(seed: int) -> PackedByteArray:
	var g := RandomNumberGenerator.new(); g.seed = hash(seed); var b := plain()
	b[HAIR] = g.randi() % HAIRS.size(); b[SKIN] = g.randi() % 8; b[HAIRC] = g.randi() % 9 if g.randf() < 0.85 else 9 + g.randi() % 4; b[BEARD] = g.randi() % BEARDS.size() if g.randf() < 0.55 else 6; b[ROBE] = g.randi() % ROBES.size()
	b[CROWN] = 0 if g.randf() < 0.45 else 1 + g.randi() % (CROWNS.size() - 1); b[LIGHT] = g.randi() % (LIGHTS.size() - 1); b[LIGHTC] = 0 if g.randf() < 0.5 else g.randi() % LIGHTCS.size(); b[CLOAK] = int(g.randf() < 0.25)
	var set_: Array = [[0, 3, 12, 9], [0, 4, 14, 10], [0, 5, 11, 12], [13, 2, 14, 10], [0, 8, 12, 12], [6, 1, 12, 14], [3, 0, 9, 9], [2, 0, 10, 10], [5, 0, 11, 11], [7, 13, 14, 9], [4, 0, 9, 9], [0, 1, 12, 9]][g.randi() % 12]
	b[LINEN] = set_[0]; b[WOOL] = set_[1]; b[CORD] = set_[2]; b[TRIMC] = set_[3]; b[BANDC] = set_[1]; b[CLOAKC] = set_[1]; b[TRIM] = 0 if g.randf() < 0.35 else 1 + g.randi() % (TRIMS.size() - 1)
	for i in range(TALL, SIZE): b[i] = clampi(MID + int(g.randfn(0.0, 3.2)), 0, 20)
	return b
