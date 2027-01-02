extends "res://tests/works_test.gd"
## The fortresses of the houses: their walls as the raiders know them, how raiders move in them, and what the stronghold rules make of them. Runs with
## everything in unit.gd, see tests/run.sh.

const Bake := preload("res://tools/forts_plan.gd")

## Somebody who nothing hurts at the fortress of that house (stronghold 3 + house), and its garrison awake. Nothing strikes and nobody is hit.
func fort_(clan: int, count := 1) -> Array:
	var q := held_(count); var s: Sim = q[0]; var h: Strongholds = q[2]; var c: Strongholds.Camp = h.list[3 + clan]; return [s, q[1], h, c]
## From the fortress's own frame into the world.
func in_(s: Sim, clan: int, x: float, z: float) -> Vector2: return Forts.out(s.terrain, clan, Vector2(x, z))
## Outside each way in of a house's fortress.
func ways_(clan: int) -> Array:
	match clan:
		1: return [Vector2(0, -34), Forts.at(136, 33)]
		2: return [Vector2(-3, -32), Vector2(3, -32), Vector2(-7.2, 32)]
	return [Vector2(0, -34), Forts.at(114, 33), Forts.at(241, 33)]

func test_fort_plans() -> void:
	var l := Forts.plans(); ok(l.keys() == [1, 2, 3], "one for each house")
	for clan in [1, 2, 3]:
		ok(l[clan].strip_edges() == Bake.bake(clan).strip_edges(), "%d: the plan is what the models are. After a change: godot --headless --path . -s tools/forts_plan.gd" % clan)

## In through every way, and from every post to the middle.
func test_fort_ways() -> void:
	var q := fort_(1); var s: Sim = q[0]; var h: Strongholds = q[2]; ok(h.fort.standing() == PackedInt64Array([4, 5, 6]), "all three stand: %s" % [h.fort.standing()])
	for clan in [1, 2, 3]:
		var mid := in_(s, clan, 0, 2.5); ok(not h.fort.shut(mid), "%d: free before the banner" % clan)
		for w: Vector2 in ways_(clan): var from := in_(s, clan, w.x, w.y); ok(not h.fort.shut(from) and h.fort.connected(from, mid), "%d: a way in from %s" % [clan, w])
		var posts := Strongholds.posts(s.terrain, 3 + clan); ok(posts.size() == Data.HELD.fort.most, "%d: %d posts" % [clan, posts.size()])
		for p: Vector2 in posts: ok(not h.fort.shut(p) and h.fort.connected(p, mid) and h.fort.connected(p, in_(s, clan, 0, -34)), "%d: post %s is free and leads out" % [clan, p])
		# and walking it: from the gate to the banner, step by step
		var at := in_(s, clan, 0 if clan != 2 else 3, -34); var i := 0
		while at.distance_to(mid) > 1.0 and i < 900: var to := h.way(at, mid); at = at.move_toward(to, 0.2); ok(not h.fort.shut(at), "%d: walked into a wall at %s" % [clan, at]); i += 1
		ok(at.distance_to(mid) <= 1.0, "%d: arrived after %d steps, %.1f m off" % [clan, i, at.distance_to(mid)])
	ok(h.way(Vector2(3, 4), Vector2(80, 9)) == Vector2(80, 9) and h.sees(Vector2(3, 4), Vector2(80, 9)), "away from them nothing is in the way")

## A minute after somebody who goes all through the place: nobody ever stands in a wall, and they reach them.
func chase_(clan: int) -> void:
	var q := fort_(clan); var s: Sim = q[0]; var h: Strongholds = q[2]; var c: Strongholds.Camp = q[3]
	var turns := [Vector2(0, -20), Vector2(-20, -5), Vector2(0, 20), Vector2(20, -5), Vector2(0, 5), Vector2(14, 14)]
	to_(s, in_(s, clan, 0, -26)); h._wake(c); var L: Array = s.parts.wrath.of_band(c.band); ok(L.size() == 10 and L.all(func(e): return e.pos == e.post), "%d: ten at their posts: %d" % [clan, L.size()])
	var bad := 0; var met := {}; var t0 := Time.get_ticks_usec()
	for i in int(60.0 / Data.TICK):
		if i % int(10.0 / Data.TICK) == 0:
			@warning_ignore("integer_division")
			var p: Vector2 = turns[i / int(10.0 / Data.TICK) % turns.size()]; var at := in_(s, clan, p.x, p.y)
			while h.fort.shut(at): at += Vector2(0.5, 0.3)
			to_(s, at)
		s.players[1].hp = 1e6; s.tick(); c.alert = true
		for e: Sim.Ent in L:
			if h.fort.shut(e.pos): bad += 1
			if e.pos.distance_to(s.players[1].p2()) < (8.0 if e.sub == "gunner" else 4.0): met[e.id] = true
	print("  house %d: %d of 10 came to them, %d ticks in a wall, %.1f ms a tick" % [clan, met.size(), bad, (Time.get_ticks_usec() - t0) / 1000.0 / int(60.0 / Data.TICK)])
	ok(bad == 0, "%d: %d ticks in a wall" % [clan, bad]); ok(met.size() >= (4 if clan == 2 else 7), "%d: only %d reached them" % [clan, met.size()])
func test_fort_chase_gihon() -> void: chase_(1)
func test_fort_chase_pison() -> void: chase_(2)
func test_fort_chase_euphrates() -> void: chase_(3)

## Behind a wall nobody is seen, shot or struck, and whoever is thrown at one stays on their side.
func test_fort_walls() -> void:
	var q := fort_(2); var s: Sim = q[0]; var h: Strongholds = q[2]; var c: Strongholds.Camp = q[3]; var p: Sim.P = s.players[1]
	var inside := in_(s, 2, 24.0, 0.0); var outside := in_(s, 2, 33.0, 0.0); ok(not h.sees(inside, outside) and h.sees(in_(s, 2, 34, 0), outside), "a wall is in the way")
	to_(s, in_(s, 2, 60, 0)); h._wake(c); var L: Array = s.parts.wrath.of_band(c.band); for e: Sim.Ent in L.slice(1): s.ents.erase(e.id)
	var e: Sim.Ent = L[0]; e.sub = "gunner"; e.pos = inside; e.post = inside; to_(s, outside); run(s, 0.2); var hp := p.hp
	var shot := false
	for i in int(8.0 / Data.TICK): s.tick(); c.alert = true; shot = shot or e.state == "wind"
	ok(not shot and p.hp >= hp and e.pos.distance_to(inside) < 0.6, "no shot through it, and the archer keeps their post: %s %s" % [shot, e.pos.distance_to(inside)])
	e.state = "walk"; e.yaw = atan2(-(outside - e.pos).x, -(outside - e.pos).y); e.target = outside; e.dist = 1.0; s._enemy_strike(e, Data.ENEMIES[e.sub]); ok(p.hp >= hp, "nor does a dart go through")
	var open := in_(s, 2, 16.0, 0.0); to_(s, open); for i in int(8.0 / Data.TICK): s.tick(); c.alert = true; p.hp = minf(p.hp, 1e6); shot = shot or e.state == "wind"
	ok(shot, "seen, they shoot")
	# thrown: set down beyond the wall by whatever threw them, they are back inside it
	to_(s, in_(s, 2, 60, 0)); s.tick(); var near := in_(s, 2, 26.0, 3.0); e.pos = near; e.post = near; s.tick(); e.pos = in_(s, 2, 31.0, 3.0); s.tick()
	ok(not h.fort.shut(e.pos) and h.sees(e.pos, near), "pushed back out of the wall: %s" % [(e.pos - s.terrain.outposts[2]).rotated(Forts.heading(s.terrain, 2))])

## The garrison: ten for one, never more than the posts, the same and some more for more. Latecomers stand where nobody looks.
func test_fort_garrison() -> void:
	var F := Data.HELD.fort; var q := fort_(1, 2); var s: Sim = q[0]; var h: Strongholds = q[2]
	for k in [4, 5, 6]:
		var piece: Strongholds.Camp = h.list[k]; var one := h._crowd(piece, 1); var two := h._crowd(piece, 2)
		ok(one.size() == F.garrison and two.size() == F.most and h._crowd(piece, 8).size() == F.most and two.slice(0, 10) == one, "%d: %s %s" % [k, one, two])
		ok(one.all(func(x): return Data.HOUSES[piece.q.house].comp.has(x)), "%d: of their house" % k)
	var c: Strongholds.Camp = h.list[5]; to_(s, c.q.at + Vector2(F.wake - 5.0, 0)); to_(s, c.q.at + Vector2(400, 0), 2); s.parts.dev.unseen[1] = true; run(s, 1.2)
	var L: Array = s.parts.wrath.of_band(c.band); ok(L.size() == F.garrison and L.all(func(e): return Strongholds.idle(e)), "they stand there from afar: %d" % L.size())
	var all := Strongholds.posts(s.terrain, 5); var bows := L.filter(func(e): return e.sub == "gunner"); ok(bows.filter(func(e): return all.find(e.post) >= 10).size() == mini(4, bows.size()), "archers at the towers first: %s" % [bows.map(func(e): return all.find(e.post))])
	var had := L.map(func(e): return e.id); to_(s, c.q.at + Vector2(80, 0)); to_(s, in_(s, 2, 60, 0), 2); s.parts.dev.unseen[2] = true; run(s, 1.2)
	var more: Array = s.parts.wrath.of_band(c.band).filter(func(e): return not e.id in had); ok(more.size() == F.most - F.garrison, "%d more" % more.size())
	var posts: Array = s.parts.wrath.of_band(c.band).map(func(e): return e.post); ok(posts.all(func(p): return posts.count(p) == 1), "each at their own post")
	ok(more.all(func(e): var d: Vector2 = e.pos - s.players[2].p2(); return d.length() > 4.0 and (not h.sees(s.players[2].p2(), e.pos) or d.normalized().dot(Vector2(-sin(s.players[2].look), -cos(s.players[2].look))) < 0.3)), "where nobody looks")

## Squatters are as they were. Building is refused within 40 m, whoever built between that and the old 45 keeps their ground, and it is all kept.
func test_fort_ground() -> void:
	var F := Data.HELD.fort; var q := fort_(1); var s: Sim = q[0]; var h: Strongholds = q[2]; var at: Vector2 = h.list[4].q.at
	var out := Vector2.RIGHT   # a side of it on which nobody else holds ground
	for i in 32: out = Vector2.from_angle(i * TAU / 32.0); var far := at + out * 42.5; if h.list.all(func(thing): return thing.q.id == 4 or thing.q.at.distance_to(far) > 60.0) and s.terrain.is_rock(far.x, far.y): break
	ok(Strongholds.camp(s.terrain, 1).map(func(m): return m[0]).has("tent_small") and Strongholds.camp(s.terrain, 4).map(func(m): return m[0]) == ["banner"], "squatters keep their tents")
	ok(s.fac.kept(at + out * (F.build - 0.5)) and not s.fac.kept(at + out * (F.build + 0.5)) and s.fac.kept(h.list[1].q.at + Vector2(Data.HELD.build - 0.5, 0)), "40 m for a fortress, 45 for squatters")
	var spot := Vector2i(((at + out * 42.5) / Data.TILE).floor()); ok(s.fac.can_place("crate", spot) == "", "free: " + s.fac.can_place("crate", spot))
	var b := s.fac.add("crate", spot, 0); run(s, 16.0); ok(not h.list[4].broken and h.fort.standing().has(4), "and it breaks nothing")
	var o1 := Forts.at(45.0, 32.0); var o2 := Forts.at(45.0, 27.0); var outer := in_(s, 1, o1.x, o1.y); var inner := in_(s, 1, o2.x, o2.y)
	ok(not KeepWalls.clear(s.terrain, s.terrain.at(outer), inner) and KeepWalls.clear(s.terrain, s.terrain.at(in_(s, 1, 0, -34)), in_(s, 1, 0, -26)), "no blow goes through a wall, but through a gate")
	# broken: off for everybody at once, and a building between the two radii keeps it from being taken back
	break_(s, 4); ok(h.list[4].broken and h.won(4) and not h.fort.standing().has(4) and h.sees(in_(s, 1, 0, -34), in_(s, 1, 0, 0)), "the fort is off")
	h.list[4].empty = Data.HELD.back - 1.0; to_(s, at + Vector2(200, 0)); run(s, 16.0); ok(h.list[4].broken and h.list[4].empty == 0.0, "kept: somebody has built 42 m off")
	var u := again_(s); u.join(1, "A"); run(u, 1.0); ok(u.parts.strongholds.list[4].broken and u.parts.strongholds.fort.standing() == PackedInt64Array([5, 6]), "saved: %s" % [u.parts.strongholds.fort.standing()])
	s.fac.remove(b); h.list[4].empty = Data.HELD.back; run(s, 16.0); ok(not h.list[4].broken and h.fort.standing().has(4), "taken back, it stands again")
	# a world from before anybody held ground
	var o := under(""); o.raid_t = 0.0; o.fac.add("crate", spot, 0); var oh: Strongholds = o.parts.strongholds; oh.settle(); ok(oh.list[4].broken and oh.list[4].free == 1 and not oh.list[5].broken, "who built there keeps it")
