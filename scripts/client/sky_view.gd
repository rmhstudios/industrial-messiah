class_name SkyView
extends Node3D
## Sun, moons, haze and the day cycle. A hard sun, shadows filled by a cool sky, haze that only gathers with distance.

var sun := DirectionalLight3D.new(); var we := WorldEnvironment.new(); var env := Environment.new(); var mat := ShaderMaterial.new(); var attr := CameraAttributesPractical.new()
var dark := 0.0; var clock := 0.35; var storm := 0.0; var rain := 0.0; var deep := 0.0; var flash := 0.0; var _wet := 0.0; var _grim := 0.0; var gold := 0.0; var _gilt := -1.0; var _last := -1.0; var dim := 1.0: set = _dim   ## below 1: in a closed room under the ground, where a lamp gives all the light and only this much comes from elsewhere, at any hour
var gloom := 0.0; var sight := 9.0; var _seen := 0.0; var _shone := 0.0; var _clear := 0.0004   ## the thick darkness, 0 to 1, how many metres from the camera one sees in it, and how thick the air is without it
## `rain`: how hard it falls, `deep`: how far the flood has come, both 0 to 1. The higher the water the duskier the day.
const PLUM := Color("2c1d3d")
var lens := 0.70: set = _see   ## tangent of half the angle the eye sees at rest. Strokes on the sky are as large as that asks for, like those on the ground
func _see(x: float) -> void:
	if not is_equal_approx(x, lens): lens = x; mat.set_shader_parameter("lens", x)
var hz_c := Color.WHITE; var zn_c := Color.WHITE   ## sky colours, read by the ray tracer
## The time of year, as World.season_look says it: the colour of sun and sky, and how thick the air is.
var season := Vector4.ZERO: set = _year
func _year(v: Vector4) -> void:
	if v != season: season = v; _last = -1.0

## Under a roof of a keep: 0 under the open sky, 1 where the sky gives almost nothing and flames give the light. `hush`: the colour of what is left
## of the day there, and how much. Who sets it lets it glide, see features/keep.gd.
var under := 0.0: set = _roof
var hush := [Color.WHITE, 0.5]
func _roof(x: float) -> void:
	if under == x: return
	under = x; if dim < 1.0: return
	env.ambient_light_sky_contribution = 1.0 - x; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if x > 0.5 else Environment.REFLECTION_SOURCE_SKY; _last = -1.0; update()

func _ready() -> void:
	mat.shader = load("res://shaders/sky.gdshader"); mat.set_shader_parameter("noise_t", Mats.tex("noise")); var s := Sky.new(); s.sky_material = mat; s.radiance_size = Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = s; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.ambient_light_color = ROOM
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_white = 6.0; env.tonemap_exposure = 1.0
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_aerial_perspective = 0.0; env.fog_sky_affect = 0.0; env.fog_height = 8.0; env.fog_sun_scatter = SCATTER
	env.glow_intensity = 0.7; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.2; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN   # only what shines glows. With any bloom a veil lies over the whole picture, and pale stone in the sun loses its edges
	env.ssao_radius = 2.2; env.ssao_intensity = 2.4; env.ssao_power = 1.5; env.ssil_radius = 6.0; env.ssil_intensity = 0.9; env.ssr_max_steps = 48; env.sdfgi_cascades = 4; env.sdfgi_min_cell_size = 0.4; env.sdfgi_use_occlusion = true; env.sdfgi_read_sky_light = true
	env.volumetric_fog_density = 0.0; env.volumetric_fog_albedo = Color(0.93, 0.78, 0.60); env.volumetric_fog_length = 220.0; env.volumetric_fog_anisotropy = 0.55; env.volumetric_fog_ambient_inject = 0.35; env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true; env.adjustment_contrast = 1.12; env.adjustment_saturation = 1.0
	we.environment = env; we.camera_attributes = attr; add_child(we); sun.shadow_blur = 1.2; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_blend_splits = true; sun.light_angular_distance = 0.55; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.6; sun.directional_shadow_split_1 = 0.05; sun.directional_shadow_split_2 = 0.14; sun.directional_shadow_split_3 = 0.4
	add_child(sun); Settings.changed.connect(_opts); _opts(); update()

func _opts() -> void:
	var v: Dictionary = Settings.v; var rt: int = v.rt if RT.supported() else 0; sun.shadow_enabled = v.shadow > 0 and rt == 0; sun.directional_shadow_max_distance = v.shadow_dist; sun.light_angular_distance = 0.0 if v.shadow == 1 else 0.55; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if v.shadow >= 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	env.ssao_enabled = v.ao and rt < 2; env.ssil_enabled = v.gi == 1 and rt < 2; env.sdfgi_enabled = v.gi == 2 and rt < 2; env.ssr_enabled = v.ssr and rt < 3; env.glow_enabled = v.glow; env.volumetric_fog_enabled = v.fog; _last = -1.0

func _dim(x: float) -> void:
	if dim == x: return
	dim = x; var shut := x < 1.0; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if shut else Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = ROOM; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if shut else Environment.REFLECTION_SOURCE_SKY; env.fog_enabled = not shut; sun.visible = not shut; _last = -1.0; update()
## What a plague does to the sky: 0 none of it, 1 nothing else.
var _omen := Color(0, 0, 0, 0)
func tint(c: Color, amount: float) -> void:
	c.a = amount; if c == _omen or amount == 0.0 and _omen.a == 0.0: return
	_omen = c; mat.set_shader_parameter("omen", c)
func sun_dir() -> Vector3:
	return Data.sun_dir(clock)

## The light itself glides every frame. In steps, however small, the long shadows of an evening jump.
func _light(d: Vector3, h: float, dusk: float) -> void:
	var sc := _tint(dusk, h); var L := d if h > -0.03 else Vector3(-0.45, 0.62, -0.64).normalized(); sun.look_at_from_position(Vector3.ZERO, -L, Vector3.UP if absf(L.y) < 0.98 else Vector3.RIGHT)
	if h > -0.03: sun.light_color = sc; sun.light_energy = 2.35 * smoothstep(-0.03, 0.22, h) * (1.0 - storm * 0.82)
	else: sun.light_color = Color(0.55, 0.68, 1.0); sun.light_energy = 1.05 * smoothstep(-0.03, -0.18, h) * (1.0 - storm * 0.7)
	sun.light_energy *= (1.0 - 0.92 * gloom) * (1.0 - (0.7 + 0.22 * _grim) * rain); if not sun.shadow_enabled: sun.light_energy *= 1.0 - 0.9 * under   # without shadows it would shine through every roof
	if flash > 0.0: sun.light_energy += flash * 0.5
func _tint(dusk: float, h: float) -> Color: return (Color(1.0, 0.95, 0.86) * Color.WHITE.lerp(Color(1.0, 0.98, 1.04), season.x).lerp(Color(1.03, 0.97, 0.86), season.y).lerp(Color(1.02, 0.95, 0.84), season.z).lerp(Color(0.97, 0.92, 1.06), season.w)).lerp(Color(1.0, 0.82, 0.62), dusk).lerp(Color(1.0, 0.84, 0.55), 0.55 * gold * smoothstep(-0.16, 0.05, h))   # more of it and marble turns to yellow plaster
## Sight changes with every step of a camera that follows somebody. That alone must not paint the sky anew.
func _thicken() -> void: if gloom > 0.0 or sunk > 0.0: env.fog_density = _thick()
func _thick() -> float: return exp(lerpf(log(_clear), log(3.0 / sight), gloom)) if gloom > 0.0 else _clear
## The eye is under water, 0 to 1 of the way: then the haze is the water itself, in that colour, and closes after so many metres. `top`: how high it stands, `lit`: how much
## of the sun comes down there, `tint`: what colour it has by then, `calm`: the light from all sides. Said with every picture once `update` has done its part; with 0 all is again as that left it.
var sunk := 0.0
func sink(x: float, hue := Color.BLACK, metres := 20.0, top := 0.0, lit := 1.0, colour_to := Color.WHITE, calm := Color.WHITE) -> void:
	if x <= 0.0:
		if sunk > 0.0: sunk = 0.0; env.fog_height = 8.0; env.fog_sun_scatter = SCATTER; env.ambient_light_sky_contribution = 1.0; env.ambient_light_color = ROOM; _last = -1.0; update()
		return
	sunk = x; env.fog_light_color = _air[0].lerp(hue, x); env.fog_light_energy = lerpf(_air[1], 1.0, x); env.fog_density = exp(lerpf(log(_thick()), log(3.0 / metres), x)); env.fog_sky_affect = lerpf(gloom, 1.0, x); env.fog_sun_scatter = lerpf(SCATTER, 0.0, x)
	env.fog_height = top; env.fog_height_density = 0.045 * x; env.volumetric_fog_density = _air[2] * (1.0 - x); sun.light_color = sun.light_color.lerp(colour_to, 0.6 * x); sun.light_energy *= lerpf(1.0, lit, x); env.ambient_light_color = calm; env.ambient_light_sky_contribution = 1.0 - 0.65 * x
const ROOM := Color(0.80, 0.70, 1.0); const SCATTER := 0.12; var _air := [Color.WHITE, 1.0, 0.0]   ## the haze above: colour, strength, and the thick one that holds light
## `gold`: how much of the day of rest is in the light, 0 to 1. The night keeps its own colours.
func update() -> void:
	var grim := snappedf(clampf(rain * (deep + 0.4 * storm), 0.0, 1.0), 0.005); var d := sun_dir(); var h := d.y; var day := smoothstep(-0.06, 0.16, h); var dusk := (1.0 - smoothstep(0.05, 0.50, h)) * smoothstep(-0.20, 0.02, h); var night := 1.0 - smoothstep(-0.16, 0.05, h)
	_light(d, h, (1.0 - smoothstep(0.05, 0.50, h)) * smoothstep(-0.20, 0.02, h)); if absf(clock - _last) < 0.0002 and storm < 0.001 and _seen == gloom and _wet == rain and _grim == grim and _shone == flash and absf(gold - _gilt) < 0.002: _thicken(); return
	if _shone != flash: _shone = flash; mat.set_shader_parameter("flash", flash)
	if _wet != rain: mat.set_shader_parameter("rain", rain)
	_last = clock; _gilt = gold; _seen = gloom; _wet = rain; _grim = grim; dark = clampf(1.0 - smoothstep(-0.08, 0.10, h) + storm * 0.7 + rain * 0.22 + grim * 0.14, 0.0, 1.0); RenderingServer.global_shader_parameter_set("dark", dark)
	var hz := Color(0.90, 0.93, 0.98).lerp(Color(1.0, 0.80, 0.72), dusk).lerp(Color(0.30, 0.29, 0.50), night); var zn := Color(0.52, 0.80, 0.98).lerp(Color(0.66, 0.62, 0.92), dusk).lerp(Color(0.10, 0.09, 0.24), night)
	hz = hz.lerp(Color(1.0, 0.86, 0.62), 0.55 * gold * (1.0 - night)); zn = zn.lerp(Color(0.96, 0.80, 0.66), 0.35 * gold * (1.0 - night))
	if season != Vector4.ZERO:   # spring is clear, summer warm, autumn hangs golden and low, winter is cool with a rose in it. The night stays itself
		var by := 1.0 - night
		hz = hz.lerp(Color(0.88, 0.96, 1.0), 0.6 * season.x * by).lerp(Color(0.99, 0.91, 0.80), 0.6 * season.y * by).lerp(Color(1.0, 0.80, 0.56), 0.6 * season.z * by).lerp(Color(0.95, 0.84, 0.95), 0.7 * season.w * by)
		zn = zn.lerp(Color(0.44, 0.76, 1.0), 0.6 * season.x * by).lerp(Color(0.40, 0.70, 0.96), 0.4 * season.y * by).lerp(Color(0.62, 0.72, 0.90), 0.5 * season.z * by).lerp(Color(0.54, 0.68, 0.96), 0.7 * season.w * by)
	hz = hz.lerp(Color(0.74, 0.66, 0.76) * (0.35 + 0.65 * day), storm * 0.8)
	if rain > 0.0:   # grey blue, duskier as the water rises and with a rose in it towards evening, never black
		var by := rain * 0.92; hz = hz.lerp(Color(0.60, 0.61, 0.72).lerp(Color(0.40, 0.42, 0.55), grim).lerp(Color(0.62, 0.46, 0.54), dusk * 0.4) * (0.30 + 0.70 * day), by); zn = zn.lerp(Color(0.44, 0.47, 0.62).lerp(Color(0.27, 0.30, 0.45), grim) * (0.30 + 0.70 * day), by)
	hz_c = hz; zn_c = zn
	var sc := _tint(dusk, h); mat.set_shader_parameter("horizon", hz); mat.set_shader_parameter("zenith", zn); mat.set_shader_parameter("sun_tint", sc); mat.set_shader_parameter("sun_dir", d); mat.set_shader_parameter("night", night); mat.set_shader_parameter("dusk", dusk); mat.set_shader_parameter("glare", day * (1.0 - dusk * 0.75))
	var low := dusk * day; env.ambient_light_energy = lerpf(3.4, 0.72, day) + 1.5 * low; env.background_energy_multiplier = lerpf(1.0, 1.25, day) - 0.22 * low; env.tonemap_exposure = lerpf(1.6, 0.66, day) * (1.0 + 0.32 * low)   # a low sun grazes the meadow, so the pink sky has to light it
	var gl := 1.0 + day * (1.0 - dusk * 0.75) * 0.35 * (1.0 - storm); var fe := lerpf(1.0, 0.85, day) * gl; env.fog_light_color = hz; env.fog_light_energy = fe; _clear = lerpf(0.00040, 0.030, storm * storm) + rain * 0.0032 - 0.00012 * season.x + 0.0009 * season.z + 0.0002 * season.w; env.fog_density = _clear; _thicken()
	env.tonemap_exposure *= 1.0 - lerpf(0.38, 0.18, day) * season.w   # so much white would dazzle
	env.fog_sky_affect = gloom; if grim > 0.0: env.ambient_light_energy *= 1.0 - 0.18 * grim; env.background_energy_multiplier *= 1.0 - 0.15 * grim
	if gloom > 0.0:   # a fog the colour of plums that swallows sun, moon and sky. What stands in it is ink, and the eye opens as at night
		hz = hz.lerp(PLUM, gloom); hz_c = hz; zn_c = zn.lerp(PLUM, gloom); fe = lerpf(fe, 0.9, gloom); env.fog_light_color = hz; env.fog_light_energy = fe
		dark = lerpf(dark, 1.0, gloom); RenderingServer.global_shader_parameter_set("dark", dark); env.ambient_light_energy = lerpf(env.ambient_light_energy, 1.6, gloom); env.background_energy_multiplier = lerpf(env.background_energy_multiplier, 1.0, gloom); env.tonemap_exposure = lerpf(env.tonemap_exposure, 1.6, gloom)
	var hl := hz.srgb_to_linear() * fe; RenderingServer.global_shader_parameter_set("haze", Color(hl.r, hl.g, hl.b).linear_to_srgb()); env.fog_height_density = 0.0008 + storm * 0.05 + season.z * 0.004; env.volumetric_fog_density = (0.0005 + dusk * 0.0012 + storm * 0.03) * (1.0 - gloom)
	RenderingServer.global_shader_parameter_set("storm", maxf(storm, rain * 0.28))   # the trees feel it, and the water
	if dim < 1.0: env.ambient_light_energy = dim * 1.5; env.tonemap_exposure = 1.0; env.volumetric_fog_density = 0.0; RenderingServer.global_shader_parameter_set("dark", 0.5)
	if under > 0.0 and dim >= 1.0: env.ambient_light_color = hush[0]; env.ambient_light_energy = lerpf(env.ambient_light_energy, hush[1], under); env.tonemap_exposure = lerpf(env.tonemap_exposure, 0.85, under)
	_air = [env.fog_light_color, env.fog_light_energy, env.volumetric_fog_density]
