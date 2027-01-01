class_name Rain
extends MultiMeshInstance3D
## Rain round the eye and what the sky does with it: `now` 0 to 1. Costs nothing while there is none. The streaks fall in shaders/rain.gdshader.

const MANY := 4200; const SWELL := 1.8   ## seconds a far lightning is in the clouds
var w: World; var now := 0.0; var mat := ShaderMaterial.new(); var _dry := 0.0; var _next := 24.0; var _bolt := -9.0; var _t := 0.0
func _init(world: World) -> void:
	w = world; mat.shader = load("res://shaders/rain.gdshader"); var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = mat; multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = q; multimesh.instance_count = MANY
	for i in MANY: multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	custom_aabb = AABB(Vector3.ONE * -20.0, Vector3.ONE * 40.0); cast_shadow = SHADOW_CASTING_SETTING_OFF; visible = false
## `want`: how hard it rains, `quick`: seconds from none to all. `far`: the camera is where no drop falls, but it is heard, as `rain_wood`.
func step(dt: float, want: float, quick: float, far := false) -> void:
	if want == 0.0 and now == 0.0 and not visible: return
	if Data.above(w.cam_pos().x): stop(); return   # over the clouds
	now = move_toward(now, want, dt / quick); w.sky.rain = now; w.sky.flash = 0.0; w.garden.wet(0.0 if far else now); visible = now > 0.0 and not far
	if now == 0.0: Sfx.rain = Vector2.ZERO; return
	var c := w.cam_pos(); global_position = c; var roof := w.fac.indoors(Vector2i(floori(c.x * 0.5), floori(c.z * 0.5))) and not w.fac.roof_at(Vector2(c.x, c.z), c.y); _dry = move_toward(_dry, 7.0 if roof else 0.0, dt * 20.0)
	multimesh.visible_instance_count = int(MANY * clampf(Settings.v.particles, 0.35, 1.0)); mat.set_shader_parameter("amount", now); mat.set_shader_parameter("dry", _dry)
	Sfx.rain = Vector2(0.0, now) if far else Vector2(now * (0.35 if roof else 0.7), now * 0.5 if roof else 0.0); _t += dt
	if want > 0.0 and _t > _next: _bolt = _t; _next = _t + randf_range(40.0, 90.0)
	var s := _t - _bolt; if s < SWELL and not far: w.sky.flash = now * 0.6 * smoothstep(0.0, 0.45, s) * (1.0 - smoothstep(0.5, SWELL, s))   # sheet lightning: one soft swell of light, for nothing here may flicker
	if s < 8.0 and s - dt < (2.6 if not far else 0.0) and s >= (2.6 if not far else 0.0): Sfx.play("thunder", null, 0.45 if far else 0.8)
func stop() -> void: now = 0.0; visible = false; w.sky.rain = 0.0; w.sky.flash = 0.0; w.garden.wet(0.0); Sfx.rain = Vector2.ZERO
