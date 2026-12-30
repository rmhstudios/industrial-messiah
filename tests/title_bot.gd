extends Node
## Goes through the menu, then starts a game from it. See tests/title.sh.
var bad := 0
func check(t: String, ok: bool) -> void:
	if not ok: bad += 1; print("FAIL ", t)
func seconds(x: float) -> void: for i in int(x * 30.0): await get_tree().process_frame
func until(f: Callable, x := 60.0) -> bool:   ## real seconds: files are read at their own speed
	var end := Time.get_ticks_msec() + x * 1000.0
	while Time.get_ticks_msec() < end:
		if f.call(): return true
		await get_tree().process_frame
	return false
func _ready() -> void:
	var m = get_parent(); await seconds(0.2); var vp := get_viewport(); var before := Saves.list().size()
	check("the menu is only a painting", m.menu != null and m.world == null and Net.sim == null and vp.disable_3d and m.menu.bg.visible); check("nothing is read before it is up", Ahead._kept.size() < 20)
	m.menu.go("likeness"); check("your likeness is ready soon", await until(func(): return m.menu.booth != null)); check("on a stage of its own, without a world", m.world == null and Net.sim == null and not vp.disable_3d and m.menu.glass.world() == m.menu.booth)
	await until(func(): return m.menu.booth.figs.dressed()); m.menu.glass._choose(Look.ROBE, 4); await seconds(0.5); check("what you choose is on", m.menu.booth.figs._on[m.menu.booth._fig].look[Look.ROBE] == 4 and World.mine()[Look.ROBE] == 4)
	m.menu.go("home"); await seconds(1.0); check("the stage is gone again", m.menu.booth == null and m.menu.glass == null and vp.disable_3d and m.menu.bg.modulate.a == 1.0); Settings.profile.look = ""
	check("all files are read while you wait", await until(m.ahead.done)); check("the first page needs no list", Saves.list().size() == before)
	Net.stop(); m._failed("No answer from 1.2.3.4:24545"); await seconds(0.5); check("it says why a crew could not be joined", m.menu.note.text != "" and m.world == null)
	# a game that is given up while its world comes up
	Net.host({seed = 3, crew = 0, name = "bot"}, false); check("nothing goes on until the world is up", Net.hold and m.world == null); await until(func(): return m.next != null); await seconds(0.1); check("the menu is gone by then", m.menu == null and Loading.now != null); var t0: float = Net.sim.time; await seconds(0.1); check("the simulation waits", Net.sim == null or not Net.hold or Net.sim.time == t0)
	Net.stop(); m._failed("The host closed the session"); await seconds(0.5); check("back in the menu, with a word why", m.menu != null and m.menu.note.text != "" and m.world == null and m.next == null and not Net.hold and m.get_children().filter(func(c): return c is World).is_empty())
	var seen := []; Net.message.connect(func(k: String, _d: Variant): seen.append(k)); m.menu._host({seed = 3, crew = 0, name = "bot"}); await until(func(): return Net.hold); Net._emit("chat", [1, "first"]); Net._emit("chat", [1, "second"])
	check("a game starts", await until(func(): return m.world != null)); check("the menu is gone and 3D is back", m.menu == null and not vp.disable_3d and m.world.hud.visible and m.world.can_process() and not Net.hold); check("what was said meanwhile is heard afterwards: %s" % [seen], seen.count("chat") == 2 and seen[0] == "welcome")
	await seconds(1.0); var t1: float = Net.sim.time; await seconds(0.5); check("time runs", Net.sim.time > t1); check("only one world is left", m.get_children().filter(func(c): return c is World).size() == 1)
	# as a guest in somebody else's game, whose word goes on while this world comes up
	Net.stop(); m._failed("bye"); await seconds(0.3); m.menu._join("127.0.0.1:%s" % m.args.crew); check("into a friend's game", await until(func(): return m.world != null)); await until(func(): return m.world.ents.people.size() == 2, 10.0)
	check("both are there", m.world.ents.people.size() == 2 and Net.sim == null and not Net.hold); check("and the host speaks", await until(func(): return Net.quiet >= 0.0 and not Net.unanswered(), 10.0))
	print("BOT title ", "FAILED" if bad else "OK"); get_tree().quit(1 if bad else 0)
