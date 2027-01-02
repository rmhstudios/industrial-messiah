extends Feature
## The scrolls in jars as one sees them: the sealed jar that waits, the opened ones, the lost treasury, their glint and hum, the page with the riddles and the marks
## on the maps. The rules are in the part `scrolls`, the words in `Riddles`, the numbers in `Data.SCROLLS`. What you break open is open at once, see `use`.

const C := Data.SCROLLS
const TREASURY := Riddles.TREASURY
const WAIT := 3.0          ## seconds until the host must have heard that you opened it
const JAR_R := 0.45        ## metres round a jar that nobody walks through
const ROLL := 3.0          ## seconds in which the stone of the treasury rolls aside
const HUM := 4.5           ## seconds between two hums
const BELOW := 4.0; const ABOVE := 10.0   ## metres under and over its ground from which it is reached, as `Scrolls.near` has it: a diver is above the jar
const GO := 2.3             ## metres the stone rolls, towards +x, see tools/blender/scrolls.py
var rows := []; var at := []; var opened := []; var ring := []; var open := false   ## as in the part, see `Feature.hello`
var there := {}            ## place -> {kind, yaw, shut, node, roll, stone, rest, mid, wide, laid, bare}: what stands in the garden
var _pend := {}            ## {at, t}: you broke a seal and the host has not said so yet
var _glint: GPUParticles3D; var _light := OmniLight3D.new(); var _hum := 1.0; var _clock := 0.0
var _mine := -10.0         ## when you broke one yourself, so that the host's noise is not heard twice
var _shaped: NativeSolid; var _map: Control; var _mouse := Vector2.INF

func _ready() -> void:
	_light.light_color = Color(1.0, 0.80, 0.38); _light.omni_range = 7.0; _light.omni_attenuation = 1.2; _light.light_specular = 0.2; _light.visible = false; add_child(_light)
	_glint = w.fx.emitter("spark", 22, w.fx.proc(2.4, 0.045, Vector2(0.15, 0.55), Vector3.UP, 35.0, Vector3(0.45, 0.35, 0.45), Vector3(0, 0.12, 0), 1.0), 2.4); _glint.emitting = false; add_child(_glint)
	w.terrain.relevelled.connect(_relaid)

# ---------------------------------------------------------------- the host's word
func hello(d: Dictionary) -> void: take(d)
func on(m: String, d: Variant) -> bool:
	if m != "scrolls": return false
	take(d); return true
## {} when nothing is known.
func take(d: Dictionary) -> void:
	rows = d.get("rows", []); at = d.get("at", []); opened = d.get("opened", []); ring = d.get("ring", []); open = d.get("open", false)
	if _pend and (at.is_empty() or at[1] != _pend.at): _pend = {}
	_sync()
	if w.hud.win and w.hud.tab == id: w.hud.renew()

## Whatever is to be seen, made to match what is known.
func _sync() -> void:
	var want := {}
	for q: Array in opened: want[q[1]] = [q[0], q[2], false]
	if at: want[at[1]] = [at[0], at[2], not (_pend and _pend.at == at[1])]
	for p: Vector2 in there.keys():
		if not want.has(p) or want[p][0] != there[p].kind: _drop(p)
	for p: Vector2 in want:
		var q: Array = want[p]; var e: Dictionary = there.get(p, {})
		if e and e.shut == q[2]: continue
		if e and q[0] == TREASURY: e.shut = q[2]; e.roll = -1.0 if q[2] else 0.0; _stone(e, 0.0); continue
		if e: _drop(p)
		_put(p, q[0], q[1], q[2])
func _put(p: Vector2, kind: int, yaw: float, shut: bool) -> void:
	var node := Mats.node("treasury" if kind == TREASURY else ("scroll_jar" if shut else "scroll_jar_open")); node.rotation.y = yaw; add_child(node)
	var e := {kind = kind, yaw = yaw, shut = shut, node = node, roll = -1.0, stone = null, rest = Transform3D(), mid = Vector3.ZERO, wide = 1.0, laid = false, bare = []}
	if kind == TREASURY or shut: e.bare = [p, C.hall if kind == TREASURY else C.room, Scrolls.WHY[int(kind == TREASURY)], true]; w.fac.keep_out.append(e.bare)   # as the host holds it
	if kind == TREASURY:
		var s: MeshInstance3D = node.find_child("stone", true, false)
		if s: var box: AABB = s.transform * s.mesh.get_aabb(); e.stone = s; e.rest = s.transform; e.mid = box.get_center(); e.wide = maxf(box.size.x, box.size.y)
		if not shut: _stone(e, 1.0)   # it was open before you came
	there[p] = e; _lay(p, e)
	if not Data.below(p.x): w.garden.root(p, 0.0, 5 if kind == TREASURY else 2)
	_show(p, e)
func _drop(p: Vector2) -> void:
	var e: Dictionary = there[p]; there.erase(p); w.fac.keep_out.erase(e.bare); if not Data.below(p.x): w.garden.unroot(p)
	if e.laid: w.solid.drop_it(_key(p))
	e.node.queue_free()
func _exit_tree() -> void:
	for p: Vector2 in there: w.fac.keep_out.erase(there[p].bare)   # the factory may outlive what is seen of it
func _key(p: Vector2) -> int: return -(95000000 + posmod(roundi(p.x) * 4099 + roundi(p.y), 4000000))
## On the ground, or on the floor of the caverns. The models reach down into it, so nothing hangs in the air. Bodies and the camera meet the treasury, its doorway too.
func _lay(p: Vector2, e: Dictionary) -> void:
	e.node.position = w.terrain.at(p)
	if e.kind != TREASURY: return
	if _shaped != w.solid:
		_shaped = w.solid; var t := Solid.tris("treasury")
		for m: Dictionary in Mats.model("treasury"): if m.name == "stone": t.append_array((m.xf as Transform3D) * (m.mesh as Mesh).get_faces())
		w.solid.shape("treasury", 6, t)
	if e.laid: w.solid.drop_it(_key(p))
	e.laid = true; w.solid.put(_key(p), "treasury", Vector2i((p / Data.TILE - Vector2.ONE * 3.0).round()), 6, e.node.transform)
func _relaid(_where := Rect2()) -> void: for p: Vector2 in there: _lay(p, there[p])
## The stone, k of its way: it rolls towards the side of the doorway.
func _stone(e: Dictionary, k: float) -> void:
	if e.stone == null: return
	var go := smoothstep(0.0, 1.0, k) * GO; var turn := Basis(Vector3.BACK, -go / maxf(e.wide * 0.5, 0.1))
	e.stone.transform = Transform3D(turn, e.mid - turn * e.mid + Vector3(go, 0, 0)) * e.rest
func _show(p: Vector2, e: Dictionary) -> void: e.node.visible = Data.below(p.x) == Data.below(w.cam_pos().x)

# ---------------------------------------------------------------- opening
## The place that waits, as far as you know.
func waits() -> Vector2: return at[1] if at and not (_pend and _pend.at == at[1]) else Vector2.INF
func near() -> bool:
	var p := waits(); if not p.is_finite() or not there.has(p): return false
	var up: float = w.player.pos.y - there[p].node.position.y; return w.player.p2().distance_to(p) <= C.reach and up > -BELOW and up < ABOVE
## Also while you swim or dive: `Player.able` says no there, so this does not go by it.
func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	var me := w.player
	if me.dead or me.on or me.vehicle or me.worm or me.bound or not near(): return {}
	return {use = "unseal", text = "Roll away the stone" if at[0] == TREASURY else "Break the seal", late = true, aside = true}
## It is open at once, and the host's word sets it right. Nothing within `WAIT`: it is shut again.
func use(target: Dictionary) -> bool:
	if target.get("use", "") != "unseal" or not near(): return true
	var p: Vector2 = at[1]; var kind: int = at[0]; _pend = {at = p, t = WAIT}; _mine = _clock; _sync()
	w.player.tools.gesture(Figures.USE); _opening(there[p].node.position, kind); Net.send("unseal"); return true
## Dust and gold, and the sound of it.
func _opening(q: Vector3, kind: int) -> void:
	var top := q + Vector3.UP * (1.2 if kind == TREASURY else 0.55)
	w.fx.burst("land", q + Vector3.UP * 0.2); w.fx.sparks(top, 30); w.fx.flash(top, Color(1.0, 0.82, 0.40), 5.0, 9.0, 0.8)
	if kind == TREASURY: Sfx.play("rise", q, 1.0, 0.8); Sfx.play("research", null, 0.7)
	else: Sfx.play("clay_break", q, 0.9); Sfx.play("silver", q + Vector3.UP, 0.8)
## The host's effect `scroll_jar` or `treasury`, see `World.effect`.
func burst(name_: String, q: Vector3) -> void:
	var kind := TREASURY if name_ == "treasury" else 0
	if _clock - _mine < WAIT and w.player.pos.distance_to(q) < C.reach + C.slack: _mine = -10.0
	else: _opening(q, kind)
	if kind == TREASURY: w.shake(0.35 * (1.0 - clampf(w.player.pos.distance_to(q) / 40.0, 0.0, 1.0)))

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	_clock += dt
	if _pend: _pend.t -= dt; if _pend.t <= 0.0: _pend = {}; _sync()   # nobody answered
	for p: Vector2 in there:
		var e: Dictionary = there[p]; _show(p, e)
		if e.roll >= 0.0 and e.roll < 1.0: e.roll = minf(1.0, e.roll + dt / ROLL); _stone(e, e.roll); w.shake(dt * 0.25 * (1.0 - clampf(w.player.pos.distance_to(e.node.position) / 20.0, 0.0, 1.0)))
	_call(dt); _follow()
## The glint and the hum of what waits, the stronger the nearer you are.
func _call(dt: float) -> void:
	var p := waits(); var close := 0.0; var q := Vector3.ZERO
	if p.is_finite() and there.has(p) and there[p].node.visible:
		q = there[p].node.position; close = clampf(1.0 - w.player.pos.distance_to(q) / C.near, 0.0, 1.0)
	var lit := close > 0.0; _light.visible = lit
	if _glint.emitting != lit: _glint.emitting = lit
	if not lit: _hum = 1.0; return
	var up: float = 2.2 if at[0] == TREASURY else 0.7
	_glint.position = q + Vector3.UP * up; _light.position = q + Vector3.UP * (up + 0.4); _light.light_energy = (0.5 + 0.9 * close) * (0.85 + 0.15 * sin(_clock * 2.3))
	_hum -= dt
	if _hum <= 0.0: _hum = HUM; Sfx.play("vesper", q + Vector3.UP, 0.10 + 0.75 * close * close, 0.75)
## One walks round a jar.
func round(p: Vector2, r: float) -> Vector2:
	for c: Vector2 in there:
		if there[c].kind == TREASURY: continue
		var d := p - c; var n := d.length(); if n < JAR_R + r: p = c + (d / n if n > 0.01 else Vector2.RIGHT) * (JAR_R + r)
	return p

# ---------------------------------------------------------------- on the maps
## A place on the map that is shown: the caverns lie beside the garden, so what is above is marked under it there, and the other way round.
func _here(p: Vector2) -> Vector2:
	var deep: bool = w.features.has("caverns") and w.features.caverns.below
	return Data.across(p) if Data.below(p.x) != deep else p
## [place, what stands there] of every opened jar, on the map that is shown. Under the ground only its own jars are.
func _found() -> Array:
	var deep: bool = w.features.has("caverns") and w.features.caverns.below
	return opened.filter(func(q): return not deep or Data.below(q[1].x)).map(func(q): return [_here(q[1]), q[0]])
## Where one measures from for the riddle that waits, INF when none does.
func from() -> Vector2: return rows[-1][4] if rows and not open else Vector2.INF
func _words(i: int) -> String: return Riddles.steps(rows[i][2], rows[i][3], i == 0)
func map(c: Control, to: Callable) -> void:
	var large: bool = c != w.hud.radar; var z := 1.4 if large else 1.0
	for q: Array in _found():
		var spot: Vector2 = to.call(q[0]); if not spot.is_finite(): continue
		var r: float = (6.5 if q[1] == TREASURY else 4.5) * z
		for k in [[1.6, UI.INK], [0.0, UI.AMBER]]: var s: float = r + k[0]; c.draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -s), spot + Vector2(s, 0), spot + Vector2(0, s), spot + Vector2(-s, 0)]), k[1])
	if not from().is_finite(): return
	var start := _here(from()); var o: Vector2 = to.call(start)
	if o.is_finite():
		var r := 6.0 * z
		for k in [[5.0, UI.INK], [2.4, UI.BONE]]: c.draw_line(o - Vector2(r, r), o + Vector2(r, r), k[1], k[0], true); c.draw_line(o - Vector2(r, -r), o + Vector2(r, -r), k[1], k[0], true)
	if not large: return
	if ring:
		var mid: Vector2 = to.call(_here(ring[0])); var R: float = C.ring * w.hud.chart.scale()
		for i in 24: if mid.is_finite(): c.draw_arc(mid, R, i * TAU / 24.0, (i + 0.6) * TAU / 24.0, 6, UI.INK, 4.0, true); c.draw_arc(mid, R, i * TAU / 24.0, (i + 0.6) * TAU / 24.0, 6, UI.AMBER, 2.0, true)
	_measure(c, o, start)
## Under the pointer on the large map: which way and how far that lies from where one measures. With a controller it is the middle of the map, once you have moved it.
func _measure(c: Control, o: Vector2, start: Vector2) -> void:
	var px := c.get_local_mouse_position()
	if Pad.on:
		if w.hud.chart.at == w.hud.chart.mid: return
		px = Vector2.ONE * Chart.SIDE * 0.5
	if not Rect2(Vector2.ZERO, c.size).has_point(px): return
	var p: Vector2 = w.hud.chart.place(px); if p.distance_to(start) < Riddles.STEP * 0.5: return
	c.draw_dashed_line(o, px, UI.INK, 3.0, 9.0, true); c.draw_dashed_line(o, px, UI.BONE, 1.4, 9.0, true); c.draw_circle(px, 3.0, UI.INK, true, -1, true)
	var say := [Riddles.WAYS[Riddles.way(start, p)], Riddles.cubits(Riddles.far(start, p))]; var f := UI.font("body", 600, 1); var y := px.y + (22.0 if px.y < 60.0 else -36.0)
	var wide := maxf(f.get_string_size(say[0], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.NOTE).x, f.get_string_size(say[1], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.NOTE).x) * 0.5 + 6.0; c.draw_rect(Rect2(clampf(px.x, wide, maxf(wide, c.size.x - wide)) - wide, y - 15.0, wide * 2.0, 37.0), UI.STONE)   # over the names of fields
	for i in 2:
		var half := f.get_string_size(say[i], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.NOTE).x * 0.5 + 6.0; w.hud.draw_name(c, Vector2(clampf(px.x, half, maxf(half, c.size.x - half)), y + i * 16.0), say[i], 13, UI.BONE)
func on_map(m: Control, _to_map: Callable, _k: float) -> void: _map = m
## The map is drawn anew while the pointer moves over it, or the line would stay behind.
func _follow() -> void:
	if not (w.hud.win and w.hud.tab == "map" and is_instance_valid(_map) and from().is_finite()): return
	var px := _map.get_local_mouse_position(); if px != _mouse: _mouse = px; _map.queue_redraw()
## The signs that stand on the map, as a second column beside the first rows of the legend: below it there is no room left.
func map_side(v: VBoxContainer) -> void:
	var left := v.get_children().filter(func(h): return h is HBoxContainer and h.get_child_count() == 2 and h.get_child(0) is ColorRect and h.get_child(1) is Label)
	var i := 0
	for q in [["Jar", "◆", not _found().is_empty()], ["Measure from", "✕", from().is_finite()], ["It lies in here", "◌", not ring.is_empty()]]:
		if not q[2] or i >= left.size(): continue
		var h: HBoxContainer = left[i]; i += 1; h.get_child(1).custom_minimum_size.x = 130
		var s := UI.label(q[1], UI.NOTE, UI.BONE if q[1] == "✕" else UI.AMBER); s.custom_minimum_size.x = 12; h.add_child(s); h.add_child(UI.label(q[0], UI.NOTE, UI.DIM))
## A press on a mark opens the page.
func spots() -> Array:
	var see: Callable = w.hud.open.bind(id); var l := _found().map(func(q): return [q[0], "The lost treasury" if q[1] == TREASURY else "Opened jar", see])
	if from().is_finite(): l.append([_here(from()), _words(rows.size() - 1), see])
	return l

# ---------------------------------------------------------------- the page
func page() -> Array: return [id, "Scrolls"] if rows else []
func page_size() -> Vector2: return Vector2(860, 600)
## The map, at the place one measures from.
func show_on_map() -> void:
	var p := _here(from()); if not p.is_finite(): return
	w.hud.open("map"); var ch: Chart = w.hud.chart; ch.with_me = false; ch.at = p; ch.zoom = maxf(ch.zoom, Chart.ME); ch.fit(); w.hud.redraw_map()
## What lay in the treasury, in the words of its makers.
func treasure() -> Array:
	return [Data.BUILDINGS.get(C.relic, {}).get("name", ""), Data.RECIPES.get(C.writ, {}).get("name", ""), "A crown of pure gold"].filter(func(s): return s != "")
## A sheet as of parchment.
func _sheet(pad: float) -> Array:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UI.box(UI.STONE, 9, Vector2(pad + 6, pad))); var v := UI.v(int(pad * 0.5)); p.add_child(v); return [p, v]
func _riddle(i: int, large: bool) -> Control:
	var q: Array = rows[i]; var said := Riddles.verse(q[0], q[1]); var s := _sheet(20.0 if large else 10.0); var v: VBoxContainer = s[1]
	var verse := UI.title(said[0], UI.TITLE if large else UI.NOTE); v.add_child(UI.wrap(verse, 730))
	v.add_child(UI.label(said[1], UI.NOTE, UI.DIM))
	v.add_child(UI.wrap(UI.label(_words(i), UI.LEAD if large else UI.NOTE, UI.BONE, "body", 600 if large else 500), 730))
	if not large and i + 1 < rows.size() and rows[i + 1][5] != "": v.add_child(UI.label("Found by %s" % rows[i + 1][5], UI.NOTE, UI.AMBER))
	return s[0]
func draw_page(c: Control) -> void:
	var hud = w.hud; var show_: Button = UI.button("Show on the map", show_on_map) if from().is_finite() else null
	hud.header(c, "Scrolls", show_); var v := UI.v(10); hud.add_scroll(c, v, Vector2(786, 480))
	if rows.is_empty(): return
	var last := rows.size() - 1
	if open:
		var s := _sheet(20.0); var in_: VBoxContainer = s[1]; v.add_child(s[0]); in_.add_child(UI.title("The treasury lies open", UI.GREAT))
		for t: String in treasure(): in_.add_child(UI.label(t, UI.LEAD, UI.BONE, "body", 600))
	else:
		v.add_child(_riddle(last, true)); v.add_child(UI.label("A hundred cubits are %d metres" % Riddles.STEP, UI.NOTE, UI.DIM))
	for i in range(last if open else last - 1, -1, -1): v.add_child(_riddle(i, false))

## Behind the loading cover: a waiting riddle and a found one, so that every control is made then.
var _kept := []
func rehearse(on_: bool) -> void:
	if on_: _kept = [rows, open]; rows = [[0, 0, 0, 7, Vector2.ZERO, ""], [1, 0, 2, 12, Vector2.ZERO, "Ab"]]; open = false
	else: rows = _kept[0]; open = _kept[1]
func warm(stand: Node3D) -> void:
	for n: String in ["scroll_jar", "scroll_jar_open", "treasury"]: var m := Mats.node(n); m.scale = Vector3.ONE * 0.02; stand.add_child(m)
	var g: GPUParticles3D = _glint.duplicate(); g.emitting = true; stand.add_child(g); var l: OmniLight3D = _light.duplicate(); l.visible = true; l.light_energy = 0.02; stand.add_child(l)
