class_name BuildView
extends Node3D
## Draws every building with MultiMeshes grouped into 64 m cells, so thousands of belts cost a few draw calls each
## and off-screen parts of the factory are culled. All machine motion happens in the shader.

signal changed(b: Factory.B, there: bool)   ## it came, turned or got another neighbour. there: false when it goes, it is still in the factory then
const CELL := 32
const TRACKS := ["", "track_end", "track", "track_curve", "track_switch", "track_cross"]   ## by the kind of `NativeRails.shape`
const SMALL := ["belt1", "belt2", "belt3", "splitter", "sorter", "tunnel", "hoist", "wall", "port", "track", "track_end", "track_curve", "track_switch", "track_cross"]
var fac: Factory; var t: Terrain
var cells := {}            ## "x,y,type" or "x,y,type,tier" -> {ids, xf, nodes, parts, cap, ver}: ver counts changes, for the ray tracer
var changes := 0; var moved := PackedInt32Array(); var dirty := {}; var active := {}; var belt_view := NativeBeltView.new(); var item_nodes: Array = []; var item_rids: Array[RID] = []
const ITEM_CAP := 6000
const MODELS := ["item", "pile", "ingot", "can", "draught"]   ## what a good looks like on a stream. SHAPES says which of them it is
const SHAPES := {raw_spice = 1, ore_fe = 1, ore_cu = 1, sapphire = 1, onyx = 1, sand = 1, residue = 1, feed = 1, plate = 2, steel = 2, wire = 2, refined = 2, glass = 2, canned = 3, fuel = 3, water = 3, bile = 3, essence = 3, elixir = 3,
	blade_shard = 2, shroud = 2, quill = 2, ember = 1, seal = 3, fang = 1, brass = 2, goldwork = 2, wheat = 1, grape = 1, honey = 3, milk = 3, bread = 2, wine = 3, cake = 2, fish = 4, deepfish = 4, greatfish = 4}

func setup(f: Factory, terrain: Terrain) -> void:
	fac = f; t = terrain; var sh := PackedInt32Array([0]); var co := PackedColorArray([Color.WHITE])
	for k in Data.ITEMS: sh.append(SHAPES.get(k, 0)); co.append((Data.ITEMS[k].color as Color).lightened(0.22).srgb_to_linear())
	belt_view.setup(sh, co, MODELS.size())
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.7; m.metallic = 0.0; m.albedo_texture = null; m.normal_enabled = false; var trim: StandardMaterial3D = m.duplicate(); trim.albedo_color = Color(0.62, 0.52, 0.60)
	var lily := StandardMaterial3D.new(); lily.albedo_color = Color("6fcf8e"); lily.roughness = 0.6; lily.cull_mode = BaseMaterial3D.CULL_DISABLED; var foam: StandardMaterial3D = lily.duplicate(); foam.albedo_color = Color("f4fdff")   # the leaf it floats on, and the small wave before it
	for n: String in MODELS:
		var from: Mesh = Mats.model(n)[0].mesh; var mesh := ArrayMesh.new()
		for i in from.get_surface_count():   # a model keeps shade, wear and dirt in its colours, here only the shade counts
			var q := from.surface_get_arrays(i); var shade: PackedColorArray = q[Mesh.ARRAY_COLOR] if q[Mesh.ARRAY_COLOR] else PackedColorArray(); for k in shade.size(): var l := lerpf(0.72, 1.0, shade[k].r); shade[k] = Color(l, l, l)
			@warning_ignore("incompatible_ternary")
			q[Mesh.ARRAY_COLOR] = shade if shade.size() else null; mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q); mesh.surface_set_material(i, {white = m, stem = lily, marble = foam}.get(Mats.kind(from.surface_get_material(i)), trim))
		var mi := Mats.multi(mesh, 256, false, true); mi.custom_aabb = AABB(Vector3(-1100, -50, -1100), Vector3(2200, 300, 2200)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); item_nodes.append(mi); item_rids.append(mi.multimesh.get_rid())
	for b in fac.all.values(): touch(b); _near(b); _arm(b)
	Settings.changed.connect(_opts); _trims(0.0, true); flush()
func _opts() -> void:
	for k in cells: for n in cells[k].nodes: n.visibility_range_end = Settings.v.builds if String(k).get_slice(",", 2) in SMALL else 0.0

func base_y(type: String, pos: Vector2i) -> float: return fac.base_y(type, pos)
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
	if b.kind in Factory.RAILS: return TRACKS[maxi(1, fac.rails.shape(b.pos.x, b.pos.y).x)]
	var k := bend(b); return b.type if k == 0 else ("corner_r" if k > 0 else "corner_l")
## Where a piece of a room goes, standing or still wished for.
func piece_at(type: String, pos: Vector2i, rot: int, level := NAN) -> Transform3D:
	var l: int = Data.BUILDINGS[type].layer; var c := Vector2(pos) * 2.0 + (Vector2.ONE if l < 2 else (Vector2(0, 1) if rot & 1 == 0 else Vector2(1, 0))); var y := level if not is_nan(level) else fac.level_for(type, pos, rot)
	return Transform3D(Basis(Vector3.UP, yaw(rot & 1 if l == 2 else 0)), Vector3(c.x, y + (Data.ROOM_H if l == 1 else 0.0), c.y))
func transform_of(b: Factory.B) -> Transform3D:
	if b.kind == "shell": return piece_at(b.type, b.pos, b.rot, b.level)
	if b.kind in Factory.RAILS: var q := fac.rails.shape(b.pos.x, b.pos.y); var lie := track_at(b.pos, q.x, q.y); b.data.lift = lie[1]; return lie[0]
	var c := b.center(); var d := dirv(b.rot); var deck := fac.level_at(b.pos); if not is_nan(deck) and b.size == 1: return Transform3D(Basis(Vector3.UP, yaw(b.rot)), Vector3(c.x, deck, c.y))
	if b.size == 1 and b.kind != "wall" and b.kind != "turret" and b.kind != "repair" and b.kind != "thumper" and b.kind != "cord":
		var hf := t.bed_height(c.x + d.x, c.y + d.z); var hb := t.bed_height(c.x - d.x, c.y - d.z); if bend(b) != 0: var m := (hf + hb) * 0.5; hf = m; hb = m
		return Transform3D(Basis(Vector3(-d.z, 0, d.x), Vector3.UP, Vector3(-d.x, (hb - hf) * 0.5, -d.z)), Vector3(c.x, (hf + hb) * 0.5, c.y))
	return Transform3D(Basis(Vector3.UP, yaw(b.rot)), Vector3(c.x, base_y(b.type, b.pos), c.y))

## How a piece of track lies: where, and how much higher each of its edges is than its middle, front, right, back and left, so that the
## rails of all tiles meet on a slope. A straight one leans as a whole, the others bend, see 27 and 28 of clockwork().
func track_at(pos: Vector2i, kind: int, rot: int) -> Array:
	var c := (Vector2(pos) + Vector2(0.5, 0.5)) * 2.0; var d := dirv(rot); var h := func(k: int) -> float: var q: Vector2i = Factory.DIRS[(rot + k) % 4]; return t.bed_height(c.x + q.x, c.y + q.y)
	var f: float = h.call(0); var b: float = h.call(2)
	if kind < 3: return [Transform3D(Basis(Vector3(-d.z, 0, d.x), Vector3.UP, Vector3(-d.x, (b - f) * 0.5, -d.z)), Vector3(c.x, (f + b) * 0.5, c.y)), Color(0, 0, 0, 0)]
	var r: float = h.call(1); var l: float = h.call(3); var y := (f + r) * 0.5 if kind == 3 else (f + r + b + l) * 0.25
	return [Transform3D(Basis(Vector3.UP, yaw(rot)), Vector3(c.x, y, c.y)), Color(f - y, r - y, b - y, l - y)]

## moved: what came (1) and went (0) since the garden last looked, flat [x, z, side, 1 or 0] in tiles.
## Every change touches one instance. A cell is rewritten only when it runs out of room.
func _key(b: Factory.B) -> String: return "%d,%d,%s" % [floori(b.pos.x / float(CELL)), floori(b.pos.y / float(CELL)), shape(b)] + (",%d" % b.tier if b.tier > 1 else "")
## What a building of this tier is drawn with: its own parts, and over them those of its trim (tools/blender/trims.py), which move with the
## part of the same name. Streams have models of their own and no trim. A ghost of a higher tier can use it too.
static func parts_of(type: String, tier := 1) -> Array:
	var trim := "trim_%s_%d" % [type, tier]; return Mats.model(type) + Mats.model(trim) if tier > 1 and ResourceLoader.exists("res://assets/models/%s.glb" % trim) else Mats.model(type)
func touch(b: Factory.B) -> void:
	var k := _key(b)
	if b.data.get("vk", "") != k:
		_leave(b); b.data.vk = k; if b.type == "beacon": posts_new = true
		if not cells.has(k): cells[k] = {ids = [], nodes = [], cap = 0, xf = [], ver = 0}
		moved.append_array([b.pos.x, b.pos.y, b.size, 1]); b.data.vi = cells[k].ids.size(); cells[k].ids.append(b.id); cells[k].xf.append(null)
	var c: Dictionary = cells[k]; b.data.xf = transform_of(b); c.xf[b.data.vi] = b.data.xf; c.ver += 1; changes += 1
	if c.ids.size() > c.cap: dirty[k] = true
	else: _write(c, b.data.vi, true)
	if Factory.beltlike(b): _place(b)
	changed.emit(b, true)
func _leave(b: Factory.B) -> void:
	if not b.data.has("vk"): return
	var k: String = b.data.vk; var c: Dictionary = cells[k]; var i: int = b.data.vi; var end: int = c.ids.size() - 1; b.data.erase("vk"); b.data.erase("vi"); moved.append_array([b.pos.x, b.pos.y, b.size, 0]); c.ver += 1; changes += 1
	if i != end: c.ids[i] = c.ids[end]; c.xf[i] = c.xf[end]; var o := _who(c.ids[i]); if o: o.data.vi = i   # the last one takes its place
	c.ids.pop_back(); c.xf.pop_back(); if i != end and end <= c.cap: _write(c, i, false)
	for n in c.nodes: n.multimesh.visible_instance_count = mini(end, c.cap)
	# a cell that was filled and is made smaller before it was ever drawn (tiers told right after a world is opened) comes out with what is left of it
	# at nothing: it is made anew instead
	if c.get("born", -1) == Engine.get_frames_drawn(): dirty[k] = true
## The clockwork. A building's four numbers (see clockwork() in surf.gdshaderinc) change only when it starts, stops or is hit. The
## shader works out from them where every wheel stands, so nothing here runs per frame or per machine.
const LAG := 1.7; const WIND_BACK := 1020.0; const WORKS := ["derrick", "miner", "crafter", "seller", "burner", "thumper"]
var turn := {}   ## machines to start or stop, a few a frame
var gear := {}; var clock := 0.0; var wind := 0.0; var shares := PackedFloat32Array(); var _tilt := 0.42; var _az := 0.0   ## id -> Color(turned, speeds, what, since), wound back every 17 minutes to stay exact
static func pack(now: float, then: float) -> float: return roundf(clampf(now, 0.0, 1.0) * 250.0) * 256.0 + roundf(clampf(then, 0.0, 1.0) * 250.0)
## How fast it turns right now, and how far it has turned.
func _pace(g: Color, lag: float) -> Vector2:
	var a := floorf(g.g / 256.0) / 250.0; var b := fmod(g.g, 256.0) / 250.0; var age := maxf(clock - g.a, 0.0); var e := exp(-age / lag); return Vector2(lerpf(b, a, e), g.r + b * age + (a - b) * lag * (1.0 - e))
func _who(id: int) -> Factory.B: var b: Factory.B = fac.all.get(id); return b if b or not sinking.has(id) else sinking[id][0]
func _state(id: int) -> Color:
	var b := _who(id); if b == null: return Color(0, 0, 1, -99)
	if b.kind in Factory.RAILS: return b.data.get("lift", Color(0, 0, 0, 0))
	if b.kind == "station": return Color(b.data.get("life", 0.0), 0, 1.0 + 8.0 * roundf(clampf(1.0 - b.hp / maxf(b.maxhp, 1.0) / 0.75, 0.0, 1.0) * 15.0), -99)
	if Factory.beltlike(b): return Color(0, 0, 4096.0 + float(b.def.speed) * 20.0, 0)   # the water never stops, not even where goods wait
	var harm := 8.0 * roundf(clampf(1.0 - b.hp / maxf(b.maxhp, 1.0) / 0.75, 0.0, 1.0) * 15.0); if not b.kind in WORKS: return Color(b.data.get("full", 0.0), 0, 1.0 + harm, -99)   # full: how much lies in a stop
	var g: Color = gear.get(id, Color(fposmod(id * 23.7, 60.0), 0, 0, 0)); g.b = (3.0 if _fed(b) < 0.35 and b.def.power < 0.0 else 2.0) + harm; return g
func _fed(b: Factory.B) -> float: return 0.0 if fac.rested.has(b.id) else 1.0 if shares.is_empty() else maxf(0.12, shares[Factory.group(b)])
func _spin(id: int, on: bool) -> void:
	var b: Factory.B = fac.all.get(id); if b == null or not b.kind in WORKS: _act(id); if b and b.kind == "station": _waking[id] = true
	if b == null or not b.kind in WORKS: return
	var p := _pace(_state(id), LAG); var v := 0.0; if on: v = (1.0 if b.def.power >= 0.0 else lerpf(0.12, 1.0, _fed(b))) * (0.92 + 0.08 * fposmod(id * 0.618, 1.0))
	gear[id] = Color(fposmod(p.y, 60.0), pack(p.x, v), 0, clock); _act(id)
func _tick(dt: float) -> void:
	var w := get_parent() as World; var storm := 0.0
	if w:
		storm = w.sky.storm; var s: PackedFloat32Array = w.st.get("shares", PackedFloat32Array()); if shares.size() != s.size() or range(s.size()).any(func(part): return absf(s[part] - shares[part]) > 0.04): shares = s.duplicate(); for id in active: turn[id] = true
		var d := w.sky.sun_dir(); var up := smoothstep(0.02, 0.25, d.y); var k := 1.0 - exp(-dt * 0.4); _tilt = lerpf(_tilt, 0.4189 * up * clampf(1.6 - d.y, 0.0, 1.0), k); if up > 0.0: _az = lerp_angle(_az, atan2(d.x, d.z), k)
	if not turn.is_empty(): var n := 12; for id: int in turn.keys(): turn.erase(id); _spin(id, active.has(id)); n -= 1; if n == 0: break
	clock += dt; wind = fposmod(wind + dt * (1.1 + storm * 2.5), TAU * 20.0)
	if clock >= WIND_BACK: _wind_back()
	RenderingServer.global_shader_parameter_set("gears", Vector4(clock, wind, _az, _tilt))
func _wind_back() -> void:
	var all := {}
	for id: int in gear.keys():
		var b: Factory.B = fac.all.get(id); if b == null: gear.erase(id); continue
		var g: Color = gear[id]; var p := _pace(g, LAG); all[id] = Color(fposmod(p.y, 60.0), pack(p.x, fmod(g.g, 256.0) / 250.0), g.b, 0.0)
	clock -= WIND_BACK
	for id in all: gear[id] = all[id]
	for id in all: _act(id)
	for id in guns: var q: Dictionary = guns[id]; q.shot -= WIND_BACK; q.since -= WIND_BACK; _aim(id)
	for id in thrown: thrown[id] -= WIND_BACK; _aim(id)
	for id in doors: doors[id].a -= WIND_BACK; _aim(id)
## Somebody else draws this one, where it is not on the ground: here it is as small as nothing from now on.
func hide_away(b: Factory.B) -> void:
	if not b.data.has("xf") or young.has(b.id) or (b.data.xf as Transform3D).basis.x.length_squared() < 1e-6: return
	var x: Transform3D = b.data.xf; b.data.xf = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1e-4), x.origin)
	for c: Dictionary in cells.values(): var i: int = c.ids.find(b.id); if i >= 0: c.xf[i] = b.data.xf; _write(c, i, false)
func _write(c: Dictionary, i: int, count: bool) -> void:
	var on := _state(c.ids[i])
	for p in c.nodes.size(): var m: MultiMesh = c.nodes[p].multimesh; m.set_instance_transform(i, c.xf[i] * c.parts[p].xf if p != c.get("sky", -1) else _heaven(c, i, p)); m.set_instance_custom_data(i, on if not p in c.get("own", []) else _own(c.ids[i])); if count: m.visible_instance_count = mini(c.ids.size(), c.cap)

## Guns look about, turn to what comes near before it is in reach, and kick when they fire. Numbers of their own for the part that turns.
var guns := {}; var thrown := {}; var _prey: Array = []; var _scan := 0.0   ## guns: id -> yaw, from, to, since, shot, wait. thrown: catapult -> when
func _own(id: int) -> Color:
	if doors.has(id): return doors[id]
	var g: Dictionary = guns.get(id, {}); return Color(g.from, g.to, g.shot, g.since) if g else Color(0, 0, 0, thrown.get(id, -99.0))
func _aim(id: int) -> void:
	var b: Factory.B = fac.all.get(id); if b == null or not b.data.has("vk"): return
	var c: Dictionary = cells[b.data.vk]; if b.data.vi >= c.cap: return
	for i: int in c.get("own", []): if i < c.nodes.size(): c.nodes[i].multimesh.set_instance_custom_data(b.data.vi, _own(id))
static func _turned(g: Dictionary, time: float) -> float: var x := clampf((time - g.since) / 1.3, 0.0, 1.0); return lerpf(g.from, g.to, x * x * x * (x * (x * 6.0 - 15.0) + 10.0))
func _guns(dt: float, cam: Vector3) -> void:
	if guns.is_empty(): return
	_scan -= dt; if _scan <= 0.0:
		_scan = 0.2; _prey = []; var w := get_parent() as World; if w: for e in w.ents.view.values(): if e.kind == "enemy" and e.sub != "works" or e.kind == "worm" and e.state in ["circle", "emerge"]: _prey.append([e, e.pos, e.kind])
		for id: int in guns.keys():
			var b: Factory.B = fac.all.get(id); if b == null: guns.erase(id); continue
			var g: Dictionary = guns[id]; g.prey = null; if _prey.is_empty() or _fed(b) < 0.15: continue
			if b.data.has("xf") and (b.data.xf as Transform3D).origin.distance_squared_to(cam) > 40000.0: continue   # nobody sees it turn
			var o := b.center(); var near: float = pow(b.def.range * w.mod("sight") * 1.25, 2.0); var kind := "worm" if g.big else "enemy"; for q in _prey: if q[2] == kind: var d: float = o.distance_squared_to(q[1]); if d < near: near = d; g.prey = q[0]
	for id: int in guns:
		var g: Dictionary = guns[id]; var big: bool = g.big
		if g.prey != null:
			var b: Factory.B = fac.all.get(id); if b == null: continue
			if not g.hot: g.yaw = _turned(g, clock); g.hot = true
			var d: Vector2 = g.prey.pos - b.center(); var most := (1.3 if big else 4.5) * dt; g.yaw += clampf(angle_difference(g.yaw, atan2(-d.x, -d.y) - yaw(b.rot)) * (1.0 - exp(-dt * (4.0 if big else 12.0))), -most, most); g.from = g.yaw; g.to = g.yaw; g.since = clock - 9.0; g.wait = 2.0; _aim(id)
		else:
			g.wait -= dt; if g.wait > 0.0: continue
			var b: Factory.B = fac.all.get(id); if b and _fed(b) < 0.15: g.wait = 1.0; continue
			g.from = g.yaw if g.hot else _turned(g, clock); g.hot = false; g.from = wrapf(g.from, -PI, PI); g.to = clampf(g.from + randf_range(-1.1, 1.1), -1.7, 1.7); g.since = clock; g.wait = randf_range(3.0, 8.0) * (1.6 if big else 1.0); _aim(id)
## A gun fired. p: where its shot was said to start, at: what it hit. -> where the shot leaves the barrel.
func fired(p: Vector3, at: Vector3) -> Vector3:
	for id: int in guns:
		var b: Factory.B = fac.all.get(id); if b == null or absf(b.center().x - p.x) > 1.5 or absf(b.center().y - p.z) > 1.5 or not b.data.has("xf"): continue
		var g: Dictionary = guns[id]; var o: Transform3D = b.data.xf; var d := at - o.origin; g.yaw = atan2(-d.x, -d.z) - yaw(b.rot); g.hot = true; g.from = g.yaw; g.to = g.yaw; g.since = clock - 9.0; g.shot = clock; g.wait = 2.0; g.side = -g.side; _aim(id)
		return o * (Basis(Vector3.UP, g.yaw) * (Vector3(0, 0.45, -3.6) if g.big else Vector3(0.19 * g.side, 0.12, -1.9)) + Vector3(0, 1.6, 0))
	return p
## Shutters go up for whoever comes near, and down behind them. The rules know nothing of it: a doorway is always open.
var doors := {}; var _knock := 0.0   ## id -> Color(from, to, 0, since)
func _doors(dt: float, cam: Vector3) -> void:
	_knock -= dt; if _knock > 0.0 or doors.is_empty(): return
	_knock = 0.1; var w := get_parent() as World; if w == null: return
	var who: Array[Vector3] = [w.player.pos]; for p in w.ents.people.values(): who.append(p.pos)
	for e in w.ents.view.values(): if e.kind == "enemy" and e.sub != "works": who.append(Vector3(e.pos.x, w.player.pos.y, e.pos.y))
	for id: int in doors:
		var b: Factory.B = fac.all.get(id); if b == null or not b.data.has("xf"): continue
		var at: Vector3 = b.data.xf.origin; if at.distance_squared_to(cam) > 10000.0: continue
		var c: Color = doors[id]; var near := 5.0 if c.g > 0.5 else 4.2; var open := who.any(func(p): return absf(p.x - at.x) + absf(p.z - at.z) < near and absf(p.y - at.y) < 5.0); if open == (c.g > 0.5) or clock - c.a < 0.45: continue
		doors[id] = Color(c.g, 1.0 if open else 0.0, 0, clock); _aim(id)
## The arm of the catapult under somebody goes up.
func throw(p: Vector2) -> void:
	for b: Factory.B in fac.machines: if b.kind == "catapult" and b.center().distance_to(p) < 3.5: thrown[b.id] = clock; _aim(b.id)

func _arm(b: Factory.B) -> void:
	if b.type == "beacon": posts[b.id] = b; posts_new = true
	if b.type == "door": doors[b.id] = Color(0, 0, 0, -99.0); _aim(b.id)
	if b.kind in ["turret", "harpoon"]: guns[b.id] = {yaw = 0.0, from = 0.0, to = 0.0, since = -99.0, shot = -99.0, wait = randf_range(0.5, 6.0), prey = null, hot = false, big = b.kind == "harpoon", side = 1.0}; _aim(b.id)
## Belts and tracks next to a changed building may bend differently now. Call after the change.
func around(pos: Vector2i, size := 1) -> void:
	for i in size: for q in [Vector2i(i, -1), Vector2i(i, size), Vector2i(-1, i), Vector2i(size, i)]: var o := fac.at(pos + q); if o and (o.kind == "belt" or o.kind in Factory.RAILS): touch(o)
var posts := {}   ## id -> lamp of the golden track. The feature `chariots` lights them
var posts_new := true   ## one came, went, or stands on another kind of tile now
const POST := [Vector3.ZERO, Vector3(1.08, 0, 0), Vector3(1.08, 0, 0), Vector3(-0.85, 0, 0.85), Vector3(0, 0, -1.05), Vector3(1.06, 0, 1.06)]
## Where the post of a lamp stands, on each kind of tile: beside the rails, on the outside of a bend and on the side of a switch without track.
func post_at(pos: Vector2i) -> Transform3D:
	var q := fac.rails.shape(pos.x, pos.y); var at: Vector3 = Basis(Vector3.UP, yaw(q.y)) * POST[q.x] + Vector3(pos.x * 2.0 + 1.0, 0, pos.y * 2.0 + 1.0); at.y = t.bed_height(at.x, at.z); return Transform3D(Basis(Vector3.UP, yaw(q.y)), at)
func added(b: Factory.B, now := false) -> void:
	if sinking.has(b.id): _leave(sinking[b.id][0]); sinking.erase(b.id)
	touch(b); around(b.pos, b.size); _near(b); _arm(b); if not now: young[b.id] = 0.0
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
	if lamps.is_empty(): for i in 14: var l := OmniLight3D.new(); l.visible = false; l.light_color = Color(1.0, 0.80, 0.56); l.omni_attenuation = 1.3; l.light_specular = 0.6; add_child(l); lamps.append({l = l, id = -1, k = 0.0})
	_look -= dt; if _look <= 0.0: _look = 0.5; _share_lamps(cam)
	for i in lamps.size():
		var q: Dictionary = lamps[i]; var b: Factory.B = fac.all.get(q.id); q.k = move_toward(q.k, 1.0 if b and q.get("stay", false) else 0.0, dt * 1.6); var on: float = q.k * dark; q.l.visible = on > 0.01; if b == null or not q.l.visible: continue
		var x: Transform3D = b.data.get("xf", Transform3D.IDENTITY); var big := b.kind == "hub"; var st := b.kind == "station"; q.l.position = x.origin + x.basis.z.normalized() * ((-b.size if st else b.size) + (-1.2 if st else 1.2)) + Vector3.UP * (5.5 if big or st and b.size > 4 else 2.6); q.l.omni_range = 26.0 if big else 9.0 + b.size; q.l.light_energy = on * (7.0 if big else 5.0 if st and b.size > 4 else 2.6) * (1.0 if active.has(q.id) or big else 0.55)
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
## Smoke of what works and of what is badly hit, near the player. A few plumes, made while loading and lent out: [emitter, building, seconds until free].
const FLUES := {smelter = [Vector3(0, 5.75, 1.60), 0.7, "smoke"], refinery = [Vector3(0, 5.5, 0), 0.4, "soft"], bakehouse = [Vector3(1.72, 2.2, 0.85), 0.3, "soft"], generator = [Vector3(0, 4.3, 0), 0.5, "thin"], reactor = [Vector3(0, 8.2, 0), 1.0, "thin"]}
const PLUME := 5.0; var plumes: Array = []; var _puff := 0.0
func _plumes(dt: float, cam: Vector3) -> void:
	var w := get_parent() as World; if w == null or Settings.v.particles < 0.05: return
	if plumes.is_empty(): for i in 8: var p := w.fx.proc(PLUME, 0.85, Vector2(1.2, 2.2), Vector3(0.05, 1, 0.02), 7.0, Vector3(0.16, 0.05, 0.16), Vector3(0.55, 0.05, 0.25), 2.8, 0.62); var e := w.fx.emitter("smoke", 26, p, PLUME); e.emitting = false; e.visible = false; e.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(26, 24, 22)); add_child(e); plumes.append([e, -1, 0.0])
	_puff -= dt; if _puff > 0.0: return
	_puff = 0.5; var near := []; var from := {}
	for b: Factory.B in fac.machines:
		if not b.data.has("xf"): continue
		var hit := b.hp < b.maxhp * 0.45; if not hit and not (b.type in FLUES and active.has(b.id)): continue
		var d: float = (b.data.xf as Transform3D).origin.distance_squared_to(cam) * (0.3 if hit else 1.0); if d < 26000.0: near.append([d, b.id]); from[b.id] = [Vector3(0.2, b.size * 0.8, 0.1), 1.2, "smoke"] if hit else FLUES[b.type]
	near.sort_custom(func(x, y): return x[0] < y[0]); var want := {}; for q in near.slice(0, plumes.size()): want[q[1]] = true
	for q in plumes:
		if want.has(q[1]): want.erase(q[1]); q[0].emitting = true; q[2] = PLUME
		else: q[0].emitting = false; q[2] -= 0.5; q[0].visible = q[2] > 0.0
	for q in plumes: if q[2] <= 0.0 and not want.is_empty(): var id: int = want.keys()[0]; want.erase(id); var f: Array = from[id]; q[1] = id; q[2] = PLUME; q[0].material_override = w.fx._dust[f[2]]; q[0].position = (fac.all[id].data.xf as Transform3D) * f[0]; q[0].amount_ratio = minf(f[1], 1.0); q[0].visible = true; q[0].emitting = true
## A ghost glides from tile to tile and turns, it does not leap. Far off it is there at once.
static func glide(g: Node3D, to: Transform3D, dt: float) -> void: g.transform = to if g.position.distance_squared_to(to.origin) > 36.0 or not g.visible else g.transform.orthonormalized().interpolate_with(to, 1.0 - exp(-dt * 22.0))

## New buildings are driven up out of the ground, slow over and settle. Belts are laid down, roofs are lowered on.
var young := {}; var sinking := {}   ## sinking: id -> [building, seconds], already gone for the rules
func _tall(c: Dictionary) -> float:
	if not c.has("tall"): c.tall = 0.0; for p in c.parts: c.tall = maxf(c.tall, p.xf.origin.y + p.mesh.get_aabb().end.y)
	return c.tall
## Some reach unto heaven: these take their time, a second for every 45 m.
func _long(c: Dictionary) -> float: return maxf(_tall(c) - 20.0, 0.0) / 45.0 if c.has("parts") else 0.0
## The cloud over the Tower of Babel does not come out of the ground with it. It gathers up there, and drifts apart when the tower goes.
func _heaven(c: Dictionary, i: int, p: int) -> Transform3D:
	var id: int = c.ids[i]; var up: Transform3D = c.xf[i]; var k := 1.0
	if young.has(id) and young[id] < 1.0: up = _who(id).data.xf; k = smoothstep(0.35, 1.0, young[id])
	elif sinking.has(id): up = _who(id).data.xf; k = 1.0 - smoothstep(0.0, 0.8, sinking[id][1])
	var x: Transform3D = up * c.parts[p].xf; return x.scaled_local(Vector3.ONE * maxf(k, 0.001))
func grow(dt: float) -> void:
	for id: int in young.keys():
		var b: Factory.B = fac.all.get(id)
		if b == null or not b.data.has("vi"): young.erase(id); continue
		var c: Dictionary = cells[b.data.vk]; var i: int = b.data.vi; var small := Factory.low(b); var k: float = young[id] + dt / (0.20 if small else 0.55 + 0.08 * b.size + _long(c)); young[id] = k; if i >= c.cap: continue
		c.xf[i] = b.data.xf if k >= 1.0 else _rising(b, k, _tall(c)); _write(c, i, false); if k < 1.0: continue
		young.erase(id); var w := get_parent() as World; if w and b.size > 1 and w.cam_pos().distance_to(b.data.xf.origin) < 90.0: w.fx.burst("land", b.data.xf.origin)
	for id: int in sinking.keys():
		var q: Array = sinking[id]; var b: Factory.B = q[0]; var c: Dictionary = cells.get(b.data.get("vk", ""), {}); q[1] += dt / (0.16 if Factory.low(b) else 0.40 + 0.05 * b.size + (_long(c) if c else 0.0)); if q[1] >= 1.0 or not c: _leave(b); sinking.erase(id); gear.erase(id); continue
		if b.data.vi >= c.cap: continue
		var k: float = q[1] * q[1]; var lean := Basis(Vector3(sin(id * 2.4), 0, cos(id * 2.4)), 0.10 * k * (0.0 if b.kind == "shell" else 1.0)); var x: Transform3D = b.data.xf; c.xf[b.data.vi] = Transform3D(lean * x.basis, x.origin + Vector3.DOWN * (_tall(c) + 0.3) * k); _write(c, b.data.vi, false)
static func _rising(b: Factory.B, k: float, tall: float) -> Transform3D:
	var x: Transform3D = b.data.xf
	if Factory.low(b): var q := 1.0 - k * k; return x * Transform3D(Basis.from_scale(Vector3.ONE * (1.0 - q * 0.12)), Vector3.UP * 0.40 * q)
	if b.kind == "shell" and b.def.layer == 1: var q := 1.0 - k; return x.translated(Vector3.UP * 1.1 * q * q * (1.0 + 2.0 * k))
	var up := 1.0 - pow(1.0 - minf(k / 0.72, 1.0), 2.6); var after := maxf(k - 0.62, 0.0); var over := 0.05 * sin(after * 16.5) * exp(-after * 7.0) * smoothstep(0.62, 0.72, k); var still := (1.0 - up) * 0.010 * minf(20.0 / tall, 1.0)   # it grinds on its way
	return Transform3D(Basis.from_euler(Vector3(sin(k * 31.0), 0, sin(k * 23.0 + 1.0)) * still) * x.basis, x.origin + Vector3.UP * (over - (tall + 0.2) * (1.0 - up)))
## Before the building leaves the factory. Call around() once it has. It sinks away while the rest goes on.
func removed(b: Factory.B, at_once := false) -> void:
	if posts.erase(b.id): posts_new = true
	changed.emit(b, false); _near(b); belt_view.forget(b.id); guns.erase(b.id); doors.erase(b.id); thrown.erase(b.id); young.erase(b.id); if at_once or not b.data.has("vk"): _leave(b); gear.erase(b.id)
	else: sinking[b.id] = [b, 0.0]

func flush() -> void:
	for k in dirty:
		var c: Dictionary = cells[k]; var type: String = String(k).get_slice(",", 2); c.parts = parts_of(type, String(k).get_slice(",", 3).to_int()); c.parts += c.parts.filter(func(p): return p.has("shade")).map(func(p): return {name = p.name, mesh = p.shade, xf = p.xf, dark = true}); c.own = range(c.parts.size()).filter(func(i): return c.parts[i].name in ["head", "leaf"] or type == "catapult" and c.parts[i].name == "arm"); c.sky = c.parts.find_custom(func(p): return p.name == "cloud"); var n: int = c.ids.size(); for q in c.nodes: q.queue_free()
		c.nodes = []; c.cap = maxi(4, n * 2 if n > 4 else n); c.born = Engine.get_frames_drawn()
		for p in c.parts:
			var mi := Mats.multi(p.mesh, c.cap); add_child(mi); c.nodes.append(mi)
			if p.has("dark"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			elif p.has("shade") or p.name == "cloud": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # nobody builds in the shade of a cloud
			if type in SMALL: mi.visibility_range_end = Settings.v.builds; mi.visibility_range_end_margin = 12.0
		for i in n: _write(c, i, i == n - 1)
	dirty.clear()

func set_active(ids: PackedInt32Array) -> void:
	var was := active; active = {}; for i in ids: active[i] = true
	for i in active: if not was.has(i): turn[i] = true
	for i in was: if not active.has(i): turn[i] = true
func _act(id: int) -> void:
	var b := _who(id); if b == null or not b.data.has("vi"): return
	var c: Dictionary = cells[b.data.vk]; if b.data.vi >= c.cap: return
	var s := _state(id); for p in c.nodes.size(): c.nodes[p].multimesh.set_instance_custom_data(b.data.vi, s if not p in c.own else _own(id))
## How high its crop stands, how much lies in it, whether anything is on it: 0 to 1. For the rays it is a picture that stands still, so they get few of them.
func fill(b: Factory.B, k: float) -> void:
	var was: float = b.data.get("full", 0.0); b.data.full = k; _act(b.id); if (ceilf(was * 8.0) != ceilf(k * 8.0)) and b.data.has("vk"): cells[b.data.vk].ver += 1; changes += 1
## The same for the rays: 0 is not there.
func stands(id: int, part: String) -> float:
	if not Mats.ANIM.get(part, 0) in [34, 35]: return 1.0
	var b := _who(id); return b.data.get("full", 0.0) if b else 0.0
## Stations come to life slowly while somebody uses them, and calm down after. id -> true while that changes.
var _waking := {}
func _wake(dt: float) -> void:
	for id: int in _waking.keys():
		var b: Factory.B = fac.all.get(id); if b == null: _waking.erase(id); continue
		var to := float(active.has(id)); b.data.life = move_toward(b.data.get("life", 0.0), to, dt / 1.4); _act(id); if b.data.life == to: _waking.erase(id)

## Tells the item view where this belt runs.
func _place(b: Factory.B) -> void:
	var c := b.center(); var d := dirv(b.rot); var k := bend(b); var a := -d; if k != 0: a = Vector3(-d.z, 0, d.x) * k
	var ya := t.bed_height(c.x + a.x, c.y + a.z); var yb := t.bed_height(c.x + d.x, c.y + d.z); var y := (ya + yb) * 0.5; var deck := fac.level_at(b.pos); if not is_nan(deck): y = deck; ya = y; yb = y
	belt_view.place(b.id, PackedFloat32Array([c.x, y + 0.30, c.y, a.x, ya - y, a.z, d.x, yb - y, d.z, float(b.def.speed) * 10.0, {tunnel = 1.0, hoist = 1.0, splitter = 2.0, sorter = 3.0}.get(b.kind, 0.0)]))
## The host slows a stream there, see `Factory.hinder`. Without knowing it the view would guess its goods in the wrong places.
func hinder(id: int, by: String, factor: float) -> void:
	fac.hinder(id, by, factor); var b: Factory.B = fac.all.get(id); if b and Factory.beltlike(b): belt_view.slow(id, fac.pace(id))
func snapshot(bytes: PackedByteArray) -> void:
	if fac.nat.belt_count() * 2 != bytes.size(): return
	if belt_view.stale(): belt_view.order(fac.nat.belt_ids())
	belt_view.snapshot(bytes)
func update(dt: float, cam: Vector3) -> void:
	_tick(dt); if not _look_at.is_empty() or not _fresh.is_empty(): _trims(dt)
	if not dirty.is_empty(): flush()
	if not young.is_empty() or not sinking.is_empty(): grow(dt)
	if not _waking.is_empty(): _wake(dt)
	_guns(dt, cam); _doors(dt, cam); _lamps(dt, cam); _plumes(dt, cam)
	if belt_view.len() > 0:
		belt_view.at(clock); belt_view.draw(dt, cam, Settings.v.belts, item_rids, ITEM_CAP)
