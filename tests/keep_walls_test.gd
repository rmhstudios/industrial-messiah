extends Node
## The walls of the four keeps as their maps make them, in the world: nothing gets through, everything can be reached on foot, and the ground under them is flat.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _spot(k: KeepWalls, t: Vector2i) -> Vector2: return k._to * Keeps.spot(t.x, t.y)
## Walks by `way` as a raider does, and says where it ends.
func _walk(k: KeepWalls, from: Vector2, to: Vector2) -> Vector2:
	var p := from
	for i in 3000:
		if p.distance_to(to) < 0.3: break
		var w := k.way(p, to); if w == p: break
		var d := w - p; var at := Vector3(p.x, k.y + k.nat.height(k._from * p), p.y)
		var q := k.slide(at, Vector3(d.x, 0, d.y).limit_length(0.3)); if Vector2(q.x, q.z).distance_to(p) < 0.001: break
		p = Vector2(q.x, q.z)
	return p
func test_keep_walls() -> void:
	var ter := Terrain.of(5)
	for id: String in Keeps.IDS:
		var k := KeepWalls.make(ter, id); var gate: Vector2 = k._to * (Keeps.pairs(id, "G")[0][0] + Vector2(-5, 0))
		# with everything open every chamber, casket, keeper, captain and the angel is reached on foot from before the gate
		k.block(KeepWalls.INNER, false); k.block(KeepWalls.CELL, false)
		var lost := []
		for t in Keeps.all(id, "123456789KBcfas"):
			var to := _spot(k, t); if Keeps.at(id, t.x, t.y) in ["c", "f"]: continue
			if not is_finite(k.gone(gate, to)) or _walk(k, gate, to).distance_to(to) > 0.5: lost.append("%s %s" % [Keeps.at(id, t.x, t.y), t])
		ok(lost.is_empty(), "%s: every place is walked to, not: %s" % [id, lost])
		var back := Keeps.all(id, "K")[0]; ok(_walk(k, _spot(k, back), gate).distance_to(gate) < 0.5, "%s: and out again" % id)
		# the inner gate holds: no way to the captain, and nothing gets through
		k.block(KeepWalls.INNER, true); var boss := _spot(k, Keeps.all(id, "B")[0]); ok(not is_finite(k.gone(gate, boss)), "%s: shut, no way in" % id)
		var door: Vector2 = Keeps.pairs(id, "I")[0][0]
		for v in [8.0, 60.0]:
			for fps in [15.0, 60.0]:
				var p := k.world(Vector3(door.x - 2.0, 0, door.y)); for i in int(fps * 0.5): p = k.slide(p, k._to.basis_xform(Vector2.RIGHT).x * Vector3(v / fps, 0, 0) + Vector3(0, 0, k._to.basis_xform(Vector2.RIGHT).y * v / fps))
				ok(k.local(p).x < door.x - 0.6, "%s: held at %.0f m/s, %.0f pictures: %s" % [id, v, fps, k.local(p)])
		ok(not k.sees(k.world(Vector3(door.x - 2.0, 1.5, door.y)), k.world(Vector3(door.x + 2.0, 1.5, door.y))), "%s: nor seen through" % id)
		k.block(KeepWalls.INNER, false); ok(k.sees(k.world(Vector3(door.x - 2.0, 1.5, door.y)), k.world(Vector3(door.x + 2.0, 1.5, door.y))), "%s: open, seen through" % id)
		# the outer wall from outside, from every side and in one great step
		var far := Keeps.N * Keeps.TILE * 0.5 + 6.0; var hits := 0
		for i in 64:
			var a := i * TAU / 64.0 + 0.01; var from := k.world(Vector3(cos(a) * far * 1.5, 0, sin(a) * far * 1.5)); var to := k.slide(from, k.world(Vector3.ZERO) - from); var m := k.local(to)
			if maxf(absf(m.x), absf(m.z)) > 20.0: hits += 1
		ok(hits >= 58, "%s: %d of 64 runs at it stop at the wall, the rest go in by the gate" % [id, hits])
		# whoever is put into a wall comes out
		var wall := Keeps.all(id, "#")[40]; var q := k.slide(k.world(Vector3(Keeps.spot(wall.x, wall.y).x, 0, Keeps.spot(wall.x, wall.y).y)), Vector3.ZERO)
		ok(Vector2(q.x, q.z).distance_to(_spot(k, wall)) > 1.2 and Vector2(q.x, q.z).distance_to(_spot(k, wall)) < 8.0, "%s: let out to %s" % [id, k.local(q)])
		# wall tops are stood on, and under them is the floor
		var w := Keeps.spot(wall.x, wall.y); ok(is_equal_approx(k.floor_y(k.world(Vector3(w.x, Keeps.HIGH[id] + 0.2, w.y))), k.y + Keeps.HIGH[id]), "%s: stood on the wall" % id)
		for t in Keeps.all(id, "=s"): var s := Keeps.spot(t.x, t.y); ok(is_equal_approx(k.floor_y(k.world(Vector3(s.x, Keeps.LEDGE, s.y))), k.y + Keeps.LEDGE), "%s: ledge %s" % [id, t])
		for t in Keeps.all(id, "/"): var s := Keeps.spot(t.x, t.y); ok(is_equal_approx(k.nat.height(s), Keeps.height(id, s)), "%s: stair %s as the map has it" % [id, t])
		ok(KeepWalls.blocks(id).size() % 8 == 0 and Keeps.PROPS[id].size() < 1000, "%s blocks" % id)
