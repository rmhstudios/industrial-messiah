class_name BuildView
extends Node3D
## Draws every building with MultiMeshes grouped into 64 m cells, so thousands of belts cost a few draw calls each
## and off-screen parts of the factory are culled. All machine motion happens in the shader.

const CELL := 32
const SMALL := ["belt1", "belt2", "belt3", "splitter", "sorter", "tunnel", "wall", "port"]
var fac: Factory; var t: Terrain
var cells := {}            ## "x,y,type" -> {ids, xf, nodes, parts, cap, ver}: ver counts changes, for the ray tracer
var changes := 0; var dirty := {}; var active := {}; var belt_view := NativeBeltView.new(); var item_nodes: Array = []; var item_rids: Array[RID] = []
const ITEM_CAP := 6000
const SHAPES := {raw_spice = 1, ore_fe = 1, ore_cu = 1, sand = 1, residue = 1, feed = 1, plate = 2, steel = 2, wire = 2, refined = 2, glass = 2, canned = 3, fuel = 3, water = 3, bile = 3, essence = 3, elixir = 3}

func setup(f: Factory, terrain: Terrain) -> void:
	fac = f; t = terrain; var sh := PackedInt32Array([0]); var co := PackedColorArray([Color.WHITE])
	for k in Data.ITEMS: sh.append(SHAPES.get(k, 0)); co.append((Data.ITEMS[k].color as Color).srgb_to_linear())
	belt_view.setup(sh, co, 4)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.68; m.metallic = 0.15; m.albedo_texture = null; m.normal_enabled = false
	for n in ["item", "pile", "ingot", "can"]:
		var mesh: Mesh = Mats.model(n)[0].mesh.duplicate(); for i in mesh.get_surface_count(): mesh.surface_set_material(i, m)
		var mi := Mats.multi(mesh, 256, false, true); mi.custom_aabb = AABB(Vector3(-1100, -50, -1100), Vector3(2200, 300, 2200)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); item_nodes.append(mi); item_rids.append(mi.multimesh.get_rid())
	for b in fac.all.values(): touch(b); _near(b)
	Settings.changed.connect(_opts); _trims(0.0, true); flush()
func _opts() -> void:
	for k in cells: for n in cells[k].nodes: n.visibility_range_end = Settings.v.builds if String(k).get_slice(",", 2) in SMALL else 0.0

func base_y(type: String, pos: Vector2i) -> float:
	var f := fac.level_at(pos); if not is_nan(f): return f
	var n: int = Data.BUILDINGS[type].size; var s := 0.0; var hi := -1e9; var c := 0
	for y in n + 1: for x in n + 1: var h := t.height((pos.x + x) * 2.0, (pos.y + y) * 2.0); s += h; hi = maxf(hi, h); c += 1
	return lerpf(s / c, hi, 0.35)
static func yaw(rot: int) -> float: return -PI * 0.5 - rot * PI * 0.5
static func dirv(rot: int) -> Vector3: var d: Vector2i = Factory.DIRS[rot]; return Vector3(d.x, 0, d.y)

func feeds(from: Vector2i, to: Vector2i) -> bool:
	var o := fac.at(from); if o == null: return false
	if not Factory.beltlike(o): return false
	return o.pos + Factory.DIRS[o.rot] == to or o.kind == "splitter"
## 0 straight, -1 fed from the left, 1 fed from the right.
func bend(b: Factory.B) -> int:
	if b.kind != "belt": return 0
	var d: Vector2i = Factory.DIRS[b.rot]; if fac.at(b.pos - d) != null and (feeds(b.pos - d, b.pos) or not Factory.beltlike(fac.at(b.pos - d))): return 0
	var r: Vector2i = Factory.DIRS[(b.rot + 1) % 4]; var fr := feeds(b.pos + r, b.pos); var fl := feeds(b.pos - r, b.pos)
	return 0 if fr == fl else (1 if fr else -1)
func shape(b: Factory.B) -> String:
	var k := bend(b); return b.type if k == 0 else ("corner_r" if k > 0 else "corner_l")
## Where a piece of a room goes, standing or still wished for.
func piece_at(type: String, pos: Vector2i, rot: int, level := NAN) -> Transform3D:
	var l: int = Data.BUILDINGS[type].layer; var c := Vector2(pos) * 2.0 + (Vector2.ONE if l < 2 else (Vector2(0, 1) if rot & 1 == 0 else Vector2(1, 0))); var y := level if not is_nan(level) else fac.level_for(type, pos, rot)
	return Transform3D(Basis(Vector3.UP, yaw(rot & 1 if l == 2 else 0)), Vector3(c.x, y + (Data.ROOM_H if l == 1 else 0.0), c.y))
func transform_of(b: Factory.B) -> Transform3D:
	if b.kind == "shell": return piece_at(b.type, b.pos, b.rot, b.level)
	var c := b.center(); var d := dirv(b.rot); var deck := fac.level_at(b.pos); if not is_nan(deck) and b.size == 1: return Transform3D(Basis(Vector3.UP, yaw(b.rot)), Vector3(c.x, deck, c.y))
	if b.size == 1 and b.kind != "wall" and b.kind != "turret" and b.kind != "repair" and b.kind != "thumper":
		var hf := t.height(c.x + d.x, c.y + d.z); var hb := t.height(c.x - d.x, c.y - d.z); if bend(b) != 0: var m := (hf + hb) * 0.5; hf = m; hb = m
		return Transform3D(Basis(Vector3(-d.z, 0, d.x), Vector3.UP, Vector3(-d.x, (hb - hf) * 0.5, -d.z)), Vector3(c.x, (hf + hb) * 0.5, c.y))
	return Transform3D(Basis(Vector3.UP, yaw(b.rot)), Vector3(c.x, base_y(b.type, b.pos), c.y))

## Every change touches one instance. A cell is rewritten only when it runs out of room.
func _key(b: Factory.B) -> String: return "%d,%d,%s" % [floori(b.pos.x / float(CELL)), floori(b.pos.y / float(CELL)), shape(b)]
func touch(b: Factory.B) -> void:
	var k := _key(b)
	if b.data.get("vk", "") != k:
		_leave(b); b.data.vk = k
		if not cells.has(k): cells[k] = {ids = [], nodes = [], cap = 0, xf = [], ver = 0}
		b.data.vi = cells[k].ids.size(); cells[k].ids.append(b.id); cells[k].xf.append(null)
	var c: Dictionary = cells[k]; b.data.xf = transform_of(b); c.xf[b.data.vi] = b.data.xf; c.ver += 1; changes += 1
	if c.ids.size() > c.cap: dirty[k] = true
	else: _write(c, b.data.vi, true)
	if Factory.beltlike(b): _place(b)
func _leave(b: Factory.B) -> void:
	if not b.data.has("vk"): return
	var c: Dictionary = cells[b.data.vk]; var i: int = b.data.vi; var end: int = c.ids.size() - 1; b.data.erase("vk"); b.data.erase("vi"); c.ver += 1; changes += 1
	if i != end: c.ids[i] = c.ids[end]; c.xf[i] = c.xf[end]; var o: Factory.B = fac.all.get(c.ids[i]); if o: o.data.vi = i   # the last one takes its place
	c.ids.pop_back(); c.xf.pop_back(); if i != end and end <= c.cap: _write(c, i, false)
	for n in c.nodes: n.multimesh.visible_instance_count = mini(end, c.cap)
## What the shader knows of a building: does it work, and how fast does its belt run.
func _state(id: int, on: bool) -> Color: var b: Factory.B = fac.all.get(id); return Color(float(on), float(b.def.speed) if b and Factory.beltlike(b) else 0.0, b.data.get("life", 0.0) if b else 0.0, 0)
func _write(c: Dictionary, i: int, count: bool) -> void:
	var on := _state(c.ids[i], active.has(c.ids[i]))
	for p in c.nodes.size(): var m: MultiMesh = c.nodes[p].multimesh; m.set_instance_transform(i, c.xf[i] * c.parts[p].xf); m.set_instance_custom_data(i, on); if count: m.visible_instance_count = mini(c.ids.size(), c.cap)
## Belts next to a changed building may bend differently now. Call after the change.
func around(pos: Vector2i, size := 1) -> void:
	for i in size: for q in [Vector2i(i, -1), Vector2i(i, size), Vector2i(-1, i), Vector2i(size, i)]: var o := fac.at(pos + q); if o and o.kind == "belt": touch(o)
func added(b: Factory.B, now := false) -> void:
	touch(b); around(b.pos, b.size); _near(b); if not now: young[b.id] = 0.0
## Stonework that comes by itself where a roofed room ends: a parapet and a splayed foot on its outer walls, buttresses
## on its corners and where rooms meet. Only looks, nobody owns it. Kept as cells like any building, with -1 for an id.
var _look_at := {}; var _trim := {}; var _fresh := {}; var _age := 0.0
func _near(b: Factory.B) -> void: if not fac.shell.is_empty() or b.kind == "shell": for y in range(-2, b.size + 2): for x in range(-2, b.size + 2): _look_at[b.pos + Vector2i(x, y)] = true
func _trims(dt: float, now := false) -> void:
	_age += dt; var redo := {}
	for p: Vector2i in _look_at:
		var had: Array = _trim.get(p, []); var r := fac.stonework(p); if had.size() == r.size() and range(r.size()).all(func(i): return had[i][0] == r[i][0] and had[i][1] == r[i][1]): continue
		var c := "%d,%d," % [floori(p.x / float(CELL)), floori(p.y / float(CELL))]
		for x in had: cells[c + x[0]].at.erase(p); redo[c + x[0]] = true
		for x in r:
			var k: String = c + x[0]; if not cells.has(k): cells[k] = {ids = [], nodes = [], cap = 0, xf = [], ver = 0, at = {}}
			if not cells[k].at.has(p): cells[k].at[p] = []
			var old := had.any(func(h): return h[0] == x[0] and h[1] == x[1]); cells[k].at[p].append([x[1], -9.0 if now or old else _age]); redo[k] = true; if not now: _fresh[k] = _age
		if r.is_empty(): _trim.erase(p)
		else: _trim[p] = r
	_look_at.clear(); for k in _fresh.keys(): redo[k] = true; if _age - _fresh[k] > 0.7: _fresh.erase(k)
	for k: String in redo:
		var c: Dictionary = cells[k]; c.xf = []; c.ids = []; c.ver += 1; changes += 1
		for p in c.at: for x in c.at[p]: var g := clampf((_age - x[1]) / 0.6, 0.0, 1.0); c.xf.append((x[0] as Transform3D).scaled_local(Vector3(1, 1.0 - pow(1.0 - g, 3.0) * 0.95, 1))); c.ids.append(-1)
		if c.ids.size() > c.cap: dirty[k] = true; continue
		for i in c.ids.size(): _write(c, i, false)
		for n in c.nodes: n.multimesh.visible_instance_count = c.ids.size()
## At night the machines nearest to you light the ground in front of them. A fixed set of lamps moves from one to the next.
var lamps: Array = []; var dark := 0.0; var _look := 0.0
func _lamps(dt: float, cam: Vector3) -> void:
	if lamps.is_empty(): for i in 14: var l := OmniLight3D.new(); l.visible = false; l.light_color = Color(1.0, 0.62, 0.30); l.omni_attenuation = 1.3; l.light_specular = 0.6; add_child(l); lamps.append({l = l, id = -1, k = 0.0})
	_look -= dt; if _look <= 0.0: _look = 0.5; _share_lamps(cam)
	for i in lamps.size():
		var q: Dictionary = lamps[i]; var b: Factory.B = fac.all.get(q.id); q.k = move_toward(q.k, 1.0 if b and q.get("stay", false) else 0.0, dt * 1.6); var on: float = q.k * dark; q.l.visible = on > 0.01; if b == null or not q.l.visible: continue
		var x: Transform3D = b.data.get("xf", Transform3D.IDENTITY); var big := b.kind == "hub"; q.l.position = x.origin + x.basis.z.normalized() * (b.size + 1.2) + Vector3.UP * (5.5 if big else 2.6); q.l.omni_range = 26.0 if big else 9.0 + b.size; q.l.light_energy = on * (7.0 if big else 2.6) * (1.0 if active.has(q.id) or big else 0.55)
func _share_lamps(cam: Vector3) -> void:
	var near := []
	if dark > 0.02:
		for b: Factory.B in fac.machines:
			if b.size < 2 or not b.data.has("xf"): continue
			var d := (b.data.xf as Transform3D).origin.distance_squared_to(cam) / (9.0 if b.kind == "hub" else 1.0); if d < 25600.0: near.append([d, b.id])
	near.sort_custom(func(a, b): return a[0] < b[0]); var want := {}
	for q in near.slice(0, lamps.size() - 2): want[q[1]] = true
	for q in lamps: q.stay = want.erase(q.id)
	for q in lamps:
		if q.stay or q.k > 0.0 or want.is_empty(): continue
		q.id = want.keys()[0]; want.erase(q.id); q.stay = true
## New buildings unfold out of the ground instead of popping up.
var young := {}
func grow(dt: float) -> void:
	for id: int in young.keys():
		var b: Factory.B = fac.all.get(id)
		if b == null or not b.data.has("vi"): young.erase(id); continue
		var c: Dictionary = cells[b.data.vk]; var i: int = b.data.vi; var k: float = young[id] + dt / (0.16 if Factory.beltlike(b) else 0.45); young[id] = k; if i >= c.cap: continue
		var q := 1.0 - minf(k, 1.0); var up := 1.0 - q * q * q * 0.92; var out := 1.0 - q * q * 0.35; c.xf[i] = b.data.xf if k >= 1.0 else (b.data.xf as Transform3D) * Transform3D(Basis.from_scale(Vector3(out, up, out)), Vector3.ZERO)
		_write(c, i, false); if k >= 1.0: young.erase(id)
## Before the building leaves the factory. Call around() once it has.
func removed(b: Factory.B) -> void: _near(b); _leave(b); belt_view.forget(b.id)

func flush() -> void:
	for k in dirty:
		var c: Dictionary = cells[k]; var type: String = String(k).get_slice(",", 2); c.parts = Mats.model(type); var n: int = c.ids.size(); for q in c.nodes: q.queue_free()
		c.nodes = []; c.cap = maxi(4, n * 2 if n > 4 else n)
		for p in c.parts:
			var mi := Mats.multi(p.mesh, c.cap); add_child(mi); c.nodes.append(mi)
			if type in SMALL: mi.visibility_range_end = Settings.v.builds; mi.visibility_range_end_margin = 12.0
		for i in n: _write(c, i, i == n - 1)
	dirty.clear()

func set_active(ids: PackedInt32Array) -> void:
	var now := {}; for i in ids: now[i] = true
	for i in now: if not active.has(i): _act(i, 1.0)
	for i in active: if not now.has(i): _act(i, 0.0)
	active = now
## Stations come to life slowly while somebody uses them, and calm down after. id -> true while that changes.
var _waking := {}
func _wake(dt: float) -> void:
	for id: int in _waking.keys():
		var b: Factory.B = fac.all.get(id); if b == null: _waking.erase(id); continue
		var to := float(active.has(id)); b.data.life = move_toward(b.data.get("life", 0.0), to, dt / 1.4); _act(id, to); if b.data.life == to: _waking.erase(id)
func _act(id: int, v: float) -> void:
	var b: Factory.B = fac.all.get(id); if b == null or not b.data.has("vi"): return
	if b.kind == "station" and b.data.get("life", 0.0) != v: _waking[id] = true
	for n in cells[b.data.vk].nodes: if b.data.vi < n.multimesh.visible_instance_count: n.multimesh.set_instance_custom_data(b.data.vi, _state(id, v > 0.5))

## Tells the item view where this belt runs.
func _place(b: Factory.B) -> void:
	var c := b.center(); var d := dirv(b.rot); var k := bend(b); var a := -d; if k != 0: a = Vector3(-d.z, 0, d.x) * k
	var ya := t.height(c.x + a.x, c.y + a.z); var yb := t.height(c.x + d.x, c.y + d.z); var y := (ya + yb) * 0.5; var deck := fac.level_at(b.pos); if not is_nan(deck): y = deck; ya = y; yb = y
	belt_view.place(b.id, PackedFloat32Array([c.x, y + 0.30, c.y, a.x, ya - y, a.z, d.x, yb - y, d.z, float(b.def.speed) * 10.0, 1.0 if b.kind == "tunnel" else 0.0]))
func snapshot(bytes: PackedByteArray) -> void:
	if fac.nat.belt_count() * 2 != bytes.size(): return
	if belt_view.stale(): belt_view.order(fac.nat.belt_ids())
	belt_view.snapshot(bytes)
func update(dt: float, cam: Vector3) -> void:
	if not _look_at.is_empty() or not _fresh.is_empty(): _trims(dt)
	if not dirty.is_empty(): flush()
	if not young.is_empty(): grow(dt)
	if not _waking.is_empty(): _wake(dt)
	_lamps(dt, cam)
	if belt_view.len() > 0: belt_view.draw(dt, cam, Settings.v.belts, item_rids, ITEM_CAP)
