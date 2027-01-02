extends "res://staging/scene.gd"
## The prayer before a raid and the sword of light.

static func serves() -> Dictionary:
	return {
		"prayer": {play = "_prayer", played = true},
	}

## The prayer before a raid and the sword of light. --only pray,aim,fall,blow,stand,film
func _prayer() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "pray,aim,fall,blow,stand")).split(","); var f := w.feature("prayer"); var P: Prayer = s.parts.prayer; var crew_ := []
	s.level = 8; s.raids_won = 1; s.raid_t = 1e9; s.storage.refined = 60; s.clock = float(a.get("clock", "0.72")); w.sky.clock = s.clock; p.control = true; p.weapon = 1; var c := Vector2.ZERO; var low := INF
	for i in 600:   # level and open ground near home, where a prayer counts
		var q := s.home() + Vector2.from_angle(i * 2.4) * (38.0 + i * 0.1); var hs := range(20).map(func(k): var o := q + Vector2.from_angle(k * TAU / 10.0) * (6.0 if k < 10 else 15.0); return s.terrain.height(o.x, o.y)); var d: float = hs.max() - hs.min()
		if d < low and hs.min() > s.fac.water + 0.5 and range(20).all(func(k): return s.fac.at(Factory.tile(Vector3(q.x + (k % 5 - 2) * 4.0, 0, q.y - (k / 5) * 5.0))) == null): low = d; c = q
	for i in 2: var q := s.join(2 + i, ["Benjamin", "Ilyra"][i]); q.guise = Look.any([8, 3][i]); q.fair = true; w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.3; for q: Sim.P in crew_: q.stamp = s.time; s.players[1].hp = 100.0; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT prayer ", n)
	var from := func(at: Vector3, to: Vector3, fov: float) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(at, to); w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	var foes := func() -> Array:
		s.ents.clear(); var l := []; var i := 0
		for q: Array in [["raider", Vector2(0, -11)], ["duelist", Vector2(-3.4, -14)], ["raider", Vector2(3.8, -13)], ["gunner", Vector2(1.6, -19)]]: var e := s.spawn("enemy", c + q[1], q[0]); e.house = 0; e.maxhp = Data.ENEMIES[q[0]].hp; e.hp = e.maxhp; e.state = "stagger"; e.t = -1e6; e.yaw = PI + 0.2 * (i - 1); i += 1; l.append(e)
		return l
	var kneel := func(on: bool) -> void: s.players[1].anim = 15 if on else 0; p.control = not on; p.tools.kneel_t = 1e6 if on else 0.0; for q: Sim.P in crew_: q.anim = 15 if on else 0
	p.pos = w.terrain.at(c); p.yaw = 0.0; p.body_yaw = 0.0; crew_[0].pos = w.terrain.at(c + Vector2(2.2, -0.7)); crew_[0].yaw = 1.0; crew_[1].pos = w.terrain.at(c + Vector2(0.9, -2.5)); crew_[1].yaw = PI - 0.3; w.hud.visible = o_hud(); await step.call(0.8)
	var g := w.terrain.at(c)
	if "pray" in only:
		s.raid = {house = 0, state = "warn", t = 45.0, ang = 0.0, budget = 5.0, n = 0, band = 1, style = "plain", lost = 0, helped = -1}; kneel.call(true); await step.call(5.5); from.call(g + Vector3(-5.2, 2.5, 4.6), g + Vector3(1.0, 0.8, -1.0), 48.0); await step.call(0.5); await snap.call("pray"); kneel.call(false); s.raid = {}; await step.call(1.0)
	if "aim" in only:
		foes.call(); w.hud.visible = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.control = true; p.pitch = -0.04; p.tools.kneel_t = 0.0; crew_[0].pos = w.terrain.at(c + Vector2(-5, 3)); crew_[1].pos = w.terrain.at(c + Vector2(5, 3)); await step.call(1.5); await snap.call("aim"); print("SHOT tip ", f.tip()); w.hud.visible = o_hud()
	for q: Array in [["fall", 0.40, Vector3(-10.5, 1.4, 4.0), 6.6, 66.0], ["blow", 0.62, Vector3(-8.0, 1.6, 1.5), 3.4, 58.0], ["stand", 0.95, Vector3(8.5, 1.8, 2.0), 3.9, 60.0]]:
		if not q[0] in only: continue
		var l: Array = foes.call(); await step.call(0.8); P.rest.clear(); s.storage.refined = 60; var e: Sim.Ent = l[0]; var to := w.terrain.at(e.pos); from.call(to + Vector3(q[2].x, 0, q[2].z) + Vector3.UP * q[2].y, to + Vector3.UP * q[3], q[4]); s.players[1].pos = p.pos; f._fall.clear(); P.request(s.players[1], "sword", [e.id]); f._call(e.id, e.pos, true); await step.call(q[1]); await snap.call(q[0]); await step.call(2.0)
	if "film" in only:   # they kneel, the raiders come, the sword falls. One picture for every second one of the game
		var film := func(sec: float) -> void:
			var e := t + sec; while t < e - 0.001: for q: Sim.P in crew_: q.stamp = s.time; s.players[1].hp = 100.0; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s_film_%06d.jpg" % [out, roundi(t * 1000.0)], 0.93); await get_tree().process_frame
		s.ents.clear(); s.raid = {house = 0, state = "warn", t = 45.0, ang = 0.0, budget = 5.0, n = 0, band = 1, style = "plain", lost = 0, helped = -1}; crew_[0].pos = w.terrain.at(c + Vector2(2.2, -0.7)); crew_[1].pos = w.terrain.at(c + Vector2(0.9, -2.5)); p.pos = w.terrain.at(c); kneel.call(true); from.call(g + Vector3(-5.2, 2.3, 4.6), g + Vector3(1.0, 0.8, -1.0), 48.0); await step.call(4.6); await film.call(2.2)
		kneel.call(false); s.raid = {}; var l: Array = foes.call(); for e: Sim.Ent in l: e.state = "walk"; e.t = 0.0; e.pos += Vector2(0, -7)
		from.call(g + Vector3(-4.4, 2.0, 3.4), g + Vector3(1.0, 2.6, -9.0), 62.0); await step.call(0.4); await film.call(1.3); P.rest.clear(); s.storage.refined = 60; var one: Sim.Ent = l[0]; if s.ents.has(one.id): P.request(s.players[1], "sword", [one.id]); f._call(one.id, one.pos, true)
		await film.call(2.3); print("SHOT film")
	get_tree().quit()
