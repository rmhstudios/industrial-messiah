extends "res://staging/scene.gd"
## Captains and forts: fortresses, camps, the keeps, the ring, the banner and the servants.

static func serves() -> Dictionary:
	var l := {}
	for n: String in FORTS:
		l[n] = {play = "_forts", played = true}
	for n: String in ["camp", "spoils"]:
		l[n] = {play = "_camp", played = true}
	l["friends"] = {play = "_ringside", played = true}
	l["banner"] = {play = "_standard", played = true}
	l["servants"] = {play = "_clay", played = true}
	l["keep_*"] = {play = "_keep", played = true, settled = "_keep_settle"}
	return l

static func _keep_settle(s: Sim, o: Dictionary) -> void:
	var n: String = o.shot
	_keep_stage(s, n.trim_prefix("keep_"), int(o.get("flags", "1")))

func _keep() -> void:
	_keep_shots(String(a.shot).trim_prefix("keep_"))

## `--shot fort_gihon`, `fort_pison`, `fort_euphrates`: the fortress from the ground before its gate, guards there. `fort_yard`: inside. `fort_fall`: half way down.
## `manna_works`: the works of a field, of the first one, or --field N. --clock 0.92 for the night, --view far or above for another look at the fortress.
## name: [field, camera, looks at, angle, [[guard at, yaw in degrees], ...]], in the fortress's frame
const FORTS := {
	fort_gihon = [1, Vector3(-5.5, 1.75, -55), Vector3(0.3, 7.6, -30), 62.0, [[Vector2(-2.6, -33), 0.0], [Vector2(2.9, -32.6), 0.0]]],
	fort_pison = [2, Vector3(-9, 1.75, -55), Vector3(0.5, 6.6, -30), 62.0, [[Vector2(-3, -33), 0.0], [Vector2(3.2, -32.6), 0.0]]],
	fort_euphrates = [3, Vector3(-8, 1.75, -54), Vector3(0.5, 7.0, -28), 62.0, [[Vector2(-2.9, -32), 0.0], [Vector2(2.4, -31.5), 0.0]]],
	fort_yard = [1, Vector3(5.6, 1.75, 8.0), Vector3(-2, 7, -8), 80.0, [[Vector2(-3.6, -3), 160.0], [Vector2(2.5, -6), 190.0]]],
	fort_fall = [2, Vector3(30, 19.0, -56), Vector3(0, 2.0, -8), 62.0, []],
	manna_works = [1, Vector3(-8, 4.0, -19), Vector3(0, 2.0, 0), 60.0, []]}
func _forts() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = false; var q: Array = FORTS[a.shot]; var field := int(a.get("field", str(q[0]))); var out := String(a.out).trim_suffix(".png")
	s.parts.dev.still = true; s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; var part: Strongholds = s.parts.strongholds; part._look(); w.feature("strongholds").state(part.state()); s.parts.diggings.second(); w.feature("diggings").state(s.parts.diggings.state())
	var c: Vector2 = w.terrain.outposts[field]; var way := Data.erg_center(field) - c; var yaw := 0.0
	if a.shot == "manna_works": var d: Dictionary = Diggings.places(w.terrain).filter(func(x): return x.field == field)[0]; c = d.at; yaw = d.yaw
	else: yaw = atan2(-way.x, -way.y)
	var at := func(v: Vector3) -> Vector3: var o := c + Vector2(v.x, v.z).rotated(-yaw); return Vector3(o.x, w.terrain.height(c.x, c.y) + v.y, o.y)
	var eye: Vector3 = at.call(q[1]); var to: Vector3 = at.call(q[2]); var fov: float = q[3]
	if a.get("view", "") == "far": eye = at.call(Vector3(-20, 4, -150)); to = at.call(Vector3(0, 8, 0)); fov = 30.0
	if a.get("view", "") == "above": eye = at.call(Vector3(-34, 60, -58)); to = at.call(Vector3(0, 0, 1)); fov = 55.0
	if a.shot == "manna_works": eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 3.0)
	p.pos = w.terrain.at(c + (Vector2(eye.x, eye.z) - c).normalized() * minf(70.0, Vector2(eye.x, eye.z).distance_to(c))); s.players[w.my_id].pos = p.pos; s.players[w.my_id].stamp = s.time
	for g: Array in q[4]:
		var e := s.spawn("enemy", c + (g[0] as Vector2).rotated(-yaw), "raider"); e.house = field % Data.HOUSES.size(); e.maxhp = 99999.0; e.hp = 99999.0; e.yaw = yaw + deg_to_rad(g[1]); e.post = e.pos; e.leash = Strongholds.STILL; e.state = "idle"
	var clock := float(a.get("clock", "0.40")); var see := func(count: int, drawn: int) -> void:
		for i in count:
			s.clock = clock; w.st.clock = clock; w.sky.clock = clock; w.sky._last = -1.0; s.players[w.my_id].stamp = s.time; cam.fov = fov; cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= count - drawn; await get_tree().process_frame   # drawn only at the end: without a card a picture takes seconds
	w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true); await see.call(24, 6)
	if a.shot == "fort_fall":
		for h in part.list: if h.q.kind == Strongholds.HOLD and h.q.field == field: part._sleep(h); h.broken = true; h.ever = true; part.fence(h)
		w.feature("strongholds").state(part.state()); w.feature("forts").state({}); await see.call(int(a.get("frames", "86")), 20)
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + ".png"); print("SHOT %s draws %d, primitives %d" % [a.shot, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if a.has("cost"): await _cost(see, field)
	get_tree().quit()
## --cost: what the fortress adds to the picture, drawn and hidden: draw calls, triangles and the milliseconds of the card.
func _cost(see: Callable, field: int) -> void:
	var f: Feature = w.feature("forts"); var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for shown: int in [1, 0]:
		for n: GeometryInstance3D in f.forts[field].near + f.forts[field].far: n.layers = shown
		var ms := 1e9; for i in 4: await see.call(1, 1); await RenderingServer.frame_post_draw; if i > 1: ms = minf(ms, RenderingServer.viewport_get_measured_render_time_gpu(vp) + RenderingServer.viewport_get_measured_render_time_cpu(vp))
		print("SHOT cost %s: draws %d, primitives %d, %.0f ms" % ["with" if shown else "without", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ms])
## `--shot camp`: held ground, a picture each for day, night, from the field, inside and after it has fallen. `--shot spoils`: the five in the grass.
## `--only near,night` takes just those.
func _camp() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var f: Feature = w.feature("strongholds"); var part = s.parts.strongholds; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false)
	s.raid_t = 0.0; part._look(); f.state(part.state()); var held: Array = Strongholds.places(w.terrain)
	var snap := func(n: String, clock: float, eye: Vector3, to: Vector3) -> void:
		s.clock = clock; w.st.clock = clock; w.sky.clock = clock; w.sky._last = -1.0; w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true); cam.fov = 62.0
		for i in 16: cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= 13; await get_tree().process_frame   # drawn only at the end: without a card a picture takes seconds
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT camp ", n)
	var ground := func(q: Vector2, up: float) -> Vector3: return w.terrain.at(q) + Vector3.UP * up
	w.hud.visible = false
	if a.shot == "spoils":
		var at: Vector2 = held[0].at + Vector2(0, 9); p.pos = w.terrain.at(at + Vector2(0, 40))
		var row := {at = [], spoils = PackedInt32Array()}; for i in 5: var q := at + Vector2((i - 2) * 1.1, 0); row.spoils.append_array([i + 1, i, roundi(q.x * 10.0), roundi(q.y * 10.0)])
		var keep: Dictionary = part.state(); keep.spoils = row.spoils
		for i in 5: var q := at + Vector2((i - 2) * 1.1, 0); part.spoils[i + 1] = [i, q, 300.0]
		f.state(keep); await snap.call("day", 0.40, ground.call(at + Vector2(0.3, 3.6), 1.7), ground.call(at, 0.1)); await snap.call("night", 0.93, ground.call(at + Vector2(0.3, 3.6), 1.7), ground.call(at, 0.1))
		get_tree().quit(); return
	var views := []   ## [name, id of the place, clock]
	for n in ["near", "night", "field", "inside", "fallen"]: views.append([n, 2, 0.93 if n == "night" else 0.40])
	for h in [4, 5, 6]: views.append(["house%d" % held[h].house, h, 0.40])
	for v: Array in views:
		if only and not v[0] in only: continue
		var q: Dictionary = held[v[1]]; var c: Vector2 = q.at; var way: Vector2 = ((Data.erg_center(q.field) if q.kind else Vector2.ZERO) - c).normalized(); var side := way.orthogonal()
		var eye: Vector3 = ground.call(c + way * 11.0 + side * 5.0, 3.0); var to: Vector3 = ground.call(c + way * 1.0, 1.6)
		if v[0] == "field": eye = ground.call(c + way * 55.0 + side * 8.0, 4.0); to = ground.call(c, 3.0)
		if v[0] == "inside": eye = ground.call(c + way * 6.5 - side * 2.0, 2.4); to = ground.call(c - way * 3.0 + side * 1.0, 0.9)
		p.pos = w.terrain.at(c + way * 30.0); s.players[w.my_id].pos = p.pos; s.players[w.my_id].stamp = s.time
		if v[0] == "fallen":
			await snap.call("standing", v[2], eye, to)
			for h in part.list: if h.q.id == v[1]: part._sleep(h); h.broken = true; h.ever = true; part.fence(h)
			f.state(part.state()); f.fell(v[1]); for i in 12: cam.look_at_from_position(eye, to); await get_tree().process_frame   # 30 a second: it comes down in 1.6
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_falling.png")
			RenderingServer.render_loop_enabled = false; for i in 75: await get_tree().process_frame
		await snap.call(v[0], v[2], eye, to)
	if not only or "map" in only:
		w.hud.visible = true; s.players[w.my_id].pos = w.terrain.at(Vector2(40, 40)); p.pos = s.players[w.my_id].pos; for h in part.list: f._seen[h.q.id] = true
		w.hud.open("map"); for i in 30: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_map.png")
	get_tree().quit()
## `--shot friends`: two in the ring from outside and through the eyes, and the watchmen behind somebody who walks into a camp.
func _ringside() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var out := String(a.out).trim_suffix(".png")
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; Settings.v.blades = true; w.hud.visible = false; s.clock = 0.4
	var c := Vector2(30, 60); var q: Sim.P = s.join(2, "Boaz"); q.guise = Look.any(5); w.looks[2] = q.guise; var me: Sim.P = s.players[w.my_id]
	var stand := func(spot: Vector2, to: Vector2) -> void: p.pos = w.terrain.at(spot); p.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); p.body_yaw = p.yaw; p.weapon = 1; me.pos = p.pos; me.yaw = p.yaw; me.arm = Arms.byte("sword", 1)
	var friend := func(spot: Vector2, to: Vector2, anim: int) -> void: q.pos = w.terrain.at(spot); q.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); q.look = q.yaw; q.anim = anim; q.arm = Arms.byte("sword", 1); q.block = anim == Figures.BLOCK; q.stamp = s.time
	var only := String(a.get("only", "")).split(",", false); for i in 60: await get_tree().process_frame   # or `--only offer` alone is taken while the windows are still rehearsing
	var shoot := func(n: String, eye: Vector3, to: Vector3, count: int) -> void:
		if only and not n in only: return
		while not w.figs.dressed(): await get_tree().process_frame   # what they wear is still being read: limbs without bodies
		w.sky.clock = 0.4; w.st.clock = 0.4; w.sky._last = -1.0; if eye.is_finite(): w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true)
		for i in count: q.stamp = s.time; me.pos = p.pos; if eye.is_finite(): cam.fov = 62.0; cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= count - 3; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT friends ", n)
	var duel: Duel = s.parts.duel; duel._in = {w.my_id: true, 2: true}
	stand.call(c + Vector2(0, 1.4), c); friend.call(c + Vector2(0, -1.4), c, Figures.BLOCK); duel.duels = [{a = w.my_id, b = 2, c = c, hp = [72.0, 48.0], won = [1, 0], of = 3, phase = "fight", t = 0.0, lost = -1}]; w.feature("duel").state(duel.state())
	var at := func(v: Vector2, up: float) -> Vector3: return w.terrain.at(v) + Vector3.UP * up
	p.view.first_person = false; await shoot.call("ring", at.call(c + Vector2(8.5, 3.0), 4.2), at.call(c, 0.8), 30)
	p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pitch = -0.12; w.hud.visible = true; await shoot.call("eyes", Vector3.INF, Vector3.ZERO, 24)
	# asked, and then the one who has to yield
	duel.duels = []; w.feature("duel").state({o = {w.my_id: [2, 5.0]}}); await shoot.call("offer", Vector3.INF, Vector3.ZERO, 12)
	duel.duels = [{a = w.my_id, b = 2, c = c, hp = [0.0, 31.0], won = [0, 2], of = 3, phase = "kneel", t = 3.0, lost = w.my_id}]; w.feature("duel").state(duel.state()); p.view.first_person = false; p.control = false; p.camera_owned = false; friend.call(c + Vector2(0, -0.6), c + Vector2(0, 1.4), Figures.LIGHT); await shoot.call("yield", at.call(c + Vector2(3.6, 2.2), 1.9), at.call(c + Vector2(0, 0.6), 0.9), 30)
	# the watchmen: a tower, its three, and the camp on the rock beside the second field
	p.control = false; p.camera_owned = false; p.view.first_person = false; w.hud.visible = false; duel.duels = []; w.feature("duel").state({}); s.leave(2)
	var part: Strongholds = s.parts.strongholds; s.raid_t = 0.0; part._look(); w.feature("strongholds").state(part.state()); var held: Array = Strongholds.places(w.terrain); var camp: Vector2 = held[4].at
	var way := (Data.erg_center(held[4].field) - camp).normalized(); var here := camp + way * 24.0; stand.call(here, camp)
	var b := s.fac.add("barracks", Factory.tile(w.terrain.at(here + way * 14.0)), 0); s.parts.watchmen.with = {me.name: b.id}
	for i in 3: var g := s.spawn("guard", here + way * 3.0 + way.orthogonal() * (i - 1) * 2.2); g.home = b.id; g.maxhp = 200.0; g.hp = 200.0
	await shoot.call("watchmen", at.call(here + way * 9.0 + way.orthogonal() * 5.0, 5.0), at.call(camp + way * 8.0, 1.0), 45)
	await _marks(shoot)
	get_tree().quit()
## The marks of supplied defence: a watching eye, a great bow and a watchmen's tower, each full, low and empty.
func _marks(shoot: Callable) -> void:
	var s := Net.sim; var sup := PackedInt32Array(); var c := Factory.tile(w.terrain.at(Vector2(-60, 120))); s.ents.clear()
	for row in 3:
		for col in 3: var b := s.fac.add(["turret", "harpoon", "barracks"][col], c + Vector2i(col * 7, row * 7), 0); sup.append_array([b.id, 2 - row])
	var mid := Vector2(c + Vector2i(8, 8)) * Data.TILE; var f := w.feature("writings"); var hold := func() -> void: f.state({study = f.study, sup = sup})
	get_tree().process_frame.connect(hold)
	await shoot.call("marks", w.terrain.at(mid + Vector2(3, 27)) + Vector3.UP * 13.0, w.terrain.at(mid) + Vector3.UP * 3.0, 24)
	await shoot.call("marks_near", w.terrain.at(mid + Vector2(-2, 16)) + Vector3.UP * 7.0, w.terrain.at(mid + Vector2(0, 5)) + Vector3.UP * 4.0, 8)
	get_tree().process_frame.disconnect(hold)
## `--shot servants`: a potter's house at work, a servant from close by with something in its hands, one that cracks, and both windows. `--only yard,near` picks some.
func _clay() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var out := String(a.out).trim_suffix(".png"); w.hud.visible = false
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; s.clock = 0.4; for k in Data.ITEMS: s.storage[k] = 900
	var o := Factory.tile(w.terrain.at(Vector2(30, 66))); var made := func(type: String, tile: Vector2i, rot: int) -> Factory.B: var b := s.fac.add(type, o + tile, rot); s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0); return b
	var home: Factory.B = made.call("potter", Vector2i.ZERO, 1); var full: Factory.B = made.call("crate", Vector2i(-5, 4), 1); var store: Factory.B = made.call("silo", Vector2i(6, 1), 1); var kept: Factory.B = made.call("crate", Vector2i(-6, -1), 1); made.call("turret", Vector2i(4, 7), 1)
	s.fac.nat.put_inv(home.id, Data.IDX.water, 16); s.fac.nat.give(full.id, Data.IDX.gear, 200); s.fac.nat.give(full.id, Data.IDX.plate, 200); var S: Servants = s.parts.servants
	for i in 4: S._wake(home)
	S._mark(full.id, ["", 0]); S._mark(kept.id, ["gear", 120]); var me: Sim.P = s.players[w.my_id]; var c := home.center(); var l: Array = S.house(home).all
	p.pos = w.terrain.at(c + Vector2(-7, 11)); me.pos = p.pos; p.view.first_person = true
	RenderingServer.render_loop_enabled = false; for i in 420: me.pos = p.pos; await get_tree().process_frame
	printerr("SHOT servants begins")
	var at := func(v: Vector2, up: float) -> Vector3: return w.terrain.at(v) + Vector3.UP * up
	var shoot := func(n: String, viewer: Callable, count: int) -> void:
		if a.has("only") and not n in String(a.only).split(","): return
		for i in count:
			s.clock = 0.4; w.sky.clock = 0.4; w.st.clock = 0.4; me.pos = p.pos; var q: Array = viewer.call(); cam.fov = 50.0; cam.look_at_from_position(q[0], q[1]); w.tv.update(q[0], 0.0); w.garden.update(q[0], 0.0, i == 0)
			RenderingServer.render_loop_enabled = i >= count - 3; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT servants ", n)
	await shoot.call("yard", func(): return [at.call(c + Vector2(-9, 14), 5.0), at.call(c + Vector2(0, 2), 1.2)], 30)
	var f: Feature = w.feature("servants"); var close := func(which: Callable) -> Array:
		var r: PackedFloat32Array = f.view.seen(); var i := 0
		for k in range(0, r.size(), 8): if which.call(k, r): i = k; break
		if r.is_empty(): return [at.call(c, 5.0), at.call(c + Vector2.ONE, 0.0)]
		var q := Vector3(r[i + 1], r[i + 2], r[i + 3]); var eye_ := Vector3.ZERO
		for turn: float in [0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6]:   # from the first side on which nothing stands
			eye_ = Vector3(-sin(r[i + 4] + turn), 0.0, -cos(r[i + 4] + turn)); if range(1, 10).all(func(m: int) -> bool: return s.fac.at(Factory.tile(q + eye_ * m * 0.4)) == null): break
		return [q + eye_ * 2.6 + Vector3.UP * 1.35, q + Vector3.UP * 0.68]
	for i in 600:   # until one has something in its hands, on the way
		if l.any(func(v): return v.n > 0 and v.state == Servants.WALK and v.at.distance_to(full.center()) > 5.0 and v.at.distance_to(store.center()) > 5.0): break
		me.pos = p.pos; await get_tree().process_frame
	await shoot.call("near", close.bind(func(k: int, r: PackedFloat32Array) -> bool: return r[k + 6] > 0.9), 24)
	S.house(home).bits = 0; for v: Servants.One in l: v.legs = []; v.n = 0; v.item = ""; v.wait = 1e9; v.wet = 0.0; v.crack = 0.8
	s.parts.land.fix(0.0); s.fac.nat.fetch(home.id, Data.IDX.water, 99); await shoot.call("cracked", close.bind(func(_k: int, _r: PackedFloat32Array) -> bool: return true), 40)
	S.house(home).bits = Servants.ALL; s.parts.land.fix(1.0); s.fac.nat.put_inv(home.id, Data.IDX.water, 14); w.hud.visible = true; await get_tree().create_timer(1.2).timeout; var eye := func() -> Array: return [at.call(c + Vector2(-3, 10), 1.7), at.call(c, 1.6)]
	f.b = w.fac.all[home.id]; w.hud.open("servants"); await shoot.call("house", eye, 40); w.hud.close(); f.b = w.fac.all[kept.id]; w.hud.open("servants"); await shoot.call("chest", eye, 40)
	get_tree().quit()
## `--shot banner`: you bear the banner of a broken house, a friend beside you wears the sash of another. From before and behind, lying, and through your own eyes.
func _standard() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var out := String(a.out).trim_suffix(".png")
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; Settings.v.blades = true; w.hud.visible = false; s.clock = 0.4
	var c := Vector2(30, 60); var q: Sim.P = s.join(2, "Boaz"); q.guise = Look.any(5); w.looks[2] = q.guise; var me: Sim.P = s.players[w.my_id]
	var stand := func(spot: Vector2, to: Vector2) -> void: p.pos = w.terrain.at(spot); p.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); p.body_yaw = p.yaw; p.weapon = 1; me.pos = p.pos; me.yaw = p.yaw; me.arm = Arms.byte("sword", 1)
	var friend := func(spot: Vector2, to: Vector2) -> void: q.pos = w.terrain.at(spot); q.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); q.look = q.yaw; q.arm = Arms.byte("sword", 1); q.stamp = s.time
	RenderingServer.render_loop_enabled = false; for i in 60: await get_tree().process_frame
	printerr("SHOT banner begins")
	var shoot := func(n: String, eye: Vector3, to: Vector3, count: int) -> void:
		if a.has("only") and not n in String(a.only).split(","): return
		while not w.figs.dressed(): await get_tree().process_frame
		w.sky.clock = 0.4; w.st.clock = 0.4; w.sky._last = -1.0; if eye.is_finite(): w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true)
		for i in count: q.stamp = s.time; me.pos = p.pos; if eye.is_finite(): cam.fov = 48.0; cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= count - 3; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT banner ", n)
	var part: Bearer = s.parts.bearer; s.parts.duel._in = {w.my_id: true, 2: true}; part.house = 2; part.who = w.my_id; part.time_left = 252.0; part.sash = {"Boaz": [1, s.day() + 3]}; w.feature("bearer").state(part.state())
	var at := func(v: Vector2, up: float) -> Vector3: return w.terrain.at(v) + Vector3.UP * up
	stand.call(c + Vector2(-0.8, 0), c + Vector2(-0.8, 5)); friend.call(c + Vector2(0.8, 0), c + Vector2(0.8, 5)); p.view.first_person = false
	await shoot.call("front", at.call(c + Vector2(1.2, 4.6), 1.9), at.call(c, 1.35), 30)
	await shoot.call("back", at.call(c + Vector2(-3.0, -3.8), 2.3), at.call(c, 1.4), 12)
	await shoot.call("sash", at.call(c + Vector2(1.5, 1.8), 1.6), at.call(c + Vector2(0.8, 0), 1.25), 12)
	p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pitch = -0.08; w.hud.visible = true; stand.call(c + Vector2(0, -2.6), c); friend.call(c, c + Vector2(0, -5)); await shoot.call("eyes", Vector3.INF, Vector3.ZERO, 24)
	p.control = false; p.camera_owned = false; p.view.first_person = false; w.hud.visible = false; part.who = 0; part.at = c + Vector2(0, 1.5); part.lie = 60.0; w.feature("bearer").state(part.state())
	stand.call(c + Vector2(-1.6, 1.5), c + Vector2(0, 1.5)); friend.call(c + Vector2(1.6, 1.5), c + Vector2(0, 1.5))
	await shoot.call("lying", at.call(c + Vector2(0.8, 7.5), 2.4), at.call(c + Vector2(0, 1.5), 1.6), 20)
	get_tree().quit()
# ---------------------------------------------------------------- the keeps
## `--shot keep_og`, `keep_agag`, `keep_nimrod`, `keep_tubal`: a keep through the real client, at its gate, in a hall, in its court, and at the gate by night.
## `--only hall` takes just those, `field` from far off. `--flags 32` says something else of it than that it stands, see scripts/sim/parts/keep.gd. name: [camera, looks at, lens], metres from the middle of the keep.
const KEEP_VIEWS := {
	og = {gate = [Vector3(-53, 1.75, 5.5), Vector3(-30, 4.6, 0), 62], hall = [Vector3(17.4, 1.75, -10.6), Vector3(26, 2.3, 5), 76], court = [Vector3(-11.8, 1.75, 2.6), Vector3(6, 3.0, -0.4), 74], field = [Vector3(-185, 3.2, 26), Vector3(0, 7, 0), 26]},
	agag = {gate = [Vector3(-54, 1.75, 6.5), Vector3(-30, 6.2, 0), 62], hall = [Vector3(-14.6, 1.75, -17.6), Vector3(6, 2.6, -20.2), 72], court = [Vector3(-7.6, 1.75, 4.0), Vector3(12, 3.6, -0.4), 76], field = [Vector3(-185, 3.2, 26), Vector3(0, 8, 0), 26]},
	nimrod = {gate = [Vector3(-56, 1.75, 6.5), Vector3(-30, 6.0, 0), 62], hall = [Vector3(-24, 1.75, -18.6), Vector3(2, 2.8, -22.6), 74], court = [Vector3(-4.6, 1.75, 6.2), Vector3(9, 3.0, -2.0), 78], field = [Vector3(-185, 3.2, 26), Vector3(0, 8, 0), 26]},
	tubal = {gate = [Vector3(-54, 1.75, 6.5), Vector3(-28, 6.0, 0), 62], hall = [Vector3(-13.4, 1.75, -18.8), Vector3(8, 2.2, -21.6), 74], court = [Vector3(-6.6, 1.75, 4.6), Vector3(13, 4.4, -0.6), 76], field = [Vector3(-185, 3.2, 26), Vector3(0, 8, 0), 26]},
}
## Stands where the rules will: says of one keep that it stands.
class KeepStands extends Part:
	var told := {}
	func state() -> Dictionary: return told
static func _keep_stage(s: Sim, k: String, flags := 1) -> void:
	s.ents.clear(); s.raid_t = Data.WRATH.never   # no raid, and not above it: a world to which nobody ever comes has no keeps
	var camps := Strongholds.places(s.terrain); for i in range(camps.size() - 1, -1, -1): if camps[i].field >= 4: camps.remove_at(i)   # the house gave up its camp for the keep
	var held: Array = s.parts.strongholds.list; for i in range(held.size() - 1, -1, -1): if held[i].q.field >= 4: held.remove_at(i)
	if s.parts.has("keep"): return
	var p := KeepStands.new(); p.told = {k = [[Keeps.IDS.find(k), flags, 0, 0, 0, 20, 0]]}; s.add_part("keep", p)
func _keep_shots(k: String) -> void:
	cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var f: Feature = w.feature("keep")
	RenderingServer.render_loop_enabled = false   # nobody sees the frames in between, and without a graphics card each takes seconds. Needs --fixed-fps
	for i in 40: await get_tree().process_frame
	print("SHOT %s ready" % a.shot); f.state(w.st.get("parts", {}).get("keep", {k = [[Keeps.IDS.find(k), 1, 0, 0, 0, 20, 0]]})); var v: Node3D = f.props(k); var x := v.transform
	# Nobody levels the rock for a keep that only stands in a picture: the land is put away for a flat one. --ground keeps it
	if not a.has("ground"): _keep_ground(v.position.y)
	for n in w.find_children("merchants*", "Node3D", true, false): n.visible = false   # they camp where they like while no keep stands in their way
	var only := String(a.get("only", "gate,hall,court,night")).split(","); var folk := [w.figs.nat.spawn(1, 1.0), w.figs.nat.spawn(2, 1.0)]; p.pos = v.world_at(Vector2(0, -70))
	for n: String in ["gate", "hall", "court", "field", "night"]:
		if not n in only: continue
		var q: Array = KEEP_VIEWS[k]["gate" if n == "night" else n]; Net.sim.clock = float(a.get("clock", "0.9" if n == "night" else "0.4")); w.st.clock = Net.sim.clock; w.sky.clock = Net.sim.clock
		var eye: Vector3 = x * q[0]; var to: Vector3 = x * q[1]; cam.fov = q[2]; eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 2.5); cam.look_at_from_position(eye, to)
		var way := (to - eye); way.y = 0.0; way = way.normalized(); var side := way.cross(Vector3.UP)
		for i in 45:
			RenderingServer.render_loop_enabled = i >= 37
			for j in 2:   # two for the size of things
				var at := eye + way * (9.0 + 5.0 * j) + side * (-2.0 if j else 2.4); w.figs.nat.put(folk[j], Vector3(at.x, v.position.y, at.z), atan2(way.x, way.z), atan2(way.x, way.z), Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n)
		RenderingServer.render_loop_enabled = false
		print("SHOT %s %s, %d draws, %d objects" % [a.shot, n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	RenderingServer.render_loop_enabled = true; await get_tree().process_frame
	get_tree().quit()
func _keep_ground(y: float) -> void:
	w.tv.visible = false; w.garden.visible = false
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); g.mesh = pm; var m: ShaderMaterial = Mats.slot("stem").duplicate(); for c in ["tint", "tint2", "through"]: m.set_shader_parameter(c, Color("4aa866"))
	m.set_shader_parameter("rough", 1.0); g.material_override = m; g.position.y = y - 0.01; w.add_child(g)
