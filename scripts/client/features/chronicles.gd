extends Feature
## Reads the chronicle aloud at dusk, paints great moments and shows both in a window. A picture must not be felt: the graphics card makes
## it small, it comes back when it is ready, and a worker turns it into a page. Without a graphics card there are no pages.

const KEEP := 12; const WAIT := 3; const SETTLE := 0.35; const SAME := 10000       ## pages that are kept and may wait, seconds until the moment stands, ms in which the same is the same
const FAILED_SAID := "This page could not be written"; const SMALL := 0.12; const FADE := 0.6; const FLASH := 0.25
var days: Array = []       ## [day, lines], newest last, as Chronicles.days
var pages: Array = []      ## {key, line, day, tex, kept}, newest first. kept: 1 is being written, 2 is written
static var _shelf := [0, []]   ## [world, its pages]: who leaves and comes back finds them again
var _lines: Array = []; var _t := -1.0; var _tight := false; var _label := UI.title("", 26)             ## what waits to be read, seconds into the first of them
var _due: Array = []; var _seen := {}; var _stage := ""; var _now := {}; var _task := -1; var _out := []; var _flash := ColorRect.new(); var _eye := Eye.new(Vector2i(Leaf.PIC.size)); var _wide := Eye.new(Saves.VIEW * 2)
var _keeps: Array = []; var _writing := -1; var _said := []; var _press := Press.new(Leaf.SIZE); var _leaf := Leaf.new(); var _stale := false; var _failed := false   ## the last one that was to be kept could not be written

## A viewport that is drawn once and read back without waiting for it.
class Press extends SubViewport:
	static var mail := {}; static var last := 0   ## id -> its answer, null until it comes. Static: that may be when the world is gone, and an answer nobody waits for is dropped
	var _id := 0; var _at := 0; var _since := 0
	static func _come(b: PackedByteArray, k: int) -> void: if mail.has(k): mail[k] = b
	func _drop() -> void: mail.erase(_id); _id = 0
	func _exit_tree() -> void: _drop()
	func _init(s: Vector2i) -> void: size = s; disable_3d = true; gui_disable_input = true; render_target_update_mode = SubViewport.UPDATE_DISABLED
	func go() -> void: _drop(); render_target_update_mode = SubViewport.UPDATE_ONCE; _at = Engine.get_process_frames(); _since = Time.get_ticks_msec()
	## null: not yet. Otherwise the bytes, none if it came to nothing.
	func poll() -> Variant:
		if _id == 0:
			if Engine.get_process_frames() <= _at: return null
			var rd := RenderingServer.get_rendering_device(); var t := RenderingServer.texture_get_rd_texture(get_texture().get_rid()); last += 1; _id = last; mail[_id] = null
			if rd == null or not t.is_valid() or rd.texture_get_data_async(t, 0, _come.bind(_id)) != OK: _drop(); return PackedByteArray()
			return null
		if mail.get(_id) != null: var b: PackedByteArray = mail[_id]; _drop(); return b
		if Time.get_ticks_msec() - _since > 5000 and Engine.get_process_frames() - _at > 60: _drop(); return PackedByteArray()   # both: a slow machine needs its few frames, however long they take
		return null
	## On a worker. Opaque, in the format the graphics card takes as it is, else the main thread would have to convert it.
	static func picture(b: PackedByteArray, s: Vector2i) -> Image:
		var wide := b.size() == s.x * s.y * 8; if not wide and b.size() != s.x * s.y * 4: return null
		var i := Image.create_from_data(s.x, s.y, false, Image.FORMAT_RGBAH if wide else Image.FORMAT_RGBA8, b); if wide: i.linear_to_srgb()
		i.convert(Image.FORMAT_RGB8); return i

## One that sees the screen, as much of it as fits its shape. Not STRETCH_KEEP_ASPECT_COVERED: the texture of a window whose content is scaled
## gives a wrong size, and only a corner would be seen.
class Eye extends Press:
	var _r := TextureRect.new()
	func _ready() -> void: _r.texture = get_tree().root.get_texture(); _r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _r.stretch_mode = TextureRect.STRETCH_SCALE; add_child(_r)
	func go() -> void: var o := Vector2(get_tree().root.size); var k := maxf(size.x / o.x, size.y / o.y); _r.size = o * k; _r.position = (Vector2(size) - _r.size) * 0.5; super()

func _ready() -> void:
	Net.eye = _last
	if _shelf[0] != w.terrain.seed: _shelf = [w.terrain.seed, []]
	pages = _shelf[1]
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _label.grow_vertical = Control.GROW_DIRECTION_BEGIN; _label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _label.add_theme_constant_override("line_spacing", 0); _label.visible = false; w.hud._shadow(_label); w.hud._pin(_label, 0.5, 1.0, Vector2(-450, -170), Vector2(900, 0), w.hud.root)
	_flash.color = Color(UI.INK, 0.0); _flash.mouse_filter = Control.MOUSE_FILTER_IGNORE; _flash.set_anchors_preset(Control.PRESET_FULL_RECT); _flash.visible = false; w.hud.root.add_child(_flash)
	add_child(_eye); add_child(_wide); _press.add_child(_leaf); add_child(_press)
func _exit_tree() -> void:
	if Net.eye == _last: Net.eye = Callable()
	for k in [_task, _writing]: if k >= 0: WorkerThreadPool.wait_for_task_completion(k)
	_task = -1; _writing = -1; if _stage == "bare": Pad.view.visible = true
	for p in _keeps: p.kept = 0

func hello(d: Dictionary) -> void: days = d.get("days", []).duplicate(true)
func on(m: String, d: Variant) -> bool:
	if m == "chronicle": _tell(d[0], d[1], d[2]); return true
	if m == "page": moment(d[0], d[1], d[2]); return true
	if m == "named": _unsay(w.feature("beasts").called(d[0]), d[1])   # and on to the beasts
	return false
## The host has changed a name or taken it away. Its page goes, unless it is being written just now.
func _unsay(was: String, name_: String) -> void:
	if was == "" or was == name_: return
	var gone := func(p: Dictionary) -> bool: return p.key == "named" and p.kept != 1 and Verses.speaks("named", p.line, was)
	for l: Array in [_due, pages]: for p in l.filter(gone): l.erase(p)
	_fresh()
func step(dt: float) -> void: _aloud(dt); still(dt)
## Goes on while the world stands still, see `hud.frozen`: the picture for the save is taken just then, and without this the gauges would stay hidden after it.
func still(dt: float) -> void: _shoot(dt); _write()

# ---------------------------------------------------------------- reading
func _tell(day: int, lines: Array, from: int) -> void:
	var i := days.size(); while i > 0 and days[i - 1][0] >= day: i -= 1
	if from == lines.size() and i < days.size(): var had: Array = days[i][1]; if _lines.any(func(t): return t in had and not t in lines): _lines = _lines.filter(func(t): return not t in had or t in lines); _hush()
	if i < days.size() and days[i][0] == day: days[i] = [day, lines]
	else: days.insert(i, [day, lines])
	if days.size() > Data.CHRONICLE.days: days = days.slice(-Data.CHRONICLE.days)
	if not w.title: _lines.append_array(lines.slice(from)); if _lines.size() > Data.CHRONICLE.most: _lines = _lines.slice(-Data.CHRONICLE.most); _t = -1.0
	_fresh()
## Never over other news nor over a window. Whatever was cut short is read again.
func _aloud(dt: float) -> void:
	var hud = w.hud; if _lines.is_empty() or hud.win != null or hud.banner.visible or is_instance_valid(hud.last): _hush(); return
	var each: float = Data.CHRONICLE.each; if _t < 0.0: _begin()
	_t += dt; _label.modulate.a = smoothstep(0.0, FADE, _t) * (1.0 - smoothstep(each - FADE, each, _t)); if _t >= each: _lines.pop_front(); _hush()
	elif _tight: hud.crowded = true   # after the vote, which also decides about it
func _hush() -> void:
	_t = -1.0; _label.visible = false; if _tight: _tight = false; w.hud.crowded = false
func _begin() -> void:
	var hud = w.hud; var room: float = hud.root.size.x - 32.0; for c: Control in hud.toasts.get_children(): room = minf(room, hud.root.size.x - 2.0 * (c.size.x + 16.0))   # between the news on the left and as much on the right
	var wide := clampf(room, 320.0, 900.0); _label.offset_left = -wide * 0.5; _label.offset_right = wide * 0.5; _label.offset_top = -170.0; _label.offset_bottom = -170.0; _label.text = _lines[0]; _label.visible = true; _t = 0.0; Sfx.play("vesper")
	var f := _label.get_theme_font("font"); var high := f.get_multiline_string_size(_lines[0], HORIZONTAL_ALIGNMENT_CENTER, wide, _label.get_theme_font_size("font_size")).y; var r := Rect2((hud.root.size.x - wide) * 0.5, hud.root.size.y - 170.0 - high, wide, high)
	_tight = [hud.obj_card, hud.pin_card, hud.deal_card].any(func(c): return c.visible and Rect2(c.position, c.size).intersects(r))   # on a small picture the goal makes way

# ---------------------------------------------------------------- the picture
func moment(key: String, text: String, day: int) -> void:
	var now := Time.get_ticks_msec(); var k := [key, day]; if w.title or RenderingServer.get_rendering_device() == null or now - _seen.get(k, -SAME) < SAME or _due.size() >= WAIT + int(_stage == ""): return
	_seen[k] = now; _due.append({key = key, line = text, day = day, t = SETTLE, kept = 0})
## A picture for the save, see `Saves.small`. Asked for when the pause menu opens, where nobody sees the one frame without gauges, and once in a new world.
## Every great moment gives one too.
func glimpse() -> void:
	if not _ours() or RenderingServer.get_rendering_device() == null or _due.any(func(q): return q.key == "view"): return
	_due.push_front({key = "view", t = 0.0}); if _stage == "": _shoot(0.0)   # else after the one that is being taken
## Whoever leaves without the menu, by closing the window, leaves with what they saw last. Here nobody minds waiting for the graphics card.
func _last() -> void:
	if w.title or w.hud.win != null or is_instance_valid(Loading.now) or not _ours() or RenderingServer.get_rendering_device() == null or not RenderingServer.render_loop_enabled: return
	_bare(true); RenderingServer.force_draw(false); var i := get_tree().root.get_texture().get_image(); _bare(false); if i and not i.is_empty(): Net.saver.view = Saves.small(i)
static func _ours() -> bool: return Net.sim != null and Net._saves() and not Net.keeper
var _first := 4.0
## Only the drawing of the gauges stops: hidden, whoever types would lose the field they type in.
func _bare(active: bool) -> void:
	RenderingServer.canvas_item_set_visible(w.hud.root.get_canvas_item(), not active and w.hud.root.visible); if not Pad.view.board.visible: Pad.view.visible = not active
## One step a frame. What the small viewport sees of the great one is always the frame before.
func _shoot(dt: float) -> void:
	for q in _due: q.t -= dt
	if _first > 0.0 and w.hud.win == null and not w.title and not is_instance_valid(Loading.now): _first -= dt; if _first <= 0.0 and _ours() and Net.saver.view.is_empty(): glimpse(); return
	if _flash.visible: _flash.color.a = maxf(0.0, _flash.color.a - 0.35 * dt / FLASH); _flash.visible = _flash.color.a > 0.0
	match _stage:
		"": if _due and _due[0].t <= 0.0: _now = _due.pop_front(); _stage = "bare"; _bare(true)
		"bare":
			_bare(false); if _now.key != "view": _flash.color.a = 0.35; _flash.visible = true
			_sees().go(); _stage = "read"
		"read":
			var b: Variant = _sees().poll(); if b == null: return
			_out = [null]; var out := _out; var plain: bool = _now.key == "" or not _ours(); var of := _sees().size; _task = WorkerThreadPool.add_task(func(): out[0] = _develop(b, of); if out[0] and not plain: out.append(Saves.small(out[0]))); _stage = "develop"
		"develop":
			if not WorkerThreadPool.is_task_completed(_task): return
			WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _stage = ""; if _out.size() > 1 and _ours() and _out[1]: Net.saver.view = _out[1]
			if _out[0] and _now.key not in ["", "view"]: _now.tex = ImageTexture.create_from_image(_out[0]); put(_now); _fresh()
			_out = []; _now = {}
func _sees() -> Eye: return _wide if _now.key == "view" else _eye
static func _develop(b: PackedByteArray, of: Vector2i) -> Image:
	var i := Press.picture(b, of); if i: i.convert(Image.FORMAT_RGBA8); i.generate_mipmaps()
	return i
func put(p: Dictionary) -> void: pages.push_front(p); if pages.size() > KEEP: pages.resize(KEEP)

# ---------------------------------------------------------------- keeping one
func keep(p: Dictionary) -> void: if p.kept == 0: p.kept = 1; _keeps.append(p); if _keeps.size() == 1: _lay_out(p)
func _lay_out(p: Dictionary) -> void: _leaf.show_(p.tex, p.line, p.day); _press.go()
func _write() -> void:
	if _keeps.is_empty(): return
	if _writing < 0:
		var b: Variant = _press.poll(); if b == null: return
		var path := Leaf.file(_keeps[0].day, _keeps[0].key); _said = [FAILED]; var said := _said; _writing = WorkerThreadPool.add_task(func(): said[0] = Leaf.write(Press.picture(b, Leaf.SIZE), path)); return
	if not WorkerThreadPool.is_task_completed(_writing): return
	WorkerThreadPool.wait_for_task_completion(_writing); _writing = -1; var p: Dictionary = _keeps.pop_front(); var well: bool = _said[0] == OK; _kept(p, well); if _keeps: _lay_out(_keeps[0])
## Said in the window, which lies over the news. News only for whoever has closed it, and only if something is wrong.
func _kept(p: Dictionary, well: bool) -> void:
	p.kept = 2 if well else 0; _failed = not well; if not well and (w.hud.win == null or w.hud.tab != "chronicles"): _failed = false; w.hud.toast(FAILED_SAID, "bad")
	_fresh()

# ---------------------------------------------------------------- the window
func page() -> Array: return ["chronicles", "Chronicles"]
## Something new while it is open. Not under a page somebody looks at.
func _fresh() -> void:
	if w.hud.win == null or w.hud.tab != "chronicles": return
	_stale = is_instance_valid(w.hud.over); if not _stale: w.hud._rebuild()
func draw_page(c: Control) -> void:
	w.hud._head(c, "Chronicles"); _stale = false; var both := UI.h(20); both.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(both)
	var l := UI.v(18); var s := UI.scroll(l, Vector2(530, 500)); both.add_child(s); w.hud.scroller = s; if days.is_empty(): l.add_child(UI.wrap(UI.label("The first evening is yet to come.", 16, UI.DIM), 500))
	var g := UI.grid(2, 12); var side := UI.v(10); both.add_child(side); var r := UI.scroll(g, Vector2(410, 300)); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.add_child(r); _place(side); if pages.is_empty(): g.columns = 1; g.add_child(UI.wrap(UI.label("Great moments are painted here and stay until you close the game.", 16, UI.DIM), 380))
	w.hud._rows(pages, func(p): g.add_child(_thumb(p)))
	var back := days.duplicate(); back.reverse(); w.hud._rows(back, func(q): l.add_child(_day(q)))   # after the pages: a controller goes to the first thing to press on, and that must be there at once
## Where the kept ones are, or that it went wrong.
func _place(side: Control) -> void:
	if _failed: side.add_child(UI.wrap(UI.label(FAILED_SAID, 15, UI.BAD), 400))
	if not pages.any(func(p): return p.kept == 2): return
	var at := ProjectSettings.globalize_path("user://pages"); side.add_child(UI.wrap(UI.label(at, 14, UI.DIM), 400)); side.add_child(UI.button("Open folder", func(): OS.shell_open(at)))
func _day(q: Array) -> Control:
	var v := UI.v(5); v.add_child(UI.title("The %s day" % Verses.ordinal(q[0]), 20)); for t in q[1]: v.add_child(UI.wrap(UI.label(t, 16), 500))
	return v
func _thumb(p: Dictionary) -> Control:
	var v := UI.v(6); var b := _sheet(p, SMALL); b.pressed.connect(_large.bind(p)); v.add_child(b); var k := UI.button("Kept" if p.kept == 2 else "Keep", keep.bind(p)); k.disabled = p.kept != 0; k.pressed.connect(func(): k.disabled = p.kept != 0); v.add_child(k); return v
## A page to press on.
static func _sheet(p: Dictionary, k: float) -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; b.custom_minimum_size = Vector2(Leaf.SIZE) * k; for q in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(q, UI.clear_box(Vector2.ZERO))
	var l := Leaf.new(p.tex, p.line, p.day); l.scale = Vector2.ONE * k; b.add_child(l); return b
func _large(p: Dictionary) -> void:
	var hud = w.hud; var o := ColorRect.new(); o.color = Color(UI.INK, 0.72); o.set_anchors_preset(Control.PRESET_FULL_RECT); hud.root.add_child(o); hud.over = o; Sfx.play("open", null, 0.5)
	var high: float = hud.win.size.y * hud.win.scale.y; var b := _sheet(p, high / Leaf.SIZE.y); b.pressed.connect(hud.lift); o.add_child(b); b.set_anchors_and_offsets_preset(Control.PRESET_CENTER); o.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: hud.lift())
	o.tree_exited.connect(func(): if _stale and w.is_inside_tree(): _fresh.call_deferred())

## Every letter in the sizes that appear by themselves, and one picture that nobody gets.
func warm(_stand: Node3D) -> void:
	var all := ""; for i in range(32, 127): all += char(i)
	var v := UI.v(0); for px in Leaf.SIZES + [Leaf.FOOT]: v.add_child(UI.label(all, px, UI.BONE, "title", 600))
	var aloud := UI.title(all, 26); w.hud._shadow(aloud); v.add_child(aloud); v.add_child(UI.title(all, 20)); v.add_child(UI.label(all.substr(33, 26), Leaf.CAPITAL, UI.BONE, "title", 600)); _press.add_child(v); _press.go(); _due.append({key = "", t = 0.0}); for i in 4: await get_tree().process_frame
	v.queue_free()
