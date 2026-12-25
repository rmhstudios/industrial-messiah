class_name UI
extends RefCounted
## Design system. A page of a picture book: cream paper with a thick plum outline, round letters, coral for the one thing that
## matters. Generous space and soft motion. Everything visual comes from here.

const INK := Color("fffaf0"); const BONE := Color("3a2349"); const DIM := Color("6d5884"); const FAINT := Color(0.23, 0.14, 0.29, 0.16); const SPICE := Color("ff8371"); const EYES := Color("3f93e6"); const GOOD := Color("3aa676"); const BAD := Color("e03e62")
static var _f := {}
static func font(kind := "body", weight := 400, track := 0) -> Font:
	var k := "%s%d/%d" % [kind, weight, track]
	if not _f.has(k): var v := FontVariation.new(); v.base_font = load("res://assets/fonts/%s.ttf" % ("GrenzeGotisch" if kind == "title" else "Nunito")); v.fallbacks = [load("res://assets/fonts/Symbols.ttf")]; v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): maxi(weight, 600) if kind == "body" else weight}; v.spacing_glyph = track; _f[k] = v
	return _f[k]
static func label(t: String, size := 15, c := BONE, kind := "body", weight := 400, track := 0) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", font(kind, weight, track)); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
static func title(t: String, size := 22, c := BONE) -> Label: return label(t, int(size * 1.35), c, "title", 600)
static func caps(t: String, size := 11, c := DIM) -> Label: return label(t, int(size * 1.25), c, "body", 700)
static func wrap(l: Label, w: float) -> Label: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; return l

class Glass extends PanelContainer:
	var m := ShaderMaterial.new()
	func _init(radius := 18.0, pad := 18.0, alpha := 0.62) -> void:
		m.shader = load("res://shaders/glass.gdshader"); m.set_shader_parameter("radius", radius); m.set_shader_parameter("tint", Color(1.0, 0.975, 0.93, minf(alpha + 0.30, 0.96))); material = m
		var s := StyleBoxFlat.new(); s.bg_color = Color.WHITE; s.set_content_margin_all(pad); add_theme_stylebox_override("panel", s); pass
	var _sz := Vector2.ZERO
	func _process(_d: float) -> void: if size != _sz: _sz = size; m.set_shader_parameter("size", size)
static func box(bg: Color, r := 10.0, border := Color.TRANSPARENT, pad := Vector2(14, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.set_corner_radius_all(int(r)); s.corner_detail = 8; s.content_margin_left = pad.x; s.content_margin_right = pad.x; s.content_margin_top = pad.y; s.content_margin_bottom = pad.y
	if border.a > 0: s.set_border_width_all(2 if border == BONE else 1); s.border_color = border
	return s
static func button(t: String, f: Callable, primary := false, size := 14) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", font("body", 800)); b.add_theme_font_size_override("font_size", size); b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var c := SPICE if primary else BONE; b.add_theme_color_override("font_color", INK if primary else BONE); b.add_theme_color_override("font_hover_color", INK if primary else BONE); b.add_theme_color_override("font_pressed_color", INK if primary else BONE); b.add_theme_color_override("font_disabled_color", Color(DIM, 0.45))
	b.add_theme_stylebox_override("normal", box(c if primary else INK, 14, BONE)); b.add_theme_stylebox_override("hover", box(c.lightened(0.18) if primary else Color("ffe2a0"), 14, BONE)); b.add_theme_stylebox_override("pressed", box(c.darkened(0.12) if primary else Color("ffcf73"), 14, BONE)); b.add_theme_stylebox_override("disabled", box(Color(INK, 0.5), 14, Color(BONE, 0.25)))
	b.pressed.connect(func(): Sfx.play("click"); f.call()); return b
static func v(sep := 10) -> VBoxContainer: var c := VBoxContainer.new(); c.add_theme_constant_override("separation", sep); return c
static func h(sep := 10) -> HBoxContainer: var c := HBoxContainer.new(); c.add_theme_constant_override("separation", sep); return c
static func grid(n: int, sep := 10) -> GridContainer: var g := GridContainer.new(); g.columns = n; g.add_theme_constant_override("h_separation", sep); g.add_theme_constant_override("v_separation", sep); return g
static func gap() -> Control: var c := Control.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
static func line() -> ColorRect: var c := ColorRect.new(); c.color = FAINT; c.custom_minimum_size = Vector2(1, 1); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
static func scroll(c: Control, sz: Vector2) -> ScrollContainer:
	var s := ScrollContainer.new(); s.custom_minimum_size = sz; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(c); var bar := s.get_v_scroll_bar(); bar.custom_minimum_size.x = 6
	for k in ["scroll", "scroll_focus"]: bar.add_theme_stylebox_override(k, box(Color.TRANSPARENT, 3, Color.TRANSPARENT, Vector2.ZERO))
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: bar.add_theme_stylebox_override(k, box(Color(BONE, 0.25), 3, Color.TRANSPARENT, Vector2.ZERO))
	return s
static func icon(n: String, s := 56.0) -> Control:
	var p := "res://assets/icons/%s.png" % n; var t := TextureRect.new(); t.custom_minimum_size = Vector2(s, s); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; if ResourceLoader.exists(p): t.texture = load(p)
	return t
static func edit(t: String, hint: String, f: Callable, w := 260.0) -> LineEdit:
	var e := LineEdit.new(); e.text = t; e.placeholder_text = hint; e.custom_minimum_size = Vector2(w, 38); e.add_theme_font_override("font", font()); e.add_theme_font_size_override("font_size", 15); e.add_theme_color_override("font_color", BONE); e.add_theme_color_override("font_placeholder_color", Color(DIM, 0.6)); e.add_theme_stylebox_override("normal", box(Color(1, 1, 1, 0.75), 10, FAINT)); e.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 10, Color(SPICE, 0.7))); e.text_changed.connect(f); return e
static func toggle(on: bool, f: Callable) -> Control: var t := Switch.new(); t.on = on; t.k = float(on); t.f = f; return t
static func slider(val: float, r: Array, f: Callable, w := 200.0) -> HSlider:
	var s := HSlider.new(); s.min_value = r[0]; s.max_value = r[1]; s.step = r[2]; s.value = val; s.custom_minimum_size = Vector2(w, 22); s.focus_mode = Control.FOCUS_NONE; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var g := box(Color(BONE, 0.16), 3, Color.TRANSPARENT, Vector2(0, 2)); var a := box(SPICE, 3, Color.TRANSPARENT, Vector2(0, 2)); s.add_theme_stylebox_override("slider", g); s.add_theme_stylebox_override("grabber_area", a); s.add_theme_stylebox_override("grabber_area_highlight", a)
	var im := GradientTexture2D.new(); im.width = 20; im.height = 20; im.fill = GradientTexture2D.FILL_RADIAL; im.fill_from = Vector2(0.5, 0.5); im.fill_to = Vector2(1.0, 0.5); var gr := Gradient.new(); gr.set_color(0, Color.WHITE); gr.set_color(1, Color(1, 1, 1, 0)); gr.add_point(0.88, Color.WHITE); im.gradient = gr
	for k in ["grabber", "grabber_highlight"]: s.add_theme_icon_override(k, im)
	s.value_changed.connect(f); return s
## A slider with its value beside it. Double-click either one to type a number. `show` turns a value into text,
## `unit` is what one typed unit is worth: 0.01 for percentages.
static func number(val: float, r: Array, show: Callable, unit: float, f: Callable) -> HBoxContainer:
	var row := h(16); var l := label(show.call(val), 14, DIM); l.custom_minimum_size = Vector2(64, 30); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_STOP; l.mouse_default_cursor_shape = Control.CURSOR_IBEAM; l.tooltip_text = "Double-click to type"
	var s := slider(val, r, func(x): l.text = show.call(x); f.call(x)); var e := edit("", "", func(_t): pass, 64); e.custom_minimum_size.y = 30; e.alignment = HORIZONTAL_ALIGNMENT_RIGHT; e.visible = false; for q in ["normal", "focus"]: var b := box(Color(1, 1, 1, 0.75), 8, Color(SPICE, 0.7), Vector2(6, 2)); e.add_theme_stylebox_override(q, b)
	var start := func(): e.text = String.num(s.value / unit, 2); l.visible = false; e.visible = true; e.grab_focus(); e.select_all()
	var stop := func(keep: bool):
		if not e.visible: return
		var t := e.text.replace(",", ".").strip_edges(); e.visible = false; l.visible = true; if keep and t.trim_suffix("%").strip_edges().is_valid_float(): s.value = clampf(t.trim_suffix("%").to_float() * unit, r[0], r[1])
	l.gui_input.connect(func(q: InputEvent): if q is InputEventMouseButton and q.double_click and q.button_index == MOUSE_BUTTON_LEFT: l.accept_event(); start.call())
	var was := [val]   # the first click of the two has already moved the slider, so remember where it stood
	s.gui_input.connect(func(q: InputEvent):
		if not (q is InputEventMouseButton and q.pressed and q.button_index == MOUSE_BUTTON_LEFT): return
		if q.double_click: s.accept_event(); s.value = was[0]; start.call()
		else: was[0] = s.value)
	e.text_submitted.connect(func(_t): stop.call(true)); e.focus_exited.connect(func(): stop.call(true)); e.gui_input.connect(func(q: InputEvent): if q is InputEventKey and q.pressed and q.physical_keycode == KEY_ESCAPE: e.accept_event(); stop.call(false))
	row.add_child(l); row.add_child(e); row.add_child(s); return row
static func choice(opts: Array, i: int, f: Callable, w := 200.0) -> OptionButton:
	var o := OptionButton.new(); for t in opts: o.add_item(t)
	o.selected = i; o.custom_minimum_size = Vector2(w, 34); o.focus_mode = Control.FOCUS_NONE; o.add_theme_font_override("font", font()); o.add_theme_font_size_override("font_size", 14); o.add_theme_color_override("font_color", BONE); for k in ["normal", "hover", "pressed"]: o.add_theme_stylebox_override(k, box(Color(BONE, 0.10 if k == "normal" else 0.18), 10))
	var p := o.get_popup(); p.add_theme_stylebox_override("panel", box(Color("fff8ea"), 12, FAINT, Vector2(6, 6))); p.add_theme_stylebox_override("hover", box(Color(SPICE, 0.35), 8)); p.add_theme_font_override("font", font()); p.add_theme_color_override("font_color", BONE); p.transparent_bg = true; o.item_selected.connect(f); return o
static func tabs(names: Array, i: int, f: Callable, size := 13) -> Control:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(Color(BONE, 0.08), 13, Color.TRANSPARENT, Vector2(4, 4))); var r := h(2); p.add_child(r)
	for k in names.size(): var b := button(names[k], f.bind(k), k == i, size); r.add_child(b); if k != i: b.add_theme_stylebox_override("normal", box(Color.TRANSPARENT, 11))
	p.set_meta("i", i); p.add_to_group("tabs"); return p
static func cost(items: Dictionary, have: Dictionary, solars := 0.0, credits := 0.0) -> HBoxContainer:
	var r := h(10)
	if solars > 0.0: r.add_child(label("◎ " + short(solars), 13, BONE if credits >= solars else BAD))
	for k in items: var q := h(4); q.add_child(Chip.make(k, 14)); q.add_child(label(short(items[k]), 13, BONE if have.get(k, 0) >= items[k] else BAD)); q.tooltip_text = Data.ITEMS[k].name; r.add_child(q)
	return r
static func short(n: float) -> String:
	if absf(n) >= 1e6: return "%.2fM" % (n / 1e6)
	if absf(n) >= 1e4: return "%.1fk" % (n / 1e3)
	return Data.fmt(n)
static func clock(sec: float) -> String: var s := int(maxf(0.0, sec)); return "%d:%02d" % [s / 60, s % 60] if s < 3600 else "%dh %02dm" % [s / 3600, s / 60 % 60]
static func appear(c: Control, from := Vector2(0, 14), t := 0.28) -> void:
	c.modulate.a = 0.0; var p := c.position; c.position = p + from; var w := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT); w.tween_property(c, "modulate:a", 1.0, t); w.tween_property(c, "position", p, t)

## Item glyph drawn from primitives: heap, bar, drum or crystal in the item's own colour.
class Chip extends Control:
	var item := ""
	static func make(i: String, s := 22.0) -> Chip: var c := Chip.new(); c.item = i; c.custom_minimum_size = Vector2(s, s); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
	func _draw() -> void:
		var s := minf(size.x, size.y); var o := (size - Vector2(s, s)) * 0.5; var c: Color = Data.ITEMS[item].color; var hi := c.lightened(0.35); var lo := c.darkened(0.3); var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
		match BuildView.SHAPES.get(item, 0):
			1: draw_colored_polygon(PackedVector2Array([P.call(.04, .84), P.call(.30, .42), P.call(.50, .20), P.call(.74, .46), P.call(.96, .84)]), c); draw_colored_polygon(PackedVector2Array([P.call(.04, .84), P.call(.30, .42), P.call(.50, .20), P.call(.46, .84)]), hi)
			2: for q in [[.10, .58], [.38, .30]]: draw_colored_polygon(PackedVector2Array([P.call(q[0], q[1] + .26), P.call(q[0] + .10, q[1]), P.call(q[0] + .44, q[1]), P.call(q[0] + .54, q[1] + .26)]), c if q[1] > .4 else hi)
			3: draw_rect(Rect2(P.call(.24, .20), Vector2(.52, .64) * s), c); draw_rect(Rect2(P.call(.24, .20), Vector2(.18, .64) * s), hi); draw_rect(Rect2(P.call(.20, .14), Vector2(.60, .10) * s), lo)
			_: draw_colored_polygon(PackedVector2Array([P.call(.50, .08), P.call(.90, .32), P.call(.90, .70), P.call(.50, .94), P.call(.10, .70), P.call(.10, .32)]), c); draw_colored_polygon(PackedVector2Array([P.call(.50, .08), P.call(.90, .32), P.call(.50, .54), P.call(.10, .32)]), hi); draw_colored_polygon(PackedVector2Array([P.call(.50, .54), P.call(.90, .32), P.call(.90, .70), P.call(.50, .94)]), lo)
class Switch extends Control:
	var on := false; var k := 0.0; var f: Callable
	func _init() -> void: custom_minimum_size = Vector2(46, 26); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _gui_input(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: flip()
	func flip() -> void: on = not on; Sfx.play("click"); create_tween().tween_method(func(x: float): k = x; queue_redraw(), k, float(on), 0.16); f.call(on)
	func _draw() -> void: draw_style_box(UI.box(Color(UI.BONE, 0.18).lerp(UI.SPICE, k), 13), Rect2(0, 0, 46, 26)); draw_circle(Vector2(13 + 20 * k, 13), 10.5, Color.WHITE, true, -1.0, true)
## Eclipse gauge: a thin ring that fills, with a value inside.
class Ring extends Control:
	var value := 1.0; var color := UI.BONE; var text := ""; var shown := 1.0; var w := 3.0
	func _init(s := 54.0) -> void: custom_minimum_size = Vector2(s, s); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void: if absf(shown - value) > 0.001: shown = lerpf(shown, value, 1.0 - exp(-dt * 9.0)); queue_redraw()
	func _draw() -> void:
		var c := size * 0.5; var r := size.x * 0.5 - 3.0; draw_circle(c, r, Color(1.0, 0.975, 0.93, 0.80), true, -1.0, true); draw_arc(c, r, 0, TAU, 64, Color(UI.BONE, 0.14), w, true); if shown > 0.003: draw_arc(c, r, -PI / 2, -PI / 2 + TAU * shown, 64, color, w, true)
		var fo := UI.font("body", 500); var fs := int(size.x * 0.26); var sz := fo.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs); draw_string(fo, c + Vector2(-sz.x * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.BONE)

## One button of a controller, drawn. `b` is its name in Pad.BUTTONS, or lt, rt, ls, rs. `at` is the middle of its left side.
const FACE := {a = GOOD, b = BAD, x = EYES, y = Color("e8c65a")}; const CAPS := {xbox = {lb = "LB", rb = "RB", lt = "LT", rt = "RT"}, sony = {lb = "L1", rb = "R1", lt = "L2", rt = "R2"}}
static func glyph_w(b: String, h_: float) -> float: return h_ * (1.55 if b in CAPS.xbox else (1.3 if b in ["back", "start"] else 1.0))
static func glyph(c: CanvasItem, b: String, at: Vector2, h_: float) -> void:
	var W := glyph_w(b, h_); var m := at + Vector2(W * 0.5, 0); var r := h_ * 0.5; var t := maxf(1.4, h_ * 0.085); var ink := Color(INK, 0.92); var word := ""; var col := BONE
	match b:
		"a", "b", "x", "y":
			c.draw_circle(m, r, ink, true, -1, true); c.draw_arc(m, r - t * 0.5, 0, TAU, 32, Color(FACE[b], 0.55), t * 0.7, true); col = FACE[b]; var q := r * 0.44
			if not Pad.sony: word = b.to_upper()
			elif b == "a": c.draw_line(m - Vector2(q, q), m + Vector2(q, q), EYES, t, true); c.draw_line(m + Vector2(-q, q), m + Vector2(q, -q), EYES, t, true)
			elif b == "b": c.draw_arc(m, q * 1.15, 0, TAU, 24, BAD, t, true)
			elif b == "x": c.draw_rect(Rect2(m - Vector2(q, q), Vector2(q, q) * 2.0), Color("dc9ac4"), false, t, true)
			else: c.draw_polyline(PackedVector2Array([m + Vector2(0, -q * 1.25), m + Vector2(q * 1.2, q * 0.8), m + Vector2(-q * 1.2, q * 0.8), m + Vector2(0, -q * 1.25)]), GOOD, t, true)
			if Pad.sony: c.draw_arc(m, r - t * 0.5, 0, TAU, 32, Color("dc9ac4") if b == "x" else (EYES if b == "a" else (GOOD if b == "y" else BAD)), t * 0.7, true)
		"lb", "rb", "lt", "rt": c.draw_style_box(box(BONE, h_ * (0.28 if b.ends_with("b") else 0.45), Color.TRANSPARENT, Vector2.ZERO), Rect2(at - Vector2(0, r * 0.86), Vector2(W, h_ * 0.86))); word = CAPS["sony" if Pad.sony else "xbox"][b]; col = INK
		"ls", "rs", "l3", "r3": c.draw_circle(m, r, ink, true, -1, true); c.draw_arc(m, r - t * 0.5, 0, TAU, 32, BONE, t, true); word = b[0].to_upper(); if b[1] == "3": c.draw_circle(m + Vector2(0, r * 0.98), t * 1.4, SPICE, true, -1, true)
		"up", "down", "left", "right", "sides":
			var a := r * 0.36; var dull := BONE.lerp(INK, 0.6); c.draw_rect(Rect2(m - Vector2(a, a), Vector2(a, a) * 2.0), dull)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: var lit: bool = d.y == 0.0 if b == "sides" else d == Pad.SIDES[b]; var n := Vector2(absf(d.y), absf(d.x)) * a; c.draw_rect(Rect2(m + d * a - n, Vector2.ZERO).expand(m + d * r * 0.98 + n), BONE if lit else dull)
		"back", "start":
			c.draw_style_box(box(ink, r, Color(BONE, 0.8), Vector2.ZERO), Rect2(at - Vector2(0, r * 0.86), Vector2(W, h_ * 0.86))); var q := r * 0.36
			for i in 3 if b == "start" else 0: c.draw_line(m + Vector2(-q * 1.2, (i - 1) * q), m + Vector2(q * 1.2, (i - 1) * q), BONE, t * 0.8, true)
			for i in 3 if b == "back" and Pad.sony else 0: var d := Vector2.from_angle(-PI / 2 + (i - 1) * 0.7); c.draw_line(m + d * q * 0.5 + Vector2(0, q * 0.6), m + d * q * 1.7 + Vector2(0, q * 0.6), BONE, t * 0.8, true)
			for o in [-0.45, 0.45] if b == "back" and not Pad.sony else []: c.draw_rect(Rect2(m + Vector2(q * (o - 0.9), q * (o - 0.75)), Vector2(q * 1.8, q * 1.5)), ink, true); c.draw_rect(Rect2(m + Vector2(q * (o - 0.9), q * (o - 0.75)), Vector2(q * 1.8, q * 1.5)), BONE, false, t * 0.7, true)
	if word != "": var fo := font("body", 700); var fs := int(h_ * (0.62 if word.length() == 1 else 0.52)); var sz := fo.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs); c.draw_string(fo, m + Vector2(-sz.x * 0.5, (fo.get_ascent(fs) - fo.get_descent(fs)) * 0.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
## Text with keys in it: "{hit} dig     {use} get out". An {action} becomes the key's name, or the button drawn, whichever
## device was used last. Follows a change of device by itself. Buttons can be named directly: {rs}.
class Keys extends Control:
	var text := "": set = _set_text
	var px := 14; var align := 0.0; var _rows: Array = []; static var _re: RegEx
	static func make(t: String, size := 14, side := 0.0) -> Keys: var k := Keys.new(); k.px = size; k.align = side; k.text = t; k.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return k
	func _ready() -> void: Pad.changed.connect(_fit)
	func _set_text(t: String) -> void: if t != text: text = t; _fit()
	func _gh() -> float: return px * 1.45
	func _lh() -> float: return maxf(UI.font("body", 500).get_height(px), _gh() if Pad.on else 0.0) + 3.0
	func _fit() -> void:
		if _re == null: _re = RegEx.create_from_string("\\{(\\w+)\\}|[^{]+")
		_rows.clear(); var W := 0.0; var fo := UI.font("body", 500)
		for l in text.split("\n"):
			var row := []; var x := 0.0
			for m in _re.search_all(l):
				var a := m.get_string(1); var parts: Array = [m.get_string()] if a == "" else (Pad.find(a) if Pad.on else [Pad.KEYS.get(a, a)])
				for q: String in parts: var g := a != "" and Pad.on; var ww := UI.glyph_w(q, _gh()) + 3.0 if g else fo.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x; row.append([g, q, x]); x += ww
			_rows.append([row, x]); W = maxf(W, x)
		custom_minimum_size = Vector2(ceilf(W), ceilf(_lh() * _rows.size() - 3.0)); update_minimum_size(); queue_redraw()
	func _draw() -> void:
		var fo := UI.font("body", 500); var lh := _lh(); var y := (size.y - (lh * _rows.size() - 3.0)) * 0.5
		for r in _rows:
			var x0: float = (size.x - r[1]) * align; var mid := y + (lh - 3.0) * 0.5
			for q in r[0]:
				if q[0]: UI.glyph(self, q[1], Vector2(x0 + q[2], mid), _gh())
				else: draw_string(fo, Vector2(x0 + q[2], mid + (fo.get_ascent(px) - fo.get_descent(px)) * 0.5), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, UI.BONE)
			y += lh
