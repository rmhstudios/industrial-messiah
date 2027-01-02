extends Feature
## The clouds as one sees them, and how one moves there: light, and home over any edge. The islands themselves are native/src/clouds.rs. While you are
## up there nothing of the garden is drawn: they lie beside it, see `Data.CLOUD`.

const D := Data.CLOUD
const OPENS := 0.7                     ## seconds the white takes to clear once you are out of the clouds
var above := false                     ## the eye is up there
var relief: ImageTexture               ## the islands for radar and map
var _white := ColorRect.new(); var _veil := 0.0
var _pale := 0.0; var _then := Callable()   ## the white on the ladder, and what happens behind it
var _light := false                    ## the body is up there and falls slowly
var _loft := Node3D.new()              ## islands, heaps, sea and manna, drawn only while `above`
var _mats: Array[ShaderMaterial] = []  ## island, heap, manna, sea
var _ball := SphereMesh.new()
const PALES := 0.3                     ## seconds the picture takes to turn white on the ladder
const RISE := 60.0; const ANGELS := 14; const CLIMB := 5.0   ## metres of the ladder in the garden, lights that go up and down it, m/s of one
var _heads := {}                       ## id of a ladder -> its upper end
var _angels: MultiMeshInstance3D; var _t := 0.0
const PUFFS := 36; var _crown: MultiMeshInstance3D; var _crowned := []   ## the cloud each ladder goes into, and the ids of the ladders that have one
var _full := {}                        ## id of a rod -> seconds it still shines
var _bolts: Array[MeshInstance3D] = []
const PIECES := 8                      ## pieces of the islands to a side
const SEA := 34.0                      ## metres the sea of cloud lies under the islands' floor
## Heaps round the flanks, a row a line: how far under the floor their tops are, their radius, how far apart, how far out from the rim.
const HEAPS := [[0.8, 1.9, 1.5, 0.1], [2.2, 2.6, 2.6, 0.5], [4.5, 3.5, 3.4, 0.8], [10.0, 5.0, 4.8, 1.3], [19.0, 7.0, 7.0, 2.6]]

func _ready() -> void:
	var c := CanvasLayer.new(); c.layer = 0; add_child(c); _white.color = Color(0.97, 0.97, 1.0); _white.set_anchors_preset(Control.PRESET_FULL_RECT); _white.mouse_filter = Control.MOUSE_FILTER_IGNORE; _white.visible = false; c.add_child(_white)
	var im := Image.create_from_data(257, 257, false, Image.FORMAT_RF, w.terrain.nat.cloud_chart().to_byte_array()); im.generate_mipmaps(); relief = ImageTexture.create_from_image(im)
	_loft.visible = false; add_child(_loft); _paint(); _islands(); _heap(); _sea(); _drifts()
	_angels = Mats.multi(_ball, 64); _angels.material_override = _lit(Color(1.0, 0.93, 0.72, 0.9)); _angels.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _angels.multimesh.visible_instance_count = 0; add_child(_angels)
	_crown = Mats.multi(_ball, PUFFS * 8); _crown.material_override = _mats[1].duplicate(); _crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _crown.multimesh.visible_instance_count = 0; add_child(_crown)
	for i in 3: var m := MeshInstance3D.new(); m.mesh = _streak(i); m.material_override = _lit(Color(0.72, 0.84, 1.0, 1.0)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); _bolts.append(m)
	w.builds.changed.connect(_built)
static func _lit(c: Color) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true; m.albedo_color = c; return m
## A bolt, 90 m from the sky to the tip of a rod: two bands across each other, bent alike.
static func _streak(k: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 11 + k; var v := PackedVector3Array(); var ix := PackedInt32Array(); var at := Vector3.ZERO
	for i in 19:
		var wide := 0.07 + 0.012 * i; for d: Vector3 in [Vector3.RIGHT, Vector3.BACK]: v.append(at - d * wide); v.append(at + d * wide)
		if i: for j in [0, 2]: var a := (i - 1) * 4 + int(j); ix.append_array([a, a + 1, a + 4, a + 1, a + 5, a + 4])
		at += Vector3(r.randf_range(-1.9, 1.9), 5.0, r.randf_range(-1.9, 1.9))
	var l := []; l.resize(Mesh.ARRAY_MAX); l[Mesh.ARRAY_VERTEX] = v; l[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l); return m
func _built(b: Factory.B, there: bool) -> void:
	if b.kind != "jacob": return
	if _heads.has(b.id): _heads[b.id].queue_free(); _heads.erase(b.id)
	if there and above: _head(b)
func _head(b: Factory.B) -> void:
	if not _heads.has(b.id): var n := Mats.node("ladder_head"); var c := Data.skyward(b.center()); n.position = Vector3(c.x, w.terrain.height(c.x, c.y), c.y); n.rotation.y = BuildView.yaw(b.rot); _loft.add_child(n); _heads[b.id] = n
func hello(d: Dictionary) -> void: for bid: int in d.get("full", {}): _full[bid] = float(d.full[bid])
func on(m: String, d: Variant) -> bool:
	if m != "bolt": return false
	var b: Factory.B = w.fac.all.get(d[0]); if b == null: return true
	_full[b.id] = D.charge; w.builds.fill(b, 1.0); var top := w.terrain.at(b.center()) + Vector3.UP * 6.1; if not above: return true
	Sfx.play("thunder", top, 0.8, 1.15); w.fx.sparks(top, 10)
	for q in _bolts: if not q.visible: q.position = top; q.rotation.y = randf() * TAU; q.visible = true; q.set_meta("t", 0.0); break
	return true

# ---------------------------------------------------------------- what is seen
func _paint() -> void:
	for i in 4:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/loft%s.gdshader" % ("_sea" if i == 3 else "")); m.set_shader_parameter("noise_t", Mats.tex("noise")); m.set_shader_parameter("floor_y", D.floor); _mats.append(m)
		if i < 3: m.set_shader_parameter("kind", i)
	_mats[2].set_shader_parameter("manna", Color(Data.ITEMS.raw_spice.color).lightened(0.35))
	_ball.radius = 1.0; _ball.height = 2.0; _ball.radial_segments = 20; _ball.rings = 10
func _shown(mesh: Mesh, mat: Material, into: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; (into if into else _loft).add_child(m); return m
func _mesh(l: Array) -> ArrayMesh: var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l); return a
func _islands() -> void:
	for j in PIECES: for i in PIECES:
		var l: Array = w.terrain.nat.cloud_mesh(i, j); if not l.is_empty(): _shown(_mesh(l[0]), _mats[0]).position = Vector3(D.aside * Data.TILE - D.half, 0, -D.half)
## Towers that fall straight into the sea look like a skirt: balls of cloud along the rim, outside it and under it, make them heaped. None reaches up
## to where one walks. All of it follows from the island and the seed.
func _heap() -> void:
	var c: PackedFloat32Array = w.terrain.nat.cloud_chart(); var rim := []   # [place, the way out]
	for z in range(1, 256): for x in range(1, 256):
		var k := z * 257 + x; if c[k] <= 0.0 or c[k] > 8.0: continue
		var out := Vector2(c[k + 1] - c[k - 1], c[k + 257] - c[k - 257]).normalized(); rim.append([Vector2(x, z), out])
	var rng := RandomNumberGenerator.new(); rng.seed = w.terrain.seed; var at: Array[Transform3D] = []; var corner := Vector2(D.aside * Data.TILE - D.half, -D.half)
	for i in range(rim.size() - 1, 0, -1): var j := rng.randi_range(0, i); var q: Array = rim[i]; rim[i] = rim[j]; rim[j] = q
	for row: Array in HEAPS:
		var taken := {}
		for q: Array in rim:
			var p: Vector2 = q[0]; var cell := Vector2i((p / row[2]).floor()); var free := true
			for a in [-1, 0, 1]: for b in [-1, 0, 1]: for o: Vector2 in taken.get(cell + Vector2i(a, b), []): if o.distance_to(p) < row[2]: free = false
			if not free: continue
			if not taken.has(cell): taken[cell] = []
			taken[cell].append(p)
			var r: float = row[1] * rng.randf_range(0.6, 1.3); var top: float = row[0] * rng.randf_range(0.9, 1.35); var m: Vector2 = corner + p + q[1] * (row[3] * rng.randf_range(0.6, 1.3) - 0.45)
			at.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * r), Vector3(m.x, D.floor - top - r * 1.2, m.y)))
	_scatter(_ball, _mats[1], at)
func _scatter(mesh: Mesh, mat: Material, at: Array[Transform3D]) -> MultiMeshInstance3D:
	var n := Mats.multi(mesh, at.size()); n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in at.size(): n.multimesh.set_instance_transform(i, at[i]); n.multimesh.set_instance_custom_data(i, Color(fmod(i * 0.618034, 1.0) * 0.99 + 0.01, 0, 0, 0))
	n.multimesh.visible_instance_count = at.size(); _loft.add_child(n); return n
## One disc round the middle of the islands, fine under them and coarse far out. It stands still, so no mound swims as the eye moves.
func _sea() -> void:
	const SEGS := 180
	var far: Array[float] = [0.0]; while far[-1] < 2000.0: far.append(far[-1] + maxf(3.5, far[-1] * 0.045))
	var v := PackedVector3Array(); var ix := PackedInt32Array()   # the outermost ring first: see-through, what lies farther has to be drawn before
	for r in far: for k in SEGS: var d := Vector2.from_angle(k * TAU / SEGS) * r; v.append(Vector3(d.x, 0, d.y))
	for i in range(far.size() - 2, -1, -1): for k in SEGS: var a := i * SEGS + k; var b := i * SEGS + (k + 1) % SEGS; ix.append_array([a, a + SEGS, b, b, a + SEGS, b + SEGS])
	var l := []; l.resize(Mesh.ARRAY_MAX); l[Mesh.ARRAY_VERTEX] = v; l[Mesh.ARRAY_INDEX] = ix
	var m := _shown(_mesh(l), _mats[3]); m.position = Vector3(D.aside * Data.TILE, D.floor - SEA - 6.0, 0); m.extra_cull_margin = 12.0
## Manna that gathers before it falls: a low heap of pale flakes on every drift, low enough to walk through.
func _drifts() -> void:
	var flake := SphereMesh.new(); flake.radius = 1.0; flake.height = 2.0; flake.radial_segments = 7; flake.rings = 3
	var rng := RandomNumberGenerator.new(); rng.seed = w.terrain.seed + 7; var at: Array[Transform3D] = []
	for o in w.terrain.ores:
		if not Data.above(o.pos.x): continue
		var R: float = o.r; var v := PackedVector3Array(); var no := PackedVector3Array(); var co := PackedColorArray(); var ix := PackedInt32Array(); const RINGS := 9; const SEGS := 40
		var high := func(p: Vector2) -> float: var k := p.distance_to(o.pos) / R; return w.terrain.height(p.x, p.y) + 0.2 * maxf(0.0, 1.0 - k * k) * (0.8 + 0.25 * sin(p.x * 2.3) * sin(p.y * 1.9)) - 0.015
		for i in RINGS + 1: for k in SEGS:
			var p: Vector2 = o.pos + Vector2.from_angle(k * TAU / SEGS) * R * (i / float(RINGS)) * (0.86 + 0.14 * sin(k * TAU / SEGS * 5.0 + o.pos.y)); v.append(Vector3(p.x, high.call(p), p.y)); co.append(Color(i / float(RINGS), 0, 0))
			no.append(Vector3(high.call(p - Vector2(0.2, 0)) - high.call(p + Vector2(0.2, 0)), 0.4, high.call(p - Vector2(0, 0.2)) - high.call(p + Vector2(0, 0.2))).normalized())
		for i in RINGS: for k in SEGS: var a := i * SEGS + k; var b := i * SEGS + (k + 1) % SEGS; ix.append_array([a, a + SEGS, b, b, a + SEGS, b + SEGS])
		var l := []; l.resize(Mesh.ARRAY_MAX); l[Mesh.ARRAY_VERTEX] = v; l[Mesh.ARRAY_NORMAL] = no; l[Mesh.ARRAY_COLOR] = co; l[Mesh.ARRAY_INDEX] = ix; _shown(_mesh(l), _mats[2])
		for i in 480:
			var k := pow(rng.randf(), 0.7) * 1.08; var p: Vector2 = o.pos + Vector2.from_angle(rng.randf() * TAU) * R * k; var s := rng.randf_range(0.09, 0.19) * (1.15 - 0.4 * k)
			var lift := 0.02 + rng.randf() * 0.09 * maxf(0.0, 1.0 - k)
			at.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))) * Basis.from_scale(Vector3(s, s * 0.38, s * 0.8)), Vector3(p.x, high.call(p) + lift, p.y)))
	_scatter(flake, _mats[2], at).visibility_range_end = 400.0
## The islands' mesh, balls and flakes many at a time, and the see-through sea: each is a pipeline of its own.
func warm(stand: Node3D) -> void:
	for n: Node in _loft.get_children():
		if n is MultiMeshInstance3D: var q := Mats.multi(n.multimesh.mesh, 1); q.material_override = n.material_override; q.multimesh.set_instance_transform(0, Transform3D()); q.multimesh.visible_instance_count = 1; q.cast_shadow = n.cast_shadow; stand.add_child(q)
	for i in 4:
		var l := []; l.resize(Mesh.ARRAY_MAX); l[0] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP]); l[1] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]); if i == 0 or i == 2: l[3] = PackedColorArray([Color.RED, Color.RED, Color.RED])
		l[12] = PackedInt32Array([0, 2, 1]); _shown(_mesh(l), _mats[i], stand)
	_shown(_bolts[0].mesh, _bolts[0].material_override, stand); var a := Mats.multi(_ball, 1); a.material_override = _angels.material_override; a.multimesh.set_instance_transform(0, Transform3D()); a.multimesh.visible_instance_count = 1; a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; stand.add_child(a); stand.add_child(Mats.node("ladder_head"))

func step(dt: float) -> void:
	var p := w.player; var up := Data.above(p.pos.x); if up != _light: _light = up; p.gait.pull(D.fall if up else Data.GAIT.fall); w.figs.gust = 0.45 if up else 0.0
	if up and not p.dead and not p.on: _leap()
	else: _veil = maxf(0.0, _veil - dt / OPENS)
	if _then.is_valid():
		_pale = minf(1.0, _pale + dt / PALES); if _pale >= 1.0: var f := _then; _then = Callable(); f.call()
	else: _pale = maxf(0.0, _pale - dt / OPENS)
	var white := maxf(_veil, _pale); _white.visible = white > 0.0; _white.color.a = smoothstep(0.0, 1.0, white); _t += dt; _shine(dt); _climbers()
	var b := Data.above(w.cam_pos().x); if b != above: _go(b)
	if above: _hush()
## Rods that a bolt has filled, and the bolts themselves, each one soft swell of light: nothing here may flicker.
func _shine(dt: float) -> void:
	for bid: int in _full.keys():
		_full[bid] -= dt; var b: Factory.B = w.fac.all.get(bid); if b == null: _full.erase(bid); continue
		w.builds.fill(b, clampf(_full[bid] / 4.0, 0.0, 1.0)); if _full[bid] <= 0.0: _full.erase(bid)
	for q in _bolts: if q.visible: var t: float = q.get_meta("t") + dt; q.set_meta("t", t); q.material_override.albedo_color.a = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.15, 0.9, t)); q.visible = t < 0.9 and above
## "And behold the angels of God ascending and descending on it": small lights, half of them up and half of them down.
func _climbers() -> void:
	var c := w.cam_pos(); var n := 0
	if not above: for b: Factory.B in w.fac.of("jacob"):
		var base := w.terrain.at(b.center()); if Vector2(c.x - base.x, c.z - base.z).length() > 500.0: continue
		var turn := Basis(Vector3.UP, BuildView.yaw(b.rot))
		for i in ANGELS:
			if n >= 64: break
			var up := i % 2 == 0; var y := fposmod(_t * CLIMB * (0.8 + 0.05 * i) * (1.0 if up else -1.0) + i * RISE / ANGELS * 2.0, RISE); var side := (0.42 if up else -0.42) + 0.12 * sin(_t * 0.9 + i)
			var fade := smoothstep(0.0, 5.0, y) * (1.0 - smoothstep(RISE - 9.0, RISE, y)); _angels.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(0.11, 0.19, 0.11) * fade), base + turn * Vector3(side, y + 0.9, -(0.80 - 1.45 * y / 60.0)))); n += 1
	_angels.multimesh.visible_instance_count = n
	_crown.visible = not above; var ids := w.fac.of("jacob").map(func(b): return b.id); if ids != _crowned: _crowned = ids; _crowns()
## A small cloud round the upper end, so that no ladder just stops in the open sky.
func _crowns() -> void:
	var n := 0; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for b: Factory.B in w.fac.of("jacob").slice(0, 8):
		var top := w.terrain.at(b.center()) + Vector3.UP * (RISE + 0.5); if n == 0: _crown.material_override.set_shader_parameter("floor_y", top.y + 28.0)   # as white as the sea below the islands: from under it one sees only the shaded side
		for i in PUFFS:
			var far := sqrt(float(i) / PUFFS); var d := Vector2.from_angle(i * 2.4) * far * 9.0; var r := lerpf(3.8, 1.5, far) * rng.randf_range(0.85, 1.15)
			_crown.multimesh.set_instance_transform(n, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(r * 1.3, r * 0.6, r * 1.3)), top + Vector3(d.x * 1.3, r * 0.45 + rng.randf_range(-0.3, 0.9) * (1.0 - far), d.y))); _crown.multimesh.set_instance_custom_data(n, Color(0.5, 0, 0, 0)); n += 1
	_crown.multimesh.visible_instance_count = n

# ---------------------------------------------------------------- the ladder
func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	var p := w.player; if not p.able() or p.on or Data.below(p.pos.x): return {}
	var there := Data.above(p.pos.x); var q := Data.skyward(p.p2()) if there else p.p2()
	for b: Factory.B in w.fac.of("jacob"): if Factory.gap(b, q) < (0.2 if there else D.near): return {use = "ascend", id = b.id, text = "Climb down" if there else "Climb to the clouds", late = true, aside = true}
	return {}
func use(t: Dictionary) -> bool:
	if t.get("use") != "ascend" or _then.is_valid(): return false
	var b: Factory.B = w.fac.all.get(t.id); if b: Sfx.play("cloth", w.player.pos); _then = _climb.bind(b)
	return true
## Behind the white: you stand at the other end, with your back to the ladder.
func _climb(b: Factory.B) -> void:
	var p := w.player; if p.dead or p.on or p.vehicle or p.worm or not w.fac.all.has(b.id): return
	var d := Vector2(Factory.DIRS[b.rot]); var c := Data.skyward(b.center()) + d * 1.3 if not Data.above(p.pos.x) else b.center() + d * (b.size + 0.9)
	p.set_build(""); p.vel = Vector3.ZERO; p.hop(w.terrain.at(c)); p.yaw = atan2(-d.x, -d.y); p.body_yaw = p.yaw; p.grounded = true; Sfx.play("step_rock", p.pos)
## Where a ladder could stand is hard to tell from the ground.
func ghost_word(type: String, at: Vector2) -> String:
	if type != "jacob" or Data.apart(at.x): return ""
	var most := INF; var way := Vector2.ZERO
	for h: Vector3 in w.terrain.nat.islands(): var to := Data.skyward(Vector2(h.x, h.z)) - at; var far := to.length() - h.y + 3.0; if far < most: most = far; way = to
	return "The nearest cloud hangs %d m %s" % [ceili(most), w.feature("orders").WAYS[posmod(roundi(way.angle() / (PI / 4.0)), 8)]] if most > 0.0 else ""
func word(b: Factory.B) -> String:
	if not Data.above(b.center().x) or not b.kind in ["belt", "tunnel"] or b.id >= Guess.TEMP: return ""
	var to: int = w.fac.nat.pours(b.id); return "" if to == 0 else "Nothing below catches it" if to < 0 or not w.fac.all.has(to) else "Pours into: %s" % w.fac.all[to].def.name
## Whoever goes over an edge falls into white, and out of the sky over the same place in the garden.
func _leap() -> void:
	var p := w.player; var deep: float = D.floor - 4.0 - p.pos.y; _veil = clampf(deep / (D.gone - 6.0), 0.0, 1.0); if deep < D.gone - 4.0: return
	var to := Data.skyward(p.p2()); var y: float = w.terrain.height(to.x, to.y) + D.high; _veil = 1.0; p.grounded = false; p.hop(Vector3(to.x, y, to.y)); Sfx.play("cloth", p.pos)
## Only one of the places is drawn.
func _go(up: bool) -> void:
	above = up; _loft.visible = up; for n: Node3D in [w.tv, w.garden]: n.visible = not up
	if up: for b: Factory.B in w.fac.of("jacob"): _head(b)
	if w.features.has("fruit"): w.features.fruit.visible = not up   # its star is made to be seen from anywhere, but not from heaven
	if not up: _hush()
## Of what is built, too, only what stands up here is drawn: the tops of the garden's tallest would stand in this sky. Said again and again, for
## the factory makes its pictures anew whenever something is built down there.
func _hush() -> void:
	for c: Dictionary in w.builds.cells.values():
		var b: Factory.B = w.fac.all.get(c.ids[0]) if not c.ids.is_empty() else null; if b == null: continue
		var seen := not above or Data.above(b.center().x); for n: Node3D in c.nodes: n.visible = seen
func _exit_tree() -> void: if above: _go(false)

func map(c: Control, at: Callable) -> void:
	for b: Factory.B in w.fac.of("jacob"):
		var q: Vector2 = at.call(Data.skyward(b.center()) if above else b.center()); if q.is_finite(): c.draw_circle(q, 5.0, UI.INK, true, -1, true); c.draw_circle(q, 3.6, UI.AMBER, true, -1, true)
func on_map(m: Control, to: Callable, k: float) -> void:
	if above:
		for o in w.terrain.ores: if Data.above(o.pos.x): var q: Vector2 = to.call(o.pos); m.draw_circle(q, 6.5, UI.INK, true, -1, true); m.draw_circle(q, 5.0, Color(Data.ITEMS[o.item].color).lightened(0.25), true, -1, true)
	elif w.st.techs.has("ladder"): for h: Vector3 in w.terrain.nat.islands(): m.draw_circle(to.call(Data.skyward(Vector2(h.x, h.z))), h.y * k, Color(1.0, 1.0, 1.0, 0.28), true, -1, true)
func map_side(v: VBoxContainer) -> void:
	var l := [["Drift of manna", Color(Data.ITEMS.raw_spice.color).lightened(0.25)]] if above else [["Cloud overhead", Color(0.80, 0.88, 0.86)]] if w.st.techs.has("ladder") else []
	if w.fac.of("jacob"): l.push_front(["Jacob's ladder", UI.AMBER])
	for q in l: var h := UI.h(8); var d := ColorRect.new(); d.color = q[1]; d.custom_minimum_size = Vector2(9, 9); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(d); h.add_child(UI.label(q[0], 13, UI.DIM)); v.add_child(h)
