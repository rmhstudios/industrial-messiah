class_name TerrainView
extends Node3D
## The ground: 1024 chunks of 128 m in four detail levels. The two plain ones are made while loading, for all of them. The two fine ones hold nine tenths
## of all points and are only seen close by: they come as you go there, a few in a frame, and leave again behind you.
## Prints, tracks and worn roads are kept by the Rust core in tiles. Each frame uploads only the few that changed.

const CHUNK := 64; const SIDE := 32; const LEVELS := 4; const FINE := 2;   ## the levels below FINE are made on the way
const AT_ONCE := 3; const HOLD := 40   ## most chunks made in one frame, and how many fine shapes nobody sees are kept, for who turns back
const RANGE := 0.6
const UPLOADS := 6                    ## most sand tiles sent to the graphics card per frame
var t: Terrain; var mat := ShaderMaterial.new(); var storm := 0.0; var clock := 0.5
var chunks: Array = []; var sand := NativeSand.new(); var traffic := NativeTraffic.new(); var deform_tex: Texture2DArray; var track_tex: Texture2DArray; var spice_tex: ImageTexture
var _n := 0; var near := NativeChunks.new()

func setup(terrain: Terrain, spice: SpiceField) -> void:
	t = terrain; mat.shader = load("res://shaders/sand.gdshader")
	for k in [["noise_t", "noise"], ["sand_t", "sand"], ["sand_n", "sand_n"], ["cliff_t", "cliff"], ["cliff_n", "cliff_n"], ["rock_t", "rock"], ["rock_n", "rock_n"], ["ripple_t", "ripple"], ["pan_t", "pan"], ["pan_n", "pan_n"], ["grass_c", "grass_c"], ["grass_n", "grass_n"], ["moss_c", "moss_c"], ["moss_n", "moss_n"]]: mat.set_shader_parameter(k[0], Mats.tex(k[1]))
	set_spice(spice); track_tex = _layers(NativeTraffic.TILES, NativeTraffic.TILE, 0); mat.set_shader_parameter("track_t", track_tex)
	var made := _made(); mat.set_shader_parameter("ground_t", made.ground); mat.set_shader_parameter("sunlit_t", made.sunlit); _due.clear(); _idle.clear(); _eye = Vector3.INF
	for j in SIDE: for i in SIDE: var m := MeshInstance3D.new(); m.position = Vector3(i * 128.0 - Terrain.HALF, 0, j * 128.0 - Terrain.HALF); m.material_override = mat; add_child(m); chunks.append([m, made.meshes[j * SIDE + i].duplicate(), -1])
	near.setup(made.tall, SIDE); t.levelling.connect(_measure); t.relevelled.connect(_relevel)
	var far := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(16000, 16000); far.mesh = pm; far.position.y = -14.0; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.10, 0.13, 0.07); fm.roughness = 1.0; far.material_override = fm; far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(far)
	_scatter(); Settings.changed.connect(_opts); _opts()

## What is the same for everyone who stands on this planet, and most of the work of a new world: its shape, what covers it and where the sun
## reaches. `kept` is for whoever stands on the same one again, seed and levelled keeps -> that: tests, and a world that goes from one machine to the next, see Online.
## Everywhere else it is null, and the game holds nothing of a planet you have left.
static var kept: Variant = null
func _flat() -> Array: var l := t.levelled.keys(); l.sort(); return l   ## the keeps whose ground is level
func _made() -> Dictionary:
	var key := "%d %s" % [t.seed, " ".join(_flat())]; if kept != null and kept.has(key): return kept[key]
	var at := PackedInt32Array(); for j in SIDE: for i in SIDE: at.append_array([i * CHUNK, j * CHUNK])
	var gi := Image.create_from_data(Terrain.N - 1, Terrain.N - 1, false, Image.FORMAT_RGBAH, t.nat.ground(t.seed)); gi.generate_mipmaps(); var sun := Image.create_from_data(Terrain.N / 2, Terrain.N / 2, false, Image.FORMAT_RG8, t.nat.sunlit())
	var made := range(FINE, LEVELS).map(func(l): return t.nat.chunks(at, CHUNK >> l, 1 << l)); var meshes := []
	for i in SIDE * SIDE: var c := []; c.resize(FINE); c.append_array(made.map(func(m): return _mesh(m[i]))); meshes.append(c)
	var d := {ground = ImageTexture.create_from_image(gi), sunlit = ImageTexture.create_from_image(sun), tall = t.nat.relief(at, CHUNK), meshes = meshes}; if kept != null: kept[key] = d
	return d

static func _mesh(a: Array) -> ArrayMesh: var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
var _due := {}                   ## chunks that still wear another shape than they should
var _idle: Array[Vector2i] = []  ## fine shapes nobody wears any more, [chunk, level], the oldest first
var _eye := Vector3.INF
## This chunk is to have this level. Until that is made it keeps what it has.
func _wear(i: int, l: int) -> void:
	var c: Array = chunks[i]; var was: int = c[2]; c[2] = l; _due.erase(i); _idle.erase(Vector2i(i, l)); if was >= 0 and was < FINE and was != l and c[1][was]: _idle.append(Vector2i(i, was))
	if c[1][l]: c[0].mesh = c[1][l]
	else: _due[i] = true; if c[0].mesh == null: c[0].mesh = c[1][FINE]
	while _idle.size() > HOLD: var o: Vector2i = _idle.pop_front(); chunks[o.x][1][o.y] = null
## The nearest first. All of them when you come from elsewhere: nobody shall see the land around them take shape.
func _make(cam: Vector3) -> void:
	var l := _due.keys(); if _eye.is_finite() and cam.distance_to(_eye) < 100.0 and l.size() > AT_ONCE:
		l.sort_custom(func(a, b): return _off(a, cam) < _off(b, cam)); l.resize(AT_ONCE)
	for v in FINE:
		var mine := l.filter(func(i): return chunks[i][2] == v); if mine.is_empty(): continue
		var at := PackedInt32Array(); for i: int in mine: at.append_array([i % SIDE * CHUNK, i / SIDE * CHUNK])
		var made := t.nat.chunks(at, CHUNK >> v, 1 << v); for k in mine.size(): var c: Array = chunks[mine[k]]; c[1][v] = _mesh(made[k]); c[0].mesh = c[1][v]; _due.erase(mine[k])
func _off(i: int, cam: Vector3) -> float: return Vector2(i % SIDE * 128.0 + 64.0 - Terrain.HALF - cam.x, i / SIDE * 128.0 + 64.0 - Terrain.HALF - cam.z).length_squared()

## A keep rose and the ground under it is level now: its chunks and what the shader knows of the ground are made again.
func _relevel(where: Rect2) -> void:
	var near_ := where.grow(16.0)   # normals and skirts reach that far
	for j in SIDE: for i in SIDE:
		if not near_.intersects(Rect2(i * 128.0 - Terrain.HALF, j * 128.0 - Terrain.HALF, 128.0, 128.0)): continue
		var c: Array = chunks[j * SIDE + i]; var was: int = c[1].find(c[0].mesh); var at := PackedInt32Array([i * CHUNK, j * CHUNK])
		c[1] = range(LEVELS).map(func(l): return _mesh(t.nat.chunks(at, CHUNK >> l, 1 << l)[0]) if c[1][l] else null)
		if was >= 0: c[0].mesh = c[1][was]
	if not _stale: _stale = true; _whole.call_deferred()
	for l in _lifted:   # stones and bones lie on the new ground as they did on the old
		var mm: MultiMesh = l[0]; var b := mm.buffer; for q: Array in l[1]: b[q[0] * 16 + 7] = t.height(q[1], q[2]) + q[3]
		mm.buffer = b
	_lifted.clear()
## The pictures of the whole ground, once for all keeps that rise together.
var _stale := false
func _whole() -> void:
	_stale = false
	var gi := Image.create_from_data(Terrain.N - 1, Terrain.N - 1, false, Image.FORMAT_RGBAH, t.nat.ground(t.seed)); gi.generate_mipmaps(); mat.set_shader_parameter("ground_t", ImageTexture.create_from_image(gi))
	mat.set_shader_parameter("sunlit_t", ImageTexture.create_from_image(Image.create_from_data(Terrain.N / 2, Terrain.N / 2, false, Image.FORMAT_RG8, t.nat.sunlit())))
	var at := PackedInt32Array(); for j in SIDE: for i in SIDE: at.append_array([i * CHUNK, j * CHUNK])
	near.setup(t.nat.relief(at, CHUNK), SIDE)   # how far off a chunk may be plain goes by how much would be seen of it
var _lifted: Array = []   ## [MultiMesh, [[instance, x, z, above the ground], ...]] of what lies where the ground is about to change
func _measure(where: Rect2) -> void:
	_lifted.clear()
	for l in lying:
		if l[3] == 3: continue   # what blows off the crests stays
		var mm: MultiMesh = l[0]; var b := mm.buffer; var found := []; if b.size() < l[1] * 16: continue   # no screen, no buffer
		for i in l[1]:
			var x: float = b[i * 16 + 3] + l[4].x; var z: float = b[i * 16 + 11] + l[4].z; if where.has_point(Vector2(x, z)): found.append([i, x, z, b[i * 16 + 7] - t.height(x, z)])
		if found: _lifted.append([mm, found])

## Stones, dry scrub, bones, and the sand that blows off crests. [model, seen from how far, setting that thins it out]
const PEBBLE := 260.0   ## metres from which a stone of size 1 is left out, a larger one further off. They come in the order of their size
const LYING := [["stones", 700.0, "scatter"], ["scrub", 240.0, "scatter"], ["ribs", 800.0, ""], ["", 420.0, "particles"]]
var lying: Array = []; var spray := ShaderMaterial.new()
func _scatter() -> void:
	var keep := PackedFloat32Array([0, 0, Data.PLATEAU_R + 40.0]); for i in Data.ERGS.size(): var c := Data.erg_center(i); keep.append_array([c.x, c.y, float(Data.ERGS[i].r), t.outposts[i].x, t.outposts[i].y, Terrain.OUTPOST_R + 25.0])
	spray.shader = load("res://shaders/spray.gdshader"); spray.set_shader_parameter("noise_t", Mats.tex("noise")); var sheet := spray_mesh()
	for q in t.nat.scatter(t.seed, keep):
		if q[0] in [1, 3] or q[0] == 2 and q[1].distance_to(Data.erg_center(5)) > 330.0: continue   # nothing dry in a garden, but for the Valley of Dry Bones
		var k: Array = LYING[q[0]]; var n: int = q[2].size() / 16; var m := Mats.multi(sheet if k[0] == "" else Mats.model(k[0])[0].mesh, n); m.multimesh.buffer = q[2]; m.position = Vector3(q[1].x, 0, q[1].y); m.visibility_range_end = k[1]; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if q[0] in [0, 3] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; add_child(m); lying.append([m.multimesh, n, k[2], q[0], m.position])
		if q[0] == 0: _sizes[m.multimesh] = PackedFloat32Array(range(n).map(func(i: int) -> float: return -Vector3(q[2][i * 16], q[2][i * 16 + 4], q[2][i * 16 + 8]).length()))
## A sheet that leaves the crest and sinks, and three fins along the wind, so that there is something to see from the side.
func spray_mesh() -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var rise := func(u: float) -> float: return 0.9 * sin(minf(u * 1.9, 1.0) * PI * 0.5) - 1.5 * u * u
	var quad := func(f: Callable, nu: int, nv: int) -> void: for i in nu: for j in nv: for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: var u: float = float(i + c[0]) / nu; var v: float = float(j + c[1]) / nv; s.set_uv(Vector2(u, v)); s.set_normal(Vector3.UP); s.add_vertex(f.call(u, v))
	quad.call(func(u: float, v: float) -> Vector3: return Vector3((v - 0.5) * 11.0, rise.call(u) * 0.8, u * 11.0 - 0.4), 6, 3)
	for x in [-3.4, 0.0, 3.4]: quad.call(func(u: float, v: float) -> Vector3: return Vector3(x, rise.call(u) - 0.25 + v * (0.5 + u * 1.3), u * 11.0 - 0.4), 6, 1)
	var m := s.commit(); m.surface_set_material(0, spray); return m

func _layers(n: int, side: int, v: int) -> Texture2DArray:
	var b := PackedByteArray(); b.resize(side * side); b.fill(v); var im := Image.create_from_data(side, side, false, Image.FORMAT_R8, b); var L: Array[Image] = []; for i in n: L.append(im)
	var x := Texture2DArray.new(); x.create_from_images(L); return x
func set_spice(s: SpiceField) -> void:
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_R8, s.nat.map_bytes())
	if spice_tex: spice_tex.update(im)
	else: spice_tex = ImageTexture.create_from_image(im); mat.set_shader_parameter("spice_t", spice_tex)

var _strewn := Vector3.INF; var _reach := 0.0; var _sizes := {}   ## where the eye was when stones were last counted; field of stones -> their sizes below zero, rising
func _stones(cam: Vector3) -> void:
	for l in lying:
		if l[3] != 0: continue
		var d := (Vector2(absf(cam.x - l[4].x), absf(cam.z - l[4].z)) - Vector2.ONE * 64.0).max(Vector2.ZERO).length(); var most := ceili(l[1] * clampf(Settings.v.scatter, 0.0, 1.0))
		l[0].visible_instance_count = mini(most, _sizes[l[0]].bsearch(-d / (PEBBLE * Levels.now), false))
func _opts() -> void:
	mat.set_shader_parameter("shadow_far", 1e6 if Settings.v.rt > 0 and RT.supported() else (Settings.v.shadow_dist if Settings.v.shadow > 0 else 0.0))
	for l in lying: l[0].visible_instance_count = int(ceilf(l[1] * clampf(Settings.v[l[2]], 0.0, 1.0))) if l[2] != "" else l[1]
	_strewn = Vector3.INF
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

func update(cam: Vector3, dt: float) -> void:
	if cam.distance_squared_to(_strewn) > 9.0 or _reach != Levels.now: _strewn = cam; _reach = Levels.now; _stones(cam)
	mat.set_shader_parameter("day", (clock - 0.25) * 2.0 if clock > 0.25 and clock < 0.75 else -1.0)
	var turn: PackedInt32Array = near.look(cam, Settings.v.terrain * Levels.lens, Settings.v.view + 100.0)   # only what changed: which chunk, how plain, and whether it is seen at all
	for i in range(0, turn.size(), 3): var c: Array = chunks[turn[i]]; c[0].visible = turn[i + 2] > 0; _wear(turn[i], turn[i + 1])
	if _due: _make(cam)
	_eye = cam
	if _n > 0:
		sand.recenter(cam.x, cam.z); mat.set_shader_parameter("deform_win", sand.window())
		for i in sand.step(dt, 0.006 + storm * 0.25, UPLOADS): deform_tex.update_layer(Image.create_from_data(NativeSand.TILE, NativeSand.TILE, false, Image.FORMAT_R8, sand.bytes(i, RANGE)), i)
	var j := traffic.changed(); if j >= 0: track_tex.update_layer(Image.create_from_data(NativeTraffic.TILE, NativeTraffic.TILE, false, Image.FORMAT_R8, traffic.bytes(j)), j)
