extends "res://tests/view_spec.gd"
## Settings that change the picture and the sound, what the card is given and how far one sees.

## An illuminated page: its file, its name, and that everything the chronicle may say has room on it.
func test_leaf() -> void:
	var dir := "user://test_pages_%d" % (randi() % 100000); var path := dir + "/deep/one.png"; var img := Image.create(320, 200, false, Image.FORMAT_RGBA8); img.fill(Color.CORAL)
	ok(Leaf.write(img, path) == OK, "written into a folder that was not there"); var back := Image.load_from_file(path); ok(back != null and back.get_size() == Vector2i(1600, 2000) and back.get_format() == Image.FORMAT_RGB8, "and it is a picture of that size"); ok(img.get_size() == Vector2i(320, 200), "the picture it came from stays as it was")
	Engine.print_error_messages = false; var e := Leaf.write(img, path + "/two.png"); Engine.print_error_messages = true; ok(e != OK, "a file in the way is said so");   # the engine would complain about it, too
	DirAccess.remove_absolute(path); DirAccess.remove_absolute(dir + "/deep"); DirAccess.remove_absolute(dir)
	var f := Leaf.file(9, "worm_slain"); ok(f.begins_with("user://pages/day-009-worm_slain-") and f.ends_with(".png") and f.length() == "user://pages/day-009-worm_slain-153012.png".length(), f)
	var odd := Leaf.file(9, "../../a/b\\c:..d").trim_prefix("user://pages/"); ok(not "/" in odd and not ".." in odd and not "\\" in odd and not ":" in odd, odd)
	var had := DirAccess.dir_exists_absolute("user://pages"); DirAccess.make_dir_recursive_absolute("user://pages"); var made := []; for i in 12: var one := Leaf.file(9, "test_twice"); made.append(one); FileAccess.open(one, FileAccess.WRITE).store_8(1)
	var other := {}; for q in made: other[q] = 1; DirAccess.remove_absolute(q)
	ok(other.size() == 12 and made.all(func(q): return q.ends_with(".png")), "kept within one second they do not write over each other: %s" % [other.keys()]); if not had: DirAccess.remove_absolute("user://pages")
	var P = load("res://scripts/client/features/chronicles.gd").Press; P._come(PackedByteArray([1]), 999); ok(P.mail.is_empty(), "an answer nobody waits for is not kept")
	var long := "W".repeat(40); for k in Verses.GREAT:
		for q in Verses.ROWS[k][1]:
			var said := Verses.fill(q, Verses.words(k, long, [long], 12, 77)); var l := Leaf.lay(said); ok(l.fits, "no room for: " + said)
			var again: String = said.left(1) + " ".join(l.rows.map(func(r): return r[1])); ok(again.replace(" ", "") == said.replace(" ", ""), "nothing is lost of: " + said)
			for r in l.rows: var wide: float = UI.font("title", 600).get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, l.px).x; ok(r[0].x + wide <= 1460.5 and r[0].x >= (470.0 if r[0].y < 1530.0 else 140.0) and r[0].y + l.px <= Leaf.LOW, "inside the border: %s" % [r])
	ok(Leaf.lay("And it was so.").px == 64 and Leaf.lay("And they laughed. ".repeat(30)).px < 64, "small letters only when it must be"); ok(Leaf.lay("").rows.is_empty() and Leaf.lay("A").rows.is_empty(), "nothing to say is no trouble")
	var book = load("res://scripts/client/features/chronicles.gd").new(); for i in 14: book.put({key = "worm_slain", day = i, line = str(i), tex = null})
	ok(book.pages.size() == 12 and book.pages[0].day == 13 and book.pages[-1].day == 2, "the last twelve are kept, newest first"); book.free()
## A world for artwork: its features show themselves, but offer nothing and say nothing.
func test_still() -> void:
	var kept := Pad.EXTRA.duplicate(); Net.title = true; var s := Sim.new(5); s.join(1, "Ada"); Net.sim = s; var w := World.new(); add_child(w); w.set_process(false); var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; w.setup(d); w.hud.visible = false; var f := Eager_.new(); w.add_feature("eager", f); Pad.EXTRA.hum = [KEY_U, "x", false, "Hum"]
	for i in 3: w.feature("fruit").step(0.05); f.step(0.05)
	w.player.control = true; w.player.aim.update(); w.player.deeds.command("hum"); w.player.deeds.press(); w.hud.open("eager"); ok(f.steps == 3 and f.asked == 0 and w.player.target.is_empty() and w.hud.win == null, "features are seen there but offer nothing: %d" % f.asked)
	w._on("chronicle", [1, ["And it was evening."], 0]); var book: Feature = w.feature("chronicles"); book.step(0.1); ok(book.days.size() == 1 and book._lines.is_empty() and not book._label.visible, "it reads nothing aloud: %s" % [book._lines]); w._on("vote", ["test", "Who?", ["A", "B"], 5.0, true]); ok(w.feature("votes").open_ and not w.feature("votes").asks(), "nor asks anybody")
	w._on("ate", ["Ada", "discernment", "toil", 1200.0]); ok(not w.hud.banner.visible, "nor tells who did eat"); Pad.EXTRA.assign(kept); Net.sim = null; Net.title = false; w.free()
class Eager_ extends Feature:
	var asked := 0; var steps := 0
	func aim(_o: Vector3, _d: Vector3) -> Dictionary: asked += 1; return {use = "x", text = "Do it"}
	func command(_a: String) -> bool: asked += 1; return true
	func busy() -> bool: asked += 1; return true
	func step(_dt: float) -> void: steps += 1
	func _input(_e: InputEvent) -> void: asked += 1
## In fig leaves and back into what everybody wore, also who came or changed meanwhile.
func test_leaves() -> void:
	var g := Figures.new(); add_child(g); var a := g.nat.spawn(0, 1.0); var b := g.nat.spawn(0, 1.0); var c := g.nat.spawn(0, 1.0); var look := Look.any(4); look[Look.ROBE] = 2; look[Look.CLOAK] = 1; var other := Look.any(9); other[Look.ROBE] = 3
	g.wear(a, look, 1); while not g.dressed(): OS.delay_msec(5); g._arrive()
	var had: PackedInt32Array = g._on[a].parts.duplicate(); var slots := Look.PARTS.keys(); var R := slots.find(Look.ROBE); var K := slots.find(Look.CLOAK); ok(had[R] > 0 and had[K] > 0, "a robe and a cloak"); g.dress(true); var at_now: PackedInt32Array = g._on[a].parts; var fig: int = g._made.robe_leaves
	ok(at_now[R] == fig and at_now[K] == 0 and range(at_now.size()).all(func(i): return i in [R, K] or at_now[i] == had[i]), "leaves instead, all else stays: %s, %s" % [had, at_now]); g.wear(b, other, 2); g.wear(a, other, 1); while not g.dressed(): OS.delay_msec(5); g._arrive()
	ok(g._on[a].parts[R] == fig and g._on[b].parts[R] == fig, "who comes or changes is clothed the same"); g.dress(false); g.wear(c, other, 3); while not g.dressed(): OS.delay_msec(5); g._arrive()
	ok(g._on[a].parts == g._on[c].parts and g._on[b].parts == g._on[c].parts and g._on[c].parts[R] not in [0, fig], "then everybody has what they chose"); ok(Look.PARTS[Look.ROBE].size() == 6 and Look.PARTS[Look.CLOAK].size() == 2 and not Look.PARTS[Look.ROBE].has(Figures.LEAVES), "nobody can choose them"); g.free()
## Somebody puts on the same as another whose clothes are loaded but not on yet: both wear them.
func test_same_clothes() -> void:
	var g := Figures.new(); add_child(g); var a := g.nat.spawn(0, 1.0); var b := g.nat.spawn(0, 1.0); var look := Look.any(9); look[Look.ROBE] = 3; look[Look.CLOAK] = 1; g.wear(a, look, 1)
	while g._coming.keys().any(func(k): return ResourceLoader.load_threaded_get_status("res://assets/models/wear/%s.glb" % k) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): OS.delay_msec(5)
	g.wear(b, look, 2); while not g.dressed(): g._arrive()
	ok(g._on[a].parts == g._on[b].parts and g._on[a].parts[Look.PARTS.keys().find(Look.ROBE)] > 0, "both: %s, %s" % [g._on[a].parts, g._on[b].parts]); g.free()
## Called forth in linen, one person alone: over fig leaves, never dyed, no slime on it, and in no look.
func test_linen() -> void:
	var g := Figures.new(); add_child(g); var a := g.nat.spawn(0, 1.0); var b := g.nat.spawn(0, 1.0); var look := Look.dyed(Look.any(4), Color("5f8fd0")); look[Look.ROBE] = 2; look[Look.CLOAK] = 1; look[Look.HAIR] = 1; look[Look.BEARD] = 2; look[Look.CROWN] = 5; look[Look.TRIM] = 3
	var wait := func() -> void: while not g.dressed(): OS.delay_msec(5); g._arrive()
	g.wear(a, look, 1); g.wear(b, look, 2); wait.call(); var had: PackedInt32Array = g._on[a].parts.duplicate(); var row: int = g._on[a].row; var S := Look.PARTS.keys()
	var pal := func() -> Array: return range(16).map(func(i): return g._paint.get_pixel(i, row))
	var was: Array = pal.call(); var at := func(k: int) -> int: return g._on[a].parts[S.find(k)]
	g.wrap(1, true); ok(at.call(Look.ROBE) == g._made.robe_linen and at.call(Look.CROWN) == g._made.crown_linen and at.call(Look.HAIR) == 0 and at.call(Look.BEARD) == 0 and at.call(Look.CLOAK) == 0 and at.call(Look.LIGHT) == had[S.find(Look.LIGHT)], "strips from head to foot, and the light stays"); ok(g._on[b].parts == had, "nobody else")
	var linen: Array = pal.call(); var dye: Color = linen[5].linear_to_srgb() - Color("efe2c8"); ok(absf(dye.r) + absf(dye.g) + absf(dye.b) < 0.01 and linen[11].a == 0.0, "undyed, without a pattern: %s" % linen[5]); ok(linen[0].is_equal_approx(was[0]) and linen[12].is_equal_approx(was[12]) and linen[13].is_equal_approx(was[13]), "the same skin and face")
	g.soil(1, true); ok(pal.call() == linen, "no slime on it"); g.dress(true); ok(at.call(Look.ROBE) == g._made.robe_linen and g._on[b].parts[S.find(Look.ROBE)] == g._made.robe_leaves, "over fig leaves"); g.dress(false); g.wear(a, look, 1); ok(at.call(Look.ROBE) == g._made.robe_linen, "whoever changes keeps it on")
	g.wrap(1, false); ok(g._on[a].parts == had, "back in what they wore"); ok(pal.call()[6] != was[6], "now the slime shows"); g.soil(1, false); ok(pal.call() == was, "and comes off"); for l: Array in Look.PARTS.values(): ok(not l.any(func(q): return "linen" in q[0]), "nobody can choose it")
	g.free()

# ---------------------------------------------------------------- settings and small helpers
func test_settings() -> void:
	var kept := Settings.v.duplicate(); var was: int = Settings.preset
	for k in Settings.DEFS:
		var d: Array = Settings.DEFS[k]; ok(Settings.v.has(k), k + " has a value"); ok(d.size() == 7 and d[1] in ["Display", "Lighting", "World", "Game", "Controls", "Sound"], k + " is on a page")
		var inside := func(v) -> bool: return v >= 0 and v < d[4].size() if d[2] == "opt" else v >= d[4][0] and v <= d[4][1] if d[2] == "range" else v is bool or d[2] == "mic"
		ok(inside.call(d[3]), k + " starts inside its range"); ok(d[5].size() in [0, Settings.PRESETS.size()], k + ": a value for every preset"); for v in d[5]: ok(inside.call(v), "%s: preset value %s" % [k, v])
	for i in Settings.PRESETS.size(): Settings.use_preset(i); for k in Settings.DEFS: if Settings.DEFS[k][5]: ok(Settings.v[k] == Settings.DEFS[k][5][i], "%s at %s" % [k, Settings.PRESETS[i]])
	Settings.v = kept; Settings.preset = was; Settings.apply()
## In the background the game falls silent for whoever wants that, the crew does not. 100 % is half as loud to the ear as the files are.
func test_hush() -> void:
	var kept := Settings.v.duplicate(); var was: bool = Settings.away; var bus := func(b: String) -> Array: var i := AudioServer.get_bus_index(b); return [AudioServer.get_bus_volume_db(i), AudioServer.is_bus_mute(i)]
	var master: Array = bus.call("Master"); for b in ["Music", "Effects"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)   # without a screen there are none
	Settings.sound.connect(Sfx._vol); Settings.v.merge({master = 0.7, music = 1.0, sfx = 1.0, hush = true}, true); var look := func(x: int) -> Dictionary: Settings.notification(x); return {Music = bus.call("Music"), Effects = bus.call("Effects"), Master = bus.call("Master"), Voice = bus.call("Voice")}
	var here: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_IN); var gone: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_OUT); Settings.v.hush = false; var off: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_OUT); Settings.v.hush = true; look.call(NOTIFICATION_APPLICATION_FOCUS_OUT); var back: Dictionary = look.call(NOTIFICATION_APPLICATION_FOCUS_IN)
	for b in ["Music", "Effects"]: ok(absf(here[b][0] + 10.0) < 0.5 and not here[b][1], "%s at 100 %%: %s" % [b, here[b]]); ok(gone[b][1], b + " is silent in the background"); ok(off[b] == here[b], b + " goes on without the option"); ok(back[b] == here[b], b + " is back as before")
	ok(absf(here.Master[0] - linear_to_db(0.7)) < 0.01, "the master volume is what was set: %s" % [here.Master]); for b in ["Master", "Voice"]: ok(gone[b] == here[b] and not gone[b][1], b + " stays as it is")
	Settings.v.music = 0.01; Settings.sound.emit(); ok(not bus.call("Music")[1], "the lowest step is still heard")
	Settings.sound.disconnect(Sfx._vol); Settings.v = kept; Settings.away = was; for b in ["Music", "Effects"]: AudioServer.remove_bus(AudioServer.get_bus_index(b))
	AudioServer.set_bus_volume_db(0, master[0]); AudioServer.set_bus_mute(0, master[1]); Settings.sound.emit()
## The calm picture is what everybody gets: no preset lays paint on, and nothing saved by an older version does.
func test_calm() -> void:
	var D: Dictionary = Settings.DEFS; ok(D.dabs[3] == Settings.Paint.OFF and D.dabs[5].all(func(x): return x == Settings.Paint.OFF), "no preset paints strokes"); ok(not D.has("canvas") and not D.has("brush"), "older choices are let go")
	ok(D.wiggle[3] == false and D.wiggle[5].is_empty(), "outlines hold still unless somebody asks for it")
	var w := world(); var kept := Settings.v.duplicate(); for on: bool in [false, true, false]: Settings.v.wiggle = on; Settings.apply(); await frames(2); ok(w.ink.get_shader_parameter("wiggle") == float(on), "the switch reaches the pen: %s" % on)
	Settings.v = kept; Settings.apply(); leave(w)
	for q: Array in [["ink", "beat"], ["post", "round_"]]:   # beat: only with the switch. round_: light under water
		var lines := Array(FileAccess.get_file_as_string("res://shaders/%s.gdshader" % q[0]).split("\n")).filter(func(l): return "TIME" in l.get_slice("//", 0) and not q[1] in l); ok(lines.is_empty(), "%s holds still: %s" % [q[0], lines])
## No preset shifts the picture from frame to frame, and whoever chose that keeps it only below full size.
func test_still_edges() -> void:
	var D: Dictionary = Settings.DEFS; ok(D.upscaler[5].all(func(x): return x < 2) and D.aa[5].all(func(x): return x != 3), "presets hold still"); var kept := Settings.v.duplicate(); var was := [Settings.auto, Settings.preset]; Settings.auto = false; Settings.v.dynres = false
	var vp := SubViewport.new(); vp.size = Vector2i(320, 180); add_child(vp)
	for q in [[2, 1.5, 0, Viewport.SCALING_3D_MODE_BILINEAR, 1.0, Viewport.SCREEN_SPACE_AA_SMAA], [2, 1.0, 1, Viewport.SCALING_3D_MODE_BILINEAR, 1.0, Viewport.SCREEN_SPACE_AA_FXAA], [2, 0.7, 0, Viewport.SCALING_3D_MODE_FSR2, 0.7, Viewport.SCREEN_SPACE_AA_DISABLED], [1, 0.77, 2, Viewport.SCALING_3D_MODE_FSR, 0.77, Viewport.SCREEN_SPACE_AA_SMAA], [0, 1.5, 0, Viewport.SCALING_3D_MODE_BILINEAR, 1.5, Viewport.SCREEN_SPACE_AA_DISABLED]]:
		Settings.v.upscaler = q[0]; Settings.v.scale = q[1]; Settings.v.aa = q[2]; Settings.view(vp); ok(vp.scaling_3d_mode == q[3] and is_equal_approx(vp.scaling_3d_scale, q[4]) and vp.screen_space_aa == q[5] and not vp.use_taa, "%s: %s %s %s" % [q, vp.scaling_3d_mode, vp.scaling_3d_scale, vp.screen_space_aa])
	vp.queue_free(); Settings.v = kept; Settings.auto = was[0]; Settings.preset = was[1]; Settings.apply()
## Paint texture, back and forth while playing: only `Screen` has the pass and its dabs, only `World` the strokes on things.
func test_paint() -> void:
	var w := world(); var kept := Settings.v.duplicate(); var P := Settings.Paint; var seen := DisplayServer.get_name() != "headless"; Settings.v.rt = 0; Settings.v.post = 0.8; Settings.v.dabs = P.OFF; Settings.apply(); await frames(3)
	for i: int in [P.OFF, P.SCREEN, P.WORLD, P.SCREEN, P.OFF, P.WORLD, P.OFF, P.SCREEN]:
		Settings.v.dabs = i; Settings.apply(); await frames(3); var on := i == P.SCREEN; var m := w._pm; var c := get_viewport().get_camera_3d(); var name_: String = P.find_key(i)
		ok(m.get_shader_parameter("paint") == (1.0 if on else 0.0) and m.get_shader_parameter("strength") == 0.8 and w.post.visible, "%s: painted on the screen %s" % [name_, m.get_shader_parameter("paint")])
		ok((c.compositor != null and c.compositor.compositor_effects.has(w.daubs)) == on, "%s: dabs only on the screen" % name_); ok(Settings.strokes() == (0.8 if i == P.WORLD else 0.0), "%s: strokes on things %s" % [name_, Settings.strokes()])
		ok((m.get_shader_parameter("held") == true) == (on and seen) and (m.get_shader_parameter("seeds_a") != null) == (on and seen), "%s: held %s" % [name_, m.get_shader_parameter("held")])   # without a screen nothing is ever laid out
	for i: int in P.values(): Settings.v.dabs = i; Settings.v.post = 0.0; Settings.apply(); await frames(2); ok(Settings.strokes() == 0.0 and not w.post.visible and w._pm.get_shader_parameter("held") != true, "the bare picture has no strokes")
	Settings.v = kept; Settings.apply(); leave(w)
## Speed and blows widen the view for a moment. Strokes on things keep the size the view at rest asks for, and the sky has the same lens as the ground.
func test_paint_lens() -> void:
	var w := world(); await frames(3); var p := w.player; var c := p.cam; var t := func(deg: float) -> float: return tan(deg_to_rad(deg) * 0.5)
	p.view.rest = 70.0; c.fov = 70.0; w._lens(); ok(is_equal_approx(w._calm, 1.0) and is_equal_approx(w.sky.lens, t.call(70.0)), "at rest dabs are as the camera says: %s" % w._calm)
	c.fov = 86.0; w._lens(); ok(is_equal_approx(w._calm, t.call(70.0) / t.call(86.0)) and is_equal_approx(w.sky.lens, t.call(70.0)), "a wider view for a moment leaves them alone: %s" % w._calm)
	ok(is_equal_approx(w.sky.mat.get_shader_parameter("lens"), t.call(70.0)), "the sky knows the lens")
	p.view.rest = 0.0; c.fov = 40.0; w._lens(); ok(is_equal_approx(w._calm, 1.0) and is_equal_approx(w.sky.lens, t.call(40.0)), "a mirror or a long lens is a view of its own: %s" % w._calm)
	p.view.rest = 70.0; p.camera_owned = false; c.fov = 55.0; w._lens(); ok(is_equal_approx(w._calm, 1.0) and is_equal_approx(w.sky.lens, t.call(55.0)), "so is a camera somebody else holds: %s" % w._calm)
	p.camera_owned = true; leave(w)
## The automatic preset ends where the card holds the pace, from wherever it starts, and is not talked into the same mistake twice.
## The Tower of Babel ends in its cloud, higher than anybody flies, and that cloud never comes down to earth.
func test_babel() -> void:
	var part := {}; for p in Mats.model("seller"): part[p.name] = [p.xf.origin.y + p.mesh.get_aabb().position.y, p.xf.origin.y + p.mesh.get_aabb().end.y, p.mesh]
	var sky: float = part.cloud[0]; ok(sky > 260.0, "the cloud hangs over everybody who flies, at %.0f m" % sky); ok(part.shaft[1] > sky and part.shaft[1] < part.cloud[1], "the tower ends inside it"); ok(part.pod[1] + 25.0 > sky and part.pod[1] + 25.0 < part.cloud[1], "so do the baskets, at the end of their way")
	var at := {}; for v: Vector3 in part.pod[2].get_faces(): at[roundi(v.y * 100.0)] = true
	var low: float = part.pod[2].get_aabb().position.y; ok(range(12).all(func(i): return at.has(roundi((low + i * 25.0) * 100.0)) or at.has(roundi((low + i * 25.0) * 100.0) + 1) or at.has(roundi((low + i * 25.0) * 100.0) - 1)), "a basket every 25 m, as clockwork 15 lifts them")
	var w := world(true); var s: Sim = Net.sim; var b := s.fac.add("seller", Vector2i(20, 20), 0); w.fac.all[b.id] = b; w.builds.added(b); w.builds.flush(); var c: Dictionary = w.builds.cells[b.data.vk]; var up: float = b.data.xf.origin.y; var t := 0.0; var seen := []
	while w.builds.young.has(b.id) and t < 30.0:
		w.builds.grow(0.1); t += 0.1; seen.append([w.builds._heaven(c, b.data.vi, c.sky), c.xf[b.data.vi].origin.y])
	ok(t > 4.0 and t < 12.0, "it takes its time to rise: %.1f s" % t); ok(seen[2][1] < up - 100.0 and absf(seen[-1][1] - up) < 0.01, "out of the ground, and stands on it at last"); ok(seen.all(func(q): return q[0].origin.y > up + 260.0), "its cloud stays above"); ok(seen[2][0].basis.x.length() < 0.1 and seen[-1][0].basis.x.length() > 0.99, "and gathers there")
	w.builds.removed(b); t = 0.0; while w.builds.sinking.has(b.id) and t < 30.0: w.builds.grow(0.1); t += 0.1
	ok(t > 4.0 and t < 12.0 and c.ids.is_empty(), "and to fall: %.1f s" % t); leave(w)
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
## Frame generation rests while its pictures cannot come evenly.
func test_pace() -> void:
	var run := func(pace: Pace, ms: float, count: int, hz: float, over: float, took := 0.0, capped := false) -> Array:
		var t := 0.0
		while t < over:
			t += ms; var say := pace.feed(ms, count, 1000.0 / hz, took, capped); if say: return [say, t]
		return [0, t]
	var p := Pace.new(); ok(run.call(p, 21.0, 4, 280.0, 3000.0)[0] == 0, "one uneven stretch is not enough"); var r: Array = run.call(p, 21.0, 4, 280.0, 2000.0); ok(r[0] == 1 and p.resting and absf(p.seen - 21.0) < 0.1, "280 Hz, 4x, 21 ms: rests after two, %s" % [r])
	p.reset(); ok(run.call(p, 13.9, 4, 280.0, 20000.0)[0] == 0 and not p.resting, "13.9 ms is in time")
	p.reset(); ok(run.call(p, 33.0, 2, 60.0, 20000.0)[0] == 0, "60 Hz, 2x, 33 ms"); ok(run.call(p, 50.0, 2, 60.0, 8000.0)[0] == 1, "50 ms is not")
	p.reset(); run.call(p, 13.9, 4, 280.0, 1500.0); ok(p.feed(400.0, 4, 1000.0 / 280.0, 0.0, false) == 0, "a hitch"); ok(run.call(p, 13.9, 4, 280.0, 6000.0)[0] == 0, "is left out")
	p.reset(); run.call(p, 21.0, 4, 280.0, 8000.0); ok(run.call(p, 14.0, 4, 280.0, 60000.0)[0] == 0, "no room to spare: it goes on resting")
	p.reset(); run.call(p, 21.0, 4, 280.0, 8000.0); r = run.call(p, 8.0, 4, 280.0, 700000.0); ok(r[0] == 2 and not p.resting and absf(r[1] - Pace.WAIT) < 50.0, "tries again after the wait: %s" % [r])
	p.pause(); ok(run.call(p, 21.0, 4, 280.0, 8000.0)[0] == 1, "rests once more"); r = run.call(p, 8.0, 4, 280.0, 700000.0); ok(r[0] == 2 and absf(r[1] - 2.0 * Pace.WAIT) < 50.0, "and waits twice as long: %s" % [r])
	for i in 8: run.call(p, 21.0, 4, 280.0, 8000.0); run.call(p, 8.0, 4, 280.0, 700000.0)
	ok(p.wait() == Pace.LONGEST, "never longer than ten minutes")
	p.reset(); ok(run.call(p, 16.7, 2, 60.0, 8000.0, 25.0, true)[0] == 1, "under a frame rate limit a slow world rests it"); ok(run.call(p, 16.7, 2, 60.0, 30000.0, 18.0, true)[0] == 0, "and it stays so while the world is slow"); ok(run.call(p, 16.7, 2, 60.0, 30000.0, 10.0, true)[0] == 2, "not once it is quick")
	var kept: Array = [Settings.v.gen, Settings.rests, Settings._apply_in, Settings._save_in]
	Settings.v.gen = 3; Settings.rests = false; ok(Settings.made() == 3, "4x"); Settings.rest(true, "test"); ok(Settings.made() == 0 and Settings.v.gen == 3, "resting, and still chosen"); Settings.put("gen", 2); ok(not Settings.rests and Settings.made() == 2, "a choice ends the rest")
	Settings.rest(true, "test"); Settings.put("sens", Settings.v.sens); ok(Settings.rests, "a hand on the mouse does not")
	Settings.v.gen = kept[0]; Settings.rests = kept[1]; Settings._apply_in = kept[2]; Settings._save_in = kept[3]
func test_words() -> void:
	ok(UI.clock(0.0) == "0:00" and UI.clock(61.4) == "1:01" and UI.clock(-5.0) == "0:00", "clock"); ok(UI.clock(3700.0).length() < 8, "hours: " + UI.clock(3700.0))
	for x in [0.0, 1.0, 999.0, 1000.0, 15300.0, 2.5e6, 7e8]: ok(UI.short(x).length() in range(1, 8), "short %s: %s" % [x, UI.short(x)])
	for a in [["10.1.2.3", true], ["192.168.0.9", true], ["172.16.0.1", true], ["172.40.0.1", false], ["8.8.8.8", false]]: ok(Invite.private(a[0]) == a[1], "%s at home: %s" % a)
	ok(Discord._fit("x".repeat(400)).length() == 128, "Discord takes 128 letters"); ok(Discord._many(1, "machine") == "1 machine" and Discord._many(3, "machine") == "3 machines", "one and many")
	for k in ["body", "title"]: for q in [400, 600, 800]: var f := UI.font(k, q); ok(f != null and f.get_string_size("Messiah", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > 30.0, "font %s %d" % [k, q])
	@warning_ignore("static_called_on_instance")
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
## From behind the garden is as thick around you as through your own eyes, and to look from one to the other plants nothing anew.
func test_view_behind() -> void:
	var w := world(false); var p := w.player; await frames(3); p.puppet = false; p.control = true; p.camera_owned = true; p.pos = w.terrain.at(Vector2(60, 90)); p.view.dist = 12.0; p.view.first_person = true; p.view.own_blend = 1.0; await frames(3)
	var own := w.middle(); ok(own.distance_to(w.cam_pos()) < 0.01, "through your own eyes: where they are"); p.view.first_person = false; p.view.own_blend = 0.0; await frames(90)
	ok(w.cam_pos().distance_to(p.pos) > 5.0, "from behind the camera stands off: %.1f m" % w.cam_pos().distance_to(p.pos)); ok(w.middle().distance_to(own) < 2.5, "and the middle stays with you: %.1f m" % w.middle().distance_to(own))
	ok(w.figs.close > w.cam_pos().distance_to(p.pos), "your own body is drawn in full"); p.camera_owned = false; ok(w.middle() == w.cam_pos(), "a film looks for itself"); leave(w)

# ---------------------------------------------------------------- the world
## A building is drawn into the shadows once for each way it moves and not once for each of its materials, and nothing of it is missing there.
func test_one_shadow() -> void:
	var drawn := 0; var dark := 0; var types := Data.BUILDINGS.keys().filter(func(k: String) -> bool: return k != "temple" and ResourceLoader.exists("res://assets/models/%s.glb" % k)); var of := func(m: ShaderMaterial) -> Array: return [m.shader, m.get_shader_parameter("anim"), m.get_shader_parameter("sway")]
	for t: String in types + Array(ResourceLoader.list_directory("res://assets/models")).filter(func(f: String) -> bool: return f.begins_with("trim_")).map(func(f: String) -> String: return f.get_basename()):
		for p: Dictionary in Mats.model(t):
			var ways := []; var seen := 0; var box := AABB(); var mesh: Mesh = p.mesh
			for i in mesh.get_surface_count(): var m: ShaderMaterial = mesh.surface_get_material(i); if not "shadows_disabled" in m.shader.code: seen += 1; if not of.call(m) in ways: ways.append(of.call(m))
			drawn += seen; if p.name == "cloud": continue
			dark += p.shade.get_surface_count() if p.has("shade") else seen; if not p.has("shade"): ok(seen < 2, "%s/%s: set tools/shade_import.gd in its .import file" % [t, p.name]); continue
			var has := []; for i in p.shade.get_surface_count(): has.append(of.call(p.shade.surface_get_material(i)))
			ok(ways.all(func(x: Array) -> bool: return x in has) and has.all(func(x: Array) -> bool: return x in ways), "%s/%s: its shadow moves as it does" % [t, p.name]); box = p.shade.get_aabb(); ok(box.grow(0.02).encloses(mesh.get_aabb()) or seen < mesh.get_surface_count(), "%s/%s: and is as large, %s not %s" % [t, p.name, box, mesh.get_aabb()])
	ok(dark * 3 < drawn, "%d surfaces in the shadows instead of %d" % [dark, drawn])
func test_effects() -> void:
	var w := world(); await frames(2); var p: Vector3 = w.player.pos
	for k: String in Fx.BURSTS: w.fx.burst(k, p); ok(w.fx._pool.has(k) and w.fx._pool[k].any(func(e): return e.position == p), "burst " + k)
	w.fx.sparks(p); w.fx.beam(p, p + Vector3(0, 0, 9), Color.WHITE); w.fx.flash(p, Color.WHITE, 2.0, 5.0, 0.1); var was := w.fx.get_child_count(); for i in 60: w.fx.update(0.05)
	ok(w.fx.beams.any(func(q): return q[1] < 0.0) and w.fx.get_child_count() <= was, "nothing piles up"); ok((w.fx.beams + w.fx.lights).all(func(q): return not q[0].visible), "beams and flashes go out"); leave(w)
## Nothing may show when a field of plants goes from one mesh to the next: each holds all that the shader still draws of any plant in it, see Levels.
func test_levels_of_plants() -> void:
	for count: String in Levels.KINDS:
		var all := Levels.of(count); var t := all.map(func(m: ArrayMesh) -> int: return range(m.get_surface_count()).reduce(func(a: int, i: int) -> int: return a + m.surface_get_array_index_len(i), 0) / 3)
		ok(all.size() == Levels.KINDS[count].steps.size() and range(1, t.size()).all(func(i: int) -> bool: return t[i] < t[i - 1]) and t[-1] < 400, "%s, each plainer than the one before: %s" % [count, t])
		var how: Dictionary = Levels.KINDS[count]; for k in range(1, how.steps.size()): var d := Levels.from(how, k); ok(minf(Levels.share(d, 1.0), 1.0) <= how.steps[k].x + 1e-3, "mesh %d holds all that is seen from %.1f on" % [k, d])
	var w := world(); var g := w.garden; var cam := get_viewport().get_camera_3d(); var bad := 0; var seen := {}; var fields := 0
	for i in 12:
		var at: Vector3 = w.terrain.at(Vector2(120, 90) + Vector2.from_angle(i) * i * 30.0) + Vector3.UP * (2.0 + 9.0 * (i % 4)); cam.global_position = at; g.update(at + Vector3(20.0 * (i % 3), 0, 0), 0.016, true); var near := Levels.reach(cam); var drawn := {}
		for k: Vector3i in g._f:
			if k.x != 3 and not Garden.TREES.has(k.x): continue
			for j in g._f[k].nodes.size():
				var m: MultiMeshInstance3D = g._f[k].nodes[j]; var v: PackedFloat32Array = m.get_meta("v"); var step := Levels.of(g._f[k].names[j]).find(m.multimesh.mesh as ArrayMesh); var span: Vector4 = m.get_instance_shader_parameter("span"); fields += 1
				for a in range(0, v.size(), 12):
					var o := Vector3(v[a + 3], v[a + 7], v[a + 11]) + m.position; var far := o.distance_to(g._mid); if far < span.y or far >= span.w: continue
					var spot := Vector2i(roundi(o.x * 10.0), roundi(o.z * 10.0)); seen[step] = true; if k.x != 3: drawn[spot] = drawn.get(spot, 0) + 1
					if step > 0 and minf(Levels.share(o.distance_to(at), near * Levels.KINDS[g._f[k].names[j]].near, Levels.whole(g._f[k].names[j]).y), 1.0) > Levels.KINDS[g._f[k].names[j]].steps[step].x + 1e-3: bad += 1
		ok(drawn.size() > 300 and drawn.values().all(func(c: int) -> bool: return c == 1), "%d trees, each drawn by one layer" % drawn.size())
	@warning_ignore("integer_division")
	ok(bad == 0 and seen.size() >= 6, "no mesh lacks what should be seen: %d, steps %s" % [bad, seen.keys()]); ok(fields / 12 < 1800, "%d fields at a time" % (fields / 12)); leave(w)
func test_levels_of_plain_models() -> void:
	var w := world(); var t := w.tv; var was := Levels.now; var l: Array = t.lying.filter(func(q): return q[3] == 0 and q[1] > 20)[0]; var at: Vector3 = l[4]; var count := []
	for d: float in [0.0, 300.0, 600.0, 5000.0]: t.update(at + Vector3(d + 64.0, 5, 0), 0.016); count.append(l[0].visible_instance_count)
	ok(count[0] >= count[1] and count[1] > count[2] and count[2] >= count[3] and count[3] == 0, "small stones go first: %s of %d" % [count, l[1]])
	var z: PackedFloat32Array = t._sizes[l[0]]; var up := z.duplicate(); up.sort(); ok(z == up and z[0] < 0.0, "the largest comes first")
	var a := GeometryInstance3D.new(); w.add_child(a); Levels.between(a, 100.0, 0.0); Levels.turn(2.0, get_tree()); ok(a.visibility_range_begin == 200.0 and a.visibility_range_end == 0.0, "a long lens sends the plain one further out")
	Levels.turn(was, get_tree()); ok(is_equal_approx(a.visibility_range_begin, 100.0 * was), "and back"); a.free(); leave(w)
func test_garden_seen() -> void:
	var w := world(); var c: Vector3 = w.terrain.at(Vector2(120, 90)); w.garden.update(c, 0.016, true); var a := w.garden.census(c); ok(a.size() > 8 and a.values().all(func(x): return x[0] > 0), "something grows: %s" % a)
	w.garden.shake(c, 8.0, 1.0); for i in 30: w.garden.update(c + Vector3(i, 0, 0), 0.05); w.pool.update(0.05, c)
	ok(w.pool.deep(c) >= 0.0 and is_finite(w.pool.deep(c)), "depth of water"); w.garden.update(c, 0.1, true); await frames(1); var kids := w.garden.get_child_count(); for i in 6: w.garden.update(c + Vector3(400.0 * (i % 2), 0, 0), 0.1, true); await frames(1)
	w.garden.update(c, 0.1, true); await frames(1); ok(w.garden.get_child_count() <= kids * 1.2, "walking about piles nothing up: %d, then %d" % [kids, w.garden.get_child_count()]); leave(w)
## The light changes slowly the whole day, never by a jump, and there is always some.
func test_day() -> void:
	var w := world(); await frames(1); var last := Vector3.ZERO; var worst := 0.0; var dark := 9.0
	for i in 721:
		@warning_ignore("standalone_ternary")
		w.sky.clock = fposmod(i / 720.0, 1.0); w.sky.update(); var d: Vector3 = w.sky.sun_dir(); ok(d.is_finite() and absf(d.length() - 1.0) < 0.01, "a direction at %d" % i) if i % 60 == 0 else null
		if i > 0: worst = maxf(worst, last.angle_to(d))
		last = d; dark = minf(dark, w.sky.env.ambient_light_energy + w.sky.sun.light_energy)
	ok(dark > 0.7, "dark at some hour: %.2f" % dark)
	ok(worst < deg_to_rad(3.0), "the sun jumps by %.1f degrees" % rad_to_deg(worst)); leave(w)
func test_no_rays() -> void:
	var w := world(); var kept: int = Settings.v.rt; for q in 4: Settings.v.rt = q; Settings.apply(); await frames(2)
	ok(is_instance_valid(w.rt), "the world goes on"); Settings.v.rt = kept; Settings.apply(); leave(w)
	for f in ["raygen", "hit", "common"]: ok(FileAccess.get_file_as_string("res://scripts/rt/%s.txt" % f).length() > 200, f)
## One picture for the rays, over and over, without a card that can trace: what goes wrong there goes wrong in every one of them, and no
## other test turns them on. tests/leviathan.sh rays looks at every model.
func test_rays_frame() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var f = h[5]; var place: Array = []
	for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 3.0 and f._gap() < 9.0: place = to; break
	set_(h, place); for q in [["panel", 2, 2], ["roof", 2, 2], ["turret", 0, 0], ["crate", 4, 4]]: s.parts.village.deck.put(q[0], Vector2i(q[1], q[2]), 0)
	w._on("deck", s.parts.village.deck.rows()); s.players[2].deck = Vector3(0, Deck.Y, 5); s.seats.hold(s.players[2], e.id, 255); s.spawn("harvester", e.pos + Vector2(60, 0)); s.spawn("thopter", e.pos + Vector2(70, 0)); s.serpents.spawn_worm(e.pos + Vector2(0, 80)).state = "circle"; s.spawn("enemy", e.pos + Vector2(20, 60), "raider").cd = 1e9
	await h[6].call(func(): return f.rungs.visible and w.ents.view.size() > 4, 3.0); w.rt._build(); var fx: RTEffect = w.rt.fx; var count := 0
	for i in 4: w.rt._frame(); count = fx._dy.size(); await frames(2)
	var names: Array = fx._dy.map(func(d): return d[0]); ok(names.all(func(k): return fx.geos.has(k)), "all of it is known: %s" % [names.filter(func(k): return not fx.geos.has(k))]); for k in ["behemoth/", "panel/", "roof/", "turret/", "crate/", "ladder/", "person/", "serpent_seg/", "thopter/"]: ok(names.any(func(x): return x.begins_with(k)), "%s is traced" % k)
	ok(count > 40 and fx._dy.all(func(d): return (d[1] as Transform3D).is_finite()), "%d parts" % count)
	var on_it := func() -> Array: return ["panel", "roof", "crate", "ladder"].filter(func(k): return fx._dy.any(func(d): return d[0].begins_with(k + "/")))
	for far in [180.0, 420.0]: w.player.control = false; w.player.pos = s.terrain.at(e.pos + Vector2(far, 0)); await h[6].call(func(): return false, 0.3); w.rt._frame(); ok(on_it.call() == (["panel", "roof", "crate"] if far < 200.0 else []), "%d m away the rays leave out what nobody sees: %s" % [far, on_it.call()])
	leave(w)
