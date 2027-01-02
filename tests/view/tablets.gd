extends "res://tests/view_spec.gd"
## Tablets as they are carved, hung and laid.

## Who may not erase a tablet has a button that does nothing, and learns of it while the page is open.
func test_tablet_page() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var w: World = r.w; var tell := func(may: Array) -> void: w.on_message("tablets", range(2).map(func(i): return [i + 1, ["Mill", "Hall"][i], "Ann", 2, 2, 4, true, 0, may[i]])); r.go.call(0.1)
	var gone := func() -> Array: return w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Erase").map(func(b): return b.disabled)
	tell.call([false, true]); w.hud.open("tablets"); r.go.call(0.3); ok(gone.call() == [false, true], "the newest first, and hers: %s" % [gone.call()]); tell.call([true, true]); r.go.call(0.3); ok(gone.call() == [false, false], "Ann is gone, and you have the hour: %s" % [gone.call()])
	w.hud.close(); _leave(r); w.queue_free(); await get_tree().process_frame

## A tablet is paid ticks after the host has heard of it, when all of it is asked and what was laid before it is done. Until then the price stays off the stores you see.
func test_guess_tablet() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("tablets"); var part = s.parts.tablets; s.storage.plate = 9000
	var post := []; s.emit = func(m, d, to = 0): if to in [0, 1]: post.append([m, d])
	var tell := func() -> void: post.append(["state", bytes_to_var(var_to_bytes(s.views.slow_state()))]); for q in post: w.on_message(q[0], q[1])
	var clear := func() -> void: tell.call(); post.clear()
	for q in [["Many", 20], ["Few", 1]]: part._add(Pattern.sound({name = q[0], size = Vector2i(30, q[1]), rows = range(30 * q[1]).map(func(i): return ["belt1", i % 30, i / 30, 0, "", ""])})[0], "A")
	clear.call(); for h in part.list: f.bodies[h.id] = Pattern.unpack(part._raw(h))[0]
	var lay := func(id: int, at: Vector2i) -> int:   # asked for and seen as paid. The host has not heard of it
		f.unhang(); w.player.pos = w.terrain.at(Vector2(at) * 2.0); f.hang(id); f.at = at; var line = Net.multiplayer.multiplayer_peer; Net.multiplayer.multiplayer_peer = null; Net.sim = null; for i in 40: f._ask()
		var count: int = f._states.count(Pattern.FREE); f._wants = true; f._lay(); Net.sim = s; Net.multiplayer.multiplayer_peer = line; return count
	var seen := []; var hear := func(id: int, at: Vector2i) -> void: s.request(1, "tablet_lay", [id, at, 0]); s.players[1].seq = Net.sent
	var run := func(count: int) -> void: for i in count: s.tick(); clear.call(); seen.append(w.st.storage.plate)
	# a large one with a small one behind it
	s.players[1].pos = w.terrain.at(Vector2(80, 80)); var had: int = s.storage.plate; var many: int = lay.call(1, Vector2i(40, 34)); var few: int = lay.call(2, Vector2i(40, 60)); ok(many > 400 and few > 10 and w.st.storage.plate == had - many - few, "paid at once: %d and %d, %d of %d left" % [many, few, w.st.storage.plate, had])
	hear.call(1, Vector2i(40, 34)); hear.call(2, Vector2i(40, 60)); run.call(30); ok(seen.all(func(x): return x == had - many - few), "and never back: %s" % [seen]); ok(s.storage.plate == had - many - few and f._asked.is_empty() and w.guess.spent.is_empty(), "as the host has it: %d" % s.storage.plate)
	# refused: all of it is back, and so it is when nobody answers
	seen.clear(); had = s.storage.plate; many = lay.call(1, Vector2i(40, -60)); ok(many > 100 and w.st.storage.plate == had - many, "again"); s.storage.plate = 10; hear.call(1, Vector2i(40, -60)); s.storage.plate = 10; run.call(6); ok(seen.back() == 10 and f._asked.is_empty() and w.guess.spent.is_empty(), "too dear: %s" % [seen])
	s.storage.plate = had; clear.call(); many = lay.call(1, Vector2i(40, -60)); clear.call(); ok(w.st.storage.plate == had - many, "on its way"); f._let_go(f._asked[0]); ok(w.st.storage.plate == had and w.guess.spent.is_empty(), "nobody has answered: %d of %d" % [w.st.storage.plate, had])
	f.unhang(); s.emit = func(_m, _d, _p = 0): pass; leave(w)
## Mirrored as you see it, from wherever you look, and what hangs is what will stand: turned pieces, none of them a mirror image itself.
func test_tablet_mirrored_light() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("tablets"); var p := w.player; var part = s.parts.tablets; for k in Data.ITEMS: s.storage[k] = 9000
	part._add(Pattern.sound({name = "Mill", size = Vector2i(6, 4), rows = [["port", 0, 0, 0, "0", ""], ["belt1", 1, 0, 0, "", ""], ["belt1", 2, 0, 1, "", ""], ["belt1", 2, 1, 0, "", ""], ["smelter", 3, 0, 0, "plate", ""], ["floor", 0, 3, 0, "", ""], ["panel", 0, 3, 0, "", ""], ["window", 0, 3, 1, "", ""]]})[0], "A")
	var id: int = part.list[-1].id; f.bodies[id] = Pattern.unpack(part._raw(part.list[-1]))[0]; var count: int = f.bodies[id].rows.size(); ok(count == 8, "%d pieces" % count)
	ok(not f.command("mirror") and w.command("mirror") == null and f.turns == 0, "nothing hangs, nothing is mirrored")
	var ask := func() -> void: for i in 20: f._ask()
	for q: Vector2i in [Vector2i(40, 34), Vector2i(40, 60), Vector2i(40, -60), Vector2i(60, 20), Vector2i(-50, 40)]:   # room for it both as it was carved and on its side
		var st := PackedByteArray(); Pattern.check(w.fac, s.techs, Pattern.order(Pattern.way(f.bodies[id], 5).rows), q, st, 0, count)
		f.unhang(); p.pos = w.terrain.at(Vector2(q) * 2.0); s.players[1].pos = p.pos; f.hang(id); f.at = q; ask.call(); if st.count(Pattern.FREE) == count and f._states.count(Pattern.FREE) == count: break
	ok(f.mode == f.HANG and f._states.count(Pattern.FREE) == count, "room for it: %s" % [f._states]); ok(f.hint().contains("{mirror} mirror") and f.pad_mode() == "hang", "it says how"); var plain = f._g; plain.visible = true
	p.yaw = 0.0; ok(w.command("mirror") == f and f.turns == 4 and f._g != plain and f._g.visible and not plain.visible, "left for right, in a light of its own: %d" % f.turns); p.yaw = PI; f.command("mirror"); ok(f.turns == 0 and f._g == plain and plain.visible, "from behind it is the same, so it is back: %d" % f.turns)
	p.yaw = PI * 0.5; f.command("mirror"); ok(f.turns == 6, "from the side the other two change places: %d" % f.turns); f.command("turn"); ok(f.turns == 7, "turned: %d" % f.turns); f.command("turn"); f.command("turn_back"); ok(f.turns == 7, "and back: %d" % f.turns)
	f._wants = true; f.command("mirror"); ok(f.turns == 7, "not what is being laid"); f._wants = false; f.command("turn"); f.command("turn"); ok(f.turns == 5, "a quarter, mirrored: %d" % f.turns); ask.call(); ok(f._states.count(Pattern.FREE) == count, "it has room this way, too: %s" % [f._states])
	# what each piece looks like while it hangs
	var rows: Array = f._way(f.turns).rows; var to: Vector2i = f.at; var hung := []; var stand: Transform3D = f._stand(to, f.turns)
	for r in rows:
		var l = f._g.leaves[r[0]][0]; var k: int = f._g.slot[r[6]] * 16; var b: PackedFloat32Array = l.buf
		hung.append([stand * Transform3D(Vector3(b[k], b[k + 4], b[k + 8]), Vector3(b[k + 1], b[k + 5], b[k + 9]), Vector3(b[k + 2], b[k + 6], b[k + 10]), Vector3(b[k + 3], 0, b[k + 11])), l.xf])
	ok(hung.all(func(h): return signf(h[0].basis.determinant()) == signf(h[1].basis.determinant())), "none is a mirror image")
	var post := []; s.emit = func(m, d, for_ = 0): if for_ in [0, 1]: post.append([m, d])
	f._wants = true; f._lay(); ok(f._asked.size() == 1 and f._asked[0].where == [to, 5], "laid: %d on their way" % f._asked.size()); f.unhang(); ok(f._sides == [null, null] and f._g == null, "both lights are gone")
	for i in 5: s.tick()
	for m in post: w.on_message(m[0], m[1])
	ok(f._asked.is_empty(), "and the host is through with it"); s.emit = func(_m, _d, _p = 0): pass
	for fac: Factory in [s.fac, w.fac]: var st := PackedByteArray(); Pattern.check(fac, s.techs, rows, to, st, 0, count); ok(st.count(Pattern.SAME) == count, "%s has all of it: %s" % ["the host" if fac == s.fac else "your side", st])
	var flat := func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
	for i in count:
		var r: Array = rows[i]; if Pattern.layer(r[0]) >= 0: continue
		var b: Factory.B = w.fac.at(to + Vector2i(r[1], r[2])); if b == null: continue
		var is_: Transform3D = w.builds.transform_of(b) * hung[i][1]; var was: Transform3D = hung[i][0]; ok(flat.call(is_.origin).distance_to(flat.call(was.origin)) < 0.01 and range(3).all(func(j): return flat.call(is_.basis[j]).distance_to(flat.call(was.basis[j])) < 0.01), "%s stands as it hung: %s, %s" % [r[0], was, is_])
	leave(w)
func wipe_dir_(at: String) -> void:
	if not DirAccess.dir_exists_absolute(at): return
	for d in DirAccess.get_directories_at(at): wipe_dir_(at.path_join(d))
	for f in DirAccess.get_files_at(at): DirAccess.remove_absolute(at.path_join(f))
	DirAccess.remove_absolute(at)
## The page: this garden and your own shelf. Keep, carve here, lay from the shelf, rename, move, search.
func find_(w: World, text: String, under: Control = null) -> Array: return (under if under else w.hud.win).find_children("*", "Button", true, false).filter(func(b): return b.text == text and b.is_visible_in_tree())
func slab_(w: World, title_: String) -> Control:
	for e: LineEdit in w.hud.win.find_children("*", "LineEdit", true, false):
		if e.text != title_: continue
		var c: Control = e
		while not c is PanelContainer: c = c.get_parent()
		return c
	return null
func test_tablet_shelf_page() -> void:
	var was := Shelf.dir; Shelf.dir = "user://test_page/"; wipe_dir_("user://test_page"); var w := world(true); await frames(3); var s: Sim = Net.sim; var f = w.feature("tablets"); f.shelf = Shelf.new(); f._tab = 0; f._folder = ""; var part = s.parts.tablets; for k in Data.ITEMS: s.storage[k] = 9000
	var mill := {name = "Mill", size = Vector2i(3, 3), rows = [["belt1", 0, 0, 0, "", ""], ["belt1", 1, 0, 0, "", ""]]}; part._add(Pattern.sound(mill)[0], "Ada"); part._add(Pattern.sound({name = "Oven", size = Vector2i(2, 2), rows = [["belt1", 0, 0, 0, "", ""]]})[0], "Ada"); await seconds(3.0)
	w.player.pos = w.terrain.at(Vector2(80, 80)); s.players[1].pos = w.player.pos; w.hud.open("tablets"); await seconds(0.6)
	ok(find_(w, "Keep").size() == 2, "each can be kept: %d" % find_(w, "Keep").size()); find_(w, "Keep", slab_(w, "Mill"))[0].pressed.emit(); await frames(3)
	ok(f.shelf.all().size() == 1 and FileAccess.file_exists("user://test_page/Mill.txt") and find_(w, "Kept", slab_(w, "Mill")).size() == 1 and find_(w, "Kept")[0].disabled, "kept: %s" % [f.shelf.all().map(func(e): return e.name)])
	# searching
	var search: LineEdit = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "search")[0]; search.grab_focus(); search.edit(); search.text = "ov"; search.text_changed.emit("ov"); await frames(2)
	ok(not slab_(w, "Mill").visible and slab_(w, "Oven").visible and search.is_editing(), "only what fits, and you go on typing")
	f.redraw(); await seconds(0.3); search = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "search")[0]; ok(search.text == "ov" and search.is_editing() and not slab_(w, "Mill").visible, "also when the page is made anew: %s %s" % [search.text, search.is_editing()])
	search.text = ""; search.text_changed.emit(""); search.release_focus()
	# the shelf
	f._turn_to(1); await seconds(0.3); ok(slab_(w, "Mill") != null and slab_(w, "Oven") == null and find_(w, "Carve new").is_empty() and find_(w, "All").is_empty(), "your shelf: no folder yet, nothing to carve")
	var here: Button = find_(w, "In this garden")[0] if find_(w, "In this garden") else null; ok(here != null and here.disabled, "the garden has the very same")
	# renaming, and it is no longer the same
	var title_: LineEdit = slab_(w, "Mill").find_children("*", "LineEdit", true, false)[0]; title_.text = "Press"; title_.focus_exited.emit(); await seconds(0.3); ok(f.shelf.all()[0].name == "Press" and FileAccess.file_exists("user://test_page/Press.txt") and slab_(w, "Press") != null, "renamed: %s" % f.shelf.trouble)
	ok(find_(w, "Carve here").size() == 1 and not find_(w, "Carve here")[0].disabled, "so the garden lacks it"); find_(w, "Carve here")[0].pressed.emit(); await seconds(0.3)
	ok(part.list.size() == 3 and part.list[-1].name == "Press", "carved here: %s" % [part.heads()]); ok(find_(w, "In this garden").size() == 1, "and it says so")
	# moving into a new folder
	find_(w, "Move")[0].pressed.emit(); await frames(3); var into: LineEdit = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "folder")[0]; into.text_submitted.emit("Iron"); await seconds(0.3)
	ok(f.shelf.folders() == ["Iron"] and FileAccess.file_exists("user://test_page/Iron/Press.txt") and find_(w, "All").size() == 1 and find_(w, "Iron").size() == 1, "in a folder of its own: %s %s" % [f.shelf.folders(), f.shelf.trouble])
	find_(w, "Iron")[0].pressed.emit(); await frames(3); ok(f._folder == "Iron" and slab_(w, "Press") != null, "which can be opened")
	search = w.hud.win.find_children("*", "LineEdit", true, false).filter(func(e): return e.get_meta("key", "") == "search")[0]; search.text = "iro"; search.text_changed.emit("iro"); ok(slab_(w, "Press").visible, "and found by the folder's name"); search.text = ""; search.text_changed.emit("")
	# lay: the garden has none of it, so it is carved and hangs
	s.request(1, "tablet_erase", [part.list[-1].id]); await seconds(1.5); ok(part.list.size() == 2 and find_(w, "Carve here").size() == 1, "gone from the garden")
	find_(w, "Lay")[0].pressed.emit(); await seconds(1.0); ok(part.list.size() == 3 and f.mode == f.HANG and f._what == part.list[-1].id and w.hud.win == null, "carved here and hung: %d %d" % [part.list.size(), f.mode])
	f.unhang(); w.hud.open("tablets"); await seconds(0.3); find_(w, "Lay")[0].pressed.emit(); await seconds(0.5); ok(part.list.size() == 3 and f.mode == f.HANG, "what is there is hung, not carved twice: %d" % part.list.size()); f.unhang()
	# the garden's list: a new name, and a new pattern
	f._tab = 0; w.hud.open("tablets"); await seconds(0.6); title_ = slab_(w, "Oven").find_children("*", "LineEdit", true, false)[0]; title_.text = "Kiln"; title_.focus_exited.emit(); await seconds(0.3); var oven: Dictionary = part.list[1]; ok(oven.name == "Kiln" and f._head_of(oven.id)[1] == "Kiln" and f.bodies[oven.id].name == "Kiln", "renamed in the garden")
	var at := Vector2i(40, 40); for i in 3: s.fac.add("belt1", at + Vector2i(i, 0), 0); w.placed([9000 + i, "belt1", at + Vector2i(i, 0), 0, 40.0, "", ""], false)
	w.player.pos = w.terrain.at(Vector2(at) * 2.0); s.players[1].pos = w.player.pos; w.hud.close(); f._carve_anew(oven.id); ok(f.mode == f.CARVE, "carving again"); f._frame.rect = Rect2i(at, Vector2i(3, 1)); f._n = 3; f._frame.drawn = true; w.player.control = true; f.release(); await frames(2)
	ok(f.mode == f.NONE and w.hud.win != null and f.bodies[oven.id].rows.size() == 3 and f._head_of(oven.id)[5] == 3, "drawn anew, no name asked, seen at once"); await seconds(2.0); ok(part.list[1].n == 3 and part.list[1].name == "Kiln" and f.bodies[oven.id].rows.size() == 3 and not f._loose.has(oven.id), "and as the host has it")
	w.hud.close(); f._carve_anew(oven.id); f.unhang(); ok(f._redraw_id == 0, "Esc leaves the old one"); await frames(2)
	f._tab = 0; f.shelf = Shelf.new(); wipe_dir_("user://test_page"); Shelf.dir = was; leave(w)
