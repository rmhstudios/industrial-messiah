class_name TerrainView
extends Node3D
## Desert surface: 256 chunks of 128 m in four detail levels, all made while loading so that flying fast costs nothing.
## Prints, tracks and worn roads are kept by the Rust core in tiles. Each frame uploads only the few that changed.

const CHUNK := 64; const SIDE := 16; const LEVELS := 4; const RANGE := 0.6
const UPLOADS := 6                    ## most sand tiles sent to the graphics card per frame
var t: Terrain; var mat := ShaderMaterial.new(); var storm := 0.0; var clock := 0.5
var chunks: Array = []; var sand := NativeSand.new(); var traffic := NativeTraffic.new(); var deform_tex: Texture2DArray; var track_tex: Texture2DArray; var spice_tex: ImageTexture
var _n := 0; var _cursor := 0

func setup(terrain: Terrain, spice: SpiceField) -> void:
	t = terrain; mat.shader = load("res://shaders/sand.gdshader")
	for k in [["noise_t", "noise"], ["sand_t", "sand"], ["sand_n", "sand_n"], ["cliff_t", "cliff"], ["cliff_n", "cliff_n"], ["rock_t", "rock"], ["rock_n", "rock_n"], ["ripple_t", "ripple"], ["pan_t", "pan"], ["pan_n", "pan_n"]]: mat.set_shader_parameter(k[0], Mats.tex(k[1]))
	set_spice(spice); track_tex = _layers(64, NativeTraffic.TILE, 0); mat.set_shader_parameter("track_t", track_tex)
	var at := PackedInt32Array(); for j in SIDE: for i in SIDE: at.append_array([i * CHUNK, j * CHUNK])
	var gi := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBAH, t.nat.ground()); gi.generate_mipmaps(); mat.set_shader_parameter("ground_t", ImageTexture.create_from_image(gi)); mat.set_shader_parameter("sunlit_t", ImageTexture.create_from_image(Image.create_from_data(512, 512, false, Image.FORMAT_RG8, t.nat.sunlit())))
	var tall: PackedFloat32Array = t.nat.relief(at, CHUNK); var made := []; for l in LEVELS: made.append(t.nat.chunks(at, CHUNK >> l, 1 << l))
	for j in SIDE: for i in SIDE:
		var m := MeshInstance3D.new(); m.position = Vector3(i * 128.0 - 1024.0, 0, j * 128.0 - 1024.0); m.material_override = mat; var meshes := []
		for l in LEVELS: var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[l][j * SIDE + i]); meshes.append(a)
		add_child(m); chunks.append({node = m, lod = -1, meshes = meshes, far = 1.0 + smoothstep(18.0, 45.0, tall[j * SIDE + i]), c = Vector2(i * 128.0 - 960.0, j * 128.0 - 960.0)})
	var far := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(16000, 16000); far.mesh = pm; far.position.y = -14.0; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.74, 0.58, 0.42); fm.roughness = 1.0; far.material_override = fm; far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(far)
	Settings.changed.connect(_opts); _opts()

func _layers(n: int, side: int, v: int) -> Texture2DArray:
	var b := PackedByteArray(); b.resize(side * side); b.fill(v); var im := Image.create_from_data(side, side, false, Image.FORMAT_R8, b); var L: Array[Image] = []; for i in n: L.append(im)
	var x := Texture2DArray.new(); x.create_from_images(L); return x
func set_spice(s: SpiceField) -> void:
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_R8, s.nat.map_bytes())
	if spice_tex: spice_tex.update(im)
	else: spice_tex = ImageTexture.create_from_image(im); mat.set_shader_parameter("spice_t", spice_tex)

func _opts() -> void:
	mat.set_shader_parameter("shadow_far", 1e6 if Settings.v.rt > 0 and RT.supported() else (Settings.v.shadow_dist if Settings.v.shadow > 0 else 0.0))
	var q: int = Settings.v.sand; var n: int = [0, 768, 1536][q]; mat.set_shader_parameter("detail_on", q > 0)
	if n == _n: return   # other options changed, keep the prints
	_n = n; if n > 0: sand.setup(n, 0.125 if q == 1 else 0.083); deform_tex = _layers(sand.layers(), NativeSand.TILE, 128); mat.set_shader_parameter("deform_t", deform_tex); mat.set_shader_parameter("deform_side", sqrt(sand.layers())); mat.set_shader_parameter("deform_range", RANGE)

## Press the sand. depth > 0 digs, < 0 piles. Rock ignores it.
func stamp(p: Vector3, yaw: float, w: float, l: float, depth: float, rim := 0.03) -> void:
	if _n == 0 or t.is_rock(p.x, p.z): return
	sand.stamp(p.x, p.z, yaw, w, l, depth, rim)
## Small round waves around something that drums on the sand.
func ripple(p: Vector3, r: float, long: float, high: float) -> void: if _n > 0 and not t.is_rock(p.x, p.z): sand.ripple(p.x, p.z, r, long, high)
## Long lived mark that wipes out wind ripples: roads form where harvesters drive.
func scuff(p: Vector3, r: float, k := 0.5) -> void:
	if not t.is_rock(p.x, p.z): traffic.scuff(p.x, p.z, r, k)

func update(cam: Vector3, dt: float, warm := false) -> void:
	mat.set_shader_parameter("day", (clock - 0.25) * 2.0 if clock > 0.25 and clock < 0.75 else -1.0); var k := 1.0; var view: float = Settings.v.view + 100.0
	for q in (chunks.size() if warm else 64):
		var c: Dictionary = chunks[_cursor]; _cursor = (_cursor + 1) % chunks.size()
		var d := maxf(absf(cam.x - c.c.x), absf(cam.z - c.c.y)) - 64.0; k = Settings.v.terrain * float(c.far); var want := 0 if d < 90.0 * k else (1 if d < 260.0 * k else (2 if d < 620.0 * k else 3)); c.node.visible = d < view
		if want != c.lod: c.node.mesh = c.meshes[want]; c.lod = want
	if _n > 0:
		sand.recenter(cam.x, cam.z); mat.set_shader_parameter("deform_win", sand.window())
		for i in sand.step(dt, 0.006 + storm * 0.25, UPLOADS): deform_tex.update_layer(Image.create_from_data(NativeSand.TILE, NativeSand.TILE, false, Image.FORMAT_R8, sand.bytes(i, RANGE)), i)
	var j := traffic.changed(); if j >= 0: track_tex.update_layer(Image.create_from_data(NativeTraffic.TILE, NativeTraffic.TILE, false, Image.FORMAT_R8, traffic.bytes(j)), j)
