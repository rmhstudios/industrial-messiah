extends Feature
## The four wonders, as you see and call them: the window with what is offered for them, what waits to be called, and how long each still lasts.
## The rules are in `Wonders`, the numbers in `Data.WONDERS`, what it looks like in `WonderView`. Your own call shows at once.

const D := Data.WONDERS
const VERSE := {waters = "And the waters were a wall unto them", sun = "And the sun stood still, and the moon stayed", rock = "And there shall come water out of it", cloud = "In a pillar of a cloud, to lead them the way"}
const HOLD := 3.0                      ## seconds until the host must have heard of what you did
const SEEN := 220.0; const NEAR := 14.0   ## between these the rock is marked in the picture
var view: WonderView
var ready_ := []; var spent := []; var on_ := {}   ## by the host's word, with what you did since: ids, and id -> {t, who, a and b | at, yaw, by}
var _mine := {}; var _gave := {}       ## id -> seconds in which the host may not know yet that you called it, or offered for it
var _plates := {}; var _bank := []; var _look := 0.0; var _sign := ""

func _ready() -> void:
	view = WonderView.new(w); add_child(view)
	for k: String in D:
		var p := UI.Plate.new(Vector4(20, 7, 24, 8), {cut = Vector4(16, 0, 0, 16)}); var h := UI.h(9); p.add_child(h); h.add_child(UI.icon("wonder_" + k, 28.0)); var l := UI.label("", UI.TEXT, UI.BONE, "num", 600); h.add_child(l)
		p.size_flags_horizontal = Control.SIZE_SHRINK_END; p.visible = false; p.mouse_filter = Control.MOUSE_FILTER_PASS; p.tooltip_text = D[k].name; w.hud.right.add_child(p); _plates[k] = [p, l]
func _exit_tree() -> void: view.leave()

# ---------------------------------------------------------------- what the host tells
func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	var now: Dictionary = d.get("on", {}); var r := {}
	for k: String in D:
		if now.has(k): r[k] = now[k].duplicate(); _mine.erase(k)
		elif _mine.has(k) and on_.has(k): r[k] = on_[k]
	on_ = r; for k: String in _gave.keys(): if k in d.get("ready", []): _gave.erase(k)
	ready_ = D.keys().filter(func(k): return (k in d.get("ready", []) or _gave.has(k)) and not _mine.has(k)); spent = D.keys().filter(func(k): return k in d.get("spent", []) or _mine.has(k)); _redraw()
func on(m: String, d: Variant) -> bool:
	match m:
		"wonder":
			var own: bool = _mine.has(d[0]); state(d[3]); if not own: _tell(d[0])
		"wonder_no": _mine.erase(d); on_.erase(d); spent = _less(spent, d); if not d in ready_: ready_.append(d); _redraw()
		_: return false
	return true
static func _less(l: Array, k: String) -> Array: return l.filter(func(q): return q != k)   # `erase` takes &"rock" for something else than "rock"
func _tell(k: String) -> void: w.hud.big(D[k].name, VERSE[k], UI.EYES_PEN, 4.5, false, "prophecy")

# ---------------------------------------------------------------- calling
func offer(k: String) -> void:
	if k in ready_ or k in spent: return
	if not Net.sim: _gave[k] = HOLD; ready_.append(k)
	Sfx.play("kindle", w.player.pos); w.player.tools.gesture(Figures.PLACE); w.guess.act("wonder_offer", [k]); _redraw()
func summon(k: String) -> void:
	var p := w.player; if not k in ready_ or k in spent: return
	if not p.able() or p.on: w.hud.toast("Stand on your feet to call it", "bad"); return
	var r := {t = float(D[k].last), who = w.my_stat()[Rows.Crew.NAME]}; var a := [k]
	match k:
		"waters":
			var l := Wonders.crossing(w.terrain, p.p2(), p.yaw); if l.is_empty(): w.hud.toast(Wonders.NO_ROAD, "bad"); return
			r.a = l[0]; r.b = l[1]
		"rock": r.at = Wonders.site(w.fac, w.terrain, p.p2(), p.yaw); r.yaw = p.yaw; if not r.at.is_finite(): w.hud.toast(Wonders.NO_ROCK, "bad"); return
		"cloud": r.at = p.p2(); r.by = w.my_id
	if k in ["waters", "rock"]: a.append_array([p.pos.x, p.pos.z, p.yaw])
	if w.hud.win: w.hud.close()
	p.tools.gesture(Figures.PLACE); if not Net.sim and k != "sun": _mine[k] = HOLD; ready_ = _less(ready_, k); spent.append(k); on_[k] = r; _tell(k)   # whether there is a sun only the host knows
	Net.send("wonder", a)
func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	if _bank.is_empty() or not "waters" in ready_ or not w.player.able() or w.player.on: return {}
	return {use = "part", text = D.waters.name, late = true, aside = true}   # it hangs on where you stand, not on what you look at
func use(_t: Dictionary) -> bool: summon("waters"); return true

func step(dt: float) -> void:
	for l: Dictionary in [_mine, _gave]: for k: String in l.keys(): l[k] -= dt; if l[k] <= 0.0: l.erase(k)
	for k: String in on_.keys(): on_[k].t -= dt; if on_[k].t <= 0.0: on_.erase(k)
	_look -= dt; if _look <= 0.0: _look = 0.2; _bank = Wonders.crossing(w.terrain, w.player.p2(), w.player.yaw) if "waters" in ready_ and not "waters" in spent else []
	for k: String in _plates:
		var p: Control = _plates[k][0]; var l: Label = _plates[k][1]; p.visible = on_.has(k); if not p.visible: continue
		var t: float = on_[k].t; l.text = UI.clock(ceilf(t)); l.add_theme_color_override("font_color", UI.AMBER if t < 10.0 else UI.BONE); p.modulate.a = 0.0 if w.hud.hint_box.visible and p.get_global_rect().intersects(w.hud.hint_box.get_global_rect()) else 1.0
	view.step(dt)
func round(p: Vector2, r: float) -> Vector2: return view.round(p, r)

# ---------------------------------------------------------------- where the water is
func marks() -> Array:
	if not on_.has("rock"): return []
	var d := w.player.p2().distance_to(on_.rock.at); return [[w.terrain.at(on_.rock.at) + Vector3.UP * 3.4, "Water", UI.BONE]] if d > NEAR and d < SEEN else []
func map(c: Control, to: Callable) -> void:
	if not on_.has("rock"): return
	var q: Vector2 = to.call(on_.rock.at); if q.is_finite(): c.draw_circle(q, 4.8, Color(UI.INK, 0.85), true, -1, true); c.draw_circle(q, 3.4, UI.EYES, true, -1, true)
func on_map(m: Control, to_map: Callable, _k: float) -> void: if on_.has("rock"): w.hud.draw_name(m, to_map.call(on_.rock.at) + Vector2(0, 12), "Water", 13, UI.EYES_PEN)

# ---------------------------------------------------------------- the window
func known() -> bool: return "wonders" in w.st.techs or ready_ or on_
func page() -> Array: return ["wonders", "Signs and wonders"] if known() else []
func page_size() -> Vector2: return Vector2(1000, 530)
func _redraw() -> void:
	var s := str([ready_, spent, on_.keys()]); if s == _sign: return
	_sign = s; if w.hud.win and w.hud.tab == "wonders": w.hud.rebuild()
static func _does(k: String) -> String:
	var m := roundi(float(D[k].last) / 60.0)
	return {waters = "A dry road over a river, for %d minute. Anyone still on it then has to swim." % m, sun = "%d more minutes of daylight" % m, rock = "A spring before your feet that heals everyone near it for %d minutes" % m, cloud = "For %d minutes it goes with you, and no serpent hears what is under it, %d m around" % [m, D.cloud.wide]}[k]
func draw_page(c: Control) -> void:
	var hud = w.hud; hud.header(c, "Signs and wonders", hud.build_button("altar")); var g := UI.grid(2, 14); c.add_child(g)
	for k: String in D:
		var p := UI.card(14, k in ready_); p.custom_minimum_size = Vector2(452, 196); g.add_child(p); var r := UI.h(16); p.add_child(r); r.add_child(UI.icon("wonder_" + k, 92.0)); var v := UI.v(8); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(v)
		v.add_child(UI.label(D[k].name, UI.LEAD, UI.BONE, "body", 600)); v.add_child(UI.wrap(UI.label(_does(k), UI.NOTE, UI.DIM), 300)); v.add_child(UI.gap()); var low := UI.h(12); v.add_child(low)
		if k in spent: low.add_child(UI.label("Called today", UI.NOTE, UI.EYES_PEN)); continue
		if k in ready_: low.add_child(UI.button("Call it", summon.bind(k), true)); continue
		var cost := Wonders.price(k, float(Data.CREWS[w.crew].cost)); low.add_child(UI.cost(cost, w.stock())); low.add_child(UI.gap()); var b := UI.button("Offer", offer.bind(k)); low.add_child(b)
		var see := func() -> void: b.disabled = hud.off("altar") != 0.0 or w.cant_afford(cost) != ""
		hud.live.append(see); see.call()
func warm(stand: Node3D) -> void:
	view.warm(stand); var n := Mats.node("horeb"); n.scale = Vector3.ONE * 0.04; stand.add_child(n)
	for k: String in _plates: _plates[k][0].visible = true
	for i in 4: await get_tree().process_frame
	for k: String in _plates: _plates[k][0].visible = on_.has(k)
