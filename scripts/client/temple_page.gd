class_name TemplePage
extends RefCounted
## The plans of the temple: its seven stages and what those that stand gave, what the one at work still wants, and the gift it shall give.

const T := Data.TEMPLE
var f: Feature                     ## the temple
var _key := 0
var _narrow := false               ## less room than it wishes for: its three columns stand closer

func size() -> Vector2: return Vector2(1120, 640) if not f.done() else Vector2(760, 640)
func _open() -> bool: return f.w.hud.win != null and f.w.hud.tab == f.id
## Something may be different. It is made anew only for another stage or gift, numbers are only written.
func fresh() -> void:
	if not _open() or f.w.hud.cur.is_empty(): return
	if _now() != _key: f.w.hud.renew()
	for l: Callable in f.w.hud.cur.live: l.call()
func _now() -> int: return hash([f.stage, f.given, f.next, f.cost()])

func draw(c: Control) -> void:
	_key = _now(); f.w.hud._head(c, "Temple of Solomon"); _narrow = f.w.hud.root.size.x < 1136.0; var h := UI.h(16); c.add_child(UI.yielding(h)); var l := UI.v(7); h.add_child(l); for i in T.stages.size(): l.add_child(_stage(i))
	if f.done(): return
	h.add_child(_goods()); var g := UI.grid(2, 8); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(g); for k: String in T.gifts: g.add_child(_gift(k))
## Once all stand there is room for what each gift does.
func _stage(i: int) -> Control:
	var stands: bool = i < f.stage; var all: bool = f.done(); var p := UI.card(8, i == f.stage); p.custom_minimum_size = Vector2(680 if all else 230 if _narrow else 268, 66); var h := UI.h(10); p.add_child(h); var v := UI.v(0); v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v)
	v.add_child(UI.label(T.stages[i].name, UI.TEXT, UI.BONE if i <= f.stage else UI.DIM, "body", 700 if i <= f.stage else 500)); if not stands or i >= f.given.size(): return p
	var gift: Dictionary = T.gifts[f.given[i]]; v.add_child(UI.label(gift.name, UI.NOTE, UI.GOOD, "body", 600)); h.add_child(UI.gap()); if all: h.add_child(UI.label(Data.temple_says(f.given[i]), UI.NOTE))
	h.add_child(UI.mark("check", 20.0, UI.GOOD)); return p
func _goods() -> Control:
	var v := UI.v(10); v.custom_minimum_size.x = 250 if _narrow else 292; var most: Dictionary = f.cost()
	for k: String in most:
		var q := UI.h(12); q.custom_minimum_size.y = 44; q.tooltip_text = Data.ITEMS[k].name; q.mouse_filter = Control.MOUSE_FILTER_PASS; v.add_child(q); q.add_child(UI.Chip.make(k, 32)); var r := UI.v(5); r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.alignment = BoxContainer.ALIGNMENT_CENTER; q.add_child(r)
		var n := UI.label("", UI.NOTE); r.add_child(n); var bar := Bar.new(); r.add_child(bar)
		_live(func() -> void: var has := mini(int(f.have.get(k, 0)), most[k]); n.text = "%s of %s" % [Data.fmt(has), Data.fmt(most[k])]; n.add_theme_color_override("font_color", UI.GOOD if has >= most[k] else UI.BONE); bar.to(float(has) / most[k]))
	var b := UI.button("Hand over your pack", f.give, true); b.set_meta("main", true); v.add_child(b); _live(func() -> void: b.disabled = f.wanted().is_empty(); b.visible = not _full())
	var no := UI.wrap(UI.label("Everything is there. Choose the gift, and it stands", UI.NOTE, UI.AMBER, "body", 600), v.custom_minimum_size.x); v.add_child(no); _live(func() -> void: no.visible = _full() and f.next == "")
	v.add_child(UI.gap()); var h := UI.h(12); v.add_child(h); h.add_child(UI.label("Pilgrims carry", UI.TEXT, UI.BONE, "body", 600)); h.add_child(UI.gap()); var t: UI.Switch = UI.toggle(f.haul, f.carry); h.add_child(t); _live(func() -> void: if t.on != f.haul: t.on = f.haul; t.k = float(t.on); t.queue_redraw())
	var say := UI.wrap(UI.label("", UI.NOTE, UI.DIM), v.custom_minimum_size.x); v.add_child(say); _live(func() -> void: say.text = "Out of the stores, but never the last %d of anything. You have %s" % [T.keep, _folk(f.w.feature("multitude")._count)]); return v
static func _folk(n: int) -> String: return "no pilgrims" if n == 0 else "1 pilgrim" if n == 1 else "%d pilgrims" % n
func _full() -> bool: var c: Dictionary = f.cost(); return c.keys().all(func(k): return int(f.have.get(k, 0)) >= c[k])
func _live(l: Callable) -> void: f.w.hud.live.append(l); l.call()
func _gift(k: String) -> Control:
	var had: bool = k in f.given; var b := UI.button("", f.choose.bind(k)); UI.faces(b, k == f.next); b.set_meta("what", k); b.custom_minimum_size = Vector2(184 if _narrow else 216, 122); b.disabled = had; var v := UI.v(3); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 18; v.offset_top = 10; v.offset_right = -12; v.offset_bottom = -8; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v)
	var h := UI.h(6); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h); var n := UI.wrap(UI.label(T.gifts[k].name, UI.TEXT, UI.DIM if had else UI.BONE, "body", 700), 120 if _narrow else 150); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(n); if had: h.add_child(UI.mark("check", 18.0, UI.GOOD))
	v.add_child(UI.wrap(UI.label(Data.temple_says(k).replace(" %", "\u00a0%"), UI.NOTE, UI.DIM if had else UI.BONE), 150 if _narrow else 180)); return b

## How much of it is there.
class Bar extends Control:
	var k := 0.0
	func _init() -> void: custom_minimum_size = Vector2(80, 10); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func to(x: float) -> void: if x != k: k = x; queue_redraw()
	func _draw() -> void: draw_style_box(UI.box(UI.SUNK, 3, Vector2.ZERO, "down"), Rect2(Vector2.ZERO, size)); if k > 0.0: draw_style_box(UI.box(UI.GOOD if k >= 1.0 else UI.SPICE, 3, Vector2.ZERO, "flat"), Rect2(1, 1, maxf(8.0, (size.x - 2.0) * k), size.y - 2.0))

## Behind the loading cover: two stages stand, the third has all of one of its goods.
var _was := []
func rehearse(yes: bool) -> void:
	if not yes: f.stage = _was[0]; f.have = _was[1]; f.given = _was[2]; f.next = _was[3]; return
	_was = [f.stage, f.have, f.given, f.next]; f.stage = 2; f.have = {wire = 1e6}; f.given = ["quiet", "storehouse"]; f.next = "lamps"
