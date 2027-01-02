extends Feature
## The captains as they are seen and fought: the giant and his acts, the bar at the top, the ring of his step, dust and shaking. The rules are in
## scripts/sim/parts/captains.gd. It says each act once, `captain` [id, act, x, z, yaw, seconds it has been going on, whom]; everything from there on is shown
## here, and whether a blow meets your own player this machine judges, by `Captains.meets`, as with raiders.

const View := preload("res://scripts/client/captain_view.gd")
const LASTS := ["sit", "stuck", "fall"]   ## poses that stay until the next act; all others give way to walking when their time is up
const SHOWN := 60.0   ## metres within which the bar is up
const LIES := 90.0    ## seconds a fallen one is left lying once the host has taken him away

var rows: Dictionary = Data.CAPTAINS
const SHOWS := {og = "res://scripts/client/captain_show.gd", agag = "res://scripts/client/captains/agag.gd", nimrod = "res://scripts/client/captains/nimrod.gd", tubal = "res://scripts/client/captains/tubal.gd"}
var shows := {}        ## id of the captain -> CaptainShow
var list := {}         ## id of his Ent -> what is known of him, see `_new`
var _bar: Control; var _name: Label; var _life: Control; var _shows := false
var _ring: MeshInstance3D; var _mark: StandardMaterial3D

func _ready() -> void:
	for eid: String in SHOWS: var x: CaptainShow = load(SHOWS[eid]).new(); x.name = eid; x.w = w; x.f = self; add_child(x); shows[eid] = x
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.70, 0.80, 0.93, 1.0]); g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 256; t.height = 256; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	_mark = StandardMaterial3D.new(); _mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _mark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _mark.albedo_texture = t
	var p := PlaneMesh.new(); p.size = Vector2(2, 2); p.material = _mark; _ring = MeshInstance3D.new(); _ring.mesh = p; _ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _ring.visible = false; add_child(_ring)

func hello(d: Dictionary) -> void: state(d)
## Who joins gets what each of them is doing, see `Captains.state`.
func state(d: Dictionary) -> void:
	for q: Array in d.get("c", []): if not list.has(q[Rows.CaptainState.ID]): _new(q[Rows.CaptainState.ID], q[Rows.CaptainState.WHO], Vector3(q[Rows.CaptainState.X], _floor(q[Rows.CaptainState.X], q[Rows.CaptainState.Z]), q[Rows.CaptainState.Z]), q[Rows.CaptainState.YAW]); _begin(q.slice(1))
	for eid: String in d.get("x", {}): shows[eid].state(d.x[eid])
func on(m: String, d: Variant) -> bool:
	if m == "captain_x": shows[d[0]].on(d.slice(1)); return true
	if m != "captain": return false
	_begin(d); return true
func crowns() -> bool: return _shows
func aim(_o: Vector3, dir: Vector3) -> Dictionary:
	if w.player.on or w.player.vehicle or w.player.worm or not w.player.hands(): return {}
	for k: String in shows: var t: Dictionary = shows[k].aim(dir); if t: t.captain = k; return t
	return {}
func use(t: Dictionary) -> bool:
	if not t.has("captain"): return false
	shows[t.captain].use(t); return true
func blow(at_: Vector3, way: Vector3, _most: int) -> void: for x: CaptainShow in shows.values(): x.blow(at_, way)

func _new(eid: int, who: String, spot: Vector3, yaw: float) -> Dictionary:
	var v: Node3D = View.new(who); add_child(v)
	var c := {id = eid, who = who, view = v, act = "walk", len = 1.0, hits = PackedFloat32Array(), t = 0.0, at = spot, yaw = yaw, aim = yaw, whom = 0, hold = false, far = 0.0, going = 0.0, again = false, met = {}, gone = 0.0, seen = false, next = [], wait = 0.0}
	list[eid] = c; return c
## Who that is. What he does is often heard before a snapshot has brought him, and then the keep he does it in names him.
func _who(eid: int, at_ := Vector3.INF) -> String:
	var e: Dictionary = w.ents.view.get(eid, {}) if w else {}; if View.WHO.has(e.get("sub", "")): return e.sub
	var k := Keeps.here(w.terrain, Vector2(at_.x, at_.z), 2.0) if w and at_.is_finite() else ""
	return k if View.WHO.has(k) else "og"
func _floor(x: float, z: float) -> float: return w.terrain.height(x, z) if w else 0.0
func _begin(d: Array) -> void:
	var eid: int = d[Rows.Captain.ID]; var p := Vector3(d[Rows.Captain.X], _floor(d[Rows.Captain.X], d[Rows.Captain.Z]), d[Rows.Captain.Z])
	var c: Dictionary = list.get(eid, {}); if c.is_empty(): c = _new(eid, _who(eid, p), p, d[Rows.Captain.YAW])
	if c.hold: return
	if not w or not w.ents.view.has(eid): c.at = p
	# He is seen as late as every enemy is. Until then what he was doing goes on, or a blow near its end would be cut off.
	var since: float = float(d[Rows.Captain.SECONDS]) - (w.ents.beat.lag if w else 0.0); c.next = [d[Rows.Captain.ACT], d[Rows.Captain.YAW], d[Rows.Captain.WHOM]]; c.wait = -since
	if since >= 0.0: _next(c, since)
func _next(c: Dictionary, since: float) -> void: var q: Array = c.next; c.next = []; _set_act(c, q[0], since); c.aim = q[1]; c.whom = q[2]
func _set_act(c: Dictionary, name_: String, since: float) -> void:
	var a: Dictionary = rows.get(c.who, {}).get("acts", {}).get(name_, {})
	c.act = name_; c.t = since; c.len = float(a.get("len", 2.0)); c.hits = PackedFloat32Array(a.get("hit", [])); c.again = true; c.met = {}; c.gone = 0.0; shows[c.who].begun(c, since)
	if since < 0.3 and name_ in ["sweep1", "sweep2", "great", "great3", "hand", "stamp"]:
		if name_ == "stamp" and w: for i in 5: w.fx.burst("land", c.at + Vector3(cos(i * 2.4) * 3.0, 4.0, sin(i * 2.4) * 3.0))   # dust comes down from overhead
		sound("cloth" if name_ == "stamp" else "swing", c.at + Vector3.UP * 3.0, 0.45)
func sound(n: String, spot: Vector3, pitch := 1.0) -> void: Sfx.play(n, spot, pitch)

# ---------------------------------------------------------------- for scenes
func act(eid: int, name_: String, at_: Vector3, yaw: float, since: float) -> void:
	var c: Dictionary = list.get(eid, {}); if c.is_empty(): c = _new(eid, _who(eid, at_), at_, yaw)
	c.at = at_; c.yaw = yaw; c.aim = yaw; c.next = []; _set_act(c, name_, since)
## A scene moves him: the act alone, where he already is.
func pose(eid: int, name_: String, since: float) -> void:
	var c: Dictionary = list.get(eid, {}); if c.is_empty(): c = _new(eid, _who(eid), Vector3.ZERO, 0.0)
	c.next = []; _set_act(c, name_, since)
func hold(eid: int, on_: bool) -> void:
	var c: Dictionary = list.get(eid, {}); if c.is_empty(): if not on_: return
	if c.is_empty(): c = _new(eid, _who(eid), Vector3.ZERO, 0.0)
	c.hold = on_
func at(eid: int) -> Transform3D: var c: Dictionary = list.get(eid, {}); return Transform3D(Basis(Vector3.UP, c.yaw), c.at) if c else Transform3D.IDENTITY
func joint(eid: int, n: int) -> Transform3D: var c: Dictionary = list.get(eid, {}); return c.view.joint(n) if c else Transform3D.IDENTITY

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	for e: Dictionary in w.ents.view.values():
		if e.kind == "enemy" and View.WHO.has(e.sub) and not list.has(e.id):   # nobody has said what he does: unhurt he still sits
			var q := _new(e.id, e.sub, Vector3(e.pos.x, _floor(e.pos.x, e.pos.y), e.pos.y), e.yaw); if e.get("hp", 1.0) >= 1.0: q.act = "sit"
	_shows = false; _ring.visible = false; var near := {}
	for eid: int in list.keys():
		var c: Dictionary = list[eid]; var e: Dictionary = w.ents.view.get(eid, {}); var was_t: float = c.t; c.t += dt * shows[c.who].pace(c)
		if c.next and not c.hold: c.wait -= dt; if c.wait <= 0.0: _next(c, -c.wait)
		if not e.is_empty(): c.seen = true; c.gone = 0.0
		elif c.seen and not c.hold: c.gone += dt
		if c.gone > (LIES if c.act == "fall" else 1.0): shows[c.who].gone(c); c.view.queue_free(); list.erase(eid); continue
		var was: Vector3 = c.at
		if not c.hold and not e.is_empty() and c.act != "fall": c.at = Vector3(e.pos.x, _floor(e.pos.x, e.pos.y), e.pos.y)
		var moved := Vector2(c.at.x - was.x, c.at.z - was.z).length(); if moved > 3.0: moved = 0.0
		var over: bool = c.act == "walk" or c.t > maxf(c.len, c.hits[-1] + 0.3 if c.hits else 0.0) and not c.act in LASTS
		c.far += moved; c.going = move_toward(c.going, 1.0 if moved / maxf(dt, 1e-3) > 0.25 else 0.0, dt * 4.0)
		if c.act == "sit" and c.going > 0.5 and not c.hold: c.act = "walk"
		if not c.hold: c.yaw = lerp_angle(c.yaw, float(e.yaw) if over and not e.is_empty() else float(c.aim), 1.0 - exp(-dt * 8.0))
		var far: bool = w.cam_pos().distance_to(c.at) > Levels.plain(View.FAR)
		if far != c.view.is_far: c.view.show_far(far)
		var t0: float = was_t
		c.view.put(c.at, c.yaw, "walk" if over else c.act, c.t, c.len, c.hits, c.far, c.going, dt, c.again); c.again = false
		_effects(c, t0); shows[c.who].step(c, t0, dt); _judge(c); _ground(c)
		var d: float = w.player.pos.distance_to(c.at)
		if d < SHOWN and not c.act in ["sit", "fall"] and (near.is_empty() or d < near.d): near = {d = d, c = c, hp = clampf(e.get("hp", 1.0), 0.0, 1.0)}
	_shows = not near.is_empty(); _show_bar(near)

func _passed(c: Dictionary, t0: float, at_: float) -> bool: return t0 < at_ and c.t >= at_
func _shake(at_: Vector3, v: float) -> void: w.shake(v * (1.0 - clampf(w.cam_pos().distance_to(at_) / 40.0, 0.0, 1.0)))
## Dust, shaking and sound where something of him meets the ground.
func _effects(c: Dictionary, t0: float) -> void:
	for h: float in c.hits:
		if not _passed(c, t0, h): continue
		if c.act in ["great", "great3"]:
			var end: Vector3 = c.view.reach(3.0); end.y = _floor(end.x, end.z); w.fx.burst("blast", end); w.fx.burst("land", end); _shake(end, 0.7); sound("explode", end, 0.6)
		elif c.act == "stamp": w.fx.burst("land", c.at); for i in 8: w.fx.burst("land", c.at + Vector3(cos(i * TAU / 8.0), 0.1, sin(i * TAU / 8.0)) * 2.0)
		if c.act == "stamp": _shake(c.at, 0.6); sound("land", c.at, 0.5)
		elif c.act in ["sweep1", "sweep2"]: sound("swing", c.view.reach(2.0), 0.35)
		elif c.act == "hand": sound("swing", c.at + Vector3.UP * 2.5, 0.7)
	if c.act == "free" and _passed(c, t0, c.len * 0.7): var p: Vector3 = c.view.reach(3.0); p.y = _floor(p.x, p.z); w.fx.burst("blast", p); _shake(p, 0.8); sound("explode", p, 0.5)
	if c.act == "fall" and _passed(c, t0, c.len * 0.97):
		for i in 6: w.fx.burst("land", c.at + Basis(Vector3.UP, c.yaw) * Vector3((i % 2) * 1.2 - 0.6, 0.1, -0.8 * i + 0.8))
		_shake(c.at, 0.9); sound("explode", c.at, 0.45)
	if c.act == "rage" and _passed(c, t0, c.len * 0.3): _shake(c.at, 0.5); sound("horn", c.at, 0.5)
## The ring of his step: faint where it will reach while the foot is up, bright where it runs.
func _ground(c: Dictionary) -> void:
	if c.act != "stamp" or not c.hits: return
	var a: Dictionary = rows.get(c.who, {}).get("acts", {}).get("stamp", {}); var s: Array = a.get("shape", ["ring", 7.0, 9.0]); var since: float = c.t - c.hits[0]
	var full: float = s[1]; var r := full if since < 0.0 else since * float(s[2]) if since * float(s[2]) <= full else -1.0
	if r <= 0.05 or c.t < 0.0: return
	_ring.visible = true; _ring.position = c.at + Vector3.UP * 0.06; _ring.scale = Vector3(r / 0.93, 1.0, r / 0.93)
	_mark.albedo_color = Color(0.93, 0.66, 0.24, 0.15 + 0.3 * clampf(c.t / c.hits[0], 0.0, 1.0)) if since < 0.0 else Color(1.0, 0.82, 0.45, 0.95)

# ---------------------------------------------------------------- whether it meets you
## Each moment of a blow is asked about once, when it comes: a ring takes its time to where you stand. A wall or a post between stops it, and nobody is hurt in a scene.
func _judge(c: Dictionary) -> void:
	if w.player.dead or not rows.get(c.who, {}).get("acts", {}).get(c.act, {}).has("shape"): return
	var p: Vector3 = w.player.pos; var times: Array = Captains.when(c.who, c.act, Vector2(p.x - c.at.x, p.z - c.at.z).length())
	for i in times.size():
		if c.met.has(i) or c.t < times[i]: continue
		c.met[i] = true; if c.t > times[i] + 0.4 or Scene.running(): continue   # long over for who has only just come
		var how := {air = maxf(0.0, p.y - _floor(p.x, p.z)), sneak = w.player.held("sneak"), dash = w.player.dodge_t > 0.0}
		if not Captains.meets(c.who, c.act, times[i], c.at, c.aim, p, how) or not KeepWalls.between(w.terrain, c.at, p): continue
		# The list is a row of `Rows.Strike`.
		w.struck([float(rows[c.who].acts[c.act].dmg) * shows[c.who].harm(c), Vector2(c.at.x, c.at.z), true, c.id, 0.0, 0.0, c.who, c.act])

# ---------------------------------------------------------------- the bar
func _make_bar() -> void:
	var box := UI.tag(Vector4(14, 2, 14, 5)); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.anchor_left = 0.5; box.anchor_right = 0.5; box.offset_left = -210; box.offset_right = 210; box.offset_top = 8; box.offset_bottom = 52
	var v := UI.v(1); _name = UI.label("", UI.NOTE, UI.BONE, "body", 700); _name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(_name)
	_life = UI.Gauge.new(UI.Gauge.BAR, Vector2(380, 8), UI.RUST); v.add_child(_life); box.add_child(v); _bar = box; w.hud.overlay.add_child(box)
func _show_bar(near: Dictionary) -> void:
	if near.is_empty():
		if _bar: _bar.visible = false
		return
	if _bar == null: _make_bar()
	_bar.visible = w.hud.win == null; var n: String = View.WHO[near.c.who][2]; if _name.text != n: _name.text = n
	_life.value = near.hp

# ---------------------------------------------------------------- made behind the loading cover
func warm(stand: Node3D) -> void:
	for who: String in rows: var v: Node3D = View.new(who); stand.add_child(v); v.scale = Vector3.ONE * 0.02; v.put(Vector3.ZERO, 0.0, "walk", 0.0, 1.0, PackedFloat32Array(), 0.0, 0.0, 0.016); v.show_far(false)
	for x: CaptainShow in shows.values(): x.warm(stand)
	if w.cine: w.cine.warm(stand)
	_ring.visible = true; _ring.scale = Vector3.ONE * 0.01; var r := _ring.duplicate() as MeshInstance3D; stand.add_child(r)
	if _bar == null and w.hud: _make_bar(); _bar.visible = false
