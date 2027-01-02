extends Feature
## The game of houses, as this machine knows it: the three ways to win it and the trial of arms, on a sheet in the window of the great houses, see
## features/parley.gd. The rules are in scripts/sim/parts/crowns.gd and war.gd: this side asks the same `Victories.unpeaceful` and `War.why_no_trial` as the host.

const C := Data.CROWNS

var won := {}          ## way -> in how many gardens it was won
var here: Array = []   ## ways that are won in this garden
var calm := 0.0        ## days of peace, in quarters
var _ui := {}          ## the parts of the open sheet that change

func state(d: Dictionary) -> void:
	won = d.get("won", {}); here = d.get("here", []); calm = d.get("calm", 0.0)
	_tick()
func hello(d: Dictionary) -> void: state(d)
func step(_dt: float) -> void: _tick()

# ---------------------------------------------------------------- what is shown
## [how far, how far it has to go], in words.
func progress(id: String) -> String:
	if id in here: return "Won"
	match id:
		"sword": return "%d of %d sworn" % [w.feature("fealty").oath.size(), C.sworn]
		"gold": return "%d of 4 owe you" % range(4).filter(func(h): return w.feature("envoys").owed(h) > 0).size()
	return "%s of %d days" % [str(int(calm)) if calm == floorf(calm) else String.num(calm, 2), int(C.days)]
## What it gives, or has given.
func gain(id: String) -> String: return Victories.says(id, won.get(id, 0) + (0 if id in here else 1))
## Why peace is not counted right now, or "".
func unpeaceful() -> String:
	if "peace" in here: return ""
	var war: Feature = w.feature("war")
	return Victories.unpeaceful({level = w.st.level, war = range(4).any(war.with), rep = w.st.rep})

# ---------------------------------------------------------------- the trial
func see(h: int) -> Dictionary:
	var war: Feature = w.feature("war"); var keeps: Feature = w.feature("keep"); var k: String = Keeps.IDS[h]
	return {house = h, rep = w.st.rep[h], sworn = w.feature("fealty").oath.keys(), war = war.with(h), raid = w.st.get("raid", {}).get("house", -1) == h, flood = w.feature("flood").now != Flood.NONE,
		stands = keeps.stands(k) and not keeps.own(k), fallen = k in w.feature("offering").felled, trial = war.trial[0] if war.trial else -1}
func why_no_trial(h: int) -> String: return War.why_no_trial(see(h))
func ask(h: int) -> void:
	if why_no_trial(h) != "": return
	if w.feature("fealty").alone(): w.feature("war").agreed(h)   # else the crew votes first
	Net.send("trial", [h]); _tick()

# ---------------------------------------------------------------- in the window of the great houses
## What stands where the table was. c: the page, to say where a controller starts.
func sheet(c: Control, wide: float) -> Control:
	var f: Feature = w.feature("parley"); var inner := wide - 40.0
	var p := UI.card(16); var v := UI.v(7); p.add_child(v); _ui = {sheet = p, house = f.house, ways = {}}
	v.add_child(UI.label("The game of houses", 17, UI.BONE, "body", 800))
	for id: String in C.of:
		var q := UI.v(0); v.add_child(q); var top := UI.h(10); q.add_child(top)
		var name_ := UI.label(C.of[id].name, 14, UI.BONE, "body", 700); name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(name_)
		var at := UI.label("", 13, UI.BONE, "num", 700); top.add_child(at)
		q.add_child(UI.wrap(UI.label(Victories.need(id), 13, UI.DIM), inner))
		var says := UI.label("", 13, UI.GOOD); q.add_child(says); _ui.ways[id] = [at, says]
		if id == "peace": var why := UI.wrap(UI.label("", 13, UI.AMBER), inner); q.add_child(why); _ui.calm_why = why
	v.add_child(UI.label("Trial of arms", 14, UI.BONE, "body", 700))
	v.add_child(UI.wrap(UI.label("Fight their captain in his keep, without war and without treachery", 13, UI.DIM), inner))
	var r := UI.h(10); v.add_child(r)
	var b := UI.button("Ask for a trial of arms", ask.bind(f.house), false, 13, Vector2(12, 4)); b.set_meta("what", "trial"); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
	var why_t := UI.wrap(UI.label("", 13), inner - 230.0); why_t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(why_t); _ui.button = b; _ui.why = why_t
	var end := UI.h(10); end.alignment = BoxContainer.ALIGNMENT_END; v.add_child(end)
	var back := UI.button("Back", f.win.bind(false), false, 14, Vector2(18, 7)); back.set_meta("what", "crowns_back"); end.add_child(back)
	c.get_parent().set_meta("first", back)   # a controller starts where nothing is spent
	_tick()
	return p
func _tick() -> void:
	if _ui.is_empty() or w.hud == null or w.hud.win == null or w.hud.tab != "parley" or not is_instance_valid(_ui.sheet): return   # what was shown is gone
	for id: String in C.of:
		var l: Array = _ui.ways[id]; l[0].text = progress(id); l[0].add_theme_color_override("font_color", UI.GOOD if id in here else UI.BONE)
		l[1].text = gain(id)
	var why := unpeaceful(); _ui.calm_why.text = why; _ui.calm_why.visible = why != ""
	var h: int = _ui.house; var war: Feature = w.feature("war")
	var agreed: bool = war.trial and war.trial[0] == h
	var not_ := why_no_trial(h); _ui.button.disabled = not_ != ""
	_ui.why.text = "Their captain waits in his keep for %s" % UI.clock(war.trial[1]) if agreed else not_
	_ui.why.add_theme_color_override("font_color", UI.GOOD if agreed else UI.BAD)
