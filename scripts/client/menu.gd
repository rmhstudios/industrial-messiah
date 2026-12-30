extends CanvasLayer
## The first page: a painting that moves, the name of the game and what you can do. No world runs behind it, so it is there at once and
## costs next to nothing. The files of the game come in meanwhile, see Ahead. "Your likeness" stands on a stage of its own, see Booth.

var root := Control.new(); var panel: Control; var note: Label; var o := {crew = 0, open = false, name = "First Expedition", rules = {}}; var lan := PacketPeerUDP.new(); var found := {}; var page := "home"; var hud_tools; var bg: ColorRect; var ip := ""; var past := ""
func _ready() -> void:
	layer = 10; root.theme = UI.theme(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); root.resized.connect(_fit); bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var m := ShaderMaterial.new(); m.shader = load("res://shaders/title.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); for q in [["art", "title.jpg"], ["sky_t", "title_sky.jpg"], ["cut_t", "title_cut.png"]]: m.set_shader_parameter(q[0], load("res://assets/ui/" + q[1]))
	bg.material = m; get_viewport().disable_3d = true; root.add_child(bg)
	if Settings.profile.name == "": Settings.profile.name = ["Asher", "Ilyra", "Tahn", "Sefa", "Odrin", "Keziah"].pick_random()
	ip = Settings.profile.last_ip; hud_tools = load("res://scripts/client/hud.gd").new(); lan.bind(Net.LAN_PORT); note = UI.label("", 16, UI.AMBER, "body", 600); note.add_theme_color_override("font_outline_color", UI.INK); note.add_theme_constant_override("outline_size", 8); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.anchor_right = 1.0; note.anchor_top = 0.94; note.anchor_bottom = 1.0; root.add_child(note); Pad.host = self; Pad.mouse(true); go("news" if Settings.updated() else "home"); Sfx.music("title")
func _exit_tree() -> void: lan.close(); hud_tools.free()
func notice(t: String) -> void: note.text = t
func redo_settings() -> void: go("settings", false)
var row: VBoxContainer; var emblem: Control; var star: TextureRect   ## the first page: words below the name, all on one middle line. The star turns
func _process(_d: float) -> void:
	var way: String = Net.way_in(); if way != "": note.text = way
	_newer()
	while lan.get_available_packet_count() > 0:
		var a = bytes_to_var(lan.get_packet()); var from := lan.get_packet_ip(); if a is Array and a.size() == 5 and a[0] == "IMSS" and a[3] is int:
			var k := Invite.written(from, a[3]); if not found.has(k): found[k] = a; _news = true
	if _news and page == "join" and not Pad.typing(): go("join", false)   # not while someone types an address on the screen
	if glass and not booth and get_parent().ahead.folk(): booth = Booth.new(); booth.glass = glass; glass.in_ = booth; add_child(booth); get_viewport().disable_3d = false; create_tween().tween_property(bg, "modulate:a", 0.0, 0.5)
	if page == "home" and is_instance_valid(star): star.rotation = fmod(Time.get_ticks_msec() * 0.00004, TAU)
## A newer version, see Update: on its way, or there to be taken. The word is made with the page and shown when it is time. To build the page anew
## would lose a notice, the highlight and a click that is just under way. What the note says of it gives way to everything else.
var later: Word; var _told := ""
func _newer() -> void:
	var u = get_parent().get("update"); var s: String = u.state if u and page == "home" else ""; var t := "%s is on its way, %d %%" % [u.version, int(u.share * 100.0)] if s == "coming" else ""
	if note.text == "" or note.text == _told: note.text = t; _told = t
	var y := minf(0.0, Pad.view.bar.position.y - 28.0 - root.size.y * 0.94) if t != "" and note.text == t and Pad.view.bar.visible else 0.0; note.offset_top = y; note.offset_bottom = y   # above the hint of a controller
	if page != "home": return
	t = "Update to " + u.version if s == "ready" else "Get " + u.version if s == "byhand" else ""; if later.text != t: later.text = t; later.visible = t != ""
func _take() -> void:
	var u = get_parent().update; if u.state == "ready": u.restart()
	else: u.page()
var _news := false; var glass: Likeness   ## the page where you choose what you look like. You stand on a stage of your own behind it
var booth: Booth
## Controller, see pad.gd
func pad_root() -> Control: return panel
var legal := 0   ## which half of the credits
var told := 0   ## which version of News
const THANKS := [["Creator", "RMH Studios"],
	["Piano", "Salamander Grand Piano V3, recorded by Alexander Holm. Licensed under Creative Commons Attribution 3.0 (creativecommons.org/licenses/by/3.0). Pitched and softened for this game."],
	["Clocks", "OwlStorm and cabled_mess on freesound.org"], ["Stone, metal and leather", "Poly Haven"], ["People", "Shaped from the base mesh of MakeHuman"],
	["Letters", "Nunito, Forum, Jost and DejaVu Sans"], ["Engine", "Godot Engine, with godot-rust"], ["Verses", "The King James Bible"]]
## One text a frame, so that the page opens at once.
func _fill(l: Control) -> void:
	for t in _licences():
		if not is_instance_valid(l): return
		l.add_child(UI.wrap(UI.label(t, 14), 650)); await get_tree().process_frame
static func _licences() -> PackedStringArray:
	var t := PackedStringArray(["GODOT ENGINE\n\n" + Engine.get_license_text()]); for f in ["fonts/OFL-Nunito", "fonts/OFL-Forum", "fonts/OFL-Jost", "fonts/LICENSE-Symbols", "licences/rust"]: t.append(FileAccess.get_file_as_string("res://assets/%s.txt" % f))
	var parts := "PARTS OF GODOT ENGINE\n"; for q in Engine.get_copyright_info(): for p in q.parts: parts += "\n%s: %s. %s" % [q.name, ", ".join(p.copyright), p.license]
	t.append(parts); var all := Engine.get_license_info(); for k in all: t.append("%s\n\n%s" % [k, all[k]])
	return t
func pad_back() -> void: if page != "home": go("load" if page == "past" else "home")
func go(p: String, anim := true) -> void:
	page = p; _news = false; if panel: panel.queue_free()
	if glass: glass.queue_free(); glass = null
	if booth: booth.queue_free(); booth = null; get_viewport().disable_3d = true; create_tween().tween_property(bg, "modulate:a", 1.0, 0.3)
	note.text = ""; var c := UI.v(12 if p != "new" else 9)
	if p == "home":
		panel = Control.new(); panel.set_anchors_preset(Control.PRESET_FULL_RECT); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(panel); emblem = Control.new(); emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(emblem)
		star = _paint("logo_star.webp", Rect2(-300, -300, 600, 600)); star.pivot_offset = Vector2(300, 300); _paint("logo_words.webp", Rect2(-340, -128, 680, 260))
		row = UI.v(0); row.alignment = BoxContainer.ALIGNMENT_CENTER; panel.add_child(row); var saves := Saves.list(); var small := UI.h(6); small.alignment = BoxContainer.ALIGNMENT_CENTER
		if saves.size() > 0: row.add_child(_word("Continue", func(): _host({save = saves[0].name}), 42))
		for q in [["New expedition", "new"], ["Load", "load"], ["Join a crew", "join"], ["Your likeness", "likeness"]]: if q[1] != "load" or saves.size() > 0: row.add_child(_word(q[0], go.bind(q[1])))
		for q in [["What's new", go.bind("news")], ["Settings", go.bind("settings")], ["Credits", go.bind("credits")], ["Quit", func(): Net.stop(); get_tree().quit()]]: small.add_child(_word(q[0], q[1], 26))
		var air := Control.new(); air.custom_minimum_size.y = 14; row.add_child(air); row.add_child(small)
		var line := UI.h(0); line.alignment = BoxContainer.ALIGNMENT_CENTER; line.custom_minimum_size.y = 26 * 1.52; row.add_child(line); later = _word("", _take, 26); later.visible = false; line.add_child(later); _newer()   # its line is always kept free: would the others move, somebody who is about to click on Settings would start the game anew
	else:
		var g := UI.frame(); panel = g; g.add_child(c); var sz := Vector2(632, 444)
		match p:
			"new":
				_top(c, "New expedition"); c.add_child(_row("Name", UI.edit(o.name, "", func(t): o.name = t.validate_filename(), 300))); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Crew", UI.tabs(["Solo", "Group"], o.crew, _crew))); c.add_child(UI.wrap(UI.label("A group gets a richer planet, dearer research and harder raids. Up to 8 can play either way.", 14, UI.DIM), 540))
				for k in Data.RULES: var r := UI.h(16); r.custom_minimum_size.y = 43; r.add_child(UI.rule(k, 15)); r.add_child(UI.gap()); r.add_child(UI.toggle(o.rules.get(k, true), func(x): o.rules[k] = x)); c.add_child(r); sz.y += 53.0
				_others(c, "new"); if o.open: sz.y += 150.0
				c.add_child(UI.gap()); var land := UI.button("Land", func(): _host({crew = o.crew, name = o.name if o.name != "" else "Expedition", rules = o.rules}), true, 17); c.add_child(land); panel.set_meta("first", land)
			"load":
				var l := UI.v(6); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _top(c, "Load"); c.add_child(UI.scroll(l, Vector2(552, 320))); _others(c, "load"); sz.y += 200.0 if o.open else 50.0
				for s in Saves.list():
					var r := UI.h(8); if Saves.copies(s.name).size() > 0: r.add_child(UI.button("Earlier", _past.bind(s.name)))
					r.add_child(UI.button("Land", func(): _host({save = s.name}), true)); l.add_child(_saved(s.name, s, r))
			"past":
				var l := UI.v(6); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _top(c, past, "load"); c.add_child(UI.scroll(l, Vector2(552, 320)))
				for s in Saves.copies(past): l.add_child(_saved("", s, UI.button("Land", func(): _host({save = past, copy = s.file}))))
			"join":
				_top(c, "Join a crew"); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Address", UI.edit(ip, "192.168.1.20 or host.example:24545", func(t): ip = t, 300))); c.add_child(_row("Password", _secret(Net.key, func(t): Net.key = t))); c.add_child(UI.button("Connect", func(): _join(ip), true, 17)); c.add_child(UI.caps("On your network", 14)); if found.is_empty(): c.add_child(UI.label("Listening for hosts", 14, UI.DIM))
				for k in found: c.add_child(_row("%s   %d aboard" % [found[k][1], found[k][2]], UI.button("Join", func(): _join(k), true)))
			"credits":
				sz = Vector2(760, 640); _top(c, "Credits"); var l := UI.v(10); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.tabs(["Thanks", "Licences"], legal, func(i): legal = i; go("credits", false)))
				if legal == 0:
					c.add_child(UI.scroll(l, Vector2(680, 460)))
					for q in THANKS: var d := UI.card(12); var t := UI.v(3); d.add_child(t); t.add_child(UI.label(q[0], 17, UI.BONE, "body", 600)); t.add_child(UI.wrap(UI.label(q[1], 15), 610)); l.add_child(d)
				else:
					c.add_child(UI.scroll(l, Vector2(680, 460)))
					_fill(l)
			"news":
				sz = Vector2(760, 640); _top(c, "What's new"); var l := UI.v(10); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var all := News.ALL.slice(0, News.SHOWN)
				c.add_child(UI.tabs(all.map(func(q): return q[0]), told, func(i): told = i; go("news", false))); c.add_child(UI.scroll(l, Vector2(680, 460)))
				for q in all[told][1]:
					var d := UI.card(12); var t := UI.v(3); d.add_child(t); t.add_child(UI.label(q[0], 17, UI.BONE, "body", 600)); l.add_child(d)
					if q[1] != "": t.add_child(UI.wrap(UI.label(q[1], 15), 610))
			"likeness": sz = Vector2(616, 780); c.add_theme_constant_override("separation", 10); glass = Likeness.new(); root.add_child(glass); glass.fill(c, g, go.bind("home"))
			"settings": sz = Vector2(996, 684); hud_tools.settings_page(c, self, go.bind("home"))
		g.custom_minimum_size = sz; g.anchor_left = 0.5; g.anchor_right = 0.5; g.anchor_top = 0.5; g.anchor_bottom = 0.5; g.offset_left = -sz.x / 2; g.offset_right = sz.x / 2; g.offset_top = -sz.y / 2; g.offset_bottom = sz.y / 2; g.pivot_offset = sz * 0.5; root.add_child(g)
		if p == "likeness": g.anchor_left = 1.0; g.anchor_right = 1.0; g.offset_left = -sz.x - 24.0; g.offset_right = -24.0; g.pivot_offset.x = sz.x
	_fit(); panel.set_meta("slot", p); panel.set_meta("keep", p == "home"); panel.set_meta("back", "" if p == "home" else "back"); if anim: UI.appear(panel)
## A large interface scale leaves little room: what is up shrinks until all of it can be seen.
func _fit() -> void:
	if not is_instance_valid(panel): return
	if page != "home": var z := panel.get_combined_minimum_size(); panel.scale = Vector2.ONE * minf(1.0, minf((root.size.x - 16.0) / z.x, (root.size.y - 16.0) / z.y)); return
	var z := row.get_combined_minimum_size(); var k := minf(1.0, (root.size.y - 40.0) / (z.y + 520.0)); var mid := minf(400.0 * k, root.size.x * 0.5); var gap := minf(1.0, (root.size.y - 40.0 - (z.y + 520.0) * k) / 200.0) * 34.0   # the emblem is 450 tall
	emblem.scale = Vector2.ONE * k * 0.94; emblem.position = Vector2(mid, 240.0 * k + gap); row.size = z; row.scale = Vector2.ONE * k; row.position = Vector2(mid - z.x * k * 0.5, 490.0 * k + gap * 1.6)
func _crew(i: int) -> void: o.crew = i; o.open = i > 0; go("new", false)
func _paint(f: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new(); t.texture = load("res://assets/ui/" + f); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; t.position = r.position; t.size = r.size; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; emblem.add_child(t); return t
func _word(t: String, f: Callable, size := 34) -> Button: var b := Word.new(); b.text = t; b.big = size; b.pressed.connect(func(): Sfx.play("click"); f.call()); return b
## A word on the painting, no box round it. Two sparks come up beside it when you point at it.
class Word extends Button:
	var big := 34; var k := 0.0
	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; size_flags_horizontal = Control.SIZE_SHRINK_CENTER; custom_minimum_size.y = big * 1.52; add_theme_font_override("font", UI.font("title", 560)); add_theme_font_size_override("font_size", big)
		for q in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]: add_theme_color_override(q, Color("4a2a55") if q == "font_color" else Color("b8354f"))
		add_theme_color_override("font_outline_color", Color(UI.INK, 0.92)); add_theme_constant_override("outline_size", int(big * 0.34)); var no := StyleBoxEmpty.new(); no.content_margin_left = big * 0.9; no.content_margin_right = big * 0.9
		for q in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(q, no)
	func _process(dt: float) -> void:
		var to := 1.0 if is_hovered() or Pad.on and Pad.at == self else 0.0; if k == to: return
		k = move_toward(k, to, dt * 6.0); queue_redraw()
	func _draw() -> void:
		if k <= 0.0: return
		var r := big * 0.24 * ease(k, 0.4); for x: float in [big * 0.42, size.x - big * 0.42]:
			var c := Vector2(x, size.y * 0.54); var p := PackedVector2Array(); for i in 8: p.append(c + Vector2.from_angle(i * PI / 4.0) * (r if i % 2 == 0 else r * 0.34))
			draw_polyline(p + PackedVector2Array([p[0]]), Color("4a2a55"), big * 0.13, true); draw_colored_polygon(p, Color("ffd873"))
## Who may come in, for a new world and for one that goes on.
func _others(c: Control, p: String) -> void:
	c.add_child(_row("Let others join", UI.toggle(o.open, func(x): o.open = x; go(p, false)))); if not o.open: return
	c.add_child(_row("Password", _secret(o.get("lock", ""), func(t): o.lock = t))); for q in hud_tools.door(): c.add_child(_row(q[0], q[1]))
func _secret(t: String, f: Callable) -> LineEdit: var e := UI.edit(t, "None", f, 300); e.secret = true; e.max_length = 60; return e
func _past(n: String) -> void: past = n; go("past")
func _top(c: Control, t: String, back := "home") -> void: hud_tools.head(c, t).add_child(UI.button("Back", go.bind(back)))
func _row(t: String, x: Control) -> Control: var r := UI.h(16); r.custom_minimum_size.y = 40; r.add_child(UI.label(t, 15)); r.add_child(UI.gap()); r.add_child(x); return r
## A save with the time it was written and how long had been played by then.
func _saved(t: String, s: Dictionary, x: Control) -> Control:
	var r := UI.h(14); r.custom_minimum_size.y = 40; if t != "": var n := UI.label(t, 15); n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; n.custom_minimum_size.x = 190; r.add_child(n)
	r.add_child(UI.label(Saves.when(s.at).capitalize() if s.at > 0 else "", 14, UI.DIM)); r.add_child(UI.gap()); if s.time >= 0.0: r.add_child(UI.label(UI.clock(s.time) + " played", 14, UI.DIM))
	r.add_child(x); return r
func _host(q: Dictionary) -> void: Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.save(); Loading.open(get_tree()); Ahead.hurry = true; await get_tree().create_timer(Loading.IN).timeout; q.lock = o.get("lock", ""); var e := Net.host(q, o.open, int(Settings.profile.port), Settings.profile.upnp); if e != "": Loading.done(); notice(e)
func _join(a: String) -> void: Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.profile.last_ip = a; Settings.save(); var e := Net.join(a); if e != "": notice(e)
