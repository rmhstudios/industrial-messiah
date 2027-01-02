extends "res://tests/cockpit_test.gd"
## What the player sees and meets of the houses' fortresses. Run by tests/client.gd, see client_test.gd for how a world is made.

const STEP := 1.0 / 30.0
## [from, to, leaving out]: degrees from the gate where there is a way in by design, and how far from the middle counts as inside.
const WAYS := {1: [[-13.0, 13.0], [95.0, 153.0]], 2: [[-13.0, 13.0], [158.0, 180.0], [-180.0, -158.0]], 3: [[-13.0, 13.0], [95.0, 135.0], [-137.0, -100.0]]}

## A world with the strongholds standing and nobody moving in them.
func _held() -> Dictionary:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; s.parts.dev.still = true; s.raid_t = 0.0; var part: Strongholds = s.parts.strongholds; part._look(); for count: int in Data.HELD.fields: w.feature("forts")._build(count)
	r.go.call(0.3); r.part = part; r.f = w.feature("forts"); return r
## Where a point of a fortress's own frame is in the world, on the ground there.
func _at(w: World, field: int, q: Vector2) -> Vector3:
	var c: Vector2 = w.terrain.outposts[field]; var way := Data.erg_center(field) - c; return w.terrain.at(c + q.rotated(-atan2(-way.x, -way.y)))
func _in(w: World, field: int, p: Vector3) -> Vector2:
	var c: Vector2 = w.terrain.outposts[field]; var way := Data.erg_center(field) - c; return (Vector2(p.x, p.z) - c).rotated(atan2(-way.x, -way.y))
func _put(p: Player, at: Vector3) -> void: p.hop(at); p.pos = at; p.vel = Vector3.ZERO; p.grounded = true; p.feet.loose = 0; p.gait.still(); p._over = []
func _face(p: Player, to: Vector3) -> void: p.yaw = atan2(-(to.x - p.pos.x), -(to.z - p.pos.z)); p.body_yaw = p.yaw
func _inside(house: int, q: Vector2) -> bool:
	return maxf(absf(q.x), absf(q.y)) < 25.0 and minf(absf(q.x), absf(q.y)) < 15.0 or maxf(absf(q.x), absf(q.y)) < 18.0 if house == 2 else q.length() < (27.0 if house == 1 else 25.5)

## Running, hopping and dashing at the walls from sixteen sides gets nobody in.
func _walls(field: int) -> void:
	var r := await _held(); var w: World = r.w; var p: Player = r.p; var house := field; var f: Feature = r.f
	ok(f.forts[field].up and f.forts[field].blocks.size() > 8, "it stands: %d squares of it" % f.forts[field].blocks.size())
	r.key.call(KEY_W, true); r.key.call(KEY_SHIFT, true); var tried := 0; var got := []; var far := []
	for k in 16:
		var deg := wrapf(k * 22.5 + 11.0, -180.0, 180.0)
		if WAYS[house].any(func(a): return deg > a[0] and deg < a[1]): continue
		tried += 1; _put(p, _at(w, field, Forts.at(deg, 38.0))); var to := _at(w, field, Vector2.ZERO)
		var least := 99.0
		for i in 60:
			_face(p, to); if i % 13 == 5: p._jump()
			if i % 37 == 20: p._dash()
			p._features(); p._physics(STEP); least = minf(least, _in(w, field, p.pos).length())
			if _inside(house, _in(w, field, p.pos)) and p.feet.loose == 0: got.append([snappedf(deg, 1.0), _in(w, field, p.pos), p.pos.y - to.y]); break
		far.append(roundi(least))
	r.key.call(KEY_W, false); r.key.call(KEY_SHIFT, false); ok(far.size() == tried and far.max() < 36, "house %d: they came up to the walls: %s" % [house, far]); ok(tried >= 10 and got.is_empty(), "house %d: nobody gets in from %d sides: %s" % [house, tried, got]); _leave(r); w.free()
func test_fort_walls_gihon() -> void: await _walls(1)
func test_fort_walls_pison() -> void: await _walls(2)
func test_fort_walls_euphrates() -> void: await _walls(3)

## A way through the gate to the banner, on foot.
func _way(_p: Player, w: World, field: int, from: Vector2, to: Vector2) -> Array:
	const C := 0.5; var key := func(q: Vector2) -> Vector2i: return Vector2i((q / C).round())
	var start: Vector2i = key.call(from); var goal: Vector2i = key.call(to); var back := {start: start}; var todo: Array[Vector2i] = [start]; var i := 0
	while i < todo.size() and not back.has(goal):
		var c := todo[i]; i += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var count := c + d; var q := Vector2(count) * C
			if back.has(count) or absf(q.x) > 36.0 or absf(q.y) > 44.0: continue
			var at := _at(w, field, q); if w.solid.ground(at, 0.55).y > 0.0: continue
			back[count] = c; todo.append(count)
	if not back.has(goal): return []
	var path := [goal]; while path[-1] != start: path.append(back[path[-1]])
	path.reverse(); return path.map(func(c): return Vector2(c) * C)
func test_fort_gate() -> void:
	var r := await _held(); var w: World = r.w; var p: Player = r.p
	for field: int in [1, 2, 3]:
		var path := _way(p, w, field, Vector2(0, -40), Vector2(0, 3 if field == 1 else -3)); ok(path.size() > 20, "house %d has a way in from the front" % field); if path.is_empty(): continue
		var gate := 3.6 if field == 2 else 1.5; ok(path.any(func(q): return absf(q.x) < gate + 3.0 and q.y < -26.0 and q.y > -31.0), "through the gate")
		_put(p, _at(w, field, path[0])); r.key.call(KEY_W, true); var k := 1
		for i in 1500:
			var q := _in(w, field, p.pos); while k < path.size() - 1 and q.distance_to(path[k]) < 0.8: k += 1
			if q.distance_to(path[-1]) < 1.0: break
			_face(p, _at(w, field, path[mini(k + 1, path.size() - 1)])); p._features(); p._physics(STEP)
		r.key.call(KEY_W, false); ok(_in(w, field, p.pos).distance_to(path[-1]) < 1.5, "house %d: walks to the banner, ends at %s" % [field, _in(w, field, p.pos)])
	_leave(r); w.free()

## Cut, it comes down with nothing solid left, and whoever stands where a wall comes back walks out.
func test_fort_falls() -> void:
	var r := await _held(); var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var part: Strongholds = r.part
	var h: Strongholds.Camp = part.list.filter(func(x): return x.q.kind == Strongholds.HOLD and x.q.field == 1)[0]; var one: Dictionary = f.forts[1]
	var wall := _at(w, 1, Forts.at(60.0, 29.0)); ok(f.bars(Vector2(wall.x, wall.z)) and w.solid.ground(wall, 0.55).y > 0.0, "a wall is in the way of whatever drives"); var gate := _at(w, 1, Vector2(0, -30)); ok(not f.bars(Vector2(gate.x, gate.z)), "and the gate is not")
	_put(p, _at(w, 1, Vector2(0, -26))); r.go.call(0.2)
	part._sleep(h); h.broken = true; h.ever = true; part._fence(h); r.go.call(0.6)
	ok(not one.up and one.t < f.FALL and one.fall.all(func(m): return m.visible) and one.near.all(func(count): return not count.visible), "seen coming down")
	var left := 0
	for i in range(-33, 34, 1): for j in range(-33, 34, 1): if w.solid.ground(_at(w, 1, Vector2(i, j)), 9.0).x > -1e9: left += 1
	ok(left == 0, "nothing solid is left, at once: %d" % left); r.go.call(4.0); ok(one.fall.all(func(m): return not m.visible) and not f.bars(Vector2(wall.x, wall.z)), "gone")
	_put(p, wall); h.broken = false; part._fence(h); r.go.call(0.3); ok(one.up and one.near.all(func(count): return count.visible) and w.solid.ground(wall, 0.55).y > 0.0, "it stands again")
	var from := p.pos; r.key.call(KEY_W, true); for i in 90: p._features(); p._physics(STEP)
	r.key.call(KEY_W, false); ok(Vector2(p.pos.x - from.x, p.pos.z - from.z).length() > 3.0 and w.solid.ground(p.pos, 0.55).y == 0.0 and p.feet.loose == 0, "whoever was inside a wall walks out: %s" % [_in(w, 1, p.pos)]); _leave(r); w.free()

## Far off the plain shapes, near the whole ones, lamps at night, and nothing of a fortress that is down.
func test_fort_drawn() -> void:
	var r := await _held(); var w: World = r.w; var p: Player = r.p; var f: Feature = r.f; var one: Dictionary = f.forts[2]
	ok(one.near.size() > 3 and one.near.size() < 20 and one.near.all(func(count): return is_equal_approx(count.visibility_range_end, Levels.plain(f.NEAR))) and one.far.all(func(count): return is_equal_approx(count.visibility_range_begin, Levels.plain(f.NEAR))), "a mesh a material, no gap: %d" % one.near.size())
	ok(one.near.all(func(count): return count.custom_aabb == one.near[0].custom_aabb and count.position == one.at), "all as far as the middle")
	p.pos = w.terrain.at(w.terrain.outposts[2] + Vector2(0, -40)); p.hop(p.pos); w.sky.clock = 0.93; w.st.clock = 0.93; r.s.clock = 0.93; r.go.call(1.0)
	ok(f._lights.filter(func(l): return l.visible).size() == f.LAMPS, "lamps at night"); ok(one.lamps.size() == 7, "at every lamp: %d" % one.lamps.size()); _leave(r); w.free()
