class_name UI
extends RefCounted
## Design system. A page of a picture book: cream paper with a thin plum line around it, round corners, a pastel band with
## the title in old book letters, coral for the one thing that matters. Soft motion. Everything visual comes from here.

const INK := Color("fffaf0"); const BONE := Color("3a2349"); const DIM := Color("6d5884"); const FAINT := Color(0.23, 0.14, 0.29, 0.16); const SPICE := Color("ff8371"); const EYES := Color("3f93e6")
const SPICE_PEN := Color("a33a2a"); const EYES_PEN := Color("1c60a8")   ## SPICE and EYES as letters on paper. Themselves they only fill, mark and stand on dark ground
const FADED := Color("8c7a9c")   ## the palest that still shows on every paper: letters and signs of what cannot be used, and the line round a field
static var GOOD := Color("176e47"); static var BAD := Color("b82046")   ## enough and too little, in the set of colours that is chosen, see Hues
const AMBER := Color("b4431f"); const WATER := Color("5cc2e6"); const IRON := Color("fff6e4"); const PIT := Color("efe4f4"); const COPPER := Color("c5b0ec"); const STONE := Color("ffe3b4")
const GROWN := Color("6ba98d"); const STRAW := Color("ffe3b4")   ## living and withered land on the map. The second is hatched, so that nobody has to tell red from green
const SOILS := [BONE, AMBER, SPICE, STONE]   ## the grades of `Data.FERTILE` on the map, the poorest first: dark to light, so that nobody has to tell the hues apart
const STAMP := Color("3a2349"); const RUST := Color("c22b4e")   ## letters on the band of a window, and a warning there
const WARM := Color("ffe9bd"); const SUNK := Color("f6eef8"); const OFF := Color("efe7ee")   ## chosen or pointed at, a field to fill in, not to be used now
const HINT := Color("766489")   ## what a field asks for while it is empty: paler than what is typed
const FIRE := Color("f6b73c"); const SLIP := Color("fff3d6")   ## the flame of a burning bush, a card of paper that is pulled along
const MARK := Color("fff3a8")   ## behind marked text: as light as SUNK, so that every tone of SAYS stays readable on it
static var _f := {}
## body: Nunito, to read. title: Forum, the letters of the name of the game, cut like Roman stone. It has one weight, so a heavier one is made. num: Nunito with figures of one width.
static func font(kind := "body", weight := 400, track := 0) -> Font:
	var k := "%s%d/%d" % [kind, weight, track]
	if not _f.has(k):
		var face := FontVariation.new(); face.base_font = load("res://assets/fonts/%s.ttf" % ("Forum" if kind == "title" else "Nunito")); face.fallbacks = [load("res://assets/fonts/Symbols.ttf"), load("res://assets/fonts/Nunito.ttf")]; face.spacing_glyph = 0 if kind == "title" else track; face.variation_embolden = clampf((weight - 400) / 400.0, 0.0, 1.0) * 0.55 if kind == "title" else 0.0
		var ts := TextServerManager.get_primary_interface(); face.variation_opentype = {ts.name_to_tag("wght"): maxi(weight, 600)}   # by number: written as words they are ignored
		if kind == "slant": face.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
		if kind == "num": face.opentype_features = {ts.name_to_tag("tnum"): 1}
		_f[k] = face
	return _f[k]
## The five sizes of letters. Nothing that is to be read is smaller than NOTE, which is 18 pixels on a screen of 1080 lines.
const NOTE := 15    ## beside and below other things, and what stands in a table
const TEXT := 16    ## to be read, and the name of a row
const LEAD := 18    ## what a card or a group is called, and the figure that matters
const TITLE := 24   ## a window or a page
const GREAT := 32   ## alone on the screen
static func label(t: String, size := NOTE, c := BONE, kind := "body", weight := 400, track := 0) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", font(kind, weight, track)); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
static func title(t: String, size := TITLE, c := BONE) -> Label: return label(t, size, c, "title", 600)
static func caps(t: String, size := NOTE, c := DIM) -> Label: return label(t, size, c, "body", 800)
static func wrap(l: Label, w: float) -> Label: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; return l
static func glow(l: Label) -> Label: l.add_theme_color_override("font_shadow_color", Color(1.0, 0.86, 0.55, 0.55)); l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 0); l.add_theme_constant_override("shadow_outline_size", 10); return l
## Words that come and go over the picture, hidden until there are some: centred, `wide` across, `at` of the way down the screen and `down` from there.
static func subtitle(hud: Object, l: Label, at: float, down: float, wide: float) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.add_theme_constant_override("line_spacing", 0); l.visible = false; hud.outline(l); hud.anchor(l, 0.5, at, Vector2(-wide * 0.5, down), Vector2(wide, 0), hud.root)
static func cast_tex() -> Texture2D: return load("res://assets/textures/ui_cast.png")

## A sheet of paper. `o` sets anything in shaders/plate.gdshader.
class Plate extends PanelContainer:
	const M := 12.0
	var m := ShaderMaterial.new(); var _sz := Vector2.ZERO
	func _init(pad := Vector4(16, 12, 16, 12), o := {}) -> void:
		m.shader = load("res://shaders/plate.gdshader"); m.set_shader_parameter("grain_t", UI.cast_tex()); material = m; for k in o: m.set_shader_parameter(k, o[k])
		var s := StyleBoxFlat.new(); s.bg_color = Color.WHITE; s.set_expand_margin_all(M); s.content_margin_left = pad.x; s.content_margin_top = pad.y; s.content_margin_right = pad.z; s.content_margin_bottom = pad.w; add_theme_stylebox_override("panel", s); draw.connect(_fit)   # not `resized`, which stays silent about what happens before it enters the tree
	func _fit() -> void: if size != _sz: _sz = size; m.set_shader_parameter("size", size)
	func put(k: String, x: Variant) -> void: m.set_shader_parameter(k, x)
## A window: a page with its title on a pastel band and a small sun beside it.
const HEAD := 62.0; const AIR := 11.0; const SIDE := 40.0   ## AIR: round what stands on the band, SIDE: beside the page below it
static func frame() -> Plate: return Plate.new(Vector4(SIDE, AIR, SIDE, 34), {cut = Vector4(24, 24, 24, 24), lip = HEAD, pit = 14.0, lamp = 1.0})
## What stands on the band: the title, and at its right end whatever is added to the row this gives. That end goes on past the page below, as near to the side as to the top.
static func head(c: Control, t: String) -> HBoxContainer:
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_right", int(AIR - SIDE)); c.add_child(m); var r := h(14); r.custom_minimum_size.y = HEAD - 2.0 * AIR; r.add_to_group("bands"); m.add_child(r)
	var g := Control.new(); g.custom_minimum_size.x = 20; g.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(g); var l := title(t, TITLE, STAMP); var n := MarginContainer.new(); n.mouse_filter = Control.MOUSE_FILTER_IGNORE; n.add_child(l); r.add_child(n); r.add_child(gap())
	for q in ["margin_top", "margin_bottom"]: n.add_theme_constant_override(q, -ceili(maxf(0.0, font("title", 600).get_height(l.get_theme_font_size("font_size")) - r.custom_minimum_size.y) * 0.5))   # its line is higher than the band has room for, its letters are not
	var s := Control.new(); s.custom_minimum_size.y = AIR; s.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(s); return r
## The row `head` made on this page.
static func band(c: Control) -> HBoxContainer: return c.get_child(0).get_child(0)
## The button at its end that closes the window.
static func shut(f: Callable) -> Button: var b := button("✕", f); b.custom_minimum_size = Vector2.ONE * (HEAD - 2.0 * AIR); return b
## Small plates that carry a line or two of text.
static func tag(pad := Vector4(16, 9, 16, 10), c := Color.TRANSPARENT) -> Plate: return Plate.new(pad, {cut = Vector4(13, 13, 13, 13), bar = c, bar_w = 6.0 if c.a > 0.0 else 0.0})

## Flat pieces of paper with round corners and a thin line, drawn as one mesh: buttons, cards, fields, key caps.
class Cast extends StyleBox:
	const ARC := 5
	var top: Color; var low: Color; var edge: Color; var cut := 6.0; var rim := 1.5; var bar := Color.TRANSPARENT; var inset := Vector2.ZERO; var _made := {}   # inset: air kept free on the left and on top
	func _draw(ci: RID, r: Rect2) -> void:
		r = Rect2(r.position + inset, r.size - inset); if r.size.x < 2.0 or r.size.y < 2.0: return
		if not _made.has(r.size):
			if _made.size() > 24: _made.clear()
			_made[r.size] = _make(r.size)
		var q: Array = _made[r.size]; RenderingServer.canvas_item_add_triangle_array(ci, q[0], Transform2D(0.0, r.position) * (q[1] as PackedVector2Array), q[2])
	func _ring(s: Vector2, d: float) -> PackedVector2Array:
		var c := minf(cut * 1.7, minf(s.x, s.y) * 0.5); var o := PackedVector2Array(); var m := [Vector2(c, c), Vector2(s.x - c, c), Vector2(s.x - c, s.y - c), Vector2(c, s.y - c)]
		for k in 4: for i in ARC: o.append(m[k] + Vector2.from_angle(PI + (k + float(i) / (ARC - 1)) * PI * 0.5) * maxf(0.0, c - d))
		return o
	func _make(s: Vector2) -> Array:
		var v := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var N := ARC * 4; var o := _ring(s, 0.0); var a := _ring(s, 0.7); var b := _ring(s, 0.7 + rim)
		for i in N: v.append(b[i]); c.append(top.lerp(low, b[i].y / s.y))
		for i in N - 2: ix.append_array([0, i + 1, i + 2])
		if bar.a > 0.0 and minf(s.x, s.y) > 16.0: var n := v.size(); var g := maxf(cut * 0.8, 6.0); v.append_array([Vector2(5, g), Vector2(9, g), Vector2(9, s.y - g), Vector2(5, s.y - g)]); c.append_array([bar, bar, bar, bar]); ix.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
		if edge.a > 0.0:
			for i in N: var j := (i + 1) % N; var n := v.size(); v.append_array([a[i], a[j], b[j], b[i], o[i], o[j]]); c.append_array([edge, edge, edge, edge, Color(edge, 0.0), Color(edge, 0.0)]); ix.append_array([n, n + 1, n + 2, n, n + 2, n + 3, n + 4, n + 5, n + 1, n + 4, n + 1, n])
		return [ix, v, c]
static var _box := {}
## kind: up has a firm line, down a faint one round what is sunk, field one round what is filled in, flat has none. The same request gives the same box.
static func box(bg: Color, cut := 6.0, pad := Vector2(14, 8), kind := "up", bar := Color.TRANSPARENT, inset := Vector2.ZERO, below := 0.0) -> StyleBox:
	var key := [bg, cut, pad, kind, bar, inset, below]; if _box.has(key): return _box[key]
	var s := Cast.new(); s.cut = cut; s.bar = bar; s.inset = inset; s.top = bg.lightened(0.35) if kind == "up" else bg; s.low = bg; s.edge = FADED if kind == "field" else Color(BONE, {up = 0.85, down = 0.30, flat = 0.0}[kind] * bg.a); s.rim = {up = 1.4, down = 0.8, field = 1.2, flat = 0.01}[kind]
	s.content_margin_left = pad.x; s.content_margin_right = pad.x; s.content_margin_top = pad.y; s.content_margin_bottom = pad.y + below; _box[key] = s; return s
static func clear_box(pad := Vector2(14, 8)) -> StyleBox: var s := StyleBoxEmpty.new(); s.content_margin_left = pad.x; s.content_margin_right = pad.x; s.content_margin_top = pad.y; s.content_margin_bottom = pad.y; return s
## A plate inside a window. on: chosen or marked by the guide.
static func card(pad := 14.0, on := false) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(WARM if on else IRON, 9, Vector2(pad + 2, pad), "up", SPICE if on else Color.TRANSPARENT)); return p
## A sunk window with amber light behind it, for figures that matter.
static func lit(pad := Vector2(12, 4)) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(SUNK, 6, pad, "down")); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; return p
## Big buttons that hold a picture or a row.
static func faces(b: Button, on := false, cut := 9.0) -> void:
	for q in [["normal", WARM if on else IRON], ["hover", Color("ffdf9c") if on else Color("fff0cc")], ["pressed", Color("ffe2a8")], ["disabled", OFF]]: b.add_theme_stylebox_override(q[0], box(q[1], cut, Vector2(14, 8), "down" if q[0] == "pressed" else "up", SPICE if on else Color.TRANSPARENT))
## Rows of a list without gaps, which has no room for a line round each. on: chosen by the keys.
static func row(b: Button, on := false) -> void:
	for q in [["normal", WARM if on else Color.TRANSPARENT], ["hover", Color("ffdf9c") if on else WARM], ["pressed", Color("ffe2a8")]]: b.add_theme_stylebox_override(q[0], box(q[1], 4, Vector2(14, 2), "flat", SPICE if on else Color.TRANSPARENT))
## A heading or a row that opens and shuts what is below it, with a point that says which: down for open, aside for shut.
static func fold(t: Control, open: bool, f: Callable, what: String) -> Button:
	var b := Button.new(); b.custom_minimum_size.y = 34; b.focus_mode = Control.FOCUS_NONE; row(b); b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; b.set_meta("what", what); b.pressed.connect(func(): Sfx.play("click"); f.call())
	var r := h(8); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = 10; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(r); var s := Fold.new(); s.open = open; r.add_child(s); b.set_meta("sign", s); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(t); return b
class Fold extends Control:
	var open := true:
		set(x): open = x; queue_redraw()
	func _init() -> void: custom_minimum_size = Vector2(14, 14); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void: draw_colored_polygon(PackedVector2Array([Vector2(1, 3), Vector2(13, 3), Vector2(7, 12)] if open else [Vector2(3, 1), Vector2(12, 7), Vector2(3, 13)]), UI.BONE)
static func button(t: String, f: Callable, primary := false, size := NOTE, pad := Vector2(14, 8)) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", font("body", 600, 1)); b.add_theme_font_size_override("font_size", size); b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var c := SPICE if primary else INK; var ink := BONE; for q in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]: b.add_theme_color_override(q, ink)
	b.add_theme_color_override("font_disabled_color", FADED); b.add_theme_stylebox_override("normal", box(c, 6, pad)); b.add_theme_stylebox_override("hover", box(c.lightened(0.22) if primary else Color("ffe9bd"), 6, pad)); b.add_theme_stylebox_override("pressed", box(c.darkened(0.10) if primary else Color("ffd98f"), 6, pad)); b.add_theme_stylebox_override("disabled", box(OFF, 6, pad, "down"))
	b.pressed.connect(func(): Sfx.play("click"); f.call()); return b
## Asked once more before something final: the first press only changes the word on the button to `ask`. True from the second one on.
static func sure(b: Button, ask: String) -> bool:
	if b.has_meta("asked"): return true
	b.set_meta("asked", true); b.text = ask; return false
## A button with what it brings under its word, smaller and dimmer: `b.get_meta("sum").text`.
static func priced(b: Button, wide: float) -> Button:
	for q in [["normal", INK, "up"], ["hover", Color("ffe9bd"), "up"], ["pressed", Color("ffd98f"), "up"], ["disabled", OFF, "down"]]: b.add_theme_stylebox_override(q[0], box(q[1], 6, Vector2(4, 2), q[2], Color.TRANSPARENT, Vector2.ZERO, 18.0))
	var l := label("", NOTE, DIM); l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); l.offset_top = -21.0; l.offset_bottom = -2.0; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(l); b.set_meta("sum", l); b.custom_minimum_size.x = wide; return b
## What the engine draws by itself: notes at the mouse pointer.
static var _th: Theme
## Without a plate of its own: for a sign that lies on something larger.
static func box_free(b: Button) -> void: for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, clear_box(Vector2(4, 4)) if k == "normal" else box(WARM, 6, Vector2(4, 4)))
static func theme() -> Theme:
	if _th == null: _th = Theme.new(); _th.default_font = font(); _th.set_stylebox("panel", "TooltipPanel", box(INK, 6, Vector2(12, 8))); _th.set_font("font", "TooltipLabel", font()); _th.set_font_size("font_size", "TooltipLabel", NOTE); _th.set_color("font_color", "TooltipLabel", BONE)
	return _th
static func v(sep := 10) -> VBoxContainer: var c := VBoxContainer.new(); c.add_theme_constant_override("separation", sep); return c
static func h(sep := 10) -> HBoxContainer: var c := HBoxContainer.new(); c.add_theme_constant_override("separation", sep); return c
static func grid(n: int, sep := 10) -> GridContainer: var g := GridContainer.new(); g.columns = n; g.add_theme_constant_override("h_separation", sep); g.add_theme_constant_override("v_separation", sep); return g
static func gap() -> Control: var c := Control.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
static func line() -> ColorRect: var c := ColorRect.new(); c.color = FAINT; c.custom_minimum_size = Vector2(1, 1); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
static func scroll(c: Control, sz: Vector2) -> ScrollContainer:
	var s := ScrollContainer.new(); s.custom_minimum_size = sz; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(c); bars(s); return s
## A part of a window that has no list of its own: it stands as it is while there is room, and scrolls when there is not, see `hud._fit`.
static func yielding(c: Control) -> ScrollContainer: var s := scroll(c, Vector2.ZERO); s.set_meta("whole", true); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; return s
static func bars(s: Control) -> void:
	for bar: ScrollBar in [s.get_v_scroll_bar(), s.get_h_scroll_bar()] if s is ScrollContainer else [s.get_v_scroll_bar()]: thin(bar)
static func thin(bar: ScrollBar) -> void:
	var air := Vector2(8, 0) if bar is VScrollBar else Vector2(0, 6); var pad := Vector2(8, 3) if bar is VScrollBar else Vector2(3, 7)   # the container leaves room for the margins of the box, not for the size of the bar
	for k in ["scroll", "scroll_focus"]: bar.add_theme_stylebox_override(k, box(PIT, 2, pad, "down", Color.TRANSPARENT, air))
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: bar.add_theme_stylebox_override(k, box(COPPER if k == "grabber" else COPPER.lightened(0.2), 2, pad, "up", Color.TRANSPARENT, air))
static func icon(n: String, s := 56.0) -> Control:
	var p := "res://assets/icons/%s.png" % n; var t := TextureRect.new(); t.custom_minimum_size = Vector2(s, s); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; if ResourceLoader.exists(p): t.texture = load(p)
	return t
## The outline of a picture in one tone: something nobody knows yet.
static func outline(c: Control) -> Control: var m := ShaderMaterial.new(); m.shader = load("res://shaders/outline.gdshader"); m.set_shader_parameter("tone", Color(BONE, 0.5)); c.material = m; return c
static func edit(t: String, hint: String, f: Callable, w := 260.0) -> LineEdit:
	var e := LineEdit.new(); e.text = t; e.placeholder_text = hint; e.custom_minimum_size = Vector2(w, 38); e.add_theme_font_override("font", font()); e.add_theme_font_size_override("font_size", NOTE); e.add_theme_color_override("font_color", BONE); e.add_theme_color_override("font_placeholder_color", HINT); e.add_theme_color_override("font_uneditable_color", FADED);
	for q in [["normal", SUNK], ["focus", Color("fffdf8")], ["read_only", OFF]]: e.add_theme_stylebox_override(q[0], box(q[1], 6, Vector2(12, 6), "field"))
	e.add_theme_color_override("caret_color", AMBER); e.add_theme_color_override("selection_color", Color(SPICE, 0.45)); e.text_changed.connect(f); if hint == "Search": e.add_to_group("search")   # a controller has a button for it, see Pad.search
	return e
## For a field that is on screen: Enter calls `done`, Escape calls `gone`, and with mouse and keys one types at once.
static func answers(e: LineEdit, done: Callable, gone: Callable) -> void:
	e.text_submitted.connect(func(_t): done.call())
	e.gui_input.connect(func(x: InputEvent): if x is InputEventKey and x.pressed and x.physical_keycode == KEY_ESCAPE: e.accept_event(); gone.call())
	if not Pad.on: e.grab_focus(); e.caret_column = e.text.length()
## Rows that can be marked and copied, with figures and columns under each other, to stand in `lit`. SAYS: its tones, all of them readable on SUNK.
static var SAYS := {"": BONE, "echo": DIM, "warn": AMBER, "bad": BAD, "good": GOOD, "dev": DIM}
static func journal(size := NOTE) -> RichTextLabel:
	var r := RichTextLabel.new(); r.selection_enabled = true; r.context_menu_enabled = false; r.deselect_on_focus_loss_enabled = false; r.scroll_following = true; r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; r.size_flags_vertical = Control.SIZE_EXPAND_FILL; r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.tab_stops = PackedFloat32Array([180, 144, 140, 100, 100, 100, 100, 100, 100, 100, 100, 100])   # how wide each column is, not where it stands: a name, a value, what it is
	r.add_theme_font_override("normal_font", font("num", 500)); r.add_theme_font_size_override("normal_font_size", size); r.add_theme_color_override("default_color", BONE); r.add_theme_color_override("selection_color", MARK); r.add_theme_constant_override("line_separation", 0)
	for k in ["normal", "focus"]: r.add_theme_stylebox_override(k, clear_box(Vector2.ZERO))
	bars(r); return r
## Running text with links and marks in BBCode, as tall as it needs to be.
static func prose(t: String, w: float, size := NOTE) -> RichTextLabel:
	var r := RichTextLabel.new(); r.bbcode_enabled = true; r.fit_content = true; r.scroll_active = false; r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; r.custom_minimum_size.x = w; r.mouse_filter = Control.MOUSE_FILTER_PASS; r.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for q in [["normal", "body", 600], ["bold", "body", 800], ["italics", "slant", 600], ["bold_italics", "slant", 800], ["mono", "num", 700]]: r.add_theme_font_override(q[0] + "_font", font(q[1], q[2])); r.add_theme_font_size_override(q[0] + "_font_size", size)
	r.add_theme_color_override("default_color", BONE); for k in ["normal", "focus"]: r.add_theme_stylebox_override(k, clear_box(Vector2.ZERO))
	r.text = t; return r
## The corner of a window that can be pulled larger. Its lines stand inside the page of the window, clear of the line round that.
class Grip extends Control:
	var _over := false
	func _init() -> void: custom_minimum_size = Vector2(36, 36); size = custom_minimum_size; mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE; mouse_entered.connect(_light.bind(true)); mouse_exited.connect(_light.bind(false))
	func _light(x: bool) -> void: _over = x; queue_redraw()
	func _draw() -> void: for i in 3: var d := 6.0 + 5.0 * i; draw_line(size - Vector2(18.0, 18.0 + d), size - Vector2(18.0 + d, 18.0), Color(BONE, 0.9 if _over else 0.5), 1.6, true)
## The name of a rule of the world, and below it what the word alone does not say.
static func rule(k: String, size := NOTE) -> Control:
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation", 0); column.alignment = BoxContainer.ALIGNMENT_CENTER; column.add_child(label(Data.RULES[k], size)); if Data.RULE_HELP.has(k): column.add_child(label(Data.RULE_HELP[k], NOTE, DIM))
	return column
## How hard the world is in one way, see `Data.MEASURES`, with its steps to choose from. f: gets the name of the step.
static func measure(k: String, now: String, f: Callable, size := NOTE) -> Control:
	var m: Dictionary = Data.MEASURES[k]; var l: Array = m.steps.keys(); var r := h(16); r.custom_minimum_size.y = 43; r.add_child(label(m.name, size)); r.add_child(gap()); r.add_child(tabs(l.map(func(w): return w.capitalize()), l.find(now), func(i): f.call(l[i]))); return r
static func toggle(on: bool, f: Callable) -> Control: var t := Switch.new(); t.on = on; t.k = float(on); t.f = f; return t
static var _knob: ImageTexture
static func slider(val: float, r: Array, f: Callable, w := 200.0) -> HSlider:
	var s := HSlider.new(); s.min_value = r[0]; s.max_value = r[1]; s.step = r[2]; s.value = val; s.custom_minimum_size = Vector2(w, 26); s.focus_mode = Control.FOCUS_NONE; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.add_theme_stylebox_override("slider", box(SUNK, 3, Vector2(0, 4), "down"))
	for k in ["grabber_area", "grabber_area_highlight"]: s.add_theme_stylebox_override(k, box(SPICE, 3, Vector2(0, 4)))
	if _knob == null:   # a small sun
		var im := Image.create(24, 24, false, Image.FORMAT_RGBA8)
		for y in 24: for x in 24: var d := Vector2(x - 11.5, y - 11.5).length(); im.set_pixel(x, y, Color(BONE.lerp(Color("ffd15c"), smoothstep(9.6, 8.6, d)), smoothstep(11.4, 10.4, d)))
		_knob = ImageTexture.create_from_image(im)
	for k in ["grabber", "grabber_highlight"]: s.add_theme_icon_override(k, _knob)
	s.value_changed.connect(f); return s
## A slider with its value beside it. Double-click either one to type a number. `show` turns a value into text,
## `unit` is what one typed unit is worth: 0.01 for percentages.
static func number(val: float, r: Array, show: Callable, unit: float, f: Callable) -> HBoxContainer:
	var line_box := h(16); var l := label(show.call(val), NOTE, DIM); l.custom_minimum_size = Vector2(64, 30); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_STOP; l.mouse_default_cursor_shape = Control.CURSOR_IBEAM; l.tooltip_text = "Double-click to type"
	var s := slider(val, r, func(x): l.text = show.call(x); f.call(x)); var e := edit("", "", func(_t): pass, 64); e.custom_minimum_size.y = 30; e.alignment = HORIZONTAL_ALIGNMENT_RIGHT; e.visible = false; for q in ["normal", "focus"]: var b := box(Color("fffdf8"), 4, Vector2(6, 2), "field"); e.add_theme_stylebox_override(q, b)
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
	line_box.add_child(l); line_box.add_child(e); line_box.add_child(s); return line_box
## A whole number to type, up to `most`. `f` hears it once it is done: at Enter, when another field or button is used, or when the window goes. Left empty or
## with Escape it stays what it was. Whoever listens to a button beside it calls `release_focus` first.
static func typed(n: int, most: int, f: Callable, w := 64.0) -> LineEdit:
	var e := edit(str(n), "", func(_t): pass, w); e.custom_minimum_size.y = 30; e.max_length = str(most).length(); e.alignment = HORIZONTAL_ALIGNMENT_RIGHT; e.size_flags_vertical = Control.SIZE_SHRINK_CENTER; e.context_menu_enabled = false; e.select_all_on_focus = true; e.add_theme_constant_override("minimum_character_width", 0); e.set_meta("n", n)
	e.add_theme_stylebox_override("normal", box(SUNK, 4, Vector2(8, 2), "field")); e.add_theme_stylebox_override("focus", box(Color("fffdf8"), 4, Vector2(8, 2), "field"))
	e.text_changed.connect(func(t: String):
		var d := ""; for c in t: if c >= "0" and c <= "9": d += c
		if d != t: var at := e.caret_column; e.text = d; e.caret_column = maxi(0, at - t.length() + d.length()))
	var done := func():
		var was: int = e.get_meta("n"); var now := mini(int(e.text), most) if e.text != "" else was; e.text = str(now); if now != was: e.set_meta("n", now); f.call(now)
	e.set_meta("done", func(_t): done.call()); e.text_submitted.connect(func(_t): e.release_focus()); e.focus_exited.connect(done); e.tree_exiting.connect(done)
	e.gui_input.connect(func(q: InputEvent): if q is InputEventKey and q.pressed and q.physical_keycode == KEY_ESCAPE: e.accept_event(); e.text = str(e.get_meta("n")); e.release_focus())
	return e
## Somebody else changed it. Whoever is typing there goes on.
static func retype(e: LineEdit, n: int) -> void: if e.get_meta("n") != n and not e.has_focus(): e.set_meta("n", n); e.text = str(n)
static func choice(opts: Array, i: int, f: Callable, w := 200.0) -> OptionButton:
	var o := OptionButton.new(); for t in opts: o.add_item(t)
	o.selected = i; o.custom_minimum_size = Vector2(w, 34); o.focus_mode = Control.FOCUS_NONE; o.add_theme_font_override("font", font()); o.add_theme_font_size_override("font_size", NOTE); o.add_theme_color_override("font_color", BONE); o.add_theme_color_override("font_disabled_color", FADED); for k in ["normal", "hover", "pressed", "disabled"]: o.add_theme_stylebox_override(k, box(OFF if k == "disabled" else (INK if k == "normal" else WARM), 6))
	var p := o.get_popup(); p.add_theme_stylebox_override("panel", box(INK, 8, Vector2(8, 8))); p.add_theme_stylebox_override("hover", box(WARM, 4, Vector2(6, 4))); p.add_theme_font_override("font", font()); p.add_theme_color_override("font_color", BONE); p.transparent_bg = true; o.item_selected.connect(f); return o
## low: for the band of a window, which has no room for higher ones.
const LOW := Vector2(14, 4)
static func tabs(names: Array, i: int, f: Callable, size := NOTE, low := false) -> Control:
	var pad := LOW if low else Vector2(14, 8); var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(SUNK, 8, Vector2(4, 4), "down")); var r := h(2); p.add_child(r)
	for k in names.size(): var b := button(names[k], f.bind(k), k == i, size, pad); r.add_child(b); if k != i: b.add_theme_stylebox_override("normal", clear_box(pad))
	p.set_meta("i", i); p.add_to_group("tabs"); return p
static func cost(items: Dictionary, have: Dictionary, solars := 0.0, credits := 0.0) -> HBoxContainer:
	var r := h(10)
	if solars > 0.0: r.add_child(label(Hues.lack("◎ " + short(solars), credits < solars), NOTE, BONE if credits >= solars else BAD))
	for k in items: var q := h(4); q.add_child(Chip.make(k, 14)); q.add_child(label(Hues.lack(short(items[k]), have.get(k, 0) < items[k]), NOTE, BONE if have.get(k, 0) >= items[k] else BAD)); q.tooltip_text = Data.ITEMS[k].name; r.add_child(q)
	return r
static func short(n: float) -> String:
	if absf(n) >= 1e6: return "%.2fM" % (n / 1e6)
	if absf(n) >= 1e4: return "%.1fk" % (n / 1e3)
	return Data.fmt(n)
@warning_ignore("integer_division")
static func clock(sec: float) -> String: var s := int(maxf(0.0, sec)); return "%d:%02d" % [s / 60, s % 60] if s < 3600 else "%dh %02dm" % [s / 3600, s / 60 % 60]
static func appear(c: Control, from := Vector2(0, 14), t := 0.28) -> void:
	c.modulate.a = 0.0; c.position += from; var left := [from]; var w := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT); w.tween_property(c, "modulate:a", 1.0, t)
	w.tween_method(func(q: Vector2): c.position += q - left[0]; left[0] = q, from, Vector2.ZERO, t)   # by steps: what is laid anew on the way stays where it is put

## The tiers of a thing: how high it stands, of how high it goes.
static func pips(have: int, of: int) -> Pips: var p := Pips.new(); p.of = of; p.have = have; p.custom_minimum_size = Vector2(14.0 * of, 14); p.size = p.custom_minimum_size; p.size_flags_vertical = Control.SIZE_SHRINK_CENTER; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; return p
class Pips extends Control:
	var have := 1; var of := 3
	func put(x: int) -> void: if x != have: have = x; queue_redraw()
	func _draw() -> void:
		for i in of:
			var c := Vector2(7.0 + 14.0 * i, size.y * 0.5)
			if i < have: draw_circle(c, 5.2, UI.SPICE, true, -1, true); draw_circle(c, 5.2, UI.BONE, false, 1.4, true)
			else: draw_circle(c, 4.4, UI.INK, true, -1, true); draw_circle(c, 4.4, UI.DIM, false, 1.4, true)

class Chip extends Control:
	var item := "": set = _set_item
	static func make(i: String, s := 22.0) -> Chip: var c := Chip.new(); c.item = i; c.custom_minimum_size = Vector2(s, s); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_PASS; return c   # PASS: it says its name to the mouse, and a click still goes to the button it lies on
	func _set_item(i: String) -> void: item = i; tooltip_text = Data.ITEMS[i].name if Data.ITEMS.has(i) else ""; queue_redraw()
	## The good whose picture the mouse points at, "" if there is none.
	static func under(v: Viewport) -> String: var c := v.gui_get_hovered_control(); return c.item if c is Chip and not Pad.on else ""
	func _draw() -> void: UI.good(self, item, Rect2(Vector2.ZERO, size))
## A good as a small picture, each in a shape of its own, see Goods. While something draws itself.
static func good(on: CanvasItem, item: String, r: Rect2, a := 1.0) -> void:
	var s := minf(r.size.x, r.size.y); Goods.draw(on, item, r.position + (r.size - Vector2(s, s)) * 0.5, s, a)
## Small signs in one line width, for a button or before a word. Each is an SVG path in a square of 24.
const SIGNS := {
	closer = "M12 5v14M5 12h14", farther = "M5 12h14", me = "M12 7a5 5 0 1 0 .01 0M12 2v5M12 17v5M2 12h5M17 12h5",
	rename = "M4 20l1-5L16 4l4 4L9 19zM13 7l4 4", duplicate = "M9 9h11v11H9zM15 9V4H4v11h5", export = "M12 15V3M7 8l5-5 5 5M4 14v6h16v-6", import = "M12 3v12M7 10l5 5 5-5M4 14v6h16v-6",
	goal = "M6 21V4h12l-3 4 3 4H6", delete = "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v5M14 11v5", dots = "M5 12v.01M12 12v.01M19 12v.01", grip = "M9 6v.01M15 6v.01M9 12v.01M15 12v.01M9 18v.01M15 18v.01",
	check = "M5 12.5l4.5 4.5L19 7", saved = CLOUD + "M9 13.5l2 2 4-4", upload = CLOUD + "M12 16v-5M9.8 13l2.2-2.2 2.2 2.2", download = CLOUD + "M12 11v5M9.8 14l2.2 2.2 2.2-2.2", off = CLOUD + "M4 4l16 17", cloud = CLOUD,
	computer = "M3 4h18v12H3zM8 20h8M12 16v4", choose = "M12 4L2.5 20h19zM12 10v5M12 17.6v.01", restore = "M4 5v5h5M4.5 10A8 8 0 1 1 4 13.5M12 8.5V13l3 2", leave = "M10 4H4v16h6M15 8l4 4-4 4M19 12H9",
	task = "M5 5h14v14H5z", flag = "M6 21V4M6 4.5h13l-3.5 4.5 3.5 4.5H6", star = "M12 3l2.7 5.8 6.3.7-4.7 4.3 1.3 6.2-5.6-3.2-5.6 3.2 1.3-6.2L3 9.5l6.3-.7z", warn = "M12 4v10M12 19.5v.01", home = "M3 11.5L12 4l9 7.5M6 10v10h12V10",
	dig = "M5 20L15 9M8 5c5-1.5 9 2.5 10.5 8", fight = "M5 4l13 13M19 4L6 17M4 15l5 5M20 15l-5 5", drop = "M12 3c4 5 6.5 8 6.5 11.500a6.5 6.5 0 0 1-13 0C5.5 11 8 8 12 3z", eye = "M2.5 12C6 6.5 18 6.5 21.5 12 18 17.5 6 17.5 2.5 12zM12 12v.01"}   ## the last eight stand on pins, see `Data.PINS`
const CLOUD := "M7 19a4.7 4.7 0 0 1-.4-9.4A6 6 0 0 1 18.2 10a4.5 4.5 0 0 1-.7 9z"
static var _signs := {}
static func sign_(n: String) -> Texture2D:
	if not _signs.has(n): var i := Image.new(); i.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='#fff' stroke-width='%s' stroke-linecap='round' stroke-linejoin='round'><path d='%s'/></svg>" % ["3" if n in ["dots", "grip", "warn"] else "2", SIGNS[n]], 3.0); i.generate_mipmaps(); _signs[n] = ImageTexture.create_from_image(i)
	return _signs[n]
static func mark(n: String, s := 17.0, c := DIM) -> TextureRect:
	var r := TextureRect.new(); r.texture = sign_(n); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; r.custom_minimum_size = Vector2(s, s); r.modulate = c; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r
## A button with a sign before its word, or with the sign alone. Then `t` is what a hand that rests on it reads.
## Files. The window of the system for it, or one of ours where there is none. f: gets the paths. A save always ends in .sav.
static func files(root: Node, mode: FileDialog.FileMode, called: String, f: Callable) -> void:
	var saves := mode == FileDialog.FILE_MODE_SAVE_FILE; var d := FileDialog.new(); d.file_mode = mode; d.access = FileDialog.ACCESS_FILESYSTEM; d.use_native_dialog = true; d.filters = ["*.sav ; Industrial Messiah"]; d.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS); d.current_file = called + ".sav" if saves else called
	d.file_selected.connect(func(p): f.call(PackedStringArray([p if not saves or p.get_extension() == "sav" else p + ".sav"]))); d.files_selected.connect(f); for q in [d.file_selected, d.files_selected, d.canceled]: q.connect(func(_p = null): d.queue_free())
	root.add_child(d); d.popup_centered_ratio(0.7)
static func signed(n: String, t: String, f: Callable, primary := false, alone := false) -> Button:
	var b := button("" if alone else t, f, primary); b.icon = sign_(n); b.add_theme_constant_override("icon_max_width", 16); b.add_theme_constant_override("h_separation", 7); b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for q in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]: b.add_theme_color_override(q, BONE)
	b.add_theme_color_override("icon_disabled_color", FADED); if alone: b.tooltip_text = t; b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b
## Somebody has to know the password.
class Lock extends Control:
	static func make(s := 18.0) -> Lock: var l := Lock.new(); l.custom_minimum_size = Vector2(s, s); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
	func _draw() -> void:
		var s := minf(size.x, size.y); var o := (size - Vector2(s, s)) * 0.5
		draw_arc(o + Vector2(0.5, 0.44) * s, s * 0.22, PI, TAU, 12, DIM, s * 0.12, true); draw_rect(Rect2(o + Vector2(0.18, 0.44) * s, Vector2(0.64, 0.46) * s), DIM); draw_circle(o + Vector2(0.5, 0.66) * s, s * 0.08, IRON, true, -1.0, true)
## What the land does to a machine: a leaf where it lives, a thorn where it withered.
class Sprig extends Control:
	var alive := true
	static func make(a: bool, s := 18.0) -> Sprig: var g := Sprig.new(); g.alive = a; g.custom_minimum_size = Vector2(s, s); g.size_flags_vertical = Control.SIZE_SHRINK_CENTER; g.mouse_filter = Control.MOUSE_FILTER_IGNORE; return g
	func _draw() -> void:
		var s := minf(size.x, size.y); var o := (size - Vector2(s, s)) * 0.5; var c: Color = UI.GOOD if alive else RUST; var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
		if alive:
			var l := PackedVector2Array(); for i in 13: var t := i / 12.0; l.append(P.call(0.20 + 0.76 * t - 0.30 * sin(t * PI), 0.82 - 0.76 * t - 0.24 * sin(t * PI)))
			for i in range(11, 0, -1): var t := i / 12.0; l.append(P.call(0.20 + 0.76 * t + 0.20 * sin(t * PI), 0.82 - 0.76 * t + 0.32 * sin(t * PI)))
			draw_colored_polygon(l, c); draw_line(P.call(0.03, 0.98), P.call(0.24, 0.78), c, s * 0.09, true); draw_line(P.call(0.24, 0.78), P.call(0.74, 0.28), UI.GOOD.lightened(0.55), s * 0.06, true)
		else:
			var l := PackedVector2Array(); for i in 9: var t := i / 8.0; l.append(P.call(0.06 + 0.86 * t, 0.86 - 0.52 * t - 0.16 * sin(t * PI)))
			draw_polyline(l, c, s * 0.11, true); for q in [[2, 0.02, -0.40], [4, 0.26, 0.26], [6, -0.12, -0.34]]: var a: Vector2 = l[q[0]]; var d: Vector2 = (l[q[0] + 1] - l[q[0] - 1]).normalized() * s * 0.10; draw_colored_polygon(PackedVector2Array([a - d, a + Vector2(q[1], q[2]) * s, a + d]), c)
## What `GROWN` and `STRAW` mean, beside a map.
class Ground extends Control:
	var alive := true
	static func make(a: bool) -> Ground: var g := Ground.new(); g.alive = a; g.custom_minimum_size = Vector2(14, 14); g.size_flags_vertical = Control.SIZE_SHRINK_CENTER; g.mouse_filter = Control.MOUSE_FILTER_IGNORE; return g
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 14, 14), GROWN); if alive: return
		for q in [[0, 7, 7, 0], [7, 14, 14, 7]]: draw_line(Vector2(q[0], q[1]), Vector2(q[2], q[3]), STRAW, 4.0)
class Switch extends Control:
	var on := false; var k := 0.0; var f: Callable
	func _init() -> void: custom_minimum_size = Vector2(46, 26); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _gui_input(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: flip()
	func flip() -> void: on = not on; Sfx.play("click"); create_tween().tween_method(func(x: float): k = x; queue_redraw(), k, float(on), 0.16); f.call(on)
	func _draw() -> void: draw_style_box(UI.box(UI.SUNK.lerp(UI.SPICE, snappedf(k, 0.125)), 8, Vector2.ZERO, "down"), Rect2(0, 0, 46, 26)); draw_circle(Vector2(13 + 20 * k, 13), 9.0, UI.BONE, true, -1, true); draw_circle(Vector2(13 + 20 * k, 13), 7.6, UI.INK, true, -1, true)
## A dial of blocks round the rim that light up one after another, with a value inside.
class Ring extends Control:
	var value := 1.0; var color := UI.BONE; var text := ""; var shown := 1.0; var n := 24
	func _init(s := 54.0) -> void: custom_minimum_size = Vector2(s, s); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _process(dt: float) -> void: if absf(shown - value) > 0.001: shown = lerpf(shown, value, 1.0 - exp(-dt * 9.0)); queue_redraw()
	func _draw() -> void:
		var c := size * 0.5; var r := size.x * 0.5; var v := PackedVector2Array(); var co := PackedColorArray(); var ix := PackedInt32Array(); draw_circle(c, r, Color(UI.INK, 0.9), true, -1.0, true)
		for i in n: var a := -PI / 2 + TAU * (i + 0.13) / n; var b := -PI / 2 + TAU * (i + 0.87) / n; var p := v.size(); v.append_array([c + Vector2.from_angle(a) * (r - 2.0), c + Vector2.from_angle(b) * (r - 2.0), c + Vector2.from_angle(b) * r * 0.74, c + Vector2.from_angle(a) * r * 0.74]); var q := color if i < shown * n - 0.25 else Color("e3d6ec"); co.append_array([q, q, q, q]); ix.append_array([p, p + 1, p + 2, p, p + 2, p + 3])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), ix, v, co); var fo := UI.font("num", 600); var fs := maxi(UI.NOTE, int(size.x * 0.27)); var sz := fo.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs); draw_string(fo, c + Vector2(-sz.x * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.BONE)
## An instrument of the main view, see shaders/gauge.gdshader. It is only touched when its value moves.
class Gauge extends Control:
	enum {BLOCKS = 1, HEAP, PAPER, BAR, FLAME, FEATHER}
	var value := 1.0; var shown := 1.0; var color := UI.BONE: set = _tint; var text := "": set = _say; var face := ColorRect.new(); var m := ShaderMaterial.new(); var l: Label
	func _init(kind: int, s: Vector2, c: Color, fs := 0, ink := UI.BONE, o := {}) -> void:
		custom_minimum_size = s; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER; m.shader = load("res://shaders/gauge.gdshader"); m.set_shader_parameter("grain_t", UI.cast_tex()); m.set_shader_parameter("kind", kind); m.set_shader_parameter("size", s); m.set_shader_parameter("value", 1.0); face.material = m; face.mouse_filter = Control.MOUSE_FILTER_IGNORE; face.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(face); color = c; m.set_shader_parameter("color", c); for k in o: m.set_shader_parameter(k, o[k])
		if fs: l = UI.label("", fs, ink, "num", 700); l.set_anchors_preset(Control.PRESET_FULL_RECT); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; add_child(l)
		face.draw.connect(func(): m.set_shader_parameter("size", face.size))
	func _tint(c: Color) -> void: if c != color: color = c; m.set_shader_parameter("color", c)
	func _say(t: String) -> void: if t != text: text = t; if l: l.text = t
	func _process(dt: float) -> void: if absf(shown - value) > 0.001: shown = lerpf(shown, value, 1.0 - exp(-dt * 7.0)); m.set_shader_parameter("value", shown)

## A ring that fills while {use} is held, with the key in its middle.
static func use_ring(s := 54.0) -> Ring:
	var r := Ring.new(s); r.color = SPICE; var k := Keys.make("{use}", 16, 0.5); k.set_anchors_preset(Control.PRESET_FULL_RECT); k.size_flags_vertical = Control.SIZE_FILL; r.add_child(k); return r
## One button of a controller, drawn. `b` is its name in Pad.BUTTONS, or lt, rt, ls, rs. `at` is the middle of its left side.
const FACE := {a = Color("1b7a50"), b = Color("c92a50"), x = EYES_PEN, y = Color("d99a1c")}; const CAPS := {xbox = {lb = "LB", rb = "RB", lt = "LT", rt = "RT"}, sony = {lb = "L1", rb = "R1", lt = "L2", rt = "R2"}}
static func glyph_w(b: String, h_: float) -> float: return h_ * (1.55 if b in CAPS.xbox else (1.3 if b in ["back", "start"] else 1.0))
static func glyph(c: CanvasItem, b: String, at: Vector2, h_: float) -> void:
	var W := glyph_w(b, h_); var m := at + Vector2(W * 0.5, 0); var r := h_ * 0.5; var t := maxf(1.4, h_ * 0.085); var ink := Color(INK, 0.92); var word := ""; var col := BONE
	match b:
		"a", "b", "x", "y":
			c.draw_circle(m, r, ink, true, -1, true); c.draw_arc(m, r - t * 0.5, 0, TAU, 32, Color(FACE[b], 0.55), t * 0.7, true); col = FACE[b]; var q := r * 0.44
			if not Pad.sony: word = b.to_upper()
			elif b == "a": c.draw_line(m - Vector2(q, q), m + Vector2(q, q), EYES_PEN, t, true); c.draw_line(m + Vector2(-q, q), m + Vector2(q, -q), EYES_PEN, t, true)
			elif b == "b": c.draw_arc(m, q * 1.15, 0, TAU, 24, FACE.b, t, true)
			elif b == "x": c.draw_rect(Rect2(m - Vector2(q, q), Vector2(q, q) * 2.0), Color("c96aa8"), false, t, true)
			else: c.draw_polyline(PackedVector2Array([m + Vector2(0, -q * 1.25), m + Vector2(q * 1.2, q * 0.8), m + Vector2(-q * 1.2, q * 0.8), m + Vector2(0, -q * 1.25)]), FACE.a, t, true)
			if Pad.sony: c.draw_arc(m, r - t * 0.5, 0, TAU, 32, Color("c96aa8") if b == "x" else (EYES_PEN if b == "a" else (FACE.a if b == "y" else FACE.b)), t * 0.7, true)
		"lb", "rb", "lt", "rt": c.draw_style_box(box(STONE.lightened(0.12), h_ * (0.18 if b.ends_with("b") else 0.34), Vector2.ZERO), Rect2(at - Vector2(0, r * 0.86), Vector2(W, h_ * 0.86))); word = CAPS["sony" if Pad.sony else "xbox"][b]
		"ls", "rs", "l3", "r3": c.draw_circle(m, r, ink, true, -1, true); c.draw_arc(m, r - t * 0.5, 0, TAU, 32, BONE, t, true); word = b[0].to_upper(); if b[1] == "3": c.draw_circle(m + Vector2(0, r * 0.98), t * 1.4, SPICE, true, -1, true)
		"up", "down", "left", "right", "sides":
			var a := r * 0.36; var dull := BONE.lerp(INK, 0.6); c.draw_rect(Rect2(m - Vector2(a, a), Vector2(a, a) * 2.0), dull)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: var on_side: bool = d.y == 0.0 if b == "sides" else d == Pad.SIDES[b]; var n := Vector2(absf(d.y), absf(d.x)) * a; c.draw_rect(Rect2(m + d * a - n, Vector2.ZERO).expand(m + d * r * 0.98 + n), BONE if on_side else dull)
		"back", "start":
			c.draw_style_box(box(INK, h_ * 0.24, Vector2.ZERO), Rect2(at - Vector2(0, r * 0.86), Vector2(W, h_ * 0.86))); var q := r * 0.36
			for i in 3 if b == "start" else 0: c.draw_line(m + Vector2(-q * 1.2, (i - 1) * q), m + Vector2(q * 1.2, (i - 1) * q), BONE, t * 0.8, true)
			for i in 3 if b == "back" and Pad.sony else 0: var d := Vector2.from_angle(-PI / 2 + (i - 1) * 0.7); c.draw_line(m + d * q * 0.5 + Vector2(0, q * 0.6), m + d * q * 1.7 + Vector2(0, q * 0.6), BONE, t * 0.8, true)
			for o in [-0.45, 0.45] if b == "back" and not Pad.sony else []: c.draw_rect(Rect2(m + Vector2(q * (o - 0.9), q * (o - 0.75)), Vector2(q * 1.8, q * 1.5)), ink, true); c.draw_rect(Rect2(m + Vector2(q * (o - 0.9), q * (o - 0.75)), Vector2(q * 1.8, q * 1.5)), BONE, false, t * 0.7, true)
	if word != "": var fo := font("body", 700); var fs := int(h_ * (0.62 if word.length() == 1 else 0.52)); var sz := fo.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs); c.draw_string(fo, m + Vector2(-sz.x * 0.5, (fo.get_ascent(fs) - fo.get_descent(fs)) * 0.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
## Text with keys in it: "{hit} dig     {use} get out". An {action} becomes the key's name, or the button drawn, whichever
## device was used last. Follows a change of device by itself. Buttons can be named directly: {rs}.
class Keys extends Control:
	const GAP := "     "
	var text := "": set = _set_text
	var only: Variant = null: set = _set_only   ## a String: that is drawn, and `text` still says all
	var px := NOTE; var align := 0.0; var room := 0.0: set = _set_room; var _rows: Array = []; static var _re: RegEx
	static func make(t: String, px_size := NOTE, side := 0.0) -> Keys: var k := Keys.new(); k.px = px_size; k.align = side; k.text = t; k.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return k
	func _ready() -> void: Pad.changed.connect(_fit)
	func _set_text(t: String) -> void: if t != text: text = t; _fit()
	func _set_only(t: Variant) -> void: if typeof(t) != typeof(only) or t != only: only = t; _fit()
	func shows() -> String: return text if only == null else only
	func _set_room(x: float) -> void: if absf(x - room) > 1.0: room = x; _fit()   ## where a long row breaks in two, between keys. 0: never
	func _gh() -> float: return px * 1.45
	func _lh() -> float: return maxf(UI.font("body", 500).get_height(px), _gh()) + 5.0
	func _cap_w(q: String) -> float: return maxf(_gh(), UI.font("body", 700).get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.8)
	func _fit() -> void:
		if _re == null: _re = RegEx.create_from_string("\\{(\\w+)\\}|[^{]+")
		_rows.clear(); var W := 0.0; var fo := UI.font("body", 500)
		for l in shows().split("\n"):
			var row := []; var x := 0.0
			for part in (l.split(GAP) if room > 0.0 else PackedStringArray([l])):
				var bit := []; var y := 0.0
				for m in _re.search_all(part):
					var a := m.get_string(1); var parts: Array = [m.get_string()] if a == "" else (Pad.find(a) if Pad.on else [preload("res://scripts/client/pad.gd").key_of(a)])
					for q: String in parts: var g := 0 if a == "" else (1 if Pad.on else 2); var ww := UI.glyph_w(q, _gh()) + 3.0 if g == 1 else (_cap_w(q) + 3.0 if g else fo.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x); bit.append([g, q, y]); y += ww
				if row and x + 22.0 + y > room: _rows.append([row, x]); W = maxf(W, x); row = []; x = 0.0
				if row: x += 22.0
				for q in bit: q[2] += x; row.append(q)
				x += y
			_rows.append([row, x]); W = maxf(W, x)
		custom_minimum_size = Vector2(ceilf(W), ceilf(_lh() * _rows.size() - 5.0)); update_minimum_size(); queue_redraw()
	func _draw() -> void:
		var fo := UI.font("body", 500); var lh := _lh(); var y := (size.y - (lh * _rows.size() - 5.0)) * 0.5
		for r in _rows:
			var x0: float = (size.x - r[1]) * align; var mid := y + (lh - 5.0) * 0.5
			for q in r[0]:
				if q[0] == 1: UI.glyph(self, q[1], Vector2(x0 + q[2], mid), _gh())
				elif q[0] == 2: var bo := UI.font("body", 700); var cw := _cap_w(q[1]); draw_style_box(UI.box(UI.STONE, 4, Vector2.ZERO), Rect2(x0 + q[2], mid - _gh() * 0.5, cw, _gh())); draw_string(bo, Vector2(x0 + q[2] + (cw - bo.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5, mid + (bo.get_ascent(px) - bo.get_descent(px)) * 0.5 - 0.5), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, UI.STAMP)
				else: draw_string(fo, Vector2(x0 + q[2], mid + (fo.get_ascent(px) - fo.get_descent(px)) * 0.5), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, UI.BONE, 3, TextServer.DIRECTION_LTR)   # a name in Hebrew stands in an English line
			y += lh
