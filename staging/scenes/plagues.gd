extends "res://staging/scene.gd"
## The plagues, the visions and the altar.

static func serves() -> Dictionary:
	return {
		"plagues": {play = "_plagues", played = true},
		"wonders": {play = "_wonders", played = true},
		"visions": {play = "_visions", played = true},
	}

## `--shot plagues`: what hands and friends have to do with them, a row of pictures: `--only frogs,sky,swarm,dark,herd,blood,behind,signs`. behind: the
## darkness from behind somebody on foot, lying there and at a wheel. signs: lampstands to be lit, the way to the water, the map. Wants --hud x.
func _plagues() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var f := w.feature("plagues"); var part: Part = s.parts.plagues; var crew_ := []; var c := Vector2(9, 47); var only := String(a.get("only", "frogs,sky,swarm,dark,herd,blood,behind,signs")).split(",")
	s.level = maxi(s.level, Data.PLAGUE.level); s.raid_t = 1e9; for i in 3: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn"][i]); q.guise = Look.any([8, 3, 5][i]); q.fair = true; q.pos = w.terrain.at(c + Vector2(i * 1.5 - 1.5, -3.0)); q.yaw = PI; w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.35; for q in crew_: q.stamp = s.time; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT plagues ", n)
	var eyes := func(at: Vector2, yaw: float, pitch: float) -> void: p.control = false; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(at); p.yaw = yaw; p.body_yaw = yaw; p.pitch = pitch; w.tv.update(p.pos, 0.0)
	var from := func(at: Vector3, to: Vector3, fov: float) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(at, to)
	w.hud.visible = o_hud(); await step.call(1.0)
	if "frogs" in only:
		part.begin("frogs"); for i in part.frogs.size(): part.frogs[i].at = 0; part.frogs[i].by = [w.my_id, 2, 2, 2, 2, 3, w.my_id, w.my_id][i % 8] if i < 8 else 0
		part.frogs = part.frogs.slice(0, 8); part.heads[4] = {i = 99, t = 60.0, by = "Ilyra"}; part._changed(); for k in 2: crew_[k].anim = Figures.ARMFUL << 5
		eyes.call(c, 0.0, -0.12); await step.call(1.4); await snap.call("hands"); var g := w.terrain.at(c)
		from.call(g + Vector3(0.6, 1.7, -0.6), g + Vector3(-0.2, 1.1, -3.0), 50.0); await step.call(0.4); await snap.call("held"); from.call(g + Vector3(2.4, 1.9, -1.2), g + Vector3(1.5, 1.65, -3.0), 34.0); await step.call(0.4); await snap.call("head")
		var lot: Array = part.frogs.filter(func(o): return o.by == 2); crew_[0].pos = w.terrain.at(c + Vector2(-2.0, -7.6)); await step.call(0.6)
		for o in lot: o.x = crew_[0].pos.x; o.z = crew_[0].pos.z; part._hop(o)
		var to := w.terrain.at(Vector2(lot[0].x, lot[0].z)); from.call(to + Vector3(3.4, 1.3, 2.6), to + Vector3(0, 0.6, 0), 50.0); await step.call(0.1); part._changed(); for i in 3: await step.call(0.13); await snap.call("hop%d" % i)
		part.finish(false); part.heads.clear(); await step.call(0.5)
	if "sky" in only:
		for k: String in Data.PLAGUE.names: part.begin(k, true); part.now.t = 1.0; var g := w.terrain.at(c); from.call(g + Vector3(0, 3.0, 6.0), g + Vector3(-8.0, 5.0, -12.0), 70.0); f.view._amount = 0.0; f.state(part.state()); f._left = 1.0; f.view._tint(9.0); await step.call(0.5); await snap.call("omen_" + k); part.now = {}; f.state({}); f.view._tint(99.0); f.view._tint(99.0)
	if "swarm" in only:
		part.begin("locusts"); var x: Factory.B = s.fac.of("turbine")[3]; var at: Vector2 = x.center(); part._fly(at + Vector2(24, 26), at); await step.call(1.0); var g := w.terrain.at(at); from.call(g + Vector3(9, 2.2, 13), g + Vector3(2, 5.0, 2), 65.0); await step.call(0.5); await snap.call("fly"); from.call(g + Vector3(3.0, 1.9, 5.2), g + Vector3(-0.4, 2.3, 0), 60.0); await step.call(7.0); await snap.call("eat"); part.finish(true); await step.call(1.3); await snap.call("leave")
	if "dark" in only:
		for i in Stage.STANDS.size(): var x := s.fac.add("lampstand", Stage.STANDS[i], 1); w.placed([x.id, x.type, x.pos, x.rot, x.hp, "", ""], false)
		part.begin("darkness"); part.now.out.clear(); w.sky.gloom = 1.0; var l := Vector2(-3, 25); for i in 3: crew_[i].pos = w.terrain.at(l + Vector2(9.0 + i, 20.0 - i * 4.5)); crew_[i].yaw = -1.2
		for d: float in [8.0, 12.0, 20.0]: eyes.call(l + Vector2(3.0, d), 0.12, -0.04); await step.call(4.0); await snap.call("dark%d" % d)
		eyes.call(l + Vector2(0, 26.0), -1.1, -0.04); await step.call(3.5); await snap.call("friends"); part.finish(false); await step.call(4.0)
	if "herd" in only:   # white lambs and dark ravens, in two rows from 4 to 22 m, the nearest somebody's own
		var b_ := w.feature("beasts"); Net.swift.disconnect(w._swift); var o := Vector2(60, 215); for i in 3: crew_[i].pos = w.terrain.at(o + Vector2(-60, i * 3.0))
		for dark in [false, true]:
			if dark: part.begin("darkness"); w.sky.gloom = 1.0
			eyes.call(o, 0.0, -0.06); b_.view = NativeHerdView.new(); b_.view.level = w.garden.level; var l := []; for i in 6: l.append(["lamb", o + Vector2(-1.5 - i * 0.5, -4.0 - i * 3.6), 1.2, 0, 0.0, 0.0]); l.append(["raven" if i % 2 else "lion", o + Vector2(1.5 + i * 0.5, -4.0 - i * 3.6), -1.2, 0, 0.0, 0.0])
			var t0 := t; while t - t0 < 4.0: var b := Stage.beasts(t - t0, l); b[6] |= 128; b_.swift(b); await step.call(0.1)
			await snap.call("herd_dark" if dark else "herd")
		part.finish(false); Net.swift.connect(w._swift); await step.call(4.0)
	if "blood" in only:
		part.begin("blood"); var q: Array = part.now.springs[0]; var m := Vector2(q[0], q[1]); var o := m.normalized(); var i := 0; while i < 60 and w.terrain.wet(m.x - o.x * i, m.y - o.y * i): i += 1
		var b := m - o * (i + 1.0); p.pos = w.terrain.at(b); p.body_yaw = atan2(-o.x, -o.y); from.call(w.terrain.at(b - o * 7.0 + o.orthogonal() * 3.0) + Vector3.UP * 4.2, w.terrain.at(m), 60.0); await step.call(1.6); await snap.call("reddens"); await step.call(4.0); await snap.call("red")
		q[2] = true; f.view.cast(0, p.pos + Vector3.UP * 1.2); f.state(part.state()); await step.call(0.4); await snap.call("cast"); await step.call(2.0); await snap.call("heals"); await step.call(5.0); await snap.call("clear"); part.finish(false); await step.call(4.0)
	if "behind" in only:
		var stand := s.fac.at(Stage.STANDS[0]); if stand == null: stand = s.fac.add("lampstand", Stage.STANDS[0], 1); w.placed([stand.id, stand.type, stand.pos, stand.rot, stand.hp, "", ""], false)
		part.begin("darkness"); part.now.out.clear(); w.sky.gloom = 1.0; for i in 3: crew_[i].pos = w.terrain.at(Vector2(-60, 20 + i * 3))
		var third := func(at: Vector2, yaw: float, pitch: float, far: float) -> void: p.control = false; p.camera_owned = true; p.view.first_person = false; Settings.v.cab = false; p.view.own_blend = 0.0; p.pos = w.terrain.at(at); p.yaw = yaw; p.body_yaw = yaw; p.pitch = pitch; p.view.dist = far; w.tv.update(p.pos, 0.0)
		for far: float in [4.4, 12.0]: third.call(Vector2(9, 47), 0.4, -0.15, far); await step.call(2.5); await snap.call("behind%d" % far)
		third.call(Stage.STANDS[0] * 2.0 + Vector2(4, 9), 0.4, -0.15, 8.0); await step.call(2.5); await snap.call("behind_light")
		third.call(Vector2(9, 47), 0.4, -0.15, 8.0); p.pitch = -1.0; p.overview = true; await step.call(2.5); await snap.call("above"); p.overview = false
		var ways := {harvester = Vector2(30, 70), leviathan = Vector2(60, 110)}
		for k: String in ways: var e := s.spawn("harvester", ways[k], k if k != "harvester" else ""); await step.call(1.0); p.riding.enter(e.id, e.pos, 0.4); p.yaw = 0.4; p.pitch = -0.2; p.view.dist = 5.0; await step.call(3.0); await snap.call("wheel_" + k); p.riding.enter(0, e.pos, 0.4); s.ents.erase(e.id); await step.call(0.5)
		part.finish(false); await step.call(4.0)
	if "signs" in only:
		var at := Vector2(Stage.STANDS[0] * 2) + Vector2(1, 1); for q in Stage.STANDS: if s.fac.at(q) == null: var x := s.fac.add("lampstand", q, 1); w.placed([x.id, x.type, x.pos, x.rot, x.hp, "", ""], false)
		await step.call(1.0); part.begin("darkness"); w.sky.gloom = 1.0; eyes.call(at + Vector2(0.4, 2.6), 0.1, -0.1); await step.call(3.7); p.control = true; await step.call(0.3); await snap.call("out"); p.control = false; f.use({use = "light", id = s.fac.at(Stage.STANDS[0]).id}); await step.call(0.2); await snap.call("lit"); await step.call(1.5); await snap.call("lit2"); part.finish(false); await step.call(4.0)
		part.begin("frogs"); part.frogs[0].at = 0; part.frogs[0].by = w.my_id; part._changed(); eyes.call(c, 0.0, -0.12); await step.call(1.5); await snap.call("way"); w.hud.open("map"); w.hud.chart.zoom = 5.0; w.hud.chart.at = at; await step.call(1.0); await snap.call("map_frogs"); part.finish(false)
		part.begin("locusts"); var m: Vector2 = (s.fac.of("turbine")[3] as Factory.B).center(); part._fly(m, m); await step.call(1.0); await snap.call("map_locusts"); part.finish(false); part.begin("blood"); w.hud.chart.zoom = 3.0; await step.call(1.0); await snap.call("map_blood"); part.finish(false)
	get_tree().quit()
## `--shot wonders`: the altar and what is called there, a row of pictures: `--only altar,road,rock,cloud,page`. Wants --hud x for the last one.
## `--shot visions` shows the five of them from behind whoever kneels, one picture each at its best second, `--only bones,wheels,statue,writing,ladder`. `--at 2,5,9`: at these seconds instead.
## `--eyes 1`: through their own eyes. `--hud 1`. `--only light,stone,jars,host,wall` shows what stands there before and afterwards. `--stay FILE`: goes on with whatever is written into it.
const VISION := {bones = 7.9, wheels = 8.0, statue = 4.6, writing = 7.0, ladder = 7.5, light = 0.0, stone = 0.0, jars = 0.0, host = 0.0, wall = 0.0}
## `--shot visions --reel 1`: how it goes. Somebody comes to the light and kneels, sees the wheels, and digs up the jars. Every frame is kept, so with `--fixed-fps 15`.
## Fifteen pictures to a second: start it with --fixed-fps 15.
func _visions_reel() -> void:
	var s := Net.sim; var v: Visions = s.parts.visions; var p := w.player; var lens := p.cam; var out := String(a.out).trim_suffix(".png"); s.level = maxi(s.level, 5); s.raid_t = 1e9; s.storm_t = 1e9; s.parts.dev.still = true; s.clock = 0.86; w.st.clock = 0.86; w.sky.clock = 0.86
	Settings.profile.look = Look.to_text(Look.any(3)); w.ents.dress(w.my_id); w.hud.visible = true; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; p.weapon = 0; var me: Sim.P = s.players[w.my_id]; me.pos = w.terrain.at(Vector2(0, 40)); var r := v._dice(int(a.get("dice", "3")))
	v.last = roundi(v.now()); var at := v._place(r); var d := {place = v._hoard(at, r)}; var way: Vector2 = w.feature("visions")._choose("wheels", at, d); var way3 := Vector3(way.x, 0, way.y); p.hop(w.terrain.at(at - way * 8.0)); v.light = {at = at, kind = "wheels", data = d}
	var n := [0]; var eye := [Vector3.ZERO, Vector3.ZERO]; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); await _blind(30)
	var shoot := func(sec: float, walk: float, look: Vector3, back: float, up: float, rise: float, each: Callable) -> void:   # the camera goes after them, softly
		for i in roundi(sec * 15.0):
			p.yaw = atan2(-look.x, -look.z); p.body_yaw = p.yaw; p.pitch = rise; if walk > 0.0: _go(p, walk)
			else: p.ground_speed = 0.0; p.vel = Vector3.ZERO
			each.call(); me.pos = p.pos; me.stamp = s.time; var o := p.pos - look * back + look.cross(Vector3.UP) * 1.35; o.y = maxf(p.pos.y + up, w.terrain.height(o.x, o.z) + 0.8); var to := p.pos + look * 12.0 + Vector3.UP * (1.2 + 12.0 * tan(rise)); if eye[0] == Vector3.ZERO: eye[0] = o; eye[1] = to
			eye[0] = eye[0].lerp(o, 0.16); eye[1] = eye[1].lerp(to, 0.10); lens.fov = 62.0; lens.look_at_from_position(eye[0], eye[1])
			var had := FileAccess.file_exists(out + "_%04d.jpg" % (n[0] + 12)); RenderingServer.render_loop_enabled = not had   # a film that was cut short goes on where it ended
			if had: await get_tree().process_frame
			else: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(out + "_%04d.jpg" % n[0], 0.95)
			n[0] += 1
			if n[0] % 15 == 0: print("SHOT reel ", n[0], " ", w.feature("visions").kind, " ", snappedf(w.feature("visions").t, 0.1), " ", w.feature("visions")._jars.visible)
	await shoot.call(2.7, 2.8, way3, 4.6, 2.3, 0.02, func(): pass)
	await shoot.call(1.2, 0.0, way3, 4.6, 2.2, 0.05, func(): p.tools.kneel_t = 1e9; me.anim = Figures.KNEEL)
	await shoot.call(Data.VISIONS.time.wheels + 0.8, 0.0, way3, 4.8, 2.0, 0.26, func(): p.tools.kneel_t = 1e9; me.anim = Figures.KNEEL)
	await shoot.call(1.2, 0.0, way3, 4.6, 2.2, 0.0, func(): p.tools.kneel_t = 0.0; me.anim = 0)
	var hoard: Vector2 = d.place; way3 = Vector3(hoard.x - at.x, 0, hoard.y - at.y).normalized(); p.hop(w.terrain.at(hoard - Vector2(way3.x, way3.z) * 5.9 + Vector2(way3.z, -way3.x) * 1.7)); me.pos = p.pos;   # the jars come up beside them
	eye[0] = Vector3.ZERO; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); await _blind(30)
	await shoot.call(1.5, 2.8, way3, 4.0, 2.2, -0.12, func(): pass)
	v.signs.get("wheels", {dug = 0.0}).dug = 2.0; await shoot.call(4.4, 0.0, way3, 4.0, 2.2, -0.16, func(): p.lmb = true; me.mine = true)
	p.lmb = false; me.mine = false; await shoot.call(3.2, 0.0, way3, 4.2, 2.0, -0.12, func(): p.lmb = false; me.mine = false)
	print("SHOT visions done"); get_tree().quit()
func _visions() -> void:
	if a.has("reel"): await _visions_reel(); return
	var s := Net.sim; var v: Visions = s.parts.visions; var f := w.feature("visions"); var p := w.player; var lens := p.cam; var out := String(a.out).trim_suffix(".png"); s.level = maxi(s.level, 5); s.raid_t = 1e9; s.parts.dev.still = true; Settings.profile.look = Look.to_text(Look.any(3)); w.ents.dress(w.my_id); w.hud.visible = a.has("hud")
	s.parts.strongholds._look(); await _blind(6); var asked := a
	while true:
		var only := String(asked.get("only", "")).split(",", false); var eyes := asked.has("eyes")
		for n: String in VISION:
			if only and not n in only: continue
			f._stop(); s.clock = 0.86; w.st.clock = 0.86; w.sky.clock = 0.86; v.signs.clear(); v.light = {}; for e: Sim.Ent in s.ents.values(): if e.sub == "light": s.ents.erase(e.id)
			var kind: String = {light = "wheels", stone = "ladder", jars = "wheels", host = "bones", wall = "statue"}.get(n, n); var r := v._dice(int(asked.get("dice", "3"))); s.players[1].pos = w.terrain.at(Vector2(0, 40)); var at := v._place(r); if not at.is_finite(): at = _flat(s)
			var field := 1; var d: Dictionary = {bones = {house = 0, ang = (at - s.home()).angle(), dark = false}, wheels = {place = v._hoard(at, r)}, statue = {field = field}, writing = {what = "power", n = 100}, ladder = {stone = at}}[kind]; var way: Vector2 = f._choose(kind, at, d); var look := Vector3(way.x, 0, way.y); var side := look.cross(Vector3.UP); var here := w.terrain.at(at)
			match n:
				"light": v.light = {at = at, kind = kind, data = d}
				"stone": v.signs.ladder = {stone = at, until = INF}
				"jars": f.fx("jars", here, 0)
				"host": v._rise(d.merged({ang = way.angle()})); var i := 0; for e: Sim.Ent in s.ents.values(): if e.sub == "light": e.pos = at + way.orthogonal() * (i - 3.5) * 1.7 + way * 5.0; e.post = e.pos; e.yaw = atan2(way.x, way.y); i += 1
				"wall": v.signs.statue = {field = field, blows = 0, open = true, until = INF}; at = Forts.out(w.terrain, field, Forts.WEAK[field][0] * 1.7); here = w.terrain.at(at); look = Vector3(w.terrain.outposts[field].x, 0, w.terrain.outposts[field].y) - Vector3(at.x, 0, at.y); look = look.normalized(); side = look.cross(Vector3.UP)
			if n == "host": for i in 7: var e := s.spawn("guard", at + way.orthogonal() * (i - 3.0) * 1.8 + way * (5.0 + i % 2), "light"); e.house = 0; e.band = 9; e.maxhp = 9e9; e.hp = 9e9; e.state = "idle"; e.post = e.pos; e.yaw = atan2(way.x, way.y)
			p.control = false; p.camera_owned = eyes; p.view.first_person = eyes; p.view.own_blend = float(eyes); p.pos = here; p.vel = Vector3.ZERO; p.weapon = 0; p.yaw = atan2(-look.x, -look.z); p.body_yaw = p.yaw; p.pitch = f.PITCH.get(kind, 0.0); p.tools.kneel_t = 1e9 if VISION[n] > 0.0 else 0.0
			w.tv.update(here, 0.0); w.on_message("state", s.views.slow_state()); w.garden.update(here, 0.0, true); await _blind(8); if VISION[n] > 0.0: f.begin(kind, at, d); w.garden.update(here, 0.0, true)
			await _blind(20); var times := Array(String(asked.get("at", str(VISION[n]))).split(",", false)) if VISION[n] > 0.0 else [0.0]
			if asked.has("film"): times = range(int(float(asked.film) * float(Data.VISIONS.time[kind]))).map(func(i): return i / float(asked.film))
			for i in times.size():
				var to_file := out + "_%s%s.%s" % [n, "" if times.size() == 1 else "_%03d" % i, "jpg" if asked.has("film") else "png"]; if FileAccess.file_exists(to_file) and asked.has("film"): continue
				for k in 3:
					if VISION[n] > 0.0: f.t = float(times[i]) - 1.0 / 30.0; f._fade = minf(1.0, float(times[i]) / 1.3) * clampf((Data.VISIONS.time[kind] - float(times[i])) / 1.3, 0.0, 1.0); f._turned[0] = 1.0; p.tools.kneel_t = 1e9
					p.trauma = 0.0; s.clock = 0.86; w.st.clock = 0.86; p.yaw = atan2(-look.x, -look.z); if not eyes: lens.fov = 62.0; var o := here - look * 4.6 + side * 1.35; o.y = maxf(here.y + 2.15, w.terrain.height(o.x, o.z) + 1.0); lens.look_at_from_position(o, o + look.rotated(side, f.PITCH.get(kind, -0.02) + 0.02) * 10.0)
					RenderingServer.render_loop_enabled = k > 0; if k == 2: await RenderingServer.frame_post_draw
					else: await get_tree().process_frame
				var im := get_viewport().get_texture().get_image(); if asked.has("film"): im.save_jpg(to_file, 0.95)
				else: im.save_png(to_file)
				print("SHOT visions ", n, " ", times[i], " eye ", w.sky.env.tonemap_exposure)
			p.tools.kneel_t = 0.0
		if not a.has("stay"): break
		while not FileAccess.file_exists(a.stay): OS.delay_msec(500); await get_tree().process_frame
		asked = JSON.parse_string(FileAccess.get_file_as_string(a.stay)); DirAccess.remove_absolute(a.stay); if asked.has("quit"): break
		if asked.has("out"): out = asked.out
		for m: Array in f._mats.values() + [[f._vm, f._bits.pane_mat]]: for q: ShaderMaterial in m: var code := FileAccess.get_file_as_string(q.shader.resource_path); if code != q.shader.code: q.shader.code = code
		for q: Array in asked.get("set", []): for m: ShaderMaterial in ([f._vm] if q[0] == "veil" else f._mats[q[0]]): m.set_shader_parameter(q[1], Color(q[2]) if q[2] is String else q[2])
	print("SHOT visions done"); get_tree().quit()
func _wonders() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var part: Wonders = s.parts.wonders; var crew_ := []; var only := String(a.get("only", "altar,road,rock,cloud,page")).split(",")
	s.level = maxi(s.level, 5); s.raid_t = 1e9; s.techs.wonders = true
	for i in 3: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn"][i]); q.guise = Look.any([8, 3, 5][i]); q.fair = true; q.pos = w.terrain.at(Vector2(9 + i, 47)); w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: get_viewport().disable_3d = t < e - 0.14; for q in crew_: q.stamp = s.time; await get_tree().process_frame
		get_viewport().disable_3d = false
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT wonders ", n)
	var from := func(at: Vector3, to: Vector3, fov: float) -> void: p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(at, to); w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	var eyes := func(at: Vector2, yaw: float, pitch: float) -> void: p.control = false; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(at); p.yaw = yaw; p.body_yaw = yaw; p.pitch = pitch; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	var call_ := func(k: String) -> void: s.players[1].pos = p.pos; part.called.erase(k); part.ready[k] = true; part.request(s.players[1], "wonder", [k, p.pos.x, p.pos.z, p.yaw])
	w.hud.visible = o_hud(); await step.call(0.5); var altar: Factory.B = null
	for i in 400: var q := Vector2i(Vector2.from_angle(i * 2.4) * (8.0 + i * 0.05)); if s.fac.can_place("altar", q, 0) == "": altar = s.fac.add("altar", q, 0); w.placed([altar.id, "altar", q, 0, altar.hp, "", ""], false); break
	var home := w.terrain.at(altar.center())
	if "altar" in only:
		p.pos = home + Vector3(1.0, 0, 3.2); p.pos.y = w.terrain.height(p.pos.x, p.pos.z); p.body_yaw = 0.3; altar.data.life = 1.0; from.call(home + Vector3(3.6, 2.6, 5.2), home + Vector3(0, 1.0, 0), 50.0); await step.call(1.0); await snap.call("altar")
	if "road" in only:
		var best := []; var yaw := 0.0; var foot := Vector2.ZERO
		for i in 6000:
			var spot := Vector2.from_angle(i * 2.39996) * sqrt(i) * 9.0; if best or w.terrain.wet(spot.x, spot.y): continue
			var y := i * 0.7; var l := Wonders.crossing(w.terrain, spot, y); if l and l[0].distance_to(l[1]) > 24.0 and l[0].distance_to(l[1]) < 50.0 and l[0].distance_to(spot) < 3.0 and w.terrain.level - w.terrain.height((l[0].x + l[1].x) * 0.5, (l[0].y + l[1].y) * 0.5) > 2.5: best = l; yaw = y; foot = spot
		var d: Vector2 = (best[1] - best[0]).normalized(); var side := d.orthogonal(); var len_: float = best[0].distance_to(best[1]); p.pos = w.terrain.at(foot); p.yaw = yaw; p.body_yaw = yaw; print("SHOT road ", best, " ", len_)
		var hi := func(at: Vector2, up: float) -> Vector3: return Vector3(at.x, maxf(w.terrain.height(at.x, at.y), w.terrain.level) + up, at.y)
		from.call(hi.call(best[0] - d * 7.0 + side * 5.0, 5.0), hi.call(best[0] + d * len_ * 0.4, -1.0), 65.0); await step.call(0.6); call_.call("waters"); await step.call(0.5); await snap.call("opens"); await step.call(2.0); await snap.call("open")
		for i in 3: crew_[i].pos = w.terrain.at(best[0] + d * (len_ * (0.35 + 0.1 * i)) + side * (i - 1) * 1.4); crew_[i].yaw = yaw; crew_[i].moving = true
		eyes.call(best[0] + d * len_ * 0.18, yaw, 0.05); await step.call(1.0); await snap.call("walk"); from.call(hi.call(best[0] + d * len_ * 0.5 - side * 22.0, 14.0), hi.call(best[0] + d * len_ * 0.5, -1.0), 60.0); await step.call(0.5); await snap.call("above")
		var q: Vector2 = best[0] + d * len_ * 0.5 + side * 6.5; from.call(Vector3(q.x, w.terrain.height(q.x, q.y) + 1.0, q.y), Vector3(q.x, w.terrain.height(q.x, q.y) + 1.4, q.y) - Vector3(side.x, 0, side.y) * 5.0, 65.0); await step.call(0.5); await snap.call("under")
		from.call(hi.call(best[0] - d * 7.0 + side * 5.0, 5.0), hi.call(best[0] + d * len_ * 0.4, -1.0), 65.0); part.on.waters.t = 0.3; await step.call(0.8); await snap.call("shuts"); await step.call(2.0); await snap.call("shut")
	if "rock" in only:
		var q := Vector2(60, 215); p.pos = w.terrain.at(q); p.yaw = 0.4; p.body_yaw = 0.4; call_.call("rock"); from.call(w.terrain.at(q) + Vector3(3.4, 2.0, 1.6), w.terrain.at(q + Wonders.way(0.4) * 3.5) + Vector3.UP * 1.1, 55.0); await step.call(0.7); await snap.call("rises"); await step.call(2.0); await snap.call("rock")
	if "cloud" in only:
		var q := Vector2(60, 215); p.pos = w.terrain.at(q); for i in 3: crew_[i].pos = w.terrain.at(q + Vector2(-2 + i * 2, -3 - i)); crew_[i].moving = false
		call_.call("cloud"); from.call(w.terrain.at(q + Vector2(30, 48)) + Vector3.UP * 11.0, w.terrain.at(q) + Vector3.UP * 14.0, 60.0); await step.call(5.0); await snap.call("cloud"); eyes.call(q, 0.6, 0.15); await step.call(0.5); await snap.call("beneath")
		s.clock = 0.93; w.st.clock = 0.93; w.sky.clock = 0.93; await step.call(0.6); await snap.call("beneath_night"); from.call(w.terrain.at(q + Vector2(30, 48)) + Vector3.UP * 11.0, w.terrain.at(q) + Vector3.UP * 14.0, 60.0); await step.call(0.5); await snap.call("night")
	if "page" in only:
		part.on = {}; part.called = {sun = s.day()}; part.ready = {waters = true}; s.storage.merge({glass = 900, canned = 40, fuel = 300, steel = 90}, true); p.pos = home + Vector3(1.0, 0, 3.2); w.hud.open("wonders"); await step.call(1.5); await snap.call("page")
	get_tree().quit()
