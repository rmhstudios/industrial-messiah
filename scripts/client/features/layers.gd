extends Feature
## What the large map shows of your buildings: a colour for every kind, and switches for what can be put out. The choice is the player's own and kept
## with their profile, see `hidden`.

const PLOT := {make = Color("7b3fc4"), farm = Color("1d6b2c"), power = Color("e0a800"), guard = Color("fffaf0"), stream = Color("1673c9"), track = Color("8a4b1c"), rest = Color("3a2349")}
## [layer, its name, can it be put out]. Drawn from the last to the first, so what is found hardest lies on top.
const ROWS := [["idle", "Idle machines", true], ["guard", "Defences", true], ["power", "Power", false], ["make", "Machines", false], ["farm", "Fields and flocks", false], ["track", "Tracks", true], ["stream", "Streams", true], ["rest", "Other buildings", false], ["names", "Names", true]]
const OF := {Production = "make", Manna = "make", Serpents = "make", Farming = "farm", Power = "power", Defence = "guard"}
static var _kind := {}             ## type -> layer

static func layer(type: String) -> String:
	if not _kind.has(type): var d: Dictionary = Data.BUILDINGS[type]; _kind[type] = "stream" if d.kind in Factory.LOGISTICS else "track" if d.kind in ["track", "stop"] else OF.get(d.cat, "rest")
	return _kind[type]
func shows(k: String) -> bool: return not k in Settings.profile.hidden
func show_(k: String, on_: bool) -> void:
	var l: Array = Settings.profile.hidden.filter(func(q): return q != k); if not on_: l.append(k)
	Settings.profile.hidden = l; Settings.save(); w.hud._redraw_map()

# ---------------------------------------------------------------- on the map
## All that is built, in the place under vehicles and people. P and k as for `on_map`.
func plot(m: Control, P: Callable, k: float) -> void:
	var by := {}; for b: Factory.B in w.fac.all.values(): (by.get_or_add(layer(b.type), []) as Array).append(b)
	Chart.ground(m, P, k)
	for i in range(ROWS.size() - 1, -1, -1):
		var id_: String = ROWS[i][0]; if not by.has(id_) or not shows(id_): continue
		var edge := 1.0 / k if id_ == "guard" else 0.0   # pale ones have a rim, or they were lost on pale rock
		for b: Factory.B in by[id_]:
			var z := Vector2.ONE * maxf((2.4 if edge else 1.0) / k, b.size * 2.0); var c := b.center()
			if edge: m.draw_rect(Rect2(c - z * 0.5, z).grow(edge), UI.BONE)
			m.draw_rect(Rect2(c - z * 0.5, z), PLOT[id_])
	Chart.done(m); if not shows("idle"): return
	for id_: int in w.stuck: var b: Factory.B = w.fac.all.get(id_); if b: _ring(m, P.call(b.center()), maxf(3.0, b.size * k) + 2.0)
	for e: Dictionary in w.ents.view.values(): if e.kind == "harvester" and e.sub not in Data.LENT and w.hud.halted(e): _ring(m, P.call(e.pos), 6.0)
static func _ring(m: Control, c: Vector2, r: float) -> void:
	for q in [[4.0, UI.INK], [2.0, UI.BAD]]: m.draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), q[1], false, q[0])
## Close enough to tell one from another, they say why they stand, and a press leads there. From farther away a press in the base is one on the ground.
func spots() -> Array:
	if not shows("idle") or w.hud.chart.zoom < Chart.ME: return []
	return w.stuck.keys().filter(func(i): return w.fac.all.has(i)).map(func(i): var b: Factory.B = w.fac.all[i]; return [b.center(), "%s: %s" % [b.def.name, w.trouble(b)], w.feature("ledger").lead.bind([i])])

# ---------------------------------------------------------------- beside it
class Swatch extends Control:
	var id_ := ""
	func _init(k: String) -> void: id_ = k; custom_minimum_size = Vector2(14, 14); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(2.5, 2.5, 9, 9)
		if id_ == "idle": draw_rect(r, UI.BAD, false, 2.0); return
		if id_ == "names": draw_string(UI.font("body", 700), Vector2(0, 12), "A", HORIZONTAL_ALIGNMENT_CENTER, 14, 14, UI.BONE); return
		if id_ == "guard": draw_rect(r.grow(1.0), UI.BONE)
		draw_rect(r, PLOT[id_])
func column() -> VBoxContainer:
	var v := UI.v(6)
	for q: Array in ROWS:
		var r := UI.h(9); r.custom_minimum_size = Vector2(230, 28); r.add_child(Swatch.new(q[0])); r.add_child(UI.label(q[1], 14)); r.add_child(UI.gap()); v.add_child(r)
		if not q[2]: continue
		var s: UI.Switch = UI.toggle(shows(q[0]), func(x: bool): show_(q[0], x)); s.set_meta("what", "layer_" + q[0]); r.add_child(s)
		w.hud.live.append(func(): if s.on != shows(q[0]): s.on = shows(q[0]); s.k = float(s.on); s.queue_redraw())   # the garden and the caverns have a window each
	return v
