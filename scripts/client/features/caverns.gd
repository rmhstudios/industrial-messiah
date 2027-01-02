extends Feature
## The caverns as one sees them, and what one does down there: climb, dig, find the way. The rules are in scripts/sim/parts/caverns.gd, the shape of the
## rock in native/src/caverns.rs. While you are below, nothing of the garden is drawn: they lie beside it, see `Data.CAVERN`.

const D := Data.CAVERN
const PARTS := 8; const SIDE := 32.0   ## pieces of the rock to a side, metres of one
const SHUT := 0.22; const OPENS := 0.55   ## seconds the picture takes to close and to open again on the ladder
const LAMPS := 8                       ## lampstands that light the rock at a time, the nearest
var below := false                     ## the eye is down there
var _rock := Node3D.new(); var _pieces := {}
var _due := {}                         ## pieces to draw anew once the eye is down there
var _cuts := {}                        ## tile -> blows it has had from you
var _lid := ColorRect.new(); var _shut := 0.0; var _then := Callable()
var _own := OmniLight3D.new(); var _lights: Array[OmniLight3D] = []; var _look := 0.0; var _stale := true
var relief: ImageTexture               ## the caverns for radar and map, as far as somebody can walk
var _air := true; var _breath := 0.0
var _ladders := {}                     ## id of a shaft -> its ladder below

func _ready() -> void:
	_rock.position = Vector3(D.aside * Data.TILE - D.half, 0, -D.half); _rock.visible = false; add_child(_rock)
	for j in PARTS: for i in PARTS: var m := MeshInstance3D.new(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.material_override = Mats.slot("cave"); _rock.add_child(m); _pieces[Vector2i(i, j)] = m
	_lamp(_own, 11.0); _own.light_energy = 1.1
	for i in LAMPS: var l := OmniLight3D.new(); _lamp(l, D.lit + 3.0); _lights.append(l)
	var c := CanvasLayer.new(); c.layer = 0; add_child(c); _lid.color = UI.INK; _lid.set_anchors_preset(Control.PRESET_FULL_RECT); _lid.mouse_filter = Control.MOUSE_FILTER_IGNORE; _lid.visible = false; c.add_child(_lid)
	relief = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RF)); w.builds.changed.connect(_built)
func _lamp(l: OmniLight3D, far: float) -> void: l.light_color = Color(1.0, 0.78, 0.50); l.omni_range = far; l.omni_attenuation = 1.1; l.light_specular = 0.4; l.shadow_enabled = false; l.visible = false; add_child(l)
func _nat() -> NativeTerrain: return w.terrain.nat
func _built(b: Factory.B, there: bool) -> void:
	if b.type in ["lampstand", "shaft"]: _stale = true
	if b.kind == "shaft" and not there and _ladders.has(b.id): _ladders[b.id].queue_free(); _ladders.erase(b.id)

## The rock has no texture coordinates, which is a pipeline of its own.
func warm(stand: Node3D) -> void:
	var l := []; l.resize(Mesh.ARRAY_MAX); l[0] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP]); l[1] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]); l[3] = PackedColorArray([Color.RED, Color.RED, Color.RED]); l[12] = PackedInt32Array([0, 2, 1])
	var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l); var m := MeshInstance3D.new(); m.mesh = a; m.material_override = Mats.slot("cave"); stand.add_child(m); stand.add_child(Mats.node("shaft_ladder"))
func hello(d: Dictionary) -> void:
	if not Net.sim: _nat().dig_all(d.get("dug", PackedInt32Array()))
	_stale = true; for k: Vector2i in _pieces: _due[k] = true
func on(m: String, d: Variant) -> bool:
	match m:
		"rock":
			if d.size() < 3: _turn(d[0], d[1])   # the host did not see it so
			elif d[2] != w.my_id: _turn(d[0], true); _crumble(d[0])
		"creak": for t: Vector2i in d: _creak(t)
		"cavein":
			for t: Vector2i in d: _turn(t, false); w.fx.burst("blast", _at(t))
			Sfx.play("explode", _at(d[0]), 0.7); if below: w.shake(0.5 * (1.0 - clampf(_at(d[0]).distance_to(w.player.pos) / 60.0, 0.0, 1.0)))
		_: return false
	return true

# ---------------------------------------------------------------- the rock
func _at(t: Vector2i) -> Vector3: return w.terrain.at((Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE)
func _draw_piece(k: Vector2i) -> void:
	var l: Array = _nat().cavern(k.x, k.y); var m: MeshInstance3D = _pieces[k]; m.visible = not l.is_empty(); if l.is_empty(): m.mesh = null; return
	var a := ArrayMesh.new(); for q in l: a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
	m.mesh = a
func _turn(t: Vector2i, gone: bool) -> void:
	_cuts.erase(t); if not Net.sim: _nat().dig(t, gone)
	var o := (t - Vector2i(D.aside, 0)) * 2 + Vector2i(int(D.half), int(D.half)); var seen := {}   # what is dug bends the rock up to 4 m beside it
	for x in [-5, 7]: for y in [-5, 7]: seen[Vector2i(floori((o.x + x) / SIDE), floori((o.y + y) / SIDE))] = true
	_stale = true; for k: Vector2i in seen: if _pieces.has(k): _due[k] = true
func _crumble(t: Vector2i) -> void: var at := _at(t); w.fx.burst("land", at + Vector3.UP * 0.5); Sfx.play("build", at, 0.7, 0.8)
func _creak(t: Vector2i) -> void:
	var at := _at(t); if not below or at.distance_to(w.player.pos) > 40.0: return
	w.fx.burst("puff", at + Vector3.UP * 2.4); Sfx.play("cord", at, 1.0, 0.45)
	if _breath <= 0.0: _breath = 12.0; w.hud.toast("The rock above you is cracking. Build a pillar", "bad")

## A pick of yours came down.
func blow(at: Vector3, way: Vector3, _most: int) -> void:
	var p := w.player; if p.weapon != 2 or p.on: return
	if not Data.below(at.x):
		var b := _shaft(at + way * 1.4); if b and not Caverns.open(b): Net.send("sink", [b.id]); w.fx.sparks(_edge(b, at), 5); Sfx.play("chip", at)
		return
	var t := facing(at, way); if t == Vector2i.MAX: return
	var hit := at + way * 1.0 + Vector3.UP * 1.1; w.fx.sparks(hit, 6); var thick := clampf(_nat().depth(t), 0.0, 24.0); Sfx.play("chip", hit, 1.0, lerpf(0.55, 1.1, thick / 24.0)); _cuts[t] = _cuts.get(t, 0.0) + (1.0 if lit(at) else D.dark)
	if _cuts[t] >= D.blows: _turn(t, true); _crumble(t); Net.send("delve", [t])
func _edge(b: Factory.B, from: Vector3) -> Vector3: var c := w.terrain.at(b.center()); return c + (from - c).limit_length(1.2) + Vector3.UP * 0.2
## The tile of rock somebody looks at who stands there, MAX: none within reach.
func facing(at: Vector3, way: Vector3) -> Vector2i:
	for far: float in [0.6, 1.1, 1.6, 2.1]: var t := Factory.tile(at + way * far); if _nat().solid(t): return t
	return Vector2i.MAX
func _shaft(at: Vector3) -> Factory.B:
	for b: Factory.B in w.fac.of("shaft"): if Factory.gap(b, Vector2(at.x, at.z)) < 1.0: return b
	return null
## Does a lamp burn near there, or daylight come down?
func lit(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z); for b: Factory.B in w.fac.of("lampstand"): if not w.fac.rested.has(b.id) and b.center().distance_to(p) < D.lit and w.st.sat > 0.3: return true
	return w.fac.of("shaft").any(func(b): return Caverns.open(b) and Data.across(b.center()).distance_to(p) < D.lit)

# ---------------------------------------------------------------- up and down
func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	var p := w.player; if not p.able() or p.on: return {}
	var there := Data.below(p.pos.x); var q := Data.across(p.p2()) if there else p.p2()
	for b: Factory.B in w.fac.of("shaft"):
		if Factory.gap(b, q) > (0.8 if there else 1.6): continue
		@warning_ignore("integer_division")
		if not Caverns.open(b): return {use = "", text = "Dig it with the pick   %d%%" % (int(b.recipe) * 100 / D.shaft), late = true, aside = true}
		if not there and _drowned(b): return {use = "", text = "The shaft is full of water"}
		return {use = "climb", id = b.id, text = "Climb up" if there else "Climb down", late = true, aside = true}
	return {}
func _drowned(b: Factory.B) -> bool: return w.fac.water > w.terrain.height(b.center().x, b.center().y)
func use(t: Dictionary) -> bool:
	if t.get("use") != "climb" or _then.is_valid(): return false
	var b: Factory.B = w.fac.all.get(t.id); if b: Sfx.play("cloth", w.player.pos); _then = _climb.bind(b)
	return true
## Behind the lid: you stand at the other end, with your back to the ladder.
func _climb(b: Factory.B) -> void:
	var p := w.player; if p.dead or p.on or p.vehicle or p.worm: return
	var c := b.center(); if not Data.below(p.pos.x): c = Data.across(c) + Vector2(0, 0.4)
	else: c += Vector2(0, b.size + 0.7)
	p.set_build(""); p.vel = Vector3.ZERO; p.hop(w.terrain.at(c)); p.yaw = PI; p.body_yaw = PI; p.grounded = true; Sfx.play("step_rock", p.pos)

func step(dt: float) -> void:
	var p := w.player; var b := Data.below(w.cam_pos().x); if b != below: _go(b)
	if _then.is_valid():
		_shut = minf(1.0, _shut + dt / SHUT); if _shut >= 1.0: var f := _then; _then = Callable(); f.call()
	else: _shut = maxf(0.0, _shut - dt / OPENS)
	_lid.visible = _shut > 0.0; _lid.color.a = smoothstep(0.0, 1.0, _shut); _breath = maxf(0.0, _breath - dt); if not below: _air = true; return
	_own.position = p.pos + Vector3.UP * 2.3 - p.fwd() * 0.7; _look -= dt
	if _stale: _stale = false; _look = 0.0; _chart()
	if _look <= 0.0: _look = 0.5; _share(p.pos); _air = Caverns.airy(w.fac, p.p2()) or w.has_gear("ephod")
	for s: Factory.B in w.fac.of("shaft"): if Caverns.open(s) and _drowned(s) and Data.below(p.pos.x) and not p.dead and not _then.is_valid(): _then = _climb.bind(s); break   # the flood drives everybody out
## The eye goes down, or comes back: only one of the two worlds is drawn.
func _go(down: bool) -> void:
	below = down; _rock.visible = down; _own.visible = down; for l in _lights: l.visible = false
	for n: Node3D in [w.tv, w.garden]: n.visible = not down
	w.sky.dim = 0.06 if down else 1.0; w.sky.env.background_mode = Environment.BG_COLOR if down else Environment.BG_SKY; w.sky.env.background_color = Color.BLACK; _stale = true
## Only what somebody can walk to from an open shaft is on it. The other halls are yours to find: the nearer one is, the deeper the rock sounds.
func _chart() -> void:
	var from := PackedInt32Array(); for b: Factory.B in w.fac.of("shaft"): if Caverns.open(b): var t := Data.other_end(b.pos); from.append_array([t.x, t.y])
	var im := Image.create_from_data(257, 257, false, Image.FORMAT_RF, _nat().chart(from).to_byte_array()); im.generate_mipmaps(); relief.set_image(im)
	@warning_ignore("integer_division")
	for i in _nat().fresh(): _due[Vector2i(i % PARTS, i / PARTS)] = true
	for k: Vector2i in _due: _draw_piece(k)
	_due.clear(); for n in w.seams: n.visible = not unseen(Vector2(n.position.x, n.position.z))
func unseen(p: Vector2) -> bool: return Data.below(p.x) and not _nat().reached(Vector2i((p * 0.5).floor()))
func map(c: Control, at: Callable) -> void:
	for b: Factory.B in w.fac.of("shaft"):
		var q: Vector2 = at.call(Data.across(b.center()) if below else b.center()); if q.is_finite(): c.draw_circle(q, 5.0, UI.INK, true, -1, true); c.draw_circle(q, 3.6, UI.AMBER if Caverns.open(b) else UI.DIM, true, -1, true)
func on_map(m: Control, to: Callable, _k: float) -> void:
	if below: for o in w.terrain.ores: if Data.below(o.pos.x) and not unseen(o.pos): var q: Vector2 = to.call(o.pos); m.draw_circle(q, 6.5, UI.INK, true, -1, true); m.draw_circle(q, 5.0, Color(Data.ITEMS[o.item].color).lightened(0.25), true, -1, true)
func map_side(v: VBoxContainer) -> void:
	for q in [["Shaft", UI.AMBER]] + (["sapphire", "onyx"].map(func(k): return [Data.ITEMS[k].name, Color(Data.ITEMS[k].color).lightened(0.25)]) if below else []): if below or w.fac.of("shaft"): var h := UI.h(8); var d := ColorRect.new(); d.color = q[1]; d.custom_minimum_size = Vector2(9, 9); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(d); h.add_child(UI.label(q[0], 13, UI.DIM)); v.add_child(h)
func _exit_tree() -> void: if below: _go(false)
func _share(c: Vector3) -> void:
	var l := []
	for b: Factory.B in w.fac.of("lampstand"): if not w.fac.rested.has(b.id) and Data.below(b.center().x) and w.st.sat > 0.3: l.append([w.terrain.at(b.center()) + Vector3.UP * 1.9, Color(1.0, 0.74, 0.42), 2.4])
	for b: Factory.B in w.fac.of("shaft"): if Caverns.open(b): l.append([w.terrain.at(Data.across(b.center())) + Vector3.UP * 2.7, Color(0.80, 0.90, 1.0), 2.0])
	l.sort_custom(func(a, b): return a[0].distance_squared_to(c) < b[0].distance_squared_to(c))
	for i in LAMPS: _lights[i].visible = i < l.size() and l[i][0].distance_to(c) < 70.0; if _lights[i].visible: _lights[i].position = l[i][0]; _lights[i].light_color = l[i][1]; _lights[i].light_energy = l[i][2]
	for b: Factory.B in w.fac.of("shaft"): if Caverns.open(b) and not _ladders.has(b.id): var n := Mats.node("shaft_ladder"); n.position = w.terrain.at(Data.across(b.center())); add_child(n); _ladders[b.id] = n
func line() -> String: return "" if _air else "You cannot breathe here. Go back towards a shaft or a hoist"
