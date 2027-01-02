extends "res://tests/view_spec.gd"
## Keys and buttons: choosing them, what they say and what they do.

## Digging by hand and guarding can be held or pressed once, like running.
func test_press_dig_guard() -> void:
	var w := world(); await frames(3); var p := w.player; var pad_: bool = Pad.on; Pad.on = false; p.control = true; await frames(30)
	var down := func(b: int, d: bool): var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = d; p._unhandled_input(e)
	var press := func(b: int): down.call(b, true); await frames(3); down.call(b, false); await frames(3)
	await press.call(MOUSE_BUTTON_LEFT); ok(not p.lmb, "held, as ever")
	Settings.v.dig_press = 1; await press.call(MOUSE_BUTTON_LEFT); ok(p.lmb and p.anim & 31 == Figures.MINE, "pressed once, you dig"); await press.call(MOUSE_BUTTON_LEFT); ok(not p.lmb, "and once more, you stop")
	await press.call(MOUSE_BUTTON_LEFT); p.pos.x += 0.5; await frames(3); ok(p.lmb, "a step is nothing"); p.pos.x += Data.DIG_LEAVE; await frames(3); ok(not p.lmb, "gone from it, it ends")
	await press.call(MOUSE_BUTTON_LEFT); w.on_message("hurt", [1, p.pos]); ok(not p.lmb, "a blow ends it")
	await press.call(MOUSE_BUTTON_LEFT); p.blade.take(1); await frames(3); ok(not p.lmb and p.weapon == 1, "a blade ends it")
	await press.call(MOUSE_BUTTON_RIGHT); ok(not p.rmb, "guard held, as ever"); down.call(MOUSE_BUTTON_LEFT, true); await frames(30); down.call(MOUSE_BUTTON_LEFT, false); ok(p.act == Figures.HEAVY, "a held blow is still the slow blade"); await frames(90)
	Settings.v.guard_press = 1; await press.call(MOUSE_BUTTON_RIGHT); ok(p.rmb and p.blade.shields(), "pressed once, the guard is up"); await press.call(MOUSE_BUTTON_RIGHT); ok(not p.rmb, "and once more, down")
	down.call(MOUSE_BUTTON_RIGHT, true); await frames(3); ok(p.blade.guard(p.p2() + Vector2(-sin(p.yaw), -cos(p.yaw)) * 2.0) == "parry", "the first moment of it parries"); down.call(MOUSE_BUTTON_RIGHT, false)
	await press.call(MOUSE_BUTTON_LEFT); ok(not p.rmb and p.act == Figures.LIGHT, "your own blow ends it"); await frames(90)
	await press.call(MOUSE_BUTTON_RIGHT); p.deeds.command("roll"); await frames(3); ok(not p.rmb, "a dash ends it"); await frames(60)
	await press.call(MOUSE_BUTTON_RIGHT); p.blade.take(0); await frames(3); ok(not p.rmb, "the blade away, too"); p.blade.take(1); await frames(3)
	p.gamepad.pad_do("guard", true, "lt"); p.gamepad.pad_do("guard", false); await frames(3); ok(p.rmb, "by a controller"); p.gamepad.pad_do("guard", true, "lt"); p.gamepad.pad_do("guard", false); ok(not p.rmb, "and down"); p.gamepad.pad_do("guard", true, "lt"); p.gamepad.pad_let_go(); ok(not p.rmb, "a window ends it")
	p.blade.take(2); p.gamepad.pad_do("hit", true, "rt"); p.gamepad.pad_do("hit", false); await frames(3); ok(p.lmb, "a trigger digs on"); p.control = false; await frames(3); ok(not p.lmb, "a window ends it")
	Settings.v.dig_press = 0; Settings.v.guard_press = 0; Pad.on = pad_; leave(w)
## Looking up and down has a measure of its own.
func test_look_up_down() -> void:
	var w := world(); await frames(3); var p := w.player; var turned := func() -> Vector2: p.yaw = 0.0; p.pitch = 0.0; p.view.turn_by(Vector2(40, 40)); return Vector2(p.yaw, p.pitch)
	var was: Vector2 = turned.call(); Settings.v.sens_y = 2.0; var turn: Vector2 = turned.call(); ok(is_equal_approx(turn.x, was.x) and is_equal_approx(turn.y, was.y * 2.0), "the mouse: %s, %s" % [was, turn]); Settings.v.sens_y = 1.0
	var pad_: bool = Pad.on; var ax := Pad._ax.duplicate(); Pad.on = true; Pad._ax[2] = 0.6; Pad._ax[3] = 0.6; was = Pad.look(0.1); Settings.v.pad_sens_y = 0.5; turn = Pad.look(0.1); ok(is_equal_approx(turn.x, was.x) and is_equal_approx(turn.y, was.y * 0.5), "the stick: %s, %s" % [was, turn])
	Settings.v.pad_sens_y = 1.0; Pad._ax = ax; Pad.on = pad_; leave(w)
## The rider of a full serpent kneels by the keys that sneak, on either device.
func test_kneel_keys() -> void:
	var was := Pad.on; Pad.on = false; ok(Pad.say("{kneel}") == "ALT", "on the keyboard: " + Pad.say("{kneel}")); Pad.on = true; ok(Pad.find("kneel").size() == 2 and Pad.MAP.ride.rb == "sneak" and Pad.MAP.ride.l3 == "run", "two buttons at once, on a serpent too"); Pad.on = was
# ---------------------------------------------------------------- keys that can be changed
## Every action on another key: the game goes by it, every hint says so, and only what was moved is kept.
func test_keys_moved() -> void:
	var was := Pad.on; Pad.on = false; var w := world(); await frames(3); var p := w.player; var h = w.hud
	var free := [KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10]; for k in range(KEY_A, KEY_Z + 1): if not k in [KEY_W, KEY_B]: free.append(k)   # those two are to do nothing further down
	free.append_array([KEY_KP_PERIOD, KEY_KP_ENTER, KEY_PAUSE, KEY_SCROLLLOCK, KEY_F13, KEY_F14])
	for k in range(KEY_KP_0, KEY_KP_9 + 1): free.append(k)
	free.append_array([KEY_COMMA, KEY_PERIOD, KEY_SLASH, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH, KEY_MINUS, KEY_EQUAL, KEY_INSERT, KEY_DELETE, KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_KP_ADD, KEY_KP_SUBTRACT, KEY_KP_MULTIPLY, KEY_KP_DIVIDE])
	var given := {}; var n_ := 0; for a: String in Binds.all(): while free[n_] == Binds.first(a): n_ += 1
	for a: String in Binds.all():
		var piece: int = free.pop_at(-2 if free[-1] == Binds.first(a) else -1); ok(Binds.fits(a, piece), "%s may have %s" % [a, Binds.text(piece)]); Binds.put(a, piece); given[a] = piece
	for a: String in Binds.all(): ok(Binds.code(a) == given[a] and Pad.say("{%s}" % a) == Binds.text(given[a]), "%s: %s" % [a, Pad.say("{%s}" % a)])
	ok(Pad.say("{walk}") == " ".join(["forward", "left", "back", "right"].map(Binds.name_of)) and Pad.say("{beat}") == Binds.name_of("climb") and Pad.say("{stoop}") == Binds.name_of("descend"), "several in one: " + Pad.say("{walk}"))
	for a: String in Binds.HELD:
		key_(given[a], true); await frames(1); ok(Binds.down(a), "%s is held by its new key" % a); key_(given[a], false); await frames(1)
	key_(given.forward, true); await frames(2); ok(p.walk.wish().length() > 0.5, "walks by it"); key_(given.forward, false); key_(KEY_W, true); await frames(2); ok(p.walk.wish() == Vector3.ZERO, "and no more by W"); key_(KEY_W, false)
	await tap_(given.build); ok(h.win != null and h.tab == "build", "its window opens: %s by %s" % [h.tab if h.win else "none", Binds.text(given.build)]); h.close(); await tap_(KEY_B); ok(h.win == null, "B is a letter like any other")
	await tap_(given.sword); ok(p.weapon == 1, "the sword"); await tap_(given.hands); ok(p.weapon == 0, "and away")
	var c := ConfigFile.new(); Binds.write(c); ok(c.get_section_keys("keys").size() == given.size() and not c.has_section("pad"), "what was moved is written: %d" % c.get_section_keys("keys").size())
	Binds.as_it_was(); c = ConfigFile.new(); Binds.write(c); ok(not c.has_section("keys") and not c.has_section("keys2") and Pad.say("{build}") == "B", "and as it was, nothing")
	ok(Pad.say("{hit}, {dig}, {guard}, {done}, {copy}") == "LEFT MOUSE, LMB, RMB, RMB, MMB", "the mouse as the game comes: " + Pad.say("{hit}, {dig}, {guard}, {done}, {copy}")); Pad.on = was; leave(w)
## Two on one key in one place are told and not allowed, and can change places.
func test_keys_clash() -> void:
	var was := Pad.on; Pad.on = false
	ok(Binds.clash("use", KEY_Q) == "swap" and Binds.clash("forward", KEY_SPACE) == "jump" and Binds.clash("climb", KEY_W) == "throttle", "who has it")
	ok(Binds.clash("forward", KEY_W) == "" and Binds.clash("throttle", KEY_W) == "" and Binds.clash("climb", KEY_SPACE) == "", "on foot and at a wheel are two places")
	ok(Binds.can_swap("use", KEY_Q), "they can change places"); Binds.swap("use", KEY_Q); ok(Binds.code("use") == KEY_Q and Binds.code("swap") == KEY_E and Pad.say("{use} {swap}") == "Q E", "and do")
	Binds.swap("use", KEY_E); ok(Binds.own.is_empty(), "back")
	ok(Binds.clashes("use", KEY_W) == ["forward", "throttle"], "%s" % [Binds.clashes("use", KEY_W)]); ok( Binds.can_swap("use", KEY_W), "two that never meet take E together"); Binds.swap("use", KEY_W); ok(Binds.code("forward") == KEY_E and Binds.code("throttle") == KEY_E, "both"); Binds.as_it_was()
	ok(Binds.clash("use", KEY_MASK_SHIFT | KEY_X) == "trowel" and not Binds.fits("use", KEY_MASK_SHIFT | KEY_X), "what is held is one key"); ok(not Binds.can_swap("trowel", KEY_E), "so use cannot take two")
	for k: int in [KEY_ESCAPE, KEY_QUOTELEFT, KEY_F11, KEY_NONE]: ok(not Binds.fits("use", k), "never %d" % k)
	Pad.on = was
## Two keys together go first, then the key alone, whatever else is held to run or sneak.
func test_keys_chords() -> void:
	var ev := func(k: int, m := 0) -> InputEventKey: var e := InputEventKey.new(); e.physical_keycode = k as Key; e.pressed = true; e.shift_pressed = m & KEY_MASK_SHIFT != 0; e.ctrl_pressed = m & KEY_MASK_CTRL != 0; e.alt_pressed = m & KEY_MASK_ALT != 0; return e
	ok(Binds.action(ev.call(KEY_Z)) == "mirror" and Binds.action(ev.call(KEY_Z, KEY_MASK_CTRL)) == "undo", "Z and Ctrl+Z")
	ok(Binds.action(ev.call(KEY_X)) == "remove" and Binds.action(ev.call(KEY_X, KEY_MASK_SHIFT)) == "trowel" and Binds.action(ev.call(KEY_R, KEY_MASK_SHIFT | KEY_MASK_CTRL)) == "turn_back", "Shift")
	ok(Binds.action(ev.call(KEY_E, KEY_MASK_CTRL)) == "use" and Binds.action(ev.call(KEY_B, KEY_MASK_SHIFT)) == "build" and Binds.action(ev.call(KEY_CTRL, KEY_MASK_CTRL)) == "roll", "sneaking and running block nothing")
	var mac: InputEventKey = ev.call(KEY_Z); mac.meta_pressed = true; ok(Binds.action(mac) == "undo", "Command is Ctrl")
	Binds.put("build", KEY_MASK_SHIFT | KEY_E); ok(Binds.action(ev.call(KEY_E, KEY_MASK_SHIFT)) == "build" and Binds.action(ev.call(KEY_E)) == "use", "a chord of your own"); ok(Binds.text(KEY_MASK_SHIFT | KEY_E) == "SHIFT+E", Binds.text(KEY_MASK_SHIFT | KEY_E)); Binds.as_it_was()
## A file from before loads as ever, one with nonsense in it keeps what makes sense.
## The buttons of a mouse and its wheel are keys like any other, where a window does not need them.
func test_keys_mouse() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_XBUTTON1; e.pressed = true
	ok(Binds.action(e) == "" and Binds.codes("talk") == [KEY_N, MOUSE_BUTTON_XBUTTON1] and Binds.text(Binds.code("talk", 1)) == "MOUSE 4", "talk has two: %s" % [Binds.codes("talk")])
	for q in [[MOUSE_BUTTON_LEFT, "hit"], [MOUSE_BUTTON_RIGHT, "guard"], [MOUSE_BUTTON_MIDDLE, "copy"], [MOUSE_BUTTON_WHEEL_UP, "closer"], [MOUSE_BUTTON_WHEEL_DOWN, "farther"]]: e.button_index = q[0]; ok(Binds.action(e) == q[1] and Binds.code(q[1]) == q[0], "%s: %s" % [q[1], Binds.action(e)])
	for a: String in Binds.all(): ok(Binds.fits(a, MOUSE_BUTTON_WHEEL_UP) != (a in Binds.HELD), "the wheel is never held: %s" % a)
	for a: String in ["build", "research", "market", "map", "stores", "deeds", "chat", "talk", "tongue", "bare", "picture", "tablets", "games"]: ok(not Binds.fits(a, MOUSE_BUTTON_LEFT) and not Binds.fits(a, MOUSE_BUTTON_RIGHT) and Binds.fits(a, MOUSE_BUTTON_MIDDLE) and Binds.fits(a, MOUSE_BUTTON_XBUTTON2), "a click on a window is the window's: %s" % a)
	for a: String in ["hit", "guard", "jump", "use", "copy", "closer", "dye", "view", "overview"]: ok(Binds.fits(a, MOUSE_BUTTON_LEFT) and Binds.fits(a, MOUSE_BUTTON_RIGHT), "%s may have them" % a)
	ok(not Binds.fits("map", KEY_MASK_SHIFT | MOUSE_BUTTON_MIDDLE) and not Binds.fits("hit", KEY_MASK_CTRL | KEY_G), "no two together")
	Binds.put("map", MOUSE_BUTTON_XBUTTON1); e.button_index = MOUSE_BUTTON_XBUTTON1
	ok(Binds.action(e) == "map" and Binds.name_of("map") == "MOUSE 4" and Binds.clashes("deeds", e.button_index) == ["map"] and Binds.codes("talk") == [KEY_N] and Binds.second.is_empty(), "talk gives it up unasked: %s" % [Binds.codes("talk")])
	Binds.put("map", KEY_M); ok(Binds.codes("talk") == [KEY_N, MOUSE_BUTTON_XBUTTON1], "and has it back"); Binds.put("talk", 0, 1); ok(Binds.codes("talk") == [KEY_N] and Binds.second == {talk = 0}, "emptied: %s" % [Binds.second]); Binds.as_it_was(); Pad.on = was
## Every action may have a second key or button, and it plays as the first does.
func test_keys_second() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); var w := world(); await frames(3); var p := w.player; var h = w.hud; p.control = true
	Binds.put("forward", KEY_UP, 1); Binds.put("build", KEY_F6, 1); Binds.put("hit", KEY_F7, 1); Binds.put("guard", KEY_F8, 1)
	for k: Key in [KEY_W, KEY_UP]: key_(k, true); await frames(2); ok(p.walk.wish().length() > 0.5, "walks by %d" % k); key_(k, false); await frames(2); ok(p.walk.wish() == Vector3.ZERO, "and stops")
	await tap_(KEY_F6); ok(h.win != null and h.tab == "build", "the second key builds"); h.close(); await tap_(KEY_B); ok(h.win != null and h.tab == "build", "as the first does"); h.close(); await frames(3)
	p.weapon = 0; key_(KEY_F7, true); await frames(2); ok(p.lmb, "a key strikes"); key_(KEY_F7, false); await frames(2); ok(not p.lmb, "until it is let go")
	key_(KEY_F8, true); await frames(2); ok(p.rmb, "a key guards"); key_(KEY_SHIFT, true); var up := InputEventKey.new(); up.physical_keycode = KEY_F8; up.keycode = KEY_F8; up.shift_pressed = true; Input.parse_input_event(up); await frames(2); ok(not p.rmb, "let go with something else held"); key_(KEY_SHIFT, false)
	# both at once: the second to go down does nothing, the last to come up ends it
	var mouse := InputEventMouseButton.new(); mouse.button_index = MOUSE_BUTTON_LEFT; mouse.pressed = true; var key := InputEventKey.new(); key.physical_keycode = KEY_F7; key.pressed = true
	p._unhandled_input(mouse); ok(p.lmb, "the button"); p.lmb_t = 0.2; p._unhandled_input(key); ok(p.lmb and p.lmb_t == 0.2, "the key on top of it begins nothing anew")
	mouse.pressed = false; p._unhandled_input(mouse); ok(p.lmb, "one is still down"); key.pressed = false; p._unhandled_input(key); ok(not p.lmb, "the last one ends it")
	key.pressed = true; key.echo = true; p._unhandled_input(key); ok(not p.lmb, "an echo never counts"); key.echo = false
	key_(KEY_F7, true); await frames(2); p.control = false; await frames(2); key_(KEY_F7, false); await frames(2); p.control = true; p.lmb = false; mouse.pressed = true; p._unhandled_input(mouse); ok(p.lmb, "what a window swallowed is forgotten"); mouse.pressed = false; p._unhandled_input(mouse); ok(not p.lmb, "and no more")
	# the console presses the first key, whatever that is
	Binds.put("hit", KEY_F10); Con.run("+attack"); await frames(4); ok(p.lmb and Input.is_physical_key_pressed(KEY_F10), "+attack follows the key"); Con.run("-attack"); await frames(4); ok(not p.lmb and not Input.is_physical_key_pressed(KEY_F10), "and lets go"); Binds.as_it_was()
	# the wheel moves to another action
	ok(Binds.clash("map", MOUSE_BUTTON_WHEEL_UP) == "closer" and Binds.can_swap("map", MOUSE_BUTTON_WHEEL_UP), "the wheel is the camera's"); Binds.swap("map", MOUSE_BUTTON_WHEEL_UP); ok(Binds.code("closer") == KEY_M and Binds.code("map") == MOUSE_BUTTON_WHEEL_UP, "they change places")
	var far := p.view.dist; var turn := InputEventMouseButton.new(); turn.button_index = MOUSE_BUTTON_WHEEL_UP; turn.pressed = true; p._unhandled_input(turn); h._unhandled_input(turn); ok(p.view.dist == far and h.win != null and h.tab == "map", "and the wheel opens the map"); h.close(); await frames(3)
	turn.button_index = MOUSE_BUTTON_WHEEL_DOWN; p.view.dist = 4.4; p._unhandled_input(turn); ok(p.view.dist > 4.4, "the other way is still the camera's"); Binds.as_it_was(); Pad.on = was; leave(w)
## Two keys of one action change places, a key that is taken can be taken over, and nothing is ever on two.
func test_keys_two() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was()
	Binds.put("forward", KEY_UP, 1); ok(Binds.codes("forward") == [KEY_W, KEY_UP], "two"); Binds.put("forward", KEY_UP); ok(Binds.codes("forward") == [KEY_UP, KEY_W], "they change places: %s" % [Binds.codes("forward")])
	Binds.put("forward", KEY_UP, 1); ok(Binds.codes("forward") == [KEY_W, KEY_UP] and Binds.own.is_empty(), "and back"); Binds.put("forward", 0, 1); ok(Binds.codes("forward") == [KEY_W] and Binds.second.is_empty(), "emptied")
	Binds.put("jump", KEY_SPACE, 1); ok(Binds.codes("jump") == [KEY_SPACE], "the first is never empty")
	ok(not Binds.can_swap("build", KEY_M, 1), "map has nothing else"); Binds.put("map", KEY_F8, 1)
	ok(Binds.can_swap("build", KEY_M, 1), "it has now"); Binds.swap("build", KEY_M, 1); ok(Binds.codes("build") == [KEY_B, KEY_M] and Binds.codes("map") == [KEY_F8], "taken, and the second moves up: %s %s" % [Binds.codes("build"), Binds.codes("map")])
	Binds.put("map", KEY_F10, 1); Binds.put("research", 0, 1); ok(Binds.can_swap("research", KEY_F10, 1), "a second can be taken"); Binds.swap("research", KEY_F10, 1); ok(Binds.codes("map") == [KEY_F8] and Binds.codes("research") == [KEY_T, KEY_F10], "and is gone there")
	Binds.as_it_was(); Binds.put("use", KEY_F8, 1); Binds.swap("use", KEY_Q, 1); ok(Binds.codes("use") == [KEY_E, KEY_Q] and Binds.codes("swap") == [KEY_F8], "what was there goes back: %s %s" % [Binds.codes("use"), Binds.codes("swap")])
	Binds.as_it_was(); Binds.put("build", KEY_F8, 1); ok(Binds.clash("use", KEY_F8) == "build" and Binds.can_swap("use", KEY_F8), "somebody's second counts"); Binds.swap("use", KEY_F8); ok(Binds.codes("build") == [KEY_B, KEY_E] and Binds.codes("use") == [KEY_F8], "%s %s" % [Binds.codes("build"), Binds.codes("use")])
	Binds.as_it_was(); ok(not Binds.can_swap("hit", KEY_M), "a window cannot have the button, so strike cannot take its key"); Binds.put("map", KEY_F8, 1); ok(not Binds.can_swap("hit", KEY_M), "nor with a second one"); ok(Binds.can_swap("jump", MOUSE_BUTTON_MIDDLE) and not Binds.can_swap("jump", MOUSE_BUTTON_MIDDLE, 1), "copy can go by space, but not by nothing")
	Binds.put("copy", KEY_F3, 1); ok(Binds.can_swap("jump", MOUSE_BUTTON_MIDDLE, 1), "with a second key it can give the button up"); Binds.as_it_was(); Pad.on = was
func test_keys_file() -> void:
	var c := ConfigFile.new(); c.set_value("options", "fov", 70); c.set_value("me", "name", "Ada"); Binds.read(c); ok(Binds.own.is_empty() and not Binds.pad_changed(), "an old file")
	c.set_value("keys", "use", KEY_P); c.set_value("keys", "nothing_of_the_kind", KEY_U); c.set_value("keys", "jump", "banana"); c.set_value("keys", "run", KEY_MASK_CTRL | KEY_K); c.set_value("keys", "map", KEY_ESCAPE); c.set_value("keys", "build", 0x40fffff); c.set_value("keys", "undo", KEY_MASK_CTRL | KEY_Y)
	c.set_value("pad", "foot/a", "b"); c.set_value("pad", "foot/b", "a"); c.set_value("pad", "seat/x", "y"); c.set_value("pad", "more/a", "nonsense"); Binds.read(c)
	ok(Binds.own == {use = KEY_P, undo = KEY_MASK_CTRL | KEY_Y}, "only sense: %s" % [Binds.own]); ok(Binds.pads == {foot = {a = "b", b = "a"}, seat = {}, more = {}}, "and only whole exchanges: %s" % [Binds.pads])
	var d := ConfigFile.new(); Binds.write(d); Binds.read(d); ok(Binds.own.use == KEY_P and Binds.pads.foot.a == "b", "and back again")
	c = ConfigFile.new(); c.set_value("keys", "map", 8); Binds.read(c); ok(Binds.own == {map = 8} and Binds.second.is_empty() and Binds.codes("talk") == [KEY_N], "a file of 0.6.0: %s" % [Binds.own])
	c.set_value("keys2", "forward", KEY_UP); c.set_value("keys2", "talk", 0); c.set_value("keys2", "hit", KEY_F7); c.set_value("keys2", "guard", MOUSE_BUTTON_WHEEL_UP); c.set_value("keys2", "build", KEY_B); c.set_value("keys2", "jump", "banana"); c.set_value("keys2", "run", KEY_ESCAPE); c.set_value("keys2", "nothing_of_the_kind", KEY_U); c.set_value("keys2", "use", 0); Binds.read(c)
	ok(Binds.second == {forward = KEY_UP, talk = 0, hit = KEY_F7}, "only sense there too: %s" % [Binds.second]); d = ConfigFile.new(); Binds.write(d); Binds.read(d); ok(Binds.own == {map = 8} and Binds.second == {forward = KEY_UP, talk = 0, hit = KEY_F7}, "and back: %s" % [Binds.second]); Binds.read(ConfigFile.new())
## The second key on the page, and every button of the mouse.
## The dash took the key of the broken steps, they that of the kneeling, and that the one of the dash. What somebody chose stays.
func test_keys_changed_places() -> void:
	var own := Binds.own; var sec := Binds.second; var pads := Binds.pads; var c := ConfigFile.new(); c.set_value("keys", "jump", KEY_F8); Binds.read(c); ok(Binds.code("roll") == KEY_CTRL and Binds.code("sneak") == KEY_C and Binds.code("kneel") == KEY_ALT, "the new places")
	c = ConfigFile.new(); c.set_value("keys", "sneak", KEY_F8); c.set_value("keys", "map", KEY_CTRL); Binds.read(c); ok(Binds.code("map") == KEY_CTRL and Binds.code("roll") == KEY_ALT and Binds.code("sneak") == KEY_F8, "their own key stays, and the dash where it was: %s" % [Binds.own])
	for a: String in Binds.BEFORE: ok(Binds.clash(a, Binds.code(a)) == "", "%s has a key of its own" % a)
	Binds.own = own; Binds.second = sec; Binds.pads = pads; Binds.version += 1
## Ctrl+Z takes back what was built and throws nobody.
func test_dash_or_undo() -> void:
	var w := world(); var p := w.player; p.unbind(); p.pos = w.terrain.at(Vector2(40, 84)); p.vehicle = 0; p.on = 0; p.dead = false; p.control = true; p.grounded = true; p.gait.spend(-9.0); await frames(2)
	var key := func(k: Key, down: bool, ctrl := false) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; e.ctrl_pressed = ctrl; p.input.pressed(e)
	p.builder.set_build("crate"); key.call(KEY_CTRL, true); key.call(KEY_Z, true, true); key.call(KEY_Z, false, true); key.call(KEY_CTRL, false); ok(not p.gait.dashing(), "with another key it is no dash")
	key.call(KEY_CTRL, true); ok(not p.gait.dashing(), "who builds waits"); key.call(KEY_CTRL, false); ok(p.gait.dashing(), "until it is let go"); p.unbind(); p.builder.set_build(""); p.gait.spend(-9.0); key.call(KEY_CTRL, true); ok(p.gait.dashing(), "with free hands at once"); key.call(KEY_CTRL, false); leave(w)
## The page of the keys: found by name or by key, and parts that shut.
func test_keys_page_search() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); KeysPage.shut = {}; var w := world(); await frames(3); var h = w.hud; h.pages.settings.tab = 6; h.open("settings"); await frames(3)
	var shown := func() -> KeysPage: return h.win.find_children("*", "KeysPage", true, false)[0]
	var seen := func() -> Array: var q: KeysPage = shown.call(); return q.rows.keys().filter(func(id): return q.rows[id].key.is_visible_in_tree())
	var head := func(g: String) -> Button: return shown.call().groups.filter(func(q): return q[0] == g)[0][1]
	var type_ := func(t: String) -> void: var e: LineEdit = shown.call().edit; e.text = t; e.text_changed.emit(t); await frames(2)
	var page: KeysPage = shown.call()
	var all: int = page.rows.size(); ok(seen.call().size() == all and h.cur.win.get_meta("search") == page.edit and not page.is_ancestor_of(page.edit), "all open, and a field above the list")
	await type_.call("map: clo"); ok(seen.call() == ["map_in"] and head.call("Windows").visible and page.groups.filter(func(q): return q[1].visible).size() == 1, "by name, without empty headings: %s" % [seen.call()])
	await type_.call("f4"); ok(seen.call() == ["wiki"], "by key: %s" % [seen.call()]); await type_.call("zzzz"); ok(seen.call().is_empty() and page._none.visible, "nothing")
	_tap_key(KEY_SLASH); _tap_key(KEY_SLASH, false); await frames(2); ok(h.tab == "settings" and page.edit.is_editing(), "/ goes into it"); _tap_key(KEY_ESCAPE); _tap_key(KEY_ESCAPE, false); await frames(2); ok(h.tab == "settings" and page.edit.text == "" and seen.call().size() == all and not page._none.visible, "Escape empties first")
	head.call("Windows").pressed.emit(); await frames(2); var few: int = seen.call().size(); ok(few < all and not "build" in seen.call() and head.call("Windows").visible and not head.call("Windows").get_meta("sign").open, "a press shuts: %d" % few)
	await type_.call("build"); ok("build" in seen.call() and head.call("Windows").get_meta("sign").open, "a search opens all"); head.call("Windows").pressed.emit(); await type_.call(""); ok(seen.call().size() == few, "and shut stays shut")
	_tap_key(KEY_ESCAPE); _tap_key(KEY_ESCAPE, false); await frames(2); h.close(); h.open("settings"); await frames(3); page = shown.call(); ok(seen.call().size() == few and page.edit.text == "", "also in the next window"); head.call("Windows").pressed.emit(); await frames(2); ok(seen.call().size() == all, "until it is pressed again")
	Pad.on = true; Pad.changed.emit(); await frames(3); var by: String = Pad.WORDS.xbox[Binds.to("foot", "lb")] if not Pad.sony else Pad.WORDS.sony[Binds.to("foot", "lb")]; await type_.call(by.to_lower()); ok("foot/lb" in seen.call() and not "foot/a" in seen.call(), "a controller's button: %s" % [seen.call()]); await type_.call("jump"); ok(seen.call() == ["foot/a"], "and what it does: %s" % [seen.call()])
	h.close(); h.pages.settings.tab = 0; KeysPage.shut = {}; Pad.on = was; leave(w)
func test_keys_page_mouse() -> void:
	var was := Pad.on; Pad.on = false; Binds.as_it_was(); var w := world(); await frames(3); var h = w.hud; h.pages.settings.tab = 6; h.open("settings"); await frames(3)
	if is_instance_valid(Loading.now): Loading.now.visible = false   # without a screen nobody takes the cover away, and it is in the way of the pointer
	var page: KeysPage = h.win.find_children("*", "KeysPage", true, false)[0]
	var click := func(c: Control, b := MOUSE_BUTTON_LEFT) -> void:
		h.scroller.ensure_control_visible(c); await frames(3); var at := c.get_global_transform_with_canvas() * (c.size / 2)
		for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = at; e.global_position = at; get_viewport().push_input(e, true)
		await frames(3)
	var row := func(id: String) -> Dictionary: return page.rows[id]
	ok(row.call("talk").key.text == "N" and row.call("talk").key2.text == "MOUSE 4" and row.call("build").key2.text == "" and row.call("hit").key.text == "LMB" and row.call("closer").key.text == "WHEEL UP", "two keys a row")
	await click.call(row.call("jump").key2); ok(page.waiting == "jump" and row.call("jump").key2.text == "Press a key" and row.call("jump").key.text == "SPACE" and not row.call("jump").note.visible, "the second waits")
	await click.call(row.call("jump").key2); ok(page.waiting == "" and row.call("jump").says.text == "LMB is Strike, dig, place already", "the left button, on the button that waits: " + row.call("jump").says.text); await click.call(row.call("jump").no)
	await click.call(row.call("hit").key2); await click.call(row.call("hit").key2); ok(page.waiting == "" and Binds.codes("hit") == [MOUSE_BUTTON_LEFT], "what it has already changes nothing"); await click.call(row.call("jump").key2); await click.call(row.call("jump").key2, MOUSE_BUTTON_XBUTTON2); ok(Binds.codes("jump") == [KEY_SPACE, MOUSE_BUTTON_XBUTTON2], "a side button: %s" % [Binds.codes("jump")])
	await click.call(row.call("kneel").key2); await click.call(row.call("run").key2); ok(page.waiting == "run" and Binds.codes("kneel") == [KEY_ALT], "anywhere else it gives up: %s" % page.waiting)
	await click.call(row.call("run").key, MOUSE_BUTTON_WHEEL_DOWN); ok(page.waiting == "run" and Binds.code("run", 1) == 0, "a wheel that cannot be had only scrolls")
	await click.call(row.call("jump").key, MOUSE_BUTTON_MIDDLE); ok(page.waiting == "" and Binds.code("run", 1) == 0 and row.call("run").says.text == "MMB is Take one like it already", "the middle button anywhere: " + row.call("run").says.text)
	ok(not row.call("run").swap.visible, "it has nothing else to go by"); await click.call(row.call("run").no)
	await click.call(row.call("map").key); await click.call(row.call("map").key, MOUSE_BUTTON_RIGHT); ok(page.waiting == "" and Binds.codes("map") == [KEY_M], "no right button for a window")
	await click.call(row.call("map").key); await click.call(row.call("map").key); ok(page.waiting == "" and Binds.codes("map") == [KEY_M], "nor the left, and it does not start anew")
	await click.call(row.call("jump").key2); ok(row.call("jump").empty.visible, "a second key can be given up"); await click.call(row.call("jump").empty); ok(Binds.codes("jump") == [KEY_SPACE] and page.waiting == "" and not row.call("jump").note.visible, "left empty")
	await click.call(row.call("talk").key2); await click.call(row.call("talk").empty); ok(Binds.codes("talk") == [KEY_N] and row.call("talk").back.visible, "talk too"); row.call("talk").back.pressed.emit(); ok(Binds.codes("talk") == [KEY_N, MOUSE_BUTTON_XBUTTON1] and not Binds.changed(), "as it was")
	await click.call(row.call("map").key2); await tap_(KEY_F8); await click.call(row.call("build").key2); await tap_(KEY_M); ok(row.call("build").swap.text == "Take it" and row.call("build").says.text == "M is Map already", "nothing would come back: " + row.call("build").swap.text)
	await click.call(row.call("build").swap); ok(Binds.codes("build") == [KEY_B, KEY_M] and Binds.codes("map") == [KEY_F8], "taken: %s %s" % [Binds.codes("build"), Binds.codes("map")])
	row.call("map").back.pressed.emit(); ok(Binds.codes("map") == [KEY_F8] and row.call("map").says.text == "M is Build already", "as it was asks: " + row.call("map").says.text)
	row.call("map").swap.pressed.emit(); ok(Binds.codes("map") == [KEY_M] and Binds.codes("build") == [KEY_B, KEY_F8], "%s %s" % [Binds.codes("map"), Binds.codes("build")])
	row.call("build").back.pressed.emit(); ok(Binds.codes("build") == [KEY_B] and not Binds.changed() and page.all_back.disabled, "all as it was")
	await click.call(row.call("forward").key2); await tap_(KEY_UP); page.all_back.pressed.emit(); ok(Binds.codes("forward") == [KEY_W] and row.call("forward").key2.text == "", "all as they were"); h.close(); h.pages.settings.tab = 0; Pad.on = was; leave(w)
## The controller: two buttons change places, per group, and hints draw the new one.
func test_keys_pad() -> void:
	var was := Pad.on; Pad.on = true; var w := world(); await frames(3); var p := w.player
	var push := func(b: JoyButton, down_: bool) -> void: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down_; Input.parse_input_event(ev); Input.flush_buffered_events()
	Binds.pad_put("foot", "a", "y"); ok(Binds.to("foot", "a") == "y" and Binds.to("foot", "y") == "a" and Binds.from("foot", "y") == "a", "swapped")
	ok(Pad.find("jump") == ["y"] and Pad.find("swap") == ["a"] and Pad.find("jawbone") == ["a"], "hints: %s %s %s" % [Pad.find("jump"), Pad.find("swap"), Pad.find("jawbone")])
	push.call(JOY_BUTTON_Y, true); await frames(6); ok(Pad.held("jump") and not p.grounded, "Y jumps"); push.call(JOY_BUTTON_Y, false); await frames(60)
	@warning_ignore("static_called_on_instance")
	Binds.pad_put("more", "x", "lb"); ok(Pad.under("lb") == "dye" and Pad.under("x") == "plant" and Pad.find("dye") == ["back", "lb"] and Pad.find("plant") == ["back", "x"], "under View: %s %s" % [Pad.find("dye"), Pad.find("plant")])
	Binds.pad_put("seat", "x", "a"); ok(Binds.from("seat", "a") == "x" and Binds.from("foot", "x") == "x", "a wheel has its own"); Binds.pad_put("seat", "a", "lt"); ok(not "lt" in Binds.pads.seat.values(), "its triggers stay")
	Binds.pad_put("foot", "start", "a"); Binds.pad_put("foot", "a", "start"); ok(Binds.to("foot", "a") == "y", "Menu stays"); Binds.pad_as_it_was(); ok(Pad.find("jump") == ["a"] and not Binds.pad_changed(), "as it was"); Pad.on = was; leave(w)
## The page itself: press the row, press the key. Nothing else hears it, Escape gives up, and a controller does the same.
# ---------------------------------------------------------------- pins on the map, and flyers sent home
func test_pins_rules() -> void:
	var said := []; var s := Sim.new(5); s.emit = func(m, d, to := 0): said.append([m, d, to])
	var a := s.join(1, "Ada", "a1".repeat(8)); var b := s.join(2, "Ben", "b2".repeat(8)); var pins: Pins = s.parts.pins; var at := Vector2(30, 40)
	var told := func(to: int) -> Array: var r: Array = said.filter(func(q): return q[0] == "pins" and q[2] == to); return r[-1][1][0] if r else [null]
	s.request(1, "pin_put", [0, at, "  Good\n ore  here and much more than fits  ", "dig", false]); var l: Array = told.call(2)
	ok(l.size() == 1 and l[0][1] == at and l[0][2] == "Good ore here and much m" and l[0][3] == "dig" and l[0][5] == "Ada" and not l[0][6] and told.call(1)[0][6], "the crew sees it, trimmed: %s" % [l])
	said.clear(); s.request(1, "pin_put", [0, at, "mine", "star", true]); ok(told.call(1).size() == 2 and told.call(2) == [null] and pins.hello(b).rows.size() == 1, "one's own is told to nobody else")
	ok(a.id != "" and not str(said).contains(a.id) and not str(pins.hello(b)).contains(a.id), "and nobody hears who somebody is")
	var own: int = pins.all.keys()[1]; var crew: int = pins.all.keys()[0]
	s.request(2, "pin_put", [own, at, "x", "flag", false]); s.request(2, "pin_drop", [own]); ok(pins.all[own].name == "mine", "nor may touch it"); s.request(2, "pin_put", [crew, at, "x", "flag", true]); ok(not pins.all[crew].own, "what another set stays the crew's")
	s.request(2, "pin_put", [crew, Vector2(1, 2), "", "eye", false]); ok(pins.all[crew].at == Vector2(1, 2) and pins.all[crew].name == "" and told.call(1)[0][3] == "eye" and pins.all[crew].who == "Ada", "but anybody may change it")
	said.clear(); s.request(1, "pin_put", [crew, at, "", "eye", true]); ok(told.call(2) == [], "who set it may take it back"); s.request(1, "pin_put", [crew, at, "", "eye", false]); ok(told.call(2).size() == 1, "and give it again")
	for x in [[], [0], [0, "x", "", "flag", false], [0, Vector2(INF, 0), "", "flag", false], [0, Vector2(2000, 0), "", "flag", false], [0, at, "", "skull", false], [0, at, 3, "flag", false], [99, at, "", "flag", false], ["1", at, "", "flag", false], [0, at, "", "flag", 1]]: s.request(2, "pin_put", x)
	for x in [[], ["1"], [99]]: s.request(2, "pin_drop", x)
	ok(pins.all.size() == 2, "nonsense changes nothing"); ok(s.goals == [], "the goal of the crew is another thing")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var c := t.join(7, "Ada", "a1".repeat(8)); var e := t.join(8, "Eve", "e5".repeat(8)); ok(t.parts.pins.rows(c) == pins.rows(a) and t.parts.pins.rows(e).size() == 1, "all is there after loading, and whose it is")
	t.request(7, "pin_put", [0, at, "", "flag", false]); ok(t.parts.pins.all.size() == 3 and t.parts.pins.all.has(own), "a new number for a new one")
	t.parts.pins.take({next = "x", all = [3, [1, at], [4, Vector2(NAN, 0), "", "flag", false, "", ""], [5, at, "ok", "flag", false, "k", "Z"]]}); ok(t.parts.pins.all.keys() == [5], "of a strange save only what is sound")
	for i in 60: s.request(2, "pin_put", [0, at, "", "flag", false]); s.request(2, "pin_put", [0, at, "", "flag", true])
	ok(pins.all.values().filter(func(q): return not q.own).size() == Data.PINS.most and pins.all.values().filter(func(q): return q.own and q.by == Pins.key(b)).size() == Data.PINS.own, "there is a limit"); s.request(2, "pin_drop", [crew]); ok(not pins.all.has(crew) and told.call(1).size() == Data.PINS.most, "taken down for all")
func test_keys_page() -> void:
	var was := Pad.on; Pad.on = false; var w := world(); await frames(3); var h = w.hud; h.pages.settings.tab = 6; h.open("settings"); await frames(3)
	var page: KeysPage = h.win.find_children("*", "KeysPage", true, false)[0]; var key := func(id: String) -> Button: return page.rows[id].key
	ok(page.rows.size() == Binds.all().size() and key.call("build").text == "B" and not page.rows.build.back.visible and page.all_back.disabled, "every action with its key")
	key.call("build").pressed.emit(); ok(page.waiting == "build" and key.call("build").text == "Press a key", "waits"); await tap_(KEY_M); ok(h.win != null and h.tab == "settings" and page.waiting == "", "no window opens under it")
	ok(Binds.code("build") == KEY_B and page.rows.build.note.visible and page.rows.build.swap.visible and page.rows.build.says.text == "M is Map already", "told: " + page.rows.build.says.text)
	page.rows.build.swap.pressed.emit(); ok(Binds.code("build") == KEY_M and Binds.code("map") == KEY_B and key.call("map").text == "B" and page.rows.build.back.visible and not page.rows.build.note.visible, "swapped")
	key.call("use").pressed.emit(); await tap_(KEY_ESCAPE); ok(page.waiting == "" and Binds.code("use") == KEY_E and h.win != null, "Escape gives up, and closes nothing")
	key.call("use").pressed.emit(); await tap_(KEY_QUOTELEFT); ok(page.waiting == "use" and not Con.shown(), "the console's key is not to be had"); await tap_(KEY_F6); ok(Binds.code("use") == KEY_F6, "F6")
	key.call("sneak").pressed.emit(); key_(KEY_CTRL, true); await frames(1); ok(page.waiting == "sneak", "a modifier waits to be let go"); key_(KEY_CTRL, false); await frames(1); ok(page.rows.sneak.says.text == "CTRL is Dash already", "and is a key alone: " + page.rows.sneak.says.text)
	page.rows.sneak.no.pressed.emit(); ok(not page.rows.sneak.note.visible and Binds.code("sneak") == KEY_C, "kept")
	key.call("build").pressed.emit(); key_(KEY_CTRL, true); await frames(1); var e := InputEventKey.new(); e.physical_keycode = KEY_G; e.pressed = true; e.ctrl_pressed = true; Input.parse_input_event(e); await frames(2); key_(KEY_G, false); key_(KEY_CTRL, false); ok(Binds.name_of("build") == "CTRL+G", "two together: " + Binds.name_of("build"))
	page.rows.build.back.pressed.emit(); ok(page.rows.build.says.text == "B is Map already", "as it was may be taken"); page.rows.build.swap.pressed.emit(); page.all_back.pressed.emit(); ok(Binds.own.is_empty() and key.call("use").text == "E", "all as they were")
	var push := func(b: JoyButton) -> void: for down_ in [true, false]: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down_; Input.parse_input_event(ev); Input.flush_buffered_events(); await frames(2)
	await push.call(JOY_BUTTON_DPAD_DOWN); ok(Pad.on and page.pad and page.rows.has("foot/a") and page.rows.has("seat/x") and page.rows.has("more/x") and not page.rows.has("seat/lt") and not page.rows.has("foot/start"), "the buttons now")
	Pad.focus(key.call("foot/a")); await push.call(JOY_BUTTON_A); ok(page.waiting == "foot/a" and key.call("foot/a").text == "Press a button", "waits"); await push.call(JOY_BUTTON_B)
	ok(Binds.to("foot", "a") == "b" and h.win != null and page.rows["foot/a"].glyph.text == "{b}" and page.rows["foot/b"].glyph.text == "{a}", "swapped, and B closed nothing"); ok(Pad.at == key.call("foot/a"), "the highlight stays")
	await push.call(JOY_BUTTON_B); ok(h.tab == "pause", "B is the way back as ever in a window")
	h.open("settings"); await frames(3); page = h.win.find_children("*", "KeysPage", true, false)[0]; page.rows["foot/x"].key.pressed.emit(); await push.call(JOY_BUTTON_START); ok(page.waiting == "" and h.tab == "settings" and not Binds.pads.foot.has("x"), "Menu gives up")
	Binds.pad_as_it_was(); h.close(); h.pages.settings.tab = 0; Pad.on = false; leave(w)
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); await frames(2); m.go("settings", false); m.settings_page.tab = 6; m.redo_settings(); await frames(3)
	page = m.panel.find_children("*", "KeysPage", true, false)[0]; page.rows.use.key.pressed.emit(); await tap_(KEY_F6); ok(Binds.code("use") == KEY_F6 and page.rows.use.key.text == "F6", "and in the title menu"); Binds.as_it_was(); m.settings_page.tab = 0; m.free(); Pad.on = was
