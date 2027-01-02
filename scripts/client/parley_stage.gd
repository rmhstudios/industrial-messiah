class_name ParleyStage
extends Node
## Where whoever speaks for a house stands while you bargain with it: a world of its own with a piece of his hall behind him, and him in it, large and alive.
## One viewport for all four houses, drawn only while somebody looks. `face` is what a window shows of it. Everything is made in `make`, behind the loading cover.
## Nothing here may touch what the world shares: no SkyView, which writes shader globals, and the steward's people are not posed into `Mats.joints`.

const View := preload("res://scripts/client/captain_view.gd")
const HIGH := 900   ## pixels at most
const FOV := 30.0
const LENGTH := {speak = 2.8, yes = 2.2, no = 2.4, threat = 2.8}   ## seconds of each gesture, `hear` goes on for ever
const STEWARD := 1.06   ## how much larger than a man the steward is
## For each house. turn: how far he stands from facing you, in radians. shift: how far aside he stands. low and high: what of him fills the picture, as parts of
## his own height (`c`, times a man). light: of the fire in his hall, dark: of what lies behind everything, lit: how much the hall is seen,
## eye: how high you look from, 0 at the bottom of the picture and 1 at its top. face: a lamp before his face. wall: the colour the hall is seen in. rim: of
## the light on his edges, where it is not the house's own. The halls are all as dark as each other: what differs is who stands in them.
## set: [model, x, y, z, turned in quarters, size], all in metres, him at 0 and you towards +z. What a keep lays on a wall looks to -z: two quarters.
const HALL := [
	{turn = -0.30, shift = 0.05, low = 0.92, high = 2.10, eye = 0.20, face = 0.6, sun = 0.95, white = 0.66, light = Color("ff9a4a"), dark = Color("150c12"), wall = Color("8a5a70"), floor = "keeps/floor_a", lit = 0.14,
		set = [["keeps/wall_a", -6.0, 0.0, -6.7, 2, 1.3], ["keeps/wall_a", -3.4, 0.0, -6.7, 2, 1.3], ["keeps/wall_b", -0.8, 0.0, -6.9, 2, 1.3], ["keeps/wall_a", 1.8, 0.0, -6.7, 2, 1.3], ["keeps/wall_c", 4.4, 0.0, -6.7, 2, 1.3],
			["keeps/wall_a", -3.4, 2.9, -7.1, 2, 1.3], ["keeps/wall_a", -0.8, 2.9, -7.1, 2, 1.3], ["keeps/wall_a", 1.8, 2.9, -7.1, 2, 1.3],
			["keeps/pillar", -3.9, 0.0, -3.0, 0, 1.25], ["keeps/pillar", 3.9, 0.0, -3.0, 0, 1.25], ["keeps/hanging", -1.9, 2.3, -6.7, 2, 1.6], ["keeps/shield", 2.2, 0.8, -6.3, 2, 1.4], ["keeps/horn", -5.2, 0.0, -2.0, 1, 0.8], ["camps/banner", 2.9, 0.0, -2.6, 0, 1.15],
			["camps/brazier", -3.3, 0.0, -1.3, 0, 1.0], ["keeps/bones", 2.3, 0.0, -0.6, 0, 1.2]], flames = [Vector3(-3.3, 2.6, -1.3)]},
	{turn = -0.52, shift = 0.02, low = 0.20, high = 2.22, eye = 0.3, face = 0.4, sun = 1.15, haze = 7.5, light = Color("ffc87a"), dark = Color("0c0f22"), wall = Color("46508c"), floor = "keeps/agag_floor_a", lit = 0.04,
		set = [["keeps/agag_wall_a", -4.0, 0.0, -5.0, 2, 1.0], ["keeps/agag_wall_b", -2.0, 0.0, -5.0, 2, 1.0], ["keeps/agag_wall_a", 0.0, 0.0, -5.0, 2, 1.0], ["keeps/agag_wall_b", 2.0, 0.0, -5.0, 2, 1.0], ["keeps/agag_wall_a", 4.0, 0.0, -5.0, 2, 1.0],
			["keeps/agag_pillar", -2.5, 0.0, -1.9, 0, 0.9], ["keeps/agag_pillar", 2.5, 0.0, -1.9, 0, 0.9], ["keeps/agag_veil", -3.2, -0.2, -4.2, 0, 0.95], ["keeps/agag_veil", 3.3, -0.2, -4.2, 0, 0.95], ["forts/gihon_banner", 0.9, -0.2, -2.2, 0, 0.75],
			["keeps/agag_censer", -1.7, 0.0, -0.9, 0, 0.75], ["forts/gihon_lamp", 1.8, 0.0, -1.0, 0, 0.8]], flames = [Vector3(-1.7, 1.75, -0.9), Vector3(1.8, 2.35, -1.0)]},
	{turn = 0.50, shift = -0.06, low = 0.20, high = 2.24, eye = 0.3, face = 0.8, haze = 6.0, light = Color("ffd8a0"), dark = Color("0b120d"), wall = Color("3f5c46"), rim = Color("7fa8ff"), floor = "keeps/nimrod_floor_a", lit = 0.05,
		set = [["keeps/nimrod_wall_a", -4.0, 0.0, -4.8, 2, 1.0], ["keeps/nimrod_wall_b", -2.0, 0.0, -4.8, 2, 1.0], ["keeps/nimrod_wall_a", 0.0, 0.0, -4.8, 2, 1.0], ["keeps/nimrod_wall_c", 2.0, 0.0, -4.8, 2, 1.0], ["keeps/nimrod_wall_a", 4.0, 0.0, -4.8, 2, 1.0],
			["keeps/nimrod_hides", -1.4, 0.2, -2.4, 0, 0.85], ["keeps/nimrod_pillar", 2.8, 0.0, -2.0, 0, 0.9], ["forts/pison_banner", 1.3, -0.6, -2.3, 0, 0.85], ["keeps/nimrod_torch", -2.5, -0.2, -2.2, 0, 1.2], ["forts/pison_chests", -3.2, 0.0, -1.4, 0, 0.75],
			["forts/pison_lamp", 2.0, 0.0, -0.9, 0, 0.9]], flames = [Vector3(-2.5, 3.1, -1.4), Vector3(2.0, 2.25, -0.9)]},
	{turn = -0.42, shift = 0.05, low = 0.66, high = 2.06, eye = 0.25, face = 0.8, light = Color("ff7a2e"), dark = Color("0a130d"), wall = Color("5f8a66"), floor = "keeps/tubal_floor_a", lit = 0.5,
		set = [["keeps/tubal_wall_a", -4.0, 0.0, -5.2, 2, 1.0], ["keeps/tubal_wall_b", -2.0, 0.0, -5.2, 2, 1.0], ["keeps/tubal_wall_a", 2.0, 0.0, -5.2, 2, 1.0], ["keeps/tubal_wall_a", 4.0, 0.0, -5.2, 2, 1.0], ["keeps/tubal_furnace", 1.7, 0.0, -3.9, 0, 0.7],
			["keeps/tubal_pillar", -2.7, 0.0, -2.0, 0, 1.0], ["forts/euphrates_standard", 2.3, 0.0, -1.9, 0, 0.75], ["keeps/tubal_anvil", -1.9, 0.0, -1.0, 0, 0.8], ["keeps/tubal_crucible", 2.2, 0.0, -0.9, 0, 0.7]], flames = [Vector3(2.2, 1.2, -0.9), Vector3(-1.9, 1.4, -1.0)]},
]

var vp := SubViewport.new(); var cam := Camera3D.new(); var env := Environment.new(); var key := DirectionalLight3D.new(); var rim := DirectionalLight3D.new(); var back := DirectionalLight3D.new(); var dusk := DirectionalLight3D.new(); var lamp := OmniLight3D.new()   ## before his face
const BEHIND := 2   ## the layer of the hall. He has lights of his own, so that it stays in the half dark behind him
var shown: Control             ## the face that is looked at, or null
var house := 0; var down := false; var act := "hear"; var t := 0.0
var halls: Array[Node3D] = []; var actors: Array[Node3D] = []
var figs: Figures; var _joints: ImageTexture; var _capes: ImageTexture; var _guise: ImageTexture; var _man := -1; var _looks: Array[PackedByteArray] = []; var _done := {}
var _again := true; var _warm := 0; var _turn := 0.0; var _ink := MeshInstance3D.new()

## What a window shows of the stage: it fills whatever room it is given.
func face() -> TextureRect:
	make(); var f := TextureRect.new(); f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; f.mouse_filter = Control.MOUSE_FILTER_IGNORE; f.texture = vp.get_texture(); shown = f; return f

func make() -> void:
	if not halls.is_empty(): return
	vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X; vp.use_debanding = true; vp.size = Vector2i(720, 900); vp.positional_shadow_atlas_size = 1024; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp)
	env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("b9a8d8"); env.ambient_light_energy = 0.3; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_white = 6.0; env.tonemap_exposure = 1.15
	env.glow_enabled = true; env.glow_intensity = 0.7; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.2; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN; env.adjustment_enabled = true; env.adjustment_contrast = 1.1; env.adjustment_saturation = 1.08
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_density = 1.0; env.fog_sky_affect = 0.0; env.fog_depth_curve = 1.0
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	cam.fov = FOV; cam.near = 0.3; cam.far = 80.0; vp.add_child(cam)
	key.light_color = Color("ffe0b4"); key.light_energy = 1.45; key.rotation = Vector3(-0.62, 0.70, 0.0); key.shadow_enabled = true; key.directional_shadow_max_distance = 30.0; key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; vp.add_child(key)
	rim.rotation = Vector3(-0.45, PI - 0.85, 0.0); rim.light_energy = 3.0; vp.add_child(rim)
	back.rotation = Vector3(-0.30, PI + 0.95, 0.0); back.light_energy = 1.4; vp.add_child(back)
	for l: DirectionalLight3D in [key, rim, back]: l.light_cull_mask = 1
	dusk.rotation = Vector3(-0.9, -0.5, 0.0); dusk.light_cull_mask = BEHIND; vp.add_child(dusk)
	lamp.light_color = Color("ffe6c8"); lamp.omni_range = 4.0; lamp.omni_attenuation = 1.0; lamp.light_cull_mask = 1; lamp.light_specular = 0.25; vp.add_child(lamp)
	var q := QuadMesh.new(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/ink.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); m.set_shader_parameter("amount", float(Settings.v.post)); m.render_priority = -128; q.material = m; _ink.mesh = q; _ink.extra_cull_margin = 16384.0; _ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _ink.position.z = -1.0; _ink.visible = Settings.v.post > 0.0; cam.add_child(_ink)
	for h in HALL.size(): halls.append(_hall(h)); var a: Node3D = View.new(Parley.CAPTAINS[h]); a.visible = false; vp.add_child(a); actors.append(a); _tone(a, HALL[h].get("white", 1.0))
	_steward()
	look(house, down)

## His white things, turned down: Og's beard would swallow the light that is meant for his face. The materials are this figure's own.
func _tone(a: Node3D, k: float) -> void:
	if k >= 1.0: return
	for mm: MultiMeshInstance3D in a.body:
		for i in mm.multimesh.mesh.get_surface_count():
			var m := mm.multimesh.mesh.surface_get_material(i) as ShaderMaterial; var c: Variant = m.get_shader_parameter("tint")
			if c is Color and (c as Color).get_luminance() > 0.9: m.set_shader_parameter("tint", Color((c as Color).r * k, (c as Color).g * k, (c as Color).b * k))
func _hall(h: int) -> Node3D:
	var r := Node3D.new(); r.visible = false; vp.add_child(r); var u: Dictionary = HALL[h]
	for x in range(-5, 6): for z in range(-3, 4): _piece(r, h, u.floor, Vector3(x * 2.0, 0.0, z * 2.0), 0, 1.0)
	for q: Array in u.set: _piece(r, h, q[0], Vector3(q[1], q[2], q[3]), q[4], q[5])
	for at: Vector3 in u.flames:
		_piece(r, h, "keeps/fire", at - Vector3.UP * 0.25, 0, 0.55)
		var o := OmniLight3D.new(); o.position = at + Vector3(0, 0.4, 0.35); o.light_color = u.light; o.light_energy = 1.2; o.omni_range = 5.0; o.omni_attenuation = 1.2; r.add_child(o)
	return r
## One model of the game, its cloth in the colour of the house.
func _piece(into: Node3D, h: int, model: String, at: Vector3, quarters: int, size: float) -> void:
	var n := Node3D.new(); n.transform = Transform3D(Basis(Vector3.UP, quarters * PI * 0.5).scaled(Vector3.ONE * size), at); into.add_child(n)
	for p: Dictionary in KeepView.parts(model, h): var m := MeshInstance3D.new(); m.mesh = p.mesh; m.transform = p.xf; m.layers = BEHIND; n.add_child(m)

## A figure of the crowd in the colour of the house, posed here by himself: joints, capes and colours of his own, since those of `Mats` are everybody's in the world.
func _steward() -> void:
	figs = Figures.new(); vp.add_child(figs); figs.arc.visible = false
	var ji := Image.create_empty(Figures.WIDTH, Figures.ROWS, false, Image.FORMAT_RGBAF); _joints = ImageTexture.create_from_image(ji); _capes = ImageTexture.create_from_image(Image.create_empty(357, 25, false, Image.FORMAT_RGBAF))
	_man = figs.nat.spawn(0, STEWARD)
	for h in HALL.size():   # what each of them puts on is read now, not when the window is looked at
		var b := Look.plain(); b[Look.ROBE] = [4, 2, 3, 5][h]; b[Look.CLOAK] = 1; b[Look.LIGHT] = Look.LIGHTS.size() - 1; b[Look.BEARD] = [0, 1, 2, 3][h]; b[Look.HAIRC] = [1, 7, 2, 8][h]; b[Look.SKIN] = [4, 1, 3, 5][h]
		_looks.append(Look.dyed(b, Hues.house(h).darkened(0.35))); figs.parts_of(_looks[h], PackedInt32Array(), true)
	_own()
## Every surface of his gets the textures of the stage. By its shader, not by what it holds: a material that was made before anybody else drew the crowd holds none yet.
func _own() -> void:
	if _guise == null: _guise = ImageTexture.create_from_image(figs.paint_image)
	for mm: MultiMeshInstance3D in figs.get_children().filter(func(c): return c is MultiMeshInstance3D):
		if _done.has(mm): continue
		_done[mm] = true; var mesh: Mesh = mm.multimesh.mesh.duplicate(); var his := false
		for i in mesh.get_surface_count():
			var s := mesh.surface_get_material(i) as ShaderMaterial
			if s == null or not s.shader.resource_path.get_file() in ["figure.gdshader", "gleam_figure.gdshader"]: continue
			var d: ShaderMaterial = s.duplicate(); d.set_shader_parameter("joints", _joints); d.set_shader_parameter("capes", _capes); d.set_shader_parameter("guise", _guise)
			if s.shader.resource_path.ends_with("gleam_figure.gdshader"): d.set_shader_parameter("joints", ImageTexture.create_from_image(Image.create_empty(Figures.WIDTH, Figures.ROWS, false, Image.FORMAT_RGBAF)))   # no light from his eyes: joints of nothing fold it away
			if (d.get_shader_parameter("glow_power") != null and d.get_shader_parameter("glow") is Color and (d.get_shader_parameter("glow") as Color).is_equal_approx(Color(1.0, 0.985, 0.95))): d.set_shader_parameter("glow_power", 0.0); d.set_shader_parameter("tint", Color("4a3626"))   # he is nobody holy: dark eyes, and no light from them
			mesh.surface_set_material(i, d); his = true
		mm.multimesh.mesh = mesh; mm.visible = his   # the racks of weapons and the knights of the houses are not drawn here: he carries nothing
func _dress(h: int) -> void:
	figs.wear(_man, _looks[h], "steward"); _guise.update(figs.paint_image)
	Figures.drawn_by = 0   # `wear` wrote his colours over everybody's: whoever draws the world paints its own again
	_own()

## Whose hall it is, and whether its captain still stands.
func look(h: int, fallen: bool) -> void:
	var other := h != house or fallen != down; house = h; down = fallen
	if halls.is_empty(): return
	var u: Dictionary = HALL[h]; var col := Hues.house(h)
	env.background_color = u.dark; env.fog_light_color = (u.dark as Color).lerp(col, 0.08); rim.light_color = u.get("rim", col.lightened(0.45)); dusk.light_color = u.wall; dusk.light_energy = u.lit; back.light_color = (u.light as Color).lerp(col.lightened(0.2), 0.35)
	for i in halls.size(): halls[i].visible = i == h; actors[i].visible = i == h and not fallen
	figs.visible = fallen; if fallen: _dress(h)
	if other: act = "hear"; t = 0.0; _again = true
	_frame()
## How many times a man whoever stands there is.
func height() -> float: return STEWARD if down else actors[house].c
func _frame() -> void:
	var u: Dictionary = HALL[house]; var c := height(); var lo: float = (0.30 if down else u.low) * c; var hi: float = (2.05 if down else u.high) * c
	var mid := (lo + hi) * 0.5; var far := (hi - lo) * 0.5 / tan(deg_to_rad(FOV) * 0.5)
	cam.position = Vector3(0.0, lerpf(lo, hi, 0.4 if down else u.eye), far); cam.look_at_from_position(cam.position, Vector3(0.0, mid, 0.0))
	env.fog_depth_begin = far + 0.5; env.fog_depth_end = far + u.get("haze", 9.0); key.light_energy = u.get("sun", 1.45)
	lamp.position = Vector3(u.shift * c - 0.35 * c, 1.75 * c, 1.1 * c); lamp.omni_range = 3.0 * c; lamp.light_energy = 0.6 if down else u.face
	_turn = u.turn

## One of `hear`, `speak`, `yes`, `no`, `threat`.
func gesture(called: String) -> void: act = called; t = 0.0; _again = true

## Puts him where he stands at this moment.
func pose(dt: float) -> void:
	var u: Dictionary = HALL[house]; var long: float = LENGTH.get(act, 3600.0)
	t += dt; if act != "hear" and t >= long: act = "hear"; t = 0.0; _again = true
	var at := Vector3(u.shift * height(), 0.0, 0.0); var toward := atan2(-at.x, cam.position.z) - _turn
	if not down: actors[house].put(at, PI + _turn, act, t, long, PackedFloat32Array([toward]), 0.0, 0.0, dt, _again)
	else: _pose_steward(at, toward, dt, long)
	_again = false
func _pose_steward(at: Vector3, toward: float, dt: float, long: float) -> void:
	var e := smoothstep(0.0, 0.5, t) * smoothstep(0.0, 0.6, long - t); var yaw := PI + _turn; var anim: int = Figures.IDLE
	match act:
		"yes": anim = Figures.NOD
		"speak": anim = Figures.CALL
		"threat": anim = Figures.WIND
		"no": yaw += (0.6 if toward < 0.0 else -0.6) * e
	figs.nat.put(_man, at, yaw, yaw + clampf(toward, -0.7, 0.7) * (0.0 if act == "no" else 1.0), anim, 0.0, 0.0, 0, float(house + 1), 0.0)
	figs.nat.draw(dt, 0.0); figs.nat.watch(-cam.global_basis.z, 2.0, PackedFloat32Array([200.0, 300.0, 400.0, 500.0]))
	var jb: PackedByteArray = figs.nat.update(dt, cam.position, 500.0, figs.rids, Figures.ROWS)
	_joints.update(Image.create_from_data(Figures.WIDTH, Figures.ROWS, false, Image.FORMAT_RGBAF, jb)); _capes.update(Image.create_from_data(357, 25, false, Image.FORMAT_RGBAF, figs.nat.capes()))

## Behind the loading cover: every hall and everybody in them at once for a few pictures, so that no shader is compiled when the window is first opened.
func warm() -> void:
	make(); _warm = 4
	for i in halls.size(): halls[i].visible = true; actors[i].visible = true
	figs.visible = true; _dress(house); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _process(dt: float) -> void:
	if halls.is_empty(): return
	if _warm > 0:
		_warm -= 1
		for i in actors.size(): actors[i].put(Vector3((i - 1.5) * 1.5, 0.0, 0.0), PI, "hear", 0.0, 1.0, PackedFloat32Array([0.0]), 0.0, 0.0, dt, true)
		_pose_steward(Vector3.ZERO, 0.0, dt, 1.0)
		if _warm == 0: _again = true; look(house, down)
		return
	var on := is_instance_valid(shown) and shown.is_visible_in_tree()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on: return
	# as many pixels as it takes on the screen, and never more than `HIGH` up and down
	var px: Vector2 = shown.size * shown.get_screen_transform().get_scale().abs(); var k := minf(1.0, HIGH / maxf(px.y, 1.0)); var want := Vector2i((px * k).round())
	if want.x > 16 and want.y > 16 and want != vp.size: vp.size = want
	pose(dt)
