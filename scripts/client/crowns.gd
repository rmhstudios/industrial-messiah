class_name Crowns extends Node3D
## One model on the heads of some players, drawn at once: horns, a wreath. Its middle is the joint of the head, and it goes over whatever
## they wear, hair and hood included. `wear` says who, `step` puts it where their heads are after the figures have moved.

const MIDDLE := Vector3(0, 0.085, -0.02)   ## of the skull, from the joint
const OVER := {"crown_wrap": 0.026, "crown_hood": 0.018}; const RIM := 0.126   ## metres that cloth adds to the hair, and how far from the middle the model was made to lie
var w: World; var ids: Array = []; var all_of: Array = []

func _init(world: World, model: String) -> void:
	w = world
	for q in Mats.model(model): var m := Mats.multi(q.mesh, Data.MAX_PLAYERS, false); m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(m); all_of.append([m.multimesh, q.xf])
func wear(who: Array) -> void: ids = who
## On a full head of curls it sits further out than on a bald one.
static func seat(figs: Figures, fig: int, look: PackedByteArray) -> Transform3D:
	var k: float = 1.0 + (Look.bulk(look) + OVER.get(Look.CROWNS[look[Look.CROWN]][0], 0.0)) / RIM; return figs.nat.shown(fig, 2) * Transform3D(Basis.from_scale(Vector3.ONE * k), MIDDLE * (1.0 - k))
## Where it is on somebody, or null when it cannot be seen: they are not there, sit in a vehicle, stand too far off, or the camera is in their head.
func at(id: int) -> Variant:
	var p: Dictionary = w.ents.people.get(id, {}); if p.is_empty() or p.fig < 0 or p.get("vehicle", 0) or id == w.my_id and w.player.view.inside(): return null
	@warning_ignore("incompatible_ternary")
	var x := seat(w.figs, p.fig, w.figs.look_of(p.fig)); var far := x.origin.distance_to(w.cam_pos()); return x if far > 0.5 and far < Settings.v.crowd else null
func step() -> void:
	var n := 0
	for id in ids:
		var x: Variant = at(id); if x == null: continue
		for q in all_of: q[0].set_instance_transform(n, (x as Transform3D) * (q[1] as Transform3D))
		n += 1
	for q in all_of: q[0].visible_instance_count = n
