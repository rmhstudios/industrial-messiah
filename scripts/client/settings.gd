extends Node
## Player options with presets, saved to user://settings.cfg. Every expensive feature has its own switch.
## Views listen to `changed` and read values with Settings.v.<key>.

signal changed
const PATH := "user://settings.cfg"
const PRESETS := ["Potato", "Low", "Medium", "High", "Ultra"]
## key: [label, group, kind, default, options or range, preset values, help]
const DEFS := {
	upscaler = ["Upscaling", "Display", "opt", 2, ["Bilinear", "FSR 1", "FSR 2.2", "MetalFX Spatial", "MetalFX Temporal"], [1, 1, 2, 2, 2], "How a lower internal resolution is scaled to your screen. FSR 2.2 looks best and also smooths edges. MetalFX needs a Mac."],
	scale = ["Render scale", "Display", "range", 0.77, [0.33, 1.5, 0.01], [0.5, 0.6, 0.67, 0.77, 1.0], "Internal resolution. Lower is faster."],
	dynres = ["Dynamic resolution", "Display", "bool", false, [], [true, true, false, false, false], "Lowers render scale on the fly to hold the target frame rate."],
	target = ["Target frame rate", "Display", "range", 60, [30, 240, 5], [60, 60, 60, 60, 60], "Used by dynamic resolution."],
	fps = ["Frame rate limit", "Display", "opt", 0, ["Unlimited", "30", "60", "90", "120", "144", "240"], [], ""],
	vsync = ["V-Sync", "Display", "opt", 1, ["Off", "On", "Adaptive", "Mailbox"], [], ""],
	window = ["Window", "Display", "opt", 0, ["Windowed", "Borderless", "Exclusive fullscreen"], [], ""],
	aa = ["Edge smoothing", "Display", "opt", 0, ["Off", "FXAA", "SMAA", "TAA", "MSAA 2x", "MSAA 4x"], [0, 1, 0, 0, 0], "Leave off with FSR 2.2, which already does it."],
	bg = ["Limit in background", "Display", "bool", true, [], [], "Drops to 15 fps when the window is not focused."],
	shadow = ["Shadow quality", "Lighting", "opt", 3, ["Off", "Low", "Medium", "High", "Ultra"], [0, 1, 2, 3, 4], ""],
	shadow_dist = ["Shadow distance", "Lighting", "range", 260, [40, 600, 10], [60, 90, 160, 260, 420], "Metres."],
	gi = ["Bounce light", "Lighting", "opt", 1, ["Off", "Screen space", "SDFGI"], [0, 0, 0, 1, 2], "Light reflected off the sand. SDFGI is the most expensive raster option."],
	ao = ["Ambient occlusion", "Lighting", "bool", true, [], [false, false, true, true, true], "Contact shadows in corners."],
	ssr = ["Screen reflections", "Lighting", "bool", false, [], [false, false, false, false, true], ""],
	glow = ["Glow", "Lighting", "bool", true, [], [false, true, true, true, true], ""],
	fog = ["Volumetric haze", "Lighting", "bool", false, [], [false, false, false, true, true], "Light shafts through dust and storms."],
	rt = ["Hardware ray tracing", "Lighting", "opt", 0, ["Off", "Shadows", "Shadows + ambient", "Full (reflections)"], [0, 0, 0, 0, 0], "Needs a ray tracing GPU on Windows or Linux with Vulkan. Not available on macOS."],
	view = ["View distance", "World", "range", 1600, [400, 2600, 50], [700, 1000, 1400, 1800, 2600], "Metres."],
	terrain = ["Terrain detail", "World", "range", 1.0, [0.3, 2.5, 0.1], [0.4, 0.7, 1.0, 1.3, 2.0], ""],
	lod = ["Model detail", "World", "range", 1.0, [0.2, 3.0, 0.1], [0.3, 0.6, 1.0, 1.3, 2.0], ""],
	sand = ["Reactive sand", "World", "opt", 2, ["Off", "Low", "High"], [0, 1, 2, 2, 2], "Footprints, tracks and worm wakes."],
	particles = ["Dust density", "World", "range", 1.0, [0.0, 2.0, 0.1], [0.2, 0.5, 0.8, 1.0, 1.5], ""],
	soft = ["Soft particles", "World", "bool", true, [], [false, false, true, true, true], "Dust fades where it touches the ground."],
	belts = ["Belt item distance", "World", "range", 220, [40, 600, 10], [70, 120, 180, 260, 450], "Metres."],
	builds = ["Small building distance", "World", "range", 500, [100, 1500, 50], [220, 350, 500, 800, 1500], "Metres at which belts and walls disappear."],
	crowd = ["People distance", "World", "range", 200, [40, 500, 10], [70, 110, 160, 220, 400], "Metres."],
	post = ["Film finish", "World", "range", 1.0, [0.0, 1.0, 0.1], [0.0, 1.0, 1.0, 1.0, 1.0], "Colour grade, grain and vignette."],
	fov = ["Field of view", "Game", "range", 70, [55, 110, 1], [], ""],
	sens = ["Mouse sensitivity", "Game", "range", 1.0, [0.1, 4.0, 0.05], [], ""],
	invert = ["Invert look", "Game", "bool", false, [], [], ""],
	shake = ["Camera shake", "Game", "range", 1.0, [0.0, 1.0, 0.1], [], ""],
	ui = ["Interface size", "Game", "range", 1.0, [0.7, 1.6, 0.05], [], ""],
	stats = ["Show performance", "Game", "bool", false, [], [], "Frame time, draw calls and simulation time."],
	master = ["Master volume", "Sound", "range", 0.8, [0.0, 1.0, 0.05], [], ""],
	music = ["Music", "Sound", "range", 0.6, [0.0, 1.0, 0.05], [], ""],
	sfx = ["Effects", "Sound", "range", 0.9, [0.0, 1.0, 0.05], [], ""],
}
var v := {}
var preset := 3
var achievements := {}
var profile := {name = "", rides = 0, planets = 0, last_ip = ""}
var _t := 0.0; var _avg := 0.016; var _dyn := 1.0
var temp := false       ## when true nothing is written to disk (screenshots, trailer, tests)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in DEFS: v[k] = DEFS[k][3]
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in DEFS: v[k] = c.get_value("options", k, v[k])
		preset = c.get_value("options", "preset", 3); achievements = c.get_value("me", "achievements", {})
		for k in profile: profile[k] = c.get_value("me", k, profile[k])
	else:
		var n := RenderingServer.get_video_adapter_type(); use_preset(4 if n == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU and false else (3 if n == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else (0 if n == RenderingDevice.DEVICE_TYPE_CPU else 1)), false)
	apply()

func save() -> void:
	if temp: return
	var c := ConfigFile.new(); for k in v: c.set_value("options", k, v[k])
	c.set_value("options", "preset", preset); c.set_value("me", "achievements", achievements); for k in profile: c.set_value("me", k, profile[k])
	c.save(PATH)
func put(k: String, val) -> void:
	v[k] = val; if not DEFS[k][5].is_empty(): preset = -1
	apply(); save()
func use_preset(i: int, doit := true) -> void:
	preset = i
	for k in DEFS: if not DEFS[k][5].is_empty(): v[k] = DEFS[k][5][i]
	if doit: apply(); save()

func apply() -> void:
	if DisplayServer.get_name() == "headless": changed.emit(); return
	var vp := get_viewport(); _dyn = 1.0; var up: int = v.upscaler
	if up >= 3 and OS.get_name() != "macOS": up = 2
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL][up] if v.scale < 1.0 or up == 2 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = minf(v.scale, 1.0) if up > 0 else v.scale
	vp.fsr_sharpness = 0.3
	vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA][v.aa] if v.aa < 3 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = v.aa == 3 and up != 2 and up != 4
	vp.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_4X][v.aa - 4] if v.aa > 3 and not (v.rt > 0 and RT.supported()) else Viewport.MSAA_DISABLED
	vp.mesh_lod_threshold = 1.5 / maxf(0.1, v.lod)
	RenderingServer.directional_shadow_atlas_set_size([256, 1024, 2048, 4096, 8192][v.shadow], v.shadow < 4)
	RenderingServer.directional_soft_shadow_filter_set_quality([0, 1, 2, 3, 4][v.shadow])
	RenderingServer.environment_set_ssao_quality([0, 1, 2, 2, 3][clampi(preset if preset >= 0 else 3, 0, 4)], true, 0.5, 2, 50, 300)
	if not temp:
		DisplayServer.window_set_vsync_mode(v.vsync); DisplayServer.window_set_mode([DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][v.window]) if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MAXIMIZED or v.window > 0 else null
	Engine.max_fps = [0, 30, 60, 90, 120, 144, 240][v.fps]; get_window().content_scale_factor = v.ui
	changed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and v.get("bg", false) and not temp: Engine.max_fps = 15
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and v.has("fps"): Engine.max_fps = [0, 30, 60, 90, 120, 144, 240][v.fps]

## Dynamic resolution: gentle steps down when over budget, slower steps up when there is headroom.
func _process(dt: float) -> void:
	_avg = lerpf(_avg, dt, 0.05); _t += dt
	if not v.dynres or _t < 0.5 or DisplayServer.get_name() == "headless": return
	_t = 0.0; var want := 1.0 / float(v.target)
	if _avg > want * 1.08: _dyn = maxf(0.5, _dyn - 0.06)
	elif _avg < want * 0.86: _dyn = minf(1.0, _dyn + 0.03)
	else: return
	get_viewport().scaling_3d_scale = clampf(v.scale * _dyn, 0.33, 1.0)

func unlock(id: String) -> bool:
	if achievements.has(id) or not Data.ACHIEVEMENTS.has(id): return false
	achievements[id] = Time.get_datetime_string_from_system(); save(); return true
