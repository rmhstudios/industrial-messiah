extends Feature
## What the console shows and does in the world of this machine: flying through walls, readings over the picture, where you look. Its commands
## are in scripts/con_commands.gd, the host's half is the part `dev`.

const PACE := 16.0; const QUICK := 60.0; const EDGE := 1000.0; const DEEP := 3.0    ## m/s, how far out and how far under the ground one flies
const FAR := 60.0; const TAGS := 24; const CURVE := 160                             ## metres to which `ent_text 2` reads, how many at once, pictures in the curve
const RADIUS := {worm = 9.0, harvester = 4.0, thopter = 4.0, dove = 3.0, eagle = 5.0, airlifter = 8.0, wreck = 4.0, ark = 12.0, chariot = 2.0}   ## metres around the middle in which something is looked at. Others: 1
var _names := {}; var _sheet := CanvasLayer.new(); var _root := Control.new(); var _fade := ColorRect.new(); var _fading: Tween
var _pos: Label; var _fps: Label; var _speeds: Label; var _net: Label; var _graph := Curve_.new(); var _tags: Array[Label] = []; var _crew := UI.tag(Vector4(22, 14, 22, 14)); var _rows: Array[Label] = []
var _on := false; var _t := 0.0; var _avg := 0.016; var _probing := false; var _spent := {}; var _hid := false; var _line := [0.0, 0.0]; var _line_at := 0; var _what := {}; var _sham := false

## Frame times, the newest at the right. A line at 60 and one at 30 pictures a second.
class Curve_ extends Control:
	const HIGH := 1000.0 / 24.0; var ms := PackedFloat32Array(); var at := 0
	func _init() -> void: ms.resize(CURVE); custom_minimum_size = Vector2(CURVE * 2, 90); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func add(x: float) -> void: ms[at] = x; at = (at + 1) % CURVE; if is_visible_in_tree(): queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UI.INK, 0.55)); for f in [30.0, 60.0]: var y: float = size.y * (1.0 - 1000.0 / f / HIGH); draw_line(Vector2(0, y), Vector2(size.x, y), Color(UI.BONE, 0.35))
		var l := PackedVector2Array(); for i in CURVE: l.append(Vector2(i * size.x / (CURVE - 1), size.y * (1.0 - clampf(ms[(at + i) % CURVE] / HIGH, 0.0, 1.0))))
		draw_polyline(l, UI.SPICE, 1.5)

func _ready() -> void:
	for k in Dev.things(): var d: Dictionary = Dev.things()[k]; _names[d.kind + "|" + d.sub] = d.name
	_sheet.layer = 6; add_child(_sheet); _fade.color = Color(0, 0, 0, 0); _root.theme = UI.theme()
	for c: Control in [_fade, _root]: c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; _sheet.add_child(c)
	for i in TAGS: var l := _label(13, _root); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.size = Vector2(260, 0); _tags.append(l)
	var top := UI.v(2); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.hud.anchor(top, 0.0, 0.0, Vector2(24, 240), Vector2(420, 0), _root); _fps = _label(15, top); _pos = _label(15, top); _speeds = _label(14, top)
	var low := UI.v(4); low.mouse_filter = Control.MOUSE_FILTER_IGNORE; low.alignment = BoxContainer.ALIGNMENT_END; w.hud.anchor(low, 1.0, 1.0, Vector2(-CURVE * 2 - 24, -330), Vector2(CURVE * 2, 150), _root); _net = _label(14, low); low.add_child(_graph); _graph.visible = false
	var rows := UI.v(6); for i in Data.MAX_PLAYERS: var l := UI.label("", UI.TEXT); l.visible = false; _rows.append(l); rows.add_child(l)
	_crew.visible = false; _crew.grow_horizontal = Control.GROW_DIRECTION_BOTH; _crew.grow_vertical = Control.GROW_DIRECTION_BOTH; _crew.add_child(rows); w.hud.anchor(_crew, 0.5, 0.4, Vector2.ZERO, Vector2.ZERO, _root)
	if w.title: return
	ConCommands.draw_as(); if DisplayServer.get_name() == "headless": return
	_press = load("res://scripts/client/features/chronicles.gd").Press.new(get_tree().root.size); var pic := TextureRect.new(); pic.texture = get_tree().root.get_texture(); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.size = _press.size; _press.add_child(pic); add_child(_press)
func _label(size: int, to: Control) -> Label: var l := UI.label("", size, UI.BONE, "num", 500); w.hud.outline(l); l.visible = false; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; to.add_child(l); return l
func _exit_tree() -> void:
	_probe(false); if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if not w.title and (Con.w == null or Con.w == w): ConCommands.left()

func on(m: String, d: Variant) -> bool:
	if not m in ["dev", "dev_do"]: return false
	if not d is Array or d.size() < 2 or not d[0] is String: return true   # a host may be anybody: it says rows and gives a salt, and nothing it sends is ever run
	if m == "dev": ConCommands.heard(str(d[1]), d[0])
	elif d[0] == "salt": ConCommands.salted(d[1])
	elif d[0] == "cheats" and not d[1]: ConCommands.over()
	return true
func state(d: Dictionary) -> void:
	if w.title: return
	var v: Variant = d.get("vars"); ConCommands.told(v if v is Dictionary else {}); w.speed = clampf(Con.c.num("host_timescale"), Data.DEV.slow, Data.DEV.quick); w.gratis = d.get("free") is bool and d.free
	w.ward = 2 if _named(d.get("god")) else 1 if _named(d.get("buddha")) else 0
func _named(l: Variant) -> bool: return l is Array and w.my_id in l
## No cheats any more.
func honest() -> void:
	if _on: _land()
	_tint(0.0, 0.0); _hands(true)

# ---------------------------------------------------------------- where you look
## For the host: the place, and what stands there.
func ctx() -> Dictionary: var l := look(); return {at = l.at, ent = l.ent, building = l.building, yaw = w.player.yaw}
func look() -> Dictionary:
	var o: Vector3 = w.player.cam.global_position; var d: Vector3 = -w.player.cam.global_basis.z; var hit: Vector3 = w.terrain.nat.raycast(o, d, 600.0); if not hit.is_finite(): hit = o + d * FAR; hit.y = w.terrain.height(hit.x, hit.z)
	var far := o.distance_to(hit); var r := {at = hit, ent = 0, building = 0}
	var b: Factory.B = w.fac.look(o, d, minf(far, FAR)); var q := o
	for i in int(minf(far + 1.0, FAR) / 0.5):
		if b: break
		q += d * 0.5; var x: Factory.B = w.fac.at(Factory.tile(q)); if x and x.data.has("xf") and q.y < x.data.xf.origin.y + Data.TOP.get(x.type, 2.0) and q.y > x.data.xf.origin.y - 0.5: b = x; r.at = q
	if b: r.building = b.id
	var best := far + 2.0; if b: best = minf(best, o.distance_to(q) + 1.0) if q != o else best
	for e: Dictionary in w.ents.view.values():
		var m := _middle(e); var t := (m - o).dot(d); if t > 0.0 and t < best + _wide(e) and m.distance_to(o + d * t) < _wide(e) and t < best: best = t; r.ent = e.id; r.building = 0; r.at = m
	return r
func _wide(e: Dictionary) -> float: return Data.GIANTS[e.sub].radius if Data.GIANTS.has(e.sub) else RADIUS.get(e.kind, 1.0)
func _middle(e: Dictionary) -> Vector3: var p: Vector2 = e.pos; return Vector3(p.x, w.terrain.height(p.x, p.y) + minf(_wide(e) * 0.5, 4.0) + (0.5 if _wide(e) <= 1.0 else 0.0), p.y)

# ---------------------------------------------------------------- commands
## False: nothing came of it.
func does(n: String, a: PackedStringArray, _raw: String) -> bool:
	var p := w.player
	match n:
		"noclip":
			if _flies(): _land(); Con.say("noclip OFF")
			elif not _loose() or p.tumbling or p.guide.is_valid() or w.playing(): Con.say("Not from where you are", "warn"); return false
			else: _lift(); Con.say("noclip ON")
		"setpos":
			var v := _numbers(a, 2, 3); if v.is_empty(): Con.say("Usage:  setpos x y <z optional>"); return false
			if not _loose() or w.playing() or p.guide.is_valid() and not _flies(): Con.say("Not from where you are", "warn"); return false
			var to := Vector3(clampf(v[0], -EDGE, EDGE), 0.0, clampf(v[1], -EDGE, EDGE)); to.y = clampf(v[2], -EDGE, EDGE) if v.size() > 2 else w.terrain.height(to.x, to.z); _off_deck(); p.hop(to); p.vel = Vector3.ZERO; p.grounded = false; if not _flies(): _free_()
		"setang":
			var v := _numbers(a, 2, 3); if v.is_empty(): Con.say("Usage:  setang pitch yaw <roll optional>"); return false
			p.pitch = clampf(deg_to_rad(-v[0]), -1.45, 1.3); p.yaw = wrapf(deg_to_rad(v[1]), -PI, PI)
		"getpos": Con.say("setpos %.4f %.4f %.4f;setang %.4f %.4f 0.0000" % [p.pos.x, p.pos.z, p.pos.y, rad_to_deg(-p.pitch), rad_to_deg(p.yaw)])
		"thirdperson": p.view.see(false)
		"firstperson": p.view.see(true)
		"shake": var v := _numbers(a, 0, 1); w.shake(clampf(v[0], 0.0, 1.0) if v else 0.8)
		"fadein", "fadeout":
			var v := _numbers(a, 0, 5); if a and v.is_empty(): Con.say("Usage:  %s <time> <r g b>" % n); return false
			if v.size() > 3: _fade.color = Color(clampf(v[1] / 255.0, 0, 1), clampf(v[2] / 255.0, 0, 1), clampf(v[3] / 255.0, 0, 1), _fade.color.a)
			elif n == "fadeout": _fade.color = Color(0, 0, 0, _fade.color.a)
			if n == "fadein": _fade.color.a = 1.0
			_tint(float(n == "fadeout"), clampf(v[0], 0.0, 60.0) if v else 1.0)
		"screenshot": _shoot()
	return true
## So many numbers, or none at all.
static func _numbers(a: PackedStringArray, least: int, most: int) -> Array:
	if a.size() < least or a.size() > most: return []
	var r := Array(a).filter(func(s): return s.is_valid_float() and is_finite(s.to_float())).map(func(s): return s.to_float()); return r if r.size() == a.size() else []
func _tint(to: float, time: float) -> void:
	if _fading: _fading.kill()
	_fading = null; if time <= 0.0: _fade.color.a = to
	else: _fading = create_tween().set_ignore_time_scale(); _fading.tween_property(_fade, "color:a", to, time)

# ---------------------------------------------------------------- through everything
## On your own feet, on the ground or on the deck of the Behemoth.
func _loose() -> bool: var p := w.player; return p.stands() and p.vehicle == 0 and p.worm == 0 and not p.idle() and not p.puppet
func _flies() -> bool: return _on and w.player.guide == _fly
func _off_deck() -> void: if w.player.decked(): w.feature("village").leave()
func _lift() -> void: var p := w.player; _off_deck(); p.unbind(); p.swims = false; p.flight.launched = false; p.vel = Vector3.ZERO; p.grounded = false; p.guide = _fly; _on = true
func _fly(dt: float) -> void:
	var p := w.player; var l := p.walk.wish().rotated(Vector3.UP, -p.yaw); var way := Basis.from_euler(Vector3(p.pitch, p.yaw, 0)) * l
	way.y += float(p.key("jump") or p.control and Pad.held("jump")) - float(p.held("sneak")); p.vel = p.vel.lerp(way.limit_length(1.0) * (QUICK if p.held("run") else PACE), 1.0 - exp(-dt * 12.0))
	var to := (p.pos + p.vel * dt).clamp(Vector3(-EDGE, -EDGE, -EDGE), Vector3(EDGE, EDGE, EDGE)); to.y = maxf(to.y, w.terrain.height(to.x, to.z) - DEEP); p.pos = to; p.grounded = false; p.ground_speed = 0.0; p.body_yaw = lerp_angle(p.body_yaw, p.yaw, 1.0 - exp(-dt * 10.0))
func _land() -> void:
	var p := w.player; _on = false; if p.guide == _fly: p.unbind()
	p.vel = Vector3.ZERO; p.grounded = false; _free_()
## Inside of something solid or under the ground: on top of it.
func _free_() -> void:
	var p := w.player; var s := p.ground.surface(p.pos); if p.pos.y >= w.terrain.height(p.pos.x, p.pos.z) - 0.02 and s.size() < 3: return
	p.hop(Vector3(p.pos.x, p.ground.surface(Vector3(p.pos.x, EDGE, p.pos.z))[0], p.pos.z)); p.grounded = true

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	if w.title or _sham: return
	if _on and w.player.idle() and w.player.guide == _fly: w.player.unbind()   # swallowed or shut in without anybody leading them there: nobody flies about in a belly
	if _on and w.player.guide != _fly: _on = false; if w.player.dead and w.player.on == 0: var p := w.player; p.vel = Vector3.ZERO; p.pos.y = p.ground.surface(p.pos)[0]; _free_()   # something else has you. Whoever fell up there lies on the ground
	var c := Con.c; var real := dt / maxf(Engine.time_scale, 0.01); _avg = lerpf(_avg, real, 0.05); _t += real; var now := _t >= 0.1; if now: _t = 0.0
	var fps := int(c.num("cl_showfps")); _fps.visible = fps > 0; if fps == 1 and now: _fps.text = "%d fps" % roundi(1.0 / maxf(real, 0.0001))
	if fps == 2 and now: _fps.text = "%d fps   %.1f ms" % [roundi(1.0 / maxf(_avg, 0.0001)), _avg * 1000.0]
	_pos.visible = c.on("cl_showpos"); if _pos.visible: var p := w.player; _pos.text = "pos:  %.2f %.2f %.2f\nang:  %.2f %.2f 0.00\nvel:  %.2f" % [p.pos.x, p.pos.z, p.pos.y, rad_to_deg(-p.pitch), rad_to_deg(p.yaw), absf(p.vspd) if p.vehicle or p.worm else p.vel.length()]
	_measure(int(c.num("net_graph")), real, now); _probe(c.on("host_speeds")); if _probing: _tell_speeds(real)
	_label_things(int(c.num("ent_text")), now); _hands(c.on("r_drawviewmodel")); _show_crew(ConCommands.on("showscores")); _develop()
func _measure(n: int, real: float, now: bool) -> void:
	_graph.visible = n > 0; _net.visible = n > 0; if n > 0: _graph.add(real * 1000.0)
	else: return
	if n > 1 and Time.get_ticks_msec() - _line_at >= 1000:
		var p := w.multiplayer.multiplayer_peer as ENetMultiplayerPeer; var s := maxf((Time.get_ticks_msec() - _line_at) * 0.001, 1.0); _line_at = Time.get_ticks_msec()
		_line = [p.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA) / s / 1024.0, p.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) / s / 1024.0] if p and p.host else [0.0, 0.0]
	if not now: return
	var t := "%d fps   %.1f ms" % [roundi(1.0 / maxf(_avg, 0.0001)), _avg * 1000.0]
	if n > 1: t += "\nping %d ms   in %.1f KB/s   out %.1f KB/s" % [_trip(), _line[0], _line[1]]
	if n > 2: t += "\nhost %.2f ms" % Net.sim_ms if Net.sim else "\nhost quiet for %.1f s" % maxf(Net.quiet, 0.0)
	_net.text = t
## To the host, or for the host to whoever is farthest.
func _trip() -> int:
	var r := 0; for peer in w.multiplayer.get_peers() if w.multiplayer.multiplayer_peer else PackedInt32Array(): r = maxi(r, ConCommands.trip(peer))
	return r
## The probe belongs to whoever switched it on first.
func _probe(x: bool) -> void:
	if x == _probing or x and Probe.on: return
	_probing = x; Probe.on = x; Probe.go(); _speeds.visible = x; _spent = {}; if not x: Probe.frame = {}; Probe.parts = {}
var _speak := 0.0
func _tell_speeds(real: float) -> void:
	for k in Probe.frame: _spent[k] = lerpf(_spent.get(k, 0.0), Probe.frame[k] / 1000.0, 0.05)
	Probe.frame = {}; Probe.parts = {}; _speak += real; if _speak < 0.25: return
	_speak = 0.0; var l := _spent.keys(); l.sort_custom(func(a, b): return _spent[a] > _spent[b]); _speeds.text = "\n".join(l.slice(0, 10).map(func(k): return "%.2f ms  %s" % [_spent[k], k]))
## Behind the picture while it is not wanted, in first person only: from outside it is no longer your hands but you.
func _hands(x: bool) -> void:
	var hide_: bool = not x and w.player.view.inside() and w.player.view.own_blend > 0.5; if hide_ and not w.ents.over.has(w.my_id): w.ents.over[w.my_id] = []; _hid = true
	elif not hide_ and _hid: _hid = false; if w.ents.over.get(w.my_id) == []: w.ents.over.erase(w.my_id)
func _show_crew(x: bool) -> void:
	_crew.visible = x; if not x: return
	for i in _rows.size(): var l := _rows[i]; l.visible = i < w.st.players.size(); if l.visible: var p: Array = w.st.players[i]; l.text = "%s   fallen" % p[Rows.Crew.NAME] if p[Rows.Crew.DEAD] else p[Rows.Crew.NAME]

func _label_things(n: int, now: bool) -> void:
	if n == 0 and not _tags[0].visible: return
	var l := []; if n == 1:
		if now or _what.is_empty(): _what = look()
		if w.ents.view.has(_what.ent): l.append(_of_ent(w.ents.view[_what.ent]))
		elif w.fac.all.has(_what.building): var b: Factory.B = w.fac.all[_what.building]; l.append([_what.at, "%s\n#%d   %d / %d" % [b.def.name, b.id, b.hp, b.maxhp]])
	elif n > 1:
		var near := w.ents.view.values().filter(func(e): return _middle(e).distance_to(w.player.pos) < FAR + _wide(e)); near.sort_custom(func(a, b): return _middle(a).distance_squared_to(w.player.pos) < _middle(b).distance_squared_to(w.player.pos))
		for q in w.st.players: if q[Rows.Crew.PEER] != w.my_id and w.ents.people.has(q[Rows.Crew.PEER]): var at: Vector3 = w.ents.people[q[Rows.Crew.PEER]].get("at", Vector3.INF); if at.is_finite() and at.distance_to(w.player.pos) < FAR: l.append([at + Vector3.UP * 2.0, "%s\n#%d   %d" % [q[Rows.Crew.NAME], q[Rows.Crew.PEER], q[Rows.Crew.HP]]])
		for e in near.slice(0, TAGS): l.append(_of_ent(e))
	var c := get_viewport().get_camera_3d()
	for i in TAGS:
		var t := _tags[i]; t.visible = i < l.size() and c != null and not c.is_position_behind(l[i][0]); if t.visible: t.text = l[i][1]; t.position = _on_glass(c, l[i][0]) - Vector2(130, 0)
## With frame generation the world has a picture of another size than the window.
func _on_glass(c: Camera3D, at: Vector3) -> Vector2: return c.unproject_position(at) * _root.size / c.get_viewport().get_visible_rect().size
func _of_ent(e: Dictionary) -> Array: return [_middle(e), "%s\n#%d   %d %%\n%s" % [_names.get("%s|%s" % [e.kind, e.sub], _names.get(e.kind + "|", str(e.kind).capitalize())), e.id, ceili(e.hp * 100.0), e.state]]

# ---------------------------------------------------------------- a picture
## Off the graphics card without anybody waiting for it, see `Press` in chronicles.gd. It has the size of the window, which rarely changes.
var _press; var _task := -1; var _said := []; var _due := false
func _shoot() -> void:
	if _due or _task >= 0: return
	if DisplayServer.get_name() == "headless": Con.say("There is no picture", "warn"); return
	var s := get_tree().root.size; if _press == null: return
	if _press.size != s: _press.size = s
	_press.get_child(0).size = s; _press.go(); _due = true
func _develop() -> void:
	if _due:
		var b: Variant = _press.poll(); if b == null: return
		_due = false; if b.is_empty(): Con.say("There is no picture", "warn"); return
		DirAccess.make_dir_recursive_absolute("user://shots"); _said = ["user://shots/%d.png" % Time.get_unix_time_from_system(), false]; _task = WorkerThreadPool.add_task(_put.bind(b, _press.size, _said))
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; var p := ProjectSettings.globalize_path(_said[0]); Con.say(("Wrote " if _said[1] else "Couldn't write ") + p, "" if _said[1] else "bad")
static func _put(b: PackedByteArray, s: Vector2i, said: Array) -> void: var i: Image = load("res://scripts/client/features/chronicles.gd").Press.picture(b, s); said[1] = i != null and i.save_png(said[0]) == OK

# ---------------------------------------------------------------- behind the loading cover
func warm(_stand: Node3D) -> void:
	_sham = true; for l: Label in [_fps, _pos, _speeds, _net] + _tags.slice(0, 1): l.visible = true; l.text = "0123456789 abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLMNOPQRSTUVWXYZ .:#/%-"
	_graph.visible = true; _crew.visible = true; _rows[0].visible = true; _rows[0].text = Settings.profile.name; _fade.color.a = 0.004; for i in 3: await get_tree().process_frame
	for l: Control in [_fps, _pos, _speeds, _net, _graph, _crew] + _tags.slice(0, 1): l.visible = false
	_fade.color.a = 0.0; _sham = false
