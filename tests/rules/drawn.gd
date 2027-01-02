extends "res://tests/rules_spec.gd"
## What the graphics card is given: streams, grass, water and trunks.

## Goods on conveyors glide: none jumps, stops on a free line or goes much faster than its belt, round corners, at any frame rate, though the server tells only five times a second.
## Water answers whoever stands or strikes in it, carries that downstream, comes to rest, and never blows up.
## Land withers a piece at a time as it would at once, and only the fields on it are planted again.
func test_wither() -> void:
	var game := Sim.new(5); var two := []; for i in 2: var g := NativeGarden.new(); g.setup(game.terrain.nat, 5, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.planted(Vector3i(0, 40, 40)); g.planted(Vector3i(0, -40, 40)); two.append(g)
	var land := NativeLand.new(); ok(not two[0].follow(land) and two[0].life_at(Vector2(324, 324)) == 1.0, "a garden is full of life until the host has said what is left"); land.setup(game.terrain.nat, 5); var burn := func(heat: PackedFloat32Array) -> void: land.settle(game.spice.nat, game.fac.nat, 0.4, heat)
	burn.call(PackedFloat32Array([324.0, 324.0, 40.0, 0.8])); var heard := [false, false]
	for turn in 12:
		heard[0] = two[0].follow(land, 0.05) or heard[0]; for i in 8: heard[1] = two[1].follow(land, 0.05, i, 8) or heard[1]
	var off := 0.0; for i in 400: var q := Vector2.from_angle(i * 2.4) * i * 2.2; off = maxf(off, absf(two[0].life_at(q) - two[1].life_at(q)))
	ok(off == 0.0 and heard[0] and heard[1], "in eight pieces the same land is left, off by %.4f" % off); ok(two[1].life_at(Vector2(324, 324)) < 0.6, "smoke takes its life, %.2f left" % two[1].life_at(Vector2(324, 324)))
	two[1].follow(land, 0.0); ok(two[1].stale(PackedFloat32Array([8.0])).is_empty(), "nothing is planted again where nothing changes"); two[1].follow(land, 0.5); var L: Array = two[1].stale(PackedFloat32Array([8.0])); ok(Vector3i(0, 40, 40) in L, "the field under the smoke is, %s" % [L])
	two[1].follow(land); off = 0.0; for i in 400: var q := Vector2.from_angle(i * 2.4) * i * 2.2; off = maxf(off, absf(land.at(q) - two[1].life_at(q)))
	ok(off < 0.001, "in the end it is the land, off by %.4f" % off)
## The map by which the graphics card plants grass.
func test_grass_map() -> void:
	var game := Sim.new(5); var g := NativeGarden.new(); g.setup(game.terrain.nat, 5, PackedFloat32Array([100.0, 100.0, 12.0]), PackedFloat32Array(), 0.075); g.build(PackedInt32Array([-3, -3, 2])); var paths := NativeTraffic.new(); g.room(paths, 0, 1); var a := g.room_bytes()
	var at := func(b: PackedByteArray, x: float, z: float) -> int: return b[floori(z / 2.0 + 512.0) * 1024 + floori(x / 2.0 + 512.0)]
	ok(a.size() == 1024 * 1024 and at.call(a, 20.0, 20.0) == 255 and at.call(a, -5.0, -5.0) == 0 and at.call(a, -1.0, -5.0) > 0 and at.call(a, 100.0, 95.0) == 0, "grass on open land, none under a building or in a place kept clear")
	var bare := 0; for x in range(-899, 900, 60): for z in range(-899, 900, 60): if game.terrain.is_rock(x, z) and at.call(a, x, z) > 0 and game.terrain.nat.normal(x, z).y < 0.9: bare += 1
	ok(bare == 0, "none on steep rock, %d" % bare); g.rebuild(PackedInt32Array([-3, -3, 2, 0, 5, 5, 1, 1])); a = g.room_bytes(); ok(at.call(a, -5.0, -5.0) == 255 and at.call(a, 11.0, 11.0) == 0, "it follows what is built and taken away at once")
	for i in 60: paths.scuff(21.0, 21.0, 3.0, 0.2)
	for i in 64: g.room(paths, i, 64)
	ok(at.call(g.room_bytes(), 21.0, 21.0) < 60, "and thins out where many walk, %d" % at.call(g.room_bytes(), 21.0, 21.0))
func test_ground_detail() -> void:
	var count := NativeChunks.new(); var from := PackedFloat32Array([180.0, 520.0, 1240.0]); for i in 255: from.append_array([90.0, 260.0, 620.0])
	count.setup(from, 16); var at := Vector3(-960, 0, -960); var shape := {}
	var take := func(cam: Vector3) -> int:
		var a: PackedInt32Array = count.look(cam, 1.0, 900.0); for i in range(0, a.size(), 3): shape[a[i]] = [a[i + 1], a[i + 2]]
		@warning_ignore("integer_division")
		return a.size() / 3
	ok(take.call(at) == 256 and shape[0] == [0, 1] and shape[255] == [3, 0], "all of them are chosen at first: near ones whole, far ones plain and out of sight"); ok(take.call(at) == 0, "standing still changes nothing")
	take.call(at + Vector3(300, 0, 0)); ok(shape[0][0] == 1 and shape[16 * 2 + 5][0] == 2, "further away they get plainer"); take.call(at + Vector3(220, 0, 0)); ok(shape[0][0] == 0 and shape[4 * 16][0] == 2, "a cliff keeps its outline longer than flat land, %s %s" % [shape[0], shape[64]])
	@warning_ignore("integer_division")
	var r := Terrain.of(7).nat.relief(PackedInt32Array(range(256).reduce(func(l: Array, i: int) -> Array: l.append_array([i % 16 * 64, i / 16 * 64]); return l, [])), 64); var least := [1e9, 1e9, 1e9]; var most := 0.0
	for i in r.size(): least[i % 3] = minf(least[i % 3], r[i]); if i % 3 == 0: most = maxf(most, r[i])
	ok(r.size() == 768 and least == [90.0, 260.0, 620.0] and most > 400.0 and most < 3000.0, "nothing is plain too near, and cliffs are whole for long: %s, %.0f m" % [least, most])
func test_water() -> void:
	var land := Terrain.of(7); var g := NativeGarden.new(); g.setup(land.nat, 7, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.flow_bytes(); var v := NativeBeltView.new(); v.setup(PackedInt32Array([0]), PackedColorArray([Color.WHITE]), 1)
	var o := Vector3(401, 60, 401); for i in range(-9, 10): v.place(i + 20, PackedFloat32Array([o.x + i * 2.0, o.y, o.z, -1, 0, 0, 1, 0, 0, 2.0, 0.0]))
	var count := NativeWater.new(); var go := func(sec: float, spot: Vector3, bodies: Callable, hz := 60.0) -> void: for k in int(sec * hz): count.step(1.0 / hz, spot, bodies.call(k / hz), land.nat, g, v, false); count.picture()
	var none := func(_t): return PackedFloat32Array()
	var top := o.y - 0.0575
	go.call(0.1, o, none); ok(count.busy() == 0, "calm water is worked on"); ok(count.deep(o).x > 0.1 and count.deep(o + Vector3(0, 0, 0.9)).x == 0.0, "the banks are not where they should be")
	go.call(3.0, o, func(_t): return PackedFloat32Array([1, o.x, top - 0.05, o.z, 0.12])); var up := count.look(o - Vector3(0.06, 0, 0)); if count.look(o - Vector3(0.18, 0, 0)).x > up.x: up = count.look(o - Vector3(0.18, 0, 0))
	var down := count.look(o + Vector3(0.5, 0, 0))
	ok(up.x > 0.01, "water does not heap up before a leg: %.3f m" % up.x); ok(down.y < -0.4, "no lee behind a leg: %.2f m/s" % down.y); ok(count.look(o + Vector3(3, 0, 0)).length() > 0.02 and count.look(o - Vector3(6, 0, 0)).length() < 0.02, "a wake runs downstream, not up")
	go.call(9.0, o, none); ok(count.busy() == 0, "the stream does not come to rest: %d blocks" % count.busy())
	# in a river: rings run out all round, and any frame rate or madness is survived
	var at := Vector3.INF; for i in 40000:
		var q := Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0; var room := true; for m in 6: var e := q + Vector2.from_angle(m) * 4.0; if absf(g.level - 0.7 - land.height(e.x, e.y)) > 0.35: room = false; break
		if room: at = Vector3(q.x, g.level, q.y); break
	ok(at != Vector3.INF, "no river to wade in"); if at == Vector3.INF: return
	var far := [0.0]; var hold := func(t): return PackedFloat32Array([2, at.x, at.y + 0.5 - minf(t * 2.0, 0.7), at.z, 0.3])
	count.step(0.0, at, PackedFloat32Array(), land.nat, g, v, true)
	for hz in [24.0, 60.0, 144.0]: go.call(1.4, at, hold, hz); var c := count.look(at + Vector3(1.4, 0, 0.6)); far.append(absf(c.x)); ok(absf(c.x) + absf(c.y) > 0.002, "no ring 1.5 m from a body at %d pictures a second" % hz); go.call(6.0, at, none)
	seed(5); var worst := 0.0; var t0 := Time.get_ticks_usec(); var many := func(t): var a := PackedFloat32Array(); for i in 60: a.append_array([i, at.x + sin(t * (3 + i % 7) + i) * 9.0, at.y + sin(t * 9.0 + i) * 0.4, at.z + cos(t * (2 + i % 5) + i * 2) * 9.0, 0.1]); return a
	go.call(4.0, at, many); var ms := (Time.get_ticks_usec() - t0) / 240000.0
	for i in 2000: var c := count.look(at + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))); worst = maxf(worst, maxf(absf(c.x), maxf(absf(c.y), absf(c.z)) * 0.05)); if not c.is_finite(): worst = 99.0
	ok(worst < 0.5, "wild water: %.2f" % worst); go.call(14.0, at, none); ok(count.busy() < 6, "the river does not come to rest: %d blocks" % count.busy()); print("  water with 60 limbs in it %.2f ms a frame" % ms)
func test_trunks() -> void:
	var land := Terrain.of(7); var g := NativeGarden.new(); g.setup(land.nat, 7, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.flow_bytes()
	g.stand(PackedVector3Array([Vector3(10, 0, 0.4), Vector3(30, 5, 0.3)])); var p := Vector2(8, 0.05)
	for i in 140: p = g.round(p + Vector2(0.06, 0), 0.3); ok(p.distance_to(Vector2(10, 0)) > 0.699, "somebody stands in a trunk"); if p.x > 11.5: break
	ok(p.x > 11.5, "nobody gets past a tree by walking on"); ok(g.round(Vector2(10, 0), 0.3).distance_to(Vector2(10, 0)) > 0.69, "stuck inside a trunk")
	var wet := 0; for i in 60: var at := Vector2(i * 30 - 900, (i * 37) % 400 - 200); var s := g.shore(at, 44.0); if s.z < 9000.0: wet += 1; ok(land.height(s.x, s.y) < g.level and s.z < 70.0, "the brook is heard where no water is")
	ok(wet > 0, "no water within hearing anywhere")
func test_belt_view() -> void:
	for q in [["belt1", 60], ["belt2", 20], ["belt3", 60]]:
		var s := sim(); s.raid_t = 1e9; for k in s.storage: s.storage[k] = 500000
		var o := Vector2i(300, 300); var p := s.fac.add("port", o, 0); p.filter = "plate"; var L := []; var D := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
		for i in range(1, 9): L.append([o + Vector2i(i, 0), 0])
		for i in 8: L.append([o + Vector2i(9, i), 1])
		for i in 8: L.append([o + Vector2i(9 - i, 8), 2])
		s.fac.add("seller", o + Vector2i(-2, 7), 0); var v := NativeBeltView.new(); var shapes := PackedInt32Array([0]); var tints := PackedColorArray([Color.WHITE]); for k in Data.ITEMS: shapes.append(0); tints.append(Color.WHITE)
		v.setup(shapes, tints, 1); var speed: float = Data.BUILDINGS[q[0]].speed; var was_dir := 0
		for e in L: var b := s.fac.add(q[0], e[0], e[1]); var c := b.center(); var a: Vector3 = -D[was_dir]; var d: Vector3 = D[e[1]]; was_dir = e[1]; v.place(b.id, PackedFloat32Array([c.x, 1.0, c.y, a.x, 0.0, a.z, d.x, 0.0, d.z, speed * 10.0, 0.0]))
		v.order(s.fac.nat.belt_ids()); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.instance_count = 256; var rids: Array[RID] = [mm.get_rid()]
		var dt: float = 1.0 / q[1]; var acc := 0.0; var told := 0.0; var was := {}; var seen := 0; var fast := 0.0; var slow := 0
		for f in 16 * int(q[1]):
			acc += dt; told += dt; while acc >= Data.TICK - 1e-6: acc -= Data.TICK; s.tick()
			if told >= 0.2 - 1e-6: told -= 0.2; v.snapshot(s.views.belt_snapshot())
			v.draw(dt, Vector3(610, 1, 610), 500.0, rids, 256); var at := v.things(); var now := {}
			for i in range(0, at.size(), 4): now[at[i]] = Vector3(at[i + 1], 0, at[i + 3])
			if f > 8 * int(q[1]): for k in now: if was.has(k): seen += 1; var g: float = now[k].distance_to(was[k]) / dt / (speed * 20.0); fast = maxf(fast, g); slow += int(g < 0.2)
			was = now
		ok(seen > 500 and fast < 1.7, "%s at %d fps: never faster than %.2f times its belt (%d seen)" % [q[0], q[1], fast, seen]); ok(slow < seen * 0.01, "%s at %d fps: stood still in %d of %d" % [q[0], q[1], slow, seen])
		if q[0] == "belt1":   # somebody stands in the stream: goods go round them, not through them
			var land := Terrain.of(7); var g := NativeGarden.new(); g.setup(land.nat, 7, PackedFloat32Array(), PackedFloat32Array(), 0.075); g.flow_bytes(); var count := NativeWater.new(); v.float_on(count)
			var c := Vector2(o + Vector2i(5, 8)) * 2.0 + Vector2.ONE; var leg := Vector3(c.x, 0.9, c.y); var near := 9.0; var past := 0
			for f in 1200:
				acc += dt; told += dt; while acc >= Data.TICK - 1e-6: acc -= Data.TICK; s.tick()
				if told >= 0.2 - 1e-6: told -= 0.2; v.snapshot(s.views.belt_snapshot())
				count.step(dt, leg, PackedFloat32Array([1, leg.x, leg.y, leg.z, 0.12]) if f > 200 else PackedFloat32Array(), land.nat, g, v, f == 0); v.draw(dt, Vector3(610, 1, 610), 500.0, rids, 256)
				if f < 400: continue
				var buf := RenderingServer.multimesh_get_buffer(rids[0]); for e in range(0, buf.size(), 16): var m := Vector2(buf[e + 3] - leg.x, buf[e + 11] - leg.z).length(); if m > 0.0 and absf(buf[e + 3]) > 1.0: near = minf(near, m); past += int(m < 0.8)
			ok(past > 20 and near > 0.3, "goods float through a leg: %.2f m, %d near" % [near, past])

## A full stream on which single tiles are slowed. at: second -> [[tile, factor], ...], tile -1: the whole stream rests with 0.0 and goes on with 1.0. late: how long after it happened the view is told. Nothing may vanish or come out of nowhere on the way.
func _slowed(kind: String, fps: int, at: Dictionary, late := 0.0) -> Dictionary:
	var s := sim(); s.raid_t = 1e9; var o := Vector2i(300, 300); var c0 := s.fac.add("crate", o - Vector2i(1, 0), 0); c0.inv = {plate = 100000}; var L := []; for i in range(1, 25): L.append(s.fac.add(kind, o + Vector2i(i, 0), 0))
	var d := s.fac.add("crate", o + Vector2i(25, 0), 0); var v := NativeBeltView.new(); var tints := PackedColorArray([Color.WHITE]); for k in Data.ITEMS: tints.append(Color.WHITE)
	var shapes := PackedInt32Array(); shapes.resize(tints.size()); v.setup(shapes, tints, 1); for b in L: var c: Vector2 = b.center(); v.place(b.id, PackedFloat32Array([c.x, 1.0, c.y, -1, 0.0, 0, 1, 0.0, 0, float(b.def.speed) * 10.0, 0.0]))
	v.order(s.fac.nat.belt_ids()); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.instance_count = 256; var rids: Array[RID] = [mm.get_rid()]
	var r := {passed = 0, popped = 0, gone = 0, fast = 0.0, back = 0, seen = 0}; var dt := 1.0 / fps; var acc := 0.0; var told := 0.0; var was := {}; var x1: float = L[2].center().x; var x2: float = L[21].center().x; var todo := at.keys(); var word := []; var hush := []; var got := 0
	for f in 50 * fps:
		var now_ := f * dt; if todo and now_ >= todo[0]: for q in at[todo.pop_front()]:
			if q[0] < 0:   # everything rests, or works on
				hush.append([now_ + maxf(late, 0.1), q[1] <= 0.0])
				if q[1] > 0.0: s.parts.sabbath.finish(false)
				else: s.parts.sabbath.begin()
				continue
			s.fac.hinder(L[q[0]].id, "test", q[1]); word.append([now_ + late, L[q[0]].id, q[1]])
		while hush and now_ >= hush[0][0]: v.hush(hush.pop_front()[1])
		while word and now_ >= word[0][0]: var q: Array = word.pop_front(); if v.has_method("slow"): v.slow(q[1], q[2])
		acc += dt; told += dt; while acc >= Data.TICK - 1e-6: acc -= Data.TICK; s.tick()
		if told >= 0.2 - 1e-6: told -= 0.2; v.snapshot(s.views.belt_snapshot())
		v.draw(dt, Vector3(620, 1, 600), 500.0, rids, 256); var a := v.things(); var now := {}; for i in range(0, a.size(), 4): now[a[i]] = a[i + 1]
		if f == 10 * fps: got = d.inv.get("plate", 0)
		if f > 10 * fps:
			for k in now:
				if was.has(k): r.seen += 1; r.fast = maxf(r.fast, (now[k] - was[k]) / dt / (float(Data.BUILDINGS[kind].speed) * 20.0)); r.back += int(now[k] < was[k] - 0.01)
				elif now[k] > x1 and now[k] < x2: r.popped += 1
			for k in was: r.gone += int(not now.has(k) and was[k] > x1 and was[k] < x2)
		was = now
	r.passed = d.inv.get("plate", 0) - got; return r
func test_belt_view_slowed() -> void:
	var often := {}; for i in 16: often[5.0 + i * 2.7] = [[12, 0.5 if i % 2 == 0 else 1.0]]
	var stands := {}; for i in 8: stands[5.0 + i * 5.3] = [[12, 0.0 if i % 2 == 0 else 1.0]]
	var rests := {15.0: [[-1, 0.0]], 18.0: [[12, 0.5]], 20.0: [[-1, 1.0]], 25.0: [[-1, 0.0]], 28.0: [[12, 1.0]], 30.0: [[-1, 1.0]], 34.0: [[12, 0.5], [-1, 0.0]], 38.0: [[12, 1.0], [-1, 1.0]], 42.0: [[12, 0.5]], 43.0: [[-1, 0.0]], 45.0: [[-1, 1.0]]}   # thorns are cut and grow on the seventh day
	# Everything on a full stream looks alike: when one tile stops dead and the report comes before the word, two things at most are mistaken each time. Send such a word early
	for q in [["belt1", 60, {1.0: [[12, 0.5]]}], ["belt2", 60, {1.0: [[12, 0.5]]}], ["belt3", 60, {1.0: [[12, 0.5]]}], ["belt3", 24, {1.0: [[12, 0.5]]}], ["belt3", 60, {1.0: [[12, 0.5], [13, 0.5]]}], ["belt3", 60, {1.0: [[4, 0.5], [12, 0.5], [18, 0.5]]}],
			["belt3", 60, often], ["belt1", 60, often], ["belt3", 60, often, 0.15], ["belt3", 60, stands], ["belt3", 60, stands, 0.15], ["belt1", 60, stands], ["belt3", 60, rests], ["belt1", 60, rests], ["belt3", 60, rests, 0.15], ["belt2", 60, rests, 0.3]]:
		var r := _slowed(q[0], q[1], q[2], q[3] if q.size() > 3 else 0.0); var what := "%s at %d fps, %s%s: " % [q[0], q[1], "often" if q[2] == often else "stands" if q[2] == stands else "rests" if q[2] == rests else str(q[2].values()), ", told late" if q.size() > 3 else ""]
		print("  ", what, r); ok(r.seen > 5000 and r.passed > 20, what + "goods pass"); var lost := 8 if q[2] == stands and q.size() > 3 else 0; ok(r.gone <= lost and r.popped == 0, what + "%d vanished, %d out of nowhere" % [r.gone, r.popped]); ok(r.back == 0 and r.fast < 1.7, what + "%.2f times as fast, %d backwards" % [r.fast, r.back])
