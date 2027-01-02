extends "res://tests/rules_spec.gd"
## The tiers of buildings and the measures of how hard a world is.

## How hard a world is: four measures beside the switches, all of them as ever unless somebody chooses otherwise.
func test_measures() -> void:
	var s := quiet_sim(["Ada", "Bo"]); var heard := []; s.emit = func(m, entry, to = 0): heard.append([m, entry, to])
	for k: String in Data.MEASURES: var m: Dictionary = Data.MEASURES[k]; ok(m.steps.usual == 1.0 and s.rules[k] == "usual" and s.measure(k) == 1.0 and m.name != "", "as ever: " + k); var l: Array = m.steps.values(); ok(range(1, l.size()).all(func(i): return l[i] > l[i - 1]), "from little to much: " + k)
	ok(s.views.slow_state().mods == {}, "nothing changed, nothing sent"); s.request(2, "rule", ["raids", "strong"]); ok(s.rules.raids == "usual" and heard[-1][2] == 2, "not by a guest"); heard.clear()
	for no: Variant in [true, 1, "usual", "manna", null, ["weak"]]: s.request(1, "rule", ["raids", no])
	s.request(1, "rule", ["pranks", "weak"]); ok(s.rules.raids == "usual" and s.rules.pranks == true and heard.is_empty(), "no nonsense: %s" % [heard])
	s.request(1, "rule", ["raids", "strong"]); ok(s.measure("raids") == 1.5 and told_(heard, "toast") == [["toast", ["Raids: strong", "info"], 0]] and s.views.slow_state().rules.raids == "strong", "everybody hears it: %s" % [heard])
	s.request(1, "rule", ["goods", "less"]); s.request(1, "rule", ["manna", "more"]); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.rules == s.rules, "a save keeps them: %s" % [t.rules]); var d := s.to_save(); d.rules = {raids = "mad", serpents = 7, goods = "none", manna = null}; ok(Sim.from_save(d).rules == Sim.new(5).rules, "a strange save changes nothing")
	var world := Sim.new(5); world.take_rules({raids = "none", pranks = false, manna = "less", goods = 3, other = true}); ok(world.rules.raids == "none" and not world.rules.pranks and world.measure("manna") < 1.0 and world.rules.goods == "usual" and not world.rules.has("other"), "a new world begins with them: %s" % [world.rules])
func test_measure_raids() -> void:
	var size := func(v: String) -> Array: var setup := calm_(1, 6); var world: Sim = setup[0]; world.request(1, "rule", ["raids", v]); world.start_raid(0); var h := digger_(world); var b := ambush_(world, h); return [world.raid_budget(), world.raid.budget, b]
	var was: Array = size.call("usual"); var weak: Array = size.call("weak"); var strong: Array = size.call("strong"); ok(is_equal_approx(weak[0], was[0] * 0.5) and is_equal_approx(strong[0], was[0] * 1.5) and is_equal_approx(strong[1], was[1] * 1.5), "raids: %s, %s, %s" % [weak[0], was[0], strong[0]])
	var q := calm_(1, 6); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; s.request(1, "rule", ["raids", "none"]); w.anger(1, 500.0); s.great = true; run(s, 300.0); ok(s.raid.is_empty() and w.bands.is_empty() and w.full_of == [0.0, 0.0, 0.0, 0.0], "nobody is angry, nobody comes")
	s.objective = Data.step("raid"); s.obj_n = 0.0; s.progress.look(); s.tick(); ok(s.objective > Data.step("raid"), "and the guide does not wait for one"); s.request(1, "rule", ["raids", "usual"]); w.anger(1, 50.0); ok(w.full_of[1] > 0.0, "until they are let in again")
func test_measure_serpents() -> void:
	var heard := func(v: String) -> float:
		var world := quiet_sim(["A"]); world.request(1, "rule", ["serpents", v]); world.worm_cd = 1e9; world.threat = 0.0; world.players[1].pos = world.terrain.at(Data.erg_center(0)); world.players[1].moving = true; world.players[1].run = true; for i in 20: world._second()
		return world.threat
	var was: float = heard.call("usual"); ok(was > 1.0 and is_equal_approx(heard.call("weak"), was * 0.5) and is_equal_approx(heard.call("strong"), was * 1.5) and heard.call("none") == 0.0, "how soon they hear: %.2f" % was)
	var bite := func(v: String) -> Array: var world := quiet_sim(["A"]); world.gear = {}; world.request(1, "rule", ["serpents", v]); var at := Data.erg_center(0); world.players[1].pos = world.terrain.at(at); var h := world.spawn("harvester", at); h.maxhp = 2000.0; h.hp = 2000.0; world.jaws.bite(serpent(world, at)); return [2000.0 - h.hp, 100.0 - world.players[1].hp]
	var one: Array = bite.call("usual"); ok(one == [380.0, 85.0], "as ever: %s" % [one]); ok(bite.call("weak") == [190.0, 42.5] and bite.call("none") == [190.0, 42.5], "a weak bite: %s" % [bite.call("weak")]); ok(bite.call("strong") == [570.0, 95.0], "nobody in full health falls at once: %s" % [bite.call("strong")])
	var s := quiet_sim(["A"]); s.request(1, "rule", ["serpents", "none"]); s.level = 10; s.rogue_t = 2.0; s.fac.add("smelter", Vector2i(12, 12), 0); s.construction.recount(); run(s, 5.0); ok(s.count_ents("worm") == 0, "no rogue one"); var field := Data.erg_center(0); var horn := s.fac.add("thumper", Factory.tile(s.terrain.at(field)), 0); s.players[1].pos = s.terrain.at(field); s.worm_cd = 0.0; s.request(1, "thump", [horn.id])
	for i in 400: if s.count_ents("worm") == 0: horn.hp = horn.maxhp; s._second(); s.construction.recount()
	ok(s.count_ents("worm") == 1, "but a horn still calls one")
func test_measure_manna() -> void:
	var s := quiet_sim(["A"]); s.spice.nat.extracted = s.spice.reserve * 0.1; var all := s.spice.reserve; var left := Array(s.spice.erg_left); var part := s.spice.fraction(); var sent := []; s.emit = func(m, d, _to = 0): if m == "grown": sent.append(d)
	var k: float = Data.MEASURES.manna.steps.more; s.request(1, "rule", ["manna", "more"]); ok(is_equal_approx(s.spice.reserve, all * k) and is_equal_approx(s.spice.fraction(), part) and is_equal_approx(s.spice.erg_left[0], left[0] * k) and is_equal_approx(s.stats.extracted, s.spice.extracted), "more in the ground, more for a rank, nobody nearer or farther")
	ok(sent.size() == 1 and sent[0][0] == s.crew and is_equal_approx(sent[0][1], k), "clients hear how much: %s" % [sent]); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(is_equal_approx(t.spice.reserve, s.spice.reserve) and is_equal_approx(t.spice.fraction(), part) and absf(t.spice.erg_left[0] / s.spice.erg_left[0] - 1.0) < 0.001, "and so says a save")
	s.request(1, "rule", ["manna", "less"]); s.request(1, "rule", ["manna", "usual"]); ok(is_equal_approx(s.spice.reserve, all) and absf(s.spice.erg_left[0] / left[0] - 1.0) < 0.001, "and back"); var world := Sim.new(5); world.take_rules({manna = "less"}); ok(is_equal_approx(world.spice.reserve, all * Data.MEASURES.manna.steps.less), "from the first day")
func test_measure_goods() -> void:
	for v: String in ["less", "usual", "more"]:
		var k: float = Data.MEASURES.goods.steps[v]; var s := quiet_sim(["A"]); s.request(1, "rule", ["goods", v]); s.brought = []; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(24, 24)); var had: Dictionary = s.storage.duplicate(); var cost: Dictionary = Data.BUILDINGS.smelter.cost
		s.request(1, "build", ["smelter", Vector2i(12, 12), 0]); for i in cost: ok(had[i] - s.storage[i] == ceili(cost[i] * k), "%s: a smelter takes %d of %s" % [v, had[i] - s.storage[i], i])
		s.request(1, "remove", [s.fac.at(Vector2i(12, 12)).id]); ok(Data.ITEMS.keys().all(func(i): return s.storage[i] <= had[i]) and (k > 1.0 or s.storage == had), "%s: taken down it gives back no more than that" % v)
		s.request(1, "build", ["room", Vector2i(8, 8), 0]); ok(s.fac.shell.size() > 10, "a room"); for go in 40: for b: Factory.B in s.fac.shell.values().filter(func(o): return s.fac.held(o) == ""): p.pos = s.terrain.at(b.center()); s.request(1, "remove", [b.id])
		ok(s.fac.shell.is_empty() and Data.ITEMS.keys().all(func(i): return s.storage[i] <= had[i]), "%s: nor does a room" % v)
		var it := s.economy.tech_items("thumpers"); for i in it: ok(it[i] == ceili(Data.tech_items("thumpers", 0)[i] * k), "%s: research: %s" % [v, it])
		var song: String = Data.PSALMS.keys()[0]; var a := s.economy.psalm_items(song, 1); var b := Data.psalm_items(song, 1, 0); for i in a: ok(absf(a[i] - b[i] * k) <= 5.0 and a[i] > 0, "%s: a psalm: %s of %s" % [v, a, b])
func test_measure_goods_tiers() -> void:
	for v: String in ["less", "usual", "more"]:
		var k: float = Data.MEASURES.goods.steps[v]; var s := quiet_sim(["A"]); s.request(1, "rule", ["goods", v]); s.brought = []; for t in ["works2", "works3"]: s.techs[t] = true
		for i in Data.ITEMS: s.storage[i] = 500
		var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(24, 24)); var had: Dictionary = s.storage.duplicate(); var none := func(what: String): ok(Data.ITEMS.keys().all(func(i): return s.storage[i] <= had[i]) and (k != 1.0 or s.storage == had), "%s: %s gives no more than was paid" % [v, what])
		var step: Dictionary = Tiers.OF.smelter.up[0].cost; var put := func() -> Factory.B: s.request(1, "build", ["smelter", Vector2i(12, 12), 0]); return s.fac.at(Vector2i(12, 12))
		var b: Factory.B = put.call(); var was: Dictionary = s.storage.duplicate(); s.request(1, "raise", [[b.id], 2]); ok(b.tier == 2 and was.brass - s.storage.brass == ceili(step.brass * k), "%s: raising takes %d brass" % [v, was.brass - s.storage.brass])
		for count in 6: s.request(1, "raise", [[b.id], 1 + count % 3])
		s.request(1, "raise", [[b.id], 3]); s.request(1, "remove", [b.id]); none.call("raising and taking down")
		b = put.call(); s.request(1, "remove", [b.id]); s.request(1, "undo", []); ok(s.fac.at(Vector2i(12, 12)) != null, "it stands again"); s.request(1, "undo", []); s.request(1, "undo", []); if s.fac.at(Vector2i(12, 12)): s.request(1, "remove", [s.fac.at(Vector2i(12, 12)).id])
		none.call("taking back")
		s.covenant = "narrow"; for t in ["belt1", "belt2", "belt3", "belt1", "belt2"]: s.techs.express_belts = true; s.techs.fast_belts = true; s.request(1, "build", [t, Vector2i(20, 12), 0])
		ok(s.fac.at(Vector2i(20, 12)) != null, "a stream"); s.request(1, "remove", [s.fac.at(Vector2i(20, 12)).id]); none.call("one stream drawn over another"); s.covenant = ""
		b = put.call(); b.hp = b.maxhp * 0.5; var whole := Factory.price(b); var due := SimRepair.hurt_cost(b, "", s.economy.kept()); ok(due.keys().all(func(i): return due[i] == ceili(ceili(whole[i] * minf(1.0, k)) * Data.MEND * 0.5)), "%s: mending takes %s" % [v, due]); ok(s.repair.mend_one(b) == "" and b.hp == b.maxhp, "mended")
		s.construction.hurt(b, 1e6); ok(s.ruins.size() == 1 and SimRepair.mend_cost(s.ruins[0], "", s.economy.kept()).keys().all(func(i): return SimRepair.mend_cost(s.ruins[0], "", s.economy.kept())[i] <= ceili(whole[i] * minf(1.0, k))), "%s: and raising it from rubble no more than it cost" % v)
		var ask := s.economy.offer(10); var usual := Data.offer(10, 0); ok(ask.size() == usual.size() and ask.keys().all(func(i): return ask[i] > 0 and absf(ask[i] - usual[i] * k) <= 2.5), "%s: an offering of %s, usually %s" % [v, ask, usual])
		s.level = 9; ok(s.parts.offering.lacks() == ask, "%s: that is what the scriptorium asks" % v)

# ---------------------------------------------------------------- tiers
## Every tier of everything: its price grows, each step is paid in the good of its height, and the crew has to learn it first.
func test_tiers_table() -> void:
	var worth := func(c: Dictionary) -> float: return c.keys().reduce(func(a, k): return a + c[k] * float(Data.ITEMS[k].value), 0.0)
	for type: String in Tiers.OF:
		var way: String = Tiers.OF[type].way; ok(Data.BUILDINGS.has(type) and Tiers.WAYS.has(way), type); ok(Tiers.row(type, 1) == Data.BUILDINGS[type], "the first %s is as ever" % type)
		for t in range(2, Tiers.count(type) + 1):
			var count := "%s %d" % [type, t]; var r := Tiers.row(type, t); var was := Tiers.row(type, Tiers.from(type, t)); ok(Data.TECHS.has(r.tech), count + " can be learned")
			var cost: Dictionary = Tiers.OF[type].up[t - 2].cost; var good: String = ["brass", "goldwork", "cunning"][Tiers.rank(type, t) - 2]; ok(cost.has(good), "%s is paid in %s: %s" % [count, good, cost])
			ok(cost.keys().all(func(k): return Data.ITEMS.has(k)) and worth.call(r.cost) > worth.call(was.cost), count + " costs more"); ok(r.kind == was.kind and r.size == was.size, count + " is the same thing"); ok(Tiers.says(type, t) != "" and r.desc == Tiers.says(type, t), count + " says what it does")
			ok(Tiers.known(type, t, Data.TECHS) and not Tiers.known(type, t, {}), count + " has to be learned")
			if way in ["vein", "works", "leaf", "fire"]:
				var k: String = Tiers.WAYS[way].key; ok(float(r[k]) > float(was.get(k, 1.0)), count + " gives more")
				if way in ["vein", "works"]: ok(r.power < was.power, "%s: and more power" % count)
	for k in Tiers.FLEET: for t in Tiers.FLEET[k]: ok(Data.TECHS.has(t), t)
	ok(Tiers.next("turret", 2) == [3, 4] and Tiers.next("turret", 3).is_empty() and Tiers.rank("turret", 4) == 3 and Tiers.rank("smelter", 4) == 4, "an eye becomes the one or the other"); ok(Tiers.best("belt1", {fast_belts = true}) == 2 and Tiers.best("smelter", {works3 = true}) == 1, "no tier is left out")
## A fire half through a plate is raised and goes on. Paid once, nobody gains by going up and down, and it is all there when the world is opened again.
func test_raise() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(30, 30)); var told := []; s.emit = func(m, d, _to = 0): if m == "raised": told.append(d)
	var b := s.fac.add("smelter", Vector2i(14, 14), 0); b.inv = {ore_fe = 6}; s.fac.nat.set_mstate(b.id, PackedFloat32Array([1, 0.5, 0, 0, 0])); b.hp = b.maxhp * 0.5; var was := s.storage.duplicate()
	s.request(1, "raise", [[b.id, b.id], 2]); ok(b.tier == 2 and b.def.rate == 1.5 and b.type == "smelter" and told == [[[[b.id, 2]], 1, p.seq]], "raised once: %s" % [told]); ok(was.brass - s.storage.brass == Tiers.OF.smelter.up[0].cost.brass, "paid once")
	ok(b.inv == {ore_fe = 6} and is_equal_approx(b.prog, 0.5) and is_equal_approx(b.hp, b.maxhp * 0.5) and b.recipe == "plate", "it goes on where it was"); s.storage.goldwork = Tiers.OF.smelter.up[1].cost.goldwork; s.request(1, "raise", [[b.id], 0]); ok(b.tier == 3, "the next one"); b.hp = b.maxhp
	for k in s.storage: s.storage[k] = 1000
	for i in 40: s.request(1, "raise", [[b.id], 1 + i % 4])
	s.request(1, "raise", [[b.id], 1]); ok(b.tier == 1 and s.fac.raised.is_empty() and s.storage.values().all(func(count): return count <= 1000 + 6), "nobody gains: %s" % [s.storage])
	for a in [[], [b.id, 2], [[b.id], 99], [[b.id], -1], [["x", null, 7.5, -3], 2], [[b.id], "2"]]: s.request(1, "raise", a)
	ok(b.tier == 1, "nonsense does nothing"); s.techs.erase("works2"); s.request(1, "raise", [[b.id], 3]); ok(b.tier == 1, "nothing that is not learned, not even further up"); s.techs.works2 = true; p.pos = s.terrain.at(Vector2(120, -90)); s.request(1, "raise", [[b.id], 2]); ok(b.tier == 1, "not from afar"); p.pos = s.terrain.at(Vector2(30, 30))
	var c := s.fac.add("crate", Vector2i(10, 14), 0); s.request(1, "raise", [[c.id], 3]); ok(c.tier == 3 and c.def.cap == 1600, "two at once"); c.inv = {plate = 900}; s.request(1, "raise", [[c.id], 2]); ok(c.tier == 3, "it holds too much for that"); s.request(1, "raise", [[b.id], 4])
	var l := s.fac.add("belt1", Vector2i(12, 20), 1); s.fac.nat.put_belt(l.id, Data.IDX.plate, 0.3); s.request(1, "raise", [[l.id], 3]); ok(l.type == "belt3" and l.item == "plate" and s.fac.count.belt3 == 1 and s.fac.count.belt1 == 0, "a stream keeps what is on it")
	var full := s._cap; var g := s.fac.add("silo", Vector2i(20, 14), 0); s.construction.recount(); var mid := s._cap; s.request(1, "raise", [[g.id], 2]); ok(is_equal_approx(s._cap - mid, mid - full) and mid > full, "a granary holds more: %d, %d, %d" % [full, mid, s._cap])
	b.hp = b.maxhp; c.hp = c.maxhp; var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var b2: Factory.B = t.fac.all[b.id]; var c2: Factory.B = t.fac.all[c.id]; ok(b2.tier == 4 and b2.def.rate == 3.0 and b2.hp == b2.maxhp and c2.tier == 3 and c2.inv == {plate = 900} and t.fac.all[l.id].type == "belt3" and t._cap == s._cap, "kept in the save")
	var had := s.storage.duplicate(); s.construction.take_down(b); var paid := Tiers.price("smelter", 4); ok(paid.keys().all(func(k): return s.storage[k] - had[k] >= paid[k]) and paid.has("cunning") and paid.has("brass"), "taken down it gives all of it back"); var hub := s.fac.home(); s.request(1, "raise", [[hub.id], 2]); ok(hub.tier == 1, "a temple has no tiers")
## A tier makes what it says, and what breaks is raised again as it was.
func test_tier_speed() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var p: Sim.P = s.players[1]; var made := []
	for t in [1, 2, 3, 4]:
		var x := 10 + int(t) * 6; var b := s.fac.add("smelter", Vector2i(x, 40), 1); s.fac.add("crate", Vector2i(x, 43), 0); s.fac.add("belt3", Vector2i(x, 42), 1); if t > 1: s.fac.refit(b, t)
		for i in 8: s.fac.add("reactor", Vector2i(-50 + i * 5, 50 + int(t) * 5), 0)
		for q in s.fac.of("burner"): q.inv = {canned = 20}
		var count: int = s.fac.made.get("plate", 0); for i in 300: b.inv = {ore_fe = 6}; s.fac.tick(Data.TICK)
		made.append(s.fac.made.get("plate", 0) - count); s.fac.remove(b)
	ok(made[0] > 5 and absf(float(made[1]) / made[0] - 1.5) < 0.12 and absf(float(made[2]) / made[0] - 2.0) < 0.12 and absf(float(made[3]) / made[0] - 3.0) < 0.15, "plates in half a minute: %s" % [made])
	var w := s.fac.add("wall", Vector2i(20, 20), 0); p.pos = s.terrain.at(w.center()); s.request(1, "raise", [[w.id], 3]); ok(w.maxhp == 3500.0 and w.hp == 3500.0, "a wall of heavy frames"); s.construction.hurt(w, 9999.0); ok(s.ruins.size() == 1 and s.ruins[0][6] == 3, "a ruin knows its tier"); s.repair.mend_around(p); var v := s.fac.at(Vector2i(20, 20)); ok(v != null and v.tier == 3 and v.maxhp == 3500.0, "rebuilt as it was")

# ---------------------------------------------------------------- tiers in tablets, and every tier through all that happens to a building
## Where so many of this can stand, clear of each other, the nearest to the landing first.
func spots_(s: Sim, type: String, count: int) -> Array:
	var r := []; var side: int = Data.BUILDINGS[type].size + 2
	for ring in range(4, 420):
		for i in range(-ring, ring):
			for t: Vector2i in [Vector2i(i, -ring), Vector2i(ring, i), Vector2i(-i, ring), Vector2i(-ring, -i)]:
				if r.all(func(q): return absi(q.x - t.x) >= side or absi(q.y - t.y) >= side) and s.fac.can_place(type, t, 0) == "": r.append(t); if r.size() == count: return r
	return r
## A tier is carved with the rest, comes through every turn and the text, and a tablet without one is byte for byte what it ever was.
func test_tablet_tiers() -> void:
	var all := []
	for type: String in Tiers.OF:
		if type in Data.TABLET_NOT: continue
		var rows := []; var count: int = Data.BUILDINGS[type].size
		for k in Tiers.count(type): rows.append([type, k * count, 0, 0, "", ""] + ([k + 1] if k else []))
		var made := Pattern.sound({name = "All", size = Vector2i(Tiers.count(type) * count, count), rows = rows}); ok(made[1] == 0 and made[0].rows == rows, "%s: all sound, %d left out" % [type, made[1]]); all.append(made[0])
	for t: Dictionary in all:
		var text := Pattern.to_text(t); ok(Pattern.from_text(text) == [t, 0], "there and back: %s" % t.rows[0][0])
		var u := t; for i in 4: u = Pattern.turn(u); ok(Pattern.sound(u) == [u, 0] and u.rows.map(Pattern.tier) == t.rows.map(Pattern.tier), "turned, the tiers stay")
		var m := Pattern.mirror(t); ok(Pattern.mirror(m) == t and m.rows.map(Pattern.tier) == t.rows.map(Pattern.tier), "and mirrored")
	var old := "EDEN1.eJwlicENgDAMA500hn1YhBkK5JeiqlRifSJh3eN0LntcSyHPUaevT_OYPuytETzSN_Z6ewh75E_8E4UI1FCQqALGDPgA8i8OMOLGi28"
	var was := {name = "Old", size = Vector2i(6, 3), rows = [["crate", 0, 0, 0, "", ""], ["smelter", 2, 0, 1, "plate", ""], ["wall", 4, 0, 3, "", ""], ["belt2", 0, 2, 2, "", ""], ["panel", 5, 1, 1, "", ""]]}
	ok(Pattern.from_text(old) == [was, 0] and Pattern.to_text(was) == old, "a text from before there were tiers")
	for bad: Variant in [0, 1, 9, -2, 2.0, "2", null]:
		var z := Pattern.sound({name = "x", size = Vector2i(8, 8), rows = [["smelter", 0, 0, 0, "", "", bad]]}); ok(z == [{name = "x", size = Vector2i(8, 8), rows = [["smelter", 0, 0, 0, "", ""]]}, 0], "no such tier: %s, %s" % [bad, z])
	ok(Pattern.sound({name = "x", size = Vector2i(8, 8), rows = [["panel", 0, 0, 0, "", "", 2]]})[0].rows[0].size() == 6, "a thing without tiers gets none")
	ok(Pattern.sound({name = "x", size = Vector2i(8, 8), rows = [["smelter", 0, 0, 0, "", "", 2, 3]]}) == [{}, 0], "nor anything behind the tier")
	# bytes from a stranger: bits that are no tier leave the piece out, as a turn that is none does
	var raw := Pattern.unpack(Pattern.pack({name = "x", size = Vector2i(8, 8), rows = [["smelter", 0, 0, 33, "", ""], ["crate", 4, 0, 61, "", ""], ["crate", 6, 0, 9, "", ""]]})); ok(raw[1] == 2 and raw[0].rows == [["crate", 6, 0, 1, "", "", 3]], "%s" % [raw])
## A fire and a chest of these tiers.
func two_(st: int, ct: int) -> Dictionary:
	var r := Pattern.price("smelter", st).duplicate(); var o := Pattern.price("crate", ct); for k in o: r[k] = r.get(k, 0) + o[k]
	return r
## Laid at its tier where that is learned and can be paid, else lower, and taking it back gives all of it back.
func test_tablet_lay_tiers() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var heard: Array = q[1]; var p: Sim.P = s.players[1]; var t = s.parts.tablets
	var a := s.fac.add("smelter", Vector2i(14, 14), 0); s.fac.refit(a, 4); var c := s.fac.add("crate", Vector2i(17, 14), 0); s.fac.refit(c, 3); p.pos = s.terrain.at(Vector2(34, 30))
	s.request(1, "carve", ["Two", Rect2i(14, 14, 5, 2)]); var rows: Array = Pattern.unpack(t._raw(t.list[0]), true)[0].rows; ok(rows.map(Pattern.tier) == [4, 3], "carved with their tiers: %s" % [rows])
	var lay := func(at: Vector2i) -> Array: heard.clear(); s.request(1, "tablet_lay", [1, at, 0]); run(s, 0.5); return [s.fac.at(at), s.fac.at(at + Vector2i(3, 0))]
	var had := s.storage.duplicate(); var got: Array = lay.call(Vector2i(24, 14)); ok(got[0].tier == 4 and got[1].tier == 3 and got[0].maxhp == got[0].hp, "laid as carved: %d %d" % [got[0].tier, got[1].tier]); ok(spent_goods_(had, s) == two_(4, 3), "and paid so: %s" % [spent_goods_(had, s)])
	ok(told_(heard, "raised").size() == 1 and told_(heard, "raised")[0][1][0] == [[got[0].id, 4], [got[1].id, 3]] and heard.map(func(m): return m[0]).find("blay") < heard.map(func(m): return m[0]).find("raised"), "told after they stand: %s" % [told_(heard, "raised")])
	s.request(1, "tablet_back", []); run(s, 0.5); ok(s.storage == had and s.fac.at(Vector2i(24, 14)) == null, "taken back, all is there again: %s" % [spent_goods_(had, s)])
	got = lay.call(Vector2i(24, 14)); s.request(1, "raise", [[got[1].id], 1]); s.request(1, "raise", [[got[0].id], 1]); s.request(1, "raise", [[got[0].id], 2]); s.request(1, "tablet_back", []); run(s, 0.5); ok(s.storage == had, "also after the trowel was at them: %s" % [spent_goods_(had, s)])
	s.techs.erase("works4"); s.techs.erase("frames"); had = s.storage.duplicate(); got = lay.call(Vector2i(24, 20)); ok(got[0].tier == 3 and got[1].tier == 2, "what is not learned is laid lower: %d %d" % [got[0].tier, got[1].tier]); ok(spent_goods_(had, s) == two_(3, 2), "and costs that"); s.techs.works4 = true; s.techs.frames = true
	for k in s.storage: s.storage[k] = 0
	var cheap: Dictionary = two_(1, 1); for k in cheap: s.storage[k] = cheap[k]
	got = lay.call(Vector2i(24, 26)); ok(got[0] != null and got[0].tier == 1 and got[1].tier == 1 and s.storage.values().all(func(count): return count == 0), "with goods for the first tier only, that is what is laid: %s" % [s.storage])
	var mid: Dictionary = two_(1, 3); for k in mid: s.storage[k] = mid[k]
	got = lay.call(Vector2i(24, 32)); ok(got[0].tier == 1 and got[1].tier == 3, "what can be paid is raised: %d %d" % [got[0].tier, got[1].tier])
	var fit := Pattern.pick(rows, PackedByteArray([Pattern.FREE, Pattern.FREE]), s.techs, mid); ok(fit[0] == mid and Array(fit[1]) == [1, 3], "the preview reckons the same: %s" % [fit])
	for k in s.storage: s.storage[k] = 0
	got = lay.call(Vector2i(24, 38)); ok(got[0] == null and told_(heard, "tablet_short")[0][1][1] == cheap, "and short of even that, what is short of it: %s" % [told_(heard, "tablet_short")])
## Every tier of everything through all that happens to a building, and nothing complains.
func test_every_tier() -> void: quiet_("all tiers", _every_tier)
func _every_tier() -> void:
	for type: String in Tiers.OF:
		var q := crew_(["A"]); var s: Sim = q[0]; var p: Sim.P = s.players[1]; var at := _places(s, type); ok(at.size() == 2, "%s has room" % type); if at.size() < 2: continue
		for t: int in range(2, Tiers.count(type) + 1): _one_tier(s, p, type, t, at)
## Two places for one: what needs a room gets one first.
func _places(s: Sim, type: String) -> Array:
	if not Data.BUILDINGS[type].get("indoor", false): return spots_(s, type, 2)
	var r := []
	for at: Vector2i in [Vector2i(20, 20), Vector2i(34, 20)]:
		for q in Factory.kit(at, 0): s.fac.add(q[0], q[1], q[2])
		for y in 6: for x in 6: if s.fac.can_place(type, at + Vector2i(x, y), 0) == "" and r.size() == [Vector2i(20, 20), Vector2i(34, 20)].find(at): r.append(at + Vector2i(x, y))
	return r
func _one_tier(s: Sim, p: Sim.P, type: String, t: int, at: Array) -> void:
	var count := "%s %d" % [type, t]; for k in Data.ITEMS: s.storage[k] = 5000
	var b := s.fac.add(type, at[0], 0); p.pos = s.terrain.at(b.center()); var had := s.storage.duplicate(); s.request(1, "raise", [[b.id], t]); ok(b.tier == t and b.def == Tiers.row(type, t), count + " is raised")
	var loose := Factory.beltlike(b)   # what lies on a stream is not in it
	if not loose: b.inv = {plate = 3}
	run(s, 0.5)
	var w := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var v: Factory.B = w.fac.all.get(b.id); ok(v != null and v.tier == t and v.def == b.def and v.maxhp == b.maxhp, count + " is saved"); run(w, 0.3)
	if type not in Data.TABLET_NOT:
		s.request(1, "carve", ["x", Rect2i(at[0], Vector2i.ONE * b.size)]); var tab: Dictionary = s.parts.tablets.list[-1]; var rows: Array = Pattern.unpack(s.parts.tablets._raw(tab), true)[0].rows.filter(func(r): return r[0] == type); ok(rows.size() == 1 and Pattern.tier(rows[0]) == t, count + " is carved: %s" % [rows])
		p.pos = s.terrain.at(Vector2(at[1]) * Data.TILE); var before := s.storage.duplicate(); s.request(1, "tablet_lay", [tab.id, at[1], 0]); run(s, 0.3); var c: Factory.B = s.fac.at(at[1]); ok(c != null and c.tier == t, count + " is laid")
		s.request(1, "tablet_back", []); run(s, 0.3); ok(s.fac.at(at[1]) == null and s.storage == before, count + " is taken back: %s" % [spent_goods_(before, s)])
		s.request(1, "tablet_erase", [tab.id]); p.pos = s.terrain.at(b.center())
	# the raise was paid, the first tier was not: taking it down gives back the price of both
	for k in Data.ITEMS: s.storage[k] = had[k]
	for k in Tiers.step(type, 1, t, s.covenant): s.storage[k] -= Tiers.step(type, 1, t, s.covenant)[k]
	b.inv = {} if loose else {plate = 3}; b.out = {}; b.hp = b.maxhp; var want := had.duplicate(); var first := Tiers.price(type, 1, s.covenant); for k in first: want[k] += first[k]
	if not loose: var all := Factory.goods(b); ok(all.get("plate", 0) >= 3, count + " has them"); for k in all: want[k] += all[k]   # also what the piece it is at was begun with
	s.construction.take_down(b); ok(s.fac.at(at[0]) == null and spent_goods_(want, s).is_empty(), count + " is taken down, all goods back: %s" % [spent_goods_(want, s)])
	for k in Data.ITEMS: s.storage[k] = 5000
	b = s.fac.add(type, at[0], 0); s.fac.refit(b, t); if b.def.get("safe", false): s.fac.remove(b); return
	s.construction.hurt(b, 1e9); ok(s.fac.at(at[0]) == null, count + " is wrecked")
	if type not in ["worm_pen", "thumper"]:
		p.pos = s.terrain.at(Vector2(at[0]) * Data.TILE); s.repair.mend_around(p); var m: Factory.B = s.fac.at(at[0]); ok(m != null and m.tier == t and m.hp == m.maxhp, count + " is mended as it was")
		if m: m.inv = {}; s.fac.remove(m)
	run(s, 0.2)

## `build_raise` changes the tier of what one looks at, for nothing, and says why not.
func test_dev_tiers() -> void:
	var q := dev_world_(); var s: Sim = q[0]; var at := Vector2i(30, 30); while s.fac.can_place("smelter", at) != "": at.x += 1
	var b := s.fac.add("smelter", at, 0); var had := s.storage.duplicate(); dev_(q, 1, "build_raise 3", {building = b.id}); ok(b.tier == 3 and s.storage == had and s.fac.raised == {b.id: 3}, "raised for nothing: %d" % b.tier)
	dev_(q, 1, "build_raise 1 %d" % b.id); ok(b.tier == 1 and s.fac.raised.is_empty(), "and lowered, by its number")
	for l in ["build_raise", "build_raise x", "build_raise 1", "build_raise 2 99999"]: dev_(q, 1, l, {building = b.id}); ok(bad_(q) and b.tier == 1, l)
	dev_(q, 1, "build_raise 2", {building = s.fac.home().id}); ok(bad_(q), "a temple has no tiers")
## A gift that was raised goes back as a gift where the ark is laid, and the raise is paid back.
func test_flood_raised_gift() -> void:
	var s := sim(); s.raid_t = 1e9; var b := s.fac.add("smelter", Vector2i(40, 40), 0); s.fac.present(b); s.fac.refit(b, 2); var had := s.storage.duplicate(); s.parts.flood._give_back(b)
	var back := Tiers.step("smelter", 1, 2); ok(s.gifts.get("smelter", 0) == 1 and back.keys().all(func(k): return s.storage[k] - had[k] == back[k]), "%s" % [spent_goods_(had, s)])
