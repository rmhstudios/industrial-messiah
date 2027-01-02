class_name DragList extends Container
## Rows of one height, one below the other, that a hand puts into another order. A row is taken anywhere but on its buttons. With a controller or the keys its grip is
## pressed, then up and down carry it, and another press puts it down.

signal dropped(moved: bool)   ## nothing is in the hand any more, and the children stand in their order

const GAP := 6.0; const START := 6.0; const EDGE := 50.0
var held: Control                  ## the row that is in the hand
var fixed := false                 ## nothing can be moved, for only some of the rows are here
var _pressed: Control; var _at := 0.0; var _from := 0; var _easing := false; var _by_pad := false; var _paper := UI.box(Color("fff3d6"), 8)

func _init() -> void: size_flags_horizontal = Control.SIZE_EXPAND_FILL; set_process(false)
func put(row: Control, grip: Button) -> void:
	if held == null: _easing = false   # a new list lies there at once, it does not slide in
	add_child(row); row.gui_input.connect(_hand.bind(row)); row.draw.connect(func(): if row == held: row.draw_style_box(_paper, Rect2(Vector2.ZERO, row.size)))
	if grip: grip.pressed.connect(_grip.bind(row)); grip.set_meta("carry", _carry.bind(row))
	if not fixed: row.mouse_default_cursor_shape = Control.CURSOR_DRAG
func _grip(row: Control) -> void:
	if not Pad.lit(): return
	if held: drop(); return
	_by_pad = true; _lift(row)
func _high() -> float: return (get_child(0) as Control).get_combined_minimum_size().y if get_child_count() > 0 else 0.0
func _get_minimum_size() -> Vector2:
	var w := 0.0; for c: Control in get_children(): w = maxf(w, c.get_combined_minimum_size().x)
	return Vector2(w, maxf(0.0, get_child_count() * (_high() + GAP) - GAP))
func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN: for c: Control in get_children(): c.size = Vector2(size.x, _high()); c.position.x = 0.0; if not _easing: c.position.y = _home(c)
func _home(c: Control) -> float: return c.get_index() * (_high() + GAP)

func _hand(e: InputEvent, row: Control) -> void:
	if fixed or held: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _pressed = row if e.pressed else null; _at = e.position.y
	elif e is InputEventMouseMotion and _pressed == row and absf(e.position.y - _at) > START: _by_pad = false; _lift(row)
func _lift(row: Control) -> void:
	if fixed: return
	held = row; _from = row.get_index(); _pressed = null; _easing = true; row.z_index = 1; row.queue_redraw(); set_process(true); Sfx.play("click", null, 0.5)
func _carry(d: Vector2, row: Control) -> bool:
	if held != row: return false
	if d.y != 0.0: _to(row.get_index() + int(signf(d.y)))
	return true
func _to(i: int) -> void:
	i = clampi(i, 0, get_child_count() - 1); if i != held.get_index(): move_child(held, i); Sfx.play("click", null, 0.2)
func drop() -> void:
	if held == null: return
	var row := held; held = null; row.queue_redraw(); dropped.emit(row.get_index() != _from)
## Back to where it was. True if something was in the hand.
func cancel() -> bool:
	if held == null: return false
	move_child(held, _from); drop(); return true
func _process(dt: float) -> void:
	if held and not _by_pad:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): drop()
		else: follow(get_local_mouse_position().y, dt)
	var still := held == null
	for c: Control in get_children():
		if c == held and not _by_pad: continue
		var y := _home(c); c.position.y = lerpf(c.position.y, y, 1.0 - exp(-dt * 18.0)); if absf(c.position.y - y) >= 0.5: still = false; continue
		c.position.y = y; c.z_index = int(c == held)
	if held and _by_pad: var sc := _roll(); if sc: sc.ensure_control_visible(held)
	if still: _easing = false; set_process(false)
## The hand is at this height, and the row hangs from it. Near the edge of the list the rest rolls by.
func follow(y: float, dt: float) -> void:
	held.position.y = clampf(y - _at, 0.0, maxf(0.0, size.y - held.size.y)); _to(int((held.position.y + held.size.y * 0.5) / (_high() + GAP))); var sc := _roll(); if sc == null: return
	var in_view := y + position.y; if in_view < EDGE: sc.scroll_vertical -= ceili((EDGE - in_view) * 10.0 * dt)
	elif in_view > sc.size.y - EDGE: sc.scroll_vertical += ceili((in_view - sc.size.y + EDGE) * 10.0 * dt)
func _roll() -> ScrollContainer: return get_parent() as ScrollContainer
