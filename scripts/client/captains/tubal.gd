extends CaptainShow
## What is seen and heard of Tubal alone, see `CaptainShow`: the glow of the hot head and its light on his face, the fire on the floor and whether it meets
## your own feet, sparks behind his charge, the tongs in the air, and the water on the anvil.

const MOST := 48
var fires: Array = []   ## [x, z, metres, seconds left, seconds until it burns]
var hot := 0.0; var wet := 0.0; var bite := 0.0; var spit := 0.0; var who := 0; var knocks := 0; var poured := 0; var smoke := 0.0
var _mm: MultiMeshInstance3D; var _flame: MultiMeshInstance3D; var _light: OmniLight3D; var _tongs: MeshInstance3D; var _used := false

func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = c; return m
func _many(mesh: Mesh, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(i); return i
func _ready() -> void:
	var disc := CylinderMesh.new(); disc.top_radius = 1.0; disc.bottom_radius = 1.0; disc.height = 0.05; disc.radial_segments = 16; disc.rings = 1; disc.material = _glow(Color(0.85, 0.28, 0.05, 0.55)); _mm = _many(disc, MOST)
	var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 0.22; cone.height = 0.8; cone.radial_segments = 6; cone.rings = 1; cone.material = _glow(Color(1.0, 0.55, 0.12, 0.7)); _flame = _many(cone, MOST * 5)
	_light = OmniLight3D.new(); _light.light_color = Color(1.0, 0.45, 0.15); _light.light_energy = 3.0; _light.omni_range = 7.0; _light.visible = false; add_child(_light)
	var bar := BoxMesh.new(); bar.size = Vector3(0.5, 0.08, 1.1); bar.material = _glow(Color(1.0, 0.5, 0.2, 0.9)); _tongs = MeshInstance3D.new(); _tongs.mesh = bar; _tongs.visible = false; add_child(_tongs)

func anvil() -> Vector3:
	var p: Vector2 = Keeps.frame(w.terrain, "tubal") * (Keeps.things("tubal", "tubal_anvil")[0][1] as Vector2); return Vector3(p.x, w.terrain.height(p.x, p.y), p.y)
func on(a: Array) -> void:
	match a[0]:
		"hot": hot = a[1]
		"wet": wet = a[1]; poured += int(w != null and a[2] == w.my_id); if w: w.fx.burst("puff", anvil() + Vector3.UP); Sfx.play("gulp", anvil(), 0.8)
		"fire": fires.append([a[1], a[2], a[3], a[4], a[5]]); if fires.size() > MOST: fires.pop_front()
		"knock": knocks = a[1]; Sfx.play("clang", anvil(), 0.7 + 0.08 * knocks); if w: w.fx.sparks(anvil() + Vector3.UP, 12 + 2 * knocks)
		"over": fires = []; hot = 0.0; wet = 0.0; knocks = 0; poured = 0
func state(d: Dictionary) -> void: hot = d.get("h", 0.0); wet = d.get("w", 0.0); knocks = d.get("k", 0); fires = d.get("f", []).duplicate(true); poured = d.get("n", {}).get(w.my_id, 0) if w else 0
func gone(_c: Dictionary) -> void: fires = []; hot = 0.0; knocks = 0; poured = 0; _draw()
func smashed() -> bool: return knocks >= int(Data.CAPTAINS.tubal.knocks)
func pace(c: Dictionary) -> float: return float(Data.CAPTAINS.tubal.angry) if smashed() and (c.act.begins_with("beat") or c.act.begins_with("hot")) else 1.0
## By the anvil while he fights and it still stands.
func _by_anvil(far: float) -> bool: return f.list.has(who) and f.list[who].who == "tubal" and f.list[who].act != "fall" and not smashed() and w.player.pos.distance_to(anvil()) < far
func aim(dir: Vector3) -> Dictionary:
	if wet > 0.0 or w.player.dead or not _by_anvil(3.3): return {}
	var d := anvil() - w.player.pos; if Vector2(dir.x, dir.z).angle_to(Vector2(d.x, d.z)) ** 2 > 0.8: return {}
	if poured >= int(Data.CAPTAINS.tubal.pour): return {use = "", text = "No water left"}
	return {use = "pour", text = "Pour water on the anvil"}
func use(t: Dictionary) -> void: if t.use == "pour": ask(["water"])
## A slow blow that meets the anvil counts against it.
func blow(at: Vector3, way: Vector3) -> void:
	if w.player.act != Figures.HEAVY or not _by_anvil(3.6): return
	var d := anvil() - at; if Vector2(way.x, way.z).angle_to(Vector2(d.x, d.z)) ** 2 < 0.8: ask(["strike"])
func _passed(c: Dictionary, t0: float, at: float) -> bool: return t0 < at and c.t >= at
func begun(c: Dictionary, since: float) -> void:
	if since < 0.3 and c.act == "tongs": Sfx.play("cloth", c.at + Vector3.UP * 2.5, 0.6)
func step(c: Dictionary, t0: float, _dt: float) -> void:
	who = c.id; _used = true
	for n: Node3D in c.view._weapon:
		for m: Node3D in n.find_children("*", "MeshInstance3D", true, false):
			if m.name.begins_with("hot"): m.visible = hot > 0.0 and c.act != "fall"
			elif m.name.begins_with("cold"): m.visible = not (hot > 0.0 and c.act != "fall")
	_light.visible = hot > 0.0 and c.act != "fall"; if _light.visible: _light.position = c.view.reach(1.36) + Vector3.UP * 0.3
	var ahead := Vector3(-sin(c.yaw), 0.0, -cos(c.yaw))
	for h: float in c.hits:
		if not _passed(c, t0, h): continue
		if c.act == "tongs": Sfx.play("clang", c.at + ahead * 3.0 + Vector3.UP, 1.4)
		else: var end: Vector3 = c.at + ahead * 3.0; w.fx.burst("land", end); w.fx.sparks(end + Vector3.UP * 0.2, 16); Sfx.play("clang", end, 0.55); w.shake(0.4 * (1.0 - clampf(w.cam_pos().distance_to(end) / 30.0, 0.0, 1.0)))
	_tongs.visible = c.act == "tongs" and c.t > 0.75 and c.t < 1.3
	if _tongs.visible: _tongs.position = c.at + ahead * lerpf(0.5, 18.0, (c.t - 0.75) / 0.55) + Vector3.UP * 1.4; _tongs.rotation = Vector3(c.t * 17.0, c.yaw, 0.0)
	if c.act == "charge" and c.t > 0.5 and c.t < 1.8: var tip: Vector3 = c.view.reach(1.36); tip.y = w.terrain.height(tip.x, tip.z) + 0.1; w.fx.sparks(tip, 4)
	if c.act == "heat" and _passed(c, t0, 1.0): w.fx.burst("fire", anvil() + Vector3.UP); Sfx.play("clang", anvil(), 0.8)
	if c.act == "rung" and _passed(c, t0, 0.05): w.fx.sparks(anvil() + Vector3.UP, 30); Sfx.play("clang", anvil(), 1.6)
	if c.act == "rage" and _passed(c, t0, 1.6): w.shake(0.5); Sfx.play("explode", c.at, 0.5)
## Fire burns whether he does anything or not: it is judged here, on your own machine, for your own feet.
func _process(dt: float) -> void:
	if not _used and fires.is_empty(): return
	hot = maxf(0.0, hot - dt); wet = maxf(0.0, wet - dt); bite -= dt; spit -= dt
	for q: Array in fires: q[3] -= dt; q[4] -= dt
	fires = fires.filter(func(q): return q[3] > 0.0); _draw()
	if not w or not w.player: return
	if spit <= 0.0 and fires: spit = 0.12; var q: Array = fires[randi() % fires.size()]; w.fx.burst("fire", Vector3(q[0], w.terrain.height(q[0], q[1]) + 0.3, q[1]))
	var p: Vector3 = w.player.pos
	smoke -= dt
	if smashed() and smoke <= 0.0: smoke = 0.35; w.fx.burst("puff", anvil() + Vector3.UP * 0.9)   # it lies cracked open
	if bite > 0.0 or w.player.dead or Scene.running() or p.y - w.terrain.height(p.x, p.z) > 0.25: return
	for q: Array in fires:
		if q[4] <= 0.0 and Vector2(p.x - q[0], p.z - q[1]).length() <= q[2]:
			bite = 0.5; w._struck([float(Data.CAPTAINS.tubal.acts.fire.dmg), Vector2(q[0], q[1]), true, who, 0.0, 0.0, "tubal", "fire"]); return
func _draw() -> void:
	if not _mm: return
	var t := Time.get_ticks_msec() * 0.001; var n := 0
	for q: Array in fires:
		var at := Vector3(q[0], w.terrain.height(q[0], q[1]) + 0.06 if w else 0.06, q[1]); var k := clampf(q[3], 0.0, 1.0) * (1.0 if q[4] <= 0.0 else 0.35)
		_mm.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(q[2] * k, 1.0, q[2] * k)), at))
		for i in 5:
			var r: float = q[2] * (0.2 + 0.15 * i); var h := k * (0.7 + 0.4 * sin(t * 9.0 + i * 2.1 + n))
			_flame.multimesh.set_instance_transform(n * 5 + i, Transform3D(Basis.from_scale(Vector3(1.0, maxf(h, 0.01), 1.0)), at + Vector3(cos(i * 2.4 + n) * r, 0.4 * h, sin(i * 2.4 + n) * r)))
		n += 1
	_mm.multimesh.visible_instance_count = n; _flame.multimesh.visible_instance_count = n * 5
func warm(stand: Node3D) -> void:
	for mesh: Mesh in [_mm.multimesh.mesh, _flame.multimesh.mesh, _tongs.mesh]: var i := MeshInstance3D.new(); i.mesh = mesh; i.scale = Vector3.ONE * 0.02; stand.add_child(i)
	var l := _light.duplicate() as OmniLight3D; l.visible = true; stand.add_child(l)
