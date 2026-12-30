extends Feature
## The weapons in people's hands and on their backs: who holds what, and what of it is seen. The rules are in scripts/sim/parts/arms.gd.

var rows := {}   ## what the part tells: name -> {own, hold, have}
var fx := ImbueFx.new()

func _ready() -> void: fx.w = w; add_child(fx)
func state(d: Dictionary) -> void:
	rows = d; fx.lit = {}; for q: int in d.get(Arms.LIT, PackedInt32Array()): fx.lit[q >> 6] = q & 63
	fx.eyes = d.get(Arms.EYE, {}).values()
func step(dt: float) -> void: fx.step(dt)
## A blow of theirs has landed.
func struck(id: int) -> void: fx.struck(id)
## A blow was turned aside at `at`: whoever stands there with almond blossom is seen to heal.
func parry(at: Vector3) -> void:
	for id: int in fx.held: if Data.IMBUE.blossom.num in fx.held[id][1] and fx._edge(id) and fx._edge(id)[0].distance_to(at) < 2.6: fx.blossom(at); return
func row(id: int) -> Dictionary: var p: Array = w.stat(id); return rows.get(p[1], {}) if p.size() > 1 else {}
## -> the weapon in their first (0) or second (1) place, "" for none. Everybody has the sword.
func held(id: int, place: int) -> String:
	var r := row(id); var n: String = r.hold[place] if r else "sword" if place == 0 else ""; return n
func tier(id: int, weapon: String) -> int: return row(id).get("own", {}).get(weapon, [1])[0]
## What acts in it: what is set into the places its tier has, and the coal of the flaming sword.
func imbues(id: int, weapon: String) -> Array:
	var q: Array = row(id).get("own", {}).get(weapon, [1, []]); var l: Array = q[1].slice(0, Arms.places(q[0])).filter(func(i): return i != "")
	if weapon == "sword" and q[0] >= 5 and not "coal" in l: l.append("coal")
	return l
## The byte that goes with the pose while this place is in the hand.
func byte(id: int, place: int) -> int: var n := held(id, place); n = n if n else held(id, 0); return Arms.byte(n, tier(id, n))
## Arms a figure for this frame. arm: the byte of what is in the hand, 0 for none: then the first weapon hangs on their back. only: what only it can, while it lasts.
func bear(fig: int, id: int, arm: int, only: int) -> void:
	var b := arm if arm else byte(id, 0); var n := Arms.named(b & 31)
	w.figs.nat.bear(fig, b & 31, b >> 5); w.figs.nat.only(fig, only if arm else 0)
	var acts := imbues(id, n) if n != "" else []; var burns := "coal" in acts; fx.hold(id, fig, acts if arm else []); w.figs.nat.imbue(fig, 1 if burns else 0, 0, 1.0 if burns else 0.0)
## The key of the weapon, see Pad.EXTRA.
func command(a: String) -> bool:
	if a != "only": return false
	w.player.only_press(); return true
func bench(type: String, v: Control) -> void: if type == "workshop": Armoury.lay(w, v)
## Every model and its surfaces once, behind the cover, drawn as they are drawn later.
func warm(stand: Node3D) -> void:
	var one := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = fx.multimesh.mesh; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D(Basis(Vector3.ZERO, Vector3(0, 1e9, 0.05), Vector3.ZERO), Vector3.ZERO)); mm.set_instance_custom_data(0, Color(1, 0, 1, 1)); one.multimesh = mm; stand.add_child(one)
	for n: String in Figures.ARMS:
		for k: String in [n, n + "_far"]:
			var m := Mats.multi(Figures.arm_mesh(k), 1); m.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.05), Vector3.ZERO)); m.multimesh.set_instance_custom_data(0, Color(5, 0, 0, 0)); m.multimesh.visible_instance_count = 1; stand.add_child(m)
