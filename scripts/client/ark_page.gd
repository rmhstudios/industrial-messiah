class_name ArkPage
extends RefCounted
## The window of the ark: what its three storeys still want, who has which place, and what could still come along.

const SIZE := Vector2(1104, 640); const NTH := ["first", "second", "third"]
const GROUPS := [["beast", "Beasts"], ["gift", "Gifts"], ["tablet", "Tablets"], ["pilgrim", "Pilgrims"], ["building", "Buildings"], ["psalm", "Psalms"], ["item", "Goods"], ["gear", "Gear"]]
var f: Feature                     ## the flood
var group := ""; var _narrow := false; var _key := 0; var _asked := -1e9; var _knew := -1

func _open() -> bool: return f.w.hud.win != null and f.w.hud.tab == f.id
func _ask() -> void: _asked = f.clock; Net.send("ark_list")
## Something may be different. Rows are made anew only if there are others, numbers are only written.
func fresh() -> void:
	if not _open() or f.w.hud.cur.is_empty(): return
	if f.rows.size() != _knew or f.clock - _asked > 4.0: _knew = f.rows.size(); _ask.call_deferred()
	if _now() != _key: f.w.hud.renew()
	for l: Callable in f.w.hud.cur.live: l.call()
func _now() -> int: return hash([f.storeys(), f.rows, f.room(), f.offer, f.sits(), f.w.my_id in f.willing])

func draw(c: Control) -> void:
	_key = _now(); if f.clock - _asked > 1.0: _ask.call_deferred()
	f.w.hud.header(c, "Gopher ark"); c.add_child(UI.label("What is not aboard stays under the water.", UI.NOTE, UI.DIM)); _narrow = f.w.hud.root.size.x < 1120.0; var h := UI.h(16); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(h); var l := UI.v(8); var r := UI.v(10); r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(UI.yielding(l)); h.add_child(r)
	for i in 3: l.add_child(_storey(i))
	l.add_child(UI.gap()); l.add_child(_door()); var g := UI.grid(4, 8); r.add_child(g); for i in int(Data.ARK.most): g.add_child(_place(i))
	_cargo(r)
func _storey(i: int) -> Control:
	var done: bool = f.storeys()[i]; var p := UI.card(9, done); p.custom_minimum_size.x = 270 if _narrow else 326; var v := UI.v(4); p.add_child(v); v.add_child(UI.label("%s storey" % NTH[i].capitalize(), UI.TEXT, UI.BONE, "body", 700))
	for k: String in Data.ARK.storeys[i]:
		var q := UI.h(9); v.add_child(q); var most: int = Data.ARK.storeys[i][k]; q.add_child(UI.Chip.make(k, 24)); q.tooltip_text = Data.ITEMS[k].name; q.mouse_filter = Control.MOUSE_FILTER_PASS
		var n := UI.label("", UI.NOTE); q.add_child(n); q.add_child(UI.gap()); var b := UI.button("Hand over", f.give.bind(k), false, UI.NOTE); q.add_child(b)
		var up := func() -> void: var have := int(f.have.get(k, 0)); n.text = "%d of %d" % [mini(have, most), most]; n.add_theme_color_override("font_color", UI.GOOD if have >= most else UI.BONE); b.visible = have < most; b.disabled = int(f.w.st.storage.get(k, 0)) <= 0
		q.custom_minimum_size.y = 31; f.w.hud.live.append(up); up.call()
	return p
## A switch for whoever sits aboard. The others see how many wait for them.
func _door() -> Control:
	var q := UI.h(12); if f.sits(): q.add_child(UI.label("Shut the door", UI.TEXT, UI.BONE, "body", 600)); q.add_child(UI.toggle(f.w.my_id in f.willing, f.shut))
	q.add_child(UI.gap()); var n := UI.label("", UI.NOTE, UI.DIM); q.add_child(n); var up := func() -> void: n.text = "%d of %d are ready" % [f.willing.size(), f.w.st.players.size()]
	q.custom_minimum_size.y = 32; f.w.hud.live.append(up); up.call(); return q
## The storey without which that place is not there. Six stand on the first, each of the others adds one.
func _needs(i: int) -> int:
	var up: Array = f.storeys(); if i < Data.ARK.most - 2: return 0
	var without := [1, 2].filter(func(slot): return not up[slot]); var k := i - (Data.ARK.most - without.size()); return without[k] if k >= 0 else 0
func _place(i: int) -> Control:
	var size := Vector2(148 if _narrow else 168, 92)
	if i < f.rows.size():
		var r: Array = f.rows[i]; var p := UI.card(5); p.custom_minimum_size = size; var h := UI.h(6); p.add_child(h); h.add_child(_icon(r[0], r[2], r[5], 42.0)); var v := UI.v(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v)
		var n := UI.wrap(UI.label(r[1], UI.NOTE, UI.BONE, "body", 600), 58); n.max_lines_visible = 2; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(n); var by := UI.label(r[3], UI.NOTE, UI.DIM); by.clip_text = true; by.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(by)
		var x := UI.button("✕", f.take_out.bind(r), false, UI.NOTE); x.set_meta("what", "x" + r[4] + r[5]); x.custom_minimum_size = Vector2(28, 28); x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; h.add_child(x); return p
	var e := UI.lit(Vector2(10, 6)); e.custom_minimum_size = size
	if i >= f.room(): var n := UI.wrap(UI.label("Needs the %s storey" % NTH[_needs(i)], UI.NOTE, UI.DIM), 140); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; e.add_child(n)
	return e
static func _icon(kind: String, icon: String, what: String, s: float) -> Control:
	if kind == "item": var c := UI.Chip.make(what, s * 0.8); return c
	return UI.icon(icon, s)
func _cargo(r: Control) -> void:
	var here: Array = GROUPS.filter(func(entry): return f.offer.any(func(q): return q[1] == entry[0])); if here.is_empty(): return
	var i := maxi(0, here.find_custom(func(entry): return entry[0] == group)); group = here[i][0]; var all: Array = f.offer.filter(func(q): return q[1] == group and f.row_of(q[0], q[2]) < 0); var full: bool = f.rows.size() >= f.room()
	var tabs := UI.tabs(here.map(func(entry): return entry[1]), i, func(k): group = here[k][0]; f.w.hud.rebuild()); tabs.set_meta("main", true); r.add_child(tabs)
	var g := UI.grid(3, 8); f.w.hud.add_scroll(r, g, Vector2(692, 250)); f.w.hud.fill_rows(all, func(q): g.add_child(_offered(q, full)))
func _offered(q: Array, full: bool) -> Control:
	var b := UI.button("", f.stow.bind(q)); b.set_meta("what", q[0] + q[2]); b.custom_minimum_size = Vector2(190 if _narrow else 222, 56); b.disabled = full; var h := UI.h(10); h.set_anchors_preset(Control.PRESET_FULL_RECT); h.offset_left = 10; h.offset_right = -8; h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h); h.add_child(_icon(q[1], q[4], q[2], 42.0))
	var l := UI.label(q[3] if q[1] != "item" else "%d %s" % [2 * int(Data.ITEMS[q[2]].stack), q[3]], UI.NOTE, UI.DIM if full else UI.BONE, "body", 500); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.max_lines_visible = 2; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.size_flags_vertical = Control.SIZE_EXPAND_FILL; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; h.add_child(l); return b

## Behind the loading cover: all eight places taken, and something of every group.
var _was := []
func rehearse(yes: bool) -> void:
	if not yes: f.rows = _was[0]; f.offer = _was[1]; f.have = _was[2]; return
	_was = [f.rows, f.offer, f.have]; f.have = {plate = 2000, frame = 400}; f.rows = range(7).map(func(i): return ["building", "Granary", "silo", "Abel", "flood", str(i)])
	f.offer = GROUPS.map(func(g): return ["flood", g[0], "plate" if g[0] == "item" else "silo", "Granary", "silo"]); group = ""
