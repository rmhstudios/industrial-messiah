extends Node
## What every test file starts from, see rules_spec.gd and view_spec.gd.

var fails := 0
var n := 0


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		fails += 1
		print("  FAIL ", what)
