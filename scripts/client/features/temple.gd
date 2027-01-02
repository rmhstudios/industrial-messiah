extends Feature
## The temple of Solomon as one sees it and walks through it: the stages that stand, the one that rises between its scaffolding, what of both is firm, its lamps and
## the desk with the plans. BuildView draws the bare site like any other building, all else are nodes over it. The window is in temple_page.gd.
##
## Fifteen large models that most worlds never see: so they are no part of what every world loads. A world with a temple reads the stages that stand and the next one
## behind the loading cover, `hello`. While people play the next one is read off the main thread as soon as one stands, hours before anybody sees it, one model at a time.

const T := Data.TEMPLE; const LAST := 7
const STEPS := 4        ## so many times the stage at work gets a new shape for bodies, in even parts of its height
const OPEN := 0.96      ## how high it is once all goods are there. What closes over it comes with its gift
const GRID := 0.25      ## metres: how finely the top of unfinished walls is closed
const LAMPS := 8; const SHINE := 0.4; const FAR := 80.0   ## how many burn at once, how bright by night, metres from which they do
## Where lamps burn: the stage that brings it, and the place in the model.
const WICKS := [[2, Vector3(-4.9, 7.3, -13.1)], [2, Vector3(4.9, 7.3, -13.1)], [3, Vector3(-9.6, 4.3, -9.9)], [4, Vector3(-5.0, 3.9, -8.2)], [4, Vector3(5.0, 3.9, -8.2)],
	[5, Vector3(-3.2, 4.2, 0.6)], [5, Vector3(3.2, 4.2, 0.6)], [5, Vector3(-3.2, 4.2, 3.2)], [5, Vector3(3.2, 4.2, 3.2)], [5, Vector3(-3.1, 3.9, 6.1)], [6, Vector3(0, 6.4, 10.4)]]

var stage := 0; var have := {}; var given: Array = []; var next := ""; var haul := false   ## as in the part, and what you did yourself is there at once
var page_ := TemplePage.new(); var clock := 0.0
var _id := 0; var _at := -1; var _shown := 0.0; var _up: Array[Node3D] = []; var _works: Node3D; var _rise: Node3D; var _cuts := []; var _span := Vector2.ZERO   ## _id: the building. _at: the stage `_works` and `_rise` are for. _shown: how much of it stands, 0 to 1. _cuts: [material, lowest, height of its part]
var _brief := []   ## [node, frames it is still there], see `_once`
var _tri := {}; var _asked := {}   ## model -> what of it is firm, three corners a triangle. _asked: being read
var _lamps: Array[OmniLight3D] = []; var _look := 0.0; var _dust := 0.0; var _joy := []   ## _joy: [seconds since a stage stands, its number, bursts so far]

func _ready() -> void:
	page_.f = self; visible = false
	for i in LAMPS: var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.76, 0.42); l.omni_range = 13.0; l.omni_attenuation = 1.1; l.light_specular = 0.3; l.light_energy = 0.0; l.visible = false; add_child(l); _lamps.append(l)
## Behind the loading cover: what a world with a temple has of it. Whatever is read later is shown once by `_once`.
func warm(stand: Node3D) -> void:
	if _up.is_empty() and _rise == null: return
	for n in _needs(): var k := Mats.node(n); k.scale = Vector3.ONE * 0.01; stand.add_child(k)
	if _rise: var k: Node3D = _rise.duplicate(0); k.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO); k.visible = true; stand.add_child(k)
	var l: OmniLight3D = _lamps[0].duplicate(); l.light_energy = 0.02; l.visible = true; stand.add_child(l)
func _exit_tree() -> void: if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)

# ---------------------------------------------------------------- the host's word
func hello(d: Dictionary) -> void: if d: state(d); _shown = share() * OPEN; _lay(true); _put(); _mould(true)   # nobody comes back into a hall whose floor is not there yet
func state(d: Dictionary) -> void:
	_id = d.get("id", 0); stage = d.get("stage", 0); have = d.get("have", {}); given = d.get("given", []); next = d.get("next", ""); haul = d.get("haul", false); _again(); page_.fresh()
func on(m: String, d: Variant) -> bool:
	match m:
		"temple_up": stage = d[0]; have = {}; given = given + ([next] if next and given.size() < stage else []); next = ""; _mine.clear(); _joy = [0.0, stage, 0]; page_.fresh()
		"temple_haul": w.feature("multitude").crowd.haul(d[0], d[1])
		_: return false
	return true
func site() -> Factory.B: var b: Factory.B = w.fac.all.get(_id) if _id else null; return b if b and b.data.has("xf") else null
func done() -> bool: return stage >= LAST
func cost() -> Dictionary: return Data.temple_cost(stage, w.crew, Data.measure(w.st.rules, "goods"))
## Of all goods for the stage at work, each kind counting alike, else a few of the dear ones would never show.
func share() -> float:
	var c := cost(); if c.is_empty(): return 0.0
	var k := 0.0; for i in c: k += minf(1.0, float(have.get(i, 0)) / c[i])
	return k / c.size()

# ---------------------------------------------------------------- what you did yourself is there at once
var _mine: Array = []   ## [until when, at which stage, what, how]: deeds of yours that the host's next word may not know yet
func _do(at: int, what: String, how: Variant) -> void: _mine = _mine.filter(func(q): return q[2] != what); _mine.append([clock + 2.0, at, what, how]); _again(); page_.fresh()
func _again() -> void:
	_mine = _mine.filter(func(q): return q[0] > clock and q[1] == stage)
	for q in _mine:
		match q[2]:
			"gift": next = q[3]
			"haul": haul = q[3]
			"give": have = have.duplicate(); for k in q[3]: have[k] = maxi(have.get(k, 0), q[3][k])
	var b := site(); if b: b.data.stays = stage > 0; b.data.begun = stage > 0 or not have.is_empty()   # so that it is neither taken down nor turned here either, see Factory.held and turns
func choose(gift: String) -> void: var at := stage; Net.send("temple_gift", [gift]); _do(at, "gift", gift)
func carry(yes: bool) -> void: var at := stage; Net.send("temple_haul", [yes]); _do(at, "haul", yes)
## What of your pack is wanted here.
func wanted() -> Dictionary:
	var r := {}; var p: Dictionary = w.my_stat()[Rows.Crew.PACK]; var c := cost(); for k in c: var n := mini(int(p.get(k, 0)), c[k] - int(have.get(k, 0))); if n > 0: r[k] = n
	return r
func give() -> void:
	var g := wanted(); if g.is_empty(): return
	var at := stage; for k in g: g[k] += int(have.get(k, 0))
	Sfx.play("drop"); w.player.tools.gesture(Figures.USE); w.guess.act("temple_give"); _do(at, "give", g)
## Your pack once that is out of it.
func rest() -> Dictionary:
	var p: Dictionary = w.my_stat()[Rows.Crew.PACK].duplicate(); var g := wanted(); for k in g: p[k] -= g[k]; if p[k] <= 0: p.erase(k)
	return p

# ---------------------------------------------------------------- the models
func _needs() -> Array:
	var r := range(1, stage + 1).map(func(i): return "temple%d" % i); if not done(): r.append_array(["temple%d" % (stage + 1), "temple_works%d" % (stage + 1)])
	return ["temple"] + r
## Is it here? If not it is read, and with `now` the world waits for it.
func _there(n: String, now: bool) -> bool:
	if _tri.has(n): return true
	var path := Models.path(n); var scene: PackedScene
	if now: scene = load(path)
	elif not _asked.has(n): _asked[n] = true; ResourceLoader.load_threaded_request(path); return false
	elif ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
	else: scene = ResourceLoader.load_threaded_get(path)
	var root := scene.instantiate(); var all: Dictionary = root.get_meta("firm", {}); root.free(); var l := PackedVector3Array()   # see tools/solid_import.gd
	for k: String in all: if not (k in Data.SOFT.all or k in Data.SOFT.thin or "%s/%s" % [n, k] in Data.SOFT.some): l.append_array(all[k])
	_tri[n] = l; Mats.model(n); if not now: _once(n)
	return now   # what comes after it waits for the next frame
## A model that came while people play is drawn once, too small to be seen, so that no shader is made and nothing is sent to the graphics card when it appears.
func _once(n: String) -> void:
	var k := Mats.node(n); k.position = Vector3(0, 0, -4); k.scale = Vector3.ONE * 1e-4; w.player.cam.add_child(k); _brief.append([k, 3])

func _lay(now := false) -> void:
	var b := site(); if b == null: _gone(); return
	if transform != b.data.xf: transform = b.data.xf
	visible = true; for n: String in _needs(): if not _there(n, now): return
	while _up.size() < stage: var k := Mats.node("temple%d" % (_up.size() + 1)); add_child(k); _up.append(k)
	if _at == stage: return
	_at = stage; if _works: _works.queue_free(); _rise.queue_free()
	_works = null; _rise = null; _cuts = []; if not now: _shown = 0.0
	if done(): return
	_works = Mats.node("temple_works%d" % (stage + 1)); add_child(_works); _rise = _half("temple%d" % (stage + 1)); add_child(_rise); _put()
## The stage at work as high as it is now.
func _put() -> void: if _rise: _works.visible = share() > 0.0; _rise.visible = _shown > 0.001; _cut()
## The whole site went, or the world has none.
func _gone() -> void:
	if not visible: return
	visible = false; for k in _up + [_works, _rise]: if k: k.queue_free()
	_up = []; _works = null; _rise = null; _cuts = []; _at = -1; _shown = 0.0
## A stage that leaves out what is above a height, `_cut`. Only the shader of plain surfaces can: leaves, flames and the like are there once it stands.
func _half(n: String) -> Node3D:
	var k := Mats.node(n); var l := {}; _span = Vector2(INF, -INF); _cuts = []
	for m: MeshInstance3D in k.get_children():
		var box: AABB = m.transform * m.mesh.get_aabb(); _span = Vector2(minf(_span.x, maxf(box.position.y, -0.2)), maxf(_span.y, box.end.y))
		for i in m.mesh.get_surface_count():
			var of: ShaderMaterial = m.mesh.surface_get_material(i); var key := [of, m.position.y]
			if not l.has(key): var c: ShaderMaterial = of.duplicate(); var plain: bool = of.shader.resource_path.ends_with("/surf.gdshader"); c.shader = load("res://shaders/surf_cut.gdshader"); c.set_shader_parameter("cut_hi", Vector3.ONE * 1e4); c.set_shader_parameter("cut_lo", Vector3.ONE * -1e4); l[key] = c; if plain: _cuts.append([c, m.position.y])
			m.set_surface_override_material(i, l[key])
	return k
func _high(k: float) -> float: return lerpf(_span.x, _span.y, k)
func _cut() -> void: var y := _high(_shown); for q in _cuts: q[0].set_shader_parameter("cut_lo", Vector3(-1e4, y - q[1], -1e4))
## What the rays have to see of it. They know no surface with a piece left out, so the stage at work throws only the shadow of its scaffolding.
func bodies() -> Array:
	var r := []; if not visible: return r
	for i in _up.size(): r.append(["temple%d" % (i + 1), _up[i]])
	if _works and _works.visible: r.append(["temple_works%d" % (_at + 1), _works])
	return r

# ---------------------------------------------------------------- what of it is firm
## One shape for the whole site, made of the same triangles. That takes a while, so all of it happens beside the game: the triangles are put together by a worker, the
## shape is made on a thread of the native side, and until it is there the old one holds.
var _task := -1; var _out := []; var _making := false; var _firm := []; var _then := []   ## _firm: stages that stand, quarters of the next, its scaffolding: what the shape has now, [] before there is any. _then: what the one being made will have
func _mould(now := false) -> void:
	var to := [_up.size(), floori(_shown * STEPS), _works != null and _works.visible]
	if _task < 0 and not _making and to != _firm and visible and _tri.has("temple"):
		_then = to; _out = []; var l := ["temple"] + range(1, to[0] + 1).map(func(i): return "temple%d" % i); if to[2]: l.append("temple_works%d" % (_at + 1))
		var some: PackedVector3Array = _tri["temple%d" % (_at + 1)] if to[1] else PackedVector3Array(); _task = WorkerThreadPool.add_task(_mix.bind(l.map(func(n): return _tri[n]), some, _high(float(to[1]) / STEPS), _out))
	if _task >= 0 and (now or WorkerThreadPool.is_task_completed(_task)): WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _making = true; w.solid.begin("temple", Data.BUILDINGS.temple.size, _out[0]); _out = []
	if _making and w.solid.made(now): _making = false; _firm = _then; _stand()
## The building stands there with its new shape. Whoever stood on the ground where a floor is now stands on that. If there is no room they walk out, see `Solid`.
func _stand() -> void:
	var b := site(); if b == null: return
	var p := w.player; var there: bool = Rect2i(b.pos, Vector2i.ONE * b.size).has_point(Factory.tile(p.pos)) and p.legs() and p.on == 0 and p.feet.loose == 0 and not w.solid.caught(p.pos, Solid.STEP)
	b.data.firm = w.solid.put(b.id, b.type, b.pos, b.size, b.data.xf); if not there or not w.solid.caught(p.pos, Solid.STEP): return
	for i in range(1, 13): var q := p.pos + Vector3.UP * i * 0.25; if not w.solid.caught(q, Solid.STEP) and w.solid.ground(q, Solid.STEP).y == 0.0 and w.solid.head(q) > q.y + Solid.TALL: p.hop(q); return
## On a worker: all of these, and of `some` what is below a height, closed there.
static func _mix(all: Array, some: PackedVector3Array, high: float, out: Array) -> void:
	var r := PackedVector3Array(); for l in all: r.append_array(l)
	if some: r.append_array(below(some, high))
	out.append(r)
## Triangles cut off above a height, and a lid on whatever they enclose there, or one could fall into walls. What is inside is counted: above it more of them look up than down.
static func below(t: PackedVector3Array, high: float) -> PackedVector3Array:
	var r := PackedVector3Array(); var n := int(Data.BUILDINGS.temple.size * Data.TILE / GRID); var half := n * GRID * 0.5; var count := PackedInt32Array(); count.resize(n * n)
	for i in range(0, t.size(), 3):
		var a := t[i]; var b := t[i + 1]; var c := t[i + 2]; var most := maxf(a.y, maxf(b.y, c.y)); if most <= high: r.append(a); r.append(b); r.append(c); continue
		if minf(a.y, minf(b.y, c.y)) < high:
			var l := PackedVector3Array()
			for k in 3: var p := t[i + k]; var q := t[i + (k + 1) % 3]; if p.y <= high: l.append(p); if (p.y <= high) != (q.y <= high): l.append(p.lerp(q, (high - p.y) / (q.y - p.y)))
			for k in range(1, l.size() - 1): r.append(l[0]); r.append(l[k]); r.append(l[k + 1])
		var up := (c.z - a.z) * (b.x - a.x) - (c.x - a.x) * (b.z - a.z); if absf(up) < 1e-6: continue   # twice its size from above, more than 0 when it looks up: corners go clockwise
		var x1 := mini(n - 1, floori((maxf(a.x, maxf(b.x, c.x)) + half) / GRID - 0.5)); var z1 := mini(n - 1, floori((maxf(a.z, maxf(b.z, c.z)) + half) / GRID - 0.5))
		for z in range(maxi(0, ceili((minf(a.z, minf(b.z, c.z)) + half) / GRID - 0.5)), z1 + 1): for x in range(maxi(0, ceili((minf(a.x, minf(b.x, c.x)) + half) / GRID - 0.5)), x1 + 1):
			var q := Vector2((x + 0.5) * GRID - half, (z + 0.5) * GRID - half)
			var u := ((q.y - a.z) * (b.x - a.x) - (q.x - a.x) * (b.z - a.z)) / up; var v := ((c.z - a.z) * (q.x - a.x) - (c.x - a.x) * (q.y - a.z)) / up   # how much of c and b
			if u >= 0.0 and v >= 0.0 and u + v < 1.0 and a.y + (c.y - a.y) * u + (b.y - a.y) * v > high: count[z * n + x] += 1 if up > 0.0 else -1
	for z in n:
		var x := 0; while x < n:
			if count[z * n + x] <= 0: x += 1; continue
			var from := x; while x < n and count[z * n + x] > 0: x += 1
			var o := Vector3(from * GRID - half, high, z * GRID - half); var e := Vector3(x * GRID - half, high, (z + 1) * GRID - half); r.append_array([o, Vector3(e.x, high, o.z), e, o, e, Vector3(o.x, high, e.z)])
	return r

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	clock += dt; _lay(); if visible: _grow(dt)
	for q in _brief: q[1] -= 1; if q[1] < 0: q[0].queue_free()
	_brief = _brief.filter(func(q): return q[1] >= 0)
	_mould(); if visible: _burn(dt)
	if _joy: _rejoice(dt)
func _grow(dt: float) -> void:
	if _rise == null or _at != stage: return
	var to := share() * OPEN; var was := _shown; _shown = move_toward(lerpf(_shown, to, 1.0 - exp(-dt * 0.6)), to, dt * 0.004); if _works.visible != (to > 0.0) or _shown != was: _put()
	if _shown == was: return
	_dust -= dt; if _dust > 0.0 or to - _shown < 0.002: return
	_dust = 0.35; var at := _some("temple%d" % (_at + 1), _high(_shown)); if at.is_finite(): w.fx.burst("land", at)
## A place on that model, near a height if there is one: for dust.
func _some(n: String, high := NAN) -> Vector3:
	var t: PackedVector3Array = _tri.get(n, PackedVector3Array()); if t.is_empty(): return Vector3.INF
	var best := t[randi() % t.size()]; if not is_nan(high): for i in 12: var q := t[randi() % t.size()]; if absf(q.y - high) < absf(best.y - high): best = q
	return global_transform * best
## A stage stands: its scaffolding falls in dust, light and blossoms go up from it, and one hears it in half the garden.
func _rejoice(dt: float) -> void:
	var b := site(); if b == null: _joy = []; return
	var t: float = _joy[0]; _joy[0] += dt; var o: Vector3 = b.data.xf.origin; var n := "temple%d" % _joy[1]; var last: bool = _joy[1] == LAST
	if t == 0.0:
		Sfx.play("ripe", o + Vector3.UP * 4.0); Sfx.play("build", o, 1.4); w.shake(0.5 * (1.0 - clampf(w.cam_pos().distance_to(o) / 90.0, 0.0, 1.0)))
		for q in [[4.0, 60.0], [14.0, 45.0]]: w.fx.flash(o + Vector3.UP * q[0], Color(1.0, 0.84, 0.52), 14.0 if last else 9.0, q[1], 2.8)
	while _joy[2] < (24 if last else 14) and _joy[2] * 0.09 <= t:
		var at := _some(n); if at.is_finite(): w.fx.burst(["land", "soul", "land", "petals"][_joy[2] % 4], at)
		_joy[2] += 1
	if last and t < 0.6 and t + dt >= 0.6: w.fx.burst("bloom", o + Vector3.UP * Mats.model(n)[0].mesh.get_aabb().end.y)
	if t > 4.0: _joy = []
## The nearest lamps burn by night. One goes out before it burns elsewhere.
func _burn(dt: float) -> void:
	var c := to_local(w.cam_pos()); var dark: float = w.sky.dark if c.length() < FAR else 0.0; _look -= dt
	if _look <= 0.0:
		_look = 0.5; var l := WICKS.filter(func(q): return q[0] <= _up.size()); l.sort_custom(func(x, y): return x[1].distance_squared_to(c) < y[1].distance_squared_to(c)); _wants = l.slice(0, LAMPS).map(func(q): return q[1])
	var free := _wants.duplicate(); for l in _lamps: free.erase(l.position)
	for l in _lamps:
		var on_: bool = l.position in _wants; if not on_ and l.light_energy < 0.01 and free: l.position = free.pop_back()
		l.light_energy = move_toward(l.light_energy, SHINE * dark if on_ else 0.0, dt * 1.5); l.visible = l.light_energy > 0.005
var _wants := []

# ---------------------------------------------------------------- the plans
func aim(o: Vector3, d: Vector3) -> Dictionary:
	var p := w.player; var b := site(); if b == null or p.on or not p.hands(): return {}
	var at := Temple.desk(b); if p.p2().distance_to(at) > T.reach or d.dot((Vector3(at.x, b.data.xf.origin.y + 1.1, at.y) - o).normalized()) < 0.8: return {}
	return {use = "plans", text = "Read the plans"}
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "plans": return false
	w.hud.open(id); return true
func word(b: Factory.B) -> String: return "%s  %d%%" % [T.stages[stage].name, floori(share() * 100.0)] if b.id == _id and not done() else ""
func rehearse(yes: bool) -> void: page_.rehearse(yes)
func draw_page(c: Control) -> void: page_.draw(c)
func page_size() -> Vector2: return page_.size()
