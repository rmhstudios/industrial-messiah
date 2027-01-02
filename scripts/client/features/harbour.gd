extends Feature
## The harbour: its window, with the friends, the loading of a ship and the bargaining, and the ship that lies at the quay. The rules are in
## `Harbour`, scripts/sim/parts/harbour.gd. What the site last said is told by the host, and seconds run on here in between.

const D := Data.SHIPS
const SLOW := 4.0                   ## seconds until the host must have taken a word of ours
const SEEN := 170.0                 ## metres a ship is followed out onto the river
const PACE := 4.5; const EASE := 1.8   ## metres in a second on the way, and how gently it casts off
var yard := {}; var lying := {}     ## goods from friends, ashore and still at the quay
var code := ""; var friends := []; var voyages := []; var waits := []; var trouble := ""; var landed := []
var _heard := 0                     ## when the site's word came, in ms
var _said := {}; var _said_at := 0  ## what we have just asked for: {do, id, name, cargo, pay}. Shown until the host says it itself
var at := ""                        ## what the window shows: "" the ships, a friend, or a voyage about whose price we talk
var left := {}; var right := {}     ## what is put into the two baskets: goods that go, and goods for them
var _typed := ""

# ---------------------------------------------------------------- the host's word
func hello(d: Dictionary) -> void: state(d); if d.has("known"): _hear(d)
func state(d: Dictionary) -> void: yard = d.get("yard", {}); lying = d.get("lying", {})
func on(m: String, d: Variant) -> bool:
	if m != "harbour": return false
	_said = {}; _hear(d); _redraw(); return true
func _hear(d: Dictionary) -> void:
	var k: Dictionary = d.known; code = k.get("code", ""); friends = k.get("friends", []); voyages = k.get("voyages", []); waits = d.waits; trouble = d.trouble; landed = d.landed; _heard = Net.ms()
	if at and _friend(at).is_empty() and not _voyage(at).get("state", "") == "open": at = ""
func _friend(id_: String) -> Dictionary: return Harbour.named(friends, id_)
func _voyage(id_: String) -> Dictionary: return Harbour.named(voyages, id_)
func _wait(v: Dictionary) -> float: return maxf(0.0, v.wait - (Net.ms() - _heard) / 1000.0)
func _all_waits() -> Array: return waits + ([_said] if _said else [])
func _asked(v: Dictionary) -> bool: return _all_waits().any(func(q): return q.id == v.id)
## Those that still have something to do with us.
func _under_way() -> Array: return voyages.filter(func(v): return not v.id in landed)
func _ask(what: String, a: Array, q := {}) -> void:
	if q: _said = q; _said_at = Net.ms()
	Net.send(what, a)

# ---------------------------------------------------------------- the ship at the quay
var _ship: Node3D; var _goods: Array = []; var _way: Curve3D; var _k := 1.0; var _in := true; var _which := ""; var _berth := Transform3D(); var _of := Vector3i.MAX; var _t := 0.0
## Whose ship lies there now: a friend's comes first. "": nobody's.
func _whose() -> String:
	for v: Dictionary in _under_way(): if v.side == "to" and v.state == "open" and _wait(v) <= 0.0: return v.id
	return "" if voyages.any(func(v): return v.side == "from" and not v.id in landed) or _all_waits().any(func(q): return q.do == "send") else "own"
func step(dt: float) -> void:
	if _said and Net.ms() - _said_at > SLOW * 1000.0: _said = {}; _redraw()
	var b: Factory.B = w.fac.station("harbour", w.player.p2())
	if b == null:
		if _ship: _ship.visible = false; _of = Vector3i.MAX; _which = ""
		return
	if _ship == null: _ship = Mats.node("tarshish"); add_child(_ship); _goods = _ship.get_children().filter(func(q): return q.name.begins_with("goods"))
	_t += dt; var key := Vector3i(b.pos.x, b.pos.y, b.rot)
	if key != _of: _of = key; _berth = _moor(b); _which = _whose(); _way = null; _k = 1.0; _in = true; _load()
	if _way: _k += dt * PACE * EASE / maxf(1.0, _way.get_baked_length())
	if _way and _k >= 1.0: _way = null; if not _in: _which = ""
	var to := _whose()
	if _way == null and to != _which:   # one casts off before the next one comes
		_in = _which == ""; if _in: _which = to; _load()
		_way = _course(-1.0 if _in else 1.0); _k = 0.0
	_ship.visible = _which != ""; if not _ship.visible or w.cam_pos().distance_to(_berth.origin) > 700.0: return
	_float()
func _load() -> void: for g: Node3D in _goods: g.visible = _which not in ["", "own"]
func _moor(b: Factory.B) -> Transform3D:
	var d: Vector2i = Factory.DIRS[b.rot]; var c := Factory.berth(b.pos, b.rot, b.size); var z := Vector3(-d.x, 0, -d.y); return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(c.x, w.terrain.level, c.y))
func _float() -> void:
	var x := _berth; var size_ := 1.0
	if _way:
		var long := _way.get_baked_length(); var s := long * (pow(_k, EASE) if not _in else pow(1.0 - _k, EASE)); var p := _way.sample_baked(s, true); var a := _way.sample_baked(maxf(0.0, s - 2.0), true); var z := _way.sample_baked(minf(long, s + 2.0), true)
		var bow := (z - a).normalized() * (-1.0 if _in else 1.0); var turn := smoothstep(0.0, 6.0, s); bow = (-_berth.basis.x).slerp(bow, turn) if bow.dot(-_berth.basis.x) > -0.99 else bow
		x = Transform3D(Basis(-bow, Vector3.UP, (-bow).cross(Vector3.UP)), p); size_ = smoothstep(long, long - 18.0, s)
	var sway := Basis(Vector3.RIGHT, sin(_t * 0.9) * 0.022) * Basis(Vector3.BACK, sin(_t * 0.63 + 1.0) * 0.011)
	_ship.transform = Transform3D(x.basis * sway * Basis.from_scale(Vector3.ONE * maxf(0.01, size_)), x.origin + Vector3.UP * (sin(_t * 1.1) * 0.05))
## The way along the river from the quay: with the bow for one that leaves, towards the stern for where one comes from.
func _course(side: float) -> Curve3D:
	var c := Curve3D.new(); c.bake_interval = 0.5; var p := Vector2(_berth.origin.x, _berth.origin.z); var h := Vector2(-_berth.basis.x.x, -_berth.basis.x.z) * side; c.add_point(_berth.origin)
	for i in int(SEEN / 4.0):
		var best := -INF; var to := h
		for k in range(-6, 7):
			var g := h.rotated(k * 0.075); var n := -absf(k) * 0.12; for m: float in [4.0, 8.0, 12.0, 18.0, 24.0]: for o: float in [-3.0, 0.0, 3.0]: var spot := p + g * m + g.orthogonal() * o; if w.terrain.wet(spot.x, spot.y): n += 1.0
			if n > best: best = n; to = g
		var q := p + to * 4.0; if not w.terrain.wet(q.x, q.y): break
		h = to; p = q; c.add_point(Vector3(p.x, w.terrain.level, p.y))
	if c.point_count == 1: c.add_point(_berth.origin - _berth.basis.x * side * 4.0)
	for i in c.point_count: var a := c.get_point_position(maxi(0, i - 1)); var z := c.get_point_position(mini(c.point_count - 1, i + 1)); c.set_point_in(i, (a - z) / 6.0); c.set_point_out(i, (z - a) / 6.0)
	return c
## Nobody walks or swims through a ship that lies still.
func round(p: Vector2, r: float) -> Vector2:
	if _ship == null or not _ship.visible or _way: return p
	var o := Vector2(_berth.origin.x, _berth.origin.z); if p.distance_squared_to(o) > 49.0: return p
	var x := Vector2(_berth.basis.x.x, _berth.basis.x.z); var c := o + x * clampf((p - o).dot(x), -3.4, 3.4); var d := p - c; var n := d.length(); return c + (d / n if n > 0.01 else x.orthogonal()) * (1.15 + r) if n < 1.15 + r else p
func warm(stand: Node3D) -> void: var n := Mats.node("tarshish"); n.scale = Vector3.ONE * 0.04; stand.add_child(n)

# ---------------------------------------------------------------- the window
func page_size() -> Vector2: return Vector2(1040, 640)
func _redraw() -> void: if w.hud.win and w.hud.tab == "harbour" and w.hud.cur: w.hud.renew()
func _go(id_: String) -> void: at = id_; left = {}; right = {}; w.hud.rebuild()
func draw_page(c: Control) -> void:
	w.hud.header(c, Data.BUILDINGS.harbour.name, w.hud.build_button("harbour")); var r := UI.h(22); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(r)
	var names := UI.v(6); names.custom_minimum_size.x = 226; r.add_child(names); _names(names)
	var v := UI.v(10); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(v); var why := _why(); if why: v.add_child(UI.wrap(UI.label(why, UI.NOTE, UI.BAD), 640))
	var f := _friend(at); var q := _voyage(at)
	if f: _loading(v, f)
	elif q: _bargain(v, q)
	else: _ships(v)
func _why() -> String:
	match trouble:
		"": return ""
		"server": return "Ships cannot reach a world on a dedicated server. One of the players has to host it."
		"sign_in": return "Sign in with RMH Studios in the main menu, and ships can sail." if Net.sim else "Ships sail once the host has signed in with RMH Studios."
	return trouble
func _names(v: Control) -> void:
	v.add_child(_name("", "Ships", "")); if friends: v.add_child(UI.line())
	var l := UI.v(6); var s := UI.scroll(l, Vector2(226, 250)); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(s)
	for f: Dictionary in friends: l.add_child(_name(f.id, f.name, f.owner))
	if friends.size() < D.friends:
		var e := UI.edit(_typed, "A friend's code", func(t): _typed = t, 226); e.max_length = 40; v.add_child(e); var add := func(_x := "") -> void: _add()
		e.text_submitted.connect(add); var b := UI.button("Add friend", add); v.add_child(b); w.hud.live.append(func(): b.disabled = not _here() or _typed.strip_edges() == "" or trouble != ""); w.hud.live.back().call()
	if code:
		v.add_child(UI.line()); var h := UI.h(8); v.add_child(h); var t := UI.v(0); h.add_child(t); t.add_child(UI.label("Your code", UI.NOTE, UI.DIM)); t.add_child(UI.label(code, UI.LEAD, UI.BONE, "body", 600)); h.add_child(UI.gap())
		var b := UI.button("Copy", func(): pass, false, UI.NOTE); b.pressed.connect(func(): DisplayServer.clipboard_set(code); b.text = "Copied"); h.add_child(b)
func _add() -> void: if _typed.strip_edges() and _here(): _ask("ship_friend", [_typed.strip_edges()]); _typed = ""; w.hud.rebuild()
func _name(id_: String, t: String, owner_: String) -> Button:
	var on_ := id_ == at or id_ == "" and _friend(at).is_empty(); var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(212, 54 if owner_ else 42); UI.faces(b, on_); b.pressed.connect(func(): Sfx.play("click"); _go(id_)); if on_: w.hud.making.win.set_meta("first", b)
	var r := UI.v(0); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.alignment = BoxContainer.ALIGNMENT_CENTER; r.offset_left = 12; r.offset_right = -10; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(r)
	for q in [[t, 15, UI.BONE, 600 if on_ else 400], [owner_, 13, UI.DIM, 400]]:
		if q[0] == "": continue
		var l := UI.label(q[0], q[1], q[2], "body", q[3]); l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; r.add_child(l)
	return b
func _here() -> bool: return w.hud.off("harbour") == 0.0
## Goods in a row, each with its name under the mouse. "nothing" for none.
static func _row(goods: Dictionary, short_of := {}) -> Control:
	var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 12); f.add_theme_constant_override("v_separation", 4); f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k: String in goods: var h := UI.h(4); h.add_child(UI.Chip.make(k, 20)); h.add_child(UI.label(Hues.lack(UI.short(goods[k]), k in short_of), UI.NOTE, UI.BAD if k in short_of else UI.BONE)); h.tooltip_text = Data.ITEMS[k].name; f.add_child(h)
	if goods.is_empty(): f.add_child(UI.label("nothing", UI.NOTE, UI.DIM))
	return f

# ---- ships under way
func _ships(v: Control) -> void:
	var l := UI.v(8); if lying or yard: l.add_child(_quay())
	for q: Dictionary in _all_waits(): if q.do == "send": var p := UI.card(12); p.modulate.a = 0.6; var c := UI.v(4); p.add_child(c); c.add_child(_deal("To " + q.name, "Casts off")); c.add_child(_trade("Carries", q.cargo, "for", q.pay)); l.add_child(p)
	var all := _under_way(); all.sort_custom(func(a, b): return _rank(a) < _rank(b)); for q: Dictionary in all: l.add_child(_card(q))
	if l.get_child_count() == 0 and trouble == "": v.add_child(UI.wrap(UI.label("Give a friend your code or enter theirs. Then either of you can send ships, even while nobody is home." if friends.is_empty() else "Choose a friend to load a ship for.", UI.TEXT, UI.DIM), 660))
	w.hud.add_scroll(v, l, Vector2(720, 470))
## What waits for us comes first.
func _rank(v: Dictionary) -> int: return 0 if v.state == "open" and v.turn == v.side and _wait(v) <= 0.0 else 1
func _quay() -> Control:
	var p := UI.card(12); var c := UI.v(6); p.add_child(c)
	for q in [["At the quay", lying], ["Carried ashore", yard]]:
		if q[1].is_empty(): continue
		var h := UI.h(12); c.add_child(h); var t := UI.label(q[0], UI.NOTE, UI.DIM); t.custom_minimum_size.x = 120; h.add_child(t); h.add_child(_row(q[1]))
	var note := UI.label("", UI.NOTE, UI.DIM); c.add_child(note); var made := [_heap()]
	w.hud.live.append(func(): note.text = "The rest arrives in %s" % UI.clock(Harbour.worth(lying) / Data.ashore(w.st.level, w.crew) * 60.0) if lying else "For building, crafting and learning only"; if made[0] != _heap(): made[0] = _heap(); _redraw.call_deferred()); w.hud.live.back().call(); return p
func _heap() -> Array: return [lying, yard].map(func(d): return d.keys().map(func(k): return [k, UI.short(d[k])]))
## The name of a garden, as much of it as there is room for.
static func _title(t: String, size_ := 16) -> Label: var l := UI.label(t, size_, UI.BONE, "body", 600); l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return l
func _deal(t: String, what: String) -> Control: var h := UI.h(10); h.add_child(_title(t)); h.add_child(UI.label(what, UI.NOTE, UI.DIM)); return h
func _trade(a: String, goods: Dictionary, b: String, pay: Dictionary, short_of := {}) -> Control:
	var g := UI.grid(2, 6); for q in [[a, goods, {}], [b, pay, short_of]]: var t := UI.label(q[0], UI.NOTE, UI.DIM); t.custom_minimum_size.x = 74; g.add_child(t); var r := _row(q[1], q[2]); r.custom_minimum_size.x = 580; g.add_child(r)
	return g
func _how(v: Dictionary) -> String:
	var s := _wait(v); var t := UI.clock(s)
	if v.side == "to": return "Arrives in " + t if s > 0.0 else "At the quay" if v.turn == "to" else "Waits for their answer"
	if v.state != "open": return "%s, home in %s" % ["Agreed" if v.state == "agreed" else "No trade", t] if s > 0.0 else "Home"
	return "Arrives there in " + t if s > 0.0 else "Waits for their answer" if v.turn == "to" else "They have made a new offer"
func _card(v: Dictionary) -> Control:
	var mine: bool = v.side == "from"; var open_: bool = v.state == "open"; var ours: bool = open_ and v.turn == v.side; var p := UI.card(12, ours and _wait(v) <= 0.0); var c := UI.v(6); p.add_child(c)
	var head := _deal(("To %s" if mine else "From %s") % v.name, _how(v)); c.add_child(head); var how: Label = head.get_child(1); w.hud.live.append(func(): how.text = _how(v))
	var lack := {}; if not mine and open_: for k in v.pay: if w.st.storage.get(k, 0) < v.pay[k]: lack[k] = true
	if v.state == "home": c.add_child(_trade("Carries", v.cargo, "", {})); c.get_child(-1).get_child(3).visible = false; c.get_child(-1).get_child(2).visible = false; return p
	c.add_child(_trade("They take" if mine else "You take", v.take, "and give", v.pay, lack)); if not open_: return p
	var h := UI.h(8); c.add_child(h); var asked := _asked(v)
	var yes := UI.button("Agree", _answer.bind(v, "agree"), true, UI.NOTE); var talk := UI.button("Haggle", func(): at = v.id; left = v.take.duplicate(); right = v.pay.duplicate(); w.hud.rebuild(), false, UI.NOTE); var no := UI.button("Call it back" if mine else "Send it back", _answer.bind(v, "end"), false, UI.NOTE)
	for b in [yes, talk, no]: h.add_child(b)
	w.hud.live.append(func():
		var there := _wait(v) <= 0.0; var can := ours and there and not asked; yes.visible = can; talk.visible = can; no.visible = not asked and (mine or there)
		yes.disabled = not _here() or not lack.is_empty(); talk.disabled = not _here(); no.disabled = not _here(); h.visible = yes.visible or no.visible); w.hud.live.back().call(); return p
func _answer(v: Dictionary, what: String) -> void: _ask("ship_answer", [v.id, v.rev, what, left if what == "offer" else {}, right if what == "offer" else {}], {do = "answer", id = v.id, name = v.name, cargo = {}, pay = {}}); _go("")

# ---- loading and bargaining
## Two baskets side by side. most: item -> how many at most, for all that may go in.
func _baskets(v: Control, a: String, most_a: Dictionary, b: String, most_b: Dictionary, f: Dictionary, done: String, can: Callable, go: Callable) -> void:
	var r := UI.h(14); r.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(r); var notes := []
	for q in [[a, left, most_a], [b, right, most_b]]:
		var p := UI.card(12); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.size_flags_vertical = Control.SIZE_EXPAND_FILL; r.add_child(p); var c := UI.v(8); p.add_child(c); var h := UI.h(8); c.add_child(h); h.add_child(UI.label(q[0], UI.TEXT, UI.BONE, "body", 600)); h.add_child(UI.gap())
		var n := UI.label("", UI.NOTE, UI.DIM); h.add_child(n); notes.append([n, q[1]]); var rows := UI.v(4); var s := UI.scroll(rows, Vector2(326, 210)); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(s)
		for k: String in q[1]: rows.add_child(_good(k, q[1], int(q[2].get(k, q[1][k]))))
		var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 5); g.add_theme_constant_override("v_separation", 5); g.custom_minimum_size.x = 326; c.add_child(g)
		for k: String in q[2]: if not q[1].has(k): var t := UI.button("", _put.bind(q[1], k, int(q[2][k]))); t.custom_minimum_size = Vector2(36, 36); t.tooltip_text = Data.ITEMS[k].name; var ch := UI.Chip.make(k, 22); ch.position = Vector2(7, 7); ch.size = Vector2(22, 22); t.add_child(ch); g.add_child(t)
	var footer := UI.h(12); v.add_child(footer); var say := UI.label("", UI.NOTE, UI.DIM); footer.add_child(say); footer.add_child(UI.gap()); footer.add_child(UI.button("Back", _go.bind(""))); var yes := UI.button(done, go, true); footer.add_child(yes)
	w.hud.live.append(func():
		for q in notes: var n := Harbour.stacks(q[1]); q[0].text = "%d / %d stacks" % [n, D.hold]; q[0].add_theme_color_override("font_color", UI.BAD if n > D.hold else UI.DIM)
		say.text = "Arrives there within %s" % UI.clock(Harbour.worth(left) / maxf(1.0, f.about.ashore) * 60.0) if f and left else ""
		yes.disabled = not _here() or trouble != "" or left.is_empty() or Harbour.stacks(left) > D.hold or Harbour.stacks(right) > D.hold or not can.call()); w.hud.live.back().call()
func _put(to: Dictionary, k: String, most: int) -> void: to[k] = clampi(int(Data.ITEMS[k].stack), 1, maxi(1, most)); w.hud.rebuild()
func _good(k: String, of: Dictionary, most: int) -> Control:
	var r := UI.h(10); r.add_child(UI.Chip.make(k, 28)); var c := UI.v(0); r.add_child(c); c.add_child(UI.label(Data.ITEMS[k].name, UI.NOTE)); var s := UI.number(of[k], [1, maxi(most, 1), 1], func(amount): return "%d" % amount, 1.0, func(amount): of[k] = int(amount)); s.get_child(0).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; s.get_child(0).custom_minimum_size.x = 48; s.get_child(-1).custom_minimum_size.x = 166; c.add_child(s)
	var x := UI.button("✕", func(): of.erase(k); w.hud.rebuild(), false, UI.NOTE); x.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(x); return r
static func _full(l: Array) -> Dictionary:
	var r := {}; for k in l: r[k] = D.hold * int(Data.ITEMS[k].stack)
	return r
func _ours(l: Array) -> Dictionary:
	var full := _full(l); var r := {}; for k: String in full: var n := mini(full[k], w.st.storage.get(k, 0)); if n > 0: r[k] = n
	return r
func _have(goods: Dictionary) -> bool: return goods.keys().all(func(k): return w.st.storage.get(k, 0) >= goods[k])
func _loading(v: Control, f: Dictionary) -> void:
	var h := UI.h(12); v.add_child(h); h.add_child(_title(f.name, 20)); h.add_child(UI.label(Data.PROPHECIES[f.about.level].title, UI.NOTE, UI.DIM)); h.add_child(UI.label("Seen just now" if f.away < 180 else "Seen %s ago" % _ago(f.away), UI.NOTE, UI.DIM))
	var b := UI.button("Part ways", func(): pass, false, UI.NOTE); b.pressed.connect(_leave.bind(f, b)); b.disabled = not _here(); h.add_child(b)
	var mine := Harbour.useful(w.st.techs)
	_baskets(v, "Load", _ours(f.about.knows), "Ask for", _full(f.about.knows.filter(func(k): return k in mine)), f, "Cast off", func(): return _have(left), func(): _ask("ship_send", [f.id, left, right], {do = "send", id = "", name = f.name, cargo = left, pay = right}); _go(""))
func _leave(f: Dictionary, b: Button) -> void:
	if not UI.sure(b, "Part ways?"): return
	_ask("ship_part", [f.id]); _go("")
@warning_ignore("integer_division")
static func _ago(s: int) -> String: return "%d min" % (s / 60) if s < 3600 else "%d h" % (s / 3600) if s < 86400 else "1 day" if s < 172800 else "%d days" % (s / 86400)
func _bargain(v: Control, q: Dictionary) -> void:
	var mine: bool = q.side == "from"; var f := {}; for x: Dictionary in friends: if x.name == q.name: f = x
	v.add_child(_title(("To %s" if mine else "From %s") % q.name, 20)); var theirs := _full(Harbour.useful(w.st.techs)) if mine else _ours(f.about.knows if f else q.pay.keys())
	_baskets(v, "They take" if mine else "You take", q.cargo, "They give" if mine else "You give", theirs, f if mine else {}, "Offer", func(): return mine or _have(right), func(): _answer(q, "offer"))
func rehearse(on_: bool) -> void:
	if not on_: code = ""; friends = []; voyages = []; lying = {}; at = ""; left = {}; return
	code = "ABCD-EFGH"; lying = {plate = 1}; friends = [{id = "a", name = "A", owner = "B", away = 0, about = {level = 0, ashore = 1, knows = Data.ITEMS.keys()}}]; voyages = [{id = "v", side = "to", name = "A", cargo = lying, take = lying, pay = lying, state = "open", turn = "to", rev = 0, wait = 0}]
