extends Feature
## The council of the houses, as this machine knows it: a slim card at the left while it sits, what stands in the window of the great houses in place of the table, see
## features/parley.gd, and the rule in force. The rules are in scripts/sim/parts/council.gd: this side asks the same `Council.lean` as the host. The seconds are counted down here.

const C := Data.COUNCIL
const SURE := 3.0   ## seconds for which what you have just done is believed before the host says otherwise
const Seal := preload("res://scripts/client/features/parley.gd")
const WHY := {war = "at war with you", debt = "you called in a debt", sworn = "sworn to you", cold = "thinks ill of you", likes = "likes you", leader = "its leader wants it"}

var rule := ""          ## in force
var open := {}          ## {id, pair, left, crew, bought}, {} : none
var card := UI.Plate.new(Vector4(24, 7, 14, 8), {cut = Vector4(0, 12, 12, 0), bar = UI.COPPER, bar_w = 9.0})
var _new := 0           ## the last council that was announced
var _crew := [0.0, -1]  ## seconds for which the host may still not know of your vote, and the vote
var _bought := {}       ## house -> the same for a debt called in
var _vote := UI.label("", 13); var _time := UI.label("", 13); var _hint := UI.Keys.make("{audience} vote", 13)
var _ui := {}           ## the parts of the open sheet that change

func _ready() -> void:
	var v := UI.v(3); card.add_child(v); v.add_child(UI.label("The houses sit in council", 13, UI.BONE, "body", 700))
	var row := UI.h(6); row.custom_minimum_size.x = 214; v.add_child(row); row.add_child(_vote); row.add_child(UI.gap()); row.add_child(_time); v.add_child(_hint)
	card.visible = false; w.hud._pin(card, 0, 0, Vector2(-8, 260), Vector2.ZERO); card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	for c: Control in [w.hud.obj_card, w.hud.pin_card, w.hud.deal_card]: c.item_rect_changed.connect(_place); c.visibility_changed.connect(_place)

func waiting() -> bool: return not open.is_empty()
## What stands in the contracts tab, or "".
func ruling() -> String: return "From the council: %s" % C.decrees[rule].say if rule else ""

# ---------------------------------------------------------------- what the host says
## The seconds of the host are whole minutes, rounded up: what is counted here stays as long as it fits with them.
static func _run(was: float, now: float) -> float: return was if was > 0.0 and was <= now and now - was < 60.0 else now
func state(d: Dictionary) -> void:
	rule = d.get("rule", "")
	var was := open; var l: Dictionary = d.get("open", {}).duplicate(true); var same: bool = not l.is_empty() and was.get("id", 0) == l.id
	if not same: _crew = [0.0, -1]; _bought = {}
	if not l.is_empty():
		l.left = _run(was.left if same else 0.0, float(l.left))
		if _crew[0] > 0.0:
			if l.crew == _crew[1]: _crew = [0.0, -1]
			else: l.crew = _crew[1]
		for h: int in _bought.keys():
			if h in l.bought: _bought.erase(h)
			else: l.bought.append(h)
		if l.id != _new: _new = l.id; Sfx.play("bell2", null, 0.5)
	open = l
	if waiting() and not same or not waiting() and not was.is_empty(): _renew()
	else: _tick()
	_lay()
## The window is made anew if it shows the council, else only its button changes.
func _renew() -> void:
	var f: Feature = w.feature("parley")
	if w.hud.win == null or w.hud.tab != "parley": return
	if f.meeting: w.hud.renew()
	else: f._refresh()

# ---------------------------------------------------------------- what you do
## The demand comes first, see features/demands.gd.
func command(a: String) -> bool:
	if a != "audience" or not waiting() or w.feature("demands").waiting(): return false
	var f: Feature = w.feature("parley")
	if w.hud.win != null and w.hud.tab == "parley" and f.meeting: w.hud.close()
	elif w.hud.win != null and w.hud.tab == "parley": f.sit(true)
	else: f.meeting = true; f.asking = false; f.sending = false; w.hud.open("parley")
	return true
func see() -> Dictionary:
	var war: Feature = w.feature("war")
	return {pair = open.pair, rep = w.st.rep, war = range(4).map(war.with), sworn = w.feature("fealty").oath.keys(), bought = open.bought, aims = range(4).map(w.feature("leaders").after), crew = open.crew}
## Alone it shows at once. Else the crew is asked first.
func vote(i: int) -> void:
	if not waiting(): return
	Net.send("council", [open.id, i])
	if w.feature("fealty").alone(): open.crew = i; _crew = [SURE, i]
	_tick(); _lay()
## Can a debt buy their vote?
func can_sway(h: int) -> bool: return waiting() and w.feature("envoys").owed(h) > 0 and not h in open.bought and not w.feature("war").with(h) and not w.feature("fealty").oath.has(h)
func sway(h: int) -> void:
	if not can_sway(h): return
	Net.send("sway", [open.id, h]); w.feature("envoys").spent(h); open.bought.append(h); _bought[h] = SURE; _tick()

# ---------------------------------------------------------------- the card
func step(dt: float) -> void:
	_crew[0] = maxf(0.0, _crew[0] - dt); for h: int in _bought.keys(): _bought[h] -= dt; if _bought[h] <= 0.0: _bought.erase(h)
	if waiting() and not w.resting() and w.st.get("raid", {}).is_empty(): open.left = maxf(0.0, open.left - dt)   # the host holds the time then, too
	_lay(); _tick()
func _lay() -> void:
	card.visible = waiting() and not w.feature("demands").waiting(); if not card.visible: return
	var voted: bool = open.crew >= 0
	_vote.text = "Your vote is in" if voted else "You have not voted"; _vote.add_theme_color_override("font_color", UI.GOOD if voted else UI.AMBER)
	_time.text = UI.clock(open.left); _time.add_theme_color_override("font_color", UI.BAD if open.left <= C.warn else UI.BONE)
	_hint.visible = not (Pad.on and w.feature("votes").asks())   # the button answers the vote first
	card.reset_size(); _place()
## Under whatever else stands at the left edge.
func _place() -> void:
	var hud = w.hud; var y: float = hud.obj_card.position.y if not hud.obj_card.visible else 14.0
	for c: Control in [hud.obj_card, hud.pin_card, hud.deal_card]: if c.visible: y = maxf(y, c.position.y + c.size.y + 8.0)
	card.position.y = y; card.modulate.a = hud.obj_card.modulate.a

# ---------------------------------------------------------------- in the window of the great houses
## What stands where the table was. c: the page, to say where a controller starts.
func sheet(c: Control, wide: float) -> Control:
	var f: Feature = w.feature("parley"); var inner := wide - 40.0
	var p := UI.card(16); var v := UI.v(8); p.add_child(v); _ui = {sheet = p, id = open.id, rules = [], rows = []}
	var top := UI.h(10); v.add_child(top); top.add_child(UI.label("The council of the houses", 17, UI.BONE, "body", 800)); top.add_child(UI.gap())
	_ui.left = UI.label("", 14); top.add_child(_ui.left)
	var pair := UI.h(12); v.add_child(pair); var wide_ := (inner - 120.0) * 0.5
	for i in 2:
		var q: Dictionary = C.decrees[open.pair[i]]; var col := UI.v(4); col.custom_minimum_size.x = wide_
		var b := UI.button(q.name, vote.bind(i), false, 15, Vector2(10, 7)); b.set_meta("what", "council_%d" % i); col.add_child(b)
		var t := UI.wrap(UI.label(q.say, 13, UI.GOOD if q.good else UI.BAD), wide_); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; col.add_child(t); _ui.rules.append(b)
		pair.add_child(col)
		if i == 0:
			var n := UI.label("", 30, UI.BONE, "num", 700); n.custom_minimum_size.x = 96; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pair.add_child(n); _ui.count = n
	_ui.mine = UI.label("", 13); v.add_child(_ui.mine)
	for h in 4:
		var r := UI.h(8); v.add_child(r); var seal := Seal.Swatch.new(); seal.house = h; seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(seal)
		var name_ := UI.label(Data.HOUSES[h].name.trim_prefix("House of "), 13, UI.BONE, "body", 700); name_.custom_minimum_size.x = 76; r.add_child(name_)
		var way := UI.label("", 13); way.custom_minimum_size.x = 120; r.add_child(way)
		var why := UI.label("", 13, UI.DIM); why.size_flags_horizontal = Control.SIZE_EXPAND_FILL; why.clip_text = true; r.add_child(why)
		var b := UI.button("Call in a debt", sway.bind(h), false, 12, Vector2(8, 2)); b.set_meta("what", "sway%d" % h); r.add_child(b)
		_ui.rows.append([way, why, b])
	v.add_child(UI.wrap(UI.label("A tie goes to the burden. With no vote from you, every house thinks %d less of you." % int(-C.silence), 13, UI.DIM), inner))
	var end := UI.h(10); end.alignment = BoxContainer.ALIGNMENT_END; v.add_child(end)
	var back := UI.button("Back", f.sit.bind(false), false, 14, Vector2(18, 7)); back.set_meta("what", "council_back"); end.add_child(back)
	c.get_parent().set_meta("first", back)   # a controller starts where nothing is spent
	_tick()
	return p
func _tick() -> void:
	if not waiting() or _ui.get("id", 0) != open.id or w.hud == null or w.hud.win == null or w.hud.tab != "parley" or not is_instance_valid(_ui.sheet): return   # what was shown is gone
	_ui.left.text = "Time left %s" % UI.clock(open.left); _ui.left.add_theme_color_override("font_color", UI.BAD if open.left <= C.warn else UI.BONE)
	var can := see(); var n := Council.count(can); _ui.count.text = "%d to %d" % n
	for i in 2: UI.faces(_ui.rules[i], open.crew == i, 6.0)
	_ui.mine.text = "Your vote: %s" % C.decrees[open.pair[open.crew]].name if open.crew >= 0 else "You have not voted"; _ui.mine.add_theme_color_override("font_color", UI.BONE if open.crew >= 0 else UI.AMBER)
	for h in 4:
		var q := Council.lean(h, can); var l: Array = _ui.rows[h]
		l[0].text = C.decrees[open.pair[q[0]]].name if q[0] >= 0 else "Waits for you"
		l[1].text = WHY[q[1]]; l[2].visible = can_sway(h)
