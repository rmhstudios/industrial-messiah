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
## The pages of worlds, through every answer the site can give, and in every size.
func texts(m) -> Array: return m.panel.find_children("*", "", true, false).filter(func(c): return (c is Label or c is Button) and c.is_visible_in_tree()).map(func(c): return c.text)
func press(m, t: String) -> bool:
	var l: Array = m.panel.find_children("*", "Button", true, false).filter(func(b): return b.text == t and not b.disabled); if l.is_empty(): check("there is no button %s on %s: %s" % [t, m.page, texts(m)], false); return false
	l[0].pressed.emit(); await seconds(0.1); return true
func worlds(m) -> void:
	var s = load("res://tests/site_double.gd").new(); var was := [m.me, m.there]; m.me.changed.disconnect(m._someone); m.me = s; m.there = s; s.changed.connect(m._someone); m.go("worlds", false); var pic := func(n: String) -> void: if m.root.size.x > 0 and OS.has_environment("PICS"): await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_environment("PICS") + "/" + n + ".png")
	check("whoever is not signed in is not asked anything else", "Sign in with RMH Studios" in texts(m) and "Address" in texts(m) and not "New world" in texts(m) and s.did.is_empty()); await room(m); await pic.call("worlds_out")
	await press(m, "Sign in with RMH Studios"); check("on in the browser", s.did == [["sign_in"]] and "Go on in your browser" in texts(m)); await room(m); await pic.call("worlds_asking"); await press(m, "Cancel"); check("back again", "Sign in with RMH Studios" in texts(m)); s.be("out", "RMH Studios does not answer"); check("it says why not", m.note.text == "RMH Studios does not answer")
	s.did.clear(); s.be("in"); await seconds(0.1); check("who is in sees their worlds: %s" % [texts(m)], s.did == [["mine"]] and "The Long River" in texts(m) and "3 of 8" in texts(m) and "KQ7M-2XHD" not in texts(m)); check("a lock where there is a password", m.panel.find_children("*", "", true, false).filter(func(c): return c is UI.Lock).size() == 2); await room(m); await pic.call("worlds")
	s.did.clear(); await press(m, "Everybody's"); check("the others: %s" % [s.did], s.did == [["list", "", ""]] and "Bethel 3" in texts(m) and not "Change" in texts(m)); await room(m); await pic.call("worlds_all"); await press(m, "More"); check("and more", s.did[-1] == ["list", "", "x"] and texts(m).count("Bethel 3") == 2 and not "More" in texts(m))
	var e: LineEdit = m.panel.find_children("*", "LineEdit", true, false).filter(func(x): return x.placeholder_text == "Search")[0]; e.text = "beth"; e.text_changed.emit("beth"); await seconds(0.6); check("a search waits until the fingers rest: %s" % [s.did], s.did[-1] == ["list", "beth", ""] and is_instance_valid(e) and e.is_inside_tree())
	m.code = "nonsense"; m._by_code(); check("no code in it", m.note.text != "" and s.did[-1][0] == "list"); s.fail = {enter = {error = "This world has a password", code = "password_needed"}}; m.code = " https://example.test/kq7m-2xhd "; await press(m, "Join"); check("a link will do, and then the password is asked for", s.did[-1] == ["enter", {code = "KQ7M-2XHD"}] and m.page == "knock" and m.note.text == ""); await room(m); await pic.call("worlds_password")
	s.fail = {enter = {error = "Wrong password", code = "wrong_password"}}; m.secret = "psst"; await press(m, "Join"); check("it goes along: %s" % [s.did[-1]], s.did[-1] == ["enter", {code = "KQ7M-2XHD", password = "psst"}]); check("wrong: once more", m.page == "knock" and m.note.text == "Wrong password" and m.secret == "")
	s.fail = {enter = {error = "This world is full", code = "full"}}; m.pad_back(); check("back leads to the worlds", m.page == "worlds"); await seconds(0.1); m.tab = 0; m.go("worlds", false); await seconds(0.1); m._enter({id = "w1", name = "x"}); await seconds(0.1); check("full: it says so and stays", m.page == "worlds" and m.note.text == "This world is full"); s.busy = "Looking for the way in"; await seconds(0.1); check("it says what is under way", m.note.text == s.busy); m.note.text = s.busy; s.did.clear(); m._enter({id = "w2"}); check("one thing at a time", s.did.is_empty()); s.busy = ""; await seconds(0.1); check("and no longer than that", m.note.text == ""); s.fail = {}
	await press(m, "New world"); m.made.name = "Eden"; await press(m, "Everybody"); m.made.password = "p"; await room(m); await pic.call("worlds_new"); s.did.clear(); await press(m, "Land"); check("made, and in: %s" % [s.did], s.did.slice(0, 2) == [["create", "Eden", "public", "p", ""], ["enter", {id = "w9"}]])
	m.go("worlds", false); await seconds(0.1); s.did.clear(); await press(m, "Change"); check("the page of one's own world", m.page == "own" and "KQ7M-2XHD" in texts(m)); await room(m); await pic.call("worlds_own"); await press(m, "Copy link"); check("copied", m.note.text == "Link copied"); await press(m, "New code"); await press(m, "Whoever has the code"); await press(m, "Take away"); m.made = {name = "Kidron", password = "new"}; await press(m, "Save"); check("every wish arrives: %s" % [s.did], s.did == [["change", "w1", {newCode = true}], ["change", "w1", {visibility = "unlisted"}], ["change", "w1", {password = null}], ["change", "w1", {name = "Kidron", password = "new"}]]); check("and is confirmed", m.note.text == "Saved" and m.made.password == "")
	await press(m, "Keep a copy"); check("a copy: %s" % m.note.text, s.did[-1] == ["keep_copy", "w1"] and m.note.text.ends_with("Garden")); await press(m, "Earlier saves"); check("earlier saves", s.did[-1] == ["saves", "w1"] and texts(m).count("Go back to it") == 10); await room(m); await pic.call("worlds_saves"); s.fail = {restore = {error = "Somebody is in it", code = "bad_input"}}; await press(m, "Go back to it"); check("not while somebody is in", m.page == "stored" and m.note.text == "Somebody is in it"); s.fail = {}; await press(m, "Go back to it"); check("gone back", s.did[-1] == ["restore", "w1", "s0"] and m.page == "own")
	await press(m, "Delete"); check("it asks before", m.page == "drop" and s.did[-1][0] == "restore"); await room(m); await pic.call("worlds_delete"); await press(m, "Delete"); await seconds(0.1); check("gone", ["remove", "w1"] in s.did and m.page == "worlds" and not "The Long River" in texts(m)); await press(m, "Forget"); check("and no longer in that one", ["forget", "w3"] in s.did)
	s.fail = {mine = {error = "RMH Studios does not answer", code = ""}}; m.go("worlds", false); await seconds(0.1); check("the site is away: %s" % m.note.text, m.note.text == "RMH Studios does not answer"); s.fail = {}; await press(m, "By address"); check("the way without the site", "Connect" in texts(m)); await room(m); await pic.call("worlds_address"); m.pad_back(); await seconds(0.1); await press(m, "Sign out"); check("signed out", s.did[-1] == ["sign_out"] and "Sign in with RMH Studios" in texts(m))
	s.changed.disconnect(m._someone); m.me = was[0]; m.there = was[1]; m.me.changed.connect(m._someone); m._got = {}; m.tab = 0; m.go("home", false); await seconds(0.1)
## Nothing of the page is cut off or over something else, in every size of tests/ui.sh.
func room(m) -> void:
	await seconds(0.4); var wi := get_window(); var had := [wi.content_scale_factor, wi.content_scale_aspect, wi.content_scale_size]; wi.content_scale_factor = 1.0; wi.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	for z: Vector2i in [Vector2i(1600, 900), Vector2i(1600, 1000), Vector2i(2150, 900), Vector2i(1333, 750), Vector2i(1143, 643), Vector2i(1000, 562), Vector2i(2286, 1286)]:
		wi.content_scale_size = z; await seconds(0.1); var g: Control = m.panel; var all := Rect2(Vector2.ZERO, m.root.size).grow(1.0); var box := g.get_global_rect(); check("%s, %s: the page is cut off, %s" % [m.page, z, box], all.encloses(box)); check("%s: it is as large as what is in it, %s in %s" % [m.page, g.get_combined_minimum_size(), g.size], g.size.x <= g.custom_minimum_size.x + 1.0 and g.size.y <= g.custom_minimum_size.y + 1.0)
		var l: Array = g.find_children("*", "", true, false).filter(func(c): return (c is Button or c is Label or c is LineEdit or c is UI.Lock) and c.is_visible_in_tree() and not c.get_parent() is Button and not c.get_parent() is OptionButton and not in_shelf(c))
		for i in l.size():
			var r: Rect2 = l[i].get_global_rect(); check("%s, %s: %s sticks out" % [m.page, z, l[i].get("text")], box.grow(1.0).encloses(r))
			for k in range(i + 1, l.size()): check("%s, %s: %s over %s" % [m.page, z, l[i].get("text"), l[k].get("text")], not r.grow(-1.0).intersects(l[k].get_global_rect()))
	wi.content_scale_factor = had[0]; wi.content_scale_aspect = had[1]; wi.content_scale_size = had[2]; await seconds(0.1)
	if m._shelf: for row in m._shelf.get_children(): check("%s: a row is as wide as the list, %s in %s" % [m.page, row.size.x, m._shelf.get_parent().size.x], row.size.x <= m._shelf.get_parent().size.x + 1.0)
func in_shelf(c: Control) -> bool:
	var n: Node = c; while n and not n is ScrollContainer: n = n.get_parent()
	return n != null
func _ready() -> void:
	var m = get_parent(); await seconds(0.2); var vp := get_viewport(); var before := Saves.list().size()
	check("the menu is only a painting", m.menu != null and m.world == null and Net.sim == null and vp.disable_3d and m.menu.bg.visible); check("nothing is read before it is up", Ahead._kept.size() < 20); await newer(m); await worlds(m.menu)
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
