extends Node
## What the player sees of leaders, shields, tolls and allies. Run by tests/client.gd, see client_test.gd for how a world is made.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
