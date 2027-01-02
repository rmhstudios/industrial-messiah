extends Feature
## The angels as they are seen: bound in their cells, and the free one beside its friend or on its tower, with its light, its millstone and what it shows through
## walls. The rules are in scripts/sim/parts/angels.gd. Where it goes each machine works out for itself, and what spares or shields you is decided here.

const View := preload("res://scripts/client/angel_view.gd")
const Rules := preload("res://scripts/sim/parts/angels.gd")
const A := Data.ANGELS
const SEEN := 90.0; const TOWER := 8.5; const MARKS := 40   ## metres a bound one is drawn from, height of a tower, how many it shows at once

var have: Array = []; var chosen := ""; var who := ""; var tower := 0; var down := 0.0; var ready_in := 0.0; var blows := {}
var loose := {}; var bound := {}   ## id of the keep -> view
var at := Vector3(INF, INF, INF); var yaw := 0.0
var _light: OmniLight3D; var _marks: MultiMeshInstance3D; var _shadow: MeshInstance3D; var _rock: Node3D
var _t := 0.0; var _stone := -1.0; var _lands := Vector3.ZERO; var _from := Vector3.ZERO; var _stand := 0.0

func _ready() -> void:
	for k in Keeps.IDS:
		for d: Array in [[loose, true], [bound, false]]: var v: Node3D = View.new(k, d[1]); add_child(v); v.visible = false; d[0][k] = v
	_light = OmniLight3D.new(); _light.visible = false; _light.light_color = Color(1.0, 0.94, 0.8); _light.light_specular = 0.3; add_child(_light)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.no_depth_test = true; m.albedo_color = Color(1.0, 0.95, 0.75, 0.4)
	var mesh := CapsuleMesh.new(); mesh.radius = 0.28; mesh.height = 1.7; mesh.material = m
	_marks = Mats.multi(mesh, MARKS, false); _marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _marks.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 200, 2200)); _marks.multimesh.visible_instance_count = 0; add_child(_marks)
	var s := m.duplicate(); s.no_depth_test = false; s.albedo_color = Color(0.08, 0.05, 0.1, 0.5)
	var disc := CylinderMesh.new(); disc.top_radius = 1.0; disc.bottom_radius = 1.0; disc.height = 0.02; disc.material = s
	_shadow = MeshInstance3D.new(); _shadow.mesh = disc; _shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _shadow.visible = false; add_child(_shadow)
	_rock = Mats.node("captains/angel_stone"); _rock.visible = false; add_child(_rock)
func warm(stand: Node3D) -> void:
	for k in Keeps.IDS: for f: bool in [true, false]: var v: Node3D = View.new(k, f); stand.add_child(v); v.put(stand.global_position, 0.0, 0.0)

func hello(d: Dictionary) -> void: state(d)
func state(d: Dictionary) -> void:
	have = d.get("h", []); chosen = d.get("c", ""); who = d.get("w", ""); tower = d.get("t", 0); down = d.get("d", 0); blows = d.get("n", {})
	var r := float(d.get("r", 0)); if not (ready_in > A.agag.again - 2.0 and r < ready_in): ready_in = r   # the word that it just spared you is still on its way
func on(m: String, d: Variant) -> bool:
	if m != "angel": return false
	match d[0]:
		"stone": _stone = 0.0; _lands = d[1]; _from = (at if at.is_finite() else d[1] + Vector3.UP * 5.0) + Vector3.UP * 3.3; Sfx.play("swing", _from, 0.4)
		"ward": if d[2] != w.my_id: _spared(d[1])
		"down": w.fx.burst("land", d[1] + Vector3.UP); Sfx.play("clang", d[1], 0.5)
	return true

func _name() -> String: var p: Array = w.stat(w.my_id); return p[Rows.Crew.NAME] if p.size() > Rows.Crew.NAME else ""
func _mine(one: String) -> bool: return chosen == one and down <= 0.0 and who == _name()
## Fire does you no harm.
func fireproof() -> bool: return _mine("tubal")
## The blow that would fell you: true if it does not. Said to the host, who keeps the time.
func spares() -> bool:
	if not _mine("agag") or ready_in > 0.0: return false
	ready_in = A.agag.again; Net.send("warded", []); _spared(w.player.pos); return true
func _spared(p: Vector3) -> void:
	_stand = 1.2; at = p + Basis(Vector3.UP, yaw) * Vector3(0, 0, -1.2); w.fx.flash(p + Vector3.UP * 1.5, Color.WHITE, 8.0, 14.0, 0.5); Sfx.play("clang", p, 1.3)

## The tower you look at, while there is an angel to choose: 0 none.
func _at_tower() -> int:
	var t: Dictionary = w.player.target if w.player else {}
	return t.id if not have.is_empty() and t.get("use", "") == "watch" else 0
func command(a: String) -> bool:
	if a != "angel" and not (a == "swap" and Pad.on): return false
	var id_ := _at_tower(); if id_ == 0: return false
	Net.send("angel", [id_]); Sfx.play("cloth", w.player.pos); return true
func tip() -> String: return "{angel} choose your angel" if _at_tower() else ""

## Where its friend stands and looks, or its tower: [] for nowhere.
func _goal() -> Array:
	if who != "":
		if who == _name(): var p := w.player; return [p.pos, p.yaw, false]
		for q: Array in w.st.get("players", []):
			if q[Rows.Crew.NAME] == who and w.ents.people.has(q[Rows.Crew.PEER]): var o: Dictionary = w.ents.people[q[Rows.Crew.PEER]]; return [o.get("at", o.pos), o.yaw, false]
	var b: Factory.B = w.fac.all.get(tower)
	if b == null: return []
	var c := b.center(); return [Vector3(c.x, w.terrain.height(c.x, c.y) + TOWER, c.y), 0.0, true]
func _enemy(from: Vector3, far: float) -> Vector3:
	var best := Vector3(INF, INF, INF)
	for e: Dictionary in w.ents.view.values():
		if e.kind != "enemy": continue
		var q := Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y), e.pos.y); var d := from.distance_to(q); if d < far: far = d; best = q
	return best

func step(dt: float) -> void:
	_t += dt; ready_in = maxf(0.0, ready_in - dt); down = maxf(0.0, down - dt); _stand = maxf(0.0, _stand - dt)
	_cells(); _fallstone(dt)
	var g := _goal() if chosen != "" and down <= 0.0 else []
	for k: String in loose: loose[k].visible = k == chosen and not g.is_empty()
	_light.visible = not g.is_empty(); _marks.multimesh.visible_instance_count = 0
	if g.is_empty(): at = Vector3(INF, INF, INF); return
	var to: Vector3 = g[0]; var face: float = g[1]
	if not g[2] and _stand <= 0.0: var b: Vector2 = Rules.beside(Vector2(to.x, to.z), face, chosen); to = Vector3(b.x, to.y, b.y)
	elif _stand > 0.0: to += Basis(Vector3.UP, face) * Vector3(0, 0, -1.2); face += PI
	at = to if not at.is_finite() or at.distance_to(to) > 30.0 else at.lerp(to, 1.0 - exp(-dt * (14.0 if _stand > 0.0 else 4.0)))
	if chosen == "nimrod":
		var foe := _enemy(at, A.nimrod.shows); if foe.is_finite(): face = atan2(at.x - foe.x, at.z - foe.z)
		if who == _name(): _show_through()
	yaw = lerp_angle(yaw, face, 1.0 - exp(-dt * 5.0))
	var v: Node3D = loose[chosen]; var p := at + Vector3.UP * (0.25 + 0.1 * sin(_t * 1.6)); v.put(p, yaw, _t)
	if chosen == "og": v.stone(_stone < 0.0)
	_light.position = p + Vector3.UP * 2.6; var wide := chosen == "nimrod"; _light.omni_range = 24.0 if wide else 8.0; _light.light_energy = 3.5 if wide else 1.4
	if chosen == "tubal" and who == _name() and int(blows.get(who, 0)) == A.tubal.fifth - 1 and fmod(_t, 0.2) < dt: w.fx.burst("fire", w.player.pos + Basis(Vector3.UP, w.player.yaw) * Vector3(0.35, 1.2, -0.6))
func _show_through() -> void:
	var n := 0
	for e: Dictionary in w.ents.view.values():
		if e.kind != "enemy" or n >= MARKS: continue
		var q := Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 0.9, e.pos.y)
		if q.distance_to(w.player.pos) > A.nimrod.shows: continue
		_marks.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, q)); n += 1
	_marks.multimesh.visible_instance_count = n
## The bound ones, in the cells of the keeps that stand.
func _cells() -> void:
	var keep := w.feature("keep")
	for k: String in bound:
		var v: Node3D = bound[k]; var kv: Node3D = keep.props(k)
		v.visible = kv != null and kv.visible and keep.stands(k) and not keep.flags(k) & 16 and not k in have and w.cam_pos().distance_to(kv.angel_at().origin) < SEEN
		if v.visible: var x: Transform3D = kv.angel_at(); v.put(x.origin, x.basis.get_euler().y, _t)
## The shadow grows on the ground, then the blow.
func _fallstone(dt: float) -> void:
	if _stone < 0.0: return
	_stone += dt; var f: float = A.og.fall; var k := minf(_stone / f, 1.0)
	_shadow.visible = k < 1.0; _rock.visible = true
	_shadow.transform = Transform3D(Basis.from_scale(Vector3(A.og.ring * k, 1.0, A.og.ring * k)), _lands + Vector3.UP * 0.06)
	_rock.position = _from.lerp(_lands + Vector3.UP * 0.5, k * k) + Vector3.UP * sin(k * PI) * 4.0
	if _stone >= f and _stone - dt < f: w.fx.burst("blast", _lands); w.fx.burst("land", _lands); Sfx.play("explode", _lands, 0.6); w.shake(0.5 * (1.0 - clampf(w.cam_pos().distance_to(_lands) / 40.0, 0.0, 1.0)))
	if _stone > f + 0.6: _stone = -1.0; _rock.visible = false
