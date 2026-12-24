class_name TerrainView
extends Node3D
## Desert surface: 256 chunks of 128 m, four detail levels built on demand by the Rust core.

const CHUNK := 64; const SIDE := 16
var t: Terrain; var mat := ShaderMaterial.new()
var chunks: Array = []; var sand := NativeSand.new(); var deform_tex: ImageTexture; var spice_tex: ImageTexture; var track := PackedByteArray(); var track_img: Image; var track_tex: ImageTexture; var _tdirty := false
var _n := 0; var _acc := 0.0; var _track_t := 0.0; var _cursor := 0
const RANGE := 0.6

func setup(terrain: Terrain, spice: SpiceField) -> void:
	t = terrain; mat.shader = load("res://shaders/sand.gdshader")
	for k in [["noise_t", "noise"], ["sand_t", "sand"], ["cliff_t", "cliff"], ["rock_t", "rock"]]: mat.set_shader_parameter(k[0], Mats.tex(k[1]))
	set_spice(spice)
	track_img = Image.create(1024, 1024, false, Image.FORMAT_R8); track_tex = ImageTexture.create_from_image(track_img); mat.set_shader_parameter("track_t", track_tex); track = track_img.get_data()
	for j in SIDE: for i in SIDE:
		var m := MeshInstance3D.new(); m.position = Vector3(i * 128.0 - 1024.0, 0, j * 128.0 - 1024.0); m.material_override = mat; add_child(m); chunks.append({node = m, lod = -1, i = i, j = j, meshes = {}, c = Vector2(i * 128.0 - 960.0, j * 128.0 - 960.0)})
	var far := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(16000, 16000); far.mesh = pm; far.position.y = -14.0; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.74, 0.58, 0.42); fm.roughness = 1.0; far.material_override = fm; far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(far)
	Settings.changed.connect(_opts); _opts()

func set_spice(s: SpiceField) -> void:
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_R8, s.nat.map_bytes())
	if spice_tex: spice_tex.update(im)
	else: spice_tex = ImageTexture.create_from_image(im); mat.set_shader_parameter("spice_t", spice_tex)

func _opts() -> void:
	var q: int = Settings.v.sand; _n = [0, 768, 1536][q]; mat.set_shader_parameter("detail_on", q > 0)
	if _n > 0: sand.setup(_n, 0.125 if q == 1 else 0.083); deform_tex = ImageTexture.create_from_image(Image.create_from_data(_n, _n, false, Image.FORMAT_R8, sand.bytes(RANGE))); mat.set_shader_parameter("deform_t", deform_tex); mat.set_shader_parameter("deform_range", RANGE)
	for c in chunks: c.lod = -1; c.node.visibility_range_end = 0.0

## Press the sand. depth > 0 digs, < 0 piles. Rock ignores it.
func stamp(p: Vector3, yaw: float, w: float, l: float, depth: float, rim := 0.03) -> void:
	if _n == 0 or t.is_rock(p.x, p.z): return
	sand.stamp(p.x, p.z, yaw, w, l, depth, rim)
## Long lived mark that wipes out wind ripples: roads form where harvesters drive.
func scuff(p: Vector3, r: float, k := 0.5) -> void:
	if t.is_rock(p.x, p.z): return
	var cx := int((p.x + 1024.0) * 0.5); var cy := int((p.z + 1024.0) * 0.5); var n := int(ceil(r * 0.5))
	for j in range(cy - n, cy + n + 1): for i in range(cx - n, cx + n + 1):
		if i < 0 or j < 0 or i > 1023 or j > 1023: continue
		var f := 1.0 - Vector2(i - cx, j - cy).length() / (n + 1.0); if f > 0.0: var o := j * 1024 + i; track[o] = mini(255, track[o] + int(255.0 * k * f))
	_tdirty = true

func update(cam: Vector3, dt: float, warm := false) -> void:
	var k: float = Settings.v.terrain; var made := 0; var view: float = Settings.v.view + 100.0
	for q in (chunks.size() if warm else 64):
		var c: Dictionary = chunks[_cursor]; _cursor = (_cursor + 1) % chunks.size()
		var d := maxf(absf(cam.x - c.c.x), absf(cam.z - c.c.y)) - 64.0; var want := 0 if d < 90.0 * k else (1 if d < 260.0 * k else (2 if d < 620.0 * k else 3)); c.node.visible = d < view
		if want == c.lod or not c.node.visible: continue
		if not c.meshes.has(want):
			if made >= 3 and not warm: continue
			made += 1; var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t.nat.chunk(c.i * CHUNK, c.j * CHUNK, CHUNK >> want, 1 << want)); c.meshes[want] = a
			if c.meshes.size() > 2: c.meshes.erase(c.lod if absi(c.lod - want) > 1 else -9)
		c.node.mesh = c.meshes[want]; c.lod = want
	if _n > 0:
		_acc += dt; sand.recenter(cam.x, cam.z)
		if _acc > 0.05: sand.relax(_acc, 0.006 + storm * 0.25); _acc = 0.0
		if sand.dirty: deform_tex.update(Image.create_from_data(_n, _n, false, Image.FORMAT_R8, sand.bytes(RANGE)))
		mat.set_shader_parameter("deform_win", sand.window())
	_track_t += dt
	if _tdirty and _track_t > 0.5: _track_t = 0.0; _tdirty = false; track_tex.update(Image.create_from_data(1024, 1024, false, Image.FORMAT_R8, track))
var storm := 0.0
