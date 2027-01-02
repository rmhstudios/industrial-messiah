extends Feature
## Those who kneel before a raid with a ring of light about them, and the sword of light that falls on an enemy. The rules are in scripts/sim/parts/prayer.gd.

const PART := preload("res://scripts/sim/parts/prayer.gd")
const Y := Data.PRAYER; const W := Data.SWORD
const SWORDS := 6; const RINGS := 4   ## as many at once as are drawn
const TALL := 9.0                     ## metres of the sword
const FROM := 36.0                    ## how far above the ground it is seen first
const STAYS := 0.45; const GOES := 0.75
const GROUP := 7.0                    ## metres between two who kneel within one ring
var open := 0.0; var knees := {}; var who: Array = []; var gift: Array = []; var ready_in := 0.0
var _blades: Array[Node3D] = []; var _rings: Array[Node3D] = []
var _fall: Array[Dictionary] = []     ## {id, at, t, hit, yaw, mine}
var _mine := 0.0; var _told := false; var _t := 0.0; var _sung := 0; var _groups: Array[Dictionary] = []

func _ready() -> void:
	var gold := ShaderMaterial.new(); gold.shader = load("res://shaders/sword_light.gdshader"); var light := ShaderMaterial.new(); light.shader = load("res://shaders/holy_light.gdshader"); var blade := _sword(); var shaft := _flat(0, 2.6, FROM + 8.0); var rays := _flat(3, 4.6, 4.6)
	for i in SWORDS:
		var n := Node3D.new(); n.visible = false; add_child(n); _blades.append(n)
		for q: Array in [["blade", blade, gold], ["shaft", shaft, light], ["rays", rays, light], ["ring", _disc(1.0, null, Vector3.ZERO), light]]:
			var m := MeshInstance3D.new(); m.name = q[0]; m.mesh = q[1]; m.material_override = q[2].duplicate(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-9, -4, -9), Vector3(18, FROM + 20.0, 18)); n.add_child(m)
		var l := OmniLight3D.new(); l.name = "light"; l.light_color = Color(1.0, 0.86, 0.55); l.omni_range = 16.0; l.light_specular = 0.3; n.add_child(l)
	for i in RINGS:
		var n := Node3D.new(); n.visible = false; add_child(n); _rings.append(n)
		for q in ["ring", "curtain"]: var m := MeshInstance3D.new(); m.name = q; m.material_override = light.duplicate(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.mesh = _disc(1.0, null, Vector3.ZERO); n.add_child(m)
		var l := OmniLight3D.new(); l.name = "light"; l.light_color = Color(1.0, 0.84, 0.5); l.omni_range = 9.0; l.light_specular = 0.2; l.position.y = 1.6; n.add_child(l)
func warm(stand: Node3D) -> void:
	for n: Node3D in [_blades[0], _rings[0]]: var c: Node3D = n.duplicate(); c.visible = true; c.scale = Vector3.ONE * 0.04; stand.add_child(c)

# ---------------------------------------------------------------- shapes
static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, kind: int, ix: PackedInt32Array, tone := PackedColorArray()) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix
	if uv: var k := PackedVector2Array(); k.resize(v.size()); k.fill(Vector2(kind, 0)); a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = k
	if tone:
		a[Mesh.ARRAY_COLOR] = tone; var n := PackedVector3Array(); n.resize(v.size())
		for i in range(0, ix.size(), 3): var f := (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]]).normalized(); for k in 3: n[ix[i + k]] = f
		a[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
static func _flat(kind: int, wide: float, tall: float) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var low := 0.0 if kind == 0 else -tall
	for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(Vector3((q.x * 2.0 - 1.0) * wide, lerpf(tall, low, q.y), 0)); uv.append(q)
	return _mesh(v, uv, kind, [0, 1, 2, 0, 2, 3])
## A round of light on the ground, r metres wide. With a terrain it lies on it as it is there. curtain: how high it stands up at its edge, instead.
static func _disc(r: float, terrain: Variant, at: Vector3, curtain := 0.0) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var steps := 48; var rows := 2 if curtain else 7
	for j in rows: for i in steps + 1:
		var way := Vector2.from_angle(TAU * i / steps); var k := 0.86 if curtain else j / float(rows - 1); var p := way * r * k
		var y: float = (terrain.height(at.x + p.x, at.z + p.y) - at.y) if terrain else 0.0
		v.append(Vector3(p.x, y + (curtain * j if curtain else 0.07), p.y)); uv.append(Vector2(i / float(steps), 1.0 - j) if curtain else (way * k + Vector2.ONE) * 0.5)
	for j in rows - 1: for i in steps: var a := j * (steps + 1) + i; var b := a + steps + 1; ix.append_array([a, a + 1, b, a + 1, b + 1, b])
	return _mesh(v, uv, 2 if curtain else 1, ix)
## Its point is at 0 and its pommel at the top. A long blade that widens towards the point like a flame, a guard of two leaves that turn upwards, a round pommel with rays.
static func _sword() -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var tone := PackedColorArray()
	# tone: r how pale, g 0 at an outer edge to 1 on the ridge, b which half of a face it is
	var tri := func(a: Vector3, b: Vector3, c: Vector3, k: float, g: Array, side: float) -> void:
		var l := [a, b, c]
		for i in 3: ix.append(v.size()); v.append(l[i]); tone.append(Color(k, g[i], side))
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: float, e: int) -> void: var odd := float(e % 2); var h := 0.0 if e in [0, 3] else 1.0; tri.call(a, b, c, k, [odd, odd, 1.0 - odd], h); tri.call(a, c, d, k, [odd, 1.0 - odd, 1.0 - odd], h)
	var limb := func(rows: Array, k: float) -> void:   # rows: [left edge, front ridge, right edge, back ridge], four faces between two of them
		for i in rows.size() - 1: for e in 4: quad.call(rows[i][e], rows[i + 1][e], rows[i + 1][(e + 1) % 4], rows[i][(e + 1) % 4], k, e)
	var blade := []; for q: Vector3 in [Vector3(0.0, 0.0, 0.0), Vector3(0.7, 0.36, 0.07), Vector3(1.6, 0.64, 0.14), Vector3(2.3, 0.70, 0.17), Vector3(3.5, 0.55, 0.17), Vector3(4.9, 0.44, 0.17), Vector3(6.2, 0.45, 0.18), Vector3(6.75, 0.56, 0.20)]: blade.append([Vector3(-q.y, q.x, 0), Vector3(0, q.x, q.z), Vector3(q.y, q.x, 0), Vector3(0, q.x, -q.z)])
	limb.call(blade, 1.0)
	for s: float in [-1.0, 1.0]:
		var leaf := []; for i in 9:
			var u := i / 8.0; var mid := Vector2(s * (0.05 + 2.0 * u), 6.85 + 0.95 * u * u); var way := Vector2(s * 2.0, 1.9 * u).normalized(); var n := Vector2(-way.y, way.x) * s; var h := 0.05 + 0.32 * sin(PI * minf(0.35 + u * 0.65, 1.0)); var z := 0.16 * (1.0 - u) + 0.01
			var up := mid + n * h; var low := mid - n * h; leaf.append([Vector3(up.x, up.y, 0), Vector3(mid.x, mid.y, z * s), Vector3(low.x, low.y, 0), Vector3(mid.x, mid.y, -z * s)])
		limb.call(leaf, 0.35)
	var grip := []; for i in 9: var h := 6.95 + 1.15 * i / 8.0; var r := 0.17 + 0.045 * (i % 2); grip.append([Vector3(-r, h, 0), Vector3(0, h, r), Vector3(r, h, 0), Vector3(0, h, -r)])
	limb.call(grip, 0.0)
	var pommel := Vector3(0, 8.45, 0); for i in 16:
		var a := TAU * i / 16.0; var b := TAU * (i + 1) / 16.0; var ra := 0.62 if i % 2 == 0 else 0.40; var rb := 0.40 if i % 2 == 0 else 0.62
		var pa := pommel + Vector3(cos(a) * ra, sin(a) * ra, 0); var pb := pommel + Vector3(cos(b) * rb, sin(b) * rb, 0); tri.call(pommel + Vector3(0, 0, 0.17), pb, pa, 0.6, [1.0, 0.0, 0.0], float(i % 2)); tri.call(pommel - Vector3(0, 0, 0.17), pa, pb, 0.6, [1.0, 0.0, 0.0], float(i % 2))
	return _mesh(v, PackedVector2Array(), 0, ix, tone)

# ---------------------------------------------------------------- what the host says
func _name() -> String: var p: Array = w.stat(w.my_id); return p[1] if p.size() > 1 else ""
func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	open = d.get("open", 0.0); knees = d.get("knees", {}); who = d.get("who", []); gift = d.get("gift", [])
	if _mine <= 0.0: ready_in = d.get("rest", {}).get(_name(), 0.0)   # what you just did yourself is newer
	if open <= 0.0: _told = false
	elif not _told and w.player and not w.title: _told = true; if not blessed(): w.hud.toast("Kneel at home and pray before they come", "info")
func on(m: String, d: Variant) -> bool:
	match m:
		"sword": if d[2] != w.my_id: _call(d[0], d[1], false)
		"sword_no":
			ready_in = 0.0; _mine = 0.0; for f in _fall: if f.mine and f.id == d and not f.hit: _fall.erase(f); break
		"blessed":
			var p: Dictionary = w.ents.people.get(d[0], {}); if p: var at: Vector3 = w.player.pos if d[0] == w.my_id else p.pos; w.fx.flash(at + Vector3.UP * 1.4, Color(1.0, 0.85, 0.5), 5.0, 9.0, 0.7); Sfx.play("prayed", at)
			if d[0] == w.my_id: w.hud.toast("Your prayer is heard. The first sword costs nothing", "good")
		_: return false
	return true

# ---------------------------------------------------------------- for others to ask
func blessed() -> bool: return _name() in who
## The same as Prayer.might on the host.
func might() -> float: return 1.0 + Y.might + PART.more(who.size()) if blessed() else 1.0
## How many are praying where you pray, you among them. 0: you do not. For the music.
func praying() -> int: return knees.size() if _kneels() and (knees.has(w.my_id) or blessed() and not w.st.get("raid", {}).is_empty() and w.st.raid.get("state", "") == "warn") else 0
func _kneels() -> bool: return w.player != null and w.player.anim & 31 == PART.KNEEL

# ---------------------------------------------------------------- calling the sword
func _able() -> bool: var p := w.player; return p.control and w.hud.win == null and not w.title and not p.puppet and not p.idle() and not p.vehicle and not p.worm and not Data.below(p.pos.x) and SimSeats.stands(p.on, 0)
## The enemy nearest to the middle of the picture, seen, within reach. {} none.
func aimed() -> Dictionary:
	var ray := w.player.sky.ray(); var o: Vector3 = ray[0]; var d: Vector3 = ray[1]; var best := {}; var least := INF
	for e: Dictionary in w.ents.view.values():
		if e.kind != "enemy" or e.state == "seized" or not PART.foe(e.sub) or e.pos.distance_to(w.player.p2()) > W.reach: continue
		var big: bool = e.sub in Data.CAPTAINS; var at: Vector3 = w.terrain.at(e.pos) + Vector3.UP * (2.6 if big else 1.0); var far := (at - o).dot(d); if far < 0.5: continue
		var off := (at - (o + d * far)).length() / ((2.8 if big else 1.0) + far * 0.045); if off < 1.0 and off < least and _seen(o, at): least = off; best = e
	return best
func _seen(o: Vector3, at: Vector3) -> bool: var v := at - o; var far := v.length() - 0.6; return far <= 0.0 or w.feature("beckon")._blocked(o, v.normalized(), far)[0] >= far - 0.01
func _why(e: Dictionary) -> String:
	if e.is_empty(): return PART.NO_FOE
	if ready_in > 0.0: return "The sword is ready in %d s" % ceili(ready_in)
	return "" if _name() in gift else w.cant_afford(PART.lacks(w.my_stat()[3]))
func command(a: String) -> bool:
	var pad: bool = a == "remove" and Pad.on; if a != "smite" and not pad: return false
	if pad and (w.player.weapon != 1 or w.player.builder.removing or w.player.builder.build != ""): return false
	if not _able(): return a == "smite"
	var e := aimed(); if pad and e.is_empty(): return false   # nobody there: the button does what it always does
	var no := _why(e); if no: w.hud.toast(no, "bad"); Sfx.play("bad"); return true
	ready_in = PART.pause(w.st.get("players", []).size()); _mine = 1.5; gift = gift.filter(func(n): return n != _name()); _call(e.id, e.pos, true); Net.send("sword", [e.id]); return true
func tip() -> String:
	if open > 0.0 and not blessed(): return "{kneel} pray" if w.player.p2().distance_to(_home()) <= Y.near else ""
	if w.player.weapon != 1 or not _able(): return ""
	var e := aimed(); if e.is_empty(): return ""
	var cost := "free" if _name() in gift else "%d refined manna" % W.cost.refined
	return "{smite} sword of light, %s" % ("%d s" % ceili(ready_in) if ready_in > 0.0 else cost)
func _home() -> Vector2: var b := w.fac.home(); return b.center() if b else Vector2.ZERO

# ---------------------------------------------------------------- what is seen
func _call(id_: int, at: Vector2, mine: bool) -> void:
	if _fall.size() >= SWORDS: _fall.pop_front()
	var to := w.cam_pos(); _fall.append({id = id_, at = at, t = 0.0, hit = false, yaw = atan2(to.x - at.x, to.z - at.y) + 0.35, mine = mine}); Sfx.play("light_fall", w.terrain.at(at) + Vector3.UP * 6.0, 1.0 if mine else 0.8)
func step(dt: float) -> void:
	_t += dt; ready_in = maxf(0.0, ready_in - dt); _mine = maxf(0.0, _mine - dt); open = maxf(0.0, open - dt)
	for f in _fall.duplicate():
		f.t += dt
		if f.t < W.fall:
			var e: Dictionary = w.ents.view.get(f.id, {}); if e: f.at = e.pos
		elif not f.hit: f.hit = true; _strike(f)
		if f.t > W.fall + STAYS + GOES: _fall.erase(f)
	for i in SWORDS: _blades[i].visible = i < _fall.size(); if i < _fall.size(): _draw_sword(_blades[i], _fall[i])
	_pray(dt); var n := praying(); if n != _sung: _sung = n; Sfx.pray(n)   # the song, with one more voice for each friend
func _exit_tree() -> void: if _sung: Sfx.pray(0)
func _strike(f: Dictionary) -> void:
	var at: Vector3 = w.terrain.at(f.at); w.fx.flash(at + Vector3.UP * 2.0, Color(1.0, 0.9, 0.65), 12.0, 22.0, 0.45); w.fx.burst("land", at); w.fx.burst("petals", at + Vector3.UP * 0.5); w.fx.sparks(at + Vector3.UP * 0.4, 30); Sfx.play("light_strike", at)
	w.shake(0.55 * clampf(1.0 - at.distance_to(w.cam_pos()) / 60.0, 0.0, 1.0)); if f.mine: w.tempo.strike(2)
	var e: Dictionary = w.ents.view.get(f.id, {}); if e: e.flash = 1.0
func _draw_sword(n: Node3D, f: Dictionary) -> void:
	var at: Vector3 = w.terrain.at(f.at); n.position = at; var k: float = clampf(f.t / W.fall, 0.0, 1.0); var after: float = f.t - W.fall; var gone: float = clampf((after - STAYS) / GOES, 0.0, 1.0)
	var blade: MeshInstance3D = n.get_node("blade"); blade.position.y = lerpf(FROM, -0.7, pow(k, 1.7)); blade.rotation = Vector3(0.0, f.yaw, 0.0); blade.scale = Vector3(1, 1.0 + 0.35 * k * (1.0 - k) * 4.0, 1)
	_tell(blade, "gone", gone); _tell(blade, "heat", clampf(1.0 - after / 0.22, 0.0, 1.0) if after >= 0.0 else 0.0)
	_tell(n.get_node("shaft"), "shown", minf(k * 3.0, 1.0) * (1.0 - gone)); _tell(n.get_node("shaft"), "grown", lerpf(0.25, 0.8, k) + (0.5 * exp(-after * 7.0) if after >= 0.0 else 0.0))
	var rays: MeshInstance3D = n.get_node("rays"); rays.visible = after >= 0.0 and after < 0.3; rays.position.y = 1.0; _tell(rays, "shown", 1.0 - after / 0.3); _tell(rays, "grown", 0.35 + 0.75 * (1.0 - pow(1.0 - clampf(after / 0.3, 0.0, 1.0), 3.0)))
	var ring: MeshInstance3D = n.get_node("ring"); if not f.has("lies") or f.lies != (after >= 0.0): f.lies = after >= 0.0; ring.mesh = _disc(5.0 if f.lies else 2.2, w.terrain, at)
	_tell(ring, "shown", 1.0 - gone if after >= 0.0 else k); _tell(ring, "grown", clampf(after / 0.18, 0.0, 1.0) if after >= 0.0 else k)
	var l: OmniLight3D = n.get_node("light"); l.position.y = maxf(2.0, blade.position.y + 2.0); l.light_energy = (1.5 + 3.0 * k) * (1.0 - gone)
static func _tell(m: MeshInstance3D, what: String, v: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter(what, v)
## Everyone who prays, in groups: [middle, how many, how far along the furthest is, metres].
func _together() -> Array:
	var l := []
	for q: int in knees:
		if w.hidden(q) or not w.ents.people.has(q): continue
		var p: Dictionary = w.ents.people[q]; var at: Vector3 = w.player.pos if q == w.my_id else p.get("at", p.pos); var in_ := {}
		for g: Dictionary in l: if g.at.distance_to(at) < GROUP: in_ = g; break
		if in_.is_empty(): in_ = {who = [], at = at, k = 0.0}; l.append(in_)
		in_.who.append(at); in_.k = maxf(in_.k, clampf(knees[q] / Y.hold, 0.0, 1.0)); var m := Vector3.ZERO; for a: Vector3 in in_.who: m += a
		in_.at = m / in_.who.size()
	return l
func _pray(dt: float) -> void:
	for q: int in knees: knees[q] = minf(Y.hold, knees[q] + dt)
	var l := _together()
	for g in _groups: g.live = false
	for q: Dictionary in l:
		var g := {}; for o in _groups: if not o.live and o.at.distance_to(q.at) < GROUP: g = o; break
		if g.is_empty(): if _groups.size() >= RINGS: continue
		if g.is_empty(): g = {at = q.at, k = 0.0, n = 0, r = 0.0, lies = Vector3.INF, lr = 0.0}; _groups.append(g)
		g.live = true; g.n = q.who.size(); g.at = g.at.lerp(q.at, 1.0 - exp(-dt * 4.0)); var wide := 1.9; for a: Vector3 in q.who: wide = maxf(wide, a.distance_to(q.at) + 1.7)
		g.r = lerpf(g.r if g.r else wide, wide, 1.0 - exp(-dt * 3.0)); g.want = q.k
	for g in _groups.duplicate():
		g.k = move_toward(g.k, g.want if g.live else 0.0, dt * (0.6 if g.live else 0.9)); if not g.live and g.k <= 0.0: _groups.erase(g)
	for i in RINGS: _rings[i].visible = i < _groups.size(); if i < _groups.size(): _draw_ring(_rings[i], _groups[i])
func _draw_ring(n: Node3D, g: Dictionary) -> void:
	if g.lies.distance_to(g.at) > 0.12 or absf(g.lr - g.r) > 0.08 or g.get("node") != n:
		g.lies = Vector3(g.at.x, w.terrain.height(g.at.x, g.at.z), g.at.z); g.lies.y = maxf(g.lies.y, g.at.y - 0.05); g.lr = g.r; g.node = n
		n.position = g.lies; n.get_node("ring").mesh = _disc(g.r, w.terrain, g.lies); n.get_node("curtain").mesh = _disc(g.r, w.terrain, g.lies, 2.6)
	var more := minf((g.n - 1) * 0.12, 0.36); _tell(n.get_node("ring"), "shown", minf(g.k * 4.0, 1.0)); _tell(n.get_node("ring"), "grown", 0.25 + 0.8 * g.k)
	_tell(n.get_node("curtain"), "shown", clampf(g.k * 1.6 - 0.4, 0.0, 1.0) * (0.75 + more)); _tell(n.get_node("curtain"), "grown", 0.25 + 0.4 * g.k + more); n.get_node("light").light_energy = g.k * (1.2 + more * 3.0) * (1.0 + 0.06 * sin(_t * 3.0))
