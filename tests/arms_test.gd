extends SceneTree
## The strokes of the armoury as numbers: `godot --headless --path . -s tests/arms_test.gd`. Through your own eyes a weapon at rest stands
## in the lower right and leaves the crosshair free, and from outside no blade is in the ground.
var bad := 0
func ok(yes: bool, what: String) -> void: if not yes: bad += 1; print("FAIL ", what)
func _initialize() -> void:
	for num in range(1, 6):
		for q: Array in [["rest", 0, 1.0], ["heavy", 5, 0.5], ["quick", 4, 0.15], ["guard", 6, 0.6], ["slide", 27, 0.6]]:
			for eyes: bool in [false, true]:
				if eyes and q[0] != "rest": continue
				var nat := NativeFigures.new(); nat.setup(8); var f := nat.spawn(0, 1.0); nat.bear(f, num, 3); var low := 9.0
				for k in 40 + int(q[2] * 60.0):
					nat.put(f, Vector3.ZERO, 0.0, 0.0, 0 if k < 40 else q[1], 9.0 if q[1] == 27 else 0.0, 0.0, 1, 0.0, 0.0)
					if eyes: nat.eyes(f, true, 0.0, 0.0)
					nat.update(1.0 / 60.0, Vector3.ZERO, 100.0, [], 8)
					var e := nat.edge(f); if k >= 40 and e.size() == 2: low = minf(low, minf(e[0].y, e[1].y))
				if not eyes: ok(low > -0.08, "%d %s goes into the ground: %.2f" % [num, q[0], low]); continue
				var cam := nat.neck(f) + Vector3(0, 0.125, -0.13); var tip := nat.edge(f)[1] - cam; var half := tan(deg_to_rad(35.0))
				var at := Vector2(tip.x / (-tip.z * half * 16.0 / 9.0), tip.y / (-tip.z * half))   # -1 to 1, up is positive
				ok(tip.z < -0.3 and absf(at.x) < 0.6 and at.y > -0.6 and at.y < 0.3, "%d rest: the end stands at %s" % [num, at])
				ok(at.length() > 0.03, "%d rest: the end is on the crosshair" % num)
	_only()
	_rest_again()
	_dash()
	print("DONE arms strokes" if bad == 0 else "TESTS FAILED"); quit(int(bad > 0))
## Through your own eyes a single quick blow of the sword comes to rest where it began: nothing is left for the blend to carry back when it is done.
func _rest_again() -> void:
	for stage in 3:
		var nat := NativeFigures.new(); nat.setup(8); var f := nat.spawn(0, 1.0); nat.bear(f, 1, 3); var done: float = NativeTempo.beats(1, stage, 3)[2]; var rest := Vector3.ZERO
		for k in 100 + int(done * 120.0):
			if k == 100: rest = nat.edge(f)[1]; nat.lead(f, stage)
			nat.put(f, Vector3.ZERO, 0.0, 0.0, 4 if k >= 100 else 0, 0.0, 0.0, 1, 0.0, 0.0); nat.eyes(f, true, 0.0, 0.0); nat.update(1.0 / 120.0, Vector3.ZERO, 100.0, [], 8)
		var off := rest.distance_to(nat.edge(f)[1]); ok(off < 0.12, "sword quick %d ends %.2f m from rest" % [stage + 1, off])
## `only` with the pose: what only a weapon can takes the body over, and 0 gives it back.
func _only() -> void:
	for num in range(1, 6):
		var nat := NativeFigures.new(); nat.setup(8); var f := nat.spawn(0, 1.0); nat.bear(f, num, 3); var at := []
		for kind in [0, 1, 0]:
			for k in (10 if kind else 60): nat.only(f, kind); nat.put(f, Vector3.ZERO, 0.0, 0.0, 0, 0.0, 0.0, 1, 0.0, 0.0); nat.update(1.0 / 60.0, Vector3.ZERO, 100.0, [], 8)
			at.append(nat.edge(f)[1])
		ok(at[0].distance_to(at[1]) > 0.15, "%d only: the weapon does not move, %s" % [num, at[1]])
		ok(at[0].distance_to(at[2]) < 0.1, "%d only: it does not come back to rest, %s" % [num, at[2]])
## The weapon has you for a part of a heavy blow: the dash asked for then waits, and comes when the blow lets go.
func _dash() -> void:
	var P: GDScript = load("res://scripts/client/player.gd")
	for num in range(1, 6):
		var p = P.new(); p.blade.beat = NativeTempo.beats(num, 3, 1); p.act = 5
		var bound: float = p.blade.beat[3]; var free: float = p.blade.beat[4]
		ok(bound < free, "%d heavy never has you: %.2f to %.2f" % [num, bound, free])
		for q: Array in [[bound - 0.02, false], [(bound + free) * 0.5, true], [free + 0.02, false]]:
			p.act_t = q[0]; ok(p.blade.holds_you() == q[1], "%d heavy at %.2f: held %s" % [num, q[0], not q[1]])
		p.act = 0; p.act_t = (bound + free) * 0.5; ok(not p.blade.holds_you(), "%d: held by a blow that is over" % num)
		p.free()
