extends Feature
## The book of recipes: how a good is made, what it goes into, and what so many of it a minute take. It is only a window: no Part. The sums are in Reckon.
## Another good fills the right half anew and leaves the window as it is, so the list stays where it was scrolled to.

const TALL := 532.0; const WIDE := 690.0
const LEFT_BY := ["bile", "tooth"]   ## felled serpents leave these, see Sim
var item := "plate"; var amount := ""   ## the good that is open, and what stands in the field
var _rows := {}; var _list: ScrollContainer; var _side: ScrollContainer; var _page: VBoxContainer; var _sums: VBoxContainer; var _was := []

func page() -> Array: return ["recipes", "Recipes"]
func page_size() -> Vector2: return Vector2(1040, 652)
func command(a: String) -> bool:
	if a != "recipes": return false
	ask(); return true
## Opens the book, on this good if one is named, and closes it if it is open and none is.
func ask(k := "") -> void:
	if k == "": w.hud.toggle("recipes"); return
	if w.hud.win and w.hud.tab == "recipes" and is_instance_valid(_page): choose(k); return
	item = k; amount = ""; w.hud.open("recipes")

func draw_page(c: Control) -> void:
	w.hud.header(c, "Recipes"); var h := UI.h(18); c.add_child(h); var l := UI.v(0); _rows.clear()
	for k: String in Data.ITEMS:
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(212, 32); b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; b.set_meta("what", k); UI.row(b, k == item); b.pressed.connect(choose.bind(k))
		var r := UI.h(9); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = 14; r.offset_right = -6; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(r); r.add_child(UI.Chip.make(k, 22)); var n := UI.label(Data.ITEMS[k].name, UI.NOTE); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(n); l.add_child(b); _rows[k] = b
	_list = UI.scroll(l, Vector2(236, TALL)); h.add_child(_list); _page = UI.v(10); _side = UI.scroll(_page, Vector2(WIDE, TALL)); h.add_child(_side)
	w.hud.making.win.set_meta("first", _rows[item]); _was = _now(); _fill(); _reach()
	w.hud.live.append(func(): var x := _now(); if x != _was: var learnt: bool = x[2] != _was[2]; _was = x; if learnt: _fill() else: _reckon())
func choose(k: String) -> void:
	if not Data.ITEMS.has(k): return
	Sfx.play("click"); UI.row(_rows[item]); item = k; amount = ""; UI.row(_rows[k], true); _reach(); _fill(); _side.scroll_vertical = 0
## Scrolls the list to the chosen good, once the window has been laid out: before that nothing has a size.
func _reach() -> void:
	var l := _list; for i in 2: await get_tree().process_frame
	if is_instance_valid(l) and l == _list and l.is_visible_in_tree(): l.ensure_control_visible(_rows[item])
## What the sums hang on: the speed of machines, their hunger for power, and what is known.
func _now() -> Array: return [snappedf(w.mod("machines") * Data.psalm(w.st.get("psalms", {}), "labour"), 0.001), snappedf(w.mod("draw"), 0.001), w.st.techs.size()]

# ---------------------------------------------------------------- the right half
static func _clear(c: Control) -> void: for q in c.get_children(): q.visible = false; q.queue_free()   # hidden first: the button that was pressed may be among them
func _fill() -> void:
	_clear(_page); var t := UI.h(12); t.add_child(UI.Chip.make(item, 34)); t.add_child(UI.title(Data.ITEMS[item].name, UI.TITLE)); _page.add_child(t)
	for k in Reckon.makes(item): if not Data.RECIPES[k].has("lost") or w.can_make(k): _page.add_child(_recipe(k))
	if Reckon.DIGS.has(item): _page.add_child(_dug(Reckon.DIGS[item]))
	elif item == "raw_spice": _page.add_child(UI.wrap(UI.label("Lies in the fields. Take it by hand, with a harvester or with a %s." % Data.BUILDINGS.derrick.name.to_lower(), UI.NOTE), WIDE - 30.0))
	elif item == "fish": _page.add_child(UI.wrap(UI.label("Swims in rivers and lakes. Take it by hand, with a net or a line.", UI.NOTE), WIDE - 30.0))
	if item in LEFT_BY: _page.add_child(UI.label("Defeated serpents leave it, too.", UI.NOTE, UI.DIM))
	if item in Data.SPOILS:   # no machine makes them or takes them
		_page.add_child(UI.label("Every grown serpent you drive away leaves one." if item == "fang" else "A fallen %s leaves it." % Data.ENEMIES[Data.HELD.leaves.find_key(item)].name.to_lower(), UI.NOTE)); _part("Goes into"); _page.add_child(UI.label("Weapons, at the %s" % Data.BUILDINGS.workshop.name.to_lower(), UI.NOTE)); return
	_part("Reckoner"); var r := UI.h(10)
	if amount == "": amount = num(Reckon.each(item))
	var e := UI.edit(amount, "", func(x): amount = x; _reckon(), 96); e.max_length = 7; e.alignment = HORIZONTAL_ALIGNMENT_RIGHT; r.add_child(e); r.add_child(UI.label("a minute take", UI.NOTE)); _page.add_child(r)
	_sums = UI.v(4); _page.add_child(_sums); _reckon(); _uses()   # what one types comes before what one only looks up
func _part(t: String) -> void: var l := UI.label(t, UI.LEAD, UI.AMBER, "body", 600); l.custom_minimum_size.y = 32; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; _page.add_child(l)
## A good that leads to its own page: its picture, and words before or behind it.
func _good(k: String, before := "", behind := "") -> Button:
	var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; b.tooltip_text = Data.ITEMS[k].name; UI.row(b); b.pressed.connect(choose.bind(k)); var r := UI.h(6); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(r)
	if before: r.add_child(UI.label(before, UI.NOTE))
	r.add_child(UI.Chip.make(k, 24)); if behind: r.add_child(UI.label(behind, UI.NOTE))
	r.position = Vector2(8, 4); b.custom_minimum_size = r.get_combined_minimum_size() + Vector2(16, 8); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return b
## The picture of a building. It leads nowhere, but a controller can rest on it and read the note.
static func _house(k: String, s: float, note := "") -> Button:
	var b := Button.new(); b.disabled = true; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(s, s); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.tooltip_text = Data.BUILDINGS[k].name + note; for q in ["normal", "disabled"]: b.add_theme_stylebox_override(q, UI.clear_box(Vector2.ZERO))
	var i := UI.icon(k, s); i.set_anchors_preset(Control.PRESET_FULL_RECT); b.add_child(i); return b
func _lacks(d: Dictionary, known: bool) -> Label: return UI.label("" if known else "Needs the writing: " + d.name if d.has("writ") else "" if not d.has("tech") else "Needs research: " + Data.TECHS[d.tech].name, UI.NOTE, UI.BAD)
func _recipe(k: String) -> Control:
	var d: Dictionary = Data.RECIPES[k]; var p := UI.card(8); var v := UI.v(0); p.add_child(v); var r := UI.h(4); v.add_child(r)
	for i in d.input: r.add_child(_good(i, str(d.input[i])))
	r.add_child(UI.label("→", UI.LEAD, UI.DIM)); for i in d.output: r.add_child(_good(i, str(d.output[i])))
	r.add_child(UI.gap()); r.add_child(UI.label("%s / min" % num(60.0 / d.time * d.output[item]), UI.NOTE, UI.DIM)); r.add_child(_house(d.machine, 48)); var l := _lacks(d, w.can_make(k)); if l.text: v.add_child(l)
	else: l.free()
	return p
func _dug(k: String) -> Control:
	var d: Dictionary = Data.BUILDINGS[k]; var p := UI.card(8); var v := UI.v(0); p.add_child(v); var r := UI.h(10); v.add_child(r); r.add_child(_house(k, 48)); r.add_child(UI.label(d.name, UI.NOTE)); r.add_child(UI.gap()); r.add_child(UI.label("%s / min" % num(d.rate * Reckon.hard(item)), UI.NOTE, UI.DIM)); var l := _lacks(d, w.may_build(k)); if l.text: v.add_child(l)
	else: l.free()
	return p
func _uses() -> void:
	var u := Reckon.uses(item); if u.values().all(func(l): return l.is_empty()): return
	_part("Goes into"); var goods := []; var seen := []; for k in u.recipes: var o: String = Data.RECIPES[k].output.keys()[0]; if not o in seen: seen.append(o); goods.append(_good(o, "", Data.ITEMS[o].name))   # a writing makes what another recipe makes, too
	_flow(goods + u.burns.map(func(k): return _house(k, 44, ", %s a minute" % num(Data.BUILDINGS[k].burn_rate * w.feature("seasons").thirst(k))))); _flow(u.builds.map(func(k): return _house(k, 40, ", %d" % Data.BUILDINGS[k].cost[item])))
	if u.raises: _part("Raises"); _flow(u.raises.map(func(k): return _house(k, 40)))
func _flow(l: Array) -> void:
	if l.is_empty(): return
	var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 6); f.add_theme_constant_override("v_separation", 4); _page.add_child(f)
	for q in l: f.add_child(q)

# ---------------------------------------------------------------- the sums
static func num(x: float) -> String: return Data.fmt(x) if x >= 100.0 else String.num(snappedf(x, 0.1), 1).trim_suffix(".0")
static func read(t: String) -> float: var x := t.replace(",", ".").strip_edges(); return clampf(x.to_float(), 0.0, 1e6) if x.is_valid_float() else 0.0
func _reckon() -> void:
	if item in Data.SPOILS: return
	_clear(_sums); var p := Reckon.plan(item, read(amount), _was[0]); if p.made.is_empty() and p.ores.is_empty(): return
	for q in p.made: var o: String = item if Data.RECIPES[q[0]].output.has(item) else Data.RECIPES[q[0]].output.keys()[0]; _sum(q[1], q[2], o, q[3] * Data.RECIPES[q[0]].output[o])
	for i in p.ores:
		if p.pits.has(i): _sum(Reckon.DIGS[i], p.pits[i], i, p.ores[i])
		else: var n := Reckon.whole(p.ores[i] / Data.BUILDINGS.derrick.rate / _was[0]); _line(_house("derrick", 36), "Harvesters, or %d %s" % [n, Data.BUILDINGS.derrick.name.to_lower()], "", i, p.ores[i])
	for i in p.over: _line(null, "Left over. It has to go somewhere, or the machine stops", "", i, p.over[i])
	if p.power <= 0.0: return
	var r := UI.h(8); r.custom_minimum_size.y = 34; r.add_child(UI.label("Power", UI.NOTE, UI.BONE, "body", 600)); r.add_child(UI.gap()); r.add_child(UI.label("%s kW" % num(p.power * _was[1]), UI.NOTE, UI.BONE, "body", 600)); r.add_child(_air(8)); _sums.add_child(r)
	_sums.add_child(UI.label("Raised machines do more. Pilgrims and the land can lower the numbers.", UI.NOTE, UI.DIM))
static func _air(x: float) -> Control: var c := Control.new(); c.custom_minimum_size.x = x; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
func _sum(house: String, n: float, k: String, per: float) -> void: var all := Reckon.whole(n); _line(_house(house, 36), "%s %s" % [Data.fmt(all), Data.BUILDINGS[house].name], "" if all - n < 0.05 else num(n), k, per)
func _line(pic: Control, t: String, exact: String, k: String, per: float) -> void:
	var r := UI.h(10); r.add_child(pic if pic else _air(36)); r.add_child(UI.label(t, UI.NOTE)); if exact: r.add_child(UI.label(exact, UI.NOTE, UI.DIM))
	r.add_child(UI.gap()); r.add_child(_good(k, "%s / min" % num(per))); _sums.add_child(r)
