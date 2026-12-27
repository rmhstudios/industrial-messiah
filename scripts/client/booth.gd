class_name Booth
extends Node3D
## Where your pilgrim stands while you choose what they look like from the menu: one figure on a hill, painted like the game, and no world
## around it. In a game they stand in the real one, see player.gd.

var glass: Likeness; var figs := Figures.new(); var cam := Camera3D.new(); var sky := SkyView.new(); var post := ColorRect.new(); var ink := MeshInstance3D.new(); var _pm := ShaderMaterial.new(); var _im := ShaderMaterial.new(); var _fig := -1; var _yaw := 0.0

func _ready() -> void:
	sky.clock = 0.40; add_child(sky); add_child(figs); add_child(cam); cam.current = true; _fig = figs.nat.spawn(0, 1.0); wear(World.mine())
	var hill := MeshInstance3D.new(); var ball := SphereMesh.new(); ball.radius = 60.0; ball.height = 120.0; ball.radial_segments = 96; ball.rings = 48; hill.mesh = ball; hill.position.y = -60.0; var m: ShaderMaterial = Mats.slot("stem").duplicate(); for k in ["tint", "tint2", "through"]: m.set_shader_parameter(k, Color("4aa866"))
	m.set_shader_parameter("rough", 1.0); hill.material_override = m; hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(hill)
	var l := CanvasLayer.new(); l.layer = 0; add_child(l); _pm.shader = load("res://shaders/post.gdshader"); _pm.set_shader_parameter("noise_t", Mats.tex("noise")); post.material = _pm; post.set_anchors_preset(Control.PRESET_FULL_RECT); post.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.add_child(post)
	var q := QuadMesh.new(); _im.shader = load("res://shaders/ink.gdshader"); _im.set_shader_parameter("noise_t", Mats.tex("noise")); _im.render_priority = -128; q.material = _im; ink.mesh = q; ink.extra_cull_margin = 16384.0; ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ink.position.z = -1.0; cam.add_child(ink)
	var d := sky.sun_dir(); _yaw = atan2(d.x, d.z) + 0.75; Settings.changed.connect(_opts); _opts(); _process(0.0)
func _opts() -> void:
	var v: Dictionary = Settings.v; ink.visible = v.post > 0.0; post.visible = v.post > 0.0; _im.set_shader_parameter("amount", v.post); _pm.set_shader_parameter("strength", v.post); _pm.set_shader_parameter("paint", 1.0 if v.brush > 0 else 0.0); _pm.set_shader_parameter("small", v.brush > 1)
	sky.sun.shadow_enabled = v.shadow > 0; sky.sun.directional_shadow_max_distance = 12.0
func wear(look: PackedByteArray) -> void: Settings.profile.look = Look.to_text(look); Settings.save(); figs.wear(_fig, look, "me")
func _process(dt: float) -> void:
	var on := is_instance_valid(glass); if on: var e := glass.eye(Vector3.ZERO, _yaw); cam.transform = e[0]; cam.fov = e[1]; cam.near = 0.05
	figs.nat.put(_fig, Vector3.ZERO, _yaw + PI - (glass.turned() if on else 0.0), _yaw + PI, Figures.IDLE, 0.0, 0.0, 0, 0.0, 0.0); figs.update(dt, cam.position)
	var S := get_viewport().get_visible_rect().size; var q := figs.nat.neck(_fig) + Vector3.UP * 0.12; var f := cam.unproject_position(q); _pm.set_shader_parameter("faces", [Vector4(f.x / S.x, f.y / S.y, cam.unproject_position(q + cam.basis.y * 0.62).distance_to(f) / S.y, 0.0)])   # the finest brush for the face, as in aura.gd
