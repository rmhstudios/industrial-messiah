extends "res://tests/crew/along.gd"
## The host flies a great eagle, the guest rides on its back and leaps off. Then the eagle seizes the guest from the ground, bears them away and
## lets go. At any moment of the pilot's clock both machines have the guest at the same place, and the guest lands unhurt.

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]; var f = b.w.feature("wings"); s.worm_cd = 1e9; s.raid_t = 1e9
	var e: Sim.Ent = s.spawn("eagle", p.p2() + Vector2(0, 9)); e.maxhp = 260.0; e.hp = 260.0; e.y = s.terrain.height(e.pos.x, e.pos.y); e.state = "idle"; await b.until(func(): return b.w.ents.view.has(e.id), 3, "the eagle"); await b.wait(0.3); await b.walk_to(e.pos, 5.0); await b.press(KEY_E); b.ok(p.vehicle == e.id, "on the eagle"); b.mark("eagle"); await b.wait_mark("sits", 15)
	var high := [0.0]; await _rides(b, g, e.id, _circle.bind(b, high, 22.0)); b.ok(high[0] > 15.0, "up to %.0f m" % high[0]); b.mark("leap"); await b.wait_mark("leapt", 8); b.key(KEY_SPACE, false); b.key(KEY_W, false); _same(b, 1.0, 6.0)
	await _land(b, e.id); await b.press(KEY_E); b.ok(p.vehicle == 0, "landed and off"); b.mark("landed"); await b.wait_mark("here", 40)
	# the claws
	await b.walk_to(e.pos, 5.0); await b.press(KEY_E); b.ok(p.vehicle == e.id, "on it again"); await b.wait(0.4); var to: Vector3 = b.w.ents.people[g].at - Vector3(e.pos.x, 0, e.pos.y); p.yaw = atan2(-to.x, -to.z); await b.wait(1.0); b.mouse(true); b.key(KEY_SPACE, true); await b.until(func(): return f.mine == -g, 6, "the claws to close"); b.mouse(false); b.ok(b.w.ents.people[g].on == e.id, "seized, seen at once"); await b.until(func(): return q.on == e.id, 2, "the host to have it"); b.mark("seized")
	high[0] = 0.0; await _bears(b, g, e.id, _circle.bind(b, high, 16.0)); await b.wait(0.5); await b.click(); b.ok(f.mine == 0 and b.w.ents.people[g].on == 0, "let go, seen at once"); b.key(KEY_SPACE, false); b.key(KEY_W, false); await b.wait_mark("down", 12); _same(b, 1.0, 6.0); await _land(b, e.id); await b.press(KEY_E); s.ents.erase(e.id)
## As `_rides`, but shorter: nobody has to hang there for longer than CARRY.most.
func _bears(b, g: int, id: int, drive: Callable) -> void:
	await b.wait(0.4); _own.clear(); var t0: float = b.t; var q: Sim.P = b.sim.players[g]; var p: Player = b.w.player
	await b.until(func():
		drive.call(); if q.on == id: _own.append([p.clock, b.w.ents.people[g].at])
		return b.t - t0 > 5.5 or q.on != id, 8, "five seconds"); b.ok(q.on == id, "the guest hangs there"); b.mark("driven")
## Round and round, up to that height, so that nobody leaves the land.
func _circle(b, high: Array, to: float) -> void:
	var p: Player = b.w.player; var up: float = p.vy - b.sim.terrain.height(p.vpos.x, p.vpos.y); high[0] = maxf(high[0], up); p.yaw += b.get_process_delta_time() * 0.35; p.pitch = 0.05; b.key(KEY_SPACE, up < to); b.key(KEY_W, up > 6.0)
func _land(b, id: int) -> void: b.w.player.pitch = -0.1; b.key(KEY_S, true); await b.until(func(): return b.w.ents.view[id].get("stands", false), 30, "the ground"); b.key(KEY_S, false)

func guest(b) -> void:
	var p: Player = b.w.player; var f = b.w.feature("wings"); await b.wait_mark("eagle", 25); await _climb(b, "eagle"); await _sits(b); b.ok(b.w.ents.people[b.w.my_id].act == Figures.SIT, "sits there"); await b.wait_mark("leap", 5); await b.press(KEY_E); b.ok(p.on == 0, "leaps"); b.mark("leapt"); await b.until(func(): return p.grounded, 12, "the ground")
	await b.wait_mark("landed", 40); var e: Dictionary = b.w.ents.view.values().filter(func(x): return x.kind == "eagle")[0]; await b.walk_to(e.pos, 5.2, 60.0); var hp: float = b.w.my_stat()[Rows.Crew.HP]; b.mark("here"); await b.wait_mark("seized", 25); b.ok(p.on == e.id and p.seat == Data.CLAWS.seat and p.bound, "in the claws"); b.ok(f.hint() == "{use} let go", "\"%s\"" % f.hint())
	await _sits(b); await b.until(func(): return p.on == 0, 6, "to be let go"); b.ok(p.tumbling, "falls"); await b.until(func(): return p.grounded and not p.tumbling, 10, "the ground"); await b.wait(0.5); b.ok(b.w.my_stat()[Rows.Crew.HP] >= hp - 0.01, "unhurt: %.0f of %.0f" % [b.w.my_stat()[Rows.Crew.HP], hp]); b.mark("down")
