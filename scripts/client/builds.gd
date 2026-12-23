class_name BuildView
extends Node3D
## Draws every building with MultiMeshes grouped into 64 m cells, so thousands of belts cost a few draw calls each
## and off-screen parts of the factory are culled. All machine motion happens in the shader.

const CELL := 32
const SMALL := ["belt1", "belt2", "belt3", "splitter", "sorter", "tunnel", "wall", "port"]
var fac: Factory; var t: Terrain
var cells := {}            ## "x,y,type" -> {ids: [], nodes: [], cap}
var dirty := {}; var active := {}; var belt_view := NativeBeltView.new(); var item_nodes: Array = []; var item_rids: Array[RID] = []; var _ver := -1
const ITEM_CAP := 6000
const SHAPES := {raw_spice = 1, ore_fe = 1, ore_cu = 1, sand = 1, residue = 1, feed = 1, plate = 2, steel = 2, wire = 2, refined = 2, glass = 2, canned = 3, fuel = 3, water = 3, bile = 3, essence = 3, elixir = 3}

func setup(f: Factory, terrain: Terrain) -> void:
	fac = f; t = terrain; var sh := PackedInt32Array([0]); var co := PackedColorArray([Color.WHITE])
	for k in Data.ITEMS: sh.append(SHAPES.get(k, 0)); co.append((Data.ITEMS[k].color as Color).srgb_to_linear())
	belt_view.setup(sh, co, 4)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.68; m.metallic = 0.15; m.albedo_texture = null; m.normal_enabled = false
	for n in ["item", "pile", "ingot", "can"]:
		var mesh: Mesh = Mats.model(n)[0].mesh.duplicate(); for i in mesh.get_surface_count(): mesh.surface_set_material(i, m)
		var mi := Mats.multi(mesh, ITEM_CAP, false, true); mi.custom_aabb = AABB(Vector3(-1100, -50, -1100), Vector3(2200, 300, 2200)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); item_nodes.append(mi); item_rids.append(mi.multimesh.get_rid())
	for b in fac.all.values(): touch(b)
	Settings.changed.connect(_opts); flush()
func _opts() -> void:
	for k in cells: for n in cells[k].nodes: n.visibility_range_end = Settings.v.builds if String(k).get_slice(",", 2) in SMALL else 0.0

func base_y(type: String, pos: Vector2i) -> float:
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
func transform_of(b: Factory.B) -> Transform3D:
	var c := b.center(); var d := dirv(b.rot)
	if b.size == 1 and b.kind != "wall" and b.kind != "turret" and b.kind != "repair" and b.kind != "thumper":
		var hf := t.height(c.x + d.x, c.y + d.z); var hb := t.height(c.x - d.x, c.y - d.z); if bend(b) != 0: var m := (hf + hb) * 0.5; hf = m; hb = m
		return Transform3D(Basis(Vector3(-d.z, 0, d.x), Vector3.UP, Vector3(-d.x, (hb - hf) * 0.5, -d.z)), Vector3(c.x, (hf + hb) * 0.5, c.y))
	return Transform3D(Basis(Vector3.UP, yaw(b.rot)), Vector3(c.x, base_y(b.type, b.pos), c.y))

func _key(b: Factory.B) -> String: return "%d,%d,%s" % [floori(b.pos.x / float(CELL)), floori(b.pos.y / float(CELL)), shape(b)]
func touch(b: Factory.B) -> void:
	var k := _key(b); if b.data.get("vk", "") != k:
		if b.data.has("vk") and cells.has(b.data.vk): cells[b.data.vk].ids.erase(b.id); dirty[b.data.vk] = true
		b.data.vk = k
		if not cells.has(k): cells[k] = {ids = [], nodes = [], cap = 0, xf = []}
		cells[k].ids.append(b.id)
	dirty[k] = true
func around(pos: Vector2i) -> void:
	for d in Factory.DIRS: var o := fac.at(pos + d); if o and o.kind == "belt": touch(o)
func added(b: Factory.B) -> void: touch(b); if Factory.beltlike(b): around(b.pos)
func removed(b: Factory.B) -> void:
	if b.data.has("vk"): cells[b.data.vk].ids.erase(b.id); dirty[b.data.vk] = true
	if Factory.beltlike(b): around(b.pos)

func flush() -> void:
	for k in dirty:
		var c: Dictionary = cells[k]; var type: String = String(k).get_slice(",", 2); var parts := Mats.model(type); var n: int = c.ids.size()
		if n > c.cap or c.nodes.is_empty():
			for q in c.nodes: q.queue_free()
			c.nodes = []; c.cap = maxi(4, n * 2 if n > 4 else n)
			for p in parts:
				var mi := Mats.multi(p.mesh, c.cap); add_child(mi); c.nodes.append(mi)
				if type in SMALL: mi.visibility_range_end = Settings.v.builds; mi.visibility_range_end_margin = 12.0
		for pi in parts.size(): c.nodes[pi].multimesh.visible_instance_count = n
		c.xf = []
		for i in n:
			var b: Factory.B = fac.all.get(c.ids[i]); if b == null: continue
			var x := transform_of(b); c.xf.append(x); b.data.xf = x; b.data.vi = i
			for pi in parts.size(): c.nodes[pi].multimesh.set_instance_transform(i, x * parts[pi].xf); c.nodes[pi].multimesh.set_instance_custom_data(i, Color(1.0 if active.has(b.id) else 0.0, 0, 0, 0))
	dirty.clear()

func set_active(ids: PackedInt32Array) -> void:
	var now := {}; for i in ids: now[i] = true
	for i in now: if not active.has(i): _act(i, 1.0)
	for i in active: if not now.has(i): _act(i, 0.0)
	active = now
func _act(id: int, v: float) -> void:
	var b: Factory.B = fac.all.get(id); if b == null or not b.data.has("vi"): return
	for n in cells[b.data.vk].nodes: if b.data.vi < n.multimesh.visible_instance_count: n.multimesh.set_instance_custom_data(b.data.vi, Color(v, 0, 0, 0))

func _layout() -> void:
	var ids := fac.nat.belt_ids(); var f := PackedFloat32Array(); f.resize(ids.size() * 11); var o := 0
	for id in ids:
		var b: Factory.B = fac.all[id]; var c := b.center(); var d := dirv(b.rot); var k := bend(b); var y := t.height(c.x, c.y); var a := -d
		if k != 0: a = Vector3(-d.z, 0, d.x) * k
		var ya := t.height(c.x + a.x, c.y + a.z); var yb := t.height(c.x + d.x, c.y + d.z); y = (ya + yb) * 0.5
		for v in [c.x, y + 0.30, c.y, a.x, ya - y, a.z, d.x, yb - y, d.z, float(b.def.speed) * 10.0, 1.0 if b.kind == "tunnel" else 0.0]: f[o] = v; o += 1
	belt_view.layout(f)

func snapshot(bytes: PackedByteArray) -> void:
	if fac.nat.belt_count() * 2 != bytes.size(): return
	if _ver != fac.nat.version: _ver = fac.nat.version; _layout()
	belt_view.snapshot(bytes)
func update(dt: float, cam: Vector3) -> void:
	if not dirty.is_empty(): flush()
	if belt_view.len() > 0: belt_view.draw(dt, cam, Settings.v.belts, item_rids, ITEM_CAP)
