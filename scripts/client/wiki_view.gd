class_name WikiView
extends HBoxContainer
## The wiki to read: its pages at the left, or what a search finds, and one page at the right. It stands in the window of the feature and in the title
## menu. A page is made some blocks per frame, and its pictures are decoded on other threads. What comes before the heading you asked for is made last,
## aside, and put above it once it is complete: the longest page takes a quarter of a second.

const LIST := 262.0; const SIDE := 282.0; const PAGE := 772.0; const US := 3000; const HID := 9000   ## widths of a row and its list, of what is read, and microseconds a frame for making it
static var here := ["getting-started", "", ""]   ## [page, heading, row of a table]: where you read last
static var past: Array = []                      ## where you were before, [page, metres scrolled]
var _find := UI.edit("", "Search", _look, SIDE); var _side := UI.v(0); var _list: ScrollContainer; var _rows := {}
var _head := UI.h(12); var _name := UI.title("", UI.TITLE); var _back: Button; var _body := UI.v(9); var _upper: VBoxContainer; var _lower: VBoxContainer; var _into: VBoxContainer; var _aside := Control.new(); var _page: ScrollContainer
var _jobs: Array[Callable] = []; var _to: Control; var _down := 0.0; var _wait := 0; var _seen := false; var _open := {}; var _marks := PackedStringArray(); var _cold: Array = []   ## _to: what to scroll to once it is made, _down: or how far. _seen: the page shows. _wait: frames until all of it has its size. _open: spoilers asked for. _cold: pages not read yet

var page := PAGE   ## of what is read, less where the window has less room

func _init(tall: float, less := 0.0) -> void:
	page -= less
	add_theme_constant_override("separation", 20); var l := UI.v(10); add_child(l); l.add_child(_find); _list = UI.scroll(_side, Vector2(SIDE, tall - 48.0)); l.add_child(_list); _find.gui_input.connect(_typed); _find.text_submitted.connect(func(_t): _first())
	var r := UI.v(10); add_child(r); _head.custom_minimum_size.y = 38; r.add_child(_head); _back = UI.button("Previous page", back, false, UI.NOTE); _back.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _head.add_child(_name); _head.add_child(UI.gap()); _head.add_child(_back)
	_page = UI.scroll(_body, Vector2(page + 20.0, tall - 48.0)); r.add_child(_page)
	_aside.modulate.a = 0.0; _aside.clip_contents = true; _aside.mouse_filter = Control.MOUSE_FILTER_IGNORE; _find.add_child(_aside)   # there no controller finds it, and no container moves it
	for g in Wiki.groups(): _cold.append_array(g[1])
	_contents(); _show()
func _process(_dt: float) -> void:
	_reap(); var t := Time.get_ticks_usec()
	while _jobs and Time.get_ticks_usec() - t < (US if _seen else HID): _jobs.pop_front().call()
	if _wait > 0 and (_jobs.is_empty() or not _seen and _enough()): _wait -= 1; if _wait == 0: _settle()
	if _jobs.is_empty() and _wait == 0 and _cold: Wiki.page(_cold.pop_front())   # so that the first search has less to read
## There is a whole picture of the page from where you want to read.
func _enough() -> bool: return (is_instance_valid(_to) or here[1] == "") and (here[2] == "" or is_instance_valid(_to) and _to.has_meta("row")) and _lower.size.y > _top() + _page.size.y + 40.0
func _top() -> float: return _to.global_position.y - _lower.global_position.y - (90.0 if _to.has_meta("row") else 4.0) if is_instance_valid(_to) else _down

# ---------------------------------------------------------------- the left side
static func _wipe(c: Control) -> void: for q in c.get_children(): c.remove_child(q); q.queue_free()
func _contents() -> void:
	_wipe(_side); _rows.clear()
	for g: Array in Wiki.groups():
		var t := UI.label(g[0], UI.NOTE, UI.AMBER, "body", 700); t.custom_minimum_size.y = 34; t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; _side.add_child(t)
		for id: String in g[1]: var b := _row(30.0, go.bind(id)); _rows[id] = b; UI.row(b, id == here[0]); b.set_meta("what", id); b.text = Wiki.page(id).title; b.tooltip_text = Wiki.page(id).says; _side.add_child(b)
func _row(tall: float, f: Callable) -> Button:
	var b := UI.button("", f, false, UI.NOTE); b.custom_minimum_size = Vector2(LIST, tall); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; b.set_meta("beside", _page); UI.row(b); return b
func _look(t: String) -> void:
	t = t.strip_edges(); _list.scroll_vertical = 0
	if t.length() < 2: if _marks: _marks = []; _contents(); _show()
	if t.length() < 2: return
	_marks = PackedStringArray(Array(t.to_lower().split(" ", false)).filter(func(q): return q.length() > 1)); _wipe(_side); _rows.clear(); var l := Wiki.search(t)
	if l.is_empty(): _side.add_child(UI.label("Nothing found", UI.NOTE, UI.DIM))
	for r: Dictionary in l:
		var b := _row(0.0, go.bind(r.page, r.slug)); var v := UI.v(0); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.position = Vector2(14, 6); b.add_child(v)
		for q in [[r.head if r.head else r.title, 15, UI.BONE, 700], [r.title if r.head else "", 13, UI.AMBER, 600], [r.say, 13, UI.DIM, 500]]: if q[0]: v.add_child(UI.wrap(UI.label(q[0], q[1], q[2], "body", q[3]), LIST - 28.0))
		v.minimum_size_changed.connect(func(): b.custom_minimum_size.y = v.get_combined_minimum_size().y + 12.0); b.custom_minimum_size.y = v.get_combined_minimum_size().y + 12.0; _side.add_child(b)
func _typed(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE and _find.text != "": _find.accept_event(); _find.text = ""; _look("")
func _first() -> void: for b in _side.get_children(): if b is Button: b.pressed.emit(); return
func type() -> void: if not Pad.lit(): _find.grab_focus(); _find.edit()

# ---------------------------------------------------------------- which page
func go(id: String, slug := "", row := "") -> void:
	if Wiki.page(id).is_empty(): return
	if id != here[0] or slug: past.append([here[0], _page.scroll_vertical]); if past.size() > 50: past.pop_front()
	if _rows.has(here[0]): UI.row(_rows[here[0]])
	here = [id, slug, row]; if _rows.has(id): UI.row(_rows[id], true)
	_show()
func back() -> void:
	if past.is_empty(): return
	var q: Array = past.pop_back(); if _rows.has(here[0]): UI.row(_rows[here[0]])
	here = [q[0], "", ""]; if _rows.has(q[0]): UI.row(_rows[q[0]], true)
	_show(q[1])
func _follow(url: String) -> void:
	var to := Wiki.link(here[0], url); Sfx.play("click")
	if to[0] == "page": go(to[1], to[2])
	else: OS.shell_open(to[1])
## Makes the page. down: how far it is scrolled then, if no heading is asked for.
func _show(down := 0.0) -> void:
	var p := Wiki.page(here[0]); _wipe(_body); _wipe(_aside); _jobs.clear(); _to = null; _down = down; _wait = 3; _page.scroll_vertical = 0; _name.text = p.title; _back.disabled = past.is_empty()
	_upper = UI.v(9); _lower = UI.v(9); _aside.add_child(_upper); _body.add_child(_lower); _seen = here[1] == "" and down <= 0.0; _body.modulate.a = float(_seen)   # it is seen once it stands where it should
	var l: Array = p.blocks; var from := 0; if here[1]: for i in l.size(): if l[i].k == "h" and l[i].slug == here[1]: from = i; break
	_jobs.append(func(): _into = _lower); if from == 0: _index(l)
	_blocks(l, from, l.size(), here[2]); if p.foot: _jobs.append(_foot.bind(p.foot))
	if from: _jobs.append(func(): _into = _upper); _index(l); _blocks(l, 0, from, "")
func _index(l: Array) -> void:
	var heads := l.filter(func(b): return b.k == "h" and b.level == 2 and not b.has("hide")); if heads.size() > 2: _jobs.append(_parts.bind(heads))
func _blocks(l: Array, from: int, to: int, row: String) -> void:
	var hid := ""
	for b: Dictionary in l.slice(from, to):
		var h: String = b.get("hide", ""); if h and h != hid: _jobs.append(_veil.bind(h))
		hid = h; if h and not _open.has(here[0] + h): continue
		if b.k == "table": _table(b, row)
		else: _jobs.append(_block.bind(b))
## What there is has its size: it shows, and what belongs above goes there without anything moving that you see.
func _settle() -> void:
	if not _seen and not _jobs.is_empty(): _page.scroll_vertical = int(_top()); _show_it(); _wait = 3; return
	var y := float(_page.scroll_vertical) if _seen else _top()
	if _upper.get_child_count() and _upper.get_parent() == _aside: _aside.remove_child(_upper); _body.add_child(_upper); _body.move_child(_upper, 0); _at.call_deferred(y, 3)
	elif y > 0.0: _at.call_deferred(y, 3)
	if not _seen: _show_it()
## Boxes in boxes are laid out one after another, all of them before the next picture: only behind them there is room to scroll.
func _at(y: float, more: int) -> void:   # y: from where _lower begins. Asked again, as what stands above it gets its height only now
	_page.scroll_vertical = int(y + _lower.position.y); if more: _at.call_deferred(y, more - 1)
func _show_it() -> void:
	_seen = true; _body.modulate.a = 1.0; if _rows.has(here[0]): _list.ensure_control_visible(_rows[here[0]])

# ---------------------------------------------------------------- what stands on it
func _parts(heads: Array) -> void: _flow(heads.map(func(b): return [Wiki.plain(b.runs), _reach.bind(b.slug)]))
func _reach(slug: String) -> void: go(here[0], slug)
func _foot(l: Array) -> void: _into.add_child(UI.line()); _flow(l.map(func(q): return [q[0], _follow.bind(q[1])]))
func _flow(l: Array) -> void:
	var f := HFlowContainer.new(); f.custom_minimum_size.x = page; f.add_theme_constant_override("h_separation", 6); f.add_theme_constant_override("v_separation", 6); _into.add_child(f)
	for q in l: f.add_child(UI.button(q[0], q[1], false, UI.NOTE))
func _veil(h: String) -> void:
	var k: String = here[0] + h; if _open.has(k): return
	var b := UI.button(h, func(): _open[k] = true; here = [here[0], "", ""]; _show(maxf(1.0, _page.scroll_vertical))); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; _into.add_child(b)
func _block(b: Dictionary) -> void:
	match b.k:
		"h":
			var air := Control.new(); air.custom_minimum_size.y = 6.0 if b.level == 2 else 0.0; _into.add_child(air)
			var t := UI.title(Wiki.plain(b.runs), UI.TITLE) if b.level == 2 else UI.label(Wiki.plain(b.runs), UI.LEAD, UI.AMBER, "body", 700); _into.add_child(UI.wrap(t, page)); if b.slug == here[1] and not is_instance_valid(_to): _to = air
		"p": _into.add_child(_words(b.runs, page, 16))
		"li":
			var r := UI.h(8); var n := UI.label("%d." % b.n if b.n else "•", UI.TEXT, UI.AMBER, "num", 700); n.custom_minimum_size.x = 24; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; r.add_child(n); r.add_child(_words(b.runs, page - 32.0, 16)); _into.add_child(r)
		"img": _into.add_child(_picture(b.src)); _into.add_child(UI.wrap(UI.label(b.alt, UI.NOTE, UI.DIM), page))
		"code": var c := UI.lit(Vector2(14, 10)); c.add_child(UI.wrap(UI.label(b.text, UI.NOTE, UI.BONE, "num", 600), page - 28.0)); _into.add_child(c)
		"flow": _into.add_child(Flow.make(b.nodes, b.edges, page))

## A piece of text. Plain words are a Label, which costs less.
func _words(runs: Array, wide: float, px: int, right := false) -> Control:
	var t := Wiki.plain(runs); var low := t.to_lower()
	if runs.all(func(r): return r.size() == 1) and not Array(_marks).any(func(q): return low.contains(q)):
		var l := UI.wrap(UI.label(t, px, UI.BONE, "body", 600), wide); if right: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; return l
	var s := ""; for r: Dictionary in runs: s += _bb(r)
	var c := UI.prose("[right]%s[/right]" % s if right else s, wide, px); c.meta_clicked.connect(func(u): _follow(u)); return c
func _bb(r: Dictionary) -> String:
	if r.has("img"): var w: int = r.w if r.w else 48; return "[img=%dx%d]%s[/img]" % [w, w, Wiki.path(r.img)]
	var s := _marked(r.t)
	if r.has("c"): s = "[code]%s[/code]" % s
	if r.has("b"): s = "[b]%s[/b]" % s
	if r.has("i"): s = "[i]%s[/i]" % s
	if r.has("url"): s = "[color=#%s][url=%s]%s[/url][/color]" % [UI.AMBER.to_html(false), r.url, s]
	return s
## What was searched for lies on a light ground.
func _marked(t: String) -> String:
	var low := t.to_lower(); var s := ""; var i := 0; var on := low.length() == t.length()
	while on and _marks:
		var at := -1; var n := 0
		for q in _marks: var k := low.find(q, i); if k >= 0 and (at < 0 or k < at): at = k; n = q.length()
		if at < 0: break
		s += _safe(t.substr(i, at - i)) + "[bgcolor=#%s]%s[/bgcolor]" % [UI.STRAW.to_html(false), _safe(t.substr(at, n))]; i = at + n
	return s + _safe(t.substr(i))
static func _safe(t: String) -> String: return t.replace("[", "[lb]")

# ---------------------------------------------------------------- tables
const CELL := 14   ## size of its letters
## Every column gets what its longest cell asks for, as long as there is room. Then those that can break their lines share what is left.
static func widths(b: Dictionary, wide: float) -> Array:
	var f := UI.font("body", 700); var most: Array = []; var least: Array = []; var n: int = maxi(b.head.size(), b.right.size())
	for i in n: most.append(8.0); least.append(8.0)
	for row: Array in b.rows + [b.head]:
		for i in mini(row.size(), n):
			for r: Dictionary in row[i]: if r.has("img"): least[i] = maxf(least[i], r.w if r.w else 48); most[i] = maxf(most[i], least[i])
			var t := Wiki.plain(row[i]); most[i] = maxf(most[i], f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, CELL).x + 3.0)
			for q in t.split(" "): least[i] = maxf(least[i], f.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, CELL).x + 3.0)
	var sum := func(l: Array) -> float: return l.reduce(func(x, y): return x + y, 0.0)
	var a: float = sum.call(most); var c: float = sum.call(least)
	if a <= wide:
		if n and not b.right[n - 1]: most[n - 1] += wide - a
		return most.map(floorf)
	if c >= wide: return least.map(func(x): return floorf(x * wide / c))
	return range(n).map(func(i): return floorf(least[i] + (most[i] - least[i]) * (wide - c) / (a - c)))
func _table(b: Dictionary, row: String) -> void:
	var w := []; _jobs.append(func(): w.append_array(widths(b, page - 16.0 - 14.0 * (maxi(b.head.size(), b.right.size()) - 1))))
	if b.head: _jobs.append(func(): _line(b.head, w, b.right, "", true))
	for r: Array in b.rows: _jobs.append(func(): _line(r, w, b.right, row))
func _line(row: Array, w: Array, right: Array, seek: String, head := false) -> void:
	var on := seek != "" and row.any(func(c): return Wiki.plain(c).strip_edges() == seek); var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UI.box(UI.WARM, 6, Vector2(8, 5), "flat", UI.SPICE) if on else UI.box(UI.SUNK, 4, Vector2(8, 5), "flat") if head else UI.clear_box(Vector2(8, 3)))
	var h := UI.h(14); p.add_child(h); for i in mini(row.size(), w.size()): h.add_child(_words(row[i].map(func(r): return r.merged({b = true})) if head else row[i], w[i], CELL, right[i] if i < right.size() else false))
	_into.add_child(p); if not head: _into.add_child(UI.line())
	if on and not (is_instance_valid(_to) and _to.has_meta("row")): _to = p; p.set_meta("row", true)

# ---------------------------------------------------------------- pictures
static var _loads: Array = []   ## [task, box for the picture, the frame it goes into]. A task has to be waited for, also when the page is gone
static func _load(src: String, box: Array) -> void: box.append(Wiki.picture(src))
func _picture(src: String) -> Control:
	var t := TextureRect.new(); t.custom_minimum_size = Vector2(page, page * Wiki.shape(src)); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var box := []; _loads.append([WorkerThreadPool.add_task(_load.bind(src, box)), box, weakref(t)]); return t
static func _reap() -> void:
	for l: Array in _loads.duplicate():
		if not WorkerThreadPool.is_task_completed(l[0]): continue
		WorkerThreadPool.wait_for_task_completion(l[0]); _loads.erase(l); var t: TextureRect = l[2].get_ref(); var i: Image = l[1][0]
		if t and i: i.generate_mipmaps(); t.texture = ImageTexture.create_from_image(i)
		return   # one a frame

## What is made of what, from left to right.
class Flow extends Control:
	const BOX := Vector2(106, 40); const AIR := 12.0
	var _at := {}; var _names := {}; var _ways: Array = []; var _k := 1.0   ## smaller where there is no room for boxes and ways
	static func make(nodes: Dictionary, edges: Array, wide: float) -> Flow:
		var f := Flow.new(); f._names = nodes; f._ways = edges; f.mouse_filter = Control.MOUSE_FILTER_IGNORE; var deep := {}; for k in nodes: deep[k] = 0
		for i in nodes.size(): for e in edges: deep[e[1]] = mini(maxi(deep[e[1]], deep[e[0]] + 1), nodes.size())   # each behind all it is made of
		for k in nodes: var l := edges.filter(func(e): return e[0] == k).map(func(e): return deep[e[1]] - 1); if l and not edges.any(func(e): return e[1] == k): deep[k] = l.min()   # and what comes out of the ground right before its use
		var cols := []; for i in (deep.values().max() as int) + 1: cols.append(nodes.keys().filter(func(k): return deep[k] == i))
		var most: int = cols.map(func(c): return c.size()).max(); var tall := most * (BOX.y + AIR); f._k = minf(1.0, wide / (cols.size() * (BOX.x + 20.0) - 20.0)); f.custom_minimum_size = Vector2(wide, tall * f._k); wide /= f._k
		for turn in 8:   # each beside those it hangs together with
			for c: Array in cols:
				var mean := {}
				for k in c: var l: Array = edges.filter(func(e): return k in e).map(func(e): return e[1] if e[0] == k else e[0]).filter(func(o): return f._at.has(o)).map(func(o): return f._at[o].y); mean[k] = l.reduce(func(x, y): return x + y, 0.0) / l.size() if l else 0.0
				c.sort_custom(func(x, y): return mean[x] < mean[y]); for i in c.size(): f._at[c[i]] = Vector2(cols.find(c) * (wide - BOX.x) / maxf(1.0, cols.size() - 1.0), (i + 0.5) * tall / c.size() - BOX.y * 0.5)
		return f
	func _draw() -> void:
		var f := UI.font("body", 700); draw_set_transform(Vector2.ZERO, 0.0, Vector2(_k, _k))
		for e in _ways:
			var a: Vector2 = _at[e[0]] + Vector2(BOX.x, BOX.y * 0.5); var b: Vector2 = _at[e[1]] + Vector2(-1.0, BOX.y * 0.5); var m := maxf(14.0, (b.x - a.x) * 0.5); var l := PackedVector2Array(); for i in 17: l.append(a.bezier_interpolate(a + Vector2(m, 0), b - Vector2(m, 0), b, i / 16.0))
			draw_polyline(l, UI.COPPER.darkened(0.15), 1.8, true); draw_colored_polygon(PackedVector2Array([b, b + Vector2(-7, -4), b + Vector2(-7, 4)]), UI.DIM)
		for k in _names: var r := Rect2(_at[k], BOX); draw_style_box(UI.box(UI.INK, 6, Vector2.ZERO), r); var t := f.get_multiline_string_size(_names[k], HORIZONTAL_ALIGNMENT_CENTER, BOX.x - 8.0, 13); draw_multiline_string(f, r.position + Vector2(4, (BOX.y - t.y) * 0.5 + f.get_ascent(13)), _names[k], HORIZONTAL_ALIGNMENT_CENTER, BOX.x - 8.0, 13, -1, UI.BONE)
