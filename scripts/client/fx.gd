class_name Fx
extends Node3D
## Dust, sparks, tracers and the other short lived things. Particles run on the GPU and share a few materials.

var w; var _dust := {}; var _pool := {}; var quad := QuadMesh.new(); var beams: Array = []; var lights: Array = []

func _ready() -> void:
	quad.size = Vector2(1, 1)
	for k in [["soft", 0.62, Color(1, 1, 1)], ["thin", 0.30, Color(1, 1, 1)], ["smoke", 0.55, Color(0.33, 0.30, 0.28)], ["spice", 0.6, Color(1.0, 0.52, 0.25)]]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/dust.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); m.set_shader_parameter("density", k[1]); m.set_shader_parameter("tint", k[2]); _dust[k[0]] = m
	var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.vertex_color_use_as_albedo = true; s.albedo_color = Color(6, 2.6, 0.8); s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.billboard_keep_scale = true; _dust.spark = s
	Settings.changed.connect(func(): for k in ["soft", "thin", "smoke", "spice"]: _dust[k].set_shader_parameter("soft", Settings.v.soft)); Settings.changed.emit()

## life s, size m, vel m/s range, up bias, spread deg, box emission half extents, gravity
func proc(life: float, size: float, vel: Vector2, dir: Vector3, spread: float, box: Vector3, grav: Vector3, grow := 2.4, alpha := 1.0) -> ParticleProcessMaterial:
	var p := ParticleProcessMaterial.new(); p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; p.emission_box_extents = box; p.direction = dir; p.spread = spread; p.initial_velocity_min = vel.x; p.initial_velocity_max = vel.y; p.gravity = grav; p.damping_min = 0.8; p.damping_max = 1.8
	p.scale_min = size * 0.6; p.scale_max = size * 1.4; p.angle_min = 0; p.angle_max = 360; p.lifetime_randomness = 0.4
	var c := Curve.new(); c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(1, 1.0)); c.max_value = 1.0; var ct := CurveTexture.new(); ct.curve = c; p.scale_curve = ct; p.scale_min *= grow; p.scale_max *= grow
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.0)); g.set_color(1, Color(1, 1, 1, 0.0)); g.add_point(0.12, Color(1, 1, 1, alpha)); g.add_point(0.5, Color(1, 1, 1, alpha * 0.55)); var gt := GradientTexture1D.new(); gt.gradient = g; p.color_ramp = gt; return p
func emitter(mat: String, amount: int, p: ParticleProcessMaterial, life: float) -> GPUParticles3D:
	var e := GPUParticles3D.new(); e.amount = maxi(1, int(amount * maxf(0.05, Settings.v.particles))); e.lifetime = life; e.process_material = p; e.draw_pass_1 = quad; e.material_override = _dust[mat]; e.visibility_aabb = AABB(Vector3(-25, -10, -25), Vector3(50, 40, 50)); e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.fixed_fps = 0; e.interpolate = false; return e

const BURSTS := {
	puff = ["thin", 5, 0.9, 0.22, Vector2(0.3, 0.9), Vector3.UP, 70.0, Vector3(0.1, 0.02, 0.1), Vector3(0.3, -0.2, 0.1), 2.2], step = ["thin", 7, 1.1, 0.30, Vector2(0.5, 1.4), Vector3.UP, 60.0, Vector3(0.12, 0.02, 0.12), Vector3(0.4, -0.3, 0.2), 2.4], land = ["soft", 26, 1.8, 0.7, Vector2(1.5, 4.0), Vector3(0, 0.25, 0), 85.0, Vector3(0.3, 0.05, 0.3), Vector3(0.4, -0.3, 0.2), 2.6],
	blast = ["soft", 60, 3.2, 1.8, Vector2(3, 10), Vector3.UP, 75.0, Vector3(0.8, 0.2, 0.8), Vector3(0.6, -1.0, 0.3), 2.8], worm = ["soft", 170, 6.0, 5.5, Vector2(6, 24), Vector3.UP, 58.0, Vector3(6, 0.5, 6), Vector3(0.8, -4.0, 0.5), 2.6], smoke = ["smoke", 30, 2.6, 1.0, Vector2(1, 4), Vector3.UP, 60.0, Vector3(0.5, 0.3, 0.5), Vector3(0.4, 0.8, 0.2), 2.8], spice = ["spice", 14, 1.2, 0.3, Vector2(0.5, 1.8), Vector3.UP, 60.0, Vector3(0.15, 0.02, 0.15), Vector3(0.3, -0.6, 0.2), 2.4]}
func burst(kind: String, at: Vector3) -> void:
	if Settings.v.particles < 0.05 or (w and w.cam_pos().distance_to(at) > 420.0): return
	if not _pool.has(kind): _pool[kind] = []
	var e: GPUParticles3D = null
	for x in _pool[kind]: if not x.emitting and Time.get_ticks_msec() > x.get_meta("free", 0): e = x; break
	if e == null:
		var limit := 24 if kind in ["puff", "step"] else 8
		if _pool[kind].size() >= limit: e = _pool[kind][randi() % limit]
		else:
			var b: Array = BURSTS[kind]; e = emitter(b[0], b[1], proc(b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9]), b[2]); e.one_shot = true; e.explosiveness = 0.92 if kind != "worm" else 0.7; e.emitting = false; if kind == "worm": e.visibility_aabb = AABB(Vector3(-80, -20, -80), Vector3(160, 140, 160))
			add_child(e); _pool[kind].append(e)
	e.global_position = at; e.set_meta("free", Time.get_ticks_msec() + int(e.lifetime * 1000)); e.restart(); e.emitting = true
func sparks(at: Vector3, n := 14) -> void:
	if Settings.v.particles < 0.05: return
	var key := "spark"; if not _pool.has(key): _pool[key] = []
	var e: GPUParticles3D = null
	if _pool[key].size() >= 10: e = _pool[key].pop_front()
	else:
		var p := proc(0.35, 0.035, Vector2(3, 8), Vector3.UP, 80.0, Vector3.ONE * 0.05, Vector3(0, -12, 0), 1.0); e = emitter("spark", n, p, 0.35); e.one_shot = true; e.explosiveness = 1.0; add_child(e)
	_pool[key].append(e); e.global_position = at; e.restart(); e.emitting = true; flash(at, Color(1, 0.6, 0.25), 2.0, 5.0, 0.12)
func flash(at: Vector3, c: Color, energy: float, r: float, t: float) -> void:
	if lights.size() > 10: return
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = energy; l.omni_range = r; add_child(l); l.global_position = at; lights.append([l, t, t, energy])
func beam(a: Vector3, b: Vector3, c: Color, r := 0.02, t := 0.12) -> void:
	var m := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = r; cy.bottom_radius = r; cy.height = 1.0; cy.radial_segments = 5; cy.rings = 1; m.mesh = cy; var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.albedo_color = c; m.material_override = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	var d := b - a; if d.length() < 0.05: m.queue_free(); return
	var y := d.normalized(); var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized(); m.global_transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5); beams.append([m, t, t, s, c])
func update(dt: float) -> void:
	for i in range(beams.size() - 1, -1, -1):
		var q: Array = beams[i]; q[1] -= dt; q[3].albedo_color = q[4] * maxf(0.0, q[1] / q[2]); if q[1] <= 0.0: q[0].queue_free(); beams.remove_at(i)
	for i in range(lights.size() - 1, -1, -1):
		var q: Array = lights[i]; q[1] -= dt; q[0].light_energy = q[3] * maxf(0.0, q[1] / q[2]); if q[1] <= 0.0: q[0].queue_free(); lights.remove_at(i)
