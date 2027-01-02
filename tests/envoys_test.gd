extends SceneTree
## godot --headless --path . -s tests/envoys_test.gd: envoys to the courts of the houses and the debts that they owe the crew, see the part `envoys`.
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

const D := Data.ENVOYS
var said: Array = []
## A world with one of the crew in it and plenty of talents, where nobody's temper changes a number.
func world_(rank := 3) -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.join(1, "A"); s.level = rank; s.storage = {}; s.credits = 1e9; s.parts.demands.greeted = true; s.parts.demands.wait = 1e6; s.parts.feuds.wait = 1e6; said = []
	var heard := said; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	return s
func env_(s: Sim) -> Envoys: return s.parts.envoys
func send_(s: Sim, h: int, job: String, foe := -1) -> void: env_(s).request(s.players[1], "envoy", [h, job, foe])
func pass_(s: Sim, sec: float) -> void: for i in int(sec): env_(s).second()
func dem_(s: Sim) -> Demands: return s.parts.demands
func answer_(s: Sim, a: String) -> void: dem_(s).request(s.players[1], "demand", [dem_(s).ids, a])
func cost_(s: Sim) -> float: return float(Envoys.cost(s.level, s.cost_mul()))

func test_envoys_room() -> void:
	ok(range(0, 12).map(Envoys.room) == [0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3], "by rank: %s" % [range(0, 12).map(Envoys.room)])
	var s := world_(2); send_(s, 0, "court"); ok(env_(s).out.is_empty() and said[-1].begins_with("Envoys go out once") and s.credits == 1e9, "not before rank 3: %s" % said[-1])
	for q in [[3, 1], [6, 2], [9, 3]]:
		s = world_(q[0]); for h in 4: send_(s, h, "court")
		ok(env_(s).out.size() == q[1] and said[-1] == "All your envoys are away" and s.credits == 1e9 - q[1] * cost_(s), "rank %d: %s %s" % [q[0], env_(s).out.keys(), said[-1]])
	s = world_(9); send_(s, 0, "court"); send_(s, 0, "learn"); ok(env_(s).out.size() == 1 and env_(s).out[0].job == "court" and said[-1] == "Your envoy is there already", "one to a house: %s" % said[-1])
func test_envoys_cost() -> void:
	var s := world_(); ok(cost_(s) == int(maxf(10.0, snappedf(D.share * Parley.unit(3, s.cost_mul()), 10.0))), "half a first gift: %s" % cost_(s))
	s.credits = cost_(s) - 5.0; send_(s, 0, "court"); ok(env_(s).out.is_empty() and said[-1] == "You need 5 talents more", "too little: %s" % said[-1])
	s.credits = cost_(s) + 5.0; send_(s, 0, "court"); ok(env_(s).out.size() == 1 and s.credits == 5.0, "paid: %s" % s.credits)
	env_(s).request(s.players[1], "envoy_home", [0]); ok(env_(s).out.is_empty() and s.credits == 5.0 and s.rep == [0.0, 0.0, 0.0, 0.0], "called home: nothing back, nothing lost")
func test_envoys_requests() -> void:
	var s := world_(9); var e := env_(s)
	for a: Array in [[], [4, "court", -1], [0.0, "court", -1], [0, "x", -1], [0, "court"], [0, 1, -1], [0, "sow", 4], [0, "sow", "1"]]:
		ok(e.request(s.players[1], "envoy", a) and e.out.is_empty() and s.credits == 1e9, "nonsense: %s" % [a])
	ok(not e.request(s.players[1], "parley", []), "not its own"); send_(s, 0, "court", 2); ok(e.out[0].foe == -1, "a foe counts for stirring up only")
	e.request(s.players[1], "envoy_home", [9]); e.request(s.players[1], "envoy_home", [2]); ok(e.out.size() == 1, "nobody there")
func test_envoys_court() -> void:
	var s := world_(); var before := s.rng.state; e_rig(s, 0.0); send_(s, 1, "court"); ok(env_(s).out[1].caught == 0.0, "never caught")
	pass_(s, D.time - 1); ok(s.rep[1] == 0.0 and env_(s).out.size() == 1, "not early"); pass_(s, 1)
	ok(env_(s).out.is_empty() and s.rep == [0.0, D.court, 0.0, 0.0] and s.parts.wrath.last[1][0] == "courted", "won over: %s %s" % [s.rep, s.parts.wrath.last])
	ok(Wrath.WHY.has("courted") and Wrath.WHY.has("caught") and Data.OPINIONS.last.has("courted") and Data.OPINIONS.last.has("caught") and Leaders._lowers("caught") and not Leaders._lowers("courted"), "the keys")
	ok(s.rng.state == before, "never the dice of the world")
	s = world_(); s.rep[3] = 30.0; s.rep[1] = 19.0; send_(s, 1, "court"); ok(env_(s).out.is_empty() and said[-1] == "They cannot think any better of you now", "next to a friend its rival stays neutral: %s" % said[-1])
	s = world_(); s.rep[1] = 100.0; send_(s, 1, "court"); ok(env_(s).out.is_empty(), "nor beyond the most")
func e_rig(s: Sim, x: float) -> void: env_(s).rigged = x
func test_envoys_caught() -> void:
	for job: String in ["learn", "sow"]:
		var w_ := world_(); e_rig(w_, 0.0); send_(w_, 0, job, 1 if job == "sow" else -1); var at: float = env_(w_).out[0].caught; ok(at >= 1.0 and at <= D.time, "found out somewhere on the way: %s" % at)
		ok(env_(w_).state().out[0].size() == 3, "nobody is told: %s" % [env_(w_).state()])
		pass_(w_, D.time - at); ok(env_(w_).out.is_empty() and w_.rep[0] == D.caught and w_.parts.wrath.last[0][0] == "caught" and said[-1] == "The %s caught your envoy" % Data.HOUSES[0].name, "%s: %s %s" % [job, w_.rep, said])
		ok(w_.parts.leaders.known(0).is_empty() and dem_(w_).matter.is_empty(), "and nothing came of it")
	var s := world_(); e_rig(s, D.jobs.learn.catch); send_(s, 0, "learn"); ok(env_(s).out[0].caught == 0.0, "the chance")
	e_rig(s, D.jobs.learn.catch - 0.01); env_(s).out.clear(); send_(s, 0, "learn"); ok(env_(s).out[0].caught > 0.0, "and just below it")
	var caught := 0; s = world_(9)
	for i in 500:
		s.time = i * 7.0; env_(s).out.clear(); env_(s)._send(0, "sow", 1); if env_(s).out[0].caught > 0.0: caught += 1
	ok(caught > 150 and caught < 250, "about 4 in 10: %d of 500" % caught)
func test_envoys_learn() -> void:
	var s := world_(); var L: Leaders = s.parts.leaders; var two: Array = L.traits(2); e_rig(s, 0.99)
	send_(s, 2, "learn"); pass_(s, D.time); ok(L.known(2).size() == 1 and L.known(2)[0] in two and env_(s).owed == [0, 0, 0, 0], "a trait: %s" % [L.known(2)])
	ok(said[-1] == Data.LEADERS.learned % [Data.HOUSES[2].name, Data.LEADERS.traits[L.known(2)[0]].name], "said as elsewhere: %s" % said[-1])
	send_(s, 2, "learn"); pass_(s, D.time); ok(L.known(2).size() == 2 and env_(s).owed[2] == 0, "the other")
	send_(s, 2, "learn"); pass_(s, D.time); ok(env_(s).owed == [0, 0, 1, 0] and said[-1] == "The %s owes you a debt" % Data.HOUSES[2].name, "a secret: %s %s" % [env_(s).owed, said[-1]])
	env_(s).owed[2] = D.owed; send_(s, 2, "learn"); ok(env_(s).out.is_empty() and said[-1].begins_with("You know all about him"), "nothing more to gain: %s" % said[-1])
	ok(not env_(s).owe(2) and env_(s).owed[2] == D.owed, "never more")
func test_envoys_sow() -> void:
	var s := world_(); var d := dem_(s); e_rig(s, 0.99); send_(s, 0, "sow"); ok(env_(s).out.is_empty() and said[-1] == "Choose a house", "a foe: %s" % said[-1])
	send_(s, 0, "sow", 0); ok(env_(s).out.is_empty() and said[-1] == "They can claim no field of that house now", "not itself: %s" % said[-1])
	send_(s, 0, "sow", 1); pass_(s, D.time); ok(env_(s).out.is_empty() and d.matter.get("kind") == "side" and d.matter.house == 0 and d.matter.foe == 1, "a claim: %s %s" % [env_(s).out, d.matter])
	# waits while a matter is open, and while they fight
	s = world_(); d = dem_(s); e_rig(s, 0.99); send_(s, 2, "sow", 3); d._open("talents", 1, 900.0, "", 5); pass_(s, D.time + 50)
	ok(env_(s).out[2].left == 0.0 and d.matter.kind == "talents", "waits: %s" % [env_(s).out]); ok(env_(s).state().out[2] == ["sow", 3, 0], "and is told so")
	d.matter = {}; s.parts.feuds.march(0, 1, 1, -1); pass_(s, 5); ok(env_(s).out.size() == 1, "while two fight"); s.parts.feuds.fight = {}; pass_(s, 1); ok(env_(s).out.is_empty() and d.matter.get("foe") == 3, "then: %s" % [d.matter])
	# impossible by the fields
	s = world_(); s.parts.feuds.owner = [0, 0, 0, 0, 1, 2, 2, 3]; send_(s, 0, "sow", 2); ok(env_(s).out.is_empty() and said[-1] == "They can claim no field now", "it holds the most: %s" % said[-1])
	send_(s, 1, "sow", 3); ok(env_(s).out.is_empty() and said[-1] == "They can claim no field of that house now", "nor does a house give up its last: %s" % said[-1])
	s = world_(); e_rig(s, 0.99); send_(s, 0, "sow", 1); s.parts.feuds.owner = [0, 0, 0, 0, 1, 2, 2, 3]; pass_(s, D.time); ok(env_(s).out.is_empty() and dem_(s).matter.is_empty() and said[-1].begins_with("Your envoy comes home"), "gone by then: %s" % said[-1])
	var peace: String = Data.COVENANTS.keys().filter(func(c): return Data.COVENANTS[c].get("mods", {}).get("raids", 1.0) <= 0.0)[0]
	s = world_(); s.covenant = peace; s.mods_changed(); send_(s, 0, "sow", 1); ok(env_(s).out.is_empty() and said[-1] == "No house claims anything under this covenant", "%s: %s" % [peace, said[-1]])
	send_(s, 0, "court"); pass_(s, D.time); ok(s.rep[0] == D.court, "but the others still work")
func test_envoys_war_and_truce() -> void:
	var s := world_(9); send_(s, 0, "court"); send_(s, 1, "learn"); s.parts.war.declare(0, "A"); var had: float = s.rep[0]
	s.raid = {house = 1}; pass_(s, 1); ok(not env_(s).out.has(0) and env_(s).out.has(1) and s.rep[0] == had and said[-1].ends_with("you are at war with them"), "war sends him home: %s %s" % [env_(s).out.keys(), said[-1]])
	s.raid = {}; send_(s, 0, "court"); ok(not env_(s).out.has(0) and said[-1] == "You are at war with them", "none goes: %s" % said[-1])
	s.parts.wrath.truce[2] = 100.0; send_(s, 2, "court"); ok(not env_(s).out.has(2) and said[-1] == "No envoys during the truce for their captain", "nor in a truce: %s" % said[-1])
func test_envoys_time_stands() -> void:
	var s := world_(); send_(s, 0, "court"); var p: Sim.P = s.players[1]
	s.players.clear(); pass_(s, 500); ok(env_(s).out[0].left == D.time, "nobody here"); s.players[1] = p
	s.raid = {house = 1}; pass_(s, 500); ok(env_(s).out[0].left == D.time, "a raid"); s.raid = {}
	s.parts.sabbath.phase = "rest"; s.mods_changed(); pass_(s, 500); ok(env_(s).out[0].left == D.time, "the day of rest"); s.parts.sabbath.phase = ""
	s.parts.flood.phase = 1; s.mods_changed(); pass_(s, 500); ok(env_(s).out[0].left == D.time, "the flood"); send_(s, 1, "court"); ok(env_(s).out.size() == 1, "and nobody goes")
	s.parts.flood.phase = 0; s.mods_changed(); env_(s).still = true; pass_(s, 500); ok(env_(s).out[0].left == D.time, "still")
func test_envoys_feud_debt() -> void:
	for side: int in [-1, 0, 1]:
		var w_ := world_(); var war_: Feuds = w_.parts.feuds; war_.march(0, 1, 1, side); war_.rigged = 0.0; for i in int(Data.FEUDS.march): war_.second()
		ok(env_(w_).owed == ([1, 0, 0, 0] if side == 0 else [0, 0, 0, 0]), "the side that won, if you backed it: %d %s" % [side, env_(w_).owed])
	var s := world_(); var f: Feuds = s.parts.feuds; f.march(0, 1, 1, 0); s.parts.war.declare(0, "A"); f.rigged = 0.0; f._decide(); ok(env_(s).owed[0] == 0, "none from an enemy")
func test_envoys_bargain() -> void:
	var s := world_(9); var P: Parley = s.parts.parley; s.fac.add("mast", Vector2i(30, 30), 0); var t := Parley.nothing(); t.pacts = ["hold"]; t.foe = 1; t.debt = true
	ok(Parley.refuses(P.sight(0), t) == "They owe you nothing", "no debt: %s" % Parley.refuses(P.sight(0), t))
	env_(s).owed[0] = 2; var rows := Parley.weigh(P.sight(0), t); var plain := t.duplicate(true); plain.debt = false
	ok(rows.filter(func(q): return q[0] == "debt") == [["debt", D.term]] and is_equal_approx(Parley.sum(rows), Parley.sum(Parley.weigh(P.sight(0), plain)) + D.term), "20 points: %s" % [rows])
	t.pacts = ["trade"]; t.foe = -1; ok(Parley.refuses(P.sight(0), t) == "A debt only pays for a pact", "nothing to pay for: %s" % Parley.refuses(P.sight(0), t))
	t.pacts = []; t.take = 10.0; ok(Parley.refuses(P.sight(0), t) == "A debt only pays for a pact", "never talents: %s" % Parley.refuses(P.sight(0), t))
	t.pacts = ["passage"]; t.take = 0.0; rows = Parley.weigh(P.sight(0), t); ok(rows.filter(func(q): return q[0] == "debt") == [["debt", Data.PARLEY.pacts.passage.cost]], "only what the pact costs: %s" % [rows])
	t.take = Parley.unit(s.level, s.cost_mul()); ok(not Parley.agrees(P.sight(0), t), "and no talents with it: %s" % [Parley.weigh(P.sight(0), t)])
	s.rep[0] = 40.0; rows = Parley.weigh(P.sight(0), t); var x := {}; for q in rows: x[q[0]] = q[1]
	ok(x.mood + x.debt <= Data.PARLEY.pacts.passage.cost + 0.001, "feeling and debt together pay no more than the pact: %s" % [rows])
	s.rep[0] = 0.0; t.take = 0.0; P.request(s.players[1], "parley", [0, t]); ok(P.holds(0, "passage") and env_(s).owed[0] == 1 and s.credits == 1e9, "struck, and one is used: %s %s" % [P.pacts, env_(s).owed])
	t.pacts = ["hold"]; t.foe = 1; P.request(s.players[1], "parley", [0, t]); ok(P.holds(0, "hold") == Parley.agrees(P.sight(0), t) or env_(s).owed[0] == 0, "the second: %s" % env_(s).owed[0])
	# refused: the debt stays
	env_(s).owed[2] = 1; s.rep[2] = -70.0; var big := Parley.nothing(); big.pacts = ["peace"]; big.debt = true; P.request(s.players[1], "parley", [2, big]); ok(env_(s).owed[2] == 1 and not P.holds(2, "peace"), "not enough: it stays")
	ok(Parley.read(big).debt and not Parley.read({pacts = ["trade"]}).debt and not Parley.read({debt = 1}).debt and not Parley.nothing().debt, "read")
	s.rep = [0.0, 0.0, 0.0, 0.0]; for i in 50: s.time = i * 13.0; P.offers = {}; P.offer_now(); for h: int in P.offers: ok(not P.offers[h].terms.debt, "their offers never ask for it")
func test_envoys_demand_debt() -> void:
	for kind: String in ["talents", "tribute"]:
		var w_ := world_(9); var dem := dem_(w_); w_.rep[1] = 5.0; dem._open(kind, 1, 900.0, "", 500); answer_(w_, "debt"); ok(not dem.matter.is_empty() and said[-1] == "They owe you nothing", "%s without one: %s" % [kind, said[-1]])
		env_(w_).owed[1] = 2; answer_(w_, "debt")
		ok(dem.matter.is_empty() and env_(w_).owed[1] == 1 and w_.credits == 1e9 and w_.rep == [0.0, 5.0, 0.0, 0.0] and not w_.parts.war.at_war(1) and dem.wait >= Data.DEMANDS.every.x, "%s settled: %s %s" % [kind, w_.rep, env_(w_).owed])
		ok(said[-1] == "You reminded the %s of what they owe you" % Data.HOUSES[1].name, "told: %s" % said[-1])
	var s := world_(9); var d := dem_(s); env_(s).owed = [3, 3, 3, 3]
	d._open("greeting", 0, 600.0); answer_(s, "debt"); ok(not d.matter.is_empty(), "not for a greeting"); d.matter = {}
	d.ask_side(0, 1, 1); answer_(s, "debt"); ok(not d.matter.is_empty() and env_(s).owed == [3, 3, 3, 3], "nor for a side")
func test_envoys_same_on_both() -> void:
	var s := world_(9); var e := env_(s); send_(s, 3, "court"); s.parts.wrath.truce[2] = 50.0; e.owed[1] = 2
	var told: Dictionary = bytes_to_var(var_to_bytes(e.state())); ok(told.owed == [0, 2, 0, 0] and told.out[3] == ["court", -1, int(D.time)], "told: %s" % [told])
	for h in 4: for job: String in D.jobs: for foe in [-1, 0, 1, 2]:
		var seen := e.sight(h); var other: Dictionary = bytes_to_var(var_to_bytes(seen))
		ok(Envoys.why_not(seen, job, foe) == Envoys.why_not(other, job, foe), "the same words: %d %s %d" % [h, job, foe])
	var P: Parley = s.parts.parley; var t := Parley.nothing(); t.pacts = ["passage"]; t.debt = true
	var c := Parley.see(1, s.level, Data.CREWS[0].cost, s.rep, P.fear(1), P.purse[1], P.oath, P.pacts, 0.0, false, s.parts.leaders.bargains(1), told.owed[1])
	ok(str(Parley.weigh(c, t)) == str(Parley.weigh(P.sight(1), t)), "the host weighs the same: %s %s" % [Parley.weigh(c, t), Parley.weigh(P.sight(1), t)])
func test_envoys_saved() -> void:
	var s := world_(9); var e := env_(s); e_rig(s, 0.0); send_(s, 0, "learn"); send_(s, 1, "sow", 2); e_rig(s, 0.99); send_(s, 2, "court"); e.out[1].left = 0.0; e.owed = [1, 0, 3, 2]
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(env_(t).keep() == e.keep() and env_(t).state() == e.state(), "as it was: %s" % [env_(t).keep()])
	var old := s.to_save(); old.parts.erase("envoys"); t = Sim.from_save(bytes_to_var(var_to_bytes(old))); ok(env_(t).keep().is_empty() and env_(t).owed == [0, 0, 0, 0], "a world from before")
	var q := env_(world_()); var good := {job = "sow", foe = 1, left = 50.0, caught = 20.0}
	q.take({out = {0: good}, owed = [1, 2, 3, 0]}); ok(q.out == {0: good} and q.owed == [1, 2, 3, 0], "read: %s" % [q.out])
	q.take({out = {0: good.merged({left = 1e9, caught = NAN}, true)}, owed = [9, -1, 1.0, "2"]}); ok(q.out[0].left == D.time and q.out[0].caught == 0.0 and q.owed == [3, 0, 0, 0], "within bounds: %s %s" % [q.out, q.owed])
	for bad: Dictionary in [{job = "x"}, {job = 1}, {foe = 0}, {foe = -1}, {foe = 4}, {foe = "1"}, {left = NAN}, {left = "x"}, {job = "court"}, {job = "court", foe = -1, left = 0.0}]:
		q.take({out = {0: good.merged(bad, true)}}); ok(q.out.is_empty(), "left out: %s" % [bad])
	for bad: Variant in [{4: good}, {"0": good}, {0: 1}, [good], "x"]:
		q.take({out = bad, owed = bad}); ok(q.out.is_empty() and q.owed == [0, 0, 0, 0], "garbage: %s" % [bad])
	var P: Parley = s.parts.parley; P.offers = {}; var terms := Parley.nothing(); terms.pacts = ["trade"]; terms.erase("debt"); P.take({offers = {1: [terms, 50.0]}}); ok(P.offers[1].terms.debt == false, "an offer from before")
func test_envoys_console() -> void:
	var s := world_(); var e := env_(s); e_rig(s, 0.0); send_(s, 0, "learn"); s.request(1, "dev", ["sv_cheats", ["1"]]); s.request(1, "dev", ["envoy", []]); pass_(s, 1)
	ok(e.out.is_empty() and s.parts.leaders.known(0).size() == 1 and s.rep[0] == 0.0, "to the end, and not caught: %s" % [said])
