extends "res://tests/rules_spec.gd"
## The pilgrims: who they follow, what they ask and how they move.

# ---------------------------------------------------------------- the multitude
func test_multitude_leader() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude
	s.happen("worm_ridden", "A"); run(s, 1.1); ok(m.best == "A", "20 to 0 leads"); s.happen("called", "B", ["A"]); run(s, 1.1); ok(m.best == "A", "25 to 20 is no lead of 10, the old one stays")
	m.praise("B", 10.0); run(s, 1.1); ok(m.best == "B", "now it is"); var had: float = m.love.B; run(s, 1200.0); ok(absf(m.love.B - had * 0.5) < 0.1 and absf(m.love.B - 17.5) < 0.2, "half in 20 minutes: %f" % m.love.B)
	s.leave(2); ok(m.best == "", "whoever leaves leads nobody"); run(s, 1.1); ok(m.best != "B", "nor a second later"); s.happen("friend_sold", "B", ["A"]); ok(m.love.A < 0.0, "being sold costs 20")
	s.join(2, "B"); run(s, 1.1); ok(m.best == "B", "they remember whoever comes back"); m.love.B = 9.9; run(s, 1.1); ok(m.best == "", "but nobody whose deeds are faint"); m.love = {A = 0.505, B = -0.505}; run(s, 60.0); ok(m.love.is_empty(), "and in the end all is forgotten: %s" % m.love)
	m.love = {A = 12.0}; run(s, 1.1); ok(m.best == "A", "alone it takes ten"); m.love = {A = 20.0, B = 28.0}; run(s, 1.1); ok(m.best == "A", "eight more change nothing"); s.players[1].dead = 5.0; run(s, 1.1); ok(m.best == "A", "nor does a fall")
func test_multitude_points() -> void:
	var s := quiet_sim(["A", "B"]); var at: Vector2 = shrines(s, 1)[0].center(); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; run(s, 1.1); var P: Dictionary = Data.MULTITUDE.points
	var gives := func(what: String, who: String, data: Array, whom: String) -> float: m.love.clear(); s.happen(what, who, data); return m.love.get(whom, 0.0) if m.love.size() <= 1 else NAN
	ok(gives.call("worm_ridden", "A", [], "A") == P.worm_ridden and gives.call("called", "A", ["B"], "A") == P.called and gives.call("friend_sold", "A", ["B"], "B") == P.sold and gives.call("friend_sold", "", ["B"], "B") == P.sold, "told of far away")
	for q in [[59.0, 1.0], [61.0, 0.0]]: a.pos = s.terrain.at(at + Vector2(q[0], 0)); for k in ["parry", "fed"]: ok(gives.call(k, "A", [], "A") == P[k] * q[1], "%s at %d m" % [k, q[0]])
	a.pos = s.terrain.at(at + Vector2(50, 0)); b.pos = s.terrain.at(at + Vector2(0, 45)); ok(gives.call("rank", "", [3], "B") == P.rank, "a rank is theirs who stands nearer"); b.dead = 9.0; ok(gives.call("rank", "", [3], "A") == P.rank, "and lives"); b.dead = 0.0
	# a raid is theirs who felled most, by blows that count for the raid alone
	var fell := func(kind: String, peer: int) -> void: s.fight.hurt_enemy(s.spawn("enemy", Vector2(300, 300), kind), 1e6, peer)
	m.love.clear(); fell.call("raider", 2); s.happen("raid", "", [0]); for p in [1, 1, 1, 2, 2, 0, 0, 0, 0]: fell.call("raider", p)
	ok(m.love.is_empty(), "raiders are no champions"); s.happen("raid_won"); ok(m.love == {A = P.raid_won}, "three to two, and what nobody struck is nobody's: %s" % m.love); s.happen("raid_won"); ok(m.love == {A = P.raid_won}, "once")
	m.love.clear(); s.happen("raid", "", [0]); fell.call("raider", 1); fell.call("duelist", 2); s.happen("raid_won"); ok(m.love == {A = P.raid_won, B = P.raid_won}, "as many each: %s" % m.love)
	m.love.clear(); s.happen("raid", "", [0]); fell.call("raider", 1); s.happen("raid_lost"); s.happen("raid_won"); ok(m.love.is_empty(), "nothing for a raid that was lost"); fell.call("champion", 1); fell.call("champion", 0); ok(m.love == {A = P.felled}, "a champion counts by itself: %s" % m.love)
	m.love.clear(); s.parts.scapegoat.goat = "B"; s.parts.scapegoat.time_left = 100.0; run(s, 3.1); ok(absf(m.love.B - P.goat) < 0.1 and m.love.size() == 1, "whoever bears the blame, once: %s" % m.love); s.parts.scapegoat.goat = ""; run(s, 1.1); ok(m.love.size() == 1, "and nobody when the horns fall")
	m.love.clear(); for what in ["raid", "felled", "raid_won", "parry", "friend_sold", "fed"]: s.happen(what)
	ok(m.love.is_empty(), "nothing told of nobody")
func test_multitude_top() -> void:
	var s := quiet_sim(["A", "B"]); var l := shrines(s, 24); var m: Multitude = s.parts.multitude; s.storage.canned = 240; m._gather()
	for b: Factory.B in l: s.players[1].pos = s.terrain.at(b.center() + Vector2(0, -5)); s.request(1, "feed", [b.id])
	ok(m.love.A == 100.0 and s.storage.canned == 0, "24 shrines fed are worth 100 and no more: %s" % m.love); m.take({love = {A = 5000.0, B = -40.0}}); ok(m.love == {A = 100.0, B = -40.0}, "nor does a save hold more")
func test_multitude_walk() -> void:
	var s := quiet_sim(["A", "B"]); var l := shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var way := func(x: float) -> void: a.pos = s.terrain.at(l[0].center() + Vector2(x, 0))
	var go := func(to: Vector2) -> void: while a.p2() != to: a.pos = s.terrain.at(a.p2().move_toward(to, 20.0)); s.tick()   # nobody follows whoever is somewhere else at once
	b.pos = s.terrain.at(Vector2(-60, 0)); m.praise("A", 1000.0); way.call(-31.0); run(s, 2.1); ok(m.best == "A" and m.lead == 0 and m.followers() == 0, "not from 31 m"); way.call(-29.0); run(s, 0.6); ok(m.lead == 1 and m.from == PackedInt32Array([0]) and m.followers() == 10, "from 29 they do"); var t := m.since; ok(absf(s.time - t) < 0.6, "since then")
	for i in 6: way.call(i * 8.0); run(s, 0.6)
	ok(m.lead == 1 and m.followers() == 50 and m.from.size() == 5 and m.since == t, "50 of 60 and no more: %s" % m.from); go.call(Vector2(-60, 0)); run(s, 5.0); ok(m.followers() == 50, "also far from their shrines")
	run(s, t + 719.0 - s.time); ok(m.lead == 1, "for 12 minutes"); run(s, 1.6); ok(m.lead == 0 and m.from.is_empty() and m.since == 0.0, "and no longer"); way.call(0.0); run(s, 177.5); ok(m.lead == 0, "then they rest"); run(s, 3.5); ok(m.lead == 1, "for three minutes")
	# each of these ends it at once, and for ten seconds they do not begin again
	var again := func(what: String, undo: Callable) -> void: ok(m.lead == 1, "before " + what); run(s, 0.6); ok(m.lead == 0, what + " ends it"); undo.call(); run(s, 8.0); ok(m.lead == 0, "a pause after " + what); run(s, 3.0); ok(m.lead == 1, "and then again after " + what)
	var far := func() -> void: way.call(-20.0); run(s, 0.6)
	var h := s.spawn("harvester", a.p2()); a.vehicle = h.id; h.driver = 1; again.call("a harvester", func(): s.vehicles.leave_wheel(a); s.ents.erase(h.id)); var w := s.spawn("worm", Vector2(500, 500)); w.state = "ride"; w.t = -1e9; a.worm = w.id; w.driver = 1; again.call("a serpent", func(): a.worm = 0; s.ents.erase(w.id); way.call(0.0))
	ok(s.seats.hold(a, -2, 3), "carried"); again.call("a shoulder", func(): s.seats.let_go(a); way.call(0.0)); a.dead = 0.55; again.call("a fall", func(): a.dead = 0.0; way.call(0.0)); s.parts.games.phase = "run"; s.parts.games.who = {1: {ent = 0}}; ok(s.parts.games.plays(a), "in a game"); run(s, 0.0)
	m._walk(); ok(m.lead == 0, "a game ends it"); s.parts.games.phase = ""; s.parts.games.who = {}; run(s, 11.0); ok(m.lead == 1, "after it they come again"); s.parts.land.fix(0.2); run(s, 0.6); ok(m.lead == 0, "withered land ends it"); s.parts.land.fix(1.0); run(s, 12.0); ok(m.lead == 1, "until it lives")
	far.call(); go.call(l[0].center() + Vector2(-90, 0)); var enemy := func(x: float) -> Sim.Ent: var mob := s.spawn("enemy", a.p2() + Vector2(-x, 0), "raider"); mob.hp = 1e9; mob.maxhp = 1e9; mob.state = "stagger"; mob.t = -1e9; return mob
	var e: Sim.Ent = enemy.call(41.0); run(s, 1.1); ok(m.lead == 1 and not m.alarm, "a raider 41 m away does not"); s.ents.erase(e.id); e = enemy.call(39.0); run(s, 0.6); ok(m.lead == 0 and not m.alarm, "39 m do"); s.ents.erase(e.id)
	run(s, 11.0); way.call(-20.0); run(s, 0.6); ok(m.lead == 1, "again"); e = enemy.call(0.0); e.pos = l[5].center() + Vector2(0, 59); a.pos = s.terrain.at(l[0].center() + Vector2(-60, 0)); run(s, 0.6); ok(m.alarm and m.lead == 0, "somebody near a shrine drives all of them in"); s.ents.erase(e.id); run(s, 4.0); ok(m.alarm, "for a while"); run(s, 2.0); ok(not m.alarm, "not for long")
	e = s.spawn("enemy", l[5].center() + Vector2(0, 61), "raider"); e.state = "stagger"; e.t = -1e9; e.hp = 1e9; run(s, 1.0); ok(not m.alarm, "61 m are far enough"); s.ents.erase(e.id); for q in [["emerge", "", true], ["circle", "young", false], ["ride", "", false]]: m._calm = 0.0; e = s.spawn("worm", l[2].center(), q[1]); e.state = q[0]; m._walk(); ok(m.alarm == q[2], "a serpent %s %s" % q.slice(0, 2)); s.ents.erase(e.id)
	# another leads, a shrine goes, the leader goes
	m._calm = 0.0; m._rest = 0.0; way.call(0.0); run(s, 1.1); ok(m.lead == 1 and m.followers() > 10, "ten of each shrine near them: %s" % m.from); s.fac.remove(l[0]); run(s, 1.1); ok(m.shrines.size() == 5 and 0 in m.from and m.from.size() == m._with.size() and m._with.all(func(id): return id in m._ids), "those of a shrine that is gone go, the others are found anew: %s" % m.from)
	b.pos = a.pos; m.love = {A = 60.0, B = 100.0}; run(s, 1.6); ok(m.lead == 2, "they change without a pause"); s.leave(2); ok(m.lead == 0 and m.from.is_empty(), "nobody walks behind whoever left"); run(s, 1.6); ok(m.lead == 1, "and the next one leads")
	s.parts.sabbath.begin(); run(s, 2.0); ok(s.resting() and m.lead == 1, "the day of rest ends nothing")
	# where they went, for whoever joins now
	a.yaw = 0.0; for i in 60: a.pos = s.terrain.at(l[1].center() + Vector2(-15 + i * 0.4, 0)); s.tick()
	for i in 30: a.pos = s.terrain.at(l[1].center() + Vector2(9, -i * 0.4)); s.tick()
	a.yaw = 2.0; run(s, 3.0); var h2: Dictionary = m.hello(b); var q: PackedVector2Array = h2.way; ok(q.size() == Multitude.WAY and q[0].distance_to(a.p2()) < 0.6 and q[-1].x < q[0].x - 5.0 and absf(q[-1].y - l[1].center().y) < 0.1, "their way round the corner: %s" % q)
	var gap := 0.0; for i in q.size() - 1: gap = maxf(gap, q[i].distance_to(q[i + 1])); ok(gap < 1.0 and h2.m == m._multi(), "point by point: %f" % gap)
	a.pos = s.terrain.at(a.p2() + Vector2(35, 0)); s.tick(); ok(m.lead == 0 and not m.hello(b).has("way"), "whoever is set down elsewhere walks alone")
func test_multitude_goods() -> void:
	var s := quiet_sim(["A"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var hub := s.fac.home(); var reach: float = hub.def.reach
	var stand := func(gap: float) -> void: a.pos = s.terrain.at(hub.center() + Vector2(0, -reach - gap)); m._way = PackedVector2Array([a.p2()])
	@warning_ignore("integer_division")
	var begin := func(count: int) -> void: m.love = {A = 1000.0}; m.best = "A"; m._rest = 0.0; m._look = 0.0; m._haul = 0.0; m._gather(); m._with = m._ids.slice(0, count / 10); m._join(null); m.lead = 1 if count else 0; m.since = s.time; ok(m.followers() == count, "%d walk along" % count)
	var got := []; s.emit = func(what, d, _to = 0): if what == "bring": got.append(d)
	stand.call(79.0); begin.call(20); a.pack = {plate = 23, wire = 9}; s.storage.plate = 100; s.storage.wire = 100; var sum := func() -> int: return a.load() + s.storage.plate + s.storage.wire
	for i in 40: s.tick(); if sum.call() != 232: ok(false, "%d of 232 after %d ticks" % [sum.call(), i]); break
	ok(got.size() == 2 and a.pack.is_empty() and s.storage.plate == 123 and s.storage.wire == 109, "all of it after 4 s: %s" % [a.pack]); ok(got[0] == ["plate", 20, hub.center()] and got[1] == ["wire", 12, hub.center()], "first twenty, then what is left, by twelve of them: %s" % [got])
	begin.call(20); a.pack = {plate = 23, wire = 9}; run(s, 2.0); ok(a.pack == {plate = 3, wire = 9}, "one each: %s" % a.pack)
	# full stores, and stores with room for five
	begin.call(50); got.clear(); s.storage.plate = int(s._cap) - 5; s.storage.wire = int(s._cap) + 40; a.pack = {plate = 23, wire = 9}; run(s, 6.1); ok(a.pack == {plate = 18, wire = 9} and s.storage.plate == int(s._cap) and s.storage.wire == int(s._cap) + 40 and got == [["plate", 5, hub.center()]], "five go and nothing is lost: %s %s" % [a.pack, got])
	s.storage.plate = 0; s.storage.wire = 0; got.clear(); begin.call(0); m.best = ""; m.love.clear(); run(s, 4.0); ok(a.pack == {plate = 18, wire = 9} and got.is_empty(), "nobody, nothing"); begin.call(50); stand.call(81.0); run(s, 4.0); ok(a.load() == 27 and m.lead == 1, "too far from the stores"); stand.call(10.0); s.parts.sabbath.begin(); run(s, 4.0); ok(a.load() == 27 and m.lead == 1, "nor on the day of rest"); s.parts.sabbath._end(false); run(s, 2.1); ok(a.pack.is_empty() and s.storage.plate == 18, "then they do")
## What somebody took out of a store stays with them, what they gathered goes, also when it is the same thing.
func test_multitude_own() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var hub := s.fac.home(); a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) + 2.0)); s.players[2].pos = a.pos
	var begin := func() -> void: m.love = {A = 100.0}; m.best = "A"; m._rest = 0.0; m._look = 0.0; m._haul = 0.0; m._gather(); m._with = m._ids.slice(0, 5); m._join(null); m._way = PackedVector2Array([a.p2()]); m.lead = 1; m.since = s.time
	s.storage.plate = 100; s.storage.wire = 100; begin.call(); s.request(1, "withdraw", ["plate", 20]); run(s, 6.1); ok(a.pack == {plate = 20} and s.storage.plate == 80, "what they took out stays: %s" % a.pack)
	a.pack.plate += 7; a.pack.wire = 4; run(s, 2.1); ok(a.pack == {plate = 20} and s.storage.plate == 87 and s.storage.wire == 104, "what they gathered goes: %s" % a.pack); s.request(1, "withdraw", ["plate", 5]); run(s, 2.1); ok(a.pack == {plate = 25}, "more of it: %s" % a.pack)
	a.pack.plate -= 10; run(s, 0.2); a.pack.plate += 6; run(s, 4.0); ok(a.pack == {plate = 15}, "used up is forgotten: %s" % a.pack); s.request(1, "deposit", []); a.pack = {plate = 9}; run(s, 2.1); ok(a.pack.is_empty() and m._own.is_empty(), "and so is what they put in: %s" % a.pack)
	s.request(1, "withdraw", ["plate", 8]); run(s, 1.0); m._end(0.0); run(s, 1.0); begin.call(); a.pack.plate += 5; run(s, 4.1); ok(a.pack == {plate = 8}, "also when they walk alone for a while: %s" % a.pack); m._end(0.0); a.pack.clear(); run(s, 0.2); a.pack.plate = 8; begin.call(); run(s, 2.1); ok(a.pack.is_empty() and m._own.is_empty(), "but not beyond the last of it: %s" % a.pack)
	m._end(1e9); s.request(1, "withdraw", ["plate", 8]); begin.call(); run(s, 4.1); ok(a.pack == {plate = 8}, "taken out before they came: %s" % a.pack); s.request(2, "withdraw", ["wire", 3]); s.leave(2); ok(not m._own.has(2), "who left has nothing"); s.request(1, "withdraw", ["plate", 0]); s.request(1, "withdraw", ["gear", -5]); ok(m._own == {1: {"plate": 8}}, "nothing is nothing: %s" % m._own)
## Nobody holds more than a hundred points: what is over is taken from the others, so whoever stays near the top can be passed. And nobody falls for ever.
func test_multitude_over() -> void:
	var s := quiet_sim(["A", "B", "C"]); var m: Multitude = s.parts.multitude; m.love = {A = 98.0, B = 60.0, C = -95.0}; m.praise("A", 15.0); ok(m.love == {A = 100.0, B = 47.0, C = -95.0}, "thirteen over, from whoever has some: %s" % m.love)
	m.praise("B", 15.0); ok(m.love == {A = 100.0, B = 62.0, C = -95.0}, "nothing over, nothing taken: %s" % m.love); m.praise("A", 70.0); ok(m.love == {A = 100.0, B = 0.0, C = -95.0}, "nobody falls below nothing by what another does: %s" % m.love); m.praise("C", -30.0); ok(m.love.C == -100.0, "not below: %s" % m.love); m.take({love = {A = 500.0, B = -500.0}}); ok(m.love == {A = 100.0, B = -100.0}, "nor out of a file: %s" % m.love)
	# one feeds them every 170 s for an hour, the other as often once they are at a hundred
	m.love = {A = 100.0}; m.best = "A"; m._choose(); var elapsed := -1; for k in 3600:
		if k % 170 == 0: m.praise("A", 15.0)
		if k % 170 == 85: m.praise("B", 25.0)
		m._fade(); m._choose(); if m.best == "B" and elapsed < 0: elapsed = k
	print("  passed after %d s" % elapsed); ok(elapsed > 0, "whoever does more is followed in the end: %s" % m.love)
func test_multitude_feed() -> void:
	var s := quiet_sim(["A", "B"]); var l := shrines(s, 2); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var heard := []; s.emit = func(what, d, to = 0): if what == "toast": heard.append([d[0], d[1], to])
	run(s, 1.1); s.storage.canned = 25; var edge := func(gap: float) -> void: a.pos = s.terrain.at(l[0].center() + Vector2(0, -3.0 - gap))
	for q in [[30.0, false], [30.0, true], [6.5, false], [12.5, true]]: edge.call(q[0]); s.trust = q[1]; s.request(1, "feed", [l[0].id])
	s.trust = false; edge.call(5.5); for q in [[], ["x"], [null], [-1], [s.fac.home().id], [[l[0].id]]]: s.request(1, "feed", q)
	a.vehicle = 99; s.request(1, "feed", [l[0].id]); a.vehicle = 0; a.dead = 5.0; s.request(1, "feed", [l[0].id]); a.dead = 0.0; ok(s.storage.canned == 25 and m.love.is_empty() and heard.is_empty(), "neither from afar nor with nonsense, on wheels or fallen: %s" % [heard])
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 15 and absf(m.love.A - 15.0) < 0.01 and heard == [["A fed the multitude", "faith", 0]], "ten pots, fifteen points, all hear of it: %s" % [heard]); heard.clear()
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 15 and heard == [["They have already eaten", "bad", 1]], "not twice: %s" % [heard]); a.pos = s.terrain.at(l[1].center() + Vector2(0, -8.5)); s.request(1, "feed", [l[1].id]); edge.call(5.5); ok(s.storage.canned == 5, "but those next to them"); heard.clear(); s.time += 121.0
	s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 5 and heard == [["Missing: %d pot of manna" % (Data.MULTITUDE.feed - 5), "bad", 1]], "five are not enough: %s" % [heard]); s.storage.canned = 9; s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 9, "nor nine"); s.storage.canned = 10; s.trust = true; edge.call(11.5); s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 0, "ten are, over a bad line from a little further")
	s.time += 200.0; s.storage.canned = 50; s.parts.land.fix(0.3); run(s, 1.1); m.love.clear(); heard.clear(); s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 50 and m.love.is_empty() and heard.size() == 1 and heard[0].slice(1) == ["bad", 1], "nobody eats at a withered shrine: %s" % [heard])
	s.parts.land.fix(1.0); heard.clear(); s.request(1, "feed", [l[0].id]); ok(s.storage.canned == 40 and absf(m.love.A - 15.0) < 0.01, "and at once when it lives again: %s" % [heard])
## What a shrine says of its pilgrims is how many one sees there, however alive the land is that it was built on.
func test_multitude_living() -> void:
	var s := quiet_sim(["A"]); shrines(s, 2); var m: Multitude = s.parts.multitude; var few := []; var many := []
	for k in 101:
		s.parts.land.fix(k * 0.01); m._ids = []; m._gather(); var v: float = s.parts.land.at(m.s.fac.of("shrine")[0].center()); var says := Land.house(v); if says == 10 and m.shrines.size() != 2: few.append(k)
		if says < 10 and m.shrines.size(): many.append(k)
	ok(few.is_empty(), "10 of 10 and nobody there, land alive in hundredths: %s" % [few]); ok(many.is_empty(), "somebody comes where some stay away: %s" % [many]); s.parts.land.fix(1.0); m._gather(); s.parts.land.fix(0.36); m._gather(); ok(m.shrines.size() == 2, "who lives there does not go at once"); s.parts.land.fix(0.34); m._gather(); ok(m.shrines.is_empty(), "but in the end")
## Whom they carry for reads what went to the stores: a line for each time and not for each thing, and never one after the other.
func test_multitude_said() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var a: Sim.P = s.players[1]; var hub := s.fac.home(); a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) + 2.0)); s.players[2].pos = a.pos
	m.love = {A = 100.0}; m.best = "A"; m._gather(); m._with = m._ids.slice(0, 5); m._join(null); m._way = PackedVector2Array([a.p2()]); m.lead = 1; m.since = s.time; var heard := []; s.emit = func(what, d, to = 0): if what == "toast": heard.append([d[0], d[1], to])
	run(s, 6.0); ok(heard.is_empty(), "nothing carried, nothing said"); a.pack = {plate = 23, wire = 9}; run(s, 2.1); ok(heard == [["Carried to the stores: 23 %s and 9 %s" % [Data.ITEMS.plate.name.to_lower(), Data.ITEMS.wire.name.to_lower()], "info", 1]], "one line, to one of them: %s" % [heard]); heard.clear()
	for i in 4: a.pack.plate = a.pack.get("plate", 0) + 3; run(s, 2.0)
	ok(a.pack.get("plate", 0) == 0 and heard.is_empty(), "not one every two seconds: %s" % [heard]); run(s, 4.0); ok(heard.size() == 1 and heard[0][0] == "Carried to the stores: 12 %s" % Data.ITEMS.plate.name.to_lower(), "but all of it together: %s" % [heard]); heard.clear()
	a.pack.wire = 5; run(s, 2.1); m._end(1e9); run(s, 12.0); ok(heard.size() == 1 and heard[0][0].begins_with("Carried to the stores: 5 "), "also what came last: %s" % [heard]); run(s, 30.0); ok(heard.size() == 1, "once")
## Every machine knows which of them have eaten, so nobody is told to feed them.
func test_multitude_ate() -> void:
	var s := quiet_sim(["A"]); var l := shrines(s, 2); var m: Multitude = s.parts.multitude; s.storage.canned = 40; s.players[1].pos = s.terrain.at(l[0].center() + Vector2(0, -8.0)); run(s, 1.1); var sent := []; s.emit = func(what, d, _to = 0): if what == "multi": sent.append(d)
	ok(m._multi().size() == 10 and m._multi()[7] == PackedInt32Array(), "nobody has: %s" % [m._multi()]); s.request(1, "feed", [l[0].id]); ok(sent.size() == 1 and sent[0].size() == 10 and sent[0][7] == PackedInt32Array([l[0].id]), "told at once: %s" % [sent]); run(s, 118.0); ok(m.hello(s.players[1]).m[7] == PackedInt32Array([l[0].id]), "also whoever joins")
	run(s, 3.5); ok(m._multi()[7] == PackedInt32Array() and sent[-1][7] == PackedInt32Array(), "until they are hungry: %s" % [sent[-1]])
## Fifty who walk behind A, wherever A stands now.
func behind_(s: Sim, p: Sim.P) -> void: var m: Multitude = s.parts.multitude; m._end(0.0); m.love = {p.name: 100.0}; m.best = p.name; m._rest = 0.0; m._calm = 0.0; m._look = 0.0; m._haul = 0.0; m._gather(); m._with = m._ids.slice(0, 5); m._join(null); m._way = PackedVector2Array([p.p2()]); m.lead = p.peer; m.since = s.time
## So much raw manna as a beast asks for stays with whoever they follow, or nobody with a crowd could ever tame one.
func test_multitude_beast() -> void:
	var s := quiet_sim(["A"]); shrines(s, 6); var a: Sim.P = s.players[1]; var hub := s.fac.home(); var price: int = Data.HERD.price; a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) - 10.0)); behind_(s, a); s.storage.raw_spice = 100
	a.pack = {raw_spice = price - 1, plate = 3}; run(s, 4.1); ok(a.pack == {raw_spice = price - 1}, "less than a beast asks for stays, the rest goes: %s" % a.pack); a.pack.raw_spice = 30; run(s, 4.1); ok(a.pack == {raw_spice = price} and s.storage.raw_spice == 130 - price, "of more they leave just that: %s" % a.pack)
	a.pack.clear(); a.pos = s.terrain.at(hub.center() + Vector2(0, -float(hub.def.reach) + 2.0)); s.request(1, "withdraw", ["raw_spice", 12]); var had: int = a.pack.get("raw_spice", 0); a.pack.raw_spice = had + 9; run(s, 4.1); ok(had == 12 and a.pack.raw_spice == 12, "what was taken out by hand is enough for one: %d, %s" % [had, a.pack])
	# a store gives as much as an ass can carry, and that stays with them, too
	var ass := AnyRoom_.new(); s.add_part("room", ass); s.storage.plate = 500; a.pack.clear(); s.parts.multitude._own.clear(); s.request(1, "withdraw", ["plate", 400]); ok(a.pack.plate == Data.PACK + 60, "an ass carries more: %s" % a.pack); run(s, 6.1); ok(a.pack.plate == Data.PACK + 60, "all of it was taken by hand: %s" % a.pack)
class AnyRoom_ extends Part:
	func pack_room(_p: Sim.P) -> int: return 60
## Whoever ends a plague has done something for them, and no plague is a danger to them but the one in which nobody can see.
func test_multitude_plagues() -> void:
	var s := quiet_sim(["A", "B"]); shrines(s, 6); var m: Multitude = s.parts.multitude; var q = s.parts.plagues; var P: Dictionary = Data.MULTITUDE.points; s.level = 4; m._gather(); var a: Sim.P = s.players[1]; s.fac.add("turbine", Vector2i(26, 26), 0); ok(P.plague == 10.0, "as much as a contract gives with a house")
	m.love.clear(); q.begin("darkness"); q._deed("B"); q._deed("B"); q._deed("A"); q.finish(true); ok(m.love == {B = P.plague}, "who did most: %s" % m.love); m.love.clear(); q.begin("darkness"); q._deed("A"); q.finish(false); ok(m.love.is_empty(), "nothing for one that went by itself: %s" % m.love); q.begin("darkness"); q.finish(true); ok(m.love.is_empty(), "nor for nobody")
	for kind in ["frogs", "locusts"]:
		q.now = {}; q.begin(kind); if kind == "locusts": q._fly(m.shrines[0], m.shrines[0])
		else: q._frog(0, m.shrines[0])
		m._walk(); ok(q.now.get("kind") == kind and not m.alarm and s.players.size() == 2, "%s frighten nobody" % kind); q.frogs = []; q.finish(false)
	# the darkness: they stand where they are
	a.pos = s.terrain.at(m.shrines[0] + Vector2(-12, 0)); s.players[2].pos = s.terrain.at(Vector2(-300, 0)); behind_(s, a); run(s, 1.0); ok(m.lead == 1, "behind A"); var sent := []; s.emit = func(what, d, _to = 0): if what == "multi": sent.append(d.duplicate())
	var behind: float = m._multi()[8]; q.begin("darkness"); q.now.t = 1e9; s.tick(); ok(sent.size() == 1 and sent[0][9] == true and sent[0][8] == behind, "told at once: %s" % [sent]); var t := s.time; a.pack = {plate = 9}; var from := m.from.duplicate(); var way := m._way.duplicate()
	for i in 40: a.pos = s.terrain.at(a.p2() + Vector2(0.5, 0)); s.tick()
	ok(m.lead == 1 and m.from == from and m._way == way and a.pack == {plate = 9}, "they carry nothing and nobody joins: %s %s" % [m.lead, a.pack]); ok(absf(m._multi()[8] - behind - (s.time - t)) < 0.11 and m.hello(a).way == way, "their time stands still: %f in %f s" % [m._multi()[8] - behind, s.time - t])
	sent.clear(); q.finish(true); s.tick(); var lost: float = m._multi()[8]; ok(sent.size() >= 1 and sent[-1][9] == false and absf(sent[-1][8] - lost) < 0.001 and m.lead == 1, "until it is light: %s" % [sent]); run(s, 5.0); ok(m._multi()[8] == lost and a.pack.is_empty() and m.lead == 1, "then all goes on")
	q.begin("darkness"); q.now.t = 1e9; s.tick(); for i in 80: a.pos = s.terrain.at(a.p2() + Vector2(0.5, 0)); s.tick()
	m.since = s.time - Data.MULTITUDE.time + 0.6; run(s, 2.0); ok(m.lead == 1, "nor does their time with them run out in it"); m.since = s.time
	ok(m.lead == 1, "how far whoever they follow goes in it they cannot know"); q.finish(false); run(s, 0.7); ok(m.lead == 0, "they are 40 m away when it is light"); q.begin("darkness"); q.now.t = 1e9; m._rest = 0.0; a.pos = s.terrain.at(m.shrines[0]); run(s, 3.0); ok(m.lead == 0, "nobody sets out in the darkness")
## Whoever they follow goes up onto the Behemoth. They wait below and come along again.
func test_multitude_deck() -> void:
	var u := upon(Vector2(20, -70)); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var m: Multitude = s.parts.multitude; shrines(s, 6); s.rogue_t = 1e9; s.storm_t = 1e9; var foot := a.p2(); var q: Vector3 = a.deck; s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); ok(a.on == 0, "on the ground"); foot = a.p2()
	behind_(s, a); run(s, 1.0); ok(m.lead == 1 and m.followers() == 50 and s.fac.store_near(foot, Data.MULTITUDE.reach) != null, "they follow, and a store is near"); var got := []; s.emit = func(what, d, _to = 0): if what == "bring": got.append(d)
	s.request(1, "deck_on", [e.id, q]); ok(Village.up(a), "up there"); a.pack = {plate = 9}; run(s, 5.0); ok(m.lead == 1 and m.followers() == 50 and a.pack == {plate = 9} and got.is_empty(), "they wait, and carry nothing down: %s %s" % [m.lead, a.pack])
	var stood: Vector2 = m._way[0]; e.pos += Vector2(200, 0); run(s, 2.0); ok(m.lead == 1 and m._way[0] == stood and stood.distance_to(foot) < 1.0, "also when it drives away"); e.pos -= Vector2(200, 0); run(s, 1.0); s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); ok(a.on == 0, "down again"); run(s, 2.0); ok(m.lead == 1 and m._way[0].distance_to(a.p2()) < 1.0, "and they follow again")
	s.request(1, "deck_on", [e.id, q]); run(s, 1.0); e.pos += Vector2(200, 0); run(s, 1.0); s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); run(s, 1.0); ok(a.on == 0 and m.lead == 0, "but not to where it has driven meanwhile"); e.pos -= Vector2(200, 0); s.request(1, "deck_on", [e.id, q]); a.pos = s.terrain.at(foot); s.request(1, "deck_on", [e.id, q]); m._rest = 0.0; ok(Village.up(a), "up once more"); run(s, 2.0); ok(m.lead == 0, "nobody begins to follow somebody up there")
	# goods go to stores on the ground, never into what stands on its back
	up_deck_(a); s.request(1, "deck_build", ["crate", Vector2i(3, 3), 0]); var chest: Factory.B = s.parts.village.deck.of("crate")[0]; a.deck = q; s.tick(); s.request(1, "deck_off", [a.pos + Vector3(3, 0, 0)]); ok(a.on == 0, "down"); behind_(s, a); run(s, 5.0); ok(m.lead == 1 and a.pack.is_empty() and got.size() == 1 and chest.data.chest.is_empty() and got[0][2] != e.pos, "the next store on the ground, not the chest above them: %s %s" % [a.pack, got])
func test_multitude_save() -> void:
	var s := quiet_sim(["A"]); shrines(s, 3); var m: Multitude = s.parts.multitude; ok(m.keep().is_empty() and s.pilgrims() == 30, "nothing to keep"); var sent := []; s.emit = func(what, d, _to = 0): if what == "multi": sent.append(d)
	run(s, 10.0); ok(sent.size() == 1 and sent[0].size() == 10 and sent[0][0] == 30 and sent[0][1].size() == 3 and sent[0].slice(2, 5) == [0, PackedInt32Array(), 0.0] and sent[0][6] == false, "told once in ten quiet seconds: %s" % [sent])
	m.home = 10; ok(s.pilgrims() == 40, "ten who have no shrine"); run(s, 5.0); ok(s.pilgrims() == 40 and m.shrines.size() == 4 and m.shrines[3] == s.home() and sent.size() == 2 and sent[1][0] == 40, "stand at the cottage"); s.parts.scapegoat.goat = "A"; s.parts.scapegoat.time_left = 100.0; m.love = {A = 33.5, B = -7.0}; m._goat = "A"
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var count: Multitude = t.parts.multitude; ok(count.love == m.love and count.home == 10, "kept: %s %d" % [count.love, count.home]); t.raid_t = 1e9; t.parts.land.fix(1.0); ok(t.pilgrims() == 40, "all of them")
	t.join(1, "A"); var hi: Array = t.views.welcome(1).parts.multitude.m; ok(hi[0] == 40 and hi[1].size() == 4 and hi[2] == 0 and hi[5] == t.time, "whoever comes knows it before anything moved: %s" % [hi]); run(t, 1.1); ok(count.love.A > 33.0, "the blame counts once"); ok(count.lead == 0, "nobody is followed")
	for d in [{love = [1], home = "x"}, {love = {1: 2.0, "C": "x", "D": NAN, "": 5.0}, home = -4}, {}]: count.take(d); ok(count.love.is_empty() and count.home == 0, "strange keys: %s" % d)
	count.take({love = {A = 5}, home = 1 << 40}); count._gather(); ok(count.love == {A = 5.0} and count.shrines.size() == 27, "no end of them does not stop the world"); count.home = 0
	# in the middle of it, and as the land goes
	count.love = {A = 50.0}; t.players[1].pos = t.terrain.at(count.shrines[1]); run(t, 1.6); sent.clear(); var late: Array = t.parts.multitude.hello(t.join(2, "Late")).m; ok(late[2] == 1 and late[3].size() == 3 and late[4] > 0.0 and late[4] < late[5], "who comes in the middle knows whom, whose and since when: %s" % [late])
	t.parts.land.fix(0.39); run(t, 1.1); ok(count.shrines.size() == 3, "they stay until it is worse"); t.parts.land.fix(0.34); run(t, 1.1); ok(count.shrines.is_empty() and count.lead == 0 and t.pilgrims() > 14, "seen no more, though the machines feel them"); t.parts.land.fix(0.39); run(t, 1.1); ok(count.shrines.is_empty(), "and come back only when it is better")
## The movements of the crowd: every clip runs in a circle, nobody sinks into the ground, and they walk as far as their feet do.
func test_crowd_clips() -> void:
	var t0 := Time.get_ticks_usec(); var b := NativeFigures.bake(); print("  baked in %.1f ms" % ((Time.get_ticks_usec() - t0) * 0.001)); ok(b.size() == 48 * 408 * 8, "48 x 408 half floats"); var v := PackedFloat32Array(); var fine := true
	@warning_ignore("integer_division")
	for i in b.size() / 2: v.append(b.decode_half(i * 2)); fine = fine and is_finite(v[i])
	ok(fine, "every number is one"); ok(NativeFigures.paces().distance_to(NativeFigures.reckoned()) < 0.06, "a clip goes %s, reckoned with %s" % [NativeFigures.paces(), NativeFigures.reckoned()])
	var at := func(c: int, k: int, j: int) -> Transform3D: var o := ((c * 24 + k) * 48 + j * 3) * 4; return Transform3D(Vector3(v[o], v[o + 4], v[o + 8]), Vector3(v[o + 1], v[o + 5], v[o + 9]), Vector3(v[o + 2], v[o + 6], v[o + 10]), Vector3(v[o + 3], v[o + 7], v[o + 11]))
	var lasts := NativeFigures.lasts(); ok(lasts.size() == Data.GESTURES.names.size() and Data.GESTURES.time.size() == lasts.size(), "a length for every sign")
	for i in 5: ok(is_equal_approx(lasts[i], Data.GESTURES.time[i]) and lasts[i] <= 2.0, "%s takes %.1f s, and the crowd has 24 drawings for it" % [Data.GESTURES.names[i], lasts[i]])
	for c in 17:
		var bad := ""; var low := INF; var most := 0.0
		for j in 16:
			var step := func(a: int, d: int) -> float: var x: Transform3D = at.call(c, a, j); var y: Transform3D = at.call(c, d, j); return maxf(x.basis.x.distance_to(y.basis.x), maxf(x.basis.y.distance_to(y.basis.y), x.basis.z.distance_to(y.basis.z)))
			var top := 0.0; for k in 23: top = maxf(top, step.call(k, k + 1))
			most = maxf(most, top); var once := c >= 12   # a sign is made once: it starts and ends standing, as the first one starts
			if once: var d: Transform3D = at.call(c, 23, j); var e: Transform3D = at.call(12, 0, j); var f: Transform3D = at.call(c, 0, j); if maxf(d.basis.x.distance_to(e.basis.x), d.basis.y.distance_to(e.basis.y)) > 0.35 or maxf(f.basis.x.distance_to(e.basis.x), f.basis.y.distance_to(e.basis.y)) > 0.35: bad += " %d (not at rest)" % j
			if not once and step.call(23, 0) > 2.0 * top + 0.004: bad += " %d (%.3f, else %.3f)" % [j, step.call(23, 0), top]
		for k in 24: for q in [[14, Vector3(-0.1, 0, -0.15)], [15, Vector3(0.1, 0, -0.15)], [14, Vector3(-0.1, 0, 0.09)], [15, Vector3(0.1, 0, 0.09)], [0, Vector3(0, 0.92, 0.15)], [2, Vector3(0, 1.7, 0.13)]]: low = minf(low, (at.call(c, k, q[0]) * q[1]).y)
		ok(bad == "", "clip %d jumps at its end, joints%s" % [c, bad]); ok(low > (-0.25 if c == 7 else -0.08), "clip %d sinks %.2f m" % [c, low]);
		if c in [1, 2, 8]:   # a foot on the ground stays where it is, while the body goes as far as the crowd is reckoned with
			var way: float = NativeFigures.reckoned()[[1, 2, 8].find(c)] / 24.0; var slid := 0.0; var on := 0
			for foot in [14, 15]:
				var sole := Vector3(-0.1 if foot == 14 else 0.1, 0.0, -0.03); var y := []; for k in 24: y.append((at.call(c, k, foot) * sole).y)
				for k in 24: if maxf(y[k], y[(k + 1) % 24]) < y.min() + (0.03 if c == 2 else 0.015): var a: Vector3 = at.call(c, k, foot) * sole; var b2: Vector3 = at.call(c, (k + 1) % 24, foot) * sole; slid = maxf(slid, absf(b2.z - a.z - way)); on += 1
			ok(on >= 2 and slid < 0.03, "clip %d: a foot that stands slides %.3f m from one drawing to the next, looked at %d times" % [c, slid, on]); print("  clip %d: a standing foot slides %.3f m at most, %d drawings" % [c, slid, on])
		print("  clip %d: lowest %.3f, largest step %.3f" % [c, low, most])
## The crowd by its class, on real ground: 240 of them, 50 behind somebody.
func test_crowd_ground() -> void:
	@warning_ignore("integer_division")
	var s := sim(); var c := NativeCrowd.new(); c.setup(s.terrain.nat, 5, 1.5); var at := PackedVector2Array(); for i in 24: at.append(Vector2(-60 + i % 8 * 15, 40 + i / 8 * 20))
	c.gather(240, 240, at); c.solid(PackedInt32Array([-30, 20, 3])); c.paths(PackedInt32Array([-20, 22, 1])); c.follow(1, PackedInt32Array([0, 1, 2, 3, 4])); c.trail(PackedVector2Array([Vector2(-60, 30), Vector2(-61, 30)])); ok(c.count() == 240, "all there"); var took := []
	for k in 600: var p := s.terrain.at(Vector2(-60 + k * 0.05, 30)); var t := Time.get_ticks_usec(); c.step(1.0 / 60.0, 100.0 + k / 60.0, p, -1.57, 1, PackedVector3Array([p])); var v := c.picture(240); took.append(Time.get_ticks_usec() - t); if k == 599: ok(v.size() == 4800, "20 numbers each")
	took.sort(); print("  240 of them: %d us, at worst %d" % [took[300], took[-1]]); var off := 0.0; for i in 240: var p := c.place(i); off = maxf(off, absf(p.y - s.terrain.nat.height(p.x, p.z)))
	ok(off < 0.001, "they stand on the ground: %f" % off); ok(range(240).filter(func(i): return c.act_of(i) in [1, 2]).size() >= 50, "those who follow walk"); c.sing(true); c.follow(0, PackedInt32Array()); for k in 1800: c.step(0.05, 110.0 + k * 0.05, Vector3.ZERO, 0.0, 0, PackedVector3Array())
	ok(c.choir().w == 240.0, "and all sing: %s" % c.choir())
func _row(r: int, j: int, b: PackedByteArray) -> Transform3D:
	var v := []; for i in 12: v.append(b.decode_half((r * 48 + j * 3) * 8 + i * 2))
	return Transform3D(Vector3(v[0], v[4], v[8]), Vector3(v[1], v[5], v[9]), Vector3(v[2], v[6], v[10]), Vector3(v[3], v[7], v[11]))
## A foot that stands stays where it is, in every picture and not only from one drawing to the next: ten who walk after somebody, then run.
func test_crowd_feet() -> void:
	var s := sim(); var c := NativeCrowd.new(); c.setup(s.terrain.nat, 5, 1.5); var o := Vector2(-60, 40); c.gather(10, 10, PackedVector2Array([o])); var b := NativeFigures.bake(); var row := _row.bind(b)
	c.follow(1, PackedInt32Array([0])); var at := o; var from := {}; var worst := {1: 0.0, 2: 0.0}; var seen := {1: 0, 2: 0}
	for k in 1500:
		var v := 1.7 if k < 900 else 6.0; at.x += v / 120.0; c.step(1.0 / 120.0, 100.0 + k / 120.0, s.terrain.at(at), -PI * 0.5, 1 if k < 900 else 2, PackedVector3Array()); if k < 500 or absi(k - 900) < 240: from.clear(); continue
		var p := c.picture(0)
		for i in 10:
			var act := c.act_of(i); var e := i * 20; if act not in [1, 2] or p[e + 18] >= 1.0: continue
			var me := Transform3D(Basis(Vector3(p[e], p[e + 4], p[e + 8]), Vector3(p[e + 1], p[e + 5], p[e + 9]), Vector3(p[e + 2], p[e + 6], p[e + 10])), Vector3(p[e + 3], p[e + 7], p[e + 11]))
			for foot in [14, 15]:
				var sole := Vector3(-0.1 if foot == 14 else 0.1, 0.0, -0.03); var q: Vector3 = (row.call(int(p[e + 16]), foot) * sole).lerp(row.call(int(p[e + 17]), foot) * sole, p[e + 18]); var id: int = i * 2 + foot - 14
				@warning_ignore("integer_division")
				if q.y > 0.012 or int(p[e + 16]) / 24 != int(p[e + 17]) / 24: from.erase(id); continue
				var w := me * q; if not from.has(id): from[id] = w; continue
				worst[act] = maxf(worst[act], Vector2(w.x - from[id].x, w.z - from[id].z).length()); seen[act] += 1
	print("  a standing foot moves %.3f m at most where they walk (%d pictures), %.3f where they run (%d)" % [worst[1], seen[1], worst[2], seen[2]]); ok(seen[1] > 200 and worst[1] < 0.08, "walking %s %s" % [worst, seen]); ok(seen[2] > 10 and worst[2] < 0.12, "running")
## A shrine on a bank: nobody stays in the water, whoever crosses it wades.
func test_crowd_water() -> void:
	var t := sim().terrain; var at := PackedVector2Array(); for i in 4000:
		var p := Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0; if t.wet(p.x, p.y) or range(8).filter(func(k): var q := p + Vector2.from_angle(k * TAU / 8.0) * 9.0; return t.wet(q.x, q.y)).size() not in [2, 3, 4]: continue
		at.append(p); at.append(p); if at.size() == 12: break
	ok(at.size() == 12, "banks enough: %d" % at.size()); var stay := []; var over := 0; var low := 0.0
	for on: bool in [false, true]:
		var c := NativeCrowd.new(); c.setup(t.nat, 5, 1.5); if on: c.water(t.level)
		c.gather(120, 120, at); var count := 0
		for k in 4000:
			c.sing(k > 2000 and k < 3000); c.alarm(k > 3400); c.step(0.1, 100.0 + k * 0.1, Vector3.ZERO, 0.0, 0, PackedVector3Array())
			if k % 20 == 0: for i in 120: var p := c.place(i); var wet_at := t.wet(p.x, p.z); count += int(wet_at and c.act_of(i) not in [1, 2]); if on: over += int(wet_at); low = minf(low, p.y - t.level)
		stay.append(count)
	print("  in the water without and with a word of it: %s, on their way through it %d, deepest %.2f" % [stay, over, low]); ok(stay[0] > 200 and stay[1] == 0, "nobody stays there: %s" % [stay]); ok(low > -1.01, "nor walks on the bed of a deep one: %f" % low)
## Whoever sneaks sets the feet as far aside at any frame rate.
func test_sneak_rates() -> void:
	var wide := []
	for hz: int in [30, 60, 240]:
		var f := NativeFigures.new(); f.setup(1); var id := f.spawn(0, 1.0); var p := Vector3(5, 0, 5); var most := 0.0; var legs := 0.0
		for i in hz * 6:
			p.z -= 1.0 / hz; f.put(id, p, 0.0, 0.0, 3, 1.0, 0.0, 0, 0.0, 0.0); f.update(1.0 / hz, p, 100.0, [], 1)
			if i > hz: for j in 2: var foot := f.joint(id, 14 + j).origin; var hip := f.joint(id, [6, 10][j]).origin; most = maxf(most, absf(foot.x - p.x)); legs = maxf(legs, absf(atan2(foot.x - hip.x, hip.y - foot.y)))
		wide.append(most); ok(legs < 0.55, "%d frames: a leg %.0f degrees aside" % [hz, rad_to_deg(legs)])
	print("  furthest aside at 30, 60, 240 frames: ", wide); ok(absf(wide[0] - wide[1]) < 0.06 and absf(wide[2] - wide[1]) < 0.06, "as far at any rate: %s" % [wide])
