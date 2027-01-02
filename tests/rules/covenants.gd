extends "res://tests/rules_spec.gd"
## The gardens after the first: covenants, what a crew brings and how a world grows and passes on.

func test_covenants() -> void:
	ok(Data.COVENANTS.size() == 8 and Data.COVENANTS.values().all(func(c): return c.get("mods", {}).keys().all(func(k): return String(k) in Data.MODS)), "eight, and every mod is one")
	for id: String in ["", "summer", "first"]:
		var s := under(id); var day := 0.0; var night := 0.0; s.clock = 0.25; while s.clock < 0.75: s.clock += Data.day_step(s.clock, 0.1, s.mod("day")); day += 0.1
		var k := 3.0 if id == "summer" else 1.0; ok(absf(day - 720.0 * k) < 1.0, "%s: %.1f s of day" % [id, day]); s.clock = 0.75; night = 0.0; while s.clock < 1.25: s.clock += Data.day_step(fmod(s.clock, 1.0), 0.1, s.mod("day")); night += 0.1
		ok(absf(night - 720.0) < 1.0, "%.1f s of night" % night)
		s.clock = 0.4; var at := s.clock; s.tick(); ok(is_equal_approx(s.clock - at, 0.1 / 1440.0 / k), "and so does the world"); s.storm_t = 60.0; var most := 0.0; for i in 4000: s._second(); most = maxf(most, s.storm)
		ok((most == 0.0 and s.storm_t == 60.0) == (id == "summer"), "%s: a storm of %.2f" % [id, most])
	for id: String in ["", "narrow", "first"]:
		var s := under(id); var had := s.storage.duplicate(); var p: Sim.P = s.players[1]; var line_ := []; var row := Vector2i.ZERO
		for y in range(-30, 30): if line_.is_empty() and range(20, 32).all(func(x): return s.fac.can_place("belt1", Vector2i(x, y)) == "" and s.fac.can_place("belt1", Vector2i(x, y + 1)) == "" and s.fac.can_place("stop", Vector2i(x, y + 2)) == ""): row = Vector2i(20, y); line_ = range(10).map(func(x): return [Vector2i(20 + x, y), 0])
		var heard := []; s.emit = func(m, d, _p = 0): if m == "toast": heard.append(d[0])
		p.pos = s.terrain.at(Vector2(row) * 2.0); s.request(1, "line", ["belt1", line_]); var count: int = had.plate - s.storage.plate; ok(count == (20 if id == "narrow" else 10) and s.fac.count.belt1 == 10, "%s: ten streams for %d" % [id, count])
		for q in line_: s.request(1, "remove", [s.fac.at(q[0]).id])
		ok(s.storage == had, "and all of it comes back"); s.request(1, "line", ["track", line_]); count = had.plate + had.steel - s.storage.plate - s.storage.steel; ok(count == (5 if id == "narrow" else 10) and s.fac.count.track == 10, "%s: ten tiles of track for %d" % [id, count]); s.request(1, "build", ["stop", row + Vector2i(1, 1), 3]); var b := s.fac.at(row + Vector2i(1, 1)); ok(b != null, "a stop"); if b == null: continue
		ok(Factory.price(b, s.covenant).plate == (20 if id == "narrow" else 40), "a stop costs %s" % [Factory.price(b, s.covenant)]);
		var full: int = 20 if id == "narrow" else 40; for broken: bool in [false, true]:
			if broken: s.construction.destroy(b)
			else: b.hp = 0.0
			var plates: int = s.storage.plate; s.repair.mend_around(p); b = s.fac.at(row + Vector2i(1, 1)); var paid: int = plates - s.storage.plate; ok(b != null and b.hp == b.maxhp and paid == ceili(full * Data.MEND), "%s: %s for %d plates" % [id, "put up again" if broken else "mended", paid]); if b == null: break
		if b == null: continue
		s.storage = had.duplicate(); s.economy.pay(Factory.part(Factory.price(b, s.covenant), 1.0)); for q in line_: s.economy.pay(Factory.price(s.fac.at(q[0]), s.covenant))
		var cash := 1e7; s.credits = cash; var had2 := s.storage.duplicate(); s.request(1, "chariot_buy", [b.id]); var c: Array = s.parts.chariots.list; ok(c.size() == 1, "%s: a chariot %s %s" % [id, heard, s.fac.stop_tile(b)]); if c.size() != 1: continue
		ok(is_equal_approx(cash - s.credits, Data.CHARIOT.price * s.cost_mul() * (0.5 if id == "narrow" else 1.0)) and had2.steel - s.storage.steel == (13 if id == "narrow" else 25), "it costs %.0f and %d steel" % [cash - s.credits, had2.steel - s.storage.steel]); s.request(1, "chariot_cart", [c[0].id, 1]); s.request(1, "chariot_cart", [c[0].id, -1]); s.parts.chariots.sell(c[0]); ok(s.storage == had2, "and gives back what it took")
		for q in line_ + [[b.pos, 0]]: s.request(1, "remove", [s.fac.at(q[0]).id])
		ok(s.storage == had, "so does all the rest"); s.gifts = {belt1 = 1}; s.request(1, "line", ["belt1", line_.slice(0, 3)]); ok(had.plate - s.storage.plate == (4 if id == "narrow" else 2), "one is a gift")
		ok(s.parts.tablets._price("belt1") == {plate = 2 if id == "narrow" else 1}, "a tablet pays the same")
	for id: String in ["", "giants", "first"]:
		var s := under(id); s.level = 0; var first := INF; var near := INF; var away: Sim.P = s.players[1]; away.pos = s.terrain.at(Vector2(0, 5)); var many := {}; var there := {}
		for i in 36000: s.tick(); for e: Sim.Ent in s.ents.values(): if e.kind == "worm" and e.sub == "old": first = minf(first, i * 0.1); near = minf(near, e.pos.distance_to(s.home())); many[e.id] = true; there[e.state] = true
		ok((first < 301.0 and many.size() == 4) if id == "giants" else first == INF, "%s: the first after %.0f s, %d in an hour" % [id, first, many.size()]); ok(near >= 200.0, "never nearer than %.0f m" % near); ok(is_equal_approx(s.market.price("tooth"), 300.0 if id == "giants" else 150.0) and s.market.price("plate") == 2.5, "%.0f for a scale" % s.market.price("tooth")); s.credits = 0.0; ok(is_equal_approx(s.market.sell("tooth", 20), under("").market.sell("tooth", 20) * (2.0 if id == "giants" else 1.0)), "and that is what twenty bring: %.0f" % s.credits)
	for id: String in ["", "ear", "first"]:
		var s := under(id); var o := under(""); var open := []; for i in Data.ERGS.size(): if s.spice.bears(i): open.append(i); if id == "ear": ok(absf(s.spice.erg_total[i] / o.spice.erg_total[i] - 1.0 / 0.48) < 0.021, "field %d: %.3f times" % [i, s.spice.erg_total[i] / o.spice.erg_total[i]])
		var again := reopened(s); ok(range(Data.ERGS.size()).filter(again.spice.bears) == open and again.spice.erg_total == s.spice.erg_total and again.spice.erg_left == s.spice.erg_left, "%s: the same fields in a save" % id)
		ok(open == ([0, 2, 4, 7] if id == "ear" else range(8)) and absf(s.spice.reserve / o.spice.reserve - 1.0) < 0.001, "%s: %s, %.0f in all" % [id, open, s.spice.reserve]); s.level = 16; s.credits = 1e12; s.request(1, "charter", [1]); s.request(1, "charter", [2]); ok(s.claims[2] and s.claims[1] == (id != "ear"), "a field without any has no charter")
		var part := func(l: int) -> float: return open.reduce(func(count, i): return count + (s.spice.erg_total[i] if Data.ERGS[i].level <= l else 0.0), 0.0) / s.spice.reserve
		for l in range(1, Data.PROPHECIES.size()): ok(part.call(l - 1) >= float(Data.PROPHECIES[l].pct) - 0.001, "%s: rank %d is within reach: %.3f of %.3f" % [id, l, part.call(l - 1), Data.PROPHECIES[l].pct])
	for id: String in ["", "swords", "first"]:
		var s := under(id); s.level = 14; s.raid_t = 100.0; s.rep.fill(-50.0); var raids := 0; for i in 20000: s.parts.wrath.anger(i % 4, 1.0); s._raid_second(); raids += int(not s.raid.is_empty())
		ok((raids == 0) == (id == "swords"), "%s: %d s of raids" % [id, raids]); s = under(id); s.level = 15; s.great = true; s.raid_t = 1e9; for i in 100: s._raid_second()
		ok(s.raid.is_empty() == (id == "swords"), "%s: the last rank" % id); s.objective = Data.step("raid"); s.raids_won = 0; s.progress.look(); ok((s.objective > Data.step("raid")) == (id == "swords"), "the guide goes on"); ok(is_equal_approx(s.market.price("plate"), 2.5 * (0.9 if id == "swords" else 1.0)), "%.3f for a plate" % s.market.price("plate")); s.credits = 0.0; ok(is_equal_approx(s.market.sell("plate", 100), under("").market.sell("plate", 100) * (0.9 if id == "swords" else 1.0)), "and sold")
		var g := s.spawn("harvester", Vector2.ZERO, "leviathan"); g.hopper = 100.0; s.credits = 0.0; s.crawlers.bulk(g, 100.0, 6.0); ok(is_equal_approx(s.credits, 600.0 * s.cost_mul() * (0.9 if id == "swords" else 1.0)), "and abroad: %.0f" % s.credits)
	for id: String in ["", "vine", "first"]:
		var s := under(id); ok(s.mod("land_heal") == (2.0 if id == "vine" else 1.0), "it heals"); var b := s.fac.add("smelter", Vector2i(40, 40), 0); s.parts.land.fix(0.0); run(s, 3); ok(is_equal_approx(s.fac.nat.felt(b.id).x, 1.0 if id == "vine" else 1.12), "%s: a withered smelter works %.2f times as fast" % [id, s.fac.nat.felt(b.id).x])
	var back := func(id: String) -> float: var s := under(id); s.parts.land.fix(0.45); var c := SpiceField.center(s.spice.seek(Data.erg_center(0), [])); s.spice.take(c, 1e9, 0.0); run(s, 40.05); return s.spice.amount_at(c)
	var usual: float = back.call(""); ok(usual > 0.0 and absf(back.call("vine") / usual - 2.0) < 0.02 and is_equal_approx(back.call("first"), usual), "manna is back twice as fast")
	var made := {}; var drawn := {}
	for id: String in ["", "tongues", "first"]:
		var s := under(id); s.parts.land.fix(0.45); s.fac.add("reactor", Vector2i(60, 40), 0).inv = {canned = 50}; for i in 20: s.fac.add("turbine", Vector2i(60 + i * 3, 60), 0)
		var b := s.fac.add("smelter", Vector2i(40, 40), 0); s.fac.set_recipe(b, "plate"); b.inv = {ore_fe = 1000}
		for i in 200: run(s, 1); b.out = {}
		made[id] = s.fac.made.get("plate", 0); drawn[id] = s.fac.draw; ok(s.fac.sat == 1.0, "enough power")
	ok(absf(made.tongues / float(made[""]) - 1.2) < 0.08 and made.first == made[""], "plates: %s" % [made]); ok(is_equal_approx(drawn.tongues / drawn[""], 1.333) and drawn.first == drawn[""], "power: %s" % [drawn])
	for k in Data.MODS: ok(under("first").mod(k) == 1.0, "%s as it was" % k)

## Everything that is offered does what it is for before anybody there has learned it, given what it runs on.
func test_aboard_alone() -> void:
	var s := laden(); var f: Flood = s.parts.flood; f.chosen = "first"; var offered: Array = f.cargo().filter(func(r): return r.kind == "building").map(func(r): return r.id); ok(offered.size() > 12, "%s" % [offered])
	for k: String in offered:
		f.rows = [{part = "flood", kind = "building", id = k, name = "", icon = "", who = "", data = null}]; var count := f.heir(); count.raid_t = 1e9; count.storm_t = 1e9; count.rogue_t = 1e9; count.contract_t = 1e9; count.rules.plagues = false; count.clock = 0.5; var p := count.join(1, "A"); var d: Dictionary = Data.BUILDINGS[k]
		if k != "reactor": count.fac.add("generator", Vector2i(-30, 4), 0).inv = {fuel = 20}
		count.construction.recount(); run(count, 1.0); var spot := Vector2i.MAX; for mid: Vector2 in [Vector2(60, 0), Data.erg_center(0)]: for x in range(-20, 20): for y in range(-20, 20): if spot == Vector2i.MAX: var t := Vector2i(mid * 0.5) + Vector2i(x, y); if count.fac.can_place(k, t) == "": spot = t
		ok(spot != Vector2i.MAX, k + " has a place"); if spot == Vector2i.MAX: continue
		p.pos = count.terrain.at(Vector2(spot) * 2.0); var had := {gen = count.fac.gen, cap = count._cap, credits = count.credits, life = count.parts.land.at(Vector2(spot) * 2.0)}; count.request(1, "build", [k, spot, 0]); var b := count.fac.at(spot); ok(b != null and Factory.given(b) and not count.economy.has_tech(d), k + " stands, and nobody knows how"); if b == null: continue
		ok(_works(count, b, had), k + " does what it is for")
func _works(world: Sim, b: Factory.B, had: Dictionary) -> bool:
	var c := b.center(); var made := func(r: String, of: Dictionary) -> bool: world.request(1, "recipe", [b.id, r]); b.inv = of; run(world, 30.0); return world.fac.made.get(r, 0) > 0
	match b.type:
		"silo": run(world, 1.0); return world._cap > had.cap
		"derrick", "sandpump", "windtrap": var e := b.pos + Vector2i(b.size, 0); world.fac.add("belt1", e, 0); var full := world.fac.add("crate", e + Vector2i(1, 0), 0); run(world, 30.0); return full != null and not full.inv.is_empty()
		"grove": world.parts.land.fix(0.5); world.parts.land.fix(-1.0); run(world, 120.0); return world.parts.land.at(c) > 0.55
		"refinery": return made.call("refined", {raw_spice = 30})
		"worm_pen": return made.call("bile", {feed = 10})
		"field", "vineyard", "fold": world.parts.land.fix(1.0); b.inv = {water = 8, wheat = 8}; run(world, 45.0); return world.fac.made.get(Data.recipes_for(b.type)[0], 0) > 0
		"bakehouse": return made.call("bread", {wheat = 8, water = 4})
		"seller": world.fac.add("crate", b.pos + Vector2i(-6, 0), 0); b.inv = {plate = 50}; run(world, 20.0); return world.credits > had.credits
		"solar": run(world, 1.0); return world.fac.gen > had.gen
		"generator", "reactor": b.inv = {fuel = 10} if b.type == "generator" else {canned = 10}; run(world, 2.0); return world.fac.gen > had.gen
		"thumper": run(world, 0.2); return world.serpents.noises().any(func(q): return q[0] == c and q[1] > 20.0)
		"turret": var e := world.spawn("enemy", c + Vector2(6, 0), "raider"); e.maxhp = 1e4; e.hp = 1e4; world.defence.second(); return e.hp < 1e4
		"harpoon": var e := world.spawn("worm", c + Vector2(9, 0)); e.state = "circle"; e.maxhp = 1e4; e.hp = 1e4; world.defence.second(); return e.hp < 1e4
		"repair": var o := world.fac.add("crate", b.pos + Vector2i(-3, 0), 0); world.construction.hurt(o, 20.0); var was := o.hp; run(world, 2.0); return o.hp > was
		"barracks": run(world, 40.0); return world.ents.values().any(func(e): return e.kind == "guard" and e.home == b.id)
		"dock": var h := world.spawn("harvester", Data.erg_center(0)); return world.worms.carryall(h)
		"potter": world.storage.merge(Data.CLAY.cost.duplicate(), true); world.request(1, "clay_wake", [b.id]); run(world, 2.0); return world.parts.servants.house(b).all.size() == 1
		"shrine": world.parts.land.fix(1.0); return world.parts.land.pilgrims() == 10
		"altar":
			for i: String in Data.WONDERS.rock.cost: world.storage[i] = 10000
			world.request(1, "wonder_offer", ["rock"]); return world.parts.wonders.ready.has("rock")
		"catapult", "statue": return true   # one is climbed into, whoever built it, and the other one stands there
	return false

## With half the fields the second charter comes at rank 5. Until then the guide goes on without it, and then it comes back to it once.
func test_guide_ear() -> void:
	var c := Data.step("charter")
	for id: String in ["ear", "", "swords"]:
		var s := under(id); var told := []; s.emit = func(m, d, _p = 0): if m == "obj": told.append(d[0])
		s.level = 3; s.objective = Data.step("raid"); s.raids_won = 1; s.progress.look(); s.progress.look(); if id != "ear": ok(s.objective == c, "%s: the charter comes next" % id); continue
		ok(s.objective == c + 1 and told.back() == c + 1, "left out: %s" % [told]); var cash := s.credits; s.stats.autos = 1; s.progress.look(); ok(s.objective == Data.step("steel") and s.credits > cash, "later steps do not wait"); s = reopened(s); s.join(1, "A"); s.level = 4; s.progress.look(); ok(s.objective == Data.step("steel"), "nor at rank 4")
		s.level = 5; s.progress.look(); ok(s.objective == c, "now one can be had"); s = reopened(s); s.join(1, "A"); s.progress.look(); ok(s.objective == c, "it stays so in a save"); s.credits = 1e6; s.request(1, "charter", [2]); ok(s.claims[2], "bought"); s.progress.look(); ok(s.objective == Data.step("steel"), "and on where they were: %d" % s.objective)
		for i in 5: s.progress.look()
		ok(s.objective == Data.step("steel"), "once"); s = under(id); s.level = 6; s.objective = c; s.progress.look(); ok(s.objective == c, "whoever is far enough does it in its turn"); s.claims[2] = true; s.progress.look(); ok(s.objective == c + 1, "and goes on")
		var bad := s.to_save(); bad.put_off = 7; ok(Sim.from_save(bad).put_off == "", "nonsense in a save")

## A machine that came along does in a tablet what it does by hand.
func test_tablet_brought() -> void:
	for came: bool in [true, false]:
		var s := under("first"); s.techs.erase("fuel"); s.brought = ["refinery"] if came else []; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(80, 0)); s.parts.tablets._add(Pattern.sound({name = "Fuel", size = Vector2i(3, 3), rows = [["refinery", 0, 0, 0, "fuel", ""]]})[0], "A")
		var at := Vector2i.MAX; for x in range(30, 50): for y in range(-10, 10): if at == Vector2i.MAX and s.fac.can_place("refinery", Vector2i(x, y)) == "": at = Vector2i(x, y)
		s.request(1, "tablet_lay", [s.parts.tablets.list[0].id, at, 0]); run(s, 1.0); var b := s.fac.at(at); ok(b != null and b.type == "refinery" and (b.recipe == "fuel") == came, "came along: %s, and makes %s" % [came, b.recipe if b else "nothing"])

## They hunt whoever is near, but no young garden near its home. Later every second one goes for what is loudest.
func test_giants() -> void:
	var s := under("giants"); s.level = 0; s.emit = func(_m, _d, _p = 0): pass
	var f: Flood = s.parts.flood; f._cross(); var e: Sim.Ent = s.ents.values().filter(func(row): return row.sub == "old")[0]; ok(e.state == "roam" and e.pos.distance_to(s.home()) >= 300.0 and e.to.distance_to(s.home()) >= 300.0, "from deep to deep"); var from := e.pos; run(s, 60); ok(e.state == "roam" and e.pos.distance_to(from) > 40.0, "on its way: %.0f m" % e.pos.distance_to(from)); s.fight.hurt_worm(e, 50.0, "A"); ok(e.hp == e.maxhp, "nothing hurts one that only passes")
	var p: Sim.P = s.players[1]; var q := e.pos; for i in 60: q = e.pos + Vector2.from_angle(i * 0.7) * 40.0; if not s.terrain.is_rock(q.x, q.y): break
	p.pos = s.terrain.at(q); p.moving = true; p.run = true; run(s, 0.2); ok(e.state == "approach", "it hunts somebody 40 m away: " + e.state); e.pos = s.home() + Vector2(204, 0); e.yaw = PI * 0.5; e.state = "circle"; s.tick(); ok(e.state == "leave", "but not near home"); run(s, 8); ok(not s.ents.has(e.id), "gone")
	var o := reopened(s); ok(is_equal_approx(o.parts.flood._walk, f._walk) and o.covenant == "giants", "its clock is kept"); ok(under("").parts.flood.keep() == {}, "and nothing in a garden without")
	s.level = 6; f._walk = 0.5; f._walks = 1; p.pos = s.terrain.at(s.home()); var h := s.spawn("harvester", Data.erg_center(1)); h.hp = 1000; h.maxhp = 1000; h.dig = true; h.auto = true; h.state = "dig"; f._giants(); var l := s.ents.values().filter(func(w): return w.sub == "old"); ok(l.size() == 1 and l[0].state == "approach" and l[0].target.distance_to(h.pos) < 1.0, "for the loudest")
	s.ents.erase(l[0].id); f._walk = 0.5; f._giants(); l = s.ents.values().filter(func(w): return w.sub == "old"); ok(l.size() == 1 and l[0].state == "roam", "the next one only passes")
	s.parts.flood.phase = 1; f._walk = 0.5; f._giants(); ok(s.ents.values().filter(func(w): return w.sub == "old").size() == 1 and f._walk == 0.5, "none sets out in the flood"); f.phase = 0

func test_covenant_offer() -> void:
	var seen := {}; for i in 200: var l := Flood.offered(i); for k in l: seen[k] = true; ok(l.size() == 3 and l[0] != l[1] and l[1] != l[2] and l[0] != l[2] and l == Flood.offered(i), "three: %s" % [l])
	ok(seen.size() == 8, "all come up: %d" % seen.size())
	# they are asked when the light comes. A tie and silence take the first
	for q: Array in [[[1, 1], 1], [[2, -1], 2], [[0, 2], 0], [[-1, -1], 0]]:
		var world := rains(); var part_: Flood = world.parts.flood; var votes := []; world.emit = func(m, d, _p = 0): if m == "vote": votes.append(d)
		var from_seed := part_.heir().seed if q[1] == 1 else 0; part_._shut(); part_.t = 39.9; run(world, 8.0); ok(part_.phase == 3 and votes.size() == 2 and votes[0][0] == "covenant" and votes[0][1] == "What shall be the covenant?", "asked once each: %d" % votes.size()); if votes.is_empty(): return
		var l: Array = part_.state().offer; if from_seed: ok(l == Flood.offered(from_seed), "for the garden to come")
		ok(votes[0][2] == l.map(func(k): return Data.COVENANTS[k].name) and part_.state().chosen == "", "by name: %s" % [votes[0][2]]); for i in 2: if q[0][i] >= 0: world.request(i + 1, "vote", ["covenant", q[0][i]])
		run(world, 40); ok(part_.phase == 4 and part_.chosen == l[q[1]] and part_.heir().covenant == l[q[1]], "%s: %s" % [q, part_.chosen]); ok(reopened(world).parts.flood.chosen == part_.chosen, "kept")
	var s := rains(); var f: Flood = s.parts.flood; f._shut(); f.t = 39.9; run(s, 8.0); var o := reopened(s); o.join(1, "A"); run(o, 1.0); ok(o.parts.votes.of("covenant") != null, "asked again in a world that was opened in between"); run(o, 40); ok(o.parts.flood.phase == 4 and o.parts.flood.chosen != "", "and it goes on")
	# whoever drops out has chosen nothing, neither while it is asked nor while it waits in line
	for early: bool in [false, true]:
		s = rains(); f = s.parts.flood; f._shut(); f.t = 39.9; if early: s.parts.votes.ask("other", "Which?", ["This", "That"], [1, 2], 20.0, func(_i, _v): pass)
		run(s, 8.0)
		ok(s.parts.votes.of("covenant") != null and (s.parts.votes.now() == s.parts.votes.of("covenant")) != early, "it is asked" if not early else "it waits"); s.leave(1); s.leave(2); run(s, 60); ok(f.chosen == "" and f.phase == 3, "nobody is there, and nothing is chosen: %s" % f.chosen)
		s.join(3, "C"); run(s, 30); var q := s.parts.votes.now() as Vote; ok(q != null and q.voters == [3], "who comes back is asked"); s.request(3, "vote", ["covenant", 2]); run(s, 40); ok(f.phase == 4 and f.chosen == f.state().offer[2], "and has the say: %s" % f.chosen)
	s = rains(); f = s.parts.flood; f._shut(); f.t = 39.9; run(s, 8.0); s.leave(1); run(s, 40); ok(f.chosen == f.state().offer[0], "one who stays and says nothing: the first")

# ---------------------------------------------------------------- one kind of world, and from one machine to the next
## Every world begins as one for one person, and becomes one for a group when a second has played in it for an hour. Once, and for good.
func test_grow() -> void:
	var s := sim(); var heard := []; s.emit = func(m, d, _p = 0): heard.append([m, d])
	var a := s.join(1, "Abel", ABEL); s.market.extract(Data.erg_center(0), 4000.0, 60.0); s.claims[2] = true; s.level = 3; run(s, 1.2)
	var was := [s.spice.fraction(), s.spice.reserve, s.spice.extracted, s.level, Array(s.spice.erg_left), s.spice.nat.map_bytes(), s.hub_cap()]; ok(was[2] > 1000.0, "some was taken: %.0f" % was[2]); s.stays[a.id][0] = 3599.5; run(s, 2.2); ok(s.crew == 0, "nobody else has ever been here")
	var b := s.join(2, "Eve", EVE); s.join(3, "Nobody"); run(s, 60); ok(s.crew == 0, "a visitor changes nothing"); s.stays[b.id][0] = 3598.0; run(s, 0.1); ok(s.crew == 0, "nor is a moment less than the hour enough"); heard.clear(); s.raid_t = 1e9; was[2] = s.spice.extracted; was[0] = s.spice.fraction(); was[4] = Array(s.spice.erg_left); run(s, 3.1)
	ok(s.crew == 1 and s.crew_def().name == Data.CREWS[1].name and s.cost_mul() == Data.CREWS[1].cost, "now it is a world for a group"); ok(absf(s.spice.reserve / was[1] - 2.0) < 1e-5 and absf(s.spice.extracted / was[2] - 2.0) < 1e-3 and absf(s.spice.fraction() - was[0]) < 1e-6 and s.level == was[3], "twice as much of both, the way to the next rank is as long: %s" % [[s.spice.reserve, s.spice.extracted, s.spice.fraction()]])
	for i in 8: ok(absf(s.spice.erg_left[i] / maxf(1.0, was[4][i]) - 2.0) < 0.01, "field %d has twice as much" % i)
	var tints := s.spice.nat.map_bytes(); var off := 0; for i in tints.size(): off += int(absi(tints[i] - was[5][i]) > 1)
	ok(off == 0, "it looks as before"); ok(s.market.extract(Data.erg_center(2), 10.0, 60.0) > 9.0, "charters hold"); ok(s.hub_cap() == was[6] * 2.0, "stores hold twice as much")
	ok(heard.filter(func(q): return q[0] == "grown").size() == 1 and heard.filter(func(q): return q[0] == "toast" and "Eve" in q[1][0]).size() == 1, "said once: %s" % [heard.filter(func(q): return q[0] in ["grown", "toast"])]); ok(s.parts.chronicles._log.has(["grown", "Eve"]), "and it waits for the chronicle")
	var c := s.join(4, "Seth", "00000000000000cc")
	s.stays[c.id][0] = 3599.0; var had := s.spice.reserve; run(s, 3); ok(s.spice.reserve == had, "never again"); var t := reopened(s); ok(t.crew == 1 and absf(t.spice.fraction() - s.spice.fraction()) < 1e-6 and absf(t.spice.erg_left[0] - s.spice.erg_left[0]) < 1.0, "saved")
	var h: Sim = held_()[0]; run(h, 1.2); var soil := h.spice.nat.fat_bytes(); h.roster.grow("Eve"); ok(h.parts.fertile.held.size() > 0 and h.spice.nat.fat_bytes() == soil, "the ground is as fertile as before, and held ground still held")
	# who a second person is
	s = Sim.new(5); a = s.join(1, "Abel", ABEL); s.stays[a.id][0] = 9000.0; b = s.join(2, "Abel", EVE); s.leave(1); s.stays[b.id][0] = 3599.5; run(s, 2.2); ok(s.crew == 0, "the same name on another computer is one person")
	s = Sim.new(5); a = s.join(1, "Abel", ABEL); s.stays[a.id][0] = 9000.0; b = s.join(2, "Abel", EVE); s.stays[b.id][0] = 3599.5; run(s, 2.2); ok(s.crew == 1, "unless both are here")
	s = Sim.new(5); a = s.join(1, "Abel", ABEL); b = s.join(2, "Eve", EVE); s.stays[a.id][0] = 9000.0; s.stays[b.id][0] = 9000.0; t = reopened(s); t.join(1, "Abel", ABEL); t.join(2, "Eve", EVE); run(t, 3); ok(t.crew == 0, "a world from before stays what somebody chose")
	s = Sim.new(5, 1); had = s.spice.reserve; s.roster.grow("Eve"); ok(s.spice.reserve == had, "nor does one for a group grow")
	var v := Sim.new(5, 0, 2, "ear"); var bare := range(8).filter(func(i): return not v.spice.bears(i)); v.roster.grow("Eve"); ok(bare.size() > 0 and bare == range(8).filter(func(i): return not v.spice.bears(i)), "under a covenant the bare fields stay bare")
## All there is of everything: in the stores, in packs, in presses, and what is kept for those who are not back yet.
func all_goods(s: Sim) -> Dictionary:
	var r := {}; var put := func(g: Dictionary) -> void: for k in g: r[k] = r.get(k, 0) + g[k]
	put.call(s.storage); for p: Sim.P in s.players.values(): put.call(p.pack); if p.press != "": put.call(Data.PRESS[p.press])
	for q in s.aboard.values(): put.call(Passing.goods(q))
	for k in r.keys(): if r[k] == 0: r.erase(k)
	return r
## The host goes, somebody else takes over: everybody is where they were, with what they had, and nothing is lost or there twice.
func test_pass_on_people() -> void:
	var s := sim(); var heard := []
	s.join(1, "Abel", ABEL); var e := s.join(2, "Eve", EVE); var c := s.join(3, "Seth", "00000000000000cc"); var no := s.join(4, "Nobody"); run(s, 0.5)
	s.players[1].pack = {plate = 5}; e.pack = {plate = 7, refined = 11}; e.pos = s.terrain.at(Vector2(40, 12)); e.yaw = 1.25; e.pitch = -0.3; e.hp = 61.0; e.press = "plate"; e.press_t = 4.0; e.shield = true; e.shield_hp = 20.0; e.guise = Look.any(3); c.pack = {wire = 9}; no.pack = {gear = 3}; s.parts.bells.have[2] = 2; s.parts.lazarus.linen[2] = 9.0; s.parts.multitude._own[2] = {plate = 4}
	var had := all_goods(s); var plain: Dictionary = s.to_save(); var t := passed(s, [2, 3]); ok(all_goods(s) == had, "asking changes nothing"); ok(all_goods(t) == had, "all of it is over there: %s" % [all_goods(t)]); ok(t.storage.plate == s.storage.plate + 5 and t.storage.gear == s.storage.gear + 3 and t.storage.wire == s.storage.wire, "what the others carry is not in the stores, but the host's and a stranger's is")
	ok(plain.storage.plate == s.storage.plate + 12 and plain.storage.wire == s.storage.wire + 9 and plain.storage.ore_fe == s.storage.ore_fe + 15, "an ordinary save has it all in the stores"); ok(t.to_save().storage == plain.storage, "and so has the first save over there")
	t.emit = func(m, d, p = 0): heard.append([m, d, p])
	var q := t.join(1, "Eve", EVE); ok(q.pack == {plate = 7, refined = 11} and all_goods(t) == had, "hers again: %s" % [q.pack]); ok(q.pos.distance_to(e.pos) < 0.05 and q.yaw == 1.25 and q.pitch == -0.3, "where she stood: %s, %s" % [q.pos, e.pos]); ok(q.hp == 61.0 and q.press == "plate" and q.press_t == 4.0 and q.shield and q.shield_hp == 20.0 and q.guise == e.guise, "as she was"); ok(t.parts.bells.have.get(1) == 2 and t.parts.lazarus.linen.get(1) == 9.0 and t.parts.multitude._own.get(1) == {plate = 4}, "what the parts kept for her")
	ok(not heard.any(func(m): return m[0] == "toast"), "nobody says that she joined: %s" % [heard]); ok(t.views.welcome(1).view == [1.25, -0.3], "her machine hears where she looked"); ok(not t.views.welcome(1).has("wheel"), "and that she sat nowhere"); q.pack = {}; t.join(1, "Eve", EVE); ok(t.players[1].pack == {}, "it is given once")
	q.pack = {}; had = all_goods(t); run(t, 58); ok(t.aboard.size() == 1, "Seth's is kept"); t.fac.all.clear(); var wire: int = t.storage.wire; run(t, 4); ok(t.aboard.is_empty() and t.storage.wire == wire + 9, "for a minute"); q = t.join(5, "Seth", "00000000000000cc"); ok(q.pack.is_empty() and t.storage.wire == wire + 9, "then it is the crew's, and he comes as ever")
	# twice in a minute, before all are back
	s = sim(); s.join(1, "Abel", ABEL); e = s.join(2, "Eve", EVE); c = s.join(3, "Seth", "00000000000000cc"); e.pack = {plate = 7}; c.pack = {wire = 9}; had = all_goods(s); t = passed(s, [2, 3]); t.join(1, "Eve", EVE); var u := passed(t, []); ok(all_goods(u) == had and u.aboard.size() == 1, "changed again before Seth was back"); ok(u.join(9, "Seth", "00000000000000cc").pack == {wire = 9} and all_goods(u) == had, "still his")
## Nothing that a strange machine says of people is believed unread.
func test_pass_on_strange() -> void:
	var s := sim(); var e := s.join(2, "Eve", EVE); e.pack = {plate = 7}; var id := e.id; var d: Dictionary = s.saving.to_pass([2]); var home := Sim.from_save(s.to_save()).join(1, "Eve", EVE).pos
	for x in [null, 7, [], {}, {id: 3}, {id: {pack = 5, pos = "here"}}, {id: {pack = {"plate": -4, "gold": 8, "wire": 1.5, 3: 4}, pos = Vector3(NAN, 0, 0), hp = NAN, water = INF, press = 4, press_t = NAN, parts = 3}}, {id: {pack = {plate = 1 << 60}, pos = Vector3(0, 1e7, 0), hp = -5.0, press = "sword", guise = 9, parts = {bells = {n = -4}, lazarus = {linen = NAN}, multitude = 4, plagues = {here = "x"}}}}, {"no id": {pack = {plate = 3}}}]:
		var o: Dictionary = d.duplicate(true); o.aboard = x; var t := Sim.from_save(o); var p := t.join(1, "Eve", EVE); run(t, 0.3); ok(p.pack.values().all(func(count): return count is int and count > 0 and count <= Passing.MOST) and p.pack.keys().all(func(k): return Data.ITEMS.has(k)) and p.hp >= 1.0 and p.hp <= 100.0 and p.pos.is_finite() and p.pos.distance_to(home) < 30.0 and p.press == "", "%s: %s" % [x, p.pack])
	for x in [3, {}, {raid = 4, foes = 5, bands = 6, ids = NAN}, {foes = [3, [1], [99999, "enemy", {}], [99998, "worm", {state = "ride", hp = 5.0, maxhp = 5.0}], [99997, "enemy", {sub = "raider", state = "walk", band = 3, hp = NAN}], [99996, "hub", {}]], bands = {3: {kind = "raid", house = 9}, "x": {}, 4: {kind = "party", state = "dance", house = 1}}, raid = {house = 77, state = "fight"}, ids = 9}]:
		var o: Dictionary = d.duplicate(true); o.now = x; var t := Sim.from_save(o); run(t, 1.5); ok(t.raid.is_empty() and t.parts.wrath.bands.is_empty() and t.count_ents("enemy") == 0 and t.serpents.count() == 0, "nothing comes of %s" % [x])
	for k in {glut = 3, contracts = {}, clock = NAN, raid_t = "x", rep = [1], next_ent = 1.5, gear = []}: var o: Dictionary = d.duplicate(true); o[k] = {glut = 3, contracts = {}, clock = NAN, raid_t = "x", rep = [1], next_ent = 1.5, gear = []}[k]; ok(not SimSaveCheck.sound(o), "a save with a strange %s" % k)
## A raid, a party with its chains and a serpent go on where they were. So do those at the wheel.
func test_pass_on_fight() -> void:
	var s := sim(); s.level = 6; s.join(1, "Abel", ABEL); var e := s.join(2, "Eve", EVE); s.trust = true; s.start_raid(1); s.raid.t = 1.0; run(s, 3); ok(s.raid.state == "fight" and s.raid.n > 0, "a raid: %s" % s.raid); var w := s.serpents.spawn_worm(Data.erg_center(0)); run(s, 1)
	var h := s.spawn("harvester", Data.erg_center(0) + Vector2(5, 0)); h.maxhp = 600.0; h.hp = 500.0; h.hopper = 77.0; h.yaw = 0.7; e.pos = s.terrain.at(h.pos); s.request(2, "enter", [h.id]); ok(e.vehicle == h.id, "at the wheel")
	var party: int = s.parts.wrath.muster("party", 2, h.pos + Vector2(20, 0), 3.0); s.parts.wrath.bands[party].merge({state = "go", idle = 0.0, lie = false, after = h.id}); s.parts.wrath._cast(party, s.parts.wrath.bands[party], h); var foes: int = s.count_ents("enemy")
	var t := passed(s, [2]); ok(t.count_ents("enemy") == foes and t.raid == s.raid, "all of them are there: %d, %s" % [foes, t.raid]); var w2: Sim.Ent = t.ents.get(w.id); ok(w2 != null and w2.state == w.state and w2.pos == w.pos and w2.hp == w.hp and w2.target == w.target, "and the serpent"); ok(t.ents[h.id].chain == party and t.parts.wrath.bands[party].hold.id == h.id, "and the chains")
	for x: Sim.Ent in s.ents.values(): if x.kind == "enemy": var y: Sim.Ent = t.ents[x.id]; ok(y.pos == x.pos and y.hp == x.hp and y.sub == x.sub and y.band == x.band and y.tid == x.tid, "raider %d" % x.id)
	var q := t.join(1, "Eve", EVE)
	ok(q.vehicle == h.id and t.ents[h.id].driver == 1 and t.ents[h.id].hopper == 77.0, "at the wheel again"); var hi := t.views.welcome(1); ok(hi.wheel[0] == h.id and hi.wheel[1] == t.ents[h.id].pos, "her machine hears of it"); run(t, 5); ok(t.raid.state == "fight", "the raid goes on")
	for x: Sim.Ent in t.ents.values().duplicate(): if x.kind == "enemy" and x.band == t.raid.band: t.fight.hurt_enemy(x, 1e6)
	t.raid.more = false; run(t, 2.2); ok(t.raid.is_empty() and t.raids_won == s.raids_won + 1, "and can be won"); var o := Sim.from_save(s.to_save()); ok(o.raid == s.raid and o.count_ents("enemy") == foes and o.ents[h.id].chain == party and not o.ents.has(w.id), "an ordinary save keeps the raiders and their chains, but no serpent")
	# each house comes in its own way, and goes on in it. A garrison is asleep over there until somebody is near
	for i in 4:
		s = sim(); s.level = 9; s.raids_won = 3; s.join(1, "Abel", ABEL); s.join(2, "Eve", EVE); s.parts.raids.start(i, 1.0); s.raid.erase("price"); s.raid.t = 1.0; run(s, 3); ok(s.raid.state == "fight" and s.raid.style == Data.RAIDS.way[i], "%s" % s.raid)
		t = passed(s, [2]); ok(t.raid == s.raid, "%s and %s" % [t.raid, s.raid]); ok(s.ents.values().filter(func(x): return x.kind == "enemy" and x.band == s.raid.band).all(func(x): return t.ents.has(x.id) and t.ents[x.id].way == x.way), "they fight as before"); t.join(1, "Eve", EVE); run(t, 3); ok(t.raid.get("style", "") == s.raid.style, "it goes on: %s" % t.raid)
	var held := held_(); s = held[0]; s.join(2, "Eve", EVE); to_(s, held[2].list[1].q.at); run(s, 1.2); ok(held[2].list[1].band != 0, "awake"); t = passed(s, [2]); ok(t.count_ents("enemy") == 0 and t.parts.wrath.bands.is_empty(), "asleep"); t.join(1, "Eve", EVE); to_(t, held[2].list[1].q.at); run(t, 1.2); ok(t.parts.strongholds.list[1].band != 0, "and awake again")
	s = sim(); s.join(1, "Abel", ABEL); e = s.join(2, "Eve", EVE); var d := s.spawn("dove", Vector2(60, 60)); d.maxhp = 100.0; d.hp = 90.0; e.pos = s.terrain.at(d.pos); s.request(2, "enter", [d.id]); ok(e.vehicle == d.id, "on a dove"); t = passed(s, [2]); q = t.join(1, "Eve", EVE); ok(q.vehicle == d.id and t.ents[d.id].driver == 1, "and on it again")
	# from the air, and from a serpent
	s = sim(); s.join(1, "Abel", ABEL); e = s.join(2, "Eve", EVE); s.trust = true; var f := s.spawn("thopter", Vector2(60, 60)); f.maxhp = Data.THOPTER.hp; f.hp = f.maxhp; f.state = "idle"; e.pos = s.terrain.at(f.pos); s.request(2, "enter", [f.id]); f.pos = Vector2(200, 90); f.y = s.terrain.height(200, 90) + 50.0; t = passed(s, [2]); q = t.join(7, "Eve", EVE); ok(q.vehicle == f.id and absf(t.ents[f.id].y - f.y) < 0.01 and t.views.welcome(7).wheel[3] == t.ents[f.id].y, "still in the air")
	w = s.serpents.spawn_worm(Data.erg_center(0)); s.vehicles.leave_wheel(e); w.state = "ride"; w.driver = 2; e.worm = w.id; e.pos = s.terrain.at(w.pos) + Vector3.UP * 5.0; t = passed(s, [2]); q = t.join(7, "Eve", EVE); ok(q.worm == 0 and q.pos.distance_to(s.terrain.at(w.pos)) < 3.0 and t.ents[w.id].state == "leave", "a rider stands beside it, and it goes its way")
	# who lay fallen rises at home, with their pack
	s = sim(); s.join(1, "Abel", ABEL); e = s.join(2, "Eve", EVE); e.pos = s.terrain.at(Vector2(200, 60)); e.pack = {plate = 3}; s.harm.kill_player(e); t = passed(s, [2]); q = t.join(7, "Eve", EVE); ok(q.dead == 0.0 and q.hp == 100.0 and q.pack == {plate = 3} and q.p2().distance_to(t.home()) < 20.0, "risen by their bed: %s" % q.pos)
