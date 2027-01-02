extends "res://tests/view_spec.gd"
## What scripts name is there, what one side says the other knows, and what a picture is made of.

# ---------------------------------------------------------------- what scripts name must be there
func test_files_there() -> void:
	var all := found("\"(res://[A-Za-z0-9_./]+\\.[a-z0-9]+)\""); ok(all.size() > 40, "%d files named" % all.size())
	for f: String in all: ok(ResourceLoader.exists(f) or FileAccess.file_exists(f), "%s names %s" % [all[f], f])
	for b in Data.BUILDINGS: if Data.BUILDINGS[b].kind not in ["belt", "kit"]: ok(Models.has(b), "a model for %s" % b)
## `Models` finds a model by its name alone, so no two of its folders may hold the same one, and none lies outside of them.
func test_models_in_folders() -> void:
	var seen := {}
	for folder: String in Models.FOLDERS:
		for f in ResourceLoader.list_directory(Models.ROOT + folder):
			if f.ends_with(".glb"): ok(not seen.has(f), "%s lies in %s and in %s" % [f, seen.get(f), folder]); seen[f] = folder
	ok(seen.size() > 200 and seen.size() == Models.names().size(), "%d models in folders" % seen.size())
	for f in ResourceLoader.list_directory(Models.ROOT): ok(not f.ends_with(".glb"), "%s lies loose, see scripts/models.gd" % f)
func test_sounds_there() -> void:
	var have := {}; for f in ResourceLoader.list_directory("res://assets/audio"): if f.ends_with(".ogg"): have[f.trim_suffix(".ogg").rstrip("0123456789")] = true
	var all := found("Sfx\\.play\\(\"([a-z_]+)\""); ok(all.size() > 40, "%d sounds named" % all.size())
	for s: String in all: ok(have.has(s), "%s plays %s" % [all[s], s])
	for s: String in Sfx.LOOPS: ok(have.has(s), "loop " + s)
	for s: String in ["wind", "storm", "birds"]: ok(have.has(s), s)
	for s in ["battle", "night", "work", "calm", "title", "deliver", "deliver_many"] + Sfx.NIGHTS + Sfx.SONGS.keys() + Sfx.FIGHTS.keys(): ok(ResourceLoader.exists("res://assets/audio/music_%s.ogg" % s), "music " + s)
## What one side says the other must know.
func test_heard() -> void:
	var client := ""; for f in scripts("res://scripts/client") + PackedStringArray(["res://scripts/net.gd"]): client += FileAccess.get_file_as_string(f)
	var said := found("emit\\.call\\(\"([a-z_]+)\""); said.merge(found("_emit\\(\"([a-z_]+)\"")); ok(said.size() > 35, "%d messages" % said.size())
	for m: String in said: ok(client.count("\"%s\"" % m) > (1 if said[m] == "net.gd" else 0), "%s says %s, nobody listens" % [said[m], m])
	var host := FileAccess.get_file_as_string("res://scripts/net.gd"); for f in scripts("res://scripts/sim"): host += FileAccess.get_file_as_string(f)
	var asked := found("Net\\.send\\(\"([a-z_]+)\""); asked.merge(found("guess\\.act\\(\"([a-z_]+)\"")); ok(asked.size() > 45, "%d requests" % asked.size())
	for a: String in asked: ok(host.contains("\"%s\"" % a), "%s asks for %s, the host does not know it" % [asked[a], a])
## Nights take turns with the sung one. A great rank has a song that nothing but a fight cuts short.
func test_songs() -> void:
	var was := [Sfx.track, Sfx._hold, Sfx._night]; Sfx.track = "calm"; Sfx._hold = 0.0; Sfx._night = 0
	ok(Sfx.nightly() == "blessed", "the first night is sung"); Sfx.track = "blessed"; ok(Sfx.nightly() == "blessed" and Sfx.nightly() == "blessed", "and stays so till morning")
	Sfx.track = "work"; Sfx._hold = 9.0; ok(Sfx.nightly() == "blessed", "it does not change its mind while the day still plays"); Sfx._hold = 0.0; ok(Sfx.nightly() == "night", "the next is not sung")
	Sfx.track = "battle"; Sfx.sing("throne"); ok(Sfx._hold == 0.0, "nobody sings in a fight"); Sfx.track = "calm"; Sfx.sing("throne"); ok(Sfx._hold == Sfx.SONGS.throne, "the song is let finish")
	for song: String in Sfx.SONGS: var s: AudioStream = load("res://assets/audio/music_%s.ogg" % song); ok(absf(s.get_length() - Sfx.SONGS[song]) < 1.0, "%s lasts %.1f s" % [song, s.get_length()])
	ok(Data.SUNG_RANK < Data.PROPHECIES.size(), "there is a rank for it"); Sfx.track = was[0]; Sfx._hold = was[1]; Sfx._night = was[2]
## Who prays hears it at once and with as many voices as there are friends. A raid begins with its song, and a serpent is louder than both.
func test_raid_songs() -> void:
	var was := [Sfx.track, Sfx._fight, Sfx._praying, Sfx._hold]; Sfx.track = "work"; Sfx._fight = ""; Sfx._praying = 0
	ok(Sfx.fight(false, false) == "battle", "a fight that is no raid is as before"); ok(Sfx.fight(true, false) == "stand", "a raid begins with the song"); Sfx.track = "stand"; ok(Sfx.fight(true, false) == "stand", "and it goes on")
	Sfx._fight = "stand"; ok(Sfx._ends(150.5) and not Sfx._ends(149.0), "to its end"); ok(Sfx.fight(false, false) == "stand", "the raid is over: they finish the line"); Sfx._fight = "stand"
	ok(Sfx.fight(true, true) == "battle", "a serpent ends it"); Sfx.track = "battle"; ok(Sfx.fight(true, false) == "battle", "and what plays then is not cut either"); ok(Sfx.fight(false, false) == "battle" and Sfx.fight(true, false) == "stand", "the next raid has the song again")
	Sfx.pray(1); ok(Sfx.fight(true, false) == "deliver", "one prays even while they come"); ok(Sfx.fight(true, true) == "battle", "not while a serpent does"); Sfx.track = "calm"; Sfx._hold = 0.0; Sfx.sing("throne"); ok(Sfx._hold == 0.0, "no other song comes between")
	var v: AudioStreamSynchronized = Sfx.vow(); ok(v.stream_count == 2 and absf(v.get_sync_stream(0).get_length() - v.get_sync_stream(1).get_length()) < 0.001, "both halves are as long as each other"); ok(v.get_sync_stream(0).loop and v.get_sync_stream(1).loop, "and go round")
	ok(v.get_sync_stream_volume(1) < -50.0, "alone: one voice"); var old := -60.0
	for i in [2, 3, 4, 5]: Sfx.pray(i); ok(v.get_sync_stream_volume(1) > old, "%d pray: more voices" % i); old = v.get_sync_stream_volume(1)
	Sfx.pray(9); ok(v.get_sync_stream_volume(1) == 0.0, "no louder than all"); Sfx.pray(0); ok(Sfx._praying == 0 and Sfx.fight(false, false) == "battle", "nobody prays any more")
	for song: String in Sfx.FIGHTS: var s: AudioStream = load("res://assets/audio/music_%s.ogg" % song); ok(absf(s.get_length() - Sfx.FIGHTS[song]) < 0.1, "%s lasts %.1f s" % [song, s.get_length()])
	ok(absf(fposmod(Sfx.FIGHTS.stand + 0.001, Sfx.LINE)) < 0.01, "whole lines"); Sfx.track = was[0]; Sfx._fight = was[1]; Sfx._hold = was[3]; Sfx.pray(was[2])
## Everybody moves and holds what they hold in the second world of an evening, too, and after a look into the mirror of the menu.
func test_figures_again() -> void:
	var a := Figures.new(); add_child(a); a.nat.spawn(0, 1.0); a.update(0.016, Vector3.ZERO); var m := Mats.slot("cloth", 0, true); var d := Mats.dyed("cloth", 6); a.free()
	var b := Figures.new(); add_child(b); var i := b.nat.spawn(0, 1.0); b.nat.put(i, Vector3.ZERO, 0.0, 0.0, 0, 0.0, 0.0, Figures.LAMP, 0.0, 0.0); for k in 60: b.update(0.016, Vector3.ZERO)
	for q in [["joints", Mats.joints], ["capes", Mats.capes]]: ok(m.get_shader_parameter(q[0]) == q[1] and d.get_shader_parameter(q[0]) == q[1], "%s: the one that is written to" % q[0])
	ok(d.get_shader_parameter("guise") == Mats.guise, "and the colours"); ok(Mats.slot("cloth", 0, true) == m, "with the materials of before"); b.free()
## What nobody wears or holds near by is not handed to the graphics card, which would draw it for nothing, and what somebody has on is there at once.
func test_figures_only_worn() -> void:
	var f := Figures.new(); add_child(f); var all: Array = f._worn + f._racks; var seen := func() -> Array: return range(all.size()).filter(func(k: int) -> bool: return all[k].visible)
	f.update(0.016, Vector3.ZERO); ok(seen.call() == [], "nobody is there: %s" % [seen.call()])
	var i := f.nat.spawn(0, 1.0); f.nat.bear(i, 1, 1); var at := func(z: float) -> Array: f.nat.put(i, Vector3(0, 0, z), 0.0, 0.0, 0, 0.0, 0.0, 1, 0.0, 0.0); f.update(0.016, Vector3.ZERO); return seen.call()
	f.nat.watch(Vector3.BACK, 0.8, PackedFloat32Array(Figures.UNTIL)); 	var near: Array = at.call(0.0); ok(near.size() > 2 and near.size() < all.size() * 0.5 and near.any(func(k: int) -> bool: return k >= f._worn.size()), "one with a sword: %s of %d" % [near, all.size()])
	var far: Array = at.call(40.0); ok(far.size() > 2 and far != near, "other shapes further off: %s" % [far]); ok(at.call(0.0) == near, "and back")
	f.nat.release(i); f.update(0.016, Vector3.ZERO); ok(seen.call() == [], "gone: %s" % [seen.call()]); f.free()
## A sign over a machine shows the good in the same form as everywhere, not by its colour alone.
func test_good_shapes() -> void:
	var c := Control.new(); add_child(c); var drew := []; c.draw.connect(func(): for k in Data.ITEMS: UI.good(c, k, Rect2(0, 0, 18, 18), 0.5); drew.append(k)); c.queue_redraw(); await frames(2); ok(drew.size() == Data.ITEMS.size(), "all of them: %d" % drew.size()); c.free()
	ok(FileAccess.get_file_as_string("res://scripts/client/hud.gd").contains("UI.good(overlay"), "over machines, too")
## Running and kneeling can be held or pressed once.
func test_press_once() -> void:
	var w := world(); await frames(3); var p := w.player; var pad_: bool = Pad.on; Pad.on = false; p.control = true
	var press := func(k: int): for d in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k as Key; e.pressed = d; p._unhandled_input(e)
	Settings.v.run_press = 0; Settings.v.kneel_press = 0; press.call(KEY_SHIFT); press.call(KEY_ALT); ok(not p.held("run") and not p.held("kneel"), "held, as ever")
	Settings.v.run_press = 1; Settings.v.kneel_press = 1; press.call(KEY_SHIFT); ok(p.held("run"), "pressed once"); press.call(KEY_SHIFT); ok(not p.held("run"), "and once more"); press.call(KEY_SHIFT); p.latch(1.0, false); ok(p.held("run"), "it waits for you to go"); p.latch(0.5, true); p.latch(0.1, false); ok(p.held("run"), "a change of key is no stop"); p.latch(0.3, false); ok(not p.held("run"), "it ends when you stop")
	press.call(KEY_ALT); ok(p.held("kneel"), "on your knees"); p.latch(0.1, false); ok(p.held("kneel"), "still"); p.latch(0.1, true); ok(not p.held("kneel"), "until you go"); press.call(KEY_ALT); press.call(KEY_ALT); ok(not p.held("kneel"), "or press again"); press.call(KEY_ALT); p.deeds.command("jump"); p.latch(0.1, true); ok(not p.held("kneel"), "or jump")
	press.call(KEY_SHIFT); press.call(KEY_ALT); p.gamepad.pad_let_go(); ok(not p.held("run") and not p.held("kneel"), "a window ends both"); Settings.v.run_press = 0; Settings.v.kneel_press = 0; Pad.on = pad_; leave(w)
## Every gauge tells its shader its colour from the start, also one in the colour that a gauge has anyway. Without one the shader draws white, and a full gauge looks empty.
func test_gauge_colour() -> void:
	for c: Color in [UI.BONE, UI.SPICE]:
		var g := UI.Gauge.new(UI.Gauge.BLOCKS, Vector2(180, 30), c); ok(g.m.get_shader_parameter("color") == c, "made in %s, drawn in %s" % [c, g.m.get_shader_parameter("color")])
		g.color = UI.BAD; ok(g.m.get_shader_parameter("color") == UI.BAD, "then red"); g.color = c; ok(g.m.get_shader_parameter("color") == c, "and back"); g.free()
	var w := world(); await frames(3); var h = w.hud; for k: String in ["r_hp", "r_sh", "r_pack", "bar", "obj_bar", "prompt_g"]: var g: UI.Gauge = h.get(k); ok(g.m.get_shader_parameter("color") == g.color, "%s is %s, drawn in %s" % [k, g.color, g.m.get_shader_parameter("color")])
	leave(w)
## Every message a host may send, to the world and what stands on the screen.
func test_messages() -> void:
	var w := world(true); await frames(2); var h = w.hud; var p: Vector3 = w.player.pos
	h.on_message("toast", ["Hello", "good"]); h.on_message("toast", ["No", "bad"]); h.on_message("chat", ["Eve", "hi"]); ok(h.find_children("*", "Label", true, false).any(func(l): return l.text.contains("hi")), "chat is shown")
	for i in Data.PROPHECIES.size(): h.on_message("prophecy", i)
	h.on_message("finale", {time = 9000.0, earned = 1e6, kills = 7, made = {plate = 40}}); h._stay(); ok(w.player.control, "and after the end it goes on"); w.on_message("obj", [3, 0.5]); ok(w.obj == [3, 0.5], "goal"); w.on_message("hurt", [12.0]); ok(w.hurt > 0.0, "a blow shows"); w.on_message("died", null); w.on_message("spawn", p + Vector3(3, 0, 0)); ok(not w.player.dead and w.player.pos == p + Vector3(3, 0, 0), "back on your feet")
	w.on_message("active", PackedInt32Array()); w.on_message("stuck", PackedInt32Array([7, -1])); ok(w.stuck == {7: -1}, "stuck"); w.on_message("look", [9, Look.any(4)]); ok(w.looks.has(9), "a look")
	for i in 40: await get_tree().process_frame
	leave(w)
## All that can be built stands, turns and goes again, and leaves nothing behind.
func test_buildings_seen() -> void:
	var w := world(true); await frames(2); var before := w.fac.all.size(); var id := 1 << 20; var at := Vector2i(60, 60); var ids := []
	for b: String in Data.BUILDINGS:
		if b == "hub" or Data.BUILDINGS[b].kind == "kit": continue
		for r in 4:
			id += 1; at.x += Data.BUILDINGS[b].get("size", 1) + 1; if at.x > 100: at = Vector2i(60, at.y + 7)
			w.placed([id, b, at, r, 1.0, "", ""], false); var q: Factory.B = w.fac.all.get(id); ok(q != null, "%s stands" % b); if q == null: continue
			ids.append(id); ok(w.builds.transform_of(q).is_finite() and not is_zero_approx(w.builds.transform_of(q).basis.determinant()), "%s turned %d" % [b, r]); ok(Models.has(w.builds.shape(q)), "%s is drawn as %s" % [b, w.builds.shape(q)])
	for i in 10: w.builds.update(0.1, w.player.pos); await get_tree().process_frame
	for i in ids: w.gone(i, false)
	for i in 30: w.builds.update(0.2, w.player.pos)
	ok(w.fac.all.size() == before, "all gone again: %d, then %d" % [before, w.fac.all.size()]); leave(w)
