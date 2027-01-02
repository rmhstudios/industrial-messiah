extends "res://tests/view_spec.gd"
## Bodies and the camera against buildings.

## A harvester is solid: at the wheel it stops at a wall and at another one, and on foot one goes round it.
func test_hulls() -> void:
	var w := world(); var s: Sim = Net.sim; var p := w.player; p.unbind(); p.control = true; w.set_process(false); var c := Vector2.INF
	for i in 900:
		var spot := (Vector2.from_angle(i * 2.4) * sqrt(i) * 1.25).round() * 4.0; var free := true
		for y in range(-24, 25, 4): for x in range(-24, 25, 4): if free: var u := spot + Vector2(x, y); free = w.terrain.is_rock(u.x, u.y) and w.fac.at(Factory.tile(Vector3(u.x, 0, u.y))) == null and absf(w.terrain.height(u.x, u.y) - w.terrain.height(spot.x, spot.y)) < 1.5
		if free: c = spot; break
	ok(c.is_finite(), "room for it"); if not c.is_finite(): leave(w); return
	s.fac.add("silo", Vector2i((c / Data.TILE).round()) - Vector2i(1, 1), 0, 9001); w.fac.add("silo", Vector2i((c / Data.TILE).round()) - Vector2i(1, 1), 0, 9001); w.set_process(true)
	var press := func(k: Key, down: bool) -> void: var ev := InputEventKey.new(); ev.keycode = k; ev.physical_keycode = k; ev.pressed = down; Input.parse_input_event(ev); Input.flush_buffered_events()
	var h := s.spawn("harvester", c + Vector2(0.5, 20)); h.maxhp = 600.0; h.hp = 600.0; h.state = "idle"; var o := s.spawn("harvester", c + Vector2(12, 24)); o.maxhp = 600.0; o.hp = 600.0; o.state = "idle"; s.players[1].pos = s.terrain.at(h.pos + Vector2(5, 0)); p.pos = s.players[1].pos
	for i in 200: if not (w.ents.view.has(h.id) and w.ents.view.has(o.id)): await get_tree().process_frame

	s.request(1, "enter", [h.id]); await seconds(0.3); if p.vehicle != h.id: p.riding.enter(h.id, h.pos, 0.0)
	var run := func(keys: Array, secs: float) -> float:
		var worst := 0.0; for k in keys: press.call(k, true)
		var t0 := Time.get_ticks_msec(); while Time.get_ticks_msec() - t0 < secs * 1000.0: await get_tree().process_frame; worst = maxf(worst, w.fac.roads().depth(p.vpos, p.vyaw, Vector2(3.5, 6.5), false, w.ents.hulls(h.id)))
		for k in keys: press.call(k, false)
		return worst
	var deep: float = await run.call([KEY_W], 5.0); ok(deep < 0.01 and p.vpos.y > c.y + 8.0, "a silo stops it, %.2f m in, %.1f m from its middle" % [deep, p.vpos.y - c.y]); ok(p.vpos.y < c.y + 13.0, "but it drives up to it")
	deep = await run.call([KEY_W, KEY_D], 2.0); deep = maxf(deep, await run.call([KEY_S, KEY_D], 5.0)); ok(deep < 0.01, "nor does it turn or back into anything, %.2f m" % deep); ok(p.vpos.distance_to(c + Vector2(0.5, 20)) > 1.0, "and it still gets away")
	var e: Dictionary = w.ents.view[h.id]; w.set_process(false)
	# on foot
	p.vehicle = 0; p.on = 0; w.ents.view.erase(o.id); var f = w.feature("hulls"); p.pos = w.terrain.at(e.pos); var fore := Vector2(-sin(e.yaw), -cos(e.yaw)); var side := fore.orthogonal()
	var q: Vector2 = f.round(e.pos + side * 2.0 + fore, 0.3) - e.pos; ok(absf(q.dot(side)) >= 3.3 and absf(q.dot(fore) - 1.0) < 0.01, "nobody stands inside, %.1f m to its side" % q.dot(side)); var far: Vector2 = e.pos + side * 4.0; ok(f.round(far, 0.3).distance_to(far) < 0.001, "beside it one is free")
	p.pos.y += 8.0; ok(f.round(e.pos, 0.3) == e.pos, "nor over it"); leave(w)
# ---------------------------------------------------------------- buildings are solid where their models are
## A world for bodies alone.
func shapes_() -> World: var w := world(true); w.player.control = false; await frames(1); return w
## A level or a sloping place for a building of so many tiles, with nothing near.
func site_(w: World, count: int, steep := false) -> Vector2i:
	for r in range(20, 90): for a in 24:
		var t := Vector2i(Vector2.from_angle(a * TAU / 24.0) * r * 1.5); var h := []; var clear := true
		for y in range(-3, count + 4, 2): for x in range(-3, count + 4, 2): var q := (Vector2(t) + Vector2(x, y)) * 2.0; h.append(w.terrain.height(q.x, q.y)); clear = clear and w.garden.nat.round(q, 0.9) == q and w.fac.at(t + Vector2i(x, y)) == null
		var by: float = h.max() - h.min(); if clear and (by > 1.5 and by < 4.0 if steep else by < 0.5): return t
	ok(false, "no place %d wide, steep: %s" % [count, steep]); return Vector2i.ZERO
func free_(w: World) -> bool: return w.fac.at(Factory.tile(w.player.pos)) == null
## Somebody who wants away from a place, and tries another way where they get no further. -> how many pictures it took, -1: they are stuck
func away_(w: World, mid: Vector3, rng: RandomNumberGenerator, most := 600) -> int:
	var p := w.player; var d := (p.pos - mid) * Vector3(1, 0, 1); d = d.normalized() if d.length() > 0.1 else Vector3.RIGHT; var was := p.pos; var left := 8
	for i in most:
		if free_(w): return i
		pace_(w, d * Data.PACE.walk, left == 3); left -= 1; if left > 0: continue
		if Vector2(p.pos.x - was.x, p.pos.z - was.z).length() < 0.5: d = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		was = p.pos; left = 8
	return -1

func test_solid_shapes() -> void:
	var w := await shapes_(); var none := []; var site := site_(w, 6)
	for k: String in Solid.kinds():
		for r in 4:
			@warning_ignore("integer_division")
			var b := stand_(w, k, site, r); var top := 0.0; for i in 36: top = maxf(top, w.solid.ground(Vector3(site.x * 2.0 + b.size * (i % 6 + 0.5) / 3.0, 90, site.y * 2.0 + b.size * (i / 6 + 0.5) / 3.0), 0.0).x)
			if not b.data.get("firm", false) or top < b.data.xf.origin.y + 0.2: none.append([k, r, top])
			w.gone(b.id, false)
	ok(none.is_empty(), "every kind has a shape, and it stands where it is seen: %s" % [none]); var p := w.terrain.at(Vector2(site) * 2.0 + Vector2.ONE * 6.0)
	ok(w.solid.ground(p, 0.55) == Vector2(-INF, 0.0), "gone with the building"); leave(w)
## Whoever runs or hops against a building from anywhere is stopped by it. Nothing lets them into something solid, and nothing lets go of them but a place without a way out.
func test_solid_fast() -> void:
	var w := await shapes_(); var bad := []; var p := w.player; var hits := 0; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for steep in [false, true]:
		var site := site_(w, 6, steep)
		for k: String in Solid.kinds(): for fast: float in [Data.PACE.run, 22.0, 60.0]:
			var b := stand_(w, k, site, rng.randi() % 4); var mid := w.terrain.at(b.center())
			for i in 24:
				var d := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU); var at := mid - d * (b.size + 4.0) + d.cross(Vector3.UP) * rng.randf_range(-0.9, 0.9) * b.size; put_(w, w.terrain.at(Vector2(at.x, at.z))); var hit := false
				for j in 24:
					var was := p.pos; var shut: bool = w.solid.pent(was, p.ground.low_at(was), Solid.HOP); pace_(w, d * fast, j % 8 == 7); hit = hit or Vector2(p.pos.x - was.x, p.pos.z - was.z).length() < fast * 0.025
					if w.solid.caught(p.pos, Solid.STEP) and p.feet.loose == 0 or p.feet.loose and not shut: bad.append([k, steep, fast, was - mid, p.pos - mid])
					if p.feet.loose or not bad.is_empty() and bad[-1][4] == p.pos - mid: break
				hits += int(hit)
			w.gone(b.id, false)
	ok(bad.is_empty(), "never into something solid: %d, %s" % [bad.size(), bad.slice(0, 10)]); ok(hits > 1000, "and most of them were in the way: %d" % hits); leave(w)
## Whoever comes down anywhere on or in a building gets away from it on foot.
func test_solid_free() -> void:
	var w := await shapes_(); var stuck := []; var rng := RandomNumberGenerator.new(); var count := 0; var slow := [0, ""]
	for steep in [false, true]:
		var site := site_(w, 6, steep)
		for k: String in Solid.kinds(): for r in 4:
			rng.seed = hash([k, r, steep])   # its own luck, so that a new building changes nothing for the others
			var b := stand_(w, k, site, r); var s: int = b.size; var m := mini(s * 2, 5); var mid := w.terrain.at(b.center())
			for i in m * m:
				@warning_ignore("integer_division")
				var at := Vector2(site) * 2.0 + Vector2(i % m + rng.randf(), i / m + rng.randf()) * 2.0 * s / m; put_(w, w.terrain.at(at) + Vector3.UP * (40.0 if i & 1 else 0.0)); var from := w.player.pos; count += 1; var t := away_(w, mid, rng)
				if t < 0: stuck.append([k, r, steep, from - mid, w.player.pos - mid])
				elif t > slow[0]: slow = [t, k]
			w.gone(b.id, false)
	ok(stuck.is_empty(), "nobody is stuck: %d of %d, %s" % [stuck.size(), count, stuck.slice(0, 12)]); ok(slow[0] < 200, "and nobody searches for long: %s" % [slow]); leave(w)
## A machine that somebody builds where you stand lets you go, whichever way you walk, and also among others.
func test_solid_onto() -> void:
	var w := await shapes_(); var bad := []; var site := site_(w, 6); var p := w.player; var caught := 0; var rng := RandomNumberGenerator.new(); rng.seed = 9
	for k: String in Solid.kinds():
		for i in 8:
			var s: int = Data.BUILDINGS[k].size; var at := Vector2(site) * 2.0 + Vector2.ONE * s; put_(w, w.terrain.at(at)); for j in 3: pace_(w, Vector3.ZERO)
			var b := stand_(w, k, site); var in_: bool = w.solid.caught(p.pos, 0.55); caught += int(in_); var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * Data.PACE.walk; var count := 0; while not free_(w) and count < 120: pace_(w, way, count % 12 == 11); count += 1
			if count == 120 and (in_ or away_(w, w.terrain.at(at), rng) < 0): bad.append([k, i, p.pos - w.terrain.at(at)])   # who stands under it may meet a column, but finds a way
			w.gone(b.id, false)
	@warning_ignore("integer_division")
	ok(bad.is_empty() and caught > 150, "out on every side: %s, %d in something solid" % [bad.slice(0, 12), caught]); var l := []; for i in 9: l.append(stand_(w, "crate", site + Vector2i(i % 3, i / 3) * 2))
	for i in 8:
		put_(w, w.terrain.at(Vector2(site) * 2.0 + Vector2.ONE * 6.0)); var count := 0; while not free_(w) and count < 120: pace_(w, Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * Data.PACE.walk); count += 1
		ok(count < 120, "out of the middle of nine crates, %d" % i)
	ok(p.feet.loose == 1, "still loose on the last step"); pace_(w, Vector3.ZERO); ok(p.feet.loose == 0, "and solid again on free ground"); leave(w)
## Between round buildings, where nothing is solid and nothing leads out.
func test_solid_pockets() -> void:
	var w := await shapes_(); var site := site_(w, 6); var rng := RandomNumberGenerator.new(); rng.seed = 3; var mid := w.terrain.at(Vector2(site) * 2.0 + Vector2.ONE * 6.0)
	for k: String in ["silo", "barracks", "refinery", "assembler", "shack"]:
		@warning_ignore("integer_division")
		var l := []; for i in 4: l.append(stand_(w, k, site + Vector2i(i % 2, i / 2) * 3, i))
		put_(w, mid); ok(not w.solid.caught(mid, 0.55), "there is room between four of %s" % k); var t := away_(w, mid + Vector3(0.3, 0, 0.1), rng); ok(t >= 0 and t < 200, "%s: out after %d" % [k, t]); for b: Factory.B in l: w.gone(b.id, false)
	var pen := stand_(w, "worm_pen", site)
	for i in 6: put_(w, mid + Vector3(3, 0, 0).rotated(Vector3.UP, i)); var t := away_(w, mid, rng); ok(t >= 0 and t < 200, "out of the basket after %d" % t)
	put_(w, mid + Vector3(9, 0, 0)); for i in 60: pace_(w, Vector3.LEFT * Data.PACE.walk)
	ok(w.player.pos.x > mid.x + 4.5 and w.player.feet.loose == 0, "but not into it: %.1f" % (w.player.pos.x - mid.x)); w.gone(pen.id, false); leave(w)
## From high up onto the roof, never through it, in pictures however long.
func test_solid_falls() -> void:
	var w := await shapes_(); var site := site_(w, 6); var bad := []; var p := w.player
	for k: String in Solid.kinds():
		var b := stand_(w, k, site); var s: int = b.size
		for i in 9: for dt: float in [0.016, 0.1]:
			@warning_ignore("integer_division")
			var at := Vector2(site) * 2.0 + Vector2(0.5 + i % 3, 0.5 + i / 3) * 2.0 * s / 3.0; var low := w.terrain.at(at); var top: float = maxf(w.solid.ground(low + Vector3.UP * 90.0, 0.0).x, low.y); put_(w, low + Vector3.UP * 60.0); p.vel.y = -30.0
			var count := 0; while not pace_(w, Vector3.ZERO, false, dt) and count < 400: count += 1
			var least := top; for j in 8: least = minf(least, maxf(w.solid.ground(low + Vector3(0.4, 90, 0).rotated(Vector3.UP, j * TAU / 8.0), 0.0).x, low.y))   # beside an edge one slips off
			if p.pos.y < least - 0.02 - absf(w.terrain.height(p.pos.x, p.pos.z) - low.y) or p.pos.y > top + 0.02: bad.append([k, i, dt, p.pos.y - low.y, top - low.y])
		w.gone(b.id, false)
	ok(bad.is_empty(), "%d fell through or stayed in the air: %s" % [bad.size(), bad.slice(0, 12)]); leave(w)
## Wherever one can stand under something, one also gets out again, and a jump ends at what is over the head.
func test_solid_under() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var under := {}; var bad := []; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for k: String in Solid.kinds():
		var b := stand_(w, k, site); var s: int = b.size; var mid := w.terrain.at(b.center())
		for z in s * 4: for x in s * 4:
			var at := w.terrain.at(Vector2(site) * 2.0 + Vector2(x + 0.5, z + 0.5) * 0.5); var g: Array = p.ground.surface(at); if g.size() > 2: continue
			at.y = g[0]; var h: float = w.solid.head(at); if h == INF or w.solid.pent(at, at.y, 1.05): continue
			if h - at.y < Player.G * 0.17: under[k] = under.get(k, 0) + 1
			put_(w, at); pace_(w, Vector3.ZERO); var hit := 9.0; for i in 30: pace_(w, Vector3.ZERO, i == 0); hit = minf(hit, w.solid.head(p.pos) - p.pos.y - Solid.TALL)
			if hit < -0.01: bad.append([k, hit, h - at.y])
			if p.feet.loose == 0 and away_(w, mid, rng) < 0: bad.append([k, "in there", at - mid])
		w.gone(b.id, false)
	ok(bad.is_empty(), "heads and ways out: %s" % [bad.slice(0, 12)]); ok(under.has_all(["stop", "pad", "assembler"]), "one walks in under these: %s" % under); leave(w)
## Furniture stands along the walls of a room, and what is round pushes: never through the wall.
func test_solid_rooms() -> void:
	var w := await shapes_(); var site := site_(w, 6) + Vector2i.ONE; var p := w.player; var rng := RandomNumberGenerator.new(); rng.seed = 11; var bad := []; var area := Rect2(Vector2(site) * 2.0, Vector2.ONE * 8.0)
	for i in 4: stand_(w, "panel", site + Vector2i(0, i), 0); stand_(w, "panel", site + Vector2i(4, i), 0); stand_(w, "panel", site + Vector2i(i, 0), 1); stand_(w, "panel", site + Vector2i(i, 4), 1)
	for k: String in Solid.kinds():
		var s: int = Data.BUILDINGS[k].size; if s > 3: continue
		for r in 4:
			@warning_ignore("integer_division")
			var b := stand_(w, k, site + Vector2i(r % 2, r / 2) * (4 - s), r); var from := site + Vector2i(3 - 3 * (r % 2), 3 - 3 * (r / 2)); put_(w, w.terrain.at((Vector2(from) + Vector2.ONE * 0.5) * 2.0)); var d := Vector3.ZERO
			for i in 400:
				if i % 10 == 0: d = (w.terrain.at(b.center()) - p.pos).normalized().rotated(Vector3.UP, rng.randf_range(-1.6, 1.6)) * Data.PACE.run
				pace_(w, d, i % 30 == 5); if not area.grow(-0.2).has_point(Vector2(p.pos.x, p.pos.z)): bad.append([k, r, i, p.pos - w.terrain.at(area.get_center())]); break
			w.gone(b.id, false)
	ok(bad.is_empty(), "nobody through the wall: %s" % [bad.slice(0, 12)])
	# nothing but furniture between four walls, and no door
	var t := site + Vector2i(1, 1); for l in [[t, 0], [t + Vector2i(1, 0), 0], [t, 1], [t + Vector2i(0, 1), 1]]: stand_(w, "panel", l[0], l[1])
	var bed := stand_(w, "crate" if Data.BUILDINGS.crate.size == 1 else "port", t); put_(w, w.terrain.at(bed.center())); var count := 0; while Factory.tile(p.pos) == t and count < 200: pace_(w, Vector3(Data.PACE.walk, 0, 0.3)); count += 1
	ok(count < 200, "walled in with it: out after %d" % count); leave(w)
## What the eye sees is what stops you: the Tower of Babel from its four sides, and close by the trade mast.
func test_solid_true() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var b := stand_(w, "seller", site); var mid := w.terrain.at(b.center())
	for i in 4:
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5); put_(w, mid + d * 8.0); var least := 9.0; for j in 80: pace_(w, d * -Data.PACE.run, j % 20 == 10); least = minf(least, Vector2(p.pos.x - mid.x, p.pos.z - mid.z).length())
		ok(least > 2.6 and least < 4.3, "outside the tower and close to it: %.2f" % least)
	w.gone(b.id, false); b = stand_(w, "mast", site); mid = w.terrain.at(b.center())
	for i in 4:
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5); var side := d.cross(Vector3.UP); put_(w, mid - d * 3.0 + side * 0.8); var off := 0.0; for j in 40: pace_(w, d * Data.PACE.walk, false, 0.033); off = maxf(off, absf((p.pos - mid).dot(side) - 0.8))
		ok(off < 0.05 and (p.pos - mid).dot(d) > 2.5, "past the mast, %.2f aside, %.1f on" % [off, (p.pos - mid).dot(d)])
	put_(w, mid + Vector3(3, 0, 0)); for j in 60: pace_(w, Vector3.LEFT * Data.PACE.walk)
	ok(p.pos.x > mid.x + 0.3, "not through its pole: %.2f" % (p.pos.x - mid.x)); w.gone(b.id, false)
	# the camera
	b = stand_(w, "silo", site); mid = w.terrain.at(b.center()); var eye := mid + Vector3(6, 1.6, 0); ok(p.sight.free_steps(eye, Vector3.LEFT, 0.4) < 9 and p.sight.free_steps(eye, Vector3.LEFT, 0.4) > 3, "the camera stops at a granary: %d" % p.sight.free_steps(eye, Vector3.LEFT, 0.4)); ok(p.sight.free_steps(eye + Vector3.UP * 9.0, Vector3.LEFT, 0.4) == 12, "and goes over it"); leave(w)
## From behind the camera stays as far off as it was set, whatever stands between, unless one always wants to see oneself. It never stands in anything.
func test_camera_past_things() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var was: bool = Settings.v.seen; var b := stand_(w, "silo", site + Vector2i(2, 2)); var mid := w.terrain.at(b.center())
	var eye := mid + Vector3(-5, 1.6, 0); var back := Vector3.RIGHT; var wide := 0.0; var near := INF
	for d: float in [3.0, 4.4, 5.5, 7.0, 9.0, 12.0]:
		var at := p.sight.farthest(eye, back, d); var q := eye + back * at; near = minf(near, at); wide = maxf(wide, at)
		ok(at <= d and at > 2.0 and not p.solid.fills(q, 0.25) and p.ground.surface(q, 0.0)[0] + 0.3 < q.y, "%.1f m asked, %.2f m, not in anything" % [d, at])
	ok(p.sight.farthest(eye, back, 12.0) == 12.0 and p.sight.free_way(eye, back, 12.0, false) == 12.0, "past the granary"); ok(p.sight.free_way(eye, back, 12.0, true) < 5.0, "and before it for who always wants to see themselves")
	ok(p.sight.farthest(eye, Vector3.DOWN, 12.0) < 1.6, "not in the ground")
	p.puppet = false; p.control = false; p.camera_owned = true; p.view.first_person = false; p.view.own_blend = 0.0; Settings.v.cab = false; p.pos = mid + Vector3(-5, 0, 0); p.vel = Vector3.ZERO; p.yaw = PI * 0.5; p.body_yaw = p.yaw; p.pitch = 0.0; p.view.dist = 12.0
	var off := func() -> float:
		for i in 40: p.camera.update(0.05)
		return p.cam.global_position.distance_to(p.sight.pivot)
	Settings.v.seen = false; var far: float = off.call(); ok(far > 11.5, "the picture is taken from behind it: %.2f m" % far); var g := p.sight.gaze(); ok(g[0].distance_to(p.sight.pivot) < 0.1, "and one points from beside the head"); ok((g[0] - mid).dot(-back) > 3.0, "so never at the granary behind")
	Settings.v.seen = true; far = off.call(); ok(far < 5.0, "before it: %.2f m" % far); ok(p.sight.gaze()[0] == p.cam.global_position, "and one points from the camera"); Settings.v.seen = was; leave(w)
## Whatever puts somebody down beside or in a building lets them go on: the palm catapult, a seat, a friend's place in bed.
func test_solid_out() -> void:
	var w := await shapes_(); var site := site_(w, 6); var p := w.player; var rng := RandomNumberGenerator.new(); rng.seed = 2
	for r in 4:
		var b := stand_(w, "catapult", site, r); var middle := w.terrain.at(b.center()); p.flight.launch(b); var v := p.vel; for i in 20: pace_(w, Vector3(v.x, 0, v.z), false, 0.02)
		ok((p.pos - middle).dot(BuildView.dirv(r)) > 14.0 and p.pos.y > middle.y + 7.0, "off the catapult, turned %d: %s" % [r, p.pos - middle]); w.gone(b.id, false)
	var bed := stand_(w, "bed", site); put_(w, w.terrain.at(bed.center())); ok(away_(w, p.pos, rng) >= 0, "up from the bed"); w.gone(bed.id, false)
	var l := [stand_(w, "garage", site), stand_(w, "hub", site + Vector2i(6, 0))]; var mid := w.terrain.at(l[0].center()); p.vehicle = 0
	for i in 8:
		p.vpos = l[0].center() + Vector2.from_angle(i * TAU / 8.0) * 7.0; p.vyaw = i * 0.7; var at := p.riding.beside(); ok(p.ground.surface(at).size() < 3, "beside a machine, never in it"); put_(w, at); ok(away_(w, mid, rng) >= 0, "and on from there, %d" % i)
	leave(w)
## The same on the back of the Behemoth.
func test_deck_solid() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	s.seats.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 0)); await frames(2); s.storage.plate = 900; w.st.storage.plate = 900; var tile := Vector2i(3, 3); s.request(1, "deck_build", ["mast", tile, 0]); await frames(2); var b: Factory.B = f.deck.of("mast")[0]; var mid := Deck.place(b); ok(b.data.firm, "it has a shape")
	f.q = Vector3(mid.x + 0.8, Deck.Y, mid.z + 2.5); p.vel = Vector3.ZERO; p.yaw = turn.call(); key_(KEY_W, true); ok(await until.call(func(): return f.q.z < mid.z - 1.5, 3.0) and absf(f.q.x - mid.x - 0.8) < 0.1, "past the pole within its tile: %s" % (f.q - mid))
	f.q = Vector3(mid.x, Deck.Y, mid.z + 2.5); p.vel = Vector3.ZERO; var least := [9.0]; await until.call(func(): least[0] = minf(least[0], Vector2(f.q.x - mid.x, f.q.z - mid.z).length()); return false, 1.2); key_(KEY_W, false); ok(least[0] > 0.25 and least[0] < 1.2, "and not through it: %.2f" % least[0])
	s.request(1, "deck_remove", [b.id]); await frames(2); ok(f.deck.solid.ground(mid - Deck.AT + Vector3.UP * 20.0, 0.0).x == -INF, "gone with it"); leave(w)
