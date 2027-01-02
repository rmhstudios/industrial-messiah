extends "res://staging/scene.gd"
## Building: the free camera, frames and tablets, plans, streams, reach and what is said of a machine.

static func serves() -> Dictionary:
	var l := {}
	l["aloft"] = {play = "_aloft", played = true}
	l["carve"] = {play = "_carving", played = true}
	l["tablet"] = {still = "_tablet_still"}
	l["plan"] = {still = "_half_built"}
	l["flows"] = {play = "_flows", played = true}
	l["reach"] = {play = "_reach", played = true, staged = "_reach_stage"}
	l["dive"] = {play = "_dive", played = true, staged = "_dive_stage"}
	l["readout"] = {play = "_readout", played = true, staged = "_readout_stage"}
	return l

static func _reach_stage(s: Sim, _o: Dictionary) -> void:
	Stage.base(s); Stage.farm(s, REACH_FARM); Stage.put(s, "potter", Vector2i(16, 24)); Stage.put(s, "crate", Vector2i(20, 25)); Stage.put(s, "repair", Vector2i(8, 9))

static func _dive_stage(s: Sim, _o: Dictionary) -> void:
	Stage.base(s); for i in 2: Stage.belt(s, "belt2", Vector2i(14 + i * 6, 40), Vector2i(14 + i * 6, 32))
	Stage.put(s, "smelter", Vector2i(24, 35))

static func _readout_stage(s: Sim, _o: Dictionary) -> void:
	Stage.readout(s, Vector2i((_flat(s) / Data.TILE).floor()))

func _tablet_still() -> void:
	var p := w.player
	p.pos = w.terrain.at(Vector2(-44, -16)); p.body_yaw = -0.6; _tablet().hang(1); if a.has("mirror"): w.feature("tablets").command("mirror")

## `--shot plan`: a house of five by five with forges beside it, laid as a plan and half built. A stream lies where one of its own goes.
func _half_built() -> void:
	var p := w.player; var part = Net.sim.parts.plans; var s := Net.sim; s.techs.merge(Data.TECHS); w.st.techs = s.techs.keys()
	@warning_ignore("integer_division")
	var rows := Stage.hall(5).filter(func(r): return r[0] != "rack"); for i in 3: rows.append(["smelter", 6, i * 3 - (i / 3), 0, "plate", ""])
	for x in 9: rows.append(["belt1", x, 8, 0, "", ""])
	rows = Pattern.order(rows); var at := Vector2i.ZERO; var states := PackedByteArray()
	for i in 200:
		at = Vector2i(-24, -14) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0); Pattern.check(s.fac, s.techs, rows, at, states, 0, rows.size()); if states.count(Pattern.FREE) == rows.size(): break
	var stone := s.fac.add("belt1", at + Vector2i(6, 8), 1); w.placed([stone.id, stone.type, stone.pos, stone.rot, stone.hp, "", ""], false)
	var q: Dictionary = part._add({name = "Forge house", by = "Tahn", at = at, size = Vector2i(9, 9), rows = rows, left = PackedInt32Array(range(rows.size())), had = rows.size()}); s.emit.call("plan", part._full(q), 0)
	for k in Data.ITEMS: s.storage[k] = 9000
	for i in 57: var k: Array = part.next(Vector2.ZERO, INF); if k: part.put(k[0], k[1])
	for k in Data.ITEMS: s.storage[k] = 0
	for i in q.left: if rows[i][0] == "belt1" and rows[i][1] == 6: q.wait[i] = INF   # where the stray stream lies there is no room: that one is red
	part._tell()
	var mid := Vector2(at + Vector2i(4, 5)) * Data.TILE; p.pos = w.terrain.at(mid + Vector2(10, 9)); p.body_yaw = atan2(10.0, 9.0); var look := w.terrain.at(mid + Vector2(2, 1)) + Vector3.UP; var eye := look + Vector3(7, 11, 17)
	if not a.has("eye"): a.eye = "%f,%f,%f,%f,%f,%f" % [eye.x, eye.y, eye.z, look.x, look.y, look.z]
	print("SHOT plan at %s, %d of %d stand" % [at, q.had - q.left.size(), q.had])
## `--shot aloft`: the free camera over the base. `--with belt1` draws a line of that, `--with remove` points at a machine to take down, `--with tablet` hangs one.
func _aloft() -> void:
	var p := w.player; var what := String(a.get("with", "")); p.pos = w.terrain.at(Vector2(38, 48)); p.yaw = 0.3; w.hud.visible = true; if what == "tablet": _tablet().hang(1)
	else: p.deeds.command("overview")
	if what == "remove": p.deeds.command("remove")
	elif Data.BUILDINGS.has(what): p.builder.set_build(what)
	await _blind(14); for q in [Vector2(27, 45), Vector2(47, 45)] if Data.BUILDINGS.has(what) else [Vector2(41, 41) if what == "tablet" else Vector2(31, 33)]:
		_point(w.terrain.at(q)); await _blind(4)
		if Data.BUILDINGS.has(what) and p.builder.drag.x == 9999: p.deeds.press()
	for i in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.out); print("SHOT aloft ", p.builder.cursor); get_tree().quit()
## `--shot carve`: from above, a frame half drawn over the row of smelters. With `--down 1` they are to be taken down, with `--move 1` three of them hang at the pointer,
## with `--rest 1` three were switched off by a friend, with 2 the window of one is open, too.
func _carving() -> void:
	var down: bool = a.has("down"); var moved: bool = a.has("move"); var f := w.feature("moving" if moved else "clear" if down else "tablets"); var p := w.player; p.pos = w.terrain.at(Vector2(38, 48)); p.yaw = 0.0
	if down or moved or a.has("rest"): p.sky.show(true)
	if down: p.deeds.command("remove")
	elif moved: f.take()
	elif not a.has("rest"): f._carve()
	w.hud.visible = true; await _blind(14)
	if a.has("rest"):
		var l := range(3).map(func(i): return Net.sim.fac.at(Vector2i(8 + i * 4, 15)).id); Net.sim.request(1, "rest", [l, true]); for i in l: w.fac.rested[i] = "Tahn"
		w.feature("switches")._key = []; if a.rest != "1": w.hud.open_machine(w.fac.all[l[2]])
		await _blind(10)
	else:
		for q in [Vector2(15, 23), Vector2(41, 41) if moved else Vector2(67, 41)]:
			_point(w.terrain.at(q)); await _blind(4)
			if not f._frame.drawn: f.press()
		if moved: f.release(); _point(w.terrain.at(Vector2(30, 52))); await _blind(12)
	for i in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.out); print("SHOT carve ", w.feature("moving")._red if moved else f._frame.words.text if not a.has("rest") else ""); get_tree().quit()
## Three tablets in the list, with their pictures made at once, as staged pages are not stepped, one of them in the hands of a friend who is there for the host, too, or the next word from it takes the name away. The first of them the row of smelters `Stage.base` builds.
func _tablet() -> Feature:
	var f := w.feature("tablets"); var i := 0; f.heads = []; var friend := Sim.P.new(); friend.peer = 2; friend.name = "Tahn"; friend.pos = w.terrain.at(Vector2(0, 60)); Net.sim.players[2] = friend
	for q in [["Smelters in a row", "Ilyra", Rect2i(8, 12, 25, 8), true, 0], ["Three crafters", "Tahn", Rect2i(12, 4, 15, 4), false, 0], ["Refinery with its ports and a canning line", "Ilyra", Rect2i(-27, -27, 16, 23), true, 2]]:
		i += 1; var slab := Pattern.take(Net.sim.fac, q[2]); slab.name = q[0]; f.Plan.picture(slab); f.bodies[i] = slab; f.heads.append([i, q[0], q[1], slab.size.x, slab.size.y, slab.rows.size(), q[3], q[4], q[1] != "Tahn"])
	return f
## `--shot sold`: somebody on your shoulder, in the air, in a stream, and you on theirs, all through the real rules. `--who 3,8` dresses the two,
## `--only carry,throw,bar,float,burrow` takes just those.
## `--shot flows`: streams with a side that is first from above and near, and what is said of the one you look at.
func _flows() -> void:
	var p := w.player; cam = p.cam; w.hud.visible = false; p.control = false; var c := (_flat(Net.sim) / Data.TILE).floor() * Data.TILE + Vector2.ONE; var only := String(a.get("only", "")).split(",", false); var at := func(x: float, y: float, up: float) -> Vector3: return w.terrain.at(c + Vector2(x, y)) + Vector3.UP * up
	p.pos = at.call(-8.0, 5.0, 0.0); get_viewport().disable_3d = true; while t < float(a.get("after", 12.0)): await get_tree().process_frame
	for q: Array in [["over", at.call(-2.0, 13.0, 9.0), at.call(-2.0, 0.0, 0.0)], ["near", at.call(-3.0, 4.5, 2.6), at.call(-3.5, -1.0, 0.3)], ["look", at.call(-5.0, 3.0, 0.0), at.call(-5.0, 0.0, 0.3)]]:
		if only.size() and not q[0] in only: continue
		var eyes: bool = q[0] == "look"; p.camera_owned = eyes; p.view.first_person = eyes; p.control = eyes; w.hud.visible = eyes; cam.fov = 45
		if eyes:
			p.pos = q[1]; p.vel = Vector3.ZERO; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.5; var t0 := t
			while t - t0 < 2.5: await get_tree().process_frame
		else: cam.look_at_from_position(q[1], q[2])
		get_viewport().disable_3d = false; for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT %s %s" % [q[0], p.target.get("text", "")])
	get_tree().quit()
## `--shot reach`: the ring of whatever has a reach, in the hand and where it stands. Name -> [what is in the hand, the tile looked at, the eye from there, "" or the building looked at]. --only eye,balm
const REACH_FARM := Vector2i(-50, -20)
const REACHES := {eye = ["turret", Vector2i(34, 6), Vector3(-16, 20, 30)], low = ["turret", Vector2i(34, 6), Vector3(0, 2.2, 10)], balm = ["repair", Vector2i(16, 11), Vector3(4, 34, 34)], grove = ["grove", Vector2i(6, 10), Vector3(4, 34, 34)], hive = ["hive", Vector2i(-46, -8), Vector3(4, 26, 26)],
	potter = ["", Vector2i(17, 25), Vector3(0, 1.7, 7.0)], stands = ["", Vector2i(42, 1), Vector3(-1.0, 1.7, 4.5)], bow = ["harpoon", Vector2i(30, 10), Vector3(0, 55, 45)]}
func _reach() -> void:
	var p := w.player; cam = p.cam; cam.fov = 60; w.hud.visible = o_hud(); var only := String(a.get("only", "")).split(",", false); p.camera_owned = false; p.control = true; var wait := func(sec: float) -> void: var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.35; await get_tree().process_frame
	get_viewport().disable_3d = true; p.pos = w.terrain.at(Vector2(20, 60)); await wait.call(float(a.get("after", 6.0)))
	for k: String in REACHES:
		if only.size() and not k in only: continue
		var q: Array = REACHES[k]; var c := w.terrain.at((Vector2(q[1]) + Vector2.ONE * 0.5) * Data.TILE); p.builder.set_build(""); p.pos = w.terrain.at(Vector2(c.x, c.z) + Vector2(q[2].x, q[2].z).limit_length(20.0)); p.builder.set_build(q[0])
		get_viewport().disable_3d = false; var till := t + 2.5; while t < till: cam.look_at_from_position(c + q[2], c + Vector3.UP * (0.0 if q[0] else 1.0)); RenderingServer.render_loop_enabled = t > till - 0.35; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % k); print("SHOT %s %s %s" % [k, p.builder.why, p.target.get("text", "")]); get_viewport().disable_3d = true
	get_tree().quit()
## `--shot dive`: a stream is drawn across two others and a machine, not let go of yet. `--row 60` draws it elsewhere
func _dive() -> void:
	var p := w.player; cam = p.cam; cam.fov = 58; w.hud.visible = o_hud(); p.camera_owned = false; p.control = true; var y := int(a.get("row", 36)); var at := func(x: int) -> Vector3: return w.terrain.at((Vector2(x, y) + Vector2.ONE * 0.5) * Data.TILE)
	get_viewport().disable_3d = true; while t < float(a.get("after", 4.0)): await get_tree().process_frame
	p.pos = at.call(19) + Vector3(0, 0, 12); p.builder.set_build("belt2"); var from: Vector3 = at.call(27) + Vector3(-19, 15, 15); var step := func(x: int, n: int) -> void: for i in n: cam.look_at_from_position(from, at.call(x)); await get_tree().process_frame
	await step.call(10, 4); p.deeds.press(); await step.call(27, 4); get_viewport().disable_3d = false; await step.call(27, 12)
	p.builder.cursor = at.call(27); await RenderingServer.frame_post_draw; print("SHOT dive %s %s %s" % [p.builder.path, p.builder.under, p.builder.why]); get_viewport().get_texture().get_image().save_png(String(a.out)); get_tree().quit()
## `--shot readout`: the card about each machine of a small base as one looks at it, then with too little power, then by the pointer from above.
func _readout() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := Vector2i((_flat(s) / Data.TILE).floor()); var only := String(a.get("only", "")).split(",", false); w.hud.visible = true
	var mid := func(k: String) -> Vector2: var tile: Vector2i = c + Stage.READOUT[k][1]; return (Vector2(tile) + Vector2.ONE * (Data.BUILDINGS[Stage.READOUT[k][0]].size * 0.5)) * Data.TILE
	var wait := func(sec: float) -> void:   # nobody looks until the last moment
		var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.35; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n); print("SHOT %s %s" % [n, p.target.get("text", "")])
	p.pos = w.terrain.at((Vector2(c) + Vector2(0, 16)) * Data.TILE); get_viewport().disable_3d = true; await wait.call(float(a.get("after", 20.0)))
	for k: String in ["smelter", "hall", "pump", "chest", "bush", "eye", "short", "above"]:
		if only.size() and not k in only: continue
		var at: String = "smelter" if k in ["short", "above"] else k
		if k == "short":
			var bush := s.fac.at(c + Stage.READOUT.bush[1]); bush.inv = {}; s.fac.nat.set_mstate(bush.id, PackedFloat32Array([0, 0, 0, 0, 0])); for i in 14: Stage.put(s, "harpoon", c + Vector2i(-10 + i * 2, -10))
		var m: Vector2 = mid.call(at); var half: float = Data.BUILDINGS[Stage.READOUT[at][0]].size * Data.TILE * 0.5
		p.camera_owned = true; p.view.first_person = true; p.control = true; p.pos = w.terrain.at(m + Vector2(0, half + 3.0)); p.vel = Vector3.ZERO; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.3 if half > 1.5 else -0.45
		if k == "above": p.overview = true; p.pitch = -1.0
		get_viewport().disable_3d = false; await wait.call(2.5)
		if k == "above": get_viewport().warp_mouse(p.cam.unproject_position(w.terrain.at(m) + Vector3.UP)); await wait.call(1.5)   # the pointer on the machine
		await snap.call(k); get_viewport().disable_3d = true
	get_tree().quit()
