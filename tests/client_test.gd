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
## A lamp takes the place of a tile of track, and leaves it there again: both at once, and back as it was if the host will not have it.
func test_guess_lamp() -> void:
	var w := world(true); await frames(2); var g := w.guess; var sim: Sim = Net.sim; var at := Vector2i(40, 40); var n := 0; for x in range(36, 45): n += 1; w.placed([4700 + n, "track", Vector2i(x, 40), 0, 60.0, "", ""], true)
	var id: int = w.fac.at(at).id; var stock: Dictionary = w.st.storage.duplicate(); var split := func() -> bool: return w.fac.rails.block(39, 40) != w.fac.rails.block(41, 40)
	Net.sim = null; g._put(5, "beacon", at, 0); var b: Factory.B = w.fac.at(at); ok(b.type == "beacon" and b.id >= Guess.TEMP and split.call() and w.builds.posts.has(b.id), "it stands at once"); ok(stock.wire - w.st.storage.wire == Data.BUILDINGS.beacon.cost.wire, "and is paid for")
	g.caught_up(4); ok(w.fac.at(at) == b, "not answered yet"); g.caught_up(5); b = w.fac.at(at); ok(b != null and b.type == "track" and b.id == id and not split.call() and w.builds.posts.is_empty(), "refused: the track is back, %s" % [b.id if b else 0])
	g._put(6, "beacon", at, 0); w._on("badd", [4800, "beacon", at, 0, 60.0, "", ""]); g.caught_up(6); b = w.fac.at(at); ok(b.type == "beacon" and b.id == 4800 and not w.fac.all.has(id) and w.fac.count.beacon == 1 and w.fac.count.track == n - 1, "granted: one lamp")
	g._gone(7, b); b = w.fac.at(at); ok(b != null and b.type == "track" and b.id >= Guess.TEMP and not split.call() and w.builds.posts.is_empty(), "taken down: track at once"); w._on("bdel", [4800, false]); w._on("badd", [4801, "track", at, 0, 60.0, "", ""]); g.caught_up(7); ok(w.fac.at(at).id == 4801 and w.fac.count.track == n and w.fac.count.beacon == 0, "and it is the host's")
	g._put(8, "beacon", at, 0); w._on("bdel", [4801, true]); g.caught_up(8); ok(w.fac.at(at) == null, "what was broken meanwhile does not come back")
	g._put(9, "beacon", Vector2i(38, 40), 0); g._cancel(w.fac.at(Vector2i(38, 40))); ok(w.fac.at(Vector2i(38, 40)).type == "track", "taken down before the host knew of it"); Net.sim = sim; leave(w)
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
## Swallowed on your own machine's word, thrown about in there, and coughed up. What the host refuses is taken back, and nothing of the room stays.
func test_belly() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("jonah"); s.worm_cd = 1e9; s.storm_t = 1e9; var c := Data.erg_center(0); var b := s.join(2, "Benjamin"); p.pos = s.terrain.at(c); b.pos = s.terrain.at(c + Vector2(70, 0)); w.stat(2)
	var until := func(k: Callable, most := 4.0) -> bool:
		var e := Time.get_ticks_msec() + int(most * 1000.0); while not k.call() and Time.get_ticks_msec() < e: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var worm := func() -> Sim.Ent: var e := s.spawn("worm", s.players[1].p2() + Vector2(4, 0)); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; return e
	var never := func() -> bool: return false
	var key := func(k: Key) -> void: for down in [true, false]: var ev := InputEventKey.new(); ev.physical_keycode = k; ev.keycode = k; ev.pressed = down; p._unhandled_input(ev)
	await until.call(never, 0.6); var e: Sim.Ent = worm.call(); await until.call(func(): return w.ents.worms.known(e.id)); s._bite(e)
	ok(await until.call(func(): return f._in == e.id and s.players[1].on == e.id), "swallowed, and the host knows"); await frames(2); ok(p.within and p.inside() and w.sky.dim < 0.5 and Sfx.inner == 1.0 and f._room.visible, "you see the room, not the garden"); ok(p.pos.y < s.terrain.height(p.pos.x, p.pos.z) - 10.0 and w.cam_pos().distance_to(p.pos) < 2.0, "through your own eyes, far under the ground: %.1f under, eyes %s" % [s.terrain.height(p.pos.x, p.pos.z) - p.pos.y, w.cam_pos() - p.pos])
	await until.call(never, 1.8); ok(p.on == e.id and p.seat >= Data.JONAH.seat, "and it stays so"); s.join(3, "Ilyra"); s.request(2, "x", []); ok(f.full(e.id) and w.ents.worms.belly(e.id) != Transform3D.IDENTITY, "the serpent is full")
	ok(w.hud._marks().is_empty(), "no mark of the garden is seen in there: %s" % [w.hud._marks()]); var o: Dictionary = w.ents.people[2]; var kept := o.duplicate(); o.on = p.on; o.seat = 101; ok(w.hud._marks().map(func(m): return w.hud._mark(m)) == ["Benjamin"], "only who sits with you, and nobody has to say how far")
	o.pos = p.pos + Vector3(2, 0, 0); ok(Voice._place(2)[1] == Vector2(1, 0), "in one belly you hear each other well"); o.on = 0; o.pos = s.terrain.at(p.p2() + Vector2(3, 0)); var hush := Talk.gains(3.0, false, true); ok(Voice._place(2)[1].is_equal_approx(hush) and hush.x < 0.6, "from outside through the hide: %s" % [Voice._place(2)[1]]); o.on = e.id + 1; o.seat = 100; o.pos = p.pos + Vector3(3, 0, 0); ok(Voice._place(2)[1].is_equal_approx(hush), "nor from another belly"); o.merge(kept, true)
	ok(f.busy() and f.press() and f._pound > 0.0, "a blow on the wall"); var hit: float = f._full[e.id].hit; ok(hit == 0.0, "throws the room about"); await until.call(func(): return f._full[e.id].hit > 0.3); ok(f._full[e.id].hit > 0.3, "once, and not again when the host passes it on"); w._on("writhe", [e.id, 2]); ok(f._full[e.id].hit == 0.0, "a friend's blow is felt"); ok(p.anim & 31 == Figures.SIT or p.anim & 31 == Figures.POUND, "you sit"); ok(w.hud._hint_text().contains("strike") if w.hud.has_method("_hint_text") else Pad.say(f.hint()).contains("strike"), "the hint")
	s.parts.jonah.out(e.id, "wound"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "coughed up"); ok(not p.within and w.sky.dim == 1.0 and Sfx.inner == 0.0 and not f._room.visible, "nothing of the room stays"); ok(p.tumbling or p.pos.y >= s.terrain.height(p.pos.x, p.pos.z) - 0.1, "in the air or on the ground"); ok(w.figs._soiled.has(w.my_id) and f._slime.has(w.my_id), "and full of slime")
	ok(await until.call(func(): return f._full.is_empty() and not p.tumbling), "the bulge is gone, and you are down"); o.on = 999; o.seat = 100; o.vehicle = 0; o.pos = p.pos + Vector3(3, -14, 0); ok(Voice._place(2)[1].is_equal_approx(hush), "and out here somebody in a belly: %s" % [Voice._place(2)[1]]); o.merge(kept, true); ok(not w.hud._marks().is_empty(), "the marks are back"); f._slime[w.my_id][0] = 0.0; await frames(2); ok(w.figs._soiled.is_empty(), "it comes off")
	# out of a real bite: its body still comes up through where the room hangs
	Settings.v.eyes = false; p.first_person = false; s.parts.jonah.bites = 0; s.parts.jonah._grace.clear(); p.pos = s.terrain.at(c); await until.call(never, 0.6); e = s.spawn("worm", c); e.state = "emerge"; e.maxhp = 9e9; e.hp = 9e9; ok(await until.call(func(): return w.ents.view.has(e.id) and w.ents.view[e.id].node.visible), "there it comes"); ok(await until.call(func(): return f._in == e.id), "swallowed by a real bite"); await frames(2)
	var far := 9e9; var end := Time.get_ticks_msec() + 9000; var seen := false; while Time.get_ticks_msec() < end and far > 5.0: b.stamp = s.time; await get_tree().process_frame; seen = seen or w.ents.worm_mm.visible or w.ents.view[e.id].node.visible or w.ents.view[e.id].dust.visible or w.ents.view[e.id].pour.visible; for x: Transform3D in w.ents.worms.rings(): far = minf(far, x.origin.distance_to(p.pos))
	ok(far <= 5.0 and not seen, "its hide passes at %.1f m, and nobody in there sees it" % far)
	ok(p.seeing() and p.inside(), "through your own eyes, whatever the options say"); p.see(false); p.command("overview"); p.command("remove"); p.weapon = 0; key.call(KEY_1); key.call(KEY_V); w.hud.command("build"); p.set_build("belt1"); ok(not p.first_person and not Settings.v.eyes and not p.overview and not p.removing and p.build == "" and p.weapon == 0 and w.hud.win == null, "nothing else can be begun"); w.hud._hint(); ok(w.hud.hint.text == f.hint(), "nor is it offered: " + w.hud.hint.text)
	w.my_stat()[2] = 20.0; w._struck([24.0, c, true, 0, 0.0]); ok(not p.dead and p.on == e.id and w.my_stat()[2] == 20.0, "a blow that was on its way reaches nobody in there"); w.my_stat()[2] = 100.0
	s.parts.jonah.out(e.id, "wound"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "out again"); await frames(2); ok(w.ents.worm_mm.visible and (not w.ents.view.has(e.id) or w.ents.view[e.id].node.visible), "and there it is"); await until.call(func(): return not p.tumbling); p.first_person = true; Settings.v.eyes = true
	# the host does not see it so
	var from := p.pos; e = worm.call(); await until.call(func(): return w.ents.worms.known(e.id)); f._close(e.id, 20.0); ok(p.bound, "the lid closes"); ok(await until.call(func(): return f._in == e.id), "your own machine says so"); ok(await until.call(func(): return f._in == 0 and p.on == 0), "refused"); ok(not p.within and w.sky.dim == 1.0 and p.pos.distance_to(from) < 1.5, "back where you stood: %s, %s" % [p.pos, from]); await until.call(func(): return f._shut == 0.0); ok(not f._lid.visible, "and the lid is open")
	p.dodge_t = 0.4; f._close(e.id, 20.0); ok(not f._then.is_valid(), "whoever rolls away is not swallowed"); var beat := AudioStreamPlayer.new(); Sfx.add_child(beat); Sfx.amb.belly = beat; leave(w); ok(not Sfx.amb.has("belly") and beat.is_queued_for_deletion(), "no heart beats in the menu")
## You lie as a body, seen from above, are carried and may wake. A friend who lies is carried home with the real keys and called forth, in linen.
func test_body() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f := w.feature("lazarus"); s.worm_cd = 1e9; var me: Sim.P = s.players[1]; var b := s.join(2, "Benjamin"); var L := Data.LAZARUS
	var until := func(k: Callable, most := 4.0) -> bool:
		var e := Time.get_ticks_msec() + int(most * 1000.0); while not k.call() and Time.get_ticks_msec() < e: b.stamp = s.time; await get_tree().process_frame
		return k.call()
	var never := func() -> bool: return false
	var press := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
	p.pos = s.terrain.at(Vector2(0, 60)); b.pos = s.terrain.at(Vector2(1.2, 60)); await until.call(never, 0.6); s.kill_player(me); ok(await until.call(func(): return f.mine()), "you wait"); await frames(2); ok(p.target.is_empty(), "not offered in the moment of the fall"); p.command("use"); await until.call(never, 0.4); ok(me.dead > 100.0 and f.mine() and s.parts.lazarus.bodies.has(1), "a key pressed in the fight gives up nothing"); await until.call(func(): return p.target.get("use", "") == "wake", 2.0)
	var stick := func() -> float: var was := [Pad.on, p.yaw]; Pad.on = true; Pad._ax[2] = 0.9; await frames(20); Pad._ax[2] = 0.0; Pad.on = was[0]; return absf(angle_difference(was[1], p.yaw))
	var turned: float = await stick.call(); ok(turned > 0.05, "the stick turns the view while you lie: %.2f" % turned); await until.call(never, 0.6); var eye: Vector3 = p.cam.global_position - p.pos; ok(eye.y > 3.0 and eye.length() > 4.0 and p.cam.global_rotation.x < -0.85, "seen from above: %s, %.2f" % [eye, p.cam.global_rotation.x])
	for k in ["overview", "remove", "jump", "roll", "swap", "plant", "shield", "dye"]: p.command(k)
	var halo: bool = w.me().get("shield_on", false); p.weapon = 0; for k in [KEY_1, KEY_V, KEY_G, KEY_X]: var ev := InputEventKey.new(); ev.physical_keycode = k; ev.pressed = true; p._unhandled_input(ev)
	p._press(); p.set_build("belt1"); w.hud.command("build"); ok(not p.overview and not p.removing and p.build == "" and p.weapon == 0 and not p.lmb and w.me().get("shield_on", false) == halo and w.hud.win == null and p.first_person == Settings.v.eyes, "nothing can be begun while you lie there"); w.hud._hint(); var line: String = w.hud.hint.text; ok(line.contains("{map}") and not ["build", "swap", "plant", "dye", "overview", "tablets", "remove", "hit"].any(func(q): return line.contains("{%s}" % q)), "only what works is offered: " + line); w.hud.command("map"); ok(w.hud.win != null, "the map opens"); w.hud.close()
	ok(p.target.get("use", "") == "wake", "you may wake: %s" % p.target); s.request(2, "bear", [1]); ok(await until.call(func(): return p.on == -2 and w.me().get("act", 0) == Figures.CARRIED), "over a shoulder"); await until.call(never, 0.5); turned = await stick.call(); ok(turned > 0.05, "and while you are carried: %.2f" % turned); ok(p.target.get("use", "") == "wake" and p.cam.global_position.y > p.pos.y + 3.0, "still from above"); p.command("use"); await frames(2); ok(p.target.is_empty() and w.my_stat()[4] <= L.soon, "the time is short at once: %.1f" % w.my_stat()[4]); ok(await until.call(func(): return not p.dead, 30.0), "and up"); ok(p.on == 0 and p.hands() and not f.mine() and me.hp == 100.0, "on your own feet")
	# the other way round
	var home := s.fac.home().center(); var far := home + Vector2(0, 40); p.pos = s.terrain.at(far); b.pos = s.terrain.at(far + Vector2(0, -1.2)); b.pack = {plate = 5}; p.yaw = 0.0; p.pitch = -0.9; await until.call(never, 0.6); s.kill_player(b); ok(await until.call(func(): return f.beside() == 2 and w.titles.has(2)), "a body beside you, and its name says so"); await frames(2); ok(p.target.get("use", "") == "bear", "you may carry them: %s" % p.target); ok(f.tip().contains("half"), "or raise them here")
	press.call(KEY_C, true); await until.call(never, 0.5); ok(p.target.get("bar", 0.0) > 0.0 and p.target.text.begins_with("Raise") and p.anim & 31 == Figures.KNEEL, "kneeling: %s" % p.target); var e := s.spawn("enemy", far + Vector2(4, 0), "raider"); e.maxhp = 1e9; e.hp = 1e9; e.cd = 99.0; ok(await until.call(func(): return f._near), "an enemy too near"); await frames(1); ok(p.target.bar == 0.0, "the bar starts over"); s.ents.erase(e.id); press.call(KEY_C, false); await until.call(func(): return f._whom == 0); ok(f._whom == 0, "letting go"); await frames(2)
	p.command("use"); ok(await until.call(func(): return b.on == -1 and f.busy()), "on your shoulder"); ok(w.busy() == f and f.press() and w.ents.load_() == 2 and is_equal_approx(p.pace, Data.CARRY.help), "nobody is thrown"); press.call(KEY_C, true); await until.call(never, 0.4); ok(f._whom == 0 and not f.hint().contains("{kneel}"), "nothing out here"); press.call(KEY_C, false); await frames(2)
	p.pos = s.terrain.at(home + Vector2(0, L.home - 2.0)); await until.call(never, 0.4); ok(f.hint().contains("{kneel}"), "at home"); press.call(KEY_C, true); await until.call(never, 0.6); ok(p.target.get("text", "").begins_with("Call") and p.anim & 31 == Figures.KNEEL, "called forth: %s" % p.target); ok(await until.call(func(): return b.dead == 0.0), "and up"); press.call(KEY_C, false); await until.call(never, 0.4)
	ok(b.pack == {plate = 5} and b.on == 0 and not w.titles.has(2), "with all they carried"); ok(p.hands() and p.pace == 1.0 and p.manner == 0 and not f.busy(), "your hands are free: %s %s" % [p.bound, p.manner]); var fig: int = w.ents.people[2].fig; ok(w.figs._linen.has(2) and w.figs._on[fig].parts[Look.PARTS.keys().find(Look.ROBE)] == w.figs._made.robe_linen, "in linen"); s.parts.lazarus.linen[2] = 0.01; ok(await until.call(func(): return not w.figs._linen.has(2)), "until it comes off")
	leave(w)
## The rider of a full serpent kneels by the keys that sneak, on either device.
func test_kneel_keys() -> void:
	var was := Pad.on; Pad.on = false; ok(Pad.say("{kneel}") == "C", "on the keyboard: " + Pad.say("{kneel}")); Pad.on = true; ok(Pad.find("kneel").size() == 2 and Pad.MAP.ride.rb == "sneak" and Pad.MAP.ride.l3 == "run", "two buttons at once, on a serpent too"); Pad.on = was
## A base with every kind of thing that moves: the picture follows the game, frame by frame.
func test_lives() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; for k in ["harvester", "thopter", "airlifter", "worm", "enemy"]: s.spawn(k, Vector2(90 + 14 * hash(k) % 60, 80), Data.ENEMIES.keys()[0] if k == "enemy" else "")
	for i in 60: Net._process(0.05); await get_tree().process_frame
	ok(w.ents.view.size() >= 4, "%d of them are seen" % w.ents.view.size()); ok(w.player.pos.is_finite(), "you stand somewhere"); var c := get_viewport().get_camera_3d(); ok(c != null and c.global_transform.is_finite(), "and see something"); leave(w)
## Head and tail change places, up to 14 m apart: whoever holds the reins glides there, over the ground and without being turned round.
## The page of a stop that is still a guess: what is clicked there waits for the number the host gives it.
func _asked_early(w: World, s: Sim, f, new: int, pump: Callable) -> void:
	var b: Factory.B = w.fac.all[new]; var guess := Guess.TEMP + 7; var row := [guess, b.type, b.pos, b.rot, b.hp, "", ""]; var press := func(t: String) -> void: for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t: q.pressed.emit(); return
	var part = s.parts.chariots; w.gone(new, false, true); f.stops.erase(new); w.placed(row, true); f.open(guess); await frames(2); ok(f.at == guess and w.hud.win != null, "the page of a stop nobody has confirmed"); var sent := Net.sent
	press.call("Unload"); await frames(2); press.call("Rotate"); await frames(2); ok(Net.sent == sent and part.stops[new].mode == 0 and f.stops[guess][1] == 1, "asks nobody yet, and shows what was chosen: %s" % [f.stops])
	w.gone(guess, false, true); row[0] = new; w.placed(row, true); await frames(3); ok(f.at == new and not f.stops.has(guess) and f.stops[new][1] == 1, "the page goes on with the real number: %d %s" % [f.at, f.stops]); await pump.call(30)
	ok(part.stops[new].mode == 1 and f.stops[new][1] == 1 and s.fac.all[new].rot == (row[3] + 1) % 4, "and the host has heard both: %s %d" % [part.stops[new], s.fac.all[new].rot]); w.hud.close()
	guess += 1; f._new[guess] = Vector2i(1, 1); f.stops[guess] = ["", 0, ""]; sent = Net.sent; f._ask("stop_set", [guess, "", 1, ""]); f._ask("chariot_orders", [f.list.keys()[0], [[new, 2, 30], [guess, 0, 30]]]); await frames(2); ok(not f.stops.has(guess) and f._later.is_empty() and Net.sent == sent + 1, "one that was refused is asked nothing, the rest goes out"); await pump.call(30); ok(part.list[0].orders == [[new, 2, 30]], "without it: %s" % [part.list[0].orders])
	guess += 1; var c: int = f.list.keys()[0]; f._new[guess] = Vector2i(1, 1); sent = Net.sent; f._ask("chariot_orders", [c, [[new, 2, 30], [guess, 0, 30]]]); f._ask("chariot_orders", [c, [[new, 1, 30]]]); ok(f._later.is_empty() and Net.sent == sent + 1, "newer orders take the place of those that wait"); await pump.call(30); ok(part.list[0].orders == [[new, 1, 30]], "and stay: %s" % [part.list[0].orders])
	guess += 1; f._new[guess] = Vector2i(1, 1); f._ask("stop_set", [guess, "", 1, ""]); f._named(); ok(not f.stops.has(guess) and f._later.is_empty(), "one that is taken down does not come back for a moment")
	s.request(1, "chariot_orders", [c, []]); await pump.call(12)
## What the window and the row of keys say of limits nobody can see.
func _told_why(w: World, f, id: int) -> void:
	var says := func(t: String) -> bool: return w.hud.win.find_children("*", "Label", true, false).any(func(l): return l.text == t and l.is_visible_in_tree())
	var kept: Array = [f.list.duplicate(true), f.stops.duplicate(true)]; var asked: int = f._asked; f._asked = 1 << 40; var stop: int = f.stops.keys()[0]; for k: int in f.stops: f.stops[k][1] = 0
	var c: Dictionary = f.list[id]; c.say = ""; c.load = {plate = Data.CHARIOT.cart * 4}; c.orders = f.stops.keys().slice(0, 2).map(func(k): return [k, 0, 30]); c.at = 0; f.open(id); await frames(3); ok(says.call("No stop unloads"), "full, and nowhere to leave it")
	c.load = {plate = 1}; await get_tree().create_timer(0.7).timeout; ok(not says.call("No stop unloads"), "not while it fills"); c.load = {plate = 800}; f.stops[f.stops.keys()[1]][1] = 1; await get_tree().create_timer(0.7).timeout; ok(not says.call("No stop unloads"), "nor with a stop that unloads")
	c.say = "Burns low, 9 s"; for k: int in f.stops: f.stops[k][1] = 0
	await get_tree().create_timer(0.7).timeout; ok(says.call("Burns low, 9 s"), "what the host says comes first"); var many := "%d / %d" % [Data.CHARIOT.max, Data.CHARIOT.max]
	f.open(stop); await frames(3); ok(not says.call(many), "room for more"); for i in Data.CHARIOT.max: f.list[-100 - i] = {name = "X", load = {}, orders = [], at = 0, say = ""}
	await get_tree().create_timer(0.7).timeout; ok(says.call(many), "why there are no more"); w.hud.close(); f.list.clear(); f.list.merge(kept[0]); f.stops.clear(); f.stops.merge(kept[1]); f._asked = asked
	var was := Pad.on; for on: bool in [false, true]:
		Pad.on = on; w.hud._hint(); var t: String = w.hud.hint.text; ok("turn round" in t and "choose the way" in t and "{auto} orders" in t and "{use} get out" in t, "all one can do at the reins: %s" % t); ok(w.hud.hint._rows.size() == 1, "in one line")
	Pad.on = was; w.hud._hint(); for i in [0, 3, 8]: ok(Voice._room(0, 7, i) == 0, "voices on seat %d are not muffled" % i)
func _turned_round(s: Sim, w: World, f, id: int) -> void:
	var p: Player = w.player; for i in 3: s.request(1, "chariot_cart", [id, 1])
	for i in 30: Net._process(0.05); await get_tree().process_frame
	p.yaw = 0.7; var from := p.pos; var last := from; var most := 0.0; var low := INF; var seen := false; f._rails().turn(id); var end := Time.get_ticks_msec() + 8000; var then: float = f._clock
	while Time.get_ticks_msec() < end and not (seen and f._turned.is_empty()):
		await get_tree().process_frame; most = maxf(most, p.pos.distance_to(last) / maxf(f._clock - then, 1.0 / 60.0) / 60.0); last = p.pos; then = f._clock; low = minf(low, p.pos.y - w.terrain.height(p.pos.x, p.pos.z)); if f._turned.has(id): seen = true
	ok(seen and last.distance_to(from) > 5.0, "it turned, and the reins are %.1f m from where they were" % last.distance_to(from)); ok(most < 0.75, "at most 0.75 m in a sixtieth of a second: %.2f" % most); ok(low > 0.4, "never in the ground: %.2f" % low); ok(absf(angle_difference(p.yaw, 0.7)) < 0.01, "you look where you looked: %.2f" % p.yaw)
	ok(f._wall.multimesh.visible_instance_count == 0, "and the fire is out")
	# once more: it turned a moment ago and does so again, and the place on the bench has been empty since a ride far away
	var again := func() -> void: var r: PackedFloat32Array = f._stood[id].duplicate(); r[4] += PI; f._stood[id] = r
	f._turned[id] = {t = 0.2, from = {8: Transform3D(Basis(), p.pos + Vector3(12, 0, 0))}, walls = [], rows = [], own = 8}; await get_tree().process_frame; last = p.pos; ok(last.distance_to(f._car(id, 0).origin) > 3.0, "on the way to the reins"); again.call(); await get_tree().process_frame
	ok(f._turned[id].t < 0.1 and p.pos.distance_to(last) < 1.0, "a second turn goes on from there: %.2f m" % p.pos.distance_to(last)); while not f._turned.is_empty(): await get_tree().process_frame
	f._sat[id * 16 + 1] = Transform3D(Basis(), p.pos + Vector3(120, 0, 90)); again.call(); await get_tree().process_frame; ok(f._turned.has(id) and f.use({use = "chariot", id = id, seat = 1}), "climbs on while it turns"); most = 0.0
	for i in 8: await get_tree().process_frame; most = maxf(most, p.pos.distance_to(f._car(id, 1).origin))
	ok(most < 12.0, "and is on that bench, not where it was last used: %.1f m" % most)
## Two chariots face to face: one of them is seen to rise, with fire beneath it and nobody climbing on, to pass over the other and to come down again.
func test_chariot_overhead() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var p: Player = w.player; var c = s.parts.chariots; var pump := func(k: int, seen: bool) -> void: for i in k: Net._process(0.05); if seen: await get_tree().process_frame
	s.credits = 1e7; p.pos = w.terrain.at(Vector2(92, 86)); s.players[1].pos = p.pos; for x in range(10, 83): s.fac.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := s.fac.add("stop", Vector2i(12, 36), 1); var b := s.fac.add("stop", Vector2i(78, 36), 1); c._sync(); var l := []; for x in [37, 55]: if s.fac.rails.put(s.next_ent, x, 40, 1): l.append(c._add("Jehu" if x == 37 else "Joram", 1))
	ok(l.size() == 2, "two of them"); if l.size() < 2: leave(w); return
	l[0].orders = [[b.id, 2, 60]]; l[1].orders = [[a.id, 2, 60]]; w.free(); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); await frames(3); f = w.feature("chariots"); p = w.player
	var n := 0; while n < 1200 and not l.any(func(r): return s.ents[r.id].state == "fly"): await pump.call(1, n % 10 == 0); n += 1
	var up: int = l.filter(func(r): return s.ents[r.id].state == "fly").map(func(r): return r.id).pop_back() if n < 1200 else 0; ok(up > 0, "one rises"); if not up: leave(w); return
	var high := func(k: int) -> float: var x: Vector3 = f._car(up, k).origin; return x.y - w.terrain.height(x.x, x.z)
	await get_tree().create_timer(1.6).timeout; var e: Dictionary = w.ents.view[up]; ok(high.call(0) > 5.0 and high.call(1) > 5.0, "chariot and cart are seen up there: %.1f and %.1f m" % [high.call(0), high.call(1)]); ok(f._was[up][0] == "fly" and f._whirls[0].emitting and f._whirls[0].position.y < f._car(up, 0).origin.y - 5.0, "it was heard, and the fire turns beneath it")
	ok(f._seat(up, 0, e) == -1 and f._seat(up, 1, e) == -1, "no place to climb on"); ok(f.seat(up, 0).origin.y > w.terrain.height(e.pos.x, e.pos.y) + 5.0, "who sits on it goes with it"); n = 0; while n < 600 and s.ents[up].state == "fly": await pump.call(1, n % 10 == 0); n += 1
	await get_tree().create_timer(2.5).timeout; ok(n < 600 and high.call(0) < 0.5 and high.call(1) < 0.5 and f._was[up][0] != "fly" and not f._whirls[0].emitting, "down again: %.1f m" % high.call(0))
	# taken apart while it is seen up there, in the fire of a turn: nothing of it stays
	while s.ents[up].state == "fly": Net._process(0.05)
	await frames(2); var end := Time.get_ticks_msec() + 8000; while Time.get_ticks_msec() < end and f._rails().height(up, 1) < 5.4: var x: PackedFloat32Array = f._rails().row(up); f._rails().hear(up, int(x[5]), x[0], 0.0, true); await get_tree().process_frame
	ok(high.call(0) > 5.0 and f._whirls[0].emitting, "up once more"); ok(f._twist.multimesh.visible_instance_count == 2, "a whirl of fire under each car"); var r: PackedFloat32Array = f._stood[up].duplicate(); r[4] += PI; f._stood[up] = r; await frames(3)
	ok(f._turned.has(up) and f._turned[up].walls.all(func(x): return x.y > 5.0), "what turns up there burns up there: %s" % [f._turned.get(up, {}).get("walls", [])]); s.request(1, "chariot_away", [up]); await pump.call(3, true); await frames(3)
	ok(not s.ents.has(up) and not f._whirls[0].emitting and f._wall.multimesh.visible_instance_count + f._twist.multimesh.visible_instance_count == 0 and f._rein.multimesh.visible_instance_count == 2, "gone, and its fire with it. One with reins is left: %d" % f._rein.multimesh.visible_instance_count); leave(w)
## Fire in the air ends however the flight ends: two at once, who joins while they are up, seen from far off, and the track torn out beneath them.
func test_chariot_whirl_ends() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c = s.parts.chariots; s.credits = 1e7; for x in range(10, 83): s.fac.add("beacon" if x in [28, 46, 64] else "track", Vector2i(x, 40), 0)
	var a := s.fac.add("stop", Vector2i(12, 36), 1); var b := s.fac.add("stop", Vector2i(78, 36), 1); c._sync(); var l := []; for x in [37, 55]: if s.fac.rails.put(s.next_ent, x, 40, 1): l.append(c._add("Jehu" if x == 37 else "Joram", 1))
	ok(l.size() == 2, "two of them"); if l.size() < 2: leave(w); return
	l[0].orders = [[b.id, 2, 60]]; l[1].orders = [[a.id, 2, 60]]; var n := 0; while n < 1200 and not l.any(func(r): return s.ents[r.id].state == "fly"): Net._process(0.05); n += 1
	for i in 30: Net._process(0.05)
	var up: int = l.filter(func(r): return s.ents[r.id].state == "fly").map(func(r): return r.id).pop_back() if n < 1200 else 0; ok(up > 0, "one is up"); if not up: leave(w); return
	w.free(); var at: Vector2 = s.ents[up].pos + Vector2(0, 14); s.players[1].pos = Vector3(at.x, 0, at.y); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); var f = w.feature("chariots")
	var fires := func() -> Array: return [f._twist.multimesh.visible_instance_count, int(f._whirls[0].emitting) + int(f._whirls[1].emitting)]
	var hold := func(ids: Array) -> void: var end := Time.get_ticks_msec() + 1500; while Time.get_ticks_msec() < end: for id: int in ids: var x: PackedFloat32Array = f._rails().row(id); f._rails().hear(id, int(x[5]), x[0], 0.0, true); await get_tree().process_frame
	await hold.call([up]); ok(f._rails().height(up, 0) > 5.0 and fires.call() == [2, 1], "who joins sees it up there: %s" % [fires.call()])
	await hold.call([l[0].id, l[1].id]); ok(fires.call() == [4, 2], "two at once, a whirl under each car: %s" % [fires.call()])
	var p: Player = w.player; var back := p.pos; p.pos = w.terrain.at(Vector2(back.x, back.z + 340.0)); await frames(4); ok(w.cam_pos().distance_to(back) > 310.0 and fires.call() == [0, 0], "from far off none: %s" % [fires.call()]); p.pos = back; await frames(4)
	n = 0; while n < 600 and s.ents[up].state != "fly": Net._process(0.05); n += 1
	for x in range(10, 83): var t: Factory.B = s.fac.at(Vector2i(x, 40)); if t: s._kill_building(t, true)
	n = 0; while n < 1200 and l.any(func(r): return s.ents[r.id].state == "fly"): Net._process(0.05); n += 1; if n % 10 == 0: await get_tree().process_frame
	ok(n < 1200, "no track, so it came down"); await get_tree().create_timer(2.5).timeout; ok(fires.call() == [0, 0] and f._rails().height(up, 0) == 0.0, "and its fire is out: %s" % [fires.call()]); leave(w)
## On the day of rest, and while its fire burns low, a chariot under your reins stays where the host has it, and the screen says for how long.
func test_chariot_reins_rest() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var c = s.parts.chariots; var f = w.feature("chariots"); var p: Player = w.player; s.credits = 1e7; s.raid_t = 1e9; var pump := func(k: int) -> void: for i in k: Net._process(0.05); if i % 5 == 0: await get_tree().process_frame
	s.players[1].pos = w.terrain.at(Vector2(60, 86)); p.pos = s.players[1].pos; s.request(1, "line", ["track", range(40).map(func(x): return [Vector2i(10 + x, 40), 0])]); s.request(1, "build", ["stop", Vector2i(12, 36), 1]); await pump.call(30); s.request(1, "chariot_buy", [f.stops.keys()[0]]); await pump.call(30); ok(c.list.size() == 1, "one"); if c.list.is_empty(): leave(w); return
	var id: int = c.list[0].id; p.pos = f.seat(id, 8).origin + Vector3(0, 0, 2.5); s.players[1].pos = p.pos; f.use({use = "chariot", id = id, seat = 8}); await pump.call(10); ok(f.mine() == id and s.players[1].seat == 8, "at the reins")
	for why in ["rest", "low"]:
		if why == "rest": s.parts.sabbath.begin()
		else: s.parts.sabbath._end(false); c.list[0].low = 50.0
		await pump.call(30); await frames(2); var at: float = f._rails().row(id)[0]; var held := InputEventKey.new(); held.physical_keycode = KEY_W; held.keycode = KEY_W; held.pressed = true; Input.parse_input_event(held); await get_tree().create_timer(1.2).timeout; await pump.call(10); await frames(3)
		ok(f._pull[0] == 1.0, "%s: pulled: %s" % [why, f._pull]); var now: PackedFloat32Array = f._rails().row(id); ok(absf(now[0] - at) < 0.1 and now[1] == 0.0, "%s: it stands: %.2f m on, %.1f m/s" % [why, now[0] - at, now[1]]); ok(("It resteth another" in f.hint()) == (why == "rest"), "%s: %s" % [why, f.hint()])
		held = held.duplicate(); held.pressed = false; Input.parse_input_event(held); await frames(2)
	c.list[0].low = 0.0; await pump.call(10); ok(f._rails().row(id).size() > 0 and s.ents[id].state != "low", "and again as ever"); leave(w)
## Golden tracks and chariots on the player's side: each piece lies where its neighbours ask it to, what is bought is drawn, one climbs on
## at once and is driven off the track by nobody's word but one's own, and each page of the window stands.
func test_chariots_seen() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("chariots"); var p: Player = w.player; var from := Vector2i(20, 40); var pump := func(k: int) -> void: for i in k: Net._process(0.05); await get_tree().process_frame
	s.credits = 1e7; p.pos = w.terrain.at(Vector2(60, 86)); s.players[1].pos = p.pos; ok(f.page().is_empty(), "no page before there is anything")
	s.request(1, "line", ["track", range(20).map(func(x): return [from + Vector2i(x, 0), 0])]); s.request(1, "line", ["track", range(1, 5).map(func(y): return [from + Vector2i(9, y), 1])]); s.request(1, "build", ["stop", from + Vector2i(2, -4), 1]); s.request(1, "build", ["beacon", from + Vector2i(14, 0), 0]); await pump.call(30)   # what is yours comes once a second
	var shapes := {}; for b: Factory.B in w.fac.all.values(): if b.kind in Factory.RAILS: var k: String = w.builds.shape(b); shapes[k] = shapes.get(k, 0) + 1
	ok(shapes == {track = 20, track_end = 3, track_switch = 1}, "a line, three ends and a switch: %s" % shapes); ok(f.stops.size() == 1, "the stop has a name: %s" % f.stops)
	if f.stops.is_empty(): leave(w); return
	s.request(1, "chariot_buy", [f.stops.keys()[0]]); await pump.call(30); ok(f.list.size() == 1, "one chariot: %s" % f.list); if f.list.is_empty(): leave(w); return
	var id: int = f.list.keys()[0]; ok(f._mm.map(func(m): return m.multimesh.visible_instance_count).slice(0, 6) == [1, 2, 2, 8, 1, 2], "a car, two horses with four legs each, a cart, four wheels: %s" % [f._mm.map(func(m): return m.multimesh.visible_instance_count)])
	for n in [0, 1, 8]: var x: Transform3D = f.seat(id, n); ok(x.is_finite() and absf(x.origin.z - 81.0) < 1.0 and x.origin.y > w.terrain.height(x.origin.x, x.origin.z), "seat %d is on the track: %s" % [n, x.origin])
	p.pos = f.seat(id, 8).origin + Vector3(0, 0, 2.5); s.players[1].pos = p.pos; ok(f.use({use = "chariot", id = id, seat = 8}) and p.on == id and f.mine() == id, "at the reins at once"); await pump.call(6); ok(p.on == id, "and the host agrees")
	ok(f.command("auto") and w.hud.tab == "chariots" and f.at == id, "its page"); await frames(3); f._adding = true; f._again(); await frames(3); ok(is_instance_valid(w.hud.win), "choosing a stop"); f._show(f.stops.keys()[0]); await frames(3); ok(is_instance_valid(w.hud.win) and f.at != id, "the stop's page"); w.hud.close()
	var had: Array = s.fac.all.keys(); s.request(1, "build", ["stop", from + Vector2i(12, -4), 1]); var new: int = s.fac.all.keys().filter(func(q): return not had.has(q))[0]; for i in 20: if not w.fac.all.has(new): await pump.call(1)
	f.stops.erase(new); f.open(new); await frames(3); ok(f.at == new and is_instance_valid(w.hud.win) and w.hud._making.win.get_meta("first").get_child(0).get_child(1).text == Data.BUILDINGS.stop.name, "a stop that has no name yet shows its own page"); await pump.call(30); ok(f.at == new and f.stops[new][0] in Data.STOP_NAMES, "and keeps it: %s" % f.stops); w.hud.close()
	await _asked_early(w, s, f, new, pump)
	await _told_why(w, f, id)
	var knew := [f.list.size(), f.stops.size(), f.at]; f.rehearse(true); ok(f.list.size() == 1 and f.stops.size() == 1 and f._sham != null, "something to show behind the loading cover"); w.hud.rehearse("chariots"); f.rehearse(false); ok(knew == [f.list.size(), f.stops.size(), f.at] and f._sham == null and w.hud.win == null, "and nothing of it stays: %s" % [knew])
	await _turned_round(s, w, f, id)
	w.free(); var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; w = World.new(); add_child(w); w.setup(d); await frames(3); f = w.feature("chariots"); ok(w.builds.posts.size() == 1 and f.list.size() == 1 and f._mm[0].multimesh.visible_instance_count == 1, "who comes later sees the lamp and the chariot too: %s %s" % [w.builds.posts.size(), f.list]); leave(w)

# ---------------------------------------------------------------- the multitude
## What they see somebody do, and which of their movements that is.
func test_crowd_acts() -> void:
	var f = load("res://scripts/client/features/multitude.gd"); var tools := 32
	for q in [[Figures.IDLE, 0.0, 0.0, 0], [Figures.IDLE, 0.2, 0.0, 0], [Figures.IDLE, 0.4, 0.0, 1], [Figures.IDLE, 3.3, 0.0, 1], [Figures.IDLE, 3.5, 0.0, 2], [Figures.IDLE + tools, 3.5, 0.0, 2], [Figures.KNEEL, 0.0, 0.0, 5], [Figures.KNEEL + tools, 0.0, 0.4, 5], [Figures.FLOAT, 1.0, 2.0, 6],
			[Figures.FALL, 0.0, 0.0, 7], [Figures.IDLE, 4.0, 0.24, 2], [Figures.IDLE, 4.0, 0.25, 7], [Figures.SNEAK, 2.0, 0.0, 8], [Figures.SNEAK, 0.0, 0.0, 8], [Figures.SNEAK, 2.0, 0.6, 7], [Figures.SMITE, 0.0, 0.0, 9], [Figures.SMITE + 6 * tools, 0.0, 0.5, 9], [Figures.BLOCK + Figures.JAWBONE * tools, 0.0, 0.0, 9], [Figures.BLOCK + tools, 0.0, 0.0, 0], [Figures.BLOCK, 2.0, 0.0, 1],
			[Figures.LIGHT, 0.0, 0.0, 0], [Figures.POUND, 0.0, 0.0, 0], [30, 0.0, 0.0, 0], [31 + 7 * tools, 9.0, 0.0, 0], [Figures.DODGE, 9.0, 0.0, 2]]: ok(f.act_of(q[0], q[1], q[2]) == q[3], "pose %d at %.1f m/s, %.2f m up is %d, not %d" % [q[0], q[1], q[2], q[3], f.act_of(q[0], q[1], q[2])])
	ok(Figures.JAWBONE == 6, "the jawbone is the sixth tool")
## Whoever joined over a bad line heard the time late. What the host says twice a second puts it right.
func test_multitude_clock() -> void:
	var w := world(true); var f: Feature = w.feature("multitude"); var s: Sim = Net.sim; f.hello({m = [0, PackedVector2Array(), 0, PackedInt32Array(), 0.0, 100.0, false, PackedInt32Array()]}); f._now = 100.0
	for i in 4: w.st.time = 103.0 + i * 0.5; w._tell_features(); f.step(0.5)
	ok(absf(f._now - w.st.time - 0.5) < 0.6, "three seconds behind the host: %.2f, host %.2f" % [f._now, w.st.time]); var was: float = f._now; w.st.time = was + 0.3; w._tell_features(); ok(f._now == was, "a little is only the line: %.2f" % f._now); w.st.time = was - 4.0; w._tell_features(); ok(f._now == was - 4.0, "ahead is as wrong: %.2f" % f._now); ok(s != null, "a host"); leave(w)
## Loops of a world end with it, also where nothing calls `Sfx.scene` any more.
func test_loops_end() -> void:
	var w := world(true); var p := AudioStreamPlayer3D.new(); var g := AudioStreamGenerator.new(); p.stream = g; Sfx.add_child(p); Sfx.loops.choir = p; p.play(); ok(p.playing, "they sing"); leave(w); ok(not p.playing, "and stop with the world"); Sfx.loops.erase("choir"); p.queue_free()
func test_multitude_seen() -> void:
	var was: int = Settings.v.pilgrims; Settings.v.pilgrims = 3; var far: float = Settings.v.shadow_dist; Settings.v.shadow_dist = 260.0; var w := world(true); var s: Sim = Net.sim; var f: Feature = w.feature("multitude"); var c: NativeCrowd = f.crowd; ok(not f._mms.any(func(m): return m.visible) and c.count() == 0 and f.heard_at()[0][0] == Vector3.INF, "nobody without shrines")
	Stage.shrines(s, 6, Vector2i(0, 40)); s.parts.land.fix(1.0); s.parts.multitude._gather(); for b: Factory.B in s.fac.all.values(): if b.type == "shrine" and not w.fac.all.has(b.id): w._on("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""])
	var told: Array = s.parts.multitude._multi(); w._on("multi", told); w.player.control = false; w.sky.clock = 0.4; f.step(0.1); ok(c.count() == 60 and f._mms[2].visible and f._mms[2].multimesh.visible_instance_count == 60, "sixty at six shrines, and their shadows: %d" % c.count()); for i in 8: f.step(0.1)
	ok(f._solid.size() >= 6 and f._todo.is_empty(), "they know what stands there: %d" % f._solid.size()); ok(not f._look(), "and do not look again before something is built")
	var one: Factory.B = s.fac.of("shrine")[0]; var near := Factory.B.new(); near.pos = one.pos + Vector2i(6, 0); near.def = Data.BUILDINGS.crate; w.builds.changed.emit(near, true); var by := range(6).filter(func(i): var d: Vector2i = Factory.tile(Vector3(f.shrines[i].x, 0, f.shrines[i].y)) - near.pos; return maxi(absi(d.x), absi(d.y)) <= 10).size(); ok(by > 1 and by < 6 and f._todo.size() == by, "%d look where something is built among them: %d" % [by, f._todo.size()]); while f._look(): pass
	near.pos = one.pos + Vector2i(400, 0); w.builds.changed.emit(near, true); ok(f._todo.is_empty() and not f._look(), "none of them far away"); near.pos = one.pos - Vector2i(Data.BUILDINGS.crate.size + 9, 0); w.builds.changed.emit(near, true); ok(f._todo.size() >= 1 and f._todo.size() < 6, "only the nearest at the edge: %d" % f._todo.size()); while f._look(): pass
	# fewer by the setting
	Settings.v.pilgrims = 0; f.step(0.1); ok(c.count() == 0 and f._mms[2].visible, "0 pilgrims, and they do not go in one picture: %d" % c.count()); for i in 9: f.step(0.1)
	ok(not f._mms.any(func(m): return m.visible), "but soon"); Settings.v.pilgrims = 1; f.step(0.1); ok(c.count() == 60, "60 at most"); Settings.v.pilgrims = 3
	# the feed
	var b: Factory.B = s.fac.of("shrine")[0]; var p := w.player; p.control = true; p.pos = w.terrain.at(b.center() + Vector2(0, 6.0)); var at := func() -> Dictionary: return f.aim(p.pos + Vector3.UP * 1.6, Vector3(0, 0, -1))
	s.storage.canned = 15; w.st.storage.canned = 15; w.st.credits = s.credits; var t: Dictionary = at.call(); ok(t.get("use") == "feed" and t.what == b.id and t.cost == {canned = 10}, "ten pots: %s" % t)
	ok(f.aim(p.pos, Vector3(0, 0, 1)).is_empty(), "nothing behind you"); var seen: PackedVector2Array = f.shrines; f.shrines = PackedVector2Array([Vector2(9, 9)]); ok(at.call().is_empty(), "nor where nobody lives"); f.shrines = seen; p.pos.z += 3.0; ok(at.call().is_empty(), "nor from 7 m"); p.pos.z -= 3.0
	told[7] = PackedInt32Array([b.id]); w._on("multi", told); ok(at.call().is_empty() and w.feature("land").word(b) == "10 of 10 pilgrims", "whoever has eaten needs nothing, and one reads how many they are"); told[7] = PackedInt32Array(); w._on("multi", told); ok(at.call().get("use") == "feed", "until they are hungry")
	Net.sim = null; ok(f.use(t) and w.st.storage.canned == 5, "a guest sees them gone at once: %s" % w.st.storage.canned); f.use(t); ok(w.st.storage.canned == 5, "not what is not there"); ok(at.call().is_empty(), "nor does it ask again at once"); f.step(4.0); ok(at.call().get("use") == "feed", "but when the host did not hear of it"); Net.sim = s; ok(not f.use({use = "mount"}), "nothing else is theirs")
	# at dusk
	w.sky.clock = 0.8; w.sky.dark = 0.8; w.sky.storm = 0.0; for i in 400: f.step(0.1)
	ok(c.choir().w > 40.0, "they sing: %s" % c.choir()); ok(f._lamps.filter(func(l): return l.visible and l.light_energy > 0.3).size() == 4, "four lights stand by them: %s" % [f._lamps.map(func(l): return l.light_energy)]); var h: Array = f.heard_at(); ok(h[0][1] > 0.0 and h[0][0].distance_to(w.cam_pos()) < 110.0, "and one hears it: %s" % [h])
	f.alarm = true; c.alarm(true); for i in 300: f.step(0.1)
	ok(c.choir().w == 0.0 and f.heard_at()[0][1] == 0.0 and not f._lamps.any(func(l): return l.visible), "not in danger"); f.alarm = false; c.alarm(false); w.sky.clock = 0.4
	# rays, and games
	var q := c.place(0); ok(f.bodies(q).size() > 0 and f.bodies(q + Vector3(5000, 0, 0)).is_empty(), "rays meet those who are near"); var g: Feature = w.feature("games"); g.now = {id = "hide", phase = "run", left = 60.0, spot = Vector2(q.x, q.z), seeker = 1, who = {}}; for i in 12: f.step(0.1)
	ok(f.bodies(q).is_empty() and c.around(q, 40.0).w == 0.0, "nobody stands where people hide"); g.now = {}; for i in 12: f.step(0.1)
	ok(f.bodies(q).size() > 0, "they come back"); g.now = {id = "race", phase = "run", left = 60.0, spot = Vector2.ZERO, seeker = 0, who = {}}; f.step(0.1); ok(f._race.size() > 60, "the way of a race is free"); g.now = {}; f.step(0.1); ok(f._race.is_empty(), "until it is over"); Settings.v.pilgrims = was; Settings.v.shadow_dist = far; leave(w)
