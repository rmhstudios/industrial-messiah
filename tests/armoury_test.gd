extends Node
## The armoury in the window of the carpenter's shop: what its buttons ask for is done, and it shows what is. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func test_armoury() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; s.parts.strongholds._look()
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); var h = w.hud; var me: String = s.players[1].name; var a: Arms = s.parts.arms
	s.level = 3; s.techs.blade2 = true; for k: String in ["plate", "gear", "steel", "quill", "blade_shard", "seal", "fang"]: s.storage[k] = 100
	var p := w.player; p.unbind(); p.pos = w.terrain.at(Vector2(40, 84)); (s.players[1] as Sim.P).pos = p.pos
	var b := s.fac.add("workshop", Factory.tile(p.pos) + Vector2i(2, 0), 0); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false)
	Armoury.page = 0; Armoury.pick = "sword"; Armoury.mark = "lightning"; await frames(20); h.refresh(); h.open("workshop"); await frames(10)
	var at := func(what: String) -> Button:
		for q: Button in h.win.find_children("*", "Button", true, false): if q.get_meta("what", "") == what and q.is_visible_in_tree(): return q
		return null
	var press := func(what: String) -> void:
		var q: Button = at.call(what); ok(q != null and not q.disabled, "can press %s" % what); if q and not q.disabled: q.pressed.emit()
		await frames(20); h.refresh(); await frames(5)
	await press.call("act"); ok(a.tier(me, "sword") == 2, "the sword is raised: %d" % a.tier(me, "sword"))
	ok(at.call("act").disabled, "tier 3 waits for its rank")
	s.level = 8; await frames(20); h.refresh(); await frames(5); await press.call("act"); ok(a.tier(me, "sword") == 3, "then it is raised")
	await press.call("imbue"); ok("lightning" in a.row(me).have, "an imbuement is made")
	await press.call("imbue"); ok(a.imbues(me, "sword") == ["lightning"], "and set: %s" % [a.imbues(me, "sword")])
	await press.call("place0"); ok(a.imbues(me, "sword") == [], "and taken out")
	await press.call("arm_fang"); await press.call("act"); ok(a.tier(me, "fang") == 2, "the fang is made a tier under the best: %d" % a.tier(me, "fang"))
	await press.call("hold1"); ok(a.row(me).hold == ["sword", "fang"], "carried second: %s" % [a.row(me).hold])
	await press.call("hold0"); ok(a.row(me).hold == ["fang", "sword"], "the two change places: %s" % [a.row(me).hold])
	await press.call("arm_abishai"); ok(at.call("act") == null, "no pattern, nothing to make")
	Net.stop(false); w.free()
