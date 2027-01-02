extends "res://staging/scene.gd"
## Feasts and what is held with them: the day of rest and its games, the farm, the forbidden fruit, the merchants, the scapegoat.

static func serves() -> Dictionary:
	var l := {}
	for n: String in FEAST:
		l[n] = {play = "_feast", played = true}
	l["rest"].staged = "_rest_stage"
	l["farm"] = {play = "_farm", played = true, staged = "_farm_stage"}
	for n: String in FRUIT:
		l[n] = {play = "_fruit", played = true, hub = false, clock = FRUIT[n], staged = "_fruit_stage", planted = "_fruit_hang"}
	for n: String in MERCHANTS:
		l[n] = {play = "_merchants", played = true, clock = MERCHANTS[n], planted = "_merchants_come"}
	l["horns"] = {play = "_horns", played = true}
	return l

static func _rest_stage(s: Sim, _o: Dictionary) -> void:
	Stage.base(s)

static func _farm_stage(s: Sim, _o: Dictionary) -> void:
	s.techs.merge(Data.TECHS); Stage.crew(s, 3); Stage.farm(s, _meadow(s))

static func _fruit_stage(s: Sim, _o: Dictionary) -> void:
	Stage.home(s, 5)

static func _fruit_hang(s: Sim, o: Dictionary) -> void:
	s.parts.fruit.hang = ["discernment", "toil", 2]
	if o.shot == "fruit_shame": s.parts.fruit.hang = []; s.parts.fruit.eaten = {discernment = 1}; s.parts.fruit.curses = {shame = 1104.0, sweat = 390.0}; s.mods_changed()

static func _merchants_come(s: Sim, _o: Dictionary) -> void:
	s.level = maxi(s.level, Data.CARAVAN.level); s.parts.caravan._look()

## `--shot rest`: the light of the seventh day over base and meadow, morning, noon and evening. `race`, `derby`, `hide` and `contest` play the game with
## three friends, seen by whoever plays. `wreath`: on every cut of hair and everything worn on it, the last with horns. --only takes some of the pictures. Each ends by itself.
const FEAST := ["rest", "race", "derby", "hide", "contest", "wreath"]
func _feast() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var g: Games = s.parts.games; var f := w.feature("games"); var crew_ := []; s.raid_t = 1e9; s.storm_t = 1e9
	var step := func(sec: float, each := Callable()) -> void:
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.4 and sec > 0.1; for q: Sim.P in crew_: q.stamp = s.time
			if each: each.call(get_process_delta_time())
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = sec > 0.1
	var snap := func(n: String) -> void:
		if a.has("only") and not n in String(a.only).split(","): return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT %s " % a.shot, n)
	w.hud.visible = true; s.parts.sabbath.begin(); w.sky.gold = 1.0
	if a.shot == "wreath":
		s.parts.sabbath.phase = ""; w.sky.gold = 0.0; w.hud.visible = false; p.control = false; p.camera_owned = false; p.pos = w.terrain.at(Vector2(24, 60)); var at := Vector2(24, 26); cam.fov = 22.0; var row := []; for i in Look.HAIRS.size(): row.append([Look.HAIR, i])
		for i in range(1, Look.CROWNS.size()): row.append([Look.CROWN, i])
		row.append([Look.CROWN, 0]); for i in 5: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn", "Ruth", "Noah"][i]); q.pos = w.terrain.at(at + Vector2(i * 0.62 - 1.24, 0)); q.yaw = PI; q.look = PI; g.wreaths[q.name] = s.day() + 7
		for k in ceili(row.size() / 5.0):
			for i in 5: var o: Array = row[mini(k * 5 + i, row.size() - 1)]; var l := Look.any(30 + k * 5 + i); l[Look.CROWN] = 0; l[o[0]] = o[1]; w.looks[2 + i] = l; w.ents.dress(2 + i)
			s.parts.scapegoat.goat = "Noah" if (k + 1) * 5 >= row.size() else ""; s.parts.scapegoat.time_left = 3600.0
			for d in [1.0, -1.0]: var eye := w.terrain.at(at + Vector2(0.5, 5.2 * d)); eye.y = w.terrain.at(at).y + 2.2; cam.look_at_from_position(eye, w.terrain.at(at) + Vector3.UP * 1.5); await step.call(0.8); await snap.call("%d%s" % [k, "" if d > 0.0 else "b"])
		get_tree().quit(); return
	if a.shot == "rest":
		w.hud.visible = o_hud(); p.control = false; p.camera_owned = false
		for q in [["plain", 0.36, "hub"], ["hub", 0.36, "hub"], ["noon", 0.47, "sand"], ["evening", 0.735, "dusk"], ["night", 0.93, "night"]]:
			s.clock = q[1]; w.st.clock = q[1]; w.sky.clock = q[1]; s.parts.sabbath.phase = "" if q[0] == "plain" else "rest"; w.feature("sabbath").rest = float(q[0] != "plain"); w.sky.gold = w.feature("sabbath").rest
			var c: Array = Director.SHOTS[q[2]]; var from: Vector3 = c[1]; from.y += w.terrain.height(from.x, from.z) + (1.7 if from.y == 0.0 else 0.0); var to: Vector3 = c[2]; if from.y > 0.0 and q[2] != "hub": to.y += w.terrain.height(to.x, to.z)
			p.pos = w.terrain.at(Vector2(to.x, to.z)); cam.fov = c[3]; cam.look_at_from_position(from, to); var on := float(q[0] != "plain"); await step.call(1.2, func(_d): w.sky.gold = on); await snap.call(q[0])
		get_tree().quit(); return
	for i in 3: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn"][i]); q.guise = Look.any([8, 3, 5][i]); w.looks[2 + i] = q.guise; q.pos = w.terrain.at(Vector2(6.0 + i * 2.0, 14.0)); crew_.append(q)
	p.control = true; p.camera_owned = true; Settings.v.cab = a.has("cab"); g.request(s.players[1], "game_call", [a.shot]); if a.shot != "derby": for q in crew_: g.request(q, "game_join", [])
	await step.call(0.3); g.time_left = 0.0; await step.call(0.4)
	match a.shot:
		"contest":   # you carry their banner home, seen from outside and then through your own eyes
			var k: int = g.who[1].score; var home: Vector2 = g.bases[k]; var theirs: Vector2 = g.bases[1 - k]; var way := (theirs - home).normalized(); var side := way.orthogonal(); g.time_left = 0.0; await step.call(0.4)
			var n := 0; for q: Sim.P in crew_: n += 1; var stood: Vector2 = home.lerp(theirs, [0.35, 0.6, 0.75][n - 1] as float) + side * ([-5.0, 4.0, -2.0][n - 1] as float); q.pos = w.terrain.at(stood); var to: Vector2 = home - stood; q.yaw = atan2(-to.x, -to.y) + (PI if g.who[q.peer].score == k else 0.0); q.look = q.yaw
			p.pos = w.terrain.at(theirs); await step.call(0.8); var at := theirs.lerp(home, 0.3); p.pos = w.terrain.at(at); p.yaw = atan2(way.x, way.y); p.pitch = -0.05
			g.points = [1, 1]; g.points[k] = 1; g._tell(); await step.call(0.8)
			p.camera_owned = false; var eye := w.terrain.at(at + way * 7.0 + side * 4.0) + Vector3.UP * 3.4; cam.fov = 60.0; cam.look_at_from_position(eye, w.terrain.at(home.lerp(at, 0.4)) + Vector3.UP * 1.2); p.view.first_person = false; p.view.own_blend = 0.0; await step.call(0.6); await snap.call("carry")
			p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; await step.call(0.8); await snap.call("eyes")
			p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; eye = w.terrain.at(home + way * 8.0 + side * 5.0) + Vector3.UP * 4.0; cam.look_at_from_position(eye, w.terrain.at(home) + Vector3.UP * 1.2); await step.call(0.6); await snap.call("base")
		"race":
			var l := Games.gates(w.terrain); var way := func(dt: float) -> void:
				for q: Sim.P in crew_: var e: Sim.Ent = s.ents.get(q.worm); if e: var goal: Vector2 = l[g.who[q.peer].score] - e.pos; e.yaw = rotate_toward(e.yaw, atan2(-goal.x, -goal.y), dt * 0.9); q.steer = Vector3(e.pos.x - sin(e.yaw) * 19.0 * dt, 0, e.pos.y - cos(e.yaw) * 19.0 * dt); q.steer_yaw = e.yaw; if goal.length() < 12.0 and g.phase == "run": g._gate(q, g.who[q.peer].score, g.G.race.most - g.time_left)
				var n: int = f._times.size(); if g.phase == "run" and n < l.size(): var d: Vector2 = l[n] - p.vpos; p.yaw = rotate_toward(p.yaw, atan2(-d.x, -d.y), dt * 0.8)
			await step.call(1.4, way); await snap.call("start"); await step.call(4.0, way); await snap.call("way")
			for i in 400: if p.vpos.distance_to(l[f._times.size()]) > 34.0: await step.call(0.05, way)
			await step.call(0.3, way); await snap.call("gate"); await step.call(1.6, way); await snap.call("through"); await step.call(0.6, way); await snap.call("next")
		"derby":
			var ram := func(dt: float) -> void:
				var foe: Dictionary = {}; for e in w.ents.view.values(): if e.sub == "lent" and e.id != p.vehicle and (foe.is_empty() or e.pos.distance_to(p.vpos) < foe.pos.distance_to(p.vpos)): foe = e
				if foe: var d: Vector2 = foe.pos - p.vpos; var off := angle_difference(p.vyaw, atan2(-d.x, -d.y)); _key(KEY_W, true); _key(KEY_A, off > 0.1); _key(KEY_D, off < -0.1); p.yaw = lerp_angle(p.yaw, p.vyaw, dt * 3.0)
			await step.call(1.0); await snap.call("start"); await step.call(3.0, ram); await snap.call("ring")
			for i in 600: if f._hit.is_empty(): await step.call(0.02, ram)
			await step.call(0.15, ram); await snap.call("bump"); p.yaw += 1.2; g.time_left = 100.0; g._tell(); await step.call(1.4); await snap.call("late"); for k in [KEY_W, KEY_A, KEY_D]: _key(k, false)
		"hide":
			g.seeker = [2]; g._tell(); p.pos = w.terrain.at(g.spot + Vector2(0, 26)); p.yaw = 0.0; p.pitch = -0.04; p.view.first_person = true; p.view.own_blend = 1.0; w.garden.update(p.pos, 0.0, true); await step.call(0.6); await snap.call("hider")
			p.pos = w.terrain.at(g.spot + Vector2(0, 44)); p.yaw = PI; await step.call(0.6); await snap.call("ring"); g.seeker = [1]; g._tell(); await step.call(0.5); await snap.call("count"); g.time_left = 0.0
			for i in 3: crew_[i].pos = w.terrain.at(g.spot + [Vector2(-9, 30), Vector2(14, 24), Vector2(3, 41)][i]); crew_[i].anim = Figures.KNEEL
			await step.call(0.6); p.pos = w.terrain.at(g.spot + Vector2(0, 38)); p.yaw = 0.0; await step.call(0.6); await snap.call("seek")
			var to: Vector3 = crew_[0].pos; p.pos = w.terrain.at(Vector2(to.x + 0.6, to.z + 3.4)); var d := to + Vector3.UP - (p.pos + Vector3.UP * 1.7); p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); f._got.clear(); f._look = 0.0
			await step.call(0.45); await snap.call("eye"); await step.call(1.0); await snap.call("found")
			g._over([1, 3]); await step.call(1.6); await snap.call("end"); w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = 34.0; cam.look_at_from_position(p.pos + p.fwd() * 2.4 + Vector3.UP * 1.9, p.pos + Vector3.UP * 1.62); await step.call(0.6); await snap.call("wreath")
	get_tree().quit()
## Even ground with nothing on it, room for a farm of 26 by 18 tiles. Its middle is 4, 4 from there.
static func _meadow(s: Sim) -> Vector2i:
	var best := Vector2i.ZERO; var low := INF
	for i in 900:
		var q := Vector2i((Vector2.from_angle(i * 2.4) * (24.0 + i * 0.08)).round()); var lowest := INF; var b := -INF; var free := true
		for y in range(-5, 14, 3): for x in range(-10, 19, 3): var h := s.terrain.height((q.x + x) * 2.0, (q.y + y) * 2.0); lowest = minf(lowest, h); b = maxf(b, h); free = free and s.fac.can_place("silo", q + Vector2i(x, y)) == ""
		if free and b - lowest < low: low = b - lowest; best = q
	return best
## `--shot farm`: fields, vines, hives and a flock at work, and a feast. `--only all,crops,bees,table,eyes,feast` takes some of the pictures, `--bare` clears the table, `--eye x,y,z,x,y,z` in metres from the middle of the table another look.
func _farm() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; var b: Factory.B = w.fac.of("table")[0]; var o := Vector3(b.center().x, w.builds.base_y("table", b.pos), b.center().y); var out := String(a.out).trim_suffix(".png")
	s.clock = float(a.get("clock", "0.38")); w.sky.clock = s.clock; w.sky._last = -1.0; for q: Sim.P in s.players.values(): if q.peer != w.my_id: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var put := func() -> void: for i in 3: var q: Sim.P = s.players[2 + i]; q.pos = o + Vector3([-1.38, 0.46, 1.38][i], 0.06, [-1.18, -1.18, 1.18][i]); q.yaw = PI if i < 2 else 0.0; q.anim = Figures.SIT; q.stamp = s.time
	var mow := func() -> void: var f: Factory.B = s.fac.of("field")[0]; f.out = {}; s.fac.nat.set_mstate(f.id, PackedFloat32Array([1.0, 0.1, 0.0, 0.0, 0.0]))   # one was cut a while ago
	if a.has("bare"): s.parts.farm.tables.clear()
	p.pos = w.terrain.at(Vector2(o.x - 4.0, o.z + 3.0)); p.body_yaw = -0.9; put.call(); await _friends(3.0)
	var views := {all = [Vector3(1.5, 6.4, 13), Vector3(-1.5, 0.6, -5), 68], crops = [Vector3(-14, 3.2, 8), Vector3(-9, 0.6, -2), 55], bees = [Vector3(9.5, 2.2, -5), Vector3(5, 1.2, -11), 55], table = [Vector3(3.6, 2.6, 4.6), Vector3(0, 0.7, 0), 50], fold = [Vector3(6, 4.5, 0), Vector3(15, 0.4, -13), 55], oven = [Vector3(-9, 2.6, -4.2), Vector3(-11, 1.6, -13), 55]}
	var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: views = {all = [Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5]), 55]}
	for n: String in views.keys() + ["eyes", "eat"]:
		if a.has("only") and not n in String(a.only).split(","): continue
		if n in ["eyes", "eat"]: var f: Factory.B = w.fac.of("field")[1] if n == "eyes" else b; w.hud.visible = true; p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(f.center() + Vector2(0.4, f.size + 1.4)); p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.35
		else: cam.fov = views[n][2]; var e: Vector3 = o + views[n][0]; e.y = maxf(e.y, w.terrain.height(e.x, e.z) + 1.4); cam.look_at_from_position(e, o + views[n][1])
		put.call(); mow.call(); await _friends(1.2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if n == "all" else out + "_%s.png" % n); print("SHOT farm ", n, "  ", p.target.get("text", ""))
	get_tree().quit()
## The tree of the forbidden fruit: beside the first home, by night from afar, eaten through your own eyes (with --hud) and what came of it.
const FRUIT := {fruit = 0.33, fruit_night = 0.93, fruit_eat = 0.33, fruit_shame = 0.36}   ## name: clock
func _fruit() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = o_hud(); var f := w.feature("fruit"); var c: Vector2 = f.at; var d := -c.normalized(); var side := d.orthogonal(); var g := func(q: Vector2, up: float) -> Vector3: return w.terrain.at(q) + Vector3.UP * up
	p.pos = g.call(c + d * 6.0 + side * 0.8, 0.0); p.body_yaw = atan2(d.x, d.y); cam.fov = 60.0; var s := Net.sim; var hang: Vector3 = f._fruit.transform * f.HEART; var under := Vector2(hang.x, hang.z)
	match a.shot:
		"fruit": cam.look_at_from_position(g.call(c - d * 1.0 + side * 10.5, 1.8), g.call(c + d * 3.0, 3.4)); cam.fov = 74.0
		"fruit_night": p.pos = g.call(c - d * 90.0, 0.0); cam.look_at_from_position(g.call(c + d.rotated(TAU * 0.375) * 60.0, 3.0), g.call(c, 3.5)); cam.fov = 50.0
		"fruit_eat": p.pos = g.call(under + d * 2.1 + side * 0.2, 0.0); p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; var v := under - p.p2(); p.yaw = atan2(-v.x, -v.y); p.body_yaw = p.yaw; p.pitch = atan2(hang.y - p.pos.y - 1.65, v.length())
		"fruit_shame":
			var at := Vector2(0, 178); cam.fov = 40.0
			for i in 3: var q := s.join(2 + i, ["Ilyra", "Tahn", "Ruth"][i]); q.pos = g.call(at + Vector2(i * 0.95 - 0.95, 0.25 * absf(i - 1.0)), 0.0); q.yaw = PI + 0.25 * (1.0 - i); q.look = q.yaw; w.looks[q.peer] = Look.any(41 + i * 3)
			p.pos = g.call(at + Vector2(0, 30), 0.0); cam.look_at_from_position(g.call(at + Vector2(0.3, 3.6), 1.6), g.call(at, 0.95))
	RenderingServer.render_loop_enabled = false; var begun := t; while t - begun < 1.5: await get_tree().process_frame   # nobody sees how it comes to this
	if a.shot == "fruit_eat": f.use(p.target); while f.hold < Data.FRUIT.hold * 0.5 - 0.4: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true; for i in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out); print("SHOT ", a.shot); get_tree().quit()
## `--shot merchants`, `merchants_night`: their camp from in front, from behind, from afar, and what you are offered there with 20 of something in the pack.
const MERCHANTS := {merchants = 0.33, merchants_night = 0.93}   ## name: clock
func _merchants() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; cam.fov = 55.0; var s := Net.sim; var out := String(a.out).trim_suffix(".png"); var c: Vector2 = s.parts.caravan.at; print("merchants at %s, %.0f m from home" % [c, c.distance_to(s.home())])
	var d := (s.home() - c).normalized(); var side := d.orthogonal(); var g := func(q: Vector2, up: float) -> Vector3: return w.terrain.at(q) + Vector3.UP * up
	s.glut.refined = s.market.depth("refined"); s.players[1].pack = {refined = 25, plate = 30}; p.pos = g.call(c + d * 3.0 - side * 0.5, 0.0); p.body_yaw = atan2(d.x, d.y); RenderingServer.render_loop_enabled = false; var begun := t
	while t - begun < 1.5: await get_tree().process_frame
	for q in [["", d * 9.0 + side * 3.0, 2.3, 1.3, 50.0], ["_side", d * 3.5 - side * 7.5, 1.9, 1.0, 55.0], ["_back", -d * 8.0 + side * 5.0, 3.6, 1.0, 55.0], ["_far", d * 75.0 + side * 20.0, 6.0, 3.0, 40.0], ["_eyes", Vector2.ZERO, 0.0, 0.0, 70.0]]:
		if a.has("only") and not (String(q[0]).trim_prefix("_") if q[0] else "front") in String(a.only).split(","): continue
		w.hud.visible = o_hud() or q[0] in ["_eyes", "_far"]
		if q[0] == "_eyes": p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = g.call(c + d * 3.6 - side * 0.3, 0.0); p.yaw = atan2(d.x, d.y); p.body_yaw = p.yaw; p.pitch = -0.12
		else: cam.look_at_from_position(g.call(c + q[1], q[2]), g.call(c, q[3])); cam.fov = q[4]
		if q[0] == "_far": p.pos = g.call(c + q[1], 0.0)   # the mark over it is for whoever is far away
		RenderingServer.render_loop_enabled = true; for i in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + q[0] + ".png"); print("SHOT %s%s  %s" % [a.shot, q[0], p.target.get("text", "")]); RenderingServer.render_loop_enabled = false
	get_tree().quit()
## `--shot horns`: three friends, one of them the scapegoat, and the question that did it. From before and behind, as they fall, on the ground, and
## what whoever wears them sees.
func _horns() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = true; var s := Net.sim; var at := Vector2(0, 178); p.pos = w.terrain.at(at + Vector2(0, 30)); cam.fov = 40.0; var mid := w.terrain.at(at)
	for i in 3: var q := s.join(2 + i, ["Ilyra", "Tahn", "Ruth"][i]); q.pos = w.terrain.at(at + Vector2(i * 0.95 - 0.95, 0.25 * absf(i - 1.0))); q.yaw = PI + 0.25 * (1.0 - i); q.look = q.yaw; w.looks[q.peer] = Look.any(41 + i * 3)
	var goat: Scapegoat = s.parts.scapegoat; w.on_message("vote", ["goat", Data.GOAT.ask, ["Ilyra", "Tahn", "Ruth", "Nobody"], 30.0, true]); goat.goat = "Tahn"; goat.time_left = 3600.0; var begun := t
	for q in [["front", 1.0, 2.0], ["back", -1.0, 0.5], ["fall", -1.0, 0.0], ["down", -1.0, 1.5], ["sight", 1.0, 1.5]]:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		if q[0] == "fall": goat.goat = ""; while w.feature("scapegoat").who != "": await get_tree().process_frame
		if q[0] == "sight": goat.goat = w.my_stat()[Rows.Crew.NAME]; goat.time_left = 3600.0; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.yaw = 0.0; p.body_yaw = 0.0
		else: var eye := w.terrain.at(at + Vector2(0.35, 3.4 * q[1])); eye.y = mid.y + 1.75; cam.look_at_from_position(eye, mid + Vector3(0, 1.25 if q[0] != "down" else 0.75, 0))
		begun = t; while t - begun < q[2] + 0.4: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT horns ", q[0])
	get_tree().quit()
