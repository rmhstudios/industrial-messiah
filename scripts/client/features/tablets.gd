extends Feature
## Tablets, as you see and use them: the page with the crew's list, carving from above, the pattern that hangs at the crosshair, and the
## stone in somebody's hands. Whether a piece can stand is asked here with the same functions the host uses, see Pattern.

enum {NONE, CARVE, HANG}
const FREE := Color(0.35, 0.75, 1.0); const RED := Color(1.0, 0.25, 0.12, 2.0)   ## the blue of Player._ghost. Its red would be lost over what stands there, so this one covers it (2, see the shader)
const STONE := Figures.TABLETS
const SLICE := 96; const SLICE_US := 1500                                 ## a frame asks about so many pieces at most, and no longer than this
var planned := false                                                     ## lay it as a plan, see the part `plans`
var mode := NONE; var up := 0                                             ## up: the tablet in your hands
var heads: Array = []; var bodies := {}                                   ## the list as the host tells it, see its part. bodies: id -> tablet, see Pattern

func _ready() -> void:
	Plan.due.clear(); mat.shader = load("res://shaders/ghost.gdshader"); _make_card(); _make_frame(); process_priority = 95   # after Between
	for i in POOL: var q := Shards.new(); q.w = w; _shards.append(q); add_child(q)
func hello(d: Dictionary) -> void: heads = d.get("heads", [])
func state(_d: Dictionary) -> void:
	if mode == HANG and _asked_all(): _add_up()   # what the stores hold says how high it is laid
	elif mode == HANG: _show_card()
	if w.my_stat()[7] >= _said and _told >= 0: _have(_told)
func on(m: String, d: Variant) -> bool:
	match m:
		"tablets": _hear(d)
		"tablet": _body(d)
		"tablet_anew": _anew(d[0])
		"tablet_held": _told = d[0]; if Net.sim or w.my_stat()[7] >= _said: _have(d[0])   # else it answers something older than what you did since
		"tablet_broke": if d[0] != w.my_id or _slipped <= 0.0: _break(d[1], w.ents.people.get(d[0], {}).get("yaw", 0.0))
		"tablet_laid": _laid(d)
		"tablet_planned": _drop_asked(d[0], d[1]); _redraw(); if d[3] > 0: w.hud.toast("%d have no room" % d[3])
		"tablet_short": _drop_asked(d[0], d[2]); if mode == HANG: _shake = 0.3; Sfx.play("bad")
		"tablet_paid": for a in _asked: if a.id == d[0] and a.where == d[1]: w.guess.paid(a.owed); a.owed = null; break
		"blay": _pieces(d)
		"bunlay":
			var first: Factory.B = null; for id_ in d[0]: first = w.fac.all.get(id_); if first: break
			if first: Sfx.play("unbuild", w.terrain.at(first.center()))
			for id_ in d[0]: w.gone(id_, false, true)
		_: return false
	return true

func busy() -> bool: return mode != NONE or up != 0
func pad_mode() -> String: return ["", "place", "hang"][mode]   # with only the stone in hand you jump, run and use things as ever
func hint() -> String:
	match mode:
		HANG: return ("{hit} lay the plan     {turn} turn     {mirror} mirror     {swap} at once" if planned else "{hit} lay     {turn} turn     {mirror} mirror     {swap} as a plan") + "     {done} done%s\n" % ("     {tablets} take back" if _back > 0.0 else "") + String(bodies[_what].name).replace("{", "(").replace("}", ")")   # braces would be read as keys
		CARVE: return "{hit} drag to carve     {done} done"
	return ("{hit} lay     " if _aground() else "") + "{guard} put down" if up else ""
func command(a: String) -> bool:
	match a:
		"tablets": if mode == CARVE: unhang()
		"turn", "turn_back": if mode == HANG and not _wants: turns = Pattern.turned(turns, 1 if a == "turn" else -1)
		"mirror": if mode == HANG and not _wants: _mirror()
		"swap": if mode == HANG and not _wants: _plan()
	if a == "tablets": w.hud.toggle("tablets")
	return a == "tablets" or a in ["turn", "turn_back", "mirror", "swap"] and mode == HANG
## Paid as each piece goes up, or all at once.
func _plan() -> void:
	planned = not planned; Sfx.play("click"); w.hud.refresh()
	if _asked_all(): _add_up()
	else: _show_card()
## A key that means "enough" for a building in hand means it here, too.
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and mode != NONE and w.player.control: unhang(); get_viewport().set_input_as_handled()
func press() -> bool:
	if _building(): return false
	match mode:
		NONE: hang(up)
		CARVE: if w.player.cursor.is_finite(): _from = Factory.tile(w.player.cursor); _drawn = true; _rect = Rect2i()
		HANG: w.player.gesture(Figures.PLACE); _wants = _g.visible; _lay()
	return true
func release() -> void:
	if not _drawn: return
	_drawn = false; var n := _n; if not w.player.control or mode != CARVE: return   # a window came between
	if n > Data.TABLET.pieces: Sfx.play("bad")
	elif n > 0 and _redraw_id: var k := _redraw_id; var r := _rect; unhang(); _drawn_anew(k, r); w.hud.open("tablets")   # it has its name already
	elif n > 0: _new = _rect; _tab = 0; unhang(); w.hud.open("tablets")
func guard(down: bool) -> bool:
	if not down or _building(): return not _building()
	if mode != NONE: unhang()
	else: _put_down()
	return true
func _building() -> bool: return w.player.build != "" or w.player.removing
## On your own feet and free to use your hands. Whoever is held by somebody or sits somewhere is not.
func _afoot() -> bool: var p := w.player; return p.vehicle == 0 and p.worm == 0 and Sim.stands(p.on, p.seat) and not p.dead
## Where a pattern can be drawn and laid. Not from the back of the Behemoth: it lies far below, and the hull drives on.
func _aground() -> bool: return _afoot() and not w.player.decked()

func step(dt: float) -> void:
	var p := w.player
	if mode != NONE and (_building() or not _aground()): unhang()
	if up and (not (_afoot() or p.on < 0 and not p.dead) or p.weapon != _weapon): _put_down()   # on a shoulder you hold on to it
	var hold: int = STONE if up else (Figures.LAMP if mode != NONE else 0); if hold != _hold: if p.extra == _hold or hold: p.extra = hold
	_hold = hold
	if mode == HANG: _follow(dt)
	elif mode == CARVE: _outline()
	elif _new.size.x and w.hud.win == null: _new = Rect2i()   # the page was closed without a name
	if not shelf.begun: shelf.look()
	if shelf.poll() and _tab == 1: _redraw()
	_refocus()
	_slip(); _kneel_on(dt); _read_on(dt); _shake_on(dt); _slipped -= dt; _pasted -= dt; _back -= dt
	for q in _shards: q.step(dt)
	for a in _asked.duplicate(): a.t -= dt; if a.t <= 0.0: _let_go(a)
	if _came: _came = false
	else: Plan.paint()
	for s in _soon.duplicate(): s.t -= dt; if s.t <= 0.0: _soon.erase(s); _redraw()
var _hold := 0; var _weapon := 0

func warm(stand: Node3D) -> void:
	var g := Ghosts.new(); g.setup({name = "", size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]}, mat, w.builds); g.put(0, 0.0, FREE); g.send(); stand.add_child(g)
	for p in Mats.model("tablets"): var q := MeshInstance3D.new(); q.mesh = p.mesh; stand.add_child(q)
	var tiny := {size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]}; Plan.picture(tiny); var plan := Plan.of(tiny); plan.size = Plan.WIDE; stand.add_child(plan)
	var f := _frame.duplicate(); f.visible = true; f.scale = Vector3.ONE * 0.05; stand.add_child(f)

# ---------------------------------------------------------------- the pattern as light
## One MultiMesh for each part of each type, however many pieces there are. They lie as they were carved and the whole node is turned, so
## turning writes nothing. Heights are those of the world.
class Ghosts extends Node3D:
	class Bunch:
		var node: MultiMeshInstance3D; var xf: Transform3D; var buf := PackedFloat32Array(); var stale := false
	const FLOATS := 16                       ## twelve of the place, four of the colour
	var rows: Array; var leaves := {}        ## model -> [Bunch]
	var placed := PackedByteArray(); var slot := PackedInt32Array(); var bow := PackedInt32Array()   ## row -> its place among its type, and among the arrows or -1
	var view: BuildView
	func setup(t: Dictionary, m: Material, v: BuildView) -> void:
		rows = t.rows; view = v; var many := {}; placed.resize(rows.size()); slot.resize(rows.size()); bow.resize(rows.size())
		for i in rows.size():
			var type: String = rows[i][0]; slot[i] = many.get(type, 0); many[type] = slot[i] + 1; bow[i] = -1
			if type != "splitter" and Data.BUILDINGS[type].kind in Factory.LOGISTICS: bow[i] = many.get("arrow", 0); many.arrow = bow[i] + 1   # a parting leads every way
		for type: String in many:
			leaves[type] = []; for p in Mats.model(type): var l := Bunch.new(); l.xf = p.xf if type != "arrow" else p.xf.translated(Vector3.UP * 0.62); l.buf.resize(many[type] * FLOATS); _hang(l, p.mesh, many[type], m); leaves[type].append(l)
	func _hang(l: Bunch, mesh: Mesh, n: int, m: Material) -> void:
		l.node = Mats.multi(mesh, n); l.node.multimesh.visible_instance_count = n; l.node.material_override = m; l.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; l.node.custom_aabb = AABB(Vector3(-8, -200, -8), Vector3(84, 600, 84)); l.stale = true; add_child(l.node)
	## A second one of the same pieces that can stand still while this one goes on.
	func twin() -> Ghosts:
		var g := Ghosts.new(); g.rows = rows; g.placed = placed.duplicate(); g.slot = slot; g.bow = bow; g.view = view; g.transform = transform
		for type in leaves: g.leaves[type] = []; for l: Bunch in leaves[type]: var q := Bunch.new(); q.xf = l.xf; q.buf = l.buf.duplicate(); g._hang(q, l.node.multimesh.mesh, l.node.multimesh.instance_count, l.node.material_override); g.leaves[type].append(q)
		return g
	## Where a piece stands within the pattern. That is worked out when it is first shown, so a large one takes its first frames for it.
	func _place(i: int) -> void:
		placed[i] = 1; var r: Array = rows[i]; var n: int = Data.BUILDINGS[r[0]].size; var at := view.piece_at(r[0], Vector2i(r[1], r[2]), r[3], 0.0) if Pattern.layer(r[0]) >= 0 else Transform3D(Basis(Vector3.UP, BuildView.yaw(r[3])), Vector3(r[1] * 2.0 + n, 0.0, r[2] * 2.0 + n))
		_fill(leaves[r[0]], slot[i], at); if bow[i] >= 0: _fill(leaves.arrow, bow[i], at)
	func _fill(L: Array, k: int, at: Transform3D) -> void:
		k *= FLOATS
		for l: Bunch in L: var x := at * l.xf; for j in 3: var c := k + j * 4; l.buf[c] = x.basis.x[j]; l.buf[c + 1] = x.basis.y[j]; l.buf[c + 2] = x.basis.z[j]; l.buf[c + 3] = x.origin[j] if j != 1 else AWAY
	const AWAY := -1e5
	func put(i: int, y: float, c: Color) -> void:
		if not placed[i]: _place(i)
		var l: int = Pattern.layer(rows[i][0]); if l == 1 and y != AWAY: y += Data.ROOM_H
		_put(leaves[rows[i][0]], slot[i], y, c); if bow[i] >= 0: _put(leaves.arrow, bow[i], y, c)
	func _put(L: Array, k: int, y: float, c: Color) -> void:
		k *= FLOATS; for l: Bunch in L: l.buf[k + 7] = y + l.xf.origin.y; l.buf[k + 12] = c.r; l.buf[k + 13] = c.g; l.buf[k + 14] = c.b; l.buf[k + 15] = c.a; l.stale = true
	func hide_piece(i: int) -> void: put(i, AWAY, RED)
	func send() -> void: for type in leaves: for l: Bunch in leaves[type]: if l.stale: l.stale = false; l.node.multimesh.buffer = l.buf

var mat := ShaderMaterial.new(); var turns := 0; var at := Vector2i.ZERO   ## turns: which of the ways to lay it, see Pattern.way. at: the pattern's corner in the world
var _what := 0; var _g: Ghosts; var _sides: Array = [null, null]; var _ways: Array = []; var _turned: Array = []     ## _g: the one of _sides that shows, as it was carved or mirrored. _ways: the pattern in each of its eight ways, see _way
var _states := PackedByteArray(); var _dream := {}; var _i := 0; var _asked_of := []; var _seen := 0; var _late := false   ## the slices: what Pattern.check said, the next row, about which place, and whether something was built or taken down meanwhile
var _level := 0.0; var _red := 0; var _lowered := 0; var _cost := {}
## Lets the pattern of this tablet hang at the crosshair.
func hang(tablet: int) -> void:
	if not _aground(): return
	unhang(bodies.has(tablet)); if w.hud.win and w.hud.tab == "tablets": w.hud.close()
	if not bodies.has(tablet): _need(tablet, hang.bind(tablet)); return
	w.player.set_build(""); _rise(); mode = HANG; _what = tablet; planned = false; turns = 0; _ways = []; _ways.resize(Pattern.WAYS); _turned = _ways.duplicate(); _turned[0] = bodies[tablet]; _asked_of = []; _red = 0; _lowered = 0; _cost = {}; _show_card()
	_g = _side(0)
## Ends hanging and carving.
func unhang(stay := false) -> void:
	_then = []; if mode == CARVE: _frame.visible = false; _size.visible = false; _drawn = false
	if _rose and not stay: _rose = false; w.player.sky.show(false)
	for g in _sides: if g: g.queue_free()
	_sides = [null, null]; _g = null
	mode = NONE; _wants = false; _card.visible = false; _redraw_id = 0
## The light for this way. What is mirrored has one of its own: its pieces are turned, as they will be built, and not themselves mirrored.
func _side(k: int) -> Ghosts:
	var i := k >> 2; if not _sides[i]: var g := Ghosts.new(); g.setup(_shape(k & 4), mat, w.builds); g.visible = false; add_child(g); _sides[i] = g
	return _sides[i]
## Left for right as you see it, in the place where it hangs.
func _mirror() -> void:
	var yaw := w.player.yaw; turns = Pattern.flipped(turns, absf(cos(yaw)) >= absf(sin(yaw))); var g := _side(turns)
	g.transform = _stand(at, turns); g.visible = _g.visible; _g.visible = false; _g = g; _asked_of = []
func _shape(k: int) -> Dictionary:
	if not _turned[k]: _turned[k] = Pattern.mirror(_turned[0]) if k == 4 else Pattern.turn(_shape(k - 1))
	return _turned[k]
## The pattern laid this way: its rows in the order in which they are laid, each with its place in what was carved at the end, and where its floors lie.
func _way(k: int) -> Dictionary:
	if _ways[k]: return _ways[k]
	var t := _shape(k); var rows: Array = t.rows.duplicate(true); var floors := {}
	var tiers := []; tiers.resize(rows.size())
	for i in rows.size():
		var r: Array = rows[i]; tiers[i] = Pattern.tier(r); r.resize(6); r.append(i); if Pattern.layer(r[0]) == 0: floors[Vector2i(r[1], r[2])] = true
	var ordered := Pattern.order(rows)
	_ways[k] = {size = t.size, rows = ordered, floors = floors, carved = ordered.map(func(r): return r.slice(0, 6) + ([tiers[r[6]]] if tiers[r[6]] > 1 else []))}; return _ways[k]
## The other ways, before somebody asks for them: half of one in each frame, those on this side first. Then the light of the other side.
func _get_ready() -> void:
	for i in range(1, Pattern.WAYS):
		var k := i ^ (turns & 4)
		if not _turned[k]: _shape(k); return
		if not _ways[k]: _way(k); return
	_side(turns ^ 4)
## Where the node stands so that what was carved lies turned from the corner on. A quarter takes (x, y) to (depth - y, x). Mirrored it is as wide and as deep.
func _stand(corner: Vector2i, k: int) -> Transform3D:
	var s: Vector2i = bodies[_what].size; var o: Vector2i = corner + [Vector2i.ZERO, Vector2i(s.y, 0), s, Vector2i(0, s.x)][k & 3]; return Transform3D(Basis(Vector3.UP, (k & 3) * -PI * 0.5), Vector3(o.x, 0, o.y) * 2.0)
func _follow(dt: float) -> void:
	var c := w.player.cursor
	if not _wants:   # what you have laid stays where it is until all of it is asked
		var o: Vector2 = w.hud.beside(_card, Vector2(28, 0)) if w.player.sky.points() else Vector2(84, 0); _card.offset_left = o.x; _card.offset_right = o.x; _card.offset_top = o.y; _card.offset_bottom = o.y
		_card.visible = c.is_finite(); if not c.is_finite(): _g.visible = false; return
		at = w.player.tile_at(c) - _way(turns).size / 2
	BuildView.glide(_g, _stand(at, turns), dt); _g.visible = true
	_ask(); _lay()
	if _i == _g.rows.size(): _get_ready()
## The next slice. What was asked before stays as it is until its turn comes. A change of the place or the turn begins anew. A change of what is
## built does so only at the end, and not at all once you have pressed: where friends build all the time it would never end, and the host asks again anyway.
func _ask() -> void:
	var way := _way(turns); var rows: Array = way.rows; var now := [at, turns, w.st.techs.size(), w.mod("build_cost")]
	if w.builds.changes != _seen: _seen = w.builds.changes; _late = true; w.fac.stir(_dream)
	if now != _asked_of or _late and _i == rows.size() and not _wants: _asked_of = now; _late = false; _i = 0; _dream = {}; if way.floors: _level = w.fac.level_for("floor", at + (way.floors.keys()[0] as Vector2i), 0)
	if _i == rows.size(): return
	var i := _i; _i = Pattern.check(w.fac, w.st.techs, rows, at, _states, _i, SLICE, _dream, SLICE_US)
	for k in range(i, _i): _show(rows[k], _states[k], way.floors)
	_g.send(); if _i == rows.size(): _add_up()
func _show(r: Array, s: int, floors: Dictionary) -> void:
	if s == Pattern.SAME: _g.hide_piece(r[6]); return
	var t := at + Vector2i(r[1], r[2]); var room := Pattern.layer(r[0]) >= 0; var on: bool = not floors.is_empty() if room else floors.has(Vector2i(r[1], r[2]))
	_g.put(r[6], (_level if on else (w.fac.level_for(r[0], t, r[3]) if room else w.builds.base_y(r[0], t))) + 0.03, FREE if s == Pattern.FREE else RED)
func _add_up() -> void:
	var rows: Array = _way(turns).carved; _red = _states.count(Pattern.TAKEN) + _states.count(Pattern.UNKNOWN); _lowered = 0
	if planned:   # a plan raises each piece as far as is learnt when its turn comes, whatever the stores hold now
		var high := PackedByteArray(); high.resize(rows.size()); for i in rows.size(): high[i] = Pattern.learnt(rows[i][0], Pattern.tier(rows[i]), w.st.techs)
		_cost = Pattern.cost(rows, _states, _price, high); _show_card(); return
	var fit := Pattern.pick(rows, _states, w.st.techs, w.stock(), _price); _cost = fit[0]
	for i in rows.size(): if _states[i] == Pattern.FREE and fit[1][i] < Pattern.tier(rows[i]): _lowered += 1
	_show_card()
## Whether all of it was asked, about this way of laying it.
func _asked_all() -> bool: return not _asked_of.is_empty() and _i == _g.rows.size()
## What one piece costs here. The mirror of `_price` in the part, and the only line to change when prices do.
func _price(type: String, tier := 1) -> Dictionary: return Pattern.price(type, tier, w.covenant, w.mod("build_cost"))

# ---------------------------------------------------------------- laying it
var _asked: Array = []   ## what you laid and the host has not built yet: {id, g, where: corner and way, at: place -> row, t, owed: what the host has not been paid yet, see Guess.owe}
static func _spot(type: String, pos: Vector2i, rot: int) -> Vector3i: return Factory.key(type, pos, rot) if Pattern.layer(type) >= 0 else Vector3i(pos.x, pos.y, 9)
var _wants := false   ## you pressed, and some of it is not asked yet. That takes a few frames for the largest, in one it would be a hitch
func _lay() -> void:
	if not _wants or _i < _g.rows.size(): return
	if _asked_all(): _add_up()
	var p := w.player; _wants = false; for a in _asked: if a.id == _what and a.where == [at, turns]: return   # pressed twice: it is on its way
	if _asked.size() >= Data.TABLET.wait or _states.count(Pattern.FREE) == 0 or not planned and w.cant_afford(_cost) != "": Sfx.play("click"); _shake = 0.3; return
	Sfx.play("tablet_lay", p.pos); var g := _g.twin(); g.transform = _stand(at, turns); var spots := {}; var rows: Array = _way(turns).rows
	for i in rows.size(): var r: Array = rows[i]; if _states[i] == Pattern.FREE: spots[_spot(r[0], at + Vector2i(r[1], r[2]), r[3])] = r[6]
	for i in rows.size(): if _states[i] != Pattern.FREE: g.hide_piece(rows[i][6])
	g.send(); add_child(g)
	_asked.append({id = _what, g = g, where = [at, turns], at = spots, t = 15.0, owed = null if planned else w.guess.owe(_cost)}); Net.send("tablet_lay", [_what, at, turns, true] if planned else [_what, at, turns]); w.hud.refresh()
func _let_go(a: Dictionary) -> void: _asked.erase(a); a.g.queue_free(); w.guess.spare(a.owed)
## The host is through with this one, or will not lay it after all: too dear, too far, nothing free, the tablet gone.
func _drop_asked(tablet: int, where: Array) -> void: for a in _asked: if a.id == tablet and a.where == where: _let_go(a); return
## d: laid, left out, seconds to take it back, which one, and where. Nothing laid and nothing left out: it was taken back before it was done.
func _laid(d: Array) -> void:
	_drop_asked(d[3], d[4])
	_back = d[2]; _redraw(); if d[1] > 0: w.hud.toast("%d laid, %d left out" % [d[0], d[1]])
func _pieces(d: Array) -> void:
	var rows: Variant = bytes_to_var((d[0] as PackedByteArray).decompress(mini(d[1], 1 << 20), FileAccess.COMPRESSION_DEFLATE)); if not rows is Array or rows.is_empty(): return
	for r in rows:
		var b := [r[0], r[1], r[2], r[3], float(Data.BUILDINGS[r[1]].hp), r[4], r[5]]; w.guess.confirm(b); w.placed(b, false); var s := _spot(r[1], r[2], r[3])
		for a in _asked: if a.at.has(s): a.g.hide_piece(a.at[s])
	for a in _asked: a.g.send()
	var f: Factory.B = w.fac.all[rows[0][0]]; Sfx.play("build", w.terrain.at(f.center()))
var _back := 0.0   ## seconds in which what you laid last can be taken back
func _take_back() -> void: _back = 0.0; Net.send("tablet_back"); _redraw()

# ---------------------------------------------------------------- what it costs, beside the crosshair
var _card: PanelContainer; var _lines := {}; var _cannot: Label; var _lower: Label; var _as_plan: Label; var _offer: Control; var _shake := 0.0   ## _lines: item -> [row, have and need, what is short]
func _make_card() -> void:
	_card = UI.card(10); _card.mouse_filter = Control.MOUSE_FILTER_IGNORE; var v := UI.v(5); _card.add_child(v); var used := {}; for k in Data.BUILDINGS: used.merge(Data.BUILDINGS[k].cost)
	for k in Data.ITEMS:
		if not used.has(k): continue
		var h := UI.h(8); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(UI.Chip.make(k, 18)); var l := [h, UI.label("", 14), UI.label("", 14, UI.BAD, "body", 600)]; h.add_child(l[1]); h.add_child(l[2]); v.add_child(h); _lines[k] = l
	_cannot = UI.label("", 14, UI.BAD); v.add_child(_cannot); _lower = UI.label("", 14, UI.DIM); v.add_child(_lower); _as_plan = UI.label("As a plan", 14, UI.EYES, "body", 600); v.add_child(_as_plan); _offer = UI.Keys.make("{swap} lays it as a plan", 14); v.add_child(_offer); w.hud._pin(_card, 0.5, 0.5, Vector2(84, 0), Vector2.ZERO); _card.grow_vertical = Control.GROW_DIRECTION_BOTH; _card.visible = false
func _show_card() -> void:
	var dry := false
	for k in _lines:
		var l: Array = _lines[k]; var need: int = _cost.get(k, 0); l[0].visible = need > 0; if need == 0: continue
		var have: int = w.have(k); l[1].text = "%s / %s" % [UI.short(have), UI.short(need)]; dry = dry or have < need; l[1].add_theme_color_override("font_color", UI.BONE if have >= need or planned else UI.BAD); l[2].visible = have < need and not planned; l[2].text = "%s short" % UI.short(need - have)
	_cannot.visible = _red > 0; _cannot.text = "%d cannot stand here" % _red; _lower.visible = _lowered > 0; _lower.text = "%d laid a tier lower" % _lowered; _as_plan.visible = planned; _offer.visible = dry and not planned; _card.modulate.a = 1.0 if _cost or _red else 0.0; _card.reset_size()
func _shake_on(dt: float) -> void:
	if _shake <= 0.0: return
	_shake -= dt; for k in _lines: var l: Array = _lines[k]; if l[0].visible and l[2].visible: l[0].position.x = sin(_shake * 60.0) * 5.0 * maxf(0.0, _shake / 0.3)

# ---------------------------------------------------------------- carving from above
var _frame := Node3D.new(); var _size: UI.Plate; var _size_l: Label; var _frame_m := StandardMaterial3D.new()
var _drawn := false; var _from := Vector2i.ZERO; var _rect := Rect2i(); var _n := 0; var _new := Rect2i()   ## _drawn: the button is down. _new: waits for its name
func _make_frame() -> void:
	_frame_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _frame_m.no_depth_test = true; var box := BoxMesh.new(); box.material = _frame_m
	for i in 4: var m := MeshInstance3D.new(); m.mesh = box; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _frame.add_child(m)
	_frame.visible = false; add_child(_frame); _size = UI.tag(Vector4(14, 6, 14, 7)); _size.mouse_filter = Control.MOUSE_FILTER_IGNORE; _size_l = UI.label("", 15, UI.BONE, "num", 600); _size.add_child(_size_l); _size.visible = false; w.hud._pin(_size, 0, 0, Vector2.ZERO, Vector2.ZERO)
var _rose := false   ## the view from above is there only for the pattern and goes with it
func _rise() -> void: if not w.player.overview: _rose = true; w.player.sky.show(true)
func _carve() -> void: unhang(true); w.hud.close(); w.player.set_build(""); _rise(); mode = CARVE; _rect = Rect2i(); _n = 0
## Carving again what one of the garden's holds. Esc or the right button leaves it as it is.
func _carve_anew(tablet: int) -> void: _carve(); _redraw_id = tablet
func _outline() -> void:
	var c := w.player.cursor; if not c.is_finite() and not _drawn: _frame.visible = false; return
	if c.is_finite():
		var to := Factory.tile(c); var a := _from if _drawn else to; var far := Vector2i.ONE * (int(Data.TABLET.side) - 1); to = a + (to - a).clamp(-far, far); var r := Rect2i(a.min(to), (to - a).abs() + Vector2i.ONE)
		if r != _rect: _rect = r; _n = Pattern.take(w.fac, r).rows.size() if _drawn else 0; _enclose()
	_frame.visible = true; _size.visible = _drawn; if not _drawn: return
	_pin_size()
## With frame generation the view turns in every frame, the world does not: what hangs on a place in it follows the view.
func _process(_dt: float) -> void: if _size.is_visible_in_tree() and w.between and not w.between.fresh: _pin_size()
func _pin_size() -> void:
	var cam := w.player.cam; var top := Vector3.ZERO; var d := -1.0   # on the side away from you, where it hides nothing
	for q in [Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0, 0.5), Vector2(1, 0.5)]: var e: Vector2 = (Vector2(_rect.position) + Vector2(_rect.size) * q) * 2.0; var o := Vector3(e.x, _high + 1.0, e.y); var far := o.distance_squared_to(cam.global_position); if far > d: d = far; top = o
	_size.reset_size(); _size.position = (cam.unproject_position(top) - _size.size * Vector2(0.5, 1.0)).clamp(Vector2.ZERO, w.hud.root.size - _size.size)
var _high := 0.0
func _enclose() -> void:
	var a := Vector2(_rect.position) * 2.0; var s := Vector2(_rect.size) * 2.0; _high = -1e9; for y in _rect.size.y + 1: for x in _rect.size.x + 1: _high = maxf(_high, w.terrain.height(a.x + x * 2.0, a.y + y * 2.0))
	_high += 0.15; _frame_m.albedo_color = FREE if _n <= Data.TABLET.pieces else Color(RED, 1.0); _size_l.text = "%d x %d   %d / %d" % [_rect.size.x, _rect.size.y, _n, Data.TABLET.pieces]; _size_l.add_theme_color_override("font_color", UI.BONE if _n <= Data.TABLET.pieces else UI.BAD)
	for i in 4: var along := i < 2; var m: Node3D = _frame.get_child(i); m.scale = Vector3(s.x + 0.3 if along else 0.3, 0.08, 0.3 if along else s.y - 0.3); m.position = Vector3(a.x + (s.x * 0.5 if along else s.x * (i - 2)), _high, a.y + (s.y * i if along else s.y * 0.5))

# ---------------------------------------------------------------- the list
var _soon: Array = []; var _name := ""; var _pasted := 0.0   ## _soon: what you carved or pasted and the host has not told of yet: {t, tablet}
var _came := false   ## one was unpacked just now, up to 5 ms. Its picture takes 2 more and waits for the next frame
var _then := []; var _reading := 0; var _read_t := 0.0; var _loose := {}   ## _then: [id, what waits for this one]. _loose: known from your own copy only
func _hear(now: Array) -> void:
	if now == heads and _soon.is_empty(): return   # what you did yourself is on the page already
	var had := {}; for h in heads: had[h[0]] = true
	var lay := 0
	for h in now: if not had.has(h[0]) and _soon and h[2] == w.my_stat()[1]: var s: Dictionary = _soon.pop_front(); bodies[h[0]] = s.tablet; _loose[h[0]] = true; if s.get("lay", false): lay = h[0]   # its plan stays in sight until the real one is here
	heads = now; for k in bodies.keys(): if _head_of(k).is_empty(): bodies.erase(k); _loose.erase(k); if _hangs(k): unhang()
	for h in heads: if bodies.has(h[0]) and bodies[h[0]].name != h[1]: bodies[h[0]].name = h[1]
	if lay and mode == NONE and w.player.build == "" and (w.hud.win == null or w.hud.tab == "tablets"): hang.call_deferred(lay)
	_redraw()
## Somebody carved it anew: what you knew of it is no more. What you carved yourself is in sight already, and is read once more.
func _anew(tablet: int) -> void:
	if _hangs(tablet): unhang()
	if _reading == tablet: _reading = 0
	if tablet == _redrawn: _redrawn = 0; _loose[tablet] = true
	else: bodies.erase(tablet); _loose.erase(tablet)
	_redraw()
	if _reading == 0 and (not bodies.has(tablet) or _loose.has(tablet)) and not _head_of(tablet).is_empty(): _read(tablet)
func _drawn_anew(tablet: int, rect: Rect2i) -> void:
	var h := _head_of(tablet); if h.is_empty(): return
	var t := Pattern.take(w.fac, rect); t.name = h[1]; h[3] = t.size.x; h[4] = t.size.y; h[5] = t.rows.size(); bodies[tablet] = t; _loose[tablet] = true; _redrawn = tablet; Net.send("tablet_redraw", [tablet, rect])
func _head_of(tablet: int) -> Array:
	for h in heads: if h[0] == tablet: return h
	return []
## Bodies come one a second, the newest first, so that nobody waits for one when they want it. What you press on comes at once.
func _read_on(dt: float) -> void:
	_read_t -= dt; if _read_t > (-4.0 if _reading else 0.0): return
	_reading = 0; for i in range(heads.size() - 1, -1, -1): var k: int = heads[i][0]; if (not bodies.has(k) or _loose.has(k)) and not _hangs(k): _read(k); return
func _hangs(tablet: int) -> bool: return mode == HANG and _what == tablet
func _read(tablet: int) -> void: _reading = tablet; _read_t = 1.0; Net.send("tablet_read", [tablet])
func _need(tablet: int, f: Callable) -> void:
	if bodies.has(tablet): f.call()
	else: _then = [tablet, f]; _read(tablet)
func _body(d: Array) -> void:
	_came = true
	var t: Dictionary = Pattern.unpack((d[1] as PackedByteArray).decompress(Data.TABLET.raw, FileAccess.COMPRESSION_DEFLATE))[0]; if _reading == d[0]: _reading = 0
	if t.is_empty() or _head_of(d[0]).is_empty(): return
	if _hangs(d[0]): return   # never changed under your hands. It is read once more after that
	bodies[d[0]] = t; Plan.due.append([t, null]); _loose.erase(d[0]); var p: Variant = _plans.get(d[0]); if is_instance_valid(p): p.show_plan(t)
	if _then and _then[0] == d[0]: var f: Callable = _then[1]; _then = []; f.call()

func page() -> Array: return ["tablets", "Tablets"]
func page_size() -> Vector2: return Vector2(1056, 660)
func _redraw() -> void: if w.hud.win and w.hud.tab == "tablets" and _new.size.x == 0: w.hud._rebuild()
var _plans := {}; var _win: Control   ## id -> Plan on the page, and the window it is on
static var _tab := 0; static var _folder := ""   ## which tab was open, and the folder of the shelf, while the game runs. "": all
var shelf := Shelf.new(); var _query := ""; var _moving := ""; var _redraw_id := 0; var _redrawn := 0   ## _moving: the file whose folders are shown
var _slabs := []; var _nothing: Label; var _held := []; var _again: LineEdit   ## _slabs: [control, name, folder]. _held: [which field, text, caret] under your hands when the page is made anew
func _exit_tree() -> void: shelf.settle()
func draw_page(c: Control) -> void:
	var hud = w.hud; var r := UI.h(10)
	var fresh: bool = hud.cur.is_empty() or hud.cur.tab != "tablets"
	if fresh:
		_query = ""; _moving = ""; _held = []
		if _tab == 1: shelf.look()   # files may have been dropped in
	else: _hold_typing()
	_win = c.get_parent(); _slabs = []; _again = null
	if _back > 0.0:
		var b := UI.button("Take back   %d" % ceilf(_back), _take_back, true); r.add_child(b)
		hud.live.append(func(): b.text = "Take back   %d" % ceilf(_back); b.visible = _back > 0.0)
	var carve: Button = null
	if _tab == 0: carve = UI.button("Carve new", _carve); carve.disabled = not _aground(); r.add_child(carve)
	r.add_child(UI.button("Paste", _paste if _tab == 0 else _paste_shelf))
	r.add_child(hud._count("%d / %d" % ([heads.size(), Data.TABLET.list] if _tab == 0 else [shelf.all().size(), Data.TABLET.shelf]))); hud._head(c, "Tablets", r); if _new.size.x and _tab == 0: _name_it(c)
	var plans: Feature = w.feature("plans"); var none := heads.is_empty() and _soon.is_empty() if _tab == 0 else shelf.all().is_empty()
	if none and _tab == 0 and _new.size.x == 0: _win.set_meta("first", carve)   # on a controller: what there is to do
	var row := UI.h(10); c.add_child(row); var tabs := UI.tabs(["This garden", "Your shelf"], _tab, _turn_to); tabs.set_meta("main", true); row.add_child(tabs); row.add_child(UI.gap())
	if not none: var e := _field(_query, "Search", "search", 236); e.text_changed.connect(_search); e.gui_input.connect(_escape.bind(e)); row.add_child(e)
	_nothing = null
	if _tab == 1: _draw_shelf(c, none)
	elif none and _new.size.x == 0: c.add_child(UI.label("Carve what you have built, and build it again.", 16, UI.DIM))
	if _tab == 1 or none and plans.shown().is_empty(): return
	_plans.clear(); var body := UI.v(12); hud._scroll(c, body, Vector2(976, 340)); plans.section(body); _nothing = UI.label("Nothing is called that", 15, UI.DIM); body.add_child(_nothing); var g := UI.grid(2, 12); body.add_child(g); var all := heads.duplicate(); all.reverse(); _filter(); hud._rows(_soon.map(func(s): return s.tablet) + all, func(h): _slabbed(g, _grey(h) if h is Dictionary else _tablet(h), h.name if h is Dictionary else h[1], ""))
func _turn_to(i: int) -> void:
	_tab = i; _query = ""; _moving = ""; _new = Rect2i()
	if i == 1: shelf.look()
	w.hud._rebuild()
# ---------------------------------------------------------------- searching and typing
## A field of this page: it keeps what is typed in it when the page is made anew.
func _field(text: String, hint: String, which: String, wide: float) -> LineEdit:
	var e := UI.edit(text, hint, func(_t): pass, wide); e.set_meta("key", which)
	if _held and _held[0] == which: e.text = _held[1]; _again = e
	return e
func _hold_typing() -> void:
	_held = []
	if is_instance_valid(_win): for e: LineEdit in _win.find_children("*", "LineEdit", true, false): if e.has_meta("key") and e.is_editing(): _held = [e.get_meta("key"), e.text, e.caret_column]
## Once the new window is up, you go on typing.
func _refocus() -> void:
	if not is_instance_valid(_again) or not _again.is_visible_in_tree(): return
	_again.grab_focus(); _again.edit(); _again.caret_column = _held[2]; _again = null; _held = []
func _search(text: String) -> void: _query = text; _filter()
func _escape(ev: InputEvent, e: LineEdit) -> void:
	if not (ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_ESCAPE): return
	e.accept_event()
	if e.text != "": e.text = ""; _search("")
	else: w.hud.close()
func _fits(name: String, folder: String) -> bool:
	var q := _query.strip_edges().to_lower(); return q == "" or name.to_lower().contains(q) or folder.to_lower().contains(q)
## What is shown is only hidden or shown again, so that the field keeps the focus.
func _filter() -> void:
	for q in _slabs: if is_instance_valid(q[0]): q[0].visible = _fits(q[1], q[2])
	var names: Array = heads.map(func(h): return [h[1], ""]) + _soon.map(func(s): return [s.tablet.name, ""]) if _tab == 0 else _shown().map(func(e): return [e.name, e.folder])
	if is_instance_valid(_nothing): _nothing.visible = not names.is_empty() and not names.any(func(q): return _fits(q[0], q[1]))
func _slabbed(g: Control, slab: Control, name: String, folder: String) -> void: g.add_child(slab); slab.visible = _fits(name, folder); _slabs.append([slab, name, folder])

# ---------------------------------------------------------------- the garden's list
## A name for what the frame lay around.
func _name_it(c: Control) -> void:
	var t := Pattern.take(w.fac, _new); var p := UI.card(12, true); c.add_child(p); var r := UI.h(16); p.add_child(r); r.add_child(Plan.of(t)); var v := UI.v(12); v.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(v); v.add_child(_pieces_of(t.rows.size()))
	var h := UI.h(10); v.add_child(h); var e := _field("", "Name", "new", 380); e.max_length = Data.TABLET.letters; e.text_changed.connect(func(x): _name = x); h.add_child(e); _name = e.text; var done := func(_x := "") -> void: _name_done(t)
	e.text_submitted.connect(done); h.add_child(UI.button("Carve", done, true)); _win.set_meta("first", e); if not Pad.on: e.grab_focus.call_deferred()
func _name_done(t: Dictionary) -> void:
	var r := _new; _new = Rect2i(); t.name = Pattern.clean(_name); _expect(t); Net.send("carve", [_name, r]); _redraw()
func _expect(t: Dictionary) -> void: if heads.size() < Data.TABLET.list: _soon.append({t = 5.0, tablet = t})
func _pieces_of(n: int) -> Label: return UI.label("1 piece" if n == 1 else "%d pieces" % n, 14, UI.DIM)
func _name_of(t: String) -> Label: var l := UI.label(t, 17, UI.BONE, "body", 600); l.custom_minimum_size.x = 268; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; return l
## The name as a field that renames. It is done when you press Enter or go elsewhere, and an empty one stays as it was.
func _title(name: String, which: String, set_: Callable) -> LineEdit:
	var e := _field(name, "", which, 268); e.max_length = Data.TABLET.letters
	var done := func() -> void:
		var t := Pattern.clean(e.text) if e.text.strip_edges() else name
		if t == name: e.text = name
		else: name = t; e.text = t; set_.call(t)
	e.text_submitted.connect(func(_t): e.release_focus()); e.focus_exited.connect(done); e.set_meta("done", func(_t): done.call()); return e
func _slab(n: Control, pieces: int, by: String, plan: Plan) -> Array:
	var p := UI.card(12); p.custom_minimum_size = Vector2(476, 0); var r := UI.h(14); p.add_child(r); r.add_child(plan); var v := UI.v(6); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(v)
	v.add_child(n); var h := UI.h(12); v.add_child(h); h.add_child(_pieces_of(pieces)); if by: h.add_child(UI.label(by, 14, UI.EYES))
	v.add_child(UI.gap()); var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 8); f.add_theme_constant_override("v_separation", 8); v.add_child(f); return [p, v, f]
func _grey(t: Dictionary) -> Control: var q := _slab(_name_of(t.name), t.rows.size(), w.my_stat()[1], Plan.of(t)); q[0].modulate.a = 0.5; return q[0]
func _tablet(h: Array) -> Control:
	var k: int = h[0]; _plans[k] = Plan.of(bodies.get(k, {})); var q := _slab(_title(h[1], "name%d" % k, _call.bind(k)) if h[8] else _name_of(h[1]), h[5], h[2], _plans[k]); var a: Control = q[2]
	var lay := _do("Lay", hang.bind(k), true); lay.disabled = not _aground(); a.add_child(lay); if h == heads[-1] and not _win.has_meta("first"): _win.set_meta("first", lay)
	if h[7] and h[7] != w.my_id: a.add_child(UI.label("In %s's hands" % w.stat(h[7])[1], 14, UI.DIM))
	elif up == k: a.add_child(_do("Put it down", _put_down))
	else: a.add_child(_do("Take it up", _take_up.bind(k)) if h[6] else _do("Carve the stone again", _kneel.bind(k)))
	var keep := UI.button("Keep", func(): pass, false, 13); keep.pressed.connect(func(): _need(k, _keep.bind(k, keep))); a.add_child(keep); w.hud.live.append(_kept.bind(k, keep)); _kept(k, keep)
	var copy := UI.button("Copy text", func(): pass, false, 13); copy.pressed.connect(func(): _need(k, _copy.bind(k, copy))); a.add_child(copy)
	var again := UI.button("Redraw", _carve_anew.bind(k), false, 13); again.disabled = not h[8] or not _aground(); a.add_child(again)
	var gone := UI.button("Erase", func(): pass, false, 13); gone.disabled = not h[8]; gone.pressed.connect(_erase.bind(k, gone)); a.add_child(gone); return q[0]
func _do(t: String, f: Callable, first := false) -> Button: var b := UI.button(t, f, first, 13); b.disabled = not _afoot(); return b
func _call(name: String, tablet: int) -> void:
	var h := _head_of(tablet); if h.is_empty(): return
	h[1] = name; if bodies.has(tablet): bodies[tablet].name = name
	Net.send("tablet_name", [tablet, name]); _redraw.call_deferred()
func _keep(tablet: int, b: Button) -> void:
	if not shelf.put(bodies[tablet], _folder): _not_kept()
	if is_instance_valid(b): _kept(tablet, b)
func _kept(tablet: int, b: Button) -> void:
	var on := bodies.has(tablet) and shelf.has(bodies[tablet]); b.text = "Kept" if on else "Keep"; b.disabled = on
func _not_kept() -> void: w.hud.toast("Could not keep it: %s" % shelf.trouble, "bad")
func _copy(tablet: int, b: Button) -> void: _copied(bodies[tablet], b)
func _copied(t: Dictionary, b: Button) -> void:
	DisplayServer.clipboard_set(Pattern.to_text(t)); if not is_instance_valid(b): return
	b.text = "Copied"; var tw := b.create_tween(); tw.tween_interval(2.0); tw.tween_callback(func(): b.text = "Copy text")
func _erase(tablet: int, b: Button) -> void:
	if b.text != "Erase?": b.text = "Erase?"; return
	if up == tablet: _have(0)
	Net.send("tablet_erase", [tablet]); _hear(heads.filter(func(h): return h[0] != tablet))
func _paste() -> void:
	if _pasted > 0.0: return
	var x := DisplayServer.clipboard_get(); var t: Dictionary = Pattern.from_text(x)[0]; if t.is_empty(): w.hud.toast("This is no tablet", "bad"); return
	_pasted = Data.TABLET.paste + 0.3; _expect(t); Net.send("tablet_paste", [x]); _redraw()   # the host takes one a second

# ---------------------------------------------------------------- your shelf
func _shown() -> Array: return shelf.all().filter(func(e): return _folder == "" or e.folder == _folder)
func _draw_shelf(c: Control, none: bool) -> void:
	var folders := shelf.folders(); if not _folder in folders: _folder = ""
	if shelf.reading() and none: c.add_child(UI.label("Reading your shelf", 16, UI.DIM)); return
	if none: c.add_child(UI.label("Keep a tablet of any garden, or paste one here.", 16, UI.DIM)); return
	if folders:
		var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 6); f.add_theme_constant_override("v_separation", 6); c.add_child(f)
		for n: String in [""] + folders: f.add_child(UI.button(Pattern.seen(n) if n else "All", _open_folder.bind(n), n == _folder, 13))
	var body := UI.v(12); w.hud._scroll(c, body, Vector2(976, 300)); _nothing = UI.label("Nothing is called that", 15, UI.DIM); body.add_child(_nothing); var g := UI.grid(2, 12); body.add_child(g); _filter()
	w.hud._rows(_shown().map(func(e): return e.file), func(file): var e := shelf.find(file); if e: _slabbed(g, _mine_slab(e), e.name, e.folder))
func _open_folder(n: String) -> void: _folder = n; _moving = ""; w.hud._rebuild()
func _mine_slab(e: Dictionary) -> Control:
	var file: String = e.file; var t: Dictionary = e.tablet
	var q := _slab(_title(e.name, file, _call_mine.bind(file)), t.rows.size(), Pattern.seen(e.folder) if _folder == "" else "", Plan.of(t)); var a: Control = q[2]
	var lay := _do("Lay", _lay_mine.bind(file), true); lay.disabled = not _aground(); a.add_child(lay); if not _win.has_meta("first"): _win.set_meta("first", lay)
	var here := UI.button("Carve here", _carve_here.bind(file), false, 13); a.add_child(here); w.hud.live.append(_there.bind(t, here)); _there(t, here)
	a.add_child(UI.button("Move", _open_move.bind(file), _moving == file, 13))
	var copy := UI.button("Copy text", func(): pass, false, 13); copy.pressed.connect(func(): _copied(t, copy)); a.add_child(copy)
	var gone := UI.button("Erase", func(): pass, false, 13); gone.pressed.connect(_erase_mine.bind(file, gone)); a.add_child(gone)
	if _moving == file:
		var m := HFlowContainer.new(); m.add_theme_constant_override("h_separation", 6); m.add_theme_constant_override("v_separation", 6); q[1].add_child(UI.line()); q[1].add_child(m)
		for n: String in shelf.folders(): if n != e.folder: m.add_child(UI.button(Pattern.seen(n), _move.bind(file, n), false, 13))
		if e.folder: m.add_child(UI.button("No folder", _move.bind(file, ""), false, 13))
		var into := _field("", "New folder", "folder", 160); into.max_length = Data.TABLET.letters; m.add_child(into)
		into.text_submitted.connect(func(x): if x.strip_edges(): _move(file, x)); into.set_meta("done", func(x): if x.strip_edges(): _move(file, x))
	return q[0]
func _open_move(file: String) -> void: _moving = "" if _moving == file else file; w.hud._rebuild()
func _move(file: String, folder: String) -> void:
	if not shelf.move(file, folder): _not_kept()
	_moving = ""; _redraw.call_deferred()
func _call_mine(name: String, file: String) -> void:
	if not shelf.rename(file, name): _not_kept()
	_redraw.call_deferred()
func _erase_mine(file: String, b: Button) -> void:
	if b.text != "Erase?": b.text = "Erase?"; return
	if not shelf.erase(file): w.hud.toast("Could not erase it: %s" % shelf.trouble, "bad")
	_redraw()
func _paste_shelf() -> void:
	var q := Pattern.from_text(DisplayServer.clipboard_get()); if q[0].is_empty(): w.hud.toast("This is no tablet", "bad"); return
	if not shelf.put(q[0], _folder): _not_kept(); return
	if q[1]: w.hud.toast("1 unknown piece left out" if q[1] == 1 else "%d unknown pieces left out" % q[1])
	_redraw()
## The one of the garden's that is the very same as this one, or 0. A head that fits is read, if it has not been.
func _in_garden(t: Dictionary) -> int:
	for h in heads:
		if h[1] != t.name or h[3] != t.size.x or h[4] != t.size.y or h[5] != t.rows.size(): continue
		if bodies.has(h[0]) and Shelf.same(bodies[h[0]], t): return h[0]
		if not bodies.has(h[0]) and _reading == 0: _read(h[0])
	return 0
func _coming(t: Dictionary) -> Dictionary:
	for s in _soon: if Shelf.same(s.tablet, t): return s
	return {}
## Whether the garden has it: then the button says so and does nothing.
func _there(t: Dictionary, b: Button) -> void:
	var on := _in_garden(t) != 0 or not _coming(t).is_empty(); b.text = "In this garden" if on else "Carve here"; b.disabled = on or w.player.dead
## Into the garden's list. lay: hang it as soon as the host has told of it, which on the host's own machine is at once.
func _carve_here(file: String, lay := false) -> void:
	var e := shelf.find(file); if e.is_empty() or _pasted > 0.0 or w.player.dead: return
	if heads.size() + _soon.size() >= Data.TABLET.list: w.hud.toast("%d tablets are carved. Erase one first" % Data.TABLET.list, "bad"); return
	_pasted = Data.TABLET.paste + 0.3; var t: Dictionary = e.tablet.duplicate(); _expect(t); if lay: _soon[-1].lay = true
	Net.send("tablet_paste", [Pattern.to_text(t)]); _redraw.call_deferred()
## Hangs the garden's own if it is there, else carves it here first and hangs it as soon as the host has told of it.
func _lay_mine(file: String) -> void:
	var e := shelf.find(file); if e.is_empty(): return
	var t: Dictionary = e.tablet; var k := _in_garden(t); if k: hang(k); return
	var on := _coming(t)
	if on: on.lay = true
	else: _carve_here(file, true)

## A pattern drawn from above.
class Plan extends Control:
	const CATS := {Base = UI.COPPER, Logistics = UI.WATER, Production = UI.SPICE, Farming = UI.GROWN, Manna = UI.AMBER, Power = UI.GOOD, Trade = UI.STONE, Serpents = UI.RUST, Defence = UI.BAD, Faith = UI.EYES}
	const WIDE := Vector2(150, 110)
	var t := {}
	static func of(tablet: Dictionary) -> Plan: var p := Plan.new(); p.custom_minimum_size = WIDE; p.size_flags_vertical = Control.SIZE_SHRINK_CENTER; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.t = tablet; return p
	func show_plan(tablet: Dictionary) -> void: t = tablet; queue_redraw()
	func _draw() -> void:
		draw_style_box(UI.box(UI.SUNK, 6, Vector2.ZERO, "down"), Rect2(Vector2.ZERO, size)); if t.is_empty(): return
		if t.has("picture"): draw_mesh(t.picture, null, Transform2D(0.0, (size - WIDE) * 0.5))
		else: due.append([t, self])
	static var due := []   ## [tablet, who waits for its picture or null]
	## One picture a frame, a large one takes 2 ms. Those not yet asked for are made beforehand.
	static func paint() -> void:
		while due:
			var q: Array = due.pop_front(); var new: bool = not q[0].has("picture"); picture(q[0]); if is_instance_valid(q[1]): q[1].queue_redraw()
			if new: return
	## All of it in one mesh that stays with the tablet. The page shows forty at once, and drawing piece by piece took 3 ms for each.
	static func picture(tablet: Dictionary) -> Mesh:
		if tablet.has("picture"): return tablet.picture
		var s := Vector2(tablet.size); var k := minf(minf((WIDE.x - 14.0) / s.x, (WIDE.y - 14.0) / s.y), 13.0); var o := (WIDE - s * k) * 0.5; var many := [[], [], []]; var air := minf(k * 0.08, 0.6); var thin := maxf(1.0, k * 0.2)   # floors, then machines, then walls
		for r in tablet.rows:
			var l := Pattern.layer(r[0]); var at := o + Vector2(r[1], r[2]) * k; var d: Dictionary = Data.BUILDINGS[r[0]]
			if l == 2: many[2].append([Rect2(at - Vector2(thin * 0.5, 0), Vector2(thin, k)) if r[3] == 0 else Rect2(at - Vector2(0, thin * 0.5), Vector2(k, thin)), UI.BONE if r[0] != "door" else UI.SPICE])
			elif l < 0: many[1].append([Rect2(at, Vector2.ONE * d.size * k).grow(-air), CATS.get(d.cat, UI.DIM)])
			else: many[0].append([Rect2(at, Vector2.ONE * d.size * k), UI.PIT.darkened(0.12)])
		var points := PackedVector2Array(); var colours := PackedColorArray(); var ends := PackedInt32Array(); var n := 0
		for part in many: for q in part:
			var b: Rect2 = q[0]; points.append_array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]); for i in 4: colours.append(q[1])
			ends.append_array([n, n + 1, n + 2, n, n + 2, n + 3]); n += 4
		var m := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = points; a[Mesh.ARRAY_COLOR] = colours; a[Mesh.ARRAY_INDEX] = ends; if n: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		tablet.picture = m; return m

# ---------------------------------------------------------------- the stone
var _said := 0; var _told := -1; var _slipped := 0.0; var _fell := 0.0; var _stood := true; var _knees := {}   ## _said: the last request about your hands, _told: the host's last word on them
func _have(tablet: int) -> void:
	_told = -1; if tablet and tablet != up: _weapon = w.player.weapon
	if up != tablet: up = tablet; _redraw()
## Your hands change now, whatever the line does.
func _hands(tablet: int, act: String, a := []) -> void:
	for h in heads: if h[7] == w.my_id: h[7] = 0
	var h := _head_of(tablet); if h: h[7] = w.my_id
	_have(tablet); _said = Net.sent + 1; Net.send(act, a)
func _take_up(tablet: int) -> void: w.hud.close(); _hands(tablet, "tablet_up", [tablet]); Sfx.play("cloth", w.player.pos)
func _put_down() -> void: _hands(0, "tablet_down"); Sfx.play("drop", w.player.pos)
const REACH := 2.6; const WIDE := 0.7   ## metres to a friend you can hand it to, and how far beside them you may look
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	if mode != NONE: return {use = ""}   # the pattern is in the way, and E does nothing by mistake
	if up == 0: return {}
	for k: int in w.ents.people:
		var q: Dictionary = w.ents.people[k]; if k == w.my_id or q.vehicle or q.worm or q.dead or not Sim.stands(q.on, q.seat) or q.anim >> 5 == STONE or w.player.pos.distance_to(q.pos) > REACH: continue
		var a: Vector3 = q.pos + Vector3.UP * 0.2; var g := Geometry3D.get_closest_points_between_segments(o, o + dir * 30.0, a, a + Vector3.UP * 1.7); if g[0].distance_to(g[1]) < WIDE: return {use = "give", id = k, text = "Give %s the tablets" % w.stat(k)[1]}
	return {}
func use(t: Dictionary) -> bool:
	if t.use == "give": w.player.gesture(Figures.USE); _hands(0, "tablet_give", [t.id]); Sfx.play("cloth", w.player.pos)
	return true
## Whoever comes down hard with the stone breaks it. The host is told, and tells everybody.
func _slip() -> void:
	var p := w.player; var hard := p.grounded and not _stood and _fell < -float(Data.TABLET.hard); _stood = p.grounded; _fell = p.vel.y; if not hard or up == 0: return
	_slipped = 3.0; var h := _head_of(up); if h: h[6] = false
	_break(p.pos, p.body_yaw); _hands(0, "tablet_slip")
## A broken one is carved anew on your knees. Whoever moves or jumps has to begin again, and it ends when a friend was quicker.
func _kneel(tablet: int) -> void:
	w.hud.close(); if up: _put_down()
	w.player.set_build(""); _knees = {id = tablet, at = w.player.pos, t = 0.0, tick = 0.0}; Net.send("tablet_kneel", [tablet])
func _kneel_on(dt: float) -> void:
	if _knees.is_empty(): return
	var p := w.player; _knees.t += dt; _knees.tick -= dt; var h := _head_of(_knees.id); if h.is_empty() or h[6] or not _afoot() or not p.grounded or p.act or p.pos.distance_to(_knees.at) > 1.0: p.kneel_t = 0.0; _knees = {}; return
	p.kneel_t = 0.2; if _knees.tick <= 0.0: _knees.tick = 1.1; Sfx.play("tablet_carve", p.pos); w.fx.burst("puff", p.pos + p.fwd() * 0.5 + Vector3.UP * 0.4)
	if _knees.t >= Data.TABLET.kneel: var k: int = _knees.id; _knees = {}; p.kneel_t = 0.0; h[6] = true; _take_up(k)
func _break(at_: Vector3, yaw: float) -> void:
	var from := at_ + Vector3(-sin(yaw) * 0.35, 1.15, -cos(yaw) * 0.35); Sfx.play("tablet_break", from); w.fx.burst("land", from); _shards[_next].fall(from, yaw); _next = (_next + 1) % POOL
const POOL := 3; var _shards: Array[Shards] = []; var _next := 0
## The pieces of one that broke. They fly apart, turn over, lie on their face and are gone into the grass after a while.
class Shards extends Node3D:
	class Piece:
		var node: MeshInstance3D; var home: Vector3; var v: Vector3; var axis: Vector3; var spin: float; var rest: Quaternion; var lies := 0.0; var hit := false
	const THICK := 0.016; const LIES := 20.0; const SINKS := 3.0
	var all: Array[Piece] = []; var age := 0.0; var w: World
	func _init() -> void:
		visible = false; for p in Mats.model("tablets"): var q := Piece.new(); q.node = MeshInstance3D.new(); q.node.mesh = p.mesh; q.home = p.xf.origin; add_child(q.node); all.append(q)
	func fall(from: Vector3, yaw: float) -> void:
		var b := Basis(Vector3.UP, yaw); visible = true; age = 0.0
		for p in all:
			var out := Vector3(p.home.x * 5.0 + randf_range(-0.3, 0.3), randf_range(0.1, 0.9), randf_range(-0.9, 0.2)); p.v = b * out.normalized() * randf_range(1.5, 3.0); p.node.transform = Transform3D(b, from + b * p.home); p.lies = 0.0; p.hit = false
			p.axis = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(); p.spin = randf_range(4.0, 9.0); p.rest = (Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI * (0.5 if randf() < 0.5 else -0.5))).get_rotation_quaternion()   # on one face or the other
	func step(dt: float) -> void:
		if not visible: return
		age += dt; if age > LIES + SINKS: visible = false; return
		for p in all:
			var o := p.node.position; var g: float = w.terrain.height(o.x, o.z); var k := w.fac.deck(o); if not is_nan(k): g = maxf(g, k)
			g += THICK
			if p.lies > 0.0:
				p.lies += dt; var q := p.node.quaternion.slerp(p.rest, minf(1.0, dt * 14.0)); p.node.quaternion = q; o.y = lerpf(o.y, g, minf(1.0, dt * 14.0)) if age < LIES else o.y - dt * 0.05
				p.node.position = o; continue
			p.v.y -= Player.G * dt; o += p.v * dt; p.node.basis = Basis(p.axis, p.spin * dt) * p.node.basis
			if o.y < g + 0.05 and p.v.y < 0.0:
				if p.hit: p.lies = 0.001
				p.hit = true; p.v = Vector3(p.v.x * 0.45, p.v.y * -0.22, p.v.z * 0.45); p.spin *= 0.5; o.y = maxf(o.y, g)
			p.node.position = o
