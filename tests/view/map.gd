extends "res://tests/view_spec.gd"
## The map, pins, the crew's tasks and looking from above.

func test_land_on_map() -> void:
	var w := world(); await frames(2); var h = w.hud; h.open("map"); await frames(2); var said: Array = h.win.find_children("*", "Label", true, false).map(func(l): return l.text); ok("Alive" in said and "Withered" in said, "the map says which is which")
	var a := UI.GROWN.get_luminance(); var b := UI.STRAW.get_luminance(); ok(absf(a - b) > 0.25, "light and dark, too: %.2f, %.2f" % [a, b]); ok(absf(UI.STRAW.h - UI.BAD.h) > 0.08, "and nobody takes it for a raider"); h.close(); leave(w)
## The map grades the fields by name and by light and dark, one layer at a time, and follows who holds them. A spire says its grade.
func test_fertile_on_map() -> void:
	var w := world(); await frames(2); var h = w.hud; var f = w.feature("fertile"); h.open("map"); await frames(2)
	var shown := func() -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	ok("Fertility" in shown.call() and not "Rich" in shown.call(), "off at first, names and all"); f.light(true); await frames(2)
	for g in Data.FERTILE.grades: ok(g.name in shown.call(), "named: %s" % g.name)
	for i in UI.SOILS.size() - 1: var d: float = UI.SOILS[i + 1].get_luminance() - UI.SOILS[i].get_luminance(); ok(d > 0.15, "each step lighter than the one before: %.2f" % d)
	w.feature("land").light(true); ok(not f._lit and not "Rich" in shown.call(), "the land's layer puts it out"); f.light(true); ok(not w.feature("land")._lit, "and this one the land's")
	var rich := Vector2.INF
	for k in 65536: var c := SpiceField.center(k); if w.spice.erg_at(c) == 1 and w.spice.rich_soil(c) > 1.4: rich = c; break
	var px := func() -> Color: f._map = null; f._picture(); return f._map.get_image().get_pixelv(Vector2i((rich + Vector2(1024, 1024)) / 8.0))
	ok(px.call().is_equal_approx(UI.SOILS[3]), "rich ground is drawn so"); ok(f._map.get_image().get_pixel(0, 0).a == 0.0, "nothing where no field is")
	var at := Vector2i((rich / Data.TILE).floor()) - Vector2i.ONE; var b: Factory.B = Factory.B.new(); b.pos = at; b.type = "derrick"; b.size = 2; b.def = Data.BUILDINGS.derrick
	ok(f.word(b) == "Rich ground", "a spire says it: %s" % f.word(b)); ok(f.ghost_word("derrick", rich) == "Rich ground" and f.ghost_word("derrick", Vector2.ZERO) == "" and f.ghost_word("smelter", rich) == "", "and so does its ghost, on a field")
	f.state({held = [1]}); ok(w.spice.fat_at(rich) <= float(Data.FERTILE.held) + 0.0001 and f.word(b) == "Lean ground", "held: %s" % f.word(b)); ok(px.call().is_equal_approx(UI.SOILS[1]), "and drawn so")
	f.state({}); ok(w.spice.fat_at(rich) > 1.4 and px.call().is_equal_approx(UI.SOILS[3]), "freed"); f.light(false); h.close(); leave(w)
## Land in a staged picture is as it would be after a long time with all that stands there.
func test_staged_land() -> void:
	var w := world(); var s: Sim = Net.sim; var film = load("res://tools/trailer/shots.gd").new()
	for q in ["film", "hub", "vista"]:
		s.old_hub(); s.parts.land.fix(1.0); s.parts.land.fix(-1.0)
		if q == "film": film.a = {trailer = film.shots().keys().filter(func(k): return film.shots()[k].get("base"))[0]}; film.prepare(s)
		else: Director.prepare({shot = q, taken = "0.9"})
		var a: PackedByteArray = s.parts.land.nat.bytes(); s.parts.land.settle(); ok(a == s.parts.land.nat.bytes() and a.count(255) < 64500, "%s is at rest, %d places whole" % [q, a.count(255)])
	film.free(); leave(w)
## A base with every kind of thing that moves: the picture follows the game, frame by frame.
func test_lives() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; for k in ["harvester", "thopter", "airlifter", "worm", "enemy"]: s.spawn(k, Vector2(90 + 14 * hash(k) % 60, 80), Data.ENEMIES.keys()[0] if k == "enemy" else "")
	for i in 60: Net._process(0.05); await get_tree().process_frame
	ok(w.ents.view.size() >= 4, "%d of them are seen" % w.ents.view.size()); ok(w.player.pos.is_finite(), "you stand somewhere"); var c := get_viewport().get_camera_3d(); ok(c != null and c.global_transform.is_finite(), "and see something"); leave(w)
func test_pins_seen() -> void:
	var w := world(true); await frames(2); var h = w.hud; var f: Feature = w.feature("pins"); var at := Vector2(200, -150); h.open("map"); await frames(3)
	var m: Control = h.win.find_children("*", "Control", true, false).filter(func(c): return c.custom_minimum_size == Vector2(600, 600))[0]
	var press := func(q: Vector2) -> void: var event := InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.pressed = true; event.position = h.chart.spot(q); m.gui_input.emit(event); event = event.duplicate(); event.pressed = false; m.gui_input.emit(event)
	var buttons := buttons_
	press.call(at); await frames(2); ok(is_instance_valid(h.over) and h.pad_root() == h.over, "a press on the ground asks")
	var e: LineEdit = h.over.find_children("*", "LineEdit", true, false)[0]; e.text = "Ore"; var b: Dictionary = buttons.call(h.over); ok(not b.has("Only me") and not b.has("Follow"), "alone nobody asks for whom: %s" % [b.keys()]); b.Star.pressed.emit(); b.Set.pressed.emit(); await frames(2)
	ok(not is_instance_valid(h.over) and h.win != null and f.rows.size() == 1 and f.rows[0][1].distance_to(at) < 0.01 and f.rows[0][2] == "Ore" and f.rows[0][3] == "star", "set, and the map stays open: %s" % [f.rows])
	press.call(at + Vector2(0, -30)); await frames(2); b = buttons.call(h.over); b.Follow.pressed.emit(); await frames(2); var id_: int = f.rows[0][0]; ok(f.follow == id_ and h.goal() == [f.rows[0][1], "Ore"], "a press on it, and the marks lead there: %s" % [h.goal()])
	h.way = "study"; ok(f.goal() == [], "what you look for yourself goes first"); h.way = ""
	f.put(id_, Vector2(50, 60), "", "drop", false); ok(h.goal() == [Vector2(50, 60), "Water"], "it moves along, and a sign has a word"); Net.sim.request(1, "pin_drop", [id_]); await frames(2); ok(f.follow == 0 and f.rows.is_empty(), "gone with the pin")
	f.put(0, Vector2(300, 0), "Far", "flag", false); h.open("pins"); await frames(4); b = buttons.call(h.win); ok(b.has("Pin this place") and b.has("Follow") and b.has("Remove"), "the page: %s" % [b.keys()]); b.Follow.pressed.emit(); await frames(3); b = buttons.call(h.win); ok(b.has("Stop following"), "says what you follow")
	b["Pin this place"].pressed.emit(); await frames(2); var win: Control = h.win; f.put(0, Vector2(310, 0), "New", "flag", false); await frames(3); ok(h.win == win and is_instance_valid(h.over), "nothing is pulled from under the plate"); h.lift(); await frames(4); ok(h.win.find_children("*", "Label", true, false).any(func(l): return l.text == "New"), "but afterwards it is there")
	h.lift(); h.close(); for to: Vector2 in [Data.across(Vector2(200, 0)), Data.skyward(Vector2(200, 0))]:
		w.player.pos = Vector3(to.x, 0, to.y); var g: Array = h.goal(); ok(g.size() == 2 and g[0].distance_to(w.player.p2() + Vector2(100, 0)) < 0.1 and g[1] == "Far", "from below and from above it leads as far as over the ground: %s from %s" % [g, to])
		h.open("pins"); w.player.pos = Vector3(to.x, 0, to.y); h._rebuild(); b = buttons.call(h.win); ok(not b.has("Pin this place") and h.win.find_children("*", "Label", true, false).any(func(l): return l.text == "100 m"), "none is set there, and the page says how far: %s" % [b.keys()]); h.close()
	w.player.pos = w.terrain.at(Vector2(295, 0)); f.step(0.1); ok(f.follow == 0, "there"); leave(w)

## The same map shows the caverns, which lie far beside the garden.
func test_chart_below() -> void:
	var c := Chart.new(); var half: float = Data.CAVERN.half; var mid := Vector2(Data.CAVERN.aside * Data.TILE, 0); c.over(Rect2(mid - Vector2(half, half), Vector2(half, half) * 2.0)); ok(c.spot(mid).is_equal_approx(Vector2(300, 300)) and absf(c.spot(mid + Vector2(half, 0)).x - 600.0) < 0.1, "all of them fill it")
	c.closer(3.0, Vector2(100, 100)); var p := c.place(Vector2(420, 80)); ok(c.spot(p).distance_to(Vector2(420, 80)) < 0.1 and Data.below(p.x), "closer, and still in them"); c.move(Vector2(1e5, 0)); ok(c.place(Vector2(600, 300)).x < mid.x + half + 0.1, "not past their rim")
	c.over(Rect2(-1024, -1024, 2048, 2048)); ok(c.at == Vector2.ZERO and c.zoom == 1.0 and c.spot(Vector2.ZERO).is_equal_approx(Vector2(300, 300)), "back above, the whole garden")
## The large map comes closer at the pointer, is pulled along, and turns with you if you like. A pull sets no pin.
func test_map_moves() -> void:
	var was: Dictionary = Settings.v.duplicate(); var pad := Pad.on; Pad.on = false; Settings.v.map_turn = false; Settings.v.compass_turn = true; var w := world(true); await frames(2); var h = w.hud; var c: Chart = h.chart; w.player.yaw = 0.0; h.open("map"); await frames(3)
	var m: Control = h.win.find_children("*", "Control", true, false).filter(func(q): return q.custom_minimum_size == Vector2(600, 600))[0]
	var hit := func(b: int, down: bool, at: Vector2) -> void: var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = down; e.position = at; m.gui_input.emit(e)
	var glide := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = at; e.button_mask = MOUSE_BUTTON_MASK_LEFT; m.gui_input.emit(e)
	ok(c.place(Vector2.ZERO).distance_to(Vector2(-1024, -1024)) < 0.1 and c.place(Vector2(600, 600)).distance_to(Vector2(1024, 1024)) < 0.1, "all of it, north up")
	hit.call(MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(100, 100)); ok(c.zoom == 1.0 and c.at == Vector2.ZERO, "no farther than all of it")
	var px := Vector2(420, 200); var p := c.place(px); for i in 4: hit.call(MOUSE_BUTTON_WHEEL_UP, true, px)
	ok(c.zoom > 2.0 and c.place(px).distance_to(p) < 0.5, "closer, and what the pointer is on stays there: %.1f x, %s" % [c.zoom, c.place(px) - p])
	hit.call(MOUSE_BUTTON_LEFT, true, px); glide.call(px + Vector2(-30, 40)); ok(c.place(px + Vector2(-30, 40)).distance_to(p) < 0.5, "it hangs on the pointer"); hit.call(MOUSE_BUTTON_LEFT, false, px + Vector2(-30, 40)); await frames(2); ok(not is_instance_valid(h.over), "and asks for no pin")
	hit.call(MOUSE_BUTTON_LEFT, true, px); glide.call(px + Vector2(2, 1)); hit.call(MOUSE_BUTTON_LEFT, false, px + Vector2(2, 1)); await frames(2); ok(is_instance_valid(h.over), "a hand that shakes a little still presses")
	var o := c.at; key_(KEY_D, true); await frames(4); ok(c.at == o, "nothing moves under the plate"); h.lift(); await frames(4); key_(KEY_D, false); ok(c.at.x > o.x and is_equal_approx(c.at.y, o.y), "D goes east"); var z := c.zoom; key_(KEY_EQUAL, true); await frames(4); key_(KEY_EQUAL, false); ok(c.zoom > z, "a key for closer")
	z = c.zoom; key_(KEY_MINUS, true); await frames(4); key_(KEY_MINUS, false); ok(c.zoom < z, "and for farther"); for i in 40: hit.call(MOUSE_BUTTON_WHEEL_UP, true, px)
	ok(c.zoom == Chart.NEAR, "there is an end to it"); w.player.pos = w.terrain.at(Vector2(300, -200)); buttons_(h.win).values().filter(func(b): return b.tooltip_text == "Where you are")[0].pressed.emit(); ok(c.spot(w.player.p2()).distance_to(Vector2(300, 300)) < 0.5, "you in its middle"); w.player.pos = w.terrain.at(Vector2(320, -200)); await frames(2); ok(c.spot(w.player.p2()).distance_to(Vector2(300, 300)) < 0.5, "and it goes along")
	w.player.yaw = 0.9; var ahead := w.player.p2() + Vector2(-sin(0.9), -cos(0.9)) * 20.0; await frames(2); ok(c.yaw == 0.0 and c.spot(ahead).x < 290.0, "north stays up"); await tap_(KEY_0); await frames(2); ok(Settings.v.map_turn and absf(c.spot(ahead).x - 300.0) < 0.5 and c.spot(ahead).y < 299.0, "turned: what is ahead of you is up: %s" % c.spot(ahead))
	ok(c.place(c.spot(Vector2(77, -55))).distance_to(Vector2(77, -55)) < 0.1, "there and back"); p = c.place(px); hit.call(MOUSE_BUTTON_LEFT, true, px); glide.call(px + Vector2(50, 20)); hit.call(MOUSE_BUTTON_LEFT, false, px + Vector2(50, 20)); ok(c.place(px + Vector2(50, 20)).distance_to(p) < 0.5 and not c.with_me, "pulled while it is turned")
	var f: Feature = w.feature("pins"); f.put(0, c.place(Vector2(200, 300)), "Ore", "star", false); await frames(2); ok(h.pages.map._spot_at(Vector2(200, 288)).size() > 0 and h.pages.map._spot_at(Vector2(200, 288))[1] == "Ore", "the head of a pin is above its foot, however the map lies")
	for i in 60: hit.call(MOUSE_BUTTON_WHEEL_DOWN, true, px)
	for q in [Vector2(-1024, -1024), Vector2(1024, 1024), Vector2(1024, -1024)]: c.move(c.spot(q) - Vector2(300, 300)); ok(Rect2(0, 0, 600, 600).has_point(c.spot(q)), "every corner can be reached: %s" % c.spot(q))
	Settings.v.map_turn = false; await frames(2); ok(c.yaw == 0.0 and c.zoom == 1.0 and c.at == Vector2.ZERO, "north up again, and nothing outside")
	h.close(); await frames(2); var disc: ShaderMaterial = h.disc.material; ok(is_equal_approx(disc.get_shader_parameter("yaw"), 0.9), "the compass turns"); Settings.v.compass_turn = false; await frames(4); ok(disc.get_shader_parameter("yaw") == 0.0, "or does not"); Settings.v = was; Pad.on = pad; leave(w)

## A guest sees their own pin before the host has answered, and an older word does not take it away.
func test_pins_guess() -> void:
	var w := world(); await frames(2); var f: Feature = w.feature("pins"); var s: Sim = Net.sim; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f.put(0, Vector2(9, 9), "Mine", "flag", true)
	ok(f.rows.size() == 1 and f.spots().is_empty(), "at once, but not to be pressed yet"); f.on("pins", [[], f._asked - 1]); ok(f.rows.size() == 1, "an older word"); f.on("pins", [[[4, Vector2(9, 9), "Mine", "flag", true, "unit", true]], f._asked]); ok(f.rows[0][0] == 4 and f.spots().size() == 1, "the host's own"); f.drop(4); ok(f.rows.is_empty(), "gone at once")
	f.hello({rows = [[4, Vector2.ZERO, "", "eye", false, "x", false]]}); f.chase(4); f.hello({}); ok(f.rows.is_empty() and f.follow == 0, "a world without any"); Net.multiplayer.multiplayer_peer = line; Net.sim = s; leave(w)

## Tasks in the crew's own words: written, taken on by two, done and open again, and kept in the save.
func test_tasks_rules() -> void:
	var said := []; var s := Sim.new(5); s.emit = func(m, entry, to := 0): said.append([m, entry, to])
	var a := s.join(1, "Ada", "a1".repeat(8)); var b := s.join(2, "Ben", "b2".repeat(8)); var t: Tasks = s.parts.tasks; var at := Vector2(30, 40)
	var told := func(to: int) -> Array: var r: Array = said.filter(func(q): return q[0] == "tasks" and q[2] == to); return r[-1][1][0] if r else [null]
	var toasts := func(to: int) -> Array: return said.filter(func(q): return q[0] == "toast" and q[2] == to).map(func(q): return q[1])
	said.clear(); s.request(1, "task_put", [0, "  Bring\n plates {hit}  " + "x".repeat(80), at]); var l: Array = told.call(2)
	ok(l.size() == 1 and l[0][1].begins_with("Bring plates hit xx") and l[0][1].length() == Data.TASKS.letters and l[0][2] == at and l[0][3] == "Ada" and l[0][4] == [] and not l[0][5] and l[0][6] == 0.0, "written, trimmed: %s" % [l])
	ok(toasts.call(2).size() == 1 and toasts.call(2)[0][0].begins_with("Ada set a task: Bring plates hit") and toasts.call(2)[0][2] == at and toasts.call(1) == [], "the others hear of it, with the place: %s" % [toasts.call(2)])
	var i: int = l[0][0]; s.request(2, "task_take", [i, true]); s.request(1, "task_take", [i, true]); s.request(1, "task_take", [i, true])
	ok(told.call(1)[0][4] == ["Ben", "Ada"] and told.call(1)[0][5] and told.call(2)[0][5], "two on one: %s" % [told.call(1)]); ok(a.id != "" and not str(said).contains(a.id) and not str(t.hello(b)).contains(a.id), "nobody hears who somebody is")
	s.request(1, "task_take", [i, false]); ok(told.call(1)[0][4] == ["Ben"] and not told.call(1)[0][5], "put down again")
	s.request(2, "task_put", [i, "Bring glass", null]); ok(told.call(1)[0][1] == "Bring glass" and told.call(1)[0][2] == null and told.call(1)[0][3] == "Ada", "anybody may change it")
	said.clear(); s.time = 50.0; s.request(2, "task_done", [i, true]); ok(told.call(1)[0][6] == 50.0 and told.call(1)[0][7] == "Ben" and toasts.call(1).size() == 1 and toasts.call(1)[0][0] == "Ben has done: Bring glass" and toasts.call(2) == [], "ticked off: %s" % [told.call(1)])
	s.request(1, "task_put", [i, "no", null]); s.request(1, "task_take", [i, true]); ok(t.all[i].text == "Bring glass" and t.all[i].on.size() == 1, "a finished one stays as it is")
	s.request(1, "task_done", [i, false]); ok(told.call(2)[0][6] == 0.0 and told.call(2)[0][4] == ["Ben"], "open again, and still his")
	var before := var_to_str(t.all)
	for x in [[], [0], [0, "", null], [0, "  \n ", null], [0, 3, null], [0, "a", "b"], [0, "a", Vector2(INF, 0)], [0, "a", Vector2(5000, 0)], ["0", "a", null], [99, "a", null]]: s.request(2, "task_put", x)
	for act in ["task_take", "task_done"]:
		for x in [[], [i], [i, 1], ["1", true], [99, true]]: s.request(2, act, x)
	for x in [[], ["1"], [99], [i, i]]: s.request(2, "task_drop", x)
	ok(var_to_str(t.all) == before, "nonsense changes nothing")
	s.players.erase(2); var c := s.join(3, "Benno", "b2".repeat(8)); ok(t.rows(c)[0][4] == ["Benno"] and t.rows(c)[0][5], "still theirs when they come back: %s" % [t.rows(c)])
	var u := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); var d := u.join(7, "Ben", "b2".repeat(8)); ok(u.parts.tasks.rows(d)[0][5] and u.parts.tasks.all.size() == 1, "there after loading")
	u.parts.tasks.take({next = "x", all = [3, [1, "a"], [2, "", null, "A", [], 0.0, ""], [3, "a", Vector2(NAN, 0), "A", [], 0.0, ""], [4, "a", null, "A", [], NAN, ""], [5, "good", null, "Z".repeat(99), [["k", "n"], ["k", "n"], 3, ["x"]], 0.0, ""]]})
	ok(u.parts.tasks.all.keys() == [5] and u.parts.tasks.all[5].on == [["k", "n"]] and u.parts.tasks.all[5].by.length() == 24, "of a strange save only what is sound: %s" % [u.parts.tasks.all])
	for k in Data.TASKS.most + 5: s.request(1, "task_put", [0, "Task %d" % k, null])
	var open := func() -> int: return t.all.values().filter(func(q): return q.done == 0.0).size()
	ok(open.call() == Data.TASKS.most, "only so many are open")
	var ids: Array = t.all.keys(); for k in 20: s.time = 100.0 + k; s.request(1, "task_done", [ids[k], true])
	var done: Array = t.all.keys().filter(func(q): return t.all[q].done > 0.0); ok(done.size() == Data.TASKS.done and not t.all.has(ids[0]) and t.all.has(ids[19]), "the oldest finished ones fall out: %s" % [done])
	s.request(1, "task_drop", [ids[19]]); ok(not t.all.has(ids[19]) and told.call(3).size() == t.all.size(), "removed for all")

## The page, the sheet, a place pressed on the map, the tick and the card on the screen.
func test_tasks_seen() -> void:
	var w := world(); await frames(2); var h = w.hud; var f: Feature = w.feature("tasks"); var pins: Feature = w.feature("pins"); var buttons := buttons_
	var words := func(c: Control) -> Array: return c.find_children("*", "Label", true, false).map(func(q): return q.text)
	h.open("journal"); await frames(2); ok(buttons.call(h.win).has("Tasks"), "in the journal"); buttons.call(h.win).Tasks.pressed.emit(); await frames(3); ok(h.tab == "tasks", "the page")
	buttons.call(h.win)["New task"].pressed.emit(); await frames(2); var e: LineEdit = h.over.find_children("*", "LineEdit", true, false)[0]; e.text = "Fetch water"; var b: Dictionary = buttons.call(h.over); ok(b.has("No place") and b.has("Here") and b.has("On the map"), "the sheet: %s" % [b.keys()])
	b["On the map"].pressed.emit(); await frames(4); ok(h.tab == "map" and f.choosing() and not is_instance_valid(h.over), "on the map")
	var m: Control = h.win.find_children("*", "Control", true, false).filter(func(c): return c.custom_minimum_size == Vector2(600, 600))[0]; ok("Press where the task is" in words.call(m), "says what to do: %s" % [words.call(m)])
	key_(KEY_ESCAPE, true); key_(KEY_ESCAPE, false); await frames(3); ok(h.tab == "tasks" and not f.choosing() and h.over.find_children("*", "LineEdit", true, false)[0].text == "Fetch water" and f.rows.is_empty(), "Escape goes back to the sheet")
	buttons.call(h.over)["On the map"].pressed.emit(); await frames(4)
	var press := func(q: Vector2) -> void: var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = h.chart.spot(q); m.gui_input.emit(ev); ev = ev.duplicate(); ev.pressed = false; m.gui_input.emit(ev)
	var at := Vector2(200, -150); pins.put(0, at, "Old", "flag", false); press.call(at); await frames(3)
	ok(h.tab == "tasks" and is_instance_valid(h.over) and h.over.get_meta("slot") == "task" and h.over.find_children("*", "LineEdit", true, false)[0].text == "Fetch water", "a press there, even on a pin, and back in the sheet with the words"); ok(not f.choosing(), "chosen")
	buttons.call(h.over).Add.pressed.emit(); await frames(3); ok(f.rows.size() == 1 and f.rows[0][1] == "Fetch water" and f.rows[0][2].distance_to(at) < 0.01 and not is_instance_valid(h.over), "written: %s" % [f.rows])
	ok(not h.pin_card.visible, "not on the screen before you take it on"); b = buttons.call(h.win); b["Take on"].pressed.emit(); await frames(3)
	ok(f.rows[0][5] and h.pin_card.visible and "Fetch water" in words.call(h.pin_card), "taken on, and on the screen: %s" % [words.call(h.pin_card)])
	b = buttons.call(h.win); b.Follow.pressed.emit(); await frames(2); ok(h.goal() == [f.rows[0][2], "Fetch water"], "followed: %s" % [h.goal()])
	pins.chase(pins.rows[0][0]); await frames(2); ok(f.follow == 0 and h.goal() == [at, "Old"], "a pin takes over"); f.chase(f.rows[0][0]); ok(pins.follow == 0 and h.goal() == [f.rows[0][2], "Fetch water"], "and back")
	h.open("map"); await frames(3); ok(f.spots().size() == 1 and f.spots()[0][0] == f.rows[0][2], "a mark on the map"); f.spots()[0][2].call(); await frames(2); b = buttons.call(h.over); ok(b.has("Put down") and b.has("Done") and b.has("Change"), "pressed: %s" % [b.keys()])
	b.Done.pressed.emit(); await frames(3); ok(f.rows[0][6] > 0.0 and f.spots().is_empty() and f.follow == 0 and not h.pin_card.visible, "done: no mark, nothing to follow, off the screen")
	h.open("tasks"); await frames(3); buttons.call(h.win)["Open again"].pressed.emit(); await frames(3); ok(f.rows[0][6] == 0.0 and h.pin_card.visible, "open again"); buttons.call(h.win).Remove.pressed.emit(); await frames(3); ok(f.rows.is_empty() and not h.pin_card.visible, "removed")
	h.open("tasks"); f.ask(); await frames(2); buttons.call(h.over)["On the map"].pressed.emit(); await frames(3); h.close(); await frames(3); ok(not f.choosing(), "going elsewhere ends the choosing")
	var pad := Pad.on; Pad.on = true; Pad.changed.emit(); h.open("tasks"); f.ask(); await frames(3); var line: LineEdit = h.over.find_children("*", "LineEdit", true, false)[0]; line.text = "By hand"; buttons.call(h.over)["On the map"].pressed.emit(); await frames(8)
	ok(Pad.at is Button and Pad.at.text == "Here in the middle" and h.chart.zoom > 1.0, "a controller has no pointer, so the middle of a closer map is it: %s" % Pad.at); var mid: Vector2 = h.chart.place(Vector2.ONE * Chart.SIDE * 0.5); Pad.at.pressed.emit(); await frames(4)
	ok(h.tab == "tasks" and is_instance_valid(h.over) and h.over.find_children("*", "LineEdit", true, false)[0].text == "By hand", "back in the sheet"); buttons.call(h.over).Add.pressed.emit(); await frames(3); ok(f.rows.size() == 1 and f.rows[0][2].distance_to(mid) < 0.5, "there: %s" % [f.rows])
	h.open("map"); await frames(3); f.pick({id = 0, text = "x", at = null}); await frames(3); h.pad_back(); await frames(3); ok(h.tab == "tasks" and not f.choosing() and is_instance_valid(h.over), "B goes back to the sheet"); Pad.on = pad; Pad.changed.emit(); h.lift(); h.open("tasks"); await frames(2); var was := w.player.pos
	for aside: int in [Data.CAVERN.aside, Data.CLOUD.aside]:
		w.player.pos = was + Vector3(aside * Data.TILE, 0, 0); f.ask(); b = buttons.call(h.over); ok(b.has("No place") and not b.has("Here") and not b.has("On the map"), "no place in the caverns or the clouds: %s" % [b.keys()])
		ok(absf(w.metres(mid) - Vector2(was.x, was.z).distance_to(mid)) < 0.1, "as far as over the ground: %.0f m" % w.metres(mid)); h.lift()
	w.player.pos = was; leave(w)

## A guest sees what they do before the host has answered.
func test_tasks_guess() -> void:
	var w := world(); await frames(2); var f: Feature = w.feature("tasks"); var s: Sim = Net.sim; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; f.put(0, "Dig", null)
	ok(f.rows.size() == 1 and f.rows[0][0] == -1, "at once"); f.on("tasks", [[], f._asked - 1]); ok(f.rows.size() == 1, "an older word"); f.on("tasks", [[[4, "Dig", null, "unit", [], false, 0.0, ""]], f._asked]); ok(f.rows[0][0] == 4, "the host's own")
	f.take_on(4, true); ok(f.rows[0][5] and f.mine() == ["Dig"], "taken at once"); f.tick_off(4, true); ok(f.rows[0][6] > 0.0 and f.mine().is_empty(), "ticked at once"); f.drop(4); ok(f.rows.is_empty(), "gone at once")
	Net.multiplayer.multiplayer_peer = line; Net.sim = s; leave(w)

## Looking from above: the eye flies, the body stays, and the pointer says what is meant. A short press of the right button ends what a long one only turns round.
func test_free_camera() -> void:
	var w := world(true); await frames(3); var p := w.player; var s: Sim = Net.sim; var f := w.feature("tablets"); s.worm_cd = 1e9; load("res://tests/client_bot.gd").make_room(s); var home := Vector2(0, 26); p.pos = w.terrain.at(home); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.yaw = 0.4; p.pitch = -0.2; await seconds(0.5)
	var hit := func(button: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = button; e.pressed = down; p._unhandled_input(e)
	var slide := func(v: Vector2) -> void: var e := InputEventMouseMotion.new(); e.relative = v; p._unhandled_input(e)
	var to := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = get_viewport().get_final_transform() * p.cam.unproject_position(w.terrain.at(at)); e.global_position = e.position; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(2)
	var held := func(k: Key, t: float) -> void: key_(k, true); await seconds(t); key_(k, false); await seconds(0.6)
	p.deeds.command("overview"); await seconds(0.6); var o := p.cam.global_position; ok(p.sky.on() and Pad._points and o.distance_to(p.pos) > 30.0, "the eye goes up and the pointer is free: %.1f m" % o.distance_to(p.pos))
	var stood := p.pos; await held.call(KEY_W, 0.5); var count := p.cam.global_position; ok(p.pos.distance_to(stood) < 0.05 and count.distance_to(o) > 5.0 and absf(count.y - o.y) < 0.5 and (count - o).normalized().dot(p.fwd()) > 0.95, "W flies ahead and the body stays: %s" % (count - o)); await held.call(KEY_S, 0.5)
	o = p.cam.global_position; await held.call(KEY_SPACE, 0.4); ok(p.cam.global_position.y > o.y + 3.0 and p.grounded, "Space rises and nobody jumps"); await held.call(KEY_CTRL, 0.4); ok(absf(p.cam.global_position.y - o.y) < 3.0, "Ctrl comes down")
	key_(KEY_SHIFT, true); await held.call(KEY_W, 5.0); key_(KEY_SHIFT, false); ok(Vector2(p.sky.at.x, p.sky.at.z).distance_to(home) < Data.SKY.reach + 0.5, "no further than its reach"); p.sky.at = Vector3.INF; await seconds(0.3)
	for q in [Vector2(9, 30), Vector2(-11, 19)]: await to.call(q); ok(p.builder.cursor.is_finite() and Vector2(p.builder.cursor.x, p.builder.cursor.z).distance_to(q) < 0.4, "the ground under the pointer: %s, wanted %s" % [p.builder.cursor, q])
	o = p.cam.global_position; hit.call(MOUSE_BUTTON_WHEEL_UP, true); await seconds(0.6); count = p.cam.global_position; ok((count - o).normalized().dot((w.terrain.at(Vector2(-11, 19)) - o).normalized()) > 0.97, "the wheel goes to what the pointer is on")
	# building: drag with the pointer, turn the view with the plan in hand, a short press ends it
	p.builder.set_build("belt1"); await to.call(Vector2(1, 31)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(9, 31)); ok(p.builder.path.size() == 5, "a line of %d" % p.builder.path.size()); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.3); var line: Array = range(5).map(func(i): return w.fac.at(Vector2i(i, 15))); ok(line.all(func(built): return built != null and built.type == "belt1"), "laid: %s" % [line])
	var yaw := p.yaw; var spot := p.sky.point(); hit.call(MOUSE_BUTTON_RIGHT, true); slide.call(Vector2(2, 0)); ok(p.yaw == yaw and not p.sky.turns, "a hand that shakes turns nothing"); slide.call(Vector2(80, 10)); ok(p.sky.turns and not Pad._points and p.yaw != yaw, "held it turns the view"); ok(p.sky.point().is_equal_approx(spot), "the plan stays where the pointer was"); hit.call(MOUSE_BUTTON_RIGHT, false); ok(p.builder.build == "belt1" and Pad._points and not p.sky.turns, "and the plan stays in hand")
	hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(p.builder.build == "" and not p.rmb, "a short press ends it")
	Binds.put("guard", KEY_KP_5, 1); var kp := func(down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_KP_5; e.pressed = down; p._unhandled_input(e)
	p.builder.set_build("belt1"); yaw = p.yaw; kp.call(true); slide.call(Vector2(80, 0)); ok(p.sky.turns and p.yaw != yaw, "another key of the guard turns the view, too"); kp.call(false); ok(p.builder.build == "belt1" and not p.sky.turns, "until it is up"); kp.call(true); kp.call(false); ok(p.builder.build == "", "and a short press ends it"); Binds.put("guard", 0, 1); p.yaw = yaw
	# taking down and opening
	await seconds(0.2); p.deeds.command("remove"); await to.call(Vector2(5, 31)); ok(p.target.get("b") == line[2], "points at the third: %s" % p.target); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.3); ok(w.fac.at(Vector2i(2, 15)) == null and w.fac.at(Vector2i(1, 15)) != null, "only that one is gone")
	hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(not p.builder.removing, "a short press ends this, too")
	p.sky.at = Vector3.INF; p.yaw = 0.4; p.pitch = -1.0; s.request(1, "build", ["smelter", Vector2i(-4, 6), 0]); await seconds(0.5); var b := w.fac.at(Vector2i(-4, 6)); ok(b != null, "a smelter"); if b: await to.call(b.center()); ok(p.target.get("b") == b and p.target.get("use", "") == "panel", "it can be opened from there: %s" % p.target); await frames(3); var tag: Rect2 = w.hud.prompt.get_global_rect(); ok(w.hud.prompt.visible and tag.get_center().distance_to(p.sky.point()) < 130.0 and w.hud.root.get_global_rect().encloses(tag), "its name stands by the pointer: %s, pointer %s" % [tag, p.sky.point()]); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(w.hud.tab == "machine" and w.hud.win != null and not p.lmb, "a click opens it"); w.hud.close(); await frames(2); ok(Pad._points, "and the pointer is free again")
	# tablets use the very same view
	o = p.sky.at; f._carve(); await frames(3); ok(f.mode == f.CARVE and p.sky.at.distance_to(o) < 0.1, "carving goes on from where you look"); await to.call(Vector2(-1, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 33)); ok(f._n == 4, "%d pieces in the frame" % f._n); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(w.hud.tab == "tablets" and p.overview, "it asks for a name, and the view stays"); w.hud.close()
	p.deeds.command("overview"); await seconds(0.6); ok(not p.overview and not Pad._points and is_equal_approx(p.yaw, 0.4) and is_equal_approx(p.pitch, -0.2), "back in your body you look where you did: %.2f %.2f" % [p.yaw, p.pitch])
	f._carve(); await seconds(0.5); ok(p.sky.on(), "carving takes you up"); hit.call(MOUSE_BUTTON_RIGHT, true); slide.call(Vector2(60, 0)); hit.call(MOUSE_BUTTON_RIGHT, false); ok(f.mode == f.CARVE, "turning the view ends nothing"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(f.mode == f.NONE and not p.overview, "a short press does, and you are back")
	s.request(1, "carve", ["Row", Rect2i(0, 15, 5, 1)]); s.request(1, "tablet_read", [1]); await seconds(0.5); f.hang(1); await seconds(0.5); ok(f.mode == f.HANG and p.sky.on(), "laying has the same view"); await to.call(Vector2(-9, 37)); await seconds(0.2); ok(Rect2i(f.at, f._way(f.turns).size).has_point(Vector2i(-5, 18)), "it hangs at the pointer: %s" % f.at); var many: int = w.fac.all.size(); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.6); ok(w.fac.all.size() == many + 4, "laid: %d more" % (w.fac.all.size() - many))
	p.deeds.command("overview"); ok(f.mode == f.HANG and not p.overview, "Tab goes back to your own eyes with it"); f.unhang(); p.deeds.command("overview"); await frames(2); p.fall(); ok(not p.overview and not p.sky.on(), "who falls comes back"); leave(w); ok(not Pad._points, "nothing is left of it")
