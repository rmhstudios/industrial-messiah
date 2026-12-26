extends CanvasLayer
## Title screen: the seat under the old tree, the name of the game and what you can do. The painted picture is up until the living
## garden behind it (title.gd) is ready, and stays on Potato.

var root := Control.new(); var panel: Control; var note: Label; var o := {crew = 0, open = false, upnp = false, name = "First Expedition", rules = {}}; var lan := PacketPeerUDP.new(); var found := {}; var page := "home"; var hud_tools; var bg: ColorRect; var ip := ""; var past := ""
func _ready() -> void:
	layer = 10; root.theme = UI.theme(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); root.resized.connect(_fit); bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var m := ShaderMaterial.new(); m.shader = load("res://shaders/title.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); m.set_shader_parameter("art", load("res://assets/ui/title.jpg")); bg.material = m; root.add_child(bg)
	if Settings.profile.name == "": Settings.profile.name = ["Asher", "Ilyra", "Tahn", "Sefa", "Odrin", "Keziah"].pick_random()
	ip = Settings.profile.last_ip; hud_tools = load("res://scripts/client/hud.gd").new(); lan.bind(Net.LAN_PORT); note = UI.label("", 16, UI.AMBER, "body", 600); note.add_theme_color_override("font_outline_color", UI.INK); note.add_theme_constant_override("outline_size", 8); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.anchor_right = 1.0; note.anchor_top = 0.94; note.anchor_bottom = 1.0; root.add_child(note); Pad.host = self; Pad.mouse(true); go("home"); Sfx.music("title")
## The living garden is ready behind the painted one.
func reveal() -> void: live = true; var tw := create_tween(); tw.tween_method(func(x): bg.material.set_shader_parameter("gone", x), 0.0, 1.0, 1.4); tw.tween_callback(bg.hide)
var live := false
func _exit_tree() -> void: lan.close(); hud_tools.free()
func notice(t: String) -> void: note.text = t
func redo_settings() -> void: go("settings", false)
var row: VBoxContainer   ## the buttons on the first page, low on the left so that the view stays open
func _process(_d: float) -> void:
	while lan.get_available_packet_count() > 0:
		var a = bytes_to_var(lan.get_packet()); var from := lan.get_packet_ip(); if a is Array and a.size() == 5 and a[0] == "IMSS" and not found.has(from): found[from] = a; _news = true
	if _news and page == "join" and not Pad.typing(): go("join", false)   # not while someone types an address on the screen
	if glass and get_parent().scene: glass.in_ = get_parent().scene; glass.in_.director.glass = glass
var _news := false; var glass: Likeness   ## the page where you choose what you look like. You stand in the garden behind it
## Controller, see pad.gd
func pad_root() -> Control: return panel
var legal := 0   ## which half of the credits
const THANKS := [
	["Piano", "Salamander Grand Piano V3, recorded by Alexander Holm. Licensed under Creative Commons Attribution 3.0 (creativecommons.org/licenses/by/3.0). Pitched and softened for this game."],
	["Clocks", "OwlStorm and cabled_mess on freesound.org"], ["Stone, metal and leather", "Poly Haven"], ["People", "Shaped from the base mesh of MakeHuman"],
	["Letters", "Nunito, Grenze Gotisch, Jost and DejaVu Sans"], ["Engine", "Godot Engine, with godot-rust"], ["Verses", "The King James Bible"]]
## One text a frame, so that the page opens at once.
func _fill(l: Control) -> void:
	for t in _licences():
		if not is_instance_valid(l): return
		l.add_child(UI.wrap(UI.label(t, 14), 650)); await get_tree().process_frame
static func _licences() -> PackedStringArray:
	var t := PackedStringArray(["GODOT ENGINE\n\n" + Engine.get_license_text()]); for f in ["fonts/OFL-Nunito", "fonts/OFL-GrenzeGotisch", "fonts/OFL-Jost", "fonts/LICENSE-Symbols", "licences/rust"]: t.append(FileAccess.get_file_as_string("res://assets/%s.txt" % f))
	var parts := "PARTS OF GODOT ENGINE\n"; for q in Engine.get_copyright_info(): for p in q.parts: parts += "\n%s: %s. %s" % [q.name, ", ".join(p.copyright), p.license]
	t.append(parts); var all := Engine.get_license_info(); for k in all: t.append("%s\n\n%s" % [k, all[k]])
	return t
func pad_back() -> void: if page != "home": go("load" if page == "past" else "home")
func go(p: String, anim := true) -> void:
	page = p; _news = false; if panel: panel.queue_free()
	if glass: glass.queue_free(); glass = null; get_parent()._live.call_deferred()
	note.text = ""; var c := UI.v(12 if p != "new" else 9)
	if p == "home":
		panel = Control.new(); panel.set_anchors_preset(Control.PRESET_FULL_RECT); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(panel); c.offset_left = 84; c.offset_top = 36; c.offset_right = 760; panel.add_child(c)
		c.add_theme_constant_override("separation", -108); for q in [["Industrial", 104], ["Messiah", 184]]:
			var l := UI.label(q[0], q[1], UI.INK, "title", 800); l.add_theme_color_override("font_outline_color", UI.BONE); l.add_theme_constant_override("outline_size", int(q[1] * 0.12)); c.add_child(l)
		row = UI.v(12); row.anchor_top = 1.0; row.anchor_bottom = 1.0; row.offset_left = 92; row.offset_bottom = -64; row.grow_vertical = Control.GROW_DIRECTION_BEGIN; panel.add_child(row); var bs := row; var saves := Saves.list()
		if saves.size() > 0: bs.add_child(_big("Continue", func(): _host({save = saves[0].name}), true))
		for q in [["New expedition", "new"], ["Load", "load"], ["Join a crew", "join"], ["Your likeness", "likeness"], ["Settings", "settings"], ["Credits", "credits"]]: if q[1] != "load" or saves.size() > 0: bs.add_child(_big(q[0], go.bind(q[1]), saves.is_empty() and q[1] == "new"))
		bs.add_child(_big("Quit", func(): Net.stop(); get_tree().quit()))
	else:
		var g := UI.frame(); panel = g; g.add_child(c); var sz := Vector2(632, 444)
		match p:
			"new":
				_top(c, "New expedition"); c.add_child(_row("Name", UI.edit(o.name, "", func(t): o.name = t.validate_filename(), 300))); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Crew", UI.tabs(["Solo", "Group"], o.crew, _crew))); c.add_child(UI.wrap(UI.label("A group gets a richer planet, dearer research and harder raids. Up to 8 can play either way.", 14, UI.DIM), 540))
				for k in Data.RULES: var r := UI.h(16); r.custom_minimum_size.y = 43; r.add_child(UI.rule(k, 15)); r.add_child(UI.gap()); r.add_child(UI.toggle(o.rules.get(k, true), func(x): o.rules[k] = x)); c.add_child(r); sz.y += 53.0
				c.add_child(_row("Let others join", UI.toggle(o.open, func(x): o.open = x))); c.add_child(_row("Password", _secret(o.get("lock", ""), func(t): o.lock = t))); c.add_child(_row("Open router port automatically (UPnP)", UI.toggle(o.upnp, func(x): o.upnp = x))); c.add_child(UI.gap()); var land := UI.button("Land", func(): _host({crew = o.crew, name = o.name if o.name != "" else "Expedition", rules = o.rules}), true, 17); c.add_child(land); panel.set_meta("first", land)
			"load":
				var l := UI.v(6); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _top(c, "Load"); c.add_child(UI.scroll(l, Vector2(552, 320)))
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
			"likeness": sz = Vector2(616, 780); c.add_theme_constant_override("separation", 10); glass = Likeness.new(); root.add_child(glass); glass.fill(c, g, go.bind("home")); get_parent()._live()
			"settings": sz = Vector2(996, 684); hud_tools.settings_page(c, self, go.bind("home"))
		g.custom_minimum_size = sz; g.anchor_left = 0.5; g.anchor_right = 0.5; g.anchor_top = 0.5; g.anchor_bottom = 0.5; g.offset_left = -sz.x / 2; g.offset_right = sz.x / 2; g.offset_top = -sz.y / 2; g.offset_bottom = sz.y / 2; g.pivot_offset = sz * 0.5; root.add_child(g)
		if p == "likeness": g.anchor_left = 1.0; g.anchor_right = 1.0; g.offset_left = -sz.x - 24.0; g.offset_right = -24.0; g.pivot_offset.x = sz.x
	_fit(); panel.set_meta("slot", p); panel.set_meta("keep", p == "home"); panel.set_meta("back", "" if p == "home" else "back"); if anim: UI.appear(panel)
## A large interface scale leaves little room: what is up shrinks until all of it can be seen.
func _fit() -> void:
	if not is_instance_valid(panel): return
	if page != "home": var z := panel.get_combined_minimum_size(); panel.scale = Vector2.ONE * minf(1.0, minf((root.size.x - 16.0) / z.x, (root.size.y - 16.0) / z.y)); return
	var tall := row.get_combined_minimum_size().y; var k := minf(1.0, (root.size.y - 40.0) / (tall + 430.0)); (panel.get_child(0) as Control).scale = Vector2.ONE * k; row.pivot_offset = Vector2(0, tall); row.scale = Vector2.ONE * k
func _crew(i: int) -> void: o.crew = i; o.open = i > 0; o.upnp = i > 0; go("new", false)
func _big(t: String, f: Callable, pri := false) -> Button:
	var b := UI.button(t, f, pri, 20); b.custom_minimum_size = Vector2(290, 52); return b
func _secret(t: String, f: Callable) -> LineEdit: var e := UI.edit(t, "None", f, 300); e.secret = true; e.max_length = 60; return e
func _past(n: String) -> void: past = n; go("past")
func _top(c: Control, t: String, back := "home") -> void: hud_tools.head(c, t).add_child(UI.button("Back", go.bind(back)))
func _row(t: String, x: Control) -> Control: var r := UI.h(16); r.custom_minimum_size.y = 40; r.add_child(UI.label(t, 15)); r.add_child(UI.gap()); r.add_child(x); return r
## A save with the time it was written and how long had been played by then.
func _saved(t: String, s: Dictionary, x: Control) -> Control:
	var r := UI.h(14); r.custom_minimum_size.y = 40; if t != "": var n := UI.label(t, 15); n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; n.custom_minimum_size.x = 190; r.add_child(n)
	r.add_child(UI.label(Saves.when(s.at).capitalize() if s.at > 0 else "", 14, UI.DIM)); r.add_child(UI.gap()); if s.time >= 0.0: r.add_child(UI.label(UI.clock(s.time) + " played", 14, UI.DIM))
	r.add_child(x); return r
func _host(q: Dictionary) -> void: Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.save(); Loading.open(get_tree()); await get_tree().create_timer(0.9).timeout; q.lock = o.get("lock", ""); var e := Net.host(q, o.open, Net.PORT, o.upnp); if e != "": Loading.done(); notice(e); get_parent()._live()
func _join(a: String) -> void: Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.profile.last_ip = a; Settings.save(); note.text = "Connecting"; var e := Net.join(a.strip_edges()); if e != "": notice(e); get_parent()._live()
