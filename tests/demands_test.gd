extends SceneTree
## godot --headless --path . -s tests/demands_test.gd: what the houses ask of the crew, see the part `demands`. tests/run.sh runs it with the unit tests.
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

const D := Data.DEMANDS
var said: Array = []; var sent: Array = []
## A world with one of the crew in it, where nobody's temper changes a number. rank: theirs. met: the greeting is over.
func world_(rank := 2, met := true) -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.join(1, "A"); s.level = rank; s.storage = {}; s.credits = 0.0; dem_(s).greeted = met; said = []; sent = []
	var heard := said; var got := sent; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0]) elif m == "demand": got.append(d)
	return s
func dem_(s: Sim) -> Demands: return s.parts.demands
func pass_(s: Sim, sec: float) -> void: for i in int(sec): dem_(s).second()
func ask_(s: Sim, answer: String, id := -1) -> void: dem_(s).request(s.players[1], "demand", [dem_(s).ids if id < 0 else id, answer])
## A matter of that house, of talents or of so many of a good.
func open_(s: Sim, h: int, item := "", many := 100) -> void: dem_(s)._open("talents" if item == "" else "goods", h, D.time, item, many)
func count_(what: String) -> int: return said.count(what)

func test_demands_greeting() -> void:
	var s := world_(0, false); var d := dem_(s); pass_(s, 100); ok(d.matter.is_empty() and d.greet == 0.0, "not before rank 1")
	s.level = 1; pass_(s, D.greet - 1); ok(d.matter.is_empty(), "not yet"); pass_(s, 1); ok(d.matter.kind == "greeting" and d.matter.house == 0 and d.matter.left == D.answer and d.greeted, "the greeting: %s" % [d.matter])
	ok(sent == [[0, "came", ""]] and not s.fac.trading(), "told, and no mast: %s" % [sent])
	ok(d.state() == {id = 1, kind = "greeting", house = 0, left = 600}, "state: %s" % [d.state()])
	pass_(s, 1); ok(d.state().left == 600, "in whole minutes, rounded up"); pass_(s, 59); ok(d.state().left == 540, "a minute less: %s" % [d.state()])
	s.level = 5; ask_(s, "give"); ask_(s, "nonsense"); ok(d.matter.kind == "greeting" and s.rep[0] == 0.0, "not its answers")
	ask_(s, "plain"); ok(d.matter.is_empty() and s.rep[0] == D.plain and d.state().is_empty() and sent[-1] == [0, "answer", "A"], "plain: %s %s" % [s.rep, sent])
	s.level = 1; pass_(s, 1000); ok(d.matter.is_empty() and d.wait == 0.0, "once, and no demand before rank 2")
func test_demands_greeting_answers() -> void:
	for q in [["honour", D.honour, D.rival.honour], ["plain", D.plain, 0.0], ["defy", D.defy, D.rival.defy]]:
		var sim_ := world_(1, false); pass_(sim_, D.greet); ask_(sim_, q[0]); ok(sim_.rep[0] == q[1] and sim_.rep[Wrath.rival(0)] == q[2] and sim_.rep[1] == 0.0 and sim_.rep[3] == 0.0, "%s: %s" % [q[0], sim_.rep])
	var s := world_(1, false); pass_(s, D.greet + D.answer - 1); ok(not dem_(s).matter.is_empty(), "still open"); said.clear(); pass_(s, 1)
	ok(dem_(s).matter.is_empty() and s.rep[0] == D.silence and sent[-1] == [0, "silence", ""], "silence: %s %s" % [s.rep, sent])
	ok(said == ["The %s takes your silence as an insult" % Data.HOUSES[0].name], "one plain toast: %s" % [said])
func test_demands_from_before() -> void:
	var s := world_(4, false); pass_(s, 100); ok(dem_(s).greeted and dem_(s).ids == 0, "counted as done")
	s = world_(3, false); pass_(s, D.greet); ok(dem_(s).matter.get("kind") == "greeting", "at rank 3 he still comes")
func test_demands_when() -> void:
	var s := world_(1); var d := dem_(s); pass_(s, 5000); ok(d.matter.is_empty() and d.wait == 0.0, "nothing before rank 2")
	s.level = D.level; pass_(s, D.first.x - 1); ok(d.matter.is_empty(), "not early"); var t := 0; while d.matter.is_empty() and t < D.first.y: pass_(s, 1); t += 1
	ok(not d.matter.is_empty() and d.matter.left == D.time, "the first: after %d" % t)
	var first := d.ids; pass_(s, 10); ok(d.ids == first and not d.call_now(), "one at a time"); ask_(s, "refuse")
	ok(d.matter.is_empty() and d.wait >= D.every.x and d.wait <= D.every.y, "the next is drawn: %s" % d.wait); pass_(s, d.wait - 1); ok(d.matter.is_empty(), "not early"); pass_(s, 2); ok(d.ids == first + 1, "and comes")
	var q := world_(); pass_(q, 1); var r := world_(); pass_(r, 1); ok(dem_(q).wait == dem_(r).wait, "the same dice in the same world")
func test_demands_dice() -> void:
	var s := world_(); var before := s.rng.state; dem_(s).call_now(); pass_(s, D.time + D.every.y + 5); ok(s.rng.state == before, "never those of the world")
func test_demands_kinds() -> void:
	var s := world_(); var d := dem_(s); var half: float = D.share * Parley.unit(s.level, s.cost_mul())
	d.call_now(1); ok(d.matter.kind == "talents" and d.matter.n == int(maxf(10, snappedf(half, 10.0))) and d.matter.item == "", "talents where no goods fit: %s" % [d.matter])
	var made := {}; for i in Data.HOUSES[1].wants: made[i] = D.made
	s.fac.load_made(made)
	d.matter = {}; d.call_now(1); ok(d.matter.kind == "talents", "not more than %d made" % D.made)
	made.glass = D.made + 1; s.fac.load_made(made); var kinds := {}
	for i in 40: s.time = i * 7.0; d.matter = {}; d.call_now(1); kinds[d.matter.kind] = d.matter
	ok(kinds.size() == 2 and kinds.goods.item == "glass" and kinds.goods.n == maxi(1, roundi(half / Data.ITEMS.glass.value)), "both come: %s" % [kinds])
	ok(d.state().has("n"), "told how many")
func test_demands_who() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var d := dem_(s)
	w.truce[0] = 100.0; w.coming = 1; s.parts.parley.pacts.append([2, "peace", 100.0, -1]); ok(d._askers() == [3], "truce, a raid coming and a peace pact: %s" % [d._askers()])
	s.raid = {house = 3}; ok(d._askers().is_empty() and not d.call_now(), "and a raid on"); s.raid = {}
	s.parts.parley.pacts.append([3, "peace", 100.0, -1]); d.wait = 1.0; pass_(s, 1); ok(d.matter.is_empty() and d.wait == D.retry, "nobody: later")
	s = world_(); d = dem_(s); s.rep = [0.0, 40.0, -40.0, -40.0]; var got := [0, 0, 0, 0]
	for i in 600: s.time = i * 3.0; d.matter = {}; d.call_now(); got[d.matter.house] += 1
	ok(got.min() > 50 and got[0] > got[1] * 1.5 and got[0] > got[2] * 1.5, "a neutral one rather: %s" % [got])
func test_demands_answers() -> void:
	var s := world_(); var d := dem_(s); open_(s, 1); ask_(s, "give"); ok(not d.matter.is_empty() and said[-1] == "You need 100 talents more" and s.rep[1] == 0.0, "missing: %s" % said[-1])
	s.credits = 150.0; ask_(s, "give"); ok(d.matter.is_empty() and s.credits == 50.0 and s.rep[1] == D.give and sent[-1] == [1, "answer", "A"], "given: %s %s" % [s.credits, s.rep])
	open_(s, 1, "glass", 10); s.storage = {glass = 7}; ask_(s, "give"); ok(s.storage.glass == 7 and said[-1] == "You need 3 %s more" % Data.ITEMS.glass.name.to_lower(), "whole only: %s" % said[-1])
	s.storage.glass = 12; ask_(s, "give"); ok(s.storage.glass == 2 and s.credits == 50.0 and d.matter.is_empty(), "paid in goods: %s" % [s.storage])
	s = world_(); d = dem_(s); open_(s, 2); ask_(s, "refuse"); ok(s.rep[2] == D.refuse and d.matter.is_empty() and s.parts.wrath.last[2][0] == "refused", "refused: %s" % [s.rep])
	s = world_(); d = dem_(s); open_(s, 3); pass_(s, D.time); ok(s.rep[3] == D.silence and d.wait >= D.every.x and s.parts.opinions.why[3].silence[1] == Data.OPINIONS.last.silence, "silence: %s" % [s.rep])
func test_demands_request() -> void:
	var s := world_(); var d := dem_(s); s.join(2, "B"); open_(s, 1); said.clear()
	for a: Array in [[], [1], [1, "refuse", 3], ["1", "refuse"], [1.0, "refuse"], [1, 2], [null, null]]: ok(d.request(s.players[1], "demand", a) and not d.matter.is_empty(), "nonsense: %s" % [a])
	ok(said.is_empty() and not d.request(s.players[1], "parley", []), "without a word, and not everything is its own")
	ask_(s, "refuse", 7); ok(said[-1] == "That has been settled already" and not d.matter.is_empty(), "wrong id")
	s.request(2, "demand", [d.ids, "refuse"]); ok(d.matter.is_empty() and sent[-1] == [1, "answer", "B"], "anybody may: %s" % [sent])
	ask_(s, "give", 1); ok(said[-1] == "That has been settled already" and s.rep[1] == D.refuse, "the first counts")
	open_(s, 2); ask_(s, "refuse", 1); ok(not d.matter.is_empty() and s.rep[2] == 0.0, "a late answer never hits the next")
func test_demands_time_stands() -> void:
	var s := world_(); var d := dem_(s); open_(s, 1); var p: Sim.P = s.players[1]
	s.players.clear(); pass_(s, 100); ok(d.matter.left == D.time, "nobody here"); s.players[1] = p
	s.raid = {house = 1}; pass_(s, 100); ok(d.matter.left == D.time, "a raid"); s.raid = {}
	s.parts.sabbath.phase = "rest"; s.mods_changed(); pass_(s, 100); ok(d.matter.left == D.time and not d.state().is_empty(), "the day of rest"); s.parts.sabbath.phase = ""; s.mods_changed()
	s.parts.flood.phase = 1; s.mods_changed(); pass_(s, 100); ok(d.matter.left == D.time and d.state().is_empty(), "the flood"); ask_(s, "refuse"); ok(s.rep[1] == 0.0, "nor answered")
	s.parts.flood.phase = 0; s.mods_changed(); var peace: String = Data.COVENANTS.keys().filter(func(c): return Data.COVENANTS[c].get("mods", {}).get("raids", 1.0) <= 0.0)[0]
	s.covenant = peace; s.mods_changed(); d.matter = {}; d.wait = 0.0; pass_(s, 5000); ok(d.matter.is_empty() and d.wait == 0.0 and d.state().is_empty(), "nothing under %s" % peace)
func test_demands_warning() -> void:
	var s := world_(); open_(s, 2); var word := "2 minutes left to answer the %s" % Data.HOUSES[2].name
	pass_(s, D.time - D.warn - 1); ok(count_(word) == 0, "not yet"); pass_(s, 1); ok(count_(word) == 1, "warned: %s" % [said]); pass_(s, 60); ok(count_(word) == 1, "once")
func test_demands_leaders() -> void:
	var s := Sim.new(0); var A: Leaders = s.parts.leaders
	for h in 4:
		ok(A.weigh(h, "met") == A.weigh(h, "gift"), "met counts as a gift")
		var low := 1.0; for t: String in A.traits(h): low *= Data.LEADERS.traits[t].get("does", {}).get("lower", 1.0)
		for k: String in ["refused", "slighted", "silence"]: ok(is_equal_approx(A.weigh(h, k), low), "%s lowers: %s" % [k, A.weigh(h, k)])
		ok(A.weigh(h, "greeted") == 1.0, "a greeting is as it is")
	s.join(1, "A"); var d := dem_(s); d.greeted = true; s.level = 2; open_(s, 0); ask_(s, "refuse"); ok(is_equal_approx(s.rep[0], D.refuse * A.weigh(0, "refused")), "weighed: %s" % [s.rep])
	for k: String in ["greeted", "slighted", "met", "refused", "silence", "defied"]: ok(Wrath.WHY.has(k) and Data.OPINIONS.last.has(k), k)
func test_demands_saved() -> void:
	var s := world_(1, false); var d := dem_(s); ok(d.keep().is_empty() and d.state().is_empty(), "nothing to keep")
	pass_(s, 5); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(dem_(t).keep() == {greet = 5.0}, "on the way: %s" % [dem_(t).keep()])
	s.level = 2; d.greeted = true; s.fac.load_made({glass = 100}); open_(s, 1, "glass", 9); pass_(s, D.time - D.warn)
	t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(dem_(t).keep() == d.keep() and dem_(t).matter.warned and dem_(t).state() == d.state(), "and again: %s" % [dem_(t).keep()])
	var q := dem_(world_()); q.take({}); ok(not q.greeted and q.matter.is_empty() and q.ids == 0, "empty")
	var good := {id = 3, kind = "talents", house = 1, left = 50.0, item = "", n = 100}
	q.take({matter = good}); ok(q.matter.id == 3 and q.ids == 3, "read")
	q.take({matter = good.merged({left = 1e9}, true)}); ok(q.matter.left == D.time, "never longer than it may be")
	for bad: Dictionary in [{id = 0}, {id = "3"}, {kind = "tribute"}, {kind = 5}, {house = 4}, {house = 1.0}, {left = INF}, {left = NAN}, {left = -1.0}, {left = "x"}, {n = 0}, {n = 2.5}, {item = "glass"}, {item = 4}, {kind = "goods", item = "nothing"}, {kind = "goods", item = "bread"}]:
		q.take({matter = good.merged(bad, true)}); ok(q.matter.is_empty(), "left out: %s" % [bad])
	q.take({matter = [1], greeted = "yes", greet = INF, wait = NAN, ids = []}); ok(q.matter.is_empty() and not q.greeted and q.greet == 0.0 and q.wait == 0.0 and q.ids == 0, "garbage")
func test_demands_console() -> void:
	var s := world_(); var d := dem_(s); s.request(1, "dev", ["sv_cheats", ["1"]]); s.request(1, "dev", ["demand", ["house_of_pison"], {}]); ok(d.matter.get("house") == 2, "called: %s" % [d.matter])
	var first := d.ids; s.request(1, "dev", ["demand", [], {}]); ok(d.ids == first, "one at a time")
