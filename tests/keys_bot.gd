extends "res://tests/pad_bot.gd"
## Windows and menus by the keys alone: key events go in at the very front, and everything after that is the game. Starts in
## the title menu. `press` takes the names of buttons, so that `go` and `in_menu` of the controller's bot walk here too.

const NAMED := {up = KEY_UP, down = KEY_DOWN, left = KEY_LEFT, right = KEY_RIGHT, a = KEY_ENTER}
func run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; looks()
	await title(); await world()
	print("BOT keys %s" % ("OK" if good else "FAILED"))
	await wait(0.2); get_tree().quit(0 if good else 1)
func stroke(k: int, down: bool, shown := 0) -> void:
	var e := InputEventKey.new(); e.pressed = down; e.physical_keycode = k & KEY_CODE_MASK; e.keycode = e.physical_keycode; e.unicode = shown; e.shift_pressed = k & KEY_MASK_SHIFT != 0; e.ctrl_pressed = k & KEY_MASK_CTRL != 0; Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k: int, shown := 0) -> void: stroke(k, true, shown); await frames(3); stroke(k, false); await frames(4)
func press(b: String, _n := 3) -> void: await tap(NAMED[b])
## Tab round the window to the first control that fits.
func tab_to(fits: Callable) -> bool:
	for i in 300:
		if is_instance_valid(Pad.at) and fits.call(Pad.at): return true
		await tap(KEY_TAB)
	return false
func named(says: String) -> bool: return await tab_to(func(c): return words(c) == says)
func mouse_moves() -> void:
	await wait(0.4); var e := InputEventMouseMotion.new(); e.relative = Vector2(40, 0); Input.parse_input_event(e); Input.flush_buffered_events(); await frames(3)

func title() -> void:
	await wait(0.5); var m = get_parent().menu; await tap(KEY_ENTER); await tap(KEY_SPACE); check("no highlight before an arrow, and Enter presses nothing", not Pad.keys and Pad.at == null and m.page == "home")
	await tap(KEY_DOWN); check("an arrow shows the highlight on %s" % words(Pad.at), Pad.keys and not Pad.on and Pad.at != null and Pad.view.pen.visible)
	var one := Pad.at; await tap(KEY_DOWN); check("the next one moves it", Pad.at != one); await tap(KEY_MASK_SHIFT | KEY_TAB); check("Shift+Tab goes back", Pad.at == one)
	check("hints still name keys: %s" % Pad.view.keys.text, Pad.say("{hit}") == "LEFT MOUSE" and Pad.view.keys.text.begins_with("{ENTER} choose"))
	await mouse_moves(); check("the mouse moves: highlight gone", not Pad.keys and not Pad.view.pen.visible); var was_at := Pad.at; await tap(KEY_UP); check("and back where it was", Pad.keys and Pad.at == was_at)
	check("reach Settings", await in_menu("Settings")); await tap(KEY_ENTER); check("Enter opens it", m.page == "settings" and Pad.keys)
	var h = m.hud_tools; for i in 7: if ["Display", "Lighting", "World", "Game", "Controls", "Sound", "Keys"][h.set_tab] != "Controls": await tap(KEY_MASK_CTRL | KEY_TAB)
	check("Ctrl+Tab turns to Controls", h.set_tab == 4); check("reach a slider", await tab_to(func(c): return c is Slider))
	var was: float = Settings.v.sens; await tap(KEY_RIGHT); check("right raises it: %.2f to %.2f" % [was, Settings.v.sens], Settings.v.sens > was); await tap(KEY_LEFT); check("left lowers it", is_equal_approx(Settings.v.sens, was))
	await tap(KEY_MASK_CTRL | KEY_TAB); await tap(KEY_MASK_CTRL | KEY_TAB); check("on to the keys", h.set_tab == 6)
	await tap(KEY_END); var sc: ScrollContainer = Pad._list(); var low := sc.scroll_vertical; await tap(KEY_HOME); check("End and Home scroll: %d, %d" % [low, sc.scroll_vertical], low > 100 and sc.scroll_vertical == 0); await tap(KEY_PAGEDOWN); check("PageDown by a page", sc.scroll_vertical > 100); await tap(KEY_HOME)
	var forward := func(c: Control) -> bool: return c.get_meta("what", "") == "forward"
	check("reach the key of walking", await tab_to(forward)); var at := Pad.at; await tap(KEY_ENTER); check("it waits for a key", Binds.grabbing); await tap(KEY_DOWN); check("and gets the arrow, not the highlight", Binds.code("forward") == KEY_DOWN and Pad.at == at)
	await tap(KEY_ENTER); await tap(KEY_ESCAPE); check("Escape gives up, the page stays", not Binds.grabbing and m.page == "settings" and Binds.code("forward") == KEY_DOWN); Binds.as_it_was()
	await tap(KEY_MASK_CTRL | KEY_TAB); check("and round to the first page", h.set_tab == 0); check("reach Done", await named("Done")); await tap(KEY_SPACE); check("Space closes it: %s" % m.page, m.page == "home")
	check("reach Wiki", await named("Wiki")); await tap(KEY_ENTER); await wait(0.3); check("the wiki does not start typing by itself", m.page == "wiki" and not get_viewport().gui_get_focus_owner() is LineEdit)
	check("reach the search", await tab_to(func(c): return c is LineEdit)); var typed := Pad.at as LineEdit; await tap(KEY_ENTER); check("Enter starts typing, with no letters on screen", typed.is_editing() and not Pad.typing())
	for c in "eden": await tap(OS.find_keycode_from_string(c.to_upper()), c.unicode_at(0))
	await tap(KEY_SPACE, 32); await tap(KEY_LEFT); await tap(KEY_HOME); await tap(KEY_END); await tap(KEY_UP); check("arrows and Space belong to the field: '%s'" % typed.text, typed.text == "eden " and Pad.at == typed and typed.is_editing())
	await tap(KEY_ESCAPE); await frames(3); check("Escape leaves it", not typed.is_editing() and not typed.has_focus() and Pad.keys)
	await tap(KEY_ENTER); await tap(KEY_TAB); check("so does Tab, to the next one", not typed.has_focus() and Pad.at != typed)
	m.go("home"); await frames(4)

func world() -> void:
	Net.stop(false); Net.host({seed = 5, crew = 0, name = "bot"}, false); await frames(3); var end := Time.get_ticks_msec() + 60000; while (get_parent().world == null or Net.hold) and Time.get_ticks_msec() < end: await frames(1)
	w = get_parent().world; Net.sim.old_hub(); w.placed(Net.sim.fac.save()[0].slice(0, 7), false); Net.sim.raid_t = 1e9; await wait(0.8); var hud = w.hud
	await tap(KEY_DOWN); await tap(KEY_TAB); await tap(KEY_MASK_SHIFT | KEY_TAB); check("with no window open keys are the game's", not Pad.keys and w.player.control and hud.win == null)
	if w.player.overview: await tap(KEY_TAB)
	Net.sim.storage.merge({ore_fe = 99, ore_cu = 99}, true); await tap(Binds.code("research")); await wait(0.6); check("T opens research", hud.tab == "research")
	await tap(KEY_DOWN); check("an arrow shows the highlight", Pad.keys and Pad.root() == hud.win and hud.win.is_ancestor_of(Pad.at))
	var sought: LineEdit = hud._field(); check("reach its search", await tab_to(func(c): return c == sought)); await tap(KEY_ENTER); await tap(KEY_T, 116); check("T is typed, the window stays", hud.tab == "research" and sought.text == "t"); await tap(KEY_ESCAPE); await frames(3); check("Escape leaves the field, not the window", hud.win != null and not sought.has_focus()); Search.wipe(sought)
	await tap(Binds.code("research")); check("T closes it, and the highlight with it", hud.win == null and not Pad.keys and w.player.control)
	await tap(KEY_ESCAPE); await wait(0.3); check("Escape opens the menu", hud.tab == "pause"); await tap(KEY_DOWN); check("reach Settings there", await named("Settings")); await tap(KEY_ENTER); await wait(0.2); check("opens", hud.tab == "settings" and Pad.keys); await tap(KEY_ESCAPE); check("Escape closes", hud.win == null and not Pad.keys)
	await tap(Binds.code("build")); await wait(0.6); await tap(KEY_RIGHT); check("reach a card", await tab_to(func(c): return c.has_meta("building"))); var kind: String = Pad.at.get_meta("building"); var aimed := [0]; if await tab_to(func(c): return c.has_meta("also")): Pad.at.get_meta("also").pressed.connect(func(): aimed[0] += 1); await tap(KEY_MASK_SHIFT | KEY_ENTER); check("Shift+Enter presses the goal on a card", aimed[0] == 1 and hud.tab == "build"); await tap(KEY_MASK_SHIFT | KEY_ENTER); kind = Pad.at.get_meta("building")
	await tap(KEY_1); check("1 keeps the lit card: %s" % kind, Favourites.at(0) == kind); Favourites.flip(kind); await tap(Binds.code("build"))
	await tap(Binds.code("map")); await wait(0.4); await tap(KEY_DOWN); check("the map has a highlight", Pad.keys and hud.tab == "map")
	stroke(Binds.code("map_in"), true); await wait(0.5); stroke(Binds.code("map_in"), false); check("= zooms the map: %.1f x" % hud.chart.zoom, hud.chart.zoom > 1.3)
	var from: Vector2 = hud.chart.at; var lit := Pad.at; stroke(KEY_D, true); await wait(0.4); stroke(KEY_D, false); check("D moves the map, not the highlight", hud.chart.at.x > from.x and Pad.at == lit)
	Binds.put("forward", KEY_UP); from = hud.chart.at; lit = Pad.at; stroke(KEY_UP, true); await wait(0.4); stroke(KEY_UP, false); check("an arrow that walks moves the map", hud.chart.at.y < from.y and Pad.at == lit); await tap(KEY_TAB); check("and Tab gets to the controls", Pad.at != lit); Binds.as_it_was()
	var click := InputEventMouseButton.new(); click.button_index = MOUSE_BUTTON_LEFT; click.pressed = true; Input.parse_input_event(click); Input.flush_buffered_events(); await frames(2); check("a click ends it", not Pad.keys)
	await tap(KEY_TAB); check("Tab brings it back", Pad.keys); ev("up", true); ev("up", false); await frames(3); check("a controller takes over", Pad.on and not Pad.keys); await tap(KEY_UP); check("and hands back", Pad.keys and not Pad.on); await tap(Binds.code("map"))
	check("closed", hud.win == null and not Pad.keys)
