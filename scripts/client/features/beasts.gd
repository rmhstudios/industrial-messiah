extends Feature
## The beasts of the field: how they are shown, how they get their names, how one is made yours, and the page about them. The rules are in
## scripts/sim/parts/beasts.gd. What moves comes in packets, and NativeHerdView in native/src/herd.rs plays it back.

const KINDS := Beasts.KINDS; const H := Data.HERD; const G := Data.HELPS
const WIDE := 12.0 * PI / 180.0; const FAR := 12.0                   ## how far beside the crosshair one still counts, and metres after which nobody looks for its name any more
const DOVE := 1.0; const MARK := 60.0; const THERE := 10.0           ## seconds to kneel until the dove is asked, how long its mark stays, how near ends it
const CALL := Vector2(20.0, 50.0); const HEARD := 25.0               ## seconds between two voices, and metres from which one is heard
const ALL := AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200))   ## unused places in a MultiMesh lie in the middle of the world
const HERD_R := 40.0                                                 ## metres between two of one herd on the map
var view := NativeHerdView.new(); var near := PackedFloat32Array()   ## near: what is shown, six numbers each, see NativeHerdView.seen
var given := {}                    ## kind -> [name, who gave it, day]
var mine := []                     ## [number, kind] of your own, or []
var _mms: Array[MultiMeshInstance3D] = []; var _now := 0.0; var _bits := 0
var _taken := {}                   ## kind -> [who is finding a name for it, until when]
var _typed := {}                   ## kind -> what you had typed when you let go of it
var _pics := {}
var _let := -9.0                   ## when you sent your own away: the next word of the host may still be an old one

func _ready() -> void:
	view.level = w.garden.level; for k in KINDS: _pics[k] = load("res://assets/icons/beast_%s.png" % k)
	for k in KINDS:
		var m := Mats.multi(Mats.model("beast_" + k)[0].mesh, NativeHerdView.ROOM); m.custom_aabb = ALL; add_child(m)
		_mms.append(m)
	_plate(); Pad.changed.connect(_device)
func hello(d: Dictionary) -> void: given = d.get("names", {}).duplicate(true)
func state(d: Dictionary) -> void:
	var l: Array = d.get("tame", {}).get(w.my_id, []); if l and _now - _let < 1.0: l = []
	if l != mine: mine = l; _page_again()
func swift(b: PackedByteArray) -> void: view.heard(b)
func on(m: String, d: Variant) -> bool:
	match m:
		"naming": _answer(d[0], d[1], d[2], d[3])
		"named": _named(d)
		"scouted": _scouted(d[0])
		_: return false
	return true

# ---------------------------------------------------------------- what is there
func own() -> String: return mine[1] if mine else ""
func called(sort: String) -> String: return given[sort][0] if given.has(sort) else ""
## Somebody's name, for a line in which braces stand for keys.
static func _plain(t: String) -> String: return t.replace("{", "").replace("}", "")
func _kind(i: int) -> String: return KINDS[int(near[i + 1])]
func _at(i: int) -> Vector3: return Vector3(near[i + 2], near[i + 3], near[i + 4])
func _free(id_: int) -> bool: return range(0, near.size(), 6).any(func(i): return int(near[i]) == id_ and near[i + 5] == 0.0)
## [model, where] of those that throw a shadow, for the ray tracer.
func bodies(from: Vector3, reach: float) -> Array:
	var r := []; if not w.player.within: for i in KINDS.size(): if _bits >> i & 1: for x: Transform3D in view.bodies(i, from, reach): r.append(["beast_" + KINDS[i], x])
	return r
func _place_of(id_: int) -> Vector3:
	for i in range(0, near.size(), 6): if int(near[i]) == id_: return _at(i)
	return Vector3.INF
func step(dt: float) -> void:
	_now += dt; view.twos = 12.0 if Settings.v.drawn else 0.0; _bits = view.step(dt, w.terrain.nat); near = view.seen(); var out: bool = not w.player.within
	for i in _mms.size():
		var m := _mms[i]
		m.visible = out and _bits >> i & 1 == 1; if m.visible: m.multimesh.buffer = view.buffer(i); m.multimesh.visible_instance_count = view.count(i)
	if w.title: return
	_look_after(dt); _kneel(dt); _voices(dt)
	if mark and (_now - _marked > MARK or mark[0].distance_to(w.player.pos) < THERE): mark = []

# ---------------------------------------------------------------- where you look
## The nearest to the middle, and whether the crosshair lies on it with nothing in between: then it comes before whatever only stands near.
## Beside the crosshair it comes after everything else. So does always whatever has a name: it only stands there, or it would be sent away by somebody
## who meant the machine behind it.
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var p := w.player; if open_ or near.is_empty() or w.playing() or not p.hands() or p.within or p.on or p.tools.extra or p.tumbling: return {}
	var best := -1; var off := WIDE
	for i in range(0, near.size(), 6):
		var a := _at(i); if Vector2(a.x, a.z).distance_to(p.p2()) > H.name: continue
		var tall := NativeHerdView.tall(int(near[i + 1])); var to := a + Vector3.UP * tall * 1.1 - o; var q := dir.angle_to(to); if q < off and not w.fac.wall(o, a + Vector3.UP * tall): off = q; best = i
	if best < 0: return {}
	var t := _offer(best); if t.is_empty(): return {}
	var high := NativeHerdView.tall(int(near[best + 1])); var far := o.distance_to(_at(best)); t.late = true; t.aside = true
	if t.use == "name" and off < atan2(high * 0.8 + 0.12, far) and not _hidden(o, dir, far): t.erase("late")
	return t
func _hidden(o: Vector3, dir: Vector3, far: float) -> bool:
	for i in int(far / 0.5): var b: Factory.B = w.fac.at(Factory.tile(o + dir * i * 0.5)); if b and not Factory.low(b): return true
	return false
func _offer(i: int) -> Dictionary:
	var sort := _kind(i); var name_ := called(sort)
	if name_ == "":
		if _taken.has(sort) and _taken[sort][1] > _now: return {use = "", text = "%s is finding a name for it" % _plain(_taken[sort][0])}
		return {} if view.runs(int(near[i])) else {use = "name", id = int(near[i]), kind = sort, text = "Name this beast"}
	if mine and int(near[i]) == mine[0]: return {use = "send", text = "Send %s away" % name_}
	if near[i + 5] == 0.0 and mine.is_empty(): return {use = "", text = "%s   {kneel} beside it with %d %s" % [name_, H.price, Data.ITEMS.raw_spice.name.to_lower()]}
	return {use = "", text = name_}
func use(t: Dictionary) -> bool:
	match t.get("use", ""):
		"name": _open(t.kind); Net.send("name_ask", [t.id]); return true
		"send": _send_off(); return true
	return false
## The grass lies down around them, or nobody would ever see a hare.
const LAIR := [0.8, 0.8, 0.95, 0.95, 0.85, 0.9, 0.85, 1.0]; const SEEN := 30.0
func treads(c: Vector3) -> PackedVector4Array:
	var l := []; for i in range(0, near.size(), 6): var d := _at(i).distance_to(c); if d < SEEN: l.append([d, i])
	l.sort(); var r := PackedVector4Array(); for q in l.slice(0, 7): var at := _at(q[1]); r.append(Vector4(at.x, at.y, at.z, LAIR[int(near[q[1] + 1])]))
	return r
## By day a wild one near you says something now and then, never two at once.
var _still := 12.0
func _voices(dt: float) -> void:
	_still -= dt; if _still > 0.0: return
	_still = randf_range(CALL.x, CALL.y); var l := []; if w.sky.clock < Data.HERD.night.y or w.sky.clock > Data.HERD.night.x: return
	for i in range(0, near.size(), 6): if near[i + 5] == 0.0 and _at(i).distance_to(w.player.pos) < HEARD: l.append(i)
	if l: var i: int = l.pick_random(); Sfx.play(_kind(i), _at(i) + Vector3.UP * 0.6)
func _send_off() -> void: mine = []; _let = _now; Net.send("send_off", []); _page_again()
func blow(at: Vector3, _way: Vector3, _most: int) -> void:
	for i in range(0, near.size(), 6): if near[i + 5] == 0.0 and _at(i).distance_to(at) < 4.0: Net.send("shoo", []); return
func pace() -> float:
	if own() != "hart" or w.playing() or w.player.on: return 1.0   # up on the Behemoth nobody runs beside it
	var a := _place_of(mine[0]); return G.hart.pace if a.is_finite() and a.distance_to(w.player.pos) < G.hart.near else 1.0

# ---------------------------------------------------------------- its name
var open_ := false; var kind := ""; var plate := UI.Plate.new(Vector4(16, 12, 14, 13), {cut = Vector4(16, 16, 16, 16)}); var edit: LineEdit
var _ring := UI.Ring.new(48); var _pic: TextureRect; var _left := 0.0; var _from := Vector3.ZERO; var _bare := false; var _held := false   ## _bare: the picture had nothing on it before, and has nothing again. _held: the key has been down since it opened, and must not write
func _plate() -> void:
	var r := UI.h(14); plate.add_child(r); _pic = UI.icon("", 84.0); r.add_child(_pic); edit = UI.edit("", "Its name", func(t): _typed[kind] = t, 260.0); edit.max_length = Beasts.LETTERS; edit.keep_editing_on_text_submit = true; edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(edit); _ring.color = UI.SPICE; r.add_child(_ring)
	for q in [["Name it", _give, true], ["✕", drop, false]]: var b := UI.button(q[0], q[1], q[2]); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
	edit.text_submitted.connect(func(_text): _give()); edit.set_meta("done", func(_text): _give()); plate.visible = false; plate.grow_horizontal = Control.GROW_DIRECTION_BOTH; plate.grow_vertical = Control.GROW_DIRECTION_BOTH; w.hud.anchor(plate, 0.5, 0.70, Vector2.ZERO, Vector2.ZERO, w.hud.root)
	_tamer.value = 0.0; _tamer.color = UI.SPICE; _tamer.visible = false; w.hud.anchor(_tamer, 0.5, 0.5, Vector2(-22, 26), Vector2(44, 44))
func busy() -> bool: return open_
func _open(k: String) -> void:
	open_ = true; kind = k; _bare = not w.hud.root.visible; w.hud.root.visible = true; _left = H.name_time; _from = w.player.pos; _held = not Pad.on; _picture(_pic, k); edit.text = _typed.get(k, ""); edit.caret_column = edit.text.length(); _ring.value = 1.0; plate.visible = true; plate.reset_size(); UI.appear(plate); Sfx.play("open"); _device()
func _device() -> void:
	if not open_: return
	Pad.mouse(true)
	if Pad.on: w.hud.lead(plate); Pad.type(edit, func(_text): _give(), drop)
	else: edit.grab_focus.call_deferred()
func _give() -> void: if open_: _held = false; Net.send("name_give", [kind, edit.text])
## You let go of it, and somebody else may find one.
func drop() -> void: if open_: Net.send("name_drop", [kind]); _shut()
func _shut() -> void:
	open_ = false; plate.visible = false; edit.release_focus(); if Pad.typing(): Pad.view.board.visible = false
	if _bare: w.hud.root.visible = false
	if w.hud.aside == plate: w.hud.lead(null)
	if w.hud.win == null: w.player.control = not w.hud.chat.visible; Pad.mouse(w.hud.chat.visible)
func _look_after(dt: float) -> void:
	if not open_: return
	var p := w.player; _left -= dt; _ring.value = clampf(_left / H.name_time, 0.0, 1.0); _ring.text = str(ceili(maxf(_left, 0.0)))
	if _left <= 0.0: w.hud.toast("You took too long to find a name", "bad")
	if _left <= 0.0 or p.dead or w.playing() or p.within or p.vehicle or p.on or w.hud.win or p.pos.distance_to(_from) > FAR or Pad.on and not Pad.typing() and w.hud.aside != plate: drop(); return
	p.control = false; if not Pad.on and not w.hud.chat.visible and not edit.is_editing(): edit.grab_focus(); edit.edit()   # or the next letter would open a window
## Before the field sees it: the key that opened it is still down, Escape is not for the menu, and the key that hides everything would leave you standing before nothing.
func _input(e: InputEvent) -> void:
	if not open_ or not e is InputEventKey: return
	var keys := func(a: String) -> bool: return Binds.codes(a).any(func(c): return c & KEY_CODE_MASK == e.physical_keycode)
	var pressed: bool = keys.call("use"); if pressed and _held: if not e.pressed: _held = false
	if e.physical_keycode == KEY_ESCAPE and e.pressed and not w.hud.chat.visible: get_viewport().set_input_as_handled(); drop()
	elif keys.call("bare") or _held and pressed and e.echo: get_viewport().set_input_as_handled()
func _answer(k: String, ok: bool, who: String, left: float) -> void:
	if ok: if open_ and k == kind: _left = left
	if ok: return
	_taken[k] = [who, _now + left]; w.hud.toast("%s is finding a name for it" % _plain(who)); if open_ and k == kind: _shut()
func _named(d: Array) -> void:
	_taken.erase(d[Rows.Named.KIND]); if d[Rows.Named.NAME] == "": given.erase(d[Rows.Named.KIND]); _page_again(); return
	given[d[Rows.Named.KIND]] = [d[Rows.Named.NAME], d[Rows.Named.NAMER], d[Rows.Named.DAY]]; if d[Rows.Named.KIND] == "dove" and mark: mark[1] = d[Rows.Named.NAME]
	_typed.erase(d[Rows.Named.KIND]); w.hud.toast("And %s called it %s; and that was the name thereof." % [_plain(d[Rows.Named.BY]), d[Rows.Named.NAME]], "faith"); Sfx.play("named"); if open_ and d[Rows.Named.KIND] == kind: _shut()
	_page_again()

# ---------------------------------------------------------------- on your knees
var _tamer := UI.Ring.new(44); var _t := 0.0; var _done := false; var _with := 0; var _asked := -99.0; var mark := []; var _marked := 0.0   ## _t: for how long. _done: until you get up. mark: as in `marks`
## The number of the one that would be yours, or 0. The host lets it wait, but it hears of you a moment later: the one you have begun with may be a step further.
func beside() -> int:
	if mine or w.my_stat()[Rows.Crew.PACK].get("raw_spice", 0) < H.price: return 0
	var best := 0; var far: float = H.tame; if _with and not _free(_with): _t = 0.0; _with = 0   # somebody else was quicker
	if _t > 0.0 and _with: var a := _place_of(_with); if a.is_finite() and a.distance_to(w.player.pos) < H.tame + 1.0 and _free(_with): return _with
	for i in range(0, near.size(), 6): var d := _at(i).distance_to(w.player.pos); if near[i + 5] == 0.0 and d <= far and given.has(_kind(i)): far = d; best = int(near[i])
	return best
## A friend who has fallen comes first, then the stream you could lie down in, then a beast.
func kneels() -> bool: var p := w.player; return p.anim & 31 == Figures.KNEEL and p.held("kneel") and p.hands() and not w.playing() and p.grounded and not p.within and p.on == 0 and not p.tools.extra and w.feature("lazarus").beside() == 0 and not w.feature("carry").can_lie() and w.busy() == null
func _kneel(dt: float) -> void:
	if not kneels(): _t = 0.0; _done = false; _tamer.visible = false; return
	if _done: return
	var one := beside(); _with = one; if one == 0 and own() != "dove": _t = 0.0; _tamer.visible = false; return
	_t += dt; _tamer.visible = one != 0; _tamer.value = minf(_t / H.tame_time, 1.0); if one == 0: _tamer.shown = 0.0
	if one and _t >= H.tame_time: _done = true; _tamer.visible = false; Net.send("tame", [one])
	elif one == 0 and _t >= DOVE: _done = true; _scout()
func _scout() -> void: if _now - _asked >= G.dove.every: _asked = _now; _none = false; Net.send("scout", []); _scouted(w.spice.nat.richest(w.player.p2(), G.dove.reach))
## First your own guess, then the word of the host. Where both find nothing it is said once.
func _scouted(at: Vector2) -> void:
	if at.is_finite(): mark = [w.terrain.at(at) + Vector3.UP * 2.0, called("dove") if called("dove") else "Manna", UI.SPICE]; _marked = _now; return
	mark = []; if not _none: _none = true; w.hud.toast("No manna near")
var _none := false
func marks() -> Array: return [mark] if mark else []

# ---------------------------------------------------------------- the map and the page
## One dot for every herd that is seen.
func herds() -> Array:
	var r := []   # [kind, middle, how many]
	for i in range(0, near.size(), 6):
		if near[i + 5] != 0.0: continue
		var at := Vector2(near[i + 2], near[i + 4]); var had := false
		for g in r: if not had and g[0] == _kind(i) and g[1].distance_to(at) < HERD_R: g[1] = (g[1] * g[2] + at) / (g[2] + 1); g[2] += 1; had = true
		if not had: r.append([_kind(i), at, 1])
	return r
func on_map(m: Control, to_map: Callable, _k: float) -> void:
	for g in herds(): var c: Vector2 = to_map.call(g[1]); m.draw_circle(c, 2.6, UI.GOOD, true, -1, true); if given.has(g[0]): w.hud.draw_name(m, c + Vector2(0, 10), Beasts.many(called(g[0])), 12, UI.GOOD)
func page() -> Array: return ["beasts", "Beasts"]
func draw_page(c: Control) -> void:
	w.hud.header(c, "Beasts"); var g := UI.grid(2, 10); w.hud.add_scroll(c, g, Vector2(976, 520)); w.hud.fill_rows(KINDS, func(k): g.add_child(_card(k)))
func _page_again() -> void: if w.hud.win and w.hud.tab == "beasts": w.hud.rebuild()
func _picture(t: TextureRect, k: String) -> void:
	t.texture = _pics[k]; t.material = null; if not given.has(k): UI.outline(t)
func _card(k: String) -> Control:
	var is_own := own() == k; var p := UI.card(10, is_own); p.custom_minimum_size = Vector2(474, 148); var r := UI.h(16); p.add_child(r); var pic: TextureRect = UI.icon("", 128.0); _picture(pic, k); r.add_child(pic); var v := UI.v(3); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(v)
	if not given.has(k): v.add_child(UI.label("a beast without a name", UI.NOTE, UI.DIM)); return p
	var q: Array = given[k]
	if w.chief():
		var e := UI.edit(q[0], "Its name", func(_text): pass, 220.0); e.max_length = Beasts.LETTERS; e.keep_editing_on_text_submit = true; var put := func(t: String): if t != given.get(k, [""])[0]: Net.send("name_set", [k, t if t.strip_edges() else " "])
		e.text_submitted.connect(put); e.set_meta("done", put); e.focus_exited.connect(func(): e.text = called(k)); v.add_child(e)
	else: v.add_child(UI.wrap(UI.title(q[0], UI.TITLE), 290.0))
	v.add_child(UI.wrap(UI.label(("by %s, day %d" % [q[1], q[2]]) if q[1] else "Day %d" % q[2], UI.NOTE, UI.DIM), 290.0)); v.add_child(UI.wrap(UI.label(Data.BEASTS[k].say.get_slice(". ", 1), UI.NOTE), 290.0)); var b := UI.h(8); v.add_child(b)
	if w.chief(): b.add_child(UI.button("Take the name away", func(): Net.send("name_set", [k, ""]), false, UI.NOTE))
	if is_own: b.add_child(UI.button("Send away", _send_off, false, UI.NOTE))
	return p

## Behind the loading cover: one of each, the field with every letter, and the ring.
func warm(stand: Node3D) -> void:
	for m in _mms: var one := Mats.multi(m.multimesh.mesh, 1); one.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.05), Vector3.ZERO)); one.multimesh.visible_instance_count = 1; stand.add_child(one)
	var all := ""; for i in range(32, 127): all += char(i)
	_picture(_pic, "lamb"); edit.max_length = 0; edit.text = all; plate.visible = true; _tamer.visible = true; for i in 4: await get_tree().process_frame
	edit.max_length = Beasts.LETTERS; if not open_: edit.text = ""; plate.visible = false; _tamer.visible = false
