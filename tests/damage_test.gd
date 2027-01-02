extends SceneTree
## godot --headless --path . -s tests/damage_test.gd: what lies in rubble and what a raid broke, see the part `damage`. tests/run.sh runs it with the unit tests.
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


func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func crew_(names: Array) -> Array:   # [a sim, what it said: [message, data, to whom]]
	var s := Sim.new(5); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 0
	for t in Data.TECHS: s.techs[t] = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.rules.plagues = false; s.level = 3
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to])
	for i in names.size(): s.join(i + 1, names[i])
	return [s, said]
func told_(said: Array, what: String) -> Array: return said.filter(func(q): return q[0] == what)
func toasts_(said: Array) -> Array: return told_(said, "toast").map(func(m): return m[1][0])
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))
func told(said: Array) -> Dictionary:   # what a client knows after all these words
	var l := {}; for m in told_(said, "ruins"):
		var x: Array = Part_.opened(m[1]); for k in x[1]: l.erase(k)
		for r in x[0]: l[[r[0], r[1], r[2]]] = r
	return l
const Part_ := preload("res://scripts/sim/parts/damage.gd")

func test_damage_forgets_nothing() -> void:
	@warning_ignore("integer_division")
	var c := crew_(["A"]); var s: Sim = c[0]; var said: Array = c[1]; for i in 300: s.fac.add("wall", Vector2i(20 + i % 30, 20 + i / 30), 0)
	var l := s.fac.all.values().filter(func(b): return b.type == "wall"); var t := Time.get_ticks_usec(); for b in l: s._kill_building(b, true)
	note_("300 broken in %d us" % (Time.get_ticks_usec() - t)); ok(s.ruins.size() == 300, "%d" % s.ruins.size()); run(s, 1.1); ok(told(said).size() == 300 and told_(said, "ruins").size() <= 2, "told in one word: %d" % told_(said, "ruins").size()); ok(not s.slow_state().has("ruins"), "and not every second")
	for k in Data.ITEMS: s.storage[k] = 1e6
	said.clear(); for r in s.ruins.duplicate().slice(0, 100): ok(s.raise_ruin(r) == "", "raised")
	run(s, 1.1); var x: Array = Part_.opened(told_(said, "ruins")[0][1]); ok(x[0].is_empty() and x[1].size() == 100 and s.ruins.size() == 200, "a hundred less"); var a := again_(s); ok(a.ruins.size() == 200, "saved"); a.join(2, "B"); a.tick(); ok(Part_.opened(a.welcome(2).parts.damage.ruins)[0].size() == 200, "and told to who comes in")
func note_(t: String) -> void: print("  ", t)
func test_damage_most() -> void:
	@warning_ignore("integer_division")
	var c := crew_(["A"]); var s: Sim = c[0]; for i in Data.RUINS.most + 5: s._to_rubble(["wall", Vector2i(i % 100, 100 + i / 100), 0, "", "", Vector2(i % 100, 100 + i / 100) * 2.0])
	ok(s.ruins.size() == Data.RUINS.most and s.ruins[0][1] == Vector2i(5, 100), "the oldest go"); s._to_rubble(s.ruins[7].duplicate()); ok(s.ruins.size() == Data.RUINS.most, "the same place counts once"); s._clear_ruin("wall", Vector2i(5, 100), 0); ok(s.ruins.size() == Data.RUINS.most - 1, "found")
func test_damage_built_over() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; var b := s.fac.add("smelter", Vector2i(20, 20), 0); s._kill_building(b, true); s._kill_building(s.fac.add("wall", Vector2i(30, 20), 0), true); run(s, 2.0); ok(s.ruins.size() == 2, "both lie there"); s.fac.add("belt1", Vector2i(21, 21), 0); run(s, 2.1); ok(s.ruins.size() == 1 and s.ruins[0][0] == "wall", "no rubble under a stream: %s" % [s.ruins]); ok(told(c[1]).size() == 1, "and that is told")
func test_damage_after_a_raid() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; var said: Array = c[1]; var D = s.parts.damage; s._kill_building(s.fac.add("wall", Vector2i(18, 20), 0), true); s.raid = {left = 1}; s.happen("raid", "", []); for i in 3: s._kill_building(s.fac.add("wall", Vector2i(20 + i, 20), 0), true)
	s._kill_building(s.fac.add("smelter", Vector2i(20, 24), 0), true); ok(D.lost == {"wall": 3, "smelter": 1}, "counted: %s" % [D.lost]); var part := Part_.new(); part.take(bytes_to_var(var_to_bytes(D.keep()))); ok(part.lost == D.lost and part._bill == D._bill, "saved in the middle of a raid"); for bad in [{}, {lost = 5}, {lost = {wall = "x", none = 1}, bill = [1]}]: part.take(bad); ok(part.lost.is_empty() and part._bill.is_empty(), "a broken save has none")
	var want := {}; for r in s.ruins.slice(1): var k := Sim.mend_cost(r, s.covenant); for i in k: want[i] = want.get(i, 0) + k[i]
	s.happen("raid_won", "", []); var got := told_(said, "damage"); ok(got.size() == 1 and got[0][2] == 0 and got[0][1][0] == {"wall": 3, "smelter": 1} and got[0][1][1] == want, "told once with its cost: %s" % [got]); said.clear(); s.happen("raid", "", []); s.happen("raid_won", "", []); ok(told_(said, "damage").is_empty(), "nothing broke, nothing said"); s.raid = {}
func test_damage_streams_as_they_ran() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; for k in Data.ITEMS: s.storage[k] = 100000
	s.players[1].pos = s.terrain.at(Vector2(50, 50)); var at := Vector2i(24, 24)
	# broken, laid another way and broken again at once: it comes back as it ran last
	for r in 4: s.request(1, "build", ["belt1", at, r]); s.hurt_building(s.fac.at(at), 1e6)
	ok(s.ruins.size() == 1, "one lies there: %s" % [s.ruins]); s.request(1, "mend", []); ok(s.fac.at(at).rot == 3 and s.ruins.is_empty(), "as it ran last: %d" % s.fac.at(at).rot)
	# also where something larger stood, and in a world of an older version that has both
	s.hurt_building(s.fac.at(at), 1e6); s._kill_building(s.fac.add("smelter", at - Vector2i.ONE, 0), true); ok(s.ruins.size() == 1 and s.ruins[0][0] == "smelter", "%s" % [s.ruins])
	var mid := (Vector2(at) + Vector2.ONE * 0.5) * Data.TILE; s.ruins = [["belt1", at, 0, "", "", mid], ["belt1", at, 2, "", "", mid]]; var a := again_(s); ok(a.ruins.size() == 1 and a.ruins[0][2] == 2, "%s" % [a.ruins]); s.ruins = []
	# a lamp and the track under it are both kept
	s.fac.add("track", Vector2i(30, 24), 0); s._kill_building(s.fac.add("beacon", Vector2i(30, 24), 0), true); s._kill_building(s.fac.at(Vector2i(30, 24)), true); ok(s.ruins.size() == 2, "%s" % [s.ruins]); s.ruins = []
	# two pairs of burrows in a line: the one that is mended finds its own again, not the way in of the next
	var l := [4, 8, 10, 14]; for x in 20: if x < 5 or x > 13 or x in [8, 9, 10]: s.fac.add("tunnel" if x in l else "belt1", Vector2i(20 + x, 30), 0)
	s.hurt_building(s.fac.at(Vector2i(24, 30)), 1e6); s.request(1, "mend", []); ok(s.fac.at(Vector2i(24, 30)) != null, "mended"); var first := s.fac.at(Vector2i(20, 30)).id
	for i in 20: s.fac.nat.put_belt(first, Data.IDX.plate, 0.0); run(s, 1.0)
	ok(s.fac.at(Vector2i(39, 30)).item == "plate", "goods come out at the end")
func test_damage_raise() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; var b := s.fac.add("smelter", Vector2i(20, 20), 1); s.fac.set_recipe(b, "plate"); s._kill_building(b, true); var r: Array = s.ruins[0]; ok(s.raise_ruin(r) == Sim.POOR and s.ruins.size() == 1, "not for nothing"); for k in Data.ITEMS: s.storage[k] = 1000
	var had := s.storage.duplicate(); var cost := Sim.mend_cost(r, s.covenant); ok(s.raise_ruin(r) == "" and s.ruins.is_empty() and s.fac.at(Vector2i(20, 20)).recipe == "plate" and s.fac.at(Vector2i(20, 20)).rot == 1, "as it was"); for k in cost: ok(is_equal_approx(s.storage[k], had[k] - cost[k]), "%s is paid" % k)
	b = s.fac.at(Vector2i(20, 20)); b.hp = b.maxhp * 0.5; had = s.storage.duplicate(); cost = Sim.hurt_cost(b, s.covenant); ok(s.mend_one(b) == "" and b.hp == b.maxhp, "whole"); for k in cost: ok(is_equal_approx(s.storage[k], had[k] - cost[k]), "%s for mending" % k)
