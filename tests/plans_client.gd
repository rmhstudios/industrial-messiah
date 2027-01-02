extends Node
## Tablets laid as a plan, as the client shows them: the key while one hangs, the light of what is still to come, and the page. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## [world, its rules, the part, the feature of the tablets, the feature of the plans, the number of the tablet]. Six streams and a floor with a chest on it.
func world_() -> Array:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.parts.strongholds._look(); s.old_hub(); for t in Data.TECHS: s.techs[t] = true
	for k in Data.ITEMS: s.storage[k] = 0
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d)
	var rows := []; for x in 6: rows.append(["belt1", x, 0, 0, "", ""])
	rows.append_array([["floor", 0, 2, 0, "", ""], ["port", 0, 2, 0, "", ""]])
	s.parts.tablets._add(Pattern.sound({name = "Row", size = Vector2i(6, 4), rows = rows})[0], "Ada"); var id: int = s.parts.tablets.list[-1].id; var f = w.feature("tablets"); f.bodies[id] = Pattern.unpack(s.parts.tablets._raw(s.parts.tablets.list[-1]))[0]
	await frames(3); return [w, s, s.parts.plans, f, w.feature("plans"), id]
func leave(w: World) -> void: Net.stop(false); w.free()
## Room for it near `from`, and it hangs there with all of it asked.
func hang_(h: Array, from: Vector2i, plan: bool) -> void:
	var w: World = h[0]; var s: Sim = h[1]; var f = h[3]; var id: int = h[5]; var st := PackedByteArray(); var q := from; var rows := Pattern.order(f.bodies[id].rows)
	for i in 60:
		q = from + Vector2i(0, i * 5); Pattern.check(w.fac, s.techs, rows, q, st, 0, rows.size()); if st.count(Pattern.FREE) == rows.size(): break
	f.unhang(); w.player.pos = w.terrain.at(Vector2(q) * Data.TILE); (s.players[1] as Sim.P).pos = w.player.pos; f.hang(id); if plan: w.command("swap")
	f.at = q; for i in 20: f._ask()
func lay_(f) -> void: f._wants = true; f._lay()
## The pieces of a plan that hang: how many rows have a light above the ground, and how many are red.
func light_(q: Dictionary) -> Array:
	var up := 0; var red := 0
	for i in q.rows.size():
		var l = q.g.leaves[q.rows[i][0]][0]; var k: int = q.g.slot[i] * 16; if l.buf[k] == 0.0 and l.buf[k + 2] == 0.0 or l.buf[k + 7] < -1e4: continue
		up += 1; if l.buf[k + 15] > 1.0: red += 1
	return [up, red]
func test_plan_toggle() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var part = h[2]; var f = h[3]; var plans = h[4]
	hang_(h, Vector2i(30, 30), false); ok(f.mode == f.HANG and not f.planned and f.hint().contains("{swap} as a plan") and f.pad_mode() == "hang" and Pad.MAP.hang.right == "swap", "it says how: %s" % f.hint())
	f._show_card(); ok(f._offer.visible and not f._as_plan.visible, "goods are short, the card offers a plan"); lay_(f); ok(f._asked.is_empty() and part.list.is_empty(), "too dear at once")
	ok(w.command("swap") == f and f.planned and f.hint().contains("{swap} at once") and f._as_plan.visible and not f._offer.visible, "as a plan: %s" % f.hint())
	ok(f._lines.values().all(func(l): return not l[0].visible or not l[2].visible) and f._cost == Pattern.cost(f._way(f.turns).carved, f._states, f._price), "goods that are missing are no obstacle: %s" % [f._cost])
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null   # as a guest, whom the host has not heard yet
	lay_(f); ok(f._asked.size() == 1 and f._asked[0].owed == null and w.guess._spent.is_empty(), "its light stays, nothing is paid")
	Net.sim = s; Net.multiplayer.multiplayer_peer = line; s.request(1, "tablet_lay", [h[5], f.at, f.turns, true]); await frames(10); ok(f._asked.is_empty() and part.list.size() == 1 and plans.list.size() == 1, "the host has it: %d, %d" % [part.list.size(), plans.list.size()])
	ok(s.storage.values().all(func(v): return v == 0), "and nothing was paid")
	w.command("swap"); ok(not f.planned, "back"); w.command("swap"); f.unhang(); f.hang(h[5]); ok(not f.planned, "a tablet that hangs anew is laid at once")
	var q: Dictionary = plans.list[0]; for i in 30: await frames(1)
	ok(q.seen == q.rows.size() and light_(q) == [8, 0], "all eight hang: %s" % [light_(q)]); ok(q.g.position == Vector3(q.at.x, 0, q.at.y) * 2.0, "where they will stand")
	leave(w)
func test_plan_goes_up() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var part = h[2]; var f = h[3]; var plans = h[4]
	hang_(h, Vector2i(30, 30), true); lay_(f); await frames(30); var q: Dictionary = plans.list[0]
	# something stands where the third stream goes: it shows red
	var at: Vector2i = q.at + Vector2i(2, 0); var wall := s.fac.add("belt1", at, 1); w.placed([wall.id, "belt1", at, 1, wall.hp, "", ""], false)
	for k in Data.ITEMS: s.storage[k] = 1000
	s.parts.tablets.s.storage = s.storage; var k: Array = part.next(Vector2.ZERO, INF); ok(part.put(k[0], k[1]) != null, "one goes up"); await frames(5)
	ok(q.open.size() == 7 and light_(q)[0] == 7, "its light is gone: %s" % [light_(q)])
	for i in 20:
		var next: Array = part.next(Vector2.ZERO, INF); if next.is_empty(): break
		part.put(next[0], next[1])
	await frames(10); ok(part.list.size() == 1 and part.list[0].left.size() == 1, "one has no room: %s" % [part.list])
	ok(q.open.size() == 1 and light_(q) == [1, 1], "and hangs red: %s" % [light_(q)])
	s.fac.remove(wall); w.gone(wall.id, false, true); part.list[0].wait.clear(); part.second(); await frames(10); ok(part.list.is_empty() and plans.list.is_empty() and plans.get_child_count() == 0, "finished: all light is gone, %d" % plans.get_child_count())
	leave(w)
func test_plan_page() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var part = h[2]; var f = h[3]; var plans = h[4]; var hud = w.hud
	hang_(h, Vector2i(30, 30), true); lay_(f); await frames(10); hang_(h, Vector2i(44, 30), true); lay_(f); await frames(30); ok(plans.list.size() == 2, "two plans"); f.unhang()
	var ids: Array = plans.list.map(func(q): return q.id); hud.open("tablets"); await frames(10)
	var at := func(what: String) -> BaseButton:
		for q: BaseButton in hud.win.find_children("*", "Button", true, false): if q.get_meta("what", "") == what and q.is_visible_in_tree(): return q
		return null
	var said := func(t: String) -> bool: return hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t)
	var press := func(what: String) -> void:
		var q: BaseButton = at.call(what); ok(q != null and not q.disabled, "can press %s" % what); if q and not q.disabled: q.pressed.emit()
		await frames(10)
	ok(said.call("Plans") and said.call("0 of 8") and said.call("Ada"), "the page lists them")
	ok(at.call("plan %d up" % ids[0]).disabled and not at.call("plan %d up" % ids[1]).disabled, "the first cannot go further up")
	ok(not plans.lacking(plans.list[0]).is_empty(), "the stores lack goods: %s" % [plans.lacking(plans.list[0])])
	await press.call("plan %d up" % ids[1]); ok(part.list.map(func(q): return q.id) == [ids[1], ids[0]] and plans.list.map(func(q): return q.id) == [ids[1], ids[0]], "moved up")
	await press.call("plan %d hold" % ids[0]); ok(part.find(ids[0]).hold and at.call("plan %d hold" % ids[0]).text == "Go on", "held")
	await press.call("plan %d hold" % ids[0]); ok(not part.find(ids[0]).hold, "goes on")
	var first: OptionButton = at.call("plan %d first" % ids[0]); ok(first != null and first.get_item_text(1) == "Logistics first", "what can go first: %s" % [first.get_item_text(1)]); first.item_selected.emit(1); await frames(10); ok(part.find(ids[0]).first != "" and plans.find(ids[0]).first == part.find(ids[0]).first, "goes first: %s" % part.find(ids[0]).first)
	await press.call("plan %d drop" % ids[0]); ok(part.list.size() == 2 and at.call("plan %d drop" % ids[0]).text == "Give up?", "asks once"); await press.call("plan %d drop" % ids[0]); ok(part.list.size() == 1 and plans.list.size() == 1 and plans.get_child_count() == 1, "given up, and its light with it: %d" % plans.get_child_count())
	for k in Data.ITEMS: s.storage[k] = 1000
	s.parts.plans.second(); s.parts.plans.second(); s.parts.plans.second(); s.parts.plans.second(); await frames(30); ok(plans.list.is_empty() and not said.call("Plans"), "finished: the section is gone")
	hud.close(); leave(w)
## Somebody who comes later is told all of it, and eight of the largest are hung a slice at a time.
func test_plans_eight() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var part = h[2]; var plans = h[4]
	@warning_ignore("integer_division")
	var rows := []; for i in Data.TABLET.pieces: rows.append(["belt1", i % 32, i / 32, 0, "", ""])
	for i in Data.PLAN.list: var q: Dictionary = part._add({name = "Field %d" % i, by = "Ada", at = Vector2i(40 + i * 33, 40), size = Vector2i(32, 32), rows = rows.duplicate(), left = PackedInt32Array(range(rows.size())), had = rows.size()}); q.hold = true; s.emit.call("plan", part._full(q), 0)
	await frames(3); ok(plans.list.size() == 8, "eight: %d" % plans.list.size())
	var t := Time.get_ticks_usec(); var most := 0; var steps := 0
	while plans.list.any(func(q): return q.seen < q.rows.size() or q.stale) and steps < 2000:
		var first := Time.get_ticks_usec(); plans.step(0.016); most = maxi(most, Time.get_ticks_usec() - first); steps += 1
	print("  plans: 8 of %d pieces hung in %d frames, %.1f ms at most in one, %.0f ms in all" % [rows.size(), steps, most * 0.001, (Time.get_ticks_usec() - t) * 0.001])
	ok(most < 30000, "no hitch: %d us" % most)
	var a := Time.get_ticks_usec(); for i in 1000: plans.step(0.016)
	var idle := (Time.get_ticks_usec() - a) * 0.001; print("  plans: nothing changes, %.4f ms a frame" % (idle / 1000.0)); ok(idle < 100.0, "next to nothing: %.1f ms for 1000 frames" % idle)
	a = Time.get_ticks_usec(); for i in 2: var q: Dictionary = plans.list[i]; plans._built(q, 0)
	plans.step(0.016); print("  plans: two pieces go up in %.2f ms" % ((Time.get_ticks_usec() - a) * 0.001))
	var draws := 0; for q in plans.list: for type in q.g.leaves: draws += q.g.leaves[type].size()
	print("  plans: %d MultiMeshes" % draws)
	var d := {plans = plans.list.map(func(q): return part._full(part.find(q.id)))}; for q in plans.list.duplicate(): plans._drop_light(q)
	a = Time.get_ticks_usec(); plans.hello(d); print("  plans: who joins reads eight of them in %.1f ms" % ((Time.get_ticks_usec() - a) * 0.001)); ok(plans.list.size() == 8, "all eight again")
	leave(w)
