extends SceneTree
## godot --headless --path . -s tests/fealty_test.gd: houses that are sworn to the crew, and the yes or no that a crew of more than one is asked first, see the part `fealty`.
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

const D := Data.FEALTY
var said: Array = []
## A world with so many of the crew and plenty of talents, where nobody's temper changes a number and nothing comes by itself.
func world_(rank := 7, crew := 1) -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.council.still = true; s.parts.feuds.still = true
	for i in crew: s.join(i + 1, char(65 + i))
	s.level = rank; s.storage = {}; s.credits = 1e9; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.parts.demands.greeted = true; said = []
	var heard := said; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	return s
func fea_(s: Sim) -> Fealty: return s.parts.fealty
func ask_(s: Sim, h: int, peer := 1) -> void: s.request(peer, "fealty", [h])
func let_(s: Sim, h: int) -> void: s.request(1, "release", [h])
func pass_(s: Sim, sec: float) -> void: for i in int(sec): fea_(s).second()
## Sworn without asking and without what it costs.
func sworn_(s: Sim, h: int) -> void: fea_(s).swear(h, "A")
func loyalty_(s: Sim, h: int) -> float: return fea_(s).oath[h].loyalty
func price_(s: Sim) -> float: return Fealty.cost(s.level, s.cost_mul(), 0.0)
## Everybody of `yes` says yes, everybody of `no` says no, and time runs until the vote is over.
func vote_(s: Sim, key: String, yes: Array, no: Array = []) -> void:
	for p: int in yes: s.request(p, "vote", [key, 0])
	for p: int in no: s.request(p, "vote", [key, 1])
	for i in int(D.ask * 10) + 5: s.parts.votes.tick(0.1)
	for i in int(Data.VOTE_SHOWN * 10) + 5: s.parts.votes.tick(0.1)

func test_fealty_ally() -> void:
	var s := world_(); s.rep[1] = D.favour - 1.0; ask_(s, 1); ok(not fea_(s).sworn(1) and said[-1].begins_with("They swear as your ally") and s.credits == 1e9, "not below ally: %s" % said[-1])
	s.rep[1] = D.favour; s.credits = price_(s) - 5.0; ask_(s, 1); ok(not fea_(s).sworn(1) and said[-1] == "You need 5 talents more", "too little: %s" % said[-1])
	ok(price_(s) == D.gifts * Parley.unit(7, s.cost_mul()), "three first gifts: %s" % price_(s))
	s.credits = price_(s) + 5.0; ask_(s, 1); ok(fea_(s).sworn(1) and s.credits == 5.0 and loyalty_(s, 1) == D.start and "The %s is sworn to you" % Data.HOUSES[1].name in said, "sworn to you and paid for: %s %s" % [s.credits, said])
	ask_(s, 1); ok(said[-1] == "They are sworn to you already", "once: %s" % said[-1])
	ok(Verses.ROWS.has("fealty") and Verses.ROWS.has("rebels") and Wrath.WHY.has("released") and Data.OPINIONS.last.has("released") and Leaders._lowers("released"), "the keys")
func test_fealty_truce() -> void:
	var s := world_(); s.rep[2] = -50.0; s.parts.wrath.truce[2] = 100.0; s.credits = 0.0; ask_(s, 2); ok(fea_(s).sworn(2) and s.credits == 0.0, "free in the truce, whatever they think: %s" % [said])
	s.parts.wrath.truce[2] = 0.0; pass_(s, 5); ok(fea_(s).sworn(2), "and stays when it is over")
func test_fealty_why_not() -> void:
	var s := world_(D.rank - 1); s.rep = [D.favour, D.favour, 0.0, 0.0]; ask_(s, 0); ok(said[-1].begins_with("A house swears to you once") and fea_(s).oath.is_empty(), "rank: %s" % said[-1])
	s = world_(); s.rep = [D.favour, D.favour, 0.0, 0.0]; s.parts.war.declare(0, "A"); ask_(s, 0); ok(said[-1] == "You are at war with them", "war: %s" % said[-1])
	s.raid = {house = 1}; ask_(s, 1); ok(said[-1] == "Not while their raid is on", "raid: %s" % said[-1]); s.raid = {}
	s.parts.flood.phase = 1; ask_(s, 1); ok(said[-1] == "Not in the flood", "flood: %s" % said[-1]); s.parts.flood.phase = 0
	fea_(s).shun[1] = 119.0; ask_(s, 1); ok(said[-1] == "They broke their oath. Ask again in 2 minutes" and fea_(s).oath.is_empty(), "shunned: %s" % said[-1])
	s = world_(); for h in 3: sworn_(s, h)
	s.rep[3] = D.favour; ask_(s, 3); ok(fea_(s).oath.size() == D.most and said[-1] == "3 houses are sworn to you already", "three at most: %s" % said[-1])
func test_fealty_requests() -> void:
	var s := world_(); s.rep[0] = D.favour; var f := fea_(s)
	for a: Array in [[], [4], [-1], [0.0], ["0"], [0, 1], [null]]: s.request(1, "fealty", a); s.request(1, "release", a); ok(f.oath.is_empty() and s.credits == 1e9, "nonsense: %s" % [a])
	let_(s, 0); ok(said[-1] == "They are not sworn to you", "nothing to release: %s" % said[-1])
	ok(not f.request(s.players[1], "parley", []), "not its own")
func test_fealty_pay() -> void:
	var s := world_(); sworn_(s, 0); var per := Fealty.pays(7, s.cost_mul()); ok(per == maxf(10.0, snappedf(D.share * Parley.unit(7, s.cost_mul()), 10.0)) and per > 0.0, "a share of a first gift: %s" % per)
	var had := s.credits; pass_(s, D.day - 1); ok(s.credits == had, "not early"); pass_(s, 1); ok(s.credits == had + per and said[-1].contains("paid you"), "a day: %s %s" % [s.credits - had, said[-1]])
	var told := said.filter(func(x): return x.contains("paid you")).size(); fea_(s).oath[0].loyalty = D.start; pass_(s, D.day); ok(s.credits == had + 2.0 * per and said.filter(func(x): return x.contains("paid you")).size() == told, "said the first time only")
	var p: Sim.P = s.players[1]; var due: float = fea_(s).oath[0].due; var l := loyalty_(s, 0)
	s.players.clear(); pass_(s, 100); s.players[1] = p; s.raid = {house = 1}; pass_(s, 100); s.raid = {}; s.parts.sabbath.phase = "rest"; s.mods_changed(); pass_(s, 100); s.parts.sabbath.phase = ""
	s.parts.flood.phase = 1; s.mods_changed(); pass_(s, 100); s.parts.flood.phase = 0; s.mods_changed(); fea_(s).still = true; pass_(s, 100)
	ok(fea_(s).oath[0].due == due and loyalty_(s, 0) == l, "time stands: nobody, a raid, the rest, the flood")
func test_fealty_falls() -> void:
	var s := world_(); sworn_(s, 0); pass_(s, 60); ok(absf(loyalty_(s, 0) - (D.start - D.fall)) < 0.001, "what a minute takes: %s" % loyalty_(s, 0))
	for t: String in ["bold", "cautious"]:
		s = world_(); s.parts.leaders.plain = false; var h := -1
		for i in 4: if t in s.parts.leaders.traits(i): h = i
		if h < 0: continue
		sworn_(s, h); pass_(s, 600); ok(absf(loyalty_(s, h) - (D.start - 10.0 * D.fall * s.parts.leaders.nerve(h))) < 0.001 and (loyalty_(s, h) < D.start - 10.0 * D.fall) == (t == "bold"), "%s: %s" % [t, loyalty_(s, h)])
func test_fealty_warns_and_rebels() -> void:
	var s := world_(); sworn_(s, 0); var f := fea_(s); var name: String = Data.HOUSES[0].name; f.oath[0].loyalty = D.warn + D.fall
	pass_(s, 120); ok(said.filter(func(x): return x.contains("tired of its oath")).size() == 1, "warned once: %s" % [said])
	f.rise(0, "filled"); f.fall(0, -D.rise.filled); ok(said.filter(func(x): return x.contains("tired of its oath")).size() == 2, "and again after it was better")
	var had: float = s.rep[3]; f.oath[0].loyalty = D.fall * 0.5; pass_(s, 40); ok(not f.sworn(0) and s.parts.war.soon.has(0) and f.shun[0] > D.shun - 40.0 and "The %s broke its oath" % name in said, "rebels: %s" % [said])
	ok(s.rep[3] == had, "its rival is not glad of it"); s.rep[0] = D.favour; s.parts.war.over(0); ask_(s, 0); ok(said[-1].begins_with("They broke their oath"), "not for two hours: %s" % said[-1])
	pass_(s, D.shun); ok(f.shun[0] == 0.0, "then the time is up")
func test_fealty_rises() -> void:
	var s := world_(); sworn_(s, 1); var f := fea_(s); var W: Wrath = s.parts.wrath; var reset := func() -> void: f.oath[1].loyalty = 30.0
	reset.call(); W.gift(s.players[1], 1); ok(loyalty_(s, 1) == 30.0 + D.rise.gift, "gift: %s" % loyalty_(s, 1))
	reset.call(); W.filled(1); ok(loyalty_(s, 1) == 30.0 + D.rise.filled, "contract: %s" % loyalty_(s, 1))
	reset.call(); s.parts.envoys.owed[1] = 1; ok(s.parts.envoys.spend(1) and loyalty_(s, 1) == 30.0 + D.rise.debt, "debt: %s" % loyalty_(s, 1))
	reset.call(); s.raid = {house = 0, helped = 1, budget = 1.0, lost = 0, band = 0, share = 1.0, state = "fight"}; s.parts.raids.end(true); ok(loyalty_(s, 1) == 30.0 + D.rise.helped, "a raid it helped against: %s" % loyalty_(s, 1))
	reset.call(); s.raid = {house = 0, helped = 1, budget = 1.0, lost = 0, band = 0, share = 1.0, state = "fight"}; s.parts.raids.end(false); ok(loyalty_(s, 1) == 30.0, "not one that was lost")
	f.oath[1].loyalty = D.loyalty; f.rise(1, "gift"); ok(loyalty_(s, 1) == D.loyalty, "never above"); f.rise(2, "gift"); ok(not f.sworn(2), "nothing for a house that is not")
func test_fealty_sides() -> void:
	for a: String in ["attacker", "defender"]:
		var s := world_(); var d: Demands = s.parts.demands; sworn_(s, 1); var f := fea_(s); d.ask_side(0, 1, 1); ok(d.matter.get("kind") == "side", "its field is claimed")
		s.request(1, "demand", [d.ids, a]); ok(loyalty_(s, 1) == D.start + (D.rise.side if a == "defender" else D.against), "%s: %s" % [a, loyalty_(s, 1)])
	var s := world_(); var d: Demands = s.parts.demands; sworn_(s, 1); d.ask_side(0, 1, 1); s.request(1, "demand", [d.ids, "aside"]); ok(loyalty_(s, 1) == D.start, "standing aside changes nothing")
func test_fealty_rival_swears() -> void:
	var s := world_(); sworn_(s, 0); sworn_(s, Wrath.rival(0)); ok(loyalty_(s, 0) == D.start + D.rival and loyalty_(s, 2) == D.start, "the first likes it little: %s %s" % [loyalty_(s, 0), loyalty_(s, 2)])
	s = world_(); sworn_(s, 0); fea_(s).oath[0].loyalty = 10.0; sworn_(s, 2); ok(not fea_(s).sworn(0) and s.parts.war.soon.has(0), "to the point of rebellion")
func test_fealty_peace() -> void:
	var s := world_(); var W: Wrath = s.parts.wrath; s.rep = [-50.0, -50.0, 0.0, 0.0]; var h := 1; ok(W.hostile(h) and not W.at_peace(h), "before")
	W.full_of[h] = 10.0; W.grown[h] = 10.0; sworn_(s, h); ok(W.at_peace(h) and not W.hostile(h) and W.full_of[h] == 0.0 and W.grown[h] == 0.0, "no raids, no parties")
	W.anger(h, 100.0); ok(W.full_of[h] == 0.0, "nothing stirs them"); ok(W.ally_for(0) == h, "they fight for the crew")
	ok(W.angriest() != h, "nor is it the angriest")
	var had: float = s.rep[h]; var at := Data.erg_center(1); var e := s.spawn("harvester", at, ""); W.dug(e); e.wroth = false; e.dug = at; W.brought(e); W.chartered(1); e.home = 0; W.hooked(e)
	ok(s.rep[h] == had and W.full_of[h] == 0.0, "digging, loads, a charter and a wreck on its land cost nothing: %s" % s.rep[h])
	var d: Demands = s.parts.demands; ok(not h in d._askers() and not d.call_now(h), "asks for nothing")
	ok(s.parts.feuds.claims().all(func(q): return q[0] != h), "claims nothing"); ok(not s.parts.parley.offerable().any(func(q): return q[0] == h), "offers nothing")
	s.parts.envoys.request(s.players[1], "envoy", [h, "sow", 0]); ok(s.parts.envoys.out.is_empty() and said[-1] == "They are sworn to you. They claim nothing", "nor set against another: %s" % said[-1])
func test_fealty_goes_home() -> void:
	var s := world_(); var W: Wrath = s.parts.wrath; s.rep[1] = D.favour; W.coming = 1; var d: Demands = s.parts.demands; d._open("talents", 1, 900.0, "", 5)
	s.parts.envoys.rigged = 0.99; s.parts.envoys.request(s.players[1], "envoy", [1, "sow", 0]); s.raid = {house = 1, hush = true, state = "warn"}
	ask_(s, 1); ok(fea_(s).sworn(1) and d.matter.is_empty() and W.coming == -1 and s.raid.is_empty() and s.parts.envoys.out.is_empty(), "all of it ends: %s %s %s" % [d.matter, s.raid, s.parts.envoys.out])
func test_fealty_release() -> void:
	var s := world_(); s.rep[1] = 70.0; sworn_(s, 1); let_(s, 1); ok(not fea_(s).sworn(1) and s.rep[1] == 70.0 + D.release and s.parts.wrath.last[1][0] == "released" and not s.parts.war.at_war(1) and said[-1] == "A released the %s" % Data.HOUSES[1].name, "let go: %s %s" % [s.rep, said[-1]])
	ask_(s, 1); ok(fea_(s).sworn(1), "and may ask again")
func test_fealty_treachery() -> void:
	var s := world_(); sworn_(s, 1); s.parts.wrath.broke(1, "works", Vector2.ZERO); ok(not fea_(s).sworn(1) and s.parts.war.fair(1), "works: treachery, and the oath is over")
	s = world_(); sworn_(s, 1); s.parts.wrath.captain(1); ok(not fea_(s).sworn(1) and s.parts.war.fair(1), "captain")
	s = world_(); sworn_(s, 2); s.rep[2] = -50.0; s.parts.wrath.broke(1, "works", Vector2.ZERO); ok(fea_(s).sworn(2) and not 2 in s.parts.war.members() and not s.parts.war.at_war(2), "a sworn house joins no league: %s" % [s.parts.war.members()])
	s = world_(); sworn_(s, 1); s.request(1, "war", [1]); ok(not fea_(s).sworn(1) and s.parts.war.soon.has(1) and fea_(s).shun[1] == 0.0, "declaring war ends it at once")
func test_fealty_vote_oath() -> void:
	var s := world_(7, 2); s.rep[1] = D.favour; ask_(s, 1); ok(not fea_(s).sworn(1) and s.parts.votes.of("fealty1") != null and s.credits == 1e9, "the crew is asked first"); ask_(s, 1, 2); ok(said[-1] == "The crew is asked that already", "once: %s" % said[-1])
	vote_(s, "fealty1", [1, 2]); ok(fea_(s).sworn(1) and s.credits == 1e9 - price_(s), "yes")
	s = world_(7, 2); s.rep[1] = D.favour; ask_(s, 1); vote_(s, "fealty1", [], [1, 2]); ok(not fea_(s).sworn(1) and s.credits == 1e9 and said[-1] == "The crew says no", "no")
	s = world_(7, 2); s.rep[1] = D.favour; ask_(s, 1); vote_(s, "fealty1", [1], [2]); ok(not fea_(s).sworn(1), "a tie is no")
	s = world_(7, 2); s.rep[1] = D.favour; ask_(s, 1); vote_(s, "fealty1", []); ok(not fea_(s).sworn(1), "silence is nothing")
	s = world_(7, 2); s.rep[1] = D.favour; ask_(s, 1); vote_(s, "fealty1", [1]); ok(fea_(s).sworn(1), "one yes and one silent: yes")
	s = world_(7, 2); s.rep[1] = D.favour; ask_(s, 1); s.parts.war.declare(1, "A"); vote_(s, "fealty1", [1, 2]); ok(not fea_(s).sworn(1) and s.credits == 1e9 and said[-1] == "The %s swears no oath now: You are at war with them" % Data.HOUSES[1].name, "stale: %s" % said[-1])
	s = world_(7, 2); s.rep[1] = D.favour; ask_(s, 1); s.credits = 0.0; vote_(s, "fealty1", [1, 2]); ok(not fea_(s).sworn(1) and s.credits == 0.0, "the money is gone")
func test_fealty_vote_release_and_war() -> void:
	var s := world_(7, 2); sworn_(s, 1); let_(s, 1); ok(fea_(s).sworn(1) and s.parts.votes.of("release1") != null, "asked"); vote_(s, "release1", [1, 2]); ok(not fea_(s).sworn(1), "released")
	s = world_(7, 2); sworn_(s, 1); let_(s, 1); fea_(s).end(1); var had: float = s.rep[1]; vote_(s, "release1", [1, 2]); ok(s.rep[1] == had and said[-1].ends_with("is not sworn to you any more"), "stale: %s" % said[-1])
	s = world_(7, 2); s.request(1, "war", [3]); ok(not s.parts.war.at_war(3) and s.parts.votes.of("war3") != null, "war is voted"); vote_(s, "war3", [], [1, 2]); ok(not s.parts.war.at_war(3), "no")
	s.request(1, "war", [3]); vote_(s, "war3", [1], [2]); ok(not s.parts.war.at_war(3), "tie")
	s.request(1, "war", [3]); vote_(s, "war3", [1, 2]); ok(s.parts.war.at_war(3), "yes")
	s = world_(7, 2); s.request(1, "war", [3]); s.parts.war.declare(3, "B"); vote_(s, "war3", [1, 2]); ok(said[-1].ends_with("is declared already"), "stale: %s" % said[-1])
	s = world_(); s.request(1, "war", [3]); ok(s.parts.war.soon.has(3), "alone at once")
func test_fealty_console() -> void:
	var s := world_(); var d: Dev = s.parts.dev; var run_ := func(c: String, a: Array) -> void: s.request(1, "dev", [c, a, {}])
	run_.call("sv_cheats", ["1"]); ok(d.cheats(), "cheats on"); var h := Cvars.slug(Data.HOUSES[1].name)
	run_.call("loyalty", [h, 50]); ok(not fea_(s).sworn(1), "nobody sworn")
	run_.call("fealty", [h]); ok(fea_(s).sworn(1), "sworn to you: %s" % [said])
	run_.call("loyalty", [h, 12]); ok(loyalty_(s, 1) == 12.0, "set: %s" % loyalty_(s, 1))
	run_.call("loyalty", [h, 0]); ok(not fea_(s).sworn(1) and s.parts.war.at_war(1), "at 0 it rebels")
func test_fealty_saved() -> void:
	var s := world_(); sworn_(s, 1); var f := fea_(s); f.oath[1].loyalty = 41.5; f.shun[2] = 300.0
	var b := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var g: Fealty = b.parts.fealty; ok(g.oath.keys() == [1] and g.oath[1].loyalty == 41.5 and g.shun == [0.0, 0.0, 300.0, 0.0] and g.oath[1].due == D.day, "saved: %s %s" % [g.oath, g.shun])
	ok(g.state() == {oath = {1: 42}, shun = [0, 0, 300, 0]}, "told: %s" % [g.state()])
	for bad: Dictionary in [{}, {oath = 5, shun = "x"}, {oath = [1], shun = [1]}, {oath = {4: {}, -1: {loyalty = 5.0}, "1": {loyalty = 5.0}, 1: 5, 2: {}, 3: {loyalty = "x"}}, shun = [INF, NAN, -5.0, "a"]}, {oath = {0: {loyalty = -1.0}, 1: {loyalty = NAN}, 2: {loyalty = 0.0}}}]:
		g.take(bad); ok(g.oath.is_empty() and g.shun.all(func(x): return x >= 0.0 and is_finite(x)), "nonsense: %s %s" % [bad, g.oath])
	g.take({oath = {0: {loyalty = 1e9, due = 1e9, warned = 3, told = "x"}, 1: {loyalty = 5.0}, 2: {loyalty = 5.0}, 3: {loyalty = 5.0}}}); ok(g.oath.size() == D.most and g.oath[0] == {loyalty = D.loyalty, due = D.day, warned = false, told = false}, "clamped, three at most: %s" % [g.oath])
	g.take({oath = {1: {loyalty = 5.0}}}); b.parts.war.declare(1, "A"); g.oath[1] = {loyalty = 5.0, due = 5.0, warned = false, told = false}; g.second(); ok(g.oath.is_empty(), "never sworn to you and at war")
	var old := s.to_save(); old.parts.erase("fealty"); ok(Sim.from_save(bytes_to_var(var_to_bytes(old))).parts.fealty.oath.is_empty(), "a world from before")
