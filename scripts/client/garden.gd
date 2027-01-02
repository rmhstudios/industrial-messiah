class_name Garden
extends Node3D
## What grows in Eden, what stands in it, and the water. Where plants stand and how much life is left is worked out in native/src/garden.rs.
## Here: which fields are near enough to be drawn, a few new ones per frame.

const KIND := ["lily", "lilywhite", "sunflower", "olive", "cypress", "pomegranate", "deadtree", "olivefar", "cypressfar", "pomegranatefar"]
## layer: [side of a field, drawn how far]. The last one is only there for the sun: every tree near enough casts the shadow of its
## plain far shape, in fields small enough to stay out of the shadow maps they do not touch. Leaves in all of them cost millions of triangles.
## Trees stand in three layers only so that fields are small where they are many triangles: 4 up to NEXT[0] metres, 8 up to NEXT[1], 5 beyond. Every tree is drawn by
## one of them, and looks the same in each, see Levels. Their sides have to be multiples of 64 / 7 m, the distance of trees.
const LAYERS := [[8.0, 28.0], [16.0, 46.0], [32.0, 125.0], [16.0, 175.0], [256.0 / 7.0, 120.0], [256.0, 1500.0], [64.0, 0.0], [64.0, 230.0], [64.0, 330.0]]
const NEXT := [110.0, 320.0]
## Layers of grass: [side of a cell, size of a tuft, model, fades at]. All squares of a layer are one and the same: shaders/grass.gdshader makes them differ.
## Each tuft comes and goes at a distance of its own between the two, and those of 0 lose blade after blade before that.
const GRASS := {0: [0.625, 0.62, "tuft", Vector2(18, 28)], 1: [0.8, 0.66, "tuftfar", Vector2(22, 46)], 2: [1.6, 1.12, "tuftfar", Vector2(80, 125)], 7: [3.2, 2.0, "tuftfar", Vector2(150, 230)]}
const SHADE := 0.88      ## how big that shape is beside the crown, so that the outer leaves stay in the light
const PER_FRAME := 5
const BACK := 60.0       ## metres the camera may be away from the middle, see Player._away
const LOOSE := 1100.0    ## leaves that lie about or fall at the same time
const BOLE := {olive = 0.42, cypress = 0.26, pomegranate = 0.30, deadtree = 0.34}   ## how thick a trunk is, metres from the middle
const GIANT := {harvester = Vector2(4.2, 8.0), leviathan = Vector2(13.0, 24.0), behemoth = Vector2(16.6, 34.0), worm = Vector2(5.0, 9.0)}   ## half its width and length
const CROWN := ["leafcrown", "leafdark", "blossom", "bark", "fruit"]
const TICK := 0.7        ## seconds between two looks at what is left of the garden
const PATHS := 64
const PIECES := 8        ## each is spread over so many frames
var w: World; var nat := NativeGarden.new(); var water := MeshInstance3D.new(); var life_tex: ImageTexture; var level := -99.0
var _f := {}; var _want: Array = []; var _at := Vector3.INF; var _t := 0.0; var _old := {}; var _land: NativeLand; var _piece := PIECES; var _staged := false; var _wet: ShaderMaterial; var _low := -99.0; var changes := 0
## How fast a river carries whoever is in it, and how fast it looks: 1 as always. The spring sets it.
var rush := 1.0: set = _rushes
var _iced := 0.0
func _rushes(k: float) -> void:
	rush = k
	if _wet: _wet.set_shader_parameter("rush", k)
## How far the ice on still water is seen, 0 to 1, creeping in from the banks. Only the picture: what bears, `Terrain.freeze` says.
func ice(k: float) -> void:
	_iced = clampf(k, 0.0, 1.0); _icing()
func _icing() -> void:
	if _wet == null: return
	_wet.set_shader_parameter("ice", _iced)
	if _iced > 0.0: _wet.set_shader_parameter("land_t", _tall); _wet.set_shader_parameter("surface", level)   # its banks, to the metre
var loose := NativeLeaves.new(); var _lm: MultiMeshInstance3D; var _count := -1; var _shook := 0; var _seen := false; var _spot := Vector3.INF
var _beds := {}; var _spare: Array[MultiMeshInstance3D] = []; var _green: ShaderMaterial; var _tall: ImageTexture; var _room: Texture2DArray; var _trod := 0.0; var _path := 0   ## grass: layer -> the squares all of it is made of, by step, squares not in use
var trees := {}          ## fields of trees for the ray tracer: name -> {ver, xf = [[model, transform]]}

func setup(world: World) -> void:
	w = world; Settings.changed.connect(_opts); for n: String in Levels.KINDS: Levels.of(n)   # all of them now, a dead tree may be the first of its kind in play
	var clear := PackedFloat32Array([0, 0, 24.0]); var fields := PackedFloat32Array()
	for i in Data.ERGS.size(): var c := Data.erg_center(i); fields.append_array([c.x, c.y, float(Data.ERGS[i].r)]); clear.append_array([w.terrain.outposts[i].x, w.terrain.outposts[i].y, Terrain.OUTPOST_R + 4.0])
	for q in w.terrain.wrecks: clear.append_array([q.x, q.y, 9.0])
	for k in w.terrain.landmarks: var q: Vector2 = w.terrain.landmarks[k]; clear.append_array([q.x, q.y, 6.0])
	nat.setup(w.terrain.nat, w.terrain.seed, clear, fields, Data.WATER_SHARE); _bare(); _pool(); _built(); _opts(); w.terrain.relevelled.connect(_relaid)
func _pool() -> void:
	level = nat.level; _low = -99.0; _grass(); var pm := PlaneMesh.new(); pm.size = Vector2(24000, 24000); water.mesh = pm; water.position.y = level; _wet = ShaderMaterial.new(); _wet.shader = load("res://shaders/river.gdshader"); _wet.set_shader_parameter("noise_t", Mats.tex("noise")); _wet.set_shader_parameter("rush", rush); _icing(); _flow()
	water.material_override = _wet; water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not water.is_inside_tree(): add_child(water)
	water.visible = level > -90.0; _paint()
## A keep rose, fell or was raised again, or the ground under one was made level: what was made from the old heights is made again, and within standing
## walls nothing grows.
var _stood := ""
func _bare() -> void: _stood = ",".join(w.terrain.walls.keys()); var bare := PackedFloat32Array(); for k: KeepWalls in w.terrain.walls.values(): bare.append_array([k.mid.x, k.mid.y, Keeps.N * Keeps.TILE * 0.5]); nat.relaid(bare)
func _relaid(where := Rect2()) -> void:
	_bare(); for k: KeepWalls in w.terrain.walls.values(): where = where.merge(Rect2(k.mid, Vector2.ZERO).grow(Keeps.N * Keeps.TILE * 0.5)) if where.has_area() else Rect2(k.mid, Vector2.ZERO).grow(Keeps.N * Keeps.TILE * 0.5)
	nat.room(w.tv.traffic, 0, 1); _rooms(); _tall.update(Image.create_from_data(Terrain.N, Terrain.N, false, Image.FORMAT_RF, w.terrain.nat.heights_bytes()))
	_flow()
	for k: Vector3i in _f:
		var s := side(k.x) if GRASS.has(k.x) else float(LAYERS[k.x][0]); if where.has_area() and not where.grow(8.0).intersects(Rect2(k.y * s, k.z * s, s, s)): continue
		if GRASS.has(k.x): _box(_f[k].nodes[0], k)
		else: _old[k] = true
	_at = Vector3.INF
## Where the water runs, for its picture.
func _flow() -> void:
	var fb := nat.flow_bytes(); if not fb.is_empty(): _wet.set_shader_parameter("flow_t", ImageTexture.create_from_image(Image.create_from_data(Terrain.N / 2, Terrain.N / 2, false, Image.FORMAT_RGBA8, fb)))
func _keeps() -> void: if not w.terrain.walls.is_empty() or _stood != "": _relaid()
## The flood: the water stands so high now. Nothing else calls this, so without a flood the river keeps the depth it was reckoned with.
func lift(y: float) -> void:
	if y == level: return
	if _low < -90.0: _low = level; _wet.set_shader_parameter("land_t", _tall)
	level = y; nat.level = y; water.position.y = y; water.visible = true; _wet.set_shader_parameter("flood", y if y > _low + 0.001 else -99.0); _green.set_shader_parameter("level", y)
## Rings of drops on it, 0 to 1.
var _drops := 0.0
func wet(x: float) -> void: if x != _drops: _drops = x; _wet.set_shader_parameter("rain", x)
func _paint() -> void:
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_R8, nat.map_bytes())
	if life_tex: life_tex.update(im); return
	life_tex = ImageTexture.create_from_image(im); for m: ShaderMaterial in [w.tv.mat, _wet, _green]: m.set_shader_parameter("life_t", life_tex)
func _built() -> void:
	var a := PackedInt32Array(); for b: Factory.B in w.fac.all.values(): a.append_array([b.pos.x, b.pos.y, b.size])
	for q in _own: a.append_array([q[2].x, q[2].y, q[2].z])
	nat.build(a); nat.room(w.tv.traffic, 0, 1); _rooms(); w.builds.moved.clear(); for k in _f: if not GRASS.has(k.x): _old[k] = true
var _own: Array = []     ## trees of a feature: [where, how thick, their square in tiles as (x, z, side)]
## A tree somebody else draws: you walk around its trunk, and nothing grows on a square of `side` tiles around it.
func root(at: Vector2, bole: float, side: int) -> void: var t := Vector2i((at / Data.TILE).floor()) - Vector2i.ONE * (side / 2); _own.append([at, bole, Vector3i(t.x, t.y, side)]); _turf(_own[-1][2], 1)
func unroot(at: Vector2) -> void: for q in _own: if q[0] == at: _own.erase(q); _turf(q[2], 0); return
func _turf(t: Vector3i, on: int) -> void: w.builds.moved.append_array([t.x, t.y, t.z, on]); _rebuilt(); changes += 1; _at = Vector3.INF
## Only what came or went since the last look, and only the fields it stands in.
func _rebuilt() -> void:
	var m := w.builds.moved; if m.is_empty(): return
	w.builds.moved = PackedInt32Array(); nat.rebuild(m); _rooms()
	for q in range(0, m.size(), 4):
		var a := Vector2(m[q], m[q + 1]) * 2.0; var b := a + Vector2.ONE * (m[q + 2] * 2.0 + 4.0); a -= Vector2.ONE * 4.0   # trees keep 4 m away
		for l in LAYERS.size():
			var s: float = LAYERS[l][0]; if GRASS.has(l): continue
			for i in range(floori(a.x / s), floori(b.x / s) + 1): for j in range(floori(a.y / s), floori(b.y / s) + 1): var k := Vector3i(l, i, j); if _f.has(k): _old[k] = true
## The host says how much life is left where, see features/land.gd. The garden goes after it bit by bit, or `now`.
func follow(land: NativeLand, now := false) -> void: _land = land; if now and not _staged: _creep(1.0, 0, 1)
func _creep(part: float, piece: int, of: int) -> void:
	if _land == null or not nat.follow(_land, part, piece, of): return
	_paint(); for k: Vector3i in nat.stale(PackedFloat32Array(LAYERS.map(func(l): return l[0]))): if _f.has(k) and not GRASS.has(k.x): _old[k] = true
func _opts() -> void:
	_green.set_shader_parameter("thin", clampf(Settings.v.scatter, 0.0, 1.0))
	_at = Vector3.INF; for k in _f.keys(): _drop(k)
	nat.forget(); _beds.clear()
func _drop(k: Vector3i) -> void:
	for m in _f[k].nodes:
		if GRASS.has(k.x): m.visible = false; _spare.append(m)
		else: m.queue_free()
	_f.erase(k); _old.erase(k); if k.x == 4: trees.erase("t%d,%d" % [k.y, k.z])

## Which fields belong on screen. Only asked again after a few steps.
func _look(c: Vector3) -> void:
	_at = c; var thick: float = Settings.v.scatter; var q := PackedFloat32Array()
	for l in LAYERS.size():
		var r: float = minf(LAYERS[l][1], Settings.v.view) if l != 6 else float(Settings.v.shadow_dist) * float(Settings.v.shadow > 0)
		if GRASS.has(l): r *= Settings.v.meadow
		if thick <= 0.0 and (l < 4 or l == 7) or l == 0 and thick < 0.6 or l == 7 and Settings.v.meadow <= 1.0 or l == 6 and r <= 0.0 or l == 8 and Settings.v.view <= NEXT[0]: r = -1.0
		q.append_array([side(l), r])
	_boles(c); var a := nat.look(c, q, 4); for k: Vector3i in a[0]: _drop(k)
	_want = a[1]
## Further out they are larger, or there would be more of them than the processor likes to hand over.
static func side(l: int) -> float: return LAYERS[l][0] * (1.0 if l == 0 or not GRASS.has(l) else 4.0 if Settings.v.meadow > 1.3 else 2.0)
## Nothing to work out here: a square is moved to where it is needed.
func _sow(k: Vector3i) -> void:
	var g: Array = GRASS[k.x]; var s := side(k.x); var far: float = Settings.v.meadow; var m: MultiMeshInstance3D = _spare.pop_back() if _spare else MultiMeshInstance3D.new()
	if not _beds.has(k.x):
		var n := roundi(s / g[0]); var b := PackedFloat32Array(); b.resize(n * n * 12); for i in n * n: var o := i * 12; b[o] = 1.0; b[o + 5] = 1.0; b[o + 10] = 1.0; b[o + 3] = (i % n + 0.5) * g[0] - s * 0.5; b[o + 11] = (i / n + 0.5) * g[0] - s * 0.5
		_beds[k.x] = []; for mesh: Mesh in (Levels.of(g[2]) if k.x == 0 else [Mats.model(g[2])[0].mesh]): var mm := Mats.multi(mesh, n * n, false); mm.multimesh.buffer = b; mm.multimesh.visible_instance_count = -1; _beds[k.x].append(mm.multimesh); mm.free()
	m.set_instance_shader_parameter("whole", Levels.whole(g[2]) if k.x == 0 else Vector2.ZERO)
	m.multimesh = _beds[k.x][-1]; m.material_override = _green; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _box(m, k)
	m.set_instance_shader_parameter("span", Vector4(8, 24, g[3].x * far, g[3].y * far) if k.x == 2 else Vector4(0, 0, g[3].x * far, g[3].y * far)); m.set_instance_shader_parameter("cell", Vector2(g[0], g[1]))   # how far it is seen the shader says, from the middle. Squares outside are taken away
	m.visible = true; if not m.is_inside_tree(): add_child(m)
	_f[k] = {nodes = [m]}; nat.planted(k)
## Where a square of grass lies and how high it reaches.
func _box(m: MultiMeshInstance3D, k: Vector3i) -> void:
	var s := side(k.x); var mid := Vector3((k.y + 0.5) * s, 0.0, (k.z + 0.5) * s); var lo := 1e9; var hi := -1e9; for i in 25: var y: float = w.terrain.height(mid.x + (i % 5 - 2) * s * 0.25, mid.z + (i / 5 - 2) * s * 0.25); lo = minf(lo, y); hi = maxf(hi, y)
	var e := 1.0 + s * 0.06; m.position = mid; m.custom_aabb = AABB(Vector3(-s * 0.5 - 1.0, lo - e, -s * 0.5 - 1.0), Vector3(s + 2.0, hi - lo + e * 2.0 + 1.5, s + 2.0))
## Where grass may grow, for the graphics card.
func _rooms() -> void:
	if _green == null: _grass()
	var n := NativeGarden.PART; var fresh := nat.room_fresh(); var piece := func(k: int) -> Image: return Image.create_from_data(n, n, false, Image.FORMAT_R8, nat.room_part(k))
	if _room:   # only the pieces that are another than they were
		for k in fresh: _room.update_layer(piece.call(k), k)
	else:
		var l: Array[Image] = []; l.assign(range((Terrain.N / n) ** 2).map(piece)); _room = Texture2DArray.new(); _room.create_from_images(l); _green.set_shader_parameter("room_t", _room)
func _grass() -> void:
	if _green == null:
		_green = ShaderMaterial.new(); _green.shader = load("res://shaders/grass.gdshader"); _green.set_shader_parameter("noise_t", Mats.tex("noise")); for i in 2: _green.set_shader_parameter(["tint", "tint2"][i], Mats.LEAF.leaf[i])
		_tall = ImageTexture.create_from_image(Image.create_from_data(Terrain.N, Terrain.N, false, Image.FORMAT_RF, w.terrain.nat.heights_bytes())); _green.set_shader_parameter("tall_t", _tall)
	_green.set_shader_parameter("level", level)
func _grow(k: Vector3i) -> void:
	if GRASS.has(k.x): _sow(k); return
	var s: float = LAYERS[k.x][0]; var L := nat.field(4 if TREES.has(k.x) else mini(k.x, 5), k.y, k.z, s, clampf(Settings.v.scatter, 0.0, 1.0), w.tv.traffic); var old: Array = _f[k].nodes if _f.has(k) else []; var nodes := []; var mid := Vector3((k.y + 0.5) * s, 0.0, (k.z + 0.5) * s); var show: Array = []; var names := []
	for i in range(0, L.size(), 2):
		var n: String = KIND[L[i]]; var v: PackedFloat32Array = L[i + 1]; if k.x == 6: for a in range(0, v.size(), 12): for b in [0, 1, 2, 4, 5, 6, 8, 9, 10]: v[a + b] *= SHADE
		var mesh: Mesh = Levels.of(n)[-1] if k.x != 6 else Mats.model(n)[0].mesh; var m := Mats.multi(mesh, v.size() / 12, false); m.multimesh.buffer = v; m.multimesh.visible_instance_count = -1; m.position = mid; var span := _span(k.x); m.set_instance_shader_parameter("span", span); m.visibility_range_end = span.w + s + BACK; if span.x > s + BACK: m.visibility_range_begin = span.x - s - BACK
		if k.x != 6: m.set_instance_shader_parameter("whole", Levels.whole(n)); _tall_box(m, v, s); m.set_meta("v", v)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if k.x == 6 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 1; add_child(m); nodes.append(m); names.append(n)
		if k.x == 4: for a in range(0, v.size(), 12): show.append([n, Transform3D(Basis(Vector3(v[a], v[a + 4], v[a + 8]), Vector3(v[a + 1], v[a + 5], v[a + 9]), Vector3(v[a + 2], v[a + 6], v[a + 10])), Vector3(v[a + 3], v[a + 7], v[a + 11]) + mid)])
	for m in old: m.queue_free()
	_f[k] = {nodes = nodes, names = names}; _old.erase(k); nat.planted(k); if k.x == 4: changes += 1; _seen = false; _at = Vector3.INF; trees["t%d,%d" % [k.y, k.z]] = {ver = changes, xf = show}
func _span(l: int) -> Vector4:
	if l == 6: return Vector4(0, 0, 9000, 9001)
	if l == 3: return Vector4(0, 0, 110, 175)
	var at: int = TREES[l]; var lo: float = NEXT[at - 1] if at else 0.0; var hi: float = NEXT[at] if at < 2 else 1500.0; return Vector4(lo, lo, hi if at < 2 else 1400.0, hi)
const TREES := {4: 0, 8: 1, 5: 2}   ## layers of trees, from near to far
## Every field gets the plainest mesh that still shows all there is to see of it from here. Grass goes by the middle of the garden, all else by the eye.
func _steps() -> void:
	var c := get_viewport().get_camera_3d(); if c == null: return
	var r := Levels.reach(c); if r != _reach: _reach = r; Levels.turn(r, get_tree())
	var eye := c.global_position; var off := eye.distance_to(_mid); var q := PackedFloat32Array(); for l in LAYERS.size(): q.append_array([LAYERS[l][0], maxf(NEXT[TREES[l] - 1] - off, 0.0) if TREES[l] else 0.0] if TREES.has(l) else [0.0, 0.0])
	_put(nat.step(eye, q, Levels.starts(Levels.TREE, r))); _put(nat.step(eye, PackedFloat32Array([0, 0, 0, 0, 0, 0, LAYERS[3][0], 0]), Levels.starts(Levels.FLOWER, r)))
	var a := nat.step(Vector3(_mid.x, -1e3, _mid.z), PackedFloat32Array([side(0), 0]), Levels.starts(Levels.GRASS, r))
	for i in range(0, a.size(), 4): var f: Dictionary = _f.get(Vector3i(a[i], a[i + 1], a[i + 2]), {}); if not f.is_empty(): f.nodes[0].multimesh = _beds[0][a[i + 3]]
func _put(a: PackedInt32Array) -> void:
	for i in range(0, a.size(), 4):
		var f: Dictionary = _f.get(Vector3i(a[i], a[i + 1], a[i + 2]), {}); if not f.is_empty(): for j in f.nodes.size(): _dress(f.nodes[j], f.names[j], a[i + 3])
var _reach := -1.0; var _mid := Vector3.ZERO
## A MultiMesh of its own for each mesh it has ever been drawn with: to give one another mesh would read its places back from the graphics card.
func _dress(m: MultiMeshInstance3D, n: String, step: int) -> void:
	var made: Dictionary = m.get_meta("made", {}); if not made.has(step): var v: PackedFloat32Array = m.get_meta("v"); var d := Mats.multi(Levels.of(n)[step], v.size() / 12, false); d.multimesh.buffer = v; d.multimesh.visible_instance_count = -1; made[step] = d.multimesh; d.free(); m.set_meta("made", made)
	m.multimesh = made[step]
## Room for crowns in the wind and for larger leaves.
func _tall_box(m: MultiMeshInstance3D, v: PackedFloat32Array, s: float) -> void:
	var lo := INF; var hi := -INF; for i in range(7, v.size(), 12): lo = minf(lo, v[i]); hi = maxf(hi, v[i])
	m.custom_aabb = AABB(Vector3(-s * 0.5 - 9.0, lo - 2.0, -s * 0.5 - 9.0), Vector3(s + 18.0, hi - lo + 26.0, s + 18.0))

## c: the middle of what grows thick, see World.middle.
func update(c: Vector3, dt: float, all := false) -> void:
	RenderingServer.global_shader_parameter_set("middle", c); _mid = c
	if not _staged:   # paths people have worn since, once around in ten seconds
		_trod += dt; if _trod > 10.0 / PATHS: _trod = 0.0; nat.room(w.tv.traffic, _path, PATHS); _path = (_path + 1) % PATHS; if _path == 0: _rooms()
	_t += dt; if _t > TICK and not _staged: _t = 0.0; _piece = 0
	if ",".join(w.terrain.walls.keys()) != _stood: _relaid()
	if _piece < PIECES: _creep(0.05, _piece, PIECES); _piece += 1   # a little every frame
	if c.distance_squared_to(_at) > 9.0: _look(c)
	elif _t > TICK * 0.5: _rebuilt()   # never both in one frame
	var n := 0
	while not _want.is_empty() and (all or n < PER_FRAME * 4): n += 1 if GRASS.has(_want[-1].x) else 4; _grow(_want.pop_back())
	n = ceili(n / 4.0); if n < PER_FRAME: for k in _old.keys(): _grow(k); n += 1; if n >= PER_FRAME: break
	_steps(); _drift(c, dt, _wade(c)); _bow(c, dt)
## Grass and flowers bend away from whoever comes through. As many places as the shaders have, and the last four are kept for features.
const FEET := 12
func _wade(c: Vector3) -> PackedVector4Array:
	var a := PackedVector4Array(); var me := w.player.pos; a.append(Vector4(me.x, me.y, me.z, 0.75))
	for p in w.ents.people.values(): if a.size() < 8 and p.has("at") and p.at.distance_to(c) < 30.0 and p.at.distance_to(me) > 0.5: a.append(Vector4(p.at.x, p.at.y, p.at.z, 0.75))
	for e in w.ents.view.values():
		if a.size() >= 8: break
		var q := Vector3(e.pos.x, 0, e.pos.y); if Vector2(q.x - c.x, q.z - c.z).length() > 60.0: continue
		a.append(Vector4(q.x, w.terrain.height(q.x, q.z), q.z, {harvester = 5.0, worm = 6.0}.get(e.kind, 0.75)))
	for f: Feature in w.features.values(): for q in f.treads(c): if a.size() < FEET: a.append(q)
	var n := a.size(); a.resize(FEET); for k in ["leaf", "petal", "petalwhite", "pistil", "sun", "bloom"]: var m := Mats.slot(k); m.set_shader_parameter("push", a); m.set_shader_parameter("push_n", n)
	_green.set_shader_parameter("push", a); _green.set_shader_parameter("push_n", n)
	return a.slice(0, n)
## Trees lie down before the giants and rise behind them.
var _bowed := 0; var _rustle := 0.0
func _bow(c: Vector3, dt: float) -> void:
	var a := PackedVector4Array(); var d := PackedVector4Array(); _rustle -= dt; var now := _rustle <= 0.0
	for e in w.ents.view.values():
		if a.size() >= 6: break
		var s: Vector2 = GIANT.get(e.sub, GIANT.harvester) if e.kind == "harvester" and e.get("air", 0.0) < 2.0 else (GIANT.worm if e.kind == "worm" and e.state in ["approach", "emerge", "ride"] else Vector2.ZERO)
		if s == Vector2.ZERO or absf(e.pos.x - c.x) > 420.0 or absf(e.pos.y - c.z) > 420.0: continue
		var f := Vector2(-sin(e.yaw), -cos(e.yaw)); a.append(Vector4(e.pos.x, e.pos.y, s.x, s.y)); d.append(Vector4(f.x, f.y, 0, 0))
		if now and e.get("spd", 0.0) > 0.6: var q: Vector2 = e.pos + f * s.y; shake(w.terrain.at(q), s.x + 5.0, 0.22)
	if now: _rustle = 0.7
	var n := a.size(); if n == 0 and _bowed == 0: return
	_bowed = n; a.resize(6); d.resize(6); for k in CROWN: var m := Mats.slot(k); m.set_shader_parameter("bow", a); m.set_shader_parameter("bow_d", d); m.set_shader_parameter("bow_n", n)
## Leaves on their way down. How many there are follows the setting that thins out the grass.
func _drift(c: Vector3, dt: float, feet: PackedVector4Array) -> void:
	var want := int(LOOSE * clampf(Settings.v.scatter, 0.0, 1.0))
	if want != _count:
		_count = want; loose.setup(w.terrain.nat, want); if _lm: _lm.queue_free(); _lm = null
		if want > 0: var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/loose.gdshader"); _lm = Mats.multi(_leaf(), want, false, true); _lm.material_override = mat; _lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _lm.custom_aabb = AABB(Vector3.ONE * -80.0, Vector3.ONE * 160.0); add_child(_lm); _near(c)
	if _count == 0: return
	var o := c.snappedf(8.0); _lm.position = o
	if o != _spot: _spot = o; _seen = false
	if not _seen: _seen = true; _near(c)
	_lm.multimesh.buffer = loose.step(dt, o, w.sky.storm, feet, nat, 0.45); _lm.multimesh.visible_instance_count = -1
	var k := loose.shaking(); if k == 0 and _shook == 0: return
	_shook = k; var a := loose.shaken(); for q in CROWN: var m := Mats.slot(q); m.set_shader_parameter("shook", a); m.set_shader_parameter("shook_n", k)
## The trees whose leaves are worth watching.
func _near(c: Vector3) -> void:
	var a := PackedFloat32Array(); for f in trees.values(): for q in f.xf:
		var x: Transform3D = q[1]; var i := ["olive", "cypress", "pomegranate"].find(q[0]); if i >= 0 and x.origin.distance_squared_to(c) < 3600.0: a.append_array([x.origin.x, x.origin.y, x.origin.z, x.basis.x.length(), i])
	loose.stand(a)
## The trunks you could walk into.
func _boles(c: Vector3) -> void:
	var a := PackedVector3Array(); for f in trees.values(): for q in f.xf: var o: Vector3 = q[1].origin; if Vector2(o.x - c.x, o.z - c.z).length() < 14.0: a.append(Vector3(o.x, o.z, BOLE.get(q[0], 0.3) * q[1].basis.x.length()))
	for q in _own: if q[0].distance_to(Vector2(c.x, c.z)) < 14.0: a.append(Vector3(q[0].x, q[0].y, q[1]))
	nat.stand(a)
## The ground trembles, or someone strikes a trunk.
func shake(p: Vector3, reach: float, power: float) -> void: loose.shake(p, reach, power)
static func _leaf() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var q := [Vector3(0, 0, -0.17), Vector3(0.075, 0.03, -0.01), Vector3(0, 0, 0), Vector3(-0.075, 0.03, -0.01), Vector3(0, 0.025, 0.17)]
	for i in [0, 1, 2, 0, 2, 3, 1, 4, 2, 2, 4, 3]: st.add_vertex(q[i])
	st.generate_normals(); return st.commit()

# ---------------------------------------------------------------- scenes staged by hand: the trailer, the title, screenshots
## o: near (where the camera is), water, waste: [[x, z, reach, border]] used up, clear: [[x, z, r]] nothing grows, meadow: the same, flowers but no trees, stand: [[model, x, z, turn, size, up]]
func plant(world: World, mid: Vector2, o: Dictionary) -> void:
	if w == null: w = world; world.garden.queue_free(); world.garden = self; Settings.changed.connect(_opts)
	_staged = true; var c := PackedFloat32Array(); for q in o.get("clear", []): c.append_array([q[0], q[1], q[2]])
	var open := PackedFloat32Array(); for q in o.get("meadow", []): open.append_array([q[0], q[1], q[2]])
	nat.setup(w.terrain.nat, int(o.get("seed", w.terrain.seed)), c, open, 0.0); nat.pool(mid, 420.0, float(o.get("water", 0.16))); var a := PackedFloat32Array(); for q in o.get("waste", []): a.append_array([q[0], q[1], q[2], q[3]])
	nat.waste(a); if w.pool: w.pool.anew()
	life_tex = null; _built(); _pool(); _opts()
	for q in o.get("stand", []): stand(q[0], Vector2(q[1], q[2]), q[3] if q.size() > 3 else 0.0, q[4] if q.size() > 4 else 1.0, q[5] if q.size() > 5 else 0.0)
func stand(n: String, p: Vector2, yaw: float, s: float, up: float, rays := true) -> Node3D:
	var x := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(p.x, w.terrain.height(p.x, p.y) + up, p.y)); var d := Mats.node(n); d.transform = x; add_child(d); if rays: w.statics.append([n, x])
	return d
## For tests: what stands on screen by kind, [instances, triangles in thousands] of everything within its range.
func census(c: Vector3) -> Dictionary:
	var r := {}
	for k: Vector3i in _f: for j in _f[k].nodes.size():
		var m: MultiMeshInstance3D = _f[k].nodes[j]; var d := m.position.distance_to(Vector3(c.x, 0, c.z)); var s: Vector4 = m.get_instance_shader_parameter("span"); if d > s.w + side(k.x) or d < s.x - side(k.x): continue
		var mesh := m.multimesh.mesh; var t := 0; for i in mesh.get_surface_count(): t += mesh.surface_get_array_index_len(i) / 3
		var n := "%d %s" % [k.x, GRASS[k.x][2] if GRASS.has(k.x) else _f[k].names[j]]; if k.x != 6 and not GRASS.has(k.x) or k.x == 0: n += " step %d" % Levels.of("tuft" if k.x == 0 else _f[k].names[j]).find(mesh)
		var o: Array = r.get(n, [0, 0.0]); r[n] = [o[0] + m.multimesh.instance_count, o[1] + m.multimesh.instance_count * t / 1000.0]
	return r
