extends "res://tests/rules_spec.gd"
## The wonders and the temple, and what is given for them and for a rank.

## A bank with water before it: [where one stands, which way they look]. Looked for from the middle outward.
func bank_(s: Sim) -> Array:
	for r in range(60, 900, 6): for i in 48:
		var q := Vector2.from_angle(i * TAU / 48.0) * float(r); if s.terrain.wet(q.x, q.y) or absf(q.x) > 900.0 or absf(q.y) > 900.0: continue
		for j in 8:
			var l := Wonders.crossing(s.terrain, q, j * TAU / 8.0); if l.is_empty() or l[0].distance_to(l[1]) < 14.0: continue
			var m: Vector2 = (l[0] + l[1]) * 0.5; if s.terrain.level - s.terrain.height(m.x, m.y) > Data.SWIM.head + 0.3: return [q, j * TAU / 8.0]
	return []
func wonder_(level := 9) -> Array:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.threat = -1e6; s.level = level; s.clock = 0.4; s.rules.plagues = false; s.join(1, "A"); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	return [s, s.parts.wonders, s.players[1], heard]
## Goods for a wonder, at the altar and nowhere else. It waits, is called once, and not again before the next day.
func test_wonder_offering() -> void:
	var q := wonder_(); var s: Sim = q[0]; var o: Wonders = q[1]; var p: Sim.P = q[2]; var heard: Array = q[3]; var c := Wonders.price("sun", s.cost_mul())
	s.request(1, "wonder_offer", ["sun"]); ok(o.ready.is_empty() and "Build an altar first" in toasts_(heard)[-1], "no altar: %s" % [toasts_(heard)]); var b := s.fac.add("altar", Vector2i(12, 12), 0); p.pos = s.terrain.at(b.center() + Vector2(0, 60)); s.request(1, "wonder_offer", ["sun"]); ok(o.ready.is_empty(), "nor from afar")
	p.pos = s.terrain.at(b.center() + Vector2(0, 4)); var had: float = s.storage.canned; s.request(1, "wonder", ["sun"]); ok(o.on.is_empty(), "nothing is called that nobody offered for"); s.request(1, "wonder_offer", ["sun"]); ok(o.ready.has("sun") and s.storage.canned == had - c.canned and s.storage.refined == 1000 - c.refined, "paid: %s" % [s.storage.canned])
	s.request(1, "wonder_offer", ["sun"]); ok(s.storage.canned == had - c.canned, "one of each waits, no more"); s.storage.glass = 0; s.request(1, "wonder_offer", ["rock"]); ok(not o.ready.has("rock") and s.storage.steel == 1000, "without the goods nothing"); s.storage.glass = 1000
	for bad in [[], [3], ["moon"], [null], ["last"]]: s.request(1, "wonder_offer", bad); s.request(1, "wonder", bad)
	ok(o.ready.keys() == ["sun"] and o.on.is_empty(), "strange words do nothing"); p.pos = s.terrain.at(Vector2(200, 0)); s.request(1, "wonder", ["sun"]); ok(o.on.has("sun") and o.ready.is_empty() and told_(heard, "wonder").size() == 1, "called from anywhere")
	p.pos = s.terrain.at(b.center() + Vector2(0, 4)); s.request(1, "wonder_offer", ["sun"]); ok(not o.ready.has("sun") and "It was already called today" in toasts_(heard)[-1], "once a day"); s.days += 1; s.request(1, "wonder_offer", ["sun"]); ok(o.ready.has("sun"), "and the next day again")
	s.crew = 1; ok(Wonders.price("rock", s.cost_mul()).steel == 40, "dearer for a crew")
	s.construction.hurt(b, 1e9); ok(s.fac.all.has(b.id), "nobody breaks the altar")
## The clock stands for its minutes on the host and at every client, and only while there is a sun.
func test_wonder_sun() -> void:
	var q := wonder_(); var s: Sim = q[0]; var o: Wonders = q[1]; var d := Data.WONDERS.sun; o.ready.sun = true; s.clock = 0.9; s.request(1, "wonder", ["sun"]); ok(o.on.is_empty() and o.ready.has("sun"), "not by night, and it is not lost"); s.clock = 0.7; s.request(1, "wonder", ["sun"]); ok(o.on.has("sun"), "in the evening")
	var at := s.clock; run(s, d.last - 1.0); ok(absf(s.clock - at) < 1e-5, "it stands: %f" % (s.clock - at)); run(s, 2.0); ok(o.on.is_empty() and s.mod("day") == 1.0, "and is over"); at = s.clock; run(s, 14.4); ok(absf(s.clock - at - 0.01) < 0.0002, "time goes on as ever")
	s.clock = 0.5; s.days += 1; o.ready.sun = true; s.parts.plagues.begin("darkness"); s.request(1, "wonder", ["sun"]); ok(not o.on.has("sun"), "there is none to stand still in the darkness")
## A road from bank to bank. The water is away from it for people, raiders and whoever is let down there, and comes back upon the raiders.
func test_wonder_waters() -> void:
	var q := wonder_(); var s: Sim = q[0]; var o: Wonders = q[1]; var p: Sim.P = q[2]; var h := bank_(s); ok(h.size() == 2, "a bank"); if h.is_empty(): return
	var t := s.terrain; ok(Wonders.crossing(t, Vector2.ZERO, 0.0).is_empty(), "no water, no road"); o.ready.waters = true; p.pos = t.at(Vector2.ZERO); s.request(1, "wonder", ["waters", h[0].x, h[0].y, h[1]]); ok(o.on.is_empty(), "not from afar")
	for bad in [["waters"], ["waters", "x", 0.0, 0.0], ["waters", NAN, 0.0, 0.0], ["waters", INF, 0.0, 0.0]]: s.request(1, "wonder", bad)
	p.pos = t.at(h[0]); s.request(1, "wonder", ["waters", h[0].x, h[0].y, h[1] + PI]); s.request(1, "wonder", ["waters", h[0].x, h[0].y, h[1]]); ok(o.on.has("waters"), "it parts"); if o.on.is_empty(): return
	var r: Dictionary = o.on.waters; ok(not t.wet(r.a.x, r.a.y) and not t.wet(r.b.x, r.b.y), "from dry ground to dry ground"); var mid: Vector2 = (r.a + r.b) * 0.5; var side: Vector2 = (r.b - r.a).normalized().orthogonal() * (Data.WONDERS.waters.wide + 1.0)
	ok(o.dry(mid) and not o.dry(mid + side) and not s._over_head(mid) and s.seats.ground(t.at(mid)).y == t.height(mid.x, mid.y), "one stands on the bed"); var enemy := s.spawn("enemy", mid, "raider"); var other := s.spawn("enemy", r.a - (r.b - r.a).normalized() * 8.0, "raider"); for e in [enemy, other]: e.state = "stagger"; e.hp = 1e6
	r.t = 0.05; s.parts.dev.still = true; s.tick(); ok(o.on.is_empty() and s._over_head(mid), "it returns"); ok(not s.ents.has(enemy.id) and s.ents.has(other.id), "upon the raiders on the road, and no others")
## Whoever is near the rock heals, also right after a blow and while the rivers are blood, and nobody builds on it.
func test_wonder_rock() -> void:
	var q := wonder_(); var s: Sim = q[0]; var o: Wonders = q[1]; var p: Sim.P = q[2]; var at := Vector2.INF
	for i in 400: var x := Vector2.from_angle(i * 2.4) * (120.0 + i); if Wonders.site(s.fac, s.terrain, x, 0.0).is_finite(): at = x; break
	ok(at.is_finite(), "a place for it"); p.pos = s.terrain.at(at); o.ready.rock = true; s.request(1, "wonder", ["rock", at.x, at.y, 0.0]); ok(o.on.has("rock") and s.fac.kept(o.on.rock.at), "there it stands, and keeps its place"); if o.on.is_empty(): return
	s.parts.plagues.begin("blood"); p.hp = 50.0; p.hurt_t = 99.0; o.second(); ok(p.hp == 50.0 + Data.WONDERS.rock.mend, "it heals beside it, right after a blow and in blood: %.1f" % p.hp); run(s, 3.0); ok(p.hp >= 50.0 + Data.WONDERS.rock.mend * 3.0, "%.1f" % p.hp); p.pos = s.terrain.at(at + Vector2(30, 0)); p.hp = 50.0; o.second(); ok(p.hp == 50.0, "not from afar")
	ok(not Wonders.site(s.fac, s.terrain, at, 0.0).is_finite(), "not two in one place"); o.on.rock.t = 0.05; var c: Vector2 = o.on.rock.at; s.tick(); ok(not s.fac.kept(c), "gone, and the place is free")
## Under the cloud serpents hear neither people nor harvesters there. It goes with whoever called it.
func test_wonder_cloud() -> void:
	var q := wonder_(); var s: Sim = q[0]; var o: Wonders = q[1]; var p: Sim.P = q[2]; var at := Vector2.INF; for i in 900: var x := Vector2.from_angle(i * 2.4) * (150.0 + i * 0.5); if not s.terrain.is_rock(x.x, x.y) and not s.terrain.wet(x.x, x.y): at = x; break
	s.clock = 0.5; p.pos = s.terrain.at(at); p.moving = true; p.run = true; var e := s.spawn("harvester", at + Vector2(10, 0)); e.dig = true; ok(s.serpents.noises().size() >= 2, "they are heard"); o.ready.cloud = true; s.request(1, "wonder", ["cloud"]); ok(o.on.has("cloud") and s.serpents.noises().is_empty(), "and under the cloud they are not: %s" % [s.serpents.noises()])
	var w := s.spawn("worm", at); w.state = "circle"; ok(o.spare(p, 15.0, w) == 0.0, "one that circles there passes over"); w.state = "emerge"; ok(o.spare(p, 15.0, w) == 15.0, "but its jaws are its jaws"); s.ents.erase(w.id)
	e.pos = at + Vector2(200, 0); ok(s.serpents.noises().size() == 1, "out there they are heard still"); var h := s.fac.add("thumper", Factory.tile(s.terrain.at(at)), 0); h.timer = 9.0; ok(s.serpents.noises().any(func(count): return count[1] >= 28.0), "and a ram's horn everywhere")
	p.pos = s.terrain.at(at + Vector2(40, 0)); run(s, 3.0); ok(o.on.cloud.at.distance_to(at + Vector2(40, 0)) < 1.0, "it goes along"); s.join(2, "B"); s.players[2].pos = s.terrain.at(at); s.leave(1); ok(o.leader().name == "B" and o.state().on.cloud.by == 2, "and with another when they are gone"); s.leave(2); s.tick(); ok(o.leader() == null, "alone it stays")
## What waits, what lasts and what was called today are there again, and strange saves do no harm.
func test_wonder_save() -> void:
	var q := wonder_(); var s: Sim = q[0]; var o: Wonders = q[1]; var h := bank_(s); s.days = 3; o.ready = {waters = true, sun = true, cloud = true}; var p: Sim.P = q[2]; p.pos = s.terrain.at(h[0]); s.request(1, "wonder", ["waters", h[0].x, h[0].y, h[1]]); s.request(1, "wonder", ["cloud"]); s.request(1, "wonder", ["sun"]); o.ready.rock = true
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var u: Wonders = t.parts.wonders; ok(u.ready.keys() == ["rock"] and u.on.keys().size() == 3 and u.called == o.called and u.spent("sun"), "%s %s" % [u.ready, u.on.keys()]); ok(u.on.waters.a == o.on.waters.a and t.mod("day") > 100.0 and u.on.cloud.who == "A", "as they were")
	for bad in [{on = 3}, {on = {sun = {}}}, {on = {waters = {t = 5.0, who = "x", a = Vector2.INF, b = Vector2.ZERO}}}, {on = {rock = {t = 5.0, who = "x"}}}, {on = {sun = {t = NAN, who = "x"}}}, {ready = {}, called = []}, {ready = [3, "moon"], called = {moon = 3, sun = "x"}}]: u.take(bad); ok(u.on.is_empty() and u.ready.is_empty() and u.called.is_empty(), "nothing out of %s" % bad)
	u.take({called = {sun = 99}}); ok(u.called.sun == t.day(), "no day to come"); ok(u.keep().called.sun == t.day() and Wonders.new().keep().is_empty(), "nothing is saved when nothing was")
## Puts the manna of a rank out of the ground, and lets the sim notice.
func dug(s: Sim, rank: int) -> void: s.spice.nat.extracted = s.spice.reserve * (Data.PROPHECIES[rank].pct + 0.000001); s.progress.second()
## From rank 5 on a rank asks for goods besides manna, given at the scriptorium in any portions.
func test_offering() -> void:
	var s := sim(); s.join(1, "A"); s.raid_t = 1e9; var o: Offering = s.parts.offering; var p: Sim.P = s.players[1]; var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	for r in range(1, 5): ok(Data.offer(r, 0).is_empty(), "rank %d asks for nothing" % r)
	dug(s, 6); ok(s.level == 4, "manna alone brings no rank 5: %d" % s.level); var ask := Data.offer(5, 0); ok(o.lacks() == ask and ask == {gear = 150}, "it asks %s" % [ask])
	ok(toasts_(heard).filter(func(text): return text.contains("offering")).size() == 1, "the crew hears of it"); s.progress.second(); ok(toasts_(heard).filter(func(text): return text.contains("offering")).size() == 1, "once")
	var b := s.fac.add("study", Vector2i(30, 30), 0); s.storage.gear = 100; p.pos = s.terrain.at(Vector2(200, 200)); s.request(1, "offer", [""]); ok(o.given().is_empty() and s.storage.gear == 100, "only at the scriptorium")
	p.pos = s.terrain.at(b.center() + Vector2(4, 0)); for a in [[], [5], [null], ["gear", "gear"], [{}]]: s.request(1, "offer", a)
	s.request(1, "offer", ["plate"]); s.request(1, "offer", ["nothing"]); ok(o.given().is_empty() and s.storage.plate == 1000, "junk and what is not asked take nothing")
	p.dead = 3.0; s.request(1, "offer", [""]); ok(o.given().is_empty(), "the fallen give nothing"); p.dead = 0.0
	heard.clear(); s.request(1, "offer", ["gear"]); ok(o.given() == {gear = 100} and s.storage.gear == 0 and o.lacks() == {gear = 50} and told_(heard, "offered")[0].slice(1) == [[{gear = 100}, 5], 0], "a part of it: %s" % [told_(heard, "offered")])
	heard.clear(); s.request(1, "offer", [""]); ok(toasts_(heard) == ["Nothing in the stores to give"], "%s" % [toasts_(heard)]); s.progress.second(); ok(s.level == 4, "not yet")
	ok(s.views.welcome(1).parts.offering.given == {gear = 100}, "who joins hears what is given")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.offering.given() == {gear = 100} and t.level == 4 and t.parts.offering.told == 5, "kept in the save")
	var bad: Dictionary = s.to_save(); bad.parts.offering = {given = {gear = 9000, plate = 5, x = 1, steel = "a"}, level = 5, told = "x"}; t = Sim.from_save(bad); ok(t.parts.offering.given() == {gear = 150}, "capped at what is asked: %s" % [t.parts.offering.given()])
	bad.parts.offering = {given = 7, level = "x"}; ok(Sim.from_save(bad).parts.offering.given().is_empty(), "nonsense is nothing")
	s.storage.gear = 80; heard.clear(); s.request(1, "offer", [""]); ok(s.storage.gear == 30 and o.lacks().is_empty(), "the rest, and no more"); s.progress.second(); ok(s.level == 5, "both are there: %d" % s.level)
	ok(o.given().is_empty() and told_(heard, "offered")[-1][1] == [{}, 6] and o.lacks() == Data.offer(6, 0), "and the next one asks anew")
	# goods first, then the manna
	s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[5].pct; s.storage.steel = 1000; s.storage.circuit = 1000; s.request(1, "offer", [""]); s.progress.second(); ok(s.level == 5 and o.lacks().is_empty(), "waits for the manna"); dug(s, 6); ok(s.level == 6, "and comes with it")
	s.request(1, "offer", [""]); offer_all(s); dug(s, 16); offer_all(s); ok(s.level == Data.PROPHECIES.size() - 1, "every rank in turn: %d" % s.level); ok(o.lacks().is_empty() and s.parts.offering.given().is_empty(), "nothing is asked after the last")
	heard.clear(); s.request(1, "offer", [""]); ok(toasts_(heard) == ["Nothing is needed right now"], "%s" % [toasts_(heard)])
	# the console puts a rank there without an offering
	var q := dev_world_(); var c: Sim = q[0]; c.raid_t = 1e9; dug(c, 6); c.storage.gear = 20; c.players[1].pos = c.terrain.at(c.home()); c.fac.add("study", Factory.tile(c.players[1].pos) + Vector2i(2, 0), 0); c.request(1, "offer", [""]); ok(c.level == 4 and c.parts.offering.given() == {gear = 20}, "a part"); dev_(q, 1, "rank 8"); ok(c.level == 8 and c.parts.offering.given().is_empty() and c.parts.offering.lacks() == Data.offer(9, 0), "rank 8 at once, without an offering: %d" % c.level)
	ok(Data.offer(10, 1).goldwork == int(snappedf(Data.PROPHECIES[10].offer.goldwork * float(Data.CREWS[1].cost), 5.0)) and Data.offer(10, 1).goldwork > Data.offer(10, 0).goldwork, "a larger crew gives more")
## The Psalm of Skill quickens what is raised, and nothing else.
func test_skill() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var made := []
	for i in 2:
		var b := s.fac.add("smelter", Vector2i(14 + i * 6, 14), 0); s.parts.trowel.set_tier(b, i + 1); s.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 5000}; s.fac.add("belt3", Vector2i(16 + i * 6, 14), 0); s.fac.add("crate", Vector2i(17 + i * 6, 14), 0); made.append(b)
	for i in 6: s.fac.add("turbine", Vector2i(14 + i * 3, 30), 0)
	var count := func() -> Array:
		var was := made.map(func(b: Factory.B): return b.inv.ore_fe); run(s, 120.0); return range(2).map(func(i): return float(was[i] - made[i].inv.ore_fe))
	var before: Array = count.call(); var draw := s.fac.draw; s.psalms.skill = 10; var after: Array = count.call()
	ok(absf(after[0] - before[0]) <= 1.0, "tier I as it was: %s, %s" % [before, after]); ok(absf(after[1] / before[1] - Data.psalm(s.psalms, "skill")) < 0.05, "tier II quicker: %s, %s" % [before, after]); ok(is_equal_approx(s.fac.draw, draw), "for no more power")

# ---------------------------------------------------------------- the temple of Solomon
## [a quiet world, what it said, the part, the site, looking that way]. The hub of `sim` is far enough away.
func temple_(who := ["A"], rot := 0) -> Array:
	var s := quiet_sim(who); var heard := []; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	s.contract_t = 1e9; s.rules.plagues = false; var b := s.fac.add("temple", Vector2i(16, 16), rot); s.construction.built(b); run(s, 1.1); heard.clear(); return [s, heard, s.parts.temple, b]
## Everything the stage at work wants lies there but for `less` of its first good.
func heap_(t: Temple, less := 0) -> void: t.have = Data.temple_cost(t.stage, t.s.crew); t.have[t.have.keys()[0]] -= less; t._look()
func raise_(t: Temple, count: int) -> void: for g in Data.TEMPLE.gifts.keys().slice(t.stage, t.stage + count): t.s.request(1, "temple_gift", [g]); heap_(t)
func test_temple_stages() -> void:
	var T := Data.TEMPLE; var q := temple_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var t: Temple = q[2]; var b: Factory.B = q[3]; var probe := Probe_.new(); s.add_part("probe", probe)
	ok(T.stages.size() == 7 and T.gifts.size() == 7 and T.gifts.values().all(func(g): return g.key in Data.MODS and g.key not in ["machines", "digging", "harvesters", "price", "market", "research", "regrow"]), "seven and seven, and none of them earns"); for i in 7: ok(Data.temple_cost(i, 0).keys().all(func(k): return Data.ITEMS.has(k)) and Data.temple_cost(i, 1).values().max() > Data.temple_cost(i, 0).values().max(), "stage %d wants what there is, and more of a crew" % (i + 1))
	ok(t.state() == {id = b.id, stage = 0, have = {}, given = [], next = "", haul = false} and t.hello(s.players[1]) == t.state() and t.keep().is_empty() and s.views.slow_state().parts.temple == t.state(), "a bare site: %s" % [t.state()]); ok(t.wants() == Data.temple_cost(0, 0) and t.surplus("plate") == 1000 - T.keep, "the first stage")
	heap_(t, 1); run(s, 2); ok(heard.is_empty() and t.stage == 0, "one is missing"); heap_(t); run(s, 3); ok(toasts_(heard) == ["Everything for the foundation is there. Choose its gift at the plans"] and t.stage == 0, "all there: said once, %s" % [toasts_(heard)]); heard.clear()
	s.request(2, "temple_gift", ["storehouse"]); var cap := s._cap; ok(t.stage == 1 and t.given == ["storehouse"] and t.next == "" and t.have.is_empty(), "then the gift finishes it"); ok(told_(heard, "temple_up") == [["temple_up", [1], 0]] and toasts_(heard) == ["B chose The storehouse for the temple", "The foundation stands. Stores hold 20% more"], "%s" % [toasts_(heard)])
	ok(is_equal_approx(s.mod("stores"), 1.2) and is_equal_approx(cap, s.fac.cap() * 1.2) and is_equal_approx(s.views.slow_state().mods.stores, 1.2), "stores hold more at once"); ok(probe.told.has(["temple", "", [1]]) and told_(heard, "page").size() == 1, "and it is a page of the chronicle"); ok(told_(heard, "ach").is_empty(), "no deed yet")
	heard.clear(); s.request(1, "temple_gift", ["feet"]); s.request(1, "temple_gift", ["feet"]); s.request(1, "temple_gift", ["storehouse"]); ok(t.next == "feet" and toasts_(heard).size() == 1, "one gift is given once"); s.request(2, "temple_gift", ["lamps"]); ok(t.next == "lamps" and toasts_(heard).back() == "B chose Lamps of gold for the temple", "anybody may think again")
	# a crew that grew wants more, and nothing that lies there is lost
	t.have = {plate = 100}; heap_(t, 1); var had := t.have.duplicate(); s.roster.grow("B"); t.second(); ok(t.have == had and t.wants() == Dictionary(Data.temple_cost(1, 1)).merged({}, true).keys().reduce(func(r, k): r[k] = Data.temple_cost(1, 1)[k] - had[k]; return r, {}), "a stranger no more: %s" % [t.wants()])
	# and a world with dear or cheap goods wants its share
	for hard in ["more", "less"]: s._rule("goods", hard); var c := Data.temple_cost(1, 1, s.measure("goods")); ok(t.cost() == c and c.keys().all(func(k): return t.wants().get(k, 0) == maxi(0, c[k] - had.get(k, 0))), "goods %s: %s" % [hard, t.wants()])
	s._rule("goods", "more"); ok(Data.temple_cost(1, 1, 1.5).keys().all(func(k): return absf(Data.temple_cost(1, 1, 1.5)[k] - Data.temple_cost(1, 1)[k] * 1.5) <= 5.0) and t.cost() == Data.temple_cost(1, 1, 1.5), "half as much again"); s._rule("goods", "usual")
	raise_(t, 0); heap_(t); ok(t.stage == 2 and is_equal_approx(s.mod("draw"), 0.9), "the second"); for g in T.gifts: s.request(1, "temple_gift", [g]); if t.next == g: heap_(t)
	ok(t.stage == 7 and t.done() and t.given.size() == 7 and told_(heard, "ach").filter(func(m): return m[1] == "solomon").size() == 1, "all seven: %s" % [t.given]); for g: Dictionary in T.gifts.values(): ok(is_equal_approx(s.mod(g.key), 1.0 + g.gain), g.name)
	ok(t.wants().is_empty() and t.next == "" and not t.haul, "nothing more is wanted"); heard.clear(); s.request(1, "temple_haul", [true]); s.request(1, "temple_gift", ["feet"]); s.request(1, "temple_give", []); run(s, 3); ok(not t.haul and t.next == "" and t.stage == 7 and toasts_(heard).is_empty(), "and nothing more happens")
	ok(Verses.what("temple", [3]) == "the molten sea" and Verses.what("temple", [0]) == "0" and Verses.what("temple", [99]) == "99", "what the chronicle calls it")
	q = temple_(); s = q[0]; s.request(1, "temple_gift", ["feet"]); ok(toasts_(q[1]).is_empty(), "alone, nobody is told what they chose")
	# one in each garden, on rock
	s = quiet_sim(["A"]); ok(s.fac.can_place("temple", Vector2i(16, 16)) == "" or s.fac.can_place("temple", Vector2i(16, 16)) != "Something is already here", "nothing in the way"); s.fac.add("temple", Vector2i(16, 16), 0); ok(s.fac.can_place("temple", Vector2i(40, 40)) == "You already have one. Take it down first", s.fac.can_place("temple", Vector2i(40, 40)))
	var free := 0; for i in [1, 5, 9]:
		var world := Sim.new(i); var count := 0; for y in range(-48, 33, 8): for x in range(-48, 33, 8): count += int(world.fac.can_place("temple", Vector2i(x, y)) == "")
		free += int(count > 0); print("  temple: garden %d has %d places for it near home" % [i, count])
	ok(free == 3, "there is room in every garden: %d of 3" % free)
	# almost level: its floor lies flat, and the first step of the stair has to be low enough for a foot
	var w := Sim.new(1); var steep := 0; for y in range(-60, 61, 4): for x in range(-60, 61, 4):
		var lo := INF; var hi := -INF; for j in range(0, 17, 4): for i in range(0, 17, 4): var g := w.terrain.height((x + i) * Data.TILE, (y + j) * Data.TILE); lo = minf(lo, g); hi = maxf(hi, g)
		var why: String = w.fac.can_place("temple", Vector2i(x, y)); if hi - lo > 1.2: steep += int(why == "Needs flat rock"); ok(why != "", "%.1f m uneven at %d, %d" % [hi - lo, x, y])
	ok(steep > 0, "slopes are refused for being slopes, %d of them" % steep)

func test_temple_waters() -> void:
	var q := temple_(); var s: Sim = q[0]; var t: Temple = q[2]; var p: Sim.P = s.players[1]; s.parts.land.fix(Data.LAND.neither); var won := []
	for k in 2: p.hp = 20.0; p.hurt_t = 0.0; run(s, 2.0); won.append(p.hp - 20.0); s.request(1, "temple_gift", ["waters"]); heap_(t)
	ok(won[0] > 0.0 and absf(won[1] / won[0] - 1.0 - Data.TEMPLE.gifts.waters.gain) < 0.05, "still waters heal: %s" % [won])
## Streams bring what it wants and not one more, whatever else lies on them, and nothing gets lost.
func test_temple_stream() -> void:
	var q := temple_(); var s: Sim = q[0]; var t: Temple = q[2]; var b: Factory.B = q[3]; var f := s.fac; var want := Data.temple_cost(0, 0); var a: String = want.keys()[0]; var k2: String = want.keys()[1]
	var from: Array = []; for i in 3:
		from.append(f.add("crate", Vector2i(10, 17 + i * 4), 0)); for x in range(12, 16): f.add("belt3", Vector2i(x, 17 + i * 4), 0)
	from[0].inv = {a: 300}; from[1].inv = {k2: 200}; from[2].inv = {ore_cu = 50}; run(s, 60); var there := func(k: String) -> int:
		var count: int = t.have.get(k, 0) + b.inv.get(k, 0) + from.reduce(func(m, c): return m + c.inv.get(k, 0), 0); count += f.all.values().filter(func(l): return Factory.beltlike(l) and l.item == k).size(); return count
	ok(t.have.get(a, 0) == 300 and t.have.get(k2, 0) == 200, "two streams: %s" % [t.have]); ok(not t.have.has("ore_cu") and there.call("ore_cu") == 50 and f.at(Vector2i(15, 25)).item == "ore_cu", "what is not wanted stops its stream"); ok(f.nat.out_of(b.id, Data.IDX[a]) == 0, "it gives nothing out")
	# mixed on one stream: the wrong one holds up the rest, as at every machine
	t.have[a] = want[a] - 7; t._look(); from[0].inv = {a: 40}; run(s, 30); ok(t.have[a] == want[a] and there.call(a) == want[a] + 33, "seven more and no other: %d of %d" % [t.have[a], want[a]]); ok(t.stage == 0, "the other good is missing yet")
	t.have[k2] = want[k2] - 5; t._look(); s.request(1, "temple_gift", ["feet"]); from[1].inv = {k2: 30}; run(s, 10); ok(t.stage == 1 and there.call(k2) == 25 and b.inv.is_empty(), "finished with the last one, the rest waits outside")
	# in the middle of a second, and taken along by a save
	want = Data.temple_cost(1, 0); a = want.keys()[0]; f.nat.set_want(b.id, Factory.pack({})); for c in from: c.inv = {}
	for l: Factory.B in f.all.values(): if Factory.beltlike(l): l.item = ""
	t._look(); from[0].inv = {a: 200}; run(s, 5.5); var sum: int = there.call(a); ok(sum == 200 and b.inv.get(a, 0) + t.have.get(a, 0) > 0, "on its way: %d" % sum); var s2 := again_(s); var t2: Temple = s2.parts.temple; var b2 := t2.site(); ok(t2.stage == 1 and t2.given == ["feet"] and t2.have.get(a, 0) == t.have.get(a, 0) + b.inv.get(a, 0) and b2.inv.is_empty(), "kept in the save, with what had just come")
	t2.have[a] = want[a] - 3; t2._look(); run(s2, 60); ok(t2.have[a] == want[a], "it goes on, and still not one too many: %d" % t2.have[a])
	# what lies in it from another stage goes to the stores
	b2.inv = {"ore_cu": 4, a: 3}; var cu: int = s2.storage.ore_cu; var had: int = s2.storage[a]; t2._collect(b2); ok(s2.storage.ore_cu == cu + 4 and s2.storage[a] == had + 3 and b2.inv.is_empty(), "nothing vanishes")
	f.nat.set_want(f.at(Vector2i(10, 17)).id, Factory.pack({a: 5})); f.nat.set_want(987654, PackedInt32Array()); f.nat.set_want(b.id, PackedInt32Array([1, 2])); f.nat.set_want(b.id, PackedInt32Array()); ok(true, "nonsense")

func test_temple_stop() -> void:
	var q := temple_(); var s: Sim = q[0]; var t: Temple = q[2]; var b: Factory.B = q[3]; var want := Data.temple_cost(0, 0); var k: String = want.keys()[1]; var c: Part = s.parts.chariots
	var l := [s.fac.add("stop", Vector2i(12, 20), 2), s.fac.add("stop", Vector2i(32, 30), 0), s.fac.add("stop", Vector2i(12, 12), 0), s.fac.add("stop", Vector2i(20, 33), 0), s.fac.add("stop", Vector2i(24, 12), 0)]
	ok(l.map(func(o): return Temple.touches(b, o)) == [true, true, false, false, true], "beside it, but neither at the corner nor a tile away: %s" % [l.map(func(o): return Temple.touches(b, o))]); c._sync()
	for o: Factory.B in l: c.stops[o.id].mode = c.UNLOAD; o.inv = {k: 100, "ore_cu": 30}
	c.stops[l[4].id].mode = c.LOAD; run(s, 1.0); ok(t.have == {k: 2 * Data.TEMPLE.stop}, "%s after a second" % [t.have]); run(s, 4.0); ok(t.have == {k: 200} and l[0].inv == {ore_cu = 30} and l[1].inv == {ore_cu = 30}, "two stops are empty of it: %s" % [t.have]); ok([l[2], l[3], l[4]].all(func(o): return o.inv.get(k, 0) == 100), "one at the corner, one apart, one that loads")
	t.have[k] = want[k] - 6; l[0].inv = {k: 50}; run(s, 3); ok(t.have[k] == want[k] and l[0].inv == {k: 44}, "no more than it wants"); t.have = {}; s.parts.sabbath.begin(); ok(s.resting(), "the seventh day"); run(s, 3); ok(t.have.is_empty(), "no hand is stirred")

## At the plans, whichever way it looks: where the front of the model is, by the same turn as in `BuildView.yaw`.
func test_temple_give() -> void:
	var T := Data.TEMPLE; for rot in 4:
		var q := temple_(["A"], rot); var s: Sim = q[0]; var heard: Array = q[1]; var t: Temple = q[2]; var b: Factory.B = q[3]; var p: Sim.P = s.players[1]; var want := Data.temple_cost(0, 0); var k: String = want.keys()[0]; var o := Basis(Vector3.UP, -PI * 0.5 - rot * PI * 0.5) * Vector3(T.desk.y, 0, -T.desk.x); var at := Temple.desk(b)
		ok(at.is_equal_approx(b.center() + Vector2(o.x, o.z)), "looking to %d: %s" % [rot, at]); var before := Temple.stair(b) - b.center(); ok(absf(before.length() - Temple.STAIR) < 0.01 and before.normalized().dot(Vector2(Factory.DIRS[rot])) > 0.99 and Factory.gap(b, Temple.stair(b)) > 1.0, "and the stair before it")
		p.pack = {k: 30, "ore_cu": 9}; p.pos = s.terrain.at(at + Vector2(T.reach + 1.0, 0)); s.request(1, "temple_give", []); ok(p.pack == {k: 30, "ore_cu": 9} and t.have.is_empty(), "too far"); s.trust = true; s.request(1, "temple_give", []); ok(t.have == {k: 30} and p.pack == {ore_cu = 9} and toasts_(heard).back() == "Unloaded 30 items", "online a little further: %s" % [toasts_(heard)]); s.trust = false
		p.pos = s.terrain.at(at); s.request(1, "temple_give", []); ok(p.pack == {ore_cu = 9} and toasts_(heard).back() == "The temple needs nothing that you carry", "nothing for it"); if rot: continue
		p.pack = {k: 30}; for away in ["dead", "vehicle", "worm", "on"]: p.set(away, 5); s.request(1, "temple_give", []); p.set(away, 0); ok(p.pack == {k: 30}, "not with %s" % away)
		t.have[k] = want[k] - 4; s.request(1, "temple_give", []); ok(t.have[k] == want[k] and p.pack == {k: 26}, "only what is missing"); t.have = want.duplicate(); t.have[k] -= 4; t._look(); s.request(1, "temple_gift", ["quiet"]); s.request(1, "temple_give", []); ok(t.stage == 1 and p.pack == {k: 22}, "with the last load it stands")

## Pilgrims fetch what the stores can spare, and it is off until somebody switches it on.
func test_temple_haul() -> void:
	var T := Data.TEMPLE; var q := temple_(); var s: Sim = q[0]; var heard: Array = q[1]; var t: Temple = q[2]; var b: Factory.B = q[3]; var want := Data.temple_cost(0, 0); var most: String = want.keys().reduce(func(x, y): return x if want[x] >= want[y] else y); s.parts.land.fix(1.0)
	for i in 5: s.fac.add("shrine", Vector2i(-30 + i * 4, 40), 0)
	s.construction.recount(); ok(s.pilgrims() == 50, "fifty"); run(s, 5); ok(t.have.is_empty(), "off at first"); s.request(1, "temple_haul", [true]); ok(t.haul, "on"); var had: int = s.storage[most]; run(s, 20.0); var count: int = t.have.get(most, 0); ok(absi(count - 100) <= 5 and s.storage[most] == had - count and t.have.size() == 1, "%d in 20 s, of what is missing most" % count)
	var walks := told_(heard, "temple_haul"); ok(walks.size() == 2 and walks[0] == ["temple_haul", [50, Temple.stair(b)], 0], "they are seen to go every %d s: %s" % [T.every, walks]); run(s, 400); ok(want.keys().all(func(k): return s.storage[k] == T.keep or not t.wants().has(k)), "and leave the last of everything: %s" % [want.keys().map(func(k): return s.storage[k])]); heard.clear(); run(s, 30); ok(told_(heard, "temple_haul").is_empty(), "nobody goes for nothing")
	# not what the crew saves up for
	s.techs.erase("temple"); s.storage[most] = 1000; s.goals = [["tech", "temple", "A"]]; var goal := s.economy.tech_items("temple"); ok(t.surplus("steel") == int(s.storage.steel) - T.keep - goal.steel or t.surplus("steel") == 0, "a goal is kept as well"); s.storage.steel = T.keep + goal.steel + 3; t.have.erase("steel"); if want.has("steel"): run(s, 300); ok(s.storage.steel == T.keep + goal.steel, "%d steel is left" % s.storage.steel)
	s.goals = []; s.hoard = {steel = 7}; ok(t.surplus("steel") == maxi(0, int(s.storage.steel) - T.keep - 7), "nor what the market has to leave"); s.hoard = {}
	# when nobody goes out
	var rests := func(what: String) -> void: t.have = {}; s.storage[most] = 1000; run(s, 5); ok(t.have.is_empty(), what)
	s.parts.sabbath.begin(); rests.call("the seventh day"); s.parts.sabbath._end(false); var m: Multitude = s.parts.multitude; m.dark = true; t.have = {}; t._fetch(b); ok(t.have.is_empty(), "darkness"); m.dark = false; m.alarm = true; t._fetch(b); ok(t.have.is_empty(), "an alarm"); m.alarm = false
	t._fetch(b); ok(t.have == {most: 5}, "five in a second: %s" % [t.have]); m.home = 2000; s.construction.recount(); t.have = {}; t._fetch(b); ok(t.have == {most: int(T.most * T.carry)}, "no more than a hundred of them: %s" % [t.have]); s.request(1, "temple_haul", [false]); t._fetch(b); ok(t.have == {most: int(T.most * T.carry)}, "off again")
	m.home = 0; for o: Factory.B in s.fac.of("shrine").duplicate(): s.construction.take_down(o)
	s.construction.recount(); s.request(1, "temple_haul", [true]); t.have = {}; t._fetch(b); ok(t.have.is_empty(), "without pilgrims nobody")

## Nothing takes down or turns what has begun. Before the first stage it goes as it came.
func test_temple_down() -> void:
	var q := temple_(); var s: Sim = q[0]; var heard: Array = q[1]; var t: Temple = q[2]; var b: Factory.B = q[3]; s.players[1].pos = s.terrain.at(b.center()); s.request(1, "rotate", [b.id]); ok(b.rot == 1 and Factory.turns(b), "a bare site turns")
	var had := s.storage.duplicate(); s.request(1, "temple_gift", ["feet"]); s.request(1, "temple_haul", [true]); t.haul = false; t.have = {plate = 5, sand = 70}; s.fac.nat.put_inv(b.id, Data.IDX.steel, 4); t._look(); ok(b.data.begun and not b.data.stays, "begun"); heard.clear(); s.request(1, "rotate", [b.id]); ok(b.rot == 1 and told_(heard, "bupd").size() == 1 and told_(heard, "bupd")[0][1][1] == 1, "it turns no more, and whoever tried hears how it stands")
	s.request(1, "remove", [b.id]); var cost: Dictionary = Data.BUILDINGS.temple.cost; ok(t.site() == null and t.state().is_empty() and t.keep().is_empty() and t.next == "", "gone, as if it had never been"); ok(s.storage.plate == had.plate + cost.plate + 5 and s.storage.sand == had.sand + 70 and s.storage.steel == had.steel + cost.steel + 4, "all of it is paid back: %s" % [[s.storage.plate - had.plate, s.storage.sand - had.sand, s.storage.steel - had.steel]])
	had = s.storage.duplicate(); run(s, 2.2); t.undone(); ok(s.storage == had, "once")
	b = s.fac.add("temple", Vector2i(16, 16), 0); s.construction.built(b); run(s, 1.1); raise_(t, 1); ok(t.stage == 1 and b.data.stays and s.fac.held(b) == "The temple stays" and not Factory.turns(b), "the foundation stands"); heard.clear(); had = s.storage.duplicate()
	s.request(1, "remove", [b.id]); ok(t.site() == b and s.storage == had and toasts_(heard) == ["The temple stays"], "%s" % [toasts_(heard)]); s.construction.hurt(b, 1e9); ok(b.hp == b.maxhp and s.ruins.is_empty() and s.fac.nat.prey(b.center().x, b.center().y) != b.id and s.fac.nat.lured(b.center().x, b.center().y) != b.id, "nothing hurts it, and nobody tries")
	s.parts.dev._do_build_remove(dev_ask(s, b)); ok(t.site() == b, "nor does the console"); var u := again_(s); ok(u.fac.held(u.parts.temple.site()) == "The temple stays", "the same after loading, from the first moment")
	# gone all the same: what stood is remembered, and goes on where it is placed again
	t.have = {gear = 9}; s.construction.destroy(b, false); run(s, 1.1); ok(t.stage == 1 and t.have == {gear = 9} and t.state().id == 0 and t.state().given.size() == 1 and s.mod("strike") > 1.0, "the gifts stay"); s.request(1, "temple_gift", ["feet"]); s.request(1, "temple_give", []); s.request(1, "temple_haul", [true]); ok(t.next == "" and not t.haul, "nobody works on nothing"); u = again_(s); ok(u.parts.temple.stage == 1 and u.parts.temple.have == {gear = 9} and u.parts.temple.site() == null, "kept without a building")
	b = s.fac.add("temple", Vector2i(16, 16), 2); s.construction.built(b); run(s, 1.1); ok(s.fac.held(b) != "" and t.state().id == b.id and t.wants().get("gear", 0) == Data.temple_cost(1, 0).get("gear", 9) - 9, "and goes on")
	ok("temple" in Data.TABLET_NOT and "temple" in Data.NOT_ALONE and not s.parts.flood.cargo().any(func(r): return r.id == "temple"), "neither carved nor taken along")
func dev_ask(s: Sim, b: Factory.B) -> RefCounted: var a = s.parts.dev.Ask.new(); a.p = s.players[1]; a.w = PackedStringArray(["build_remove"]); a.building = b.id; return a

## A save may say anything, and a client may ask anything.
func test_temple_nonsense() -> void:
	var q := temple_(); var s: Sim = q[0]; var t: Temple = q[2]; var b: Factory.B = q[3]; var was := t.state()
	for a in [[], [null], [7], ["nonsense"], [{}], [["feet"]], [true, false], [NAN], [""]]: for act in ["temple_gift", "temple_haul", "temple_give"]: if not (act == "temple_haul" and a and a[0] is bool): s.request(1, act, a)
	ok(t.state() == was, "nothing came of it: %s" % [t.state()]); s.players[1].dead = 5.0; s.request(1, "temple_gift", ["feet"]); s.request(1, "temple_haul", [true]); ok(t.state() == was, "nor of the dead"); s.players[1].dead = 0.0
	var e := sim(); e.join(1, "A"); for act in [["temple_gift", ["feet"]], ["temple_haul", [true]], ["temple_give", []]]: e.request(1, act[0], act[1])
	ok(e.parts.temple.state().is_empty() and e.parts.temple.keep().is_empty() and not e.to_save().parts.has("temple"), "without a site there is nothing to say")
	var k: String = Data.temple_cost(2, 0).keys()[0]; var most: int = Data.temple_cost(2, 0)[k]
	for r in [[{}, 0, [], {}], [{stage = 3}, 0, [], {}], [{stage = 99, given = ["feet", "feet", "quiet", 5, null, "x"], have = {k: 1e30, "nonsense": 5, "ore_cu": 7}, next = "feet", haul = 3}, 2, ["feet", "quiet"], {k: most}], [{stage = -4, given = ["feet"], have = [], next = 7}, 0, [], {}], [{stage = 1.0, given = "feet"}, 0, [], {}], [{stage = 2, given = ["feet", "quiet"], have = {k: NAN}}, 2, ["feet", "quiet"], {}], [{stage = 2, given = ["feet", "quiet"], have = {k: -5}, next = "lamps", haul = true}, 2, ["feet", "quiet"], {}], [{stage = 2, given = ["feet", "quiet"], have = {k: "9"}}, 2, ["feet", "quiet"], {}]]:
		t.take(r[0]); ok(t.stage == r[1] and t.given == r[2] and t.have == r[3], "%s is %s" % [r[0], t.state()]); ok(b.data.stays == (t.stage > 0) and not t.given.has(t.next), "the building knows"); s.fac.nat.set_inv(b.id, Factory.pack({})); run(s, 1.1)
	t.take({stage = 7, given = Data.TEMPLE.gifts.keys(), have = {plate = 3}, next = "feet", haul = true}); ok(t.done() and t.have.is_empty() and t.next == "" and not t.haul and t.state().given.size() == 7, "a finished one"); run(s, 3); var u := again_(s); ok(u.parts.temple.state() == t.state() and is_equal_approx(u._cap, u.fac.cap() * 1.2), "kept, and the stores are as large as they were"); ok(SimSaveCheck.sound(bytes_to_var(var_to_bytes(s.to_save()))), "a sound save")
	# a world from before there was one
	var d: Dictionary = bytes_to_var(var_to_bytes(sim().to_save())); d.parts.erase("temple"); u = Sim.from_save(d); u.join(1, "A"); run(u, 3); ok(u.parts.temple.state().is_empty(), "an old world")

## The ark is never laid over it, no stream or pilgrim brings anything under water, and the next garden begins without.
func test_temple_flood() -> void:
	var s := ended(); s.parts.flood._far = 40.0; var b := s.fac.add("temple", Vector2i(5, 5), 0); var t: Temple = s.parts.temple; s.fac.add("shrine", Vector2i(-20, 5), 0); for x in range(-58, 58, 2): for y in range(-58, 58, 2): if s.fac.can_place("crate", Vector2i(x, y)) == "": s.fac.add("crate", Vector2i(x, y), 0)
	s.construction.recount(); raise_(t, 2); s.request(1, "temple_haul", [true]); pour(s); var f: Flood = s.parts.flood; ok(f.phase == 1 and t.site() == b and s.fac.count.hub == 1, "the ark found a place"); ok(not f.ground().intersects(Rect2i(b.pos, Vector2i(16, 16))) and not f.ground().intersects(Rect2i(-3, -3, 6, 6)), "beside the temple and the hub: %s" % f.ground())
	t.have = {}; run(s, 3); ok(t.have.is_empty(), "nobody fetches while the waters rise"); s.fac.hinder(b.id, "flood", 0.0); t._look(); s.fac.add("belt3", Vector2i(4, 8), 0).item = t.wants().keys()[0]; run(s, 2); ok(t.have.is_empty() and s.fac.at(Vector2i(4, 8)).item != "", "nothing goes in under water")
	s.players[1].on = 0; s.players[1].pos = s.terrain.at(Temple.desk(b)); s.players[1].pack = t.wants(); s.request(1, "temple_give", []); ok(t.have.is_empty(), "by hand neither"); var count := f.heir(); ok(count.parts.temple.stage == 0 and count.parts.temple.given.is_empty() and count.mod("strike") == 1.0 and count.parts.temple.state().is_empty() and count.fac.of("temple").is_empty(), "the next garden begins without")
	# another machine takes over
	s = temple_(["A", "B"])[0]; t = s.parts.temple; raise_(t, 3); s.request(1, "temple_gift", ["lamps"]); t.have[t.wants().keys()[0]] = 12; var u := Sim.from_save(bytes_to_var(var_to_bytes(s.saving.to_pass([2])))); ok(u.parts.temple.state() == t.state() and u.views.welcome().parts == {}, "it goes along"); u.join(7, "B"); ok(u.views.welcome(7).parts.temple == t.state() and u.views.welcome(7).stats.mods == s.views.slow_state().mods, "and whoever joins hears all of it")
