extends Feature
## Ground that is held, as it is seen: the banner of every place, the tents of squatters, how it all comes down, the holding of {use} at the banner,
## what fallen enemies leave in the grass, and the maps. The rules and the places are in `Strongholds`, so what stands in a camp is never sent.
## Of a house's stronghold and of a keep only the banner is drawn here: the rest is another feature's.

const H := Data.HELD
const MODELS := ["shard", "shroud", "quill", "ember", "seal"]   ## of spoils, by their number in `Strongholds.LEFT`
const FAR_FROM := 280.0  ## metres at which the plainer model takes over
const PLAIN := ["banner", "tent_big", "tent_small", "stakes"]   ## those that have one
const QUIET := 17.0; const ROUSED := 6.0   ## a raider so near a banner who stands about has seen nobody, unless one of them stirred in the last seconds
const FALL := 1.6   ## seconds in which a camp comes down

var rows := {}      ## id -> [id, x, z, house, kind, living, broken], as the host says it
var camps := {}     ## id -> what stands there, see `_pitch`
var left := {}      ## id of spoil -> [number, place]
var _took := {}     ## id of spoil -> seconds in which the host has to take it away, or it lies there after all
var _many: Array = []; var _glow: Array = []   ## for each of the five: its models, and the light under them
var _seen := {}     ## camps you have been near: the map says how many they are
var _awake := {}    ## id -> seconds for which its garrison still counts as roused
var _cloth := {}    ## "slot/house/anim" and "model/part/house" -> material and mesh, made once
var _hold := -1; var _t := 0.0; var _ring: UI.Ring; var _look := 0.0; var _time := 0.0

func _ready() -> void:
	for i in MODELS.size():
		var l := []; for p: Dictionary in Mats.model("camps/" + MODELS[i]): var m := Mats.multi(p.mesh, H.most, false); m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(m); l.append([m.multimesh, p.xf])
		_many.append(l); var g := Mats.multi(_halo((Data.ITEMS[Strongholds.LEFT[i]].color as Color)), H.most, false); g.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g); _glow.append(g.multimesh)
## A soft round light on the ground, in the colour of what lies on it.
static func _halo(c: Color) -> PlaneMesh:
	var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); var t := GradientTexture2D.new(); t.gradient = g; t.width = 48; t.height = 48; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_texture = t; m.albedo_color = Color(c.lightened(0.15), 0.75)
	var p := PlaneMesh.new(); p.size = Vector2(1.5, 1.5); p.material = m; return p

# ---------------------------------------------------------------- what the host says
func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	var now := {}
	for q: Array in d.get("at", []): now[q[0]] = q
	for camp_id: int in camps.keys(): if not now.has(camp_id): _strike(camp_id)
	for camp_id: int in now:
		var q: Array = now[camp_id]; if camps.has(camp_id) and camps[camp_id].house != q[3]: _strike(camp_id)
		if not camps.has(camp_id): _pitch(q)
		var c: Dictionary = camps[camp_id]; c.live = q[5]
		if bool(q[6]) != c.broken: _turn(c, bool(q[6]))
	rows = now
	var had := left; left = {}; var s: PackedInt32Array = d.get("spoils", PackedInt32Array())
	for i in range(0, s.size(), 4): left[s[i]] = had.get(s[i], [s[i + 1], Vector2(s[i + 2], s[i + 3]) * 0.1])
	for camp_id: int in _took.keys(): if not left.has(camp_id): _took.erase(camp_id)

## The part has said that a banner was cut: the good moment.
func fell(camp_id: int) -> void:
	var c: Dictionary = camps.get(camp_id, {}); if c.is_empty(): return
	if not c.broken: _turn(c, true)
	c.fall = 0.0; var at: Vector3 = c.at; w.fx.burst("petals", at + Vector3.UP * 2.0); w.fx.burst("land", at); w.fx.flash(at + Vector3.UP * 3.0, Color(1.0, 0.86, 0.55), 6.0, 18.0, 1.2); Sfx.play("cloth", at, 2.0, 0.6); Sfx.play("horn", null, 0.7, 1.15)
	for m: Array in c.things: if m[0].begins_with("tent"): w.fx.burst("land", (m[1] as Transform3D).origin)

# ---------------------------------------------------------------- what stands there
func _pitch(q: Array) -> void:
	var camp_id: int = q[0]; var list := Strongholds.camp(w.terrain, camp_id); if list.is_empty(): return
	var c := {id = camp_id, house = q[3], kind = q[4], live = q[5], solid = [], broken = false, fall = FALL, things = [], node = Node3D.new(), bare = [], fire = [], light = null}
	c.at = w.terrain.at(list[0][1]); add_child(c.node)
	for m: Array in list:
		if c.kind != Strongholds.SQUATTERS and m[0] != "banner": continue
		var x := Transform3D(Basis(Vector3.UP, m[2]), w.terrain.at(m[1])); c.things.append([m[0], x, _make(c.node, m[0], c.house), m[1]])
	var cut := _make(c.node, "banner_cut", c.house); c.things.append(["banner_cut", c.things[0][1], cut, list[0][1]])
	if c.kind == Strongholds.SQUATTERS: _light(c)
	camps[camp_id] = c; _place(c); _bar(c)
## The models of one thing, near and far: [[instance, place within the model], ...]. Cloth of the slot `house` takes the colour of whoever holds it.
func _make(parent: Node3D, n: String, house: int) -> Array:
	var r := []; var far := n in PLAIN
	for lod in (2 if far else 1):
		for p: Dictionary in Mats.model("camps/" + n + ("_far" if lod else "")):
			var m := Mats.multi(_dyed(n, p, house, lod), 1, false); var i: MultiMeshInstance3D = m
			Levels.between(i, FAR_FROM if lod else 0.0, 0.0 if lod or (not far and n != "banner_cut") else FAR_FROM if far else 600.0)
			parent.add_child(m); r.append([m, p.xf])
	return r
func _dyed(n: String, p: Dictionary, house: int, lod: int) -> Mesh:
	var key := "%s/%d/%s/%d" % [n, lod, p.name, house]; if _cloth.has(key): return _cloth[key]
	var mesh: Mesh = (p.mesh as Mesh).duplicate(); var anim := 25 if n == "banner" and p.name == "cloth" else 0
	for i in mesh.get_surface_count():
		var slot := Mats.kind(mesh.surface_get_material(i)); if slot != "house" and not anim: continue
		var mk := "%s/%d/%d" % [slot, house, anim]
		if not _cloth.has(mk):
			var mat := Mats.slot(slot, anim); if slot == "house": mat = mat.duplicate(); Hues.dye(mat, house, 0.12)
			_cloth[mk] = mat
		mesh.surface_set_material(i, _cloth[mk])
	_cloth[key] = mesh; return mesh
## The fire of a camp: flames, a column of smoke that is seen from the field, and light on the tents at night.
func _light(c: Dictionary) -> void:
	var at: Vector3 = c.things[1][1].origin
	var f := w.fx.emitter("spice", 22, w.fx.proc(0.7, 0.17, Vector2(0.5, 1.3), Vector3.UP, 12.0, Vector3(0.14, 0.03, 0.14), Vector3(0, 1.1, 0), 1.0), 0.7); f.position = at + Vector3.UP * 0.25; f.material_override = _flame(); c.node.add_child(f)
	var s := w.fx.emitter("soft", 24, w.fx.proc(6.0, 0.55, Vector2(1.1, 1.6), Vector3.UP, 6.0, Vector3(0.1, 0.1, 0.1), Vector3(0.14, 0.12, 0.06), 2.6, 0.5), 6.0); s.position = at + Vector3.UP * 1.6; s.preprocess = 6.0; s.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(20, 18, 16)); s.material_override = _smoke(); c.node.add_child(s)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.64, 0.32); l.omni_range = 11.0; l.omni_attenuation = 1.1; l.light_specular = 0.2; l.position = at + Vector3.UP * 0.9; l.visible = false; l.distance_fade_enabled = true; l.distance_fade_begin = 160.0; c.node.add_child(l)
	c.fire = [f, s]; c.light = l
## Plum grey, thick enough to stand against a bright sky.
var _sm: StandardMaterial3D
func _smoke() -> StandardMaterial3D:
	if _sm == null: _sm = _flame().duplicate(); _sm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX; _sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _sm.albedo_color = Color(0.48, 0.34, 0.52, 0.55)
	return _sm
## Tongues of gold and coral that add to what is behind them.
var _fm: StandardMaterial3D
func _flame() -> StandardMaterial3D:
	if _fm: return _fm
	var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); var t := GradientTexture2D.new(); t.gradient = g; t.width = 32; t.height = 32; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	_fm = StandardMaterial3D.new(); _fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; _fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; _fm.billboard_keep_scale = true; _fm.albedo_texture = t; _fm.albedo_color = Color(2.6, 1.05, 0.32); _fm.vertex_color_use_as_albedo = true; return _fm
## Nobody builds there while the banner stands. The ghost turns red and says whose ground it is, see `Factory._barred`.
func _bar(c: Dictionary) -> void:
	w.fac.keep_out.erase(c.bare); c.bare = []
	if not c.broken: c.bare = Strongholds.bar(c.kind, c.house, c.things[0][3]); w.fac.keep_out.append(c.bare)
func _turn(c: Dictionary, broken: bool) -> void:
	c.broken = broken; c.fall = FALL; _bar(c); _place(c); if broken: _soften(c)
func _strike(camp_id: int) -> void:
	var c: Dictionary = camps[camp_id]; w.fac.keep_out.erase(c.bare); _soften(c); c.node.queue_free(); camps.erase(camp_id)
## Where everything is now: upright, coming down (c.fall < FALL), or down.
func _place(c: Dictionary) -> void:
	var k: float = clampf(c.fall / FALL, 0.0, 1.0); var down: float = k * k if c.broken else 0.0; var cut: bool = c.broken and k >= 0.6
	for m: Array in c.things:
		var x: Transform3D = m[1]; var lit := true
		match m[0]:
			"banner": lit = not cut; if c.broken: x.basis = x.basis * Basis(Vector3.BACK, -1.35 * minf(1.0, pow(k / 0.6, 2.0)))
			"banner_cut": lit = cut
			"tent_big", "tent_small": x.basis = x.basis * Basis.from_scale(Vector3(1.0 + 0.08 * down, 1.0 - 0.76 * down, 1.0 + 0.08 * down))
			"stakes": x.basis = x.basis * Basis(Vector3.RIGHT, -1.25 * down)
			"rack": x.basis = x.basis * Basis(Vector3.RIGHT, 1.35 * down)
			"bales": lit = down < 0.5   # what was taken is home again
		for i: Array in m[2]: i[0].multimesh.visible_instance_count = 1 if lit else 0; if lit: i[0].multimesh.set_instance_transform(0, x * (i[1] as Transform3D))
	for e: GPUParticles3D in c.fire: e.emitting = not c.broken

# ---------------------------------------------------------------- solid, as buildings are
const FIRM := {tent_big = 4, tent_small = 3, stakes = 3, rack = 2, bales = 2}   ## what the camera and the legs meet by its own triangles, and tiles it takes
var _shaped: NativeSolid   ## the one that has the shapes: every world has its own
## A tent stands before the camera as a building does: it goes into the same `NativeSolid`, under ids that no building has.
func _harden(c: Dictionary) -> void:
	var solid: NativeSolid = w.player.solid
	if _shaped != solid:
		_shaped = solid
		for n: String in FIRM:
			var t := PackedVector3Array()
			for p: Dictionary in Mats.model("camps/" + n):
				for i in p.mesh.get_surface_count():
					var a: Array = p.mesh.surface_get_arrays(i); var at: PackedVector3Array = p.xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(at.size()))
					for j in ix: t.append(at[j])
			solid.shape("camp/" + n, FIRM[n], t)
	for i in c.things.size():
		var m: Array = c.things[i]; if not FIRM.has(m[0]): continue
		var key: int = -1 - (c.id * 64 + i); var size: int = FIRM[m[0]]
		if solid.put(key, "camp/" + m[0], Vector2i(((m[3] as Vector2) / Data.TILE - Vector2.ONE * size * 0.5).round()), size, m[1]): c.solid.append(key)
func _soften(c: Dictionary) -> void:
	for key: int in c.solid: w.player.solid.drop_it(key)
	c.solid.clear()

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	_time += dt; var p := w.player; var me := p.p2()
	for c: Dictionary in camps.values():
		if c.fall < FALL: c.fall += dt; _place(c)
		if not c.broken and c.solid.is_empty() and c.kind == Strongholds.SQUATTERS: _harden(c)
		if c.light: var dark: float = 0.0 if c.broken else w.sky.dark; c.light.visible = dark > 0.02; c.light.light_energy = dark * (1.7 + 0.25 * sin(_time * 11.0 + c.at.x) + 0.15 * sin(_time * 23.0))
	_look -= dt
	if _look <= 0.0: _look = 0.2; _watch()
	_holding(dt); _spoils(dt, me)
## Who is roused. A client is not told who has seen whom, so it goes by what they do: a garrison that stands about has seen nobody.
func _watch() -> void:
	for camp_id: int in _awake: _awake[camp_id] = maxf(0.0, _awake[camp_id] - 0.2)
	for camp_id: int in camps: var c: Dictionary = camps[camp_id]; if Vector2(c.at.x, c.at.z).distance_to(w.player.p2()) < 100.0: _seen[camp_id] = true
	for e: Dictionary in w.ents.view.values():
		if e.kind != "enemy": continue
		var camp_id := _camp_of(e.pos); if camp_id >= 0 and (e.spd > 1.0 or e.state not in ["walk", "idle", ""]): _awake[camp_id] = ROUSED
func _camp_of(p: Vector2) -> int:
	for camp_id: int in camps: var c: Dictionary = camps[camp_id]; if not c.broken and p.distance_to(Vector2(c.at.x, c.at.z)) < QUIET: return camp_id
	return -1
## One that no arrow, music or waiting toast may make anything of: it sits in its camp and has seen nobody.
func hides(e: Dictionary) -> bool:
	if e.kind != "enemy" or camps.is_empty() or e.spd > 1.0: return false
	var camp_id := _camp_of(e.pos); return camp_id >= 0 and _awake.get(camp_id, 0.0) <= 0.0

# ---------------------------------------------------------------- the banner
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	if w.player.on or w.player.vehicle or w.player.worm: return {}
	for camp_id: int in camps:
		var c: Dictionary = camps[camp_id]; if c.broken or w.player.p2().distance_to(Vector2(c.at.x, c.at.z)) > H.reach: continue
		if dir.dot((c.at + Vector3.UP * 1.6 - o).normalized()) < 0.55: continue
		if c.live > 0: return {use = "", text = "%d still hold%s it" % [c.live, "s" if c.live == 1 else ""]}
		return {use = "banner", id = camp_id, text = "Hold to cut down the banner"}
	return {}
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "banner": return false
	_hold = t.id; _t = 0.0; return true
func released(_a: String) -> void: _hold = -1; if _ring: _ring.visible = false
func _holding(dt: float) -> void:
	if _hold < 0: return
	var c: Dictionary = camps.get(_hold, {})
	if c.is_empty() or c.broken or c.live > 0 or w.player.dead or w.player.p2().distance_to(Vector2(c.at.x, c.at.z)) > H.reach + 0.3: released("use"); return
	_t += dt; var r := _the_ring(); r.visible = true; r.position = w.hud.overlay.size * 0.5 + Vector2(-32, 26); r.value = _t / H.hold; r.shown = r.value; r.queue_redraw()
	if _t >= H.hold: Net.send("banner", [_hold]); w.player.gesture(Figures.USE); released("use")
func _the_ring() -> UI.Ring:
	if _ring == null: _ring = UI.Ring.new(64); _ring.color = UI.SPICE; _ring.visible = false; _ring.size = Vector2(64, 64); w.hud.overlay.add_child(_ring)
	return _ring

# ---------------------------------------------------------------- spoils
func _spoils(dt: float, me: Vector2) -> void:
	var p := w.player; var walks: bool = not p.dead and p.vehicle == 0 and p.worm == 0 and p.on == 0; var n := [0, 0, 0, 0, 0]
	for camp_id: int in left:
		var q: Array = left[camp_id]; var at: Vector2 = q[1]; var k: int = q[0]
		if _took.has(camp_id): _took[camp_id] -= dt; if _took[camp_id] > -1.0: continue
		if walks and me.distance_to(at) < H.pick and not _took.has(camp_id):
			var y := w.terrain.height(at.x, at.y); _took[camp_id] = 1.5; Sfx.play("silver", Vector3(at.x, y + 0.5, at.y), 1.0, 1.25); w.fx.sparks(Vector3(at.x, y + 0.4, at.y), 8); w.hud.toast(Data.ITEMS[Strongholds.LEFT[k]].name, "good"); continue
		var ground := w.terrain.height(at.x, at.y); var x := Transform3D(Basis(Vector3.UP, camp_id * 2.4 + _time * 0.5), Vector3(at.x, ground + 0.09 + 0.035 * sin(_time * 1.8 + camp_id), at.y))
		for q2: Array in _many[k]: q2[0].set_instance_transform(n[k], x * (q2[1] as Transform3D))
		_glow[k].set_instance_transform(n[k], Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + 0.1 * sin(_time * 2.3 + camp_id))), Vector3(at.x, ground + 0.07, at.y))); n[k] += 1
	for k in 5: _glow[k].visible_instance_count = n[k]; for q2: Array in _many[k]: q2[0].visible_instance_count = n[k]

# ---------------------------------------------------------------- walked around
func round(p: Vector2, r: float) -> Vector2:
	for c: Dictionary in camps.values():
		if c.broken or p.distance_squared_to(Vector2(c.at.x, c.at.z)) > 280.0: continue
		for i in 2: for m: Array in c.things:
			for q: Vector3 in Strongholds.ROUND.get(m[0], []):
				var o: Vector3 = (m[1] as Transform3D) * Vector3(q.x, 0, q.y); var d := p - Vector2(o.x, o.z); var n := d.length(); if n < q.z + r: p = Vector2(o.x, o.z) + (d / n if n > 0.01 else Vector2.RIGHT) * (q.z + r)
	return p

# ---------------------------------------------------------------- where they are
## [place, a word] of the nearest banner of that kind that stands, for the guide. []: none.
func nearest(kind: int) -> Array:
	var best := []; var far := INF
	for c: Dictionary in camps.values():
		var at := Vector2(c.at.x, c.at.z); var d := at.distance_to(w.player.p2())
		if not c.broken and c.kind == kind and d < far: far = d; best = [at, "Squatters" if kind == Strongholds.SQUATTERS else Data.HOUSES[c.house].name]
	return best
func map(canvas: Control, to: Callable) -> void:
	for c: Dictionary in camps.values():
		var q: Vector2 = to.call(Vector2(c.at.x, c.at.z)); if not q.is_finite(): continue
		var col: Color = UI.GOOD if c.broken else Hues.house(c.house).lightened(0.12); var s := 1.45 if Hues.signs else 1.0; var top := q + Vector2(0, -15) * s
		var flag := PackedVector2Array([top, top + Vector2(11, 0) * s, top + Vector2(8, 4) * s, top + Vector2(11, 8) * s, top + Vector2(0, 8) * s])
		canvas.draw_line(q, top, Color(UI.INK, 0.9), 5.0, true); canvas.draw_polyline(PackedVector2Array([flag[0], flag[1], flag[2], flag[3], flag[4], flag[0]]), Color(UI.INK, 0.9), 4.0, true); canvas.draw_line(q, top, UI.BONE, 1.8, true); if c.broken: canvas.draw_colored_polygon(flag, col)
		else: Hues.fill(canvas, flag, c.house, col)
func on_map(m: Control, to_map: Callable, _k: float) -> void:
	for camp_id: int in camps:
		var c: Dictionary = camps[camp_id]
		if not c.broken and _seen.has(camp_id) and c.live > 0: w.hud._name(m, to_map.call(Vector2(c.at.x, c.at.z)) + Vector2(0, 14), "%d" % c.live, 13, UI.BONE)

func warm(stand: Node3D) -> void:
	var k := Vector3.ONE * 0.02
	for h in 4:
		var n := Node3D.new(); stand.add_child(n)
		for m in ["banner", "banner_cut", "campfire", "tent_small", "bales", "stakes"]:
			for i: Array in _make(n, m, h): i[0].multimesh.visible_instance_count = 1; i[0].multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(k), Vector3.ZERO)); Levels.between(i[0], 0.0, 0.0)
	for i in MODELS.size():
		var model := Mats.node("camps/" + MODELS[i]); model.scale = k; stand.add_child(model); var g := MeshInstance3D.new(); g.mesh = _glow[i].mesh; g.scale = k; stand.add_child(g)
	var f := w.fx.emitter("spice", 4, w.fx.proc(0.5, 0.1, Vector2(0.2, 0.4), Vector3.UP, 10.0, Vector3.ONE * 0.02, Vector3.ZERO, 1.0), 0.5); f.material_override = _flame(); stand.add_child(f); _the_ring()
	var s := w.fx.emitter("soft", 4, w.fx.proc(0.5, 0.1, Vector2(0.2, 0.4), Vector3.UP, 10.0, Vector3.ONE * 0.02, Vector3.ZERO, 1.0), 0.5); s.material_override = _smoke(); stand.add_child(s)
