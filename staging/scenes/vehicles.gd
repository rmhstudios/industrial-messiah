extends "res://staging/scene.gd"
## What is driven, flown and ridden, and what takes friends along: the giants, the village on the tortoise, the flying cranes.

static func serves() -> Dictionary:
	var l := {}
	l["ride"] = {play = "_play", played = true, staged = "_ride_stage"}
	l["drum"] = {play = "_play", played = true, staged = "_drum_stage"}
	l["drive"] = {play = "_play", played = true, staged = "_drive_stage"}
	l["cab"] = {play = "_cabs", played = true, staged = "_cab_stage"}
	l["chains"] = {play = "_chains", played = true}
	for n: String in BIRDS:
		l[n] = {play = "_birds", played = true}
	l["along*"] = {play = "_along"}
	l["along"] = {play = "_along", played = true}
	for n: String in ALONG:
		l["along_" + n] = {play = "_along", played = true}
	for n: String in VILLAGE:
		l[n] = {play = "_village", played = true, staged = "_village_stage", clock = VILLAGE[n][0]}
	l["bow"] = {play = "_bow", played = true}
	for n: String in CRANE:
		l[n] = {place = "_crane_place", frames = CRANE[n][1], staged = "_crane_staged", clock = CRANE[n][0]}
	return l

static func _ride_stage(s: Sim, _o: Dictionary) -> void:
	var e := s.serpents.spawn_worm(Vector2(-150, 560), false, false, "brood"); e.state = "circle"; e.t = 0.0; e.yaw = 0.4; s.gear["*"] = ["hooks"]

static func _drum_stage(s: Sim, _o: Dictionary) -> void:
	s.techs.thumpers = true

static func _drive_stage(s: Sim, o: Dictionary) -> void:
	var e := s.spawn("harvester", _flat(s), o.get("giant", "leviathan")); e.maxhp = 9e9; e.hp = 9e9; e.quiet = 1e9; e.yaw = 0.5; e.auto = true; e.state = "go"; e.target = e.pos + Vector2(-sin(0.5), -cos(0.5)) * 400.0

static func _cab_stage(s: Sim, _o: Dictionary) -> void:
	var c := _flat(s); s.techs.hooks = true; for k in ["", "behemoth", "leviathan"]: var e := s.spawn("harvester", c + Vector2(0, {behemoth = 110, leviathan = -110}.get(k, 0)), k); e.maxhp = 9e9; e.hp = 6.5e9; e.quiet = 1e9; e.yaw = 0.5; e.hopper = 0.58 * (Data.GIANTS[k].cap if k else 600.0)
	s.spawn("thopter", c + Vector2(40, 0)).yaw = 0.5; s.spawn("dove", c + Vector2(40, 30)).yaw = 0.5; s.spawn("eagle", c + Vector2(60, -30)).yaw = 0.5; var l := s.spawn("airlifter", c + Vector2(90, 60)); l.yaw = 0.5; l.state = "idle"

static func _village_stage(s: Sim, _o: Dictionary) -> void:
	s.ents.clear(); Stage.village(s, _flat(s), 0.7)

static func _crane_staged(s: Sim, o: Dictionary) -> void:
	var n: String = o.shot
	if n in ["crane_land", "crane_off"]: Stage.home(s, 5)
	_crane(s, n, o.get("giant", "leviathan"))

func _crane_place() -> void:
	var e: Vector3
	var l: Vector3
	var q: Array = CRANE[a.shot].duplicate(); if a.has("eye"): var v: PackedFloat64Array = String(a.eye).split_floats(","); q[2] = Vector3(v[0], v[1], v[2]); q[3] = Vector3(v[3], v[4], v[5])   # --eye camera, look at
	for x in w.ents.view.values(): if x.kind == ("airlifter" if a.shot == "lift_park" else "harvester") and _crane_at == Transform3D.IDENTITY: _crane_at = Transform3D(Basis(Vector3.UP, x.yaw + (PI if a.has("flip") else 0.0)), w.terrain.at(x.pos))
	e = _crane_at * q[2]; l = _crane_at * q[3]; e.y = w.terrain.height(e.x, e.z) + q[2].y; var m: Vector3 = _crane_at * q[4]; w.player.pos = w.terrain.at(Vector2(m.x, m.z)); w.player.body_yaw = _crane_at.basis.get_euler().y + 2.4; cam.fov = q[5]; cam.look_at_from_position(e, l)

## `--shot ride`, `drum` and `drive`: the real controls and the real camera. `--at 1,3.5` says at which seconds pictures are taken.
func _play() -> void:
	var p := w.player; w.hud.visible = o_hud(); if not a.has("set-cab"): Settings.v.cab = false
	await get_tree().process_frame; await get_tree().process_frame
	while a.shot == "ride" and not w.ents.view.values().any(func(x): return x.kind == "worm"): p.pos = w.terrain.at(Vector2(-150, 560)); await get_tree().process_frame
	if a.shot == "ride":
		var e: Dictionary = w.ents.view.values().filter(func(x): return x.kind == "worm")[0]; for i in 12: p.pos = w.terrain.at(e.pos); p.yaw = e.yaw; await get_tree().process_frame
		p.riding.ride(e.id); Net.send("mount", [e.id])
	if a.shot == "drum": var d := w.terrain.deeps[0]; p.pos = w.terrain.at(d + Vector2(3, 0)); p.yaw = 0.9; p.pitch = -0.45; p.set_physics_process(true)
	if a.shot == "drum": while not p.grounded: await get_tree().process_frame
	if a.shot == "drum": p.tools.plant()
	if a.shot == "drive":   # --giant behemoth, --flip x from behind
		p.control = false; w.player.camera_owned = false; while not w.ents.view.values().any(func(x): return Data.GIANTS.has(x.sub)): await get_tree().process_frame
		var e: Dictionary = w.ents.view.values().filter(func(x): return Data.GIANTS.has(x.sub))[0]; var b := Basis(Vector3.UP, e.yaw); var from: Vector3 = w.terrain.at(e.pos); var k := 1.0 if a.has("flip") else -1.0
		var me := from + b * Vector3(24, 0, 20.0 * k - 8.0); p.pos = w.terrain.at(Vector2(me.x, me.z)); var o := Camera3D.new(); add_child(o); o.fov = 50; var c := from + b * Vector3(32, 0, 34.0 * k); c.y = w.terrain.height(c.x, c.z) + (9.0 if a.has("flip") else 3.0); o.look_at_from_position(c, from + b * Vector3(8, 2, 6.0 * k - 8.0)); o.make_current()
	var t0 := t; var n := 0
	for at in String(a.get("at", "1,3.5")).split_floats(","):
		while t - t0 < at:
			await get_tree().process_frame
			if a.shot == "ride": p.yaw += sin(t * 0.8) * 0.5 * get_process_delta_time(); p.pitch = 0.02
			elif t - t0 > 1.2: p.pitch = move_toward(p.pitch, 0.06, 0.02); for b in Net.sim.fac.machines: if b.kind == "thumper" and b.data.get("call", 0) >= 0 and t - t0 > 1.5: b.data.call = Data.DRUM_CALL
		if a.has("far"):   # from beside, to see how it all fits together
			var o := Camera3D.new(); add_child(o); o.fov = 50; o.look_at_from_position(p.pos + p.fwd().rotated(Vector3.UP, 1.4) * float(a.far) + Vector3.UP * 4.0, p.pos); o.make_current(); await get_tree().process_frame
		if DisplayServer.get_name() == "headless": continue
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%d.png" % n); n += 1
	get_tree().quit()
## `--shot cab` sits in every vehicle and drives it with the real keys, one picture per row: name, clock, keys, seconds, degrees turned, look up or down, height. `--only thopter,airlifter/down` takes just those.
const CAB := [["day", 0.36, "W", 3.0, 0.0, -0.13, 32.0], ["turn", 0.34, "WA", 1.6, 24.0, -0.12, 32.0], ["left", 0.36, "", 0.8, 68.0, -0.22, 32.0], ["right", 0.36, "", 0.8, -62.0, -0.30, 32.0], ["down", 0.40, "", 0.8, 0.0, -0.95, 32.0], ["back", 0.40, "", 0.8, 170.0, -0.15, 32.0], ["night", 0.93, "W", 2.0, 0.0, -0.18, 32.0], ["dig", 0.70, "!", 2.5, 0.0, -0.20, 32.0], ["dock", 0.40, "", 1.0, 0.0, -1.10, 28.5]]
func _cabs() -> void:
	var p := w.player; w.hud.visible = o_hud(); Settings.v.cab = not a.has("outside"); var only := String(a.get("only", "")).split(",", false); var draw := func(on: bool) -> void: RenderingServer.render_loop_enabled = on
	draw.call(false); while w.ents.view.size() < 7: p.pos = w.terrain.at(Data.erg_center(0)); await get_tree().process_frame
	for kind: String in Cockpit.CABS:
		var e: Dictionary = w.ents.view.values().filter(func(x): return Cockpit.which(x) == kind)[0]; var home: Vector2 = e.pos; var air: bool = kind in Data.FLIES
		for q in CAB:
			if only.size() and not kind in only and not kind + "/" + q[0] in only or only.is_empty() and q[0] == "dock" or q[0] == "dig" and air or q[0] == "dock" and kind != "airlifter": continue
			var on := home; if q[0] == "dock": on = w.ents.view.values().filter(func(x): return x.sub == "leviathan")[0].pos + Vector2(3, 3)
			draw.call(false); if p.vehicle: p.riding.enter(0, on, 0.5)
			Net.sim.clock = q[1]; w.st.clock = q[1]; w.sky.clock = q[1]; w.sky._last = -1.0; e.pos = on; e.yaw = 0.5; p.riding.enter(e.id, on, 0.5); if air: p.vy = w.terrain.height(on.x, on.y) + float(q[6]); w.ents.ride.take(on, 0.5, p.vy); e.x = p.vy; e.yy = p.vy; e.power = 1.0; e.gear = 1.0
			var keys: Array = []; for k in String(q[2]): if k != "!": keys.append(OS.find_keycode_from_string(k))
			if q[2] == "!": p.dig = true
			for k in keys: _key(k, true)
			p.pitch = q[5]; var end := t + float(q[3]); var turned := false
			while t < end:
				await get_tree().process_frame; if q[0] == "dock" and not turned: turned = true
				if air and q[0] != "day": p.yaw = 0.5 + deg_to_rad(q[4]) if q[0] == "turn" else p.yaw
				elif not turned and t > end - 0.3: turned = true; p.yaw += deg_to_rad(q[4])
			if air and q[0] in ["left", "right", "back"]: p.yaw = p.vyaw + deg_to_rad(q[4])
			if DisplayServer.get_name() == "headless": print("SHOT %s %s at %.1f m/s, eye %s" % [kind, q[0], p.vspd, p.cab.eye.origin - e.node.position]); for k in keys: _key(k, false)
			if DisplayServer.get_name() == "headless": continue
			w.tv.update(w.cam_pos(), 0.0); draw.call(true); for i in 4: await get_tree().process_frame
			for i in int(a.get("row", "0")):   # some in a row, to look at frame generation. "m": made, not drawn
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s_%s_%02d%s.png" % [kind, q[0], i, "" if w.between.fresh or w.between.n < 2 else "m"]); await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s_%s.png" % [kind, q[0]]); print("SHOT %s %s at %.1f m/s, %d draws, %d triangles" % [kind, q[0], p.vspd, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			for k in keys: _key(k, false)
	get_tree().quit()
## `--shot chains`: a party holds a harvester, from outside, from its wheel, on the map and in the market. `--sub behemoth`: a giant.
func _chains() -> void:
	var p := w.player; var s := Net.sim; var wr: Wrath = s.parts.wrath; cam = p.cam; s.fac.add("mast", Vector2i(60, 60), 0); var c := _flat(s); var sub := String(a.get("sub", "")); var big := 5.0 if sub else 1.0; var h := s.spawn("harvester", c, sub); h.maxhp = 1e9; h.hp = 5e8; h.yaw = 0.6; h.hopper = 240.0; h.driver = w.my_id; h.quiet = 1e9; s.players[w.my_id].vehicle = h.id; s.players[w.my_id].pos = w.terrain.at(c)
	wr.parties = 1; s.rep = [-24.0, -4.0, 32.0, 0.0]; wr.last[0] = ["dig", -3]; wr.demands[0] = {what = "dig", id = h.id}; wr._set_out(0); var id: int = wr.bands.keys().back(); var b: Dictionary = wr.bands[id]; b.t = 0.0; wr._come(id, b); var l := wr.of_band(id); for i in l.size(): l[i].pos = c + Vector2.from_angle(i * 1.3) * (14.0 + 12.0 * (big - 1.0) / 4.0)
	get_viewport().disable_3d = true   # software Vulkan is slow
	while h.chain == 0 and t < 40.0: s.players[w.my_id].hp = 100.0; await get_tree().process_frame
	for q in ["hull", "wheel", "map", "market"]:
		if a.has("only") and not q in String(a.only).split(","): continue
		p.camera_owned = q == "wheel"; p.control = false; w.hud.visible = q != "hull"; if q == "wheel": p.riding.enter(h.id, h.pos, h.yaw); cam.fov = 60.0
		if q == "map": w.hud.open("map")
		if q == "market": w.hud.open("market"); w.hud.pages.market.tab = 2; w.hud.rebuild()
		var t0 := t
		while t - t0 < 1.5:
			get_viewport().disable_3d = t - t0 < 1.2; s.players[w.my_id].hp = 100.0; if q == "hull": cam.fov = 50.0; cam.look_at_from_position(w.terrain.at(c + Vector2(10, 10) * big) + Vector3.UP * 4.0 * big, w.terrain.at(c) + Vector3.UP * 1.2 * big)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q); print("SHOT chains %s: %s, %d links" % [q, w.feature("wrath").chained, w.feature("wrath")._mm.multimesh.visible_instance_count])
	get_tree().quit()
## `--shot dove` and `eagle`, `--as park`, glide, beat, stoop or land, somebody on it, and on the eagle a friend behind. `--shot seize`: a raider in its claws, `--as friend` a friend. `--at 1.3` seconds until the picture, `--eye x,y,z,x,y,z` from the bird.
const BIRDS := {dove = [Vector3(-5.5, 1.8, -6.5), Vector3(0, 1.0, 0)], eagle = [Vector3(-9, 3.0, -10.5), Vector3(0, 1.6, 0)], seize = [Vector3(-8, -1.5, -8.5), Vector3(0, 0.6, 0)]}
func _birds() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; await _friends(1.0); var how: String = a.get("as", "glide"); var kind := "dove" if a.shot == "dove" else "eagle"; var c := _flat(s) + Vector2(0, 60)
	var e := Stage.riders(s, kind, c); var by: Sim.P = s.players[2]; for q: Sim.P in s.players.values(): w.looks[q.peer] = q.guise
	var d: Dictionary = Data.BIRDS[kind]; var v: Vector2 = {park = Vector2.ZERO, beat = Vector2(d.glide * 0.6, d.climb), stoop = Vector2(d.stoop * 0.6, -d.stoop * 0.6), land = Vector2(6.0, -2.5)}.get(how, Vector2(d.glide, -d.sink)); var long := float(a.get("at", "2.0" if a.shot == "seize" else "1.0")); var g := s.terrain.height(c.x, c.y)
	e.y = g if how == "park" else g + maxf(2.0, 16.0 - v.y * long) if how != "land" else g + 2.0 - v.y * long; var look: Array = BIRDS[a.shot]; var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: look = [Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5])]
	p.pos = w.terrain.at(c + Vector2(40, 0)); var who := 0
	if a.shot == "seize":
		if how == "friend": who = -5; s.players[5].pos = Vector3(e.pos.x, e.y - 3.0, e.pos.y); s.players[5].on = 0
		else: var x := s.spawn("enemy", e.pos, String(a.get("sub", "raider"))); x.maxhp = 60.0; x.hp = 60.0; who = x.id
	await _friends(0.0)   # until they are dressed, however long that takes
	var x_: Dictionary = w.ents.view.get(e.id, {}); if x_: x_.spd = v.x; x_.sv = v.x; x_.climb = v.y   # it has been at it for a while
	var till := t + long; var asked := false
	while t < till:
		var dt := get_process_delta_time(); e.pos.y -= v.x * dt; e.y = maxf(e.y + v.y * dt, s.terrain.height(e.pos.x, e.pos.y)); by.steer = Vector3(e.pos.x, e.y, e.pos.y); by.steer_yaw = 0.0
		if who and not asked:   # wherever they went while everybody was dressed, for a moment the bird is right over them
			asked = true; var y := e.y; var x: Sim.Ent = s.ents.get(who); if x: x.pos = e.pos; x.state = "walk"
			else: s.players[5].pos = s.terrain.at(e.pos); s.players[5].on = 0
			e.y = s.terrain.height(e.pos.x, e.pos.y) + 3.0; s.request(2, "seize", [who]); e.y = y; print("SHOT claws ", s.parts.wings.state())
		await _friends(0.0, t > till - 0.2); if not w.ents.view.has(e.id): continue
		var o: Vector3 = w.ents.view[e.id].node.position; cam.fov = 50.0; cam.look_at_from_position(o + look[0], o + look[1])
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out); print("SHOT ", a.shot, " ", how); get_tree().quit()
## `--shot along`: everything that takes friends along, with every place taken, `--shot along_worm` only that one.
const ALONG := {thopter = [Vector3(-5, 2.2, -6), Vector3(0, 1.3, 0)], eagle = [Vector3(-7, 4.0, -8), Vector3(0, 1.8, 0)], harvester = [Vector3(-8, 7, 6), Vector3(0, 5.2, 0.6)], airlifter = [Vector3(-7, 9, 15), Vector3(0, 6, 8)], leviathan = [Vector3(-9, 21, 17), Vector3(0, 15, 3)], worm = [Vector3(-13, 17, 12), Vector3(0, 6, 28)]}
func _along() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; var c := _flat(s); var only := String(a.shot).trim_prefix("along").trim_prefix("_"); p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; await _friends(1.0); var look := ALONG.duplicate(); var u := String(a.get("eye", "")).split_floats(","); if only and u.size() == 6: look[only] = [Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5])]
	for n: String in ALONG:
		if only and n != only: continue
		var e := Stage.riders(s, n, c); var by: Sim.P = s.players[2]; for q: Sim.P in s.players.values(): w.looks[q.peer] = q.guise
		p.pos = w.terrain.at(c + Vector2(look[n][0].x, look[n][0].z) * 3.0); await _friends(0.3); var till := t + 3.0
		while t < till:   # a serpent has to crawl before it lies in a row
			if n == "worm": e.pos.y -= 9.0 * get_process_delta_time(); by.steer = Vector3(e.pos.x, 0, e.pos.y); by.steer_yaw = 0.0
			await _friends(0.0, t > till - 0.35)
			var o := Vector3(e.pos.x, w.ents.view[e.id].node.position.y if w.ents.view.has(e.id) and n != "worm" else w.terrain.height(e.pos.x, e.pos.y), e.pos.y); cam.fov = 50.0; cam.look_at_from_position(o + look[n][0], o + look[n][1])
		print("SHOT along ", n, " they do ", range(3, 3 + Village.seats(e)).map(func(i): return w.ents.people[i].act), " of ", EntView.POSES.get(w.ents.view[e.id].kind, 0))
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if only else String(a.out).trim_suffix(".png") + "_%s.png" % n)
	get_tree().quit()
## A village on the tortoise, one picture per row: clock, eye, what it looks at, both in the frame of the hull, field of view. `--eye x,y,z,x,y,z` for another look, `--frames 2` for two in a row.
const VILLAGE := {village = [0.33, Vector3(36, 29, 34), Vector3(0, 13, 4), 48], village_in = [0.36, Vector3(0, 19.4, 2.4), Vector3(2.6, 18, 16), 66], village_night = [0.93, Vector3(-17, 27, 24), Vector3(0, 17, 3), 55], village_up = [0.36, Vector3(12, 25, 46), Vector3(0, 20, 2), 55], village_dark = [0.36, Vector3(0.5, 20.6, 13.5), Vector3(-3.0, 18.4, 5.0), 60]}   ## village_dark: the thick darkness, one lampstand burns and another waits to be lit
func _village() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.camera_owned = false; p.control = false; p.view.first_person = false; p.view.own_blend = 0.0; for q: Sim.P in s.players.values(): if q.peer != w.my_id: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var row: Array = VILLAGE[a.shot]; var e: Sim.Ent = s.crawlers.giant("behemoth"); if a.shot == "village_up": var o: Sim.Ent = s.spawn("airlifter", e.pos); o.yaw = e.yaw; o.driver = 99; o.hopper = e.id; e.lift = 0.5; o.cd = 0.0; o.y = s.terrain.height(e.pos.x, e.pos.y) + 24.0
	p.pos = w.terrain.at(e.pos + Vector2(46, 43).rotated(-e.yaw)); await _friends(4.0); var x: Transform3D = w.ents.view[e.id].node.transform; var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: row = [0, Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5]), row[3]]
	if a.shot == "village_dark":
		var l: Array = s.parts.village.lamps(); s.seats.hold(s.players[1], e.id, Sim.WALKS); w.feature("village").put(e.id, Deck.place(l[-1]) + Vector3(1.6, 0, 0.4)); s.parts.plagues.begin("darkness"); await _friends(1.0); s.request(1, "lamp_light", [-l[-1].id]); print("SHOT village lampstands ", l.map(func(b): return Deck.place(b)), " out ", s.parts.plagues.state().out); await _friends(5.0)
	cam.fov = row[3]; cam.look_at_from_position(x * (row[1] as Vector3), x * (row[2] as Vector3)); await _friends(0.6, true)
	for i in int(a.get("frames", 1)): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if i == 0 else String(a.out).trim_suffix(".png") + "_%d.png" % i); await _friends(0.0, true)   # two pictures of one moment: does anything flicker?
	for i in s.players.size() - 1: var q: Dictionary = w.ents.people[2 + i]; print("SHOT village %d %s %.3f m over the hull" % [q.act, x.affine_inverse() * q.at, (x.affine_inverse() * q.at).y - maxf(Deck.floor_y(x.affine_inverse() * q.at + Vector3(0, 0.3, 0)), -99.0)])
	print("SHOT ", a.shot, " pieces ", s.parts.village.deck.pieces()); get_tree().quit()
## `--shot bow`: a giant comes through the wood, a picture at every step. --what harvester|leviathan|behemoth, --frames N, --step metres.
func _bow() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var s := Net.sim; s.clock = 0.40; w.sky.clock = 0.40; w.sky._last = -1.0; var g := w.garden; var what := String(a.get("what", "harvester")); var best := Vector3.INF; var most := 0
	for j in range(-6, 7): for i in range(-6, 7):   # where the wood is thickest
		var q := Vector2(i, j) * 45.0; if q.length() < 90.0 or w.terrain.height(q.x, q.y) < g.level + 1.0: continue
		var n := 0; for v in g.nat.field(4, floori(q.x / 64.0), floori(q.y / 64.0), 64.0, 1.0, null): if v is PackedFloat32Array: n += v.size() / 12
		if n > most: most = n; best = w.terrain.at((Vector2(floori(q.x / 64.0), floori(q.y / 64.0)) + Vector2(0.5, 0.5)) * 64.0)
	var big: float = Garden.GIANT[what].x; var from := Vector2(best.x, best.z) + Vector2(0, big * 2.0 + 20.0); var e := s.spawn("harvester", from, "" if what == "harvester" else what); e.yaw = 0.0
	var eye := best + Vector3(big * 1.5 + 13.0, 0, -big * 0.6 - 9.0) * float(a.get("near", 1.0)); eye.y = w.terrain.height(eye.x, eye.z) + 8.0 + big * 0.7; p.pos = w.terrain.at(Vector2(eye.x, eye.z)); w.tv.update(eye, 0.0); g.update(eye, 0.0, true); cam.fov = 64.0; cam.look_at_from_position(eye, best + Vector3.UP * (1.0 + big * 0.2)); print("BOW %d trees" % most)
	for k in int(a.get("frames", 6)):
		e.pos = from - Vector2(0, float(a.get("step", 12)) * k);
		for m in 3: await RenderingServer.frame_post_draw
		for v in w.ents.view.values(): if v.id == e.id: v.pos = e.pos; v.srv = e.pos
		for m in 2: cam.look_at_from_position(eye, best + Vector3.UP * (1.0 + big * 0.2)); await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % k)
	print("SHOT bow"); get_tree().quit()
## Flying cranes at work. Clock, frames before the picture, camera, look at, person (all from the crawler), field of view.
const CRANE := {
	crane_in = [0.36, 100, Vector3(-56, 2.0, -54), Vector3(-2, 27, 0), Vector3(-48, 0, -46), 68], crane_hook = [0.36, 86, Vector3(-44, 2.2, -46), Vector3(2, 17, -2), Vector3(-39, 0, -38), 58], crane_fly = [0.72, 40, Vector3(-46, 2.0, -70), Vector3(0, 66, 0), Vector3(-42, 0, -60), 66],
	crane_land = [0.35, 40, Vector3(-46, 2.2, -50), Vector3(2, 22, 0), Vector3(-40, 0, -41), 62], crane_off = [0.35, 125, Vector3(-46, 2.2, -50), Vector3(2, 27, 0), Vector3(-40, 0, -41), 66], crane_small = [0.70, 40, Vector3(-15, 1.8, -17), Vector3(0, 9, 0), Vector3(-10.5, 0, -13.5), 74],
	lift_park = [0.34, 40, Vector3(-34, 2.0, -30), Vector3(0, 13, 0), Vector3(-23, 0, -17), 62], lift_hook = [0.36, 46, Vector3(-52, 5.0, -56), Vector3(0, 17, 0), Vector3(-40, 0, -40), 60], lift_carry = [0.70, 190, Vector3(-50, 2.0, -74), Vector3(0, 36, 0), Vector3(-42, 0, -62), 62]}
static func _crane(s: Sim, n: String, big := "leviathan") -> void:
	var small := n == "crane_small"; var yard := n in ["crane_land", "crane_off"]
	var at := s.air.yard(Data.GIANTS[big]) if yard else _flat(s); var e := s.spawn("harvester", at, "" if small else big); e.maxhp = 9e9; e.hp = 9e9; e.quiet = 1e9; e.yaw = 0.5; e.to = at; e.from = at; e.span = 26.0
	if yard: e.yaw = s.crawlers.across(at); e.from = at + (at - s.home()).normalized() * 200.0
	if n.begins_with("lift"):   # somebody flies it
		var c := s.spawn("airlifter", at); c.y = s.terrain.height(at.x, at.y); c.yaw = 0.5; c.state = "idle"
		if n == "lift_park": e.pos = at + Vector2(0, 400); c.yaw = 0.5; return
		c.driver = 99; c.hopper = e.id; c.cd = Data.AIRLIFTER.hook; if n == "lift_carry": c.cd = 0.0; c.y += 24.0
	match n:
		"crane_in": e.call = 8.0
		"crane_hook": e.call = 3.0
		"crane_fly": e.lift = 0.72; e.from = at + Vector2(30, 60); e.to = at - Vector2(200, 400); e.yaw = 0.46; e.pos = e.from
		"crane_land": e.lift = 0.12
		"crane_off": e.lift = 0.03
		"crane_small": e.lift = 0.84
var _crane_at := Transform3D.IDENTITY
