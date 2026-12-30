extends Node
## Frames of an entrance scene, in one start of the game, and a sheet of them: tools/scene.sh OUT_DIR [og_gate|og_wake] [seconds ...]. Without seconds twelve, evenly.
## SIZE=960x540 for larger ones. The keep is raised for the picture, on level ground, as where its rules let it stand.

func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[0]; var name_ := a[1] if a.size() > 1 else "og_gate"; var d := Scene.read(name_); var times: Array = Array(a.slice(2)).map(func(x): return float(x))
	if times.is_empty(): times = range(12).map(func(i): return (i + 0.5) * float(d.len) / 12.0)
	DirAccess.make_dir_recursive_absolute(out); Settings.temp = true;
	Net.host({seed = 5, crew = 0, name = "scene"}, false); var s: Sim = Net.sim; s.raid_t = 1e9; var q := s.welcome(1); q.you = 1; q.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(q); w.terrain.level_keep(d.keep)
	RenderingServer.render_loop_enabled = false
	print("SHOT world up, warm ", World.warms())
	var k: Object = w.feature("keep"); var up := {k = [[Keeps.IDS.find(d.keep), 1, 0, 0, 0, 20, 0]]}; k.state(up); k._at_gate[d.keep] = true; var g: Transform3D = k.props(d.keep).gate_at()
	var from := g * (Vector3(0, 0, 9.0) if name_.ends_with("gate") else Vector3(-4.0, 0, -22.0)); var p := w.player; p.pos = from; p.yaw = atan2(-g.basis.z.x * -1.0, -g.basis.z.z * -1.0)
	for i in 150: s.ents.clear(); w.ents.view.clear(); k.state(up); await get_tree().process_frame   # until the loading cover is gone
	Net.process_mode = Node.PROCESS_MODE_DISABLED; w.ents.view.clear(); k.state(up)   # the host says no more, or its rules would take the keep away again
	print("SHOT settled")
	p.control = true; p.pos = from; Settings.profile.scenes = []
	if not Scene.play(name_, g): printerr("SHOT no scene"); get_tree().quit(1); return
	var sheet: Image = null; var cols := 3
	for i in times.size():
		var at: float = times[i]; w.cine.t = maxf(at - 0.5, 0.0)
		for n in 16:
			RenderingServer.render_loop_enabled = n >= 13; k.state(up); p.pos = from; w.cine._at_pos = from; await get_tree().process_frame
		await RenderingServer.frame_post_draw; var img := get_viewport().get_texture().get_image(); RenderingServer.render_loop_enabled = false
		img.save_png("%s/%s_%04.1f.png" % [out, name_, at])
		if sheet == null: sheet = Image.create(img.get_width() * cols, img.get_height() * ceili(times.size() / float(cols)), false, img.get_format())
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i % cols, i / cols) * img.get_size()); sheet.save_png("%s/%s.png" % [out, name_])
		print("SHOT %s %.1f s" % [name_, at])
	get_tree().quit()
