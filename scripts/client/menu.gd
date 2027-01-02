extends CanvasLayer
## The first page: a painting that moves, the name of the game and what you can do. No world runs behind it, so it is there at once and
## costs next to nothing. The files of the game come in meanwhile, see Ahead. "Your likeness" stands on a stage of its own, see Booth.

var root := Control.new(); var panel: Control; var note: Label; var o := {open = false, name = "First Expedition", rules = {}}; var lan := PacketPeerUDP.new(); var found := {}; var page := "home"; var settings_page: Page; var bg: ColorRect
func _ready() -> void:
	layer = 10; root.theme = UI.theme(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); root.resized.connect(_fit); bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var m := ShaderMaterial.new(); m.shader = load("res://shaders/title.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); for q in [["art", "title.jpg"], ["sky_t", "title_sky.jpg"], ["cut_t", "title_cut.png"]]: m.set_shader_parameter(q[0], load("res://assets/ui/" + q[1]))
	bg.material = m; get_viewport().disable_3d = true; root.add_child(bg)
	if Settings.profile.name == "": Settings.profile.name = ["Asher", "Ilyra", "Tahn", "Sefa", "Odrin", "Keziah"].pick_random()
	ip = Settings.profile.last_ip; settings_page = load("res://scripts/client/windows/settings.gd").new(); lan.bind(Net.LAN_PORT); note = UI.label("", 16, UI.AMBER, "body", 600); note.add_theme_color_override("font_outline_color", UI.INK); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _below(); Pad.host = self; Pad.mouse(true); me.changed.connect(_someone); safe.changed.connect(_moved); get_window().files_dropped.connect(_take_in); go("news" if Settings.updated() else "home"); Sfx.music("title")
func _exit_tree() -> void: lan.close()
## What there is to say, by its kind: "bad" went wrong, "good" is done, "busy" is under way. In a window it stands in the room kept for it, see `_room`.
const TONE := {bad = "bad", good = "good", busy = "echo"}
func notice(t: String, kind := "bad") -> void:
	if note.text == t: return
	note.text = t; note.add_theme_color_override("font_color", UI.AMBER if note.get_parent() == root else UI.SAYS[TONE[kind]])
## Two lines are kept free for it, so that nothing moves when there is something to say.
const NOTE := 42.0
func _room(c: Control) -> void:
	var s := Control.new(); s.custom_minimum_size.y = NOTE; s.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(s); note.reparent(s, false); note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	note.add_theme_constant_override("outline_size", 0); note.add_theme_font_size_override("font_size", 15); note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.max_lines_visible = 2; note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
## Without such a window it stands at the foot of the painting.
func _below() -> void:
	if note.get_parent(): note.get_parent().remove_child(note)
	root.add_child(note); note.add_theme_constant_override("outline_size", 8); note.add_theme_font_size_override("font_size", 16); note.add_theme_color_override("font_color", UI.AMBER); note.vertical_alignment = VERTICAL_ALIGNMENT_TOP; note.autowrap_mode = TextServer.AUTOWRAP_OFF; note.max_lines_visible = -1; note.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); note.anchor_top = 0.94
func redo_settings() -> void: go("settings", false)
var row: VBoxContainer; var emblem: Control; var star: TextureRect   ## the first page: words below the name, all on one middle line. The star turns
func _process(_d: float) -> void:
	var way: String = Net.way_in(); if way != "": notice(way, "busy")
	_newer(); _gate(_d); if page in ["continue", "past"]: _unpack_one()
	while lan.get_available_packet_count() > 0:
		var a = bytes_to_var(lan.get_packet()); var from := lan.get_packet_ip(); if a is Array and a.size() == 5 and a[0] == "IMSS" and a[3] is int:
			var k := Invite.written(from, a[3]); if not found.has(k): found[k] = a; _news = true
	if _news and (page == "address" or page == "worlds" and me.state == "out") and not Pad.typing(): go(page, false)   # not while someone types an address on the screen
	if glass and not booth and get_parent().ahead.folk(): booth = Booth.new(); booth.glass = glass; glass.in_ = booth; add_child(booth); get_viewport().disable_3d = false; create_tween().tween_property(bg, "modulate:a", 0.0, 0.5)
	if page == "home" and is_instance_valid(star): star.rotation = fmod(Time.get_ticks_msec() * 0.00004, TAU)
## A newer version, see Update: on its way, or there to be taken. The word is made with the page and shown when it is time. To build the page anew
## would lose a notice, the highlight and a click that is just under way. What the note says of it gives way to everything else.
var later: Word; var _told := ""
func _newer() -> void:
	var u = get_parent().get("update"); var s: String = u.state if u and page == "home" else ""; var t := "%s is on its way, %d%%" % [u.version, int(u.share * 100.0)] if s == "coming" else ""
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
	["Voices of the songs", "Kokoro-82M by hexgrad, Apache License 2.0. Mixed and set to our own tunes. The words are from the Aramaic of Daniel."], ["Clocks", "OwlStorm and cabled_mess on freesound.org"], ["Stone, metal and leather", "Poly Haven"], ["People", "Shaped from the base mesh of MakeHuman"],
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
const READ := ["credits", "likeness", "news", "settings", "wiki"]   ## pages where nothing is asked for, so nothing is answered
## Where Back leads, when that is not the first page.
const UP := {crash = "broke", past = "continue", clash = "continue", off = "past", gone = "past", leave = "own", back = "stored", address = "worlds", found = "worlds", own = "worlds", knock = "worlds", stored = "own", drop = "own"}
func pad_back() -> void:
	if page == "continue" and is_instance_valid(_mine) and _mine.cancel(): return
	if page != "home": go(UP.get(page, "home"))
func go(p: String, anim := true) -> void:
	page = p; _news = false; _below(); if panel: panel.queue_free()
	if glass: glass.queue_free(); glass = null
	if booth: booth.queue_free(); booth = null; get_viewport().disable_3d = true; create_tween().tween_property(bg, "modulate:a", 1.0, 0.3)
	note.text = ""; var c: VBoxContainer = null if p == "home" else UI.v(12 if p != "new" else 9); _shelf = null
	if p == "home":
		panel = Control.new(); panel.set_anchors_preset(Control.PRESET_FULL_RECT); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(panel); emblem = Control.new(); emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(emblem)
		star = _paint("logo_star.webp", Rect2(-300, -300, 600, 600)); star.pivot_offset = Vector2(300, 300); _paint("logo_words.webp", Rect2(-340, -128, 680, 260))
		row = UI.v(0); row.alignment = BoxContainer.ALIGNMENT_CENTER; panel.add_child(row); _some = not Saves.list().is_empty() or safe.used() > 0; var small := UI.h(6); small.alignment = BoxContainer.ALIGNMENT_CENTER
		if _some: row.add_child(_word("Continue", func(): go("continue"); safe.look(), 42))
		for q in [["New expedition", "new"], ["Worlds", "worlds"], ["Your likeness", "likeness"]]: row.add_child(_word(q[0], go.bind(q[1])))
		for q in [["What's new", go.bind("news")], ["Wiki", go.bind("wiki")], ["Settings", go.bind("settings")], ["Credits", go.bind("credits")], ["Report", go.bind("report")], ["Quit", func(): Net.stop(); get_tree().quit()]]: small.add_child(_word(q[0], q[1], 26))
		var air := Control.new(); air.custom_minimum_size.y = 14; row.add_child(air); row.add_child(small)
		var line := UI.h(0); line.alignment = BoxContainer.ALIGNMENT_CENTER; line.custom_minimum_size.y = 26 * 1.52; row.add_child(line); later = _word("", _take, 26); later.visible = false; line.add_child(later); _newer()   # its line is always kept free: would the others move, somebody who is about to click on Settings would start the game anew
	else:
		var g := UI.frame(); panel = g; g.add_child(c); var sz := Vector2(632, 444)
		match p:
			"new":
				_top(c, "New expedition"); var called := UI.edit(o.name, "", func(t): o.name = t, 300); called.max_length = 60; c.add_child(_row("Name", called)); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300)))
				for k in Data.RULES: var r := UI.h(16); r.custom_minimum_size.y = 43; r.add_child(UI.rule(k, 15)); r.add_child(UI.gap()); r.add_child(UI.toggle(o.rules.get(k, true), func(x): o.rules[k] = x)); c.add_child(r); sz.y += 53.0
				for k in Data.MEASURES: c.add_child(UI.measure(k, o.rules.get(k, "usual"), func(v): o.rules[k] = v; go("new", false))); sz.y += 53.0 - 40.0   # they take up what was left free
				c.add_child(UI.gap()); _room(c); var land := UI.button("Go", func(): _host({name = o.name if o.name != "" else "Expedition", rules = o.rules}), true, 17); c.add_child(land); panel.set_meta("first", land)
			"continue": sz = Vector2(940, 664); _own_worlds(c)
			"past": sz = Vector2(870, 664); _past(c)
			"clash": sz = Vector2(700, 300); _clash(c)
			"gone":
				var both: bool = own.state not in ["here", "", "there"]; var where: String = "from this computer and from your account" if both else "from your account" if own.state == "there" else "from this computer"
				sz.y = 280.0; _ask(c, "Delete this world?", "past", "%s and all its earlier saves are deleted %s. You cannot undo this." % [_cut(own.title), where], [UI.signed("export", "Export first", _export), UI.signed("delete", "Delete", func(): _work(safe.remove.bind(own), func(_a): _forget(own); go("continue", false)), true)])
			"off":
				sz.y = 280.0; _ask(c, "Remove from your account?", "past", "%s stays on this computer. Its saves on your account are deleted, so your other computers can no longer get it." % _cut(own.title), [UI.signed("off", "Remove from account", func(): _work(safe.take_off.bind(own), func(_a): own.state = "here"; go("continue", false)), true)])
			"leave":
				sz.y = 280.0; _ask(c, "Remove from your list?", "own", "%s is not deleted. It belongs to %s, and you can join again with its code." % [_cut(pick.get("name", "")), _cut(pick.get("owner", {}).get("name", "somebody else"))], [UI.signed("leave", "Remove from list", func(): _did(await there.forget(pick.id), "worlds"), true)])
			"back":
				sz.y = 280.0; _ask(c, "Restore this save?", "stored", "%s goes back to how it was on %s, for everybody who plays there." % [_cut(pick.get("name", "")), _when(_older.get("createdAt"))], [UI.signed("restore", "Restore", func(): if _did(await there.restore(pick.id, _older.id), "own"): notice("Restored", "good"), true)])
			"worlds": sz = Vector2(760, 664) if me.state == "in" else Vector2(632, 520); _worlds(c)
			"address": _top(c, "By address", "worlds"); _address(c, true)
			"found": _found(c)
			"own": sz.y = 470.0 if pick.get("mine") else 220.0; _own(c)
			"stored": sz = Vector2(700, 480); _top(c, "Earlier saves", "own"); _shelf = UI.v(6); _shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.scroll(_shelf, Vector2(620, 360))); _fetch()
			"drop":
				sz.y = 280.0; _ask(c, "Delete this world?", "own", "%s and all its saves are deleted for everybody who plays there. You cannot undo this." % _cut(pick.get("name", "")), [UI.signed("import", "Save a copy first", _copy), UI.signed("delete", "Delete", _drop, true)])
			"knock":
				sz.y = 236.0; _top(c, "Password", "worlds"); var e := _secret("", func(t): secret = t); secret = ""; var on := func() -> void: _enter(asked.merged({password = secret}, true))
				e.placeholder_text = ""; e.set_meta("done", on); e.text_submitted.connect(func(_t): on.call())
				c.add_child(_row(_cut(asked.get("name", asked.get("code", ""))), e)); c.add_child(UI.gap()); _room(c); c.add_child(UI.button("Join", on, true, 17)); panel.set_meta("first", e)
			"credits":
				sz = Vector2(760, 640); _top(c, "Credits"); var l := UI.v(10); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.tabs(["Thanks", "Licences"], legal, func(i): legal = i; go("credits", false)))
				if legal == 0:
					c.add_child(UI.scroll(l, Vector2(680, 460)))
					for q in THANKS: var d := UI.card(12); var t := UI.v(3); d.add_child(t); t.add_child(UI.label(q[0], 17, UI.BONE, "body", 600)); t.add_child(UI.wrap(UI.label(q[1], 15), 610)); l.add_child(d)
				else:
					c.add_child(UI.scroll(l, Vector2(680, 460)))
					_fill(l)
			"news":
				sz = Vector2(760, 640); _top(c, "What's new"); var l := UI.v(10); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var all := News.rows().slice(0, News.SHOWN)
				c.add_child(UI.tabs(all.map(func(q): return q[0]), told, func(i): told = i; go("news", false))); c.add_child(UI.scroll(l, Vector2(680, 460)))
				for q in all[told][1]:
					var d := UI.card(12); var t := UI.v(3); d.add_child(t); t.add_child(UI.label(q[0], 17, UI.BONE, "body", 600)); l.add_child(d)
					if q[1] != "": t.add_child(UI.wrap(UI.label(q[1], 15), 610))
			"broke":   # the word for it is taken at once, so that it comes only once
				sz.y = 216.0; _of = Report.broke.get("line", _of); Report.broke = {}
				if Settings.profile.asked and not _asks: _ask(c, "The last game broke off", "home", "Nothing has been sent", [UI.signed("export", "Report it", go.bind("report"), true)])
				else:   # once, after the first
					sz.y = 246.0; _asks = true; Settings.profile.asked = true; Settings.save(); _ask(c, "The last game broke off", "home", "Send a report of this crash and of later ones to RMH Studios? It holds the error, your system and graphics card, and no names.", [UI.button("Show it", go.bind("crash")), UI.button("No", func(): _asks = false; go("home")), UI.button("Send", _agree, true)])
			"crash":
				sz = Vector2(760, 640); _top(c, "Crash report", "broke"); var l := UI.v(0); c.add_child(UI.scroll(l, Vector2(680, 440))); _lines(l, JSON.stringify(Tell.report(Report.log_of(_of), _of, "broke", Tell._names()), "  ")); c.add_child(UI.gap()); var on := UI.button("Send", _agree, true); c.add_child(on); panel.set_meta("first", on)
			"report": sz = Vector2(760, 640); _top(c, "Report a problem"); _report(c)
			"wiki": sz = Vector2(1156, 704); _top(c, "Wiki"); c.add_child(WikiView.new(576.0))
			"likeness": sz = Vector2(616, 780); c.add_theme_constant_override("separation", 10); glass = Likeness.new(); root.add_child(glass); glass.fill(c, g, go.bind("home"))
			"settings": sz = Vector2(996, 684); settings_page.build(c, self, go.bind("home"))
		if note.get_parent() == root and p not in READ: _room(c)   # no buttons at the foot of this one
		if note.get_parent() != root: sz.y += NOTE + c.get_theme_constant("separation")
		g.custom_minimum_size = sz; g.anchor_left = 0.5; g.anchor_right = 0.5; g.anchor_top = 0.5; g.anchor_bottom = 0.5; g.offset_left = -sz.x / 2; g.offset_right = sz.x / 2; g.offset_top = -sz.y / 2; g.offset_bottom = sz.y / 2; g.pivot_offset = sz * 0.5; root.add_child(g)
		if p == "likeness": g.anchor_left = 1.0; g.anchor_right = 1.0; g.offset_left = -sz.x - 24.0; g.offset_right = -24.0; g.pivot_offset.x = sz.x
	_fit(); panel.set_meta("slot", p); panel.set_meta("keep", p == "home"); panel.set_meta("back", "" if p == "home" else "back"); if anim: UI.appear(panel)
	if Settings.lost != "": notice(Settings.lost); Settings.lost = ""
## A large interface scale leaves little room: what is up shrinks until all of it can be seen.
func _fit() -> void:
	if not is_instance_valid(panel): return
	if page != "home": var z := panel.get_combined_minimum_size(); panel.scale = Vector2.ONE * minf(1.0, minf((root.size.x - 16.0) / z.x, (root.size.y - 16.0) / z.y)); return
	var z := row.get_combined_minimum_size(); var k := minf(1.0, (root.size.y - 40.0) / (z.y + 520.0)); var mid := minf(400.0 * k, root.size.x * 0.5); var gap := minf(1.0, (root.size.y - 40.0 - (z.y + 520.0) * k) / 200.0) * 34.0   # the emblem is 450 tall
	emblem.scale = Vector2.ONE * k * 0.94; emblem.position = Vector2(mid, 240.0 * k + gap); row.size = z; row.scale = Vector2.ONE * k; row.position = Vector2(mid - z.x * k * 0.5, 490.0 * k + gap * 1.6)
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
# ---------------------------------------------------------------- a problem, see Report
var _asks := false; var _of := ""; var _with := false   ## _asks: whether crash reports may be sent is still unanswered. The first line in the log of the game that broke off. Whether a save goes along
## When the menu comes up: what the last game left behind.
func tell() -> void:
	if Report.broke:
		if Tell.on("crashes"): Tell.crash(Report.broke.line); _of = Report.broke.line; Report.broke = {}; notice("The last game broke off. Its report goes to RMH Studios")
		else: go("broke", false)
	Tell.flush(Account.at)
func _agree() -> void: _asks = false; Settings.put("crashes", true); Tell.crash(_of); Tell.flush(Account.at); go("home"); notice("The report goes to RMH Studios. Settings, Game turns this off")
func _report(c: Control) -> void:
	var t := Report.text(_of); var l := UI.v(0); c.add_child(UI.scroll(l, Vector2(680, 380))); _lines(l, t); var s := Saves.list(); _with = false
	if not s.is_empty(): c.add_child(_row("Add the save of %s" % _cut(s[0].title), UI.toggle(false, func(x): _with = x)))
	c.add_child(UI.label("GitHub is public. Everybody can read what you attach there.", 15, UI.AMBER)); c.add_child(UI.gap())
	var on := UI.signed("export", "Save it and open GitHub", func(): _hand_in(t, s[0].file if _with else ""), true); c.add_child(on); panel.set_meta("first", on)
func _lines(l: Control, t: String) -> void:   # a piece a frame, so that the page opens at once
	var all := t.split("\n"); var i := 0
	while i < all.size() and is_instance_valid(l): l.add_child(UI.wrap(UI.label("\n".join(all.slice(i, i + 40)), 13), 650)); i += 40; await get_tree().process_frame
func _hand_in(t: String, save: String) -> void:
	var r := Report.pack(t, save); if r.has("error"): notice("Could not write it: %s" % r.error); return
	notice("Attach %s to the form" % r.at.get_file()); Report.hand_in(r.at)

# ---------------------------------------------------------------- worlds that live on the site, and the way to one without it
var me: Object = Account; var there: Object = Online; var safe: Object = Cloud   ## a test puts somebody else here
var tab := 0; var ask := ""; var code := ""; var ip := ""; var secret := ""; var made := {}   ## which list, what is searched and typed. made: the world that is being founded
var pick := {}; var asked := {}                  ## the world whose page is open. What we want to go into, while the password is asked for
var _shelf: VBoxContainer; var _got := {}; var _next := ""; var _turn := 0; var _again := 0.0; var _was := ""   ## the rows on the page. What the site said last, by tab

## Signed in, signed out or on the way there.
func _someone() -> void:
	if page == "continue": go("continue", false); notice(me.error); return
	if page not in ["worlds", "address", "found", "own", "stored", "drop", "leave", "back", "knock"]: return
	if me.state != "in": _got = {}
	go("worlds", false); notice(me.error)
## What is under way is said below, and what stands in the list does not grow old.
func _gate(dt: float) -> void:
	var way: String = there.busy if there.busy != "" else safe.busy
	if way != "": notice(way, "busy"); _was = way
	elif _was != "":
		if note.text == _was: note.text = ""
		_was = ""
	if page != "worlds" or me.state != "in" or there.busy != "": return
	_again -= dt; if _again <= 0.0 and not Pad.typing(): _fetch()
func _worlds(c: Control) -> void:
	var h: HBoxContainer = UI.head(c, "Worlds")
	if me.state == "in": h.add_child(UI.tabs(["Yours", "Everybody's"], tab, func(i): tab = i; go("worlds", false), 13, true))
	h.add_child(UI.button("Back", go.bind("home")))
	if me.state != "in":
		if me.state == "asking": var r := UI.h(14); r.custom_minimum_size.y = 40; r.add_child(UI.label("Go on in your browser", 16)); r.add_child(UI.gap()); r.add_child(UI.button("Cancel", func(): me.cancel())); c.add_child(r)
		else: var b := UI.button("Sign in with RMH Studios", func(): note.text = ""; me.sign_in(), true, 17); c.add_child(b); panel.set_meta("first", b)
		c.add_child(UI.gap()); c.add_child(UI.label("Or without an account", 14, UI.DIM)); _address(c, false); return
	var e := UI.edit(code, "Code or link", func(t): code = t, 300); e.set_meta("done", _by_code); e.text_submitted.connect(func(_t): _by_code()); panel.set_meta("first", e); var q := UI.h(10); q.add_child(e); q.add_child(UI.button("Join", _by_code)); q.add_child(UI.gap()); c.add_child(q)
	if tab == 1: var f := UI.edit(ask, "Search", func(t): ask = t; _next = ""; _again = 0.4, 200); q.add_child(f)
	_shelf = UI.v(6); _shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.scroll(_shelf, Vector2(680, 430))); _fill_shelf(); _again = 0.0
	_room(c); var l := UI.h(10); c.add_child(l); var n := UI.button("New world", func(): made = {name = o.name, visibility = "unlisted", password = "", save = ""}; go("found"), true, 16); l.add_child(n); l.add_child(UI.button("By address", go.bind("address"))); l.add_child(UI.gap()); l.add_child(_clip(me.user.get("name", ""), 160, 14, UI.DIM)); l.add_child(UI.button("Sign out", func(): me.sign_out()))
static func _cut(t: Variant, n := 28) -> String: var x := str(t); return x if x.length() <= n else x.left(n - 1) + "…"
## A name others have chosen: it never pushes anything else aside.
func _clip(t: Variant, w: float, size := 15, tone := UI.BONE) -> Label: var l := UI.label(_cut(t, 40), size, tone); l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.custom_minimum_size.x = minf(w, l.get_theme_font("font").get_string_size(l.text, 0, -1, size).x + 3.0); return l
## Asks the site for what the page shows. A later question makes the answer to an earlier one worthless.
func _fetch(more := false) -> void:
	_turn += 1; _again = 20.0; var turn := _turn; var p := page; var t := tab; var a: Dictionary
	if p == "stored": a = await there.saves(pick.get("id", ""))
	elif t == 0: a = await there.mine()
	else: a = await there.list(ask, _next if more else "")
	if turn != _turn or page != p or not is_instance_valid(_shelf): return
	if a.has("error"): notice(a.error); return
	if p == "stored": _stored(a.get("saves", [])); return
	var l: Array = a.get("worlds", []); if more: l = _got.get(t, []) + l
	_next = str(a.get("nextCursor", "")) if a.get("nextCursor") != null else ""; if _got.get(t) == l: return
	_got[t] = l; _fill_shelf()
func _fill_shelf() -> void:
	for k in _shelf.get_children(): _shelf.remove_child(k); k.queue_free()
	if not _got.has(tab): return
	for w: Dictionary in _got[tab]: _shelf.add_child(_world(w))
	if tab == 1 and _next != "": _shelf.add_child(UI.button("More", _fetch.bind(true)))
func _world(w: Dictionary) -> Control:
	var r := UI.h(12); r.custom_minimum_size.y = 42; r.add_child(_col(w.name, 220)); var k := Control.new(); k.custom_minimum_size.x = 18.0; k.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(UI.Lock.make() if w.get("locked") else k)
	r.add_child(_col("" if w.get("mine") else w.owner.name, 0, 14, UI.DIM)); r.add_child(_col("%d of %d" % [w.players, w.maxPlayers] if w.get("running") else _when(w.get("lastPlayedAt")), 104, 14, UI.GOOD if w.get("running") else UI.DIM, true))
	if tab == 0: var b := UI.button("Manage", _open.bind(w)); b.custom_minimum_size.x = 92.0; r.add_child(_named(b, w, "change"))
	r.add_child(_named(UI.button("Join", func(): _enter({id = w.id, name = w.name}), true), w, "join")); return r
## Something in a column of its own: as wide in every row, whatever stands in it. w = 0: what is left.
func _col(t: Variant, w: float, size := 15, tone := UI.BONE, right := false) -> Label:
	var l := UI.label(str(t), size, tone); l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.custom_minimum_size.x = w; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if w == 0.0: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if right: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l
## A question before something that cannot be taken back.
func _ask(c: Control, t: String, back: String, what: String, l: Array) -> void:
	_top(c, t, back); c.add_child(UI.wrap(UI.label(what, 15), 552)); c.add_child(UI.gap()); _room(c); var r := UI.h(12); c.add_child(r); r.add_child(UI.gap()); for b in l: r.add_child(b)
var _older := {}   ## the save of an online world that is asked about
## So that a controller finds the same button again when the list has been filled anew.
func _named(b: Button, w: Dictionary, k: String) -> Button: b.set_meta("what", "%s %s" % [k, w.get("id", w.get("name", ""))]); return b
static func _unix(t: Variant) -> int: return int(Time.get_unix_time_from_datetime_string(t.left(19))) if t is String and t.length() >= 19 else 0
static func _when(t: Variant) -> String: var u := _unix(t); return Saves.when(u).capitalize() if u > 0 else ""
func _by_code() -> void:
	var c: String = there.code_in(code); if c == "": notice("That is not a code or a link"); return
	_enter({code = c})
## Into a world. The password is only asked for when the site wants one.
func _enter(q: Dictionary) -> void:
	if there.busy != "": return
	asked = q; note.text = ""; Net.my_name = Settings.profile.name; Settings.save(); var way := q.duplicate(); way.erase("name"); var a: Dictionary = await there.enter(way)
	if not is_inside_tree() or not a.has("error"): return
	if a.get("code") in ["password_needed", "wrong_password"]: secret = ""; go("knock"); if a.code == "password_needed": return
	notice(a.error)
## What the site said to a wish: on to the next page, or why not.
func _did(a: Dictionary, to := "") -> bool:
	if not is_inside_tree(): return false
	if a.has("error"): notice(a.error); return false
	if a.get("world") is Dictionary: pick = a.world
	_got.erase(0); _got.erase(1); if to != "": go(to, false)
	return true
func _found(c: Control) -> void:
	_top(c, "New world", "worlds"); c.add_child(_row("Name", UI.edit(made.name, "", func(t): made.name = t, 300))); c.add_child(_row("Open to", UI.tabs(["Anyone with the code", "Everybody"], int(made.visibility == "public"), func(i): made.visibility = ["unlisted", "public"][i]; go("found", false)))); c.add_child(_row("Password", _secret(made.password, func(t): made.password = t)))
	var l := Saves.list(); var saves := l.map(func(s): return s.name); if saves: c.add_child(_row("Begin with", UI.choice(["A new garden"] + l.map(func(s): return _cut(s.title)), saves.find(made.save) + 1, func(i): made.save = saves[i - 1] if i > 0 else "", 300)))
	c.add_child(UI.gap()); _room(c); var b := UI.button("Go", _create, true, 17); c.add_child(b); panel.set_meta("first", b)
func _create() -> void:
	if there.busy != "": return
	var a: Dictionary = await there.create(made.name.strip_edges() if made.name.strip_edges() != "" else "Expedition", made.visibility, made.password, made.save); if _did(a): tab = 0; _enter({id = a.world.id, name = a.world.name})
func _open(w: Dictionary) -> void: pick = w; made = {name = w.name, password = ""}; go("own")
## One world: what everybody can do who has been in it, and what only its owner can.
func _own(c: Control) -> void:
	_top(c, _cut(pick.name), "worlds"); var name_: Label = UI.band(c).get_child(1).get_child(0); name_.custom_minimum_size.x = minf(430.0, name_.get_theme_font("font").get_string_size(name_.text, 0, -1, name_.get_theme_font_size("font_size")).x + 3.0); name_.clip_text = true; name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # others have chosen it, and it may be all W. Not yet in the tree, the label cannot tell its own size
	var k := UI.h(10); k.add_child(UI.label(pick.get("code", ""), 20, UI.BONE, "body", 600)); k.add_child(UI.button("Copy link", func(): DisplayServer.clipboard_set(there.link(pick.code)); notice("Link copied", "good"), true)); c.add_child(_row("Code", k)); var l := UI.h(10); var take := [UI.signed("download", "Download", _download), UI.signed("import", "Save a copy", _copy)]
	if not pick.get("mine"):
		c.add_child(UI.gap()); _room(c); c.add_child(l); for b in take + [UI.gap(), UI.signed("leave", "Remove", go.bind("leave"))]: l.add_child(b)
		return
	k.add_child(UI.button("New code", func(): if _did(await there.change(pick.id, {newCode = true}), "own"): notice("The old code and its links no longer work", "good")))
	c.add_child(_row("Open to", UI.tabs(["Anyone with the code", "Everybody"], int(pick.visibility == "public"), func(i): _did(await there.change(pick.id, {visibility = ["unlisted", "public"][i]}), "own"))))
	c.add_child(_row("Name", UI.edit(made.name, "", func(t): made.name = t, 300))); var e := _secret(made.password, func(t): made.password = t); var p := UI.h(10); if pick.get("locked"): e.placeholder_text = "Unchanged"; e.custom_minimum_size.x = 150; p.add_child(UI.button("Remove password", func(): _did(await there.change(pick.id, {password = null}), "own")))
	p.add_child(e); c.add_child(_row("Password", p)); var b := UI.button("Save", _keep, true); var s := UI.h(10); s.add_child(UI.gap()); s.add_child(b); c.add_child(s); c.add_child(UI.gap())
	_room(c); c.add_child(l); for q in take + [UI.signed("restore", "Earlier saves", go.bind("stored")), UI.gap(), UI.signed("delete", "Delete", go.bind("drop"))]: l.add_child(q)
func _keep() -> void:
	var f := {}; var n: String = made.name.strip_edges(); if n != "" and n != pick.name: f.name = n
	if made.password != "": f.password = made.password
	if f and _did(await there.change(pick.id, f)): made.password = ""; go("own", false); notice("Saved", "good")
func _copy() -> void:
	var a: Dictionary = await there.keep_copy(pick.id); if _did(a): notice("Saved under Continue as " + _cut(a.get("name", pick.name)), "good")
func _download() -> void: UI.files(root, FileDialog.FILE_MODE_SAVE_FILE, Saves.key(pick.name), func(p): _download_to(p[0]))
func _download_to(p: String) -> void: if _did(await there.download(pick.id, p)): notice("Downloaded", "good")
func _drop() -> void: if _did(await there.remove(pick.id), "worlds"): notice("Deleted", "good")
func _stored(l: Array) -> void:
	for k in _shelf.get_children(): _shelf.remove_child(k); k.queue_free()
	for s: Dictionary in l:
		var r := UI.h(14); r.custom_minimum_size.y = 40; r.add_child(_col(_when(s.createdAt), 130)); r.add_child(_col(s.get("by", ""), 0, 14, UI.DIM)); r.add_child(_col(UI.clock(s.playedSeconds) + " played", 130, 14, UI.DIM, true))
		r.add_child(UI.signed("restore", "Restore", func(): _older = s; go("back"))); _shelf.add_child(r)
## Somebody else's computer or a server, with nothing between.
func _address(c: Control, all: bool) -> void:
	c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Address", UI.edit(ip, "192.168.1.20 or host.example:24545", func(t): ip = t, 300))); c.add_child(_row("Password", _secret(Net.key, func(t): Net.key = t))); c.add_child(UI.button("Connect", func(): _join(ip), all, 17 if all else 15)); c.add_child(UI.caps("On your network", 14)); if found.is_empty(): c.add_child(UI.label("Listening for hosts", 14, UI.DIM))
	for k in found: c.add_child(_row("%s   %d aboard" % [_cut(found[k][1]), int(found[k][2])], UI.button("Join", func(): _join(k), true)))
func _secret(t: String, f: Callable) -> LineEdit: var e := UI.edit(t, "None", f, 300); e.secret = true; e.max_length = 60; return e
# ---------------------------------------------------------------- your own worlds, here and on your account
var own := {}   ## the row of `Cloud.rows` whose page is open
const STATE := {here = "Only on this computer", there = "Only on your account", same = "Saved to your account", up = "Uploading", down = "Newer on your account", both = "Played on two computers"}
const SIGN := {here = "computer", there = "cloud", same = "saved", up = "upload", down = "download", both = "choose"}
const SORTS := ["Last played", "Last opened", "Created", "Name", "Time played", "My order"]; enum { PLAYED, OPENED, CREATED, NAME, TIME, MINE }
var _look := ""; var _mine: DragList; var _count: Label; var _by: OptionButton
func _own_worlds(c: Control) -> void:
	var h: HBoxContainer = UI.head(c, "Continue"); _count = UI.label("", 14, UI.DIM); h.add_child(_count); h.add_child(UI.button("Back", go.bind("home")))
	var b := UI.h(10); c.add_child(b); b.add_child(UI.edit(_look, "Search", func(t): _look = t; _list_worlds(), 240)); b.add_child(UI.gap()); b.add_child(UI.label("Sort by", 14, UI.DIM)); _by = UI.choice(SORTS, _kept().sort, func(i): _kept().sort = i; Settings.save(); _list_worlds(), 150); b.add_child(_by); b.add_child(UI.signed("import", "Import", _import))
	_mine = DragList.new(); _mine.dropped.connect(_dropped); c.add_child(UI.scroll(_mine, Vector2(850, 420 if me.state != "in" else 480))); _list_worlds()
	if me.state == "in": return
	_room(c); var f := UI.h(14); f.custom_minimum_size.y = 40; c.add_child(f); f.add_child(UI.label("Go on in your browser" if me.state == "asking" else "Signed in, you can go on with them on any computer", 14, UI.DIM)); f.add_child(UI.gap())
	f.add_child(UI.button("Cancel", func(): me.cancel()) if me.state == "asking" else UI.button("Sign in with RMH Studios", func(): note.text = ""; me.sign_in()))
func _list_worlds() -> void:
	_late = _mine.held != null; if _late: return   # not under the hand, see `_dropped`
	for k in _mine.get_children(): _mine.remove_child(k); k.queue_free()
	_wait.clear(); _count.text = "%d on your account" % safe.used() if safe.on() and safe.known else ""; var all := sorted(safe.rows(), _kept()); var seen := all.filter(func(q): return _look.strip_edges() == "" or _look.strip_edges().to_lower() in q.title.to_lower()); _mine.fixed = seen.size() < all.size() or all.size() < 2
	for s: Dictionary in seen: _own_world(s)
	if seen.is_empty(): _mine.fixed = true; _mine.put(UI.label("No world yet" if all.is_empty() else "No world with that name", 15, UI.DIM), null)
func _own_world(s: Dictionary) -> void:
	var r := UI.h(14); r.custom_minimum_size.y = 84; r.set_meta("tag", _tag(s)); var g := UI.signed("grip", "Move", func(): pass, false, true); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; g.modulate.a = 0.0 if _mine.fixed else 0.55; g.visible = not _mine.fixed or not Pad.on; for q in ["normal", "hover", "pressed"]: g.add_theme_stylebox_override(q, UI.clear_box(Vector2(3, 8)))
	r.add_child(_named(g, s, "move")); r.add_child(_picture(s, Vector2(128, 72)))
	var t := UI.v(2); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.alignment = BoxContainer.ALIGNMENT_CENTER; t.add_child(_col(s.title, 0, 17)); t.add_child(_col(_short(s.get("sum", {})), 0, 14, UI.DIM)); r.add_child(t)
	var p := UI.v(2); p.custom_minimum_size.x = 124.0; p.alignment = BoxContainer.ALIGNMENT_CENTER; p.add_child(_col(UI.clock(s.time) + " played" if s.time >= 0.0 else "", 124, 14)); p.add_child(_col(Saves.when(s.at).capitalize() if s.at > 0 else "", 124, 14, UI.DIM)); r.add_child(p)
	r.add_child(_stands(s.state, 186.0)); var x := UI.h(8); x.custom_minimum_size.x = 104.0; x.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(x)
	var m: Button; if s.state == "both": m = UI.button("Choose", func(): own = s; go("clash"), true)
	else: m = UI.button("Go", _land.bind(s), true); x.add_child(_named(UI.signed("dots", "More", func(): own = s; go("past"), false, true), s, "more"))
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; x.add_child(_named(m, s, "land")); for q: Control in [t, p, x]: q.mouse_filter = Control.MOUSE_FILTER_PASS
	_mine.put(r, g)
## Where it lies: a sign and its words.
func _stands(state: String, w: float) -> Control:
	var h := UI.h(7); h.custom_minimum_size.x = w; h.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.mouse_filter = Control.MOUSE_FILTER_PASS; if not STATE.has(state) or not safe.on(): return h
	var c := UI.AMBER if state == "both" else UI.GOOD if state == "same" else UI.DIM; h.add_child(UI.mark(SIGN[state], 18.0, c)); h.add_child(_col(STATE[state], 0, 13, UI.AMBER if state == "both" else UI.DIM)); return h
static func _short(d: Dictionary) -> String: return "" if d.is_empty() else "Day %d, rank %d" % [d.days, d.rank] + (", %d players" % d.folk if d.folk > 1 else "")
## The picture in its save, or the star for one that has none yet. They are unpacked one a frame.
var _wait := []; static var _pictures := {}   ## [row, where it goes], and "name when" -> Texture2D or null
func _picture(s: Dictionary, size: Vector2) -> Control:
	var f := Panel.new(); f.custom_minimum_size = size; f.size_flags_vertical = Control.SIZE_SHRINK_CENTER; f.mouse_filter = Control.MOUSE_FILTER_IGNORE; f.add_theme_stylebox_override("panel", UI.box(Color("cfe0ef"), 6, Vector2.ZERO)); var t := TextureRect.new(); t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.texture = load("res://assets/ui/logo_star.webp"); t.modulate.a = 0.35; f.add_child(t); _wait.append([s, t]); return f
func _unpack_one() -> void:
	for q in _wait:
		if not is_instance_valid(q[1]): _wait.erase(q); return
		if not q[1].is_visible_in_tree() or not Rect2(Vector2.ZERO, root.size).intersects(q[1].get_global_rect()): continue
		var s: Dictionary = q[0]; if s.state == "there" and s.get("view", PackedByteArray()).is_empty(): safe.show(s); continue
		_wait.erase(q); var k := "%s %d" % [_tag(s), hash(s.get("view", PackedByteArray()))]
		if not _pictures.has(k):
			var i := Saves.seen(s.get("view", PackedByteArray())); if i: i.generate_mipmaps()
			_pictures[k] = ImageTexture.create_from_image(i) if i else null
		if _pictures[k]: q[1].texture = _pictures[k]; q[1].stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; q[1].modulate.a = 1.0
		return
## How this computer lists the worlds: {sort, opened: when each was last opened, order: the player's own}. By the name of the file, or by the id of one that is only on the account.
static func _kept() -> Dictionary:
	var p = Settings.profile.worlds; if not p is Dictionary: p = {}; Settings.profile.worlds = p
	if not p.get("sort") is int or p.sort < 0 or p.sort >= SORTS.size(): p.sort = PLAYED
	if not p.get("opened") is Dictionary: p.opened = {}
	if not p.get("order") is Array: p.order = []
	return p
static func _tag(s: Dictionary) -> String: return s.name if s.state != "there" else s.id
static func _place(s: Dictionary, order: Array) -> int: return maxi(order.find(_tag(s)), order.find(s.get("id", "")))   # it may have been only there when it got its place
## New ones come first in the player's own order, for they were not there when it was made.
static func sorted(l: Array, k: Dictionary) -> Array:
	var by := func(s: Dictionary) -> Variant:
		match k.sort:
			OPENED: return -int(k.opened.get(s.name, 0)) if s.state != "there" else 0
			CREATED: return -s.born
			NAME: return s.title.to_lower()
			TIME: return -s.time
			MINE: return _place(s, k.order)
		return -s.at
	var r := l.map(func(s): return [by.call(s), s]); r.sort_custom(func(a, b): return (a[0].naturalnocasecmp_to(b[0]) < 0 if k.sort == NAME else a[0] < b[0]) if a[0] != b[0] else a[1].at > b[1].at if a[1].at != b[1].at else a[1].title < b[1].title); return r.map(func(q): return q[1])
## Whoever moves one has an order of their own from then on, beginning with the one that stood there.
func _dropped(moved: bool) -> void:
	if moved: _kept().order = _mine.get_children().map(func(r): return r.get_meta("tag")); _kept().sort = MINE; Settings.save(); _by.select(MINE)
	if _late: _list_worlds.call_deferred()
var _late := false
static func _forget(s: Dictionary) -> void:
	var k := _kept(); if s.state != "there": k.opened.erase(s.name)
	if _place(s, k.order) >= 0: k.order.remove_at(_place(s, k.order))
	Settings.save()
## Something about them has changed. The row under a controller stays the same one, see `_named`.
func _moved() -> void:
	if page == "home" and not _some and safe.used() > 0: go("home", false)
	if page == "continue": _list_worlds()
	if page == "past" and is_instance_valid(_where): own.state = safe.state(own.name) if own.state != "there" else "there"; _tell_where()
var _some := false   ## is there anything to go on with
var _landing := false
## The newest save first, wherever it was made, and then into it.
func _land(s: Dictionary) -> void:
	if _landing or safe.busy != "": return
	_landing = true; note.text = ""; var a: Dictionary = await safe.fetch(s); _landing = false; if not is_inside_tree(): return
	if a.get("code") == "both": own = s; go("clash"); return
	if _safe(a): _host({save = a.name})
func _safe(a: Dictionary) -> bool:
	if not is_inside_tree(): return false
	if a.has("error"): notice(a.error); return false
	return true
## One world: whether it is on the account, and everything one can go back to.
func _past(c: Control) -> void:
	_wait.clear(); _top(c, _cut(own.title), "continue"); _title = own.title; var h := UI.h(18); c.add_child(h); h.add_child(_picture(own, Vector2(320, 180))); var v := UI.v(12); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(v)
	var r := UI.h(8); v.add_child(r); var e := UI.edit(own.title, "Name", func(t): _title = t, 120); e.max_length = 60; e.size_flags_horizontal = Control.SIZE_EXPAND_FILL; e.text_submitted.connect(func(_t): _rename()); r.add_child(e); r.add_child(UI.signed("rename", "Rename", _rename))
	var x := UI.h(8); v.add_child(x); x.add_child(UI.signed("duplicate", "Duplicate", func(): _work(safe.twice.bind(own), func(a): go("continue", false); notice("Duplicated as " + _cut(a.title), "good")))); x.add_child(UI.signed("export", "Export", _export)); x.add_child(UI.signed("delete", "Delete", go.bind("gone")))
	_where = UI.h(8); v.add_child(_where); _tell_where()
	var d: Dictionary = own.get("sum", {}); var f := UI.h(8); c.add_child(f); for q in [["Played", UI.clock(own.time) if own.time >= 0.0 else ""], ["Created", _date(own.born)]] + ([["Day", d.days], ["Rank", d.rank], ["Buildings", Data.fmt(d.built)], ["Raids won", d.won], ["Players", d.folk]] if d else []) + ([["Guide", "%d of %d" % [mini(d.guide, Data.OBJECTIVES.size()), Data.OBJECTIVES.size()]]] if d.get("guide", 0) > 0 else []): var k := UI.v(0); k.size_flags_horizontal = Control.SIZE_EXPAND_FILL; k.add_child(UI.label(str(q[1]), 16)); k.add_child(UI.label(q[0], 13, UI.DIM)); f.add_child(k)
	var tabs := UI.tabs(["Players", "Earlier saves"], _part, func(i): _part = i; go("past", false)); tabs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; c.add_child(tabs); var l := UI.v(4); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.scroll(l, Vector2(780, 232)))
	if _part == 0: _players(l, d); return
	var here: Array = Saves.copies(own.name) if own.state != "there" else []
	var fill := func(more: Array) -> void:
		if not is_instance_valid(l): return
		for k in l.get_children(): l.remove_child(k); k.queue_free()
		var all := here.map(func(s): return [s, "here", _host.bind({save = own.name, copy = s.file})])
		for q: Dictionary in more: var at := _unix(q.get("savedAt")); if not here.any(func(s): return absf(s.time - q.playedSeconds) <= 1.0): all.append([{at = at, time = float(q.playedSeconds)}, "there", _go_back.bind(q)])
		all.sort_custom(func(a, b): return a[0].at > b[0].at); for q in all: l.add_child(_saved("", q[0], UI.button("Go", q[2]), q[1]))
		if all.is_empty(): l.add_child(UI.label("No earlier saves yet", 15, UI.DIM))
	fill.call([]); var got: Array = await safe.versions(own); if page == "past" and not got.is_empty(): fill.call(got.slice(1))
var _part := 0
## Whether it is on the account, and the way there or away from it.
func _tell_where() -> void:
	for k in _where.get_children(): _where.remove_child(k); k.queue_free()
	if not safe.on(): return
	_where.add_child(_stands(own.state, 180.0)); _where.add_child(UI.gap())
	if own.state == "here": _where.add_child(UI.signed("upload", "Upload to account", func(): if _safe(await safe.put(own.name)): own.state = safe.state(own.name); go("past", false)))
	elif own.state != "there": _where.add_child(UI.signed("off", "Remove from account", go.bind("off")))
static func _date(at: int) -> String: var t := Saves.when(at).capitalize(); return "Today" if not " " in t else t.left(t.rfind(" ")) if ":" in t else t
const TABLE := [["Played", 74], ["Last here", 108], ["Built", 54], ["Serpents beaten", 96], ["Raiders slain", 88], ["Deaths", 50], ["Walked", 66]]
func _players(l: VBoxContainer, d: Dictionary) -> void:
	if d.is_empty(): l.add_child(UI.label("What each player did here appears with the next save", 15, UI.DIM)); return
	var line := func(t: Array, tone: Color, size: int) -> void:
		var r := UI.h(10); r.custom_minimum_size.y = 28; r.add_child(_col(t[0], 0, size, tone)); for i in TABLE.size(): r.add_child(_col(t[i + 1], TABLE[i][1], mini(size, 14), UI.DIM, true))
		l.add_child(r)
	line.call(["Player"] + TABLE.map(func(q): return q[0]), UI.DIM, 13)
	for q in d.who: var n: Dictionary = q[3]; var m: float = n.get("walked", 0.0); line.call([q[0], UI.clock(q[1]), Saves.when(q[2]).capitalize() if q[2] > 0 else "", Data.fmt(n.get("built", 0.0)), Data.fmt(n.get("slain", 0.0)), Data.fmt(n.get("felled", 0.0)), Data.fmt(n.get("fell", 0.0)), "%.1f km" % (m / 1000.0) if m >= 1000.0 else "%d m" % m], UI.BONE, 15)
var _title := ""; var _where: HBoxContainer
## One thing after the other, and what went wrong stands below.
func _work(f: Callable, then: Callable) -> void:
	if _landing or safe.busy != "": return
	_landing = true; note.text = ""; var a: Dictionary = await f.call(); _landing = false; if _safe(a): then.call(a)
func _rename() -> void: if Saves.called(_title) != own.title: _work(safe.rename.bind(own, _title), _renamed)
func _renamed(a: Dictionary) -> void:
	for q in safe.rows(): if q.name == a.name and q.state != "there": own = q
	go("past", false)
func _export() -> void: UI.files(root, FileDialog.FILE_MODE_SAVE_FILE, Saves.key(own.title), func(p): _export_to(p[0]))
func _export_to(p: String) -> void: _work(safe.export.bind(own, p), func(_a): notice("Exported", "good"))
func _import() -> void: UI.files(root, FileDialog.FILE_MODE_OPEN_FILES, "", _take_in)
## Also when they are dropped on the window.
func _take_in(paths: PackedStringArray) -> void:
	if page not in ["home", "continue"] or _landing: return
	_landing = true; var bad := ""; var last := ""; for p in paths: var a: Dictionary = await safe.bring_in(p); if a.has("error"): bad = "%s: %s" % [_cut(p.get_file()), a.error]
	else: last = a.title
	_landing = false; if not is_inside_tree(): return
	go("continue", false); notice(bad if bad != "" else "" if last == "" else "Imported as " + _cut(last) if paths.size() == 1 else "%d worlds imported" % paths.size(), "bad" if bad != "" else "good")
func _go_back(v: Dictionary) -> void:
	if _landing or safe.busy != "": return
	_landing = true; var a: Dictionary = await safe.earlier(own, v); _landing = false; if _safe(a): _host({save = a.name, copy = a.copy})
## Two computers have gone on with the same world without each other.
func _clash(c: Control) -> void:
	_top(c, "Which one do you keep playing?", "continue"); c.add_child(UI.wrap(UI.label("%s was played on two computers. Nothing is lost: the one you do not choose is kept under Earlier saves." % _cut(own.title), 15), 620)); c.add_child(UI.gap())
	var t: Dictionary = safe.other(own.name); var from: String = " (%s)" % t.device if t.get("device", "") != "" else ""
	for q in [["This computer", own, true], ["The other one" + from, t, false]]: c.add_child(_saved(q[0], q[1], UI.button("Choose", func(): if _safe(await safe.choose(own.name, q[2])): _host({save = own.name}), true)))
func _top(c: Control, t: String, back := "home") -> void: UI.head(c, t).add_child(UI.button("Back", go.bind(back)))
func _row(t: String, x: Control) -> Control: var r := UI.h(16); r.custom_minimum_size.y = 40; r.add_child(UI.label(t, 15)); r.add_child(UI.gap()); r.add_child(x); return r
## A save with the time it was written and how long had been played by then.
func _saved(t: String, s: Dictionary, x: Control, where := "") -> Control:
	var r := UI.h(14); r.custom_minimum_size.y = 40; if t != "": r.add_child(_col(t, 0))
	r.add_child(_col(Saves.when(s.at).capitalize() if s.at > 0 else "", 120, 14, UI.DIM if t != "" else UI.BONE)); if t == "": r.add_child(_stands(where, 190.0)); r.add_child(UI.gap())
	r.add_child(_col(UI.clock(s.time) + " played" if s.time >= 0.0 else "", 130, 14, UI.DIM, true)); r.add_child(x); return r
func _host(q: Dictionary) -> void:
	Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.save(); Loading.open(get_tree()); Ahead.hurry = true; await get_tree().create_timer(Loading.IN).timeout; q.lock = o.get("lock", ""); var e := Net.host(q, o.open, int(Settings.profile.port), Settings.profile.upnp)
	if e != "": Loading.done(); notice(e)
	elif Net.save_name != "" and not Settings.temp: _kept().opened[Net.save_name] = int(Time.get_unix_time_from_system()); Settings.save()
func _join(a: String) -> void: Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.profile.last_ip = a; Settings.save(); var e := Net.join(a); if e != "": notice(e)
