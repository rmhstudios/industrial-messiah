extends SceneTree
## godot --headless --path . -s tests/view.gd [-- test_name ...]   Unit tests of what the player sees and touches: every test_* in the files of tests/view.
## They need the settings and the network, which come up only after `_init`.

## These first.
const LONG := ["test_carry_ride", "test_chariots_seen", "test_streams_one", "test_streams_three", "test_streams_two", "test_streams_four", "test_streams_six", "test_burrow", "test_windows_late"]


func _initialize() -> void:
	await process_frame
	var tidy := load("res://tests/tidy.gd")
	tidy.start()
	var conf := root.get_node("Settings")
	conf.temp = true
	var values: Dictionary = conf.v.duplicate()
	var profile: Dictionary = conf.profile.duplicate(true)
	var only := Array(OS.get_cmdline_user_args())
	var pool := ""
	if only.size() == 2 and only[0] == "pool":
		pool = only[1]
		only = []
	# nearly all of them stand on the same planet
	load("res://scripts/client/terrain_view.gd").kept = {}

	var n := 0
	var fails := 0
	var all := []
	for file: String in DirAccess.get_files_at("res://tests/view"):
		if not file.ends_with(".gd"):
			continue
		var script: Script = load("res://tests/view/" + file)
		for method: Dictionary in script.get_script_method_list():
			if method.name.begins_with("test_") and (only.is_empty() or method.name in only):
				all.append([script, method.name])
	all.sort_custom(func(a, b): return LONG.has(a[1]) and not LONG.has(b[1]))

	for test: Array in all:
		var method: String = test[1]
		# who makes the folder has the test, see tests/run.sh
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, method]) != OK:
			continue
		var suite: Node = test[0].new()
		root.add_child(suite)
		var started := Time.get_ticks_msec()
		await suite.call(method)
		print("DONE %s %d ms" % [method, Time.get_ticks_msec() - started])
		# or all that come after play with it held
		for key: int in range(KEY_SPACE, KEY_ASCIITILDE) + range(KEY_ESCAPE, KEY_F12 + 1):
			if Input.is_physical_key_pressed(key) or Input.is_key_pressed(key):
				fails += 1
				print("  FAIL %s leaves %s pressed" % [method, OS.get_keycode_string(key)])
				var up := InputEventKey.new()
				up.keycode = key as Key
				up.physical_keycode = key as Key
				Input.parse_input_event(up)
				Input.flush_buffered_events()
		n += suite.n
		fails += suite.fails
		if suite.n == 0:
			fails += 1
			print("  FAIL %s checked nothing" % method)
		suite.free()
		# each starts as in a new game
		root.get_node("Net").stop(false)
		conf.v = values.duplicate()
		conf.profile = profile.duplicate(true)
		conf.temp = true
		await process_frame
		tidy.up()
	print("%d checks, %d failed" % [n, fails])
	quit(1 if fails else 0)
