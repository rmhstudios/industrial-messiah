extends Feature
## What lies in rubble and what a raid broke, see the part `damage`. Keeps what it is told, shows the rubble and marks it on the map,
## lays a card at the side after a raid, and has a page that says what it all costs and leads to each of it.

const Part_ := preload("res://scripts/sim/parts/damage.gd")
const CELL := 8.0                  ## metres of a square of the grid that `near` looks through
const NEAR := 6.0                  ## metres: this close to rubble, the use key mends
const ARRIVE := 5.0                ## metres: this close to what "Show" leads to, the mark goes
const CARD := 12.0                 ## seconds the card after a raid stays
const DEAREST := 4                 ## kinds named on the card
const GROUP := 22.0                ## pixels of the map that one mark stands for
const HURT := 0.98                 ## of its health: what has more needs no mending, see `Sim.repair.mend_around`
var rows := {}                     ## [type, tile, rot] -> its row, see `Sim.ruins`
var mark: Array = []               ## what "Show" leads to: [true, the key of its rubble] or [false, the id of a building]
var card: UI.Plate; var card_t := 0.0; var card_hint: UI.Keys
var _cells := {}                   ## square of the grid -> keys in it
var _rubble: MultiMeshInstance3D; var _dirty := false
var _ver := 0; var _marks := []; var _marks_of := []   ## marks of the map, and the change and zoom they were made of
var _sig := ""; var _look := 0.0; var _real := {}; var _low := {}; var _low_of := []   ## the groups of rubble, and the change and covenant they were made of

func _ready() -> void:
	var mesh: Mesh = Mats.model("rubble")[0].mesh; _rubble = Mats.multi(mesh, 64, false); _rubble.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(_rubble)
	card = UI.Plate.new(Vector4(20, 9, 18, 11), {cut = Vector4(12, 0, 0, 12), bar = UI.BAD, bar_w = 7.0}); w.hud.anchor(card, 1, 0, Vector2(-10, 0), Vector2.ZERO); card.visible = false; _still(card)

# ---------------------------------------------------------------- what is told
func hello(d: Dictionary) -> void: if d.has("ruins"): take(Part_.opened(d.ruins))
func on(m: String, d: Variant) -> bool:
	match m:
		"ruins": take(Part_.opened(d))
		"damage": _report(d[0], d[1])
		_: return false
	return true
## [rows that are new, keys that are gone].
func take(x: Array) -> void:
	for k: Array in x[1]: _drop(k)
	for r: Array in x[0]:
		var k := [r[0], r[1], r[2]]; _drop(k); rows[k] = r; var c := _cell(r[5])
		if not _cells.has(c): _cells[c] = []
		_cells[c].append(k)
	_ver += 1; _dirty = true
func _drop(k: Array) -> void:
	if not rows.has(k): return
	var c := _cell(rows[k][5]); _cells[c].erase(k); if _cells[c].is_empty(): _cells.erase(c)
	rows.erase(k)
static func _cell(p: Vector2) -> Vector2i: return Vector2i((p / CELL).floor())
## Is rubble within `far` of p? Asked every frame.
func near(p: Vector2, far := NEAR) -> bool:
	var c := _cell(p); var n := ceili(far / CELL)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			for k: Array in _cells.get(c + Vector2i(x, y), []): if (rows[k][5] as Vector2).distance_squared_to(p) < far * far: return true
	return false

# ---------------------------------------------------------------- the rubble
func _show() -> void:
	var m := _rubble.multimesh; var n := rows.size(); if n > m.instance_count: m.instance_count = nearest_po2(n)
	var i := 0
	for r: Array in rows.values():
		var t: Vector2i = r[1]; var k := float(Data.BUILDINGS[r[0]].get("size", 1)); m.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (t.x * 7 + t.y * 13) * 2.1).scaled(Vector3(k, sqrt(k), k)), w.terrain.at(r[5]))); i += 1
	m.visible_instance_count = n
func warm(stand: Node3D) -> void: var m := Mats.multi(_rubble.multimesh.mesh, 1, false); m.multimesh.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.01), Vector3.ZERO)); m.multimesh.visible_instance_count = 1; stand.add_child(m)

func step(dt: float) -> void:
	if _dirty: _dirty = false; _show()
	if mark: _arrive()
	_card(dt)
	_look -= dt
	if _look <= 0.0 and _shown(): _look = 1.0; if _key() != _sig: w.hud.renew()

# ---------------------------------------------------------------- what is broken, and what it costs
func hurt(b: Factory.B) -> bool: return b.hp < b.maxhp * HURT
static func worth(c: Dictionary) -> float:
	var v := 0.0; for k in c: v += c[k] * Data.ITEMS[k].value
	return v
static func _add(to: Dictionary, c: Dictionary) -> void: for k in c: to[k] = to.get(k, 0) + c[k]
## One entry for each kind, the dearest first: {type, rubble, n, cost, ids: keys of rubble or ids of buildings, at: their places}.
func groups() -> Array:
	if _low_of != [_ver, w.covenant, w.kept()]:   # thousands of rows are priced only when they change
		_low = {}; _low_of = [_ver, w.covenant, w.kept() * w.gift("thrift")]; for k: Array in rows: var r: Array = rows[k]; _into(_low, r[0], true, k, r[5], SimRepair.mend_cost(r, w.covenant, w.kept() * w.gift("thrift")))
	var by := {}; for b: Factory.B in w.fac.all.values(): if hurt(b): _into(by, b.type, false, b.id, b.center(), SimRepair.hurt_cost(b, w.covenant, w.kept() * w.gift("thrift")))
	var l := _low.values() + by.values(); l.sort_custom(func(a, b): return worth(a.cost) > worth(b.cost) if a.rubble == b.rubble else a.rubble); return l
static func _into(by: Dictionary, type: String, rubble: bool, bid: Variant, at: Vector2, c: Dictionary) -> void:
	var g: Dictionary = by.get_or_add(type, {type = type, rubble = rubble, n = 0, cost = {}, ids = [], at = PackedVector2Array()})
	g.n += 1; _add(g.cost, c); g.ids.append(bid); g.at.append(at)
static func total(l: Array) -> Dictionary:
	var c := {}; for g: Dictionary in l: _add(c, g.cost)
	return c
## Which of a group is nearest: [index, metres].
func nearest(g: Dictionary) -> Array:
	var p := w.player.p2(); var best := 0; var d := INF
	for i in g.at.size(): var q: float = (g.at[i] as Vector2).distance_squared_to(p); if q < d: d = q; best = i
	return [best, sqrt(d)]

# ---------------------------------------------------------------- the way there
func lead(g: Dictionary) -> void: var i: int = nearest(g)[0]; mark = [g.rubble, g.ids[i]]; w.hud.close()
## Where the mark stands: [place, name, size in metres], or nothing once it stands again.
func _target() -> Array:
	if mark.is_empty(): return []
	if mark[0]:
		var r: Array = rows.get(mark[1], []); if r.is_empty(): return []
		return [r[5], Data.BUILDINGS[r[0]].name, float(Data.BUILDINGS[r[0]].get("size", 1)) * Data.TILE]
	var b: Factory.B = w.fac.all.get(mark[1]); if b == null or not hurt(b): return []
	return [b.center(), b.def.name, b.size * Data.TILE]
func _arrive() -> void:
	var t := _target(); if t.is_empty() or (t[0] as Vector2).distance_to(w.player.p2()) < maxf(ARRIVE, t[2] * 0.5 + 2.0): mark = []
func goal() -> Array: var t := _target(); return [t[0], t[1]] if t else []

# ---------------------------------------------------------------- the card after a raid
static func _still(c: Control) -> void: c.mouse_filter = Control.MOUSE_FILTER_IGNORE; for q in c.get_children(): if q is Control: _still(q)
static func _chips(cost: Dictionary, have: Dictionary, wide: float, size := UI.NOTE) -> HFlowContainer:
	var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 10); f.add_theme_constant_override("v_separation", 2); f.custom_minimum_size.x = wide
	for k in cost: var q := UI.h(4); q.add_child(UI.Chip.make(k, size)); q.add_child(UI.label(Hues.lack(UI.short(cost[k]), have.get(k, 0) < cost[k]), size, UI.BONE if have.get(k, 0) >= cost[k] else UI.BAD)); f.add_child(q)
	return f
## The key that opens the report, where it has one for the device in hand. Else the map says it.
func _hint_text() -> String:
	var row: Array = Pad.EXTRA.get("damage", [])
	return "{damage} Damage report" if row and (not Pad.on or row[1] != "") else "{map} It is on the map"
## lost: type -> how many, bill: what raising them costs.
func _report(lost: Dictionary, bill: Dictionary) -> void:
	for q in card.get_children(): card.remove_child(q); q.queue_free()
	var v := UI.v(5); card.add_child(v); v.add_child(UI.label("Broken", UI.TEXT, UI.BAD, "body", 700))
	var kinds := lost.keys(); kinds.sort_custom(func(a, b): return lost[a] * worth(Data.cost_in(a, w.covenant)) > lost[b] * worth(Data.cost_in(b, w.covenant)))
	var r := UI.h(10); v.add_child(r)
	for t: String in kinds.slice(0, DEAREST): var q := UI.h(3); q.add_child(UI.icon(t, 30)); var l := UI.label("×%d" % lost[t], UI.NOTE, UI.BONE, "num", 600); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; q.add_child(l); r.add_child(q)
	var more := 0; for t: String in kinds.slice(DEAREST): more += lost[t]
	if more: v.add_child(UI.label("and %d %s" % [more, "other" if more == 1 else "others"], UI.NOTE, UI.DIM))
	if bill: v.add_child(_chips(bill, w.stock(), 236.0))
	card_hint = UI.Keys.make(_hint_text(), UI.NOTE); v.add_child(card_hint); _still(card)
	card_t = CARD; card.visible = true; card.reset_size(); card.modulate.a = 0.0; card.create_tween().tween_property(card, "modulate:a", 1.0, 0.3)
## It hangs under what stands in the right hand corner, and never lies on the keys at the bottom. Its time runs only while it is seen.
func _card(dt: float) -> void:
	if not card.visible: return
	if w.hud.main.visible: card_t -= dt
	if card_t <= 0.0: card.visible = false; return
	var says := _hint_text(); if card_hint.text != says: card_hint.text = says
	var y: float = w.hud.right.position.y + w.hud.right.size.y + 10.0; var low: float = (w.hud.hint_box.position.y if w.hud.hint_box.visible else w.hud.main.size.y) - 8.0
	card.position.y = maxf(8.0, minf(y, low - card.size.y))

# ---------------------------------------------------------------- the map
static func _cross(m: Control, r: float) -> void:
	for q in [[5.0, UI.INK], [2.4, UI.BAD]]:
		for d: Vector2 in [Vector2(r, r), Vector2(r, -r)]: m.draw_line(-d, d, q[1], q[0], true)
## One mark for all that lie within GROUP pixels: [place, how many]. k: how long a metre is on the map.
func grouped(k: float) -> Array:
	if _marks_of == [_ver, k]: return _marks
	var by := {}
	for r: Array in rows.values():
		var p: Vector2 = r[5]; var c := Vector2i((p * k / GROUP).floor())
		var g: Array = by.get_or_add(c, [Vector2.ZERO, 0]); g[0] += p; g[1] += 1
	_marks = by.values().map(func(g): return [g[0] / g[1], g[1]]); _marks_of = [_ver, k]; return _marks
func on_map(m: Control, to_map: Callable, k: float) -> void:
	if rows.is_empty(): return
	var fo := UI.font("body", 700)
	for g: Array in grouped(k):
		m.draw_set_transform(to_map.call(g[0])); _cross(m, 5.0)
		if g[1] > 1: m.draw_string_outline(fo, Vector2(6, 9), str(g[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.NOTE, 4, Color(UI.INK, 0.9)); m.draw_string(fo, Vector2(6, 9), str(g[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.NOTE, UI.BONE)
	Chart.done(m)
func _count_broken() -> int:
	var n := rows.size(); for b: Factory.B in w.fac.all.values(): n += int(hurt(b))
	return n
## Its row stands in the head of the map, beside "Charters": the legend beside the map is full to the bottom.
func map_side(v: VBoxContainer) -> void:
	var head: HBoxContainer = UI.band(v.get_parent().get_parent()); var r := UI.h(8); head.add_child(r); head.move_child(r, head.get_child_count() - 3)
	var dot := Control.new(); dot.custom_minimum_size = Vector2(12, 12); dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER; dot.draw.connect(func(): dot.draw_set_transform(dot.size * 0.5); _cross(dot, 4.0)); r.add_child(dot)
	var b := UI.button("", func(): w.hud.open("damage")); b.set_meta("what", "damage"); r.add_child(b)
	var f := func(): var n := _count_broken(); r.visible = n > 0; b.text = "Damage %d" % n
	f.call(); w.hud.live.append(f)

# ---------------------------------------------------------------- the page
func command(a: String) -> bool:
	if a != "damage": return false
	w.hud.toggle("damage"); return true
func page_size() -> Vector2: return Vector2(880, 600)
func _shown() -> bool: return w.hud != null and w.hud.win != null and w.hud.tab == "damage"
## Changes when the page has to be made anew: what is broken, what it costs and what of it the stores cannot pay.
func _key() -> String:
	var l := groups(); var all := total(l)
	return "%s%s" % [l.map(func(g): return [g.type, g.rubble, g.n, g.cost]), all.keys().filter(func(k): return w.have(k) < all[k])]
func rehearse(on_: bool) -> void:
	if on_: _real = rows.duplicate(); rows[["wall", Vector2i.ZERO, 0]] = ["wall", Vector2i.ZERO, 0, "", "", Vector2.ZERO]
	else: rows = _real; _sig = ""; _low_of = []
func draw_page(c: Control) -> void:
	w.hud.header(c, "Damage"); var l := groups(); _sig = _key()
	if l.is_empty(): c.add_child(UI.label("Nothing is broken", UI.TEXT, UI.DIM)); return
	var top := UI.h(14); c.add_child(top); var t := UI.label("All of it", UI.NOTE, UI.STAMP, "body", 700); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(t); var all := _chips(total(l), w.stock(), 700.0, 16); all.name = "Total"; top.add_child(all)
	var list := UI.v(4); w.hud.add_scroll(c, list, Vector2(800, 420))
	var head := [null]
	w.hud.fill_rows(l, func(g: Dictionary):
		if head[0] != g.rubble: head[0] = g.rubble; list.add_child(UI.label("Rubble" if g.rubble else "Damaged", UI.NOTE, UI.DIM, "body", 700))
		list.add_child(_row(g)))
func _row(g: Dictionary) -> PanelContainer:
	var p := UI.card(6); var r := UI.h(12); p.add_child(r); r.add_child(UI.icon(g.type, 40))
	var n := UI.label("%d × %s" % [g.n, Data.BUILDINGS[g.type].name], UI.NOTE); n.custom_minimum_size.x = 230; n.clip_text = true; n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(n)
	var f := _chips(g.cost, w.stock(), 340.0); f.size_flags_vertical = Control.SIZE_SHRINK_CENTER; f.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(f)
	var d := UI.label("", UI.NOTE, UI.DIM, "num", 600); d.custom_minimum_size.x = 60; d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(d)
	var b := UI.button("Show", lead.bind(g), false, UI.NOTE); b.set_meta("what", "show_%s%s" % [g.type, "" if g.rubble else "_hurt"]); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
	var live_ := func(): d.text = "%d m" % nearest(g)[1]
	live_.call(); w.hud.live.append(live_); return p
