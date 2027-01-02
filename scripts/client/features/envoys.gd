extends Feature
## Your envoys and the debts that the houses owe you, as this machine knows them, and what stands in the window of the great houses in place of the table while you send
## one, see features/parley.gd. The rules are in scripts/sim/parts/envoys.gd: this side asks the same `Envoys.why_not` as the host. The seconds are counted down here.

const D := Data.ENVOYS
const SURE := 3.0   ## seconds for which what you have just done is believed before the host says otherwise
const Seal := preload("res://scripts/client/features/parley.gd")
const JOBS := ["court", "learn", "sow"]

var out := {}             ## house -> {job, foe, left}
var debts := [0, 0, 0, 0]
var foe := -1             ## the house that you have chosen to set the other against
var _asked := {}          ## house -> [seconds for which the host may still not know of it, what is there: {} for nobody]
var _paid := {}           ## house -> [seconds, debts that it has left]
var _ui := {}             ## the parts of the open sheet that change

func owed(h: int) -> int: return debts[h]
## You have called in a debt: it shows at once.
func spent(h: int) -> void:
	if debts[h] <= 0: return
	debts[h] -= 1; _paid[h] = [SURE, debts[h]]

# ---------------------------------------------------------------- what the host says
## The seconds of the host are whole minutes, rounded up: what is counted here stays as long as it fits with them.
static func _run(was: float, now: float) -> float: return was if was > 0.0 and was <= now and now - was < 60.0 else now
func state(d: Dictionary) -> void:
	var was := _key(); var l := {}
	for h: int in d.get("out", {}):
		var q: Array = d.out[h]; var same: bool = out.has(h) and out[h].job == q[0] and out[h].foe == q[1]
		l[h] = {job = q[0], foe = q[1], left = _run(out[h].left if same else 0.0, float(q[2]))}
	for h: int in _asked.keys():
		var guess: Dictionary = _asked[h][1]
		if guess.is_empty() != l.has(h): _asked.erase(h)
		elif guess.is_empty(): l.erase(h)
		else: l[h] = guess
	out = l; debts = d.get("owed", [0, 0, 0, 0]).duplicate()
	for h: int in _paid.keys():
		if debts[h] <= _paid[h][1]: _paid.erase(h)
		else: debts[h] = _paid[h][1]
	if _key() != was: _renew()
func step(dt: float) -> void:
	for q: Dictionary in [_asked, _paid]: for h: int in q.keys(): q[h][0] -= dt; if q[h][0] <= 0.0: q.erase(h)
	if not w.resting() and w.st.get("raid", {}).is_empty(): for h: int in out: out[h].left = maxf(0.0, out[h].left - dt)   # the host holds the time then, too
	_tick()
## What the window is built from.
func _key() -> String: return str([out.keys().map(func(h): return [h, out[h].job, out[h].foe]), debts])
func _renew() -> void:
	var f: Feature = w.feature("parley")
	if w.hud.win != null and w.hud.tab == "parley" and (f.sending or w.feature("demands").about(f.house)): w.hud.renew()
	elif w.hud.win != null and w.hud.tab == "parley": f._refresh()

# ---------------------------------------------------------------- what you do
func see(h: int) -> Dictionary:
	var truce: Array = w.feature("wrath").truce
	return {house = h, level = w.st.level, rep = w.st.rep, busy = out.keys(), sworn = w.feature("fealty").oath.keys(), war = w.feature("war").with(h), truce = float(truce[h]) if truce else 0.0, raid = w.st.get("raid", {}).get("house", -1) == h,
		known = w.feature("leaders").found(h).size(), owed = debts[h], owners = w.feature("feuds").owners, bears = range(Data.ERGS.size()).filter(w.spice.bears), off = w.mod("raids") <= 0.0 and not w.resting()}
func cost() -> int: return Envoys.cost(w.st.level, Data.CREWS[w.crew].cost)
## Why that envoy cannot be sent, or "".
func why_not(h: int, job: String) -> String:
	var why := Envoys.why_not(see(h), job, foe if job == "sow" else -1)
	if why == "" and w.st.credits < cost(): why = "You need %s talents more" % Data.fmt(ceilf(cost() - w.st.credits))
	return why
func send(h: int, job: String) -> void:
	if why_not(h, job) != "": return
	var against := foe if job == "sow" else -1
	out[h] = {job = job, foe = against, left = float(D.time)}; _asked[h] = [SURE, out[h]]; Net.send("envoy", [h, job, against]); foe = -1
	var f: Feature = w.feature("parley"); f.stage.gesture("speak"); _renew()
func recall(h: int) -> void:
	if not out.has(h): return
	out.erase(h); _asked[h] = [SURE, {}]; Net.send("envoy_home", [h]); _renew()
func choose_foe(h: int) -> void: foe = h; _tick()

# ---------------------------------------------------------------- in the window of the great houses
## Points of favour as far as the crew knows the leader, see `features/demands.gd`.
func _favour(h: int, what: String, n: float) -> String: return Seal.points(w.feature("demands").points_(h, what, n))
func _what(h: int, job: String) -> String:
	var said := "◎ %s. " % Data.fmt(cost())
	match job:
		"court": said += "%s favour" % _favour(h, "courted", D.court)
		"learn": said += "Finds a secret, and they owe you a debt" if w.feature("leaders").found(h).size() >= 2 else "Finds out a trait of their leader"
		"sow": said += "They claim a field of the house you choose"
	var risk: float = D.jobs[job].catch
	if risk > 0.0: said += ". Caught %d times in 10: %s favour" % [roundi(risk * 10.0), _favour(h, "caught", D.caught)]
	return said
## What stands where the table was. c: the page, to say where a controller starts.
func sheet(c: Control, wide: float) -> Control:
	var f: Feature = w.feature("parley"); var h: int = f.house; var inner := wide - 40.0
	var p := UI.card(16); var v := UI.v(8); p.add_child(v); _ui = {sheet = p, house = h, jobs = {}, foes = {}}
	var top := UI.h(10); v.add_child(top); top.add_child(UI.label("Envoys to the %s" % Data.HOUSES[h].name, 17, UI.BONE, "body", 800)); top.add_child(UI.gap())
	var free := Envoys.room(w.st.level); var count := UI.label("Free: %d of %d" % [maxi(0, free - out.size()), free], 14, UI.DIM); top.add_child(count)
	if out.has(h):
		var q: Dictionary = out[h]
		v.add_child(UI.wrap(UI.label("%s: %s" % [D.jobs[q.job].name, Data.HOUSES[q.foe].name] if q.job == "sow" else D.jobs[q.job].name, 15, UI.BONE, "body", 700), inner))
		_ui.left = UI.label("", 14); v.add_child(_ui.left)
		var r := UI.h(12); v.add_child(r); var b := UI.button("Call him home", recall.bind(h), false, 15, Vector2(18, 7)); b.set_meta("what", "envoy_home"); r.add_child(b)
		var t := UI.label("The talents do not come back", 13, UI.DIM); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(t)
	else:
		for job: String in JOBS:
			var r := UI.h(12); v.add_child(r); var b := UI.button(D.jobs[job].name, send.bind(h, job), false, 15, Vector2(14, 6)); b.custom_minimum_size.x = 150; b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; b.set_meta("what", "envoy_" + job); r.add_child(b)
			var t := UI.v(2); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(t); t.add_child(UI.wrap(UI.label(_what(h, job), 14), inner - 162.0))
			if job == "sow":
				var foes := UI.h(4); t.add_child(foes)
				for i in 4:
					if i == h: continue
					var q := UI.button(Data.HOUSES[i].name.trim_prefix("House of "), choose_foe.bind(i), false, 12, Vector2(8, 3)); q.set_meta("what", "envoy_foe%d" % i); foes.add_child(q); _ui.foes[i] = q
			var why := UI.wrap(UI.label("", 13, UI.BAD), inner - 162.0); t.add_child(why); _ui.jobs[job] = [b, why]
		v.add_child(UI.label("A job takes %d minutes" % roundi(D.time / 60.0), 13, UI.DIM))
	var end := UI.h(10); end.alignment = BoxContainer.ALIGNMENT_END; v.add_child(end)
	var back := UI.button("Back", f.envoys.bind(false), false, 14, Vector2(18, 7)); back.set_meta("what", "envoy_back"); end.add_child(back)
	c.get_parent().set_meta("first", back)   # a controller starts where nothing is spent
	_tick()
	return p
func _tick() -> void:
	if _ui.is_empty() or w.hud.win == null or w.hud.tab != "parley" or not is_instance_valid(_ui.sheet): return   # what was shown is gone
	if _ui.has("left"):
		if not out.has(_ui.house): return
		var left: float = out[_ui.house].left
		_ui.left.text = "Time left %s" % UI.clock(left) if left > 0.0 else "Waiting until they can make their claim"
		return
	var h: int = _ui.house; var can := see(h)
	for i: int in _ui.foes:
		var b: Button = _ui.foes[i]
		b.disabled = Envoys.why_not(can, "sow", i) != "" and foe != i
		b.add_theme_stylebox_override("normal", UI.box(UI.SPICE if foe == i else UI.INK, 6, Vector2(8, 3), "up" if not b.disabled else "down"))
	for job: String in _ui.jobs:
		var b: Button = _ui.jobs[job][0]; var l: Label = _ui.jobs[job][1]
		var why := why_not(h, job); b.disabled = why != ""; l.text = why; l.visible = why != ""
