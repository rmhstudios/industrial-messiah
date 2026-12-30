extends CanvasLayer
## The window of the console, see scripts/console.gd: moved by its band, pulled larger at its corner, over everything there is. It shows the log
## of `con` a few rows a picture, so that thousands at once make nobody wait.

const LEAST := Vector2(480, 328); const FIRST := Vector2(900, 548); const EDGE := 12.0   ## EDGE: its shadow needs that much
const BATCH := 60; const ROWS := 12; const ROW := 26.0   ## rows of log a picture, rows of the list, and how high one is
var con; var up := false; var root := Control.new(); var win := UI.frame(); var text := UI.journal(); var entry := UI.edit("", "", func(_t): _wrote()); var grip := UI.Grip.new()
var list := UI.tag(Vector4(8, 8, 8, 8)); var bar := VScrollBar.new(); var _btns: Array[Button] = []; var _names: Array[Label] = []; var _worth: Array[Label] = []
var _grab := Vector2.INF; var _fade: Tween

func _ready() -> void:
	layer = 110; process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 1000; root.theme = UI.theme(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root); root.add_child(win); root.resized.connect(_lay)
	var v := UI.v(12); win.add_child(v); var head: HBoxContainer = load("res://scripts/client/hud.gd").head(v, "Console"); head.get_child(0).mouse_filter = Control.MOUSE_FILTER_IGNORE; var x := UI.button("✕", con.close); x.custom_minimum_size = Vector2(40, 36); head.add_child(x)
	var field := UI.lit(Vector2(12, 8)); field.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(field); var inner := MarginContainer.new(); field.add_child(inner); inner.add_child(text); inner.add_child(spare); spare.visible = false; var r := UI.h(10); v.add_child(r); entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL; entry.custom_minimum_size.x = 100; entry.context_menu_enabled = false; entry.keep_editing_on_text_submit = true; entry.add_theme_font_override("font", UI.font("num", 500)); entry.add_theme_font_size_override("font_size", 14); r.add_child(entry); r.add_child(UI.button("Submit", submit, true))
	field.resized.connect(func(): inner.add_theme_constant_override("margin_top", int(fmod(field.size.y - 16.0, UI.font("num", 500).get_height(14)))))   # whole rows, or the first would be cut through
	for c: Control in [r, entry]: c.item_rect_changed.connect(func(): if list.visible: _put_list())
	win.gui_input.connect(_move); grip.gui_input.connect(_pull); root.add_child(grip); root.add_child(list); list.gui_input.connect(_wheel); var side := UI.h(0); list.add_child(side); var l := UI.v(0); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; side.add_child(l)
	UI.thin(bar); bar.step = 1.0; bar.value_changed.connect(func(x): _top = int(x); _put_list()); side.add_child(bar)
	for i in ROWS:
		var b := UI.button("", _click.bind(i)); b.custom_minimum_size.y = ROW; l.add_child(b); _btns.append(b)
		for q in [[_names, UI.BONE], [_worth, UI.DIM]]:
			var n := UI.label("", 14, q[1], "num", 500); n.set_anchors_preset(Control.PRESET_FULL_RECT); n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; n.offset_left = 14.0; n.offset_right = -10.0; b.add_child(n); q[0].append(n)
		_worth[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _worth[i].anchor_left = 1.0
	_see(false)
func _see(x: bool) -> void: root.visible = x; list.visible = false
## Shown once so faintly that nobody sees it, while the menu comes up: its letters are drawn by the time a key asks for them.
func warm() -> void:
	var all := ""; for i in range(32, 127): all += char(i)
	var l := UI.label(all + "✕…", 14, UI.BONE, "num", 500); root.add_child(l); _see(true); root.modulate.a = 0.01; _lay(); for i in 3: await get_tree().process_frame
	l.queue_free(); if not up: _see(false); root.modulate.a = 1.0
## Its keys come from Con. `_was`: who had them before.
var _was: Control
func rise() -> void:
	_was = get_viewport().gui_get_focus_owner(); up = true; _dead = true; _held.clear(); _hi = con.past.size(); entry.text = ""; _rows = []; _see(true); _lay(); entry.edit()
	if _fade: _fade.kill()
	root.modulate.a = 0.0; _fade = create_tween().set_ignore_time_scale(); _fade.tween_property(root, "modulate:a", 1.0, 0.12)
func sink() -> void:
	up = false; _grab = Vector2.INF; entry.release_focus(); text.release_focus(); _see(false); if is_instance_valid(_was) and _was.is_visible_in_tree() and _was.focus_mode != Control.FOCUS_NONE and not Pad.on: _was.grab_focus()
	_was = null
func _process(_dt: float) -> void: if up: con.hold(); _fill()

# ---------------------------------------------------------------- the log
## Taking the oldest rows out of a label that holds thousands costs 3 ms for each, the last ones nothing. So when it has half as many again as are kept, a second one is
## filled behind it, a few rows a picture, and takes its place.
var spare := UI.journal(); var _at := 0; var _n := 0; var _at2 := -1; var _n2 := 0   ## the row of the log that comes next, and how many stand there. _at2: the same for the spare one, -1: it rests
func wipe() -> void: text.clear(); _n = 0; _at = con.total; _rest()
func _rest() -> void: _at2 = -1; _n2 = 0
func _drain() -> void:
	if spare.get_paragraph_count() <= 300: spare.clear()
	else: for i in 300: spare.remove_paragraph(spare.get_paragraph_count() - 1, true)   # all of it at once takes as long as three pictures
func _fill() -> void:
	var first: int = con.total - con.log.size(); if _at < first: text.clear(); _n = 0; _at = first; _rest()
	var last := mini(con.total, _at + BATCH); _n += _add(text, _n, _at, last); _at = last; if _at2 < 0 and spare.get_total_character_count(): _drain(); return
	if _n < con.KEEP * 1.5: return
	if _at2 < first: spare.clear(); _n2 = 0; _at2 = first; spare.size = text.size
	last = mini(_at, _at2 + BATCH); _n2 += _add(spare, _n2, _at2, last); _at2 = last; spare.get_content_height()   # laid out now, not all of it when it is first seen
	if _at2 < _at or _n < con.KEEP * 3 and (not _low() or text.get_selected_text() != ""): return   # not while somebody reads or marks
	var had := text.has_focus(); var t := text; text = spare; spare = t; _n = _n2; text.visible = true; spare.visible = false; _rest(); if had: text.grab_focus()
	_roll(INF)
func _add(l: RichTextLabel, n: int, from: int, to: int) -> int:
	var first: int = con.total - con.log.size()
	for i in range(from, to):
		var q: Array = con.log[i - first]; if n + i - from: l.newline()
		l.push_color(UI.SAYS.get(q[1], UI.BONE)); l.add_text(q[0]); l.pop()
	return to - from
func _low() -> bool: var b := text.get_v_scroll_bar(); return b.value >= b.max_value - b.page - 2.0
func _roll(k: float) -> void: var b := text.get_v_scroll_bar(); b.value = b.max_value if k == INF else b.value + b.page * k   ## in pages. INF: to the end

# ---------------------------------------------------------------- where it stands
## Wholly on the picture, however small that is.
static func fit(r: Rect2, room: Vector2) -> Rect2:
	var most := (room - Vector2.ONE * EDGE * 2.0).max(Vector2.ONE); if not r.has_area(): r.size = FIRST.min(most); r.position = (room - r.size) * Vector2(0.5, 0.45)   # at 1600 x 900 below the plate at the top of the picture
	r.size = r.size.clamp(LEAST.min(most), most); r.position = r.position.clamp(Vector2.ONE * EDGE, room - Vector2.ONE * EDGE - r.size); return r
func _lay() -> void:
	if not root.visible: return
	var r := fit(con.place, root.size); win.position = r.position; win.size = r.size; grip.position = r.end - grip.size; _put_list()
func _put(r: Rect2) -> void: con.place = fit(r, root.size); con._dirty = true; _lay()
func _move(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _grab = e.position if e.pressed and e.position.y < UI.HEAD else Vector2.INF
	elif e is InputEventMouseMotion:
		win.mouse_default_cursor_shape = Control.CURSOR_MOVE if _grab.is_finite() or e.position.y < UI.HEAD else Control.CURSOR_ARROW
		if _grab.is_finite(): _put(Rect2(win.position + e.position - _grab, win.size))
func _pull(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _grab = grip.size - e.position if e.pressed else Vector2.INF
	elif e is InputEventMouseMotion and _grab.is_finite(): var end: Vector2 = (grip.position + e.position + _grab).min(root.size - Vector2.ONE * EDGE); _put(Rect2(win.position, (end - win.position).max(LEAST.min(root.size - Vector2.ONE * EDGE - win.position))))

# ---------------------------------------------------------------- keys
var _held := {}; var _dead := false; const SIGNS := "^`´¨°~¸"   ## _held: went down since it is up, so what repeats is meant for it. _dead: on many keyboards the key that opens it waits for a letter to stand on
func key(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed: con.let_go(e)
	if not e is InputEventKey: return
	if con.its_key(e): _done(); if e.pressed and not e.echo: con.close()
	if not up or con.its_key(e): return
	var code: int = con._code(e); if not e.pressed: _held.erase(code); con.let_go(e); return
	if e.echo and not _held.has(code): _done(); return
	_held[code] = true; var f := get_viewport().gui_get_focus_owner(); var cmd: bool = e.is_command_or_control_pressed(); var k: int = e.keycode if e.keycode else e.physical_keycode
	if f != entry and (f != text or e.unicode > 31 and not cmd or cmd and not k in [KEY_C, KEY_A, KEY_CTRL, KEY_META]): entry.edit()
	match k:
		KEY_ESCAPE:
			if list.visible: _rows = []; _put_list()
			else: con.close()
		KEY_ENTER, KEY_KP_ENTER: submit()
		KEY_TAB: _step(-1 if e.shift_pressed else 1)
		KEY_UP: _arrow(-1)
		KEY_DOWN: _arrow(1)
		KEY_PAGEUP: _roll(-0.9)
		KEY_PAGEDOWN: _roll(0.9)
		KEY_C when cmd and not entry.has_selection() and text.get_selected_text() != "": DisplayServer.clipboard_set(text.get_selected_text())
		_: if not _dead or e.unicode < 32 or not _bare(e, k): return
	_done()
## True: the letter is dealt with. The sign of the key that opened it is neither written nor put on the first letter.
func _bare(e: InputEventKey, k: int) -> bool:
	if SIGNS.contains(char(e.unicode)): return true
	_dead = false; if e.unicode < 128 or k < KEY_A or k > KEY_Z: return false
	entry.insert_text_at_caret(char(k) if e.shift_pressed else char(k).to_lower()); _wrote(); return true
func _done() -> void: get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- the line, what completes it and what was typed before
var _rows: Array = []; var _pick := -1; var _top := 0; var _hi := 0; var _draft := ""   ## _hi: the line of `past` that stands there, its size: none. _draft: what stood there first
func _line(t: String) -> void: entry.text = t; entry.caret_column = t.length()
func submit() -> void:
	var t := entry.text; _line(""); _rows = []; _put_list(); _draft = ""; _roll(INF); con.run(t); _hi = con.past.size(); if up: entry.edit()
func _wrote() -> void: _hi = con.past.size(); _ask()
func _ask() -> void: _pick = -1; _top = 0; _part = 0.0; _rows = con.c.complete(entry.text) if entry.text.strip_edges() != "" else []; _put_list()
func _arrow(d: int) -> void:
	if list.visible: _step(d); return
	if _hi >= con.past.size(): _draft = entry.text
	_hi = clampi(_hi + d, 0, con.past.size()); _line(con.past[_hi] if _hi < con.past.size() else _draft)
func _step(d: int) -> void:
	if not list.visible: _ask()
	if _rows.is_empty(): return
	_pick = (_rows.size() - 1 if d < 0 else 0) if _pick < 0 else posmod(_pick + d, _rows.size()); _line(_rows[_pick][0]); _put_list(true)
func _click(i: int) -> void: _line(_rows[_top + i][0]); entry.edit(); _ask()
var _wide := 0.0; var _of: Array   ## what the longest of all rows needs, and the rows that was measured for. Not of those in view: the list would change under the pointer that scrolls it
const LONGEST := 12   ## rows that are measured, those with the most letters: hundreds of them would be felt at every key
var _part := 0.0   ## of a row, from wheels and pads that turn in small steps
func _wheel(e: InputEvent) -> void:
	if e is InputEventPanGesture: list.accept_event(); _slide(e.delta.y)
	elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		list.accept_event(); if e.pressed and e.button_index <= MOUSE_BUTTON_WHEEL_DOWN: _slide((3.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -3.0) * e.factor)
func _slide(d: float) -> void: _part += d; var n := int(_part); _part -= n; _top += n; _put_list()
## The list stands on the entry line and is as wide as it has to be. follow: to the row the keys are at.
func _put_list(follow := false) -> void:
	list.visible = up and not _rows.is_empty(); if not list.visible: return
	var o := entry.global_position; var n := mini(mini(ROWS, _rows.size()), int((o.y - 6.0 - EDGE - 16.0) / ROW)); if follow: _top = clampi(_top, _pick - n + 1, _pick)
	_top = clampi(_top, 0, _rows.size() - n); var fo := UI.font("num", 500); var long := func(t: String) -> float: return ceilf(fo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 1.0
	bar.visible = n < _rows.size(); bar.set_block_signals(true); bar.max_value = _rows.size(); bar.page = n; bar.value = _top; bar.set_block_signals(false)
	var beside := 16.0 + (bar.get_combined_minimum_size().x if bar.visible else 0.0)
	if not is_same(_of, _rows):
		var l := _rows.duplicate(); _of = _rows; _wide = 180.0; if l.size() > LONGEST: l.sort_custom(func(a, b): return a[0].length() + a[1].length() > b[0].length() + b[1].length())
		for q in l.slice(0, LONGEST): _wide = maxf(_wide, 24.0 + long.call(q[0]) + (14.0 + long.call(q[1]) if q[1] != "" else 0.0))
	var wide := minf(_wide, entry.size.x - beside)
	for i in ROWS:
		var b := _btns[i]; b.visible = i < n; if i >= n: continue
		var q: Array = _rows[_top + i]; _names[i].text = q[0]; _worth[i].text = q[1]; UI.row(b, _top + i == _pick)
		var w: float = 0.0 if q[1] == "" else minf(long.call(q[1]), maxf(wide * 0.45, wide - 38.0 - long.call(q[0]))); _worth[i].visible = w > 0.0; _worth[i].offset_left = -10.0 - w; _names[i].offset_right = -10.0 if w == 0.0 else -24.0 - w   # the name ends before the value
	list.size = Vector2(wide + beside, n * ROW + 16.0); list.position = Vector2(o.x, o.y - 6.0 - list.size.y)
