class_name Figures
extends Node3D
## Everyone on two legs. Posed in Rust, skinned on the GPU, drawn with one MultiMesh per model.

const ROWS := 128; const JOINTS := 16
enum { IDLE = 0, SNEAK = 3, LIGHT, HEAVY, BLOCK, DODGE, MINE, STAGGER, WIND, DEAD, RIDE, FALL, SIT, KNEEL, AIM, PLACE, USE }
enum { LAMP = 3, PICK, STAKE }   ## what hands can hold besides nothing, a blade (1) and a pan (2)
const KIND := {worker = 0, raider = 1, duelist = 1, gunner = 1, saboteur = 0, guard = 0, champion = 2}
var nat := NativeFigures.new(); var rids: Array[RID] = []; var img: Image

func _ready() -> void:
	nat.setup(ROWS); img = Image.create_empty(JOINTS * 3 + 1, ROWS, false, Image.FORMAT_RGBAF); Mats.joints = ImageTexture.create_from_image(img); Mats.capes = ImageTexture.create_from_image(Image.create_empty(357, 25, false, Image.FORMAT_RGBAF))
	for n in ["worker", "trooper", "champion"]:
		var m := Mats.multi(Mats.model(n, true)[0].mesh, ROWS); m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(m); rids.append(m.multimesh.get_rid())
var gust := 0.0   ## wind on cloth without sand in the air, for the trailer
func update(dt: float, cam: Vector3, storm := 0.0) -> void:
	nat.blow(Vector3(0.86, 0.0, 0.51) * lerpf(2.2, 15.0, maxf(storm, gust)))   # the way the sand streams, see sand.gdshader
	Mats.joints.update(Image.create_from_data(JOINTS * 3 + 1, ROWS, false, Image.FORMAT_RGBAF, nat.update(dt, cam, Settings.v.crowd, rids, ROWS)))
	Mats.capes.update(Image.create_from_data(357, 25, false, Image.FORMAT_RGBAF, nat.capes()))
