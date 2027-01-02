extends Feature
## Every harvester on one page: which field and which pad each of them keeps to, and which fields are closed. The rules are in
## scripts/sim/parts/orders.gd.

const ANY := [-1, 0]
const DOES := {dig = "Digs", unload = "Unloads", away = "Hides", wait = "Waits", idle = "Waits"}   ## what an autopilot is at, by its state. Any other: it drives
const WAYS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
var shut := []; var of := {}   ## as in the part
var _asked := 0                ## the last request of ours. Until the host has handled it, what we chose stands
const WAIT := 2.0              ## seconds until the host must have switched an autopilot
var _flips := {}               ## id -> [what we switched its autopilot to, seconds left in which that stands]
var _key := []; var _lists: Array[OptionButton] = []

func state(d: Dictionary) -> void:
	if Net.sim or w.my_stat()[Rows.Crew.SEQ] >= _asked: shut = d.get("shut", []).duplicate(); of = d.get("of", {}).duplicate(true)
	if w.hud.win and w.hud.tab == "orders" and _now() != _key and not _open(): w.hud.renew()
func step(dt: float) -> void: for k: int in _flips.keys(): _flips[k][1] -= dt; if _flips[k][1] <= 0.0 or not w.ents.view.has(k) or w.ents.view[k].auto == _flips[k][0]: _flips.erase(k)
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
	if e.state == "wait": return "No room on its pad" if row(e)[1] and not w.fac.rested.has(row(e)[1]) else ""   # switched off it does not bind, see Orders.pad
	return Orders.halt(row(e)[0], shut, fields()) if e.state == "idle" and e.x <= 0.0 else ""
## In the order in which they were built, and where to look for it from the cottage.
func pad_name(b: Factory.B) -> String:
	var n := "Pad %d" % (pads().find(b) + 1); var home: Factory.B = w.fac.home(); if home == null: return n
	var d := b.center() - home.center(); return "%s, %d m %s" % [n, d.length(), WAYS[posmod(roundi(d.angle() / (PI / 4.0)), 8)]]
func on_map(m: Control, to_map: Callable, _k: float) -> void:
	var l := pads(); if l.size() > 1: for i in l.size(): w.hud.draw_name(m, to_map.call(l[i].center()) + Vector2(0, -9), str(i + 1), 12, UI.BONE)

# ---------------------------------------------------------------- what is chosen
func _tell(e: Dictionary, field: int, pad: int) -> void: of[e.id] = [field, pad]; _asked = Net.send("order", [e.id, field, pad])
func _close(field: int, open_: bool) -> void:
	if open_: shut.erase(field)
	elif not field in shut: shut.append(field)
	_asked = Net.send("shut", [field, not open_])
## Is it on autopilot, as far as we know or have just asked for?
func auto(e: Dictionary) -> bool: return _flips[e.id][0] if _flips.has(e.id) else e.auto
func _pilot(e: Dictionary, auto_on: bool) -> void: if _free(e): _flips[e.id] = [auto_on, WAIT]; Net.send("pilot", [e.id, auto_on])
func _free(e: Dictionary) -> bool: return e.state != "out" and (e.driver == 0 or e.id == w.player.vehicle)
## Those that "All on autopilot" would send off, see Orders._pilots.
func _waiting() -> Array: return fleet().filter(func(e): return not auto(e) and e.driver == 0 and e.state != "out" and not w.ents.pulls(e.id))
func _pilots() -> void:
	for e in _waiting(): _flips[e.id] = [true, WAIT]
	Net.send("pilots", [])

# ---------------------------------------------------------------- the page
func draw_page(c: Control) -> void:
	var top := UI.h(8); if w.st.techs.has("autopilot") and fleet(): var all := UI.button("All on autopilot", _pilots); top.add_child(all); w.hud.live.append(func(): all.disabled = _waiting().is_empty()); w.hud.live.back().call()
	top.add_child(UI.button("Map", w.hud.open.bind("map"))); w.hud.header(c, "Harvesters", top); _key = _now(); _lists.clear(); var v := UI.v(8); w.hud.add_scroll(c, v, Vector2(976, 520))
	if not w.st.techs.has("autopilot"): v.add_child(UI.label("Only an autopilot keeps to orders. Research it from rank %d on." % Data.TECHS.autopilot.level, UI.NOTE, UI.DIM))
	v.add_child(UI.caps("Open fields", UI.TEXT)); var g := UI.grid(3, 8); v.add_child(g); for i: int in fields(): g.add_child(_field(i))
	v.add_child(UI.gap()); var l := fleet(); if l.is_empty(): v.add_child(UI.label("Buy a harvester at the %s." % Data.BUILDINGS.garage.name, UI.NOTE, UI.DIM))
	w.hud.fill_rows(range(l.size()), func(i): v.add_child(_card(l[i], i + 1)))
func _field(i: int) -> Control:
	var p := UI.card(8); p.custom_minimum_size.x = 306; var r := UI.h(12); p.add_child(r); r.add_child(UI.label(Data.ERGS[i].name, UI.NOTE)); r.add_child(UI.gap()); var t: UI.Switch = UI.toggle(not i in shut, func(open): _close(i, open)); t.set_meta("what", "field%d" % i); r.add_child(t)
	w.hud.live.append(func(): var open := not i in shut; if t.on != open: t.on = open; t.k = float(open); t.queue_redraw()); return p
func _card(e: Dictionary, n: int) -> Control:
	var big: bool = Data.GIANTS.has(e.sub); var p := UI.card(12); var r := UI.h(14); p.add_child(r); var ring := UI.Ring.new(40); ring.color = UI.SPICE; r.add_child(ring); var t := UI.v(0); t.custom_minimum_size.x = 230; r.add_child(t)
	t.add_child(UI.label(Data.GIANTS[e.sub].name if big else "Harvester %d" % n, UI.TEXT, UI.BONE, "body", 600)); var say := UI.label("", UI.NOTE, UI.DIM); t.add_child(say); r.add_child(UI.gap())
	if w.st.techs.has("autopilot"):
		r.add_child(UI.label("Autopilot", UI.NOTE, UI.DIM)); var sw: UI.Switch = UI.toggle(auto(e), func(flying): _pilot(e, flying)); sw.set_meta("what", "auto%d" % e.id); r.add_child(sw)
		w.hud.live.append(func(): var flying := auto(e); sw.modulate.a = 1.0 if _free(e) else 0.35; if sw.on != flying: sw.on = flying; sw.k = float(flying); sw.queue_redraw()); w.hud.live.back().call()
	var fs := fields(); _list(r, "of%d" % e.id, ["Any field"] + fs.map(func(i): return Data.ERGS[i].name), [-1] + fs, func(): return row(e)[0], func(x): _tell(e, x, row(e)[1]), 220.0)
	if big: var none := Control.new(); none.custom_minimum_size.x = 230; r.add_child(none)   # so that the fields stand under each other
	else: var ps := pads(); _list(r, "at%d" % e.id, ["Any pad"] + ps.map(pad_name), [0] + ps.map(func(b): return b.id), func(): return row(e)[1], func(x): _tell(e, row(e)[0], x), 230.0)
	var f := func(): var cap: float = w.hud.harvester_spec(e).cap; ring.value = e.hopper / cap; ring.text = "%d" % (100.0 * e.hopper / cap); say.text = "%s, %d m away" % [_does(e), w.metres(e.pos)]
	f.call(); w.hud.live.append(f); return p
## A choice that follows what others choose, but never while its list is open.
func _list(r: Control, what: String, names: Array, ids: Array, now: Callable, put: Callable, wide: float) -> void:
	var o := UI.choice(names, maxi(0, ids.find(now.call())), func(i): put.call(ids[i]), wide); o.set_meta("what", what); o.clip_text = true; o.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(o); _lists.append(o)
	w.hud.live.append(func(): var i := maxi(0, ids.find(now.call())); if o.selected != i and not o.get_popup().visible: o.select(i))
func _does(e: Dictionary) -> String:
	if w.feature("wrath").chained.has(e.id): return "In chains"
	for q in w.st.players: if q[Rows.Crew.PEER] == e.driver: return q[Rows.Crew.NAME]
	if auto(e): var why: String = w.hud.halt_reason(e); return why if why else DOES.get(e.state, "On its way")
	return "On its way" if e.state in ["away", "out"] else "Stands still"
