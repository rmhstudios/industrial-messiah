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
	var u := Newer.new(); var was = m.update; check("--update makes one for pictures", was != null and was.state == "coming" and m.menu.note.text == "0.9.0 is on its way, 43%"); m.update = u; await seconds(0.1); check("nothing newer: not a word of it", m.menu.note.text == "" and not m.menu.later.visible)
	u.version = "0.10.0"; u.state = "coming"; u.share = 0.071; await seconds(0.1); check("on its way: %s" % m.menu.note.text, m.menu.note.text == "0.10.0 is on its way, 7%" and not m.menu.later.visible); m.menu.go("credits", false); await seconds(0.1); check("only on the first page", m.menu.note.text == ""); m.menu.go("home", false)
	m.menu.notice("No answer"); u.share = 0.5; await seconds(0.1); check("it takes no other word away", m.menu.note.text == "No answer"); var panel = m.menu.panel; Pad._switch(true); m.menu.go("home", false); await seconds(0.5); check("the hint of a controller leaves it free", m.menu.note.text.begins_with("0.10.0") and Pad.view.bar.visible and m.menu.note.global_position.y + 24.0 < Pad.view.bar.position.y); m.menu.notice("No answer"); panel = m.menu.panel; Pad._focus(Pad._targets(panel).filter(func(c): return c.text == "Settings")[0]); var at: Vector2 = Pad.at.global_position; u.state = "ready"; await seconds(0.1); check("nothing moves under the mouse", Pad.at.global_position == at)
	check("the highlight stays where it was", Pad.at.text == "Settings"); Pad._go("down"); check("and a controller reaches it", Pad.at == m.menu.later); Pad._switch(false)
	check("ready: %s" % m.menu.later.text, m.menu.later.is_visible_in_tree() and m.menu.later.text == "Update to 0.10.0" and m.menu.note.text == "No answer" and m.menu.panel == panel); m.menu.later.pressed.emit(); check("and one word away", u.did == "restart")
	m.menu.go("home", false); check("it is there as soon as the page is", m.menu.later.visible); await seconds(0.1); check("on its way no more", m.menu.note.text == ""); await fits(m.menu); u.state = "byhand"; await seconds(0.1); check("by hand: %s" % m.menu.later.text, m.menu.later.text == "Get 0.10.0"); m.menu.later.pressed.emit(); check("opens the page", u.did == "page"); await fits(m.menu)
	u.state = "coming"; u.share = 1.0; await seconds(0.1); check("the word goes again", not m.menu.later.visible); await fits(m.menu); u.state = ""; await seconds(0.1); check("and the note", m.menu.note.text == ""); m.update = null; u.free(); await seconds(0.1); was.queue_free()
func fits(menu) -> void:
	var wi := get_window(); var had := [wi.content_scale_factor, wi.content_scale_aspect, wi.content_scale_size]; wi.content_scale_factor = 1.0; wi.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE   # as Director._ui does it
	if Saves.list().is_empty(): for q in ["Continue"]: menu.row.add_child(menu._word(q, func(): pass, 42))   # the page is at its fullest with a save
	for z: Vector2i in [Vector2i(1600, 900), Vector2i(1600, 1000), Vector2i(2150, 900), Vector2i(1333, 750), Vector2i(1143, 643), Vector2i(1000, 562), Vector2i(2286, 1286)]:
		wi.content_scale_size = z; await seconds(0.1); check("the size took: %s" % menu.root.size, Vector2i(menu.root.size) == z); var all := Rect2(Vector2.ZERO, menu.root.size); var low: Rect2 = menu.note.get_global_rect(); var wide: float = menu.note.get_theme_font("font").get_string_size(menu.note.text, 0, -1, 16).x; low = Rect2(low.get_center().x - wide * 0.5, low.position.y, wide, low.size.y)
		var l := Pad._targets(menu.panel); for c: Control in l:
			var r := c.get_global_rect(); check("%s: %s is cut off, %s" % [z, c.text, r], all.encloses(r)); check("%s: %s is under the note" % [z, c.text], wide == 0.0 or not low.intersects(r))
			for d: Control in l: if d != c: check("%s: %s over %s" % [z, c.text, d.text], not r.grow(-1.0).intersects(d.get_global_rect()))
	menu.go("home", false); wi.content_scale_factor = had[0]; wi.content_scale_aspect = had[1]; wi.content_scale_size = had[2]; await seconds(0.1)
## The pages of worlds, through every answer the site can give, and in every size.
func texts(m) -> Array: return m.panel.find_children("*", "", true, false).filter(func(c): return (c is Label or c is Button) and c.is_visible_in_tree()).map(said)
## An icon alone says what it does when a hand rests on it.
static func said(c: Control) -> String: return c.text if c.text != "" else c.tooltip_text
func press(m, t: String) -> bool:
	var l: Array = m.panel.find_children("*", "Button", true, false).filter(func(b): return said(b) == t and not b.disabled); if l.is_empty(): check("there is no button %s on %s: %s" % [t, m.page, texts(m)], false); return false
	l[0].pressed.emit(); await seconds(0.1); return true
func worlds(m) -> void:
	m.lan.close(); m.found = {}   # what other games on this network play makes its pages longer
	var s = load("res://tests/site_double.gd").new(); var was := [m.me, m.there]; m.me.changed.disconnect(m._someone); m.me = s; m.there = s; s.changed.connect(m._someone); m.go("worlds", false)
	check("whoever is not signed in is not asked anything else", "Sign in with RMH Studios" in texts(m) and "Address" in texts(m) and not "New world" in texts(m) and s.did.is_empty()); await room(m); await pic("worlds_out")
	await press(m, "Sign in with RMH Studios"); check("on in the browser", s.did == [["sign_in"]] and "Go on in your browser" in texts(m)); await room(m); await pic("worlds_asking"); await press(m, "Cancel"); check("back again", "Sign in with RMH Studios" in texts(m)); s.be("out", "RMH Studios does not answer"); check("it says why not", m.note.text == "RMH Studios does not answer")
	s.did.clear(); s.be("in"); await seconds(0.1); check("who is in sees their worlds: %s" % [texts(m)], s.did == [["mine"]] and "The Long River" in texts(m) and "3 of 8" in texts(m) and "KQ7M-2XHD" not in texts(m)); check("a lock where there is a password", m.panel.find_children("*", "", true, false).filter(func(c): return c is UI.Lock).size() == 2); await room(m); await pic("worlds")
	s.did.clear(); await press(m, "Everybody's"); check("the others: %s" % [s.did], s.did == [["list", "", ""]] and "Bethel 3" in texts(m) and not "Manage" in texts(m)); await room(m); await pic("worlds_all"); await press(m, "More"); check("and more", s.did[-1] == ["list", "", "x"] and texts(m).count("Bethel 3") == 2 and not "More" in texts(m))
	var e: LineEdit = m.panel.find_children("*", "LineEdit", true, false).filter(func(x): return x.placeholder_text == "Search")[0]; e.text = "beth"; e.text_changed.emit("beth"); await seconds(0.6); check("a search waits until the fingers rest: %s" % [s.did], s.did[-1] == ["list", "beth", ""] and is_instance_valid(e) and e.is_inside_tree())
	m.code = "nonsense"; m._by_code(); check("no code in it", m.note.text != "" and s.did[-1][0] == "list"); s.fail = {enter = {error = "This world has a password", code = "password_needed"}}; m.code = " https://example.test/kq7m-2xhd "; await press(m, "Join"); check("a link will do, and then the password is asked for", s.did[-1] == ["enter", {code = "KQ7M-2XHD"}] and m.page == "knock" and m.note.text == ""); await room(m); await pic("worlds_password")
	s.fail = {enter = {error = "Wrong password", code = "wrong_password"}}; m.secret = "psst"; await press(m, "Join"); check("it goes along: %s" % [s.did[-1]], s.did[-1] == ["enter", {code = "KQ7M-2XHD", password = "psst"}]); check("wrong: once more", m.page == "knock" and m.note.text == "Wrong password" and m.secret == "")
	s.fail = {enter = {error = "This world is full", code = "full"}}; m.pad_back(); check("back leads to the worlds", m.page == "worlds"); await seconds(0.1); m.tab = 0; m.go("worlds", false); await seconds(0.1); m._enter({id = "w1", name = "x"}); await seconds(0.1); check("full: it says so and stays", m.page == "worlds" and m.note.text == "This world is full"); s.busy = "Looking for the way in"; await seconds(0.1); check("it says what is under way", m.note.text == s.busy); m.note.text = s.busy; s.did.clear(); m._enter({id = "w2"}); check("one thing at a time", s.did.is_empty()); s.busy = ""; await seconds(0.1); check("and no longer than that", m.note.text == ""); s.fail = {}
	await press(m, "New world"); m.made.name = "Eden"; await press(m, "Everybody"); m.made.password = "p"; await room(m); await pic("worlds_new"); s.did.clear(); await press(m, "Go"); check("made, and in: %s" % [s.did], s.did.slice(0, 2) == [["create", "Eden", "public", "p", ""], ["enter", {id = "w9"}]])
	m.go("worlds", false); await seconds(0.1); s.did.clear(); await press(m, "Manage"); check("the page of one's own world", m.page == "own" and "KQ7M-2XHD" in texts(m)); await room(m); await pic("worlds_own"); await press(m, "Copy link"); check("copied", m.note.text == "Link copied"); await press(m, "New code"); await press(m, "Anyone with the code"); await press(m, "Remove password"); m.made = {name = "Kidron", password = "new"}; await press(m, "Save"); check("every wish arrives: %s" % [s.did], s.did == [["change", "w1", {newCode = true}], ["change", "w1", {visibility = "unlisted"}], ["change", "w1", {password = null}], ["change", "w1", {name = "Kidron", password = "new"}]]); check("and is confirmed", m.note.text == "Saved" and m.made.password == "")
	m._download_to("/a/River.sav"); await seconds(0.1); check("downloaded: %s" % [s.did], s.did[-1] == ["download", "w1", "/a/River.sav"] and m.note.text == "Downloaded" and "Download" in texts(m)); await press(m, "Save a copy"); check("a copy: %s" % m.note.text, s.did[-1] == ["keep_copy", "w1"] and m.note.text.ends_with("Garden")); await press(m, "Earlier saves"); check("earlier saves", s.did[-1] == ["saves", "w1"] and texts(m).count("Restore") == 10); await room(m); await pic("worlds_saves"); s.fail = {restore = {error = "Somebody is in it", code = "bad_input"}}; await press(m, "Restore"); check("it asks before", m.page == "back" and s.did[-1][0] == "saves"); await room(m); await pic("worlds_restore"); await press(m, "Restore"); check("not while somebody is in", m.page == "back" and m.note.text == "Somebody is in it"); s.fail = {}; await press(m, "Restore"); check("gone back", s.did[-1] == ["restore", "w1", "s0"] and m.page == "own")
	await press(m, "Delete"); check("it asks before", m.page == "drop" and s.did[-1][0] == "restore"); await room(m); await pic("worlds_delete"); await press(m, "Delete"); await seconds(0.1); check("gone", ["remove", "w1"] in s.did and m.page == "worlds" and not "The Long River" in texts(m)); m._shelf.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("what", "") == "change w3")[0].pressed.emit(); await seconds(0.1); check("somebody else's: only what a guest can do: %s" % [texts(m)], m.page == "own" and "AAAA-BBBB" in texts(m) and "Download" in texts(m) and "Save a copy" in texts(m) and not ["New code", "Earlier saves", "Delete", "Save"].any(func(t): return t in texts(m))); await room(m); await pic("worlds_guest"); await press(m, "Remove"); check("it asks, and says that nothing is deleted", m.page == "leave" and ["forget", "w3"] not in s.did); await room(m); await pic("worlds_leave"); await press(m, "Remove from list"); check("and off the list", ["forget", "w3"] in s.did and m.page == "worlds")
	s.fail = {mine = {error = "RMH Studios does not answer", code = ""}}; m.go("worlds", false); await seconds(0.1); check("the site is away: %s" % m.note.text, m.note.text == "RMH Studios does not answer"); s.fail = {}; await press(m, "By address"); check("the way without the site", "Connect" in texts(m)); await room(m); await pic("worlds_address"); m.pad_back(); await seconds(0.1); await press(m, "Sign out"); check("signed out", s.did[-1] == ["sign_out"] and "Sign in with RMH Studios" in texts(m))
	s.changed.disconnect(m._someone); m.me = was[0]; m.there = was[1]; m.me.changed.connect(m._someone); m._got = {}; m.tab = 0; m.go("home", false); await seconds(0.1)
## Something went wrong: the word of it after a game that broke off, and the page that makes a report.
func problem(m) -> void:
	var asked: bool = Settings.profile.asked; Settings.profile.asked = false; Report.broke = {line = "0.6.4 of 0123abcde, 2027-01-01T00:00:00 UTC, Windows 10.0.19045, AMD Ryzen 5 3600, 12 cores, 16 GB"}; m.tell(); await seconds(0.1)
	check("asked whether crash reports may be sent: %s" % [texts(m)], m.page == "broke" and "No" in texts(m) and "Send" in texts(m) and not Settings.v.crashes); await room(m); await pic("ask"); await press(m, "Show it"); await seconds(0.3); check("all of it can be read: %s" % [texts(m)], m.page == "crash" and texts(m).any(func(t): return "0123abcde" in t and "AMD Ryzen 5 3600" in t)); await room(m); await pic("crash")
	await press(m, "Back"); check("the question is still there", m.page == "broke" and "Send" in texts(m)); await press(m, "No"); check("no is no", m.page == "home" and not Settings.v.crashes and Settings.profile.asked)
	Settings.profile.asked = false; Report.broke = {line = "x"}; m.tell(); await seconds(0.1); await press(m, "Send"); check("and yes is yes", m.page == "home" and Settings.v.crashes); Settings.v.crashes = false
	Report.broke = {line = "no such game"}; m.tell(); await seconds(0.1); check("it is told once", Report.broke.is_empty() and "Report it" in texts(m)); await room(m); await pic("broke"); await press(m, "Report it"); await seconds(0.5)
	check("all of it can be read before: %s" % [texts(m)], m.page == "report" and texts(m).any(func(t): return "no such game" in t and "no log of it is left" in t) and texts(m).any(func(t): return "GitHub is public" in t)); await room(m); await pic("report"); m.go("home", false); await seconds(0.1); Settings.profile.asked = asked
## Your own worlds, here and on the account, in every state they can be in.
func own_worlds(m) -> void:
	var s = load("res://tests/site_double.gd").new(); var k = load("res://tests/cloud_double.gd").new(); var was := [m.me, m.safe]; m.me.changed.disconnect(m._someone); m.safe.changed.disconnect(m._moved); m.me = s; m.safe = k; s.changed.connect(m._someone); k.changed.connect(m._moved)
	m.go("home", false); await press(m, "Continue"); check("there is something to go on with, also when it is only on the account", m.page == "continue"); k.up = false; m.go("continue", false); await seconds(0.1); check("signed out: what is here, and nothing about an account: %s" % [texts(m)], m.page == "continue" and "The Long River" in texts(m) and "Kidron" not in texts(m) and "Only on this computer" not in texts(m) and "Sign in with RMH Studios" in texts(m)); await room(m); await pic("own_out")
	await press(m, "Sign in with RMH Studios"); check("on in the browser", s.did == [["sign_in"]] and m.page == "continue" and "Go on in your browser" in texts(m)); await room(m); k.up = true; s.be("in"); await seconds(0.1); var t := texts(m)
	check("signed in: also what is only there: %s" % [t], "Kidron" in t and "4 on your account" in t and "Choose" in t and t.count("Go") == 5 and ["Only on this computer", "Only on your account", "Saved to your account", "Uploading", "Newer on your account", "Played on two computers"].all(func(w): return w in t) and "Sign in with RMH Studios" not in t); await room(m); await pic("own")
	k.fail = {fetch = {error = "The save was damaged on its way. Try again", code = "damaged"}}; await press(m, "Go"); check("it stays and says why: %s" % m.note.text, k.did == [["fetch", "The Long River"]] and m.page == "continue" and m.note.text.begins_with("The save was damaged") and Net.sim == null)
	var opt: OptionButton = m.panel.find_children("*", "OptionButton", true, false)[0]; var order := func() -> Array: return m._mine.get_children().map(func(r): return r.find_children("*", "Label", true, false)[0].text)
	for q in [[3, "Bethel"], [2, "Kidron"], [0, "The Long River"]]: opt.select(q[0]); opt.item_selected.emit(q[0]); await seconds(0.1); check("sorted by %s: %s" % [opt.text, order.call()], order.call()[0] == q[1])
	check("a picture where the save has one, the star where it has none", await until(func(): return m._mine.get_child(0).find_children("*", "TextureRect", true, false).any(func(q): return q.texture and q.texture.get_size() == Vector2(320, 180))) and not m._mine.get_child(4).find_children("*", "TextureRect", true, false).any(func(q): return q.texture and q.texture.get_size() == Vector2(320, 180))); check("and what is only there is asked for: %s" % [k.shown], k.shown == [["show", "Kidron"]])
	var cols: Array = m._mine.get_children().map(func(q): return q.get_children().map(func(x): return [x.position.x, x.size.x])); check("every column in one line: %s" % [cols], cols.all(func(q): return q == cols[0]))
	var drag := func(from: int, to: int) -> void: hold(m._mine, from); m._mine.follow(to * (84.0 + DragList.GAP) + 42.0, 0.016)
	drag.call(5, 1); check("in the hand it goes where the hand is, and the rest makes room", m._mine.held != null and order.call()[1] == "Kidron" and m._kept().sort == 0); k.changed.emit(); check("nothing takes it out of the hand", m._mine.held != null); if OS.has_environment("PICS"): m._mine._by_pad = true; await seconds(0.5); await pic("own_drag")
	m._mine.drop(); await seconds(0.1); check("put down, it is one's own order: %s" % [order.call()], order.call() == ["The Long River", "Kidron", "First Expedition", "W".repeat(60), "Bethel", "Shiloh"] and opt.text == "My order" and Settings.profile.worlds.order.size() == 6)
	drag.call(0, 9); m._mine.drop(); await seconds(0.1); check("not beyond the last", order.call()[5] == "The Long River"); drag.call(2, 0); m.pad_back(); await seconds(0.1); check("taken back: it lies where it lay", order.call()[2] == "W".repeat(60) and m.page == "continue"); hold(m._mine, 1, 3.0); check("a hand that trembles takes nothing", m._mine.held == null)
	var mouse := func(at: Vector2, down: int) -> void:
		var e: InputEventMouse = InputEventMouseMotion.new() if down < 0 else InputEventMouseButton.new(); e.position = get_viewport().get_screen_transform() * at; e.global_position = e.position; e.button_mask = MOUSE_BUTTON_MASK_LEFT if down != 0 else 0
		if down >= 0: e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down == 1
		Input.parse_input_event(e); await seconds(0.1)
	var spot := func(i: int) -> Vector2: return m._mine.get_child(i).get_global_rect().get_center() * Vector2(0.0, 1.0) + Vector2(m._mine.get_child(i).get_child(2).get_global_rect().get_center().x, 0.0)
	m._mine.get_parent().scroll_vertical = 0; await seconds(1.0); var top: Vector2 = spot.call(0); var low: Vector2 = spot.call(2); await mouse.call(top, 1); for i in 5: await mouse.call(top.lerp(low + Vector2(0, 8), (i + 1) / 5.0), -1)
	check("with a real mouse: it hangs from the hand", m._mine.held != null and m._mine.held.get_index() == 2); await mouse.call(low, 0); check("let go: %s" % [order.call()], order.call()[2] == "Kidron" and m._mine.held == null); drag.call(2, 0); m._mine.drop(); await seconds(0.3)
	var had: bool = Pad.on; Pad.on = true; var g: Button = m._mine.get_child(5).get_child(0); g.pressed.emit(); check("with a controller too", g.get_meta("carry").call(Vector2.UP) and g.get_meta("carry").call(Vector2.UP) and order.call()[3] == "The Long River"); g.pressed.emit(); await seconds(0.1); check("and down it goes: %s" % [order.call()], order.call()[3] == "The Long River" and m._mine.held == null and not m._mine.get_child(3).get_child(0).get_meta("carry").call(Vector2.UP)); Pad.on = had; await room(m); await pic("own_order")
	var e: LineEdit = m.panel.find_children("*", "LineEdit", true, false)[0]; e.text = "  beth"; e.text_changed.emit(e.text); await seconds(0.1); check("a search: %s" % [order.call()], order.call() == ["Bethel"] and is_instance_valid(e) and m._mine.fixed); k.changed.emit(); await seconds(0.1); check("it stays when something changes", order.call() == ["Bethel"] and e.is_inside_tree())
	e.text = "zz"; e.text_changed.emit("zz"); await seconds(0.1); check("none", "No world with that name" in texts(m)); e.text = ""; e.text_changed.emit(""); opt.select(0); opt.item_selected.emit(0); await seconds(0.1)
	k.did.clear(); m._take_in(PackedStringArray(["/a/one.sav"])); await seconds(0.1); check("a file: %s" % m.note.text, k.did == [["bring_in", "/a/one.sav"]] and m.note.text == "Imported as Bethany"); k.fail.bring_in = {error = "That is no save, or it is damaged", code = "damaged"}; m._take_in(PackedStringArray(["/a/one.sav", "/a/two.txt"])); await seconds(0.1); check("no save: %s" % m.note.text, m.note.text.begins_with("two.txt: That is no save") and m.page == "continue")
	k.busy = "Fetching the garden"; k.changed.emit(); await seconds(0.1); check("what is under way", m.note.text == "Fetching the garden"); k.did.clear(); await press(m, "Go"); check("one at a time", k.did.is_empty()); k.busy = ""; k.changed.emit(); await seconds(0.1); check("and it goes again: %s" % m.note.text, m.note.text != "Fetching the garden")
	k.fail = {fetch = {error = "x", code = "both"}, choose = {error = "No", code = "away"}}; await press(m, "Go"); check("found out just now: choose", m.page == "clash"); m.pad_back(); await seconds(0.1); check("back to the list", m.page == "continue"); await press(m, "Choose"); check("two of them: %s" % [texts(m)], m.page == "clash" and "This computer" in texts(m) and "The other one (Windows)" in texts(m) and texts(m).count("Choose") == 2); await room(m); await pic("own_clash")
	k.did.clear(); await press(m, "Choose"); check("ours first: %s" % [k.did], k.did == [["choose", "First Expedition", true]] and m.note.text == "No"); m.pad_back(); await seconds(0.1)
	await press(m, "More"); check("one world with all one can go back to: %s" % [texts(m)], m.page == "past" and "The Long River" in texts(m) and "Remove from account" in texts(m) and "Adam" in texts(m) and "48.2 km" in texts(m) and "2,247" in texts(m)); await room(m); await pic("own_players"); await press(m, "Earlier saves"); check("earlier ones", texts(m).count("Go") == 14); await room(m); await pic("own_more"); k.fail = {earlier = {error = "No", code = "away"}}; m._title = "Nod: \"East\""; k.did.clear(); await press(m, "Rename"); k.did = k.did.filter(func(d): return d[0] != "versions"); check("another name: %s" % [k.did], k.did == [["rename", "The Long River", "Nod: \"East\""]] and "Nod: \"East\"" in texts(m) and m.page == "past"); await press(m, "Rename"); check("the same name is none", k.did.size() == 1); m._title = "The Long River"; await press(m, "Rename")
	m._export_to("/a/River.sav"); await seconds(0.1); check("exported: %s" % [k.did], k.did[-1] == ["export", "The Long River", "/a/River.sav"] and m.note.text == "Exported"); await press(m, "Duplicate"); check("twice: %s" % m.note.text, k.did[-1] == ["twice", "The Long River"] and m.page == "continue" and m.note.text.ends_with("The Long River 2")); await press(m, "More")
	k.did.clear(); await press(m, "Go"); check("an earlier one: %s" % [k.did], k.did == [["earlier", "The Long River", 14]] and m.note.text == "No")
	await press(m, "Remove from account"); check("it asks before", m.page == "off" and ["take_off", "The Long River"] not in k.did); await room(m); await pic("own_off"); await press(m, "Remove from account"); check("off", ["take_off", "The Long River"] in k.did and m.page == "continue"); await press(m, "More"); check("and on again: %s" % [texts(m)], "Upload to account" in texts(m)); k.fail = {put = {error = "No room", code = "full"}}; await press(m, "Upload to account"); check("no room", m.note.text == "No room" and m.page == "past")
	k.fail = {}; await press(m, "Upload to account"); check("on", "Remove from account" in texts(m)); await press(m, "Delete"); check("it asks before", m.page == "gone" and k.did.all(func(d): return d[0] != "remove")); await room(m); await pic("own_delete"); k.fail = {remove = {error = "RMH Studios does not answer", code = "away"}}; await press(m, "Delete"); check("without a line it stays", m.page == "gone" and m.note.text == "RMH Studios does not answer"); k.fail = {}; await press(m, "Delete"); check("gone", m.page == "continue" and "The Long River" not in texts(m)); k.own = []; m.go("continue", false); await room(m); check("none at all", "No world yet" in texts(m))
	s.changed.disconnect(m._someone); k.changed.disconnect(m._moved); m.me = was[0]; m.safe = was[1]; m.me.changed.connect(m._someone); m.safe.changed.connect(m._moved); m.go("home", false); await seconds(0.1)
## PICS=folder keeps pictures of the pages. Nothing else is drawn meanwhile, which needs --fixed-fps.
func pic(n: String) -> void:
	if not OS.has_environment("PICS"): return
	RenderingServer.render_loop_enabled = true; for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("PICS") + "/" + n + ".png"); RenderingServer.render_loop_enabled = false
## Nothing of the page is cut off or over something else, in every size of tests/ui.sh.
func room(m) -> void:
	await seconds(0.4); var wi := get_window(); var had := [wi.content_scale_factor, wi.content_scale_aspect, wi.content_scale_size]; wi.content_scale_factor = 1.0; wi.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	for z: Vector2i in [Vector2i(1600, 900), Vector2i(1600, 1000), Vector2i(2150, 900), Vector2i(1333, 750), Vector2i(1143, 643), Vector2i(1000, 562), Vector2i(2286, 1286)]:
		wi.content_scale_size = z; await seconds(0.1); var g: Control = m.panel; var all := Rect2(Vector2.ZERO, m.root.size).grow(1.0); var box := g.get_global_rect(); check("%s, %s: the page is cut off, %s" % [m.page, z, box], all.encloses(box)); check("%s: it is as large as what is in it, %s in %s" % [m.page, g.get_combined_minimum_size(), g.size], g.size.x <= g.custom_minimum_size.x + 1.0 and g.size.y <= g.custom_minimum_size.y + 1.0)
		var l: Array = g.find_children("*", "", true, false).filter(func(c): return (c is Button or c is Label or c is LineEdit or c is UI.Lock) and c.is_visible_in_tree() and not c.get_parent() is Button and not c.get_parent() is OptionButton and not in_shelf(c) and c.size.x > 2.0 and c.size.y > 2.0)
		for i in l.size():
			var r: Rect2 = l[i].get_global_rect(); check("%s, %s: %s sticks out" % [m.page, z, l[i].get("text")], box.grow(1.0).encloses(r))
			for k in range(i + 1, l.size()): check("%s, %s: %s over %s" % [m.page, z, l[i].get("text"), l[k].get("text")], not r.grow(-1.0).intersects(l[k].get_global_rect()))
	wi.content_scale_factor = had[0]; wi.content_scale_aspect = had[1]; wi.content_scale_size = had[2]; await seconds(0.1)
	if m._shelf: for row in m._shelf.get_children(): check("%s: a row is as wide as the list, %s in %s" % [m.page, row.size.x, m._shelf.get_parent().size.x], row.size.x <= m._shelf.get_parent().size.x + 1.0)
## A row is taken with the mouse, and the mouse goes this far.
func hold(l: DragList, i: int, far := 20.0) -> void:
	var row: Control = l.get_child(i); var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = Vector2(200, 42); row.gui_input.emit(e); var v := InputEventMouseMotion.new(); v.position = Vector2(200, 42.0 + far); row.gui_input.emit(v)
	if l.held == null: e = e.duplicate(); e.pressed = false; row.gui_input.emit(e)
func in_shelf(c: Control) -> bool:
	var n: Node = c; while n and not n is ScrollContainer: n = n.get_parent()
	return n != null
func _ready() -> void:
	RenderingServer.render_loop_enabled = not OS.has_environment("PICS"); var m = get_parent(); await seconds(0.2); var vp := get_viewport(); var before := Saves.list().size()
	check("the menu is only a painting", m.menu != null and m.world == null and Net.sim == null and vp.disable_3d and m.menu.bg.visible); check("nothing is read before it is up", Ahead._kept.size() < 20); await newer(m); await worlds(m.menu); await own_worlds(m.menu); await problem(m.menu)
	WikiView.here = ["factory", "power", ""]; m.menu.go("wiki"); var book: Array = m.menu.panel.find_children("*", "", true, false).filter(func(c): return c is WikiView); check("the wiki opens without a world", book.size() == 1 and m.world == null)
	check("on the page and heading asked for", await until(func(): return book[0]._name.text == "Factory" and book[0]._jobs.is_empty() and book[0]._page.scroll_vertical > 0)); m.menu.go("home"); await seconds(0.3)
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
	await _again(m)
	print("BOT title ", "FAILED" if bad else "OK"); get_tree().quit(1 if bad else 0)

## The way to a host, on a thread of its own. `cut`: whoever is on it now is heard no more, on either side, and whoever calls anew gets through. So it is
## when an address changes.
class Way:
	var near := UDPServer.new(); var th := Thread.new(); var go := true; var cut := false
	func _init(port: int, to: int) -> void: near.listen(port, "127.0.0.1"); th.start(_run.bind(to))
	func _run(to: int) -> void:
		var all := []
		while go:
			near.poll(); if cut: cut = false; for q in all: q[2] = true
			while near.is_connection_available(): var far := PacketPeerUDP.new(); far.connect_to_host("127.0.0.1", to); all.append([near.take_connection(), far, false])
			for q in all:
				for i in 2: while q[i].get_available_packet_count() > 0: var b: PackedByteArray = q[i].get_packet(); if not q[2]: q[1 - i].put_packet(b)
			OS.delay_msec(2)
	func stop() -> void: go = false; th.wait_to_finish(); near.stop()
## The line to a friend breaks, and the game comes back by itself to where you stood.
func _again(m) -> void:
	var said := []; var hear := func(t: String): said.append(t)
	var port := int(m.args.crew); var way := Way.new(port + 1, port); Net.stop(); m._failed("bye"); await seconds(0.3); m.menu._join("127.0.0.1:%d" % (port + 1)); await until(func(): return m.world != null and Net.quiet >= 0.0)
	Net.failed.connect(hear); var r: Returning = m.returning; var old: int = m.world.get_instance_id(); var anew := func() -> bool: return m.world != null and m.world.get_instance_id() != old and not r.on
	m.world.player.pos = m.world.terrain.at(Vector2(33, 21)); m.world.player.yaw = 1.2; await seconds(1.0); way.cut = true
	check("the world stays while nothing is sure", await until(func(): return Net.unanswered(), 8.0) and not r.on and m.world.get_instance_id() == old)
	check("a second line comes up, and the picture stays over it", await until(func(): return r.on, 15.0) and Crossing.lies()); check("in again", await until(anew, 30.0)); if m.world == null: way.stop(); return
	check("where you stood", m.world.player.p2().distance_to(Vector2(33, 21)) < 1.0 and absf(m.world.player.yaw - 1.2) < 0.01); check("nobody is there twice", await until(func(): return m.world.ents.people.size() == 2 and m.world.st.players.size() == 2, 5.0))
	check("the picture goes", await until(func(): return not Crossing.lies(), 20.0) and m.menu == null and m.world.can_process())
	# given up by ENet, and the first calls are in vain
	old = m.world.get_instance_id(); var to: Array = Net._to; Net._to = ["127.0.0.1", 9]; Net._fail(Net.LOST, true); check("covered, with a way out", r.on and Crossing.lies() and r.pad_root() != null and m.world.get_instance_id() == old); await seconds(3.0); check("it waits: %s" % [said], r.on and said.is_empty())
	Net._to = to; check("and finds the way", await until(anew, 30.0)); await until(func(): return not Crossing.lies(), 20.0)
	Net._to = ["127.0.0.1", 9]; Net._fail(Net.LOST, true); r.pad_back(); await seconds(0.3); check("whoever does not want to wait is in the menu: %s" % [said], said == [""] and not r.on and m.menu != null and m.world == null and not Net.online)
	m.menu._join("127.0.0.1:%d" % port); await until(func(): return m.world != null); Net._fail("Wrong password"); await seconds(0.3); check("nobody comes back who was sent away: %s" % [said], said == ["", "Wrong password"] and not r.on and m.world == null)
	Net.failed.disconnect(hear); way.stop()
