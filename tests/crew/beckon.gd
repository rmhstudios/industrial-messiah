extends CrewScene
## Each points at something with the real key and the other sees it: a place, and a raider who walks on with the light and takes it along.

func _point(b, at: Vector3) -> void:
	await b.look_at(at); await b.wait(0.2); b.key(KEY_5, true); await b.wait(0.4); b.key(KEY_5, false); await b.wait(0.1)
func _light(b, q: int) -> Dictionary: return b.w.feature("beckon").stood.get(q, {})
func host(b) -> void:
	var g: int = b.friend(); var part = b.sim.parts.beckon
	await b.wait_mark("pointed"); await b.until(func(): return not _light(b, g).is_empty(), 5, "the guest's light"); var at: Vector3 = b.kept("spot")
	b.ok(_light(b, g).pos.distance_to(at) < 1.0, "where they pointed: %s %s" % [_light(b, g).pos, at]); b.ok(b.w.feature("beckon").marks().any(func(m): return m[1].begins_with("Guest: ")), "with their name"); b.ok(part.marks.has(g), "and the host's rules know of it"); b.mark("seen")
	var e: Sim.Ent = b.sim.spawn("enemy", Vector2(0, 22), "raider"); e.hp = 1e6; e.maxhp = 1e6; e.state = "idle"
	await b.until(func(): return b.w.ents.view.has(e.id), 5, "the raider"); await b.wait(0.5); b.keep("raider", e.id)
	await _point(b, b.w.ents.place_of(b.w.ents.view[e.id]) + Vector3.UP); b.ok(_light(b, b.w.my_id).get("id") == e.id, "your own at once: %s" % [_light(b, b.w.my_id)]); b.mark("raider")
	await b.wait_mark("follows"); b.sim.ents.erase(e.id); await b.until(func(): return _light(b, b.w.my_id).is_empty(), 5, "the light to go with the raider"); b.mark("gone")
	await b.wait_mark("spam"); await b.wait(1.0); b.ok(part._said[g].size() <= Data.BECKON.most, "three in ten seconds: %d" % part._said[g].size())
func guest(b) -> void:
	var h: int = b.friend(); var spot: Vector3 = b.w.terrain.at(Vector2(6, 19))
	await _point(b, spot); b.ok(_light(b, b.w.my_id).get("what") == 0, "a place, at once: %s" % [_light(b, b.w.my_id)]); b.keep("spot", _light(b, b.w.my_id).get("pos", Vector3.ZERO)); b.mark("pointed"); await b.wait_mark("seen")
	await b.wait_mark("raider"); var id: int = b.kept("raider"); await b.until(func(): return _light(b, h).get("id") == id, 5, "the host's light on the raider")
	var f = b.w.feature("beckon"); await b.until(func(): return b.w.ents.view.has(id), 5, "the raider"); var at: Array = f.stands(_light(b, h)); b.ok(Vector2(at[0].x, at[0].z).distance_to(b.w.ents.view[id].pos) < 0.5, "it stands on them"); b.ok(f.words(_light(b, h).what, id) == Data.ENEMIES.raider.name, "a raider"); b.mark("follows")
	await b.wait_mark("gone"); await b.until(func(): return _light(b, h).is_empty(), 5, "the light to go out here too")
	for i in 4: await _point(b, spot)
	b.mark("spam")
