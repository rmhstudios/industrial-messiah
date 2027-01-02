extends "res://tests/rules_spec.gd"
## The tree and its fruit.

## The tree whose fruit gives and curses.
const NOPLACE := Vector2.INF
func eater(seed_ := 5) -> Sim:
	var s := Sim.new(seed_); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.join(1, "A"); s.join(2, "B"); var f: Fruit = s.parts.fruit; for p: Sim.P in s.players.values(): p.pos = s.terrain.at(f.at + Vector2(4, 0))
	return s
func test_fruit() -> void:
	var s := eater(); var t := eater(); var f: Fruit = s.parts.fruit; ok(f.at.is_finite() and f.hang.is_empty() and s.views.slow_state().parts.fruit.hang == [], "a tree without fruit"); var told := Probe_.new(); s.add_part("probe", told)
	s.happen("rank", "", [1]); t.happen("rank", "", [1]); ok(f.hang.size() == 3 and f.hang[2] == 1 and ["ripe", "", [f.hang[0]]] in told.told, "a rank ripens one: %s" % [f.hang]); ok(t.parts.fruit.hang == f.hang and t.parts.fruit.at == f.at, "the same in every world of this seed")
	var had := f.hang; s.happen("rank", "", [2]); ok(f.hang[2] == 2 and f.hang != had, "the next replaces it"); ok(s.views.slow_state().parts.fruit.hang == [f.hang[0], 2] and s.views.welcome(1).parts.fruit.hang == [f.hang[0], 2] and not str(s.views.slow_state().parts.fruit).contains(f.hang[1]), "nobody is told the curse")
	var rng := RandomNumberGenerator.new(); rng.seed = 1; var seen := {}; for i in 2000: var q := Fruit.draw(rng, {}); seen[q[0]] = true; seen[q[1]] = true; if Data.FRUIT.never.any(func(count): return count[0] == q[0] and count[1] == q[1]): ok(false, "%s cancels itself" % [q])
	for k in Data.FRUIT.gifts.keys() + Data.FRUIT.curses.keys(): ok(seen.has(k), "%s is drawn" % k)
	var all := {}; for k in Data.FRUIT.gifts: all[k] = 2
	# like a shuffled pack: none a second time before every one has come once
	for turn in 60:
		var got := {}; for i in 16:
			var q := Fruit.draw(rng, got); if q.is_empty() or got.get(q[0], 0) != (0 if i < 8 else 1): ok(false, "fruit %d of pack %d: %s after %s" % [i + 1, turn, q, got]); break
			got[q[0]] = got.get(q[0], 0) + 1
	var odd := {}; for i in 200: odd[Fruit.draw(rng, {dominion = 2, increase = 1, lightness = 1, husbandry = 1, abundance = 1, fruitfulness = 1})[0]] = true
	ok(odd.keys().size() == 2 and odd.has("discernment") and odd.has("understanding"), "an older save with uneven counts gets first what it never had: %s" % [odd.keys()]); var last := {}; for k in all: last[k] = 2 if k != "abundance" else 1
	for i in 50: var q := Fruit.draw(rng, last); if q[0] != "abundance" or q[1] == "dust": ok(false, "the last one: %s" % [q])
	var old := eater(); var o: Fruit = old.parts.fruit; o.take({at = o.at, eaten = {dominion = 1}, hang = ["dominion", "toil", 3]}); ok(o.hang.size() == 3, "what an older save has hanging stays, though it would not be drawn now"); old.request(1, "bite", [3]); ok(o.eaten == {dominion = 2}, "and is eaten: %s" % [o.eaten]); old.happen("rank", "", [4]); ok(o.hang.size() == 3 and o.hang[0] != "dominion", "and the next comes")
	ok(Fruit.draw(rng, all) == [], "nothing is left to give"); for i in range(1, 17): t.happen("rank", "", [i]); t.request(1, "bite", [i])
	ok(t.parts.fruit.eaten == all, "sixteen ranks give every gift twice: %s" % t.parts.fruit.eaten); t.happen("rank", "", [17]); ok(t.parts.fruit.hang == [], "and the seventeenth none"); ok(not t.parts.fruit.give("dominion"), "no gift a third time")
	for k in Data.FRUIT.gifts: var got_: Dictionary = Data.FRUIT.gifts[k]; ok(got_.key in Data.MODS and not (got_.say % roundi(absf(got_.gain) * 100.0)).contains("%d"), k + " changes something and says how much")
	for k in Data.FRUIT.curses: for m in Data.FRUIT.curses[k].mods: ok(m in Data.MODS, k + " changes something")
	var was: Dictionary = s.views.slow_state().parts.fruit.eaten; s.parts.fruit.give("husbandry"); ok(was.is_empty(), "what was told does not change afterwards")
	var u := eater(); var g: Fruit = u.parts.fruit; g.hang = ["dominion", "toil", 1]; ok(g.give("dominion") and not g.give("dominion") and g.eaten.dominion == 1, "the one that hangs is spoken for"); ok(g.give("increase") and is_equal_approx(u._cap, Data.BARE_CAP * 1.2) and g.curses.is_empty() and not g.give("manna"), "given without a curse, and the stores hold more at once")
## A world that has its ranks behind it when the tree comes gets one fruit, or it would never bear any.
func test_fruit_late() -> void:
	var top: int = Data.PROPHECIES.size() - 1
	for level in [0, 1, top]:
		var o := old_world(); o.level = level; o = Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); var f: Fruit = o.parts.fruit; o.join(1, "Ada"); for i in 200: f.tick(0.05)
		ok(f.at.is_finite(), "a tree"); ok(f.hang.size() == (3 if level else 0) and (level == 0 or f.hang[2] == level), "at rank %d: %s" % [level, f.hang]); if level == 0: continue
		var p: Sim.P = o.players[1]; p.pos = o.terrain.at(f.at + Vector2(4, 0)); o.request(1, "bite", [level]); ok(f.eaten.size() == 1 and f.hang.is_empty(), "eaten"); f.plant(); ok(f.at.is_finite() and f.hang.is_empty(), "and no second one, wherever the tree is planted next")
		o = Sim.from_save(bytes_to_var(var_to_bytes(o.to_save()))); o.join(1, "Ada"); for i in 200: o.parts.fruit.tick(0.05)
		ok(o.parts.fruit.hang.is_empty(), "nor when it is loaded again")
	var new := eater(); ok(new.parts.fruit.hang.is_empty(), "a new world waits for its first rank")
func test_fruit_bite() -> void:
	var s := eater(); var f: Fruit = s.parts.fruit; var got := []; s.emit = func(m, d, to = 0): if m in ["toast", "ate"]: got.append([m, d, to])
	var told := Probe_.new(); s.add_part("probe", told); s.happen("rank", "", [1]); var h := f.hang; s.request(1, "bite", [1]); s.request(2, "bite", [1]); ok(got == [["ate", ["A", h[0], h[1], 1200.0], 0], ["toast", ["Nothing was left", "info"], 2]], "two bite, one eats: %s" % [got]); ok(f.eaten == {h[0]: 1} and f.hang.is_empty() and f.curses.size() == 1, "once"); ok(["ate", "A", [h[0], h[1]]] in told.told, "worth telling")
	s.happen("rank", "", [2]); s.happen("rank", "", [3]); got.clear(); for a in [[2], [], ["3"], [3.0]]: s.request(1, "bite", a)
	ok(f.hang.size() == 3 and f.eaten.values() == [1] and got[0] == ["toast", ["Nothing was left", "info"], 1], "nobody eats a fruit they did not see"); var p: Sim.P = s.players[1]; var here := p.pos; got.clear()
	p.pos = s.terrain.at(f.at + Vector2(40, 0)); s.request(1, "bite", [3]); p.pos = s.terrain.at(f.at + Vector2(12, 0)); s.request(1, "bite", [3]); p.pos = here; p.dead = 3.0; s.request(1, "bite", [3]); p.dead = 0.0; p.vehicle = 9; s.request(1, "bite", [3]); p.vehicle = 0; p.worm = 9; s.request(1, "bite", [3]); p.worm = 0; ok(f.hang.size() == 3 and got.is_empty(), "not from afar, not fallen, not from a seat")
	s.request(1, "rule", ["fruit_free", false]); got.clear(); s.request(2, "bite", [3]); ok(got == [["toast", ["Only the host may eat", "bad"], 2]] and f.hang.size() == 3 and f.state().only == 1, "the host keeps it to himself"); s.trust = true; p.pos = s.terrain.at(f.at + Vector2(12, 0)); s.request(1, "bite", [3]); ok(f.hang.is_empty(), "and may, also from where a bad line saw him"); s.request(1, "rule", ["fruit_free", true]); ok(f.state().only == 0, "anyone again")
	# gift and curse: what they do, and for how long
	s = eater(); f = s.parts.fruit; var others := Mods_.new(); s.add_part("rest", others); got.clear(); s.emit = func(m, d, _to = 0): if m == "toast": got.append(d[0])
	f.hang = ["fruitfulness", "toil", 3]; s.request(2, "bite", [3]); ok(s.mod("machines") == 1.0 + Data.FRUIT.gifts.fruitfulness.gain and s.mod("build_cost") == 1.5 and f.state().curses == {toil = 1200}, "both at once"); var b: Sim.P = s.players[2]; s.harm.kill_player(b); s.leave(2); for i in 600: s._second()
	ok(f.curses.toil == 600.0 and s.mod("build_cost") == 1.5, "falling and leaving do not help"); others.m = {wane = 0.0}; s.mods_changed(); for i in 300: s._second()
	ok(f.curses.toil == 600.0 and s.mod("build_cost") == 1.0 and s.mod("machines") == 1.0 + Data.FRUIT.gifts.fruitfulness.gain, "a resting curse neither passes nor acts"); others.m = {}; s.mods_changed(); for i in 599: s._second()
	ok(s.mod("build_cost") == 1.5 and not got.any(func(t): return t.begins_with("The curse")), "until the last second: %s" % [got]); s._second(); ok(s.mod("build_cost") == 1.0 and s.mod("machines") == 1.0 + Data.FRUIT.gifts.fruitfulness.gain and got.filter(func(t): return t.begins_with("The curse")) == ["The curse is lifted: Toil"] and f.curses.is_empty(), "then it is lifted, by name, and the gift stays: %s" % [got])
	f.hang = ["increase", "toil", 4]; s.request(1, "bite", [4]); for i in 100: s._second()
	f.hang = ["increase", "toil", 5]; s.request(1, "bite", [5]); ok(f.curses == {toil = 1200.0} and is_equal_approx(s.mod("stores"), 1.4), "the same curse begins anew"); f.hang = ["dominion", "shame", 6]; s.request(1, "bite", [6]); ok(f.curses.size() == 2, "two may run")
func test_fruit_save() -> void:
	var s := eater(); var f: Fruit = s.parts.fruit; f.hang = ["increase", "toil", 1]; s.request(1, "bite", [1]); s.happen("rank", "", [2]); f.curses.toil = 700.0
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); s._second(); f.eaten.clear(); var t := Sim.from_save(d); var g: Fruit = t.parts.fruit; ok(g.at == f.at and g.turn == f.turn and g.hang == f.hang and g.eaten == {increase = 1} and g.curses == {toil = 700.0}, "all there: %s" % g.keep())
	ok(t.mod("build_cost") == 1.5 and is_equal_approx(t.mod("stores"), 1.2) and is_equal_approx(t._cap, Data.BARE_CAP * 1.2), "it acts before the first tick"); ok(t.fac.can_place("crate", Factory.tile(t.terrain.at(g.at))) == "Nothing may stand by the tree" and t.fac.keep_out.size() == 1, "nothing is built there"); t.join(1, "A"); ok(g.at == f.at and t.fac.keep_out.size() == 1, "it stays where it is")
	var u := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); ok(u.parts.fruit.keep() == g.keep(), "and again"); ok(Sim.new(3).to_save().parts.is_empty(), "nothing to keep, nothing kept")
	var w := Sim.new(3); var o: Fruit = w.parts.fruit; o.take({at = 5, eaten = {x = 9, dominion = 7}, curses = "no"}); ok(o.eaten == {dominion = 2} and o.curses.is_empty() and not o.at.is_finite() and o.hang.is_empty() and w.fac.keep_out.is_empty(), "nonsense is left out: %s" % o.eaten)
	o.take({at = Vector2(NAN, 1), turn = "x", hang = ["dominion", "toil", 3], eaten = {dominion = 2}, curses = {toil = 9e9, dust = -4, x = 5, shame = NAN, exile = "long"}}); ok(o.curses == {toil = 1200.0} and not o.at.is_finite() and o.turn == 0.0 and o.hang == [], "a fruit whose gift is used up is gone, too: %s %s" % [o.curses, o.hang]); for h in [5, [], ["x", "toil", 1], ["increase", "y", 1], ["increase", "toil", "1"], ["increase", "toil"]]: o.take({hang = h}); ok(o.hang.is_empty(), "no such fruit: %s" % [h])
	w.join(1, "A"); ok(o.at.is_finite(), "and it finds its place")
func test_fruit_ground() -> void:
	var clear := func(s: Sim, what: String) -> void:
		var tree: Fruit = s.parts.fruit; for i in 120: tree.tick(0.05)
		ok(tree.at.is_finite(), what + ": a tree"); if not tree.at.is_finite(): return
		var t := Vector2i((tree.at / 2.0).floor()); var near := 0; for y in range(-3, 4): for x in range(-3, 4): var u := t + Vector2i(x, y); if s.fac.at(u) or range(4).any(func(list): return s.fac.piece(u, list) != null): near += 1
		ok(near == 0 and s.terrain.is_rock(tree.at.x, tree.at.y) and s.home().distance_to(tree.at) > 15.9 and s.home().distance_to(tree.at) < 91.0, "%s: on free rock, %.0f m from home" % [what, s.home().distance_to(tree.at)]); ok(s.terrain.ores.all(func(ore): return ore.pos.distance_to(tree.at) >= 8.0), what + ": not on a vein"); ok(s.fac.can_place("crate", t) != "" and s.fac.can_place("crate", t + Vector2i(2, -2)) != "", what + ": nothing beside it")
		var to := (s.home() - tree.at).normalized(); var bough := Vector3(Fruit.BOUGH.x, 0, Fruit.BOUGH.y).rotated(Vector3.UP, tree.turn); var past := rad_to_deg(absf(Vector2(bough.x, bough.z).angle_to(to))); ok(absf(past - 65.0) < 0.1, what + ": the bough points past home, clear of the trunk for whoever comes from there: %.1f degrees" % past)
	for i in range(1, 13): var s := Sim.new(i); s.join(1, "A"); clear.call(s, "seed %d" % i)
	var old := old_world(); old.join(1, "Ada"); clear.call(old, "an old world"); var b := Sim.new(5); Stage.rich(b); Stage.base(b); b.join(1, "A"); clear.call(b, "a large base")
	var full := Sim.new(5); full.old_hub(); for y in range(-47, 48): for x in range(-47, 48): var t := Vector2i(x, y); var c := (Vector2(t) + Vector2(0.5, 0.5)) * 2.0; if full.fac.at(t) == null and full.terrain.is_rock(c.x, c.y): full.fac.add("wall", t, 0)
	full.raid_t = 1e9; full.join(1, "A"); var f: Fruit = full.parts.fruit; f.plant(); ok(not f.at.is_finite() and full.fac.keep_out.is_empty(), "no free ground, no tree"); full.happen("rank", "", [1]); full.request(1, "bite", [1]); ok(f.eaten.is_empty() and full.views.slow_state().parts.fruit.at == NOPLACE and Sim.from_save(bytes_to_var(var_to_bytes(full.to_save()))).parts.fruit.hang == f.hang, "and nothing breaks")
	# what a raid broke can be mended, however long that takes
	for y in range(12, 21): for x in range(12, 21): var q := full.fac.at(Vector2i(x, y)); if q: full.construction.destroy(q)
	var broken := full.ruins.size(); var wait := func() -> void: for i in 62: f.second(); for k in 20: f.tick(0.05)
	wait.call(); ok(broken > 60 and not f.at.is_finite(), "no tree where %d broken things wait to be mended" % broken); var cost: Array = []
	full.join(9, "late"); full.leave(9); f._wait = 0
	for i in 62 * 5:   # places looked at in a tick, not milliseconds: those are as long as the machine is busy
		if i % 5 == 0: f.second()
		var from := f._next; f.tick(0.05); if from >= 0 and f._next >= 0: cost.append(f._next - from)
	ok(cost.max() == 8 and cost.size() > 50, "a search goes over many ticks, eight places in each: %d ticks, %d at most" % [cost.size(), cost.max()]); var man: Sim.P = full.players[1]; man.pos = full.terrain.at(Vector2(33, 33)); for k in Data.ITEMS: full.storage[k] = 99999
	full.request(1, "mend", []); ok(full.ruins.is_empty() and full.fac.at(Vector2i(16, 16)) != null, "all of it stands again: %d left" % full.ruins.size())
	for y in range(8, 24): for x in range(8, 24): var q := full.fac.at(Vector2i(x, y)); if q: full.fac.remove(q)
	wait.call(); ok(f.at.is_finite(), "once there is room it grows within a minute"); for i in 8: full.join(i + 1, "P%d" % i); var q := full.roster.arrival(i + 1); ok(not full.fac.kept(Vector2(q.x, q.z)), "nobody arrives in the trunk on a full plateau")
	# an old save with ruins where the tree would stand
	var plain := Sim.new(5); plain.join(1, "A"); var spot: Vector2 = plain.parts.fruit.at; var hurt := Sim.new(5); hurt.fac.add("shack", Vector2i(-2, -2), 0); var mid := Vector2i((spot / 2.0).floor()); for o in [Vector2i(3, 3), Vector2i(-4, -4), Vector2i(0, 3)]: hurt.construction.destroy(hurt.fac.add("smelter", mid + o, 0))
	var d := older(hurt, 2); d.erase("parts"); d.erase("rules"); var again := Sim.from_save(d); again.join(1, "A"); clear.call(again, "an old save with ruins"); ok(again.ruins.size() == 3 and again.ruins.all(func(r): return again.fac.can_place(r[0], r[1], r[2]) == ""), "which can all be mended")
	# whatever is parked where it would stand
	for v in [["harvester", "", Vector2(5, 0)], ["thopter", "", Vector2(0, 5)], ["wreck", "", Vector2(-4, 0)], ["airlifter", "", Vector2(0, 22)], ["harvester", "behemoth", Vector2(0, 40)], ["harvester", "leviathan", Vector2(14, 0)]]:
		var w := Sim.new(5); w.fac.add("shack", Vector2i(-2, -2), 0); var e := w.spawn(v[0], spot + v[2], v[1]); w.join(1, "A"); clear.call(w, "%s %s" % [v[0], v[1]]); var to: Vector2 = (w.parts.fruit.at - e.pos).abs(); var half: Vector2 = Data.GIANTS[v[1]].half if v[1] else (Data.AIRLIFTER.half if v[0] == "airlifter" else Vector2(3.5, 6.5)); ok((to - half).max(Vector2.ZERO).length() > 5.0, "not through a parked %s %s: %s" % [v[0], v[1], to])
		var world := Sim.new(5); world.fac.add("shack", Vector2i(-2, -2), 0); var ent := world.spawn(v[0], Vector2(400, 0), v[1]); ent.to = spot; ent.state = "land"; world.join(1, "A"); ok(v[0] in ["harvester", "wreck"] and v[1] == "" or world.parts.fruit.at.distance_to(spot) > 5.0, "nor where a %s %s comes down" % [v[0], v[1]])
	# the airlifter on its way home is in state "home", and `to` is the place it comes down at
	var l := Sim.new(5); l.fac.add("shack", Vector2i(-2, -2), 0); var g := l.spawn("airlifter", Vector2(400, 0)); g.to = spot; g.y = 60.0; g.state = "home"; l.join(1, "A"); ok(l.parts.fruit.at.distance_to(spot) > 5.0, "nor where the cherub flies home to")
	var o := Sim.new(5); o.join(2, "B"); var away := o.spawn("airlifter", spot); away.to = Vector2(400, 0); away.y = 60.0; away.state = "home"; o.parts.fruit.plant(); ok(o.parts.fruit.at == spot, "but it may grow under it once it is away")
	# nobody is grown over
	var m := Sim.new(5); m.join(1, "A"); var f2: Fruit = m.parts.fruit; m.players[1].pos = m.terrain.at(spot + Vector2(0.6, 0.3)); f2.plant(); ok(f2.at.is_finite() and f2.at.distance_to(m.players[1].p2()) > 3.0, "not where somebody stands: %.1f m" % f2.at.distance_to(m.players[1].p2()))
	m.players[1].pos = m.terrain.at(Vector2(200, 0)); f2.plant(); ok(f2.at == spot, "and there again once they are gone")
## A cottage may stand close to the tree, and people come into the world beside the cottage.
func test_fruit_arrival() -> void:
	var near := 0
	for i in range(1, 17):
		var s := Sim.new(i); s.join(1, "A"); var f: Fruit = s.parts.fruit; var best := Vector2i.ZERO; var far := INF
		for y in range(-14, 15): for x in range(-14, 15): var q := Vector2i(x, y); var d := absf(((Vector2(q) + Vector2(2, 2)) * 2.0).distance_to(f.at) - 10.0); if d < far and s.fac.can_place("shack", q) == "": far = d; best = q
		s.fac.add("shack", best, 0); if far < 1.5: near += 1
		for peer in range(1, 9): var q := s.roster.arrival(peer); if s.fac.kept(Vector2(q.x, q.z)): ok(false, "seed %d, person %d arrives in the tree, %.1f m from its middle" % [i, peer, f.at.distance_to(Vector2(q.x, q.z))])
	ok(near > 8, "the cottage was close enough for it in %d worlds" % near)
