extends Feature
## Golden bells: how many you have, whom you could pin them on, and how they ring and look on somebody's back. The rules are in
## scripts/sim/parts/bells.gd. Who wears some is known to every machine, but nobody is told, not even that it is themselves.

const B := Data.BELLS; const BESIDE := 6.0; const TURN := 8.0   ## your own ring from that many metres beside you, for so many seconds on one side
const HANG := Vector3(0, 0.06, 0.155); const OVER := Vector3(0, -0.40, 0.31)   ## from the waist: at the back of the girdle. From the neck of a cloak: outside on it, for who wears one
var n := 0                ## in your hand
var worn := []            ## peers
var _pinned := {}         ## peer you pinned some on -> until when the host may not know of it yet
var _own := false         ## yours are your own doing: only then are you shown them
var _mm: MultiMeshInstance3D; var _sway := {}   ## peer -> [angle, speed]
var _now := 0.0; var _side := 1.0; var _side_t := 0.0

func _ready() -> void: _mm = Mats.multi(Mats.model("bells")[0].mesh, Data.MAX_PLAYERS); add_child(_mm)
func hello(d: Dictionary) -> void: n = d.get("n", 0)
func on(m: String, d: Variant) -> bool:
	if m == "bells": n = d[0]
	return m == "bells"
func state(d: Dictionary) -> void:
	worn = d.get("worn", []).duplicate()
	for q: int in _pinned.keys():
		if _now > _pinned[q]: _pinned.erase(q)
		elif not q in worn: worn.append(q)
	if not w.my_id in worn: _own = false

## From behind, on broken steps. On yourself while you kneel, unless there is something else to use.
func aim(_o: Vector3, _dir: Vector3) -> Dictionary:
	var p := w.player; if n <= 0 or not p.hands() or p.on or p.extra or p.tumbling: return {}
	if p.anim & 31 == Figures.KNEEL: return {} if _own else {use = "pin", peer = w.my_id, text = "Pin the bells on yourself", late = true}
	if p.anim & 31 != Figures.SNEAK: return {}
	var best := {}; var near := B.pin as float
	for id: int in w.ents.people:
		var a: Dictionary = w.ents.people[id]; if id == w.my_id or not a.has("at") or a.on or a.dead or a.vehicle or a.worm or id in worn or w.ents.over.has(id) or not w.may_prank(id): continue
		var d: float = p.pos.distance_to(a.at); var way: Vector3 = p.pos.direction_to(a.at); if d > near or way.dot(p.fwd()) < 0.6 or Vector3(-sin(a.yaw), 0, -cos(a.yaw)).dot(way) <= B.back: continue
		near = d; best = {use = "pin", peer = id, text = "Pin the bells"}
	return best
func use(t: Dictionary) -> bool:
	if t.get("use", "") != "pin": return false
	n -= 1; worn.append(t.peer); _pinned[t.peer] = _now + 1.0; if t.peer == w.my_id: _own = true
	w.player.gesture(Figures.PLACE); Net.send("pin_bells", [t.peer]); return true

# ---------------------------------------------------------------- how they ring and look
func foot(fig: int, at: Vector3) -> void:
	for id: int in worn:
		if w.ents.people.get(id, {}).get("fig", -1) != fig: continue
		var s: Array = _sway.get_or_add(id, [0.0, 0.0]); s[1] += 5.0 if s[1] >= 0.0 else -5.0
		if id == w.my_id and not _own: _beside(); return
		var d := at.distance_to(w.player.pos); if d < B.hear: Sfx.play("bell", at + Vector3.UP, 0.9 * (1.0 - d / B.hear))
		return
## Your own, as if somebody else wore them: now left of you, now right, never before you.
func _beside() -> void:
	if _now >= _side_t: _side_t = _now + TURN; _side = -1.0 if randf() < 0.5 else 1.0
	Sfx.play("bell", place(), 0.3)
func place() -> Vector3: var p := w.player; return p.pos + Vector3.UP + p.fwd().cross(Vector3.UP) * _side * BESIDE
func step(dt: float) -> void:
	_now += dt; var k := 0
	for id: int in worn:
		var a: Dictionary = w.ents.people.get(id, {}); if a.is_empty() or a.fig < 0 or a.dead or a.vehicle or id == w.my_id and not _own or w.ents.over.get(id, [0]).is_empty() or k >= Data.MAX_PLAYERS: continue
		var s: Array = _sway.get_or_add(id, [0.0, 0.0]); s[1] += (-s[0] * 90.0 - s[1] * 3.0) * dt; s[0] = clampf(s[0] + s[1] * dt, -0.7, 0.7)
		_mm.multimesh.set_instance_transform(k, hang(a.fig, s[0], _cloaked(id))); _mm.multimesh.set_instance_custom_data(k, Color(0, 0, 0, 0)); k += 1
	_mm.multimesh.visible_instance_count = k
func hang(fig: int, angle: float, cloaked := false) -> Transform3D: return w.figs.nat.joint(fig, 3 if cloaked else 1) * Transform3D(Basis(Vector3.BACK, angle), OVER if cloaked else HANG)
func _cloaked(id: int) -> bool: var b: PackedByteArray = w.looks.get(id, PackedByteArray()); return b.size() > Look.CLOAK and b[Look.CLOAK] > 0

## In the window of the carpenter's shop, after the gear.
func bench(type: String, v: Control) -> void:
	if type != "workshop": return
	var p := UI.card(12); var r := UI.h(20); p.add_child(r); r.add_child(UI.icon("gear_bells", 84)); var t := UI.v(5); r.add_child(t); t.add_child(UI.label("Golden bells", 19, UI.BONE, "body", 600)); t.add_child(UI.label("Pin them on a friend from behind, on broken steps. Serpents hear them", 14, UI.DIM)); t.add_child(UI.cost(B.cost, w.st.storage, 0.0, w.st.credits)); r.add_child(UI.gap()); v.add_child(p)
	var have := UI.label("", 14, UI.GOOD); r.add_child(have); var b := UI.button("", _cast, true); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(b)
	w.hud.live.append(func(): var here: bool = w.hud.off("workshop") == 0.0; have.visible = n > 0; have.text = "%d bell%s" % [n, "" if n == 1 else "s"]; b.visible = n == 0; b.text = "Press" if here else w.hud._off_text("workshop"); b.disabled = here and w.cant_afford(B.cost) != ""); w.hud.live.back().call()
func _cast() -> void:
	if w.hud.off("workshop") != 0.0: w.hud.go_to("workshop"); return
	n = B.most; Net.send("cast_bells")   # the host says how many there really are

## The model itself is shown with all the others, see Warm. Here as many of it as may be worn, the way they are drawn.
func warm(stand: Node3D) -> void:
	var m := Mats.multi(Mats.model("bells")[0].mesh, 1); m.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.01), Vector3.ZERO)); m.multimesh.visible_instance_count = 1; stand.add_child(m)
