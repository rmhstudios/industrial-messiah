extends Node
## The angels as they are seen: each pose is whole, bound and free.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
const View := preload("res://scripts/client/angel_view.gd")

func test_angel_views() -> void:
	for k in Keeps.IDS:
		for free: bool in [true, false]:
			var v: Node3D = View.new(k, free); add_child(v); v.put(Vector3(3, 1, 2), 0.7, 1.0)
			ok(v.root.origin == Vector3(3, 1, 2) and v.find_children("*", "MeshInstance3D", true, false).size() > 0 and v.get_children().all(func(c): return c.transform.is_finite()), "%s %s" % [k, free])
