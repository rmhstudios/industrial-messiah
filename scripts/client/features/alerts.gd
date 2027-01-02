extends Feature
## Low and high marks of the goods, see the part `alerts`: the third page of the stores window, and the goods you pin to your own screen.
## The marks are the crew's, the pins are yours and kept with your profile.

const WIDE := Vector2(796, 410); const NAME := 156.0; const STORED := 84.0; const FIELD := 104.0; const NOTE := 190.0
var limits := {}                  ## item -> [low, high], -1 for none, as the host has them or as you just set them
var card: UI.Plate               ## the pinned goods, under the compass
var _slots: Array = []           ## [row, picture, amount] for every pin there may be
var _shown := []; var _wait := 0.0
var more_open := false            ## the goods that do not matter here now are unfolded
var _upper := {}; var _stale := true   ## what stands above that fold, decided when the page opens, and whether it was closed since

func _ready() -> void:
	card = UI.tag(Vector4(12, 7, 14, 8)); card.size_flags_horizontal = Control.SIZE_SHRINK_END; card.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.visible = false; w.hud.right.add_child(card)
	var g := UI.grid(2, 4); g.add_theme_constant_override("h_separation", 14); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.add_child(g)
	for i in Data.ALERT.pins:
		var r := UI.h(5); var chip := UI.Chip.make("raw_spice", 18); var n := UI.label("", UI.NOTE, UI.BONE, "num", 600); n.custom_minimum_size.x = 44; r.add_child(chip); r.add_child(n); r.visible = false; g.add_child(r); _slots.append([r, chip, n])

func hello(d: Dictionary) -> void: limits = (d.get("marks", {}) as Dictionary).duplicate(true)
func on(m: String, d: Variant) -> bool:
	if m != "alerts": return false
	limits = (d as Dictionary).duplicate(true); _wait = 0.0; return true
func step(dt: float) -> void:
	if not (w.hud.win != null and w.hud.tab == "stores" and w.hud.pages.stores.tab == 2): _stale = true
	_wait -= dt; if _wait > 0.0: return
	_wait = 0.5; var l := pins().map(func(k): var n: float = w.st.storage.get(k, 0); return [k, UI.short(n), stands(k, n)]); if l == _shown: return
	_shown = l; card.visible = not l.is_empty()
	for i in _slots.size():
		var q: Array = _slots[i]; q[0].visible = i < l.size(); if not q[0].visible: continue
		q[1].item = l[i][0]; q[1].queue_redraw(); q[2].text = Hues.stands(l[i][1], l[i][2]); q[2].add_theme_color_override("font_color", UI.BAD if l[i][2] < 0 else UI.GOOD if l[i][2] > 0 else UI.BONE)
	card.reset_size()
## -1 under the low mark, 1 at the high one, as the host judges it: full stores are full, however high the mark.
func stands(k: String, n: float) -> int:
	var m: Array = limits.get(k, [-1, -1]); return -1 if m[0] > 0 and n < m[0] else 1 if m[1] > 0 and n >= minf(m[1], floorf(w.st.cap)) else 0

# ---------------------------------------------------------------- pins
func pins() -> Array: return Settings.profile.pins.filter(func(k): return Data.ITEMS.has(k)).slice(0, Data.ALERT.pins)
## False: there is no room for another.
func pin(k: String, on_: bool) -> bool:
	var l := pins(); if on_ and not k in l:
		if l.size() >= Data.ALERT.pins: return false
		l.append(k)
	elif not on_: l.erase(k)
	Settings.profile.pins = l; Settings.save(); _wait = 0.0; return true

# ---------------------------------------------------------------- the page
## What the crew owns, has made, has marked or you have pinned, as goods are listed everywhere.
func listed() -> Array:
	var p := pins(); return Data.ITEMS.keys().filter(func(k): return w.st.storage.get(k, 0) > 0 or w.st.made.get(k, 0) > 0 or limits.has(k) or k in p)
## [the goods above the fold, those below it], each as in `listed`. Above it: what is in stores, marked or pinned.
func parts() -> Array:
	var all := listed()
	if _stale:
		_stale = false; more_open = false; _upper = {}; var p := pins()
		for k: String in all: if w.st.storage.get(k, 0) > 0 or limits.has(k) or k in p: _upper[k] = true
	return [all.filter(func(k): return _upper.has(k)), all.filter(func(k): return not _upper.has(k))]
func flip_more() -> void: more_open = not more_open; get_viewport().gui_release_focus(); w.hud.rebuild()
## Changes when the window has to be made anew. Not while somebody writes in it.
func key() -> String:
	var f := get_viewport().gui_get_focus_owner()
	if (f is LineEdit and f.is_visible_in_tree() or Pad.view.board.visible) and w.hud.cur.get("slot") == "stores2": return w.hud.cur.key
	return "%s%s" % [parts(), more_open]
## Sends what the two fields say, if it can be. A low mark that is not below the high one stays in its field, and says so.
func put(k: String, low: LineEdit, high: LineEdit, note: Label) -> void:
	var was: Array = limits.get(k, [-1, -1]); var v := [_read(low.text, was[0]), _read(high.text, was[1])]
	var wrong: bool = v[0] > 0 and v[1] > 0 and v[0] >= v[1]
	note.text = "Low must be below high" if wrong else ""; for e: LineEdit in [low, high]: e.add_theme_color_override("font_color", UI.BAD if wrong else UI.BONE)
	if wrong: return
	low.text = _say(v[0]); high.text = _say(v[1]); if v == was: return
	if v == [-1, -1]: limits.erase(k)
	else: limits[k] = v
	_wait = 0.0; w.guess.act("alert", [k, v[0], v[1]])
static func _read(t: String, was: int) -> int:
	t = t.strip_edges(); if t == "": return -1
	if not t.is_valid_int(): return was
	return int(t) if int(t) > 0 else -1
static func _say(n: int) -> String: return str(n) if n > 0 else ""

func _field(k: String, i: int) -> LineEdit:
	var e := UI.edit(_say(limits.get(k, [-1, -1])[i]), "", func(_t): pass, FIELD); e.custom_minimum_size.y = 32; e.max_length = 9; e.alignment = HORIZONTAL_ALIGNMENT_RIGHT; e.set_meta("what", "%s%d" % [k, i]); return e
static func _head(t: String, wide: float) -> Label: var l := UI.label(t, UI.NOTE, UI.DIM); l.custom_minimum_size.x = wide; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; return l
## Fills the window under its title, see windows/stores.gd.
func sheet(c: Control, se: Search) -> void:
	var top := UI.h(12); var room := Control.new(); room.custom_minimum_size.x = 10 + 24 + 12 + NAME; top.add_child(room)
	for q in [["Stored", STORED], ["Low", FIELD], ["High", FIELD], ["On screen", 76.0]]: top.add_child(_head(q[0], q[1]))
	c.add_child(top); var list := UI.v(4); w.hud.add_scroll(c, list, WIDE - Vector2(0, 50)); se.scroll = w.hud.scroller; list.add_child(se.none); se.group(list, null, false); var q := parts(); var rest: Array = q[1]
	if q[0].is_empty() and rest.is_empty(): list.add_child(UI.label("Nothing in the stores yet", UI.NOTE, UI.DIM))
	w.hud.fill_rows(q[0] + ([""] if rest else []) + rest, func(k: String):
		if k == "": se.more = UI.fold(UI.label("%d more" % rest.size(), UI.NOTE), more_open, flip_more, "marks more"); list.add_child(se.more)
		else: var p := _row(k); Search.mark(p, [Data.ITEMS[k].name]); p.set_meta("fold", not more_open and k in rest); list.add_child(p)
		se.sift())
func _row(k: String) -> PanelContainer:
	var p := UI.card(8); var r := UI.h(12); p.add_child(r); r.add_child(UI.Chip.make(k, 24))
	var name_ := UI.label(Data.ITEMS[k].name, UI.NOTE); name_.custom_minimum_size.x = NAME; name_.clip_text = true; name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(name_)
	var stored := _head("", STORED); stored.add_theme_font_override("font", UI.font("num", 600)); stored.add_theme_font_size_override("font_size", UI.NOTE); stored.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(stored)
	var low := _field(k, 0); var high := _field(k, 1); var note := UI.label("", UI.NOTE, UI.BAD); note.custom_minimum_size.x = NOTE; note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for e: LineEdit in [low, high]:
		var done := func(_t = "") -> void: put(k, low, high, note)
		e.set_meta("done", done); e.text_submitted.connect(done); e.focus_exited.connect(done); r.add_child(e)
	var box := CenterContainer.new(); box.custom_minimum_size.x = 76; r.add_child(box)
	var sw: UI.Switch = UI.toggle(k in pins(), func(_on): pass); sw.set_meta("what", "pin" + k); box.add_child(sw)
	sw.f = func(x: bool) -> void:
		if not pin(k, x): w.hud.toast("No more than %d goods on the screen" % Data.ALERT.pins, "bad"); sw.flip.call_deferred()
	r.add_child(note)
	var f := func() -> void:
		var n: float = w.st.storage.get(k, 0); var at := stands(k, n); stored.text = Hues.stands(UI.short(n), at); stored.add_theme_color_override("font_color", UI.BAD if at < 0 else UI.GOOD if at > 0 else UI.BONE)
		if note.text != "": return
		var m: Array = limits.get(k, [-1, -1])
		for i in 2: var e: LineEdit = [low, high][i]; if not e.has_focus() and not (Pad.view.board.visible and Pad.view.edit == e): e.text = _say(m[i])
	f.call(); w.hud.live.append(f); return p
