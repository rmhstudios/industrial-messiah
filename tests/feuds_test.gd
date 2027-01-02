extends SceneTree
## godot --headless --path . -s tests/feuds_test.gd: whose land a field is and the fights of the houses over it, see the part `feuds`, and the tribute of a strong house.
## tests/run.sh runs it with the unit tests.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; preload("res://tests/tidy.gd").start(); if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t]); preload("res://tests/tidy.gd").up()
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

const D := Data.FEUDS
var said: Array = []; var sent: Array = []
## A world after its first raid with one of the crew in it, where nobody's temper changes a number.
func world_(rank := 3) -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.join(1, "A"); s.level = rank; s.storage = {}; s.credits = 0.0; s.raids_won = 1; s.parts.demands.greeted = true; s.parts.demands.wait = 1e6; said = []; sent = []
	var heard := said; var got := sent; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0]) elif m in ["feud", "demand", "war"]: got.append([m] + d)
	return s
func feud_(s: Sim) -> Feuds: return s.parts.feuds
func dem_(s: Sim) -> Demands: return s.parts.demands
func pass_(s: Sim, sec: float) -> void: for i in int(sec): dem_(s).second(); feud_(s).second()
func ask_(s: Sim, answer: String) -> void: dem_(s).request(s.players[1], "demand", [dem_(s).ids, answer])
## A claim of house a on a field of house b, asked about. Gives the field.
func claim_(s: Sim, a := 0, b := 1) -> int: ok(feud_(s).call_now(a, b), "called: %d on %d" % [a, b]); return dem_(s).matter.get("field", -1)
func talents_(s: Sim) -> int: return int(maxf(10.0, snappedf(D.help * Parley.unit(s.level, s.cost_mul()), 10.0)))

func test_feuds_land() -> void:
	var s := world_(); var f := feud_(s); var w: Wrath = s.parts.wrath
	ok(f.owner == [0, 1, 2, 3, 0, 1, 2, 3] and f.state().is_empty() and f.keep().is_empty(), "as it begins: %s" % [f.owner])
	f.owner[1] = 2; ok(f.of(1) == 2 and w.house_at(Data.erg_center(1)) == 2 and w.house_at(Data.erg_center(1) + Vector2(Data.ERGS[1].r + 3.0, 0)) == 2, "what is dug there angers the new one: %d" % w.house_at(Data.erg_center(1)))
	w.chartered(1); ok(s.rep[2] < 0.0 and s.rep[1] == 0.0, "and so does its charter: %s" % [s.rep]); ok(f.state().owner == f.owner and f.keep().owner == f.owner, "told and kept once it differs")
func test_feuds_bounds() -> void:
	var o: Array = Feuds.defaults(); ok(Feuds.may(o, 0, 1, 1) and Feuds.may(o, 0, 1, 5), "a field of another")
	ok(not Feuds.may(o, 0, 0, 0) and not Feuds.may(o, 0, 1, 2), "not its own, nor one that is not theirs")
	ok(not Feuds.may([0, 0, 0, 0, 1, 1, 2, 3], 0, 1, 4), "never more than %d" % D.most)
	ok(not Feuds.may([0, 0, 0, 2, 1, 2, 2, 3], 0, 1, 4), "never less than %d" % D.least)
	var s := world_(); var f := feud_(s); f.owner = [0, 0, 0, 0, 1, 2, 2, 3]
	ok(f.claims().all(func(q): return q[0] != 0 and q[1] != 1 and q[1] != 3), "claims keep to it: %s" % [f.claims()])
	for i in 200:
		s.time = i * 11.0; dem_(s).matter = {}; f.fight = {}; if not f.call_now(): break
		var m: Dictionary = dem_(s).matter; f.march(m.house, m.foe, m.field, -1); f.rigged = 0.0; f._decide(); dem_(s).matter = {}
		if range(4).any(func(h): return f.owner.count(h) < D.least or f.owner.count(h) > D.most): ok(false, "bounds: %s" % [f.owner]); break
	ok(f.owner != Feuds.defaults(), "fields have changed hands")
func test_feuds_draw() -> void:
	var s := world_(); var f := feud_(s); var before := s.rng.state; var rivals := 0; var others := 0; var fields := {}
	for i in 600:
		s.time = i * 3.0; dem_(s).matter = {}; ok(f.call_now(), "a claim"); var m: Dictionary = dem_(s).matter; fields[m.field] = true
		if m.foe == Wrath.rival(m.house): rivals += 1
		else: others += 1
		if m.kind != "side" or f.owner[m.field] != m.foe or m.house == m.foe: ok(false, "odd: %s" % [m])
	ok(s.rng.state == before, "never the dice of the world")
	ok(rivals > others * 0.75 and rivals < others * 1.35, "a rival is twice as likely as another: %d to %d" % [rivals, others])
	ok(fields.size() == 8, "every field: %s" % [fields.keys()])
	s.parts.leaders.plain = false; var bold := [0, 0, 0, 0]
	for i in 600: s.time = i * 3.0; dem_(s).matter = {}; f.call_now(); bold[dem_(s).matter.house] += 1
	var nerve := range(4).map(s.parts.leaders.nerve); ok(bold[nerve.find(nerve.max())] > bold[nerve.find(nerve.min())] or nerve.max() == nerve.min(), "by nerve: %s %s" % [nerve, bold])
func test_feuds_when() -> void:
	var s := world_(D.level - 1); var f := feud_(s); pass_(s, 3000); ok(f.wait == 0.0 and dem_(s).matter.is_empty(), "not before rank %d" % D.level)
	s.level = D.level; s.raids_won = 0; pass_(s, 3000); ok(f.wait == 0.0, "not before the first raid")
	s.time = 200.0; s.parts.wrath._came = 100.0; ok(s.parts.wrath.been_raided(), "a lost one counts"); pass_(s, 1); ok(f.wait >= D.first.x - 1 and f.wait <= D.first.y, "the first is drawn: %s" % f.wait)
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.wrath.been_raided(), "also in a world loaded from before")
	pass_(s, f.wait - 2); ok(dem_(s).matter.is_empty(), "not early"); pass_(s, 3); ok(dem_(s).matter.get("kind") == "side" and dem_(s).matter.left >= D.march, "comes: %s" % [dem_(s).matter])
	ok(not f.call_now(), "one at a time"); var wait := f.wait; pass_(s, 100); ok(f.wait == wait, "no clock while they ask")
	ask_(s, "aside"); ok(f.fight.left == D.march and not f.call_now(), "now they fight"); pass_(s, D.march - 1); ok(not f.fight.is_empty(), "still"); pass_(s, 1); ok(f.fight.is_empty(), "decided")
	pass_(s, 1); ok(f.wait >= D.every.x - 1 and f.wait <= D.every.y, "the next is drawn from its end: %s" % f.wait)
	s = world_(); f = feud_(s); dem_(s)._open("talents", 2, 900.0, "", 5); f.wait = 1.0; pass_(s, 1); ok(f.wait == D.retry and f.fight.is_empty(), "another matter is open: later")
func test_feuds_time_stands() -> void:
	var s := world_(); var f := feud_(s); f.march(0, 1, 1, -1); var p: Sim.P = s.players[1]
	s.players.clear(); pass_(s, 500); ok(f.fight.left == D.march, "nobody here"); s.players[1] = p
	s.raid = {house = 1}; pass_(s, 500); ok(f.fight.left == D.march, "a raid"); s.raid = {}
	s.parts.sabbath.phase = "rest"; s.mods_changed(); pass_(s, 500); ok(f.fight.left == D.march, "the day of rest"); s.parts.sabbath.phase = ""
	s.parts.flood.phase = 1; s.mods_changed(); pass_(s, 500); ok(f.fight.left == D.march and not f.state().has("fight") and not f.call_now(), "the flood"); s.parts.flood.phase = 0; s.mods_changed()
	var peace: String = Data.COVENANTS.keys().filter(func(c): return Data.COVENANTS[c].get("mods", {}).get("raids", 1.0) <= 0.0)[0]
	f.fight = {}; s.covenant = peace; s.mods_changed(); pass_(s, 500); ok(f.wait == 0.0 and not f.call_now(), "nothing under %s" % peace)
func test_feuds_answers() -> void:
	for q in [["attacker", 0, 1], ["defender", 1, 0]]:
		var world := world_(); var feud := feud_(world); var field := claim_(world, 0, 1); var cost := talents_(world)
		ok(dem_(world).matter.n == cost and dem_(world).state().foe == 1 and dem_(world).state().field == field, "asked: %s" % [dem_(world).state()])
		ask_(world, q[0]); ok(dem_(world).matter.size() > 0 and world.rep == [0.0, 0.0, 0.0, 0.0] and said[-1] == "You need %s talents more" % Data.fmt(cost), "no talents: %s" % said[-1])
		world.credits = cost + 5.0; ask_(world, q[0])
		ok(dem_(world).matter.is_empty() and world.credits == 5.0 and world.rep[q[1]] == D.stood and world.rep[q[2]] == D.against and feud.fight.side == q[1] and feud.fight.field == field, "%s: %s %s" % [q[0], world.rep, feud.fight])
		ok(world.parts.wrath.last[q[1]][0] == "stood" and world.parts.wrath.last[q[2]][0] == "against", "why: %s" % [world.parts.wrath.last])
	var s := world_(); var f := feud_(s); claim_(s); ask_(s, "aside"); ok(s.rep[0] == D.aside and s.rep[1] == D.aside and s.rep[2] == 0.0 and f.fight.side == -1 and s.credits == 0.0, "aside: %s" % [s.rep])
	s = world_(); f = feud_(s); claim_(s); pass_(s, Data.DEMANDS.time); ok(dem_(s).matter.is_empty() and s.rep[0] == D.silence and s.rep[1] == D.silence and f.fight.side == -1, "silence: %s %s" % [s.rep, f.fight])
	for k: String in ["stood", "against", "aside", "silence", "won"]: ok(Wrath.WHY.has(k) and Data.OPINIONS.last.has(k), k)
	ok(Leaders._lowers("against") and Leaders._lowers("aside") and not Leaders._lowers("stood") and not Leaders._lowers("won"), "what costs favour")
func test_feuds_chance() -> void:
	var o: Array = Feuds.defaults(); var c: Dictionary = D.chance
	ok(Feuds.chance(o, 0, 1, -1) == c.even and Feuds.chance(o, 0, 1, 0) == c.even + c.backed and is_equal_approx(Feuds.chance(o, 0, 1, 1), c.even - c.backed), "even, backed, against")
	o = [0, 0, 0, 1, 2, 2, 3, 3]; ok(is_equal_approx(Feuds.chance(o, 0, 1, -1), c.even + 2 * c.field) and Feuds.chance(o, 1, 0, -1) == c.even, "the larger one has it easier")
	ok(Feuds.chance(o, 0, 1, 0) == c.most and is_equal_approx(Feuds.chance(o, 1, 0, 0), c.even - c.backed), "within %s and %s" % [c.least, c.most])
func test_feuds_outcome() -> void:
	for won: bool in [true, false]: for side: int in [-1, 0, 1]:
		var s := world_(); var f := feud_(s); var P: Parley = s.parts.parley; f.march(0, 1, 1, side); f.rigged = 0.0 if won else 1.0; pass_(s, D.march)
		var winner := 0 if won else 1; var thanked := side == winner
		ok(f.fight.is_empty() and f.owner[1] == winner and f.owner.count(winner) == (3 if won else 2), "%s %d: %s" % [won, side, f.owner])
		ok(sent == [["feud", 0, 1, 1, won, side]] and not said.is_empty() and said[0].begins_with("The %s %s the %s" % [Data.HOUSES[winner].name, "took" if won else "held", Data.ERGS[1].name]), "told: %s %s" % [sent, said])
		ok(s.rep[winner] == (D.won if thanked else 0.0) and P.holds(winner, D.pact) == thanked and P.pacts.size() == int(thanked), "thanks %s %d: %s %s" % [won, side, s.rep, P.pacts])
		if thanked:
			ok(P.pacts[0][2] == Data.PARLEY.pacts[D.pact].last and s.credits == 0.0, "for free, and whole")
			P.pacts[0][2] = 5.0; f.march(winner, 2, 2, winner); f.rigged = 0.0; f._decide(); ok(P.pacts.size() == 1 and P.pacts[0][2] == Data.PARLEY.pacts[D.pact].last, "renewed: %s" % [P.pacts])
func test_feuds_at_war() -> void:
	var s := world_(); var f := feud_(s); var war: War = s.parts.war; s.credits = 1e9; war.declare(0, "A"); claim_(s, 0, 1)
	var had: float = s.rep[0]; ask_(s, "attacker"); ok(not dem_(s).matter.is_empty() and said[-1] == "You are at war with the %s. You cannot help them" % Data.HOUSES[0].name and s.credits == 1e9 and s.rep[0] == had, "no help: %s" % said[-1])
	ask_(s, "defender"); ok(dem_(s).matter.is_empty() and f.fight.side == 1, "the other may be helped")
	s = world_(); f = feud_(s); s.parts.war.declare(0, "A"); s.parts.war.declare(1, "A"); said.clear(); ok(f.call_now(0, 1) and dem_(s).matter.is_empty() and f.fight.side == -1, "both: nobody is asked: %s" % [f.fight])
	ok(said[-1].begins_with("The %s and the %s fight over the " % [Data.HOUSES[0].name, Data.HOUSES[1].name]), "told: %s" % [said])
	s = world_(); f = feud_(s); f.march(0, 1, 1, 0); s.parts.war.declare(0, "A"); f.rigged = 0.0; f._decide(); ok(f.owner[1] == 0 and not s.parts.parley.holds(0, D.pact), "no thanks from an enemy")
func test_feuds_tribute() -> void:
	var s := world_(4); var d := dem_(s); var f := feud_(s); d.wait = 0.0
	ok(d.call_now(0) and d.matter.kind != "tribute", "two fields are not strong"); d.matter = {}
	f.owner[1] = 0; s.level = D.tribute_rank - 1; ok(d.call_now(0) and d.matter.kind != "tribute", "not before rank %d" % D.tribute_rank); d.matter = {}
	s.level = D.tribute_rank; var cost := int(maxf(10.0, snappedf(D.tribute * Parley.unit(s.level, s.cost_mul()), 10.0)))
	ok(d.call_now(0) and d.matter.kind == "tribute" and d.matter.n == cost, "three fields: %s" % [d.matter])
	s.credits = cost; ask_(s, "give"); ok(s.credits == 0.0 and s.rep[0] == Data.DEMANDS.give and d.matter.is_empty() and d.wait >= Data.DEMANDS.every.x and not s.parts.war.at_war(0), "paid: %s" % [s.rep])
	var got := [0, 0, 0, 0]; for i in 1000: s.time = i * 3.0; d.matter = {}; d.call_now(); got[d.matter.house] += 1
	ok(got[0] > got[2] * 1.5 and got[0] < got[2] * 2.6 and absf(got[2] - got[3]) < got[3] * 0.4, "twice as likely to ask, the others as before: %s" % [got])
	for answer: String in ["refuse", "silence"]:
		s = world_(D.tribute_rank); d = dem_(s); var war: War = s.parts.war; feud_(s).owner[1] = 0; s.rep[0] = 10.0; s.parts.parley.grant(0, "trade"); s.parts.wrath.truce[0] = 100.0
		d.matter = {}; d.wait = 0.0; s.parts.wrath.truce[0] = 0.0; d.call_now(0); ok(d.matter.kind == "tribute", "asked")
		if answer == "refuse": ask_(s, answer)
		else: pass_(s, Data.DEMANDS.time)
		ok(d.matter.is_empty() and war.soon.get(0) == float(Data.WAR.arm) and s.rep[0] == Data.WAR.declared and s.rep[2] == 0.0 and s.parts.parley.pacts.is_empty(), "%s means war: %s %s %s" % [answer, war.soon, s.rep, s.parts.parley.pacts])
		ok(said.has("The %s declares war on you. It begins in 2 minutes" % Data.HOUSES[0].name) and ["war", 0, "declared", []] in sent, "told: %s" % [said])
func test_feuds_saved() -> void:
	var s := world_(); var f := feud_(s); var d := dem_(s); claim_(s, 2, 3); f.owner[1] = 0
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(feud_(t).keep() == f.keep() and dem_(t).matter == d.matter and feud_(t).had, "asked: %s %s" % [feud_(t).keep(), dem_(t).matter])
	ask_(s, "aside"); f.fight.left = 50.0; f.wait = 7.0
	t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(feud_(t).keep() == f.keep() and feud_(t).state() == f.state(), "fighting: %s" % [feud_(t).keep()])
	var old := s.to_save(); old.parts.erase("feuds"); t = Sim.from_save(bytes_to_var(var_to_bytes(old))); ok(feud_(t).owner == Feuds.defaults() and feud_(t).fight.is_empty() and feud_(t).keep().is_empty(), "a world from before")
	var q := feud_(world_()); var good := {attacker = 0, defender = 1, field = 1, left = 50.0, side = -1}
	q.take({fight = good}); ok(q.fight == good, "read: %s" % [q.fight])
	q.take({fight = good.merged({left = 1e9}, true)}); ok(q.fight.left == D.march, "never longer than it may be")
	for bad: Dictionary in [{attacker = 4}, {attacker = 1.0}, {defender = 0}, {field = 8}, {field = -1}, {field = 2}, {left = INF}, {left = NAN}, {left = "x"}, {left = 0.0}, {side = 2}, {side = "0"}]:
		q.take({fight = good.merged(bad, true)}); ok(q.fight.is_empty(), "left out: %s" % [bad])
	for bad: Variant in [[1], [0, 1, 2, 3, 0, 1, 2, 4], [0, 0, 0, 0, 0, 1, 2, 3], [0, 0, 0, 0, 1, 1, 1, 1], "x", {}, [0.0, 1, 2, 3, 0, 1, 2, 3]]:
		q.take({owner = bad}); ok(q.owner == Feuds.defaults(), "owners left out: %s" % [bad])
	q.take({fight = [1], wait = NAN, had = "yes"}); ok(q.fight.is_empty() and q.wait == 0.0 and not q.had, "garbage")
	var m := {id = 3, kind = "side", house = 0, foe = 1, field = 1, left = 50.0, item = "", n = 100}
	var e := dem_(world_()); e.take({matter = m}); ok(e.matter.foe == 1 and e.matter.field == 1, "a side: %s" % [e.matter])
	for bad: Dictionary in [{foe = 0}, {foe = 4}, {foe = "1"}, {field = 8}, {field = 1.0}, {n = 0}, {item = "glass"}]:
		e.take({matter = m.merged(bad, true)}); ok(e.matter.is_empty(), "left out: %s" % [bad])
func test_feuds_switches() -> void:
	var s := world_(); var f := feud_(s); f.still = true; f.wait = 1.0; pass_(s, 5000); ok(f.wait == 1.0 and dem_(s).matter.is_empty(), "still: no claim")
	f.march(0, 1, 1, -1); pass_(s, 5000); ok(f.fight.left == D.march, "and no fight goes on")
func test_feuds_console() -> void:
	var s := world_(); var d := dem_(s); s.request(1, "dev", ["sv_cheats", ["1"]]); s.request(1, "dev", ["feud", ["house_of_pison", "house_of_gihon"], {}]); ok(d.matter.get("house") == 2 and d.matter.get("foe") == 1, "called: %s" % [d.matter])
	var first := d.ids; s.request(1, "dev", ["feud", [], {}]); ok(d.ids == first, "one at a time")
	d.matter = {}; s.request(1, "dev", ["feud", [], {}]); ok(d.matter.get("kind") == "side", "any: %s" % [d.matter])
