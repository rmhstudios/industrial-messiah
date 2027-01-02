class_name Figures
extends Node3D
## Everyone on two legs. Posed in Rust, skinned on the GPU, drawn with one MultiMesh per model.
## Pilgrims put on parts: hair, beard, raiment, crown, light, cloak. See `wear` and docs/ART_GUIDE.md, "Your likeness".

const ROWS := 128; const WIDTH := 55   ## texels of a figure: 16 joints, what it holds, two hands
enum { IDLE = 0, SNEAK = 3, LIGHT, HEAVY, BLOCK, DODGE, MINE, STAGGER, WIND, DEAD, RIDE, FALL, SIT, KNEEL, AIM, PLACE, USE, CARRY, CARRIED, TUMBLE, FLOAT, SMITE, POUND, CLIMB, SWIM, SLIDE, WALL_L, WALL_R, VAULT, HANG }
const WAVE := 16; const NOD := 17; const BOW := 18; const CHEER := 19; const CALL := 20; const REST := 21   ## signs, in the byte of what only a weapon can, see `Data.GESTURES`
enum { LAMP = 3, PICK, STAKE, JAWBONE, TABLETS, ARMFUL }   ## what hands can hold besides nothing, a blade (1) and a pan (2). ARMFUL: both arms out, a feature draws what is on them
const KIND := {worker = 0, raider = 1, duelist = 1, gunner = 1, saboteur = 1, guard = 0, champion = 2, chief0 = 2, chief1 = 2, chief2 = 2, chief3 = 2}
## Metres a body may differ from its full shape, from close by to far away, and last the one that only casts shadows. See NativeFigures.watch.
const PLAIN := [0.0, 0.006, 0.016, 0.03, 0.06, 0.09]
const UNTIL := [3.0, 8.0, 16.0, 32.0]   ## metres up to which each is drawn, at model detail 1 and a normal lens: where it is a pixel and a half off at 1080p
var nat := NativeFigures.new(); var rids: Array[RID] = []; var _worn: Array[Node3D] = []; var _racks: Array[Node3D] = []   ## the nodes of `rids` and of the weapons. Hidden while nobody has them
var img: Image; var arc := MeshInstance3D.new()

func _ready() -> void:
	nat.setup(ROWS); img = Image.create_empty(WIDTH, ROWS, false, Image.FORMAT_RGBAF)
	if Mats.joints == null: Mats.joints = ImageTexture.create_from_image(img); Mats.capes = ImageTexture.create_from_image(Image.create_empty(357, 25, false, Image.FORMAT_RGBAF))   # once for as long as the game runs: every material keeps the one it was made with, and a second world or the mirror in the menu shares the materials
	_paint = Image.create_empty(16, LOOKS, false, Image.FORMAT_RGBAH); _row(0, Look.plain())
	if Mats.guise == null: Mats.guise = ImageTexture.create_from_image(_paint)
	_model("worker", 1); _model("trooper"); _model("champion")
	_armoury()
	nat.usual(_parts(Look.plain(), PackedInt32Array(), true)); _part(Look.ROBE, LEAVES, true); for i: int in [Look.ROBE, Look.CROWN]: _part(i, LINEN[i], true)
	var am := ShaderMaterial.new(); am.shader = load("res://shaders/arc.gdshader"); am.set_shader_parameter("noise_t", Mats.tex("noise")); arc.mesh = ArrayMesh.new(); arc.material_override = am; arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; arc.extra_cull_margin = 4.0; add_child(arc)
## A mesh for each of PLAIN, that everybody shares who wears this.
func _model(n: String, part := 0, hang := 0.0) -> void:
	var full: ArrayMesh = Mats.model(n, true, part, hang)[0].mesh
	for off: float in PLAIN:
		var m := Mats.multi(Mats.plainer(full, off) if off > 0.0 else full, ROWS); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if off == PLAIN[-1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); m.visible = false; add_child(m); _worn.append(m); rids.append(m.multimesh.get_rid())

# ---- what they strike with. One MultiMesh for each kind of weapon, set into the hand or onto the back by NativeFigures, the tier hidden or shown per corner
const ARMS := ["sword", "gideon", "abishai", "breaker", "fang"]   ## in the order of their numbers, see Data.WEAPONS
func _armoury() -> void:
	var list: Array[RID] = []
	for n: String in ARMS:
		var near := Figures.arm_mesh(n); var far := Figures.arm_mesh(n + "_far")
		for q: Array in [[near, false], [far, false], [far, true]]:
			var m := Mats.multi(q[0], ROWS); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if q[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); m.visible = false; add_child(m); _racks.append(m); list.append(m.multimesh.get_rid())
	nat.armoury(list)
## The model of a weapon with surfaces that know about tiers.
static func arm_mesh(n: String) -> Mesh:
	var mesh: Mesh = Mats.model("arms/" + n)[0].mesh
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as ShaderMaterial
		if m and m.shader.resource_path.ends_with("leaf.gdshader"): m = Mats.slot("lilac")   # the fang towards its point: milk that grows clear, not a leaf
		if m and m.shader.resource_path.ends_with("surf.gdshader"): mesh.surface_set_material(i, _armed(m, n.trim_suffix("_far")))
	return mesh
const HALF := {sword = 0.045, gideon = 0.052, abishai = 0.046, breaker = 0.055, fang = 0.022}   ## metres from the middle of a blade to its edge
static var _arm_shader: Shader; static var _arm_mats := {}
## The surface of everything else, with three things changed: a corner whose tiers (UV2) do not hold this one folds away, the alpha of a corner says where it cuts and
## is not the radius of a cable, and what is set into the blade is seen in it, see shaders/imbued.gdshaderinc. Made from the one source, so it stays painted like the rest.
static func _armed(of: ShaderMaterial, n: String) -> ShaderMaterial:
	var key := [of, HALF[n]]; if _arm_mats.has(key): return _arm_mats[key]
	if _arm_shader == null:
		var code: String = (load("res://shaders/surf.gdshaderinc") as ShaderInclude).code
		for q: Array in [["!own && c.z > 0.5", "false"], ["COLOR.a < 0.99 && !IN_SHADOW_PASS", "false"],
			["VERTEX = to + r * (VERTEX - from); NORMAL = r * NORMAL;", "VERTEX = to + r * (VERTEX - from); NORMAL = r * NORMAL; imb = ivec2(int(mod(c.y, 16.0)), int(c.y / 16.0)); arm_cut = COLOR.a;\n\tif (c.x < UV2.x - 0.5 || c.x > UV2.y + 0.5) { VERTEX = vec3(0.0); }"],
			["moon * dark * (0.7 + 0.3 * wn.y);", "moon * dark * (0.7 + 0.3 * wn.y);\n\tif (imb.x > 0) { vec3 a = ALBEDO, e = EMISSION, cut; float r = ROUGHNESS, m = METALLIC; imbued(op, n, UV, arm_cut, a, e, r, m, cut); NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(mat3(bx, by, bz) * cut, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0)); ALBEDO = a; EMISSION = e; ROUGHNESS = r; METALLIC = m; }"]]:
			assert(code.contains(q[0]), "surf.gdshaderinc changed under the weapons: " + q[0]); code = code.replace(q[0], q[1])
		_arm_shader = Shader.new(); _arm_shader.code = "shader_type spatial;\nrender_mode cull_back, diffuse_burley, specular_schlick_ggx;\nvarying float arm_cut;\n" + code.replace("void vertex()", (load("res://shaders/imbued.gdshaderinc") as ShaderInclude).code + "\nvoid vertex()")
	var m := of.duplicate() as ShaderMaterial; m.shader = _arm_shader; for k: String in ["dust", "settle", "anim"]: m.set_shader_parameter(k, 0 if k == "anim" else 0.0)
	m.set_shader_parameter("half_wide", HALF[n]); m.set_shader_parameter("block", n == "breaker"); m.set_shader_parameter("smooth_", {breaker = Color("ad9d80"), fang = Color("c9b99c")}.get(n, Color("787e98"))); _arm_mats[key] = m; return m

# ---- what they wear. Every part is a model of its own that is loaded when somebody first puts it on
const LOOKS := 64   ## rows of colours: 0 the pilgrim as modelled, then one for each who chose
const GPART := {Look.HAIR: 2, Look.BEARD: 3, Look.ROBE: 6, Look.CROWN: 4, Look.LIGHT: 5, Look.CLOAK: 7}; const FLAGS := {Look.HAIR: 1, Look.BEARD: 1, Look.ROBE: 0, Look.CROWN: 1, Look.LIGHT: 5, Look.CLOAK: 2}   ## see NativeFigures.part
const LEAVES := ["robe_leaves"]   ## not in Look.ROBES: nobody chooses it
const LINEN := {Look.ROBE: ["robe_linen"], Look.CROWN: ["crown_linen"], Look.HAIR: ["", "", 0.0, 0.0], Look.BEARD: [""], Look.CLOAK: [""]}   ## nor these, see `wrap`
var _linen := {}   ## who wears it
var bare := false   ## everybody goes in fig leaves
static var cloaks := 0   ## for films: 1 a cloak for everybody, 2 for every second one
var _paint: Image; var _made := {}; var _coming := {}; var _on := {}; var _rows := {}
## Dresses somebody. Parts that are still being read from disk are put on as soon as they are there, until then the old ones stay on.
## key: whose colours these are. Figures with the same key share them.
func wear(fig: int, look: PackedByteArray, key: Variant) -> void:
	if fig < 0: return
	look = Look.clean(look); if cloaks == 1 or (cloaks == 2 and fig % 2): look[Look.CLOAK] = 1
	var row: int = _rows.get(key, 0); if not row: row = range(1, LOOKS).filter(func(i): return not _rows.values().has(i)).front() if _rows.size() < LOOKS - 1 else 1 + absi(hash(key)) % (LOOKS - 1); _rows[key] = row
	_tint(row, look, key); Mats.guise.update(_paint); var o: Dictionary = _on.get(fig, {}); var p := _parts(look, o.get("parts", PackedInt32Array()), false, _linen.has(key)); _on[fig] = {look = look, parts = p, row = row, key = key}; nat.dress(fig, p, row, Look.tall(look), Look.broad(look))
## Fig leaves for everybody in place of robe and cloak, or back into what they wear. Hair, beard, crown, light, skin and shape stay theirs.
func dress(on: bool) -> void:
	if bare == on: return
	bare = on; nat.usual(_parts(Look.plain(), PackedInt32Array(), true)); for f: int in _on: _again(f)
func _again(f: int) -> void: var o: Dictionary = _on[f]; o.parts = _parts(o.look, o.parts, false, _linen.has(o.key)); nat.dress(f, o.parts, o.row, Look.tall(o.look), Look.broad(o.look))
func look_of(fig: int) -> PackedByteArray: return _on[fig].look if _on.has(fig) else Look.plain()
func undress(fig: int) -> void:
	if _on.has(fig): var k: Variant = _on[fig].key; _on.erase(fig); if not _on.values().any(func(o): return str(o.key) == str(k)): _rows.erase(k)
func _parts(look: PackedByteArray, before: PackedInt32Array, now := false, wrapped := false) -> PackedInt32Array:
	var r := PackedInt32Array(); var i := 0
	for slot: int in Look.PARTS:
		var n: Array = Look.PARTS[slot][look[slot]]; if bare: n = LEAVES if slot == Look.ROBE else [""] if slot == Look.CLOAK else n
		if wrapped: n = LINEN.get(slot, n)
		var p := _part(slot, n, now) if n[0] else 0; r.append(p if p >= 0 else (before[i] if i < before.size() else 0)); i += 1
	return r
func _part(slot: int, n: Array, now: bool, arrived := false) -> int:   ## -1: on its way
	var name_: String = n[0]; if _made.has(name_): return _made[name_]
	var path := "res://assets/models/wear/%s.glb" % name_
	if not now:
		if not _coming.has(name_): ResourceLoader.load_threaded_request(path); _coming[name_] = [slot, n]; return -1
		if not arrived: return -1   # only `_arrive` puts it on, for all who wait for it at once
		var st := ResourceLoader.load_threaded_get_status(path); if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return -1
		if st != ResourceLoader.THREAD_LOAD_LOADED: _made[name_] = 0; push_error("cannot load " + path); return 0
		_keep.append(ResourceLoader.load_threaded_get(path)); _coming.erase(name_)
	_model("wear/" + name_, GPART[slot], n[3] if slot == Look.HAIR else 1.585 if slot == Look.BEARD else 0.0); _made[name_] = nat.part(FLAGS[slot]); return _made[name_]
var _keep := []
func _arrive() -> void:   ## one a frame, so nobody sees it
	for k: String in _coming:
		if ResourceLoader.load_threaded_get_status("res://assets/models/wear/%s.glb" % k) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_part(_coming[k][0], _coming[k][1], false, true); for f: int in _on: _again(f)
		return
## Is everything on that was asked for?
func dressed() -> bool: return _coming.is_empty()
func _row(row: int, b: PackedByteArray, soiled := false, wrapped := false) -> void:
	var c := func(i: int) -> Color: return (Look.linen_of(b) if i == Look.LINEN else Look.robe_of(b) if b[Look.DYE] and i in [Look.robe(b), Look.CLOAKC, Look.BANDC] else Color(Look.COLOURS[i][b[i]] as String)).srgb_to_linear()
	var own := func(n: String) -> Color: return (Mats.SLOTS[n][1] as Color).srgb_to_linear()
	var skin: Color = c.call(Look.SKIN); var hair: Color = c.call(Look.HAIRC); var s0: Color = own.call("skin"); var h0: Color = own.call("hair"); var as_ := func(k: Color, from: Color, to: Color) -> Color: return Color(k.r * to.r / from.r, k.g * to.g / from.g, k.b * to.b / from.b)
	var lip: Color = as_.call(skin, s0, own.call("lip")); var stub: Color = as_.call(skin, s0, own.call("stubble")) if b[Look.HAIRC] == 0 else skin.lerp(hair, 0.34); if b[Look.BEARD] == 6 or b[Look.BEARD] == 3: stub = skin
	var light: Color = as_.call(hair, h0, own.call("hairlight")); light = Color(minf(light.r, 1.0), minf(light.g, 1.0), minf(light.b, 1.0)); var sl := func(i: int) -> float: return Look.slide(b, i)
	var L := [[skin, 0.0], [lip, Look.bulk(b)], [stub, {5: 1.0, 6: 2.0}.get(b[Look.CROWN], 0.0)], [hair, sl.call(Look.VOLUME)], [light, sl.call(Look.LENGTH)], [c.call(Look.LINEN), sl.call(Look.BEARDL)], [c.call(Look.WOOL), 0.0], [c.call(Look.CORD), 0.0], [c.call(Look.CLOAKC), 0.0], [c.call(Look.BANDC), 0.0], [c.call(Look.LIGHTC), 0.0], [c.call(Look.TRIMC), float(b[Look.TRIM])],
		[Color(sl.call(Look.WIDE), sl.call(Look.JAW), sl.call(Look.CHIN)), sl.call(Look.CHEEK)], [Color(sl.call(Look.NOSE), sl.call(Look.EYES), sl.call(Look.LIPS)), sl.call(Look.BROW)]]
	if soiled: for i in [3, 4, 5, 6, 7, 8, 9, 11]: L[i][0] = (L[i][0] as Color).lerp(SLIME.srgb_to_linear(), 0.45)
	if wrapped: for i in [5, 6, 7, 9, 11]: L[i][0] = Color("efe2c8" if i == 5 else "c8ad80").srgb_to_linear()
	if wrapped: L[1][1] = 0.0; L[2][0] = skin; L[11][1] = 0.0   # wound on the bare head, and no hem has a pattern
	for i in L.size(): var q: Color = L[i][0]; q.a = L[i][1]; _paint.set_pixel(i, row, q)

const SLIME := Color("b58ad8"); var _soiled := {}   ## whose clothes are full of it, see `soil`
## What a serpent coughs up is covered with slime: a colour over all that somebody wears and over their hair. Nothing of it is kept in their look.
func soil(key: Variant, on: bool) -> void: _mark(_soiled, key, on)
## The linen of the grave for one person, in place of raiment, cloak, crown, hair and beard: John 11:44. It wins over fig leaves, takes no dye, and
## no slime sticks to it. Not kept in their look either.
func wrap(key: Variant, on: bool) -> void: _mark(_linen, key, on)
func _mark(l: Dictionary, key: Variant, on: bool) -> void:
	if l.has(key) == on: return
	if on: l[key] = true
	else: l.erase(key)
	for f: int in _on: if str(_on[f].key) == str(key): _tint(_on[f].row, _on[f].look, key); _again(f)
	Mats.guise.update(_paint)
func _tint(row: int, look: PackedByteArray, key: Variant) -> void: _row(row, look, _soiled.has(key) and not _linen.has(key), _linen.has(key))

## How brightly the halo and the eyes of somebody shine beyond their own light, 0 to 1.
func shine(key: Variant, v: float) -> void:
	var row: int = _rows.get(key, 0); if not row: return
	var c := _paint.get_pixel(10, row); v = snappedf(clampf(v, 0.0, 1.0), 0.0625); if is_equal_approx(c.a, v): return
	c.a = v; _paint.set_pixel(10, row, c); Mats.guise.update(_paint)
## How wide it sees up to the corners, as a tangent with a little to spare, and how much further away than usual somebody is drawn in detail.
static func lens(c: Camera3D) -> Vector2:
	if c == null: return Vector2(1.0, 1.0)
	var h := tan(deg_to_rad(c.fov) * 0.5); var v := c.get_viewport().get_visible_rect().size; return Vector2(h * sqrt(1.0 + pow(v.x / maxf(v.y, 1.0), 2.0)) * 1.2, float(Settings.v.lod) * 0.7 / h)
static var _drawn_by := 0
var close := 0.0   ## up to here everybody is drawn in full, whatever UNTIL says: your own body from behind
var turned := 0.0   ## where from the wind blows, in radians from where it always does: before a storm and in it, see World.omen
var gust := 0.0   ## wind on cloth without sand in the air, for the trailer
## dt: how far the movements go on. real: seconds that passed for whoever watches, which sets when a pose is drawn anew.
func update(dt: float, cam: Vector3, storm := 0.0, real := -1.0) -> void:
	if _coming: _arrive()
	if _drawn_by != get_instance_id(): _drawn_by = get_instance_id(); Mats.guise.update(_paint)   # another stage has painted its own people since
	Probe.go(); nat.draw(real if real >= 0.0 else dt, 12.0 if Settings.v.drawn else 0.0)
	nat.blow(Vector3(0.86, 0.0, 0.51).rotated(Vector3.UP, turned) * lerpf(2.2, 15.0, maxf(storm, gust)))   # the way the sand streams, see sand.gdshader
	var c := get_viewport().get_camera_3d()
	if c: var l := lens(c); var full := minf(close, 14.0); nat.watch(-c.global_basis.z, l.x, PackedFloat32Array(UNTIL.map(func(m: float) -> float: return maxf(m * l.y, full))))
	Probe.lap("f draw"); var jb: PackedByteArray = nat.update(dt, cam, Settings.v.crowd, rids, ROWS)
	for k in nat.turned(): var m: Node3D = _worn[k] if k >= 0 else _racks[-1 - k]; m.visible = not m.visible
	Probe.lap("f update"); Mats.joints.update(Image.create_from_data(WIDTH, ROWS, false, Image.FORMAT_RGBAF, jb)); Probe.lap("f joints")
	Mats.capes.update(Image.create_from_data(357, 25, false, Image.FORMAT_RGBAF, nat.capes()))
	Probe.lap("f capes"); var a: Array = nat.arcs(); var am: ArrayMesh = arc.mesh; if am.get_surface_count(): am.clear_surfaces()
	if a: var q := []; q.resize(Mesh.ARRAY_MAX); q[Mesh.ARRAY_VERTEX] = a[0]; q[Mesh.ARRAY_TEX_UV] = a[1]; q[Mesh.ARRAY_COLOR] = a[2]; q[Mesh.ARRAY_INDEX] = a[3]; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
