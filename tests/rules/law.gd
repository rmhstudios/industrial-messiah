extends "res://tests/rules_spec.gd"
## The tables of the law.

# ---------------------------------------------------------------- the commandments
## Two people at the tables, by day, and nothing that comes by itself.
func lawful_() -> Sim:
	var s := sim(); for k in ["raid_t", "storm_t", "rogue_t", "contract_t"]: s.set(k, 1e9)
	s.rules.plagues = false; s.clock = 0.4; s.join(1, "Ada"); s.join(2, "Ben"); var b := s.fac.add("law", Vector2i(12, 12), 0); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(b.center() + Vector2(3, 0))
	return s
func carve_(s: Sim, r: Array, id := 0, peer := 1) -> void: s.request(peer, "law_carve", [id, r])
func test_law_words() -> void:
	ok(Law.says(["over", "plate", 2000, "make", "plate"]) == "When iron plates are over 2,000, thou shalt not make iron plates", "many"); ok(Law.says(["under", "wire", 50, "give", "wire"]) == "When copper wire is under 50, thou shalt not give out copper wire", "one")
	ok(Law.says(["power", "", 0, "rest", "refinery"]) == "When power is short, thou shalt rest the refineries", "power"); ok(Law.when_says(["night", "", 0, "rest", "miner"]) == "When it is night" and Law.when_says(["raid", "", 0, "rest", "miner"]) == "When a raid cometh", "night and raid")
	var seen := {}; for r in laws_(): var t := Law.says(r); ok(Law.sound(r) and not seen.has(t) and not t.contains("_") and not t.contains("  "), t); seen[t] = true
	for k in Data.LAW.rest: ok(Data.BUILDINGS[k].power < 0 and Data.BUILDINGS[k].kind in ["crafter", "miner", "derrick", "seller"], k + " can rest")
	for k in Data.LAW.many: ok(Data.ITEMS.has(k), k)
	ok(Law.makes().all(func(k): return Data.RECIPES[k].machine != "worm_pen") and Law.makes().size() > 10, "baskets are fed"); ok(Data.RECIPES.keys().filter(func(k): return Data.RECIPES[k].has("of")).all(func(k): var b := Factory.B.new(); b.kind = "crafter"; b.recipe = k; return k not in Law.makes() and Law.aims(["night", "", 0, "make", Data.RECIPES[k].of], b)), "another way to the same good is the same"); ok(range(Data.LAW.most).map(Law.numeral)[-1] == "X", "ten")
## Only at the tables, only what is a rule, no more than ten, and everybody reads who.
func test_law_carve() -> void:
	var s := lawful_(); var l: Law = s.parts.law; var heard := []; s.emit = func(m, d, to = 0): if m in ["toast", "law"]: heard.append([m, d, to])
	var a := ["over", "plate", 2000, "make", "plate"]; var b := ["power", "", 0, "rest", "refinery"]; carve_(s, a); ok(l.laws == [[1, a, "Ada"]] and heard.map(func(q): return q[0]) == ["law", "toast"] and heard[0][1] == [[[1, a, "Ada"]], []] and heard[1][1][0] == "Ada carved commandment I", "carved: %s" % [heard])
	heard.clear(); carve_(s, a.duplicate(), 0, 2); ok(l.laws.size() == 1 and heard.size() == 1 and heard[0][2] == 2, "not twice"); carve_(s, b, 0, 2); ok(l.laws.size() == 2 and l.laws[1] == [2, b, "Ben"], "a second"); heard.clear(); carve_(s, a, 1, 2); ok(l.laws[0][2] == "Ada" and heard.is_empty(), "the same words change nothing")
	carve_(s, b, 1); ok(l.laws[0][1] == a, "nor may it become the other"); var c := ["over", "plate", 3000, "make", "plate"]; carve_(s, c, 1, 2); ok(l.laws[0] == [1, c, "Ben"] and l.laws.size() == 2, "new words, the same place"); heard.clear(); carve_(s, a, 77); ok(l.laws.size() == 2 and heard.size() == 1 and heard[0][2] == 1, "gone: %s" % [heard])
	var had := l.laws.duplicate(true); heard.clear()
	for r in [null, 3, [], ["over"], ["over", "plate", 5, "make"], ["never", "", 0, "make", "plate"], ["over", "spam", 5, "make", "plate"], ["over", "", 5, "make", "plate"], ["over", "plate", -1, "make", "plate"], ["over", "plate", Data.LAW.top + 1, "make", "plate"], ["over", "plate", 5.0, "make", "plate"], ["over", "plate", "5", "make", "plate"], ["over", 5, 5, "make", "plate"], ["night", "plate", 0, "make", "plate"], ["night", "", 1, "make", "plate"], [1, "", 0, "make", "plate"], ["night", "", 0, "slay", "plate"], ["night", "", 0, 4, "plate"], ["night", "", 0, "make", "ore_fe"], ["night", "", 0, "make", "bile"], ["night", "", 0, "make", "tooth"], ["night", "", 0, "rest", "worm_pen"], ["night", "", 0, "rest", "turret"], ["night", "", 0, "rest", 3], ["night", "", 0, "give", "x"], ["night", "", 0, "give", "plate", 1]]: s.request(1, "law_carve", [0, r]); ok(l.laws == had, "no rule: %s" % [r])
	for q in [[], [0], ["0", a], [0.0, a], [null, a], [0, a, 1]]: s.request(1, "law_carve", q); ok(l.laws == had, "nonsense: %s" % [q])
	for q in [[], ["1"], [1.0], [99], [0], [1, 2]]: s.request(1, "law_break", q); ok(l.laws == had, "breaks nothing: %s" % [q])
	ok(heard.is_empty(), "and nobody hears of it: %s" % [heard]); for i in 12: carve_(s, ["over", "wire", i, "make", "wire"])
	ok(l.laws.size() == 10 and l.laws[9][1][2] == 7, "ten"); carve_(s, a, 1); ok(l.laws[0][1] == a, "full tables can still be changed"); heard.clear(); s.request(2, "law_break", [1]); ok(l.laws.size() == 9 and l.laws[0][0] == 2 and heard[1][1][0] == "Ben broke commandment I", "anybody breaks one: %s" % [heard[1]]); carve_(s, a); ok(l.laws.size() == 10 and l.laws[9][0] == 11 and l.laws[9][1] == a, "no id comes again: %s" % [l.laws[9]])
	had = l.laws.duplicate(true); s.players[1].pos = s.terrain.at(Vector2(-60, -60)); heard.clear(); s.request(1, "law_break", [2]); carve_(s, c, 2); ok(l.laws == had and heard.size() == 2 and heard.all(func(q): return q[0] == "toast" and q[2] == 1), "from afar nobody carves: %s" % [heard])
	s = lawful_(); s.fac.remove(s.fac.of("law")[0]); carve_(s, a); ok(s.parts.law.laws.is_empty(), "nor without tables")
## Every reason and everything that can be asked for.
func test_law_kept() -> void:
	var s := lawful_(); var l: Law = s.parts.law; var f := s.fac; var iron := f.add("smelter", Vector2i(20, 0), 0); var wire := f.add("smelter", Vector2i(24, 0), 0); f.set_recipe(wire, "wire"); var hall := f.add("assembler", Vector2i(28, 0), 0); var well := f.add("port", Vector2i(32, 0), 0); f.set_filter(well, "plate"); var other := f.add("port", Vector2i(34, 0), 0); f.set_filter(other, "wire"); var all := [iron, wire, hall, well, other]
	var down := func() -> Array: return all.filter(func(b): return stands_(s, b))
	carve_(s, ["over", "plate", 1000, "make", "plate"]); run(s, 1.1); ok(down.call() == [] and l.on == [], "not over: 1000 is not more than 1000"); s.storage.plate = 1001; run(s, 1.1); ok(down.call() == [iron] and l.on == [1], "over"); ok(iron.id not in f.nat.stuck(), "and it lacks nothing")
	iron.inv = {ore_fe = 4}; run(s, 6.0); ok(iron.inv == {ore_fe = 4} and not iron.active, "what it holds stays"); s.storage.plate = 900; run(s, 2.0); ok(down.call() == [iron], "kept for a while"); run(s, 4.0); ok(down.call() == [] and l.on == [], "and over"); run(s, 1.0); ok(iron.active, "it works again")
	s.request(1, "law_break", [1]); carve_(s, ["under", "wire", 500, "give", "wire"]); run(s, 1.1); ok(down.call() == [], "not under"); s.storage.wire = 499; run(s, 1.1); ok(down.call() == [other], "that wellhouse alone"); s.storage.erase("wire"); run(s, 1.1); ok(down.call() == [other], "nothing is under anything"); f.set_filter(other, "gear"); run(s, 1.1); ok(down.call() == [], "set to something else it runs"); f.set_filter(well, "wire"); run(s, 1.1); ok(down.call() == [well], "and the other stands"); s.request(1, "law_break", [2]); ok(down.call() == [] and l.on == [], "broken, it is over at once")
	carve_(s, ["night", "", 0, "rest", "smelter"]); run(s, 1.1); ok(down.call() == [], "day"); s.clock = 0.76; run(s, 1.1); ok(down.call() == [iron, wire], "night: all of them"); var new := f.add("smelter", Vector2i(20, 4), 0); run(s, 1.1); ok(stands_(s, new), "a new one as well"); s.clock = 0.1; run(s, 11.0); ok(down.call() == [iron, wire], "after midnight"); s.clock = 0.26; run(s, 1.1); ok(down.call() == [], "morning")
	carve_(s, ["raid", "", 0, "rest", "assembler"], 3); s.clock = 0.4; run(s, 1.1); ok(down.call() == [], "no raid"); s.raid = {state = "fight", t = 400.0, house = 0, budget = 5.0, lost = 0, n = 1, ang = 0.0}; l.second(); ok(down.call() == [hall], "a raid"); s.raid = {}; for i in 11: l.second()
	ok(down.call() == [], "won")
	# everything that may rest does, and only that
	for k in Data.LAW.rest:
		var b: Factory.B = f.of(k)[0] if f.of(k) else f.add(k, Vector2i(40, 20), 0); carve_(s, ["night", "", 0, "rest", k], 3); s.clock = 0.8; l.second(); ok(stands_(s, b) and f.hindered.keys().all(func(id): return f.all[id].type == k), k); s.clock = 0.4; for i in 12: l.second()
		ok(f.hindered.is_empty(), k + " again"); if b not in all: f.remove(b)
	var pen := f.add("worm_pen", Vector2i(40, 20), 0); s.clock = 0.8; for r in laws_().filter(func(r): return r[3] != "give"): carve_(s, ["night", "", 0, r[3], r[4]], 3); l.second(); ok(not stands_(s, pen), "never a basket"); if fails: break
	# two about the same machine: it goes when both do
	s = lawful_(); l = s.parts.law; iron = s.fac.add("smelter", Vector2i(20, 0), 0); s.clock = 0.8; carve_(s, ["night", "", 0, "rest", "smelter"]); carve_(s, ["over", "gear", 10, "make", "plate"]); l.second(); ok(stands_(s, iron) and l.on == [1, 2], "both"); s.request(1, "law_break", [1]); ok(stands_(s, iron) and l.on == [2], "still the other"); s.request(1, "law_break", [2]); ok(not stands_(s, iron) and s.fac.hindered.is_empty(), "free")
	# another cause stays
	carve_(s, ["night", "", 0, "rest", "smelter"]); s.fac.hinder(iron.id, "locust", 0.5); l.second(); ok(s.fac.pace(iron.id) == 0.0, "stands"); s.request(1, "law_break", [3]); ok(s.fac.pace(iron.id) == 0.5, "the locusts are still there"); s.fac.remove(iron); l.second(); ok(l._still.is_empty(), "nothing is remembered of it")
## Without tables nothing is kept, but nothing is forgotten.
func test_law_tables() -> void:
	var s := lawful_(); var l: Law = s.parts.law; var b := s.fac.add("smelter", Vector2i(20, 0), 0); s.clock = 0.8; carve_(s, ["night", "", 0, "rest", "smelter"]); run(s, 1.1); ok(stands_(s, b), "kept"); var heard := []; s.emit = func(m, d, _to = 0): if m == "law": heard.append(d)
	run(s, 5.0); ok(heard.is_empty(), "nothing new, nothing said"); var t: Factory.B = s.fac.of("law")[0]; s.request(1, "remove", [t.id]); ok(not s.fac.all.has(t.id), "taken down"); run(s, 1.1); ok(not stands_(s, b) and l.on == [] and l.laws.size() == 1 and heard == [[l.laws, []]], "they sleep: %s" % [heard])
	ok(s.fac.can_place("law", Vector2i(12, 12)) == "", "again"); s.request(1, "build", ["law", Vector2i(12, 12), 0]); run(s, 1.1); ok(stands_(s, b) and l.on == [1], "and wake"); ok(s.fac.can_place("law", Vector2i(12, 16)).begins_with("You already have one"), "one is enough")
	s.construction.hurt(s.fac.of("law")[0], 1e9); ok(s.fac.count.law == 1, "nobody breaks them"); s.parts.sabbath.begin(); s.clock = 0.4; run(s, 30.0); ok(l.on == [1], "on the day of rest nothing changes"); s.parts.sabbath.finish(false); s.clock = 0.4; run(s, 11.0); ok(l.on == [], "afterwards it does")
## Short of power they come one by one, and go only when there is enough for what they let go.
func test_law_power() -> void:
	var s := lawful_(); var l: Law = s.parts.law; var f := s.fac; var kw := f.gen; var fire := []; var halls := []; var feed := func():
		for b in fire: b.inv = {ore_fe = 6}; b.out = {}
		for b in halls: b.inv = {plate = 6}; b.out = {}
	var go := func(sec: int) -> Array:
		var noted := []; for i in sec: feed.call(); run(s, 1.0); if not noted or noted[-1] != l.on: noted.append(l.on.duplicate())
		return noted
	for i in 5: fire.append(f.add("smelter", Vector2i(20 + i * 3, 0), 0)); halls.append(f.add("assembler", Vector2i(20 + i * 4, 5), 0)); f.set_recipe(halls[-1], "gear")
	go.call(2); kw = f.gen; ok(absf(f.draw - 80.0) < 0.1 and kw == 40.0, "80 kW asked of %.0f" % kw)
	carve_(s, ["power", "", 0, "rest", "refinery"]); carve_(s, ["power", "", 0, "rest", "smelter"]); carve_(s, ["power", "", 0, "rest", "assembler"])
	var seen: Array = go.call(4); ok(seen[0] == [2] and seen[-1] == [2, 3] and l.on == [2, 3], "one after the other, and none that has no machines: %s" % [seen]); ok(f.draw < 0.1 and f.sat == 1.0, "%.1f kW" % f.draw)
	seen = go.call(120); ok(seen == [[2, 3]], "no flutter: the halls want 50 of 40: %s" % [seen])
	var lily := f.add("turbine", Vector2i(20, 12), 0); ok(lily.def.power >= 10, "more power"); seen = go.call(60); ok(f.gen >= 60.0 and l.on == [2] and seen.size() <= 2, "the last comes back first, the fires want 30 more: %s" % [seen]); ok(halls.all(func(b): return b.active) and fire.all(func(b): return not b.active), "halls work")
	seen = go.call(120); ok(seen == [[2]], "and it stays so"); f.add("turbine", Vector2i(24, 12), 0); seen = go.call(30); ok(l.on == [] and f.sat == 1.0 and seen.size() <= 2, "all back: %s" % [seen]); ok(go.call(120) == [[]], "for good")
	# whatever is a little short: how often does it turn?
	f.remove(lily); var turns := 0; var was := l.on.duplicate()
	for i in 300: go.call(1); if l.on != was: turns += 1; was = l.on.duplicate()
	ok(turns <= 4, "%d turns in five minutes" % turns)
	# machines that waited ask for a fifth, and more is not kept back for them
	s = lawful_(); l = s.parts.law; f = s.fac; f.add("smelter", Vector2i(20, 0), 0); carve_(s, ["power", "", 0, "rest", "smelter"]); run(s, 12.0); ok(l.on == [], "enough power")
	for i in 5: f.add("lampstand", Vector2i(20 + i, 10), 0)
	f.add("lampstand", Vector2i(26, 10), 0); f.add("lampstand", Vector2i(27, 10), 0); run(s, 2.1); ok(l.on == [1] and l._held[1][1] == 0.0, "short, while the fire waited"); ok(absf(l._need(1) - 1.2) < 0.01, "%.2f kW" % l._need(1))

func test_law_saved() -> void:
	var s := lawful_(); var l: Law = s.parts.law; s.fac.add("smelter", Vector2i(20, 0), 0); s.clock = 0.8; ok(l.keep() == {}, "nothing to keep"); carve_(s, ["night", "", 0, "rest", "smelter"]); carve_(s, ["over", "plate", 5, "make", "gear"], 0, 2); s.request(1, "law_break", [1]); carve_(s, ["night", "", 0, "rest", "smelter"]); run(s, 1.1)
	ok(s.views.welcome(1).parts.law == {laws = l.laws, on = [2, 3]}, "whoever comes knows"); var t := again_(s); var m: Law = t.parts.law; ok(m.laws == l.laws and m.on == [], "saved"); run(t, 1.1); ok(m.on == [2, 3] and stands_(t, t.fac.of("smelter")[0]), "and kept"); t.join(1, "Ada"); t.players[1].pos = s.players[1].pos; carve_(t, ["raid", "", 0, "rest", "miner"]); ok(m.laws[-1][0] == 4, "the next id")
	var good := ["night", "", 0, "rest", "smelter"]; var others := ["night", "", 0, "rest", "miner"]
	m.take({laws = [3, [], [1, good], [1, good, "A"], [1, others, "B"], [2, good, "C"], [0, others, "D"], [-4, others, "D"], [2.0, others, "D"], [3, ["night", "", 0, "rest", "worm_pen"], "D"], [3, others, 5], [7, others, "E\n" + "x".repeat(40)], null]}); ok(m.laws == [[1, good, "A"], [7, others, ("E" + "x".repeat(40)).left(20)]] and m._next == 8 and m.on == [], "only what is sound: %s" % [m.laws]); ok(t.fac.hindered.is_empty(), "nothing is held any more")
	for x in [{}, {laws = 3}, {laws = {}}, {laws = null}]: m.take(x); ok(m.laws == [] and m.keep() == {}, "nothing from %s" % [x])
	m.take({laws = range(1, 30).map(func(i): return [i, ["over", "plate", i, "make", "plate"], "A"])}); ok(m.laws.size() == 10, "never more than ten")
	var world: Sim = s.parts.flood.heir(); ok(world.parts.law.laws == l.laws and not is_same(world.parts.law.laws, l.laws), "they go along"); world.clock = 0.8; run(world, 2.0); ok(world.parts.law.on == [], "and sleep until tables stand"); world.fac.add("law", Vector2i(12, 12), 0); run(world, 1.1); ok(3 in world.parts.law.on, "then they wake")
