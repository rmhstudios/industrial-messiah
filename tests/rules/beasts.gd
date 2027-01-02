extends "res://tests/rules_spec.gd"
## The beasts of the garden, taming them, their names and what they do for people.

# ---------------------------------------------------------------- beasts
func herd_of(s: Sim, seed_ := 5) -> NativeHerd: var h := NativeHerd.new(); h.setup(s.terrain.nat, s.parts.land.nat, seed_, Data.herd_nums()); return h
## Lets them live for so long. folk: rows [peer, x, z, on foot]. `each` is asked after every step.
func graze(h: NativeHerd, s: Sim, sec: float, folk: Array, clock := 0.5, shut := [], each := Callable()) -> void:
	var f := PackedFloat32Array(); for q in folk: f.append_array(q)
	for i in roundi(sec * 5.0): h.step(0.2, clock, s.fac.nat, PackedInt32Array(shut), f, PackedFloat32Array()); if each.is_valid(): each.call()
func all_beasts(h: NativeHerd) -> Array: return Array(h.near(Vector2.ZERO, 5000.0))
func beast(kind: String) -> int: return Data.BEASTS.keys().find(kind)
## They come where the land lives, out of sight, and never near a machine, into a room or into water.
func test_herd_place() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := Vector2(300, 0); var L := []; for i in 20: var cell := Vector2i(((o + Vector2.from_angle(i * 2.4) * (40.0 + i * 8.0)) / 2.0).floor()); L.append(s.fac.add("smelter", cell, 0))
	var room := []; for y in 5: for x in 5: room.append_array([190 + x, y])
	var h := herd_of(s); var seen := {}; var bad := {}; var level: float = s.parts.land.level(); var look := func() -> void:
		for id in all_beasts(h):
			var p := beast_at(h, id)
			if not seen.has(id): seen[id] = h.row(id)[0]; if p.distance_to(o) < 90.0 or p.distance_to(o) > 196.0: bad["%.0f m away when it came" % p.distance_to(o)] = id
			if not seen.has(-id): seen[-id] = true; if s.terrain.is_rock(p.x, p.y): bad["on rock"] = id
			if s.terrain.height(p.x, p.y) < level: bad["in water"] = id
			if Rect2(380, 0, 10, 10).has_point(p): bad["in a room"] = id
			for b: Factory.B in L: if b.center().distance_to(p) < 12.0: bad["%.1f m from a machine" % b.center().distance_to(p)] = id
	graze(h, s, 200.0, [[1, o.x, o.y, 1]], 0.5, room, look); var kinds := {}; for id in seen: if id > 0: kinds[seen[id]] = true
	ok(h.count() >= 20 and h.count() <= Data.HERD.most, "%d of them" % h.count()); ok(kinds.size() >= 6, "%d kinds" % kinds.size()); ok(bad.is_empty(), "%s" % [bad])
	graze(h, s, 1.0, [[1, -600, 0, 1]]); ok(all_beasts(h).all(func(id): return beast_at(h, id).distance_to(Vector2(-600, 0)) <= 260.0), "gone when nobody is near")
	s.parts.land.fix(0.0); h = herd_of(s); graze(h, s, 200.0, [[1, o.x, o.y, 1]]); ok(h.count() == 0, "none on withered land: %d" % h.count())
	# land that withers under them loses them, once nobody looks
	s.parts.land.fix(1.0); h.spawn(beast("lamb"), o, 3); s.parts.land.fix(0.3); graze(h, s, 70.0, [[1, o.x + 30.0, o.y, 1]]); ok(h.count() == 3, "they stay while you look"); graze(h, s, 70.0, [[1, o.x + 100.0, o.y, 1]]); ok(h.count() == 0, "and go when you are away")
	# at home, with a base that smokes
	@warning_ignore("integer_division")
	var t := sim(); t.join(1, "A"); for i in 40: t.fac.add("smelter", Vector2i(-20 + i % 8 * 5, 8 + i / 8 * 5), 0)
	t.parts.land.fix(-1.0); h = herd_of(t); graze(h, t, 120.0, [[1, 0, 0, 1]]); var near := h.near(Vector2.ZERO, Data.HERD.near).size(); ok(near >= 5, "%d within reach of a base of 40 fires" % near)
## The whole group goes when somebody comes running, and nobody minds a quiet step.
func test_herd_flee() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := open_ground(s, Vector2(300, 0), 60.0)
	for kind in ["lamb", "raven"]:
		var h := herd_of(s); var id := h.spawn(beast(kind), o, 4); var l := h.near(o, 20.0); ok(l.size() == 4 and id in l, "four of them"); var near: Vector2 = beast_at(h, l[0]); var p := near + (near - o).normalized() * 13.0 if near.distance_to(o) > 0.5 else near + Vector2(13, 0)
		h.scare(p, 14.0); graze(h, s, 5.0, [[1, p.x, p.y, 1]])
		var far := 1e9; for k in l: far = minf(far, beast_at(h, k).distance_to(p) if h.row(k) else -1.0)
		ok(far > 30.0, "%s: the nearest is %.0f m away" % [kind, far]); if kind == "raven": h.scare(beast_at(h, id), 6.0); graze(h, s, 1.0, [[1, p.x, p.y, 1]]); ok(h.row(id)[4] == 5.0, "a raven flies")
	var h2 := herd_of(s); var one := h2.spawn(beast("hart"), o, 1); graze(h2, s, 5.0, [[1, o.x + 3.0, o.y, 1]], 0.9); ok(beast_at(h2, one).distance_to(o) < 1.0, "it stays when you walk up to 3 m"); var q := beast_at(h2, one) + Vector2(1.5, 0); graze(h2, s, 3.0, [[1, q.x, q.y, 1]], 0.9); ok(beast_at(h2, one).distance_to(q) > 10.0, "not at 1.5 m")
	# a machine that is put beside them
	h2 = herd_of(s); one = h2.spawn(beast("ass"), o, 1); s.fac.add("smelter", Vector2i((o / 2.0).floor()) + Vector2i(3, 0), 0); graze(h2, s, 8.0, [[1, o.x - 60.0, o.y, 1]]); var gap := Factory.gap(s.fac.machines[-1], beast_at(h2, one)); ok(gap >= 12.0, "%.1f m from a new machine" % gap)
func test_herd_night() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := open_ground(s, Vector2(300, 0), 80.0); var h := herd_of(s); var folk := [[1, o.x, o.y - 100.0, 1]]; var lambs := h.spawn(beast("lamb"), o, 4); var birds := h.spawn(beast("dove"), o + Vector2(0, 40), 3); var lion := h.spawn(beast("lion"), o + Vector2(60, 0), 1)
	graze(h, s, 60.0, folk, 0.9); var l := all_beasts(h); ok(l.size() >= 8 and l.all(func(id): return h.row(id)[4] == 4.0), "all lie: %s" % [l.map(func(id): return h.row(id)[4])])
	var near := 1e9; for id in range(lambs, lambs + 4): near = minf(near, beast_at(h, id).distance_to(beast_at(h, lion)))
	ok(near <= 3.5, "the lion lies %.1f m from a lamb" % near); graze(h, s, 30.0, folk, 0.3); ok([lambs, birds, lion].any(func(id): return h.row(id)[4] != 4.0), "up in the morning")
## Whoever is tamed stays with its person, round what is built, and waits while they drive.
func test_herd_follow() -> void:
	var s := sim(); s.parts.land.fix(1.0); var o := open_ground(s, Vector2(300, 0), 40.0); var back := (Vector2.ZERO - o).normalized()
	for kind in Data.BEASTS:
		var herd := herd_of(s); var ident := herd.spawn(beast(kind), o, 1); herd.tame(ident, 7); ok(herd.count() == 0 and herd.row(ident)[5] == 7.0, "it is nobody's wild beast now"); var p := o + Vector2(3, 0); var far := 0.0
		for i in 150:
			if i < 110: p += back * 1.84
			graze(herd, s, 0.2, [[7, p.x, p.y, 1]]); far = maxf(far, beast_at(herd, ident).distance_to(p))
		ok(far < 20.0 and beast_at(herd, ident).distance_to(p) <= 4.0, "%s: %.1f m at most, %.1f m at the end" % [kind, far, beast_at(herd, ident).distance_to(p)])
		p = beast_at(herd, ident); graze(herd, s, 1.0, [[7, p.x + 40.0, p.y, 0]]); ok(beast_at(herd, ident).distance_to(p) < 0.5 and herd.row(ident)[4] == 4.0, "%s waits lying while you drive" % kind); p = open_ground(s, o + Vector2(0, 300)); graze(herd, s, 1.0, [[7, p.x, p.y, 1]]); ok(beast_at(herd, ident).distance_to(p) <= 10.0, "and is there again: %.1f m" % beast_at(herd, ident).distance_to(p))
	# round a row of machines, and through a room without a way
	var h := herd_of(s); var id := h.spawn(0, o + Vector2(0, -6), 1); h.tame(id, 7); for x in 6: s.fac.add("smelter", Vector2i((o / 2.0).floor()) + Vector2i(x * 2 - 6, 0), 0)
	var into := [0]; graze(h, s, 6.0, [[7, o.x, o.y + 9.0, 1]], 0.5, [], func(): into[0] += int(s.building_at(beast_at(h, id)) != null)); ok(beast_at(h, id).distance_to(o + Vector2(0, 9)) <= 4.0 and into[0] == 0, "round a row of fires: %.1f m, %d steps inside" % [beast_at(h, id).distance_to(o + Vector2(0, 9)), into[0]])
	var t := sim(); for q in Factory.kit(Vector2i(20, 20), 0): t.fac.add(q[0], q[1], q[2])
	h = herd_of(t); id = h.spawn(beast("ass"), Vector2(36, 43), 1); h.tame(id, 7); graze(h, t, 4.0, [[7, 43, 43, 1]]); var p2 := beast_at(h, id); ok(p2.distance_to(Vector2(43, 43)) <= 4.0 and Rect2(40, 40, 6, 6).has_point(p2), "into a room after 4 s: %s" % p2)
	# an errand, and a bed
	for kind in ["fox", "dove"]:
		h = herd_of(s); id = h.spawn(beast(kind), o, 1); h.tame(id, 7); var to := o + back * 100.0; var folk := [[7, o.x + 2.0, o.y, 1]]; graze(h, s, 1.0, folk); h.errand(id, to, 6.0); graze(h, s, 12.0, folk); ok(beast_at(h, id).distance_to(to) <= 6.0, "%s is there: %.1f m" % [kind, beast_at(h, id).distance_to(to)]); graze(h, s, 18.0, folk); ok(beast_at(h, id).distance_to(o) <= 6.0, "and back: %.1f m" % beast_at(h, id).distance_to(o))
	var bed := o + Vector2(20, 3); h.bed(id, bed); graze(h, s, 12.0, [[7, o.x, o.y, 1]], 0.9); ok(beast_at(h, id).distance_to(bed) <= 1.5 and h.row(id)[4] == 4.0, "in its bed: %.1f m" % beast_at(h, id).distance_to(bed)); h.bed(id, Vector2.INF); graze(h, s, 6.0, [[7, o.x, o.y, 1]]); ok(beast_at(h, id).distance_to(o) <= 4.0, "and out of it")
	var wild := h.count(); h.tame(id, 0); ok(h.count() == wild + 1 and h.row(id)[5] == 0.0, "wild again"); h.remove(id); ok(h.row(id).is_empty() and h.count() == wild, "and away"); h.remove(999); h.tame(999, 1); h.errand(999, o, 1.0); h.bed(999, o)
func test_herd_same() -> void:
	var s := sim(); s.parts.land.fix(1.0); var two := [herd_of(s, 9), herd_of(s, 9)]; var three := herd_of(s, 10)
	for h: NativeHerd in two + [three]: graze(h, s, 60.0, [[1, 300, 0, 1]]); h.scare(Vector2(400, 0), 60.0); graze(h, s, 20.0, [[1, 300, 0, 1]])
	var eye := Vector2(300, 0); ok(two[0].rows(eye, 250.0) == two[1].rows(eye, 250.0) and two[0].count() > 0, "the same seed, the same beasts"); ok(three.rows(eye, 250.0) != two[0].rows(eye, 250.0), "another, others")
	var b: PackedByteArray = two[0].rows(eye, 250.0); ok(b.size() == 4 + 10 * two[0].near(eye, 250.0).size() and absi(b.decode_u32(0) - 80000) < 5, "%d bytes, stamped %d ms" % [b.size(), b.decode_u32(0)]); ok(two[0].rows(Vector2(-900, 0), 250.0).is_empty(), "nothing for whoever is far")
func test_name_race() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var told: Array = q[1]; var b: Beasts = q[2]; var id: int = q[3]; var heard := Probe_.new(); s.add_part("probe", heard)
	s.request(1, "name_ask", [id]); s.request(2, "name_ask", [id + 1]); var count := told_(told, "naming")
	ok(count.size() == 2 and count[0] == ["naming", ["hart", true, "A", 40.0], 1] and count[1] == ["naming", ["hart", false, "A", 40.0], 2], "one of them may, the other hears who: %s" % [count]); told.clear()
	s.request(2, "name_give", ["hart", "Bob"]); ok(b.given.is_empty(), "not from who may not"); s.request(1, "name_give", ["hart", "Kevin"])
	ok(b.given == {hart = ["Kevin", "A", 1]} and told_(told, "named") == [["named", ["hart", "Kevin", "A", "A", 1], 0]], "named once, for all: %s" % [b.given]); ok(heard.told.filter(func(x): return x[0] == "named") == [["named", "A", ["hart", "Kevin"]]], "and told: %s" % [heard.told])
	s.request(1, "name_give", ["hart", "Karl"]); ok(b.given.hart[0] == "Kevin", "once"); told.clear(); s.request(2, "name_ask", [id]); ok(told.is_empty() and b.asks.is_empty(), "it has a name")
	# who is silent, gives up or leaves
	b.given.clear(); s.request(1, "name_ask", [id]); run(s, 39.0); s.request(2, "name_ask", [id]); ok(b.asks.hart[0] == 1, "still theirs after 39 s"); run(s, 1.4); s.players[2].pos = s.terrain.at(beast_at(b.herd, id)); s.request(2, "name_ask", [id]); ok(b.asks.has("hart") and b.asks.hart[0] == 2, "free after 40 s")
	s.request(2, "name_ask", [id]); ok(b.asks.hart[1] == 40.0, "asking again starts the time again"); s.request(1, "name_drop", ["hart"]); ok(b.asks.has("hart"), "nobody drops it for another"); s.request(2, "name_drop", ["hart"]); ok(b.asks.is_empty(), "dropped")
	s.request(2, "name_ask", [id]); s.leave(2); ok(b.asks.is_empty(), "free when they leave"); s.players[1].pos = s.terrain.at(beast_at(b.herd, id) + Vector2(9.5, 0)); s.request(1, "name_ask", [id]); ok(b.asks.is_empty(), "too far"); s.players[1].pos = s.terrain.at(beast_at(b.herd, id) + Vector2(8.5, 0)); s.request(1, "name_ask", [id]); ok(b.asks.has("hart"), "near enough")
	for a in [[], [null], ["x"], [1e30], [{}], ["hart", 5], [[], []], [-7]]: for act in ["name_ask", "name_give", "name_drop", "name_set", "tame", "send_off", "scout", "shoo"]: s.request(1, act, a)
	ok(b.given.is_empty() and b.tame.is_empty(), "nonsense does nothing")
func test_name_clean() -> void:
	for q in [["  Ke\nvin ", "Ke vin"], ["[b]Bob[/b]", "Bob"], ["{use}", "use"], ["a\u202eb", "ab"], ["\u200b", ""], ["x\u200by", "xy"], ["<i>a</i> b", "a b"], ["[[b]]a", "a"], ["a\u2028b\tc", "a b c"], ["\u00adSam\ufeff", "Sam"], ["\u3164\u3164", ""], ["Jürgen Ōe", "Jürgen Ōe"], ["100 %s", "100 %s"]]: ok(Beasts.clean(q[0]) == q[1], "%s: %s" % [var_to_str(q[0]), var_to_str(Beasts.clean(q[0]))])
	ok(Beasts.clean("abcd".repeat(10)).length() == 24 and Beasts.clean("abcdefghijklmnopqrstuvw xyz") == "abcdefghijklmnopqrstuvw" and Beasts.clean("x".repeat(100000)).length() == 24, "cut"); ok(Beasts.many("Kevin") == "Kevins", "many")
	var q := eden_(["A", "Bo"]); var s: Sim = q[0]; var heard: Array = q[1]; var b: Beasts = q[2]; var bad := func() -> String: var l := told_(heard, "toast").filter(func(x): return x[2] == 1); heard.clear(); return l[-1][1][0] if l else ""
	s.request(1, "name_ask", [q[3]]); heard.clear()
	for w in ["\u200b", "x", "", "[b][/b]"]: s.request(1, "name_give", ["hart", w]); ok(bad.call() == "At least two letters" and b.given.is_empty() and b.asks.has("hart"), "too short: " + w)
	b.given.fox = ["Kevin", "Bo", 1]; s.request(1, "name_give", ["hart", " KEVIN"]); ok(bad.call() == "That name is taken" and not b.given.has("hart"), "taken")
	s.players[2].fair = false; s.request(1, "name_give", ["hart", "bO"]); ok(bad.call() == "Bo is still loading" and not b.given.has("hart"), "Bo has not said anything yet")
	s.request(2, "fair", [false]); heard.clear(); s.request(1, "name_give", ["hart", "bO"]); ok(bad.call() == "Bo would rather not be a beast" and not b.given.has("hart"), "Bo said no")
	s.request(2, "fair", [true]); heard.clear(); s.request(1, "name_give", ["hart", "bO"]); ok(b.given.hart[0] == "bO", "Bo does not mind")
## Whoever types for too long hears it. Who presses twice does not.
func test_name_late() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var b: Beasts = q[2]; s.request(1, "name_ask", [q[3]]); run(s, 40.4); heard.clear()
	s.request(1, "name_give", ["hart", "Kevin"]); ok(b.given.is_empty() and told_(heard, "toast") == [["toast", ["You took too long to find a name", "bad"], 1]], "too late, and told so: %s" % [heard])
	s.players[1].pos = s.terrain.at(beast_at(b.herd, q[3])); s.request(1, "name_ask", [q[3]]); s.request(1, "name_give", ["hart", "Kevin"]); heard.clear(); s.request(1, "name_give", ["hart", "Kevin"]); ok(heard.is_empty(), "twice is no fault: %s" % [heard])
	s.request(2, "name_give", ["hart", "Bob"]); ok(told_(heard, "toast") == [["toast", ["Somebody has already named it Kevin", "bad"], 2]], "somebody else was quicker: %s" % [heard])
## Names are told when they change and to whoever comes, not twice a second.
func test_name_told() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var b: Beasts = q[2]; b.given.hart = ["Kevin", "B", 3]; ok(not s.views.slow_state().parts.has("beasts"), "nothing in every state: %s" % [s.views.slow_state().parts.get("beasts")])
	ok(s.views.welcome(2).parts.beasts.names == {hart = ["Kevin", "B", 3]}, "whoever comes knows them"); var id := own_(s, 1, "hart", "Kevin"); ok(s.views.slow_state().parts.beasts == {tame = {1: [id, "hart"]}}, "only whose is whose: %s" % [s.views.slow_state().parts.beasts]); ok(s.views.welcome(2).parts.beasts.tame == {1: [id, "hart"]}, "and that, too")
func test_name_host() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var heard: Array = q[1]; var b: Beasts = q[2]; b.given.hart = ["Kevin", "B", 3]
	s.request(2, "name_set", ["hart", "Rude"]); s.request(2, "name_set", ["hart", ""]); ok(b.called("hart") == "Kevin" and told_(heard, "named").is_empty(), "only the host")
	s.request(1, "name_set", ["hart", "Carl"]); ok(b.given.hart == ["Carl", "", 3] and told_(heard, "named")[-1] == ["named", ["hart", "Carl", "A", "", 3], 0], "whoever named it did not write that: %s" % [b.given]); s.request(1, "name_set", ["unicorn", "Carla"]); ok(b.given.size() == 1, "no such beast")
	var saved: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var u := Sim.from_save(saved); ok(u.parts.beasts.given == b.given, "saved")
	s.request(1, "name_set", ["hart", ""]); ok(b.called("hart") == "a beast without a name" and told_(heard, "named")[-1][1] == ["hart", "", "A", "", 0], "taken away"); s.request(2, "name_ask", [q[3]]); ok(b.asks.has("hart"), "and free for all"); ok(b.keep().is_empty(), "nothing to keep")
	for d in [{names = 5, tame = [], fox = "x"}, {names = {unicorn = ["Ab", "B", 1], hart = ["x", "B", 1], fox = ["Ok", 5, 1], raven = 6, dove = ["[b]Fine", "B", 2], ass = ["fine", "B", 2]}, tame = {A = "unicorn", B = 5, C = "fox"}, fox = {C = NAN, A = 5.0}}]: b.take(d)
	ok(b.given == {dove = ["Fine", "B", 2]} and b.tame == {C = "fox"} and b._found.is_empty(), "strange saves: %s %s" % [b.given, b.tame])
## A name the host puts right or takes away is neither read at dusk nor kept, whatever the words of that evening.
func test_name_gone() -> void:
	var read := {}   # how often each new one was read
	for day in 9: for to: String in ["", "Kevin"]:
		var q := eden_(["A", "Bo"]); var s: Sim = q[0]; var heard: Array = q[1]; var c: Chronicles = s.parts.chronicles; s.days = day; run(s, 0.2); c._log.clear(); heard.clear()
		s.players[2].pos = s.terrain.at(beast_at(q[2].herd, q[3])); s.request(2, "name_ask", [q[3]]); s.request(2, "name_give", ["hart", "Slurword"]); ok("Slurword" in q[2].called("hart"), "named"); var page: Array = told_(heard, "page"); heard.clear()
		s.request(1, "name_set", ["hart", to]); dusk(s); var l: Array = c.days[-1][1]; ok(page.size() == 1 and l.size() == 1 and not "Slurword" in str(l) + str(heard) + str(s.to_save()), "day %d, now \"%s\": %s" % [day + 1, to, l]); ok(not "Bo" in l[0], "nor who said it: %s" % [l])
		read[to] = read.get(to, 0) + int("Kevin" in l[0]); ok(to != "" or l == [Verses.nothing(c.days[-1][0])], "nothing to tell: %s" % [l]); s.days += 1; dusk(s); ok(not "Slurword" in str(c.days), "nor the day after")
	ok(read[""] == 0 and read.Kevin > 3, "the new one is read: %s" % [read])
## The same with evenings that are in the book already, also in a save that somebody wrote before names could go.
func test_name_kept() -> void:
	var q := eden_(["A", "Bo"]); var s: Sim = q[0]; var heard: Array = q[1]; var b: Beasts = q[2]; var c: Chronicles = s.parts.chronicles
	var text_line := func(i: int, who: String, called: String) -> String: return Verses.fill(Verses.ROWS.named[1][i], {who = who, other = called})
	var book := func(called: String) -> Array: return [[1, ["And Slurword fell down, and rose up again.", text_line.call(0, "Bo", called)]], [2, [text_line.call(1, "Bo", called)]], [3, ["And it rained.", text_line.call(2, "Bo", called)]], [5, [text_line.call(0, "Cy", "Karl")]]]
	var full := func() -> void: b.given = {hart = ["Slurword", "Bo", 1], fox = ["Karl", "Cy", 5]}; c.days = book.call("Slurword"); heard.clear()
	full.call(); s.request(1, "name_set", ["hart", ""]); ok(c.days == [[1, ["And Slurword fell down, and rose up again."]], [2, [Verses.nothing(2)]], [3, ["And it rained."]], [5, [text_line.call(0, "Cy", "Karl")]]], "only what names the beast goes: %s" % [c.days])
	ok(told_(heard, "chronicle") == [["chronicle", [1, c.days[0][1], 1], 0], ["chronicle", [2, c.days[1][1], 1], 0], ["chronicle", [3, c.days[2][1], 1], 0]], "told to everybody, and none of it is read aloud: %s" % [told_(heard, "chronicle")])
	full.call(); s.request(1, "name_set", ["hart", "Kevin"]); ok(range(3).all(func(i): return c.days[i][1].size() == book.call("x")[i][1].size() and not "Bo" in str(c.days[i])) and not "Slurword" in str([c.days[1], c.days[2], c.days[0][1][1]]), "said anew and without whoever gave it: %s" % [c.days])
	var again: Array = c.days.duplicate(true); s.request(1, "name_set", ["hart", "Karen"]); ok(str(c.days) == str(again).replace("Kevin", "Karen") or not "Kevin" in str(c.days), "and once more: %s" % [c.days]); ok(b.given.hart == ["Karen", "", 1], "nobody is behind it: %s" % [b.given.hart])
	# an older save: the host has long changed the name, the book has not
	for now_ in [{}, {hart = ["Kevin", "", 1]}, {hart = ["Slurword", "Bo", 1]}]:
		full.call(); b.given = now_.duplicate(true); b.given.fox = ["Karl", "Cy", 5]; c._log = {["named", "Bo"]: {key = "named", who = "Bo", data = ["hart", "Slurword"], n = 1, sum = 0.0, t = 1.0}}; var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); u.join(1, "A"); var uc: Chronicles = u.parts.chronicles; uc._log.erase(["joined", "A"]); var same: bool = now_.get("hart", [""])[0] == "Slurword"
		ok(uc.days == c.days if same else uc.days.size() == 4 and not "Slurword" in str([uc.days[1], uc.days[2], uc.days[3], uc.days[0][1].slice(1)]) and "Karl" in uc.days[3][1][0], "%s: %s" % [now_, uc.days]); var row: Array = uc._log.values(); ok(row.size() == int(now_.has("hart")) and (row.is_empty() or row[0].data == ["hart", now_.hart[0]] and row[0].who == ("Bo" if same else "")), "and what waits for dusk: %s" % [row])
## What nobody can see is no name, and no more than two marks sit on one letter.
func test_name_marks() -> void:
	for q in [["\u2800\u2800", ""], ["a\U01D173b\U01D17A", "ab"], ["a" + "\u0301".repeat(23), "a\u0301\u0301"], ["Z\u0335\u0321\u0301o\u0301\u0301\u0301e", "Z\u0335\u0321o\u0301\u0301e"], ["ש\u05c1\u05b8לום", "ש\u05c1\u05b8לום"]]: ok(Beasts.clean(q[0]) == q[1], "%s: %s" % [q[0].c_escape(), Beasts.clean(q[0]).to_utf32_buffer().hex_encode()])
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var b: Beasts = q[2]; s.request(1, "name_ask", [q[3]])
	for w in ["\u0301\u0301", "a" + "\u0301".repeat(23), "\u2800\u2800\u2800", "a \u0301"]: q[1].clear(); s.request(1, "name_give", ["hart", w]); ok(b.given.is_empty() and told_(q[1], "toast") == [["toast", ["At least two letters", "bad"], 1]], "no name: %s" % [q[1]])
	b.take({names = {hart = ["a" + "\u0301".repeat(23), "B", 1]}}); ok(b.given.is_empty(), "nor in a save")
## Whoever does not want to is in no name, however it is written and also while they are away.
func test_name_shuns() -> void:
	var q := eden_(["A", "Bö"]); var s: Sim = q[0]; var heard: Array = q[1]; var b: Beasts = q[2]; s.request(2, "fair", [false])
	var no := func(w: String) -> bool: heard.clear(); b.given.clear(); b.asks.hart = [1, 40.0]; s.request(1, "name_give", ["hart", w]); return b.given.is_empty() and told_(heard, "toast") == [["toast", ["Bö would rather not be a beast", "bad"], 1]]
	for w in ["Bö", "Bo!", "bo.", "Fat Bo", "B\u0308O the 3rd", "Mr.Bó", "Bo's hart"]: ok(no.call(w), "refused: " + w)
	for w in ["Bob", "Bobo", "Elbo", "B o"]: ok(not no.call(w) and b.given.has("hart"), "fine: " + w)
	heard.clear(); s.request(1, "name_set", ["hart", "Big Bo"]); ok(b.given.hart[0] == "B o" and told_(heard, "toast").size() == 1, "nor from the host")
	s.leave(2); ok(no.call("Fat Bo"), "also while they are away"); var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); u.join(1, "A"); var ub: Beasts = u.parts.beasts; ok(ub._wrong("fox", "Fat Bo") == "Bö would rather not be a beast", "and after a save")
	var p := u.join(2, "Bö"); p.fair = false; ok(ub._wrong("fox", "Bo") == "Bö is still loading", "back, and not asked yet: " + ub._wrong("fox", "Bo")); u.request(2, "fair", [true]); ok(ub._wrong("fox", "Bo") == "", "they do not mind any more"); u.leave(2); ok(ub._wrong("fox", "Bo") == "", "nor when they are gone")
	b.take({shuns = 5}); b.take({shuns = [5, "Cy", [], "x".repeat(9000)]}); ok(b._shuns.has("Cy") and b._shuns.size() <= 2, "strange saves: %s" % [b._shuns.size()]); q = eden_(["A", "★"]); s = q[0]; b = q[2]; s.request(2, "fair", [false]); ok(b._wrong("fox", "Star") == "" and b._wrong("fox", "★") != "", "a name without letters")
	# into the next garden, whether they are there or not
	q = eden_(["A", "Bö", "Cy"]); s = q[0]; s.request(2, "fair", [false]); s.request(3, "fair", [false]); s.leave(2); var count: Beasts = s.parts.flood.heir().parts.beasts; ok(count._wrong("fox", "Fat Bo") == "Bö would rather not be a beast" and count._wrong("fox", "Cy") != "", "still so in the next garden")
## While no kind has a name one of them comes to somebody in the open, over real ground, and waits there to be asked. Then no other comes.
func test_beast_first() -> void:
	var q := eden_(["A", "B"], "lamb", 3); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var o: Vector2 = q[4]; for id in all_beasts(b.herd): b.herd.remove(id)
	s.players[2].pos = s.terrain.at(Vector2(-600, 0)); s.players[2].dead = 1e9; s.clock = 0.32; s.parts.land.fix(1.0); p.pos = s.terrain.at(o)
	var by := func() -> Array: return Array(b.herd.near(p.p2(), Data.HERD.name))
	var t := 0.0
	while t < 200.0 and by.call().is_empty(): run(s, 1.0); t += 1.0
	run(s, 6.0); var l: Array = by.call(); ok(t > 50.0 and t < 200.0 and l.size() == 1, "one has come after %.0f s: %s" % [t, l]); if l.is_empty(): return
	var id: int = l[0]; var far := beast_at(b.herd, id).distance_to(o); ok(far > 3.0 and far < 5.0 and b.herd.row(id)[0] != beast("lion"), "%.1f m from them" % far)
	p.moving = true; p.run = true; p.pos = s.terrain.at(o.lerp(beast_at(b.herd, id), 0.6)); run(s, 10.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "somebody who runs up to it does not scare it"); p.run = false; p.moving = false
	s.request(1, "name_ask", [id]); run(s, 10.0); s.request(1, "name_give", [Beasts.KINDS[int(b.herd.row(id)[0])], "Kevin"]); ok(b.given.size() == 1, "it has a name: %s" % [b.given]); run(s, 1.0); ok(not b._meets(p), "nobody is looked for any more"); p.run = true; p.moving = true; run(s, 4.0); ok(beast_at(b.herd, id).distance_to(p.p2()) > 10.0, "and it is as shy as the others"); p.run = false; p.moving = false
	b.given.clear(); ok(b._meets(p), "in the open")
	# who is not to be looked for
	var no := func(what: String, on: Callable, off: Callable) -> void: on.call(); ok(not b._meets(p), what); off.call(); ok(b._meets(p), "after that again: " + what)
	no.call("a raid", func(): s.raid = {t = 9.0}, func(): s.raid = {}); no.call("a question about rest", func(): s.parts.sabbath.phase = "ask", func(): s.parts.sabbath.phase = ""); no.call("fallen", func(): p.dead = 9.0, func(): p.dead = 0.0); no.call("driving", func(): p.vehicle = 9, func(): p.vehicle = 0)
	no.call("on a shoulder", func(): p.on = -2, func(): p.on = 0); no.call("in a room", func(): p.inside = true, func(): p.inside = false); no.call("loading", func(): p.fair = false, func(): p.fair = true); p.fair = false; p.out = true; ok(b._meets(p), "whoever stays out of pranks may name a beast"); p.fair = true; p.out = false
	var g: Games = s.parts.games; no.call("in a game", func(): g.phase = "run"; g.who[1] = {}, func(): g.phase = ""; g.who.clear()); var plague: Plagues = s.parts.plagues; for omen in [true, false]: no.call("a plague, announced: %s" % omen, func(): plague.begin("darkness", omen), func(): plague.finish(false))
## No wild one walks through a crawler, whether it works or stands, and not through one 77 m long.
func test_beast_hulls() -> void:
	for sub in ["behemoth", "leviathan", ""]: for shop in [true, false]:
		var q := eden_(["A"], "ass", 1); var s: Sim = q[0]; var b: Beasts = q[2]; var o: Vector2 = q[4]; for id in all_beasts(b.herd): b.herd.remove(id)
		b.given.ass = ["Bill", "A", 1]; var e := s.spawn("harvester", o, sub); e.hp = 1e6; e.maxhp = 1e6; e.quiet = 1e9; e.dig = shop; var half: Vector2 = Data.GIANTS[sub].half if sub else Data.FRUIT.hulls.harvester; s.players[1].pos = s.terrain.at(o + Vector2(60, 60)); b.tick(0.3)
		var ids := []; for k in 8: ids.append(b.herd.spawn(k, o + Vector2(half.x + 1.0 + k * 0.2, (k - 4) * half.y * 0.25), 1))
		var inside := {}; for i in 200:
			b.tick(0.2); if i < 20: continue
			for id in ids: var d := beast_at(b.herd, id) - o; if b.herd.row(id) and absf(d.x) < half.x and absf(d.y) < half.y: inside[id] = i
		ok(inside.is_empty(), "%s, %s: in its hull %s" % [sub if sub else "harvester", "at work" if shop else "standing", inside])
## What is said of a beast is what the rules do.
func test_beast_words() -> void:
	ok(Data.BEASTS.ass.say.contains(" %d " % Data.HELPS.ass) and Data.BEASTS.hare.say.contains(" %d " % Data.HELPS.hare), "%s, %s" % [Data.BEASTS.ass.say, Data.BEASTS.hare.say]); ok(Data.BEASTS.values().all(func(d): return (d.say % "100% %d Bob").begins_with("100% %d Bob follows you")), "and a name goes in")
func test_tame() -> void:
	var q := eden_(["A", "B"], "lamb", 3); var s: Sim = q[0]; var b: Beasts = q[2]; var id: int = q[3]; var p: Sim.P = s.players[1]; var go := func() -> bool: s.request(1, "tame", [id]); return b.mine.has(1)
	p.pack = {raw_spice = 5}; ok(not go.call(), "it has no name"); b.given.lamb = ["Kevin", "B", 1]; p.pack = {raw_spice = 4}; ok(not go.call() and p.pack.raw_spice == 4, "4 are not enough")
	p.pack = {raw_spice = 5}; p.pos = s.terrain.at(beast_at(b.herd, id) + Vector2(7, 0)); ok(not go.call() and p.pack.raw_spice == 5, "too far"); p.pos = s.terrain.at(beast_at(b.herd, id) + Vector2(3, 0)); p.vehicle = 9; ok(not go.call(), "not from a seat"); p.vehicle = 0
	ok(go.call() and p.pack.is_empty() and s.views.slow_state().parts.beasts.tame == {1: [id, "lamb"]} and told_(q[1], "toast")[-1] == ["toast", [Data.BEASTS.lamb.say % "Kevin", "good"], 1], "tamed: %s" % [s.views.slow_state().parts.beasts])
	p.pack = {raw_spice = 9}; s.request(1, "tame", [id + 1]); ok(b.mine[1] == id and p.pack.raw_spice == 9, "one each"); s.players[2].pos = p.pos; s.players[2].pack = {raw_spice = 9}; s.request(2, "tame", [id]); ok(not b.mine.has(2) and s.players[2].pack.raw_spice == 9, "nobody takes another's")
	var own := func(t: Sim) -> int: var h: NativeHerd = t.parts.beasts.herd; return all_beasts(h).filter(func(i): return h.row(i)[5] == 1.0).size()
	s.leave(1); ok(own.call(s) == 0 and b.mine.is_empty() and b.tame == {A = "lamb"}, "gone with them"); p = s.join(1, "A"); run(s, 1.0); ok(own.call(s) == 1 and beast_at(b.herd, b.mine[1]).distance_to(p.p2()) < 5.0, "back with them, once")
	var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); u.raid_t = 1e9; p = u.join(1, "A"); run(u, 1.0); ok(own.call(u) == 1 and u.parts.beasts.herd.row(u.parts.beasts.mine[1])[0] == beast("lamb"), "and after a save")
	# the night
	b = u.parts.beasts; var bed := Vector2i(20, 20); for x in range(8, 40): if u.fac.can_place("bed", Vector2i(x, 12)) == "": bed = Vector2i(x, 12); break
	var k := u.fac.add("bed", bed, 0); u.beds.A = k.id; p.pos = u.terrain.at(k.center() + Vector2(6, 0)); u.clock = 0.9; run(u, 30.0); var at := beast_at(b.herd, b.mine[1]); ok(at.distance_to(k.center()) < 2.5 and b.herd.row(b.mine[1])[4] == 4.0, "it lies by the bed: %.1f m" % at.distance_to(k.center()))
	u.clock = 0.3; p.pos = u.terrain.at(k.center() + Vector2(14, 0)); run(u, 8.0); ok(beast_at(b.herd, b.mine[1]).distance_to(p.p2()) < 5.0, "up in the morning")
	# who lies dead or sits somewhere is waited for
	id = b.mine[1]; at = beast_at(b.herd, id); p.dead = 50.0; p.pos += Vector3(40, 0, 0); run(u, 5.0); ok(beast_at(b.herd, id).distance_to(at) < 0.1 and b.herd.row(id)[4] == 4.0, "it lies where they fell"); p.dead = 0.0; p.on = 77; ok(not b.afoot(p), "not in a belly"); p.on = -2; u.players[2] = Sim.P.new(); ok(b.afoot(p), "over a friend's shoulder it can come along"); u.players.erase(2); p.on = 0; run(u, 8.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "and comes again")
	u.request(1, "send_off", []); ok(b.mine.is_empty() and b.tame.is_empty() and b.herd.row(id)[5] == 0.0, "wild again")
## A bed in the open for the first of them, and night.
func night_(s: Sim, near: Vector2) -> Factory.B:
	var at := Vector2i((near / 2.0).floor()); while s.fac.at(at) != null: at.x += 1
	var k := s.fac.add("bed", at, 0); s.beds.A = k.id; s.clock = 0.9; return k
func test_errand_night() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, "dove", "Coo"); var o := Data.erg_center(0); for i in 24: var c := Data.erg_center(0) + Vector2.from_angle(i) * i * 4.0; if s.spice.nat.richest(c, 150.0).distance_to(c) > 60.0: o = c; break
	var k := night_(s, o)
	p.pos = s.terrain.at(k.center() + Vector2(5, 0)); run(s, 20.0); var lies := func() -> bool: return b.herd.row(id)[4] == 4.0 and beast_at(b.herd, id).distance_to(s.fac.all[s.beds.A].center()) < 2.5
	ok(lies.call(), "asleep"); var best := s.spice.nat.richest(p.p2(), 150.0); s.request(1, "scout", []); var near := 1e9; for i in 250: s.tick(); near = minf(near, beast_at(b.herd, id).distance_to(best))
	ok(near < 6.0, "it gets up and goes there: %.1f m" % near); run(s, 25.0); ok(lies.call(), "and lies down again: %s" % [b.herd.row(id)])
	# nobody waits for it any more
	run(s, 11.0); s.request(1, "scout", []); run(s, 1.0); p.dead = 30.0; run(s, 2.0); var at := beast_at(b.herd, id); run(s, 8.0); ok(beast_at(b.herd, id).distance_to(at) < 0.1 and at.distance_to(best) > 20.0, "it stays where it is when they fall"); p.dead = 0.0; s.clock = 0.4; p.pos = s.terrain.at(k.center() + Vector2(5, 0)); near = 1e9
	run(s, 6.0); for i in 100: s.tick(); near = minf(near, beast_at(b.herd, id).distance_to(p.p2()))
	ok(near < 5.0 and beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "and with them afterwards")
	# the fox, abed when its time comes
	q = eden_(["A"]); s = q[0]; b = q[2]; p = s.players[1]; id = own_(s, 1, "fox", "Todd"); k = night_(s, q[4]); p.pos = s.terrain.at(k.center() + Vector2(5, 0)); run(s, 20.0); b._found.A = 291.0; var far := 0.0; for i in 100: s.tick(); far = maxf(far, beast_at(b.herd, id).distance_to(k.center()))
	ok(far > 15.0 and p.load() > 0, "it runs %.1f m ahead and finds something" % far)
## Lion and lamb stay with whoever defends the base at night.
func test_raid_night() -> void:
	for kind in ["lion", "lamb"]:
		var q := eden_(["A"], "hart", 3); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, kind, "Leo"); var k := night_(s, q[4]); p.pos = s.terrain.at(k.center() + Vector2(10, 0)); run(s, 20.0); ok(b.herd.row(id)[4] == 4.0 and beast_at(b.herd, id).distance_to(k.center()) < 2.5, "%s sleeps" % kind)
		s.raid = {house = 0, state = "warn", t = 1e9, ang = 0.0, budget = 1.0, lost = 0}; run(s, 6.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 4.0, "%s is up: %.1f m" % [kind, beast_at(b.herd, id).distance_to(p.p2())]); var lying := all_beasts(b.herd).filter(func(i): return b.herd.row(i)[4] == 4.0); ok(lying.is_empty(), "nobody lies down: %d do" % lying.size())
		p.dead = 1e3; run(s, 2.0); ok(b.herd.row(id)[4] == 0.0, "nor beside the fallen"); p.dead = 0.0; s.raid = {}; run(s, 12.0); ok(b.herd.row(id)[4] == 4.0 and beast_at(b.herd, id).distance_to(k.center()) < 2.5, "%s lies down again" % kind)
## Beside somebody who kneels with the price in the pack, a wild one that has a name stands still. It goes on when they get up.
func test_beast_waits() -> void:
	var q := eden_(["A"], "hare", 1); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; b.given.hare = ["Hop", "A", 1]; var id := [0]
	var walk := func(sec: float) -> float:
		var from := beast_at(b.herd, id[0]); for i in roundi(sec * 10.0): p.stamp = s.time; s.tick()
		return from.distance_to(beast_at(b.herd, id[0]))
	var near := func() -> void: s.request(1, "send_off", []); id[0] = b.bring("hare", p.p2() + Vector2(0, 1.5), 1)
	for how in [["kneels", 15, 5, true, true], ["stands", 0, 5, true, false], ["has too little", 15, 4, true, false], ["it has no name", 15, 5, false, false]]:
		near.call(); p.anim = how[1]; p.pack = {raw_spice = how[2]}; b.given = {hare = ["Hop", "A", 1]} if how[3] else {}; var m: float = walk.call(3.0); ok((m < 0.05) == how[4], "%s: %.2f m" % [how[0], m])
	near.call(); p.anim = 15; p.pack = {raw_spice = 5}; b.given.hare = ["Hop", "A", 1]; walk.call(4.0); s.request(1, "tame", [id[0]]); ok(b.mine.get(1) == id[0], "and is theirs"); p.anim = 0; near.call(); p.pack = {raw_spice = 5}; p.anim = 15; walk.call(1.0); p.anim = 0; ok(walk.call(3.0) > 1.0, "up again: it goes on")
	ok(Beasts.many("Kevin") == "Kevins" and Beasts.many("José") == "Josés" and Beasts.many("צבי") == "צבי" and Beasts.many("") == "", "an s after our letters")
## Golden tracks and beasts: they walk over the track as over a stream and never stand on one for long. Out of the way of a chariot they step
## aside, wild or tame, and nobody throws them. Whoever sits on one leaves their beast where it is.
func test_beast_chariot() -> void:
	var q := line(["A", "B"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; var b: Beasts = s.parts.beasts; ok(id > 0, "a chariot"); if not id: return
	s.storm_t = 1e9; s.rogue_t = 1e9; s.request(1, "chariot_orders", [id, [[q[5].id, 2, 5], [q[4].id, 2, 5]]]); var most := 0.0; var below := 0; var met := 0; var p: Sim.P = s.players[1]; s.players[2].pos = s.terrain.at(Vector2(600, 600)); p.pack = {}
	b.open(); var pet := b.bring("ass", Vector2(56, 81), 1); b.given.ass = ["Bill", "A", 1]; p.pos = s.terrain.at(Vector2(56, 83)); p.pack = {raw_spice = 5}; s.request(1, "tame", [pet]); ok(b.mine.get(1) == pet, "somebody's ass on the track")
	var i := 0; for t in 600:
		var place := Vector2(48 + i * 3, 81); if t > i * 60 and place.distance_to(s.ents[id].pos) > 25.0: b.herd.spawn(i % 8, place, 1); i += 1
		p.stamp = s.time; s.tick(); var e: Sim.Ent = s.ents[id]; if absf(e.hopper) < 0.5: continue
		most = maxf(most, absf(e.hopper)); for count in c.of(id).carts + 1: var car: Vector3 = s.fac.rails.car(id, count); for one in b.herd.near(Vector2(car.x, car.y), 9.0): met += 1; below += int(beast_at(b.herd, one).distance_to(Vector2(car.x, car.y)) < 1.4)
	ok(most > 5.0 and met > 20 and below == 0, "%.1f m/s, near %d times, under it %d times" % [most, met, below]); ok(b.mine.get(1) == pet, "still theirs")
	p.pos = s.terrain.at(Vector2(56, 74)); run(s, 5.0); var from := beast_at(b.herd, pet); ok(from.y < 80.0, "over the track to them: %s" % from); while absf(s.ents[id].hopper) > 0.0: s.tick()
	p.pos = s.terrain.at(s.ents[id].pos + Vector2(0, 2)); run(s, 3.0); s.request(1, "chariot_ride", [id, 0]); ok(p.on == id, "aboard"); from = beast_at(b.herd, pet); run(s, 5.0); ok(beast_at(b.herd, pet).distance_to(from) < 4.0 and p.p2().distance_to(from) > 8.0, "it waits: %.1f m, %.1f m" % [beast_at(b.herd, pet).distance_to(from), p.p2().distance_to(from)])
## Built upon, or with another bed: it does not stay where it was.
func test_beast_moves() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, "lamb", "Kevin"); run(s, 4.0); var at := beast_at(b.herd, id); p.moving = false
	s.fac.add("smelter", Vector2i((at / 2.0).floor()), 0); run(s, 0.5); var on := beast_at(b.herd, id); ok(s.fac.nat.id_at(int(floorf(on.x / 2.0)), int(floorf(on.y / 2.0))) == 0 and on.distance_to(at) < 8.0, "out of the machine at once: %s, %s" % [at, on])
	var k := night_(s, p.p2() + Vector2(0, 14)); run(s, 15.0); ok(beast_at(b.herd, id).distance_to(k.center()) < 2.5, "by the bed"); var l := night_(s, k.center() + Vector2(14, 0)); run(s, 15.0); on = beast_at(b.herd, id); ok(l.id != k.id and on.distance_to(l.center()) < 2.5, "by the new one the same night: %.1f m" % on.distance_to(l.center()))
	s.fac.add("crate", Vector2i((on / 2.0).floor()), 0); run(s, 4.0); at = beast_at(b.herd, id); ok(at.distance_to(on) > 0.5 and at.distance_to(l.center()) < 2.5 and b.herd.row(id)[4] == 4.0, "on another side of it: %.1f m" % at.distance_to(l.center()))
# ---------------------------------------------------------------- beasts on the day of rest
## Works rest, so the fox does not search, and afterwards it goes on where it was. The beasts themselves live on, and one may be named and tamed.
func test_beast_sabbath() -> void:
	var q := eden_(["A", "B"]); var s: Sim = q[0]; var b: Beasts = q[2]; var heard: Array = q[1]; var p: Sim.P = s.players[1]; var fox := own_(s, 1, "fox", "Todd"); own_(s, 2, "ass", "Bill"); s.raid_t = 1e9; b._found.A = 299.0
	s.parts.sabbath.begin(); heard.clear(); var wild := all_beasts(b.herd).filter(func(i): return b.herd.row(i)[5] == 0.0); var from := {}; for i in wild: from[i] = beast_at(b.herd, i)
	run(s, 60.0); ok(b._found.A == 299.0 and p.pack.is_empty() and told_(heard, "toast").is_empty(), "the fox rests, too: %s %s" % [b._found, p.pack]); ok(s.pack_max(s.players[2]) == 180, "and the ass carries what it carried")
	ok(wild.any(func(i): return b.herd.row(i) and beast_at(b.herd, i).distance_to(from[i]) > 2.0), "the others walk and graze"); p.pos += Vector3(20, 0, 0); run(s, 6.0); ok(beast_at(b.herd, fox).distance_to(p.p2()) < 6.0, "and their own come along")
	var one := b.bring("lamb", s.players[2].p2() + Vector2(0, 2), 1); s.request(2, "send_off", []); s.request(2, "name_ask", [one]); s.request(2, "name_give", ["lamb", "Kevin"]); s.players[2].pack = {raw_spice = 5}; s.request(2, "tame", [one]); ok(b.given.lamb[0] == "Kevin" and b.tame.B == "lamb", "named and tamed on the seventh day: %s" % [b.tame])
	s.parts.sabbath.finish(true); run(s, 3.0); ok(p.load() >= 3, "after the rest it finds what it was about to find: %s" % [p.pack])
## Who plays has nothing from their beast, and it says nothing about them: it waits where they left it, until they stand there again.
func test_beast_games() -> void:
	for g: String in ["race", "derby", "hide"]:
		var s := seventh(3); s.storm_t = 1e9; s.raid_t = 1e9; var b: Beasts = s.parts.beasts; b.open(); var o := open_ground(s, Vector2(200, 0), 30.0); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(o + Vector2(p.peer * 2, 0))
		var hart := own_(s, 1, "hart", "Bucky"); own_(s, 2, "lamb", "Kevin"); var wild := b.bring("ass", s.players[3].p2() + Vector2(0, 2), 1); run(s, 3.0); s.request(3, "name_ask", [wild]); ok(b.asks.has("ass"), "C is finding a name")
		var was := {}; for q in b.mine: was[q] = beast_at(b.herd, b.mine[q])
		var at := places_(s); var games := play(s, g); ok(b.asks.is_empty(), g + ": the field is gone"); run(s, 3.0); ok(s.players[1].p2().distance_to(o) > 60.0, "far away"); ok(b.mine.keys().all(func(q): return beast_at(b.herd, b.mine[q]).distance_to(was[q]) < 4.0), "%s: they wait where they were" % g)
		var p: Sim.P = s.players[1]; ok(not b.afoot(p) and b._scares().size() % 3 == 0, "nobody is on foot there")
		if g == "race": var l := Array(b._scares()); var reach := range(2, l.size(), 3).map(func(i): return l[i]).filter(func(x): return x != Data.FRUIT.hulls.wreck.y + Data.FEARS.hull); ok(reach.size() > 0 and reach.all(func(x): return x == Data.FEARS.wheels), "a young serpent is no more than a wheel: %s" % [l])
		if g == "hide":
			var three: Sim.P = s.players[3]; s.request(1, "send_off", []); wild = b.bring("fox", p.p2(), 1); s.request(1, "name_ask", [wild]); ok(not b.asks.has("fox"), "nobody asks for a name"); b.asks.fox = [1, 30.0]; s.request(1, "name_give", ["fox", "Todd"]); ok(not b.given.has("fox"), "nor gives one")
			b.asks.clear(); b.given.fox = ["Todd", "A", 1]; p.pack = {raw_spice = 5}; s.request(1, "tame", [wild]); ok(not b.mine.has(1) and p.pack.raw_spice == 5, "nobody tames"); var hulls := b._scares(); three.run = true; three.moving = true; ok(b._scares() == hulls, "nor does a herd that runs away tell where they run")
		games._over([]); run(s, 6.0); over_(s, at, g); for q in b.mine: ok(beast_at(b.herd, b.mine[q]).distance_to(s.players[q].p2()) < 6.0, "%s: with their people again" % g)
		ok(b.mine.get(1) == hart or g == "hide", "the same one")
## Each of them does what it is said to, and no more.
func test_help_pack() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var p: Sim.P = s.players[1]; ok(s.pack_max(p) == Data.PACK, "120 for all"); own_(s, 1, "ass", "Bill"); ok(s.pack_max(p) == 180, "180 with an ass"); var fe: int = s.storage.ore_fe
	p.pos = s.terrain.at(s.home() + Vector2(0, 6)); s.request(1, "withdraw", ["ore_fe", 170]); ok(p.load() == 170 and s.storage.ore_fe == fe - 170, "carries 170: %d" % p.load()); s.request(1, "send_off", []); ok(s.pack_max(p) == 120 and p.load() == 170, "nothing falls out"); s.request(1, "withdraw", ["ore_fe", 10]); ok(p.load() == 170 and s.storage.ore_fe == fe - 170, "nothing more goes in")
func test_help_lamb() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; own_(s, 1, "lamb", "Kevin"); run(s, 3.0); p.hp = 50.0; p.hurt_t = 1e4; s.parts.land.fix(0.0); p.land = 0.0
	var had := p.hp; run(s, 10.0); ok(absf(p.hp - had - 30.0) < 2.0, "mends at rest: %.1f" % p.hp); p.moving = true; had = p.hp; run(s, 10.0); ok(absf(p.hp - had) < 0.1, "not while walking: %.1f" % p.hp)
	p.moving = false; p.hp = 99.0; run(s, 5.0); ok(p.hp == Data.PLAYER_HP, "to the full"); b.herd.remove(b.mine[1]); p.hp = 50.0; run(s, 5.0); ok(p.hp == 50.0, "nor from afar")
func test_help_fox() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; var heard: Array = q[1]; var p: Sim.P = s.players[1]; own_(s, 1, "fox", "Todd"); s.level = 2; heard.clear(); var where: Vector3 = p.pos; var got := []
	for i in 15010: p.hp = 100.0; s.tick(); if p.pack: got.append(p.pack.duplicate()); p.pack = {}
	ok(got.size() == 5 and got.all(func(x): return x in [{ore_fe = 3}, {ore_cu = 3}, {gear = 19}]), "five finds in 1500 s: %s" % [got]); ok(told_(heard, "toast").filter(func(x): return x[1][0].begins_with("Todd brought ")).size() == 5, "and says so")
	p.pack = {plate = 119}; for i in 3010: s.tick()
	ok(p.load() == 120, "no more than fits: %s" % [p.pack]); b.given.clear(); p.pack = {}; heard.clear(); b._found.A = 299.0; run(s, 2.0); ok(told_(heard, "toast").any(func(x): return x[1][0].begins_with("Your beast brought ")), "without a name, too: %s" % [told_(heard, "toast")]); b.given.fox = ["Todd", "A", 1]; p.pack = {}; p.pos = s.terrain.at(Vector2(0, 40)); for i in 4000: s.tick()
	ok(p.pack.is_empty(), "nothing at home"); p.pos = where; b._found.A = 200.0; var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(is_equal_approx(u.parts.beasts._found.A, 200.0), "it goes on where it was")
func test_help_dove() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var heard: Array = q[1]; var b: Beasts = q[2]; var p: Sim.P = s.players[1]; var id := own_(s, 1, "dove", "Coo"); var o := Data.erg_center(0); p.pos = s.terrain.at(o + Vector2(20, 10)); var am := s.spice.nat.amounts()
	var best := Vector2.INF; var most := 0.0; for i in 65536: var c := SpiceField.center(i); if am[i] > most and c.distance_to(p.p2()) <= 150.0 and s.claims[s.spice.erg_at(c)]: most = am[i]; best = c
	run(s, 1.0); heard.clear(); s.request(1, "scout", []); var l := told_(heard, "scouted"); ok(l.size() == 1 and l[0][2] == 1 and s.spice.amount_at(l[0][1][0]) >= most * 0.999, "the richest: %s, %s is it" % [l, best]); s.request(1, "scout", []); ok(told_(heard, "scouted").size() == 1, "not twice at once")
	run(s, best.distance_to(p.p2()) / 11.0 + 3.0); ok(beast_at(b.herd, id).distance_to(best) < 6.0, "it is there: %.1f m" % beast_at(b.herd, id).distance_to(best)); run(s, 25.0); ok(beast_at(b.herd, id).distance_to(p.p2()) < 5.0, "and back: %.1f m" % beast_at(b.herd, id).distance_to(p.p2()))
	p.pos = s.terrain.at(Vector2(0, 0)); var far := s.spice.nat.richest(Vector2.ZERO, 5.0); heard.clear(); s.request(1, "scout", []); ok(not far.is_finite() and told_(heard, "scouted").size() == 1, "an answer always"); var c0 := s.claims.duplicate(); c0.fill(false); s.spice.set_claims(c0); ok(not s.spice.nat.richest(o, 150.0).is_finite(), "nothing on fields that are not ours")
## Something serpents hear, always in one place.
class Loud_ extends Part:
	var at := Vector2.ZERO
	func noises() -> Array: return [[at, 1e4, 0]]
func test_help_raven() -> void:
	var q := eden_(["A"], "raven", 1); var s: Sim = q[0]; var heard: Array = q[1]; var p: Sim.P = s.players[1]; own_(s, 1, "raven", "SERPENT"); var o := Data.erg_center(0); p.pos = s.terrain.at(o); var loud := Loud_.new(); loud.at = o; s.add_part("loud", loud); run(s, 1.0); heard.clear()
	var e := s.serpents.spawn_worm(o, false, true); var cried := -1.0; var rose := -1.0
	for i in 900:
		p.hp = 100.0; s.tick(); if cried < 0.0 and told_(heard, "toast").any(func(x): return "cries out" in x[1][0]): cried = s.time
		if e.state == "emerge": rose = s.time; break
	ok(cried > 0.0 and rose - cried > 6.9 and rose - cried < 9.1, "%.1f s before it is there" % (rose - cried)); ok(told_(heard, "toast").filter(func(x): return "cries out" in x[1][0]) == [["toast", ["SERPENT cries out. A serpent is under you", "bad"], 1]] and told_(heard, "fx").filter(func(x): return x[1][0] == "raven").size() == 1, "once")
	s.ents.erase(e.id); loud.at = o + Vector2(-200, 0); s.serpents.spawn_worm(loud.at); heard.clear(); run(s, 40.0); ok(told_(heard, "toast").all(func(x): return not "cries out" in x[1][0]), "not for one far away")
func test_help_hare() -> void:
	for called in ["Ears", "Mr. Ears", "a \"b\" c"]:
		var setup := eden_(["A"]); var world: Sim = setup[0]; var heard_here: Array = setup[1]; own_(world, 1, "hare", called); world.level = 3; world.rep[1] = -30.0; world.parts.wrath.full_of[1] = 1000.0; world.raid_t = 100.0; heard_here.clear(); var at := []; var t0 := world.time
		for i in 1300: world.tick(); at.append_array(told_(heard_here, "toast").filter(func(x): return "pricks up" in x[1][0]).map(func(x): return [world.time - t0, x])); heard_here.clear()
		ok(at.size() == 1 and absf(at[0][0] - 40.0) < 2.0, "a minute before the raid, once: %s" % [at]); ok(not world.raid.is_empty(), "there it is"); if at.size() == 1: ok(at[0][1] == ["toast", [called + " pricks up its ears. Raid in 60 s", "bad"], 1], "whole on screen, whatever the name: %s" % [at])
	# in the darkness nobody comes, and what is left of the time is told when it is light again
	var q := eden_(["A"]); var s: Sim = q[0]; var told: Array = q[1]; own_(s, 1, "hare", "Hop"); s.level = 4; var heard := func() -> Array: var l := told_(told, "toast").filter(func(x): return "pricks up" in x[1][0]).map(func(x): return x[1][0].get_slice("Raid in ", 1)); told.clear(); return l
	s.rep[1] = -30.0; s.parts.wrath.coming = 1; s.raid_t = 25.0; told.clear(); run(s, 1.5); var first: Array = heard.call(); ok(first.size() == 1 and int(first[0]) in [24, 25], "tamed late: %s" % [first])
	s.parts.plagues.begin("darkness"); run(s, 60.0); ok(heard.call().is_empty() and s.raid.is_empty(), "no raid in the darkness, and no word of one"); s.parts.plagues.finish(true); run(s, 1.5); var then: Array = heard.call(); ok(then.size() == 1 and int(then[0]) in range(20, 25), "then with the seconds that are left: %s" % [then])
## Wild ones keep away from the locusts, theirs stay beside them.
func test_beast_locusts() -> void:
	for swarm in [false, true]:
		var q := eden_(["A"], "ass", 4); var s: Sim = q[0]; var b: Beasts = q[2]; var o: Vector2 = q[4]; s.parts.land.fix(1.0); s.clock = 0.4; s.level = 4; s.raid_t = 1e9; var dog := own_(s, 1, "hare", "Hop"); var wild := all_beasts(b.herd).filter(func(id): return id != dog)
		if swarm: s.parts.plagues.begin("locusts"); s.parts.plagues._fly(o, o)
		run(s, 12.0); var far: Array = wild.filter(func(id): return b.herd.row(id)).map(func(id): return roundi(beast_at(b.herd, id).distance_to(o))); ok(far.size() == 4 and (far.min() >= Data.PLAGUE.locusts.wide if swarm else far.min() < 12), "swarm %s: metres from its middle %s" % [swarm, far]); ok(beast_at(b.herd, dog).distance_to(s.players[1].p2()) < 8.0, "the tame one stays")
func test_help_lion() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var p: Sim.P = s.players[1]; var foes := func(_lion: bool) -> Dictionary:
		var hits := {}; var L := []; for i in 5: var enemy := s.spawn("enemy", p.p2() + Vector2.from_angle(i * TAU / 5.0) * 5.0, "raider"); enemy.state = "walk"; enemy.maxhp = 1e6; enemy.hp = 1e6; L.append(enemy)
		var was := {}
		for i in 90:
			s.tick(); p.hp = 100.0
			for e: Sim.Ent in L:
				if e.state != was.get(e.id, "walk"): hits.get_or_add(e.id, []).append(e.state)
				was[e.id] = e.state
		for e: Sim.Ent in L: s.ents.erase(e.id)
		return hits
	var all: Dictionary = foes.call(false); ok(all.size() == 5 and all.values().all(func(x): return x[0] == "wind"), "they strike at once: %s" % [all]); own_(s, 1, "lion", "Leo"); run(s, 2.0); q[1].clear(); all = foes.call(true)
	ok(all.size() == 5 and all.values().all(func(x): return x[0] == "stagger" and x.count("stagger") == 1 and x.has("wind")), "each loses its first blow and no other: %s" % [all]); var count := told_(q[1], "fx").filter(func(x): return x[1][0] == "lion").size(); ok(count >= 1 and count <= 3, "it roars %d times" % count)
	run(s, 2.0); ok(s.parts.beasts.shy.is_empty(), "forgotten"); p.pos = s.terrain.at(p.p2() + Vector2(0, 14)); s.parts.beasts.herd.remove(s.parts.beasts.mine[1]); all = foes.call(true); ok(all.values().all(func(x): return x[0] == "wind"), "not without it")
	# at a building it is the same
	s.request(1, "send_off", []); own_(s, 1, "lion", "Leo"); var o := p.p2() + Vector2(0, 7); var w := s.fac.add("crate", Vector2i((o / 2.0).floor()) + Vector2i(1, 0), 0); w.hp = 1e6; var e := s.spawn("enemy", w.center() - Vector2(1.6, 0), "saboteur"); e.hp = 1e6; e.maxhp = 1e6; e.state = "walk"; var seen := []; var hp0: float = w.hp
	for i in 80: s.tick(); p.hp = 100.0; if seen.is_empty() or seen[-1] != e.state: seen.append(e.state)
	ok(seen.find("stagger") >= 0 and seen.find("wind") > seen.find("stagger") and seen.count("stagger") == 1 and e.dist < 0.5, "nor the first blow at a building: %s" % [seen]); ok(w.hp < hp0, "the second lands")
## A packet by hand, see `row` in native/src/herd.rs. l: [id, kind, x, z, yaw, gait, height] each.
func told_herd_(ms: int, l: Array) -> PackedByteArray:
	var b := PackedByteArray(); b.resize(4 + l.size() * 10); b.encode_u32(0, ms & 0xffffffff)
	for i in l.size(): var r: Array = l[i]; var o := 4 + i * 10; b.encode_u16(o, r[0]); b[o + 2] = r[1]; b.encode_u16(o + 3, roundi((r[2] + 1024.0) * 32.0)); b.encode_u16(o + 5, roundi((r[3] + 1024.0) * 32.0)); b[o + 7] = posmod(roundi(r[4] / TAU * 256.0), 256); b[o + 8] = r[5]; b[o + 9] = roundi(r[6] * 10.0)
	return b
## What a player sees of the beasts: they walk smoothly however unevenly they are told of, a quarter of a second late, also while the host's clock turns over.
func test_herd_view() -> void:
	var ground := Terrain.new(5); var land := ground.nat; var v := NativeHerdView.new(); seed(9); var dt := 1.0 / 60.0; var from := 4294967296 - 3000; var o := Data.erg_center(0); var now := 0.0; var due := []; var most := 0.0; var late := Vector2(9, 0); var was := Vector2.INF; var turned := 0.0; var legs := 0.0; var phase := -1.0
	for i in 60: due.append([i * 0.2 + randf() * 0.06, i * 0.2])
	for f in 600:
		now += dt; while due and due[0][0] <= now: var t: float = due.pop_front()[1]; v.heard(told_herd_(from + roundi(t * 1000.0), [[7, 1, o.x + 1.2 * t, o.y, -PI / 2.0, 2, 0.0], [9, 4, o.x, o.y + 5.0, 0.0, 5, 6.0]] if t < 8.0 else [[7, 1, o.x + 1.2 * t, o.y, -PI / 2.0, 2, 0.0]]))
		var bits := v.step(dt, land); var s := v.seen(); if now < 1.5: continue
		ok(s.size() == (12 if now < 8.3 else (s.size() if now < 9.4 else 6)) and bits == (18 if s.size() == 12 else 2), "who is there after %.2f s: %s, %d" % [now, s, bits]); var at := Vector2(s[2], s[4]); var by := now - (at.x - o.x) / 1.2; late = Vector2(minf(late.x, by), maxf(late.y, by))
		if was.is_finite(): most = maxf(most, was.distance_to(at)); ok(at.x >= was.x, "never back")
		was = at; ok(s[0] == 7.0 and s[1] == 1.0 and s[5] == 0.0 and absf(s[3] - land.height(at.x, at.y)) < 0.25, "on the ground"); var c := v.buffer(1).slice(0, 16); var q := fposmod(c[12], 1.0)
		if phase >= 0.0: turned += fposmod(q - phase, 1.0)
		phase = q; legs = c[13]; if s.size() == 12: ok(absf(s[9] - land.height(s[8], s[10]) - 6.0) < 0.2 and v.buffer(4)[15] > 1.95, "a bird in the air: %s" % [s])
	ok(most < 0.05, "no jumps: %.3f m" % most); ok(late.x > 0.2 and late.y < 0.35, "%.2f to %.2f s behind" % [late.x, late.y]); ok(legs > 0.4 and legs < 0.8 and turned > 5.0 and turned < 25.0, "legs swing %.2f, %.1f steps in 8.5 s" % [legs, turned])
	for f in 130: v.step(dt, land)
	ok(v.seen().is_empty() and v.step(dt, land) == 0, "nobody told of it: gone")
## A line that says nothing for a second: whoever ran runs on a little, and then catches up without a leap, also when it turned away meanwhile.
func test_herd_gap() -> void:
	var ground := Terrain.new(5); var land := ground.nat; var o := Data.erg_center(0); var dt := 1.0 / 60.0
	for turn in [0.0, 1.6]: for gap in [0.5, 0.8, 1.0, 1.4]:
		var v := NativeHerdView.new(); var now := 0.0; var next := 0.0; var most := 0.0; var was := Vector2.INF; var far := 0.0; var calm := 0.0
		var at := func(t: float) -> Vector2: return o + Vector2(minf(t, 3.0) * 9.0, 0) + Vector2(9, 0).rotated(turn) * maxf(t - 3.0, 0.0)
		for f in 420:
			now += dt; if now >= next: next += 0.2; if now < 3.0 or now > 3.0 + gap: var c: Vector2 = at.call(now); v.heard(told_herd_(roundi(now * 1000.0) + 5000, [[7, 0, c.x, c.y, -PI / 2.0 - (turn if now > 3.0 else 0.0), 3, 0.0]]))
			v.step(dt, land); var s := v.seen(); if now < 1.5: continue
			ok(s.size() == 6, "still there"); if s.is_empty(): break
			var q := Vector2(s[2], s[4]); if was.is_finite(): most = maxf(most, was.distance_to(q)); if now > 3.0 and now < 3.3: calm = maxf(calm, was.distance_to(q))
			was = q; far = q.distance_to(at.call(now - 0.25))
		ok(most < 0.55 and far < 0.6 and calm > 0.1, "%.1f s, turned %.1f: %.2f m in a frame, %.2f m off in the end" % [gap, turn, most, far])
## Poses take their time, wherever they come from. Whoever is set down somewhere else does not slide there.
func test_herd_pose() -> void:
	var c := func(q: NativeHerdView) -> PackedFloat32Array: return q.buffer(7).slice(12, 16)
	var ground := Terrain.new(5); var land := ground.nat; var v := NativeHerdView.new(); var o := Data.erg_center(0); var t := 0.0; var last := PackedFloat32Array(); var most := 0.0; var gaits := [0, 1, 3, 4, 0, 4, 3]; var seen := {}; var x0 := 0.0; v.twos = 0.0
	for g in gaits.size():
		for i in 10:
			var x: float = 40.0 if g == 4 else 0.0; t += 0.2; v.heard(told_herd_(roundi(t * 1000.0), [[3, 7 | 128, o.x + x, o.y, 0.0, gaits[g], 0.0]])); for f in 12:
				v.step(1.0 / 60.0, land); var count: PackedFloat32Array = c.call(v); var at := v.seen(); if at.is_empty(): continue
				if last and absf(at[2] - x0) < 1.0: for k in range(1, 4): most = maxf(most, absf(count[k] - last[k]))
				last = count; x0 = at[2]; if t > 1.0: ok(minf(absf(at[2] - o.x), absf(at[2] - o.x - 40.0)) < 0.1, "here or there, never between: %.1f" % (at[2] - o.x))
		seen[g] = last
	ok(most < 0.11 and most > 0.03, "%.3f of a pose in a frame" % most); ok(seen[0][2] == 0.0 and seen[1][2] > 0.9 and seen[3][3] == 1.0 and seen[4][3] == 0.0 and seen[6][3] == 0.0, "each is reached: %s" % [seen]); ok(v.seen()[5] == 1.0, "somebody's")
	var many := []; for i in 36: many.append([i + 10, i % 8, o.x + i * 3.0, o.y, 0.0, 2, 0.0])
	for i in 5: v.heard(told_herd_(20000 + i * 200, many)); v.step(0.2, land)
	var us := Time.get_ticks_usec(); for i in 200: v.step(0.001, land)
	var ms := (Time.get_ticks_usec() - us) / 200000.0; ok(v.seen().size() == 36 * 6 and ms < 0.1, "36 of them: %.4f ms" % ms); print("  tick of 36 beasts shown %.4f ms" % ms)
	for bad: PackedByteArray in [PackedByteArray(), PackedByteArray([1, 2, 3]), told_herd_(30000, [[1, 200, 0, 0, 0, 77, 0]]), told_herd_(30200, [[1, 99, 0, 0, 0, 2, 0]]).slice(0, 9)]: v.heard(bad); v.step(0.02, land)
	ok(v.seen().size() % 6 == 0, "nonsense does no harm")
## What is told to those who join is theirs: the host's own client shows a name early, and the rules must not have it from there.
func test_name_own() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var b: Beasts = q[2]; b.given.hart = ["Bucky", "A", 1]; var d := b.hello(s.players[1]); ok(d.names == b.given, "told"); d.names.lamb = ["Kevin", "A", 1]; d.names.hart[0] = "Nobody"; ok(b.given == {hart = ["Bucky", "A", 1]}, "a copy: %s" % [b.given])
