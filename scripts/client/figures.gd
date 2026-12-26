class_name Figures
extends Node3D
## Everyone on two legs. Posed in Rust, skinned on the GPU, drawn with one MultiMesh per model.

const ROWS := 128; const WIDTH := 55   ## texels of a figure: 16 joints, what it holds, two hands
enum { IDLE = 0, SNEAK = 3, LIGHT, HEAVY, BLOCK, DODGE, MINE, STAGGER, WIND, DEAD, RIDE, FALL, SIT, KNEEL, AIM, PLACE, USE }
enum { LAMP = 3, PICK, STAKE, TABLETS = 7 }   ## what hands can hold besides nothing, a blade (1) and a pan (2)
const KIND := {worker = 0, raider = 1, duelist = 1, gunner = 1, saboteur = 1, guard = 0, champion = 2}
## Metres a body may differ from its full shape: close by, further off, far away, and the one that only casts shadows. See NativeFigures.watch.
const PLAIN := [0.0, 0.016, 0.06, 0.09]
const NEAR := 4.5; const MID := 15.0   ## metres up to which the first two are drawn, at model detail 1 and a normal lens
var nat := NativeFigures.new(); var rids: Array[RID] = []; var img: Image; var arc := MeshInstance3D.new()

func _ready() -> void:
	nat.setup(ROWS); img = Image.create_empty(WIDTH, ROWS, false, Image.FORMAT_RGBAF); Mats.joints = ImageTexture.create_from_image(img); Mats.capes = ImageTexture.create_from_image(Image.create_empty(357, 25, false, Image.FORMAT_RGBAF))
	for off: float in PLAIN: for n in ["worker", "trooper", "champion"]:
		var full: ArrayMesh = Mats.model(n, true)[0].mesh; var m := Mats.multi(Mats.plainer(full, off) if off > 0.0 else full, ROWS); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if off == PLAIN[3] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(m); rids.append(m.multimesh.get_rid())
	var am := ShaderMaterial.new(); am.shader = load("res://shaders/arc.gdshader"); am.set_shader_parameter("noise_t", Mats.tex("noise")); arc.mesh = ArrayMesh.new(); arc.material_override = am; arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; arc.extra_cull_margin = 4.0; add_child(arc)
var gust := 0.0   ## wind on cloth without sand in the air, for the trailer
## dt: how far the movements go on. real: seconds that passed for whoever watches, which sets when a pose is drawn anew.
func update(dt: float, cam: Vector3, storm := 0.0, real := -1.0) -> void:
	Probe.go(); nat.draw(real if real >= 0.0 else dt, 12.0 if Settings.v.get("twos", true) else 0.0)
	nat.blow(Vector3(0.86, 0.0, 0.51) * lerpf(2.2, 15.0, maxf(storm, gust)))   # the way the sand streams, see sand.gdshader
	var c := get_viewport().get_camera_3d()
	if c: var h := tan(deg_to_rad(c.fov) * 0.5); var v := get_viewport().get_visible_rect().size; var k: float = float(Settings.v.lod) * 0.7 / h; nat.watch(-c.global_basis.z, h * sqrt(1.0 + pow(v.x / maxf(v.y, 1.0), 2.0)) * 1.2, NEAR * k, MID * k)
	Probe.lap("f draw"); var jb: PackedByteArray = nat.update(dt, cam, Settings.v.crowd, rids, ROWS); Probe.lap("f update"); Mats.joints.update(Image.create_from_data(WIDTH, ROWS, false, Image.FORMAT_RGBAF, jb)); Probe.lap("f joints")
	Mats.capes.update(Image.create_from_data(357, 25, false, Image.FORMAT_RGBAF, nat.capes()))
	Probe.lap("f capes"); var a: Array = nat.arcs(); var am: ArrayMesh = arc.mesh; if am.get_surface_count(): am.clear_surfaces()
	if a: var q := []; q.resize(Mesh.ARRAY_MAX); q[Mesh.ARRAY_VERTEX] = a[0]; q[Mesh.ARRAY_TEX_UV] = a[1]; q[Mesh.ARRAY_COLOR] = a[2]; q[Mesh.ARRAY_INDEX] = a[3]; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
