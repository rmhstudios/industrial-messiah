extends SceneTree
## The strokes of the armoury as numbers: `godot --headless --path . -s tests/arms_test.gd`. Through your own eyes a weapon at rest stands
## in the lower right and leaves the crosshair free, and from outside no blade is in the ground.
var bad := 0
func ok(yes: bool, what: String) -> void: if not yes: bad += 1; print("FAIL ", what)
func _initialize() -> void:
	for num in range(1, 6):
		for q: Array in [["rest", 0, 1.0], ["heavy", 5, 0.5], ["quick", 4, 0.15], ["guard", 6, 0.6]]:
			for eyes: bool in [false, true]:
				if eyes and q[0] != "rest": continue
				var nat := NativeFigures.new(); nat.setup(8); var f := nat.spawn(0, 1.0); nat.bear(f, num, 3); var low := 9.0
				for k in 40 + int(q[2] * 60.0):
					nat.put(f, Vector3.ZERO, 0.0, 0.0, 0 if k < 40 else q[1], 0.0, 0.0, 1, 0.0, 0.0)
					if eyes: nat.eyes(f, true, 0.0, 0.0)
					nat.update(1.0 / 60.0, Vector3.ZERO, 100.0, [], 8)
					var e := nat.edge(f); if k >= 40 and e.size() == 2: low = minf(low, minf(e[0].y, e[1].y))
				if not eyes: ok(low > -0.08, "%d %s goes into the ground: %.2f" % [num, q[0], low]); continue
				var cam := nat.neck(f) + Vector3(0, 0.125, -0.13); var tip := nat.edge(f)[1] - cam; var half := tan(deg_to_rad(35.0))
				var at := Vector2(tip.x / (-tip.z * half * 16.0 / 9.0), tip.y / (-tip.z * half))   # -1 to 1, up is positive
				ok(tip.z < -0.3 and absf(at.x) < 0.6 and at.y > -0.6 and at.y < 0.3, "%d rest: the end stands at %s" % [num, at])
				ok(at.length() > 0.03, "%d rest: the end is on the crosshair" % num)
	print("DONE arms strokes" if bad == 0 else "TESTS FAILED"); quit(int(bad > 0))
