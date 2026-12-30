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
## The ground under a standing keep is flat, for heights, rays and rock alike, the same on every machine, and only there.
func test_keep_ground() -> void:
	var a := Terrain.clean(5); var b := Terrain.new(5); var was := Terrain.new(5); var half := Keeps.N * Keeps.TILE * 0.5
	for id: String in Keeps.IDS:
		var m := Keeps.middle(a, id); var y := Keeps.floor_y(a, id); var told := []; a.relevelled.connect(func(r): told.append(r), CONNECT_ONE_SHOT); a.level_keep(id); b.level_keep(id); a.level_keep(id)
		var worst := 0.0; var rock := 0; var same := true
		for i in range(-36, 37, 3): for j in range(-36, 37, 3): var q := m + Vector2(i, j) * half / 36.0; worst = maxf(worst, absf(a.height(q.x, q.y) - y)); rock += int(not a.is_rock(q.x, q.y))
		for i in range(-60, 61, 5): for j in range(-60, 61, 5): var q := m + Vector2(i, j); same = same and a.height(q.x, q.y) == b.height(q.x, q.y)
		ok(worst < 0.001 and rock == 0, "%s: flat to %.4f m, %d spots are no rock" % [id, worst, rock]); ok(same, "%s: the same on both" % id); ok(told.size() == 1 and told[0].has_point(m) and KeepWalls.at(a, m).id == id and KeepWalls.at(a, m + Vector2(half + 20.0, 0)) == null, "%s: told once, and its walls stand" % id)
		for r in [half + Terrain.BLEND + 3.0, half + 80.0]: var q: Vector2 = m + Vector2(r, 0); ok(a.height(q.x, q.y) == was.height(q.x, q.y), "%s: further off nothing has changed" % id)
		var step := 0.0; for i in 200: var p := m + Vector2(half - 2.0 + i * 0.09, 3.0); step = maxf(step, absf(a.height(p.x + 0.09, p.y) - a.height(p.x, p.y))); ok(step < 0.5, "%s: blended out, the steepest step is %.2f m" % [id, step])
		var hit: Vector3 = a.nat.raycast(Vector3(m.x + 3, y + 20, m.y + 5), Vector3.DOWN, 60.0); ok(absf(hit.y - y) < 0.05, "%s: a ray meets the floor" % id)
		KeepWalls.fall(a, id); a.level_keep(id); ok(KeepWalls.of(a, id) == null and a.standing.is_empty(), "%s: fallen stays fallen" % id); KeepWalls.raise(a, id); ok(KeepWalls.of(a, id) != null and a.standing.size() == 1, "and rises again"); KeepWalls.fall(a, id)
	var t := Terrain.clean(5); var tv := TerrainView.new(); add_child(tv); tv.setup(t, SpiceField.new(t, Data.RESERVE, [])); var m := Keeps.middle(t, "agag"); t.level_keep("agag")
	var y := Keeps.floor_y(t, "agag"); var i := int((m.x + 8.0 + 1024.0) / 128.0); var j := int((m.y + 8.0 + 1024.0) / 128.0); var off := 0.0; var seen := 0
	for l in TerrainView.LEVELS:
		for v: Vector3 in tv.chunks[j * TerrainView.SIDE + i][1][l].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var q := Vector2(v.x, v.z) + Vector2(i, j) * 128.0 - Vector2.ONE * 1024.0; var d := (q - m).abs()
			if v.x > 0.0 and v.x < 128.0 and v.z > 0.0 and v.z < 128.0 and maxf(d.x, d.y) < half and absf(v.y - y) < 5.0: off = maxf(off, absf(v.y - y)); seen += 1
	ok(seen > 0 and off < 0.001, "the view builds it again: %d points, off by %.3f" % [seen, off]); tv.free()
	var c := Terrain.clean(5); ok(c != a and c.levelled.is_empty() and Terrain.of(5) == c, "a new world gets the planet as it was"); c.level_keep("og"); Terrain.drop_levelled(); ok(Terrain.of(5) != c, "and so does the next game")
## The hooks of bodies, eyes, blows and fliers, and where there is no keep they change nothing.
func test_keep_hooks() -> void:
	var t := Terrain.clean(5); var far := Vector3(100, t.height(100, 100), 100); var r := [far + Vector3(1, 0, 0), Vector3.ONE]
	ok(KeepWalls.body(t, far, r) == r and KeepWalls.floor_at(t, far, 0.5, far.y) == far.y and KeepWalls.head_at(t, far, INF) == INF and KeepWalls.clear(t, far, Vector2(101, 100)) and KeepWalls.landing(t, Vector2(3, 4)) == Vector2(3, 4), "no keep, nothing")
	t.level_keep("og"); var k := KeepWalls.of(t, "og"); var half := Keeps.N * Keeps.TILE * 0.5
	var west := k.world(Vector3(-35.0, 1.0, -7.0)); var in_ := k.world(Vector3(-31.0, 1.0, -7.0))   # the outer wall, on this row from -32 to -30
	var b := KeepWalls.body(t, west, [west + (in_ - west) * 4.0, Vector3.ONE]); ok(k.local(b[0]).x < -32.2 and (b[1].x == 0.0 or b[1].z == 0.0), "a body is stopped: %s %s" % [k.local(b[0]), b[1]])
	ok(not KeepWalls.clear(t, west, Vector2(k.world(Vector3(-27.0, 0, -7.0)).x, k.world(Vector3(-27.0, 0, -7.0)).z)), "no blow through it")
	ok(k.local(KeepWalls.eye(t, west + Vector3.UP, k.world(Vector3(-27.0, 2.0, -7.0)))).x < -32.0, "nor the camera")
	for h in [3.0, 13.0]:
		var was := k.world(Vector3(-half - 3.0, h, 5.0)); var to := k.world(Vector3(-half + 3.0, h, 7.0)); var q := k.local(KeepWalls.flier(t, to, (to - was) / 0.1, 0.1)); ok(is_equal_approx(snappedf(q.x, 0.01), -half - 1.0) and absf(q.z - 7.0) < 0.01, "turned aside at %.0f m: %s" % [h, q])
	var high := k.world(Vector3(0, 20.0, 0)); ok(KeepWalls.flier(t, high, Vector3(30, 0, 0), 0.05) == high, "high above it is free")
	var dive := k.world(Vector3(0, 9.0, 0)); var held := KeepWalls.flier(t, dive, Vector3(0, -100, 0), 0.06); ok(is_equal_approx(held.y, k.y + KeepWalls.CEILING) and Vector2(held.x, held.z).distance_to(k.mid) < 1.0, "and nobody lands")
	var at_ := KeepWalls.landing(t, k.mid); ok(k.local(Vector3(at_.x, k.y, at_.y)).distance_to(Vector3(-36, 0, 0)) < 0.1, "down before the gate: %s" % at_)
	var s := Sim.new(5); ok(s.terrain.levelled.is_empty() and s.terrain != t, "a new world starts with rough rock"); s.forget()
