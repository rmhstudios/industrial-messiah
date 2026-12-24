extends CanvasLayer
## Title screen: a slow live view of the desert, a few words, nothing else.

var root := Control.new(); var panel: Control; var note: Label; var o := {crew = 0, open = false, upnp = false, name = "First Expedition"}; var lan := PacketPeerUDP.new(); var found := {}; var page := "home"; var hud_tools; var bg: ColorRect; var ip := ""
func _ready() -> void:
	layer = 10; root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var m := ShaderMaterial.new(); m.shader = load("res://shaders/title.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); bg.material = m; root.add_child(bg)
	if Settings.profile.name == "": Settings.profile.name = ["Muzzafar", "Ilyra", "Tahn", "Sefa", "Odrin", "Kesh"].pick_random()
	ip = Settings.profile.last_ip; hud_tools = load("res://scripts/client/hud.gd").new(); lan.bind(Net.LAN_PORT); note = UI.label("", 15, UI.BAD); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.anchor_right = 1.0; note.anchor_top = 0.94; note.anchor_bottom = 1.0; root.add_child(note); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; go("home"); Sfx.music("title")
func _exit_tree() -> void: lan.close(); hud_tools.free()
func notice(t: String) -> void: note.text = t
func redo_settings() -> void: go("settings", false)
func _process(_d: float) -> void:
	while lan.get_available_packet_count() > 0:
		var a = bytes_to_var(lan.get_packet()); var from := lan.get_packet_ip(); if a is Array and a.size() == 5 and a[0] == "IMSS" and not found.has(from): found[from] = a; if page == "join": go("join", false)
func go(p: String, anim := true) -> void:
	page = p; if panel: panel.queue_free()
	note.text = ""; var c := UI.v(12)
	if p == "home":
		panel = Control.new(); panel.set_anchors_preset(Control.PRESET_FULL_RECT); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(panel); c.anchor_left = 0.5; c.anchor_right = 0.5; c.anchor_top = 0.16; c.offset_left = -600; c.offset_right = 600; panel.add_child(c)
		var a := UI.label("INDUSTRIAL", 34, UI.BONE, "title", 300, 34); var b := UI.label("MESSIAH", 118, UI.BONE, "title", 200, 58); for l in [a, b]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(l)
		var sq := Control.new(); sq.custom_minimum_size.y = 74; c.add_child(sq); var s := UI.label("Whoever sells all the spice is the one they were waiting for.", 17, UI.INK, "body", 500); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(s); var sp := Control.new(); sp.custom_minimum_size.y = 22; c.add_child(sp); var bs := UI.v(10); bs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; c.add_child(bs); var saves := Net.list_saves()
		if saves.size() > 0: bs.add_child(_big("Continue", func(): _host({save = saves[0][0]}), true))
		for q in [["New expedition", "new"], ["Load", "load"], ["Join a crew", "join"], ["Settings", "settings"]]: if q[1] != "load" or saves.size() > 1: bs.add_child(_big(q[0], go.bind(q[1]), saves.is_empty() and q[1] == "new"))
		bs.add_child(_big("Quit", func(): get_tree().quit()))
	else:
		var g := UI.Glass.new(26, 30, 0.6); panel = g; g.add_child(c); var sz := Vector2(620, 440)
		match p:
			"new":
				_top(c, "New expedition"); c.add_child(_row("Name", UI.edit(o.name, "Expedition name", func(t): o.name = t.validate_filename(), 300))); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "Name", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Crew", UI.tabs(Data.CREWS.map(func(x): return x.name), o.crew, func(i): o.crew = i; if i > 0: o.open = true; go("new", false)))); c.add_child(UI.wrap(UI.label("Bigger crews get a richer planet, dearer research and harder raids. Anyone can still join or leave at any time, up to 8 people.", 13, UI.DIM), 540))
				c.add_child(_row("Let others join", UI.toggle(o.open, func(x): o.open = x))); c.add_child(_row("Open router port automatically (UPnP)", UI.toggle(o.upnp, func(x): o.upnp = x))); c.add_child(UI.gap()); c.add_child(UI.button("Land", func(): _host({crew = o.crew, name = o.name if o.name != "" else "Expedition"}), true, 17))
			"load": _top(c, "Load"); for s in Net.list_saves().slice(0, 8): c.add_child(_row(s[0], UI.button("Land", func(): _host({save = s[0]}), true)))
			"join":
				_top(c, "Join a crew"); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "Name", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Address", UI.edit(ip, "192.168.1.20 or host.example:24545", func(t): ip = t, 300))); c.add_child(UI.button("Connect", func(): _join(ip), true, 17)); c.add_child(UI.caps("On your network", 11)); if found.is_empty(): c.add_child(UI.label("Listening for hosts", 14, UI.DIM))
				for k in found: c.add_child(_row("%s   %d aboard" % [found[k][1], found[k][2]], UI.button("Join", func(): _join(k), true)))
			"settings": sz = Vector2(980, 680); hud_tools.settings_page(c, self, go.bind("home"))
		g.custom_minimum_size = sz; g.anchor_left = 0.5; g.anchor_right = 0.5; g.anchor_top = 0.5; g.anchor_bottom = 0.5; g.offset_left = -sz.x / 2; g.offset_right = sz.x / 2; g.offset_top = -sz.y / 2; g.offset_bottom = sz.y / 2; root.add_child(g)
	if anim: UI.appear(panel)
func _big(t: String, f: Callable, pri := false) -> Button:
	var b := UI.button(t, f, pri, 17); b.custom_minimum_size = Vector2(280, 46); if not pri: b.add_theme_stylebox_override("normal", UI.box(Color(UI.INK, 0.42), 11))
	return b
func _top(c: Control, t: String) -> void: var r := UI.h(12); r.add_child(UI.title(t, 24)); r.add_child(UI.gap()); r.add_child(UI.button("Back", go.bind("home"))); c.add_child(r)
func _row(t: String, x: Control) -> Control: var r := UI.h(16); r.custom_minimum_size.y = 40; r.add_child(UI.label(t, 15)); r.add_child(UI.gap()); r.add_child(x); return r
func _host(q: Dictionary) -> void: Net.my_name = Settings.profile.name; Settings.save(); note.text = "Descending"; await get_tree().process_frame; await get_tree().process_frame; var e := Net.host(q, o.open, Net.PORT, o.upnp); if e != "": notice(e)
func _join(a: String) -> void: Net.my_name = Settings.profile.name; Settings.profile.last_ip = a; Settings.save(); note.text = "Connecting"; var e := Net.join(a.strip_edges()); if e != "": notice(e)
