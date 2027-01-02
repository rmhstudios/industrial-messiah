extends CrewScene
## The host drives a harvester, then a wheel of eyes. The guest climbs on beside each of them with E, sits there for ten seconds, strikes a
## raider from the harvester and leaps from the wheel. At any moment of the driver's clock both machines have the seat at the same place.
## Behind a serpent's rider: behind.gd.

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]
	# a harvester
	var h: Sim.Ent = s.spawn("harvester", p.p2() + Vector2(-9, 0)); h.maxhp = 600.0; h.hp = 600.0; await b.until(func(): return b.w.ents.view.has(h.id), 3, "the harvester"); await b.wait(0.3); await b.walk_to(h.pos, 7.0); await b.press(KEY_E); b.ok(p.vehicle == h.id, "at the wheel"); b.mark("harvester"); await b.wait_mark("sits", 15)
	var from := h.pos; await _rides(b, g, h.id, func(): b.key(KEY_W, true)); b.key(KEY_W, false); b.ok(h.pos.distance_to(from) > 40.0, "%.0f m with it" % h.pos.distance_to(from)); await b.until(func(): return absf(p.vspd) < 0.1, 5, "it to stand"); await b.wait(0.5)
	var seat: Vector3 = b.w.ents.people[g].at; var side := Vector2(cos(h.yaw), -sin(h.yaw)); var foe: Sim.Ent = s.spawn("enemy", Vector2(seat.x, seat.z) + side * 2.2, "raider"); foe.maxhp = 60.0; foe.hp = 60.0; foe.cd = 1e9; var there := foe.pos; b.mark("raider")
	await b.until(func(): foe.pos = there; return foe.hp < 60.0, 8, "the guest's sword"); b.ok(q.on == h.id, "struck from the seat: %.0f of 60" % foe.hp); s.ents.erase(foe.id); await b.wait_mark("off", 8); _same(b, 0.3); await b.press(KEY_E); s.ents.erase(h.id)
	# a wheel of eyes
	var o: Sim.Ent = s.spawn("thopter", p.p2() + Vector2(0, 9)); o.maxhp = 300.0; o.hp = 300.0; o.y = s.terrain.height(o.pos.x, o.pos.y); o.state = "idle"; await b.until(func(): return b.w.ents.view.has(o.id), 3, "the wheel of eyes"); await b.wait(0.3); await b.walk_to(o.pos, 5.0); await b.press(KEY_E); b.ok(p.vehicle == o.id, "in the wheel of eyes"); b.mark("thopter"); await b.wait_mark("sits", 15)
	var high := [0.0]; await _rides(b, g, o.id, func(): var up := p.vy - s.terrain.height(p.vpos.x, p.vpos.y); high[0] = maxf(high[0], up); b.key(KEY_SPACE, up < 22.0); b.key(KEY_W, up > 6.0)); b.key(KEY_SPACE, false); b.ok(high[0] > 20.0, "up to %.0f m" % high[0]); b.mark("leap"); await b.wait_mark("leapt", 8); b.key(KEY_W, false); _same(b, 0.8, 6.0); await b.press(KEY_E); await b.wait(0.3); s.ents.erase(o.id)
## Ten seconds on it. Where the seat is on this machine, by the clock of whoever drives.
var _own := []
func _rides(b, g: int, id: int, drive: Callable) -> void:
	await b.until(func(): return b.w.ents.people[g].on == id, 3, "the guest to be seen on it"); await b.wait(0.4); _own.clear(); var t0: float = b.t; var q: Sim.P = b.sim.players[g]; var p: Player = b.w.player
	await b.until(func():
		drive.call(); if q.on == id: _own.append([p.clock, b.w.ents.people[g].at])
		return b.t - t0 > 10.0 or q.on != id, 15, "ten seconds"); b.ok(q.on == id, "the guest sits there"); b.mark("driven")
## Where the driver saw them, and where they were themselves at that moment. `blind`: the limit for pictures in which they heard nothing from the
## driver, see `silences`. A wheel of eyes flies 40 m/s, so it is further off then.
func _same(b, most: float, blind := 1.5) -> void:
	var seen: Array = b.kept("rode"); var far := 0.0; var gap := 0.0; var gaps := 0; var n := 0; var i := 0; var way := 0.0
	for r: Array in seen:
		while i < _own.size() - 2 and _own[i + 1][0] < r[0]: i += 1
		var u: Array = _own[i]; var v: Array = _own[i + 1]; if r[0] < u[0] or r[0] > v[0]: continue
		n += 1; var d := (u[1] as Vector3).lerp(v[1], inverse_lerp(u[0], v[0], r[0])).distance_to(r[1]); if r[2]: gap = maxf(gap, d); gaps += 1; continue
		far = maxf(far, d)
	for k in _own.size() - 1: way += _own[k][1].distance_to(_own[k + 1][1])
	b.ok(n > 200 and far < most and gap < blind and gaps * 10 <= n, "over %.0f m they sat where the driver sees them: %.2f m off at most in %d pictures. Where they heard nothing: %.2f m, %d pictures" % [way, far, n, gap, gaps])

func guest(b) -> void:
	var p: Player = b.w.player
	await b.wait_mark("harvester", 20); await _climb(b, "harvester"); await _sits(b); await b.wait_mark("raider", 15); p.weapon = 1; await b.wait(0.6); var id := p.on; var foes: Array = b.w.ents.view.values().filter(func(e): return e.kind == "enemy"); if not b.ok(foes.size() == 1, "one raider beside it"): return
	for i in 4:
		if not b.w.ents.view.has(foes[0].id) or b.w.ents.view[foes[0].id].hp < 1.0: break
		await b.look_at(b.w.terrain.at(foes[0].pos) + Vector3.UP); await b.click(); await b.wait(0.8)
	b.ok(p.on == id, "still on the seat"); await b.press(KEY_E); b.ok(p.on == 0, "off"); await b.until(func(): return p.grounded, 4, "the ground"); b.mark("off")
	await b.wait_mark("thopter", 25); await _climb(b, "thopter"); await _sits(b); await b.wait_mark("leap", 5); var was: float = b.w.feature("village")._vel.length(); await b.press(KEY_E); await b.get_tree().process_frame; var speed := Vector2(p.vel.x, p.vel.z).length(); b.ok(p.on == 0 and was > 15.0 and speed > was * 0.7, "leaps with %.1f of %.1f m/s" % [speed, was]); b.mark("leapt"); await b.until(func(): return p.grounded, 8, "the ground"); b.ok(not p.dead, "alive")
func _climb(b, kind: String) -> void:
	var p: Player = b.w.player; await b.until(func(): return b.w.ents.view.values().any(func(ent): return ent.kind == kind and ent.driver == b.friend()), 5, "somebody at the reins"); var e: Dictionary = b.w.ents.view.values().filter(func(x): return x.kind == kind and x.driver == b.friend())[0]
	if kind != "worm": await b.walk_to(e.pos, 7.0 if kind == "harvester" else 6.0)
	await b.until(func(): return p.target.get("use", "") == "along", 15, "the word beside it"); b.ok(p.target.text == "Ride along", "\"%s\"" % p.target.text); await b.press(KEY_E); b.ok(p.on == e.id, "on it at once: %d" % p.on); await b.wait(0.5); b.ok(p.on == e.id, "and the host has it so"); b.mark("sits")
func _sits(b) -> void:
	var p: Player = b.w.player; var id := p.on; var seen := []; var silent := silences(b.friend()); await b.wait(0.6)
	await b.until(func():
		if p.on == id: seen.append([b.w.ents.people[b.friend()].beat.t, p.pos, now()])
		return b.heard("driven"), 25, "ten seconds"); await b.wait_mark("driven"); for r in seen: r[2] = silent.call(r[2])
	b.keep("rode", seen); b.ok(p.on == id, "on the seat all the way")
