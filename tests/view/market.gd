extends "res://tests/view_spec.gd"
## The market, merchants, goals, contracts and what is gathered to sell.

## What you ask for shows at once. The host's word takes its place, or takes it back.
func test_guess() -> void:
	var w := world(true); await frames(2); var g := w.guess; var at := Vector2i(40, 40); var sim: Sim = Net.sim; Net.sim = null   # as a guest
	var had := w.fac.all.size(); g._put(5, "wall", at, 0); ok(w.fac.all.size() == had + 1, "it stands at once"); var temp: int = w.fac.all.keys().max(); ok(temp >= Guess.TEMP, "under a number of its own")
	w.on_message("badd", [4711, "wall", at, 0, 1.0, "", ""]); ok(w.fac.all.has(4711) and not w.fac.all.has(temp), "the host's takes its place"); ok(w.fac.all.size() == had + 1, "and there is one")
	g._put(9, "smelter", at + Vector2i(6, 6), 0); g.caught_up(8); ok(w.fac.all.size() == had + 2, "not answered yet"); for i in 3: g.caught_up(9 + i)
	ok(w.fac.all.size() == had + 1, "refused: gone again"); Net.sim = sim; leave(w)
## Under every covenant the market shows what the next one of it will bring, sold before or not.
func test_market_covenant() -> void:
	for id: String in ["", "swords", "giants"]:
		var w := world(true); var s: Sim = Net.sim; s.covenant = id; s.mods_changed(); w.covenant = id; s.fac.add("mast", Vector2i(60, 60), 0); w.st = s.views.slow_state(); w.hud.open("market"); await frames(40); ok(w.st.price.is_empty() and w.hud.win != null, "nothing was sold yet"); if w.hud.win == null: leave(w); continue
		var seen := 0; for l: Label in w.hud.win.find_children("*", "Label", true, false):
			var k: Variant = Data.ITEMS.find_key(Data.ITEMS.values().filter(func(d): return d.name == l.text).pop_back()); if k == null: continue
			seen += 1; var row := l.get_parent(); var said: Array = row.find_children("*", "Label", true, false).map(func(q): return q.text); ok("◎ %.2f" % s.market.price(k) in said, "%s, %s brings %.2f: %s" % [id, k, s.market.price(k), said]); for g: UI.Gauge in row.get_children().filter(func(q): return q is UI.Gauge): ok(is_equal_approx(g.value, 1.0), "%s: a full bar, %.2f" % [k, g.value])
		ok(seen > 10, "%d goods" % seen); w.covenant = ""; leave(w)
## A field and a table: how high the crops stand, what the use key says and does there, and a feast that shows and makes you quick.
func test_farm() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("farm"); var p := w.player; p.control = true; p.dead = false; var at := Vector2i(60, 60); var id := 1 << 20; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes())
	for q in [["field", at], ["hive", at + Vector2i(4, 0)], ["fold", at + Vector2i(7, 0)], ["table", at + Vector2i(0, 5)]]: id += 1; w.placed([id, q[0], q[1], 0, 9.0, "", ""], false)
	var b: Factory.B = w.fac.of("field")[0]; var hive: Factory.B = w.fac.of("hive")[0]; var fold: Factory.B = w.fac.of("fold")[0]; var table: Factory.B = w.fac.of("table")[0]; var pack := func(x: Dictionary) -> void: w.my_stat()[Rows.Crew.PACK] = x
	var row := func(built: Factory.B, high: int, ripe: int) -> PackedByteArray: var r := PackedByteArray(); r.resize(Farm.ROW); r.encode_u32(0, built.id); r[4] = high; r[5] = ripe; return r
	ok(b.data.full == f.SOWN and is_equal_approx(w.builds._state(b.id).r, f.SOWN), "sown and low"); f.swift(row.call(b, 255, 7)); for i in 90: f.step(0.02)
	ok(is_equal_approx(b.data.full, 1.0) and b.data.ripe == 7 and is_equal_approx(w.builds._state(b.id).r, 1.0), "it stands as high as the host says: %s" % b.data.full); f.swift(row.call(b, 250, 7)); ok(absf(b.data.full - 250.0 / 255.0) < 0.001, "small steps at once")
	f.swift(PackedByteArray([1, 2, 3])); f.swift(row.call(table, 9, 9)); ok(table.data.get("full", 0.0) == 0.0 and not table.data.has("ripe"), "nonsense is passed over")
	# what the key does there
	p.pos = w.terrain.at(b.center()); pack.call({}); var t: Dictionary = f.offer(b); ok(t.get("use", "") == "tend" and t.text == "Harvest 7 wheat", "ripe: %s" % t); p.pos = w.terrain.at(b.center() + Vector2(30, 0)); ok(f.offer(b).is_empty() and f.word(b) == "7 ripe", "from afar one only sees it: %s" % f.word(b)); p.pos = w.terrain.at(b.center())
	pack.call({plate = w.pack_max()}); ok(f.offer(b) == {text = "Wheat field   7 ripe, your pack is full"}, "no room: %s" % f.offer(b)); pack.call({plate = w.pack_max() - 3}); ok(f.offer(b).text == "Harvest 3 wheat", "room for three"); pack.call({plate = 5})
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null   # as a guest
	t = f.offer(b); t.b = b; ok(f.use(t) and w.my_stat()[Rows.Crew.PACK] == {plate = 5, wheat = 7}, "in the pack at once: %s" % w.my_stat()[Rows.Crew.PACK]); ok(f.offer(b).is_empty(), "once is enough"); f.swift(row.call(b, 255, 7)); ok(b.data.ripe == 0, "what the host said before counts no more")
	for i in 90: f.step(0.02)
	ok(is_equal_approx(b.data.full, f.SOWN), "cut: %s" % b.data.full); f.swift(row.call(b, 90, 0)); w.stuck = {b.id: Data.IDX.water}; ok(f.offer(b).get("text", "") == "Water", "dry: %s" % f.offer(b)); w.stuck = {}; w.builds.active = {b.id: true}; ok(f.offer(b).is_empty(), "it grows, there is nothing to do")
	p.pos = w.terrain.at(fold.center()); w.stuck = {fold.id: Data.IDX.wheat}; w.st.storage.wheat = 0; ok(f.offer(fold).get("text", "") == "Feed", "out of the pack"); pack.call({}); ok(f.offer(fold).is_empty(), "nothing to feed them"); w.st.storage.wheat = 9; ok(f.offer(fold).get("use", "") == "tend", "out of the stores"); w.stuck = {}
	ok(f.blossoms(hive) == 1 and f.word(hive) == "1 of 4 blossoms", "a hive says what it lacks: %s" % f.word(hive)); f.swift(row.call(hive, 80, 0)); ok(hive.data.full == 1.0 and f.hum(w.terrain.at(hive.center())).size() == 3, "bees about it"); w.gone(b.id, false); ok(f.word(hive) == "no blossoms within 20 m", "none left: %s" % f.word(hive)); f.swift(row.call(hive, 80, 0)); for i in 60: f.step(0.02)
	ok(hive.data.full == 0.0 and f.hum(w.terrain.at(hive.center())).is_empty(), "they stay at home")
	# a feast
	p.pos = w.terrain.at(table.center() + Vector2(0, 4)); w.st.storage.merge({bread = 1, wine = 5, honey = 5, fish = 0}, true); ok(f.offer(table) == {text = "Feast table   needs 2 bread"}, "too little: %s" % f.offer(table)); w.st.storage.bread = 5; t = f.offer(table); ok(t.get("use", "") == "feast" and t.text == "Eat" and t.cost == Data.FEAST.cost, "there is enough")
	t.b = table; f.use(t); ok(w.st.storage.bread == 3 and w.st.storage.wine == 4 and w.st.storage.honey == 4, "out of the stores at once: %s" % w.st.storage.bread); ok(f.offer(table) == {text = "You have already eaten here"}, "one meal each"); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	var me: String = w.my_stat()[Rows.Crew.NAME]; ok(f.pace() == 1.0 and f.might() == 1.0 and not f._gauge.visible, "not yet"); ok(f.on("feast", [me, table.id, 1]) and table.data.full == 1.0, "the table is laid"); f.state({fed = {me: 600.0, "B": 9.0}, tables = [table.id]}); f.step(0.5)
	ok(f._gauge.visible and w.hud.keep_vitals and f._left.text == "9:59" and f.pace() == Data.FEAST.pace and f.might() == Data.FEAST.might, "it does you good: %s" % f._left.text); f.state({fed = {me: 750.0}, tables = [table.id]}); f.step(0.0); ok(is_equal_approx(f._ring.value, 1.0), "more with a friend")
	w.feature("fruit").state({curses = {toil = 50.0}}); w.feature("fruit").step(0.1); f.state({}); f.step(0.1); ok(not f._gauge.visible and w.hud.keep_vitals and f.pace() == 1.0 and table.data.full == 0.0, "over, the curse stays"); w.feature("fruit").state({}); w.feature("fruit").step(0.1); f.step(0.1); ok(not w.hud.keep_vitals, "nothing left on the sill")
	f._t += 9.0; f.state({}); ok(f.offer(table).get("text", "") == "Eat", "and there may be another")
	# with the real rules
	var o: Factory.B = s.fac.add("vineyard", at + Vector2i(-6, 0), 0); w.placed([o.id, "vineyard", o.pos, 0, 9.0, "", ""], false); o.out = {grape = 9}; s.players[1].pos = w.terrain.at(o.center()); s.players[1].pack = {}; p.pos = s.players[1].pos; s.parts.farm._n = 0; f.swift(s.parts.farm.swift(s.players[1])); var v: Factory.B = w.fac.all[o.id]; pack.call({}); t = f.offer(v); t.b = v
	ok(t.get("text", "").begins_with("Harvest 9 grapes"), "what is ripe there: %s" % t); f.use(t); ok(s.players[1].pack == {grape = 9} and o.out.is_empty() and o.inv.get("water", 0) == 3 * Data.FARM.tend, "picked and watered: %s %s" % [s.players[1].pack, o.inv]); leave(w)
## Fishing: what the use key offers at the water, a net that takes who swims under it, a line that waits for a bite, and feet that frighten.
func test_fishing() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("fish"); var F := Data.FISH; var p := w.player; p.control = true; p.dead = false; s.techs.fishing = true; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes()); w.st.techs = s.techs.keys(); w.my_stat()[Rows.Crew.PACK] = {}; s.players[1].pack = {}
	var i := 0; for k in f.nat.len(): if f.nat.lies(k).y < 7.0: i = k; break
	var c: Vector2 = f.nat.at(i); var cell: int = f.nat.cell(i); var stand := func(far: float) -> void: p.pos = Vector3(c.x + far, f._sea + 0.5, c.y); p.vel = Vector3.ZERO; p.ground_speed = 0.0; p.swims = false; s.players[1].pos = p.pos; p.cam.global_position = p.pos + Vector3.UP * 1.5
	var look := func(at: Vector2) -> Dictionary: var o := Vector3(p.pos.x, f._sea + 2.0, p.pos.z); return f.aim(o, (Vector3(at.x, f._sea, at.y) - o).normalized())
	stand.call(4.0); f.step(0.3); ok(f.nat.count(i) == F.full, "a full shoal: %d" % f.nat.count(i)); var t: Dictionary = look.call(c); ok(t.get("use", "") == "fish_net" and t.has("late"), "a net from close by: %s" % t); stand.call(12.0); t = look.call(c); ok(t.get("use", "") == "fish_cast", "a line from further off: %s" % t); stand.call(40.0); ok(look.call(c).is_empty(), "too far")
	stand.call(4.0); w.st.techs = []; ok(look.call(c).is_empty(), "nobody knows how"); w.st.techs = s.techs.keys(); w.my_stat()[Rows.Crew.PACK] = {plate = w.pack_max()}; ok(look.call(c).text == "Your pack is full", "no room"); w.my_stat()[Rows.Crew.PACK] = {}
	# the net falls where one threw it, and takes who is under it then
	t = look.call(c); ok(f.use(t) and f._nets.size() == 1 and look.call(c).is_empty(), "it flies"); var count := 0; for k in 40: count = f.nat.under(i, c, F.wide) if f._nets and f._nets[0][3] < f.FLY else count; f.step(0.02)
	ok(count > 0 and s.players[1].pack.get("fish", 0) == mini(count, F.haul) and f.nat.away(i) and ceilf(f.low[cell]) == float(mini(count, F.haul)), "%d were under it, %s in the pack" % [count, s.players[1].pack]); ok(look.call(c).is_empty(), "the others have fled")
	for k in 100: f.step(0.1)
	ok(not f.nat.away(i) and f._nets.is_empty() and f._spare_fish.size() >= 9, "they are back, the net is put away")
	# a line
	stand.call(12.0); t = look.call(c); var had: int = s.players[1].pack.get("fish", 0); ok(f.use(t) and f.busy() and s.parts.fish.lines.has(1), "it is out"); f.step(1.0); ok(f._corks.multimesh.visible_instance_count == 1, "one sees the cork"); f._line.wait = 0.01; f.step(0.02); ok(f._line.bite > 0.0 and f.aim(Vector3.ZERO, Vector3.DOWN).text == "Pull it in", "a bite")
	ok(f.press() and s.players[1].pack.fish == had + 1 and f.busy(), "caught, and out again"); f._line.wait = 0.01; f.step(0.02); f.step(F.pull + 0.1); ok(f._line.bite <= 0.0 and f._line.wait > 1.0, "missed, the next one comes"); f.press(); ok(not f.busy() and not s.parts.fish.lines.has(1), "pulled for nothing, it is in"); f.use(look.call(c)); stand.call(60.0); f.step(0.1); ok(not f.busy(), "gone away from it")
	# feet
	stand.call(4.0); for k in 100: f.step(0.1)
	ok(not f.nat.away(i), "whoever stands frightens nobody"); p.ground_speed = 7.0; f.step(0.3); ok(f.nat.away(i), "whoever runs does"); f.on("fish", [2, cell, 2, c, false, 5.0]); ok(f.low[cell] == 5.0 and f._nets.size() == 1, "a friend throws"); f.state({lines = {1: [cell, c], 2: [cell, c]}}); ok(f.lines.keys() == [2], "your own line you know better"); leave(w)
## A boat: got into from the bank, rowed and never onto land, fished from without taking aim, seen under a friend, and left onto the bank.
func test_boat_view() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("boats"); var fish = w.feature("fish"); var B := Data.BOAT; var p := w.player; p.control = true; p.dead = false; s.techs.fishing = true; s.techs.boat = true; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes()); w.st.techs = s.techs.keys(); w.my_stat()[Rows.Crew.PACK] = {}; s.players[1].pack = {}
	var i := -1; for k in fish.nat.len(): if NativeFish.deep(fish.nat.cell(k)) and i < 0: i = k
	var c: Vector2 = fish.nat.at(i); var e := s.spawn("boat", c + Vector2(9, 0)); e.maxhp = B.hp; e.hp = B.hp; e.state = "idle"; e.y = s.terrain.level; p.pos = Vector3(e.pos.x + 3.0, e.y - 1.0, e.pos.y); s.players[1].pos = p.pos; await seconds(0.5)
	ok(w.ents.view.has(e.id) and w.ents.view[e.id].node.position.distance_to(Vector3(e.pos.x, e.y, e.pos.y)) < 0.3, "it floats"); p.aim.update(); ok(p.target.get("text", "") == "Row the boat", "offered, also to a swimmer: %s" % p.target); p.deeds.command("use"); await seconds(0.3); ok(p.vehicle == e.id and e.driver == 1 and f.aboard() and w.busy() == f and p.gamepad.pad_mode() == "row", "aboard")
	# the deep: a line without taking aim, no net
	p.vpos = c + Vector2(5, 0); w.ents.ride.take(p.vpos, 0.0, e.y); await seconds(0.2); f.step(0.02); ok(f._have.get("use", "") == "fish_cast" and "cast a line" in f.hint(), "a line at once: %s" % f.hint()); f.press(); ok(fish.drawn(), "it is out"); await seconds(0.2); ok(s.parts.fish.lines.has(1), "the host knows"); fish._line.t = 2.0; fish._line.wait = 0.01; fish.step(0.02); ok("pull it in" in f.hint(), "a bite"); f.press(); await frames(2)
	ok(s.players[1].pack == {deepfish = 1} and w.my_stat()[Rows.Crew.PACK].get("deepfish", 0) == 1, "a fish of the deep: %s" % s.players[1].pack); fish._take_in()
	# the great fish: it draws the boat, and gives in
	var g: int = fish.nat.len() - 1; var gc: Vector2 = fish.nat.at(g); s.players[1].pack = {}; p.vpos = gc + Vector2(12, 0); w.ents.ride.take(p.vpos, 0.0, e.y); await seconds(0.3); f.step(0.02); ok(f._have.get("i", -1) == g, "it is within reach: %s" % f._have)
	if f._have.get("i", -1) == g:
		f.press(); f.release(); fish._line.t = 2.0; fish._line.wait = 0.0; await frames(2); ok(fish.bites(), "it bites"); f.press(); ok(not fish.fights().is_empty(), "and is on"); f.release(); var was := p.vpos; await seconds(4.0)
		ok(p.vpos.distance_to(was) > 0.5 and ("let go" in f.hint() or "Hold" in f.hint()), "it draws the boat: %.1f m, %s" % [p.vpos.distance_to(was), f.hint()]); if fish.fights(): fish.fights().merge({force = 0.001, strain = 0.0, runs = false, left = 9.0}, true)
		f.press(); await seconds(0.3); f.release(); ok(s.players[1].pack == {greatfish = 1} and not fish.drawn(), "landed: %s" % s.players[1].pack)
	p.vpos = c + Vector2(5, 0); w.ents.ride.take(p.vpos, 0.0, e.y); await seconds(0.2)
	# rowing against every bank there is
	var off := -INF; for k in 1600: var r: PackedFloat32Array = f.row(1.0, 1.0 if k % 400 < 60 else 0.0, 0.05); p.vpos = Vector2(r[0], r[1]); p.vyaw = r[2]; p.vspd = r[3]; off = maxf(off, w.terrain.height(r[0], r[1]) - s.terrain.level); ok(r[4] == s.terrain.level or k, "on the water")
	ok(off < -B.draft * 0.5 and p.vpos.distance_to(c) > 12.0, "80 s of rowing, never on land: %.2f, %.0f m" % [off, p.vpos.distance_to(c)])
	# out again: onto the bank where there is one, else into the water
	w.ents.ride.take(p.vpos, p.vyaw, e.y); p.vspd = 0.0; var bank: Vector3 = f.ashore(p.vpos); p.deeds.command("use"); await seconds(0.3); ok(p.vehicle == 0 and e.driver == 0 and (not bank.is_finite() or p.p2().distance_to(Vector2(bank.x, bank.z)) < 1.5), "out: %s %s" % [bank, p.pos]); var o := Vector2.INF
	for k in fish.nat.len(): if fish.nat.lies(k).y < 6.0: o = fish.nat.at(k); break
	ok(f.ashore(o).is_finite() and not w.terrain.wet(f.ashore(o).x, f.ashore(o).z) and not f.ashore(c).is_finite(), "a bank is found"); leave(w)
## The camp of the merchants: what you are offered in each state, the 20 out of your pack at once, and the old camp, which stays until you are away from it.
func test_merchants() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var part = s.parts.caravan; var f = w.feature("caravan"); var till := func() -> void: for i in 300: if not part.at.is_finite(): part._look()   # one lot a second, flat rock that nobody holds is rare
	till.call()
	var p := w.player; p.control = true; p.dead = false; ok(part.at.is_finite(), "there is a camp"); var at: Vector2 = part.at; part.last = ""; f.state(part.state()); ok(f.stands == at and f._camp.visible, "and it stands there"); ok(f._camp.position.distance_to(w.terrain.at(at)) < 1.2, "on the ground")
	ok(w.statics.any(func(q): return q[0] == "merchants") and w.fac.kept(at), "rays see it, and nothing can be built on it")
	var front := func(q: Vector2, d: float) -> void: var o: Vector3 = f._camp.transform * Vector3(0, 0, -d); p.pos = w.terrain.at(Vector2(o.x, o.z)); ok(absf(p.p2().distance_to(q) - d) < 0.6, "before it")
	var look := func() -> Dictionary: var o := p.pos + Vector3.UP * 1.65; return f.aim(o, (f._camp.transform * Vector3(0, 1.1, 0) - o).normalized())
	var pack := func(x: Dictionary) -> void: w.my_stat()[Rows.Crew.PACK] = x; s.players[1].pack = x.duplicate()
	front.call(at, 4.0); s.players[1].pos = p.pos; pack.call({}); w.st.price = {}; ok(look.call() == {use = "", text = "Bring 20 of one thing"}, "nothing in the pack: %s" % look.call())
	pack.call({refined = 19}); ok(look.call().get("text", "") == "Bring 20 of one thing", "19 are too few")
	s.glut.refined = s.market.depth("refined"); w.st = s.views.slow_state(); pack.call({refined = 25, plate = 30}); var t: Dictionary = look.call(); var price_now := s.market.price("refined"); var to: float = Caravan.lifted(price_now, s.market.value("refined"), s.cost_mul(), 1)
	ok(t.get("use", "") == "sample" and t.get("item", "") == "refined" and t.text == "Give 20 refined manna  ◎ %.2f → %.2f" % [price_now, to] and to > price_now, "the one with the most to gain: %s" % t)
	ok(f.aim(p.pos + Vector3.UP * 1.65, Vector3.UP).is_empty(), "not while you look away"); f.last = "refined"; pack.call({refined = 25}); ok(look.call() == {use = "", text = "They have refined manna. Bring another thing"}, "the same again: %s" % look.call()); f.last = ""
	w.st.price.refined = s.market.value("refined") * Data.CARAVAN.high; ok(look.call().get("text", "") == "Nothing you carry can rise in price", "at its best: %s" % look.call()); w.st = s.views.slow_state(); pack.call({refined = 25})
	front.call(at, 8.0); ok(look.call().is_empty(), "too far"); front.call(at, 4.0)
	# as a guest: at once, and only once
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; t = look.call(); f.use(t); ok(w.my_stat()[Rows.Crew.PACK] == {refined = 5}, "out of the pack at once: %s" % [w.my_stat()[Rows.Crew.PACK]]); ok(look.call().is_empty(), "they have had it"); w.my_stat()[Rows.Crew.PACK] = {refined = 45}; f.use(t); ok(w.my_stat()[Rows.Crew.PACK] == {refined = 45}, "a second press does nothing")
	f.step(f.WAIT + 0.1); ok(look.call().get("use", "") == "sample", "the host never heard of it: they would take it still"); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	# the host has it: they have moved on, what you see stays
	pack.call({refined = 25}); s.request(1, "sample", ["refined"]); ok(is_equal_approx(s.market.price("refined"), to), "the price is what was said: %.2f, %.2f" % [s.market.price("refined"), to]); till.call(); var next: Vector2 = part.at; ok(next != at and s.players[1].pack == {refined = 5}, "they moved on"); f.state(part.state())
	ok(f.at == next and f.stands == at and f._camp.visible and look.call().is_empty(), "the old camp is still there and offers nothing"); ok(w.fac.kept(next) and not w.fac.kept(at), "only the new place is kept free"); ok(f.marks().is_empty(), "no mark on the old one")
	p.pos = w.terrain.at(at + Vector2(80, 0)); f.step(0.1); ok(f.stands == at, "80 m away it still stands"); p.pos = w.terrain.at(at + Vector2(100, 0)); f.step(0.1); ok(f.stands == next and w.statics.filter(func(q): return q[0] == "merchants").size() == 1, "out of sight it is at the new place, once")
	p.pos = w.terrain.at(next + Vector2(100, 0)); ok(f.marks().size() == 1 and f.marks()[0][1] == "Merchants", "a mark from 100 m"); p.pos = w.terrain.at(next + Vector2(0, 300)); ok(f.marks().is_empty(), "none from 300 m")
	# you walk around what stands there, and to the table
	for i in 24: var q: Vector2 = next + Vector2.from_angle(i * TAU / 24.0) * 3.0; var r: Vector2 = f.round(q, 0.3); ok(r.is_finite() and r.distance_to(q) < 1.6, "%d: moved %.2f m" % [i, r.distance_to(q)])
	var ass: Vector3 = f._camp.transform * Vector3(3.35, 0, 0.35); ok(f.round(Vector2(ass.x, ass.z), 0.3).distance_to(Vector2(ass.x, ass.z)) > 0.4, "not through an ass"); var rug: Vector3 = f._camp.transform * Vector3(0, 0, -1.2); ok(f.round(Vector2(rug.x, rug.z), 0.3).is_equal_approx(Vector2(rug.x, rug.z)), "the rug is free")
	# on the map
	w.hud.open("map"); await frames(3); ok(w.hud.win != null, "the map with them on it"); w.hud.close()
	var dots := [0]; f.map(w.hud.radar, func(_q): dots[0] += 1; return Vector2.INF); ok(dots[0] == 1, "one dot")
	f.state({}); ok(not f._camp.visible and not f.stands.is_finite() and f.marks().is_empty() and not w.fac.kept(next) and not w.statics.any(func(q): return q[0] == "merchants"), "gone with the garden"); f.on_map(null, Callable(), 1.0); f.map(null, Callable()); ok(f.round(next, 0.3) == next, "nothing in the way")
	leave(w)
## Above its value a price has a longer bar, and never one that is drawn beyond its end.
func test_market_above_full() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); s.glut.refined = -s.market.depth("refined") * log(Data.CARAVAN.high); w.st = s.views.slow_state(); w.hud.open("market"); await frames(40); ok(w.hud.win != null, "the market")
	var seen := 0; var plain := 0.0; if w.hud.win: for l: Label in w.hud.win.find_children("*", "Label", true, false):
		if l.text not in [Data.ITEMS.refined.name, Data.ITEMS.plate.name]: continue
		var row := l.get_parent(); for g: UI.Gauge in row.get_children().filter(func(q): return q is UI.Gauge):
			seen += 1; ok(g.value <= 1.0, "%s: %.2f" % [l.text, g.value]); ok(row.get_combined_minimum_size().x <= row.size.x + 0.5, "%s fits: %.0f of %.0f" % [l.text, row.get_combined_minimum_size().x, row.size.x])
			if l.text == Data.ITEMS.plate.name: plain = g.size.x
			else: ok(absf(g.size.x - 112.5) < 1.0 and "◎ %.2f" % (s.market.value("refined") * 1.25) in row.get_children().filter(func(q): return q is Label).map(func(q): return q.text), "125 %%: %.0f wide" % g.size.x)
	ok(seen == 2 and is_equal_approx(plain, 90.0), "both seen: %d, %.0f" % [seen, plain]); leave(w)
## Numbers that are typed: how much of a good "All" leaves, and what a port leaves, beside its quick choices.
func test_typed_numbers() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); s.storage = {plate = 500}; s.goals = [["build", "smelter", "Ada"]]; w.st = s.views.slow_state(); w.hud.pages.market.tab = 0; w.hud.open("market"); await frames(40)
	var need: int = s.economy.cost_of("smelter").plate; var row: Control = w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.text == Data.ITEMS.plate.name)[0].get_parent(); var e: LineEdit = row.get_children().filter(func(q): return q is LineEdit)[0]; var all: Button = row.get_children().filter(func(q): return q is Button and q.text == "All")[0]
	ok(e.text == "0" and "+%d" % need in row.find_children("*", "Label", true, false).map(func(l): return l.text), "what the goal takes stands beside it"); ok(row.get_combined_minimum_size().x <= row.size.x + 0.5, "it fits: %.0f of %.0f" % [row.get_combined_minimum_size().x, row.size.x])
	e.grab_focus(); e.text = "1x20"; e.text_changed.emit(e.text); ok(e.text == "120", "only figures: " + e.text); all.pressed.emit(); ok(s.hoard == {plate = 120} and s.storage.plate == 120 + need, "typed and sold at once: %s, %s" % [s.hoard, s.storage]); w.st = s.views.slow_state(); w.hud.run_live(); ok(all.disabled, "nothing to spare")
	s.hoard = {plate = 7}; w.st = s.views.slow_state(); w.hud.run_live(); ok(e.text == "7", "a friend changed it"); w.hud.close()
	var b := s.fac.add("port", Vector2i(30, 30), 0); if not w.fac.all.has(b.id): w.fac.all[b.id] = b
	var field := func() -> LineEdit: return w.hud.win.find_children("*", "LineEdit", true, false)[0]
	w.hud.open_machine(b); await frames(3); e = field.call(); ok(e.text == str(Data.PORT_KEEP[1]), "as every new one"); e.grab_focus(); e.text = "345"; e.text_submitted.emit("345"); await frames(3); ok(Factory.keeps(b) == 345 and field.call().text == "345", "Enter: %d" % Factory.keeps(b))
	var tabs: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(q): return q.text == "200"); ok(tabs.size() == 1, "the quick ones are still there"); e = field.call(); e.grab_focus(); e.text = "9"; tabs[0].pressed.emit(); await frames(3); ok(Factory.keeps(b) == 200 and field.call().text == "200", "the button counts, not what stood there half typed: %d" % Factory.keeps(b))
	e = field.call(); e.grab_focus(); e.text = ""; e.text_submitted.emit(""); ok(Factory.keeps(b) == 200, "nothing typed is not 0"); e.grab_focus(); e.text = "77"; w.hud.close(); await frames(3); ok(Factory.keeps(b) == 77 and w.hud.win == null, "closing keeps it: %d" % Factory.keeps(b)); leave(w)
## What the market says a sale brings is what the host pays for it, the buttons say it, and a fallen price says when it is back.
func test_market_sums() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0); var y: Years = s.parts.years; var f = w.feature("years"); var k: String = y.goods[0] if y.goods else "glass"
	var cases := {fresh = func(): pass, glut = func(): s.glut[k] = s.market.depth(k) * 1.3, above = func(): s.glut[k] = -s.market.depth(k) * 0.2, late = func(): s.spice.nat.extracted = s.spice.reserve * 7.0; s.glut[k] = 40.0, lean = func(): y.goods = [k, "gear"]; y.phase = "lean"; y.thin = 0.5; y.time_left = 500.0; s.glut[k] = 90.0}
	for c: String in cases:
		cases[c].call(); f.state(y.state()); w.st = s.views.slow_state()
		for count: int in [1, 50, 500]:
			var was := s.glut.duplicate(); var told := w.sale(k, count); var off: float = 0.001 * s.market.depth(k) * (1.0 - exp(-count / s.market.depth(k))) + 1e-6; var paid := s.market.sell(k, count); s.glut = was
			ok(absf(told - paid) <= off and is_equal_approx(w.depth(k), s.market.depth(k)), "%s, %d: %f told, %f paid" % [c, count, told, paid])
	y.phase = ""; f.state({}); s.spice.nat.extracted = 0.0; s.glut = {plate = s.market.depth("plate")}; s.storage = {plate = 30, gear = 5}; s.goals = []; s.hoard = {gear = 5}; w.st = s.views.slow_state(); w.hud.pages.market.tab = 0; w.hud.open("market"); await frames(40)
	var row := func(k_: String) -> Control: return w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.text == Data.ITEMS[k_].name)[0].get_parent()
	var sells := func(k_: String) -> Array: return row.call(k_).get_children().filter(func(q): return q is Button and q.has_meta("sum"))
	var said := func(k_: String) -> Array: return sells.call(k_).map(func(b): return b.get_meta("sum").text)
	var sum := func(count: int) -> String: return "◎ %.1f" % w.sale("plate", count)
	ok(said.call("plate") == [sum.call(1), sum.call(30), sum.call(30), sum.call(30)], "plates: %s" % [said.call("plate")])
	ok(said.call("gear")[3] == "" and sells.call("gear")[3].disabled and not sells.call("gear")[0].disabled, "all of the gearsets are kept: %s" % [said.call("gear")])
	var back := func(k_: String) -> String: var g: Control = row.call(k_).get_children().filter(func(q): return q is UI.Gauge)[0]; return (g.find_children("*", "Label", false, false)[0] as Label).text
	var full: float = w.price_back("plate"); ok(absf(full - Data.MARKET_RECOVERY * log(100.0)) < 2.0 and back.call("plate") == "back in %d min" % ceili(full / 60.0) and back.call("gear") == "", "%.0f s: %s" % [full, back.call("plate")])
	for i in int(full) - 5: s._second()
	ok(s.market.price("plate") < s.market.value("plate") * (1.0 - Data.MARKET_BACK), "not yet"); for i in 30: s._second()
	ok(s.market.price("plate") >= s.market.value("plate") * (1.0 - Data.MARKET_BACK), "back when it was said: %f" % s.market.price("plate"))
	s.storage = {}; w.st = s.views.slow_state(); w.hud.run_live(); ok(sells.call("plate").all(func(b): return b.disabled) and said.call("plate") == ["", "", "", ""] and back.call("plate") == "", "nothing to sell: %s" % [said.call("plate")])
	ok(row.call("plate").get_combined_minimum_size().x <= row.call("plate").size.x + 0.5, "it fits")
	y.goods = ["elixir", "steel"]; y.phase = "lean"; y.time_left = 500.0; f.state(y.state()); s.storage = {elixir = 99999, steel = 99999, plate = 99999}; s.goals = [["build", "smelter", "Ada"]]; s.hoard = {elixir = 99999, plate = 99999}; w.st = s.views.slow_state(); w.hud.rebuild(); await seconds(0.5)
	var rows: Control = w.hud.scroller.get_child(0); var room: float = 976.0 - w.hud.scroller.get_v_scroll_bar().get_combined_minimum_size().x
	ok(rows.get_combined_minimum_size().x <= room, "nor in lean years with the longest of everything: %.0f of %.0f" % [rows.get_combined_minimum_size().x, room]); leave(w)
## Goals from three windows, their order, and the card on the screen.
func test_goal_list() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.level = 3; s.techs = {}; s.storage = {}; s.credits = 0.0; w.st = s.views.slow_state(); var h = w.hud; var words := func(c: Control) -> Array: return c.find_children("*", "Label", true, false).map(func(l): return l.text)
	h.toggle_goal("tech", "refining"); h.toggle_goal("buy", "harvester"); h.toggle_goal("build", "study"); ok(s.goals.size() == 3 and h.pin_card.visible and Data.TECHS.refining.name in words.call(h.pin_card) and "Then Manna harvester, Scriptorium" in words.call(h.pin_card), "the first, and what comes then: %s" % [words.call(h.pin_card)])
	h.open("research"); await frames(40); var press := func(t: String) -> void: h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == t)[-1].pressed.emit()
	press.call("First"); ok(s.goals[0][1] == "study" and Data.BUILDINGS.study.name in words.call(h.pin_card), "to the front: %s" % [s.goals]); press.call("Drop"); ok(s.goals.map(func(g): return g[1]) == ["study", "refining"], "dropped: %s" % [s.goals]); h.close()
	h.toggle_goal("build", "study"); h.toggle_goal("tech", "refining"); h.toggle_goal("buy", "harvester"); ok("Research %s first" % Data.TECHS.harvester.name in words.call(h.pin_card), "why it waits: %s" % [words.call(h.pin_card)]); h.toggle_goal("buy", "harvester"); ok(s.goals.is_empty() and not h.pin_card.visible, "none left")
	h.pages.build.cat = Data.CATS.find(Data.BUILDINGS.study.cat); h.open("build"); await frames(40); ok(h.win.find_children("*", "Button", true, false).any(func(q): return q.has_meta("also")), "flags: %s" % [h.pages.build.cat]); var card: Button = h.win.find_children("*", "Button", true, false).filter(func(q): return q.has_meta("also"))[0]; card.get_meta("also").pressed.emit(); ok(s.goals.size() == 1 and s.goals[0][0] == "build" and h.win != null and card.get_meta("also").tooltip_text == "Drop goal", "the flag on a card, and the menu stays open: %s" % [s.goals]); h.close(); leave(w)
## Whoever lies in wait beside the way home is on no map until they get up. A band that is on its way is, and what stands in chains says for how long.
func test_wrath_maps() -> void:
	var w := world(true); await frames(2); var f = w.feature("wrath"); var s: Sim = Net.sim; Net.set_process(false); s.ents.clear(); var at := Vector2(300, 120)
	var lost := s.spawn("wreck", at); lost.hopper = 0.0; var h := s.spawn("harvester", at + Vector2(60, 0)); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.state = "dig"; var foe := s.spawn("enemy", at + Vector2(-40, 0), "raider"); foe.house = 2; foe.maxhp = 50.0; foe.hp = 50.0; var other := s.spawn("enemy", at + Vector2(-40, 4), "raider"); other.house = 1; other.maxhp = 50.0; other.hp = 50.0
	w.ents.snapshot(s.time, s.views.ent_snapshot(), 1, 1); var tell := func(b: Array, chains := []) -> void: f.state({bands = b, chains = chains}); f.step(0.1)
	var see := func(id: int) -> bool: return f.hides(w.ents.view[id])
	tell.call([[5, "party", 2, at.x - 40.0, at.y, 2, lost.id]]); ok(f.lies(f.bands[0]) and see.call(foe.id) and not see.call(other.id) and not see.call(h.id), "they lie, and only they are hidden")
	tell.call([[5, "party", 2, at.x - 40.0, at.y, 1, lost.id]]); ok(not f.lies(f.bands[0]) and not see.call(foe.id), "one fell, so they are found out"); tell.call([[5, "party", 2, at.x - 40.0, at.y, 1, lost.id]]); ok(not f.lies(f.bands[0]), "and stay so")
	tell.call([[6, "party", 2, at.x - 40.0, at.y, 2, lost.id]]); tell.call([[6, "party", 2, at.x - 30.0, at.y, 2, lost.id]]); ok(not see.call(foe.id), "they are up"); tell.call([[7, "party", 2, at.x - 40.0, at.y, 2, h.id]]); ok(not f.lies(f.bands[0]), "who comes for a harvester does not lie in wait")
	tell.call([[7, "party", 2, at.x + 50.0, at.y, 2, h.id]], [[h.id, 95]]); foe.pos = at + Vector2(52, 0); w.ents.snapshot(s.time + 0.1, s.views.ent_snapshot(), 1, 1); await frames(30); var said: Array = w.hud._marks().filter(func(m): return Vector2(m[0].x, m[0].z).distance_to(h.pos) < 8.0); ok(said.size() == 1 and String(said[0][1]).begins_with("Chains 1:3"), "one mark, not two: %s" % [said])
	s.fac.add("mast", Vector2i(60, 60), 0); w.st = s.views.slow_state(); w.hud.open("market"); w.hud.pages.market.tab = 2; w.hud.rebuild(); await frames(40); tell.call([]); await frames(20); w.hud.close()
	ok(f.chained.is_empty() and f._mm.multimesh.visible_instance_count == 0, "gone"); Net.set_process(true); leave(w)
## The market shows how each house thinks of the crew, and the gift on the button costs what the host takes for it.
func test_wrath_market() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var wr: Wrath = s.parts.wrath; s.level = 6; s.fac.add("mast", Vector2i(60, 60), 0); s.contracts = []; s.rep = [64.0, -30.0, 10.0, 0.0]; wr.last[1] = ["dig", -3]; s.parts.war.take({at = [3]}); wr.captain(3); var one := s.economy.gift_cost(); s.credits = one * 3.0; Net.set_process(false)
	var tell := func() -> void: w.st = s.views.slow_state(); w.feature("wrath").state(w.st.parts.get("wrath", {})); w.hud._state(); await frames(40)
	var texts := func(kind: String) -> Array: return w.hud.win.find_children("*", kind, true, false).filter(func(label_): return label_.is_visible_in_tree() and not label_.is_queued_for_deletion()).map(func(label_): return label_.text)
	var gifts := func() -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(label_): return label_.text.begins_with("Send gift") and not label_.is_queued_for_deletion())
	await tell.call(); w.hud.open("market"); w.hud.pages.market.tab = 2; w.hud.rebuild(); await tell.call(); var l: Array = texts.call("Label")
	ok(["Ally", "Hostile", "Neutral"].all(func(x): return x in l) and "a load dug by hand  -3" in l and "Truce 3h 00m" in l and l.count("Rival: Pison") == 1, "how it stands: %s" % [l]); var b: Array = gifts.call(); ok(b.size() == 4 and b.all(func(x): return x.text == "Send gift  ◎ " + UI.short(one) and not x.disabled), "%s" % [b.map(func(x): return x.text)])
	b[1].pressed.emit(); s.request(1, "gift", [1]); if s.credits == one * 3.0 or s.credits < one * 2.0: Net._process(0.05)
	ok(s.credits in [0.0, one * 2.0] and s.rep[1] >= -15.0, "sent: %s, %s left" % [s.rep, s.credits / one]); wr.dear.fill(0.0); wr.dear[1] = 3600.0; s.credits = one * 1.5; await tell.call(); b = gifts.call()
	ok(b.size() == 4 and b[1].text == "Send gift  ◎ " + UI.short(wr.price(1)) and wr.price(1) == one * 2.0 and b[1].disabled and not b[0].disabled, "the next one is dearer: %s" % [b.map(func(x): return [x.text, x.disabled])]); ok("Neutral" in texts.call("Label") and "a gift  +15" in texts.call("Label"), "without opening it again")
	var war := w.feature("war"); war.state({at = [0], soon = {2: 60}}); await tell.call(); b = gifts.call(); ok(b.size() == 4 and b[0].disabled and b[2].disabled and not b[3].disabled, "no gifts to a house at war, or one it is declared on: %s" % [b.map(func(x): return x.disabled)])
	war.state({}); await tell.call(); ok(not gifts.call()[0].disabled, "after the war they take them again"); w.hud.close(); Net.set_process(true); leave(w)
## Accepted contracts stand below the goals, or in their place, with what is missing and the time. The market unpins and pins them, for this screen only.
func test_contract_card() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; s.contract_t = 1e9; s.fac.add("mast", Vector2i(60, 60), 0); s.storage = {plate = 10, wire = 90}; s.goals = []; var h = w.hud
	s.contracts = [{house = 0, item = "gear", n = 20, pay = 5.0, left = 500.0, on = false}, {house = 1, item = "plate", n = 50, pay = 5.0, left = 1000.0, on = true, got = 10}, {house = 2, item = "wire", n = 30, pay = 5.0, left = 250.0, on = true}]
	var tell := func() -> void: w.st = s.views.slow_state().duplicate(true); h._state(); await frames(3)
	var words := func() -> Array: return h.deal_card.find_children("*", "Label", true, false).filter(func(label_): return label_.visible).map(func(label_): return label_.text)
	await tell.call(); ok(h.deal_card.visible and words.call() == ["10 / 40", UI.clock(1000.0), "30 / 30", "Ready", UI.clock(250.0)], "both accepted, not the offer: %s" % [words.call()])
	var l: Array = h.deal_card.find_children("*", "Label", true, false); var tone := func(i: int) -> Color: return l[i].get_theme_color("font_color")
	ok(tone.call(0) == UI.BAD and tone.call(2) == UI.BONE and tone.call(3) == UI.GOOD and tone.call(5) == UI.BAD, "missing, time, ready, short of time")
	s.goals = [["build", "smelter", "Ada"]]; await tell.call(); ok(h.deal_card.position.y >= h.pin_card.position.y + h.pin_card.size.y, "below the goals")
	s.goals = []; await tell.call(); ok(not h.pin_card.visible and h.deal_card.position.y <= maxf(14.0, h.obj_card.position.y + h.obj_card.size.y + 8.0) + 0.5, "in their place")
	h.crowded = true; ok(h.deal_card.modulate.a == 0.0, "makes way"); h.crowded = false
	h.open("market"); h.pages.market.tab = 2; h.rebuild(); await frames(40); var buttons := func(t: String) -> Array: return h.win.find_children("*", "Button", true, false).filter(func(q): return q.text == t)
	ok(buttons.call("Unpin").size() == 2, "only what is accepted"); buttons.call("Unpin")[0].pressed.emit(); ok(buttons.call("Pin").size() == 1 and words.call() == ["30 / 30", "Ready", UI.clock(250.0)], "unpinned: %s" % [words.call()])
	await tell.call(); ok(words.call().size() == 3, "it stays so"); buttons.call("Pin")[0].pressed.emit(); ok(words.call().size() == 5, "pinned again"); buttons.call("Unpin")[0].pressed.emit()
	var gone: Dictionary = s.contracts[1]; s.contracts.remove_at(1); await tell.call(); ok(h.unpinned.is_empty(), "forgotten with it: %s" % [h.unpinned]); s.contracts.append(gone); await tell.call(); ok(words.call().size() == 5, "a new one is pinned")
	s.contracts = []; await tell.call(); ok(not h.deal_card.visible, "none left"); h.close(); leave(w)
## The harbour: what its window shows and asks for, and the ship at the quay. The site's word is made up, see `Stage.trade`.
func press_(w: World, t: String, nth := 0) -> bool:
	var l: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.text == t and b.is_visible_in_tree() and not b.disabled) if w.hud.win else []; if l.size() <= nth: return false
	l[nth].pressed.emit(); await frames(3); return true
func test_harbour() -> void:
	Ships.set_process(false); var w := world(true); await frames(2); var s: Sim = Net.sim; var h: Harbour = s.parts.harbour; var f = w.feature("harbour"); for k in Data.ITEMS: s.storage[k] = 2000
	w.st.storage = s.storage.duplicate(); Stage.harbour(s); var b: Factory.B = s.fac.of("harbour")[0]; s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0); w.player.unbind(); w.player.pos = w.terrain.at(b.center()) + Vector3.UP; await seconds(1.0); h.settle("own"); Stage.trade(s); h.tell(); await seconds(0.8); f._of = Vector3i.MAX; await frames(2)   # as for somebody who comes in
	ok(f.friends.size() == 3 and f.voyages.size() == 4 and w.hud.off("harbour") == 0.0, "it knows how things stand, and you stand there"); w.hud.open("harbour"); await frames(3); var says := func(t: String) -> bool: return w.hud.win != null and w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t)
	for t in ["Harbour", "From Havilah", "At the quay", "To Land of Nod", "They have made a new offer", "FIG-TREE-42"]: ok(says.call(t), "it says " + t)
	# the ship: a friend's, afloat, with goods. Nobody walks through it
	ok(f._ship.visible and f._which == h.known.voyages[0].id and f._goods.all(func(got_): return got_.visible), "the friend's ship lies there"); var o: Vector3 = f._berth.origin; ok(w.terrain.wet(o.x, o.z) and absf(f._ship.position.y - w.terrain.level) < 0.2, "in the water"); var q: Vector2 = f.round(Vector2(o.x, o.z), 0.4); ok(q.distance_to(Vector2(o.x, o.z)) > 1.4 and f.round(q, 0.4).is_equal_approx(q), "one goes round it")
	ok(absf(f._berth.basis.x.dot(Vector3(Factory.DIRS[b.rot].x, 0, Factory.DIRS[b.rot].y))) < 0.01, "along the quay"); var said := h.say.size()
	ok(await press_(w, "Haggle"), "haggle"); f.right = {glass = 100}; ok(await press_(w, "Offer"), "offer"); ok(h.say.size() == said + 1 and h.say[-1].say == "offer" and h.say[-1].take == {steel = 200, motor = 40} and h.say[-1].pay == {glass = 100} and s.storage.glass == 1900, "what we offer goes to the site: %s" % [h.say]); await frames(3)
	ok(await press_(w, "Agree") and h.say.size() == said + 2 and h.say[-1].say == "agree", "the other offer is taken"); ok(await press_(w, "Call it back") and h.say[-1].say == "end", "and a third called back")
	f._go(f.friends[1].id); await frames(3); var g: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(x): return x.tooltip_text == Data.ITEMS.plate.name); ok(g.size() == 2 and not await press_(w, "Cast off"), "nothing loaded, nothing sails"); g[0].pressed.emit(); await frames(3); ok(f.left == {plate = Data.ITEMS.plate.stack}, "a stack at a time: %s" % [f.left])
	ok(await press_(w, "Cast off") and h.say[-1].do == "send" and h.say[-1].cargo == {plate = Data.ITEMS.plate.stack} and h.say[-1].to == f.friends[1].id and s.storage.plate == 2000 - Data.ITEMS.plate.stack, "loaded and gone: %s" % [h.say[-1]])
	w.hud.close(); w.hud.open("stores"); await seconds(1.0); ok(w.hud.win.find_children("*", "Label", true, false).any(func(l): return " from friends" in l.text), "the stores show what came from friends"); w.hud.close(); ok(w.have("glass") == w.st.storage.glass + f.yard.glass, "and one builds with it")
	# it sails when it is answered, by water all the way, and ours comes home once none is out
	h.say = []; h.known.voyages = []; h.tell(); await seconds(0.5); ok(f._way != null and not f._in and f._ship.visible, "it casts off"); var c: Curve3D = f._way; var dry := range(int(c.get_baked_length())).filter(func(m): var p := c.sample_baked(m, true); return not w.terrain.wet(p.x, p.z)).size(); ok(c.get_baked_length() > 25.0 and dry == 0, "%d m, %d of them dry" % [c.get_baked_length(), dry])
	var last := f._ship.position as Vector3; var jump := 0.0; var turn := 0.0; var yaw: float = f._ship.rotation.y; for i in 60 * 70: await frames(1); jump = maxf(jump, f._ship.position.distance_to(last) if f._which != "" and f._ship.scale.x > 0.1 and not (f._in and f._k < 0.02) else 0.0); last = f._ship.position; turn = maxf(turn, absf(angle_difference(yaw, f._ship.rotation.y)) if f._ship.scale.x > 0.1 and not (f._in and f._k < 0.02) else 0.0); yaw = f._ship.rotation.y; if f._which == "own" and f._way == null: break
	ok(f._which == "own" and f._way == null and not f._goods.any(func(x): return x.visible), "ours is home, and empty"); ok(jump < 0.3 and turn < 0.1, "it glides: %.2f m and %.2f rad in a frame at most" % [jump, turn]); s.fac.remove(b); w.fac.remove(w.fac.all[b.id]); await frames(2); ok(not f._ship.visible, "no harbour, no ship"); Ships.set_process(true); leave(w)

# ---------------------------------------------------------------- the offering
## A guest's or a host's world at the rank before one that asks for two goods, a scriptorium beside you.
func giver_() -> Array:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var put: Callable = h[5]
	var desk: Factory.B = await put.call("study", Vector2i(43, 39)); p.pos = w.terrain.at(desk.center() + Vector2(-desk.size - 1.0, 0)); s.players[1].pos = p.pos
	s.level = 6; s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[6].pct; await seconds(0.7)
	return [w, s, p, w.feature("offering")]
func test_offering_card() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]
	var a: Dictionary = f.asks(); ok(a == Data.offer(7, 0) and a.size() == 2, "two goods: %s" % [a]); s.storage.brass = a.brass - 10; s.storage.motor = 500; await seconds(0.7)
	var all := func(c: String) -> Array: return w.hud.win.find_children("*", c, true, false).filter(func(q): return q.is_visible_in_tree())
	var btn := func(t: String) -> Array: return all.call("Button").filter(func(q): return q.text == t)
	w.hud.open("research"); await frames(30)
	ok(all.call("Label").any(func(l): return l.text == "Offering for " + Data.PROPHECIES[7].title), "the card"); ok(btn.call("Give").size() == 2 and btn.call("Give all").size() == 1, "a button for each and one for all")
	ok(not btn.call("Give")[0].disabled, "at the scriptorium")
	var near := p.pos; p.pos = w.terrain.at(p.p2() + Vector2(-60, 0)); w.hud.refresh(); ok(btn.call("Give").all(func(b): return b.disabled) and btn.call("Give all")[0].disabled, "not from afar"); p.pos = near; s.players[1].pos = near; w.hud.refresh()
	btn.call("Give")[0].pressed.emit(); await seconds(0.7); ok(s.parts.offering.given().get("brass", 0) == a.brass - 10 and s.storage.get("brass", 0) == 0 and f.got("brass") == a.brass - 10, "all the stores had: %s" % [f.given])
	ok(all.call("Label").any(func(l): return l.text == "%s / %s" % [Data.fmt(a.brass - 10), Data.fmt(a.brass)]), "it is counted on the card"); ok(btn.call("Give")[0].disabled, "nothing left of it")
	s.storage.brass = 500; w.hud.refresh(); await seconds(0.7); btn.call("Give all")[0].pressed.emit(); await seconds(0.7); ok(s.level == 6 and s.parts.offering.lacks().is_empty() and s.storage.motor == 500 - a.motor, "complete: %s" % [s.parts.offering.lacks()]); ok(btn.call("Give").is_empty() and btn.call("Give all").is_empty(), "no button is left")
	w.hud.close(); s.spice.nat.extracted = 0.0; s.level = 2; await seconds(0.7); w.hud.open("research"); await frames(30); ok(f.asks().is_empty() and not all.call("Label").any(func(l): return l.text.begins_with("Offering for")), "no card where none is asked"); w.hud.close(); s.level = Data.PSALMS.skill.level; await seconds(0.7); w.hud.open("research"); await frames(30); ok(all.call("Label").any(func(l): return l.text == Data.PSALMS.skill.name), "the Psalm of Skill stands among the psalms"); w.hud.close(); leave(w)
func test_offering_hud() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; s.level = 5; s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[5].pct; await seconds(0.7)
	var says := func() -> Array: return w.hud.owed.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text)
	var a: Dictionary = f.asks(); for k in a: s.storage[k] = 0
	w.hud.refresh(); ok(not w.hud.owed.visible, "with the manna still to take, the goods wait"); Settings.v.hud = 1; w.hud.refresh(); ok(w.hud.owed.visible and says.call() == a.values().map(func(count): return "0 / %s" % UI.short(count)), "all asked for, under the rank: %s" % [says.call()]); ok(w.hud.rank.text.contains("next in") and w.hud.bar.color == UI.SPICE, "manna first: %s" % w.hud.rank.text)
	s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[6].pct * 1.01; await seconds(1.2); ok(s.level == 5 and w.st.ext >= Data.PROPHECIES[6].pct * w.st.reserve, "the manna is there, the rank is not: %d" % s.level)
	ok(w.hud.rank.text.contains("offering") and w.hud.bar.color == UI.COPPER and w.hud.bar.value == 0.0, "the bar says what is wanting: %s" % w.hud.rank.text); Settings.v.hud = 0; w.hud.refresh(); ok(w.hud.owed.visible and w.hud.rank.visible, "and it stays in view")
	ok(Discord.rank(w.st, f.waits()).contains("offering") and not Discord.rank(w.st).contains("offering"), Discord.rank(w.st, f.waits()))
	var o := range(Data.OBJECTIVES.size()).filter(func(i): return Data.step_rank(i) == 6); ok(not o.is_empty(), "a step of that rank"); w.obj = [o[0], 0]; Settings.v.guide = true; w.hud._step = -1; w.hud.refresh()
	ok(w.hud._lack(o[0]) == 0.0 and w.hud._owes(o[0]) and w.hud.obj_text.text == "Make what the offering asks for", "the guide: %s" % w.hud.obj_text.text)
	s.storage[a.keys()[0]] = 500; w.hud.refresh(); await seconds(0.7); ok(w.hud.obj_text.text == "Give the offering at the scriptorium" and w.hud.goal()[1] == Data.BUILDINGS.study.name, "and shows the way: %s %s" % [w.hud.obj_text.text, w.hud.goal()])
	f.give(a.keys()[0]); await seconds(0.7); ok(w.hud.bar.value > 0.0 and says.call()[0] == "%s / %s" % [UI.short(a.values()[0]), UI.short(a.values()[0])], "given: %s" % [says.call()]); leave(w)
## What a rank asks for in a fight stands where its goods do, and the guide leads there.
func test_boons_hud() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; s.raid_t = 900.0; s.level = 9; s._step_to(Data.step("captain"))
	var was: bool = Settings.v.guide; Settings.v.guide = true; s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[10].pct * 1.01; await seconds(1.5)
	var texts := func() -> Array: return w.hud.win.find_children("*", "Label", true, false).filter(func(q): return q.is_visible_in_tree()).map(func(q): return q.text)
	ok(f.foe(10) == {captains = 1} and f.waits(), "told by the host: %s" % [f.foe(10)])
	w.hud.open("research"); await frames(30); ok("Defeat a captain in his keep" in texts.call() and "and a captain defeated" in texts.call(), "on the card and in the list: %s" % [texts.call().filter(func(x): return x.contains("captain"))])
	w.hud.close(); var o: Offering = s.parts.offering; o.given(); o._given = s.offer(10).duplicate(); s.emit.call("offered", [o._given.duplicate(), 10], 0); await seconds(1.5); w.hud.refresh()
	ok(w.hud.rank.text.contains("captain") and w.hud.obj_text.text.begins_with("Defeat\u0020a captain"), "on the line and the card: %s / %s" % [w.hud.rank.text, w.hud.obj_text.text])
	ok(w.hud.obj_why.text.replace("\u00a0", " ").ends_with("Declare war on his house first") and Offering.first({captains = 2}) == "Declare war on their houses first" and Offering.first({serpent = true}) == "", "and what comes before: %s" % w.hud.obj_why.text)
	var g: Array = w.hud.goal(); ok(not g.is_empty() and g[1] in Data.KEEPS.captains, "and the mark leads to a keep: %s" % [g])
	w.hud.open("map"); await frames(30); var l: Array = texts.call(); ok("Og of Bashan" in l and "Stores +20%" in l and "Crooked serpent" in l and "Regrowth +25%" in l, "who can be beaten stands beside the map: %s" % [l]); w.hud.close()
	Settings.v.guide = was; leave(w)
func test_offering_guess() -> void:
	var h: Array = await giver_(); var w: World = h[0]; var f = h[3]
	var a: Dictionary = f.asks(); var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null   # as a guest
	f.give(); ok(f.got("brass") == a.brass and f.got("motor") == a.motor and w.st.storage.brass == had.brass - a.brass and not f.waits(), "given at once: %s" % [w.st.storage.brass])
	f.give(); ok(w.st.storage.brass == had.brass - a.brass, "and only once")
	w.st.storage = had.duplicate(); w.guess.caught_up(Net.sent); ok(f.got("brass") == 0 and w.st.storage == had and w.guess.spent.is_empty(), "refused: all of it is back")
	f.give("brass"); w.on_message("offered", [{brass = 20}, 7]); ok(f.got("brass") == a.brass, "the host's word on others does not undo yours"); w.guess.caught_up(Net.sent); ok(f.got("brass") == 20, "then its word counts: %d" % f.got("brass"))
	w.on_message("offered", [{}, 8]); ok(f.got("brass") == 0, "what is for another rank counts for nothing"); Net.sim = sim; leave(w)

# ---------------------------------------------------------------- the ledger
const LedgerTrace := preload("res://scripts/client/features/ledger.gd")
func test_ledger_page() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f = w.feature("ledger"); var part: Part = s.parts.ledger
	p.pos = w.terrain.at(Vector2(81, 81)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; s.storage.ore_fe = 600; s.threat = -1e9; await seconds(0.7)
	var put := func(type: String, at: Vector2i) -> Factory.B: s.request(1, "build", [type, at, 0]); await frames(1); return w.fac.at(at)
	var port: Factory.B = await put.call("port", Vector2i(38, 43)); await put.call("belt1", Vector2i(39, 43)); var fire: Factory.B = await put.call("smelter", Vector2i(40, 43)); await put.call("belt1", Vector2i(42, 43))
	var idle: Factory.B = await put.call("smelter", Vector2i(44, 39)); s.request(1, "filter", [port.id, "ore_fe"]); s.request(1, "recipe", [port.id, "0"]); ok(port != null and fire != null and idle != null, "a factory")
	await seconds(6.0); w.hud.command("stores"); await seconds(1.5); ok(w.hud.tab == "stores" and part.watching.is_empty() and f.told.is_empty(), "the stores alone ask for nothing")
	var find := func(t: String) -> Button:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t and q.is_visible_in_tree(): return q
		return null
	var tabs: Control = w.hud.win.find_children("*", "PanelContainer", true, false).filter(func(q): return q.is_in_group("tabs"))[0]; ok(tabs.get_parent().get_index() == 0, "a controller turns these tabs, as those of the market")
	find.call("Ledger").pressed.emit(); await seconds(2.5); ok(w.hud.pages.stores.tab == 1 and part.watching.keys() == [1] and f.told.has(Data.IDX.ore_fe), "open, it is told: %s" % [f.told.keys()])
	ok(f.losing(Data.IDX.ore_fe) and not f.losing(Data.IDX.plate) and f.order()[0] == Data.IDX.ore_fe, "ore is only used, and stands first: %s" % [f.order()])
	var row := func(id: int) -> Button:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.get_meta("row", -1) == id: return q
		return null
	ok(row.call(Data.IDX.plate) != null and row.call(f.power()) != null and row.call(f.talents()) != null and row.call(Data.IDX.ore_fe).get_meta("what") == "ledger%d" % Data.IDX.ore_fe, "a row for each, known to a controller")
	row.call(Data.IDX.plate).pressed.emit(); await seconds(6.0); var says: Array = w.hud.win.find_children("*", "Label", true, false).map(func(q): return q.text)
	ok(f.open_id == Data.IDX.plate and "2 × Refiner's fire" in says, "which machines: %s" % [says.filter(func(t): return "Refiner" in t)]); ok("1 stands still: needs iron ore" in says, "and why one stands: %s" % [says.filter(func(t): return "still" in t)])
	# further back
	ok(f.span == 0 and find.call("10 min") != null and find.call("Last ten minutes") == null, "ten minutes first"); var first: Array = f.order()
	find.call("All").pressed.emit(); await seconds(1.5); ok(f.span == 3 and part.spans[1] == 3 and f.told_span == 3, "the whole garden: %s %s" % [part.spans, f.told_span]); ok(f.values(Data.IDX.ore_fe).size() == 4 and f.values(Data.IDX.ore_fe)[3] > 0.0 and f.values(f.power()).size() == 4, "its columns are filled: %s" % [f.values(Data.IDX.ore_fe)])
	ok(f.order() == first and f.losing(Data.IDX.ore_fe), "no row moves"); var traces: Array = w.hud.win.find_children("*", "Control", true, false).filter(func(q): return q is LedgerTrace.Trace); ok(traces.size() > 0 and traces.all(func(q): return q.stretch) and traces.any(func(q): return q.made.size() > 0), "and the lines are of it")
	var stale: PackedByteArray = part.nat.pack(1); f.on("ledger", stale); ok(f.told_span == 3, "an answer to another question is not shown")
	f.span = 1; f.told_span = 3; ok(f.values(Data.IDX.ore_fe).size() == 2, "nothing under a span before the host has told of it"); f.span = 3
	find.call("10 min").pressed.emit(); await seconds(0.5); ok(f.span == 0 and part.spans[1] == 0 and f.told_span == 0, "and back")
	p.pos = w.terrain.at(Vector2(120, 110)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; await frames(2); var show_: Button = null
	for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == "Show" and "needs iron ore" in str(q.get_meta("what")): show_ = q
	show_.pressed.emit(); await frames(3); ok(w.hud.win == null and f.mark == idle.id and w.hud.goal() == [idle.center(), idle.def.name], "it leads to it: %s" % [w.hud.goal()]); ok(part.watching.is_empty(), "closed, nobody is told")
	p.pos = w.terrain.at(idle.center() + Vector2(5, 0)); await frames(3); ok(f.mark == 0 and f.goal().is_empty(), "until you are there")
	w.hud.command("stores"); await seconds(1.5); ok(w.hud.pages.stores.tab == 1 and part.watching.keys() == [1], "it opens where you left it"); w.hud.close(); await frames(3); ok(part.watching.is_empty(), "and closes"); leave(w)
## The ledger and the marks: what matters first, the rest folded behind one row, and nothing moves while numbers do.
func test_goods_folded() -> void:
	var on := Pad.on; Pad.on = false; var pins: Array = Settings.profile.pins; Settings.profile.pins = []; var w := world(true); await frames(3); var h = w.hud; var s: Sim = Net.sim
	var tell := func() -> void: w.st = s.slow_state().duplicate(true); h._state(); await frames(3)
	s.storage = {plate = 40}; s.fac.load_made({plate = 40, wire = 3, gear = 2}); await tell.call()
	var shown := func() -> Array: return h.win.find_children("*", "", true, false).filter(func(c): return c.has_meta("find") and c is Control and c.is_visible_in_tree()).map(func(c): return c.get_meta("find")[0][0])
	var more := func() -> Button:
		for b: Button in h.win.find_children("*", "Button", true, false): if str(b.get_meta("what", "")).ends_with(" more") and b.is_visible_in_tree(): return b
		return null
	var type_ := func(t: String) -> void: var e: LineEdit = h._field(); e.text = t; e.text_changed.emit(t); await frames(2)
	for tab in [2, 1]:
		var name_ := "marks" if tab == 2 else "ledger"; s.storage = {plate = 40}; await tell.call(); h.pages.stores.tab = tab; h.open("stores"); await seconds(0.6)
		var first: Array = shown.call(); ok("Iron plate" in first and not "Copper wire" in first and more.call() != null, "%s: what matters, and a row for the rest: %s" % [name_, first])
		s.storage = {wire = 9}; await tell.call(); await seconds(1.5); ok(shown.call() == first, "%s: nothing moves while numbers change: %s" % [name_, shown.call()])
		await type_.call("wire"); ok(shown.call() == ["Copper wire"] and more.call() == null, "%s: search goes over all: %s" % [name_, shown.call()]); await type_.call(""); ok(shown.call() == first and more.call() != null, "%s: and back: %s" % [name_, shown.call()])
		more.call().pressed.emit(); await seconds(0.6); ok("Copper wire" in shown.call() and "Gearset" in shown.call() and more.call().get_meta("sign").open, "%s: unfolded: %s" % [name_, shown.call()])
		more.call().pressed.emit(); await seconds(0.6); ok(shown.call() == first, "%s: folded again: %s" % [name_, shown.call()]); more.call().pressed.emit(); await seconds(0.6)
		h.close(); await frames(3); h.open("stores"); await seconds(0.6); ok("Copper wire" in shown.call() and not "Gearset" in shown.call() and not more.call().get_meta("sign").open, "%s: decided anew when it opens: %s" % [name_, shown.call()]); h.close(); await frames(3)
	w.feature("alerts").limits = {gear = [5, -1]}; h.pages.stores.tab = 2; h.open("stores"); await seconds(0.6); ok("Gearset" in shown.call(), "a mark matters: %s" % [shown.call()]); h.close(); await frames(2)
	w.feature("alerts").limits = {}; h.pages.stores.tab = 0; Settings.profile.pins = pins; Pad.on = on; leave(w)

## The page of the harvesters: what one chooses stands there at once and reaches the host, and what an order stops says so.
func test_orders_page() -> void:
	var w := world(); var s: Sim = Net.sim; var h = w.hud; var f: Feature = w.feature("orders"); var e := s.spawn("harvester", Data.erg_center(0)); e.maxhp = 600.0; e.hp = 600.0; var a := s.fac.add("pad", Vector2i(-6, 34), 0); s.emit.call("badd", [a.id, a.type, a.pos, a.rot, a.hp, "", ""], 0)
	s.techs.autopilot = true; for i in 120: if f.fleet().is_empty() or f.pads().is_empty() or not w.st.techs.has("autopilot"): await frames(1)
	h.open("orders"); await frames(3)
	var find := func(what: String) -> Control: return h.win.find_children("*", "Control", true, false).filter(func(c): return c.get_meta("what", "") == what)[0]
	var o: OptionButton = find.call("of%d" % e.id); o.select(1); o.item_selected.emit(1); o = find.call("at%d" % e.id); ok(o.item_count == 2 and o.get_item_text(1).begins_with("Pad 1"), "the pad has a name: %s" % o.get_item_text(1)); o.select(1); o.item_selected.emit(1)
	ok(s.parts.orders.of == {e.id: [0, a.id]} and f.row({id = e.id}) == [0, a.id], "both reach the host: %s" % s.parts.orders.of); (find.call("field0") as UI.Switch).flip(); ok(s.parts.orders.shut == [0], "and a field is closed")
	ok(f.halts({id = e.id, auto = true, state = "idle", x = 0.0}) == "Its field is closed" and f.halts({id = e.id, auto = false, state = "idle", x = 0.0}) == "", "only an autopilot is held by it")
	var full := {id = e.id, auto = true, state = "wait", x = 0.0}; ok(f.halts(full) == "No room on its pad", "its pad is full"); w.fac.rested[a.id] = "Ada"; ok(f.halts(full) == "", "switched off it is not to blame"); w.fac.rested.erase(a.id)
	var sw: UI.Switch = find.call("auto%d" % e.id); ok(not sw.on, "nobody drives it"); sw.flip(); ok(f.auto(w.ents.view[e.id]), "on at once"); await frames(2); ok(e.auto, "and at the host"); sw.flip(); await frames(2); ok(not e.auto, "off again")
	var all: Button = h.win.find_children("*", "Button", true, false).filter(func(x): return x.text == "All on autopilot")[0]; await seconds(0.5); ok(not all.disabled, "there is one to send off"); all.pressed.emit(); await seconds(0.5); ok(e.auto and sw.on and all.disabled, "all are on their way"); h.close()
	# a guest: an older word of the host does not take it back
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f._close(0, true); w.my_stat()[Rows.Crew.SEQ] = f._asked - 1; f.state({shut = [0]}); ok(f.shut == [], "it stays open"); w.my_stat()[Rows.Crew.SEQ] = f._asked; f.state({shut = [0]}); ok(f.shut == [0], "until the host has said so"); Net.multiplayer.multiplayer_peer = line; Net.sim = s; leave(w)
