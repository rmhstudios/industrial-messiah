extends "res://tests/rules_spec.gd"
## Golden tracks, stops, signal lamps and the chariots on them, and the cords one rides on.

# ---------------------------------------------------------------- chariots
## Raiders step over track as over a belt and leave it be, whatever else stands in a row stops them. And the stops are in the list of their kind, also after a save.
func test_track_raiders() -> void:
	for kind: String in ["track", "crate"]:
		var world := sim(); world.raid_t = 1e9; var factory_ := world.fac
		for x in range(20, 40): factory_.add(kind, Vector2i(x, 40), 0)
		var count: int = factory_.count[kind]; var e := world.spawn("enemy", Vector2(60, 72), "raider"); var goal := factory_.add("smelter", Vector2i(29, 48), 0); e.tid = goal.id; world.players.clear(); run(world, 9.0)
		if kind == "track": ok(e.pos.y > 84.0 and factory_.count.track == count and factory_.all.values().all(func(built): return built.kind != "track" or built.hp == built.maxhp), "over the track, which stays whole: %s" % e.pos)
		else: ok(e.pos.y < 82.0, "chests stop them: %s" % e.pos)
	var s := sim(); var b := s.fac.add("stop", Vector2i(20, 30), 1); s.fac.add("track", Vector2i(20, 40), 0); ok(s.fac.of("stop") == [b] and s.fac.of("track").is_empty(), "one stop, and track is no machine")
	var f := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))).fac; ok(f.of("stop").size() == 1 and f.of("stop")[0] == f.all[b.id] and f.rails.has_rail(20, 40), "also after a save"); f.remove(f.all[b.id]); ok(f.of("stop").is_empty(), "and gone from it")

func test_golden_track() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var heard: Array = q[1]; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(40, 60)); var had: Dictionary = s.storage.duplicate(); var m := s.fac.machines.size(); var f := s.fac
	rail(s, Vector2i(10, 30), Vector2i(19, 30)); ok(f.count.get("track", 0) == 10 and had.steel - s.storage.steel == 5 and had.plate - s.storage.plate == 5, "10 tiles cost 5 and 5: %d %d" % [had.steel - s.storage.steel, had.plate - s.storage.plate]); ok(f.rails.shape(12, 30) == Vector2i(2, 0) and f.rails.shape(19, 30) == Vector2i(1, 2), "they join")
	ok(Data.tile_cost("track", Vector2i(10, 30), Data.BUILDINGS.track.cost) != Data.tile_cost("track", Vector2i(11, 30), Data.BUILDINGS.track.cost) and Data.tile_cost("crate", Vector2i(1, 1), {plate = 20}) == {plate = 20} and Data.tile_cost("track", Vector2i(-3, 0), {}) == {}, "by turns")
	# a lamp takes the place of a tile, and leaves it behind
	s.request(1, "build", ["beacon", Vector2i(15, 34), 0]); ok(toasts_(heard).back() == "Needs a track", "a lamp needs a track"); s.request(1, "build", ["beacon", Vector2i(15, 30), 0]); var lamp := f.at(Vector2i(15, 30)); ok(lamp.type == "beacon" and f.count.track == 9 and f.rails.mask(15, 30) == 5 and f.rails.block(14, 30) != f.rails.block(16, 30), "a lamp parts it into blocks")
	s.request(1, "build", ["beacon", Vector2i(15, 30), 0]); ok(toasts_(heard).back() == "Something is already here", "one is enough"); s.request(1, "build", ["belt1", Vector2i(12, 30), 0]); ok(f.at(Vector2i(12, 30)).type == "track", "no stream on a track")
	heard.clear(); s.request(1, "remove", [lamp.id]); ok(f.at(Vector2i(15, 30)).type == "track" and f.rails.block(14, 30) == f.rails.block(16, 30) and told_(heard, "bdel").size() == 1 and told_(heard, "badd").size() == 1, "without it the track is still there"); s.request(1, "build", ["beacon", Vector2i(15, 30), 0]); f.at(Vector2i(15, 30)).hp = 1.0; s.construction.hurt(f.at(Vector2i(15, 30)), 5.0); ok(f.at(Vector2i(15, 30)).type == "track", "nor when it is broken")
	for x in range(10, 20): s.request(1, "remove", [f.at(Vector2i(x, 30)).id])
	var lamps: Dictionary = Data.BUILDINGS.beacon.cost; ok(s.storage.steel == had.steel and s.storage.plate == had.plate - lamps.plate and s.storage.wire == had.wire - lamps.wire, "all of it back, but for the lamp that was broken: %d %d" % [had.steel - s.storage.steel, had.plate - s.storage.plate]); ok(not f.rails.has_rail(12, 30) and not f.count.track, "gone")
	p.pos = s.terrain.at(Vector2(70, 68)); for y in 4: rail(s, Vector2i(5, 26 + y * 2), Vector2i(54, 26 + y * 2))
	ok(f.count.track == 200 and f.machines.size() == m and f.belts == 0, "200 tiles are no machines: %d" % f.count.track)
	had = s.storage.duplicate(); rail(s, Vector2i(20, 30), Vector2i(20, 35)); ok(f.rails.mask(20, 32) == 15 and f.count.track == 204 and had.steel + had.plate - s.storage.steel - s.storage.plate == 4, "a line goes on over another one and crosses it, for the price of what is new: %d" % f.count.track)
	# where it cannot lie
	var t := s.terrain; ok(absf(t.level - t.nat.sea(Data.WATER_SHARE)) < 0.001 and t.level > -90.0, "the water stands at %.2f" % t.level); var wet := Vector2i.MAX; var steep := Vector2i.MAX; var step_ := Vector2i.MAX
	for i in 40000:
		@warning_ignore("integer_division")
		var u := Vector2i(i % 200 * 4 - 400, i / 200 * 4 - 400); var c := (Vector2(u) + Vector2(0.5, 0.5)) * 2.0; if absf(c.x) > 900 or absf(c.y) > 900: continue
		var hs := [t.height(u.x * 2.0, u.y * 2.0), t.height(u.x * 2.0 + 2.0, u.y * 2.0), t.height(u.x * 2.0, u.y * 2.0 + 2.0), t.height(u.x * 2.0 + 2.0, u.y * 2.0 + 2.0)]; var far: float = hs.max() - hs.min(); var h := t.height(c.x, c.y)
		if h < t.level - 0.2: wet = u
		elif h > t.level + 1.0 and far > 0.9: steep = u
		elif h > t.level + 1.0 and far < 0.69 and absf(t.height(c.x + 2.0, c.y) - h) > 0.8: step_ = u
	ok(wet != Vector2i.MAX and steep != Vector2i.MAX, "places to try"); ok(f.can_place("track", wet) == "Not in water" and t.wet(wet.x * 2.0 + 1.0, wet.y * 2.0 + 1.0), "not in water"); ok(f.can_place("track", steep) == "Too steep", "not on a steep tile")
	ok(step_ != Vector2i.MAX, "a step"); if step_ != Vector2i.MAX: ok(f.can_place("track", step_) == "", "alone it could lie there"); f.add("track", step_ + Vector2i(1, 0), 0); ok(f.can_place("track", step_) == "Too steep", "not 0.8 m under its neighbour")
	var open := Vector2i(Vector2(Data.erg_center(0)) * 0.5); ok(not t.is_rock(open.x * 2.0, open.y * 2.0), "open ground"); ok(f.can_place("track", open) in ["", "Too steep"], "open ground does: %s" % f.can_place("track", open))
	var b := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))).fac; ok(b.count.track == f.count.track and b.rails.shape(12, 30) == Vector2i(2, 0), "kept in a save")

func test_stop() -> void:
	for turn in 4:   # it looks at every side in turn
		var world := sim(); world.raid_t = 1e9; var f := world.fac; var o := Vector2i(20, 40); var built := f.add("stop", o, turn); var lay := func(kind: String, at: Vector2i, times: int, rot: int) -> Factory.B:   # as it lies when it looks to +y
			var v := Vector2(at) + Vector2(times, times) * 0.5 - Vector2(2, 2); v = v.rotated((turn - 1) * PI / 2.0); return f.add(kind, o + Vector2i((v + Vector2(2, 2) - Vector2(times, times) * 0.5).round()), posmod(rot + turn - 1, 4))
		var from: Factory.B = lay.call("crate", Vector2i(5, 1), 2, 0); lay.call("belt3", Vector2i(4, 1), 1, 2); from.inv = {plate = 390}; var wrong: Factory.B = lay.call("crate", Vector2i(-3, 2), 2, 0); lay.call("belt3", Vector2i(-1, 3), 1, 0); wrong.inv = {gear = 50}
		run(world, 60); var count: int = built.inv.get("plate", 0); ok(absi(count - 300) <= 10 and not built.inv.has("gear"), "looking to %d: %d in a minute, nothing from the right" % [turn, count]); from.inv = {}
		var out: Factory.B = lay.call("crate", Vector2i(-3, 0), 2, 0); lay.call("belt3", Vector2i(-1, 1), 1, 2); world.fac.remove(wrong); run(world, 40); count = out.inv.get("plate", 0); ok(absi(count - 200) <= 10, "%d out in 40 s" % count)
		built.inv = {}; built.filter = "gear"; f.set_filter(built, "gear"); from.inv = {plate = 50}; run(world, 10); ok(not built.inv.has("plate"), "only what it wants"); f.set_filter(built, ""); run(world, 10); ok(built.inv.get("plate", 0) + out.inv.get("plate", 0) > count, "anything")
	var s := sim(); var b := s.fac.add("stop", Vector2i(20, 40), 1); var nat := s.fac.nat; var k: int = Data.IDX.plate; ok(nat.give(b.id, k, 500) == 400 and nat.give(b.id, k, 5) == 0 and nat.fetch(b.id, Data.IDX.gear, 5) == 0 and nat.fetch(b.id, k, 150) == 150 and nat.fetch(b.id, -1, 1000) == 250 and b.inv.is_empty(), "no more than it has room for or has"); ok(nat.give(b.id, -4, 5) == 0 and nat.give(b.id, 9999, 5) == 0 and nat.give(77777, k, 5) == 0 and nat.give(b.id, k, -5) == 0 and nat.fetch(b.id, k, -5) == 0, "nonsense moves nothing")
	s.fac.add("belt1", Vector2i(30, 30), 0); s.fac.add("track", Vector2i(31, 30), 0); s.fac.at(Vector2i(30, 30)).item = "plate"; run(s, 3); ok(s.fac.at(Vector2i(30, 30)).item == "plate" and s.fac.nat.belt_count() == 1, "a stream that ends at a track holds its goods")

func test_chariot_goods() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; var f := s.fac; ok(id > 0, "a chariot"); if not id: return
	s.request(1, "chariot_cart", [id, 1]); ok(c.of(id).carts == 2, "two carts"); var from := f.add("crate", Vector2i(17, 37), 0); from.inv = {plate = 2000}; f.add("belt3", Vector2i(16, 37), 2); f.add("belt3", Vector2i(41, 37), 2); var to := f.add("crate", Vector2i(39, 37), 0)
	s.request(1, "stop_set", [q[4].id, "Bethel", 0, "plate"]); s.request(1, "stop_set", [q[5].id, "Shiloh", 1, ""]); s.request(1, "chariot_orders", [id, [[q[4].id, 0, 0], [q[5].id, 1, 0]]]); var got := 0; var bad := 0; var most := 0
	for i in 180:
		run(s, 10); var here: int = c.of(id).load.get("plate", 0); most = maxi(most, here); var sum: int = got + here; for b: Factory.B in f.all.values():
			if Factory.beltlike(b): sum += int(b.item == "plate")
			elif b.type in ["crate", "stop"]: sum += int(b.inv.get("plate", 0))
		if sum != 2000: bad += 1
		if to.inv.get("plate", 0) > 200: got += to.inv.plate; to.inv = {}
	ok(bad == 0, "nothing appears or vanishes"); ok(got + to.inv.get("plate", 0) > 1500, "%d arrived" % (got + to.inv.get("plate", 0))); ok(most == 400, "full carts hold %d" % most)
	ok(s.stats.get("lost", 0) == 0, "and nothing was broken")

## A loop of 50 x 20 with a siding for the stop where they load, and lamps at the points: what 1 and 2 chariots carry in half an hour. That makes three
## blocks with room for one, so for 3 chariots there are two more lamps on the rest of the loop: with every block taken nobody could move.
func test_chariot_siding() -> void:
	var sums := []
	for turn in 4:
		var count: int = [1, 2, 2, 3][turn]; var q := crew_(["A"]); var s: Sim = q[0]; var f := s.fac; s.credits = 1e6; var c = s.parts.chariots; var p: Sim.P = s.players[1]; for k in ["steel", "plate", "motor", "gear"]: s.storage[k] = 1000
		var way := range(10, 60).map(func(x): return Vector2i(x, 44)) + range(10, 60).map(func(x): return Vector2i(x, 63)) + range(45, 63).map(func(y): return Vector2i(10, y)) + range(45, 63).map(func(y): return Vector2i(59, y)) + range(20, 48).map(func(x): return Vector2i(x, 40)) + range(41, 44).map(func(y): return Vector2i(20, y)) + range(41, 44).map(func(y): return Vector2i(47, y))
		var lamps := [Vector2i(19, 44), Vector2i(21, 44), Vector2i(20, 43), Vector2i(46, 44), Vector2i(48, 44), Vector2i(47, 43)] + ([Vector2i(59, 54), Vector2i(10, 54)] if turn > 1 else [])
		for t: Vector2i in way: f.add("beacon" if t in lamps else "track", t, 0)
		var a := f.add("stop", Vector2i(32, 36), 1); var b := f.add("stop", Vector2i(33, 59), 1); run(s, 1.0)
		var got := 0; var here := 0; p.pos = s.terrain.at(a.center())
		for i in 1900:
			if c.list.size() < count and i % 5 == 0:
				s.request(1, "chariot_buy", [a.id])
				if c.list.size() > here: here += 1; var id: int = c.list[-1].id; s.request(1, "chariot_cart", [id, 1]); s.request(1, "stop_set", [a.id, "Bethel", 0, "plate"]); s.request(1, "stop_set", [b.id, "Shiloh", 1, ""]); s.request(1, "chariot_orders", [id, [[a.id, 0, 0], [b.id, 1, 0]]])
			a.inv = {plate = a.def.cap}; run(s, 1.0); if i >= 100: got += b.inv.get("plate", 0)
			b.inv = {}
		sums.append(got)
	ok(sums[0] > 5000 and sums[1] > sums[0] * 1.2 and sums[2] > sums[0] * 1.5 and sums[3] > sums[0] * 1.5, "more chariots carry more: %s" % [sums]); print("siding: ", sums)
func test_chariot_orders() -> void:
	var q := line(); var s: Sim = q[0]; var heard: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var a: int = q[4].id; var b: int = q[5].id; var e: Sim.Ent = s.ents[id]; ok(c.stops[a].name == "Bethel" and c.stops[b].name == "Shiloh" and c.of(id).name == "Jehu", "they have names"); ok(e.state == "idle", "it stands until it has a goal"); run(s, 5); ok(e.hopper == 0.0, "still")
	s.request(1, "chariot_orders", [id, [[a, 2, 5], [b, 2, 5]]]); var t := 0.0; while e.state == "idle" and t < 20.0: s.tick(); t += 0.1
	ok(absf(t - 5.0) <= 0.25, "leaves after %.1f s" % t); ok(told_(heard, "chariot_way").size() >= 1 and s.views.welcome(2).parts.chariots.ways.size() == 1, "all know its way"); t = 0.0; while c.of(id).at == 1 and t < 60.0: s.tick(); t += 0.1
	ok(t < 30.0 and absf(e.pos.x - 89.0) < 6.0, "there and on again after %.1f s" % t); var way: Array = told_(heard, "chariot_way")[-1][1]; ok(way[0] == id and way[1] == 1 and way[3] is Vector2i and way[4] is PackedByteArray and way[2] == int(e.t) and way[5] == -1.0, "the message: %s" % [way.slice(0, 4)])
	var many := range(20).map(func(i): return [a if i % 2 else b, 2, 500]) + [[12345, 0, 0]]; s.request(1, "chariot_orders", [id, many]); ok(c.of(id).orders.size() == 12 and c.of(id).orders[0][2] == 120, "no more than 12, none too long"); s.request(1, "chariot_orders", [id, [[a, 7, 0], "x", [a], [b, 1, 0], [777, 0, 0]]]); ok(c.of(id).orders == [[b, 1, 5]], "nonsense is left out: %s" % [c.of(id).orders])
	# no way, and a stop that is taken down
	var gap := s.fac.at(Vector2i(30, 40)); run(s, 20); s.request(1, "chariot_orders", [id, [[a, 2, 5]]]); while absf(e.pos.x - 60.0) < 20.0 or e.hopper > 0.0: s.tick()
	run(s, 10); s.construction.destroy(gap); s.request(1, "chariot_orders", [id, [[b if e.pos.x < 60.0 else a, 2, 5]]]); run(s, 4); ok(c.of(id).say == "No way to Shiloh" and e.state == "wait", "it says so: %s" % c.of(id).say); heard.clear(); s.request(1, "chariot_orders", [id, [[a, 2, 5], [b, 2, 5]]]); s.request(1, "remove", [b]); run(s, 1.1); ok(c.of(id).orders == [[a, 2, 5]] and not c.stops.has(b), "a stop that is gone leaves the list"); run(s, 1); ok(c.of(id).say == "", "nothing to complain of: %s" % c.of(id).say)
	s.request(1, "chariot_name", [id, "  Old\nBess "]); ok(c.of(id).name == "OldBess", "a name: %s" % c.of(id).name); s.request(1, "chariot_name", [id, " "]); s.request(1, "chariot_name", [id, 7]); ok(c.of(id).name == "OldBess", "or none"); s.request(1, "stop_set", [a, "", 5, "nothing"]); ok(c.stops[a].name == "Bethel" and c.stops[a].mode == 0 and c.stops[a].item == "", "a stop bears nonsense")
	# two on one line, each where the other wants to go
	q = line(); s = q[0]; c = q[2]; s.request(1, "chariot_orders", [q[3], [[q[4].id, 2, 120]]]); s.request(1, "build", ["beacon", Vector2i(30, 40), 0]); run(s, 1); s.players[1].pos = s.terrain.at(Vector2(80, 88)); s.request(1, "chariot_buy", [q[5].id]); ok(c.list.size() == 2 and c.list[1].name == "Bidkar", "a second one")
	s.request(1, "chariot_orders", [c.list[0].id, [[q[5].id, 2, 5]]]); s.request(1, "chariot_orders", [c.list[1].id, [[q[4].id, 2, 5]]]); run(s, 15); ok(c.list[0].say == "Waiting for Bidkar" and c.list[1].say == "Waiting for Jehu" and s.ents[c.list[0].id].state == "wait", "they say for whom: %s, %s" % [c.list[0].say, c.list[1].say])
	ok(c.state().c[0] == [c.list[0].id, "Jehu", {}, [[q[5].id, 2, 5]], 0, "Waiting for Bidkar", 0] and c.state().s[q[4].id] == ["Bethel", 0, ""], "what all are told"); var from := [0, 1].map(func(i): return s.ents[c.list[i].id].pos.x); run(s, 120); ok([0, 1].all(func(i): return absf(s.ents[c.list[i].id].pos.x - from[1 - i]) < 12.0), "and one passes over the other")

## Four chariots on the line: [sim, chariots, their ids, stop, stop]
func four() -> Array:
	var q := line(); var s: Sim = q[0]; var c = q[2]; for x in [20, 30, 40]: s.request(1, "build", ["beacon", Vector2i(x, 40), 0])   # room for one between two lamps
	run(s, 1.0)
	for x in [28, 38, 48]: ok(s.fac.rails.put(s.next_ent, x, 40, 1), "room at %d" % x); c._add(c.free_name(Data.CHARIOT_NAMES, c._names(c.list)), 1)
	return [s, c, c.list.map(func(v): return v.id), q[4], q[5]]
## Whether all of these hold the same orders, each their own copy.
func alike(c, ids: Array) -> bool:
	var first: Array = c.of(ids[0]).orders
	return ids.all(func(i): return c.of(i).orders == first and (i == ids[0] or not is_same(c.of(i).orders, first)))
func test_chariot_share() -> void:
	var q := four(); var s: Sim = q[0]; var c = q[1]; var ids: Array = q[2]; var a: int = q[3].id; var b: int = q[4].id; var x: int = ids[0]; var y: int = ids[1]; var z: int = ids[2]; var w: int = ids[3]
	var withs := func() -> Array: return ids.map(func(i): return c.of(i).with)
	s.request(1, "chariot_orders", [x, [[a, 2, 5], [b, 2, 30]]]); s.request(1, "chariot_copy", [y, x, false]); ok(c.of(y).orders == c.of(x).orders and not is_same(c.of(y).orders, c.of(x).orders) and withs.call() == [0, 0, 0, 0], "a copy: %s" % [c.of(y).orders])
	s.request(1, "chariot_orders", [x, [[a, 2, 7]]]); ok(c.of(y).orders.size() == 2, "and it stays as it was taken")
	# shared: one list, changed through any of them
	s.request(1, "chariot_copy", [y, x, true]); ok(withs.call() == [1, 1, 0, 0] and alike(c, [x, y]) and c.of(y).orders == [[a, 2, 7]], "shared: %s" % [withs.call()]); s.request(1, "chariot_copy", [y, x, true]); s.request(1, "chariot_copy", [x, y, true]); ok(withs.call() == [1, 1, 0, 0], "with whom one shares already nothing changes")
	s.request(1, "chariot_orders", [w, [[b, 2, 9]]]); s.request(1, "chariot_copy", [z, w, true]); ok(withs.call() == [1, 1, 2, 2] and alike(c, [z, w]), "a second number: %s" % [withs.call()])
	s.request(1, "chariot_orders", [y, [[b, 2, 10], [a, 2, 10]]]); ok(alike(c, [x, y]) and c.of(x).orders == [[b, 2, 10], [a, 2, 10]] and c.of(z).orders == [[b, 2, 9]], "changed for all of the group, and nobody else")
	# each keeps going where it was going
	c.of(x).at = 1; c.of(y).at = 0; s.request(1, "chariot_orders", [x, [[a, 2, 10], [b, 2, 10]]]); ok(c.of(x).at == 0 and c.of(y).at == 1, "each to its own stop: %d %d" % [c.of(x).at, c.of(y).at])
	s.request(1, "chariot_copy", [y, z, false]); ok(alike(c, [x, y]) and c.of(x).orders == c.of(z).orders and withs.call() == [1, 1, 2, 2], "a copy into one of a group changes the group's")
	# leaving, and the smallest number that is free
	s.request(1, "chariot_own", [x]); ok(withs.call() == [0, 0, 2, 2] and c.of(x).orders == [[b, 2, 9]] and c.of(y).orders == [[b, 2, 9]], "a group of one is none: %s" % [withs.call()])
	s.request(1, "chariot_copy", [x, y, true]); ok(withs.call() == [1, 1, 2, 2], "the free number: %s" % [withs.call()])
	s.request(1, "chariot_copy", [x, z, true]); ok(withs.call() == [2, 0, 2, 2], "from one group into another: %s" % [withs.call()])
	s.request(1, "chariot_own", [y]); ok(withs.call() == [2, 0, 2, 2], "alone already")
	# nonsense
	var had := [withs.call(), ids.map(func(i): return c.of(i).orders.duplicate(true))]
	for bad in [[y, y, true], [y, y, false], [y, 999, true], [999, x, true], [y, "x", true], [y, x, 1], [y, x, null], [y, x]]: s.request(1, "chariot_copy", bad)
	s.request(1, "chariot_own", [999]); s.request(1, "chariot_own", []); ok(had == [withs.call(), ids.map(func(i): return c.of(i).orders)], "nothing came of it: %s" % [withs.call()])
	# a stop that is taken down leaves all of their lists, and they stay one
	s.request(1, "chariot_orders", [x, [[a, 2, 5], [b, 2, 5]]]); s.request(1, "remove", [b]); run(s, 1.1); ok(alike(c, [x, z, w]) and c.of(x).orders == [[a, 2, 5]], "without the stop: %s" % [c.of(x).orders])
	# kept in a save, and told to all
	ok(c.state().c[0][6] == 2, "all are told"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var k = t.parts.chariots; ok(k.list.size() == 4 and k.list.map(func(v): return v.with) == [2, 0, 2, 2] and alike(k, [k.list[0].id, k.list[2].id, k.list[3].id]), "after a save: %s" % [k.list.map(func(v): return v.with)])
	# sent away, one by one
	s.request(1, "chariot_away", [w]); ok(c.of(x).with == 2 and c.of(z).with == 2, "two are a group"); s.request(1, "chariot_away", [z]); ok(c.of(x).with == 0, "one is none")
## A save that claims what cannot be.
func test_chariot_share_save() -> void:
	var q := four(); var s: Sim = q[0]; var ids: Array = q[2]; var a: int = q[3].id; var b: int = q[4].id
	for i in 4: s.request(1, "chariot_orders", [ids[i], [[a, 2, 5 + i * 5]] if i % 2 == 0 else [[b, 2, 5 + i * 5], [a, 2, 5]]])
	var load_ := func(w: Array) -> Array:
		var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); for i in 4: var result: Array = d.parts.chariots.c[i]; if w[i] is String and w[i] == "none": result.resize(10) else: result[10] = w[i]
		var k = Sim.from_save(d).parts.chariots; return [k.list.map(func(v): return v.with), k.list.map(func(v): return v.orders), k]
	var r: Array = load_.call(["none", "none", "none", "none"]); ok(r[0] == [0, 0, 0, 0] and r[1][1].size() == 2, "a save from before: %s" % [r[0]])
	r = load_.call(["x", -3, 1.5, null]); ok(r[0] == [0, 0, 0, 0], "nonsense: %s" % [r[0]])
	r = load_.call([7, 4, 4, 9]); ok(r[0] == [0, 4, 4, 0], "a number that only one has is none: %s" % [r[0]]); ok(r[1][2] == r[1][1] and not is_same(r[1][2], r[1][1]) and r[1][1].size() == 2 and r[2].list[2].at < 2, "the first one's orders count: %s" % [r[1]])
	r = load_.call([1, 2, 1, 2]); ok(r[1][2] == r[1][0] and r[1][3] == r[1][1] and r[1][0] != r[1][1], "each group by itself")

func test_chariot_buy() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var told: Array = q[1]; var c = s.parts.chariots; var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(50, 86)); rail(s, Vector2i(10, 40), Vector2i(49, 40)); var heard := Probe_.new(); s.add_part("probe", heard)
	var b := s.fac.add("stop", Vector2i(12, 36), 1); s.credits = 9000; s.techs.erase("chariots"); s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty(), "not before the technology"); s.techs.chariots = true; p.pos = s.terrain.at(Vector2(28, 200)); s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty() and toasts_(told).back().begins_with("Go to the chariot stop"), "somebody has to stand there")
	p.pos = s.terrain.at(Vector2(28, 86)); var had := s.storage.duplicate(); s.request(1, "chariot_buy", [b.id]); ok(c.list.size() == 1, "bought"); var spent := {}; for k in had: if had[k] != s.storage[k]: spent[k] = had[k] - s.storage[k]
	ok(spent == {steel = 25, plate = 5, motor = 8, gear = 10} and s.credits == 5000.0, "for exactly %s and %d" % [spent, 9000 - s.credits]); ok(heard.told.has(["chariot_bought", "A", ["Jehu"]]), "told"); s.request(1, "chariot_buy", [b.id]); ok(c.list.size() == 1 and s.credits == 5000.0, "the track is taken: %s" % toasts_(told).back())
	ok(toasts_(told).back() == "The track is taken. Split it with a signal lamp", "and what helps: %s" % toasts_(told).back())
	var id: int = c.list[0].id; c.of(id).load = {plate = 150, gear = 40}; s.request(1, "chariot_cart", [id, 1]); s.request(1, "chariot_cart", [id, 1]); s.request(1, "chariot_cart", [id, 1]); s.request(1, "chariot_cart", [id, 1]); ok(c.of(id).carts == 4 and had.steel - s.storage.steel == 40, "4 carts at most"); c.of(id).load = {plate = 390}; for i in 5: s.request(1, "chariot_cart", [id, -1])
	ok(c.of(id).carts == 1 and c.of(id).load == {plate = 200} and s.storage.plate == had.plate - 5 + 190 and s.storage.steel == had.steel - 25, "what has no room goes into the stores: %s" % c.of(id).load)
	s.request(1, "chariot_away", [id]); ok(c.list.is_empty() and not s.ents.has(id) and s.storage.steel == had.steel and s.storage.motor == had.motor and s.storage.gear == had.gear and s.storage.plate == had.plate + 390 and s.credits == 5000.0, "sent away: materials and load are back"); ok(toasts_(told).back() == "A sent Jehu away", "by whom: %s" % toasts_(told).back()); ok(told_(told, "chariot_gone")[-1][1] == [id] and s.fac.rails.row(id).is_empty(), "and it is gone")
	# the curse Toil: half as much again, for a cart and a tile of track as well. Taken apart it gives back the usual price
	var toil := Mods_.new(); toil.m = {build_cost = 1.5}; s.add_part("toil", toil); s.credits = 9000.0; had = s.storage.duplicate(); s.request(1, "chariot_buy", [b.id]); id = c.list[0].id; s.request(1, "chariot_cart", [id, 1])
	spent = {}; for k in had: if had[k] != s.storage[k]: spent[k] = had[k] - s.storage[k]
	ok(spent == {steel = 46, plate = 16, motor = 12, gear = 15} and s.credits == 5000.0, "dearer by half: %s" % spent); s.request(1, "chariot_away", [id]); ok(had.steel - s.storage.steel == 16 and had.motor - s.storage.motor == 4, "and only the usual price comes back")
	@warning_ignore("integer_division")
	had = s.storage.duplicate(); s.request(1, "line", ["track", range(4).map(func(i): return [Vector2i(20 + i, 44), 0])]); for k: String in Data.BUILDINGS.track.cost: var count := 4 / Data.BUILDINGS.track.cost.size(); ok(had[k] - s.storage[k] == count * ceili(1.5 * Data.BUILDINGS.track.cost[k]), "four tiles: %d %s" % [had[k] - s.storage[k], k])
	s.parts.erase("toil"); s.mods_changed()
	# sixteen, each on a track of its own
	s.credits = 1e9; for k in s.storage: s.storage[k] = 100000
	for i in 17: s.fac.add("stop", Vector2i(-60 + i * 7, -60), 1); for y in 14: s.fac.add("track", Vector2i(-59 + i * 7, -56 + y), 0)
	for b2: Factory.B in s.fac.machines.duplicate(): if b2.kind == "stop" and b2 != b: p.pos = s.terrain.at(b2.center()); s.request(1, "chariot_buy", [b2.id])
	ok(c.list.size() == Data.CHARIOT.max, "%d at most" % c.list.size()); var names := {}; for k in c.list: names[k.name] = true
	ok(names.size() == 16, "all have names of their own"); ok(c.free_name(Data.CHARIOT_NAMES, Data.CHARIOT_NAMES) == "Jehu II" and c.free_name(Data.CHARIOT_NAMES, Data.CHARIOT_NAMES + Data.CHARIOT_NAMES.map(func(count): return count + " II")) == "Jehu III", "and there are more")

## Why there is no room, and how much it takes. That another one stands further along is no lack of track.
func test_chariot_room() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var heard: Array = q[1]; var c = s.parts.chariots; s.credits = 1e6; s.techs.chariots = true; s.players[1].pos = s.terrain.at(Vector2(28, 86)); var b := s.fac.add("stop", Vector2i(12, 36), 1); var t := Vector2i(14, 40); var count: int = Data.CHARIOT.tiles   # the tile before the stop is the first one
	for i in count - 1: s.fac.add("track", t + Vector2i(i, 0), 0)
	s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty() and toasts_(heard).back() == "Track too short: %d tiles to one side" % count, "one too few: %s" % toasts_(heard).back())
	s.fac.add("track", t + Vector2i(count - 1, 0), 0); s.request(1, "chariot_buy", [b.id]); ok(c.list.size() == 1, "%d are enough" % count)
	if c.list: s.request(1, "chariot_away", [c.list[0].id])
	s.fac.remove(s.fac.at(t + Vector2i(2, 0))); s.fac.add("beacon", t + Vector2i(2, 0), 0); for i in 12: s.fac.add("track", t + Vector2i(count + i, 0), 0)
	ok(s.fac.rails.put(777, t.x + 14, t.y, 1), "another one behind the lamp"); s.request(1, "chariot_buy", [b.id]); ok(c.list.is_empty() and toasts_(heard).back().begins_with("The track is taken"), "in the way: %s" % toasts_(heard).back())

## Where chariots meet serpents that swallow and friends who have fallen.
func test_chariot_jonah() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.gear = {}; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var jonah: Part = s.parts.jonah; b.pos = s.terrain.at(Vector2(300, -300)); var o := meadow(s, 40); if o == Vector2i.MAX: ok(false, "a meadow, where serpents come"); return
	for x in 40: s.fac.add("track", o + Vector2i(x, 0), 0)
	s.request(1, "chariot_away", [id]); c.take({c = [["Jehu", 2, {}, [], 0, 0.0, o, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0]), 17.0]], s = {}}); id = c.list[0].id; var e: Sim.Ent = s.ents[id]; run(s, 1.0); a.pos = s.terrain.at(e.pos + Vector2(0, 3))
	for seat in [0, 8]:   # on a cart, and at the reins
		c.list[0].low = 0.0; s.request(1, "chariot_ride", [id, seat]); var worm := serpent(s, e.pos + Vector2(3, 0)); s.jaws.bite(worm); s.ents.erase(worm.id)
		ok(not s.afoot(a) and a.on == id and a.seat == seat and a.hp == 100.0 and jonah.bites == 0 and jonah._full.is_empty() and jonah._asked.is_empty(), "seat %d: neither bitten nor swallowed" % seat); ok(c.list[0].low == 60.0, "but its fire burns low")
	s.request(1, "leave_seat", []); run(s, 5.0); a.pos = s.terrain.at(e.pos + Vector2(0, 3)); var w := serpent(s, e.pos + Vector2(3, 0)); s.jaws.bite(w); ok(s.seats.in_belly(a) and a.on == w.id, "beside it one is on foot, and swallowed")
	# from in there nothing reaches a chariot, nor does it reach in
	s.request(1, "chariot_ride", [id, 0]); ok(a.on == w.id, "nobody climbs out of a belly onto it"); c.list[0].low = 0.0; e.hopper = 9.0; s.request(1, "chariot_hit", [id, true]); ok(a.on == w.id and not c._thrown.has(1), "nor is thrown in there"); e.hopper = 0.0
	jonah.out(w.id, "wound"); ok(a.on == 0, "out again"); s.ents.erase(w.id)
	# somebody lies on the track
	var lies := Vector2(o) * 2.0 + Vector2(41, 1); b.pos = s.terrain.at(lies); a.pos = s.terrain.at(lies + Vector2(0, 9)); s.harm.kill_player(b); ok(s.parts.lazarus.bodies.has(2) and b.p2().distance_to(lies) < 0.1, "a body on the track"); c.list[0].low = 0.0; s.fac.rails.send(id, o.x + 36, o.y); var at := b.pos; var met := false
	for i in 400: s.tick(); if e.hopper > 1.0 and e.pos.distance_to(b.p2()) < 3.0: met = true; s.request(2, "chariot_hit", [id, true]); s.request(2, "chariot_ride", [id, 0])
	ok(met and e.pos.x > lies.x + 25.0 and c.list[0].there, "it goes on to where it was sent: %s" % e.pos); ok(b.pos == at and b.on == 0 and s.parts.lazarus.bodies.has(2) and not c._thrown.has(2), "and the body lies where it lay")
	# with a friend on the shoulder nobody climbs on, and nobody lifts who sits there
	a.pos = at; s.request(1, "bear", [2]); ok(b.on == -1, "on the shoulder"); a.pos = s.terrain.at(e.pos + Vector2(0, 3)); s.request(1, "chariot_ride", [id, 0]); ok(a.on == 0 and b.on == -1, "set them down first"); s.request(1, "set_down", [a.pos]); b.dead = 0.0; b.hp = 100.0; s.parts.lazarus.risen(b)
	s.request(1, "chariot_ride", [id, 0]); b.pos = a.pos; s.request(2, "lift", [1]); ok(a.on == id, "whoever sits is not lifted")
	# falls aboard, from whatever it may be
	s.harm.kill_player(a); ok(a.on == 0 and s.seats.held_by(id).is_empty() and s.parts.lazarus.bodies.has(1) and s.fac.at(Factory.tile(a.pos)) == null and a.p2().distance_to(e.pos) < 14.0 and absf(a.pos.y - s.terrain.height(a.pos.x, a.pos.z)) < 0.01, "lies beside it, on the ground: %s" % a.pos)

## Where chariots and the land meet.
func test_chariot_land() -> void:
	var q := line(["A"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var l: Land = s.parts.land; var a: Factory.B = q[4]; ok(l.level() == s.terrain.level, "one height of the water for tracks and streams: %f %f" % [l.level(), s.terrain.level])
	ok(Factory._air(a) == 0.0 and Factory._air(s.fac.at(Vector2i(20, 40))) == 0.0, "neither a stop nor a track smokes"); ok(Factory._air(s.fac.add("smelter", Vector2i(60, 60), 0)) > 0.0, "but a furnace")
	l.fix(0.0); ok(l._streams().is_empty(), "no thorns on a track"); var b := s.fac.add("belt1", Vector2i(20, 50), 0); ok(Array(l._streams()) == [b.id], "but on the stream beside it"); ok(s.fac.nat.felt(a.id) == Vector2(1, 0), "withered land makes no stop faster")
	# whatever holds a stop holds its goods, and it goes on where it was
	a.inv = {plate = 300}; s.fac.hinder(a.id, "x", 0.0); s.request(1, "chariot_orders", [id, [[a.id, 0, 5], [q[5].id, 1, 5]]]); var car: Dictionary = c.list[0]; run(s, 8.0); ok(car.there and car.load.is_empty(), "it stands there and gets nothing: %s" % [car.load])
	s.fac.hinder(a.id, "x", 0.5); run(s, 2.0); var half: int = car.load.get("plate", 0); ok(absf(half - Data.CHARIOT.load) <= 2.0, "half as fast: %d in 2 s" % half); s.fac.hinder(a.id, "x", 1.0); run(s, 1.0); ok(absf(car.load.plate - half - Data.CHARIOT.load) <= 2.0, "and as ever: %d in 1 s" % (car.load.plate - half))

func test_chariot_thrown() -> void:
	var q := line(); var s: Sim = q[0]; var told: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var e: Sim.Ent = s.ents[id]; var heard := Probe_.new(); s.add_part("probe", heard); var before := func() -> void: b.pos = s.terrain.at(e.pos + Vector2(4, 0)); told.clear(); heard.told.clear()
	var hits := func() -> Array: return toasts_(told).filter(func(t): return "taken by" in t or "did not stop for" in t)
	before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "one that stands throws nobody"); s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); run(s, 6); ok(e.hopper > 3.0, "under way: %.1f" % e.hopper)
	before.call(); s.request(2, "chariot_hit", [id, false]); ok(hits.call().is_empty(), "pushed aside is not thrown"); s.request(2, "chariot_hit", [id, true]); ok(hits.call() == ["The chariot did not stop for B"] and told_(told, "toast")[-1][2] == 0 and heard.told == [["run_over", "Jehu", ["B"]]], "told to all: %s" % [heard.told]); ok(b.hp == Data.PLAYER_HP and b.dead <= 0.0, "unhurt")
	run(s, 1); before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "not twice within 3 s"); ok(c.spared(0.0, 2.3) and not c.spared(0.0, 2.5), "a line that hurries one message costs nobody their name"); run(s, 2.5); before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().size() == 1, "but later")
	# never again and again without a break, whoever does it
	run(s, 30); var when := []; for i in 300: s.tick(); if e.hopper > 1.0: before.call(); s.request(2, "chariot_hit", [id, true]); if hits.call(): when.append(s.time)
	var chain := 0.0; var worst := 0.0; for i in range(1, when.size()): chain = chain + when[i] - when[i - 1] if when[i] - when[i - 1] < Data.CARRY.rest else 0.0; worst = maxf(worst, chain)
	ok(when.size() > 2 and worst <= Data.CARRY.most + 0.01, "at most %.1f s in a row, %d throws" % [worst, when.size()]); run(s, 40); while e.hopper < 3.0: s.tick()
	for no in ["fair", "rule", "seat", "far", "dead"]:
		run(s, 8); while e.hopper < 3.0: s.tick()
		before.call(); match no:
			"fair": b.fair = false
			"rule": s.rules.pranks = false
			"seat": ok(s.seats.hold(b, id, 0), "a seat")
			"far": b.pos += Vector3(0, 0, 40)
			"dead": b.dead = 5.0
		s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "refused: " + no); b.fair = true; s.rules.pranks = true; s.seats.let_go(b); b.dead = 0.0
	s.request(2, "chariot_hit", ["x"]); s.request(2, "chariot_hit", [999, true]); s.request(2, "chariot_hit", [id, 3])
	s.request(1, "chariot_orders", [id, []]); run(s, 8); a.pos = s.terrain.at(e.pos); s.request(1, "chariot_ride", [id, 8]); ok(a.on == id and a.seat == 8, "at the reins"); s.request(1, "chariot_pull", [id, 1.0, 0]); run(s, 1.5); if e.hopper < 1.0: s.request(1, "chariot_pull", [id, -1.0, 0]); run(s, 4); s.request(1, "chariot_pull", [id, 1.0, 0]); run(s, 1.5)
	ok(e.hopper > 1.0 and e.state == "ride", "drives by the reins: %.1f %s" % [e.hopper, e.state]); before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call() == ["B was taken by A's chariot"] and heard.told == [["run_over", "A", ["B"]]], "by name: %s" % [hits.call()])
	run(s, 14); a.fair = false; before.call(); s.request(2, "chariot_hit", [id, true]); ok(hits.call().is_empty(), "who opted out drives nobody down")

## What the screen offers and asks for has to be what the rules know.
func test_chariot_ghost() -> void:
	var row := func(x: int) -> Array: return range(7).map(func(i): return [Vector2i(x + i, 10), 0])
	ok(Data.line_cost("track", row.call(10), Data.BUILDINGS.track.cost) == {steel = 4, plate = 3}, "seven tiles from an even one"); ok(Data.line_cost("track", row.call(11), Data.BUILDINGS.track.cost) == {steel = 3, plate = 4}, "and from an odd one")
	ok(Data.line_cost("belt1", row.call(10), {plate = 2}) == {plate = 14}, "anything else costs the same everywhere")
	var q := line(); var c = q[2]; var find := RegEx.create_from_string("(?:_ask|act|send|climb)\\(\"((?:chariot|stop)_\\w+)\""); var asked := {}
	for m in find.search_all(FileAccess.get_file_as_string("res://scripts/client/features/chariots.gd")): asked[m.get_string(1)] = true
	for a in asked: ok(c.request(q[0].players[1], a, [q[3], null, null, null]), "the rules answer %s" % a)
	var rails := NativeRails.new(); for m in 16:
		var has := []; rails.lay(0, 0, false); for h in 4: has.append(m >> h & 1 == 1); var d: Vector2i = Factory.DIRS[h]; if has[h]: rails.lay(d.x, d.y, false)
		ok(Factory.track_shape(has) == rails.shape(0, 0), "joined %s it lies as %s" % [has, rails.shape(0, 0)]); rails = NativeRails.new()
	ok(asked.size() == 11, "all eleven are asked for on screen: %s" % [asked.keys()])
	ok(Wire.KINDS.slice(0, 7) == ["harvester", "thopter", "worm", "enemy", "guard", "wreck", "airlifter"] and Wire.KINDS.has("chariot"), "old kinds keep their number")

## Open ground, dry and level enough for so many tiles to the east.
func meadow(s: Sim, count: int) -> Vector2i:
	for i in 6000:
		var o := Vector2i(Vector2.from_angle(i * 2.4) * (90.0 + i * 0.05)); var good := true
		for x in count: var u := o + Vector2i(x, 0); var p := Vector2(u) * 2.0 + Vector2.ONE; if s.terrain.is_rock(p.x, p.y) or s.fac.can_place("track", u) != "" or absf(s.terrain.height(p.x + 2.0, p.y) - s.terrain.height(p.x, p.y)) > 0.6: good = false; break
		if good: return o
	return Vector2i.MAX
func test_chariot_wrath() -> void:
	var q := line(); var s: Sim = q[0]; var told: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(300, -300))
	var e: Sim.Ent = s.ents[id]; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 120]]]); var enemy := s.spawn("enemy", Vector2(61, 81), "raider"); enemy.maxhp = 500.0; enemy.hp = 500.0; for i in 200: enemy.pos = Vector2(61, 81); enemy.state = "stagger"; enemy.t = 0.0; s.tick()
	ok(e.pos.x > 70.0 and enemy.hp == 300.0, "a raider in its way has %.0f left" % enemy.hp); ok(s.serpents.noises().is_empty(), "no noise on the rock")
	var o := meadow(s, 40); ok(o != Vector2i.MAX, "a meadow"); if o == Vector2i.MAX: return
	for x in 40: s.fac.add("track", o + Vector2i(x, 0), 0)
	s.request(1, "chariot_away", [id]); var at := o + Vector2i(30, 0); var d: Array = [["Jehu", 2, {plate = 77}, [], 0, 0.0, o, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0]), 17.0]]; c.take({c = d, s = {}}); id = c.list[0].id; e = s.ents[id]; run(s, 0.1); ok(c.of(id).load == {plate = 77} and s.serpents.noises().is_empty(), "it stands in the open, silent")
	s.fac.rails.send(id, at.x, at.y); run(s, 3); var ns := s.serpents.noises(); ok(ns.size() == 1 and ns[0][1] == Data.CHARIOT.noise and ns[0][2] == id and ns[0][0].distance_to(e.pos) < 1.0, "loud while it runs: %s" % [ns]); s.fac.rails.halt(id); run(s, 5); ok(s.serpents.noises().is_empty(), "and only then")
	var heard := Probe_.new(); s.add_part("probe", heard); var worm := s.serpents.spawn_worm(e.pos + Vector2(3, 0)); worm.pos = e.pos + Vector2(3, 0); told.clear(); s.jaws.bite(worm); s.ents.erase(worm.id); s.tick(); ok(e.state == "low" and "A serpent has bitten Jehu. It stands still for a minute" in toasts_(told) and heard.told.has(["chariot_bitten", "", ["Jehu"]]), "bitten: %s" % e.state); ok(c.of(id).say == "Bitten, 60 s left", c.of(id).say)
	run(s, 20); worm = s.serpents.spawn_worm(e.pos); worm.pos = e.pos; heard.told.clear(); s.jaws.bite(worm); s.ents.erase(worm.id); ok(heard.told.filter(func(h): return h[0] == "chariot_bitten").is_empty(), "not again while it is low"); var t := 20.1; while e.state == "low" and t < 90.0: s.tick(); t += 0.1
	ok(absf(t - 60.0) <= 0.25 and c.of(id).load == {plate = 77} and s.ents.has(id), "for %.1f s, with all it carried" % t)

func test_chariot_seats() -> void:
	var q := line(["A", "B", "C", "D", "E"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.request(1, "chariot_cart", [id, 1]); var e: Sim.Ent = s.ents[id]; for p: Sim.P in s.players.values(): p.pos = s.terrain.at(e.pos + Vector2(6, 2))
	for i in 4: s.request(i + 1, "chariot_ride", [id, i])
	ok(s.seats.held_by(id).size() == 4, "4 on two carts"); s.request(5, "chariot_ride", [id, 0]); s.request(5, "chariot_ride", [id, 4]); s.request(5, "chariot_ride", [id, -1]); s.request(5, "chariot_ride", [id, 99]); ok(s.players[5].on == 0, "no fifth"); var a: Vector3 = s.fac.rails.car(id, 1); ok(Vector2(s.players[1].pos.x, s.players[1].pos.z).distance_to(Vector2(a.x, a.y)) < 1.0 and s.players[1].pos.distance_to(s.players[3].pos) > 3.0, "each at their cart")
	s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); run(s, 6); s.players[5].pos = s.terrain.at(e.pos); s.request(5, "chariot_ride", [id, 8]); ok(e.hopper > 1.0 and s.players[5].on == 0, "nobody takes the reins while it runs"); ok(s.players[2].pos.distance_to(s.terrain.at(e.pos)) < 12.0, "they come with it"); while e.hopper > 0.0: s.tick()
	s.players[5].pos = s.terrain.at(e.pos + Vector2(0, 40)); s.request(5, "chariot_ride", [id, 8]); ok(s.players[5].on == 0, "nor from 40 m away"); s.players[5].pos = s.terrain.at(e.pos); s.request(5, "chariot_ride", [id, 8]); ok(s.players[5].on == id and s.players[5].seat == 8 and s.players[5].vehicle == 0 and e.driver == 0, "reins"); run(s, 8); ok(e.state == "ride" and e.hopper == 0.0, "it waits for them")
	s.request(2, "chariot_pull", [id, 1.0, 0]); run(s, 1); ok(e.hopper == 0.0, "only who has them"); s.request(5, "leave_seat", []); ok(s.players[5].on == 0, "let go"); var t := 0.0; while e.state != "go" and t < 9.0: s.tick(); t += 0.1
	ok(t < 3.0, "on with its orders after %.1f s" % t); s.request(1, "chariot_orders", [id, []]); run(s, 8); s.request(1, "chariot_cart", [id, -1]); ok(s.seats.held_by(id).size() == 2 and c.of(id).carts == 1, "a cart taken off sets its people down"); s.request(1, "chariot_away", [id]); ok(s.seats.held_by(id).is_empty() and s.players[1].on == 0 and s.players[1].pos.is_finite(), "and all, when it goes")

## Two that stand face to face for good: after a while one goes up in a whirlwind, passes over the other and comes down behind it, and both bring what they carry.
func test_chariot_whirlwind() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var f := s.fac; var c = s.parts.chariots; for x in range(10, 83): f.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(78, 36), 1); run(s, 1.0); var l := []; for x in [37, 55]: ok(f.rails.put(s.next_ent, x, 40, 2), "it stands at %d" % x); l.append(c._add("Jehu" if x == 37 else "Joram", 2))
	l[0].load = {gear = 33}; l[1].load = {plate = 44}; l[0].orders = [[b.id, 1, 0]]; l[1].orders = [[a.id, 1, 0]]; c._sync(); for x in [a, b]: c.stops[x.id].mode = 1
	var e: Sim.Ent = s.ents[l[0].id]; var o: Sim.Ent = s.ents[l[1].id]; run(s, 15); ok(e.state == "wait" and o.state == "wait" and l[0].say == "Waiting for Joram" and e.hopper == 0.0, "face to face: %s, %s" % [e.state, l[0].say])
	var count := 0; while count < 1200 and e.state != "fly" and o.state != "fly": s.tick(); count += 1
	if o.state == "fly": var h = l[0]; l[0] = l[1]; l[1] = h; h = e; e = o; o = h
	ok(e.state == "fly" and o.state == "wait" and absf(count * Data.TICK + 15.0 - Data.CHARIOT.whirl) < 12.0, "one goes up after %.0f s" % (count * Data.TICK + 15.0)); if e.state != "fly": return
	var at := e.pos; var rails := f.rails; run(s, 1.1); ok(rails.height(e.id, 0) > 5.0 and e.pos.distance_to(at) < 3.0, "up at once: %.1f m" % rails.height(e.id, 0)); ok(c.seat_at(e, 0).y > s.terrain.height(e.pos.x, e.pos.y) + 5.0, "with who sits on it"); ok(l[0].load.size() == 1 and l[0].say == "", "its load and no word of waiting: %s %s" % [l[0].load, l[0].say])
	s.players[2].pos = c.seat_at(e, 8) - Vector3(0, 6, 0); s.request(2, "chariot_ride", [e.id, 8]); s.request(2, "chariot_ride", [e.id, 0]); ok(s.players[2].on == 0, "nobody gets on up there"); ok(s.serpents.noises().all(func(r): return r[2] != e.id), "no serpent hears it")
	while e.pos.distance_to(o.pos) > 3.0 and count < 4000: s.tick(); count += 1
	ok(e.pos.distance_to(o.pos) <= 3.0 and e.state == "fly", "over the other one"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var k = t.parts.chariots; ok(k.list.size() == 2 and k.list.all(func(r): return t.fac.rails.height(r.id, 0) == 0.0) and t.ents[k.list[0].id].pos.distance_to(t.ents[k.list[1].id].pos) > 8.0, "a save has it on the track where it would come down")
	for w: Sim in [s, t]:
		for i in 1800: w.tick()
		ok(w.fac.nat.fetch(b.id, Data.IDX.gear, 99) == 33 and w.fac.nat.fetch(a.id, Data.IDX.plate, 99) == 44, "both arrive"); ok(w.parts.chariots.list.all(func(r): return w.fac.rails.height(r.id, 0) == 0.0 and r.load.is_empty()), "on the ground")
## Two blocks and two chariots, so there is no place to come down at first: who sits on a cart goes with it and gets off when they like, and a save
## in that moment loses nothing.
func test_chariot_without_place() -> void:
	var q := crew_(["A", "B", "C", "D"]); var s: Sim = q[0]; var f := s.fac; var c = s.parts.chariots; for x in range(10, 83): f.add("beacon" if x == 46 else "track", Vector2i(x, 40), 0)
	var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(78, 36), 1); run(s, 1.0); var l := []; for x in [28, 64]: ok(f.rails.put(s.next_ent, x, 40, 2), "it stands at %d" % x); l.append(c._add("Jehu" if x == 28 else "Joram", 2))
	l[0].load = {gear = 33}; l[1].load = {plate = 44}; l[0].orders = [[b.id, 1, 0]]; l[1].orders = [[a.id, 1, 0]]; c._sync(); for x in [a, b]: c.stops[x.id].mode = 1
	@warning_ignore("integer_division")
	for i in 4: s.players[i + 1].pos = c.seat_at(s.ents[l[i % 2].id], 2); s.request(i + 1, "chariot_ride", [l[i % 2].id, 2 + i / 2])
	ok(s.seats.held_by(l[0].id).size() == 2 and s.seats.held_by(l[1].id).size() == 2, "two on each"); var rails := f.rails; var count := 0; while count < 1200 and not l.any(func(r): return rails.hangs(r.id)): s.tick(); count += 1
	var up: int = 0 if rails.hangs(l[0].id) else 1; var id: int = l[up].id; ok(rails.hangs(id), "it goes up without a place"); if not rails.hangs(id): return
	var p: Sim.P = s.players[up + 1]; var o: Sim.P = s.players[2 - up]; run(s, 1.2); ok(rails.hangs(id) and s.seats.held_by(id).size() == 2 and s.seats.seat_pos(p).y > s.terrain.height(p.pos.x, p.pos.z) + 5.0, "up there with who sits on it"); s.request(up + 3, "leave_seat", []); ok(s.seats.held_by(id) == [p] and s.players[up + 3].hp == Data.PLAYER_HP, "one gets off up there")
	var kept: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(kept.parts.chariots.c[up][9] == true and kept.parts.chariots.c[1 - up][9] == false, "the save knows who hangs"); var t := Sim.from_save(kept); var k = t.parts.chariots; ok(k.list.size() == 2 and t.fac.rails.hangs(k.list[up].id) and k.list.map(func(r): return r.load) == l.map(func(r): return r.load), "and has it up again with its load")
	count = 0; while rails.up(id) and count < 1200: s.tick(); count += 1
	ok(count < 1200 and p.on == id and o.on == l[1 - up].id, "both riders come down with it after %.1f s" % (count * Data.TICK + 1.2)); s.request(up + 1, "leave_seat", []); ok(p.on == 0, "and get off")
	for w: Sim in [s, t]:
		for i in 1800: w.tick()
		ok(w.fac.nat.fetch(b.id, Data.IDX.gear, 99) == 33 and w.fac.nat.fetch(a.id, Data.IDX.plate, 99) == 44 and w.parts.chariots.list.size() == 2, "both arrive")
	var gone: Dictionary = kept.duplicate(true); gone.buildings = gone.buildings.filter(func(x): return x[1] != "track" or (x[2].x > 46) == (up == 0)); var y := Sim.from_save(gone); var have: Array = y.parts.chariots.list.map(func(r): return r.load)
	for r in [{load = kept.parts.chariots.c[0][2]}, {load = kept.parts.chariots.c[1][2]}]: var what: String = r.load.keys()[0]; ok(have.has(r.load) or y.storage.get(what, 0) - kept.storage.get(what, 0) >= r.load[what], "its track gone from the save: %s is on it elsewhere or in the stores" % what)
func test_chariot_save() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.request(1, "chariot_cart", [id, 1]); s.request(1, "stop_set", [q[4].id, "Nain", 0, "gear"]); s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5], [q[5].id, 1, 0]]]); c.of(id).load = {gear = 33}; s.fac.nat.give(q[4].id, Data.IDX.gear, 40); run(s, 13); var e: Sim.Ent = s.ents[id]; ok(e.hopper > 2.0, "on the way")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var k = t.parts.chariots; ok(k.list.size() == 1, "kept"); if k.list.is_empty(): return
	var h: Dictionary = k.list[0]; var f: Sim.Ent = t.ents[h.id]; ok(h.name == "Jehu" and h.carts == 2 and h.load == c.of(id).load and h.orders == c.of(id).orders and h.at == c.of(id).at and k.stops[q[4].id].name == "Nain" and k.stops[q[4].id].item == "gear", "as it was: %s" % [h]); ok(absf(t.fac.rails.row(h.id)[0] - s.fac.rails.row(id)[0]) < 0.1 and f.pos.distance_to(e.pos) < 0.1, "where it was"); ok(t.fac.nat.fetch(q[4].id, -1, 999) == s.fac.nat.fetch(q[4].id, -1, 999), "and what lies at the stop")
	for i in 400: t.tick()
	ok(f.pos.x > 80.0 or h.at == 0, "it arrives: %s" % f.pos); ok(s.to_save().parts.chariots.c[0].size() == 11, "eleven things of each")
	for junk in [{c = [5, [], ["x"]], s = 3}, {c = 7}, {}, {c = [["J", 99, {nothing = 5, gear = -3, plate = 1e9}, [[1, 2, 3], 4], 88, NAN, Vector2i(5, 5), PackedByteArray([0, 9, 200]), INF]], s = {"x": 1, 5: [1, 2]}}, {c = [[1, "a", 2, 3, 4, 5, 6, 7, 8]]}]: var x := sim(); x.parts.chariots.take(junk); for i in 20: x.tick()
	# its track is gone: it stands on what is nearest, or its goods go into the stores
	var had: Dictionary; var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.buildings = d.buildings.filter(func(b): return b[1] != "track" or b[2].x > 30); var y := Sim.from_save(d); ok(y.parts.chariots.list.size() == 1 and y.parts.chariots.list[0].load == c.of(id).load, "it found other track"); d = bytes_to_var(var_to_bytes(s.to_save())); had = d.storage.duplicate(); d.buildings = d.buildings.filter(func(b): return b[1] != "track"); y = Sim.from_save(d); ok(y.parts.chariots.list.is_empty() and y.storage.gear == had.gear + c.of(id).load.gear + 10 and y.storage.steel == had.steel + 30, "or it is taken apart: %d" % (y.storage.gear - had.gear))

func test_chariot_broken() -> void:
	var q := line(); var s: Sim = q[0]; var heard: Array = q[1]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e: Sim.Ent = s.ents[id]; c.of(id).load = {plate = 12}; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 120]]]); while e.hopper < 2.0: s.tick()
	var built := s.fac.at(Vector2i(floori(e.pos.x * 0.5), floori(e.pos.y * 0.5))); ok(built and built.type == "track", "under way"); heard.clear(); s.request(1, "remove", [built.id]); ok(s.fac.all.has(built.id) and toasts_(heard).back() == "Jehu stands on it", "nobody takes it from under a car")
	s.construction.hurt(built, 1000.0); ok(not s.fac.all.has(built.id), "a raider does"); run(s, 4); ok(e.hopper == 0.0 and e.state == "wait" and c.of(id).load == {plate = 12} and c.of(id).say == "No way to Shiloh", "it stands: %s %s" % [e.state, c.of(id)]); run(s, 5); s.players[1].pos = s.terrain.at(e.pos + Vector2(0, 8)); s.repair.mend_around(s.players[1]); ok(s.fac.at(built.pos) != null, "mended"); run(s, 5); built = s.fac.at(Vector2i(38, 40)); s.construction.hurt(built, 1000.0); run(s, 5); ok(e.hopper == 0.0 and e.pos.x < 76.0 and c.of(id).say == "No way to Shiloh", "nor does it run over a gap: %s" % e.pos); s.players[1].pos = s.terrain.at(Vector2(77, 90)); s.repair.mend_around(s.players[1]); run(s, 25); ok(absf(e.pos.x - 84.4) < 0.3 and e.hopper == 0.0 and c.of(id).say == "", "and it arrives: %s %s" % [e.pos, c.of(id).say])
	# a stop that raiders broke keeps its name and its place in the orders until it is mended
	s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5], [q[5].id, 2, 5]]]); s.request(1, "stop_set", [q[4].id, "Nain", 1, "plate"]); s.construction.hurt(q[4], 1e6); run(s, 3); ok(c.of(id).orders.size() == 2 and c.of(id).say == "Nain is broken", "it waits for the stop: %s" % c.of(id).say); s.players[1].pos = s.terrain.at(Vector2(30, 86)); s.repair.mend_around(s.players[1]); run(s, 1.5); var b := s.fac.at(Vector2i(12, 36)); ok(b and c.stops.has(b.id) and c.stops[b.id].name == "Nain" and c.stops[b.id].mode == 1 and b.filter == "plate" and c.of(id).orders[0][0] == b.id, "mended, it is the same"); run(s, 40); ok(b.inv.get("plate", 0) == 12, "and served")

## A serpent bites through the fire of a chariot, not through the track beneath it: nobody would come out there to mend that.
func test_chariot_bite() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Vector2(300, -300))
	var e: Sim.Ent = s.ents[id]; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 120]]]); while e.pos.x < 50.0: s.tick()
	var crate := s.fac.add("crate", Vector2i(floori(e.pos.x * 0.5), 42), 0); var count: int = s.fac.count.track; var worm := s.serpents.spawn_worm(e.pos); worm.pos = e.pos; s.jaws.bite(worm); s.jaws.bite(worm); s.ents.erase(worm.id)
	ok(s.fac.count.track == count and crate.hp < crate.maxhp, "%d of %d tiles left" % [s.fac.count.track, count]); run(s, 90); ok(absf(e.pos.x - 84.4) < 0.3 and c.of(id).say == "", "it arrives after that: %s %s" % [e.pos, c.of(id).say])

## Whatever is asked of one that stands on broken track, it goes on saying that there is no way.
func test_chariot_says() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e: Sim.Ent = s.ents[id]; var go := [[q[5].id, 2, 120]]; s.request(1, "chariot_orders", [id, go]); while e.hopper < 2.0: s.tick()
	s.construction.hurt(s.fac.at(Vector2i(floori(e.pos.x * 0.5), 40)), 1000.0); run(s, 4); ok(c.of(id).say == "No way to Shiloh", "broken: %s" % c.of(id).say)
	s.request(1, "chariot_orders", [id, [[q[4].id, 2, 5]]]); run(s, 1); ok(c.of(id).say == "No way to Bethel" and e.state == "wait", "with new orders: %s" % c.of(id).say)
	s.players[1].pos = s.terrain.at(e.pos); s.request(1, "chariot_ride", [id, 8]); run(s, 1); ok(s.players[1].on == id, "reins"); s.request(1, "leave_seat", []); run(s, 1); ok(c.of(id).say == "No way to Bethel" and e.state == "wait", "after the reins: %s" % c.of(id).say)
	s.request(1, "chariot_orders", [id, go]); s.players[1].pos = s.terrain.at(e.pos + Vector2(0, 8)); s.repair.mend_around(s.players[1]); run(s, 60); ok(absf(e.pos.x - 84.4) < 0.3 and c.of(id).say == "", "mended it goes: %s %s" % [e.pos, c.of(id).say])

## It says so for as long as it is true: a cart more is a new way for all who see it, but no way to where it should go.
func test_chariot_no_way() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e: Sim.Ent = s.ents[id]; var go := [[q[5].id, 2, 120]]; var gap := Vector2i(36, 40); s.fac.remove(s.fac.at(gap)); s.request(1, "chariot_orders", [id, go]); run(s, 40); ok(c.of(id).say == "No way to Shiloh" and e.hopper == 0.0, "cut off: %s" % c.of(id).say)
	s.players[1].pos = s.terrain.at(e.pos); s.request(1, "chariot_cart", [id, 1]); ok(c.of(id).carts == 2, "a cart more"); for i in 3: run(s, 5.0); ok(c.of(id).say == "No way to Shiloh" and e.state == "wait", "%d s later: %s, %s" % [i * 5 + 5, c.of(id).say, e.state])
	s.fac.add("track", gap, 0); run(s, 60); ok(absf(e.pos.x - 84.4) < 0.3 and c.of(id).say == "", "with track it goes: %s %s" % [e.pos, c.of(id).say])
	# bought and sent in the same tick
	s.request(1, "chariot_away", [id]); s.fac.remove(s.fac.at(gap)); s.credits = 1e6; s.players[1].pos = s.terrain.at(q[4].center()); s.request(1, "chariot_buy", [q[4].id]); ok(c.list.size() == 1, "another one"); if c.list.is_empty(): return
	id = c.list[0].id; s.request(1, "chariot_orders", [id, go]); run(s, 20); ok(c.of(id).say == "No way to Shiloh", "at once: %s" % c.of(id).say)

## Two that load side by side, nearer to each other than a chariot is long, and one far away that unloads.
func test_chariot_near_stops() -> void:
	for carts in [1, 4]:
		var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
		s.request(1, "build", ["stop", Vector2i(17, 36), 1]); run(s, 1.0); var near := s.fac.at(Vector2i(17, 36)); if near == null or near.type != "stop": ok(false, "a stop beside the first"); return
		var car: Dictionary = c.of(id); var far: Factory.B = q[5]; var been := {q[4].id: 0, near.id: 0, far.id: 0}; q[4].inv = {plate = 400}; near.inv = {gear = 400}; s.request(1, "stop_set", [far.id, "Shiloh", 1, ""])
		if carts > 1: s.request(1, "chariot_orders", [id, [[far.id, 2, 1]]]); run(s, 40)   # away from the end, so that there is track behind it
		s.players[1].pos = s.terrain.at(s.ents[id].pos); for i in carts - 1: s.request(1, "chariot_cart", [id, 1])
		ok(car.carts == carts, "%d carts" % car.carts); s.request(1, "chariot_orders", [id, [[q[4].id, 2, 3], [near.id, 2, 3], [far.id, 1, 1]]]); var was := false; var word := {}
		for i in 4000:
			run(s, 0.1); if car.there and not was: been[car.orders[car.at][0]] += 1
			was = car.there; if car.say: word[car.say] = true
		ok(been.values().min() >= 3 and been.values().max() - been.values().min() <= 1, "%d carts serve all three in turn: %s" % [carts, been.values()]); ok(word.is_empty(), "and nothing is wrong on the way: %s" % [word.keys()]); ok(far.inv.get("plate", 0) > 0 and far.inv.get("gear", 0) > 0, "from both to the third: %s" % [far.inv])

## A stop that is broken and mended again is the same stop, however quick they are.
func test_stop_mended() -> void:
	for i in 10:
		var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
		s.request(1, "stop_set", [q[4].id, "Nain", 1, "plate"]); s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); s.players[1].pos = s.terrain.at(Vector2(30, 86)); for k in i + 1: s.tick()
		s.construction.hurt(q[4], 1e6); s.tick(); s.repair.mend_around(s.players[1]); run(s, 1.2); var b := s.fac.at(Vector2i(12, 36)); var stop: Dictionary = c.stops.get(b.id, {}) if b else {}
		ok(stop.get("name") == "Nain" and stop.mode == 1 and stop.item == "plate" and b.filter == "plate" and c.stops.size() == 2 and c.of(id).orders == [[q[5].id, 2, 5], [b.id, 2, 5]], "%d ticks in: %s %s" % [i + 1, stop, c.of(id).orders])

## Until empty: until this stop has nothing more to give, or there is no room for it.
func test_chariot_empty() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.fac.nat.give(q[4].id, Data.IDX.plate, 400); s.request(1, "stop_set", [q[5].id, "Shiloh", 1, ""]); s.request(1, "chariot_orders", [id, [[q[4].id, 1, 5], [q[5].id, 1, 5]]]); run(s, 25)
	ok(c.of(id).at == 1 and s.ents[id].pos.x > 40.0, "full carts leave: %s %s" % [c.of(id).at, c.of(id).load]); run(s, 90); ok(q[4].inv.get("plate", 0) == 0, "and come for the rest: %s" % [q[4].inv])

## Where a lamp stood there is track first, and the lamp after it. Without the one there is nothing to stand on, so it waits.
func test_lamp_mended() -> void:
	var at := Vector2i(30, 40)
	for first in ["beacon", "track"]:
		var q := crew_(["A"]); var s: Sim = q[0]; s.players[1].pos = s.terrain.at(Vector2(60, 86)); rail(s, Vector2i(26, 40), Vector2i(34, 40)); s.request(1, "build", ["beacon", at, 0]); ok(s.fac.at(at).type == "beacon", "a lamp"); s.construction.hurt(s.fac.at(at), 1e4); s.construction.hurt(s.fac.at(at), 1e4); ok(s.fac.at(at) == null and s.ruins.size() == 2, "both gone"); if s.ruins[0][0] != first: s.ruins.reverse()
		var steel: int = s.storage.steel; s.storage.steel = 0; s.repair.mend_around(s.players[1]); ok(s.ruins.size() == 2, "%s first, no steel: %s" % [first, s.ruins]); s.storage.steel = steel; s.repair.mend_around(s.players[1]); ok(s.fac.at(at) != null and s.fac.at(at).type == "beacon" and s.ruins.is_empty(), "%s first: %s" % [first, s.ruins])

func test_chariot_names() -> void:
	var q := line(); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	s.request(1, "stop_set", [q[5].id, "Bethel", 0, ""]); ok(c.stops[q[5].id].name == "Bethel II", "a second one: %s" % c.stops[q[5].id].name); s.request(1, "stop_set", [q[5].id, "Bethel II", 0, ""]); ok(c.stops[q[5].id].name == "Bethel II", "its own name stays"); s.request(1, "stop_set", [q[4].id, "Beersheba of the well", 0, ""]); s.request(1, "stop_set", [q[5].id, "Beersheba of the well", 0, ""]); ok(c.stops[q[4].id].name != c.stops[q[5].id].name and c.stops[q[5].id].name.length() <= 20, "a long one: %s" % c.stops[q[5].id].name)
	for x in [21, 30, 39]: s.request(1, "build", ["beacon", Vector2i(x, 40), 0])
	c.take({c = [28, 37, 46].map(func(x): return ["Jehu", 1, {}, [], 0, 0.0, Vector2i(x, 40), PackedByteArray(), 0.0]), s = {}}); var names: Array = c.list.map(func(o): return o.name);
	ok(names == ["Jehu", "Jehu II", "Jehu III", "Jehu IV"], "out of a save: %s" % [names]); if names.size() < 4: return
	s.request(1, "chariot_name", [c.list[2].id, "Jehu"]); ok(c.list[2].name == "Jehu III", "nor by asking: %s" % c.list[2].name)
	s.request(1, "chariot_name", [c.list[2].id, "{use}[b]Ahab{} "]); ok(c.list[2].name == "usebAhab", "no marks that a line on screen would read: %s" % c.list[2].name); s.request(1, "stop_set", [q[4].id, "{0}Ai", 0, ""]); ok(c.stops[q[4].id].name == "0Ai", "nor in a stop's: %s" % c.stops[q[4].id].name)

class Rest_ extends Sim:
	var m := 1.0
	func mod(_key: String) -> float: return m
## While streams rest chariots do too, and nobody complains.
func test_chariot_rest() -> void:
	var s := Rest_.new(5); s.raid_t = 1e9; var f := s.fac; for x in range(10, 50): f.add("track", Vector2i(x, 40), 0)
	var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(42, 36), 1); f.nat.give(a.id, Data.IDX.plate, 100); var c = s.parts.chariots; c.take({c = [["Jehu", 1, {}, [[a.id, 0, 0], [b.id, 1, 0]], 0, 0.0, Vector2i(14, 40), PackedByteArray(), 0.0]]}); ok(c.list.size() == 1, "one"); if c.list.is_empty(): return
	var id: int = c.list[0].id; var t := 0.0; while c.of(id).load.is_empty() and t < 30.0: s.tick(); t += 0.1
	s.m = 0.0; run(s, 1); var had: Dictionary = c.of(id).load.duplicate(); ok(had.plate < 100, "it had begun: %s" % had); run(s, 10); ok(c.of(id).load == had and c.of(id).say == "" and s.ents[id].hopper == 0.0, "nothing moves"); s.m = 1.0; run(s, 10); ok(c.of(id).load.plate == 100, "and on it goes: %s" % c.of(id).load)
	f.nat.give(a.id, Data.IDX.plate, 100); while s.ents[id].hopper < 5.0 and t < 90.0: s.tick(); t += 0.1
	s.m = 0.0; run(s, 5); var at: Vector2 = s.ents[id].pos; run(s, 5); ok(s.ents[id].hopper == 0.0 and s.ents[id].pos == at and c.of(id).say == "" and s.ents[id].state == "idle", "it stands on the way too: %s %s" % [s.ents[id].hopper, c.of(id).say]); s.m = 1.0; run(s, 2); ok(s.ents[id].hopper > 1.0, "until the day is over")

## The day of rest begins while one passes over the others, or hangs there without a place: it comes down first, then all stand. Afterwards both arrive, wherever the rest found them.
func test_chariot_sabbath() -> void:
	for room in [[28, 46, 64], [46]]: for late in [-2.0, 0.3, 1.5, 4.0]:
		var q := crew_(["A", "B"]); var s: Sim = q[0]; var f := s.fac; var c = s.parts.chariots; for x in range(10, 83): f.add("beacon" if x in room else "track", Vector2i(x, 40), 0)
		var a := f.add("stop", Vector2i(12, 36), 1); var b := f.add("stop", Vector2i(78, 36), 1); run(s, 1.0); var l := []; for x in [37, 55] if room.size() == 3 else [28, 64]: ok(f.rails.put(s.next_ent, x, 40, 2), "it stands at %d" % x); l.append(c._add("Jehu" if l.is_empty() else "Joram", 2))
		l[0].load = {gear = 33}; l[1].load = {plate = 44}; l[0].orders = [[b.id, 1, 0]]; l[1].orders = [[a.id, 1, 0]]; c._sync(); for x in [a, b]: c.stops[x.id].mode = 1
		s.players[2].pos = c.seat_at(s.ents[l[0].id], 2); s.request(2, "chariot_ride", [l[0].id, 2]); s.players[1].pos = c.seat_at(s.ents[l[1].id], 2); s.request(1, "chariot_ride", [l[1].id, 2]); var fly := func() -> bool: return l.any(func(r): return c._aloft(r.id))
		var what := "%d lamps, %.1f s after it rose" % [room.size(), late]; var count := 0; while count < 1200 and not fly.call() and not (late < 0.0 and count * Data.TICK > 18.0): s.tick(); count += 1
		run(s, maxf(0.0, late)); s.parts.sabbath.begin(); count = 0; while count < 1200 and (fly.call() or l.any(func(r): return s.ents[r.id].hopper > 0.0)): s.tick(); count += 1
		ok(count * Data.TICK < 60.0, "%s: down after %.1f s of rest" % [what, count * Data.TICK]); var at := l.map(func(r): return s.ents[r.id].pos); run(s, 60.0); ok(s.resting() and l.map(func(r): return s.ents[r.id].pos) == at and not fly.call(), "%s: then all stand" % what); ok(l.all(func(r): return s.ents[r.id].state == "idle" and r.say == "") and s.seats.held_by(l[0].id).size() == 1, "%s: without a word, and who sits stays" % what)
		s.parts.sabbath.finish(true); run(s, 180.0); ok(f.nat.fetch(b.id, Data.IDX.gear, 99) == 33 and f.nat.fetch(a.id, Data.IDX.plate, 99) == 44, "%s: and both arrive" % what)
## Who sits in a cart, holds the reins or sits beside a driver may play: set down when the game begins, and back there afterwards. In a game nobody is thrown, nor climbs on.
func test_chariot_games() -> void:
	var q := line(["A", "B", "C", "D"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var g: Games = s.parts.games; var e: Sim.Ent = s.ents[id]; var h := s.spawn("harvester", Vector2(30, 60)); h.maxhp = 1000.0; h.hp = 1000.0; s.players[3].vehicle = h.id; h.driver = 3; ok(s.seats.hold(s.players[4], h.id, 0), "beside the driver"); s.raid_t = 1e9
	for what in ["race", "derby", "hide"]:
		if not s.resting(): s.parts.sabbath.begin()
		s.parts.sabbath.time_left = 290.0
		s.players[1].pos = s.terrain.at(e.pos); s.players[2].pos = s.terrain.at(e.pos); s.request(1, "chariot_ride", [id, 8]); s.request(2, "chariot_ride", [id, 1]); ok(s.seats.held_by(id).size() == 2, "%s: two aboard" % what)
		s.request(1, "game_call", [what]); ok(g.phase == "call" and s.players[1].on == id, "%s: called from the reins, who stays there until it begins" % what); s.request(2, "game_join", []); s.request(4, "game_join", []); g.time_left = 0.01; s.tick()
		ok(g.who.keys() == [1, 2, 4] and [1, 2, 4].all(func(k): return s.players[k].on == 0), "%s: set down, all three play: %s" % [what, g.who.keys()]); run(s, 1.0); ok(not c.of(id).reins, "%s: nobody has its reins" % what)
		var p: Sim.P = s.players[2]; var was := p.pos; p.pos = s.terrain.at(e.pos); var v := p.vehicle; var w := p.worm; p.vehicle = 0; p.worm = 0; s.request(2, "chariot_ride", [id, 0]); ok(p.on == 0, "%s: nobody climbs on" % what)
		q[1].clear(); e.hopper = 9.0; c._thrown.clear(); c._run_over(p, c.of(id), e); ok(c._thrown.is_empty() and toasts_(q[1]).is_empty(), "%s: nor is thrown" % what); e.hopper = 0.0; p.vehicle = v; p.worm = w; p.pos = was
		g._over([]); var far := [1, 2].map(func(k): return s.players[k].p2().distance_to(e.pos)); ok(far.max() < 14.0 and [1, 2, 4].all(func(k): return s.players[k].on == 0 and s.players[k].vehicle == 0 and s.players[k].worm == 0), "%s: back beside it: %s m" % [what, far]); ok(s.players[4].p2().distance_to(h.pos) < 14.0, "%s: and beside the harvester" % what); ok(s.seats.hold(s.players[4], h.id, 0), "again")
	s.players[2].pos = s.terrain.at(e.pos); e.hopper = 9.0; c._run_over(s.players[2], c.of(id), e); ok(c._thrown.has(2), "out of a game one is thrown as ever")

## A tablet leaves track, lamps and stops out: the price of a tile hangs on where it lies, a lamp stands on track, and a stop has a name.
func test_chariot_tablets() -> void:
	var q := line(); var s: Sim = q[0]; var heard: Array = q[1]; var id: int = q[3]; var t = s.parts.tablets; var a: Sim.P = s.players[1]; s.fac.add("crate", Vector2i(17, 42), 0); s.request(1, "build", ["beacon", Vector2i(30, 40), 0]); heard.clear()
	s.request(1, "carve", ["Yard", Rect2i(12, 36, 20, 8)]); ok(t.list.size() == 1 and t.list[0].n == 1, "only the chest: %s" % [t.heads()]); ok(heard.any(func(x): return "left out" in str(x)), "and a word about the track: %s" % [heard]); heard.clear(); s.request(1, "carve", ["Way", Rect2i(20, 40, 5, 1)]); ok(t.list.size() == 1 and "Golden tracks cannot be carved" in str(heard), "track alone is refused: %s" % [heard]); heard.clear(); var count: int = s.fac.count.track; a.pos = s.terrain.at(Vector2(60, 76)); s.request(1, "tablet_lay", [1, Vector2i(20, 34), 0]); run(s, 0.3)
	ok(s.fac.count.track == count and s.fac.count.beacon == 1 and s.fac.count.crate == 1 and s.fac.at(Vector2i(25, 40)).type == "track", "laid over the track it leaves the track alone"); s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5]]]); run(s, 25); ok(s.ents[id].pos.x > 80.0, "and the chariot runs")

# ---------------------------------------------------------------- the scarlet cord
func cord_(s: Sim, t: Vector2i, who := 1) -> Factory.B: var p: Sim.P = s.players[who]; p.pos = s.terrain.at(Vector2(t) * 2.0 + Vector2(1, 4)); s.request(who, "build", ["cord", t, 0]); s.tick(); return s.fac.at(t)
func tied_(s: Sim, a: Vector2i, b: Vector2i) -> bool: return s.parts.cords.ties.has(Cords.key(a, b))
## Two tiles as far apart as `far` metres, between which land stands or not.
func sight_(s: Sim, far: float, blocked: bool) -> Array:
	for i in 4000:
		var a := Vector2i(Vector2.from_angle(i * 2.4) * (40.0 + i * 0.05)); var b := a + Vector2i(Vector2.from_angle(i * 0.9) * far * 0.5); if s.fac.can_place("cord", a) != "" or s.fac.can_place("cord", b) != "": continue
		if (Cords.bars(s.terrain, Cords.ring(s.fac, a), Cords.ring(s.fac, b)) != "") == blocked: return [a, b]
	return []
func test_cords() -> void:
	var q := crew_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var c: Cords = s.parts.cords; var had: Dictionary = s.storage.duplicate(); s.tick(); ok(told_(heard, "cords").is_empty(), "nothing is said of none")
	var a := Vector2i(20, 24); var b := Vector2i(32, 24); var far := Vector2i(26, 44); ok(cord_(s, a) != null and c.ties.is_empty() and had.plate - s.storage.plate == 6 and had.wire - s.storage.wire == 4, "the first hangs alone, and costs 6 and 4")
	cord_(s, far); ok(tied_(s, a, far), "the second takes it: %s" % [c.ties]); cord_(s, b); ok(tied_(s, a, b) and not tied_(s, b, far) and c.ties.size() == 2, "the third the nearest"); var m: Array = told_(heard, "cords"); ok(m.size() == 2 and m[1][2] == 0 and Cords.read(m[1][1]) == c.ties, "everybody is told, each time")
	ok(s.views.welcome(2).parts.cords.ties == Cords.flat(c.ties), "and who joins")
	# by hand
	s.request(1, "cord_tie", [b, far]); ok(tied_(s, b, far), "tied by hand"); s.request(1, "cord_tie", [far, b]); ok(c.ties.size() == 3, "once"); s.request(2, "cord_untie", [far, b]); ok(tied_(s, b, far), "not from the other end of the works" if s.players[2].pos.distance_to(s.terrain.at(Vector2(b) * 2.0)) > 60 else "")
	s.request(1, "cord_untie", [far, b]); ok(not tied_(s, b, far), "untied, whichever comes first"); run(s, 2.5); ok(not tied_(s, b, far) and c.ties.size() == 2, "and nothing ties it again")
	for bad in [[], [a], [a, a], [a, "b"], [a, Vector2i(500, 500)], [a, b, far], [null, null], [1, 2], [Vector2(a), Vector2(b)]]: s.request(1, "cord_tie", bad); s.request(1, "cord_untie", bad)
	ok(c.ties.size() == 2, "nonsense does nothing"); s.players[1].dead = 3.0; s.request(1, "cord_untie", [a, b]); ok(c.ties.size() == 2, "nor do the fallen"); s.players[1].dead = 0.0
	# one that is taken away takes its cords along, one that is broken gets them back
	s.construction.destroy(s.fac.at(a), true); s.tick(); ok(c.ties.is_empty() and c.fallen.size() == 2, "broken: %s %s" % [c.ties, c.fallen]); var o := reopened(s); ok(o.parts.cords.fallen == c.fallen, "kept in mind"); s.players[1].pos = s.terrain.at(Vector2(a) * 2.0 + Vector2(1, 4)); s.request(1, "mend", []); s.tick(); ok(s.fac.at(a) != null and c.ties.size() == 2 and c.fallen.is_empty(), "raised again, tied as before")
	s.request(1, "remove", [s.fac.at(a).id]); s.tick(); ok(c.ties.is_empty() and c.fallen.is_empty(), "taken down: gone"); run(s, 2.5); ok(c.ties.is_empty(), "those that are left do not look for another"); cord_(s, a); ok(c.ties.size() == 1 and tied_(s, a, b), "a new one ties itself like any other")
func test_cord_limits() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var heard: Array = q[1]; var c: Cords = s.parts.cords; var m := Vector2i(24, 30); cord_(s, m)
	var turns: Array[Vector2i] = []; for i in 6: turns.append(m + Vector2i(Vector2.from_angle(i * TAU / 6.0 + 0.2) * 9.0))
	for i in 6: s.fac.add("cord", turns[i], 0); c.sync(); c.ties.clear(); for t in turns.slice(0, i + 1): if Cords.count(c.ties, m) < 4: c.ties[Cords.key(m, t)] = true
	ok(Cords.count(c.ties, m) == 4, "four"); heard.clear(); s.request(1, "cord_tie", [m, turns[5]]); ok(Cords.count(c.ties, m) == 4 and toasts_(heard).size() == 1, "and no fifth: %s" % [toasts_(heard)])
	var near: Vector2i = m + Vector2i(1, 3); s.fac.add("cord", near, 0); c.sync(); ok(not tied_(s, near, m) and Cords.count(c.ties, near) == 1, "a new one takes the nearest that has room"); ok(Cords.pick(s.fac, s.terrain, [m], c.ties, near) == Vector2i.MAX, "or none")
	# land, and how far
	for far in [38.0, 70.0]: for no in [true, false]:
		var world := crew_(["A"])[0] as Sim; var l := sight_(world, far, no); ok(l.size() == 2, "a place with%s sight over %d m" % ["out" if no else "", far]); if l.is_empty(): continue
		cord_(world, l[0]); cord_(world, l[1]); ok(tied_(world, l[0], l[1]) != no, "%d m, %s" % [far, "land between" if no else "clear"])
	var t := crew_(["A"])[0] as Sim; var a := Vector2i(-20, 30); cord_(t, a); cord_(t, a + Vector2i(41, 0)); ok(t.parts.cords.ties.is_empty(), "82 m are too far"); cord_(t, a + Vector2i(1, 0)); ok(not tied_(t, a, a + Vector2i(1, 0)), "and 2 m too near")
	# over a lake it counts from the water, not from the bed
	var land := t.terrain; var o := Vector2.INF; for i in 40000: var p := Vector2.from_angle(i * 2.4) * (30.0 + i * 0.02); if range(-4, 5).all(func(k): return land.height(p.x + k * 2.0, p.y) < land.level - 1.5): o = p; break
	var over := func(up: float) -> String: return Cords.bars(land, Vector3(o.x - 8.0, land.level + up, o.y), Vector3(o.x + 8.0, land.level + up, o.y))
	ok(o.is_finite() and over.call(1.2) != "" and over.call(3.0) == "", "over a lake: %s %s" % [o, over.call(1.2)])
	# the shape of one
	var x := Vector3(0, 5, 0); var y := Vector3(60, 9, 20); ok(Cords.along(x, y, 0.0) == x and Cords.along(x, y, 1.0) == y and Cords.along(x, y, 0.5).y < 7.0 and Cords.along(x, y, 0.5).y > 5.8, "it sags a little: %s" % Cords.along(x, y, 0.5))
	var w := Cords.way(x, y, 0.3); ok(w.dot((Cords.along(x, y, 0.301) - Cords.along(x, y, 0.299)).normalized()) > 0.99999, "and runs where it says")
## Saves, tablets, houses on it, and strange data.
func test_cords_kept() -> void:
	var q := crew_(["A"]); var s: Sim = q[0]; var c: Cords = s.parts.cords; var l: Array[Vector2i] = [Vector2i(20, 24), Vector2i(30, 24), Vector2i(30, 34)]; for t in l: cord_(s, t)
	s.request(1, "cord_tie", [l[0], l[2]]); ok(c.ties.size() == 3, "a ring of three"); s.request(1, "cord_untie", [l[0], l[1]]); var o := reopened(s); run(o, 2.5); ok(o.parts.cords.ties == c.ties and c.ties.size() == 2, "opened again as it was: %s" % [o.parts.cords.ties])
	for t in l: s.request(1, "cord_untie", [t, l[2]]); s.request(1, "cord_untie", [t, l[1]])
	ok(c.ties.is_empty(), "all untied"); o = reopened(s); run(o, 2.5); ok(o.parts.cords.ties.is_empty(), "stay so"); var d := s.to_save(); d.parts.erase("cords"); o = Sim.from_save(bytes_to_var(var_to_bytes(d))); run(o, 1.5); ok(o.parts.cords.ties.size() == 2, "a save that says nothing of them: they tie themselves")
	ok(Sim.new(3).parts.cords.keep() == {}, "nothing to keep, nothing kept"); c.follow(o.parts.cords); ok(c.ties.is_empty(), "none goes over into the next garden")
	for bad in [{}, {ties = 3}, {ties = [1, 2, 3, 4]}, {ties = PackedInt32Array([1])}, {ties = PackedInt32Array([1, 2, 3, 4])}, {ties = PackedInt32Array([l[0].x, l[0].y, l[0].x, l[0].y])}, {ties = PackedInt32Array([l[0].x, l[0].y, 900, 900]), fallen = "x"}, {fallen = PackedInt32Array([l[0].x, l[0].y, 5, 5])}, {ties = null, fallen = {}}]:
		c.take(bad); ok(c.ties.is_empty() and c.fallen.is_empty(), "nonsense: %s" % bad)
	c.take({ties = PackedInt32Array([l[1].x, l[1].y, l[0].x, l[0].y, l[0].x, l[0].y, l[1].x, l[1].y])}); ok(c.ties.size() == 1, "one of the same twice"); s.tick()
	# a tablet with two on it
	s.request(1, "carve", ["Line", Rect2i(20, 24, 11, 1)]); ok(s.parts.tablets.list.size() == 1 and s.parts.tablets.list[0].n == 2, "two posts carved"); var count := c.ties.size(); s.players[1].pos = s.terrain.at(Vector2(-60, 40)); s.request(1, "tablet_lay", [1, Vector2i(-40, 24), 0]); run(s, 1.0); ok(s.fac.at(Vector2i(-40, 24)) != null and s.fac.at(Vector2i(-30, 24)) != null, "it lies: %s" % [toasts_(q[1])])
	ok(tied_(s, Vector2i(-40, 24), Vector2i(-30, 24)) and c.ties.size() == count + 1, "laid down they are tied to each other: %s" % [c.ties]); s.request(1, "tablet_back", []); run(s, 1.5); ok(s.fac.at(Vector2i(-40, 24)) == null and c.ties.size() == count, "and taken back")
	# raiders break one
	s.construction.destroy(s.fac.at(l[0]), true); s.ruins.clear(); run(s, 1.5); ok(c.ties.is_empty() and c.fallen.is_empty(), "rubble that is cleared away takes its cords with it")
	# whoever hangs on one is not heard on the grass
	var p: Sim.P = s.players[1]; var at := Data.erg_center(0); p.pos = s.terrain.at(at) + Vector3.UP * 2.0; p.moving = true; p.run = true; p.anim = 0; var loud := s.serpents.noises().size(); p.anim = Cords.HANG; ok(s.serpents.noises().size() == loud - 1, "serpents do not hear whoever hangs")
