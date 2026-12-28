extends CrewScene
## The host flies the cherub, lifts the Behemoth with the guest walking on its back, carries it 200 m and sets it down. The guest is still
## up there. Before that a chariot drives through beneath the shell while it crosses its track: both go their way, whoever is on them stays.

const X := 24   ## tiles of track to either side
func _row(s: Sim) -> int:
	for y in range(20, 70): if range(-X, X + 1).all(func(x): return s.fac.can_place("track", Vector2i(x, y)) == "") and [-X, X - 2].all(func(x): return s.fac.can_place("stop", Vector2i(x, y - 4), 1) == ""): return y
	return -1

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]; s.techs.merge({chariots = true, autopilot = true}); s.credits = 50000.0; for k in Data.ITEMS: s.storage[k] = 2000
	var y := _row(s); if not b.ok(y > 0, "room for a track"): return
	b.w.guess.act("line", ["track", range(-X, X + 1).map(func(x): return [Vector2i(x, y), 1])]); for x in [-X, X - 2]: b.w.guess.act("build", ["stop", Vector2i(x, y - 4), 1])
	var c = s.parts.chariots; await b.until(func(): return c.stops.size() == 2, 3, "two stops"); await b.put_at((s.fac.all[c.stops.keys()[0]] as Factory.B).center() + Vector2(0, 10)); await b.wait(0.4); Net.send("chariot_buy", [c.stops.keys()[0]]); await b.until(func(): return not c.list.is_empty(), 3, "a chariot"); var id: int = c.list[0].id; c.of(id).orders = [[c.stops.keys()[1], 0, 1], [c.stops.keys()[0], 0, 1]]; c._sync()
	# across the track, as long as the chariot goes to and fro on it
	var e := shell(b, Vector2(0, y * 2.0 + 44.0), 0.0); await aboard_(b, e); b.mark("there"); await b.until(func(): return q.on == e.id and Deck.on_top(q.deck), 40, "the guest up there"); b.key(KEY_W, true); var under := [INF, 0.0, true]; var o: Sim.Ent = s.ents[id]; var hp := e.hp; var was := [o.pos]; var way := [0.0]; var pieces: int = s.fac.all.size()
	await b.until(func(): under[0] = minf(under[0], absf(o.pos.x - e.pos.x) + maxf(0.0, absf(o.pos.y - e.pos.y) - 38.0)); way[0] += o.pos.distance_to(was[0]); was[0] = o.pos; under[2] = under[2] and q.on == e.id and p.vehicle == e.id; return e.pos.y < y * 2.0 - 30.0 or under[0] < 4.0 and e.pos.y < y * 2.0, 30, "the track to be behind")
	b.key(KEY_W, false); b.ok(under[0] < 17.0, "the chariot has been beneath the shell: %.1f m from its middle" % under[0]); b.ok(under[2] and e.hp == hp and s.fac.all.size() == pieces and c.of(id) != null and way[0] > 40.0, "nobody is thrown, nothing is harmed, and it has gone %.0f m" % way[0]); b.ok(b.w.ents.people[g].on == e.id, "the guest is seen up there")
	# up with it
	await b.until(func(): return absf(p.vspd) < 0.1, 8, "it to stand"); await b.press(KEY_E); await b.until(func(): return p.vehicle == 0 and p.grounded, 4, "the ground"); var a: Sim.Ent = s.crane(); if a == null: a = s.spawn("airlifter", e.pos + Vector2(60, 0))
	a.pos = e.pos + Vector2(60, 0); a.to = a.pos; a.state = "idle"; a.y = s.terrain.height(a.pos.x, a.pos.y); a.hp = maxf(a.hp, 400.0); a.maxhp = a.hp; await b.wait(0.4); await b.put_at(a.pos + Vector2(7, 0)); await b.press(KEY_E); await b.until(func(): return p.vehicle == a.id, 3, "the cherub's reins")
	b.ok(await b.fly_to(e.pos, 14.0, 9.0, 25.0), "over the shell"); await b.press(KEY_E); await b.until(func(): return e.lift > 0.0, 8, "it to be lifted"); b.mark("up"); await b.wait(0.5); var from := e.pos; var to := from + (Vector2.ZERO - from).normalized() * 200.0 if from.length() > 150.0 else from + Vector2(200, 0)
	b.ok(await b.fly_to(to, 22.0, 9.0, 40.0), "carried %.0f m" % e.pos.distance_to(from)); b.ok(q.on == e.id and absf(q.pos.y - a.y - Deck.Y) < 3.0, "the guest is up there with it, for the host too: %.1f m over its hull" % (q.pos.y - a.y)); b.ok(await b.fly_to(p.vpos, 0.0, 9.0, 25.0), "down"); await b.press(KEY_E); await b.until(func(): return e.lift == 0.0 and a.hopper == 0.0, 4, "it to be let go of"); b.mark("down")
	await b.wait_mark("walked", 10); b.ok(q.on == e.id and Deck.on_top(q.deck) and b.w.ents.people[g].on == e.id, "still on deck: %s" % q.deck); b.ok(on_hull(b, b.w.ents.people[g].at).distance_to(q.deck) < 0.6, "and seen there")

func guest(b) -> void:
	var p: Player = b.w.player; var f = b.w.feature("village"); await b.wait_mark("there", 40); await climb(b, Vector3(3, 0, 8)); await b.wait_mark("up", 80); var most := [0.0, 0.0, true]; var last := [f.q]
	await b.until(func():
		head(b, Vector3(5.5 * sin(b.t), 0, 3.0 + 5.0 * cos(b.t))); b.key(KEY_W, true); if p.on == 0: most[2] = false; return true
		var x: Transform3D = b.w.ents.view[p.on].node.transform; most[0] = maxf(most[0], p.pos.distance_to(x * f.q)); most[1] = maxf(most[1], x.origin.y - b.w.terrain.height(x.origin.x, x.origin.z)); most[2] = most[2] and Deck.on_top(f.q); last[0] = f.q; return b.heard("down"), 60, "to be carried")
	b.key(KEY_W, false); b.ok(most[2], "never off the deck"); b.ok(most[0] < 0.05 and most[1] > 15.0, "%.3f m from the hull at most, %.0f m up" % [most[0], most[1]]); await b.wait_mark("down"); await b.wait(1.0); b.ok(p.on == b.w.ents.hull and p.grounded and not p.dead, "on deck, on the ground again"); b.mark("walked")
