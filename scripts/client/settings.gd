extends Node
## Player options with presets, saved to user://settings.cfg. Every expensive feature has its own switch.
## Views listen to `changed` and read values with Settings.v.<key>.

signal changed
signal sound   ## only volumes changed, or whether anybody is looking
signal labels   ## other names for controller buttons, or other keys
signal fair   ## in or out of pranks
signal hues   ## other colours, or patterns on or off, see Hues
const PATH := "user://settings.cfg"
const HUES := "res://scripts/client/hues.gd"; const BINDS := "res://scripts/client/keys.gd"   ## by their paths: they need Pad, which is not there yet when this is read by itself
const PRESETS := ["Potato", "Low", "Medium", "High", "Ultra"]
enum Paint {OFF, SCREEN, WORLD}   ## values of `dabs`
## key: [label, group, kind, default, options or range, preset values, help]
const DEFS := {
	upscaler = ["Upscaling", "Display", "opt", 1, ["Bilinear", "FSR 1", "FSR 2.2", "MetalFX Spatial", "MetalFX Temporal"], [1, 1, 1, 1, 0], "FSR 2.2 and MetalFX Temporal make thin lines shimmer. MetalFX needs a Mac."],
	scale = ["Render scale", "Display", "range", 0.77, [0.33, 1.5, 0.01], [0.5, 0.6, 0.67, 0.77, 1.0], "Resolution of the 3D world before upscaling. Lower is faster."],
	dynres = ["Dynamic resolution", "Display", "bool", false, [], [true, true, false, false, false], "Lowers render scale to hold the target frame rate. Always on with the automatic preset."],
	target = ["Target frame rate", "Display", "range", 60, [30, 240, 1], [60, 60, 60, 60, 60], "Only for dynamic resolution."],
	gen = ["Frame generation", "Display", "opt", 0, ["Off", "2x", "3x", "4x"], [], "More pictures from the same graphics card. Pauses while they cannot come evenly, mostly on fast screens."],
	swift = ["Low latency", "Display", "bool", false, [], [], "Pictures follow your hand sooner. Changes with the next start, and rests while frame generation is on."],
	fps = ["Frame rate limit", "Display", "opt", 0, ["Unlimited", "30", "60", "90", "120", "144", "240"], [], ""],
	vsync = ["V-Sync", "Display", "opt", 1, ["Off", "On", "Adaptive", "Mailbox"], [], ""],
	window = ["Window", "Display", "opt", 0, ["Windowed", "Borderless", "Exclusive fullscreen"], [], ""],
	aa = ["Edge smoothing", "Display", "opt", 2, ["Off", "FXAA", "SMAA", "TAA", "MSAA 2x", "MSAA 4x"], [0, 1, 2, 2, 2], "Leave off with FSR 2.2, which already does it. TAA makes thin lines shimmer."],
	bg = ["Limit to 15 fps in background", "Display", "bool", true, [], [], ""],
	shadow = ["Shadow quality", "Lighting", "opt", 3, ["Off", "Low", "Medium", "High", "Ultra"], [0, 1, 2, 3, 4], ""],
	shadow_dist = ["Shadow distance", "Lighting", "range", 260, [40, 600, 1], [60, 90, 160, 260, 420], ""],
	gi = ["Bounce light", "Lighting", "opt", 1, ["Off", "Screen space", "SDFGI"], [0, 0, 0, 1, 2], "SDFGI looks best and costs the most."],
	ao = ["Ambient occlusion", "Lighting", "bool", true, [], [false, false, true, true, true], "Contact shadows in corners."],
	ssr = ["Screen reflections", "Lighting", "bool", false, [], [false, false, false, false, true], ""],
	glow = ["Glow", "Lighting", "bool", true, [], [false, true, true, true, true], ""],
	fog = ["Volumetric haze", "Lighting", "bool", false, [], [false, false, false, true, true], "Light shafts through dust and storms."],
	rt = ["Hardware ray tracing", "Lighting", "opt", 0, ["Off", "Shadows", "Shadows + ambient", "Full (reflections)"], [0, 0, 0, 0, 0], ""],
	rays = ["Rays per pixel", "Lighting", "opt", 0, ["Half", "Full"], [0, 0, 0, 0, 1], "Only for ray tracing. Half looks the same when standing still."],
	view = ["View distance", "World", "range", 1600, [400, 2600, 1], [700, 1000, 1400, 1800, 2600], ""],
	terrain = ["Terrain detail", "World", "range", 1.0, [0.3, 2.5, 0.01], [0.4, 0.7, 1.0, 1.3, 2.0], ""],
	lod = ["Model detail", "World", "range", 1.0, [0.2, 3.0, 0.01], [0.3, 0.6, 1.0, 1.3, 2.0], ""],
	tex = ["Texture detail", "World", "opt", 1, ["Half", "Full"], [0, 1, 1, 1, 1], "Full uses 55 MB more graphics memory. Changes with the next start."],
	sand = ["Living ground", "World", "opt", 2, ["Off", "Low", "High"], [0, 1, 2, 2, 2], "Footprints, tracks and serpent wakes."],
	scatter = ["Plants and leaves", "World", "range", 1.0, [0.0, 1.0, 0.01], [0.0, 0.5, 0.8, 1.0, 1.0], ""],
	meadow = ["Grass distance", "World", "range", 1.0, [0.5, 3.0, 0.01], [0.6, 0.8, 1.0, 1.4, 2.2], "The graphics card plants it, so a strong one can show much more."],
	particles = ["Dust density", "World", "range", 1.0, [0.0, 2.0, 0.01], [0.2, 0.5, 0.8, 1.0, 1.5], ""],
	pilgrims = ["Pilgrims", "World", "opt", 3, ["0", "60", "120", "240"], [1, 1, 2, 3, 3], ""],
	soft = ["Soft particles", "World", "bool", true, [], [false, false, true, true, true], "Dust fades where it touches the ground."],
	belts = ["Goods distance", "World", "range", 220, [40, 600, 1], [70, 120, 180, 260, 450], ""],
	builds = ["Small building distance", "World", "range", 500, [100, 1500, 1], [220, 350, 500, 800, 1500], "Streams, partings of waters and walls."],
	crowd = ["People distance", "World", "range", 200, [40, 500, 1], [70, 110, 160, 220, 400], ""],
	post = ["Painting", "World", "range", 1.0, [0.0, 1.0, 0.01], [1.0, 1.0, 1.0, 1.0, 1.0], "Colours and lines of a painting. 0 leaves the bare picture."],
	dabs = ["Paint texture", "World", "opt", Paint.OFF, ["Off", "Screen", "World"], [Paint.OFF, Paint.OFF, Paint.OFF, Paint.OFF, Paint.OFF], "Brush strokes over everything. Screen paints the whole picture, World the things themselves."],
	wiggle = ["Wiggling outlines", "World", "bool", false, [], [], "Lines are drawn anew 8 times a second. Only on what is near, so nothing far away flashes."],
	fine = ["Fine brush strokes", "World", "bool", true, [], [false, false, true, true, true], "Only for paint texture on the screen."],
	fov = ["Field of view", "Game", "range", 70, [55, 110, 1], [], ""],
	guide = ["Guide", "Game", "bool", true, [], [], "Next step, its marker, and a short word when a new gauge appears."],
	hud = ["On screen", "Game", "opt", 0, ["What matters", "Everything"], [], ""],
	eyes = ["First person on foot", "Game", "bool", true, [], [], ""],
	cab = ["First person in vehicles", "Game", "bool", true, [], [], ""],
	seen = ["Always see yourself in third person", "Game", "bool", false, [], [], "The camera comes closer when something is between you and it. Off: it stays back."],
	compass_turn = ["Compass turns with you", "Game", "bool", true, [], [], ""],
	map_turn = ["Map turns with you", "Game", "bool", false, [], [], ""],
	sens = ["Mouse sensitivity", "Controls", "range", 1.0, [0.1, 4.0, 0.01], [], ""],
	sens_y = ["Mouse, up and down", "Controls", "range", 1.0, [0.1, 4.0, 0.01], [], ""],
	invert = ["Invert look", "Controls", "bool", false, [], [], ""],
	run_press = ["Run", "Controls", "opt", 0, ["Hold", "Press"], [], "Press: until you stop or press it again."],
	kneel_press = ["Kneel", "Controls", "opt", 0, ["Hold", "Press"], [], ""],
	dig_press = ["Dig", "Controls", "opt", 0, ["Hold", "Press"], [], "Press: until you press again, walk off or are hit."],
	guard_press = ["Guard", "Controls", "opt", 0, ["Hold", "Press"], [], "Press: until you press again, strike, dash or put the blade away."],
	pad_sens = ["Stick sensitivity", "Controls", "range", 1.0, [0.2, 3.0, 0.01], [], ""],
	pad_sens_y = ["Stick, up and down", "Controls", "range", 1.0, [0.2, 3.0, 0.01], [], ""],
	pad_invert = ["Invert stick look", "Controls", "bool", false, [], [], ""],
	pad_zone = ["Stick dead zone", "Controls", "range", 0.15, [0.05, 0.5, 0.01], [], "Raise it if the view drifts by itself."],
	pad_buzz = ["Vibration", "Controls", "range", 1.0, [0.0, 1.0, 0.01], [], ""],
	pad_face = ["Button labels", "Controls", "opt", 0, ["Automatic", "Xbox", "PlayStation"], [], ""],
	pranked = ["Pranks", "Game", "bool", true, [], [], "Friends may carry you, throw you and worse. Off: nobody can, and you cannot either."],
	scenes = ["Entrance scenes", "Game", "bool", true, [], [], ""],
	blades = ["Blades", "Game", "bool", false, [], [], "Friends may fight you, and you them."],
	discord = ["Discord status", "Game", "bool", true, [], [], ""],
	update = ["Automatic updates", "Game", "bool", true, [], [], "50 to 450 MB each. A new version takes over with the next start."],
	crashes = ["Send crash reports", "Game", "bool", false, [], [], "The error, your system and graphics card go to RMH Studios. No names, no account."],
	statistics = ["Send play statistics", "Game", "bool", false, [], [], "How long you played, how smoothly, and the steps of the guide go to RMH Studios. No names, no account."],
	shake = ["Camera shake", "Game", "range", 1.0, [0.0, 1.0, 0.01], [], ""],
	tempo = ["Slow blows", "Game", "bool", true, [], [], "Time slows for a moment when a sword lands."],
	drawn = ["Drawn movement", "Game", "bool", false, [], [], "Poses change 12 times a second, like in a painted film. Off: as often as the picture."],   # called `twos` and on up to 0.6.1: people took it for a low frame rate. Under a new name it is off for everybody once
	ui = ["Interface size", "Game", "range", 1.0, [0.7, 1.6, 0.01], [], ""],
	hues = ["Colours", "Game", "opt", 0, ["Usual", "Red-blind", "Green-blind", "Blue-blind"], [], ""],
	signs = ["Patterns", "Game", "bool", false, [], [], "On house cloth, signal lamps, the maps and what cannot be built, so that colour never speaks alone."],
	stats = ["Show performance", "Game", "bool", false, [], [], ""],
	console = ["Developer console", "Game", "bool", true, [], [], "The key left of 1 opens it."],
	master = ["Master volume", "Sound", "range", 0.8, [0.0, 1.0, 0.01], [], ""],
	music = ["Music", "Sound", "range", 0.6, [0.0, 1.0, 0.01], [], ""],
	sfx = ["Effects", "Sound", "range", 0.9, [0.0, 1.0, 0.01], [], ""],
	captions = ["Captions", "Sound", "bool", false, [], [], "Names the sounds that warn you, and where they come from."],
	hush = ["Mute in background", "Sound", "bool", false, [], [], "You still hear the voices of your crew."],
	voice = ["Voice chat", "Sound", "opt", 1, ["Off", "Push to talk", "Open microphone"], [], "Hold {talk} to talk. An open microphone needs headphones, or the others hear themselves."],
	voice_vol = ["Voices", "Sound", "range", 1.0, [0.0, 2.0, 0.01], [], ""],
	mic = ["Microphone", "Sound", "mic", "Default", [], [], ""],
	tongue = ["Tongue of angels", "Sound", "bool", false, [], [], "The crew hears a heavenly tongue in your voice. Your words never leave this machine."],
}
var v := {}
var preset := 3
var auto := true       ## the preset follows what this graphics card can do, see Climb below
var card := {name = "", best = -1, top = 99, starts = 0}   ## what is known about it: the last preset that held, the lowest that did not
var achievements := {}
var profile := {name = "", id = "", rides = 0, planets = 0, last_ip = "", port = 24545, upnp = true, tips = [], used = {}, look = "", seen = "", scenes = [], worlds = {}, met = [], favourites = [], pins = [], hidden = ["idle"], asked = false}   ## hidden: what the large map leaves out
var _t := 0.0; var _avg := 16.0
var _known := false   ## there were settings already: somebody has played here before
var lost := ""        ## what to tell the player once, when the menu is there
var temp := false: set = _staged   ## when true nothing is written to disk (screenshots, trailer, tests) and quality stays as it was set
func _staged(x: bool) -> void: temp = x; auto = auto and not x

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in DEFS: v[k] = DEFS[k][3]
	var c := ConfigFile.new(); var old := ConfigFile.new(); var good := _read(c, PATH); var copy := _read(old, PATH + ".bak")
	_known = good or copy; if not good and (copy or FileAccess.file_exists(PATH)): lost = "Your settings were damaged. " + ("An older copy is in use" if copy else "They start anew"); Note.error("DISK", lost)
	if _known: take(c if good else old, old)
	else: _remember()
	if v.swift and DisplayServer.get_name() != "headless" and NativeSwift.maker() == "": v.swift = false; no_swift = true; save()   # it was asked for and did not come: the driver has none, or the last start failed with it
	if auto: _choose()
	elif preset >= 0: use_preset(preset, false, false)   # what a preset means may have changed with the version
	apply()

## The paint texture was `brush` up to 0.5.1 and `canvas` up to 0.6.0, on by default: too restless a picture. What was saved under those names is let go on purpose, so that it is calm once for everybody.

## How the finished picture is painted, for every material of post.gdshader.
func paint(m: ShaderMaterial) -> void: m.set_shader_parameter("strength", v.post); m.set_shader_parameter("paint", 1.0 if v.dabs == Paint.SCREEN else 0.0); m.set_shader_parameter("small", v.fine)
## How strongly things show strokes of their own: the global `strokes` of the surface shaders, see `apply`. Without the painter the picture stays bare.
func strokes() -> float: return v.post if v.dabs == Paint.WORLD else 0.0

## Low latency of the maker of this card (NVIDIA Reflex, AMD Anti-Lag 2), see swift.rs. The file tells the next start to bring it in, long before these settings are read.
var no_swift := false
static func swift_card() -> bool: var by := RenderingServer.get_video_adapter_vendor(); return by == "NVIDIA" and OS.get_name() in ["Windows", "Linux"] or by == "AMD" and OS.get_name() == "Windows"
func _swift() -> void:
	const F := "user://swift"; if v.swift == FileAccess.file_exists(F): return
	if v.swift: FileAccess.open(F, FileAccess.WRITE)
	else: DirAccess.remove_absolute(F)

## By this a host knows you again, whatever you are called. Made once for this machine. Other players are not told: with it one could take your place.
func me() -> String:
	if SimRoster.hex_id(profile.id) == "": profile.id = Crypto.new().generate_random_bytes(8).hex_encode(); save()
	return profile.id
## Worlds that know us, the last one first, see "who is who" in net.gd: [its mark, the address our word for it is made of, under what it keeps us, where it was last].
const MET := 100
func met(mark: String, from: String, know: String, at: String) -> void:
	profile.met = ([[mark, from, know, at]] + profile.met.filter(func(q): return q[0] != mark or q[1] != from)).slice(0, MET); save()
static func _met(x: Variant) -> Array: return x.filter(func(q): return q is Array and q.size() == 4 and q.all(func(t): return t is String)) if x is Array else []

## A key of the usual row is shown until it has been used this often.
const LEARNT := 3
func learn(a: String) -> void: if profile.used.get(a, 0) < LEARNT: profile.used[a] = profile.used.get(a, 0) + 1; save()
func learnt(a: String) -> bool: return profile.used.get(a, 0) >= LEARNT

## Is this the first start of another version, one with news? Says so once. Whoever plays for the first time has missed nothing.
func updated() -> bool:
	if temp or profile.seen == Data.VERSION: return false
	profile.seen = Data.VERSION; save(); return _known and News.rows().any(func(q): return q[0] == Data.VERSION)   # not every one has words of its own

## Written half a second later, off the busy moment that asked for it.
func save() -> void: _save_in = 0.5
func _write() -> void:
	_save_in = -1.0; if temp: return
	var e := _disk.finish(); if e != "": Note.error("DISK", "the settings could not be written: " + e)
	else: _was = _sent   # what did not get onto the disk still counts as changed here. And nothing is read while it is being written
	var d := ConfigFile.new(); var good := _read(d, PATH)
	_disk.put(ProjectSettings.globalize_path(PATH), sync(d).encode_to_text().to_utf8_buffer(), good)
## What to write, with the file as it is now. Of what another game has put there only what is gathered is taken into memory: a picture that
## changes by itself in the middle of play would be worse.
func sync(disk: ConfigFile) -> ConfigFile:
	var c := merge(_now(), _was, disk)
	achievements = c.get_value("me", "achievements"); for k in GROWN: profile[k] = c.get_value("me", k)
	_sent = _copy(_now()); return c
func _exit_tree() -> void:
	_heavy(); if auto and not temp: _write()
	if _save_in >= 0.0: _write()
	_disk.finish()
## Achievements live here too, so it is written with the same care as a save and has a copy.
var _disk := NativeSaves.new()
static func _read(c: ConfigFile, p: String) -> bool:
	c.clear(); if FileAccess.file_exists(p) and c.load(p) == OK and _whole(c): return true
	c.clear(); return false
static func _whole(c: ConfigFile) -> bool: return c.has_section("me") and c.has_section("options")

## What is in memory, as a file.
func _now() -> ConfigFile:
	var c := ConfigFile.new(); for k in v: c.set_value("options", k, v[k])
	c.set_value("options", "preset", preset); c.set_value("me", "achievements", achievements); for k in profile: c.set_value("me", k, profile[k])
	c.set_value("options", "auto", auto); for k in card: c.set_value("card", k, card[k])
	load(BINDS).write(c); return c
static func _copy(c: ConfigFile) -> ConfigFile: var r := ConfigFile.new(); r.parse(c.encode_to_text()); return r   # nothing in it is shared with the memory

func _remember() -> void: _was = _copy(_now()); _sent = _was

## Reading. Each value by itself: what is missing or of the wrong kind comes from the copy if that has it, else it is as the game comes.
func take(c: ConfigFile, old: ConfigFile) -> void:
	for k in DEFS: v[k] = _pick(c, old, "options", k, DEFS[k][3])
	preset = clampi(_pick(c, old, "options", "preset", 3), -1, PRESETS.size() - 1)
	var a: Dictionary = _pick(c, old, "me", "achievements", {}); achievements = {}; for k in a: if _word(k) and _word(a[k]): achievements[String(k)] = String(a[k])
	for k in profile: profile[k] = _pick(c, old, "me", k, profile[k])
	profile.met = _met(profile.met)
	for k in card: card[k] = _pick(c, old, "card", k, card[k])
	load(BINDS).read(c)
	auto = _pick(c, old, "options", "auto", preset == [3, 0, 1][clampi([RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, RenderingDevice.DEVICE_TYPE_CPU].find(RenderingServer.get_video_adapter_type()), -1, 1)])   # before 0.4.16 only this much was looked at. Whoever still has it never chose
	_remember()
static func _word(x: Variant) -> bool: return x is String or x is StringName
## Integers and numbers with a point are the same. Infinity and no-number are never right.
static func _right(x: Variant, like: Variant) -> bool:
	if x is float and not is_finite(x): return false
	return typeof(x) == typeof(like) or (x is float and like is int) or (x is int and like is float)
static func _pick(c: ConfigFile, old: ConfigFile, s: String, k: String, like: Variant) -> Variant:
	for f: ConfigFile in [c, old]: if f.has_section_key(s, k) and _right(f.get_value(s, k), like): return f.get_value(s, k)
	return like

## Writing. Two games on one computer share the file, and neither may undo what the other did. `ours` is what this one has in memory, `was`
## what it had when it last read or wrote, `disk` what the file says now. What has not changed here since goes as the disk says. Achievements
## and what only ever grows are joined, so nothing that a player can take away may be among those. All keys together count as one value.
const GROWN := ["scenes", "tips", "used"]
const COUNTED := ["planets", "rides"]
const KEYS := ["keys", "keys2", "pad"]   ## sections of Binds
static func merge(ours: ConfigFile, was: ConfigFile, disk: ConfigFile) -> ConfigFile:
	var r := _copy(ours); if not _whole(disk): return r   # missing or damaged: ours
	for s: String in ["options", "me", "card"]:
		for k: String in r.get_section_keys(s) if r.has_section(s) else PackedStringArray():
			var o: Variant = r.get_value(s, k); var d: Variant = disk.get_value(s, k) if disk.has_section_key(s, k) else null
			if not _right(d, o): continue
			var b: Variant = was.get_value(s, k) if was.has_section_key(s, k) else null
			r.set_value(s, k, _settle(k, o, b, d) if s == "me" else _newer(o, b, d))
	if _keys(ours) == _keys(was):
		for s: String in KEYS:
			if r.has_section(s): r.erase_section(s)
			for k: String in disk.get_section_keys(s) if disk.has_section(s) else PackedStringArray(): r.set_value(s, k, disk.get_value(s, k))
	return r
## What the player has gathered, by kind. `d` is of the right kind.
static func _settle(k: String, o: Variant, b: Variant, d: Variant) -> Variant:
	if k == "achievements": return _earned(o, d)
	if k == "used": return _most(o, d)
	if k in GROWN: return _joined(o, d)
	if k in COUNTED and _right(b, o): return d + (o - b)   # both count
	if k == "id" and SimRoster.hex_id(d) != "": return d   # the first one made stays, see `me`
	return _newer(o, b, d)
static func _keys(c: ConfigFile) -> Dictionary:
	var r := {}; for s: String in KEYS: for k: String in c.get_section_keys(s) if c.has_section(s) else PackedStringArray(): r[s + "/" + k] = c.get_value(s, k)
	return r
static func _same(a: Variant, b: Variant) -> bool: return _right(b, a) and a == b
## Changed here, ours. Else theirs. Tables entry by entry, and what one of the two has taken out stays out.
static func _newer(o: Variant, b: Variant, d: Variant) -> Variant:
	if not (o is Dictionary and d is Dictionary): return d if _same(o, b) else o
	var had: Dictionary = b if b is Dictionary else {}; var r := {}
	for k in o:
		if d.has(k): r[k] = _newer(o[k], had.get(k), d[k])
		elif not (had.has(k) and _same(o[k], had[k])): r[k] = o[k]
	for k in d: if not (o.has(k) or had.has(k)): r[k] = d[k]
	return r
## All from both. Of two times the earlier one: they are written so that they sort as text.
static func _earned(o: Dictionary, d: Dictionary) -> Dictionary:
	var r := o.duplicate(); for k in d: if _word(k) and _word(d[k]) and (not r.has(k) or String(d[k]) < String(r[k])): r[String(k)] = String(d[k])
	return r
static func _joined(o: Array, d: Array) -> Array:
	var r := o.duplicate(); for x in d: if not x in r: r.append(x)
	return r
static func _most(o: Dictionary, d: Dictionary) -> Dictionary:
	var r := o.duplicate(); for k in d: if (d[k] is int or d[k] is float) and (not _right(r.get(k), 0) or d[k] > r[k]): r[k] = d[k]
	return r
var _was := ConfigFile.new(); var _sent := ConfigFile.new()   ## memory as it was when last read or written, and when last sent to the disk
var _save_in := -1.0; var _apply_in := -1.0; var _mode := 0
## Dragging a slider calls this many times a second. Sound follows at once, graphics once the hand rests.
func put(k: String, val) -> void:
	v[k] = val; save(); if not DEFS[k][5].is_empty(): preset = -1; auto = false
	if DEFS[k][1] == "Sound": sound.emit()
	elif k == "ui": _apply_in = 0.45
	elif k == "pad_face": labels.emit()
	elif k == "pranked": fair.emit()
	elif k in ["hues", "signs"]: load(HUES).put(v.hues, v.signs, get_tree().root); hues.emit()
	elif not DEFS[k][1] in ["Game", "Controls"]: rests = false; _apply_in = 0.12 if DEFS[k][2] == "range" else 0.0
func use_preset(i: int, doit := true, by_hand := true) -> void:
	preset = i; auto = auto and not by_hand; rests = false
	for k in DEFS: if not DEFS[k][5].is_empty(): v[k] = DEFS[k][5][i]
	if doit: apply(); save()

func apply() -> void:
	load(HUES).put(v.hues, v.signs, get_tree().root)
	if DisplayServer.get_name() == "headless": changed.emit(); return
	_step = first_step(v.scale) if auto else 0; _wait = 4.0; view(get_viewport()); if scene: view(scene)
	RenderingServer.directional_shadow_atlas_set_size([256, 1024, 2048, 4096, 8192][v.shadow], v.shadow < 4)
	RenderingServer.directional_soft_shadow_filter_set_quality([0, 0, 2, 3, 4][v.shadow])   # low: a hard edge. A soft one from few samples is a pattern of dots
	RenderingServer.environment_set_ssao_quality([0, 1, 2, 2, 3][clampi(preset if preset >= 0 else 3, 0, 4)], true, 0.5, 2, 50, 300)
	if not temp:
		_swift(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if made() > 0 and v.fps == 0 and v.vsync in [0, 3] else v.vsync)   # the screen has to set the beat, or the made pictures all come at once
		if v.window != _mode: _mode = v.window; DisplayServer.window_set_mode([DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][v.window])   # only on a real change: on a Mac each call can start the full-screen animation again
	cap(); get_window().content_scale_factor = v.ui; RenderingServer.global_shader_parameter_set("strokes", strokes())
	changed.emit()

## The picture of the world: the window itself, or with frame generation one of its own. `shown` pictures come from each one that is drawn, see Between.
var scene: Viewport; var shown := 1; var world_ms := 0.0
var rests := false   ## frame generation pauses while its pictures cannot come evenly, see Pace
## `gen` as it is carried out now.
func made() -> int: return 0 if rests else int(v.gen)
func rest(x: bool, why := "") -> void:
	if rests == x: return
	rests = x; Note.info("GEN", "rests: " + why if x else "goes on"); apply()
func view(vp: Viewport) -> void:
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), v.dynres or auto or v.gen > 0); var up: int = v.upscaler
	if up >= 3 and OS.get_name() != "macOS": up = 2
	# These two shift the picture by a part of a pixel from frame to frame and mix it with the ones before, but not where outlines are: those jump. At full size there is nothing to upscale, so nobody has to put up with that
	var smooth: int = v.aa; if up in [2, 4] and v.scale >= 1.0 and not (auto or v.dynres): up = 0; smooth = 2 if smooth in [0, 3] else smooth
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL][up] if v.scale < 1.0 or up in [2, 4] else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = part(minf(v.scale, 1.0) if v.upscaler > 0 or auto else v.scale)
	vp.fsr_sharpness = 0.3
	vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA][smooth] if smooth < 3 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = smooth == 3 and up != 2 and up != 4
	vp.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_4X][smooth - 4] if smooth > 3 and not (v.rt > 0 and RT.supported()) else Viewport.MSAA_DISABLED
	vp.mesh_lod_threshold = 1.5 / (v.lod if v.lod > 1.0 else sqrt(maxf(0.1, v.lod)))   # pixels. Low settings get fewer corners, but none that is seen to jump
func part(s: float) -> float: return fit(s, (scene if scene else get_viewport()).size.x, shown) if v.upscaler in [2, 3, 4] else s
## The engine shifts the picture by a part of a pixel from frame to frame, in a round as long as the render scale asks for. Drawing every second frame
## would only ever meet half of the round, and edges would shimmer. So the next smaller scale is taken whose round does not divide like that.
static func fit(s: float, wide: int, every: int) -> float:
	if every < 2 or wide < 16: return s
	for i in 60:
		var t := s - i * 0.004; if t < 0.33: break
		var r := int(8.0 * pow(float(wide) / int(wide * t), 2.0)); if (r % 2 != 0 or every % 2 != 0) and (r % 3 != 0 or every != 3): return t
	return s
## Graphics time for each picture that is shown, in ms. 0 where the driver does not tell.
func spent() -> float:
	var g := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()); return g if scene == null else g + world_ms / shown

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: away = true; cap(); sound.emit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: away = false; cap(); sound.emit()
## Pictures a second. Nobody needs more than 60 of the title, and few in a window they are not looking at.
var away := false; var calm := false: set = _calmer
func _calmer(x: bool) -> void: calm = x; cap()
func cap() -> void:
	if not v.has("fps") or DisplayServer.get_name() == "headless": return   # a server keeps the pace it was started with
	var n: int = [0, 30, 60, 90, 120, 144, 240][v.fps]; if calm and (n == 0 or n > 60): n = 60
	Engine.max_fps = 15 if away and v.bg and not temp else n; NativeSwift.tune(v.swift and made() == 0, Engine.max_fps)

## Dynamic resolution. Every change makes the engine rebuild its screen buffers, which is a hitch of its own, so there are
## few steps and they are taken rarely. Judged by graphics time, because a slower processor is not helped by fewer pixels.
const STEPS := [1.0, 0.88, 0.77, 0.67, 0.59, 0.5]
var _step := 0; var _calm := 0.0; var _wait := 4.0
func _process(dt: float) -> void:
	if _apply_in >= 0.0: _apply_in -= dt; if _apply_in < 0.0: apply()
	if _save_in >= 0.0: _save_in -= dt; if _save_in < 0.0: _write()
	if not (v.dynres or auto) or away or calm or trying or DisplayServer.get_name() == "headless": return
	var vp := scene if scene else get_viewport(); var g := spent(); var hz := DisplayServer.screen_get_refresh_rate(); var want := goal() if auto else 1000.0 / float(v.target)
	if g <= 0.0: want = maxf(want, 1000.0 / minf(hz if hz > 0.0 else 60.0, float(Engine.max_fps) if Engine.max_fps > 0 else 1e9))   # no more than the screen shows
	_avg = lerpf(_avg, felt(g, minf(dt * 1000.0, want * 4.0), want), 0.06); _t += dt; if _t < 0.7: return
	_all += 1; _low += int(auto and _step > first_step(v.scale) + 1); _t = 0.0; var i := next_step(_step, _avg, want); _calm = _calm + 0.7 if i < _step else 0.0
	if i == _step or (i < _step and _calm < _wait): return
	_wait = minf(_wait * 2.0, 600.0) if i > _step else _wait; _calm = 0.0; _avg *= cost(i) / cost(_step); _step = i; _t = -0.5; vp.scaling_3d_scale = part(STEPS[i] if auto else clampf(v.scale * STEPS[i], 0.33, 1.5))
## The step that comes closest to a render scale. With the automatic preset steps are shares of the full picture, so a card with time left goes past what the preset asks for.
static func first_step(s: float) -> int:
	var b := 0; for i in STEPS.size(): if absf(STEPS[i] - s) < absf(STEPS[b] - s): b = i
	return b

## Climb: the automatic preset. The first start takes a guess from the name of the graphics card. Then, behind the loading cover, a few real pictures are
## timed (`Warm`), and as long as there is plenty of time left the next better preset is tried. What held and what did not is remembered. A base that has
## grown too much for the card shows in `_low`, and the next start is one lower.
const LOAD := [0.25, 0.45, 0.7, 1.0, 1.9]   ## how much work a preset is beside High
var trying := false; var _low := 0; var _all := 0
func goal() -> float: var hz := DisplayServer.screen_get_refresh_rate(); return 1000.0 / clampf(minf(hz if hz > 0.0 else 60.0, float(Engine.max_fps) if Engine.max_fps > 0 else 1e9), 30.0, 120.0)
func automatic() -> void: auto = true; card.top = 99; _choose(); apply(); save()
func _choose() -> void:
	var n := RenderingServer.get_video_adapter_name(); if n != card.name: card = {name = n, best = -1, top = 99, starts = 0}
	card.starts += 1; if card.starts % 6 == 0: card.top = 99   # it may have been a bad moment, or the driver is a newer one
	use_preset(card.best if card.best >= 0 else guess(RenderingServer.get_video_adapter_type(), n), false, false)
static func guess(type: int, n: String) -> int:
	if type == RenderingDevice.DEVICE_TYPE_CPU: return 0
	if n.begins_with("Apple"): return 3 if n.contains("Pro") or n.contains("Max") or n.contains("Ultra") else 2
	return 3 if type == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else 1
## ms: what a picture took at preset i. top: known to be too much. Returns the preset to try next, or i.
static func climb(i: int, ms: float, want: float, top: int) -> int:
	if ms > want * 0.92 and i > 0: return i - 1
	return i + 1 if i + 1 < mini(LOAD.size(), top) and ms * LOAD[i + 1] / LOAD[i] < want * 0.75 else i
## One result from behind the cover. Returns whether another one is wanted. last: nothing can be timed after this one, so nothing better is begun.
func tried(ms: float, last := false) -> bool:
	if away: return false
	var i := climb(preset, ms, goal(), card.top); if last: i = mini(i, preset)
	Note.info("CARD", "%s: %s takes %.1f of %.1f ms" % [card.name, PRESETS[preset], ms, goal()])
	if i < preset: card.top = preset
	card.best = mini(i, preset); save(); if i == preset: return false
	use_preset(i, true, false); return true
func _heavy() -> void:
	@warning_ignore("integer_division")
	if auto and _all > 170 and _low > _all / 2 and preset > 0: card.top = preset; card.best = preset - 1   # for two minutes at least
## Apple's driver does not say how long the chip took. Then only the frame tells, and most of it is waiting for the screen: one that
## arrives in time says nothing but that it is in time.
static func felt(gpu: float, frame: float, want: float) -> float: return gpu if gpu > 0.0 else (frame if frame > want * 1.2 else want * 0.45)
## Share of graphics time at a step: about a fifth does not depend on resolution.
static func cost(i: int) -> float: return 0.2 + 0.8 * STEPS[i] * STEPS[i]
## ms: graphics time now, want: time available. Goes down as far as needed at once, comes back one step at a time.
static func next_step(i: int, ms: float, want: float) -> int:
	if ms > want * 0.95:
		for k in range(i + 1, STEPS.size()): if ms * cost(k) / cost(i) < want * 0.9: return k
		return STEPS.size() - 1
	if i > 0 and ms * cost(i - 1) / cost(i) < want * 0.82: return i - 1
	return i

func unlock(id: String) -> bool:
	if achievements.has(id) or not Data.ACHIEVEMENTS.has(id): return false
	achievements[id] = Time.get_datetime_string_from_system(); save(); return true
