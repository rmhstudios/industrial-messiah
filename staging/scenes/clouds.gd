extends "res://staging/scene.gd"
## Above and below the garden: the islands of Jacob's ladder and the caverns.

static func serves() -> Dictionary:
	return {
		"caverns": {play = "_caverns", played = true},
		"clouds": {play = "_clouds_shot", played = true},
	}

## `--shot smite`: the jawbone through the real rules: a swing that meets a friend and a raider with a wall behind him, the same through your own
## eyes, one that is turned, and one that meets you. `--only swing,eyes,parry,fly` takes just those.
func _caverns() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var only := String(a.get("only", "")).split(",", false); var out := String(a.out).trim_suffix(".png")
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT caverns ", n)
	var rest := func(sec: float) -> void: var e := t + sec; while t < e: await get_tree().process_frame
	var frames_ := func(k: int) -> void: for i in k: await get_tree().process_frame
	var l := Stage.caverns(s); var b: Factory.B = l[0]; var foot := Data.across(b.center()); p.control = true; s.gear["*"] = []
	for q: Factory.B in s.fac.all.values(): if not w.fac.all.has(q.id): w.placed([q.id, q.type, q.pos, q.rot, q.hp, q.recipe, ""], false)
	w.feature("caverns").hello({dug = w.terrain.nat.dug()})
	var look := func(from: Vector2, to: Vector2, up := 1.7, high := 1.4) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = 65; cam.look_at_from_position(w.terrain.at(from) + Vector3.UP * up, w.terrain.at(to) + Vector3.UP * high)
	w.hud.visible = false
	if "dig" in only: b.recipe = "24"; p.hop(w.terrain.at(b.center() + Vector2(0, 2.6))); p.weapon = 2; p.camera_owned = true; p.view.first_person = false; p.yaw = 0.0; p.pitch = -0.2; w.hud.visible = true; await rest.call(2.0); await snap.call("dig"); b.recipe = Caverns.OPEN; w.hud.open("map"); await frames_.call(8); await snap.call("map"); w.hud.close(); p.hop(w.terrain.at(foot + Vector2(0, 1.6))); await frames_.call(12); w.hud.open("map"); await frames_.call(8); await snap.call("map_below"); w.hud.close()
	if only.is_empty() or "mouth" in only: p.hop(w.terrain.at(b.center() + Vector2(3.4, 2.6))); look.call(b.center() + Vector2(5, 8), b.center(), 3.0, 1.2); await rest.call(1.5); await snap.call("mouth")
	var h: Vector3 = l[1]; var mid := Vector2(h.x, h.z); p.hop(w.terrain.at(foot + Vector2(0, 1.2)))
	if only.is_empty() or "hall" in only: p.hop(w.terrain.at(mid)); look.call(mid + Vector2(-h.y * 0.6, h.y * 0.4), mid + Vector2(3, -2), 2.4); await rest.call(1.5); await snap.call("hall")
	if only.is_empty() or "ladder" in only: p.hop(w.terrain.at(foot + Vector2(1.2, 1.6))); look.call(foot + Vector2(2.0, 4.6), foot, 2.0, 1.6); await rest.call(1.5); await snap.call("ladder")
	if only.is_empty() or "way" in only: p.hop(w.terrain.at(l[2])); look.call(l[2], l[3], 1.7); await rest.call(1.5); await snap.call("way")
	if only.is_empty() or "eyes" in only: p.hop(w.terrain.at(mid)); p.weapon = int(a.get("hand", "2")); p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; w.hud.visible = true; p.yaw = 0.6; await rest.call(3.0); await snap.call("eyes")
	p.hop(w.terrain.at(mid)); await rest.call(0.3)
	if only.is_empty() or "seam" in only: for v in w.terrain.ores: if Data.below(v.pos.x) and w.terrain.nat.reached(Factory.tile(Vector3(v.pos.x, 0, v.pos.y))): look.call(v.pos + Vector2(4, 6), v.pos, 2.2, 0.6); w.hud.visible = false; await rest.call(1.0); await snap.call("seam_" + v.item)
	if only.is_empty() or "over" in only: w.hud.visible = true; p.overview = true; await rest.call(2.5); await snap.call("over")
	set_script_done()
## `--shot clouds`: the islands Jacob's ladder leads to. `--only far,eyes,edge,neck,drift,map,evening,night,foot,tall,head,works,bolt,garden` takes just those.
func _clouds_shot() -> void:
	var p := w.player; cam = p.cam; var only := String(a.get("only", "")).split(",", false); var out := String(a.out).trim_suffix(".png"); var D := Data.CLOUD
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT clouds ", n)
	var clock := func(c: float) -> void: Net.sim.clock = c; w.st.clock = c; w.sky.clock = c; w.sky._last = -1.0
	var rest := func(sec: float) -> void: var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.25; await get_tree().process_frame
	var m := Vector2(D.aside * Data.TILE, 0); const MID := 31.0   # the largest island lies about the middle of the square
	var drifts := []; for o in w.terrain.ores: if Data.above(o.pos.x): drifts.append(o.pos)
	drifts.sort_custom(func(x, y): return x.distance_to(m) < y.distance_to(m))
	var far: Vector2 = drifts[-1]; var drift: Vector2 = drifts[0]
	var at := func(v: Vector2, rise := 0.0) -> Vector3: return Vector3(v.x, D.floor + rise, v.y)
	var stand := func(v: Vector2) -> void: p.hop(w.terrain.at(v))
	var look := func(eye: Vector3, to: Vector3, fov := 65.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(eye, to)
	p.control = false; p.puppet = true; w.hud.visible = false
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	var far_shot := func() -> void:
		var d := (m - far).normalized(); var v := far - d * 3.0; stand.call(v + d * 3.0); p.body_yaw = atan2(-d.x, -d.y)
		look.call(at.call(v - d * 4.0, 5.0), at.call(m, -6.0))
	clock.call(float(a.get("clock", "0.45")))
	var s: Sim = Net.sim; s.techs.ladder = true; var b: Factory.B = null; for i in 1500: if b == null: var q := Vector2i(8, 8) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); if s.fac.can_place("jacob", q) == "": b = s.fac.add("jacob", q, 1); s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0)
	var put := func(type: String, q: Vector2i, rot := 0) -> Factory.B:
		if s.fac.can_place(type, q) != "": return null
		var n := s.fac.add(type, q, rot); s.emit.call("badd", [n.id, n.type, n.pos, n.rot, n.hp, "", ""], 0); return n
	var dt := Factory.tile(Vector3(drift.x, 0, drift.y)) - Vector2i.ONE; put.call("pot", dt); for i in 6: put.call("belt2", dt + Vector2i(2 + i, 0))
	var rods := []; for i in 3: var r: Factory.B = put.call("rod", dt + Vector2i(i * 2 - 1, -4 - i % 2)); if r: rods.append(r)
	put.call("turbine", dt + Vector2i(-4, -1)); put.call("smelter", dt + Vector2i(3, 3)); await rest.call(1.0)
	var foot := w.terrain.at(b.center()); var front := Vector3(0, 0, 1); var up := Data.skyward(b.center())
	if want.call("foot"): p.hop(foot + front * 5.0 + Vector3(1.5, 0, 0)); p.body_yaw = 0.0; look.call(foot + front * 11.0 + Vector3(-5.0, 2.4, 0), foot + Vector3.UP * 5.0); await rest.call(2.0); await snap.call("foot")
	if want.call("tall"): p.hop(foot + front * 5.0); look.call(foot + front * 40.0 + Vector3(-26.0, 9.0, 0), foot + Vector3.UP * 27.0); await rest.call(2.0); await snap.call("tall")
	if want.call("garden"): p.hop(foot + front * 5.0); w.hud.visible = true; w.hud.open("map"); await rest.call(0.6); await snap.call("garden"); w.hud.close(); w.hud.visible = false
	if want.call("head"): var h := w.terrain.at(up); p.hop(h + front * 3.0 + Vector3(1.4, 0, 0)); p.body_yaw = PI; look.call(h + front * 7.5 + Vector3(-3.5, 2.6, 0), h + Vector3.UP * 1.2); await rest.call(1.5); await snap.call("head")
	for q in ["works", "bolt"]: if want.call(q):
		stand.call(drift + Vector2(3.0, 5.0)); p.body_yaw = 0.3; look.call(at.call(drift + Vector2(7.0, 13.0), 5.0), at.call(drift + Vector2(0, -4.0), 2.0)); await rest.call(1.5)
		if q == "bolt": for r in rods: w.on_message("bolt", [r.id])
		await rest.call(0.18 if q == "bolt" else 0.3); await snap.call(q)
	if want.call("far"): far_shot.call(); await rest.call(2.0); await snap.call("far")
	if want.call("edge"):
		var d := (far - m).normalized(); var v := m + d * (MID - 5.0); stand.call(v); look.call(at.call(v - d * 1.0, 4.5), at.call(v + d * 14.0, -12.0)); await rest.call(1.5); await snap.call("edge")
	if want.call("neck"):
		var d := ((drifts[1] as Vector2) - m).normalized(); var v := m + d * (MID - 3.0); stand.call(v); look.call(at.call(v - d * 7.0 + d.orthogonal() * 5.0, 5.0), at.call(v + d * 12.0, -5.0)); await rest.call(1.5); await snap.call("neck")
	if want.call("drift"):
		stand.call(drift + Vector2(1.5, 1.0)); p.body_yaw = 0.8; look.call(at.call(drift + Vector2(4.5, 6.0), 3.0), at.call(drift, -0.2), 60.0); await rest.call(1.5); await snap.call("drift")
	if want.call("eyes"):
		stand.call(m + Vector2(0, 8)); var d := (far - m).normalized(); p.yaw = atan2(-d.x, -d.y); p.pitch = -0.08; p.puppet = false; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; w.hud.visible = true; await rest.call(2.5); await snap.call("eyes"); w.hud.visible = false; p.puppet = true
	if want.call("map"): stand.call(m); w.hud.visible = true; w.hud.open("map"); await rest.call(0.6); await snap.call("map"); w.hud.close(); w.hud.visible = false
	for q in [["evening", 0.725], ["night", 0.93]]:
		if want.call(q[0]): clock.call(q[1]); far_shot.call(); await rest.call(2.0); await snap.call(q[0])
	set_script_done()
