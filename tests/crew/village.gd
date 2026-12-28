extends CrewScene
## The host drives the Behemoth while the guest builds a room with a bed on its back. The host sees every piece within a second, and its own
## plan on the ground meets none of them. The guest falls, wakes beside the bed while it drives on, leaps over the rail and stands beside it.
## Then the Behemoth is lost with everything on it, and nobody hangs on what is gone.

const ROOM := [["door", 2, 2, 0], ["panel", 2, 3, 0], ["panel", 4, 2, 0], ["panel", 4, 3, 0], ["panel", 2, 2, 1], ["panel", 3, 2, 1], ["panel", 2, 4, 1], ["panel", 3, 4, 1]]   ## two by two tiles, a doorway to the west

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]; var f = b.w.feature("village"); for k in Data.ITEMS: s.storage[k] = 2000
	for k in Data.TECHS: s.techs[k] = true
	var at := hills(s); var e := shell(b, at, 0.6); await aboard_(b, e); b.mark("there"); await b.until(func(): return q.on == e.id and Deck.on_top(q.deck), 40, "the guest up there")
	b.key(KEY_W, true); b.mark("build"); var come := {}; var had := [0]; var now := func() -> float: return Time.get_unix_time_from_system()   # one machine, so both have the same time
	await b.until(func():
		var n: int = f.deck.pieces(); while had[0] < n: had[0] += 1; come[had[0]] = now.call()
		return b.heard("built") and s.parts.village.deck.of("bed").size() == 1, 40, "a room with a bed"); await b.wait_mark("built")
	await b.wait(1.0); var laid: Array = b.kept("laid"); var late := 0.0; for i in laid.size(): late = maxf(late, come.get(i + 1, INF) - laid[i])
	b.ok(f.deck.rows() == s.parts.village.deck.rows() and f.deck.pieces() == laid.size(), "as many as the guest has laid: %d of %d" % [f.deck.pieces(), laid.size()]); b.ok(late < 1.0, "each seen here %.2f s after they laid it at most" % late); var spot: Vector3 = Deck.place(f.deck.of("bed")[0])
	b.key(KEY_A, true); var from: Vector2 = e.pos; s.kill_player(q); b.ok(q.on == e.id and q.dead > 0.0, "they lie up there"); await b.until(func(): return q.dead == 0.0, 25, "them to wake"); await b.wait_mark("awake", 5)
	b.ok(q.on == e.id and q.deck.distance_to(spot) < 2.5 and e.pos.distance_to(from) > 5.0, "awake %.1f m from the bed, %.0f m further on" % [q.deck.distance_to(spot), e.pos.distance_to(from)]); b.ok(on_hull(b, b.w.ents.people[g].at).distance_to(q.deck) < 0.6, "and seen there")
	b.mark("leap"); await b.wait_mark("down", 20); await b.wait(0.3); var side: float = Sim.gap(e.kind, e.sub, e.pos, e.yaw, q.p2()); b.ok(q.on == 0 and side > -1.0 and side < 25.0 and b.w.ents.people[g].on == 0, "on the ground, %.1f m from it: on %d" % [side, q.on]); b.key(KEY_W, false); b.key(KEY_A, false)
	# on foot, with a wall in the hand: whatever the plan points at, it stays a plan for the ground
	await b.until(func(): return absf(p.vspd) < 0.1, 8, "it to stand"); await b.press(KEY_E); await b.until(func(): return p.vehicle == 0 and p.grounded, 4, "the ground"); var rows: Array = f.deck.rows(); p.set_build("wall"); var up: Vector3 = b.w.ents.view[e.id].node.transform * spot
	for i in 12: await b.look_at(up + Vector3(sin(i), 0.2 * i - 1.0, cos(i)) * 3.0); b.ok(p._ghosts.all(func(n): return not f.view.is_ancestor_of(n)), "a plan of the ground"); if p.why == "" and p.cursor.is_finite(): b.ok(p.cursor.y < up.y - 6.0, "on the ground: %s" % p.cursor)
	p.set_build(""); b.ok(f.deck.rows() == rows and s.parts.village.deck.rows() == rows, "and touches nothing up there")
	# it is lost with both of them on it
	await b.wait_mark("again", 25); await b.until(func(): return q.on == e.id, 3, "the guest up there"); s.ents.erase(e.id); s.happen("giant_lost", "", ["behemoth"]); b.mark("lost"); await b.wait(1.2)
	b.ok(q.on == 0 and p.on == 0 and b.w.ents.people[g].on == 0 and b.w.ents.people[g].frame == 0 and not b.w.ents.view.has(e.id), "nobody hangs on it"); b.ok(f.deck.pieces() == 0 and s.beds.get(q.name, 0) == 0, "and nothing is left of the village"); await b.wait_mark("fell", 10); await b.wait(0.5); b.ok(absf(b.w.ents.people[g].at.y - s.terrain.height(q.pos.x, q.pos.z)) < 1.5, "seen on the ground")

func guest(b) -> void:
	var p: Player = b.w.player; var f = b.w.feature("village"); await b.wait_mark("there", 30); await climb(b, Vector3(1.0, 0, 8)); await b.wait_mark("build", 15)
	var laid := []; var rows := ROOM.duplicate(); for x in 2: for y in 2: rows.append(["roof", 2 + x, 2 + y, 0])
	for r in rows + [["bed", 3, 3, 0]]: b.w.guess.act("deck_build", [r[0], Vector2i(r[1], r[2]), r[3]]); laid.append(Time.get_unix_time_from_system()); await b.wait(0.22)
	await b.wait(1.0); b.ok(f.deck.of("bed").size() == 1 and f._mine.is_empty(), "a room and a bed in it: %s" % [f.deck.rows().map(func(r): return r[1])]); b.keep("laid", laid); b.mark("built")
	await b.until(func(): return p.dead, 10, "to fall"); await b.wait(3.0); await b.press(KEY_E); await b.until(func(): return not p.dead, 9, "to wake in it"); await b.wait(0.5); var spot := Deck.place(f.deck.of("bed")[0]); b.ok(p.on == b.w.ents.hull and f.q.distance_to(spot) < 2.5 and p.pos.distance_to((b.w.ents.view[p.on].node as Node3D).transform * f.q) < 0.05, "awake beside the bed, on what drives on: %s" % f.q); b.mark("awake")
	await b.wait_mark("leap", 10); f.q = Vector3(8.4, Deck.Y, 0); await b.wait(0.2); b.key(KEY_W, true); b.key(KEY_SHIFT, true); await b.until(func(): head(b, Vector3(40, 0, 0)); b.key(KEY_SPACE, p.grounded and p.on != 0); return p.on == 0, 10, "the rail to be behind"); b.key(KEY_SPACE, false)
	await b.until(func(): return p.grounded, 8, "the ground"); b.key(KEY_W, false); b.key(KEY_SHIFT, false); await b.wait(0.4); b.ok(p.on == 0 and not p.dead, "beside it: on %d, dead %s" % [p.on, p.dead]); b.mark("down")
	await climb(b); b.mark("again"); await b.wait_mark("lost", 10); await b.until(func(): return p.on == 0 and p.grounded, 8, "the ground"); b.ok(absf(p.pos.y - b.w.terrain.height(p.pos.x, p.pos.z)) < 0.5 and not b.w.ents.view.has(b.w.ents.hull), "it is gone, you stand"); b.mark("fell")
