extends Feature
## The tables of stone: what is written on them, and the window to carve it. The rules are in scripts/sim/parts/law.gd, whose words both sides share.

const D := Data.LAW
const OTHERS := ["power", "night", "raid"]   ## what a rule may look at besides goods, first in the menu
var laws: Array = []; var on_: Array = []   ## as Law.laws and Law.on

func _ready() -> void: _letter(); w.builds.changed.connect(func(b: Factory.B, there: bool): if b.type == "law": _stand(b if there else null))
func hello(d: Dictionary) -> void: laws = d.get("laws", []); on_ = d.get("on", []); _write(); _stand(w.fac.station("law", Vector2.ZERO))
func on(m: String, d: Variant) -> bool:
	if m != "law": return false
	var was := laws; laws = d[0]; on_ = d[1]; _soon = _soon.filter(func(q): return not _done(q)); _write()
	if was != laws: _stale = true
	return true
func step(_dt: float) -> void:
	if stone.visible and absf(w.sky.dark - _night) > 0.05: _night = w.sky.dark; _write()   # at night the eye is open wide, and as bright a light would drown the letters
	var n := _soon.size(); if n: _soon = _soon.filter(func(q): return Net.ms() < q[2])
	if n != _soon.size(): _stale = true; _write()   # the host would not have it, and has said why
	if _stale and not _hands_on(): _stale = false; if w.hud.win and w.hud.tab == "law": w.hud.renew()
## What was asked for shows at once: [id or 0, rule or [] for a broken one, until when, who]. The host's word takes its place.
var _soon := []
func _done(q: Array) -> bool: return laws.all(func(l): return l[0] != q[0]) if q[1] == [] else laws.any(func(l): return l[1] == q[1])
func shown() -> Array:
	var r := laws.duplicate()
	for q in _soon:
		var i := -1; for k in r.size(): if r[k][0] == q[0]: i = k
		if q[0] == 0: r.append([0, q[1], q[3]])
		elif i < 0: pass   # gone meanwhile
		elif q[1] == []: r.remove_at(i)
		else: r[i] = [q[0], q[1], q[3]]
	return r
func _ask(id_: int, r: Array) -> void:
	_soon.append([id_, r, Net.ms() + 4000, w.my_stat()[Rows.Crew.NAME]]); _write(); Sfx.play("tablet_carve", w.player.pos)
	if r: Net.send("law_carve", [id_, r])
	else: Net.send("law_break", [id_])

# ---------------------------------------------------------------- machines that rest
## The commandment this machine stands still by, "" for none. The first one that applies has it, as on the host.
func rests(b: Factory.B) -> String:
	for k in on_: for i in laws.size(): if laws[i][0] == k and Law.aims(laws[i][1], b): return "rests by commandment " + Law.numeral(i)
	return ""
func of_machine(b: Factory.B) -> Control:
	if b.kind not in ["crafter", "port"] and not D.rest.has(b.type): return null
	var l := UI.label("", UI.TEXT, UI.STAMP, "body", 600); w.hud.live.append(func():
		l.text = rests(b); l.visible = l.text != ""; if l.get_parent(): for o: Control in l.get_parent().get_children(): if o != l: o.visible = not l.visible)   # what the land gives it does not matter meanwhile, and there is no room for both
	return l

# ---------------------------------------------------------------- the window
func page() -> Array: return ["law", "Commandments"] if w.fac.station("law", Vector2.ZERO) else []
func page_size() -> Vector2: return Vector2(1040, 660)
var _at := 0                       ## which one is being changed, 0: a new one is written
var _r := []                       ## its words so far. They stay when the window closes or somebody else carves
var _stale := false; var _field: LineEdit; var _menus := []
## Nothing is taken out of a hand that has a menu or the letters open.
func _hands_on() -> bool: return Pad.typing() or _menus.any(func(m): return is_instance_valid(m) and m.get_popup().visible)
func draw_page(c: Control) -> void:
	var all := shown(); var typed := is_instance_valid(_field) and _field.has_focus(); var caret := _field.caret_column if typed else 0; _field = null; _menus = []
	if _at and all.all(func(l): return l[0] != _at): _at = 0   # somebody broke it. What you wrote may be carved as a new one
	if _r.is_empty(): _r = _first()
	var r := UI.h(12); r.add_child(w.hud.build_button("law")); r.add_child(w.hud.count_label("%d / %d" % [all.size(), D.most])); w.hud.header(c, "Commandments", r)
	var v := UI.v(8); w.hud.add_scroll(c, v, Vector2(976, 380)); w.hud.fill_rows(range(all.size()), func(i): v.add_child(_builder(i, all) if _at and all[i][0] == _at else _row(i, all[i])))
	if _at == 0 and all.size() < D.most: c.add_child(_builder(all.size(), all))
	if typed: _refocus.call_deferred(caret)
func _refocus(caret: int) -> void: if is_instance_valid(_field) and _field.is_visible_in_tree(): _field.grab_focus(); _field.caret_column = caret
func _again() -> void: w.hud.rebuild.call_deferred()
## Only at the tables.
func _here(b: Button, also := func(): return true) -> void: w.hud.live.append(func(): b.disabled = w.hud.off("law") != 0.0 or not also.call()); w.hud.live.back().call()
func _numeral(i: int) -> Label: var l := UI.label(Law.numeral(i), UI.TITLE, UI.BONE, "title", 600); l.custom_minimum_size.x = 44; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return l
func _row(i: int, l: Array) -> Control:
	var p := UI.card(8); var r := UI.h(12); p.add_child(r); r.add_child(_numeral(i)); var v := UI.v(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(v)
	v.add_child(UI.wrap(UI.label(Law.says(l[1]), UI.TEXT), 480)); v.add_child(UI.label(l[2], UI.NOTE, UI.EYES_PEN))
	var now := UI.label("In force", UI.NOTE, UI.GOOD, "body", 600); r.add_child(now); var lit := [null]
	w.hud.live.append(func():
		var x: bool = l[0] in on_; if x == lit[0]: return
		lit[0] = x; now.visible = x; p.add_theme_stylebox_override("panel", UI.box(UI.WARM if x else UI.IRON, 9, Vector2(10, 8), "up", UI.SPICE if x else Color.TRANSPARENT))); w.hud.live.back().call()
	if l[0] == 0: return p   # it has no number of the host's yet
	var ch := UI.button("Change", func(): _at = l[0]; _r = l[1].duplicate(); _again(), false, UI.NOTE); ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ch.set_meta("what", "change%d" % l[0]); r.add_child(ch); _here(ch)
	var br := UI.button("Break", func(): pass, false, UI.NOTE); br.custom_minimum_size.x = 78; br.size_flags_vertical = Control.SIZE_SHRINK_CENTER; br.set_meta("what", "break%d" % l[0]); br.pressed.connect(_break.bind(l[0], br)); r.add_child(br); _here(br); return p
func _break(id_: int, b: Button) -> void:
	if not UI.sure(b, "Break?"): return
	_ask(id_, []); _again()

# ---------------------------------------------------------------- the sentence as menus
## Goods and recipes that the crew knows, and those a rule names already.
func _knows(k: String) -> bool: return w.st.storage.get(k, 0) > 0 or not Data.RECIPES.has(k) or w.can_make(k)
func _goods(also: String) -> Array: return Data.ITEMS.keys().filter(func(k): return k == also or _knows(k))
func _aims(act: String, also: String) -> Array:
	match act:
		"make": return Law.makes().filter(func(k): return k == also or w.can_make(k))
		"rest": return D.rest.keys().filter(func(k): return k == also or w.fac.count.get(k, 0) > 0 or Data.knows(Data.BUILDINGS[k], w.st.techs))
	return _goods(also)
func _called(act: String, aim_: String) -> String: return D.rest[aim_] if act == "rest" else Law.goods(Data.RECIPES[aim_].output.keys()[0] if act == "make" else aim_)
func _first() -> Array: return ["over", "plate", D.ask, "make", "plate"]
## Keys of `Data` are no plain text, and rules are compared word for word: so they become it where they are chosen.
## A rule as it would be carved: what the time of day decides names no goods.
func _whole() -> Array: return [_r[0], "", 0, _r[3], _r[4]] if _r[0] in OTHERS else _r.duplicate()
func _builder(i: int, all: Array) -> Control:
	var p := UI.card(12, true); var r := UI.h(12); p.add_child(r); r.add_child(_numeral(i)); var f := UI.v(8); f.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(f)
	if _r[1] == "": _r[1] = "plate"; _r[2] = D.ask   # what the menus fall back to, see `_whole`
	var goods := _goods(_r[1]); var about: Array = OTHERS + goods; var draft := {aims = []}
	var many := UI.choice(["", ""], int(_r[0] == "under"), func(k: int): _r[0] = ["over", "under"][k], 96); var n := UI.edit(str(_r[2]), "", func(_t): pass, 104); n.max_length = 12
	var aim_ := UI.choice([], -1, func(k: int): _r[4] = String(draft.aims[k]), 170)
	var aims := func() -> void: draft.aims = _aims(_r[3], _r[4] if Law.sound(_whole()) else ""); if _r[4] not in draft.aims: _r[4] = String(draft.aims[0])
	var fill := func() -> void:
		aims.call(); aim_.clear(); for k in draft.aims: aim_.add_item(_called(_r[3], k))
		aim_.select(draft.aims.find(_r[4])); aim_.disabled = draft.aims.size() < 2
	var counts := func() -> void:
		var x: bool = _r[0] not in OTHERS; many.visible = x; n.visible = x; for k in 2: many.set_item_text(k, ("are " if D.many.has(_r[1]) else "is ") + ["over", "under"][k])
		many.select(int(_r[0] == "under"))
	var what := UI.choice(about.map(func(k): return Law.when_says([k, "", 0]).trim_prefix("When ") if k in OTHERS else Law.goods(k)), about.find(_r[0] if _r[0] in OTHERS else _r[1]), func(k: int):
		if k < OTHERS.size(): _r[0] = OTHERS[k]
		else:
			var same: bool = _r[3] != "rest" and _r[4] == _r[1]; _r[1] = String(about[k]); if _r[0] in OTHERS: _r[0] = "over"
			if same and _r[1] in draft.aims: _r[4] = _r[1]; aim_.select(draft.aims.find(_r[4]))   # "when there is enough of it, make no more of it" is what most of them say
		counts.call(), 170)
	var act := UI.choice(["not make", "rest the", "not give out"], Law.ACTS.find(_r[3]), func(k: int): _r[3] = Law.ACTS[k]; fill.call(), 120)
	n.text_changed.connect(func(t: String):
		var q := ""; for ch in t: if ch >= "0" and ch <= "9": q += ch
		if q.to_int() > D.top: q = str(D.top)
		_r[2] = q.to_int(); if q != t: var at_ := n.caret_column - (t.length() - q.length()); n.text = q; n.caret_column = maxi(0, at_))
	n.focus_exited.connect(func(): n.text = str(_r[2])); n.text_submitted.connect(func(_t): n.release_focus())
	for l in [[_word("When"), what, many, n], [_word("thou shalt"), act, aim_]]:
		var row := UI.h(8); f.add_child(row); for q in l: row.add_child(q)
	for q in [["what", what], ["many", many], ["n", n], ["act", act], ["aim", aim_]]: q[1].set_meta("what", "law_" + q[0])
	many.set_meta("down", act)   # a controller could not get to the choices at the left otherwise: left and right change one
	_field = n; _menus = [what, many, act, aim_]; fill.call(); counts.call(); w.hud.making.win.set_meta("first", what)
	if _at: var no := UI.button("Cancel", func(): _at = 0; _r = []; _again()); no.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(no)
	var ok := UI.button("Carve", _carve, true); ok.set_meta("what", "law_carve"); ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(ok); _here(ok, func(): return all.all(func(l): return l[1] != _whole())); return p
func _word(t: String) -> Label: var l := UI.label(t, UI.TEXT); l.custom_minimum_size = Vector2(84, 38); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; return l
func _carve() -> void:
	var r := _whole(); if shown().any(func(l): return l[1] == r): return
	_ask(_at, r); _at = 0; _r = []; _again()
var _kept := []
func rehearse(yes: bool) -> void:
	if yes: _kept = [laws, on_, _at, _r]; laws = [[1, _first(), "Adam"], [2, ["night", "", 0, "rest", "smelter"], "Eve"]]; on_ = [2]; _at = 0; _r = []
	else: laws = _kept[0]; on_ = _kept[1]; _at = _kept[2]; _r = _kept[3]

# ---------------------------------------------------------------- the stone
const FACE := -0.183; const TOP := 1.79; const ROW := 0.29; const PX := 0.0006   ## of the model law: where the letters lie, the middle of the first row, how far to the next, metres in a point
const GLOW := 34; const DEEP := 9   ## how far the light reaches round the letters of one that applies, and how much bolder the others are cut
var _night := 0.0; var stone := Node3D.new(); var _num: Array[Label3D] = []; var _txt: Array[Label3D] = []
func _letter() -> void:
	add_child(stone); stone.visible = false
	for i in D.most:
		var side := 1.0 if i < 5 else -1.0; var y := TOP - ROW * (i % 5)   # seen from the front the first table is on the left, and that is +x
		var n := _label(150); n.text = Law.numeral(i); n.position = Vector3(side * 0.52 + 0.335, y, FACE); _num.append(n)
		var t := _label(104); t.width = 0.65 / PX; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; t.line_spacing = -14; t.position = Vector3(side * 0.52 + 0.25, y, FACE); _txt.append(t)
func _label(size: int) -> Label3D:
	var l := Label3D.new(); l.font = UI.font("title", 600); l.font_size = size; l.pixel_size = PX; l.outline_size = 0; l.double_sided = false; l.rotation.y = PI; l.visibility_range_end = 26.0; l.visibility_range_end_margin = 4.0; l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; l.alpha_cut = Label3D.ALPHA_CUT_DISABLED; stone.add_child(l); return l
func _stand(b: Factory.B) -> void:
	stone.visible = b != null; if b: stone.transform = b.data.xf if b.data.has("xf") else w.builds.transform_of(b)
func _write() -> void:
	var all := shown()
	for i in D.most:
		var there := i < all.size(); var lit: bool = there and all[i][0] in on_; _txt[i].text = Law.says(all[i][1]) if there else ""
		for l: Label3D in [_num[i], _txt[i]]: _tone(l, there, lit)
## Dark, since the light of the painter bleaches thin letters, and at night all that has a light of its own.
func _tone(l: Label3D, there: bool, lit: bool) -> void:
	l.modulate = UI.AMBER.darkened(0.78) if lit else UI.BONE.darkened(0.45) if there else UI.DIM; l.outline_modulate = Color("ffd98a").darkened(_night * 0.45) if lit else l.modulate; l.outline_size = GLOW if lit else DEEP; l.shaded = not lit   # world
## Every letter once, and once as it glows.
func warm(stand: Node3D) -> void:
	for l: Label3D in [_num[0], _txt[0]]: for lit in [false, true]:
		var q: Label3D = l.duplicate(); q.text = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789,.'"; _tone(q, true, lit); q.scale = Vector3.ONE * 0.05; q.visible = true; stand.add_child(q)
