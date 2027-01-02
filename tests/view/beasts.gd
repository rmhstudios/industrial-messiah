extends "res://tests/view_spec.gd"
## The beasts as one meets, feeds and names them.

# ---------------------------------------------------------------- the beasts of the field
## Somebody on open land with one beast before them, told of it as by a host. `see` lets time pass, `look` turns to it and that many degrees past it.
func _meadow(kind: String, count := 1) -> Dictionary:
	var r: Dictionary = await _shore(Vector2(300, 0)); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; s.raid_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; s.parts.land.fix(1.0); s.players[1].pack = {}; p.yaw = 0.0; p.view.first_person = true
	var f: Feature = w.feature("beasts"); var b: Beasts = s.parts.beasts; b.open(); var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w.on_message(m, d)
	var go: Callable = r.go   # by itself: a function in `r` that holds `r` would keep it, and the world, for good
	r.see = func(sec: float, each := Callable()) -> void:
		var last := [-1.0]; go.call(sec, func():
			if s.time - last[0] >= 0.19: last[0] = s.time; f.swift(b.swift(s.players[1])); var q: Sim.P = s.players[1]; w.on_message("me", [q.hp, q.pack, q.dead, q.shield_hp, 100.0, q.seq])
			if each: each.call())
	r.look = func(id: int, past := 0.0) -> void: var at: Vector3 = f._place_of(id) + Vector3.UP * 0.6; var to: Vector3 = at - (p.pos + Vector3.UP * 1.66); p.yaw = atan2(-to.x, -to.z) + deg_to_rad(past); p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	r.id = b.bring(kind, p.p2() + Vector2(0, -4.5), count); r.f = f; r.b = b; r.said = said; r.see.call(1.0); return r
func _toasts(w: World) -> Array: return w.hud.toasts.get_children().filter(func(c): return not c.is_queued_for_deletion()).map(func(c): return c.find_children("*", "Label", true, false)[0].text)
## Whoever meets a beast first finds its name: the field, the ring, a refusal, and what everybody reads.
func test_beast_field() -> void:
	var r: Dictionary = await _meadow("hart"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b
	ok(f._place_of(r.id).distance_to(s.terrain.at(beast_(b, r.id))) < 0.6, "seen where it is: %s" % [f.near]); var a := w.garden._wade(p.pos); ok(Array(a).any(func(q): return Vector3(q.x, q.y, q.z).distance_to(f._place_of(r.id)) < 0.1), "the grass makes way for it: %s" % a); ok(f.treads(p.pos + Vector3(90, 0, 0)).is_empty(), "not for one far away"); r.look.call(r.id); r.see.call(0.3); ok(p.target.get("text", "") == "Name this beast" and not p.target.has("late"), "at your crosshair: %s" % p.target)
	r.look.call(r.id, 10.0); r.see.call(0.1); ok(p.target.get("use", "") == "name" and p.target.has("aside"), "a little beside it: %s" % p.target); r.look.call(r.id, 20.0); r.see.call(0.1); ok(p.target.get("use", "") != "name", "not when you look elsewhere"); r.look.call(r.id)
	r.see.call(0.1); r.key.call(KEY_E, true); r.see.call(0.1); ok(f.open_ and f.plate.is_visible_in_tree() and f.busy() and not p.control and b.asks.has("hart"), "the field is open and it is yours to find"); ok(p.target.is_empty(), "nothing else is offered"); r.key.call(KEY_E, false); ok(f.edit.has_focus() and f.edit.max_length == 24, "ready to write")
	f.edit.text = "x"; f.edit.text_submitted.emit("x"); r.see.call(0.2); ok(f.open_ and f.edit.text == "x" and _toasts(w).has("At least two letters"), "refused, and what you wrote stays: %s" % [_toasts(w)])
	var at := p.pos; p.pos += Vector3(13, 0, 0); r.see.call(0.1); ok(not f.open_ and p.control and b.asks.is_empty() and not f.plate.visible, "walked away: somebody else may"); p.pos = at; r.see.call(0.4); r.look.call(r.id); r.see.call(0.1); p.use.now(); r.see.call(0.1); ok(f.open_, "again"); r.key.call(KEY_ESCAPE, true); r.key.call(KEY_ESCAPE, false); ok(not f.open_ and p.control and w.hud.win == null, "Escape closes it and nothing else"); r.see.call(0.3); ok(b.asks.is_empty(), "and lets go of it")
	var bo := s.join(2, "Bo {use} %s"); bo.pos = p.pos; s.request(2, "name_ask", [r.id]); r.look.call(r.id); r.see.call(0.1); p.use.now(); r.see.call(0.2); ok(not f.open_ and p.control and _toasts(w).has("Bo use %s is finding a name for it"), "somebody was first: %s" % [_toasts(w)]); ok(p.target.get("text", "") == "Bo use %s is finding a name for it" and p.target.use == "", "said there, too: %s" % p.target)
	s.request(2, "name_drop", ["hart"]); f._taken.clear(); r.see.call(0.1); p.use.now(); r.see.call(0.1); f.edit.text = "[b]100 %d {kneel}[/b]"; f._give(); r.see.call(0.2); ok(not f.open_ and b.given.hart[0] == "100 %d kneel" and f.given.hart == ["100 %d kneel", "Asher", s.day()], "named: %s" % [f.given])
	ok(_toasts(w).has("And Asher called it 100 %d kneel; and that was the name thereof."), "everybody reads it: %s" % [_toasts(w)]); ok(p.target.get("text", "") == "100 %d kneel   {kneel} beside it with 5 raw manna", "and what to do now: %s" % p.target); f.given.hart[0] = "early"; ok(b.given.hart[0] == "100 %d kneel", "the rules keep their own")
	s.request(1, "name_set", ["hart", ""]); r.see.call(0.2); ok(f.given.is_empty() and p.target.get("use", "") == "name", "the host took it away"); f._open("hart"); f._left = 0.05; r.see.call(0.1); ok(not f.open_ and p.control and _toasts(w).has("You took too long to find a name"), "time runs out"); _leave(r); w.queue_free(); await get_tree().process_frame
## Keys as a keyboard sends them: a letter stays a letter in the field, also after a refusal, and F1 does not take the field out of the picture.
func test_beast_letters() -> void:
	var r: Dictionary = await _meadow("hart"); var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var h = w.hud; r.look.call(r.id); r.see.call(0.3)
	var tap := func(k: Key, c := "") -> void:
		for down in [true, false]: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.unicode = c.unicode_at(0) if c and down else 0; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	h.root.visible = false; tap.call(KEY_E, "e"); r.see.call(0.1); await get_tree().process_frame; ok(f.open_ and f.plate.is_visible_in_tree() and f.edit.text == "" and f.edit.is_editing(), "open, also with nothing else in the picture: \"%s\"" % f.edit.text)
	tap.call(KEY_X, "x"); tap.call(KEY_ENTER); r.see.call(0.1); await get_tree().process_frame; ok(f.open_ and f.edit.text == "x" and _toasts(w).has("At least two letters"), "refused: \"%s\" %s" % [f.edit.text, _toasts(w)]); tap.call(KEY_B, "b"); r.see.call(0.1); ok(f.edit.text == "xb" and h.win == null, "B is a letter: \"%s\"" % f.edit.text)
	tap.call(KEY_F1); r.see.call(0.1); ok(f.open_ and f.plate.is_visible_in_tree(), "F1 waits"); tap.call(KEY_ESCAPE); r.see.call(0.1); ok(not f.open_ and p.control and not h.root.visible, "closed, and the picture is as it was"); tap.call(KEY_F1); ok(h.root.visible, "F1 again"); _leave(r); w.queue_free(); await get_tree().process_frame
## A friend's beast, or a wild one with a name, takes nothing from the machine behind it. One without a name does: there E asks for it.
func test_beast_aim() -> void:
	var r: Dictionary = await _meadow("ass"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; var at := Factory.tile(p.pos + Vector3(0, 0, -9)); var m: Factory.B = r.put.call("smelter", at); var q: Vector2 = m.center()
	var ahead: float = b.swift(s.players[1]).decode_u32(0) / 1000.0 - s.time; var aim := func(whose: int) -> void:   # a beast that stands still between you and the smelter, `whose` 128: somebody's
		p.pos = s.terrain.at(q + Vector2(0, 8.2)); p.yaw = 0.0; p.pitch = -0.27; var last := [-1.0]
		r.go.call(0.6, func(): if s.time - last[0] >= 0.19: last[0] = s.time; var l := Stage.beasts(s.time + ahead + 0.2, [["ass", q + Vector2(0, 4.6), 1.0, 0, 0.0, 0.0]]); l[6] |= whose; f.swift(l))
	var behind := func() -> bool: return p.target.get("b") != null and p.target.b.id == m.id and p.target.get("use", "") == "panel"
	aim.call(0); ok(p.target.get("use", "") == "name", "without a name: %s, %s, %s from %s" % [p.target, f.near, -p.cam.global_basis.z, p.cam.global_position]); f.given = {ass = ["Bill", "Asher", 1]}; aim.call(0); ok(behind.call(), "a wild one with a name: %s" % p.target); aim.call(128); ok(behind.call(), "a friend's: %s" % p.target)
	s.fac.remove(m); w.fac.remove(w.fac.all[m.id]); aim.call(0); ok(p.target.get("text", "").begins_with("Bill"), "with nothing behind it you read how it is tamed: %s, %s, %s, %s" % [p.target, f.near, f.aim(p.cam.global_position, -p.cam.global_basis.z), p.pos]); _leave(r); w.queue_free(); await get_tree().process_frame
## Eight friends in the grass leave room for the beasts.
func test_beast_grass() -> void:
	var r: Dictionary = await _meadow("lamb", 3); var w: World = r.w; var s: Sim = r.s; for i in 7: s.join(i + 2, "P%d" % i).pos = r.p.pos + Vector3(i - 3, 0, 2)
	r.see.call(0.8); var a := Array(w.garden._wade(r.p.pos)); var count := func(l: Array) -> int: return a.filter(func(q): return l.any(func(o): return Vector3(q.x, q.y, q.z).distance_to(o) < 0.1)).size()
	ok(count.call(w.ents.people.values().filter(func(o): return o.has("at")).map(func(o): return o.at)) == 8 and count.call([r.f._place_of(r.id)]) == 1 and a.size() == 11, "eight people and three lambs: %s, %s, %s" % [a, r.f._place_of(r.id), w.ents.people.values().map(func(o): return o.get("at"))]); _leave(r); w.queue_free(); await get_tree().process_frame
## Two who press E at the same beast in the same moment: one of them may, the other loses nothing but the field.
func test_beast_both() -> void:
	var r: Dictionary = await _meadow("lamb", 2); var s: Sim = r.s; var f: Feature = r.f; var p: Player = r.p; s.join(2, "Bo").pos = p.pos; s.request(2, "name_ask", [r.id]); f._open("lamb"); f.edit.text = "Kev"; f._typed.lamb = "Kev"; Net.send("name_ask", [r.id]); r.see.call(0.2)
	ok(not f.open_ and p.control and r.b.asks.lamb[0] == 2, "Bo was first"); s.request(2, "name_drop", ["lamb"]); f._taken.clear(); f._open("lamb"); ok(f.edit.text == "Kev", "what you had written is still there"); f.drop(); r.see.call(0.1); s.request(2, "name_ask", [r.id]); s.request(2, "name_give", ["lamb", "Shaun"]); r.see.call(0.1); f._open("lamb"); f.edit.text = "Late"; f._give(); r.see.call(0.1)
	ok(r.b.given.lamb[0] == "Shaun" and _toasts(r.w).has("Somebody has already named it Shaun"), "a late one is answered: %s" % [_toasts(r.w)]); f.drop(); _leave(r); r.w.queue_free(); await get_tree().process_frame
## On your knees beside it: a ring fills, five raw manna are gone and it is yours. A friend who has fallen comes first.
func test_beast_kneel() -> void:
	var r: Dictionary = await _meadow("ass"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; s.request(1, "name_ask", [r.id]); s.request(1, "name_give", ["ass", "Bill"]); p.pos = s.terrain.at(beast_(b, r.id) + Vector2(0, 3.0)); r.see.call(0.4); ok(f.given.has("ass"), "named")
	r.key.call(KEY_ALT, true); r.see.call(1.0); ok(p.anim & 31 == Figures.KNEEL and not f._tamer.visible, "with empty hands nothing happens"); s.players[1].pack = {raw_spice = 6}; r.see.call(1.5); ok(f._tamer.visible and f._tamer.value > 0.2 and f._tamer.value < 0.9 and b.mine.is_empty(), "the ring fills: %.2f" % f._tamer.value)
	r.key.call(KEY_ALT, false); r.see.call(0.3); ok(not f._tamer.visible and f._t == 0.0, "standing up ends it"); s.join(2, "Bo").pos = p.pos + Vector3(1, 0, 0); r.see.call(0.2); s.harm.kill_player(s.players[2]); r.see.call(0.6); r.key.call(KEY_ALT, true); r.see.call(1.0); ok(w.feature("lazarus").beside() == 2 and not f._tamer.visible and f._t == 0.0, "a friend who has fallen comes first")
	r.key.call(KEY_ALT, false); r.see.call(0.2); s.leave(2); r.see.call(0.6); ok(w.pack_max() == 120 and is_equal_approx(w.hud.r_pack.value, 0.05), "a pack of 120: %.3f" % w.hud.r_pack.value); r.id = b.bring("ass", p.p2() + Vector2(0, -2), 1); r.see.call(0.5); r.key.call(KEY_ALT, true); r.see.call(3.8); r.key.call(KEY_ALT, false); ok(b.mine.has(1) and s.players[1].pack == {raw_spice = 1} and f.mine == [r.id, "ass"], "yours: %s %s" % [b.mine, f.mine]); ok(_toasts(w).any(func(t): return t.begins_with("Bill follows you.")), "and it is said")
	ok(w.pack_max() == 180 and is_equal_approx(w.hud.r_pack.value, 1.0 / 180.0), "it carries 60 more"); s.storage.plate = 500; w.st.storage = s.storage; Net.sim = null; w.guess.act("withdraw", ["plate", 170]); Net.sim = s; ok(w.pack_load() == 171, "taken out at once: %d" % w.pack_load())
	r.see.call(3.0); r.look.call(r.id); r.see.call(0.3); ok(p.target.get("text", "") == "Send Bill away" and p.target.has("aside"), "or sent away: %s" % p.target); p.use.now(); ok(f.mine.is_empty() and w.pack_max() == 120, "at once"); r.see.call(0.7); ok(b.mine.is_empty() and f.mine.is_empty(), "for good"); _leave(r); w.queue_free(); await get_tree().process_frame
## With frogs in your hands you win no beast, and what you had begun is lost. In the darkness you read a name no farther off than you see.
func test_beast_plague() -> void:
	var r: Dictionary = await _meadow("ass", 1); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; var g := w.feature("plagues"); b.given.ass = ["Bill", "Asher", 1]; f.given = b.given.duplicate(true); s.players[1].pack = {raw_spice = 5}
	p.pos = s.terrain.at(beast_(b, r.id) + Vector2(0, 2.6)); r.see.call(0.4); r.key.call(KEY_ALT, true); r.see.call(1.6); ok(f._tamer.visible and f._t > 0.5, "the ring fills: %.1f" % f._t); g.on("frogs", [[1, 0, 1, false, p.pos.x, p.pos.z]]); r.see.call(0.1); ok(w.full() and p.anim & 31 == Figures.KNEEL and not f._tamer.visible and f._t == 0.0, "a frog in your hands: no ring, %.1f" % f._t)
	r.see.call(3.5); ok(b.mine.is_empty() and s.players[1].pack == {raw_spice = 5}, "and nothing is paid"); g.on("frogs", []); r.see.call(3.6); ok(b.mine.has(1), "with free hands it is yours"); r.key.call(KEY_ALT, false); r.see.call(0.3)
	ok(Data.HERD.name < Data.PLAGUE.darkness.sight and Data.HERD.tame < Data.PLAGUE.darkness.sight, "names end before sight does"); _leave(r); w.queue_free(); await get_tree().process_frame
## Two kneel at the same beast. Whoever comes second sees the ring empty when it is gone, and has the next one beside it without getting up.
func test_beast_taken() -> void:
	var r: Dictionary = await _meadow("ass", 1); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; b.given.ass = ["Bill", "Asher", 1]; f.given = b.given.duplicate(true); var two := b.bring("ass", beast_(b, r.id) + Vector2(1.6, 0.4), 1)
	p.pos = s.terrain.at(beast_(b, r.id) + Vector2(0, 2.6)); s.players[1].pack = {raw_spice = 5}; var bo := s.join(2, "Bo"); bo.pack = {raw_spice = 5}; bo.pos = p.pos; r.see.call(0.4); r.key.call(KEY_ALT, true); r.see.call(1.6); ok(f._with == r.id and f._t > 0.5, "on your knees beside the first: %d, %.1f" % [f._with, f._t])
	s.request(2, "tame", [r.id]); ok(b.mine.get(2) == r.id, "Bo was quicker"); r.see.call(1.0); ok(f._with != r.id and f._t < 1.1 and not f._done, "the ring begins again: %d, %.1f" % [f._with, f._t]); r.see.call(4.0); ok(b.mine.get(1) == two and f.mine == [two, "ass"], "and the other is yours: %s" % [b.mine]); r.key.call(KEY_ALT, false); _leave(r); w.queue_free(); await get_tree().process_frame
## A line that waits to be read changes with the book, and what was put right long after is not read aloud again.
func test_beast_line() -> void:
	var r: Dictionary = await _meadow("lion"); var w: World = r.w; var book: Feature = w.feature("chronicles"); book._lines.clear(); w.on_message("chronicle", [1, ["And Bo called it Leo; and that was the name thereof.", "And it rained."], 0]); ok(book._lines.size() == 2, "both wait")
	w.on_message("chronicle", [1, ["Therefore is the name of it called Aslan; and nobody asked the beast.", "And it rained."], 2]); ok(book._lines == ["And it rained."] and book.days[0][1].size() == 2 and "Aslan" in book.days[0][1][0], "the old one is not read any more: %s %s" % [book._lines, book.days]); book._lines.clear(); _leave(r); w.queue_free(); await get_tree().process_frame
## With rays there are no shadow maps: a beast that is not on this list floats over the grass. No card that can trace is asked.
func test_rays_beasts() -> void:
	var r: Dictionary = await _meadow("hart"); var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var b: Beasts = r.b; b.bring("dove", p.p2() + Vector2(3, -6), 1); b.bring("lion", p.p2() + Vector2(160, 0), 1); r.see.call(1.0); w.rt._build(); w.rt._frame(); var fx: RTEffect = w.rt.fx
	var got: Array = fx._dy.filter(func(d): return String(d[0]).begins_with("beast_")); ok(got.map(func(d): return d[0]) == ["beast_hart/body", "beast_dove/body"] and got.all(func(d): return fx.geos.has(d[0])), "both near ones: %s" % [got.map(func(d): return d[0])]); if got.is_empty(): _leave(r); w.queue_free(); return
	var x: Transform3D = got[0][1]; var v: PackedFloat32Array = f.view.buffer(1); ok(x.origin.distance_to(f._place_of(r.id)) < 0.05 and x.basis.x.is_equal_approx(Vector3(v[0], v[4], v[8])) and x.basis.z.is_equal_approx(Vector3(v[2], v[6], v[10])), "where it is drawn: %s" % x)
	# How much of each can throw a shadow at noon: what is higher than the sun's ray is when it begins to look for them. In the rays of a Mac, too
	var starts := func(path: String, pat: String) -> float: var m := RegEx.create_from_string(pat).search(FileAccess.get_file_as_string(path)); return float(m.get_string(1)) if m else 9.0
	var start: float = starts.call("res://scripts/rt/raygen.txt", "tlas, f, LOW, 0, 0, 0, o \\+ n \\* bias, ([0-9.]+)"); ok(start == starts.call("res://native/src/mac_rays.metal", "blocked\\(LOW, o \\+ n \\* bias, d, ([0-9.]+)f"), "the same on a Mac: %.2f" % start); var up: float = Data.sun_dir(0.5).y; var low := {}
	for k: String in Data.BEASTS:
		var vs := PackedVector3Array(); for m in Mats.model("beast_" + k): for i in m.mesh.get_surface_count(): vs.append_array(m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		var top := 0.0; for v3 in vs: top = maxf(top, v3.y)
		var from_: float = start if fx.layer.get("beast_%s/body" % k, 1) == 16 else 0.7; low[k] = snappedf(1.0 - from_ * up / top, 0.01)
	ok(low.lamb > 0.5 and low.fox > 0.5 and low.hare > 0.4 and low.raven > 0.2 and low.hart > 0.8, "the part of its height that throws a shadow at noon: %s" % low)
	# One that lies: its copy, which stands, goes down with it
	var g: Vector2 = p.p2() + Vector2(2, -5); for i in 16: f.swift(Stage.beasts(i * 0.1, [["lamb", g, 0.0, 4 if i > 2 else 0, 0.0, 0.0]])); f.step(0.1)
	var l: Array = f.bodies(p.pos, 120.0).filter(func(q): return q[0] == "beast_lamb"); var deep: float = f.view.buffer(0)[7] - l[0][1].origin.y if l else -1.0; ok(deep > 0.22 and deep < 0.28, "the copy of one that lies: %.2f m lower" % deep)
	p.within = true; f.step(0.0); w.rt._frame(); ok(not fx._dy.any(func(d): return String(d[0]).begins_with("beast_")), "none while you see the inside of a serpent"); p.within = false; ok(f._mms.all(func(m): return m.custom_aabb.has_volume()), "drawn wherever they are, though unused places lie in the middle of the world"); _leave(r); w.queue_free(); await get_tree().process_frame
## The dove shows manna, the hart lends its legs, a blow scares.
func test_beast_helps() -> void:
	var r: Dictionary = await _meadow("dove"); var w: World = r.w; var p: Player = r.p; var s: Sim = r.s; var f: Feature = r.f; var b: Beasts = r.b; b.given = {dove = ["Coo", "Asher", 1], hart = ["Bucky", "Asher", 1]}; f.given = b.given.duplicate(true)
	s.players[1].pack = {raw_spice = 10}; s.request(1, "tame", [r.id]); r.see.call(0.7); ok(f.own() == "dove", "a dove"); ok(f.marks().is_empty() and f.pace() == 1.0, "nothing yet"); var o := Data.erg_center(0); p.pos = s.terrain.at(o + Vector2(20, 10)); s.players[1].pos = p.pos; r.see.call(0.3)
	r.key.call(KEY_ALT, true); r.see.call(1.5); r.key.call(KEY_ALT, false); var best := s.spice.nat.richest(p.p2(), 150.0); var l: Array = f.marks(); ok(l.size() == 1 and l[0][1] == "Coo" and Vector2(l[0][0].x, l[0][0].z).distance_to(best) < 0.1, "it shows where: %s, %s" % [l, best]); ok(w.hud._marks().any(func(m): return m[1] == "Coo"), "in the picture")
	p.pos = s.terrain.at(best + Vector2(4, 0)); r.see.call(0.1); ok(f.marks().is_empty(), "found"); f._scouted(best); f._now += 61.0; r.see.call(0.1); ok(f.marks().is_empty(), "or forgotten"); f._scouted(Vector2.INF); f._scouted(Vector2.INF); ok(_toasts(w).count("No manna near") == 1, "said once: %s" % [_toasts(w)])
	s.request(1, "send_off", []); var id := b.bring("hart", p.p2() + Vector2(1, 2), 1); s.request(1, "tame", [id]); r.see.call(1.0); ok(f.own() == "hart" and is_equal_approx(f.pace(), 1.12), "faster beside the hart: %.2f" % f.pace()); f.near.clear(); ok(f.pace() == 1.0, "not without it")
	var fox := b.bring("fox", p.p2() + Vector2(0, -2), 1); r.see.call(0.6); w.blow(p.pos + Vector3(0, 0, -1.5), Vector3.FORWARD); r.see.call(1.2); ok(beast_(b, fox).distance_to(p.p2()) > 7.0, "a blow scares it: %.1f m" % beast_(b, fox).distance_to(p.p2())); ok(f.herds().any(func(g): return g[0] == "fox" and g[2] == 1), "on the map: %s" % [f.herds()]); _leave(r); w.queue_free(); await get_tree().process_frame
## The page: eight cards. Whoever decides about the world puts names right.
func test_beast_page() -> void:
	var r: Dictionary = await _meadow("lion"); var w: World = r.w; var s: Sim = r.s; var h = w.hud; var says := func() -> Array: return h.win.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	s.join(2, "Bo").pos = r.p.pos; s.request(2, "name_ask", [r.id]); s.request(2, "name_give", ["lion", "Leo"]); r.see.call(0.6); h.open("deeds"); for i in 30: h._frame(0.05)
	var to: Array = h.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Beasts"); ok(to.size() == 1, "from the deeds"); if to: to[0].pressed.emit()
	for i in 30: h._frame(0.05)
	ok(h.tab == "beasts" and says.call().count("a beast without a name") == 7 and says.call().any(func(t): return t == "by Bo, day %d" % s.day()) and says.call().has("Raiders flinch at it."), "eight cards: %s" % [says.call()]); var e: Array = h.win.find_children("*", "LineEdit", true, false); ok(e.size() == 1 and e[0].text == "Leo", "one name to put right")
	var book: Feature = w.feature("chronicles"); var kept: Array = book.pages.duplicate(); book.pages.clear(); for q in [["named", "Leo"], ["named", "Leon"], ["fell", "Leo"]]: book.pages.append({key = q[0], line = "And Bo called it %s; and that was the name thereof." % q[1], day = 1, tex = null, kept = 0})
	if e: e[0].text_submitted.emit("Aslan")
	r.see.call(0.2); for i in 30: h._frame(0.05)
	ok(book.pages.map(func(q): return q.key + q.line[17]) == ["namedn", "fell;"] or book.pages.size() == 2 and "Leon" in book.pages[0].line and book.pages[1].key == "fell", "its page is gone, no other: %s" % [book.pages]); book.pages.clear(); book.pages.append_array(kept)
	ok(says.call().has("Day %d" % s.day()) and not says.call().any(func(t): return t.begins_with("by ")), "and nobody is behind the new one: %s" % [says.call()])
	ok(r.b.given.lion == ["Aslan", "", s.day()] and h.tab == "beasts", "put right: %s" % [r.b.given]); var off: Array = h.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Take the name away"); ok(off.size() == 1, "or taken away"); if off: off[0].pressed.emit()
	r.see.call(0.2); for i in 30: h._frame(0.05)
	ok(r.b.given.is_empty() and says.call().count("a beast without a name") == 8, "by everybody read"); h.close(); _leave(r); w.queue_free(); await get_tree().process_frame
