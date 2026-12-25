class_name Figures
extends Node3D
## Everyone on two legs. Posed in Rust, skinned on the GPU, drawn with one MultiMesh per model.

const ROWS := 128; const WIDTH := 55   ## texels of a figure: 16 joints, what it holds, two hands
enum { IDLE = 0, SNEAK = 3, LIGHT, HEAVY, BLOCK, DODGE, MINE, STAGGER, WIND, DEAD, RIDE, FALL, SIT, KNEEL, AIM, PLACE, USE }
enum { LAMP = 3, PICK, STAKE }   ## what hands can hold besides nothing, a blade (1) and a pan (2)
const KIND := {worker = 0, raider = 1, duelist = 1, gunner = 1, saboteur = 1, guard = 0, champion = 2}
var nat := NativeFigures.new(); var rids: Array[RID] = []; var img: Image; var arc := MeshInstance3D.new()

func _ready() -> void:
	nat.setup(ROWS); img = Image.create_empty(WIDTH, ROWS, false, Image.FORMAT_RGBAF); Mats.joints = ImageTexture.create_from_image(img); Mats.capes = ImageTexture.create_from_image(Image.create_empty(357, 25, false, Image.FORMAT_RGBAF))
	for n in ["worker", "trooper", "champion"]:
		var m := Mats.multi(Mats.model(n, true)[0].mesh, ROWS); m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(m); rids.append(m.multimesh.get_rid())
	var am := ShaderMaterial.new(); am.shader = load("res://shaders/arc.gdshader"); am.set_shader_parameter("noise_t", Mats.tex("noise")); arc.mesh = ArrayMesh.new(); arc.material_override = am; arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; arc.extra_cull_margin = 4.0; add_child(arc)
var gust := 0.0   ## wind on cloth without sand in the air, for the trailer
## dt: how far the movements go on. real: seconds that passed for whoever watches, which sets when a pose is drawn anew.
func update(dt: float, cam: Vector3, storm := 0.0, real := -1.0) -> void:
	nat.draw(real if real >= 0.0 else dt, 12.0 if Settings.v.get("twos", true) else 0.0)
	nat.blow(Vector3(0.86, 0.0, 0.51) * lerpf(2.2, 15.0, maxf(storm, gust)))   # the way the sand streams, see sand.gdshader
	Mats.joints.update(Image.create_from_data(WIDTH, ROWS, false, Image.FORMAT_RGBAF, nat.update(dt, cam, Settings.v.crowd, rids, ROWS)))
	Mats.capes.update(Image.create_from_data(357, 25, false, Image.FORMAT_RGBAF, nat.capes()))
	var a: Array = nat.arcs(); var am: ArrayMesh = arc.mesh; if am.get_surface_count(): am.clear_surfaces()
	if a: var q := []; q.resize(Mesh.ARRAY_MAX); q[Mesh.ARRAY_VERTEX] = a[0]; q[Mesh.ARRAY_TEX_UV] = a[1]; q[Mesh.ARRAY_COLOR] = a[2]; q[Mesh.ARRAY_INDEX] = a[3]; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
