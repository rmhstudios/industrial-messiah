extends Feature
## Seven fat years and seven lean: the dream before your eyes, and what the market says of it to everybody. The rules are in scripts/sim/parts/years.gd.

const FADE := 1.2; const READ := 14.0; const SETTLE := 3.0   ## seconds: to come and to go, letters read in one of them, and what is given on top
const TOP := 0.24; const WIDE := 760.0; const VEIL := 0.42   ## how far down the picture it stands, how wide, and how dark it grows behind it
const NAMES := {fat = "Seven fat years", lean = "Seven lean years"}; const WORDS := {fat = "plenty", lean = "famine"}
var sleep := false                                          ## a dream waits for whoever lies down
var phase := ""; var left := 0.0; var thin := 1.0; var who := ""; var goods: Array = []; var signs: Array = []   ## as `Years` has them
var _dream := ""; var _t := -1.0                            ## what is still to be seen, and seconds into it, below 0: not begun
var _veil := ColorRect.new(); var _label := UI.title("", 25); var _tight := false

func _ready() -> void:
	_veil.color = UI.INK; _veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; _veil.set_anchors_preset(Control.PRESET_FULL_RECT); _veil.visible = false; w.hud.root.add_child(_veil); w.hud.root.move_child(_veil, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _label.add_theme_constant_override("line_spacing", 0); _label.visible = false; w.hud._shadow(_label); w.hud._pin(_label, 0.5, TOP, Vector2(-WIDE * 0.5, 0), Vector2(WIDE, 0), w.hud.root)

func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void: sleep = d.get("sleep", false); phase = d.get("phase", ""); left = d.get("left", 0.0); who = d.get("who", ""); goods = d.get("goods", []); signs = d.get("signs", []); thin = d.get("thin", 1.0)
func on(m: String, d: Variant) -> bool:
	if m != "dream": return false
	if not w.title: _dream = Verses.dream(d[0], d[1]); _t = -1.0
	return true

# ---------------------------------------------------------------- what it does to a price
func moved(item: String) -> bool: return WORDS.has(phase) and item in goods
func season(item: String) -> float: return Years.times(phase) if moved(item) else 1.0
## How much less of it the market takes, as Years.deep.
func deep(item: String) -> float: return thin if phase == "lean" and item in goods else 1.0
## The word for a row of the market, "" for any other good. Not while it is only dreamed of: that is for the crew to find out.
func mark(item: String) -> String: return WORDS[phase] if moved(item) else ""
## The two of them on top, else they stand somewhere down the list.
func first(l: Array) -> Array: return l.filter(moved) + l.filter(func(k): return not moved(k))
## What the window hangs on: another order of rows is another window.
func now() -> Array: return goods if WORDS.has(phase) else []
func tone() -> Color: return UI.AMBER if phase == "lean" else UI.DIM

# ---------------------------------------------------------------- the dream
func _long() -> float: return SETTLE + _dream.length() / READ + FADE
func step(dt: float) -> void:
	if phase and not w.resting(): left = maxf(0.0, left - dt)
	if _dream == "": return
	var hud = w.hud; if hud.win != null or hud.banner.visible or w.player.dead: _hide(); return   # and once more from the beginning
	if _t < 0.0:
		if hud.toasts.get_child_count() > 0: return   # first the news
		_begin()
	if _tight and hud.toasts.get_child_count() > 0: _hide(); return
	_t += dt; var k := smoothstep(0.0, FADE, _t) * (1.0 - smoothstep(_long() - FADE, _long(), _t)); _label.modulate.a = k; _veil.color.a = VEIL * k; if _tight: hud.crowded = true   # on a small picture the goal makes way
	if _t >= _long(): _dream = ""; _hide()
func _hide() -> void: _t = -1.0; _label.visible = false; _veil.visible = false; if _tight: _tight = false; w.hud.crowded = false
## Between the gauges on the right and as much on the left.
func _begin() -> void:
	var hud = w.hud; var room: float = hud.root.size.x - 32.0; if hud.right.is_visible_in_tree(): room = minf(room, hud.root.size.x - 2.0 * (hud.right.size.x + 40.0))
	var wide := clampf(room, 320.0, WIDE); _label.add_theme_font_size_override("font_size", 34 if wide > 560.0 else 24); _tight = wide < WIDE; _label.offset_left = -wide * 0.5; _label.offset_right = wide * 0.5; _label.offset_top = maxf(0.0, hud.top.size.y + 16.0 - TOP * hud.root.size.y) if hud.top.visible else 0.0; _label.offset_bottom = _label.offset_top; _label.text = _dream; _label.modulate.a = 0.0; _veil.color.a = 0.0; _label.visible = true; _veil.visible = true; _t = 0.0; Sfx.play("vesper")

# ---------------------------------------------------------------- in the market
## On top of what is sold: what was dreamed, and once it has begun which years these are and how long they last. Out of sight while there is nothing.
func card(live: Array) -> Control:
	var p := UI.card(12); var v := UI.v(4); p.add_child(v); var r := UI.h(12); v.add_child(r); var t := UI.label("", 16, UI.BONE, "body", 600); r.add_child(t); r.add_child(UI.gap()); var l := UI.label("", 15); r.add_child(l); var say := UI.wrap(UI.label("", 14, UI.DIM), 900); v.add_child(say)
	var f := func() -> void:
		p.visible = phase != ""; if phase == "": return
		var on_ := NAMES.has(phase); var told := Verses.dream(goods, signs); t.text = NAMES[phase] if on_ else "%s dreamed" % who; l.text = "%s left" % UI.clock(left) if on_ else ""; say.text = "%s dreamed: %s" % [who, told] if on_ else told
	f.call(); live.append(f); return p

# ---------------------------------------------------------------- behind the cover
## The dream itself, for a moment.
func warm(_stand: Node3D) -> void:
	_label.text = Verses.dream(["glass", "gear"], [0, 0]); _label.modulate.a = 1.0; _veil.color.a = VEIL; _label.visible = true; _veil.visible = true; for i in 4: await get_tree().process_frame
	if _t < 0.0: _hide()
