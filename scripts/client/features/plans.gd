extends Feature
## Tablets that are laid as a plan, see the part `plans`: the pieces still to come hang as light in the world, and the plans stand on top of the page
## of the tablets. Nothing here is asked of the host but what a button says.

const Tablets := preload("res://scripts/client/features/tablets.gd")
const Plans := preload("res://scripts/sim/parts/plans.gd")
## Fainter than the tablet in your hand.
static func open_light() -> Color: return Color(Tablets.can().darkened(0.45), 1.0)
static func shut_light() -> Color: return Color(Tablets.taken().darkened(0.2), 1.6)
const BUDGET := 1500                                                     ## µs a frame for pieces that are new in the light
## {id, name, by, at: corner, rows, open: row -> still to come, had, first, hold, shut: row -> no room, floors: tile -> one of its floors lies there,
## level: the height of its floor, seen: rows already hung, stale: the light is to be sent, gone: given up here, g: Ghosts, price: [type, tier] -> pieces}
var list: Array = []
var _drawn: Array = []   ## what the page showed last, see `_seen`

func hello(d: Dictionary) -> void: for p in d.get("plans", []): _add(p)
func on(m: String, d: Variant) -> bool:
	match m:
		"plan": _add(d); _redraw()
		"plan_did": var q := find(d[0]); if q: _built(q, d[1])
		"plans": _hear(d)
		_: return false
	return true
func find(job: int) -> Dictionary:
	for q in list: if q.id == job: return q
	return {}
## [id, name, by, corner, packed rows, raw size, left, had, first, hold, shut]
func _add(d: Array) -> void:
	var t: Dictionary = Pattern.unpack((d[4] as PackedByteArray).decompress(mini(d[5], Data.TABLET.raw), FileAccess.COMPRESSION_DEFLATE), true)[0]; if t.is_empty(): return
	_drop_light(find(d[0]))
	var q := {id = d[0], name = d[1], by = d[2], at = d[3], rows = t.rows, open = {}, had = d[7], first = d[8], hold = d[9], shut = {}, floors = {}, level = 0.0, seen = 0, stale = false, gone = false, price = {}}
	for i in d[6]: q.open[i] = true
	for i in d[10]: q.shut[i] = true
	for r in q.rows: if Pattern.layer(r[0]) == 0: q.floors[Vector2i(r[1], r[2])] = true
	if q.floors: q.level = w.fac.level_for("floor", q.at + (q.floors.keys()[0] as Vector2i), 0)
	q.g = Tablets.Ghosts.new(); q.g.setup({name = "", size = t.size, rows = q.rows}, w.feature("tablets").mat, w.builds); q.g.position = Vector3(q.at.x, 0, q.at.y) * Data.TILE; add_child(q.g); list.append(q)
func _drop_light(q: Dictionary) -> void:
	if q: q.g.queue_free(); list.erase(q)
func _built(q: Dictionary, i: int) -> void:
	if not q.open.erase(i): return
	q.g.hide_piece(i); q.shut.erase(i); q.price = {}; q.stale = true; var r: Array = q.rows[i]
	if Pattern.layer(r[0]) != 0: return
	var y: float = w.fac.level_at(q.at + Vector2i(r[1], r[2])); if not is_nan(y) and absf(y - q.level) > 0.01: q.level = y; q.seen = 0   # it lies a little higher than was thought
## [[id, what is left, first, hold, which have no room], ...] in their order. One that is missing is done or given up.
func _hear(d: Array) -> void:
	var now: Array = []
	for row in d:
		var q := find(row[0]); if q.is_empty(): continue
		var open := {}; for i in row[1]: open[i] = true
		for i in q.open.keys(): if not open.has(i): _built(q, i)
		var shut := {}; for i in row[4]: shut[i] = true
		var turned: Array = q.shut.keys().filter(func(i): return not shut.has(i)) + shut.keys().filter(func(i): return not q.shut.has(i))
		q.shut = shut; for i in turned: if i < q.seen and q.open.has(i): _show(q, i); q.stale = true
		q.first = row[2]; q.hold = row[3]; q.gone = false; q.g.visible = true; now.append(q)
	for q in list.duplicate(): if not q in now: _drop_light(q)
	list = now
	if _seen() != _drawn: _redraw()
func _show(q: Dictionary, i: int) -> void:
	var r: Array = q.rows[i]; var t: Vector2i = q.at + Vector2i(r[1], r[2]); var room := Pattern.layer(r[0]) >= 0; var there: bool = not q.floors.is_empty() if room else q.floors.has(Vector2i(r[1], r[2]))
	q.g.put(i, (q.level if there else (w.fac.level_for(r[0], t, r[3]) if room else w.builds.base_y(r[0], t))) + 0.03, shut_light() if q.shut.has(i) else open_light())
## A large plan takes a few frames to hang. After that this has nothing to do.
func step(_dt: float) -> void:
	var t := 0
	for q: Dictionary in list:
		if q.seen < q.rows.size():
			if t == 0: t = Time.get_ticks_usec()
			while q.seen < q.rows.size() and Time.get_ticks_usec() - t < BUDGET:
				if q.open.has(q.seen): _show(q, q.seen)
				q.seen += 1
			q.stale = true
		if q.stale: q.stale = false; q.g.send()
func _hues() -> void: for q: Dictionary in list: q.seen = 0
func warm(stand: Node3D) -> void:
	var g := Tablets.Ghosts.new(); g.setup({name = "", size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]}, w.feature("tablets").mat, w.builds); g.put(0, 0.0, shut_light()); g.send(); stand.add_child(g)

# ---------------------------------------------------------------- on the page of the tablets
func shown() -> Array: return list.filter(func(q): return not q.gone)
func _seen() -> Array: return shown().map(func(q): return [q.id, q.first, q.hold, _kinds(q)])
func _redraw() -> void: w.feature("tablets")._redraw()
## What can go first: what still has a piece to come, see the part.
func _kinds(q: Dictionary) -> Array:
	var r := Plans.kinds({rows = q.rows, left = q.open.keys()}); r.sort(); return r
## What the rest of it needs that the stores do not hold.
func lacking(q: Dictionary) -> Dictionary:
	if w.gratis: return {}
	if q.price.is_empty():
		for i: int in q.open:
			var r: Array = q.rows[i]; var k := [r[0], Pattern.learnt(r[0], Pattern.tier(r), w.st.techs)]; q.price[k] = q.price.get(k, 0) + 1
	var need := {}; for k in q.price: var c: Dictionary = w.feature("tablets")._price(k[0], k[1]); for item in c: need[item] = need.get(item, 0) + c[item] * q.price[k]
	var short := {}; for item in need: var n: int = need[item] - w.have(item); if n > 0: short[item] = n
	return short
func section(into: VBoxContainer) -> void:
	_drawn = _seen(); var all := shown(); if all.is_empty(): return
	into.add_child(UI.caps("Plans", UI.TEXT, UI.AMBER))
	for q: Dictionary in all: into.add_child(_card(q, q == all[0]))
func _card(q: Dictionary, top: bool) -> Control:
	var job: int = q.id; var p := UI.card(12); var v := UI.v(8); p.add_child(v); var r := UI.h(12); v.add_child(r)
	var name_ := UI.label(q.name, UI.LEAD, UI.BONE, "body", 600); name_.custom_minimum_size.x = 150; name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL; name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; name_.clip_text = true; r.add_child(name_)
	var by := UI.label(q.by, UI.NOTE, UI.EYES_PEN); by.custom_minimum_size.x = 80; by.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; by.clip_text = true; r.add_child(by)
	var count := UI.label("", UI.NOTE, UI.DIM, "num"); count.custom_minimum_size.x = 92; count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; r.add_child(count)
	var bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(140, 10), UI.SPICE); r.add_child(bar)
	bar.value = float(q.had - q.open.size()) / maxi(q.had, 1); bar.shown = bar.value; bar.m.set_shader_parameter("value", bar.value)   # not from full each time the page is built anew
	var kinds := _kinds(q); var first := UI.choice(["Nothing first"] + kinds.map(func(k): return "%s first" % k), kinds.find(q.first) + 1, func(i): _first(job, "" if i == 0 else kinds[i - 1]), 170); first.set_meta("what", "plan %d first" % job); r.add_child(first)
	var up := _button("Move up", func(): _up(job), "plan %d up" % job); up.disabled = top; r.add_child(up)
	var hold := _button("Go on" if q.hold else "Hold", func(): _hold(job), "plan %d hold" % job); hold.custom_minimum_size.x = 70; r.add_child(hold)
	var drop := _button("Give up", func(): pass, "plan %d drop" % job); drop.pressed.connect(_drop.bind(job, drop)); r.add_child(drop)
	var short := UI.h(10); v.add_child(short); var had := {a = null}
	var live := func() -> void:
		var done: int = q.had - q.open.size(); count.text = "%d of %d" % [done, q.had]; bar.value = float(done) / maxi(q.had, 1)
		var s := lacking(q); if s == had.a: return
		had.a = s; for c in short.get_children(): c.queue_free()
		short.visible = not s.is_empty(); if s: short.add_child(UI.cost(s, {}))
	live.call(); w.hud.live.append(live); return p
func _button(t: String, f: Callable, what: String) -> Button: var b := UI.button(t, f, false, UI.NOTE); b.set_meta("what", what); return b
## Each shows at once. The host's word on the plans corrects it.
func _up(job: int) -> void:
	var q := find(job); var i := list.find(q); if i > 0: list.remove_at(i); list.insert(i - 1, q)
	Net.send("plan_up", [job]); _redraw()
func _hold(job: int) -> void:
	var q := find(job); if q.is_empty(): return
	q.hold = not q.hold; Net.send("plan_hold", [job, q.hold]); _redraw()
func _first(job: int, kind: String) -> void:
	var q := find(job); if q.is_empty(): return
	q.first = kind; Net.send("plan_first", [job, kind]); _redraw()
func _drop(job: int, b: Button) -> void:
	if not UI.sure(b, "Give up?"): return
	var q := find(job); if q.is_empty(): return
	q.gone = true; q.g.visible = false; Net.send("plan_drop", [job]); _redraw()
