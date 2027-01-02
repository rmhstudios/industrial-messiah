extends SceneTree
## godot --headless --path . -s tests/war_test.gd: war with the great houses, see the part `war`. tests/run.sh runs it with the unit tests.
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

# ---------------------------------------------------------------- helpers
const D := Data.WAR
const B := Data.BONDS
var said: Array = []
func run(s: Sim, sec: float) -> void: for i in int(round(sec / Data.TICK)): s.tick()
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
func world_(crew := 1) -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.council.still = true; s.parts.feuds.still = true; s.old_hub(); for k in Data.ITEMS: s.storage[k] = 100000
	s.credits = 1e9; s.level = 8; s.raids_won = 1; s.parts.wrath.parties = 1; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false
	said = []; var heard := said; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	for i in crew: s.join(i + 1, char(65 + i)).pos = s.terrain.at(Vector2(i * 2, 24))
	said.clear(); return s
func war_(s: Sim) -> War: return s.parts.war
func pass_(s: Sim, sec: float) -> void: for i in int(sec): war_(s).second()
func toasts_() -> Array: return said.filter(func(q): return q[0] == "toast").map(func(q): return q[1][0])
func told_() -> Array: return said.filter(func(q): return q[0] == "war").map(func(q): return q[1])
func peace_(s: Sim, house: int) -> void:
	var t := Parley.nothing(); t.pacts = ["peace"]; s.request(1, "parley", [house, Parley.balanced(s.parts.parley.sight(house), t)])

# ---------------------------------------------------------------- declaring
func test_war_declared() -> void:
	for rep: float in [-100.0, -60.0, -30.0, -20.0, 0.0, 19.0, 20.0, 59.0, 60.0, 100.0]:
		for truce: float in [0.0, 5000.0]:
			var s := world_(); var w: Wrath = s.parts.wrath; s.rep = [0.0, rep, 0.0, 0.0]; w.truce[1] = truce; said.clear(); s.request(1, "war", [1])
			ok(war_(s).at_war(1) and not war_(s).fair(1) and w.truce[1] == 0.0 and s.rep[1] == minf(rep, D.declared) and s.rep[3] == D.glad, "declared at %d, truce %d: %s" % [rep, truce, s.rep])
			ok(told_() == [[1, "declared", []]] and toasts_().any(func(x): return "declared war" in x and "2 minutes" in x), "%s" % [toasts_()])
	var s := world_(); s.level = 0; for b: Factory.B in s.fac.of("hub").duplicate(): s.fac.remove(b)
	s.request(1, "war", [2]); ok(war_(s).at_war(2), "no rank and no mast needed"); said.clear(); s.request(1, "war", [2]); ok(told_().is_empty() and toasts_() == ["War with them is declared already"], "%s" % [toasts_()])
	pass_(s, D.arm - 1); ok(not war_(s).fair(2), "they have time to arm"); pass_(s, 1); ok(war_(s).fair(2) and war_(s).soon.is_empty() and told_() == [[2, "begun", []]], "it begins: %s" % [told_()]); said.clear(); s.request(1, "war", [2]); ok(toasts_() == ["You are at war with them already"], "%s" % [toasts_()])
func test_war_pacts() -> void:
	var s := world_(); var P: Parley = s.parts.parley; s.rep[1] = 30.0; P.pacts = [[1, "trade", 100.0, -1], [1, "aid", 100.0, -1], [0, "trade", 100.0, -1]]; P.offers = {1: {terms = Parley.nothing(), left = 100.0}}
	s.request(1, "war", [1]); ok(P.pacts == [[0, "trade", 100.0, -1]] and P.offers.is_empty() and P.oath == 0.0, "all over, no word broken: %s" % [P.pacts])
	var c := P.sight(1); ok(c.war and Parley.why_not(c, "trade") == "You are at war with them" and Parley.why_not(c, "passage") != "" and Parley.why_not(c, "peace") == "", "only peace")
	ok(is_equal_approx(Parley.cost(c, "peace"), Data.PARLEY.pacts.peace.cost.hostile + D.peace) and not Parley.see(1, 8, 1.0, s.rep, 0.0, 1.0, 0.0, [], 0.0).war, "which costs more")
	ok(P.offerable().filter(func(q): return q[0] == 1).all(func(q): return q[1] == "peace") and P.offerable().any(func(q): return q[0] == 1), "and only peace is offered: %s" % [P.offerable()])
	said.clear(); peace_(s, 1); ok(P.holds(1, "peace") and not war_(s).at_war(1) and told_() == [[1, "over", []]] and toasts_().any(func(x): return "no longer declared" in x), "peace calls it off: %s" % [toasts_()])

# ---------------------------------------------------------------- nobody gets stuck
func test_war_ends() -> void:
	for rep: float in [-100.0, -30.0, 0.0, 100.0]:
		var s := world_(); var w: Wrath = s.parts.wrath; s.rep[1] = rep; s.request(1, "war", [1]); pass_(s, D.arm); peace_(s, 1); ok(not war_(s).at_war(1) and s.parts.parley.holds(1, "peace"), "peace from %d: %s" % [rep, toasts_()])
		s = world_(); w = s.parts.wrath; s.rep[1] = rep; s.request(1, "war", [1]); pass_(s, D.arm); w.captain(1); ok(not war_(s).at_war(1) and w.truce[1] == B.truce, "their captain from %d" % rep)
		s = world_(); w = s.parts.wrath; s.rep[1] = rep; s.request(1, "war", [1]); pass_(s, D.arm); var gifts := 0; s.credits = 1e30
		while war_(s).at_war(1) and gifts < 20: w.filled(1); gifts += 1
		ok(not war_(s).at_war(1) and s.rep[1] >= B.levels.neutral, "favour from %d: %d contracts, %s" % [rep, gifts, s.rep])
	var s := world_(); var w: Wrath = s.parts.wrath; s.request(1, "war", [1]); s.parts.wrath.filled(1); s.parts.wrath.filled(1); ok(not war_(s).at_war(1), "before it began, too: %s" % [s.rep])
	s.request(1, "war", [1]); pass_(s, D.arm); s.parts.opinions.still = false; for i in 15000: s.parts.opinions.second()
	ok(not war_(s).at_war(1), "left alone they forget: %s" % [s.rep])

# ---------------------------------------------------------------- treachery and the league
func test_war_treachery() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var W := war_(s); w.broke(1, "works", Vector2.ZERO)
	ok(told_() == [[1, "treachery", [0, 2]]] and s.rep == [D.declared, D.treachery, D.declared, D.others], "who joins: %s %s" % [told_(), s.rep])
	ok(W.fair(1) and W.fair(0) and W.fair(2) and not W.fair(3) and W.league == {victim = 1, left = D.league, others = [0, 2]}, "the rival does not, unless it hates you: %s" % [W.league])
	said.clear(); var had: float = s.rep[0]; w.broke(0, "works", Vector2.ZERO); w.broke(1, "works", Vector2.ZERO); ok(s.rep[0] == had + B.works and told_().is_empty() and s.rep[3] == D.others, "once a war: %s" % [s.rep])
	s = world_(); w = s.parts.wrath; s.rep = [50.0, 0.0, 10.0, 5.0]; w.truce[2] = 500.0; w.broke(1, "works", Vector2.ZERO); ok(war_(s).league.is_empty() and war_(s).begun == [1], "who likes you, and who keeps the peace, stays out: %s %s" % [war_(s).begun, s.rep])
	s = world_(); w = s.parts.wrath; s.rep[3] = -10.0; w.broke(1, "works", Vector2.ZERO); ok(war_(s).league.others == [0, 2, 3], "a hostile rival joins: %s %s" % [war_(s).league, s.rep])
	# whoever makes peace leaves it
	W = war_(s); peace_(s, 2); ok(W.league.others == [0, 3] and not W.at_war(2), "left: %s %s" % [W.league, toasts_()]); w.captain(3); ok(W.league.others == [0], "by their captain, too")
	s.credits = 1e30; s.request(1, "gift", [0]); ok(s.credits == 1e30, "no gifts in a war"); while W.at_war(0): w.filled(0)
	ok(W.league.is_empty() and W.fair(1), "nobody is left")
	s = world_(); W = war_(s); s.parts.wrath.broke(1, "works", Vector2.ZERO); peace_(s, 1); ok(W.league.is_empty() and W.begun == [0, 2], "with the victim it is over, their own wars are not: %s %s" % [W.league, W.begun])
	s = world_(); W = war_(s); s.parts.wrath.broke(1, "works", Vector2.ZERO); pass_(s, D.league); ok(W.league.is_empty() and W.begun == [0, 1, 2] and toasts_().any(func(x): return "no longer stand together" in x), "two hours")

# ---------------------------------------------------------------- raids
func fight_(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): (func(): for p: Sim.P in s.players.values(): p.hp = 100.0).call(); s.tick()
func test_war_by_raid() -> void:
	var s := world_(); s.start_raid(0); ok(not war_(s).at_war(0), "a neutral house means no war by it: the first raid of all")
	s = world_(); s.rep[0] = -40.0; said.clear(); s.start_raid(0); ok(war_(s).fair(0) and told_() == [[0, "begun", []]] and toasts_().any(func(x): return "struck first" in x), "they struck first: %s" % [toasts_()])
	s = world_(); s.request(1, "war", [0]); s.start_raid(0); ok(war_(s).fair(0) and war_(s).soon.is_empty(), "sooner than declared")
	s = world_(); s.rep[0] = 30.0; s.start_raid(0); ok(not war_(s).at_war(0), "a friend means nothing by it")
	s = world_(); s.rep[1] = -40.0; s.clock = 0.85; s.start_raid(1); ok(s.raid.get("hush", false) and not war_(s).at_war(1), "nobody has heard of it"); fight_(s, Data.RAIDS.near + 2.0); ok(war_(s).fair(1), "until it is seen: %s" % s.raid)
	s = world_(); s.rep[2] = -40.0; s.start_raid(2); ok(s.raid.has("price") and not war_(s).at_war(2), "a toll is not a blow"); s.request(1, "vote", ["toll", 0]); run(s, 0.5); ok(s.raid.is_empty() and not war_(s).at_war(2), "paid")
func test_war_league_raid() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; s.parts.wrath.broke(0, "works", Vector2.ZERO); var members: Array = war_(s).members(); ok(members.size() == 3, "%s" % [members]); s.start_raid(0); s.raid.t = 0.5; fight_(s, 1.5)
	ok(s.raid.state == "fight" and w.of_band(s.raid.band).all(func(e): return e.house == 0), "one house to begin with"); fight_(s, D.after - 5.0); ok(not s.raid.has("joined"), "not yet"); fight_(s, 8.0)
	var h: int = s.raid.get("joined", -1); ok(h in members and h != 0 and w.of_band(s.raid.band).any(func(e): return e.house == h) and toasts_().any(func(x): return "marches with them" in x), "another comes along: %s %s" % [s.raid, war_(s).league])
	ok(s.count_ents("enemy") <= Data.WRATH.awake, "within what may be awake: %d" % s.count_ents("enemy")); var had := s.count_ents("enemy"); fight_(s, 10.0); ok(s.count_ents("enemy") <= had, "once")
	var t := again_(s); ok(t.raid.get("joined", -1) == h, "saved with the raid")
	s.raid = {}; s.start_raid(2); s.raid.t = 0.5; fight_(s, D.after + 5.0); ok(not s.raid.has("joined"), "who is not of it comes alone")
	s = world_(); s.parts.wrath.broke(0, "works", Vector2.ZERO); s.great = true; s.raid_t = 0.0; run(s, 1.1); ok(s.raid.get("joined", 0) == -1, "the great raid is alone: %s" % s.raid)
	s = world_(); s.level = 3; s.parts.wrath.broke(0, "works", Vector2.ZERO); s.parts.wrath.coming = 0; s.parts.wrath.lesson = true; s.raid_t = 0.0; run(s, 1.1); ok(s.raid.get("house", -1) == 0 and s.raid.get("joined", 0) == -1, "and the first: %s" % s.raid)

# ---------------------------------------------------------------- who comes near
func test_war_warned() -> void:
	var s := world_(2); var W: War = war_(s); s.raid_t = 500.0; run(s, 2.0); var l: Array = W.sites(); ok(["fortress", "keep", "manna works"].all(func(k): return l.any(func(q): return q[2] == k)), "what stands: %s" % [l])
	var q: Array = l.filter(func(x): return x[2] == "fortress")[0]; var h: int = q[0]; var far := func(x: Array) -> bool: return l.all(func(o): return o == x or o[1].distance_to(x[1]) > D.warn * 2.0)
	var alone := l.filter(func(x): return far.call(x)); if alone: q = alone[0]; h = q[0]
	var heard := func(peer: int) -> Array: return said.filter(func(m): return m[0] == "toast" and m[2] == peer and ("treachery" in m[1][0])).map(func(m): return m[1][0])
	said.clear(); s.players[1].pos = s.terrain.at(q[1] + Vector2(D.warn - 5.0, 0)); W.second(); var first: Array = heard.call(1); ok(first.size() >= 1 and Data.HOUSES[h].name in first[0] and "Contracts" in first[0] and heard.call(2).is_empty(), "only whoever is near: %s" % [first])
	said.clear(); W.second(); ok(heard.call(1).is_empty(), "not again at once"); pass_(s, D.again); ok(heard.call(1).size() >= 1, "after ten minutes: %s" % [heard.call(1)])
	said.clear(); s.request(1, "war", [h]); for p in [1, 2]: s.request(p, "vote", ["war%d" % h, 0])   # two are here, so they vote
	s.parts.votes.tick(0.1); W.second(); ok(heard.call(1).filter(func(x): return Data.HOUSES[h].name in x).all(func(x): return "begins in" in x) and not heard.call(1).filter(func(x): return Data.HOUSES[h].name in x).is_empty(), "declared: when it begins: %s" % [heard.call(1)])
	pass_(s, D.arm); said.clear(); pass_(s, D.again + 1); ok(heard.call(1).filter(func(x): return Data.HOUSES[h].name in x).is_empty(), "at war nobody needs telling")

# ---------------------------------------------------------------- told and kept
func test_war_saved() -> void:
	var s := world_(); var W := war_(s); ok(W.state().is_empty() and W.keep().is_empty(), "nothing to tell"); s.parts.wrath.broke(1, "works", Vector2.ZERO); s.request(1, "war", [3]); pass_(s, 10)
	ok(W.state() == {at = [0, 1, 2], soon = {3: int(D.arm) - 10}, league = [1, int(D.league) - 10, [0, 2]]} and Wire.sane(W.state()), "%s" % [W.state()])
	var a := again_(s); var V := war_(a); ok(V.begun == W.begun and V.soon == W.soon and V.league == W.league, "there again: %s %s %s" % [V.begun, V.soon, V.league])
	var old := s.to_save(); old.parts.erase("war"); var b := Sim.from_save(bytes_to_var(var_to_bytes(old))); ok(war_(b).keep().is_empty(), "a world from before"); b.parts.erase("war"); b.parts.wrath.broke(1, "works", Vector2.ZERO); b.parts.wrath.captain(1); ok(b.parts.wrath.truce[1] > 0.0, "and without the part the houses go on")
func test_war_garbage() -> void:
	var s := world_(); var W := war_(s); said.clear()
	for a: Array in [[], [4], [-1], ["1"], [1.0], [null], [1, 1], [[1]], [{}]]: s.request(1, "war", a)
	ok(W.keep().is_empty() and s.rep == [0.0, 0.0, 0.0, 0.0] and told_().is_empty(), "nothing came of it: %s" % [W.keep()])
	for bad: Dictionary in [{}, {at = 5, soon = [], league = "x"}, {at = [4, -1, "1", 1.5], soon = {9: 5.0, 1: "x", 2: -5.0, "3": 4.0}, league = [1, 100.0, [2]]}, {league = [1]}, {at = [1], league = [1, INF, [2]]}, {at = [1], league = [1, 50.0, [1, 7, 3]]}]:
		W.take(bad); ok(W.soon.is_empty() and W.league.is_empty() and W.begun.all(func(h): return h == 1), "%s -> %s" % [bad, W.keep()])
	W.take({at = [2, 2, 1], soon = {1: 5.0, 3: 1e9}, league = [2, 1e9, [1, 1]]}); ok(W.begun == [2, 1] and W.soon == {3: D.arm} and W.league == {victim = 2, left = D.league, others = [1]}, "what is too much is cut: %s" % [W.keep()])
