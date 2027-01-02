extends Node
## The imbuements seen: each of the twelve has its shape and picture, what is in a blade shows on it and on whom it meets, and all of it costs little. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func test_imbuements_seen() -> void:
	for id: String in Data.IMBUE:
		ok(ImbueFx.RATE.has(int(Data.IMBUE[id].num)) and ImbueFx.BIG.has(int(Data.IMBUE[id].num)), "%s has a look" % id); ok(ResourceLoader.exists("res://assets/icons/imbue_%s.png" % id), "%s has a picture" % id)
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); await frames(5)
	var arms: Feature = w.feature("arms"); var fx: ImbueFx = arms.fx; var here: Vector3 = w.player.pos
	fx.set_process(false); var figs: Array = []; var names := Data.IMBUE.keys()
	for i in 8: figs.append(w.figs.nat.spawn(0, 1.0))
	var foes: Array = []
	@warning_ignore("integer_division")
	for i in 40: var e := s.spawn("enemy", w.player.p2() + Vector2(4 + i % 8, i / 8), "raider"); e.hp = 9999.0; e.maxhp = 9999.0; foes.append(e.id)
	await frames(20)
	var bear := func() -> void:
		for i in 8: w.figs.nat.bear(figs[i], 1, 5); w.figs.nat.put(figs[i], here + Vector3(i - 4, 0, -3), 0.0, 0.0, 0, 0.0, 0.0, 1, 0.0, 0.0); fx.hold(100 + i, figs[i], [names[i], "coal" if i else "frost"])
		for id: int in foes: fx.lit[id] = Arms.BURNS | Arms.SLOWED | Arms.VENOM | Arms.GALLED | Arms.OUT
		fx.eyes = foes.slice(0, 8)
	for i in 10: bear.call(); await frames(1)
	var all := 0; var worst := 0; fx.nat.forget()
	for i in 60:
		bear.call(); var t0 := Time.get_ticks_usec(); fx.step(1.0 / 60.0); var t := Time.get_ticks_usec() - t0; all += t; worst = maxi(worst, t)
	var seen: Dictionary = fx.nat.told(); ok(fx.nat.ways()[2] == 8 * 60, "a glow round each of eight blades: %s" % [fx.nat.ways()]); ok(fx.nat.ways()[4] > 60, "wisps leave them: %s" % [fx.nat.ways()]); ok(seen.has(1) and seen.has(12) and seen.has(11) and seen.has(13) and seen.has(14), "on whom it meets: %s" % [seen])
	ok(fx.nat.riding() == 8 + 8 + 40 and fx.nat.riding() <= ImbueFx.HELD, "room for all: %d" % fx.nat.riding())
	@warning_ignore("integer_division")
	print("  imbue_fx: 8 armed, 40 ill enemies, %d us a frame on average, %d at worst" % [all / 60, worst]); ok(all / 60 < 500, "costs little: %d us" % [all / 60])   # about 55 on an idle machine; wide, for a busy one
	fx.lit = {}; fx.eyes = []; fx.nat.forget(); for i in 30: bear.call(); fx.lit = {}; fx.eyes = []; fx.step(1.0 / 60.0)
	var still: int = fx.nat.ways()[4]; for f: int in figs: w.figs.nat.restart(f)
	fx.nat.forget()
	for i in 30:
		bear.call(); fx.lit = {}; fx.eyes = []
		for k in 8: w.figs.nat.put(figs[k], here + Vector3(k - 4, 0, -3), 0.0, 0.0, 4, 0.0, 0.0, 1, 0.0, 0.0)
		w.figs.update(1.0 / 60.0, here); fx.step(1.0 / 60.0)
	ok(fx.nat.ways()[4] > still * 3 + 20, "a swing sheds many more: %d, at rest %d" % [fx.nat.ways()[4], still])
	ok(ImbueFx.pair([]) == Vector2i.ZERO and ImbueFx.pair(["frost", "bees"]) == Vector2i(2, 5), "the steel is told what is in it")
	fx.held = {}; for i in 90: fx.step(1.0 / 30.0)
	fx.nat.forget(); fx.step(1.0 / 30.0); ok(fx.nat.told().is_empty() and fx.nat.riding() == 0, "and all of it ends: %s" % [fx.nat.told()])
	fx.leap(here, here + Vector3(3, 1, 0)); ok(fx.nat.told().get(3, 0) >= 2, "the leap is seen")
	Net.stop(false); w.free()
