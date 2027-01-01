extends Page
## The settings. Shared by the main menu, which has no hud: it calls `build` and keeps the page itself.
## `host` answers `redo_settings`.

const SettingsScript := preload("res://scripts/client/settings.gd")

var tab := 0   ## the group that is open

func size() -> Vector2: return Vector2(996, 684)
func back() -> String: return "done"
func draw(c: Control) -> void: hud.scroller = build(c, hud, func(): hud.open("pause"))

func _preset(i: int, host) -> void:
	if i == 0: Settings.automatic(); host.redo_settings()
	elif i < 6: Settings.use_preset(i - 1); host.redo_settings()
## Shared by the main menu. Every graphics feature is separately adjustable.
func build(c: Control, host, done: Callable) -> ScrollContainer:
	var groups := ["Display", "Lighting", "World", "Game", "Controls", "Sound", "Keys"]; var r := UI.head(c, "Settings"); r.add_child(UI.tabs(groups, tab, func(i): tab = i; host.redo_settings(), 13, true)); r.add_child(UI.button("Done", done, true))
	if tab < 3: var p := UI.h(14); c.add_child(p); p.add_child(UI.label("Preset", 14, UI.DIM)); p.add_child(UI.tabs(["Automatic"] + Settings.PRESETS + ["Custom"], 0 if Settings.auto else Settings.preset + 1 if Settings.preset >= 0 else 6, _preset.bind(host)))
	var v := UI.v(4)
	if groups[tab] == "Keys": v.add_child(KeysPage.new())
	for k in Settings.DEFS:
		var d: Array = Settings.DEFS[k]; if d[1] != groups[tab] or k == "discord" and Discord.app_id() == "" or k == "pranked" and not Data.RULES.has("pranks") or k == "swift" and not SettingsScript.swift_card() or k == "update" and not Update.able(): continue
		var row := UI.h(16); row.custom_minimum_size.y = 46; var t := UI.v(0); t.custom_minimum_size.x = 520; t.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_child(t); t.add_child(UI.label(d[0], 15)); var help: String = d[6]; if k == "rt" and not RT.supported(): help = "Not available: " + RT.why()
		if k == "swift" and Settings.no_swift: help = "Not available: the graphics driver did not start with it."
		if help != "": t.add_child(UI.label(Pad.say(help), 13, UI.DIM))
		row.add_child(UI.gap())
		match d[2]:
			"bool": row.add_child(UI.toggle(Settings.v[k], func(x): Settings.put(k, x)))
			"opt": var o := UI.choice(d[4], Settings.v[k], func(x): Settings.put(k, x)); o.disabled = k == "rt" and not RT.supported(); row.add_child(o)
			"range": row.add_child(UI.number(Settings.v[k], d[4], _val.bind(k), 0.01 if k in PERCENT else 1.0, func(x): Settings.put(k, x)))
			"mic": var l := AudioServer.get_input_device_list(); var o := UI.choice(Array(l) if l else ["Default"], maxi(0, l.find(Settings.v[k])), func(x): Settings.put(k, l[x] if l else "Default"), 320.0); o.clip_text = true; row.add_child(o)
		v.add_child(row); v.add_child(UI.line())
	if groups[tab] == "Sound": var row := UI.h(16); row.custom_minimum_size.y = 46; var t := UI.v(0); t.add_child(UI.label("Hear yourself", 15)); t.add_child(UI.label("With headphones. Nobody else hears it.", 13, UI.DIM)); row.add_child(t); row.add_child(UI.gap()); Voice.mirror = UI.toggle(false, func(_x): pass); row.add_child(Voice.mirror); v.add_child(row)
	var scroll := UI.scroll(v, Vector2(916, 480)); c.add_child(scroll); return scroll
## The unit goes on the value, so no setting needs a line that only says "Metres".
const PERCENT := ["scale", "master", "music", "sfx", "voice_vol", "ui", "shake", "post", "pad_zone", "pad_buzz"]
static func _val(x: float, k: String) -> String:
	if k in PERCENT: return "%d %%" % roundi(x * 100)
	return str(int(x)) + (" fps" if k == "target" else ("°" if k == "fov" else " m")) if x >= 20 else "%.2f" % x
