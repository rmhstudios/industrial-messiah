extends "res://staging/scene.gd"
## Water: streams, the deep lakes, fishing and the flood.

static func serves() -> Dictionary:
	var l := {}
	l["stream"] = {play = "_stream", played = true}
	l["depths"] = {play = "_depths", played = true, staged = "_depths_stage"}
	l["fishing"] = {play = "_fishing", played = true, staged = "_fishing_stage"}
	for n: String in FLOOD:
		l[n] = {play = "_flood", played = true, staged = "_flood_stage", timed = "_flood_pour"}
	return l

static func _depths_stage(s: Sim, _o: Dictionary) -> void:
	Stage.base(s); Stage.crew(s, 4)

static func _fishing_stage(s: Sim, _o: Dictionary) -> void:
	s.techs.merge(Data.TECHS); Stage.crew(s, 2)

static func _flood_stage(s: Sim, _o: Dictionary) -> void:
	Stage.base(s); Stage.home(s, 5)

static func _flood_pour(s: Sim, o: Dictionary) -> void:
	var n: String = o.shot
	s.clock = float(o.get("clock", "0.40")); Stage.crew(s, 4); Stage.flood(s, float(o.get("sec", FLOOD[n][0])), int(o.get("storeys", FLOOD[n][1])))

## `--shot stream`: goods afloat on all three streams and round their bends. `--count` pictures `--step` seconds apart, `--eye x,y,z,lx,ly,lz` from the first bend. `--walk x,z,x2,z2,seconds` sends somebody there and back, `--river x` goes to a river instead. `--self x` sees it through their eyes, `--cut x` lets them strike.
var _root := Vector2(36, 78)
## Where a river near the middle is about knee deep over a few metres.
func _ford() -> Vector2:
	var best := Vector2.ZERO; var low := 1e9; var g: float = w.garden.level
	for i in range(-60, 61): for j in range(-60, 61):
		var q := Vector2(i, j) * 8.0; var off := 0.0; if absf(g - w.terrain.height(q.x, q.y) - 0.5) > 0.3: continue
		for m in 8: var e := q + Vector2.from_angle(m * PI / 4.0) * 6.0; off += absf(g - w.terrain.height(e.x, e.y) - 0.5)
		off += q.length() * 0.002; if off < low: low = off; best = q
	print("FORD ", best, " ", low); return best
func _stream() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; if a.has("river"): _root = _ford()
	p.pos = w.terrain.at(_root + Vector2(-6, 18)); if a.has("river"): w.garden.update(p.pos, 0.0, true); w.tv.update(p.pos, 0.0)
	var q := String(a.get("eye", "4,3.2,13,-1,0,2")).split_floats(","); var h: float = w.garden.level if a.has("river") else w.terrain.height(36, 78); cam.fov = 45
	cam.look_at_from_position(Vector3(_root.x + q[0], h + q[1], _root.y + q[2]), Vector3(_root.x + q[3], h + q[4], _root.y + q[5])); get_viewport().disable_3d = true; var t0 := t; var last := float(a.get("after", 9))
	for k in int(a.get("count", 1)):
		while t - t0 < last + k * float(a.get("step", 0.2)): get_viewport().disable_3d = t - t0 < last - 0.4; _wade(p, t - t0); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % k)
	print("SHOT stream"); get_tree().quit()
func _wade(p: Player, s: float) -> void:
	if not a.has("walk"): return
	var q := String(a.walk).split_floats(","); var u := fposmod(s / q[4], 2.0); var from := _root + Vector2(q[0], q[1]); var to := _root + Vector2(q[2], q[3]); if u > 1.0: u -= 1.0; var o := from; from = to; to = o
	var d := (to - from).normalized(); var at := from.lerp(to, u); p.puppet = not a.has("self"); p.view.first_person = not p.puppet; p.camera_owned = p.view.first_person; p.pos = Vector3(at.x, 0, at.y); p.pos.y = w.terrain.height(at.x, at.y); p.pos.y = p.ground.surface(p.pos)[0]; p.yaw = atan2(-d.x, -d.y); p.body_yaw = p.yaw; p.pitch = float(a.get("pitch", -0.75)); p.ground_speed = from.distance_to(to) / q[4]
	p.vel = Vector3(d.x, 0, d.y) * p.ground_speed; p.weapon = int(a.has("cut")); if a.has("cut") and p.act == 0: p.blade.attack(true)
## `--shot depths`: in the deepest lake near home. Each row is one picture: clock, eye and what it looks at, both from the middle of the lake and the heights from its surface,
## degrees seen, and per friend: from where, which way, metres a second. --only up,bed. --look x,y,z,x,y,z for another look at it, --frames 3 for more of each, --deep: that lake by its place.
const DEPTHS := {
	day = [0.38, Vector3(0, -2.6, 0), Vector3(7, -3.4, 5), 68, []], up = [0.42, Vector3(0, -3.2, 0), Vector3(2.4, 0, 1.6), 74, [[Vector3(-0.4, -1.9, 0.6), Vector3(1, 0, 0.1), 2.6]]], high = [0.40, Vector3(0, -0.7, 0), Vector3(7, 0.6, 5), 68, []],
	bed = [0.38, Vector3(0, -3.0, 0), Vector3(6, -4.2, 4), 62, [[Vector3(4.2, -3.6, 1.6), Vector3(0.4, -0.10, 0.9), 2.4], [Vector3(3.0, -4.4, 4.6), Vector3(0.95, 0.05, -0.2), 3.2]]], dash = [0.38, Vector3(0, -2.4, 0), Vector3(6, -3.0, 4), 62, [[Vector3(5.0, -3.6, 1.0), Vector3(-0.3, -0.05, 1.0), 8.5]]],
	night = [0.93, Vector3(0, -2.2, 0), Vector3(6, -2.4, 4), 66, [[Vector3(4.2, -3.2, 1.6), Vector3(0.3, 0.0, 0.9), 2.4]]], moon = [0.93, Vector3(0, -3.0, 0), Vector3(-2.2, 0, -2.4), 74, []], dusk = [0.735, Vector3(0, -2.4, 0), Vector3(-6, -1.4, 4), 66, []],
	blood = [0.40, Vector3(0, -2.6, 0), Vector3(6, -2.4, 4), 66, [[Vector3(3.6, -3.4, 1.6), Vector3(0.3, 0.0, 0.9), 2.4]]], blood_up = [0.40, Vector3(0, -3.0, 0), Vector3(2.0, 0, 1.6), 74, []],
	above = [0.38, Vector3(-2.0, 1.3, -1.6), Vector3(2.4, -1.0, 2.0), 62, [[Vector3(0.6, -2.5, 1.2), Vector3(0.9, 0.0, -0.3), 2.4], [Vector3(3.0, -3.4, 1.0), Vector3(0.2, 0.0, 0.9), 2.4]]], over = [0.38, Vector3(4.0, 4.0, -3.0), Vector3(-0.6, -1.0, 1.4), 62, [[Vector3(0.0, -2.3, 1.4), Vector3(0.9, 0.0, -0.3), 2.4], [Vector3(2.4, -3.4, 0.8), Vector3(0.2, 0.0, 0.9), 2.4]]],
	skim = [0.38, Vector3(0, 0.10, 0), Vector3(6, -0.1, 4), 68, []], dip = [0.38, Vector3(0, -0.10, 0), Vector3(6, -0.25, 4), 68, []], shore = [0.38, Vector3.INF, Vector3.INF, 68, []]}
func _depths() -> void:
	var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; cam.near = 0.05; var g: float = w.terrain.level; var at := Vector2.ZERO; var best := -1e9; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false)
	for i in range(-75, 76): for j in range(-75, 76):
		var q := Vector2(i, j) * 8.0; if g - w.terrain.height(q.x, q.y) < 4.5: continue
		var low := 99.0; for m in 8: var e := q + Vector2.from_angle(m * PI / 4.0) * 9.0; low = minf(low, g - w.terrain.height(e.x, e.y))
		var v := low - q.length() * 0.004; if v > best: best = v; at = q
	if a.has("deep"): var q := String(a.deep).split_floats(","); at = Vector2(q[0], q[1])
	print("LAKE ", at, " ", snappedf(g - w.terrain.height(at.x, at.y), 0.1)); var o := Vector3(at.x, g, at.y); p.pos = w.terrain.at(at + Vector2(0, 60)); var bank := at; while w.terrain.height(bank.x, bank.y) < g and bank.distance_to(at) < 90.0: bank += Vector2(0.5, 0.0)
	var friends: Array = [2, 3, 4, 5].map(func(i): return s.players[i]); for q in friends: w.looks[q.peer] = q.guise; q.pos = w.terrain.at(at + Vector2(0, 70)); q.stamp = s.time
	w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); cam.look_at_from_position(o + Vector3(2, 3, 2), o); await _friends(0.6); var glass := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(glass, true)
	for n: String in DEPTHS:
		if only and not n in only: continue
		var q: Array = DEPTHS[n]; var eye: Vector3 = o + q[1]; var to: Vector3 = o + q[2]; if n == "shore": eye = Vector3(bank.x - 5.0, g - 1.0, bank.y); to = Vector3(bank.x + 1.0, g - 0.7, bank.y + 1.0); eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 0.4)
		if a.has("look"): var u := String(a.look).split_floats(","); eye = o + Vector3(u[0], u[1], u[2]); to = o + Vector3(u[3], u[4], u[5])
		var red := n.begins_with("blood"); if red and not w.feature("plagues").here("blood"): s.level = maxi(s.level, Data.PLAGUE.level); s.parts.plagues.begin("blood"); w.feature("plagues").state(s.parts.plagues.state()); w.feature("plagues").view.settle()
		elif not red and w.feature("plagues").here("blood"): s.parts.plagues.finish(false); w.feature("plagues").state(s.parts.plagues.state()); w.feature("plagues").view._red = 0.0; w.feature("plagues").view._wet(0.0)
		s.clock = q[0]; w.st.clock = q[0]; w.sky.clock = q[0]; w.sky._last = -1.0; cam.fov = q[3]; cam.look_at_from_position(eye, to); var t0 := t
		while t - t0 < 2.4:
			for i in friends.size():
				var f: Sim.P = friends[i]; f.stamp = s.time; if i >= q[4].size(): f.pos = w.terrain.at(at + Vector2(i * 2, 70)); f.anim = 0; continue
				var r: Array = q[4][i]; var d := (r[1] as Vector3).normalized(); f.pos = o + r[0] + d * r[2] * (t - t0 - 2.1); f.yaw = atan2(-d.x, -d.z); f.look = f.yaw; f.pitch = asin(d.y); f.anim = Figures.SWIM; f.moving = true
			RenderingServer.render_loop_enabled = t - t0 > (1.4 if n == "dash" else 2.15); await get_tree().process_frame
		var ms := []; for k in int(a.get("frames", 1)): await RenderingServer.frame_post_draw; ms.append(RenderingServer.viewport_get_measured_render_time_gpu(glass)); get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [out, n, "" if k == 0 else str(k)])
		@warning_ignore("integer_division")
		ms.sort(); print("SHOT depths %s under %.2f, %d draws, gpu %.1f ms" % [n, w.depths.under, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ms[ms.size() / 2]])
	get_tree().quit()
## `--shot fishing`: friends at a bank, one with a line out, one throwing a net, `eyes`: the same bank as you see it, `under`: from below. `river`: a net from bank to bank, `boat`, `great`, `jetty`. --only bank,eyes
func _fishing() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; var f: Feature = w.feature("fish"); var out := String(a.out).trim_suffix(".png"); s.techs.fishing = true; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes())
	var best := 0; var most := -INF; for i in f.nat.len(): var q: Vector2 = f.nat.at(i); var v: float = -absf(f.nat.lies(i).y - 5.5) - q.length() * 0.004; if v > most and q.length() > 90.0: most = v; best = i
	var c: Vector2 = f.nat.at(best); var g: float = w.terrain.level; var way := Vector2.ZERO; var near := INF   # to the nearest bank
	for k in 48:
		var d := Vector2.from_angle(k * TAU / 48.0); var r := 1.0; while r < 30.0 and w.terrain.wet(c.x + d.x * r, c.y + d.y * r): r += 0.5
		if r < near: near = r; way = d
	var side := way.orthogonal(); var on_ := func(x: float, y: float) -> Vector3: return w.terrain.at(c + way * (near + y) + side * x)
	s.clock = float(a.get("clock", "0.40")); w.st.clock = s.clock; w.sky.clock = s.clock; w.sky._last = -1.0; var friends: Array = [2, 3].map(func(i): return s.players[i]); for q in friends: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var o := Vector3(c.x, g, c.y); var stand := func() -> void:
		if friends[0].on: for q: Sim.P in friends: q.anim = Figures.SIT; q.stamp = s.time   # they are in a boat
		if friends[0].on: return
		for i in 2: var q: Sim.P = friends[i]; q.pos = on_.call([-1.6, 2.4][i], 0.7); var d := o - q.pos; q.yaw = atan2(-d.x, -d.z); q.anim = 0; q.stamp = s.time
		f.lines = {friends[0].peer: [f.nat.cell(best), c + side * -1.5]}
	p.pos = on_.call(6.0, 9.0); w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); stand.call(); await _friends(2.0)
	var seine := _seine(s, c)
	for n: String in ["bank", "under", "eyes", "river", "boat", "great", "jetty"]:
		if a.has("only") and not n in String(a.only).split(","): continue
		if n == "bank": cam.fov = 58; cam.look_at_from_position(on_.call(8.5, 2.4) + Vector3.UP * 2.6, o + Vector3(way.x, 0.2, way.y) * 1.2); f._throw(friends[1].peer, c + side * 1.0, func() -> void: pass)
		if n == "under": var e := o + Vector3(way.x, 0, way.y) * -1.8; e.y = maxf(g - 1.3, w.terrain.height(e.x, e.z) + 0.3); cam.fov = 70; cam.look_at_from_position(e, o + Vector3(way.x, -0.4, way.y) * 1.5)
		if n == "boat" and not await _rowed(s, friends, f.nat): continue
		if n == "great" and not await _rowed(s, friends, f.nat, true): continue
		if n == "jetty" and not await _jetty(s, c): continue
		if n == "river":
			if seine == null: continue
			var u := Fish.span(w.terrain, seine.pos, seine.rot); var f3 := Vector3(Factory.DIRS[seine.rot].x, 0, Factory.DIRS[seine.rot].y); var at := Vector3(seine.center().x, g, seine.center().y); var r3 := f3.cross(Vector3.UP); cam.fov = 58
			cam.look_at_from_position(at - f3 * 6.0 - r3 * 10.0 + Vector3.UP * 7.5, at + f3 * u.y * 0.4 + Vector3.UP * 0.3)
		if n == "eyes": w.hud.visible = true; p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = on_.call(0.4, 0.5); p.yaw = atan2(way.x, way.y); p.body_yaw = p.yaw; p.pitch = -0.32
		var t0 := t; while t - t0 < 0.45: stand.call(); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n]); print("SHOT fishing ", n, "  ", p.target.get("text", ""))
		if n == "eyes": w.hud.visible = false; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0
	get_tree().quit()
## Two friends in a boat in the deep, one of them with a line out. `great`: beside the great fish, as it leaps.
func _rowed(s: Sim, friends: Array, nat: NativeFish, great := false) -> bool:
	for i in nat.len():
		if not (NativeFish.great(nat.cell(i)) if great else NativeFish.deep(nat.cell(i))): continue
		var q: Vector2 = nat.at(i); var e := s.spawn("boat", q + Vector2(5.0, 1.0)); e.maxhp = 100; e.hp = 100; e.state = "idle"; e.y = s.terrain.level; e.yaw = 0.7; e.driver = friends[1].peer; friends[1].vehicle = e.id; friends[1].steer = Vector3(e.pos.x, e.y, e.pos.y); friends[1].steer_yaw = e.yaw; friends[1].pos = Vector3(e.pos.x, e.y, e.pos.y); s.seats.hold(friends[0], e.id, 1)
		w.feature("fish").lines = {friends[0].peer: [nat.cell(i), q]}; var o := Vector3(e.pos.x, e.y, e.pos.y); w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); await _friends(1.0); cam.fov = 52; for q_: Sim.P in friends: q_.anim = Figures.SIT
		cam.look_at_from_position(o + Vector3(5.4, 2.4, -2.6), o + Vector3(-0.8, 0.4, -0.2))
		if great: var g: Feature = w.feature("fish"); cam.fov = 60; cam.look_at_from_position(o + Vector3(4.6, 3.0, 6.0), Vector3(q.x, o.y + 0.8, q.y)); g._breach = 0.0; var t0 := t; while t - t0 < 0.35: await get_tree().process_frame
		return true
	return false
## A jetty with a boat before it.
func _jetty(s: Sim, c: Vector2) -> bool:
	for k in 4000:
		var tile := Factory.tile(Vector3(c.x, 0, c.y)) + Vector2i(Vector2.from_angle(k * 2.4) * sqrt(k) * 0.6)
		for r in 4:
			if s.fac.can_place("jetty", tile, r) != "": continue
			var b := s.fac.add("jetty", tile, r); w.placed([b.id, "jetty", tile, r, b.hp, "", ""], false); var at := Boats.slip(s.terrain, tile, r); var e := s.spawn("boat", at); e.maxhp = 100; e.hp = 100; e.state = "idle"; e.y = s.terrain.level; e.yaw = Boats._along(b)
			var o := Vector3(b.center().x, e.y, b.center().y); var d := Vector3(Factory.DIRS[r].x, 0, Factory.DIRS[r].y); w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); await _friends(1.0); cam.fov = 52; cam.look_at_from_position(o + d * 3.0 + d.cross(Vector3.UP) * 11.5 + Vector3.UP * 5.2, o + d * 3.2 + Vector3.UP * 0.4); return true
	return false
## A net from bank to bank where the water is about 20 m wide, as near to `c` as there is such a place.
func _seine(s: Sim, c: Vector2) -> Factory.B:
	var best := []; var least := INF
	for x in range(-60, 61): for y in range(-60, 61):
		var tile := Factory.tile(Vector3(c.x, 0, c.y)) + Vector2i(x, y); if (x + y) % 2: continue
		for r in 4:
			if s.fac.can_place("seine", tile, r) != "": continue
			var u := Fish.span(s.terrain, tile, r); var v := absf(u.y - u.x - 18.0) + Vector2(x, y).length() * 0.05; if v < least: least = v; best = [tile, r]
	if best.is_empty(): return null
	var b := s.fac.add("seine", best[0], best[1]); b.out = {fish = 12}; w.placed([b.id, "seine", b.pos, b.rot, b.hp, "", ""], false); return b
## The flood. `--sec` and `--storeys` for another moment of it, `--only far,swim` for some of its pictures. The first one has no name of its own.
const FLOOD := {flood_rain = [300.0, 1], flood_half = [1000.0, 3], flood_hold = [1100.0, 3], flood_dove = [1100.0, 3], flood_land = [1100.0, 3], flood_page = [300.0, 1]}   ## seconds of rain, storeys that stand
func _flood() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var f: Flood = s.parts.flood; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); p.camera_owned = false; p.control = false; p.view.first_person = false; w.hud.visible = o_hud()
	var friends: Array = [2, 3, 4, 5].map(func(i): return s.players[i]); for q in friends: w.looks[q.peer] = q.guise
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.17; (func(): for q in friends: q.stamp = s.time).call(); await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void:
		if only and not (n if n else "main") in only: return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + ("_" + n if n else "") + ".png"); print("SHOT flood ", n)
	var see := func(n: String, eye: Vector3, at: Vector3, lens := 60.0) -> void:
		if only and not (n if n else "main") in only: return
		cam.fov = lens; cam.look_at_from_position(eye, at); await step.call(0.4); await snap.call(n)
	var side := Vector2.from_angle(-f.yaw); var long := side.orthogonal(); var on := func(q: Vector2, up: float) -> Vector3: var h := maxf(w.terrain.height(q.x, q.y), w.fac.water); return Vector3(q.x, h + up, q.y)
	for i in friends.size(): friends[i].pos = on.call(f.at + side * 10.0 + long * (i * 3.0 - 4.0), 0.0)
	p.pos = on.call(f.at + side * 16.0, 0.0); await step.call(1.5)
	RenderingServer.render_loop_enabled = false; while not w.figs.dressed(): await get_tree().process_frame; for q in friends: q.stamp = s.time   # or somebody changes clothes between two pictures
	RenderingServer.render_loop_enabled = true; await step.call(0.2)
	match a.shot:
		"flood_rain", "flood_half":
			var home := s.home(); var shore := _shore_of(home)
			for i in friends.size(): friends[i].pos = on.call(home + Vector2(6 + i * 2.5, 9 + i * 3), 0.0); friends[i].yaw = i * 1.1
			if a.shot == "flood_half": for i in friends.size(): friends[i].pos.y = w.fac.water - Data.FLOOD.eyes; friends[i].anim = Figures.SWIM
			await step.call(1.0)
			await see.call("", on.call(home + Vector2(16, 26), 3.2), on.call(home + Vector2(-4, -6), 1.5))
			var out_ := _off_shore(shore); await see.call("bank", on.call(shore + out_ * 9.0 + out_.orthogonal() * 5.0, 2.6), on.call(shore - out_ * 5.0, 0.3))
			await see.call("above", on.call(shore, 26.0), on.call(shore + (shore - home).normalized() * 10.0, 0.0))
			await see.call("far", on.call(home + Vector2(30, 80), 14.0), on.call(home, 2.0))
			await see.call("ark", on.call(f.at - side * 33.0 + long * 20.0, 6.0), on.call(f.at, 4.0))
			await see.call("ramp", on.call(f.at + side * 21.0 - long * 3.0, 3.0), on.call(f.at + long * 4.0, 4.0))
			for i in friends.size(): friends[i].pos = on.call(f.at + side * 11.0 - long * (i * 2.6 - 1.0), -Data.FLOOD.eyes if a.shot == "flood_half" else 0.0); friends[i].yaw = f.yaw + 0.3 * i
			await see.call("swim", friends[1].pos + Vector3(4.5, 2.6, 5.5), friends[1].pos + Vector3(0, 1.0, 0), 50.0)
			await see.call("bow", on.call(f.at + long * 46.0 - side * 9.0, 4.0), on.call(f.at, 5.0))
			for q in friends: s.request(q.peer, "ark_in", [])
			s.request(1, "ark_in", []); p.camera_owned = true; await step.call(1.0); var x: Transform3D = w.feature("flood").ship.transform; await snap.call("seat"); p.camera_owned = false
			await see.call("aboard", x * Vector3(5.5, 11.5, -24.0), x * Vector3(0, 4.0, -12.0), 55.0)
		"flood_hold", "flood_dove", "flood_land":
			s.parts.beasts.given = {lamb = ["Fluff", "Dana", 1], dove = ["Noa", "Dana", 1], ass = ["Balaam", "Ilyra", 1]}
			for q in friends: s.request(q.peer, "ark_in", [])
			for q in [["beasts", "lamb"], ["flood", "silo"], ["flood", "plate"], ["beasts", "ass"], ["flood", "lampstand"], ["multitude", "%s" % s.parts.multitude.cargo()[0].id if s.parts.multitude.cargo() else ""], ["flood", "labour"], ["flood", "blade2"], ["tablets", "1"], ["flood", "gear"], ["beasts", "dove"]]: s.request(2, "ark_load", q)
			s.request(1, "ark_in", []); p.camera_owned = true; await step.call(0.5); f.t = Data.FLOOD.time; await step.call(0.8); await snap.call("close"); await step.call(4.2); var h: Hold = w.feature("flood").hold
			if a.shot == "flood_hold":
				await snap.call(""); p.yaw += 0.9; await step.call(0.5); await snap.call("left"); p.yaw -= 1.9; await step.call(0.5); await snap.call("right"); p.yaw += PI + 1.0; await step.call(0.5); await snap.call("back"); p.camera_owned = false
				await see.call("all", h.transform * Vector3(0.0, 3.6, 7.0), h.transform * Vector3(0, 1.0, -3.0), 72.0)
				for i in 8: var q: Transform3D = h.transform * (h._stalls[i] as Transform3D); await see.call("stall%d" % (i + 1), q * Vector3(0, 1.4, -2.7), q * Vector3(0, 0.7, 0), 55.0)
				h.stow([["gift", "", "", "", "", "wisdom"], ["pilgrim", "", "", "", "", "4"], ["tablet", "", "", "", "", "1"], ["psalm", "", "", "", "", "labour"], ["building", "", "", "", "", "lampstand"], ["building", "", "", "", "", "belt2"]])
				for i in 6: var q: Transform3D = h.transform * (h._stalls[i] as Transform3D); await see.call("more%d" % (i + 1), q * Vector3(0, 1.4, -2.7), q * Vector3(0, 0.7, 0), 55.0)
			else:
				p.yaw = h.first_look(p.seat); p.pitch = 0.0; w.hud.visible = true; f._go(Flood.LIGHT); w.feature("flood").state(f.state())
				for q in [[2.6, "line"], [5.4, "in"], [5.8, "near"], [6.3, ""], [12.0, "vote"]]: await step.call(q[0] - w.feature("flood").t); await snap.call(q[1])
				if a.shot == "flood_land": f.chosen = "giants"; f._go(Flood.LAND); w.feature("flood").state(f.state()); for q in [[0.5, "up"], [0.8, "door"], [1.3, "open"], [1.9, "light"], [2.6, "white"]]: await step.call(q[0] - w.feature("flood").t); await snap.call(q[1])
		"flood_page":
			for q in [["flood", "silo"], ["flood", "plate"], ["flood", "labour"]]: s.request(2, "ark_load", q)
			s.request(1, "ark_in", []); for q in [2, 3]: s.request(q, "ark_in", [])
			s.request(2, "ark_ready", [true]); await step.call(1.0); w.hud.visible = true; w.hud.open("flood"); await step.call(1.5); await snap.call(""); w.feature("flood").page_.group = "item"; w.hud.rebuild(); await step.call(0.6); await snap.call("goods")
	get_tree().quit()
## The dry place nearest to home from which one sees the water.
func _shore_of(home: Vector2) -> Vector2:
	for i in 40000: var q := home + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.5; var y := w.terrain.height(q.x, q.y); if y > w.fac.water + 0.2 and y < w.fac.water + 0.9: return q
	return home
## The way the water lies from there.
func _off_shore(q: Vector2) -> Vector2:
	var r := Vector2.ZERO; for i in 16: var o := Vector2.from_angle(i * TAU / 16.0); r += o * (w.terrain.height(q.x, q.y) - w.terrain.height(q.x + o.x * 8.0, q.y + o.y * 8.0))
	return r.normalized()
