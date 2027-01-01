extends Page
## The large map and its legend, and the pointer on it. Moving and turning it is the hud's, see `hud.chart`.

func size() -> Vector2: return Vector2(1192, 726)
func key() -> String: var s := w.st; return "%s%d%s" % [s.claims, s.level, hud._where_now()]
func keeps() -> bool: return true

func draw(c: Control) -> void:
	hud._making.win.set_meta("pan", hud._pan); var ways := UI.h(8); var fleet := UI.button("Harvesters", hud.open.bind("orders")); ways.add_child(UI.button("Pins", hud.open.bind("pins"))); ways.add_child(fleet); hud.live.append(func(): fleet.visible = w.st.techs.has("harvester")); hud.live.back().call()
	ways.add_child(UI.button("Charters", func(): hud.pages.market.tab = 3; hud.open("market"))); var there := hud._where_now(); var deep := there != ""; hud.chart.over(hud._span()); hud._head(c, {caverns = "The caverns", clouds = "The clouds"}.get(there, "The garden"), ways)
	var r := UI.h(20); c.add_child(r); var m := Control.new(); m.custom_minimum_size = Vector2(600, 600); m.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; m.clip_contents = true; r.add_child(m); var ld := hud._land(Vector2(600, 600), true); ld.show_behind_parent = true; m.add_child(ld); m.draw.connect(_draw_map.bind(m)); m.gui_input.connect(_touch_map.bind(m)); hud.live.append(m.queue_redraw); _map_buttons(m); var v := UI.v(8); r.add_child(v); var two := UI.h(28); v.add_child(two); var left := UI.v(8); if not deep: two.add_child(left)
	two.add_child(w.feature("layers").column())
	if not deep: for i in range(Data.ERGS.size()).filter(w.spice.bears): var q := UI.h(12); left.add_child(q); var g := UI.Ring.new(44); g.color = UI.SPICE if w.claims[i] else UI.DIM; q.add_child(g); hud.live.append(func(): g.value = minf(1.0, w.st.left[i] / w.spice.nat.erg_total(i)); g.text = "%d" % ceilf(g.value * 100)); hud.live.back().call(); var t := UI.v(0); q.add_child(t); t.add_child(UI.label(Data.ERGS[i].name, 15, UI.BONE if w.claims[i] else UI.DIM, "body", 500)); t.add_child(UI.label("Claimed" if w.claims[i] else "Charter ◎ %s, %s" % [UI.short(Data.charter_cost(i, w.crew)), Data.PROPHECIES[Data.ERGS[i].level].title], 13, UI.DIM))
	v.add_child(UI.gap()); for q in [["Crew", UI.EYES], ["Harvester", UI.SPICE], ["Serpent or raider", UI.BAD], ["Deep grass", UI.WATER]].filter(func(q): return not deep or q[0] == "Crew"): var h := UI.h(8); var d: Control = _legend(q[0], q[1]); h.add_child(d); h.add_child(UI.label(q[0], 13, UI.DIM)); v.add_child(h)
	for f: Feature in [w.features[there]] if deep else w.features.values(): f.map_side(v)
func _legend(what: String, col: Color) -> Control:
	var shape: int = {"Harvester": Hues.SHAPES.square, "Serpent or raider": Hues.SHAPES.diamond, "Crew": Hues.SHAPES.round}.get(what, -1)
	if not Hues.signs or shape < 0: var d := ColorRect.new(); d.color = col; d.custom_minimum_size = Vector2(9, 9); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return d
	return Hues.swatch(12.0, 12.0, func(c: Control) -> void: Hues.pip(c, c.size * 0.5, 4.5 if shape == 0 else 4.0, col, shape))
func _draw_map(m: Control) -> void:
	var lm: ShaderMaterial = (m.get_child(0) as ColorRect).material; hud._sheet(lm); lm.set_shader_parameter("at", (hud.chart.at - hud.chart.mid) / hud.chart.land + Vector2(0.5, 0.5)); lm.set_shader_parameter("span", 1.0 / hud.chart.zoom); lm.set_shader_parameter("yaw", hud.chart.yaw); var k := hud.chart.scale(); var P := hud.chart.spot
	for f: Feature in w.features.values(): f.on_map(m, P, k)
	for i in range(Data.ERGS.size()).filter(w.spice.bears): var c: Vector2 = P.call(Data.erg_center(i)); var R: float = Data.ERGS[i].r * k; var f: float = w.st.left[i] / w.spice.nat.erg_total(i); m.draw_circle(c, R, Color(UI.SPICE, 0.08 + 0.26 * f), true, -1, true); m.draw_arc(c, R, 0, TAU, 64, Color(UI.INK, 0.6), 3.0, true); m.draw_arc(c, R, 0, TAU, 64, UI.SPICE if w.claims[i] else UI.BONE, 1.4, true); hud._name(m, c, String(Data.ERGS[i].name), 13, UI.BONE)
	for i in w.terrain.deeps.size(): var c: Vector2 = P.call(w.terrain.deeps[i]); m.draw_arc(c, Data.DEEP_R * k, 0, TAU, 48, Color(UI.INK, 0.6), 3.0, true); m.draw_arc(c, Data.DEEP_R * k, 0, TAU, 48, UI.WATER, 1.4, true); hud._name(m, c, Data.DEEPS[i], 13, UI.EYES.darkened(0.42))
	w.feature("layers").plot(m, P, k)
	for e in w.ents.view.values(): if e.sub != "young" and not w.feature("wrath").hides(e) and (e.kind != "wreck" or e.pos.distance_to(w.player.p2()) < 260.0 or e.hopper): Hues.pip(m, P.call(e.pos), 4.0 if e.kind == "worm" else 2.6, UI.SPICE if e.kind in hud.FRIENDS else (UI.GOOD if e.kind == "guard" else UI.BAD), hud._shape(e.kind))
	for f: Feature in w.features.values(): f.map(m, P)
	for peer in hud.seen(): var a: Dictionary = w.ents.people[peer]; var q: Vector2 = P.call(hud._level(Vector2(a.pos.x, a.pos.z))); var f := Vector2(-sin(a.yaw), -cos(a.yaw)).rotated(hud.chart.yaw); var l := PackedVector2Array([q + f * 9.0, q - f * 6.0 + f.orthogonal() * 6.0, q - f * 2.5, q - f * 6.0 - f.orthogonal() * 6.0, q + f * 9.0]); m.draw_colored_polygon(l.slice(0, 4), UI.BONE if peer == w.my_id else UI.EYES); m.draw_polyline(l, UI.INK, 1.4, true)
## The pointer on the map. What features offer in `spots` can be read and pressed, the nearest first. A press on anything else is one on the ground there.
const TOUCH := 11.0   ## pixels from the middle of a mark that still count as on it
func _touch_map(e: InputEvent, m: Control) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: hud.chart.closer(pow(1.25, (e.factor if e.factor > 0.0 else 1.0) * (1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)), e.position)
	elif e is InputEventMagnifyGesture: hud.chart.closer(e.factor, e.position)
	elif e is InputEventPanGesture: hud.chart.move(e.delta * 12.0)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: hud.chart.take(e.position); m.accept_event(); return
		var press := hud.chart.drop(); m.accept_event(); m.mouse_default_cursor_shape = Control.CURSOR_ARROW; if press: _press_map(e.position)
		return
	elif e is InputEventMouseMotion:
		if hud.chart.held() and not e.button_mask & MOUSE_BUTTON_MASK_LEFT: hud.chart.drop()   # it was let go over something else
		if hud.chart.held(): hud.chart.pull(e.position)
		var best := _spot_at(e.position) if not hud.chart.pulled else []; m.tooltip_text = best[1] if best else ""; m.mouse_default_cursor_shape = Control.CURSOR_DRAG if hud.chart.pulled else Control.CURSOR_POINTING_HAND if best else Control.CURSOR_ARROW; if not hud.chart.pulled: return
	else: return
	m.accept_event(); hud._redraw_map()
func _spot_at(px: Vector2) -> Array:
	var best := []; var least := TOUCH
	for f: Feature in w.features.values(): for q: Array in f.spots(): var d := px.distance_to(hud.chart.spot(q[0]) + (q[3] if q.size() > 3 else Vector2.ZERO)); if d < least: least = d; best = q
	return best
func _press_map(px: Vector2) -> void:
	if w.feature("tasks").choosing(): w.feature("tasks").touched(hud.chart.place(px)); return   # the place of a task, whatever lies there
	var best := _spot_at(px); if best: best[2].call(); return
	if hud._where_now() == "": for f: Feature in w.features.values(): if f.touched(hud.chart.place(px)): return   # pins are for the garden
## In its corner: which way is north, closer, farther, you.
func _map_buttons(m: Control) -> void:
	var v := UI.v(6); m.add_child(v); var tell := func(b: Button, t: String, a: String) -> void: b.custom_minimum_size = Vector2(38, 38); v.add_child(b); b.tooltip_text = t; b.mouse_entered.connect(func(): b.tooltip_text = t if a == "" else "%s   %s" % [t, Binds.hint(a)])   # the window is kept, the key may have moved since
	var turn := UI.button("", hud._turn_map); tell.call(turn, "Turns with you, or north up", "map_turn"); var n := Chart.Needle.new(); n.chart = hud.chart; n.set_anchors_preset(Control.PRESET_FULL_RECT); n.mouse_filter = Control.MOUSE_FILTER_IGNORE; turn.add_child(n); hud.live.append(n.queue_redraw)
	var step := func(by: float) -> void: hud.chart.closer(by); hud._redraw_map()
	tell.call(UI.signed("closer", "", step.bind(1.5), false, true), "Closer", "map_in"); tell.call(UI.signed("farther", "", step.bind(1.0 / 1.5), false, true), "Farther", "map_out"); tell.call(UI.signed("me", "", func(): hud.chart.find(w.player.p2()); hud._redraw_map(), false, true), "Where you are", "")
	v.position = Vector2(Chart.SIDE - 38.0 - 10.0, 10.0)
