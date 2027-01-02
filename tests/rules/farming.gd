extends "res://tests/rules_spec.gd"
## The seasons, fields and beds, and what is got from the water.

## The year, see the part `seasons`. The day says which season it is, and the factory is told once it has turned.
func year_(s: Sim, season: String) -> void: s.days = Data.SEASONS.rows.keys().find(season) * Data.SEASONS.days; s.parts.seasons.tick(0.1)
func test_seasons_order() -> void:
	ok(Data.SEASONS.days == 3 and Data.SEASONS.glide == 60.0 and Data.SEASONS.rows.keys().map(func(k): return str(k)) == ["spring", "summer", "autumn", "winter"], "four of three days")
	var l := range(14).map(func(d): return Data.season_of(d)); ok(l == ["spring", "spring", "spring", "summer", "summer", "summer", "autumn", "autumn", "autumn", "winter", "winter", "winter", "spring", "spring"], "%s" % [l])
	var s := sim(); var y: Seasons = s.parts.seasons; var told := []; var heard := []; s.add_part("ear", Ear.new(heard)); s.emit = func(m, d, _to = 0): if m == "toast": told.append(d[0])
	y.tick(0.1); ok(y.season() == "spring" and y.state() == {now = "spring", left = 3} and told.is_empty(), "a world begins in spring, and nobody is told")
	for d in range(1, 9): s.days = d; y.tick(0.1); y.tick(0.1)
	ok(told.size() == 3 and told[0].begins_with("Summer.") and told[1].begins_with("Autumn.") and told[2].begins_with("Winter comes tomorrow"), "each turn once, and a day before winter: %s" % [told]); ok(y.state() == {now = "autumn", left = 1}, "%s" % y.state())
	s.days = 9; y.tick(0.1); ok(told[-1].begins_with("Winter.") and y.state() == {now = "winter", left = 3, ice = true}, "%s %s" % [told[-1], y.state()]); ok(heard.filter(func(q): return q[0] == "season").map(func(q): return q[2]) == [["summer"], ["autumn"], ["winter"]], "the chronicle hears of it: %s" % [heard]); ok(y.hello(null) == y.state(), "who joins hears the same"); ok(y.keep().is_empty(), "nothing of it is saved")
func test_seasons_fields() -> void:
	var F := Data.FARM; var s := farm_sim([["field", Vector2i(10, 10)], ["vineyard", Vector2i(16, 10)], ["fold", Vector2i(30, 30)]]); var f: Factory.B = s.fac.of("field")[0]; var v: Factory.B = s.fac.of("vineyard")[0]; var o: Factory.B = s.fac.of("fold")[0]
	var fill := func() -> void: f.inv = {water = 90}; v.inv = {water = 90}; o.inv = {water = 90, wheat = 90}; f.out = {}; v.out = {}; o.out = {}; s.fac.nat.set_mstate(f.id, PackedFloat32Array([0, 0, 0, 0, 0])); s.fac.nat.set_mstate(v.id, PackedFloat32Array([0, 0, 0, 0, 0])); s.fac.nat.set_mstate(o.id, PackedFloat32Array([0, 0, 0, 0, 0]))
	year_(s, "summer"); fill.call(); grow(s, 10.0); var base: float = f.prog; var milk: float = o.prog; ok(absf(base - 10.0 * F.alone / 30.0) < 0.01, "as it was: %.3f" % base)
	year_(s, "spring"); fill.call(); grow(s, 10.0); ok(absf(f.prog - base * 1.5) < 0.01 and is_equal_approx(o.prog, milk), "half as fast again, but not the flock: %.3f %.3f" % [f.prog, o.prog]); var g := s.fac.nat.gauge(f.id); ok(is_equal_approx(g[1], 12.0), "and its best says so: %.1f" % g[1])
	year_(s, "autumn"); fill.call(); grow(s, 30.0 / F.alone + 1.0); ok(f.out == {wheat = 8} and v.out == {grape = 8} and o.out.get("milk", 0) == 2 * int(grown_(30.0 / F.alone + 1.0, 20.0)), "doubled, but not the milk: %s %s %s" % [f.out, v.out, o.out]); ok(is_equal_approx(s.fac.nat.gauge(f.id)[1], 16.0), "best %.1f" % s.fac.nat.gauge(f.id)[1])
	grow(s, 30.0 / F.alone * 14); ok(f.out.wheat == f.def.cap, "never more than there is room for: %s" % f.out)
	year_(s, "summer"); fill.call(); grow(s, 10.0); var had: float = f.prog; var fed: float = o.prog; year_(s, "winter"); grow(s, 60.0); ok(f.prog == had and f.out.is_empty() and not f.active, "fields rest and keep how far they had grown: %.3f %.3f" % [f.prog, had]); ok(o.out.get("milk", 0) > 0 and fed > 0.0, "flocks go on: %s" % o.out)
	var why := Array(s.fac.nat.stuck()); ok(why.slice(why.find(f.id)).slice(0, 2) == [f.id, -7] and not o.id in why, "and they say why: %s" % [why]); ok(s.fac.nat.gauge(f.id)[1] == 0.0, "nothing to be had")
	f.out = {wheat = 5}; var p: Sim.P = s.players[1]; p.pack = {}; p.pos = s.terrain.at(f.center() + Vector2(4, 0)); s.request(1, "tend", [f.id]); ok(p.pack.get("wheat", 0) == 5, "what is ripe is still taken by hand: %s" % p.pack)
	year_(s, "summer"); grow(s, 30.0 / F.alone - 9.0); ok(f.out.get("wheat", 0) == 4, "and it goes on where it stopped: %s" % f.out)
	s.parts.land.fix(0.2); year_(s, "winter"); grow(s, 6.0); why = Array(s.fac.nat.stuck()); ok(why[why.find(f.id) + 1] == -6, "withered land is said first: %s" % [why])
	var h := farm_sim([["hive", Vector2i(10, 10)], ["field", Vector2i(13, 10)], ["grove", Vector2i(10, 13)]]); var hive: Factory.B = h.fac.of("hive")[0]; year_(h, "winter"); grow(h, 45.0); ok(hive.out.is_empty(), "beehives rest too"); year_(h, "spring"); grow(h, 27.0); ok(hive.out.get("honey", 0) == 1, "and in spring they are quicker, at half their blossoms: %s" % hive.out)
func grown_(secs: float, time: float) -> float: return floorf(secs / time + 0.001)
func test_seasons_fires() -> void:
	var burnt := func(season: String) -> Array:
		var s := sim(); var g := s.fac.add("generator", Vector2i(10, 10), 0); var r := s.fac.add("reactor", Vector2i(20, 10), 0); g.inv = {fuel = 100}; r.inv = {canned = 100}; year_(s, season); grow(s, 600.0); return [100 - g.inv.fuel, 100 - r.inv.canned, s.fac.nat.gauge(g.id)[6], s.fac.nat.supply(g.id)]
	var a: Array = burnt.call("summer"); var b: Array = burnt.call("winter")
	ok(absi(b[0] - roundi(a[0] * 1.5)) <= 1 and a[0] >= 17, "a bush burns half as much again: %s %s" % [a, b]); ok(a[1] == b[1], "a pillar does not")
	ok(absf(b[2] - b[3] * 5.0 / 1.5 / 0.15) < 0.5 and absf(a[2] - a[3] * 5.0 / 0.15) < 0.5, "and how long it lasts says so: %s %s" % [a, b])
func test_seasons_light() -> void:
	var s := sim(); s.clock = 0.5; s.storm = 0.0
	for k: String in Data.SEASONS.rows: year_(s, k); ok(s.sunlight() == (1.25 if k == "summer" else 1.0), "%s: %.2f" % [k, s.sunlight()])
func test_seasons_promised() -> void:
	ok(Data.COVENANTS.summer.season == "summer" and Data.COVENANTS.summer.mods == {day = 3.0, storm = 0.0}, "long days, no storms")
	var s := under("summer"); var y: Seasons = s.parts.seasons; var heard := []; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	for d in 13: s.days = d; y.tick(0.1); ok(y.season() == "summer" and y.state() == {now = "summer"}, "day %d: %s" % [d, y.state()])
	ok(heard.is_empty(), "nothing ever turns: %s" % [heard])
func test_seasons_old_save() -> void:
	var s := farm_sim([["field", Vector2i(10, 10)]]); s.days = 9; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(not d.get("parts", {}).has("seasons"), "nothing of the year is written")
	var t := Sim.from_save(d); var heard := []; t.emit = func(m, q, _to = 0): if m == "toast": heard.append(q[0])
	run(t, 0.3); ok(t.parts.seasons.season() == "winter" and heard.filter(func(q): return q.begins_with("Winter")).is_empty(), "the day says it: %s" % [heard])
	var f: Factory.B = t.fac.of("field")[0]; f.inv = {water = 20}; grow(t, 20.0); ok(f.prog == 0.0 and f.out.is_empty(), "and the factory goes by it")
func test_farm_tended() -> void:
	var F := Data.FARM; var s := farm_sim([["field", Vector2i(10, 10)]]); var b: Factory.B = s.fac.of("field")[0]; var p: Sim.P = s.players[1]; p.pack = {}
	grow(s, 40.0); ok(b.out.is_empty() and not b.active, "nothing without water"); p.pos = s.terrain.at(b.center() + Vector2(30, 0)); s.request(1, "tend", [b.id]); ok(b.inv.is_empty(), "not from afar")
	p.pos = s.terrain.at(b.center() + Vector2(4, 0)); s.parts.plagues.now = {kind = "blood", on = true}; s.request(1, "tend", [b.id]); ok(b.inv.is_empty(), "nor with blood"); s.parts.plagues.now = {}
	for a in [[], [null], ["x"], [9999]]: s.request(1, "tend", a)
	p.pos = s.terrain.at(b.center() + Vector2(4, 0)); s.request(1, "tend", [b.id]); ok(b.inv.get("water", 0) == Data.RECIPES.wheat.input.water * F.tend, "watered"); s.request(1, "tend", [b.id]); ok(b.inv.water == 2 * F.tend, "and no more than that")
	grow(s, 30.0 / F.alone + 1.0); ok(b.out.get("wheat", 0) == 4, "a harvest without bees takes longer: %s" % b.out); grow(s, 30.0 * 14 / F.alone); ok(b.out.wheat == b.def.cap, "it stands until somebody comes, %s" % b.out)
	p.pack = {plate = s.pack_max(p) - 10}; s.request(1, "tend", [b.id]); ok(p.pack.wheat == 10 and b.out.wheat == b.def.cap - 10, "as much as they can carry"); p.pack = {}; s.request(1, "tend", [b.id]); ok(p.pack == {wheat = b.def.cap - 10} and b.out.is_empty(), "the rest")
	p.dead = 3.0; b.out = {wheat = 5}; s.request(1, "tend", [b.id]); ok(b.out.wheat == 5, "not the dead"); p.dead = 0.0; b.out = {}
	s.parts.land.fix(0.2); var had: float = b.prog; grow(s, 40.0); ok(b.prog == had and b.out.is_empty() and not b.active, "withered land bears nothing"); ok(Array(s.fac.nat.stuck()).has(-6), "and it says so")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.fac.of("field")[0].inv == b.inv and is_equal_approx(t.fac.of("field")[0].prog, b.prog), "kept as it stands")
	s.parts.land.fix(1.0); var f := farm_sim([["fold", Vector2i(10, 10)]]); var o: Factory.B = f.fac.of("fold")[0]; var q: Sim.P = f.players[1]; q.pos = f.terrain.at(o.center() + Vector2(5, 0)); q.pack = {wheat = 10}; f.storage = {wheat = 15}
	f.request(1, "tend", [o.id]); ok(q.pack.is_empty() and f.storage.wheat == 0 and o.inv == {wheat = 25, water = 32}, "the flock eats from the pack, then from the stores: %s" % o.inv); grow(f, 21.0); ok(o.out.get("milk", 0) == 2, "milk")
func test_farm_bees() -> void:
	var s := farm_sim([["hive", Vector2i(10, 10)]]); var h: Factory.B = s.fac.of("hive")[0]; grow(s, 25.0); ok(h.out.is_empty(), "no blossom, no honey"); ok(s.fac.pace(h.id) == 0.0, "they stay at home")
	s.fac.add("field", Vector2i(13, 10), 0); s.fac.add("grove", Vector2i(10, 13), 0); s.parts.farm.second(); s.parts.land._feel(); ok(s.fac.pace(h.id) == 0.5 and s.fac.pace(s.fac.of("field")[0].id) == 1.0, "two of four"); grow(s, 41.0); ok(h.out.get("honey", 0) == 1, "honey, %s" % h.out)
	s.fac.add("solar", Vector2i(60, 60), 0); s.parts.farm.second(); ok(s.fac.pace(h.id) == 0.5, "not from afar"); s.fac.remove(h); s.parts.farm.second(); ok(s.fac.pace(s.fac.of("field")[0].id) == Data.FARM.alone, "without them it is slower")
## Water comes by one stream, the harvest goes by another.
func test_farm_streams() -> void:
	var s := farm_sim([["field", Vector2i(10, 10)], ["belt1", Vector2i(8, 11)], ["belt1", Vector2i(9, 11)], ["belt1", Vector2i(13, 11)], ["crate", Vector2i(14, 11)]]); var c: Factory.B = s.fac.of("crate")[0]
	var spring := s.fac.at(Vector2i(8, 11))
	for i in 1400:
		if spring.item == "": spring.item = "water"
		s.fac.tick(0.1)
	ok(c.inv.get("wheat", 0) >= 8, "nobody was there: %s" % c.inv); var bake := farm_sim([["bakehouse", Vector2i(10, 10)]]); ok(Factory._air(bake.fac.of("bakehouse")[0]) == 0.0, "an oven that does not wither")
func test_feast() -> void:
	var T := Data.FEAST; var s := farm_sim([["table", Vector2i(10, 10)]]); var b: Factory.B = s.fac.of("table")[0]; s.join(2, "B"); var a: Sim.P = s.players[1]; var c: Sim.P = s.players[2]; var got := []; s.emit = func(m, d, to = 0): if m == "ach": got.append([d, to])
	var f: Farm = s.parts.farm; for p: Sim.P in [a, c]: p.pos = s.terrain.at(b.center() + Vector2(4, 0))
	s.request(1, "feast", [b.id]); ok(f.fed.is_empty(), "nothing to eat"); s.storage = {bread = 6, wine = 6, honey = 6}; s.request(1, "feast", [b.id]); ok(f.fed == {A = T.time} and s.storage == {bread = 4, wine = 5, honey = 5}, "alone: %s" % f.fed)
	s.request(1, "feast", [b.id]); ok(s.storage.bread == 4, "once"); ok(f.might(a) == T.might and f.might(c) == 1.0, "only who has eaten")
	for i in 30: f.second()
	s.request(2, "feast", [b.id]); ok(f.fed == {A = T.time + T.more, B = T.time + T.more} and ["feast", 1] in got and ["feast", 2] in got, "a second guest does both good")
	for i in int(T.together) + 1: f.second()
	ok(f.tables.is_empty() and not f.state().has("tables"), "the table is bare again"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.farm.fed == f.fed, "kept"); f.take({fed = {"A": "x", "B": INF, "C": -1.0, 4: 2.0}}); ok(f.fed.is_empty(), "nonsense is not believed")
	s.storage = {bread = 6, wine = 6, honey = 6, fish = 3}; f.fed = {}; s.request(1, "feast", [b.id]); s.request(2, "feast", [b.id]); ok(s.storage.fish == 1 and s.storage.bread == 2 and f.fed == {A = T.time + T.more + T.longer, B = T.time + T.more + T.longer}, "fish for one is good for both: %s %s" % [s.storage, f.fed])
## Shoals: the same on every machine, fewer fish where the land does not live, what is taken comes back, and what the host allows a hand.
func test_fish() -> void:
	var F := Data.FISH; var s := farm_sim([]); var part: Fish = s.parts.fish; var p: Sim.P = s.players[1]; var nat := part.shoals(); s.techs.fishing = true; p.pack = {}; var heard := []; s.emit = func(m, d, _to = 0): if m == "fish": heard.append(d)
	var other := NativeFish.new(); other.setup(s.terrain.nat, s.terrain.level); ok(nat.len() > 100 and other.len() == nat.len() and range(0, nat.len(), 7).all(func(i): return other.at(i) == nat.at(i) and nat.find(nat.cell(i)) == i and s.terrain.wet(nat.at(i).x, nat.at(i).y)), "%d shoals, all in the water" % nat.len()); ok(nat.find(-5) == -1, "none there")
	ok(range(nat.len()).filter(func(i): return nat.at(i).length() < 300.0 and nat.lies(i).y < 12.0).size() > 8, "some near home and near a bank")
	ok(Fish.room(1.0) == F.full and Fish.room(0.45) == roundi(F.full * F.least) and Fish.room(0.0) == 0, "as many as the land lets live")
	var c := nat.cell(3); var at := nat.at(3); p.pos = s.terrain.at(at + Vector2(3, 0)); s.request(1, "fish", [c, 4, at, false]); ok(p.pack == {fish = 4} and part.many(c) == F.full - 4 and heard[-1] == [1, c, 4, at, false, 4.0], "a net: %s %s" % [p.pack, heard])
	s.request(1, "fish", [c, 99, at, true]); ok(p.pack.fish == 5, "a line takes one"); s.request(1, "fish", [c, 99, at, false]); s.request(1, "fish", [c, 99, at, false]); ok(p.pack.fish == F.full and part.many(c) == 0, "no more than there are")
	for i in int(F.back) + 1: part.second()
	ok(part.many(c) == 1, "one is back after a minute"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.fish.low == part.low, "kept"); part.take({low = {"x": 1.0, 4: NAN, 5: -1.0, 6: 99.0}}); ok(part.low == {6: float(F.full)}, "nonsense is not believed: %s" % part.low); part.take({})
	var had: int = p.pack.fish; for bad: Array in [[], [c], [c, 2, at], ["a", 2, at, false], [c, 2, Vector2(NAN, 0), false], [-9, 2, at, false], [c, -3, at, false]]: s.request(1, "fish", bad); s.request(1, "angle", bad)
	ok(p.pack.fish == had and part.lines.is_empty(), "nonsense catches nothing"); p.pack = {fish = s.pack_max(p) - 1}; s.request(1, "fish", [c, 3, at, false]); ok(p.load() == s.pack_max(p), "no more than one can carry"); p.pack = {}
	s.request(1, "angle", [c, at]); ok(part.state().lines == {1: [c, at]}, "others see the line"); p.pos = s.terrain.at(at + Vector2(200, 0)); s.request(1, "fish", [c, 3, at, false]); part.second(); ok(p.pack.is_empty() and part.state().is_empty(), "not from afar, and the line is in")
	p.pos = s.terrain.at(at); s.parts.plagues.now = {kind = "blood", on = true}; s.request(1, "fish", [c, 3, at, false]); ok(p.pack.is_empty(), "nor out of blood"); s.parts.plagues.now = {}; s.techs.erase("fishing"); s.request(1, "fish", [c, 3, at, false]); ok(p.pack.is_empty(), "nor before one has learnt it")
	s.techs.fishing = true; var pond: int = range(nat.len()).filter(func(i): return s.terrain.still(nat.at(i)) and part.many(nat.cell(i)) > 0)[0]; at = nat.at(pond); c = nat.cell(pond); p.pos = s.terrain.at(at + Vector2(3, 0))
	s.terrain.freeze(true); s.request(1, "fish", [c, 1, at, false]); var none := p.pack.is_empty(); s.terrain.freeze(false); s.request(1, "fish", [c, 1, at, false]); ok(none and p.pack == {fish = 1}, "nor through ice")
## A net from bank to bank: where it may stand, what narrow water, a second net and blood do to it, and that it fills and is emptied.
func test_river_net() -> void:
	var s := farm_sim([]); var N := Data.SEINE; var part: Fish = s.parts.fish; var nat := part.shoals(); s.storage = {plate = 999, wire = 999}; s.techs.seines = true; var spot := []
	for i in nat.len():
		var c := nat.at(i); if c.length() < 90.0 or c.length() > 500.0 or spot: continue
		for x in range(-14, 15): for y in range(-14, 15): for r in 4:
			var t := Vector2i((c / Data.TILE).floor()) + Vector2i(x, y); if spot or s.fac.can_place("seine", t, r) != "": continue
			var q := Fish.span(s.terrain, t, r); if q.y - q.x >= N.full: spot = [t, r, q]
	ok(spot.size() == 3, "there is a place for one"); if spot.is_empty(): return
	ok(spot[2].y - spot[2].x <= N.far + 0.5 and s.terrain.wet((Vector2(spot[0]) + Vector2.ONE + Vector2(Factory.DIRS[spot[1]]) * spot[2].x * 0.5).x * 2.0, (Vector2(spot[0]) + Vector2.ONE + Vector2(Factory.DIRS[spot[1]]) * spot[2].x * 0.5).y * 2.0), "it begins in the water: %s" % [spot])
	ok(range(4).any(func(r): return s.fac.can_place("seine", spot[0], r) == "Its front needs water" or s.fac.can_place("seine", spot[0], r).begins_with("No other bank")), "not every way round"); ok(s.fac.can_place("seine", Vector2i(12, 12), 0) == "Its front needs water", "not at home: %s" % s.fac.can_place("seine", Vector2i(12, 12), 0))
	var b: Factory.B = s.fac.add("seine", spot[0], spot[1]); s.construction.recount(); s.parts.land._feel(); part.second(); ok(s.fac.pace(b.id) == 1.0 and not Factory.turns(b), "wide water, a full catch: %s" % s.fac.pace(b.id)); grow(s, 61.0); ok(b.out.get("fish", 0) in [4, 5], "five a minute: %s" % b.out)
	var p: Sim.P = s.players[1]; p.pack = {}; p.pos = s.terrain.at(b.center()); s.request(1, "tend", [b.id]); ok(p.pack.get("fish", 0) >= 4 and b.out.is_empty(), "emptied by hand: %s" % p.pack)
	s.parts.plagues.now = {kind = "blood", on = true}; part.second(); ok(s.fac.pace(b.id) == 0.0, "nothing lives in blood"); s.parts.plagues.now = {}; part.second(); ok(s.fac.pace(b.id) == 1.0, "and again")
	var calm := s.terrain.still(b.center() + Vector2(Factory.DIRS[b.rot]) * (spot[2].x + spot[2].y) * 0.5); s.terrain.freeze(true); part.second(); var ice := s.fac.pace(b.id); var where := Fish.span(s.terrain, b.pos, b.rot); s.terrain.freeze(false); part.second(); ok(ice == (0.0 if calm else 1.0) and where == spot[2] and s.fac.pace(b.id) == 1.0, "nor in ice, but running water never freezes: %s %s" % [calm, ice])
	var o := s.fac.add("seine", spot[0] + Vector2i(Vector2(Factory.DIRS[spot[1]]).orthogonal()) * 3, spot[1]); if Fish.span(s.terrain, o.pos, o.rot).y > 0.0: part.second(); ok(is_equal_approx(s.fac.pace(b.id), 0.5), "two share: %s" % s.fac.pace(b.id)); s.fac.move([o], [[o.pos + Vector2i(200, 0), o.rot, ""]]); part.second(); ok(s.fac.pace(b.id) == 1.0, "the other one moved away: %s" % s.fac.pace(b.id))
## A jetty at the water, a boat bought there and rowed out, friends aboard, the fish of the deep, and the way home of one left alone.
func test_boat() -> void:
	var s := farm_sim([]); var B := Data.BOAT; var F := Data.FISH; var part: Boats = s.parts.boats; var fish: Fish = s.parts.fish; var nat := fish.shoals(); s.storage = {plate = 999, wire = 999}; s.credits = 1e6
	var deep := []; var great := []; for i in nat.len(): if NativeFish.deep(nat.cell(i)): (great if NativeFish.great(nat.cell(i)) else deep).append(i)
	ok(great.size() == 1 and deep.all(func(i): return nat.lies(i).x <= nat.lies(great[0]).x), "one great fish, where it is deepest: %s" % [great])
	ok(deep.size() >= 5 and deep.all(func(i): return nat.lies(i).x >= 4.0 and nat.lies(i).y > F.line), "%d places in the deep, none within a line's reach of a bank" % deep.size()); if deep.is_empty(): return
	var spot := []; var dry := 0
	for i in nat.len():
		var c := nat.at(i); if c.length() < 90.0 or c.length() > 600.0 or spot: continue
		for x in range(-9, 10): for y in range(-9, 10): for r in 4:
			var moment := Vector2i((c / Data.TILE).floor()) + Vector2i(x, y); if spot: continue
			s.techs.boat = true; var why := s.fac.can_place("jetty", moment, r); dry += int(why == "Its front needs deep water"); if why == "": spot = [moment, r]
	ok(spot.size() == 2 and dry > 0, "one place serves, others do not"); if spot.is_empty(): return
	var b := s.fac.add("jetty", spot[0], spot[1]); s.construction.recount(); var p: Sim.P = s.players[1]; p.pos = s.terrain.at(b.center()); s.techs.erase("boat"); s.request(1, "boat", []); ok(part.boats().is_empty(), "not before the research"); s.techs.boat = true
	s.request(1, "boat", []); ok(part.boats().size() == 1 and s.credits == 1e6 - B.price * s.cost_mul() and s.storage.plate == 979, "bought: %s" % s.credits); if part.boats().is_empty(): return
	var e: Sim.Ent = part.boats()[0]; ok(s.terrain.level - s.terrain.height(e.pos.x, e.pos.y) > B.draft and Factory.gap(b, e.pos) < 11.0 and is_equal_approx(e.y, s.terrain.level), "it lies before the jetty: %.1f m" % Factory.gap(b, e.pos))
	s.request(1, "boat", []); ok(part.boats().all(func(o): return o == e or o.pos.distance_to(e.pos) > B.room), "another one not in the same place"); for o: Sim.Ent in part.boats(): if o != e: s.ents.erase(o.id)
	s.request(1, "enter", [e.id]); ok(e.driver == 1 and p.vehicle == e.id and Boats.aboard(s, p), "somebody rows it"); var q: Sim.P = s.players[2] if s.players.has(2) else s.join(2, "Eve"); q.pos = s.terrain.at(b.center()); s.request(2, "along", [e.id]); ok(q.on == e.id and Boats.aboard(s, q), "and a friend sits in it: %s" % q.on)
	s.techs.fishing = true; s.parts.land.fix(1.0); var at := nat.at(deep[0]); var cell := nat.cell(deep[0]); e.pos = at + Vector2(6, 0); p.pos = Vector3(e.pos.x, e.y, e.pos.y); s.seats.tick(); p.pack = {}; q.pack = {}; ok(fish.many(cell) == F.deep.full, "three there: %d" % fish.many(cell))
	s.request(1, "fish", [cell, 3, at, false]); ok(p.pack.is_empty(), "no net goes so deep"); s.request(1, "fish", [cell, 3, at, true]); s.request(2, "fish", [cell, 1, at, true]); ok(p.pack == {deepfish = 1} and q.pack == {deepfish = 1} and fish.many(cell) == 1, "a line takes one each: %s %s" % [p.pack, q.pack])
	for i in 118: fish.second()
	ok(fish.many(cell) == 1, "it takes four minutes"); for i in 125: fish.second()
	ok(fish.many(cell) == 2, "until one is back")
	# the great fish: who pulls while it runs loses it, who lets go in time has it, sooner with friends
	var big := nat.cell(great[0]); var over := func(wise: bool, count: int) -> float:
		var f := {force = 1.0, strain = 0.0, runs = true, left = 1.0}; for k in 6000: var r := Fish.tug(f, not wise or not f.runs and f.strain < 0.8, count, 0.05); if r: return k * 0.05 * r
		return 0.0
	seed(7); var alone: float = over.call(true, 0); var three: float = over.call(true, 2); ok(over.call(false, 0) < 0.0 and alone > 12.0 and alone < 60.0 and three > 0.0 and three < alone, "%.0f s alone, %.0f as three" % [alone, three])
	e.pos = nat.at(great[0]) + Vector2(6, 0); p.pos = Vector3(e.pos.x, e.y, e.pos.y); s.seats.tick(); p.pack = {}; ok(fish.many(big) == 1, "it is there"); s.request(1, "fish", [big, 5, nat.at(great[0]), false]); ok(p.pack.is_empty(), "no net holds it")
	s.request(1, "fish", [big, 5, nat.at(great[0]), true]); s.request(1, "fish", [big, 5, nat.at(great[0]), true]); ok(p.pack == {greatfish = 1} and fish.many(big) == 0, "landed, and there is only one"); ok(is_equal_approx(F.great.back * Fish.back(1.0, F.great), 1.0) and Fish.room(0.0, F.great) == 0, "back in 90 minutes, on living land"); e.pos = at + Vector2(6, 0); p.pos = Vector3(e.pos.x, e.y, e.pos.y)
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t != null and t.parts.boats.boats().size() == 1 and t.fac.count.jetty == 1, "saved"); t.parts.boats.second(); ok(is_equal_approx(t.parts.boats.boats()[0].y, t.terrain.level), "and afloat")
	var stiff := s.terrain.still(e.pos); var lies := Boats.slip(s.terrain, b.pos, b.rot); p.pack = {}; s.terrain.freeze(true); var held := part._berth(b, null).is_finite(); var sunk := s.terrain.still(lies); s.request(1, "fish", [cell, 1, at, true]); part.second(); var high := e.y; var same := Boats.slip(s.terrain, b.pos, b.rot) == lies; s.terrain.freeze(false)
	ok(p.pack.is_empty() == stiff and held != sunk and same and is_equal_approx(high, s.terrain.level), "in ice nothing bites, no boat is launched, and none sinks: %s %s" % [stiff, sunk]); p.pack = {}
	s.request(2, "leave_seat", []); s.request(1, "exit", [e.pos, e.y, 0.0]); ok(e.driver == 0 and p.vehicle == 0 and q.on == 0, "both got out"); p.pos = Vector3.ZERO; q.pos = Vector3.ZERO
	for i in int(B.home) - 2: part.second()
	ok(e.pos.distance_to(at) < 7.0, "it waits"); for i in 4: part.second()
	ok(Factory.gap(b, e.pos) < 11.0, "and is back at the jetty")
func test_farm_reckoned() -> void:
	var p := Reckon.plan("bread", 12.0, 2.0); var q := Reckon.plan("bread", 12.0); var field := func(r): return r.made.filter(func(m): return m[1] == "field")[0][2]
	ok(field.call(p) == field.call(q) and field.call(q) > 0.0, "crops do not hurry with the machines: %s %s" % [field.call(p), field.call(q)])
func test_farm_told() -> void:
	var s := farm_sim([["field", Vector2i(10, 10)], ["vineyard", Vector2i(200, 200)]]); var b: Factory.B = s.fac.of("field")[0]; s.players[1].pos = s.terrain.at(b.center()); b.out = {wheat = 7}; s.parts.farm._n = 0; var r: PackedByteArray = s.parts.farm.swift(s.players[1])
	ok(r.size() == Farm.ROW and r.decode_u32(0) == b.id and r[4] == 255 and r[5] == 7, "only what is near"); ok(Farm.high(0, 0.0) < Farm.high(0, 0.5) and Farm.MOST * Farm.ROW <= 1200, "it grows")

## Which water freezes comes from the seed alone, about half of it, and never half a lake.
func test_ice_still() -> void:
	for seed_ in [1, 7, 42]:
		var a := Terrain.new(seed_); var b := Terrain.new(seed_); var y := a.level; var wet := 0; var calm := 0; var same := true; var half := 0
		for j in range(-460, 460): for i in range(-460, 460):
			var p := Vector2(i, j) * 2.0; var s := a.still(p); same = same and s == b.still(p)
			if a.bed_height(p.x, p.y) >= y: continue
			wet += 1; calm += int(s); for d in [Vector2(2, 0), Vector2(0, 2), Vector2(2, 2), Vector2(2, -2)]: var q: Vector2 = p + d; if a.bed_height(q.x, q.y) < y and a.still(q) != s: half += 1
		ok(same, "the same on two machines, seed %d" % seed_); ok(wet > 1000 and calm > wet * 0.3 and calm < wet * 0.7, "%d: %.0f%% of the water freezes" % [seed_, 100.0 * calm / wet]); ok(half == 0, "%d: %d edges in the middle of the water" % [seed_, half])
## The nearest still spot with water over it, and nothing but still water for `room` metres round it.
func still_spot(t: Terrain, deep := 1.0, room := 6.0) -> Vector2:
	for i in 60000: var q := Vector2.from_angle(i * 2.4) * (60.0 + sqrt(i) * 3.0); if t.still(q) and t.level - t.bed_height(q.x, q.y) > deep and range(16).all(func(k): var o: Vector2 = q + Vector2.from_angle(k * TAU / 8.0) * (room if k < 8 else room * 0.5); return t.still(o) and o.length() < 900.0): return q
	return Vector2.INF
func test_ice_ground() -> void:
	var t := Terrain.new(5); var p := still_spot(t); ok(p != Vector2.INF, "a pond"); var bed := t.height(p.x, p.y); var was := t.nat.heights_bytes(); var looks := func() -> Array: return [t.height(p.x, p.y), t.normal(p.x, p.y), t.nat.face(p.x, p.y), t.nat.raycast(Vector3(p.x, 50, p.y), Vector3.DOWN, 200.0).y]
	var summer: Array = looks.call(); ok(not t.frozen(p) and t.wet(p.x, p.y) and t.open(p.x, p.y), "open water")
	t.freeze(true); t.freeze(true); ok(t.frozen(p) and t.height(p.x, p.y) == t.level and t.normal(p.x, p.y) == Vector3.UP and t.nat.face(p.x, p.y) == Vector4(0, 1, 0, t.level), "ice is ground: %.2f" % t.height(p.x, p.y))
	ok(absf(t.nat.raycast(Vector3(p.x, 50, p.y), Vector3.DOWN, 200.0).y - t.level) < 0.01, "and stops what is aimed at it"); ok(t.bed_height(p.x, p.y) == bed and t.nat.heights_bytes() == was and t.wet(p.x, p.y) and not t.open(p.x, p.y), "the land under it is as it was")
	var low := 0; var dry := 0; for i in 40000: var q := Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0; var h := t.bed_height(q.x, q.y); if t.height(q.x, q.y) != h: low += 1; dry += int(h >= t.level or t.height(q.x, q.y) != t.level or not t.still(q))
	ok(low > 100 and dry == 0, "max of land and level, on still water only: %d wrong of %d" % [dry, low])
	t.freeze(false); ok(looks.call() == summer and not t.frozen(p), "thawed, everything as before")
	Terrain._cache.erase(5); Terrain.of(5).freeze(true); ok(not Terrain.clean(5).frozen(still_spot(Terrain.of(5))) and Terrain.of(5).height(p.x, p.y) == bed, "a new world begins thawed")
func test_ice_build() -> void:
	var s := sim(); var t := s.terrain; var at := Vector2i.MAX
	for i in 200000:
		var q := Vector2i((Vector2.from_angle(i * 2.4) * (30.0 + sqrt(i) * 1.5)).floor()); var c := (Vector2(q) + Vector2(0.5, 0.5)) * Data.TILE; if not t.still(c) or range(4).any(func(k): return t.level - t.bed_height((q.x + k % 2) * 2.0, (q.y + k / 2) * 2.0) < 0.2): continue
		if s.fac.can_place("crate", q) == "": at = q; break
	ok(at != Vector2i.MAX, "a crate may stand in shallow still water"); if at == Vector2i.MAX: return
	s.fac.add("crate", at, 0); var y := s.fac.base_y("crate", at); var next := at + Vector2i(int(Data.BUILDINGS.crate.size), 0); var was := s.fac.can_place("crate", next)
	t.freeze(true); ok(s.fac.base_y("crate", at) == y and y < t.level, "what stands in the water keeps its height: %.2f under %.2f" % [y, t.level]); var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); u.terrain.freeze(true); ok(u.fac.base_y("crate", at) == y, "loaded in winter too")
	var c2 := (Vector2(next) + Vector2(0.5, 0.5)) * Data.TILE; if t.frozen(c2): ok(s.fac.can_place("crate", next) == "Not on ice", "nothing is built on ice: %s" % s.fac.can_place("crate", next))
	var p := still_spot(t); ok(s.fac.can_place("crate", Vector2i((p / Data.TILE).floor())) == "Not on ice", "nor out on the pond: %s" % s.fac.can_place("crate", Vector2i((p / Data.TILE).floor())))
	t.freeze(false); ok(s.fac.can_place("crate", next) == was, "and in summer as before: %s" % s.fac.can_place("crate", next)); s.forget(); u.forget()
