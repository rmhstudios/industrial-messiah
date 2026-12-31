class_name KeysPage extends VBoxContainer
## The page of keys in the settings: every action of `Binds` with its two keys. Press one, then the key it shall be. It comes to stand
## in the settings of the menu and of a world alike, and builds itself from the table.

const CAP := Vector2(112, 34)
var said := UI.label("", 14, UI.DIM)   ## stands above the list, see `HUD.settings_page`
var asks := []                          ## [action, which of the two] while it waits for a key
var _caps := {}                         ## [action, i] -> button

func _init() -> void:
	add_theme_constant_override("separation", 6)
	for i in Binds.PARTS.size():
		var l := Binds.all().filter(func(a): return Binds.part(a) == i); if l.is_empty(): continue
		var t := UI.label(Binds.PARTS[i], 17, UI.AMBER, "body", 600); t.custom_minimum_size.y = 36; t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; add_child(t)
		var g := UI.grid(2, 6); g.add_theme_constant_override("h_separation", 28); add_child(g); for a in l: g.add_child(_row(a))
	Pad.changed.connect(show_all); show_all()
func _row(a: String) -> Control:
	var r := UI.h(6); r.custom_minimum_size.y = 38; r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(UI.label(Binds.label(a), 15)); r.add_child(UI.gap())
	for i in 2: var b := UI.button("", ask.bind(a, i), false, 13); b.custom_minimum_size = CAP; b.clip_text = true; r.add_child(b); _caps[[a, i]] = b
	return r
func show_all() -> void:
	for k in _caps: var c: int = Binds.codes(k[0])[k[1]]; _caps[k].text = "Press a key" if asks == k else Binds.cap(c) if c or k[1] == 0 else ""

func ask(a: String, i: int) -> void: asks = [a, i]; said.text = "Esc cancels, Backspace leaves it empty"; show_all()
func stop(t := "") -> void: asks = []; said.text = t; show_all()
func reset() -> void: Settings.bind(""); stop()
## Before anybody else: the key that is chosen does nothing now, not even Escape or the one of the console.
func _input(e: InputEvent) -> void:
	if asks.is_empty() or not is_visible_in_tree() or not (e is InputEventKey or e is InputEventMouseButton): return
	var c := Binds.code(e); if c == MOUSE_BUTTON_LEFT and not _caps[asks].get_global_rect().has_point(e.position):   # a click anywhere else means that, and nothing is chosen
		if e.pressed: stop()
		return
	get_viewport().set_input_as_handled(); if not e.pressed or e.is_echo(): return
	if c == KEY_ESCAPE: stop(); return
	if c == KEY_BACKSPACE: c = 0
	if not Binds.may(asks[0], c): said.text = "%s cannot do that" % Binds.cap(c); return
	var a: String = asks[0]; var had := Settings.bind(a, asks[1], c); if had == "": stop(); return
	var now: String = Binds.name_of(had); stop("%s had that key and is now on %s" % [Binds.label(had), now] if Binds.codes(had) != [0, 0] else "%s had that key and has none now" % Binds.label(had))
