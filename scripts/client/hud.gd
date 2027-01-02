extends CanvasLayer
## In-game interface. Plates and instruments are built once and updated from the 2 Hz state message. They hang from the
## edges of the picture and hold still: shaders move what moves. Windows are rebuilt only when something structural
## changes, numbers inside them update through `live` callbacks.

var still := false     ## where it is dark and there is nothing to do: only talk and questions are left on the picture
var covered := false   ## a feature lies over the whole picture: nothing under it is drawn
var w: World; var root := Control.new(); var main := Control.new(); var live: Array = []; var win: UI.Plate; var tab := ""; var scroller: ScrollContainer; var machine: Factory.B   ## main: what makes room for a window
var counter: Label; var rank: Label; var obj_card: UI.Plate; var obj_text: Label; var credits: Label; var clock: Label
var right: VBoxContainer; const W_ := 200.0   ## width of the column at the right
var r_hp := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(130, 18), UI.BONE); var r_sh := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(130, 9), UI.EYES, 0, UI.BONE, {parts = 6.0}); var r_pack := UI.Gauge.new(UI.Gauge.HEAP, Vector2(54, 40), UI.SPICE, UI.TEXT)
var r_breath := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(84, 15), UI.BAD, 0, UI.BONE, {parts = float(Data.GAIT.breaths)}); var breath: UI.Plate; var _rested := 9.0; var _gasp := 0.0   ## the breaths for a dash, seconds since the last one is back, 1..0 after one was asked for in vain. Not made in BONE: a gauge takes that for the colour it has already, and stays white
var bare: UI.Keys   ## what the key for more and less on the screen does next
var bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(150, 10), UI.SPICE, 0, UI.BONE, {parts = 10.0}); var obj_bar := UI.Gauge.new(UI.Gauge.BAR, Vector2(214, 8), UI.SPICE)
var top: UI.Plate
@warning_ignore("shadowed_variable_base_class")
var tr: UI.Plate
var vit: UI.Plate; var hp_box: HBoxContainer; var hp_l: Label; var pw_box: VBoxContainer; var money_box: HBoxContainer; var pw_l: Label; var sign_l: Label; var radar: Control; var disc: ColorRect; var obj_why: Label; var _step := -1; var _tips := []; var tip_card: Control; var _why_t := 0.0; var _arc := false; var _whole := false; var _lasts := false; var _dug := false   ## _why_t: seconds the reason of a step is still shown, _lasts: the band has news that lasts
var owed: HBoxContainer; var _owed := 0   ## the goods the next rank asks for, under the rank, and what they say
var toasts := UI.v(6); var prompt: UI.Plate; var prompt_l: Label; var prompt_k: Label; var prompt_b := UI.Keys.make("{use}", UI.NOTE); var prompt_s := UI.Keys.make("", UI.NOTE); var prompt_g: UI.Gauge; var prompt_c := UI.h(0); var readout: Readout; var _costs := ""; var hint: UI.Keys; var hint_box: UI.Plate; var _sit := ""; var _sit_t := 0.0; var _faded := 1.0; var overlay := Control.new(); var chat: LineEdit; var banner: UI.Plate; var ban_t: Label; var ban_s: Label; var perf: Label; var shown_credits := 0.0; var shown_ext := -1.0; var ach_q: Array = []; var ach_busy := false; var land: ImageTexture; var dead_l: Label; var dead_box: UI.Plate; var silent: UI.Plate

## What is only made anew when its numbers change is made anew for other colours too.
func _hues() -> void: _pin_key = []
## One window each, in a file of its own, see windows/page.gd. Any other tab is the window of the feature of that name.
const WINDOWS := {
	airfield = "res://scripts/client/windows/fleet.gd",
	build = "res://scripts/client/windows/build.gd",
	crew = "res://scripts/client/windows/crew.gd",
	deeds = "res://scripts/client/windows/deeds.gd",
	garage = "res://scripts/client/windows/fleet.gd",
	invite = "res://scripts/client/windows/invite.gd",
	jetty = "res://scripts/client/windows/fleet.gd",
	journal = "res://scripts/client/windows/pause.gd",
	machine = "res://scripts/client/windows/machine.gd",
	map = "res://scripts/client/windows/map.gd",
	market = "res://scripts/client/windows/market.gd",
	nest = "res://scripts/client/windows/fleet.gd",
	pause = "res://scripts/client/windows/pause.gd",
	problem = "res://scripts/client/windows/problem.gd",
	research = "res://scripts/client/windows/research.gd",
	rules = "res://scripts/client/windows/rules.gd",
	settings = "res://scripts/client/windows/settings.gd",
	stores = "res://scripts/client/windows/stores.gd",
	workshop = "res://scripts/client/windows/workshop.gd",
}
var pages := {}   ## id -> Page
func _ready() -> void:
	Settings.hues.connect(_hues)
	for id: String in WINDOWS: var page: Page = load(WINDOWS[id]).new(); page.hud = self; page.w = w; page.id = id; pages[id] = page
	layer = 5; root.theme = UI.theme(); for c: Control in [root, overlay, main]: c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root); root.resized.connect(func(): if cur: _fit(cur)); overlay.draw.connect(_draw_overlay); root.add_child(overlay); root.add_child(main)
	var im := Image.create_from_data(1025, 1025, false, Image.FORMAT_RF, w.terrain.nat.patch(0, 0, 1025).to_byte_array()); im.convert(Image.FORMAT_RH); im.generate_mipmaps(); land = ImageTexture.create_from_image(im)
	# news comes down from behind the lintel
	banner = UI.Plate.new(Vector4(36, 8, 36, 0), {cut = Vector4(0, 0, 14, 14), foot = 28.0}); var bv := UI.v(0); banner.add_child(bv); ban_t = UI.label("", UI.GREAT, UI.BONE, "title", 300, 10); ban_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bv.add_child(ban_t); ban_s = UI.label("", UI.NOTE, UI.STAMP, "body", 600); ban_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ban_s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; ban_s.custom_minimum_size.y = 28; bv.add_child(ban_s); anchor(banner, 0.5, 0, Vector2.ZERO, Vector2.ZERO); banner.grow_horizontal = Control.GROW_DIRECTION_BOTH; banner.visible = false
	# the manna strip. The big number: one planet, one counter, everybody watches it climb. Under it only news that lasts
	top = UI.Plate.new(Vector4(20, 12, 20, 6), {cut = Vector4(0, 0, 12, 12)}); anchor(top, 0.5, 0, Vector2(0, -8), Vector2.ZERO); top.grow_horizontal = Control.GROW_DIRECTION_BOTH; var tv := UI.v(3); top.add_child(tv); var cw := UI.h(10); cw.alignment = BoxContainer.ALIGNMENT_CENTER; tv.add_child(cw)
	counter = UI.glow(UI.label("0", UI.TITLE, UI.AMBER, "num", 600)); cw.add_child(counter); cw.add_child(bar); rank = UI.label("", UI.NOTE, UI.STAMP, "body", 700); rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; rank.visible = false; tv.add_child(rank); owed = UI.h(12); owed.alignment = BoxContainer.ALIGNMENT_CENTER; owed.visible = false; tv.add_child(owed)
	# what to do next, on the left wall
	obj_card = UI.Plate.new(Vector4(24, 8, 14, 9), {cut = Vector4(0, 12, 12, 0), bar = UI.SPICE, bar_w = 9.0}); anchor(obj_card, 0, 0, Vector2(-8, 14), Vector2.ZERO); var ov := UI.v(4); obj_card.add_child(ov); obj_text = UI.wrap(UI.label("", UI.NOTE, UI.BONE, "body", 500), 214); ov.add_child(obj_text); obj_why = UI.wrap(UI.label("", UI.NOTE, UI.DIM), 214); ov.add_child(obj_why); ov.add_child(obj_bar)
	pin_card = UI.Plate.new(Vector4(24, 7, 14, 8), {cut = Vector4(0, 12, 12, 0), bar = UI.COPPER, bar_w = 9.0}); anchor(pin_card, 0, 0, Vector2(-8, 100), Vector2.ZERO); pin_card.visible = false; _pin_v = UI.v(3); pin_card.add_child(_pin_v)
	deal_card = UI.Plate.new(Vector4(24, 7, 14, 8), {cut = Vector4(0, 12, 12, 0), bar = UI.AMBER, bar_w = 9.0}); anchor(deal_card, 0, 0, Vector2(-8, 180), Vector2.ZERO); deal_card.visible = false; _deal_v = UI.v(3); deal_card.add_child(_deal_v)
	for c: Control in [obj_card, pin_card]: c.item_rect_changed.connect(_deal_below); c.visibility_changed.connect(_deal_below)
	# the compass in the corner with the serpent on its rim, under it money and the hour, and power only when it matters
	var col := UI.v(6); right = col; anchor(col, 1, 0, Vector2(-W_ - 12.0, 10), Vector2(W_, 0), root); col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar = Control.new(); radar.custom_minimum_size = RC * 2.0; radar.size_flags_horizontal = Control.SIZE_SHRINK_END; radar.mouse_filter = Control.MOUSE_FILTER_IGNORE; radar.draw.connect(_draw_radar); col.add_child(radar); var across := (RR + RIM + 12.0) * 2.0; disc = land_rect(Vector2(across, across), false); disc.position = RC - disc.size * 0.5; disc.show_behind_parent = true; radar.add_child(disc)
	sign_l = UI.label("", UI.NOTE, UI.BAD, "body", 700); outline(sign_l); sign_l.custom_minimum_size.x = RC.x * 2.0; sign_l.size_flags_horizontal = Control.SIZE_SHRINK_END; sign_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sign_l.visible = false; col.add_child(sign_l)
	tr = UI.tag(Vector4(12, 5, 14, 6)); tr.size_flags_horizontal = Control.SIZE_SHRINK_END; col.add_child(tr); var rv := UI.v(2); tr.add_child(rv); var mh := UI.h(12); rv.add_child(mh); money_box = UI.h(5); mh.add_child(money_box); money_box.add_child(UI.label("◎", UI.NOTE, UI.SPICE_PEN)); credits = UI.glow(UI.label("0", UI.LEAD, UI.AMBER, "num", 600)); money_box.add_child(credits); clock = UI.label("", UI.NOTE, UI.DIM, "num", 500); clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL; clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER; clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; mh.add_child(clock)
	pw_box = UI.v(0); rv.add_child(pw_box); pw_l = UI.label("", UI.NOTE, UI.BONE, "body", 600); pw_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; pw_box.add_child(pw_l); pw_box.visible = false
	bare = UI.Keys.make("", UI.NOTE, 1.0); rv.add_child(bare)   # always there: whoever misses a gauge has to find the key without looking for it
	# who is speaking, under the compass
	talk_box = UI.tag(Vector4(10, 5, 12, 6)); talk_box.size_flags_horizontal = Control.SIZE_SHRINK_END; talk_box.visible = false; col.add_child(talk_box); var tb := UI.v(1); talk_box.add_child(tb)
	for i in 4: var q := UI.h(7); tb.add_child(q); var g := UI.Gauge.new(UI.Gauge.FLAME, Vector2(14, 18), UI.FIRE); var n := UI.label("", UI.NOTE, UI.BONE, "body", 500); var z := UI.label("in tongues", UI.NOTE, UI.DIM); for c: Control in [g, n, z]: q.add_child(c)
	for q in tb.get_children(): talk_rows.append(q); q.visible = false
	# behind the sill, and only up while a breath is missing
	breath = UI.Plate.new(Vector4(14, 8, 14, 8), {cut = Vector4(12, 12, 0, 0)}); breath.add_child(r_breath); anchor(breath, 0.5, 1, Vector2.ZERO, Vector2.ZERO); breath.grow_horizontal = Control.GROW_DIRECTION_BOTH; breath.grow_vertical = Control.GROW_DIRECTION_BEGIN; breath.visible = false; breath.modulate.a = 0.0
	# the sill: what your body holds
	vit = UI.Plate.new(Vector4(18, 7, 18, 16), {cut = Vector4(12, 12, 0, 0)}); anchor(vit, 0.5, 1, Vector2(0, 8), Vector2.ZERO); vit.grow_horizontal = Control.GROW_DIRECTION_BOTH; vit.grow_vertical = Control.GROW_DIRECTION_BEGIN; var vh := vitals; vit.add_child(vh)
	hp_box = UI.h(8); vh.add_child(hp_box); hp_l = UI.label("", UI.LEAD, UI.BONE, "num", 700); hp_l.custom_minimum_size.x = 40; hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hp_box.add_child(hp_l); var hv := UI.v(3); hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hp_box.add_child(hv); hv.add_child(r_hp); hv.add_child(r_sh); vh.add_child(r_pack)
	anchor(toasts, 0, 1, Vector2(-8, -350), Vector2(350, 240), root); toasts.alignment = BoxContainer.ALIGNMENT_END; toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint = UI.Keys.make("", UI.NOTE, 1.0); hint_box = UI.Plate.new(Vector4(16, 7, 22, 7), {cut = Vector4(12, 0, 0, 12)}); hint_box.add_child(hint); hint_box.grow_vertical = Control.GROW_DIRECTION_BEGIN; anchor(hint_box, 1, 1, Vector2(8, -22), Vector2.ZERO)
	prompt = UI.tag(Vector4(12, 8, 16, 9)); anchor(prompt, 0.5, 0.5, Vector2(0, 84), Vector2.ZERO); prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH; var pr := UI.h(10); prompt.add_child(pr); prompt_k = UI.label("E", UI.NOTE, UI.STAMP, "body", 700); prompt_k.add_theme_stylebox_override("normal", UI.box(UI.STONE, 4, Vector2(8, 1))); pr.add_child(prompt_k); pr.add_child(prompt_b); prompt_l = UI.label("", UI.NOTE, UI.BONE, "body", 500); pr.add_child(prompt_l); pr.add_child(prompt_s); pr.add_child(prompt_c); prompt.visible = false
	prompt_g = UI.Gauge.new(UI.Gauge.BAR, Vector2(180, 8), UI.SPICE); anchor(prompt_g, 0.5, 0.5, Vector2(-90, 130), Vector2(180, 8)); prompt_g.visible = false
	readout = Readout.new(); readout.visible = false; main.add_child(readout)
	var nr := UI.h(8); nr.add_child(no_sign); nr.add_child(no_l); no_plate.add_child(nr); no_plate.visible = false; main.add_child(no_plate)
	dead_box = UI.Plate.new(Vector4(44, 16, 44, 18), {cut = Vector4(18, 18, 18, 18)}); dead_l = UI.title("", UI.GREAT, UI.BAD); dead_box.add_child(dead_l); anchor(dead_box, 0.5, 0.42, Vector2.ZERO, Vector2.ZERO, root); dead_box.grow_horizontal = Control.GROW_DIRECTION_BOTH; dead_box.visible = false
	silent = UI.tag(Vector4(18, 8, 18, 9), UI.BAD); silent.add_child(UI.label("The host does not answer", UI.TEXT, UI.BONE, "body", 500)); anchor(silent, 0.5, 0.42, Vector2(0, -14), Vector2.ZERO, root); silent.grow_horizontal = Control.GROW_DIRECTION_BOTH; silent.grow_vertical = Control.GROW_DIRECTION_BEGIN; silent.z_index = 1; silent.visible = false   # over a window too. It hangs from where dead_box begins, upwards
	chat = UI.edit("", "Say something", func(_t): pass, 420); anchor(chat, 0, 1, Vector2(24, -84), Vector2(420, 40), root); chat.visible = false; chat.text_submitted.connect(func(t): if t.strip_edges() != "": Net.send("chat", [t]); _chat(false)); perf = UI.label("", UI.NOTE, UI.BONE, "body", 500); outline(perf); anchor(perf, 0, 0, Vector2(24, 170), Vector2(400, 60), root)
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
func land_rect(s: Vector2, full: bool) -> ColorRect:
	var c := ColorRect.new(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/disc.gdshader"); m.set_shader_parameter("high", land); m.set_shader_parameter("grain_t", UI.cast_tex()); m.set_shader_parameter("size", s); m.set_shader_parameter("whole", full); m.set_shader_parameter("r", RR); m.set_shader_parameter("rim", RIM); m.set_shader_parameter("span", RADAR * 2.0 / 2048.0); c.material = m; c.size = s; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
## A light edge for letters that stand on the land itself.
func outline(l: Label) -> void: l.add_theme_color_override("font_outline_color", Color(UI.INK, 0.9)); l.add_theme_constant_override("outline_size", 6)
func anchor(c: Control, ax: float, ay: float, o: Vector2, s: Vector2, to: Control = main) -> void:
	c.anchor_left = ax; c.anchor_right = ax; c.anchor_top = ay; c.anchor_bottom = ay; c.offset_left = o.x; c.offset_top = o.y; c.offset_right = o.x + s.x; c.offset_bottom = o.y + s.y; if ax == 1.0: c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	to.add_child(c)

## Who is speaking, you first. The rows are there from the start.
var talk_box: UI.Plate; var talk_rows: Array = []
func _talkers(l: Array) -> void:
	talk_box.visible = l.size() > 0; hint_box.modulate.a = 0.0 if [talk_box, vit].any(func(c): return c.visible and hint_box.get_global_rect().intersects(c.get_global_rect())) else _faded   # a large interface on a small screen has no room for all
	for i in 4:
		var q: Control = talk_rows[i]; q.visible = i < l.size(); if q.visible: (q.get_child(0) as UI.Gauge).value = clampf(l[i][1] * 5.0, 0.0, 1.0); (q.get_child(1) as Label).text = _who(l[i][0]); q.get_child(2).visible = l[i][2]
func _who(id: int) -> String:
	for p in w.st.get("players", []): if p[Rows.Crew.PEER] == id: return p[Rows.Crew.NAME]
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
func gasps() -> void: var p := w.player; if (p.able() or p.dives()) and p.stands() and not p.idle() and not p.guide.is_valid() and not p.flight.launched and not p.climbing.way_over and p.dodge_t <= 0.0 and p.gait.breaths() < 1.0 and not p.heavy(): _gasp = 1.0
func _state(first := false) -> void:
	var s := w.st; var offering: Feature = w.features.get("offering"); var there: bool = offering != null and s.ext >= Data.climb(s.level, s.ext, s.reserve)[1]
	var goods: bool = there and offering.waits()   # the manna is there, goods are not
	var fight: Dictionary = offering.foe(s.level + 1) if there and not goods else {}; var dug := goods or not fight.is_empty()
	_dug = goods; rank.text = "%s   ·   next when the offering is given" % Data.title(s.level, s.ext, s.reserve) if goods else Offering.until(fight, Data.title(s.level, s.ext, s.reserve)) if fight else "%s   ·   next in %s" % [Data.title(s.level, s.ext, s.reserve), Data.fmt(maxf(1.0, ceilf(Data.climb(s.level, s.ext, s.reserve)[1] - s.ext)))]
	if first: shown_credits = s.credits; shown_ext = s.ext
	show_pinned(); _deal_now()
	var cl := Data.climb(s.level, s.ext, s.reserve); bar.value = offering.share() if dug else clampf((s.ext - cl[0]) / (cl[1] - cl[0]), 0, 1); bar.color = UI.COPPER if dug else UI.SPICE; var me := w.my_stat(); r_hp.value = me[Rows.Crew.HP] / 100.0; hp_l.text = str(int(ceil(me[Rows.Crew.HP]))); r_sh.value = me[Rows.Crew.SHIELD] / 60.0; r_pack.value = w.pack_load() / float(w.pack_max()); r_pack.text = str(w.pack_load()); r_hp.color = UI.BONE.lerp(UI.BAD, 1.0 - clampf(me[Rows.Crew.HP] / 60.0, 0, 1))
	@warning_ignore("integer_division")
	pw_l.text = Hues.lack("%d / %d kW" % [s.draw, s.gen], s.sat < 1.0); pw_l.add_theme_color_override("font_color", UI.BONE if s.sat >= 1.0 else UI.BAD); sign_l.text = "Serpent %d %%" % maxf(s.threat, 0.0); sign_l.add_theme_color_override("font_color", UI.BAD if s.threat >= 75.0 else UI.BONE); var ck := int(s.clock * 24.0 * 60.0); var year: Feature = w.features.get("seasons"); clock.text = "Storm %s" % UI.clock(s.omen) if s.get("omen", 0) > 0 and s.storm <= 0.3 else ("Storm   " if s.storm > 0.3 else year.title() + "  " if year else "") + "%02d:%02d" % [ck / 60, ck % 60]
	_card_now()
	if cur:
		for c in cur.live: c.call()
		if _keeps(tab) and nxt.is_empty() and _key() != cur.key: rebuild()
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
	for q in l: var b := UI.h(5); owed.add_child(b); b.add_child(w.feature("offering").icon(q[0], 20)); var n := UI.label("%s / %s" % [UI.short(q[1]), UI.short(q[2])], UI.NOTE, UI.GOOD if q[1] >= q[2] else UI.BONE, "num", 600); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.add_child(n)

# ---------------------------------------------------------------- the guide
## A gauge appears when it first means something, with one short word about it, and after that only while it matters, see `_show_known`.
## name: [step that brings it, what to say]
const GAUGES := {pack = ["sift", "Your pack. It holds %d."], money = ["sell", ""], count = ["sell", "All the manna your crew has taken. It raises your rank."], threat = ["harvester", "The serpent. At 100 % it comes."], power = ["gear", "Too little power slows machines."]}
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
	var matters := {pack = all or w.pack_load() > 0, money = true, count = not crowned, power = all or w.st.sat < 1.0 or w.player.builder.build != ""}
	for g in parts:
		var c: Control = parts[g]; var on: bool = known(g) and matters[g]
		if on and not c.visible and not first: _tell(g, c)
		if g in ["count", "money"]: c.visible = on
		else: _reveal(c, on, first)
	var arc: bool = known("threat") and w.st.threat >= 15.0; if arc and not _arc and not first: _tell("threat", radar)
	_arc = arc; _reveal(sign_l, arc and (all or w.st.threat >= 75.0), first)
	_reveal(hp_box, all or me[Rows.Crew.HP] < 100.0 or armed, first); _reveal(r_sh, w.has_gear("shield") and (all or armed or me[Rows.Crew.SHIELD] > 0.0), first); _reveal(rank, all or _lasts, first); _reveal(vit, keep_vitals or Data.BIRDS.has(w.ents.view.get(w.player.vehicle, {}).get("kind", "")) or hp_box.visible or r_pack.visible, first)
	if _tips and tip_card == null: _say()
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
	Settings.profile.tips.append(q[0]); Settings.save(); var g := UI.tag(Vector4(20, 10, 14, 11), UI.SPICE); g.add_child(UI.wrap(UI.label(q[1], UI.NOTE), 214)); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; tip_card = g; root.add_child(g)
	var r := c.get_global_rect(); var s := g.get_combined_minimum_size(); var W := root.size; var on: Node = c.get_parent()
	while on != root and not on is UI.Plate: on = on.get_parent()
	if on is UI.Plate: var f := (on as Control).get_global_rect(); r = Rect2(Vector2(minf(r.position.x, f.position.x), f.position.y), Vector2(r.size.x + maxf(0.0, r.position.x - f.position.x), f.size.y)) if f.position.x > W.x * 0.6 else Rect2(r.position.x, f.position.y, r.size.x, f.size.y)   # beside the plate, not on it
	g.position = Vector2(clampf(r.get_center().x - s.x * 0.5, 16, W.x - s.x - 16), r.position.y - s.y - 14.0 - (breath.get_combined_minimum_size().y if on == vit else 0.0)) if r.position.y > W.y * 0.5 else (Vector2(r.position.x - s.x - 26.0, r.position.y) if r.position.x > W.x * 0.6 else Vector2(clampf(r.get_center().x - s.x * 0.5, 16, W.x - s.x - 16), r.end.y + 12.0))
	UI.appear(g); Sfx.play("note"); var t := g.create_tween(); t.tween_interval(8.0); t.tween_property(g, "modulate:a", 0.0, 0.5); t.tween_callback(func(): g.queue_free(); tip_card = null; _say())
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
	elif fights: obj_text.text = Offering.task(fight); obj_why.text = Offering.first(fight) if Offering.first(fight) else makes % "Next rank"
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
func goal() -> Array: var g := _goal(); return g if g.is_empty() or map_level(g[0]) == g[0] else [map_level(g[0])] + g.slice(1)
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
func set_sheet(m: ShaderMaterial) -> Rect2: var k := land_now(); m.set_shader_parameter("deep", k == "caverns"); m.set_shader_parameter("aloft", k == "clouds"); m.set_shader_parameter("high", w.feature(k).relief if k else land); return land_span()
func land_span() -> Rect2:
	var k := land_now(); if k == "": return Rect2(-1024, -1024, 2048, 2048)
	var d: Dictionary = Data.CAVERN if k == "caverns" else Data.CLOUD; return Rect2(d.aside * Data.TILE - d.half, -d.half, d.half * 2.0, d.half * 2.0)
## The feature whose land the eye is in, "": in the garden.
func land_now() -> String: return "caverns" if w.features.has("caverns") and w.features.caverns.below else "clouds" if w.features.has("clouds") and w.features.clouds.above else ""
func _known(p: Vector2) -> bool: return not Data.below(p.x) or w.features.has("caverns") and not w.features.caverns.unseen(p)
## A friend in the caverns or the clouds stands on your maps where they would come out, and the other way round.
func map_level(p: Vector2) -> Vector2: var x := w.player.pos.x; p = Data.under_sun(p); return Data.across(p) if Data.below(x) else Data.skyward(p) if Data.above(x) else p
const RADAR := 210.0   ## metres from the middle to the rim
const RR := 62.0; const RIM := 10.0; const RC := Vector2(RR + RIM, RR + RIM)   ## its size, the paper round it, and its middle within the control
func _draw_radar() -> void:
	var R := RR; var c := RC; var p := w.player.p2(); var yaw := w.player.yaw if Settings.v.compass_turn else 0.0; var m: ShaderMaterial = disc.material; var sh := set_sheet(m); var reach := RADAR if sh.size.x > 2000.0 else RADAR * 0.4; var k := R / reach; m.set_shader_parameter("at", (p - sh.position) / sh.size.x); m.set_shader_parameter("span", reach * 2.0 / sh.size.x); m.set_shader_parameter("yaw", yaw)
	var P := func(q: Vector2) -> Vector2: return (q - p).rotated(yaw) * k
	var pip := func(q: Vector2, r: float, col: Color, shape := 0) -> void: var v: Vector2 = P.call(q); if v.length() < R - 3.0: Hues.pip(radar, c + v, r, col, shape, 1.3)
	for i in Data.ERGS.size(): var v: Vector2 = P.call(Data.erg_center(i)); var r: float = Data.ERGS[i].r * k; if v.length() < R + r: _ring(c, v, r, R, Color(UI.SPICE, 0.9 if w.claims[i] else 0.4))
	if w.st.techs.has("thumpers"): for q in w.terrain.deeps: var v: Vector2 = P.call(q); var r := Data.DEEP_R * k; if v.length() < R + r: _ring(c, v, r, R, UI.WATER)
	for o in w.terrain.ores: if _known(o.pos): pip.call(o.pos, 3.0, Color(Data.ITEMS[o.item].color).lightened(0.25))
	var home: Factory.B = w.fac.home(); if home: pip.call(home.center(), 5.0, UI.BONE)
	var lurks: Feature = w.feature("wrath")
	for e in w.ents.view.values(): if e.sub != "young" and not lurks.hides(e): pip.call(e.pos, 4.5 if e.kind == "worm" else 2.6, UI.SPICE if e.kind in FRIENDS else (UI.GOOD if e.kind == "guard" else UI.BAD), sign_shape(e.kind))
	for id in seen(): if id != w.my_id: var q: Vector3 = w.ents.people[id].pos; pip.call(map_level(Vector2(q.x, q.z)), 3.0, UI.EYES)
	var on_disc := func(q: Vector2) -> Vector2: var v: Vector2 = P.call(q); return c + v if v.length() < R - 3.0 else Vector2.INF
	for f: Feature in w.features.values(): f.map(radar, on_disc)
	var g := goal(); if g: var v: Vector2 = P.call(g[0]); var far := v.length() > R - 8.0; var at := c + v.limit_length(R - 8.0); var b := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005); radar.draw_circle(at, 4.0, UI.SPICE, true, -1, true); radar.draw_arc(at, 6.0 + 5.0 * b, 0, TAU, 24, Color(UI.SPICE, 0.9 - 0.8 * b), 1.5, true); if far: var d := v.normalized(); radar.draw_colored_polygon(PackedVector2Array([c + d * (R - 1.0), c + d.rotated(0.09) * (R - 8.0), c + d.rotated(-0.09) * (R - 8.0)]), UI.SPICE)
	if _arc: var t := clampf(w.st.threat / 100.0, 0.0, 1.0); radar.draw_arc(c, R + RIM * 0.6, -PI * 0.5, -PI * 0.5 + TAU * t, 64, UI.INK, 6.0, true); radar.draw_arc(c, R + RIM * 0.6, -PI * 0.5, -PI * 0.5 + TAU * t, 64, UI.BAD if t >= 0.75 else UI.SPICE, 4.0, true)   # the serpent comes round the rim
	var me := PackedVector2Array(); for q in [Vector2(0, -7), Vector2(5, 6), Vector2(0, 3), Vector2(-5, 6), Vector2(0, -7)]: me.append(c + q.rotated(yaw - w.player.yaw))
	radar.draw_colored_polygon(me.slice(0, 4), UI.BONE); radar.draw_polyline(me, UI.INK, 1.2, true)
## The part of a circle that lies on the radar.
func _ring(c: Vector2, v: Vector2, r: float, R: float, col: Color) -> void:
	var prev := Vector2.INF
	for i in 41:
		var q := v + Vector2.from_angle(i * TAU / 40.0) * r; if q.length() < R - 1.0 and prev.is_finite(): radar.draw_line(c + prev, c + q, col, 1.3, true)
		prev = q if q.length() < R - 1.0 else Vector2.INF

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
	var f := w.busy(); if f and (p.builder.build == "" and not p.builder.removing or f.id in ["copy", "clear"]): t = f.hint()
	if t != "" or w.playing() or p.within: pass
	elif p.dead: t = "     ".join([["tech_harvester", "research"], ["sell", "market"], ["reach", "map"], ["feed_hub", "stores"]].filter(func(q): return at_step(q[0]) and not (Pad.on and q[1] != "map")).map(func(q): return "{%s} %s" % [q[1], q[1]]))   # what others go on with
	elif p.on < 0 or p.bound or p.guide.is_valid() or p.tumbling: pass
	elif p.builder.build != "": t = "{hit} place     {turn} rotate     %s{done} done%s%s\n%s" % [w.feature("trowel").build_hint(), "     {favourite} favourites" if Favourites.some() and not Pad.on else "", w.feature("trowel").hand_hint(), Data.BUILDINGS[p.builder.build].name + w.ghost_word()]
	elif p.builder.removing: t = "{hit} take down     %s{remove} done" % ("" if p.decked() else "{swap} pick up     ")
	elif p.sky.on(): t = "%s     {build} build     {remove} take down     {overview} back" % ("{ls} fly     {jump} up     {sneak} down" if Pad.on else "{walk} fly     {jump} up     {descend} down     hold {tilt} look around")
	elif p.vehicle and w.ents.view.get(p.vehicle, {}).get("kind", "") == "airlifter": t = _lift_hint(w.ents.view[p.vehicle])
	elif p.vehicle and p.riding.rests(w.ents.view.get(p.vehicle, {})): t = "{use} get out\nRests for another " + UI.clock(w.feature("sabbath").rest)
	elif p.vehicle and w.feature("wrath").holds(p.vehicle): var left: float = w.feature("wrath").left(p.vehicle); t = "{use} get out" + ("\nChains " + UI.clock(left) if left < INF else "")
	elif p.vehicle: var e: Dictionary = w.ents.view.get(p.vehicle, {}); t = ("{dig} %s     %s%s{use} get out\nHopper %d / %d" % ["stop digging" if p.dig else "dig", "{auto} autopilot     " if w.st.techs.has("autopilot") else "", "{lifter} cherub     " if Data.GIANTS.has(e.sub) else "", e.get("hopper", 0), harvester_spec(e).cap] if e.get("kind", "") == "harvester" else "{throttle} throttle     {climb} climb     {descend} descend     {use} land")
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
	if t != "" and (p.builder.build != "" or p.builder.removing or f != null and f.id == "trowel"): t = w.feature("undo").hinted(t)
	if f == null and p.hands() and not w.playing() and p.builder.build == "" and not p.builder.removing: for q: Feature in w.features.values(): var tip := q.tip(); if tip: tips.append(tip); t += ("     " if t else "") + tip
	if Pad.held("more"): t = "{research} research     {market} market     {stores} stores" + ("" if p.idle() else "     {gesture} gestures") + ("" if p.idle() else "     {dye} dye     {tablets} tablets     {trowel} trowel") + ("     {games} games" if w.resting() else "") + ("     {talk} talk" if Net.online else "") + ("     {vote} vote" if w.feature("votes").asks() else "     {audience} answer the house" if w.feature("demands").waiting() else ("     {tongue} tongue of angels" if Net.online else "")) + ("     {chat} say something" if Net.online else "")
	var more: bool = Pad.held("more")
	if not (whole() or p.dead or more): hint.only = _keys_seen(t, sit, k, tips)
	elif more: hint.only = Pad.held_row(t)
	else: hint.only = null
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
func harvester_spec(e: Dictionary) -> Dictionary: return Data.GIANTS[e.sub] if Data.GIANTS.has(e.get("sub", "")) else Data.HARVESTER[2 if w.st.techs.has("harvester3") else (1 if w.st.techs.has("harvester2") else 0)]

func _process(dt: float) -> void: Probe.go(); _frame(dt); Probe.lap("hud")
var _faulty := false
func _frame(dt: float) -> void:
	if not _faulty and NativeFaults.count() > 0: _faulty = true; toast("A fault inside the game. It goes on, but start it again soon", "bad")
	if frozen: w.feature("chronicles").still(dt)
	if frozen and not may_pause(): freeze(false)   # opened to others from the menu
	elif waits and not frozen and may_pause(): freeze(true); if tab == "pause": rebuild()
	if cur and cur.jobs: _fill(cur, FILL_US)
	if _late and not _pressed() and not _boarded(): var here: bool = _late == tab and win != null; _late = ""; if here: rebuild()
	if nxt: _fill(nxt, FILL_US); if nxt.jobs.is_empty() and not _pressed(): var e := nxt; nxt = {}; _show(e, false)
	var s := w.st; shown_ext = lerpf(shown_ext, s.ext, 1.0 - exp(-dt * 3.0)); shown_credits = lerpf(shown_credits, s.credits, 1.0 - exp(-dt * 6.0)); counter.text = Data.fmt(roundf(shown_ext)); credits.text = UI.short(shown_credits) if shown_credits > 99999 else Data.fmt(shown_credits)
	var t: Dictionary = w.player.target; prompt.visible = t.has("text") and win == null and w.player.builder.build == "" and not (w.player.weapon == 1 and t.get("use", "") == "panel" and false); prompt_g.visible = prompt.visible and t.has("bar"); if prompt_g.visible: prompt_g.value = t.bar
	if prompt.visible: var keys: bool = t.text.contains("{"); prompt_l.visible = not keys; prompt_s.visible = keys; prompt_l.text = "" if keys else t.text; prompt_s.text = t.text if keys else ""; var can: bool = t.has("use") and t.use != "" or w.player.signs.box_t > 0.0; prompt_k.text = Binds.name_of("use"); prompt_k.visible = can and not Pad.on; prompt_b.visible = can and Pad.on; _cost(t.get("cost", {}))
	var shift := beside(prompt, Vector2(0, 44)) if w.player.sky.points() else Vector2(0, 84); prompt.offset_left = shift.x; prompt.offset_right = shift.x; prompt.offset_top = shift.y; prompt.offset_bottom = shift.y; prompt_g.position = main.size * 0.5 + shift + Vector2(-90, 46)
	readout.frame(self, shift, dt); _no(dt)
	overlay.visible = not covered and not still and (win == null or tab != "likeness"); if win and tab == "likeness" and not on_foot(): close()
	if _done_t > 0.0: _done_t -= dt; if _done_t <= 0.0: _card_now(); UI.appear(obj_card, Vector2(-20, 0))
	if Engine.get_process_frames() % 2 == 0: radar.queue_redraw()
	bare.text = Pad.held_row("{bare} hide all" if Settings.v.hud == 1 else "{bare} show all")
	if whole() != _whole: _whole = whole(); _state()
	if _why_t > 0.0: _why_t -= dt; if _why_t <= 0.0: _unfold()
	_fade_keys(dt); silent.visible = Net.unanswered(); _talkers(Voice.speaking()); overlay.queue_redraw(); main.visible = win == null and not covered and not still; radar.visible = main.visible; right.visible = main.visible or not still and win and tab != "likeness" and win.size.x * win.scale.x <= root.size.x - 2.0 * (W_ + 12.0); dead_box.visible = w.player.dead; if w.player.dead: dead_l.text = "DUST THOU ART   %d" % ceilf(w.my_stat()[Rows.Crew.DEAD])
	_follow_map(dt); _breathe(dt); if Engine.get_process_frames() % 10 == 0: _hint()
	perf.visible = Settings.v.stats; if perf.visible: perf.text = "%d fps   frame %.1f ms   script %.2f ms   sim %.2f ms\n%d draws   %.2f M tris   %d streams   scale %d %%" % [Engine.get_frames_per_second(), 1000.0 / maxf(1, Engine.get_frames_per_second()), w.frame_ms, Net.sim_ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, w.fac.belts, (Settings.scene if Settings.scene else get_viewport()).scaling_3d_scale * 100]

## Why what is in your hands cannot go where you aim: a plate just under the crosshair, or beside the pointer from above. It stays a moment
## when the reason goes, so that it does not flicker while you sweep over the ground. Made once.
var no_plate := UI.tag(Vector4(12, 6, 14, 7)); var no_l := UI.label("", UI.NOTE, UI.BAD, "body", 700); var no_sign := UI.mark("choose", 18, UI.BAD)
const NO_STAY := 0.15; var _no_t := 0.0; var _jolt := 0.0
## It would not go: the plate shakes.
func jolt() -> void: _jolt = 0.3
func _no(dt: float) -> void:
	var p := w.player; var f: Feature = w.busy(); var t := ""
	if p.builder.build != "": t = p.builder.why
	elif f: t = f.refusal()
	_jolt = maxf(0.0, _jolt - dt)
	if p.dead or p.builder.build == "" and f == null: _no_t = 0.0   # nothing in your hands: it goes at once
	elif t != "":
		_no_t = NO_STAY
		if t != no_l.text: no_l.text = t
	else: _no_t -= dt
	no_plate.visible = _no_t > 0.0; if not no_plate.visible: return
	no_sign.modulate = UI.BAD; var s := no_plate.get_combined_minimum_size(); var at := main.size * 0.5 + Vector2(-s.x * 0.5, 24)   # under the middle of the ghost
	if p.sky.points(): at = p.sky.point() + Vector2(22, -s.y * 0.5)
	var card: Control = f.refusal_card() if f and p.builder.build == "" else null; if card and Rect2(at, s).intersects(Rect2(card.position, card.size)): at = Vector2(card.position.x, card.position.y + card.size.y + 6.0)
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
	elif win == null and not p.dead and not p.vehicle and not (p.sky.points() and not p.sky.turns): var o := p.sky.point(); overlay.draw_circle(o, 3.4, Color(UI.INK, 0.45), true, -1, true); overlay.draw_circle(o, 2.0, UI.BONE, true, -1, true); if p.lmb or p.weapon == 1 or p.builder.build != "" or p.builder.removing: overlay.draw_arc(o, 9, 0, TAU, 32, Color(UI.BONE, 0.18 if not p.lmb else 0.6), 1.2, true)
	if p.lmb and p.weapon == 1 and not dyes: overlay.draw_arc(c, 13, -PI / 2, -PI / 2 + TAU * clampf(p.lmb_t / 0.24, 0, 1), 32, UI.SPICE, 2.0, true)
	var yaw := p.yaw
	for e in w.ents.view.values() if not p.within else []:
		if e.kind == "worm" and not Brood.ours(e.sub) and e.state in ["approach", "emerge"] or e.kind == "enemy" and e.sub != "works" and e.id % 4 == 0 and not w.feature("wrath").hides(e) and not w.feature("strongholds").hides(e):
			var d: Vector2 = e.pos - Vector2(p.pos.x, p.pos.z); var a := atan2(d.x, d.y) - yaw; var dir := Vector2(sin(a), cos(a)); dir = Vector2(-dir.x, -dir.y) if false else Vector2(d.rotated(yaw).x, d.rotated(yaw).y).normalized(); var col := UI.BAD if e.kind == "enemy" else UI.SPICE; var R := 150.0 if e.kind == "worm" else 170.0; var q := c + dir * R
			overlay.draw_arc(c, R, dir.angle() - 0.11, dir.angle() + 0.11, 12, Color(col, clampf(1.3 - d.length() / 320.0, 0.15, 0.95)), 3.0 if e.kind == "worm" else 2.0, true); if e.kind == "worm": draw_word(q + dir * 24 + Vector2(0, 5), "%d m" % d.length(), UI.NOTE, col)
	if dyes: return   # marks stand on the world and would be taken for its colours
	var cam := p.cam; for m in _marks(): if not cam.is_position_behind(m[0]): var q := cam.unproject_position(m[0]); if Rect2(Vector2.ZERO, overlay.size).has_point(q): _stake(q, m[2], 4.5); draw_word(q + Vector2(0, 20), _mark(m), UI.NOTE, m[2])
	var ch = w.feature("chariots"); if ch and not p.idle(): for q in ch.says(): if not cam.is_position_behind(q[0]): draw_word(cam.unproject_position(q[0]), q[1], UI.NOTE, UI.BAD)
	if not p.within: _draw_goal(c); _draw_stuck()
func _mark(m: Array) -> String: return m[1] if w.player.within else "%s  %d m" % [m[1], m[0].distance_to(w.player.pos)]
## Holding the dye: a ring round the pixels it reads, see dye_eye.gd, and over it a drop of what your robe will be.
func _draw_dye(c: Vector2, dye: Feature) -> void:
	var r := maxf(11.0, (DyeEye.N * 0.71 + 3.0) / overlay.get_viewport().get_final_transform().get_scale().x); overlay.draw_arc(c, r, 0, TAU, 40, Color(UI.INK, 0.6), 4.0, true); overlay.draw_arc(c, r, 0, TAU, 40, UI.BONE, 1.6, true)
	if not dye.known: return
	var o := c - Vector2(0, r + 13.0); var v := PackedVector2Array([o + Vector2(0, -17)]); for i in 21: v.append(o + Vector2.from_angle(lerpf(-0.55, PI + 0.55, i / 20.0)) * 9.0)
	v.append(v[0]); overlay.draw_polyline(v, Color(UI.INK, 0.6), 5.0, true); overlay.draw_colored_polygon(v.slice(0, -1), dye.colour); overlay.draw_polyline(v, UI.BONE, 1.8, true)
## Letters and marks that stand on the desert itself: always with a dark edge, or bright sand swallows them.
func draw_word(at: Vector2, t: String, px: int, c: Color) -> void:
	var fo := UI.font("body", 600); var z := fo.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px); var o := Vector2(clampf(at.x - z.x * 0.5, 12, overlay.size.x - z.x - 12), at.y); overlay.draw_string_outline(fo, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(UI.INK, 0.85)); overlay.draw_string(fo, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
func _stake(q: Vector2, c: Color, r: float) -> void:   # a survey stake: cut square on top, the point at the place
	for k in [[2.0, Color(UI.INK, 0.8)], [0.0, c]]: var e: float = r + k[0]; overlay.draw_colored_polygon(PackedVector2Array([q + Vector2(-e, -e), q + Vector2(e, -e), q + Vector2(e, 0), q + Vector2(0, e * 1.3), q + Vector2(-e, 0)]), k[1])
## The mark of a gate: [where, the foot of its stem]. As long as the gate is in the picture the mark is lowered rather than let out of the
## middle of it: a leap to the edge, just when you steer for the gate, says that it is somewhere else. The foot is INF when it is not.
func _gate_mark(g: Array, d: float) -> Array:
	var cam := w.player.cam; var at := w.terrain.at(g[0]); var low := at + Vector3.UP * 2.0; var head := at + Vector3.UP * (float(g[2]) + 14.0 * smoothstep(25.0, 90.0, d)); var room := _room(); var lid: float = w.feature("games").lid() + 28.0   # clear of the plate with the time
	if lid > room.position.y: room.size.y = maxf(1.0, room.end.y - lid); room.position.y = lid
	if cam.is_position_behind(low) or cam.is_position_behind(head): return [Vector2.INF, Vector2.INF]
	var foot := cam.unproject_position(low); return [cam.unproject_position(head).clamp(room.position, room.end), foot] if Rect2(Vector2.ZERO, overlay.size).has_point(foot) else [Vector2.INF, Vector2.INF]
## Where a mark can hang without lying under a card.
func _room() -> Rect2: return Rect2(Vector2(70, 230), (overlay.size - Vector2(390, 400)).max(Vector2.ONE))
## The next step's place: a mark over it, or at the edge of the picture when you look elsewhere.
func _draw_goal(_c: Vector2) -> void:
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
	var say := "%s  %d m" % [g[1], d]; if g.size() < 3: draw_word(q + Vector2(0, 32), say, UI.NOTE, UI.BONE); return
	var px := int(lerpf(UI.NOTE, UI.TITLE, far)); draw_word(q + Vector2(12.0 * z + UI.font("body", 600).get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, px * 0.3), say, px, UI.BONE)   # beside it: over it stands the plate, under it the stem
## Machines near you that stand still show what they lack.
func _draw_stuck() -> void:
	if win != null or w.playing(): return
	if w.fac.rested: w.feature("switches").signs(overlay)
	if w.stuck: for s in signs():
		var q: Vector2 = s[0]; var a: float = s[1]; var why: int = s[2]; overlay.draw_circle(q, 15.0, Color(UI.BAD, a), true, -1, true); overlay.draw_circle(q, 13.0, Color(UI.PIT, 0.95 * a), true, -1, true)
		if why > 0: UI.good(overlay, Data.KEYS[why], Rect2(q - Vector2(10, 10.5), Vector2(20, 20)), a)
		elif why == -1:
			for i in 3: overlay.draw_rect(Rect2(q + Vector2(-6, -6 + i * 5), Vector2(12, 3)), Color(UI.BONE, a))   # stacked up to the brim
		else: overlay.draw_string(UI.font("body", 700), q + Vector2(-3 if why == -3 else -7, 6), "?" if why == -3 else ("→" if why == -2 else "…"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.TEXT, Color(UI.BONE, a))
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
func halt_reason(e: Dictionary) -> String:
	var own: String = w.feature("orders").halts(e); if own: return own
	if e.state == "wait": return "No room to unload" if w.fac.home() or w.fac.of("pad") else "Needs a harvester pad"
	return "No manna left on your fields" if e.state == "idle" and e.x <= 0.0 else ""
## Why nobody's harvester does nothing, "" for all others.
func halted(e: Dictionary) -> String:
	if e.kind != "harvester" or e.driver or w.feature("wrath").chained.has(e.id): return ""
	return halt_reason(e) if e.auto else "Hopper full" if e.hopper >= harvester_spec(e).cap * 0.98 else ""
## What stands on the world with its name. In a belly nothing does but those who sit there with you.
func _marks() -> Array:
	var r := []; if w.playing(): _people(r); return r   # only what counts in the game
	if w.player.within: _people(r); return r.filter(func(m): return m[3] == w.player.on)
	var home: Factory.B = w.fac.home(); if home and home.center().distance_to(w.player.p2()) > 90.0: r.append([w.terrain.at(home.center()) + Vector3.UP * (26.0 if home.type == "hub" else 9.0), home.def.name, UI.BONE])
	for e in w.ents.view.values(): var why := halted(e); if why: r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 9, e.pos.y), why, UI.SPICE])
	var old := w.ents.view.values().any(func(e): return e.sub == "old" and e.state == "approach"); var picked := w.ents.pick()
	for e in w.ents.view.values(): if Data.GIANTS.has(e.sub) and not w.ents.aloft(e) and (e.x > 1.0 or old and not w.terrain.is_rock(e.pos.x, e.pos.y)): r.append([Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 24, e.pos.y), "Waits for the cherub" if e.x > 2.5 else ("Cherub %d s" % ceilf((e.x - 1.0) * Data.AIRLIFTER.wait) if e.x > 1.0 else (Pad.say("{lifter} calls the cherub") if e == picked else e.sub.capitalize())), UI.BAD if old else UI.SPICE])
	for f: Feature in w.features.values(): r.append_array(f.marks())
	_people(r); return r
func _people(r: Array) -> void:
	for s in w.st.players: if s[Rows.Crew.PEER] != w.my_id and w.ents.people.has(s[Rows.Crew.PEER]) and w.ents.over.get(s[Rows.Crew.PEER], [0]) and not w.hidden(s[Rows.Crew.PEER]): var o: Array = w.titles.get(s[Rows.Crew.PEER], [s[Rows.Crew.NAME], 1.4 if EntView.lies(w.ents.people[s[Rows.Crew.PEER]]) else 2.3, UI.EYES]); r.append([w.ents.people[s[Rows.Crew.PEER]].get("at", Vector3.ZERO) + Vector3.UP * o[1], o[0], o[2], w.ents.people[s[Rows.Crew.PEER]].on])

# ---------------------------------------------------------------- messages
func on_message(m: String, d: Variant) -> void:
	match m:
		"state": _state()
		"toast": toast(d[0], d[1], d[2] if d.size() > 2 and d[2] is Vector2 and d[2].is_finite() else Vector2.INF)
		"warn": warn(d[0], d[1], d[2] if d.size() > 2 and d[2] is Vector2 and d[2].is_finite() else Vector2.INF)
		"chat": toast("%s   %s" % [d[0], d[1]], "chat")
		"prophecy": prophecy(d)
		"finale": finale(d)
		"obj": _card_now()
## A danger, said once and large, see `Warning`.
func warn(code: String, about := [], at := Vector2.INF) -> void:
	var say := Warning.of(code, about); if say.is_empty(): return
	if not say.has("big"): toast(say.line, say.kind, at); return
	w.feature("tidings").put(say.line, say.kind, at); Sfx.play("note"); big(say.big, say.sub, UI.AMBER if say.kind == "worm" else UI.BAD, 3.0, true)
func toast(t: String, kind := "info", at := Vector2.INF) -> void:
	w.feature("tidings").put(t if kind == "chat" else Pad.say(t), kind, at)
	if kind != "chat": t = Pad.say(t)
	var c: Color = {good = UI.GOOD, bad = UI.BAD, worm = UI.SPICE, raid = UI.BAD, faith = UI.EYES}.get(kind, UI.STONE); var g := UI.Plate.new(Vector4(22, 6, 12, 7), {cut = Vector4(0, 9, 9, 0), bar = c, bar_w = 9.0}); var l := UI.label(t, UI.NOTE, UI.BONE if c == UI.STONE else UI.BONE.lerp(c, 0.45), "body", 500); if l.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.NOTE).x > 306.0: UI.wrap(l, 306)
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
	w.feature("tidings").put("%s. %s" % [Data.PROPHECIES[l].title, Data.PROPHECIES[l].text], "rank"); big(Data.PROPHECIES[l].title, Data.PROPHECIES[l].text, UI.BONE, 6.0, false, "prophecy"); if win: rebuild.call_deferred()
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
	Sfx.play("ach"); var d: Dictionary = Data.ACHIEVEMENTS[ach_q.pop_front()]; var g := UI.Plate.new(Vector4(14, 8, 20, 9), {cut = Vector4(11, 11, 11, 11)}); var r := UI.h(10); g.add_child(r); var e := UI.Ring.new(32); e.value = 1.0; e.color = UI.SPICE; e.text = "✦"; r.add_child(e); var c := UI.v(0); r.add_child(c); c.add_child(UI.label(d.name, UI.NOTE, UI.AMBER, "body", 600)); c.add_child(UI.label(d.desc, UI.NOTE, UI.DIM)); _deed = g; anchor(g, 0.5, 0, Vector2(0, maxf(top.size.y + 2.0, 68.0) if top.visible else 12.0), Vector2.ZERO); g.grow_horizontal = Control.GROW_DIRECTION_BOTH; UI.appear(g, Vector2(0, -30), 0.4); var t := g.create_tween(); t.tween_interval(4.2); t.tween_property(g, "modulate:a", 0.0, 0.5); t.tween_callback(func(): g.queue_free(); _next_ach())

# ---------------------------------------------------------------- windows
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventMouseButton) or not e.pressed or e.is_echo(): return
	if chat.visible: if e is InputEventKey and e.physical_keycode == KEY_ESCAPE: _chat(false)
	if chat.visible: return
	if win and open_shelf() and Favourites.digit(e) >= 0: open_shelf().press(Favourites.digit(e)); return
	var deed := Binds.action(e)
	match deed:
		"audience", "build", "research", "market", "map", "stores", "deeds", "tidings", "tongue", "chat", "bare", "picture", "find", "recipes": command(deed)
		"map_turn": if win and tab == "map" and not is_instance_valid(over): turn_map()
		_: if Pad.EXTRA.has(deed) and Pad.EXTRA[deed][2]: command(deed)
	if e is InputEventKey: match e.physical_keycode:
		KEY_ESCAPE:
			if lift() or w.feature("tasks").unpick(): return
			if win: close()
			elif w.player.builder.build != "" or w.player.builder.removing or w.feature("trowel").out: w.player.builder.set_build("")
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
func pad_mode() -> String: return w.player.gamepad.pad_mode()
func pad_let_go() -> void: w.player.gamepad.pad_let_go()
func pad_do(a: String, press: bool, b := "") -> void:
	var cm := _lens()
	if cm:
		if press: cm.pad(a)
		return
	if a == "tongue" and press and w.feature("votes").command("vote"): return   # the same button, while there is something to answer. It leads to a plate, as the others lead to a window
	if a == "tongue" and press and w.feature("demands").waiting() and w.command("audience"): return   # or while a house waits for an answer
	var mine := a in ORDER or a in ["chat", "bare", "picture", "pause", "talk", "tongue"]
	if not mine: w.player.gamepad.pad_do(a, press, b); return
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
const UP := {settings = "pause", journal = "pause", problem = "pause", crew = "pause", invite = "crew", rules = "crew"}   ## where "back" leads from there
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
static func may_pause() -> bool: return alone() and not (is_instance_valid(Loading.now) and Loading.now.visible)   # the cover over a world being made could not lift
var waits := false   ## a window is open for which the world waits as soon as it may
func pad_lost() -> void:
	toast("Controller disconnected", "bad")
	if alone() and win == null and not is_instance_valid(last): open("pause")
var frozen := false
func freeze(x: bool) -> void:
	if frozen != x: frozen = x; Net.halt = x; get_tree().paused = x; process_mode = Node.PROCESS_MODE_ALWAYS if x else Node.PROCESS_MODE_INHERIT
func _exit_tree() -> void: freeze(false)
func _device() -> void:
	_state(); if aside and not Pad.on: lead(null)
	if Pad.on and chat.visible: _letters()
func _letters() -> void: Pad.type(chat, func(t): chat.text_submitted.emit(t), _chat.bind(false))
var chart := Chart.new()
## Stick: move about. Other stick: closer and farther.
func pan(v: Vector2, z: float, dt: float) -> void:
	if v == Vector2.ZERO and z == 0.0: return
	if v != Vector2.ZERO: chart.move(v * dt * 460.0)
	if z != 0.0: chart.closer(exp(-z * dt * 2.0))
	redraw_map()
func redraw_map() -> void: for f in cur.live: if f.get_object() is Control: f.call()
## The keys that walk move the map, and it turns and goes along with you.
func _follow_map(dt: float) -> void:
	if not (win and cur.get("tab", "") == "map"): return
	var was := [chart.at, chart.yaw]; chart.yaw = wrapf(w.player.yaw, -PI, PI) if Settings.v.map_turn else 0.0; if chart.with_me: chart.find(w.player.p2())
	if was != [chart.at, chart.yaw]: redraw_map()
	if is_instance_valid(over) or chat.visible or Con.shown() or Pad.on: return
	var on := func(a: String) -> float: return float(Binds.down(a))
	pan(Vector2(on.call("right") - on.call("left"), on.call("back") - on.call("forward")).limit_length(), on.call("map_out") - on.call("map_in"), dt)
func turn_map() -> void: Settings.put("map_turn", not Settings.v.map_turn)
func _chat(on: bool) -> void:
	chat.visible = on; chat.text = ""; w.player.control = not on and win == null; if on: chat.grab_focus()
	Pad.mouse(on or win != null); if on and Pad.on: _letters()
func toggle(t: String) -> void:
	if win and tab == t: close()
	else: open(t)
func open(t: String) -> void:
	if w.title: return
	if t == "market" and not w.fac.trading(): toast("Build a trade mast first", "bad"); return
	var k := pick(); if t == "build" and Data.BUILDINGS.has(k): pages.build.cat = Data.CATS.find(Data.BUILDINGS[k].cat)
	elif t == "market" and not at_step("ore"): pages.market.tab = 0
	elif t == "market" and w.obj[0] == Data.step("harvester"): pages.market.tab = 1
	elif t == "market" and w.obj[0] == Data.step("charter"): pages.market.tab = 3
	if t == "pause" and win == null: w.feature("chronicles").glimpse()
	if w.cine: w.cine.stop()   # it lies over the window, and could not end by itself while the world waits
	if _lens(): _lens().stop()
	lift(); aside = null; chart.whole(); tab = t; w.player.control = false; w.player.lmb = false; waits = t == "pause" or UP.has(t) or (waits or frozen) and t in READS; freeze(waits and may_pause())
	Pad.mouse(true); rebuild(true); Sfx.play("open")
func open_machine(b: Factory.B) -> void:
	if b.kind == "stop": w.feature("chariots").open(b.id); return
	machine = b; open("machine")
func close() -> void:
	lift()
	if nxt: nxt.win.queue_free(); nxt = {}
	if cur: _put_away(cur); cur = {}; win = null
	waits = false; freeze(false); aside = null; w.player.control = not Con.shown(); Pad.mouse(Con.shown()); Sfx.play("close"); Settings.save()
func on_build(_t: String) -> void: pass

## Windows with hundreds of parts take longer than a frame to make. So they are filled a few rows per frame, and the
## big ones are kept when closed and shown again if nothing they depend on has changed.
const FILL_US := 2000
var cur := {}; var nxt := {}; var kept := {}; var making := {}   ## {win, tab, slot, key, live, jobs, scroller, wish, room, got, off, y, goes_on}. goes_on: takes the place of `cur` where it is scrolled to. nxt: replaces cur once it is full
func _slot() -> String: var page: Page = pages.get(tab); return page.slot() if page else "%s0" % tab
func _keeps(t: String) -> bool: return pages.has(t) and pages[t].keeps()
## On the back of the Behemoth the build menu is one page of what may stand there.
func on_deck() -> bool: return tab == "build" and (w.player.decked() or pages.build.up_there)
func _key() -> String: var page: Page = pages.get(tab); return page.key() if page else ""
## Somebody else changed what this window shows. It is made anew once your button is up: a click or a pull under way would be lost with what it was on.
var _late := ""
func renew() -> void: _late = tab; if not _pressed(): _late = ""; rebuild()
static func _pressed() -> bool: return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
func rebuild(anim := false) -> void:
	if tab == "likeness" and cur and cur.tab == tab: return   # it looks after itself
	if _boarded(): _late = tab; return
	var t0 := Time.get_ticks_usec(); var slot := _slot(); var key := _key(); if nxt: nxt.win.queue_free(); nxt = {}
	if _keeps(tab) and kept.has(slot) and kept[slot].key == key: _show(kept[slot], anim); return
	var e := {tab = tab, slot = slot, key = key, live = [], jobs = [], scroller = null, y = 0, goes_on = false}; making = e; live = e.live; scroller = null; e.win = UI.frame(); e.win.set_meta("slot", slot); e.win.set_meta("keep", _keeps(tab)); e.win.set_meta("turns", tab in ORDER); var c := UI.v(12); e.win.add_child(c); var sz := Vector2(1040, 640)
	var page: Page = pages.get(tab)
	if page:
		if page.back() != "": e.win.set_meta("back", page.back())
		page.draw(c); sz = page.size()
	elif tab == "likeness": sz = Vector2(616, 780); c.add_theme_constant_override("separation", 10); e.glass = Likeness.new(); e.glass.in_ = w; root.add_child(e.glass); e.glass.fill(c, e.win, close); w.player.view.glass = e.glass
	else: var f := w.feature(tab); if f: sz = f.page_size(); f.draw_page(c)
	e.scroller = scroller; e.wish = sz; e.win.custom_minimum_size = sz; anchor(e.win, 0.5, 1.0 if tab == "build" else 0.5, Vector2.ZERO, sz, root)
	if tab == "likeness": e.win.anchor_left = 1.0; e.win.anchor_right = 1.0
	_fit(e); e.win.minimum_size_changed.connect(_fit.bind(e))   # rows that are made later may ask for more
	var same: bool = not anim and not cur.is_empty() and cur.slot == slot; e.goes_on = same
	_fill(e, maxi(400, FILL_US - (Time.get_ticks_usec() - t0))); if same and e.jobs: e.win.visible = false; nxt = e   # the old one stays up until this one is complete
	else: _show(e, anim)
## The frame of every window. It is as large as its page wishes, and as its content needs, at most as large as there is room: then its lists give way and scroll.
## Only what still does not fit is shrunk. While it is open it does not become smaller again, so that it holds still when a number in it changes.
const EDGE := 16.0    ## left free round a window
const LIST := 120.0   ## the least a list is pressed to
func _fit(e: Dictionary) -> void:
	var win_: Control = e.win; var room := root.size - Vector2.ONE * EDGE; var lists := win_.find_children("*", "ScrollContainer", true, false).filter(func(s): return _laid_in(s, win_))
	for s: ScrollContainer in lists:
		if not s.has_meta("wish"): s.set_meta("wish", s.custom_minimum_size)
		s.custom_minimum_size = s.get_meta("wish")
		if s.has_meta("whole"): s.custom_minimum_size.y = (s.get_child(0) as Control).get_combined_minimum_size().y
	if e.get("room") != room: e.room = room; e.got = Vector2.ZERO
	win_.custom_minimum_size = e.wish; var whole_ := win_.get_combined_minimum_size()
	if whole_.x > room.x or whole_.y > room.y:
		win_.custom_minimum_size = Vector2.ZERO
		for s: ScrollContainer in lists:
			var least: Vector2 = s.custom_minimum_size
			if whole_.x > room.x: least.x = 0.0
			if whole_.y > room.y and s.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				least.y = minf(least.y, LIST); var c: Control = s
				while c != win_: c.size_flags_vertical |= Control.SIZE_EXPAND_FILL; c = c.get_parent()
			s.custom_minimum_size = least
		win_.custom_minimum_size = whole_.min(room)
	var need := win_.get_combined_minimum_size().max(e.got); e.got = need
	var k := minf(1.0, minf(room.x / need.x, room.y / need.y)); var low: bool = e.tab == "build"
	var o := Vector2(-need.x * 0.5, -need.y - 24.0 if low else -need.y * 0.5)
	if e.tab == "likeness": o.x = -need.x - 24.0
	var slide: Vector2 = Vector2(win_.offset_left - e.off[0], win_.offset_top - e.off[1]) if e.has("off") else Vector2.ZERO   # it may be on its way in, see `UI.appear`
	e.off = [o.x, o.y, o.x + need.x, o.y + need.y]; win_.scale = Vector2.ONE * k; win_.pivot_offset = need * Vector2(1.0 if e.tab == "likeness" else 0.5, 1.0 if low else 0.5)
	win_.offset_left = o.x + slide.x; win_.offset_top = o.y + slide.y; win_.offset_right = o.x + slide.x + need.x; win_.offset_bottom = o.y + slide.y + need.y

## Not in a menu that folds out of the window.
static func _laid_in(c: Node, top_: Node) -> bool:
	while c is Control and c != top_: c = c.get_parent()
	return c == top_
## Makes one row per key, now or in the next frames.
func fill_rows(keys: Array, make: Callable) -> void: making.jobs.append([keys, make, 0])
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
	if _keeps(tab):
		if kept.has(e.slot) and kept[e.slot].win != e.win: kept[e.slot].win.queue_free()
		kept[e.slot] = e
	cur = e; win = e.win; live = e.live; scroller = e.scroller; win.process_mode = Node.PROCESS_MODE_INHERIT; win.visible = true
	for f in live: f.call()
	_fit(e)
	if e.win.has_meta("search"):   # what was typed is for one look through one page
		var find: LineEdit = e.win.get_meta("search")
		if said: Search.go_on(find, said)
		elif not here: Search.wipe(find)
	if anim: UI.appear(win)
	if e.y > 0 and scroller: scroller.set_deferred("scroll_vertical", e.y); e.y = 0
func _put_away(e: Dictionary) -> void:
	if e.has("glass"): w.player.view.glass = null; e.glass.queue_free()
	if kept.has(e.slot) and kept[e.slot].win == e.win: e.win.visible = false; e.win.process_mode = Node.PROCESS_MODE_DISABLED
	else: e.win.queue_free()
## While loading: makes a window completely, so that its letters and pictures are ready.
func rehearse(t: String) -> void: pages.build.up_there = t == "deck"; tab = "build" if t == "deck" else t; rebuild(); _fill(cur, 1000000); _put_away(cur); cur = {}; win = null; pages.build.up_there = false

func header(c: Control, t: String, extra: Control = null) -> void:
	var r := UI.head(c, t); if extra: r.add_child(extra)
	if UP.has(tab): r.add_child(UI.button("Back", func(): open(UP[tab])))
	r.add_child(UI.shut(close))
static func count_label(t: String) -> Label: return UI.label(t, UI.TEXT, UI.STAMP, "body", 600)
func add_scroll(c: Control, body: Control, sz: Vector2) -> void: scroller = UI.scroll(body, sz); scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL; c.add_child(scroller)

## The search field of the window that is open, or null.
func _field() -> LineEdit: return cur.win.get_meta("search") if cur and cur.tab == tab and cur.win.has_meta("search") else null
## Somebody types with a controller's letters: the window must not be made anew under them, or they are lost.
func _boarded() -> bool: return Pad.view != null and Pad.view.board.visible and Pad.view.edit == _field() and Pad.view.edit != null
## The row with the field, above the list of the window in the making. `filter`: with "Can pay now".
func add_search(c: Control, filter := false) -> Search:
	var s := Search.new(close, filter); s.jobs = making.jobs; c.add_child(s); making.win.set_meta("search", s.edit); return s
## The row of the build menu that is open: search and favourites.
func open_shelf() -> Favourites: return cur.win.get_meta("shelf") if cur and cur.tab == "build" else null
func may_here(k: String) -> bool: return w.may_build(k) and (not on_deck() and not w.player.decked() or k in Deck.kinds())
## That one shall be built now, whether chosen from the menu or by its number.
func take(k: String) -> void:
	if not w.may_build(k): toast("Research %s first" % Data.TECHS[Data.BUILDINGS[k].tech].name, "bad"); return
	if not may_here(k): toast("That cannot stand on the Behemoth", "bad"); return
	if win: close()
	else: Sfx.play("click")
	w.player.builder.set_build(k); w.feature("copy").chose()

## Runs twice a second for every card, so it does nothing until what you can afford changes.
func changed_since(c: Control, now: Array) -> bool: var h := hash([now, Hues.signs]); var y: bool = c.get_meta("had", 0) != h; c.set_meta("had", h); return y
func fill_cost(co: Control, cost: Dictionary) -> void:
	if not changed_since(co, [cost] + cost.keys().map(func(i): return w.have(i) >= cost[i])): return
	for q in co.get_children(): q.queue_free()
	if cost.is_empty(): co.add_child(UI.label("Free", UI.NOTE, UI.GOOD))
	for i in cost: co.add_child(UI.Chip.make(i, 14)); co.add_child(UI.label(Hues.lack(str(cost[i]), w.have(i) < cost[i]), UI.NOTE, UI.BONE if w.have(i) >= cost[i] else UI.BAD))
@warning_ignore("unused_private_class_variable")
var sure := false
## Only on your own feet can you look at yourself.
func on_foot() -> bool: return not w.player.dead and not w.player.view.only_eyes() and w.player.vehicle == 0 and w.player.worm == 0 and w.player.stands()
func run_live() -> void: if cur: for f in cur.live: f.call()
## What a mark on the maps is by its shape, while signs are on: crew round, harvesters square, watchmen three-cornered, the enemy a diamond.
func sign_shape(kind: String) -> int: return Hues.SHAPES.square if kind in FRIENDS else Hues.SHAPES.triangle if kind == "guard" else Hues.SHAPES.diamond
## Of something on the large map. A number is no name: it says how many are there, or which pad it is.
func draw_name(m: Control, at: Vector2, s: String, px: int, c: Color) -> void:
	if not s.is_valid_int() and not w.feature("layers").shows("names"): return
	var fo := UI.font("body", 600, 1); var o := at + Vector2(-fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, px * 0.36); m.draw_string_outline(fo, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(UI.INK, 0.9)); m.draw_string(fo, o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
func redo_settings() -> void: rebuild()
var last: Control   ## the closing screen, while it is up
func _stay() -> void:
	last.queue_free(); w.player.control = not Con.shown(); Pad.mouse(Con.shown())
	for c: Control in [main, right, radar, overlay]: c.modulate.a = 1.0
func finale(d: Dictionary) -> void:
	close(); Sfx.play("prophecy"); w.player.control = false; Pad.mouse(true); var bg := ColorRect.new(); last = bg; bg.color = Color(UI.INK, 0.0); bg.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(bg); bg.create_tween().tween_property(bg, "color:a", 0.86, 3.0); for c: Control in [main, right, radar, overlay]: bg.create_tween().tween_property(c, "modulate:a", 0.0, 1.5)
	var v := UI.v(18); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.set_anchors_preset(Control.PRESET_FULL_RECT); bg.add_child(v)
	var made := 0; for k in d.made: made += d.made[k]
	for l in [UI.label("It is finished", int(minf(92.0, root.size.x * 0.06)), UI.BONE, "title", 300, 30), UI.label("To dress it, and to keep it. The garden keeps giving.", UI.LEAD, UI.DIM, "body", 300), UI.label("%s in the garden     ◎ %s earned     %s goods made     %d raiders buried" % [UI.clock(d.time), UI.short(d.earned), UI.short(made), d.kills], UI.TEXT)]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var r := UI.h(14); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r); r.add_child(UI.button("Keep going", _stay, true, UI.LEAD)); if Net.sim and Net.keeper == null: r.add_child(UI.button("Start a second garden", func(): var n: int = w.planet + 1; var cr := w.crew; var nm := Net.sim.save_name + " II"; var ru: Dictionary = w.st.rules; World.onward(w.st); Net.host({crew = cr, planet = n, name = nm, rules = ru, lock = Net.lock}, Net.online, Net.my_port, Settings.profile.upnp), false, UI.LEAD))

# ---------------------------------------------------------------- stations: reading is free everywhere, doing needs the place. See Sim.economy.station_for
var way := ""   ## the station you asked the way to. The mark in the world leads there until you arrive
func open_station(b: Factory.B) -> void: open({study = "research", altar = "wonders"}.get(b.type, b.type))
## Metres to the closest one: 0 within reach, below 0 if there is none.
func off(type: String) -> float:
	var b: Factory.B = w.fac.station(type, w.player.p2()); if b == null: return -1.0
	var d := Factory.gap(b, w.player.p2()); return 0.0 if d <= Factory.use(b) else d
## Shows the way there, or puts it in your hand if nobody has built it yet.
func go_to(type: String) -> void:
	close(); if off(type) < 0.0: w.player.builder.set_build(type); w.feature("copy").chose()
	elif off(type) > 0.0: way = type
func station_hint(type: String) -> String: var n: String = Data.BUILDINGS[type].name; var d := off(type); return "%s, %d m" % [n, d] if d > 0.0 else "Build %s%s" % ["" if type == "law" else "an " if n[0] == "A" else "a ", n.to_lower()]   # the tables are two
## Says where a window's work is done. While you stand there it says nothing, and everybody sees that somebody works at it.
func build_button(type: String) -> Button:
	var b := UI.button("", go_to.bind(type), true, UI.NOTE); var last_ := [0]
	live.append(func():
		var d := off(type); b.visible = d != 0.0 and (d > 0.0 or Data.knows(Data.BUILDINGS[type], w.st.techs)); if b.visible: b.text = station_hint(type)
		if d == 0.0 and win != null and Net.ms() - last_[0] > 2500: last_[0] = Net.ms(); Net.send("use", [w.fac.station(type, w.player.p2()).id]))
	live.back().call(); return b
func has_goal(kind: String, k: String) -> bool: return w.st.get("goals", []).any(func(g): return g[0] == kind and g[1] == k)
## Sets a goal or drops it, or moves it to the front.
func toggle_goal(kind: String, k: String, first := false) -> void:
	var on := first or not has_goal(kind, k); var l := SimMarket.aimed(w.st.get("goals", []), [kind, k, w.my_stat()[Rows.Crew.NAME]], on, first)
	Net.send("goal_first" if first else "goal", [kind, k, on]); w.st.goals = l; show_pinned(); run_live()
## What stands before a goal besides its price, or "".
func _goal_waits(kind: String, k: String) -> String:
	if kind == "tech": return "" if w.st.level >= Data.TECHS[k].level else "Opens at rank %d" % Data.TECHS[k].level
	return "" if w.st.techs.has(k) or kind == "build" and w.may_build(k) else "Research %s first" % Data.TECHS[Data.goal_needs(kind, k)].name
## What the crew saves up for, under the guide: what is missing, or that it is ready.
var pin_card: UI.Plate; var _pin_v: Control; var _pin_key := []
func _pin_below() -> void: pin_card.position.y = obj_card.position.y + obj_card.size.y + 8.0 if obj_card.visible else 14.0
## A large interface on a small screen has no room for it below the guide: there it is read in the research window.
func show_pinned() -> void:
	var l: Array = w.st.get("goals", []).filter(func(g): return g[0] != "tech" or not w.st.techs.has(g[1])); var f: Feature = w.features.get("tasks"); var todo: Array = f.mine() if f else []; pin_card.visible = (l.size() > 0 or todo.size() > 0) and (root.size.y > 600.0 or not obj_card.visible); if l.is_empty() and todo.is_empty(): _pin_key = []; return
	pin_card.modulate.a = obj_card.modulate.a; _pin_below()
	if l.is_empty():
		if _pin_key != [todo]: _pin_key = [todo]; _pin_clear(); _pin_tasks(todo)
		return
	var kind: String = l[0][0]; var k: String = l[0][1]; var it := w.goal_items(l[0]); var co := w.goal_price(l[0]); var why := _goal_waits(kind, k); var ready_: bool = why == "" and w.cant_afford(it) == "" and w.st.credits >= co; var at: String = "study" if kind == "tech" else Data.SOLD_AT.get(k, "")
	var key := [root.size.y > 700.0, l, todo, why, ready_, co, w.st.credits >= co, at != "" and w.fac.station(at, w.player.p2()) != null] + it.keys().map(func(i): return mini(w.have(i), it[i])); if key == _pin_key: return
	_pin_key = key; var v := _pin_v; _pin_clear()
	var h := UI.h(8); v.add_child(h); h.add_child(UI.label(Data.goal_name(kind, k), UI.NOTE, UI.BONE, "body", 600)); h.add_child(UI.gap()); if w.st.players.size() > 1: h.add_child(UI.label(l[0][2], UI.NOTE, UI.DIM))
	if ready_: v.add_child(UI.wrap(UI.label("Ready to build" if at == "" else "Ready. %s %s" % ["Go to the" if key[6] else "Build %s" % ("an" if Data.BUILDINGS[at].name[0] in "AEIOU" else "a"), Data.BUILDINGS[at].name.to_lower()], UI.NOTE, UI.GOOD), 214))
	elif why != "": v.add_child(UI.wrap(UI.label(why, UI.NOTE, UI.DIM), 214))
	else:
		var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 6); g.custom_minimum_size.x = 214; v.add_child(g); if co > 0.0: g.add_child(UI.label(Hues.lack("◎ " + UI.short(co), w.st.credits < co), UI.NOTE, UI.BONE if w.st.credits >= co else UI.BAD))
		for i in it: var n: int = mini(w.have(i), it[i]); var pair := UI.h(3); g.add_child(pair); pair.add_child(UI.Chip.make(i, 14)); pair.add_child(UI.label(Hues.lack("%s / %s" % [UI.short(n), UI.short(it[i])], n < it[i]), UI.NOTE, UI.BONE if n >= it[i] else UI.BAD))
	if l.size() > 1 and root.size.y > 700.0: v.add_child(UI.wrap(UI.label("Then " + ", ".join(l.slice(1, 4).map(func(g): return Data.goal_name(g[0], g[1]))) + (" and %d more" % (l.size() - 4) if l.size() > 4 else ""), UI.NOTE, UI.DIM), 214))
	_pin_tasks(todo)
func _pin_clear() -> void: for z in _pin_v.get_children(): _pin_v.remove_child(z); z.queue_free()
## Under the goals: what you have taken on, a line each.
func _pin_tasks(l: Array) -> void:
	for t: String in l:
		var h := UI.h(7); _pin_v.add_child(h); h.add_child(UI.mark("task", 12.0, UI.BONE)); var n := UI.label(t, UI.NOTE); n.custom_minimum_size.x = 195; n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; h.add_child(n)
	pin_card.reset_size()
## The contracts the crew has accepted, under the goals: what is missing and the time left. Everybody sees them, unless you unpin one
## for your own screen. A contract has no id: it is known by house, good and number, and forgotten when it is gone.
var deal_card: UI.Plate; var _deal_v: VBoxContainer; var unpinned: Array = []; var _deals := []; var _deal_rows := []
static func _deal(c: Dictionary) -> Array: return [c.house, c.item, c.n]
func pin_button(c: Dictionary) -> Button:
	var id := _deal(c); var b := UI.button("Pin" if unpinned.has(id) else "Unpin", _unpin.bind(id)); b.custom_minimum_size.x = 76; live.append(func(): b.text = "Pin" if unpinned.has(id) else "Unpin"); return b
func _unpin(id: Array) -> void:
	if unpinned.has(id): unpinned.erase(id)
	else: unpinned.append(id)
	_deal_now(); run_live()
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
		var r := UI.h(6); r.custom_minimum_size.x = 214; _deal_v.add_child(r); r.add_child(UI.Chip.make(c.item, 14)); var n := UI.label("", UI.NOTE); r.add_child(n)
		var ready_ := UI.label("Ready", UI.NOTE, UI.GOOD); r.add_child(ready_); r.add_child(UI.gap()); var t := UI.label("", UI.NOTE); r.add_child(t); _deal_rows.append([n, ready_, t, r])
