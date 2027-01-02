extends Feature
## Pins on the map: set with a press on the ground there, changed with a press on them, and followed like the mark of the guide. The host has them, see
## scripts/sim/parts/pins.gd, but what you do to one shows at once.

const C := Data.PINS
const WORDS := {flag = "Flag", star = "Star", warn = "Danger", home = "Home", dig = "Dig", fight = "Fight", drop = "Water", eye = "Look"}   ## what a sign reads as where a pin has no name
const HEAD := 7.0; const STEM := 12.0; const LARGE := 1.4   ## of a pin: how large its head is and how far that stands above the place, in points of the compass. LARGE: so many times that on the map
var rows := []                     ## [id, where, name, sign, own, who set it, is it yours], as the host has them or as you have just changed them
var follow := 0                    ## the pin you are on your way to, or 0
var _asked := 0; var stale := false   ## _asked: number of your last request. stale: the page is made anew once nothing lies on it

func hello(d: Dictionary) -> void: _take(d.get("rows", []))
func on(m: String, d: Variant) -> bool:
	if m != "pins": return false
	if d[1] >= _asked or Net.sim: _take(d[0])   # older than what you did since
	return true
func _take(l: Array) -> void:
	rows = l; stale = true; if row(follow).is_empty(): follow = 0
func row(i: int) -> Array:
	for q: Array in rows: if q[Rows.Pin.ID] == i and i != 0: return q
	return []
static func called(q: Array) -> String: return q[Rows.Pin.NAME] if q[Rows.Pin.NAME] != "" else WORDS.get(q[Rows.Pin.SIGN], "")

# ---------------------------------------------------------------- what you do
func put(i: int, at: Vector2, label_text: String, symbol: String, own: bool) -> void:
	var l := rows.duplicate(true); label_text = Beasts.clean(label_text).left(C.letters).strip_edges(); var q := []; for x: Array in l: if x[Rows.Pin.ID] == i and i != 0: q = x
	if q: q[Rows.Pin.AT] = at; q[Rows.Pin.NAME] = label_text; q[Rows.Pin.SIGN] = symbol; q[Rows.Pin.OWN] = own
	# in the order of `Rows.Pin`
	else: l.append([-1, at, label_text, symbol, own, w.my_stat()[Rows.Crew.NAME], true])   # the host gives it its number
	_send("pin_put", [i, at, label_text, symbol, own], l)
func drop(i: int) -> void: _send("pin_drop", [i], rows.filter(func(q): return q[Rows.Pin.ID] != i))
func _send(act: String, a: Array, l: Array) -> void:
	if Net.sim: Net.send(act, a); return   # answered before this is over
	_take(l); _asked = Net.send(act, a)
func chase(i: int) -> void: follow = 0 if follow == i else i; w.hud.way = "" if follow else w.hud.way; stale = true

func goal() -> Array:
	if follow == 0 or w.hud.way != "" or w.playing(): return []
	var q := row(follow); return [q[Rows.Pin.AT], called(q)] if q else []
func step(_dt: float) -> void:
	if follow and not w.player.dead: var q := row(follow); if q and w.player.p2().distance_to(q[Rows.Pin.AT]) <= C.near: follow = 0; stale = true; Sfx.play("bell3", null, 0.35)
	if stale and not is_instance_valid(w.hud.over): stale = false; if w.hud.win and w.hud.tab == "pins": w.hud.renew()

# ---------------------------------------------------------------- on the map
func tone(q: Array) -> Color: return UI.BONE if q[Rows.Pin.OWN] else UI.AMBER
func map(c: Control, at: Callable) -> void:
	var large: bool = c != w.hud.radar; var z := LARGE if large else 1.0; var half := Vector2(5.5, 5.5) * z; if large: c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for q: Array in rows:
		var o: Vector2 = at.call(q[Rows.Pin.AT]); if not o.is_finite(): continue
		var m := o - Vector2(0, STEM * z); var col := tone(q)
		for k in [[1.6, UI.INK], [0.0, col]]: var r: float = HEAD * z + k[0]; c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.86, r * 0.5), m + Vector2(r * 0.86, r * 0.5), o + Vector2(0, k[0])]), k[1]); c.draw_circle(m, r, k[1], true, -1, true)
		for twice in 2: c.draw_texture_rect(UI.sign_(q[Rows.Pin.SIGN]), Rect2(m - half, half * 2.0), false, UI.INK)   # its lines are thinner than a point here
		if large and q[Rows.Pin.NAME] != "": w.hud.draw_name(c, o + Vector2(0, 8), q[Rows.Pin.NAME], 11, col)
func spots() -> Array:
	return rows.filter(func(q): return q[Rows.Pin.ID] > 0).map(func(q): return [q[Rows.Pin.AT], called(q), ask.bind(q[Rows.Pin.AT], q[Rows.Pin.ID]), Vector2(0, -STEM * LARGE * 0.75)])   # one presses its head and not its foot
func touched(at: Vector2) -> bool: ask(at); return true

# ---------------------------------------------------------------- the plate
## Lies over the window until it is closed: a press beside it, Escape or B. Others may use it for a plate of their own.
func sheet(t: String, wide := 372.0) -> VBoxContainer:
	var hud = w.hud; if is_instance_valid(hud.over): hud.over.queue_free()
	var o := ColorRect.new(); o.color = Color(UI.BONE, 0.28); o.set_anchors_preset(Control.PRESET_FULL_RECT); hud.root.add_child(o); hud.over = o; Sfx.play("open", null, 0.5)
	o.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: hud.lift())
	var mid := CenterContainer.new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); mid.mouse_filter = Control.MOUSE_FILTER_IGNORE; o.add_child(mid)
	var p := UI.Plate.new(Vector4(24, 18, 24, 22), {cut = Vector4(18, 18, 18, 18)}); p.mouse_filter = Control.MOUSE_FILTER_STOP; mid.add_child(p); var v := UI.v(14); v.custom_minimum_size.x = wide; p.add_child(v)
	var h := UI.h(10); v.add_child(h); h.add_child(UI.title(t, UI.TITLE)); h.add_child(UI.gap()); h.add_child(UI.button("✕", hud.lift)); return v
## Asks what a pin there is to be. i: one that is there already.
func ask(at: Vector2, i := 0) -> void:
	var q := row(i); var d := {sign = q[Rows.Pin.SIGN] if q else "flag", own = q[Rows.Pin.OWN] if q else false}; var v := sheet("Pin"); var o: Control = w.hud.over
	var e := UI.edit(q[Rows.Pin.NAME] if q else "", "Name", func(_t): pass, 372.0); e.max_length = C.letters; v.add_child(e)
	var signs := UI.h(6); v.add_child(signs); var of := {}
	for k: String in C.signs: var b := UI.signed(k, WORDS[k], func(): d.sign = k; _mark(of, k), false, true); b.custom_minimum_size = Vector2(41, 38); b.set_meta("what", k); of[k] = b; signs.add_child(b)
	_mark(of, d.sign)
	if (Net.online or d.own) and (q.is_empty() or q[Rows.Pin.MINE]): var whose := UI.h(0); v.add_child(whose); _whose(whose, d)
	var r := UI.h(8); v.add_child(r); var done := func(): put(i, at, e.text, d.sign, d.own); w.hud.lift()
	if q: r.add_child(UI.button("Stop following" if follow == i else "Follow", func(): chase(i); w.hud.lift())); r.add_child(UI.button("Remove", func(): drop(i); w.hud.lift()))
	r.add_child(UI.gap()); r.add_child(UI.button("Save" if q else "Set", done, true))
	o.set_meta("slot", "pin"); UI.answers(e, done, w.hud.lift)
static func _mark(of: Dictionary, k: String) -> void: for i in of: UI.faces(of[i], i == k, 6.0)
func _whose(h: Control, d: Dictionary) -> void:
	for z in h.get_children(): z.queue_free()
	h.add_child(UI.tabs(["Crew", "Only me"], int(d.own), func(i): d.own = i == 1; _whose(h, d)))

# ---------------------------------------------------------------- the page
## Behind the loading cover: a row for every sign, so that all of them are drawn by then.
func rehearse(on_: bool) -> void:
	if on_: _before = rows
	rows = C.signs.map(func(k): return [1, Vector2.ZERO, "Ab", k, false, "", true]) if on_ else _before; stale = false
var _before := []
static func _short(l: Label, wide: float) -> Label: l.custom_minimum_size.x = wide; l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; return l
func page_size() -> Vector2: return Vector2(860, 560)
func draw_page(c: Control) -> void:
	var hud = w.hud; var h := UI.h(8); h.add_child(UI.button("Map", hud.open.bind("map"))); if not Data.apart(w.player.p2().x): h.add_child(UI.button("Pin this place", func(): ask(w.player.p2()), true))   # pins are for the garden
	hud.header(c, "Pins", h); var v := UI.v(8); hud.add_scroll(c, v, Vector2(780, 420))
	if rows.is_empty(): v.add_child(UI.label("Press a place on the map to set one.", UI.NOTE, UI.DIM))
	hud.fill_rows(rows.duplicate(true), func(q: Array):
		var p := UI.card(10); var r := UI.h(12); p.add_child(r); r.add_child(UI.mark(q[Rows.Pin.SIGN], 22.0, tone(q))); var n := UI.label(called(q), UI.TEXT); r.add_child(_short(n, 230.0))
		r.add_child(_short(UI.label(q[Rows.Pin.WHO] if not q[Rows.Pin.MINE] else ("Only me" if q[Rows.Pin.OWN] else ""), UI.NOTE, UI.DIM), 120.0)); r.add_child(UI.gap()); var far := UI.label("", UI.NOTE, UI.DIM); r.add_child(far); hud.live.append(func(): far.text = "%d m" % w.metres(q[Rows.Pin.AT])); hud.live.back().call(); v.add_child(p)
		if q[Rows.Pin.ID] < 0: return   # the host has not given it its number yet
		var b := UI.button("Stop following" if follow == q[Rows.Pin.ID] else "Follow", chase.bind(q[Rows.Pin.ID]), false, UI.NOTE); b.custom_minimum_size.x = 128; r.add_child(b); r.add_child(UI.signed("rename", "Change", ask.bind(q[Rows.Pin.AT], q[Rows.Pin.ID]), false, true)); r.add_child(UI.signed("delete", "Remove", drop.bind(q[Rows.Pin.ID]), false, true)))
