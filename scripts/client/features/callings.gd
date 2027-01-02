extends Feature
## Callings as you see them: what you are and how far, what the others are, the window that shows all six, and calming a serpent. The rules are in
## scripts/sim/parts/callings.gd, the numbers and words in `Data.CALLINGS`, `Data.GIFTS` and `Data.CALLING`.

const C := Data.CALLING
const STEPS := ["I", "II", "III"]
var mine := ["", {}, 0.0]          ## [your calling or "", calling -> how much you have learned of it, seconds until you can calm the next serpent]
var crew := {}                     ## peer -> [calling, step] of those who have one
var bed := 0                       ## the bed you last made yours since you came: its id, below zero for one on the back of the Behemoth

func gift(what: String) -> float: return Callings.worth(mine[0], mine[1].get(mine[0], 0.0), what)
func hello(d: Dictionary) -> void: mine = (d.get("mine", ["", {}, 0.0]) as Array).duplicate(true); crew = d.get("crew", {})
func on(m: String, d: Variant) -> bool:
	match m:
		"calling": var was := _shape(); mine = (d as Array).duplicate(true); if _shape() != was: _redraw()
		"callings": crew = d; _redraw()
		"calmed":
			var e: Dictionary = w.ents.view.get(d[0], {}); if e: Sfx.play("named", w.terrain.at(e.pos) + Vector3.UP * 2.0)
		_: return false
	return true
## What the window is built from, but for how far the bars are.
func _shape() -> Array: return [mine[0]] + Data.CALLINGS.keys().map(func(k): return Callings.grade(mine[1][k]) if mine[1].has(k) else 0)
func _redraw() -> void: if w.hud.win and w.hud.tab in [id, "research"]: w.hud.renew.call_deferred()
func step(dt: float) -> void: mine[2] = maxf(0.0, mine[2] - dt)

# ---------------------------------------------------------------- a serpent
## The nearest that can be calmed and that you look towards. A wide cone: it is far away and it moves.
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var far := gift("calm"); var p := w.player; if far <= 0.0 or p.vehicle or p.worm or p.on < 0 or p.dead or w.title: return {}
	var best := 0; var near := far; var full: Feature = w.feature("jonah")
	for e: Dictionary in w.ents.view.values():
		if e.kind != "worm" or not Callings.calms(e.sub, e.state) or full and full.full(e.id): continue
		var d: float = e.pos.distance_to(p.p2()); if d > near: continue
		var to: Vector3 = w.terrain.at(e.pos) + Vector3.UP * 2.0 - o; var along := to.dot(dir); if along > 0.0 and (to - dir * along).length() < 6.0 + along * 0.2: best = e.id; near = d
	if best == 0: return {}
	if mine[2] > 0.0: return {text = "Calm the serpent   in %d s" % ceili(mine[2]), late = true, aside = true}
	return {use = "calm", id = best, text = "Calm the serpent", late = true, aside = true}
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "calm": return false
	mine[2] = gift("lull"); Net.send("calm", [t.id]); return true   # in this order: on the host its word comes at once

# ---------------------------------------------------------------- the window
func page() -> Array: return ["callings", "Calling"]
func page_size() -> Vector2: return Vector2(1076, 684)
## Whether you wake in that bed: not while you wake at the tent in the field, or nothing would lead back from it.
func wakes(of: int) -> bool: return bed == of and not w.feature("tent").mine()
## What the line at the bottom says at your bed.
func bed_text() -> String: return "Take up a calling" if mine[0] == "" else "Change your calling"
## Within reach of a bed, as the host asks: any will do.
func by_bed() -> bool:
	var p := w.player
	return w.fac.of("bed").any(func(b): return b.center().distance_to(p.p2()) <= C.bed) or p.seat == Sim.WALKS and w.feature("village").bed_by(p.pos, C.bed)
func _take(k: String) -> void:
	if mine[0] != "" and not by_bed(): return
	mine[0] = k; Net.send("calling", [k]); Sfx.play("research"); _redraw()   # shown at once. The host's word corrects it
func draw_page(c: Control) -> void:
	var no := UI.label("Change it at a bed", UI.TEXT, UI.RUST, "body", 600); w.hud.header(c, "Calling", no)
	w.hud.live.append(func(): no.visible = mine[0] != "" and not by_bed()); w.hud.live.back().call()
	var wide := clampf(floorf((w.hud.root.size.x - 136.0) / 3.0), 260.0, 324.0); var g := UI.grid(3, 12); c.add_child(UI.yielding(g)); for k: String in Data.CALLINGS: g.add_child(_card(k, wide))
func _card(k: String, wide: float) -> Control:
	var d: Dictionary = Data.CALLINGS[k]; var had: float = mine[1].get(k, 0.0); var now: bool = mine[0] == k; var learned: bool = now or mine[1].has(k)
	var p := UI.card(8, now); p.custom_minimum_size = Vector2(wide, 0); p.size_flags_vertical = Control.SIZE_EXPAND_FILL; var v := UI.v(2); p.add_child(v)
	var head := UI.h(10); v.add_child(head); head.add_child(UI.icon(d.icon, 52.0)); var t := UI.v(0); head.add_child(t)
	t.add_child(UI.title(Callings.numeral(k, had) if learned else d.name, UI.TITLE)); var by := _tight(UI.wrap(UI.label(d.by, UI.NOTE, UI.DIM), wide - 88.0)); by.custom_minimum_size.y = 34; t.add_child(by)
	for i in d.gifts.size():
		var open_: bool = learned and Callings.grade(had) > i; var ink := UI.BONE if open_ else UI.DIM
		var r := UI.h(6); v.add_child(r); var n := UI.label(STEPS[i], UI.NOTE, UI.GOOD if open_ else ink, "title", 600); n.custom_minimum_size.x = 22; r.add_child(n)
		var s := _tight(UI.wrap(UI.label(Callings.says(d.gifts[i]), UI.NOTE, ink, "body", 700 if open_ else 400), wide - 52.0)); s.custom_minimum_size.y = 34; r.add_child(s)
	v.add_child(UI.gap())
	var who: Array = w.st.get("players", []).filter(func(q): return q[Rows.Crew.PEER] != w.my_id and crew.get(q[Rows.Crew.PEER], [""])[0] == k).map(func(q): return "%s %s" % [q[Rows.Crew.NAME], STEPS[crew[q[Rows.Crew.PEER]][1] - 1]])
	var names := UI.label(", ".join(who), UI.NOTE, UI.EYES_PEN, "body", 600); names.clip_text = true; names.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; names.custom_minimum_size = Vector2(wide - 24.0, 18); v.add_child(names)
	var bar := UI.h(8); bar.custom_minimum_size.y = 18; v.add_child(bar)
	if learned and Callings.grade(had) < C.steps.size():
		var next: int = Callings.grade(had); var from: float = C.steps[next - 1]; var to: float = C.steps[next]
		var gauge := UI.Gauge.new(UI.Gauge.BAR, Vector2(wide - 52.0, 14), UI.GOOD); gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.add_child(gauge); bar.add_child(UI.label(STEPS[next], UI.NOTE, UI.DIM, "title", 600))
		var at := func() -> float: return clampf((float(mine[1].get(k, 0.0)) - from) / (to - from), 0.0, 1.0)
		gauge.value = at.call(); gauge.shown = gauge.value; gauge.m.set_shader_parameter("value", gauge.value); w.hud.live.append(func(): gauge.value = at.call())
	var footer := UI.h(0); footer.custom_minimum_size.y = 34; v.add_child(footer)
	if not now:
		var b := UI.button("Take up", _take.bind(k), true); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.set_meta("what", "take_" + k); footer.add_child(b)
		w.hud.live.append(func(): b.disabled = mine[0] != "" and not by_bed()); w.hud.live.back().call()
	return p
## Lines of a wrapped label closer together: six cards have to stand on one screen.
func _tight(l: Label) -> Label: l.add_theme_constant_override("line_spacing", -3); return l
var _kept := []
func rehearse(yes: bool) -> void:
	if yes: _kept = [mine, crew]; mine = ["smith", {smith = 120.0, pilot = 400.0}, 0.0]; crew = {w.my_id: ["smith", 2]}
	else: mine = _kept[0]; crew = _kept[1]
