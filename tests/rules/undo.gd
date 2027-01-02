extends "res://tests/rules_spec.gd"
## The ledger of goods, taking back and moving what is built.

# ---------------------------------------------------------------- the ledger
const LedgerPart := preload("res://scripts/sim/parts/ledger.gd")
## [made a minute, used a minute, the same over ten] of an item, as whoever has the page open is told.
func booked(s: Sim, item: String) -> Array: return LedgerPart.decode(s.parts.ledger.nat.pack(0)).get(Data.IDX[item], [0.0, 0.0, 0.0, 0.0]).slice(0, 4)
## A miner on an iron vein, a stream, a fire and a stream into a temple. Its own power comes from that temple.
func iron_line() -> Array:
	var s := sim(); s.join(1, "A"); s.raid_t = 1e9; s.threat = -1e9; s.storm_t = 1e9; s.storage.ore_fe = 0; s.storage.plate = 0; var at := Vector2i.ZERO
	for v in s.terrain.ores: if v.item == "ore_fe": at = Vector2i((v.pos / 2.0).floor()) - Vector2i(1, 1); break
	var m := s.fac.add("miner", at, 0); s.fac.add("belt1", at + Vector2i(2, 0), 0); s.fac.add("belt1", at + Vector2i(3, 0), 0)
	var f := s.fac.add("smelter", at + Vector2i(4, 0), 0); s.fac.set_recipe(f, "plate"); s.fac.add("belt1", at + Vector2i(6, 0), 0); s.fac.add("hub", at + Vector2i(7, -2), 0); s.construction.recount()
	return [s, m, f]
func reads(s: Sim, ore: float, plate: float, when: String) -> void:
	var o := booked(s, "ore_fe"); var p := booked(s, "plate"); var got := [o[0], o[1], o[2], o[3], p[0], p[2]]; var due := [ore, ore, ore, ore, plate, plate]
	for i in 6: ok(absf(got[i] - due[i]) <= due[i] * 0.05, "%s: %.2f, due %.0f (%d)" % [when, got[i], due[i], i])
func test_ledger_line() -> void:
	var h := iron_line(); var s: Sim = h[0]; run(s, 30.0)
	var p := booked(s, "plate"); ok(absf(p[0] - 30.0) <= 4.0 and p[0] == p[2], "half a minute in, it counts by the time there was: %s" % [p])
	run(s, 630.0); ok(s.fac.sat == 1.0 and s.storage.plate > 300, "the line runs: %d" % s.storage.plate); reads(s, 60.0, 30.0, "tier I")
func test_ledger_half_power() -> void:
	var h := iron_line(); var s: Sim = h[0]; s.fac.nat.draw_by(s.fac.home().def.power * 2.0 * s.fac.of("hub").size() / 10.0); run(s, 660.0)
	ok(absf(s.fac.sat - 0.5) < 0.02, "half power: %.3f" % s.fac.sat); reads(s, 30.0, 15.0, "half power")
func test_ledger_tier() -> void:
	var h := iron_line(); var s: Sim = h[0]; s.fac.refit(h[1], 2); s.fac.refit(h[2], 2); run(s, 660.0); reads(s, 90.0, 45.0, "tier II")
func test_ledger_sources() -> void:
	var s := sim(); s.join(1, "A"); s.raid_t = 1e9; s.threat = -1e9; run(s, 2.0); ok(booked(s, "raw_spice")[0] == 0.0, "nothing from nothing")
	var g := s.fac.add("generator", Vector2i(12, 12), 0); var sell := s.fac.add("seller", Vector2i(18, 12), 0); s.construction.recount(); s.fac.nat.put_inv(g.id, Data.IDX.fuel, 3); s.fac.nat.put_inv(sell.id, Data.IDX.gear, 5)
	var e := s.spawn("harvester", s.home()); e.hopper = 40.0; var had: int = s.storage.raw_spice; var talents := s.credits; run(s, 20.0); var count := s.time - 0.0
	var t: Dictionary = LedgerPart.decode(s.parts.ledger.nat.pack(0)); var minute := func(i: int, k: int) -> float: return t[i][k] * minf(60.0, floorf(count - 0.05)) / 60.0
	ok(absf(minute.call(Data.IDX.raw_spice, 0) - (s.storage.raw_spice - had)) < 2.5 and s.storage.raw_spice > had, "what a harvester brings is made: %.1f of %d" % [minute.call(Data.IDX.raw_spice, 0), s.storage.raw_spice - had])
	ok(booked(s, "fuel")[1] > 0.0 and booked(s, "gear")[1] > 0.0, "burnt and sold is used: %s %s" % [booked(s, "fuel"), booked(s, "gear")])
	var c: Array = t[Data.KEYS.size()]; ok(c[0] > 0.0 and s.credits > talents, "talents earned: %s" % [c]); s.credits -= 500.0; run(s, 2.0); ok(LedgerPart.decode(s.parts.ledger.nat.pack(0))[Data.KEYS.size()][1] > 0.0, "and spent")
	ok(t[Data.KEYS.size() + 1][0] >= 160.0, "power, in kW: %s" % [t[Data.KEYS.size() + 1].slice(0, 4)])
	var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); run(u, 3.0); ok(booked(u, "plate")[0] == 0.0, "what a save brings along is not made again")
## What the ledger tells of an item over a span: [made, used] a minute.
func spanned(s: Sim, item: String, span: int) -> Array: return LedgerPart.decode(s.parts.ledger.nat.pack(span)).get(Data.IDX[item], [0, 0, 0, 0, 0.0, 0.0]).slice(4, 6)
## Counts `n` of an item as brought in, over `secs` seconds. The part alone, so that hours are quick.
func count_(s: Sim, item: String, count: int, secs: int) -> void:
	var L: Part = s.parts.ledger; L.tick(0.1)
	for i in secs: L.got(item, count); L.second()
func test_ledger_spans() -> void:
	var s := sim(); count_(s, "plate", 2, 3600); count_(s, "plate", 0, 600)
	var due := [0.0, 120.0 * 3000.0 / 3600.0, 120.0 * 3600.0 / 4200.0, 120.0 * 3600.0 / 4200.0]
	for span in 4: var v := spanned(s, "plate", span); ok(absf(v[0] - due[span]) < 2.0 and v[1] == 0.0, "span %d: %s, due %.0f" % [span, v, due[span]])
	var b: PackedByteArray = s.parts.ledger.nat.pack(2); ok(b[2] == 2 and LedgerPart.decode(b)[Data.KEYS.size() + 1].size() == 8, "it says which span"); ok(s.parts.ledger.nat.pack(9)[2] == 0 and s.parts.ledger.nat.pack(-1)[2] == 0, "anything else is ten minutes")
	count_(s, "plate", 0, 36000); ok(spanned(s, "plate", 2)[0] == 0.0 and spanned(s, "plate", 3)[0] > 0.0, "the whole garden forgets nothing")
	ok(not LedgerPart.decode(s.parts.ledger.nat.pack(2)).has(Data.IDX.plate) and LedgerPart.decode(s.parts.ledger.nat.pack(3)).has(Data.IDX.plate), "only rows with something in the span")
func test_ledger_saved() -> void:
	var s := sim(); s.join(1, "A"); count_(s, "plate", 3, 4000); count_(s, "gear", 1, 100); var L: Part = s.parts.ledger
	var had := []; for span in 4: had.append([spanned(s, "plate", span), spanned(s, "gear", span), LedgerPart.decode(L.nat.pack(span))[Data.IDX.plate][6]])
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); ok(d.parts.has("ledger"), "saved")
	for way in [d, bytes_to_var(var_to_bytes(s.saving.to_pass([1])))]:
		var u := Sim.from_save(way.duplicate(true)); var U: Part = u.parts.ledger
		ok(U.keep().n == d.parts.ledger.n, "and saved again before a tick")
		run(u, 2.0)
		for span in 4:
			var p := spanned(u, "plate", span); var g := spanned(u, "gear", span); var row: PackedByteArray = LedgerPart.decode(U.nat.pack(span))[Data.IDX.plate][6]
			ok(absf(p[0] - had[span][0][0]) < 3.0 and p[0] > 0.0 and absf(g[0] - had[span][1][0]) < 3.0 and row.size() >= had[span][2].size() - 1, "span %d is there: %s %s, was %s" % [span, p, g, had[span]])
		ok(booked(u, "plate")[0] == 0.0, "the minute begins anew, and nothing is counted twice")
	# a good that is known no more is left out, the others stay where they are
	var other := PackedStringArray(Data.KEYS); other[Data.IDX.gear] = "no such thing"; var count := NativeLedger.new(); ok(count.load(L.nat.save(PackedStringArray(Data.KEYS)), other), "read by name")
	var t: Dictionary = LedgerPart.decode(count.pack(3)); ok(t.has(Data.IDX.plate) and not t.has(Data.IDX.gear), "and the unknown one is dropped")
	ok(sim().parts.ledger.keep().is_empty() and not sim().to_save().parts.has("ledger"), "nothing counted, nothing saved")
## A ledger that cannot be read begins anew, and the world opens.
func test_ledger_damaged() -> void:
	var s := sim(); count_(s, "plate", 3, 100); var d: Dictionary = s.to_save(); var good: Dictionary = d.parts.ledger
	var junk := PackedByteArray(); junk.resize(200); junk.fill(77); var cut: PackedByteArray = good.z.slice(0, good.z.size() / 2)
	for bad in [{}, {n = good.n}, {z = good.z}, {n = "1", z = good.z}, {n = -5, z = good.z}, {n = 1 << 40, z = good.z}, {n = NAN, z = good.z}, {n = good.n, z = "x"}, {n = good.n, z = junk}, {n = 200, z = junk.compress(FileAccess.COMPRESSION_ZSTD)}, {n = good.n, z = PackedByteArray()}]:
		var wide: Dictionary = d.duplicate(true); wide.parts.ledger = bad; var world := Sim.from_save(wide); run(world, 2.0); ok(spanned(world, "plate", 3)[0] == 0.0, "begins anew: %s" % [bad.keys()])
	var w: Dictionary = d.duplicate(true); w.parts.ledger = 7; var u := Sim.from_save(w); run(u, 2.0); ok(spanned(u, "plate", 3)[0] == 0.0, "nor a number")
	ok(not NativeLedger.new().load(cut, PackedStringArray(Data.KEYS)), "cut off")
## A late world: a hundred goods, every slot of every span full of uneven numbers.
func test_ledger_saved_size() -> void:
	var s := sim(); var L: Part = s.parts.ledger; L.tick(0.1); var rng := RandomNumberGenerator.new(); rng.seed = 4
	var goods: Array = Data.ITEMS.keys().slice(0, 100)
	for i in 72000:
		if i % 7 == 0: for k in goods: L.got(k, rng.randi_range(0, 600))
		L.second()
	var t := Time.get_ticks_usec(); var d := L.keep(); var us := Time.get_ticks_usec() - t; var sent: int = L.nat.pack(3).size()
	print("  tick ledger saved, %d goods, the most there are: %d bytes (%d unpacked) in %.1f ms, %d bytes told" % [goods.size(), d.z.size(), d.n, us / 1000.0, sent])
	ok(d.z.size() < 60000 and us < 30000, "small and quick: %d bytes, %d us" % [d.z.size(), us])
## Told once a second, to those only who have the page open.
func test_ledger_told() -> void:
	var s := sim(); s.raid_t = 1e9; var got := {1: 0, 2: 0}; var other := []
	s.emit = func(m, _d, to = 0): if m == "ledger": if to in got: got[to] += 1
	else: other.append(to)
	s.join(1, "A"); s.join(2, "B"); run(s, 5.0); ok(got == {1: 0, 2: 0} and other.is_empty(), "closed, nothing is sent: %s" % [got])
	s.request(1, "ledger", [true]); ok(got[1] == 1, "at once when it opens"); s.request(1, "ledger", [true]); s.request(1, "ledger", [false]); s.request(1, "ledger", [true]); ok(got[1] == 1, "and not twice in a second: %d" % got[1])
	for i in 4: s.request(1, "ledger", [true]); s.request(2, "ledger", [true]); run(s, 2.5)
	ok(got[1] >= 9 and got[1] <= 11 and got[2] >= 9 and got[2] <= 11, "once a second to each: %s" % [got])
	s.leave(2); got = {1: 0, 2: 0}; s.emit = func(m, _d, to = 0): if m == "ledger": got[to] = got.get(to, 0) + 1
	run(s, 3.0); ok(got[1] >= 2 and got[2] == 0, "who leaves is dropped: %s" % [got])
	run(s, 8.0); got[1] = 0; run(s, 5.0); ok(got[1] == 0 and s.parts.ledger.watching.is_empty(), "one who says nothing any more is dropped: %s" % [got])
	s.request(1, "ledger", [true]); s.request(1, "ledger", [false]); got[1] = 0; run(s, 5.0); ok(got[1] == 0, "closed again, nothing"); s.request(1, "ledger", ["yes"]); ok(s.parts.ledger.watching.is_empty(), "only true opens")
func test_ledger_two_watch() -> void:
	var s := sim(); s.raid_t = 1e9; var got := {1: [], 2: [], 3: []}
	s.emit = func(m, d, to = 0): if m == "ledger": got[to].append(d)
	for i in 3: s.join(i + 1, "P%d" % i)
	run(s, 3.0); s.request(1, "ledger", [true, 1]); s.request(2, "ledger", [true, 3]); s.request(3, "ledger", [true, 3]); ok(got[1].size() == 1 and got[1][0][2] == 1 and got[2][0][2] == 3, "each their own span, at once")
	run(s, 2.5); ok(got[1].all(func(d): return d[2] == 1) and got[2].all(func(d): return d[2] == 3) and got[1].size() >= 3, "and so it goes on"); ok(is_same(got[2].back(), got[3].back()) or got[2].back() == got[3].back(), "packed alike for the same span")
	run(s, 0.3); var had: int = got[1].size(); for i in 40: s.request(1, "ledger", [true, i % 4])
	ok(got[1].size() <= had + 1, "who goes to and fro in one moment is answered once: %d" % (got[1].size() - had)); run(s, 1.1); ok(got[1].back()[2] == 3, "and then gets what was asked last")
	had = got[1].size(); s.parts.ledger._sent[1] = s.time - 0.3; s.request(1, "ledger", [true, 2]); ok(got[1].size() == had + 1 and got[1].back()[2] == 2, "another span does not wait a second")
	for bad in [7, -1, 1.5, "2", null, [2]]: run(s, 1.1); s.request(1, "ledger", [true, bad]); run(s, 1.1); ok(got[1].back()[2] == 0, "%s is ten minutes" % [bad])
func test_ledger_cost() -> void:
	var s := sim(); s.raid_t = 1e9; Stage.base(s); s.construction.recount(); run(s, 60.0); var L: Part = s.parts.ledger
	var t := Time.get_ticks_usec(); for i in 1000: L.second()
	var a := (Time.get_ticks_usec() - t) / 1000.0; t = Time.get_ticks_usec(); for i in 200: L.nat.pack(3)
	var b := (Time.get_ticks_usec() - t) / 200.0; var size: int = L.nat.pack(3).size()
	print("  tick ledger, %d buildings: %.1f us a second to count, %.0f us to pack %d bytes" % [s.fac.all.size(), a, b, size]); ok(a < 200.0 and b < 3000.0 and size > 100, "next to nothing")

# ---------------------------------------------------------------- take it back
## Every good of the crew, wherever it is.
func goods_(s: Sim) -> Dictionary:
	var r := s.storage.duplicate()
	for b: Factory.B in s.fac.all.values():
		for d: Dictionary in [Factory.worth(b, s.covenant), {} if b.kind == "shell" or b.kind in Factory.RAILS else b.inv, {} if b.kind == "shell" or b.kind in Factory.RAILS else b.out]: for k in d: r[k] = r.get(k, 0) + d[k]
	for p: Sim.P in s.players.values(): for k in p.pack: r[k] = r.get(k, 0) + p.pack[k]
	return r
func stand_(s: Sim) -> Array:   # all that stands, and the stores
	var r := s.fac.all.values().map(func(b): return [b.id, b.type, b.pos, b.rot, b.tier, snappedf(b.hp, 0.01), b.recipe, b.filter, {} if b.kind == "shell" or b.kind in Factory.RAILS else b.inv]); r.sort_custom(func(x, y): return x[0] < y[0])
	var st := {}; for k in s.storage: if s.storage[k]: st[k] = s.storage[k]
	return [r, st, s.gifts.duplicate(), s.beds.duplicate()]
func test_undo_deeds() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; var heard: Array = q[1]; var u: Undo = s.parts.undo
	var had := [stand_(s)]; var back := func(what: String) -> void: s.request(1, "undo", []); ok(stand_(s) == had[0], "%s is taken back: %s" % [what, spent_goods_(had[0][1], s)])
	s.request(1, "build", ["smelter", Vector2i(14, 14), 0]); ok(s.fac.at(Vector2i(14, 14)) != null, "built"); back.call("a building")
	s.request(1, "line", ["belt1", range(12).map(func(i): return [Vector2i(12 + i, 20), 0])]); ok(s.fac.belts == 12 and u.deeds[1].size() == 1, "a line is one deed"); back.call("a line")
	for t in [["belt1", "belt2"], ["belt2", "belt1"], ["belt1", "belt3"], ["belt3", "belt1"]]:   # of what a stream of another kind counted for, nothing is there twice
		var before: Array = had[0]; s.request(1, "build", [t[0], Vector2i(12, 20), 0]); had[0] = stand_(s); s.request(1, "build", [t[1], Vector2i(12, 20), 0]); ok(s.fac.at(Vector2i(12, 20)).type == t[1], "drawn over"); back.call("%s over %s" % [t[1], t[0]]); had[0] = before; back.call("and the first")
	s.request(1, "build", ["room", Vector2i(20, 24), 0]); ok(s.fac.shell.size() > 20 and u.deeds[1].size() == 1, "a room is one deed: %d" % s.fac.shell.size()); back.call("a room")
	s.request(1, "build", ["smelter", Vector2i(14, 14), 0, 3]); ok(s.fac.at(Vector2i(14, 14)).tier == 3, "a third tier at once"); back.call("one of a higher tier")
	heard.clear(); s.request(1, "undo", []); ok(told_(heard, "toast") == [["toast", ["Nothing to take back", "info"], 1]], "nothing left: %s" % [told_(heard, "toast")])
	# raised and lowered
	s.request(1, "build", ["smelter", Vector2i(14, 14), 0]); var b := s.fac.at(Vector2i(14, 14)); b.inv = {ore_fe = 5}; had[0] = stand_(s)
	s.request(1, "raise", [[b.id], 3]); ok(b.tier == 3, "raised"); back.call("a raise"); s.request(1, "raise", [[b.id], 3]); had[0] = stand_(s); s.request(1, "raise", [[b.id], 1]); back.call("a lowering")
	s.request(1, "raise", [[b.id], 1]); had[0] = stand_(s); s.request(1, "raise", [[b.id], 4]); back.call("a fourth tier")
	# dismantled, with what was in it, and the bed
	for t in [["smelter", Vector2i(18, 14)], ["crate", Vector2i(22, 14)], ["sorter", Vector2i(12, 26)], ["port", Vector2i(16, 26)]]:
		s.request(1, "build", [t[0], t[1], 1]); var built := s.fac.at(t[1])
		if built == null: continue
		if t[0] == "crate": built.inv = {plate = 30, gear = 2}; s.storage.plate -= 30; s.storage.gear -= 2
		if t[0] == "sorter": s.request(1, "filter", [built.id, "gear"])
		built.hp = built.maxhp * 0.6; had[0] = stand_(s); s.request(1, "remove", [built.id]); ok(s.fac.at(t[1]) == null, "%s gone" % t[0]); back.call("dismantling a " + t[0])
	s.request(1, "build", ["room", Vector2i(24, 14), 0]); s.request(1, "build", ["bed", Vector2i(25, 15), 0]); var bed := s.fac.at(Vector2i(25, 15)); ok(bed != null and s.beds.A == bed.id, "a bed")
	had[0] = stand_(s); s.request(1, "remove", [bed.id]); back.call("dismantling a bed"); ok(s.fac.at(Vector2i(25, 15)) != null and s.beds.A == s.fac.at(Vector2i(25, 15)).id, "who slept there has it again")
	# goods that are no longer there
	var c := s.fac.at(Vector2i(22, 14)); c.hp = c.maxhp; s.request(1, "remove", [c.id]); heard.clear(); var worth: int = Data.cost_in("crate", "").get("plate", 0); s.storage.plate = worth + 10
	@warning_ignore("incompatible_ternary")
	s.request(1, "undo", []); c = s.fac.at(Vector2i(22, 14)); ok(c != null and c.inv.get("plate", 0) == 10 and c.inv.get("gear") == 2 and s.storage.plate == 0, "as far as they are there: %s" % [c.inv if c else null]); ok(told_(heard, "toast").size() == 1, "and it is said: %s" % [told_(heard, "toast")]); s.storage.plate = 1000
	# turning a belt, replacing one, and a lamp on its track
	s.request(1, "build", ["belt1", Vector2i(30, 20), 0]); had[0] = stand_(s); s.request(1, "build", ["belt1", Vector2i(30, 20), 1]); ok(s.fac.at(Vector2i(30, 20)).rot == 1, "turned"); back.call("turning")
	s.request(1, "build", ["belt2", Vector2i(30, 20), 1]); ok(s.fac.at(Vector2i(30, 20)).type == "belt2", "replaced"); back.call("replacing a belt")
	s.request(1, "build", ["track", Vector2i(30, 24), 0]); s.request(1, "build", ["beacon", Vector2i(30, 24), 0]); ok(s.fac.at(Vector2i(30, 24)).type == "beacon", "a lamp")
	s.request(1, "undo", []); ok(s.fac.at(Vector2i(30, 24)).type == "track", "its track again"); s.request(1, "undo", []); ok(s.fac.at(Vector2i(30, 24)) == null and s.fac.at(Vector2i(30, 20)).type == "belt1", "and the track goes too")
	s.request(1, "build", ["track", Vector2i(30, 24), 0]); s.request(1, "build", ["beacon", Vector2i(30, 24), 0]); had[0] = stand_(s); s.request(1, "remove", [s.fac.at(Vector2i(30, 24)).id]); back.call("dismantling a lamp")
	s.request(1, "remove", [s.fac.at(Vector2i(30, 24)).id]); s.request(1, "undo", []); s.request(1, "undo", []); s.request(1, "undo", []); ok(s.fac.at(Vector2i(30, 24)) == null, "a lamp twice taken down, and still lamp and track go by their deeds")
	# a wall with the roof that fell with it
	var count := s.fac.shell.size(); for t in ["floor", "panel", "roof"]: s.request(1, "build", [t, Vector2i(20, 30), 0])
	ok(s.fac.shell.size() == count + 3, "a corner: %d" % s.fac.shell.size()); had[0] = stand_(s); s.request(1, "remove", [s.fac.piece(Vector2i(20, 30), 2).id]); ok(s.fac.shell.size() == count + 1, "the roof fell with the wall"); back.call("a wall with its roof")

## A whole area in a frame: what goes, that everybody hears of it once, and that one undo brings all of it back.
func test_undo_area() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; var heard: Array = q[1]; var p: Sim.P = q[2]; var u: Undo = s.parts.undo
	var pick := func(r: Rect2i, far := 60.0) -> Array: return Region.clear(s.fac, r, p.p2(), far).map(func(b): return b.id)
	s.request(1, "build", ["room", Vector2i(20, 24), 0]); s.request(1, "build", ["smelter", Vector2i(14, 14), 0, 3]); s.request(1, "line", ["belt1", range(6).map(func(i): return [Vector2i(12 + i, 20), 0])]); s.request(1, "build", ["crate", Vector2i(20, 24), 0])
	s.request(1, "build", ["track", Vector2i(12, 22), 0]); s.request(1, "build", ["beacon", Vector2i(12, 22), 0]); s.request(1, "build", ["bed", Vector2i(21, 25), 0]); ok(s.fac.at(Vector2i(21, 25)) != null and s.fac.at(Vector2i(20, 24)) != null, "in the room")
	var chest := s.fac.at(Vector2i(20, 24)); chest.inv = {plate = 40}; s.storage.plate -= 40; var smelter := s.fac.at(Vector2i(14, 14)); smelter.hp = smelter.maxhp * 0.5
	var all := Rect2i(10, 10, 30, 30); var had := stand_(s); var ids: Array = pick.call(all); ok(ids.size() == s.fac.all.values().filter(func(b): return b.type != "hub" and all.has_point(b.pos)).size() and ids.size() > 30, "all of it: %d" % ids.size())
	heard.clear(); s.request(1, "clear", [ids]); ok(ids.all(func(id): return not s.fac.all.has(id)) and s.fac.shell.is_empty() and s.fac.at(Vector2i(12, 22)) == null, "gone, the lamp with its track"); ok(told_(heard, "bunlay").size() == 1 and told_(heard, "bdel").size() == 1, "one word for all but the lamp: %s" % [heard.map(func(x): return x[0])])
	var word: Array = told_(heard, "cleared"); ok(word.size() == 1 and word[0][2] == 1 and ids.all(func(id): return id in word[0][1][1]), "whoever asked hears which"); ok(u.deeds[1][-1].kind == "removed" and u.summary(1)[-1][0] == "removed", "one deed")
	s.emit.call("clear_mark", [], 0); heard.clear(); s.request(1, "undo", []); ok(stand_(s) == had, "one undo brings all back: %s" % spent_goods_(had[1], s)); ok(told_(heard, "blay").size() == 1 and told_(heard, "badd").size() <= 1, "told of together: %s" % [heard.map(func(x): return x[0])]); ok(s.fac.belts == 6, "streams run")
	# a floor stays under what stays, a roof goes with its last wall
	var floors: Array = Region.clear(s.fac, Rect2i(20, 24, 2, 2), p.p2(), 60.0).map(func(b): return b.type); ok(not "floor" in Region.clear(s.fac, Rect2i(20, 24, 1, 1), p.p2(), 60.0).map(func(b): return b.type), "a floor under what stays"); ok("crate" in floors and "floor" in floors and floors.find("crate") < floors.find("floor"), "a floor after what stood on it: %s" % [floors])
	s.request(1, "remove", [chest.id if s.fac.all.has(chest.id) else 0]); s.request(1, "undo", [])
	var count := s.fac.shell.size(); for t in ["floor", "panel", "roof"]: s.request(1, "build", [t, Vector2i(30, 32), 0])
	ok(s.fac.shell.size() == count + 3, "a corner"); had = stand_(s); var edge: int = s.fac.piece(Vector2i(30, 32), 2).id; ids = [edge]; heard.clear(); s.request(1, "clear", [ids]); ok(s.fac.piece(Vector2i(30, 32), 1) == null and s.fac.piece(Vector2i(30, 32), 0) != null, "the roof fell"); s.request(1, "undo", []); ok(stand_(s) == had, "both are back")
	ok(s.fac.piece(Vector2i(30, 32), 2) != null and s.fac.shell.values().all(func(b): return s.fac.shell[Factory.key(b.type, b.pos, b.rot)] == b), "asking changed nothing")
	# what is not in reach, not there, not a number, the hub
	ok(pick.call(all, 1.0).is_empty(), "nothing out of reach"); had = stand_(s); var hub: int = s.fac.all.values().filter(func(b): return b.type == "hub")[0].id; heard.clear()
	for bad in [[], [[]], [[hub]], [["a", null, 1 << 40]], ["x"], [{}]]: s.request(1, "clear", bad)
	ok(stand_(s) == had and told_(heard, "cleared").size() == 6 and u.deeds[1][-1].seq != p.seq, "nothing of that does anything"); var here := p.pos; p.pos = s.terrain.at(Vector2(40, 260)); s.request(1, "clear", [s.fac.all.keys()]); ok(stand_(s) == had, "nor from afar"); p.pos = here
	p.dead = 5.0; s.request(1, "clear", [s.fac.all.keys()]); ok(stand_(s) == had, "nor who is dead"); p.dead = 0.0
	s.fac.all[edge].data.stays = true; s.request(1, "clear", [[edge]]); ok(s.fac.all.has(edge), "nor what stays"); s.fac.all[edge].data.erase("stays")

## Taken down and back within the same second, before any part has looked: whatever slows it still does.
func test_undo_slowed() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; s.fac.add("field", Vector2i(14, 14), 0); s.fac.add("smelter", Vector2i(18, 14), 0); var l: Array = ["field", "smelter"].map(func(k): return s.fac.of(k)[0].id)
	s.fac.add("law", Vector2i(24, 24), 0); s.parts.law.laws = [[1, ["night", "", 0, "rest", "smelter"], "A"]]; s.clock = 0.0; s.parts.farm.second(); s.parts.law.second(); var pace := func() -> Array: return l.map(func(ident): return s.fac.pace(ident))
	var had: Array = pace.call(); ok(had == [Data.FARM.alone, 0.0], "slowed: %s" % [had])
	for id in l: s.request(1, "remove", [id]); s.request(1, "undo", [])
	ok(l.all(func(ident): return s.fac.all.has(ident)), "back under their numbers"); s.parts.farm.second(); s.parts.law.second(); ok(pace.call() == had, "and slowed as before: %s" % [pace.call()])
	s.parts.land._open(); s.request(1, "build", ["belt1", Vector2i(30, 20), 0]); var id: int = s.fac.at(Vector2i(30, 20)).id; s.parts.land._thorn(id); s.request(1, "remove", [id]); s.request(1, "undo", []); ok(s.fac.all.has(id) and not s.parts.land.thorns.has(id) and s.fac.pace(id) == 1.0, "a thorn goes with its stream")
## Each kind by its own number: what a tablet laid, a whole area taken down, and what was taken back.
func test_away_by_kind() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; var a: Away = s.parts.away; var row := range(5).map(func(i): return [Vector2i(12 + i, 20), 0]); a.books = {x = a._blank()}; var r: Dictionary = a.books.x
	s.request(1, "line", ["belt1", row]); s.request(1, "build", ["smelter", Vector2i(12, 16), 0]); ok(r.built == {belt1 = 5, smelter = 1}, "by hand: %s" % [r.built])
	s.request(1, "carve", ["Mill", Rect2i(12, 16, 5, 5)]); s.request(1, "tablet_lay", [1, Vector2i(22, 16), 0]); run(s, 0.3); ok(r.built == {belt1 = 10, smelter = 2}, "by a tablet: %s" % [r.built])
	var l: Array = s.parts.chronicles._log.values().filter(func(e): return e.key == "built"); ok(l.size() == 1 and Verses.what("built", l[0].data) == Verses.what("built", ["smelter"]), "the chronicle names what was built, not how many: %s" % [l])
	s.request(1, "undo", []); run(s, 0.3); ok(r.built == {belt1 = 5, smelter = 1}, "the tablet taken back: %s" % [r.built])
	s.request(1, "line", ["belt1", range(3).map(func(i): return [Vector2i(12 + i, 24), 0])]); s.request(1, "build", ["room", Vector2i(24, 26), 0]); ok(r.built == {belt1 = 8, smelter = 1, room = 1}, "more: %s" % [r.built]); s.request(1, "undo", []); s.request(1, "undo", []); ok(r.built == {belt1 = 5, smelter = 1}, "and taken back: %s" % [r.built])
	s.request(1, "clear", [s.fac.all.values().filter(func(b): return b.type in ["belt1", "smelter"]).map(func(b): return b.id)]); ok(r.built.is_empty(), "all of it taken down: %s" % [r.built])

func test_moving() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; var heard: Array = q[1]; var p: Sim.P = q[2]
	var last := func() -> String: var list: Array = told_(heard, "toast"); return list[-1][1][0] if list else ""
	s.request(1, "build", ["room", Vector2i(20, 24), 0]); s.request(1, "build", ["crate", Vector2i(20, 24), 0]); s.request(1, "build", ["smelter", Vector2i(14, 14), 0, 3]); s.request(1, "line", ["belt1", range(6).map(func(i): return [Vector2i(12 + i, 20), 0])]); s.request(1, "build", ["splitter", Vector2i(18, 20), 0])
	var f := s.fac; var smelter := f.at(Vector2i(14, 14)); var chest := f.at(Vector2i(20, 24)); var first := f.at(Vector2i(12, 20)); chest.inv = {plate = 40}; smelter.hp = smelter.maxhp * 0.5; f.set_recipe(smelter, Data.recipes_for("smelter")[1]); smelter.inv = {ore_fe = 3}; smelter.out = {plate = 2}; f.nat.set_mstate(smelter.id, PackedFloat32Array([1, 0.5, 2.0, 0, 1])); first.item = "plate"; f.set_filter(f.at(Vector2i(18, 20)), "1"); s.request(1, "rest", [[smelter.id], true])
	var inv := smelter.inv; var state := f.nat.mstate(smelter.id); var recipe := smelter.recipe; var had := stand_(s)
	# one machine, turned
	heard.clear(); s.request(1, "move", [[smelter.id], Vector2i(30, 14), 1]); ok(f.at(Vector2i(14, 14)) == null and f.at(Vector2i(30, 14)) == smelter and smelter.pos == Vector2i(30, 14) and smelter.rot == 1, "it stands there: %s" % [last.call()])
	ok(smelter.inv == inv and smelter.out == {plate = 2} and f.nat.mstate(smelter.id) == state and smelter.recipe == recipe and smelter.tier == 3 and f.raised[smelter.id] == 3 and absf(smelter.hp / smelter.maxhp - 0.5) < 0.01 and f.worn.has(smelter.id), "with all it had: %s %s" % [smelter.inv, smelter.out])
	ok(f.rested.has(smelter.id) and f.pace(smelter.id) == 0.0 and f.machines.count(smelter) == 1 and f.of("crafter").count(smelter) == 1 and f.count.smelter == 1, "switched off as before, and counted once"); ok(told_(heard, "resettled").size() == 1 and told_(heard, "badd").is_empty() and told_(heard, "bdel").is_empty(), "one word for it")
	var row: Array = f.save().filter(func(r): return r[0] == smelter.id)[0]; ok(row[2] == Vector2i(30, 14) and row[3] == 1 and row[7] == inv, "saved where it stands")
	s.request(1, "undo", []); ok(smelter.pos == Vector2i(14, 14) and smelter.rot == 0 and stand_(s) == had, "and back")
	# a room with all that is in it, and streams beside it, mirrored
	var ids: Array = Region.clear(f, Rect2i(12, 20, 14, 10), p.p2(), 60.0, 1 << 62, Moving.may).map(func(b): return b.id); var count := ids.size(); ok(count == f.shell.size() + 8, "all of it: %d" % count); var l := ids.map(func(i): return f.all[i]); var stock := s.storage.duplicate()
	for way in Pattern.WAYS:
		var to := Moving.places(l, Vector2i(26, 14), way); s.request(1, "move", [ids, Vector2i(26, 14), way]); ok(range(count).all(func(i): return l[i].pos == to[i][0] and l[i].rot == to[i][1]), "way %d: %s" % [way, last.call()])
		ok(chest.inv == {plate = 40} and first.item == "plate" and f.at(chest.pos) == chest and f.shell.size() == count - 8 and f.indoors(chest.pos) and f.falling().is_empty() and f.shell.keys().all(func(k): return Factory.key(f.shell[k].type, f.shell[k].pos, f.shell[k].rot) == k), "whole, with its goods")
		ok(l.filter(func(b): return b.type == "splitter")[0].filter == ("3" if way & 4 else "1"), "a mirrored side"); s.request(1, "undo", []); ok(stand_(s) == had and s.storage == stock, "way %d, and back" % way)
	# overlapping itself is no hindrance
	s.request(1, "move", [ids, Vector2i(13, 21), 0]); ok(first.pos == Vector2i(13, 21), "one step on: %s" % last.call()); s.request(1, "undo", []); ok(stand_(s) == had, "and back")
	# no room: nothing at all
	s.request(1, "build", ["wall", Vector2i(28, 14), 0]); had = stand_(s); heard.clear(); s.request(1, "move", [ids, Vector2i(26, 14), 0]); ok(stand_(s) == had and last.call() == "It does not fit there" and told_(heard, "resettled")[0][1][3] == 0, "refused: %s" % last.call())
	# older deeds know it where it is, and give back what was paid
	s.request(1, "undo", []); s.request(1, "build", ["wall", Vector2i(30, 20), 0]); var wall := f.at(Vector2i(30, 20)); s.request(1, "move", [[wall.id], Vector2i(32, 20), 0]); s.request(2, "move", [[wall.id], Vector2i(33, 20), 0]); s.request(1, "undo", []); ok(wall.pos == Vector2i(30, 20), "over somebody else's: %s" % wall.pos); s.request(1, "undo", []); ok(f.at(Vector2i(30, 20)) == null, "and gone")
	# what carries something, holds something up, cannot be moved or is out of reach
	had = stand_(s); var hub: int = f.all.values().filter(func(b): return b.type == "hub")[0].id; var floor_: int = f.piece(Vector2i(20, 24), 0).id
	for bad in [[], [[], Vector2i.ZERO, 0], [[hub], Vector2i(30, 14), 0], [["a"], Vector2i(30, 14), 0], [[smelter.id, smelter.id], Vector2i(30, 14), 0], [[smelter.id], Vector2i(30, 14), 8], [[smelter.id], Vector2i(30, 14), -1], [[smelter.id], "x", 0], [[1 << 40], Vector2i(30, 14), 0], [[floor_], Vector2i(32, 32), 0], [f.shell.values().filter(func(b): return b.def.layer == 2).map(func(b): return b.id), Vector2i(30, 30), 0], [[smelter.id], Vector2i(300, 14), 0]]: s.request(1, "move", bad); ok(stand_(s) == had, "not this: %s" % [bad])
	# streams cost by the tile: nobody wins by shoving them about
	for i in 6: s.request(1, "build", ["belt1", Vector2i(34, 14 + i), 1])
	var sum := func() -> Dictionary:
		var r := s.storage.duplicate(); for b: Factory.B in f.all.values(): if b.type == "belt1": var c := s.economy.back(Factory.worth(b, s.covenant)); for k in c: r[k] = r.get(k, 0) + c[k]
		return r
	var before: Dictionary = sum.call(); for i in 9: s.request(1, "move", [[f.at(Vector2i(34 if i == 0 else 35 + i - 1, 14)).id], Vector2i(35 + i, 14), 0]); ok(sum.call() == before, "step %d" % i)

func test_undo_rules() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; var heard: Array = q[1]; var a: Sim.P = q[2]; var u: Undo = s.parts.undo; var at := func(x: int) -> Factory.B: return s.fac.at(Vector2i(x, 14))
	var last := func() -> String: var l: Array = told_(heard, "toast"); return l[-1][1][0] if l else ""
	for i in 12: s.request(1, "build", ["wall", Vector2i(12 + i, 14), 0])
	ok(u.deeds[1].size() == Undo.MOST, "ten are kept"); for i in 12: s.request(1, "undo", [])
	ok(at.call(12) != null and at.call(13) != null and at.call(14) == null and at.call(23) == null, "ten are taken back"); ok(last.call() == "Nothing to take back", last.call())
	s.request(2, "build", ["wall", Vector2i(14, 14), 0]); s.request(1, "undo", []); ok(at.call(14) != null, "never another's"); s.request(2, "undo", []); ok(at.call(14) == null, "one's own")
	# afar, dead, in a game
	s.request(1, "build", ["wall", Vector2i(14, 14), 0]); var here := a.pos; a.pos = s.terrain.at(Vector2(40, 200)); heard.clear(); s.request(1, "undo", []); ok(at.call(14) != null and last.call() == "Too far away", "too far: %s" % last.call()); a.pos = here
	a.dead = 3.0; s.request(1, "undo", []); ok(at.call(14) != null, "not while dead"); a.dead = 0.0; s.parts.games.phase = "run"; s.parts.games.who[1] = {}; s.request(1, "undo", []); ok(at.call(14) != null, "not in a game"); s.parts.games.phase = ""; s.parts.games.who.clear(); s.request(1, "undo", []); ok(at.call(14) == null, "but now")
	# a line reaches farther
	a.pos = s.terrain.at(Vector2(40, 180)); s.request(1, "line", ["wall", [[Vector2i(20, 40), 0]]]); ok(s.fac.at(Vector2i(20, 40)) != null, "a line, far off"); s.request(1, "undo", []); ok(s.fac.at(Vector2i(20, 40)) == null, "and back"); a.pos = here
	# what is gone already is passed over
	s.request(1, "build", ["smelter", Vector2i(14, 14), 0]); s.request(1, "build", ["smelter", Vector2i(18, 14), 0]); s.construction.destroy(at.call(18)); var was := s.storage.duplicate(); s.request(1, "undo", []); ok(at.call(14) == null and s.storage != was, "what raiders broke is no deed: the one before")
	# ground taken: said, kept once, then given up
	s.request(1, "build", ["wall", Vector2i(24, 14), 0]); s.request(1, "build", ["wall", Vector2i(26, 14), 0]); s.request(1, "remove", [at.call(26).id]); s.request(2, "build", ["wall", Vector2i(26, 14), 0]); heard.clear()
	s.request(1, "undo", []); ok(last.call().ends_with("Something is already here") and at.call(24) != null, "said: %s" % last.call()); s.request(1, "undo", []); ok(at.call(26) != null and at.call(24) != null, "said once more, and given up"); s.request(1, "undo", []); ok(at.call(24) == null, "and the older deed is not blocked")
	# a tier somebody else changed gives what dismantling gives
	s.request(1, "build", ["smelter", Vector2i(14, 14), 0]); s.request(2, "raise", [[at.call(14).id], 2]); var w := Factory.worth(at.call(14), s.covenant); was = s.storage.duplicate(); s.request(1, "undo", []); ok(at.call(14) == null and w.keys().all(func(k): return s.storage[k] - was[k] == w[k]), "the ordinary refund")
	# a raise that cannot be paid back stays
	s.request(1, "build", ["smelter", Vector2i(14, 14), 0, 3]); s.request(1, "raise", [[at.call(14).id], 1]); for k in s.storage: s.storage[k] = 0
	heard.clear(); s.request(1, "undo", []); ok(at.call(14).tier == 1 and last.call().contains("Missing: "), "stays: %s" % last.call()); for k in Data.ITEMS: s.storage[k] = 1000
	s.request(1, "undo", []); ok(at.call(14).tier == 3, "once the stores hold it")
	# held floors, and who leaves
	s.request(1, "build", ["floor", Vector2i(20, 30), 0]); s.request(2, "build", ["wall", Vector2i(20, 30), 0]); heard.clear(); s.request(1, "undo", []); ok(s.fac.piece(Vector2i(20, 30), 0) != null and last.call().contains("stands on it"), "held: %s" % last.call())
	s.leave(1); ok(not u.deeds.has(1), "gone with them")

## With a tablet: the part `tablets` takes it back, while there is time.
func test_undo_tablet() -> void:
	var q := undo_crew_(); var s: Sim = q[0]; var heard: Array = q[1]; var t = s.parts.tablets
	s.request(1, "build", ["wall", Vector2i(30, 30), 0]); s.request(1, "line", ["belt1", range(5).map(func(i): return [Vector2i(12 + i, 14), 0])]); s.request(1, "carve", ["Row", Rect2i(12, 14, 5, 1)]); var had := stand_(s)
	s.request(1, "tablet_lay", [1, Vector2i(12, 20), 0]); run(s, 0.5); ok(s.fac.belts == 10, "laid: %d" % s.fac.belts); s.request(1, "undo", []); run(s, 0.5); ok(s.fac.belts == 5 and spent_goods_(had[1], s).is_empty(), "taken back: %d %s" % [s.fac.belts, spent_goods_(had[1], s)])
	s.request(1, "tablet_lay", [1, Vector2i(12, 20), 0]); s.request(1, "undo", []); run(s, 0.5); ok(s.fac.belts == 5 and t.jobs.is_empty() and spent_goods_(had[1], s).is_empty(), "also while it is being laid")
	s.request(1, "tablet_lay", [1, Vector2i(12, 20), 0]); run(s, Data.TABLET.back + 2.0); heard.clear(); s.request(1, "undo", []); ok(s.fac.belts == 10 and told_(heard, "toast")[-1][1][0] == "Too late to take the tablet back", "too late: %s" % [told_(heard, "toast")])
	s.request(1, "undo", []); ok(s.fac.belts == 5, "and the line before it is next: %d" % s.fac.belts)

## Nobody ever gains, however two build, raise, take down and take back over each other. And what is taken back at once is back to the last grain.
func test_undo_nobody_gains() -> void:
	seed(7); var worst := ""; var exact := 0; var undone := 0
	for round_ in 40:
		var q := undo_crew_(); var s: Sim = q[0]; s.covenant = ["", "narrow", "toil"][round_ % 3]; if round_ % 4 > 1: var m := Mods_.new(); s.add_part("ma", m); m.m = {build_cost = 1.5}; s.mods_changed()
		for k in Data.ITEMS: s.storage[k] = 60 if round_ % 5 == 0 else 1000   # sometimes there is not enough
		var start := goods_(s); var spot := func() -> Vector2i: return Vector2i(14 + randi() % 8, 14 + randi() % 8)
		for step in 60:
			var who := 1 + randi() % 2; var any: Array = s.fac.all.values().filter(func(built): return built.type != "hub"); var b: Factory.B = any.pick_random() if any else null
			var was := stand_(s); var seq: int = s.players[who].seq; var op := randi() % 12
			match op:
				0: s.request(who, "build", [["smelter", "crate", "bed", "sorter", "belt1", "belt2", "wall", "floor", "panel", "roof", "track", "beacon", "port"].pick_random(), spot.call(), randi() % 4, 1 + randi() % 3 if randi() % 4 == 0 else 1])
				1: var at: Vector2i = spot.call(); var t: String = ["belt1", "belt2", "track", "wall"].pick_random(); s.request(who, "line", [t, range(2 + randi() % 6).map(func(i): return [at + Vector2i(i, 0), 0])])
				2: s.request(who, "build", ["room", spot.call(), randi() % 4])
				3, 4: if b: s.request(who, "raise", [[b.id], 1 + randi() % 4])
				5: if b: s.request(who, "remove", [b.id])
				6: if b and b.kind not in ["shell", "track", "belt", "splitter", "sorter", "tunnel"] and s.storage.get("plate", 0) > 3: var inv := b.inv; inv.plate = inv.get("plate", 0) + 3; b.inv = inv; if b.inv == inv: s.storage.plate -= 3   # goods go into machines
				7: if b: b.hp = b.maxhp * randf_range(0.3, 1.0)
				_: s.request(who, "undo", []); undone += 1
			var now := goods_(s); for k in now: if now[k] > start.get(k, 0): worst = "round %d step %d (%d): %d %s of %d" % [round_, step, op, now[k], k, start.get(k, 0)]
			var l: Array = s.parts.undo.deeds.get(who, [])
			if op < 6 and s.players[who].seq > seq and l and l[-1].seq == s.players[who].seq and randi() % 2:   # at once
				s.request(who, "undo", []); var same: bool = stand_(s).slice(0, 3) == was.slice(0, 3)
				if same: exact += 1
				else: worst = "round %d step %d (%d): not as it was: %s | %s" % [round_, step, op, spent_goods_(was[1], s), [was[0].filter(func(x): return not x in stand_(s)[0]).slice(0, 3), stand_(s)[0].filter(func(x): return not x in was[0]).slice(0, 4), told_(q[1], "toast").slice(-2)]]
			if worst: break
		if worst: break
		for i in 12: s.request(1, "undo", []); s.request(2, "undo", [])
		var end := goods_(s); for k in end: if end[k] > start.get(k, 0): worst = "round %d at the end: %d %s of %d" % [round_, end[k], k, start.get(k, 0)]
	ok(worst == "", worst); ok(exact > 150 and undone > 500, "%d taken back at once, %d asked" % [exact, undone])
