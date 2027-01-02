extends "res://tests/rules_spec.gd"
## Streams of goods and what machines make of them.

func test_belts() -> void:
	for q in [["belt1", 120], ["belt2", 300], ["belt3", 600]]:
		var s := sim(); s.level = 0
		var c := s.fac.add("crate", Vector2i(10, 10), 0); c.inv = {plate = 2000}; c.acc = 2000
		for i in 12: s.fac.add(q[0], Vector2i(12 + i, 10), 0)
		var d := s.fac.add("crate", Vector2i(24, 10), 0); for i in 100: s.fac.tick(0.1)
		var b0: int = d.inv.get("plate", 0); for i in 300: s.fac.tick(0.1)
		var rate: int = (d.inv.plate - b0) * 2; ok(absf(rate - q[1]) <= q[1] * 0.08, "%s moves %d/min (want %d)" % [q[0], rate, q[1]])

## A line drawn over what is in its way: which tiles become burrows, and that goods come through.
func test_dive() -> void:
	var s := sim(); var f := s.fac; var o := Vector2i(12, 20); var row := func(count: int, cell := Vector2i(12, 20)) -> Array: return range(count).map(func(i): return [cell + Vector2i(i, 0), 0])
	var plan := func(path: Array, type := "belt1", tier := 1) -> Dictionary: return Dive.plan(f, type, path, tier)
	var ends := func(d: Dictionary) -> Array: return d.path.filter(func(step): return step.size() > 2).map(func(step): return step[0].x - d.path[0][0].x)
	var q: Dictionary = plan.call(row.call(12)); ok(q == {path = row.call(12), under = [], why = ""}, "nothing in the way")
	f.add("belt1", o + Vector2i(3, 0), 1); q = plan.call(row.call(12)); ok(ends.call(q) == [2, 4] and q.path.size() == 11 and q.under.map(func(u): return u[0].x - o.x) == [3] and q.why == "", "under one stream: %s" % [q])
	f.add("belt1", o + Vector2i(5, 0), 3); q = plan.call(row.call(12)); ok(ends.call(q) == [2, 6], "up only where the next one can begin, or go on: %s" % [ends.call(q)])
	f.add("belt1", o + Vector2i(8, 0), 1); q = plan.call(row.call(12)); ok(ends.call(q) == [2, 6, 7, 9], "one burrow after another: %s" % [ends.call(q)])
	q = plan.call(row.call(4)); ok(q.why == "" and q.under.is_empty() and q.path == row.call(4), "it ends in the middle: as it was")
	# what it costs and that it carries
	for k in s.storage: s.storage[k] = 0
	s.storage.plate = 500; s.storage.gear = 50; var p: Sim.P = s.join(1, "Seth"); p.pos = s.terrain.at(Vector2(o) * 2.0); s.techs.erase("sorting"); q = plan.call(row.call(12)); s.request(1, "line", ["belt1", q.path]); ok(f.count.get("tunnel", 0) == 0, "nobody digs who has not learned it"); s.request(1, "undo", [])
	s.techs.sorting = true; var had := s.storage.duplicate(); s.request(1, "line", ["belt1", q.path]); ok(f.count.tunnel == 4 and f.at(o + Vector2i(3, 0)).rot == 1 and had.plate - s.storage.plate == 4 * 6 + q.path.size() - 4 and had.gear - s.storage.gear == 4, "laid and paid: %d plates" % (had.plate - s.storage.plate))
	var from := f.add("crate", o + Vector2i(-2, 0), 0); from.inv = {wire = 30}; from.acc = 30; var to := f.add("crate", o + Vector2i(12, 0), 0); for i in 600: f.tick(0.1)
	ok(to.inv.get("wire", 0) == 30, "all of it comes through: %s" % to.inv)
	q = plan.call(row.call(12), "belt2"); ok(q.why == "" and q.path.all(func(t): return t.size() == 2 and f.at(t[0]).kind == "belt" and f.at(t[0]).type == "belt1") and q.path.size() == 4, "drawn over again with a faster one: the burrows stay: %s" % [q.path.size()])
	s.request(1, "undo", []); ok(f.count.get("tunnel", 0) == 0 and s.storage.plate == had.plate and s.storage.gear == had.gear, "one deed, taken back as one")
	# what cannot be
	o = Vector2i(12, 26); for i in 5: f.add("wall", o + Vector2i(3 + i, 0), 0)
	q = plan.call(row.call(12, o)); ok(ends.call(q) == [2, 8] and q.under.size() == 5, "five tiles"); f.add("wall", o + Vector2i(8, 0), 0); q = plan.call(row.call(12, o)); ok(q.why == Dive.LONG and q.path == row.call(12, o), "six are too many: %s" % q.why)
	o = Vector2i(12, 29); f.add("wall", o + Vector2i(1, 0), 0); f.add("belt1", o, 0); ok(plan.call(row.call(6, o)).why == Dive.BEFORE, "it has to go down somewhere")
	o = Vector2i(12, 32); f.add("wall", o + Vector2i(2, 0), 0); q = plan.call([[o, 0], [o + Vector2i(1, 0), 0], [o + Vector2i(2, 0), 1], [o + Vector2i(2, 1), 1]]); ok(q.why == Dive.BEHIND, "no bend below: %s" % q.why)
	o = Vector2i(12, 36); f.add("tunnel", o, 0); f.add("wall", o + Vector2i(3, 0), 0); ok(plan.call(row.call(8, o).slice(1)).why == Dive.OTHER, "a lone end behind it would take this one for its own"); f.add("tunnel", o + Vector2i(6, 0), 0); ok(plan.call(row.call(5, o).slice(1)).why == Dive.OTHER, "nor in the middle of another")
	o = Vector2i(12, 40); f.add("tunnel", o, 1); f.add("tunnel", o + Vector2i(0, 4), 1); o += Vector2i(-2, 0); ok(ends.call(plan.call(row.call(6, o))) == [1, 3], "under the end of one that runs across"); o += Vector2i(0, 2); ok(ends.call(plan.call(row.call(6, o))) == [], "over one that runs below")
	o = Vector2i(12, 48); f.add("splitter", o + Vector2i(2, 0), 0); ok(plan.call(row.call(6, o)).path.size() == 6, "a parting stays, and the line goes on behind it")
	ok(Dive.tier("belt2", s.techs) == 1 and Dive.tier("belt3", {}) == 1 and Dive.tier("belt3", {express_belts = true}) == 2, "as swift as the stream, if they can")
	# every line that is given back lies as it says, whatever stands there: goods come out at the far end
	seed(7); var some := 0; for round_ in 40:
		var t := sim(); var y := Vector2i(12, 20); for i in range(1, 15): if randf() < 0.4: t.fac.add(["belt1", "wall", "tunnel", "belt2"].pick_random(), y + Vector2i(i, 0), 1 + randi() % 3)
		var d := Dive.plan(t.fac, "belt1", range(16).map(func(i): return [y + Vector2i(i, 0), 0]), 1); if d.why != "" or d.under.is_empty(): continue
		some += 1
		for r: Array in d.path: t.fac.add("tunnel" if r.size() > 2 else "belt1", r[0], r[1])
		var a := t.fac.add("crate", y + Vector2i(-2, 0), 0); a.inv = {wire = 5}; a.acc = 5; var b := t.fac.add("crate", y + Vector2i(16, 0), 0); for i in 300: t.fac.tick(0.1)
		ok(b.inv.get("wire", 0) == 5, "through %s: %s" % [d.path, b.inv])
	ok(some > 8, "enough of them: %d" % some)
func test_logic() -> void:
	var s := sim(); var c := s.fac.add("crate", Vector2i(10, 10), 0); c.inv = {plate = 60, gear = 60}; c.acc = 120
	s.fac.add("belt3", Vector2i(12, 10), 0); var so := s.fac.add("sorter", Vector2i(13, 10), 0); so.filter = "gear"
	s.fac.add("belt3", Vector2i(14, 10), 0); var g := s.fac.add("crate", Vector2i(15, 10), 0)
	s.fac.add("belt3", Vector2i(13, 11), 1); var p := s.fac.add("crate", Vector2i(13, 12), 0)
	for i in 400: s.fac.tick(0.1)
	ok(g.inv.get("gear", 0) == 60 and not g.inv.has("plate"), "sorter straight %s" % g.inv); ok(p.inv.get("plate", 0) == 60, "sorter side %s" % p.inv)
	var t := sim(); var a := t.fac.add("crate", Vector2i(10, 10), 0); a.inv = {plate = 50}; a.acc = 50
	t.fac.add("tunnel", Vector2i(12, 10), 0); t.fac.add("tunnel", Vector2i(17, 10), 0); var e := t.fac.add("crate", Vector2i(18, 10), 0)
	t.fac.add("belt1", Vector2i(14, 10), 1); for i in 400: t.fac.tick(0.1)
	ok(e.inv.get("plate", 0) == 50, "tunnel carries %s" % e.inv)
	var u := sim(); a = u.fac.add("crate", Vector2i(10, 10), 0); a.inv = {plate = 90}; a.acc = 90; u.fac.add("belt3", Vector2i(12, 10), 0); u.fac.add("splitter", Vector2i(13, 10), 0)
	var o := [u.fac.add("crate", Vector2i(14, 9), 0), u.fac.add("crate", Vector2i(12, 11), 0), u.fac.add("crate", Vector2i(12, 8), 0)]
	for i in 400: u.fac.tick(0.1)
	for x in o: ok(absi(x.inv.get("plate", 0) - 30) <= 1, "splitter even %s" % x.inv)

## Flow and what one chooses for it: several goods for an eye, a side that comes first, power in three groups, and what a stream says of itself.
func test_eye_many() -> void:
	for q in [["gear,wire", ["gear", "wire"], ["plate"]], ["!gear,wire", ["plate"], ["gear", "wire"]], ["!", ["gear", "wire", "plate"], []], ["", [], ["gear", "wire", "plate"]]]:
		var s := sim(); var c := s.fac.add("crate", Vector2i(10, 10), 0); c.inv = {plate = 40, gear = 40, wire = 40}; s.fac.add("belt3", Vector2i(12, 10), 0); var so := s.fac.add("sorter", Vector2i(13, 10), 0); s.fac.set_filter(so, q[0])
		s.fac.add("belt3", Vector2i(14, 10), 0); var on := s.fac.add("crate", Vector2i(15, 10), 0); s.fac.add("belt3", Vector2i(13, 11), 1); var off := s.fac.add("crate", Vector2i(13, 12), 0); for i in 400: s.fac.tick(0.1)
		for k in q[1]: ok(on.inv.get(k, 0) == 40 and not off.inv.has(k), "'%s': %s goes on, %s" % [q[0], k, on.inv])
		for k in q[2]: ok(off.inv.get(k, 0) == 40 and not on.inv.has(k), "'%s': %s leaves, %s" % [q[0], k, off.inv])
	for q in [["gear,nothing,wire,gear", "gear,wire"], ["!plate", "!plate"], ["plate,wire,gear,steel,fuel,motor", "plate,wire,gear,steel,fuel"], ["x".repeat(900), ""], ["!!", "!"]]: ok(Factory.proper("sorter", q[0]) == q[1], "%s is %s" % [q[0].left(40), Factory.proper("sorter", q[0])])
	var w := crew_(["A"])[0] as Sim; var e := w.fac.add("sorter", Vector2i(10, 10), 0); w.request(1, "filter", [e.id, "!gear,wire,rubbish"]); ok(e.filter == "!gear,wire", "asked for: " + e.filter); w.request(1, "filter", [e.id, 7]); ok(e.filter == "!gear,wire", "no word at all")
	var had := reopened(w).fac.all[e.id] as Factory.B; ok(had.filter == "!gear,wire", "saved"); ok(Pattern.unpack(Pattern.pack({name = "x", size = Vector2i(1, 1), rows = Pattern.take(w.fac, Rect2i(10, 10, 1, 1)).rows}))[0].rows[0][5] == "!gear,wire", "and carved")
	w.request(1, "filter", [w.fac.add("wall", Vector2i(14, 10), 0).id, "gear"]); ok(w.fac.at(Vector2i(14, 10)).filter == "", "a wall minds nothing")
## A crate gives onto a stream of the first kind, that is parted into streams of the second. [what went to the first side, to the other]
func parted_(kinds: Array, first: String, sec := 60) -> Array:
	var s := sim(); s.fac.add("crate", Vector2i(10, 10), 0).inv = {plate = 4000}; for i in 6: s.fac.add(kinds[0], Vector2i(12 + i, 10), 0)
	var p := s.fac.add("splitter", Vector2i(18, 10), 0); s.fac.set_filter(p, first); var to := []
	for q in [[1, 1], [-1, 3]]: for i in 3: s.fac.add(kinds[1], Vector2i(18, 10 + q[0] * (i + 1)), q[1])
	for y in [14, 5]: to.append(s.fac.add("crate", Vector2i(18, y), 0))
	for i in 100: s.fac.tick(0.1)
	var was := to.map(func(c): return c.inv.get("plate", 0)); for i in sec * 10: s.fac.tick(0.1)
	return range(2).map(func(i): return (to[i].inv.get("plate", 0) - was[i]) * 60 / sec)
func test_first_exit() -> void:
	var q := parted_(["belt1", "belt1"], ""); ok(absi(q[0] - 60) <= 3 and absi(q[1] - 60) <= 3, "even as before: %s" % [q])
	for k in ["belt1", "belt2", "belt3"]:
		var most: int = {belt1 = 120, belt2 = 300, belt3 = 600}[k]; q = parted_([k, k], "1", 20 if k == "belt3" else 60); ok(q[0] >= most * 0.95 and q[1] == 0, "%s: all of it goes to the first: %s" % [k, q]); q = parted_([k, k], "3", 20 if k == "belt3" else 60); ok(q[0] == 0 and q[1] >= most * 0.95, "%s: or to the other: %s" % [k, q])
	q = parted_(["belt2", "belt1"], "1"); ok(q[0] >= 114 and q[1] >= 114, "what the first cannot take goes on: %s" % [q]); q = parted_(["belt3", "belt2"], "1"); ok(q[0] >= 285 and q[1] >= 270, "a rushing one is not held up: %s" % [q])
	# fuel for the fires before the rest is sold
	var s := sim(); s.fac.add("crate", Vector2i(10, 10), 0).inv = {fuel = 200}; for i in 2: s.fac.add("belt1", Vector2i(12 + i, 10), 0)
	s.fac.set_filter(s.fac.add("splitter", Vector2i(14, 10), 0), "1"); var fire := s.fac.add("generator", Vector2i(14, 11), 0); var c := s.fac.add("crate", Vector2i(15, 10), 0); run(s, 9.0); ok(fire.inv.get("fuel", 0) > 12 and c.inv.is_empty(), "the fire first: %s %s" % [fire.inv, c.inv]); run(s, 20.0); ok(fire.inv.fuel >= 19 and c.inv.get("fuel", 0) > 20, "and when it is full the rest: %s %s" % [fire.inv, c.inv])
## Two streams end on a third. [what came from behind, what came from the side]
func met_(first: String, back: String, much := true) -> Array:
	var s := sim(); s.fac.add("crate", Vector2i(10, 10), 0).inv = {plate = 4000}; for i in 5: s.fac.add(back, Vector2i(12 + i, 10), 0)
	var at := s.fac.add("belt1", Vector2i(17, 10), 0); for i in 2: s.fac.add("belt1", Vector2i(18 + i, 10), 0)
	s.fac.add("crate", Vector2i(17, 3), 0).inv = {gear = 4000 if much else 20}; for i in 5: s.fac.add("belt1", Vector2i(17, 5 + i), 1)
	s.fac.set_filter(at, first); var c := s.fac.add("crate", Vector2i(20, 10), 0); for i in 1200: s.fac.tick(0.1)
	return [c.inv.get("plate", 0), c.inv.get("gear", 0)]
func test_first_side() -> void:
	for k in ["belt1", "belt3"]:
		var q := met_("2", k); ok(q[0] >= 215 and q[1] <= 3, "%s from behind first: %s" % [k, q]); q = met_("3", k); ok(q[0] <= 5 and q[1] >= 215, "%s from the left first: %s" % [k, q])
	var r := met_("3", "belt1", false); ok(r[1] == 20 and r[0] >= 195, "what is first and has nothing holds nobody up: %s" % [r]); r = met_("1", "belt1"); ok(r[0] + r[1] >= 215, "nothing comes from there: %s" % [r])
	# it stays when the stream is made faster, turns with it, and a mirror changes left for right
	var s := sim(); var b := s.fac.add("belt1", Vector2i(10, 10), 0); s.fac.set_filter(b, "1"); b = s.fac.add("belt2", Vector2i(10, 10), 0); ok(b.filter == "1", "still first on a faster one"); b = s.fac.add("belt3", Vector2i(10, 10), 1); ok(b.filter == "", "not on one that runs elsewhere")
	s.fac.set_filter(b, "3"); s.fac.set_filter(s.fac.add("splitter", Vector2i(11, 10), 0), "2"); var t := Pattern.take(s.fac, Rect2i(10, 10, 2, 1)); ok(Pattern.mirror(t).rows.map(func(x): return x[5]) == ["1", "2"] and Pattern.mirror(Pattern.mirror(t)) == t, "mirrored"); ok(Pattern.turn(t).rows.map(func(x): return x[5]) == ["3", "2"], "turned"); ok(Pattern.sound(t)[0].rows == t.rows, "sound")
	ok(Factory.proper("belt1", "0") == "" and Factory.proper("belt1", "7") == "" and Factory.proper("splitter", "0") == "0" and Factory.proper("splitter", "gear") == "", "only sides")
	s.fac.set_filter(b, ""); ok(s.fac.nat.sides_of(b.id) == 8, "only the parting on its left"); s.fac.remove(s.fac.at(Vector2i(11, 10))); ok(s.fac.nat.sides_of(b.id) == 0, "nothing comes")
func test_stream_reading() -> void:
	for q in [["belt1", 120], ["belt2", 300], ["belt3", 600]]:
		var s := sim(); s.fac.add("crate", Vector2i(10, 10), 0).inv = {plate = 4000}; for i in 12: s.fac.add(q[0], Vector2i(12 + i, 10), 0)
		s.fac.add("crate", Vector2i(24, 10), 0); for i in 150: s.fac.tick(0.1)
		var id := s.fac.at(Vector2i(17, 10)).id; for i in 7: s.fac.tick(0.1); var r := s.fac.nat.reading(id); ok(absf(r[0] - q[1]) < 2.0 and r[1] > 0.95 and r.slice(2) == PackedFloat32Array([Data.IDX.plate]), "%s says %s" % [q[0], r])
		s.fac.remove(s.fac.at(Vector2i(24, 10))); for i in 700: s.fac.tick(0.1)
		var z := s.fac.nat.reading(id); ok(z[0] < 1.0 and z[1] > 0.99 and z.size() == 3, "%s stands full: %s" % [q[0], z])
	# a thin one, and two that become one
	var u := sim(); u.fac.add("turbine", Vector2i(0, 30), 0); var m := u.fac.add("sandpump", Vector2i(10, 10), 0); for i in 10: u.fac.add("belt1", Vector2i(12 + i, 10), 0)
	u.fac.add("sandpump", Vector2i(15, 8), 0); var last := u.fac.at(Vector2i(20, 10)); u.fac.add("crate", Vector2i(22, 10), 0); u.fac.set_rot(m, 0); run(u, 40)
	var a := u.fac.nat.reading(u.fac.at(Vector2i(13, 10)).id); var b := u.fac.nat.reading(last.id); var pace: float = u.faith_boost() * 60.0; ok(absf(a[0] - pace) < 4.0 and absf(a[1] - pace / 120.0) < 0.12, "one pump: %s" % a); ok(b[0] >= a[0] - 1.0, "after the second at least as much: %s" % b)
	var c := crew_(["A"]); var w: Sim = c[0]; var x := w.fac.add("belt1", Vector2i(10, 10), 0); w.request(1, "flow", [x.id]); var heard := told_(c[1], "flow"); ok(heard.size() == 1 and heard[0][1][0] == x.id and heard[0][1][1] == PackedFloat32Array([0.0, 0.0]) and heard[0][2] == 1, "whoever looks hears of it: %s" % [heard])
	for bad in [[], ["x"], [-1], [w.fac.home().id]]: w.request(1, "flow", bad)
	ok(told_(c[1], "flow").size() == 1, "nothing else flows")

func test_gauge() -> void:
	var s := sim(); var f := s.fac.add("smelter", Vector2i(10, 10), 0); s.fac.set_recipe(f, "plate"); f.inv = {ore_fe = 4000}; s.fac.add("belt1", Vector2i(10, 12), 1); var c := s.fac.add("crate", Vector2i(10, 13), 0)
	var full: float = 60.0 / Data.RECIPES.plate.time * Data.RECIPES.plate.output.plate * s.faith_boost(); s.fac.tick(Data.TICK); var g := s.fac.nat.gauge(f.id); ok(g.size() == 7 and absf(g[0] - full) < 0.1 and absf(g[1] - full) < 0.1, "exact from the first tick on: %s of %.1f" % [g, full])
	run(s, 30); g = s.fac.nat.gauge(f.id); ok(absf(g[0] - full) < 0.5 and absf(g[1] - full) < 0.1 and g[2] == Data.BUILDINGS.smelter.power and g[3] == 1.0 and g[4] > 0.0 and g[4] < 1.0 and g[5] == 1.0 and g[6] == 0.0, "at full power: %s" % g)
	var w := s.fac.add("turbine", Vector2i(30, 10), 0); s.storm = 0.0; s.fac.tick(Data.TICK); ok(s.fac.nat.gauge(w.id)[2] == Data.BUILDINGS.turbine.power and s.fac.nat.gauge(w.id)[3] == 1.0, "a wind flower gives %s" % s.fac.nat.gauge(w.id))
	var bows := []; for i in 8: bows.append(s.fac.add("harpoon", Vector2i(30 + i * 3, 20), 0))
	for b: Factory.B in bows: s.fac.set_filter(b, "normal")
	c.inv = {}; run(s, 200); g = s.fac.nat.gauge(f.id); ok(g[3] < 0.6 and absf(g[0] - full * g[3]) < 1.0 and absf(g[1] - full) < 0.1, "short of power: %s" % g)
	for b: Factory.B in bows: s.fac.remove(b)
	f.inv = {}; run(s, 90); g = s.fac.nat.gauge(f.id); ok(g[0] < full * 0.1 and absf(g[1] - full) < 0.1, "starved, the mean falls and the best stays: %s" % g)
	s.fac.set_recipe(f, "wire"); ok(s.fac.nat.gauge(f.id)[0] == 0.0 and s.fac.nat.gauge(c.id).size() == 7 and s.fac.nat.gauge(999999).is_empty(), "another recipe starts anew")
	var q := crew_(["A", "B"]); var u: Sim = q[0]; var m := u.fac.add("smelter", Vector2i(10, 10), 0); m.inv = {ore_fe = 5, ore_cu = 9}; u.request(1, "flow", [m.id]); var heard := told_(q[1], "flow")
	ok(heard.size() == 1 and heard[0][2] == 1 and heard[0][1].size() == 5 and heard[0][1][0] == m.id and heard[0][1][1].size() == 7 and heard[0][1][2] == PackedInt32Array([Data.IDX.ore_cu, 9, Data.IDX.ore_fe, 5]) and heard[0][1][3].is_empty() and heard[0][1][4] == 14, "only who asks, the largest first: %s" % [heard])
	for bad in [[], ["x"], [-1], [999999], [u.fac.home().id]]: u.request(1, "flow", bad)
	ok(told_(q[1], "flow").size() == 1, "the hub says nothing")
	var v := farm_sim([["field", Vector2i(10, 10)]]); var e: Factory.B = v.fac.of("field")[0]; e.inv = {water = 400}; grow(v, 20.0); var k: float = 60.0 / Data.RECIPES.wheat.time * Data.RECIPES.wheat.output.wheat; g = v.fac.nat.gauge(e.id)
	ok(absf(g[1] - k) < 0.1 and g[0] > 0.5 and g[0] <= k + 0.1 and g[4] > 0.0, "a field: %s of %.1f" % [g, k])

func test_chain() -> void:
	# port(raw) -> refinery -> seller, powered: 30 refined a minute
	var s := sim(); var pt := s.fac.add("port", Vector2i(10, 11), 0); pt.filter = "raw_spice"
	s.fac.add("belt2", Vector2i(11, 11), 0); s.fac.add("refinery", Vector2i(12, 10), 0); s.fac.add("belt2", Vector2i(15, 11), 0); s.fac.add("seller", Vector2i(16, 10), 0)
	run(s, 10); var m0: int = s.fac.made.get("refined", 0); run(s, 60); var m: int = s.fac.made.refined - m0
	ok(absi(m - 30) <= 2, "refinery makes %d/min" % m); ok(s.credits > 100, "lift earns %.0f" % s.credits)
	# half power halves the speed
	s.fac.add("harpoon", Vector2i(30, 10), 0); s.fac.add("harpoon", Vector2i(33, 10), 0); s.fac.add("harpoon", Vector2i(36, 10), 0); run(s, 1)
	ok(s.fac.sat < 0.65, "power drops to %.2f" % s.fac.sat)
## A stream drawn over another kind: the old one counts towards the price, and what is left over of it comes back.
func test_faster_stream() -> void:
	var s := sim(); s.raid_t = 1e9; var p := s.join(1, "A"); s.techs.fast_belts = true; s.techs.express_belts = true; for k in ["plate", "gear", "steel", "motor"]: s.storage[k] = 100
	var at := Vector2i(12, 12); p.pos = s.terrain.at(Vector2(at) * 2.0); var has := func() -> Array: return ["plate", "gear", "steel", "motor"].map(func(k): return s.storage[k])
	var put := func(t: String, rot := 0) -> Array: s.request(1, "build", [t, at, rot]); return [s.fac.at(at).type if s.fac.at(at) else ""] + has.call()
	ok(put.call("belt1") == ["belt1", 99, 100, 100, 100], "a stream"); ok(put.call("belt2") == ["belt2", 99, 99, 100, 100], "a fast one for one gearset more: %s" % [has.call()]); ok(put.call("belt2", 1) == ["belt2", 99, 99, 100, 100], "turned for nothing")
	ok(put.call("belt3") == ["belt3", 100, 100, 99, 99], "what a rushing one does not need comes back: %s" % [has.call()]); ok(put.call("belt1") == ["belt1", 99, 100, 100, 100], "and slower again")
	s.storage.plate = 0; ok(put.call("belt2") == ["belt2", 0, 99, 100, 100], "without a plate in store"); s.fac.remove(s.fac.at(at)); s.storage.plate = 0; put.call("belt2"); ok(s.fac.at(at) == null, "but not on bare ground")
	s.storage.plate = 10; put.call("belt2"); var b := s.fac.at(at); b.hp = b.maxhp * 0.5; var worth := Factory.worth(b); put.call("belt3"); ok(s.storage.plate == 9 + worth.get("plate", 0), "a damaged one counts for less")
	s.fac.remove(s.fac.at(at)); s.gifts = {belt1 = 1}; var had: Array = has.call(); put.call("belt1"); ok(has.call() == had and s.gifts.is_empty(), "a gift"); put.call("belt2"); ok(s.gifts == {belt1 = 1} and s.storage.plate == had[0] - 1 and s.storage.gear == had[1] - 1, "is a gift again, and pays for nothing: %s" % s.gifts)
## Anything may slow a stream or a machine. The worst of the causes counts, and nothing is left when they are gone.
func test_hinder() -> void:
	var s := sim(); var c := s.fac.add("crate", Vector2i(10, 10), 0); c.inv = {plate = 100000}; var L := []; for i in 20: L.append(s.fac.add("belt1", Vector2i(12 + i, 10), 0))
	var d := s.fac.add("crate", Vector2i(32, 10), 0); var mid: Factory.B = L[9]; var count := func(sec: float) -> int: return _through(s, d, sec)
	count.call(20.0); ok(absi(count.call(60.0) - 120) <= 1, "free"); s.fac.hinder(mid.id, "thorn", 0.5); count.call(20.0); var half: int = count.call(60.0); ok(absi(half - 60) <= 1, "%d of 120 at half" % half)
	s.fac.hinder(mid.id, "frog", 0.0); count.call(20.0); ok(count.call(60.0) == 0 and s.fac.hindered[mid.id] == {thorn = 0.5, frog = 0.0}, "it stands")
	s.fac.hinder(mid.id, "frog", 1.0); count.call(20.0); ok(absi(count.call(60.0) - 60) <= 1, "half again"); s.fac.hinder(mid.id, "thorn", 1.0); count.call(20.0); ok(absi(count.call(60.0) - 120) <= 1 and s.fac.hindered.is_empty(), "free again")
	# goods wait at its end when it is stopped: they do not slip out either
	s.fac.hinder(L[10].id, "blood", 0.0); count.call(30.0); ok(mid.item == "plate" and mid.prog >= 0.0 and s.fac.nat.belt_state(mid.id).y == 1.0, "goods stand at its end"); s.fac.hinder(mid.id, "frog", 0.0); s.fac.hinder(L[10].id, "blood", 1.0); count.call(20.0); ok(mid.item == "plate" and count.call(20.0) == 0, "they stay there")
	s.fac.hinder(mid.id, "thorn", 0.5); s.fac.add("belt2", mid.pos, 0); ok(s.fac.hindered.is_empty(), "a new stream has no old troubles"); count.call(20.0); ok(absi(count.call(60.0) - 120) <= 1, "and runs at full speed"); s.fac.hinder(999999, "thorn", 0.5); ok(s.fac.hindered.is_empty(), "nothing where nothing stands")
	var a := s.fac.add("smelter", Vector2i(20, 0), 0); a.inv = {ore_fe = 100000}; s.fac.hinder(a.id, "locust", 0.1); for i in 6000: s.fac.tick(0.1); if i % 20 == 0: a.out = {}
	ok(absi(100000 - a.inv.ore_fe - 60) <= 2, "%d crafts of 300 at a tenth" % ((100000 - a.inv.ore_fe) / 2))
	# what stands does not work: no power, no fuel, no smoke, and nobody says that it lacks anything
	var g := sim(); g.fac.tick(0.1); var kw := g.fac.draw; var o := g.fac.add("smelter", Vector2i(20, 0), 0); o.inv = {ore_fe = 100000}; var bush := g.fac.add("generator", Vector2i(30, 0), 0); bush.inv = {fuel = 50}; var lily := g.fac.add("windtrap", Vector2i(40, 0), 0); g.fac.add("belt1", Vector2i(42, 0), 0); for i in 20: g.fac.tick(0.1)
	var ids := [o.id, bush.id, lily.id]; var on := func() -> Array: return ids.map(func(k): return k in g.fac.nat.active_ids())
	ok(on.call() == [true, true, true] and g.fac.draw > kw + 5.0, "all at work"); for k in ids: g.fac.hinder(k, "frog", 0.0)
	var fuel: Dictionary = bush.inv.duplicate(); var clock: float = g.fac.nat.status(bush.id).w; for i in 1200: g.fac.tick(0.1)
	ok(on.call() == [false, false, false] and g.fac.draw == kw, "all stand and draw nothing: %.1f, %.1f" % [g.fac.draw, kw]); ok(bush.inv == fuel and g.fac.nat.status(bush.id).w == clock, "and burn nothing"); ok(not ids.any(func(k): return k in g.fac.nat.stuck()), "and lack nothing")
	for k in ids: g.fac.hinder(k, "frog", 1.0)
	for i in 20: g.fac.tick(0.1)
	ok(on.call() == [true, true, true], "and go on")
	# what the bees have saved up belongs to what was made then
	var w := sim(); var l := land_of(w); l.fix(1.0); var m := w.fac.add("assembler", Vector2i(20, 0), 0); w.fac.set_recipe(m, "gear"); feel(w, l); m.inv = {plate = 1000}; while w.fac.made.get("gear", 0) < 16: w.fac.tick(0.1); m.out = {}
	w.fac.set_recipe(m, "motor"); m.inv = {}; for k in Data.RECIPES.motor.input: m.inv = m.inv.merged({k: Data.RECIPES.motor.input[k]}, true)
	for i in 300: w.fac.tick(0.1)
	ok(w.fac.made.get("motor", 0) == 1, "one motor, not two: %d" % w.fac.made.get("motor", 0))

## What so many goods a minute take: every machine gets what it eats, nothing is asked for twice, and what comes along is told.
func test_reckon() -> void:
	var near := func(a: float, b: float) -> bool: return absf(a - b) < 0.001
	var p := Reckon.plan("plate", 60.0); ok(p.made.size() == 1 and p.made[0][0] == "plate" and near.call(p.made[0][2], 2.0) and near.call(p.ores.ore_fe, 120.0) and near.call(p.pits.ore_fe, 2.0) and p.over.is_empty() and near.call(p.power, 20.0), "plates: %s" % p)
	p = Reckon.plan("plate", 60.0, 2.0); ok(near.call(p.made[0][2], 1.0) and near.call(p.pits.ore_fe, 1.0) and near.call(p.ores.ore_fe, 120.0) and near.call(p.power, 10.0), "twice as fast, half the machines: %s" % p)
	p = Reckon.plan("motor", 10.0); var keys: Array = p.made.map(func(q): return q[0]); ok(keys[0] == "motor" and keys.count("refined") == 1 and keys.count("plate") == 1 and keys.find("plate") > keys.find("steel") and keys.find("plate") > keys.find("gear"), "each once, eaters first: %s" % [keys])
	ok(near.call(p.over.refined, 10.0) and not p.over.has("residue") and near.call(p.ores.raw_spice, 30.0) and near.call(p.ores.ore_fe, 120.0) and not p.pits.has("raw_spice"), "steel wants residue, and refined manna is left: %s" % p)
	p = Reckon.plan("core", 5.0); ok(near.call(p.ores.raw_spice, 45.0) and near.call(p.over.residue, 10.0) and not p.over.has("refined"), "both of one refinery: %s" % p)
	p = Reckon.plan("refined", 30.0); ok(near.call(p.over.residue, 30.0), "residue comes along"); p = Reckon.plan("ore_fe", 60.0); ok(p.made.is_empty() and near.call(p.pits.ore_fe, 1.0) and near.call(p.power, 4.0), "ore is only dug: %s" % p)
	p = Reckon.plan("onyx", 24.0); ok(near.call(p.pits.onyx, 2.0) and near.call(Reckon.each("onyx"), 12.0), "a seam in the caverns gives a fifth: %s" % p)
	for x in [0.0, -3.0]: p = Reckon.plan("elixir", x); ok(p.made.is_empty() and p.ores.is_empty() and p.power == 0.0, "nothing for nothing")
	ok(Reckon.makes("wire") == ["wire", "iron_wire"] and Reckon.plan("wire", 60.0).made[0][0] == "wire", "the usual recipe goes before a writing"); ok("smelter" in Reckon.uses("goldwork").raises and Reckon.uses("sand").raises.is_empty(), "what raises machines")
	for k in Data.ITEMS:
		p = Reckon.plan(k, 7.0, 1.3); var sum := {k: -7.0}; for i in p.ores: sum[i] = sum.get(i, 0.0) + p.ores[i]; ok(p.ores[i] > 0.0 and not Data.RECIPES.has(i), "%s: %s is dug" % [k, i])
		for i in p.over: sum[i] = sum.get(i, 0.0) - p.over[i]; ok(p.over[i] > 0.0, "%s leaves some %s" % [k, i])
		for q in p.made:
			var d: Dictionary = Data.RECIPES[q[0]]; ok(q[2] > 0.0 and q[1] == d.machine and near.call(q[2] * 60.0 / d.time * (1.0 if Data.BUILDINGS[q[1]].kind == "grower" else 1.3), q[3]), "%s: enough machines for %s" % [k, q[0]])
			for i in d.output: sum[i] = sum.get(i, 0.0) + q[3] * d.output[i]
			for i in d.input: sum[i] = sum.get(i, 0.0) - q[3] * d.input[i]
		ok(sum.values().all(func(x): return absf(x) < 0.01), "%s adds up: %s" % [k, sum])
	var u := Reckon.uses("fuel"); ok(u.recipes == ["ore_steel", "forged_frame", "fine_brass"] and u.burns == ["generator"], "what burns it: %s" % u); u = Reckon.uses("glass"); ok("circuit" in u.recipes and "solar" in u.builds, "what glass goes into: %s" % u); ok(Reckon.makes("residue") == ["refined"] and Reckon.makes("water") == [], "who makes it")

## Another recipe: what lay in the machine, what was being made and what was done go to the stores, above the limit as well. The same one again changes nothing.
func test_recipe_changed() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); var b := s.fac.add("smelter", Vector2i(12, 12), 0); var l: Array = Data.recipes_for("smelter").filter(func(k): return s.economy.can_make(k)); if l.size() < 2: ok(false, "two recipes"); return
	var r: Dictionary = Data.RECIPES[l[0]]; var x: String = r.input.keys()[0]; var y: String = r.output.keys()[0]; s.request(1, "recipe", [b.id, l[0]]); var full := {}; for k in r.input: full[k] = r.input[k] * 3
	b.inv = full; b.out = {y: 1}; s.tick(); ok(b.nat.mstate(b.id)[0] > 0.0 and b.inv.get(x, 0) == r.input[x] * 2, "it has begun: %s" % [b.inv]); s._cap = 5.0; var had: Dictionary = s.storage.duplicate(); var way: float = b.prog
	s.request(1, "recipe", [b.id, l[0]]); ok(b.nat.mstate(b.id)[0] > 0.0 and b.prog == way and b.inv.get(x, 0) == r.input[x] * 2 and s.storage == had, "the same again: it goes on")
	s.request(1, "recipe", [b.id, l[1]]); for k in r.input: ok(s.storage[k] == had[k] + r.input[k] * 3, "all of the %s is back: %d" % [k, s.storage[k] - had[k]])
	ok(b.recipe == l[1] and s.storage[y] == had[y] + 1 and b.inv.is_empty() and b.out.is_empty(), "and what was done: %s %s" % [b.inv, b.out])

## Taken down it gives back what was being made of, and a stream what lay on it, also with the tablets.
func test_goods_back() -> void:
	var s := sim(); s.raid_t = 1e9; s.join(1, "A"); s.players[1].pos = s.terrain.at(Vector2(30, 30)); var r: Dictionary = Data.RECIPES[Data.recipes_for("smelter")[0]]
	for how in ["remove", "tablet"]:
		var b := s.fac.add("smelter", Vector2i(12, 12), 0); b.inv = r.input; s.tick(); ok(b.nat.mstate(b.id)[0] > 0.0 and b.inv.is_empty(), "under way"); var c := s.fac.add("belt1", Vector2i(18, 12), 0); c.nat.put_belt(c.id, Data.IDX.gear, 0.3); var had: Dictionary = s.storage.duplicate()
		var back := {gear = 1}; for q in [r.input, Factory.worth(b), Factory.worth(c)]: for k in q: back[k] = back.get(k, 0) + q[k]
		if how == "remove": s.request(1, "remove", [b.id]); s.request(1, "remove", [c.id])
		else: s.parts.tablets._unlay({back = true, ids = [b.id, c.id], at = 0, paid = {b.id: ["smelter", 1], c.id: ["belt1", 1]}, price = {["smelter", 1]: Factory.price(b), ["belt1", 1]: Factory.price(c)}}, 9)
		ok(s.fac.at(b.pos) == null and s.fac.at(c.pos) == null, "gone"); for k in back: ok(s.storage[k] == had[k] + back[k], "%s: %d of %d %s" % [how, s.storage[k] - had[k], back[k], k])
