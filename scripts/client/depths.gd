class_name Depths
extends Node3D
## Under water. Whether the eye is there is asked of its place alone, so nothing else in the game has to say when somebody goes in or comes out: on foot, in the
## flood, seen from behind or through a camera of a staged picture. All that is seen and heard of it hangs on `under`, and while that is 0 nothing is drawn, set or played for it.

const QUICK := 0.12       ## seconds from one side of the surface to the other
const SIGHT := 20.0       ## metres until the haze has closed, in blood half as many
const DUSK := 7.0         ## metres down to where it gets no darker
const HUES := [[Color(0.27, 0.64, 0.63), Color(0.045, 0.25, 0.36)], [Color(0.045, 0.125, 0.20), Color(0.012, 0.035, 0.085)], [Color(0.52, 0.085, 0.10), Color(0.17, 0.008, 0.025)]]   ## of the haze at the top and far down: by day, at night, and red
const RUSH := 6.5         ## metres a second under water from which somebody draws bubbles behind them: nobody swims so fast, a dash and a plunge do
const NEAR := 26.0        ## metres in which bubbles are seen
const ROWS := 32          ## `diver` in river.gdshader
const HIPS := 0; const HEAD := 2; const SHINS := [7, 11]   ## joints of a body
var under := 0.0          ## 0: the eye is in the air, 1: under water
var w: World; var roof := MeshInstance3D.new(); var mat := ShaderMaterial.new(); var _wet := false; var _eye := Vector3.INF; var _rows := 0; var _said := 0.0; var _heads := {}   ## _heads: peer -> [where the head was, seconds to the next breath, below, how fast]

func _init(world: World) -> void:
	w = world; var q := PlaneMesh.new(); q.size = Vector2(5000, 5000); roof.mesh = q; mat.shader = load("res://shaders/under.gdshader"); mat.set_shader_parameter("noise_t", Mats.tex("noise")); roof.material_override = mat; roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; roof.visible = false; add_child(roof)
func _exit_tree() -> void: if under > 0.0: RenderingServer.global_shader_parameter_set("sunk", Vector4.ZERO)
## Is this place in open water? A cellar or a gallery may lie lower than any lake, but there the land is above it, and in a belly or a hold there is air.
func covers(c: Vector3) -> bool: return c.y < w.garden.level and not w.dry(c) and w.garden.level > -90.0 and not w.player.within and w.terrain.height(c.x, c.z) < c.y

func update(dt: float, c: Vector3) -> void:
	var now := covers(c); var far := _eye.distance_squared_to(c) > 9.0
	if now != _wet: _wet = now; if not far: _through(absf(c.y - _eye.y) / maxf(dt, 0.001))
	_eye = c; var was := under; under = move_toward(under, float(now), 1.0 if far else dt / QUICK)
	if under > 0.0 or was > 0.0: _show(c, was)
	if w.garden.level > -90.0: _bodies(dt, c)
func _through(speed: float) -> void:
	var t := Net.ms() * 0.001; if t - _said > 0.35: _said = t; Sfx.play("splash", null, clampf(0.16 + speed * 0.05, 0.2, 0.55), 1.0 if _wet else 1.12)

func _show(c: Vector3, was: float) -> void:
	Sfx.sink(under); roof.visible = under > 0.0
	if under <= 0.0: w.sky.sink(0.0); w.post_material.set_shader_parameter("sunk", 0.0); RenderingServer.global_shader_parameter_set("sunk", Vector4.ZERO); return
	var s := w.sky; var top: float = w.garden.level; var deep := clampf((top - c.y) / DUSK, 0.0, 1.0); var sun := s.sun.light_color.srgb_to_linear() * s.sun.light_energy; var to := s.sun.global_basis.z
	if was == 0.0: roof.position.y = top; mat.set_shader_parameter("flow_t", w.garden.wet_material.get_shader_parameter("flow_t")); w.fx.dust_for.bubble.set_shader_parameter("level", top)
	elif roof.position.y != top: roof.position.y = top; w.fx.dust_for.bubble.set_shader_parameter("level", top)
	var red: float = maxf(w.feature("plagues").view.red_at(Vector2(c.x, c.z)), smoothstep(0.62, 0.15, w.garden.nat.life_at(Vector2(c.x, c.z))) if w.fac.water == -INF else 0.0); var night := maxf(s.dark, s.gloom * 0.9); var hue := _hue(0, deep).lerp(_hue(1, deep), night).lerp(_hue(2, deep) * lerpf(1.0, 0.30, night), red)
	var lit := (1.0 - 0.75 * night) * (1.0 - 0.7 * maxf(s.rain, s.storm)); s.sink(under, hue, lerpf(SIGHT, SIGHT * 0.55, red), top, lerpf(0.85, 0.45, deep), Color(0.62, 1.0, 0.92).lerp(Color(1.0, 0.20, 0.16), red), Color(0.46, 0.74, 0.76).lerp(Color(0.80, 0.10, 0.10), red) * lerpf(1.0, 0.13, night))
	var e: float = s.env.background_energy_multiplier * lerpf(1.25, 1.0, night); var veil := Color.WHITE.lerp(Color(1.0, 0.16, 0.18), red); for q in [["zenith", s.zn_c.srgb_to_linear() * veil * e], ["horizon", s.hz_c.srgb_to_linear() * veil * e], ["sun", sun * veil * (1.0 - s.rain)], ["dusk", hue.srgb_to_linear()], ["sun_dir", to]]: mat.set_shader_parameter(q[0], q[1] if q[1] is Vector3 else Vector3(q[1].r, q[1].g, q[1].b))
	mat.set_shader_parameter("rain", w.garden.drops); RenderingServer.global_shader_parameter_set("sunk", Vector4(under, top, lit, 0.0)); _beams(to, lit)
static func _hue(i: int, deep: float) -> Color: return (HUES[i][0] as Color).lerp(HUES[i][1], sqrt(deep))
## What post.gdshader needs for the light that falls in from above: every place of the picture as a direction seen along the light, which is bent steeper by the water.
func _beams(sun: Vector3, lit: float) -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var l := Vector3(sun.x * 0.6, maxf(sun.y, 0.35), sun.z * 0.6).normalized(); var x := l.cross(Vector3(0, 0, 1)).normalized(); var y := l.cross(x); var b := cam.global_basis; var h := tan(deg_to_rad(cam.fov) * 0.5); var s := get_viewport().get_visible_rect().size; var v := h * s.x / maxf(s.y, 1.0)
	var of := func(d: Vector3) -> Vector3: return Vector3(d.dot(x), d.dot(y), d.dot(l))
	w.post_material.set_shader_parameter("sunk", under); w.post_material.set_shader_parameter("beams", lit); w.post_material.set_shader_parameter("sight", Basis(of.call(b.x * v), of.call(b.y * h), of.call(-b.z)))

## Whoever is below: their shape for the river's shader while you look down on them, and their bubbles while you are there too. Known from their pose and place alone.
func _bodies(dt: float, c: Vector3) -> void:
	var a := PackedVector4Array(); var top: float = w.garden.level; var nat: NativeFigures = w.figs.nat
	for id: int in w.ents.people:
		var p: Dictionary = w.ents.people[id]; var act: int = p.get("act", 0)
		if act != Figures.SWIM and act != Figures.DODGE or p.fig < 0 or p.get("vehicle", 0): _heads.erase(id); continue
		var head: Vector3 = nat.joint(p.fig, HEAD) * Vector3(0, 0.1, 0); if head.distance_squared_to(c) > 2500.0 or not covers(head): _heads.erase(id); continue
		if under <= 0.0:
			if a.size() < ROWS and head.y < top - 0.12: var hips: Vector3 = nat.joint(p.fig, HIPS).origin; var feet: Vector3 = ((nat.joint(p.fig, SHINS[0]) * Vector3(0, -0.3, 0)) + (nat.joint(p.fig, SHINS[1]) * Vector3(0, -0.3, 0))) * 0.5; a.append_array([_row(hips, 0.24), _row(head, 0.17), _row(hips, 0.24), _row(feet, 0.10)])
		elif head.distance_squared_to(c) < NEAR * NEAR: _breathe(id, head, act == Figures.DODGE, dt)
	if a.size() or _rows: _rows = a.size(); w.garden.wet_material.set_shader_parameter("divers", _rows); if _rows: a.resize(ROWS); w.garden.wet_material.set_shader_parameter("diver", a)
static func _row(at: Vector3, wide: float) -> Vector4: return Vector4(at.x, at.y, at.z, wide)
func _breathe(id: int, head: Vector3, dash: bool, dt: float) -> void:
	if not _heads.has(id): _heads[id] = [head, randf_range(0.3, 2.0), 0.0]; w.fx.burst("bubbles", head); return   # they have just come down through the surface, or you have
	var q: Array = _heads[id]; var way := head - (q[0] as Vector3); var fast := way.length() / maxf(dt, 0.001); q[0] = head; q[1] -= dt * (12.0 if dash or fast > RUSH and fast < 60.0 else 1.0)
	if dash and q[2] == 0.0: q[1] = 0.0
	q[2] = float(dash); if q[1] > 0.0: return
	q[1] = randf_range(1.8, 3.2); w.fx.burst("bubbles" if dash or fast > RUSH else "breath", head)
