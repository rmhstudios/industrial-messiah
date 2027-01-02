extends Feature
## The banner that somebody bears, and the sash of whoever bore it last. The rules are in scripts/sim/parts/bearer.gd.

const D := Data.BEARER; @warning_ignore("shadowed_global_identifier")
const Raids := preload("res://scripts/client/features/raids.gd")
## The band of a sash, from the joint of the chest: half its width, its depth to the front and to the back, how high that is, how far it climbs to the right shoulder, how broad.
const BAND := {rx = 0.188, front = 0.198, back = 0.205, mid = 0.17, rise = 0.25, broad = 0.085}
var b := {}   ## as the part tells it
var _flag: Node3D; var _sashes: Array = []; var _hold := false; var _t := 0.0; var _ring: UI.Ring

func _ready() -> void:
	_flag = Raids.Many.new("bearer", Raids.banner(), 1); add_child(_flag)
	var m := _band(); for h in Data.HOUSES.size(): var many := Raids.Many.new("sash%d" % h, [["house", m, 0, Transform3D.IDENTITY, 0]], Data.MAX_PLAYERS); add_child(many); _sashes.append(many)
func state(d: Dictionary) -> void: b = d
func on(m: String, d: Variant) -> bool:
	if m != "bearer": return false
	state(d); return true
## The peer who bears it, 0 while nobody does.
func who() -> int: return b.get("who", 0)
func _lies() -> bool: return b.has("house") and who() == 0
## May you strike them with a blade? The mirror of Bearer.foes.
func foes(q: int) -> bool: return who() != 0 and who() in [q, w.my_id] and Settings.v.blades and q in b.get("foes", [])
func _color() -> Color: return Hues.house(b.house).lightened(0.12)
func _stands_at() -> Vector3: return w.terrain.at(b.at)
func _takes() -> bool:
	var p := w.player; var du := w.feature("duel")
	return _lies() and w.st.rules.get("blades", false) and Settings.v.blades and not (p.vehicle or p.worm or p.on or p.dead) and du.mine().is_empty() and not du.kneels(w.my_id) and p.p2().distance_to(b.at) <= D.reach

func aim(_o: Vector3, _dir: Vector3) -> Dictionary: return {use = "bearer", text = "Hold to take up the banner"} if _takes() else {}
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "bearer": return false
	_hold = true; _t = 0.0; return true
func released(_a: String) -> void: _hold = false; if _ring: _ring.visible = false

func line() -> String:
	if who() == 0: return ""
	return "%s bears the banner of the %s  %s" % [w.feature("duel").name_of(who()), Data.HOUSES[b.house].name, UI.clock(b.left)]
func marks() -> Array:
	if _lies(): return [[_stands_at() + Vector3.UP * 4.4, "Banner", _color()]]
	var a: Dictionary = w.ents.people.get(who(), {}); return [[a.at + Vector3.UP * 3.4, "Banner", _color()]] if who() != w.my_id and a.has("at") else []
func map(c: Control, at: Callable) -> void:
	if not b.has("house") or who() == w.my_id: return
	var a: Dictionary = w.ents.people.get(who(), {}); if who() and not a.has("at"): return
	var q: Vector2 = at.call(b.at if who() == 0 else Vector2(a.at.x, a.at.z)); if q.is_finite(): w.feature("wrath").draw_banner(c, q, b.house)

func step(dt: float) -> void:
	var p := w.player
	if who(): b.left = maxf(0.0, b.left - dt)
	if _hold:
		if p.target.get("use", "") != "bearer": released("use")
		else:
			_t += dt; var r := _the_ring(); r.visible = true; r.position = w.hud.overlay.size * 0.5 + Vector2(-32, 26); r.value = _t / D.hold; r.shown = r.value; r.queue_redraw()
			if _t >= D.hold: Net.send("bearer_take", []); Sfx.play("cloth", p.pos); released("use")
	var flag := []
	if _lies(): flag.append(Transform3D(Basis(Vector3.UP, 0.6) * Basis.from_scale(Vector3.ONE * 0.8), _stands_at()))
	elif who() and not (who() == w.my_id and p.view.inside()):
		var a: Dictionary = w.ents.people.get(who(), {}); if a.has("at") and not a.vehicle: flag.append(_on(a))
	_flag.show_(flag, b.get("house", 0))
	var sash: Dictionary = b.get("sash", {}); var sashes := [[], [], [], []]
	if sash:
		for wearer: int in w.ents.people:
			var a: Dictionary = w.ents.people[wearer]; var n: Array = w.stat(wearer); if not a.has("at") or a.fig < 0 or a.vehicle or n[Rows.Crew.PEER] != wearer or not sash.has(n[Rows.Crew.NAME]) or wearer == w.my_id and p.view.inside() or w.hidden(wearer): continue
			if (a.at as Vector3).distance_to(w.cam_pos()) < Settings.v.crowd: sashes[sash[n[1]]].append(w.figs.nat.shown(a.fig, 1))
	for h in sashes.size(): _sashes[h].show_(sashes[h], h)
## On their back as the leader of a raid has it, upright, and it leans a little with every step.
func _on(a: Dictionary) -> Transform3D:
	var t := Basis(Vector3.UP, a.yaw); var lean := 0.06 + minf(a.spd, 6.0) * 0.012 * (1.0 + 0.5 * sin(Time.get_ticks_msec() * 0.009))
	return Transform3D(t * Basis(Vector3.RIGHT, lean) * Basis.from_scale(Vector3.ONE * Raids.POLE), a.at + t * Raids.BACK)
func _the_ring() -> UI.Ring:
	if _ring == null: _ring = UI.Ring.new(64); _ring.color = UI.SPICE; _ring.visible = false; _ring.size = Vector2(64, 64); w.hud.overlay.add_child(_ring)
	return _ring
func warm(stand: Node3D) -> void:
	for l: Array in [Raids.banner(), [["house", _band(), 0, Transform3D.IDENTITY, 0]]]: var m := Raids.Many.new("", l, 1); stand.add_child(m); m.show_([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.01), Vector3.ZERO)], 0)
## A flat band of cloth round the chest, from the right shoulder to the left hip: an ellipse seen from above, tilted, and a little outside the raiment. Both sides of it.
static func _band() -> ArrayMesh:
	const N := 48; var v := PackedVector3Array(); var n := PackedVector3Array(); var t := PackedInt32Array()
	for side in [1.0, -1.0]:
		var from := v.size()
		for i in N + 1:
			var a := i * TAU / N; var c := signf(cos(a)) * pow(absf(cos(a)), 0.8); var d := signf(sin(a)) * pow(absf(sin(a)), 0.8); var rz: float = BAND.back if d > 0.0 else BAND.front; var out: Vector3 = Vector3(c / BAND.rx, 0, d / rz).normalized() * side
			for k in [0.5, -0.5]: v.append(Vector3(c * BAND.rx, BAND.mid + c * BAND.rise + k * BAND.broad, d * rz)); n.append(out)
		for i in N: var k := from + i * 2; t.append_array(PackedInt32Array([k, k + 1, k + 3, k, k + 3, k + 2] if side < 0.0 else [k, k + 3, k + 1, k, k + 2, k + 3]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; var col := PackedColorArray(); col.resize(v.size()); col.fill(Color.WHITE); arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
