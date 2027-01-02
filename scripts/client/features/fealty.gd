extends Feature
## The houses that are sworn to you, as this machine knows them: the row for an oath in the window of the great houses, see features/parley.gd, and a ring in your colour
## around their fields on the map. The rules are in scripts/sim/parts/fealty.gd: this side asks the same `Fealty.why_not` as the host. With others here the crew votes
## first, so nothing is believed until the host says it.

const D := Data.FEALTY
const SURE := 3.0   ## seconds for which what you have just done is believed before the host says otherwise
const Seal := preload("res://scripts/client/features/parley.gd")

var oath := {}            ## house -> loyalty
var shun := [0.0, 0.0, 0.0, 0.0]
var _asked := {}          ## house -> [seconds for which the host may still not know of it, sworn or not]
var _ui := {}             ## the parts of the open row that change

func alone() -> bool: return w.st.get("players", []).size() < 2

# ---------------------------------------------------------------- what the host says
func state(d: Dictionary) -> void:
	var l: Dictionary = d.get("oath", {}).duplicate()
	for h: int in _asked.keys():
		var sworn_: bool = _asked[h][1]
		if sworn_ == l.has(h): _asked.erase(h)
		elif sworn_: l[h] = D.start
		else: l.erase(h)
	oath = l; shun = d.get("shun", [0.0, 0.0, 0.0, 0.0]).duplicate()
	_tick()
func step(dt: float) -> void:
	for h: int in _asked.keys(): _asked[h][0] -= dt; if _asked[h][0] <= 0.0: _asked.erase(h)
	for h in 4: shun[h] = maxf(0.0, shun[h] - dt)
	_tick()

# ---------------------------------------------------------------- what you do
func see(h: int) -> Dictionary:
	var truce: Array = w.feature("wrath").truce
	return {house = h, level = w.st.level, rep = w.st.rep, sworn = oath.keys(), war = w.feature("war").with(h), raid = w.st.get("raid", {}).get("house", -1) == h,
		flood = w.feature("flood").now != Flood.NONE, truce = float(truce[h]) if truce else 0.0, shun = shun[h]}
func cost(h: int) -> float: return Fealty.cost(w.st.level, Data.CREWS[w.crew].cost, see(h).truce)
## Why no oath can be had of them, or "".
func why_not(h: int) -> String:
	var why := Fealty.why_not(see(h))
	if why == "" and w.st.credits < cost(h): why = "You need %s talents more" % Data.fmt(ceilf(cost(h) - w.st.credits))
	return why
func ask(h: int) -> void:
	if why_not(h) != "": return
	if alone(): oath[h] = D.start; _asked[h] = [SURE, true]; w.feature("parley").stage.gesture("yes")
	Net.send("fealty", [h]); _tick()
func give_up(h: int) -> void:
	if not oath.has(h): return
	if alone(): oath.erase(h); _asked[h] = [SURE, false]; w.feature("parley").stage.gesture("no")
	Net.send("release", [h]); _tick()

# ---------------------------------------------------------------- in the window of the great houses
## A row for the house whose hall the window shows: to ask for its oath, or how it keeps it.
func row() -> Control:
	var h: int = w.feature("parley").house; var v := UI.v(2)
	var ask_ := UI.h(10); v.add_child(ask_)
	var b := UI.button("Ask for an oath", ask.bind(h), false, 13, Vector2(12, 4)); b.set_meta("what", "fealty"); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ask_.add_child(b)
	var why := UI.label("", 13, UI.DIM); why.size_flags_horizontal = Control.SIZE_EXPAND_FILL; why.size_flags_vertical = Control.SIZE_SHRINK_CENTER; why.clip_text = true; ask_.add_child(why)
	var held := UI.h(7); v.add_child(held)
	held.add_child(UI.label("Sworn to you", 14, UI.BONE, "body", 800))
	held.add_child(UI.label("Loyalty", 13, UI.DIM))
	var bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(90, 12), UI.GOOD); held.add_child(bar)
	var n := UI.label("", 13, UI.BONE, "num", 700); n.custom_minimum_size.x = 26; held.add_child(n)
	var pay := UI.label("", 13); pay.size_flags_horizontal = Control.SIZE_EXPAND_FILL; held.add_child(pay)
	var let := UI.button("Release them", give_up.bind(h), false, 13, Vector2(12, 4)); let.set_meta("what", "release"); held.add_child(let)
	var costs := UI.label("", 13, UI.DIM); held.add_child(costs)
	_ui = {row = v, house = h, ask = ask_, button = b, why = why, held = held, bar = bar, n = n, pay = pay, costs = costs}
	v.visible = w.st.level >= D.rank; ask_.visible = not oath.has(h); held.visible = oath.has(h)   # both at once would leave the window too high
	_tick()
	return v
func _tick() -> void:
	if _ui.is_empty() or w.hud == null or w.hud.win == null or w.hud.tab != "parley" or not is_instance_valid(_ui.row): return   # what was shown is gone
	var h: int = _ui.house; var sworn_ := oath.has(h); _ui.row.visible = w.st.level >= D.rank; _ui.ask.visible = not sworn_; _ui.held.visible = sworn_
	if sworn_:
		var x: float = oath[h]; _ui.bar.value = x / D.loyalty; _ui.bar.color = UI.BAD if x <= D.warn else UI.GOOD; _ui.n.text = str(roundi(x))
		_ui.pay.text = "◎ %s a day" % Data.fmt(Fealty.pays(w.st.level, Data.CREWS[w.crew].cost))
		_ui.costs.text = "%s favour" % Seal.points(w.feature("demands").points_(h, "released", D.release))
		return
	var why := why_not(h); _ui.button.disabled = why != ""
	var c := cost(h); _ui.why.text = why if why != "" else "◎ %s" % Data.fmt(c) if c > 0.0 else "Free"
	_ui.why.add_theme_color_override("font_color", UI.BAD if why != "" else UI.BONE)

# ---------------------------------------------------------------- the map
func on_map(m: Control, to_map: Callable, k: float) -> void:
	if oath.is_empty(): return
	for i in range(Data.ERGS.size()).filter(w.spice.bears):
		if not oath.has(w.feature("feuds").of(i)): continue
		var q: Vector2 = to_map.call(Data.erg_center(i)); var r: float = Data.ERGS[i].r * k + 8.0
		m.draw_arc(q, r, 0, TAU, 64, Color(UI.INK, 0.85), 4.4, true); m.draw_arc(q, r, 0, TAU, 64, UI.SPICE, 2.0, true)
