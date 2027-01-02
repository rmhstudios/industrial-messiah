extends "res://staging/scene.gd"
## People and their likeness: the pilgrims, eight at work, your own eyes, the dye and the mirror.

static func serves() -> Dictionary:
	var l := {}
	for n: String in CROWD:
		l[n] = {play = "_crowd", played = true, staged = "_crowd_stage"}
	l["eyes"] = {play = "_eyes", played = true}
	l["dye"] = {play = "_dye", played = true, staged = "_dye_stage"}
	l["people"] = {play = "_people", played = true}
	l["mirror"] = {play = "_mirror", waits = 40}
	return l

static func _crowd_stage(s: Sim, o: Dictionary) -> void:
	var n: String = o.shot
	if n == "baskets": for q in [["shack", Vector2i(-8, 34)], ["silo", Vector2i(-14, 36)]]: Stage.put(s, q[0], q[1])
	Stage.shrines(s, int(o.get("shrines", "3" if n == "vesper" else "24" if n == "follow_far" else "9")), Vector2i(0, 48))

static func _dye_stage(s: Sim, _o: Dictionary) -> void:
	s.fac.add("windtrap", LILY, 0)

func _mirror() -> void:
	if a.has("saint"): Settings.profile.look = Look.to_text(Look.saint(int(a.saint))); w.ents.dress(w.my_id)
	if a.has("clock"): Net.sim.clock = float(a.clock); w.st.clock = Net.sim.clock; w.sky.clock = Net.sim.clock
	var pl := w.player; pl.pos = w.terrain.at(Vector2(12, 178)); pl.body_yaw = float(a.get("yaw", "2.4")); pl.control = false; w.hud.open("likeness"); w.hud.cur.glass.go(int(a.get("tab", "0"))); pl.view.glass_blend = 1.0

## `--shot follow` and the like: the pilgrims behind somebody who kneels, from 3 m and from 60 m, at dusk round their shrines, on the way to a store, and the wave of a
## movement through all of them in eight moments. `follow_deck`: they wait below a giant, whoever they follow is on its deck. `follow_dark`: they stand still in the thick darkness, and that one goes on. `--act kneel|dead|float|run|sneak` another movement, `--eye x,y,z,lx,ly,lz` another place, from whoever they follow and as that one looks.
const CROWD := ["follow", "follow_far", "follow_deck", "follow_dark", "vesper", "baskets", "wave", "idle"]
func _crowd() -> void:
	cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var s := Net.sim; var f := w.feature("multitude"); var m: Part = s.parts.multitude; var out := String(a.out).trim_suffix(".png"); var c: NativeCrowd = f.crowd
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + n + ".png"); print("SHOT %s%s, %d of them, %d draws, gpu %.1f ms" % [a.shot, n, c.count(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); m._gather(); var o: Vector2 = m.shrines[0]; for q in m.shrines: if q.distance_to(Vector2(0, 96)) < o.distance_to(Vector2(0, 96)): o = q
	p.pos = w.terrain.at(o + Vector2(7, 9)); p.yaw = -0.6; p.body_yaw = p.yaw; var own := String(a.get("eye", "")).split_floats(",")
	var look := func(eye: Vector3, to: Vector3, fov: float) -> void:
		if own.size() == 6: eye = Vector3(own[0], own[1], own[2]); to = Vector3(own[3], own[4], own[5])
		var x := Transform3D(Basis(Vector3.UP, p.body_yaw), p.pos); var e := x * eye; e.y = maxf(e.y, w.terrain.height(e.x, e.z) + 0.4); cam.fov = float(a.get("fov", str(fov))); cam.look_at_from_position(e, x * to)
	var hold := func(eye: Vector3, to: Vector3, fov: float, n: int) -> void:   # every frame: `Between` moves the camera, too
		for i in n: look.call(eye, to, fov); await get_tree().process_frame
	if a.shot in ["vesper", "idle"]:
		p.pos = w.terrain.at(o + Vector2(14, 16)); p.body_yaw = atan2(p.pos.x - o.x, p.pos.z - o.y); RenderingServer.render_loop_enabled = false; for i in 900: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; look.call(Vector3(0, 2.0, 0), Vector3(0, 0.6, -14), 55.0); for i in 14: await get_tree().process_frame
		if a.has("census"): print("SHOT %d in full, %d plain, %d shadows" % range(3).map(c.used)); await _census(); return
		await snap.call(""); var q := Vector3(o.x, w.terrain.height(o.x, o.y), o.y); var best := 0.0   # the group that sings, or the shrine, from between two of them
		for e in c.choirs(): if e.w > best: best = e.w; q = Vector3(e.x, e.y, e.z)
		var from := Vector3(p.pos.x - q.x, 0, p.pos.z - q.z).normalized().rotated(Vector3.UP, 0.9); cam.fov = 60.0; cam.look_at_from_position(q + from * 8.5 + Vector3.UP * 2.9, q - from * 1.5 + Vector3.UP * 0.9); for i in 14: await get_tree().process_frame
		await snap.call("_near"); var who := range(c.count()).filter(func(k): return c.act_of(k) == 0); who.sort_custom(func(i, j): return c.place(i).distance_to(p.pos) < c.place(j).distance_to(p.pos))
		if a.shot == "idle" and who: for i in 14:   # one of them, from as near as you would stand
			var b := c.stand(who[0]).basis.z; var face := Vector3(-b.x, 0, -b.z).rotated(Vector3.UP, 0.5); var at := c.place(who[0]); cam.fov = 45.0; cam.look_at_from_position(at + face * 2.6 + Vector3.UP * 1.55, at + Vector3.UP * 0.95); await get_tree().process_frame
		if a.shot == "idle" and who: await snap.call("_one")
		get_tree().quit(); return
	m.love = {s.players[w.my_id].name: 100.0}; m._choose(); RenderingServer.render_loop_enabled = false
	for i in 420: var k := i / 420.0; p.yaw += get_process_delta_time() * 0.16 * (1.0 if k < 0.6 else -0.4); p.body_yaw = p.yaw; _go(p, Data.PACE.walk * (0.8 if a.shot != "baskets" else 0.0)); await get_tree().process_frame
	p.ground_speed = 0.0; p.vel = Vector3.ZERO; print("SHOT follows %d with %d behind" % [m.lead, m.followers()]); var act := String(a.get("act", "kneel")); var pose: int = {kneel = Figures.KNEEL, dead = Figures.DEAD, float = Figures.FLOAT, sneak = Figures.SNEAK, smite = Figures.SMITE, idle = 0}.get(act, 0)
	if a.shot == "baskets":
		s.players[w.my_id].pack = {plate = 400}; for i in 700: await get_tree().process_frame; if range(50).filter(func(k): return c.act_of(k) == 11 and c.place(k).distance_to(p.pos) > 9.0).size() >= 14: break
		for i in 110: await get_tree().process_frame   # until they are out in the open
		RenderingServer.render_loop_enabled = true; for i in 14: await get_tree().process_frame
		var mid := Vector3.ZERO; var n := 0; for k in 50: var q := c.place(k); if c.act_of(k) == 11: mid += q; n += 1
		if n: mid /= n; var side := (mid - p.pos).cross(Vector3.UP).normalized(); for i in 10: cam.fov = 50.0; cam.look_at_from_position(w.terrain.at(Vector2(mid.x + side.x * 5.5, mid.z + side.z * 5.5)) + Vector3.UP * 1.9, mid + Vector3.UP * 0.7); await get_tree().process_frame
		await snap.call(""); get_tree().quit(); return
	if a.shot == "follow_deck":
		var stair := Vector3(2.6, 0, 40.0); var e := Stage.village(s, p.p2() - Vector2(stair.x, stair.z).rotated(-p.yaw), p.yaw); for i in 60: await get_tree().process_frame
		var h: Node3D = w.ents.view[e.id].node; s.seats.hold(s.players[w.my_id], e.id, Sim.WALKS); w.feature("village").put(e.id, Vector3(2.4, Deck.Y, 13.6)); p.body_yaw = p.yaw + PI; for i in 240: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; print("SHOT up %s, follows %d with %d, they %s" % [Village.up(s.players[w.my_id]), m.lead, m.followers(), range(50).map(c.act_of)]); for q in [["", Vector3(17.0, 6.0, 58.0), Vector3(1.0, 8.0, 26.0), 60.0], ["_over", Vector3(0.0, 29.0, 8.0), Vector3(1.4, 6.0, 34.0), 55.0]]:
			for i in 16: cam.fov = q[3]; cam.look_at_from_position(h.transform * (q[1] as Vector3), h.transform * (q[2] as Vector3)); await get_tree().process_frame
			await snap.call(q[0])
		get_tree().quit(); return
	if a.shot == "follow_dark":
		var from := p.pos; s.parts.plagues.begin("darkness"); for i in 420: _go(p, Data.PACE.walk if i < 150 else 0.0); await get_tree().process_frame
		p.ground_speed = 0.0; RenderingServer.render_loop_enabled = true; print("SHOT dark %s, follows %d with %d, %.1f m on, they %s" % [m.dark, m.lead, m.followers(), from.distance_to(p.pos), range(50).map(c.act_of)]); var x := Transform3D(Basis(Vector3.UP, p.yaw), from)
		for i in 16: cam.fov = 60.0; cam.look_at_from_position(x * Vector3(-2.6, 1.9, -1.4), x * Vector3(0.4, 0.8, 3.0)); await get_tree().process_frame
		await snap.call(""); get_tree().quit(); return
	if a.shot == "wave":
		var eye := Vector3(-9.0, 4.5, 3.0); var to := Vector3(0.5, 0.4, 5.5); RenderingServer.render_loop_enabled = true; await hold.call(eye, to, 55.0, 8)
		p.pose = pose; for i in 8:
			await snap.call("_%d" % i); for k in 9: RenderingServer.render_loop_enabled = k > 5; await hold.call(eye, to, 55.0, 1)
		get_tree().quit(); return
	p.pose = pose; for i in 110: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	if a.shot == "follow_far": await hold.call(Vector3(-38.0, 14.0, -44.0), Vector3(0, 0.5, 6), 32.0, 16)
	else: await hold.call(Vector3(-1.1, 1.75, -2.8), Vector3(0.4, 0.7, 3.0), 60.0, 16)
	await snap.call(""); if a.shot == "follow": await hold.call(Vector3(4.5, 1.5, 7.0), Vector3(0.0, 0.6, 5.0), 55.0, 14)
	if a.shot == "follow": await snap.call("_side")
	get_tree().quit()
## `--shot eyes` looks through the player's own eyes and takes one picture per row: name, weapon, action, seconds into it, look up or down, speed.
const EYES := [["stand", 0, 0, 1.0, -0.05, 0.0], ["down", 0, 0, 1.0, -1.25, 0.0], ["run", 0, 0, 1.3, -0.12, 8.0], ["sword", 1, 0, 1.0, -0.05, 0.0], ["sword_run", 1, 0, 1.2, -0.05, 8.0], ["cut0", 1, 4, 0.05, -0.05, 0.0], ["cut1", 1, 4, 0.09, -0.05, 0.0], ["cut2", 1, 4, 0.13, -0.05, 0.0], ["cut3", 1, 4, 0.20, -0.05, 0.0], ["heavy0", 1, 5, 0.25, -0.05, 0.0], ["heavy1", 1, 5, 0.33, -0.05, 0.0], ["heavy2", 1, 5, 0.37, -0.05, 0.0], ["heavy3", 1, 5, 0.45, -0.05, 0.0], ["guard", 1, 6, 0.6, -0.05, 0.0], ["lamp", 3, 0, 1.0, -0.15, 0.0], ["lamp_run", 3, 0, 1.2, -0.05, 8.0], ["place", 3, 17, 0.09, -0.15, 0.0], ["use", 0, 18, 0.18, -0.1, 0.0], ["pick0", 4, 8, 0.30, -0.35, 0.0], ["pick1", 4, 8, 0.43, -0.35, 0.0], ["stake0", 5, 15, 0.34, -0.5, 0.0], ["stake1", 5, 15, 0.62, -0.5, 0.0], ["dig", 2, 8, 0.9, -0.55, 0.0], ["dig2", 2, 8, 1.4, -0.55, 0.0], ["kneel", 0, 15, 0.8, -0.7, 0.0], ["tablets", 7, 0, 1.0, -0.15, 0.0], ["tablets_run", 7, 0, 1.2, -0.05, 8.0], ["slide", 0, 27, 0.7, -0.05, 9.0], ["slide_down", 0, 27, 0.7, -0.9, 9.0], ["slide_sword", 1, 27, 0.7, -0.05, 9.0], ["slide_lamp", 3, 27, 0.7, -0.15, 9.0], ["wall_l", 1, 28, 0.6, -0.05, 9.0], ["wall_r", 1, 29, 0.6, -0.05, 9.0], ["wall_lamp", 3, 29, 0.6, -0.05, 9.0], ["dash", 1, 7, 0.14, -0.05, 13.0], ["vault", 1, 30, 0.12, -0.15, 5.0], ["hang", 0, 31, 0.7, -0.15, 14.0], ["leap", 1, 13, 0.6, -0.05, 25.0]]
func _eyes() -> void:
	var p := w.player; p.control = false; w.hud.visible = o_hud(); p.pos = w.terrain.at(Vector2(0, 178)); p.yaw = PI; p.body_yaw = PI; p.view.first_person = true; p.view.own_blend = 1.0
	for q in EYES:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		p.weapon = q[1]; p.pose = q[1] << 5; p.pitch = q[4]; var e := t + (0.7 if not a.has("quick") else 0.35)
		while t < e: await get_tree().process_frame; _go(p, q[5])
		p.pose = q[2] | (q[1] << 5); e = t + q[3]
		while t < e: await get_tree().process_frame; _go(p, q[5])
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0])
	get_tree().quit()
## `--shot dye`: a lily through your own eyes with the key held, you from behind once it is let go, then every raiment in that colour with cloak and wrap, and the page.
## Your own arms with sword and with empty hands before and after. Last, somebody in a bed of lilies who has taken their colour. `--only lilies`: just that.
const LILY := Vector2i(3, 88)
func _dye() -> void:
	var p := w.player; var f := w.feature("dye"); var out := String(a.out).trim_suffix(".png"); w.hud.visible = true; p.pos = w.terrain.at(Vector2(9.0, 187.5)); p.yaw = 0.0; p.body_yaw = 0.0; p.view.first_person = true; p.view.own_blend = 1.0
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])
	var wait := func(n: int) -> void: for i in n: await get_tree().process_frame
	var own := func(n: String) -> void:
		var had := p.pitch; var yaw := p.yaw; p.control = false; p.view.first_person = true; p.view.own_blend = 1.0
		for q in EYES.filter(func(e): return e[0] in ["heavy1", "use"]):
			p.weapon = q[1]; p.pose = q[1] << 5; p.pitch = q[4]; var e := t + 0.35
			while t < e: await get_tree().process_frame
			p.pose = q[2] | (q[1] << 5); e = t + q[3]
			while t < e: await get_tree().process_frame
			await snap.call("%s_%s" % [n, "sword" if q[1] else "hands"])
		p.weapon = 0; p.pose = 0; p.pitch = had; p.yaw = yaw; p.control = true; await wait.call(20)
	if a.get("only", "") == "lilies": await _lilies(snap, wait); print("SHOT dye"); get_tree().quit(); return
	await own.call("before")
	var stem := w.terrain.at((Vector2(LILY) + Vector2(0.55, 1.0)) * 2.0) + Vector3.UP * 2.4; for i in 12: var d := stem - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await get_tree().process_frame
	f.command("dye"); await wait.call(14); await snap.call("held"); _reads(f); f.released("dye"); p.view.first_person = false; p.view.dist = 3.2; await wait.call(12); await snap.call("worn")
	var mine := World.mine(); await own.call("after"); w.hud.visible = false; p.control = false; p.camera_owned = false; p.puppet = true; p.pitch = 0.0; p.pose = 0
	for r in Look.ROBES.size():
		var l := mine.duplicate(); l[Look.ROBE] = r; l[Look.CLOAK] = 1; l[Look.CROWN] = 5 + r % 2; w.wear(l); p.cam.fov = 36.0; p.cam.look_at_from_position(p.pos + Vector3(1.7, 1.4, -3.4).rotated(Vector3.UP, p.body_yaw), p.pos + Vector3.UP * 0.95)
		await wait.call(4); while not w.figs.dressed(): await get_tree().process_frame
		await wait.call(8); await snap.call(Look.ROBES[r][1].to_lower())
	w.hud.visible = true; p.puppet = false; p.camera_owned = true; w.hud.open("likeness"); w.hud.cur.glass.go(4); p.view.glass_blend = 1.0; await wait.call(24); await snap.call("page"); w.hud.close(); await _lilies(snap, wait)
	print("SHOT dye"); get_tree().quit()
## The eye of the dye must have read what stands on the screen. Here the picture may be fetched, in the game never.
func _reads(f: Feature) -> void:
	@warning_ignore("integer_division")
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); var n := Vector2i(DyeEye.N, DyeEye.N); var c := Look.robe_of(Look.dyed(World.mine(), Look.mean(im.get_region(Rect2i((im.get_size() - n) / 2, n)).get_data()))); print("DYE %s, on the screen %s" % [f.colour.to_html(false), c.to_html(false)])
	if maxf(maxf(absf(c.r - f.colour.r), absf(c.g - f.colour.g)), absf(c.b - f.colour.b)) > 0.05: push_error("the dye reads another colour than the screen has")
## The thickest bed of lilies near the spawn. The colour comes from one of them, with the key, like any other.
func _lilies(snap: Callable, wait: Callable) -> void:
	var p := w.player; var f := w.feature("dye"); var all := PackedVector3Array(); var side: float = Garden.LAYERS[3][0]
	for i in range(-14, 15):
		for j in range(-14, 15):
			var L: Array = w.garden.nat.field(3, i, j, side, 1.0, null)
			for k in range(0, L.size(), 2):
				if Garden.KIND[L[k]] == "lily": var v: PackedFloat32Array = L[k + 1]; for q in range(0, v.size(), 12): all.append(Vector3(v[q + 3] + (i + 0.5) * side, v[q + 7], v[q + 11] + (j + 0.5) * side))
	var best := Vector3.ZERO; var most := -1
	for q in all:
		var n := 0; for o in all: if q.distance_squared_to(o) < 16.0: n += 1
		if n > most: most = n; best = q
	print("LILIES %d round %s" % [most, best]); w.hud.visible = false; p.puppet = false; p.camera_owned = true; p.control = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(Vector2(best.x, best.z + 1.3)); await wait.call(30)
	for i in 12: var d := best + Vector3.UP * 0.62 - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await get_tree().process_frame
	w.hud.visible = true; f.command("dye"); await wait.call(14); await snap.call("lily_held"); _reads(f); f.released("dye"); w.hud.visible = false; var l := World.mine(); l[Look.CLOAK] = 0; l[Look.ROBE] = 3; w.wear(l)
	p.yaw = PI; p.body_yaw = PI; p.control = false; p.camera_owned = false; p.puppet = true; p.view.first_person = false; p.view.own_blend = 0.0; p.pitch = 0.0; p.pos = w.terrain.at(Vector2(best.x, best.z)); p.cam.fov = 45.0
	for q in [["lilies", 4.5], ["lilies_far", 16.0]]: var e := w.terrain.at(Vector2(best.x + q[1] * 0.3, best.z + q[1])); e.y = maxf(e.y, p.pos.y) + 1.6; p.cam.look_at_from_position(e, p.pos + Vector3.UP * 0.9); await wait.call(24); await snap.call(q[0])
## `--shot people`: eight at a time, each at something else, one picture every tenth of a second. Model, action, tool, speed, seconds between the starts, how long it lasts.
const PEOPLE := [[0, 0, 0, 4.0, 9.0, 9.0], [1, 0, 1, 6.5, 9.0, 9.0], [0, 8, 2, 0.0, 9.0, 9.0], [0, 5, 1, 0.0, 1.2, 0.62], [1, 4, 1, 0.0, 0.8, 0.27], [0, 13, 0, 5.0, 1.2, 0.72], [1, 11, 1, 0.0, 9.0, 9.0], [2, 6, 1, 0.0, 9.0, 9.0]]
func _people() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var ids := []; var at := Vector2(0, 178); p.pos = w.terrain.at(at + Vector2(0, 40)); cam.fov = 34.0; var mid := w.terrain.at(at)
	for q in PEOPLE: ids.append(w.figs.nat.spawn(q[0], 1.18 if q[0] == 2 else 1.0))
	var eye := w.terrain.at(at + Vector2(0, 15.5)); eye.y = maxf(eye.y, mid.y) + 2.0; cam.look_at_from_position(eye, mid + Vector3(0, 0.9, 0)); var begun := t; var n := 0; var when := 2.0
	while n < int(a.get("frames", 10)):
		await get_tree().process_frame; var s := t - begun; if s < 0.5: continue
		for i in PEOPLE.size():
			var q: Array = PEOPLE[i]; var k := fmod(s - 1.6 + 9.0, q[4]) if q[4] < 9.0 else s - 1.9; var on: bool = k >= 0.0 and k < q[5]; var o := w.terrain.at(at + Vector2(i * 1.9 - 6.6, 0)); var yaw := -PI * 0.5 + 0.5 * float(q[3] == 0.0)
			if q[3] > 0.0: o = w.terrain.at(Vector2(o.x, o.z) + Vector2((s - 2.45) * q[3], -1.5 * (1 + i % 2)))
			if q[1] == 13 and on: o.y += maxf(0.0, 6.8 * k - 9.5 * k * k)
			w.figs.nat.put(ids[i], o, yaw, yaw, q[1] if on else 0, q[3], 0.0, q[2], float(i % 4 + 1) if q[0] else 0.0, 0.0)
		if s < when: continue
		when += 0.1; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%d.png" % n); n += 1
	get_tree().quit()
