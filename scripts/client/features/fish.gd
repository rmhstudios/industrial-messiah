extends Feature
## Fish as you see them, and fishing by hand. A net is thrown from close by onto as many as swim under it, a line is cast further out and pulled in when one
## bites. What you catch your own machine decides. How many there are the host knows, see scripts/sim/parts/fish.gd, where they swim native/src/fish.rs.

const F := Data.FISH
const SEEN := 70.0; const ROOM := 160      ## metres from which one sees them, and how many at most
const FLY := 0.55; const SINK := 0.5       ## seconds a net flies, and until it is gone from sight
const CAST := 0.7                          ## seconds until the cork lies on the water
const LEAP := Vector2(3.0, 8.0)            ## seconds between two that leap for no reason
const GIANT := 7.5                         ## times as long as a common one, as in native/src/fish.rs
var nat := NativeFish.new(); var low := {}   ## see Fish.low
var lines := {}                            ## peer -> [cell, where the cork lies], others' alone
var _line := {}                            ## yours: {i, cell, at, t, wait, bite: seconds it still holds on, or 0, tug: how it stands with the great fish, see Fish.tug}
var _pulls := false; var _told := 0.0; var _breach := 30.0; var _aloft := 0.0; var _bars: Control; var _force: UI.Gauge; var _strain: UI.Gauge
var _nets := []; var _leaps := []          ## in the air: [node, from, to, seconds, what happens when it falls], [node, from, to, how high, seconds, of so many, splash, how large]
var _sea := 0.0; var _look := 0.0; var _tick := 0.0; var _next := 4.0; var _out := 0.0; var _t := 0.0
var _mm: MultiMeshInstance3D; var _skin := ShaderMaterial.new(); var _cords: MultiMeshInstance3D; var _corks: MultiMeshInstance3D; var _spare_nets := []; var _spare_fish := []
var _posts: MultiMeshInstance3D; var _webs: MultiMeshInstance3D; var _due := true; var _shares := {}   ## what stands of the nets from bank to bank, and how much of a full catch each gets

func _ready() -> void:
	_sea = w.garden.level; if _sea > -90.0: nat.setup(w.terrain.nat, _sea)
	var all := AABB(Vector3(-1200, -80, -1200), Vector3(2400, 600, 2400))
	_skin.shader = load("res://shaders/fish.gdshader"); _skin.set_shader_parameter("sea", _sea); _mm = Mats.multi(Mats.model("fish")[0].mesh, ROOM); _mm.material_override = _skin; _mm.multimesh.visible_instance_count = 0
	var cord := ShaderMaterial.new(); cord.shader = load("res://shaders/cord.gdshader"); cord.set_shader_parameter("col", Mats.SLOTS.cloth[1]); cord.set_shader_parameter("thick", 0.011); _cords = Mats.multi(load(World.FEATURES.cords)._tube(cord), 8); _cords.multimesh.visible_instance_count = 0
	var ball := SphereMesh.new(); ball.radius = 0.075; ball.height = 0.13; ball.radial_segments = 12; ball.rings = 6; ball.material = Mats.slot("scarlet"); _corks = Mats.multi(ball, 8); _corks.multimesh.visible_instance_count = 0
	var pole := CylinderMesh.new(); pole.top_radius = 0.055; pole.bottom_radius = 0.07; pole.height = 1.0; pole.radial_segments = 7; pole.rings = 1; pole.material = Mats.slot("twig"); _posts = Mats.multi(pole, 32); _webs = Mats.multi(_web(), 32); w.builds.changed.connect(_built)
	for m: MultiMeshInstance3D in [_mm, _cords, _corks, _posts, _webs]: m.custom_aabb = all; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	var net := _netting(); for i in 4: var n := MeshInstance3D.new(); n.mesh = net; n.visible = false; add_child(n); _spare_nets.append(n)
	for i in 10: var n := Mats.node("fish"); n.visible = false; add_child(n); _spare_fish.append(n)
## A round throwing net, spread out, its middle a little higher than its hem.
static func _netting() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array(); var R := 6; var S := 32
	for r in R + 1: for s in S + 1: var k := float(r) / R; var d := Vector2.from_angle(s * TAU / S) * k * F.wide; v.append(Vector3(d.x, 0.45 * (1.0 - k * k), d.y)); n.append(Vector3.UP); uv.append(d); uv2.append(Vector2(k, 0))
	for r in R: for s in S: var o := r * (S + 1) + s; ix.append_array([o, o + 1, o + S + 1, o + 1, o + S + 2, o + S + 1])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/net.gdshader"); m.surface_set_material(0, mat); return m
func warm(stand: Node3D) -> void:
	for n: MeshInstance3D in [_spare_nets[0].duplicate()]: n.visible = true; n.scale = Vector3.ONE * 0.05; stand.add_child(n)
	for m: MultiMeshInstance3D in [_mm, _cords, _corks, _posts, _webs]: var n := MeshInstance3D.new(); n.mesh = m.multimesh.mesh; n.material_override = m.material_override; n.scale = Vector3.ONE * 0.05; stand.add_child(n)

# ---------------------------------------------------------------- what the host tells
func hello(d: Dictionary) -> void: low = d.get("low", {}).duplicate(); state(d)
func state(d: Dictionary) -> void: lines = d.get("lines", {}).duplicate(); lines.erase(w.my_id)
func on(m: String, d: Variant) -> bool:
	if m != "fish": return false
	if d[5] > 0.0: low[d[1]] = d[5]
	else: low.erase(d[1])
	var i := nat.find(d[1]); if i < 0: return true
	_count(i); if d[0] == w.my_id: return true
	if d[4]: _haul(i, d[2], _on(d[3]), d[0])
	else: _throw(d[0], d[3], func() -> void: nat.scare(i); _haul(i, d[2], _on(d[3]), d[0]))
	return true

# ---------------------------------------------------------------- how many
func knows() -> bool: return "fishing" in w.st.techs
func _life(i: int) -> float: return w.feature("land").nat.at(nat.at(i))
func many(i: int) -> int: return 0 if w.feature("plagues").here("blood") or w.terrain.frozen(nat.at(i)) else Fish.stay(_life(i), low.get(nat.cell(i), 0.0), Fish.sort(nat.cell(i)))
func _count(i: int) -> void: nat.fill(i, 0 if _aloft > 0.0 and NativeFish.great(nat.cell(i)) else many(i))   # in the air it casts no shape on the water
func _on(p: Vector2) -> Vector3: return Vector3(p.x, _sea, p.y)
func _room() -> int: return w.pack_max() - w.pack_load()

# ---------------------------------------------------------------- what a hand can do
func _able() -> bool: var p := w.player; return knows() and (p.hands() and p.on == 0 and not p.extra or w.feature("boats").aboard() and not p.dead) and not w.playing() and not w.feature("flood").now != Flood.NONE
## The nearest shoal to a place on the water, or -1.
func _shoal(q: Vector2) -> int:
	var best := -1; var near: float = F.near; for i in nat.near(q, F.near): var d := nat.at(i).distance_to(q); if d < near: near = d; best = i
	return best
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	if _line: return {use = "fish_pull", text = "Pull it in" if _line.bite > 0.0 else "Take in the line"}
	if _sea < -90.0 or _out > 0.0 or o.y <= _sea or dir.y > -0.02 or not _able(): return {}
	var hit := o + dir * ((o.y - _sea) / -dir.y); var q := Vector2(hit.x, hit.z); var far := q.distance_to(w.player.p2()); if far > F.line or not w.terrain.open(q.x, q.y): return {}
	var i := _shoal(q); if i < 0 or nat.away(i): return {}
	var n := many(i); if n == 0: return {text = "No fish left here", late = true} if low.has(nat.cell(i)) else {}
	if _room() <= 0: return {text = "Your pack is full", late = true}
	return {use = "fish_net", text = "Throw the net", i = i, at = q, late = true} if far <= F.net else {use = "fish_cast", text = "Cast a line", i = i, at = q, late = true}
## From a boat nobody has to take aim: it is the nearest shoal within reach.
func beside() -> Dictionary:
	if _line or _out > 0.0 or not _able(): return {}
	var q := w.player.p2(); var best := -1; var near: float = F.line
	for i in nat.near(q, F.line): var d := nat.at(i).distance_to(q); if (d < near or NativeFish.great(nat.cell(i))) and not nat.away(i) and many(i) > 0: near = d; best = i   # the great one comes last and before all
	if best < 0: return {}
	if _room() <= 0: return {text = "your pack is full"}
	return {use = "fish_net", text = "throw the net", i = best, at = nat.at(best)} if near <= F.net and not NativeFish.deep(nat.cell(best)) else {use = "fish_cast", text = "cast a line", i = best, at = nat.at(best)}
func drawn() -> bool: return not _line.is_empty()
func bites() -> bool: return drawn() and _line.bite > 0.0
func use(t: Dictionary) -> bool:
	if w.player.idle(): return false
	match t.get("use", ""):
		"fish_net": _net(t.i, t.at)
		"fish_cast": _cast(t.i, t.at)
		"fish_pull": pull()
		_: return false
	return true
func busy() -> bool: return not _line.is_empty()
func press() -> bool: pull(); return true
func release() -> void: _pulls = false
func guard(down: bool) -> bool:
	if down and _line: _take_in()
	return down

# ---------------------------------------------------------------- a net
func _net(i: int, at: Vector2) -> void:
	_out = FLY + SINK; w.player.gesture(Figures.USE); Sfx.play("cloth", w.player.pos); _throw(w.my_id, at, _fell.bind(i, at))
func _fell(i: int, at: Vector2) -> void:
	var n := mini(mini(nat.under(i, at, F.wide), F.haul), mini(many(i), _room())); nat.scare(i); _catch(i, n, at, false)
func _catch(i: int, n: int, at: Vector2, by_line: bool) -> void:
	var c := nat.cell(i); if n > 0: low[c] = low.get(c, 0.0) + n; _count(i); _haul(i, n, _on(at), w.my_id)
	w.guess.act("fish", [c, n, at, by_line])
func _throw(peer: int, at: Vector2, then: Callable) -> void:
	if _spare_nets.is_empty(): then.call(); return
	var n: MeshInstance3D = _spare_nets.pop_back(); n.visible = true; _nets.append([n, _hand(peer), _on(at), 0.0, then])
## Those that were caught fly into the hand.
func _haul(i: int, n: int, at: Vector3, peer: int) -> void:
	w.fx.burst("splash", at); Sfx.play("splash", at, 0.6)
	if NativeFish.great(nat.cell(i)):
		if n > 0: _jump(at, _hand(peer) + Vector3.UP * 0.4, 2.6, 1.3, false, GIANT); Sfx.play("splash", at, 1.4)
		return
	for k in n: _jump(at + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), _hand(peer), 0.9, 0.55 + 0.09 * k, false)
func _jump(a: Vector3, b: Vector3, high: float, t: float, falls: bool, big := 1.0) -> void:
	if _spare_fish.is_empty(): return
	var n: Node3D = _spare_fish.pop_back(); n.visible = true; _leaps.append([n, a, b, high, 0.0, t, falls, big]); _fly(_leaps[-1])
func _hand(peer: int) -> Vector3:
	var e: Dictionary = w.ents.people.get(peer, {}); return w.figs.nat.hand(e.fig).origin if e else w.player.pos + Vector3.UP

# ---------------------------------------------------------------- a line
func _cast(i: int, at: Vector2) -> void:
	_line = {i = i, cell = nat.cell(i), at = at, t = 0.0, wait = 0.0, bite = 0.0}; _rest(); w.player.gesture(Figures.USE); Sfx.play("cord_take", w.player.pos); Net.send("angle", [_line.cell, at])
func _rest() -> void: _line.bite = 0.0; var of := Fish.sort(_line.cell); var b: Vector2 = of.bite; _line.wait = CAST + randf_range(b.x, b.y) * sqrt(float(of.full) / maxf(1.0, many(_line.i)))
func _take_in() -> void: _line = {}; _pulls = false; Sfx.play("cloth", w.player.pos); Net.send("angle")
func pull() -> void:
	if _line.is_empty(): return
	if _line.has("tug"): _pulls = true; return
	if _line.bite <= 0.0: _take_in(); return
	if NativeFish.great(_line.cell): _line.tug = {force = 1.0, strain = 0.0, runs = true, left = 1.5}; _line.bite = 1.0; _pulls = true; _told = 0.0; w.player.gesture(Figures.USE); return
	w.player.gesture(Figures.USE); _catch(_line.i, mini(1, mini(many(_line.i), _room())), _line.at, true); if many(_line.i) > 0 and _room() > 0: _rest()
	else: _take_in()
func _angle(dt: float) -> void:
	if _line.is_empty(): return
	if not _able() or w.player.p2().distance_to(_line.at) > F.away or many(_line.i) == 0: _take_in(); return
	_line.t += dt; if _line.t - dt < CAST and _line.t >= CAST: w.fx.burst("drip", _on(_line.at)); Sfx.play("splash", _on(_line.at), 0.2)
	if _line.has("tug"): _tug(dt)
	elif _line.bite > 0.0:
		_line.bite -= dt; if _line.bite <= 0.0: _rest()
	elif not nat.away(_line.i):
		_line.wait -= dt; if _line.wait <= 0.0: _line.bite = F.pull; w.fx.burst("splash", _on(_line.at)); Sfx.play("splash", _on(_line.at), 0.7); Pad.buzz(0.4, 0.2, 0.25)
## The great fish is on. It pulls the cork about, and the others hear where that is.
func _tug(dt: float) -> void:
	var f: Dictionary = _line.tug; var ran: bool = f.runs; var e: Dictionary = w.feature("boats").mine(); var aboard := func(o: Dictionary) -> bool: return e and (o.get("on", 0) == e.id or o.get("vehicle", 0) == e.id)
	var how := Fish.tug(f, _pulls and not w.playing(), w.ents.people.values().filter(aboard).size(), dt); var at := nat.fish(_line.i, 0); _told -= dt; if _told <= 0.0: _told = 1.0; Net.send("angle", [_line.cell, at])
	if f.runs and not ran: w.fx.burst("splash", _on(at)); Sfx.play("splash", _on(at), 1.0); Pad.buzz(0.7, 0.4, 0.4)
	if how > 0: _catch(_line.i, mini(1, mini(many(_line.i), _room())), at, true); _take_in()
	elif how < 0: nat.scare(_line.i); w.hud.toast("The line broke", "bad"); _take_in()
func fights() -> Dictionary: return _line.get("tug", {})
## Where the fish is that draws this boat, by your line or by a friend's: a cork that has left its place is on its hook. INF: none.
func draws(boat: Vector2) -> Vector2:
	if fights(): return nat.fish(_line.i, 0)
	for k: int in lines: if NativeFish.great(lines[k][0]) and boat.distance_to(lines[k][1]) < F.away: var i := nat.find(lines[k][0]); if i >= 0 and lines[k][1].distance_to(nat.at(i)) > 0.01: return lines[k][1]
	return Vector2.INF
func _bar(name_: String, col: Color) -> UI.Gauge:
	var v := UI.v(4); var g := UI.Gauge.new(UI.Gauge.BAR, Vector2(200, 10), col); v.add_child(UI.label(name_, 14, UI.BONE, "body", 700)); v.add_child(g); _bars.add_child(v); return g
func _show_bars() -> void:
	var f := fights(); if _bars == null and f:
		var h := UI.h(20); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.hud._pin(h, 0.5, 0.74, Vector2.ZERO, Vector2.ZERO, w.hud.overlay); h.grow_horizontal = Control.GROW_DIRECTION_BOTH; _bars = h
		_force = _bar("The great fish", UI.EYES); _strain = _bar("Strain on the line", UI.BAD)
	if _bars: _bars.visible = not f.is_empty() and w.hud.win == null; if f: _force.value = f.force; _strain.value = f.strain
## Where a cork lies, thrown `t` seconds ago, pulled under while something bites.
func _cork(at: Vector2, from: Vector3, t: float, bite: float) -> Vector3:
	var to := _on(at); if t < CAST: var u := t / CAST; return from.lerp(to, u) + Vector3.UP * sin(u * PI) * 1.6
	return to + Vector3(0, 0.02 + 0.015 * sin(_t * 2.1 + at.x) - (0.09 + 0.05 * sin(_t * 31.0) if bite > 0.0 else 0.0), 0)
func _strings() -> void:
	var l := []; for k: int in lines: if w.ents.people.has(k): l.append([_hand(k), _cork(lines[k][1], Vector3.ZERO, INF, 0.0), 0.05])
	if _line: var h := _hand(w.my_id); l.append([h, _cork(nat.fish(_line.i, 0) if fights() else _line.at, h, _line.t, _line.bite), 0.05 if _line.bite <= 0.0 else 0.0])
	var n := mini(l.size(), 8); _cords.multimesh.visible_instance_count = n; _corks.multimesh.visible_instance_count = n
	for i in n:
		var a: Vector3 = l[i][0]; var b: Vector3 = l[i][1]; var d := b - a; if d.length() < 0.05: d = Vector3(0.05, 0, 0)
		_cords.multimesh.set_instance_transform(i, Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP).normalized() if absf(d.x) + absf(d.z) > 0.01 else Vector3.RIGHT), a)); _cords.multimesh.set_instance_custom_data(i, Color(l[i][2] * d.length(), 0.0, 0.0, 0.0)); _corks.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, b))

# ---------------------------------------------------------------- nets from bank to bank
## Why it takes less than it could.
func says(b: Factory.B) -> String:
	if w.feature("plagues").here("blood"): return "the fish have died"
	if Fish.iced(w.terrain, b): return "under ice"
	if not _shares.has(b.id): _shares[b.id] = Fish.share(w.terrain, b, w.fac.of("seine"))
	return "" if _shares[b.id] > 0.99 else "%d%% of a full catch: narrow water or other nets near" % roundi(_shares[b.id] * 100.0)
func _built(b: Factory.B, _there: bool) -> void: if b.type == "seine": _shares.clear(); _due = true
## Stakes across the water, and netting from one to the next.
func _stake_out() -> void:
	_due = false; var posts := []; var webs := []
	for b: Factory.B in w.fac.of("seine"):
		var q := Fish.span(w.terrain, b.pos, b.rot); if q.y == 0.0: continue
		var d := Vector2(Factory.DIRS[b.rot]); var n := maxi(1, roundi((q.y - q.x) / 4.5)); var l := []
		for i in n + 1: var p := b.center() + d * lerpf(q.x - 0.5, q.y + 0.4, float(i) / n) + d.orthogonal() * sin(i * 2.7 + b.id) * 0.18; l.append(Vector3(p.x, _sea + 0.86 + 0.07 * sin(i * 4.1), p.y)); posts.append(l[-1])
		for i in n: webs.append([l[i], l[i + 1]])
	for m: Array in [[_posts, posts.size()], [_webs, webs.size()]]: if m[0].multimesh.instance_count < m[1]: m[0].multimesh.instance_count = m[1] + 32
	_posts.multimesh.visible_instance_count = posts.size(); _webs.multimesh.visible_instance_count = webs.size()
	for i in posts.size(): var p: Vector3 = posts[i]; var deep := p.y + 0.12 - w.terrain.bed_height(p.x, p.z) + 0.4; _posts.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, deep, 1)).rotated(Vector3.RIGHT, sin(i * 1.9) * 0.04), p + Vector3(0, 0.12 - deep * 0.5, 0)))
	for i in webs.size(): var d: Vector3 = webs[i][1] - webs[i][0]; _webs.multimesh.set_instance_transform(i, Transform3D(Basis(d, Vector3.UP * 1.3, d.cross(Vector3.UP).normalized()), webs[i][0])); _webs.multimesh.set_instance_custom_data(i, Color(d.length(), 1.3, 0.0, 1.0))
## One stretch of it, 1 by 1, hung up at two corners.
static func _web() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array(); var X := 10; var Y := 4
	for y in Y + 1: for x in X + 1: var u := Vector2(float(x) / X, float(y) / Y); v.append(Vector3(u.x, -u.y - 0.16 * 4.0 * u.x * (1.0 - u.x) * (1.0 - u.y), 0.10 * sin(u.x * 9.0) * u.y)); n.append(Vector3.BACK); uv.append(u); uv2.append(Vector2(1.0 if y == 0 else 0.0, 0))
	for y in Y: for x in X: var o := y * (X + 1) + x; ix.append_array([o, o + 1, o + X + 1, o + 1, o + X + 2, o + X + 1])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/net.gdshader"); m.surface_set_material(0, mat); return m

# ---------------------------------------------------------------- each frame
func _fly(q: Array) -> void:
	var u: float = q[4] / q[5]; var at: Vector3 = q[1].lerp(q[2], u) + Vector3.UP * q[3] * 4.0 * u * (1.0 - u); var v: Vector3 = q[2] - q[1] + Vector3.UP * q[3] * 4.0 * (1.0 - 2.0 * u); var x := v.normalized(); var z := x.cross(Vector3.UP); z = z.normalized() if z.length() > 0.01 else Vector3.BACK
	q[0].transform = Transform3D(Basis(x, z.cross(x), z).rotated(x, sin(_t * 26.0 / q[7]) * 0.4 / q[7]).scaled(Vector3.ONE * (lerpf(q[7], 1.0, smoothstep(0.6, 1.0, u)) if not q[6] else q[7])), at)
func step(dt: float) -> void:
	if _sea < -90.0: return
	_t += dt; _out = maxf(0.0, _out - dt); var eye := w.cam_pos(); var p := w.player; _tick -= dt; _look -= dt
	if _tick <= 0.0: _tick = 1.0; if low and not w.resting(): Fish.heal(low, func(c: int) -> float: var i := nat.find(c); return _life(i) if i >= 0 else 0.0, 1.0)
	if _look <= 0.0:
		_look = 0.25; for i in nat.near(Vector2(eye.x, eye.z), SEEN + 10.0): _count(i)
		if not p.worm and (absf(p.vspd) > F.run if p.vehicle else p.ground_speed > F.run or p.swims): for i in nat.near(p.p2(), F.hear): nat.scare(i)
	_skin.set_shader_parameter("above", float(w.depths.under == 0.0)); _mm.visible = w.fac.water < _sea + 0.1; nat.swim(dt, eye, SEEN, ROOM, w.terrain.nat, _mm.multimesh.get_rid())
	_next -= dt; if _next <= 0.0 and _mm.visible: _next = randf_range(LEAP.x, LEAP.y); _play(Vector2(eye.x, eye.z))
	for q: Array in _nets.duplicate():
		var was: float = q[3]; q[3] += dt; var u := minf(q[3] / FLY, 1.0); var n: Node3D = q[0]; n.position = q[1].lerp(q[2], u) + Vector3.UP * (sin(u * PI) * 1.3 - maxf(0.0, q[3] - FLY) * 1.2); n.basis = Basis(Vector3.UP, u * 2.5).scaled(Vector3(1, 1, 1) * lerpf(0.15, 1.0, smoothstep(0.0, 0.85, u)))
		if was < FLY and q[3] >= FLY: q[4].call()
		if q[3] > FLY + SINK: n.visible = false; _spare_nets.append(n); _nets.erase(q)
	for q: Array in _leaps.duplicate():
		q[4] += dt; if q[4] < q[5]: _fly(q); continue
		q[0].visible = false; _spare_fish.append(q[0]); _leaps.erase(q); if q[6]: w.fx.burst("splash", q[2]); Sfx.play("splash", q[2], 0.35)
	_angle(dt); _strings(); _show_bars(); _rise(dt); if _due: _stake_out()
## One leaps out of the water somewhere near, so that whoever goes by sees where they are.
func _play(eye: Vector2) -> void:
	var l := Array(nat.near(eye, SEEN)).filter(func(school): return nat.count(school) > 1 and not nat.away(school)); if l.is_empty(): return
	var i: int = l.pick_random(); var a := _on(nat.fish(i, randi() % nat.count(i))); var b := a + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 0.9; if not w.terrain.open(b.x, b.z): return
	w.fx.burst("drip", a); _jump(a, b, 0.7, 0.75, true)
## The great fish leaps now and then, so that one finds the water it lives in.
func _rise(dt: float) -> void:
	if _aloft > 0.0: _aloft -= dt; if _aloft <= 0.0: _count(nat.len() - 1)
	_breach -= dt; if _breach > 0.0 or not _mm.visible: return
	_breach = randf_range(F.great.leap.x, F.great.leap.y); var i := nat.len() - 1; if i < 0 or not NativeFish.great(nat.cell(i)) or nat.away(i) or many(i) == 0 or fights(): return
	var eye := w.cam_pos(); if nat.at(i).distance_to(Vector2(eye.x, eye.z)) > F.great.heard: return
	var a := _on(nat.fish(i, 0)); var off: Vector2 = (nat.at(i) - Vector2(eye.x, eye.z)).orthogonal().normalized() * 5.0 * [-1.0, 1.0].pick_random(); var b := a + Vector3(off.x, 0, off.y); _aloft = 1.5; _count(i); w.fx.burst("splash", a); Sfx.play("splash", a, 1.5); _jump(a, b, 2.4, 1.5, true, GIANT)
