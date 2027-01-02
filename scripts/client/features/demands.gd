extends Feature
## What a house asks of the crew unasked, as this machine knows it: a slim card under the goals while the matter is open, and what stands in the window of the great
## houses in place of the table, see features/parley.gd. The rules are in scripts/sim/parts/demands.gd. The seconds are counted down here.

const D := Data.DEMANDS
const SURE := 3.0   ## seconds for which an answer that you have just given is believed before the host says otherwise
const Seal := preload("res://scripts/client/features/parley.gd")
const ANSWERS := {honour = ["Honour", "greeted"], plain = ["Greet", "greeted"], defy = ["Defy", "slighted"], give = ["Give", "met"], refuse = ["Refuse", "refused"]}   ## answer -> [on its button, key of Wrath.WHY]

var matter := {}      ## {id, kind, house, left, item?, n?}, {} : none
var card := UI.Plate.new(Vector4(24, 7, 14, 8), {cut = Vector4(0, 12, 12, 0), bar = UI.COPPER, bar_w = 9.0})
var _gone := 0; var _sure := 0.0   ## the matter that you have answered, and how long the host may still not know of it
var _new := 0         ## the last matter that was announced
var _fade := 1.0
var _seal := Seal.Swatch.new(); var _title := UI.label("", 13, UI.BONE, "body", 700); var _row := UI.h(6); var _chip := UI.Chip.make("glass", 14)
var _have := UI.label("", 13); var _time := UI.label("", 13); var _hint := UI.Keys.make("{audience} answer", 13)
var _ui := {}         ## the parts of the open window that change

func _ready() -> void:
	var v := UI.v(3); card.add_child(v); var top := UI.h(6); v.add_child(top); _seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(_seal); top.add_child(_title)
	_row.custom_minimum_size.x = 214; v.add_child(_row); _row.add_child(_chip); _row.add_child(_have); _row.add_child(UI.gap()); _row.add_child(_time); v.add_child(_hint)
	card.visible = false; w.hud._pin(card, 0, 0, Vector2(-8, 260), Vector2.ZERO); card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	for c: Control in [w.hud.obj_card, w.hud.pin_card, w.hud.deal_card]: c.item_rect_changed.connect(_place); c.visibility_changed.connect(_place)

func waiting() -> bool: return not matter.is_empty()
## Is the open matter that house's?
func about(h: int) -> bool: return waiting() and matter.house == h

# ---------------------------------------------------------------- what the host says
## The seconds of the host are whole minutes, rounded up: what is counted here stays as long as it fits with them.
static func _run(was: float, now: float) -> float: return was if was > 0.0 and was <= now and now - was < 60.0 else now
func state(d: Dictionary) -> void:
	if _sure > 0.0 and d.get("id", 0) == _gone: d = {}
	var was := matter; var same: bool = waiting() and d.get("id", 0) == was.id
	matter = d.duplicate()
	if waiting(): matter.left = _run(was.left if same else 0.0, float(d.left))
	if same or matter.is_empty() and was.is_empty(): return
	if waiting() and matter.id != _new: _new = matter.id; _fade = 0.0; Sfx.play("bell2", null, 0.5)
	_changed(was)
## The window shows one thing or the other: made anew if it is about this house.
func _changed(was: Dictionary) -> void:
	_lay()
	var f: Feature = w.feature("parley")
	if w.hud.win == null or w.hud.tab != "parley": return
	if about(f.house): f.said = f.greeting(f.house)
	if about(f.house) or was and was.house == f.house: w.hud.renew()
	else: f._refresh()   # only the mark on a tab

## emit("demand", [house, what, who]): came, answer, silence.
func on(m: String, d: Variant) -> bool:
	if m != "demand": return false
	if d[1] == "came" or not about(d[0]): return true
	var was := matter; var f: Feature = w.feature("parley"); matter = {}
	if f.house == d[0]: f.answer("silence" if d[1] == "silence" else "plain")   # somebody else of the crew: what they said is not told
	_changed(was); return true

# ---------------------------------------------------------------- what you do
func command(a: String) -> bool:
	if a != "audience": return false
	var f: Feature = w.feature("parley")
	if w.hud.win != null and w.hud.tab == "parley" and (not waiting() or f.house == matter.house): w.hud.close()
	elif waiting(): f.open_on(matter.house)
	elif f.page(): w.hud.open("parley")
	return true
## What you would have to hand over and have not got, or "".
func short_() -> String:
	if not matter.has("n"): return ""
	var goods: bool = matter.kind == "goods"
	return w.feature("parley").short_of({give = 0.0 if goods else float(matter.n), item = matter.get("item", ""), n = matter.n if goods else 0})
## The answer shows at once. If the host did not take it, the matter is back in a moment.
func reply(answer_: String) -> void:
	if not waiting() or answer_ == "give" and short_() != "": return
	var was := matter; Net.send("demand", [was.id, answer_]); _gone = was.id; _sure = SURE; matter = {}
	w.feature("parley").answer({give = "yes", refuse = "no"}.get(answer_, answer_)); _lay()
	if w.hud.win != null and w.hud.tab == "parley": w.hud._rebuild()

# ---------------------------------------------------------------- the card
func step(dt: float) -> void:
	_sure = maxf(0.0, _sure - dt)
	if waiting() and not w.resting() and w.st.get("raid", {}).is_empty(): matter.left = maxf(0.0, matter.left - dt)   # the host holds the time then, too
	_fade = minf(1.0, _fade + dt / 0.28)
	_lay(); _tick()
func _lay() -> void:
	card.visible = waiting(); if not card.visible: return
	var h: int = matter.house; var greets: bool = matter.kind == "greeting"; var goods: bool = matter.kind == "goods"
	if _seal.house != h: _seal.house = h; _seal.queue_redraw()
	_title.text = ("%s greets you" if greets else "%s has a demand") % Data.HOUSES[h].name.trim_prefix("House of ")
	_chip.visible = goods; _have.visible = not greets
	if goods: _chip.item = matter.item
	if not greets:
		var have: float = float(w.have(matter.item)) if goods else floorf(w.st.credits); var enough: bool = have >= matter.n
		_have.text = Hues.lack("%s%s / %s" % ["" if goods else "◎ ", UI.short(have), UI.short(matter.n)], not enough); _have.add_theme_color_override("font_color", UI.GOOD if enough else UI.BAD)
	_time.text = UI.clock(matter.left); _time.add_theme_color_override("font_color", UI.BAD if matter.left <= D.warn else UI.BONE)
	_hint.visible = not (Pad.on and w.feature("votes").asks())   # the button answers the vote first
	card.reset_size(); _place()
## Under whatever else stands at the left edge.
func _place() -> void:
	var hud = w.hud; var y: float = hud.obj_card.position.y if not hud.obj_card.visible else 14.0
	for c: Control in [hud.obj_card, hud.pin_card, hud.deal_card]: if c.visible: y = maxf(y, c.position.y + c.size.y + 8.0)
	card.position.y = y; card.modulate.a = hud.obj_card.modulate.a * _fade

# ---------------------------------------------------------------- in the window of the great houses
## Points of favour that this answer brings with that house, as far as the crew knows its leader: a trait not yet found out may change it.
func favour(h: int, answer_: String, n: float) -> float:
	var l := w.feature("leaders"); return n * Leaders.known_weigh(l.after(h), l.found(h), ANSWERS[answer_][1])
func says(h: int, answer_: String) -> String:
	var t := "%s favour" % Seal.points(favour(h, answer_, D[answer_]))
	if not D.rival.has(answer_): return t
	var r := Wrath.rival(h); var l := w.feature("leaders")
	return "%s. %s: %s" % [t, Data.HOUSES[r].name, Seal.points(D.rival[answer_] * Leaders.known_weigh(l.after(r), l.found(r), Demands.ODD[answer_]))]
## What stands where the table was. c: the page, to say where a controller starts.
func sheet(c: Control, wide: float) -> Control:
	var h: int = matter.house; var greets: bool = matter.kind == "greeting"; var goods: bool = matter.kind == "goods"; var inner := wide - 40.0
	var p := UI.card(16); var v := UI.v(10); p.add_child(v); _ui = {id = matter.id}
	var title_: String = "The %s greets you" % Data.HOUSES[h].name if greets else "They demand %s %s" % [Data.fmt(matter.n), Data.ITEMS[matter.item].name.to_lower() if goods else "talents"]
	v.add_child(UI.wrap(UI.label(title_, 17, UI.BONE, "body", 800), inner))
	if not greets:
		var r := UI.h(6); v.add_child(r)
		if goods: r.add_child(UI.Chip.make(matter.item, 18))
		_ui.have = UI.label("", 14); r.add_child(_ui.have)
	_ui.left = UI.label("", 14); v.add_child(_ui.left)
	for a: String in ["honour", "plain", "defy"] if greets else ["give", "refuse"]:
		var r := UI.h(12); v.add_child(r); var b := UI.button(ANSWERS[a][0], reply.bind(a), a == "give", 15, Vector2(18, 7)); b.custom_minimum_size.x = 120; b.set_meta("what", "demand_" + a); r.add_child(b)
		var t := UI.wrap(UI.label(says(h, a), 14), inner - 132.0); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(t); _ui[a] = b
	if not greets: _ui.why = UI.wrap(UI.label("", 13, UI.BAD), inner); v.add_child(_ui.why)
	v.add_child(UI.wrap(UI.label("No answer in time is an insult: %s favour" % Seal.points(favour(h, "refuse", D.silence)), 13, UI.DIM), inner))
	c.get_parent().set_meta("first", _ui.plain if greets else _ui.refuse)   # a controller starts where nothing is spent
	_tick()
	return p
func _tick() -> void:
	if not waiting() or _ui.get("id", 0) != matter.id or not is_instance_valid(_ui.left): return
	_ui.left.text = "Time left %s" % UI.clock(matter.left); _ui.left.add_theme_color_override("font_color", UI.BAD if matter.left <= D.warn else UI.BONE)
	if not _ui.has("have"): return
	var goods: bool = matter.kind == "goods"; var have: float = float(w.have(matter.item)) if goods else floorf(w.st.credits); var why := short_()
	_ui.have.text = "You have %s%s" % ["" if goods else "◎ ", Data.fmt(have)]; _ui.have.add_theme_color_override("font_color", UI.GOOD if why == "" else UI.BAD)
	_ui.why.text = why; _ui.why.visible = why != ""; _ui.give.disabled = why != ""
