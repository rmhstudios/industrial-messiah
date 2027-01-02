class_name KeysPage
extends VBoxContainer
## The page "Keys" of the settings, in the game and in the menu: every action with its two keys, or with a controller in use every
## button's deed with its button. Press one, then the new key or button of the mouse. See `Binds`. A search above the list narrows it by
## name or key, and a press on a heading shuts its part.

const PAD_GROUPS := {foot = ["foot", "place", "plan", "trowel", "hang", "remove"], seat = Binds.SEATS}
## What buttons do that is no action of `Binds`.
const DEEDS := {hit = "Strike, place", guard = "Guard", done = "Done building", dig = "Dig", beat = "Beat the wings", stoop = "Stoop", pause = "Menu", mirror = "Mirror a tablet"}
var pad := false      ## built for the controller
var waiting := ""     ## who waits for a key: an action, or "group/button"
var slot := 0         ## for which key of the action: 0 the first, 1 the second
var ask: Array = []   ## [action, code, slot] that is another one's already
var rows := {}        ## id -> {key, key2, back, note, says, swap, no, empty, glyph}
var all_back: Button; var _mod := 0
static var shut := {}   ## group -> true, until the game ends
var edit: LineEdit; var groups := []   ## [group, heading, its rows]
var _top: HBoxContainer; var _none: Label

func _ready() -> void:
	add_theme_constant_override("separation", 4); size_flags_horizontal = Control.SIZE_EXPAND_FILL; Pad.changed.connect(_changed)
	_top = UI.h(10); edit = Search.field(func(_t): sift(), _leave); edit.set_meta("what", "keys search"); _top.add_child(edit); _top.add_child(UI.gap()); all_back = UI.button("All as they were", _all_back); _top.add_child(all_back); add_child(_top)
	var p := get_parent(); while p is Control and not p.has_meta("slot"): p = p.get_parent()
	if p is Control: p.set_meta("search", edit)   # the window: / goes into the field, and what is typed outlives a new window
	_build(); _lift.call_deferred()
func _exit_tree() -> void: _stop()
## Out of the list, so that the field stays in sight however far down you are.
func _lift() -> void:
	var q := get_parent(); while q and not q is ScrollContainer: q = q.get_parent()
	if q: remove_child(_top); q.get_parent().add_child(_top); q.get_parent().move_child(_top, q.get_index())
func _leave() -> void: Pad.host.call("close" if Pad.host.has_method("close") else "pad_back")

func _build() -> void:
	for c in get_children(): if c != _top: remove_child(c); c.queue_free()
	pad = Pad.on; rows = {}; groups = []
	if pad:
		for g: String in Binds.PADS:
			var title: String = {foot = "On foot and building", seat = "Vehicles and mounts", more = "With %s held" % (Pad.WORDS.sony if Pad.sony else Pad.WORDS.xbox).back}[g]
			var list: Array = Binds.PADS[g].filter(func(b): return deeds(g, b) != "")
			var into := _group(g, title); for b: String in list: _row(into, g + "/" + b, deeds(g, b))
	else:
		for g: String in Binds.GROUPS:
			var into := _group(g, g); for a: String in Binds.all(): if Binds.group(a) == g: _row(into, a, Binds.label(a))
	_none = UI.label("Nothing is called that", UI.NOTE, UI.DIM); add_child(_none); refresh(); sift()
func _group(g: String, heading: String) -> VBoxContainer:
	var b := UI.fold(UI.caps(heading, UI.NOTE), true, _flip.bind(g), "group " + g); add_child(b); var into := UI.v(4); add_child(into); groups.append([g, b, into]); return into
func _flip(g: String) -> void:
	if edit.text.strip_edges() != "": return   # all are open
	if shut.has(g): shut.erase(g)
	else: shut[g] = true
	sift()
## What fits the search, by name or by key. Without one, what is not shut.
func sift() -> void:
	var t := edit.text.strip_edges().to_lower(); var found := false
	for q: Array in groups:
		var any := false
		for c: Control in q[2].get_children():
			c.visible = t == "" or Search.fits(c.get_meta("name"), t) >= 0 or _keys(c.get_meta("id")).any(func(k: String): return Search.fits(k, t) in [0, 1] or k.to_lower().contains("+" + t)); any = any or c.visible
		var open := t != "" or not shut.has(q[0]); q[1].get_meta("sign").open = open; q[1].visible = t == "" or any; q[2].visible = open and any; found = found or any
	_none.visible = not found
## The names of the keys or of the button that a row has now.
func _keys(id: String) -> Array:
	if not pad: return Binds.codes(id).map(Binds.text)
	var at := id.split("/"); return [(Pad.WORDS.sony if Pad.sony else Pad.WORDS.xbox)[Binds.to(at[0], at[1])]]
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

func _row(into: Control, id: String, words: String) -> void:
	var all := UI.v(4); all.set_meta("id", id); all.set_meta("name", words); into.add_child(all); var box := UI.v(2); var r := UI.h(10); r.custom_minimum_size.y = 40; box.add_child(r); var l := UI.wrap(UI.label(words, UI.NOTE), 520 if pad else 400); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(l); r.add_child(UI.gap())
	var back := UI.button("As it was", _one_back.bind(id), false, UI.NOTE); back.set_meta("what", id + " back"); back.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(back)
	var key := _key(r, id, id, 0, 190 if pad else 150); var key2: Button = null if pad else _key(r, id, id + " 2", 1, 150)
	var glyph: UI.Keys = null; if pad: glyph = UI.Keys.make("", UI.TEXT, 0.5); glyph.set_anchors_preset(Control.PRESET_FULL_RECT); key.add_child(glyph)
	var note := UI.h(10); box.add_child(note); note.add_child(UI.gap()); var says := UI.label("", UI.NOTE, UI.BAD); note.add_child(says)
	var swap := UI.button("Swap", _swap, true, UI.NOTE); swap.set_meta("what", id + " swap"); note.add_child(swap); var no := UI.button("✕", _keep, false, UI.NOTE); no.set_meta("what", id + " no"); note.add_child(no)
	var empty := UI.button("Leave empty", _empty, false, UI.NOTE); empty.set_meta("what", id + " empty"); note.add_child(empty)
	all.add_child(box); all.add_child(UI.line()); rows[id] = {key = key, key2 = key2, back = back, note = note, says = says, swap = swap, no = no, empty = empty, glyph = glyph}
func _key(r: Control, id: String, what: String, i: int, wide: int) -> Button:
	var b := UI.button("", _start.bind(id, i)); b.set_meta("what", what); b.custom_minimum_size = Vector2(wide, 36); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b); return b

func refresh() -> void:
	for id: String in rows:
		var q: Dictionary = rows[id]; var wait := waiting == id
		if pad:
			var at := id.split("/"); q.key.text = "Press a button" if wait else ""; q.glyph.visible = not wait; q.glyph.text = "{%s}" % Binds.to(at[0], at[1]); q.back.visible = Binds.to(at[0], at[1]) != at[1]; q.note.visible = false; continue
		for i in 2: var c := Binds.code(id, i); (q.key2 if i else q.key).text = "Press a key" if wait and slot == i else Binds.text(c) if c else ""
		q.back.visible = Binds.own.has(id) or Binds.second.has(id)
		var asked: bool = not ask.is_empty() and ask[0] == id; var shown := 0; var others := []
		for c: int in [ask[1]] if asked else Binds.codes(id):
			others = Binds.clashes(id, c); if others: shown = c; break
		q.says.visible = not others.is_empty(); q.swap.visible = asked and Binds.can_swap(id, ask[1], ask[2]); q.no.visible = asked
		if asked: q.swap.text = "Swap" if Binds.code(id, ask[2]) else "Take it"
		q.empty.visible = wait and slot == 1 and Binds.code(id, 1) != 0; q.note.visible = q.says.visible or q.empty.visible
		if others: q.says.text = "%s is %s already" % [Binds.text(shown), " and ".join(others.map(Binds.label))]
	all_back.disabled = not (Binds.pad_changed() if pad else Binds.changed())
func _changed() -> void:
	if Pad.on != pad: _stop(); ask = []; _build()
	else: refresh()

# ---------------------------------------------------------------- waiting for it
func _start(id: String, i := 0) -> void:
	waiting = id; slot = i; ask = []; _mod = 0; edit.release_focus(); Binds.grabbing = true; if pad: Pad.grab = _button
	refresh()
func _stop() -> void:
	if waiting == "": return
	waiting = ""; Binds.grabbing = false; Pad.grab = Callable()
func _cancel() -> void: _stop(); ask = []; refresh()
func _choose(id: String, c: int, i := 0) -> void:
	_stop(); ask = []
	if c != Binds.code(id, i):
		if Binds.clashes(id, c).is_empty(): Binds.put(id, c, i)
		else: ask = [id, c, i]
	refresh()
## Was it pressed on this, and not on what covers it where the list is scrolled?
func _over(c: Control, at: Vector2) -> bool:
	var q: Node = c
	while q is Control:
		if (q == c or q is ScrollContainer) and not Rect2(Vector2.ZERO, q.size).has_point(q.get_global_transform_with_canvas().affine_inverse() * at): return false
		q = q.get_parent()
	return c.is_visible_in_tree()
## Before everybody else: while it waits, a key is for this and nothing besides.
func _input(e: InputEvent) -> void:
	if waiting == "": return
	if e is InputEventMouseButton:
		if e.pressed: _mouse(e)
		return
	if not e is InputEventKey: return
	get_viewport().set_input_as_handled()
	var k: int = e.physical_keycode
	if e.pressed and not e.echo and k == KEY_ESCAPE: _cancel()
	elif pad: return
	elif e.pressed and not e.echo:
		if k in Binds.PURE: _mod = k; return   # alone it is a key of its own, once it is let go
		var c := k if waiting in Binds.HELD else k | Binds.held_with(e)
		if Binds.fits(waiting, c): _choose(waiting, c, slot)
	elif not e.pressed and k == _mod and Binds.fits(waiting, k): _choose(waiting, k, slot)
## The left button is for the windows: it counts only on the button that waits. The others count wherever they are pressed, and the wheel
## goes on scrolling where it cannot be had.
func _mouse(e: InputEventMouseButton) -> void:
	if pad: _cancel(); return
	var c: int = e.button_index; var q: Dictionary = rows.get(waiting, {})
	if c == MOUSE_BUTTON_LEFT:
		if q and q.empty.visible and _over(q.empty, e.position): return
		if not (q and _over(q.key2 if slot else q.key, e.position)): _cancel(); return
	if Binds.fits(waiting, c): get_viewport().set_input_as_handled(); _choose(waiting, c, slot)
	elif c < MOUSE_BUTTON_WHEEL_UP or c > MOUSE_BUTTON_WHEEL_RIGHT:
		if c == MOUSE_BUTTON_LEFT: get_viewport().set_input_as_handled()   # or the click would start it anew
		_cancel()
func _button(b: String) -> void:
	var at := waiting.split("/")
	if b == "start" or b == "back": _cancel(); return
	if not b in Binds.PADS[at[0]]: Pad.grab = _button; return   # a trigger of a vehicle, say
	_stop(); Binds.pad_put(at[0], at[1], b); refresh()

func _swap() -> void:
	if ask and Binds.can_swap(ask[0], ask[1], ask[2]): var q := ask; ask = []; Binds.swap(q[0], q[1], q[2])
	refresh()
func _keep() -> void: _cancel()
func _empty() -> void:
	var id := waiting; if id == "": return
	_stop(); ask = []; Binds.put(id, 0, 1); refresh()
## Both keys go back. Where another action has one of them by now, that one is asked about.
func _one_back(id: String) -> void:
	_stop(); ask = []
	if pad: var at := id.split("/"); Binds.pad_put(at[0], at[1], at[1]); refresh(); return
	for i in 2:
		if not (Binds.second if i else Binds.own).has(id): continue
		var c := Binds.first(id, i)
		if c == 0 or Binds.clashes(id, c).is_empty(): Binds.put(id, c, i)
		elif ask.is_empty(): ask = [id, c, i]
	refresh()
func _all_back() -> void:
	_stop(); ask = []
	if pad: Binds.pad_as_it_was(); Binds.told()
	else: Binds.as_it_was()
	refresh()
