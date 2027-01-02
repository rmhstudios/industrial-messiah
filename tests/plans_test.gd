extends SceneTree
## godot --headless --path . -s tests/plans_test.gd: tablets that are laid as a plan, see the part `plans`. tests/run.sh runs it with the unit tests.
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
func give_(s: Sim, cost: Dictionary, count := 1) -> void: for k in cost: s.storage[k] = s.storage.get(k, 0) + cost[k] * count
func price_(s: Sim, type: String, tier := 1) -> Dictionary: return s.parts.tablets._price(type, tier)
## A row of streams, two forges behind it and a floor with a chest on it.
func rows_() -> Array:
	var r := []; for x in 6: r.append(["belt1", x, 0, 0, "", ""])
	return r + [["smelter", 0, 1, 0, "plate", ""], ["smelter", 2, 1, 0, "", ""], ["crate", 6, 1, 0, "", ""], ["floor", 6, 1, 0, "", ""], ["floor", 6, 2, 0, "", ""], ["floor", 7, 1, 0, "", ""], ["floor", 7, 2, 0, "", ""]]
func laid_(names := ["A"], rows := rows_()) -> Array:
	var q := crew_(names); var s: Sim = q[0]; s.parts.tablets._add({name = "Mill", size = Vector2i(8, 3), rows = rows}, "A"); s.request(1, "tablet_lay", [1, Vector2i(10, 10), 0, true]); run(s, 0.2); return q
func type_(q: Dictionary, i: int) -> String: return q.rows[i][0]

func test_plan_waits_for_goods() -> void:
	var c := laid_(["A", "B"]); var s: Sim = c[0]; var said: Array = c[1]; var n0 := s.fac.all.size(); var P = s.parts.plans; ok(P.list.size() == 1 and P.list[0].left.size() == 13, "all of it is to come: %s" % [P.list])
	var told := told_(said, "plan"); ok(told.size() == 1 and told[0][2] == 0 and told[0][1][1] == "Mill" and told[0][1][2] == "A" and told[0][1][7] == 13, "everybody hears of it"); ok(told_(said, "tablet_planned").size() == 1 and told_(said, "tablet_planned")[0][2] == 1 and told_(said, "tablet_short").is_empty(), "and who asked, that it hangs")
	var body: Dictionary = Pattern.unpack(told[0][1][4].decompress(told[0][1][5], FileAccess.COMPRESSION_DEFLATE))[0]; ok(body.rows == P.list[0].rows, "the pieces, in the order that `left` counts them")
	run(s, 5.0); ok(s.fac.all.size() == n0, "nothing without goods"); s.storage.plate = 5; run(s, 6.0); ok(s.fac.shell.size() == 4 and s.fac.all.size() == n0 + 5, "four floors, and only then the first stream"); ok(told_(said, "plan_did").size() == 5 and P.list[0].left.size() == 8, "each is told: %d" % told_(said, "plan_did").size())
	give_(s, price_(s, "smelter"), 2); give_(s, price_(s, "crate")); give_(s, price_(s, "belt1"), 6); run(s, 8.0); ok(P.list.is_empty() and s.fac.all.size() == n0 + 13, "finished: %s" % [P.list]); ok(s.fac.at(Vector2i(10, 11)).recipe == "plate", "with what was set"); ok(toasts_(said).count("Mill is finished") == 1, "told once: %s" % [toasts_(said)])
	ok(told_(said, "plans")[-1][1] == [], "and it is off the list")
func test_plan_pays_as_it_builds() -> void:
	var rows := []; for x in 5: rows.append(["belt1", x, 0, 0, "", ""])
	var c := laid_(["A"], rows); var s: Sim = c[0]; var n0 := s.fac.all.size(); give_(s, price_(s, "belt1"), 3); var had := s.storage.duplicate(); run(s, 5.0)
	ok(s.fac.all.size() == n0 + 3 and s.parts.plans.list[0].left.size() == 2, "three of five"); for k in price_(s, "belt1"): ok(is_equal_approx(s.storage[k], had[k] - 3 * price_(s, "belt1")[k]), "paid %s" % k)
func test_plan_order() -> void:
	var c := laid_(["A", "B"]); var s: Sim = c[0]; var P = s.parts.plans; var q: Dictionary = P.list[0]; ok(range(4).all(func(i): return type_(q, q.left[i]) == "floor"), "floors first"); var ks: Array = P.kinds(q); ok(ks.size() >= 2, "%s" % [ks])
	for k in ks: s.request(2, "plan_first", [1, k]); ok(q.first == k and Data.BUILDINGS[type_(q, q.left[4])].cat == k, "%s goes first" % k)
	s.request(2, "plan_first", [1, "nonsense"]); ok(q.first == ks[-1], "nothing else can"); s.request(2, "plan_first", [1, ""]); ok(q.first == "", "back")
	s.request(1, "tablet_lay", [1, Vector2i(10, 20), 0, true]); s.request(1, "tablet_lay", [1, Vector2i(10, 30), 0, true]); run(s, 0.3); ok(P.list.map(func(x): return x.id) == [1, 2, 3], "in the order they were laid")
	s.request(2, "plan_up", [3]); s.request(2, "plan_up", [3]); s.request(2, "plan_up", [3]); ok(P.list.map(func(x): return x.id) == [3, 1, 2], "to the top"); give_(s, price_(s, "floor"), 4); run(s, 3.0); ok(P.list[0].left.size() == 9 and P.list[1].left.size() == 13, "the top one gets the goods")
	s.request(1, "plan_hold", [3, true]); give_(s, price_(s, "floor"), 4); run(s, 3.0); ok(P.list[0].left.size() == 9 and P.list[1].left.size() == 9, "one on hold keeps nothing back")
	var count := s.fac.all.size(); s.request(1, "plan_drop", [3]); ok(P.list.size() == 2 and s.fac.all.size() == count, "what stands stays when it is given up"); for a in [[], [99], ["x"], [1, 5], [1.5]]: for w in ["plan_up", "plan_hold", "plan_first", "plan_drop", "plan_x"]: if not (w in ["plan_drop", "plan_up"] and a == [1, 5]): s.request(2, w, a)
	ok(P.list.size() == 2 and not P.list[0].hold, "nonsense changes nothing")
func test_plan_many() -> void:
	var c := crew_(["A"]); var s: Sim = c[0]; s.parts.tablets._add({name = "One", size = Vector2i.ONE, rows = [["belt1", 0, 0, 0, "", ""]]}, "A")
	for i in 12: s.request(1, "tablet_lay", [1, Vector2i(10 + i, 10), 0, true]); run(s, 0.3)
	ok(s.parts.plans.list.size() == Data.PLAN.list, "%d at a time" % s.parts.plans.list.size()); ok(told_(c[1], "tablet_short").size() == 12 - Data.PLAN.list and toasts_(c[1]).any(func(t): return t.begins_with("%d plans" % Data.PLAN.list)), "and told so")
func test_plan_taken_ground() -> void:
	var rows := []; for x in 3: rows.append(["crate", x * 2, 0, 0, "", ""])
	var c := laid_(["A"], rows); var s: Sim = c[0]; var P = s.parts.plans; var big := s.fac.add("smelter", Vector2i(12, 10), 0); give_(s, price_(s, "crate"), 3); run(s, 4.0)
	ok(P.list.size() == 1 and P.list[0].left.size() == 1 and P._shut(P.list[0]).size() == 1, "the one that is shut waits, the others are built: %s" % [P.list]); ok(told_(c[1], "plans")[-1][1][0][4].size() == 1, "and it is told"); s.fac.remove(big); run(s, Data.PLAN.again + 2.0); ok(P.list.is_empty() and s.fac.at(Vector2i(12, 10)).type == "crate", "until there is room")
func test_plan_built_by_hand() -> void:
	var c := laid_(["A"], [["crate", 0, 0, 0, "", ""], ["belt1", 3, 0, 0, "", ""]]); var s: Sim = c[0]; s.fac.add("crate", Vector2i(10, 10), 0); give_(s, price_(s, "crate")); give_(s, price_(s, "belt1")); var had: Dictionary = s.storage.duplicate(); run(s, 3.0)
	ok(s.parts.plans.list.is_empty(), "what somebody built is off the plan"); for k in price_(s, "crate"): ok(s.storage[k] >= had[k] - price_(s, "belt1").get(k, 0), "and not paid twice")
func test_plan_saved() -> void:
	var c := laid_(); var s: Sim = c[0]; give_(s, price_(s, "floor"), 4); run(s, 3.0); s.request(1, "plan_first", [1, s.parts.plans.kinds(s.parts.plans.list[0])[-1]]); s.request(1, "plan_hold", [1, true]); var q: Dictionary = s.parts.plans.list[0]
	var a := again_(s); var P = a.parts.plans; ok(P.list.size() == 1, "there again"); var r: Dictionary = P.list[0]; ok(r.left.size() == 9 and r.had == 13 and r.hold and r.first == q.first and r.at == q.at and r.name == "Mill" and r.by == "A", "as it was: %s" % [r]); ok(r.left.size() == range(9).filter(func(i): return type_(r, r.left[i]) == type_(q, q.left[i])).size(), "in the same order")
	a.join(1, "A"); for k in Data.ITEMS: a.storage[k] = 5000
	a.request(1, "plan_hold", [r.id, false]); run(a, 8.0); ok(P.list.is_empty() and a.fac.at(Vector2i(10, 11)).recipe == "plate", "and it goes on"); ok(a.welcome(1).parts.get("plans", {}) in [{}, null], "nothing to say when there is none")
	for bad in [{list = 5}, {list = [5, {}, {body = PackedByteArray([1, 2]), at = Vector2i.ZERO}, {body = Pattern.pack({name = "x", size = Vector2i.ONE, rows = []}), at = Vector2i(1 << 20, 0)}]}, {}]: P.take(bad); ok(P.list.is_empty(), "a broken save has none")
## What the servants of clay use.
func test_plan_shared() -> void:
	var rows := [["crate", 0, 0, 0, "", ""], ["crate", 6, 0, 0, "", ""]]; var c := laid_(["A"], rows); var s: Sim = c[0]; var P = s.parts.plans; ok(P.next(Vector2.ZERO, INF) == [], "nothing without goods"); s.request(1, "plan_hold", [1, true]); give_(s, price_(s, "crate"), 2); run(s, 1.0); s.request(1, "plan_hold", [1, false])
	var k: Array = P.next(Vector2.ZERO, INF); ok(k == [1, P.list[0].left[0]], "%s" % [k]); ok(P.next(P.where(k[0], k[1]), 1.0) == k and P.next(Vector2(900, 900), 5.0) == [], "within reach only"); var l: Array = P.next(Vector2.ZERO, INF, {k: true}); ok(l == [1, P.list[0].left[1]], "the next for the second: %s" % [l])
	var at: Vector2 = P.where(l[0], l[1]); var b: Factory.B = P.put(l[0], l[1]); ok(b and b.type == "crate" and b.center().distance_to(at) < 0.1, "it stands there"); ok(P.where(l[0], l[1]) == Vector2.INF and P.put(l[0], l[1]) == null and P.where(77, 0) == Vector2.INF, "once"); ok(P.next(Vector2.ZERO, INF, {k: true}) == [], "and no more")
	s.storage = {}; ok(P.put(k[0], k[1]) == null and P.list.size() == 1, "not without the goods")
