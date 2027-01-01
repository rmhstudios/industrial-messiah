class_name Favourites extends HBoxContainer
## The row under the title of the build menu: a field to search all buildings, and nine of them to keep on the keys 1 to 9.
## What is kept belongs to the player and not to a world, see `Settings.profile`. While something is being placed the same keys take it, see
## `Player._unhandled_input`.

const SLOTS := 9
const GIVES := {miner = ["ore_fe", "ore_cu"], sandpump = ["sand"], windtrap = ["water"], derrick = ["raw_spice"]}   ## what comes out of machines that have no recipe

# ---------------------------------------------------------------- what is kept
static func known(k: Variant) -> bool: return (k is String or k is StringName) and Data.BUILDINGS.has(k) and Data.BUILDINGS[k].cat in Data.CATS
## Always nine, "" where nothing is kept, whatever the file says.
static func all() -> Array:
	var l: Variant = Settings.profile.get("favourites"); var r := []
	for i in SLOTS: var k: Variant = l[i] if l is Array and i < l.size() else ""; r.append(String(k) if known(k) and not String(k) in r else "")
	return r
static func at(i: int) -> String: return all()[i] if i >= 0 and i < SLOTS else ""
static func of(type: String) -> int: return all().find(type) if type != "" else -1
static func some() -> bool: return all().any(func(k): return k != "")
## On this key from now on, and on no other. Said again it is taken out.
static func put(i: int, type: String) -> void:
	if i < 0 or i >= SLOTS or not known(type): return
	var l := all(); var was := l.find(type); if was >= 0: l[was] = ""
	if was != i: l[i] = type
	_keep(l)
## Out, or onto the first key that is free. False: there is none.
static func flip(type: String) -> bool:
	var l := all(); var i := l.find(type) if type != "" else -1; if i < 0: i = l.find("")
	if i >= 0: put(i, type)
	return i >= 0
static func _keep(l: Array) -> void: Settings.profile.favourites = l; Settings.save()
## Which of the nine a key means, -1 for any other key.
static func digit(e: InputEvent) -> int:
	if not (e is InputEventKey and e.pressed and not e.echo) or e.ctrl_pressed or e.alt_pressed or e.meta_pressed: return -1
	var i: int = e.physical_keycode - KEY_1; return i if i >= 0 and i < SLOTS else -1

## How well a building fits what was typed, 0 best, -1 not at all.
static func matches(type: String, text: String) -> int:
	var t := text.strip_edges().to_lower(); var n: String = String(Data.BUILDINGS[type].name).to_lower(); if t == "": return -1
	if n.begins_with(t): return 0
	if n.contains(" " + t): return 1
	if n.contains(t): return 2
	var makes: Array = GIVES.get(type, []).duplicate(); for k in Data.recipes_for(type): if not Data.RECIPES[k].has("lost"): makes.append_array(Data.RECIPES[k].output.keys())
	return 3 if makes.any(func(i): return String(Data.ITEMS[i].name).to_lower().contains(t)) else -1
## All that fit among these, the best first, and what cannot be built yet after its equals.
static func search(among: Array, text: String, may: Callable) -> Array:
	var l := []; for i in among.size(): var m := matches(among[i], text); if m >= 0: l.append([m, 0 if may.call(among[i]) else 1, i])
	l.sort(); return l.map(func(q): return String(among[q[2]]))

# ---------------------------------------------------------------- the row
var h; var edit: LineEdit; var found := UI.h(8); var list := []                ## h: the HUD. list: what fits now, `found`: their cards
var _tab: Control; var _among := []; var _make: Callable; var _entry: Dictionary; var _asked := {}; var _cards := {}   ## _entry: the window as the HUD keeps it. _asked: cards that are made or will be
var _slots := []; var _nums := []; var _say := UI.label("", 14, UI.DIM); var _none := UI.label("Nothing is called that", 15, UI.DIM); var _had := 0

## tab: the cards of the chosen kind, which make way. make: puts one card into a box and returns it.
func _init(hud, tab: Control, among: Array, make: Callable) -> void:
	h = hud; _tab = tab; _among = among; _make = make; _entry = hud._making; add_theme_constant_override("separation", 6); edit = UI.edit("", "Search", look, 236); add_child(edit); add_child(UI.gap()); _say.size_flags_vertical = Control.SIZE_SHRINK_CENTER; add_child(_say); add_child(UI.gap())
	edit.gui_input.connect(_typed); edit.text_submitted.connect(func(_t): _enter()); _none.custom_minimum_size = Vector2(300, 176); _none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; found.visible = false; _none.visible = false
	for i in SLOTS:
		var b := UI.button("", func(): h.take(at(i))); b.custom_minimum_size = Vector2(44, 44); var p := UI.icon("", 34); p.position = Vector2(7, 7); p.size = Vector2(34, 34); b.add_child(p); add_child(b); _slots.append(b); _marks(b, func(): return at(i)); _number(b).text = str(i + 1)
	Pad.changed.connect(refresh); refresh()
func holder() -> Control:
	var r := UI.h(0); for c: Control in [_tab, found, _none]: r.add_child(c)
	return r
func _number(b: Control) -> Label:
	var l := UI.label("", 11, UI.STAMP, "body", 700); l.add_theme_stylebox_override("normal", UI.box(UI.STONE, 3, Vector2(4, 0))); l.position = Vector2(3, 3); b.add_child(l); return l
## Right click, or Y on a controller: keep it or let it go.
func _marks(b: Control, type: Callable) -> void:
	var f := _flip_it.bind(type)
	b.set_meta("mark", f); b.gui_input.connect(func(e: InputEvent): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: b.accept_event(); f.call())
func _flip_it(type: Callable) -> void: var k: String = type.call(); if k != "": _swap(k)
func _swap(k: String) -> void:
	if flip(k): Sfx.play("click"); refresh()
	else: h.toast("All nine are taken", "bad")
## Makes a card one that can be kept, with the number it is kept under.
func dress(b: Control, k: String) -> void: b.set_meta("building", k); _marks(b, func(): return k); var l := _number(b); _nums.append([k, l]); _tell(k, l)
func _tell(k: String, l: Label) -> void: var i := of(k); l.visible = i >= 0; l.text = str(i + 1)
## Also asked twice a second, so it does nothing until something has changed.
func refresh() -> void:
	var l := all(); var may := l.map(func(k): return k != "" and h.may_here(k)); var now := hash([l, may, Pad.on]); if now == _had: return
	_had = now; _say.text = "" if some() else (Pad.say("{y} on a building keeps it here") if Pad.on else "Point at a building and press 1 to 9 to keep it")
	for i in SLOTS: var b: Button = _slots[i]; var k: String = l[i]; var p: TextureRect = b.get_child(0); p.texture = load("res://assets/icons/%s.png" % k) if k != "" else null; p.modulate.a = 1.0 if may[i] else 0.35; b.disabled = k == ""; b.tooltip_text = Data.BUILDINGS[k].name if k != "" else ""
	for q in _nums: _tell(q[0], q[1])
## The building under the mouse pointer, or "".
func pointed() -> String:
	var c: Node = get_viewport().gui_get_hovered_control() if not Pad.on else null
	while c is Control:
		if c.has_meta("building"): return c.get_meta("building")
		c = c.get_parent()
	return ""
## A key from 1 to 9: keeps what the mouse points at, else builds what is kept there.
func press(i: int) -> void:
	var k := pointed(); if k != "": put(i, k); Sfx.play("click"); refresh()
	elif at(i) != "": h.take(at(i))

# ---------------------------------------------------------------- searching
func type() -> void: edit.grab_focus(); edit.edit()
## The window was made anew under your hands: what you typed stays, and you go on typing.
func said() -> Array: return [edit.text, edit.is_editing(), edit.caret_column]
func go_on(q: Array) -> void:
	if q[0] != "": edit.text = q[0]; look(q[0])
	if q[1]: type(); edit.caret_column = q[2]
func clear() -> void: edit.text = ""; look("")
func look(text: String) -> void:
	var on := text.strip_edges() != ""; list = search(_among, text, h.may_here) if on else []; _tab.visible = not on; found.visible = on; _none.visible = on and list.is_empty()
	var fresh := list.filter(func(k): return not _asked.has(k)); for k in fresh: _asked[k] = true
	if fresh: _entry.jobs.append([fresh, _card, 0])
	_order(); var sc := Pad._box(found); if sc: sc.scroll_horizontal = 0
func _card(k: String) -> void: _cards[k] = _make.call(found, k, self); _order()
func _order() -> void:
	for k in _cards: _cards[k].visible = k in list
	var n := 0; for k in list: if _cards.has(k): found.move_child(_cards[k], n); n += 1
## No name has a digit in it, so in the field they mean the same as outside.
func _typed(e: InputEvent) -> void:
	var i := digit(e); if i >= 0: edit.accept_event(); press(i)
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		edit.accept_event(); if edit.text != "": clear()
		else: h.close()
func _enter() -> void:
	for k in list: if h.may_here(k): h.take(k); return
	Sfx.play("bad", null, 0.5)
