extends Feature
## Tasks: the page in the journal, the sheet one is written on, their marks on the radar and the map, and the one you follow. Those you have taken on
## stand under the crew's goals, see `HUD.show_pinned`. The host has them, see scripts/sim/parts/tasks.gd, but what you do to one shows at once.

const C := Data.TASKS
const SIDE := 9.0; const LARGE := 1.5   ## of a mark: the side of its square, and so many times that on the large map
const LATER := 1e18                     ## when something was ticked off that the host has not heard of yet: after all else
var rows := []                     ## [id, text, place or null, who wrote it, who is on it, are you, done at, done by], as the host has them or as you have just changed them
var follow := 0                    ## the task you are on your way to, or 0
var _pick := {}                    ## while its place is chosen on the map: what the sheet held, {id, text, at}
var _asked := 0; var _stale := false   ## as in features/pins.gd
var _map: Control; var _bar: Control; var _point: Button   ## the large map, what lies on it while you choose, and what the controller has yet to be shown

func hello(d: Dictionary) -> void: _take(d.get("rows", []))
func on(m: String, d: Variant) -> bool:
	if m != "tasks": return false
	if d[1] >= _asked or Net.sim: _take(d[0])   # older than what you did since
	return true
func _take(l: Array) -> void:
	rows = l; _stale = true; var q := row(follow); if q.is_empty() or q[Rows.Task.AT] == null or q[Rows.Task.DONE] > 0.0: follow = 0
	if w.hud: w.hud.show_pinned()
func row(i: int) -> Array:
	for q: Array in rows: if q[Rows.Task.ID] == i and i != 0: return q
	return []
## Open ones, yours first, then the finished ones, the latest first.
func listed() -> Array:
	var l := rows.duplicate(); l.sort_custom(func(a, b):
		if (a[Rows.Task.DONE] > 0.0) != (b[Rows.Task.DONE] > 0.0): return a[Rows.Task.DONE] == 0.0
		if a[Rows.Task.DONE] > 0.0: return a[Rows.Task.DONE] > b[Rows.Task.DONE]
		if a[Rows.Task.MINE] != b[Rows.Task.MINE]: return a[Rows.Task.MINE]
		return a[Rows.Task.ID] >= 0 and (b[Rows.Task.ID] < 0 or a[Rows.Task.ID] < b[Rows.Task.ID]))
	return l
## What you have taken on and not done, for the card on the screen.
func mine() -> Array: return listed().filter(func(q): return q[Rows.Task.MINE] and q[Rows.Task.DONE] == 0.0).slice(0, C.shown).map(func(q): return q[Rows.Task.TEXT])
## Alone it is a notebook: no names.
func _named() -> bool: return Net.online or w.st.players.size() > 1

# ---------------------------------------------------------------- what you do
func put(i: int, text: String, at: Variant) -> void:
	text = Tasks.clean_text(text); if text == "": return
	var l := rows.duplicate(true); var q := []; for x: Array in l: if x[Rows.Task.ID] == i and i != 0: q = x
	if q: q[Rows.Task.TEXT] = text; q[Rows.Task.AT] = at
	# in the order of `Rows.Task`
	else: l.append([-1, text, at, w.my_stat()[Rows.Crew.NAME], [], false, 0.0, ""])   # the host gives it its number
	_send("task_put", [i, text, at], l)
func take_on(i: int, yes: bool) -> void:
	var l := rows.duplicate(true); var me: String = w.my_stat()[Rows.Crew.NAME]
	for q: Array in l:
		if q[Rows.Task.ID] == i and q[Rows.Task.MINE] != yes:
			q[Rows.Task.MINE] = yes
			if yes: q[Rows.Task.ON].append(me)
			else: q[Rows.Task.ON].erase(me)
	_send("task_take", [i, yes], l)
func tick_off(i: int, yes: bool) -> void:
	var l := rows.duplicate(true); for q: Array in l: if q[Rows.Task.ID] == i: q[Rows.Task.DONE] = LATER if yes else 0.0; q[Rows.Task.DONE_BY] = w.my_stat()[Rows.Crew.NAME] if yes else ""
	_send("task_done", [i, yes], l)
func drop(i: int) -> void: _send("task_drop", [i], rows.filter(func(q): return q[Rows.Task.ID] != i))
func _send(act: String, a: Array, l: Array) -> void:
	if Net.sim: Net.send(act, a); return   # answered before this is over
	_take(l); _asked = Net.send(act, a)
## One mark leads you at a time: a pin, a piece of news or a station you asked for gives way.
func chase(i: int) -> void:
	follow = 0 if follow == i else i; _stale = true
	if follow: w.feature("pins").follow = 0; w.feature("pins").stale = true; w.feature("tidings").lead_to = []; w.hud.way = ""

func goal() -> Array:
	if follow == 0 or w.hud.way != "" or w.feature("pins").follow or w.playing(): return []
	var q := row(follow); return [q[Rows.Task.AT], _clip(q[Rows.Task.TEXT])] if q else []
static func _clip(t: String) -> String: return t if t.length() <= 24 else t.left(23).strip_edges() + "…"
func step(_dt: float) -> void:
	if follow and w.feature("pins").follow: follow = 0; _stale = true   # followed since
	if follow and not w.player.dead: var q := row(follow); if q and w.player.p2().distance_to(q[Rows.Task.AT]) <= C.near: follow = 0; _stale = true; Sfx.play("bell3", null, 0.35)
	if _pick and (w.hud.win == null or w.hud.tab != "map"): _pick = {}   # you went elsewhere
	_lay_bar()
	if is_instance_valid(_point) and w.hud.win and Pad.window_id == w.hud.win.get_instance_id(): Pad.focus(_point); _point = null   # only once the controller has seen the window, else it takes its first button
	if _stale and not is_instance_valid(w.hud.over): _stale = false; if w.hud.win and w.hud.tab == "tasks": w.hud.renew()

# ---------------------------------------------------------------- choosing a place
func choosing() -> bool: return not _pick.is_empty()
func pick(d: Dictionary) -> void:
	w.hud.lift(); w.hud.open("map"); _pick = d
	if Pad.lit(): w.hud.chart.closer(3.0); w.hud.chart.find(d.at if d.at is Vector2 else w.player.p2())   # there is no pointer: the middle of the map is it, so it has to move
	w.hud.redraw_map()
func touched(at: Vector2) -> bool:
	if _pick.is_empty(): return false
	_pick.at = at.clamp(-Vector2.ONE * Tasks.EDGE, Vector2.ONE * Tasks.EDGE); unpick(); return true
## Back to the sheet, with what it held. False: there was nothing to go back from.
func unpick() -> bool:
	if _pick.is_empty(): return false
	var d := _pick; _pick = {}; _lay_bar(); w.hud.open("tasks"); _write(d); return true
func _lay_bar() -> void:
	if _pick.is_empty():
		if is_instance_valid(_bar): _bar.queue_free(); _bar = null
		return
	if is_instance_valid(_bar) or not is_instance_valid(_map) or not _map.is_inside_tree(): return
	var tag := UI.tag(Vector4(14, 7, 14, 8)); _bar = tag; var r := UI.h(12); tag.add_child(r); var l := UI.label("Press where the task is", UI.NOTE, UI.BONE, "body", 600); r.add_child(l)
	var mid: Button
	if Pad.lit(): l.text = "Where is the task?"; mid = UI.button("Here in the middle", func(): touched(w.hud.chart.place(Vector2.ONE * Chart.SIDE * 0.5)), true, UI.NOTE); r.add_child(mid)
	r.add_child(UI.button("Cancel", unpick, false, UI.NOTE)); _map.add_child(tag); tag.position = Vector2(10, 10); _point = mid

# ---------------------------------------------------------------- on the map
## A square, where a pin is a drop. Those you are on are filled, with a tick.
func map(c: Control, at: Callable) -> void:
	var large: bool = c != w.hud.radar; var z := LARGE if large else 1.0; if large: _map = c; _lay_bar.call_deferred()
	for q: Array in rows:
		if q[Rows.Task.AT] == null or q[Rows.Task.DONE] > 0.0: continue
		var o: Vector2 = at.call(q[Rows.Task.AT]); if not o.is_finite(): continue
		var half := Vector2.ONE * SIDE * z * 0.5; var box := Rect2(o - half, half * 2.0)
		c.draw_rect(box.grow(1.8), UI.INK); c.draw_rect(box, UI.AMBER if q[Rows.Task.MINE] else UI.BONE)
		if q[Rows.Task.MINE]: c.draw_polyline(PackedVector2Array([o + Vector2(-0.3, 0.0) * SIDE * z, o + Vector2(-0.08, 0.22) * SIDE * z, o + Vector2(0.3, -0.2) * SIDE * z]), UI.INK, 1.6 * z, true)
		else: c.draw_rect(box.grow(-2.2 * z), UI.INK)
		if large: w.hud.draw_name(c, o + Vector2(0, 14), _clip(q[Rows.Task.TEXT]), 11, UI.AMBER if q[Rows.Task.MINE] else UI.BONE)
	if large and _pick and Pad.lit():
		var m := Vector2.ONE * Chart.SIDE * 0.5; for k in [[4.0, UI.INK], [1.8, UI.BONE]]: c.draw_line(m - Vector2(12, 0), m + Vector2(12, 0), k[1], k[0]); c.draw_line(m - Vector2(0, 12), m + Vector2(0, 12), k[1], k[0])
func spots() -> Array:
	return rows.filter(func(q): return q[Rows.Task.ID] > 0 and q[Rows.Task.AT] != null and q[Rows.Task.DONE] == 0.0).map(func(q): return [q[Rows.Task.AT], _clip(q[Rows.Task.TEXT]), peek.bind(q[Rows.Task.ID])])

# ---------------------------------------------------------------- plates
func _sheet(t: String) -> VBoxContainer: return w.feature("pins").sheet(t, 420.0)
## A press on its mark: what it says, and what you can do about it there.
func peek(i: int) -> void:
	var q := row(i); if q.is_empty(): return
	var v := _sheet("Task"); v.add_child(UI.wrap(UI.label(q[Rows.Task.TEXT], UI.TEXT), 420.0))
	if _named() and q[Rows.Task.ON]: v.add_child(UI.wrap(UI.label(", ".join(q[Rows.Task.ON]), UI.NOTE, UI.DIM), 420.0))
	var r := UI.h(8); v.add_child(r); r.add_child(UI.button("Put down" if q[Rows.Task.MINE] else "Take on", func(): take_on(i, not q[Rows.Task.MINE]); w.hud.lift(); w.hud.redraw_map(), not q[Rows.Task.MINE]))
	r.add_child(UI.button("Done", func(): tick_off(i, true); w.hud.lift(); w.hud.redraw_map())); r.add_child(UI.gap()); r.add_child(UI.button("Change", ask.bind(i)))
## A new one, or with `i` one that is there already.
func ask(i := 0) -> void:
	var q := row(i); _write({id = i, text = q[Rows.Task.TEXT] if q else "", at = q[Rows.Task.AT] if q else null})
func _write(d: Dictionary) -> void:
	var v := _sheet("Task"); var e := UI.edit(d.text, "What needs doing", func(_t): pass, 420.0); e.max_length = C.letters; v.add_child(e)
	var where := UI.h(10); v.add_child(where); _where(where, d, e)
	var r := UI.h(8); v.add_child(r); r.add_child(UI.gap())
	var done := func():
		if e.text.strip_edges() == "": return
		put(d.id, e.text, d.at); w.hud.lift()
	r.add_child(UI.button("Save" if d.id else "Add", done, true))
	w.hud.over.set_meta("slot", "task"); UI.answers(e, done, w.hud.lift)
## The place: none, where you stand, or one on the map. In the caverns and in the clouds there is no map of the garden to choose on.
func _where(h: Control, d: Dictionary, e: LineEdit) -> void:
	for z in h.get_children(): h.remove_child(z); z.queue_free()
	var deep := Data.apart(w.player.p2().x); var at: Variant = d.at
	const NAMES := {none = "No place", here = "Here", map = "On the map"}
	var ways := ["none"] if deep else ["none", "here", "map"]; if deep and at != null: ways.append("map")
	var here: bool = d.get("here", false); var now := 0 if at == null else ways.find("here" if here else "map")
	h.add_child(UI.tabs(ways.map(func(k): return NAMES[k]), now, func(k):
		d.here = ways[k] == "here"
		if ways[k] == "none": d.at = null
		elif d.here: d.at = w.player.p2()
		elif not deep: d.text = e.text; pick(d); return
		_where(h, d, e)))
	if at != null and not here: h.add_child(UI.label("%d m" % w.metres(at), UI.NOTE, UI.DIM))

# ---------------------------------------------------------------- the page
func page() -> Array: return [id, "Tasks"]
var _before := []
## Behind the loading cover: one of each kind of row, so that all of it is drawn by then.
func rehearse(on_: bool) -> void:
	if on_: _before = rows; rows = [[1, "Ab", Vector2.ZERO, "", ["Ab"], true, 0.0, ""], [2, "Ab", null, "", [], false, 1.0, "Ab"]]
	else: rows = _before
	_stale = false
func page_size() -> Vector2: return Vector2(1040, 600)
func draw_page(c: Control) -> void:
	var hud = w.hud; hud.header(c, "Tasks", UI.button("New task", func(): ask(), true))
	if rows.is_empty(): _first(c); return
	var v := UI.v(8); hud.add_scroll(c, v, Vector2(976, 460))
	hud.fill_rows(listed(), func(q: Array): v.add_child(_line(q)))
## With none written yet: what they are for, and the first in the middle of the page.
func _first(c: Control) -> void:
	var m := UI.v(14); m.size_flags_vertical = Control.SIZE_EXPAND_FILL; m.alignment = BoxContainer.ALIGNMENT_CENTER; c.add_child(m)
	var t := UI.label("Note what is to be done, and where. Your crew sees it and can take it on." if _named() else "Note what is to be done, and where, and follow the mark there.", UI.TEXT, UI.DIM); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; m.add_child(t)
	var b := UI.button("Write the first one", func(): ask(), true, UI.LEAD); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; m.add_child(b); w.hud.making.win.set_meta("first", b)   # on a controller: what there is to do
func _line(q: Array) -> Control:
	var hud = w.hud; var done: bool = q[Rows.Task.DONE] > 0.0; var p := UI.card(10, q[Rows.Task.MINE] and not done); var r := UI.h(10); p.add_child(r)
	var tick := UI.signed("check" if done else "task", "Open again" if done else "Done", tick_off.bind(q[Rows.Task.ID], not done), false, true); tick.custom_minimum_size = Vector2(40, 36); tick.disabled = q[Rows.Task.ID] < 0; r.add_child(tick)
	var t := UI.wrap(UI.label(q[Rows.Task.TEXT], UI.TEXT, UI.DIM if done else UI.BONE), 300.0); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(t)
	var who: Array = ([q[Rows.Task.DONE_BY]] if done else q[Rows.Task.ON]) if _named() else []; var n := UI.label(", ".join(who), UI.NOTE, UI.DIM); n.custom_minimum_size.x = 140; n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; r.add_child(n)
	var far := UI.label("", UI.NOTE, UI.DIM); far.custom_minimum_size.x = 52; far.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; r.add_child(far)
	if q[Rows.Task.AT] != null: hud.live.append(func(): far.text = "%d m" % w.metres(q[Rows.Task.AT])); hud.live.back().call()
	if q[Rows.Task.ID] < 0: return p   # the host has not given it its number yet
	if done: p.modulate.a = 0.7
	else:
		var b := UI.button("Put down" if q[Rows.Task.MINE] else "Take on", take_on.bind(q[Rows.Task.ID], not q[Rows.Task.MINE]), false, UI.NOTE); b.custom_minimum_size.x = 92; r.add_child(b)
		if q[Rows.Task.AT] != null: var f := UI.button("Stop following" if follow == q[Rows.Task.ID] else "Follow", chase.bind(q[Rows.Task.ID]), false, UI.NOTE); f.custom_minimum_size.x = 124; r.add_child(f)
		else: var room := Control.new(); room.custom_minimum_size.x = 124; r.add_child(room)
		r.add_child(UI.signed("rename", "Change", ask.bind(q[Rows.Task.ID]), false, true))
	r.add_child(UI.signed("delete", "Remove", drop.bind(q[Rows.Task.ID]), false, true))
	for b in r.get_children(): if b is Button: b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p
