extends "res://tests/rules_spec.gd"
## The behemoth, the leviathan and who carries them.

## The leviathan refines as it digs, is flown to the hub and back, and is lost if nobody calls the airlifter.
func test_leviathan() -> void:
	var s := sim(); s.credits = 1e7; s.level = 0; s.raid_t = 1e9; s.storm_t = 1e9; for k in Data.GIANTS.leviathan.cost: s.storage[k] = 1000
	s.join(1, "A"); s.request(1, "leviathan", []); s.request(1, "leviathan", []); var e := s.crawlers.leviathan(); ok(e != null and s.credits == 1e7 - Data.GIANTS.leviathan.price, "one is bought, no more"); ok(s.count_ents("harvester") == 0, "takes no place in the fleet")
	run(s, 20); ok(e.lift == 0.0 and s.terrain.is_rock(e.pos.x, e.pos.y) and e.pos.distance_to(e.to) < 0.1, "lands on rock at %s" % e.pos); ok(s._tile(e.pos) == null, "beside the buildings")
	s.players[1].pos = s.terrain.at(e.pos + Vector2(60, 0)); s.request(1, "enter", [e.id]); ok(e.driver == 0, "nobody jumps in from far away"); s.players[1].pos = s.terrain.at(e.pos + Vector2(14, 0)); s.request(1, "enter", [e.id]); ok(e.driver == 1, "enters beside the hull")
	s.request(1, "lifter", [e.id]); ok(e.call > 0.0 and e.lift == 0.0, "the cherub needs time"); run(s, 60); ok(e.lift == 0.0 and s.spice.amount_at(e.pos) > 0.0, "flown to a field, manna %.0f" % s.spice.amount_at(e.pos))
	var x := s.spice.extracted; e.dig = true; e.quiet = 1e9; run(s, 10); var raw := s.spice.extracted - x; ok(absf(raw - Data.GIANTS.leviathan.rate * 10.0 * s.spice.fat_at(e.pos)) < 20.0 and absf(e.hopper * 3.0 - raw) < 20.0, "digs %.0f, refined %.0f" % [raw, e.hopper]); ok(raw > 5.0 * 10.0 * s.economy.harv().rate, "several times a harvester")
	s.request(1, "lifter", [e.id]); var had: int = s.storage.refined; s._cap = 5000; run(s, 70); ok(e.lift == 0.0 and s.terrain.is_rock(e.pos.x, e.pos.y) and e.hopper == 0.0 and s.storage.refined > had + 190, "brings it to the stores: %d" % (s.storage.refined - had))
	# left digging: the old serpent takes it, and nothing else is lost
	var l := sim(); l.raid_t = 1e9; l.storm_t = 1e9; var g := l.spawn("harvester", Data.erg_center(0), "leviathan"); g.maxhp = Data.GIANTS.leviathan.hp; g.hp = g.maxhp; g.dig = true; g.quiet = 5.0; run(l, 7); var worm: Sim.Ent = null
	for o in l.ents.values(): if o.sub == "old": worm = o
	ok(worm != null, "an old serpent hears it"); var c := l.credits; run(l, 90); ok(l.crawlers.leviathan() == null and l.credits == c, "cast down, and only that")
	# called in time, with a dock
	var m := sim(); m.raid_t = 1e9; m.storm_t = 1e9; m.fac.add("dock", Vector2i(10, 10), 0); var h := m.spawn("harvester", Data.erg_center(0), "leviathan"); h.maxhp = Data.GIANTS.leviathan.hp; h.hp = h.maxhp; h.dig = true; h.quiet = 1.0; run(m, 6); m.air.summon(h); ok(h.call <= Data.AIRLIFTER.near, "a dock is quicker"); run(m, 90); ok(m.crawlers.leviathan() != null and h.hp == h.maxhp and m.terrain.is_rock(h.pos.x, h.pos.y), "called in time it is safe")
	# the autopilot works by itself, field to hub and back, through a save in the air
	m._cap = 100000; h.auto = true; h.state = "seek"; had = m.storage.refined; run(m, 420); ok(m.crawlers.leviathan() != null and m.storage.refined > had + 1000, "autopilot brings %d" % (m.storage.refined - had))
	if m.crawlers.leviathan() == null: return
	m.air.summon(h); run(m, 25); var r := Sim.from_save(bytes_to_var(var_to_bytes(m.to_save()))); var back := r.crawlers.leviathan(); ok(back != null and back.hopper == h.hopper and back.auto and back.maxhp == h.maxhp, "saved")
	var row := []; for q in m.views.ent_snapshot(): if q[2] == "leviathan": row = q
	ok(Wire.unpack_ents(Wire.pack_ents(1.0, [row])[0])[1][0][2] == "leviathan", "clients know what it is")
	var d := m.to_save(); for q in d.harvesters: q.resize(8)
	ok(SimSaveCheck.sound(d) and Sim.from_save(d).count_ents("harvester") == 1, "a save from before still opens")

## The behemoth brings raw spice, lives through an old worm's bite, limps, mends at home and drives there by itself.
func test_behemoth() -> void:
	var d: Dictionary = Data.GIANTS.behemoth; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s._cap = 3000; var e := s.spawn("harvester", Data.erg_center(0), "behemoth"); e.maxhp = d.hp; e.hp = d.hp; e.quiet = 1e9; e.dig = true
	var x := s.spice.extracted; run(s, 10); var raw := s.spice.extracted - x; ok(absf(raw - d.rate * 10.0 * s.spice.fat_at(e.pos)) < 30.0 and absf(e.hopper - raw) < 1.0, "digs %.0f and keeps it raw: %.0f" % [raw, e.hopper]); e.dig = false
	var o := s.spawn("worm", e.pos, "old"); s.jaws.bite(o); s.ents.erase(o.id); ok(s.crawlers.giant("behemoth") == e and absf(e.hp / e.maxhp - (1.0 - d.bite)) < 0.01, "one bite leaves %.0f %%" % (100.0 * e.hp / e.maxhp)); ok(SimCrawlers.pace("behemoth", e.hp / e.maxhp) < d.speed * 0.95, "and it limps")
	e.pos = s.air.yard(d); e.hopper = 9000.0; var had: int = s.storage.get("raw_spice", 0); run(s, 60); var got: float = s.storage.raw_spice - had; ok(s.storage.raw_spice == 3000 and absf(got + e.hopper + e.dist - 9000.0) < 1.0, "stores full and no mast, nothing lost: %.0f and %.0f" % [got, e.hopper]); var c := s.credits; var left := e.hopper; s.fac.add("mast", Vector2i(60, 60), 0); run(s, 20); ok(e.hopper < 0.5 and absf(s.credits - c - left * d.bulk) < 5.0 and s.storage.raw_spice == 3000 and s.glut.get("raw_spice", 0.0) == 0.0, "with one the rest is sold abroad: %.0f for %.0f" % [left, s.credits - c]); ok(e.hp > d.hp * 0.8, "mends")
	var q := s.spawn("worm", e.pos, "old"); s.jaws.bite(q); s.jaws.bite(q); s.jaws.bite(q); ok(s.crawlers.giant("behemoth") == null, "three bites are the end")
## With full stores a mast on the deck sells the rest abroad, as one on the ground does.
func test_deck_mast_sells() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.join(1, "A"); var d: Dictionary = Data.GIANTS.behemoth; var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = d.hp; e.hp = d.hp; e.pos = s.air.yard(d); e.hopper = 3000.0; s.storage.raw_spice = 1000000
	var c := 0.0; run(s, 5); ok(e.hopper == 3000.0, "no mast: it keeps what it has, %.0f" % e.hopper); c = s.credits; s.fac.extra.mast = true; run(s, 0.5); ok(s.credits > c + 100.0 and e.hopper < 3000.0, "sold: %.0f" % (s.credits - c))
## One airlifter for both: the second call waits, a worm goes before the queue, the autopilot copes, and saves keep both.
func test_airlifter() -> void:
	var heard := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s._cap = 1e6; s.join(1, "A"); s.emit = func(m, d, _p): if m == "toast": heard.append(d[0])
	var two := []; for k in ["leviathan", "behemoth"]: var e := s.spawn("harvester", Data.erg_center(0) + Vector2(50.0 * two.size(), 0), k); e.maxhp = Data.GIANTS[k].hp; e.hp = e.maxhp; e.quiet = 1e9; two.append(e)
	var a: Sim.Ent = two[0]; var b: Sim.Ent = two[1]; s.request(1, "lifter", [a.id]); s.request(1, "lifter", [b.id]); ok(a.call > 0.0 and b.call == 0.0 and b.queue > 0.0 and heard.any(func(t): return "busy" in t), "the second waits: %s" % [heard])
	var row := []; for r in s.views.ent_snapshot(): if r[2] == "behemoth": row = r
	ok(row[11] > 2.5, "clients see it wait"); var both := false; for i in 90: run(s, 1); both = both or (a.lift > 0.0 or a.call > 0.0) and (b.lift > 0.0 or b.call > 0.0)
	ok(not both, "never both at once"); run(s, 60); ok(a.lift == 0.0 and b.lift == 0.0 and s.terrain.is_rock(a.pos.x, a.pos.y) and s.terrain.is_rock(b.pos.x, b.pos.y) and a.pos.distance_to(b.pos) > 30.0, "both home, %.0f m apart" % a.pos.distance_to(b.pos))
	# a third asks first, the one with a worm goes first
	a.pos = Data.erg_center(0); b.pos = a.pos + Vector2(60, 0); a.queue = 1.0; a.to = s.air.yard(Data.GIANTS.leviathan); b.queue = 2.0; b.to = a.to; var o := s.spawn("worm", b.pos + Vector2(300, 0), "old"); o.state = "approach"; o.tid = b.id; s.air.next_lift(); ok(b.call > 0.0 and a.queue > 0.0, "the one with a serpent goes first"); s.ents.erase(o.id)
	# the airlifter is taken for good: the behemoth drives home, the leviathan waits
	b.call = 0.0; a.queue = 0.0; a.call = 1e9; b.hopper = Data.GIANTS.behemoth.cap; b.auto = true; b.state = "seek"; b.pos = Data.erg_center(0); had_ = s.storage.get("raw_spice", 0); for i in 40: run(s, 10); if b.hopper < 1.0: break
	ok(b.hopper < 1.0 and s.storage.raw_spice > had_ + 10000, "drove home and unloaded %d" % (s.storage.raw_spice - had_))
	# both on autopilot for ten minutes
	a.call = 0.0; for e in two: e.auto = true; e.state = "seek"; e.queue = 0.0; e.hopper = 0.0
	var r0: int = s.storage.get("refined", 0); var w0: int = s.storage.raw_spice; run(s, 600); ok(s.crawlers.giant("behemoth") != null and s.crawlers.leviathan() != null and s.storage.refined > r0 + 1000 and s.storage.raw_spice > w0 + 5000, "together on autopilot: refined %d, raw %d" % [s.storage.refined - r0, s.storage.raw_spice - w0])
	var back := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(back.crawlers.giants().size() == 2, "saved both")
var had_ := 0

## Somebody flies the airlifter: hook, carry, set down, and what happens when the pilot leaves.
func test_pilot() -> void:
	var heard := []; var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s._cap = 1e6; s.join(1, "A"); s.join(2, "B"); s.emit = func(m, d, _p): if m == "toast": heard.append(d[0])
	s.level = 14; s.techs.behemoth = true; s.credits = 1e7; for k in Data.GIANTS.behemoth.cost: s.storage[k] = 500
	s.request(1, "behemoth", []); var g := s.crawlers.giant("behemoth"); ok(g != null and s.air.crane() != null and s.air.crane().state == "away", "it brings the giant: %s" % [heard]); run(s, 45); var e := s.air.crane(); if g == null or e == null: return
	ok(e.state == "idle" and s.terrain.is_rock(e.pos.x, e.pos.y) and e.pos.distance_to(g.pos) > 30.0, "then it stands by the shack, %.0f m from the giant" % e.pos.distance_to(g.pos))
	var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; a.pos = s.terrain.at(e.pos + Vector2(10, 0)); s.request(1, "enter", [e.id]); ok(e.driver == 1 and a.vehicle == e.id, "anybody can fly it")
	b.pos = s.terrain.at(e.pos + Vector2(10, 0)); s.request(2, "enter", [e.id]); ok(b.vehicle == 0, "one at a time"); s.request(1, "hook", [g.id]); ok(e.hopper == 0.0, "nothing to hook from here")
	s.request(2, "lifter", [g.id]); ok(g.call == 0.0 and g.queue > 0.0 and heard.any(func(t): return "is flying the cherub" in t), "who calls it is told who has it"); g.queue = 0.0
	var fly := func(to: Vector2, up: float) -> void: e.pos = to; e.y = s.terrain.height(to.x, to.y) + up; run(s, 0.2)
	fly.call(g.pos + Vector2(6, 3), 18.0); s.request(1, "hook", [g.id]); ok(int(e.hopper) == g.id and g.lift == 0.0, "hooks on, still on the ground"); run(s, Data.AIRLIFTER.hook + 0.2); ok(g.lift > 0.0, "and holds")
	var field := Data.erg_center(0); fly.call(field, 30.0); ok(g.pos.distance_to(field) < 0.1, "the giant hangs under it"); s.request(1, "drop", []); ok(int(e.hopper) == g.id, "too high to let go")
	var o := s.spawn("worm", field, "old"); var hp := g.hp; s.jaws.bite(o); s.ents.erase(o.id); ok(g.hp == hp, "a serpent cannot reach it there")
	fly.call(field, 1.0); s.request(1, "drop", []); ok(e.hopper == 0.0 and g.lift == 0.0 and g.pos.distance_to(field) < 0.1, "set down on the sand: %s" % [heard.slice(-1)]); var sv := s.to_save()
	fly.call(field, 18.0); s.request(1, "hook", [g.id]); run(s, 3.0); fly.call(field + Vector2(40, 0), 40.0); s.vehicles.leave_wheel(a); run(s, 0.3); ok(e.state == "away" and g.lift > 0.5, "without a pilot it takes the giant home by itself"); run(s, 60.0); ok(g.lift == 0.0 and s.terrain.is_rock(g.pos.x, g.pos.y) and e.state == "idle", "both home: %s" % e.state)
	a.pos = s.terrain.at(e.pos + Vector2(10, 0)); s.request(1, "enter", [e.id]); fly.call(field, 60.0); s.vehicles.leave_wheel(a); run(s, 90.0); ok(e.state == "idle" and s.terrain.is_rock(e.pos.x, e.pos.y) and absf(e.y - s.terrain.height(e.pos.x, e.pos.y)) < 0.2, "left in the air it flies home, %.0f m to go" % e.pos.distance_to(e.to))
	var back := Sim.from_save(bytes_to_var(var_to_bytes(sv))); ok(back.air.crane() != null and back.air.crane().hopper == 0.0 and back.crawlers.giants().size() == 1, "saved"); run(back, 3.0); ok(back.crawlers.giant("behemoth").lift == 0.0, "and at rest when opened")

## Whatever the sim can send about vehicles and worms must be in the lists of Wire, or every client fails on every snapshot.
func test_giants_wire() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/sim/sim.gd"); for f in DirAccess.get_files_at("res://scripts/sim/core"): if f.ends_with(".gd"): src += FileAccess.get_file_as_string("res://scripts/sim/core/" + f)
	var re := RegEx.create_from_string("\\b\\w+\\.state = \"(\\w+)\""); var states := {}; for m in re.search_all(src): states[m.get_string(1)] = true
	for k in states: ok(k in Wire.STATES, "state %s travels" % k)
	var s := sim(); var rows := 0
	for sub in Data.GIANTS.keys() + ["old", ""]:
		var e := s.spawn("worm" if sub == "old" else "harvester", Vector2(300, 40), sub); e.maxhp = 100.0; e.hp = 60.0; e.hopper = 1234.5
		for st in states: for x in [[0.0, 0.0, 0.0], [0.4, 0.0, 0.0], [0.0, 12.0, 0.0], [0.0, 0.0, 5.0]]:
			e.state = st; e.lift = x[0]; e.call = x[1]; e.queue = x[2]; var a: Array = s.views.ent_snapshot().filter(func(q): return q[0] == e.id)[0]; var b: Array = Wire.unpack_ents(Wire.pack_ents(1.0, [a])[0])[1][0]; rows += 1
			if b[1] != a[1] or b[2] != a[2] or b[6] != a[6] or absf(b[11] - a[11]) > 0.001 or absf(b[10] - a[10]) > 0.01: ok(false, "%s %s %s arrives as %s" % [sub, st, a, b])
	ok(rows > 100, "%d rows there and back" % rows)

## It comes down clear of walls and rooms, waits when there is no place, and bites reach what people built.
func test_leviathan_yard() -> void:
	var D: Dictionary = Data.GIANTS.leviathan
	var s := Sim.new(5); s.raid_t = 1e9; s.storm_t = 1e9; s.join(1, "A"); s.techs.leviathan = true; s.credits = 1e7; for k in Data.GIANTS.leviathan.cost: s.storage[k] = 100
	s.request(1, "leviathan", []); ok(s.crawlers.leviathan() == null and s.credits == 1e7, "not without a shack, and nothing is paid: %s %s" % [s.credits, s.crawlers.leviathan()])
	s.fac.add("shack", Vector2i(-2, -2), 0); s.construction.recount(); s._cap = s.hub_cap(); var a := s.air.yard(D); ok(a.is_finite(), "room for it at %s" % a); var t := Vector2i(floori(a.x * 0.5) + 2, floori(a.y * 0.5) + 6)
	for q in Factory.kit(t, 0): s.fac.add(q[0], q[1], q[2])
	var b := s.air.yard(D); ok(b.is_finite() and b != a and not s.air.fits(a, s.crawlers.across(a), D), "a room there moves it to %s" % b)
	s.fac.add("airfield", Vector2i(-24, -3), 0); s.players[1].pos = s.terrain.at(Vector2(-42, 4)); s.request(1, "leviathan", []); var e := s.crawlers.leviathan(); ok(e != null, "bought"); if e == null: return
	run(s, 6); t = Vector2i(floori(e.to.x * 0.5), floori(e.to.y * 0.5)); var first := e.to; s.fac.add("wall", t, 0); run(s, 50); ok(e.lift == 0.0 and e.pos.distance_to(first) > 5.0 and s.air.fits(e.pos, s.crawlers.across(e.pos), D, true, e), "a wall built meanwhile: it lands elsewhere")
	# no place at all: it stays where it is and says so
	var heard := []; s.emit = func(m, d, _p): if m == "toast": heard.append(d[0])
	e.pos = Data.erg_center(0); for y in range(-70, 71, 4): for x in range(-70, 71, 4): var v := Vector2i(x, y); if s.fac.at(v) == null and s.fac.piece(v, 0) == null: s.fac.add("floor", v, 0)
	s.air.summon(e); ok(e.call == 0.0 and heard.any(func(q): return "of flat rock near home" in q), "says there is no place: %s" % [heard])
	# a wall near the bite is hurt like any building
	var w := s.fac.add("wall", Vector2i(200, 200), 0); var hp := w.hp; var o := s.spawn("worm", w.center() + Vector2(11, 0), "old"); s.jaws.bite(o); ok(w.hp < hp, "an old serpent breaks walls further out"); var count := NativeWorms.new(); count.setup(s.terrain.nat)
	for i in 60: count.begin(); count.step(1, "circle", i / 60.0, Vector2(300, 300), 0.0, 2.0, 1.0 / 60.0)
	var r: Array = count.rings(); ok(absf(r[0].basis.x.length() / 1.75 - 2.0) < 0.1 and r[0].origin.distance_to(r[1].origin) > 9.0, "and is drawn twice the size")
