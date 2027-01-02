extends Page
## The large map and its legend, and the pointer on it. Moving and turning it is the hud's, see `hud.chart`.

const TOUCH := 11.0 ## pixels from the middle of a mark that still count as on it


func size() -> Vector2:
	return Vector2(1192, 726)


func key() -> String:
	var s := w.st
	return "%s%d%s" % [s.claims, s.level, hud.land_now()]


func keeps() -> bool:
	return true


func draw(c: Control) -> void:
	hud.making.win.set_meta("pan", hud.pan)
	var ways := UI.h(8)
	var fleet := UI.button("Harvesters", hud.open.bind("orders"))
	ways.add_child(UI.button("Pins", hud.open.bind("pins")))
	ways.add_child(fleet)
	hud.live.append(func(): fleet.visible = w.st.techs.has("harvester"))
	hud.live.back().call()
	var charters := func():
		hud.pages.market.tab = 3
		hud.open("market")
	ways.add_child(UI.button("Charters", charters))
	var there := hud.land_now()
	var deep := there != ""
	hud.chart.over(hud.land_span())
	hud.header(c, { caverns = "The caverns", clouds = "The clouds" }.get(there, "The garden"), ways)
	var row := UI.h(20)
	c.add_child(row)
	var sheet := Control.new()
	sheet.custom_minimum_size = Vector2(600, 600)
	sheet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sheet.clip_contents = true
	row.add_child(sheet)
	var ground := hud.land_rect(Vector2(600, 600), true)
	ground.show_behind_parent = true
	sheet.add_child(ground)
	sheet.draw.connect(_draw_map.bind(sheet))
	sheet.gui_input.connect(_touch_map.bind(sheet))
	hud.live.append(sheet.queue_redraw)
	_map_buttons(sheet)
	var side := UI.v(8)
	row.add_child(side)
	var two := UI.h(28)
	side.add_child(two)
	var left := UI.v(8)
	if not deep:
		two.add_child(left)
	var layers: VBoxContainer = w.feature("layers").column()
	two.add_child(layers)
	if not deep:
		w.feature("boons").list(layers, _legend)
	if not deep:
		for erg in range(Data.ERGS.size()).filter(w.spice.bears):
			var entry := UI.h(12)
			left.add_child(entry)
			var ring := UI.Ring.new(44)
			ring.color = UI.SPICE if w.claims[erg] else UI.DIM
			entry.add_child(ring)
			hud.live.append(
					func():
						ring.value = minf(1.0, w.st.left[erg] / w.spice.nat.erg_total(erg))
						ring.text = "%d" % ceilf(ring.value * 100),
			)
			hud.live.back().call()
			var words := UI.v(0)
			entry.add_child(words)
			words.add_child(UI.label(Data.ERGS[erg].name, 15, UI.BONE if w.claims[erg] else UI.DIM, "body", 500))
			var claim := "Claimed"
			if not w.claims[erg]:
				var price: String = UI.short(Data.charter_cost(erg, w.crew))
				claim = "Charter ◎ %s, %s" % [price, Data.PROPHECIES[Data.ERGS[erg].level].title]
			words.add_child(UI.label(claim, 13, UI.DIM))
	side.add_child(UI.gap())
	for entry in [
		["crew", "Crew", UI.EYES],
		["harvester", "Harvester", UI.SPICE],
		["foe", "Serpent or raider", UI.BAD],
		["deep", "Deep grass", UI.WATER],
	].filter(func(entry): return not deep or entry[0] == "crew"):
		var line := UI.h(8)
		var mark: Control = _legend(entry[0], entry[2])
		line.add_child(mark)
		line.add_child(UI.label(entry[1], 13, UI.DIM))
		side.add_child(line)
	for f: Feature in [w.features[there]] if deep else w.features.values():
		f.map_side(side)


func _legend(what: String, col: Color) -> Control:
	var shape: int = {
		"harvester": Hues.SHAPES.square,
		"foe": Hues.SHAPES.diamond,
		"crew": Hues.SHAPES.round,
	}.get(what, -1)
	if not Hues.signs or shape < 0:
		var d := ColorRect.new()
		d.color = col
		d.custom_minimum_size = Vector2(9, 9)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return d
	return Hues.swatch(
			12.0,
			12.0,
			func(c: Control) -> void: Hues.pip(c, c.size * 0.5, 4.5 if shape == 0 else 4.0, col, shape)
	)


func _draw_map(sheet: Control) -> void:
	var land: ShaderMaterial = (sheet.get_child(0) as ColorRect).material
	hud.set_sheet(land)
	land.set_shader_parameter("at", (hud.chart.at - hud.chart.mid) / hud.chart.land + Vector2(0.5, 0.5))
	land.set_shader_parameter("span", 1.0 / hud.chart.zoom)
	land.set_shader_parameter("yaw", hud.chart.yaw)
	var metre := hud.chart.scale()
	var spot := hud.chart.spot
	for f: Feature in w.features.values():
		f.on_map(sheet, spot, metre)
	for erg in range(Data.ERGS.size()).filter(w.spice.bears):
		var middle: Vector2 = spot.call(Data.erg_center(erg))
		var radius: float = Data.ERGS[erg].r * metre
		var fill: float = w.st.left[erg] / w.spice.nat.erg_total(erg)
		sheet.draw_circle(middle, radius, Color(UI.SPICE, 0.08 + 0.26 * fill), true, -1, true)
		sheet.draw_arc(middle, radius, 0, TAU, 64, Color(UI.INK, 0.6), 3.0, true)
		sheet.draw_arc(middle, radius, 0, TAU, 64, UI.SPICE if w.claims[erg] else UI.BONE, 1.4, true)
		hud.draw_name(sheet, middle, String(Data.ERGS[erg].name), 13, UI.BONE)
	for i in w.terrain.deeps.size():
		var middle: Vector2 = spot.call(w.terrain.deeps[i])
		sheet.draw_arc(middle, Data.DEEP_R * metre, 0, TAU, 48, Color(UI.INK, 0.6), 3.0, true)
		sheet.draw_arc(middle, Data.DEEP_R * metre, 0, TAU, 48, UI.WATER, 1.4, true)
		hud.draw_name(sheet, middle, Data.DEEPS[i], 13, UI.EYES.darkened(0.42))
	w.feature("layers").plot(sheet, spot, metre)
	for e in w.ents.view.values():
		if (
				e.sub != "young"
				and not w.feature("wrath").hides(e)
				and (e.kind != "wreck" or e.pos.distance_to(w.player.p2()) < 260.0 or e.hopper)
		):
			Hues.pip(
					sheet,
					spot.call(e.pos),
					4.0 if e.kind == "worm" else 2.6,
					UI.SPICE if e.kind in hud.FRIENDS else (UI.GOOD if e.kind == "guard" else UI.BAD),
					hud.sign_shape(e.kind)
			)
	for f: Feature in w.features.values():
		f.map(sheet, spot)
	for peer in hud.seen():
		var person: Dictionary = w.ents.people[peer]
		var at: Vector2 = spot.call(hud.map_level(Vector2(person.pos.x, person.pos.z)))
		var ahead := Vector2(-sin(person.yaw), -cos(person.yaw)).rotated(hud.chart.yaw)
		var arrow := PackedVector2Array(
				[
					at + ahead * 9.0,
					at - ahead * 6.0 + ahead.orthogonal() * 6.0,
					at - ahead * 2.5,
					at - ahead * 6.0 - ahead.orthogonal() * 6.0,
					at + ahead * 9.0,
				]
		)
		sheet.draw_colored_polygon(arrow.slice(0, 4), UI.BONE if peer == w.my_id else UI.EYES)
		sheet.draw_polyline(arrow, UI.INK, 1.4, true)


## The pointer on the map. What features offer in `spots` can be read and pressed, the nearest first. A press on
## anything else is one on the ground there.
func _touch_map(event: InputEvent, sheet: Control) -> void:
	if (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	):
		var notches: float = event.factor if event.factor > 0.0 else 1.0
		var inward := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		hud.chart.closer(pow(1.25, notches * inward), event.position)
	elif event is InputEventMagnifyGesture:
		hud.chart.closer(event.factor, event.position)
	elif event is InputEventPanGesture:
		hud.chart.move(event.delta * 12.0)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			hud.chart.take(event.position)
			sheet.accept_event()
			return
		var press := hud.chart.drop()
		sheet.accept_event()
		sheet.mouse_default_cursor_shape = Control.CURSOR_ARROW
		if press:
			_press_map(event.position)
		return
	elif event is InputEventMouseMotion:
		if hud.chart.held() and not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			hud.chart.drop() # it was let go over something else
		if hud.chart.held():
			hud.chart.pull(event.position)
		var best := _spot_at(event.position) if not hud.chart.pulled else []
		sheet.tooltip_text = best[1] if best else ""
		var shape := Control.CURSOR_POINTING_HAND if best else Control.CURSOR_ARROW
		sheet.mouse_default_cursor_shape = Control.CURSOR_DRAG if hud.chart.pulled else shape
		if not hud.chart.pulled:
			return
	else:
		return
	sheet.accept_event()
	hud.redraw_map()


func _spot_at(px: Vector2) -> Array:
	var best := []
	var least := TOUCH
	for f: Feature in w.features.values():
		for q: Array in f.spots():
			var d := px.distance_to(hud.chart.spot(q[0]) + (q[3] if q.size() > 3 else Vector2.ZERO))
			if d < least:
				least = d
				best = q
	return best


func _press_map(px: Vector2) -> void:
	if w.feature("tasks").choosing():
		w.feature("tasks").touched(hud.chart.place(px))
		return # the place of a task, whatever lies there
	var best := _spot_at(px)
	if best:
		best[2].call()
		return
	if hud.land_now() == "":
		for f: Feature in w.features.values():
			if f.touched(hud.chart.place(px)):
				return # pins are for the garden


## In its corner: which way is north, closer, farther, you.
func _map_buttons(sheet: Control) -> void:
	var column := UI.v(6)
	sheet.add_child(column)
	var tell := func(button: Button, text: String, action: String) -> void:
		button.custom_minimum_size = Vector2(38, 38)
		column.add_child(button)
		button.tooltip_text = text
		var say := func(): button.tooltip_text = text if action == "" else "%s   %s" % [text, Binds.hint(action)]
		button.mouse_entered.connect(say) # the window is kept, the key may have moved since
	var turn := UI.button("", hud.turn_map)
	tell.call(turn, "Turns with you, or north up", "map_turn")
	var needle := Chart.Needle.new()
	needle.chart = hud.chart
	needle.set_anchors_preset(Control.PRESET_FULL_RECT)
	needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn.add_child(needle)
	hud.live.append(needle.queue_redraw)
	var step := func(by: float) -> void:
		hud.chart.closer(by)
		hud.redraw_map()
	tell.call(UI.signed("closer", "", step.bind(1.5), false, true), "Zoom in", "map_in")
	tell.call(UI.signed("farther", "", step.bind(1.0 / 1.5), false, true), "Zoom out", "map_out")
	tell.call(
			UI.signed(
					"me",
					"",
					func():
						hud.chart.find(w.player.p2())
						hud.redraw_map(),
					false,
					true
			),
			"Where you are",
			""
	)
	column.position = Vector2(Chart.SIDE - 38.0 - 10.0, 10.0)
