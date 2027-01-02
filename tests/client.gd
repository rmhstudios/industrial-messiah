extends SceneTree
## godot --headless --path . -s tests/client.gd [-- test_name ...]   Unit tests that need the settings and the network, which come up only after unit.gd has run: every test_* in the files below.
const FILES := ["cockpit_test", "captains_view_test", "captain_agag_view_test", "captain_nimrod_view_test", "captain_tubal_view_test", "angels_view_test", "keep_walls_test", "armoury_test", "imbue_test", "client_test", "fights_client", "raids_client", "servants_client", "diggings_client", "forts_client", "gait_test", "depths_test", "scene_test", "serpent_view_test", "plans_client", "alerts_client", "prayer_client", "damage_client", "scrolls_view_test", "callings_client", "visions_client"]
const LONG := ["test_carry_ride", "test_chariots_seen", "test_streams_one", "test_streams_three", "test_streams_two", "test_streams_four", "test_streams_six", "test_burrow", "test_windows_late"]   ## these first
## More of the same, a line for each, so that two who add one do not conflict.
const MORE := [
	"demands_client",
	"goods_test",
	"hues_test",
	"lens_test",
	"parley_client",
	"settings_test",
]
func _initialize() -> void:
	await process_frame; load("res://tests/tidy.gd").start(); var conf := root.get_node("Settings"); conf.temp = true; var v: Dictionary = conf.v.duplicate(); var who: Dictionary = conf.profile.duplicate(true); var only := Array(OS.get_cmdline_user_args()); var pool := ""; if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	load("res://scripts/client/terrain_view.gd").kept = {}   # nearly all of them stand on the same planet
	var n := 0; var fails := 0; var all := []
	for f: String in FILES + MORE: for m in load("res://tests/%s.gd" % f).get_script_method_list(): if m.name.begins_with("test_") and (only.is_empty() or m.name in only): all.append([f, m.name])
	all.sort_custom(func(a, b): return LONG.has(a[1]) and not LONG.has(b[1]))
	for m: Array in all:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m[1]]) != OK: continue   # another process has it, see tests/run.sh
		var t: Node = load("res://tests/%s.gd" % m[0]).new(); root.add_child(t); var t0 := Time.get_ticks_msec(); await t.call(m[1]); print("DONE %s %d ms" % [m[1], Time.get_ticks_msec() - t0])
		for k: int in range(KEY_SPACE, KEY_ASCIITILDE) + range(KEY_ESCAPE, KEY_F12 + 1): if Input.is_physical_key_pressed(k) or Input.is_key_pressed(k):   # or all that come after play with it held
			fails += 1; print("  FAIL %s leaves %s pressed" % [m[1], OS.get_keycode_string(k)]); var up := InputEventKey.new(); up.keycode = k as Key; up.physical_keycode = k as Key; Input.parse_input_event(up); Input.flush_buffered_events()
		n += t.n; fails += t.fails; if t.n == 0: fails += 1; print("  FAIL %s checked nothing" % m[1])
		t.free(); root.get_node("Net").stop(false); conf.v = v.duplicate(); conf.profile = who.duplicate(true); conf.temp = true; await process_frame; load("res://tests/tidy.gd").up()   # each starts as in a new game
	print("%d checks, %d failed" % [n, fails]); quit(1 if fails else 0)
