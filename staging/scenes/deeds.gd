extends "res://staging/scene.gd"
## What a body does: fast feet, fights, the jawbone, carrying a friend and being carried.

static func serves() -> Dictionary:
	return {
		"swift": {play = "_swift", played = true, staged = "_swift_stage"},
		"duel": {play = "_duel", played = true},
		"smite": {play = "_smite", played = true},
		"linen": {play = "_linen", played = true},
		"sold": {play = "_sold", played = true, staged = "_sold_stage"},
	}

static func _swift_stage(s: Sim, _o: Dictionary) -> void:
	Stage.cords(s); Stage.crew(s, 1)
	var tile := Factory.tile(Vector3(41, 0, 92)); for i in 12: s.fac.add("window" if i % 3 == 1 else "panel", tile + Vector2i(6, -i), 0)
	Stage.put(s, "port", tile + Vector2i(-6, -3)); Stage.put(s, "crate", tile + Vector2i(-10, -3))

static func _sold_stage(s: Sim, _o: Dictionary) -> void:
	var c := Vector2i((_flat(s) / Data.TILE).floor()); Stage.belt(s, "belt1", c, c + Vector2i(6, 0)); Stage.belt(s, "belt1", c + Vector2i(7, 0), c + Vector2i(7, 8))
	for x in [-6, 5]: Stage.belt(s, "belt1", c + Vector2i(x, -4), c + Vector2i(x + 4, -4)); Stage.put(s, "tunnel", c + Vector2i(-1 if x < 0 else 4, -4))   # a burrow

## `--shot swift`: fast feet by the real keys, you and 0.35 s behind you a friend as the net brings them. One picture per row, where the eye goes along:
## where it is, keys (^ sneak, > dash, _ jump), m/s one comes with, seconds until the picture, the eye from the body: ahead, up, to the right. `--only slide,hall_l`,
## `--own` through your own eyes, `--count 4 --step 0.05` several in a row.
const SWIFT := {slide = ["flat", "W^", 10.0, 0.5, Vector3(0.9, 1.2, 3.2)], slide_down = ["hill", "W^", 11.0, 0.5, Vector3(1.2, 1.2, 3.8)],
	cliff_l = ["cliff_l", "W", 8.5, 0.5, Vector3(1.6, 0.9, 3.6)], cliff_r = ["cliff_r", "W", 8.5, 0.5, Vector3(1.6, 0.9, -3.6)], hall_l = ["hall_l", "W", 8.5, 0.5, Vector3(1.6, 0.9, 3.6)], hall_r = ["hall_r", "W", 8.5, 0.5, Vector3(1.6, 0.9, -3.6)],
	surf_l = ["ramp_l", "A", 12.0, 0.6, Vector3(1.6, 1.0, 4.2)], surf_r = ["ramp_r", "D", 12.0, 0.6, Vector3(1.6, 1.0, -4.2)],
	dash_w = ["flat", "W>", 6.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_s = ["flat", "S>", 0.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_a = ["flat", "A>", 0.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_d = ["flat", "D>", 0.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_air = ["air", "W>", 8.0, 0.16, Vector3(1.4, 0.8, 3.6)],
	vault_low = ["low", "W_", 6.0, 0.12, Vector3(0.9, 1.2, 3.6)], vault_high = ["high", "W_", 6.0, 0.2, Vector3(0.9, 1.4, 3.8)], cord = ["cord", "W", 8.0, 0.8, Vector3(0.6, 1.2, 3.8)], cord_off = ["cord", "W_", 8.0, 0.75, Vector3(0.6, 1.2, 3.8)],
	climb = ["face", "W", 0.0, 2.4, Vector3(-2.6, 0.9, 2.6)]}
func _swift() -> void:
	var p := w.player; var s := Net.sim; var o: Sim.P = s.players[2]; w.looks[2] = o.guise; w.ents.dress(2); w.hud.visible = o_hud(); cam = p.cam; p.view.dist = float(a.get("dist", "4.4")); var only := String(a.get("only", "")).split(",", false); var own := a.has("own"); Settings.v.eyes = own; p.view.first_person = own; p.camera_owned = own; p.view.own_blend = float(own)
	var line := []; var note := func() -> void:
		line.append([p.pos, p.body_yaw, p.yaw, p.pitch, p.anim, int(p.dodge_t > 0.0)]); o.stamp = s.time; if line.size() > 10: line.pop_front()
		var q: Array = line[0]; o.pos = q[0]; o.yaw = q[1]; o.look = q[2]; o.pitch = q[3]; o.anim = q[4]; o.moving = true
	var eye := [Vector3.ZERO, Vector3.FORWARD]; var see := func() -> void:
		if own: return
		var way: Vector3 = eye[1]; var e: Vector3 = p.pos + way * eye[0].x + Vector3.UP * eye[0].y + way.cross(Vector3.UP) * eye[0].z; e.y = maxf(e.y, w.terrain.height(e.x, e.z) + 0.5); cam.near = 0.05; cam.fov = 55.0; cam.look_at_from_position(e, p.pos + Vector3.UP * 0.9 - way * 1.2)
	RenderingServer.frame_pre_draw.connect(see); p.control = false; RenderingServer.render_loop_enabled = false; while t < 3.0 or not w.figs.dressed(): note.call(); await get_tree().process_frame
	for n: String in SWIFT:
		if only.size() and not n in only: continue
		var q: Array = SWIFT[n]; var on := _swift_place(q[0]); if on.is_empty(): print("SHOT swift %s: no such place" % n); continue
		var way: Vector3 = on[1]; var keys: Array = []; for k in String(q[1]): if k in "WASD": keys.append(OS.find_keycode_from_string(k))
		for i in 2:   # once to have the land there, then in earnest
			p.unbind(); p.gait.spend(-9.0); p.pos = on[0]; p.vel = Vector3.ZERO; p.grounded = false; p.dodge_t = 0.0; p.yaw = atan2(-way.x, -way.z); p.body_yaw = p.yaw; p.walk.yaw_was = p.yaw; p.pitch = -0.08; line.clear(); if i: break
			p.control = false; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); for k in 30: p.pos = on[0]; p.vel = Vector3.ZERO; note.call(); await get_tree().process_frame
		p.control = true; p.vel = way * float(q[2]) + (on[2] as Vector3); p.grounded = q[0] in ["flat", "hill", "low", "high"]; for k in keys + [KEY_SHIFT] + ([KEY_C] if "^" in q[1] else []): _key(k, true)
		var toward: Vector3 = way.rotated(Vector3.UP, {W = 0.0, A = PI * 0.5, S = PI, D = -PI * 0.5}[String(q[1])[0]]) if ">" in q[1] else way
		if ">" in q[1]: p.deeds.command("roll")
		if q[0] == "cord": w.feature("cords")._fresh(); w.feature("cords").hold(on[3], on[4])
		var t0 := t; var jumped: bool = q[0] in ["flat", "hill", "air"]; eye[0] = q[4]; eye[1] = toward; for shot in int(a.get("count", 1)):
			var till := t0 + float(a.get("at", q[3])) + shot * float(a.get("step", 0.05)) + (4.0 if q[0] in ["low", "high"] and not jumped else 0.0)
			while t < till - 0.001:
				RenderingServer.render_loop_enabled = till - t < 0.07 and (jumped or q[0] not in ["low", "high"]); if "_" in q[1] and not jumped and (q[0] != "cord" and _swift_near(way) or q[0] == "cord" and t - t0 > 0.55): jumped = true; p.deeds.command("jump"); if q[0] != "cord": t0 = t; till = t0 + float(a.get("at", q[3])) + shot * float(a.get("step", 0.05))
				if p.gait.mode() == NativeGait.SURF or p.gait.mode() == NativeGait.WALL and q[0].begins_with("cliff"): var f: Vector4 = w.terrain.nat.face(p.pos.x, p.pos.z); var u := Vector3(f.z, 0, -f.x).normalized(); way = u * signf(u.dot(way)); p.yaw = atan2(-way.x, -way.z); eye[1] = way
				note.call(); await get_tree().process_frame
				if t - t0 > 4.0: break
			RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s%s%s.png" % ["own_" if own else "", n, "_%02d" % shot if a.has("count") else ""])
			var r: Dictionary = w.ents.people[2]; print("SHOT swift %s: mode %d pose %d, %.1f m/s, feet %.2f up, friend pose %d %.1f m away, eye %.2f over the feet" % [n, p.gait.mode(), p.anim & 31, p.vel.length(), p.pos.y - w.terrain.height(p.pos.x, p.pos.z), r.get("act", -1), (r.at as Vector3).distance_to(p.pos), cam.global_position.y - p.pos.y])
		RenderingServer.render_loop_enabled = false; for k in keys + [KEY_SHIFT, KEY_C]: _key(k, false)
	RenderingServer.render_loop_enabled = true; get_tree().quit()
## Is what one climbs over near enough to jump?
func _swift_near(way: Vector3) -> bool: return w.player.ground.surface(w.player.pos + way * 0.9).size() > 2
## [where one comes from, which way, m/s besides that way, cord, how far along it] for a row of SWIFT, or [].
func _swift_place(k: String) -> Array:
	var flat := w.terrain.at(Vector2(41, 92)); var ahead := Vector3(0, 0, -1); var side := -1.0 if k.ends_with("_l") else 1.0; var tile := Factory.tile(flat)
	match k.get_slice("_", 0):
		"flat": return [flat, ahead, Vector3.ZERO]
		"air": return [flat + Vector3.UP * 1.6, ahead, Vector3.ZERO]
		"hall":
			return [Vector3((tile.x + 6) * 2.0 - side * 0.75, flat.y + 1.0, flat.z), ahead, Vector3(0, 2.5, 0)]
		"low", "high":
			var b: Factory.B = w.fac.at(tile + Vector2i(-6 if k == "low" else -10, -3)); if b == null: return []
			return [Vector3(b.center().x, flat.y, b.center().y + b.size + 3.5), ahead, Vector3.ZERO]
		"cord": var l: Array = Stage.CORDS; var x := w.terrain.at(Vector2(l[0]) * 2.0 + Vector2.ONE); var y := w.terrain.at(Vector2(l[1]) * 2.0 + Vector2.ONE); return [x.lerp(y, 0.12) + Vector3.UP, ((y - x) * Vector3(1, 0, 1)).normalized(), Vector3.ZERO, Cords.key(l[0], l[1]), 0.12 if l[0] < l[1] else 0.88]
	var r := RandomNumberGenerator.new(); r.seed = int(a.get("place", 7)); var nat := w.terrain.nat; var lo: float = {cliff = 0.14, face = 0.12, ramp = 0.42, hill = 0.86}[k.get_slice("_", 0)]; var hi: float = {cliff = 0.32, face = 0.30, ramp = 0.66, hill = 0.96}[k.get_slice("_", 0)]
	for i in 80000:
		var from := Vector2(r.randf_range(-700, 700), r.randf_range(-700, 700)); var f: Vector4 = nat.face(from.x, from.y); if f.y < lo or f.y > hi or w.terrain.wet(from.x, from.y): continue
		var out := Vector2(f.x, f.z).normalized(); var go := out if k == "hill" else out.orthogonal() * -side; var good := true; var at := from
		for m in 14:
			f = nat.face(at.x, at.y); var n := Vector2(f.x, f.z).normalized(); if f.y < lo or f.y > hi or n.dot(out) < 0.85: good = false; break
			if k != "hill" and ((nat.face(at.x + n.x * 8.0, at.y + n.y * 8.0) as Vector4).w > f.w - 4.0 or (nat.face(at.x - n.x * 3.0, at.y - n.y * 3.0) as Vector4).w < f.w + 3.0): good = false; break
			at += (n if k == "hill" else n.orthogonal() * -side)
		if good and k.begins_with("face"): return [Vector3(from.x + out.x * 0.6, w.terrain.height(from.x + out.x * 0.6, from.y + out.y * 0.6) + 0.3, from.y + out.y * 0.6), Vector3(-out.x, 0, -out.y), Vector3.ZERO]
		if good: var y: float = (nat.face(from.x, from.y) as Vector4).w; return [Vector3(from.x + out.x * 0.6, y, from.y + out.y * 0.6) if k.begins_with("cliff") else Vector3(from.x, y + (0.0 if k == "hill" else 0.3), from.y), Vector3(go.x, 0, go.y), Vector3(-out.x, 2.0, -out.y) if k.begins_with("cliff") else Vector3.ZERO]
	return []
## One blow against knights, picture by picture: --act light|heavy, --third for the view over the shoulder, --every N.
func _duel() -> void:
	var p := w.player; p.control = false; w.hud.visible = o_hud(); p.view.first_person = not a.has("third"); p.view.own_blend = float(p.view.first_person); p.weapon = 1; p.pos = w.terrain.at(Vector2(68, 48)); p.yaw = -1.6; p.body_yaw = -1.6; p.pitch = -0.06; p.view.dist = 3.4; var s := Net.sim; s.clock = 0.42; w.sky.clock = 0.42
	var f := Vector2(-sin(p.yaw), -cos(p.yaw)); var r := Vector2(f.y, -f.x); var i := 0
	for q in [["raider", 2.3, 0.1], ["champion", 5.0, -1.9], ["raider", 5.6, 1.8], ["duelist", 8.0, 0.6]]: var e := s.spawn("enemy", p.p2() + f * q[1] + r * q[2], q[0]); e.house = 1; e.hp = 20.0 if q[1] < 3.0 and a.has("kill") else 9999.0; e.maxhp = maxf(e.hp, 100.0); e.yaw = p.yaw + PI
	for k in 26: await get_tree().process_frame; if a.has("clock"): print("T %d %d ms" % [k, Time.get_ticks_msec()])
	p.blade.attack(a.get("act", "heavy") == "heavy"); var every := int(a.get("every", 2))
	for k in int(a.get("frames", 24)):
		await RenderingServer.frame_post_draw
		if k % every == 0: get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % i); i += 1
	print("SHOT duel"); get_tree().quit()
func _smite() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; var c := _flat(s); var only := String(a.get("only", "")).split(",", false); var out := String(a.out).trim_suffix(".png")
	var b := s.join(2, "Benjamin"); b.guise = Look.any(8); Settings.profile.look = Look.to_text(Look.any(3)); w.looks[2] = b.guise; w.ents.dress(w.my_id); p.control = true; var air := [Vector3.ZERO, false]
	var step := func(sec: float) -> void:   # the friend's own machine is not here, so he is flown as it would
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.35; b.stamp = s.time; var dt := get_process_delta_time(); if air[1]: air[0].y -= Player.G * dt; b.pos += air[0] * dt; b.anim = Figures.TUMBLE; var g := w.terrain.height(b.pos.x, b.pos.z); if b.pos.y < g: b.pos.y = g; air[1] = false; b.anim = 0
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT smite ", n)
	var view := func(from: Vector3, to: Vector3, lens := 45.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = lens; cam.look_at_from_position(from, to)
	var meet := func(yaw: float) -> void: p.unbind(); p.weapon = Figures.JAWBONE; p.pos = w.terrain.at(c); p.vel = Vector3.ZERO; p.yaw = yaw; p.body_yaw = yaw; p.pitch = -0.08; b.yaw = yaw + PI; b.anim = 0; air[1] = false; s.parts.jawbone._rest.clear(); s.parts.jawbone._swung.clear(); s.parts.carry.chain.clear(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); w.tv.update(p.pos, 0.0)
	for i in 3: Stage.put(s, "wall", Vector2i((c / Data.TILE).floor()) + Vector2i(4, i - 1))   # bulwarks
	for q: Factory.B in s.fac.all.values(): if q.type == "wall" and not w.fac.all.has(q.id): w.placed([q.id, q.type, q.pos, q.rot, q.hp, "", ""], false)
	await step.call(1.5); var f := w.feature("jawbone")
	if only.is_empty() or "swing" in only:
		await meet.call(-PI * 0.5); b.pos = w.terrain.at(c + Vector2(1.2, -1.6)); var e := s.spawn("enemy", c + Vector2(2.4, 0.5), "raider"); e.house = 1; e.hp = 400.0; e.maxhp = 400.0; e.yaw = PI * 0.5; e.cd = 9.0; w.ents.dress(2)
		view.call(p.pos + Vector3(3.2, 2.6, 8.4), p.pos + Vector3(3.6, 1.5, 0)); await step.call(0.6); f.press(); await step.call(0.14); await snap.call("wind"); await step.call(0.14); f.release(); air[0] = Vector3(14 * 0.6, 8, -14 * 0.8) * Vector3(0.45, 1, 0.45); air[1] = true; b.pos = w.terrain.at(Vector2(b.pos.x, b.pos.z)) + Vector3.UP * 0.1   # nearer, so that all stay in the picture
		for i in 5: await snap.call("swing_%d" % i); await step.call(0.1)
		s.ents.erase(e.id); await step.call(0.5)
	if only.is_empty() or "eyes" in only:
		await meet.call(PI * 0.5); b.pos = w.terrain.at(c + Vector2(-2.1, 0)); w.hud.visible = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; await step.call(1.0); await snap.call("eyes_hold"); f.press(); var was := 0.0
		for q in [0.12, 0.24, 0.30, 0.36, 0.48]:
			await step.call(q - was); was = q; if q == 0.30: air[0] = Vector3(-14, 8, 0); air[1] = true
			await snap.call("eyes_%d" % roundi(q * 100))
		f.release(); w.hud.visible = false; await step.call(1.2)
	if only.is_empty() or "parry" in only:
		await meet.call(PI * 0.5); p.weapon = 1; b.pos = w.terrain.at(c + Vector2(-2.0, 0)); view.call(p.pos + Vector3(-2.4, 3.0, -7.0), p.pos + Vector3(-2.6, 1.4, 0)); b.anim = Figures.JAWBONE << 5; await step.call(0.8); b.anim = Figures.SMITE | Figures.JAWBONE << 5; await step.call(0.16); p.rmb = true; await step.call(0.12); s.request(2, "smite", [b.yaw, [w.my_id], []]); air[0] = Vector3(-7, 8, 0); air[1] = true
		for i in 3: await snap.call("parry_%d" % i); await step.call(0.13)
		p.rmb = false; await step.call(1.0)
	if only.is_empty() or "fly" in only:
		for own in [true, false]:
			await meet.call(PI * 0.5); b.pos = w.terrain.at(c + Vector2(-2.0, 0)); b.anim = Figures.JAWBONE << 5; w.hud.visible = true; p.camera_owned = true; p.view.first_person = own; p.view.own_blend = float(own); p.view.dist = 5.0; await step.call(0.8); b.anim = Figures.SMITE | Figures.JAWBONE << 5; await step.call(0.28); s.request(2, "smite", [b.yaw, [w.my_id], []]); await step.call(0.1)
			for i in 3: await snap.call("%s_%d" % ["fly_eyes" if own else "fly", i]); await step.call(0.2)
			await step.call(1.2)
	get_tree().quit()
## `--shot linen`: a fallen friend on the grass, on your shoulder, called forth beside a bed, in linen from all sides, and yourself as a body from above. `--who 3,8`, `--only`.
func _linen() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := _flat(s); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); var who := String(a.get("who", "3,8")).split_floats(","); s.worm_cd = 1e9; s.raid_t = 1e9; var me: Sim.P = s.players[w.my_id]
	Settings.profile.look = Look.to_text(Look.any(int(who[0]))); w.ents.dress(w.my_id); var b := s.join(2, "Benjamin"); b.guise = Look.any(int(who[1])); w.looks[2] = b.guise
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.17; b.stamp = s.time; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void:
		if only and not n in only: return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT linen ", n)
	var view := func(from: Vector3, to: Vector3, lens := 40.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = lens; cam.look_at_from_position(from, to)
	var bed := Factory.tile(w.terrain.at(c)) + Vector2i(1, -1); s.fac.add("bed", bed, 0)
	for q: Factory.B in s.fac.all.values(): if q.type == "bed" and not w.fac.all.has(q.id): w.placed([q.id, q.type, q.pos, q.rot, q.hp, "", ""], false)
	p.control = true; p.pos = w.terrain.at(c + Vector2(-14, 0)); p.yaw = -PI * 0.5; p.body_yaw = p.yaw; p.pitch = -0.75; p.weapon = 0; b.pos = w.terrain.at(c + Vector2(-12.4, 0.2)); b.yaw = 0.6; b.pack = {plate = 8}; w.tv.update(p.pos, 0.0); await step.call(1.0); s.harm.kill_player(b); w.hud.visible = false; view.call(b.pos + Vector3(1.6, 3.0, 2.6), b.pos); await step.call(3.5); await snap.call("body")
	w.hud.visible = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; await step.call(0.8); await snap.call("aim"); _key(KEY_ALT, true); await step.call(4.0); await snap.call("raise"); _key(KEY_ALT, false); await step.call(0.3)
	p.deeds.command("use"); _key(KEY_W, true); await step.call(1.0); w.hud.visible = false; view.call(p.pos + Vector3(0.5, 2.4, 4.0), p.pos + Vector3.UP * 0.9); await step.call(0.03); await snap.call("bear"); _key(KEY_W, false)
	p.pos = w.terrain.at(c + Vector2(0, 0.5)); await step.call(0.4); _key(KEY_ALT, true); await step.call(1.0); w.hud.visible = true; view.call(p.pos + Vector3(-2.2, 1.5, 3.6), p.pos + Vector3(0.6, 0.7, 0), 45.0); await step.call(0.1); await snap.call("kneel"); p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0
	var late := t + 4.0; while b.dead > 0.0 and t < late: await step.call(0.05)
	_key(KEY_ALT, false); b.anim = Figures.KNEEL; w.hud.visible = false; view.call(b.pos + Vector3(2.4, 1.5, 3.4), b.pos + Vector3.UP * 0.8); await step.call(0.4); await snap.call("rise"); b.anim = 0; b.pos = w.terrain.at(c + Vector2(-5, 5)); b.yaw = 0.0; b.look = 0.0; p.pos = w.terrain.at(c + Vector2(-5, -9)); await step.call(1.2)
	for q in [["front", 0.35, 3.2, 40.0], ["back", PI + 0.35, 3.2, 40.0], ["head", 0.3, 1.5, 34.0], ["far_front", 0.0, 10.0, 60.0], ["far_back", PI, 10.0, 60.0]]:
		var d: Vector3 = Vector3(-sin(q[1]), 0.0, -cos(q[1])) * q[2]; var up: float = 1.62 if q[0] == "head" else 0.95; view.call(b.pos + d + Vector3.UP * (up + 0.35), b.pos + Vector3.UP * up, q[3]); await step.call(0.4); await snap.call(q[0])
	p.pos = w.terrain.at(c + Vector2(-9, 0)); p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.yaw = 0.4; b.pos = w.terrain.at(c + Vector2(-9, 6)); w.hud.visible = true; await step.call(0.5); s.harm.kill_player(me); await step.call(2.6); await snap.call("own"); p.deeds.command("use"); await step.call(0.3); await snap.call("woke"); get_tree().quit()
func _sold() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; var c := _flat(s); var who := String(a.get("who", "3,8")).split_floats(","); var only := String(a.get("only", "")).split(",", false)
	var b := s.join(2, "Benjamin"); b.guise = Look.any(int(who[1])); Settings.profile.look = Look.to_text(Look.any(int(who[0]))); w.looks[2] = b.guise; w.ents.dress(w.my_id); var f: Feature = w.feature("carry")
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	var wait := func(sec: float) -> void:   # nobody looks until the last moment
		var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.35; b.stamp = s.time; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n); print("SHOT sold ", n)
	var view := func(from: Vector3, to: Vector3, lens := 40.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = lens; cam.look_at_from_position(from, to)
	var eyes := func(on: bool, pitch: float) -> void: p.camera_owned = on; p.view.first_person = on; p.pitch = pitch
	var meet := func(at: Vector2, yaw: float) -> void:
		s.seats.let_go(b); s.seats.let_go(s.players[w.my_id]); p.unbind(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); f.rest.clear(); s.parts.carry.chain.clear(); f.chain.clear(); p.pos = w.terrain.at(at); p.vel = Vector3.ZERO; p.yaw = yaw; p.body_yaw = yaw; b.pos = w.terrain.at(at + Vector2(-sin(yaw), -cos(yaw)) * 1.4); b.yaw = yaw; b.anim = 0; w.tv.update(p.pos, 0.0); await wait.call(0.8)
	p.control = true; await wait.call(2.0)
	if want.call("carry") or want.call("throw"):
		await meet.call(c + Vector2(-6, -8), -PI * 0.5); w.ents.dress(2); w.hud.visible = true; eyes.call(true, -0.1); await wait.call(0.6); await snap.call("offer"); w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; f.take_up(2, "lift", Data.CARRY.pace); _key(KEY_W, true); await wait.call(0.9)
		for q in [["side", 0.0], ["front", 2.3], ["back", -2.0]]:
			var d := Vector3(sin(q[1]), 0.12, cos(q[1])) * 4.2; view.call(p.pos + d + Vector3.UP, p.pos + Vector3.UP * 1.05); await get_tree().process_frame; view.call(p.pos + d + Vector3.UP, p.pos + Vector3.UP * 1.05); await snap.call("carry_" + q[0])
		eyes.call(true, -0.08); await wait.call(0.4); await snap.call("carry_eyes"); p.pitch = -0.7; await wait.call(0.3); await snap.call("carry_down"); eyes.call(false, -0.1); w.hud.visible = true; p.camera_owned = true; await wait.call(0.4); await snap.call("carry_play"); w.hud.visible = false; _key(KEY_W, false); await wait.call(0.3)
		var from := p.pos; view.call(from + Vector3(2.5, 1.8, 7.5), from + Vector3(2.5, 1.4, 0), 50.0); f._throw(2); for i in 4: await wait.call(0.2); await snap.call("throw_%d" % i)
	if want.call("bar"):
		await meet.call(c + Vector2(-6, 8), -PI * 0.5); s.request(2, "lift", [w.my_id]); b.anim = Figures.CARRY; w.hud.visible = true; await wait.call(0.6); for i in 3: p.deeds.command("jump"); await wait.call(0.1)
		eyes.call(true, -0.15); p.view.first_person = false; p.view.dist = 4.4; await wait.call(0.6); await snap.call("bar"); eyes.call(true, 0.0); await wait.call(0.4); await snap.call("bar_eyes"); w.hud.visible = false; view.call(p.pos + Vector3(2.0, 0.6, 3.4), p.pos + Vector3.DOWN * 0.4); await get_tree().process_frame; await snap.call("bar_side"); s.seats.let_go(s.players[w.my_id])
	if want.call("float"):
		await meet.call(c + Vector2(1, 4), 0.0); p.camera_owned = false; p.view.first_person = false; var bend := w.terrain.at((c / Data.TILE).floor() * Data.TILE + Vector2(15, 1)); var o := bend - Vector3(9, 0, 0)
		p.pos = w.terrain.at(Vector2(o.x, o.z)) + Vector3.UP * 0.4; p.yaw = -PI * 0.5; f._into(true); view.call(bend + Vector3(-1.5, 5.0, 4.5), bend, 45.0)
		for i in 6: await wait.call(0.5 if i else 1.2); await snap.call("float_%d" % i)
		p.pos = w.terrain.at(Vector2(o.x, o.z)) + Vector3.UP * 0.4; f.drift = null; p.unbind(); f._into(true); view.call(o + Vector3(3.5, 0.9, 3.0), o + Vector3(3.5, 0.3, 0)); await wait.call(0.9); await snap.call("float_low"); eyes.call(true, -0.1); w.hud.visible = true; await wait.call(0.7); await snap.call("float_eyes"); eyes.call(false, -0.3); p.camera_owned = true; await wait.call(0.6); await snap.call("float_play")
	if want.call("burrow"):   # in and out, by the two views of whoever floats and by the eyes of somebody beside it
		var line := (c / Data.TILE).floor() + Vector2(0, -4); var mid := func(x: float) -> Vector3: return w.terrain.at((line + Vector2(x, 0.5)) * Data.TILE)
		await meet.call(c + Vector2(0, 3), 0.0)
		for q in ["own", "back", "other"]:
			for end in ["in", "out"]:
				var at: Vector3 = mid.call(-5.6 if end == "in" else -2.4); var stop: Vector3 = mid.call(-0.5 if end == "in" else 4.5); f.drift = null; p.unbind(); s.seats.let_go(b); var way: Drift = null; var n := 0
				if q == "other": p.pos = mid.call(-0.5 if end == "in" else 4.5) + Vector3(0, 0, 4.5); eyes.call(true, -0.3); p.yaw = 0.0; b.pos = at; b.anim = Figures.FLOAT; b.yaw = -PI * 0.5; await wait.call(1.0); way = Drift.start(w.fac, Vector2(at.x, at.z))
				else: b.pos = w.terrain.at(c + Vector2(-12, 9)); p.pos = at + Vector3.UP * 0.4; p.yaw = -PI * 0.5; eyes.call(q == "own", -0.15); p.camera_owned = true; await wait.call(0.6); f._into(true)
				while n < 9:
					var x: float = way.at.x if way else p.pos.x; var near := x > stop.x - 2.2; RenderingServer.render_loop_enabled = near; b.stamp = s.time; await get_tree().process_frame
					if way: way.step(1.0 / 30.0, Vector2.RIGHT); var g := w.terrain.height(way.at.x, way.at.y); b.pos = Vector3(way.at.x, lerpf(b.pos.y, g - 2.5 if way.under else g + 0.3, 1.0 - exp(-20.0 / 30.0)), way.at.y); b.anim = Figures.FLOAT
					if near and Engine.get_process_frames() % 3 == 0: await snap.call("%s_%s_%d" % [q, end, n]); n += 1
				RenderingServer.render_loop_enabled = true
	get_tree().quit()
