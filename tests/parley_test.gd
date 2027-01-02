extends SceneTree
## godot --headless --path . -s tests/parley_test.gd: bargains with the great houses, see the part `parley`. tests/run.sh runs it with the unit tests.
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
const D := Data.PARLEY
var said: Array = []
func run(s: Sim, sec: float) -> void: for i in int(round(sec / Data.TICK)): s.tick()
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
## A crew with a trade mast and much money at rank 8, and nothing that comes by itself. The houses are Neutral.
func world_(crew := 1) -> Sim:
	var s := Sim.new(5); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 100000
	s.credits = 1e9; s.level = 8; s.raids_won = 1; s.parts.wrath.parties = 1; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.feuds.still = true
	said = []; var heard := said; s.emit = func(m, d, to = 0): heard.append([m, d, to])
	for i in crew: s.join(i + 1, char(65 + i)).pos = s.terrain.at(Vector2(i * 2, 24))
	said.clear(); return s
func pl_(s: Sim) -> Parley: return s.parts.parley
func toasts_() -> Array: return said.filter(func(q): return q[0] == "toast").map(func(q): return q[1][0])
func told_() -> Array: return said.filter(func(q): return q[0] == "parley").map(func(q): return q[1])
## The terms with these pacts that the house just agrees to.
func fair_(s: Sim, house: int, ids: Array, foe := -1) -> Dictionary:
	var t := Parley.nothing(); t.pacts = ids; t.foe = foe; return Parley.balanced(pl_(s).sight(house), t)
func strike_(s: Sim, house: int, ids: Array, foe := -1, peer := 1) -> void: s.request(peer, "parley", [house, fair_(s, house, ids, foe)])
func ask_(s: Sim, t: Dictionary, house := 1) -> void: s.request(1, "parley", [house, Parley.nothing().merged(t, true)])
func pass_(s: Sim, sec: float) -> void: for i in int(sec): pl_(s).second()

# ---------------------------------------------------------------- the sum
func test_parley_sum() -> void:
	var c := Parley.see(1, 8, 1.0, [0.0, -40.0, 0.0, 0.0], 0.0, 1.0, 0.0, [], 0.0); var u := c.unit as float; var t := Parley.nothing()
	ok(Parley.refuses(c, t) == "Ask for something in return" and not Parley.agrees(c, t), "nothing on the table is no proposal")
	t.pacts = ["peace"]; ok(Parley.weigh(c, t) == [["peace", -14.0], ["mood", -8.0]], "%s" % [Parley.weigh(c, t)]); ok(not Parley.agrees(c, t), "not for nothing")
	var b := Parley.balanced(c, t); ok(Parley.agrees(c, b) and absf(b.give - u * 2.2) <= 10.0 and t.give == 0.0, "balanced: %s of %s" % [b.give, u]); b.give -= 20.0; ok(not Parley.agrees(c, b), "not less")
	t.give = u; t.take = u; t.item = "glass"; t.n = 100000; var rows := Parley.weigh(c, t); ok(rows[0] == ["give", D.gift] and rows[1][0] == "goods" and is_equal_approx(rows[1][1], 100000 * float(Data.ITEMS.glass.value) * D.wants / u * D.gift) and rows[2] == ["take", -D.take], "%s" % [rows])
	c = Parley.see(1, 8, 1.0, [0.0, 0.0, 0.0, 30.0], 99.0, 1.0, 5.0, [], 0.0); rows = Parley.weigh(c, Parley.nothing().merged({pacts = ["trade"]}, true)); ok(rows == [["trade", 4.0], ["fear", D.fear.most], ["rival", D.rival], ["oath", D.oath]], "%s" % [rows])
	c.rep = [0.0, 30.0, 0.0, 0.0]; ok(not Parley.weigh(c, t).any(func(q): return q[0] == "fear"), "a friend is not afraid")
	ok(Parley.refuses(Parley.see(1, 1, 1.0, [0.0, 0.0, 0.0, 0.0], 0.0, 1.0, 0.0, [], 0.0), b).begins_with("They listen once"), "not before the rank")
	c = Parley.see(1, 8, 1.0, [0.0, 0.0, 0.0, 0.0], 0.0, 1.0, 0.0, [[1, "peace", 3000.0, -1]], 0.0); ok(Parley.why_not(c, "peace") != "" and Parley.why_not(c, "aid") == "They must be a friend first" and Parley.why_not(c, "hold") == "Choose a house" and Parley.why_not(c, "hold", 3) == "", "what can be had")
	c.pacts = [[1, "peace", 800.0, -1], [1, "hold", 800.0, 3]]; ok(Parley.why_not(c, "peace") == "" and Parley.why_not(c, "hold", 3) == "", "renewed near its end"); c.pacts = [[0, "hold", 800.0, 3]]; ok(Parley.why_not(c, "hold", 3) != "", "another holds them already")
	ok(Parley.most(c) == floorf(D.purse * c.unit) and Parley.refuses(c, Parley.nothing().merged({take = Parley.most(c) + 1.0}, true)).begins_with("They can spare"), "no more than the purse")
func test_parley_read() -> void:
	for bad: Variant in [null, 5, "x", [], {give = -1.0}, {give = INF}, {take = NAN}, {take = "5"}, {give = 1e20}, {pacts = "peace"}]: ok(Parley.read(bad).is_empty(), "no terms: %s" % [bad])
	var t := Parley.read({give = 5.7, item = "none", n = 3, pacts = ["peace", "peace", "war", 4], foe = 2, odd = 1}); ok(t == {give = 5.0, item = "", n = 0, take = 0.0, pacts = ["peace"], foe = -1, debt = false}, "%s" % t)
	for bad: Variant in [[7, 2], ["glass", -2], ["glass", 1.5], ["glass", 1 << 40]]: ok(Parley.read({item = bad[0], n = bad[1]}).item == "", "goods: %s" % [bad])
	ok(Parley.read({pacts = ["hold"], foe = 9}).foe == -1 and Parley.read({pacts = ["hold"], foe = 2}).foe == 2, "whom to hold back")

# ---------------------------------------------------------------- the pacts in the world
func test_parley_peace() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var at := Vector2(300, 0); s.players[1].pos = s.terrain.at(at); s.rep[1] = -40.0; s.raid_t = 100.0
	w._ask[1] = {what = "charter", at = at}; w.grown[1] = 100.0; w.second(); var gathering := w.bands.keys(); ok(gathering.size() == 1 and w.bands[gathering[0]].state == "gather", "a party gathers")
	var out: int = w.muster("party", 1, at + Vector2(50, 0), 3.0); w.bands[out].state = "go"; var e := s.spawn("harvester", at + Vector2(50, 2), ""); w._cast(out, w.bands[out], e); ok(e.chain == out, "a harvester in their chains")
	w.coming = 1; s.raid_t = 30.0; w.full_of[1] = 500.0; var had := s.credits; said.clear(); strike_(s, 1, ["peace"])
	ok(pl_(s).holds(1, "peace") and s.credits < had, "struck and paid: %s" % [toasts_()]); ok(w.at_peace(1) and not w.hostile(1), "at peace, though they do not like you")
	ok(not w.bands.has(gathering[0]) and w.bands[out].state == "leave" and e.chain == 0, "who is out goes home"); ok(w.coming == -1 and w.full_of[1] == 0.0 and w.grown[1] == 0.0, "the raid is called off")
	var rep: float = s.rep[1]; w.anger(1, 500.0); ok(w.full_of[1] == 0.0 and rep == -40.0 + D.kind, "nothing stirs them, and they like you a little better: %s" % rep)
	ok(told_() == [[1, "yes", ["peace"], "A"]] and toasts_().any(func(x): return "Peace" in x), "all hear of it")
	ok(w.angriest() != 1, "nor do they send the great raid")
	pass_(s, 3600.0); ok(not pl_(s).holds(1, "peace") and w.hostile(1) and toasts_().any(func(x): return "run out" in x), "an hour, then it is over")
	s = world_(); w = s.parts.wrath; s.level = 3; s.rep[1] = -40.0; w.coming = 1; w.lesson = true; s.raid_t = 100.0; strike_(s, 1, ["peace"]); ok(w.coming >= 0 and w.coming != 1 and w.lesson, "the first raid comes from another: %d" % w.coming)
	s = world_(); s.rep[1] = -40.0; s.start_raid(2); s.raid.house = 1; s.raid.hush = true; s.raid.state = "warn"; strike_(s, 1, ["peace"]); ok(s.raid.is_empty() and pl_(s).holds(1, "peace"), "an ambush nobody knows of is called off")
func test_parley_passage() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var at := Data.erg_center(1); var e := s.spawn("harvester", at, ""); e.dug = at
	strike_(s, 1, ["passage"]); var rep: float = s.rep[1]; w.dug(e); ok(s.rep[1] == rep and w.full_of[1] == 0.0 and e.wroth, "digging costs nothing")
	w.brought(e); w.brought(e); ok(s.rep[1] == rep and w.full_of[1] == 0.0, "nor the autopilot"); e.home = 0; w.hooked(e); ok(s.rep[1] == rep and w.full_of[1] == 0.0 and w.towed == [0], "nor a wreck")
	pass_(s, 3600.0); w.dug(e); ok(s.rep[1] < rep and w.full_of[1] > 0.0, "as before once it is over")
func test_parley_trade() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; ok(w.pays(2) == 1.0, "as usual"); strike_(s, 2, ["trade"]); ok(is_equal_approx(w.pays(2), D.pays) and pl_(s).traders() == [2], "they pay more")
	var made := {}; for k in Data.ITEMS: made[k] = 1000
	s.fac.load_made(made); var drawn := [0, 0, 0, 0]
	for i in 500: s.contracts.clear(); s.contract_t = 0.0; s._contracts_second(); drawn[s.contracts[0].house] += 1
	ok(drawn[2] > 150 and drawn[2] < 250 and [0, 1, 3].all(func(h): return drawn[h] > 60), "twice as often: %s" % [drawn])
func test_parley_aid() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; s.rep[2] = 30.0; ok(w.ally_for(0) == -1, "a friend does not send anybody"); strike_(s, 2, ["aid"]); ok(w.ally_for(0) == 2 and w.ally_for(2) == -1, "with the pact they do")
	s.start_raid(0); s.raid.t = 0.5; for i in int((Data.RAIDS.ally + 3.0) / Data.TICK): s.players[1].hp = 100.0; s.tick()
	ok(s.raid.get("helped", -1) == 2 and s.ents.values().any(func(e): return e.kind == "guard" and e.house == 2), "their fighters come: %s" % s.raid)
func test_parley_hold() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; s.rep = [-40.0, 0.0, 0.0, 0.0]; w.coming = 0; s.raid_t = 30.0; w.full_of[0] = 50.0
	strike_(s, 1, ["hold"], 0); ok(pl_(s).pacts == [[1, "hold", D.pacts.hold.last, 0]], "%s" % [pl_(s).pacts]); ok(w.at_peace(0) and not w.hostile(0) and w.coming == -1, "that house sends nobody")
	ok(s.rep[0] == -40.0 + D.foe and w.last[0][0] == "held" and w.full_of[0] == 50.0, "and takes it ill: %s" % [s.rep]); var had := s.credits; strike_(s, 1, ["hold"], 0); ok(s.credits == had, "not twice at once")
	pass_(s, D.pacts.hold.last * 0.8); strike_(s, 1, ["hold"], 0); ok(pl_(s).pacts == [[1, "hold", D.pacts.hold.last, 0]], "renewed near its end: %s" % [pl_(s).pacts])
func test_parley_purse() -> void:
	var s := world_(); var P := pl_(s); s.rep[1] = 100.0; var had := s.credits; ask_(s, {take = 1000.0}); ok(s.credits == had, "a friend hands out nothing for nothing")
	s.rep[1] = 0.0; s.parts.wrath.held[1] = 4; var c := P.sight(1); var all := Parley.most(c)
	ask_(s, {take = all + 10.0}); ok(s.credits == had, "no more than they have"); ask_(s, {take = floorf(c.unit)})
	ok(s.credits == had + floorf(c.unit) and absf(P.purse[1] - (1.0 - floorf(c.unit) / (D.purse * c.unit))) < 0.001 and s.rep[1] == D.beg, "paid out, and they take it ill: %s %s" % [P.purse, s.rep[1]])
	ask_(s, {take = floorf(c.unit)}); ok(s.credits == had + floorf(c.unit), "the purse is nearly empty"); var left_: float = P.purse[1]; pass_(s, D.refill * 0.5); ok(absf(P.purse[1] - minf(1.0, left_ + 0.5)) < 0.01, "it fills"); pass_(s, D.refill); ok(P.purse[1] == 1.0, "and no further")
	s.rep[1] = 30.0; ask_(s, {take = floorf(c.unit * 0.1), pacts = ["trade"]}); ok(s.rep[1] == 30.0 + D.kind, "a pact raises their favour: %s" % s.rep[1]); strike_(s, 1, ["passage"]); ok(s.rep[1] == 30.0 + D.kind and P.holds(1, "passage"), "once in half an hour")
func test_parley_word() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var P := pl_(s); var W: War = s.parts.war; strike_(s, 1, ["passage"]); strike_(s, 1, ["trade"]); s.rep[1] = 0.0; said.clear(); w.broke(1, "works", Vector2.ZERO)
	ok(P.pacts.is_empty() and s.rep[1] == Data.WAR.treachery + D.broken and P.oath == D.shame, "works: %s %s" % [P.pacts, s.rep[1]]); ok(told_() == [[1, "broken", ["passage", "trade"], ""]] and toasts_().any(func(x): return "broke your word" in x), "%s" % [told_()])
	ok(Parley.weigh(P.sight(2), fair_(s, 2, ["trade"])).any(func(q): return q[0] == "oath"), "every house holds it against you"); w.broke(1, "works", Vector2.ZERO); ok(s.rep[1] == Data.BONDS.works + Data.WAR.treachery + D.broken, "only once")
	pass_(s, D.shame); ok(P.oath == 0.0, "forgotten in the end")
	for h in [2, 3]: W.take({}); s.rep = [0.0, 0.0, 0.0, 0.0]; strike_(s, h, ["passage"]); s.rep[h] = 0.0; (w.captain.bind(h) if h == 3 else w.stronghold.bind(h, Vector2.ZERO)).call(); ok(not P.holds(h, "passage") and s.rep[h] == Data.WAR.treachery + D.broken and P.oath == D.shame, "a fortress and a captain: %s" % s.rep[h]); P.oath = 0.0
	# a declared war ends the pacts, and no word is broken
	W.take({}); s.rep = [0.0, 0.0, 0.0, 0.0]; strike_(s, 1, ["trade"]); P.oath = 0.0; s.request(1, "war", [1]); ok(P.pacts.is_empty() and P.oath == 0.0 and s.rep[1] == Data.WAR.declared, "declared: %s %s" % [P.pacts, s.rep[1]])
func test_parley_quit() -> void:
	var s := world_(); strike_(s, 1, ["passage"]); strike_(s, 1, ["trade"]); var rep: float = s.rep[1]; var had := s.credits; said.clear()
	for bad: Array in [[1, "peace"], [1, 5], [2, "trade"], [1]]: s.request(1, "parley_quit", bad)
	ok(said.filter(func(q): return q[0] == "parley").is_empty() and s.rep[1] == rep, "nothing to end"); s.request(1, "parley_quit", [1, "passage"])
	ok(not pl_(s).holds(1, "passage") and pl_(s).holds(1, "trade") and s.rep[1] == rep + D.quit and s.credits == had and pl_(s).oath == 0.0 and told_() == [[1, "quit", ["passage"], "A"]], "ended: %s %s" % [pl_(s).pacts, s.rep[1]])

# ---------------------------------------------------------------- what is refused
func test_parley_short() -> void:
	var s := world_(); var P := pl_(s); var t := fair_(s, 1, ["passage"]); s.credits = t.give - 500.0; s.request(1, "parley", [1, t]); ok(P.pacts.is_empty() and s.credits == t.give - 500.0 and toasts_() == ["You need 500 talents more"], "%s" % [toasts_()])
	said.clear(); s.credits = 0.0; s.storage.glass = 10; ask_(s, {item = "glass", n = 100000, pacts = ["passage"]}); ok(P.pacts.is_empty() and s.storage.glass == 10 and toasts_() == ["You need 99990 %s more" % Data.ITEMS.glass.name.to_lower()], "%s" % [toasts_()])
	said.clear(); s.storage.plate = 100000; ask_(s, {item = "plate", n = 100000, pacts = ["passage"]}); ok(P.pacts.is_empty() and s.storage.plate == 100000 and "no use" in toasts_()[0], "only what they want: %s" % [toasts_()])
	s.storage.glass = 100000; ask_(s, {item = "glass", n = 100000, pacts = ["passage"]}); ok(P.holds(1, "passage") and s.storage.glass == 0, "goods are taken")
	said.clear(); s.credits = 1e9; ask_(s, {pacts = ["trade"]}, 0); ask_(s, {pacts = ["passage"]}, 2); ok(P.holds(0, "trade") and not P.holds(2, "passage") and told_().back() == [2, "no", ["passage"], "A"] and s.credits == 1e9, "they want trade, and no passage for nothing: %s" % [told_()])
	s.level = 1; strike_(s, 3, ["passage"]); ok(not P.holds(3, "passage"), "not before the rank"); s.level = 8
	s.start_raid(3); said.clear(); strike_(s, 3, ["passage"]); ok(not P.holds(3, "passage") and "Not while their raid is on" in toasts_(), "not while their raid is on: %s" % [toasts_()]); strike_(s, 2, ["passage"]); ok(P.holds(2, "passage"), "others listen")
	s = world_(); for b: Factory.B in s.fac.of("hub").duplicate(): s.fac.remove(b)
	said.clear(); strike_(s, 1, ["passage"]); ok(pl_(s).pacts.is_empty() and toasts_() == ["Raise a trade mast first"], "%s" % [toasts_()])
func test_parley_garbage() -> void:
	var s := world_(); var had := s.credits; said.clear()
	for act: String in ["parley", "parley_answer", "parley_quit"]:
		for a: Array in [[], [1], ["1", {}], [4, {}], [-1, {}], [1, null], [1, 7], [1, "x"], [1.0, true], [1, {pacts = 5}], [1, {give = -5.0, pacts = ["trade"]}], [1, {take = -1e9, pacts = ["trade"]}], [1, {}, 3], [1, [1, 2]]]: s.request(1, act, a)
	ok(pl_(s).pacts.is_empty() and s.credits == had and s.rep == [0.0, 0.0, 0.0, 0.0], "nothing came of it: %s" % [pl_(s).pacts])
	for bad: Dictionary in [{}, {pacts = 5, offers = [], purse = "x", calm = 3, oath = "a", wait = INF}, {pacts = [5, [1], [9, "peace", 5.0, -1], [1, "war", 5.0, -1], [1, "peace", -5.0, -1], [1, "peace", "x", -1], [1, "hold", 5.0, 1], [1, "hold", 5.0, -1], [1, "peace", 5.0, "x"]], offers = {9: [], 1: 5, 2: [{}, 5.0], 3: [{pacts = []}, 5.0], 0: [{pacts = ["trade"], item = "plate", n = 1}, -1.0]}, purse = [1]}]:
		pl_(s).take(bad); ok(pl_(s).pacts.is_empty() and pl_(s).offers.is_empty() and pl_(s).purse == [1.0, 1.0, 1.0, 1.0] and pl_(s).oath == 0.0 and pl_(s).wait == 0.0, "%s -> %s %s" % [bad, pl_(s).pacts, pl_(s).offers])
	pl_(s).take({pacts = [[1, "peace", 1e9, 3], [1, "peace", 50.0, -1]], purse = [-2.0, 7.0, 0.5, NAN], oath = 1e9}); ok(pl_(s).pacts == [[1, "peace", D.pacts.peace.last, -1]] and pl_(s).purse == [0.0, 1.0, 0.5, 1.0] and pl_(s).oath == D.shame, "what is too much is cut")

# ---------------------------------------------------------------- they come to you
func test_parley_offers() -> void:
	var s := world_(); var P := pl_(s); s.rep = [-40.0, 0.0, 30.0, -80.0]; var l := P.offerable()
	ok(l.all(func(q): return q[1] in (["peace"] if q[0] in [0, 3] else ["trade", "passage"] if q[0] == 1 else ["aid", "hold"])) and range(4).all(func(house): return l.any(func(q): return q[0] == house)), "each offers what fits: %s" % [l])
	var waited := 0; while P.offers.is_empty() and waited < 2000: P.second(); waited += 1
	ok(waited >= int(D.offers.x) and waited <= int(D.offers.y) + 1, "every so often: %d s" % waited); var h: int = P.offers.keys()[0]; var t: Dictionary = P.offers[h].terms; ok(told_() == [[h, "offer", t.pacts, ""]] and toasts_().any(func(x): return "offer" in x), "%s" % [told_()])
	var full := Parley.balanced(P.sight(h), t.merged({item = "", n = 0, give = 0.0}, true)); ok(t.item != "" or t.give <= full.give and t.give >= full.give * (1.0 - D.cheap) - 10.0, "a little cheaper: %s of %s" % [t.give, full.give])
	s.request(1, "parley_answer", [h, "yes"]); ok(P.offers.has(h), "a yes is a yes, and no word"); var had := s.credits; s.request(1, "parley_answer", [h, true]); ok(not P.offers.has(h) and P.holds(h, t.pacts[0]) and s.credits == had - t.give, "accepted: %s" % [toasts_()])
	said.clear(); s.request(1, "parley_answer", [h, true]); ok(toasts_() == ["That offer is gone"], "%s" % [toasts_()])
	P.offer_now(); h = P.offers.keys()[0]; had = s.credits; var ids: Array = P.offers[h].terms.pacts; s.request(1, "parley_answer", [h, false]); ok(P.offers.is_empty() and s.credits == had and not P.holds(h, ids[0]) and told_().back() == [h, "no", ids, "A"], "refused")
	P.offer_now(); h = P.offers.keys()[0]; pass_(s, D.stands); ok(P.offers.is_empty(), "it does not stand for ever")
	P.pacts = []; P.offers = {1: {terms = Parley.nothing().merged({give = 1000.0, pacts = ["passage"]}, true), left = 600.0}}; s.rep[1] = 0.0; s.credits = 10.0; s.request(1, "parley_answer", [1, true]); ok(P.offers.has(1) and P.pacts.is_empty() and s.credits == 10.0, "too poor, it stands"); s.credits = 1000.0; s.request(1, "parley_answer", [1, true]); ok(P.holds(1, "passage") and s.credits == 0.0, "taken without the sum")
	P.offers = {2: {terms = Parley.nothing().merged({pacts = ["aid"]}, true), left = 600.0}}; s.rep[2] = 0.0; s.request(1, "parley_answer", [2, true]); ok(not P.holds(2, "aid") and P.offers.is_empty(), "what can no longer be had is gone")
	s = world_(); P = pl_(s); s.rep = [-40.0, -40.0, -40.0, -40.0]; var made := {}; for k in Data.ITEMS: made[k] = 1000
	s.fac.load_made(made); var goods := 0; for i in 300: P.offers = {}; P.offer_now(); var o: Dictionary = P.offers.values()[0].terms; if o.item != "": goods += 1; ok(o.item in Data.HOUSES[P.offers.keys()[0]].wants and o.give == 0.0 and o.n > 0, "goods they want: %s" % o)
	ok(goods > 60 and goods < 150, "a third in goods: %d" % goods)
	s = world_(0); P = pl_(s); pass_(s, 3000.0); ok(P.offers.is_empty(), "not to an empty garden"); s = world_(); s.level = 1; pass_(s, 3000.0); ok(pl_(s).offers.is_empty(), "nor before the rank")

# ---------------------------------------------------------------- told and kept
func test_parley_saved() -> void:
	var s := world_(); var P := pl_(s); s.level = 1; ok(P.state().is_empty(), "nothing told before the rank"); s.level = 8; ok(P.state() == {purse = [100, 100, 100, 100]} and P.keep().is_empty(), "%s %s" % [P.state(), P.keep()])
	strike_(s, 1, ["trade"]); s.request(1, "parley", [2, Parley.balanced(P.sight(2), Parley.nothing().merged({take = floorf(P.sight(2).unit), pacts = ["passage"]}, true))]); P.offers = {3: {terms = fair_(s, 3, ["passage"]), left = 90.0}}; P.oath = 61.0; s.parts.wrath.held[0] = 1; pass_(s, 1.0); var d := P.state()
	ok(d.fear == [D.fear.fort, 0.0, 0.0, 0.0] and d.pacts[0] == [1, "trade", 5400, -1] and d.offers[3][1] == 120 and d.oath == 60 and d.purse[2] < 100 and not d.has("down") and Wire.sane(d), "%s" % d)
	s.parts.keep._fill(); s.parts.keep.list[3].fallen = true; ok(P.state().down == [3] and P.fear(3) == D.fear.captain, "a captain who is down")
	var a := again_(s); var Q := pl_(a); ok(Q.pacts == P.pacts and Q.purse == P.purse and Q.calm == P.calm and Q.oath == P.oath and Q.offers == P.offers and Q.wait == P.wait, "there again: %s %s" % [Q.pacts, Q.offers]); ok(not a.parts.wrath.hostile(1) and a.parts.wrath.pays(1) > 1.0, "and holds")
	var old := s.to_save(); old.parts.erase("parley"); var b := Sim.from_save(bytes_to_var(var_to_bytes(old))); ok(pl_(b).pacts.is_empty() and pl_(b).purse == [1.0, 1.0, 1.0, 1.0] and pl_(b).offers.is_empty(), "a world from before")
	b.parts.erase("parley"); b.parts.wrath.broke(1, "works", Vector2.ZERO); ok(b.parts.wrath.at_peace(1) == false, "and without the part the houses go on")
func test_parley_at_once() -> void:
	var s := world_(2); var t := fair_(s, 1, ["passage"]); var had := s.credits; s.request(1, "parley", [1, t]); s.request(2, "parley", [1, t]); ok(s.credits == had - t.give and pl_(s).pacts.size() == 1, "paid once: %s" % [toasts_()])

## The leader is told which pact it is: some of them mean to break it, which only `Leaders` knows.
func test_parley_told_to_the_leader() -> void:
	var s := world_(); var l: Leaders = s.parts.leaders; l.plain = false; var tries := 0
	while l.doomed[1].is_empty() and tries < 200: tries += 1; pl_(s).pacts = []; strike_(s, 1, ["peace"])
	ok(pl_(s).holds(1, "peace") and l.doomed[1].keys() == ["peace"], "%d tries: %s" % [tries, l.doomed[1]])
