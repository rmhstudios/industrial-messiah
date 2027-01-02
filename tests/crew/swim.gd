extends CrewScene
## Both go into the same lake. The guest swims off, dives and comes up again with the keys, and leaps out. The host sees them do it, as deep and as far
## away as it is on the other side. Then the guest falls out there, floats, and the host swims over and takes them on their shoulder.

func _lake(b) -> Vector2:
	var y: float = b.w.garden.level; var r := RandomNumberGenerator.new(); r.seed = 3; var deep := func(q: Vector2) -> float: return y - b.w.terrain.height(q.x, q.y)
	for i in 200000:
		var q := Vector2(r.randf_range(-800, 800), r.randf_range(-800, 800)); if deep.call(q) > 5.0 and b.w.garden.nat.round(q, 0.3) == q and range(8).all(func(k): return deep.call(q + Vector2.from_angle(k * TAU / 8.0) * 9.0) > 3.0): return q
	return Vector2.INF
func _under(b, at: Vector3) -> float: return b.w.garden.level - at.y
func _in(b, q: Vector2) -> void:
	var p: Player = b.w.player; p.pos = Vector3(q.x, b.w.garden.level + 1.0, q.y); p.vel = Vector3.ZERO; p.grounded = false; p.yaw = 0.0; p.pitch = 0.0; await b.until(func(): return p.swims and absf(_under(b, p.pos) - Data.SWIM.eyes) < 0.06, 6, "the water to carry you")

func host(b) -> void:
	var g: int = b.friend(); var q := _lake(b); if not b.ok(q != Vector2.INF, "a lake"): return
	await _in(b, q + Vector2(0, 3)); b.mark("in"); await b.wait_mark("in", 20); var a := func() -> Dictionary: return b.w.ents.people[g]
	await b.until(func(): return a.call().get("act", 0) == Figures.SWIM and absf(_under(b, a.call().at) - Data.SWIM.eyes) < 0.15, 4, "the friend to swim beside"); b.mark("seen"); await b.wait_mark("down", 20)
	var most := [0.0]; await b.until(func(): most[0] = maxf(most[0], _under(b, a.call().at)); return a.call().at.distance_to(b.kept("down")) < 0.25, 3, "them where they are, below"); b.ok(a.call().act == Figures.SWIM and _under(b, a.call().at) > 2.5, "under water, and swimming: %.2f m" % _under(b, a.call().at)); b.ok(b.w.player.swims and absf(_under(b, b.w.player.pos) - Data.SWIM.eyes) < 0.1, "you are still at the top")
	b.mark("rise"); await b.wait_mark("up", 20); await b.until(func(): return absf(_under(b, a.call().at) - Data.SWIM.eyes) < 0.15 and a.call().at.distance_to(b.kept("up")) < 0.3, 3, "them to come up at the right place"); b.mark("leap")
	var top := [INF]; await b.until(func(): top[0] = minf(top[0], _under(b, a.call().at)); return b.heard("out"), 10, "them to leap"); await b.wait(0.4); b.ok(top[0] < 0.2, "seen out of the water: %.2f m over it" % -top[0])
	var p: Player = b.w.player; await b.wait(0.6); b.sim.harm.kill_player(b.sim.players[g]); await b.until(func(): return a.call().get("act", 0) == Figures.FLOAT and absf(_under(b, a.call().at)) < 0.2, 4, "them to float where they fell"); await b.look_at(a.call().at); b.key(KEY_W, true)
	await b.until(func(): return p.pos.distance_to(a.call().at) < 1.9, 6, "to be beside them"); b.key(KEY_W, false); await b.look_at(a.call().at); await b.until(func(): return p.target.get("use", "") == "bear", 3, "the word to carry them"); await b.press(KEY_E); await b.wait(0.8); b.ok(b.sim.players[g].on == -b.w.my_id and p.bound and p.swims, "on the shoulder, for the host too")
	b.key(KEY_C, true); b.key(KEY_W, true); await b.wait(1.0); b.key(KEY_C, false); b.key(KEY_W, false); b.ok(absf(_under(b, p.pos) - Data.SWIM.eyes) < 0.1 and b.sim.players[g].on == -b.w.my_id, "with them one stays on top: %.2f" % _under(b, p.pos)); b.mark("end")

func guest(b) -> void:
	var p: Player = b.w.player; b.friend(); var q := _lake(b); if not b.ok(q != Vector2.INF, "a lake"): return
	await _in(b, q); b.mark("in"); await b.wait_mark("in", 20); await b.wait_mark("seen", 20)
	b.key(KEY_C, true); await b.until(func(): return _under(b, p.pos) > 3.3, 4, "to be down"); b.key(KEY_C, false); p.pitch = 0.0; var z := p.pos.z; b.key(KEY_W, true); await b.wait(1.2); b.key(KEY_W, false)
	await b.wait(0.2); b.ok(p.gait.dived() and p.pos.z < z - 1.2, "along below: %.1f m" % (z - p.pos.z)); b.key(KEY_C, true); await b.until(func(): return p.pos.y - b.w.terrain.height(p.pos.x, p.pos.z) < 0.1, 5, "the bed"); await b.wait(0.4); b.keep("down", p.pos); b.mark("down"); await b.wait_mark("rise", 20); b.key(KEY_C, false)
	b.key(KEY_SPACE, true); await b.until(func(): return not p.gait.dived() and absf(_under(b, p.pos) - Data.SWIM.eyes) < 0.1, 6, "the top"); b.key(KEY_SPACE, false); await b.wait(1.2); b.keep("up", p.pos); b.mark("up"); await b.wait_mark("leap", 20)
	await b.press(KEY_SPACE); await b.until(func(): return not p.swims, 1, "to be out"); await b.until(func(): return p.swims, 3, "to be in again"); b.mark("out"); await b.wait_mark("end", 20)
