class_name Search extends HBoxContainer
## The field that narrows a long list, the same in every window that has one, and the row it stands in. A card is dressed with `mark`, the
## box that holds it with `group`, and `sift` shows what fits. The build menu has the field in a row of its own, see `Favourites`.

# ---------------------------------------------------------------- the field
## f: shows what fits. close: what Escape does once the field is empty.
static func field(f: Callable, close: Callable) -> LineEdit:
	var e := UI.edit("", "Search", f, 236); e.set_meta("look", f); e.gui_input.connect(_leave.bind(e, close)); return e
static func _leave(v: InputEvent, e: LineEdit, close: Callable) -> void:
	if not (v is InputEventKey and v.pressed and v.physical_keycode == KEY_ESCAPE): return
	e.accept_event(); if e.text != "": wipe(e)
	else: close.call()
static func type_in(e: LineEdit) -> void: e.grab_focus(); e.edit()
static func wipe(e: LineEdit) -> void:
	_pay(e, false); e.text = ""; e.get_meta("look").call("")
## The window was made anew under your hands: what you typed stays, and you go on typing.
static func said(e: LineEdit) -> Array: return [e.text, e.is_editing(), e.caret_column, e.has_meta("pay") and e.get_meta("pay").on]
static func go_on(e: LineEdit, q: Array) -> void:
	_pay(e, q[3]); if q[0] != "": e.text = q[0]; e.get_meta("look").call(q[0])
	if q[1]: type_in(e); e.caret_column = q[2]
static func _pay(e: LineEdit, on: bool) -> void:
	if not e.has_meta("pay"): return
	var s: UI.Switch = e.get_meta("pay"); if s.on != on: s.on = on; s.k = float(on); s.queue_redraw(); s.f.call(on)

## How well a name fits what was typed, 0 best, -1 not at all. `t` in small letters.
static func fits(name_: String, t: String) -> int:
	var n := name_.to_lower(); return 0 if n.begins_with(t) else 1 if n.contains(" " + t) else 2 if n.contains(t) else -1

# ---------------------------------------------------------------- the row and what it narrows
var edit: LineEdit; var pay: UI.Switch; var none := UI.label("", UI.NOTE, UI.DIM); var scroll: ScrollContainer; var jobs: Array = []   ## jobs: rows that are still to be made
var more: Control   ## the row that unfolds the rest of a list, gone while searching
var _groups := []

## filter: with the switch "Can pay now".
func _init(close: Callable, filter := false) -> void:
	add_theme_constant_override("separation", 10); edit = field(_typed, close); add_child(edit); none.visible = false
	if filter:
		pay = UI.toggle(false, func(_on): _typed("")); edit.set_meta("pay", pay); add_child(pay); var l := UI.label("Can pay now", UI.NOTE); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; add_child(l)
func _typed(_t: String) -> void: sift(); if scroll: scroll.scroll_vertical = 0
## The cards of `box` are narrowed. vanish: with nothing left to show, the box and its heading go too.
func group(box: Control, heading: Control = null, vanish := true) -> void: _groups.append([box, heading, vanish])
## A card with "fold" lies in the part that is shut: only a search shows it.
## words: what it is found by. can: whether it can be paid for now, where that means something.
static func mark(card: Control, words: Array, can := Callable()) -> void: card.set_meta("find", [words, can])
## A card that hides by itself says so in "shown", and asks here.
func shows(card: Control) -> bool:
	var q: Array = card.get_meta("find"); return _named(q[0]) and (pay == null or not pay.on or q[1].is_valid() and q[1].call())
func _named(words: Array) -> bool:
	var t := edit.text.strip_edges().to_lower(); return t == "" or words.any(func(w): return fits(w, t) >= 0)
func sift() -> void:
	var found := false; var named := false; var gone := false   ## gone: there is such a thing, and none of it
	var typed := edit.text.strip_edges() != ""; if is_instance_valid(more): more.visible = not typed
	for g: Array in _groups:
		var any := false
		for c in g[0].get_children():
			if not c.has_meta("find") or c.is_queued_for_deletion(): continue
			var on: bool = c.get_meta("shown", true)
			if _named(c.get_meta("find")[0]):
				if on: named = true
				else: gone = true
			c.visible = on and shows(c) and (typed or not c.get_meta("fold", false)); any = any or c.visible
		found = found or any
		if g[2]:
			g[0].visible = any; if g[1]: g[1].visible = any
	var narrowed := edit.text.strip_edges() != "" or pay != null and pay.on
	none.visible = narrowed and not found and jobs.is_empty()
	none.text = "Nothing you can pay for yet" if pay != null and pay.on and (named or edit.text.strip_edges() == "") else "None in your stores" if gone else "Nothing found"
