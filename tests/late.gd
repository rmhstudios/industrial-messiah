extends SceneTree
## The rules in a late game: 500 machines and 1500 belts, a raid of 60, eight people, five harvesters, two serpents. Prints what a tick costs, part by
## part. godot --headless --path . -s tests/late.gd [-- LIMIT]: fails when a tick takes longer than LIMIT ms on average.
func _init() -> void:
	await process_frame
	var St: Variant = load("res://scripts/client/stage.gd"); seed(1); var s := Sim.new(5); St.rich(s, 9, false); St.base(s); St.harvesters(s, 5)
	for i in 8: var p := s.join(i + 1, "P%d" % i); p.pos = s.terrain.at(Vector2(10 + i * 3, 20))
	var n := 0; var kinds := ["smelter", "assembler", "turret", "crate", "wind", "refinery"].filter(func(k): return Data.BUILDINGS.has(k))
	for r in range(20, 100, 4):
		for a in 80:
			@warning_ignore("integer_division")
			var q := Vector2i(Vector2.from_angle(a * TAU / 80) * r); if n < 600 and s.fac.add(kinds[(a / 7) % kinds.size()], q, 0): n += 1
	var m := 0; for x in range(-60, 60): for y in range(-60, 60, 5): if m < 1500 and s.fac.add("belt1", Vector2i(x, y), 0): m += 1
	for i in 60: var e := s.spawn("enemy", Vector2.from_angle(i * 0.3) * (90 + i % 9 * 4), ["raider", "duelist", "gunner", "saboteur"][i % 4]); e.maxhp = 99999; e.hp = 99999; e.house = i % 4
	for i in 2: s.serpents.spawn_worm(Vector2(260, 40 * i), i == 1)
	print("%d machines, %d buildings, %d creatures" % [s.fac.machines.size(), s.fac.all.size(), s.ents.size()])
	Probe.on = true; var all := []
	for i in 600:
		var t := Time.get_ticks_usec(); s.tick(); all.append(Time.get_ticks_usec() - t); Probe.go()
		if i % 5 == 0: s.views.slow_state(); Probe.lap("state"); s.views.ent_snapshot(); Probe.lap("snapshot"); s.views.player_snapshot(); Probe.lap("people"); s.views.active_ids(); Probe.lap("active")
	all.sort(); Probe.report(); print("TICK avg %.3f p99 %.3f worst %.3f ms" % [all.reduce(func(a, b): return a + b) / 600000.0, all[594] / 1000.0, all[-1] / 1000.0]); var top := OS.get_cmdline_user_args(); quit(int(not top.is_empty() and all.reduce(func(a, b): return a + b) / 600000.0 > float(top[0])))
