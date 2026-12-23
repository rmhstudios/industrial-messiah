class_name World
extends Node3D
## The client's view of one planet. Owns the views, routes server messages to them, runs the frame.

var terrain: Terrain; var spice: SpiceField; var fac: Factory; var claims: Array = []; var st := {}; var obj := [0, 0.0]; var crew := 0; var planet := 1; var my_id := 1
var tv := TerrainView.new(); var sky := SkyView.new(); var builds := BuildView.new(); var figs := Figures.new(); var fx := Fx.new(); var ents := EntView.new(); var player := Player.new(); var hud; var post := ColorRect.new(); var rt
var ambient: GPUParticles3D; var hurt := 0.0; var frame_ms := 0.0; var director = null; var _pm: ShaderMaterial; var steps := 0; var statics: Array = []   ## [model name, transform] of scenery, mirrored by the ray tracer

func setup(d: Dictionary) -> void:
	my_id = d.you; crew = d.crew; planet = d.planet; terrain = Terrain.of(d.seed); spice = SpiceField.new(terrain, Data.RESERVE * float(Data.CREWS[crew].reserve) * pow(1.7, planet - 1))
	spice.nat.load_amounts((d.amt as PackedByteArray).decompress(256 * 256 * 4, FileAccess.COMPRESSION_ZSTD).to_float32_array()); claims = d.stats.claims; st = d.stats; obj = d.obj; fac = Factory.new(self); fac.load_from(d.buildings)
	add_child(sky); add_child(tv); tv.setup(terrain, spice); add_child(figs); fx.w = self; add_child(fx); add_child(builds); builds.setup(fac, terrain); ents.w = self; add_child(ents); player.w = self; player.pos = d.pos; player.yaw = atan2(-d.pos.x, -d.pos.z) + PI; player.body_yaw = player.yaw; add_child(player); _scenery()
	var cl := CanvasLayer.new(); cl.layer = 0; add_child(cl); _pm = ShaderMaterial.new(); _pm.shader = load("res://shaders/post.gdshader"); post.material = _pm; post.set_anchors_preset(Control.PRESET_FULL_RECT); post.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(post)
	hud = load("res://scripts/client/hud.gd").new(); hud.w = self; add_child(hud); rt = RayTracing.new(); rt.w = self; add_child(rt)
	Net.message.connect(_on); Net.snapshot.connect(ents.snapshot); Net.belts.connect(builds.snapshot); Settings.changed.connect(_opts); _opts(); tv.update(player.pos, 0.0, true)
	sky.clock = st.clock; sky.update()
func _exit_tree() -> void:
	for c in [[Net.message, _on], [Net.snapshot, ents.snapshot], [Net.belts, builds.snapshot]]: if c[0].is_connected(c[1]): c[0].disconnect(c[1])
func _opts() -> void: post.visible = Settings.v.post > 0.0; _pm.set_shader_parameter("strength", Settings.v.post)

func cam_pos() -> Vector3: return get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else player.pos
func me() -> Dictionary: return ents.people.get(my_id, {})
func my_stat() -> Array:
	for p in st.get("players", []): if p[0] == my_id: return p
	return [my_id, "", 100.0, {}, 0.0, 0.0, 100.0]
func pack_load() -> int:
	var n := 0; var k: Dictionary = my_stat()[3]
	for i in k: n += k[i]
	return n
func cant_afford(cost: Dictionary, n := 1) -> String:
	for k in cost: if st.storage.get(k, 0) < cost[k] * n: return "Needs %d %s" % [cost[k] * n, Data.ITEMS[k].name.to_lower()]
	return ""
func shake(v: float) -> void: player.trauma = minf(1.0, player.trauma + v)

func _scenery() -> void:
	# ore veins, landmarks and boulders. Boulders share three MultiMeshes per region.
	for o in terrain.ores:
		var n := Mats.node("veins"); var c: Color = Data.ITEMS[o.item].color; for m in n.get_children(): for i in m.mesh.get_surface_count(): if m.mesh.surface_get_material(i) == Mats.slot("white"): var q: ShaderMaterial = Mats.slot("white").duplicate(); q.set_shader_parameter("tint", c); q.set_shader_parameter("metallic", 0.55); q.set_shader_parameter("rough", 0.45); q.set_shader_parameter("dust", 0.25); m.set_surface_override_material(i, q)
		n.position = terrain.at(o.pos); n.rotation.y = o.pos.x; add_child(n); statics.append(["veins", n.transform])
	for k in ["duck", "pyramid", "box", "monkey"]: var n := Mats.node(k); n.position = terrain.at(terrain.landmarks[k]); n.rotation.y = 0.7; add_child(n); statics.append([k, n.transform])
	var sign := Label3D.new(); sign.text = "23,426 BRICKS\n(we counted)"; sign.font_size = 48; sign.pixel_size = 0.004; sign.position = terrain.at(terrain.landmarks.pyramid) + Vector3(0, 0.55, 2.1); sign.modulate = Color(0.2, 0.12, 0.06); sign.visibility_range_end = 30.0; add_child(sign)
	var rng := RandomNumberGenerator.new(); rng.seed = terrain.seed; var lists := {}
	for i in 5200:
		var p := Vector2(rng.randf_range(-930, 930), rng.randf_range(-930, 930)); var near := false
		if not terrain.is_rock(p.x, p.y): for a in [[9, 0], [-9, 0], [0, 9], [0, -9]]: if terrain.is_rock(p.x + a[0], p.y + a[1]): near = true
		if not near or p.length() < 60.0 and rng.randf() < 0.7: continue
		var kind := 1 + rng.randi() % 2 if rng.randf() < 0.93 else 3; var s := rng.randf_range(0.25, 1.3) * (1.0 if kind < 3 else 0.9); var key := "%d,%d,%d" % [kind, floori(p.x / 256.0), floori(p.y / 256.0)]
		if not lists.has(key): lists[key] = []
		lists[key].append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * s), terrain.at(p) - Vector3.UP * 0.25 * s))
	for k in lists:
		var mi := Mats.multi(Mats.model("rock" + String(k).get_slice(",", 0))[0].mesh, lists[k].size()); for i in lists[k].size(): mi.multimesh.set_instance_transform(i, lists[k][i]); statics.append(["rock" + String(k).get_slice(",", 0), lists[k][i]]); mi.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
		mi.multimesh.visible_instance_count = lists[k].size(); mi.visibility_range_end = 700.0; add_child(mi)
	ambient = fx.emitter("thin", 110, fx.proc(5.0, 3.2, Vector2(3, 8), Vector3(0.86, 0.02, 0.51), 9.0, Vector3(34, 0.6, 34), Vector3(0.6, 0.0, 0.3), 2.2, 0.55), 5.0); ambient.visibility_aabb = AABB(Vector3(-90, -20, -90), Vector3(180, 60, 180)); ambient.local_coords = false; add_child(ambient)

func foot(p: Vector3, yaw: float, spd: float) -> void:
	steps += 1; var g := terrain.height(p.x, p.z); if terrain.is_rock(p.x, p.z) or p.y > g + 0.2: Sfx.play("step_rock", p, 0.5); return
	tv.stamp(p, yaw, 0.10, 0.19, 0.075 if spd > 5.0 else 0.055, 0.028); fx.burst("step" if spd > 5.0 else "puff", p); Sfx.play("step_sand", p, 0.45 if spd < 3.0 else 0.8)

func _on(m: String, d: Variant) -> void:
	match m:
		"state": st = d; claims = d.claims
		"active": builds.set_active(d)
		"spice": spice.nat.apply_tints(d); tv.set_spice(spice)
		"badd":
			var b := fac.add(d[1], d[2], d[3], d[0]); b.hp = d[4]; if d[5] != "": fac.set_recipe(b, d[5])
			if d[6] != "": b.filter = d[6]
			builds.added(b); var c := terrain.at(b.center()); if c.distance_to(player.pos) < 150.0: fx.burst("land" if b.size < 3 else "blast", c); Sfx.play("build", c, 0.6 + b.size * 0.1); tv.scuff(c, b.size * 2.2, 0.9)
		"bupd":
			var b: Factory.B = fac.all.get(d[0]); if b: if b.rot != d[1]: fac.set_rot(b, d[1])
			if b: b.hp = d[2]; b.recipe = d[3]; b.filter = d[4]; builds.touch(b); builds.around(b.pos)
		"bdel":
			var b: Factory.B = fac.all.get(d[0]); if b: var c := terrain.at(b.center()); builds.removed(b); fac.remove(b); fx.burst("blast" if d[1] or b.size > 1 else "land", c); Sfx.play("explode" if d[1] else "unbuild", c)
			if b and d[1]: fx.burst("smoke", terrain.at(b.center())); fx.flash(terrain.at(b.center()) + Vector3.UP * 2.0, Color(1, 0.5, 0.2), 9.0, 22.0, 0.4)
		"drive": player.enter(d[0], d[1], d[2]); Sfx.play("hatch", player.pos)
		"ride": player.worm = d; if d == 0: player.vel = Vector3.UP * 7.0; player.grounded = false; player.set_build("")
		"hurt": hurt = minf(1.0, hurt + d[0] * 0.02); shake(0.35); Sfx.play("hurt", player.pos)
		"died": player.dead = true; player.set_build("")
		"spawn": player.dead = false; player.pos = d; player.vel = Vector3.ZERO
		"obj": obj = d
		"ach": if Settings.unlock(d): hud.achievement(d); Sfx.play("ach")
		"fx": _fx(d[0], d[1], d[2])
	hud.on_message(m, d)

func _fx(n: String, p: Vector3, x: Variant) -> void:
	match n:
		"swing": pass
		"hit": fx.sparks(p, 12); Sfx.play("hit", p); if ents.view.has(x): ents.view[x].flash = 1.0
		"death": ents.died(x[0], x[1], p, x[2]); fx.burst("land", p); Sfx.play("fall", p)
		"parry": fx.sparks(p + Vector3.UP * 1.3, 30); fx.flash(p + Vector3.UP, Color(1, 0.9, 0.6), 5.0, 9.0, 0.2); Sfx.play("parry", p); shake(0.3)
		"block": fx.sparks(p + Vector3.UP * 1.2, 10); Sfx.play("clang", p)
		"shield": fx.flash(p + Vector3.UP, Color(0.3, 0.6, 1.0), 2.5, 5.0, 0.18); Sfx.play("shield", p)
		"dart": fx.beam(p, x, Color(1.0, 0.75, 0.4), 0.015, 0.10); Sfx.play("dart", p)
		"tracer": fx.beam(p, x, Color(1.0, 0.5, 0.2), 0.04, 0.12); fx.flash(p, Color(1, 0.6, 0.3), 4.0, 9.0, 0.10); fx.sparks(x, 8); Sfx.play("dart", p, 0.7)
		"harpoon": fx.beam(p, x, Color(1.6, 1.3, 0.9), 0.07, 0.5); Sfx.play("harpoon", p); shake(0.1)
		"bash": fx.burst("land", p); fx.sparks(p, 8); Sfx.play("clang", p)
		"explode": fx.burst("blast", p); fx.burst("smoke", p); fx.flash(p + Vector3.UP, Color(1, 0.55, 0.2), 14.0, 28.0, 0.35); Sfx.play("explode", p); shake(0.5)
		"chip": fx.sparks(p + Vector3.UP * 0.4, 6); Sfx.play("chip", p)
		"wormsign": Sfx.play("wormsign", p, 1.0)
		"emerge": fx.burst("worm", p); fx.burst("worm", p + Vector3(6, 0, 3)); Sfx.play("worm_roar", p, 1.2); shake(1.0 - clampf(cam_pos().distance_to(p) / 300.0, 0.0, 1.0)); tv.scuff(p, 26.0, 1.0); tv.stamp(p, 0.0, 9.0, 9.0, 0.6, 0.4)
		"worm_death": fx.burst("worm", p); Sfx.play("worm_roar", p, 1.0)
		"eaten": fx.burst("worm", p); fx.burst("smoke", p); Sfx.play("explode", p); shake(0.8)
		"carryall": Sfx.play("thopter", p, 1.0)
		"horn": Sfx.play("horn")
		"research": Sfx.play("research")
		"objective": Sfx.play("objective")
		"charter": Sfx.play("objective")
		"launch": fx.burst("land", p); Sfx.play("catapult", p)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec(); dt = minf(dt, 0.1)
	sky.clock = fmod(sky.clock + dt / 1440.0, 1.0); var target: float = st.clock; if absf(angle_difference(sky.clock * TAU, target * TAU)) > 0.02: sky.clock = target
	sky.storm = lerpf(sky.storm, st.storm, dt * 0.5); sky.update(); tv.storm = sky.storm
	if director: director.tick(dt)
	ents.update(dt); player.tick(dt); var c := cam_pos(); builds.update(dt, c); figs.update(dt, c); tv.update(c, dt); fx.update(dt); ambient.global_position = Vector3(c.x, terrain.height(c.x, c.z) + 0.4, c.z) - get_viewport().get_camera_3d().global_basis.z * 14.0
	ambient.amount_ratio = clampf(0.45 + sky.storm, 0.0, 1.0); hurt = maxf(0.0, hurt - dt * 0.8); _pm.set_shader_parameter("hurt", maxf(hurt, 0.55 * (1.0 - my_stat()[2] / 100.0) - 0.25)); _pm.set_shader_parameter("veil", sky.storm * 0.35)
	Sfx.scene(self, dt); frame_ms = lerpf(frame_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
