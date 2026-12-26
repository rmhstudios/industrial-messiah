extends SceneTree
## godot --headless --path . -s tests/carried.gd   Friends on shoulders, through the air and in streams, by the real client. Its tests are in cockpit_test.gd, but take too long to run one after the other with the rest. ~35 s alone, tests/run.sh runs it.
func _initialize() -> void:
	await process_frame; var t = load("res://tests/cockpit_test.gd").new(); root.add_child(t); await t.test_carry(); await t.test_streams(); await t.test_carry_words(); await t.test_burrow(); await t.test_carry_tablets(); await t.test_carry_dye(); await t.test_carry_fruit(); print("%d checks, %d failed" % [t.n, t.fails]); quit(1 if t.fails or t.n < 425 else 0)
