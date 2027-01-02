extends SceneTree
## godot --headless --path . -s tests/leaders_test.gd: who leads the houses, see the part `leaders`. tests/run.sh runs it with the unit tests.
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


const L := Data.LEADERS
func cast(s: Sim) -> Array: var A: Leaders = s.parts.leaders; return range(4).map(func(h): return [A.aim(h), A.traits(h)])
## A house and a trait of its leader that is one of `among`, in the first garden that has one: [sim, house, trait, what it said].
func one_with(among: Array) -> Array:
	var s := Sim.new(0); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for seed_ in 200:
		s.seed = seed_   # only the leaders are asked, and a new world for each takes too long
		for h in 4:
			for t in s.parts.leaders.traits(h):
				if t in among: return [s, h, t, said]
	return []

func test_leaders_drawn() -> void:
	var aims := {}; var traits := {}; var casts := {}
	var s := Sim.new(5); ok(cast(s) == cast(Sim.new(5)), "the same seed, the same leaders")
	for seed_ in 50:
		s.seed = seed_; var c := cast(s); casts[str(c)] = true
		var four := {}; for q in c: four[q[0]] = true; aims[q[0]] = true; ok(q[1].size() == 2 and q[1][0] != q[1][1] and L.traits[q[1][0]].against != q[1][1], "two that go together: %s" % [q[1]]); for t in q[1]: traits[t] = true
		ok(four.size() == 4, "aims all different: %s" % [c])
	ok(aims.size() == L.aims.size() and traits.size() == L.traits.size(), "all occur: %s %s" % [aims.keys(), traits.keys()]); ok(casts.size() > 45, "other gardens, other leaders: %d" % casts.size())
	ok(cast(Sim.new(5, 0, 1)) != cast(Sim.new(5, 0, 2)), "the next garden")
	for t: String in L.traits: ok(L.traits[L.traits[t].against].against == t, "pairs: " + t)
func test_leaders_dice() -> void:
	var s := Sim.new(5); var was := s.rng.state; var A: Leaders = s.parts.leaders
	for h in 4: A.weigh(h, "gift"); A.word(h); A.nerve(h); A.notice(h, "gift"); A.learn(h, A.traits(h)[0])
	A.state(); A.take(A.keep()); ok(s.rng.state == was, "the dice of the world are left alone")
func test_leaders_weigh() -> void:
	var s := Sim.new(0); var A: Leaders = s.parts.leaders
	for seed_ in 20:
		s.seed = seed_
		for h in 4:
			var aim: Dictionary = L.aims[A.aim(h)].does; var t := A.traits(h)
			for what in ["gift", "filled", "works", "stronghold", "failed", "charter", "dig", "giant", "load", "wreck", "rival", "heal", "nothing"]:
				var want: float = aim.get(what, 1.0)
				if "greedy" in t and what == "gift": want *= 1.5
				if "proud" in t and what == "gift": want *= 0.5
				var lowers: bool = what in ["works", "stronghold", "failed", "charter", "dig", "giant", "load", "wreck", "rival"]
				if "vengeful" in t: want *= 1.25 if lowers else (0.5 if what == "heal" else 1.0)
				if "forgiving" in t: want *= 0.75 if lowers else (2.0 if what == "heal" else 1.0)
				ok(is_equal_approx(A.weigh(h, what), want), "%s %s %s: %s" % [A.aim(h), t, what, A.weigh(h, what)])
			ok(A.word(h) == (0.98 if "faithful" in t else (0.5 if "faithless" in t else 0.8)), "word of %s" % [t]); ok(A.nerve(h) == (1.3 if "bold" in t else (0.7 if "cautious" in t else 1.0)), "nerve of %s" % [t])
func test_leaders_notice() -> void:
	for among in [["greedy", "proud"], ["vengeful", "forgiving"]]:
		var q := one_with(among); var A: Leaders = q[0].parts.leaders; var h: int = q[1]; var t: String = q[2]; var said: Array = q[3]; var what := "gift" if t in ["greedy", "proud"] else "dig"
		for i in 5: A.notice(h, "nothing"); A.notice(h, "filled")
		ok(A.known(h).is_empty() and said.is_empty(), "deeds that touch nothing of his: %s" % [A.known(h)]); A.notice(h, what); A.notice(h, what); ok(A.known(h).is_empty() and said.is_empty(), "not yet")
		A.notice(h, what); ok(A.known(h) == [t] and said.size() == 1 and said[0][0] == "toast" and L.traits[t].name in said[0][1][0] and said[0][2] == 0, "after three, and all are told: %s %s" % [A.known(h), said])
		for i in 5: A.notice(h, what)
		ok(said.size() == 1 and A.known(h) == [t], "once"); ok(not A.learn(h, t) and not A.learn(h, L.traits[t].against) and not A.learn(h, "none"), "nothing new to learn")
func test_leaders_nerve() -> void:
	var q := one_with(["bold", "cautious"]); var s: Sim = q[0]; var A: Leaders = s.parts.leaders; var W: Wrath = s.parts.wrath; var h: int = q[1]; var t: String = q[2]; var said: Array = q[3]
	s.level = 5; s.rep[h] = -30.0; var count := W.need(h); A.plain = true; var even := W.need(h); A.plain = false
	ok(is_equal_approx(count, even / L.traits[t].nerve) and (count < even) == (t == "bold"), "how much it takes until they raid: %s %s, usually %s" % [t, count, even])
	W.lesson = true; W.sent(h); ok(A.known(h).is_empty(), "the first raid of all comes whatever he is like")
	W.sent(h, true); ok(A.known(h).is_empty(), "and so does the great one"); W.sent(h); ok(A.known(h) == [t] and said.size() == 1 and L.traits[t].name in said[0][1][0], "a raid of his own shows it: %s" % [said])
	W.sent(h); ok(said.size() == 1, "once")
func test_leaders_hidden() -> void:
	var s := Sim.new(0); var A: Leaders = s.parts.leaders
	for seed_ in 20:
		s.seed = seed_; A.learned = [[], [], [], []]; var st := A.state()
		ok(st == {aims = range(4).map(A.aim), known = [[], [], [], []]}, "aims and nothing else: %s" % [st]); var t: String = A.traits(1)[1]; ok(A.learn(1, t) and A.state().known == [[], [t], [], []], "what is learned, and no more: %s" % [A.state()])
		for other in L.traits: if other != t: ok(not ('"%s"' % other) in str(A.state()), "hidden: " + other)
func test_leaders_saved() -> void:
	var q := one_with(["greedy", "proud"]); var s: Sim = q[0]; var A: Leaders = s.parts.leaders; var h: int = q[1]; var t: String = q[2]
	ok(A.keep().is_empty(), "nothing to save"); A.notice(h, "gift"); A.notice(h, "gift"); var a := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var said := []; a.emit = func(m, _d, _to = 0): said.append(m)
	var B: Leaders = a.parts.leaders; ok(cast(a) == cast(s), "the same leaders after loading"); ok(B.known(h).is_empty(), "not known yet"); B.notice(h, "gift"); ok(B.known(h) == [t] and said == ["toast"], "the count went on: %s" % [said])
	a = Sim.from_save(bytes_to_var(var_to_bytes(a.to_save()))); ok(a.parts.leaders.known(h) == [t] and a.parts.leaders.keep() == B.keep(), "known after loading")
	var foreign: Array = L.traits.keys().filter(func(x): return not x in B.traits(0))
	for bad in [{known = 5, seen = "x"}, {known = [5, "x", {}, null], seen = [1, [], "x", null]}, {known = [[1, null, "none", {}] + foreign]}, {seen = [{"none": 2, 7: "x"}, {greedy = "x", proud = 1.5, vengeful = -4}]}, {known = [], seen = []}, {other = 1}]:
		B.take(bad); ok(B.keep().is_empty(), "a broken save has nothing: %s -> %s" % [bad, B.keep()])
	var own: String = B.traits(0)[0]; B.take({known = [[own, own, foreign[0]], [], [], [], ["greedy"]], seen = [{own: 2, B.traits(0)[1]: 1 << 40}]}); ok(B.known(0) == [own] and B.seen[0] == {B.traits(0)[1]: 2}, "only what can be: %s %s" % [B.learned, B.seen])

# ---------------------------------------------------------------- bargains
func test_leaders_deals() -> void:
	var rows := {hoard = {goods = 1.25, give = 0.85}, splendour = {give = 1.15}, land = {passage = 1.5}, honour = {oath = 1.5}}
	for aim: String in rows:
		var t := Parley.nothing().merged({give = 1000.0, item = "glass", n = 10, pacts = ["passage"]}, true)
		var plain := Parley.weigh(Parley.see(1, 8, 1.0, [0.0, 0.0, 0.0, 0.0], 0.0, 1.0, 5.0, [], 0.0), t); var c := Parley.see(1, 8, 1.0, [0.0, 0.0, 0.0, 0.0], 0.0, 1.0, 5.0, [], 0.0, false, aim); var his := Parley.weigh(c, t)
		ok(plain.size() == his.size() and range(plain.size()).all(func(i): return is_equal_approx(his[i][1], plain[i][1] * rows[aim].get(plain[i][0], 1.0))), "%s: %s of %s" % [aim, his, plain])
		for id in ["peace", "passage", "trade"]:
			var b := Parley.balanced(c, Parley.nothing().merged({pacts = [id]}, true)); ok(Parley.agrees(c, b), "%s %s: balanced is agreed to: %s" % [aim, id, b])
			if b.give > 0.0: b.give -= 30.0; ok(not Parley.agrees(c, b), "%s %s: and no less" % [aim, id])
	var s := Sim.new(5); ok(s.parts.parley.sight(0).aim == s.parts.leaders.aim(0), "the host knows whom it asks"); s.parts.leaders.plain = true; ok(s.parts.parley.sight(0).aim == "", "plain")
## [sim, house, what it said], with the first leader that has the trait.
func word_(trait_id: String) -> Array:
	var q := one_with([trait_id]); var s: Sim = q[0]; var said: Array = q[3]; return [s, q[1], said]
func sign_(s: Sim, h: int, id: String) -> void: var p: Parley = s.parts.parley; p.pacts.append([h, id, float(Data.PARLEY.pacts[id].last), -1]); s.parts.leaders.struck(h, id)
func test_leaders_broken_word() -> void:
	var q := word_("faithless"); var s: Sim = q[0]; var h: int = q[1]; var said: Array = q[2]; var A: Leaders = s.parts.leaders; var p: Parley = s.parts.parley; var last: float = Data.PARLEY.pacts.peace.last
	var was := s.rng.state; A._dice.seed = 1; var broken := 0
	for i in 200:
		sign_(s, h, "peace"); if A.doomed[h].has("peace"): broken += 1; ok(A.doomed[h].peace >= last * 0.2 - 0.01 and A.doomed[h].peace <= last * 0.7 + 0.01, "between: %s" % A.doomed[h].peace)
		sign_(s, h, "trade"); ok(not A.doomed[h].has("trade"), "never a trade pact"); p.pacts = []
	ok(broken > 70 and broken < 130 and s.rng.state == was, "half of them, by dice of his own: %d" % broken)
	while not A.doomed[h].has("peace"): p.pacts = []; sign_(s, h, "peace")
	var at: float = A.doomed[h].peace; ok(A.state() == {aims = range(4).map(A.aim), known = [[], [], [], []]} and not "peace" in str(p.state().get("doomed", "")), "nobody is told")
	var a := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(a.parts.leaders.doomed[h] == A.doomed[h], "kept, not drawn again: %s %s" % [a.parts.leaders.doomed, A.doomed])
	var favour: float = s.rep[h]; said.clear(); var t := 0
	while p.holds(h, "peace") and t < 4000: p.second(); t += 1
	ok(t == ceili(last - at) and s.rep[h] == favour and p.oath == 0.0, "broken after %d s of %s, and the crew pays nothing" % [t, last])
	ok(said.filter(func(m): return m[0] == "toast").size() == 1 and "broke his word" in str(said) and said.any(func(m): return m[0] == "parley" and m[1] == [h, "quit", ["peace"], ""]), "one word about it: %s" % [said])
	ok(A.known(h) == ["faithless"] and A.doomed[h].is_empty(), "and now it is known: %s" % [A.known(h)])
	for bad in [{doomed = 5, kept = "x"}, {doomed = [{trade = 5.0, none = 1.0, peace = NAN, passage = -3.0}.merged({4: 1.0}), 5], kept = [-4, 1.5, "a"]}]: A.take(bad); ok(A.keep().is_empty(), "%s -> %s" % [bad, A.keep()])
func test_leaders_kept_word() -> void:
	var q := word_("faithful"); var s: Sim = q[0]; var h: int = q[1]; var said: Array = q[2]; var A: Leaders = s.parts.leaders; var p: Parley = s.parts.parley; A._dice.seed = 2
	for i in 2:
		ok(A.known(h).is_empty(), "not yet"); sign_(s, h, "passage"); A.doomed[h].erase("passage"); sign_(s, h, "trade"); for k in int(Data.PARLEY.pacts.trade.last): p.second()
		if i == 0: ok(A.kept[h] == 1 and Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))).parts.leaders.kept[h] == 1, "counted and saved, trade pacts not: %s" % [A.kept])
	ok(A.known(h) == ["faithful"] and said.any(func(m): return m[0] == "toast" and "Faithful" in m[1][0]), "after two: %s" % [A.known(h)])
