extends "res://tests/view_spec.gd"
## The menu and the windows: they open, fit, search and leave nothing behind.

# ---------------------------------------------------------------- menu and windows
func test_menu_pages() -> void:
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); await frames(2); ok(m.page == "home", "starts at home")
	for p in ["new", "continue", "worlds", "settings", "credits", "news"]:
		m.go(p, false); await frames(2); ok(m.page == p, p); ok(Pad.targets(m.panel).size() > 0, p + " can be used with a controller"); m.pad_back(); await frames(2); ok(m.page == "home", p + " goes back")
	m.notice("No answer from 1.2.3.4:24545"); ok(m.note.text != "", "says what went wrong"); m.free()
## What is new comes up once after an update, and never for somebody who has just begun.
## Each way back to the menu once left the parts of a HUD behind that never was on the screen.
func test_menu_leaves_nothing() -> void:
	var M: GDScript = load("res://scripts/client/menu.gd"); var left := []
	for i in 3: var m: Node = M.new(); add_child(m); m.go("settings", false); await frames(3); m.free(); await frames(3); left.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	ok(left[2] == left[0], "nothing is left of a menu: %s" % [left])
func test_news() -> void:
	for q in News.rows(): ok(q[1].size() > 0 and q[1].all(func(x): return x.size() == 2 and x[0] != ""), q[0])
	const D := "user://some_news"; DirAccess.make_dir_recursive_absolute(D); var put := func(file_name: String, s: String): var f := FileAccess.open(D + "/" + file_name, FileAccess.WRITE); f.store_string(s); f.close()
	var a := [["1.0.0", [["Old", ""]]]]; ok(News.rows(a, "1.0.1", D) == a and News.rows(a, "1.0.1", "res://none") == a, "a version without news has no row"); put.call("wine.txt", "Wine\nIt keeps.\n"); put.call("bread.txt", "Bread\n")
	var count := [["Bread", ""], ["Wine", "It keeps."]]; ok(News.rows(a, "1.0.0", D) == [["next", count], a[0]], "what is not out yet: %s" % [News.rows(a, "1.0.0", D)]); ok(News.rows(a, "1.0.1", D) == [["1.0.1", count], a[0]], "raising the number is enough")
	ok(News.rows([["next", [["Map", ""]]], a[0]], "1.0.0", D) == [["next", count + [["Map", ""]]], a[0]], "with those from the script")
	for f in DirAccess.get_files_at(D): DirAccess.remove_absolute(D + "/" + f)
	DirAccess.remove_absolute(D)
	var first := "news" if News.rows().any(func(q): return q[0] == Data.VERSION) else "home"
	var S = Settings; var Menu_: GDScript = load("res://scripts/client/menu.gd"); var known: bool = S._known; S.temp = false
	for t in [[true, "", first], [true, "0.0.1", first], [true, Data.VERSION, "home"], [false, "", "home"]]:
		S._known = t[0]; S.profile.seen = t[1]; var m = Menu_.new(); add_child(m); ok(m.page == t[2], "%s opens %s, not %s" % [t, t[2], m.page]); ok(S.profile.seen == Data.VERSION and not S.updated(), "and only once"); m.free()
	S._known = known; S.save_in = -1.0; S.temp = true
## Every window at the start of a game and at its end: it opens, has something to choose and closes without a trace.
func test_windows() -> void: await _windows(false)
func test_windows_late() -> void: await _windows(true)
func _windows(late: bool) -> void:
	var w := world(late); await frames(3); var h = w.hud; var here := h.root.get_child_count() as int
	for t: String in h.ORDER + ["garage", "airfield", "nest", "workshop", "pause", "journal", "crew", "invite", "settings", "rules", "problem"] + w.features.keys().filter(func(f): return w.features[f].page().size() == 2):
		h.open(t); if t == "market" and not late: ok(h.win == null, "no market without a mast"); continue
		for i in 90: if h.nxt or h.cur.get("jobs", []): await get_tree().process_frame
		ok(is_instance_valid(h.win) and h.tab == t, t + " opens"); if not is_instance_valid(h.win): continue
		ok(not h.cur.jobs, t + " is complete"); ok(h.win.find_children("*", "Label", true, false).any(func(l): return l.text != ""), t + " says something"); if t != "rules": ok(Pad.targets(h.win).size() > 0, t + " can be used with a controller")
		var s: Vector2 = h.win.size * h.win.scale; ok(s.x <= h.root.size.x + 1.0 and s.y <= h.root.size.y + 1.0, "%s fits: %s in %s" % [t, s, h.root.size]); h.close(); await frames(1); ok(h.win == null and w.player.control, t + " closes")
	var rows := func(t: String) -> Array: h.open(t); var l: Array = h.win.find_children("*", "Button", true, false).filter(func(b): return not b.text in ["✕", "Back"]).map(func(b): return b.text); h.close(); await frames(1); return l
	ok(await rows.call("pause") == ["Return", "Journal", "Crew", "Settings", "Save now", "Leave world", "Quit to desktop", "Report a problem"], "the menu is short"); var book: Array = await rows.call("journal")
	ok(book[0] == "Deeds" and w.features.values().all(func(f): return f.page().is_empty() or f.page()[1] in book), "every window of a feature is in the journal: %s" % [book])
	var rules := Data.RULES; for q in [rules, {}]: Data.RULES = q; var l: Array = await rows.call("crew"); ok("Invite friends" in l and ("World rules" in l) == (not q.is_empty()), "the crew: %s" % [l])
	Data.RULES = rules
	for t in h.UP: h.open(t); h.pad_back(); ok(h.tab == h.UP[t], "back from %s to %s" % [t, h.tab]); h.close(); await frames(1)
	if late:
		for i in 4: h.pages.market.tab = i; h.open("market"); h.pages.market.tab = i; h.rebuild(); await frames(2); ok(is_instance_valid(h.win), "market page %d" % i)
		for i in Data.CATS.size(): h.open("build"); h.pages.build.cat = i; h.rebuild(); await frames(2); ok(is_instance_valid(h.win), "build page %d" % i)
		h.close()
	await seconds(0.6); ok(h.root.get_child_count() <= here + h.pages.values().filter(func(q): return q.keeps()).size() + 14, "nothing piles up: %d, then %d" % [here, h.root.get_child_count()]); leave(w)
## How hard the world is can be chosen when it begins and later in its rules, and everybody pays what the host says.
func test_measures_chosen() -> void:
	var press := func(at: Node, row: String, word: String) -> bool:
		for l: Label in at.find_children("*", "Label", true, false): if l.text == row: for b: Button in l.get_parent().find_children("*", "Button", true, false): if b.text == word: b.pressed.emit(); return true
		return false
	var chosen := func(at: Node, row: String) -> String:
		for l: Label in at.find_children("*", "Label", true, false): if l.text == row: for t: Node in l.get_parent().get_children(): if t.is_in_group("tabs"): return t.find_children("*", "Button", true, false)[t.get_meta("i")].text
		return ""
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); m.go("new", false); await frames(1); ok(Data.MEASURES.keys().all(func(k): return chosen.call(m.panel, Data.MEASURES[k].name) == "Usual"), "a new world is as ever")
	ok(press.call(m.panel, "Raids", "Weak"), "a choice"); await frames(2); ok(m.o.rules.get("raids") == "weak" and chosen.call(m.panel, "Raids") == "Weak" and chosen.call(m.panel, "Serpents") == "Usual", "it shows: %s" % [m.o.rules]); m.free()
	var w := world(true); await frames(3); var h = w.hud; h.open("rules"); await frames(2); ok(press.call(h.win, "Goods to build and research", "Less"), "in the rules of the world"); await frames(2); ok(Net.sim.rules.goods == "less" and chosen.call(h.win, "Goods to build and research") == "Less", "the host has it, and it shows: %s" % [Net.sim.rules]); h.close(); await frames(1)
	w.on_message("state", Net.sim.views.slow_state()); var s: Sim = Net.sim; s.gifts = {}; for k in ["smelter", "room", "belt1", "track"]: ok(w.build_cost(k) == s.economy.cost_of(k), "both ask the same for %s: %s, %s" % [k, w.build_cost(k), s.economy.cost_of(k)])
	for k in ["thumpers", "refining"]: ok(w.tech_items(k) == s.economy.tech_items(k) and w.goal_items(["tech", k, "Eve"]) == s.market.goal_items(["tech", k, "Eve"]), "and for %s, also as a goal" % k)
	ok(w.back(Data.BUILDINGS.smelter.cost) == s.economy.back(Data.BUILDINGS.smelter.cost), "and give back the same"); var had := w.spice.reserve; s.request(1, "rule", ["manna", "more"]); await frames(2); ok(is_equal_approx(w.spice.reserve, s.spice.reserve) and w.spice.reserve > had * 1.4, "more manna for everybody at once: %.0f, %.0f" % [w.spice.reserve, s.spice.reserve])
	var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; ok(is_equal_approx(d.stats.reserve, w.spice.reserve), "whoever comes later knows it, too"); leave(w)
## With full stores a loaded pack does not keep you from opening them.
func test_full_stores() -> void:
	var w := world(); await frames(3); w.st.cap = 100; w.st.storage = {plate = 100, gear = 140, wire = 95}; var me: Array = w.my_stat()
	me[3] = {plate = 9, gear = 2}; ok(not w.can_unload(), "nothing of it fits"); me[3] = {plate = 9, wire = 9}; ok(w.can_unload(), "some of it does")
	me[3] = {plate = 9, gear = 2, wire = 9}; var sim := Net.sim; Net.sim = null; w.guess.act("deposit"); Net.sim = sim; ok(w.my_stat()[Rows.Crew.PACK] == {plate = 9, gear = 2, wire = 4} and w.st.storage == {plate = 100, gear = 140, wire = 100}, "a guest sees at once what stays: %s %s" % [w.my_stat()[Rows.Crew.PACK], w.st.storage]); leave(w)
## The windows of what you built are called as it is.
func test_station_titles() -> void:
	var w := world(); await frames(3)
	for k: String in ["garage", "airfield", "workshop"]:
		w.hud.open(k); await frames(1); var all: Array = w.hud.win.find_children("*", "Label", true, false).map(func(l): return l.text.to_lower()) if w.hud.win else []; ok(Data.BUILDINGS[k].name.to_lower() in all, "%s: %s" % [k, all.slice(0, 4)]); w.hud.close()
	leave(w)

# ---------------------------------------------------------------- the commandments
## A late world with the tables beside you. -> [world, feature]
func law_(at := true) -> Array:
	var w := world(true); await frames(3); var s := Net.sim; var f = w.feature("law"); w.st.techs = s.techs; if at: var b := s.fac.add("law", Factory.tile(w.player.pos) + Vector2i(2, 2), 0); w.on_message("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""]); w.player.pos = w.terrain.at(b.center() + Vector2(0, -3)); s.players[1].pos = w.player.pos; await frames(3)
	return [w, f]
func menu_(w: World, what: String) -> Control:
	for c in Pad.targets(w.hud.win): if c.get_meta("what", "") == what: return c
	return null
func pick_(o: OptionButton, says: String) -> void:
	for i in o.item_count: if o.get_item_text(i) == says: o.select(i); o.item_selected.emit(i); return
	ok(false, "%s is in the menu" % says)
func reads_(w: World) -> Array: return w.hud.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
func test_law_window() -> void:
	var q := await law_(); var w: World = q[0]; var f = q[1]; var h = w.hud; var l: Law = Net.sim.parts.law; h.open("law"); await frames(3)
	ok(f.page() == ["law", "Commandments"], "in the menu while they stand"); ok(menu_(w, "law_what") != null and h.win.get_meta("first") == menu_(w, "law_what"), "the sentence is there at once")
	pick_(menu_(w, "law_what"), "copper wire"); ok(f._r == ["over", "wire", 500, "make", "wire"], "what is made follows the good: %s" % [f._r]); ok(menu_(w, "law_many").get_item_text(0) == "is over", "one is, many are")
	var count: LineEdit = menu_(w, "law_n"); count.text = "1a2 3,45"; count.text_changed.emit(count.text); ok(count.text == "12345" and f._r[2] == 12345, "digits only: %s" % count.text); count.text = "99999999"; count.text_changed.emit(count.text); ok(count.text == "1000000", "no more than the most"); count.text = "750"; count.text_changed.emit(count.text)
	menu_(w, "law_carve").pressed.emit(); await frames(3); ok(l.laws.size() == 1 and l.laws[0][1] == ["over", "wire", 750, "make", "wire"], "carved: %s" % [l.laws]); ok(reads_(w).has("When copper wire is over 750, thou shalt not make copper wire") and reads_(w).has("1 / 10"), "and read: %s" % [reads_(w)])
	pick_(menu_(w, "law_what"), "a raid cometh"); ok(not menu_(w, "law_n"), "nothing to count in a raid"); pick_(menu_(w, "law_act"), "rest the"); pick_(menu_(w, "law_aim"), "whelk pumps"); menu_(w, "law_carve").pressed.emit(); await frames(3); ok(l.laws.size() == 2 and l.laws[1][1] == ["raid", "", 0, "rest", "sandpump"], "a second: %s" % [l.laws])
	pick_(menu_(w, "law_what"), "a raid cometh"); pick_(menu_(w, "law_act"), "rest the"); pick_(menu_(w, "law_aim"), "whelk pumps"); for i in 40: await get_tree().process_frame
	ok(menu_(w, "law_carve").disabled, "not twice the same"); menu_(w, "change2").pressed.emit(); await frames(3); ok(f._at == 2 and reads_(w).has("II") and not menu_(w, "change2"), "the row becomes the menus"); pick_(menu_(w, "law_what"), "it is night"); menu_(w, "law_carve").pressed.emit(); await frames(3); ok(l.laws[1][0] == 2 and l.laws[1][1][0] == "night", "other words, the same place")
	menu_(w, "break1").pressed.emit(); ok(l.laws.size() == 2, "asks first"); menu_(w, "break1").pressed.emit(); await frames(3); ok(l.laws.size() == 1 and l.laws[0][0] == 2, "broken")
	w.player.pos.x += 60.0; for i in 40: await get_tree().process_frame
	ok(menu_(w, "law_carve").disabled and menu_(w, "break2").disabled, "only at the tables"); leave(w)
## Somebody else carves while you write: your words, your letters and your place in them stay.
func test_law_others() -> void:
	var q := await law_(); var w: World = q[0]; var f = q[1]; var a := ["over", "plate", 9, "make", "plate"]; w.hud.open("law"); await frames(3); pick_(menu_(w, "law_what"), "glass"); var count: LineEdit = menu_(w, "law_n"); count.grab_focus(); count.text = "42"; count.text_changed.emit("42"); count.caret_column = 1
	f.on("law", [[[5, a, "Eve"]], []]); await frames(4); count = menu_(w, "law_n"); ok(count.text == "42" and count.has_focus() and count.caret_column == 1 and f._r[1] == "glass", "what you write stays"); ok(reads_(w).has("Eve") and not reads_(w).has("In force"), "and theirs is there"); var win = w.hud.win
	f.on("law", [[[5, a, "Eve"]], [5]]); for i in 40: await get_tree().process_frame
	ok(w.hud.win == win and reads_(w).has("In force"), "what applies says so, in the same window"); menu_(w, "change5").pressed.emit(); await frames(3); f.on("law", [[], []]); await frames(4); ok(f._at == 0 and f._r == a, "broken meanwhile: it may be carved anew"); leave(w)
func test_switches_window() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var f = w.feature("switches"); var l := []
	for x in [38, 41]: s.request(1, "build", ["smelter", Vector2i(x, 37), 0]); l.append(w.fac.at(Vector2i(x, 37)))
	ok(l.all(func(item): return item != null), "two forges"); var b: Factory.B = l[0]; w.hud.machine = b; w.hud.open("machine"); await frames(2)
	ok(menu_(w, "switch").text == "Rest", "one button"); menu_(w, "switch").pressed.emit(); await frames(3); ok(s.fac.rested.has(b.id) and w.fac.rested.has(b.id) and menu_(w, "switch").text == "Wake" and reads_(w).has("Rests, switched off"), "it rests: %s" % [reads_(w)]); ok(w.trouble(b) == "rests, switched off", "and says why: " + w.trouble(b))
	f._have([b.id], "Eve"); ok(w.trouble(b) == "rests, switched off by Eve", "and who"); var idle = w.feature("idle"); idle.look(); ok(idle.causes.get("Rests, switched off by Eve", {}).get("bad") == idle.REST, "on the page Idle, too: %s" % [idle.causes.keys()]); menu_(w, "switch_many").pressed.emit(); await frames(2); ok(w.hud.win == null and f.busy() and f.on_, "the switch in hand wakes")
	await aim.call(spot_(w, b)); ok(f._here == b and f._glow.size() > 0, "it glows"); p.deeds.press(); p.deeds.release(); ok(not s.fac.rested.has(b.id) and not w.fac.rested.has(b.id), "awake"); p.deeds.command("swap"); ok(not f.on_ and f.hint().contains("{hit} rest"), "the other way")
	p.deeds.press(); await aim.call(spot_(w, l[1])); await frames(2); p.deeds.release(); ok(s.fac.rested.has(b.id) and s.fac.rested.has(l[1].id), "a row in one go: %s" % [s.fac.rested]); await frames(2)
	p.builder.set_build("wall"); await frames(2); ok(not f.busy() and f._glow.is_empty(), "something else in hand"); p.builder.set_build("")
	var cam := p.cam; var top: Vector3 = b.data.xf.origin; w.set_process(false); p.set_process(false); p.set_physics_process(false); cam.look_at_from_position(top + Vector3(0, 60, 1), top); ok(f.marked(w.hud.overlay.size).is_empty(), "too far for signs on foot")
	p.overview = true; ok(p.sky.on() and f.marked(w.hud.overlay.size).size() == 2, "from above they show: %s" % [f.marked(w.hud.overlay.size)]); p.overview = false; w.set_process(true); p.set_process(true); p.set_physics_process(true)
	var sim: Sim = Net.sim; Net.sim = null; f.ask([b.id], true); ok(not w.fac.rested.has(b.id), "a guest sees it at once"); w.on_message("rested", [PackedInt32Array([b.id]), "Eve"]); ok(w.fac.rested[b.id] == "Eve", "the host's word counts"); Net.sim = sim; leave(w)
func test_law_stone() -> void:
	var q := await law_(false); var w: World = q[0]; var f = q[1]; ok(not f.stone.visible and f.page() == [], "no tables, no letters"); var b := stand_(w, "law", Factory.tile(w.player.pos) + Vector2i(2, 2)); await frames(2); ok(f.stone.visible and f.stone.position.distance_to(b.data.xf.origin) < 0.01, "they stand on the stone")
	f.on("law", [[[1, ["night", "", 0, "rest", "smelter"], "Eve"], [2, ["raid", "", 0, "make", "gear"], "Eve"]], [2]]); ok(f._txt[1].text == "When a raid cometh, thou shalt not make gearsets" and f._txt[2].text == "" and f._num[9].text == "X", "written"); ok(f._txt[1].modulate != f._txt[0].modulate, "what applies glows")
	var m := stand_(w, "assembler", Factory.tile(w.player.pos) + Vector2i(8, 2)); w.fac.set_recipe(m, "gear"); ok(w.trouble(m) == "rests by commandment II", "a machine says why: %s" % w.trouble(m)); w.hud.machine = m; w.hud.open("machine"); await frames(2); ok(reads_(w).has("rests by commandment II"), "in its window too"); w.hud.close()
	w.fac.set_recipe(m, "motor"); ok(not w.trouble(m).begins_with("rests"), "another recipe is free"); w.gone(b.id, false); await frames(2); ok(not f.stone.visible, "gone with the stone"); leave(w)

# ---------------------------------------------------------------- the build menu: search and favourites
func test_favourites() -> void:
	var was: Variant = Settings.profile.favourites; var F := Favourites; Settings.profile.favourites = []; ok(F.all().size() == 9 and not F.some() and F.at(-1) == "" and F.at(9) == "", "nine, and all free")
	F.put(2, "belt1"); ok(F.at(2) == "belt1" and F.of("belt1") == 2 and F.some(), "kept"); F.put(4, "belt1"); ok(F.at(2) == "" and F.of("belt1") == 4, "moved, not doubled"); F.put(4, "miner"); ok(F.at(4) == "miner" and F.of("belt1") == -1, "another takes its place"); F.put(4, "miner"); ok(not F.some(), "said again it is out")
	ok(F.flip("wall") and F.of("wall") == 0 and F.flip("wall") and F.of("wall") == -1, "onto the first free one, and out"); var l := ["belt1", "belt2", "belt3", "wall", "miner", "smelter", "crate", "port", "bed"]; for k in l: F.flip(k)
	ok(F.all() == l and not F.flip("door") and F.of("door") == -1, "no more than nine"); F.put(0, "nothing"); F.put(0, "hub"); F.put(12, "door"); ok(F.all() == l, "only what can be built, and only on nine keys")
	for x in [null, 7, "belt1", {}, [1, null, ["a"], "gone", "hub", "wall", "wall"] + range(20)]: Settings.profile.favourites = x; ok(F.all().size() == 9 and F.all().filter(func(k): return k != "") == (["wall"] if x is Array else []), "a file with nonsense: %s" % [x])
	var may := func(k): return k != "belt1"
	var kinds := Data.BUILDINGS.keys().filter(F.known); ok(F.search(kinds, " STREAM ", may) == ["belt1", "belt2", "belt3"] and F.search(kinds, "eam", may) == ["belt2", "belt3", "belt1"], "the name that begins with it comes first: %s" % [F.search(kinds, "stream", may)])
	ok(F.search(kinds, "gear", may) == ["smelter", "assembler"] and "smelter" in F.search(kinds, "glass", may) and "miner" in F.search(kinds, "ore", may), "a good leads to its machine"); ok(F.search(kinds, "xyz", may).is_empty() and F.matches("wall", " ") == -1, "nothing for nothing"); Settings.profile.favourites = was; await frames(1)
func _hover(at: Vector2, press := 0) -> void:
	var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
	if press: for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = press as MouseButton; e.pressed = down; e.position = at; e.global_position = at; get_viewport().push_input(e, true)
## Without the guide: its next step makes the window anew, whenever that comes.
func test_build_search() -> void:
	var was: Variant = Settings.profile.favourites; Settings.profile.favourites = []; var on := Pad.on; Pad.on = false; var guide: bool = Settings.v.guide; Settings.v.guide = false; var w := world(true); await frames(3); var h = w.hud; var p := w.player; p.control = true; h._state(); await frames(40); h.open("build"); await seconds(0.8); var s: Favourites = h.open_shelf(); var win: Control = h.win
	ok(s._say.text != "" and s._tab.visible and s._cards.is_empty(), "it says how, and no card is made for nothing"); _tap_key(KEY_SLASH); _tap_key(KEY_SLASH, false); ok(s.edit.is_editing() and s.edit.text == "", "ready to type")
	s.edit.text = "gran"; s.look("gran"); await frames(20); ok(s.list == ["silo"] and s._cards.keys() == ["silo"] and s.found.visible and not s._tab.visible and h.win == win, "one card, in the same window: %s" % [s.list]); var card: Control = s._cards.silo
	s.look("wa"); await frames(20); ok(s.list[0] == "panel" and not card.visible and s.found.get_child(0) == s._cards.panel, "the best first: %s" % [s.list]); s.look("gran"); await frames(2); ok(s._cards.silo == card and card.visible, "kept, not made again"); s.look("zzz"); ok(s._none.visible, "nothing is called that")
	s.edit.text = "gran"; s.look("gran"); await frames(3); _hover(card.get_global_rect().get_center()); await frames(1); ok(s.pointed() == "silo", "points at it: %s" % get_viewport().gui_get_hovered_control()); _tap_key(KEY_5); _tap_key(KEY_5, false); ok(Favourites.at(4) == "silo" and s.edit.text == "gran", "a digit in the field keeps what is pointed at"); await frames(35); ok(s._say.text == "" and not s._slots[4].disabled and s._slots[4].tooltip_text == "Granary", "it is in the row")
	_hover(card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT); ok(Favourites.of("silo") == -1, "right click lets go"); _hover(card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT); ok(Favourites.of("silo") == 0, "and takes the first free one"); card.get_meta("mark").call(); ok(not Favourites.some(), "the mark of a card")
	s.edit.text = "gran"; s.type(); h.rebuild(); h.kept.clear(); h.cur.key = "old"; h._state(); await seconds(0.4); s = h.open_shelf(); ok(h.win != win and s.edit.text == "gran" and s.edit.is_editing() and s.list == ["silo"], "made anew under your hands"); s.edit.text_submitted.emit("gran"); ok(h.win == null and p.builder.build == "silo", "Enter takes it: " + p.builder.build); p.builder.set_build(""); Favourites.put(0, "wall"); Favourites.put(1, "smelter"); h.open("build"); await frames(3); s = h.open_shelf(); ok(s.edit.text == "" and s._tab.visible, "opened again it is empty")
	_hover(Vector2(2, 2)); _tap_key(KEY_2); _tap_key(KEY_2, false); ok(h.win == null and p.builder.build == "smelter", "its number builds it: " + p.builder.build); p.control = true; p.weapon = 2; _tap_key(KEY_1); _tap_key(KEY_1, false); ok(p.builder.build == "wall" and p.weapon == 2, "and the next, while placing"); _tap_key(KEY_3); _tap_key(KEY_3, false); ok(p.weapon == 0, "a free number is what it was"); h._hint(); ok("{favourite}" in h.hint.text, "told while placing")
	p.builder.set_build(""); _tap_key(KEY_1); _tap_key(KEY_1, false); ok(p.weapon == 1 and p.builder.build == "", "with nothing in hand it is the sword"); w.st.techs = []; w.st.gifts = {}; Favourites.put(2, "silo"); p.builder.set_build("wall"); _tap_key(KEY_3); _tap_key(KEY_3, false); ok(p.builder.build == "wall", "not what nobody has learnt")
	h.open("build"); await frames(40); Pad.on = true; await frames(3); Pad.focus(h.win.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("building", "") == "shack")[0]); Pad._menu("y"); ok(Favourites.at(3) == "shack", "Y on a controller: %s" % [Favourites.all()]); ok("{y}" in Pad.view._says(h.win), "and it is told"); Pad._menu("y"); ok(Favourites.of("shack") == -1, "out again")
	Pad.on = on; h.close(); await frames(1); Settings.profile.favourites = was; Settings.v.guide = guide; leave(w)
## Research, market and stores have the field of the build menu: it narrows what is shown, also what comes later, and typing is typing.
func test_search_lists() -> void:
	var on := Pad.on; Pad.on = false; var guide: bool = Settings.v.guide; Settings.v.guide = false; var w := world(true); await frames(3); var h = w.hud; var s: Sim = Net.sim; s.fac.add("mast", Vector2i(60, 60), 0)
	var tell := func() -> void: w.st = s.views.slow_state().duplicate(true); h._state(); await frames(3)
	s.level = 3; s.techs = {}; s.storage = {}; s.credits = 0.0; s.goals = []; await tell.call()
	var type_ := func(t: String) -> void: for c in t: for down in [true, false]: var event := InputEventKey.new(); event.unicode = c.unicode_at(0) if down else 0; event.physical_keycode = OS.find_keycode_from_string(c.to_upper()); event.keycode = event.physical_keycode; event.pressed = down; Input.parse_input_event(event); Input.flush_buffered_events()
	var shown := func() -> Array: return h.win.find_children("*", "PanelContainer", true, false).filter(func(c): return c.has_meta("find") and c.is_visible_in_tree()).map(func(c): return c.get_meta("find")[0][0])
	var none := func() -> String: var row: Search = h._field().get_parent(); return row.none.text if row.none.visible else ""
	var caps := func() -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	h.open("research"); await seconds(0.5); var all: int = shown.call().size(); var e: LineEdit = h._field(); ok(e != null and e.text == "" and all > 20 and none.call() == "", "a field, and all of them: %d" % all)
	_tap_key(KEY_SLASH); _tap_key(KEY_SLASH, false); ok(e.is_editing() and e.text == "" and h.tab == "research", "/ goes into it"); var win: Control = h.win
	type_.call("granary"); await frames(3); var by: String = Data.TECHS[Data.BUILDINGS.silo.tech].name; ok(e.text == "granary" and h.win == win and h.tab == "research" and by in shown.call() and shown.call().size() < 4, "found by what it teaches to build, and no key of the game: %s %s" % [e.text, shown.call()])
	ok(not Data.PROPHECIES[5].title in caps.call() or Data.TECHS[Data.BUILDINGS.silo.tech].level == 5, "headings without a hit are gone")
	_tap_key(KEY_ESCAPE); _tap_key(KEY_ESCAPE, false); await frames(2); ok(h.win == win and e.text == "" and shown.call().size() == all, "Escape empties first")
	type_.call("zzzz"); await frames(2); ok(shown.call().is_empty() and none.call() == "Nothing found", "%s" % none.call()); Search.wipe(e)
	var q: Search = e.get_parent(); q.pay.flip(); await frames(2); ok(shown.call().is_empty() and none.call() == "Nothing you can pay for yet", "with empty stores: %s" % [shown.call()])
	var k: String = Data.TECHS.keys().filter(func(t): return Data.TECHS[t].level == 1)[0]; s.storage = w.tech_items(k).duplicate(); s.credits = w.tech_cost(k); await tell.call(); var can: Array = shown.call(); ok(Data.TECHS[k].name in can and can.size() < all and none.call() == "", "what the stores pay for: %s" % [can])
	for t in Data.TECHS: if Data.TECHS[t].name in can: ok(w.cant_afford(w.tech_items(t)) == "" and w.st.credits >= w.tech_cost(t) and Data.TECHS[t].level <= 3, t + " can be paid")
	e.text = "zzzz"; e.text_changed.emit("zzzz"); ok(none.call() == "Nothing found", "no such name: %s" % none.call()); Search.wipe(e); ok(not q.pay.on and shown.call().size() == all, "Escape ends the filter too")
	q.pay.flip(); Search.type_in(e); type_.call("a"); var had: Array = shown.call(); h.kept.clear(); h.cur.key = "old"; await tell.call(); await seconds(0.5); e = h._field(); q = e.get_parent(); ok(h.win != win and e.text == "a" and e.is_editing() and e.caret_column == 1 and q.pay.on and shown.call() == had, "made anew under your hands: %s %s" % [e.text, shown.call()])
	h.close(); await frames(2); h.open("research"); ok(h._field().text == "" and not h._field().get_parent().pay.on, "gone with the window"); h._field().text = "granary"; Search.go_on(h._field(), ["granary", false, 0, false]); await seconds(0.6); ok(by in shown.call() and shown.call().size() < 4, "rows that come later obey: %s" % [shown.call()]); h.close()
	w.feature("callings").mine = ["scribe", {scribe = 400.0}, 0.0]; s.storage = w.tech_items(k).duplicate(); s.credits = w.learn_cost(k); await tell.call(); h.open("research"); await seconds(0.5); h._field().get_parent().pay.flip(); await frames(2)
	ok(w.learn_cost(k) < w.tech_cost(k) and Data.TECHS[k].name in shown.call(), "a scribe pays less, and the list knows: %s" % [shown.call()]); w.feature("callings").mine = ["", {}, 0.0]; h.close()
	s.storage = {plate = 40, gear = 5, wire = 3}; await tell.call(); h.open("market"); h.pages.market.tab = 0; h.rebuild(); await seconds(0.5); e = h._field(); var held: Array = shown.call(); ok(held.size() == 3, "what you have: %s" % [held])
	while not h.cur.jobs.is_empty(): await frames(1)
	e.text = "iron"; e.text_changed.emit("iron"); ok(shown.call() == ["Iron plate"], "no ore that you have none of: %s" % [shown.call()]); e.text = "ore"; e.text_changed.emit("ore"); ok(shown.call().is_empty() and none.call() == "None in your stores", "there is such a thing: %s" % none.call()); e.text = "zzz"; e.text_changed.emit("zzz"); ok(none.call() == "Nothing found", "%s" % none.call()); e.text = "iron"; e.text_changed.emit("iron"); await tell.call(); ok(shown.call() == ["Iron plate"], "and it stays so")
	h.pages.market.tab = 4; h.rebuild(); await seconds(0.5); e = h._field(); ok(e.text == "" and shown.call().size() == Data.BUYABLE.size(), "another page, an empty field: %s" % [shown.call()]); e.text = "gl"; e.text_changed.emit("gl"); ok(shown.call() == ["Glass"], "buy parts: %s" % [shown.call()])
	h.pages.market.tab = 0; h.rebuild(); await seconds(0.3); ok(h._field().text == "" and shown.call() == held, "and back, empty: %s" % [shown.call()]); h.pages.market.tab = 2; h.rebuild(); await seconds(0.3); ok(h._field() == null, "contracts have none"); h.close()
	h.pages.stores.tab = 0; h.open("stores"); await seconds(0.5); e = h._field(); e.text = "gear"; e.text_changed.emit("gear"); ok(shown.call() == ["Gearset"], "stores: %s" % [shown.call()])
	h.pages.stores.tab = 2; h.rebuild(); await seconds(0.5); e = h._field(); ok(e != null and e.text == "" and shown.call().size() == 3, "marks: %s" % [shown.call()]); e.text = "wire"; e.text_changed.emit("wire"); ok(shown.call() == ["Copper wire"], "one of them: %s" % [shown.call()])
	h.pages.stores.tab = 1; h.rebuild(); await seconds(0.3); ok(h._field() != null, "the ledger has one"); h.pages.stores.tab = 3; h.rebuild(); await seconds(0.3); ok(h.win != null and h._field() == null, "not what stands still"); _tap_key(KEY_SLASH); _tap_key(KEY_SLASH, false); ok(h.tab == "build" and h._field().is_editing(), "there / opens the build menu as ever"); h.close()
	Pad.on = true; h.pages.stores.tab = 0; h.open("stores"); await seconds(0.5); e = h._field(); Pad.focus(e); Pad._press(); ok(Pad.view.board.visible and Pad.view.edit == e, "letters for a controller"); for c in "gear": Pad.view._put(c)
	ok(e.text == "gear" and shown.call() == ["Gearset"], "they narrow: %s" % [shown.call()])
	win = h.win; s.storage = {}; h.cur.key = "old"; h.kept.clear(); await tell.call(); await seconds(0.3); ok(h.win == win and Pad.view.edit == e, "not made anew while they are up"); Pad.view.shut(true); await seconds(0.5); ok(h.win != win and h._field().text == "gear", "and after, with what was typed")
	Pad.on = on; h.close(); Settings.v.guide = guide; h.pages.stores.tab = 0; leave(w)
## The picture of a good says its name wherever it is, and does not stand in the way of the button under it.
func test_chip_name() -> void:
	var on := Pad.on; Pad.on = false; var hits := []; var b := UI.button("", func(): hits.append(1)); b.size = Vector2(80, 80); var top := CanvasLayer.new(); top.layer = 99; add_child(top); top.add_child(b); var row := UI.h(4); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.set_anchors_preset(Control.PRESET_FULL_RECT); b.add_child(row); var c := UI.Chip.make("gear", 40); row.add_child(c); await frames(3)
	_hover(c.get_global_rect().get_center()); await frames(1); ok(get_viewport().gui_get_hovered_control() == c and UI.Chip.under(get_viewport()) == "gear" and c.get_tooltip() == "Gearset", "it says what it is: %s" % get_viewport().gui_get_hovered_control()); ok(b.is_hovered(), "the button lights up as well")
	_hover(c.get_global_rect().get_center(), MOUSE_BUTTON_LEFT); await frames(1); ok(hits.size() == 1, "the click goes through"); c.item = "wire"; ok(c.tooltip_text == "Copper wire", "another good, another name"); top.queue_free(); Pad.on = on; await frames(1)
## The book of recipes: opened on a good from another window, by click, by typing, and what it says when machines get faster.
func test_recipes_page() -> void:
	var w := world(true); await frames(3); var h = w.hud; var f = w.feature("recipes"); f.ask("elixir"); await frames(6); var row: Control = f._rows.elixir; ok(h.tab == "recipes" and f._list.get_global_rect().grow(1.0).encloses(row.get_global_rect()), "opens on it, and the list shows it: %s in %s" % [row.get_global_rect(), f._list.get_global_rect()])
	var says := func() -> Array: return f._sums.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	var win: Control = h.win; f._rows.plate.pressed.emit(); await frames(4); ok(f.item == "plate" and h.win == win and f.amount == "30" and "1 Refiner's fire" in says.call() and "10 kW" in says.call(), "a click leads there: %s" % [says.call()])
	var e: LineEdit = f._page.find_children("*", "LineEdit", true, false).filter(func(q): return q.is_visible_in_tree())[0]; e.text = "90,0"; e.text_changed.emit("90,0"); await frames(2); ok("3 Refiner's fire" in says.call() and "3 Ore miner" in says.call() and "30 kW" in says.call() and is_instance_valid(e) and e.is_visible_in_tree(), "typed, and the field stays: %s" % [says.call()])
	e.text_changed.emit("x"); await frames(2); ok(says.call().is_empty(), "nothing for nonsense"); e.text_changed.emit("90"); w.st.psalms = {labour = 10}; w.st.techs = w.st.techs.duplicate(); var fast: float = Data.psalm(w.st.psalms, "labour"); for q in h.live: q.call()
	await frames(2); ok("%d Refiner's fire" % ceili(3.0 / fast - 0.0001) in says.call(), "faster machines, fewer of them (%s): %s" % [fast, says.call()]); f.ask("shroud"); await frames(3); w.st.psalms = {labour = 20}; for q in h.live: q.call()
	ok(f._page.find_children("*", "LineEdit", true, false).filter(func(q): return q.is_visible_in_tree()).is_empty() and f._page.find_children("*", "Label", true, false).any(func(l): return "duelist" in l.text), "what the fallen leave is not reckoned"); f.ask("motor"); await frames(3); ok(f.item == "motor" and h.win == win, "another good in the open book"); f.ask(); ok(h.win == null, "and closed"); leave(w)
## The wiki in its window: every page fits, links and the way back, a search that leads to the place, spoilers only when asked for.
func test_wiki_window() -> void:
	var was := WikiView.here; WikiView.here = ["getting-started", "", ""]; WikiView.past = []; var w := world(); await frames(3); var h = w.hud; var f = w.feature("wiki"); f.command("wiki"); await frames(2); var v: WikiView = f.view; ok(h.tab == "wiki" and v._name.text == "Getting started", "the key opens it")
	var made := func(times := 6) -> void:
		while v._jobs: v._jobs.pop_front().call()
		await frames(times)
	for g in Wiki.groups():
		for id: String in g[1]: v.go(id); await made.call(2); ok(v._name.text == Wiki.page(id).title and v._body.get_combined_minimum_size().x <= WikiView.PAGE + 0.5 and v._lower.get_child_count() > 3, "%s fits: %s" % [id, v._body.get_combined_minimum_size()])
	v.go("combat"); await made.call(); v._follow("factory.md#power"); await made.call(); var sees := func(t: String) -> bool: return v._body.find_children("*", "Label", true, false).any(func(l): return l.text == t and v._page.get_global_rect().encloses(l.get_global_rect()))
	ok(v._name.text == "Factory" and sees.call("Power") and v._body.modulate.a == 1.0, "a link leads to the heading"); v.back(); await made.call(); ok(v._name.text == "Combat", "and back")
	v.go("buildings", "faith", "Palm catapult"); var tick := 0; while not v._seen and tick < 200: tick += 1; await frames(1)
	var line: Control = v._to; var y := line.global_position.y; ok(v._jobs.size() > 0 and v._page.get_global_rect().encloses(line.get_global_rect()), "the row shows before the page is complete"); while v._jobs or v._wait: await frames(1); ok(absf(line.global_position.y - y) < 1.5, "nothing moves while the page grows above: %s" % [line.global_position.y - y])
	await frames(3); ok(absf(line.global_position.y - y) < 1.5 and v._upper.get_parent() == v._body and v._page.scroll_vertical > 3000, "nor after: %s %s" % [line.global_position.y - y, v._page.scroll_vertical])
	v._look("whelk pump glass"); ok(not v._side.get_children().is_empty() and v._side.get_child(0) is Button, "found"); v._first(); await made.call(); ok(v._page.scroll_vertical > 0 or WikiView.here[1] == "", "its place: %s" % [WikiView.here]); v._look("xyzzy"); ok(v._side.get_child(0) is Label, "nothing for nonsense"); v._look(""); ok(v._rows.has("factory"), "the list is back")
	v.go("forbidden-fruit"); await made.call(); var count := v._lower.get_child_count(); var b: Button = v._lower.get_children().filter(func(q): return q is Button)[0]; b.pressed.emit(); await made.call(); ok(v._lower.get_child_count() > count, "a spoiler opens when pressed")
	f.command("wiki"); ok(h.win == null, "the key closes it"); WikiView.here = was; leave(w)
## The key opens the page on what is before you.
func test_wiki_subject() -> void:
	var was := WikiView.here; var w := world(true); await frames(3); var h = w.hud; var f = w.feature("wiki"); var p := w.player
	p.builder.build = "splitter"; ok(f.subject()[1].begins_with("parting"), "in hand: %s" % [f.subject()]); p.builder.build = ""
	p.target = {b = w.fac.all.values()[0], text = ""}; ok(f.subject() == Wiki.about("building", w.fac.all.values()[0].type), "looked at"); p.target = {}
	h.open("research"); ok(f.subject()[0] == "research", "a window"); h.pages.stores.tab = 1; h.open("stores"); ok(f.subject() == ["factory", "the-ledger", ""], "and its page: %s" % [f.subject()]); h.pages.stores.tab = 0; ok(f.TABS.stores.size() == h.pages.stores.STORES.size(), "every page of the stores has its heading")
	h.open("market"); f.command("wiki"); await frames(3); ok(h.tab == "wiki" and WikiView.here[0] == "trade", "it opens there"); h.close()
	for k: String in Data.BUILDINGS: ok(not Wiki.page(Wiki.about("building", k)[0]).is_empty(), "a page for %s" % k)
	for q in [["worm", ""], ["worm", "old"], ["enemy", "gunner"], ["harvester", ""], ["harvester", "behemoth"], ["dove", ""], ["wreck", ""]]: w.ents.view[-7] = {id = -7, kind = q[0], sub = q[1]}; ok(not f._thing(-7).is_empty(), "a page for %s" % [q])
	w.ents.view.erase(-7); WikiView.here = was; leave(w)

## A world that is over goes out of memory. One that goes on, as when the site gives us one that we had, does not.
func test_worlds_end() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var was: WeakRef = weakref(Net.sim); Net.sim.tick(); Net.stop(false); await frames(2); ok(was.get_ref() == null, "the first is gone once it has been left")
	Net.host({seed = 6, crew = 0, name = "unit"}, false); var s: Sim = Net.sim; var parts := s.parts.size(); ok(Net.host({sim = s, file = "worlds_end", name = "unit", seed = 6}, false) == "" and Net.sim == s, "the same again"); await frames(2); ok(parts > 0 and s.parts.size() == parts, "and it goes on: %d of %d parts" % [s.parts.size(), parts]); s = null
	Net.stop(false); await frames(2)
