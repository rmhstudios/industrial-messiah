extends CrewScene
## The host carves a line, the guest lays it turned, takes it back, lays one so large that the host asks about it in slices, is refused the next, and brings the host the stone. Then the guest strikes it out of the host's hands.

const LINE := Vector2i(-6, 10); const MANY := 12
const FIELD := Vector2i(20, 15)   ## all streams, 300 of them
const SAID := "And Guest brake them beneath the mount."

## A real click on what says so in the open window.
func _click(b, says: String) -> void:
	var at := [Vector2.INF]; await b.until(func(): at[0] = _find(b, says); return at[0].is_finite(), 3, "the button \"%s\"" % says)
	var view: Viewport = b.get_viewport(); var m := InputEventMouseMotion.new(); m.position = at[0]; m.global_position = at[0]; view.push_input(m, true); await b.wait(0.05)
	for down in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at[0]; e.global_position = at[0]; view.push_input(e, true); await b.wait(0.05)
func _find(b, says: String) -> Vector2:
	if b.w.hud.win: for q: Button in b.w.hud.win.find_children("*", "Button", true, false): if (q.text == says or q.text.begins_with(says + "  ")) and q.is_visible_in_tree() and not q.disabled: return q.get_global_transform_with_canvas() * (q.size * 0.5)
	return Vector2.INF
func _type(b, text: String) -> void:
	for c in text: var e := InputEventKey.new(); e.unicode = c.unicode_at(0); e.pressed = true; b.get_viewport().push_input(e, true); await b.wait(0.02)
func _page(b) -> void: await b.press(KEY_O); await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "tablets", 2, "the page")
func _reads(b, line: String) -> bool: return b.w.hud.toasts.find_children("*", "Label", true, false).any(func(l): return l.text == line)
func _broken(b) -> bool: var f = b.w.feature("tablets"); return f.heads.size() == 1 and f.heads[0][6] == false

func host(b) -> void:
	var s: Sim = b.sim; var f = b.w.feature("tablets"); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 1000
	for k in Data.TECHS: s.techs[k] = true
	load("res://tests/client_bot.gd").make_room(s); for i in MANY: s.request(b.w.my_id, "build", ["belt1" if i else "port", LINE + Vector2i(i, 0), 2 if i else 0])
	await b.until(func(): return range(MANY).all(func(i): return b.w.fac.at(LINE + Vector2i(i, 0)) != null), 3, "the line to stand"); await _page(b); await _click(b, "Carve new"); b.ok(b.w.player.overview, "carving from above"); await b.wait(0.8)
	await b.look_at(b.w.terrain.at(Vector2(LINE) * 2.0 + Vector2(-1, 1))); await b.wait(0.3); b.mouse(true); await b.look_at(b.w.terrain.at(Vector2(LINE + Vector2i(MANY, 0)) * 2.0 + Vector2(1, 1))); await b.wait(0.5); b.ok(f._n == MANY, "%d pieces in the frame" % f._n); b.mouse(false)
	await b.until(func(): return b.w.hud.win != null, 2, "to be asked for a name"); await b.wait(0.1); await _type(b, "Line"); await _click(b, "Carve"); await b.until(func(): return f.heads.size() == 1, 3, "the tablet"); b.ok(f.heads[0].slice(1, 3) == ["Line", "Host"] and f.heads[0][5] == MANY, "carved: %s" % [f.heads[0]]); await b.press(KEY_O); b.mark("carved")
	await b.wait_mark("back"); s.parts.tablets._add({name = "Field", size = FIELD, rows = range(FIELD.x * FIELD.y).map(func(i): return ["belt1", i % FIELD.x, i / FIELD.x, 0, "", ""])}, "Host"); b.ok(FIELD.x * FIELD.y > Data.TABLET.ask, "larger than what is asked at once"); b.mark("field")
	await b.wait_mark("wide"); b.ok(s.fac.belts == MANY - 1 + FIELD.x * FIELD.y, "all of it stands here: %d" % s.fac.belts); var had: int = s.storage.plate; s.storage.plate = 0; b.mark("dry"); await b.wait_mark("refused"); b.ok(s.fac.belts == MANY - 1 + FIELD.x * FIELD.y and s.storage.plate == 0, "nothing came of the second"); s.storage.plate = had; s.request(b.w.my_id, "tablet_erase", [2])
	await b.wait_mark("given"); await b.until(func(): return f.up != 0, 3, "the stone in the host's hands"); b.ok(s.parts.tablets.up == {b.w.my_id: f.heads[0][0]}, "nobody else holds one"); await b.until(func(): return b.w.ents.people[b.friend()].anim >> 5 != Figures.TABLETS, 3, "the guest's hands to be empty")
	b.w.hud.close(); s.happen("smote", s.players[b.friend()].name, [s.players[b.w.my_id].name]); await b.until(func(): return _broken(b), 3, "the stone to break"); b.ok(f.up == 0 and _reads(b, SAID), "the host reads who did it"); b.ok(s.parts.tablets.list.size() == 1 and s.parts.tablets.list[0].n == MANY, "the pattern is still there"); await b.wait_mark("read")

func guest(b) -> void:
	var f = b.w.feature("tablets"); var p: Player = b.w.player; await b.wait_mark("carved"); await b.until(func(): return f.heads.size() == 1, 3, "one tablet"); b.ok(f.heads[0][1] == "Line" and f.heads[0][2] == "Host", "the host's: %s" % [f.heads[0]])
	await _page(b); await _click(b, "Lay"); await b.until(func(): return f.mode == f.HANG, 3, "the pattern to hang"); await b.press(KEY_R); b.ok(f.turns == 1, "turned once")
	var free := func() -> bool: return f._g != null and f._i == MANY and f._states.count(Pattern.FREE) == MANY
	for at in [Vector2(16, 24), Vector2(20, 18), Vector2(-20, 24), Vector2(24, 32), Vector2(-26, 14)]: await b.look_at(b.w.terrain.at(at)); await b.wait(0.2); if free.call(): break
	b.ok(free.call(), "room for all of it"); var plate: int = b.w.st.storage.plate; var n: int = b.w.fac.all.size(); b.mouse(true); b.mouse(false); var first: Vector2i = f.at + Vector2i(0, 1);   # the host's frame was a tile wider at either end
	b.ok(f._asked.size() == 1, "its light stays while the host builds")
	await b.until(func(): return range(MANY).all(func(i): return b.w.fac.at(first + Vector2i(0, i)) != null), 3, "laid"); b.ok(b.w.fac.all.size() == n + MANY and b.w.fac.at(first).type == "port", "twelve more, the port first"); await b.until(func(): return b.w.st.storage.plate < plate and f._back > 0.0, 3, "it to be paid"); b.ok(f._asked.is_empty(), "no light is left")
	f.unhang(); await _page(b); await _click(b, "Take back"); await b.until(func(): return range(MANY).all(func(i): return b.w.fac.at(first + Vector2i(0, i)) == null), 3, "gone"); await b.until(func(): return b.w.st.storage.plate == plate and b.w.fac.all.size() == n, 3, "every plate to be back")
	b.w.hud.close(); b.mark("back"); await b.wait_mark("field"); await b.until(func(): return f.heads.size() == 2, 3, "the large one"); await _page(b); await _click(b, "Lay"); await b.until(func(): return f.mode == f.HANG and f._what == 2, 3, "it to hang"); var most: int = FIELD.x * FIELD.y
	var fits := func() -> bool: return f._i == most and f._states.count(Pattern.FREE) == most
	var spots := range(4, 60).map(func(i): return Vector2(0, 40) + Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0); var there := Vector2.INF
	for at in spots: await b.look_at(b.w.terrain.at(at)); await b.wait(0.2); if fits.call(): there = at; break
	b.ok(there.is_finite(), "room for %d" % most); n = b.w.fac.all.size(); b.mouse(true); b.mouse(false); b.ok(f._asked.size() == 1, "its light hangs"); await b.until(func(): return b.w.fac.all.size() == n + most and f._asked.is_empty(), 5, "%d streams" % most); b.mark("wide")
	await b.wait_mark("dry"); spots.reverse(); f.turns = 1; for at in spots: await b.look_at(b.w.terrain.at(at)); await b.wait(0.2); if f._i == most and f._states.count(Pattern.FREE) > 0: break
	b.w.st.storage.plate = 9999; b.mouse(true); b.mouse(false); b.ok(f._asked.size() == 1, "this side believes that it can be paid"); await b.until(func(): return f._asked.is_empty(), 3, "the host to say no"); b.ok(f._shake > 0.0 and b.w.fac.all.size() == n + most, "refused: the light goes and the card shakes"); f.unhang(); b.mark("refused"); await b.until(func(): return f.heads.size() == 1, 3, "the large one to be erased"); await _page(b)
	await _click(b, "Take it up"); b.ok(f.up == f.heads[0][0] and b.w.hud.win == null, "the stone in hand at once"); var h: int = b.friend(); var him := func() -> Vector3: return b.w.ents.people[h].pos
	await b.walk_to(him.call(), 1.8); await b.look_at(him.call() + Vector3.UP * 1.2); await b.until(func(): return p.target.get("use", "") == "give", 2, "to be asked whether to give it"); await b.press(KEY_E); b.ok(f.up == 0, "out of the hands at once"); b.mark("given")
	await b.until(func(): return b.w.ents.people[h].anim >> 5 == Figures.TABLETS or _broken(b), 3, "the host to be seen with it"); await b.until(func(): return _broken(b) and _reads(b, SAID), 5, "the guest to read who broke it"); b.ok(f.heads[0][5] == MANY, "the list still has it"); b.mark("read")
