extends Node
## Unit tests of what the player sees and touches, by the real classes in a real world without a screen. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func seconds(x: float) -> void: var e := Time.get_ticks_msec() + int(x * 1000.0); while Time.get_ticks_msec() < e: await get_tree().process_frame
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## A world as a host has it. `late`: with everything learnt, and stores full.
func world(late := false) -> World:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	if late:
		s.old_hub(); s.level = Data.PROPHECIES.size() - 1; s.credits = 1e8; for t in Data.TECHS: s.techs[t] = true
		for k in Data.ITEMS: s.storage[k] = 200
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); return w
func leave(w: World) -> void: Net.stop(false); w.free()
func scripts(at := "res://scripts") -> PackedStringArray:
	var r := PackedStringArray(); for d in DirAccess.get_directories_at(at): r.append_array(scripts(at + "/" + d))
	for f in DirAccess.get_files_at(at): if f.ends_with(".gd"): r.append(at + "/" + f)
	return r
## Everything a pattern's first group finds in the scripts, each once -> where.
func found(pattern: String, at := "res://scripts") -> Dictionary:
	var x := RegEx.create_from_string(pattern); var r := {}
	for f in scripts(at): for m in x.search_all(FileAccess.get_file_as_string(f)): r[m.get_string(1)] = f.get_file()
	return r

# ---------------------------------------------------------------- what scripts name must be there
func test_files_there() -> void:
	var all := found("\"(res://[A-Za-z0-9_./]+\\.[a-z0-9]+)\""); ok(all.size() > 40, "%d files named" % all.size())
	for f: String in all: ok(ResourceLoader.exists(f) or FileAccess.file_exists(f), "%s names %s" % [all[f], f])
	for b in Data.BUILDINGS: if Data.BUILDINGS[b].kind not in ["belt", "kit"]: ok(ResourceLoader.exists("res://assets/models/%s.glb" % b), "a model for %s" % b)
func test_sounds_there() -> void:
	var have := {}; for f in ResourceLoader.list_directory("res://assets/audio"): if f.ends_with(".ogg"): have[f.trim_suffix(".ogg").rstrip("0123456789")] = true
	var all := found("Sfx\\.play\\(\"([a-z_]+)\""); ok(all.size() > 40, "%d sounds named" % all.size())
	for s: String in all: ok(have.has(s), "%s plays %s" % [all[s], s])
	for s: String in Sfx.LOOPS: ok(have.has(s), "loop " + s)
	for s: String in ["wind", "storm"]: ok(have.has(s), s)
	for s in ["battle", "night", "work", "calm", "title"]: ok(ResourceLoader.exists("res://assets/audio/music_%s.ogg" % s), "music " + s)
## What one side says the other must know.
func test_heard() -> void:
	var client := ""; for f in scripts("res://scripts/client") + PackedStringArray(["res://scripts/net.gd"]): client += FileAccess.get_file_as_string(f)
	var said := found("emit\\.call\\(\"([a-z_]+)\""); said.merge(found("_emit\\(\"([a-z_]+)\"")); ok(said.size() > 35, "%d messages" % said.size())
	for m: String in said: ok(client.count("\"%s\"" % m) > (1 if said[m] == "net.gd" else 0), "%s says %s, nobody listens" % [said[m], m])
	var host := FileAccess.get_file_as_string("res://scripts/net.gd"); for f in scripts("res://scripts/sim"): host += FileAccess.get_file_as_string(f)
	var asked := found("Net\\.send\\(\"([a-z_]+)\""); asked.merge(found("guess\\.act\\(\"([a-z_]+)\"")); ok(asked.size() > 45, "%d requests" % asked.size())
	for a: String in asked: ok(host.contains("\"%s\"" % a), "%s asks for %s, the host does not know it" % [asked[a], a])
## Hints name keys and buttons, for each kind of controller.
func test_hints() -> void:
	var all := {}; for o in Data.OBJECTIVES: all[o.text] = o.id
	for t: String in found("\"([^\"\\n]*\\{[a-z]+\\}[^\"\\n]*)\""): all[t] = "script"
	ok(all.size() > 30, "%d hints" % all.size()); var x := RegEx.create_from_string("\\{([a-z_]+)\\}"); var kept := [Pad.on, Pad.sony]
	for t: String in all: for m in x.search_all(t): var a := m.get_string(1); ok(Pad.KEYS.has(a) or Pad.EXTRA.has(a) or Pad.find(a).size() > 0, "%s: {%s} in \"%s\" is no key" % [all[t], a, t.left(60)])
	for mode in [[false, false], [true, false], [true, true]]: Pad.on = mode[0]; Pad.sony = mode[1]; for o in Data.OBJECTIVES: ok(not Pad.say(o.text).contains("{"), "%s for %s: %s" % [o.id, mode, Pad.say(o.text)])
	Pad.on = kept[0]; Pad.sony = kept[1]

# ---------------------------------------------------------------- settings and small helpers
func test_settings() -> void:
	var kept := Settings.v.duplicate(); var was: int = Settings.preset
	for k in Settings.DEFS:
		var d: Array = Settings.DEFS[k]; ok(Settings.v.has(k), k + " has a value"); ok(d.size() == 7 and d[1] in ["Display", "Lighting", "World", "Game", "Controls", "Sound"], k + " is on a page")
		var inside := func(v) -> bool: return v >= 0 and v < d[4].size() if d[2] == "opt" else v >= d[4][0] and v <= d[4][1] if d[2] == "range" else v is bool or d[2] == "mic"
		ok(inside.call(d[3]), k + " starts inside its range"); ok(d[5].size() in [0, Settings.PRESETS.size()], k + ": a value for every preset"); for v in d[5]: ok(inside.call(v), "%s: preset value %s" % [k, v])
	for i in Settings.PRESETS.size(): Settings.use_preset(i); for k in Settings.DEFS: if Settings.DEFS[k][5]: ok(Settings.v[k] == Settings.DEFS[k][5][i], "%s at %s" % [k, Settings.PRESETS[i]])
	Settings.v = kept; Settings.preset = was; Settings.apply()
## The automatic preset ends where the card holds the pace, from wherever it starts, and is not talked into the same mistake twice.
func test_climb() -> void:
	var S = Settings.get_script(); for want in [16.67, 8.33]: for power in [0.3, 1.0, 3.0, 9.0, 30.0]: for start in 5:
		var i: int = start; var top := 99; var steps := 0
		while steps < 9:
			var j: int = S.climb(i, power * S.LOAD[i], want, top); steps += 1; if j < i: top = i
			if j == i: break
			i = j
		ok(steps < 7 and (i == 0 or power * S.LOAD[i] <= want), "%.1f ms at High, %.1f there: from %d to %d in %d" % [power, want, start, i, steps]); ok(i == 4 or i + 1 >= top or power * S.LOAD[i + 1] > want * 0.7, "and no lower than it must")
	ok(S.guess(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Apple M4 Max") == 3 and S.guess(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Apple M1") == 2 and S.guess(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "Intel UHD 620") == 1 and S.guess(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "RTX") == 3, "a first guess")
	for i in 5: var s: float = Settings.DEFS.scale[5][i]; ok(absf(S.STEPS[S.first_step(s)] - s) < 0.02, "%.2f has a step" % s)
	var kept: Dictionary = Settings.card.duplicate(); var on: bool = Settings.auto; Settings.auto = true; Settings.put("shadow", 2); ok(not Settings.auto, "a setting changed by hand ends it"); Settings.use_preset(3); Settings.auto = on; Settings.card = kept
func test_between() -> void:
	var S = Settings.get_script()
	for wide in [1280, 1920, 2560, 3024, 3840]: for every in [2, 3, 4]: for s in [1.0, 0.88, 0.77, 0.67, 0.59, 0.5]:
		var t: float = S.fit(s, wide, every); var r := int(8.0 * pow(float(wide) / int(wide * t), 2.0)); var met := {}; for i in r: met[i * every % r] = true
		ok(met.size() == r and t <= s and t > s - 0.09, "%d wide, 1 of %d drawn: %.2f becomes %.3f, %d of %d places in a pixel" % [wide, every, s, t, met.size(), r])
	ok(S.fit(0.77, 1920, 1) == 0.77, "every picture drawn: left alone")
	var a := Transform3D(Basis.from_euler(Vector3(-0.1, 3.1, 0)), Vector3(4, 2, 1)); var b := Transform3D(Basis.from_euler(Vector3(-0.1, -3.1, 0)), Vector3(5, 2, 1)); var c := Between.ahead(a, b, 1.0)
	ok(c.origin.is_equal_approx(Vector3(6, 2, 1)) and absf(angle_difference(c.basis.get_euler().y, -3.1 + TAU - 6.2)) < 0.01, "goes on the short way round"); ok(Between.ahead(a, b, 0.0).is_equal_approx(b), "and starts where it is")
	var w := Between.wide(Vector2i(1920, 1080)); ok(w.y == 1080 and w.x > 1920 and (w.x - 1920) % 2 == 0, "wider by whole pixels on both sides")
	var q := Between.new(); q.w = World.new(); ok(q.step(0.01) == 0.01, "off: every step is one of the world"); q.w.free(); q.free()
func test_words() -> void:
	ok(UI.clock(0.0) == "0:00" and UI.clock(61.4) == "1:01" and UI.clock(-5.0) == "0:00", "clock"); ok(UI.clock(3700.0).length() < 8, "hours: " + UI.clock(3700.0))
	for x in [0.0, 1.0, 999.0, 1000.0, 15300.0, 2.5e6, 7e8]: ok(UI.short(x).length() in range(1, 8), "short %s: %s" % [x, UI.short(x)])
	for a in [["10.1.2.3", true], ["192.168.0.9", true], ["172.16.0.1", true], ["172.40.0.1", false], ["8.8.8.8", false]]: ok(Invite.private(a[0]) == a[1], "%s at home: %s" % a)
	ok(Discord._fit("x".repeat(400)).length() == 128, "Discord takes 128 letters"); ok(Discord._many(1, "machine") == "1 machine" and Discord._many(3, "machine") == "3 machines", "one and many")
	for k in ["body", "title"]: for q in [400, 600, 800]: var f := UI.font(k, q); ok(f != null and f.get_string_size("Messiah", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > 30.0, "font %s %d" % [k, q])
	ok(Pad.zone(Vector2(0.1, 0.0), 0.15) == Vector2.ZERO and is_equal_approx(Pad.zone(Vector2(1.0, 0.0), 0.15).x, 1.0), "dead zone")
func test_probe() -> void:
	Probe.on = true; for i in 220: Probe.go(); Probe.lap("nothing"); Probe.next(i)
	ok(Probe.parts.has("nothing") and Probe.worst.size() < 30, "measures, and keeps only the worst: %d" % Probe.worst.size()); Probe.on = false; Probe.parts = {}; Probe.worst = []
## Files are read behind the menu, all of them, and let go again.
func test_ahead() -> void:
	Ahead._listed = false; Ahead._left = PackedStringArray(); Ahead.forget(); Ahead.hurry = true; var a := Ahead.new(); add_child(a); var e := Time.get_ticks_msec() + 60000; var folk := -1
	while not a.done() and Time.get_ticks_msec() < e: await get_tree().process_frame; if folk < 0 and a.folk(): folk = Ahead._kept.size()
	ok(a.done(), "all read"); ok(folk > 0 and folk < Ahead._kept.size(), "people first: %d of %d" % [folk, Ahead._kept.size()]); for k in Ahead._kept: ok(Ahead._kept[k] != null, "%s" % k)
	Ahead.forget(); ok(Ahead._kept.is_empty(), "let go"); Ahead.hurry = false; a.free()

# ---------------------------------------------------------------- menu and windows
func test_menu_pages() -> void:
	var m = load("res://scripts/client/menu.gd").new(); add_child(m); await frames(2); ok(m.page == "home", "starts at home")
	for p in ["new", "load", "join", "settings", "credits"]:
		m.go(p, false); await frames(2); ok(m.page == p, p); ok(Pad._targets(m.panel).size() > 0, p + " can be used with a controller"); m.pad_back(); await frames(2); ok(m.page == "home", p + " goes back")
	m.notice("Could not reach that server"); ok(m.note.text != "", "says what went wrong"); m.free()
## Every window at the start of a game and at its end: it opens, has something to choose and closes without a trace.
func test_windows() -> void: await _windows(false)
func test_windows_late() -> void: await _windows(true)
func _windows(late: bool) -> void:
	var w := world(late); await frames(3); var h = w.hud; var here := h.root.get_child_count() as int
	for t: String in h.ORDER + ["garage", "airfield", "workshop", "pause", "crew", "invite", "settings", "rules"] + w.features.keys().filter(func(f): return not w.features[f].page().is_empty()):
		h.open(t); if t == "market" and not late: ok(h.win == null, "no market without a mast"); continue
		for i in 90: if h.nxt or h.cur.get("jobs", []): await get_tree().process_frame
		ok(is_instance_valid(h.win) and h.tab == t, t + " opens"); if not is_instance_valid(h.win): continue
		ok(not h.cur.jobs, t + " is complete"); ok(h.win.find_children("*", "Label", true, false).any(func(l): return l.text != ""), t + " says something"); if t != "rules" and t != "crew": ok(Pad._targets(h.win).size() > 0, t + " can be used with a controller")
		var s: Vector2 = h.win.size * h.win.scale; ok(s.x <= h.root.size.x + 1.0 and s.y <= h.root.size.y + 1.0, "%s fits: %s in %s" % [t, s, h.root.size]); h.close(); await frames(1); ok(h.win == null and w.player.control, t + " closes")
	if late:
		for i in 4: h.market_tab = i; h.open("market"); h.market_tab = i; h._rebuild(); await frames(2); ok(is_instance_valid(h.win), "market page %d" % i)
		for i in Data.CATS.size(): h.open("build"); h.cat = i; h._rebuild(); await frames(2); ok(is_instance_valid(h.win), "build page %d" % i)
		h.close()
	await seconds(0.6); ok(h.root.get_child_count() <= here + h.KEEP.size() + 14, "nothing piles up: %d, then %d" % [here, h.root.get_child_count()]); leave(w)
## Every message a host may send, to the world and what stands on the screen.
func test_messages() -> void:
	var w := world(true); await frames(2); var h = w.hud; var p: Vector3 = w.player.pos
	h.on_message("toast", ["Hello", "good"]); h.on_message("toast", ["No", "bad"]); h.on_message("chat", ["Eve", "hi"]); ok(h.find_children("*", "Label", true, false).any(func(l): return l.text.contains("hi")), "chat is shown")
	for i in Data.PROPHECIES.size(): h.on_message("prophecy", i)
	h.on_message("finale", {time = 9000.0, earned = 1e6, kills = 7, made = {plate = 40}}); h._stay(); ok(w.player.control, "and after the end it goes on"); w._on("obj", [3, 0.5]); ok(w.obj == [3, 0.5], "goal"); w._on("hurt", [12.0]); ok(w.hurt > 0.0, "a blow shows"); w._on("died", null); w._on("spawn", p + Vector3(3, 0, 0)); ok(not w.player.dead and w.player.pos == p + Vector3(3, 0, 0), "back on your feet")
	w._on("active", PackedInt32Array()); w._on("stuck", PackedInt32Array([7, -1])); ok(w.stuck == {7: -1}, "stuck"); w._on("look", [9, Look.any(4)]); ok(w.looks.has(9), "a look")
	for i in 40: await get_tree().process_frame
	leave(w)

# ---------------------------------------------------------------- the world
## All that can be built stands, turns and goes again, and leaves nothing behind.
func test_buildings_seen() -> void:
	var w := world(true); await frames(2); var before := w.fac.all.size(); var id := 1 << 20; var at := Vector2i(60, 60); var ids := []
	for b: String in Data.BUILDINGS:
		if b == "hub" or Data.BUILDINGS[b].kind == "kit": continue
		for r in 4:
			id += 1; at.x += Data.BUILDINGS[b].get("size", 1) + 1; if at.x > 100: at = Vector2i(60, at.y + 7)
			w.placed([id, b, at, r, 1.0, "", ""], false); var q: Factory.B = w.fac.all.get(id); ok(q != null, "%s stands" % b); if q == null: continue
			ids.append(id); ok(w.builds.transform_of(q).is_finite() and not is_zero_approx(w.builds.transform_of(q).basis.determinant()), "%s turned %d" % [b, r]); ok(ResourceLoader.exists("res://assets/models/%s.glb" % w.builds.shape(q)), "%s is drawn as %s" % [b, w.builds.shape(q)])
	for i in 10: w.builds.update(0.1, w.player.pos); await get_tree().process_frame
	for i in ids: w.gone(i, false)
	for i in 30: w.builds.update(0.2, w.player.pos)
	ok(w.fac.all.size() == before, "all gone again: %d, then %d" % [before, w.fac.all.size()]); leave(w)
func test_land_on_map() -> void:
	var w := world(); await frames(2); var h = w.hud; h.open("map"); await frames(2); var said: Array = h.win.find_children("*", "Label", true, false).map(func(l): return l.text); ok("Alive" in said and "Withered" in said, "the map says which is which")
	var a := UI.GROWN.get_luminance(); var b := UI.STRAW.get_luminance(); ok(absf(a - b) > 0.25, "light and dark, too: %.2f, %.2f" % [a, b]); ok(absf(UI.STRAW.h - UI.BAD.h) > 0.08, "and nobody takes it for a raider"); h.close(); leave(w)
## Land in a staged picture is as it would be after a long time with all that stands there.
func test_staged_land() -> void:
	var w := world(); var s: Sim = Net.sim; var film = load("res://tools/trailer/shots.gd").new()
	for q in ["film", "hub", "vista"]:
		s.old_hub(); s.parts.land.fix(1.0); s.parts.land.fix(-1.0)
		if q == "film": film.a = {trailer = film.shots().keys().filter(func(k): return film.shots()[k].get("base"))[0]}; film.prepare(s)
		else: Director.prepare({shot = q, taken = "0.9"})
		var a: PackedByteArray = s.parts.land.nat.bytes(); s.parts.land.settle(); ok(a == s.parts.land.nat.bytes() and a.count(255) < 64500, "%s is at rest, %d places whole" % [q, a.count(255)])
	film.free(); leave(w)
## What you ask for shows at once. The host's word takes its place, or takes it back.
func test_guess() -> void:
	var w := world(true); await frames(2); var g := w.guess; var at := Vector2i(40, 40); var sim: Sim = Net.sim; Net.sim = null   # as a guest
	var had := w.fac.all.size(); g._put(5, "wall", at, 0); ok(w.fac.all.size() == had + 1, "it stands at once"); var temp: int = w.fac.all.keys().max(); ok(temp >= Guess.TEMP, "under a number of its own")
	w._on("badd", [4711, "wall", at, 0, 1.0, "", ""]); ok(w.fac.all.has(4711) and not w.fac.all.has(temp), "the host's takes its place"); ok(w.fac.all.size() == had + 1, "and there is one")
	g._put(9, "smelter", at + Vector2i(6, 6), 0); g.caught_up(8); ok(w.fac.all.size() == had + 2, "not answered yet"); for i in 3: g.caught_up(9 + i)
	ok(w.fac.all.size() == had + 1, "refused: gone again"); Net.sim = sim; leave(w)
func test_effects() -> void:
	var w := world(); await frames(2); var p: Vector3 = w.player.pos
	for k: String in Fx.BURSTS: w.fx.burst(k, p); ok(w.fx._pool.has(k) and w.fx._pool[k].any(func(e): return e.position == p), "burst " + k)
	w.fx.sparks(p); w.fx.beam(p, p + Vector3(0, 0, 9), Color.WHITE); w.fx.flash(p, Color.WHITE, 2.0, 5.0, 0.1); var was := w.fx.get_child_count(); for i in 60: w.fx.update(0.05)
	ok(w.fx.beams.any(func(q): return q[1] < 0.0) and w.fx.get_child_count() <= was, "nothing piles up"); ok((w.fx.beams + w.fx.lights).all(func(q): return not q[0].visible), "beams and flashes go out"); leave(w)
func test_garden_seen() -> void:
	var w := world(); var c: Vector3 = w.terrain.at(Vector2(120, 90)); w.garden.update(c, 0.016, true); var a := w.garden.census(c); ok(a.size() > 8 and a.values().all(func(x): return x[0] > 0), "something grows: %s" % a)
	w.garden.shake(c, 8.0, 1.0); for i in 30: w.garden.update(c + Vector3(i, 0, 0), 0.05); w.pool.update(0.05, c)
	ok(w.pool.deep(c) >= 0.0 and is_finite(w.pool.deep(c)), "depth of water"); w.garden.update(c, 0.1, true); await frames(1); var kids := w.garden.get_child_count(); for i in 6: w.garden.update(c + Vector3(400.0 * (i % 2), 0, 0), 0.1, true); await frames(1)
	w.garden.update(c, 0.1, true); await frames(1); ok(w.garden.get_child_count() <= kids * 1.2, "walking about piles nothing up: %d, then %d" % [kids, w.garden.get_child_count()]); leave(w)
## Microseconds, the best of many: the neighbours on this machine say nothing about it.
func _cheapest(q: Callable) -> float:
	var best := INF; for i in 25: var t := Time.get_ticks_usec(); q.call(); best = minf(best, Time.get_ticks_usec() - t)
	return best
## Thorns stand where the host says, over their streams whichever way these turn, and go with them. Yours goes at once, and comes back when the host never heard of your blow.
func test_thorns_seen() -> void:
	var w := world(); await frames(2); var f = w.feature("land"); var at := Vector2i(150, 60); var ids := PackedInt32Array(); var none := PackedInt32Array(); for i in 40: ids.append((1 << 20) + i); w.placed([ids[i], "belt1", at + Vector2i(i % 20, i / 20 * 2), 0, 1.0, "", ""], false)
	var seen := func() -> Array: var k: Array = f._row.keys(); k.sort_custom(func(x, y): return f._row[x][0] < f._row[y][0]); return k   # in the order of their rows
	var right := func() -> bool: var k: Array = seen.call(); return f._mm.multimesh.visible_instance_count == k.size() and range(k.size()).all(func(i): return f._row[k[i]][0] == i and f._row[k[i]][1].is_equal_approx(f._place(k[i])))
	w._on("thorns", [ids, none]); await frames(2); ok(seen.call().size() == 40 and right.call(), "all of them: %d" % seen.call().size())
	var paces := func(id: int) -> Array: return [w.fac.pace(id), w.builds.belt_view.pace(id)]   # by the rules here, and as the view of the goods has it
	w.builds.snapshot(w.fac.nat.belt_bytes()); ok(paces.call(ids[8]) == [0.5, 0.5], "goods under one go at half pace: %s" % [paces.call(ids[8])])
	var had: Array = seen.call(); w._on("thorns", [none, PackedInt32Array([had[0]])]); await frames(2); ok(seen.call() == [had[39]] + had.slice(1, 39) and right.call(), "one goes, the last one takes its place and no other row changes")
	# its stream turns, another is laid over one, one is taken away
	var was: Transform3D = f._row[ids[5]][1]; w._on("bupd", [ids[5], 1, 1.0, "", "", 2, 0]); await frames(2); ok(not f._row[ids[5]][1].is_equal_approx(was) and right.call(), "it turns with its stream"); ok(paces.call(ids[5]) == [0.5, 0.5], "which stays as slow")
	w.placed([1 << 21, "belt2", w.fac.all[ids[6]].pos, 0, 1.0, "", ""], false); await frames(2); ok(not ids[6] in seen.call() and right.call(), "another stream in its place has none"); w._on("thorns", [PackedInt32Array([1 << 21]), PackedInt32Array([ids[6]])]); await frames(2); ok(1 << 21 in seen.call() and right.call(), "until one grows there"); w.builds.snapshot(w.fac.nat.belt_bytes()); ok(paces.call(1 << 21) == [0.5, 0.5] and paces.call(ids[6]) == [1.0, -1.0], "the slow one is the new one: %s, %s" % [paces.call(1 << 21), paces.call(ids[6])])
	w.gone(ids[7], false); await frames(2); ok(not ids[7] in seen.call() and right.call(), "nor has one that is gone")
	# a blow
	var a := w.terrain.at(w.fac.all[ids[30]].center() + Vector2(0, 1.2)); var many: int = seen.call().size()
	f.blow(a, Vector3(0, 0, 1), 1); ok(seen.call().size() == many, "nothing behind you"); f.blow(a, Vector3(0, 0, -1), 1); await frames(1); ok(not ids[30] in seen.call() and not f.stands(ids[30]) and seen.call().size() == many - 1 and right.call(), "the one before you, at once"); ok(paces.call(ids[30]) == [0.5, 0.5], "goods wait for the host's word")
	f.blow(a, Vector3(0, 0, -1), 1); await frames(1); ok(seen.call().size() == many - 2, "then the next one beside it"); f.blow(a, Vector3(0, 0, -1), 3); await frames(1); ok(seen.call().size() == many - 3, "and what is left in reach: %d" % (many - seen.call().size()))
	w._on("thorns", [none, PackedInt32Array([ids[30]])]); ok(paces.call(ids[30]) == [1.0, 1.0], "then they rush on: %s" % [paces.call(ids[30])]); f.step(f.TRUST - 0.5); ok(seen.call().size() == many - 3, "it stays away while the host may be on its way"); f.step(1.0); ok(seen.call().size() == many - 1 and not ids[30] in seen.call() and right.call(), "refused: the others stand again, the one he cleared does not")
	# as many as are ever shown, and more: a stroke and a change cost no more than with a few
	var row := PackedInt32Array(); for i in 560: row.append((1 << 22) + i); w.placed([row[i], "belt1", Vector2i(-260 + i % 100, 150 + i / 100 * 2), 0, 1.0, "", ""], false)
	var hit := func() -> void: f.blow(a + Vector3(0, 0, 60), Vector3(0, 0, -1), 1)
	var pick := []; var turn := func() -> void: var one := PackedInt32Array([pick.pop_back()]); w._on("thorns", [none, one]); f.step(0.001); w._on("thorns", [one, none]); f.step(0.001)
	pick.assign(seen.call()); var few := [_cheapest(hit), _cheapest(turn)]; w._on("thorns", [row, none]); await frames(2); ok(seen.call().size() == f.MOST and right.call(), "%d of %d are shown" % [seen.call().size(), f.thorns.size()]); pick.assign(seen.call()); var lots := [_cheapest(hit), _cheapest(turn)]
	print("  a stroke ", few[0], " us, among 512 thorns ", lots[0], ", a change ", few[1], ", ", lots[1]); ok(lots[0] < few[0] * 3.0 + 40.0, "a stroke among them: %.0f us, %.0f before" % [lots[0], few[0]]); ok(lots[1] < few[1] * 3.0 + 60.0, "a change: %.0f us, %.0f before" % [lots[1], few[1]])
	w._on("thorns", [none, PackedInt32Array(seen.call().slice(0, 20))]); await frames(2); ok(seen.call().size() == f.MOST and right.call(), "where some go, those that waited come: %d" % seen.call().size())
	f.hello({thorns = PackedInt32Array([ids[2], 77])}); await frames(2); ok(seen.call() == [ids[2]] and right.call(), "greeted anew: %s" % [seen.call()]); ok(w.fac.hindered.keys() == [ids[2]] and paces.call(ids[2]) == [0.5, 0.5] and paces.call(ids[8]) == [1.0, 1.0], "and nothing else is slow"); leave(w)
## The light changes slowly the whole day, never by a jump, and there is always some.
func test_day() -> void:
	var w := world(); await frames(1); var last := Vector3.ZERO; var worst := 0.0; var dark := 9.0
	for i in 721:
		w.sky.clock = fposmod(i / 720.0, 1.0); w.sky.update(); var d: Vector3 = w.sky.sun_dir(); ok(d.is_finite() and absf(d.length() - 1.0) < 0.01, "a direction at %d" % i) if i % 60 == 0 else null
		if i > 0: worst = maxf(worst, last.angle_to(d))
		last = d; dark = minf(dark, w.sky.env.ambient_light_energy + w.sky.sun.light_energy)
	ok(dark > 0.7, "dark at some hour: %.2f" % dark)
	ok(worst < deg_to_rad(3.0), "the sun jumps by %.1f degrees" % rad_to_deg(worst)); leave(w)
## Without a graphics card that traces, asking for rays changes nothing.
func test_no_rays() -> void:
	var w := world(); var kept: int = Settings.v.rt; for q in 4: Settings.v.rt = q; Settings.apply(); await frames(2)
	ok(is_instance_valid(w.rt), "the world goes on"); Settings.v.rt = kept; Settings.apply(); leave(w)
	for f in ["raygen", "hit", "common"]: ok(FileAccess.get_file_as_string("res://scripts/rt/%s.txt" % f).length() > 200, f)
## A base with every kind of thing that moves: the picture follows the game, frame by frame.
func test_lives() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; for k in ["harvester", "thopter", "airlifter", "worm", "enemy"]: s.spawn(k, Vector2(90 + 14 * hash(k) % 60, 80), Data.ENEMIES.keys()[0] if k == "enemy" else "")
	for i in 60: Net._process(0.05); await get_tree().process_frame
	ok(w.ents.view.size() >= 4, "%d of them are seen" % w.ents.view.size()); ok(w.player.pos.is_finite(), "you stand somewhere"); var c := get_viewport().get_camera_3d(); ok(c != null and c.global_transform.is_finite(), "and see something"); leave(w)
