extends "res://tests/client_bot.gd"
## Plays with a made-up controller: joypad events go in at the very front, as from a real one, and everything after that is
## the game. Starts in the main menu. Only the world is arranged by hand, so that there is something to use. See tests/pad.sh.

const AXES := {lx = JOY_AXIS_LEFT_X, ly = JOY_AXIS_LEFT_Y, rx = JOY_AXIS_RIGHT_X, ry = JOY_AXIS_RIGHT_Y, lt = JOY_AXIS_TRIGGER_LEFT, rt = JOY_AXIS_TRIGGER_RIGHT}
var good := true; var device := 0
func run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # goes on while the world stands still
	var only: String = get_parent().args.get("only", ""); looks(); if only: await press("down")   # --only tablets: just that. Some parts need what those before them built
	for part in (["land"] + Array(only.split(","))) if only else ["title", "land", "body", "fight", "building", "windows", "features", "voting", "carrying", "eating", "tablets", "stations", "vehicles", "trouble", "ark"]: await call(part)
	print("BOT pad %s" % ("OK" if good else "FAILED"))
	await wait(0.2); get_tree().quit(0 if good else 1)
func note(s: String) -> void: print("  %6.1f s  %s" % [t, s])
func check(what: String, ok: bool) -> void: good = step(what, ok) and good
func ev(b: String, down: bool) -> void:
	if AXES.has(b): axis(b, float(down)); return
	var e := InputEventJoypadButton.new(); e.device = device; e.pressed = down; e.button_index = Pad.BUTTONS.find_key(b); Input.parse_input_event(e); Input.flush_buffered_events()
func axis(a: String, v: float) -> void: var e := InputEventJoypadMotion.new(); e.device = device; e.axis = AXES[a]; e.axis_value = v; Input.parse_input_event(e); Input.flush_buffered_events()
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func press(b: String, n := 3) -> void: ev(b, true); await frames(n); ev(b, false); await frames(4)
func times(b: String, n: int) -> void: for i in n: await press(b)
func chord(b: String) -> void: ev("back", true); await frames(2); await press(b); ev("back", false); await frames(4)
func words(c: Control) -> String: return c.text if c is Button or c is LineEdit else str(c)
## Walks the highlight to a button by name, the way a thumb would.
func go(what: String, way := "down", limit := 24) -> bool:
	for i in limit:
		if is_instance_valid(Pad.at) and words(Pad.at) == what: return true
		await press(way)
	return is_instance_valid(Pad.at) and words(Pad.at) == what

## In the menu, where several stand in a row: down the left side, with a look to the right in each row. through: the page of the menu it is on.
func in_menu(what: String, through := "") -> bool:
	if through != "": if not await in_menu(through): return false
	if through != "": await press("a"); await wait(0.2)
	for i in 12:
		if words(Pad.at) == what: return true
		for k in 2: await press("right"); if words(Pad.at) == what: return true
		for k in 2: await press("left")
		await press("down")
	return false

func title() -> void:
	var main := get_parent(); await wait(0.5); var m = main.menu; check("no highlight before a controller is touched", not Pad.on and Pad.at == null)
	axis("lx", 0.12); await frames(2); check("a trembling stick is not a controller in use", not Pad.on); axis("lx", 0.0)
	await press("down"); check("first press shows the highlight: %s" % words(Pad.at), Pad.on and Pad.at != null and Pad.view.pen.visible)
	check("reach Settings", await go("Settings", "down")); await press("a"); check("A opens it", m.page == "settings")
	check("highlight starts in the list", Pad.scroll_of(Pad.at) != null); check("shoulders turn the pages", await _tab("Controls", m.settings_page))
	var was: float = Settings.v.sens; await press("right"); check("right raises a slider: %.2f to %.2f" % [was, Settings.v.sens], Settings.v.sens > was)
	ev("right", true); await wait(1.0); ev("right", false); await frames(2); check("and goes on while held: %.2f" % Settings.v.sens, Settings.v.sens > was + 0.2); Settings.v.sens = 1.0
	await times("down", 2); await press("a"); check("A throws a switch", Settings.v.invert); await press("left"); await press("right"); check("left and right leave it", Settings.v.invert); await press("a"); check("A switches it off", not Settings.v.invert)
	await times("down", 10); check("reach the button labels", Pad.at is OptionButton); await times("right", 2); check("right picks the next: PlayStation", Pad.sony and Pad.say("{hit}") == "R2"); await times("left", 2)
	for i in 6: await press("rb"); await press("down"); if Pad.at == null: check("highlight lost on page %d" % i, false)
	await press("b"); check("B goes back, to where you were: %s" % words(Pad.at), m.page == "home" and words(Pad.at) == "Settings")
	var site = load("res://tests/site_double.gd").new(); var real := [m.me, m.there]; m.me = site; m.there = site; site.be("in"); await go("Worlds", "up"); await press("a"); await wait(0.2); check("the worlds", m.page == "worlds" and shows("The Long River"))
	check("begins on the code: %s" % words(Pad.at), Pad.at is LineEdit); check("reach a world: %s" % words(Pad.at), await go("Manage")); await press("right"); check("and join it: %s" % words(Pad.at), words(Pad.at) == "Join" and Pad.at.get_meta("what", "").begins_with("join w")); await press("left"); await press("a"); await wait(0.1); check("the page of the world", m.page == "own"); check("reach Copy link: %s" % words(Pad.at), await go("Copy link", "up") or await go("Copy link", "left")); check("reach Delete", await go("Delete")); await press("b"); await wait(0.1); check("B: a page up", m.page == "worlds"); await press("rb"); await wait(0.1); check("shoulders turn to everybody's", m.tab == 1 and shows("Bethel 1")); check("reach New world", await go("By address", "down", 40) and await go("New world", "left")); await press("a"); await wait(0.1); check("begins on Go", words(Pad.at) == "Go"); await press("b"); await wait(0.1)
	m.tab = 0; site.be("out"); m.me = real[0]; m.there = real[1]; await press("b"); check("home", m.page == "home")
	await go("Worlds", "up"); await press("a"); check("join page", m.page == "worlds"); check("reach the address", await go(m.ip, "down") or Pad.at is LineEdit); await times("down", 1)
	for i in 6: if not Pad.at is LineEdit or Pad.at.secret: await press("up")
	m.ip = ""; Pad.at.text = ""; await press("a"); check("A on a text field opens the letters", Pad.typing())
	await press("up"); await press("a"); await press("x"); await press("a"); await press("a"); check("letters arrive: %s" % m.ip, m.ip == "11"); m.found["10.0.0.9"] = ["IMSS", "Late", 2, 24545, Data.VERSION]; m._news = true; await frames(4); check("a crew showing up does not close the letters", Pad.typing())
	await press("start"); check("Start finishes", not Pad.typing() and m.ip == "11"); check("the new crew is listed and reachable", await go("Join")); await press("b")
	check("reach New expedition", await go("New expedition", "up")); var rules := Data.RULES; Data.RULES = {}; await press("a"); check("no switch for what is not there", not shows("Pranks")); Data.RULES = {pranks = "Pranks"}; m.go("new"); await frames(4); check("one for what is", shows("Pranks")); Data.RULES = rules; m.go("new"); await frames(4); check("starts on Go", words(Pad.at) == "Go"); 
	check("reach Go", await go("Go")); m.o.rules.pranks = false; ev("a", true); await frames(6); ev("a", false); var end := Time.get_ticks_msec() + 60000; while main.world == null and Time.get_ticks_msec() < end: await frames(1)   # files are read at their own speed
	check("land", main.world != null); check("with the rules chosen there", not Net.sim.rules.pranks and Net.sim.rules.plagues)
func _tab(what: String, page) -> bool:
	for i in 7:
		if ["Display", "Lighting", "World", "Game", "Controls", "Sound", "Keys"][page.tab] == what: return true
		await press("rb")
	return false

func land() -> void:
	Net.stop(false); Net.host({seed = 5, crew = 0, name = "bot"}, false); await frames(3); var end := Time.get_ticks_msec() + 60000; while (get_parent().world == null or Net.hold) and Time.get_ticks_msec() < end: await frames(1)   # with --only nobody has read the files yet
	w = get_parent().world; Net.sim.old_hub(); w.placed(Net.sim.fac.save()[0].slice(0, 7), false); Net.sim.raid_t = 1e9; Net.sim.parts.demands.still = true; await wait(0.8); check("in play, highlight gone", Pad.root() == null and w.player.control)
	check("goals name the button", Pad.say(Data.OBJECTIVES[Data.step("sift")].text).contains("RT") and Pad.say(Data.OBJECTIVES[Data.step("stake")].text).contains("View + LB"))
	check("a quiet start: only how to walk", w.hud.at_step("sift") or w.hud.hint.text.contains("{walk}") and not w.hud.top.visible); w.player.weapon = 1; await wait(0.4); check("drawn sword explains itself", w.hud.hint_box.visible); w.player.weapon = 0
func body() -> void:
	var p := w.player; p.pos = w.terrain.at(Vector2(0, 13)); p.yaw = PI; await wait(0.3); axis("ly", -0.5); await wait(0.8); var slow := p.ground_speed; axis("ly", -1.0); await wait(0.8); var full := p.ground_speed
	check("half a push walks at %.1f, a full one at %.1f m/s" % [slow, full], slow > 0.8 and slow < full * 0.7 and full > 3.5); await press("l3"); await wait(0.8); check("stick pressed in: runs at %.1f m/s" % p.ground_speed, p.ground_speed > full * 1.4)
	axis("ly", 0.0); await wait(0.6); check("stands still again", p.ground_speed < 0.1 and not p.held("run")); axis("lx", 0.10); await wait(0.3); check("dead zone", p.ground_speed < 0.05); axis("lx", 0.0)
	var y := p.yaw; axis("rx", 0.3); await wait(0.5); axis("rx", 0.0); var a := absf(angle_difference(y, p.yaw)); y = p.yaw; axis("rx", 1.0); await wait(0.5); axis("rx", 0.0); var b := absf(angle_difference(y, p.yaw)); check("look: %.2f rad gently, %.2f at the rim" % [a, b], a > 0.02 and b > a * 5.0)
	var q := p.pitch; axis("ry", -1.0); await wait(0.2); axis("ry", 0.0); check("stick up looks up", p.pitch > q); q = p.pitch; Settings.v.pad_invert = true; axis("ry", -1.0); await wait(0.2); axis("ry", 0.0); check("inverted", p.pitch < q); Settings.v.pad_invert = false
	await press("a"); check("jump", not p.grounded); await wait(1.2); await press("b"); check("roll", p.dodge_t > 0.0); await wait(0.6)
	ev("rb", true); axis("ly", -1.0); await wait(0.4); check("sandwalk at %.1f m/s" % p.ground_speed, p.anim & 31 == Figures.SNEAK and p.ground_speed < 2.2); axis("ly", 0.0); ev("l3", true); await wait(0.3); check("kneel", p.anim & 31 == Figures.KNEEL); ev("l3", false); ev("rb", false); await wait(0.2)
	await press("r3"); check("overview", p.overview); await press("r3"); var d := p.view.dist; ev("up", true); await wait(1.2); ev("up", false); check("closer", p.view.dist < d); await press("up"); check("closest is first person", p.view.first_person); await press("down"); check("and back", not p.view.first_person); ev("down", true); await wait(0.5); ev("down", false); check("farther", p.view.dist > 2.3); p.view.dist = 4.4
	await press("right"); check("shield asked for", w.me().get("shield_on", false)); await press("right")
	var o = w.terrain.ores.filter(func(x): return x.item == "ore_fe")[0]; p.pos = w.terrain.at(o.pos); p.weapon = 2; await wait(0.3); ev("rt", true); var dug := await until(func(): return w.pack_load() >= 5, 15.0); check("dig: pack %d" % w.pack_load(), dug and p.anim & 31 == Figures.MINE); ev("rt", false); await wait(0.2); check("letting go stops", not p.lmb)
	p.pos = w.terrain.at(Vector2(0, 13)); p.yaw = 0.0; p.pitch = -0.1; await wait(0.4); check("prompt shows the button", w.hud.prompt_b.visible and not w.hud.prompt_k.visible); await press("x"); await wait(0.6); check("X unloads", w.pack_load() == 0)

func fight() -> void:
	var p := w.player; p.weapon = 0; await press("y"); check("Y draws the sword", p.weapon == 1); var front := p.p2() + Vector2(-sin(p.yaw), -cos(p.yaw)) * 2.0
	ev("lt", true); await frames(6); var f: int = w.me().fig; for i in 14: var j: Transform3D = w.figs.nat.joint(f, i); if not j.is_finite() or j.origin.distance_to(p.pos) > 4.0: note("joint %d of the guard: %s" % [i, j])
	check("guard at once parries", p.anim & 31 == Figures.BLOCK and p.blade.guard(front) == "parry"); await wait(0.5); check("a late one only blocks", p.blade.guard(front) == "block"); ev("lt", false); await frames(3); check("guard down", p.blade.guard(front) == "")
	axis("lt", 0.28); await frames(3); check("a resting finger does not guard", not p.rmb); axis("lt", 0.0)
	ev("lt", true); axis("ly", 0.7); axis("rx", 0.5); for n in 240: await get_tree().process_frame; for i in 14: var j: Transform3D = w.figs.nat.joint(f, i); if not j.is_finite() or j.origin.distance_to(p.pos) > 4.0: note("joint %d of the guard: %s at %s" % [i, j, p.pos]); n = 999
	ev("lt", false); axis("ly", 0.0); axis("rx", 0.0); await wait(0.5)
	await press("rt", 4); check("light blow", p.act == Figures.LIGHT); await wait(0.7); await press("rt", 24); check("held: slow blade", p.act == Figures.HEAVY); await wait(0.9)
	var e := Net.sim.spawn("enemy", front, "raider"); e.house = 0; var won := await until(func():
		var q: Vector2 = e.pos - p.p2(); p.yaw = atan2(-q.x, -q.y); if fmod(t, 0.6) < 0.018: ev("rt", true); ev("rt", false)
		return e.hp <= 0 or p.dead, 25.0)
	check("wins a duel", won and not p.dead); await wait(0.5)

func aim(c: Vector2) -> void: await look(w.terrain.at(c))
func building() -> void:
	var p := w.player; var s := Net.sim; for k in Data.ITEMS: s.storage[k] = 900
	await wait(0.6); axis("rt", 0.8); await frames(3); await press("lb"); axis("rt", 0.9); await frames(6); check("a trigger still held does not turn the window", w.hud.tab == "build" and not p.lmb); axis("rt", 0.0); await press("b")
	await press("lb"); check("LB opens build, highlight on a card", w.hud.tab == "build" and Pad.at is Button and Pad.scroll_of(Pad.at) != null); var cat: int = w.hud.pages.build.cat; await press("rb"); await wait(0.3); check("RB turns to the next kind", w.hud.pages.build.cat == cat + 1 and Pad.at != null and Pad.root().is_ancestor_of(Pad.at)); await press("lb"); await wait(0.3); check("LB back", w.hud.pages.build.cat == cat)
	var first := Pad.at; await press("right"); check("right moves on", Pad.at != first); await press("left"); check("left returns", Pad.at == first); await press("a"); await wait(0.2); check("ghost of %s in hand" % p.builder.build, p.builder.build != "" and w.hud.win == null and p.control)
	var home := Vector2(-20, 60); p.builder.set_build("belt1"); p.pos = w.terrain.at(home); p.vel = Vector3.ZERO; await wait(0.3); await aim(home + Vector2(1, -7)); var r := p.builder.rot; await press("x"); check("X turns", p.builder.rot == (r + 1) % 4); await press("y"); check("Y turns back", p.builder.rot == r)
	var cell: Vector2i = p.builder.path[0][0]; await press("a"); await wait(0.3); check("A places", w.fac.at(cell) != null); await aim(home + Vector2(-5, -9)); cell = p.builder.path[0][0]; ev("rt", true); await frames(3); await aim(home + Vector2(5, -9)); var n := p.builder.path.size(); ev("rt", false); await wait(0.4); check("hold and look: a line of %d" % n, n >= 5 and w.fac.at(cell) != null)
	await press("b"); check("B is done", p.builder.build == ""); await press("left"); check("D-pad left dismantles", p.builder.removing); await aim(Vector3(w.terrain.at((Vector2(cell) + Vector2(0.5, 0.5)) * 2.0)).x * Vector2.RIGHT + Vector2(0, (cell.y + 0.5) * 2.0)); await press("rt"); await wait(0.4); check("RT takes it away", w.fac.at(cell) == null); await press("b"); check("B ends it", not p.builder.removing and p.grounded and p.dodge_t <= 0.0)
	var at := Vector2i(-18, 32); var b := s.fac.add("smelter", at, 0) if s.fac.can_place("smelter", at) == "" else null; if b: w.fac.add("smelter", at, 0, b.id); w.builds.added(w.fac.at(at)); p.pos = w.terrain.at(b.center() + Vector2(0, 5)); p.yaw = 0.0; p.pitch = -0.2; await wait(0.4)
	if b: await press("x"); await wait(0.3); check("X opens the machine", w.hud.tab == "machine" and w.hud.win != null); var one := Pad.at; await press("down"); var way: Array = Pad._path; check("down reaches the next recipe", Pad.at != one); var was := Pad.at.get_instance_id(); await press("a"); await wait(0.2); check("choosing it rebuilds the window, highlight stays", Pad.at != null and Pad.at.get_instance_id() != was and Pad._path == way); await press("b"); check("B closes", w.hud.win == null)
	else: check("place for a smelter", false)

func windows() -> void:
	ev("back", true); await frames(24); check("View held: each hint is one button: %s" % w.hud.hint.shows(), w.hud.hint.shows().begins_with("{up} research") and "{left} gestures" in w.hud.hint.shows()); ev("back", false); await frames(3); await press("b")
	ev("back", true); await frames(2); ev("rt", true); await frames(3); check("View and RT: talk, and no throttle", Pad.held("talk") and Pad.trigger("rt") == 0.0); ev("back", false); await frames(3); check("still talking with View let go, no map", Pad.held("talk") and w.hud.win == null); ev("rt", false); await frames(3); check("RT up ends it", not Pad.held("talk"))
	var z: bool = Settings.v.tongue; await chord("b"); check("View and B: the tongue of angels", Settings.v.tongue != z); await chord("b")
	var s := Net.sim; var hud = w.hud; await press("back"); await wait(0.3); check("View opens the map", hud.tab == "map" and hud.win != null); axis("ry", -1.0); await wait(0.4); axis("ry", 0.0); check("map closer: %.1f x" % hud.chart.zoom, hud.chart.zoom > 1.5); var m: Vector2 = hud.chart.at; axis("lx", 1.0); await wait(0.3); axis("lx", 0.0); check("map moves", hud.chart.at.x > m.x); await press("down"); check("and still has a highlight", Pad.at != null)
	var seen := []
	for i in 6: await press("rt"); await wait(0.6); seen.append(hud.tab); if Pad.at == null or not Pad.root().is_ancestor_of(Pad.at): check("highlight in " + hud.tab, false)
	check("RT walks through %s" % ", ".join(seen), seen == ["stores", "deeds", "build", "research", "market", "map"]); await press("b"); check("B closes", hud.win == null and w.player.control)
	for q in [["up", "research"], ["right", "market"], ["down", "stores"]]: await chord(q[0]); await wait(0.3); check("View and %s: %s" % q, hud.win != null and hud.tab == q[1]); await press("b")
	ev("back", true); ev("left", true); await frames(3); check("View and D-pad left: the gestures", w.feature("gestures").open); ev("left", false); ev("back", false); await frames(3); check("let go with nothing chosen: nothing", not w.feature("gestures").open and w.player.tools.mime == 0)
	check("and no map after it", hud.win == null); s.credits = 1e7; s.level = 3; w.player.pos = w.terrain.at(Vector2(0, 8)); await wait(0.7)   # beside the old hub, which is a research station, too
	await chord("up"); await wait(0.6); var tries := 0
	var entry: LineEdit = hud._field(); await press("l3"); check("left stick pressed in: the letters for the search field", Pad.typing() and Pad.view.edit == entry); await press("a"); await press("start"); await wait(0.3); check("and what is typed narrows the list: %s" % entry.text, entry.text != ""); Search.wipe(entry); await wait(0.2)
	while (words(Pad.at) != "Research" or Pad.at.disabled) and tries < 12: tries += 1; await press("right" if tries % 3 else "down")
	var known: int = w.st.techs.size(); await press("a"); await wait(1.0); check("learns a technology: %d to %d" % [known, w.st.techs.size()], w.st.techs.size() > known); check("highlight outlives the rebuilt window: %s" % (words(Pad.at) if Pad.at else "none"), Pad.at != null and Pad.root().is_ancestor_of(Pad.at) and Pad.at.is_visible_in_tree())
	var y: int = hud.scroller.scroll_vertical; axis("ry", 1.0); await wait(0.6); axis("ry", 0.0); check("right stick scrolls", hud.scroller.scroll_vertical > y + 100); await press("down"); await wait(0.2); check("then the highlight is picked up in the list: %s" % words(Pad.at), hud.scroller.is_ancestor_of(Pad.at) and hud.scroller.get_global_rect().intersects(Pad.at.get_global_rect())); await press("b")
	await chord("right"); await wait(0.6); var c := s.credits; s.storage.raw_spice = 500; await wait(0.7); await press("a"); await wait(0.3); check("sells with A: %s" % words(Pad.at), s.credits > c)
	for i in 5: await press("rb"); await wait(0.5); if Pad.at == null: check("highlight in market page %d" % hud.pages.market.tab, false)
	check("market pages go round", hud.pages.market.tab == 0); await press("b")
	await press("start"); await wait(0.2); check("Start opens the menu on %s" % words(Pad.at), hud.tab == "pause" and words(Pad.at) == "Return"); check("Settings", await in_menu("Settings")); await press("a"); await wait(0.2); check("opens", hud.tab == "settings"); await press("b"); check("B returns to the menu", hud.tab == "pause"); await leaves(hud); await press("start"); await wait(0.2); await herd(hud); await wiki(hud); await plans(hud); await press("start"); await wait(0.2); await mirror(hud); await press("start"); await wait(0.2); await press("start"); check("Start closes it", hud.win == null)
	await chord("a"); await frames(3); check("chat opens with letters", hud.chat.visible and Pad.typing()); await press("a"); await press("start"); await wait(0.2); check("sent", not hud.chat.visible and w.player.control and not Pad.typing()); await chord("y"); check("View and Y: everything on screen", hud.root.visible and hud.whole()); await chord("y"); check("again: interface away", not hud.root.visible); await chord("y")

## The chronicle and one page of it: B takes away the page first, then the window.
func leaves(hud) -> void:
	var f := w.feature("chronicles"); f._tell(3, ["And there was one more in the garden, and the same was hungry."], 1); f.put({key = "worm_slain", line = "And the serpent was slain.", day = 3, tex = Mats.tex("noise"), kept = 0}); check("Chronicles", await in_menu("Chronicles", "Journal")); await press("a"); await wait(0.3)
	check("opens, with the page to press on", hud.tab == "chronicles" and Pad.at is Button and Pad.at.get_child(0) is Leaf); await press("a"); await frames(3); check("A shows it large", is_instance_valid(hud.over) and Pad.root() == hud.over and hud.over.is_ancestor_of(Pad.at))
	f._fresh(); await frames(2); check("news wait below it", f._stale); await press("b"); await frames(4); check("B takes it away, the window stays", not is_instance_valid(hud.over) and hud.tab == "chronicles" and hud.win != null and Pad.root() == hud.win and not f._stale); await press("down"); check("Keep is below: %s" % words(Pad.at), words(Pad.at) == "Keep")
	var news := func(item: String) -> bool: return hud.toasts.find_children("*", "Label", true, false).any(func(l): return item in l.text)   # others may come and go
	var reads := func(item: String) -> bool: return hud.win.find_children("*", "Label", true, false).any(func(l): return l.is_visible_in_tree() and item in l.text)
	var dir := ProjectSettings.globalize_path("user://pages"); check("no place while nothing is kept", not reads.call(dir)); await press("a"); await wait(0.4); check("not written: said in the window, and only there: %s" % [[f.pages[0].kept, reads.call("could not be written"), news.call("could not be written")]], f.pages[0].kept == 0 and reads.call("could not be written") and not news.call("could not be written"))
	f.pages[0].kept = 1; f._kept(f.pages[0], true); await wait(0.3); check("written: the window names the place, and no news below it: %s" % [[reads.call(dir), reads.call("could not be written"), news.call(dir)]], reads.call(dir) and not reads.call("could not be written") and not news.call(dir)); check("the folder can be opened", await go("Open folder")); await press("b"); check("B closes the chronicle", hud.win == null)
	f.pages.clear(); f.days.clear()

## The wiki out of the journal: another page from the list, down through it with the stick, and out again.
func wiki(hud) -> void:
	WikiView.here = ["getting-started", "", ""]; await press("start"); await wait(0.2); check("Wiki", await in_menu("Wiki", "Journal")); await press("a"); await wait(0.4); var v: WikiView = w.feature("wiki").view; check("opens", hud.tab == "wiki" and Pad.at != null and v._name.text == "Getting started")
	check("a page in the list", await go("Controls")); await press("a"); await wait(0.6); check("is there: %s" % v._name.text, v._name.text == "Controls" and Pad.at != null); var y := v._page.scroll_vertical; axis("ry", 1.0); await wait(0.5); axis("ry", 0.0); await frames(2); check("the stick scrolls the page, not the list: %d, %d" % [y, v._page.scroll_vertical], v._page.scroll_vertical > y + 50 and words(Pad.at) == "Controls")
	axis("ry", -1.0); await wait(1.0); axis("ry", 0.0); await press("right")
	check("the highlight gets onto the page: %s" % words(Pad.at), v._page.is_ancestor_of(Pad.at)); await press("left"); check("and back to the list: %s" % words(Pad.at), v._list.is_ancestor_of(Pad.at)); await press("b"); check("B closes it", hud.win == null and w.player.control)

## The beasts: a name by the controller, the page, and the name put right there.
func herd(hud) -> void:
	var f := w.feature("beasts"); var b: Beasts = Net.sim.parts.beasts; b.asks.lamb = [w.my_id, 40.0]; hud.close(); await wait(0.2); f._open("lamb"); await frames(3); check("a name is written with the controller", f.open_ and Pad.typing()); await press("a"); await press("start"); await wait(0.3); check("too short: the field stays, and can be used", f.open_ and Pad.root() == f.plate and f.plate.is_ancestor_of(Pad.at)); await go(f.edit.text, "left"); await press("a"); check("the letters again", Pad.typing()); await press("a"); await press("start"); await wait(0.3)
	check("named: %s" % [b.given], b.given.has("lamb") and not f.open_ and w.player.control and Pad.root() == null); b.asks.hart = [w.my_id, 40.0]; f._open("hart"); await frames(3); await press("b"); await wait(0.3); check("B lets go of it", not f.open_ and w.player.control and not Pad.typing() and not b.asks.has("hart"))
	await press("start"); await wait(0.2); check("Beasts", await in_menu("Beasts", "Journal")); await press("a"); await wait(0.4); check("opens", hud.tab == "beasts" and Pad.at != null); check("reach the button", await go("Take the name away")); await press("a"); await wait(0.4); check("the name is gone", b.given.is_empty() and hud.tab == "beasts"); await press("b"); check("B closes the beasts", hud.win == null and w.player.control)

## The plans of the temple: a gift, the pack and the pilgrims by the highlight alone.
func plans(hud) -> void:
	var s := Net.sim; var temple_: Temple = s.parts.temple; var f := w.feature("temple"); var was: Vector3 = w.player.pos; var b := Stage.temple(s); if b == null: check("room for the temple", false); return
	temple_.stage = 1; temple_.given = ["feet"]; temple_._look(); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); f.hello(temple_.state()); var d := Temple.desk(b); w.player.pos = w.terrain.at(d + (d - b.center()).normalized() * 2.0); s.players[w.my_id].pos = w.player.pos; s.players[w.my_id].pack = {gear = 7}; w.my_stat()[Rows.Crew.PACK] = {gear = 7}
	hud.open("temple"); await wait(0.3); var on := func(what: String) -> bool: return is_instance_valid(Pad.at) and Pad.at.get_meta("what", "") == what
	check("the plans open on what one came for: %s" % words(Pad.at), Pad.at != null and words(Pad.at) == "Hand over your pack"); await press("a"); await wait(0.2); check("handed over", temple_.have.get("gear") == 7 and s.players[w.my_id].pack.is_empty())
	for i in 8: if not on.call("storehouse"): await press("right" if i < 2 else "up")
	check("the highlight gets to a gift", on.call("storehouse")); await press("a"); await wait(0.3); check("chosen, and the highlight stays there", temple_.next == "storehouse" and on.call("storehouse")); await press("b"); await wait(0.2); check("B closes the plans", hud.win == null); w.player.pos = was; await wait(0.2)

## What you look like, by the controller alone.
func mirror(hud) -> void:
	check("Your likeness", await in_menu("Your likeness", "Crew")); await press("a"); await wait(1.0); check("opens", hud.tab == "likeness" and w.player.view.glass != null and not w.player.view.inside()); var g: Likeness = w.player.view.glass
	axis("rx", 1.0); await wait(0.3); axis("rx", 0.0); check("the right stick turns: %.2f" % g.spin, absf(g.spin - 0.35) > 0.2); await press("rb"); await press("rb"); check("RB turns the page", g.tab == 2)
	var was := g.look.duplicate(); await go("Done"); for i in 3: await press("down")
	await press("right"); await press("a"); await wait(0.4); check("A picks another: %s" % [g.look != was], g.look != was); check("it is on, and the host knows", Net.sim.players[w.my_id].guise == g.look and World.mine() == g.look)
	g.undo(); check("and back", g.look == was); await wait(0.4); await press("b"); check("B closes", hud.win == null and w.player.view.glass == null and w.player.control)

func shows(item: String) -> bool: return Pad.root().find_children("*", "", true, false).any(func(c): return (c is Label or c is Button) and c.text == item and c.is_visible_in_tree())
## What a feature is to the client: it writes down what it is asked.
class Probe_ extends Feature:
	var told := []; var offer := {}; var mine := false; var takes := true; var said := {}; var steps := 0
	func on(m: String, d: Variant) -> bool:
		if m == "poked": told.append(["on", d])
		return m == "poked"
	func hello(d: Dictionary) -> void: told.append(["hello", d])
	func state(d: Dictionary) -> void: said = d
	func aim(_o: Vector3, _dir: Vector3) -> Dictionary: return offer.duplicate()
	func use(t: Dictionary) -> bool: told.append(["use", t.by]); return true
	func command(a: String) -> bool: told.append(["command", a]); return true
	func released(a: String) -> void: told.append(["released", a])
	func busy() -> bool: return mine
	func press() -> bool: told.append(["press"]); return takes
	func release() -> void: told.append(["release"])
	func guard(down: bool) -> bool: told.append(["guard", down]); return takes
	func step(_dt: float) -> void: steps += 1
	func page() -> Array: return ["probe", "Probe"]
	func draw_page(c: Control) -> void: w.hud.header(c, "Probe"); c.add_child(UI.button("Poke", func(): told.append(["poke"])))
	func page_size() -> Vector2: return Vector2(500, 300)
	func heard() -> Array: var l := told; told = []; return l
class Rules_ extends Part:
	var n := 0
	func state() -> Dictionary: return {n = n} if n else {}
func features() -> void:
	var rows := Pad.EXTRA; Pad.EXTRA = {}; var p := w.player; var s := Net.sim; var hud = w.hud; p.weapon = 0; p.pos = w.terrain.at(Vector2(40, 90)); p.yaw = PI; var r := Rules_.new(); s.add_part("probe", r); var f := Probe_.new(); w.add_feature("probe", f); await wait(0.6); check("a feature is there and steps", w.feature("probe") == f and f.steps > 10 and f.said == {} and w.feature("none") == null)
	r.n = 3; await wait(0.7); check("hears its part", f.said == {n = 3}); r.n = 0; await wait(0.7); check("and when that falls silent", f.said == {}); s.emit.call("poked", 5); s.emit.call("obj", w.obj); check("gets a message World does not know: %s" % [f.told], f.heard() == [["on", 5]])
	f.offer = {use = "poke", text = "Poke"}; await frames(3); check("its prompt", hud.prompt.visible and hud.prompt_l.text == "Poke"); await press("x"); check("X uses it, and it hears the letting go: %s" % [f.told], f.heard() == [["use", "probe"], ["released", "use"]]); p.builder.removing = true; await frames(2); check("not while dismantling", not p.target.has("by")); p.builder.removing = false; f.offer = {}; await frames(2); check("and it goes", not p.target.has("by"))
	await chord("x"); check("a free button under View is not taken", f.heard() == [] and hud.win != null); await press("b"); for k in [KEY_4, KEY_U, KEY_Y]: key(k, true); key(k, false)
	await frames(3); check("nor are keys without a feature", f.heard() == [] and hud.win == null)
	Pad.EXTRA = {hum = [KEY_U, "x", false, "Hum"], roll_up = [KEY_O, "l3", true, "Roll up"], bone = [KEY_4, "swap", false, "Bone"]}; check("a row names its key", Pad.say("{hum}, {roll_up}, {bone}") == "U, O, 4")
	await chord("x"); check("View and X hums: %s" % [f.told], f.heard() == [["command", "hum"], ["released", "hum"]]); check("no map after it", hud.win == null); check("and its button: %s" % Pad.say("{hum}, {roll_up}, {bone}"), Pad.say("{hum}, {roll_up}, {bone}") == "View + X, View + LS, Y"); await chord("l3"); check("View and L3", f.heard()[0] == ["command", "roll_up"])
	ev("back", true); await frames(2); ev("x", true); await frames(4); check("held", f.heard() == [["command", "hum"]] and p.held("hum")); ev("x", false); ev("back", false); await frames(3); check("then falls silent", f.heard() == [["released", "hum"]])
	ev("back", true); axis("rt", 1.0); await frames(8); check("View and RT talks, digs nothing", Pad.held("talk") and Pad.trigger("rt") == 0.0 and not p.lmb); axis("rt", 0.0); await frames(3); ev("back", false); await frames(3); var z: bool = Settings.v.tongue; await chord("b"); check("B under View and K are the tongue of angels", Settings.v.tongue != z); key(KEY_K, true); key(KEY_K, false); await frames(3); check("both the same: %s" % [f.told], Settings.v.tongue == z and f.heard() == [])
	f.mine = true; ev("rt", true); await frames(4); check("busy hands: no digging", not p.lmb); ev("rt", false); ev("lt", true); await frames(4); check("nor guarding", not p.rmb); ev("lt", false); await frames(2); check("all of it reaches the feature: %s" % [f.told], f.heard() == [["press"], ["release"], ["guard", true], ["guard", false]])
	ev("rt", true); f.mine = false; await frames(2); ev("rt", false); check("who took the press hears the end", f.heard() == [["press"], ["release"]]); f.mine = true; ev("rt", true); hud.open("map"); await frames(3); check("a window lets go: %s" % [f.told], f.heard() == [["press"], ["release"]]); ev("rt", false); await press("b")
	f.takes = false; ev("rt", true); ev("lt", true); await frames(3); check("what it leaves is yours", p.lmb and p.rmb); ev("rt", false); ev("lt", false); await frames(3); check("and nothing more is said: %s" % [f.told], f.heard() == [["press"], ["guard", true]] and not p.lmb and not p.rmb); f.takes = true; f.mine = false
	key(KEY_U, true); await frames(4); check("U is held: %s" % [f.told], f.heard() == [["command", "hum"]]); key(KEY_M, true); key(KEY_M, false); await frames(4); check("a window ends it", hud.win != null and f.heard() == [["released", "hum"]]); key(KEY_U, false); key(KEY_ESCAPE, true); key(KEY_ESCAPE, false); await frames(3)
	for q in [[KEY_4, "bone"], [KEY_O, "roll_up"]]: key(q[0], true); key(q[0], false); await frames(3); check("key for %s" % q[1], f.heard()[0] == ["command", q[1]])
	hud.open("map"); await frames(3); for k in [KEY_U, KEY_O]: key(k, true); key(k, false)
	await frames(3); check("over a window only what opens one: %s" % [f.told], f.heard() == [["command", "roll_up"]]); hud.close(); await frames(3); Pad.EXTRA = rows
	await chord("l3"); check("View and L3: tablets", hud.win != null and hud.tab == "tablets" and f.heard() == []); await press("b"); key(KEY_O, true); key(KEY_O, false); await frames(3); check("key for tablets", hud.win != null and hud.tab == "tablets"); key(KEY_O, true); key(KEY_O, false); await frames(3); check("and it closes them", hud.win == null)
	# the dye: View and X, held as long as you look for a colour. View may go first
	var dye := w.feature("dye"); var robe := func() -> Color: return Look.robe_of(World.mine())
	await chord("x"); var plain: Color = robe.call(); check("its button: %s" % Pad.say("{dye}"), Pad.say("{dye}") == "View + X")
	ev("back", true); await frames(2); ev("x", true); await wait(0.1); ev("back", false); await wait(0.3); check("the dye is held without View", dye.held and dye.known and dye.colour != plain); var c: Color = dye.colour; ev("x", false); await frames(3); check("let go, it is worn", not dye.held and robe.call() == c and hud.win == null)
	Settings.profile.look = Look.to_text(Look.undyed(World.mine())); ev("back", true); await frames(2); ev("x", true); await wait(0.3); ev("back", false); await frames(2); hud.open("map"); await frames(3); check("a window ends the dye", not dye.held); ev("x", false); await frames(3); check("and nothing is dyed", robe.call() == plain); hud.close(); await frames(3)
	# a controller that is gone, or a hand that goes to the mouse, empties the held buttons. That is no letting go
	var start := func() -> void: ev("back", true); await frames(2); ev("x", true); await wait(0.4)
	await start.call(); check("held again", dye.held and dye.known and Pad.on); await wait(0.3); var e := InputEventMouseMotion.new(); e.relative = Vector2(40, 0); Input.parse_input_event(e); await frames(4); check("a push of the mouse ends the dye", not Pad.on and not dye.held); check("and takes nothing", robe.call() == plain); ev("x", false); ev("back", false); await frames(3); await press("r3"); await press("r3")
	await start.call(); check("and again", dye.held and dye.known and Pad.on); Input.joy_connection_changed.emit(Pad.dev, false); await frames(4); check("unplugged: the dye ends", not Pad.on and not dye.held); ev("x", false); ev("back", false); await frames(3); key(KEY_ESCAPE, true); key(KEY_ESCAPE, false); await wait(0.3); check("and takes nothing, nor once the menu is shut", robe.call() == plain and hud.win == null)
	await press("r3"); await press("r3")
	f.mine = true; mouse(true, MOUSE_BUTTON_RIGHT); mouse(false, MOUSE_BUTTON_RIGHT); check("right mouse", f.heard() == [["guard", true], ["guard", false]]); f.mine = false
	await press("start"); await press("start"); await press("start"); await wait(0.2); check("its window is in the menu", await in_menu("Probe", "Journal")); await press("a"); await wait(0.2); check("and opens", hud.tab == "probe" and hud.win.custom_minimum_size == Vector2(500, 300)); check("reach its button", await go("Poke")); await press("a"); check("which works", f.heard() == [["poke"]]); await press("b"); check("B closes it", hud.win == null)
	# pranks: the host's rule, my own word and the other's. Without a feature that needs them nothing is to be seen of them
	var rules := Data.RULES; Data.RULES = {}; await press("start"); await wait(0.2); await in_menu("Crew"); await press("a"); await wait(0.2); check("no rules, no window", shows("Your likeness") and not shows("World rules")); await press("start"); hud.pages.settings.tab = 3; hud.open("settings"); await frames(3); check("nor an option", shows("Camera shake") and not shows("Pranks")); Data.RULES = {pranks = "Pranks"}; hud.redo_settings(); await frames(3); check("with a rule there is one", shows("Pranks")); hud.pages.settings.tab = 0; hud.close(); await wait(0.2)
	s.join(2, "Bo"); await wait(0.7); check("Bo may be pranked, a stranger and I may not", w.may_prank(2) and not w.may_prank(9) and not w.may_prank(1)); check("I decide here", w.chief())
	await press("start"); await wait(0.2); check("World rules", await in_menu("World rules", "Crew")); await press("a"); await wait(0.2); await press("a"); await wait(0.2); check("A forbids pranks", hud.tab == "rules" and not s.rules.pranks and not w.may_prank(2)); await press("b"); check("B goes back to the crew", hud.tab == "crew"); await in_menu("World rules"); await press("a"); await wait(0.2); check("the switch remembers", Pad.at is UI.Switch and not Pad.at.on); await press("a"); await press("start"); await wait(0.6); check("allowed again", w.may_prank(2))
	Settings.put("pranked", false); check("I am out at once", not w.may_prank(2) and not s.players[1].fair); await wait(0.7); check("and stay out", not w.my_stat()[Rows.Crew.FAIR]); Settings.put("pranked", true); await wait(0.7); check("in again", w.may_prank(2)); s.request(2, "fair", [false]); await wait(0.7); check("Bo is out", not w.may_prank(2)); s.leave(2); s.parts.erase("probe"); w.features.erase("probe"); f.queue_free(); Data.RULES = rules; await wait(0.3)

## The crew is asked something: digits, pointer and buttons answer, and never in the way of a fight.
func voting() -> void:
	var p := w.player; var s := Net.sim; var hud = w.hud; var f = w.feature("votes"); var over := []; var done := func(r: int, _v: Vote) -> void: over.append(r)
	var ask := func(k: String, who: Array) -> void: s.parts.votes.ask(k, "Who shall it be?", ["Bo", "Cy", "Nobody"], who, 30.0, done, 2)
	var said := func(): return s.parts.votes.now().said.get(1, -1)
	var rows := func() -> Array: return range(9).filter(func(i): return f._rows[i].b.is_visible_in_tree())
	var at := func(control: Control, click: bool) -> void:
		var q := control.get_global_rect().get_center(); var m := InputEventMouseMotion.new(); m.position = q; m.global_position = q; get_viewport().push_input(m, true); await frames(4); if not click: return
		q = control.get_global_rect().get_center(); for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = q; e.global_position = q; get_viewport().push_input(e, true)
		await frames(4)
	if is_instance_valid(Loading.now): Loading.now.visible = false   # without a screen nobody takes the cover away, and it is in the way of the pointer
	var tongue: bool = Settings.v.tongue; s.join(2, "Bo"); await chord("b"); check("nothing to vote on: View and B are the tongue of angels", Pad.root() == null and not f.panel.visible and Settings.v.tongue != tongue); Settings.put("tongue", tongue); p.weapon = 0
	ask.call("one", [1, 2]); await wait(1.0); check("a question", f.open_ and f.panel.visible and rows.call() == [0, 1, 2] and f._title.text == "Who shall it be?")
	key(KEY_1, true); key(KEY_1, false); await frames(3); check("a digit answers it, and no sword is drawn", said.call() == 0 and p.weapon == 0 and f.picked == 0); check("only the answer remains", rows.call() == [0] and not f._rows[0].k.visible)
	key(KEY_1, true); key(KEY_1, false); await frames(2); check("then it is a sword again", p.weapon == 1); key(KEY_2, true); key(KEY_2, false); await frames(2); check("and a tool, and the answer stays", p.weapon == 2 and said.call() == 0); p.weapon = 0
	hud.open("map"); await frames(3); await at.call(f.panel, false); check("the free pointer opens it again: %s" % [rows.call()], rows.call() == [0, 1, 2]); await at.call(f._rows[1].b, true); check("and a click changes it", said.call() == 1); await at.call(hud.win, false); check("folded again", rows.call() == [1]); hud.close(); await frames(3)
	ev("back", true); await wait(0.4); var line: String = hud.hint.text; check("the line with View held names it: %s" % line, "{vote} vote" in line and not "angels" in line); ev("b", true); await frames(3); ev("b", false); ev("back", false); await frames(3); await press("b")
	await chord("b"); check("View and B: the controller is in the plate", Settings.v.tongue == tongue and Pad.root() == f.panel and Pad.at == f._rows[0].b and not p.control and rows.call() == [0, 1, 2]); await press("down"); await press("down"); await press("a"); check("A chooses and lets go", said.call() == 2 and Pad.root() == null and p.control)
	await chord("b"); await press("b"); check("B only goes back", said.call() == 2 and Pad.root() == null and p.control and rows.call() == [2]); await chord("b"); key(KEY_F9, true); key(KEY_F9, false); await frames(3); check("and so does the keyboard", Pad.root() == null and p.control)
	await chord("b"); await press("start"); check("Menu opens the menu from there", hud.tab == "pause" and Pad.root() == hud.win); await press("b"); check("and leaves both", Pad.root() == null and p.control and hud.win == null)
	await chord("b"); s.request(2, "vote", ["one", 2]); await wait(0.4); check("all have spoken: %s %s" % [over, f._rows[2].n.text], over == [2] and not f.open_ and f.panel.visible and f._rows[2].n.text == "%s, Bo" % s.players[1].name); check("hands are free again", Pad.root() == null and p.control); await wait(6.2); check("the outcome goes", not f.panel.visible)
	hud._chat(true); ask.call("two", [1, 2]); await wait(1.0); key(KEY_2, true); key(KEY_2, false); await frames(2); check("not while you write", said.call() == -1); hud._chat(false); key(KEY_4, true); key(KEY_4, false); await frames(2); check("nor a digit there is no answer for", said.call() == -1)
	s.parts.votes.drop("two"); await frames(3); check("taken back: gone at once", not f.panel.visible and not f.open_); ask.call("three", [2]); await wait(1.0); p.weapon = 0; key(KEY_1, true); key(KEY_1, false); await chord("b"); check("who is not asked only looks on", f.panel.visible and not f.may and not f._rows[0].k.visible and p.weapon == 1 and Pad.root() == null); s.parts.votes.drop("three"); await frames(2)
	ask.call("four", [1, 2]); await wait(1.0); hud.command("bare"); hud.command("bare"); p.weapon = 0; key(KEY_1, true); key(KEY_1, false); await frames(2); await chord("b"); check("nobody votes on what is hidden", said.call() == -1 and p.weapon == 1 and Pad.root() == null); hud.command("bare"); await frames(2)
	f.panel.custom_minimum_size.y = 3000.0; await frames(4); check("a tall one sends the goal away", hud.crowded and hud.obj_card.modulate.a == 0.0); s.parts.votes.drop("four"); await frames(3); check("and taken back it returns", not hud.crowded and hud.obj_card.modulate.a == 1.0); f.panel.custom_minimum_size.y = 0.0
	ask.call("five", [1, 2]); ask.call("six", [1, 2]); s.request(1, "vote", ["five", 0]); s.request(2, "vote", ["five", 0]); await wait(1.0); check("another waits, and the outcome can be read", not f.open_ and f.panel.visible and f._rows[0].n.text.contains("Bo")); await wait(4.5); check("for as long as any other", not f.open_ and f._rows[0].n.text.contains("Bo")); await wait(1.2); check("then it is asked", f.open_ and f.key == "six" and f._rows[0].n.text == "")
	s.parts.votes.drop("six"); await wait(0.2)
	# under something else
	ask.call("seven", [1, 2]); await wait(1.0); var c := w.feature("chronicles"); c.put({key = "ate", line = "And they ate.", day = 1, tex = Mats.tex("noise"), kept = 0}); hud.open("chronicles"); await wait(0.3); c._large(c.pages[0]); await frames(3); p.weapon = 0; key(KEY_1, true); key(KEY_1, false); await frames(3); check("a digit does not go through a large page", said.call() == -1 and f.picked == -1)
	await chord("b"); check("nor the controller", f.open_ and hud.aside == null and Pad.root() == hud.over); Settings.put("tongue", tongue); hud.lift(); await frames(3); key(KEY_1, true); key(KEY_1, false); await frames(3); check("beside a window it can be seen, and counts", said.call() == 0); hud.close(); c.pages.clear(); await frames(2)
	s.parts.votes.of("seven").void_option(0); await wait(0.3); check("the one I chose is gone: I may choose again: %s" % [rows.call()], f.picked == -1 and rows.call() == [1, 2]); p.weapon = 0; key(KEY_1, true); key(KEY_1, false); await frames(2); check("its digit is a sword", p.weapon == 1 and f.picked == -1); await chord("b"); check("the controller begins with the next", Pad.at == f._rows[1].b); s.parts.votes.of("seven").leave(1); await wait(0.3); check("no longer asked: I only look on", not f.may and Pad.root() == null and p.control and f._rows[1].b.mouse_filter == Control.MOUSE_FILTER_IGNORE); s.parts.votes.drop("seven"); await frames(2)
	s.leave(2); p.weapon = 0; Settings.put("tongue", tongue); await wait(0.3)
## A friend on your shoulder and you on theirs. Bo has no machine, so this one says for him where he is.
func carrying() -> void:
	var p := w.player; var s := Net.sim; s.rules.pranks = true; p.weapon = 0; p.pos = w.terrain.at(Vector2(0, 60)); p.yaw = PI; p.pitch = -0.1; p.vel = Vector3.ZERO; var bo := s.join(2, "Bo"); bo.fair = true; var alive := func() -> void: bo.stamp = t + 1.0
	get_tree().process_frame.connect(alive); bo.pos = w.terrain.at(Vector2(0, 61.4)); await wait(1.0); check("X offers to carry: %s" % p.target.get("text", ""), p.target.get("use", "") == "lift" and w.hud.prompt_b.visible); await press("x"); check("Bo is up", bo.on == -w.my_id and p.manner == Figures.CARRY); await wait(0.4); check("hint: %s" % w.hud.hint.text, w.hud.hint.text == "{hit} throw" and Pad.say(p.target.get("text", "")) == "Set down")
	axis("ly", -1.0); await wait(1.0); check("a slow walk: %.1f m/s" % p.ground_speed, p.ground_speed > 1.5 and p.ground_speed < 3.4); axis("ly", 0.0); await wait(0.3); await press("x"); check("X sets down", bo.on == 0 and bo.pos.distance_to(p.pos) < 1.6 and not p.bound); await wait(6.4)
	bo.pos = w.terrain.at(p.p2() + Vector2(0, 1.4)); await wait(0.6); await press("x"); await wait(0.3); check("up again", bo.on == -w.my_id); var from := bo.pos; ev("rt", true); await frames(3); check("RT throws", bo.on == 0 and w.ents.over.has(2) and not p.lmb); ev("rt", false); await wait(4.0); check("and it is over", not w.ents.over.has(2) and p.hands() and from.is_finite())
	bo.pos = w.terrain.at(p.p2() + Vector2(1.2, 0)); await wait(0.3); s.request(2, "lift", [1]); await wait(0.4); check("on Bo's shoulder", p.on == -2 and w.hud.prompt_s.visible and Pad.say(p.target.text) == "A break free from Bo" and w.hud.prompt_g.visible); await times("a", 5); check("five times is not enough", p.on == -2); await press("a"); check("A six times frees", p.on == 0 and s.players[w.my_id].on == 0); await wait(0.8); check("on the feet again", p.grounded and p.hands())
	get_tree().process_frame.disconnect(alive); s.leave(2); await wait(0.4)
## The forbidden fruit: X held. Let go, or the controller gone, and nobody has eaten.
func eating() -> void:
	var p := w.player; var s := Net.sim; var f = w.feature("fruit"); var tree: Fruit = s.parts.fruit; if not tree.at.is_finite(): tree.plant()
	tree.eaten.clear(); tree.curses.clear(); tree.hang = ["dominion", "enmity", 40]; s.mods_changed(); await until(func(): return f._fruit.visible, 3.0); var hang: Vector3 = f._fruit.transform * f.HEART; var away := (Vector2(hang.x, hang.z) - tree.at).normalized()
	p.weapon = 0; p.view.first_person = true; p.pos = w.terrain.at(Vector2(hang.x, hang.z) + away * 2.0); p.vel = Vector3.ZERO; await wait(0.6); await look(hang); await wait(0.3); check("X offers to eat: %s" % p.target.get("text", ""), p.target.get("use", "") == "bite" and f._plate.visible and w.hud.prompt_b.visible)
	ev("x", true); await wait(0.9); check("the ring fills: %.2f" % f.hold, f._ring.visible and f.hold > 0.5); ev("x", false); await wait(1.0); check("let go: nothing is eaten", f.hold == 0.0 and not f._ring.visible and tree.eaten.is_empty())
	var dev: int = device; ev("x", true); await wait(0.7); check("again", f.hold > 0.4); Input.joy_connection_changed.emit(dev, false); await frames(4); check("the controller is gone: the menu, and no bite", w.hud.tab == "pause" and not f._on); await wait(1.5); await press("down"); await press("b"); await wait(1.5); check("nor when it is back", tree.eaten.is_empty() and f.hold == 0.0 and w.hud.win == null)
	await look(hang); await wait(0.3); ev("x", true); await until(func(): return not tree.eaten.is_empty(), 3.0); ev("x", false); check("held to the end: %s" % [tree.eaten], tree.eaten == {dominion = 1} and not f._fruit.visible); await wait(0.3); tree.curses.clear(); tree.eaten.clear(); s.mods_changed(); await wait(12.0)
## Tablets by the controller alone: carve a smelter with its stream, lay it, take it back, carry the stone, break it, carve it again.
func tablets() -> void:
	var p := w.player; var s := Net.sim; var hud = w.hud; var f = w.feature("tablets"); p.weapon = 0; p.pitch = -0.3; s.techs.steel = true; for k in Data.ITEMS: s.storage[k] = 9000
	var set_ := [["smelter", 1, 1, 0], ["belt1", 0, 1, 0], ["belt1", 3, 1, 0], ["belt1", 4, 1, 0]]; var at := Vector2i(9999, 0); var fits := func(q: Vector2i) -> bool: return set_.all(func(r): return s.fac.can_place(r[0], q + Vector2i(r[1], r[2]), r[3]) == "")
	for i in 900: var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 1.3); if fits.call(q) and fits.call(q + Vector2i(0, 5)): at = q; break
	check("place for two", at.x != 9999); for r in set_:
		var built := s.fac.add(r[0], at + Vector2i(r[1], r[2]), r[3]); if built.type == "smelter": s.fac.set_recipe(built, "plate")
		w.placed([built.id, built.type, built.pos, built.rot, built.hp, built.recipe, ""], false)
	var c := func(x: float, y: float) -> Vector2: return (Vector2(at) + Vector2(x, y)) * 2.0
	p.pos = w.terrain.at(c.call(2.5, 7.5)); p.vel = Vector3.ZERO; await wait(0.5); await chord("l3"); check("no tablet yet", hud.tab == "tablets" and f.heads.is_empty()); check("reach Carve new", await go("Carve new", "right")); await press("a"); await frames(3)
	check("carving from above", hud.win == null and f.mode == 1 and p.overview and p.gamepad.pad_mode() == "place" and hud.hint.text.contains("carve")); await wait(0.3); await aim(c.call(-0.5, 0.5)); ev("rt", true); await frames(3); await aim(c.call(5.5, 3.5)); await frames(3); check("%d pieces in a frame of %s" % [f._n, f._frame.rect.size], f._n == 4 and f._frame.rect.size.x >= 6); ev("rt", false); await wait(0.3)
	check("letting go asks for a name", hud.tab == "tablets" and f.mode == 0 and not p.overview and Pad.at is LineEdit); await press("a"); await press("a"); await press("start"); await wait(0.1); check("reach Carve", await go("Carve", "right")); await press("a"); await wait(0.5)
	check("it is carved: %s" % [f.heads], f.heads.size() == 1 and f.heads[0][5] == 4 and f.heads[0][1] in ["1", "q"] and f._soon.is_empty()); check("reach Lay from %s" % words(Pad.at), await _find_("Lay")); await press("a"); await wait(0.2); check("it hangs", f.mode == 2 and hud.win == null and hud.hint.text.contains("lay"))
	await aim(c.call(2.5, 6.5)); await wait(0.3); var free: int = f._states.count(Pattern.FREE); await press("x"); check("X turns it", f.turns == 1); await press("y"); check("Y back", f.turns == 0); await press("lt"); check("LT mirrors it: %d" % f.turns, f.turns & 4 != 0 and f.mode == 2 and f._g == f._sides[1] and f._g.visible); await press("lt"); check("and back", f.turns == 0); await wait(0.3); var n: int = w.fac.all.size(); var iron: int = s.storage.plate
	check("all of it is free: %d, %s" % [free, f._cost], free == 4 and f._red == 0 and f._card.visible); await press("rt"); check("asked for: light stays", f.asked.size() == 1 or w.fac.all.size() == n + 4); await wait(0.5); check("it stands and is paid", w.fac.all.size() == n + 4 and s.fac.all.size() == w.fac.all.size() and s.storage.plate < iron and f.asked.is_empty() and f.back_left > 15.0)
	check("with its recipe", w.fac.machines.filter(func(built): return built.type == "smelter" and built.recipe == "plate" and Rect2i(f.at, Vector2i(7, 4)).has_point(built.pos)).size() == 1); await press("rt"); await wait(0.3); check("not twice in the same place", w.fac.all.size() == n + 4); iron = s.storage.plate; s.storage.plate = 0; await aim(c.call(2.5, 14.5)); await wait(0.7); n = w.fac.all.size(); await press("rt"); await wait(0.3); check("what cannot be paid is not laid: %s" % [f._cost], w.fac.all.size() == n and s.storage.plate == 0 and f.asked.is_empty() and f._lines.plate[2].visible); s.storage.plate = iron
	await press("b"); check("B is done", f.mode == 0 and p.gamepad.pad_mode() == "foot")
	await chord("l3"); await wait(0.2); check("reach Take back: %s" % words(Pad.at), await _find_("Take back")); await press("a"); await wait(0.6); check("taken back", w.fac.all.size() == n - 4 and s.fac.all.size() == n - 4 and s.storage.plate > iron)
	check("reach Take it up", await _find_("Take it up")); await press("a"); await wait(0.4); check("stone in hand", f.up == f.heads[0][0] and p.tools.tool() == 7 and hud.win == null and p.gamepad.pad_mode() == "foot" and hud.hint.text.contains("put down") and f.heads[0][7] == w.my_id); await press("rt"); check("RT hangs it", f.mode == 2); await press("b"); check("B leaves the stone", f.mode == 0 and f.up != 0)
	await press("lt"); await wait(0.6); check("LT puts it down", f.up == 0 and p.tools.tool() == 0 and f.heads[0][7] == 0 and s.parts.tablets.up.is_empty()); f._take_up(f.heads[0][0]); await wait(0.6); check("up again", f.up != 0); p.weapon = 1; await wait(0.6); check("a blade drawn puts it down", f.up == 0 and s.parts.tablets.up.is_empty()); p.weapon = 0; f._take_up(f.heads[0][0]); await wait(0.3)
	p.pos.y += 9.0; p.grounded = false; await until(func(): return p.grounded, 4.0); await frames(2); check("a hard landing breaks it at once", f.up == 0 and not f.heads[0][6]); p.dead = false; await wait(0.6); check("for the host, too", not s.parts.tablets.list[0].whole); for q: Sim.P in s.players.values(): q.hp = 100.0; q.dead = 0.0
	f._kneel(f.heads[0][0]); await wait(1.0); check("on the knees", p.anim & 31 == Figures.KNEEL); await press("a"); await wait(0.5); check("jumping ends it", f._knees.is_empty()); await until(func(): return p.grounded, 3.0); f._kneel(f.heads[0][0]); await wait(5.6); check("whole again and in hand", f.up != 0 and f.heads[0][6] and s.parts.tablets.list[0].whole)
	p.vehicle = 0; await press("lt"); await wait(0.4); var text := Pattern.to_text(f.bodies[f.heads[0][0]]); check("its text reads the same", Pattern.from_text(text)[0].rows.size() == 4); await chord("l3"); await wait(0.2); var b := UI.button("Erase", func(): pass); f._erase(f.heads[0][0], b); check("Erase asks first", f.heads.size() == 1 and b.text == "Erase?"); f._erase(f.heads[0][0], b); await wait(0.5); check("then it is gone", f.heads.is_empty() and s.parts.tablets.list.is_empty()); await press("b"); await wait(0.2)
	# a closed hall with something in every tile: how long the frames take that ask about it
	var hall := Stage.hall(17); var part = s.parts.tablets; s.parts.erase("tablets")   # these tablets are made up here, and the host would refuse them. So it is as if its answer were still on its way
	f.heads = [[99, "Hall", "", 18, 18, hall.size(), true, 0, true]]; f.bodies = {99: {name = "Hall", size = Vector2i(18, 18), rows = hall}}; p.pos = w.terrain.at(Vector2(0, 60)); var knew := s.techs.duplicate(); for k in Data.TECHS: s.techs[k] = true
	for k in Data.ITEMS: s.storage[k] = 90000
	await wait(0.7); var us := func(g: Callable) -> float: var u := Time.get_ticks_usec(); g.call(); return (Time.get_ticks_usec() - u) / 1000.0
	var first: float = us.call(f.hang.bind(99)); f.set_process(false); var most := 0.0; await aim(Vector2(0, 40)); for i in 60: p.yaw += 0.002; most = maxf(most, us.call(f._follow.bind(0.016))); await get_tree().process_frame
	await aim(Vector2(6, 40)); f._asked_of = []; f._follow(0.016); var lay: float = us.call(f.press); check("pressed while it moved: not all is asked yet", f.asked.is_empty() and f._wants); var there: Vector2i = f.at; var n_ := 0
	while f.asked.is_empty() and n_ < 60: p.yaw += 0.01; lay = maxf(lay, us.call(f._follow.bind(0.016))); n_ += 1; await get_tree().process_frame
	check("laid where it hung when I pressed", f.asked.size() == 1 and f.asked[0].g.transform == f._stand(there, 0) and not f._wants)
	note("a hall of %d hangs: %.1f ms to begin, then at most %.1f ms a frame. Laid after %d more, at most %.1f ms, %d of them free" % [hall.size(), first, most, n_, lay, f._states.count(Pattern.FREE)]); for a in f.asked.duplicate(): f._let_go(a)
	await tablets_at_rest(); s.parts.tablets = part; await tablets_page(); await tablets_again(); await tablets_told()
	f.unhang(); f.heads = []; f.bodies = {}; s.techs = knew; await wait(0.7)
## How many of the pieces with one of these answers do not show in this light.
func dark_(f: Feature, g: Node3D, states: Array) -> int:
	var n := 0; var rows: Array = f._way(f.turns).rows
	for i in rows.size():
		if not f._states[i] in states: continue
		var l = g.leaves[rows[i][0]][0]; var k: int = g.slot[rows[i][6]] * 16; if l.buf[k + 7] < -9e4 or absf(l.buf[k]) + absf(l.buf[k + 1]) + absf(l.buf[k + 2]) < 1e-6: n += 1
	return n
## What hangs still shows all of itself, and nothing is left of what hung before it.
func tablets_at_rest() -> void:
	var s := Net.sim; var f = w.feature("tablets"); var small := []; for x in 6: small.append(["belt1", x, 0, 0, "", ""])
	@warning_ignore("integer_division")
	var strange: String = Data.BUILDINGS.keys().filter(func(k): return not Data.knows(Data.BUILDINGS[k], {}) and Data.BUILDINGS[k].size <= 3)[0]; var many := []; for i in 100: many.append([strange, i % 10 * 3, i / 10 * 3, 0, "", ""])
	f.unhang(); f.heads = []; f.bodies = {}
	for q in [[95, 30, many], [97, 8, Stage.hall(8)], [98, 17, Stage.hall(17)], [96, 6, small]]: f.heads.append([q[0], "Hall", "", q[1] + 1, q[1] + 1, q[2].size(), true, 0, true]); f.bodies[q[0]] = {name = "Hall", size = Vector2i(q[1] + 1, q[1] + 1), rows = q[2]}
	for id in [97, 98]:
		for at in [Vector2(0, 40), Vector2(9, 41), Vector2(-7, 38)]:
			f.unhang(); await aim(at); f.hang(id); await wait(0.6); var n: int = f._way(0).rows.size(); await until(func(): return f._i == n, 10.0); check("all %d are asked at %s" % [n, at], f._i == n); var no := dark_(f, f._g, [Pattern.FREE, Pattern.TAKEN, Pattern.UNKNOWN]); check("a hall of %d at rest shows all of itself: %d hidden" % [n, no], no == 0)
		f.press(); check("one light is left", f.asked.size() == 1); if f.asked: var no := dark_(f, f.asked[0].g, [Pattern.FREE]); check("and shows all of it, too: %d hidden" % no, no == 0)
		for a in f.asked.duplicate(): f._let_go(a)
	var knew: Dictionary = s.techs.duplicate(); s.techs.clear(); await wait(0.7); f.hang(95); await wait(0.6); check("a hundred nobody knows, all red: %d" % f._red, f._red == 100)
	f.unhang(); s.techs.merge(knew); await wait(0.7); f.hang(96); await wait(0.3); check("six free streams, none is red: %d" % f._red, f._red == 0 and f._states.count(Pattern.FREE) == 6 and f._states.size() == 6)
	# friends build all the time: what you press on is asked to its end all the same, and what hangs keeps up
	f.unhang(); await aim(Vector2(1, 41)); f.hang(98); await frames(2); f.press();   # the middle of a tile: on the edge of one the breath moves what hangs to and fro, and each time it is asked anew
	var i_ := 0; var last: int = f._i; var again := 0   # counted in new beginnings, not in frames: how much is asked in one frame depends on how busy the machine is
	while f.asked.is_empty() and again == 0 and i_ < 1000: w.builds.changes += 1; i_ += 1; await get_tree().process_frame; again += int(f._i < last); last = f._i
	check("in a restless base it is laid without beginning anew: %d, after %d frames" % [again, i_], f.asked.size() == 1 and again == 0); for a in f.asked.duplicate(): f._let_go(a)
	# a friend builds where one of its floors would lie. Not all worlds that come here know shelves, once all of it is asked and nothing else changes
	var done := func() -> bool: return f._i == f._g.rows.size() and not f._late
	@warning_ignore("integer_division")
	await until(done, 5.0); var floors := range(f._g.rows.size()).filter(func(i): return f._way(f.turns).rows[i][0] == "floor" and f._states[i] == Pattern.FREE); check("all is asked again, %d floors are free" % floors.size(), done.call() and floors.size() > 5); var one: int = floors[floors.size() / 2] if floors else 0; var row: Array = f._way(f.turns).rows[one]
	var there: Vector2i = f.at; var b: Factory.B = s.fac.add("belt1", there + Vector2i(row[1], row[2]), 0); w.on_message("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""]); await until(func(): return f._states[one] != Pattern.FREE, 3.0)
	check("a change is noticed: %d at %s, then %s" % [f._states[one], there, f.at], f.at == there and f._states[one] == Pattern.TAKEN); s.fac.remove(b); w.gone(b.id, false); await until(func(): return f._states[one] == Pattern.FREE, 3.0); check("and so is that it is gone", f._states[one] == Pattern.FREE); f.unhang()
## Where a player reads of the key.
func tablets_told() -> void:
	var p := w.player; var hud = w.hud; var f = w.feature("tablets"); f.unhang(); p.weapon = 0; var had: Array = w.obj; var guide: bool = Settings.v.guide; Settings.v.guide = true; await press("b")
	ev("back", true); await wait(0.4); check("with View held: %s" % hud.hint.text, hud.hint.text.contains("{tablets} tablets")); ev("back", false); await frames(3); if hud.win: await press("b")
	key(KEY_CTRL, true); key(KEY_CTRL, false); await frames(3)
	for q in [["belt", false], ["feed_hub", true]]: w.obj = [Data.step(q[0]), 0]; await wait(0.4); check("at %s: %s" % [q[0], hud.hint.text], hud.hint.text.contains("{tablets} tablets") == q[1])
	w.obj = had; Settings.v.guide = guide; f.back_left = 5.0; f.mode = f.HANG; f._what = 0; f.bodies[0] = {name = "x"}; check("to be taken back: %s" % f.hint(), f.hint().contains("{tablets} take back")); f.back_left = 0.0; check("and no longer: %s" % f.hint(), not f.hint().contains("take back")); f.mode = f.NONE; f.bodies.erase(0)
## The page with as many tablets as there may be, each as full as it may be.
func tablets_page() -> void:
	var f = w.feature("tablets"); var hud = w.hud; f.unhang(); f.heads = []; f.bodies = {}; f._loose = {}; var kinds := ["belt1", "belt2", "crate", "pole", "floor", "rack", "sorter", "splitter"].filter(func(k): return Data.BUILDINGS.has(k) and Data.BUILDINGS[k].size == 1)
	for i in 40:
		@warning_ignore("integer_division")
		var rows := []; for k in 1024: rows.append([kinds[(k + i) % kinds.size()], k % 32, k / 32, k % 4, "", ""])
		f.heads.append([i + 1, "Full %d" % i, "", 32, 32, 1024, true, 0, true]); f._body([i + 1, Pattern.pack({name = "Full", size = Vector2i(32, 32), rows = rows}).compress(FileAccess.COMPRESSION_DEFLATE)])
	check("forty in the list", f.bodies.size() == 40); var drawn := func() -> int: return f.bodies.values().filter(func(b): return b.has("picture")).size()
	f.step(0.0); check("unpacked and drawn in different frames", drawn.call() == 0); f.step(0.0); f.step(0.0); check("then one a frame: %d" % drawn.call(), drawn.call() == 2); await wait(1.0); check("all of them in the end", drawn.call() == 40); var usual := await _slowest(30); var u := Time.get_ticks_usec(); hud.open("tablets"); var opens := (Time.get_ticks_usec() - u) / 1000.0; var start_of := await _slowest(60); var win = hud.win
	f.on("tablets", f.heads.duplicate(true)); await frames(2); check("the same list again leaves the page as it is", hud.win == win and hud.nxt.is_empty()); var other: Array = f.heads.duplicate(true); other[3][6] = false; f.on("tablets", other); var again := await _slowest(60); check("another one does not", f.heads[3][6] == false)
	note("40 tablets of 1024: %.1f ms to open, slowest frame then %.1f ms, after news %.1f ms, without it %.1f ms" % [opens, start_of, again, usual]); hud.close(); f.heads = []; f.bodies = {}; await wait(0.3)
func _slowest(n: int) -> float:
	var most := 0.0; for i in n: var u := Time.get_ticks_usec(); await get_tree().process_frame; most = maxf(most, (Time.get_ticks_usec() - u) / 1000.0)
	return most
## Pressed twice, a copy that differs from the host's, a friend who is quicker on their knees.
func tablets_again() -> void:
	var p := w.player; var s := Net.sim; var f = w.feature("tablets"); var part = s.parts.tablets; var rows := []; for x in 12: rows.append(["belt1", x, 0, 0, "", ""])
	f.heads = []; f.bodies = {}; f._loose = {}; s.request(w.my_id, "tablet_paste", [Pattern.to_text({name = "Twelve", size = Vector2i(12, 1), rows = rows})]); await wait(2.5); check("twelve streams pasted", f.heads.size() == 1 and f.bodies.size() == 1); var id: int = f.heads[0][0]
	f.hang(id); await aim(Vector2(0, 40)); await wait(0.4); var n: int = s.fac.all.size(); for c in w.hud.toasts.get_children(): c.free()
	var sent: int = Net.sent; f.press(); f.press(); check("pressed twice, asked once: %d" % (Net.sent - sent), Net.sent - sent == 1); await wait(1.0)
	var said := " / ".join(w.hud.toasts.find_children("*", "Label", true, false).map(func(l): return l.text)); check("all stand, and nobody says any were left out: %s" % said, s.fac.all.size() == n + 12 and not said.contains("left out")); f.unhang()
	# two on their way, the host refuses the second: that one goes at once, with a shake
	f.hang(id); await aim(Vector2(0, 44)); await wait(0.4); s.parts.erase("tablets"); f.press(); await aim(Vector2(0, 50)); await wait(0.3)
	f._shake = 0.0; f.press(); check("two of them hang", f.asked.size() == 2); var last: Array = f.asked[-1].where; f.on("tablet_short", [id, {}, last]); check("refused: that one is gone, the other stays", f.asked.size() == 1 and f.asked[0].where != last and f._shake > 0.0)
	f._shake = 0.0; f.press(); check("pressed again: asked again", f.asked.size() == 2); var made := var_to_bytes([[99999, "belt1", last[0], 0, "", ""]]); f.on("blay", [made.compress(FileAccess.COMPRESSION_DEFLATE), made.size()]); f.on("tablet_short", [id, {}, last]); check("a friend built on it and it is refused: gone all the same", f.asked.size() == 1 and f.asked[0].where != last); w.gone(99999, false)
	f.press(); f.on("tablet_laid", [12, 0, 20.0, id, last]); check("the later one is done first: that one goes, not the other", f.asked.size() == 1 and f.asked[0].where != last)
	for i in 5: f.turns = i % 4; f.at += Vector2i(0, 3); f._asked_of = []; f._ask(); f._wants = true; f._lay()
	check("no more than four at a time, and the first stays: %d" % f.asked.size(), f.asked.size() == 4 and f.asked[0].where != last); s.parts.tablets = part
	for a in f.asked.duplicate(): f._let_go(a)
	f.unhang(); f._take_up(id); await wait(0.4); var had: int = f.up; p.on = -2; f.step(0.0); check("carried by somebody you hold on to it", had == id and f.up == id and not f._afoot()); p.on = 0; await wait(0.4); check("and still have it after: %s" % [part.up], part.up == {w.my_id: id}); f._put_down(); await wait(0.4); check("and have it no more: %s" % [part.up], part.up.is_empty())
	# the host's copy comes while yours hangs
	var host: Dictionary = f.bodies[id]; var mine := host.duplicate(true); mine.rows.resize(5); f.bodies[id] = mine; f._loose[id] = true; f.hang(id); await wait(0.3); f._read(id); await wait(0.5); check("what hangs stays as it is", f._g.rows.size() == 5 and f.bodies[id].rows.size() == 5)
	f.unhang(); await wait(2.5); check("then the host's copy is taken: %d pieces" % f.bodies[id].rows.size(), f.bodies[id].rows.size() == 12 and not f._loose.has(id))
	# a friend makes it whole while you kneel, then one takes it up as well
	var joined: bool = not s.players.has(2); if joined: s.join(2, "Bo")
	for takes in [false, true]:
		part.list[0].whole = false; part._tell(); await wait(0.3); f._kneel(id); await wait(1.0); check("on the knees again", not f._knees.is_empty()); part.list[0].whole = true
		if takes: s.request(2, "tablet_up", [id])
		else: part._tell()
		await wait(0.4); check("a friend %s: you get up" % ("made it whole and has it" if takes else "made it whole"), f._knees.is_empty() and f.up == 0 and p.anim & 31 != Figures.KNEEL); f._knees = {}; await wait(0.3)
	check("it stays with the friend", f.heads[0][7] == 2 and part.up.get(2, 0) == id); if joined: s.leave(2)
	s.request(w.my_id, "tablet_erase", [id]); await wait(0.5)
## Goes all over the window until the highlight stands on what begins like that.
func _find_(what: String) -> bool:
	for way in ["", "up", "left", "down", "right", "down", "left", "up", "right"]:
		for i in 5:
			if is_instance_valid(Pad.at) and words(Pad.at).begins_with(what): return true
			if way: await press(way)
	return false

## A station by the controller alone: walk up, X, the highlight is on something useful, A buys, B closes.
func stations() -> void:
	var s := Net.sim; var hud = w.hud; s.techs.harvester = true; s.credits = 1e7; for k in Data.HARVESTER_COST: s.storage[k] = 900
	s.techs.blade2 = true; s.techs.thopter = true; s.gear = {}; s.level = maxi(s.level, 2); s.storage.plate = 900; s.storage.gear = 900; s.parts.arms.rows = {}; Armoury.page = 0; Armoury.pick = "sword"
	s.techs.dove = true; s.techs.eagle = true; for k in Data.BIRDS.dove.cost: s.storage[k] = 900
	for type in ["study", "garage", "workshop", "airfield", "nest"]:
		var b := raise(type); if b == null: check("place for " + type, false); continue
		var f := Vector2(Factory.DIRS[b.rot]); w.player.p2(); w.player.pos = w.terrain.at(b.center() + f * (b.size + 2.5)); w.player.yaw = atan2(f.x, f.y); w.player.pitch = -0.1; await wait(0.9)
		var saw := "%s, on the client %s, at %s, station %s %s" % [w.player.target.get("text", "nothing"), w.fac.at(b.pos) != null, w.player.p2(), b.center(), b.rot]
		await press("x"); await wait(0.4); if hud.win == null: check("sees " + saw, false)
		check("X opens the %s: %s" % [type, hud.tab], hud.win != null and hud.tab == {study = "research"}.get(type, type) and Pad.at != null)
		if type == "garage": var n := s.count_ents("harvester"); await offer(); await press("a"); await wait(0.6); check("A buys a harvester", s.count_ents("harvester") == n + 1); await wait(1.8); check("the gate is open: %.2f" % w.fac.at(b.pos).data.get("life", 0.0), w.fac.at(b.pos).data.get("life", 0.0) > 0.9)
		if type == "nest": await offer(); await press("a"); await wait(0.6); check("A buys a dove", s.count_ents("dove") == 1)
		if type == "workshop": await offer("Raise"); await press("a"); await wait(0.6); var me: String = s.players.values()[0].name; check("A raises the sword", s.parts.arms.tier(me, "sword") == 2); check("highlight stays in the rebuilt window", Pad.at != null and Pad.root().is_ancestor_of(Pad.at))
		await press("b"); await wait(0.2); check("B closes the " + type, hud.win == null)
	# away from everything a card sets the goal instead, and the shack has a hand press
	w.player.pos = w.terrain.at(Vector2(-20, 60)); s.level = 3; s.techs.erase("refining"); await wait(0.7); await chord("up"); await wait(0.5); await offer("Set goal"); await press("a"); await wait(0.8); check("A sets a goal: %s" % [s.goals], s.goals.size() == 1 and hud.pin_card.visible); check("the button follows: %s" % words(Pad.at), words(Pad.at) == "Drop goal"); await press("a"); await wait(0.8); check("and drops it", s.goals.is_empty() and not hud.pin_card.visible); await press("b")
	w.player.pos = w.terrain.at(Vector2(0, 8)); for k in ["ore_fe", "ore_cu"]: s.storage[k] = 90
	await wait(0.7); await chord("down"); await wait(0.5); await offer("Press"); await press("a"); await wait(0.4); check("A works the hand press", s.players.values()[0].press != ""); await press("b")
## The table of the rain, the ark, its window with all there is in it, the switch of its door and the question in the hold.
func ark() -> void:
	var p := w.player; var s := Net.sim; var hud = w.hud; var f = w.feature("flood"); p.builder.set_build(""); p.weapon = 0; s.raid = {}; s.raid_t = 1e9; s.worm_cd = 1e9; s.finished = true; s.techs.merge(Data.TECHS); s.rules.plagues = false; for e in s.ents.values(): if e.kind in ["enemy", "worm"]: s.ents.erase(e.id)
	for i in 120: if f._table == null: await frames(1)
	var at: Vector2 = s.parts.flood.table(); p.pos = w.terrain.at(at + Vector2(0, 2.6)); p.vel = Vector3.ZERO; p.view.first_person = true; await wait(0.6); await aim(at); await wait(0.3); check("the table of the rain: %s" % p.target.get("text", ""), p.target.get("use", "") == "rain"); await press("x"); await wait(0.3); check("X calls it: somebody has to answer, or it rains", s.parts.votes.of("rain") != null or s.parts.flood.phase == Flood.RAIN); if s.parts.votes.of("rain"): s.parts.votes.drop("rain")
	Stage.flood(s, 60.0); s.parts.flood.have = {}; for k in Data.ITEMS: s.storage[k] = 9000
	for i in 120: if f.now == Flood.NONE or not f._id: await frames(1)
	var ship: Ark = f.ship; p.pos = w.terrain.at(Flood.beside(w.fac, ship.at, ship.yaw)); p.vel = Vector3.ZERO; await wait(0.5); await look(ship.to_global(Vector3(0, 2.0, 0))); await wait(0.3); check("beside the ark: %s" % p.target.get("text", ""), p.target.get("use", "") == "ark_in"); await press("x"); await wait(0.5); check("X: on a bench", f.sits() and s.players[w.my_id].on == p.on)
	await chord("down"); await wait(0.6); check("View and down: the hold, not the stores: %s" % hud.tab, hud.win != null and hud.tab == "flood" and Pad.at != null); check("reaches a button of a storey", await go("Hand over")); await press("a"); await wait(0.4); check("A hands over what is wanted: %s" % [s.parts.flood.have], s.parts.flood.have.size() == 1); check("the highlight stays in the window", Pad.at != null and Pad.root().is_ancestor_of(Pad.at))
	var there := func(yes: Callable, ways: Array) -> bool:
		for i in 40:
			if is_instance_valid(Pad.at) and yes.call(Pad.at): return true
			await press(ways[i % ways.size()])
		return false
	check("what could come along can be reached", await there.call(func(c): return c is Button and c.custom_minimum_size.x == 222.0 and not c.disabled, ["right", "down"])); await press("a"); await wait(0.4); check("A takes it aboard: %d" % s.parts.flood.rows.size(), s.parts.flood.rows.size() == 1)
	check("and the cross takes it out again", await there.call(func(c): return words(c) == "✕" and c.custom_minimum_size.x == 28.0, ["up", "up", "up", "left"])); await press("a"); await wait(0.4); check("it is out", s.parts.flood.rows.is_empty())
	check("the switch of the door", await there.call(func(c): return c is UI.Switch, ["down", "down", "left"])); await press("right"); check("right does not shut it", s.parts.flood.phase == Flood.RAIN and s.parts.flood.ready.is_empty()); await press("b"); await wait(0.3); check("B closes it, and you still sit there", hud.win == null and f.sits()); await press("x"); await wait(0.5); check("X steps off: %s" % p.on, p.on == 0); await look(ship.to_global(Vector3(0, 2.0, 0))); await wait(0.3); await press("x"); await wait(0.4)
	await chord("down"); await wait(0.6); await there.call(func(c): return c is UI.Switch, ["down", "down", "left"]); var group: String = f.page_.group; await press("rb"); await wait(0.3); check("RB: the next kind of thing: %s of %s" % [f.page_.group, f.offer.map(func(o): return o[1]).reduce(func(a, x): a[x] = true; return a, {}).keys()], f.page_.group != group); await there.call(func(c): return c is UI.Switch, ["down", "down", "left"]); await press("a"); await wait(3.2); check("A shuts the door, as nobody else is here: phase %d" % s.parts.flood.phase, s.parts.flood.phase == Flood.DARK and f.hold.in_ and hud.win == null)
	s.parts.flood._go(Flood.LIGHT); await wait(2.0); var v = w.feature("votes"); check("the covenants are asked for", v.asks() and v._rows[0].n.text != ""); await chord("b"); await press("down"); await press("a"); await wait(0.3); check("and chosen: %d" % v.picked, v.picked >= 0 or s.parts.flood.chosen != "")
## Moves until the highlight is on that button.
func offer(what := "Buy") -> void:
	for i in 14:
		if words(Pad.at) == what and not Pad.at.disabled: return
		await press("right" if i % 3 == 2 else "down")
	check("reaches %s: %s" % [what, words(Pad.at)], false)
func raise(type: String) -> Factory.B:
	var s := Net.sim; var n: int = Data.BUILDINGS[type].size
	for i in 900:
		var q := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); for r in 4: if s.fac.can_place(type, q, r) == "" and s.shop.lane((Vector2(q) + Vector2(n, n) * 0.5) * 2.0, Vector2(Factory.DIRS[r]), 16): var b := s.fac.add(type, q, r); w.placed([b.id, type, q, r, b.hp, "", ""], false); return b
	return null

func vehicles() -> void:
	var p := w.player; var s := Net.sim; s.techs.harvester = true; s.techs.hooks = true; s.gear["*"] = ["hooks"]; s.techs.autopilot = true; var c := Data.erg_center(0); p.pos = w.terrain.at(c); p.weapon = 0; var h := s.spawn("harvester", c + Vector2(7, 0)); await wait(0.6); await press("x"); await wait(0.4); check("X climbs into the harvester", p.vehicle == h.id)
	var foot := p.view.first_person; check("you sit inside", p.cab.on and p.cab.kind == "harvester"); await press("down"); check("farther: looks from outside", not p.cab.on and not p.view.seeing() and p.view.first_person == foot); var far := p.view.dist; ev("up", true); await wait(1.2); ev("up", false); check("closer", p.view.dist < far); await press("up"); check("closest: back inside", p.cab.on and p.view.first_person == foot); p.view.dist = far
	var a := h.pos; axis("ly", -1.0); await wait(3.0); axis("ly", 0.0); check("stick drives: %.0f m" % a.distance_to(h.pos), a.distance_to(h.pos) > 10.0); await wait(1.5); a = h.pos; ev("rt", true); axis("lx", 0.6); var yw := p.vyaw; await wait(3.0); ev("rt", false); axis("lx", 0.0); check("trigger drives, stick steers", a.distance_to(h.pos) > 8.0 and p.vyaw < yw); a = h.pos; await wait(1.5); a = h.pos; ev("lt", true); await wait(2.0); ev("lt", false); check("other trigger backs up", a.distance_to(h.pos) > 3.0)
	await press("a"); check("A lowers the drum", p.dig); await press("a"); check("and lifts it", not p.dig); await press("y"); check("Y: autopilot", await until(func(): return h.auto, 2.0)); await wait(0.3); if p.vehicle: await press("x")
	await wait(0.4); check("out again", p.vehicle == 0)
	p.pos = w.terrain.at(h.pos + Vector2(40, 0)); await wait(0.3); var giant := s.spawn("harvester", p.p2() + Vector2(12, 0), "leviathan"); giant.maxhp = Data.GIANTS.leviathan.hp; giant.hp = giant.maxhp; await wait(0.6); await press("x"); await wait(0.4); check("X climbs into the leviathan", p.vehicle == giant.id); check("hint offers it: %s" % Pad.say("{lifter}"), "{lifter}" in w.hud.hint.text and Pad.say("{lifter}") == "D-pad left"); await press("left"); check("D-pad left calls the cherub", await until(func(): return giant.call > 0.0, 2.0)); giant.call = 0.0; await wait(0.3); await press("x"); await wait(0.4); check("out of it", p.vehicle == 0)
	ev("back", true); await press("lt"); ev("back", false); check("View and LT call it on foot", await until(func(): return giant.call > 0.0, 2.0)); s.ents.erase(giant.id); await wait(0.3); p.pos = w.terrain.at(h.pos + Vector2(0, 14)); await wait(0.2); var th := s.spawn("thopter", p.p2() + Vector2(3, 0)); await wait(0.6); await press("x"); await wait(0.4)
	if p.vehicle != th.id: note("in %d, wanted %d" % [p.vehicle, th.id])
	axis("rt", 0.5); await wait(1.5); var a0 := p.vy; await wait(1.0); var half := p.vy - a0; axis("rt", 1.0); await wait(1.5); a0 = p.vy; await wait(1.0); var whole := p.vy - a0; check("trigger climbs, as hard as you pull: %.1f and %.1f m/s" % [half, whole], p.vehicle == th.id and half > 2.0 and whole > half * 1.4); axis("rt", 0.0); axis("ly", -1.0); await wait(3.0); axis("ly", 0.0); check("flies at %.0f m/s" % p.vspd, p.vspd > 20.0); var alt := p.vy; ev("lt", true); await wait(1.5); ev("lt", false); check("comes down", p.vy < alt); await press("x"); check("jumps out and lands", await until(func(): return p.grounded and p.vehicle == 0, 15.0))
	p.pos = w.terrain.at(c); await wait(0.3); var o := s.spawn("worm", c + Vector2(0, -14), "brood"); o.state = "circle"; o.maxhp = 900.0; o.hp = 900.0; await wait(0.4); await until(func(): return p.target.get("use", "") == "mount", 6.0); await press("x"); await wait(0.5); check("X mounts a serpent", p.worm == o.id)
	var e: Dictionary = w.ents.view.get(p.worm, {}); yw = e.get("yaw", 0.0); axis("rx", 0.8); await wait(1.0); axis("rx", 0.0); await wait(0.3); check("it turns with the stick", absf(angle_difference(yw, e.get("yaw", 0.0))) > 0.3); await press("x"); await wait(0.2); check("X lets go", p.worm == 0); s.ents.erase(o.id); await until(func(): return p.grounded, 8.0)

func trouble() -> void:
	var p := w.player; var s := Net.sim; p.pos = w.terrain.at(Vector2(0, 13)); await wait(0.5); await press("start"); await press("start")
	axis("lx", 0.3); axis("rx", 0.12); await frames(2); key(KEY_V, true); key(KEY_V, false); await frames(2); check("a key: hints for the keyboard", not Pad.on and Pad.say("{use}") == "E"); p.view.first_person = false
	var flips := [0]; var f := func(): flips[0] += 1
	Pad.changed.connect(f); for i in 60: axis("lx", 0.3 + randf() * 0.12); axis("rx", 0.12 + randf() * 0.1); await get_tree().process_frame
	check("a drifting stick changes nothing", flips[0] == 0 and not Pad.on and p.ground_speed < 0.1); axis("lx", 0.0); axis("rx", 0.0); await press("r3"); await press("r3"); check("a button does, once", flips[0] == 1 and Pad.on)
	var e := InputEventMouseMotion.new(); e.relative = Vector2(3, 0); Input.parse_input_event(e); await frames(2); check("a nudged mouse does not", Pad.on); Pad.changed.disconnect(f)
	device = 1; await press("r3"); await press("r3"); check("a second controller takes over", Pad.dev == 1)
	ev("lt", true); p.weapon = 1; axis("ly", -1.0); await wait(0.4); Input.joy_connection_changed.emit(1, false); await frames(4); check("unplugged: nothing stays held", not p.rmb and not Pad.held("guard") and Pad.move() == Vector2.ZERO); check("the menu is up and hints are for the keyboard", w.hud.tab == "pause" and w.hud.win != null and not Pad.on)
	var now := s.time; var at := p.pos; await wait(1.0); check("time stands still", s.time == now and p.pos == at); device = 0; await press("down"); check("another controller goes on from there", Pad.on and Pad.at != null); await press("b"); await wait(0.5); check("and the world too", s.time > now and w.hud.win == null and not get_tree().paused)
	var me_: Sim.P = s.players[w.my_id]; me_.dead = 60.0; p.fall(); await frames(3); var had := p.vel; at = p.pos; await press("a"); check("dead: buttons do not move you: %s, before that %s" % [p.vel, had], p.vel == had and p.pos == at); await press("start"); check("the menu still opens", w.hud.win != null); await press("start"); me_.dead = 0.0; p.dead = false   # the host has to know: with its next word on how you are it wakes whoever is not dead there
	w.hud.finale({made = {}, time = 10.0, earned = 5.0, kills = 1}); await wait(0.3); check("closing screen: %s" % words(Pad.at), Pad.at != null); await press("b"); check("B stays", p.control and Pad.root() == null)

## The interface: letters that can be read, letters that exist, and plates that stay inside their place.
func looks() -> void:
	var lum := func(c: Color) -> float: var q := c.srgb_to_linear(); return 0.2126 * q.r + 0.7152 * q.g + 0.0722 * q.b
	var iron := UI.IRON; var face := UI.INK
	for q in [["bone on iron", UI.BONE, iron], ["dim on iron", UI.DIM, iron], ["dim on a card", UI.DIM, face], ["bad on a card", UI.BAD, face], ["good on a card", UI.GOOD, face], ["amber in its window", UI.AMBER, UI.SUNK], ["stamp on stone", UI.STAMP, UI.STONE], ["warning on stone", UI.RUST, UI.STONE], ["stamp on manna", UI.STAMP, UI.SPICE.darkened(0.08)]]:
		var a: float = lum.call(q[1]); var b: float = lum.call(q[2]); var k := (maxf(a, b) + 0.05) / (minf(a, b) + 0.05); check( "%s: %.1f to 1" % [q[0], k], k >= 4.5)
	var seen := "✦✕◎→…°×−"
	for l: Dictionary in [Data.ITEMS, Data.BUILDINGS, Data.TECHS, Data.ACHIEVEMENTS]: for k in l: seen += l[k].name + l[k].get("desc", "")
	for kind in ["body", "title", "num"]: var f := UI.font(kind, 500); for ch in seen: if not f.has_char(ch.unicode_at(0)): check("%s has no %s" % [kind, ch], false); break
	var re := RegEx.create_from_string("UI\\.(label|caps)\\([^\\n]*?, (\\d+)[,)]")
	for n in ["hud", "menu", "pad_view"]: for m in re.search_all(FileAccess.get_file_as_string("res://scripts/client/%s.gd" % n)): if int(m.get_string(2)) > 5 and int(m.get_string(2)) < 13: check("%s: letters of %s are too small: %s" % [n, m.get_string(2), m.get_string().left(60)], false)
	check("the same box is made once", UI.box(UI.IRON, 9) == UI.box(UI.IRON, 9))
	for s in [Vector2(6, 6), Vector2(40, 20), Vector2(900, 60)]:
		for k in ["up", "down", "field", "flat"]:
			var q: Array = (UI.box(UI.SPICE, 14, Vector2(4, 4), k, UI.SPICE) as UI.Cast)._make(s); var room := Rect2(Vector2.ZERO, s).grow(0.01); var fine: bool = q[1].size() == q[2].size() and Array(q[0]).max() < q[1].size(); for v: Vector2 in q[1]: fine = fine and room.has_point(v)
			if not fine: check("a %s box of %s leaves its place" % [k, s], false)
