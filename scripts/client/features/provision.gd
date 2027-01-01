extends Feature
## Food of manna as you have it: what hangs at your belt, eating it with a key or on your knees, and how long it still does you good. The rules are in `Provision`.

const D := Data.PROVISION
var bag := []; var good := []            ## [food, how many] and [food, seconds], or []
var _t := 0.0; var _bitten := -9.0; var _shown := ""; var _behind := false
var _gauge := UI.v(1); var _ring := UI.Ring.new(54.0); var _left := UI.label("", 14, UI.BONE, "num", 700); var _icon := {}

func _ready() -> void:
	_gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _gauge.visible = false; _ring.color = UI.AMBER
	for k: String in Data.FOODS:
		var i := UI.icon("food_" + k, 34.0); i.set_anchors_preset(Control.PRESET_FULL_RECT); _ring.add_child(i); i.visible = false; _icon[k] = i
		for s in 4: i.set_offset(s, 10.0 if s < 2 else -10.0)
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _gauge.add_child(_ring); _gauge.add_child(_left); w.hud.vitals.add_child(_gauge)
func hello(d: Dictionary) -> void: bag = []; good = []; state(d)
func state(d: Dictionary) -> void:
	var me: String = w.my_stat()[1]; if _t - _bitten > 1.0: bag = (d.get("bag", {}) as Dictionary).get(me, []).duplicate()   # else a word from before the bite would give it back
	var g: Array = (d.get("good", {}) as Dictionary).get(me, []); if g.is_empty() or good.is_empty() or g[0] != good[0] or absf(g[1] - good[1]) > 1.5: good = g.duplicate()
func on(m: String, d: Variant) -> bool:
	if m != "meal": return false
	if d[0] != w.my_id: var o: Dictionary = w.ents.people.get(d[0], {}); if o: Sfx.play("bite", o.get("at", o.pos), 0.6)
	return true

## Everything somebody can do with it, whichever key it was.
func _eat() -> bool:
	if bag.is_empty() or w.player.idle(): return false
	var why := Provision.no(bag[0], w.my_stat()[2], good); if why: w.hud.toast(why, "bad"); return true
	if _t - _bitten < D.wait: return true
	_bitten = _t; Net.send("eat"); Sfx.play("bite", w.player.pos); if w.player.on == 0 and not w.player.vehicle: w.player.gesture(Figures.USE)
	bag = [bag[0], bag[1] - 1] if bag[1] > 1 else []; return true
func command(a: String) -> bool: return a == "eat" and _eat()
func _name() -> String: return "%s, %d left" % [Data.ITEMS[bag[0]].name.to_lower(), bag[1]]
func _wants() -> bool: return bag and Provision.no(bag[0], w.my_stat()[2], good) == "" and (bag[0] != "manna_bread" or w.my_stat()[2] < Data.PLAYER_HP * 0.7)
func tip() -> String: return "" if not _wants() else "{kneel} {use} eat " + _name() if Pad.on else "{eat} eat " + _name()
## On their knees people give thanks and eat: for a controller, on which no button is free.
func aim(_o: Vector3, _dir: Vector3) -> Dictionary: return {use = "eat", by = id, text = "Eat " + _name()} if bag and w.player.held("kneel") and Provision.no(bag[0], w.my_stat()[2], good) == "" else {}
func use(t: Dictionary) -> bool: return t.get("use", "") == "eat" and _eat()

## In the stores: takes a few along. What of it you have already stands on it.
func button(k: String) -> Button:
	var b := UI.button("", func(): w.guess.act("provide", [k]); _hosts(), false, 13); b.tooltip_text = Data.FOODS[k].say
	w.hud.live.append(func(): var n: int = bag[1] if bag and bag[0] == k else 0; b.text = "Carry %d" % D.most if n == 0 else "%d with you" % n; b.disabled = n >= D.most); w.hud.live.back().call(); return b
## For whoever hosts nothing has to be guessed: it is so already.
func _hosts() -> void: if Net.sim: _bitten = -9.0; state(Net.sim.parts.provision.state())
func guess(q: int, k: String) -> void:
	var n: int = bag[1] if bag and bag[0] == k else 0; var more := mini(D.most - n, w.st.storage.get(k, 0)); var pay := {k: more}; if bag and bag[0] != k: pay[bag[0]] = -int(bag[1])
	if more > 0: w.guess._spend(q, pay); bag = [k, n + more]; _bitten = _t

func pace() -> float: return Data.FOODS[good[0]].get("pace", 1.0) if good else 1.0
func step(dt: float) -> void:
	_t += dt; if good and not w.resting(): good[1] -= dt; if good[1] <= 0.0: good = []
	_draw()
func _draw() -> void:
	var k: String = good[0] if good else Data.FOODS.keys()[1] if _behind else ""; if k: w.hud.keep_vitals = true
	if k != _shown:
		_shown = k; _gauge.visible = k != ""; for q: String in _icon: _icon[q].visible = q == k
		if k == "": w.hud.keep_vitals = not w.feature("fruit").curses.is_empty() or w.feature("farm").fed > 0.0
	if k == "" or good.is_empty(): return
	_ring.value = good[1] / Data.FOODS[k].time; var s := UI.clock(good[1]); if _left.text != s: _left.text = s
func warm(_stand: Node3D) -> void:
	_behind = true; _draw(); for i in 4: await get_tree().process_frame
	_behind = false; _draw()
