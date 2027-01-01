extends Node
## Callings as the client shows them: the window, taking one up, what it changes on both sides, and calming a serpent. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## [world, its rules, you there, the feature]
func world_() -> Array:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.old_hub()
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); await frames(3); return [w, s, s.players[1], w.feature("callings")]
func leave(w: World) -> void: Net.stop(false); w.free()
## You are that, with so much learned, and have been told.
func be(h: Array, k: String, had: float) -> void: var s: Sim = h[1]; var c: Callings = s.parts.callings; c.folk[Pins.key(h[2])] = {now = k, had = {k: had}}; c._tell(h[2])
func put(h: Array, type: String, off: Vector2) -> Factory.B:
	var w: World = h[0]; var s: Sim = h[1]; var b := s.fac.add(type, Vector2i(((h[2] as Sim.P).p2() + off) / Data.TILE), 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, b.recipe, ""], false); return b
func test_calling_taken_up() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var me: Sim.P = h[2]; var f = h[3]; var hud = w.hud
	ok(f.page() == ["callings", "Calling"] and f.mine[0] == "" and w.gift("mend") == Data.MEND_REACH, "nobody is anything yet: %s" % [f.mine]); hud.open("callings"); await frames(10)
	var button := func(k: String) -> BaseButton:
		for q: BaseButton in hud.win.find_children("*", "Button", true, false): if q.get_meta("what", "") == "take_" + k and q.is_visible_in_tree() and not q.is_queued_for_deletion(): return q
		return null
	var said := func(t: String) -> bool: return hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t and l.is_visible_in_tree())
	ok(Data.CALLINGS.keys().all(func(k): return button.call(k) != null and not button.call(k).disabled), "six to take up, anywhere"); ok(not said.call("Change it at a bed"), "no word of beds yet")
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null   # as a guest, whom the host has not heard yet
	button.call("smith").pressed.emit(); ok(f.mine[0] == "smith" and s.parts.callings.now(me) == "", "it shows at once"); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	s.request(1, "calling", ["smith"]); await frames(10); ok(s.parts.callings.now(me) == "smith" and f.mine[0] == "smith" and button.call("smith") == null and said.call("Smith I"), "the host has it: %s" % [f.mine])
	ok(button.call("pilot").disabled and said.call("Change it at a bed") and not f.by_bed(), "away from a bed it cannot be changed")
	f.mine[0] = "pilot"; Net.send("calling", ["pilot"]); await frames(10); ok(f.mine[0] == "smith" and s.parts.callings.now(me) == "smith", "and the host would not: %s" % [f.mine])
	put(h, "bed", Vector2(3, 0)); await frames(40); ok(f.by_bed() and not button.call("pilot").disabled and not said.call("Change it at a bed"), "by a bed it can")
	button.call("pilot").pressed.emit(); await frames(10); ok(s.parts.callings.now(me) == "pilot" and f.mine[0] == "pilot" and said.call("Pilot I"), "changed: %s" % [f.mine])
	hud.close(); w.player.target = {use = "calling"}; w.player._use(); ok(hud.tab == "callings" and hud.win != null and f.bed_text() == "Change your calling", "the bed opens the window")
	be(h, "pilot", 400.0); await frames(10); ok(said.call("Pilot III") and w.gift("hull") == 0.5, "it grows: %s" % [f.mine])
	leave(w)
func test_calling_scribe_pays_less() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var me: Sim.P = h[2]
	var k: String = Data.TECHS.keys().filter(func(t): return not s.techs.has(t) and Data.tech_cost(t, s.crew) > 0.0)[0]; var plain: float = w.learn_cost(k)
	be(h, "scribe", 400.0); await frames(5); ok(w.learn_cost(k) < plain and is_equal_approx(w.learn_cost(k), s.tech_cost(k) * s.parts.callings.gift(me, "learn")), "%s: %.1f of %.1f" % [k, w.learn_cost(k), plain])
	put(h, "study", Vector2(3, 0)); s.level = 9; s.credits = 1e7; for i in Data.ITEMS: s.storage[i] = 100000
	var c: float = w.learn_cost(k); var had: float = s.credits; s.request(1, "research", [k]); ok(s.techs.has(k) and is_equal_approx(had - s.credits, c), "the host asks as much: %.1f, %.1f" % [had - s.credits, c])
	leave(w)
func test_calling_harvest() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var me: Sim.P = h[2]; var farm = w.feature("farm")
	var b := put(h, "field", Vector2(6, 0)); var k: String = farm.item(b); var mine_: Factory.B = w.fac.all[b.id]; mine_.data.ripe = 8; s.fac.nat.put_out(b.id, Data.IDX[k], 8); me.pack.clear(); w.my_stat()[3] = {}
	var gap := Factory.gap(mine_, w.player.p2()); ok(gap > Data.FARM.reach and gap < Data.GIFTS.tend[0], "out of the usual reach: %.1f" % gap); ok(farm.offer(mine_).is_empty(), "nothing to reach for")
	be(h, "husbandman", 100.0); await frames(5); mine_.data.ripe = 8; w.my_stat()[3] = {}; var t: Dictionary = farm.offer(mine_)
	ok(t.get("use", "") == "tend" and String(t.text).begins_with("Harvest 10 "), "a husbandman at II: %s" % [t])
	var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; w.guess.act("tend", [b.id]); var guessed: int = w.my_stat()[3].get(k, 0); Net.sim = s; Net.multiplayer.multiplayer_peer = line
	s.request(1, "tend", [b.id]); ok(guessed == 10 and me.pack.get(k, 0) == 10, "guessed %d, given %d" % [guessed, me.pack.get(k, 0)])
	leave(w)
func test_calling_calms() -> void:
	var h: Array = await world_(); var w: World = h[0]; var s: Sim = h[1]; var me: Sim.P = h[2]; var f = h[3]
	var e := s.spawn_worm(me.p2() + Vector2(40, 0)); var id: int = e.id
	var hold := func() -> void:
		for i in 60:
			e.state = "circle"; e.t = 0.0; e.pos = me.p2() + Vector2(40, 0); await frames(1); var v: Dictionary = w.ents.view.get(id, {}); if i > 20 and v and v.state == "circle": return
	await hold.call(); ok(w.ents.view.has(id), "it is seen")
	var o: Vector3 = w.player.pos + Vector3.UP * 1.6; var dir: Vector3 = (w.terrain.at(w.ents.view[id].pos) + Vector3.UP * 2.0 - o).normalized()
	ok(f.aim(o, dir).is_empty(), "nothing for who is no shepherd")
	be(h, "shepherd", 0.0); await frames(2); var t: Dictionary = w.aim(o, dir)
	ok(t.get("use", "") == "calm" and t.id == id and t.text == "Calm the serpent" and f.aim(o, -dir).is_empty(), "offered where you look: %s" % [t])
	ok(f.use(t) and e.state == "leave" and f.mine[2] > 290.0, "it goes: %s, %.0f s" % [e.state, f.mine[2]])
	await hold.call(); t = f.aim(o, dir); ok(t.get("use", "") == "" and String(t.get("text", "")).begins_with("Calm the serpent   in "), "not the next one yet: %s" % [t])
	leave(w)
