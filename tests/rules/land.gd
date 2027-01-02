extends "res://tests/rules_spec.gd"
## Living and withered land, its thorns and shrines, and where the ground gives more.

# ---------------------------------------------------------------- living and withered land
func dwell(l: NativeLand, s: Sim, sec: float) -> void:
	for i in roundi(sec * 10.0): l.tend(i % 20, s.spice.nat, s.fac.nat, s.spice.fraction(), PackedFloat32Array(), Data.LAND.heal, Data.LAND.wither, true)
## Six fires round (300, 0), 2 to 10 m away.
func fires(s: Sim) -> void: for t in [[146, -3], [149, -3], [146, 0], [149, 0], [146, 3], [149, 3]]: s.fac.add("smelter", Vector2i(t[0], t[1]), 0)
## Smoke takes the life out of the land, slowly, a grove gives it back, more slowly, and the same things leave the same land.
func test_land_map() -> void:
	var s := sim(); var a := land_of(s); var b := land_of(s); var clean := rest(a, s); var here := Vector2(300, 0); var far := a.at(Vector2(300, 120)); ok(clean.size() == 65536 and a.at(here) > 0.65, "%.2f without anything near" % a.at(here))
	fires(s); var smoky := rest(a, s); ok(smoky == rest(b, s), "two lands under the same smoke are the same"); ok(a.at(here) < 0.25, "%.2f between six fires" % a.at(here)); ok(a.at(Vector2(300, 120)) == far, "nothing happens 120 m away")
	a.fix(1.0); dwell(a, s, 10.0); ok(absf(1.0 - a.at(here) - 10.0 / 240.0) < 0.01, "10 s take %.3f" % (1.0 - a.at(here)))
	rest(a, s); var was := a.at(here); var edge := a.at(Vector2(306, 40)); var g := s.fac.add("grove", Vector2i(152, -1), 0); rest(a, s); ok(a.at(here) - was >= 0.55, "a grove gives %.2f back" % (a.at(here) - was)); ok(a.at(Vector2(306, 40)) == edge, "nothing 40 m from it")
	s.fac.remove(g); ok(rest(a, s) == smoky, "taken down it withers as it was")
	var t := sim(); t.fac.add("grove", Vector2i(149, -1), 0); a.fix(0.0); dwell(a, t, 300.0); ok(absf(a.at(here) - 0.5) < 0.02, "%.2f after five minutes of healing" % a.at(here)); dwell(a, t, 288.0); ok(a.at(here) < 0.999, "not whole before ten"); dwell(a, t, 20.0); ok(a.at(here) > 0.999, "then it is")
	# lilies do not smoke, a harvester that digs does, a giant further
	var u := sim(); u.fac.add("windtrap", Vector2i(149, -1), 0); ok(rest(a, u) == clean, "a dew lily takes nothing"); rest(a, u, PackedFloat32Array([300, 0, 15, 0.9])); ok(a.at(here) < 0.4 and a.at(here + Vector2(24, 0)) > 0.9, "digging leaves %.2f" % a.at(here))
	# the limits in the core are those in the table
	ok(NativeLand.green(Data.LAND.alive) == 1.0 and NativeLand.green(Data.LAND.alive - 0.01) < 1.0 and NativeLand.dry(Data.LAND.dry) == 1.0 and NativeLand.dry(Data.LAND.dry + 0.01) < 1.0 and NativeLand.green(0.45) == 0.0 and NativeLand.dry(0.45) == 0.0, "0.65 lives, 0.25 is withered, 0.45 is neither")
	a.fix(1.0); var m := a.map_rgba(Color(0, 1, 0), Color(1, 0, 0)); ok(m.size() == 65536 * 4 and m[1] == 255 and m[3] == 140, "the map of living land"); a.fix(0.45); ok(a.map_rgba(Color.GREEN, Color.RED)[3] == 0, "shows nothing in between"); a.fix(0.0); m = a.map_rgba(Color.GREEN, Color.RED); var thick := func(x: int, y: int) -> bool: return m[(y * 256 + x) * 4 + 3] > 200
	ok(range(8).all(func(i): return thick.call(i, 0) == (i % 4 < 2) and thick.call(0, i) == (i % 4 < 2) and thick.call(i, 8 - i)), "withered land is hatched, so that nobody has to tell its colour")
	var pic := NativeGarden.new(); pic.setup(s.terrain.nat, s.seed, PackedFloat32Array(), PackedFloat32Array(), 0.075); ok(pic.level == a.level and a.level > -90.0, "water stands at %.2f for both" % a.level)
## The picture goes after the land, no faster than it is let, in pieces or at once.
func test_land_followed() -> void:
	var s := sim(); var l := land_of(s); fires(s); rest(l, s); var two := []; for i in 3: var g := NativeGarden.new(); g.setup(s.terrain.nat, s.seed, PackedFloat32Array(), PackedFloat32Array(), 0.075); two.append(g)
	var here := Vector2(300, 0); ok(two[0].follow(l) and absf(two[0].life_at(here) - l.at(here)) < 0.001, "all of it at once"); ok(not two[0].follow(l), "and nothing twice")
	var heard := [0, 0]; for turn in 6: heard[0] += int(two[1].follow(l, 0.05)); for i in 8: heard[1] += int(two[2].follow(l, 0.05, i, 8))
	var off := 0.0; for i in 400: var q := Vector2.from_angle(i * 2.4) * i * 2.2; off = maxf(off, absf(two[1].life_at(q) - two[2].life_at(q)))
	ok(off == 0.0 and heard[0] == heard[1] and heard[0] > 0 and absf(two[2].life_at(here) - 0.7) < 0.001, "in eight pieces the same, off by %.4f, said %s, %.2f left" % [off, heard, two[2].life_at(here)])
## What the guests are sent keeps their land like the host's, in small messages.
## Which thorns a blow reaches: before you, near, the nearest first.
func test_land_blow() -> void:
	var F := Land; var o := Vector2(10, 10); var way := Vector2(0, -1); var at := func(x: float, z: float) -> Vector2: return o + Vector2(x, z)
	ok(F.reach([[1, at.call(0, 1.6)]], o, way, 1) == [], "one behind you stands"); ok(F.reach([[1, at.call(0, -2.7)]], o, way, 1) == [], "so does one at 2.7 m"); ok(F.reach([[1, at.call(2.0, -0.1)]], o, way, 1) == [], "and one beside you")
	var crew_four := [[1, at.call(0, -2.4)], [2, at.call(0.5, -1.0)], [3, at.call(-0.4, -1.6)], [4, at.call(0.2, -2.0)]]
	ok(F.reach(crew_four, o, way, 1) == [2], "of four the nearest, %s" % [F.reach(crew_four, o, way, 1)]); ok(F.reach(crew_four, o, way, 3) == [2, 3, 4], "a wide swing takes three, %s" % [F.reach(crew_four, o, way, 3)]); ok(F.reach([[7, o]], o, way, 1) == [7], "and one you stand in"); for q in [Vector2(0, 0.6), Vector2(0, 1.1), Vector2(1, 1), Vector2(-1, 1)]: ok(F.reach([[7, o + q]], o, way, 1) == [7], "wherever on its stream you stand, and wherever you look: %s" % q)
	ok(F.reach([], o, way, 3) == [], "nothing from nothing")
func test_land_wire() -> void:
	@warning_ignore("integer_division")
	var s := sim(); var host := land_of(s); rest(host, s); host.fill(host.bytes()); var guest := NativeLand.new(); guest.fill(host.told()); fires(s); s.fac.add("grove", Vector2i(80, 60), 0); for i in 20: s.fac.add("refinery", Vector2i(60 + i % 5 * 4, -60 + i / 5 * 4), 0)
	var most := 0; var late := NativeLand.new()
	for i in 30:
		dwell(host, s, 2.0); if i == 11: late.fill(host.told())
		var m := host.drain(400); most = maxi(most, m.size()); guest.apply(m); if i >= 11: late.apply(m)
	var off := 0.0; var a := host.bytes(); var b := guest.bytes(); for i in a.size(): off = maxf(off, absf(a[i] - b[i]) / 255.0)
	ok(off <= 0.045, "no cell is off by more than %.3f" % off); ok(most > 0 and most <= 1200, "%d bytes at most" % most); ok(late.bytes() == b, "whoever comes later has the same as those who were there"); host.fix(0.0); var count := 0
	while true:
		var m := host.drain(400); if m.is_empty(): break
		@warning_ignore("integer_division")
		count += m.size() / 3; guest.apply(m)
	ok(guest.bytes() == host.bytes() and count >= 60000, "a great change comes in turns, %d cells" % count)
	for junk: PackedByteArray in [PackedByteArray(), PackedByteArray([1]), PackedByteArray([1, 2, 3, 4])]: guest.fill(junk); NativeLand.new().apply(junk)
	ok(guest.bytes() == host.bytes(), "a map of the wrong size is none"); ok(is_equal_approx(NativeLand.new().at(Vector2.ZERO), 0.45), "unknown land is neither")
## Machines are faster on withered land and get something for nothing on living land.
func test_land_machines() -> void:
	var made := {}
	for v in [0.0, 0.45, 1.0]:
		var s := sim(); var l := land_of(s); l.fix(v); var b := s.fac.add("smelter", Vector2i(20, 0), 0); b.inv = {ore_fe = 100000}; feel(s, l); var o0 := 100000
		for i in 6000: s.fac.tick(0.1); if i % 20 == 0: b.out = {}
		made[v] = [(o0 - b.inv.ore_fe) / 2, s.fac.made.plate]; var f := s.fac.nat.felt(b.id); ok(f.is_equal_approx({0.0: Vector2(1.12, 0), 0.45: Vector2(1, 0), 1.0: Vector2(1, 0.06)}[v]), "feels %s at %.2f" % [f, v])
	ok(absf(float(made[0.0][0]) / made[0.45][0] - 1.12) < 0.01 and absi(made[0.45][0] - 300) <= 1, "crafts withered, in between: %d, %d" % [made[0.0][0], made[0.45][0]]); ok(absi(made[0.0][0] - made[0.0][1]) <= 1 and absi(made[0.45][0] - made[0.45][1]) <= 1, "one for one there")
	ok(absi(made[1.0][0] - made[0.45][0]) <= 1 and absf(float(made[1.0][1]) / made[1.0][0] - 1.06) < 0.005, "living: %d crafts, %d plates" % made[1.0])
	for q in [[1.0, 48.0, 28.8], [0.45, 40.0, 24.0], [0.0, 32.0, 19.2]]:
		var s := sim(); s.storm = 0.0; var l := land_of(s); l.fix(q[0]); s.fac.add("windtrap", Vector2i(20, 0), 0); s.fac.add("belt1", Vector2i(22, 0), 0); s.fac.add("crate", Vector2i(23, 0), 0); s.fac.add("sandpump", Vector2i(20, 8), 0); s.fac.add("belt1", Vector2i(22, 8), 0); s.fac.add("crate", Vector2i(23, 8), 0); s.fac.tick(0.1); var kw := s.fac.gen; s.fac.add("turbine", Vector2i(30, 0), 0); feel(s, l)
		for i in 100: s.fac.tick(0.1)
		var w0: int = s.fac.made.water; var d0: int = s.fac.made.sand; for i in 3000: s.fac.tick(0.1)
		ok(absf((s.fac.made.water - w0) / 5.0 - q[1]) <= 0.4, "a lily gives %.1f a minute at %.2f" % [(s.fac.made.water - w0) / 5.0, q[0]]); ok(absf(s.fac.gen - kw - q[2]) < 0.01, "a wind flower %.1f kW" % (s.fac.gen - kw)); ok(absf((s.fac.made.sand - d0) / 5.0 - 60.0) <= 0.4, "a whelk pump always the same")
	var grown := []; for v in [0.0, 0.45, 1.0]:
		var f := SpiceField.new(Terrain.new(5), 100000.0); f.set_claims([true]); var at := SpiceField.center(f.seek(Data.erg_center(0), [])); f.take(at, 1e9, 0.0); var l := NativeLand.new(); l.fix(v); f.grow_on(0.1, l); grown.append(f.amount_at(at))
	ok(grown[1] > 0.0 and grown[0] == grown[1] and absf(grown[2] / grown[1] - 1.25) < 0.001, "manna comes back %.3f times as fast" % (grown[2] / grown[1]))
	# starved, it begins its next craft from nothing
	var h := sim(); var c := h.fac.add("smelter", Vector2i(20, 0), 0); c.inv = {ore_fe = 2}; for i in 30: h.fac.tick(0.1)
	ok(h.fac.made.plate == 1 and c.prog == 0.0, "one craft, then nothing is under way: %.2f" % c.prog)
## The land in one tick of a huge base, with 24000 streams and with next to none: what withers, what machines feel, thorns at their cap among
## groves, balms and rooms. No tick may do at once what is meant to take a whole round. What it takes to do that at once is the measure, by the
## same code and in the same moments: any other work gets faster or slower by itself from one processor to the next. Both would get dearer
## together, so there is a plain ceiling, too: 1.5 of the 100 ms a tick has, wide enough for a slow and busy machine.
func test_land_speed() -> void:
	var bases := []; var parts := []
	for streams in [1500, 24000]:
		var world := sim(); world.raid_t = 1e9; for y in 60: for x in 80: world.fac.add("smelter", Vector2i(-160 + x * 4, -120 + y * 4), 0).inv = {ore_fe = 100}
		for i in streams: world.fac.add("belt1", Vector2i(-160 + i % 300, (130 if i < 9000 else 195) + i / 300), 0)
		for i in 60: world.fac.add("grove", Vector2i(-160 + i * 5, 190), 0)
		for i in 20: world.fac.add("repair", Vector2i(-160 + i * 10, 200), 0)
		for k in 12: for q in Factory.kit(Vector2i(-150 + k * 5, 180), 0): world.fac.add(q[0], q[1], q[2])
		world.fac.nat.gen_kw = 1e6; var l: Land = world.parts.land; l.fix(0.0); l._still = false; var all := l._streams(); ok(all.size() == streams, "%d of %d streams wither" % [all.size(), streams])
		for id in all.slice(0, floori(streams * float(Data.LAND.thorn.most))): l._thorn(id)
		var row := []; row.resize(20); row.fill(1 << 40); bases.append([world, l, l.thorns.size()]); parts.append(row)
	var big: Land = bases[1][1]; var s: Sim = bases[1][0]; var whole := NativeLand.new(); whole.grove = big.nat.grove; whole.setup(s.terrain.nat, s.seed); var look := 1 << 40; var land := 1 << 40
	var fit := func(whole_land: int, whole_look: int) -> bool: return parts[0].max() < whole_land * 0.5 and range(20).map(func(i): return parts[1][i] - parts[0][i]).max() < whole_look * 0.3 and parts[1].max() < 1500
	for turn in 60:   # of each part of a round the quickest, or the neighbours on this machine decide. On a busy one twelve turns are too few for all twenty parts to be left alone once. Work that is really too dear stays so in every turn
		if turn >= 12 and fit.call(land, look): break
		var t := Time.get_ticks_usec(); big._streams(); look = mini(look, Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec(); whole.settle(s.spice.nat, s.fac.nat, s.spice.fraction(), big._digs); land = mini(land, Time.get_ticks_usec() - t)
		for i in 20: for k in 2:
			var l: Land = bases[k][1]; t = Time.get_ticks_usec(); l.tick(0.1); if i % 10 == 9: l.second()
			parts[k][i] = mini(parts[k][i], Time.get_ticks_usec() - t)
	for q in bases: ok(q[1].thorns.size() >= q[2], "none was lost")
	var more: int = range(20).map(func(i): return parts[1][i] - parts[0][i]).max(); var slow: int = parts[0].max(); var most: int = parts[1].max()
	print("  tick of the land ", slow, " us, of the huge one ", most, ", all of it at once ", land, ". For 22500 streams ", more, " us more, all of them at once ", look, ". Shares ", snappedf(slow / float(land), 0.01), " ", snappedf(more / float(look), 0.01))
	ok(slow < land * 0.5, "a tick does its part of the land: %d us, all of it takes %d" % [slow, land]); ok(more < look * 0.3, "and looks at its part of the streams: %d us more, all of them take %d" % [more, look]); ok(most < 1500, "nor is it dear as a whole: %d us" % most)
## Thorns come as often as they should and no more, slow what runs under them, and go by a blow, a balm or a grove.
func test_land_thorns() -> void:
	@warning_ignore("integer_division")
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var l: Land = s.parts.land; var L := []; for i in 400: L.append(s.fac.add("belt1", Vector2i(100 + i % 40, 40 + i / 40 * 2), 0))
	l.fix(0.0); var grew := 0; for i in 2400: l.second(); grew += l.clear(l.thorns.keys())
	ok(grew >= 39 and grew <= 41, "%d in 40 minutes, 40 wanted" % grew); var most := 0; for i in 4800: l.second(); most = maxi(most, l.thorns.size())
	ok(most == 24, "never more than 24: %d" % most); ok(l.thorns.keys().all(func(id): return s.fac.hindered[id] == {thorn = 0.5}), "each slows its stream"); l.clear(l.thorns.keys()); ok(l.thorns.is_empty() and s.fac.hindered.is_empty(), "all gone, all free")
	l.fix(0.3); for i in 2400: l.second()
	ok(l.thorns.is_empty(), "none before the land is withered"); var few := sim(); for i in 16: few.fac.add("belt1", Vector2i(100 + i, 40), 0)
	few.parts.land.fix(0.0); for i in 3600: few.parts.land.second()
	ok(few.parts.land.thorns.is_empty(), "and none over sixteen streams"); l.fix(0.0)
	# indoors nothing grows, nor within reach of a grove
	var hall := sim(); for q in Factory.kit(Vector2i(100, 40), 0): hall.fac.add(q[0], q[1], q[2])
	for x in 3: hall.fac.add("belt1", Vector2i(100 + x, 41), 0); hall.fac.add("belt1", Vector2i(100 + x, 48), 0)
	hall.parts.land.fix(0.0); for i in 20: hall.parts.land.tick(0.1)
	ok(hall.parts.land._dry == hall.parts.land._streams(), "a round in twenty parts finds the same streams"); var free: Array = Array(hall.parts.land._streams()).map(func(id): return hall.fac.all[id].pos.y); ok(free == [48, 48, 48], "streams under a roof are safe: %s" % [free])
	# a blow
	for i in 5: l._thorn(L[i].id)
	var ids := L.slice(0, 5).map(func(item): return item.id); var p: Sim.P = s.players[1]; p.pos = s.terrain.at(L[2].center() + Vector2(0, 20)); s.request(1, "thorns", [ids]); ok(l.thorns.size() == 5, "not from 20 m"); p.pos = s.terrain.at(L[2].center() + Vector2(0, 5)); s.request(1, "thorns", [ids]); ok(l.thorns.size() == 2, "three at once, %d left" % l.thorns.size())
	for junk in [[], ["x"], [[null, "x", -1, 1e9, {}]], [ids[4]], [{}]]: s.request(1, "thorns", junk)
	ok(l.thorns.size() == 2, "nonsense clears none"); p.vehicle = 5; s.request(1, "thorns", [[ids[4]]]); p.vehicle = 0; p.on = -2; s.request(1, "thorns", [[ids[4]]]); p.on = 0; p.worm = 5; s.request(1, "thorns", [[ids[4]]]); p.worm = 0; ok(l.thorns.size() == 2, "nor from a seat or a shoulder"); s.request(1, "thorns", [[ids[4], ids[4]]]); ok(l.thorns.size() == 1, "one by one, too")
	# goods
	var c := s.fac.add("crate", Vector2i(100, 80), 0); c.inv = {plate = 100000}; var way := []; for i in 12: way.append(s.fac.add("belt1", Vector2i(102 + i, 80), 0))
	var d := s.fac.add("crate", Vector2i(114, 80), 0); _through(s, d, 20.0); var full := _through(s, d, 60.0); l._thorn(way[6].id); _through(s, d, 20.0); var half := _through(s, d, 60.0); ok(absi(full - 120) <= 1 and absi(half - 60) <= 1, "%d goods pass, %d under a thorn" % [full, half])
	# a balm, with and without power
	l._thorn(L[399].id); s.fac.add("repair", Vector2i(108, 84), 0); run(s, 2.0); ok(not l.thorns.has(way[6].id) and l.thorns.has(L[399].id), "a balm clears those in its reach"); var dark := Sim.new(5); var b := dark.fac.add("belt1", Vector2i(100, 40), 0); dark.fac.add("repair", Vector2i(102, 40), 0); dark.parts.land.fix(0.0); dark.parts.land._thorn(b.id); run(dark, 3.0); ok(dark.parts.land.thorns.has(b.id), "without power it does not")
	dark.fac.add("grove", Vector2i(106, 40), 0); run(dark, 1.0); ok(dark.parts.land.thorns.is_empty() and dark.parts.land._streams().is_empty(), "a grove does"); s.fac.add("grove", Vector2i(120, 48), 0); l.second(); l.clear(l.thorns.keys()); for i in 4800: l.second(); ok(l.thorns.keys().all(func(id): return s.fac.all[id].center().distance_to(Vector2(242, 98)) > 26.0), "none within its 26 m")
	ok(l.thorns.size() > 3, "but elsewhere, %d" % l.thorns.size())
## On the seventh day the land has rest too: works that stand still give off no smoke, nothing digs and no thorn grows. What heals goes on.
func test_land_rests() -> void:
	@warning_ignore("integer_division")
	var s := morning(1); var l: Land = s.parts.land; var here := Vector2(300, 0); fires(s); s.fac.add("grove", Vector2i(80, 60), 0); var field := Vector2(162, 122); for i in 60: s.fac.add("belt1", Vector2i(140 + i % 20, 10 + i / 20), 0)
	l.fix(0.0); l._still = false; run(s, 0.1); var made: int = l.thorns.size(); ok(l._dry.size() > 40, "%d streams on withered land" % l._dry.size()); run(s, 60.0); ok(l.at(here) < 0.1, "a day like any other: %.2f by the fires" % l.at(here)); var by: float = l.at(field); ok(by > 0.05, "%.2f by the grove" % by)
	s.parts.sabbath._take_back(Sabbath.KEY); l._due = 0.95; s.parts.sabbath.begin(); made = l.thorns.size(); var due := l._due; run(s, 60.0); ok(l.at(here) > 0.09, "no smoke: %.2f" % l.at(here)); ok(l.at(field) > by + 0.08, "the grove goes on: %.2f" % l.at(field)); ok(l.thorns.size() == made and l._due == due, "no thorn grows")
	var id: int = l._dry[0]; if not l.thorns.has(id): l._thorn(id)
	s.players[1].pos = s.terrain.at(s.fac.all[id].center()); s.request(1, "thorns", [[id]]); ok(not l.thorns.has(id), "but they can be cut")
	var h := s.spawn("harvester", Vector2(-300, 100)); h.dig = true; h.t = 1.0; l._look(); ok(l._digs.is_empty(), "nothing digs"); s.parts.sabbath._end(false); l._look(); ok(l._digs.size() == 4, "until they work on"); h.sub = "lent"; l._look(); ok(l._digs.is_empty(), "a lowered drum in the derby is no digging")
	h.sub = ""; h.dig = false; var top: float = l.at(here); run(s, 30.0); ok(l.at(here) < top, "and it withers again: %.2f from %.2f" % [l.at(here), top])

## Each tick asks a tenth of the thorns, whenever their reason to go came, and ten ticks all of them.
func test_land_thorns_in_turns() -> void:
	for why in ["no stream left", "a balm", "a balm that gets power"]: for before in [0, 3, 10]:
		@warning_ignore("integer_division")
		var s := sim(); var l: Land = s.parts.land; var L := []; for i in 100: L.append(s.fac.add("belt1", Vector2i(100 + i % 10, 40 + i / 10), 0))
		s.fac.nat.gen_kw = 100.0 if why != "a balm that gets power" else 0.0; if why == "a balm that gets power": s.fac.add("repair", Vector2i(110, 44), 0)
		for b in L: l._thorn(b.id)
		for i in before: l.tick(0.1)
		ok(l.thorns.size() == 100, "%s: none goes without a reason" % why); s.fac.nat.gen_kw = 100.0
		if why == "a balm": s.fac.add("repair", Vector2i(110, 44), 0)
		for b in L if why == "no stream left" else []: s.fac.remove(b)
		var left := [100]; for i in 10: l.tick(0.1); left.append(l.thorns.size())
		var steps := range(10).map(func(i): return left[i] - left[i + 1]); ok(steps[0] >= 5 and steps.max() <= 20 and left[10] == 0, "%s after %d ticks: %s go" % [why, before, steps])
func test_land_thorns_saved() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var l: Land = s.parts.land; var L := []; for i in 40: L.append(s.fac.add("belt1", Vector2i(100 + i, 40), 0))
	fires(s); l.settle(); run(s, 4.0); l._thorn(L[3].id); l._thorn(L[9].id); l.told = true; var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var m: Land = t.parts.land; m._open()
	ok(m.thorns == l.thorns and m.told and t.fac.hindered == s.fac.hindered and t.fac.hindered.size() == 2, "the same thorns, and they still slow"); ok(m.nat.bytes() == l.nat.bytes(), "the same land"); ok(m.nat.drain(65536).is_empty(), "and nothing to tell"); var u := Sim.from_save(bytes_to_var(var_to_bytes(Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))).to_save()))); u.parts.land._open(); ok(u.parts.land.thorns == l.thorns and u.parts.land.nat.bytes() == l.nat.bytes(), "saved again before its first tick, too")
	var heard := []; s.emit = func(k, d, _p = 0): if k == "thorns": heard.append(d)
	s.construction.destroy(L[3], false); run(s, 1.1); ok(not l.thorns.has(L[3].id) and heard == [[PackedInt32Array(), PackedInt32Array([L[3].id])]] and s.fac.hindered.keys() == [L[9].id], "a stream takes its thorn with it: %s" % [heard])
	heard.clear(); s.fac.add("belt2", L[9].pos, 0); run(s, 1.1); ok(l.thorns.is_empty() and s.fac.hindered.is_empty() and heard.size() == 1, "and so does one that is laid over it")
	var good: PackedByteArray = s.to_save().parts.land.life; ok(good.size() == 65536 and good == l.nat.bytes(), "handed over as it is, whoever writes it packs it: %d" % good.size())
	var earlier: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); earlier.parts.land.life = good.compress(FileAccess.COMPRESSION_ZSTD); var v := Sim.from_save(earlier); v.parts.land._open(); ok(v.parts.land.nat.bytes() == good, "one that packed it itself opens, too")
	for junk in [{}, {life = PackedByteArray([1, 2, 3, 4, 5]), thorns = ["x", -1, 1e9]}, {life = 7, thorns = 7}, {life = "x", thorns = [null, [], L[0].id], told = "x"}, {life = PackedByteArray([1, 2, 3]).compress(FileAccess.COMPRESSION_ZSTD), thorns = {}}, {life = good, thorns = PackedInt32Array([-5])}]:
		var o := Sim.new(5); var b := o.fac.add("smelter", Vector2i(100, 40), 0, L[0].id); o.parts.land.take(junk); run(o, 1.0); ok(o.parts.land.thorns.is_empty() and o.parts.land.nat.bytes().size() == 65536 and o.fac.all.has(b.id), "nonsense: %s" % [junk.keys()])
## A world from before there was a land opens with land at rest: neither dead nor empty.
func test_land_old_world() -> void:
	@warning_ignore("integer_division")
	var s := sim(); s.join(1, "A"); fires(s); for i in 200: s.fac.add("belt1", Vector2i(130 + i % 40, 8 + i / 40), 0)
	for i in 5: s.fac.add("shrine", Vector2i(-200 + i * 5, 200), 0)
	run(s, 3.0); var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.parts.erase("land"); var t := Sim.from_save(d); ok(t.pilgrims() == 50, "its shrines are not empty while it opens"); t.join(1, "A"); var hi: Dictionary = t.views.welcome(1).parts.land; var want := land_of(t); rest(want, t)
	var got: PackedByteArray = hi.life.decompress(65536, FileAccess.COMPRESSION_ZSTD); ok(got.size() == 65536 and got == want.bytes() and hi.thorns.is_empty(), "who joins gets land at rest"); ok(t.parts.land.at(Vector2(300, 0)) < 0.25 and t.parts.land.at(Vector2(300, 120)) > 0.65, "withered at the fires and alive elsewhere")
	run(t, 1.0); ok(t.parts.land.thorns.is_empty() and t.pilgrims() == 50, "no thorn in the first second, pilgrims stay"); ok(is_equal_approx(t.fac.nat.felt(t.fac.of("crafter")[0].id).x, 1.12), "its machines feel it"); ok(t.parts.land.level() == want.level, "water")
## What the part says is enough for a guest to know the same land, and it says nothing while nothing changes.
func test_land_told() -> void:
	var s := Sim.new(5); s.raid_t = 1e9; s.join(1, "A"); var heard := []; s.emit = func(key_, d, _p = 0): if key_ == "land": heard.append(d[0])
	run(s, 6.0); ok(heard.is_empty(), "land at rest is not talked about"); var g := NativeLand.new(); g.fill((s.views.welcome(1).parts.land.life as PackedByteArray).decompress(65536, FileAccess.COMPRESSION_ZSTD)); fires(s); var h := s.spawn("harvester", Vector2(-300, 0)); h.dig = true; h.t = 1.0; h.state = "stage"
	run(s, 60.0); for m in heard: g.apply(m)
	var a: PackedByteArray = s.parts.land.nat.bytes(); var b := g.bytes(); var off := 0; for i in a.size(): off = maxi(off, absi(a[i] - b[i]))
	ok(heard.size() > 3 and heard.size() <= 30 and off <= 11, "%d messages, no cell off by more than %d of 255" % [heard.size(), off]); ok(g.at(Vector2(300, 0)) < 0.85 and g.at(Vector2(-300, 0)) < 0.85, "smoke and digging: %.2f, %.2f" % [g.at(Vector2(300, 0)), g.at(Vector2(-300, 0))])
	s.parts.land.fix(0.0); g.apply(heard[-1]); ok(g.at(Vector2(500, 500)) == 0.0, "all of it at once when it is set by hand"); s.parts.land.fix(-1.0); g.apply(heard[-1]); ok(absf(g.at(Vector2(500, 500)) - s.parts.land.at(Vector2(500, 500))) <= 0.045, "and when it lives again")
	# others have a say in it
	var gift := Mods_.new(); gift.m = {land_heal = 2.0, dry_gift = 0.0}; s.add_part("said", gift); s.parts.land.fix(-1.0); var f: Factory.B = s.fac.of("crafter")[0]; ok(s.fac.nat.felt(f.id) == Vector2(1, 0), "no gift of withered land"); var was: PackedByteArray = s.parts.land.nat.bytes()
	for b2 in s.fac.of("crafter").duplicate(): s.fac.remove(b2)
	h.dig = false; run(s, 30.0); var k := s.spice.nat.index_of(Vector2(300, 4)); ok(absi(s.parts.land.nat.bytes()[k] - was[k] - 25) <= 3, "it heals twice as fast: %d of 255 in 30 s" % (s.parts.land.nat.bytes()[k] - was[k]))
## Living land spares your water and mends you. Withered land takes water in the shade and on rock, by day.
func test_land_people() -> void:
	var s := sim(); s.gear = {}; var p := s.join(1, "A"); s.raid_t = 1e9; s.storm_t = 1e9; var l: Land = s.parts.land; var open := s.terrain.at(Data.erg_center(0))
	var hall := Factory.kit(Vector2i(40, 40), 0); for q in hall: s.fac.add(q[0], q[1], q[2])
	var room := Vector3(83, 0, 83); room.y = s.fac.level_at(Vector2i(41, 41)) + 0.1; p.pos = room; s.bodies.suits(); ok(p.inside and p.land == Data.LAND.neither, "a room is a room")
	var hurt := func(at: Vector3, v: float, hp: float) -> float: l.fix(v); s.clock = 0.0; p.pos = at; p.hp = hp; p.hurt_t = 99.0; s.bodies.suits(); run(s, 10.0); return p.hp
	ok(absf(hurt.call(open, 1.0, 50.0) - 60.0) < 0.2, "living land mends right after a blow"); ok(hurt.call(open, 0.45, 50.0) == 50.0 and hurt.call(open, 0.0, 50.0) == 50.0, "other land does not"); ok(hurt.call(open, 1.0, 99.0) == Data.PLAYER_HP, "no more than whole")
func test_land_shrines() -> void:
	var s := sim(); for i in 5: s.fac.add("shrine", Vector2i(100 + i * 4, 40), 0)
	for q in [[0.45, 50], [1.0, 50], [0.0, 25], [0.45, 50]]: s.parts.land.fix(q[0]); ok(s.pilgrims() == q[1], "%d pilgrims at %.2f" % [s.pilgrims(), q[0]])
	s.parts.land.fix(0.35); ok(s.pilgrims() in [35, 40], "between, half way: %d" % s.pilgrims()); var count := s.pilgrims(); s.construction.recount(); ok(s.pilgrims() == count, "however often they are counted")
	ok(NativeLand.dry(Data.LAND.neither) == 0.0 and NativeLand.green(Data.LAND.neither) == 0.0 and NativeLand.dry(Data.LAND.neither - 0.02) > 0.0 and NativeLand.green(Data.LAND.neither + 0.02) > 0.0, "both know the middle"); ok(is_equal_approx(NativeLand.new().at(Vector2.ZERO), Data.LAND.neither), "and unknown land is there")
## An old world whose shrines stand between its smelters: half of the pilgrims stay, the crew hears once what brings the others back, and nobody
## gets the achievement for those who are not there.
func test_land_shrines_smoke() -> void:
	var s := sim(); for i in 5: s.fac.add("shrine", Vector2i(-200 + i * 7, 200), 0); s.fac.add("smelter", Vector2i(-200 + i * 7, 196), 0); s.fac.add("smelter", Vector2i(-200 + i * 7, 204), 0)
	s.construction.recount(); var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.parts.erase("land"); var told := []; var heard := func(m, q, _to = 0): if m == "ach" or m == "toast" and "pilgrim" in str(q[0]).to_lower(): told.append(q if m == "ach" else q[0])
	var t := Sim.from_save(d); t.raid_t = 1e9; t.emit = heard; t.join(1, "A"); t.views.welcome(1); ok(t.pilgrims() == 25, "from the first moment: %d" % t.pilgrims()); run(t, 6.0); ok(t.pilgrims() == 25, "%d of 50 stay" % t.pilgrims()); ok(told.size() == 1 and "olives" in str(told[0]).to_lower(), "said once: %s" % [told])
	var u := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); u.raid_t = 1e9; u.emit = heard; told.clear(); u.join(1, "A"); run(u, 6.0); ok(u.pilgrims() == 25 and told.is_empty(), "and not again after a load: %d, %s" % [u.pilgrims(), told]); u.parts.land.fix(1.0); ok(u.pilgrims() == 50, "all of them on living land"); u.parts.land.fix(0.0); ok(told.filter(func(q): return q != "pilgrims").is_empty(), "nor when they leave again")
	var w := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); w.fac.remove(w.fac.of("shrine")[0]); ok(w.pilgrims() <= 50, "taken down before it opens")
## Cells of a field with manna in them.
func soil_(sp: SpiceField, e: int) -> Array:
	var am := sp.nat.amounts()
	return range(am.size()).filter(func(k): return am[k] > 0.0 and sp.erg_at(SpiceField.center(k)) == e).map(func(k): return SpiceField.center(k))
func test_fertile() -> void:
	var F: Dictionary = Data.FERTILE
	ok(Fertile.grade(0.5) == 0 and Fertile.grade(0.75) == 1 and Fertile.grade(1.0) == 2 and Fertile.grade(1.35) == 3 and Fertile.grade(2.0) == 3, "four grades")
	for sd in [1, 5, 42]:
		var t := Terrain.of(sd); var sp := SpiceField.new(t, Data.RESERVE); var again := SpiceField.new(t, Data.RESERVE)
		ok(sp.nat.fat_bytes() == again.nat.fat_bytes() and sp.nat.fat_bytes().size() == 65536, "world %d: the same map every time" % sd)
		var bytes := sp.nat.fat_bytes(); var am := sp.nat.amounts(); ok(range(65536).all(func(k): return (bytes[k] > 0) == (am[k] > 0.0)), "world %d: a picture of the fields alone" % sd)
		for e in Data.ERGS.size():
			var cells := soil_(sp, e); var sum := 0.0; var best := Vector2.ZERO; var top := 0.0; var far := 0.0; var fars := 0; var r := float(Data.ERGS[e].r); var rock := t.outposts[e]
			for c: Vector2 in cells:
				var y := sp.rich_soil(c); sum += y
				if y > top: top = y; best = c
				if e == 0: ok(Fertile.grade(y) == 2, "world %d: all of the first meadow is good, %.2f at %s" % [sd, y, c]); continue
				if Fertile.grade(y) == 3: ok(range(1, Data.ERGS.size()).any(func(i): return c.distance_to(t.outposts[i]) < 52.0 + float(F.none) * Data.ERGS[i].r), "world %d, field %d: rich only near a stronghold rock, %.0f m from its own" % [sd, e, c.distance_to(rock)])   # that of a neighbour may reach over
				if c.distance_to(rock) > 52.0 + float(F.none) * r: far += y; fars += 1
			if e == 0: ok(Fertile.grade(sum / cells.size()) == 2, "world %d: the first meadow is good, %.2f" % [sd, sum / cells.size()]); continue
			ok(top >= 1.4 and Fertile.grade(top) == 3 and best.distance_to(rock) <= 52.0 + (float(F.full) + float(F.none)) * 0.5 * r, "world %d, field %d: the best ground, %.2f, is rich and by the rock, %.0f m" % [sd, e, top, best.distance_to(rock)])
			ok(fars > 0 and far / fars < float(F.grades[2].from) and far / fars < top - 0.4, "world %d, field %d: the far side is poorer, %.2f" % [sd, e, far / maxi(fars, 1)])
	ok(SpiceField.new(Terrain.of(1), Data.RESERVE).nat.fat_bytes() != SpiceField.new(Terrain.of(5), Data.RESERVE).nat.fat_bytes(), "another world, another map")
	var bare := NativeSpice.new(); var erg := PackedFloat32Array(); for i in Data.ERGS.size(): var c := Data.erg_center(i); erg.append_array([c.x, c.y, float(Data.ERGS[i].r), float(Data.ERGS[i].share)])
	bare.setup(Terrain.of(5).nat, 5, Data.RESERVE, erg); ok(bare.fat_at(Data.erg_center(0)) == 1.0 and bare.rich_soil(Data.erg_center(3)) == 1.0, "never graded: 1 everywhere")

## Digging goes as fast as the ground there gives, and a house that holds a field takes its share.
func test_fertile_digging() -> void:
	var make := func() -> Sim:
		var world := sim(); world.raid_t = 1e9; world.storm_t = 1e9; world.join(1, "A"); for i in world.claims.size(): world.claims[i] = true
		world.spice.set_claims(world.claims); return world
	var cells := soil_(make.call().spice, 1); var s: Sim = make.call(); cells.sort_custom(func(first, item): return s.spice.rich_soil(first) < s.spice.rich_soil(item))
	@warning_ignore("integer_division")
	var poor: Vector2 = cells[cells.size() / 4]; var rich: Vector2 = cells.back(); var ratio := s.spice.rich_soil(rich) / s.spice.rich_soil(poor); ok(ratio > 1.6, "%.2f times" % ratio)
	var hand := func(c: Vector2) -> float:
		var q: Sim = make.call(); var p: Sim.P = q.players[1]; p.pos = q.terrain.at(c + Vector2(0, 2)); p.yaw = 0.0; p.mine = true; run(q, 5.0); return q.spice.extracted
	var harvester := func(c: Vector2, sub := "") -> float:
		var q: Sim = make.call(); var ent := q.spawn("harvester", c, sub); ent.maxhp = 1e4; ent.hp = 1e4; ent.quiet = 1e9; ent.dig = true; ent.driver = 1; q.threat = -1e6; run(q, 5.0); return ent.hopper
	var spire := func(c: Vector2) -> float:
		var q: Sim = make.call(); q.techs.erase("deep_drill"); var at := Vector2i(floori(c.x * 0.5), floori(c.y * 0.5)); q.fac.add("derrick", at, 0); q.fac.add("belt3", at + Vector2i(2, 0), 0); q.fac.add("crate", at + Vector2i(3, 0), 0); q.fac.add("generator", Vector2i(20, -20), 0).inv = {fuel = 20}; run(q, 60.0); return q.spice.extracted
	for q in [["by hand", hand], ["harvester", harvester], ["behemoth", harvester.bind("behemoth")], ["spire", spire]]:
		var first: float = q[1].call(poor); var item: float = q[1].call(rich); ok(first > 0.0 and absf(item / first - ratio) < ratio * 0.03, "%s: %.1f and %.1f, %.2f for %.2f" % [q[0], first, item, item / first, ratio])
	s = make.call(); var h := s.spawn("harvester", rich); h.maxhp = 1e4; h.hp = 1e4; h.dig = true; h.driver = 1; var cap: float = Data.HARVESTER[2].cap; h.hopper = cap - 1.0; var most := 0.0
	for i in 40: s.tick(); most = maxf(most, h.hopper)
	ok(most <= cap + 0.001 and most > cap - 0.01, "the hopper fills and no more: %.2f of %.0f" % [most, cap])
	# held ground
	s = make.call(); var F: Fertile = s.parts.fertile; var natural := s.spice.rich_soil(rich); var other: Vector2 = soil_(s.spice, 2).filter(func(c): return s.spice.rich_soil(c) > 1.4)[0]
	run(s, 1.5); ok(s.spice.fat_at(rich) == natural and F.state().is_empty(), "without strongholds nothing is held")
	var who := Holds.new(); who.on[1] = true; s.add_part("strongholds", who); run(s, 1.5)
	ok(is_equal_approx(s.spice.fat_at(rich), float(Data.FERTILE.held)) and s.spice.rich_soil(rich) == natural and F.state() == {held = [1]}, "held: %.2f of %.2f" % [s.spice.fat_at(rich), natural])
	ok(s.spice.fat_at(poor) <= float(Data.FERTILE.held) + 0.0001 and s.spice.fat_at(other) == s.spice.rich_soil(other), "no cell gives more, and other fields are free"); ok(s.spice.nat.fat_bytes()[s.spice.nat.index_of(rich)] == roundi(float(Data.FERTILE.held) * 100.0), "so says the picture")
	who.on.clear(); run(s, 1.5); ok(s.spice.fat_at(rich) == natural and F.state().is_empty(), "freed")
	# autopilot: a rich cell further off before a poor one close by, unless the rich one is held
	var am := s.spice.nat.amounts(); var only := PackedFloat32Array(); only.resize(am.size()); var a: int = s.spice.nat.index_of(rich); var b: int = s.spice.nat.index_of(poor); only[a] = am[a]; only[b] = am[b]; s.spice.nat.load_amounts(only)
	var from := rich.lerp(poor, 0.55); ok(s.spice.seek(from, []) == a, "the autopilot goes for the rich cell"); s.spice.set_held(1, true); ok(s.spice.seek(from, []) == b, "and for the near one when it is held")

## Serpents hear more where the ground gives more, and never less than before. A save from before it keeps its manna.
func test_fertile_serpents() -> void:
	var s := sim(); s.raid_t = 1e9; var F: Fertile = s.parts.fertile
	var cells: Array = []; for e in Data.ERGS.size(): cells.append_array(soil_(s.spice, e))
	var of := func(g: int) -> Vector2: return cells.filter(func(c): return Fertile.grade(s.spice.rich_soil(c)) == g and not s.terrain.is_rock(c.x, c.y))[0]
	var rich: Vector2 = cells.filter(func(c): return s.spice.rich_soil(c) >= 1.45)[0]; var good: Vector2 = of.call(2); var lean: Vector2 = of.call(1)
	var gauge := func(c: Vector2) -> float:
		var q := sim(); q.raid_t = 1e9; q.storm_t = 1e9; q.fac.add("thumper", Vector2i(floori(c.x * 0.5), floori(c.y * 0.5)), 0).timer = 30.0; q._second(); return q.threat
	var base := minf(28.0, 14.0) * 0.083 * s.mod("serpent_ears") * s.mod("serpents")
	ok(gauge.call(rich) > gauge.call(good) and gauge.call(good) > base, "rich %.2f, good %.2f, plain %.2f" % [gauge.call(rich), gauge.call(good), base]); ok(is_equal_approx(gauge.call(lean), base), "no slower on poor ground")
	ok(is_equal_approx(F.stir([[rich, 1.0, 0]]), 1.0 + float(Data.FERTILE.ear) * (s.spice.rich_soil(rich) - 1.0)) and F.stir([]) == 1.0, "by the ear")
	ok(is_equal_approx(F.stir([[rich, 3.0, 0], [lean, 1.0, 0]]), (3.0 * F.stir([[rich, 1.0, 0]]) + 1.0) / 4.0), "weighed by how loud")
	s.spice.set_held(1, true); var held: Vector2 = soil_(s.spice, 1).filter(func(c): return s.spice.rich_soil(c) > 1.4)[0]; ok(F.stir([[held, 1.0, 0]]) > 1.4, "held ground is as fertile to a serpent")
	var bare := NativeSpice.new(); var erg := PackedFloat32Array(); for i in Data.ERGS.size(): var c := Data.erg_center(i); erg.append_array([c.x, c.y, float(Data.ERGS[i].r), float(Data.ERGS[i].share)])
	bare.setup(s.terrain.nat, s.seed, s.spice.reserve, erg); ok(bare.amounts() == s.spice.nat.amounts(), "grading moves no manna")
	for f in ["world_0.3.6", "world_0.4.19", "world_0.4.19_latest"]:   # they were written without amounts, so some are put in
		var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://tests/data/%s.bin" % f).decompress(1 << 22, FileAccess.COMPRESSION_ZSTD)); d.amt = SpiceField.new(Terrain.of(d.seed), Data.RESERVE).nat.amounts()
		for k in d.amt.size(): d.amt[k] *= 0.5
		var old := Sim.from_save(d); ok(old != null and old.spice.nat.amounts() == d.amt, "%s: as much manna as it had" % f); if old: old.forget()
