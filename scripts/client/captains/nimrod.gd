extends CaptainShow
## What is seen and heard of Nimrod alone, see `CaptainShow`: the string of his bow, the arrows, the sign over the marked one, the rings of his rain, and
## the dark after half. His arrows are judged by the feature like every blow (lines with a speed, walls and shields stop them), his rain is judged here.

const OCHRE := Color(0.72, 0.07, 0.04)   ## of the sign and the rings of his rain: red, for ochre was lost on the trodden earth of his court
const ARROWS := ["arrow1", "arrow2", "arrow3", "long"]
var flying: Array = []   ## {node, from, way, far, gone, speed}
var rain: Array = []     ## {at, left, ring, shut, falls}
var mark: MeshInstance3D; var eyes: OmniLight3D; var dark := false
var him := 0; var was := ""
var shields := {}        ## as `Way.shields`
var hunts: Array = []    ## [shutter, from, at, seconds to go, has flown]
var push_t := 0.0
const Way := preload("res://scripts/sim/parts/captains/nimrod.gd")
var _ink: StandardMaterial3D

func _paint() -> StandardMaterial3D:
	if _ink == null: _ink = StandardMaterial3D.new(); _ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _ink.albedo_color = OCHRE
	return _ink
func _torus(r: float, thick: float) -> MeshInstance3D:
	var m := TorusMesh.new(); m.inner_radius = r - thick; m.outer_radius = r; m.rings = 48; m.ring_segments = 6; m.material = _paint()
	var n := MeshInstance3D.new(); n.mesh = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); return n
func _ready() -> void:
	mark = _torus(0.34, 0.09); mark.visible = false
	eyes = OmniLight3D.new(); eyes.light_color = Color(1.0, 0.86, 0.6); eyes.omni_range = 3.5; eyes.light_energy = 2.5; eyes.visible = false; add_child(eyes)
func _arrow() -> Node3D: var n := Mats.node("captains/nimrod_arrow"); add_child(n); return n

func warm(stand: Node3D) -> void:
	var a := Mats.node("captains/nimrod_arrow"); a.scale = Vector3.ONE * 0.02; stand.add_child(a)
	var r := _torus(0.5, 0.05); remove_child(r); r.scale = Vector3.ONE * 0.02; stand.add_child(r)

## Where somebody stands, whose machine this is or another.
func _who(peer: int) -> Vector3:
	if peer == w.my_id: return w.player.pos
	var p: Dictionary = w.ents.people.get(peer, {}); if p.is_empty(): return Vector3.INF
	return p.pos if p.pos is Vector3 else Vector3(p.pos.x, w.terrain.height(p.pos.x, p.pos.y), p.pos.y)
func _fly(from: Vector3, to: Vector3, speed: float) -> void:
	var d := to - from; var far := d.length(); if far < 0.5: return
	var way_ := d / far; var k := KeepWalls.of(w.terrain, "nimrod"); if k: far = k.reach(from, way_, far)
	var n := _arrow(); n.transform = Transform3D(Basis(Quaternion(Vector3.FORWARD, way_)), from); flying.append({node = n, from = from, way = way_, far = far, gone = 0.0, speed = speed})

func begun(c: Dictionary, since: float) -> void:
	him = c.id
	if since > 0.3: was = c.act; return
	if c.act == "mark": f.sound("drum", c.at + Vector3.UP * 2.0, 1.2)
	elif c.act == "rage": _lamps(false)
	elif c.act == "fall": _lamps(true)
	elif c.act == "leap": w.fx.burst("land", c.at)
	elif c.act == "stagger" and was in ARROWS:   # parried, it flies back
		var p := _who(c.whom if c.whom else w.my_id); if p.is_finite(): _fly(p + Vector3.UP * 1.2, c.at + Vector3.UP * 2.2, 40.0)
	was = c.act

## He cuts the lamps down.
func _lamps(on_: bool) -> void:
	dark = not on_; var k: Feature = w.feature("keep"); var v: KeepView = k.props("nimrod") if k else null
	if v: v.snuff(not on_)

func step(c: Dictionary, t0: float, dt: float) -> void:
	him = c.id
	var shoots: bool = c.act in ARROWS or c.act == "rain"
	var hit: float = c.hits[0] if c.hits else 0.0
	if shoots and c.hits and t0 < hit and c.t >= hit:
		var from: Vector3 = c.view.fist(false) + Vector3.UP * 0.1
		f.sound("dart", from, 0.5 if c.act == "long" else 0.8)
		if c.act == "rain": _fly(from, from + Vector3.UP * 14.0 + Vector3(0.01, 0, 0), 40.0)
		else:
			var a: Dictionary = f.rows.nimrod.acts[c.act]; var to := Vector3(c.at.x - sin(c.aim) * float(a.shape[1]), c.at.y + 1.1, c.at.z - cos(c.aim) * float(a.shape[1]))
			_fly(from, to, a.shape[3])
	for v: Node3D in c.view.weapon: if v.visible: _string(v, c.view.fist(true) if shoots and c.t > 0.15 and c.t < hit else Vector3.INF)
	for a: Dictionary in flying.duplicate():
		a.gone += a.speed * dt; a.node.position = a.from + a.way * minf(a.gone, a.far)
		if a.gone >= a.far + 8.0: a.node.queue_free(); flying.erase(a)   # it stays a moment where it struck
	var marked: bool = c.act in ["mark", "arrow1", "arrow2", "arrow3"] and c.whom != 0
	var at := _who(c.whom) if marked else Vector3.INF; mark.visible = at.is_finite()
	if mark.visible: mark.position = at + Vector3.UP * 2.6; mark.rotation = Vector3(PI * 0.5, c.t * 3.0, 0)
	_push(dt)
	eyes.visible = dark and c.act != "fall"; if eyes.visible: eyes.position = c.view.joint(2).origin + Vector3(-sin(c.yaw), 0.1, -cos(c.yaw)) * 0.4
	_rain(dt)

func _view() -> KeepView:
	var k: Feature = w.feature("keep") if w else null; return k.props("nimrod") if k else null
func _shield(k: int, at: Vector2, q: int, whole: bool, at_once := false) -> void:
	shields[k] = [at, q, whole]; Way.set_shield(w.terrain, k, at, q, whole)
	var v := _view(); if v: v.shove(k, at, q * PI * 0.5, whole, at_once)
func _whole() -> void:
	for k in Keeps.things("nimrod", "nimrod_mantlet").size(): var h: Array = Way.shield({}, k); _shield(k, h[0], h[1], true, true)
	shields.clear()
## Which shield somebody pushes who stands at p and wants to go `want`: [which, x, z of the map], or empty.
func shoving(p: Vector3, want: Vector3) -> Array:
	var me := Keeps.to_map(w.terrain, "nimrod", Vector2(p.x, p.z)); var go := Keeps.to_map(w.terrain, "nimrod", Vector2(p.x + want.x, p.z + want.z)) - me
	for k in Keeps.things("nimrod", "nimrod_mantlet").size():
		var h: Array = Way.shield(shields, k); var half: Vector2 = Way.half(h[1]); var d: Vector2 = h[0] - me
		if not h[2] or absf(d.x) > half.x + 0.6 or absf(d.y) > half.y + 0.6: continue
		var x := absf(d.x) / half.x > absf(d.y) / half.y; var axis := Vector2i(int(signf(d.x)), 0) if x else Vector2i(0, int(signf(d.y)))
		if go.dot(Vector2(axis)) > 0.7: return [k, axis.x, axis.y]
	return []
func _push(dt: float) -> void:
	push_t -= dt
	if push_t > 0.0 or w.player.dead or Scene.running(): return
	var a := shoving(w.player.pos, w.player.walk.wish()); if a: push_t = 0.1; ask(["push"] + a)
## The arrows of the hunters: the hatch opens, the arrow comes, and this machine judges whether it met you.
func _process(dt: float) -> void:
	for h: Array in hunts.duplicate():
		h[3] -= dt
		var fly: float = (h[2] as Vector3).distance_to(h[1]) / 30.0
		if not h[4] and h[3] <= fly: h[4] = true; f.sound("dart", h[1], 1.3); _fly(h[1], h[2], 30.0)
		if h[3] > 0.0: continue
		hunts.erase(h); var v := _view(); if v: v.shutter(h[0], false)
		var p: Vector3 = w.player.pos
		if w.player.dead or w.player.dodge_t > 0.0 or Scene.running() or Vector2(p.x - h[2].x, p.z - h[2].z).length() > 0.9: continue
		var k := KeepWalls.of(w.terrain, "nimrod"); if k and not k.sees(h[1], p + Vector3.UP * 1.2): continue
		# The list is a row of `Rows.Strike`.
		w.struck([float(f.rows.nimrod.acts.hunt.dmg), Vector2(h[1].x, h[1].z), true, him, 0.0, 0.0, "nimrod", "hunt"])
func harm(c: Dictionary) -> float:
	if c.act != "push" or not w: return 1.0
	var p: Vector3 = w.player.pos; var d := Vector2(p.x - c.at.x, p.z - c.at.z).normalized(); var k := KeepWalls.of(w.terrain, "nimrod")
	return float(f.rows.nimrod.pinned) if k and k.reach(p + Vector3.UP * 1.2, Vector3(d.x, 0.0, d.y), 1.8) < 1.7 else 1.0
func _rain(dt: float) -> void:
	var r: float = f.rows.nimrod.rain_r
	for q: Dictionary in rain.duplicate():
		q.left -= dt; var k := clampf(q.left / 1.9, 0.05, 1.0); q.shut.scale = Vector3(k, 1.0, k)
		for i in q.falls.size(): var n: Node3D = q.falls[i]; n.visible = q.left < 0.35; n.position = q.at + Vector3(cos(i * 2.4) * r * 0.6, maxf(q.left, 0.0) * 30.0 + 1.2, sin(i * 2.4) * r * 0.6)
		if q.left > 0.0: continue
		var p: Vector3 = w.player.pos
		if q.left > -0.3 and not w.player.dead and not Scene.running() and Vector2(p.x - q.at.x, p.z - q.at.z).length() <= r:
			# The list is a row of `Rows.Strike`.
			w.struck([float(f.rows.nimrod.acts.rain.dmg), Vector2(q.at.x, q.at.z), false, him, 0.0, 0.0, "nimrod", "rain"])
		w.fx.burst("land", q.at); f.sound("hit", q.at, 0.7); _drop(q)
func _drop(q: Dictionary) -> void:
	q.ring.queue_free(); q.shut.queue_free(); for n: Node3D in q.falls: n.queue_free()
	rain.erase(q)
func _ring(x: float, z: float, left: float) -> void:
	var r: float = f.rows.nimrod.rain_r; var at := Vector3(x, w.terrain.height(x, z), z); var ring := _torus(r, 0.07); var shut := _torus(r, 0.16); ring.position = at + Vector3.UP * 0.08; shut.position = at + Vector3.UP * 0.1
	var falls := []
	for i in 5: var n := _arrow(); n.rotation.x = -PI * 0.5; n.visible = false; falls.append(n)
	rain.append({at = at, left = left, ring = ring, shut = shut, falls = falls})

## Bends the bow so that its string passes through `nock`, a place in the world, INF for unstrung by any hand. As `string` in tools/captain.gd.
func _string(n: Node3D, nock_w: Vector3) -> void:
	var nock := n.transform.affine_inverse() * nock_w if nock_w.is_finite() else Vector3(0.26, 0, 0)
	if not n.has_meta("cords"):
		var cords := []; var limbs := [null, null]
		for k in n.find_children("*", "Node3D", true, false):
			if k.name.begins_with("cord"): cords.append(k)
			elif k.name.begins_with("up"): limbs[0] = k
			elif k.name.begins_with("down"): limbs[1] = k
		if cords: var two: Node3D = cords[0].duplicate(); cords[0].get_parent().add_child(two); cords.append(two)
		var arrow := _arrow(); arrow.reparent(n, false); arrow.visible = false
		n.set_meta("cords", cords); n.set_meta("limbs", limbs); n.set_meta("arrow", arrow)
	var pull := maxf(nock.x - 0.26, 0.0); var bend := minf(pull * 0.24, 0.45); var limbs_: Array = n.get_meta("limbs")
	if limbs_[0]: limbs_[0].rotation.y = -bend
	if limbs_[1]: limbs_[1].rotation.y = bend
	var i := 0
	for c: Node3D in n.get_meta("cords"):
		var e := -1.0 if i == 0 else 1.0; i += 1; var tip := Vector3(0, 0, 0.20 * e) + Basis(Vector3.UP, bend * e) * Vector3(0.29, 0, 1.40 * e); var d := tip - nock
		c.transform = Transform3D(Basis(Quaternion(Vector3.FORWARD, d.normalized())) * Basis.from_scale(Vector3(1, 1, d.length())), nock)
	var a: Node3D = n.get_meta("arrow"); a.visible = pull > 0.0
	if a.visible: a.transform = Transform3D(Basis(Quaternion(Vector3.FORWARD, (Vector3(-0.03, 0, 0) - nock).normalized())), nock)

func _clear() -> void:
	hunts.clear()
	for a: Dictionary in flying: a.node.queue_free()
	flying.clear(); for q: Dictionary in rain.duplicate(): _drop(q)
	mark.visible = false; eyes.visible = false; if dark: _lamps(true)
func gone(_c: Dictionary) -> void: _clear()
func state(d: Dictionary) -> void:
	for r: Array in d.get("r", []): _ring(r[0], r[1], r[2])
	if d.get("dark", false): _lamps(false)
	var moved: Dictionary = d.get("s", {}); for k in moved: _shield(int(k), moved[k][0], moved[k][1], moved[k][2], true)
func on(a: Array) -> void:
	if a[0] == "rain": _ring(a[1], a[2], a[3])
	elif a[0] == "clear": _clear()
	elif a[0] == "shield":
		var broke: bool = not a[5]; _shield(a[1], Vector2(a[2], a[3]), a[4], a[5])
		if broke: var at: Vector2 = Keeps.frame(w.terrain, "nimrod") * Vector2(a[2], a[3]); var p := Vector3(at.x, w.terrain.height(at.x, at.y) + 1.0, at.y); w.fx.burst("land", p); w.fx.sparks(p, 20); f.sound("explode", p, 1.4)
	elif a[0] == "whole": _whole()
	elif a[0] == "hunt":
		var from_: Vector3 = Way.hatch(w.terrain, a[1]); var at := Vector3(a[2], w.terrain.height(a[2], a[3]) + 1.1, a[3])
		var v := _view(); if v: v.shutter(a[1], true)
		f.sound("cloth", from_, 1.6); hunts.append([a[1], from_, at, float(f.rows.nimrod.hunt_fly), false])
