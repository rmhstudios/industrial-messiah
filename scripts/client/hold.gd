class_name Hold
extends Node3D
## The hold of the ark once the door is shut: everybody on a bench, what they took along in its stalls, two lanterns, and after forty days in the dark the
## dove. It hangs far under the ark, so places stay right for voices, and is closed on all sides. All that moves in it follows from the hour alone:
## whoever comes later sees the same.

const DEEP := -400.0; const TALL := 1.8                ## where its floor lies, and how large at most what stands in a stall is
const SITS := Vector3(0.15, -0.1, -0.7); const BIG := 2.3   ## where the dove sits, and how much bigger than life she is
const WARM := Color(1.0, 0.72, 0.42); const DAY := Color(1.0, 0.93, 0.76)
const LINE := Vector2(1.0, 4.0); const OPEN := Vector2(3.2, 4.6); const COMES := 4.8; const LANDS := 1.4    ## seconds of the new light: the line under the ridge, the shutters, the dove and how long she flies
const FALLS := Vector2(0.45, 1.18); const FILLS := Vector2(1.0, 2.7)   ## seconds after the ark has landed: the door falls outwards, as one hears it in ark_door, and the light takes the whole picture
var w: World; var in_ := false; var _t := 0.0
var _model: Node3D; var _seats := []; var _stalls := []; var _lamps: Array[OmniLight3D] = []; var _day := SpotLight3D.new(); var _glow := OmniLight3D.new(); var _shine := OmniLight3D.new(); var _dove: Node3D; var _load := Node3D.new(); var _key := 0; var _sky := StandardMaterial3D.new()   ## _sky: what is seen between two planks
func _init(world: World) -> void: w = world; visible = false
func _ready() -> void:
	_model = Mats.node("ark_hold"); add_child(_model); for m: MeshInstance3D in _model.get_children(): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seats = Ark.places("ark_hold", "seat"); _stalls = Ark.places("ark_hold", "stall")
	for i in 2: var l := OmniLight3D.new(); l.light_color = WARM; l.omni_range = 9.0; l.omni_attenuation = 1.3; l.light_specular = 0.3; l.shadow_enabled = false; l.position.y = -2.75; _model.get_node("lantern%d" % (i + 1)).add_child(l); _lamps.append(l)
	var out := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = Vector3(40, 30, 50); box.flip_faces = true; _sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; box.material = _sky; out.mesh = box; out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(out)
	_day.light_color = DAY; _day.spot_range = 17.0; _day.spot_angle = 17.0; _day.spot_attenuation = 0.5; _day.spot_angle_attenuation = 1.4; _day.shadow_enabled = false; _day.position = Vector3(0, 5.0, -8.2); _day.rotation.x = -0.65; _day.rotation.y = PI; add_child(_day)
	_glow.light_color = DAY; _glow.omni_range = 16.0; _glow.omni_attenuation = 0.8; _glow.shadow_enabled = false; _glow.position = Vector3(0, 3.0, -5.6); add_child(_glow)
	_shine.light_color = Color(0.92, 0.95, 1.0); _shine.omni_range = 1.9; _shine.omni_attenuation = 0.6; _shine.light_energy = 2.6; _shine.light_specular = 0.0; _shine.shadow_enabled = false; add_child(_shine)   # by her alone: white in all that brown
	_dove = Mats.node("dove_leaf"); add_child(_dove); add_child(_load); show_at(Flood.DARK, 0.0)

## Behind the lid: you are down there. The lanterns give the light, not the crew.
func enter(at: Vector2, yaw: float, rows: Array) -> void:
	in_ = true; visible = true; transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, DEEP, at.y)); stow(rows)
	var p := w.player; p.within = true; p.view.own_blend = 1.0; p.camera.eye = Vector3.UP * 1.1; p.overview = false; p.weapon = 0; p.act = 0; var s := seat(p.seat); p.pos = s.origin; p.body_yaw = s.basis.get_euler().y; p.yaw = first_look(p.seat); p.pitch = 0.0; w.aura.shine(0.3); w.sky.dim = 0.07
func leave() -> void:
	if not in_: return
	in_ = false; visible = false; w.player.within = false; w.aura.shine(1.0); w.sky.dim = 1.0
## Down the aisle to the window, a little away from the stall at your elbow.
func first_look(i: int) -> float: return rotation.y + 0.16 * signf((_seats[posmod(i, 8)] as Transform3D).origin.x)
func seat(i: int) -> Transform3D: return transform * (_seats[posmod(i, 8)] as Transform3D)

# ---------------------------------------------------------------- what came along
func stow(rows: Array) -> void:
	var k := hash(rows); if k == _key: return
	_key = k; for n in _load.get_children(): n.queue_free()
	for i in mini(rows.size(), _stalls.size()): var n := _goods(rows[i][0], rows[i][5]); n.transform = (_stalls[i] as Transform3D) * n.transform; _load.add_child(n)
## Something that shows what it is: beasts two and two, a building as it stands, only smaller, goods in a heap.
func _goods(kind: String, what: String) -> Node3D:
	var r := Node3D.new()
	match kind:
		"beast":
			for i in 2: var n := _sized("beast_" + what, 1.35, 2.2); n.position += Vector3(0.42 * (i * 2 - 1), 0, 0.12 * i); n.rotation.y = 0.35 * (1 - i * 2); r.add_child(n)
		"building": r.add_child(_sized(what, TALL, 9.0))
		"tablet": r.add_child(_sized("tablets", 1.25, 9.0))
		"psalm": r.add_child(_sized("organ", TALL, 9.0))
		"gear": r.add_child(_sized("rack", TALL, 1.0))
		"gift": r.add_child(_sized("forbidden", 0.9, 9.0))
		"pilgrim":
			var m := Mats.multi(Mats.model("pilgrim")[0].mesh, 4, true, true); m.multimesh.visible_instance_count = 4; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; r.add_child(m)
			for i in 4: m.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (i - 1.5) * 0.25), Vector3((i - 1.5) * 0.5, 0, 0.35 * (i % 2)))); m.multimesh.set_instance_color(i, Color((i * 3 + 1) / 12.0, 0.9 + i * 0.03, 0.0, 0.92 + i * 0.03)); m.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
		"item":
			var m := Mats.multi(w.builds.item_nodes[BuildView.SHAPES.get(what, 0)].multimesh.mesh, 14, false, true); m.multimesh.visible_instance_count = 14; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; r.add_child(m); var c: Color = (Data.ITEMS[what].color as Color).lightened(0.22).srgb_to_linear() if Data.ITEMS.has(what) else Color.WHITE
			@warning_ignore("integer_division")
			for i in 14: var row := 0 if i < 9 else 1 if i < 13 else 2; var j: int = i - [0, 9, 13][row]; var n: int = [3, 2, 1][row]; m.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, sin(i * 7.3) * 0.3).scaled(Vector3.ONE * 0.62), Vector3((j % n - (n - 1) * 0.5) * 0.62, 0.05 + row * 0.3, (j / n - (n - 1) * 0.5) * 0.62))); m.multimesh.set_instance_color(i, c)
	return r
## That model on its own feet, not wider or taller than `most` metres and not more than `up` times as large as it is.
func _sized(model: String, most: float, up: float) -> Node3D:
	if not ResourceLoader.exists("res://assets/models/%s.glb" % model): model = "crate"
	var n := Mats.node(model); var b := AABB(); var first := true
	for m: MeshInstance3D in n.get_children(): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var q: AABB = m.transform * m.get_aabb(); b = q if first else b.merge(q); first = false
	b = AABB(Vector3(b.position.x, 0.0, b.position.z), Vector3(b.size.x, b.end.y, b.size.z)) if b.position.y < 0.0 and b.end.y > 0.6 else b   # a building stands on ground that is not there: what reaches into it stays under the straw
	var k := minf(most / maxf(b.size[b.size.max_axis_index()], 0.01), up); n.scale = Vector3.ONE * k; n.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * k; return n

# ---------------------------------------------------------------- the hour
func step(dt: float, phase: int, t: float) -> void:
	_t += dt; show_at(phase, t)
	var hush := 1.0 if phase == Flood.DARK else 0.35; var roll := sin(_t * 0.62) * 0.022 * hush; var tip := sin(_t * 0.41 + 1.0) * 0.010 * hush
	transform.basis = Basis(Vector3.UP, w.feature("flood").ship.yaw) * Basis.from_euler(Vector3(tip, 0, roll))
	for i in 2: var l: Node3D = _model.get_node("lantern%d" % (i + 1)); l.rotation = Vector3(sin(_t * 1.3 + i * 0.8) * 0.045 * hush - tip, 0.0, sin(_t * 1.05 + i * 1.7) * 0.075 * hush - roll); _lamps[i].light_energy = 1.7 * (1.0 + 0.08 * sin(_t * 1.9 + i) + 0.04 * sin(_t * 11.0 + i * 2.0) * sin(_t * 3.1))
## Everything that depends on when it is, and nothing else.
func show_at(phase: int, t: float) -> void:
	var lit := 0.0 if phase < Flood.LIGHT else smoothstep(LINE.x, LINE.y, t) if phase == Flood.LIGHT else 1.0; var open := 0.0 if phase < Flood.LIGHT else smoothstep(OPEN.x, OPEN.y, t) if phase == Flood.LIGHT else 1.0
	var fall := clampf((t - FALLS.x) / (FALLS.y - FALLS.x), 0.0, 1.0) if phase == Flood.LAND else 0.0; fall *= fall
	var part := func(n: String) -> Node3D: return _model.get_node(n)
	part.call("light").visible = lit > 0.0; part.call("light").scale.x = maxf(lit * 0.45, 0.01); part.call("day").visible = open > 0.0; part.call("shutter1").rotation.y = -1.85 * open; part.call("shutter2").rotation.y = 1.85 * open
	var bar: Node3D = part.call("bar"); var up := smoothstep(0.0, 0.35, t) if phase == Flood.LAND else 0.0; bar.position.y = 1.74 + 0.5 * up; bar.visible = up < 1.0; part.call("door").rotation.x = -PI * 0.5 * fall
	_sky.albedo_color = Color(0.03, 0.02, 0.05).lerp(DAY, lit)
	_day.light_energy = 3.6 * open; _day.visible = open > 0.0; _glow.light_energy = 0.22 * lit + 7.0 * fall; _glow.visible = lit > 0.0
	if in_: w.sky.dim = 0.07 + 0.05 * lit + 0.4 * fall
	_fly(minf((t - COMES) / LANDS, 1.0) if phase == Flood.LIGHT else 2.0 + maxf(0.0, t - 0.2) / 1.5 if phase == Flood.LAND else -1.0)
## The dove: in at the window, a turn through the room, and down on the floor between them, into the light that comes with her. When the door falls she
## goes ahead of them. k: 0 at the window, 1 on the floor, from 2 on she rises, at 3 she is out.
func _fly(k: float) -> void:
	_dove.visible = k > 0.0 and k < 3.0; _shine.visible = _dove.visible; if not _dove.visible: return
	var sits := k >= 1.0 and k <= 2.0; for n in ["wing_l", "wing_r"]: _dove.get_node(n).visible = not sits
	_dove.get_node("rest").visible = sits; var rest := Basis(Vector3.UP, PI + 0.45)
	if sits: _dove.transform = Transform3D(rest.scaled(Vector3.ONE * BIG), SITS + Vector3.UP * 0.008 * sin(_t * 2.1)); _shine.position = SITS + Vector3(0, 1.25, 0.35); return
	var way := _way if k < 1.0 else _out; var u := k if k < 1.0 else k - 2.0; var d: Vector3 = way.call(minf(u + 0.02, 1.0)) - way.call(maxf(u - 0.02, 0.0)); var flat := Vector3(d.x, d.y * 0.5, d.z)
	var b := Basis.looking_at(flat.normalized() if Vector2(d.x, d.z).length() > 0.001 else Vector3.FORWARD, Vector3.UP).slerp(rest, smoothstep(0.75, 1.0, u) if k < 1.0 else 1.0 - smoothstep(0.0, 0.3, u))
	_dove.transform = Transform3D(b.scaled(Vector3.ONE * BIG), way.call(u)); _shine.position = _dove.position + Vector3(0, 1.0, 0.5); var beat := sin(_t * TAU * 4.5) * 0.7 + 0.2; _dove.get_node("wing_r").rotation.z = beat; _dove.get_node("wing_l").rotation.z = -beat
func _way(k: float) -> Vector3: k = 1.0 - pow(1.0 - k, 1.6); return Vector3(0, 4.8, -8.6).bezier_interpolate(Vector3(-1.4, 4.6, -2.0), Vector3(1.6, 1.6, 1.6), SITS, k)
func _out(k: float) -> Vector3: return SITS.bezier_interpolate(SITS + Vector3(0.1, 1.6, 0.9), Vector3(-0.2, 2.6, -5.0), Vector3(0, 2.4, -8.6), k)
