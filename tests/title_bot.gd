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
## Stands in for the one that asks GitHub, and remembers what the menu wants from it.
class Newer extends Update:
	var did := ""
	func restart() -> void: did = "restart"
	func page() -> void: did = "page"
## A newer version: on its way, ready, or only to be had by hand. In every size of tests/ui.sh.
func newer(m) -> void:
	var u := Newer.new(); var was = m.update; check("--update makes one for pictures", was != null and was.state == "coming" and m.menu.note.text == "0.9.0 is on its way, 43 %"); m.update = u; await seconds(0.1); check("nothing newer: not a word of it", m.menu.note.text == "" and not m.menu.later.visible)
	u.version = "0.10.0"; u.state = "coming"; u.share = 0.071; await seconds(0.1); check("on its way: %s" % m.menu.note.text, m.menu.note.text == "0.10.0 is on its way, 7 %" and not m.menu.later.visible); m.menu.go("credits", false); await seconds(0.1); check("only on the first page", m.menu.note.text == ""); m.menu.go("home", false)
	m.menu.notice("No answer"); u.share = 0.5; await seconds(0.1); check("it takes no other word away", m.menu.note.text == "No answer"); var panel = m.menu.panel; Pad._switch(true); m.menu.go("home", false); await seconds(0.5); check("the hint of a controller leaves it free", m.menu.note.text.begins_with("0.10.0") and Pad.view.bar.visible and m.menu.note.global_position.y + 24.0 < Pad.view.bar.position.y); m.menu.notice("No answer"); panel = m.menu.panel; Pad._focus(Pad._targets(panel).filter(func(c): return c.text == "Settings")[0]); var at: Vector2 = Pad.at.global_position; u.state = "ready"; await seconds(0.1); check("nothing moves under the mouse", Pad.at.global_position == at)
	check("the highlight stays where it was", Pad.at.text == "Settings"); Pad._go("down"); check("and a controller reaches it", Pad.at == m.menu.later); Pad._switch(false)
	check("ready: %s" % m.menu.later.text, m.menu.later.is_visible_in_tree() and m.menu.later.text == "Update to 0.10.0" and m.menu.note.text == "No answer" and m.menu.panel == panel); m.menu.later.pressed.emit(); check("and one word away", u.did == "restart")
	m.menu.go("home", false); check("it is there as soon as the page is", m.menu.later.visible); await seconds(0.1); check("on its way no more", m.menu.note.text == ""); await fits(m.menu); u.state = "byhand"; await seconds(0.1); check("by hand: %s" % m.menu.later.text, m.menu.later.text == "Get 0.10.0"); m.menu.later.pressed.emit(); check("opens the page", u.did == "page"); await fits(m.menu)
	u.state = "coming"; u.share = 1.0; await seconds(0.1); check("the word goes again", not m.menu.later.visible); await fits(m.menu); u.state = ""; await seconds(0.1); check("and the note", m.menu.note.text == ""); m.update = null; u.free(); await seconds(0.1); was.queue_free()
func fits(menu) -> void:
	var wi := get_window(); var had := [wi.content_scale_factor, wi.content_scale_aspect, wi.content_scale_size]; wi.content_scale_factor = 1.0; wi.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE   # as Director._ui does it
	if Saves.list().is_empty(): for q in ["Continue", "Load"]: menu.row.add_child(menu._word(q, func(): pass, 42))   # the page is at its fullest with a save
	for z: Vector2i in [Vector2i(1600, 900), Vector2i(1600, 1000), Vector2i(2150, 900), Vector2i(1333, 750), Vector2i(1143, 643), Vector2i(1000, 562), Vector2i(2286, 1286)]:
		wi.content_scale_size = z; await seconds(0.1); check("the size took: %s" % menu.root.size, Vector2i(menu.root.size) == z); var all := Rect2(Vector2.ZERO, menu.root.size); var low: Rect2 = menu.note.get_global_rect(); var wide: float = menu.note.get_theme_font("font").get_string_size(menu.note.text, 0, -1, 16).x; low = Rect2(low.get_center().x - wide * 0.5, low.position.y, wide, low.size.y)
		var l := Pad._targets(menu.panel); for c: Control in l:
			var r := c.get_global_rect(); check("%s: %s is cut off, %s" % [z, c.text, r], all.encloses(r)); check("%s: %s is under the note" % [z, c.text], wide == 0.0 or not low.intersects(r))
			for d: Control in l: if d != c: check("%s: %s over %s" % [z, c.text, d.text], not r.grow(-1.0).intersects(d.get_global_rect()))
	menu.go("home", false); wi.content_scale_factor = had[0]; wi.content_scale_aspect = had[1]; wi.content_scale_size = had[2]; await seconds(0.1)
func _ready() -> void:
	var m = get_parent(); await seconds(0.2); var vp := get_viewport(); var before := Saves.list().size()
	check("the menu is only a painting", m.menu != null and m.world == null and Net.sim == null and vp.disable_3d and m.menu.bg.visible); check("nothing is read before it is up", Ahead._kept.size() < 20); await newer(m)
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
