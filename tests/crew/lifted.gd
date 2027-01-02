extends CrewScene
## The host flies the cherub, lifts the Behemoth with the guest walking on its back, carries it 150 m and sets it down. The guest is still
## up there.

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]; var e := shell(b, Vector2(0, 90), 0.0); await b.until(func(): return b.w.ents.view.has(e.id), 5, "the shell to be seen"); b.mark("there")
	var a: Sim.Ent = s.air.crane(); if a == null: a = s.spawn("airlifter", e.pos + Vector2(32, 0))
	a.pos = e.pos + Vector2(32, 0); a.to = a.pos; a.state = "idle"; a.y = s.terrain.height(a.pos.x, a.pos.y); a.hp = maxf(a.hp, 400.0); a.maxhp = a.hp; await b.wait(0.4); await b.put_at(a.pos + Vector2(7, 0)); await b.press(KEY_E); await b.until(func(): return p.vehicle == a.id, 3, "the cherub's reins")
	await b.until(func(): return q.on == e.id and Deck.on_top(q.deck), 40, "the guest up there"); b.ok(await b.fly_to(e.pos, 14.0, 9.0, 25.0), "over the shell"); await b.press(KEY_E); await b.until(func(): return e.lift > 0.0, 8, "it to be lifted"); b.mark("up"); await b.wait(0.5); var from := e.pos; var to := from + (Vector2.ZERO - from).normalized() * 150.0 if from.length() > 150.0 else from + Vector2(150, 0)
	b.ok(await b.fly_to(to, 22.0, 9.0, 40.0), "carried %.0f m" % e.pos.distance_to(from)); b.ok(q.on == e.id and absf(q.pos.y - a.y - Deck.Y) < 3.0, "the guest is up there with it, for the host too: %.1f m over its hull" % (q.pos.y - a.y)); b.ok(await b.fly_to(p.vpos, 0.0, 9.0, 25.0), "down"); await b.press(KEY_E); await b.until(func(): return e.lift == 0.0 and a.hopper == 0.0, 4, "it to be let go of"); b.mark("down")
	await b.wait_mark("walked", 10); b.ok(q.on == e.id and Deck.on_top(q.deck) and b.w.ents.people[g].on == e.id, "still on deck: %s" % q.deck); b.ok(on_hull(b, b.w.ents.people[g].at).distance_to(q.deck) < 0.6, "and seen there")

func guest(b) -> void:
	var p: Player = b.w.player; var f = b.w.feature("village"); await b.wait_mark("there", 40); await climb(b, Vector3(3, 0, 8)); await b.wait_mark("up", 80); var most := [0.0, 0.0, true]; var last := [f.q]
	await b.until(func():
		head(b, Vector3(5.5 * sin(b.t), 0, 3.0 + 5.0 * cos(b.t))); b.key(KEY_W, true); if p.on == 0: most[2] = false; return true
		var x: Transform3D = b.w.ents.view[p.on].node.transform; most[0] = maxf(most[0], p.pos.distance_to(x * f.q)); most[1] = maxf(most[1], x.origin.y - b.w.terrain.height(x.origin.x, x.origin.z)); most[2] = most[2] and Deck.on_top(f.q); last[0] = f.q; return b.heard("down"), 60, "to be carried")
	b.key(KEY_W, false); b.ok(most[2], "never off the deck"); b.ok(most[0] < 0.05 and most[1] > 15.0, "%.3f m from the hull at most, %.0f m up" % [most[0], most[1]]); await b.wait_mark("down"); await b.wait(1.0); b.ok(p.on == b.w.ents.hull and p.grounded and not p.dead, "on deck, on the ground again"); b.mark("walked")
