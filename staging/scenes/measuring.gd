extends "res://staging/scene.gd"
## Measured and looked for, not shown off: hitches, broken pixels, levels of detail, clearness, the made pictures, a state out of tests/play.sh.

static func serves() -> Dictionary:
	return {
		"frames": {tick = "flight", staged = "_frames_stage"},
		"blink": {play = "_blink", played = true},
		"levels": {play = "_levels", played = true},
		"clear": {play = "_clear", played = true, staged = "_clear_stage"},
		"glide": {play = "_glide", played = true},
		"step": {play = "_step", waits = 40},
	}

static func _frames_stage(s: Sim, o: Dictionary) -> void:
	if o.has("lay"): s.techs.merge(Data.TECHS); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 90000
	Stage.city(s); s.serpents.spawn_worm(Data.erg_center(0)).state = "circle"; Probe.on = true
	Stage.shrines(s, 24, Vector2i(0, 60))
	if o.has("land"): Stage.tended(s, true); for id in Array(s.parts.land._streams()).slice(0, 512): s.parts.land._thorn(id)
	Stage.harvesters(s, 5)
	if o.has("flood"): Stage.flood(s, float(o.flood) if String(o.flood).is_valid_float() else 700.0, 2)
	if o.has("deck"): var e := Stage.village(s, Vector2(-380, -60), 0.7, true); e.auto = true; e.state = "go"; e.target = Vector2(-300, 40)
	if o.has("chariots"): Stage.chariots(s)

static func _clear_stage(s: Sim, _o: Dictionary) -> void:
	Stage.base(s)

func _step() -> void:
	var q: Array = FileAccess.open(a.state, FileAccess.READ).get_var(); w.player.pos = q[1]; w.player.yaw = q[2]; w.player.body_yaw = q[2]; w.player.control = false; if a.has("open"): w.hud.open(a.open)

var _last := 0
## Hitch hunt: crosses the planet at the speed of an ornithopter while things are built, wrecked, fought over and saved.
var _herd := 0
func flight() -> void:
	Probe.next(t); var clock := Time.get_ticks_usec(); if frames == 60: Probe.parts.clear(); Probe.worst.clear()   # the first second is loading
	if a.has("pages"):   # with a screen: from one frame to the next, a great moment every ten seconds. The garden is not drawn, or software Vulkan would hide everything else
		get_viewport().disable_3d = true; if frames > 60: Probe.parts.get_or_add("whole", PackedInt32Array()).append(clock - _last)
		if a.pages == "x" and frames % 600 == 200: w.on_message("page", ["worm_slain", "And the serpent was slain, and they measured it twice; and the second time it was longer.", frames])
	_last = clock
	var far := 150.0 if a.has("herd") else 800.0; var x := -far + fmod(t * 45.0, 2.0 * far); var e := Vector3(x, 0, sin(t * 0.4) * 260.0); e.y = w.terrain.height(e.x, e.z) + 12.0; w.player.pos = e; cam.look_at_from_position(e, e + Vector3(20, -3, cos(t * 0.4) * 8.0)); var s := Net.sim; var k := frames % 120
	if a.has("lay"): _hanging()
	if frames == 30: s.parts.multitude.love = {s.players[w.my_id].name: 100.0}   # fifty of them come along
	if a.has("deck"): for i in Stage.FOLK.size(): var q: Sim.P = s.players[2 + i]; q.stamp = s.time; q.deck = Stage.FOLK[i][0] + Vector3(sin(t * 2.0), 0, cos(t * 2.0)) * 0.5   # they walk about on it
	if a.has("plague") and frames == 240: s.level = maxi(s.level, Data.PLAGUE.level); s.parts.plagues.begin(a.plague); Probe.lap("plague begins")   # --plague frogs
	if a.has("herd"): _herd = maxi(_herd, w.feature("beasts").near.size() / 6)
	@warning_ignore("integer_division")
	if k == 20: s.request(1, "line", ["belt2", range(20).map(func(i): return [Vector2i(-60 + i, 60 + (frames / 120) % 30), 0])])
	if k == 20: Probe.lap("build line")
	@warning_ignore("integer_division")
	if k == 40: s.request(1, "build", ["turret", Vector2i(-60 + (frames / 120) * 3 % 60, 95), 0])
	if k == 40: Probe.lap("build one")
	if k == 60: w.effect("explode", w.terrain.at(Vector2(x + 30, e.z)), 0)
	if k == 80: for q in s.fac.all.values(): if q.type == "belt2" and q.pos.y >= 60 and q.pos.y < 90: s.request(1, "remove", [q.id]); break
	@warning_ignore("integer_division")
	if k == 100: var L := ["build", "research", "market", "map", "stores", "deeds"]; Probe.go(); w.hud.tab = L[frames / 120 % 6]; w.hud.rebuild(true); Probe.lap("window " + w.hud.tab)
	if k == 110: w.hud.close(); w.player.control = false
	if frames % 700 == 0: Probe.go(); s.to_save(false).duplicate(true); s.fac.capture(); Probe.lap("save")
	if t > float(a.get("seconds", "40")) and not done:
		done = true; if a.has("herd"): print("HERD ", _herd, " shown at once")
		print("PAGES ", w.feature("chronicles").pages.size()); Probe.report(); get_tree().quit()
## `--shot frames --lay`: from the third second a tablet of 1024 pieces hangs at the crosshair for five seconds and moves on by a tile every
## five frames. Then it is laid where all of it can stand, and taken back three seconds later. --hole: a stream lies in its hall by then,
## so no room is closed and no shelf can stand.
const LAYS := 3.0; var _full := 0; var _room := Vector2.INF
func _hanging() -> void:
	var f := w.feature("tablets"); var p := w.player; var part = Net.sim.parts.tablets; var since := t - LAYS
	if _full == 0 and since > -2.5:
		@warning_ignore("integer_division")
		var rows := Stage.hall(17); for i in 9: rows.append(["smelter", 19 + i % 3 * 4, i / 3 * 4, i % 4, "plate", ""])
		@warning_ignore("integer_division")
		for i in 80: rows.append(["belt1", i % 20, 20 + i / 20, 0, "", ""])
		var full := {name = "Full", size = Vector2i(32, 32), rows = rows}; _full = 1; part._add(full, "Ilyra"); f.bodies[part.list[-1].id] = full; var states := PackedByteArray(); var laid := Pattern.order(rows)
		for i in 400:   # before the clock runs, see `flight`
			var at := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0) + Vector2i(0, -100); Pattern.check(Net.sim.fac, Data.TECHS, laid, at, states, 0, rows.size()); if states.count(Pattern.FREE) == rows.size(): _room = Vector2(at + Vector2i(16, 16)) * 2.0; break
		print("a tablet of %d pieces, room for it at %s" % [rows.size(), _room])
	if since < 0.0 or since > 11.0 or not _room.is_finite(): return
	if _full == 1 and a.has("hole"): var h := Net.sim.fac.add("belt1", Vector2i(_room / 2.0) - Vector2i(8, 8), 0); w.placed([h.id, h.type, h.pos, h.rot, h.hp, "", ""], false)
	if _full == 1: _full = 2; Probe.go(); f.hang(part.list[-1].id); Probe.lap("hang")
	var e := w.terrain.at(_room + Vector2(int(minf(since, 5.0) * 12.0) * 2 - 120, 20)); p.pos = e; p.vel = Vector3.ZERO; p.cam.look_at_from_position(e + Vector3(0, 20, 0), w.terrain.at(_room + Vector2(e.x - _room.x, 0)))
	if a.has("mirror") and _full == 2 and f.turns & 4 != (4 if since > 2.0 and since < 4.0 else 0): Probe.go(); f.command("mirror"); Probe.lap("mirror")   # there and back
	if since > 5.5 and _full == 2: _full = 3; Probe.go(); f.press(); Probe.lap("lay")
	if since > 8.5 and _full == 3: _full = 4; var n: int = part.last.get(w.my_stat()[Rows.Crew.NAME], {ids = []}).ids.size(); var all: int = part.list[-1].n - (291 if a.has("hole") else 0); print("LAID %s: %d of %d" % ["all" if n == all else "NOT all", n, all]); f.unhang(); f._take_back()
	if since > 10.8 and _full == 4: _full = 5; var n: int = Net.sim.fac.shell.values().filter(func(q): return q.type == "roof").size(); print("LAID and all taken back" if n == 0 else "LAID NOT taken back: %d" % n)
## Looks for what must not happen: `--what` a scene, one picture a frame with a slow sideways step, see tests/blink.sh.
## clock, camera, look at, field of view, metres a second. Counts broken pixels, tests/blink.py finds spots that go dark and come back.
const BLINK := {hub = [0.36, Vector3(34, 5, 40), Vector3(-6, 3, -4), 60, 2.5], low = [0.27, Vector3(34, 4, 40), Vector3(-6, 3, -4), 60, 0.0], dusk = [0.735, Vector3(60, 4, 40), Vector3(-10, 4, 0), 55, 2.5], night = [0.93, Vector3(-40, 5, 30), Vector3(0, 3, 0), 60, 2.5], garden = [0.36, Vector3(68, 2, 48), Vector3(90, 3, 90), 65, 4.0],
	graze = [0.40, Vector3(26.5, 2.2, 40), Vector3(15, 1.5, -10), 75, 3.0], works = [0.40, Vector3(4, 7, 80), Vector3(0, 1.5, 60), 60, 0.0], stroll = [0.40, Vector3(4, 2, 74), Vector3(0, 1.5, 54), 65, 4.0], folk = [0.40, Vector3(0, 1.8, 184.5), Vector3(0, 1.0, 178), 50, 0.6], faces = [0.70, Vector3(0, 1.7, 180.6), Vector3(0, 1.45, 178), 50, 0.3], foes = [0.40, Vector3(0, 1.8, 184.5), Vector3(0, 1.0, 178), 50, 0.6]}
func _blink() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; var what := String(a.get("what", "hub")); var q: Array = BLINK[what]; var g := func(v: Vector3) -> Vector3: return w.terrain.at(Vector2(v.x, v.z)) + Vector3.UP * v.y
	var S := load("res://tests/sick.gd"); var sick = S.new(); var c: Compositor = w.rt.comp if w.rt.on else Compositor.new(); c.compositor_effects = c.compositor_effects + [sick]; cam.compositor = c; cam.fov = q[3]; p.pos = w.terrain.at(Vector2(0, 215)) if q[1].z > 100 else w.terrain.at(Vector2(q[1].x, q[1].z)) + Vector3.UP * 0.0; p.puppet = true
	if a.has("ink"): w.ink_quad.visible = true; w.ink.set_shader_parameter("amount", 1.0)   # with --set-post 0: the drawing without the paint
	Net.sim.clock = q[0]; w.st.clock = q[0]; w.sky.clock = q[0]; w.sky._last = -1.0; var ids := []; var who: int = 1 if what == "foes" else 0
	if what in ["folk", "faces", "foes"]: for i in 4: ids.append(w.figs.nat.spawn(who, 1.0))
	if a.has("crew"): for i in ids.size(): w.figs.wear(ids[i], Look.any(int(a.crew) + i), i)   # four strangers instead of the same pilgrim
	if a.has("speak"): for i in ids.size(): w.figs.shine(i, i / 3.0)   # with --crew: from silent on one side to loud on the other
	var n := int(a.get("frames", 40)); var side := (q[2] - q[1] as Vector3).cross(Vector3.UP).normalized(); var from: Vector3 = g.call(q[1]); var to: Vector3 = g.call(q[2]); var warm := 8
	if a.has("clocks"):   # the same view at these hours, each after the sky has had time to settle
		cam.look_at_from_position(from, to); var i := 0
		for c0 in String(a.clocks).split_floats(","):
			Net.sim.clock = c0; w.st.clock = c0; w.sky.clock = c0; w.sky._last = -1.0
			for j in ids.size(): w.figs.nat.put(ids[j], w.terrain.at(Vector2(j * 1.1 - 1.65, 178.0)), PI + (j - 1.5) * 0.35, PI, 0, 0.0, 0.0, 0, 0.0, 0.0)
			for j in 24: Net.sim.clock = c0; w.st.clock = c0; w.sky.clock = c0; await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%03d.png" % i); i += 1
		print("SHOT blink ", what); get_tree().quit(); return
	for k in n + warm:
		var s := maxf(0.0, k - warm) / 60.0 * float(a.get("speed", "1")); if a.has("day"): s = 0.0
		cam.look_at_from_position(from + side * q[4] * s, to + side * q[4] * s)
		if a.has("day"): var c0 := lerpf(0.22, 0.80, float(maxi(0, k - warm)) / n); Net.sim.clock = c0; w.st.clock = c0; w.sky.clock = c0; w.sky._last = -1.0; s = 0.0
		for i in ids.size(): var o := w.terrain.at(Vector2(i * 1.1 - 1.65, 178.0)); w.figs.nat.put(ids[i], o, PI + (i - 1.5) * 0.35 + s * (0.9 if i % 2 else 0.0), PI, [0, 0, 6, 0][i], 0.0, 0.0, [0, 1, 1, 0][i], float(i % 4 + 1) if who else 0.0, 0.0)
		await RenderingServer.frame_post_draw; var bad: int = sick.take(); if k < warm: continue
		if bad: print("SICK %s frame %d: %d pixels, one at %s" % [what, k - warm, bad, sick.spot])
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%03d.png" % (k - warm))
	print("SHOT blink ", what); get_tree().quit()
## `--shot levels`: one tree after the other from far to near, always as large in the picture, to see what is left out at which distance. `--trees olive,cypress`,
## `--dists 300,90,20`, `--wide` keeps the lens as it is, so that they come nearer as they do for a player.
func _levels() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; var s := Net.sim; s.clock = 0.40; w.sky.clock = 0.40; w.sky._last = -1.0; var g := w.garden; var out := String(a.out).trim_suffix(".png")
	p.pos = w.terrain.at(Vector2(68, 48)); g.update(p.pos, 0.0, true); var at := {}; var from := p.pos
	for f in g.trees.values(): for x in f.xf: if x[1].origin.distance_to(from) < (at[x[0]] as Vector3).distance_to(from) if at.has(x[0]) else true: at[x[0]] = x[1].origin
	for n: String in String(a.get("trees", "olive,cypress,pomegranate")).split(","):
		if not at.has(n): print("SHOT levels: no ", n); continue
		for q in String(a.get("dists", "300,150,90,60,48,30")).split(","):
			var d := float(q); var spot: Vector3 = at[n]; var best := Vector3.INF
			for i in 24:   # from where nothing stands between
				var e := spot + Vector3(d, 0, 0).rotated(Vector3.UP, i * TAU / 24.0); e.y = maxf(w.terrain.height(e.x, e.z), g.level) + float(a.get("high", 7.0)); if not best.is_finite() or e.y > best.y + 0.5: best = e
			cam.fov = 62.0 if a.has("wide") else rad_to_deg(2.0 * atan(8.0 / d)); w.tv.update(best, 0.0)
			for i in 8: cam.look_at_from_position(best, spot + Vector3.UP * 4.5); p.pos = best; g.update(w.middle(), 0.0, true); RenderingServer.render_loop_enabled = i > 4; await get_tree().process_frame
			@warning_ignore("integer_division")
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s_%03d.png" % [out, n, int(d)]); print("SHOT levels %s %d m, %d thousand triangles, %d draws" % [n, int(d), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			if a.has("census"): await _census(); return
	get_tree().quit()
## `--shot clear`: how clear things are from near and far, one picture for each place and each set of options. `--only smelter_near,ground` takes just those,
## `--with "dabs=0/dabs=2,post=0.5"` the same places with other settings, sets parted by a slash.
## `--still 8` and `--walk 8` add that many pictures in a row, from the same place and going sideways: whatever flickers shows in what changes between them.
const CLEAR := [["smelter", 2.2], ["smelter", 14.0], ["refinery", 3.0], ["refinery", 40.0], ["assembler", 2.2], ["ground", 0.0], ["friend", 2.2], ["friend", 12.0], ["rock1", 3.0], ["veins", 3.0]]
func _clear() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; cam.fov = 70.0; w.sky.clock = 0.36; w.st.clock = 0.36; Net.sim.clock = 0.36; w.sky._last = -1.0; var out := String(a.out).trim_suffix(".png"); var ids := PackedInt32Array()
	for i in 3: await get_tree().process_frame
	for b: Factory.B in w.fac.machines: ids.append(b.id)
	for q in CLEAR:
		var n := "%s_%s" % [q[0], "near" if q[1] < 5.0 else "far"]; if a.has("only") and not n in String(a.only).split(","): continue
		var at := w.terrain.at(Vector2(12, 40)); var size := 1.0; var from := Vector3(0.5, 0, 0.86)
		if q[0] == "friend": p.pos = at; p.body_yaw = 0.4; size = 0.4
		elif q[0] == "ground": p.pos = at - from * 3.0
		else:
			for b: Factory.B in w.fac.all.values(): if b.type == q[0]: at = b.data.xf.origin; size = b.size; break
			for x in w.statics: if x[0] == q[0]: at = x[1].origin; size = 1.5; break
			p.pos = at - from * (size + 4.0)
		var e := at + from * (size * 0.7 + float(q[1])); e.y = maxf(w.terrain.height(e.x, e.z), at.y) + 1.7; cam.look_at_from_position(e, at + Vector3(0, 1.1 if q[0] != "ground" else 0.0, 0) - (from * 2.0 if q[0] == "ground" else Vector3.ZERO)); w.tv.update(e, 0.0)
		var k := 0
		for set_: String in String(a.get("with", "")).split("/"):
			for one in set_.split(",", false): Settings.v[one.get_slice("=", 0)] = str_to_var(one.get_slice("=", 1))
			Settings.apply(); for i in int(a.get("frames", "5")): w.builds.set_active(ids); await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, n, k]); print("SHOT %s %d at %d ms" % [n, k, Time.get_ticks_msec()])
			for i in int(a.get("still", "0")) + int(a.get("walk", "0")):
				if i >= int(a.get("still", "0")): cam.position += cam.basis.x * 0.05 - from * 0.03
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s_%d_%02d.png" % [out, n, k, i])
			k += 1
	get_tree().quit()
## `--shot glide`: you walk and look around, always the same way. Once as it is and once with --set-gen 1, 2 or 3, at --fixed-fps 60, and tests/between.py
## tells how near the made pictures come to the drawn ones. --fast: how quickly you look around. --own: from behind. --toggle: switched to and fro first.
func _glide() -> void:
	var p := w.player; w.hud.visible = o_hud(); Settings.v.eyes = not a.has("own"); p.view.first_person = Settings.v.eyes; p.pos = w.terrain.at(Vector2(-6, 196)); p.yaw = 0.35; p.pitch = -0.08; p.body_yaw = p.yaw; var warm := int(a.get("warm", 36)); var fast := float(a.get("fast", 1.0)); var k := 0
	for q in [[Vector2(2, 176), 2.4], [Vector2(-3, 172), 0.6]]: w.figs.nat.put(w.figs.nat.spawn(1, 1.0), w.terrain.at(q[0]), q[1], q[1], 0, 0.0, 0.0, 0, 0.0, 0.0)
	w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	p.guide = func(dt: float) -> void: var v := p.fwd() * 5.0 * dt; p.pos = w.terrain.at(Vector2(p.pos.x + v.x, p.pos.z + v.z)); p.ground_speed = 5.0; p.vel = v / maxf(dt, 0.001)
	var took := [[], []]; var gpu := func(v: Viewport) -> float: return RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
	for v: Viewport in [get_viewport(), Settings.scene]: if v: RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	while k < warm + int(a.get("frames", 12)):
		if a.has("toggle") and k > 3 and k % 3 == 0 and k < warm - 3: Settings.v.gen = (Settings.v.gen + 1) % 4; Settings.apply()
		await get_tree().process_frame; if k >= warm - 24: p.yaw += sin((k - warm + 24) * 0.05) * 0.022 * fast; p.pitch += cos(k * 0.04) * 0.004 * fast
		var made: bool = w.between.n > 1 and not w.between.fresh; await RenderingServer.frame_post_draw; if k >= warm - 8: took[int(made)].append([gpu.call(get_viewport()), Settings.world_ms])
		if k >= warm: get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d%s.png" % [k - warm, "" if w.between.fresh or w.between.n < 2 else "m"])
		k += 1
	for i in 2:
		if took[i].is_empty(): continue
		@warning_ignore("integer_division")
		var m := func(j: int) -> float: var l: Array = took[i].map(func(x): return x[j]); l.sort(); return l[l.size() / 2]
		print("GLIDE %s: window %.1f ms, world %.1f ms" % [["drawn", "made"][i], m.call(0), m.call(1)])
	print("SHOT glide"); get_tree().quit()
