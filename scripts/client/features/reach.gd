extends Feature
## How far a building reaches, while you place one or look at one: a ring on the ground, and light at the foot of all that it covers.
## It has no part of its own. What reaches how far is ruled elsewhere and only read here, see `far` and `covers`.

const N := 192             ## pieces of the ring, as in shaders/reach.gdshader
const OPEN := 0.35         ## seconds until the ring stands where it belongs
const LINGER := 0.12       ## seconds you have to look at something first, or rings flash up as the eye goes over a base
const A_FRAME := 200       ## buildings looked through in one picture
const KINDS := ["turret", "harpoon", "repair", "grove", "hive", "potter"]

var _mat := ShaderMaterial.new(); var _ring := MeshInstance3D.new(); var _lit: MultiMeshInstance3D
var _of := ""                      ## the type whose ring it is, "" for none
var _key := ""                     ## what it belongs to: the type in your hand, or "#" and the id of a building, "^" on the Behemoth
var _at := Vector2.INF; var _far := 0.0; var _open := 0.0; var _shown := 0.0; var _seen := 0.0; var _laid := Vector3.INF
var _todo: Array = []; var _slot := {}; var _n := 0; var _skip := 0   ## ids still to be looked at; id -> its place in _lit; how many places are taken; the building it belongs to itself

func _ready() -> void:
	_mat.shader = load("res://shaders/reach.gdshader"); _ring.mesh = _round(); _lit = Mats.multi(_foot(), 256); var high := PackedFloat32Array(); high.resize(N + 1); _mat.set_shader_parameter("high", high)
	for n: GeometryInstance3D in [_ring, _lit]: n.material_override = _mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3(-8000, -600, -8000), Vector3(16000, 1200, 16000)); n.visible = false; add_child(n)
	w.builds.changed.connect(_changed)

# ---------------------------------------------------------------- what reaches how far
## Metres from its middle, 0 for whatever has no reach.
func far(type: String, tier := 1) -> float:
	match type:
		"turret", "harpoon": return float(Tiers.row(type, tier).range) * w.mod("sight")
		"repair": return Tiers.row(type, tier).range
		"grove": return Data.LAND.grove.reach
		"hive": return Data.FARM.bees
		"potter": return Data.CLAY.reach
	return 0.0
## Whether it does anything for such a building within its reach. A grove keeps thorns off streams, a hive goes by blossoms, servants serve
## stores, chests and defences. Eyes, bows and balms are there for everything.
static func covers(type: String, b: Factory.B) -> bool:
	if b.kind == "shell": return false   # rooms are lit by what stands in them
	match type:
		"grove": return b.kind == "belt"
		"hive": return b.type in Data.FARM.flowers
		"potter": return b.type in Servants.DEFENCES or b.kind == "crate" or b.def.has("store")
		"repair": return true
	return not Factory.beltlike(b) and not b.kind in Factory.RAILS

# ---------------------------------------------------------------- whose ring
## [what it belongs to, type, tier, the middle, the id of the building or 0], or [] for none.
func _whose() -> Array:
	var p := w.player; if w.title or w.playing() or p.dead or not p.control: return []
	if p.builder.build != "":
		if not p.builder.build in KINDS or p.builder.path.is_empty() or not p.builder.cursor.is_finite(): return []
		var last: Array = p.builder.path.back(); var at: Vector2 = _on_deck(p.builder.build, last[0], last[1]) if p.decked() else (Vector2(last[0]) + Vector2.ONE * Data.BUILDINGS[p.builder.build].size * 0.5) * Data.TILE
		return [p.builder.build, p.builder.build, w.feature("trowel").build_tier(p.builder.build), at, 0]
	var b: Factory.B = p.target.get("b"); if b == null or not b.type in KINDS: return []
	var deck := p.decked()
	return [("^%d" if deck else "#%d") % b.id, b.type, b.tier, _on_deck(b.type, b.pos, b.rot) if deck else b.center(), 0 if deck else b.id]
func _on_deck(type: String, t: Vector2i, rot: int) -> Vector2:
	var v = w.feature("village"); var c: Vector3 = v.view.transform * v.DeckView.place(type, t, rot).origin; return Vector2(c.x, c.z)

func step(dt: float) -> void:
	var q := _whose(); var shows := not q.is_empty()
	if shows and q[0] != _key and q[4]: _seen = _seen + dt if q[0] == _next else 0.0; _next = q[0]; shows = _seen >= LINGER
	if shows:
		if q[0] != _key: _begin(q)
		var was := _at; _at = q[3] if was == Vector2.INF or was.distance_to(q[3]) > 6.0 else was.lerp(q[3], 1.0 - exp(-dt * 22.0)); if _at.distance_to(q[3]) < 0.01: _at = q[3]
		_far = far(q[1], q[2]) + (float(Data.SUPPLY.more) * w.mod("sight") if q[1] == "turret" and w.feature("writings").sup.get(q[4], 0) > 0 else 0.0)
	elif q.is_empty(): _next = ""
	_shown = move_toward(_shown, float(shows), dt / 0.2); _open = minf(1.0, _open + dt / OPEN)
	if not shows and _shown <= 0.0: _end(); return
	_look(); _lay()
var _next := ""
func _begin(q: Array) -> void:
	_key = q[0]; _open = 0.0; _at = Vector2.INF; var was := _skip; _skip = q[4]; _ring.visible = true; _lit.visible = true
	if _of != q[1]: _of = q[1]; _again(); return
	if was: _todo.append(was)   # the one you looked at before is one of the others now
	if _slot.has(_skip): _hide(_skip)
func _end() -> void:
	if _of == "": return
	_of = ""; _key = ""; _at = Vector2.INF; _laid = Vector3.INF; _ring.visible = false; _lit.visible = false; _todo.clear(); _slot.clear(); _n = 0; _lit.multimesh.visible_instance_count = 0

# ---------------------------------------------------------------- what is lit
## All that it could cover, wherever that stands: which of it lies within the ring is for the shader to say, so nothing is counted as the ring moves.
func _again() -> void: _todo = w.fac.all.keys(); _slot.clear(); _n = 0; _lit.multimesh.visible_instance_count = 0
func _changed(b: Factory.B, there: bool) -> void:
	if _of == "": return
	if there: _todo.append(b.id)
	elif _slot.has(b.id): _hide(b.id)
func _hide(i: int) -> void: _lit.multimesh.set_instance_custom_data(_slot[i], Color(0, 2, 0, 0)); _slot.erase(i)
func _look() -> void:
	var mm := _lit.multimesh
	for k in mini(A_FRAME, _todo.size()):
		var i: int = _todo.pop_back(); var b: Factory.B = w.fac.all.get(i); if b == null or _slot.has(i) or i == _skip or not covers(_of, b): continue
		if _n == mm.instance_count: var room := _n * 2; mm.instance_count = room; _again(); return   # more room forgets what was there
		var c := b.center(); mm.set_instance_transform(_n, Transform3D(Basis.IDENTITY, Vector3(c.x, w.builds.base_y(b.type, b.pos), c.y))); mm.set_instance_custom_data(_n, Color(b.size * Data.TILE, float(Factory.beltlike(b)), 0, 0)); _slot[i] = _n; _n += 1
	mm.visible_instance_count = _n

# ---------------------------------------------------------------- the ring
func _lay() -> void:
	var r := _far * (1.0 - pow(1.0 - _open, 3.0)); _mat.set_shader_parameter("shown", _shown); var now := Vector3(_at.x, _at.y, r); if now == _laid: return
	_laid = now; var high := PackedFloat32Array(); high.resize(N + 1); var low := maxf(w.fac.water, w.garden.level)
	for i in N: var a := i * TAU / N; high[i] = maxf(low, w.terrain.height(_at.x + cos(a) * r, _at.y + sin(a) * r))
	high[N] = high[0]; _mat.set_shader_parameter("at", now); _mat.set_shader_parameter("high", high)
## A band on the ground and a curtain of light over it.
static func _round() -> Mesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N:
		for up in 2: _quad(s, func(x: float, y: float) -> Array: return [Vector3(0, y, 0) if up else Vector3(y * 2.0 - 1.0, 0, 0), Vector3.UP, Vector2((i + x) / N, y), Vector2(0, up)])
	return s.commit()
## What is laid round the foot of a building: four sides that stand and four rims, and a plate for a stream.
static func _foot() -> Mesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var o := Vector3(1, 0, 0).rotated(Vector3.UP, i * PI * 0.5).round(); var side := Vector3(o.z, 0, -o.x)
		_quad(s, func(x: float, y: float) -> Array: return [o + side * (x * 2.0 - 1.0) + Vector3.UP * y, o, Vector2(x, y), Vector2(1, 0)])
		_quad(s, func(x: float, y: float) -> Array: return [o + side * (x * 2.0 - 1.0), o + side * (x * 2.0 - 1.0), Vector2(x, y), Vector2(2, y)])
	_quad(s, func(x: float, y: float) -> Array: return [Vector3(x * 2.0 - 1.0, 0, y * 2.0 - 1.0), Vector3.UP, Vector2(x, y), Vector2(3, 0)])
	return s.commit()
static func _quad(s: SurfaceTool, at: Callable) -> void:
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: var q: Array = at.call(c.x, c.y); s.set_normal(q[1]); s.set_uv(q[2]); s.set_uv2(q[3]); s.add_vertex(q[0])

func warm(_stand: Node3D) -> void:
	_mat.set_shader_parameter("shown", 0.0); _lit.multimesh.visible_instance_count = 1; _ring.visible = true; _lit.visible = true
	for i in 4: await get_tree().process_frame
	if _of == "": _ring.visible = false; _lit.visible = false; _lit.multimesh.visible_instance_count = 0
