extends Feature
## The question the crew is asked, on the left edge. A digit answers it once, after that digits are weapons again. A pointer that is
## free or the controller may still change the answer.

const WIDE := 256.0; const READ := 0.8   ## READ: seconds it has to be in sight before a digit answers it. Until then a digit is the weapon you meant
var panel := UI.Plate.new(Vector4(34, 12, 18, 14), {cut = Vector4(0, 16, 16, 0), bar = UI.COPPER, bar_w = 15.0})
var key := ""; var may := false; var picked := -1; var options: Array = []; var gone: Array = []; var open_: bool: get = _is_open
var _title: Label; var _rows := []; var _line := Control.new(); var _run := UI.line(); var _pad := UI.Keys.make("{vote}", 15); var _left := 0.0; var _all := 1.0; var _back := [false, false]   ## _back: pointer or controller are at it
var _won := -1; var _told := []; var _after := 0.0; var _read := 0.0   ## _told: per option the names behind it, once it is over

func _is_open() -> bool: return key != ""
func _ready() -> void:
	var c := UI.v(4); panel.add_child(c); _title = UI.wrap(UI.title("", 24), WIDE); _title.add_theme_constant_override("line_spacing", -12); c.add_child(_title)
	for i in 9: _rows.append(_row(i)); c.add_child(_rows[i].box)
	_line.custom_minimum_size = Vector2(WIDE, 4); _line.mouse_filter = Control.MOUSE_FILTER_IGNORE; _run.color = UI.SPICE; _run.size.y = 3.0; _line.add_child(_run); c.add_child(_line); c.add_child(_pad)
	panel.visible = false; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; w.hud._pin(panel, 0, 0.5, Vector2(-8, 0), Vector2(308, 0), w.hud.root); Pad.changed.connect(_lay)
func _row(i: int) -> Dictionary:
	var box := UI.v(0); var b := Button.new(); b.custom_minimum_size = Vector2(WIDE, 32); b.focus_mode = Control.FOCUS_NONE; b.pressed.connect(_choose.bind(i)); box.add_child(b)
	var h := UI.h(8); h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0); h.offset_left = 10.0; h.offset_right = -6.0; h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h)
	var k := UI.Keys.make("{%d}" % (i + 1), 14); h.add_child(k); var l := UI.label("", 18, UI.BONE, "body", 600); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(l)
	var m := UI.h(0); m.mouse_filter = Control.MOUSE_FILTER_IGNORE; var air := Control.new(); air.custom_minimum_size.x = 12.0; m.add_child(air); var n := UI.wrap(UI.label("", 16, UI.DIM), WIDE - 12.0); m.add_child(n); box.add_child(m)
	return {box = box, b = b, h = h, k = k, l = l, n = n, names = m}

func on(m: String, d: Variant) -> bool:
	if m == "vote": key = d[0]; options = d[2]; gone = []; may = d[4]; picked = -1; _read = 0.0; _left = d[3]; _all = maxf(_left, 0.1); _told = []; _won = -1; _title.text = d[1]; _lay(); panel.modulate.a = 0.0; panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.28); return true
	if m == "vote_left":   # somebody left or stays out of it
		if d[0] != key: return true
		gone = d[1]; may = d[2]; if picked in gone or not may: picked = -1
		if not may: _let_go()
		_look(); _lay(); return true
	if m != "vote_end": return false
	if d[0] != key: return true   # asked before you came
	key = ""; _let_go(); if d[1] == -2: _lay(); return true
	_won = d[1]; _after = Data.VOTE_SHOWN; _told = options.map(func(_o): return []); for q in d[2]: if q[1] >= 0: _told[q[1]].append(q[0])
	Sfx.play("note"); _look(); _lay(); return true
func _choose(i: int) -> void:
	if not open_ or not may or i in gone: return
	picked = i; Sfx.play("click"); Net.send("vote", [key, i]); _let_go(); _look(); _lay()
## Nobody answers what they cannot see: a large page or the closing screen lies on it, a window for a moment.
func _covered() -> bool:
	if w.hud.covered: return true
	for c in [w.hud.win, w.hud.over, w.hud.last]: if is_instance_valid(c) and c.is_visible_in_tree() and c.get_index() > panel.get_index() and c.get_global_rect().intersects(panel.get_global_rect()): return true
	return false
func _let_go() -> void: if w.hud.aside == panel: w.hud.lead(null)

## Before Player, whose digits draw weapons.
func _input(e: InputEvent) -> void:
	if picked >= 0 or not hears() or not (e is InputEventKey and e.pressed and not e.echo) or w.hud.chat.visible or get_viewport().gui_get_focus_owner() is LineEdit: return
	var i: int = e.physical_keycode - KEY_1; if i >= 0 and i < options.size() and not i in gone: get_viewport().set_input_as_handled(); _choose(i)
## Something to answer, and it can be seen.
func asks() -> bool: return open_ and may and panel.is_visible_in_tree() and not _covered()
func hears() -> bool: return _read >= READ and asks()
func command(a: String) -> bool:
	if a != "vote" or not asks(): return false
	w.hud.lead(panel); _look(); return true

## Once you have chosen only that remains, until pointer or controller come back to it.
func _lay() -> void:
	var over := not _told.is_empty(); var whole := picked < 0 or over or _back.has(true); panel.visible = open_ or over
	for i in _rows.size():
		var r: Dictionary = _rows[i]; r.box.visible = i < options.size() and not i in gone and (whole or i == picked); if not r.box.visible: continue
		var can := open_ and may; r.l.text = options[i]; r.l.add_theme_color_override("font_color", UI.AMBER if over and i == _won else UI.BONE); r.k.visible = can and picked < 0 and not Pad.on; r.h.offset_left = 6.0 if r.k.visible else (0.0 if not can else 16.0)
		r.b.custom_minimum_size.y = 26.0 if over else 32.0; UI.faces(r.b, i == picked and not over); if not can: r.b.add_theme_stylebox_override("normal", UI.clear_box())
		r.b.mouse_filter = Control.MOUSE_FILTER_STOP if can else Control.MOUSE_FILTER_IGNORE; r.n.text = ", ".join(_told[i]) if over else w.feature("flood").says(key, i); r.names.visible = r.n.text != ""
	_line.visible = not over; _pad.visible = open_ and may and Pad.on and not _back[1]; if not panel.visible: w.hud.crowded = false
	panel.reset_size.call_deferred()
func step(dt: float) -> void:
	if not panel.visible: return
	if _read < READ and asks(): _read += dt
	if open_: _left = maxf(0.0, _left - dt); _run.size.x = WIDE * _left / _all
	elif _after > 0.0: _after -= dt; if _after <= 0.0: _told = []; _lay(); return
	_look(); var hud = w.hud
	if hud.win != null and panel.get_index() < hud.win.get_index(): panel.move_to_front()   # or nobody could click it
	_place()
func _look() -> void:
	var c := get_viewport().gui_get_hovered_control(); var now := [w.hud.win != null and c != null and (c == panel or panel.is_ancestor_of(c)), w.hud.aside == panel]; if now != _back: _back = now; _lay()
## At half height, but neither over the goal nor over the news below. On a small picture the goal makes way for a long list.
func _place() -> void:
	var hud = w.hud; var room: float = hud.root.size.y; var top := 16.0; var low := room - 16.0
	if hud.win == null: for c: Control in [hud.obj_card, hud.pin_card, hud.deal_card, w.feature("demands").card, w.feature("council").card]: if c.visible: top = maxf(top, c.position.y + c.size.y + 10.0)
	if hud.toasts.get_child_count(): low = hud.toasts.position.y + hud.toasts.get_child(0).position.y - 10.0
	var tight := top + panel.size.y > room - 16.0; hud.crowded = tight and hud.win == null; var k := 1.0
	if tight: top = hud.obj_card.position.y if hud.win == null else 16.0; k = clampf((room - 16.0 - top) / panel.size.y, 0.7, 1.0)   # where the goal hangs, clear of the lintel
	panel.scale = Vector2.ONE * k; panel.position.y = maxf(top, minf((room - panel.size.y * k) * 0.5, low - panel.size.y * k))
## Nine rows with every letter, for a moment behind the cover.
func warm(_stand: Node3D) -> void:
	var all := ""; for i in range(32, 127): all += char(i)
	key = "warm"; options = range(9).map(func(i): return all.substr(i * 11, 11)); _title.text = all; may = true; _lay()
	for i in 4: await get_tree().process_frame
	if key == "warm": _told = options.map(func(o): return [o]); key = ""; _lay(); await get_tree().process_frame; if not open_: _told = []; _lay()
