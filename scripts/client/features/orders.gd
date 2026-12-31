extends Feature
## Every harvester on one page: which field and which pad each of them keeps to, and which fields are closed. The rules are in
## scripts/sim/parts/orders.gd.

const ANY := [-1, 0]
const WAYS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
var shut := []; var of := {}   ## as in the part
var _asked := 0                ## the last request of ours. Until the host has handled it, what we chose stands
var _key := []; var _lists: Array[OptionButton] = []

func state(d: Dictionary) -> void:
	if Net.sim or w.my_stat()[7] >= _asked: shut = d.get("shut", []).duplicate(); of = d.get("of", {}).duplicate(true)
	if w.hud.win and w.hud.tab == "orders" and _now() != _key and not _open(): w.hud.renew()
func _open() -> bool: return _lists.any(func(o): return is_instance_valid(o) and o.get_popup().visible)

# ---------------------------------------------------------------- what there is
func fleet() -> Array: var l := w.ents.view.values().filter(func(e): return e.kind == "harvester" and e.sub not in Data.LENT); l.sort_custom(func(a, b): return [a.sub != "", a.id] < [b.sub != "", b.id]); return l
func pads() -> Array: var l := w.fac.of("pad").filter(func(b): return b.id < Guess.TEMP); l.sort_custom(func(a, b): return a.id < b.id); return l
func fields() -> Array: return range(Data.ERGS.size()).filter(func(i): return w.st.claims[i] and w.spice.bears(i))
func _now() -> Array: return [fleet().map(func(e): return e.id), pads().map(func(b): return b.id), fields(), w.st.techs.has("autopilot")]
func row(e: Dictionary) -> Array: return of.get(e.id, ANY)
## Why this one stands still, if an order is the reason.
func halts(e: Dictionary) -> String:
	if not e.auto: return ""
	if e.state == "wait": return "No room on its pad" if row(e)[1] else ""
	return Orders.halt(row(e)[0], shut, fields()) if e.state == "idle" and e.x <= 0.0 else ""
## In the order in which they were built, and where to look for it from the cottage.
func pad_name(b: Factory.B) -> String:
	var n := "Pad %d" % (pads().find(b) + 1); var home: Factory.B = w.fac.home(); if home == null: return n
	var d := b.center() - home.center(); return "%s, %d m %s" % [n, d.length(), WAYS[posmod(roundi(d.angle() / (PI / 4.0)), 8)]]
func on_map(m: Control, to_map: Callable, _k: float) -> void:
	var l := pads(); if l.size() > 1: for i in l.size(): w.hud._name(m, to_map.call(l[i].center()) + Vector2(0, -9), str(i + 1), 12, UI.BONE)

# ---------------------------------------------------------------- what is chosen
func _tell(e: Dictionary, field: int, pad: int) -> void: of[e.id] = [field, pad]; _asked = Net.send("order", [e.id, field, pad])
func _close(field: int, open_: bool) -> void:
	if open_: shut.erase(field)
	elif not field in shut: shut.append(field)
	_asked = Net.send("shut", [field, not open_])

# ---------------------------------------------------------------- the page
func draw_page(c: Control) -> void:
	w.hud._head(c, "Harvesters", UI.button("Map", w.hud.open.bind("map"))); _key = _now(); _lists.clear(); var v := UI.v(8); w.hud._scroll(c, v, Vector2(976, 520))
	if not w.st.techs.has("autopilot"): v.add_child(UI.label("Only an autopilot keeps to orders. Research it from rank %d on." % Data.TECHS.autopilot.level, 15, UI.DIM))
	v.add_child(UI.caps("Open fields", 15)); var g := UI.grid(3, 8); v.add_child(g); for i: int in fields(): g.add_child(_field(i))
	v.add_child(UI.gap()); var l := fleet(); if l.is_empty(): v.add_child(UI.label("Buy a harvester at the %s." % Data.BUILDINGS.garage.name, 15, UI.DIM))
	w.hud._rows(range(l.size()), func(i): v.add_child(_card(l[i], i + 1)))
func _field(i: int) -> Control:
	var p := UI.card(8); p.custom_minimum_size.x = 306; var r := UI.h(12); p.add_child(r); r.add_child(UI.label(Data.ERGS[i].name, 15)); r.add_child(UI.gap()); var t: UI.Switch = UI.toggle(not i in shut, func(on): _close(i, on)); t.set_meta("what", "field%d" % i); r.add_child(t)
	w.hud.live.append(func(): var on := not i in shut; if t.on != on: t.on = on; t.k = float(on); t.queue_redraw()); return p
func _card(e: Dictionary, n: int) -> Control:
	var big: bool = Data.GIANTS.has(e.sub); var p := UI.card(12); var r := UI.h(14); p.add_child(r); var ring := UI.Ring.new(40); ring.color = UI.SPICE; r.add_child(ring); var t := UI.v(0); t.custom_minimum_size.x = 300; r.add_child(t)
	t.add_child(UI.label(Data.GIANTS[e.sub].name if big else "Harvester %d" % n, 16, UI.BONE, "body", 600)); var say := UI.label("", 13, UI.DIM); t.add_child(say); r.add_child(UI.gap())
	var fs := fields(); _list(r, "of%d" % e.id, ["Any field"] + fs.map(func(i): return Data.ERGS[i].name), [-1] + fs, func(): return row(e)[0], func(x): _tell(e, x, row(e)[1]), 220.0)
	if big: var none := Control.new(); none.custom_minimum_size.x = 230; r.add_child(none)   # so that the fields stand under each other
	else: var ps := pads(); _list(r, "at%d" % e.id, ["Any pad"] + ps.map(pad_name), [0] + ps.map(func(b): return b.id), func(): return row(e)[1], func(x): _tell(e, row(e)[0], x), 230.0)
	var f := func(): var cap: float = w.hud._harv(e).cap; ring.value = e.hopper / cap; ring.text = "%d" % (100.0 * e.hopper / cap); say.text = "%s, %d m away" % [_does(e), e.pos.distance_to(w.player.p2())]
	f.call(); w.hud.live.append(f); return p
## A choice that follows what others choose, but never while its list is open.
func _list(r: Control, what: String, names: Array, ids: Array, now: Callable, put: Callable, wide: float) -> void:
	var o := UI.choice(names, maxi(0, ids.find(now.call())), func(i): put.call(ids[i]), wide); o.set_meta("what", what); o.clip_text = true; o.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(o); _lists.append(o)
	w.hud.live.append(func(): var i := maxi(0, ids.find(now.call())); if o.selected != i and not o.get_popup().visible: o.select(i))
func _does(e: Dictionary) -> String:
	if w.feature("wrath").chained.has(e.id): return "In chains"
	for q in w.st.players: if q[0] == e.driver: return q[1]
	if e.auto: var why: String = w.hud._halt(e); return why if why else "On autopilot"
	return "On its way" if e.state in ["away", "out"] else "Stands still"
