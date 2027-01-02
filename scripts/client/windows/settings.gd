extends Page
## The settings. Shared by the main menu, which has no hud: it calls `build` and keeps the page itself.
## `host` answers `redo_settings`.

const SettingsScript := preload("res://scripts/client/settings.gd")

## shown as a share of a hundred
const PERCENT := ["scale", "master", "music", "sfx", "voice_vol", "ui", "shake", "post", "pad_zone", "pad_buzz"]

var tab := 0 ## the group that is open


func size() -> Vector2:
	return Vector2(996, 684)


func back() -> String:
	return "done"


func draw(c: Control) -> void:
	hud.scroller = build(c, hud, func(): hud.open("pause"))


func _preset(i: int, host) -> void:
	if i == 0:
		Settings.automatic()
		host.redo_settings()
	elif i < 6:
		Settings.use_preset(i - 1)
		host.redo_settings()


## Shared by the main menu. Every graphics feature is separately adjustable.
func build(c: Control, host, done: Callable) -> ScrollContainer:
	var groups := ["Display", "Lighting", "World", "Game", "Controls", "Sound", "Keys"]
	var head := UI.head(c, "Settings")
	head.add_child(
			UI.tabs(
					groups,
					tab,
					func(i):
						tab = i
						host.redo_settings(),
					13,
					true
			)
	)
	head.add_child(UI.button("Done", done, true))
	if tab < 3:
		var presets := UI.h(14)
		c.add_child(presets)
		presets.add_child(UI.label("Preset", 14, UI.DIM))
		presets.add_child(
				UI.tabs(
						["Automatic"] + Settings.PRESETS + ["Custom"],
						0 if Settings.auto else Settings.preset + 1 if Settings.preset >= 0 else 6,
						_preset.bind(host)
				)
		)
	var list := UI.v(4)
	if groups[tab] == "Keys":
		list.add_child(KeysPage.new())
	for option in Settings.DEFS:
		var info: Array = Settings.DEFS[option]
		if (
				info[1] != groups[tab]
				or option == "discord" and Discord.app_id() == ""
				or option == "pranked" and not Data.RULES.has("pranks")
				or option == "swift" and not SettingsScript.swift_card()
				or option == "update" and not Update.able()
		):
			continue
		var row := UI.h(16)
		row.custom_minimum_size.y = 46
		var words := UI.v(0)
		words.custom_minimum_size.x = 520
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(words)
		words.add_child(UI.label(info[0], 15))
		var help: String = info[6]
		if option == "rt" and not RT.supported():
			help = "Not available: " + RT.why()
		if option == "swift" and Settings.no_swift:
			help = "Not available: the graphics driver did not start with it."
		if help != "":
			words.add_child(UI.label(Pad.say(help), 13, UI.DIM))
		row.add_child(UI.gap())
		match info[2]:
			"bool":
				row.add_child(UI.toggle(Settings.v[option], func(x): Settings.put(option, x)))
			"opt":
				var choice := UI.choice(info[4], Settings.v[option], func(x): Settings.put(option, x))
				choice.disabled = option == "rt" and not RT.supported()
				row.add_child(choice)
			"range":
				row.add_child(
						UI.number(
								Settings.v[option],
								info[4],
								_val.bind(option),
								0.01 if option in PERCENT else 1.0,
								func(x): Settings.put(option, x)
						)
				)
			"mic":
				var devices := AudioServer.get_input_device_list()
				var choice := UI.choice(
						Array(devices) if devices else ["Default"],
						maxi(0, devices.find(Settings.v[option])),
						func(x): Settings.put(option, devices[x] if devices else "Default"),
						320.0
				)
				choice.clip_text = true
				row.add_child(choice)
		list.add_child(row)
		list.add_child(UI.line())
	if groups[tab] == "Sound":
		var row := UI.h(16)
		row.custom_minimum_size.y = 46
		var words := UI.v(0)
		words.add_child(UI.label("Hear yourself", 15))
		words.add_child(UI.label("With headphones. Nobody else hears it.", 13, UI.DIM))
		row.add_child(words)
		row.add_child(UI.gap())
		Voice.mirror = UI.toggle(false, func(_x): pass)
		row.add_child(Voice.mirror)
		list.add_child(row)
	var scroll := UI.scroll(list, Vector2(916, 480))
	c.add_child(scroll)
	return scroll


## The unit goes on the value, so no setting needs a line that only says "Metres".
static func _val(x: float, k: String) -> String:
	if k in PERCENT:
		return "%d %%" % roundi(x * 100)
	return str(int(x)) + (" fps" if k == "target" else ("°" if k == "fov" else " m")) if x >= 20 else "%.2f" % x
