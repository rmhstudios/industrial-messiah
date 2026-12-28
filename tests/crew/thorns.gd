extends CrewScene
## Thorns over a stream of forty: both see the same ones. The guest cuts one with the pick and one with the sword, the host two at once with
## the jawbone. Then the land comes to rest, and the guest's map goes after it.
func host(b) -> void:
	var s: Sim = b.sim; Stage.rich(s, 9, false); s.gear = {Host = ["jawbone"]}; var l: Land = s.parts.land; l.fix(0.0); var ids := []; var f: Feature = b.w.feature("land")
	for i in 40: var x := s.fac.add("belt1", Vector2i(-20 + i, 14), 0); s.emit.call("badd", [x.id, x.type, x.pos, x.rot, x.hp, "", ""], 0); ids.append(x.id)
	var grow := func(which: Array) -> void: for i in which: l._thorn(ids[i]); s.emit.call("thorns", [PackedInt32Array([ids[i]]), PackedInt32Array()], 0)
	grow.call([20, 21]); b.mark("grown"); await b.until(func(): return f._row.size() == 2, 3, "two thorns on the host"); b.ok(s.fac.hindered.size() == 2, "which slow their streams")
	await b.wait_mark("one", 40); await b.until(func(): return l.thorns.size() == 1, 1, "the first cut to be known"); b.ok(s.fac.hindered.keys() == l.thorns.keys(), "its stream runs at full speed"); await b.until(func(): return f._row.size() == 1, 1, "it to be gone here, too")
	await b.wait_mark("two", 30); await b.until(func(): return l.thorns.is_empty() and f._row.is_empty(), 1, "the second cut to be known"); b.ok(s.fac.hindered.is_empty(), "nothing is slowed any more")
	# the jawbone
	grow.call([4, 5]); var p: Player = b.w.player; var c: Vector2 = s.fac.all[ids[4]].center(); p.pos = b.w.terrain.at(c + Vector2(1.0, 1.6)); p.vel = Vector3.ZERO; p.yaw = 0.0
	await b.until(func(): return b.w.has_gear("jawbone"), 3, "the jawbone"); await b.press(KEY_4); await b.wait(0.3); await b.click(); await b.until(func(): return l.thorns.is_empty() and f._row.is_empty(), 3, "two at one swing")
	# a stream that goes takes its thorn with it
	grow.call([9]); s.emit.call("thorns", [PackedInt32Array([999999]), PackedInt32Array()], 0); await b.wait(0.4); b.ok(f._row.size() == 1, "one, and none over a stream that is not there: %d" % f._row.size()); s.request(b.w.my_id, "remove", [ids[9]]); await b.wait(0.5); b.ok(f._row.is_empty(), "none is left hanging in the air"); await b.wait(1.0); b.mark("gone")
	# the land
	l.fix(-1.0); b.ok(l.at(Vector2(0, 300)) > 0.5, "the land lives again: %.2f" % l.at(Vector2(0, 300))); s.emit.call("scene_land", [l.nat.bytes().compress(FileAccess.COMPRESSION_ZSTD)], 0); await b.wait_mark("seen", 20)
func guest(b) -> void:
	var told := []; Net.message.connect(func(m, d): if m == "scene_land": told.append(d[0].decompress(65536, FileAccess.COMPRESSION_ZSTD)))
	await b.wait_mark("grown"); var f: Feature = b.w.feature("land"); await b.until(func(): return f._row.size() == 2, 3, "two thorns"); var p: Player = b.w.player; var ids: Array = f._row.keys(); ids.sort(); var at := func(i: int) -> Vector2: return b.w.fac.all[ids[i]].center()
	b.ok(f.nat.at(at.call(0)) < 0.05, "the land withered here, too: %.2f" % f.nat.at(at.call(0))); await b.until(func(): return b.w.garden.nat.life_at(at.call(0)) < 0.8, 6, "the garden to wither after it")
	for k in 2:
		await b.walk_to(at.call(k) + Vector2(0, -1.7), 0.5); p.weapon = k; await b.wait(0.4); await b.look_at(b.w.terrain.at(at.call(k)) + Vector3.UP * 0.4)
		if k == 0: b.mouse(true)   # the pick strikes as long as it is held down
		else: await b.click()
		await b.until(func(): return f._row.size() < 2 - k, 3, "a cut"); b.mouse(false); b.ok(f._row.size() == 1 - k and not f.stands(ids[k]), "the one before you goes, %d left" % f._row.size()); b.mark(["one", "two"][k]); await b.wait(0.6)
	b.ok(not ids.any(func(i): return f.thorns.has(i)), "the host knows of both"); await b.wait_mark("gone", 40); b.ok(f._row.is_empty(), "none left")
	await b.until(func(): return told.size() > 0, 5, "the host's land"); var off := 0; var a: PackedByteArray = told[0]; var mine: PackedByteArray = f.nat.bytes(); for i in a.size(): off = maxi(off, absi(a[i] - mine[i])); b.ok(off <= 0.045 * 255.0, "no place is off by more than %.3f" % (off / 255.0)); b.mark("seen")
