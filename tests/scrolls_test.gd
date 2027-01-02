extends SceneTree
## godot --headless --path . -s tests/scrolls_test.gd: the rules of the scrolls in jars, see the part `scrolls`. tests/run.sh runs it with the unit tests.
const C := Data.SCROLLS
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t])
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

# ---------------------------------------------------------------- helpers
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func world(from_seed := 5, vow := "", rank := C.rank) -> Array:
	var s := Sim.new(from_seed, 0, 1, vow); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 1000
	s.raid_t = 1e5; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; var said := []
	for i in 2: s.join(i + 1, char(65 + i))
	s.emit = func(m, d, to = 0): said.append([m, d, to])
	s.level = rank; run(s, 1.2); return [s, said]
func part(s: Sim) -> Scrolls: return s.parts.scrolls
func stand(s: Sim, peer: int, q: Vector2) -> void: s.players[peer].pos = s.terrain.at(q)
## Sets somebody onto what waits and opens it.
func open_next(s: Sim) -> void: var a: Array = part(s).at; if a: stand(s, 1, a[1]); s.request(1, "unseal", [])
func toasts(said: Array, has: String) -> Array: return said.filter(func(q): return q[0] == "toast" and str(q[1][0]).contains(has))

## Is this place what its kind says?
func fits(s: Sim, a: Array, from: Vector2) -> String:
	var kind: int = a[0]; var p: Vector2 = a[1]; var ter := s.terrain; var h := ter.height(p.x, p.y)
	if Data.below(p.x) != (kind == Riddles.CAVERN): return "above or below"
	if kind != Riddles.CAVERN and (absf(p.x) >= Scrolls.EDGE or absf(p.y) >= Scrolls.EDGE): return "off the map"
	if Scrolls.above(p).distance_to(from) < Scrolls.APART - 0.01 and kind != Riddles.CAVERN: return "too near: %.0f" % Scrolls.above(p).distance_to(from)
	var m := Vector2i((p / Data.TILE).floor()); if s.fac.nat.first_in(m.x, m.y, int(Scrolls.CLEAR / Data.TILE)): return "built over"
	match kind:
		Riddles.CLIFF:
			if ter.wet(p.x, p.y) or not ter.is_rock(p.x, p.y): return "not on dry rock"
			var drop := 0.0; for k in 8: var d := Vector2.from_angle(k * TAU / 8.0) * 10.0; drop = maxf(drop, absf(ter.height(p.x + d.x, p.y + d.y) - h))
			if drop < 3.0: return "no drop: %.1f" % drop
			if p.length() < C.first.x - 0.01: return "too near the landing"
		Riddles.LAKE: if ter.level - h < 1.5 or ter.level - h > 10.0: return "depth %.1f" % (ter.level - h)
		Riddles.GRASS:
			if ter.wet(p.x, p.y) or ter.is_rock(p.x, p.y): return "not dry grass"
			if ter.deep_at(p) < 0: return "not in a deep"
		Riddles.KEEP:
			if ter.wet(p.x, p.y): return "wet"
			var half := Keeps.N * Keeps.TILE * 0.5 + Terrain.BLEND
			if not Keeps.IDS.any(func(id): var q := p - Keeps.middle(ter, id); var c := maxf(absf(q.x), absf(q.y)); return c >= half and c <= half + 25.0 and q.dot(Keeps.middle(ter, id)) > 0.0): return "not beyond a keep's walls"
		Riddles.CAVERN: if not ter.nat.hollow(Vector2i((p / Data.TILE).floor())): return "in the rock"
		Riddles.TREASURY:
			if ter.wet(p.x, p.y): return "wet"
			var d := -Vector2(sin(a[2]), cos(a[2])); var back := p - d * 7.0; var front := p + d * 5.0
			if ter.height(back.x, back.y) - h < 1.0 or not ter.is_rock(back.x, back.y): return "no wall behind"
			if absf(ter.height(front.x, front.y) - h) > 3.0: return "not level before it"
	return ""

func test_scrolls_begin() -> void:
	var q := world(5, "", C.rank - 1); var s: Sim = q[0]; run(s, 3.0)
	ok(part(s).rows.is_empty() and part(s).told().is_empty() and s.welcome(1).parts.scrolls.is_empty(), "nothing before the rank")
	s.level = C.rank; run(s, 2.0)
	var p := part(s); ok(p.rows.size() == 1 and p.at.size() == 3 and p.opened.is_empty(), "one riddle and one place: %s" % [p.rows])
	ok(p.rows[0][4] == Vector2.ZERO and p.rows[0][5] == "" and p.rows[0][0] == Riddles.CLIFF, "the first from the landing, to a cliff")
	ok(toasts(q[1], Scrolls.FIRST).size() == 1 and q[1].any(func(m): return m[0] == "scrolls" and m[2] == 0), "told once, to all")
	ok(s.welcome(1).parts.scrolls == p.told() and p.told().at == p.at, "and to who joins")
	var d := s.fac.holder(p.at[1]); ok(d == Scrolls.WHY[0], "nobody builds there: %s" % d)
	run(s, 3.0); ok(toasts(q[1], Scrolls.FIRST).size() == 1, "not twice")
func test_scrolls_places() -> void:
	var worst := {}
	for from_seed in range(1, 9):
		var s: Sim = world(from_seed)[0]; var p := part(s); var order := p.order.duplicate(); var used := []
		ok(order.size() == 6 and order[0] == Riddles.CLIFF and order[4] == Riddles.CAVERN and order[5] == Riddles.TREASURY and Riddles.LAKE in order.slice(1, 4) and Riddles.GRASS in order.slice(1, 4) and Riddles.KEEP in order.slice(1, 4), "order %s" % [order])
		for i in 6:
			ok(p.rows.size() == i + 1 and p.at.size() == 3, "%d: riddle %d" % [from_seed, i]); var a := p.at; var row: Array = p.rows[-1]; var from: Vector2 = row[4]
			var why := fits(s, a, from); ok(why == "", "seed %d, %d: kind %d: %s" % [from_seed, i, a[0], why])
			used.append(a[0]); ok(row[0] == a[0], "the row tells the kind")
			ok(from == (Vector2.ZERO if i == 0 else Scrolls.above(p.opened[-1][1])), "measured from the last")
			var to := Scrolls.above(a[1]); ok(row[2] == Riddles.way(from, to) and row[3] == Riddles.far(from, to), "way and far: %s" % [row])
			if i == 5: var far := to.distance_to(from); ok(a[0] == Riddles.TREASURY and far >= 99.0 and far <= 501.0, "treasury %.0f m on" % far)
			var t := Time.get_ticks_usec(); p.place(order[i], from, p._dice("again")); var took := (Time.get_ticks_usec() - t) / 1000.0; worst[order[i]] = maxf(worst.get(order[i], 0.0), took)
			open_next(s)
		if used != order: print("  seed %d meant %s, got %s" % [from_seed, order, used])
		ok(p.open and p.at.is_empty() and p.opened.size() == 6 and p.rows.size() == 6, "all found")
	print("  worst ms to place, by kind: ", worst)
func test_scrolls_reach() -> void:
	var q := world(); var s: Sim = q[0]; var p := part(s); var a: Array = p.at; var at: Vector2 = a[1]; var me: Sim.P = s.players[1]
	var none := func() -> bool: s.request(1, "unseal", []); return p.opened.is_empty()
	stand(s, 1, at + Vector2(C.reach + C.slack + 0.5, 0)); ok(none.call(), "too far")
	me.pos = s.terrain.at(at) + Vector3.UP * 30.0; ok(none.call(), "far above")
	stand(s, 1, at); me.dead = 5.0; ok(none.call(), "not the dead"); me.dead = 0.0
	me.vehicle = 7; ok(none.call(), "not from a vehicle"); me.vehicle = 0
	me.worm = 7; ok(none.call(), "nor from a serpent"); me.worm = 0
	me.on = 7; ok(none.call(), "nor from a seat"); me.on = 0
	s.request(1, "unseal", [1]); ok(p.opened.is_empty(), "rubbish")
	me.pos = s.terrain.at(at + Vector2(C.reach + C.slack - 0.2, 0)); me.pos.y = s.terrain.height(at.x, at.y) + 8.0; ok(not none.call(), "swimming above, within reach")
	ok(p.opened.size() == 1 and p.rows.size() == 2 and p.rows[1][5] == "A" and p.at != a, "the next one")
	var was: Array = p.at; s.request(1, "unseal", []); ok(p.opened.size() == 1 and p.at == was, "once")
	ok(toasts(q[1], "found a scroll").size() == 1 and q[1].any(func(m): return m[0] == "fx" and m[1][0] == "scroll_jar"), "toast and fx")
	ok(s.fac.holder(at) != Scrolls.WHY[0] or p.at[1].distance_to(at) <= C.room, "the ground of the opened one is free")
func test_scrolls_treasury() -> void:
	var q := world(); var s: Sim = q[0]; var p := part(s); for i in 5: open_next(s)
	ok(p.at[0] == Riddles.TREASURY and s.fac.holder(p.at[1]) == Scrolls.WHY[1] and not s.parts.trophies.won(C.relic) and not s.techs.has(C.writ), "the treasury waits: %s" % [p.at])
	var at: Vector2 = p.at[1]; var had := s.credits; s.due = false; open_next(s); run(s, 2.0)
	var talents := roundi(C.pay * (s.level + 1) * float(s.crew_def().cost)); ok(absf(s.credits - had - talents) < 1.0, "talents %s of %s" % [s.credits - had, talents])
	ok(p.open and s.techs.has(C.writ) and s.parts.trophies.won(C.relic) and q[1].any(func(m): return m[0] == "ach" and m[1] == "treasury" and m[2] == 0), "writing, relic, deed")
	var said: Array = toasts(q[1], "lost treasury:"); ok(said.size() == 1 and said[0][1][0].contains(Data.fmt(talents)) and said[0][1][0].contains("golden pot of manna"), "told: %s" % [said])
	open_next(s); stand(s, 1, at); var now := s.credits; s.request(1, "unseal", []); ok(absf(s.credits - now) < 1.0 and toasts(q[1], "lost treasury:").size() == 1, "once")
	ok(p.told().open and not p.told().has("at") and s.fac.holder(at) == Scrolls.WHY[1], "it keeps its ground")
func test_scrolls_writing() -> void:
	for vow in ["", "swords"]:
		var q := world(5, vow); var s: Sim = q[0]; var w: Writings = s.parts.writings
		for f in 8: w.field(f)
		ok(not C.writ in w.taught() and not s.techs.has(C.writ) and C.writ in Writings.ids() and C.writ in Writings.beside("smelter"), "found nowhere else (%s)" % vow)
		ok(not s.can_make(C.writ), "not yet"); s.players[1].pos = s.terrain.at(Vector2.ZERO); s.request(1, "writ", [C.writ]); run(s, 2.0); ok(not s.techs.has(C.writ), "nor bought")
		for i in 6: open_next(s)
		ok(part(s).open and s.can_make(C.writ), "found (%s)" % vow)
	var d: Dictionary = Data.RECIPES[C.writ]; ok(d.input.ore_cu > 7 and d.output == Data.RECIPES[d.of].output and not d.input.has("steel"), "dearer in ore than the usual")
func test_scrolls_peace() -> void:
	var q := world(3, "swords"); var s: Sim = q[0]; var p := part(s); var i: int = p.order.find(Riddles.KEEP)
	for k in i: open_next(s)
	ok(p.at[0] == Riddles.GRASS and p.rows[-1][0] == Riddles.GRASS, "no palace where none is guarded: %s" % [p.at])
	for k in 6: open_next(s)
	ok(p.open, "all the same")
func test_scrolls_built_up() -> void:
	var q := world(); var s: Sim = q[0]; var p := part(s); var was: Array = p.at.duplicate(); var from: Vector2 = p.rows[0][4]
	var m := Vector2i((was[1] / Data.TILE).floor()); s.fac.add("crate", m, 0); s._count_buildings()
	for kind in [Riddles.CLIFF, Riddles.GRASS]:
		var a := p.place(kind, from, p._dice("x")); var b: Factory.B = s.fac.all.values().filter(func(o): return o.type == "crate")[0]
		ok(a[1].distance_to(b.center()) > Scrolls.CLEAR - 2.0, "kept clear of what is built: %s" % [a])
	var a2: Array = p.place(Riddles.CLIFF, from, p._dice("place")); ok(a2[1].distance_to(was[1]) > 2.0, "not there again: %s %s" % [a2, was])
func test_scrolls_ring() -> void:
	var q := world(); var s: Sim = q[0]; var p := part(s); ok(p.ring.is_empty(), "none at first")
	p.help = C.help - 5.0; var had := p.help; s.players.clear(); run(s, 3.0); ok(p.help == had and p.ring.is_empty(), "nobody is looking")
	var t: Sim = world()[0]; p = part(t); p.help = C.help - 2.0; run(t, 4.0)
	ok(p.ring.size() == 1 and p.ring[0].distance_to(Scrolls.above(p.at[1])) <= C.ring, "a ring round it: %s %s" % [p.ring, p.at])
	ok(p.told().ring == p.ring, "told"); open_next(t); ok(p.ring.is_empty() and p.help == 0.0, "gone with the jar")
func again(s: Sim) -> Sim: var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); t.emit = silent; t.join(1, "A"); return t
func silent(_m: String, _d: Variant, _to := 0) -> void: pass
func test_scrolls_saved() -> void:
	var s: Sim = world()[0]
	for i in 7:
		var p := part(s); p.help = 30.0; var t := again(s); var o := part(t)
		ok(o.rows == p.rows and o.at == p.at and o.opened == p.opened and o.open == p.open and o.order == p.order and is_equal_approx(o.help, p.help), "stage %d" % i)
		ok(o.held().size() == 1 and t.fac.keep_out.filter(func(k): return k.size() > 2 and k[2] in Scrolls.WHY).size() == 1, "ground held: %s" % [o.held()])
		ok(o.held().all(func(k): return k in t.fac.keep_out), "in the factory")
		s = t; open_next(s)
func test_scrolls_rubbish() -> void:
	var s: Sim = world()[0]; open_next(s); var p := part(s); var good := p.keep()
	var bad := [{}, {rows = 5}, {rows = [1, 2], at = "x", opened = {}, open = "yes", help = INF, ring = [Vector2.INF], order = [9, 9, 9, 9, 9, 9]}]
	for k in good: for v in [null, -1, "x", [], [null], {}, [[1, 2, 3]], NAN]: var d := good.duplicate(true); d[k] = v; bad.append(d)
	var wild := good.duplicate(true); wild.rows[0][0] = 99; bad.append(wild); wild = good.duplicate(true); wild.at = [0, Vector2(NAN, 0), 0.0]; bad.append(wild)
	for d: Dictionary in bad:
		p.take(d); run(s, 2.2); var t := p.told()
		ok(t.is_empty() or t.has("open") or p.at.size() == 3 and p.rows.size() == p.opened.size() + 1, "%s gave %s" % [d, t])
		ok(s.fac.keep_out.filter(func(k): return k.size() > 2 and k[2] in Scrolls.WHY).size() == p.held().size(), "no ground left behind")
	for i in 7: open_next(s)
	ok(p.open, "and it goes on")
func test_scrolls_next_garden() -> void:
	var s: Sim = world()[0]; for i in 6: open_next(s)
	run(s, 2.0); ok(s.parts.trophies.won(C.relic), "relic won")
	var t := Sim.new(6, 0, 2); for k in t.parts: if s.parts.has(k): t.parts[k].follow(s.parts[k])
	t.old_hub(); t.raid_t = 1e5; t.join(1, "A"); ok(t.parts.trophies.won(C.relic) and part(t).rows.is_empty() and not part(t).open, "the relic goes along, the chain does not")
	t.level = C.rank; run(t, 1.5); ok(part(t).rows.size() == 1 and part(t).at[1] != part(s).opened[0][1], "a new chain")
func test_scrolls_crown() -> void:
	var i: int = Look.CROWNS.size() - 1; ok(Look.CROWNS[i][0] == "crown_pure" and Look.LOCKED[Look.CROWN][i] == "treasury" and Data.ACHIEVEMENTS.has("treasury"), "the crown and its deed")
	for k in 400: if Look.any(k)[Look.CROWN] == i: ok(false, "a stranger wears it: %d" % k); break
	var b := Look.plain(); b[Look.CROWN] = i; ok(Look.clean(b) == b, "but whoever says so does")
