extends CanvasLayer
## In-game interface. Fixed readouts are built once and updated from the 2 Hz state message. Windows are rebuilt
## only when something structural changes; numbers inside them update through `live` callbacks.

var w: World; var root := Control.new(); var live: Array = []; var win: UI.Glass; var tab := ""; var scroller: ScrollContainer; var machine: Factory.B
var counter: Label; var rank: Label; var bar: Control; var obj_card: UI.Glass; var obj_text: Label; var obj_bar: ColorRect; var credits: Label; var info: Label; var r_hp := UI.Ring.new(62); var r_sh := UI.Ring.new(48); var r_wa := UI.Ring.new(48); var r_pack := UI.Ring.new(48); var r_threat := UI.Ring.new(40); var r_power := UI.Ring.new(40)
var top: VBoxContainer; var tr: UI.Glass; var vit: HBoxContainer; var radar: Control; var obj_why: Label; var _step := -1; var _tips := []; var _tip: Control; var rank_box: Control
var toasts := UI.v(8); var prompt: UI.Glass; var prompt_l: Label; var prompt_k: Label; var prompt_b := UI.Keys.make("{use}", 16); var hint: UI.Keys; var hint_box: UI.Glass; var overlay := Control.new(); var chat: LineEdit; var banner := UI.v(6); var perf: Label; var bbar: UI.Glass; var cat := 0; var shown_credits := 0.0; var shown_ext := -1.0; var market_tab := 0; var ach_q: Array = []; var ach_busy := false; var map_tex: ImageTexture; var dead_l: Label; var _spent := 0.0; var set_tab := 0

func _ready() -> void:
	layer = 5; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root); overlay.set_anchors_preset(Control.PRESET_FULL_RECT); overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; overlay.draw.connect(_draw_overlay); root.add_child(overlay)
	map_tex = ImageTexture.create_from_image(Image.create_from_data(600, 600, false, Image.FORMAT_RGB8, w.terrain.nat.map_rgb(600)))
	# the big number: one planet, one counter, everybody watches it climb
	top = UI.v(2); _pin(top, 0.5, 0, Vector2(-260, 18), Vector2(520, 0)); top.alignment = BoxContainer.ALIGNMENT_CENTER; var cp := UI.caps("Spice taken", 12, UI.BONE); cp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; top.add_child(cp)
	counter = UI.label("0", 46, UI.BONE, "title", 200, 4); counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _shadow(counter); top.add_child(counter); bar = Control.new(); bar.custom_minimum_size = Vector2(520, 8); bar.draw.connect(_draw_bar); top.add_child(bar); rank = UI.label("", 14, UI.BONE, "title", 500, 3); rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var rb := UI.Glass.new(10, 6, 0.5); rb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; var rm := MarginContainer.new(); for q in ["margin_left", "margin_right"]: rm.add_theme_constant_override(q, 8)
	rm.add_child(rank); rb.add_child(rm); var sp := Control.new(); sp.custom_minimum_size.y = 4; top.add_child(sp); top.add_child(rb); rank_box = rb
	obj_card = UI.Glass.new(16, 16, 0.5); _pin(obj_card, 0, 0, Vector2(24, 22), Vector2(310, 0)); var ov := UI.v(6); obj_card.add_child(ov); obj_text = UI.wrap(UI.label("", 16, UI.BONE, "body", 500), 276); ov.add_child(obj_text); obj_why = UI.wrap(UI.label("", 13, UI.DIM), 276); ov.add_child(obj_why); obj_bar = ColorRect.new(); obj_bar.color = UI.SPICE; obj_bar.custom_minimum_size = Vector2(0, 2); obj_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; ov.add_child(obj_bar)
	var col := UI.v(12); _pin(col, 1, 0, Vector2(-276, 22), Vector2(252, 0)); tr = UI.Glass.new(16, 14, 0.5); col.add_child(tr); radar = Control.new(); radar.custom_minimum_size = Vector2(252, 176); radar.mouse_filter = Control.MOUSE_FILTER_IGNORE; radar.draw.connect(_draw_radar); col.add_child(radar); var tv := UI.v(8); tr.add_child(tv); var th := UI.h(10); tv.add_child(th); th.add_child(UI.label("◎", 20, UI.SPICE)); th.add_child(UI.gap()); credits = UI.label("0", 24, UI.BONE, "body", 300); th.add_child(credits); tv.add_child(UI.line()); var tb := UI.h(12); tv.add_child(tb); tb.add_child(r_power); tb.add_child(r_threat); info = UI.label("", 13, UI.BONE); info.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tb.add_child(info)
	vit = UI.h(12); _pin(vit, 0.5, 1, Vector2(-130, -92), Vector2(260, 70)); vit.alignment = BoxContainer.ALIGNMENT_CENTER; for r in [r_wa, r_hp, r_sh, r_pack]: r.size_flags_vertical = Control.SIZE_SHRINK_CENTER; vit.add_child(r)
	r_hp.color = UI.BONE; r_wa.color = Color("5fa8d8"); r_sh.color = UI.EYES; r_pack.color = UI.SPICE; r_threat.color = UI.BAD; r_power.color = UI.GOOD
	_pin(toasts, 0, 1, Vector2(24, -330), Vector2(420, 220)); toasts.alignment = BoxContainer.ALIGNMENT_END; toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint = UI.Keys.make("", 14, 1.0); hint_box = UI.Glass.new(12, 10, 0.55); hint_box.add_child(hint); hint_box.grow_vertical = Control.GROW_DIRECTION_BEGIN; _pin(hint_box, 1, 1, Vector2(-24, -22), Vector2.ZERO)
	prompt = UI.Glass.new(14, 10, 0.55); _pin(prompt, 0.5, 0.5, Vector2(-150, 70), Vector2(300, 0)); var ph := UI.h(10); ph.alignment = BoxContainer.ALIGNMENT_CENTER; prompt.add_child(ph); prompt_k = UI.label(" E ", 14, UI.INK, "body", 700); prompt_k.add_theme_stylebox_override("normal", UI.box(UI.BONE, 6, Color.TRANSPARENT, Vector2(4, 1))); ph.add_child(prompt_k); ph.add_child(prompt_b); prompt_l = UI.label("", 15); ph.add_child(prompt_l); prompt.visible = false
	_pin(banner, 0.5, 0.3, Vector2(-500, 0), Vector2(1000, 160)); banner.mouse_filter = Control.MOUSE_FILTER_IGNORE; dead_l = UI.title("", 40, UI.BAD); dead_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _pin(dead_l, 0.5, 0.45, Vector2(-500, 0), Vector2(1000, 60))
	chat = UI.edit("", "Say something", func(_t): pass, 420); _pin(chat, 0, 1, Vector2(24, -84), Vector2(420, 38)); chat.visible = false; chat.text_submitted.connect(func(t): if t.strip_edges() != "": Net.send("chat", [t]); _chat(false)); perf = UI.label("", 13, UI.BONE, "body", 500); _shadow(perf); _pin(perf, 0, 0, Vector2(24, 160), Vector2(400, 60))
	pin_card = UI.Glass.new(16, 12, 0.5); _pin(pin_card, 0, 0, Vector2(24, 150), Vector2(310, 0)); pin_card.visible = false; pin_card.custom_minimum_size.x = 310; pin_card.add_child(UI.v(6))
	Pad.host = self; Pad.changed.connect(_device); Pad.mouse(Settings.temp); _state(true)
## A drop shadow in proportion to the letters. A thick one fills in small text and makes it look doubled.
func _shadow(l: Label) -> void:
	var px := l.get_theme_font_size("font_size"); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55)); l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 1); l.add_theme_constant_override("shadow_outline_size", 0 if px < 24 else px / 12)
func _pin(c: Control, ax: float, ay: float, o: Vector2, s: Vector2) -> void:
	c.anchor_left = ax; c.anchor_right = ax; c.anchor_top = ay; c.anchor_bottom = ay; c.offset_left = o.x; c.offset_top = o.y; c.offset_right = o.x + s.x; c.offset_bottom = o.y + s.y; if ax == 1.0: c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(c)

func _state(first := false) -> void:
	var s := w.st; rank.text = "%s   ·   NEXT IN %s" % [Data.title(s.level, s.ext, s.reserve).to_upper(), Data.fmt(maxf(1.0, ceilf(Data.climb(s.level, s.ext, s.reserve)[1] - s.ext)))]
	if first: shown_credits = s.credits; shown_ext = s.ext
	_pin_now()
	bar.queue_redraw(); var me := w.my_stat(); r_hp.value = me[2] / 100.0; r_hp.text = str(int(ceil(me[2]))); r_sh.value = me[5] / 60.0; r_wa.value = me[6] / 100.0; r_wa.color = Color("5fa8d8") if me[6] >= Data.WATER.low else UI.BAD; r_pack.value = w.pack_load() / float(Data.PACK); r_pack.text = str(w.pack_load()); r_hp.color = UI.BONE.lerp(UI.BAD, 1.0 - clampf(me[2] / 60.0, 0, 1))
	r_power.value = clampf(s.gen / maxf(s.draw, 1.0), 0, 1); r_power.color = UI.GOOD if s.sat >= 1.0 else UI.BAD; r_threat.value = clampf(s.threat / 100.0, 0, 1); var ck := int(s.clock * 24.0 * 60.0); var li := []; if known("power"): li.append("%d / %d kW" % [s.draw, s.gen])
	if known("threat"): li.append("Worm sign %d %%" % maxf(s.threat, 0.0))
	li.append("%02d:%02d%s" % [ck / 60, ck % 60, "   Storm" if s.storm > 0.3 else ""]); info.text = "\n".join(li)
	_card_now(); _show_known(first)
	if cur:
		for c in cur.live: c.call()
		if tab in KEEP and nxt.is_empty() and _key() != cur.key: _rebuild()
	if s.raid and s.raid.get("state", "") == "warn": rank.text = "%s ARRIVES IN %d S" % [Data.HOUSES[s.raid.house].name.to_upper(), s.raid.t]; rank.add_theme_color_override("font_color", UI.BAD)
	elif s.raid: rank.text = "%s   ·   %d LEFT" % [Data.HOUSES[s.raid.house].name.to_upper(), s.raid.n]; rank.add_theme_color_override("font_color", UI.BAD)
	else: rank.add_theme_color_override("font_color", UI.BONE)
	_hint()

# ---------------------------------------------------------------- the guide
## A gauge appears when it first means something, with one short word about it. Those who know the game see all at once.
## name: [step that brings it, what to say]
const GAUGES := {pack = ["sift", "Your pack. It holds %d." % Data.PACK], money = ["sell", ""], count = ["sell", "All the spice you ever took. It makes your rank. Fields fill up again, fastest in a storm."], water = ["ore", "Water. Sunlit sand costs it. Shade saves it, home refills it."], threat = ["harvester", "Worm sign. At 100 % one comes. Rock is safe."], power = ["gear", "Power. Too little of it slows every machine."]}
func known(g: String) -> bool:
	if not Settings.v.guide or w.obj[0] >= Data.step(GAUGES[g][0]): return true
	match g:
		"pack": return w.pack_load() > 0
		"water": return w.my_stat()[6] < 90.0
		"threat": return w.st.threat > 15.0
		"power": return w.st.draw > w.st.gen * 0.8
	return false
func at_step(id: String) -> bool: return not Settings.v.guide or w.obj[0] >= Data.step(id)
func _show_known(first: bool) -> void:
	var parts := {pack = r_pack, money = tr, count = top, water = r_wa, threat = r_threat, power = r_power}
	for g in parts:
		var c: Control = parts[g]; var on := known(g)
		if on and not c.visible and not first:
			c.modulate.a = 0.0; create_tween().tween_property(c, "modulate:a", 1.0, 0.8); if GAUGES[g][1] != "" and not Settings.profile.get("tips", []).has(g): _tips.append([g, GAUGES[g][1], c])
		c.visible = on
	var all: bool = not Settings.v.guide; var armed: bool = w.player.weapon == 1; var me := w.my_stat()   # the rest only while it has something to say
	_reveal(r_hp, all or me[2] < 100.0 or armed, first); _reveal(r_sh, w.has_gear("shield") and (all or armed or me[5] > 0.0), first); _reveal(rank_box, all or w.st.level > 0 or not w.st.raid.is_empty(), first)
	if _tips and _tip == null: _say()
func _reveal(c: Control, on: bool, now := false) -> void:
	if c.visible == on: return
	c.visible = on; c.modulate.a = 1.0; if on and not now: c.modulate.a = 0.0; c.create_tween().tween_property(c, "modulate:a", 1.0, 0.7)
func _say() -> void:
	if _tips.is_empty(): return
	var q: Array = _tips.pop_front(); var c: Control = q[2]; await get_tree().process_frame; if not is_instance_valid(c): return
	if not Settings.profile.has("tips"): Settings.profile.tips = []
	Settings.profile.tips.append(q[0]); Settings.save(); var g := UI.Glass.new(12, 12, 0.72); g.m.set_shader_parameter("accent", Color(UI.SPICE, 0.8)); g.add_child(UI.wrap(UI.label(q[1], 14), 210)); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tip = g; root.add_child(g)
	var r := c.get_global_rect(); var s := Vector2(234, 60); var W := root.size
	g.position = Vector2(clampf(r.get_center().x - s.x * 0.5, 16, W.x - s.x - 16), r.position.y - s.y - 14.0) if r.position.y > W.y * 0.5 else (Vector2(r.position.x - s.x - 26.0, r.position.y) if r.position.x > W.x * 0.6 else Vector2(clampf(r.get_center().x - s.x * 0.5, 16, W.x - s.x - 16), r.end.y + 12.0))
	UI.appear(g); Sfx.play("note"); var t := g.create_tween(); t.tween_interval(8.0); t.tween_property(g, "modulate:a", 0.0, 0.5); t.tween_callback(func(): g.queue_free(); _tip = null; _say())
## The step you are at. A finished one says so for a moment before the next takes its place.
func _card_now() -> void:
	var o: int = w.obj[0]; obj_card.visible = Settings.v.guide and o < Data.OBJECTIVES.size(); if not obj_card.visible: return
	var d: Dictionary = Data.OBJECTIVES[o]
	if _step != o:
		if _step >= 0 and o > _step and _step < Data.OBJECTIVES.size() and obj_text.text != "":
			_step = o; _done_t = 1.1; obj_text.text = Pad.say(Data.OBJECTIVES[o - 1].text); obj_text.add_theme_color_override("font_color", UI.GOOD); obj_why.visible = false; obj_bar.color = UI.GOOD; obj_bar.custom_minimum_size.x = 276.0; return
		_step = o; _done_t = 0.0
	if _done_t > 0.0: return
	obj_text.add_theme_color_override("font_color", UI.BONE); obj_bar.color = UI.SPICE; obj_text.text = _tight(Pad.say(d.text)) + ("  %d\u00a0/\u00a0%d" % [w.obj[1], d.goal] if d.goal > 1 else ""); obj_why.text = _tight(Pad.say(d.why))
	var lack := _lack(o); if lack > 0.0: obj_text.text = "Take %s more spice from the planet" % Data.fmt(ceilf(lack)); obj_why.text = "That makes you a %s and opens the next research." % Data.PROPHECIES[Data.step_rank(o)].title
	obj_why.visible = obj_why.text != ""
	obj_bar.custom_minimum_size.x = 276.0 * clampf(w.obj[1] / float(d.goal) if d.id != "messiah" and lack <= 0.0 else w.st.ext / maxf(w.st.ext + lack, w.st.reserve if d.id == "messiah" else 1.0), 0, 1); obj_card.reset_size()
var _done_t := 0.0
## Keeps the last two words together.
func _tight(t: String) -> String: var i := t.rfind(" "); return t if i < 0 else t.left(i) + "\u00a0" + t.substr(i + 1)
## What the marker points at: [place, what it is called], or nothing.
func goal() -> Array:
	if way != "": if off(way) > 0.0: return _where(way)
	way = ""; var o: int = w.obj[0]; return [] if not Settings.v.guide or o >= Data.OBJECTIVES.size() or _done_t > 0.0 else _where(Data.OBJECTIVES[o].mark if _lack(o) <= 0.0 else ("harvester" if w.st.techs.has("harvester") and not w.player.vehicle else "spice"))
## Spice still missing for the rank this step needs.
func _lack(o: int) -> float: var r := Data.step_rank(o); return 0.0 if w.st.level >= r else maxf(1.0, Data.PROPHECIES[r].pct * w.st.reserve - w.st.ext)
func _where(m: String) -> Array:
	var p := w.player.p2(); var at := Vector2.INF; var n := ""
	match m:
		"spice": at = w.spot_of_spice(); n = "Spice"
		"hub": var home: Factory.B = w.fac.home(); if home: at = home.center(); n = home.def.name
		"ore_fe", "ore_cu":
			n = Data.ITEMS[m].name
			for v in w.terrain.ores: if v.item == m and v.pos.length() < at.length(): at = v.pos
		"study", "garage", "airfield", "workshop": var b: Factory.B = w.fac.station(m, p); if b: at = b.center(); n = Data.BUILDINGS[m].name
		"miner", "smelter", "pad", "port": for b: Factory.B in w.fac.machines: if b.type == m and b.center().distance_to(p) < at.distance_to(p): at = b.center(); n = b.def.name
		"harvester":
			for e in w.ents.view.values(): if e.kind == "harvester" and e.pos.distance_to(p) < at.distance_to(p) and e.id != w.player.vehicle: at = e.pos; n = "Harvester"
			if n == "": return _where("garage")
		"wreck":
			for e in w.ents.view.values(): if e.kind == "wreck" and e.pos.distance_to(p) < at.distance_to(p): at = e.pos; n = "Lost harvester"
			if w.ents.view.values().any(func(e): return e.kind == "wreck" and e.hopper) and w.fac.home(): return _where("hub")
		"deep": for i in w.terrain.deeps.size(): if w.terrain.deeps[i].distance_to(p) < at.distance_to(p): at = w.terrain.deeps[i]; n = Data.DEEPS[i]
	return [at, n] if at.is_finite() else []
func pick() -> String: var o: int = w.obj[0]; return Data.OBJECTIVES[o].get("pick", "") if Settings.v.guide and o < Data.OBJECTIVES.size() else ""

const RADAR := 210.0   ## metres from the middle to the rim
func _draw_radar() -> void:
	var R := 86.0; var c := Vector2(radar.size.x - R - 2.0, R + 2.0); var p := w.player.p2(); var yaw := w.player.yaw; var k := R / RADAR; radar.draw_circle(c, R + 1.0, Color(0.06, 0.05, 0.04, 0.55), true, -1, true)
	if map_tex:
		var a := PackedVector2Array(); var u := PackedVector2Array(); for i in 48: var d := Vector2.from_angle(i * TAU / 48.0); a.append(c + d * R); u.append((p + d.rotated(-yaw) * RADAR) / 2048.0 + Vector2(0.5, 0.5))
		radar.draw_polygon(a, PackedColorArray([Color(1, 1, 1, 0.62)]), u, map_tex)
	var P := func(q: Vector2) -> Vector2: return (q - p).rotated(yaw) * k
	var pip := func(q: Vector2, r: float, col: Color) -> void: var v: Vector2 = P.call(q); if v.length() < R - 3.0: radar.draw_circle(c + v, r, col, true, -1, true)
	for i in Data.ERGS.size(): var v: Vector2 = P.call(Data.erg_center(i)); var r: float = Data.ERGS[i].r * k; if v.length() < R + r: _ring(c, v, r, R, Color(UI.SPICE, 0.9 if w.claims[i] else 0.4))
	if w.st.techs.has("thumpers"): for q in w.terrain.deeps: var v: Vector2 = P.call(q); var r := Data.DEEP_R * k; if v.length() < R + r: _ring(c, v, r, R, Color(UI.EYES, 0.8))
	for o in w.terrain.ores: pip.call(o.pos, 3.0, Color(Data.ITEMS[o.item].color).lightened(0.25))
	var home: Factory.B = w.fac.home(); if home: pip.call(home.center(), 5.0, UI.BONE)
	for e in w.ents.view.values(): pip.call(e.pos, 4.5 if e.kind == "worm" else 2.6, UI.SPICE if e.kind in ["harvester", "thopter", "wreck", "airlifter"] else (UI.GOOD if e.kind == "guard" else UI.BAD))
	for id in w.ents.people: if id != w.my_id: var q: Vector3 = w.ents.people[id].pos; pip.call(Vector2(q.x, q.z), 3.0, UI.EYES)
	var g := goal(); if g: var v: Vector2 = P.call(g[0]); var far := v.length() > R - 8.0; var at := c + v.limit_length(R - 8.0); var b := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005); radar.draw_circle(at, 4.0, UI.SPICE, true, -1, true); radar.draw_arc(at, 6.0 + 5.0 * b, 0, TAU, 24, Color(UI.SPICE, 0.9 - 0.8 * b), 1.5, true); if far: var d := v.normalized(); radar.draw_colored_polygon(PackedVector2Array([c + d * (R - 1.0), c + d.rotated(0.09) * (R - 8.0), c + d.rotated(-0.09) * (R - 8.0)]), UI.SPICE)
	radar.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 6), c + Vector2(0, 3), c + Vector2(-5, 6)]), UI.EYES); radar.draw_arc(c, R, 0, TAU, 72, Color(UI.BONE, 0.35), 1.2, true); var no := Vector2(0, -R + 10.0).rotated(yaw); radar.draw_string(UI.font("title", 400), c + no + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.BONE)
## The part of a circle that lies on the radar.
func _ring(c: Vector2, v: Vector2, r: float, R: float, col: Color) -> void:
	var last := Vector2.INF
	for i in 41:
		var q := v + Vector2.from_angle(i * TAU / 40.0) * r; if q.length() < R - 1.0 and last.is_finite(): radar.draw_line(c + last, c + q, col, 1.3, true)
		last = q if q.length() < R - 1.0 else Vector2.INF

## Your own action changed something: show it now, not at the next update.
func refresh() -> void: _state()

## Pilot of the airlifter: what the use key does now, and how far away the giant hangs.
func _lift_hint(e: Dictionary) -> String:
	var t := "{throttle} throttle     {climb} climb     {descend} descend     "; var y: float = e.x - w.terrain.height(e.pos.x, e.pos.y)
	if e.hopper: var g: Dictionary = w.ents.view.get(int(e.hopper), {}); return t + ("{use} set it down" if y < 4.0 else "%d m above the ground" % y) + "\nCarrying the %s" % g.get("sub", "") if e.get("dock", 0.0) >= 1.0 else "Hooking on"
	var under: Dictionary = w.ents.beneath(e); if under: return t + "{use} hook the %s" % under.sub
	var near: Dictionary = w.ents.nearest_giant(e.pos)
	return t + ("{use} get out" if y < 2.0 else "land to get out") + ("\n%s %d m away" % [String(near.sub).capitalize(), near.pos.distance_to(e.pos)] if near and near.pos.distance_to(e.pos) < 400.0 else "")
func _hint() -> void:
	var p := w.player; var t := ""
	if p.build != "": t = "{hit} place, drag for a line     {turn} rotate     {done} done\n%s" % (p.why if p.why != "" else Data.BUILDINGS[p.build].name)
	elif p.removing: t = "{hit} dismantle (full refund)     {remove} done"
	elif p.vehicle and w.ents.view.get(p.vehicle, {}).get("kind", "") == "airlifter": t = _lift_hint(w.ents.view[p.vehicle])
	elif p.vehicle: var e: Dictionary = w.ents.view.get(p.vehicle, {}); t = ("{dig} %s     {auto} autopilot     %s{use} get out\nHopper %d / %d" % ["stop digging" if p.dig else "dig", "{lifter} airlifter     " if Data.GIANTS.has(e.sub) else "", e.get("hopper", 0), _harv(e).cap] if e.get("kind", "") == "harvester" else "{throttle} throttle     {climb} climb     {descend} descend     {use} land and get out")
	elif p.worm: t = "Look to steer     {use} let go"
	elif p.weapon == 1: t = "{hit} cut     hold {hit} slow blade     {guard} guard     {roll} roll     {swap} put away"
	elif not at_step("sift"): t = "{walk} walk     {run} run     {jump} jump"
	else:
		var k := []; for q in [["miner", "build"], ["tech_harvester", "research"], ["sell", "market"], ["reach", "map"], ["feed_hub", "stores"], ["miner", "overview"], ["harvester", "swap"]]:
			if at_step(q[0]) and not (Pad.on and q[1] in ["research", "market", "stores"]): k.append("{%s} %s" % [q[1], {overview = "from above", swap = "sword"}.get(q[1], q[1])])
		if w.st.techs.has("thumpers") and not w.terrain.is_rock(p.pos.x, p.pos.z): k.append("{plant} drumstake")
		t = "     ".join(k)
	if Pad.held("more"): t = "{up} research     {right} market     {down} stores     {left} deeds" + ("     {a} say something" if Net.online else "")
	hint.text = t; hint_box.visible = t != "" and not (Pad.on and Pad.root())
func _harv(e: Dictionary) -> Dictionary: return Data.GIANTS[e.sub] if Data.GIANTS.has(e.get("sub", "")) else Data.HARVESTER[2 if w.st.techs.has("harvester3") else (1 if w.st.techs.has("harvester2") else 0)]

func _process(dt: float) -> void: Probe.go(); _frame(dt); Probe.lap("hud")
func _frame(dt: float) -> void:
	if cur and cur.jobs: _fill(cur, FILL_US)
	if nxt: _fill(nxt, FILL_US); if nxt.jobs.is_empty(): var e := nxt; nxt = {}; _show(e, false)
	var s := w.st; shown_ext = lerpf(shown_ext, s.ext, 1.0 - exp(-dt * 3.0)); shown_credits = lerpf(shown_credits, s.credits, 1.0 - exp(-dt * 6.0)); counter.text = Data.fmt(roundf(shown_ext)); credits.text = UI.short(shown_credits) if shown_credits > 99999 else Data.fmt(shown_credits)
	var t: Dictionary = w.player.target; prompt.visible = t.has("text") and win == null and w.player.build == "" and not (w.player.weapon == 1 and t.get("use", "") == "panel" and false); if prompt.visible: prompt_l.text = t.text; var can: bool = t.has("use") and t.use != "" or w.player.box_t > 0.0; prompt_k.visible = can and not Pad.on; prompt_b.visible = can and Pad.on
	if _done_t > 0.0: _done_t -= dt; if _done_t <= 0.0: _card_now(); UI.appear(obj_card, Vector2(-20, 0))
	if Engine.get_process_frames() % 2 == 0: radar.queue_redraw()
	overlay.queue_redraw(); dead_l.text = "THE DESERT TAKES YOU   %d" % ceilf(w.my_stat()[4]) if w.player.dead else ""; if Engine.get_process_frames() % 10 == 0: _hint()
	perf.visible = Settings.v.stats; if perf.visible: perf.text = "%d fps   frame %.1f ms   script %.2f ms   sim %.2f ms\n%d draws   %.2f M tris   %d belts   scale %d %%" % [Engine.get_frames_per_second(), 1000.0 / maxf(1, Engine.get_frames_per_second()), w.frame_ms, Net.sim_ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, w.fac.belts, get_viewport().scaling_3d_scale * 100]

func _draw_bar() -> void:
	var s := w.st; var W := bar.size.x; var c := Data.climb(s.level, s.ext, s.reserve); var f := clampf((s.ext - c[0]) / (c[1] - c[0]), 0, 1); bar.draw_rect(Rect2(0, 3, W, 2), Color(UI.BONE, 0.22)); bar.draw_rect(Rect2(0, 3, W * f, 2), UI.SPICE); bar.draw_circle(Vector2(W * f, 4), 4, UI.SPICE, true, -1, true)
func _draw_overlay() -> void:
	var W := overlay.size.x; var H := overlay.size.y; var d0 := Color(0.05, 0.035, 0.02, 0.0); var d1 := Color(0.05, 0.035, 0.02, 0.50)
	if top.visible: overlay.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(W, 190), Vector2(0, 190)]), PackedColorArray([d1, d1, d0, d0]))
	if hint_box.visible: overlay.draw_polygon(PackedVector2Array([Vector2(0, H - 150), Vector2(W, H - 150), Vector2(W, H), Vector2(0, H)]), PackedColorArray([d0, d0, d1, d1]))
	var c := overlay.size * 0.5; var p := w.player; if win == null and not p.dead and not p.vehicle: overlay.draw_circle(c, 2.0, Color(UI.BONE, 0.85), true, -1, true); if p.lmb or p.weapon == 1 or p.build != "" or p.removing: overlay.draw_arc(c, 9, 0, TAU, 32, Color(UI.BONE, 0.18 if not p.lmb else 0.6), 1.2, true)
	if p.lmb and p.weapon == 1: overlay.draw_arc(c, 13, -PI / 2, -PI / 2 + TAU * clampf(p.lmb_t / 0.24, 0, 1), 32, UI.SPICE, 2.0, true)
	var yaw := p.yaw
	for e in w.ents.view.values():
		if e.kind == "worm" and e.state in ["approach", "emerge"] or e.kind == "enemy" and e.id % 4 == 0:
			var d: Vector2 = e.pos - Vector2(p.pos.x, p.pos.z); var a := atan2(d.x, d.y) - yaw; var dir := Vector2(sin(a), cos(a)); dir = Vector2(-dir.x, -dir.y) if false else Vector2(d.rotated(yaw).x, d.rotated(yaw).y).normalized(); var col := UI.BAD if e.kind == "enemy" else UI.SPICE; var R := 150.0 if e.kind == "worm" else 170.0; var q := c + dir * R
			overlay.draw_arc(c, R, dir.angle() - 0.11, dir.angle() + 0.11, 12, Color(col, clampf(1.3 - d.length() / 320.0, 0.15, 0.95)), 3.0 if e.kind == "worm" else 2.0, true); if e.kind == "worm": overlay.draw_string(UI.font("body", 500), q + dir * 22 - Vector2(16, -5), "%d m" % d.length(), HORIZONTAL_ALIGNMENT_CENTER, 40, 12, col)
	var cam := p.cam; for m in _marks(): if not cam.is_position_behind(m[0]): var q := cam.unproject_position(m[0]); overlay.draw_circle(q, 3, Color(m[2], 0.8), false, 1.2, true); overlay.draw_string(UI.font("body", 500), q + Vector2(9, 4), "%s  %d m" % [m[1], m[0].distance_to(p.pos)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(m[2], 0.8))
	_draw_goal(c); _draw_stuck()
## The next step's place: a mark over it, or at the edge of the picture when you look elsewhere.
func _draw_goal(c: Vector2) -> void:
	var g := goal(); if g.is_empty() or win != null or w.player.dead: return
	var p := w.player; var cam := p.cam; var d: float = (g[0] as Vector2).distance_to(p.p2()); var to := _where(Data.OBJECTIVES[w.obj[0]].get("to", "")) if way == "" else []
	if to:   # dots that run from one to the other, the way the goods will
		var a: Vector2 = g[0]; var b2: Vector2 = to[0]; var n := int(clampf(a.distance_to(b2) / 2.2, 3, 40)); var k0 := fmod(Time.get_ticks_msec() * 0.0016, 1.0)
		for i in n: var k := (i + k0) / n; var g3 := w.terrain.at(a.lerp(b2, k)) + Vector3.UP * 1.1; if not cam.is_position_behind(g3): overlay.draw_circle(cam.unproject_position(g3), clampf(90.0 / g3.distance_to(cam.global_position), 1.5, 5.0), Color(UI.SPICE, 0.9 * sin(k * PI)), true, -1, true)
	if d < 5.0: return
	var at := w.terrain.at(g[0]) + Vector3.UP * clampf(d * 0.04, 2.6, 9.0); var back := cam.is_position_behind(at); var q := cam.unproject_position(at); var room := Rect2(Vector2(70, 230), overlay.size - Vector2(390, 400)); var t := Time.get_ticks_msec() * 0.001
	if back or not room.has_point(q):
		var v := (Vector2(g[0].x - p.pos.x, g[0].y - p.pos.z)).rotated(p.yaw); v = Vector2(v.x, v.y * 0.6).normalized(); if absf(v.x) < 0.02: v.x = 0.02
		var f := minf(room.size.x * 0.5 / absf(v.x), room.size.y * 0.5 / maxf(absf(v.y), 0.001)); q = room.get_center() + v * f; overlay.draw_colored_polygon(PackedVector2Array([q + v * 24.0, q + v * 14.0 + v.orthogonal() * 7.0, q + v * 14.0 - v.orthogonal() * 7.0]), UI.SPICE)
	var b := fmod(t * 0.7, 1.0); overlay.draw_arc(q, 7.0 + 12.0 * b, 0, TAU, 32, Color(UI.SPICE, 0.7 * (1.0 - b)), 1.5, true); overlay.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7), q + Vector2(7, 0), q + Vector2(0, 7), q + Vector2(-7, 0)]), UI.SPICE)
	var fo := UI.font("body", 600); var s := "%s  %d m" % [g[1], d]; var z := fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14); var o := q + Vector2(-z.x * 0.5, 30); o.x = clampf(o.x, 12, overlay.size.x - z.x - 12); overlay.draw_string_outline(fo, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.45)); overlay.draw_string(fo, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.BONE)
## Machines near you that stand still show what they lack.
func _draw_stuck() -> void:
	if win != null or w.stuck.is_empty(): return
	var cam := w.player.cam; var n := 0
	for id in w.stuck:
		var b: Factory.B = w.fac.all.get(id); if b == null or not b.data.has("xf"): continue
		var at: Vector3 = b.data.xf.origin + Vector3.UP * (Data.TOP.get(b.type, 2.0) + 1.0); var d := at.distance_to(cam.global_position); if d > 42.0 or cam.is_position_behind(at): continue
		n += 1; if n > 12: return
		var q := cam.unproject_position(at); var a := clampf(1.5 - d / 32.0, 0.0, 1.0); var why: int = w.stuck[id]; overlay.draw_circle(q, 13.0, Color(0.06, 0.05, 0.04, 0.6 * a), true, -1, true); overlay.draw_arc(q, 13.0, 0, TAU, 32, Color(UI.BAD, a), 1.5, true)
		if why > 0: overlay.draw_circle(q, 6.0, Color(Data.ITEMS[Data.KEYS[why]].color, a), true, -1, true)
		else: overlay.draw_string(UI.font("body", 700), q + Vector2(-3 if why == -3 else -5, 6), "?" if why == -3 else ("→" if why == -2 else ("…" if why == -4 else "≡")), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UI.BONE, a))
func _marks() -> Array:
	var r := []; var p := w.player.pos; var home: Factory.B = w.fac.home(); if home and home.center().distance_to(w.player.p2()) > 90.0: r.append([w.terrain.at(home.center()) + Vector3.UP * (26.0 if home.type == "hub" else 9.0), home.def.name, UI.BONE])
	for e in w.ents.view.values(): if e.kind == "harvester" and not e.driver and (e.hopper >= _harv(e).cap * 0.98 and not e.auto): r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 9, e.pos.y), "Hopper full", UI.SPICE])
	var old := w.ents.view.values().any(func(e): return e.sub == "old" and e.state == "approach"); var pick := w.ents.pick()
	for e in w.ents.view.values(): if Data.GIANTS.has(e.sub) and not w.ents.aloft(e) and (e.x > 1.0 or old and not w.terrain.is_rock(e.pos.x, e.pos.y)): r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 24, e.pos.y), "Waits for the airlifter" if e.x > 2.5 else ("Airlifter %d s" % ceilf((e.x - 1.0) * Data.AIRLIFTER.wait) if e.x > 1.0 else (Pad.say("{lifter} calls the airlifter") if e == pick else e.sub.capitalize())), UI.BAD if old else UI.SPICE])
	for id in w.ents.people: if id != w.my_id: var q: Dictionary = w.ents.people[id]; var n := ""; for s in w.st.players: if s[0] == id: n = s[1]
	for s in w.st.players: if s[0] != w.my_id and w.ents.people.has(s[0]): r.append([w.ents.people[s[0]].get("at", Vector3.ZERO) + Vector3.UP * 2.3, s[1], UI.EYES])
	return r

# ---------------------------------------------------------------- messages
func on_message(m: String, d: Variant) -> void:
	match m:
		"state": _state()
		"toast": toast(d[0], d[1])
		"chat": toast("%s   %s" % [d[0], d[1]], "chat")
		"prophecy": prophecy(d)
		"finale": finale(d)
		"obj": _card_now()
func toast(t: String, kind := "info") -> void:
	if kind == "worm" and t.begins_with("WORM") or kind == "raid": Sfx.play("note"); big(t.get_slice(".", 0).get_slice(":", 0), t.get_slice("\"", 1) if kind == "raid" else (t.get_slice(": ", 1) if ": " in t else "Get to rock. Break your step."), UI.SPICE if kind == "worm" else UI.BAD, 3.0); return   # said once, large
	var g := UI.Glass.new(12, 10, 0.55); var l := UI.wrap(UI.label(Pad.say(t) if kind != "chat" else t, 14, {good = UI.GOOD, bad = UI.BAD, worm = UI.SPICE, raid = UI.BAD, faith = UI.EYES}.get(kind, UI.BONE)), 380); g.add_child(l); toasts.add_child(g); if toasts.get_child_count() > (2 if kind != "chat" else 5): var old := toasts.get_child(0); toasts.remove_child(old); old.queue_free()
	g.modulate.a = 0.0; var a := g.create_tween(); a.tween_property(g, "modulate:a", 1.0, 0.2); a.tween_interval(6.0 if kind != "chat" else 10.0); a.tween_property(g, "modulate:a", 0.0, 0.6); a.tween_callback(g.queue_free); if kind != "info": Sfx.play({good = "good", bad = "bad"}.get(kind, "note"))
func big(t: String, sub: String, c := UI.BONE, hold := 4.5) -> void:
	for q in banner.get_children(): q.queue_free()
	var a := UI.label(t.to_upper(), 58, c, "title", 200, 22); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _shadow(a); banner.add_child(a); var b := UI.label(sub, 18, UI.BONE, "body", 300); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _shadow(b); banner.add_child(b); banner.modulate.a = 0.0; var k := banner.create_tween(); k.tween_property(banner, "modulate:a", 1.0, 0.7); k.tween_interval(hold); k.tween_property(banner, "modulate:a", 0.0, 1.0)
func prophecy(l: int) -> void: big(Data.PROPHECIES[l].title, Data.PROPHECIES[l].text, UI.BONE, 6.0); Sfx.play("prophecy"); if win: _rebuild.call_deferred()
func achievement(id: String) -> void: ach_q.append(id); if not ach_busy: _next_ach()
## Deeds wait: not in the first ten minutes, not in a fight, not over other news.
func _calm() -> bool:
	if w.st.time < 600.0 or toasts.get_child_count() > 0 or banner.modulate.a > 0.01 and banner.get_child_count() > 0 or not w.st.raid.is_empty(): return false
	for e in w.ents.view.values(): if e.kind == "enemy" or e.kind == "worm" and e.state != "leave": return false
	return true
func _next_ach() -> void:
	if ach_q.is_empty(): ach_busy = false; return
	ach_busy = true; if not _calm(): get_tree().create_timer(3.0).timeout.connect(_next_ach); return
	Sfx.play("ach"); var d: Dictionary = Data.ACHIEVEMENTS[ach_q.pop_front()]; var g := UI.Glass.new(28, 12, 0.7); g.m.set_shader_parameter("accent", Color(UI.SPICE, 0.8)); var r := UI.h(14); g.add_child(r); var e := UI.Ring.new(38); e.value = 1.0; e.color = UI.SPICE; e.text = "✦"; r.add_child(e); var c := UI.v(0); r.add_child(c); c.add_child(UI.label(d.name, 16, UI.BONE, "body", 600)); c.add_child(UI.label(d.desc, 13, UI.DIM)); r.add_child(Control.new()); _pin(g, 0.5, 0, Vector2(-190, 196), Vector2(380, 0)); UI.appear(g, Vector2(0, -30), 0.4); var t := g.create_tween(); t.tween_interval(4.2); t.tween_property(g, "modulate:a", 0.0, 0.5); t.tween_callback(func(): g.queue_free(); _next_ach())

# ---------------------------------------------------------------- windows
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	if chat.visible: if e.physical_keycode == KEY_ESCAPE: _chat(false)
	if chat.visible: return
	match e.physical_keycode:
		KEY_B: command("build")
		KEY_T: command("research")
		KEY_P: command("market")
		KEY_M: command("map")
		KEY_I: command("stores")
		KEY_J: command("deeds")
		KEY_ENTER: command("chat")
		KEY_ESCAPE:
			if win: close()
			elif w.player.build != "" or w.player.removing: w.player.set_build("")
			else: open("pause")
		KEY_F1: command("bare")
		KEY_F11: Settings.put("window", 0 if Settings.v.window else 1)
		KEY_F12: command("picture")
func command(a: String) -> bool:
	match a:
		"build", "research", "market", "map", "stores", "deeds": toggle(a)
		"chat": _chat(true)
		"bare": root.visible = not root.visible
		"picture": DirAccess.make_dir_recursive_absolute("user://shots"); get_viewport().get_texture().get_image().save_png("user://shots/%d.png" % Time.get_unix_time_from_system()); toast("Picture saved")
		_: return false
	return true

# ---------------------------------------------------------------- controller, see pad.gd
const ORDER := ["build", "research", "market", "map", "stores", "deeds"]
func pad_mode() -> String: return w.player.pad_mode()
func pad_let_go() -> void: w.player.pad_let_go()
func pad_do(a: String, press: bool, b := "") -> void:
	var mine := a in ORDER or a in ["chat", "bare", "picture", "pause"]; if not mine: w.player.pad_do(a, press, b); return
	if not press: return
	if a != "pause": command(a)
	elif win: close()
	elif not is_instance_valid(last): open("pause")
func pad_root() -> Control: return last if is_instance_valid(last) else win
func pad_back() -> void:
	if is_instance_valid(last): _stay()
	elif tab == "settings": open("pause")
	else: close()
func pad_turn(d: int) -> void: if win and tab in ORDER: open(ORDER[posmod(ORDER.find(tab) + d, ORDER.size())])
## Alone, the world waits until the controller is back or someone takes the mouse.
func pad_lost() -> void:
	toast("Controller disconnected", "bad")
	if not Net.online and win == null and not is_instance_valid(last): open("pause"); _freeze(true)
var frozen := false
func _freeze(x: bool) -> void:
	if frozen != x: frozen = x; Net.halt = x; get_tree().paused = x; process_mode = Node.PROCESS_MODE_ALWAYS if x else Node.PROCESS_MODE_INHERIT
func _exit_tree() -> void: _freeze(false)
func _device() -> void:
	_state()
	if Pad.on and chat.visible: _letters()
func _letters() -> void: Pad.type(chat, func(t): chat.text_submitted.emit(t), _chat.bind(false))
## Stick: move about. Other stick: closer and farther.
var map_at := Vector2(300, 300); var map_zoom := 1.0
func _pan(v: Vector2, z: float, dt: float) -> void:
	if v == Vector2.ZERO and z == 0.0: return
	map_zoom = clampf(map_zoom * exp(-z * dt * 2.0), 1.0, 4.0); var h := 300.0 / map_zoom; map_at = (map_at + v * dt * 460.0 / map_zoom).clamp(Vector2(h, h), Vector2(600.0 - h, 600.0 - h)); for f in cur.live: if f.get_object() is Control: f.call()
func _chat(on: bool) -> void:
	chat.visible = on; chat.text = ""; w.player.control = not on and win == null; if on: chat.grab_focus()
	Pad.mouse(on or win != null); if on and Pad.on: _letters()
func toggle(t: String) -> void:
	if win and tab == t: close()
	else: open(t)
func open(t: String) -> void:
	if t == "market" and not w.fac.trading(): toast("Raise a trade mast first", "bad"); return
	var k := pick(); if t == "build" and Data.BUILDINGS.has(k): cat = Data.CATS.find(Data.BUILDINGS[k].cat)
	elif t == "market" and not at_step("ore"): market_tab = 0
	elif t == "market" and w.obj[0] == Data.step("harvester"): market_tab = 1
	elif t == "market" and w.obj[0] == Data.step("charter"): market_tab = 3
	map_at = Vector2(300, 300); map_zoom = 1.0; tab = t; w.player.control = false; w.player.lmb = false; if t != "pause" and t not in ["settings", "invite"]: _freeze(false)
	Pad.mouse(true); _rebuild(true); Sfx.play("open")
func open_machine(b: Factory.B) -> void: machine = b; open("machine")
func close() -> void:
	if nxt: nxt.win.queue_free(); nxt = {}
	if cur: _put_away(cur); cur = {}; win = null
	_freeze(false); w.player.control = true; Pad.mouse(false); Sfx.play("close"); Settings.save()
func on_build(_t: String) -> void: pass

## Windows with hundreds of parts take longer than a frame to make. So they are filled a few rows per frame, and the
## big ones are kept when closed and shown again if nothing they depend on has changed.
const KEEP := ["build", "research", "market", "map", "stores", "deeds", "garage", "airfield", "workshop"]; const FILL_US := 3000
var cur := {}; var nxt := {}; var kept := {}; var _making := {}   ## {win, tab, slot, key, live, jobs, scroller, off, y}. nxt: replaces cur once it is full
func _slot() -> String: return "%s%d" % [tab, {market = market_tab, build = cat}.get(tab, 0)]
func _key() -> String:
	var s := w.st; var t: int = s.techs.size()
	match tab:
		"build": return "%d%s%s" % [t, pick(), s.gifts.keys()]
		"research": return "%d,%d%s" % [t, s.level, pick()]
		"map": return "%s%d" % [s.claims, s.level]
		"stores": return "%d" % s.cap
		"garage", "airfield": return _fleet_key()
		"workshop": return "%s%d" % [Data.GEAR.keys().filter(w.has_gear), w.st.techs.size()]
		"deeds": return "%d" % Settings.achievements.size()
		"market":
			if market_tab == 1: return _fleet_key()
			if market_tab == 2: return "%d%s%s" % [s.level, s.rep, s.contracts.map(func(c): return [c.on, c.item, c.n, c.house])]
			return "%s%d" % [s.claims, s.level] if market_tab == 3 else ""
	return ""
func _rebuild(anim := false) -> void:
	var slot := _slot(); var key := _key(); if nxt: nxt.win.queue_free(); nxt = {}
	if tab in KEEP and kept.has(slot) and kept[slot].key == key: _show(kept[slot], anim); return
	var e := {tab = tab, slot = slot, key = key, live = [], jobs = [], scroller = null, y = 0}; _making = e; live = e.live; scroller = null; e.win = UI.Glass.new(24, 26, 0.70); e.win.set_meta("slot", slot); e.win.set_meta("keep", tab in KEEP); e.win.set_meta("turns", tab in ORDER); var c := UI.v(16); e.win.add_child(c); var sz := Vector2(1040, 640)
	match tab:
		"build": sz = Vector2(1120, 300); _build(c)
		"research": _research(c)
		"market": _market(c)
		"map": sz = Vector2(1180, 720); _map(c)
		"stores": sz = Vector2(860, 600); _stores(c)
		"deeds": _deeds(c)
		"garage": sz = Vector2(860, 560); _garage(c)
		"airfield": sz = Vector2(860, 600); _airfield(c)
		"workshop": sz = Vector2(860, 560); _workshop(c)
		"machine": sz = Vector2(620, 460); _machine(c)
		"pause": sz = Vector2(420, 530); _pause(c)
		"invite": sz = Vector2(620, 340); _invite(c)
		"settings": e.win.set_meta("back", "done"); sz = Vector2(980, 680); settings_page(c, self, func(): open("pause"))
	e.scroller = scroller; e.win.custom_minimum_size = sz; _pin(e.win, 0.5, 1.0 if tab == "build" else 0.5, Vector2(-sz.x * 0.5, -sz.y - 24 if tab == "build" else -sz.y * 0.5), sz); e.off = [e.win.offset_left, e.win.offset_top, e.win.offset_right, e.win.offset_bottom]
	var same: bool = not anim and not cur.is_empty() and cur.slot == slot; if same and is_instance_valid(cur.scroller): e.y = cur.scroller.scroll_vertical
	_fill(e, FILL_US); if same and e.jobs: e.win.visible = false; nxt = e   # the old one stays up until this one is complete
	else: _show(e, anim)
## Makes one row per key, now or in the next frames.
func _rows(keys: Array, make: Callable) -> void: _making.jobs.append([keys, make, 0])
func _fill(e: Dictionary, us: int) -> void:
	live = e.live; var t := Time.get_ticks_usec()
	while e.jobs and Time.get_ticks_usec() - t < us:
		var j: Array = e.jobs[0]; if j[2] < j[0].size(): j[1].call(j[0][j[2]]); j[2] += 1
		else: e.jobs.pop_front()
	if cur: live = cur.live
func _show(e: Dictionary, anim: bool) -> void:
	if cur and cur.win != e.win: _put_away(cur)
	if tab in KEEP:
		if kept.has(e.slot) and kept[e.slot].win != e.win: kept[e.slot].win.queue_free()
		kept[e.slot] = e
	cur = e; win = e.win; live = e.live; scroller = e.scroller; win.process_mode = Node.PROCESS_MODE_INHERIT; win.visible = true; win.offset_left = e.off[0]; win.offset_top = e.off[1]; win.offset_right = e.off[2]; win.offset_bottom = e.off[3]
	for f in live: f.call()
	if anim: UI.appear(win)
	if e.y > 0 and scroller: scroller.set_deferred("scroll_vertical", e.y); e.y = 0
func _put_away(e: Dictionary) -> void:
	if kept.has(e.slot) and kept[e.slot].win == e.win: e.win.visible = false; e.win.process_mode = Node.PROCESS_MODE_DISABLED
	else: e.win.queue_free()
## While loading: makes a window completely, so that its letters and pictures are ready.
func rehearse(t: String) -> void: tab = t; _rebuild(); _fill(cur, 1000000); _put_away(cur); cur = {}; win = null

func _head(c: Control, t: String, right: Control = null) -> void:
	var r := UI.h(16); r.add_child(UI.title(t, 26)); r.add_child(UI.gap()); if right: r.add_child(right)
	var x := UI.button("✕", close); x.custom_minimum_size = Vector2(36, 36); r.add_child(x); c.add_child(r)
func _scroll(c: Control, body: Control, sz: Vector2) -> void: scroller = UI.scroll(body, sz); scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(scroller)
func _card(pad := 14.0) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", UI.box(Color(UI.BONE, 0.055), 14, Color.TRANSPARENT, Vector2(pad, pad))); return p

func _build(c: Control) -> void:
	_head(c, "Build", UI.tabs(Data.CATS, cat, func(i): cat = i; _rebuild())); var r := UI.h(10)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(1060, 190); sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.add_child(r); c.add_child(sc)
	var all := Data.BUILDINGS.keys().filter(func(q): return Data.BUILDINGS[q].cat == Data.CATS[cat]); var first := pick()
	var known_ := func(q): return Data.knows(Data.BUILDINGS[q], w.st.techs)
	_rows(all.filter(func(q): return q == first) + all.filter(func(q): return q != first and known_.call(q)) + all.filter(func(q): return q != first and not known_.call(q)), func(k):
		var d: Dictionary = Data.BUILDINGS[k]
		var ok: bool = Data.knows(d, w.st.techs); var b := Button.new(); b.custom_minimum_size = Vector2(150, 176); b.focus_mode = Control.FOCUS_NONE; b.disabled = not ok; for q in [["normal", 0.06], ["hover", 0.16], ["pressed", 0.22], ["disabled", 0.025]]: b.add_theme_stylebox_override(q[0], UI.box(Color(UI.SPICE if k == pick() else UI.BONE, q[1] + (0.22 if k == pick() else 0.0)), 14))
		b.tooltip_text = d.desc; var v := UI.v(4); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 10; v.offset_right = -10; v.offset_top = 8; v.offset_bottom = -8; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v); var ic := UI.icon(k, 88); if not ok: ic.modulate = Color(0.3, 0.28, 0.25, 0.7)
		v.add_child(ic); var n := UI.label(d.name, 13, UI.BONE if ok else UI.DIM, "body", 500); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(n)
		if ok: var co := UI.h(6); co.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(co); live.append(_fill_cost.bind(co, Data.build_cost(k, w.st.gifts)))
		else: var l := UI.label(Data.TECHS[d.tech].name, 11, UI.DIM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
		if ok: live.back().call(); b.pressed.connect(func(): close(); w.player.set_build(k))
		r.add_child(b))

## Runs twice a second for every card, so it does nothing until what you can afford changes.
func _changed(c: Control, now: Array) -> bool: var h := hash(now); var y: bool = c.get_meta("had", 0) != h; c.set_meta("had", h); return y
func _fill_cost(co: Control, cost: Dictionary) -> void:
	if not _changed(co, cost.keys().map(func(i): return w.st.storage.get(i, 0) >= cost[i])): return
	for q in co.get_children(): q.queue_free()
	if cost.is_empty(): co.add_child(UI.label("Free", 12, UI.GOOD))
	for i in cost: co.add_child(UI.Chip.make(i, 13)); co.add_child(UI.label(str(cost[i]), 12, UI.BONE if w.st.storage.get(i, 0) >= cost[i] else UI.BAD))
func _fill_tech(holder: Control, b: Button, it: Dictionary, co: float) -> void:
	if not _changed(holder, it.keys().map(func(i): return w.st.storage.get(i, 0) >= it[i]) + [w.st.credits >= co]): return
	for z in holder.get_children(): z.queue_free()
	holder.add_child(UI.cost(it, w.st.storage, co, w.st.credits)); b.disabled = w.cant_afford(it) != "" or w.st.credits < co

func _research(c: Control) -> void:
	var hr := UI.h(16); hr.add_child(_place("study")); hr.add_child(UI.label("%d of %d known" % [w.st.techs.size(), Data.TECHS.size()], 14, UI.DIM)); _head(c, "Research", hr); var v := UI.v(20); _scroll(c, v, Vector2(988, 520))
	_rows(range(1, Data.PROPHECIES.size()), func(lv):
		var g := UI.grid(3, 12); var n := 0
		for k in Data.TECHS:
			var d: Dictionary = Data.TECHS[k]; if d.level != lv: continue
			n += 1; var done: bool = w.st.techs.has(k); var open_: bool = w.st.level >= lv; var p := _card(); p.custom_minimum_size = Vector2(316, 112); p.modulate.a = 1.0 if open_ else 0.42; if k == pick(): p.add_theme_stylebox_override("panel", UI.box(Color(UI.SPICE, 0.24), 14, Color.TRANSPARENT, Vector2(14, 14)))
			var q := UI.v(5); p.add_child(q); var h := UI.h(); q.add_child(h); h.add_child(UI.label(d.name, 15, UI.GOOD if done else UI.BONE, "body", 600)); h.add_child(UI.gap()); if done: h.add_child(UI.label("Known", 12, UI.GOOD))
			if d.desc != "": q.add_child(UI.wrap(UI.label(d.desc, 12, UI.DIM), 280))
			q.add_child(UI.gap())
			if not done:
				var it := Data.tech_items(k, w.crew); var co := Data.tech_cost(k, w.crew); var row := UI.h(8); q.add_child(row); var holder := UI.h(0); row.add_child(holder); row.add_child(UI.gap()); var b := UI.button("Learn", _learn.bind(k, it, co), true, 12); if open_: row.add_child(b)
				for f in [_fill_tech.bind(holder, b, it, co), _learner.bind(b, it, co, k)]: f.call(); live.append(f)
			g.add_child(p)
		if n == 0: return
		var hd := UI.h(12); hd.add_child(UI.caps(Data.PROPHECIES[lv].title, 13, UI.SPICE if w.st.level >= lv else UI.DIM)); if w.st.level < lv: hd.add_child(UI.label("opens at %s spice" % Data.fmt(ceilf(Data.PROPHECIES[lv].pct * w.st.reserve)), 12, UI.DIM))
		v.add_child(hd); v.add_child(g))

func _market(c: Control) -> void:
	_head(c, "Market", UI.tabs(["Sell", "Fleet", "Contracts", "Charters", "Buy parts"], market_tab, func(i): market_tab = i; _rebuild())); var v := UI.v(8); var s := w.st; _scroll(c, v, Vector2(988, 520))
	match market_tab:
		0:
			_rows(Data.ITEMS.keys(), func(k):
				var p := _card(10); var r := UI.h(12); p.add_child(r); r.add_child(UI.Chip.make(k, 26)); var n := UI.label(Data.ITEMS[k].name, 15); n.custom_minimum_size.x = 190; r.add_child(n); var st := UI.label("", 15, UI.DIM); st.custom_minimum_size.x = 90; r.add_child(st); var pr := UI.label("", 15); pr.custom_minimum_size.x = 100; r.add_child(pr); var g := Control.new(); g.custom_minimum_size = Vector2(180, 6); g.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(g); r.add_child(UI.gap())
				g.draw.connect(func(): var f: float = w.st.price.get(k, Data.ITEMS[k].value) / Data.ITEMS[k].value; g.draw_rect(Rect2(0, 2, 180, 2), Color(UI.BONE, 0.15)); g.draw_rect(Rect2(0, 2, 180 * f, 2), UI.GOOD.lerp(UI.BAD, 1.0 - f)))
				for q in [1, 50, 500, 999999]: r.add_child(UI.button("All" if q > 9999 else str(q), func(): w.guess.act("sell", [k, q]), false, 12))
				var f := func(): var have: int = w.st.storage.get(k, 0); st.text = Data.fmt(have); pr.text = "◎ %.2f" % w.st.price.get(k, Data.ITEMS[k].value); g.queue_redraw(); p.visible = have > 0 or w.st.price.has(k)
				f.call(); live.append(f); v.add_child(p))
		1:
			_fleet(v, ["harvester", "thopter"] + Data.GIANTS.keys())
		2:
			if s.contracts.is_empty(): v.add_child(UI.label("No offers. A house sends one every few minutes." if s.level >= 2 else "Houses send contracts once you are a %s." % Data.PROPHECIES[2].title, 15, UI.DIM))
			for i in s.contracts.size():
				var d: Dictionary = s.contracts[i]; var p := _card(14); var r := UI.h(14); p.add_child(r); r.add_child(UI.Chip.make(d.item, 32)); var t := UI.v(2); r.add_child(t); t.add_child(UI.label("%s wants %d %s" % [Data.HOUSES[d.house].name, d.n, Data.ITEMS[d.item].name.to_lower()], 16)); var l := UI.label("", 13, UI.DIM); t.add_child(l); live.append(func(): if i < w.st.contracts.size(): l.text = "Pays ◎ %s     %s left     you have %d" % [Data.fmt(d.pay), UI.clock(w.st.contracts[i].left), w.st.storage.get(d.item, 0)]); live.back().call(); r.add_child(UI.gap()); r.add_child(UI.button("Deliver" if d.on else "Accept", func(): Net.send("deliver" if d.on else "accept", [i]), true)); v.add_child(p)
			v.add_child(UI.caps("Standing", 12)); for i in 4: var h: Dictionary = Data.HOUSES[i]; var p := _card(12); var r := UI.h(14); p.add_child(r); var n := UI.label(h.name, 15); n.custom_minimum_size.x = 170; r.add_child(n); var q := UI.label("\"%s\"" % h.motto, 13, UI.DIM); q.custom_minimum_size.x = 260; r.add_child(q); r.add_child(UI.label("%+d" % s.rep[i], 15, UI.GOOD if s.rep[i] > 0 else UI.DIM)); r.add_child(UI.label("raids less often" if s.rep[i] >= 40 else "", 12, UI.GOOD)); r.add_child(UI.gap()); r.add_child(UI.button("Send gift  ◎ %s" % UI.short(snappedf(200.0 * pow(2.1, minf(s.level, 12)) * Data.CREWS[w.crew].cost, 10.0)), func(): Net.send("gift", [i]), false, 12)); v.add_child(p)
		3:
			_rows(range(Data.ERGS.size()), func(i): var d: Dictionary = Data.ERGS[i]; var p := _card(14); var r := UI.h(16); p.add_child(r); var rg := UI.Ring.new(46); rg.color = UI.SPICE; r.add_child(rg); live.append(func(): rg.value = minf(1.0, w.st.left[i] / w.spice.nat.erg_total(i)); rg.text = "%d" % (rg.value * 100)); live.back().call(); var t := UI.v(2); r.add_child(t); t.add_child(UI.label(d.name, 17, UI.BONE, "body", 600)); t.add_child(UI.label("%s spice, %d m out" % [UI.short(w.spice.nat.erg_total(i)), d.dist], 13, UI.DIM)); r.add_child(UI.gap()); var have: bool = s.claims[i]; var co := Data.charter_cost(i, w.crew); var b := UI.button("Yours" if have else (("◎ " + UI.short(co)) if s.level >= d.level else "Needs " + Data.PROPHECIES[d.level].title), func(): Net.send("charter", [i]), not have); b.disabled = have or s.level < d.level or s.credits < co; r.add_child(b); v.add_child(p); live.append(func(): b.disabled = w.st.claims[i] or w.st.level < d.level or w.st.credits < co))
		4:
			v.add_child(UI.label("%d times what they sell for." % Data.BUY_MARKUP, 14, UI.DIM)); _rows(Data.BUYABLE, func(k): var p := _card(12); var r := UI.h(14); p.add_child(r); r.add_child(UI.Chip.make(k, 28)); r.add_child(UI.label(Data.ITEMS[k].name, 16)); r.add_child(UI.gap()); v.add_child(p); r.add_child(UI.label("◎ %.1f each" % (Data.ITEMS[k].value * Data.BUY_MARKUP), 14, UI.DIM)); for n in [10, 50, 200]: r.add_child(UI.button("+%d" % n, func(): w.guess.act("buy", [k, n]), false, 13)))

func _stores(c: Control) -> void:
	_head(c, "Stores", UI.label("Capacity %s of each" % UI.short(w.st.cap), 14, UI.DIM)); _press(c); var g := UI.grid(3, 10); _scroll(c, g, Vector2(808, 400))
	_rows(Data.ITEMS.keys(), func(k): var p := _card(12); p.custom_minimum_size = Vector2(258, 58); var r := UI.h(12); p.add_child(r); r.add_child(UI.Chip.make(k, 28)); var t := UI.v(0); r.add_child(t); t.add_child(UI.label(Data.ITEMS[k].name, 14)); var l := UI.label("", 12, UI.DIM); t.add_child(l); r.add_child(UI.gap()); var b := UI.button("Take 20", func(): w.guess.act("withdraw", [k, 20]), false, 11); r.add_child(b); live.append(func(): l.text = "%s     made %s" % [Data.fmt(w.st.storage.get(k, 0)), UI.short(w.st.made.get(k, 0))]; b.visible = w.fac.store_near(w.player.p2()) != null and w.st.storage.get(k, 0) > 0; p.modulate.a = 1.0 if w.st.storage.get(k, 0) > 0 else 0.45); live.back().call(); g.add_child(p))
func _deeds(c: Control) -> void:
	_head(c, "Deeds", UI.label("%d of %d" % [Settings.achievements.size(), Data.ACHIEVEMENTS.size()], 14, UI.DIM)); var g := UI.grid(3, 10); _scroll(c, g, Vector2(988, 520))
	_rows(Data.ACHIEVEMENTS.keys(), func(k):
		var d: Dictionary = Data.ACHIEVEMENTS[k]; var got: bool = Settings.achievements.has(k); var p := _card(12); p.custom_minimum_size = Vector2(318, 66); p.modulate.a = 1.0 if got else 0.5; var t := UI.v(2); p.add_child(t); t.add_child(UI.label(("✦  " if got else "") + (d.name if got or not d.has("secret") else "Hidden deed"), 14, UI.SPICE if got else UI.BONE, "body", 600)); if got or not d.has("secret"): t.add_child(UI.wrap(UI.label(d.desc, 12, UI.DIM), 290))
		g.add_child(p))
func _machine(c: Control) -> void:
	var b := machine; if b == null or not w.fac.all.has(b.id): close.call_deferred(); return
	_head(c, b.def.name); var tip: String = b.def.get("panel", b.def.desc); var v := UI.v(8)
	if tip != "": c.add_child(UI.wrap(UI.label(tip, 14, UI.DIM), 560))
	if b.kind == "crafter":
		for k in Data.recipes_for(b.type):
			var d: Dictionary = Data.RECIPES[k]; var ok: bool = not d.has("tech") or w.st.techs.has(d.tech); if not ok: continue
			var bt := Button.new(); bt.custom_minimum_size = Vector2(550, 54); bt.focus_mode = Control.FOCUS_NONE; var on: bool = b.recipe == k; for q in [["normal", 0.06], ["hover", 0.16], ["pressed", 0.2]]: bt.add_theme_stylebox_override(q[0], UI.box(Color(UI.SPICE if on else UI.BONE, 0.32 if on else q[1]), 12))
			var r := UI.h(8); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = 14; r.offset_right = -14; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(r)
			for i in d.input: r.add_child(UI.label("%d" % d.input[i], 14)); r.add_child(UI.Chip.make(i, 24))
			r.add_child(UI.label("→", 18, UI.DIM)); for i in d.output: r.add_child(UI.label("%d" % d.output[i], 14)); r.add_child(UI.Chip.make(i, 24))
			r.add_child(UI.label(Data.ITEMS[d.output.keys()[0]].name, 14)); r.add_child(UI.gap()); r.add_child(UI.label("%.0f / min" % (60.0 / d.time * d.output.values()[0]), 13, UI.DIM)); bt.pressed.connect(func(): w.guess.act("recipe", [b.id, k]); b.recipe = k; Sfx.play("click"); _rebuild()); v.add_child(bt); if on or not _making.win.has_meta("first"): _making.win.set_meta("first", bt)
	else:
		var g := UI.grid(9, 8); for k in Data.ITEMS: var bt := UI.button("", func(): w.guess.act("filter", [b.id, k]); b.filter = k; _rebuild(), b.filter == k); bt.custom_minimum_size = Vector2(52, 52); bt.tooltip_text = Data.ITEMS[k].name; var ch := UI.Chip.make(k, 30); ch.position = Vector2(11, 11); ch.size = Vector2(30, 30); bt.add_child(ch); g.add_child(bt)
		v.add_child(g); if b.filter: v.add_child(UI.label(Data.ITEMS[b.filter].name, 14))
		if b.kind == "port": var r := UI.h(12); r.add_child(UI.label("Leaves in your stores", 14)); r.add_child(UI.gap()); r.add_child(UI.tabs(Data.PORT_KEEP.map(func(n): return str(n)), maxi(0, Data.PORT_KEEP.find(int(b.recipe))), func(i: int): b.recipe = str(Data.PORT_KEEP[i]); w.guess.act("recipe", [b.id, b.recipe]); _rebuild())); v.add_child(r)
	_scroll(c, v, Vector2(568, 250)); var f := UI.h(10); f.add_child(UI.button("Rotate", func(): w.guess.act("rotate", [b.id]))); f.add_child(UI.gap()); f.add_child(UI.button("Dismantle", func(): w.guess.act("remove", [b.id]); close())); c.add_child(f)
var _sure := false
func _go(quit: bool) -> void:
	var e := Net.save_now(); if e != "" and not _sure: _sure = true; toast("Could not save: %s. Choose it again to leave without saving." % e, "bad"); return
	Net.stop(false); if quit: get_tree().quit()
	else: Net.failed.emit("")
func _pause(c: Control) -> void:
	_head(c, "Paused" if not Net.online else "Menu"); for q in [["Return", close, true], ["Invite friends", func(): open("invite"), false], ["Settings", func(): open("settings"), false], ["Deeds", func(): open("deeds"), false], ["Save now", func(): Net.save(true), false], ["Leave planet", _go.bind(false), false], ["Quit to desktop", _go.bind(true), false]]: var b := UI.button(q[0], q[1], q[2], 16); b.custom_minimum_size = Vector2(366, 44); b.visible = q[0] != "Save now" or Net.sim != null; c.add_child(b)

func _invite(c: Control) -> void:
	_head(c, "Invite friends")
	if not Net.online: c.add_child(UI.wrap(UI.label("Anyone with the address can join.", 15, UI.DIM), 560)); c.add_child(UI.gap()); c.add_child(UI.button("Open to friends", func(): var e := Net.open_up(); if e != "": toast(e, "bad"); _rebuild(), true, 16)); return
	var r := UI.h(14); r.custom_minimum_size.y = 44; var a := UI.label("", 22, UI.BONE, "body", 500); var h := UI.label("", 13, UI.DIM); r.add_child(a); r.add_child(UI.gap()); var b := UI.button("Copy", func(): DisplayServer.clipboard_set(a.text); toast("Address copied", "good"), true); r.add_child(b); c.add_child(r); c.add_child(UI.wrap(h, 560))
	live.append(func():
		a.text = Net.party.at[0] if Net.party.at else ""; var out: bool = a.text != "" and not Invite.private(a.text.get_slice(":", 0)); b.disabled = a.text == ""
		h.text = Net.upnp_status if Net.upnp_status != "" else ("" if out else ("Asking the router" if Net.finding() else "Works on your own network")))
	live.back().call()

func _map(c: Control) -> void:
	_making.win.set_meta("pan", _pan); _head(c, "The planet", UI.button("Charters", func(): market_tab = 3; open("market")));
	var r := UI.h(20); c.add_child(r); var m := Control.new(); m.custom_minimum_size = Vector2(600, 600); m.clip_contents = true; r.add_child(m); m.draw.connect(_draw_map.bind(m)); live.append(m.queue_redraw); var v := UI.v(10); r.add_child(v)
	for i in Data.ERGS.size(): var q := UI.h(12); v.add_child(q); var g := UI.Ring.new(40); g.color = UI.SPICE if w.claims[i] else UI.DIM; q.add_child(g); live.append(func(): g.value = minf(1.0, w.st.left[i] / w.spice.nat.erg_total(i)); g.text = "%d" % ceilf(g.value * 100)); live.back().call(); var t := UI.v(0); q.add_child(t); t.add_child(UI.label(Data.ERGS[i].name, 15, UI.BONE if w.claims[i] else UI.DIM, "body", 500)); t.add_child(UI.label("Claimed" if w.claims[i] else "Charter ◎ %s, %s" % [UI.short(Data.charter_cost(i, w.crew)), Data.PROPHECIES[Data.ERGS[i].level].title], 12, UI.DIM))
	v.add_child(UI.gap()); for q in [["You", UI.EYES], ["Harvester", UI.SPICE], ["Worm or raider", UI.BAD], ["Building", UI.BONE], ["Deep sand", UI.EYES]]: var h := UI.h(8); var d := ColorRect.new(); d.color = q[1]; d.custom_minimum_size = Vector2(9, 9); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(d); h.add_child(UI.label(q[0], 12, UI.DIM)); v.add_child(h)
func _draw_map(m: Control) -> void:
	m.draw_set_transform(Vector2(300, 300) - map_at * map_zoom, 0.0, Vector2.ONE * map_zoom)
	m.draw_texture_rect(map_tex, Rect2(0, 0, 600, 600), false); var k := 600.0 / 2048.0; var P := func(p: Vector2) -> Vector2: return (p + Vector2(1024, 1024)) * k; m.draw_texture_rect(w.tv.spice_tex, Rect2(0, 0, 600, 600), false, Color(1.0, 0.42, 0.10, 1.0)) if false else null
	for i in Data.ERGS.size(): var c: Vector2 = P.call(Data.erg_center(i)); var R: float = Data.ERGS[i].r * k; var f: float = w.st.left[i] / w.spice.nat.erg_total(i); m.draw_circle(c, R, Color(UI.SPICE, 0.10 + 0.42 * f), true, -1, true); m.draw_arc(c, R, 0, TAU, 64, Color(UI.SPICE if w.claims[i] else UI.BONE, 0.8), 1.2, true); var s := String(Data.ERGS[i].name).to_upper(); var fo := UI.font("title", 400, 2); m.draw_string(fo, c + Vector2(-fo.get_string_size(s, 0, -1, 11).x * 0.5, 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.BONE)
	for i in w.terrain.deeps.size(): var c: Vector2 = P.call(w.terrain.deeps[i]); m.draw_arc(c, Data.DEEP_R * k, 0, TAU, 48, Color(UI.EYES, 0.8), 1.2, true); var fo := UI.font("title", 400, 1); var s: String = Data.DEEPS[i]; m.draw_string(fo, c + Vector2(-fo.get_string_size(s, 0, -1, 10).x * 0.5, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UI.EYES)
	for b: Factory.B in w.fac.all.values(): var q: Vector2 = P.call(b.center()); var z := maxf(1.0, b.size * 2.0 * k); m.draw_rect(Rect2(q - Vector2(z, z) * 0.5, Vector2(z, z)), Color(UI.BONE, 0.8))
	for e in w.ents.view.values(): if e.kind != "wreck" or e.pos.distance_to(w.player.p2()) < 260.0 or e.hopper: m.draw_circle(P.call(e.pos), 4.0 if e.kind == "worm" else 2.6, UI.SPICE if e.kind in ["harvester", "thopter", "wreck", "airlifter"] else (UI.GOOD if e.kind == "guard" else UI.BAD), true, -1, true)
	for id in w.ents.people: var a: Dictionary = w.ents.people[id]; var q: Vector2 = P.call(Vector2(a.pos.x, a.pos.z)); m.draw_circle(q, 4, UI.EYES, true, -1, true); m.draw_line(q, q + Vector2(-sin(a.yaw), -cos(a.yaw)) * 12, UI.EYES, 1.5, true)

func redo_settings() -> void: _rebuild()
func _preset(i: int, host) -> void:
	if i < 5: Settings.use_preset(i); host.redo_settings()
## Shared by the main menu. Every graphics feature is separately adjustable.
func settings_page(c: Control, host, back: Callable) -> void:
	var groups := ["Display", "Lighting", "World", "Game", "Controls", "Sound"]; var r := UI.h(16); r.add_child(UI.title("Settings", 26)); r.add_child(UI.gap()); r.add_child(UI.tabs(groups, set_tab, func(i): set_tab = i; host.redo_settings())); r.add_child(UI.button("Done", back, true)); c.add_child(r)
	if set_tab < 3: var p := UI.h(14); c.add_child(p); p.add_child(UI.label("Preset", 14, UI.DIM)); p.add_child(UI.tabs(Settings.PRESETS + ["Custom"], Settings.preset if Settings.preset >= 0 else 5, _preset.bind(host)))
	var v := UI.v(4)
	for k in Settings.DEFS:
		var d: Array = Settings.DEFS[k]; if d[1] != groups[set_tab] or k == "discord" and Discord.app_id() == "": continue
		var row := UI.h(16); row.custom_minimum_size.y = 46; var t := UI.v(0); t.custom_minimum_size.x = 540; t.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_child(t); t.add_child(UI.label(d[0], 15)); var help: String = d[6]; if k == "rt" and not RT.supported(): help = "Not available: " + RT.why()
		if help != "": t.add_child(UI.label(help, 12, UI.DIM))
		row.add_child(UI.gap())
		match d[2]:
			"bool": row.add_child(UI.toggle(Settings.v[k], func(x): Settings.put(k, x)))
			"opt": var o := UI.choice(d[4], Settings.v[k], func(x): Settings.put(k, x)); o.disabled = k == "rt" and not RT.supported(); row.add_child(o)
			"range": row.add_child(UI.number(Settings.v[k], d[4], _val.bind(k), 0.01 if k in PERCENT else 1.0, func(x): Settings.put(k, x)))
		v.add_child(row); v.add_child(UI.line())
	scroller = UI.scroll(v, Vector2(928, 480)); c.add_child(scroller)
## The unit goes on the value, so no setting needs a line that only says "Metres".
const PERCENT := ["scale", "master", "music", "sfx", "ui", "shake", "post", "pad_zone", "pad_buzz"]
static func _val(x: float, k: String) -> String:
	if k in PERCENT: return "%d %%" % roundi(x * 100)
	return str(int(x)) + (" fps" if k == "target" else ("°" if k == "fov" else " m")) if x >= 20 else "%.2f" % x

var last: Control   ## the closing screen, while it is up
func _stay() -> void: last.queue_free(); w.player.control = true; Pad.mouse(false)
func finale(d: Dictionary) -> void:
	close(); Sfx.play("prophecy"); w.player.control = false; Pad.mouse(true); var bg := ColorRect.new(); last = bg; bg.color = Color(UI.INK, 0.0); bg.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(bg); bg.create_tween().tween_property(bg, "color:a", 0.86, 3.0); var v := UI.v(18); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.set_anchors_preset(Control.PRESET_FULL_RECT); bg.add_child(v)
	var made := 0; for k in d.made: made += d.made[k]
	for l in [UI.label("LISSAN AL-GAIB", 92, UI.BONE, "title", 200, 34), UI.label("As it was written. The desert keeps giving.", 20, UI.DIM, "body", 300), UI.label("%s on the planet     ◎ %s earned     %s goods made     %d raiders buried" % [UI.clock(d.time), UI.short(d.earned), UI.short(made), d.kills], 16)]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var r := UI.h(14); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r); r.add_child(UI.button("Keep going", _stay, true, 17)); if Net.sim: r.add_child(UI.button("Start a second planet", func(): var n: int = w.planet + 1; var cr := w.crew; var nm := Net.save_name + " II"; Settings.profile.planets += 1; Settings.unlock("ng_plus"); Net.host({crew = cr, planet = n, name = nm}, Net.online), false, 17))

# ---------------------------------------------------------------- stations: reading is free everywhere, doing needs the place. See Sim._at
var way := ""   ## the station you asked the way to. The mark in the world leads there until you arrive
func open_station(b: Factory.B) -> void: open({study = "research"}.get(b.type, b.type))
## Metres to the closest one: 0 within reach, below 0 if there is none.
func off(type: String) -> float:
	var b: Factory.B = w.fac.station(type, w.player.p2()); if b == null: return -1.0
	var d := Factory.gap(b, w.player.p2()); return 0.0 if d <= Factory.use(b) else d
## Shows the way there, or puts it in your hand if nobody has built it yet.
func go_to(type: String) -> void:
	close(); if off(type) < 0.0: w.player.set_build(type)
	elif off(type) > 0.0: way = type
func _off_text(type: String) -> String: var n: String = Data.BUILDINGS[type].name; var d := off(type); return "%s, %d m" % [n, d] if d > 0.0 else "Build a%s %s" % ["n" if n[0] == "A" else "", n.to_lower()]
## Says where a window's work is done. While you stand there it says nothing, and everybody sees that somebody works at it.
func _place(type: String) -> Button:
	var b := UI.button("", go_to.bind(type), true, 13); var last_ := [0]
	live.append(func():
		var d := off(type); b.visible = d != 0.0 and (d > 0.0 or Data.knows(Data.BUILDINGS[type], w.st.techs)); if b.visible: b.text = _off_text(type)
		if d == 0.0 and win != null and Time.get_ticks_msec() - last_[0] > 2500: last_[0] = Time.get_ticks_msec(); Net.send("use", [w.fac.station(type, w.player.p2()).id]))
	live.back().call(); return b
## At the station a card teaches. Anywhere else, or while something is missing, it sets the goal the crew saves up for.
func _can_learn(it: Dictionary, co: float) -> bool: return off("study") == 0.0 and w.cant_afford(it) == "" and w.st.credits >= co
func _learner(b: Button, it: Dictionary, co: float, k: String) -> void: b.disabled = false; b.text = "Learn" if _can_learn(it, co) else ("Drop goal" if _goal_is(k) else "Set goal")
func _learn(k: String, it: Dictionary, co: float) -> void:
	if _can_learn(it, co): Net.send("research", [k]); return
	Net.send("pin", [k]); w.st.pin = [] if _goal_is(k) else [k, w.my_stat()[1]]; _pin_now()
func _goal_is(k: String) -> bool: var q: Array = w.st.get("pin", []); return q.size() > 0 and q[0] == k
## What can be bought: the same cards in the market, where they only say where to go, and at the station itself.
func _fleet(v: Control, kinds: Array) -> void:
	var cm: float = Data.CREWS[w.crew].cost; var seen := w.ents.view.values(); var hc: int = seen.filter(func(e): return e.kind == "harvester" and e.sub == "").size(); var tc: int = seen.filter(func(e): return e.kind == "thopter").size()
	for k in kinds:
		var q: Array = {harvester = ["Spice harvester", Data.HARVESTER_COST, Data.harvester_price(hc, w.crew) * cm, "%d of %d in the field" % [hc, Data.CREWS[w.crew].fleet]], thopter = ["Ornithopter", Data.THOPTER.cost, Data.THOPTER.price * cm, "%d of %d in the field" % [tc, Data.THOPTER.most]]}.get(k, [])
		if q.is_empty(): var d: Dictionary = Data.GIANTS[k]; q = [d.name, d.cost, d.price * cm, d.say + (". You have it" if seen.any(func(e): return e.sub == k) else "")]
		var p := _card(16); var r := UI.h(20); p.add_child(r); r.add_child(UI.icon(k, 120)); var t := UI.v(6); r.add_child(t); t.add_child(UI.label(q[0], 20, UI.BONE, "body", 600)); t.add_child(UI.label(q[3], 13, UI.DIM)); t.add_child(UI.cost(q[1], w.st.storage, q[2], w.st.credits)); r.add_child(UI.gap()); v.add_child(p)
		var at: String = Data.SOLD_AT.get(k, ""); var b := UI.button("", _order.bind(k, at), true); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
		live.append(func(): var known_: bool = w.st.techs.has(k); var here: bool = at == "" or off(at) == 0.0; b.text = "Research first" if not known_ else ("Buy" if here else _off_text(at)); b.disabled = not known_ or here and (w.st.credits < q[2] or w.cant_afford(q[1]) != "")); live.back().call()
func _fleet_key() -> String: return "%d,%s" % [w.st.techs.size(), w.ents.view.values().filter(func(e): return e.kind in ["harvester", "thopter", "airlifter"]).map(func(e): return e.id)]
func _order(k: String, at: String) -> void:
	if at != "" and off(at) != 0.0: go_to(at); return
	Net.send(k); _rebuild.call_deferred()
func _garage(c: Control) -> void:
	_head(c, "Garage", _place("garage")); var v := UI.v(8); _scroll(c, v, Vector2(808, 420)); _fleet(v, ["harvester"])
	_mine(v, func(e): return e.kind == "harvester" and e.sub == "")
func _airfield(c: Control) -> void:
	_head(c, "Airfield", _place("airfield")); var v := UI.v(8); _scroll(c, v, Vector2(808, 460)); _fleet(v, ["thopter"] + Data.GIANTS.keys()); _mine(v, func(e): return e.kind in Data.FLIES or e.sub != "")
## What the crew already has of these, how full it is and where it stands.
func _mine(v: Control, which: Callable) -> void:
	_rows(w.ents.view.values().filter(which), func(e):
		var p := _card(12); var r := UI.h(14); p.add_child(r); var big: bool = Data.GIANTS.has(e.sub); var full: bool = e.kind == "harvester"
		if full: var ring := UI.Ring.new(40); ring.color = UI.SPICE; r.add_child(ring); live.append(func(): var cap: float = Data.GIANTS[e.sub].cap if big else _harv(e).cap; ring.value = e.hopper / cap; ring.text = "%d" % (100.0 * e.hopper / cap))
		var l := UI.label("", 14); r.add_child(l); r.add_child(UI.gap()); var m := UI.label("", 13, UI.DIM); r.add_child(m); v.add_child(p); var name_: String = Data.GIANTS[e.sub].name + ". " if big else ("Ornithopter. " if e.kind == "thopter" else ("Airlifter. " if e.kind == "airlifter" else ""))
		live.append(func():
			var who: Array = w.st.players.filter(func(q): return q[0] == e.driver); l.text = name_ + (who[0][1] if who else "On autopilot" if e.auto else "On its way" if e.state in ["away", "land", "out", "home"] else "Stands still"); m.text = "%d m away" % e.pos.distance_to(w.player.p2())); live.back().call())
func _workshop(c: Control) -> void:
	_head(c, "Workshop", _place("workshop")); var v := UI.v(8); _scroll(c, v, Vector2(808, 460))
	var ids := Data.GEAR.keys(); ids.sort_custom(func(a, b): return _gear_order(a) < _gear_order(b))
	_rows(ids, func(k):
		var d: Dictionary = Data.GEAR[k]; var known_: bool = w.st.techs.has(d.tech); var have: bool = w.has_gear(k)
		var p := _card(12); if not known_: p.modulate.a = 0.42
		var r := UI.h(20); p.add_child(r); r.add_child(UI.icon("gear_" + k, 84)); var t := UI.v(5); r.add_child(t); t.add_child(UI.label(d.name, 19, UI.BONE, "body", 600)); t.add_child(UI.label(Pad.say(d.say), 13, UI.DIM)); r.add_child(UI.gap()); v.add_child(p)
		if have: r.add_child(UI.label("Yours", 14, UI.GOOD)); return
		if known_: t.add_child(UI.cost(d.cost, w.st.storage, 0.0, w.st.credits))
		var b := UI.button("", _make.bind(k), true); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
		live.append(func(): var here := off("workshop") == 0.0; b.text = "Rank %d: %s" % [Data.TECHS[d.tech].level, Data.TECHS[d.tech].name] if not known_ else ("Make" if here else _off_text("workshop")); b.disabled = not known_ or here and w.cant_afford(d.cost) != ""); live.back().call())
## First what can be made now, then what is done, then what nobody knows yet.
func _gear_order(k: String) -> int: return Data.GEAR.keys().find(k) + (20 if not w.st.techs.has(Data.GEAR[k].tech) else 10 if w.has_gear(k) else 0)
func _make(k: String) -> void:
	if off("workshop") != 0.0: go_to("workshop"); return
	Net.send("craft", [k])
## The hand press in the shack: three cards above the stores, while you stand there.
func _press(c: Control) -> void:
	var r := UI.h(10); c.add_child(r); live.append(func(): r.visible = w.fac.store_near(w.player.p2()) != null); live.back().call()
	for k in Data.PRESS:
		var p := _card(10); p.custom_minimum_size = Vector2(258, 52); var q := UI.h(8); p.add_child(q); r.add_child(p); var from: String = Data.PRESS[k].keys()[0]
		for i in [[from, Data.PRESS[k][from]], [k, Data.PRESS_MAKES]]: q.add_child(UI.label(str(i[1]), 14)); q.add_child(UI.Chip.make(i[0], 22)); if i[0] == from: q.add_child(UI.label("→", 16, UI.DIM))
		q.add_child(UI.gap()); var b := UI.button("Press", func(): Net.send("press", [k]), true, 12); b.custom_minimum_size.x = 70; q.add_child(b)
		live.append(func():
			var me := w.my_stat(); var busy: String = me[8] if me.size() > 9 else ""; b.disabled = busy != "" or w.st.storage.get(from, 0) < Data.PRESS[k][from]; b.text = "%d s" % ceili(me[9]) if busy == k else "Press"); live.back().call()
## What the crew saves up for, under the guide: what is missing, or that it is ready.
var pin_card: UI.Glass; var _pin_key := []
func _pin_now() -> void:
	var q: Array = w.st.get("pin", []); var on: bool = q.size() > 1 and not w.st.techs.has(q[0]); pin_card.visible = on; if not on: _pin_key = []; return
	pin_card.position.y = obj_card.position.y + obj_card.size.y + 12.0 if obj_card.visible else 22.0
	var k: String = q[0]; var it := Data.tech_items(k, w.crew); var co := Data.tech_cost(k, w.crew); var open_: bool = w.st.level >= Data.TECHS[k].level; var ready_: bool = open_ and w.cant_afford(it) == "" and w.st.credits >= co
	var key := [k, open_, ready_, w.st.credits >= co] + it.keys().map(func(i): return mini(w.st.storage.get(i, 0), it[i])); if key == _pin_key: return
	_pin_key = key; var v: Control = pin_card.get_child(-1); for z in v.get_children(): v.remove_child(z); z.queue_free()
	var h := UI.h(8); v.add_child(h); h.add_child(UI.label(Data.TECHS[k].name, 15, UI.BONE, "body", 600)); h.add_child(UI.gap()); if w.st.players.size() > 1: h.add_child(UI.label(q[1], 12, UI.DIM))
	if ready_: v.add_child(UI.wrap(UI.label("Ready. Go to the research station" if w.fac.station("study", w.player.p2()) else "Ready. Build a research station", 13, UI.GOOD), 276))
	elif not open_: v.add_child(UI.label("Opens at rank %d" % Data.TECHS[k].level, 13, UI.DIM))
	else:
		var g := UI.h(12); v.add_child(g); if co > 0.0: g.add_child(UI.label("◎ " + UI.short(co), 13, UI.BONE if w.st.credits >= co else UI.BAD))
		for i in it: var n: int = mini(w.st.storage.get(i, 0), it[i]); g.add_child(UI.Chip.make(i, 16)); g.add_child(UI.label("%s / %s" % [UI.short(n), UI.short(it[i])], 13, UI.BONE if n >= it[i] else UI.BAD))
	pin_card.reset_size()
