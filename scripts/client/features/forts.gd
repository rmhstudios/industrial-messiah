extends Feature
## The fortresses of the houses on the rocks of the fields 1 to 3, in place of the tents: drawn while the stronghold stands, solid, lit at night, and
## pulled down when its banner is cut. What stands where is `Forts.stands`, whether it stands the row of the strongholds part. The banner itself is
## drawn by features/strongholds.gd. Everything stands on the height of the rock at the middle, so that walls stay level.

const NEAR := 110.0      ## metres from the middle: nearer, the whole shapes, further the plain ones
const HIDE := 4.0        ## further than this through the fog, in thicknesses of it, nothing is seen
const FALL := 4.0        ## seconds in which a fortress comes down
const TOLD := 220.0      ## from nearer than this one sees it come down. Who comes later finds bare ground
const SOON := 90.0      ## metres from which one is made where there is no screen
const BLOCK := 8         ## tiles along one shape of the solid, see `_solid`
const LAMPS := 6         ## lights at most, on the lamps nearest to you
const LOOSE := ["banner", "flags", "creeper", "reeds", "shrub", "lines"]   ## pieces nobody bumps into
const LIT := ["lamp", "fire"]

var _walls: NativeFort   ## those that stand, if nobody else on this machine knows them
var forts := {}   ## field -> {field, house, at, up, t, pieces, near, far, fall, blocks, lamps, spoilt}
var _lights: Array[OmniLight3D] = []; var _near: Array = []; var _look := 0.0; var _time := 0.0
var _dyed := {}   ## house -> the cloth of its pieces

func _ready() -> void:
	if World.warms(): for field: int in Data.HELD.fields: _build(field)   # without a screen, as tests run it, only once somebody comes near
	for i in LAMPS:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.62, 0.30); l.omni_range = 10.0; l.omni_attenuation = 1.2; l.light_specular = 0.3; l.visible = false; add_child(l); _lights.append(l)

# ---------------------------------------------------------------- made behind the loading cover
func _build(field: int) -> void:
	var c: Vector2 = w.terrain.outposts[field]; var at := w.terrain.at(c); var house: int = field % Data.HOUSES.size()
	var f := {field = field, house = house, at = at, up = false, t = FALL, pieces = [], near = null, far = null, fall = [], blocks = [], lamps = [], loose = {}, soft = [], open = false, slip = FALL}   # loose: which of the pieces stand on clay, soft: they alone, see features/visions.gd
	var kinds := {}
	for q: Array in Forts.stands(w.terrain, field):
		var x := Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[1].x - at.x, 0, q[1].y - at.z))   # from the middle
		kinds.get_or_add(q[0], []).append(x)
		if Forts.weak_at(w.terrain, field, q[0], q[1]): f.loose.get_or_add(q[0], {})[kinds[q[0]].size() - 1] = true
	for n: String in kinds:
		var short := n.get_slice("_", 1) if n.begins_with("forts/") else n
		if short in LIT: var top := _flame(n); for x: Transform3D in kinds[n]: f.lamps.append(at + x * top)
	var firm := {}; var clay := {}
	for n: String in kinds:
		for i in kinds[n].size(): (clay if f.loose.get(n, {}).has(i) else firm).get_or_add(n, []).append(kinds[n][i])
	if clay: f.soft = _bake(clay, house, false)
	_place(f.soft, at, 0.0, 2000.0); f.near = _bake(firm, house, false); f.far = _bake(firm, house, true); _place(f.near, at, 0.0, NEAR); _place(f.far, at, NEAR, 2000.0)
	f.pieces = _fall(kinds, house, at, f.fall); for p: Dictionary in f.pieces: p.soft = f.loose.get(p.n, {}).has(p.i)
	_solid(f, kinds)
	forts[field] = f
## Where the light of a lamp or a fire is in its model: the middle of what glows.
func _flame(n: String) -> Vector3:
	var lo := Vector3.INF; var hi := -Vector3.INF
	for p: Dictionary in Mats.model(n):
		for i in p.mesh.get_surface_count():
			if Mats.kind(p.mesh.surface_get_material(i)) != "glow": continue
			for v: Vector3 in p.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: var u: Vector3 = p.xf * v; lo = lo.min(u); hi = hi.max(u)
	return (lo + hi) * 0.5 if lo.is_finite() else Vector3(0, 2.5, 0)
## The material of a surface, the cloth of the house in its colour.
func _cloth(m: Material, house: int) -> Material:
	if Mats.kind(m) != "house": return m
	if not _dyed.has(house): _dyed[house] = m.duplicate(); _dyed[house].set_shader_parameter("tint", (Data.HOUSES[house].color as Color).lightened(0.12))
	return _dyed[house]
## The whole fortress as one mesh for each material, so that it costs a dozen draws and not one for each kind of piece.
func _bake(kinds: Dictionary, house: int, far: bool) -> Array:
	var by := {}
	for n: String in kinds:
		var model := n + "_far" if far and ResourceLoader.exists("res://assets/models/%s_far.glb" % n) else n
		for p: Dictionary in Mats.model(model):
			for i in p.mesh.get_surface_count():
				var m := _cloth(p.mesh.surface_get_material(i), house)
				if not by.has(m): var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); by[m] = st
				for x: Transform3D in kinds[n]: by[m].append_from(p.mesh, i, x * (p.xf as Transform3D))
	var r := []
	for m: Material in by:
		var mesh: ArrayMesh = by[m].commit(); mesh.surface_set_material(0, m); var node := MeshInstance3D.new(); node.mesh = mesh; node.visible = false; add_child(node); r.append(node)
	return r
## All of one fortress is as far from the eye as its middle: the same box for every part, and no gap where one shape gives way to the other.
func _place(nodes: Array, at: Vector3, from: float, to: float) -> void:
	for n: MeshInstance3D in nodes: n.position = at; n.custom_aabb = AABB(Vector3(-36, -4, -36), Vector3(72, 40, 72)); n.visibility_range_begin = from; n.visibility_range_end = to
## For the fall every piece stands by itself: a MultiMesh for each mesh of a kind, hidden until then. -> [{x, top, mid, delay, lean, mms, i}]
func _fall(kinds: Dictionary, house: int, at: Vector3, nodes: Array) -> Array:
	var r := []
	for n: String in kinds:
		var mms := []; var box := AABB(); var first := true
		for p: Dictionary in Mats.model(n):
			var mesh: ArrayMesh = (p.mesh as ArrayMesh).duplicate()
			for i in mesh.get_surface_count(): mesh.surface_set_material(i, _cloth(mesh.surface_get_material(i), house))
			var m := Mats.multi(mesh, kinds[n].size(), false); m.multimesh.visible_instance_count = -1; m.position = at; m.visible = false; m.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80)); add_child(m); nodes.append(m); mms.append([m.multimesh, p.xf])
			var b: AABB = (p.xf as Transform3D) * mesh.get_aabb(); box = b if first else box.merge(b); first = false
		for i in kinds[n].size():
			var x: Transform3D = kinds[n][i]; var mid := x * box.get_center(); var d := Vector2(mid.x, mid.z).length()
			var small := maxf(box.size.x, box.size.z) < 14.0
			r.append({n = n, x = x, top = box.end.y, mid = Vector3(mid.x, 0, mid.z), delay = clampf(d / Forts.R, 0.0, 1.0) * 1.9 + fmod(r.size() * 0.618, 1.0) * 0.3, lean = (0.45 if small else 0.0) * (0.6 + fmod(r.size() * 0.317, 0.8)), mms = mms, i = i, dust = false})
	return r
## The shapes that stop a body: all pieces in the fortress's place, cut into squares of BLOCK tiles, since a piece may be turned by any angle and wider
## than the biggest shape there is. Nothing of them is put anywhere yet, see `_stand`.
func _solid(f: Dictionary, kinds: Dictionary) -> void:
	var parts := []   # [triangles from the middle of the fortress, box over the ground]
	var seen := {}
	for n: String in kinds:
		if n.get_slice("_", 1) in LOOSE: continue
		if not seen.has(n): seen[n] = PackedVector3Array() if n in Forts.THROUGH else Solid.tris(n, [] if n in Forts.HANGING else Forts.CLOTH)   # as the walls of the raiders, see Forts.soft
		var tris: PackedVector3Array = seen[n]; if tris.is_empty(): continue
		var lo := Vector2.INF; var hi := -Vector2.INF
		for v in tris: lo = lo.min(Vector2(v.x, v.z)); hi = hi.max(Vector2(v.x, v.z))
		for i in kinds[n].size():
			var x: Transform3D = kinds[n][i]; var box := Rect2(Vector2(x.origin.x, x.origin.z), Vector2.ZERO)
			for q: Vector2 in [lo, hi, Vector2(lo.x, hi.y), Vector2(hi.x, lo.y)]: var v := x * Vector3(q.x, 0, q.y); box = box.expand(Vector2(v.x, v.z))
			parts.append([x * tris, box.grow(1.0), f.loose.get(n, {}).has(i)])
	var at: Vector3 = f.at; var side := BLOCK * Data.TILE; var from := Vector2i(floori((at.x - Forts.R) / side), floori((at.z - Forts.R) / side)); var to := Vector2i(floori((at.x + Forts.R) / side), floori((at.z + Forts.R) / side))
	var names := PackedStringArray(); var tris: Array[PackedVector3Array] = []; var where := []
	for bz in range(from.y, to.y + 1):
		for bx in range(from.x, to.x + 1):
			var mid := Vector2((bx + 0.5) * side - at.x, (bz + 0.5) * side - at.z); var room := Rect2(mid - Vector2.ONE * (side * 0.5 + 1.0), Vector2.ONE * (side + 2.0)); var all := PackedVector3Array(); var rest := PackedVector3Array(); var gap := false
			for q: Array in parts:
				if not room.intersects(q[1]): continue
				all.append_array(q[0])
				if q[2]: gap = true
				else: rest.append_array(q[0])
			if all.is_empty(): continue
			names.append("fort/%d/%d" % [f.field, names.size()]); tris.append(Transform3D(Basis(), Vector3(-mid.x, 0, -mid.y)) * all)
			where.append([Vector2i(bx, bz) * BLOCK, Transform3D(Basis(), Vector3(at.x + mid.x, at.y, at.z + mid.y)), false])
			if gap: names.append(names[-1] + "o"); tris.append(Transform3D(Basis(), Vector3(-mid.x, 0, -mid.y)) * rest); where.append([where[-1][0], where[-1][1], true])   # the same square with the gap in it
	var solid_: PackedInt64Array = w.solid.shapes(names, BLOCK, tris)
	for i in names.size():
		if where[i][2]:
			if f.blocks and f.blocks[-1][1] + "o" == names[i]: f.blocks[-1][4] = names[i] if solid_[i] > 0 else "-"
		elif solid_[i] > 0: f.blocks.append([-(f.field * 1000 + i + 1), names[i], where[i][0], where[i][1], ""])   # the last: its name once the wall on clay is down, "-": nothing is left there

# ---------------------------------------------------------------- stands or falls
func state(_d: Dictionary) -> void: _watch()
func _watch() -> void:
	var rows: Dictionary = w.feature("strongholds").rows if w.feature("strongholds") else {}; var here := {}
	for q: Array in rows.values():
		if q[4] != Strongholds.HOLD: continue
		var p := Strongholds.place(w.terrain, q[0]); if not p.is_empty(): here[p.field] = not bool(q[6])
	for field: int in here: if here[field] and not forts.has(field) and Vector2(w.player.pos.x, w.player.pos.z).distance_to(w.terrain.outposts[field]) < SOON: _build(field)
	for f: Dictionary in forts.values():
		var up: bool = here.get(f.field, false); var open: bool = up and w.feature("visions") != null and w.feature("visions").breached(f.field)
		if up and f.up and open != f.open: _breach(f, open)
		if up == f.up: continue
		f.up = up
		if up:
			_stand(f); if open: _breach(f, true)
		else: _fell(f, here.has(f.field) and w.cam_pos().distance_to(f.at) < TOLD)
func _stand(f: Dictionary) -> void:
	f.t = FALL
	for n: MeshInstance3D in f.near + f.far + f.soft: n.visible = true
	f.open = false
	for m: MultiMeshInstance3D in f.fall: m.visible = false
	for b: Array in f.blocks: w.solid.lay(b[0], b[1], b[2], BLOCK, b[3])
	if w.terrain.fort == null: _walls = NativeFort.new(); w.terrain.fort = _walls; var p := Forts.plans(); for n: int in p: _walls.plan(n, p[n])   # for blows. The host has its own already
	if _walls: _walls.put(f.field, f.house, Vector2(f.at.x, f.at.z), Forts.heading(w.terrain, f.field), Data.HELD.fort.leash)
## The stretch of wall on clay goes down, or stands again.
func _breach(f: Dictionary, open: bool) -> void:
	var near: bool = w.cam_pos().distance_to(f.at) < TOLD and is_processing(); f.open = open; f.slip = 0.0 if open and near else FALL
	for n: MeshInstance3D in f.soft: n.visible = not open or near; n.transform = Transform3D(Basis(), f.at)
	for b: Array in f.blocks:
		if b[4] == "": continue
		w.solid.drop_it(b[0]); if not open: w.solid.lay(b[0], b[1], b[2], BLOCK, b[3])
		elif b[4] != "-": w.solid.lay(b[0], b[4], b[2], BLOCK, b[3])
	if _walls:
		if open: _walls.plan(0, Forts.broken(f.house))
		_walls.put(f.field, 0 if open else f.house, Vector2(f.at.x, f.at.z), Forts.heading(w.terrain, f.field), Data.HELD.fort.leash)
	if open and near: var p := w.terrain.at(Forts.out(w.terrain, f.field, Forts.WEAK[f.house][0])); Sfx.play("rumble", p, 2.0, 0.9); Sfx.play("explode", p, 0.4, 0.7); for i in 7: w.fx.burst("land", p + Vector3(cos(i * 0.9) * 3.5, 0.4 + 0.5 * (i % 3), sin(i * 0.9) * 3.5))
func _slide(f: Dictionary, dt: float) -> void:
	f.slip = f.slip + dt; var k := clampf(f.slip / 1.8, 0.0, 1.0); var m: Vector2 = Forts.out(w.terrain, f.field, Forts.WEAK[f.house][0]) - Vector2(f.at.x, f.at.z); var out := Vector3(m.x, 0, m.y).normalized(); var turn := Basis(Vector3.UP.cross(out).normalized(), 0.5 * k * k); var pivot := Vector3(m.x, 0, m.y)
	for n: MeshInstance3D in f.soft: n.transform = Transform3D(turn, f.at + pivot - turn * pivot + Vector3.DOWN * 9.0 * k * k * k); n.visible = k < 1.0
	if f.slip >= 1.8: f.slip = FALL
## The banner is cut. seen: somebody is near and watches it come down, else it is simply gone. Nothing is solid from now on.
func _fell(f: Dictionary, seen: bool) -> void:
	for b: Array in f.blocks: w.solid.drop_it(b[0])
	if _walls: _walls.drop_(f.field)
	for n: MeshInstance3D in f.near + f.far + f.soft: n.visible = false
	f.t = 0.0 if seen else FALL
	for m: MultiMeshInstance3D in f.fall: m.visible = seen
	if not seen: return
	for p: Dictionary in f.pieces: p.dust = false
	_pose(f); Sfx.play("rumble", f.at, 2.5, 0.7); Sfx.play("explode", f.at, 0.5, 0.55)
func _pose(f: Dictionary) -> void:
	var sounds := 0
	for p: Dictionary in f.pieces:
		var k: float = clampf((f.t - p.delay) / 1.6, 0.0, 1.0); var x: Transform3D = p.x; var sink: float = k * k * (float(p.top) + 3.0)
		if p.lean > 0.0 and k > 0.0:
			var out: Vector3 = p.mid.normalized(); var turn := Basis(Vector3.UP.cross(out).normalized(), p.lean * minf(1.0, k * 1.5)); var pivot: Vector3 = p.mid
			x = Transform3D(turn, pivot - turn * pivot) * x
		x.origin.y -= sink; if p.soft and f.open: x.origin.y -= 60.0   # that wall lies already
		for m: Array in p.mms: m[0].set_instance_transform(p.i, x * (m[1] as Transform3D))
		if not p.dust and k > 0.0:
			p.dust = true; var at: Vector3 = f.at + p.mid; w.fx.burst("land", at)
			if fmod(p.delay * 37.0, 1.0) < 0.12 and sounds < 2: sounds += 1; Sfx.play(["drop", "land", "unbuild"][int(p.delay * 10.0) % 3], at, 0.9, 0.55 + fmod(p.delay, 0.4))

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	_time += dt; _watch(); var cam := w.cam_pos()
	var reach := HIDE / maxf(w.sky.env.fog_density, 0.0001)
	for f: Dictionary in forts.values():
		if f.up:
			var d := Vector2(cam.x - f.at.x, cam.z - f.at.z).length()
			for n: MeshInstance3D in f.far: n.visible = d < reach + 40.0
			if f.slip < FALL: _slide(f, dt)
		elif f.t < FALL:
			f.t += dt; _pose(f)
			var near := 1.0 - smoothstep(20.0, 90.0, cam.distance_to(f.at)); w.player.trauma = maxf(w.player.trauma, 0.55 * near * (1.0 - f.t / FALL))
			if f.t >= FALL: for m: MultiMeshInstance3D in f.fall: m.visible = false
	_light(dt, cam)
## The lamps and fires nearest to you give light at night.
func _light(dt: float, cam: Vector3) -> void:
	var dark: float = w.sky.dark
	_look -= dt
	if _look <= 0.0:
		_look = 0.3; var all := []
		if dark > 0.02: for f: Dictionary in forts.values(): if f.up: for p: Vector3 in f.lamps: var d := p.distance_squared_to(cam); if d < 90.0 * 90.0: all.append([d, p])
		all.sort_custom(func(a, b): return a[0] < b[0]); _near = all.slice(0, LAMPS)
	for i in LAMPS:
		var l := _lights[i]; l.visible = dark > 0.02 and i < _near.size(); if not l.visible: continue
		l.position = _near[i][1]; l.light_energy = dark * (2.6 + 0.3 * sin(_time * 9.0 + l.position.x) + 0.2 * sin(_time * 21.0 + l.position.z))

# ---------------------------------------------------------------- asked by others
## Would a wall or a house of a fortress that stands be in the way of something driving there?
func bars(p: Vector2) -> bool:
	for f: Dictionary in forts.values():
		if f.up and Vector2(f.at.x, f.at.z).distance_squared_to(p) < (Forts.R + 2.0) * (Forts.R + 2.0): return w.solid.ground(Vector3(p.x, f.at.y, p.y), 0.55).y > 0.0
	return false
func warm(stand: Node3D) -> void:
	for f: Dictionary in forts.values():
		for n: MeshInstance3D in f.near + f.far + f.soft:
			var m := MeshInstance3D.new(); m.mesh = n.mesh; m.scale = Vector3.ONE * 0.002; stand.add_child(m)
		for n: MultiMeshInstance3D in f.fall:
			var m := Mats.multi(n.multimesh.mesh, 1, false); m.multimesh.visible_instance_count = 1; m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.002), Vector3.ZERO)); stand.add_child(m)
