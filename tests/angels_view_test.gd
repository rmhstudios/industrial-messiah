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
## In a world: freed it stands beside you with its light, the sword stands in the way once, fire does no harm, and the stone falls.
func test_angel_in_world() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9
	var h := s.welcome(1); h.you = 1; h.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false)
	var f: Feature = w.feature("angels"); ok(f != null, "the feature is there")
	var me: String = w.stat(1)[1]; var p: Vector3 = w.player.pos
	f.state({h = ["agag", "nimrod", "og"], c = "nimrod", w = me, t = 0}); for i in 30: f.step(1.0 / 60.0)
	ok(f.loose.nimrod.visible and f._light.visible and f.at.distance_to(p) < 5.0 and not f.fireproof() and not f.spares(), "beside you: %s" % f.at)
	f.on("angel", ["stone", p + Vector3(6, 0, 0), 0]); for i in 150: f.step(1.0 / 60.0)
	ok(f._stone < 0.0 and not f._rock.visible, "the stone fell and is gone")
	f.state({h = ["agag"], c = "agag", w = me}); var hp: float = w.my_stat()[2]; w._struck([1000.0, Vector2(p.x, p.z - 1.0), true, 0, 0.0, 0.0])
	ok(w.my_stat()[2] == hp and f.ready_in > 100.0, "the blow that would fell you does not")
	f.state({h = ["agag"], c = "agag", w = me}); ok(f.ready_in > 100.0, "an old word of the host does not undo that")
	f.state({h = ["tubal"], c = "tubal", w = me}); w._struck([7.0, Vector2(p.x, p.z), true, 0, 0.0, 0.0, "tubal", "fire"]); ok(w.my_stat()[2] == hp and f.fireproof(), "fire does no harm")
	Net.set_process(true); Net.stop(false); w.free()
