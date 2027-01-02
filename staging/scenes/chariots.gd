extends "res://staging/scene.gd"
## The golden track with its chariots, and the scarlet cord.

static func serves() -> Dictionary:
	return {
		"chariots": {play = "_chariots", played = true, staged = "_chariots_stage"},
		"cords": {play = "_cords", played = true, staged = "_cords_stage"},
	}

static func _chariots_stage(s: Sim, o: Dictionary) -> void:
	if "over" in String(o.get("only", "")): Stage.overhead(s, Vector2i(-16, 16))
	elif "hang" in String(o.get("only", "")) or "under" in String(o.get("only", "")): Stage.overhead(s, Vector2i(-16, 16), true)

static func _cords_stage(s: Sim, _o: Dictionary) -> void:
	Stage.cords(s)

## `--shot chariots`: the golden track and what runs on it, a row of pictures: `--only far,bend`. `--eye x,y,z,lx,ly,lz` takes one, in metres
## from the first corner of the track. `--curse shame` lies on everybody.
const FIRE := {
	far = [Vector3(-9, 13, 40), Vector3(22, 0, 10), 55], low = [Vector3(38, 2.2, 10), Vector3(20, 1, 10), 60], bend = [Vector3(3.4, 2.6, 5.4), Vector3(1.4, 0, 1.2), 50], switch = [Vector3(21.5, 3.4, 5.6), Vector3(17, 0, 1), 46], cross = [Vector3(29, 3.6, 27.5), Vector3(33, 0, 23), 48], end = [Vector3(30.2, 1.7, -10), Vector3(33, 0.3, -7), 50], slope = [Vector3(49, 2.4, 3), Vector3(46.5, 0, 15), 55], stop = [Vector3(56, 4.5, 12), Vector3(40, 2, -4), 50], lamp = [Vector3(28.0, 1.9, 27.4), Vector3(25, 1.0, 23.4), 45]}
## The same seen from a car: which chariot, which car, eye and look in its own frame, field of view.
const BESIDE := {
	side = [1, 0, Vector3(7.5, 1.9, -1.5), Vector3(0, 1.2, -1.2), 50], front = [1, 0, Vector3(3.2, 1.5, -8.5), Vector3(0, 1.3, -2), 50], steed = [1, 0, Vector3(3.6, 1.7, -4.4), Vector3(0.2, 1.3, -3), 45], back = [2, 4, Vector3(3.5, 3.6, 7.5), Vector3(0, 1, -6), 60], rider = [0, 0, Vector3(3.4, 2.4, 2.8), Vector3(0, 1.4, -0.6), 50], bench = [0, 1, Vector3(-3.0, 2.0, -2.0), Vector3(0, 1.2, 0), 45], embers = [2, 0, Vector3(5.5, 1.8, -5.0), Vector3(0, 1.2, -1.4), 50], cart = [2, 2, Vector3(4.5, 2.4, 2.5), Vector3(0, 0.8, 0), 45], turn = [0, 1, Vector3(13, 4.5, -2), Vector3(0, 1, -2), 50],
	over = [-1, 0, Vector3(17, -2.5, 8), Vector3(0, -2.2, 1), 55], hang = [-1, 1, Vector3(15, -1.5, -9), Vector3(0, -2.4, -1), 60], under = [-1, 0, Vector3(4.5, -4.4, -7), Vector3(0, -1.0, 1), 70]}   # turn: head and tail change places, in eight moments. over: whoever is in the air, only when it is asked for
func _turning(s: Sim, f, id: int) -> void:
	var q: Array = BESIDE.turn; var x: Transform3D = f._car(id, q[1]); s.fac.rails.turn(id); RenderingServer.render_loop_enabled = false; for i in 200: await get_tree().process_frame; if f._turned: break
	RenderingServer.render_loop_enabled = true; var n := 0; for i in 34:
		cam.fov = q[4]; cam.look_at_from_position(x * q[2], x * q[3]); await get_tree().process_frame; if not i in [0, 2, 4, 6, 10, 16, 24, 33]: continue
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_turn%d.png" % n); n += 1
	print("SHOT chariots turn ", n)
## Through your own eyes, on the way: at the reins, on a bench, and at the reins while head and tail change places.
func _aboard(s: Sim, f, id: int, n: String) -> void:
	var p := w.player; var k: int = 1 if n == "seat" else f.REINS; for q: Sim.P in s.seats.held_by(id): if q.seat == k or n == "seat" and q.seat < f.REINS: s.seats.let_go(q); w.ents.over[q.peer] = []   # any arm on that picture would be your own
	s.seats.hold(s.players[w.my_id], id, k); p.on = id; p.seat = k; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pitch = -0.42; p.yaw = f.seat(id, k).basis.get_euler().y + (0.5 if k == 1 else 0.0); var draw := func(yes: bool) -> void: RenderingServer.render_loop_enabled = yes
	draw.call(false); var saw := 0; s.fac.rails.pull(id, 1.0 if n != "about" else 0.0, 0); for i in 40: await get_tree().process_frame
	if n == "about": s.fac.rails.turn(id); for i in 200: await get_tree().process_frame; if f._turned: break
	draw.call(true); for i in 16:
		await get_tree().process_frame; if n != "about" and i < 8 or n == "about" and i % 2 and w.between.n < 2: continue
		await RenderingServer.frame_post_draw; print("SHOT chariots %s %d drawn %s eye %s" % [n, i, w.between.fresh, cam.global_position]); if n != "about" and i < 14: continue
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s%d.png" % [n, saw]); saw += 1
	p.camera_owned = false
func _chariots() -> void:
	cam = w.player.cam; w.player.camera_owned = false; w.player.control = false; w.hud.visible = o_hud(); var s := Net.sim; var c: Part = s.parts.chariots; var f := w.feature("chariots"); var p := w.player; var o := Vector2(Stage.LOOP) * 2.0; p.pos = w.terrain.at(o + Vector2(20, 5))
	var g := func(v: Vector3) -> Vector3: var at := o + Vector2(v.x, v.z); return Vector3(at.x, w.terrain.height(at.x, at.y) + v.y, at.y)
	for i in 2: var q := s.join(2 + i, ["Benjamin", "Ruth"][i]); q.guise = Look.any(5 + i); w.looks[2 + i] = q.guise; s.seats.hold(q, c.list[0].id, [8, 0][i]); q.anim = [Figures.RIDE, Figures.SIT][i]
	if c.list.size() > 3: for i in 2: s.seats.hold(s.players[2 + i], c.list[i - 2].id, i); s.players[2 + i].anim = Figures.SIT
	if a.has("curse"): s.parts.fruit.curses[a.curse] = 600.0; s.mods_changed()
	if a.has("open"): f.at = c.list[1].id if not a.has("tab") else c.stops.keys()[0]; w.hud.open("chariots")
	RenderingServer.render_loop_enabled = false; for i in 90: await get_tree().process_frame   # nobody looks yet
	RenderingServer.render_loop_enabled = true; var own := String(a.get("eye", "")).split_floats(","); var names: Array = ["eye"] if own.size() == 6 else FIRE.keys() + BESIDE.keys() + ["reins", "seat", "about"]; var up := 0
	for n: String in names:
		if n not in String(a.get("only", n if n not in ["over", "hang", "under"] else "")).split(","): continue
		if n == "rider" or n == "bench": s.parts.chariots.request(s.players[2], "chariot_pull", [c.list[0].id, 1.0, 0])
		if n == "turn": await _turning(s, f, c.list[0].id); continue
		if n in ["reins", "seat", "about"]: await _aboard(s, f, c.list[0].id, n); continue
		var many := int(a.get("frames", "14")); if n in ["over", "hang"] or n == "under" and up == 0: up = await _over(c, f, n != "over"); many = 4
		for i in many:
			RenderingServer.render_loop_enabled = i >= many - 4   # what is drawn before nobody looks at
			if own.size() == 6: cam.fov = 50; cam.look_at_from_position(g.call(Vector3(own[0], own[1], own[2])), g.call(Vector3(own[3], own[4], own[5])))
			elif FIRE.has(n): cam.fov = FIRE[n][2]; cam.look_at_from_position(g.call(FIRE[n][0]), g.call(FIRE[n][1]))
			else: var q: Array = BESIDE[n]; var x: Transform3D = f._car(c.list[q[0]].id if q[0] >= 0 else up, q[1]); cam.fov = q[4]; cam.look_at_from_position(x * q[2], x * q[3])
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n); print("SHOT chariots ", n, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
## Waits until one of the last two passes over the other, or has been hanging for a while (`still`). Which one.
func _over(c: Part, f: Feature, still: bool) -> int:
	var two: Array = c.list.slice(-2).map(func(q): return q.id); var r := Net.sim.fac.rails; w.player.pos = w.terrain.at(Vector2(f._car(two[0], 0).origin.x, f._car(two[0], 0).origin.z + 24)); RenderingServer.render_loop_enabled = false; var saw := 0
	for i in 1800:
		await get_tree().process_frame; for k in 2: if r.height(two[k], 0) > 5.4:
			var x: Transform3D = f._car(two[k], 0); var far: float = Vector2(x.origin.x - f._car(two[1 - k], 0).origin.x, x.origin.z - f._car(two[1 - k], 0).origin.z).length(); if far < 2.0 and not still or saw > 20: return two[k]
			RenderingServer.render_loop_enabled = still or far < 12.0; saw += int(still); cam.fov = BESIDE.over[4]; cam.look_at_from_position(x * BESIDE.over[2], x * BESIDE.over[3])   # the whirl only turns while somebody looks
	return two[0]
## The window of the chariots: 0 a chariot with many orders and a fault, 1 one that gets its first, 2 a stop, 3 before there is any, 4 a stop when there can be
## no more of them, 5 a full one with nowhere to unload, 6 choosing whose orders to copy and 7 sharing them, both with as many of long names as there can be. Its id.
func _staged(how: int) -> int:
	var c: Part = Net.sim.parts.chariots; var f := w.feature("chariots"); var ids: Array = c.stops.keys(); var q: Dictionary = c.list[2]; c.stops[ids[0]].name = "Abel-beth-maachah II"
	q.name = "Kibroth-hattaavah II"; q.orders = [] if how == 1 else range(6).map(func(i): return [ids[i % 2], i % 3, 45]); q.at = 1 if how != 1 else 0; q.say = "Bitten, 58 s left"; f.state(c.state() if how != 3 else {}); f.at = ids[0] if how in [2, 4] else q.id; f._adding = how == 1
	if how >= 4: f._asked = 1 << 40   # what the host says of them would put it right again
	if how == 4: for i in Data.CHARIOT.max - f.list.size(): f.list[-9 - i] = {name = Data.CHARIOT_NAMES[-1 - i], load = {}, orders = [], at = 0, with = 0, say = ""}
	if how >= 6: for i in Data.CHARIOT.max - f.list.size(): f.list[-9 - i] = {name = "Kibroth-hattaavah %d" % (i + 3), load = {}, orders = q.orders.duplicate(true), at = 0, with = 0, say = ""}
	if how == 7: for k: int in [q.id, -9, -10, -11]: f.list[k].with = 1
	f._copying = how == 6; f._reveal = f._copying
	if how == 5: f.list[q.id].merge({say = "", load = {plate = Data.CHARIOT.cart * Data.CHARIOT.carts}}, true); for k: int in f.stops: f.stops[k][1] = 0
	return q.id
## The scarlet cord: a post, the cords over the works, the ghost of a new one, somebody who rides, and the ride through their eyes. --only post,ghost,ride,eyes,far
func _cords() -> void:
	var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); cam = p.cam; cam.fov = 55; var f := w.feature("cords"); var only := String(a.get("only", "")).split(",", false); var l: Array = Stage.CORDS; var at := func(tile: Vector2i, up := 0.0) -> Vector3: return w.terrain.at(Vector2(tile) * 2.0 + Vector2.ONE) + Vector3.UP * up
	p.pos = at.call(l[0]); get_viewport().disable_3d = true; while t < float(a.get("after", 6.0)): await get_tree().process_frame
	for q: Array in [["post", l[1], Vector3(3.6, 1.9, 5.2), Vector3(0, 2.5, 0)], ["ghost", l[3], Vector3(3.0, 2.6, 13.0), Vector3(8.0, 0.0, 1.0)], ["ride", l[0], Vector3(9, 2.0, 7.5), Vector3(13, 2.4, 0)], ["eyes", l[0], Vector3.ZERO, Vector3.ZERO], ["far", l[1], Vector3(-30, 16, 60), Vector3(10, 0, 0)]]:
		if only.size() and not q[0] in only: continue
		get_viewport().disable_3d = true; p.builder.build = ""; if p.bound: f.let_go(false)
		p.pos = at.call(q[1]) + Vector3(-3, 0, 3)
		if q[0] == "ghost": p.pos = at.call(l[3]) + Vector3(3.6, 0, 9.0); p.yaw = -0.4; p.control = true; p.builder.set_build("cord")   # what is wished for stands where the camera looks
		if q[0] in ["ride", "eyes"]:
			var x: Vector3 = at.call(l[0]); var y: Vector3 = at.call(l[1]); p.view.first_person = q[0] == "eyes"; p.camera_owned = p.view.first_person; p.pos = x.lerp(y, 0.12); p.yaw = atan2(-(y - x).x, -(y - x).z); p.body_yaw = p.yaw; p.pitch = float(a.get("pitch", 0.05)); p.vel = Vector3.ZERO; p.control = true; f._fresh(); f.hold(Cords.key(l[0], l[1]), 0.12 if l[0] < l[1] else 0.88); p.control = false; var t0 := t
			while t - t0 < 0.9: await get_tree().process_frame
		if not p.camera_owned: var c: Vector3 = at.call(q[1]); cam.look_at_from_position(c + q[2], c + q[3])
		get_viewport().disable_3d = false; for i in 6: await get_tree().process_frame; if not p.camera_owned and q[0] == "ride": var c := p.pos; cam.look_at_from_position(c + Vector3(3.6, 1.2, 4.6), c + Vector3(1.0, 1.6, 0))
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT %s %s" % [q[0], p.pos])
	get_tree().quit()
