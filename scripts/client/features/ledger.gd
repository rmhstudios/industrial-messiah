extends Feature
## The page of the stores window about what is made and used a minute, see the part `ledger`. The host counts and tells it while the page
## is open. Which machines make something and why they stand still is worked out here.

const Part_ := preload("res://scripts/sim/parts/ledger.gd")
const ASK := 3.0             ## seconds between the words that keep the page open, see KEEP of the part
const SHOW := 60.0; const NEAR := 8.0   ## "Show" leads for so long, or until this near to its side
const SPANS := ["10 min", "1 h", "10 h", "All"]
const WIDE := Vector2(952, 414); const NUM := 88.0; const NAME := 150.0; const STORED := 72.0; const LINE := 200.0
static var span := 0         ## which of `SPANS` is looked at, kept while the game runs
var told := {}               ## row -> [made and used over a minute, over ten, over the span, line of made, line of used], as NativeLedger packs them
var told_span := -1          ## the span that `told` tells of
var open_id := -1            ## the row whose machines are shown
var mark := 0                ## id of the machine that "Show" leads to
var more_open := false       ## the goods that do not matter here now are unfolded
var _upper := {}             ## row -> true: what stands above that fold, decided when the page opens and when its span changes, not while numbers do
var _stale := true; var _at := -1   ## _stale: closed since that was decided. _at: the span it was decided by, -1 until the host has told of it
var _mark_left := 0.0; var _on := false; var _ask := 0.0; var _look := 0.0; var _losing := {}

static func talents() -> int: return Data.KEYS.size()
static func power() -> int: return Data.KEYS.size() + 1
func shown() -> bool: return w.hud != null and w.hud.win != null and w.hud.tab == "stores" and w.hud.pages.stores.tab == 1

func on(m: String, d: Variant) -> bool:
	if m != "ledger": return false
	if d.size() < 4 or d[2] != span: return true   # the answer to a question that is not asked any more
	told = Part_.decode(d); told_span = span; if _at != span and not _stale: _decide(); _at = span
	_look = 0.0; if shown(): w.hud.run_live()
	return true
func _process(dt: float) -> void:
	if mark:
		var b: Factory.B = w.fac.all.get(mark); _mark_left -= dt
		if b == null or _mark_left <= 0.0 or Factory.gap(b, w.player.p2()) < NEAR: mark = 0
	var now := shown(); _ask -= dt; _look -= dt
	if not now: _stale = true
	if now != _on or now and _ask <= 0.0: _on = now; ask(now)
	# other rows, another order or another word about a machine: the window is made anew, as when anything else in it changes
	# once a second is enough, and the machines of a large factory are many
	if now and _look <= 0.0 and w.hud.nxt.is_empty() and w.hud.cur.get("slot") == "stores1": _look = 1.0; if w.hud.cur.key != key(): w.hud.renew()

func ask(open: bool) -> void: _ask = ASK; Net.send("ledger", [open, span])
func look(i: int) -> void:
	if i == span: return
	span = i; _at = -1; ask(true); w.hud.rebuild()

func goal() -> Array:
	var b: Factory.B = w.fac.all.get(mark) if mark else null
	return [b.center(), b.def.name] if b else []

# ---------------------------------------------------------------- what the page says
## [made a minute, used a minute] over the last minute and over the span, the latter empty until the host has told of it. Power, in kW:
## what is made and asked for right now, and the mean of it.
func values(row: int) -> Array:
	var v: Array = told.get(row, []); var now: Array = [w.st.gen, w.st.draw] if row == power() else v.slice(0, 2) if v else [0.0, 0.0]
	return now + ([] if told_span != span else v.slice(4, 6) if v else [0.0, 0.0])
## More is used than made, over ten minutes whatever span is looked at. It takes a clear gap to begin and has to be nearly gone to end, so that rows do not change places all the time.
func losing(row: int) -> bool:
	var v: Array = told.get(row, []); var made: float = w.st.gen if row == power() else v[2] if v else 0.0; var used: float = w.st.draw if row == power() else v[3] if v else 0.0
	if used > made * 1.03 + 0.2: _losing[row] = true
	elif used <= made * 1.005 + 0.05: _losing.erase(row)
	return _losing.has(row)
## Rows with something to say: what loses first, then power, talents and the goods as they are listed everywhere.
func order() -> Array:
	var all := [power(), talents()]
	for k in Data.ITEMS: var i: int = Data.IDX[k]; if told.has(i) or w.st.made.get(k, 0) > 0 or w.st.storage.get(k, 0) > 0: all.append(i)
	var first := []; var rest := []
	for i in all: (first if losing(i) else rest).append(i)
	return first + rest
## Does a row matter here: there is some in stores, it was made or used in a time shown, or the crew has marked it or you have pinned it.
func matters(row: int) -> bool:
	if row >= talents(): return true
	var k: String = Data.KEYS[row]; var a: Feature = w.feature("alerts")
	return w.st.storage.get(k, 0) > 0 or losing(row) or values(row).any(func(x): return x >= 0.05) or a.limits.has(k) or k in a.pins()
func _decide() -> void:
	_upper = {}; for row in order(): if matters(row): _upper[row] = true
## [the rows above the fold, those below it], each as in `order`.
func parts() -> Array:
	if _stale: _stale = false; more_open = false; _at = -1; _decide()
	var all := order(); return [all.filter(func(r): return _upper.has(r)), all.filter(func(r): return not _upper.has(r))]
func flip_more() -> void: more_open = not more_open; get_viewport().gui_release_focus(); w.hud.rebuild()

func _makes(b: Factory.B, row: int) -> bool:
	if row == power(): return b.def.get("power", 0) > 0
	if row == talents(): return b.kind == "seller"
	var k: String = Data.KEYS[row]
	match b.kind:
		"crafter", "grower": return Data.RECIPES.has(b.recipe) and Data.RECIPES[b.recipe].output.has(k)
		"miner": return b.data.get("item", "") == k
		"derrick", "pad": return k == "raw_spice"
	return false
## What is told of the machines that make a row: [words, ids of those that "Show" goes to].
func machines(row: int) -> Array:
	var types := {}
	for b: Factory.B in w.fac.machines:
		if not _makes(b, row): continue
		if not types.has(b.type): types[b.type] = [b.def.name, [], {}]
		var t: Array = types[b.type]; t[1].append(b.id); var why := w.trouble(b)
		if why != "":
			if not t[2].has(why): t[2][why] = []
			t[2][why].append(b.id)
	var out := []
	for t: Array in types.values():
		out.append(["%d × %s" % [t[1].size(), t[0]], [] if t[2] else t[1]])
		for why: String in t[2]: var n: int = t[2][why].size(); out.append(["%d %s still: %s" % [n, "stands" if n == 1 else "stand", why], t[2][why]])
	return out
## Changes when the window has to be made anew.
func key() -> String: return "%s%s%d,%d%s" % [parts(), more_open, span, open_id, machines(open_id).map(func(q): return q[0]) if open_id >= 0 else []]

func toggle(row: int) -> void: open_id = -1 if open_id == row else row; w.hud.rebuild()
func lead(ids: Array) -> void:
	var p := w.player.p2(); var best: Factory.B = null
	for bid in ids: var b: Factory.B = w.fac.all.get(bid); if b and (best == null or Factory.gap(b, p) < Factory.gap(best, p)): best = b
	if best == null: return
	mark = best.id; _mark_left = SHOW; w.hud.close()

# ---------------------------------------------------------------- the page
static func amount(v: float) -> String: return "0" if v < 0.05 else ("%.1f" % v).trim_suffix(".0") if v < 9.95 else UI.short(roundf(v))
static func _right(l: Label, wide: float) -> Label: l.custom_minimum_size.x = wide; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.clip_text = true; return l
static func _room(wide: float) -> Control: var c := Control.new(); c.custom_minimum_size.x = wide; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
static func _line_up(r: HBoxContainer) -> MarginContainer: var m := MarginContainer.new(); m.add_theme_constant_override("margin_left", 10); m.add_child(r); return m

## Fills the window under its title, see windows/stores.gd.
func sheet(c: Control) -> void:
	var se: Search = w.hud.add_search(c)
	var top := UI.h(8); var sub := UI.h(8)
	for r in [top, sub]: for wide in [14.0, 24.0, NAME]: r.add_child(_room(wide))
	var last := UI.label("Last minute", UI.NOTE, UI.DIM, "body", 600); last.custom_minimum_size.x = NUM * 2 + 8; last.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; last.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(last)
	var mid := CenterContainer.new(); mid.custom_minimum_size.x = NUM * 2 + 8; mid.add_child(UI.tabs(SPANS, span, look)); top.add_child(mid)
	for t in ["Made", "Used", "Made", "Used"]: sub.add_child(_right(UI.label(t, UI.NOTE, UI.DIM), NUM))
	sub.add_child(_right(UI.label("Stored", UI.NOTE, UI.DIM), STORED))
	var legend := UI.h(6); legend.custom_minimum_size.x = LINE; for used in [false, true]: var s := Sample.new(); s.used = used; legend.add_child(s); legend.add_child(UI.label("Used" if used else "Made", UI.NOTE, UI.DIM))
	sub.add_child(legend); c.add_child(_line_up(top)); c.add_child(_line_up(sub))
	var list := UI.v(4); w.hud.add_scroll(c, list, WIDE - Vector2(0, 50)); se.scroll = w.hud.scroller; list.add_child(se.none); se.group(list, null, false); w.hud.live.append(se.sift)
	var q := parts(); var rest: Array = q[1]
	w.hud.fill_rows(q[0] + ([-1] if rest else []) + rest, func(row: int):
		if row < 0: se.more = UI.fold(UI.label("%d more" % rest.size(), UI.NOTE), more_open, flip_more, "ledger more"); list.add_child(se.more)
		else:
			var l: Array = [_row(row)]; if row == open_id: l.append(_detail(row))
			for x: Control in l: Search.mark(x, [Data.ITEMS[Data.KEYS[row]].name if row < talents() else "Power" if row == power() else "Talents"]); x.set_meta("fold", not more_open and row in rest); list.add_child(x)
		se.sift())

func _row(row: int) -> Button:
	var good := row < talents(); var k: String = Data.KEYS[row] if good else ""
	var b := Button.new(); b.custom_minimum_size = Vector2(924, 40); b.focus_mode = Control.FOCUS_NONE; UI.faces(b, row == open_id, 7.0); b.set_meta("what", "ledger%d" % row); b.set_meta("row", row)
	b.pressed.connect(func(): Sfx.play("click"); toggle(row))
	var r := UI.h(8); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = 10; r.offset_right = -10; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(r)
	var arrow := Down.new(); r.add_child(arrow)
	if good: r.add_child(UI.Chip.make(k, 24))
	elif row == power(): r.add_child(UI.icon("turbine", 24))
	else: var coin := UI.label("◎", UI.LEAD); coin.custom_minimum_size.x = 24; coin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; r.add_child(coin)
	var name_ := UI.label(Data.ITEMS[k].name if good else "Power" if row == power() else "Talents", UI.NOTE); name_.custom_minimum_size.x = NAME; name_.clip_text = true; name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(name_)
	var nums := []; for i in 4: var l := _right(UI.label("", UI.NOTE, UI.BONE, "num", 600), NUM); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(l); nums.append(l)
	var stored := _right(UI.label("", UI.NOTE, UI.DIM, "num", 600), STORED); stored.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(stored)
	var trace := Trace.new(); trace.custom_minimum_size = Vector2(LINE, 30); trace.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(trace)
	var f := func():
		var v := values(row); var bad := losing(row); var unit := " kW" if row == power() else " / min"; arrow.visible_now(bad)
		for i in 4:
			nums[i].text = amount(v[i]) + unit if i < v.size() else ""
			if i < v.size(): nums[i].add_theme_color_override("font_color", UI.DIM if v[i] < 0.05 else UI.BAD if bad and i % 2 == 1 else UI.BONE)
		stored.text = UI.short(w.st.storage.get(k, 0)) if good else UI.short(w.st.credits) if row == talents() else ""
		var t: Array = told.get(row, []) if told_span == span else []; trace.stretch = span == 3
		if t: trace.put(t[6], t[7])
		else: trace.put(PackedByteArray(), PackedByteArray())
	f.call(); w.hud.live.append(f); return b

func _detail(row: int) -> PanelContainer:
	var p := UI.card(10); var v := UI.v(4); p.add_child(v); var l := machines(row)
	if l.is_empty(): v.add_child(UI.label("No machine makes this", UI.NOTE, UI.DIM))
	for q: Array in l:
		var r := UI.h(12); r.custom_minimum_size.y = 30; var t := UI.label(q[0], UI.NOTE); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(t); r.add_child(UI.gap()); v.add_child(r)
		if q[1]: var bt := UI.button("Show", lead.bind(q[1]), false, UI.NOTE); bt.set_meta("what", "show" + q[0].get_slice(" ", 1) + q[0].get_slice(":", 1)); r.add_child(bt)
	return p

## The mark of a row that loses: a point downwards, so that it is not told by colour alone.
class Down extends Control:
	var bad := false
	func _init() -> void: custom_minimum_size = Vector2(14, 14); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func visible_now(x: bool) -> void: if x != bad: bad = x; queue_redraw()
	func _draw() -> void: if bad: draw_colored_polygon(PackedVector2Array([Vector2(1, 3), Vector2(13, 3), Vector2(7, 13)]), UI.BAD)

class Sample extends Control:
	var used := false
	func _init() -> void: custom_minimum_size = Vector2(22, 14); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if used: draw_multiline(PackedVector2Array([Vector2(0, 7), Vector2(6, 7), Vector2(9, 7), Vector2(15, 7), Vector2(18, 7), Vector2(22, 7)]), UI.AMBER, 2.0)
		else: draw_line(Vector2(0, 7), Vector2(22, 7), UI.GOOD, 2.0)
## The span that is looked at, the newest at the right, a point for every slot of it, both on the same scale. Made is a whole line, used a broken
## one. The whole garden fills the width, however many slots it has.
class Trace extends Control:
	const POINTS := 60
	var made := PackedByteArray(); var used := PackedByteArray(); var stretch := false
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func put(m: PackedByteArray, u: PackedByteArray) -> void: if m != made or u != used: made = m; used = u; queue_redraw()
	func points(v: PackedByteArray) -> PackedVector2Array:
		var out := PackedVector2Array(); var n := v.size(); var step := size.x / ((maxi(n, 2) if stretch else POINTS) - 1)
		for i in n: out.append(Vector2(size.x - (n - 1 - i) * step, size.y - 2.0 - v[i] / 255.0 * (size.y - 4.0)))
		if n == 1: out.insert(0, out[0] - Vector2(step, 0))
		return out
	func _draw() -> void:
		draw_line(Vector2(0, size.y - 1.0), Vector2(size.x, size.y - 1.0), UI.FAINT, 1.0)
		if made.is_empty(): return
		draw_polyline(points(made), UI.GOOD, 2.0, true); var d := dashes(points(used)); if d: draw_multiline(d, UI.AMBER, 2.0)
	static func dashes(p: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array(); var gone := 0.0
		for i in p.size() - 1:
			var a := p[i]; var b := p[i + 1]; var long := a.distance_to(b); var at := 0.0
			while at < long:
				var in_ := fmod(gone + at, 8.0); var to := minf(long, at + (5.0 if in_ < 5.0 else 8.0) - in_ + 0.001)
				if in_ < 5.0: out.append(a.lerp(b, at / long)); out.append(a.lerp(b, to / long))
				at = to
			gone += long
		return out
