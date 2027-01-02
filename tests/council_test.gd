extends SceneTree
## godot --headless --path . -s tests/council_test.gd: the council of the houses and the rule that it passes, see the part `council`.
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

const C := Data.COUNCIL
var said: Array = []
## A world with so many of the crew, where nobody's temper changes a number and nothing comes by itself.
func world_(rank := 6, crew := 1) -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.feuds.still = true
	for i in crew: s.join(i + 1, char(65 + i))
	s.level = rank; s.clock = 0.4; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; said = []
	var heard := said; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	return s
func cou_(s: Sim) -> Council: return s.parts.council
func pass_(s: Sim, sec: float) -> void: for i in int(sec): cou_(s).second()
func meet_(s: Sim, a := "mills", b := "cheap") -> void: cou_(s).meet(a, b)
func vote_(s: Sim, i: int, peer := 1) -> void: s.request(peer, "council", [cou_(s).ids, i])
func sway_(s: Sim, h: int) -> void: s.request(1, "sway", [cou_(s).ids, h])
func end_(s: Sim) -> void: pass_(s, C.open)
## Every house thinks this of the crew.
func rep_(s: Sim, a: float, b := NAN, c := NAN, d := NAN) -> void: s.rep = [a, a if is_nan(b) else b, a if is_nan(c) else c, a if is_nan(d) else d]
## Everybody of `a` votes for the first rule, of `b` for the second, and time runs until the question is over.
func crew_(s: Sim, a: Array, b: Array = []) -> void:
	for p: int in a: s.request(p, "vote", ["council", 0])
	for p: int in b: s.request(p, "vote", ["council", 1])
	for i in int(C.vote * 10) + 5: s.parts.votes.tick(0.1)
	for i in int(Data.VOTE_SHOWN * 10) + 5: s.parts.votes.tick(0.1)
func sight_(over := {}) -> Dictionary:
	return {pair = ["mills", "cheap"], rep = [0.0, 0.0, 0.0, 0.0], war = [false, false, false, false], sworn = [], bought = [], aims = ["", "", "", ""], crew = -1}.merged(over, true)

func test_council_rules() -> void:
	var good: Array = C.decrees.keys().filter(func(k): return C.decrees[k].good); ok(C.decrees.size() == 8 and good.size() == 4, "four and four")
	for k in C.decrees:
		var q: Dictionary = C.decrees[k]; ok(q.mods.size() >= 1 and q.mods.size() <= 2, "one or two: %s" % k)
		for m: String in q.mods:
			var x: float = q.mods[m]; ok(m in Data.MODS and not m in ["raids", "build_cost", "stores"] and absf(x - 1.0) >= 0.0999 and absf(x - 1.0) <= 0.2501, "%s %s %s" % [k, m, x])
	for a in Data.LEADERS.aims:
		var l: Array = C.likes[String(a)]; ok(l.size() == C.decrees.size() and C.decrees.keys().all(func(k): return String(k) in l), "every rule has its place: %s" % a)
	for k in C.decrees: ok(Verses.what("council", [String(k)]) != String(k), "the chronicle can name %s" % k)
	ok(Verses.ROWS.has("council"), "a verse")

func test_council_lean() -> void:
	ok(Council.lean(0, sight_({rep = [-21.0, 0.0, 0.0, 0.0]})) == [1, "cold"], "below -20")
	ok(Council.lean(0, sight_({rep = [20.0, 0.0, 0.0, 0.0]})) == [0, "likes"], "20 and more")
	var mid := [0.0, 0.0, 0.0, 0.0]
	ok(Council.lean(0, sight_({rep = mid, aims = ["hoard", "", "", ""]})) == [0, "leader"] and Council.lean(0, sight_({rep = mid, aims = ["hoard", "", "", ""], pair = ["watch", "cheap"]})) == [1, "leader"], "the aim")
	ok(Council.lean(0, sight_({rep = [-20.0, 0.0, 0.0, 0.0], aims = ["honour", "", "", ""], pair = ["watch", "yoke"]})) == [0, "leader"], "from -20 on")
	ok(Council.lean(1, sight_({rep = [90.0, 90.0, 90.0, 90.0], war = [false, true, false, false], sworn = [1], bought = [1], crew = 0})) == [1, "war"], "war before all")
	ok(Council.lean(2, sight_({sworn = [2], crew = 0})) == [0, "sworn"] and Council.lean(2, sight_({sworn = [2]})) == [-1, "sworn"], "sworn")
	ok(Council.lean(3, sight_({bought = [3], crew = 1})) == [1, "debt"] and Council.lean(3, sight_({bought = [3]}))[0] == -1, "bought")
	ok(Council.count(sight_({rep = [90.0, 90.0, -30.0, -30.0], crew = 0})) == [3, 2] and Council.winner(sight_({rep = [90.0, 90.0, -30.0, -30.0], crew = 0})) == 0, "3 to 2")
	ok(Council.winner(sight_({rep = [90.0, 90.0, -30.0, -30.0]})) == 1, "a tie goes to the burden")
	ok(Council.winner(sight_({sworn = [0, 1, 2], bought = [3]})) == 1 and Council.count(sight_({sworn = [0, 1, 2], bought = [3]})) == [0, 0], "nobody votes")

func test_council_meets() -> void:
	var s := world_(5); pass_(s, 10); s.days = 30; pass_(s, 10); ok(cou_(s).open.is_empty() and cou_(s).next == 0, "not before rank 6")
	s = world_(); var before := s.rng.state; pass_(s, 10); ok(cou_(s).open.is_empty() and cou_(s).next == 2, "one day after: %d" % cou_(s).next)
	s.days = 1; s.clock = 0.1; pass_(s, 10); ok(cou_(s).open.is_empty(), "not before the day begins"); s.clock = 0.4; pass_(s, 1)
	var q: Dictionary = cou_(s).open; ok(not q.is_empty() and C.decrees[q.pair[0]].good and not C.decrees[q.pair[1]].good and q.left == C.open and q.crew == -1, "they meet: %s" % [q])
	ok(cou_(s).next == 8 and (cou_(s).next - 1) % C.every == 0, "next on the day after the rest: %d" % cou_(s).next)
	ok(s.rng.state == before, "never the dice of the world")
	s.parts.sabbath.phase = "rest"; pass_(s, 100); ok(cou_(s).open.left == C.open, "the clock stands on the day of rest"); s.parts.sabbath.phase = ""
	pass_(s, C.open - C.warn); ok(said[-1] == "2 minutes left to vote in the council", "warned: %s" % said[-1])
	end_(s); ok(cou_(s).open.is_empty() and cou_(s).rule != "", "over")
	for i in 200:
		var had: String = cou_(s).rule; s.time = i * 11.0; ok(cou_(s).meet(), "meets %d" % i); var p: Array = cou_(s).open.pair
		ok(not had in p and p[0] != p[1] and not Council.clash(p[0], p[1]) and C.decrees[p[0]].good and not C.decrees[p[1]].good, "the pair: %s after %s" % [p, had])
		cou_(s).open.left = 1.0; cou_(s).second()
	s = world_(); ok(not cou_(s).meet("mills", "watch") and cou_(s).meet("cheap", "watch") and cou_(s).open.pair == ["watch", "cheap"] and not cou_(s).meet(), "named in any order, two goods never, and one at a time")

func test_council_mods() -> void:
	var s := world_(); rep_(s, 90.0); ok(s.mod("machines") == 1.0, "nothing yet")
	meet_(s, "mills", "cheap"); vote_(s, 0); ok(cou_(s).open.crew == 0 and s.mod("machines") == 1.0, "not before it passes"); end_(s)
	ok(cou_(s).rule == "mills" and is_equal_approx(s.mod("machines"), 1.1) and s.mod("price") == 1.0, "in force: %s" % cou_(s).rule)
	ok(said[-1] == "The council chose Busy mills, 5 votes to 0. Machines work 10% faster.", "said: %s" % said[-1])
	rep_(s, -30.0); meet_(s, "spades", "yoke"); ok(is_equal_approx(s.mod("machines"), 1.1), "until the next"); end_(s)
	ok(cou_(s).rule == "yoke" and s.mod("machines") == 1.0 and is_equal_approx(s.mod("draw"), 1.1), "gone again: %s" % cou_(s).rule)
	for k in C.decrees:
		cou_(s).rule = String(k); s.mods_changed()
		for m: String in C.decrees[k].mods: ok(is_equal_approx(s.mod(m), C.decrees[k].mods[m]), "%s: %s" % [k, m])

func test_council_silence() -> void:
	var s := world_(); rep_(s, 90.0, 90.0, -30.0, -30.0); meet_(s); end_(s)
	ok(cou_(s).rule == "cheap" and s.rep == [87.0, 87.0, -33.0, -33.0] and s.parts.wrath.last[0][0] == "silence", "a tie goes to the burden, and silence costs: %s %s" % [s.rep, cou_(s).rule])
	ok("You did not vote in the council, and every house thinks less of you" in said, "told: %s" % [said])
	s = world_(); rep_(s, 90.0, 90.0, -30.0, -30.0); meet_(s); vote_(s, 0); end_(s); ok(cou_(s).rule == "mills" and s.rep == [90.0, 90.0, -30.0, -30.0], "a vote costs nothing: %s" % [s.rep])

func test_council_debt() -> void:
	var s := world_(); var e: Envoys = s.parts.envoys; s.rep[3] = -30.0; meet_(s); sway_(s, 0); ok(cou_(s).open.bought.is_empty() and said[-1] == "They owe you nothing", "no debt: %s" % said[-1])
	e.owed = [2, 1, 1, 0]; sway_(s, 0); ok(cou_(s).open.bought == [0] and e.owed[0] == 1, "bought")
	sway_(s, 0); ok(e.owed[0] == 1 and said[-1] == "You have their vote already", "once: %s" % said[-1])
	s.parts.war.declare(1, "A"); sway_(s, 1); ok(e.owed[1] == 1 and said[-1].begins_with("You are at war"), "not in a war: %s" % said[-1])
	s.parts.fealty.oath[2] = {loyalty = 60.0, due = 1e6, warned = false, told = false}; sway_(s, 2); ok(e.owed[2] == 1 and said[-1].ends_with("votes as you do"), "sworn already: %s" % said[-1])
	sway_(s, 4); sway_(s, -1); ok(cou_(s).open.bought == [0], "no such house")
	vote_(s, 0); var c := cou_(s).sight(); ok(Council.lean(0, c) == [0, "debt"] and Council.lean(1, c) == [1, "war"] and Council.lean(2, c) == [0, "sworn"] and Council.lean(3, c) == [1, "cold"], "who goes which way")
	vote_(s, 1); ok(Council.lean(0, cou_(s).sight()) == [1, "debt"] and Council.lean(2, cou_(s).sight()) == [1, "sworn"], "they change with you")
	vote_(s, 0); ok(cou_(s).open.crew == 0, "and back"); end_(s); ok(cou_(s).rule == "mills", "3 to 2")

func test_council_crew() -> void:
	var s := world_(6, 2); meet_(s); vote_(s, 0); ok(cou_(s).open.crew == -1 and s.parts.votes.of("council") != null, "the crew is asked")
	ok(s.parts.votes.of("council").options == ["Busy mills", "Poor market"], "the two rules")
	vote_(s, 1, 2); ok(said[-1] == "The crew is asked that already", "once at a time: %s" % said[-1])
	crew_(s, [1, 2]); ok(cou_(s).open.crew == 0, "agreed")
	vote_(s, 1); crew_(s, [1], [2]); ok(cou_(s).open.crew == 0 and said[-1] == "The crew could not agree on a vote", "a tie changes nothing: %s" % said[-1])
	vote_(s, 1, 2); crew_(s, [], [1, 2]); ok(cou_(s).open.crew == 1, "changed")
	s = world_(6, 2); meet_(s); vote_(s, 0); s.request(1, "vote", ["council", 0]); cou_(s).open.left = 1.0; cou_(s).second(); rep_(s, 0.0)
	ok(cou_(s).open.is_empty() and s.parts.votes.of("council") == null and not "You did not vote in the council, and every house thinks less of you" in said, "a question still open counts as it stands: %s" % [said])

func test_council_late_and_nonsense() -> void:
	var s := world_(); meet_(s); var old: int = cou_(s).ids; end_(s); meet_(s, "spades", "yoke")
	s.request(1, "council", [old, 0]); ok(cou_(s).open.crew == -1 and said[-1] == "That council is over", "late: %s" % said[-1])
	s.parts.envoys.owed = [1, 0, 0, 0]; s.request(1, "sway", [old, 0]); ok(cou_(s).open.bought.is_empty() and s.parts.envoys.owed[0] == 1, "late debt")
	for a: Array in [[], [cou_(s).ids], [cou_(s).ids, 2], [cou_(s).ids, -1], [cou_(s).ids, "0"], [cou_(s).ids, 0.0], ["1", 0], [cou_(s).ids, 0, 0]]:
		for act in ["council", "sway"]: ok(cou_(s).request(s.players[1], act, a), "taken")
	ok(cou_(s).open.crew == -1 and cou_(s).open.bought.is_empty(), "and nothing of it counts: %s" % [cou_(s).open])

func test_council_save() -> void:
	var s := world_(); pass_(s, 1); s.days = 1; pass_(s, 1); cou_(s).open = {}; s.parts.envoys.owed = [0, 0, 1, 0]
	cou_(s).rule = "yoke"; meet_(s, "watch", "barren"); vote_(s, 0); sway_(s, 2); pass_(s, 100)
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
	ok(t.parts.council.rule == "yoke" and is_equal_approx(t.mod("draw"), 1.1) and t.parts.council.next == cou_(s).next and t.parts.council.ids == cou_(s).ids, "kept: %s %s" % [t.parts.council.rule, t.parts.council.next])
	ok(str(t.parts.council.open) == str(cou_(s).open), "the council too: %s %s" % [t.parts.council.open, cou_(s).open])
	var c: Council = t.parts.council; var good := {id = 3, pair = ["watch", "barren"], left = 100.0, crew = 1, bought = [1, 1, "2", 3], warned = true}
	c.take({open = good}); ok(c.open.bought == [1, 3] and c.ids == 3 and c.rule == "" and t.mod("draw") == 1.0, "what fits stays: %s" % [c.open])
	for bad: Dictionary in [{id = 0}, {id = "1"}, {pair = ["watch"]}, {pair = ["watch", "watch"]}, {pair = ["barren", "watch"]}, {pair = ["watch", "nothing"]}, {pair = "watch"}, {crew = 2}, {crew = null}, {bought = 3}, {left = 0.0}, {left = NAN}]:
		c.take({open = good.merged(bad, true)}); ok(c.open.is_empty(), "nonsense: %s" % [bad])
	c.take({rule = "nothing", next = 100000, ids = -4, open = []}); ok(c.rule == "" and c.next == 0 and c.ids == 0 and c.open.is_empty(), "strange: %s %d %d" % [c.rule, c.next, c.ids])
	c.take({rule = 4, next = "3"}); ok(c.rule == "" and c.next == 0, "and stranger")
	c.take({}); ok(c.state().is_empty() and c.keep().is_empty(), "a world from before")

func test_council_told_and_console() -> void:
	var s := world_(); ok(cou_(s).state().is_empty(), "nothing to tell")
	meet_(s); var d := cou_(s).state(); ok(d.open.pair == ["mills", "cheap"] and d.open.left == 900 and not d.has("rule"), "told: %s" % [d])
	s.parts.flood.phase = 1; ok(not cou_(s).state().has("open"), "not in the flood"); s.parts.flood.phase = 0
	s = world_(1)
	s.parts.dev.act(s.players[1], true, "sv_cheats", ["1"]); s.parts.dev.act(s.players[1], true, "council", ["deep_spades", "heavy_yoke"])
	ok(cou_(s).open.get("pair") == ["spades", "yoke"], "by the console: %s %s" % [cou_(s).open, said])
