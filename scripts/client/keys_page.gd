class_name KeysPage
extends VBoxContainer
## The page "Keys" of the settings, in the game and in the menu: every action with its key, or with a controller in use every
## button's deed with its button. Press one, then the new key. See `Binds`.

const PAD_GROUPS := {foot = ["foot", "place", "plan", "trowel", "hang", "remove"], seat = Binds.SEATS}
## What buttons do that is no action of `Binds`.
const DEEDS := {hit = "Strike or place", guard = "Guard", done = "Done building", closer = "Camera closer", farther = "Camera farther", copy = "Copy", dig = "Dig", beat = "Beat the wings", stoop = "Stoop", pause = "Menu", mirror = "Mirror a tablet"}
var pad := false      ## built for the controller
var waiting := ""     ## who waits for a key: an action, or "group/button"
var ask: Array = []   ## [action, code] that is another one's already
var rows := {}        ## id -> {key, back, note, says, swap, glyph}
var all_back: Button; var _mod := 0

func _ready() -> void: add_theme_constant_override("separation", 4); size_flags_horizontal = Control.SIZE_EXPAND_FILL; Pad.changed.connect(_changed); _build()
func _exit_tree() -> void: _stop()

func _build() -> void:
	for c in get_children(): remove_child(c); c.queue_free()
	pad = Pad.on; rows = {}; var head := UI.h(10); head.add_child(UI.gap()); all_back = UI.button("All as they were", _all_back); head.add_child(all_back); add_child(head)
	if pad:
		for g: String in Binds.PADS:
			var title: String = {foot = "On foot and building", seat = "Vehicles and mounts", more = "With %s held" % (Pad.WORDS.sony if Pad.sony else Pad.WORDS.xbox).back}[g]
			var list: Array = Binds.PADS[g].filter(func(b): return deeds(g, b) != "")
			_group(title); for b: String in list: _row(g + "/" + b, deeds(g, b))
	else:
		for g: String in Binds.GROUPS:
			_group(g); for a: String in Binds.all(): if Binds.group(a) == g: _row(a, Binds.label(a))
	refresh()
func _group(heading: String) -> void: var l := UI.caps(heading, 14); l.custom_minimum_size.y = 30; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; add_child(l)
## Everything a button of `Pad.MAP` does in one group, in words.
static func deeds(g: String, b: String) -> String:
	var said := []; var acts := []
	if g == "more":
		if Pad.MAP.more.has(b): acts.append(Pad.MAP.more[b])
		for a: String in Pad.EXTRA: if Pad.EXTRA[a][1] == b: acts.append(a)
	else:
		for m: String in PAD_GROUPS[g]: if Pad.MAP[m].has(b): acts.append(Pad.MAP[m][b])
	for a: String in acts:
		if a == "": continue
		var t: String = DEEDS[a] if DEEDS.has(a) else Binds.label(Binds.ALIAS.get(a, a)) if Binds.known(Binds.ALIAS.get(a, a)) else a.capitalize()
		if not t in said: said.append(t)
	return " · ".join(said)

func _row(id: String, words: String) -> void:
	var box := UI.v(2); var r := UI.h(10); r.custom_minimum_size.y = 40; box.add_child(r); var l := UI.wrap(UI.label(words, 15), 520); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(l); r.add_child(UI.gap())
	var back := UI.button("As it was", _one_back.bind(id), false, 13); back.set_meta("what", id + " back"); back.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(back)
	var key := UI.button("", _start.bind(id)); key.set_meta("what", id); key.custom_minimum_size = Vector2(190, 36); key.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(key)
	var glyph: UI.Keys = null; if pad: glyph = UI.Keys.make("", 16, 0.5); glyph.set_anchors_preset(Control.PRESET_FULL_RECT); key.add_child(glyph)
	var note := UI.h(10); box.add_child(note); note.add_child(UI.gap()); var says := UI.label("", 14, UI.BAD); note.add_child(says)
	var swap := UI.button("Swap", _swap, true, 13); swap.set_meta("what", id + " swap"); note.add_child(swap); var no := UI.button("✕", _keep, false, 13); no.set_meta("what", id + " no"); note.add_child(no)
	add_child(box); add_child(UI.line()); rows[id] = {key = key, back = back, note = note, says = says, swap = swap, no = no, glyph = glyph}

func refresh() -> void:
	for id: String in rows:
		var q: Dictionary = rows[id]; var wait := waiting == id
		if pad:
			var at := id.split("/"); q.key.text = "Press a button" if wait else ""; q.glyph.visible = not wait; q.glyph.text = "{%s}" % Binds.to(at[0], at[1]); q.back.visible = Binds.to(at[0], at[1]) != at[1]; q.note.visible = false; continue
		q.key.text = "Press a key" if wait else Binds.name_of(id); q.back.visible = Binds.own.has(id)
		var asked: bool = not ask.is_empty() and ask[0] == id; var c: int = ask[1] if asked else Binds.code(id); var others := Binds.clashes(id, c)
		q.note.visible = not others.is_empty(); q.swap.visible = asked and Binds.can_swap(id, c); q.no.visible = asked
		if others: q.says.text = "%s is %s already" % [Binds.text(c), " and ".join(others.map(Binds.label))]
	all_back.disabled = not (Binds.pad_changed() if pad else not Binds.own.is_empty())
func _changed() -> void:
	if Pad.on != pad: _stop(); ask = []; _build()
	else: refresh()

# ---------------------------------------------------------------- waiting for it
func _start(id: String) -> void:
	waiting = id; ask = []; _mod = 0; Binds.grabbing = true; if pad: Pad.grab = _button
	refresh()
func _stop() -> void:
	if waiting == "": return
	waiting = ""; Binds.grabbing = false; Pad.grab = Callable()
func _cancel() -> void: _stop(); ask = []; refresh()
func _choose(id: String, c: int) -> void:
	_stop(); ask = []
	if c != Binds.code(id):
		if Binds.clashes(id, c).is_empty(): Binds.put(id, c)
		else: ask = [id, c]
	refresh()
## Before everybody else: while it waits, a key is for this and nothing besides.
func _input(e: InputEvent) -> void:
	if waiting == "": return
	if e is InputEventMouseButton and e.pressed:
		if pad or not Binds.SIDE.has(int(e.button_index)): _cancel()
		else: get_viewport().set_input_as_handled(); _choose(waiting, e.button_index)
		return
	if not e is InputEventKey: return
	get_viewport().set_input_as_handled()
	var k: int = e.physical_keycode
	if e.pressed and not e.echo and k == KEY_ESCAPE: _cancel()
	elif pad: return
	elif e.pressed and not e.echo:
		if k in Binds.PURE: _mod = k; return   # alone it is a key of its own, once it is let go
		var c := k if waiting in Binds.HELD else k | Binds.held_with(e)
		if Binds.fits(waiting, c): _choose(waiting, c)
	elif not e.pressed and k == _mod and Binds.fits(waiting, k): _choose(waiting, k)
func _button(b: String) -> void:
	var at := waiting.split("/")
	if b == "start" or b == "back": _cancel(); return
	if not b in Binds.PADS[at[0]]: Pad.grab = _button; return   # a trigger of a vehicle, say
	_stop(); Binds.pad_put(at[0], at[1], b); refresh()

func _swap() -> void:
	if ask and Binds.can_swap(ask[0], ask[1]): var q := ask; ask = []; Binds.swap(q[0], q[1])
	refresh()
func _keep() -> void: _cancel()
func _one_back(id: String) -> void:
	_stop(); ask = []
	if pad: var at := id.split("/"); Binds.pad_put(at[0], at[1], at[1]); refresh()
	else: _choose(id, Binds.first(id))
func _all_back() -> void:
	_stop(); ask = []
	if pad: Binds.pad_as_it_was(); Binds.told()
	else: Binds.as_it_was()
	refresh()
