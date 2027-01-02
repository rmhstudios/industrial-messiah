extends SceneTree
## godot --headless --path . -s tests/opinions_test.gd: why the houses think what they do, see the part `opinions`. tests/run.sh runs it with the unit tests.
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

const O := Data.OPINIONS
const B := Data.BONDS
var said: Array = []
func world_() -> Sim:
	var s := Sim.new(5); s.parts.leaders.plain = true; said = []; var heard := said; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d)
	return s
func op_(s: Sim) -> Opinions: return s.parts.opinions
func pass_(s: Sim, sec: float) -> void: for i in int(sec): op_(s).second()
## The reasons of every house add up to what it thinks.
func holds_(s: Sim) -> bool: return range(4).all(func(h): return absf(op_(s).why[h].values().reduce(func(x, q): return x + q[0], 0.0) - s.rep[h]) < 0.001)

func test_opinions_sum() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var die := RandomNumberGenerator.new(); die.seed = 7; var bad := 0
	for i in 5000:
		var h := die.randi() % 4
		match die.randi() % 8:
			0: w.filled(h)
			1: w.failed(h)
			2: w.deed(h, ["dig", "load", "giant", "gift", "wreck", "charter"][die.randi() % 6])
			3: w.broke(h, "works", Vector2.ZERO)
			4: w.move(h, die.randf_range(-100.0, 100.0), "told")
			5: w.captain(h)
			6: s.rep[h] = die.randf_range(-100.0, 100.0) if die.randf() < 0.5 else s.rep[h] + 0.01
			7:
				pass_(s, die.randi_range(1, 2000)); if die.randf() < 0.3: w.truce.fill(0.0)
		op_(s).second()
		if not holds_(s) or s.rep.any(func(x): return absf(x) > 100.001): bad += 1
	ok(bad == 0, "%d times the sum was off: %s %s" % [bad, s.rep, op_(s).why]); pass_(s, 100000.0); ok(holds_(s), "and at the end: %s %s" % [s.rep, op_(s).why])
func test_opinions_fade() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var o := op_(s); w.deed(1, "dig"); ok(o.why[1] == {dig = [B.dig, O.last.dig]}, "a reason: %s" % [o.why])
	pass_(s, O.last.dig / 2); ok(is_equal_approx(s.rep[1], B.dig / 2), "half is left: %s" % s.rep[1])
	w.deed(1, "dig"); ok(o.why[1].size() == 1 and is_equal_approx(o.why[1].dig[0], B.dig * 1.5) and o.why[1].dig[1] == O.last.dig, "the same reason: one, and it starts anew: %s" % [o.why[1]])
	pass_(s, O.last.dig); ok(s.rep[1] == 0.0 and o.why[1].is_empty() and o.state().is_empty(), "gone: %s %s" % [s.rep, o.why])
	w.move(0, 12.0, "quit"); ok(o.why[0].quit[1] == O.last.default, "the rest by default"); w.move(0, 0.0, "told"); ok(s.rep[0] == 0.0 and is_equal_approx(o.why[0].quit[0], 12.0) and is_equal_approx(o.why[0].told[0], -12.0), "one against another: %s" % [o.why[0]])
	w.move(2, 5.0, "filled"); w.move(2, 0.0, "filled"); ok(o.why[2].is_empty() and s.rep[2] == 0.0, "nothing is left of it: %s" % [o.why[2]])
	w.move(2, 5.0, "quit"); w.move(2, 12.0, "filled"); w.move(2, 5.02, "filled"); ok(not o.why[2].has("filled") and o.why[2].size() == 1 and holds_(s), "a crumb goes to another: %s %s" % [s.rep, o.why[2]])
func test_opinions_forgiving() -> void:
	var s := Sim.new(0); var A: Leaders = s.parts.leaders; var found := {}
	for seed_ in 100:
		s.seed = seed_
		for h in 4: for t: String in A.traits(h): if t in ["vengeful", "forgiving"] and not t in found:
			found[t] = true; op_(s).why = [{}, {}, {}, {}]; s.rep = [0.0, 0.0, 0.0, 0.0]; s.parts.wrath.move(h, -10.0, "dig"); var bad: float = op_(s).why[h].dig[1]; s.parts.wrath.move(h, 10.0, "filled")
			ok(is_equal_approx(bad, O.last.dig / (0.5 if t == "vengeful" else 2.0)) and op_(s).why[h].filled[1] == O.last.filled, "%s: %s" % [t, bad])
	ok(found.size() == 2, "both were seen")
func test_opinions_clamps() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var o := op_(s)
	# a truce: the good fades no further than neutral
	s.rep[0] = 10.0; o.second(); w.move(0, -90.0, "dig"); s.parts.war.take({at = [0]}); w.captain(0); ok(s.rep[0] == 0.0 and o.why[0].is_empty(), "the slate is wiped: %s %s" % [s.rep, o.why[0]])
	w.move(0, 30.0, "filled"); w.move(0, B.levels.neutral, "dig"); pass_(s, 3600.0); ok(is_equal_approx(s.rep[0], B.levels.neutral + 50.0) or s.rep[0] >= B.levels.neutral, "never under: %s" % s.rep[0])
	s.rep[0] = B.levels.neutral; o.why[0] = {filled = [30.0, 100.0], dig = [-50.0, 100000.0]}; pass_(s, 50.0); ok(s.rep[0] >= B.levels.neutral and o.why[0].filled == [30.0, 100.0], "it waits: %s %s" % [s.rep[0], o.why[0]])
	w.truce[0] = 0.0; pass_(s, 50.0); ok(s.rep[0] < B.levels.neutral and o.why[0].filled[1] == 50.0, "and goes on after: %s %s" % [s.rep[0], o.why[0]])
	# next to a friend, its rival gets no higher than neutral
	s.rep = [30.0, 0.0, 19.0, 0.0]; o.why = [{filled = [30.0, 100000.0]}, {}, {filled = [29.0, 100000.0], dig = [-10.0, 100.0]}, {}]; pass_(s, 50.0)
	ok(s.rep[2] < 19.0 and o.why[2].dig == [-10.0, 100.0] and holds_(s), "the wrong stays: %s %s" % [s.rep, o.why[2]]); s.rep[0] = 0.0; pass_(s, 50.0); ok(s.rep[2] > 19.0 and holds_(s), "until the friendship is over: %s" % [s.rep])
func test_opinions_written() -> void:
	var s := world_(); var o := op_(s); s.rep = [40.0, -30.0, 0.0, 0.0]; o.second(); ok(o.why[0].keys() == ["before"] and o.why[1].keys() == ["before"] and o.why[2].is_empty() and holds_(s), "written: %s" % [o.why])
	pass_(s, O.last.before); ok(s.rep == [0.0, 0.0, 0.0, 0.0], "which fades too: %s" % [s.rep])
	s.rep[0] = 10.0; s.parts.wrath.move(0, 15.0, "filled"); ok(is_equal_approx(o.why[0].before[0], 10.0) and is_equal_approx(o.why[0].filled[0], 5.0), "before a deed: %s" % [o.why[0]])
func test_opinions_told() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; var o := op_(s); w.move(1, 25.0, "filled", false); w.move(2, -25.0, "dig", false); said.clear()
	pass_(s, O.last.filled); var got := said.map(func(d): return [d[0], d[1]])
	ok(got == [["%s is now neutral: %s" % [Data.HOUSES[2].name, Wrath.WHY.heal], "good"], ["%s is now neutral: %s" % [Data.HOUSES[1].name, Wrath.WHY.fade], "bad"]], "once each: %s" % [got])
	var st := o.state(); ok(st.is_empty(), "%s" % [st]); w.move(3, -8.0, "dig"); w.move(3, 2.0, "filled"); w.move(3, 2.4, "gift")
	ok(o.state() == {why = [[], [], [], [["filled", 10, 240], ["dig", -8, 60]]]}, "the weightiest first, what rounds to nothing left out: %s" % [o.state()])
	for k in ["load", "giant", "wreck", "charter", "bargain", "works", "stronghold", "quit"]: w.move(3, s.rep[3] + 1.0, k)
	ok(o.state().why[3].size() == 8, "eight at most")
func test_opinions_saved() -> void:
	var s := world_(); var w: Wrath = s.parts.wrath; ok(op_(s).keep().is_empty(), "nothing to keep"); w.filled(0); w.deed(1, "dig"); pass_(s, 100.0)
	var a := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(a.rep == s.rep and op_(a).why == op_(s).why, "the same: %s %s" % [op_(a).why, op_(s).why])
	var d := s.to_save(); d.parts.erase("opinions"); a = Sim.from_save(bytes_to_var(var_to_bytes(d))); op_(a).second(); ok(op_(a).why[0].keys() == ["before"] and holds_(a), "a world from before: %s" % [op_(a).why])
	var o := op_(s)
	for bad in [{}, {why = 5}, {why = [5, "x", null, []]}, {why = [{none = [1.0, 2.0], dig = 5, gift = [1.0], filled = [NAN, 10.0], load = [3.0, INF], wreck = ["a", "b"], giant = [1e30, -5.0]}.merged({7: [1.0, 1.0]})]}, {other = 1}]:
		o.take(bad); ok(holds_(s) and o.why.all(func(l): return l.keys().all(func(k): return k == "before")), "%s -> %s" % [bad, o.why]); o.second()
	o.take({why = [{"dig": [1e30, 1e30]}]}); ok(holds_(s) and is_finite(o.why[0].dig[0]) and o.why[0].dig[1] <= 1e6, "in bounds: %s" % [o.why])
