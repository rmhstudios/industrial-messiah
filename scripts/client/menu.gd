extends CanvasLayer
## The first page: a painting that moves, the name of the game and what you can do. No world runs behind it, so it is there at once and
## costs next to nothing. The files of the game come in meanwhile, see Ahead. "Your likeness" stands on a stage of its own, see Booth.

var root := Control.new(); var panel: Control; var note: Label; var o := {open = false, name = "First Expedition", rules = {}}; var lan := PacketPeerUDP.new(); var found := {}; var page := "home"; var hud_tools; var bg: ColorRect
func _ready() -> void:
	layer = 10; root.theme = UI.theme(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); root.resized.connect(_fit); bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var m := ShaderMaterial.new(); m.shader = load("res://shaders/title.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); for q in [["art", "title.jpg"], ["sky_t", "title_sky.jpg"], ["cut_t", "title_cut.png"]]: m.set_shader_parameter(q[0], load("res://assets/ui/" + q[1]))
	bg.material = m; get_viewport().disable_3d = true; root.add_child(bg)
	if Settings.profile.name == "": Settings.profile.name = ["Asher", "Ilyra", "Tahn", "Sefa", "Odrin", "Keziah"].pick_random()
	ip = Settings.profile.last_ip; hud_tools = load("res://scripts/client/hud.gd").new(); lan.bind(Net.LAN_PORT); note = UI.label("", 16, UI.AMBER, "body", 600); note.add_theme_color_override("font_outline_color", UI.INK); note.add_theme_constant_override("outline_size", 8); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.anchor_right = 1.0; note.anchor_top = 0.94; note.anchor_bottom = 1.0; root.add_child(note); Pad.host = self; Pad.mouse(true); me.changed.connect(_someone); safe.changed.connect(_moved); go("news" if Settings.updated() else "home"); Sfx.music("title")
func _exit_tree() -> void: lan.close(); hud_tools.free()
func notice(t: String) -> void: note.text = t
func redo_settings() -> void: go("settings", false)
var row: VBoxContainer; var emblem: Control; var star: TextureRect   ## the first page: words below the name, all on one middle line. The star turns
func _process(_d: float) -> void:
	var way: String = Net.way_in(); if way != "": note.text = way
	_newer(); _gate(_d)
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
## Where Back leads, when that is not the first page.
const UP := {past = "continue", clash = "continue", off = "past", address = "worlds", found = "worlds", own = "worlds", knock = "worlds", stored = "own", drop = "own"}
func pad_back() -> void: if page != "home": go(UP.get(page, "home"))
func go(p: String, anim := true) -> void:
	page = p; _news = false; if panel: panel.queue_free()
	if glass: glass.queue_free(); glass = null
	if booth: booth.queue_free(); booth = null; get_viewport().disable_3d = true; create_tween().tween_property(bg, "modulate:a", 1.0, 0.3)
	note.text = ""; var c := UI.v(12 if p != "new" else 9); _shelf = null
	if p == "home":
		panel = Control.new(); panel.set_anchors_preset(Control.PRESET_FULL_RECT); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(panel); emblem = Control.new(); emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(emblem)
		star = _paint("logo_star.webp", Rect2(-300, -300, 600, 600)); star.pivot_offset = Vector2(300, 300); _paint("logo_words.webp", Rect2(-340, -128, 680, 260))
		row = UI.v(0); row.alignment = BoxContainer.ALIGNMENT_CENTER; panel.add_child(row); _some = not Saves.list().is_empty() or safe.used() > 0; var small := UI.h(6); small.alignment = BoxContainer.ALIGNMENT_CENTER
		if _some: row.add_child(_word("Continue", func(): go("continue"); safe.look(), 42))
		for q in [["New expedition", "new"], ["Worlds", "worlds"], ["Your likeness", "likeness"]]: row.add_child(_word(q[0], go.bind(q[1])))
		for q in [["What's new", go.bind("news")], ["Settings", go.bind("settings")], ["Credits", go.bind("credits")], ["Quit", func(): Net.stop(); get_tree().quit()]]: small.add_child(_word(q[0], q[1], 26))
		var air := Control.new(); air.custom_minimum_size.y = 14; row.add_child(air); row.add_child(small)
		var line := UI.h(0); line.alignment = BoxContainer.ALIGNMENT_CENTER; line.custom_minimum_size.y = 26 * 1.52; row.add_child(line); later = _word("", _take, 26); later.visible = false; line.add_child(later); _newer()   # its line is always kept free: would the others move, somebody who is about to click on Settings would start the game anew
	else:
		var g := UI.frame(); panel = g; g.add_child(c); var sz := Vector2(632, 444)
		match p:
			"new":
				_top(c, "New expedition"); c.add_child(_row("Name", UI.edit(o.name, "", func(t): o.name = t.validate_filename(), 300))); c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300)))
				for k in Data.RULES: var r := UI.h(16); r.custom_minimum_size.y = 43; r.add_child(UI.rule(k, 15)); r.add_child(UI.gap()); r.add_child(UI.toggle(o.rules.get(k, true), func(x): o.rules[k] = x)); c.add_child(r); sz.y += 53.0
				c.add_child(UI.gap()); var land := UI.button("Land", func(): _host({name = o.name if o.name != "" else "Expedition", rules = o.rules}), true, 17); c.add_child(land); panel.set_meta("first", land)
			"continue": sz = Vector2(820, 520); _own_worlds(c)
			"past": sz = Vector2(700, 520); _past(c)
			"clash": sz = Vector2(700, 300); _clash(c)
			"off":
				sz.y = 220.0; _top(c, "Take it off your account?", "past"); c.add_child(UI.wrap(UI.label("%s stays on this computer. All of its saves on your account go." % _cut(own.name), 15), 552)); c.add_child(UI.gap())
				var l := UI.h(12); c.add_child(l); l.add_child(UI.gap()); l.add_child(UI.button("Take it off", func(): if _safe(await safe.take_off(own)): own.state = "here"; go("continue", false), true, 16))
			"worlds": sz = Vector2(760, 664) if me.state == "in" else Vector2(632, 520); _worlds(c)
			"address": _top(c, "By address", "worlds"); _address(c, true)
			"found": _found(c)
			"own": sz.y = 470.0; _own(c)
			"stored": sz = Vector2(700, 480); _top(c, "Earlier saves", "own"); _shelf = UI.v(6); _shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.scroll(_shelf, Vector2(620, 360))); _fetch()
			"drop":
				sz.y = 220.0; _top(c, "Delete %s?" % _cut(pick.get("name", "")), "own"); c.add_child(UI.wrap(UI.label("All of its saves go with it, for everybody.", 15), 552)); c.add_child(UI.gap()); var l := UI.h(12); c.add_child(l); l.add_child(UI.button("Keep a copy first", _copy, false, 16)); l.add_child(UI.gap()); l.add_child(UI.button("Delete", _drop, true, 16))
			"knock":
				sz.y = 236.0; _top(c, "Password", "worlds"); var e := _secret("", func(t): secret = t); secret = ""; var on := func() -> void: _enter(asked.merged({password = secret}, true))
				e.placeholder_text = ""; e.set_meta("done", on); e.text_submitted.connect(func(_t): on.call())
				c.add_child(_row(_cut(asked.get("name", asked.get("code", ""))), e)); c.add_child(UI.gap()); c.add_child(UI.button("Join", on, true, 17)); panel.set_meta("first", e)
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
# ---------------------------------------------------------------- worlds that live on the site, and the way to one without it
var me: Object = Account; var there: Object = Online; var safe: Object = Cloud   ## a test puts somebody else here
var tab := 0; var ask := ""; var code := ""; var ip := ""; var secret := ""; var made := {}   ## which list, what is searched and typed. made: the world that is being founded
var pick := {}; var asked := {}                  ## the world whose page is open. What we want to go into, while the password is asked for
var _shelf: VBoxContainer; var _got := {}; var _next := ""; var _turn := 0; var _again := 0.0; var _was := ""   ## the rows on the page. What the site said last, by tab

## Signed in, signed out or on the way there.
func _someone() -> void:
	if page == "continue": go("continue", false); note.text = me.error; return
	if page not in ["worlds", "address", "found", "own", "stored", "drop", "knock"]: return
	if me.state != "in": _got = {}
	go("worlds", false); note.text = me.error
## What is under way is said below, and what stands in the list does not grow old.
func _gate(dt: float) -> void:
	var way: String = there.busy if there.busy != "" else safe.busy
	if way != "": note.text = way; _was = way
	elif _was != "":
		if note.text == _was: note.text = ""
		_was = ""
	if page != "worlds" or me.state != "in" or there.busy != "": return
	_again -= dt; if _again <= 0.0 and not Pad.typing(): _fetch()
func _worlds(c: Control) -> void:
	var h: HBoxContainer = hud_tools.head(c, "Worlds")
	if me.state == "in": h.add_child(UI.tabs(["Yours", "Everybody's"], tab, func(i): tab = i; go("worlds", false)))
	h.add_child(UI.button("Back", go.bind("home")))
	if me.state != "in":
		if me.state == "asking": var r := UI.h(14); r.custom_minimum_size.y = 40; r.add_child(UI.label("Go on in your browser", 16)); r.add_child(UI.gap()); r.add_child(UI.button("Cancel", func(): me.cancel())); c.add_child(r)
		else: var b := UI.button("Sign in with RMH Studios", func(): note.text = ""; me.sign_in(), true, 17); c.add_child(b); panel.set_meta("first", b)
		c.add_child(UI.gap()); c.add_child(UI.label("Or without an account", 14, UI.DIM)); _address(c, false); return
	var e := UI.edit(code, "Code or link", func(t): code = t, 300); e.set_meta("done", _by_code); e.text_submitted.connect(func(_t): _by_code()); panel.set_meta("first", e); var q := UI.h(10); q.add_child(e); q.add_child(UI.button("Join", _by_code)); q.add_child(UI.gap()); c.add_child(q)
	if tab == 1: var f := UI.edit(ask, "Search", func(t): ask = t; _next = ""; _again = 0.4, 200); q.add_child(f)
	_shelf = UI.v(6); _shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.scroll(_shelf, Vector2(680, 430))); _fill_shelf(); _again = 0.0
	var l := UI.h(10); c.add_child(l); var n := UI.button("New world", func(): made = {name = o.name, visibility = "unlisted", password = "", save = ""}; go("found"), true, 16); l.add_child(n); l.add_child(UI.button("By address", go.bind("address"))); l.add_child(UI.gap()); l.add_child(_clip(me.user.get("name", ""), 160, 14, UI.DIM)); l.add_child(UI.button("Sign out", func(): me.sign_out()))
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
	var r := UI.h(12); r.custom_minimum_size.y = 42; r.add_child(_clip(w.name, 230)); if w.get("locked"): r.add_child(UI.Lock.make())
	if not w.get("mine"): r.add_child(_clip(w.owner.name, 130, 14, UI.DIM))
	r.add_child(UI.gap()); r.add_child(UI.label("%d of %d" % [w.players, w.maxPlayers] if w.get("running") else _when(w.get("lastPlayedAt")), 14, UI.GOOD if w.get("running") else UI.DIM))
	if w.get("mine"): r.add_child(_named(UI.button("Change", func(): _open(w)), w, "change"))
	elif w.get("member") and tab == 0: r.add_child(_named(UI.button("Forget", func(): _did(await there.forget(w.id), "worlds")), w, "forget"))
	r.add_child(_named(UI.button("Join", func(): _enter({id = w.id, name = w.name}), true), w, "join")); return r
## So that a controller finds the same button again when the list has been filled anew.
func _named(b: Button, w: Dictionary, k: String) -> Button: b.set_meta("what", "%s %s" % [k, w.get("id", w.get("name", ""))]); return b
static func _unix(t: Variant) -> int: return int(Time.get_unix_time_from_datetime_string(t.left(19))) if t is String and t.length() >= 19 else 0
static func _when(t: Variant) -> String: var u := _unix(t); return Saves.when(u).capitalize() if u > 0 else ""
func _by_code() -> void:
	var c: String = there.code_in(code); if c == "": notice("There is no code in that"); return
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
	_top(c, "New world", "worlds"); c.add_child(_row("Name", UI.edit(made.name, "", func(t): made.name = t, 300))); c.add_child(_row("Open to", UI.tabs(["Whoever has the code", "Everybody"], int(made.visibility == "public"), func(i): made.visibility = ["unlisted", "public"][i]; go("found", false)))); c.add_child(_row("Password", _secret(made.password, func(t): made.password = t)))
	var saves := Saves.list().map(func(s): return s.name); if saves: c.add_child(_row("Begin with", UI.choice(["A new garden"] + saves.map(_cut), saves.find(made.save) + 1, func(i): made.save = saves[i - 1] if i > 0 else "", 300)))
	c.add_child(UI.gap()); var b := UI.button("Land", _create, true, 17); c.add_child(b); panel.set_meta("first", b)
func _create() -> void:
	if there.busy != "": return
	var a: Dictionary = await there.create(made.name.strip_edges() if made.name.strip_edges() != "" else "Expedition", made.visibility, made.password, made.save); if _did(a): tab = 0; _enter({id = a.world.id, name = a.world.name})
func _open(w: Dictionary) -> void: pick = w; made = {name = w.name, password = ""}; go("own")
## What only the owner of a world can do.
func _own(c: Control) -> void:
	_top(c, _cut(pick.name), "worlds"); var k := UI.h(10); k.add_child(UI.label(pick.get("code", ""), 20, UI.BONE, "body", 600)); k.add_child(UI.button("Copy link", func(): DisplayServer.clipboard_set(there.link(pick.code)); notice("Link copied"), true)); k.add_child(UI.button("New code", func(): if _did(await there.change(pick.id, {newCode = true}), "own"): notice("The old code and its links are dead"))); c.add_child(_row("Code", k))
	c.add_child(_row("Open to", UI.tabs(["Whoever has the code", "Everybody"], int(pick.visibility == "public"), func(i): _did(await there.change(pick.id, {visibility = ["unlisted", "public"][i]}), "own"))))
	c.add_child(_row("Name", UI.edit(made.name, "", func(t): made.name = t, 300))); var e := _secret(made.password, func(t): made.password = t); var p := UI.h(10); if pick.get("locked"): e.placeholder_text = "Unchanged"; e.custom_minimum_size.x = 190; p.add_child(UI.button("Take away", func(): _did(await there.change(pick.id, {password = null}), "own")))
	p.add_child(e); c.add_child(_row("Password", p)); var b := UI.button("Save", _keep, true); var s := UI.h(10); s.add_child(UI.gap()); s.add_child(b); c.add_child(s); c.add_child(UI.gap())
	var l := UI.h(10); c.add_child(l); l.add_child(UI.button("Earlier saves", go.bind("stored"))); l.add_child(UI.button("Keep a copy", _copy)); l.add_child(UI.gap()); l.add_child(UI.button("Delete", go.bind("drop")))
func _keep() -> void:
	var f := {}; var n: String = made.name.strip_edges(); if n != "" and n != pick.name: f.name = n
	if made.password != "": f.password = made.password
	if f and _did(await there.change(pick.id, f)): made.password = ""; go("own", false); notice("Saved")
func _copy() -> void:
	var a: Dictionary = await there.keep_copy(pick.id); if _did(a): notice("It lies under Continue as " + _cut(a.get("name", pick.name)))
func _drop() -> void: if _did(await there.remove(pick.id), "worlds"): notice("Deleted")
func _stored(l: Array) -> void:
	for k in _shelf.get_children(): _shelf.remove_child(k); k.queue_free()
	for s: Dictionary in l:
		var r := UI.h(14); r.custom_minimum_size.y = 40; r.add_child(UI.label(_when(s.createdAt), 15)); r.add_child(_clip(s.get("by", ""), 130, 14, UI.DIM)); r.add_child(UI.gap()); r.add_child(UI.label(UI.clock(s.playedSeconds) + " played", 14, UI.DIM))
		r.add_child(UI.button("Go back to it", func(): if _did(await there.restore(pick.id, s.id), "own"): notice("It is there when you land"))); _shelf.add_child(r)
## Somebody else's computer or a server, with nothing between.
func _address(c: Control, all: bool) -> void:
	c.add_child(_row("Your name", UI.edit(Settings.profile.name, "", func(t): Settings.profile.name = t, 300))); c.add_child(_row("Address", UI.edit(ip, "192.168.1.20 or host.example:24545", func(t): ip = t, 300))); c.add_child(_row("Password", _secret(Net.key, func(t): Net.key = t))); c.add_child(UI.button("Connect", func(): _join(ip), all, 17 if all else 15)); c.add_child(UI.caps("On your network", 14)); if found.is_empty(): c.add_child(UI.label("Listening for hosts", 14, UI.DIM))
	for k in found: c.add_child(_row("%s   %d aboard" % [_cut(found[k][1]), int(found[k][2])], UI.button("Join", func(): _join(k), true)))
func _secret(t: String, f: Callable) -> LineEdit: var e := UI.edit(t, "None", f, 300); e.secret = true; e.max_length = 60; return e
# ---------------------------------------------------------------- your own worlds, here and on your account
var own := {}   ## the row of `Cloud.rows` whose page is open
const STATE := {here = "Only on this computer", there = "On your account", same = "On your account", up = "Going to your account", down = "Newer on your account", both = "Played on two computers"}
func _own_worlds(c: Control) -> void:
	var h: HBoxContainer = hud_tools.head(c, "Continue"); if safe.on() and safe.known: h.add_child(UI.label("%d of %d on your account" % [safe.used(), safe.most], 14, UI.DIM))
	h.add_child(UI.button("Back", go.bind("home"))); var l := UI.v(6); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.scroll(l, Vector2(740, 330 if me.state != "in" else 390)))
	for s: Dictionary in safe.rows():
		var r := UI.h(8); if s.state == "both": r.add_child(_named(UI.button("Choose", func(): own = s; go("clash"), true), s, "land"))
		else: r.add_child(_named(UI.button("More", func(): own = s; go("past")), s, "more")); r.add_child(_named(UI.button("Land", _land.bind(s), true), s, "land"))
		l.add_child(_saved(s.name, s, r, STATE.get(s.state, "")))
	if l.get_child_count() == 0: l.add_child(UI.label("No world yet", 15, UI.DIM))
	if me.state == "in": return
	var f := UI.h(14); f.custom_minimum_size.y = 40; c.add_child(f); f.add_child(UI.label("Go on in your browser" if me.state == "asking" else "Signed in, you can go on with them on any computer", 14, UI.DIM)); f.add_child(UI.gap())
	f.add_child(UI.button("Cancel", func(): me.cancel()) if me.state == "asking" else UI.button("Sign in with RMH Studios", func(): note.text = ""; me.sign_in()))
## Something about them has changed. The row under a controller stays the same one, see `_named`.
func _moved() -> void:
	if page == "home" and not _some and safe.used() > 0: go("home", false)
	if page == "continue" and safe.busy == "" and not _landing: var t := note.text; go("continue", false); note.text = t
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
	_top(c, _cut(own.name), "continue"); if safe.on():
		var on: bool = own.state != "here"; var r := UI.h(10); r.add_child(UI.label(STATE.get(own.state, ""), 14, UI.DIM)); r.add_child(UI.gap())
		r.add_child(UI.button("Take it off", go.bind("off")) if on else UI.button("Put it on your account", func(): if _safe(await safe.put(own.name)): own.state = safe.state(own.name); go("past", false), true)); c.add_child(r)
	c.add_child(UI.label("Earlier saves", 15)); var l := UI.v(6); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.add_child(UI.scroll(l, Vector2(620, 310))); var here: Array = Saves.copies(own.name) if own.state != "there" else []
	var fill := func(more: Array) -> void:
		if not is_instance_valid(l): return
		for k in l.get_children(): l.remove_child(k); k.queue_free()
		var all := here.map(func(s): return [s, "", _host.bind({save = own.name, copy = s.file})])
		for v: Dictionary in more: var at := _unix(v.get("savedAt")); if not here.any(func(s): return absf(s.time - v.playedSeconds) <= 1.0): all.append([{at = at, time = float(v.playedSeconds)}, "On your account", _go_back.bind(v)])
		all.sort_custom(func(a, b): return a[0].at > b[0].at); for q in all: l.add_child(_saved("", q[0], UI.button("Land", q[2]), q[1]))
	fill.call([]); var got: Array = await safe.versions(own); if page == "past" and not got.is_empty(): fill.call(got.slice(1))
func _go_back(v: Dictionary) -> void:
	if _landing or safe.busy != "": return
	_landing = true; var a: Dictionary = await safe.earlier(own, v); _landing = false; if _safe(a): _host({save = a.name, copy = a.copy})
## Two computers have gone on with the same world without each other.
func _clash(c: Control) -> void:
	_top(c, _cut(own.name), "continue"); c.add_child(UI.wrap(UI.label("It was played on two computers. Go on with one of them, the other one stays under More.", 15), 620)); c.add_child(UI.gap())
	var t: Dictionary = safe.other(own.name); var from: String = " (%s)" % t.device if t.get("device", "") != "" else ""
	for q in [["This computer", own, true], ["The other one" + from, t, false]]: c.add_child(_saved(q[0], q[1], UI.button("Go on", func(): if _safe(await safe.choose(own.name, q[2])): _host({save = own.name}), true)))
func _top(c: Control, t: String, back := "home") -> void: hud_tools.head(c, t).add_child(UI.button("Back", go.bind(back)))
func _row(t: String, x: Control) -> Control: var r := UI.h(16); r.custom_minimum_size.y = 40; r.add_child(UI.label(t, 15)); r.add_child(UI.gap()); r.add_child(x); return r
## A save with the time it was written and how long had been played by then.
func _saved(t: String, s: Dictionary, x: Control, how := "") -> Control:
	var r := UI.h(14); r.custom_minimum_size.y = 40; if t != "": var n := UI.label(t, 15); n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; n.custom_minimum_size.x = 190; r.add_child(n)
	r.add_child(UI.label(Saves.when(s.at).capitalize() if s.at > 0 else "", 14, UI.DIM)); r.add_child(UI.gap()); if how != "": r.add_child(UI.label(how, 13, UI.AMBER if how == STATE.both else UI.DIM))
	if s.time >= 0.0: r.add_child(UI.label(UI.clock(s.time) + " played", 14, UI.DIM))
	r.add_child(x); return r
func _host(q: Dictionary) -> void: Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.save(); Loading.open(get_tree()); Ahead.hurry = true; await get_tree().create_timer(Loading.IN).timeout; q.lock = o.get("lock", ""); var e := Net.host(q, o.open, int(Settings.profile.port), Settings.profile.upnp); if e != "": Loading.done(); notice(e)
func _join(a: String) -> void: Net.my_name = Settings.profile.name; Net.who = Settings.me(); Settings.profile.last_ip = a; Settings.save(); var e := Net.join(a); if e != "": notice(e)
