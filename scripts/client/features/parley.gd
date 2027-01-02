extends Feature
## Bargaining with the great houses, as it is seen: whoever speaks for a house stands at the left (`ParleyStage`), the table at the right. The rules and the sum
## are in scripts/sim/parts/parley.gd: this side asks the same `Parley.weigh` as the host, so that the balance answers at once.
## `told` is what the part says, its seconds counted down here. `drafts` is what you have laid on the table yourself, by house.

const D := Data.PARLEY
const PACTS := ["peace", "passage", "trade", "aid", "hold"]
const ROWS := {give = "Your talents", goods = "Your goods", take = "What they give", mood = "How they feel", debt = "They owe you", fear = "They fear you", rival = "Their rival is your friend", oath = "You broke your word"}
const STAGE := Vector2(520, 580)
const RIGHT := 1112.0 - STAGE.x - 16.0   ## what is left beside him for the table
## What is said, each letter for letter out of the King James Bible. For each house: when it is your enemy, when it is neither, when it is your friend.
const GREETS := [
	{hostile = "Come to me, and I will give thy flesh unto the fowls of the air",   # 1 Samuel 17:44
		neutral = "Art thou for us, or for our adversaries?",   # Joshua 5:13
		friend = "Is thine heart right, as my heart is with thy heart?"},   # 2 Kings 10:15
	{hostile = "The night cometh, when no man can work.",   # John 9:4
		neutral = "Surely the bitterness of death is past.",   # 1 Samuel 15:32
		friend = "Stolen waters are sweet, and bread eaten in secret is pleasant."},   # Proverbs 9:17
	{hostile = "Is not the whole land before thee? separate thyself, I pray thee, from me",   # Genesis 13:9
		neutral = "What will ye give me",   # Matthew 26:15
		friend = "A friend loveth at all times, and a brother is born for adversity."},   # Proverbs 17:17
	{hostile = "Every tree that bringeth not forth good fruit is hewn down, and cast into the fire.",   # Matthew 7:19
		neutral = "Can two walk together, except they be agreed?",   # Amos 3:3
		friend = "Iron sharpeneth iron; so a man sharpeneth the countenance of his friend."},   # Proverbs 27:17
]
const AGREES := "Behold, I would it might be according to thy word."   # Genesis 30:34
const REFUSES := "It is naught, it is naught"   # Proverbs 20:14
const NO_PEACE := "What hast thou to do with peace? turn thee behind me."   # 2 Kings 9:18
const BROKEN := "The words of his mouth were smoother than butter, but war was in his heart"   # Psalm 55:21
const WAR_VERSE := "Let not him that girdeth on his harness boast himself as he that putteth it off."   # 1 Kings 20:11

var stage := ParleyStage.new()
var house := 0                   ## whose hall the window shows
var told := {fear = [], purse = [], down = [], pacts = [], offers = {}, oath = 0.0}
var drafts := {}                 ## house -> terms that you have laid out yourself. None: theirs, if they made an offer, else nothing
var said := ""                   ## what the speaker says
var pending := []                ## [house, "yes" or "no"]: what you have already seen them answer, before the host says so
var asking := false              ## the window asks whether you mean to declare war on this house
var sending := false             ## the window shows your envoys, see features/envoys.gd
var meeting := false             ## the window shows the council, see features/council.gd
var winning := false             ## the window shows the ways to win and the trial, see features/crowns.gd
var _ui := {}                    ## the parts of the open window that change

func _ready() -> void: add_child(stage)

# ---------------------------------------------------------------- what the host says
## The seconds of the host are whole minutes, rounded up. What is counted here stays as long as it fits with them.
static func _run(was: float, now: float) -> float: return was if was > 0.0 and was <= now and now - was < 60.0 else now
func state(d: Dictionary) -> void:
	var was_offer := {}; for h: int in told.offers: was_offer[h] = told.offers[h][0]
	var pacts: Array = []
	for q: Array in d.get("pacts", []): pacts.append([q[0], q[1], _run(Parley.time_left(told.pacts, q[0], q[1]), float(q[2])), q[3]])
	var offers := {}
	for h: int in d.get("offers", {}):
		var q: Array = d.offers[h]; var t := Parley.read(q[0]); if t.is_empty(): continue
		var same: bool = was_offer.has(h) and was_offer[h] == t
		offers[h] = [t, _run(told.offers[h][1] if same else 0.0, float(q[1]))]
		if not same and drafts.get(h) == Parley.nothing(): drafts.erase(h)
	told = {fear = d.get("fear", []), purse = d.get("purse", []), down = d.get("down", []), pacts = pacts, offers = offers, oath = _run(told.oath, float(d.get("oath", 0.0)))}
func step(dt: float) -> void:
	told.oath = maxf(0.0, told.oath - dt)
	for q: Array in told.pacts.duplicate(): q[2] -= dt; if q[2] <= 0.0: told.pacts.erase(q)
	for h: int in told.offers.keys(): told.offers[h][1] -= dt; if told.offers[h][1] <= 0.0: told.offers.erase(h)
	_ui_tick(dt)

## emit("parley", [house, what, pact ids, who spoke]): yes, no, offer, broken, quit.
func on(m: String, d: Variant) -> bool:
	if m != "parley": return false
	var h: int = d[0]; var what: String = d[1]; var mine: bool = w.my_id >= 0 and d[3] == w.my_stat()[1]
	var seen: bool = mine and pending == [h, what]
	if mine and what in ["yes", "no"]:
		pending = []
		if what == "yes": drafts.erase(h)
	if what == "offer" and drafts.get(h) == Parley.nothing(): drafts.erase(h)
	if not seen and h == house: answer(what, d[2])
	_refresh(); return true

## What the host says of a war, handed on by features/war.gd. others: who joins the league.
func on_war(h: int, what: String, others: Array) -> void:
	if asking and h == house and what != "over": asking = false; w.hud._rebuild()
	if what == "over":
		if h == house and said in [WAR_VERSE, BROKEN]: said = GREETS[h][mood(h)]; stage.gesture("speak")
	elif what == "treachery":
		if h == house: answer("broken")
		elif house in others: answer("war")
	elif h == house and said != WAR_VERSE: answer("war")
	_refresh()
func war() -> Feature: return w.feature("war")

# ---------------------------------------------------------------- what is needed to judge
func see(h: int) -> Dictionary:
	var truce: Array = w.feature("wrath").truce
	return Parley.see(h, w.st.level, Data.CREWS[w.crew].cost, w.st.rep, float(told.fear[h]) if told.fear else 0.0, float(told.purse[h]) / 100.0 if told.purse else 1.0, told.oath, told.pacts, float(truce[h]) if truce else 0.0, war().with(h), w.feature("leaders").after(h), w.feature("envoys").owed(h))
func offered(h: int) -> bool: return told.offers.has(h) and not drafts.has(h)
## What lies on the table for that house.
func terms(h: int) -> Dictionary: return drafts[h] if drafts.has(h) else told.offers[h][0] if told.offers.has(h) else Parley.nothing()
## The draft, to change it: what they had offered is where it starts.
func draft(h: int) -> Dictionary:
	if not drafts.has(h): drafts[h] = terms(h).duplicate(true)
	return drafts[h]
## Why nobody talks with that house at all right now, or "".
func shut_(h: int) -> String:
	if w.st.level < D.level: return "They listen once you are a %s" % Data.PROPHECIES[D.level].title
	if not w.fac.trading(): return "Raise a trade mast first"
	var raid: Dictionary = w.st.get("raid", {})
	if not raid.is_empty() and raid.get("house", -1) == h: return "Their raid is on the field"
	return ""
## What you would have to hand over and have not got, or "".
func short_of(t: Dictionary) -> String:
	if t.give > w.st.credits: return "You have only %s talents" % Data.fmt(floorf(w.st.credits))
	if t.item != "" and t.n > w.have(t.item): return "Missing: %s %s" % [Data.fmt(t.n - w.have(t.item)), Data.ITEMS[t.item].name.to_lower()]
	return ""
## Why Propose is off, or "".
func why_not_send(h: int) -> String:
	var why := shut_(h); if why != "": return why
	var t := terms(h)
	if t == Parley.nothing(): return "Put something on the table"
	if t.item != "" and t.n == 0: return "Say how many"
	why = Parley.refuses(see(h), t); if why != "": return why
	return short_of(t)
func mood(h: int) -> String: var k := Wrath.bond(w.st.rep[h]); return "hostile" if k in ["sworn", "hostile"] else "friend" if k in ["friend", "ally"] else "neutral"
static func points(x: float) -> String: var n := roundi(x); return "+%d" % n if n > 0 else "−%d" % -n if n < 0 else "+0"
## [words, colour] of how they stand to what is on the table.
func verdict(h: int) -> Array:
	var t := terms(h); var c := see(h)
	if t == Parley.nothing() or shut_(h) != "": return ["", UI.DIM]
	if offered(h): return ["Their offer stands %s" % UI.clock(told.offers[h][1]), UI.BONE]
	if Parley.agrees(c, t): return ["They agree", UI.GOOD]
	var x := Parley.sum(Parley.weigh(c, t))
	if x <= -10.0: return ["They refuse", UI.BAD]
	return ["Not yet", UI.AMBER]

# ---------------------------------------------------------------- what you do
func open_on(h: int) -> void:
	asking = false; sending = false; meeting = false; winning = false; _turn_to(h); w.hud.open("parley")
## The speaker of that house comes forward and greets you.
func _turn_to(h: int) -> void:
	house = h; stage.look(h, h in told.down); said = greeting(h); stage.gesture("threat" if war().with(h) or mood(h) == "hostile" else "speak")
## What he says when you come before him.
func greeting(h: int) -> String: return WAR_VERSE if war().with(h) else GREETS[h][mood(h)]
func choose(h: int) -> void:
	if h == house: return
	asking = false; sending = false; meeting = false; winning = false; _turn_to(h); w.hud._rebuild()
## Declaring war is asked about first.
func ask_war(on_: bool) -> void: asking = on_; sending = false; meeting = false; winning = false; w.hud._rebuild()
## Your envoys in place of the table, and back.
func envoys(on_: bool) -> void: sending = on_; asking = false; meeting = false; winning = false; w.hud._rebuild()
## The council of the houses in place of the table, and back.
func sit(on_: bool) -> void: meeting = on_; asking = false; sending = false; winning = false; w.hud._rebuild()
## The ways to win the game of houses in place of the table, and back.
func win(on_: bool) -> void: winning = on_; asking = false; sending = false; meeting = false; w.hud._rebuild()
func declare_war() -> void:
	var h := house; asking = false; drafts.erase(h); war().declare(h)
	if w.feature("fealty").alone(): answer("war")   # else the crew is asked first
	w.hud._rebuild()
## He answers: a gesture, a sound, and a verse, where there is one to say.
func answer(what: String, ids: Array = []) -> void:
	match what:
		"yes": stage.gesture("yes"); said = AGREES; Sfx.play("bell3", null, 0.35)
		"no": stage.gesture("no"); said = NO_PEACE if "peace" in ids else REFUSES; Sfx.play("bell1", null, 0.3)
		"offer": stage.gesture("speak"); said = greeting(house); Sfx.play("bell4", null, 0.3)
		"war": stage.gesture("threat"); said = WAR_VERSE; Sfx.play("horn", null, 0.3)
		"broken": stage.gesture("threat"); said = BROKEN; Sfx.play("horn", null, 0.3)
		"quit": stage.gesture("no"); said = greeting(house)
		"honour": stage.gesture("yes"); Sfx.play("bell3", null, 0.35)
		"plain": stage.gesture("speak"); Sfx.play("bell4", null, 0.3)
		"defy": stage.gesture("threat"); Sfx.play("horn", null, 0.3)
		"silence": stage.gesture("no"); Sfx.play("bell1", null, 0.3)
func propose() -> void:
	var h := house; if why_not_send(h) != "": return
	var t: Dictionary = terms(h).duplicate(true); var yes := Parley.agrees(see(h), t)
	pending = [h, "yes" if yes else "no"]; answer(pending[1], t.pacts); Net.send("parley", [h, t])
	if yes and t.get("debt", false): w.feature("envoys").spent(h)
	_refresh()
func reply(yes: bool) -> void:
	var h := house; if not told.offers.has(h): return
	if yes and short_of(told.offers[h][0]) != "": return
	pending = [h, "yes" if yes else "no"]; answer(pending[1]); Net.send("parley_answer", [h, yes]); told.offers.erase(h); drafts.erase(h); _refresh()
func balance() -> void:
	var h := house; var q := Parley.balanced(see(h), terms(h)); drafts[h] = q; _refresh()
func quit_pact(id: String) -> void: Net.send("parley_quit", [house, id]); _refresh()
func set_pact(id: String, on_: bool) -> void:
	var t := draft(house)
	if on_ and not id in t.pacts: t.pacts.append(id)
	elif not on_: t.pacts.erase(id)
	if id == "hold": t.foe = -1
	_refresh()
func set_debt(on_: bool) -> void: draft(house).debt = on_; _refresh()
func set_foe(h: int) -> void: var t := draft(house); t.foe = h; if not "hold" in t.pacts: t.pacts.append("hold")
func set_item(k: String) -> void:
	var t := draft(house)
	if t.item == k: t.item = ""; t.n = 0
	else: t.item = k; t.n = 0
	_refresh()
func set_number(key: String, s: String) -> void:
	var t := draft(house); var x := minf(float(s), Parley.MOST)
	if key == "n": t.n = int(minf(x, 1e9))
	else: t[key] = x
	_refresh()

# ---------------------------------------------------------------- the window
func page() -> Array: return ["parley", "The great houses"] if w.st.level >= D.level else []
func page_size() -> Vector2: return Vector2(1192, 690)
func warm(_stand: Node3D) -> void: stage.warm()
func rehearse(on_: bool) -> void:
	if not on_: said = ""

func draw_page(c: Control) -> void:
	w.hud._head(c, "The great houses"); _ui = {}
	if said == "": said = greeting(house)
	stage.look(house, house in told.down)
	var row := UI.h(16); c.add_child(row); row.add_child(_left()); var right := UI.v(3); right.custom_minimum_size.x = RIGHT; row.add_child(right)
	right.add_child(_tabs()); right.add_child(_standing()); right.add_child(_running())
	if asking: right.add_child(_question(c))
	elif sending: right.add_child(w.feature("envoys").sheet(c, RIGHT))
	elif meeting and w.feature("council").waiting(): right.add_child(w.feature("council").sheet(c, RIGHT))
	elif winning: right.add_child(w.feature("crowns").sheet(c, RIGHT))
	elif w.feature("demands").about(house): right.add_child(w.feature("demands").sheet(c, RIGHT))
	else:
		right.add_child(w.feature("fealty").row())
		var table := UI.h(12); right.add_child(table); var money := UI.v(4); table.add_child(money); money.add_child(_yours()); money.add_child(_theirs()); table.add_child(_treaty())
		right.add_child(UI.gap()); right.add_child(_balance())
	w.hud.live.append(_refresh); _refresh()

## The speaker, and over his feet who he is and what he says.
func _left() -> Control:
	var c := Control.new(); c.custom_minimum_size = STAGE; c.clip_contents = true
	var f := stage.face(); f.set_anchors_preset(Control.PRESET_FULL_RECT); c.add_child(f)
	var plate := PanelContainer.new(); plate.add_theme_stylebox_override("panel", UI.box(Color(UI.INK, 0.9), 8, Vector2(12, 3), "up", Hues.house(house))); plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); plate.grow_vertical = Control.GROW_DIRECTION_BEGIN; plate.offset_left = 6; plate.offset_right = -6; plate.offset_top = -4; plate.offset_bottom = -4; c.add_child(plate)
	var v := UI.v(0); plate.add_child(v); var top := UI.h(10); v.add_child(top)
	var who: String = "Steward" if house in told.down else ParleyStage.View.WHO[Parley.CAPTAINS[house]][2]
	top.add_child(UI.title(who, 16)); var of := UI.label(Data.HOUSES[house].name, 12, UI.DIM, "body", 600); of.size_flags_vertical = Control.SIZE_SHRINK_END; top.add_child(of)
	var man := UI.h(4); v.add_child(man); _ui.traits = man; _ui.traits_key = "?"
	var says := UI.wrap(UI.label("", 13, UI.BONE, "slant", 600), STAGE.x - 40.0); v.add_child(says); _ui.says = says
	var why := UI.v(2); why.position = Vector2(6, 6); why.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(why); _ui.reasons = why; _ui.reasons_key = "?"
	return c
## A small plate for a few words, into whose row more can be put.
static func _chip(in_: Control, words: String, col := UI.BONE) -> HBoxContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UI.box(UI.SUNK, 5, Vector2(6, 0), "down")); var r := UI.h(4); p.add_child(r)
	r.add_child(UI.label(words, 12, col)); in_.add_child(p); return r
static func _clear(c: Control) -> void: for q in c.get_children(): c.remove_child(q); q.queue_free()
## Who the leader is: what he is after, the traits you know, and one "?" for each that you do not.
func _leader_chips(h: int) -> void:
	var l := w.feature("leaders"); var aim_: String = l.after(h); var known: Array = l.found(h); var key_ := str([h, aim_, known, l.known.size()])
	if key_ == _ui.traits_key: return
	_ui.traits_key = key_; _clear(_ui.traits)
	if l.known.is_empty(): return
	var said: Array = [Data.LEADERS.aims[aim_]] if aim_ != "" else []
	for t: String in known: said.append(Data.LEADERS.traits[t])
	for q: Dictionary in said: _chip(_ui.traits, q.name).get_parent().tooltip_text = q.text
	for i in 2 - known.size(): _chip(_ui.traits, "?", UI.DIM).get_parent().tooltip_text = "Gifts, wrongs, pacts and raids can show you this"
## Why his house thinks of you what it does: each reason with its points and the time until it has faded away.
func _reason_chips(h: int) -> void:
	var l: Array = w.feature("opinions").reasons(h); var key_ := str([h, l])
	if key_ == _ui.reasons_key: return
	_ui.reasons_key = key_; _clear(_ui.reasons)
	for q: Array in l:
		var words: String = Wrath.WHY[q[0]]; var r := _chip(_ui.reasons, words.left(1).to_upper() + words.substr(1))
		var name_: Label = r.get_child(0); name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_theme_constant_override("separation", 8)
		var n := UI.label(points(q[1]), 12, UI.GOOD if q[1] > 0 else UI.BAD, "num", 700); n.custom_minimum_size.x = 30; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; r.add_child(n)
		var t := UI.label(Tidings.since(int(q[2]) * 60000), 12, UI.DIM, "num"); t.custom_minimum_size.x = 48; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; r.add_child(t)

## The four houses in their colours, with a mark on one that has made an offer or asks something of you. A controller goes through them with its shoulder buttons.
func _tabs() -> Control:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UI.box(UI.SUNK, 8, Vector2(4, 4), "down")); var r := UI.h(2); p.add_child(r)
	p.set_meta("i", house); p.set_meta("main", true); p.add_to_group("tabs"); _ui.marks = []; _ui.swords = []
	for h in 4:
		var on_ := h == house; var b := UI.button(Data.HOUSES[h].name.trim_prefix("House of "), choose.bind(h), on_, 14, Vector2(10, 6)); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.set_meta("what", "house%d" % h); r.add_child(b)
		var col := Hues.house(h)
		for k: String in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, UI.box(UI.INK if on_ else UI.SUNK, 6, Vector2(10, 6), "up" if on_ else "flat", col, Vector2.ZERO))
		var chip := Swatch.new(); chip.house = h; chip.position = Vector2(9, 9); b.add_child(chip)
		var mark := Mark.new(); _at_end(mark, b, 6.0); _ui.marks.append(mark)
		var swords := Swords.new(); _at_end(swords, b, 6.0); _ui.swords.append(swords)
	return p
static func _at_end(c: Control, on_: Control, in_: float) -> void: c.set_anchors_preset(Control.PRESET_CENTER_RIGHT); c.offset_left = -in_ - 14.0; c.offset_right = -in_; c.offset_top = -7; c.offset_bottom = 7; on_.add_child(c)
## How it stands with this house: nothing is in the middle of the bar. Beside the level war is declared, and what has come of that.
func _standing() -> Control:
	var v := UI.v(3); var g := Needle.new(); g.full = 100.0; g.dot = false; g.custom_minimum_size = Vector2(RIGHT, 12); v.add_child(g); var t := UI.h(10); t.custom_minimum_size.y = 28; v.add_child(t)
	var k := UI.label("", 14, UI.BONE, "body", 700); t.add_child(k); var u := UI.label("", 13, UI.DIM); u.clip_text = true; u.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.add_child(u)
	var swords := Swords.new(); swords.size_flags_vertical = Control.SIZE_SHRINK_CENTER; t.add_child(swords); var at := UI.label("", 14, UI.BAD, "body", 800); t.add_child(at)
	var e := UI.button("Envoys", func(): envoys(not sending), false, 13, Vector2(12, 4)); e.set_meta("what", "envoys"); t.add_child(e); _ui.envoys = e
	var m := UI.button("Council", func(): sit(not meeting), false, 13, Vector2(12, 4)); m.set_meta("what", "council"); t.add_child(m); _ui.council = m
	var q := UI.button("Victory", func(): win(not winning), false, 13, Vector2(12, 4)); q.set_meta("what", "crowns"); t.add_child(q); _ui.crowns = q
	var b := UI.button("Declare war", ask_war.bind(true), false, 13, Vector2(12, 4)); b.set_meta("what", "war"); t.add_child(b)
	_ui.gauge = g; _ui.bond = k; _ui.note = u; _ui.swords_at = swords; _ui.at_war = at; _ui.war = b
	return v
## Pacts that run with this house, each with its time and a way out, and whoever stands together against you.
func _running() -> Control:
	var v := UI.v(2); var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 6); f.add_theme_constant_override("v_separation", 4); f.custom_minimum_size = Vector2(RIGHT, 28); v.add_child(f); _ui.running = f; _ui.chips = []; _ui.running_key = "?"
	var l := UI.wrap(UI.label("", 13, UI.BAD, "body", 700), RIGHT); v.add_child(l); _ui.league = l
	return v
## What declaring war on this house does, and the two answers to it.
func _question(c: Control) -> Control:
	var p := UI.card(16); var v := UI.v(10); p.add_child(v); var x: float = w.st.rep[house]
	v.add_child(UI.wrap(UI.label("Declare war on the %s?" % Data.HOUSES[house].name, 17, UI.BONE, "body", 800), RIGHT - 40.0))
	var ends: Array = told.pacts.filter(func(q): return q[0] == house).map(func(q): return D.pacts[q[1]].name)
	var l := ["Every pact with them ends: " + ", ".join(ends) if ends else "No pact can be had but peace"]
	var truce: Array = w.feature("wrath").truce
	if truce and truce[house] > 0.0: l.append("The truce for their captain ends")
	if w.feature("fealty").oath.has(house): l.append("Their oath to you ends")
	l.append("Their favour falls to %s" % points(minf(x, Data.WAR.declared)))
	l.append("The war begins in %d minutes" % int(Data.WAR.arm / 60.0))
	for q: String in l: v.add_child(UI.wrap(UI.label(q, 14), RIGHT - 40.0))
	var r := UI.h(10); r.alignment = BoxContainer.ALIGNMENT_END; v.add_child(r)
	var no := UI.button("Cancel", ask_war.bind(false), false, 14, Vector2(18, 7)); no.set_meta("what", "war_no"); r.add_child(no)
	var yes := UI.button("Declare war", declare_war, true, 15, Vector2(22, 8)); yes.set_meta("what", "war_yes"); r.add_child(yes)
	c.get_parent().set_meta("first", no)   # a controller starts at the answer that does no harm
	return p
func _column(title_: String, wide: float) -> VBoxContainer:
	var v := UI.v(6); v.custom_minimum_size.x = wide; v.add_child(UI.label(title_, 15, UI.DIM, "body", 800)); return v
func _field(key: String, wide: float) -> LineEdit:
	var e := UI.edit("", "0", func(_s): pass, wide); e.custom_minimum_size.y = 32; e.max_length = 15; e.alignment = HORIZONTAL_ALIGNMENT_RIGHT; e.context_menu_enabled = false; e.set_meta("what", "parley_" + key); e.set_meta("done", func(_t): e.release_focus())
	e.text_changed.connect(func(s: String):
		var d := digits(s); var shows := "" if d == "" else Data.fmt(float(d))
		if shows != s:   # the caret stays behind the same figure
			var before := digits(s.left(e.caret_column)).length(); var at := 0
			while at < shows.length() and before > 0:
				if shows[at] != ",": before -= 1
				at += 1
			e.text = shows; e.caret_column = at
		set_number(key, d))
	return e
static func digits(s: String) -> String:
	var d := ""
	for ch in s: if ch >= "0" and ch <= "9": d += ch
	return d
## You give: talents, and one of the goods the house wants.
func _yours() -> Control:
	var v := _column("You give", 164.0); var r := UI.h(6); v.add_child(r); r.add_child(UI.label("◎", 18)); var e := _field("give", 136.0); r.add_child(e); _ui.give = e
	var g := UI.grid(4, 6); v.add_child(g); _ui.goods = {}
	for k: String in Data.HOUSES[house].wants:
		var b := Button.new(); b.custom_minimum_size = Vector2(37, 37); b.focus_mode = Control.FOCUS_NONE; b.tooltip_text = Data.ITEMS[k].name; b.set_meta("what", "good_" + k); UI.faces(b, false, 5.0)
		var chip := UI.Chip.make(k, 24); chip.mouse_filter = Control.MOUSE_FILTER_IGNORE; chip.position = Vector2(6.5, 6.5); chip.size = Vector2(24, 24); b.add_child(chip); b.pressed.connect(func(): Sfx.play("click"); set_item(k)); g.add_child(b); _ui.goods[k] = b
	var name_ := UI.label("", 14); name_.clip_text = true; name_.custom_minimum_size.x = 164; v.add_child(name_); _ui.item = name_
	var n := _field("n", 88.0); var have := UI.label("", 13, UI.DIM); have.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var q := UI.h(8); q.add_child(n); q.add_child(have); v.add_child(q); _ui.n = n; _ui.have = have; _ui.count_row = q
	return v
## The five pacts, each with what it does or why it cannot be had.
func _treaty() -> Control:
	var wide := RIGHT - 164.0 - 12.0; var v := _column("Treaty", wide); _ui.pacts = {}
	for id: String in PACTS:
		var r := UI.h(8); v.add_child(r); var s: UI.Switch = UI.toggle(false, func(x: bool): set_pact(id, x)); s.set_meta("what", "pact_" + id); s.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; r.add_child(s)
		var t := UI.v(0); r.add_child(t); var name_ := UI.label(D.pacts[id].name, 14, UI.BONE, "body", 700); t.add_child(name_); var d := UI.wrap(UI.label("", 12, UI.DIM), wide - 56.0); t.add_child(d)
		_ui.pacts[id] = {row = r, switch = s, name = name_, desc = d}
	var foes := UI.h(4); v.add_child(foes); _ui.foes = {}; _ui.foe_row = foes
	for h in 4:
		if h == house: continue
		var b := UI.button(Data.HOUSES[h].name.trim_prefix("House of "), func(): set_foe(h); _refresh(), false, 12, Vector2(8, 3)); b.set_meta("what", "foe%d" % h); foes.add_child(b); _ui.foes[h] = b
	return v
func _theirs() -> Control:
	var v := _column("They give", 164.0); var r := UI.h(6); v.add_child(r); r.add_child(UI.label("◎", 18)); var e := _field("take", 136.0); r.add_child(e); _ui.take = e
	var most := UI.wrap(UI.label("", 13, UI.DIM), 164.0); v.add_child(most); _ui.most = most
	var owe := UI.h(8); v.add_child(owe); var s: UI.Switch = UI.toggle(false, set_debt); s.set_meta("what", "parley_debt"); owe.add_child(s); var l := UI.label("Call in a debt", 14, UI.BONE, "body", 700); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; owe.add_child(l); _ui.debt = owe; _ui.debt_switch = s
	return v
## The rows of `weigh`, what they come to, and the buttons. Under them, why it cannot be done.
func _balance() -> Control:
	var wide := RIGHT; var v := UI.v(4)
	var flow := HFlowContainer.new(); flow.add_theme_constant_override("h_separation", 4); flow.add_theme_constant_override("v_separation", 2); flow.custom_minimum_size = Vector2(wide, 46); v.add_child(flow); _ui.rows = flow; _ui.rows_key = ""
	var head := UI.h(10); head.custom_minimum_size.y = 36; v.add_child(head); var needle := Needle.new(); needle.custom_minimum_size = Vector2(120, 18); needle.size_flags_vertical = Control.SIZE_SHRINK_CENTER; head.add_child(needle); _ui.needle = needle
	var say := UI.label("", 16, UI.BONE, "body", 800); say.clip_text = true; say.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(say); _ui.verdict = say
	var bal := UI.button("Balance it", balance, false, 14); bal.set_meta("what", "balance"); head.add_child(bal); _ui.balance = bal
	var send := UI.button("Propose", propose, true, 15, Vector2(22, 8)); send.set_meta("what", "propose"); head.add_child(send); _ui.propose = send
	var no := UI.button("Refuse", func(): reply(false), false, 14); no.set_meta("what", "refuse"); head.add_child(no); _ui.refuse = no
	var yes := UI.button("Accept", func(): reply(true), true, 15, Vector2(22, 8)); yes.set_meta("what", "accept"); head.add_child(yes); _ui.accept = yes
	var why := UI.wrap(UI.label("", 13, UI.BAD), wide); why.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; v.add_child(why); _ui.why = why
	return v

func _open() -> bool: return w.hud != null and w.hud.win != null and w.hud.tab == "parley" and not _ui.is_empty() and is_instance_valid(_ui.says)
func _ui_tick(_dt: float) -> void:
	if not _open(): asking = false; sending = false; meeting = false; winning = false
	elif (house in told.down) != stage.down: w.hud._rebuild()
## A figure into a field, unless somebody is typing there.
static func _put(e: LineEdit, x: float) -> void:
	var s := "" if x <= 0.0 else Data.fmt(x)
	if e.text != s and not e.has_focus(): e.text = s
## Brings the open window up to date, and builds nothing anew that somebody may be using.
func _refresh() -> void:
	if _ui.is_empty() or not is_instance_valid(_ui.says): return
	var h := house; var c := see(h); var t := terms(h); var x: float = w.st.rep[h]; var k := Wrath.bond(x); var closed := shut_(h); var theirs := offered(h)
	_ui.says.text = said
	var wars := war(); var demands := w.feature("demands")
	for i in 4:   # the swords at the end of its tab, and further in where a seal has that place
		var seal: bool = told.offers.has(i) or demands.about(i); _ui.marks[i].on = seal; _ui.swords[i].on = wars.with(i); var in_ := 23.0 if seal else 6.0; _ui.swords[i].offset_left = -in_ - 14.0; _ui.swords[i].offset_right = -in_
	_ui.gauge.put(x, true, w.hud.pages.market.bond_tone(k)); _ui.bond.text = Data.BONDS.names[k]; _ui.bond.add_theme_color_override("font_color", w.hud.pages.market.bond_tone(k))
	var debts: int = c.owed; var notes := []
	if debts > 0: notes.append("They owe you a debt" if debts == 1 else "They owe you %d debts" % debts)
	if c.truce > 0.0: notes.append("Truce " + UI.clock(c.truce))
	if told.oath > 0.0: notes.append("Your broken word is held against you " + UI.clock(told.oath))
	_ui.note.text = "   ".join(notes)
	_ui.swords_at.on = wars.with(h); _ui.war.visible = not wars.with(h) and not asking; _ui.at_war.visible = wars.with(h)
	_ui.at_war.text = "At war" if wars.fighting(h) else "War begins in %s" % UI.clock(wars.soon.get(h, 0.0))
	_ui.envoys.visible = w.st.level >= Data.ENVOYS.ranks[0] and not asking
	_ui.council.visible = w.feature("council").waiting() and not asking
	_ui.crowns.visible = not asking
	_ui.league.visible = not wars.league.is_empty()
	if wars.league: _ui.league.text = "Against you together: %s  %s" % [", ".join(wars.members().map(func(i): return Data.HOUSES[i].name.trim_prefix("House of "))), UI.clock(wars.league[1])]
	_run_chips(h); _leader_chips(h); _reason_chips(h)
	if not _ui.has("give"): return   # the question stands where the table was
	# you give
	_put(_ui.give, t.give)
	for q: String in _ui.goods: UI.faces(_ui.goods[q], t.item == q, 5.0)
	_ui.item.text = Data.ITEMS[t.item].name if t.item != "" else ""; _ui.count_row.modulate.a = 1.0 if t.item != "" else 0.0; _ui.n.editable = t.item != ""; _ui.n.mouse_filter = Control.MOUSE_FILTER_STOP if t.item != "" else Control.MOUSE_FILTER_IGNORE; _put(_ui.n, t.n)
	_ui.have.text = "of %s" % UI.short(w.have(t.item)) if t.item != "" else ""
	var owe: bool = t.get("debt", false); _ui.debt.visible = debts > 0 or owe
	var knob: UI.Switch = _ui.debt_switch; if knob.on != owe: knob.on = owe; knob.k = float(owe); knob.queue_redraw()
	# treaty
	var can_hold := Parley.why_not(c, "hold", -1)
	for id: String in PACTS:
		var q: Dictionary = _ui.pacts[id]; var on_: bool = id in t.pacts; var why := Parley.why_not(c, id, t.foe if id == "hold" else -1)
		if id == "hold" and why == "Choose a house": why = ""
		var off := why != "" and not on_
		if q.switch.on != on_: q.switch.on = on_; q.switch.k = float(on_); q.switch.queue_redraw()
		q.switch.mouse_filter = Control.MOUSE_FILTER_IGNORE if off else Control.MOUSE_FILTER_STOP; q.row.modulate.a = 0.55 if off else 1.0
		q.desc.text = why if why != "" else D.pacts[id].desc; q.desc.add_theme_color_override("font_color", UI.BAD if why != "" and on_ else UI.DIM)
		if off: q.switch.f = func(_x): q.switch.on = false; q.switch.k = 0.0; Sfx.play("bad", null, 0.5)
		else: q.switch.f = func(v: bool): set_pact(id, v)
	_ui.foe_row.visible = "hold" in t.pacts or can_hold == "Choose a house"
	for i: int in _ui.foes:
		var b: Button = _ui.foes[i]; var bad: bool = Parley.why_not(c, "hold", i) != "" and t.foe != i; b.disabled = bad or can_hold != "Choose a house" and t.foe != i
		b.add_theme_stylebox_override("normal", UI.box(UI.SPICE if t.foe == i else UI.INK, 6, Vector2(8, 3), "up" if not b.disabled else "down"))
	# they give
	_put(_ui.take, t.take); _ui.most.text = "They can spare %s" % Data.fmt(Parley.most(c)); _ui.most.add_theme_color_override("font_color", UI.BAD if t.take > Parley.most(c) else UI.DIM)
	# the balance
	var weighed := [] if t == Parley.nothing() else Parley.weigh(c, t); var key_ := str(weighed.map(func(q): return [q[0], roundi(q[1])]))
	if key_ != _ui.rows_key:
		_ui.rows_key = key_; for q in _ui.rows.get_children(): _ui.rows.remove_child(q); q.queue_free()
		for q: Array in weighed:
			_chip(_ui.rows, ROWS.get(q[0], D.pacts.get(q[0], {}).get("name", ""))).add_child(UI.label(points(q[1]), 12, UI.GOOD if q[1] > 0.0 else UI.BAD, "num", 700))
	var v := verdict(h); _ui.verdict.text = v[0]; _ui.verdict.add_theme_color_override("font_color", v[1])
	_ui.needle.put(Parley.sum(weighed), not weighed.is_empty())
	# the buttons
	var why := closed
	if why == "": why = short_of(t) if theirs else why_not_send(h)
	if why == "Put something on the table": why = ""
	_ui.why.text = why
	_ui.accept.visible = theirs; _ui.refuse.visible = theirs; _ui.propose.visible = not theirs; _ui.balance.visible = not theirs
	_ui.accept.disabled = closed != "" or short_of(t) != ""; _ui.refuse.disabled = closed != ""
	_ui.propose.disabled = why_not_send(h) != ""
	var even := Parley.balanced(c, t); _ui.balance.disabled = closed != "" or t.pacts.is_empty() and t.take <= 0.0 or even.give == t.give
func _run_chips(h: int) -> void:
	var l: Array = told.pacts.filter(func(q): return q[0] == h); var key_ := str(l.map(func(q): return [q[1], q[3]]))
	if key_ != _ui.running_key:
		_ui.running_key = key_; for q in _ui.running.get_children(): _ui.running.remove_child(q); q.queue_free()
		_ui.chips = []
		if l.is_empty(): _ui.running.add_child(UI.label("No pact with them", 13, UI.DIM))
		for q: Array in l:
			var b := UI.button("", quit_pact.bind(q[1]), false, 11, Vector2(6, 1)); b.tooltip_text = "End it. They think %d less of you" % int(-D.quit); b.set_meta("what", "quit_" + q[1]); _ui.running.add_child(b); _ui.chips.append([b, q[1], q[3]])
	for q: Array in _ui.chips:
		var name_: String = D.pacts[q[1]].name
		if q[1] == "hold" and q[2] >= 0: name_ = "Hold back " + Data.HOUSES[q[2]].name.trim_prefix("House of ")
		q[0].text = "%s %s ✕" % [name_, UI.clock(Parley.time_left(told.pacts, h, q[1]))]

## The pattern and colour of a house, before its name.
class Swatch extends Control:
	var house := 0
	func _init() -> void: custom_minimum_size = Vector2(12, 12); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void: Hues.fill(self, Hues.square(size * 0.5, 6.0), house, Hues.house(house))
## An offer or a matter waits: a seal with a mark of exclamation.
class Mark extends Control:
	var on := false: set = _set_on
	func _init() -> void: custom_minimum_size = Vector2(14, 14); mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	func _set_on(x: bool) -> void: on = x; visible = x
	func _draw() -> void:
		var c := size * 0.5; draw_circle(c, 7.0, UI.SPICE, true, -1, true); draw_circle(c, 7.0, UI.BONE, false, 1.4, true); draw_line(c + Vector2(0, -3.8), c + Vector2(0, 0.8), UI.BONE, 2.0, true); draw_circle(c + Vector2(0, 3.6), 1.2, UI.BONE, true, -1, true)
## A bar with nothing in the middle: from `full` below at the left to `full` above. With a `dot` it is the needle of the sum, without one the level of a house.
class Needle extends Control:
	var at := 0.0; var shown := 0.0; var on := false; var full := 20.0; var dot := true; var tone := Color.BLACK
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func put(x: float, is_on: bool, col := Color.BLACK) -> void: at = clampf(x / full, -1.0, 1.0); on = is_on; tone = col; queue_redraw()
	func _process(dt: float) -> void: if absf(shown - at) > 0.002: shown = lerpf(shown, at, 1.0 - exp(-dt * 9.0)); queue_redraw()
	func _draw() -> void:
		var h := size.y; var mid := size.x * 0.5
		draw_style_box(UI.box(UI.SUNK, 4, Vector2.ZERO, "down"), Rect2(0, h * 0.5 - 5, size.x, 10))
		if on:
			var x := mid + shown * (mid - 5.0); var col := tone if tone != Color.BLACK else UI.GOOD if at >= 0.0 else UI.BAD
			draw_rect(Rect2(minf(mid, x), h * 0.5 - 4, absf(x - mid), 8), col)
			if dot: draw_circle(Vector2(x, h * 0.5), 6.5, col, true, -1, true); draw_circle(Vector2(x, h * 0.5), 6.5, UI.BONE, false, 1.5, true)
		draw_line(Vector2(mid, h * 0.5 - 8), Vector2(mid, h * 0.5 + 8), UI.BONE, 2.0)
## War: two swords crossed.
class Swords extends Control:
	var on := false: set = _set_on
	func _init() -> void: custom_minimum_size = Vector2(14, 14); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	func _set_on(x: bool) -> void: on = x; visible = x
	func _draw() -> void: blades(self, size * 0.5)
	## The two of them about a point, for the map as well.
	static func blades(c: CanvasItem, at: Vector2) -> void:
		for side: float in [-1.0, 1.0]:
			var hilt := at + Vector2(-side * 6.0, 6.0); var tip := at + Vector2(side * 6.5, -6.5); var way := (tip - hilt).normalized(); var over := Vector2(-way.y, way.x)
			c.draw_line(hilt, tip, UI.BAD, 2.2, true); c.draw_line(hilt + way * 3.6 - over * 3.2, hilt + way * 3.6 + over * 3.2, UI.BAD, 1.8, true)
