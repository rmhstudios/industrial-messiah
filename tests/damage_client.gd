extends Node
## What the player sees of what is broken: the rubble, the marks on the map, the card after a raid and the page. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func until(f: Callable, sec := 8.0) -> void: var t := 0.0; while not f.call() and t < sec: await get_tree().process_frame; t += get_process_delta_time()
func _game() -> Array:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; s.parts.strongholds._look(); for k: String in Data.ITEMS: s.storage[k] = 100000.0
	var w := _world(s); await frames(20); return [s, w]
func _world(s: Sim) -> World:
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); return w
## A building the host puts up, which the client hears of as of any other.
func _put(s: Sim, w: World, type: String, at: Vector2i) -> Factory.B:
	var b := s.fac.add(type, at, 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); return b

func test_damage_told() -> void:
	var r: Array = await _game(); var s: Sim = r[0]; var w: World = r[1]; var f = w.feature("damage"); var p := w.player
	var a := _put(s, w, "smelter", Vector2i(30, 40)); var b := _put(s, w, "wall", Vector2i(36, 40)); var c := _put(s, w, "wall", Vector2i(37, 40)); var h := _put(s, w, "assembler", Vector2i(50, 40))
	for q: Factory.B in [a, b, c]: s._kill_building(q, true)
	s.hurt_building(h, h.maxhp * 0.5); await until(func(): return f.rows.size() == 3 and f.hurt(w.fac.all[h.id]))
	ok(f.rows.size() == 3 and w.ruins().size() == 3, "told: %d" % f.rows.size()); ok(w.near_ruin(a.center()) and w.near_ruin(a.center() + Vector2(5.5, 0)) and not w.near_ruin(a.center() + Vector2(0, 7.0)), "near rubble")
	await frames(3); ok(f._rubble.multimesh.visible_instance_count == 3, "rubble shown: %d" % f._rubble.multimesh.visible_instance_count)
	# who comes in later is told all of it
	var w2 := _world(s); ok(w2.feature("damage").rows.size() == 3, "told at hello: %d" % w2.feature("damage").rows.size()); w2.free(); p.cam.make_current()
	# the page: what it costs adds up
	var want := {}; for q: Array in s.ruins: for k: String in Sim.mend_cost(q, s.covenant): want[k] = want.get(k, 0) + Sim.mend_cost(q, s.covenant)[k]
	for k: String in Sim.hurt_cost(h, s.covenant): want[k] = want.get(k, 0) + Sim.hurt_cost(h, s.covenant)[k]
	var l: Array = f.groups(); ok(l.map(func(built): return [built.type, built.rubble, built.n]) == [["smelter", true, 1], ["wall", true, 2], ["assembler", false, 1]] or l.size() == 3 and l[2].type == "assembler" and not l[2].rubble, "grouped: %s" % [l.map(func(built): return [built.type, built.rubble, built.n])])
	ok(l.slice(0, 2).all(func(got_): return got_.rubble) and f.worth(l[0].cost) >= f.worth(l[1].cost), "the dearest first"); ok(f.total(l) == want, "costs add up: %s, %s" % [f.total(l), want])
	var named := func(type: String, k: int) -> String: return "%d × %s" % [k, Data.BUILDINGS[type].name]
	w.hud.open("damage"); await frames(20)
	ok(w.hud.win != null and w.hud.tab == "damage", "a page"); var texts: Array = w.hud.win.find_children("*", "Label", true, false).map(func(label_): return label_.text); ok(named.call("wall", 2) in texts and named.call("smelter", 1) in texts and "Rubble" in texts and "Damaged" in texts, "rows: %s" % [texts])
	ok(f.page() == [], "no button in the menu")
	w.hud.open("map"); await frames(20); var mb: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(x): return x.get_meta("what", "") == "damage"); ok(mb.size() == 1 and mb[0].text == "Damage 4" and mb[0].is_visible_in_tree(), "the map says so: %s" % [mb.map(func(x): return x.text)]); mb[0].pressed.emit(); await frames(20); ok(w.hud.tab == "damage", "and leads to the page")
	var at := func(what: String) -> Button:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.get_meta("what", "") == what and q.is_visible_in_tree(): return q
		return null
	# Show leads there, and ends once you are there
	p.pos = w.terrain.at(Vector2(150, 40)); var q: Button = at.call("show_wall"); ok(q != null, "a button to show"); q.pressed.emit(); await frames(5)
	var g: Array = w.hud.goal(); ok(w.hud.win == null and g.size() == 2 and g[1] == Data.BUILDINGS.wall.name and (g[0] == b.center() or g[0] == c.center()), "leads: %s" % [g])
	p.pos = w.terrain.at(g[0] + Vector2(3, 0)); await frames(5); ok(f.goal() == [], "there: %s" % [f.goal()])
	# or once it stands again
	w.hud.open("damage"); await frames(20); p.pos = w.terrain.at(Vector2(150, 40)); at.call("show_smelter").pressed.emit(); await frames(5); ok(f.goal().size() == 2, "leads to the smelter")
	ok(s.raise_ruin(s.ruins.filter(func(x): return x[0] == "smelter")[0]) == "", "raised"); await until(func(): return f.rows.size() == 2)
	await frames(3); ok(f.rows.size() == 2 and f.goal() == [] and not w.near_ruin(a.center()), "a key gone takes it away"); ok(f._rubble.multimesh.visible_instance_count == 2, "and its rubble")
	# the same for one that was only damaged
	w.hud.open("damage"); await frames(20); p.pos = w.terrain.at(Vector2(200, 40)); at.call("show_assembler_hurt").pressed.emit(); await frames(5); ok(f.goal().size() == 2, "leads to the damaged one")
	s.mend_one(h); await until(func(): return not f.hurt(w.fac.all[h.id])); await frames(3); ok(f.goal() == [], "mended")
	# the open page follows what happens
	w.hud.open("damage"); await frames(20); s._kill_building(s.fac.all[h.id], true); await until(func(): return w.hud.win.find_children("*", "Label", true, false).any(func(x): return x.text == named.call("assembler", 1)), 6.0)
	ok(w.hud.win.find_children("*", "Label", true, false).any(func(x): return x.text == named.call("assembler", 1)), "the open page follows")
	w.hud.close(); Net.stop(false); w.free()

func test_damage_card() -> void:
	var r: Array = await _game(); var w: World = r[1]; var f = w.feature("damage")
	ok(not f.card.visible, "no card yet")
	var lost := {"wall": 9, "smelter": 2, "belt1": 6, "turret": 3, "assembler": 1, "bed": 1}; var bill := {"plate": 40, "gear": 7}
	w._on("damage", [lost, bill]); await get_tree().create_timer(0.6).timeout; var texts: Array = f.card.find_children("*", "Label", true, false).map(func(q): return q.text)
	ok(f.card.visible and "Broken" in texts and "40" in texts and "7" in texts, "a card: %s" % [texts]); var others: Array = texts.filter(func(t): return t.begins_with("and ")); ok(others.size() == 1, "and others: %s" % [texts])
	ok(f.card.find_children("*", "Control", true, false).all(func(c): return c.mouse_filter == Control.MOUSE_FILTER_IGNORE) and f.card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it blocks nothing")
	ok(f.card.get_global_rect().end.x <= w.hud.root.size.x and f.card.position.y > w.hud.right.position.y, "at the side: %s" % f.card.get_global_rect())
	f.step(f.CARD - 1.0); ok(f.card.visible, "still"); f.step(1.5); ok(not f.card.visible, "gone")
	w._on("damage", [{"wall": 1}, {}]); await frames(3); ok(f.card.visible, "again, without a bill")
	# with a key of its own in `Pad.EXTRA` the card names it, and the key opens the page. Without one it sends you to the map
	var had: bool = Pad.EXTRA.has("damage"); if not had: ok(f.card_hint.text.begins_with("{map}"), "no key: %s" % f.card_hint.text); Pad.EXTRA.damage = [KEY_8, "", true, "Damage report"]
	f.step(0.1); ok(f.card_hint.text.begins_with("{damage}"), "a key: %s" % f.card_hint.text); ok(w.command("damage") == f, "it is heard"); await frames(10); ok(w.hud.win != null and w.hud.tab == "damage", "and opens the page")
	if not had: Pad.EXTRA.erase("damage")
	Net.stop(false); w.free()

func test_damage_many() -> void:
	var r: Array = await _game(); var s: Sim = r[0]; var w: World = r[1]; var f = w.feature("damage")
	@warning_ignore("integer_division")
	for i in Data.RUINS.most: s._to_rubble([["wall", "smelter", "turret", "belt1"][i % 4], Vector2i(-100 + i % 80 * 2, 40 + i / 80 * 2), 0, "", "", Vector2(-100 + i % 80 * 2, 40 + i / 80 * 2) * 2.0])
	var t0 := Time.get_ticks_usec(); await until(func(): return f.rows.size() == Data.RUINS.most); ok(f.rows.size() == Data.RUINS.most, "all told: %d" % f.rows.size())
	var x := [f.rows.values(), []]; t0 = Time.get_ticks_usec(); f.take(x); var t_take := Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec(); f._show(); var t_show := Time.get_ticks_usec() - t0; ok(f._rubble.multimesh.visible_instance_count == Data.RUINS.most, "all of them lie there")
	@warning_ignore("integer_division")
	var hits := 0; t0 = Time.get_ticks_usec(); for i in 10000: hits += int(f.near(Vector2(-200 + i % 400, 80 + i / 100)))
	var each := (Time.get_ticks_usec() - t0) / 10000.0; ok(each < 30.0 and hits > 0, "near: %.1f us, %d" % [each, hits])
	var slow := 0; for i in 500: var at := Vector2(-300 + i, 90 + i % 70); slow += int(f.near(at) != f.rows.values().any(func(q): return (q[5] as Vector2).distance_to(at) < f.NEAR)); if i % 100 == 99: await get_tree().process_frame
	ok(slow == 0, "as if all were looked at: %d differ" % slow)
	t0 = Time.get_ticks_usec(); var l: Array = f.groups(); var t_groups := Time.get_ticks_usec() - t0; ok(l.size() == 4 and l.map(func(g): return g.n).reduce(func(a, b): return a + b) == Data.RUINS.most, "grouped")
	t0 = Time.get_ticks_usec(); var m: Array = f.grouped(0.3); var t_marks := Time.get_ticks_usec() - t0; ok(m.size() < 200 and m.size() > 1 and m.map(func(g): return g[1]).reduce(func(a, b): return a + b) == Data.RUINS.most, "%d marks for all of them" % m.size())
	print("    %d rows: take %d us, rubble %d us, near %.1f us, page %d us, marks %d us" % [Data.RUINS.most, t_take, t_show, each, t_groups, t_marks])
	Net.stop(false); w.free()
