extends CrewScene
## The host drives a harvester, a wheel of eyes and a serpent, one after the other. The guest climbs on beside each of them with E, sits on
## its place for ten seconds, strikes a raider from the harvester, leaps from the wheel and is shaken off the serpent, unless they will not have it.

var toasts := []
func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _said(what: String) -> bool: return toasts.any(func(q): return what in q)
## How far somebody is drawn from their place on `id`, as it is drawn on this machine.
func _off(b, who: int, id: int, seat: int) -> float: return (b.w.ents.seat_at(id, seat) as Transform3D).origin.distance_to(b.w.ents.people[who].at)

func host(b) -> void:
	Net.message.connect(_hear); var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]
	# a harvester
	var h: Sim.Ent = s.spawn("harvester", p.p2() + Vector2(-9, 0)); h.maxhp = 600.0; h.hp = 600.0; await b.until(func(): return b.w.ents.view.has(h.id), 3, "the harvester"); await b.wait(0.3); await b.walk_to(h.pos, 7.0); await b.press(KEY_E); b.ok(p.vehicle == h.id, "at the wheel"); b.mark("harvester"); await b.wait_mark("sits", 15)
	var from := h.pos; await _rides(b, g, h.id, 10.0, func(): b.key(KEY_W, true)); b.key(KEY_W, false); b.ok(h.pos.distance_to(from) > 40.0, "%.0f m with it" % h.pos.distance_to(from)); await b.until(func(): return absf(p.vspd) < 0.1, 5, "it to stand"); await b.wait(0.5)
	var seat: Vector3 = b.w.ents.people[g].at; var side := Vector2(cos(h.yaw), -sin(h.yaw)); var foe: Sim.Ent = s.spawn("enemy", Vector2(seat.x, seat.z) + side * 2.2, "raider"); foe.maxhp = 60.0; foe.hp = 60.0; foe.cd = 1e9; var there := foe.pos; b.mark("raider")
	await b.until(func(): foe.pos = there; return foe.hp < 60.0, 8, "the guest's sword"); b.ok(q.on == h.id, "struck from the seat: %.0f of 60" % foe.hp); s.ents.erase(foe.id); await b.wait_mark("off", 8); await b.press(KEY_E); s.ents.erase(h.id)
	# a wheel of eyes
	var o: Sim.Ent = s.spawn("thopter", p.p2() + Vector2(0, 9)); o.maxhp = 300.0; o.hp = 300.0; o.y = s.terrain.height(o.pos.x, o.pos.y); o.state = "idle"; await b.until(func(): return b.w.ents.view.has(o.id), 3, "the wheel of eyes"); await b.wait(0.3); await b.walk_to(o.pos, 5.0); await b.press(KEY_E); b.ok(p.vehicle == o.id, "in the wheel of eyes"); b.mark("thopter"); await b.wait_mark("sits", 15)
	var high := [0.0]; await _rides(b, g, o.id, 10.0, func(): var up := p.vy - s.terrain.height(p.vpos.x, p.vpos.y); high[0] = maxf(high[0], up); b.key(KEY_SPACE, up < 22.0); b.key(KEY_W, up > 6.0)); b.key(KEY_SPACE, false); b.ok(high[0] > 20.0, "up to %.0f m" % high[0]); b.mark("leap"); await b.wait_mark("leapt", 8); b.key(KEY_W, false); await b.press(KEY_E); await b.wait(0.3); s.ents.erase(o.id)
	# a serpent
	s.techs.hooks = true; s.gear["*"] = ["hooks"]; var c := Data.erg_center(0); await b.put_at(c); var w: Sim.Ent = s.spawn_worm(c); w.pos = c; w.state = "circle"; w.t = 0.0; w.yaw = atan2(-c.x, -c.y); p.yaw = w.yaw;   # away from the plateau, which it cannot enter
	await b.until(func(): return b.w.ents.view.has(w.id), 3, "the serpent"); Net.send("mount", [w.id]); await b.until(func(): return p.worm == w.id, 3, "its back"); b.key(KEY_S, true)
	await b.wait(1.0); b.keep("way", [p.vpos, p.vyaw]); b.mark("worm"); await b.wait_mark("sits", 25); await _rides(b, g, w.id, 10.0, func(): p.yaw += 0.15 * b.w.passed); b.ok(b.w.ents.view[w.id].spd < Data.VILLAGE.slow, "held back"); b.key(KEY_S, false); await b.wait(0.5)
	await b.until(func(): p.yaw = p.vyaw + 1.5; return q.on == 0, 8, "a hard turn to throw them"); await b.until(func(): return _said("shook"), 3, "the line about it"); b.ok(p.worm == w.id, "still on it"); b.key(KEY_S, true); await b.wait_mark("landed", 10)
	await b.until(func(): p.yaw = atan2(-p.vpos.x, -p.vpos.y); return absf(angle_difference(p.vyaw, p.yaw)) < 0.05 and b.w.ents.view[w.id].spd < Data.VILLAGE.slow, 8, "it to go straight on, slowly"); b.keep("way2", [p.vpos, p.vyaw]); b.mark("again"); await b.wait_mark("sits", 25); b.key(KEY_S, false); await b.until(func(): return not q.fair, 3, "the guest to opt out"); var t0: float = b.t; await b.until(func(): p.yaw = p.vyaw + 1.5; return b.t - t0 > 5.0, 8, "another hard turn"); b.ok(q.on == w.id, "who will not have it stays"); b.mark("stays")
## Ten seconds on it, seen from here.
func _rides(b, g: int, id: int, secs: float, drive: Callable) -> void:
	await b.until(func(): return b.w.ents.people[g].on == id, 3, "the guest to be seen on it"); await b.wait(0.4); var far := [0.0]; var t0: float = b.t; var q: Sim.P = b.sim.players[g]
	await b.until(func(): drive.call(); far[0] = maxf(far[0], _off(b, g, id, q.seat)); return b.t - t0 > secs or q.on != id, secs + 5.0, "ten seconds"); b.ok(q.on == id and far[0] < 1.5, "the guest sits there: %.3f m off at most" % far[0]); b.mark("driven")

func guest(b) -> void:
	Net.message.connect(_hear); var p: Player = b.w.player
	await b.wait_mark("harvester", 20); await _climb(b, "harvester"); await _sits(b, 0.1); await b.wait_mark("raider", 15); p.weapon = 1; await b.wait(0.6); var id := p.on; var foes: Array = b.w.ents.view.values().filter(func(e): return e.kind == "enemy"); if not b.ok(foes.size() == 1, "one raider beside it"): return
	for i in 4:
		if not b.w.ents.view.has(foes[0].id) or b.w.ents.view[foes[0].id].hp < 1.0: break
		await b.look_at(b.w.terrain.at(foes[0].pos) + Vector3.UP); await b.click(); await b.wait(0.8)
	b.ok(p.on == id, "still on the seat"); await b.press(KEY_E); b.ok(p.on == 0, "off"); await b.until(func(): return p.grounded, 4, "the ground"); b.mark("off")
	await b.wait_mark("thopter", 25); await _climb(b, "thopter"); await _sits(b, 0.1); await b.wait_mark("leap", 5); var was: float = b.w.feature("village")._vel.length(); await b.press(KEY_E); await b.get_tree().process_frame; var now := Vector2(p.vel.x, p.vel.z).length(); b.ok(p.on == 0 and was > 15.0 and now > was * 0.7, "leaps with %.1f of %.1f m/s" % [now, was]); b.mark("leapt"); await b.until(func(): return p.grounded, 8, "the ground"); b.ok(not p.dead, "alive")
	await b.wait_mark("worm", 30); await _flank(b, "way"); await _climb(b, "worm"); await _sits(b, 0.1); await b.until(func(): return p.on == 0, 15, "to be thrown"); b.ok(p.tumbling, "through the air"); await b.wait(0.1); b.ok("shook you off" in p.target.get("text", ""), "and told by whom: %s" % p.target.get("text", "")); await b.until(func(): return _said("shook"), 3, "the line about it"); await b.until(func(): return p.grounded and not p.tumbling, 8, "the ground"); b.mark("landed")
	await b.wait_mark("again", 10); await _flank(b, "way2"); await _climb(b, "worm"); Settings.v.pranked = false; Settings.fair.emit(); await b.wait_mark("stays", 20); b.ok(p.on != 0, "nothing throws who will not have it"); Settings.v.pranked = true; Settings.fair.emit()
## Beside the way the serpent takes, ahead of it.
func _flank(b, name: String) -> void: var l: Array = b.kept(name); var f := Vector2(-sin(l[1]), -cos(l[1])); await b.put_at(l[0] + f * 45.0 + Vector2(-f.y, f.x) * 8.0)
func _climb(b, kind: String) -> void:
	var p: Player = b.w.player; await b.until(func(): return b.w.ents.view.values().any(func(e): return e.kind == kind and e.driver == b.friend()), 5, "somebody at the reins"); var e: Dictionary = b.w.ents.view.values().filter(func(x): return x.kind == kind and x.driver == b.friend())[0]
	if kind != "worm": await b.walk_to(e.pos, 7.0 if kind == "harvester" else 6.0)
	await b.until(func(): return p.target.get("use", "") == "along", 15, "the word beside it"); b.ok(p.target.text == "Ride along", "\"%s\"" % p.target.text); await b.press(KEY_E); b.ok(p.on == e.id, "on it at once: %d" % p.on); await b.wait(0.5); b.ok(p.on == e.id, "and the host has it so"); b.mark("sits")
func _sits(b, most: float) -> void:
	var p: Player = b.w.player; var id := p.on; var seat := p.seat; await b.wait(0.6); var far := [0.0, 0.0]; await b.until(func(): if p.on == id: far[0] = maxf(far[0], _off(b, b.w.my_id, id, seat)); far[1] = maxf(far[1], p.pos.distance_to((b.w.ents.seat_at(id, seat) as Transform3D).origin)); return b.heard("driven"), 25, "ten seconds")
	await b.wait_mark("driven"); b.ok(p.on == id and far[0] < most and far[1] < most, "on the seat all the way: body %.3f, eyes %.3f m off at most" % far)
