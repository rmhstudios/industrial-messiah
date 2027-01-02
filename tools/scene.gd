extends Node
## Frames of an entrance scene, in one start of the game, and a sheet of them: tools/scene.sh OUT_DIR [og_gate|og_wake|wakes] [seconds ...]. Without seconds twelve, evenly.
## `wakes` instead of a scene: the four waking scenes in one start, each captain there, a row for each in wakes.png; `wakes:nimrod,tubal` only those. SIZE=960x540 for larger ones. The keep is raised for the picture, on level ground, as where its rules let it stand.

class NoWarm extends RefCounted:   ## the world takes it for a director, and so does not show every model once before the first picture: minutes on software
	var a := {}
	func tick(_dt: float) -> void: pass

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[0]; var name_ := a[1] if a.size() > 1 else "og_gate"; var wakes := name_.begins_with("wakes")
	var only := name_.get_slice(":", 1).split(",") if ":" in name_ else PackedStringArray(Keeps.IDS)
	var names: Array = Array(only).map(func(wake): return wake + "_wake") if wakes else [name_]; var d := Scene.read(names[0]); var times: Array = Array(a.slice(2)).map(func(x): return float(x))
	if times.is_empty(): times = [1.0, 3.4, 5.9, 7.2] if wakes else range(12).map(func(i): return (i + 0.5) * float(d.len) / 12.0)
	DirAccess.make_dir_recursive_absolute(out); Settings.temp = true;
	Net.host({seed = 5, crew = 0, name = "scene"}, false); var s: Sim = Net.sim; s.raid_t = 1e9; var q := s.views.welcome(1); q.you = 1; q.pos = s.players[1].pos; var w := World.new(); w.director = NoWarm.new(); add_child(w); w.setup(q); for n: String in names: w.terrain.level_keep(Scene.read(n).keep)
	RenderingServer.render_loop_enabled = false
	print("SHOT world up, warm ", World.warms())
	var k: Object = w.feature("keep"); var up := {k = names.map(func(n): return [Keeps.IDS.find(Scene.read(n).keep), 1, 0, 0, 0, 20, 0])}; k.state(up); for n: String in names: k._at_gate[Scene.read(n).keep] = true
	var p := w.player
	for i in 150: s.ents.clear(); w.ents.view.clear(); k.state(up); await get_tree().process_frame   # until the loading cover is gone
	Net.process_mode = Node.PROCESS_MODE_DISABLED; w.ents.view.clear(); k.state(up)   # the host says no more, or its rules would take the keep away again
	print("SHOT settled")
	var sheet: Image = null; var cols := times.size() if wakes else 3
	for row in names.size():
		name_ = names[row]; d = Scene.read(name_); var v: KeepView = k.props(d.keep); var g: Transform3D = v.gate_at()
		var from := g * (Vector3(0, 0, 9.0) if name_.ends_with("gate") else Vector3(-4.0, 0, -22.0)); var folk := []
		p.control = true; p.pos = from; p.yaw = atan2(g.basis.z.x, g.basis.z.z); Settings.profile.scenes = []
		if name_.ends_with("wake"):   # the captain where the host would seat him, looking at his inner gate
			var at := v.captain_at(); var door := v.world_at(Keeps.pairs(d.keep, "I")[0][0]); folk = [900 + row]; w.feature("captains")._new(folk[0], d.keep, at, 0.0); w.feature("captains").act(folk[0], "sit", at, atan2(at.x - door.x, at.z - door.z), 0.0)
			print("SHOT %s sits at %s of his gate" % [d.keep, g.affine_inverse() * at])
		if not Scene.play(name_, g, folk): printerr("SHOT no scene"); get_tree().quit(1); return
		for i in times.size():
			var at: float = times[i]; w.cine.t = maxf(at - 0.5, 0.0)
			var posed: Array = d.cues.filter(func(c): return c[1] == "pose" and c[0] <= w.cine.t); if posed: w.cine._cue(posed[-1], true)
			for n in 16:
				RenderingServer.render_loop_enabled = n >= 13; k.state(up); p.pos = from; w.cine._at_pos = from; await get_tree().process_frame
			await RenderingServer.frame_post_draw; var img := get_viewport().get_texture().get_image(); RenderingServer.render_loop_enabled = false
			img.save_png("%s/%s_%04.1f.png" % [out, name_, at])
			if sheet == null: sheet = Image.create(img.get_width() * cols, img.get_height() * names.size() * ceili(times.size() / float(cols)), false, img.get_format())
			@warning_ignore("integer_division")
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i % cols, row + i / cols) * img.get_size()); sheet.save_png("%s/%s.png" % [out, "wakes" if wakes else name_])
			print("SHOT %s %.1f s" % [name_, at])
		w.cine.stop()
	get_tree().quit()
