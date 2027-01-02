extends Feature
## What is seen of the part `trowel`: a building becomes another tier of itself where it stands. The trowel in your hand (Shift+X), the tier that
## the ghost of the build menu will have, and what the menus show of tiers. Everything you ask happens here at once, see `guess`.

const NUMERAL := ["", "I", "II", "III", "IV"]

static var chosen := {}            ## type -> the tier you last chose for building one, for as long as the game runs
var out := false                   ## the trowel is in your hand
var to := 0                        ## the tier asked for, 0: the next step of each
var here: Factory.B                ## what you look at
var drawing := false; var marked := {}   ## held down: id -> true, all that was drawn over
var _family := ""; var _last := Vector2i(9999, 0)
var _asked := {}                   ## number of a request -> what was shown before the host said so: [[id, was, to], ...]
var _above := {}                   ## numbers of those requests that are about the deck of the Behemoth, whose ids are its own
var _decked := false               ## did you stand up there a frame ago
var _paid := {}                    ## number of a request -> what was taken off the stores for it, see Guess
var _lit := {}; var _lit_key := -1; var _mats: Array[ShaderMaterial] = []
var card_panel: PanelContainer; var _rows: VBoxContainer; var _card_key := 0

func _ready() -> void:
	for c: Array in [["trim", 0.25], ["stuck", 0.25], ["trim", 0.7], ["stuck", 0.7]]: var m := ShaderMaterial.new(); m.shader = load("res://shaders/ghost.gdshader"); Hues.ghost(m, c[0]); m.set_shader_parameter("body", c[1]); _mats.append(m)   # the last two: streams, on whose bright water light alone is lost
	card_panel = UI.tag(Vector4(18, 12, 18, 12)); card_panel.visible = false; card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; _rows = UI.v(6); card_panel.add_child(_rows); w.hud.main.add_child(card_panel)

# ---------------------------------------------------------------- what the part says
func hello(d: Dictionary) -> void:
	var t: Dictionary = d.get("tiers", {}); for bid in t: fit(bid, t[bid], false)
func on(m: String, d: Variant) -> bool:
	if m != "raised" and m != "draised": return false
	var above := m == "draised"; var later := {}
	if d[1] == w.my_id:
		if _asked.has(d[2]): _answered(d[2], d[0])
		for q in _asked: if q > d[2] and _above.has(q) == above: for r in _asked[q]: later[r[0]] = true   # what you asked since stays as you see it
	for q in d[0]: if not later.has(q[0]): fit(q[0], q[1], d[1] != 0, above)
	return true
## `to` as in Tiers.at. Its view is made anew: a stream has another model, everything else other marks.
func fit(bid: int, tier: int, loud: bool, above := false) -> void:
	if above: _fit_above(bid, tier, loud); return
	var b: Factory.B = w.fac.all.get(bid); if b == null or Tiers.at(b.type, b.tier) == tier: return
	w.builds.removed(b, true); w.fac.refit(b, tier); w.builds.added(b, true); w.builds.around(b.pos, b.size); _lit_key = -1; if not loud: return
	var c := w.terrain.at(b.center()); if c.distance_to(w.player.pos) < 150.0: w.fx.burst("land", c); Sfx.play("build", c, 0.6 + b.size * 0.1)

## On the deck only its trim changes, see Village.DeckView.
func _fit_above(bid: int, tier: int, loud: bool) -> void:
	var v := w.feature("village"); var b: Factory.B = v.deck.piece(bid); if b == null or b.tier == tier: return
	v.deck.fac.refit(b, tier); v.show_mast(); _lit_key = -1; if loud: v.noise("build", b)
## What stands where you stand, on the ground or on the deck, and one of it or null.
func _fac() -> Factory: return w.feature("village").deck.fac if w.player.decked() else w.fac
func _one(bid: int, above: bool) -> Factory.B: return w.feature("village").deck.piece(bid) if above else w.fac.all.get(bid)
func _there(bid: int) -> Factory.B: return _one(bid, w.player.decked())
## Metres to it, and how far the trowel reaches.
func _far(b: Factory.B) -> float: return Deck.place(b).distance_to(w.feature("village").q) if w.player.decked() else Factory.gap(b, w.player.p2())
func _reach() -> float: return Data.VILLAGE.arm if w.player.decked() else Trowel.REACH

# ---------------------------------------------------------------- what you ask, shown before the host has heard of it
func ask(ids: Array, tier: int) -> void:
	w.player.tools.gesture(Figures.PLACE); w.guess.act("deck_raise" if w.player.decked() else "raise", [ids, tier]); w.hud.refresh()
## For Guess, on the machine of a guest: request `q` asks for [ids, tier].
func guess(q: int, d: Array, above := false) -> void:
	var r := reckon(d[0], d[1]); if r.rows.is_empty(): return
	w.guess.spend(q, _net(r.rows)); _paid[q] = w.guess.spent.back()
	_asked[q] = r.rows.map(func(x): return [x[0], x[1], x[2], x[3], x[4]]); for x in r.rows: fit(x[0], x[2], true, above)
	if above: _above[q] = true
## What the stores lose by these rows, less than nothing where they win.
func _net(rows: Array) -> Dictionary:
	var n := {}
	for x in rows:
		if not w.gratis: for k in x[3]: n[k] = n.get(k, 0) + x[3][k]
		for k in x[4]: n[k] = n.get(k, 0) - x[4][k]
	return n
## The host's word on request `q`: what is not among `rows` goes back to what it was.
func _answered(q: int, rows: Array) -> void:
	var mine: Array = _asked[q]; var above := _above.has(q); _asked.erase(q); _above.erase(q); var got := {}; for x in rows: got[x[0]] = true
	var kept := []; var refused := []; for r in mine: (kept if got.has(r[0]) else refused).append(r)
	var o: Variant = _paid.get(q); _paid.erase(q); if refused.is_empty(): return
	for r in refused:
		var b := _one(r[0], above); if b and Tiers.at(b.type, b.tier) == r[2] and not _asked.keys().any(func(n): return _above.has(n) == above and _asked[n].any(func(x): return x[0] == r[0])): fit(r[0], r[1], false, above)
	w.guess.settle(o, _net(kept))
## The host has handled every request up to q. What it has not said a word about, it did not do.
func caught_up(q: int) -> void:
	for n in _asked.keys(): if n <= q: _answered(n, [])

## What asking for these at that tier comes to, the nearest first: what the host will do, as far as one can tell from here.
## {rows = [[id, was, to, pay, back], ...] of those that can be paid for, pay, back: of all of them, all: how many there are}
func reckon(ids: Array, tier: int) -> Dictionary:
	var l := []; for bid in ids: var b := _there(bid); if b and b.id < Guess.TEMP: l.append(b)
	l.sort_custom(func(x, y): return _far(x) < _far(y) if w.player.decked() else x.center().distance_squared_to(w.player.p2()) < y.center().distance_squared_to(w.player.p2()))
	var stock: Dictionary = w.stock().duplicate(); var r := {rows = [], pay = {}, back = {}, all = 0}
	for b: Factory.B in l:
		var t := aim_tier(b, tier); if t == 0 or Trowel.why(b, t, w.st.techs) != "" or _far(b) > _reach(): continue
		var c := Trowel.bill(b, t, w.covenant, w.mod("build_cost"), w.kept()); r.all += 1
		for k in c[0]: r.pay[k] = r.pay.get(k, 0) + c[0][k]
		for k in c[1]: r.back[k] = r.back.get(k, 0) + c[1][k]
		if not w.gratis:
			if c[0].keys().any(func(k): return stock.get(k, 0) < c[0][k]): continue
			for k in c[0]: stock[k] -= c[0][k]
		for k in c[1]: stock[k] = stock.get(k, 0) + c[1][k]
		r.rows.append([b.id, Tiers.at(b.type, b.tier), t, c[0], c[1]])
	return r

# ---------------------------------------------------------------- which tier
static func family(type: String) -> String: return "stream" if type in Tiers.ROADS else type
static func raisable(type: String) -> bool: return Tiers.has(type) and Tiers.count(type) > 1
## The tiers one can go to from `now`, the one that is asked for without a choice first. 0: nothing, for it stands as high as it goes.
func options(type: String, now: int) -> Array:
	var up := Tiers.next(type, now)
	return (up if up else [0]) + range(1, Tiers.count(type) + 1).filter(func(t): return t != now and not t in up and Tiers.known(type, t, w.st.techs))
## What that building becomes when tier `t` is asked for. 0: nothing.
func aim_tier(b: Factory.B, t: int) -> int:
	if not raisable(b.type): return 0
	var now := Tiers.at(b.type, b.tier)
	if t == 0: var up := Tiers.next(b.type, now); return up[0] if up else 0
	return 0 if t == now or t > Tiers.count(b.type) else t
func _turn() -> void:
	var l := options(here.type, Tiers.at(here.type, here.tier)); var i := l.find(to if to else l[0]); var n: int = l[(i + 1) % l.size()] if i >= 0 else l[0]
	to = 0 if n == l[0] else n; marked.clear(); drawing = false

# ---------------------------------------------------------------- in your hand
func busy() -> bool: return out
func pad_mode() -> String: return "trowel" if out else ""
func hint() -> String: return "{hit} raise, hold: more     {swap} tier     {done} done" if out else ""
func refusal() -> String:
	if not out or here == null or marked.size() > 1 or _there(here.id) == null: return ""
	var t := aim_tier(here, to); if t == 0: return ""
	var why := Trowel.why(here, t, w.st.techs); return why if why != "" or w.gratis else w.cant_afford(Trowel.bill(here, t, w.covenant, w.mod("build_cost"), w.kept())[0])
func refusal_card() -> Control: return card_panel if card_panel.visible else null
func command(a: String) -> bool:
	match a:
		"trowel":
			if out: away()
			else: take()
			return true
		"swap":
			if out:
				if here: _turn(); Sfx.play("click")
				return true
			var t := w.player.builder.build; if not choosable(t): return false
			var l := range(1, Tiers.count(t) + 1).filter(func(q): return Tiers.known(t, q, w.st.techs))
			chosen[t] = l[(l.find(build_tier(t)) + 1) % l.size()]; Sfx.play("click"); return true
	return false
func _may() -> bool:
	var p := w.player; return p.stands() and (p.on == 0 or p.decked()) and p.vehicle == 0 and p.worm == 0 and not p.bound and not p.swims and not p.idle() and not w.full() and not w.playing()
func take() -> void:
	if not _may(): return
	var p := w.player; p.builder.set_build(""); p.tools.extra = Figures.LAMP; out = true; to = 0; _family = ""
	if w.busy() != self: away()   # the hands are somebody else's
	else: Sfx.play("draw", p.pos)
func away() -> void:
	if not out: return
	out = false; drawing = false; marked.clear(); here = null; if w.player.tools.extra == Figures.LAMP: w.player.tools.extra = 0
func guard(down: bool) -> bool:
	if not out: return false
	if down: away()
	return true
func press() -> bool:
	if not out: return false
	drawing = true; marked.clear(); _last = Vector2i(9999, 0); _gather(here); if here: _last = here.pos
	return true
func release() -> void:
	if not drawing: return
	drawing = false; var ids := marked.keys(); marked.clear(); if ids.is_empty() or not w.player.control: return   # a window that opens is no letting go
	var each := {}; for bid in ids: var b := _there(bid); if b: each[aim_tier(b, to)] = true
	ask(ids, each.keys()[0] if each.size() == 1 else to)   # by name where all become the same: a friend who was faster raises nothing twice

## The building under the crosshair, however far off within reach.
func _under(o: Vector3, d: Vector3) -> Factory.B:
	var s := 0.0
	while s < Trowel.REACH + 10.0:
		var q := o + d * s; var g: float = w.terrain.height(q.x, q.z); var b: Factory.B = w.fac.at(Factory.tile(q))
		if b:
			var floor_ := w.fac.level_at(b.pos); if q.y < (g if is_nan(floor_) else floor_) + (0.6 if Factory.beltlike(b) else 1.5 + b.size * 1.4): return b
		if q.y < g: return null
		s += 0.3
	return null
## Every frame with the trowel out, from where the camera is and looks.
func look(o: Vector3, d: Vector3) -> void:
	var b: Factory.B = w.feature("village").pointed(_reach()) if w.player.decked() else _under(o, d)
	if b and (not raisable(b.type) or _far(b) > _reach()): b = null
	if b and family(b.type) != _family: _family = family(b.type); if not drawing: to = 0
	here = b; if not drawing or b == null: return
	if Factory.beltlike(b) and _last.x != 9999:   # drawn along a stream: what lies between two pictures as well
		var from := Vector2(_last) + Vector2(0.5, 0.5); var way := Vector2(b.pos - _last); var n := int(maxf(absf(way.x), absf(way.y))) * 2
		if n <= 40: for i in n: _gather(_fac().at(Vector2i((from + way * (float(i) / n)).floor())))
	_gather(b); _last = b.pos
func _gather(b: Factory.B) -> void:
	if b == null or b.id >= Guess.TEMP or marked.size() >= Trowel.MOST: return
	var t := aim_tier(b, to); if t == 0 or Trowel.why(b, t, w.st.techs) != "": return
	if marked:   # streams are drawn over by themselves, and a tier you chose goes to one kind of thing
		var first := _there(marked.keys()[0])
		if first and (Factory.beltlike(first) != Factory.beltlike(b) or to and family(first.type) != family(b.type)): return
	marked[b.id] = true

# ---------------------------------------------------------------- building a higher one at once
func choosable(t: String) -> bool:
	return Tiers.OF.has(t) and (w.player.decked() or not w.st.gifts.has(t)) and range(2, Tiers.count(t) + 1).any(func(q): return Tiers.known(t, q, w.st.techs))
func build_tier(t: String) -> int:
	if not choosable(t): return 1
	var q: int = chosen.get(t, 1); return q if Tiers.known(t, q, w.st.techs) else 1
## What the request to build carries after the rest.
func more(t: String) -> Array: var q := build_tier(t); return [q] if q > 1 else []
## The price of one, at the tier it would be built at.
func build_cost(t: String, tier := 0) -> Dictionary:
	if tier == 0: tier = build_tier(t)
	if tier < 2: return w.build_cost(t)
	return {} if w.gratis else Data.scaled(Tiers.price(t, tier, w.covenant), w.mod("build_cost"))
func line_cost(t: String, path: Array) -> Dictionary:
	var deep := path.filter(func(q): return q.size() > 2)   # where a stream goes under something
	if deep:
		var all := w.line_cost(t, path.filter(func(q): return q.size() < 3)); var ends: Dictionary = w.line_cost("tunnel", deep) if deep[0][2] < 2 else Data.scaled(build_cost("tunnel", deep[0][2]), deep.size())
		for k in ends: all[k] = all.get(k, 0) + ends[k]
		return all
	if build_tier(t) < 2 and not w.player.decked(): return w.line_cost(t, path)
	var c := build_cost(t); var r := {}; for k in c: r[k] = c[k] * path.size()
	return r
func build_hint() -> String: return "{swap} tier     " if choosable(w.player.builder.build) else ""
## Behind the keys while you place: the trowel, once something can be raised with it.
func hand_hint() -> String: return "     {trowel} trowel" if Tiers.OF.keys().any(func(t): return range(2, Tiers.count(t) + 1).any(func(q): return Tiers.known(t, q, w.st.techs))) else ""

# ---------------------------------------------------------------- what menus and the world show
## " II" behind the name of what is higher than the first.
func numeral(b: Factory.B) -> String: return " " + NUMERAL[Tiers.rank(b.type, b.tier)] if b.tier > 1 else ""
static func pips_of(type: String, tier: int) -> UI.Pips: return UI.pips(Tiers.rank(type, tier), Tiers.rank(type, Tiers.count(type)))   ## `tier` as in Tiers.at
## For a card of the build menu, or null while there is nothing to choose.
func card_pips(t: String) -> UI.Pips: return pips_of(t, build_tier(t)) if choosable(t) else null
## For research: a lesson that makes the whole fleet better.
func fleet_pips(tech: String) -> UI.Pips:
	for k in Tiers.FLEET: var i: int = Tiers.FLEET[k].find(tech); if i >= 0: return UI.pips(i + 1, Tiers.FLEET[k].size())
	return null
## The window of a machine: pips beside its name, and a button for each tier it can be raised to now. `head` is the row with
## the name, the pips go at `slot` in it.
func window(c: Control, b: Factory.B, hud: Node, head: Control, slot := 2) -> void:
	if not raisable(b.type): return
	var p := pips_of(b.type, Tiers.at(b.type, b.tier)); head.add_child(p); head.move_child(p, slot); var rows := c.get_child_count()
	for t: int in Tiers.next(b.type, Tiers.at(b.type, b.tier)):
		if not Tiers.known(b.type, t, w.st.techs): continue
		var row := Tiers.row(b.type, t); var r := UI.h(14); r.add_child(UI.label(Tiers.says(b.type, t), UI.NOTE, UI.DIM)); r.add_child(UI.gap()); var cost := UI.h(6); r.add_child(cost)
		var btn := UI.button("Raise to %s" % (row.name if Tiers.next(b.type, b.tier).size() > 1 else NUMERAL[Tiers.rank(b.type, t)]), func(): ask([b.id], t); hud.rebuild(), true); r.add_child(btn); c.add_child(r)
		var f := func() -> void:
			var pay: Dictionary = {} if w.gratis else Trowel.bill(b, t, w.covenant, w.mod("build_cost"), w.kept())[0]
			hud.fill_cost(cost, pay); btn.disabled = w.cant_afford(pay) != ""
		f.call(); hud.live.append(f)
	if c.get_child_count() > rows: c.add_child(UI.Keys.make("{trowel} raise many at once", UI.NOTE))

# ---------------------------------------------------------------- every frame
func step(_dt: float) -> void:
	if w.player.decked() != _decked: _decked = w.player.decked(); marked.clear(); drawing = false; here = null   # the other one's ids
	if out and not _may(): away()
	_light(); _show_card(); _dress()
## The ghost of the build menu wears the trim of the tier it would have. It is hung on a ghost once, not every frame.
func _dress() -> void:
	var t := w.player.builder.build; if t == "": return
	var q := build_tier(t)
	for g: Node3D in w.player.ghosts.pieces: if g and g.get_meta("tier", 1) != q: _hang(g, t, q)
func _hang(g: Node3D, t: String, q: int) -> void:
	g.set_meta("tier", q)
	for c in g.get_children(): if c.has_meta("trim"): c.queue_free()
	var trim := "trim_%s_%d" % [t, q]; if q < 2 or not Models.has(trim): return
	for part in Mats.model(trim):
		var m := MeshInstance3D.new(); m.mesh = part.mesh; m.transform = part.xf; m.material_override = w.player.ghosts.ghost_mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.set_meta("trim", true); g.add_child(m)
## What would be raised glows, gold where it can be and red where it cannot.
func _light() -> void:
	var l := []; var ok := {}
	if out:
		if drawing: var r := reckon(marked.keys(), to); for x in r.rows: ok[x[0]] = true
		for bid in marked: var b := _there(bid); if b: l.append([b, ok.has(bid)])
		if here and _there(here.id) and not marked.has(here.id):
			var t := aim_tier(here, to); l.append([here, t != 0 and Trowel.why(here, t, w.st.techs) == "" and not reckon([here.id], to).rows.is_empty()])
	var above: bool = w.player.decked(); var over: Transform3D = w.feature("village").view.transform if above else Transform3D.IDENTITY
	for k in _lit: for n in _lit[k]: n.transform = over   # the deck goes on, what is lit goes with it
	var key := hash([above, l.map(func(x): return [x[0].id, x[0].type, x[0].tier, x[1], x[0].data.get("xf")])]); if key == _lit_key: return
	_lit_key = key; var by := {}
	for x in l:
		var b: Factory.B = x[0]; if not above and not b.data.has("xf"): continue
		var k := [b.type if above else w.builds.shape(b), x[1], Factory.beltlike(b)]; if not by.has(k): by[k] = []
		by[k].append((w.feature("village").view.place(b.type, b.pos, b.rot) if above else b.data.xf as Transform3D).scaled_local(Vector3.ONE * 1.02).translated(Vector3.UP * (0.04 if k[2] else 0.0)))
	for k in _lit: for n in _lit[k]: n.queue_free()
	_lit = {}
	for k in by:
		_lit[k] = []
		for part in Mats.model(k[0]):
			var n := Mats.multi(part.mesh, by[k].size(), false); n.material_override = _mats[(0 if k[1] else 1) + (2 if k[2] else 0)]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.transform = over; add_child(n); _lit[k].append(n)
			for i in by[k].size(): n.multimesh.set_instance_transform(i, by[k][i] * part.xf)
			n.multimesh.visible_instance_count = by[k].size()

## What the card under the crosshair says: {name, type, tier, says, pay, back, note}, or {} for none.
func card() -> Dictionary:
	var p := w.player
	if p.builder.build != "":
		if not choosable(p.builder.build): return {}
		var grade := build_tier(p.builder.build); var cost := line_cost(p.builder.build, p.builder.path) if p.builder.path.size() > 1 else build_cost(p.builder.build)
		return {name = Tiers.row(p.builder.build, grade).name, type = p.builder.build, tier = grade, says = Tiers.says(p.builder.build, grade) if grade > 1 else "", pay = cost, back = {}, note = ""}
	if not out: return {}
	var b := here if here and _there(here.id) else null; if b == null and marked.is_empty(): return {}
	if b == null: b = _there(marked.keys()[0]); if b == null: return {}
	var t := aim_tier(b, to); var shown := t if t else Tiers.at(b.type, b.tier); var q := Tiers.become(b.type, shown)
	var r := {name = Data.BUILDINGS[q[0]].name if b.type in Tiers.ROADS else str(Tiers.row(b.type, shown).name), type = b.type, tier = shown, says = Tiers.says(b.type, shown) if shown > 1 or b.type in Tiers.ROADS else "", pay = {}, back = {}, note = ""}
	if marked.size() > 1:
		var all := reckon(marked.keys(), to); r.pay = all.pay; r.back = all.back
		r.note = "%d of %d can be paid for" % [all.rows.size(), all.all] if all.rows.size() < all.all else "%d marked" % all.all
	elif t:
		var c := Trowel.bill(b, t, w.covenant, w.mod("build_cost"), w.kept()); r.pay = c[0]; r.back = c[1]
	if w.gratis: r.pay = {}
	return r
func _show_card() -> void:
	var d := card() if w.player.control and not w.hud.covered else {}
	card_panel.visible = not d.is_empty(); if d.is_empty(): _card_key = 0; return
	var key := hash([d, d.pay.keys().map(func(k): return w.have(k) >= d.pay[k])])
	if key != _card_key:
		_card_key = key; for c in _rows.get_children(): _rows.remove_child(c); c.queue_free()
		var head := UI.h(12); head.add_child(UI.label(d.name, UI.LEAD, UI.BONE, "body", 600)); head.add_child(pips_of(d.type, d.tier)); _rows.add_child(head)
		if d.says != "": _rows.add_child(UI.label(d.says, UI.NOTE, UI.DIM))
		if d.pay or d.back:
			var row := UI.cost(d.pay, w.stock())
			for k in d.back: var q := UI.h(4); q.add_child(UI.Chip.make(k, 14)); q.add_child(UI.label("+%d" % d.back[k], UI.NOTE, UI.GOOD)); row.add_child(q)
			_rows.add_child(row)
		if d.note != "": _rows.add_child(UI.label(d.note, UI.NOTE, UI.BAD if d.note.contains("can be") else UI.DIM))
	card_panel.size = Vector2.ZERO; var room: Vector2 = w.hud.main.size; card_panel.position = Vector2((room.x - card_panel.size.x) * 0.5, room.y * 0.5 + 96.0).round()
