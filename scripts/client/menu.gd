extends CanvasLayer
## Title screen: the living desert (title.gd), a few words, a row of buttons. The painted one is up until that is ready, and stays on Potato.

var root := Control.new(); var panel: Control; var note: Label; var o := {crew = 0, open = false, upnp = false, name = "First Expedition"}; var lan := PacketPeerUDP.new(); var found := {}; var page := "home"; var hud_tools; var bg: ColorRect; var ip := ""; var past := ""
func _ready() -> void:
	layer = 10; root.theme = UI.theme(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); root.resized.connect(_fit); bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var m := ShaderMaterial.new(); m.shader = load("res://shaders/title.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); bg.material = m; root.add_child(bg)
	if Settings.profile.name == "": Settings.profile.name = ["Muzzafar", "Ilyra", "Tahn", "Sefa", "Odrin", "Kesh"].pick_random()
	ip = Settings.profile.last_ip; hud_tools = load("res://scripts/client/hud.gd").new(); lan.bind(Net.LAN_PORT); note = UI.label("", 16, UI.AMBER, "body", 600); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.anchor_right = 1.0; note.anchor_top = 0.94; note.anchor_bottom = 1.0; root.add_child(note); Pad.host = self; Pad.mouse(true); go("home"); Sfx.music("title")
## The real desert is ready behind the painted one.
func reveal() -> void: live = true; var tw := create_tween(); tw.tween_method(func(x): bg.material.set_shader_parameter("gone", x), 0.0, 1.0, 1.4); tw.tween_callback(bg.hide)
var live := false
func _exit_tree() -> void: lan.close(); hud_tools.free()
func notice(t: String) -> void: note.text = t
func redo_settings() -> void: go("settings", false)
var row: HBoxContainer   ## the buttons on the first page, along the bottom so that the view stays open
func _process(_d: float) -> void:
	while lan.get_available_packet_count() > 0:
		var a = bytes_to_var(lan.get_packet()); var from := lan.get_packet_ip(); if a is Array and a.size() == 5 and a[0] == "IMSS" and not found.has(from): found[from] = a; _news = true
	if _news and page == "join" and not Pad.typing(): go("join", false)   # not while someone types an address on the screen
var _news := false
## Controller, see pad.gd
func pad_root() -> Control: return panel
func pad_back() -> void: if page != "home": go("load" if page == "past" else "home")
func go(p: String, anim := true) -> void:
	page = p; _news = false; if panel: panel.queue_free()
	note.text = ""; var c := UI.v(12 if p != "new" else 9)
	if p == "home":
		panel = Control.new(); panel.set_anchors_preset(Control.PRESET_FULL_RECT); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(panel); c.anchor_left = 0.5; c.anchor_right = 0.5; c.anchor_top = 0.09; c.pivot_offset = Vector2(600, 0); c.offset_left = -600; c.offset_right = 600; panel.add_child(c)
		var a := UI.label("INDUSTRIAL", 36, UI.STAMP, "title", 400, 36); var b := UI.label("MESSIAH", 128, UI.STAMP, "title", 300, 58); for l in [a, b]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l)
		var sq := Control.new(); sq.custom_minimum_size.y = 14; c.add_child(sq); var s := UI.label("Whoever sells all the spice is the one they were waiting for.", 18, UI.STAMP, "body", 600); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(s); row = UI.h(12); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.anchor_right = 1.0; row.anchor_top = 0.925; row.anchor_bottom = 0.925; row.offset_top = -52; panel.add_child(row); var bs := row; var saves := Saves.list()
		if saves.size() > 0: bs.add_child(_big("Continue", func(): _host({save = saves[0].name}), true))
		for q in [["New expedition", "new"], ["Load", "load"], ["Join a crew", "join"], ["Settings", "settings"]]: if q[1] != "load" or saves.size() > 0: bs.add_child(_big(q[0], go.bind(q[1]), saves.is_empty() and q[1] == "new"))
		bs.add_child(_big("Quit", func(): get_tree().quit()))
	else:
		var g := UI.frame(); panel = g; g.add_child(c); var sz := Vector2(632, 444)
		match p:
			"new":
				_top(c, "New expedition"); c.add_child(_row("Name", UI.edit(o.name, "", func(t): o.name = t.validate_filename(), 300))); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Crew", UI.tabs(["Solo", "Group"], o.crew, _crew))); c.add_child(UI.wrap(UI.label("A group gets a richer planet, dearer research and harder raids. Up to 8 can play either way.", 14, UI.DIM), 540))
				c.add_child(_row("Let others join", UI.toggle(o.open, func(x): o.open = x))); c.add_child(_row("Password", _secret(o.get("lock", ""), func(t): o.lock = t))); c.add_child(_row("Open router port automatically (UPnP)", UI.toggle(o.upnp, func(x): o.upnp = x))); c.add_child(UI.gap()); var land := UI.button("Land", func(): _host({crew = o.crew, name = o.name if o.name != "" else "Expedition"}), true, 17); c.add_child(land); panel.set_meta("first", land)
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
			"settings": sz = Vector2(996, 684); hud_tools.settings_page(c, self, go.bind("home"))
		g.custom_minimum_size = sz; g.anchor_left = 0.5; g.anchor_right = 0.5; g.anchor_top = 0.5; g.anchor_bottom = 0.5; g.offset_left = -sz.x / 2; g.offset_right = sz.x / 2; g.offset_top = -sz.y / 2; g.offset_bottom = sz.y / 2; g.pivot_offset = sz * 0.5; root.add_child(g)
	_fit(); panel.set_meta("slot", p); panel.set_meta("keep", p == "home"); panel.set_meta("back", "" if p == "home" else "back"); if anim: UI.appear(panel)
## A large interface scale leaves little room: what is up shrinks until all of it can be seen.
func _fit() -> void:
	if not is_instance_valid(panel): return
	var c: Control = panel.get_child(0) if page == "home" else panel; var z := c.get_combined_minimum_size(); var room := root.size - (Vector2(16, root.size.y * 0.09 + 20.0) if page == "home" else Vector2(16, 16)); if page == "home": z.x = 860.0
	c.scale = Vector2.ONE * minf(1.0, minf(room.x / z.x, room.y / z.y))
	if page == "home": var wide := row.get_combined_minimum_size().x; row.pivot_offset = Vector2(root.size.x * 0.5, 52); row.scale = Vector2.ONE * minf(1.0, room.x / wide)
func _crew(i: int) -> void: o.crew = i; o.open = i > 0; o.upnp = i > 0; go("new", false)
func _big(t: String, f: Callable, pri := false) -> Button:
	var b := UI.button(t, f, pri, 18); b.custom_minimum_size = Vector2(176, 52); return b
func _secret(t: String, f: Callable) -> LineEdit: var e := UI.edit(t, "None", f, 300); e.secret = true; e.max_length = 60; return e
func _past(n: String) -> void: past = n; go("past")
func _top(c: Control, t: String, back := "home") -> void: hud_tools.head(c, t).add_child(UI.button("Back", go.bind(back)))
func _row(t: String, x: Control) -> Control: var r := UI.h(16); r.custom_minimum_size.y = 40; r.add_child(UI.label(t, 15)); r.add_child(UI.gap()); r.add_child(x); return r
## A save with the time it was written and how long had been played by then.
func _saved(t: String, s: Dictionary, x: Control) -> Control:
	var r := UI.h(14); r.custom_minimum_size.y = 40; if t != "": var n := UI.label(t, 15); n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; n.custom_minimum_size.x = 190; r.add_child(n)
	r.add_child(UI.label(Saves.when(s.at).capitalize() if s.at > 0 else "", 14, UI.DIM)); r.add_child(UI.gap()); if s.time >= 0.0: r.add_child(UI.label(UI.clock(s.time) + " played", 14, UI.DIM))
	r.add_child(x); return r
func _host(q: Dictionary) -> void: Net.my_name = Settings.profile.name; Settings.save(); note.text = "Descending"; await get_tree().process_frame; await get_tree().process_frame; q.lock = o.get("lock", ""); var e := Net.host(q, o.open, Net.PORT, o.upnp); if e != "": notice(e); get_parent()._live()
func _join(a: String) -> void: Net.my_name = Settings.profile.name; Settings.profile.last_ip = a; Settings.save(); note.text = "Connecting"; var e := Net.join(a.strip_edges()); if e != "": notice(e); get_parent()._live()
