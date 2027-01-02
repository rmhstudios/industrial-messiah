class_name Scene
extends Node
## Plays a scene: a row of timed things that the eye, the captain, the lights and the ears do, in the world itself, on your own machine alone. A scene is
## data, see scenes/og.gd. Nothing is asked of the host and nothing is told to it, so nobody waits. `Player` goes on working out your own view, and
## this lays the scene over it, so that the way in and out is one movement and control is yours again whenever it ends, however it ends.

signal ended

const HOLD := 0.6        ## seconds of {use} that skip it
const AGAIN := 3.0       ## the second time in one garden: only its last seconds
const BACK := 0.4        ## seconds from where the eye is to your own, once skipped
const NEAR := 14.0       ## an enemy that sees you from nearer ends it, and none begins with one nearer than `CLEAR`
const CLEAR := 25.0

static var one: Scene    ## that of the world you are in
var w: World
var id := ""; var t := 0.0
var data := {}; var at := Transform3D.IDENTITY; var who := 0
var holds: Callable = func() -> bool: return Binds.down("use") or Pad.held("use")   ## the use key, asked although nothing else of yours is
var _held := 0.0; var _free := false; var _leave := -1.0; var _from := []   ## _free: the key was up since it began
var _due := {}; var _shade: ColorRect; var _g := 0.0; var _doused := []   ## _due: keep -> gate, the scene not yet played. _doused: [lamp, how bright it was]
var _at_pos := Vector3.ZERO; var _hurt := 0.0; var _down := {}; var _eye := Vector3.INF; var _fov := 70.0
var _ui: Control; var _title: Control; var _ring: UI.Ring; var _woke := {}; var _dark := false

static func play(name_: String, at_: Transform3D, folk: Array = []) -> bool: return one != null and one.begin(name_, at_, folk)
static func running() -> bool: return one != null and one.id != ""

func _enter_tree() -> void: one = self
func _exit_tree() -> void:
	stop(); if one == self: one = null
func _ready() -> void:
	var k: Feature = w.feature("keep"); if k and k.has_signal("at_gate"): k.at_gate.connect(_gate)
func _gate(keep: String, g: Transform3D) -> void: _due[keep] = g
## It is said once. With a window open, a raid on or an enemy by you it waits, and begins when you stand before that gate and nothing hinders.
func _try_due() -> void:
	for keep: String in _due:
		var g: Transform3D = _due[keep]; var l := g.affine_inverse() * w.player.pos
		if l.z > -0.5 and g.origin.distance_to(w.player.pos) < 14.0 and play(keep + "_gate", g): _due.erase(keep); return

## og_gate is the constant GATE in scenes/og.gd, og_wake WAKE.
static func read(name_: String) -> Dictionary:
	var i := name_.rfind("_"); var q := "res://scripts/client/scenes/%s.gd" % name_.left(i); if not ResourceLoader.exists(q): return {}
	return load(q).get_script_constant_map().get(name_.substr(i + 1).to_upper(), {})
func _key(name_: String) -> String: return "%d/%d/%s" % [w.terrain.seed, w.planet, name_]
## May one begin now, or go on? Not while you do something else, nor while anybody needs you.
func _quiet(far: float) -> bool:
	var p := w.player; var h = w.hud
	if not Settings.v.scenes or p.dead or p.vehicle or p.worm or p.on or p.puppet or w.title: return false
	if h.win != null or h.chat.visible or Con.shown() or is_instance_valid(h.last) or w.st.get("raid"): return false
	for q: int in w.ents.people: var a: Dictionary = w.ents.people[q]; if q != w.my_id and a.get("dead", false) and not _down.get(q, false): return false
	for e: Dictionary in w.ents.view.values():
		if e.kind == "worm" and e.get("sub", "") != "young" and e.get("state", "") in ["approach", "emerge"]:
			for q: int in w.ents.people: var a: Dictionary = w.ents.people[q]; if a.has("at") and Vector2(a.at.x, a.at.z).distance_to(e.pos) < 80.0: return false
		if e.kind == "enemy" and not e.get("sub", "") in Keeps.IDS and e.pos.distance_to(p.p2()) < far and KeepWalls.clear(w.terrain, p.pos, e.pos) and not _asleep(e): return false
	return true

## A keep's own garrison that is after nobody: one of its house, standing idle on a post of its map, see KeepRules. Whoever has someone to go for has left
## it or is winding up. A shooter stands where he is: he is after you if, as the host judges it, his chamber goes for whoever is where you are.
func _asleep(e: Dictionary) -> bool:
	if not e.get("state", "") in ["walk", "idle"]: return false
	var keep_id := Keeps.here(w.terrain, e.pos); if keep_id == "" or int(e.get("house", -1)) != Keeps.IDS.find(keep_id): return false
	var of := KeepRules.plan(keep_id); var on := func(tile: Vector2i) -> bool: return KeepRules.spot(w.terrain, keep_id, tile).distance_to(e.pos) < 1.5
	var c := -1
	for q: Dictionary in [of.posts, of.shots]:
		for n: int in q: if q[n].any(on): c = n
	for q: Array in of.keepers: if on.call(q[1]): c = q[0]
	if c < 0: return false
	var me := w.player.p2(); var far: float = Data.ENEMIES[e.sub].range; if far <= 6.0 or e.pos.distance_to(me) >= far: return true
	var r := KeepRules.room(w.terrain, keep_id, me); return r != c and not of.near.get(c, {}).has(r)

## The scene `name_` in the frame `at_`, where a keep stands in its place. folk: [the captain], else he is looked for. False: not now.
func begin(name_: String, at_: Transform3D, folk: Array = []) -> bool:
	var d := read(name_); if d.is_empty() or id != "": return false
	_down = {}; for q: int in w.ents.people: _down[q] = w.ents.people[q].get("dead", false)
	if not w.player.control or not _quiet(CLEAR): return false
	data = d; id = name_; at = at_; var v := _keep(); if v: at = v.gate_at()
	var seen: Array = Settings.profile.scenes; var again := _key(name_) in seen
	if not again: seen.append(_key(name_)); Settings.save()
	t = maxf(float(d.len) - AGAIN, 0.0) if again else 0.0
	who = int(folk[0]) if folk else _captain()
	_held = 0.0; _free = false; _leave = -1.0; _eye = Vector3.INF; _at_pos = w.player.pos; _hurt = w.hurt; _dark = false; _g = 0.0
	var p := w.player; p.pad_let_go(); p.control = false; p.filmed = true; p.film = self; _fov = p.cam.fov
	var c := _captains(); if c and who: c.hold(who, true)
	for q: Array in d.cues: if q[0] <= t: _cue(q, true)
	_screen()
	return true
func _keep() -> KeepView:
	var k: Feature = w.feature("keep"); return k.props(data.keep) if k and k.has_method("props") else null
func _captains() -> Feature: return w.feature("captains")
func _captain() -> int:
	for n in w.ents.view: var e: Dictionary = w.ents.view[n]; if e.kind == "enemy" and e.get("sub", "") == data.keep: return n
	return 0

## Over, at once: everything is given back.
func stop() -> void:
	if id == "": return
	id = ""; var p := w.player
	if is_instance_valid(p):
		p.filmed = false; p.film = null; if p.is_inside_tree(): p.cam.fov = _fov
		var h = w.hud
		if is_instance_valid(h):
			p.control = h.win == null and not h.chat.visible and not is_instance_valid(h.last) and not Con.shown()
			for c: Control in [h.main, h.right, h.radar, h.overlay]: c.modulate.a = 1.0
	var c := _captains(); if c and who: c.hold(who, false)
	var v := _keep(); if v and _dark: v.fires(true)
	_douse(v, false)
	if is_instance_valid(_ui): _ui.queue_free()
	ended.emit()

func _process(dt: float) -> void:
	_watch(); if id == "": _try_due()
	if id == "": return
	if w.hurt > _hurt + 0.001 or not _quiet(NEAR) or w.player.pos.distance_to(_at_pos) > 8.0: stop(); return
	_hurt = w.hurt
	var h: bool = holds.call(); if not h: _free = true
	_held = _held + dt if h and _free and _leave < 0.0 else 0.0
	_ring.visible = _held > 0.0; _ring.value = _held / HOLD
	if _held >= HOLD: _leave = 0.0; _held = 0.0; _from = []; _ring.visible = false; if is_instance_valid(_title): _title.visible = false
	if _leave >= 0.0:
		_leave += dt; if _leave >= BACK: stop()
		return
	var was := t; t += dt
	for q: Array in data.cues: if q[0] > was and q[0] <= t: _cue(q, false)
	if t >= float(data.len): stop()
## A captain wakes: the host says so in the row of his keep, and whoever stands in the court sees it.
func _watch() -> void:
	var k: Feature = w.feature("keep"); if not k or not "rows" in k: return
	for q: String in k.rows:
		var now := int(k.rows[q][6]); var was: int = _woke.get(q, -1); _woke[q] = now; if now != 1 or was == 1 or was < 0: continue
		var tile := Keeps.tile(Keeps.to_map(w.terrain, q, w.player.p2()))
		if KeepRules.plan(q).of.get(tile, KeepRules.OUT) == KeepRules.COURT: stop(); begin(q + "_wake", k.props(q).gate_at())

## One thing of the row. past: it went by before the scene began, so only what stays is done.
func _cue(q: Array, gone: bool) -> void:
	match q[1]:
		"pose":
			var c := _captains(); if c and who: c.pose(who, q[2], t - float(q[0]))
		"sound": if not gone: Sfx.play(q[2], at * q[3] if q[3] != null else null, q[4], q[5])
		"dust": if not gone: w.fx.burst("land", at * q[2])
		"print":
			var p: Vector3 = at * q[2]; p.y = w.terrain.height(p.x, p.z); w.tv.stamp(p, at.basis.get_euler().y + deg_to_rad(q[3]), 0.8, 1.8, 0.11, 0.04)
func _during(what: String) -> Array:
	for q: Array in data.cues: if q[1] == what and t >= float(q[0]) and t < float(q[2]): return q
	return []

# ---------------------------------------------------------------- the eye
## Where the scene's own eye is at second s, in its frame: [from, to, degrees]. A curve through the keys that rests at both ends.
static func along(d: Dictionary, s: float) -> Array:
	var k: Array = d.cam; var i := 0
	while i < k.size() - 2 and s >= float(k[i + 1][0]): i += 1
	var a: Array = k[maxi(i - 1, 0)]; var b: Array = k[i]; var c: Array = k[i + 1]; var e: Array = k[mini(i + 2, k.size() - 1)]
	var span := float(c[0]) - float(b[0]); var u := clampf((s - float(b[0])) / span, 0.0, 1.0); var o := []
	for n in [1, 2]: o.append((b[n] as Vector3).cubic_interpolate_in_time(c[n], a[n], e[n], u, span, float(a[0]) - float(b[0]), float(e[0]) - float(b[0])))
	o.append(lerpf(b[3], c[3], smoothstep(0.0, 1.0, u))); return o
## Before `Player` works out its view: its own lens back.
func before() -> void: w.player.cam.fov = _fov
## You stand where the scene's eye looks past: then it goes on along its own line until you are behind it, and nobody's back hides the captain. Smoothly,
## however near the line you are: you stand still and it moves. eye, look, feet of the body -> where the eye is.
static func past(eye: Vector3, look: Vector3, body: Vector3) -> Vector3:
	var a := Vector2(look.x - eye.x, look.z - eye.z); var b := Vector2(body.x - eye.x, body.z - eye.z); var l := a.length(); if l < 0.5: return eye
	var u := b.dot(a) / (l * l); if u <= -0.2 or u >= 0.85: return eye
	var v := clampf(u, 0.0, 1.0); var off := (b - a * v).length(); var under := lerpf(eye.y, look.y, v) - 0.5 * v * l - (body.y + 1.9)   # how far the line's lower view passes over your head
	var w_ := (1.0 - smoothstep(1.0, 2.0, off)) * (1.0 - smoothstep(-0.4, 0.4, under)) * smoothstep(-0.2, 0.0, u) * (1.0 - smoothstep(0.6, 0.85, u))
	return eye.lerp(look, clampf(u + 0.4 / l, 0.0, 0.7) * w_)

## After it: the scene laid over your view, wholly in the middle and not at all at either end.
func shoot(_dt: float) -> void:
	var cam := w.player.cam; var mine := cam.global_transform; _fov = cam.fov
	var q := along(data, t); var pos: Vector3 = at * q[0]; var look: Vector3 = at * q[1]; var fov: float = q[2]
	pos = past(pos, look, w.player.pos); pos.y = maxf(pos.y, w.terrain.height(pos.x, pos.z) + 0.35)
	var theirs := Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)
	var k := smoothstep(0.0, 1.0, t / float(data.enter)) * smoothstep(0.0, 1.0, (float(data.len) - t) / float(data.out))
	if _leave >= 0.0:
		if _from.is_empty(): _from = [_last, _lens]
		theirs = _from[0]; fov = _from[1]; k = 1.0 - smoothstep(0.0, 1.0, _leave / BACK)
	var out := mine.interpolate_with(theirs, k); var walls := KeepWalls.at(w.terrain, out.origin, 40.0)
	if walls:
		if k < 0.999:   # on the way from your head or back to it no wall comes between
			out.origin = KeepWalls.eye(w.terrain, mine.origin, out.origin)
		elif _eye.is_finite():   # and on its own way it stops short of one
			var by := out.origin - _eye; var l := by.length(); if l > 0.001 and l < 1.5 and walls.reach(_eye, by / l, l) < l: out.origin = _eye   # left far behind it goes on: better through a veil than stuck at your neck
	_eye = out.origin; cam.global_transform = out; cam.fov = lerpf(_fov, fov, k); cam.near = 0.05 if k > 0.02 else cam.near
	_last = out; _lens = cam.fov
	w.player.filmed = k > 0.15
	_light(k)
var _last := Transform3D.IDENTITY; var _lens := 70.0
## Dusk and the fires, told anew in every frame: the world and the keep set them back by themselves.
func _light(k: float) -> void:
	var dusk := _during("dusk"); if dusk and _leave < 0.0: w.sky.clock = lerp_angle(w.sky.clock * TAU, float(dusk[3]) * TAU, k) / TAU; w.sky.clock = fposmod(w.sky.clock, 1.0); w.sky.update()
	var v := _keep(); var dark := not _during("dark").is_empty() and _leave < 0.0
	if v and (dark or _dark): v.fires(not dark); _douse(v, dark); _dark = dark
	_g = move_toward(_g, _gloom(), get_process_delta_time() * 4.0); _shade.color.a = _g * k
	var h = w.hud; for c: Control in [h.main, h.right, h.radar, h.overlay]: c.modulate.a = 1.0 - clampf(k * 3.0, 0.0, 1.0)
	if is_instance_valid(_title):
		var q: Array = data.title; _title.modulate.a = minf(clampf((t - q[0]) / 0.5, 0.0, 1.0), clampf((q[1] - t) / 0.5, 0.0, 1.0))

## Its flames out is not yet dark while its lamps still shine: they are turned down, and up again. The keep lights them by these rows.
func _douse(v: KeepView, on: bool) -> void:
	if on and v:
		if _doused.is_empty(): for l: Array in v.lamps: if l[4] != "angel": _doused.append([l, l[3]])   # not by the row as a key: it changes
		for q: Array in _doused: q[0][3] = 0.0
	elif not on:
		for q: Array in _doused: q[0][3] = q[1]
		_doused.clear()
## How black a "dark" row has made it: and a blow on the iron shows all of it for a moment.
func _gloom() -> float:
	var q := _during("dark"); if q.is_empty() or _leave >= 0.0: return 0.0
	var g: float = q[3] if q.size() > 3 else 0.62
	for c: Array in data.cues: if c[1] == "sound" and c[2] == "clang" and t >= float(c[0]) and t < float(c[0]) + 0.35: g *= clampf((t - float(c[0])) / 0.35, 0.15, 1.0)
	return g

## The one title, and the ring that fills while {use} is held. Nothing else is written.
func _screen() -> void:
	_ui = Control.new(); _ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.hud.root.add_child(_ui); _ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade = ColorRect.new(); _shade.color = Color(UI.BONE.darkened(0.8), 0.0); _shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _ui.add_child(_shade); _shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring = UI.Ring.new(54.0); var key := UI.Keys.make("{use}", 16, 0.5); key.set_anchors_preset(Control.PRESET_FULL_RECT); key.size_flags_vertical = Control.SIZE_FILL; _ring.add_child(key); _ring.color = UI.SPICE; _ring.visible = false; _ui.add_child(_ring)
	_ring.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 36)
	_title = null; if data.title.is_empty(): return
	var v := _titles(Data.KEEPS.names[Keeps.IDS.find(data.keep)], data.title[2]); _title = v; _ui.add_child(v); v.modulate.a = 0.0
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 110); v.grow_horizontal = Control.GROW_DIRECTION_BOTH; v.grow_vertical = Control.GROW_DIRECTION_BEGIN
static func _titles(name_: String, line: String) -> Control:
	var v := UI.v(2); v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Label in [UI.title(name_, 44, UI.INK), UI.label(line, 30, UI.INK, "body", 700)]:   # light letters rimmed dark: they stand on a bright floor as on a dark hall
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_constant_override("outline_size", 14); l.add_theme_color_override("font_outline_color", UI.BONE)
		l.add_theme_color_override("font_shadow_color", Color(UI.BONE, 0.5)); l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 3); l.add_theme_constant_override("shadow_outline_size", 26); v.add_child(l)
	return v
## Behind the loading cover: the letters of every title in their size, and the rows of every scene read. Called by the feature `captains`, as this is none.
var _read := []
func warm(stand: Node3D) -> void:
	for keep: String in Keeps.IDS:
		for part: String in ["_gate", "_wake"]:
			var d := read(keep + part); _read.append(d)
			if d.get("title", []): var v := _titles(Data.KEEPS.names[Keeps.IDS.find(keep)], d.title[2]); v.theme = w.hud.root.theme; stand.add_child(v)
