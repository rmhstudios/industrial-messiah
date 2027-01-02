extends SceneTree
## godot --headless --path . -s tests/rules.gd [-- test_name ...]   Unit tests of the rules: every test_* in the files of tests/rules.
## They run before the settings and the network come up, in `_init`: nothing here may need an autoload.

## These first, the longest last here, so that no process is left alone with one.
const LONG := ["test_belt_view", "test_autopilot", "test_wrecks", "test_worm_ride", "test_water"]


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var tidy := preload("res://tests/tidy.gd")
	tidy.start()
	var only := Array(OS.get_cmdline_user_args())
	var pool := ""
	if only.size() == 2 and only[0] == "pool":
		pool = only[1]
		only = []

	var suites := []
	var all := []
	for file: String in DirAccess.get_files_at("res://tests/rules"):
		if not file.ends_with(".gd"):
			continue
		var suite: Node = load("res://tests/rules/" + file).new()
		suites.append(suite)
		for method: Dictionary in suite.get_method_list():
			if method.name.begins_with("test_") and (only.is_empty() or method.name in only):
				all.append([suite, method.name])
	all.sort_custom(func(a, b): return LONG.find(a[1]) > LONG.find(b[1]))

	for test: Array in all:
		var suite: Node = test[0]
		var method: String = test[1]
		# who makes the folder has the test, see tests/run.sh
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, method]) != OK:
			continue
		var started := Time.get_ticks_msec()
		suite.call(method)
		print("DONE %s %d ms" % [method, Time.get_ticks_msec() - started])
		tidy.up()

	var n := 0
	var fails := 0
	for suite: Node in suites:
		n += suite.n
		fails += suite.fails
		suite.free()
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0])
	quit(1 if fails else 0)
