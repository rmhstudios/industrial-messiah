extends CanvasLayer
## In-game interface. Plates and instruments are built once and updated from the 2 Hz state message. They hang from the
## edges of the picture and hold still: shaders move what moves. Windows are rebuilt only when something structural
## changes, numbers inside them update through `live` callbacks.

var still := false     ## where it is dark and there is nothing to do: only talk and questions are left on the picture
var covered := false   ## a feature lies over the whole picture: nothing under it is drawn
var w: World; var root := Control.new(); var main := Control.new(); var live: Array = []; var win: UI.Plate; var tab := ""; var scroller: ScrollContainer; var machine: Factory.B   ## main: what makes room for a window
var counter: Label; var rank: Label; var obj_card: UI.Plate; var obj_text: Label; var credits: Label; var clock: Label
var right: VBoxContainer; const W_ := 200.0   ## width of the column at the right
var r_hp := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(130, 18), UI.BONE); var r_sh := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(130, 9), UI.EYES, 0, UI.BONE, {parts = 6.0}); var r_pack := UI.Gauge.new(UI.Gauge.HEAP, Vector2(54, 40), UI.SPICE, 16)
var r_breath := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(84, 15), UI.BAD, 0, UI.BONE, {parts = float(Data.GAIT.breaths)}); var breath: UI.Plate; var _rested := 9.0; var _gasp := 0.0   ## the breaths for a dash, seconds since the last one is back, 1..0 after one was asked for in vain. Not made in BONE: a gauge takes that for the colour it has already, and stays white
var bare: UI.Keys   ## what the key for more and less on the screen does next
var bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(150, 10), UI.SPICE, 0, UI.BONE, {parts = 10.0}); var obj_bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(214, 8), UI.SPICE)
var top: UI.Plate; var tr: UI.Plate; var vit: UI.Plate; var hp_box: HBoxContainer; var hp_l: Label; var pw_box: VBoxContainer; var money_box: HBoxContainer; var pw_l: Label; var sign_l: Label; var radar: Control; var disc: ColorRect; var obj_why: Label; var _step := -1; var _tips := []; var _tip: Control; var _why_t := 0.0; var _arc := false; var _whole := false; var _lasts := false; var _dug := false   ## _why_t: seconds the reason of a step is still shown, _lasts: the band has news that lasts
var owed: HBoxContainer; var _owed := 0   ## the goods the next rank asks for, under the rank, and what they say
var toasts := UI.v(6); var prompt: UI.Plate; var prompt_l: Label; var prompt_k: Label; var prompt_b := UI.Keys.make("{use}", 15); var prompt_s := UI.Keys.make("", 15); var prompt_g: UI.Gauge; var prompt_c := UI.h(0); var readout: Readout; var _costs := ""; var hint: UI.Keys; var hint_box: UI.Plate; var _sit := ""; var _sit_t := 0.0; var _faded := 1.0; var overlay := Control.new(); var chat: LineEdit; var banner: UI.Plate; var ban_t: Label; var ban_s: Label; var perf: Label; var cat := 0; var shown_credits := 0.0; var shown_ext := -1.0; var market_tab := 0; var stores_tab := 0; var ach_q: Array = []; var ach_busy := false; var land: ImageTexture; var dead_l: Label; var dead_box: UI.Plate; var silent: UI.Plate; var set_tab := 0

## What is only made anew when its numbers change is made anew for other colours too.
func _hues() -> void: _pin_key = []
func _ready() -> void:
	Settings.hues.connect(_hues)
	layer = 5; root.theme = UI.theme(); for c: Control in [root, overlay, main]: c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root); overlay.draw.connect(_draw_overlay); root.add_child(overlay); root.add_child(main)
	var im := Image.create_from_data(1025, 1025, false, Image.FORMAT_RF, w.terrain.nat.patch(0, 0, 1025).to_byte_array()); im.convert(Image.FORMAT_RH); im.generate_mipmaps(); land = ImageTexture.create_from_image(im)
	# news comes down from behind the lintel
	banner = UI.Plate.new(Vector4(36, 8, 36, 0), {cut = Vector4(0, 0, 14, 14), foot = 28.0}); var bv := UI.v(0); banner.add_child(bv); ban_t = UI.label("", 34, UI.BONE, "title", 300, 10); ban_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bv.add_child(ban_t); ban_s = UI.label("", 15, UI.STAMP, "body", 600); ban_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ban_s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; ban_s.custom_minimum_size.y = 28; bv.add_child(ban_s); _pin(banner, 0.5, 0, Vector2.ZERO, Vector2.ZERO); banner.grow_horizontal = Control.GROW_DIRECTION_BOTH; banner.visible = false
	# the manna strip. The big number: one planet, one counter, everybody watches it climb. Under it only news that lasts
	top = UI.Plate.new(Vector4(20, 12, 20, 6), {cut = Vector4(0, 0, 12, 12)}); _pin(top, 0.5, 0, Vector2(0, -8), Vector2.ZERO); top.grow_horizontal = Control.GROW_DIRECTION_BOTH; var tv := UI.v(3); top.add_child(tv); var cw := UI.h(10); cw.alignment = BoxContainer.ALIGNMENT_CENTER; tv.add_child(cw)
	counter = UI.glow(UI.label("0", 22, UI.AMBER, "num", 600)); cw.add_child(counter); cw.add_child(bar); rank = UI.label("", 14, UI.STAMP, "body", 700); rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; rank.visible = false; tv.add_child(rank); owed = UI.h(12); owed.alignment = BoxContainer.ALIGNMENT_CENTER; owed.visible = false; tv.add_child(owed)
	# what to do next, on the left wall
	obj_card = UI.Plate.new(Vector4(24, 8, 14, 9), {cut = Vector4(0, 12, 12, 0), bar = UI.SPICE, bar_w = 9.0}); _pin(obj_card, 0, 0, Vector2(-8, 14), Vector2.ZERO); var ov := UI.v(4); obj_card.add_child(ov); obj_text = UI.wrap(UI.label("", 15, UI.BONE, "body", 500), 214); ov.add_child(obj_text); obj_why = UI.wrap(UI.label("", 13, UI.DIM), 214); ov.add_child(obj_why); ov.add_child(obj_bar)
	pin_card = UI.Plate.new(Vector4(24, 7, 14, 8), {cut = Vector4(0, 12, 12, 0), bar = UI.COPPER, bar_w = 9.0}); _pin(pin_card, 0, 0, Vector2(-8, 100), Vector2.ZERO); pin_card.visible = false; _pin_v = UI.v(3); pin_card.add_child(_pin_v)
	deal_card = UI.Plate.new(Vector4(24, 7, 14, 8), {cut = Vector4(0, 12, 12, 0), bar = UI.AMBER, bar_w = 9.0}); _pin(deal_card, 0, 0, Vector2(-8, 180), Vector2.ZERO); deal_card.visible = false; _deal_v = UI.v(3); deal_card.add_child(_deal_v)
	for c: Control in [obj_card, pin_card]: c.item_rect_changed.connect(_deal_below); c.visibility_changed.connect(_deal_below)
	# the compass in the corner with the serpent on its rim, under it money and the hour, and power only when it matters
	var col := UI.v(6); right = col; _pin(col, 1, 0, Vector2(-W_ - 12.0, 10), Vector2(W_, 0), root); col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar = Control.new(); radar.custom_minimum_size = RC * 2.0; radar.size_flags_horizontal = Control.SIZE_SHRINK_END; radar.mouse_filter = Control.MOUSE_FILTER_IGNORE; radar.draw.connect(_draw_radar); col.add_child(radar); var across := (RR + RIM + 12.0) * 2.0; disc = _land(Vector2(across, across), false); disc.position = RC - disc.size * 0.5; disc.show_behind_parent = true; radar.add_child(disc)
	sign_l = UI.label("", 13, UI.BAD, "body", 700); _shadow(sign_l); sign_l.custom_minimum_size.x = RC.x * 2.0; sign_l.size_flags_horizontal = Control.SIZE_SHRINK_END; sign_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sign_l.visible = false; col.add_child(sign_l)
	tr = UI.tag(Vector4(12, 5, 14, 6)); tr.size_flags_horizontal = Control.SIZE_SHRINK_END; col.add_child(tr); var rv := UI.v(2); tr.add_child(rv); var mh := UI.h(12); rv.add_child(mh); money_box = UI.h(5); mh.add_child(money_box); money_box.add_child(UI.label("◎", 15, UI.SPICE)); credits = UI.glow(UI.label("0", 17, UI.AMBER, "num", 600)); money_box.add_child(credits); clock = UI.label("", 15, UI.DIM, "num", 500); clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL; clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER; clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; mh.add_child(clock)
	pw_box = UI.v(0); rv.add_child(pw_box); pw_l = UI.label("", 13, UI.BONE, "body", 600); pw_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; pw_box.add_child(pw_l); pw_box.visible = false
	bare = UI.Keys.make("", 13, 1.0); rv.add_child(bare)   # always there: whoever misses a gauge has to find the key without looking for it
	# who is speaking, under the compass
	talk_box = UI.tag(Vector4(10, 5, 12, 6)); talk_box.size_flags_horizontal = Control.SIZE_SHRINK_END; talk_box.visible = false; col.add_child(talk_box); var tb := UI.v(1); talk_box.add_child(tb)
	for i in 4: var q := UI.h(7); tb.add_child(q); var g := UI.Gauge.new(UI.Gauge.FLAME, Vector2(14, 18), Color("f6b73c")); var n := UI.label("", 13, UI.BONE, "body", 500); var z := UI.label("in tongues", 13, UI.DIM); for c: Control in [g, n, z]: q.add_child(c)
	for q in tb.get_children(): talk_rows.append(q); q.visible = false
	# behind the sill, and only up while a breath is missing
	breath = UI.Plate.new(Vector4(14, 8, 14, 8), {cut = Vector4(12, 12, 0, 0)}); breath.add_child(r_breath); _pin(breath, 0.5, 1, Vector2.ZERO, Vector2.ZERO); breath.grow_horizontal = Control.GROW_DIRECTION_BOTH; breath.grow_vertical = Control.GROW_DIRECTION_BEGIN; breath.visible = false; breath.modulate.a = 0.0
	# the sill: what your body holds
	vit = UI.Plate.new(Vector4(18, 7, 18, 16), {cut = Vector4(12, 12, 0, 0)}); _pin(vit, 0.5, 1, Vector2(0, 8), Vector2.ZERO); vit.grow_horizontal = Control.GROW_DIRECTION_BOTH; vit.grow_vertical = Control.GROW_DIRECTION_BEGIN; var vh := vitals; vit.add_child(vh)
	hp_box = UI.h(8); vh.add_child(hp_box); hp_l = UI.label("", 20, UI.BONE, "num", 700); hp_l.custom_minimum_size.x = 40; hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hp_box.add_child(hp_l); var hv := UI.v(3); hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hp_box.add_child(hv); hv.add_child(r_hp); hv.add_child(r_sh); vh.add_child(r_pack)
	_pin(toasts, 0, 1, Vector2(-8, -350), Vector2(350, 240), root); toasts.alignment = BoxContainer.ALIGNMENT_END; toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint = UI.Keys.make("", 14, 1.0); hint_box = UI.Plate.new(Vector4(16, 7, 22, 7), {cut = Vector4(12, 0, 0, 12)}); hint_box.add_child(hint); hint_box.grow_vertical = Control.GROW_DIRECTION_BEGIN; _pin(hint_box, 1, 1, Vector2(8, -22), Vector2.ZERO)
	prompt = UI.tag(Vector4(12, 8, 16, 9)); _pin(prompt, 0.5, 0.5, Vector2(0, 84), Vector2.ZERO); prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH; var pr := UI.h(10); prompt.add_child(pr); prompt_k = UI.label("E", 15, UI.STAMP, "body", 700); prompt_k.add_theme_stylebox_override("normal", UI.box(UI.STONE, 4, Vector2(8, 1))); pr.add_child(prompt_k); pr.add_child(prompt_b); prompt_l = UI.label("", 15, UI.BONE, "body", 500); pr.add_child(prompt_l); pr.add_child(prompt_s); pr.add_child(prompt_c); prompt.visible = false
	prompt_g = UI.Gauge.new(UI.Gauge.BAR, Vector2(180, 8), UI.SPICE); _pin(prompt_g, 0.5, 0.5, Vector2(-90, 130), Vector2(180, 8)); prompt_g.visible = false
	readout = Readout.new(); readout.visible = false; main.add_child(readout)
	var nr := UI.h(8); nr.add_child(no_sign); nr.add_child(no_l); no_plate.add_child(nr); no_plate.visible = false; main.add_child(no_plate)
	dead_box = UI.Plate.new(Vector4(44, 16, 44, 18), {cut = Vector4(18, 18, 18, 18)}); dead_l = UI.title("", 36, UI.BAD); dead_box.add_child(dead_l); _pin(dead_box, 0.5, 0.42, Vector2.ZERO, Vector2.ZERO, root); dead_box.grow_horizontal = Control.GROW_DIRECTION_BOTH; dead_box.visible = false
	silent = UI.tag(Vector4(18, 8, 18, 9), UI.BAD); silent.add_child(UI.label("The host does not answer", 16, UI.BONE, "body", 500)); _pin(silent, 0.5, 0.42, Vector2(0, -14), Vector2.ZERO, root); silent.grow_horizontal = Control.GROW_DIRECTION_BOTH; silent.grow_vertical = Control.GROW_DIRECTION_BEGIN; silent.z_index = 1; silent.visible = false   # over a window too. It hangs from where dead_box begins, upwards
	chat = UI.edit("", "Say something", func(_t): pass, 420); _pin(chat, 0, 1, Vector2(24, -84), Vector2(420, 40), root); chat.visible = false; chat.text_submitted.connect(func(t): if t.strip_edges() != "": Net.send("chat", [t]); _chat(false)); perf = UI.label("", 14, UI.BONE, "body", 500); _shadow(perf); _pin(perf, 0, 0, Vector2(24, 170), Vector2(400, 60), root)
	for c: Control in [top, obj_card, banner, dead_box]: c.item_rect_changed.connect(_clear); c.visibility_changed.connect(_clear)
	for c: Control in [top, obj_card, pin_card, deal_card, right, talk_box, breath, vit, hint_box, prompt, readout, no_plate, banner, dead_box, silent, toasts]: c.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED   # what only shows something takes no click from the ground behind it
	Pad.host = self; Pad.changed.connect(_device); Pad.mouse(Settings.temp or Con.shown()); _state(true)
func _clear() -> void:
	var y := top.size.y + 2.0 if top.visible and top.position.x < obj_card.size.x + 6.0 else 14.0; if obj_card.position.y != y: obj_card.position.y = y   # no room beside the lintel: the goal hangs under it
	obj_card.modulate.a = 0.0 if crowded or y > 14.0 and (banner.visible or dead_box.visible) else 1.0   # and makes way for news
var crowded := false: set = _crowd   ## something tall on the left needs its place, too
func _crowd(on: bool) -> void: if on != crowded: crowded = on; _clear(); pin_card.modulate.a = obj_card.modulate.a; deal_card.modulate.a = obj_card.modulate.a
## F1, or View held on a controller: everything at once.
func whole() -> bool: return Settings.v.hud == 1 or Pad.held("more")
## The land as a carving, see shaders/disc.gdshader.
func _land(s: Vector2, whole: bool) -> ColorRect:
	var c := ColorRect.new(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/disc.gdshader"); m.set_shader_parameter("high", land); m.set_shader_parameter("grain_t", UI.cast_tex()); m.set_shader_parameter("size", s); m.set_shader_parameter("whole", whole); m.set_shader_parameter("r", RR); m.set_shader_parameter("rim", RIM); m.set_shader_parameter("span", RADAR * 2.0 / 2048.0); c.material = m; c.size = s; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
## A light edge for letters that stand on the land itself.
func _shadow(l: Label) -> void: l.add_theme_color_override("font_outline_color", Color(UI.INK, 0.9)); l.add_theme_constant_override("outline_size", 6)
func _pin(c: Control, ax: float, ay: float, o: Vector2, s: Vector2, to: Control = main) -> void:
	c.anchor_left = ax; c.anchor_right = ax; c.anchor_top = ay; c.anchor_bottom = ay; c.offset_left = o.x; c.offset_top = o.y; c.offset_right = o.x + s.x; c.offset_bottom = o.y + s.y; if ax == 1.0: c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	to.add_child(c)

## Who is speaking, you first. The rows are there from the start.
var talk_box: UI.Plate; var talk_rows: Array = []
func _talkers(l: Array) -> void:
	talk_box.visible = l.size() > 0; hint_box.modulate.a = 0.0 if [talk_box, vit].any(func(c): return c.visible and hint_box.get_global_rect().intersects(c.get_global_rect())) else _faded   # a large interface on a small screen has no room for all
	for i in 4:
		var q: Control = talk_rows[i]; q.visible = i < l.size(); if q.visible: (q.get_child(0) as UI.Gauge).value = clampf(l[i][1] * 5.0, 0.0, 1.0); (q.get_child(1) as Label).text = _who(l[i][0]); q.get_child(2).visible = l[i][2]
func _who(id: int) -> String:
	for p in w.st.get("players", []): if p[0] == id: return p[1]
	return ""
## The plate with health and spice stands in the middle, and in a cab at the left, clear of the dials.
func _sill(cab: bool) -> void:
	var ax := 0.0 if cab else 0.5; if vit.anchor_left == ax: return
	vit.grow_horizontal = Control.GROW_DIRECTION_END if cab else Control.GROW_DIRECTION_BOTH; vit.set_anchor_and_offset(SIDE_LEFT, ax, -8.0 if cab else 0.0); vit.set_anchor_and_offset(SIDE_RIGHT, ax, -8.0 if cab else 0.0)
	chat.position.x = 24.0 if not cab else vit.size.x + 24.0
## It stands on the sill and moves nothing there. In a saddle, a cab or a belly nobody dashes.
func _breathe(dt: float) -> void:
	var p := w.player; var b := p.gait.breaths(); var most := p.gait.most(); r_breath.value = b / most; _rested = 0.0 if b < most - 0.001 else _rested + dt; _gasp = move_toward(_gasp, 0.0, dt * 2.5)
	var on := _rested < 0.4; breath.modulate.a = move_toward(breath.modulate.a, float(on), dt * (8.0 if on else 1.6)) if p.stands() and not (p.dead or p.vehicle or p.worm or p.within) else 0.0; var name_: Control = w.feature("beasts").plate; breath.visible = breath.modulate.a > 0.0 and not (name_.visible and name_.get_global_rect().intersects(breath.get_global_rect())); if not breath.visible: return   # a large interface on a small screen has no room for all
	var x := sin(_gasp * 26.0) * 5.0 * _gasp; breath.offset_left = x; breath.offset_right = x; breath.offset_bottom = vit.position.y + 2.0 - main.size.y if vit.visible else 8.0; r_breath.color = UI.BONE.lerp(UI.BAD, minf(_gasp * 2.0, 1.0))
## A dash or a jump in the air was asked for and did not come. Is breath all that is missing?
func gasps() -> void: var p := w.player; if (p.able() or p.dives()) and p.stands() and not p.idle() and not p.guide.is_valid() and not p.launched and not p._over and p.dodge_t <= 0.0 and p.gait.breaths() < 1.0 and not p.heavy(): _gasp = 1.0
func _state(first := false) -> void:
	var s := w.st; var offering: Feature = w.features.get("offering"); var there: bool = offering != null and s.ext >= Data.climb(s.level, s.ext, s.reserve)[1]
	var goods: bool = there and offering.waits()   # the manna is there, goods are not
	var fight: Dictionary = offering.foe(s.level + 1) if there and not goods else {}; var dug := goods or not fight.is_empty()
	_dug = goods; rank.text = "%s   ·   next when the offering is given" % Data.title(s.level, s.ext, s.reserve) if goods else Offering.until(fight, Data.title(s.level, s.ext, s.reserve)) if fight else "%s   ·   next in %s" % [Data.title(s.level, s.ext, s.reserve), Data.fmt(maxf(1.0, ceilf(Data.climb(s.level, s.ext, s.reserve)[1] - s.ext)))]
	if first: shown_credits = s.credits; shown_ext = s.ext
	_pin_now(); _deal_now()
	var cl := Data.climb(s.level, s.ext, s.reserve); bar.value = offering.share() if dug else clampf((s.ext - cl[0]) / (cl[1] - cl[0]), 0, 1); bar.color = UI.COPPER if dug else UI.SPICE; var me := w.my_stat(); r_hp.value = me[2] / 100.0; hp_l.text = str(int(ceil(me[2]))); r_sh.value = me[5] / 60.0; r_pack.value = w.pack_load() / float(w.pack_max()); r_pack.text = str(w.pack_load()); r_hp.color = UI.BONE.lerp(UI.BAD, 1.0 - clampf(me[2] / 60.0, 0, 1))
	pw_l.text = Hues.lack("%d / %d kW" % [s.draw, s.gen], s.sat < 1.0); pw_l.add_theme_color_override("font_color", UI.BONE if s.sat >= 1.0 else UI.BAD); sign_l.text = "Serpent %d %%" % maxf(s.threat, 0.0); sign_l.add_theme_color_override("font_color", UI.BAD if s.threat >= 75.0 else UI.BONE); var ck := int(s.clock * 24.0 * 60.0); var year: Feature = w.features.get("seasons"); clock.text = "Storm %s" % UI.clock(s.omen) if s.get("omen", 0) > 0 and s.storm <= 0.3 else ("Storm   " if s.storm > 0.3 else year.title() + "  " if year else "") + "%02d:%02d" % [ck / 60, ck % 60]
	_card_now()
	if cur:
		for c in cur.live: c.call()
		if tab in KEEP and nxt.is_empty() and _key() != cur.key: _rebuild()
	if s.raid: var house: String = Data.HOUSES[s.raid.house].name.trim_prefix("House of "); rank.text = "%s   %d s" % [house, s.raid.t] if s.raid.get("state", "") == "warn" else "%s   %d left" % [house, s.raid.n]; rank.add_theme_color_override("font_color", UI.RUST); _lasts = true
	else:
		var l := ""; for f: Feature in w.features.values(): if l == "": l = f.line()
		if l: rank.text = l
		elif dug and not whole(): rank.text = "Give the offering" if goods else Offering.short(fight)
		_lasts = l != "" or dug
		rank.add_theme_color_override("font_color", UI.RUST if l else UI.STAMP)
	var size_ := 14; while size_ > 11 and rank.get_theme_font("font").get_string_size(rank.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > root.size.x - 640.0: size_ -= 1
	rank.add_theme_font_size_override("font_size", size_)   # the strip is as wide as this line, and must not meet what hangs beside it
	_show_known(first); _owed_now(offering)
	_hint()

## The offering in small: of each good its picture and how much of it is given. With the rank, so hidden as long as that is.
func _owed_now(offering: Feature) -> void:
	var a: Dictionary = offering.asks() if offering else {}; var l := a.keys().map(func(k): return [k, offering.got(k), a[k]]); owed.visible = not l.is_empty() and rank.visible and (_dug or whole()); var key := hash(l); if key == _owed: return
	_owed = key; for c in owed.get_children(): owed.remove_child(c); c.queue_free()
	for q in l: var b := UI.h(5); owed.add_child(b); b.add_child(w.feature("offering").icon(q[0], 20)); var n := UI.label("%s / %s" % [UI.short(q[1]), UI.short(q[2])], 13, UI.GOOD if q[1] >= q[2] else UI.BONE, "num", 600); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.add_child(n)

# ---------------------------------------------------------------- the guide
## A gauge appears when it first means something, with one short word about it, and after that only while it matters, see `_show_known`.
## name: [step that brings it, what to say]
const GAUGES := {pack = ["sift", "Your pack. It holds %d."], money = ["sell", ""], count = ["sell", "All manna ever taken. It makes your rank."], threat = ["harvester", "The serpent. At 100 % it comes."], power = ["gear", "Too little power slows machines."]}
func known(g: String) -> bool:
	if not Settings.v.guide or w.obj[0] >= Data.step(GAUGES[g][0]): return true
	match g:
		"pack": return w.pack_load() > 0
		"threat": return w.st.threat > 15.0
		"power": return w.st.draw > w.st.gen * 0.8
	return false
func at_step(id: String) -> bool: return not Settings.v.guide or w.obj[0] >= Data.step(id)
func _show_known(first: bool) -> void:
	var all := whole(); var me := w.my_stat(); var armed: bool = w.player.weapon == 1; var crowned: bool = w.features.values().any(func(f): return f.crowns())
	var parts := {pack = r_pack, money = money_box, count = top, power = pw_box}
	var matters := {pack = all or w.pack_load() > 0, money = true, count = not crowned, power = all or w.st.sat < 1.0 or w.player.build != ""}
	for g in parts:
		var c: Control = parts[g]; var on: bool = known(g) and matters[g]
		if on and not c.visible and not first: _tell(g, c)
		if g in ["count", "money"]: c.visible = on
		else: _reveal(c, on, first)
	var arc: bool = known("threat") and w.st.threat >= 15.0; if arc and not _arc and not first: _tell("threat", radar)
	_arc = arc; _reveal(sign_l, arc and (all or w.st.threat >= 75.0), first)
	_reveal(hp_box, all or me[2] < 100.0 or armed, first); _reveal(r_sh, w.has_gear("shield") and (all or armed or me[5] > 0.0), first); _reveal(rank, all or _lasts, first); _reveal(vit, keep_vitals or Data.BIRDS.has(w.ents.view.get(w.player.vehicle, {}).get("kind", "")) or hp_box.visible or r_pack.visible, first)
	if _tips and _tip == null: _say()
## The word about a gauge, once.
func _tell(g: String, c: Control) -> void: if GAUGES[g][1] != "" and not Settings.profile.get("tips", []).has(g) and not _tips.any(func(q): return q[0] == g): _tips.append([g, GAUGES[g][1] % w.pack_max() if g == "pack" else GAUGES[g][1], c])
## Comes and goes softly. One that has come up stays for `STAY`, so that nothing blinks. now: at once, as it is.
const STAY := 3000
func _reveal(c: Control, on: bool, now := false) -> void:
	if c.visible == on: return
	if not on and not now and Time.get_ticks_msec() - int(c.get_meta("up", -STAY)) < STAY: return
	c.visible = on; c.modulate.a = 1.0; if on: c.set_meta("up", Time.get_ticks_msec()); if not now: c.modulate.a = 0.0; c.create_tween().tween_property(c, "modulate:a", 1.0, 0.7)
func _say() -> void:
	if _tips.is_empty(): return
	var q: Array = _tips.pop_front(); var c: Control = q[2]; await get_tree().process_frame; if not is_instance_valid(c): return
	if not Settings.profile.has("tips"): Settings.profile.tips = []
	Settings.profile.tips.append(q[0]); Settings.save(); var g := UI.tag(Vector4(20, 10, 14, 11), UI.SPICE); g.add_child(UI.wrap(UI.label(q[1], 14), 214)); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; _tip = g; root.add_child(g)
	var r := c.get_global_rect(); var s := g.get_combined_minimum_size(); var W := root.size; var on: Node = c.get_parent()
	while on != root and not on is UI.Plate: on = on.get_parent()
	if on is UI.Plate: var f := (on as Control).get_global_rect(); r = Rect2(Vector2(minf(r.position.x, f.position.x), f.position.y), Vector2(r.size.x + maxf(0.0, r.position.x - f.position.x), f.size.y)) if f.position.x > W.x * 0.6 else Rect2(r.position.x, f.position.y, r.size.x, f.size.y)   # beside the plate, not on it
	g.position = Vector2(clampf(r.get_center().x - s.x * 0.5, 16, W.x - s.x - 16), r.position.y - s.y - 14.0 - (breath.get_combined_minimum_size().y if on == vit else 0.0)) if r.position.y > W.y * 0.5 else (Vector2(r.position.x - s.x - 26.0, r.position.y) if r.position.x > W.x * 0.6 else Vector2(clampf(r.get_center().x - s.x * 0.5, 16, W.x - s.x - 16), r.end.y + 12.0))
	UI.appear(g); Sfx.play("note"); var t := g.create_tween(); t.tween_interval(8.0); t.tween_property(g, "modulate:a", 0.0, 0.5); t.tween_callback(func(): g.queue_free(); _tip = null; _say())
## The step you are at. A finished one says so for a moment before the next takes its place.
func _card_now() -> void:
	var o: int = w.obj[0]; obj_card.visible = Settings.v.guide and o < Data.OBJECTIVES.size(); if not obj_card.visible: return
	var d: Dictionary = Data.OBJECTIVES[o]
	if _step != o:
		if _step >= 0 and o > _step and _step < Data.OBJECTIVES.size() and obj_text.text != "":
			_done_t = 1.1; obj_text.text = Pad.say(Data.OBJECTIVES[_step].text); obj_text.add_theme_color_override("font_color", UI.GOOD); obj_why.visible = false; obj_bar.color = UI.GOOD; obj_bar.value = 1.0; obj_card.reset_size.call_deferred(); _step = o; _why_t = WHY; return
		_step = o; _done_t = 0.0; _why_t = WHY
	if _done_t > 0.0: return
	obj_text.add_theme_color_override("font_color", UI.BONE); obj_bar.color = UI.SPICE; obj_text.text = _tight(Pad.say(d.text)) + ("  %d\u00a0/\u00a0%d" % [w.obj[1], d.goal] if d.goal > 1 else ""); obj_why.text = _tight(Pad.say(d.why))
	var lack := _lack(o); var owes := _owes(o); var fight := _fight(o); var fights: bool = not fight.is_empty() and not w.feature("offering").waits(); var makes: String = "%%s: %s. It opens the next research." % Data.PROPHECIES[Data.step_rank(o)].title if lack > 0.0 or owes or fights else ""
	if lack > 0.0: obj_text.text = "Take %s more manna from the garden" % Data.fmt(ceilf(lack)); obj_why.text = makes % (("Next rank, with an offering and a fight" if owes else "Next rank, with a fight") if fight else "Next rank, with an offering" if owes else "Next rank")
	elif fights: obj_text.text = Offering.task(fight); obj_why.text = makes % "Next rank"
	elif owes: obj_text.text = "Make what the offering asks for" if w.feature("offering").can().is_empty() else "Give the offering at the scriptorium"; obj_why.text = makes % "Next rank"
	_unfold()
	obj_bar.value = w.feature("offering").share() if owes and lack <= 0.0 else clampf(w.obj[1] / float(d.goal) if d.id != "messiah" and lack <= 0.0 else w.st.ext / maxf(w.st.ext + lack, w.st.reserve if d.id == "messiah" else 1.0), 0, 1); obj_bar.visible = d.goal > 1 or lack > 0.0 or owes or fights or d.id == "messiah"; obj_card.reset_size.call_deferred()
var _done_t := 0.0; const WHY := 12.0
## The reason of a step, for a while after it begins and whenever all is asked for.
func _unfold() -> void:
	var on := obj_why.text != "" and (_why_t > 0.0 or whole()); if on == obj_why.visible: return
	obj_why.visible = on; obj_card.reset_size.call_deferred()
## Keeps the last two words together.
func _tight(t: String) -> String: var i := t.rfind(" "); return t if i < 0 else t.left(i) + "\u00a0" + t.substr(i + 1)
var vitals := UI.h(12); var keep_vitals := false   ## the row of gauges on the sill, and true: there is something on it although no gauge asks for it
## What the marker points at: [place, what it is called], or nothing. _led: a feature said so.
var _led := false
## Who is in the caverns or the clouds is led along under or over the way to a place in the garden, and the other way round.
func goal() -> Array: var g := _goal(); return g if g.is_empty() or _level(g[0]) == g[0] else [_level(g[0])] + g.slice(1)
func _goal() -> Array:
	if w.playing(): return w.feature("games").goal()
	_led = false; for f: Feature in w.features.values(): var g := f.goal(); if g: _led = true; return g
	if way != "": if off(way) > 0.0: return _where(way)
	way = ""; var o: int = w.obj[0]; if not Settings.v.guide or o >= Data.OBJECTIVES.size() or _done_t > 0.0: return []
	if _lack(o) > 0.0: return _where("harvester" if w.st.techs.has("harvester") and not w.player.vehicle else "spice")
	var fight := _fight(o); if fight and not w.feature("offering").waits(): return _where("serpent" if fight.has("serpent") else "keep")
	return _where("study" if _owes(o) and not w.feature("offering").can().is_empty() else Data.OBJECTIVES[o].mark)
## The first fight that stands between here and the rank this step needs, {} for none.
func _fight(o: int) -> Dictionary:
	var f: Feature = w.features.get("offering"); if f == null: return {}
	for q: int in range(w.st.level + 1, Data.step_rank(o) + 1): var x: Dictionary = f.foe(q); if x: return x
	return {}
## The rank this step needs asks for goods you have not given.
func _owes(o: int) -> bool:
	var r := Data.step_rank(o); if w.st.level >= r: return false
	var f: Feature = w.features.get("offering"); return f != null and f.waits() or range(w.st.level + 2, r + 1).any(func(q): return not Data.offer(q, w.crew).is_empty())
## Spice still missing for the rank this step needs. 0 as well where only goods are lacking.
func _lack(o: int) -> float: var r := Data.step_rank(o); return 0.0 if w.st.level >= r else maxf(0.0 if _owes(o) or _fight(o) else 1.0, Data.PROPHECIES[r].pct * w.st.reserve - w.st.ext)
func _where(m: String) -> Array:
	var p := w.player.p2(); var at := Vector2.INF; var n := ""
	match m:
		"spice": at = w.spot_of_spice(); n = "Manna"
		"hub": var home: Factory.B = w.fac.home(); if home: at = home.center(); n = home.def.name
		"ore_fe", "ore_cu":
			n = Data.ITEMS[m].name
			for v in w.terrain.ores: if v.item == m and v.pos.length() < at.length(): at = v.pos
		"study", "garage", "airfield", "nest", "jetty", "workshop", "law": var b: Factory.B = w.fac.station(m, p); if b: at = b.center(); n = Data.BUILDINGS[m].name
		"miner", "smelter", "pad", "port": for b: Factory.B in w.fac.machines: if b.type == m and b.center().distance_to(p) < at.distance_to(p): at = b.center(); n = b.def.name
		"harvester":
			for e in w.ents.view.values(): if e.kind == "harvester" and e.sub not in Data.LENT and e.pos.distance_to(p) < at.distance_to(p) and e.id != w.player.vehicle: at = e.pos; n = "Harvester"
			if n == "": return _where("garage")
		"wreck":
			for e in w.ents.view.values(): if e.kind == "wreck" and e.pos.distance_to(p) < at.distance_to(p): at = e.pos; n = "Lost harvester"
			if w.ents.view.values().any(func(e): return e.kind == "wreck" and e.hopper) and w.fac.home(): return _where("hub")
		"squat", "hold": return w.feature("strongholds").nearest(Strongholds.SQUATTERS if m == "squat" else Strongholds.HOLD)
		"keep": return w.feature("keep").nearest(w.feature("offering").felled)
		"serpent": at = w.feature("serpent").mid; n = "The crooked serpent"
		"deep": for i in w.terrain.deeps.size(): if w.terrain.deeps[i].distance_to(p) < at.distance_to(p): at = w.terrain.deeps[i]; n = Data.DEEPS[i]
	return [at, n] if at.is_finite() else []
func pick() -> String: var o: int = w.obj[0]; return Data.OBJECTIVES[o].get("pick", "") if Settings.v.guide and o < Data.OBJECTIVES.size() else ""

## What a sheet of land shows: the garden, or the caverns or clouds while you are in them. -> its corner, and how many metres it is wide.
func _sheet(m: ShaderMaterial) -> Rect2: var k := _where_now(); m.set_shader_parameter("deep", k == "caverns"); m.set_shader_parameter("aloft", k == "clouds"); m.set_shader_parameter("high", w.feature(k).relief if k else land); return _span()
func _span() -> Rect2:
	var k := _where_now(); if k == "": return Rect2(-1024, -1024, 2048, 2048)
	var d: Dictionary = Data.CAVERN if k == "caverns" else Data.CLOUD; return Rect2(d.aside * Data.TILE - d.half, -d.half, d.half * 2.0, d.half * 2.0)
## The feature whose land the eye is in, "": in the garden.
func _where_now() -> String: return "caverns" if w.features.has("caverns") and w.features.caverns.below else "clouds" if w.features.has("clouds") and w.features.clouds.above else ""
func _known(p: Vector2) -> bool: return not Data.below(p.x) or w.features.has("caverns") and not w.features.caverns.unseen(p)
## A friend in the caverns or the clouds stands on your maps where they would come out, and the other way round.
func _level(p: Vector2) -> Vector2: var x := w.player.pos.x; p = Data.under_sun(p); return Data.across(p) if Data.below(x) else Data.skyward(p) if Data.above(x) else p
const RADAR := 210.0   ## metres from the middle to the rim
const RR := 62.0; const RIM := 10.0; const RC := Vector2(RR + RIM, RR + RIM)   ## its size, the paper round it, and its middle within the control
func _draw_radar() -> void:
	var R := RR; var c := RC; var p := w.player.p2(); var yaw := w.player.yaw if Settings.v.compass_turn else 0.0; var m: ShaderMaterial = disc.material; var sh := _sheet(m); var reach := RADAR if sh.size.x > 2000.0 else RADAR * 0.4; var k := R / reach; m.set_shader_parameter("at", (p - sh.position) / sh.size.x); m.set_shader_parameter("span", reach * 2.0 / sh.size.x); m.set_shader_parameter("yaw", yaw)
	var P := func(q: Vector2) -> Vector2: return (q - p).rotated(yaw) * k
	var pip := func(q: Vector2, r: float, col: Color, shape := 0) -> void: var v: Vector2 = P.call(q); if v.length() < R - 3.0: Hues.pip(radar, c + v, r, col, shape, 1.3)
	for i in Data.ERGS.size(): var v: Vector2 = P.call(Data.erg_center(i)); var r: float = Data.ERGS[i].r * k; if v.length() < R + r: _ring(c, v, r, R, Color(UI.SPICE, 0.9 if w.claims[i] else 0.4))
	if w.st.techs.has("thumpers"): for q in w.terrain.deeps: var v: Vector2 = P.call(q); var r := Data.DEEP_R * k; if v.length() < R + r: _ring(c, v, r, R, UI.WATER)
	for o in w.terrain.ores: if _known(o.pos): pip.call(o.pos, 3.0, Color(Data.ITEMS[o.item].color).lightened(0.25))
	var home: Factory.B = w.fac.home(); if home: pip.call(home.center(), 5.0, UI.BONE)
	var lurks: Feature = w.feature("wrath")
	for e in w.ents.view.values(): if e.sub != "young" and not lurks.hides(e): pip.call(e.pos, 4.5 if e.kind == "worm" else 2.6, UI.SPICE if e.kind in FRIENDS else (UI.GOOD if e.kind == "guard" else UI.BAD), _shape(e.kind))
	for id in seen(): if id != w.my_id: var q: Vector3 = w.ents.people[id].pos; pip.call(_level(Vector2(q.x, q.z)), 3.0, UI.EYES)
	var on_disc := func(q: Vector2) -> Vector2: var v: Vector2 = P.call(q); return c + v if v.length() < R - 3.0 else Vector2.INF
	for f: Feature in w.features.values(): f.map(radar, on_disc)
	var g := goal(); if g: var v: Vector2 = P.call(g[0]); var far := v.length() > R - 8.0; var at := c + v.limit_length(R - 8.0); var b := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005); radar.draw_circle(at, 4.0, UI.SPICE, true, -1, true); radar.draw_arc(at, 6.0 + 5.0 * b, 0, TAU, 24, Color(UI.SPICE, 0.9 - 0.8 * b), 1.5, true); if far: var d := v.normalized(); radar.draw_colored_polygon(PackedVector2Array([c + d * (R - 1.0), c + d.rotated(0.09) * (R - 8.0), c + d.rotated(-0.09) * (R - 8.0)]), UI.SPICE)
	if _arc: var t := clampf(w.st.threat / 100.0, 0.0, 1.0); radar.draw_arc(c, R + RIM * 0.6, -PI * 0.5, -PI * 0.5 + TAU * t, 64, UI.INK, 6.0, true); radar.draw_arc(c, R + RIM * 0.6, -PI * 0.5, -PI * 0.5 + TAU * t, 64, UI.BAD if t >= 0.75 else UI.SPICE, 4.0, true)   # the serpent comes round the rim
	var me := PackedVector2Array(); for q in [Vector2(0, -7), Vector2(5, 6), Vector2(0, 3), Vector2(-5, 6), Vector2(0, -7)]: me.append(c + q.rotated(yaw - w.player.yaw))
	radar.draw_colored_polygon(me.slice(0, 4), UI.BONE); radar.draw_polyline(me, UI.INK, 1.2, true)
## The part of a circle that lies on the radar.
func _ring(c: Vector2, v: Vector2, r: float, R: float, col: Color) -> void:
	var last := Vector2.INF
	for i in 41:
		var q := v + Vector2.from_angle(i * TAU / 40.0) * r; if q.length() < R - 1.0 and last.is_finite(): radar.draw_line(c + last, c + q, col, 1.3, true)
		last = q if q.length() < R - 1.0 else Vector2.INF

## Who may be shown on radar and map: everybody but those who hide from you.
func seen() -> Array: return w.ents.people.keys().filter(func(id): return not w.hidden(id))

const FRIENDS := Data.DRIVEN + ["wreck", "chariot", "ark"]   ## what goes on the maps in the colour of your own things
## Your own action changed something: show it now, not at the next update.
func refresh() -> void: _state()

## Pilot of the airlifter: what the use key does now, and how far away the giant hangs.
func _lift_hint(e: Dictionary) -> String:
	var t := "{throttle} throttle     {climb} climb     {descend} descend     "; var y: float = e.x - w.terrain.height(e.pos.x, e.pos.y)
	if e.hopper: var g: Dictionary = w.ents.view.get(int(e.hopper), {}); return t + ("{use} set it down" if y < 4.0 else "%d m up" % y) + "\nCarrying the %s" % g.get("sub", "") if e.get("dock", 0.0) >= 1.0 else "Hooking on"
	var under: Dictionary = w.ents.beneath(e); if under: return t + "{use} hook the %s" % under.sub
	var near: Dictionary = w.ents.nearest_giant(e.pos)
	return t + ("{use} get out" if y < 2.0 else "land first") + ("\n%s %d m away" % [String(near.sub).capitalize(), near.pos.distance_to(e.pos)] if near and near.pos.distance_to(e.pos) < 400.0 else "")
const RIDING := "Look to steer     {rein} hold it back     {use} leap off"   ## also with somebody in its belly, see Jonah
func _hint() -> void:
	var p := w.player; var t := ""; var sit := true; var k := []; var tips := []
	var f := w.busy(); if f and (p.build == "" and not p.removing or f.id in ["copy", "clear"]): t = f.hint()
	if t != "" or w.playing() or p.within: pass
	elif p.dead: t = "     ".join([["tech_harvester", "research"], ["sell", "market"], ["reach", "map"], ["feed_hub", "stores"]].filter(func(q): return at_step(q[0]) and not (Pad.on and q[1] != "map")).map(func(q): return "{%s} %s" % [q[1], q[1]]))   # what others go on with
	elif p.on < 0 or p.bound or p.guide.is_valid() or p.tumbling: pass
	elif p.build != "": t = "{hit} place     {turn} rotate     %s{done} done%s%s\n%s" % [w.feature("trowel").build_hint(), "     {favourite} favourites" if Favourites.some() and not Pad.on else "", w.feature("trowel").hand_hint(), Data.BUILDINGS[p.build].name + w.ghost_word()]
	elif p.removing: t = "{hit} take down     %s{remove} done" % ("" if p.decked() else "{swap} pick up     ")
	elif p.sky.on(): t = "%s     {build} build     {remove} take down     {overview} back" % ("{ls} fly     {jump} up     {sneak} down" if Pad.on else "{walk} fly     {jump} up     {descend} down     hold {tilt} look around")
	elif p.vehicle and w.ents.view.get(p.vehicle, {}).get("kind", "") == "airlifter": t = _lift_hint(w.ents.view[p.vehicle])
	elif p.vehicle and p.rests(w.ents.view.get(p.vehicle, {})): t = "{use} get out\nRests for another " + UI.clock(w.feature("sabbath").rest)
	elif p.vehicle and w.feature("wrath").holds(p.vehicle): var left: float = w.feature("wrath").left(p.vehicle); t = "{use} get out" + ("\nChains " + UI.clock(left) if left < INF else "")
	elif p.vehicle: var e: Dictionary = w.ents.view.get(p.vehicle, {}); t = ("{dig} %s     %s%s{use} get out\nHopper %d / %d" % ["stop digging" if p.dig else "dig", "{auto} autopilot     " if w.st.techs.has("autopilot") else "", "{lifter} cherub     " if Data.GIANTS.has(e.sub) else "", e.get("hopper", 0), _harv(e).cap] if e.get("kind", "") == "harvester" else "{throttle} throttle     {climb} climb     {descend} descend     {use} land")
	elif p.worm: t = RIDING
	elif p.aboard() and not p.decked(): t = "{use} step off     {stores} the hold" if w.feature("flood").sits() else "{use} get off"
	elif p.dives(): t = "{sneak} dive     {jump} %s     {roll} dash" % ("rise" if p.gait.dived() else "leap")
	elif p.clings(): t = "{jump} leap off     {sneak} let go"
	elif p.weapon == 1: t = "{hit} cut     hold {hit} slow blade     {guard} guard     {roll} dash     {swap} put away"
	elif not at_step("sift"): sit = false; t = "{walk} walk     {run} run     {jump} jump"
	else:
		sit = false; for q in [["miner", "build"], ["tech_harvester", "research"], ["sell", "market"], ["reach", "map"], ["feed_hub", "stores"], ["ore", "dye"], ["miner", "overview"], ["feed_hub", "tablets"], ["harvester", "swap"]]:
			if at_step(q[0]) and not (Pad.on and q[1] in ["research", "market", "stores", "tablets"]): k.append([q[1], "{%s} %s" % [q[1], {overview = "from above", swap = "jawbone" if Pad.on and p.weapon == 2 and w.has_gear("jawbone") else "sword"}.get(q[1], q[1])]])
		if w.st.techs.has("thumpers") and p.on == 0 and (w.fac.horn_anywhere or not w.terrain.is_rock(p.pos.x, p.pos.z)): k.append(["plant", "{plant} ram's horn"])
		t = "     ".join(k.map(func(q): return q[1]))
	if t != "" and (p.build != "" or p.removing or f != null and f.id == "trowel"): t = w.feature("undo").hinted(t)
	if f == null and p.hands() and not w.playing() and p.build == "" and not p.removing: for q: Feature in w.features.values(): var tip := q.tip(); if tip: tips.append(tip); t += ("     " if t else "") + tip
	if Pad.held("more"): t = "{research} research     {market} market     {stores} stores" + ("" if p.idle() else "     {gesture} gestures") + ("" if p.idle() else "     {dye} dye     {tablets} tablets     {trowel} trowel") + ("     {games} games" if w.resting() else "") + ("     {talk} talk" if Net.online else "") + ("     {vote} vote" if w.feature("votes").asks() else ("     {tongue} tongue of angels" if Net.online else "")) + ("     {chat} say something" if Net.online else "")
	var more: bool = Pad.held("more"); hint.only = _keys_seen(t, sit, k, tips) if not (whole() or p.dead or more) else (Pad.held_row(t) if more else null)
	_sill(w.player.cab.on); hint.room = root.size.x * 0.5 - (vit.size.x * 0.5 if vit.visible and vit.anchor_left > 0.0 else 0.0) - 66.0; hint.text = t; hint_box.visible = hint.shows() != "" and not (Pad.on and Pad.root())
## What of the keys is to be seen. A row for a situation shows for `SHOW` seconds when its keys change, then only what follows in a
## second line, which says how things are. Of the usual row each key stays until it has been used a few times. What is here and now always shows.
func _keys_seen(t: String, sit: bool, k: Array, tips: Array) -> Variant:
	if not sit:
		_sit = ""; _faded = 1.0; if not at_step("sift"): return null
		return "     ".join(k.filter(func(q): return not Settings.learnt(q[0])).map(func(q): return q[1]) + tips)
	var rows := t.split("\n", true, 1); var which := "".join(_in_braces.search_all(rows[0]).map(func(m): return m.get_string()))
	if which != _sit: _sit = which; _sit_t = SHOW
	if _sit_t > -FADE: return null
	return "     ".join(([rows[1]] if rows.size() > 1 else []) + tips)
const SHOW := 7.0; const FADE := 0.6; var _in_braces := RegEx.create_from_string("\\{\\w+\\}")
## The row on its way out, every frame.
func _fade_keys(dt: float) -> void:
	_faded = 1.0; if _sit == "" or _sit_t <= -FADE: return
	_sit_t -= dt
	if _sit_t <= -FADE: _hint()
	elif _sit_t < 0.0 and hint.only == null and not (whole() or w.player.dead) and not "\n" in hint.text: _faded = 1.0 + _sit_t / FADE
func _harv(e: Dictionary) -> Dictionary: return Data.GIANTS[e.sub] if Data.GIANTS.has(e.get("sub", "")) else Data.HARVESTER[2 if w.st.techs.has("harvester3") else (1 if w.st.techs.has("harvester2") else 0)]

func _process(dt: float) -> void: Probe.go(); _frame(dt); Probe.lap("hud")
func _frame(dt: float) -> void:
	if frozen: w.feature("chronicles").still(dt)
	if frozen and not _may(): _freeze(false)   # opened to others from the menu
	elif waits and not frozen and _may(): _freeze(true); if tab == "pause": _rebuild()
	if cur and cur.jobs: _fill(cur, FILL_US)
	if _late and not _pressed() and not _boarded(): var here: bool = _late == tab and win != null; _late = ""; if here: _rebuild()
	if nxt: _fill(nxt, FILL_US); if nxt.jobs.is_empty() and not _pressed(): var e := nxt; nxt = {}; _show(e, false)
	var s := w.st; shown_ext = lerpf(shown_ext, s.ext, 1.0 - exp(-dt * 3.0)); shown_credits = lerpf(shown_credits, s.credits, 1.0 - exp(-dt * 6.0)); counter.text = Data.fmt(roundf(shown_ext)); credits.text = UI.short(shown_credits) if shown_credits > 99999 else Data.fmt(shown_credits)
	var t: Dictionary = w.player.target; prompt.visible = t.has("text") and win == null and w.player.build == "" and not (w.player.weapon == 1 and t.get("use", "") == "panel" and false); prompt_g.visible = prompt.visible and t.has("bar"); if prompt_g.visible: prompt_g.value = t.bar
	if prompt.visible: var keys: bool = t.text.contains("{"); prompt_l.visible = not keys; prompt_s.visible = keys; prompt_l.text = "" if keys else t.text; prompt_s.text = t.text if keys else ""; var can: bool = t.has("use") and t.use != "" or w.player.box_t > 0.0; prompt_k.text = Binds.name_of("use"); prompt_k.visible = can and not Pad.on; prompt_b.visible = can and Pad.on; _cost(t.get("cost", {}))
	var off := beside(prompt, Vector2(0, 44)) if w.player.sky.points() else Vector2(0, 84); prompt.offset_left = off.x; prompt.offset_right = off.x; prompt.offset_top = off.y; prompt.offset_bottom = off.y; prompt_g.position = main.size * 0.5 + off + Vector2(-90, 46)
	readout.frame(self, off, dt); _no(dt)
	overlay.visible = not covered and not still and (win == null or tab != "likeness"); if win and tab == "likeness" and not _foot(): close()
	if _done_t > 0.0: _done_t -= dt; if _done_t <= 0.0: _card_now(); UI.appear(obj_card, Vector2(-20, 0))
	if Engine.get_process_frames() % 2 == 0: radar.queue_redraw()
	bare.text = Pad.held_row("{bare} hide all" if Settings.v.hud == 1 else "{bare} show all")
	if whole() != _whole: _whole = whole(); _state()
	if _why_t > 0.0: _why_t -= dt; if _why_t <= 0.0: _unfold()
	_fade_keys(dt); silent.visible = Net.unanswered(); _talkers(Voice.speaking()); overlay.queue_redraw(); main.visible = win == null and not covered and not still; radar.visible = main.visible; right.visible = main.visible or not still and win and tab != "likeness" and win.size.x * win.scale.x <= root.size.x - 2.0 * W_ + 16.0; dead_box.visible = w.player.dead; if w.player.dead: dead_l.text = "DUST THOU ART   %d" % ceilf(w.my_stat()[4])
	_follow_map(dt); _breathe(dt); if Engine.get_process_frames() % 10 == 0: _hint()
	perf.visible = Settings.v.stats; if perf.visible: perf.text = "%d fps   frame %.1f ms   script %.2f ms   sim %.2f ms\n%d draws   %.2f M tris   %d streams   scale %d %%" % [Engine.get_frames_per_second(), 1000.0 / maxf(1, Engine.get_frames_per_second()), w.frame_ms, Net.sim_ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, w.fac.belts, (Settings.scene if Settings.scene else get_viewport()).scaling_3d_scale * 100]

## Why what is in your hands cannot go where you aim: a plate just under the crosshair, or beside the pointer from above. It stays a moment
## when the reason goes, so that it does not flicker while you sweep over the ground. Made once.
var no_plate := UI.tag(Vector4(12, 6, 14, 7)); var no_l := UI.label("", 15, UI.BAD, "body", 700); var no_sign := UI.mark("choose", 18, UI.BAD)
const NO_STAY := 0.15; var _no_t := 0.0; var _jolt := 0.0
## It would not go: the plate shakes.
func jolt() -> void: _jolt = 0.3
func _no(dt: float) -> void:
	var p := w.player; var f: Feature = w.busy(); var t := ""
	if p.build != "": t = p.why
	elif f: t = f.refusal()
	_jolt = maxf(0.0, _jolt - dt)
	if p.dead or p.build == "" and f == null: _no_t = 0.0   # nothing in your hands: it goes at once
	elif t != "":
		_no_t = NO_STAY
		if t != no_l.text: no_l.text = t
	else: _no_t -= dt
	no_plate.visible = _no_t > 0.0; if not no_plate.visible: return
	no_sign.modulate = UI.BAD; var s := no_plate.get_combined_minimum_size(); var at := main.size * 0.5 + Vector2(-s.x * 0.5, 24)   # under the middle of the ghost
	if p.sky.points(): at = p.sky.point() + Vector2(22, -s.y * 0.5)
	var card: Control = f.refusal_card() if f and p.build == "" else null; if card and Rect2(at, s).intersects(Rect2(card.position, card.size)): at = Vector2(card.position.x, card.position.y + card.size.y + 6.0)
	no_plate.size = s; no_plate.position = at.clamp(Vector2(8, 8), (main.size - s - Vector2(8, 8)).max(Vector2(8, 8))).round() + Vector2(sin(_jolt * 60.0) * 5.0 * _jolt / 0.3, 0)

## What it takes, behind the words of a prompt.
func _cost(c: Dictionary) -> void:
	prompt_c.visible = not c.is_empty(); if c.is_empty(): return
	var now := "%s %s" % [c, w.cant_afford(c)]; if now == _costs: return
	_costs = now; for q in prompt_c.get_children(): q.queue_free()
	prompt_c.add_child(UI.cost(c, w.stock()))

## Where something that hangs from the middle of the picture has to go to stand by the pointer instead, and whole.
func beside(c: Control, by: Vector2) -> Vector2:
	var mid := main.size * 0.5; var s := c.size; var o := w.player.sky.point() - mid + by; var x := s.x * 0.5 if c.grow_horizontal == Control.GROW_DIRECTION_BOTH else 0.0; var y := s.y * 0.5 if c.grow_vertical == Control.GROW_DIRECTION_BOTH else 0.0
	return Vector2(clampf(o.x, x - mid.x + 8.0, maxf(mid.x + x - s.x - 8.0, x - mid.x + 8.0)), clampf(o.y, y - mid.y + 8.0, maxf(mid.y + y - s.y - 8.0, y - mid.y + 8.0)))
func _draw_overlay() -> void:
	var c := overlay.size * 0.5; var p := w.player; var dye = w.feature("dye"); var dyes: bool = dye != null and dye.held; if dyes: _draw_dye(c, dye)
	elif win == null and not p.dead and not p.vehicle and not (p.sky.points() and not p.sky.turns): var o := p.sky.point(); overlay.draw_circle(o, 3.4, Color(UI.INK, 0.45), true, -1, true); overlay.draw_circle(o, 2.0, UI.BONE, true, -1, true); if p.lmb or p.weapon == 1 or p.build != "" or p.removing: overlay.draw_arc(o, 9, 0, TAU, 32, Color(UI.BONE, 0.18 if not p.lmb else 0.6), 1.2, true)
	if p.lmb and p.weapon == 1 and not dyes: overlay.draw_arc(c, 13, -PI / 2, -PI / 2 + TAU * clampf(p.lmb_t / 0.24, 0, 1), 32, UI.SPICE, 2.0, true)
	var yaw := p.yaw
	for e in w.ents.view.values() if not p.within else []:
		if e.kind == "worm" and not Brood.ours(e.sub) and e.state in ["approach", "emerge"] or e.kind == "enemy" and e.sub != "works" and e.id % 4 == 0 and not w.feature("wrath").hides(e) and not w.feature("strongholds").hides(e):
			var d: Vector2 = e.pos - Vector2(p.pos.x, p.pos.z); var a := atan2(d.x, d.y) - yaw; var dir := Vector2(sin(a), cos(a)); dir = Vector2(-dir.x, -dir.y) if false else Vector2(d.rotated(yaw).x, d.rotated(yaw).y).normalized(); var col := UI.BAD if e.kind == "enemy" else UI.SPICE; var R := 150.0 if e.kind == "worm" else 170.0; var q := c + dir * R
			overlay.draw_arc(c, R, dir.angle() - 0.11, dir.angle() + 0.11, 12, Color(col, clampf(1.3 - d.length() / 320.0, 0.15, 0.95)), 3.0 if e.kind == "worm" else 2.0, true); if e.kind == "worm": _word(q + dir * 24 + Vector2(0, 5), "%d m" % d.length(), 14, col)
	if dyes: return   # marks stand on the world and would be taken for its colours
	var cam := p.cam; for m in _marks(): if not cam.is_position_behind(m[0]): var q := cam.unproject_position(m[0]); if Rect2(Vector2.ZERO, overlay.size).has_point(q): _stake(q, m[2], 4.5); _word(q + Vector2(0, 20), _mark(m), 13, m[2])
	var ch = w.feature("chariots"); if ch and not p.idle(): for q in ch.says(): if not cam.is_position_behind(q[0]): _word(cam.unproject_position(q[0]), q[1], 14, UI.BAD)
	if not p.within: _draw_goal(c); _draw_stuck()
func _mark(m: Array) -> String: return m[1] if w.player.within else "%s  %d m" % [m[1], m[0].distance_to(w.player.pos)]
## Holding the dye: a ring round the pixels it reads, see dye_eye.gd, and over it a drop of what your robe will be.
func _draw_dye(c: Vector2, dye: Feature) -> void:
	var r := maxf(11.0, (DyeEye.N * 0.71 + 3.0) / overlay.get_viewport().get_final_transform().get_scale().x); overlay.draw_arc(c, r, 0, TAU, 40, Color(UI.INK, 0.6), 4.0, true); overlay.draw_arc(c, r, 0, TAU, 40, UI.BONE, 1.6, true)
	if not dye.known: return
	var o := c - Vector2(0, r + 13.0); var v := PackedVector2Array([o + Vector2(0, -17)]); for i in 21: v.append(o + Vector2.from_angle(lerpf(-0.55, PI + 0.55, i / 20.0)) * 9.0)
	v.append(v[0]); overlay.draw_polyline(v, Color(UI.INK, 0.6), 5.0, true); overlay.draw_colored_polygon(v.slice(0, -1), dye.colour); overlay.draw_polyline(v, UI.BONE, 1.8, true)
## Letters and marks that stand on the desert itself: always with a dark edge, or bright sand swallows them.
func _word(at: Vector2, t: String, px: int, c: Color) -> void:
	var fo := UI.font("body", 600); var z := fo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px); var o := Vector2(clampf(at.x - z.x * 0.5, 12, overlay.size.x - z.x - 12), at.y); overlay.draw_string_outline(fo, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(UI.INK, 0.85)); overlay.draw_string(fo, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
func _stake(q: Vector2, c: Color, r: float) -> void:   # a survey stake: cut square on top, the point at the place
	for k in [[2.0, Color(UI.INK, 0.8)], [0.0, c]]: var e: float = r + k[0]; overlay.draw_colored_polygon(PackedVector2Array([q + Vector2(-e, -e), q + Vector2(e, -e), q + Vector2(e, 0), q + Vector2(0, e * 1.3), q + Vector2(-e, 0)]), k[1])
## The mark of a gate: [where, the foot of its stem]. As long as the gate is in the picture the mark is lowered rather than let out of the
## middle of it: a leap to the edge, just when you steer for the gate, says that it is somewhere else. The foot is INF when it is not.
func _gate_mark(g: Array, d: float) -> Array:
	var cam := w.player.cam; var at := w.terrain.at(g[0]); var low := at + Vector3.UP * 2.0; var top := at + Vector3.UP * (float(g[2]) + 14.0 * smoothstep(25.0, 90.0, d)); var room := _room(); var lid: float = w.feature("games").lid() + 28.0   # clear of the plate with the time
	if lid > room.position.y: room.size.y = maxf(1.0, room.end.y - lid); room.position.y = lid
	if cam.is_position_behind(low) or cam.is_position_behind(top): return [Vector2.INF, Vector2.INF]
	var foot := cam.unproject_position(low); return [cam.unproject_position(top).clamp(room.position, room.end), foot] if Rect2(Vector2.ZERO, overlay.size).has_point(foot) else [Vector2.INF, Vector2.INF]
## Where a mark can hang without lying under a card.
func _room() -> Rect2: return Rect2(Vector2(70, 230), (overlay.size - Vector2(390, 400)).max(Vector2.ONE))
## The next step's place: a mark over it, or at the edge of the picture when you look elsewhere.
func _draw_goal(c: Vector2) -> void:
	var g := goal(); if g.is_empty() or win != null or w.player.dead: return
	var p := w.player; var cam := p.cam; var d: float = (g[0] as Vector2).distance_to(p.p2()); var to := _where(Data.OBJECTIVES[w.obj[0]].get("to", "")) if way == "" and not w.playing() and not _led else []
	if to:   # dots that run from one to the other, the way the goods will
		var a: Vector2 = g[0]; var b2: Vector2 = to[0]; var n := int(clampf(a.distance_to(b2) / 2.2, 3, 40)); var k0 := fmod(Time.get_ticks_msec() * 0.0016, 1.0)
		for i in n: var k := (i + k0) / n; var g3 := w.terrain.at(a.lerp(b2, k)) + Vector3.UP * 1.1; if not cam.is_position_behind(g3): overlay.draw_circle(cam.unproject_position(g3), clampf(90.0 / g3.distance_to(cam.global_position), 1.5, 5.0), Color(UI.SPICE, 0.9 * sin(k * PI)), true, -1, true)
	if d < 5.0: return
	var far := smoothstep(25.0, 90.0, d) if g.size() > 2 else 0.0   # a gate behind trees has to be found at a glance and at speed: its mark stands over them on a stem
	var room := _room(); var q := Vector2.INF; var foot := Vector2.INF; if g.size() > 2: var m := _gate_mark(g, d); q = m[0]; foot = m[1]
	else: var at := w.terrain.at(g[0]) + Vector3.UP * clampf(d * 0.04, 2.6, 9.0); if not cam.is_position_behind(at): q = cam.unproject_position(at)
	var t := Time.get_ticks_msec() * 0.001
	if not q.is_finite() or not foot.is_finite() and not room.has_point(q):
		var v := (Vector2(g[0].x - p.pos.x, g[0].y - p.pos.z)).rotated(p.yaw); v = Vector2(v.x, v.y * 0.6).normalized(); if absf(v.x) < 0.02: v.x = 0.02
		var f := minf(room.size.x * 0.5 / absf(v.x), room.size.y * 0.5 / maxf(absf(v.y), 0.001)); q = room.get_center() + v * f; overlay.draw_colored_polygon(PackedVector2Array([q + v * 24.0, q + v * 14.0 + v.orthogonal() * 7.0, q + v * 14.0 - v.orthogonal() * 7.0]), UI.SPICE)
	elif far > 0.0: for k in [[7.0, UI.INK], [3.0, UI.SPICE]]: overlay.draw_line(q, foot, Color(k[1], far * 0.85), k[0], true)
	var b := fmod(t * 0.7, 1.0); var z := lerpf(1.0, 2.4, far); overlay.draw_arc(q, (7.0 + 12.0 * b) * z, 0, TAU, 32, Color(UI.SPICE, 0.7 * (1.0 - b)), 1.5 * z, true); _stake(q, UI.SPICE, 7.0 * z)
	var say := "%s  %d m" % [g[1], d]; if g.size() < 3: _word(q + Vector2(0, 32), say, 15, UI.BONE); return
	var px := int(lerpf(15.0, 24.0, far)); _word(q + Vector2(12.0 * z + UI.font("body", 600).get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, px * 0.3), say, px, UI.BONE)   # beside it: over it stands the plate, under it the stem
## Machines near you that stand still show what they lack.
func _draw_stuck() -> void:
	if win != null or w.playing(): return
	if w.fac.rested: w.feature("switches").signs(overlay)
	if w.stuck: for s in signs():
		var q: Vector2 = s[0]; var a: float = s[1]; var why: int = s[2]; overlay.draw_circle(q, 15.0, Color(UI.BAD, a), true, -1, true); overlay.draw_circle(q, 13.0, Color(UI.PIT, 0.95 * a), true, -1, true)
		if why > 0: UI.good(overlay, Data.KEYS[why], Rect2(q - Vector2(10, 10.5), Vector2(20, 20)), a)
		elif why == -1:
			for i in 3: overlay.draw_rect(Rect2(q + Vector2(-6, -6 + i * 5), Vector2(12, 3)), Color(UI.BONE, a))   # stacked up to the brim
		else: overlay.draw_string(UI.font("body", 700), q + Vector2(-3 if why == -3 else -7, 6), "?" if why == -3 else ("→" if why == -2 else "…"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UI.BONE, a))
## Twelve of them at most, those in the picture: [where on screen, how clear, why].
func signs() -> Array:
	var cam := w.player.cam; var l := []; var room := Rect2(Vector2.ZERO, overlay.size).grow(20.0)
	for id in w.stuck:
		var b: Factory.B = w.fac.all.get(id); if b == null or not b.data.has("xf") or w.stuck[id] == -7: continue   # a whole winter long: no sign, look at it and it says so
		var at: Vector3 = b.data.xf.origin + Vector3.UP * (Data.TOP.get(b.type, 2.0) + 1.0); var d := at.distance_to(cam.global_position); if d > 42.0 or cam.is_position_behind(at): continue
		var q := cam.unproject_position(at); if room.has_point(q): l.append([q, clampf(1.5 - d / 32.0, 0.0, 1.0), w.stuck[id]])
		if l.size() >= 12: break
	return l
## Why one on autopilot stands still, "" while it works.
func _halt(e: Dictionary) -> String:
	var own: String = w.feature("orders").halts(e); if own: return own
	if e.state == "wait": return "No room to unload" if w.fac.home() or w.fac.of("pad") else "Needs a harvester pad"
	return "No manna left on your fields" if e.state == "idle" and e.x <= 0.0 else ""
## Why nobody's harvester does nothing, "" for all others.
func halted(e: Dictionary) -> String:
	if e.kind != "harvester" or e.driver or w.feature("wrath").chained.has(e.id): return ""
	return _halt(e) if e.auto else "Hopper full" if e.hopper >= _harv(e).cap * 0.98 else ""
## What stands on the world with its name. In a belly nothing does but those who sit there with you.
func _marks() -> Array:
	var r := []; if w.playing(): _people(r); return r   # only what counts in the game
	if w.player.within: _people(r); return r.filter(func(m): return m[3] == w.player.on)
	var p := w.player.pos; var home: Factory.B = w.fac.home(); if home and home.center().distance_to(w.player.p2()) > 90.0: r.append([w.terrain.at(home.center()) + Vector3.UP * (26.0 if home.type == "hub" else 9.0), home.def.name, UI.BONE])
	for e in w.ents.view.values(): var why := halted(e); if why: r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 9, e.pos.y), why, UI.SPICE])
	var old := w.ents.view.values().any(func(e): return e.sub == "old" and e.state == "approach"); var pick := w.ents.pick()
	for e in w.ents.view.values(): if Data.GIANTS.has(e.sub) and not w.ents.aloft(e) and (e.x > 1.0 or old and not w.terrain.is_rock(e.pos.x, e.pos.y)): r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 24, e.pos.y), "Waits for the cherub" if e.x > 2.5 else ("Cherub %d s" % ceilf((e.x - 1.0) * Data.AIRLIFTER.wait) if e.x > 1.0 else (Pad.say("{lifter} calls the cherub") if e == pick else e.sub.capitalize())), UI.BAD if old else UI.SPICE])
	for f: Feature in w.features.values(): r.append_array(f.marks())
	_people(r); return r
func _people(r: Array) -> void:
	for s in w.st.players: if s[0] != w.my_id and w.ents.people.has(s[0]) and w.ents.over.get(s[0], [0]) and not w.hidden(s[0]): var o: Array = w.titles.get(s[0], [s[1], 1.4 if EntView.lies(w.ents.people[s[0]]) else 2.3, UI.EYES]); r.append([w.ents.people[s[0]].get("at", Vector3.ZERO) + Vector3.UP * o[1], o[0], o[2], w.ents.people[s[0]].on])

# ---------------------------------------------------------------- messages
func on_message(m: String, d: Variant) -> void:
	match m:
		"state": _state()
		"toast": toast(d[0], d[1], d[2] if d.size() > 2 and d[2] is Vector2 and d[2].is_finite() else Vector2.INF)
		"chat": toast("%s   %s" % [d[0], d[1]], "chat")
		"prophecy": prophecy(d)
		"finale": finale(d)
		"obj": _card_now()
func toast(t: String, kind := "info", at := Vector2.INF) -> void:
	w.feature("tidings").put(t if kind == "chat" else Pad.say(t), kind, at)
	if kind == "worm" and t.begins_with("SERPENT") or kind == "raid": Sfx.play("note"); big(t.get_slice(".", 0).get_slice(":", 0), t.get_slice("\"", 1) if kind == "raid" else (t.get_slice(": ", 1) if ": " in t else "Get to rock. Break your step."), UI.AMBER if kind == "worm" else UI.BAD, 3.0, true); return   # said once, large
	if kind != "chat": t = Pad.say(t)
	var c: Color = {good = UI.GOOD, bad = UI.BAD, worm = UI.SPICE, raid = UI.BAD, faith = UI.EYES}.get(kind, UI.STONE); var g := UI.Plate.new(Vector4(22, 6, 12, 7), {cut = Vector4(0, 9, 9, 0), bar = c, bar_w = 9.0}); var l := UI.label(t, 14, UI.BONE if c == UI.STONE else UI.BONE.lerp(c, 0.45), "body", 500); if l.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > 306.0: UI.wrap(l, 306)
	g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; g.add_child(l); toasts.add_child(g); if toasts.get_child_count() > (2 if kind != "chat" else 5): var old := toasts.get_child(0); toasts.remove_child(old); old.queue_free()
	g.modulate.a = 0.0; var a := g.create_tween(); a.tween_property(g, "modulate:a", 1.0, 0.2); a.tween_interval(5.0 if kind != "chat" else 10.0); a.tween_property(g, "modulate:a", 0.0, 0.6); a.tween_callback(g.queue_free); if kind != "info": Sfx.play({good = "good", bad = "bad"}.get(kind, "note"))
## One after the other, each for as long as it needs. now: a warning does not wait, and what it cut off is said again after it.
func big(t: String, sub: String, c := UI.BONE, hold := 4.5, now := false, sound := "") -> void:
	if banner.visible and _news and _news.is_running():
		if not now: _later.append([t, sub, c, hold, false, sound]); return
		if _said: _later.push_front(_said)
	_said = [] if now else [t, sub, c, hold]; if _news: _news.kill()
	if sound: Sfx.play(sound)   # with the words, however long they waited
	if is_instance_valid(_deed): _deed.visible = false   # one thing at a time under the lintel
	ban_t.text = t; ban_t.add_theme_color_override("font_color", c); ban_s.text = sub; banner.visible = true; banner.reset_size(); var y := maxf(top.size.y - 6.0, 64.0) if top.visible else 14.0; banner.position.y = -banner.size.y; Sfx.play("open", null, 0.5); _news = banner.create_tween(); _news.tween_property(banner, "position:y", y, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); _news.tween_interval(hold); _news.tween_property(banner, "position:y", -banner.size.y - 20.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN); _news.tween_callback(_news_over)
var _news: Tween; var _said := []; var _later := []; var _deed: UI.Plate
func _news_over() -> void:
	banner.visible = false; _said = []; if _later: big.callv(_later.pop_front())
func prophecy(l: int) -> void:
	if l >= Data.SUNG_RANK: Sfx.sing("throne")
	w.feature("tidings").put("%s. %s" % [Data.PROPHECIES[l].title, Data.PROPHECIES[l].text], "rank"); big(Data.PROPHECIES[l].title, Data.PROPHECIES[l].text, UI.BONE, 6.0, false, "prophecy"); if win: _rebuild.call_deferred()
func achievement(id: String) -> void: w.feature("tidings").put("%s. %s" % [Data.ACHIEVEMENTS[id].name, Data.ACHIEVEMENTS[id].desc], "deed"); ach_q.append(id); if not ach_busy: _next_ach()
## Deeds wait: not in the first ten minutes, not in a fight, not over other news.
func _calm() -> bool: return w.st.time >= 600.0 and quiet()
func quiet() -> bool:
	if toasts.get_child_count() > 0 or banner.visible or not w.st.raid.is_empty(): return false
	for e in w.ents.view.values(): if e.kind == "enemy" and e.sub != "works" and not w.feature("strongholds").hides(e) or e.kind == "worm" and not Brood.ours(e.sub) and e.state != "leave": return false
	return true
func _next_ach() -> void:
	if ach_q.is_empty(): ach_busy = false; return
	ach_busy = true; if not _calm(): get_tree().create_timer(3.0).timeout.connect(_next_ach); return
	Sfx.play("ach"); var d: Dictionary = Data.ACHIEVEMENTS[ach_q.pop_front()]; var g := UI.Plate.new(Vector4(14, 8, 20, 9), {cut = Vector4(11, 11, 11, 11)}); var r := UI.h(10); g.add_child(r); var e := UI.Ring.new(32); e.value = 1.0; e.color = UI.SPICE; e.text = "✦"; r.add_child(e); var c := UI.v(0); r.add_child(c); c.add_child(UI.label(d.name, 15, UI.AMBER, "body", 600)); c.add_child(UI.label(d.desc, 13, UI.DIM)); _deed = g; _pin(g, 0.5, 0, Vector2(0, maxf(top.size.y + 2.0, 68.0) if top.visible else 12.0), Vector2.ZERO); g.grow_horizontal = Control.GROW_DIRECTION_BOTH; UI.appear(g, Vector2(0, -30), 0.4); var t := g.create_tween(); t.tween_interval(4.2); t.tween_property(g, "modulate:a", 0.0, 0.5); t.tween_callback(func(): g.queue_free(); _next_ach())

# ---------------------------------------------------------------- windows
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventMouseButton) or not e.pressed or e.is_echo(): return
	if chat.visible: if e is InputEventKey and e.physical_keycode == KEY_ESCAPE: _chat(false)
	if chat.visible: return
	if win and _shelf() and Favourites.digit(e) >= 0: _shelf().press(Favourites.digit(e)); return
	var deed := Binds.action(e)
	match deed:
		"build", "research", "market", "map", "stores", "deeds", "tidings", "tongue", "chat", "bare", "picture", "find", "recipes": command(deed)
		"map_turn": if win and tab == "map" and not is_instance_valid(over): _turn_map()
		_: if Pad.EXTRA.has(deed) and Pad.EXTRA[deed][2]: command(deed)
	if e is InputEventKey: match e.physical_keycode:
		KEY_ESCAPE:
			if lift() or w.feature("tasks").unpick(): return
			if win: close()
			elif w.player.build != "" or w.player.removing or w.feature("trowel").out: w.player.set_build("")
			else: open("pause")
		KEY_F11: Settings.put("window", 0 if Settings.v.window else 1)
func command(a: String) -> bool:
	if still and not a in ["chat", "tongue", "talk", "vote", "bare", "picture"]: return true   # no window lies on the question
	Settings.learn(a)
	match a:
		"build" when w.player.idle() and tab != "build": pass   # nobody there to put it up
		"stores" when w.feature("flood").sits(): toggle("flood")
		"build", "research", "market", "map", "stores", "deeds", "tidings": toggle(a)
		"chat": _chat(true)
		"find":
			if not win or not _field(): command("build")
			if win and _field(): Search.type_in(_field())
		"recipes": w.feature("recipes").ask(UI.Chip.under(get_viewport()))
		"tongue": Voice.swap_tongue()
		"talk": pass   # Voice looks at the button itself
		"bare":   # what matters, everything, nothing. The last is not remembered
			if not root.visible: root.visible = true; Settings.put("hud", 0)
			elif Settings.v.hud == 0: Settings.put("hud", 1)
			else: root.visible = false
		"picture": if keep_picture(): toast("Picture saved")
		_: return w.command(a) != null
	return true

## A name that no picture has yet, also for two in the same second.
static func picture_path(dir := "user://shots") -> String:
	var t := int(Time.get_unix_time_from_system()); var p := "%s/%d.png" % [dir, t]; var i := 1
	while FileAccess.file_exists(p): i += 1; p = "%s/%d_%d.png" % [dir, t, i]
	return p
## What is on the screen, into a file.
func keep_picture() -> bool: DirAccess.make_dir_recursive_absolute("user://shots"); return get_viewport().get_texture().get_image().save_png(picture_path()) == OK
## The camera for pictures, while it is on.
func _lens() -> Feature: var f: Feature = w.features.get("lens"); return f if f != null and f.active else null

# ---------------------------------------------------------------- controller, see pad.gd
const ORDER := ["build", "research", "market", "map", "stores", "deeds"]
func pad_mode() -> String: return w.player.pad_mode()
func pad_let_go() -> void: w.player.pad_let_go()
func pad_do(a: String, press: bool, b := "") -> void:
	var cm := _lens()
	if cm:
		if press: cm.pad(a)
		return
	if a == "tongue" and press and w.feature("votes").command("vote"): return   # the same button, while there is something to answer. It leads to a plate, as the others lead to a window
	var mine := a in ORDER or a in ["chat", "bare", "picture", "pause", "talk", "tongue"]
	if not mine: w.player.pad_do(a, press, b); return
	if not press: return
	if a != "pause": command(a)
	elif win: close()
	elif not is_instance_valid(last): open("pause")
func pad_root() -> Control: return last if is_instance_valid(last) else over if is_instance_valid(over) else (win if win else aside)
var aside: Control   ## a plate of the picture itself that the controller moves through while no window is open
func lead(c: Control) -> void: aside = c; w.player.control = c == null and win == null and not chat.visible and not is_instance_valid(last) and not Con.shown()
## Keys and pointer as they should be by now: the console, which lay over all this, has gone.
func settle() -> void:
	var f = w.feature("beasts"); lead(aside); Pad.mouse(chat.visible or win != null or is_instance_valid(last) or f != null and f.busy()); if chat.visible and not Pad.on: chat.edit()
var over: Control   ## lies on the window until the next "back", whatever it is that closes windows
func lift() -> bool:
	if not is_instance_valid(over): return false
	over.queue_free(); over = null; Sfx.play("close"); return true
const UP := {settings = "pause", journal = "pause", crew = "pause", invite = "crew", rules = "crew"}   ## where "back" leads from there
func pad_back() -> void:
	if _lens(): _lens().stop(); return
	if is_instance_valid(last): _stay()
	elif lift() or w.feature("tasks").unpick(): return
	elif win == null: lead(null)
	elif UP.has(tab): open(UP[tab])
	else: close()
func pad_turn(d: int) -> void: if win and tab in ORDER: open(ORDER[posmod(ORDER.find(tab) + d, ORDER.size())])
const READS := ["deeds", "chronicles", "recipes", "tidings", "wiki"]   ## opened out of the menu they are only read, so the world goes on waiting. Whatever gives orders needs it to move
## Nobody else can be here, so the world may wait for you: while the menu is open, or until the controller is back.
static func alone() -> bool: return Net.sim != null and not Net.online
static func _may() -> bool: return alone() and not (is_instance_valid(Loading.now) and Loading.now.visible)   # the cover over a world being made could not lift
var waits := false   ## a window is open for which the world waits as soon as it may
func pad_lost() -> void:
	toast("Controller disconnected", "bad")
	if alone() and win == null and not is_instance_valid(last): open("pause")
var frozen := false
func _freeze(x: bool) -> void:
	if frozen != x: frozen = x; Net.halt = x; get_tree().paused = x; process_mode = Node.PROCESS_MODE_ALWAYS if x else Node.PROCESS_MODE_INHERIT
func _exit_tree() -> void: _freeze(false)
func _device() -> void:
	_state(); if aside and not Pad.on: lead(null)
	if Pad.on and chat.visible: _letters()
func _letters() -> void: Pad.type(chat, func(t): chat.text_submitted.emit(t), _chat.bind(false))
var chart := Chart.new()
## Stick: move about. Other stick: closer and farther.
func _pan(v: Vector2, z: float, dt: float) -> void:
	if v == Vector2.ZERO and z == 0.0: return
	if v != Vector2.ZERO: chart.move(v * dt * 460.0)
	if z != 0.0: chart.closer(exp(-z * dt * 2.0))
	_redraw_map()
func _redraw_map() -> void: for f in cur.live: if f.get_object() is Control: f.call()
## The keys that walk move the map, and it turns and goes along with you.
func _follow_map(dt: float) -> void:
	if not (win and cur.get("tab", "") == "map"): return
	var was := [chart.at, chart.yaw]; chart.yaw = wrapf(w.player.yaw, -PI, PI) if Settings.v.map_turn else 0.0; if chart.with_me: chart.find(w.player.p2())
	if was != [chart.at, chart.yaw]: _redraw_map()
	if is_instance_valid(over) or chat.visible or Con.shown() or Pad.on: return
	var on := func(a: String) -> float: return float(Binds.down(a))
	_pan(Vector2(on.call("right") - on.call("left"), on.call("back") - on.call("forward")).limit_length(), on.call("map_out") - on.call("map_in"), dt)
func _turn_map() -> void: Settings.put("map_turn", not Settings.v.map_turn)
func _chat(on: bool) -> void:
	chat.visible = on; chat.text = ""; w.player.control = not on and win == null; if on: chat.grab_focus()
	Pad.mouse(on or win != null); if on and Pad.on: _letters()
func toggle(t: String) -> void:
	if win and tab == t: close()
	else: open(t)
func open(t: String) -> void:
	if w.title: return
	if t == "market" and not w.fac.trading(): toast("Raise a trade mast first", "bad"); return
	var k := pick(); if t == "build" and Data.BUILDINGS.has(k): cat = Data.CATS.find(Data.BUILDINGS[k].cat)
	elif t == "market" and not at_step("ore"): market_tab = 0
	elif t == "market" and w.obj[0] == Data.step("harvester"): market_tab = 1
	elif t == "market" and w.obj[0] == Data.step("charter"): market_tab = 3
	if t == "pause" and win == null: w.feature("chronicles").glimpse()
	if w.cine: w.cine.stop()   # it lies over the window, and could not end by itself while the world waits
	if _lens(): _lens().stop()
	lift(); aside = null; chart.whole(); tab = t; w.player.control = false; w.player.lmb = false; waits = t == "pause" or UP.has(t) or (waits or frozen) and t in READS; _freeze(waits and _may())
	Pad.mouse(true); _rebuild(true); Sfx.play("open")
func open_machine(b: Factory.B) -> void:
	if b.kind == "stop": w.feature("chariots").open(b.id); return
	machine = b; open("machine")
func close() -> void:
	lift()
	if nxt: nxt.win.queue_free(); nxt = {}
	if cur: _put_away(cur); cur = {}; win = null
	waits = false; _freeze(false); aside = null; w.player.control = not Con.shown(); Pad.mouse(Con.shown()); Sfx.play("close"); Settings.save()
func on_build(_t: String) -> void: pass

## Windows with hundreds of parts take longer than a frame to make. So they are filled a few rows per frame, and the
## big ones are kept when closed and shown again if nothing they depend on has changed.
const KEEP := ["build", "research", "market", "map", "stores", "deeds", "garage", "airfield", "nest", "jetty", "workshop"]; const FILL_US := 2000
var cur := {}; var nxt := {}; var kept := {}; var _making := {}   ## {win, tab, slot, key, live, jobs, scroller, off, y, goes_on}. goes_on: takes the place of `cur` where it is scrolled to. nxt: replaces cur once it is full
func _slot() -> String: return "deck" if _on_deck() else "%s%d" % [tab, {market = market_tab, stores = stores_tab, build = cat}.get(tab, 0)]
## On the back of the Behemoth the build menu is one page of what may stand there.
func _on_deck() -> bool: return tab == "build" and (w.player.decked() or up_there)
var up_there := false   ## while loading: as if you stood there
func _key() -> String:
	var s := w.st; var t: int = s.techs.size()
	match tab:
		"build": return "%d%s%s" % [t, pick(), s.gifts.keys()]
		"research": return "%d,%d%s%s%s" % [t, s.level, pick(), s.psalms, w.mod("research") * w.gift("learn")]
		"map": return "%s%d%s" % [s.claims, s.level, _where_now()]
		"stores": return w.feature(STORES[stores_tab]).key() if stores_tab else "%d" % s.cap
		"garage", "airfield", "nest", "jetty": return _fleet_key()
		"workshop": return "%s%d,%d" % [Data.GEAR.keys().filter(w.has_gear), w.st.techs.size(), Binds.version]
		"deeds": return "%d" % Settings.achievements.size()
		"market":
			if market_tab == 1: return _fleet_key()
			if market_tab == 2: return "%d%s" % [s.level, s.contracts.map(func(c): return [c.on, c.item, c.n, c.house])]
			return "%s%d" % [s.claims, s.level] if market_tab == 3 else str(w.feature("years").now()) if market_tab == 0 else ""
	return ""
## Somebody else changed what this window shows. It is made anew once your button is up: a click or a pull under way would be lost with what it was on.
var _late := ""
func renew() -> void: _late = tab; if not _pressed(): _late = ""; _rebuild()
static func _pressed() -> bool: return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
func _rebuild(anim := false) -> void:
	if tab == "likeness" and cur and cur.tab == tab: return   # it looks after itself
	if _boarded(): _late = tab; return
	var t0 := Time.get_ticks_usec(); var slot := _slot(); var key := _key(); if nxt: nxt.win.queue_free(); nxt = {}
	if tab in KEEP and kept.has(slot) and kept[slot].key == key: _show(kept[slot], anim); return
	var e := {tab = tab, slot = slot, key = key, live = [], jobs = [], scroller = null, y = 0, goes_on = false}; _making = e; live = e.live; scroller = null; e.win = UI.frame(); e.win.set_meta("slot", slot); e.win.set_meta("keep", tab in KEEP); e.win.set_meta("turns", tab in ORDER); var c := UI.v(12); e.win.add_child(c); var sz := Vector2(1040, 640)
	match tab:
		"build": sz = Vector2(1152, 378); _build(c)
		"research": _research(c)
		"market": _market(c)
		"map": sz = Vector2(1192, 726); _map(c)
		"stores": sz = Vector2(1040 if stores_tab == 1 else 876, 604); _stores(c)
		"deeds": _deeds(c)
		"garage": sz = Vector2(940, 590); _garage(c)
		"airfield": sz = Vector2(940, 630); _airfield(c)
		"nest": sz = Vector2(940, 610); _nest(c)
		"jetty": sz = Vector2(940, 460); _jetty(c)
		"workshop": sz = Vector2(940, 610); _workshop(c)
		"machine": sz = Vector2(652, w.feature("flow").high(machine) if machine else 504.0); _machine(c)
		"pause": sz = Vector2(560, _pause(c))
		"likeness": sz = Vector2(616, 780); c.add_theme_constant_override("separation", 10); e.glass = Likeness.new(); e.glass.in_ = w; root.add_child(e.glass); e.glass.fill(c, e.win, close); w.player.glass = e.glass
		"crew": e.win.set_meta("back", "back"); sz = Vector2(720 if _owner() else 600, (226 if Online.world else 170) + 52 * (w.st.players.size() - 1)); _crew(c)
		"journal": e.win.set_meta("back", "back"); sz = Vector2(560, _journal(c))
		"invite": e.win.set_meta("back", "back"); sz = Vector2(632, _invite(c))
		"settings": e.win.set_meta("back", "done"); sz = Vector2(996, 684); settings_page(c, self, func(): open("pause"))
		"rules": e.win.set_meta("back", "back"); sz = Vector2(562, 122 + 55 * (Data.RULES.size() + Data.MEASURES.size())); _rules(c)
		_: var f := w.feature(tab); if f: sz = f.page_size(); f.draw_page(c)
	e.scroller = scroller; e.win.custom_minimum_size = sz; _pin(e.win, 0.5, 1.0 if tab == "build" else 0.5, Vector2(-sz.x * 0.5, -sz.y - 24 if tab == "build" else -sz.y * 0.5), sz, root); var k := minf(1.0, minf((root.size.x - 16.0) / sz.x, (root.size.y - 16.0) / sz.y)); e.win.scale = Vector2.ONE * k; e.win.pivot_offset = sz * Vector2(0.5, 1.0 if tab == "build" else 0.5);
	if tab == "likeness": e.win.pivot_offset.x = sz.x; e.win.anchor_left = 1.0; e.win.anchor_right = 1.0; e.win.offset_left = -sz.x - 24.0; e.win.offset_right = -24.0
	e.off = [e.win.offset_left, e.win.offset_top, e.win.offset_right, e.win.offset_bottom]
	var same: bool = not anim and not cur.is_empty() and cur.slot == slot; e.goes_on = same
	_fill(e, maxi(400, FILL_US - (Time.get_ticks_usec() - t0))); if same and e.jobs: e.win.visible = false; nxt = e   # the old one stays up until this one is complete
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
	if e.goes_on and is_instance_valid(cur.get("scroller")): e.y = cur.scroller.scroll_vertical   # only now: it may have been pulled while this one was made and waited
	e.goes_on = false; var here: bool = not cur.is_empty() and cur.slot == e.slot; var said: Array = Search.said(_field()) if here and cur.win != e.win and _field() else []
	if cur and cur.win != e.win: _put_away(cur)
	if tab in KEEP:
		if kept.has(e.slot) and kept[e.slot].win != e.win: kept[e.slot].win.queue_free()
		kept[e.slot] = e
	cur = e; win = e.win; live = e.live; scroller = e.scroller; win.process_mode = Node.PROCESS_MODE_INHERIT; win.visible = true; win.offset_left = e.off[0]; win.offset_top = e.off[1]; win.offset_right = e.off[2]; win.offset_bottom = e.off[3]
	for f in live: f.call()
	if e.win.has_meta("search"):   # what was typed is for one look through one page
		var find: LineEdit = e.win.get_meta("search")
		if said: Search.go_on(find, said)
		elif not here: Search.wipe(find)
	if anim: UI.appear(win)
	if e.y > 0 and scroller: scroller.set_deferred("scroll_vertical", e.y); e.y = 0
func _put_away(e: Dictionary) -> void:
	if e.has("glass"): w.player.glass = null; e.glass.queue_free()
	if kept.has(e.slot) and kept[e.slot].win == e.win: e.win.visible = false; e.win.process_mode = Node.PROCESS_MODE_DISABLED
	else: e.win.queue_free()
## While loading: makes a window completely, so that its letters and pictures are ready.
func rehearse(t: String) -> void: up_there = t == "deck"; tab = "build" if up_there else t; _rebuild(); _fill(cur, 1000000); _put_away(cur); cur = {}; win = null; up_there = false

func _head(c: Control, t: String, right: Control = null) -> void:
	var r := UI.head(c, t); if right: r.add_child(right)
	if UP.has(tab): r.add_child(UI.button("Back", func(): open(UP[tab])))
	r.add_child(UI.shut(close))
static func _count(t: String) -> Label: return UI.label(t, 16, UI.STAMP, "body", 600)
func _scroll(c: Control, body: Control, sz: Vector2) -> void: scroller = UI.scroll(body, sz); scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(scroller)

func _build(c: Control) -> void:
	var r := UI.h(8); var deck: Array = Deck.kinds() if _on_deck() else []
	if deck: var n := _count(""); _head(c, "Build", n); live.append(func(): n.text = "%d / %d" % [w.feature("village").deck.pieces(), Data.VILLAGE.pieces]); live.back().call()
	else: _head(c, "Build", UI.tabs(Data.CATS, cat, func(i): cat = i; _rebuild(), 13, true))
	var shelf := Favourites.new(self, r, deck if deck else Data.BUILDINGS.keys().filter(func(q): return Favourites.known(q) and (not Data.TROPHIES.has(q) or w.may_build(q))), _card); c.add_child(shelf); _making.win.set_meta("shelf", shelf); _making.win.set_meta("search", shelf.edit); live.append(shelf.refresh)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(1068, 194); sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.add_child(shelf.holder()); UI.bars(sc); c.add_child(sc)
	var all := deck if deck else Data.BUILDINGS.keys().filter(func(q): return Data.BUILDINGS[q].cat == Data.CATS[cat] and (not Data.TROPHIES.has(q) or w.may_build(q))); var first := pick()
	var known_ := func(q): return w.may_build(q)
	_rows(all.filter(func(q): return q == first) + all.filter(func(q): return q != first and known_.call(q)) + all.filter(func(q): return q != first and not known_.call(q)), func(k): _card(r, k, shelf))
## The card of one building, put into r.
func _card(r: Control, k: String, shelf: Favourites) -> Button:
	var d: Dictionary = Data.BUILDINGS[k]
	var ok: bool = w.may_build(k); var b := Button.new(); b.custom_minimum_size = Vector2(150, 176); b.focus_mode = Control.FOCUS_NONE; b.disabled = not ok; UI.faces(b, k == pick())
	b.tooltip_text = Data.about(k, w.covenant); var v := UI.v(4); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 10; v.offset_right = -10; v.offset_top = 8; v.offset_bottom = -8; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v); var ic := UI.icon(k, 88); if not ok: ic.modulate = Color(1, 1, 1, 0.35)
	v.add_child(ic); var n := UI.label(d.name, 14, UI.BONE if ok else Color(UI.DIM, 0.75), "body", 500); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(n)
	if ok: var co := UI.h(6); co.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(co); live.append(_price.bind(co, k)); _price(co, k)
	else: var l := UI.label(Data.TECHS[d.tech].name, 13, Color(UI.DIM, 0.75)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var pp: UI.Pips = w.feature("trowel").card_pips(k) if ok else null; if pp: b.add_child(pp); pp.position = Vector2((112.0 if not _on_deck() and Data.is_goal("build", k) else 142.0) - pp.size.x, 9); live.append(func(): pp.put(Tiers.rank(k, w.feature("trowel").build_tier(k))))
	if ok: b.pressed.connect(func(): take(k))
	if not _on_deck() and Data.is_goal("build", k): var g := UI.signed("goal", "", _aim.bind("build", k), false, true); g.custom_minimum_size = Vector2(30, 28); g.position = Vector2(114, 6); UI.box_free(g); b.add_child(g); b.set_meta("also", g); live.append(func(): var on := _goal_is("build", k); g.tooltip_text = "Drop goal" if on else "Set goal"; g.modulate = UI.AMBER if on else Color(1, 1, 1, 0.45)); live.back().call()
	shelf.dress(b, k); r.add_child(b); return b
## The search field of the window that is open, or null.
func _field() -> LineEdit: return cur.win.get_meta("search") if cur and cur.tab == tab and cur.win.has_meta("search") else null
## Somebody types with a controller's letters: the window must not be made anew under them, or they are lost.
func _boarded() -> bool: return Pad.view != null and Pad.view.board.visible and Pad.view.edit == _field() and Pad.view.edit != null
## The row with the field, above the list of the window in the making. `filter`: with "Can pay now".
func _search(c: Control, filter := false) -> Search:
	var s := Search.new(close, filter); s.jobs = _making.jobs; c.add_child(s); _making.win.set_meta("search", s.edit); return s
## The row of the build menu that is open: search and favourites.
func _shelf() -> Favourites: return cur.win.get_meta("shelf") if cur and cur.tab == "build" else null
func may_here(k: String) -> bool: return w.may_build(k) and (not _on_deck() and not w.player.decked() or k in Deck.kinds())
## That one shall be built now, whether chosen from the menu or by its number.
func take(k: String) -> void:
	if not w.may_build(k): toast("Research %s first" % Data.TECHS[Data.BUILDINGS[k].tech].name, "bad"); return
	if not may_here(k): toast("That cannot stand on the Behemoth", "bad"); return
	if win: close()
	else: Sfx.play("click")
	w.player.set_build(k); w.feature("copy").chose()

## Runs twice a second for every card, so it does nothing until what you can afford changes.
func _changed(c: Control, now: Array) -> bool: var h := hash([now, Hues.signs]); var y: bool = c.get_meta("had", 0) != h; c.set_meta("had", h); return y
func _price(co: Control, type: String) -> void: _fill_cost(co, w.feature("trowel").build_cost(type))
func _fill_cost(co: Control, cost: Dictionary) -> void:
	if not _changed(co, [cost] + cost.keys().map(func(i): return w.have(i) >= cost[i])): return
	for q in co.get_children(): q.queue_free()
	if cost.is_empty(): co.add_child(UI.label("Free", 13, UI.GOOD))
	for i in cost: co.add_child(UI.Chip.make(i, 14)); co.add_child(UI.label(Hues.lack(str(cost[i]), w.have(i) < cost[i]), 13, UI.BONE if w.have(i) >= cost[i] else UI.BAD))
func _fill_tech(holder: Control, b: Button, it: Dictionary, co: float) -> void:
	if not _changed(holder, it.keys().map(func(i): return w.have(i) >= it[i]) + [w.st.credits >= co]): return
	for z in holder.get_children(): z.queue_free()
	holder.add_child(UI.cost(it, w.stock(), co, w.st.credits)); b.disabled = w.cant_afford(it) != "" or w.st.credits < co

func _research(c: Control) -> void:
	var hr := UI.h(16); hr.add_child(_place("study")); hr.add_child(_count("%d of %d known" % [Data.TECHS.keys().filter(w.st.techs.has).size(), Data.TECHS.size()])); _head(c, "Research", hr); var se := _search(c, true); var v := UI.v(20); _scroll(c, v, Vector2(976, 470)); se.scroll = scroller; v.add_child(se.none); se.group(v, null, false)
	var goals := _aims(v); se.group(goals); w.feature("offering").card(v, self); w.feature("writings").card(v, self, se); _psalms(v, se); live.append(se.sift)
	_rows(range(1, Data.PROPHECIES.size()), func(lv):
		var g := UI.grid(3, 12); var n := 0
		for k in Data.TECHS:
			var d: Dictionary = Data.TECHS[k]; if d.level != lv: continue
			n += 1; var done: bool = w.st.techs.has(k); var open_: bool = w.st.level >= lv; var p := UI.card(12, k == pick()); p.custom_minimum_size = Vector2(310, 112); p.modulate.a = 1.0 if open_ else 0.5
			var q := UI.v(5); p.add_child(q); var h := UI.h(); q.add_child(h); h.add_child(UI.label(d.name, 15, UI.GOOD if done else UI.BONE, "body", 600)); var pp: UI.Pips = w.feature("trowel").fleet_pips(k); if pp: h.add_child(pp)
			h.add_child(UI.gap()); if done: h.add_child(UI.label("Known", 13, UI.GOOD))
			if d.desc != "": q.add_child(UI.wrap(UI.label(d.desc, 13, UI.DIM), 276))
			q.add_child(UI.gap())
			if not done:
				var it := w.tech_items(k); var co := w.learn_cost(k); var row := UI.h(8); q.add_child(row); var holder := UI.h(0); row.add_child(holder); row.add_child(UI.gap()); var b := UI.button("Learn", _learn.bind(k, it, co), true, 13); if open_: row.add_child(b)
				for f in [_fill_tech.bind(holder, b, it, co), _learner.bind(b, it, co, k)]: f.call(); live.append(f)
			Search.mark(p, [d.name, d.desc] + _teaches(k), _payable.bind(lv, k, w.tech_items(k), w.learn_cost(k)) if not done else Callable()); g.add_child(p)
		if n == 0: return
		var hd := UI.h(12); hd.add_child(UI.caps(Data.PROPHECIES[lv].title, 15, UI.AMBER if w.st.level >= lv else UI.DIM)); if w.st.level < lv:
			var asks := w.offer(lv); hd.add_child(UI.label(("opens at %s manna" if asks.is_empty() else "opens at %s manna and an offering of") % Data.fmt(ceilf(Data.PROPHECIES[lv].pct * w.st.reserve)), 14, UI.DIM))
			if asks: hd.add_child(UI.cost(asks, asks))
			var fight: Dictionary = w.feature("offering").foe(lv); if fight: hd.add_child(UI.label(Offering.besides(fight), 14, UI.DIM))
		v.add_child(hd); v.add_child(g); se.group(g, hd); se.sift())

## What learning a thing gives the crew, by name: machines, pieces and vehicles.
func _teaches(tech: String) -> Array:
	var l := Data.BUILDINGS.values().filter(func(d): return d.get("tech", "") == tech).map(func(d): return d.name)
	for k in Data.SOLD_AT: if Data.goal_needs("buy", k) == tech: l.append(Data.ware(k).name)
	return l
## Open at your rank, not known yet, and the stores and the purse have it.
func _payable(rank_: int, tech: String, it: Dictionary, co: float) -> bool: return w.st.level >= rank_ and not w.st.techs.has(tech) and w.cant_afford(it) == "" and w.st.credits >= co
## Verses that can be learned for ever. Shown first, for they are what a crew comes back for.
func _psalms(v: Control, se: Search) -> void:
	var g := UI.grid(3, 12)
	for k in Data.PSALMS:
		var d: Dictionary = Data.PSALMS[k]; if w.st.level < d.level: continue
		var had: int = w.st.psalms.get(k, 0); var it := w.psalm_items(k, had); var co := Data.psalm_cost(k, had, w.crew); var p := UI.card(12); p.custom_minimum_size = Vector2(310, 112); var q := UI.v(5); p.add_child(q)
		var h := UI.h(); q.add_child(h); h.add_child(UI.label(d.name, 15, UI.BONE, "body", 600)); h.add_child(UI.gap()); if had: h.add_child(UI.label("%d" % had, 15, UI.GOOD, "body", 600))
		q.add_child(UI.wrap(UI.label(d.desc % roundi(d.gain * (had + 1) * 100.0), 13, UI.DIM), 276)); q.add_child(UI.gap())
		var row := UI.h(8); q.add_child(row); var holder := UI.h(0); row.add_child(holder); row.add_child(UI.gap()); var b := UI.button("Learn", func(): Net.send("psalm", [k]), true, 13); row.add_child(b)
		var f := func(): _fill_tech(holder, b, it, co); b.disabled = not _can_learn(it, co)
		f.call(); live.append(f); Search.mark(p, [d.name, d.desc % roundi(d.gain * (had + 1) * 100.0)], _payable.bind(d.level, "", it, co)); g.add_child(p)
	if g.get_child_count(): v.add_child(g); se.group(g)

func _market(c: Control) -> void:
	_head(c, "Market", UI.tabs(["Sell", "Fleet", "Contracts", "Charters", "Buy parts"], market_tab, func(i): market_tab = i; _rebuild(), 13, true)); var v := UI.v(8); var s := w.st; var purse := _count(""); UI.band(c).add_child(purse); UI.band(c).move_child(purse, 3); live.append(func(): purse.text = "" if right.visible else "◎ " + UI.short(w.st.credits)); live.back().call(); var se: Search = _search(c) if market_tab in [0, 4] else null; _scroll(c, v, Vector2(976, 470 if se else 520))
	if se: se.scroll = scroller; v.add_child(se.none); se.group(v, null, false); live.append(se.sift)
	match market_tab:
		0:
			var ys: Feature = w.feature("years"); v.add_child(ys.card(live)); _rows(ys.first(Data.ITEMS.keys()), func(k):
				var p := UI.card(10); var r := UI.h(8); p.add_child(r); r.add_child(UI.Chip.make(k, 26)); var n := UI.label(Data.ITEMS[k].name, 15); r.add_child(n); var mk := UI.label("", 13); mk.custom_minimum_size.x = 46; r.add_child(mk); var st := UI.label("", 15, UI.DIM); st.custom_minimum_size.x = 60; r.add_child(st); var pr := UI.label("", 15); pr.custom_minimum_size.x = 76; r.add_child(pr); var g := UI.Gauge.new(UI.Gauge.BAR, Vector2(90, 12), UI.GOOD); r.add_child(g); r.add_child(UI.gap())
				var sells: Array = [1, 50, 500].map(func(q): return UI.priced(UI.button(str(q), func(): w.guess.act("sell", [k, q]), false, 13), 64)); for b: Button in sells: r.add_child(b)
				var e := UI.typed(w.st.get("hoard", {}).get(k, 0), Data.HOARD_MOST, _hoard.bind(k)); e.tooltip_text = "\"All\" leaves this many"; var all := UI.priced(UI.button("All", func(): e.release_focus(); w.guess.act("sell", [k, 999999, true]), false, 13), 64); r.add_child(all); r.add_child(UI.label("Keep", 13, UI.DIM)); r.add_child(e)
				var also := UI.h(3); also.custom_minimum_size.x = 50; also.tooltip_text = "Also kept, for your goals"; also.add_child(UI.mark("goal", 14, UI.AMBER)); var more := UI.label("", 13, UI.AMBER); also.add_child(more); r.add_child(also)
				live.append(func(): UI.retype(e, w.st.get("hoard", {}).get(k, 0)); var aim := w.for_goals(k); more.text = "+" + UI.short(aim); also.modulate.a = float(aim > 0)); live.back().call()
				var back := UI.label("", 13, UI.DIM); back.position.y = 12; g.add_child(back); live.append(func(): _sums(k, sells + [all], back)); live.back().call()
				var f := func(): var have: int = w.st.storage.get(k, 0); st.text = Data.fmt(have); mk.text = ys.mark(k); mk.visible = mk.text != ""; mk.add_theme_color_override("font_color", ys.tone()); n.custom_minimum_size.x = 110.0 if mk.visible else 170.0; var now: float = w.st.price.get(k, w.value(k) * w.season(k)); pr.text = "◎ %.2f" % now; var full := now / w.value(k); g.value = minf(1.0, full); g.custom_minimum_size.x = 90.0 * clampf(full, 1.0, Data.CARAVAN.high); g.color = UI.GOOD.lerp(UI.BAD, clampf(1.0 - full, 0.0, 1.0)); p.set_meta("shown", have > 0 or w.st.price.has(k)); p.visible = p.get_meta("shown") and se.shows(p)
				Search.mark(p, [Data.ITEMS[k].name]); f.call(); live.append(f); v.add_child(p); se.sift())
		1:
			_fleet(v, ["harvester", "boat", "dove", "thopter", "eagle"] + Data.GIANTS.keys())
		2:
			if s.contracts.is_empty(): v.add_child(UI.label("No offers. A house sends one every few minutes." if s.level >= 2 else "Houses send contracts once you are a %s." % Data.PROPHECIES[2].title, 15, UI.DIM))
			for i in s.contracts.size():
				var d: Dictionary = s.contracts[i]; var p := UI.card(14); var r := UI.h(14); p.add_child(r); r.add_child(UI.Chip.make(d.item, 32)); var t := UI.v(2); r.add_child(t); t.add_child(UI.label("%s wants %d %s" % [Data.HOUSES[d.house].name, d.n, Data.ITEMS[d.item].name.to_lower()], 16)); var l := UI.label("", 14, UI.DIM); t.add_child(l); var b := UI.button("Deliver" if d.on else "Accept", func(): Net.send("deliver" if d.on else "accept", [i, d.item, d.house]), true); live.append(func(): if i < w.st.contracts.size(): var q: Dictionary = w.st.contracts[i]; var got: int = q.get("got", 0); l.text = "Pays ◎ %s     %s left     %syou have %d" % [Data.fmt(d.pay), UI.clock(q.left), "%d delivered     " % got if got else "", w.st.storage.get(d.item, 0)]; b.disabled = d.on and w.st.storage.get(d.item, 0) < 1); live.back().call(); r.add_child(UI.gap()); if d.on: r.add_child(_pin_button(d))
				r.add_child(b); v.add_child(p)
			for i in 4: v.add_child(_house(i))
		3:
			_rows(range(Data.ERGS.size()).filter(w.spice.bears), func(i): var d: Dictionary = Data.ERGS[i]; var p := UI.card(14); var r := UI.h(16); p.add_child(r); var rg := UI.Ring.new(46); rg.color = UI.SPICE; r.add_child(rg); live.append(func(): rg.value = minf(1.0, w.st.left[i] / w.spice.nat.erg_total(i)); rg.text = "%d" % (rg.value * 100)); live.back().call(); var t := UI.v(2); r.add_child(t); t.add_child(UI.label(d.name, 17, UI.BONE, "body", 600)); t.add_child(UI.label("%s manna, %d m out" % [UI.short(w.spice.nat.erg_total(i)), d.dist], 14, UI.DIM)); r.add_child(UI.gap()); var have: bool = s.claims[i]; var co := Data.charter_cost(i, w.crew); var b := UI.button("Yours" if have else (("◎ " + UI.short(co)) if s.level >= d.level else "Needs " + Data.PROPHECIES[d.level].title), func(): Net.send("charter", [i]), not have); b.disabled = have or s.level < d.level or s.credits < co; r.add_child(b); v.add_child(p); live.append(func(): b.disabled = w.st.claims[i] or w.st.level < d.level or w.st.credits < co))
		4:
			v.add_child(UI.label("%d times what they sell for." % Data.BUY_MARKUP, 14, UI.DIM)); _rows(Data.BUYABLE, func(k): var p := UI.card(12); var r := UI.h(14); p.add_child(r); r.add_child(UI.Chip.make(k, 28)); r.add_child(UI.label(Data.ITEMS[k].name, 16)); r.add_child(UI.gap()); v.add_child(p); r.add_child(UI.label("◎ %.1f each" % (Data.ITEMS[k].value * Data.BUY_MARKUP), 14, UI.DIM)); for n in [10, 50, 200]: r.add_child(UI.button("+%d" % n, func(): w.guess.act("buy", [k, n]), false, 13)); Search.mark(p, [Data.ITEMS[k].name]); se.sift())

## Under each sell button what it would bring, under the price bar how long until the price is back. Written anew only when something it hangs on has changed.
func _sums(k: String, sells: Array, back: Label) -> void:
	var have: int = w.st.storage.get(k, 0); var key := [have, w.kept_back(k), w.price(k), w.depth(k)]; if back.get_meta("key", []) == key: return
	back.set_meta("key", key); var counts := [mini(1, have), mini(50, have), mini(500, have), maxi(0, have - key[1])]
	for i in 4:
		var b: Button = sells[i]; var n: int = counts[i]; var got := w.sale(k, n); b.disabled = n <= 0; b.get_meta("sum").text = "" if n <= 0 else "◎ " + ("%.1f" % got if got < 100.0 else UI.short(got))
	var t := w.price_back(k); back.text = "back in %d min" % ceili(t / 60.0) if t > 0.0 else ""
## How one house thinks of you, what changed that last, and what a gift to it costs now. Neutral is in the middle of the bar.
static func bond_tone(k: String) -> Color: return {sworn = UI.BAD, hostile = UI.BAD, neutral = UI.AMBER, friend = UI.GOOD, ally = UI.GOOD}[k]
func _house(i: int) -> Control:
	var p := UI.card(12); var r := UI.h(18); p.add_child(r); var f: Feature = w.feature("wrath"); var a := UI.v(1); a.custom_minimum_size.x = 170; r.add_child(a); a.add_child(UI.label(Data.HOUSES[i].name, 15)); a.add_child(UI.label("Rival: " + Data.HOUSES[Wrath.rival(i)].name.trim_prefix("House of "), 13, UI.DIM))
	var b := UI.v(5); b.custom_minimum_size.x = 340; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b); var g := UI.Gauge.new(UI.Gauge.BAR, Vector2(340, 12), UI.AMBER); b.add_child(g); var t := UI.h(8); b.add_child(t); var k := UI.label("", 14, UI.BONE, "body", 600); t.add_child(k); t.add_child(UI.gap()); var y := UI.label("", 13, UI.DIM); t.add_child(y)
	r.add_child(UI.gap()); var u := UI.label("", 14, UI.GOOD); r.add_child(u); var o := UI.button("", func(): Net.send("gift", [i]), false, 13); r.add_child(o)
	live.append(func():
		var x: float = w.st.rep[i]; var n := Wrath.bond(x); var q: Array = f.why[i] if f.why else []; var c: float = f.gift_price(i); g.value = (x + 100.0) / 200.0; g.color = bond_tone(n); k.text = Data.BONDS.names[n]
		y.text = "%s  %+d" % [Wrath.WHY[q[0]], q[1]] if q else ""; u.text = "Truce " + UI.clock(f.truce[i]) if f.truce and f.truce[i] > 0 else ""; o.text = "Send gift  ◎ " + UI.short(c); o.disabled = w.st.credits < c or x >= 100.0)
	live.back().call(); return p
const STORES := ["", "ledger", "alerts", "idle"]   ## whose page each tab is, the first is made here
func _stores(c: Control) -> void:
	_head(c, "Stores", UI.tabs(["Stores", "Ledger", "Marks", "Idle"], stores_tab, func(i): stores_tab = i; _rebuild(), 13, true))
	if stores_tab == 0: var cap := _count("Capacity %s of each" % UI.short(w.st.cap)); var head_ := UI.band(c); head_.add_child(cap); head_.move_child(cap, 3)
	if stores_tab in [1, 3]: w.feature(STORES[stores_tab]).sheet(c); return   # no list of goods: no field
	var se := _search(c); if stores_tab == 2: w.feature(STORES[2]).sheet(c, se); live.append(se.sift); return
	_press(c); var body := UI.v(10); var g := UI.grid(3, 10); body.add_child(se.none); body.add_child(g); _scroll(c, body, Vector2(796, 350)); se.scroll = scroller; se.group(g, null, false); live.append(se.sift)
	_rows(Data.ITEMS.keys(), func(k): var p := UI.card(12); p.custom_minimum_size = Vector2(252, 60); var r := UI.h(12); p.add_child(r); r.add_child(UI.Chip.make(k, 28)); var t := UI.v(0); r.add_child(t); t.add_child(UI.label(Data.ITEMS[k].name, 15)); var l := UI.label("", 13, UI.DIM); t.add_child(l); r.add_child(UI.gap()); var b := UI.button("Take 20", func(): w.guess.act("withdraw", [k, 20]), false, 13); r.add_child(b); live.append(func(): var more: int = w._yard().get(k, 0); l.text = "%s%s   made %s" % [Data.fmt(w.st.storage.get(k, 0)), " + %s from friends" % Data.fmt(more) if more else "", UI.short(w.st.made.get(k, 0))]; b.visible = w.fac.store_near(w.player.p2()) != null and w.st.storage.get(k, 0) > 0; p.modulate.a = 1.0 if w.have(k) > 0 else 0.45); live.back().call(); Search.mark(p, [Data.ITEMS[k].name]); g.add_child(p); se.sift())
func _deeds(c: Control) -> void:
	var far := UI.h(16); far.add_child(_count("%d of %d" % [Settings.achievements.size(), Data.ACHIEVEMENTS.size()])); far.add_child(UI.button("Beasts", open.bind("beasts"))); _head(c, "Deeds", far); var g := UI.grid(3, 10); _scroll(c, g, Vector2(976, 520))
	_rows(Data.ACHIEVEMENTS.keys(), func(k):
		var d: Dictionary = Data.ACHIEVEMENTS[k]; var got: bool = Settings.achievements.has(k); var p := UI.card(12); p.custom_minimum_size = Vector2(310, 66); p.modulate.a = 1.0 if got else 0.78; var t := UI.v(2); p.add_child(t); t.add_child(UI.label(("✦  " if got else "") + (d.name if got or not d.has("secret") else "Hidden deed"), 15, UI.AMBER if got else UI.BONE, "body", 600)); if got or not d.has("secret"): t.add_child(UI.wrap(UI.label(d.desc, 13, UI.DIM), 280))
		g.add_child(p))
func _machine(c: Control) -> void:
	var b := machine; if b == null or not w.fac.all.has(b.id): close.call_deferred(); return
	_head(c, b.def.name, w.of_machine(b)); var tip: String = b.def.get("panel", b.def.desc); var v := UI.v(8)
	if tip != "": c.add_child(UI.wrap(UI.label(tip, 14, UI.DIM), 556))
	w.feature("trowel").window(c, b, self, UI.band(c))
	if b.kind == "crafter":
		for k in Writings.beside(b.type):
			var d: Dictionary = Data.RECIPES[k]; if not w.can_make(k): continue
			var bt := Button.new(); bt.custom_minimum_size = Vector2(546, 54); bt.focus_mode = Control.FOCUS_NONE; var on: bool = b.recipe == k; UI.faces(bt, on)
			var r := UI.h(8); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = 14; r.offset_right = -14; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; bt.add_child(r)
			for i in d.input: r.add_child(UI.label("%d" % d.input[i], 14)); r.add_child(UI.Chip.make(i, 24))
			r.add_child(UI.label("→", 18, UI.DIM)); for i in d.output: r.add_child(UI.label("%d" % d.output[i], 14)); r.add_child(UI.Chip.make(i, 24))
			r.add_child(UI.label(d.get("name", Data.ITEMS[d.output.keys()[0]].name), 14)); r.add_child(UI.gap()); r.add_child(UI.label("%.0f / min" % (60.0 / d.time * d.output.values()[0] * b.def.get("rate", 1.0) * (Data.psalm(w.st.psalms, "skill") if b.tier > 1 else 1.0)), 13, UI.DIM)); bt.pressed.connect(func(): w.guess.act("recipe", [b.id, k]); b.recipe = k; Sfx.play("click"); _rebuild()); v.add_child(bt); if on or not _making.win.has_meta("first"): _making.win.set_meta("first", bt)
			if d.has("of") and Data.RECIPES[d.of].machine != b.type: v.add_child(w.feature("writings").usual(d.of))
	elif b.kind != "port": w.feature("flow").fill(v, b)
	else:
		var g := UI.grid(9, 8); for k in Data.ITEMS: var bt := UI.button("", func(): w.guess.act("filter", [b.id, k]); b.filter = k; _rebuild(), b.filter == k); bt.custom_minimum_size = Vector2(52, 52); bt.tooltip_text = Data.ITEMS[k].name; var ch := UI.Chip.make(k, 30); ch.position = Vector2(11, 11); ch.size = Vector2(30, 30); bt.add_child(ch); g.add_child(bt)
		v.add_child(g); if b.filter: v.add_child(UI.label(Data.ITEMS[b.filter].name, 14))
		var r := UI.h(12); r.add_child(UI.label("Leaves in your stores", 14)); r.add_child(UI.gap()); var e := UI.typed(Factory.keeps(b), Data.PORT_MOST, _leaves.bind(b)); r.add_child(e); r.add_child(UI.tabs(Data.PORT_KEEP.map(func(n): return str(n)), Data.PORT_KEEP.find(Factory.keeps(b)), func(i: int): e.release_focus(); _leaves(Data.PORT_KEEP[i], b))); v.add_child(r)
	var rows := minf(250.0, w.feature("flow").high(b) - 206.0); if rows > 200.0 and root.size.y < 600.0 and Switches.may(b): rows -= 40.0   # the row to rest it needs that on a small screen
	_scroll(c, v, Vector2(568, rows)); var f := UI.h(10); f.add_child(UI.button("Rotate", func(): w.guess.act("rotate", [b.id]))); w.feature("moving").window(f, b, self); f.add_child(UI.gap()); if Factory.draws(b.type): f.add_child(w.feature("flow").power(b)); f.add_child(UI.gap())
	w.feature("switches").window(c, b, self); f.add_child(UI.button("Dismantle", func(): w.guess.act("remove", [b.id]); close())); c.add_child(f)
## How much a port leaves in the stores. A field that closes with the window says so as well, and then there is nothing to draw again.
func _leaves(n: int, b: Factory.B) -> void:
	if w.fac.all.get(b.id) != b: return
	w.fac.set_recipe(b, str(n)); w.guess.act("recipe", [b.id, str(n)]); if win != null and tab == "machine" and machine == b: _rebuild()
func _hoard(n: int, k: String) -> void: Net.send("hoard", [k, n]); var h: Dictionary = w.st.get("hoard", {}).duplicate(); h[k] = n; w.st.hoard = h
var _sure := false
func _go(quit: bool) -> void:
	if Net.keeper:   # the world goes to somebody else or to the site first, and the window lives on meanwhile
		await Online.leave(); if quit: get_tree().quit()
		else: Net.failed.emit("")
		return
	var e := Net.save_now(); if e != "" and not _sure: _sure = true; toast("Could not save: %s. Choose it again to leave without saving." % e, "bad"); return
	Net.stop(false); if quit: get_tree().quit()
	else: Net.failed.emit("")
## Only on your own feet can you look at yourself.
func _foot() -> bool: return not w.player.dead and not w.player.only_eyes() and w.player.vehicle == 0 and w.player.worm == 0 and w.player.stands()
## Returns how tall it is. Four ways on and one row for the way out, whatever there is in the world: more of its windows go into the
## journal, and what is about people into the crew.
func _pause(c: Control) -> float:
	_head(c, "Paused" if frozen else "Menu")
	for q in [["Return", close], ["Journal", open.bind("journal")], ["Crew", open.bind("crew")], ["Settings", open.bind("settings")]]: var b := UI.button(q[0], q[1], q[0] == "Return", 17); b.custom_minimum_size.y = 48; c.add_child(b)
	c.add_child(UI.gap()); c.add_child(_buttons(([["Save now", Net.save.bind(true)]] if Net.sim else []) + [["Leave world", _go.bind(false)], ["Quit to desktop", _go.bind(true)]], 14, 40)); return 392.0
## A row of buttons of one size: [text, what it does].
static func _buttons(l: Array, size := 16, tall := 44) -> HBoxContainer:
	var r := UI.h(12); for q in l: var b := UI.button(q[0], q[1], false, size); b.custom_minimum_size.y = tall; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(b)
	return r
## What has been done here and what there is to look after: a button for each window of a feature, see `Feature.page`.
func _journal(c: Control) -> float:
	_head(c, "Journal"); var l := [["Deeds", open.bind("deeds")]]; for f: Feature in w.features.values(): var g := f.page(); if g: l.append([g[1], g[2] if g.size() > 2 else open.bind(g[0])])
	for i in range(0, l.size(), 2): c.add_child(_buttons(l.slice(i, i + 2)))
	return 100.0 + 56.0 * ceili(l.size() / 2.0)
func _rules(c: Control) -> void:
	_head(c, "World rules")
	for k in Data.RULES: var r := UI.h(16); r.custom_minimum_size.y = 43; r.add_child(UI.rule(k, 16)); r.add_child(UI.gap()); r.add_child(UI.toggle(w.st.rules[k], _rule.bind(k))); c.add_child(r)
	for k in Data.MEASURES: c.add_child(UI.measure(k, w.st.rules.get(k, "usual"), func(v): _rule(v, k); _rebuild(), 16))
func _rule(on: Variant, k: String) -> void: Net.send("rule", [k, on]); w.st.rules[k] = on   # in this order: on the host both are the same dictionary

## The others, and whose voice you do not want to hear. It lasts until you leave.
func _crew(c: Control) -> void:
	_head(c, "Crew"); var more := [["Invite friends", open.bind("invite")]]; if _foot(): more.append(["Your likeness", open.bind("likeness")])
	if w.chief() and Data.RULES: more.append(["World rules", open.bind("rules")])
	if Online.world: more.append(["Download this world", _download])
	for i in range(0, more.size(), 2 if Online.world else 3): c.add_child(_buttons(more.slice(i, i + (2 if Online.world else 3)), 15))
	var l: Array = w.st.players.filter(func(p): return p[0] != w.my_id); var ids := l.map(func(p): return p[0])
	for p in l:
		var id: int = p[0]; var r := UI.h(14); r.custom_minimum_size.y = 40; r.add_child(UI.label(p[1], 16)); var z := UI.label("Voice off", 14, UI.DIM); r.add_child(z); r.add_child(UI.gap()); var b := UI.button("", func(): Voice.mute(id, not Voice.muted.has(id)); _live()); b.custom_minimum_size.x = 110; r.add_child(b); c.add_child(r)
		if _owner():
			if Net.sim: r.add_child(UI.button("Send away", func(): Net.sim.desk.call("kick", [id, "The host sent you away"])))
			if Online.who(id) != "": var bar := UI.button("Never again", func(): pass); bar.pressed.connect(_bar.bind(bar, id)); r.add_child(bar)
		live.append(func(): z.visible = not id in Voice.ears; b.text = "Unmute" if Voice.muted.has(id) else "Mute")
	var known := ids.map(Online.who)   # whose account it is may come a moment later
	live.append(func(): var now: Array = w.st.players.filter(func(p): return p[0] != w.my_id).map(func(p): return p[0]); if now != ids or now.map(Online.who) != known: _rebuild.call_deferred())
## The world as a file of one's own. Everybody who plays in it may have that, see `Online.download`.
func _download() -> void: UI.files(root, FileDialog.FILE_MODE_SAVE_FILE, Saves.key(Online.world.get("name", "")), func(p): _download_to(p[0]))
func _download_to(p: String) -> void: var a: Dictionary = await Online.download(Online.world.get("id", ""), p); if is_inside_tree(): toast(a.get("error", "World downloaded"), "bad" if a.has("error") else "good")
func _live() -> void: if cur: for f in cur.live: f.call()

## The world we are in lives on the site and is ours.
func _owner() -> bool: return Online.world.get("mine", false)
## Asked once more before somebody is shut out for good.
func _bar(b: Button, id: int) -> void:
	if b.text != "Really?": b.text = "Really?"; return
	b.disabled = true; var a: Dictionary = await Online.ban(Online.world.id, Online.who(id), true)
	if a.has("error"): toast(a.error, "bad")
	elif is_instance_valid(b): b.text = "Shut out"

## How friends get in, and how tall that page is. A world on the site has a code. One that is only here can be put there, or be open to the network at
## home. Addresses are nobody's business: only who typed one to get here sees it again.
var _site := {open = 0, lock = "", busy = false}
func _invite(c: Control) -> float:
	_head(c, "Invite friends"); var row := func(t: String, x: Control) -> void: var d := UI.h(16); d.custom_minimum_size.y = 40; d.add_child(UI.label(t, 15)); d.add_child(UI.gap()); d.add_child(x); c.add_child(d)
	if Online.world:
		var code: String = Online.world.get("code", ""); var l := UI.h(14); l.custom_minimum_size.y = 44; c.add_child(l); l.add_child(UI.label(code, 26, UI.BONE, "body", 600)); l.add_child(UI.gap()); l.add_child(UI.button("Copy link", func(): DisplayServer.clipboard_set(Online.link(code)); toast("Link copied", "good"), true, 16))
		if Online.world.get("locked"): c.add_child(UI.label("They need the password too", 15, UI.DIM))
		return 210.0 if Online.world.get("locked") else 175.0
	if Net.sim == null:
		var l := UI.h(14); l.custom_minimum_size.y = 44; c.add_child(l); l.add_child(UI.label(Net._joined, 22, UI.BONE, "body", 500)); l.add_child(UI.gap()); l.add_child(UI.button("Copy", func(): DisplayServer.clipboard_set(Net._joined); toast("Address copied", "good"), true)); return 175.0
	var state := Account.state; var tall := 270.0; var pw := func(t: String, f: Callable) -> LineEdit: var e := UI.edit(t, "None", f, 300); e.secret = true; e.max_length = 60; return e
	live.append(func(): if Account.state != state: _rebuild.call_deferred())
	if state == "in":
		row.call("Open to", UI.tabs(["Anyone with the code", "Everybody"], _site.open, func(i): _site.open = i; _rebuild())); row.call("Password", pw.call(_site.lock, func(t): _site.lock = t))
		var b := UI.button("Put this world online", _go_online, true, 16); c.add_child(b); var busy := UI.wrap(UI.label("", 14, UI.DIM), 545); c.add_child(busy); tall = 360.0
		live.append(func(): b.disabled = _site.busy or Online.busy != ""; busy.text = Online.busy if Online.busy != "" else "This one stays under Continue as it is now"); live.back().call()
	elif state == "asking": row.call("Go on in your browser", UI.button("Cancel", Account.cancel))
	else:
		c.add_child(UI.button("Sign in with RMH Studios", Account.sign_in, true, 16)); c.add_child(UI.wrap(UI.label(Account.error if Account.error != "" else "You get a code to send them", 14, UI.DIM), 545)); tall = 300.0
	c.add_child(UI.gap())
	if Net.online: row.call("Open to your network", UI.label("They find it under Worlds", 14, UI.DIM)); return tall
	var n := UI.h(10); var e: LineEdit = pw.call(Net.lock, func(t): Net.lock = t); e.placeholder_text = "No password"; e.custom_minimum_size.x = 200; n.add_child(e); n.add_child(UI.button("Open", func(): var x := Net.open_up(int(Settings.profile.port), false); if x != "": toast(x, "bad"); _rebuild()))
	row.call("Only your network", n); return tall
## This world goes to the site, and we go after it.
func _go_online() -> void:
	if _site.busy or Online.busy != "": return
	_site.busy = true; _live(); var bad := Net.save_now(); if bad != "": _site.busy = false; toast("Could not save: %s" % bad, "bad"); _live(); return
	var a: Dictionary = await Online.create(Net.sim.save_name if Net.sim.save_name != "" else "Expedition", ["unlisted", "public"][_site.open], _site.lock, Net.save_name); if not a.has("error"): a = await Online.enter({id = a.world.id, password = _site.lock})
	if not is_inside_tree(): return
	_site.busy = false; if a.get("error", "") != "": toast(a.error, "bad")
	if cur and tab == "invite": _live()

func _map(c: Control) -> void:
	_making.win.set_meta("pan", _pan); var ways := UI.h(8); var fleet := UI.button("Harvesters", open.bind("orders")); ways.add_child(UI.button("Pins", open.bind("pins"))); ways.add_child(fleet); live.append(func(): fleet.visible = w.st.techs.has("harvester")); live.back().call()
	ways.add_child(UI.button("Charters", func(): market_tab = 3; open("market"))); var there := _where_now(); var deep := there != ""; chart.over(_span()); _head(c, {caverns = "The caverns", clouds = "The clouds"}.get(there, "The garden"), ways)
	var r := UI.h(20); c.add_child(r); var m := Control.new(); m.custom_minimum_size = Vector2(600, 600); m.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; m.clip_contents = true; r.add_child(m); var ld := _land(Vector2(600, 600), true); ld.show_behind_parent = true; m.add_child(ld); m.draw.connect(_draw_map.bind(m)); m.gui_input.connect(_touch_map.bind(m)); live.append(m.queue_redraw); _map_buttons(m); var v := UI.v(8); r.add_child(v); var two := UI.h(28); v.add_child(two); var left := UI.v(8); if not deep: two.add_child(left)
	var lays: VBoxContainer = w.feature("layers").column(); two.add_child(lays); if not deep: w.feature("boons").list(lays)
	if not deep: for i in range(Data.ERGS.size()).filter(w.spice.bears): var q := UI.h(12); left.add_child(q); var g := UI.Ring.new(44); g.color = UI.SPICE if w.claims[i] else UI.DIM; q.add_child(g); live.append(func(): g.value = minf(1.0, w.st.left[i] / w.spice.nat.erg_total(i)); g.text = "%d" % ceilf(g.value * 100)); live.back().call(); var t := UI.v(0); q.add_child(t); t.add_child(UI.label(Data.ERGS[i].name, 15, UI.BONE if w.claims[i] else UI.DIM, "body", 500)); t.add_child(UI.label("Claimed" if w.claims[i] else "Charter ◎ %s, %s" % [UI.short(Data.charter_cost(i, w.crew)), Data.PROPHECIES[Data.ERGS[i].level].title], 13, UI.DIM))
	v.add_child(UI.gap()); for q in [["Crew", UI.EYES], ["Harvester", UI.SPICE], ["Serpent or raider", UI.BAD], ["Deep grass", UI.WATER]].filter(func(q): return not deep or q[0] == "Crew"): var h := UI.h(8); var d: Control = _legend(q[0], q[1]); h.add_child(d); h.add_child(UI.label(q[0], 13, UI.DIM)); v.add_child(h)
	for f: Feature in [w.features[there]] if deep else w.features.values(): f.map_side(v)
## What a mark on the maps is by its shape, while signs are on: crew round, harvesters square, watchmen three-cornered, the enemy a diamond.
func _shape(kind: String) -> int: return Hues.SHAPES.square if kind in FRIENDS else Hues.SHAPES.triangle if kind == "guard" else Hues.SHAPES.diamond
func _legend(what: String, col: Color) -> Control:
	var shape: int = {"Harvester": Hues.SHAPES.square, "Serpent or raider": Hues.SHAPES.diamond, "Crew": Hues.SHAPES.round}.get(what, -1)
	if not Hues.signs or shape < 0: var d := ColorRect.new(); d.color = col; d.custom_minimum_size = Vector2(9, 9); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return d
	return Hues.swatch(12.0, 12.0, func(c: Control) -> void: Hues.pip(c, c.size * 0.5, 4.5 if shape == 0 else 4.0, col, shape))
func _draw_map(m: Control) -> void:
	var lm: ShaderMaterial = (m.get_child(0) as ColorRect).material; _sheet(lm); lm.set_shader_parameter("at", (chart.at - chart.mid) / chart.land + Vector2(0.5, 0.5)); lm.set_shader_parameter("span", 1.0 / chart.zoom); lm.set_shader_parameter("yaw", chart.yaw); var k := chart.scale(); var P := chart.spot
	for f: Feature in w.features.values(): f.on_map(m, P, k)
	for i in range(Data.ERGS.size()).filter(w.spice.bears): var c: Vector2 = P.call(Data.erg_center(i)); var R: float = Data.ERGS[i].r * k; var f: float = w.st.left[i] / w.spice.nat.erg_total(i); m.draw_circle(c, R, Color(UI.SPICE, 0.08 + 0.26 * f), true, -1, true); m.draw_arc(c, R, 0, TAU, 64, Color(UI.INK, 0.6), 3.0, true); m.draw_arc(c, R, 0, TAU, 64, UI.SPICE if w.claims[i] else UI.BONE, 1.4, true); _name(m, c, String(Data.ERGS[i].name), 13, UI.BONE)
	for i in w.terrain.deeps.size(): var c: Vector2 = P.call(w.terrain.deeps[i]); m.draw_arc(c, Data.DEEP_R * k, 0, TAU, 48, Color(UI.INK, 0.6), 3.0, true); m.draw_arc(c, Data.DEEP_R * k, 0, TAU, 48, UI.WATER, 1.4, true); _name(m, c, Data.DEEPS[i], 13, UI.EYES.darkened(0.42))
	w.feature("layers").plot(m, P, k)
	for e in w.ents.view.values(): if e.sub != "young" and not w.feature("wrath").hides(e) and (e.kind != "wreck" or e.pos.distance_to(w.player.p2()) < 260.0 or e.hopper): Hues.pip(m, P.call(e.pos), 4.0 if e.kind == "worm" else 2.6, UI.SPICE if e.kind in FRIENDS else (UI.GOOD if e.kind == "guard" else UI.BAD), _shape(e.kind))
	for f: Feature in w.features.values(): f.map(m, P)
	for id in seen(): var a: Dictionary = w.ents.people[id]; var q: Vector2 = P.call(_level(Vector2(a.pos.x, a.pos.z))); var f := Vector2(-sin(a.yaw), -cos(a.yaw)).rotated(chart.yaw); var l := PackedVector2Array([q + f * 9.0, q - f * 6.0 + f.orthogonal() * 6.0, q - f * 2.5, q - f * 6.0 - f.orthogonal() * 6.0, q + f * 9.0]); m.draw_colored_polygon(l.slice(0, 4), UI.BONE if id == w.my_id else UI.EYES); m.draw_polyline(l, UI.INK, 1.4, true)

## The pointer on the map. What features offer in `spots` can be read and pressed, the nearest first. A press on anything else is one on the ground there.
const TOUCH := 11.0   ## pixels from the middle of a mark that still count as on it
func _touch_map(e: InputEvent, m: Control) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: chart.closer(pow(1.25, (e.factor if e.factor > 0.0 else 1.0) * (1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)), e.position)
	elif e is InputEventMagnifyGesture: chart.closer(e.factor, e.position)
	elif e is InputEventPanGesture: chart.move(e.delta * 12.0)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: chart.take(e.position); m.accept_event(); return
		var press := chart.drop(); m.accept_event(); m.mouse_default_cursor_shape = Control.CURSOR_ARROW; if press: _press_map(e.position)
		return
	elif e is InputEventMouseMotion:
		if chart.held() and not e.button_mask & MOUSE_BUTTON_MASK_LEFT: chart.drop()   # it was let go over something else
		if chart.held(): chart.pull(e.position)
		var best := _spot_at(e.position) if not chart.pulled else []; m.tooltip_text = best[1] if best else ""; m.mouse_default_cursor_shape = Control.CURSOR_DRAG if chart.pulled else Control.CURSOR_POINTING_HAND if best else Control.CURSOR_ARROW; if not chart.pulled: return
	else: return
	m.accept_event(); _redraw_map()
func _spot_at(px: Vector2) -> Array:
	var best := []; var least := TOUCH
	for f: Feature in w.features.values(): for q: Array in f.spots(): var d := px.distance_to(chart.spot(q[0]) + (q[3] if q.size() > 3 else Vector2.ZERO)); if d < least: least = d; best = q
	return best
func _press_map(px: Vector2) -> void:
	if w.feature("tasks").choosing(): w.feature("tasks").touched(chart.place(px)); return   # the place of a task, whatever lies there
	var best := _spot_at(px); if best: best[2].call(); return
	if _where_now() == "": for f: Feature in w.features.values(): if f.touched(chart.place(px)): return   # pins are for the garden
## In its corner: which way is north, closer, farther, you.
func _map_buttons(m: Control) -> void:
	var v := UI.v(6); m.add_child(v); var tell := func(b: Button, t: String, a: String) -> void: b.custom_minimum_size = Vector2(38, 38); v.add_child(b); b.tooltip_text = t; b.mouse_entered.connect(func(): b.tooltip_text = t if a == "" else "%s   %s" % [t, Binds.hint(a)])   # the window is kept, the key may have moved since
	var turn := UI.button("", _turn_map); tell.call(turn, "Turns with you, or north up", "map_turn"); var n := Chart.Needle.new(); n.chart = chart; n.set_anchors_preset(Control.PRESET_FULL_RECT); n.mouse_filter = Control.MOUSE_FILTER_IGNORE; turn.add_child(n); live.append(n.queue_redraw)
	var step := func(by: float) -> void: chart.closer(by); _redraw_map()
	tell.call(UI.signed("closer", "", step.bind(1.5), false, true), "Closer", "map_in"); tell.call(UI.signed("farther", "", step.bind(1.0 / 1.5), false, true), "Farther", "map_out"); tell.call(UI.signed("me", "", func(): chart.find(w.player.p2()); _redraw_map(), false, true), "Where you are", "")
	v.position = Vector2(Chart.SIDE - 38.0 - 10.0, 10.0)

## Of something on the large map. A number is no name: it says how many are there, or which pad it is.
func _name(m: Control, at: Vector2, s: String, px: int, c: Color) -> void:
	if not s.is_valid_int() and not w.feature("layers").shows("names"): return
	var fo := UI.font("body", 600, 1); var o := at + Vector2(-fo.get_string_size(s, 0, -1, px).x * 0.5, px * 0.36); m.draw_string_outline(fo, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(UI.INK, 0.9)); m.draw_string(fo, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

func redo_settings() -> void: _rebuild()
func _preset(i: int, host) -> void:
	if i == 0: Settings.automatic(); host.redo_settings()
	elif i < 6: Settings.use_preset(i - 1); host.redo_settings()
## Shared by the main menu. Every graphics feature is separately adjustable.
func settings_page(c: Control, host, back: Callable) -> void:
	var groups := ["Display", "Lighting", "World", "Game", "Controls", "Sound", "Keys"]; var r := UI.head(c, "Settings"); r.add_child(UI.tabs(groups, set_tab, func(i): set_tab = i; host.redo_settings(), 13, true)); r.add_child(UI.button("Done", back, true))
	if set_tab < 3: var p := UI.h(14); c.add_child(p); p.add_child(UI.label("Preset", 14, UI.DIM)); p.add_child(UI.tabs(["Automatic"] + Settings.PRESETS + ["Custom"], 0 if Settings.auto else Settings.preset + 1 if Settings.preset >= 0 else 6, _preset.bind(host)))
	var v := UI.v(4)
	if groups[set_tab] == "Keys": v.add_child(KeysPage.new())
	for k in Settings.DEFS:
		var d: Array = Settings.DEFS[k]; if d[1] != groups[set_tab] or k == "discord" and Discord.app_id() == "" or k == "pranked" and not Data.RULES.has("pranks") or k == "swift" and not Settings.swift_card() or k == "update" and not Update.able(): continue
		var row := UI.h(16); row.custom_minimum_size.y = 46; var t := UI.v(0); t.custom_minimum_size.x = 520; t.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_child(t); t.add_child(UI.label(d[0], 15)); var help: String = d[6]; if k == "rt" and not RT.supported(): help = "Not available: " + RT.why()
		if k == "swift" and Settings.no_swift: help = "Not available: the graphics driver did not start with it."
		if help != "": t.add_child(UI.label(Pad.say(help), 13, UI.DIM))
		row.add_child(UI.gap())
		match d[2]:
			"bool": row.add_child(UI.toggle(Settings.v[k], func(x): Settings.put(k, x)))
			"opt": var o := UI.choice(d[4], Settings.v[k], func(x): Settings.put(k, x)); o.disabled = k == "rt" and not RT.supported(); row.add_child(o)
			"range": row.add_child(UI.number(Settings.v[k], d[4], _val.bind(k), 0.01 if k in PERCENT else 1.0, func(x): Settings.put(k, x)))
			"mic": var l := AudioServer.get_input_device_list(); var o := UI.choice(l if l else ["Default"], maxi(0, l.find(Settings.v[k])), func(x): Settings.put(k, l[x] if l else "Default"), 320.0); o.clip_text = true; row.add_child(o)
		v.add_child(row); v.add_child(UI.line())
	if groups[set_tab] == "Sound": var row := UI.h(16); row.custom_minimum_size.y = 46; var t := UI.v(0); t.add_child(UI.label("Hear yourself", 15)); t.add_child(UI.label("With headphones. Nobody else hears it.", 13, UI.DIM)); row.add_child(t); row.add_child(UI.gap()); Voice.mirror = UI.toggle(false, func(_x): pass); row.add_child(Voice.mirror); v.add_child(row)
	scroller = UI.scroll(v, Vector2(916, 480)); c.add_child(scroller)
## The unit goes on the value, so no setting needs a line that only says "Metres".
const PERCENT := ["scale", "master", "music", "sfx", "voice_vol", "ui", "shake", "post", "pad_zone", "pad_buzz"]
static func _val(x: float, k: String) -> String:
	if k in PERCENT: return "%d %%" % roundi(x * 100)
	return str(int(x)) + (" fps" if k == "target" else ("°" if k == "fov" else " m")) if x >= 20 else "%.2f" % x

var last: Control   ## the closing screen, while it is up
func _stay() -> void:
	last.queue_free(); w.player.control = not Con.shown(); Pad.mouse(Con.shown())
	for c: Control in [main, right, radar, overlay]: c.modulate.a = 1.0
func finale(d: Dictionary) -> void:
	close(); Sfx.play("prophecy"); w.player.control = false; Pad.mouse(true); var bg := ColorRect.new(); last = bg; bg.color = Color(UI.INK, 0.0); bg.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(bg); bg.create_tween().tween_property(bg, "color:a", 0.86, 3.0); for c: Control in [main, right, radar, overlay]: bg.create_tween().tween_property(c, "modulate:a", 0.0, 1.5)
	var v := UI.v(18); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.set_anchors_preset(Control.PRESET_FULL_RECT); bg.add_child(v)
	var made := 0; for k in d.made: made += d.made[k]
	for l in [UI.label("It is finished", int(minf(92.0, root.size.x * 0.06)), UI.BONE, "title", 300, 30), UI.label("To dress it, and to keep it. The garden keeps giving.", 20, UI.DIM, "body", 300), UI.label("%s in the garden     ◎ %s earned     %s goods made     %d raiders buried" % [UI.clock(d.time), UI.short(d.earned), UI.short(made), d.kills], 16)]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var r := UI.h(14); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r); r.add_child(UI.button("Keep going", _stay, true, 17)); if Net.sim and Net.keeper == null: r.add_child(UI.button("Start a second garden", func(): var n: int = w.planet + 1; var cr := w.crew; var nm := Net.sim.save_name + " II"; var ru: Dictionary = w.st.rules; World.onward(w.st); Net.host({crew = cr, planet = n, name = nm, rules = ru, lock = Net.lock}, Net.online, Net.my_port, Settings.profile.upnp), false, 17))

# ---------------------------------------------------------------- stations: reading is free everywhere, doing needs the place. See Sim._at
var way := ""   ## the station you asked the way to. The mark in the world leads there until you arrive
func open_station(b: Factory.B) -> void: open({study = "research", altar = "wonders"}.get(b.type, b.type))
## Metres to the closest one: 0 within reach, below 0 if there is none.
func off(type: String) -> float:
	var b: Factory.B = w.fac.station(type, w.player.p2()); if b == null: return -1.0
	var d := Factory.gap(b, w.player.p2()); return 0.0 if d <= Factory.use(b) else d
## Shows the way there, or puts it in your hand if nobody has built it yet.
func go_to(type: String) -> void:
	close(); if off(type) < 0.0: w.player.set_build(type); w.feature("copy").chose()
	elif off(type) > 0.0: way = type
func _off_text(type: String) -> String: var n: String = Data.BUILDINGS[type].name; var d := off(type); return "%s, %d m" % [n, d] if d > 0.0 else "Build %s%s" % ["" if type == "law" else "an " if n[0] == "A" else "a ", n.to_lower()]   # the tables are two
## Says where a window's work is done. While you stand there it says nothing, and everybody sees that somebody works at it.
func _place(type: String) -> Button:
	var b := UI.button("", go_to.bind(type), true, 13); var last_ := [0]
	live.append(func():
		var d := off(type); b.visible = d != 0.0 and (d > 0.0 or Data.knows(Data.BUILDINGS[type], w.st.techs)); if b.visible: b.text = _off_text(type)
		if d == 0.0 and win != null and Net.ms() - last_[0] > 2500: last_[0] = Net.ms(); Net.send("use", [w.fac.station(type, w.player.p2()).id]))
	live.back().call(); return b
## At the station a card teaches. Anywhere else, or while something is missing, it sets the goal the crew saves up for.
func _can_learn(it: Dictionary, co: float) -> bool: return off("study") == 0.0 and w.cant_afford(it) == "" and w.st.credits >= co
func _learner(b: Button, it: Dictionary, co: float, k: String) -> void: b.disabled = false; b.text = "Learn" if _can_learn(it, co) else ("Drop goal" if _goal_is("tech", k) else "Set goal")
func _learn(k: String, it: Dictionary, co: float) -> void:
	if _can_learn(it, co): Net.send("research", [k]); return
	_aim("tech", k)
func _goal_is(kind: String, k: String) -> bool: return w.st.get("goals", []).any(func(g): return g[0] == kind and g[1] == k)
## Sets a goal or drops it, or moves it to the front.
func _aim(kind: String, k: String, first := false) -> void:
	var on := first or not _goal_is(kind, k); var l := Sim.aimed(w.st.get("goals", []), [kind, k, w.my_stat()[1]], on, first)
	Net.send("goal_first" if first else "goal", [kind, k, on]); w.st.goals = l; _pin_now(); _live()
func _aimer(kind: String, k: String) -> Button: var b := UI.button("", _aim.bind(kind, k), false, 13); live.append(func(): b.text = "Drop goal" if _goal_is(kind, k) else "Set goal"); live.back().call(); return b
## All goals of the crew in their order, on top of the research.
func _aims(v: Control) -> Control:
	var g := UI.grid(3, 12); v.add_child(g); live.append(func():
		var l: Array = w.st.get("goals", []); g.visible = l.size() > 0; if not _changed(g, [l]): return
		for q in g.get_children(): g.remove_child(q); q.queue_free()
		for i in l.size():
			var a: Array = l[i]; var p := UI.card(8, i == 0); p.custom_minimum_size.x = 310; var r := UI.h(8); p.add_child(r); r.add_child(UI.mark("goal", 15, UI.AMBER if i == 0 else UI.DIM)); var n := UI.label(Data.goal_name(a[0], a[1]), 15); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; r.add_child(n)
			if i > 0: r.add_child(UI.button("First", _aim.bind(a[0], a[1], true), false, 13))
			r.add_child(UI.button("Drop", _aim.bind(a[0], a[1]), false, 13)); Search.mark(p, [Data.goal_name(a[0], a[1])]); g.add_child(p)); live.back().call(); return g
## What can be bought: the same cards in the market, where they only say where to go, and at the station itself.
func _fleet(v: Control, kinds: Array) -> void:
	var seen := w.ents.view.values(); var hc: int = seen.filter(func(e): return e.kind == "harvester" and e.sub == "").size(); var tc: int = seen.filter(func(e): return e.kind == "thopter").size()
	for k in kinds:
		var q: Array = {harvester = [hc >= int(Data.CREWS[w.crew].fleet), "%d of %d in the field" % [hc, Data.CREWS[w.crew].fleet]], thopter = [tc >= int(Data.THOPTER.most), "%d of %d in the field" % [tc, Data.THOPTER.most]]}.get(k, [])
		if Data.BIRDS.has(k): var d: Dictionary = Data.BIRDS[k]; var n: int = seen.filter(func(e): return e.kind == k).size(); q = [n >= int(d.most), "%d of %d in the field\n%s" % [n, d.most, d.say]]
		if k == "boat": var n: int = seen.filter(func(e): return e.kind == k).size(); q = [n >= int(Data.BOAT.most), "%d of %d in the field\n%s" % [n, Data.BOAT.most, Data.BOAT.say]]
		if q.is_empty(): var there: bool = seen.any(func(e): return e.sub == k); q = [there, Data.GIANTS[k].say + (" You have it" if there else "")]
		var cost: Dictionary = Data.ware(k).cost; var price: float = w.ware_price(k)
		var p := UI.card(16); var r := UI.h(20); p.add_child(r); r.add_child(UI.icon(k, 120)); var t := UI.v(6); r.add_child(t); t.add_child(UI.label(Data.ware(k).name, 20, UI.BONE, "body", 600)); t.add_child(UI.label(q[1], 14, UI.DIM)); t.add_child(UI.cost(cost, w.stock(), price, w.st.credits)); r.add_child(UI.gap()); v.add_child(p)
		var at: String = Data.SOLD_AT.get(k, ""); var b := UI.button("", _order.bind(k, at), true); var s := UI.v(8); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(s); s.add_child(b); if not q[0]: s.add_child(_aimer("buy", k))
		live.append(func(): var known_: bool = w.st.techs.has(k); var here: bool = at == "" or off(at) == 0.0; b.text = "Research first" if not known_ else ("Buy" if here else _off_text(at)); b.disabled = not known_ or here and (w.st.credits < price or w.cant_afford(cost) != "")); live.back().call()
func _fleet_key() -> String: return "%d,%s" % [w.st.techs.size(), w.ents.view.values().filter(func(e): return e.kind in Data.DRIVEN).map(func(e): return e.id)]
func _order(k: String, at: String) -> void:
	if at != "" and off(at) != 0.0: go_to(at); return
	Net.send(k); _rebuild.call_deferred()
func _garage(c: Control) -> void:
	var ways := UI.h(8); ways.add_child(UI.button("Orders", open.bind("orders"))); ways.add_child(_place("garage")); _head(c, Data.BUILDINGS.garage.name, ways); var v := UI.v(8); _scroll(c, v, Vector2(860, 420)); _fleet(v, ["harvester"])
	_mine(v, func(e): return e.kind == "harvester" and e.sub == "")
func _airfield(c: Control) -> void:
	_head(c, Data.BUILDINGS.airfield.name, _place("airfield")); var v := UI.v(8); _scroll(c, v, Vector2(860, 460)); _fleet(v, ["thopter"] + Data.GIANTS.keys()); _mine(v, func(e): return e.kind in ["thopter", "airlifter"] or Data.GIANTS.has(e.sub))
func _nest(c: Control) -> void:
	_head(c, Data.BUILDINGS.nest.name, _place("nest")); var v := UI.v(8); _scroll(c, v, Vector2(860, 460)); _fleet(v, Data.BIRDS.keys()); _mine(v, func(e): return Data.BIRDS.has(e.kind))
func _jetty(c: Control) -> void:
	_head(c, Data.BUILDINGS.jetty.name, _place("jetty")); var v := UI.v(8); _scroll(c, v, Vector2(860, 310)); _fleet(v, ["boat"]); _mine(v, func(e): return e.kind == "boat")
## What the crew already has of these, how full it is and where it stands.
func _mine(v: Control, which: Callable) -> void:
	_rows(w.ents.view.values().filter(which), func(e):
		var p := UI.card(12); var r := UI.h(14); p.add_child(r); var big: bool = Data.GIANTS.has(e.sub); var full: bool = e.kind == "harvester"
		if full: var ring := UI.Ring.new(40); ring.color = UI.SPICE; r.add_child(ring); live.append(func(): var cap: float = Data.GIANTS[e.sub].cap if big else _harv(e).cap; ring.value = e.hopper / cap; ring.text = "%d" % (100.0 * e.hopper / cap))
		var l := UI.label("", 14); r.add_child(l); r.add_child(UI.gap()); var m := UI.label("", 14, UI.DIM); r.add_child(m); var home: Control = w.feature("recall").button(e); if home: r.add_child(home)
		v.add_child(p); var name_: String = Data.GIANTS[e.sub].name + ". " if big else (Data.BIRDS[e.kind].name + ". " if Data.BIRDS.has(e.kind) else "Fishing boat. " if e.kind == "boat" else "Wheel of eyes. " if e.kind == "thopter" else ("Cherub. " if e.kind == "airlifter" else ""))
		live.append(func():
			var who: Array = w.st.players.filter(func(q): return q[0] == e.driver); l.text = name_ + (who[0][1] if who else (_halt(e) if _halt(e) else "On autopilot") if e.auto and not w.feature("wrath").chained.has(e.id) else "In chains" if w.feature("wrath").chained.has(e.id) else "On its way" if e.state in ["away", "land", "out", "home"] else "Stands still"); m.text = "%d m away" % e.pos.distance_to(w.player.p2())); live.back().call())
func _workshop(c: Control) -> void:
	var x := UI.h(10); var tabs := UI.tabs(["Weapons", "Gear"], Armoury.page, func(i: int): Armoury.page = i, 13, true); tabs.set_meta("main", true); x.add_child(tabs); x.add_child(_place("workshop")); _head(c, Data.BUILDINGS.workshop.name, x)
	var pages := UI.v(0); _scroll(c, pages, Vector2(860, 480)); var arms := UI.v(8); pages.add_child(arms); var v := UI.v(8); pages.add_child(v); v.set_meta("arms", arms)   # what features lay out here goes with the gear, the armoury on the first page
	live.append(func():
		arms.visible = Armoury.page == 0; v.visible = not arms.visible
		for i in 2: var b: Button = tabs.get_child(0).get_child(i); b.add_theme_stylebox_override("normal", UI.box(UI.SPICE, 6, UI.LOW) if i == Armoury.page else UI.clear_box(UI.LOW))); live.back().call()
	var arming: Feature = w.feature("arms"); arming.bench("workshop", v)   # at once: it is what you see first, and the highlight of a controller looks for it
	var ids := Data.GEAR.keys().filter(func(k): return Data.GEAR[k].has("tech") or w.has_gear(k)); ids.sort_custom(func(a, b): return _gear_order(a) < _gear_order(b))
	_rows(ids, func(k):
		var d: Dictionary = Data.GEAR[k]; var known_: bool = not d.has("tech") or w.st.techs.has(d.tech); var have: bool = w.has_gear(k)
		var p := UI.card(12); if not known_: p.modulate.a = 0.42
		var r := UI.h(20); p.add_child(r); r.add_child(UI.icon("gear_" + k, 84)); var t := UI.v(5); r.add_child(t); t.add_child(UI.label(d.name, 19, UI.BONE, "body", 600)); t.add_child(UI.label(Pad.say(d.say), 14, UI.DIM)); r.add_child(UI.gap()); v.add_child(p)
		if have: r.add_child(UI.label("Yours", 14, UI.GOOD)); return
		if known_: t.add_child(UI.cost(d.cost, w.stock(), 0.0, w.st.credits))
		var b := UI.button("", _make.bind(k), true); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
		live.append(func(): var here := off("workshop") == 0.0; b.text = "Rank %d: %s" % [Data.TECHS[d.tech].level, Data.TECHS[d.tech].name] if not known_ else ("Make" if here else _off_text("workshop")); b.disabled = not known_ or here and w.cant_afford(d.cost) != ""); live.back().call())
	_rows(w.features.values().filter(func(f): return f != arming), func(f: Feature): f.bench("workshop", v))
## First what can be made now, then what is done, then what nobody knows yet.
func _gear_order(k: String) -> int: return Data.GEAR.keys().find(k) + (20 if Data.GEAR[k].has("tech") and not w.st.techs.has(Data.GEAR[k].tech) else 10 if w.has_gear(k) else 0)
func _make(k: String) -> void:
	if off("workshop") != 0.0: go_to("workshop"); return
	Net.send("craft", [k])
## The hand press in the shack: three cards above the stores, while you stand there.
func _press(c: Control) -> void:
	var r := UI.h(10); c.add_child(r); live.append(func(): r.visible = w.fac.store_near(w.player.p2()) != null); live.back().call()
	for k in Data.PRESS:
		var p := UI.card(10); p.custom_minimum_size = Vector2(252, 54); var q := UI.h(8); p.add_child(q); r.add_child(p); var from: String = Data.PRESS[k].keys()[0]
		for i in [[from, Data.PRESS[k][from]], [k, Data.PRESS_MAKES]]: q.add_child(UI.label(str(i[1]), 14)); q.add_child(UI.Chip.make(i[0], 22)); if i[0] == from: q.add_child(UI.label("→", 16, UI.DIM))
		q.add_child(UI.gap()); var b := UI.button("Press", func(): Net.send("press", [k]), true, 13); b.custom_minimum_size.x = 70; q.add_child(b)
		live.append(func():
			var me := w.my_stat(); var busy: String = me[8] if me.size() > 9 else ""; b.disabled = busy != "" or w.have(from) < Data.PRESS[k][from]; b.text = "%d s" % ceili(me[9]) if busy == k else "Press"); live.back().call()
## What stands before a goal besides its price, or "".
func _goal_waits(kind: String, k: String) -> String:
	if kind == "tech": return "" if w.st.level >= Data.TECHS[k].level else "Opens at rank %d" % Data.TECHS[k].level
	return "" if w.st.techs.has(k) or kind == "build" and w.may_build(k) else "Research %s first" % Data.TECHS[Data.goal_needs(kind, k)].name
## What the crew saves up for, under the guide: what is missing, or that it is ready.
var pin_card: UI.Plate; var _pin_v: Control; var _pin_key := []
func _pin_below() -> void: pin_card.position.y = obj_card.position.y + obj_card.size.y + 8.0 if obj_card.visible else 14.0
## A large interface on a small screen has no room for it below the guide: there it is read in the research window.
func _pin_now() -> void:
	var l: Array = w.st.get("goals", []).filter(func(g): return g[0] != "tech" or not w.st.techs.has(g[1])); var f: Feature = w.features.get("tasks"); var todo: Array = f.mine() if f else []; pin_card.visible = (l.size() > 0 or todo.size() > 0) and (root.size.y > 600.0 or not obj_card.visible); if l.is_empty() and todo.is_empty(): _pin_key = []; return
	pin_card.modulate.a = obj_card.modulate.a; _pin_below()
	if l.is_empty():
		if _pin_key != [todo]: _pin_key = [todo]; _pin_clear(); _pin_tasks(todo)
		return
	var kind: String = l[0][0]; var k: String = l[0][1]; var it := w.goal_items(l[0]); var co := w.goal_price(l[0]); var why := _goal_waits(kind, k); var ready_: bool = why == "" and w.cant_afford(it) == "" and w.st.credits >= co; var at: String = "study" if kind == "tech" else Data.SOLD_AT.get(k, "")
	var key := [root.size.y > 700.0, l, todo, why, ready_, co, w.st.credits >= co, at != "" and w.fac.station(at, w.player.p2()) != null] + it.keys().map(func(i): return mini(w.have(i), it[i])); if key == _pin_key: return
	_pin_key = key; var v := _pin_v; _pin_clear()
	var h := UI.h(8); v.add_child(h); h.add_child(UI.label(Data.goal_name(kind, k), 14, UI.BONE, "body", 600)); h.add_child(UI.gap()); if w.st.players.size() > 1: h.add_child(UI.label(l[0][2], 13, UI.DIM))
	if ready_: v.add_child(UI.wrap(UI.label("Ready to build" if at == "" else "Ready. %s %s" % ["Go to the" if key[6] else "Build %s" % ("an" if Data.BUILDINGS[at].name[0] in "AEIOU" else "a"), Data.BUILDINGS[at].name.to_lower()], 13, UI.GOOD), 214))
	elif why != "": v.add_child(UI.wrap(UI.label(why, 13, UI.DIM), 214))
	else:
		var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 6); g.custom_minimum_size.x = 214; v.add_child(g); if co > 0.0: g.add_child(UI.label(Hues.lack("◎ " + UI.short(co), w.st.credits < co), 13, UI.BONE if w.st.credits >= co else UI.BAD))
		for i in it: var n: int = mini(w.have(i), it[i]); var pair := UI.h(3); g.add_child(pair); pair.add_child(UI.Chip.make(i, 14)); pair.add_child(UI.label(Hues.lack("%s / %s" % [UI.short(n), UI.short(it[i])], n < it[i]), 13, UI.BONE if n >= it[i] else UI.BAD))
	if l.size() > 1 and root.size.y > 700.0: v.add_child(UI.wrap(UI.label("Then " + ", ".join(l.slice(1, 4).map(func(g): return Data.goal_name(g[0], g[1]))) + (" and %d more" % (l.size() - 4) if l.size() > 4 else ""), 13, UI.DIM), 214))
	_pin_tasks(todo)
func _pin_clear() -> void: for z in _pin_v.get_children(): _pin_v.remove_child(z); z.queue_free()
## Under the goals: what you have taken on, a line each.
func _pin_tasks(l: Array) -> void:
	for t: String in l:
		var h := UI.h(7); _pin_v.add_child(h); h.add_child(UI.mark("task", 12.0, UI.BONE)); var n := UI.label(t, 13); n.custom_minimum_size.x = 195; n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(n)
	pin_card.reset_size()
## The contracts the crew has accepted, under the goals: what is missing and the time left. Everybody sees them, unless you unpin one
## for your own screen. A contract has no id: it is known by house, good and number, and forgotten when it is gone.
var deal_card: UI.Plate; var _deal_v: VBoxContainer; var unpinned: Array = []; var _deals := []; var _deal_rows := []
static func _deal(c: Dictionary) -> Array: return [c.house, c.item, c.n]
func _pin_button(c: Dictionary) -> Button:
	var id := _deal(c); var b := UI.button("Pin" if unpinned.has(id) else "Unpin", _unpin.bind(id)); b.custom_minimum_size.x = 76; live.append(func(): b.text = "Pin" if unpinned.has(id) else "Unpin"); return b
func _unpin(id: Array) -> void:
	if unpinned.has(id): unpinned.erase(id)
	else: unpinned.append(id)
	_deal_now(); _live()
func _deal_below() -> void:
	var y := 14.0; for c: Control in [obj_card, pin_card]: if c.visible: y = maxf(y, c.position.y + c.size.y + 8.0)
	if deal_card.position.y != y: deal_card.position.y = y
## Like the goals it makes way where there is no room below the guide.
func _deal_now() -> void:
	var all: Array = w.st.get("contracts", []); var there := all.map(_deal); unpinned = unpinned.filter(func(q): return there.has(q))
	var l := all.filter(func(c): return c.on and not unpinned.has(_deal(c))).slice(0, 3)
	deal_card.visible = l.size() > 0 and (root.size.y > 600.0 or not obj_card.visible)
	var ids := l.map(_deal); if ids != _deals: _deals = ids; _deal_lines(l)
	if not deal_card.visible: return
	for i in l.size():
		var c: Dictionary = l[i]; var q: Array = _deal_rows[i]; var want: int = c.n - c.get("got", 0); var have: int = mini(w.st.storage.get(c.item, 0), want); var full := have >= want
		q[0].text = "%s / %s" % [UI.short(have), UI.short(want)]; q[0].add_theme_color_override("font_color", UI.GOOD if full else UI.BAD)
		q[2].text = UI.clock(c.left); q[2].add_theme_color_override("font_color", UI.BAD if c.left <= Data.CONTRACT_WARN else UI.BONE)
		q[1].visible = full; if full and q[3].get_combined_minimum_size().x > 214.0: q[1].visible = false   # only if there is room
	deal_card.modulate.a = obj_card.modulate.a; deal_card.reset_size(); _deal_below()
func _deal_lines(l: Array) -> void:
	for z in _deal_v.get_children(): _deal_v.remove_child(z); z.queue_free()
	_deal_rows = []
	for c in l:
		var r := UI.h(6); r.custom_minimum_size.x = 214; _deal_v.add_child(r); r.add_child(UI.Chip.make(c.item, 14)); var n := UI.label("", 13); r.add_child(n)
		var ready_ := UI.label("Ready to deliver", 13, UI.GOOD); r.add_child(ready_); r.add_child(UI.gap()); var t := UI.label("", 13); r.add_child(t); _deal_rows.append([n, ready_, t, r])
