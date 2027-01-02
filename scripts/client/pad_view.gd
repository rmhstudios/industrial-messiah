class_name PadView
extends CanvasLayer
## What a highlight adds on screen: the ring around the control, what the buttons or keys do in this window, the note a
## mouse would get by pointing, and for a controller letters to type with. None of it shows while the mouse is in use.

const LOW := ["1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm.:-"]; const HIGH := ["!?,;()/+&@", "QWERTYUIOP", "ASDFGHJKL\"", "ZXCVBNM.:_"]
var block := Control.new(); var pen := Control.new(); var bar := UI.tag(); var keys := UI.Keys.make("", UI.NOTE); var tip := UI.tag(); var tip_l := UI.label("", UI.NOTE)
var board := UI.Plate.new(Vector4(24, 20, 24, 22), {cut = Vector4(18, 18, 18, 18)}); var line := UI.label("", UI.LEAD, UI.AMBER, "body", 500); var edit: LineEdit; var _done: Callable; var _no: Callable; var _was := ""; var _up := false; var _btns: Array = []
var _r := Rect2(); var _beat := 0.0

func _ready() -> void:
	layer = 20; process_mode = Node.PROCESS_MODE_ALWAYS;
	block.set_anchors_preset(Control.PRESET_FULL_RECT); block.visible = false; add_child(block)   # the hidden mouse pointer must not light up buttons
	pen.set_anchors_preset(Control.PRESET_FULL_RECT); pen.mouse_filter = Control.MOUSE_FILTER_IGNORE; pen.draw.connect(_ring)
	var c := UI.v(8); board.add_child(c); var top := UI.h(8); c.add_child(top); line.custom_minimum_size = Vector2(528, 30); line.clip_text = true; line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; var lw := UI.lit(Vector2(12, 6)); lw.add_child(line); top.add_child(lw)
	for i in 4: var row := UI.h(8); c.add_child(row); for k in 10: var b := UI.button(LOW[i][k], _type.bind(i, k), false, UI.TEXT); b.custom_minimum_size = Vector2(48, 40); row.add_child(b); _btns.append(b)
	var r := UI.h(8); c.add_child(r); for q in [["Shift", _shift, 104], ["Space", _put.bind(" "), 216], ["Delete", _del, 104], ["Done", shut.bind(true), 104, true]]: var b := UI.button(q[0], q[1], q.size() > 3, UI.NOTE); b.custom_minimum_size = Vector2(q[2], 40); r.add_child(b)
	board.set_meta("slot", "board"); board.set_meta("first", _btns[10]); board.visible = false; tip.add_child(tip_l); bar.add_child(keys)
	for n in [board, bar, tip]: n.mouse_filter = Control.MOUSE_FILTER_IGNORE; n.visible = false; add_child(n)
	add_child(pen)

var _new := true
func jump() -> void: _r = Rect2(); _new = true
func pulse() -> void: _beat = 1.0
## The highlighted control has changed.
func told() -> void:
	_new = true
	var t := Pad.at.tooltip_text if is_instance_valid(Pad.at) else ""; tip_l.text = t; tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if t.length() > 50 else TextServer.AUTOWRAP_OFF; tip_l.custom_minimum_size.x = 340 if t.length() > 50 else 0; tip.reset_size()

func _process(dt: float) -> void:
	var r := Pad.root() if Pad.lit() else null; bar.visible = r != null; pen.visible = r != null and is_instance_valid(Pad.at); tip.visible = pen.visible and tip_l.text != ""; if r == null: return
	if board.visible and not is_instance_valid(edit): board.visible = false; return
	var S := pen.size; var w := r.get_global_rect()
	if _new or Engine.get_process_frames() % 12 == 0: _new = false; keys.text = _says(r); bar.reset_size()
	var y := w.end.y + 8.0; if y + bar.size.y > S.y - 4.0: y = w.position.y - bar.size.y - 8.0 if w.position.y > bar.size.y + 12.0 else S.y - bar.size.y - 10.0
	bar.position = Vector2((S.x - bar.size.x) * 0.5, y); board.position = Vector2((S.x - board.size.x) * 0.5, S.y - board.size.y - bar.size.y - 24.0)
	if not pen.visible: return
	var q := Pad.at.get_global_rect(); _r = q if _r.size == Vector2.ZERO else Rect2(_r.position.lerp(q.position, 1.0 - exp(-dt * 38.0)), _r.size.lerp(q.size, 1.0 - exp(-dt * 38.0))); _beat = maxf(0.0, _beat - dt * 5.0); pen.queue_redraw()
	if tip.visible: tip.position = Vector2(clampf(q.get_center().x - tip.size.x * 0.5, 8.0, S.x - tip.size.x - 8.0), bar.position.y - tip.size.y - 6.0 if bar.position.y < w.position.y else (q.position.y - tip.size.y - 12.0 if q.position.y > tip.size.y + 20.0 else q.end.y + 12.0))
func _ring() -> void:
	var r := _r.grow(4.0 - _beat * 4.0); var sc := Pad.scroll_of(Pad.at) if is_instance_valid(Pad.at) else null; if sc: r = r.intersection(sc.get_global_rect().grow(5.0)); if r.size.y < 4.0 or r.size.x < 4.0: return
	var c := 9.0; var p := r.position; var e := r.end   # corner irons in lamp light, with a dark edge for bright cards
	for q in [[4.6, UI.INK], [2.2, UI.AMBER]]: pen.draw_polyline(PackedVector2Array([p + Vector2(c, 0), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), Vector2(e.x, e.y - c), e - Vector2(c, 0), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c), p + Vector2(0, c), p + Vector2(c, 0)]), q[1], q[0], true)
func _says(r: Control) -> String:
	if Pad.keys: return _says_keys()
	if board.visible: return "{a} type     {x} delete     {y} space     {lb} shift     {start} done     {b} cancel"
	var t := "{ls} move     {rs} zoom     " if r.has_meta("pan") else ""; if Pad.at is Slider or Pad.at is OptionButton: t += "{sides} change     "
	else: t += "{a} switch     " if Pad.at is UI.Switch else "{a} choose     "
	if Pad.search(): t += "{l3} search     "
	if is_instance_valid(Pad.at) and Pad.at.has_meta("also"): t += "{x} %s     " % Pad.at.get_meta("also").tooltip_text.to_lower()
	if is_instance_valid(Pad.at) and Pad.at.has_meta("mark"): t += "{y} favourite     "
	if Pad.tabs(): t += "{lb}{rb} tabs     "
	if Pad.rolls(): t += "{rs} scroll     "
	if r.get_meta("turns", false): t += "{lt}{rt} windows     "
	var out: String = r.get_meta("back", "close"); return (t + ("{b} " + out if out != "" else "")).strip_edges()

## The same for the keys. Names in capitals are no actions, so they are written as they stand.
func _says_keys() -> String:
	var at := Pad.at if is_instance_valid(Pad.at) else null; var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit and f.is_editing(): return "{TAB} next     {ESC} leave the field"
	var t := "{ENTER} %s     {TAB} next     " % ("type" if at is LineEdit else "switch" if at is UI.Switch else "choose")
	if at is Slider or at is OptionButton: t = "{LEFT} {RIGHT} change     {TAB} next     "
	if at and at.has_meta("also"): t += "{SHIFT} {ENTER} %s     " % at.get_meta("also").tooltip_text.to_lower()
	if at and at.has_meta("mark"): t += "{favourite} favourite     "
	if Pad.tabs(): t += "{CTRL} {TAB} tabs     "
	if Pad.rolls(): t += "{PGUP} {PGDN} scroll     "
	return t.strip_edges()

# ---------------------------------------------------------------- letters
func open(e: LineEdit, done: Callable, no: Callable) -> void:
	edit = e; _done = done; _no = no; _was = e.text; board.visible = true; if _up: _shift()
	_show()
## keep: false puts the old text back.
func shut(keep: bool) -> void:
	if not board.visible: return
	board.visible = false; if not is_instance_valid(edit): return
	if not keep:
		edit.text = _was; edit.text_changed.emit(_was); if _no.is_valid(): _no.call()
	elif not Pad.on: edit.grab_focus(); edit.caret_column = edit.text.length()   # a hand on the keyboard: go on typing there
	elif _done.is_valid(): _done.call(edit.text)
func key(b: String) -> bool:
	match b:
		"x": _del()
		"y": _put(" ")
		"lb", "rb": _shift()
		"start": shut(true)
		"b": shut(false)
		"back", "lt", "rt": pass
		_: return false
	return true
func _show() -> void: line.text = (edit.text if edit.text != "" else "") + "|"
func _write(t: String) -> void:
	if edit.max_length > 0: t = t.left(edit.max_length)
	edit.text = t; edit.text_changed.emit(t); _show(); Sfx.play("click", null, 0.4)
func _put(c: String) -> void: _write(edit.text + c)
func _del() -> void: _write(edit.text.left(-1))
func _type(i: int, k: int) -> void: _put((HIGH if _up else LOW)[i][k]); if _up and i > 0: _shift()
@warning_ignore("integer_division")
func _shift() -> void: _up = not _up; for i in 40: _btns[i].text = (HIGH if _up else LOW)[i / 10][i % 10]
