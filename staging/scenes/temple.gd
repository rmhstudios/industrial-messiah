extends "res://staging/scene.gd"
## The Temple, the scrolls in jars and the bells.

static func serves() -> Dictionary:
	var l := {}
	for n: String in TEMPLE:
		l[n] = {play = "_temple", played = true, staged = "_temple_stage", clock = TEMPLE[n][0]}
	for n: String in SCROLL_SHOTS:
		l[n] = {play = "_scrolls", played = true}
	l["bells"] = {play = "_bells", played = true}
	return l

static func _temple_stage(s: Sim, o: Dictionary) -> void:
	var n: String = o.shot
	s.storm_t = 1e9; Stage.temple(s, int(o.get("stage", TEMPLE[n][1])), float(o.get("of", TEMPLE[n][2]))); Stage.crew(s, 4); if n == "temple_rising": Stage.shrines(s, 9, Factory.tile(s.terrain.at(Temple._from(s.parts.temple.site(), Vector2(28, 24)))), 5.0); s.construction.recount(); s.parts.temple.haul = true; for k in s.storage: s.storage[k] = 9e5

## The temple, one picture a row: clock, stages that stand, how much of the goods for the next is there, eye, what it looks at, both from the middle of the site with its front towards -Z,
## field of view, where friends stand. `--stage N --of 0.5` for another state, `--eye x,y,z,x,y,z` for another look, `--clock 0.93` by night, `--frames 2` for two in a row.
const TEMPLE := {
	temple = [0.33, 7, 0.0, Vector3(-29, 13, -39), Vector3(1, 8.5, 0), 55, [Vector3(2, 0, -18), Vector3(4, 0, -20), Vector3(-3, 0, -17)]],   # you yourself stand out of the picture
	temple_far = [0.33, 7, 0.0, Vector3(-90, 62, -200), Vector3(0, 8, 0), 40, []],
	temple_rising = [0.36, 3, 0.55, Vector3(-19, 7, -27), Vector3(1, 5, 0), 58, [Vector3(5, 0, -19)]],
	temple_court = [0.38, 7, 0.0, Vector3(-7, 2.7, -12), Vector3(4, 3.5, 2), 68, [Vector3(-3, 1, -8), Vector3(3, 1, -9)]],
	temple_hall = [0.42, 7, 0.0, Vector3(0.6, 4.4, -0.4), Vector3(-0.3, 4.2, 12), 72, [Vector3(1.6, 2, 4.4), Vector3(-1.2, 2, 6)]],
	temple_plans = [0.36, 2, 0.6, Vector3(-19, 7, -27), Vector3(1, 5, 0), 58, []]}
func _temple() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = o_hud(); p.camera_owned = false; p.control = false; p.view.first_person = false; p.view.own_blend = 0.0; for q: Sim.P in s.players.values(): if q.peer != w.my_id: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var row: Array = TEMPLE[a.shot]; var f := w.feature("temple"); var x: Transform3D = f.site().data.xf; var u := String(a.get("eye", "")).split_floats(","); var eye: Vector3 = row[3]; var to: Vector3 = row[4]; if u.size() == 6: eye = Vector3(u[0], u[1], u[2]); to = Vector3(u[3], u[4], u[5])
	var on := func(q: Vector3) -> Vector3: var h: Vector3 = x * q; h.y = maxf(w.terrain.height(h.x, h.z), w.solid.ground(h + Vector3.UP * 0.6, 0.6).x); return h
	eye = x * eye; eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 1.7); var i := 0; for q: Sim.P in s.players.values():
		if q.peer != w.my_id: q.pos = on.call(row[6][i]) if i < row[6].size() else w.terrain.at(Vector2(x.origin.x, x.origin.z) + Vector2(300, i * 3)); q.yaw = i * 1.7; i += 1
	p.pos = w.terrain.at(Vector2(eye.x, eye.z)) if a.shot == "temple_far" else on.call(Vector3(17.5, 0, 0)); p.vel = Vector3.ZERO; p.grounded = true; s.players[1].pos = p.pos
	await _friends(12.0 if a.shot == "temple_rising" else 3.0); cam.fov = row[5]; cam.look_at_from_position(eye, x * to); if a.shot == "temple_plans": w.my_stat()[Rows.Crew.PACK] = {gear = 20, plate = 12}; w.hud.visible = true; w.hud.open("temple")
	await _friends(0.4, true); for k in int(a.get("frames", 1)): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if k == 0 else String(a.out).trim_suffix(".png") + "_%d.png" % k); await _friends(0.0, true)
	print("SHOT ", a.shot, " stage ", f.stage, " shown ", snappedf(f._shown, 0.01), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
## Scrolls in jars: `scrolls_jar` a sealed one beside an opened one, `scrolls_lake` one on the bed of a lake, `scrolls_treasury` the lost treasury, shut and then
## open. `--clock 0.92` for the night, `--eye x,y,z,x,y,z` for another look, both from the place with its front towards -Z. What the host knows is made up here.
const SCROLL_SHOTS := ["scrolls_jar", "scrolls_lake", "scrolls_treasury"]
## Riddles as a crew late in the hunt has them, with long names.
static func _scroll_word(open: bool, at: Array = [], looted: Array = []) -> Dictionary:
	var rows := [[Riddles.CLIFF, 0, 0, 7, Vector2.ZERO, ""], [Riddles.LAKE, 1, 3, 12, Vector2(0, -350), "Ilyra"], [Riddles.GRASS, 2, 6, 9, Vector2(420, 40), "Sabri of the long river"], [Riddles.KEEP, 0, 1, 23, Vector2(-60, 260), "Ada"], [Riddles.CAVERN, 0, 4, 4, Vector2(300, -500), "Tahn"]]
	var d := {rows = rows, at = [Riddles.CAVERN, Vector2(300, -300), 0.0], opened = [[Riddles.CLIFF, Vector2(0, -350), 0.0], [Riddles.LAKE, Vector2(420, 40), 0.0], [Riddles.GRASS, Vector2(-60, 260), 0.0]], ring = [Vector2(280, -320)], open = false}
	if open: rows.append([Riddles.TREASURY, 1, 2, 15, Vector2(300, -300), "Ada"]); d = {rows = rows, opened = d.opened + [[Riddles.TREASURY, Vector2(600, -200), 0.0]], open = true}
	if at: d = {rows = rows.slice(0, 1), at = at, opened = looted}
	return d
## The nearest place to p under `deep` metres of water.
func _scroll_place(p: Vector2, deep: float) -> Vector2:
	for i in 6000: var q := p + Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0; if w.terrain.height(q.x, q.y) < w.terrain.level - deep: return q
	return p
func _scrolls() -> void:
	done = true; var p := w.player; var s := Net.sim; s.parts.scrolls.second(); cam = p.cam; w.hud.visible = o_hud(); p.camera_owned = false; p.control = false; p.view.first_person = false; p.view.own_blend = 0.0; var f := w.feature("scrolls")
	var lake: bool = a.shot == "scrolls_lake"; var chest: bool = a.shot == "scrolls_treasury"; var rule: Array = [] if lake else s.parts.scrolls.place(Riddles.TREASURY if chest else Riddles.CLIFF, Vector2(40, 200), RandomNumberGenerator.new()); var c: Vector2 = _scroll_place(Vector2(40, 200), 3.5) if lake else rule[1]   # where the rules would put it
	var kind := Riddles.TREASURY if chest else Riddles.LAKE if lake else Riddles.CLIFF; var yaw: float = rule[2] if chest else 0.0; var eye := Vector3(-8, 4.0, -15) if chest else Vector3(0.6, 1.3, -2.6) if lake else Vector3(1.0, 1.5, -3.0); var to := Vector3(0, 2.0, 0) if chest else Vector3(0.5, 0.45, 0)
	var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: eye = Vector3(u[0], u[1], u[2]); to = Vector3(u[3], u[4], u[5])
	var x := Transform3D(Basis(Vector3.UP, yaw), w.terrain.at(c)); eye = x * eye; to = x * to; eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + (0.5 if lake else 1.2)); if lake: eye.y = minf(eye.y, w.terrain.level - 0.6)
	var by := c + (Vector2(9, -12).rotated(-yaw) if chest else Vector2(5, 9) if lake else Vector2(3, -2))   # near enough that it shines, out of the picture or at its back
	p.pos = w.terrain.at(by); p.body_yaw = atan2(by.x - c.x, by.y - c.y); s.players[w.my_id].pos = p.pos; s.clock = float(a.get("clock", "0.40")); w.st.clock = s.clock; w.sky.clock = s.clock
	var shots: Array = [["", false]]; if chest: shots.append(["_open", true])
	for q: Array in shots:
		var looted: Array = [] if chest else [[kind, c + Vector2(1.3, 0.2), 0.3]]
		f.take({rows = _scroll_word(false).rows, opened = [[kind, c, yaw]], open = true} if q[1] else _scroll_word(false, [kind, c, yaw], looted))
		if q[1]: f.there[c].roll = 0.0; f._stone(f.there[c], 0.0)
		cam.fov = 55; cam.look_at_from_position(eye, to); w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true); await _friends(4.0); cam.look_at_from_position(eye, to); await _friends(0.4, true)
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "%s.png" % q[0]); print("SHOT %s%s at %s, draws %d" % [a.shot, q[0], c, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
## `--shot bells`: somebody on broken steps behind a friend, by their own eyes and from outside, and the bells on several backs. `--only bench`: pressing them at the shop. `cloak`: on one that flies. Use --hud x.
func _bells() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := _flat(s); var out := String(a.out).trim_suffix(".png"); var f := w.feature("bells"); s.storage.plate = 90; var crew_ := []
	@warning_ignore("incompatible_ternary")
	for i in 4: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn", "Sabri"][i]); q.guise = Look.any([8, 3, 5, 12][i]); q.guise[Look.CLOAK] = int(i == 1); q.fair = true; q.pos = w.terrain.at(c + Vector2(-1.3 if i == 0 else -4.0 - i * 1.3, 0 if i == 0 else -1.0)); q.yaw = PI * 0.5; w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float, walk := 0.0) -> void:
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.35; for q in crew_: q.stamp = s.time; q.pos = w.terrain.at(Vector2(q.pos.x - walk * get_process_delta_time(), q.pos.z)); q.moving = walk > 0.0
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT bells ", n)
	if a.get("only", "") == "bench":
		p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(c); w.tv.update(p.pos, 0.0); (s.players[1] as Sim.P).pos = p.pos; s.parts.bells.have.clear(); f.n = 0; var shop := s.fac.add("workshop", Factory.tile(p.pos) + Vector2i(2, 0), 0)
		w.placed([shop.id, shop.type, shop.pos, shop.rot, shop.hp, "", ""], false); await step.call(0.5)
		w.hud.visible = true; w.hud.open("workshop"); await step.call(0.8)
		for q: ScrollContainer in w.hud.win.find_children("*", "ScrollContainer", true, false): q.scroll_vertical = 9999
		await step.call(0.4); await snap.call("bench"); f._cast(); await step.call(0.3); await snap.call("cast")
		get_tree().quit(); return
	if a.get("only", "") == "cloak":
		var z: Sim.P = crew_[1]; w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.pos = w.terrain.at(c + Vector2(6, 6)); cam.fov = 40.0; s.parts.bells.worn[z.peer] = {by = "Benjamin", t = 0.0, knelt = 0.0, stood = false}; await step.call(0.6)
		for q in [["run", 7.0, 0], ["fly", 7.0, Figures.TUMBLE]]:
			z.anim = q[2]; for i in 3: await step.call(0.45 if i == 0 else 0.16, q[1]); cam.look_at_from_position(z.pos + Vector3(1.8, 2.2, 1.6), z.pos + Vector3.UP * 0.9); await snap.call("%s_%d" % [q[0], i])
		get_tree().quit(); return
	p.control = true; p.pos = w.terrain.at(c); p.yaw = PI * 0.5; p.body_yaw = p.yaw; p.pitch = -0.25; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; w.tv.update(p.pos, 0.0); w.hud.visible = o_hud(); s.parts.bells.have[w.my_id] = 3; f.n = 3; _key(KEY_C, true); await step.call(2.5); await snap.call("offer"); p.use.now(); await step.call(0.12); await snap.call("pin"); await step.call(0.5); await snap.call("pinned")
	w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = 40.0; cam.look_at_from_position(p.pos + Vector3(1.6, 1.7, 3.9), p.pos + Vector3(-0.7, 0.95, 0)); await step.call(0.4); await snap.call("sneak"); _key(KEY_C, false)
	for q in crew_: s.parts.bells.worn[q.peer] = {by = "Ilyra", t = 0.0, knelt = 0.0, stood = false}
	for q in [["near", Vector3(1.5, 1.35, 0.7), -1.3, 34.0], ["row", Vector3(3.6, 1.7, 1.6), -3.5, 45.0]]:
		var at := w.terrain.at(c); if q[0] == "row": p.pos = w.terrain.at(c + Vector2(6, 6))
		cam.fov = q[3]; await step.call(0.6); cam.look_at_from_position(at + Vector3(q[2], 0, 0) + q[1], at + Vector3(q[2], 0.95, 0)); await step.call(0.2); await snap.call(q[0])
	for i in 4: await step.call(0.18, 2.0); cam.look_at_from_position((crew_[0] as Sim.P).pos + Vector3(1.8, 1.5, 0.9), (crew_[0] as Sim.P).pos + Vector3.UP * 0.95); await snap.call("walk_%d" % i)
	get_tree().quit()
