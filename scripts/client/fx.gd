class_name Fx
extends Node3D
## Dust, sparks, tracers and the other short lived things. Particles run on the GPU and share a few materials.

var w; var dust_for := {}; var _pool := {}; var quad := QuadMesh.new(); var beams: Array = []; var lights: Array = []

func _ready() -> void:
	_pools()
	quad.size = Vector2(1, 1)
	for k in [["soft", 0.50, Color(0.93, 0.76, 0.70)], ["thin", 0.30, Color(0.96, 0.86, 0.78)], ["smoke", 0.55, Color(0.33, 0.30, 0.28)], ["spice", 0.6, Color(1.0, 0.52, 0.25)], ["fire", 1.0, Color(0.10, 0.085, 0.075)], ["ink", 0.95, Color(0.045, 0.004, 0.016)], ["soil", 0.95, Color(0.60, 0.40, 0.36)], ["clod", 1.6, Color(0.30, 0.17, 0.19)]]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/dust.gdshader"); m.set_shader_parameter("noise_t", Mats.tex("noise")); m.set_shader_parameter("density", k[1]); m.set_shader_parameter("tint", k[2]); dust_for[k[0]] = m
	dust_for.fire.set_shader_parameter("glow", 11.0); var pm := ShaderMaterial.new(); pm.shader = load("res://shaders/petal.gdshader"); dust_for.petal = pm
	var blossom := pm.duplicate(); blossom.set_shader_parameter("torn", 0.0); dust_for.blossom = blossom; var leaf := pm.duplicate(); leaf.set_shader_parameter("torn", 1.0); dust_for.leaf = leaf; var mo := ShaderMaterial.new(); mo.shader = load("res://shaders/mote.gdshader"); dust_for.mote = mo; var dr := ShaderMaterial.new(); dr.shader = load("res://shaders/drop.gdshader"); dust_for.water = dr; var bu := dr.duplicate(); bu.set_shader_parameter("air", 1.0); dust_for.bubble = bu
	var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.vertex_color_use_as_albedo = true; s.albedo_color = Color(6, 2.6, 0.8); var dg := Gradient.new(); dg.set_color(0, Color.WHITE); dg.set_color(1, Color(1, 1, 1, 0)); dg.set_offset(0, 0.35); dg.set_offset(1, 0.95); var dt := GradientTexture2D.new(); dt.gradient = dg; dt.width = 32; dt.height = 32; dt.fill = GradientTexture2D.FILL_RADIAL; dt.fill_from = Vector2(0.5, 0.5); dt.fill_to = Vector2(1.0, 0.5); s.albedo_texture = dt; s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.billboard_keep_scale = true; dust_for.spark = s
	Settings.changed.connect(func(): for k in ["soft", "thin", "smoke", "spice", "fire", "soil", "clod"]: dust_for[k].set_shader_parameter("soft", Settings.v.soft)); Settings.changed.connect(_emitters); _emitters(); Settings.changed.emit()

## life s, size m, vel m/s range, up bias, spread deg, box emission half extents, gravity
func proc(_life: float, size: float, vel: Vector2, dir: Vector3, spread: float, box: Vector3, grav: Vector3, grow := 2.4, alpha := 1.0) -> ParticleProcessMaterial:
	var p := ParticleProcessMaterial.new(); p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; p.emission_box_extents = box; p.direction = dir; p.spread = spread; p.initial_velocity_min = vel.x; p.initial_velocity_max = vel.y; p.gravity = grav; p.damping_min = 0.8; p.damping_max = 1.8
	p.scale_min = size * 0.6; p.scale_max = size * 1.4; p.angle_min = 0; p.angle_max = 360; p.lifetime_randomness = 0.4
	var c := Curve.new(); c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(1, 1.0)); c.max_value = 1.0; var ct := CurveTexture.new(); ct.curve = c; p.scale_curve = ct; p.scale_min *= grow; p.scale_max *= grow
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.0)); g.set_color(1, Color(1, 1, 1, 0.0)); g.add_point(0.12, Color(1, 1, 1, alpha)); g.add_point(0.5, Color(1, 1, 1, alpha * 0.55)); var gt := GradientTexture1D.new(); gt.gradient = g; p.color_ramp = gt; return p
func emitter(mat: String, amount: int, p: ParticleProcessMaterial, life: float) -> GPUParticles3D:
	var e := GPUParticles3D.new(); e.amount = maxi(1, int(amount * maxf(0.05, Settings.v.particles))); e.lifetime = life; e.process_material = p; e.draw_pass_1 = quad; e.material_override = dust_for[mat]; e.visibility_aabb = AABB(Vector3(-25, -10, -25), Vector3(50, 40, 50)); e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.fixed_fps = 0; e.interpolate = false; return e

const BURSTS := {
	soul = ["blossom", 130, 3.4, 0.27, Vector2(0.4, 3.0), Vector3.UP, 42.0, Vector3(0.28, 0.75, 0.28), Vector3(0.35, 0.55, 0.15), 1.0], shatter = ["ink", 46, 1.1, 0.24, Vector2(2.0, 8.5), Vector3.UP, 85.0, Vector3(0.2, 0.6, 0.2), Vector3(0.0, -2.2, 0.0), 2.4],
	ink = ["ink", 22, 0.7, 0.16, Vector2(1.5, 6.5), Vector3.UP, 75.0, Vector3(0.12, 0.2, 0.12), Vector3(0.0, -4.5, 0.0), 2.6],
	splash = ["water", 26, 0.75, 0.055, Vector2(1.0, 3.3), Vector3.UP, 50.0, Vector3(0.10, 0.02, 0.10), Vector3(0.0, -9.8, 0.0), 1.0], dye = ["water", 14, 0.75, 0.055, Vector2(0.5, 1.65), Vector3.UP, 50.0, Vector3(0.10, 0.02, 0.10), Vector3(0.0, -9.8, 0.0), 1.0], spray = ["water", 7, 0.5, 0.040, Vector2(0.7, 2.0), Vector3.UP, 60.0, Vector3(0.08, 0.02, 0.08), Vector3(0.0, -9.8, 0.0), 1.0], drip = ["water", 1, 0.6, 0.034, Vector2(0.0, 0.15), Vector3.DOWN, 30.0, Vector3(0.02, 0.02, 0.02), Vector3(0.0, -9.8, 0.0), 1.0],
	bubbles = ["bubble", 26, 1.7, 0.045, Vector2(0.4, 2.2), Vector3.UP, 75.0, Vector3(0.22, 0.22, 0.22), Vector3(0.0, 1.5, 0.0), 1.0], breath = ["bubble", 7, 2.2, 0.036, Vector2(0.2, 0.7), Vector3.UP, 35.0, Vector3(0.05, 0.03, 0.05), Vector3(0.0, 1.4, 0.0), 1.0],
	nibble = ["leaf", 7, 2.6, 0.13, Vector2(0.1, 0.7), Vector3.UP, 80.0, Vector3(1.2, 0.3, 1.2), Vector3(0.1, -1.6, 0.1), 1.0], puff = ["thin", 5, 0.9, 0.22, Vector2(0.3, 0.9), Vector3.UP, 70.0, Vector3(0.1, 0.02, 0.1), Vector3(0.3, -0.2, 0.1), 2.2], step = ["thin", 7, 1.1, 0.30, Vector2(0.5, 1.4), Vector3.UP, 60.0, Vector3(0.12, 0.02, 0.12), Vector3(0.4, -0.3, 0.2), 2.4], land = ["soft", 26, 1.8, 0.7, Vector2(1.5, 4.0), Vector3(0, 0.25, 0), 85.0, Vector3(0.3, 0.05, 0.3), Vector3(0.4, -0.3, 0.2), 2.6],
	fire = ["fire", 44, 2.4, 1.3, Vector2(2.5, 9), Vector3.UP, 68.0, Vector3(0.7, 0.4, 0.7), Vector3(0.4, 2.2, 0.2), 2.8], blast = ["soft", 60, 3.2, 1.8, Vector2(3, 10), Vector3.UP, 75.0, Vector3(0.8, 0.2, 0.8), Vector3(0.6, -1.0, 0.3), 2.8], worm = ["soil", 90, 2.6, 4.2, Vector2(3, 13), Vector3.UP, 78.0, Vector3(6, 0.4, 6), Vector3(0.6, -7.0, 0.4), 2.0], clod = ["clod", 80, 2.4, 1.9, Vector2(8, 24), Vector3.UP, 38.0, Vector3(5, 0.4, 5), Vector3(0, -19.0, 0), 1.0], bloom = ["petal", 420, 5.5, 1.35, Vector2(6, 26), Vector3.UP, 52.0, Vector3(6, 0.5, 6), Vector3(0.8, -8.0, 0.5), 1.0], petals = ["petal", 60, 3.6, 0.34, Vector2(1.5, 6.0), Vector3.UP, 70.0, Vector3(0.7, 0.6, 0.7), Vector3(0.5, -2.6, 0.3), 1.0], smoke = ["smoke", 30, 2.6, 1.0, Vector2(1, 4), Vector3.UP, 60.0, Vector3(0.5, 0.3, 0.5), Vector3(0.4, 0.8, 0.2), 2.8], spice = ["spice", 14, 1.2, 0.3, Vector2(0.5, 1.8), Vector3.UP, 60.0, Vector3(0.15, 0.02, 0.15), Vector3(0.3, -0.6, 0.2), 2.4]}
func burst(kind: String, at: Vector3) -> void:
	if Settings.v.particles < 0.05 or (w and w.cam_pos().distance_to(at) > 420.0): return
	_fire(kind, at); for k in {worm = ["clod", "bloom"], blast = ["petals"]}.get(kind, []): _fire(k, at)   # earth, clods and flowers, each falling in its own time
func sparks(at: Vector3, n := 14) -> void:
	if Settings.v.particles >= 0.05: _pool.spark[0].amount_ratio = minf(1.0, n / 30.0); _fire("spark", at); flash(at, Color(1, 0.6, 0.25), 2.0, 5.0, 0.12)
## The emitter that has been idle longest.
func _fire(kind: String, at: Vector3) -> void: var L: Array = _pool[kind]; var e: GPUParticles3D = L.pop_front(); L.append(e); e.position = at; e.restart(); e.emitting = true

## Every burst that can happen is made while loading. Emitters of a kind share one material.
var _made := -1.0
func _emitters() -> void:
	if _made == Settings.v.particles: return
	_made = Settings.v.particles; for k in _pool: for e in _pool[k]: e.queue_free()
	_pool = {spark = []}; var sp := proc(0.35, 0.035, Vector2(3, 8), Vector3.UP, 80.0, Vector3.ONE * 0.05, Vector3(0, -12, 0), 1.0); for i in 10: _pool.spark.append(_shot(emitter("spark", 30, sp, 0.35), 1.0))
	for kind in BURSTS:
		var b: Array = BURSTS[kind]; var p := proc(b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9]); _pool[kind] = []
		for i in ({puff = 24, step = 24, fire = 16, splash = 14, spray = 20, drip = 24, bubbles = 14, breath = 12}.get(kind, 8)): var e := _shot(emitter(b[0], b[1], p, b[2]), {worm = 0.8, clod = 0.8, bloom = 0.8, bubbles = 0.7, breath = 0.55}.get(kind, 0.92)); _pool[kind].append(e); if kind in ["worm", "clod", "bloom"]: e.visibility_aabb = AABB(Vector3(-80, -20, -80), Vector3(160, 140, 160))
func _shot(e: GPUParticles3D, x: float) -> GPUParticles3D: e.emitting = false; e.one_shot = true; e.explosiveness = x; add_child(e); return e
## Lights and beams are made once and lent out: creating them in the middle of a fight costs frames.
func flash(at: Vector3, c: Color, energy: float, r: float, t: float) -> void:
	var q: Array = []; for x in lights: if x[1] <= 0.0: q = x; break
	if q.is_empty(): return
	var l: OmniLight3D = q[0]; l.light_color = c; l.light_energy = energy; l.omni_range = r; l.position = at; l.visible = true; q[1] = t; q[2] = t; q[3] = energy
func beam(a: Vector3, b: Vector3, c: Color, r := 0.02, t := 0.12) -> void:
	var d := b - a; if d.length() < 0.05: return
	var q: Array = beams[0]; for x in beams: if x[1] < q[1]: q = x
	var y := d.normalized(); var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized(); q[0].transform = Transform3D(Basis(x * r, d, x.cross(y) * r), (a + b) * 0.5); q[0].visible = true; q[1] = t; q[2] = t; q[4] = c; q[3].albedo_color = c
func _pools() -> void:
	for i in 10: var l := OmniLight3D.new(); l.visible = false; add_child(l); lights.append([l, 0.0, 1.0, 0.0])
	var cy := CylinderMesh.new(); cy.top_radius = 1.0; cy.bottom_radius = 1.0; cy.height = 1.0; cy.radial_segments = 5; cy.rings = 1
	for i in 32:
		var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var m := MeshInstance3D.new(); m.mesh = cy; m.material_override = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); beams.append([m, 0.0, 1.0, s, Color.WHITE])
func update(dt: float) -> void:
	for q in beams: if q[1] > 0.0: q[1] -= dt; q[3].albedo_color = q[4] * maxf(0.0, q[1] / q[2]); q[0].visible = q[1] > 0.0
	for q in lights: if q[1] > 0.0: q[1] -= dt; q[0].light_energy = q[3] * maxf(0.0, q[1] / q[2]); q[0].visible = q[1] > 0.0
