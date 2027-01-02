extends CaptainShow
## What is seen and heard of Agag alone, see `CaptainShow`: the two beside him, shrouded or with gold, their blows, which this machine judges for your own player,
## his bangles, and the lights of the court that sink at half. A false one casts no shadow and makes no sound: that tells him from the true one.

const View := preload("res://scripts/client/captain_view.gd")
var three := false
var others := {}    ## id of the Ent -> {view, t: seconds since it struck, < 0: not, at, yaw, from, met}
var _spare := {}    ## "agag_shade" or "agag" -> views that are made and wait
var _fallen: Array = []   ## [view, seconds]: veils that sink to the ground
var _dark := false
var down := {}      ## veil -> "cut" or "burn"
const Way := preload("res://scripts/sim/parts/captains/agag.gd")

func _take(kind: String) -> Node3D:
	var l: Array = _spare.get(kind, []); var v: Node3D = l.pop_back() if l else View.new(kind)
	if v.get_parent() == null:
		add_child(v); v.set_meta("kind", kind)
		if kind == "agag": for m: GeometryInstance3D in v.find_children("*", "GeometryInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.visible = true; return v
func _back(v: Node3D) -> void: v.visible = false; var k: String = v.get_meta("kind"); if not _spare.has(k): _spare[k] = []; _spare[k].append(v)
func warm(stand: Node3D) -> void:
	for kind in ["agag_shade", "agag_shade", "agag", "agag"]:
		var v := _take(kind); v.put(Vector3.ZERO, 0.0, "walk", 0.0, 1.0, PackedFloat32Array(), 0.0, 0.0, 0.016)
		var figure: Node3D = View.new(kind); stand.add_child(figure); figure.scale = Vector3.ONE * 0.02; figure.put(Vector3.ZERO, 0.0, "walk", 0.0, 1.0, PackedFloat32Array(), 0.0, 0.0, 0.016)
		_back(v)
func _place(three_: bool, ids: Array) -> void:
	if three_ != three:
		for id: int in others.keys(): _back(others[id].view); others.erase(id)
		three = three_; _lights(not three)
	for id: int in others.keys():
		if not id in ids:   # it falls: the veil sinks
			var o: Dictionary = others[id]; _fallen.append([o.view, 0.0]); others.erase(id); Sfx.play("cloth", o.at, 0.8)
	for id: int in ids:
		if id and not others.has(id): others[id] = {view = _take("agag" if three else "agag_shade"), t = -1.0, at = Vector3.ZERO, yaw = 0.0, met = false, fixed = false, far = 0.0}
func _lights(on_: bool) -> void:
	if on_ == not _dark: return
	_dark = not on_
	var k: Feature = w.feature("keep") if w else null; var v: Object = k.props("agag") if k and k.has_method("props") else null
	if v: v.snuff(not on_)
func _keep() -> KeepView:
	var k: Feature = w.feature("keep") if w else null; return k.props("agag") if k and k.has_method("props") else null
func _veil(k: int, how: String, at_once := false) -> void:
	if how == "hang": down.erase(k)
	else: down[k] = how
	var v := _keep(); if v: v.veil(k, how, at_once)
func state(d: Dictionary) -> void:
	_place(d.get("three", false), d.get("others", []))
	var v: Dictionary = d.get("v", {}); for k in v: _veil(int(k), v[k], true)
## A blade before a hanging veil cuts it, while he fights.
func blow(at: Vector3, way: Vector3) -> void:
	if not f.list.values().any(func(c): return c.who == "agag" and not c.act in ["sit", "fall"]): return
	var p := Vector2(at.x, at.z); var fwd := Vector2(way.x, way.z).normalized()
	for k in Keeps.things("agag", "agag_veil").size():
		if down.has(k): continue
		var q: Array = Way.ends(w.terrain, k); var near := Geometry2D.get_closest_point_to_segment(p, q[0], q[1])
		if near.distance_to(p) < 2.6 and fwd.dot((near - p).normalized()) > 0.4: ask(["veil", k, w.player.blade.wielded()]); return
func on(a: Array) -> void:
	match a[0]:
		"others": _place(a[1], a[2])
		"strike":
			var o: Dictionary = others.get(a[1], {}); if o.is_empty(): return
			o.t = -(w.ents.beat.lag if w else 0.0); o.met = false; o.fixed = true; o.at = Vector3(a[2], w.terrain.height(a[2], a[3]) if w else 0.0, a[3]); o.yaw = a[4]
		"over": _place(false, []); _lights(true)
		"veil": _veil(a[1], a[2]); var q: Array = Way.ends(w.terrain, a[1]); var m: Vector2 = (q[0] + q[1]) * 0.5; Sfx.play("cloth", Vector3(m.x, w.terrain.height(m.x, m.y) + 2.0, m.y), 1.2)
		"whole": for k: int in down.keys(): _veil(k, "hang", true)
		"stir":
			var v := _keep(); if v and a[1] >= 0: v.stir(a[1]); Sfx.play("cloth", w.player.pos, 0.7)
## Bangles on each beat of the true one.
func step(c: Dictionary, t0: float, dt: float) -> void:
	for h: float in c.hits: if t0 < h - 0.25 and c.t >= h - 0.25: Sfx.play("clang", c.at, 2.4 if c.act != "thrust" else 1.2)
	for h: float in c.hits: if t0 < h and c.t >= h: Sfx.play("swing", c.at + Vector3.UP * 1.5, 1.3)
	var a: Dictionary = Data.CAPTAINS.agag.acts.shade
	for id: int in others:
		var o: Dictionary = others[id]; var e: Dictionary = w.ents.view.get(id, {}); var striking: bool = o.fixed and o.t < a.len
		if o.fixed: o.t += dt
		var was: Vector3 = o.at
		if not striking and not e.is_empty(): o.fixed = false; o.at = Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y), e.pos.y); o.yaw = float(e.yaw)
		var moved := Vector2(o.at.x - was.x, o.at.z - was.z).length(); o.far += moved if moved < 2.0 else 0.0
		o.view.visible = o.at != Vector3.ZERO   # the message is here before the snapshot
		o.view.put(o.at, o.yaw, "shade" if striking and o.t >= 0.0 else "walk", maxf(o.t, 0.0) if striking else 0.0, a.len, PackedFloat32Array(a.hit), o.far, 1.0 if moved > 0.004 else 0.0, dt)
		if striking and not o.met and o.t >= a.hit[0]: o.met = true; _meets(c, o)
	for q: Array in _fallen.duplicate():
		q[1] += dt; var v: Node3D = q[0]; v.position.y -= dt * 2.2
		if q[1] > 0.9: v.position.y = 0.0; _back(v); _fallen.erase(q)
func _meets(c: Dictionary, o: Dictionary) -> void:
	if not w or w.player.dead or Scene.running(): return
	var p: Vector3 = w.player.pos; var how := {dash = w.player.dodge_t > 0.0}
	if not Captains.meets("agag", "shade", Data.CAPTAINS.agag.acts.shade.hit[0], o.at, o.yaw, p, how) or not KeepWalls.between(w.terrain, o.at, p): return
	# The list is a row of `Rows.Strike`.
	w.struck([float(Data.CAPTAINS.agag.acts.shade.dmg), Vector2(o.at.x, o.at.z), true, c.id, 0.0, 0.0, "agag", "shade"])
func gone(_c: Dictionary) -> void: _place(false, []); _lights(true)
