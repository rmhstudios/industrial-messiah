extends "res://staging/scene.gd"
## The ground and what grows on it: the empty desert, trees and rivers, the seasons, the ice.

static func serves() -> Dictionary:
	return {
		"desert": {play = "_desert", played = true},
		"ice": {play = "_ice", played = true},
		"grove": {play = "_grove", played = true},
		"river": {play = "_grove", played = true},
		"seasons": {play = "_seasons", played = true},
	}

## `--shot desert` goes round the empty desert and takes one picture per row: name, clock, where, eye height, steps back from it, degrees turned, look up or down, lens, storm.
## Prints the graphics time of each. `--only feet,mesa` takes just those.
const DESERT := [["feet", 0.36, "deep", 1.7, 0.0, 200.0, -0.62, 60, 0.0], ["mid", 0.33, "deep", 1.7, 20.0, 200.0, -0.10, 60, 0.0], ["far", 0.40, "deep", 14.0, 60.0, 20.0, -0.06, 55, 0.0], ["noon", 0.47, "deep", 40.0, 120.0, 300.0, -0.16, 60, 0.0], ["spice", 0.34, "spice", 2.2, 74.0, 160.0, -0.10, 60, 0.0], ["spicefeet", 0.34, "spice", 1.7, 0.0, 160.0, -0.5, 60, 0.0], ["spicehigh", 0.42, "spice", 60.0, 150.0, 160.0, -0.38, 60, 0.0], ["mesa", 0.36, "mesa", 1.7, 34.0, 0.0, 0.08, 65, 0.0], ["foot", 0.36, "mesa", 1.7, 9.0, 0.0, -0.12, 65, 0.0], ["mesafar", 0.37, "mesa", 6.0, 210.0, 0.0, 0.02, 40, 0.0], ["ribs", 0.31, "ribs", 1.7, 11.0, 60.0, -0.05, 60, 0.0], ["pan", 0.35, "pan", 1.7, 16.0, 200.0, -0.16, 60, 0.0], ["crest", 0.31, "crest", 1.7, 26.0, 300.0, 0.06, 60, 0.25], ["evening", 0.725, "deep", 1.9, 40.0, 95.0, -0.03, 60, 0.0], ["storm", 0.45, "deep", 1.7, 20.0, 200.0, -0.04, 60, 0.75]]
func _desert() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for q in DESERT:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		var o: Vector2 = w.terrain.deeps[0]; var f := Vector2.from_angle(deg_to_rad(q[5])); if q[2] == "spice": o = Data.erg_center(0)
		if q[2] in ["ribs", "pan", "crest"]: o = _spot(q[2])
		if q[2] == "mesa": var m := _mesa(); o = Vector2(m.x, m.y); f = f.rotated(m.z)
		var e := w.terrain.at(o - f * q[4]) + Vector3.UP * float(q[3]); Net.sim.clock = q[1]; w.st.clock = q[1]; w.sky.clock = q[1]; Net.sim.storm = q[8]; w.st.storm = q[8]; w.sky.storm = q[8]; p.pos = w.terrain.at(o - f * (float(q[4]) + 6.0)); w.tv.update(e, 0.0); w.sky._last = -1.0; cam.fov = q[7]; cam.look_at_from_position(e, e + Vector3(f.x, tan(q[6]), f.y)); var best := 1e9
		for i in int(a.get("frames", 12)): Net.sim.storm = q[8]; w.st.storm = q[8]; w.sky.storm = q[8]; await RenderingServer.frame_post_draw; if i > 3: best = minf(best, RenderingServer.viewport_get_measured_render_time_gpu(vp))
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT %s gpu %.1f ms" % [q[0], best])
	get_tree().quit()
## Where one of the things that lie about is: the nearest bones, a bush, or a crest that sand blows off.
func _spot(k: String) -> Vector2:
	var best := Vector2(300, 0); var near := 1e9
	for l in w.tv.lying:
		if l[3] != {ribs = 2, pan = 1, crest = 3}[k]: continue
		for i in l[1]: var p: Vector3 = l[4] + l[0].get_instance_transform(i).origin; var r: float = absf(p.length() - 330.0) + (0.0 if k != "pan" or w.terrain.normal(p.x, p.z).y > 0.995 and not w.terrain.is_rock(p.x + 9, p.z) and not w.terrain.is_rock(p.x - 9, p.z) and not w.terrain.is_rock(p.x, p.z + 9) and not w.terrain.is_rock(p.x, p.z - 9) else 1000.0); if r < near: near = r; best = Vector2(p.x, p.z)
	return best
## The nearest tall cliff that faces open sand. x, y: its foot, z: the way into it.
func _mesa() -> Vector3:
	var best := Vector3(0, 300, 0); var top := 0.0
	for i in 72:
		var f := Vector2.from_angle(i * TAU / 72.0)
		for d in range(230, 640, 4):
			var c := f * float(d); if not w.terrain.is_rock(c.x, c.y): continue
			var free := true; for k in range(8, 240, 8): var b := c - f * float(k); free = free and not w.terrain.is_rock(b.x, b.y) or d - k < 170
			var u := c + f * 34.0; var h := w.terrain.height(u.x, u.y) - w.terrain.height(c.x, c.y); if free and h > top: top = h; best = Vector3(c.x, c.y, f.angle())
			break
	return best
## A tree through the seconds, struck once, and someone running below it. Or the river, picture by picture. --frames N --every N --seconds before the first one.
func _grove() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var s := Net.sim; s.clock = 0.40; w.sky.clock = 0.40; w.sky._last = -1.0; var far := 9999.0; var at := Vector2(68, 48); var g := w.garden; var i := 0
	if a.shot == "river":
		for j in range(-60, 60): for k in range(-60, 60):
			var q := Vector2(j, k) * 12.0; if w.terrain.height(q.x, q.y) > g.level - 1.2 or q.length() > far: continue
			var wet := 0; for m in 8: var e := q + Vector2.from_angle(m * PI / 4.0) * 26.0; wet += int(w.terrain.height(e.x, e.y) < g.level)
			if wet in [2, 3, 4]: far = q.length(); at = q
	p.pos = w.terrain.at(at); w.tv.update(p.pos, 0.0); g.update(p.pos, 0.0, true); var tree := Vector3.INF
	for f in g.trees.values(): for x in f.xf: if x[0] == a.get("tree", "olive") and x[1].origin.distance_to(p.pos) < tree.distance_to(p.pos): tree = x[1].origin
	var v := nat_flow(g, at); var eye := (w.terrain.at(at - v * 20.0) + Vector3.UP * 3.0) if a.shot == "river" else tree + Vector3(6.5, 1.7, 7.5) * float(a.get("near", 1.0)); var to := (Vector3(at.x, g.level, at.y) + Vector3(v.x, 0, v.y) * 16.0) if a.shot == "river" else tree + Vector3.UP * 2.6
	eye.y = maxf(eye.y, maxf(w.terrain.height(eye.x, eye.z), g.level) + 1.7); w.tv.update(eye, 0.0); g.update(eye, 0.0, true); cam.fov = 62.0; cam.look_at_from_position(eye, to); p.pos = tree + Vector3(-4, 0, 1)
	for k in int(float(a.get("seconds", 20)) * 5.0): g.loose.step(0.2, eye.snappedf(8.0), 0.0, PackedVector4Array(), g.nat, 0.6)
	print("LEAVES %d tree %s, %d tremble" % [g.loose.lying(), tree, g.loose.shake(tree, 9.0, 0.1)]); var every := int(a.get("every", 3))
	for k in int(a.get("frames", 36)):
		cam.look_at_from_position(eye, to); if k == 12 and a.shot == "grove": g.shake(tree, 10.0, 1.0)
		await RenderingServer.frame_post_draw
		if k % every == 0: get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % i); i += 1
	print("SHOT grove"); get_tree().quit()
func nat_flow(g: Garden, at: Vector2) -> Vector2:
	var q: Vector2 = g.nat.stream_at(at); return q.normalized() if q.length() > 0.05 else Vector2(0.83, 0.56)
## `--shot seasons`: the same two views, the hub and a shore under rock, in each time of the year. `--only winter,none` takes some, `none` is the
## garden without one, and `night` adds a winter night. `--eye x,y,z,x,y,z` another first view.
func _seasons() -> void:
	var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var g := w.garden; var out := String(a.out).trim_suffix(".png"); var only: PackedStringArray = String(a.get("only", "spring,summer,autumn,winter")).split(",")
	var at := Vector2(68, 48); var best := 1e9
	for j in range(-50, 50): for k in range(-50, 50):
		var q := Vector2(j, k) * 12.0; if q.length() > 600.0 or w.terrain.height(q.x, q.y) > g.level - 1.2: continue
		var wet := 0; var rock := 0; for m in 8: var d := Vector2.from_angle(m * PI / 4.0); wet += int(w.terrain.height(q.x + d.x * 24.0, q.y + d.y * 24.0) < g.level); rock += int(w.terrain.is_rock(q.x + d.x * 45.0, q.y + d.y * 45.0))
		if wet >= 1 and wet <= 4 and q.length() - 90.0 * mini(rock, 3) < best: best = q.length() - 90.0 * mini(rock, 3); at = q
	var stone := Vector2.ZERO; for m in 16: var q := at + Vector2.from_angle(m * PI / 8.0) * 45.0; if w.terrain.is_rock(q.x, q.y): stone = q; break
	var back := (at - stone).normalized() if stone != Vector2.ZERO else Vector2(1, 0); var shore := at + back * 30.0
	var views := [[Vector3(30, 11, 36), Vector3(-4, 3, -4)], [w.terrain.at(shore) + Vector3.UP * 7.0, w.terrain.at(at - back * 14.0) + Vector3.UP * 1.0]]; views[1][0].y = maxf(views[1][0].y, g.level + 6.0)
	if a.has("eye"): var v: PackedStringArray = String(a.eye).split(","); views[0] = [Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5]))]
	var rows := []; for n in only: rows.append([n, 0.40])
	if "night" in only: rows[only.find("night")] = ["night", 0.93]
	for row: Array in rows:
		var n: String = row[0]; var i := ["spring", "summer", "autumn", "winter", "night"].find(n); var year := Vector4.ZERO; if i >= 0: year[mini(i, 3)] = 1.0
		s.clock = row[1]; w.sky.clock = row[1]; w.sky._last = -1.0; w.season_look(year)
		for v in views.size():
			var eye: Vector3 = views[v][0]; var to: Vector3 = views[v][1]; p.pos = w.terrain.at(Vector2(to.x, to.z)) if v == 1 else Vector3(-6, w.terrain.height(-6, 40), 40)
			w.tv.update(eye, 0.0); g.update(eye, 0.0, true); cam.fov = 62.0; cam.look_at_from_position(eye, to); await get_tree().process_frame
			for k in 100: g.loose.step(0.2, eye.snappedf(8.0), 0.0, PackedVector4Array(), g.nat, 0.6)
			RenderingServer.render_loop_enabled = false; var drawn := int(a.get("warm", 12))   # only the last few are drawn, or software Vulkan takes all day
			for k in drawn: RenderingServer.render_loop_enabled = k >= drawn - 4; cam.look_at_from_position(eye, to); await get_tree().process_frame
			@warning_ignore("integer_division")
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [out, n, ["", "_water"][v]]); print("SHOT %s %d %d s" % [n, v, Time.get_ticks_msec() / 1000])
	print("SHOT seasons"); get_tree().quit()
## `--shot ice`: winter on still water, with somebody standing on it. From near, from far with running water behind, half crept in from the banks,
## and the same place in summer. `--only near,far` takes just those, `--eye x,y,z,lx,ly,lz` another place from whoever stands there.
func _ice() -> void:
	done = true; cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var ter := w.terrain; var out := String(a.out).trim_suffix(".png")
	var q := _pond(ter); var at: Vector2 = q[0]; var way: Vector2 = q[1]; var side := way.orthogonal(); var own := String(a.get("eye", "")).split_floats(",")
	p.pos = ter.bed_at(at); p.pos.y = maxf(p.pos.y, ter.level); p.body_yaw = atan2(way.x, way.y) + 0.5; p.yaw = p.body_yaw
	for n: String in ["near", "far", "half", "summer"]:
		if a.has("only") and not n in String(a.only).split(","): continue
		Net.sim.days = Data.SEASONS.days * (1 if n == "summer" else 3); for i in 10: await get_tree().process_frame
		w.feature("seasons").hello(Net.sim.parts.seasons.state()); if n == "half": w.garden.ice(0.45)
		var back := 6.0 if n == "near" else 26.0; var e := Vector2(at.x, at.y) - way * back + side * back * 0.3; var eye := Vector3(e.x, maxf(ter.height(e.x, e.y), ter.level) + (2.6 if n == "near" else 24.0), e.y)
		var to := Vector3(at.x, ter.level + 0.8, at.y) if n == "near" else Vector3(at.x + way.x * 20.0, ter.level, at.y + way.y * 20.0)
		if own.size() == 6: eye = p.pos + Vector3(own[0], own[1], own[2]); to = p.pos + Vector3(own[3], own[4], own[5])
		cam.fov = float(a.get("fov", "55")); cam.look_at_from_position(eye, to); for i in 30: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT ice ", n, " at ", at)
	get_tree().quit()
## A wide still pond near home with running water not far off: [the middle of it, the way to the running water].
func _pond(ter: Terrain) -> Array:
	var best := [Vector2(0, 100), Vector2(0, 1)]; var most := -1e9
	for i in 2500:
		var p := Vector2.from_angle(i * 2.39996) * (60.0 + i * 0.28); if not ter.still(p) or ter.bed_height(p.x, p.y) > ter.level - 0.6: continue
		@warning_ignore("integer_division")
		var v := -p.length() * 0.01; for k in 24: var o: Vector2 = p + Vector2.from_angle(k * TAU / 8.0) * (5.0 + (k / 8) * 6.0); v += float(ter.still(o)) - 2.0 * float(ter.is_rock(o.x, o.y))
		var way := Vector2.ZERO; var most_run := 0
		for k in 16:
			var d := Vector2.from_angle(k * TAU / 16.0); var run := 0
			for j in 8: var o: Vector2 = p + d * (16.0 + j * 4.0); run += int(ter.wet(o.x, o.y) and not ter.still(o)) - 4 * int(ter.is_rock(o.x, o.y))
			if run > most_run: most_run = run; way = d
		v += most_run * 3.0
		if v > most: most = v; best = [p, way if way != Vector2.ZERO else Vector2(0, 1)]
	return best
