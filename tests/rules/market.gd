extends "res://tests/rules_spec.gd"
## Selling and buying: the market, the merchants, contracts, ports, goals and the years of plenty and famine.

## Ships to friends. The site is made up here, see tests/online.py for one that answers: `sea` is what it would say.
func quay() -> Array:
	var s := sim(); s.raid_t = 1e9; s.join(1, "Ada"); s.level = 5; var b := s.fac.add("harbour", Vector2i(12, 12), 0); s.construction.recount(); s.players[1].pos = s.terrain.at(b.center()); var h: Harbour = s.parts.harbour; h.settle("own"); h.kept = h.serial
	var sea := {harbour = {id = h.mark, name = "Eden", code = "AAAA-BBBB"}, friends = [{id = "f".repeat(32), name = "Nod", owner = "Eve", away = 5, about = {level = 4, ashore = 40, knows = ["plate", "glass", "steel", "nonsense", 7]}}], voyages = []}; h.hear(sea); return [s, h, sea]
func sail(sea: Dictionary, d: Dictionary) -> Dictionary: var v := {id = "a".repeat(32), side = "to", friend = "f".repeat(32), friendName = "Nod", cargo = {"plate": 300}, take = {"plate": 300}, pay = {"glass": 200}, state = "open", turn = "to", rev = 0, wait = 0}; v.merge(d, true); sea.voyages = [v]; return sea
func test_harbour_send() -> void:
	var q := quay(); var s: Sim = q[0]; var h: Harbour = q[1]; var sea: Dictionary = q[2]; var to := "f".repeat(32); var p: Sim.P = s.players[1]; var at := p.pos
	var send := func(a: Array) -> int: var before := h.say.size(); s.request(1, "ship_send", a); return h.say.size() - before
	p.pos += Vector3(60, 0, 0); ok(send.call([to, {plate = 100}, {}]) == 0, "nobody loads from afar"); p.pos = at
	for a: Array in [["e".repeat(32), {plate = 100}, {}], [to, {}, {glass = 5}], [to, {plate = 1001}, {}], [to, {gear = 5}, {}], [to, {plate = 5}, {motor = 1}], [to, {plate = -5}, {}], [to, {plate = NAN}, {}], [to, 7, {}], [to], [7, {}, {}], [to, {plate = 5}, {glass = int(Data.ITEMS.glass.stack) * Data.SHIPS.hold + 1}]]: ok(send.call(a) == 0, "not %s" % [a])
	ok(s.storage.plate == 1000 and s.storage.gear == 1000, "and nothing is gone"); ok(send.call([to, {plate = 300}, {glass = 200}]) == 1 and s.storage.plate == 700, "loaded"); ok(h.next().is_empty(), "nobody speaks of it before a save has it")
	var kept := s.to_save(); h.kept = h.serial; var w := h.next(); ok(w.do == "send" and w.cargo == {plate = 300} and w.pay == {glass = 200}, "then it is said: %s" % [w])
	var t := Sim.from_save(bytes_to_var(var_to_bytes(kept))); var o: Harbour = t.parts.harbour; ok(t.storage.plate == 700 and o.next().id == w.id and o.mark == h.mark, "a game that died says the very same again")
	h.said(w); ok(h.next().is_empty() and h.say.is_empty(), "said once"); h.kept = h.serial
	h.hear(sail(sea, {id = w.id, side = "from", turn = "from", rev = 1, pay = {"glass": 100}})); s.request(1, "ship_answer", [w.id, 0, "agree", {}, {}]); ok(h.say.is_empty(), "an answer to an offer that is no more"); s.request(1, "ship_answer", [w.id, 1, "agree", {}, {}]); ok(h.say.size() == 1 and s.storage.glass == 1000, "agreed, and nothing leaves for it"); s.request(1, "ship_answer", [w.id, 1, "end", {}, {}]); ok(h.say.size() == 1, "one word at a time")
	h.kept = h.serial; h.said(h.next()); h.hear(sail(sea, {id = w.id, side = "from", state = "agreed", take = {"plate": 250}, pay = {"glass": 100}, wait = 9})); ok(h.lying.is_empty() and s.storage.plate == 700, "not before it is home")
	h.hear(sail(sea, {id = w.id, side = "from", state = "agreed", take = {"plate": 250}, pay = {"glass": 100}})); ok(h.lying == {glass = 100} and s.storage.plate == 750, "home: what they left is back in the stores, what they gave lies at the quay"); h.hear(sea); h.hear(sea); ok(h.lying == {glass = 100} and s.storage.plate == 750, "and only once")
	ok(h.done().is_empty(), "the site hears of it once a save has it"); h.kept = h.serial; ok(h.done() == [w.id], "then it does"); t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); t.parts.harbour.hear(sea); ok(t.storage.plate == 750 and t.parts.harbour.lying == {glass = 100}, "nor once more after a restart"); sea.voyages = []; h.hear(sea); ok(h.landed.is_empty(), "forgotten")
	for i in 20: s.request(1, "ship_send", [to, {plate = 1}, {}])
	ok(h.say.size() == Data.SHIPS.out, "no more than %d ships at once" % h.say.size()); var count: int = s.storage.plate; w = h.say[0]; h.refused(w, "No"); ok(s.storage.plate == count + 1 and h.say.size() == Data.SHIPS.out - 1, "what no ship takes comes back")
	count = s.storage.plate; h.settle("w_1"); ok(s.storage.plate == count + Data.SHIPS.out - 1 and h.say.is_empty() and h.mark != o.mark and h.known.is_empty(), "a copy of the world somewhere else has a harbour of its own")
func test_harbour_answer() -> void:
	var q := quay(); var s: Sim = q[0]; var h: Harbour = q[1]; var sea: Dictionary = q[2]; var id := "a".repeat(32); var ask := func(a: Array) -> void: s.request(1, "ship_answer", a)
	h.hear(sail(sea, {wait = 60})); ask.call([id, 0, "agree", {}, {}]); ok(h.say.is_empty(), "not before it is there"); h.hear(sail(sea, {pay = {"glass": 1001}})); ask.call([id, 0, "agree", {}, {}]); ok(h.say.is_empty() and s.storage.glass == 1000, "nobody pays what he has not"); h.hear(sail(sea, {}))
	for a in [[id, 0, "offer", {}, {glass = 5}], [id, 0, "offer", {plate = 301}, {}], [id, 0, "offer", {gear = 1}, {}], [id, 0, "steal", {}, {}], [id, "0", "agree", {}, {}]]: ask.call(a); ok(h.say.is_empty(), "not %s" % [a])
	ask.call([id, 0, "offer", {plate = 300}, {glass = 80}]); ok(s.storage.glass == 920 and h.aside == {id: {"glass": 80}}, "what we offer is set aside"); h.kept = h.serial; h.said(h.next()); h.hear(sail(sea, {turn = "from", rev = 1, pay = {"glass": 80}})); ok(s.storage.glass == 920, "and stays there while they think")
	var kept := s.to_save(); h.hear(sail(sea, {turn = "to", rev = 2, pay = {"glass": 120}})); ok(s.storage.glass == 1000 and h.aside.is_empty(), "they want more: ours is back"); ask.call([id, 2, "agree", {}, {}]); ok(s.storage.glass == 880, "agreed"); h.hear(sail(sea, {state = "agreed", rev = 3, pay = {"glass": 120}})); ok(s.storage.glass == 880 and h.lying == {plate = 300} and h.aside.is_empty(), "the goods are ours, the price is paid")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(kept))); t.parts.harbour.hear(sail(sea, {state = "agreed", rev = 2, pay = {"glass": 80}})); ok(t.storage.glass == 920 and t.parts.harbour.lying == {plate = 300}, "the same for a game that was not there when they agreed"); t = Sim.from_save(bytes_to_var(var_to_bytes(kept))); t.parts.harbour.hear(sail(sea, {state = "home", rev = 2, wait = 9})); ok(t.storage.glass == 1000 and t.parts.harbour.lying.is_empty(), "or when they called it back")
	t = Sim.from_save(bytes_to_var(var_to_bytes(kept))); sea.voyages = []; t.parts.harbour.hear(sea); ok(t.storage.glass == 1000, "or when the site knows nothing of it any more")
	for d in [{}, {harbour = {}}, {harbour = {}, friends = [7, {}, {id = "x"}], voyages = [7, {}, {id = id, side = "up"}]}, {harbour = {code = 7}, friends = [{id = "f".repeat(32), about = 7}], voyages = [{id = id, side = "to", turn = "to", state = "open", cargo = {plate = "many", gear = 1e30, nonesuch = 3}}]}]: h.hear(d)
	ok(h.voyage(id).cargo.is_empty() and h.friend("f".repeat(32)).about.knows == [], "nonsense does no harm")
## So that a finished garden cannot flood a new one: what comes ashore is limited, and is of use here but no money.
func test_harbour_yard() -> void:
	var q := quay(); var s: Sim = q[0]; var h: Harbour = q[1]; h.lying = {plate = 100000, steel = 100000}; h.heap = 0.0; for i in 60: h.second()
	var worth := func() -> float: return Harbour.worth(h.yard)
	ok(absf(worth.call() - h.rate()) <= Data.ITEMS.steel.value * 2.0, "in a minute %.0f of %.0f" % [worth.call(), h.rate()]); h.yard = {}; h.lying = {}; for i in 7200 * 3: h.second()
	h.lying = {plate = 100000}; h.second(); ok(worth.call() <= h.rate() * Data.SHIPS.heap * 1.01, "however long nobody came, no more than %d minutes of it at once" % Data.SHIPS.heap); ok(Data.ashore(9, 0) > Data.ashore(5, 0) * 3.0 and Data.ashore(5, 1) > Data.ashore(5, 0), "more with every rank, and for a crew")
	h.yard = {plate = 50, glass = 20}; h.lying = {}; s.storage.plate = 30; ok(s.economy.stock("plate") == 80 and s.economy.can_afford({plate = 80}) and not s.economy.can_afford({plate = 81}), "it counts for whatever is built"); s.economy.pay({plate = 60}); ok(h.yard == {glass = 20} and s.storage.plate == 20, "and goes first: %s %d" % [h.yard, s.storage.plate])
	h.yard.steel = 10; var had: int = s.storage.steel; s.players[1].pos = s.terrain.at(s.fac.of("harbour")[0].center()); s.request(1, "ship_send", ["f".repeat(32), {steel = had + 1}, {}]); ok(h.say.is_empty(), "it does not go on to others"); s.techs.erase("steelwork"); h.lying = {steel = 5}; h.yard = {}; for i in 60: h.second()
	ok(h.lying == {steel = 5} and h.yard.is_empty(), "what nobody here knows yet waits at the quay"); s.techs.steelwork = true; h.second(); ok(h.yard == {steel = 5}, "until they do"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.harbour.yard == {steel = 5}, "kept in the save")
	var world := Sim.new(6); world.parts.harbour.follow(h); ok(world.parts.harbour.before == h.mark and world.parts.harbour.yard.is_empty(), "over the flood come the friends, not the goods")
## Its front stands before open water, in every garden there is a place for one, and it does not turn away from it.
func test_harbour_place() -> void:
	for sd in [1, 2, 3, 5, 8]:
		var s := Sim.new(sd); s.old_hub(); s.raid_t = 1e9; s.join(1, "A"); s.techs.ships = true; var at := Vector2i.MAX; var rot := 0
		for i in range(200, 20000):
			var t := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 0.9); for r in 4: if at == Vector2i.MAX and s.fac.can_place("harbour", t, r) == "": at = t; rot = r
			if at != Vector2i.MAX: break
		ok(at != Vector2i.MAX, "seed %d: %d m from home" % [sd, Vector2(at).length() * Data.TILE]); if at == Vector2i.MAX: continue
		var c := Factory.berth(at, rot, 4); ok(s.terrain.wet(c.x, c.y) and s.terrain.height((at.x + 2) * Data.TILE, (at.y + 2) * Data.TILE) > s.terrain.level, "the ship is afloat and the house is not"); ok(s.fac.can_place("harbour", at, rot + 2) == "Its front needs open water", "not with its back to it")
		var b := s.fac.add("harbour", at, rot); s.players[1].pos = s.terrain.at(b.center()); s.request(1, "rotate", [b.id]); ok(b.rot == rot, "it stays as it is"); s.construction.recount(); ok(s.parts.harbour.stands(), "it stands")
	ok(Sim.new(5).fac.can_place("harbour", Vector2i(8, 8), 0) != "", "not on dry land")
## The goods that raise are made in the craftsmen's hall, one out of the other, and the market does not sell them.
func test_goods() -> void:
	var s := sim(); s.raid_t = 1e9; var x := 14
	for k in ["brass", "goldwork", "cunning"]:
		var b := s.fac.add("assembler", Vector2i(x, 14), 0); x += 8; s.fac.set_recipe(b, k); b.inv = Data.RECIPES[k].input.duplicate(); run(s, Data.RECIPES[k].time + 3.0); ok(s.fac.made.get(k, 0) == 1 and not k in Data.BUYABLE and Data.RECIPES[k].machine == "assembler", "%s is made" % k)
	for r in range(1, Data.PROPHECIES.size()):
		for k in Data.PROPHECIES[r].get("offer", {}): ok(not Data.RECIPES[k].has("tech") or Data.TECHS[Data.RECIPES[k].tech].level < r, "rank %d asks for %s before it can be made" % [r, k])

## A sample lifts a price that has fallen, never above the most, and less the more people are here.
func test_caravan_price() -> void:
	var C := Data.CARAVAN; ok(is_equal_approx(Caravan.lifted(4.0, 10.0, 1.0, 1), 4.0 * exp(C.lift)) and Caravan.lifted(9.0, 10.0, 1.0, 1) == 10.0 * C.high, "from 40 %% to %.1f, and no higher than the most" % Caravan.lifted(4.0, 10.0, 1.0, 1))
	ok(Caravan.lifted(13.0, 10.0, 1.0, 1) == 13.0 and Caravan.lifted(1.0, 10.0, 1.0, 0) == Caravan.lifted(1.0, 10.0, 1.0, 1), "nothing is made cheaper"); var was := INF
	for q in [[1.0, 1], [2.0, 2], [2.0, 4], [2.0, 8]]: var x := Caravan.lifted(1.0, 10.0, q[0], q[1]); ok(x < was and x > 1.0, "%s: %.2f" % [q, x]); was = x
	var worth := func(k): return Data.ITEMS[k].value
	var low := func(k): return Data.ITEMS[k].value * (0.4 if k == "canned" else 1.0)
	ok(Caravan.pick({raw_spice = 60, canned = 20}, "", worth, low, 1.0, 1) == "canned" and Caravan.pick({raw_spice = 60, canned = 20}, "canned", worth, low, 1.0, 1) == "raw_spice", "what gains most, but not what they had last")
	ok(Caravan.pick({canned = C.sample - 1, nonsense = 99}, "", worth, low, 1.0, 1) == "" and Caravan.pick({plate = 50}, "", worth, func(k): return Data.ITEMS[k].value * C.high, 1.0, 1) == "", "nothing that is too little, unknown or as dear as can be")
## Whoever stands among them gives twenty of one thing. The price rises, falls again by itself and by selling, and they are gone to another place.
## Flat rock that nobody holds is rare: they look on, one lot a second.
func camped(c: Caravan) -> void:
	for i in 300: if not c.at.is_finite(): c.second()
func test_caravan() -> void:
	var C := Data.CARAVAN; var s := sim(); s.raid_t = 1e9; var heard := []; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	s.join(1, "A"); var c: Caravan = s.parts.caravan; var p: Sim.P = s.players[1]; s.level = C.level - 1; c.second(); ok(not c.at.is_finite() and c.state().is_empty() and c.keep().is_empty(), "nobody before their rank")
	s.level = C.level; camped(c); ok(c.at.is_finite() and s.fac.kept(c.at) and heard.size() == 1, "they come, and it is said once: %s" % [heard]); ok(s.fac._barred(c.at) == "The merchants are camped here", "nobody builds in their camp")
	var give := func(k: Variant) -> bool: var was := c.camps; s.request(1, "sample", [k]); camped(c); return c.camps > was
	s.market.sell("canned", 1000); var low := s.market.price("canned"); p.pack = {canned = 45, plate = 19, raw_spice = 20}; p.pos = s.terrain.at(c.at + Vector2(C.reach + 5.0, 0)); ok(not give.call("canned"), "not from afar"); p.pos = s.terrain.at(c.at)
	for k in ["plate", "nonsense", 7, null, ["canned"], {}]: ok(not give.call(k), "nothing for %s" % [k])
	s.request(1, "sample", []); p.dead = 5.0; ok(not give.call("canned"), "nor of the dead"); p.dead = 0.0; p.on = 3; ok(not give.call("canned"), "nor from a seat"); p.on = 0; ok(p.pack == {canned = 45, plate = 19, raw_spice = 20} and is_equal_approx(s.market.price("canned"), low), "all of that cost nothing")
	var at := c.at; var told := []; s.add_part("ear", Ear.new(told)); ok(give.call("canned") and p.pack.canned == 45 - C.sample, "a sample out of the pack"); ok(is_equal_approx(s.market.price("canned"), Caravan.lifted(low, s.market.value("canned"), 1.0, 1)), "%.2f, then %.2f" % [low, s.market.price("canned")]); ok(["sample", "A", ["canned"]] in told, "it is told: %s" % [told])
	ok(c.at.distance_to(at) >= C.apart and not s.fac.kept(at) and s.fac.kept(c.at) and c.state() == {at = c.at, last = "canned"}, "they have moved %.0f m" % c.at.distance_to(at)); p.pos = s.terrain.at(c.at); ok(not give.call("canned"), "not the same twice"); ok(give.call("raw_spice") and not p.pack.has("raw_spice"), "but another thing, the last of it")
	var top := s.market.price("raw_spice"); ok(is_equal_approx(top, s.market.value("raw_spice") * C.high) and s.glut.raw_spice < 0.0 and is_equal_approx(s.views.slow_state().price.raw_spice, snappedf(top, 0.001)), "above what it is worth, and everybody hears of it")
	c.last = ""; p.pack = {raw_spice = 50}; p.pos = s.terrain.at(c.at); ok(not give.call("raw_spice") and p.pack.raw_spice == 50, "it cannot sell for more, so they take none")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(is_equal_approx(t.market.price("raw_spice"), top), "a high price is kept"); s._second(); ok(s.market.price("raw_spice") < top and s.market.price("raw_spice") > s.market.value("raw_spice") * 1.2, "and fades slowly")
	var gain := s.market.sell("raw_spice", 100); ok(gain > 100.0 * s.market.value("raw_spice") and s.market.price("raw_spice") < top, "selling brings more, and brings it down")
	s.glut = {raw_spice = -0.6, canned = -0.4}; s._second(); ok(s.glut.has("raw_spice") and not s.glut.has("canned"), "until all is as it was")
## On solid, level ground, neither at the door nor at the end of the world, and in the same place when the world is opened again.
func test_caravan_camp() -> void:
	var C := Data.CARAVAN; var worst := 0
	for sd in [1, 3, 5, 42]:
		var s := Sim.new(sd); s.old_hub(); s.raid_t = 1e9; s.join(1, "A"); s.level = 5; var c: Caravan = s.parts.caravan; camped(c); var had := Vector2.INF
		for i in 12:
			var ter := s.terrain; ok(c.at.is_finite(), "world %d, camp %d" % [sd, i]); if not c.at.is_finite(): break
			var d := c.at.distance_to(s.home()); ok(d >= C.near and d <= C.far and (not had.is_finite() or had.distance_to(c.at) >= C.apart), "%.0f m out" % d); ok(range(8).all(func(k): var q: Vector2 = c.at + Vector2.from_angle(k * TAU / 8.0) * 5.0; return ter.is_rock(q.x, q.y) and not ter.wet(q.x, q.y) and absf(ter.height(q.x, q.y) - ter.height(c.at.x, c.at.y)) <= C.flat), "level and dry")
			had = c.at; var t0 := Time.get_ticks_usec(); c.move_on(); worst = maxi(worst, Time.get_ticks_usec() - t0); camped(c)
		var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.caravan.at == c.at and t.fac.kept(c.at) and t.parts.caravan.camps == c.camps, "kept in the save"); ok(t.parts.caravan.state() == c.state(), "and told alike")
		for bad in [{}, {at = 3, last = 4, camps = "x"}, {at = Vector2(NAN, 0), last = "nonsense", camps = 2}, {at = Vector2(1e9, 0), camps = 1}, {at = Vector2(300, 0), camps = -1}]: var n_: int = s.fac.keep_out.size(); c.take(bad); ok(not c.at.is_finite() and c.last == "" and s.fac.keep_out.size() <= n_, "%s is no camp" % [bad])
		c.second(); s.parts.flood.phase = 1; c.second(); ok(not c.at.is_finite(), "gone when the world ends")
	print("  caravan: the longest look took %.1f ms" % (worst / 1000.0))
## A crew that a dream could come to: of the rank, with goods, and the rest of the world quiet.
func dreamers(names: Array) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.level = Data.YEARS.level; for i in names.size(): s.join(i + 1, names[i])
	s.fac.load_made({plate = 500, gear = 500, refined = 500, wire = 500, raw_spice = 500, residue = 500})
	return s
func seconds(y: Years, count: float) -> void: for i in ceili(count): y.second()
## Told to whoever wakes, then too much of two goods, then too little, then nothing for a long time.
func test_years() -> void:
	var C := Data.YEARS; var s := dreamers(["A", "B"]); var y: Years = s.parts.years; var heard := []; var got := []; s.emit = func(m, d, to = 0): if m == "toast": heard.append([d[0], to]) elif m == "dream": got.append([d, to])
	var told := []; s.add_part("ear", Ear.new(told)); s.level = C.level - 1; seconds(y, 5); ok(y.keep().is_empty() and y.state().is_empty(), "nothing below the rank"); s.level = C.level; y.woke(s.players[1]); seconds(y, C.wake + 2); ok(got.is_empty() and y.wait > C.first.x - 60.0 and y.wait <= C.first.y, "not at once: %.0f s" % y.wait)
	y.wait = 0.0; seconds(y, 60); ok(y.phase == "" and y.state() == {sleep = true}, "nobody wakes, nobody dreams, but a bed would do"); var bed := s.fac.add("bed", Vector2i(30, 30), 0); s.request(1, "bed", [bed.id]); seconds(y, 1); ok(got.size() == 1 and got[0][1] == 1 and y.who == "A" and y.phase == "told", "A lay down and dreamed: %s" % [got])
	ok(y.goods.size() == C.goods and y.goods.all(func(good): return good in ["plate", "gear", "refined", "wire"]) and y.goods[0] != y.goods[1], "of what they made, no manna from the ground: %s" % [y.goods]); ok(heard.any(func(q): return q[0].begins_with("A dreamed") and q[1] == 2) and not heard.any(func(q): return q[0].begins_with("A dreamed") and q[1] != 2), "B hears of it"); ok(["dreamed", "A", []] in told, "and the chronicle")
	var k: String = y.goods[0]; var other: String = ["plate", "gear", "refined", "wire"].filter(func(q): return not q in y.goods)[0]; var worth := s.market.value(k); ok(s.market.price(k) == worth and not s.views.slow_state().price.has(k), "no price has moved yet")
	heard.clear(); seconds(y, C.soon); ok(y.phase == "fat" and is_equal_approx(s.market.price(k), worth * C.fat) and s.market.price(other) == s.market.value(other) and is_equal_approx(s.views.slow_state().price[k], snappedf(worth * C.fat, 0.001)), "too much of it: %.2f" % s.market.price(k)); ok(heard.size() == 1 and not heard[0][0].to_lower().contains(Data.ITEMS[k].name.to_lower()), "but not a word of which: %s" % [heard])
	var was := s.credits; var gain := s.market.sell(k, 10); ok(is_equal_approx(s.credits - was, gain) and gain < 10.0 * worth * C.fat and gain > 9.0 * worth * C.fat, "sold for less"); s.glut.clear()
	# merchants cannot lift it for the famine
	var c: Caravan = s.parts.caravan; c.second(); c.last = ""; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(c.at); p.pack = {k: 20}; s.request(1, "sample", [k]); ok(p.pack.is_empty() and is_equal_approx(s.market.price(k), minf(worth * C.fat * Data.CARAVAN.high, Caravan.lifted(worth * C.fat, worth, s.cost_mul(), 2))), "merchants lift it to %.2f" % s.market.price(k)); s.glut.clear()
	heard.clear(); seconds(y, C.seven); ok(y.phase == "lean" and is_equal_approx(s.market.price(k), worth * C.lean), "too little of it: %.2f" % s.market.price(k)); ok(heard.size() == 1 and y.goods.all(func(q): return heard[0][0].contains(String(Data.ITEMS[q].name).to_lower())), "and which: %s" % [heard]); ok(["famine", "", y.goods] in told, "told"); ok(is_equal_approx(y.thin, Years.buys(2)) and y.thin < Years.buys(1) and is_equal_approx(s.market.depth(k), y.thin * float(Data.ITEMS[k].depth) * s.cost_mul()) and is_equal_approx(y.state().thin, y.thin), "they can pay for %.0f %% of the usual" % (y.thin * 100.0))
	c.last = ""; p.pos = s.terrain.at(c.at); p.pack = {k: 20}; s.request(1, "sample", [k]); ok(p.pack == {k: 20} and is_equal_approx(s.market.price(k), worth * C.lean), "nor above the famine"); s.market.sell(k, int(s.market.depth(k))); ok(is_equal_approx(s.market.price(k), worth * C.lean * exp(-1.0)) or absf(s.market.price(k) - worth * C.lean * exp(-1.0)) < 0.1, "it falls as ever"); s.glut.clear()
	seconds(y, C.seven); ok(y.phase == "" and s.market.price(k) == worth and y.wait > C.rest.x - 2.0 and y.wait <= C.rest.y and y.state().is_empty(), "over, for %.0f s" % y.wait)
	var had := y.goods.duplicate(); y.wait = 0.0; y.woke(s.players[2]); seconds(y, C.wake); ok(y.who == "B" and not y.goods.any(func(q): return q in had), "the next one is about others: %s, then %s" % [had, y.goods])
## Who wakes and who does not, days of rest, the flood, saves and other hosts.
func test_years_waking() -> void:
	var C := Data.YEARS; var s := dreamers(["A", "B"]); var y: Years = s.parts.years; seconds(y, 1); y._woke.clear(); y.wait = 0.0; s.join(3, "C"); ok(y._woke.keys() == [3], "who comes in wakes"); y.left(s.players[3]); ok(y._woke.is_empty(), "who leaves does not")
	var p: Sim.P = s.players[1]; p.dead = 0.05; s.bodies.tick(0.1); ok(p.dead == 0.0 and y._woke.has(1), "risen in bed"); y._woke.clear(); s.parts.lazarus.risen(p, 2, 2); ok(y._woke.is_empty(), "raised by a friend is another thing")
	y.joined(p); ok(y.luggage(p) == {up = true}, "awake"); y.unpack(p, {up = 3}); ok(y._woke.has(1), "nonsense"); y.unpack(p, y.luggage(p)); ok(y._woke.is_empty(), "another host is no morning"); y.woke(p); p.dead = 5.0; seconds(y, 1); ok(y._woke.is_empty() and y.phase == "", "the fallen dream nothing"); p.dead = 0.0
	s.fac.load_made({plate = 500, wire = C.made - 1}); y.woke(p); seconds(y, C.wake + 1); ok(y.phase == "" and y.state().is_empty(), "one good is not enough"); s.fac.load_made({plate = 500, wire = C.made}); y.slept(p); seconds(y, 1); ok(y.phase == "told", "now it is")
	s.parts.sabbath.begin(); var left := y.time_left; seconds(y, 50); ok(y.time_left == left, "the day of rest"); s.parts.sabbath.finish(false); seconds(y, 10); ok(is_equal_approx(y.time_left, left - 10.0), "and on")
	seconds(y, y.time_left); s.join(4, "D"); var hi: Dictionary = s.views.welcome(4).parts.years; ok(hi == y.state() and hi.phase == "fat" and hi.signs.size() == C.goods, "who joins knows: %s" % hi); var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var t := Sim.from_save(d); ok(t.parts.years.state() == y.state() and t.parts.years.keep() == y.keep() and is_equal_approx(t.market.price("wire"), s.market.price("wire")), "a save goes on where it was")
	var good := y.keep(); var z: Years = t.parts.years
	for bad in [{}, {phase = "x"}, {phase = 3, goods = 4}, {goods = ["plate"]}, {goods = ["plate", "plate"]}, {goods = ["plate", "ore_fe"]}, {goods = ["nonsense", 3]}, {signs = [0, 99]}, {signs = [0, -1]}, {signs = ["a", 0]}, {signs = 3}]:
		z.take(good.merged(bad, true) if bad else {}); ok(z.phase == "" and not z.state().has("phase") and t.market.price("plate") == t.market.value("plate"), "%s is no dream" % [bad])
	for count in [NAN, INF, "x", 1e12]: z.take(good.merged({left = count, wait = count, dreams = count, who = count}, true)); ok(z.phase == "fat" and z.time_left <= C.seven and z.time_left >= 0.0 and z.wait <= C.rest.y and z.dreams == 0, "left %s" % count)
	s.parts.flood.phase = 1; y.second(); ok(y.phase == "" and s.market.price("wire") == s.market.value("wire") and y.keep().is_empty(), "the flood ends them")
	var g := dreamers(["A"]); ok(g.parts.years._dice().randi() == g.parts.years._dice().randi(), "no luck in it")
## What was sold before the famine begins or ends weighs on the price as before, and a strange number does no harm.
func test_years_depth() -> void:
	var C := Data.YEARS; var s := dreamers(["A"]); var y: Years = s.parts.years; y.dream(s.players[1]); y.next_phase(); var k: String = y.goods[0]; s.market.sell(k, int(s.market.depth(k))); var part := s.market.price(k) / s.market.season(k)
	y.next_phase(); ok(y.phase == "lean" and is_equal_approx(s.market.price(k) / s.market.season(k), part), "into the famine"); var d := s.market.depth(k); s.join(2, "B"); ok(s.market.depth(k) == d, "who comes meanwhile changes nothing"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(is_equal_approx(t.market.price(k), s.market.price(k)) and is_equal_approx(t.market.depth(k), d), "nor does a save")
	y.next_phase(); ok(y.phase == "" and is_equal_approx(s.market.price(k), part) and y.thin == 1.0, "and out of it"); for count in [NAN, 0, -1.0, 9.0, "x"]: t.parts.years.take(t.parts.years.keep().merged({thin = count}, true)); ok(t.parts.years.thin > 0.0 and t.parts.years.thin <= C.thin, "thin %s" % count)
func test_years_words() -> void:
	for k in Verses.DREAMS: ok(Data.ITEMS.has(k) and Verses.DREAMS[k].size() >= 2, k)
	for k in ["raw_spice", "ore_fe", "ore_cu", "sand", "water", "residue"]: ok(not Verses.DREAMS.has(k), "nobody dreams of " + k)
	for k: String in Verses.DREAMS: for t: String in Verses.DREAMS[k]: ok(t.begins_with("seven ") and not t.contains(String(Data.ITEMS[k].name).to_lower()) and t.length() < 70, "%s: %s" % [k, t])
	var x := Verses.dream(["gear", "elixir"], [0, 1]); ok(x.contains(Verses.DREAMS.gear[0]) and x.contains(Verses.DREAMS.elixir[1]) and x.length() < 260, x); ok(not Verses.dream(["nonsense"], [7]).is_empty() and not Verses.dream([], []).is_empty(), "nonsense breaks nothing")

## Only parts that have an answer are asked. Whoever comes or goes is seen at once, also one that a test takes out by hand, or puts in the place of another.
class Loud extends Ear:
	func _init() -> void: super([])
	func mod(key: String) -> float: return 3.0 if key == "sun" else 1.0
func test_having() -> void:
	var s := sim(); var all: Array = s.parts.values()
	for what: StringName in [&"mod", &"tick", &"second", &"heard", &"noises", &"state", &"safe", &"spare", &"pack_room"]:
		var list := s.having(what); ok(list == all.filter(func(q): return q in list) and list.size() < all.size(), "%s: %d of %d, in their order" % [what, list.size(), all.size()])
		for q: Part in all: if not q in list: ok(not RegEx.create_from_string("(?m)^func %s\\(" % what).search((q.get_script() as Script).source_code), "%s has a %s of its own" % [q.id, what])
	ok(not s.parts.land in s.having(&"mod") and s.parts.land in s.having(&"tick"), "the land ticks and has no mod")
	var was := s.mod("sun"); var l := Loud.new(); s.add_part("loud", l); ok(l in s.having(&"mod") and l in s.having(&"heard") and not l in s.having(&"tick") and is_equal_approx(s.mod("sun"), was * 3.0), "a new one, and what it has from the one it is made of")
	s.add_part("loud", Ear.new([])); ok(not s.having(&"mod").any(func(q): return q.id == "loud"), "another in its place"); s.add_part("loud", l); s.parts.erase("loud"); s.mods_changed(); ok(not l in s.having(&"mod") and s.mod("sun") == was, "and gone")
func test_goal() -> void:
	var s := base_sim(); s.join(2, "Bo"); var heard := []; s.emit = func(m, row, _to = 0): if m == "toast": heard.append(row[0])
	s.request(1, "goal", ["tech", "refining", true]); ok(s.views.slow_state().goals == [["tech", "refining", "Ada"]], "everybody sees it and who set it"); s.request(2, "goal", ["tech", "orbital", true]); s.request(2, "goal", ["tech", "orbital", true]); ok(s.goals.size() == 2 and s.goals[1] == ["tech", "orbital", "Bo"], "another one waits behind it, once")
	for a in [["tech", "nonsense", true], ["build", "hub", true], ["build", "belt1", true], ["buy", "plate", true], ["x", "y", true], [1, 2, 3], ["tech"], []]: s.request(2, "goal", a)
	ok(s.goals.size() == 2, "only what exists: %s" % [s.goals]); s.request(1, "goal", ["build", "study", true]); s.request(1, "goal", ["buy", "harvester", true]); s.request(1, "goal_first", ["build", "study"]); ok(s.goals.map(func(g): return g[1]) == ["study", "refining", "orbital", "harvester"], "to the front: %s" % [s.goals])
	var t := reopened(s); ok(t.goals == s.goals, "saved"); s.request(1, "goal", ["tech", "orbital", false]); s.request(1, "goal", ["tech", "orbital", false]); ok(s.goals.size() == 3, "dropped")
	s.request(1, "build", ["study", Vector2i(4, -1), 1]); ok(s.goals[0][1] == "refining", "built, and the next one moves up"); s.players[1].pos = s.terrain.at(Vector2(10, 6)); s.request(1, "research", ["refining"]); ok(s.techs.has("refining") and s.goals.size() == 1, "learned"); s.request(1, "goal", ["tech", "refining", true]); ok(s.goals.size() == 1, "nothing known is a goal"); ok(old_world().goals.is_empty(), "old worlds have none")
	s.goals = []; for k in Data.TECHS: s.request(1, "goal", ["tech", k, true])
	ok(s.goals.size() == Data.GOALS and heard[-1].contains("already"), "no more than %d: %d, %s" % [Data.GOALS, s.goals.size(), heard[-1]])
	var d := s.to_save(); d.erase("goals"); d.pin = ["orbital", "Bo"]; ok(Sim.from_save(d).goals == [["tech", "orbital", "Bo"]], "the one goal of an older save"); d.goals = [["tech", "gone", "Bo"], 5, ["build", "smelter", "Bo"], ["build", "smelter"]]; d.hoard = {plate = 5, gone = 7, gear = "x", wire = -3}; var o := Sim.from_save(d); ok(o.goals == [["build", "smelter", "Bo"]] and o.hoard == {plate = 5}, "strange ones are left out: %s %s" % [o.goals, o.hoard])
## "All" in the market leaves what somebody set and what the goals take.
func test_hoard() -> void:
	var s := base_sim(); if not s.fac.trading(): s.fac.add("mast", Vector2i(30, 30), 0)
	s.storage = {plate = 500, wire = 90}; s.request(1, "hoard", ["plate", 120]); s.request(1, "hoard", ["nonsense", 5]); s.request(1, "hoard", ["wire", "x"]); s.request(1, "hoard", ["wire", -9]); ok(s.hoard == {plate = 120}, "set: %s" % s.hoard); ok(reopened(s).hoard == {plate = 120} and s.views.slow_state().hoard == {plate = 120}, "saved and told")
	s.request(1, "goal", ["build", "smelter", true]); var need: int = s.economy.cost_of("smelter").plate; ok(need > 0 and s.market.kept_back("plate") == 120 + need, "and the goal: %d" % s.market.kept_back("plate"))
	s.request(1, "sell", ["plate", 999999, true]); ok(s.storage.plate == 120 + need, "All stops there"); var had := s.credits; s.request(1, "sell", ["plate", 999999, true]); ok(s.storage.plate == 120 + need and s.credits == had, "nothing more to spare"); s.request(1, "sell", ["plate", 50]); ok(s.storage.plate == 70 + need, "a number sells what it says")
	s.request(1, "sell", ["wire", 999999, true]); ok(s.storage.wire == s.market.kept_back("wire"), "others as before"); s.request(1, "hoard", ["plate", 0]); ok(s.hoard.is_empty(), "none is nothing to remember")
func test_contract_parts() -> void:
	var s := base_sim(); s.contract_t = 1e9; s.storage = {plate = 30}; s.credits = 0.0; s.contracts = [{house = 1, item = "plate", n = 50, pay = 400.0, left = 600.0, on = false}]; s.request(1, "deliver", [0, "plate", 1]); ok(s.storage.plate == 30, "not before it is accepted"); s.request(1, "accept", [0]); s.request(1, "deliver", [0, "plate", 2]); ok(s.storage.plate == 30, "not to another house")
	s.request(1, "deliver", [0, "plate", 1]); ok(s.storage.plate == 0 and s.contracts[0].got == 30 and s.credits == 0.0 and s.rep[1] == 0.0, "a part, and no pay yet"); s = reopened(s); s.join(1, "Ada"); ok(s.contracts[0].got == 30, "saved")
	s.request(1, "deliver", [0, "plate", 1]); ok(s.contracts[0].got == 30, "nothing to give"); s.storage.plate = 100; s.request(1, "deliver", [0, "plate", 1]); ok(s.storage.plate == 80 and s.contracts.is_empty() and s.credits == 400.0 and s.rep[1] == 10.0, "the rest, and paid once")
	s.contracts = [{house = 1, item = "wire", n = 50, pay = 400.0, left = 0.5, on = true, got = 20}]; s.storage.wire = 0; s.deals.second(); ok(s.contracts.is_empty() and s.storage.wire == 20 and s.credits == 400.0 and s.rep[1] == 2.0, "too late: the goods come back, the house is offended")
	s.storage.wire = int(s.cap) - 5; s.contracts = [{house = 1, item = "wire", n = 50, pay = 400.0, left = 0.5, on = true, got = 20}]; s.deals.second(); ok(s.storage.wire == int(s.cap) + 15, "all of them, also into full stores: %d of %d" % [s.storage.wire, s.cap])
## An accepted contract is spoken of once, when its clock crosses the last 5 minutes: not an offer, not on the day of rest, not again after loading.
func test_contract_warn() -> void:
	var s := base_sim(); s.contract_t = 1e9; s.storage = {plate = 10}; var heard := []; var hear := func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	var at := func(world: Sim, on: bool, left: float) -> void: world.contracts = [{house = 1, item = "plate", n = 50, pay = 400.0, left = left, on = on, got = 10}]; heard.clear()
	s.emit = hear; at.call(s, true, Data.CONTRACT_WARN + 2.0); s.deals.second(); ok(heard.is_empty(), "not yet: %s" % [heard])
	s.deals.second(); ok(heard == ["5 minutes left: %s still wants 40 iron plate" % Data.HOUSES[1].name], "told: %s" % [heard]); s.deals.second(); ok(heard.size() == 1, "once")
	s = reopened(s); s.emit = hear; heard.clear(); s.contract_t = 1e9; s.deals.second(); ok(heard.is_empty(), "not again after loading: %s" % [heard])
	s.storage.plate = 40; at.call(s, true, Data.CONTRACT_WARN + 0.5); s.deals.second(); ok(heard == ["5 minutes left: deliver your iron plate to %s" % Data.HOUSES[1].name], "all is there: %s" % [heard])
	at.call(s, false, Data.CONTRACT_WARN + 0.5); s.deals.second(); ok(heard.is_empty(), "an offer nobody took")
	at.call(s, true, Data.CONTRACT_WARN + 0.5); s.parts.sabbath.begin(); s.mods_changed(); s.deals.second(); ok(heard.is_empty() and s.contracts[0].left == Data.CONTRACT_WARN + 0.5, "time stands still on the day of rest: %s" % [heard])
## Any number may be typed for what a port leaves.
func test_port_any() -> void:
	var s := base_sim(); var b := s.fac.add("port", Vector2i(30, 30), 0); s.request(1, "recipe", [b.id, "345"]); ok(Factory.keeps(b) == 345 and Factory.keeps(reopened(s).fac.all[b.id]) == 345, "345, saved too")
	for x in ["-1", "+5", "007", "1e3", "", "abc", "100000", "99999999999999999999", 60]: s.request(1, "recipe", [b.id, x]); ok(Factory.keeps(b) == 345, "not %s" % x)
	s.request(1, "filter", [b.id, "gear"]); ok(Factory.keeps(b) == 345, "another good leaves it"); s.request(1, "recipe", [b.id, "99999"]); ok(Factory.keeps(b) == 99999, "the most")
	ok(Pattern.sound({name = "x", size = Vector2i(4, 4), rows = [["port", 0, 0, 0, "345", "plate"]]})[0].rows[0][4] == "345" and Pattern.sound({name = "x", size = Vector2i(4, 4), rows = [["port", 0, 0, 0, "0345", "plate"]]})[0].rows[0][4] == "", "a tablet knows them")
	@warning_ignore("integer_division")
	var rows := []; for i in 400: rows.append(["port", i % 32, i / 32, 0, str(i + 100), "plate"])
	var back := Pattern.from_text(Pattern.to_text({name = "Many", size = Vector2i(32, 32), rows = rows})); ok(back[0] and back[0].rows.size() == 400 and back[1] == 0 and back[0].rows[0][4] == "100" and back[0].rows[399][4] == "", "hundreds of numbers do not break one")

## Accept and Deliver mean the contract on the button, whatever has become of the list on the way to the host.
func test_contract_meant() -> void:
	var s := sim(); s.raid_t = 1e9; s.contract_t = 1e9; s.join(1, "A"); s.join(2, "B"); var c := func(item: String, count: int, on: bool) -> Dictionary: return {house = 0, item = item, n = count, pay = 5.0, left = 500.0, on = on}
	s.contracts = [c.call("plate", 5, true), c.call("gear", 7, true)]; for p in [1, 2]: s.request(p, "deliver", [0, "plate", 0])
	ok(s.contracts.size() == 1 and s.contracts[0].item == "gear" and s.storage.gear == 1000 and s.storage.plate == 995, "both pressed it, and only that one is filled: %s" % [s.contracts])
	s.contracts = [c.call("gear", 7, false)]; s.request(1, "accept", [0, "plate", 0]); ok(not s.contracts[0].on, "nor is another accepted"); s.request(1, "accept", [1, "gear", 0]); ok(s.contracts[0].on, "it moved up: still the one"); s.request(1, "deliver", [0]); ok(s.contracts.is_empty(), "without a name, as older games ask")
