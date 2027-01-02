extends Feature
## The horns of whoever bears the blame: on their head, at the edge of their own sight, and on the ground when it is over. The question
## itself is asked by `votes`, and nothing here says more: horns are the message.

const NEAR := 0.16; const TIPS := Vector3(0.5, 0.7, 0.5); const PEEP := 0.0995   ## at the camera of who wears them: how far before it, how large, and how far the middle is above the edge of the picture. Slim, and between the plates at the upper edge
const ARC := 0.8; const LIES := 6.0; const FADE := 0.7         ## seconds they fall, lie and take to vanish
var worn: Crowns; var own := Mats.node("horns"); var shed := Mats.node("horns")
var who := ""; var _new := true; var _fell := 99.0; var _from := Transform3D(); var _to := Transform3D();

func _ready() -> void:
	worn = Crowns.new(w, "horns"); add_child(worn); add_child(shed); shed.visible = false; w.player.cam.add_child(own); own.visible = false; own.basis = Basis(Vector3.RIGHT, PI).scaled(TIPS)   # over the head and down into the picture
	for m: MeshInstance3D in own.get_children(): m.visible = m.name == "tips"; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _peer(who_name: String) -> int:
	for r in w.st.players: if r[Rows.Crew.NAME] == who_name: return r[Rows.Crew.PEER]
	return 0
## Your blows count for more while you wear them. The same number the host uses, so what you see fall has fallen.
func might() -> float: return Data.GOAT.might if who != "" and who == w.my_stat()[Rows.Crew.NAME] else 1.0

func state(d: Dictionary) -> void:
	var g: String = d.get("goat", ""); if g != who:
		if g != "" and not _new: Sfx.play("bleat", _head(_peer(g)))
		elif g == "" and w.ents.people.has(_peer(who)): _drop()   # whoever left took them along
		who = g; worn.wear([_peer(g)] if g != "" else [])
	elif g != "": worn.wear([_peer(g)])   # who comes back is somebody else to the net
	_new = false
func _head(peer: int) -> Vector3: var p: Dictionary = w.ents.people.get(peer, {}); return p.get("at", p.get("pos", w.player.pos)) + Vector3.UP * 1.7
## Over the shoulder and into the grass.
func _drop() -> void:
	var p: Dictionary = w.ents.people[_peer(who)]; if p.get("vehicle", 0): return
	_from = Crowns.seat(w.figs, p.fig, w.figs.look_of(p.fig)); var b := _from.basis.orthonormalized(); var at := _from.origin + b.x * 0.55 + b.z * 0.45; at.y = w.terrain.height(at.x, at.z)
	_to = Transform3D(Basis(Vector3.UP, b.get_euler().y + 0.7) * Basis(Vector3.RIGHT, -0.35), at + Vector3.UP * 0.03); _fell = 0.0; Sfx.play("bleat", _from.origin, 1.0, 0.8)
func _lie(t: float) -> void:
	shed.visible = t < ARC + LIES + FADE; if not shed.visible: return
	var k := minf(t / ARC, 1.0); var o := _from.origin.lerp(_to.origin, k); o.y = lerpf(_from.origin.y, _to.origin.y, k * k) + 0.55 * k * (1.0 - k)
	shed.transform = Transform3D(_from.basis.orthonormalized().slerp(_to.basis.orthonormalized(), k) * Basis(Vector3.RIGHT, TAU * k), o); var gone := smoothstep(ARC + LIES, ARC + LIES + FADE, t)
	for m: MeshInstance3D in shed.get_children(): m.transparency = gone

func step(dt: float) -> void:
	worn.step(); own.visible = who != "" and w.player.view.inside() and w.player.view.own_blend > 0.5 and who == w.my_stat()[Rows.Crew.NAME]
	if own.visible: own.position = Vector3(0, NEAR * tan(deg_to_rad(w.player.cam.fov) * 0.5) + PEEP, -NEAR)
	if _fell < 90.0: _fell += dt; _lie(_fell); if not shed.visible: _fell = 99.0
## A pair that fades is drawn another way than one that does not.
func warm(stand: Node3D) -> void: var k := Mats.node("horns"); k.scale = Vector3.ONE * 0.05; stand.add_child(k); for m: MeshInstance3D in k.get_children(): m.transparency = 0.5
