extends "res://tests/view_spec.gd"
## The console's window and what it does on this machine.

# ---------------------------------------------------------------- the console
func words_(t: String) -> void: for l in t: await tap_(KEY_SPACE if l == " " else OS.find_keycode_from_string(l) as Key, l)
func console_() -> void: Con.close(); Con.deaf = false; Con.wipe(); Con.past = []; Con.place = Rect2(); Con._far.clear()
func quiet_() -> void: Con.close(); Con.deaf = true; Con.w = null; Con.wipe(); Con.past = []; Con.place = Rect2(); Pad.on = false
func test_console_key() -> void:
	console_(); await tap_(KEY_QUOTELEFT, "`"); ok(Con.shown() and Con.typing() and Con.view.entry.text == "" and Con.view.entry.is_editing(), "opens in the menu, and does not write itself: \"%s\"" % Con.view.entry.text)
	await tap_(KEY_G, "ĝ"); ok(Con.view.entry.text == "g", "nor its sign on the first letter: \"%s\"" % Con.view.entry.text); await tap_(KEY_E, "ê"); ok(Con.view.entry.text == "gê", "later ones are meant"); await tap_(KEY_QUOTELEFT, "^", true); ok(not Con.shown(), "closes, with Shift too")
	await tap_(KEY_QUOTELEFT); ok(Con.shown() and Con.view.entry.text == "", "empty again"); await tap_(KEY_ESCAPE); ok(not Con.shown(), "Escape closes it")
	Settings.v.console = false; await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "not when it is off"); Con.run("showconsole"); ok(not Con.shown(), "nor by its command"); Con.run("con_enable 1"); ok(Settings.v.console, "until somebody wants it"); Con.run("showconsole"); ok(Con.shown(), "then it does"); Con.run("con_enable 0"); await frames(2); ok(not Con.shown(), "and it goes when it is turned off"); Settings.v.console = true
	for q in ["dedicated", "title"]: Net.set(q, true); await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "not when " + q); Net.set(q, false)
	Con.deaf = true; await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "nor without a picture"); Con.deaf = false; Pad.on = true; Con.open(); ok(Con.shown() and not Pad.on, "the keyboard takes over"); Pad.switch_to(true); ok(not Con.shown(), "a controller closes it"); quiet_()
func test_console_world() -> void:
	console_(); var w := world(); Con.w = w; await frames(3); var h = w.hud; var p := w.player; Con.close(); h.close(); var free := func() -> bool: return Pad.free_to_move
	ok(p.control and not free.call(), "playing"); p.lmb = true; key_(KEY_W, true); await frames(2); ok(p.key("forward"), "walks"); await tap_(KEY_QUOTELEFT); ok(Con.shown() and not p.control and not p.lmb and not p.key("forward") and free.call(), "nothing stays held")
	var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.unicode = 119; e.pressed = true; e.echo = true; Input.parse_input_event(e); await frames(2); ok(Con.view.entry.text == "", "nor does it go on into the line"); key_(KEY_W, false)
	await words_("bt1"); ok(h.win == null and p.weapon == 0 and Con.view.entry.text == "bt1", "no window opens under it: \"%s\"" % Con.view.entry.text); await tap_(KEY_F1); ok(h.root.visible, "nor F1")
	Con.view.text.grab_focus(); await tap_(KEY_M, "m"); ok(h.win == null and Con.view.entry.text == "bt1m", "a letter finds its way back to the line"); p.control = true; Pad.mouse(false); await frames(2); ok(not p.control and free.call(), "whoever sets the player free has to wait"); await tap_(KEY_ESCAPE)
	ok(not Con.shown() and h.win == null and p.control and not free.call(), "Escape opens no menu, and you go on")
	# over a window, which goes while it is up
	await tap_(KEY_B); ok(h.win != null, "build"); Con.open(); await frames(2); Con.close(); ok(h.win != null and not p.control and free.call(), "the window has its state back"); Con.open(); h.close(); await frames(2); ok(not p.control and free.call(), "it closes underneath"); Con.close(); ok(p.control and not free.call(), "then nothing holds you")
	Con.open(); h.open("map"); Con.close(); ok(h.win != null and not p.control and free.call(), "one that came meanwhile has you"); h.close()
	h._chat(true); Con.open(); await words_("a"); ok(h.chat.text == "" and h.chat.visible, "the talk hears nothing"); Con.close(); ok(not p.control and free.call() and h.chat.has_focus() and h.chat.is_editing(), "and goes on after it"); h._chat(false)
	p.dead = true; await tap_(KEY_QUOTELEFT); ok(Con.shown(), "when fallen"); p.dead = false; Con.close(); h.freeze(true); await tap_(KEY_QUOTELEFT); ok(Con.shown(), "while the world stands still"); await tap_(KEY_QUOTELEFT); ok(not Con.shown(), "and closes"); h.freeze(false)
	w.on_message("vote", ["ui", "Which?", ["One", "Two"], 30.0, true]); w.feature("votes").step(9.0); Con.open(); await words_("1"); ok(w.feature("votes").picked < 0 and Con.view.entry.text == "1", "a digit answers no question"); Con.view.text.grab_focus(); await words_("2"); ok(w.feature("votes").picked < 0, "nor from the log"); Con.close(); w.on_message("vote_end", ["ui", -2, []])
	w.feature("beasts")._open("hart"); await frames(2); Con.open(); await frames(2); await words_("x"); ok(Con.view.entry.text == "x" and w.feature("beasts").edit.text == "", "a name that is asked for waits: \"%s\"" % Con.view.entry.text); await tap_(KEY_ESCAPE); ok(w.feature("beasts").open_ and not Con.shown() and free.call(), "Escape was for the console"); w.feature("beasts").drop()
	# the world goes, and another one comes
	await frames(2); Con.open(); leave(w); await frames(2); ok(Con.shown() and Con._playing() == false, "the world is gone, the console is not"); Con.run("echo still"); ok(Con.log[-1][0] == "still", "and answers"); w = world(); Con.w = w; await frames(3); ok(Con.shown() and not w.player.control and Pad.free_to_move, "over the next one"); Con.close(); ok(w.player.control and not Pad.free_to_move, "which is yours when it closes"); Con.w = null; leave(w); Con.open(); Con.close(); ok(Pad.free_to_move, "without a world the pointer is free"); quiet_()
## `benchmark` starts a game of its own, so never beside a garden, and brings back what that one wrote.
func test_console_benchmark() -> void:
	console_(); var w := world(); Con.w = w; await frames(2); Con.run("benchmark"); ok(ConCommands._lap == 0 and "Only from the menu" in Con.log[-1][0], "not beside a garden: %s" % [Con.log]); leave(w); await frames(2)
	DirAccess.remove_absolute(ConCommands.LAP); ConCommands._lap = 999999999; ConCommands._landed(); ok(ConCommands._lap == 0 and "before the end" in Con.log[-1][0], "closed too soon")
	_put_file(ConCommands.LAP, "60 fps"); ConCommands._lap = 999999999; ConCommands._landed(); ok("60 fps" in Con.log[-2][0], "what it found"); DirAccess.remove_absolute(ConCommands.LAP); console_()
func test_console_loading() -> void:
	console_(); var l := Loading.open(get_tree()); await frames(2); await tap_(KEY_QUOTELEFT); ok(Con.shown() and Con.view.layer > l.layer, "over the loading picture"); var w := World.new(); add_child(w); ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var d: Dictionary = Net.sim.views.welcome(1); d.you = 1; d.pos = Net.sim.players[1].pos; Con.w = w; w.up(d)
	var count := 0; while w.soft: await frames(1); count += 1; if count % 3 == 0: Con.close(); Con.open()
	ok(count > 5 and Con.shown() and not w.player.control and Pad.free_to_move, "opened and closed all the while: %d" % count); Con.close(); ok(w.player.control and not Pad.free_to_move, "then you play"); Loading.done(); if is_instance_valid(l): l.queue_free()
	Con.w = null; leave(w); quiet_()
func test_console_line() -> void:
	console_(); var got := []; for k in ["zz_ark", "zz_bell", "zz_crook"]: Con.c.add_cmd(k, func(a, _r): got.append([k, a]))
	Con.c.add_var("zz_dew", "5"); Con.open(); var v = Con.view; await words_("zz"); ok(v.list.visible and v._rows.size() == 4 and v._worth[3].text == "5", "completes, with values: %s" % [v._rows]); await tap_(KEY_TAB); ok(v.entry.text == "zz_ark", "Tab takes the first"); await tap_(KEY_DOWN); ok(v.entry.text == "zz_bell", "down the next"); await tap_(KEY_UP); await tap_(KEY_UP); ok(v.entry.text == "zz_dew", "up goes round: " + v.entry.text); await tap_(KEY_TAB, "", true); ok(v.entry.text == "zz_crook", "Shift and Tab back"); ok(v.list.visible and v.list.get_global_rect().end.y <= v.entry.global_position.y, "the list stands on the line")
	v._btns[1].pressed.emit(); await frames(1); ok(v.entry.text == "zz_bell", "a click takes one"); await words_(" 7"); await tap_(KEY_ENTER); ok(got.size() == 1 and got[0][0] == "zz_bell" and Array(got[0][1]) == ["7"] and v.entry.text == "" and not v.list.visible and v.entry.is_editing(), "Enter runs it: %s" % [got]); ok(Con.log[-1] == ["] zz_bell 7", "echo"], "%s" % [Con.log[-1]])
	await words_("zz"); await tap_(KEY_ESCAPE); ok(Con.shown() and not v.list.visible and v.entry.text == "zz", "Escape closes the list first"); v._line(""); Con.run("zz_ark"); Con.run("zz_ark"); v._hi = Con.past.size(); ok(Con.past == ["zz_bell 7", "zz_ark"], "remembered once"); await tap_(KEY_UP); await tap_(KEY_UP); await tap_(KEY_UP); ok(v.entry.text == "zz_bell 7" and not v.list.visible, "back to the first line: " + v.entry.text); await tap_(KEY_DOWN); ok(v.entry.text == "zz_ark", "and on"); await tap_(KEY_DOWN); await tap_(KEY_DOWN); ok(v.entry.text == "", "to the empty one")
	for i in 30: Con.c.add_cmd("zy_%02d" % i, func(_a, _r): pass)
	v._line("zy"); v._ask(); ok(v._btns.filter(func(b): return b.visible).size() == v.ROWS, "twelve at most"); for i in 20: v._step(1)
	ok(v.entry.text == "zy_19" and v._btns.any(func(b): return b.visible and v._names[v._btns.find(b)].text == "zy_19"), "and it rolls along"); v._line("  "); v.submit(); ok(Con.past.size() == 2, "nothing is no line")
	for q in [["zz_ark", false], ["zz_secret lilies", true], ["ZZ_Secret \"li; lies\"", true], ["echo a; zz_secret lilies; echo lilies2", true], ["alias x \"zz_secret lilies\"", true], ["bind k \"echo a; zz_secret lilies\"", true], ["zz_secret\"lilies\"", true], ["\"zz_secret\" lilies", true], ["zz_secret", false], ["zz_secrets lilies", false], ["toggle zz_secret lilies roses", true]]:
		Con.c.add_var("zz_secret", "", "", Cvars.PROTECTED); Con.wipe(); Con.past = []; Con._veiled = {}; Con.run(q[0]); var said: String = Con.log[0][0]; ok((said != "] " + q[0]) == q[1] and not (q[1] and said.contains("lilies") and not q[0].contains("lilies2")), "%s -> %s" % [q[0], said])
		Con._store("user://zz_console.cfg"); var kept: Array = Con.past; Con.past = []; Con._recall("user://zz_console.cfg"); ok(Con.past == ([] if q[1] else [q[0]]) and kept == [q[0]], "on the disk: %s" % [Con.past])
	Con.wipe(); Con.c.run("alias x"); ok(Con.log.size() == 1 and not Con.log[0][0].contains("lilies"), "an alias that is listed: %s" % [Con.log]); Con.wipe(); Con.c.run("zz_secret"); Con.c.run("cvarlist zz_"); ok(Con.log[0][0].contains("PROTECTED***\"") and Con.log.any(func(q): return q[0].begins_with("zz_secret\t: ***")), "and what may be read stays: %s" % [Con.log])
	Con.past = range(200).map(func(i): return "echo %d" % i); Con.place = Rect2(30, 40, 600, 400); Con._store("user://zz_console.cfg"); Con.past = []; Con.place = Rect2(); Con._recall("user://zz_console.cfg"); ok(Con.past.size() == Con.PAST and Con.past[-1] == "echo 199" and Con.place == Rect2(30, 40, 600, 400), "64 lines and its place come back")
	var f := FileAccess.open("user://zz_console.cfg", FileAccess.WRITE); f.store_string("[console]\nplace=\"x\"\npast=[1, \"echo a\", null]"); f.close(); Con.past = []; Con.place = Rect2(); Con._recall("user://zz_console.cfg"); ok(Con.past == ["echo a"] and Con.place == Rect2(), "a strange file is borne"); DirAccess.remove_absolute("user://zz_console.cfg")
	for k in Con.c.cmds.keys() + Con.c.vars.keys(): if k.begins_with("zz_") or k.begins_with("zy_"): Con.c.cmds.erase(k); Con.c.vars.erase(k)
	Con.c.aliases.clear(); Con.c._names.clear(); quiet_()
func test_console_list() -> void:
	console_(); for i in 40: Con.c.add_cmd("zy_%02d" % i, func(_a, _r): pass)
	Con.open(); var v = Con.view; for i in 100: Con.say("row %d" % i)
	await frames(5); v._line("zy"); v._ask(); await frames(2); ok(v.bar.visible and v._names[0].text == "zy_00" and v.list.get_global_rect().encloses(v.bar.get_global_rect()), "one sees that there is more")
	var turn := func(b: MouseButton, at: Vector2) -> void:
		for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = at; e.global_position = at; v.get_viewport().push_input(e, true)
		await frames(1)
	var mid: Vector2 = v._btns[4].get_global_rect().get_center(); var was: float = v.text.get_v_scroll_bar().value; await turn.call(MOUSE_BUTTON_WHEEL_DOWN, mid); ok(v._names[0].text == "zy_03" and v.bar.value == 3.0, "the wheel goes on: " + v._names[0].text); ok(v.get_viewport().is_input_handled(), "and nothing below hears it")
	for i in 20: await turn.call(MOUSE_BUTTON_WHEEL_DOWN, mid)
	ok(v._names[v.ROWS - 1].text == "zy_39", "to the last: " + v._names[v.ROWS - 1].text); for i in 20: await turn.call(MOUSE_BUTTON_WHEEL_UP, mid)
	ok(v._names[0].text == "zy_00" and v.text.get_v_scroll_bar().value == was and v.entry.text == "zy", "and back, the log stays"); v.bar.value = 9.0; ok(v._names[0].text == "zy_09", "its bar can be pulled"); await turn.call(MOUSE_BUTTON_LEFT, mid); ok(v.entry.text == "zy_13", "a click takes what stands there: " + v.entry.text)
	v._line("zy"); v._ask(); v._step(1); await turn.call(MOUSE_BUTTON_WHEEL_DOWN, mid); ok(v._names[0].text == "zy_03", "away from the row the keys are at"); v._step(1); ok(v._names[0].text == "zy_01" and v._pick == 1, "which comes back with them: " + v._names[0].text)
	var look := func(i: int, k: String) -> StyleBox: return v._btns[i].get_theme_stylebox(k)
	ok(look.call(0, "normal") != look.call(1, "hover") and look.call(1, "hover").low == UI.WARM and look.call(0, "normal").bar == UI.SPICE and look.call(1, "hover").bar.a == 0.0, "chosen is not pointed at")
	v._line("zy_3"); v._ask(); ok(not v.bar.visible, "no bar when all are there")
	Con.place = Rect2(20, 20, 1, 1); v._lay(); v._rows = [["a_name_that_is_longer_than_the_smallest_window_is_wide", "MetalFX Temporal"], ["x", "a value that is longer than the smallest window is wide, all of it and more"], ["cl_showfps", "1"]]; v._put_list(); await frames(2)
	for i in 3: ok(v._names[i].get_global_rect().end.x <= v._worth[i].get_global_rect().position.x and v._names[i].size.x > 8.0 and v._btns[i].get_global_rect().encloses(v._worth[i].get_global_rect()), "the name ends before the value: %s %s" % [v._names[i].get_global_rect(), v._worth[i].get_global_rect()])
	# what stands in the log
	var f := UI.font("num", 500); var stops: PackedFloat32Array = v.text.tab_stops
	for q in Con.c.vars.values(): for o in q.options + [q.def]: ok(f.get_string_size(q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x < stops[0] and f.get_string_size(": " + o, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x < stops[1], "fits its column: %s %s" % [q.name, o])
	for k in UI.SAYS: for g: Color in [UI.SUNK, UI.MARK]: var a := g.srgb_to_linear().get_luminance() + 0.05; var b: float = UI.SAYS[k].srgb_to_linear().get_luminance() + 0.05; ok(a / b >= 4.5, "\"%s\" can be read on %s: %.2f" % [k, g.to_html(false), a / b])
	for k in Con.c.cmds.keys(): if k.begins_with("zy_"): Con.c.cmds.erase(k)
	Con.c._names.clear(); quiet_()
func test_console_place() -> void:
	console_(); Con.open(); var v = Con.view; var room: Vector2 = v.root.size; var all := Rect2(Vector2.ZERO, room); ok(room.x > 400.0 and all.encloses(v.win.get_global_rect()), "on the picture: %s in %s" % [v.win.get_global_rect(), room])
	var drag := func(at: Vector2, to: Vector2) -> void:
		for q in [[at, 1], [at.lerp(to, 0.5), 2], [to, 2], [to, 0]]:
			@warning_ignore("incompatible_ternary")
			var e: InputEventMouse = InputEventMouseMotion.new() if q[1] == 2 else InputEventMouseButton.new(); if e is InputEventMouseButton: e.button_index = MOUSE_BUTTON_LEFT; e.pressed = q[1] == 1
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if q[1] else 0; e.position = q[0]; e.global_position = q[0]; v.get_viewport().push_input(e, true); await frames(1)
	var r: Rect2 = v.win.get_global_rect(); await drag.call(r.position + Vector2(300, 30), r.position + Vector2(250, 60)); ok(v.win.get_global_rect().position.is_equal_approx(r.position + Vector2(-50, 30)) and v.win.size == r.size, "moved by its band: %s to %s" % [r, v.win.get_global_rect()])
	r = v.win.get_global_rect(); await drag.call(r.get_center(), r.get_center() + Vector2(40, 40)); ok(v.win.get_global_rect() == r, "and by nothing else")
	for q in [[30.0, Control.CURSOR_MOVE], [UI.HEAD + 6.0, Control.CURSOR_ARROW]]: var over := InputEventMouseMotion.new(); over.position = r.position + Vector2(300, q[0]); over.global_position = over.position; v.get_viewport().push_input(over, true); ok(v.win.mouse_default_cursor_shape == q[1], "the pointer says so: %s" % [q])
	await drag.call(r.position + Vector2(300, 30), Vector2(-900, -900)); ok(all.encloses(v.win.get_global_rect()), "never off it: %s" % v.win.get_global_rect())
	r = v.win.get_global_rect(); await drag.call(r.end - Vector2(12, 12), r.end + Vector2(-112, -62)); ok(v.win.size.is_equal_approx(r.size - Vector2(100, 50)) and v.win.position == r.position, "pulled smaller at its corner: %s to %s" % [r.size, v.win.size]); r = v.win.get_global_rect(); await drag.call(r.end - Vector2(12, 12), Vector2(9000, 9000)); ok(all.encloses(v.win.get_global_rect()) and v.win.position == r.position, "as far as there is picture"); r = v.win.get_global_rect(); await drag.call(r.end - Vector2(12, 12), Vector2.ZERO); ok(v.win.size.is_equal_approx(v.LEAST), "and not to nothing: %s" % v.win.size)
	# every size tests/ui.sh knows, and places left by a larger one
	for z in [Vector2(1600, 900), Vector2(1600, 1000), Vector2(2150, 900), Vector2(1333, 750), Vector2(1143, 643), Vector2(1000, 562), Vector2(2286, 1286), Vector2(400, 220)]: for p: Rect2 in [Rect2(), Rect2(1900, 1100, 900, 540), Rect2(-50, -50, 9000, 9000), Rect2(300, 200, 1, 1)]: var q: Rect2 = v.fit(p, z); ok(Rect2(Vector2.ZERO, z).encloses(q) and q.size.x >= minf(v.LEAST.x, z.x - 24.0) and q.size.y >= minf(v.LEAST.y, z.y - 24.0), "%s in %s: %s" % [p, z, q])
	for s: Vector2 in [v.LEAST, Vector2(900, 540)]:
		Con.place = Rect2(Vector2(20, 20), s); v._lay(); v._line("c"); v._ask(); await frames(2); var inner: Rect2 = v.win.get_global_rect(); ok(v.win.size == s, "it can be that small: %s" % v.win.size)
		for c: Control in [v.text, v.entry, v.entry.get_parent().get_child(1), v.grip]: ok(inner.encloses(c.get_global_rect()) and c.size.x > 20.0 and c.size.y > 20.0, "%s inside: %s" % [c, c.get_global_rect()])
		ok(all.encloses(v.list.get_global_rect()) and v.list.visible and v.list.size.x <= v.entry.size.x + 1.0, "and the list: %s" % v.list.get_global_rect())
	quiet_()
func test_console_log() -> void:
	console_(); Con.open(); var v = Con.view; await frames(2); var heard := []; var hear := func(t: String, k: String): heard.append([t, k])
	Con.printed.connect(hear)
	var th := Thread.new(); th.start(func(): Con.say("\n".join(range(50).map(func(i): return "row %d" % i))); push_warning("a warning from afar"))
	th.wait_to_finish(); await frames(3); ok(Con.log.filter(func(q): return q[0].begins_with("row ")).size() == 50, "from another thread, in order: %d" % Con.log.size()); ok(Con.log.any(func(q): return q[1] == "warn" and q[0].contains("a warning from afar") and q[0].contains((get_script() as Script).resource_path.get_file() + ":")), "and what goes wrong there"); ok(heard.size() == Con.log.size(), "every row once"); Con.printed.disconnect(hear)
	Con.wipe(); print("not yet"); await frames(2); ok(Con.log.is_empty(), "prints only for developers: %s" % [Con.log]); Con.run("developer 1"); print("now\nand here"); Con.say("too", "dev"); await frames(2); ok(["now", "dev"] in Con.log and ["and here", "dev"] in Con.log and ["too", "dev"] in Con.log, "%s" % [Con.log]); Con.run("developer 0")
	# whoever listens makes an error for every row: it must not become a row, or they would never end
	Con.wipe(); var angry := func(_t: String, _k: String): push_warning("inside"); Con.say("deeper")
	Con.printed.connect(angry); Con.say("once"); await frames(5); Con.printed.disconnect(angry); ok(Con.log == [["once", ""]], "one row stays one: %s" % [Con.log.slice(0, 4)]); Con.say("after"); ok(Con.log[-1][0] == "after", "and it still speaks")
	Con.wipe(); await frames(2); var t0 := Time.get_ticks_usec(); for i in 5000: Con.say("%d\tof many rows that come at once, as wide as rows are" % i)
	var took := (Time.get_ticks_usec() - t0) / 1000.0; ok(Con.log.size() == Con.KEEP and Con.log[-1][0].begins_with("4999\t"), "the last of them: %d" % Con.log.size()); var worst := 0.0; var count := 0
	while v._at < Con.total and count < 500: t0 = Time.get_ticks_usec(); await frames(1); worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0); count += 1
	print("  tick  5000 rows said in %.1f ms, shown in %d pictures, the longest %.1f ms" % [took, count, worst]); ok(count >= Con.KEEP / v.BATCH and count < 60 and v._n == v.text.get_paragraph_count() and v._n == Con.KEEP, "in batches: %d pictures, %d rows" % [count, v.text.get_paragraph_count()]); await frames(2); ok(v._low(), "and it follows the last")
	worst = 0.0; var most := 0; var shown: RichTextLabel = v.text; var turns := 0; for i in 3000: Con.say("one more %d" % i); if i % 10 == 9: t0 = Time.get_ticks_usec(); await frames(1); worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0); most = maxi(most, v.text.get_paragraph_count()); turns += int(v.text != shown); shown = v.text; if turns == 1 and not v._low(): ok(false, "at the end after a turn")
	print("  tick  300 pictures with ten rows more each: %.1f ms at worst, %d rows at most" % [worst, most]); ok(turns >= 2 and v._n == v.text.get_paragraph_count() and most < Con.KEEP * 2 and v.text.get_parsed_text().ends_with("one more 2999") and v.text.visible and not v.spare.visible, "the oldest go: %d turns, %d rows" % [turns, v._n]); await frames(1); ok(v._low(), "still at the end"); v._roll(-3.0); await frames(1); var at: float = v.text.get_v_scroll_bar().value; for i in 10: Con.say("read on")
	await frames(2); ok(absf(v.text.get_v_scroll_bar().value - at) < 1.0 and not v._low(), "whoever reads is left alone"); Con.view._line("echo x"); v.submit(); await frames(3); ok(v._low(), "until they say something")
	v._line(""); v.text.select_all(); await frames(1); ok(v.text.get_selected_text().length() > 1000, "it can be marked"); Con.close(); var stood: int = v._at; Con.say("unseen"); await frames(3); ok(v._at == stood, "nothing is laid out while it is shut"); Con.open(); await frames(2); ok(v._at == Con.total, "but then"); Con.run("clear"); await frames(2); ok(v.text.get_parsed_text() == "" and Con.log.is_empty(), "clear")
	Con.run("con_filter_enable 1; con_filter_text manna; con_filter_text_out raw"); for t in ["Manna", "raw manna", "water"]: Con.say(t)
	ok(Con.log.filter(func(q): return q[1] == "") == [["Manna", ""]], "filtered: %s" % [Con.log]); Con.run("con_filter_enable 0; con_filter_text \"\"; con_filter_text_out \"\""); Con.say("x".repeat(9000)); ok(Con.log[-1][0].length() == Con.WIDE + 1, "a row has an end")
	var name_ := "zz_%d" % Time.get_ticks_usec(); Con.run("con_logfile ../%s.cfg" % name_); Con.say("written"); await frames(2); Con.run("con_logfile \"\""); var p := "user://%s.cfg.log" % name_; ok(FileAccess.get_file_as_string(p).contains("written\n"), "a file beside the saves, and no other kind"); DirAccess.remove_absolute(p); Con.run("condump"); var last: String = Con.log[-1][0].trim_prefix("Console dumped to "); ok(FileAccess.get_file_as_string(last).contains("written\n"), last); DirAccess.remove_absolute(last); quiet_()
func test_console_paged() -> void:
	console_(); Con.open(); for i in 300: Con.say("row %d" % i)
	await frames(8); var v = Con.view; ok(v._low(), "at the end"); await tap_(KEY_PAGEUP); ok(not v._low() and v.entry.has_focus(), "a page back"); await tap_(KEY_PAGEDOWN); await tap_(KEY_PAGEDOWN); ok(v._low(), "and on again"); Con.close()
	Con.open(); Con.run("history"); ok(Con.log.any(func(q): return q[0].strip_edges() == "1  history"), "%s" % [Con.log.slice(-2)]); Con.run("hideconsole"); ok(not Con.shown(), "hidden"); Con.run("toggleconsole"); ok(Con.shown(), "and back"); Con.view._line("c"); Con.view._ask(); ok(Con.view.list.visible, "a list"); Con.close(); Con.open(); ok(not Con.view.list.visible, "is not there the next time"); quiet_()

# ---------------------------------------------------------------- what the console can do here
func uncon_(w: World) -> void:
	leave(w); await frames(2); ConCommands.binds.clear(); Con.c.aliases.clear(); wipe_(); ConCommands.dir = "user://cfg/"; Con.wipe(); Con.past = []; ok(Con.w == null and Engine.time_scale == 1.0 and not Con.c.on("sv_cheats"), "nothing is left of it")
func test_con_settings() -> void:
	var c: Cvars = Con.c; var seen := {}; var old := RegEx.create_from_string("(^|_)(spice|sand|worm|thumper|drum|hooks|thopter|carryall|airlifter|lifter|orbital|shield|blade3|windtrap|turbine|solar|generator|reactor|turret|harpoon|silo|catapult|bile|tooth|garage|beacon|erg|deep|solaris|crowd)(_|$)")
	for k: String in Settings.DEFS:
		var count := ConCommands.named(k); var d: Array = Settings.DEFS[k]; ok(c.vars.has(count) and not c.cmds.has(count), "%s is a variable: %s" % [k, count]); ok(not seen.has(count), "%s has its own name" % k); seen[count] = true; ok(old.search(count) == null, "no old word: " + count)
		if d[2] == "mic": continue
		for i in 3:   # there and back, at the ends and in the middle
			var x: Variant = d[3]; var t := ""
			match d[2]:
				"bool": x = i > 0; t = str(int(x))
				"opt": x = [0, d[4].size() / 2, d[4].size() - 1][i]; t = ConCommands._options(k)[x]
				"range": x = snappedf(lerpf(d[4][0], d[4][1], i * 0.5), d[4][2]); if d[3] is int: x = int(x)
			if d[2] == "range": t = str(x)
			c.run("%s \"%s\"" % [count, t]); ok(is_equal_approx(float(Settings.v[k]), float(x)) and typeof(Settings.v[k]) == typeof(d[3]), "%s %s: %s" % [count, t, Settings.v[k]]); Settings.v[k] = x; ok(c.text(count) == Cvars._tidy(c.vars[count], t), "%s reads %s" % [count, c.text(count)])
		var was = Settings.v[k]; c.run(count + " rubbish"); ok(typeof(Settings.v[k]) == typeof(d[3]) and (d[2] == "range" or k == "console" or Settings.v[k] == was), "%s bears rubbish" % count)
	c.run("fps_max 0"); ok(Settings.v.fps == 0, "without a limit"); c.run("fps_max 144"); ok(Settings.DEFS.fps[4][Settings.v.fps] == "144" and c.num("fps_max") == 144.0, "a limit by its number"); c.run("fps_max 60"); ok(Settings.DEFS.fps[4][Settings.v.fps] == "60", "60 is no place in a list"); c.run("mat_vsync 0"); ok(Settings.v.vsync == 0, "by number"); c.run("mat_vsync adaptive"); ok(Settings.v.vsync == 2, "by name"); c.run("r_farz 99999"); ok(Settings.v.view == 2600, "and no farther than the slider")
	var w := await con_(); c.run("fov 100"); ok(w.player.view.fov == 100.0, "seen at once"); c.run("cl_firstperson 0"); ok(not w.player.view.first_person, "from behind"); c.run("firstperson"); ok(w.player.view.first_person and Settings.v.eyes, "and back"); await uncon_(w)
func test_con_binds() -> void:
	var w := await con_(); var c: Cvars = Con.c; var p := w.player; p.control = true; var log_ := []; for count in ["+zz", "-zz", "zz"]: c.add_cmd(count, func(_a, _r): log_.append(count))
	c.run("bind k zz; bind KP_PLUS \"+zz; zz\"; bind mouse3 zz; bind w \"+back\"; bind o +forward"); key_(KEY_K, true); await frames(2); ok(log_ == ["zz"] and not Input.is_physical_key_pressed(KEY_K), "runs, and the game does not hear of it: %s" % [log_]); key_(KEY_K, false); await frames(2); ok(log_ == ["zz"], "nothing to end")
	log_.clear(); key_(KEY_KP_ADD, true); await frames(3); ok(log_ == ["+zz", "zz"], "both: %s" % [log_]); key_(KEY_KP_ADD, false); await frames(2); ok(log_ == ["+zz", "zz", "-zz"], "and its end: %s" % [log_])
	log_.clear(); var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_MIDDLE; b.pressed = true; Input.parse_input_event(b); await frames(2); ok(log_ == ["zz"], "a button"); b = b.duplicate(); b.pressed = false; Input.parse_input_event(b); await frames(2)
	key_(KEY_W, true); await frames(3); ok(p.key("back") and not p.key("forward"), "one key is another"); key_(KEY_W, false); await frames(3); ok(not p.key("back") and ConCommands._out.is_empty() and ConCommands._held.is_empty(), "and lets go")
	c.run("bind w +forward"); key_(KEY_W, true); await frames(3); ok(p.key("forward"), "a key that presses itself"); await frames(5); key_(KEY_W, false); await frames(3); ok(not p.key("forward") and not Input.is_physical_key_pressed(KEY_W), "does not stick")
	# whatever takes the keys away lets them go
	var ways := {"a window": func(on: bool): w.hud.call.callv(["open", "map"] if on else ["close"]), "the focus": func(on: bool): Settings.away = on, "the console": func(on: bool): Con.deaf = not on; Con.call("open" if on else "close")}
	for q: String in ways:
		key_(KEY_O, true); await frames(3); ok(Input.is_physical_key_pressed(KEY_W), "walks before " + q); ways[q].call(true); await frames(3); ok(not Input.is_physical_key_pressed(KEY_W) and ConCommands._held.is_empty(), "stands: " + q); key_(KEY_O, false); await frames(2); ways[q].call(false); await frames(3); ok(not Input.is_physical_key_pressed(KEY_W), "still stands")
	Con.deaf = false; Con.open(); c.run("+forward"); await frames(2); ok(not Input.is_physical_key_pressed(KEY_W), "not while it is up"); Con.close(); Con.deaf = true; await frames(2); ok(p.key("forward"), "typed there it goes on after it"); c.run("-forward"); await frames(2); ok(not p.key("forward"), "until its end")
	said_(); c.run("bind escape zz"); c.run("bind ` zz"); ok(not ConCommands.binds.has("escape") and not ConCommands.binds.has("`") and said_().count("can't be bound") == 2, "not these two"); c.run("bind foo zz"); ok(said_() == "\"foo\" isn't a valid key", "no such key"); c.run("bind k"); ok(said_() == "\"k\" = \"zz\"", "what it does"); c.run("bind p"); ok(said_() == "\"p\" is not bound", "or not"); c.run("key_findbinding forward"); ok(said_() == "\"o\" = \"+forward\"\n\"w\" = \"+forward\"", "found"); c.run("unbind k"); ok(not ConCommands.binds.has("k"), "gone")
	c.run("bind f7 zz"); log_.clear(); w.hud.open("map"); await frames(1); key_(KEY_F7, true); await frames(2); key_(KEY_F7, false); await frames(2); ok(log_ == ["zz"], "over a window too"); w.hud.close(); c.run("bind g \"bind g zz\""); key_(KEY_G, true); await frames(2); key_(KEY_G, false); await frames(2); ok(ConCommands.binds.g == "zz", "a bind may bind")
	key_(KEY_O, true); await frames(3); await uncon_(w); ok(not Input.is_physical_key_pressed(KEY_W) and ConCommands._out.is_empty(), "nor when the world goes"); key_(KEY_O, false); for count in ["+zz", "-zz", "zz"]: c.cmds.erase(count)
	c._names.clear()
func test_con_files() -> void:
	var w := await con_(); var c: Cvars = Con.c; for count in ["../x", "..", "/etc/passwd", "a/b", "a\\b", "C:x", "", ".cfg", "con", "NUL.cfg", "x\n", "~", "x.gd", "user://x"]: ok(ConCommands.file(count) == "", "no file: %s" % count)
	ok(ConCommands.file("my binds") == ConCommands.dir + "my binds.cfg" and ConCommands.file("a.cfg") == ConCommands.file("a"), "in its folder"); DirAccess.make_dir_recursive_absolute(ConCommands.dir)
	var put := func(count: String, item: String): var f := FileAccess.open(ConCommands.dir + count, FileAccess.WRITE); f.store_string(item); f.close()
	put.call("a.cfg", "// mine\necho one // here\nexec b; echo three\r\n"); put.call("b.cfg", "echo two"); c.run("exec a; echo four"); ok(said_() == "execing a.cfg\none\nexecing b.cfg\ntwo\nthree\nfour", "in their order"); c.run("exec nothing"); ok(said_() == "exec: couldn't exec nothing", "not there")
	put.call("loop.cfg", "exec loop; exec loop"); var t0 := Time.get_ticks_msec(); c.run("exec loop"); ok(Time.get_ticks_msec() - t0 < 1000 and said_().contains("loop.cfg left out"), "no circle without end")
	# config.cfg comes back as it was
	c.add_var("zz_kept", "1", "", Cvars.ARCHIVE); c.add_var("zz_secret", "", "", Cvars.ARCHIVE | Cvars.PROTECTED); c.add_var("zz_free", "1"); c.run("zz_kept 7; zz_secret lilies; zz_free 3; rcon_password lilies; fov 90")
	c.run("bind k \"echo a; echo b\"; bind ' \"+forward\"; bind / \"say it's // so\"; bind l \"rcon_password lilies\"; alias two \"echo 1; echo 2\"; alias said bind k \"echo a; echo c\"; alias odd echo \"a  b\" c"); await frames(1); var binds: Dictionary = ConCommands.binds.duplicate(); var al := c.aliases.duplicate(); binds.erase("l")
	c.run("host_writeconfig mine"); var t := FileAccess.get_file_as_string(ConCommands.dir + "mine.cfg"); ok(t.contains("zz_kept \"7\"") and not t.contains("lilies") and not t.contains("zz_free") and not t.contains("fov"), "only what belongs there: %s" % t)
	ConCommands.binds.clear(); c.aliases.clear(); c.run("zz_kept 1; bind p gone; exec mine"); ok(ConCommands.binds == binds, "the same keys: %s and %s" % [ConCommands.binds, binds]); ok(c.aliases == al, "the same aliases: %s and %s" % [c.aliases, al]); ok(c.text("zz_kept") == "7", "the same variable")
	c.run("host_writeconfig"); ok(not FileAccess.file_exists(ConCommands.dir + "config.cfg"), "a game that keeps nothing keeps this neither"); c.run("host_writeconfig ../../x"); ok(said_().contains("no name for a file"), "nor elsewhere")
	Settings.temp = false; ConCommands._loaded = true; ConCommands._text = ""; ConCommands.keep(); ok(FileAccess.get_file_as_string(ConCommands.dir + "config.cfg") == t, "by itself"); Settings.temp = true; ConCommands._loaded = false
	put.call("config.cfg", "bind z zoo"); put.call("autoexec.cfg", "bind x ox"); Settings.temp = false; ConCommands._start(); Settings.temp = true; ConCommands._loaded = false; ok(ConCommands.binds.get("z") == "zoo" and ConCommands.binds.get("x") == "ox", "read when the game starts")
	c.run("rcon_password \"\""); for count in ["zz_kept", "zz_secret", "zz_free"]: c.vars.erase(count)
	c._names.clear(); await uncon_(w); ConCommands.dir = CFG_; DirAccess.make_dir_recursive_absolute(CFG_); put.call("server.cfg", "sv_cheats 1; host_timescale 2"); w = world(); Settings.save_in = -1.0; Settings.temp = false; await frames(3); Settings.temp = true; ok(Con.c.on("sv_cheats") and Net.sim.parts.dev.c.num("host_timescale") == 2.0, "server.cfg, when a world starts"); await uncon_(w)
func test_con_noclip() -> void:
	var w := await con_(); var p := w.player; p.control = true; Con.run("noclip"); ok(not p.guide.is_valid() and said_().contains("sv_cheats"), "it is a cheat"); Con.run("sv_cheats 1; noclip"); ok(p.guide.is_valid(), "off you go")
	var solid := func(x: Factory.B) -> bool: var c := x.center(); return p.ground.surface(Vector3(c.x, w.terrain.height(c.x, c.y) + 0.5, c.y)).size() > 2
	p.pitch = -0.4; await frames(5); Con.run("build refinery"); await frames(10); var hub: Factory.B = null; for x in w.fac.all.values(): if x.data.has("xf") and solid.call(x): hub = x
	if hub == null: ok(false, said_()); await uncon_(w); return
	ok(hub != null, "a building to go through"); var m := Vector3(hub.center().x, 0, hub.center().y); m.y = w.terrain.height(m.x, m.z); p.pos = m + Vector3(0, 1, 14); p.yaw = 0.0; p.pitch = 0.0
	var in_it := false; key_(KEY_W, true); for i in 200: await frames(1); in_it = in_it or p.ground.surface(p.pos).size() > 2; if p.pos.z < m.z - 12.0: break
	key_(KEY_W, false); ok(in_it and p.pos.z < m.z - 12.0, "straight through: %s" % p.pos); await frames(30); var y := p.pos.y; key_(KEY_SPACE, true); await frames(30); key_(KEY_SPACE, false); ok(p.pos.y > y + 3.0, "up"); await frames(60); y = p.pos.y; await frames(30); ok(absf(p.pos.y - y) < 0.05, "and it stays there"); key_(KEY_SHIFT, true); key_(KEY_W, true); var z := p.pos.z; await frames(60); key_(KEY_SHIFT, false); key_(KEY_W, false); ok(absf(p.pos.z - z) > 35.0, "fast: %.0f m" % absf(p.pos.z - z))
	p.pos = m + Vector3(0, 0.5, 0); p.vel = Vector3.ZERO; ok(p.ground.surface(p.pos).size() > 2, "inside of it"); Con.run("noclip"); ok(not p.guide.is_valid() and p.pos.y > m.y + 1.0 and p.ground.surface(p.pos).size() < 3, "on top of it after that: %s" % (p.pos - m)); await frames(30); ok(p.pos.y > m.y + 1.0, "and stands")
	var far := Vector3(60, 0, 60); far.y = w.terrain.height(60, 60); Con.run("noclip"); p.pos = far + Vector3.DOWN * 2.5; Con.run("noclip"); ok(p.pos.y >= far.y - 0.05, "not under the ground")
	Con.run("noclip"); p.pos = far + Vector3.UP * 30.0; Con.run("sv_cheats 0"); await frames(2); ok(not p.guide.is_valid(), "ends with the cheats"); await frames(200); ok(p.grounded and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 1.0, "and comes down")
	Con.run("sv_cheats 1; noclip"); p.pos = far + Vector3.UP * 30.0; Con.run("kill"); await frames(20); ok(p.dead and not p.guide.is_valid() and p.pos.y < far.y + 2.0, "whoever falls lies on the ground: %.1f" % (p.pos.y - far.y)); said_(); Con.run("noclip"); ok(not p.guide.is_valid(), "and flies no more")
	p.dead = false; w.my_stat()[Rows.Crew.HP] = 100.0; Net.sim.players[1].dead = 0.0; Net.sim.players[1].hp = 100.0; await frames(40); Con.run("noclip"); ok(p.guide.is_valid(), "up again"); p.seating.be_held(-7, 0, Vector3.ZERO); await frames(2); ok(not p.guide.is_valid() and not w.feature("dev")._on, "a friend takes you"); Con.run("noclip"); ok(not p.guide.is_valid(), "not from there"); p.seating.be_held(0, 0, far); await frames(2)
	Con.run("noclip"); p.unbind(); p.riding.enter(99, Vector2(60, 60), 0.0); await frames(1); ok(not w.feature("dev")._on, "nor in a vehicle"); p.vehicle = 0; await uncon_(w)
func test_con_places() -> void:
	var w := await con_(true); var p := w.player; Con.run("setpos 60 -40 70"); ok(p.pos.is_equal_approx(Vector3(60, 70, -40)), "x y and the height: %s" % p.pos); Con.run("noclip; setpos 10.5 20.25 55; setang -12.5 135 0"); await frames(2); said_(); Con.run("getpos"); var t := said_().get_slice("\n", 1); var at := p.pos; var yaw := p.yaw; var pitch := p.pitch; ok(t.begins_with("setpos ") and t.contains(";setang "), t)
	Con.run("setpos 0 0 90;setang 0 0 0"); ok(p.pos.y == 90.0 and p.yaw == 0.0, "elsewhere"); Con.run(t); ok(p.pos.distance_to(at) < 0.001 and absf(p.yaw - yaw) < 0.001 and absf(p.pitch - pitch) < 0.001, "and back"); ok(absf(pitch - deg_to_rad(12.5)) < 0.001, "below zero is up")
	Con.run("noclip; setpos 60 60 -500"); ok(p.pos.y >= w.terrain.height(60, 60) - 0.05, "not into the ground"); var was := p.pos; for l in ["setpos", "setpos a b", "setpos nan 1 2", "setpos inf 1 2", "setpos 1", "setpos 1 2 3 4"]: Con.run(l)
	ok(p.pos == was, "rubbish moves nobody"); Con.run("setpos 1e30 -1e30 1e30"); ok(p.pos.is_finite() and absf(p.pos.x) <= 1000.0, "nor out of the world"); Con.run("cam_idealdist 20"); ok(p.view.dist == 20.0, "the camera"); Con.run("thirdperson"); ok(not Settings.v.eyes, "from behind"); Con.run("sv_cheats 0; setpos 5 5"); ok(said_().contains("sv_cheats"), "a cheat"); await uncon_(w)
func test_con_cheats() -> void:
	var w := await con_(true); var c: Cvars = Con.c; var p := w.player; Con.run("host_timescale 3; ent_text 2; mat_debugdraw unshaded; r_drawviewmodel 0; sv_freebuild 1; god; fadeout 0"); await frames(40)
	ok(c.num("host_timescale") == 3.0 and Engine.time_scale > 1.0 and w.speed == 3.0, "time runs: %.2f" % Engine.time_scale); ok(w.gratis and w.build_cost("refinery").is_empty() and w.cant_afford({plate = 1e9}) == "" and w.line_cost("belt", [[Vector2i.ZERO, 0]]).is_empty(), "nothing costs"); ok(w.ward == 2, "a god"); ok(get_viewport().debug_draw == Viewport.DEBUG_DRAW_UNSHADED, "the bare picture"); ok(w.feature("dev")._fade.color.a == 1.0, "dark")
	var hp: float = w.my_stat()[Rows.Crew.HP]; w.struck([50.0, p.p2() + Vector2.UP, false, 0, 0.0]); ok(w.my_stat()[Rows.Crew.HP] == hp, "unhurt"); Con.run("god; buddha"); await frames(40); ok(w.ward == 1, "only on their feet"); for i in 3: w.struck([90.0, p.p2() + Vector2.UP, false, 0, 0.0])
	ok(w.my_stat()[Rows.Crew.HP] >= 1.0 and not p.dead, "hurt, but does not fall: %.1f" % w.my_stat()[Rows.Crew.HP]); Con.run("sv_cheats 0"); await frames(40); for count in c.vars: if c.vars[count].flags & Cvars.CHEAT: ok(c.vars[count].value == c.vars[count].def, "%s is as before" % count)
	ok(Engine.time_scale == 1.0 and w.speed == 1.0 and not w.gratis and w.ward == 0 and get_viewport().debug_draw == 0 and w.feature("dev")._fade.color.a == 0.0, "and so is all else"); said_(); Con.run("host_timescale 5"); ok(said_().contains("sv_cheats") and w.speed == 1.0, "nor again"); await uncon_(w)
func test_con_time() -> void:
	var w := await con_(true); var s := Net.sim; var pass_ := func(count: int) -> float: var t := s.time; await frames(count); return s.time - t
	var one: float = await pass_.call(60); Con.run("host_timescale 4"); await frames(35); var four: float = await pass_.call(60); ok(absf(four / one - 4.0) < 0.6, "four times as much happens: %.2f and %.2f s" % [one, four]); Con.run("host_timescale 0.5"); await frames(80); var half: float = await pass_.call(60); ok(absf(half / one - 0.5) < 0.2, "or half: %.2f s" % half)
	# a blow holds the breath of whatever time there is
	Settings.v.tempo = true; Con.run("host_timescale 2"); await frames(35); w.tempo.strike(3); var least := 9.0; for i in 40: await frames(1); least = minf(least, Engine.time_scale)
	ok(least < 1.6, "slower in a blow: %.2f" % least); await frames(120); ok(is_equal_approx(Engine.time_scale, 2.0), "and on: %.2f" % Engine.time_scale); Net.online = true; w.tempo.strike(3); await frames(4); ok(is_equal_approx(Engine.time_scale, 2.0) and w.slow < 1.0, "with others only what you see of it: %.2f" % w.slow); Net.online = false; await uncon_(w)
func test_con_rcon() -> void:
	var w := await con_(); var d: Dev = Net.sim.parts.dev; d.rcon = "myrrh"; var s := Net.sim; Net.sim = null; Con.run("rcon status"); ok(said_().contains("rcon_password"), "a word first"); Con.run("rcon_password myrrh"); Net.sim = s; ConCommands._asked = ["say hi", "status"]
	var talk := []; var was := s.emit; s.emit = func(m, x, to):
		if m == "chat": talk.append(x[1])
		else: was.call(m, x, to)
	Net.send("rcon_ask", []); ok(talk == ["hi"] and ConCommands._asked.is_empty(), "the word is known: %s" % [talk]); ok(said_().contains("hostname"), "and it answers"); ConCommands.salted("rubbish"); ConCommands.salted(PackedByteArray([1])); s.emit = was; Con.run("rcon_password \"\""); await uncon_(w)
func test_con_everything() -> void:
	var w := await con_(true); var c: Cvars = Con.c; var not_ := ["quit", "exit", "condump", "con_logfile"]; var had := {}; for count in c.vars: had[count] = c.vars[count].value
	for count: String in Dev.CMDS: ok(c.cmds.has(count), "from the host's table: " + count)
	for count: String in Dev.vars(): ok(c.vars.has(count) and c.vars[count].flags & Cvars.SERVER, "variable: " + count)
	for count in "map maps load save saves_list disconnect connect retry killserver ping quit exit version pause unpause setpause bind unbind unbindall key_listboundkeys key_findbinding exec host_writeconfig +forward -forward +back +moveleft +moveright +jump +duck +speed +use +attack +attack2 +voicerecord +showscores -showscores noclip setpos setang getpos thirdperson firstperson stats screenshot play stopsound soundlist fadein fadeout shake rcon status".split(" "): ok(c.cmds.has(count), "the command " + count)
	for count in "password name cam_idealdist cl_drawhud cl_showfps cl_showpos net_graph ent_text mat_debugdraw r_drawviewmodel host_speeds sv_cheats host_timescale sensitivity fov volume rcon_password".split(" "): ok(c.vars.has(count), "the variable " + count)
	var both := 0; var all: Array = c.cmds.keys() + c.vars.keys(); all.sort()
	for count: String in all:
		if count in not_: continue
		for l in ["", "\"\"", "rubbish", "-1 nan inf", "99999999999999999999 1e308 -5", "\"a b\" ; ; //", "€ ☃ \\ %s %d", "all", "1 2 3 4 5 6 7 8 9"]:
			c.run("%s %s" % [count, l]); both += 1; w.hud.freeze(false)
		c.complete(count + " "); c.complete(count + " a b "); if both % 60 == 0: await frames(1)
		if not c.on("sv_cheats"): c.run("sv_cheats 1")
	await frames(60); ok(both > 1500 and is_instance_valid(w) and Net.sim != null, "%d lines run" % both); c.run("unbindall"); for count in had: if c.vars.has(count) and not c.vars[count].flags & Cvars.SERVER and not ConCommands.kept.has(count): c._put(c.vars[count], had[count], false)
	await frames(5); await uncon_(w); for count in ["give", "noclip", "getpos", "ping", "pause"]: Con.c.run(count); ok(said_().contains("not connected" if count not in ["give", "noclip"] else "sv_cheats"), count + " without a world")
	Con.deaf = true; ConCommands.dir = CFG_; for count: String in all: if not count in not_: for l in ["", "rubbish", "1 2 3"]: Con.c.run("%s %s" % [count, l])
	ok(Con.w == null and Net.sim == null, "nor does any of them make one here"); Con.c.reset(Cvars.CHEAT); Con.c.reset(Cvars.SERVER); Con.c.run("unbindall"); for count in had: if Con.c.vars.has(count) and not Con.c.vars[count].flags & Cvars.SERVER and not ConCommands.kept.has(count): Con.c._put(Con.c.vars[count], had[count], false)
	wipe_(); ConCommands.dir = "user://cfg/"
func test_con_views() -> void:
	var w := await con_(true); var f: Feature = w.feature("dev"); Con.run("cl_showpos 1; cl_showfps 2; net_graph 3; host_speeds 1; ent_text 2; npc_create raider"); await frames(60); ok(f._pos.visible and f._pos.text.begins_with("pos: "), f._pos.text); ok(f._fps.visible and f._net.visible and f._graph.visible and f._speeds.visible and f._speeds.text != "", "readings: %s" % f._speeds.text); ok(f._tags[0].visible or not w.ents.view.is_empty(), "names over them")
	for l: Label in f._tags: if l.visible: ok(not l.text.contains("|") and l.text.contains("#"), l.text)
	ok(Probe.on and Probe.parts.size() < 20, "the probe keeps nothing"); Con.run("host_speeds 0; net_graph 0; cl_showpos 0; cl_showfps 0; ent_text 0; +showscores"); await frames(3); ok(f._crew.visible and f._rows[0].text == w.st.players[0][1], "the crew"); Con.run("-showscores"); await frames(3); ok(not Probe.on and not [f._pos, f._fps, f._net, f._graph, f._speeds, f._crew].any(func(q): return q.visible), "nothing left")
	Con.run("cl_drawhud 0"); ok(not w.hud.root.visible, "no hud"); Con.run("cl_drawhud 1"); ok(w.hud.root.visible, "again"); Con.run("pause"); ok(Net.halt and w.hud.frozen, "time stands"); Con.run("pause"); ok(not Net.halt, "and goes on"); Net.online = true; Con.run("pause"); ok(not Net.halt, "not with others"); Net.online = false
	# what you look at, and nothing else
	w.player.pitch = -0.4; await frames(20); Con.run("ent_remove_all raider; build refinery; ent_text 1"); await frames(20); var what: Dictionary = f.look(); ok(w.fac.all.has(what.building) and w.fac.all[what.building].type == "refinery" and what.ent == 0, "a building: %s" % what)
	ok(f._tags[0].visible and f._tags[0].text.begins_with("Refinery\n#") and not f._tags[1].visible, "its name: %s" % f._tags[0].text); var c: Dictionary = f.ctx(); ok(c.at.is_finite() and c.building == what.building and c.yaw == w.player.yaw, "and the host is told: %s" % c)
	Con.run("build_remove"); await frames(20); ok(f.look().building == 0 and not f._tags[0].visible, "gone"); Con.run("npc_create raider"); await frames(10); for e in w.ents.view.values(): if e.kind == "enemy": var at: Vector3 = f._middle(e) - w.player.cam.global_position; w.player.yaw = atan2(-at.x, -at.z); w.player.pitch = atan2(at.y, Vector2(at.x, at.z).length())
	await frames(4); ok(w.ents.view.has(f.look().ent), "a raider: %s" % f.look())
	await uncon_(w)
## Hard cases of the console on the player's machine. `wheel_`: one notch, with or without the word that it is over.
func wheel_(b: MouseButton, ends := true) -> void: for d in [true, false] if ends else [true]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; Input.parse_input_event(e)
func test_con_held() -> void:
	var w := await con_(); var c: Cvars = Con.c; var p := w.player; p.control = true; var down := func(k: Key) -> bool: return Input.is_physical_key_pressed(k)
	c.run("bind o +forward; bind p +forward; bind i \"wait 10; +forward\"; bind u +use")
	key_(KEY_O, true); await frames(3); key_(KEY_W, true); await frames(3); key_(KEY_W, false); await frames(4); ok(down.call(KEY_W), "the game's own key let go, the bound one still down: walks on"); key_(KEY_O, false); await frames(3); ok(not down.call(KEY_W), "then stands")
	key_(KEY_W, true); await frames(3); key_(KEY_O, true); await frames(3); key_(KEY_O, false); await frames(3); ok(down.call(KEY_W), "the bound one let go, the game's own still down: walks on"); key_(KEY_W, false); await frames(3); ok(not down.call(KEY_W) and ConCommands._real.is_empty(), "then stands")
	key_(KEY_O, true); await frames(3); key_(KEY_P, true); await frames(3); key_(KEY_O, false); await frames(3); ok(down.call(KEY_W), "two keys hold one pair: the second still does"); key_(KEY_P, false); await frames(3); ok(not down.call(KEY_W) and ConCommands._want.is_empty(), "until it is up too")
	var used := [0]; var uses := func(e: InputEvent) -> void: if e is InputEventKey and e.physical_keycode == KEY_E and e.pressed and e.device == ConCommands.MINE and not get_viewport().is_input_handled(): used[0] += 1
	var seen := Heard_.new(); seen.f = uses; get_tree().root.add_child(seen)
	key_(KEY_U, true); await frames(3); key_(KEY_E, true); await frames(3); key_(KEY_E, false); await frames(5); ok(down.call(KEY_E) and used[0] == 1, "held again for the engine alone: nothing is used twice, %d" % used[0]); key_(KEY_U, false); await frames(3); ok(not down.call(KEY_E), "and let go"); seen.free()
	key_(KEY_I, true); await frames(2); key_(KEY_I, false); await frames(30); ok(not down.call(KEY_W) and ConCommands._want.is_empty(), "a + that waited until its key was up begins nothing"); c.run("+forward"); await frames(3); ok(down.call(KEY_W), "one that is typed does"); c.run("-forward"); await frames(3)
	key_(KEY_O, true); await frames(3); c.run("-forward"); await frames(3); ok(not down.call(KEY_W), "what is typed ends it for every key"); key_(KEY_O, false); await frames(2)
	var log_ := []; c.add_cmd("zz", func(_a, _r): log_.append("zz")); c.run("bind mwheelup zz; bind mwheeldown +jump"); wheel_(MOUSE_BUTTON_WHEEL_UP, false); await frames(3); wheel_(MOUSE_BUTTON_WHEEL_UP); await frames(3); ok(log_ == ["zz", "zz"] and ConCommands._held.is_empty(), "a wheel that never says it is over turns again: %s" % [log_])
	wheel_(MOUSE_BUTTON_WHEEL_DOWN, false); await frames(4); ok(not down.call(KEY_SPACE) and ConCommands._out.is_empty(), "and holds nothing down"); c.cmds.erase("zz"); c._names.clear()
	await uncon_(w); c.run("+forward; +showscores"); ok(ConCommands._want.is_empty(), "in the menu nothing begins"); w = await con_(); w.player.control = true; await frames(5); ok(not down.call(KEY_W) and not ConCommands.on("showscores"), "so nobody walks into the next world"); await uncon_(w)
## Hears keys before the game does.
class Heard_ extends Node:
	var f: Callable
	func _unhandled_input(e: InputEvent) -> void: f.call(e)
func test_con_host() -> void:
	var w := await con_(); var c: Cvars = Con.c; var f: Feature = w.feature("dev"); var fov = Settings.v.fov; var me: String = Settings.profile.name; var p := w.player; p.control = true
	# a host may be anybody. It sets its own variables and says rows, and that is all
	f.state({vars = {fov = "110", name = "Judas", con_logfile = "evil", volume = "0", con_enable = "0", rcon_password = "x", password = "pw", developer = "1", hostname = "h".repeat(100000), host_timescale = "nan"}})
	ok(Settings.v.fov == fov and Settings.profile.name == me and Settings.v.console and Settings.v.master > 0.0, "no setting of this machine"); ok(Con._file == null and not FileAccess.file_exists("user://evil.log"), "no file"); ok(c.text("rcon_password") == "" and Net.key == "" and not Con._dev, "no word and no switch")
	ok(c.text("hostname").length() <= ConCommands.LONG, "a name of a sane length"); for x in ["nan", "inf", "-5", "0", "1e30", 1e30, -INF, null, [], "abc"]: f.state({vars = {host_timescale = x}}); ok(w.speed >= Data.DEV.slow and w.speed <= Data.DEV.quick, "time stays sane with %s: %s" % [x, w.speed])
	for d in [{vars = 5}, {vars = {5: 6}, god = 7, buddha = "x", free = "yes"}, {vars = []}]: f.state(d); ok(w.ward == 0 and not w.gratis, "rubbish is nothing: %s" % d)
	said_(); for d in [[], "x", 5, null, ["salt"], [1, 2], ["cheats"], ["exec", "quit"], ["run", "map 5"]]: for m in ["dev", "dev_do"]: f.on(m, d)
	ok(is_instance_valid(w) and Net.sim != null and Con.w == w, "and nothing it sends is run")
	var s := Net.sim; Net.sim = null; ConCommands._room = ConCommands.ROWS; ConCommands._full = false; var t0 := Time.get_ticks_msec(); var had := Con.total; f.on("dev", ["", "x\n".repeat(200000)]); for i in 20000: f.on("dev", ["bad", "row %d" % i])
	for i in 2000: ConCommands.told({hostname = "h%d" % i, sv_cheats = i % 2})
	Net.sim = s; var most: float = ConCommands.ROWS + 50 + (Time.get_ticks_msec() - t0) * 0.001 * ConCommands.PACE; ok(Con.total - had < most, "it cannot say without end: %d rows in %d ms" % [Con.total - had, Time.get_ticks_msec() - t0]); var count := said_().count("more than there is room for"); ok(count >= 1 and count <= 1 + most / ConCommands.ROWS, "and that is said once for each time the room was used up: %d" % count); f.on("dev", ["purple", "a row"]); ok(Con.log[-1] == ["a row", ""], "a kind nobody knows is plain")
	# what the host gave ends when its word no longer has it
	f.state({}); Con.run("sv_cheats 1; god; sv_freebuild 1; host_timescale 4; noclip; ent_text 2"); await frames(40); ok(w.ward == 2 and w.gratis and w.speed == 4.0 and f._on, "a god who builds for nothing and flies"); f.state({}); ok(w.ward == 0 and not w.gratis and w.speed == 1.0 and not f._on and not p.guide.is_valid() and c.text("ent_text") == "0" and not c.on("sv_cheats"), "all of it ends with the state: %s" % [[w.ward, w.gratis, w.speed, f._on, p.guide.is_valid(), c.text("ent_text"), c.on("sv_cheats")]])
	Con.run("sv_cheats 1; sv_cheats 0; noclip"); ok(not c.on("sv_cheats") and not f._on and said_().contains("Can't use cheat command noclip"), "after the host's `sv_cheats 0` this machine knows it too"); Con.run("sv_cheats 1; noclip"); await frames(40); f.state({vars = {sv_cheats = "0"}}); ok(not f._on and not c.on("sv_cheats"), "a 0 that is said aloud ends it too"); await frames(40)
	# gone at once with the world, for the rest of the line
	Con.run("sv_cheats 1; host_timescale 3"); await frames(5); ok(ConCommands._out_of_it() and not c.on("sv_cheats") and c.num("host_timescale") == 1.0, "nothing of the host's outlasts `disconnect`"); await uncon_(w)
func test_con_free() -> void:
	var w := await con_(true); var st: Dictionary = w.st; var g: Guess = w.guess; Con.run("sv_freebuild 1"); await frames(40); ok(w.gratis, "nothing costs"); var had: Dictionary = st.storage.duplicate(); var at := Factory.tile(w.player.pos) + Vector2i(6, 6)
	# what a guest shows before the host has answered: as the host will have it, so nothing is taken for the meantime
	g._put(7, "belt1", at, 0); ok(w.fac.at(at) != null and w.fac.at(at).id >= Guess.TEMP, "a belt, guessed"); ok(st.storage == had, "and the stores do not dip for it"); g._put(8, "room", at + Vector2i(12, 0), 0); ok(st.storage == had, "nor for a room")
	var s := Net.sim; Net.sim = null; var o: Variant = g.owe({plate = 5}); Net.sim = s; ok(st.storage == had, "nor for what is paid later"); g.spare(o); ok(st.storage == had, "and nothing comes back that was never taken")
	g.caught_up(9); Con.run("sv_freebuild 0"); await frames(40); had = w.st.storage.duplicate(); g._put(10, "belt1", at + Vector2i(0, 3), 0); ok(w.st.storage != had, "with a price it is taken again"); g.caught_up(11); await uncon_(w)
func test_con_strides() -> void:
	var w := await con_(true); var p := w.player; p.control = true; p.pos = w.terrain.at(Vector2(60, 60)); p.yaw = 0.0; await frames(30)
	var walk := func(count: int) -> float: var a := p.p2(); var t := Net.sim.time; key_(KEY_W, true); await frames(count); key_(KEY_W, false); var r := a.distance_to(p.p2()) / (Net.sim.time - t); await frames(20); return r
	var one: float = await walk.call(60); ok(w.strides == 1, "one step a picture as ever"); Con.run("host_timescale 8"); await frames(40); var eight: float = await walk.call(40); ok(w.strides == 3, "several when time runs: %d" % w.strides)
	ok(absf(eight / one - 1.0) < 0.15, "and one walks as fast as the world goes: %.2f and %.2f m in each of its seconds" % [one, eight]); Con.run("host_timescale 0.5"); await frames(40); ok(w.strides == 1, "never more than needed"); await uncon_(w)
func test_con_did() -> void:
	var w := await con_(); var d: Dev = Net.sim.parts.dev
	# the host hears of a cheat that only this machine sees: once, and only when something came of it
	Con.run("noclip; ent_text 1"); await frames(70); ok(not d.cheated, "without cheats there is nothing to tell")
	Con.run("sv_cheats 1; setpos"); w.player.flight.fling(Vector3.UP * 3.0); Con.run("noclip"); await frames(70); ok(not d.cheated and ConCommands._cheated.is_empty(), "what was refused is no cheat"); await frames(120)
	Con.run("noclip"); ok(d.cheated and ConCommands._cheated.keys() == ["noclip"], "flying is: %s" % [ConCommands._cheated]); Con.run("noclip; noclip; noclip"); ok(ConCommands._cheated.size() == 1, "said once"); d.cheated = false; Con.run("mat_debugdraw unshaded"); await frames(70); ok(d.cheated and ConCommands._cheated.has("mat_debugdraw"), "a variable that leaves its default too")
	d.cheated = false; await frames(130); ok(not d.cheated, "and not again every second"); Con.run("mat_debugdraw off; r_drawviewmodel 0"); await frames(70); ok(d.cheated, "each by its own name")
	# such a world gives no deed for the next garden either, by whichever way one goes there
	var st: Dictionary = Net.sim.views.welcome(1).stats; ok(st.parts.dev.get("cheated") == true, "the mark is in what a client is told"); var count: int = Settings.profile.planets; Settings.achievements.erase("ng_plus"); World.onward(st); ok(Settings.profile.planets == count and not Settings.achievements.has("ng_plus"), "no deed from a cheated world")
	World.onward({parts = {dev = 5}}); World.onward({}); ok(Settings.profile.planets == count + 2 and Settings.achievements.has("ng_plus"), "an honest one gives it"); Settings.profile.planets = count; Settings.achievements.erase("ng_plus")
	ok(not FileAccess.get_file_as_string("res://scripts/client/hud.gd").contains("unlock(\"ng_plus\")") and not FileAccess.get_file_as_string("res://scripts/client/main.gd").contains("unlock(\"ng_plus\")"), "and nobody gives it past that"); await uncon_(w)
func test_con_caught() -> void:
	var w := await con_(true); var p := w.player; p.control = true; var f: Feature = w.feature("dev"); var far: Vector3 = w.terrain.at(Vector2(60, 60))
	for how in ["within", "shut"]:
		Con.run("setpos 60 60"); await frames(20); Con.run("noclip"); ok(f._on, "flies"); p.pos = far + Vector3.UP * 12.0; p.set(how, true); await frames(3); ok(not f._on and not p.guide.is_valid(), "nobody flies about once %s" % how); said_(); Con.run("noclip"); ok(not f._on, "nor begins to"); p.set(how, false); await frames(200); ok(p.grounded, "and comes down")
	Net.hold = true; said_(); Con.run("noclip; setpos 1 1; getpos"); ok(not f._on and said_().count("not connected") == 3, "behind the loading picture nobody stands anywhere"); Net.hold = false
	# time stands: its windows go by the clock on the wall
	Con.run("host_timescale 6"); await frames(40); ok(Engine.time_scale == 6.0, "time runs"); Con.run("pause"); await frames(3); ok(get_tree().paused and Engine.time_scale == 1.0, "not for the window of a world that stands: %.1f" % Engine.time_scale); Con.run("unpause"); await frames(3); ok(Engine.time_scale == 6.0, "and on")
	# a guest keeps the pace of what arrives
	var s := Net.sim; Net.sim = null; w.ents.last_stamp = 100.0; ok(w._keep_pace(0.016) == 6.0, "by the host's word at first"); for i in 130: w.ents.last_stamp += 0.016 * 6.0; w._keep_pace(0.016)
	ok(w.pace == 6.0, "and as long as the host keeps it"); for i in 260: w.ents.last_stamp += 0.016 * 2.5; w._keep_pace(0.016)
	ok(absf(w.pace - 2.5) < 0.1, "a host that falls behind is followed: %.2f" % w.pace); for i in 260: w._keep_pace(0.016)
	ok(absf(w.pace - 2.5) < 0.1, "silence is no pace"); for i in 260: w.ents.last_stamp += 0.016 * 0.3; w._keep_pace(0.016)
	ok(w.pace == 1.0, "never slower than time is"); w.ents.last_stamp = 5.0; ok(w._keep_pace(0.016) == 6.0, "a host that starts over is believed again"); Net.sim = s; await uncon_(w)
func test_con_names() -> void:
	for count in ["con ", "NUL  ", "com1 ", "lpt9 .cfg", "aux ", "prn "]: ok(ConCommands.file(count) == "", "Windows takes it for a machine: \"%s\"" % count)
	ok(ConCommands.file("console") != "" and ConCommands.file("com 1") != "", "others are files"); ConCommands.dir = CFG_; wipe_(); Con.c.run("bind k zz"); ok(ConCommands._put(ConCommands.file("a"), "x") and ConCommands._put(ConCommands.file("a"), "y"), "written, and again")
	ok(Array(DirAccess.get_files_at(CFG_)) == ["a.cfg"] and FileAccess.get_file_as_string(CFG_ + "a.cfg") == "y", "and nothing lies beside it: %s" % [DirAccess.get_files_at(CFG_)]); DirAccess.make_dir_absolute(CFG_ + "b.cfg"); ok(not ConCommands._put(ConCommands.file("b"), "x") and DirAccess.get_files_at(CFG_).size() == 1, "nor when it cannot be written")
	DirAccess.remove_absolute(CFG_ + "b.cfg"); Con.c.run("unbindall"); wipe_(); ConCommands.dir = "user://cfg/"
	for count in ["con", "NUL.txt", "com1.log", "../aux"]: Con.c.run("con_logfile \"%s\"" % count); ok(Con._file == null, "the log goes to no machine either: %s" % count)
	Con.c.run("con_logfile \"\""); said_()
