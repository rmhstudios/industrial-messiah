extends "res://tests/view_spec.gd"
## Goods on streams that run past each other into machines.

## What lies on the ground under the hull means nothing to somebody on its deck: water, thorns, fruit, ore, beds, serpents.
func test_deck_below() -> void:
	var r := await _shore(Vector2(61, 121)); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var a: Sim.P = s.players[1]; var c = r.f; var v = w.feature("village"); s.raid_t = 1e9; s.worm_cd = 1e9; for t in Data.TECHS: s.techs[t] = true
	for x in 8: r.put.call("belt1", Vector2i(30 + x, 60))
	p.pos = s.terrain.at(Vector2(63, 121)); r.go.call(0.4); ok(c._wet(p.pos), "in the water"); c._dry = 0.0; c._down(); ok(c.drift != null, "which takes whoever lands in it"); p.deeds.command("jump"); r.go.call(1.0); p.pos = s.terrain.at(Vector2(63, 121)); p.vel = Vector3.ZERO; a.pos = p.pos
	var e := s.spawn("harvester", Vector2(63, 119), "behemoth"); e.quiet = 1e9; e.state = "idle"; var see := func(sec: float) -> void: r.go.call(sec, func(): w.ents.snapshot(s.time, s.views.ent_snapshot(), 0, 1))
	see.call(0.5); s.seats.hold(a, e.id, 255); v.put(e.id, Vector3(0, Deck.Y, 2)); see.call(0.3); v.q = on_deck_(w, e, Vector3(63, p.pos.y, 121)) * Vector3(1, 0, 1) + Vector3(0, Deck.Y, 0); see.call(0.3); var at := p.pos; ok(p.decked() and c._wet(at) and at.y > w.terrain.height(at.x, at.z) + 12.0, "on the deck, over the stream: %s" % at)
	c._dry = 0.0; c._down(); ok(c.drift == null, "nobody swims up there"); p.flight.fling(Vector3(0, 5, 0)); see.call(2.0); ok(c.drift == null and p.decked() and p.manner == 0 and p.grounded, "nor after a throw")
	# a friend who was thrown and has come down there
	var b := s.join(2, "Benjamin"); b.fair = true; a.fair = true; s.rules.pranks = true; v.put(e.id, Vector3(-3, Deck.Y, 2)); p.yaw = -PI * 0.5; b.deck = Vector3(-2, Deck.Y, 2); s.seats.hold(b, e.id, 255); see.call(0.6); s.seats.hold(b, -1, 0); see.call(0.2); p.deeds.press(); ok(b.on == 0 and c._air.has(2), "thrown along it"); var swam := false; for i in 30: see.call(0.05); swam = swam or w.ents.people[2].act == Figures.FLOAT
	ok(not swam, "nor does a friend: %s" % on_deck_(w, e, w.ents.people[2].at)); s.seats.hold(b, e.id, 255)
	# thorns
	var land = w.feature("land"); var under := Vector2(at.x, at.z); var belt := w.fac.at(Vector2i((under / 2.0).floor())); ok(belt != null, "a stream below"); w.on_message("thorns", [PackedInt32Array([belt.id]), PackedInt32Array()]); see.call(0.1); ok(land.stands(belt.id), "with a thorn")
	var way := Vector3(belt.center().x - at.x, 0, belt.center().y - at.z + 0.01).normalized(); var foot := Vector3(belt.center().x, 0, belt.center().y) - way * 0.6; land.blow(Vector3(foot.x, at.y, foot.z), way, 3); ok(land.stands(belt.id), "a blow up there leaves it"); land.blow(Vector3(foot.x, w.terrain.height(foot.x, foot.z), foot.z), way, 3); ok(not land.stands(belt.id), "one down there does not")
	# a bed, the ram's horn
	var laz = w.feature("lazarus"); var h2: Vector2 = r.put.call("bed", Vector2i(36, 66)).center(); var high := Vector3(h2.x, w.terrain.height(h2.x, h2.y) + 17.0, h2.y); ok(laz.place(w.terrain.at(h2)) and not laz.place(high), "a bed below is not one where you stand")
	Settings.v.guide = false; p.weapon = 0; e.pos = Data.erg_center(0); see.call(1.0); ok(not w.terrain.is_rock(p.pos.x, p.pos.z) and p.decked(), "over grass"); w.hud._hint(); ok("build" in w.hud.hint.text and not "ram's horn" in w.hud.hint.text, "no horn up here: " + w.hud.hint.text); s.seats.let_go(a, s.terrain.at(Data.erg_center(0) + Vector2(60, 0))); see.call(1.0); w.hud._hint(); ok("ram's horn" in w.hud.hint.text, "down there: " + w.hud.hint.text)
	_leave(r)
func on_deck_(w: World, e: Sim.Ent, at: Vector3) -> Vector3: return w.ents.view[e.id].node.transform.affine_inverse() * at
## Two streams that run past each other into machines. Whoever is spat out of one falls into the other, but it does not take them.
func test_streams_one() -> void: await _streams(0)
func test_streams_three() -> void: await _streams(1)
func test_streams_two() -> void: await _streams(2)
func test_streams_four() -> void: await _streams(3)
func test_streams_six() -> void: await _streams(4)
func _streams(count: int) -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var f: Feature = r.f
	# belt, tiles, does the second one run the other way
	for q in [[["belt1", 1, true], ["belt1", 3, true], ["belt2", 2, true], ["belt3", 4, true], ["belt1", 6, false]][count]]:
		@warning_ignore("integer_division")
		var O := Vector2i(5 + 14 * (count % 3), 57 + 9 * (count / 3)); var l: int = q[1]; var what := "%d tiles of %s, %s" % [l, q[0], "one against the other" if q[2] else "side by side"]
		for i in l: r.put.call(q[0], O + Vector2i(i, 0), 0); r.put.call(q[0], O + Vector2i(i, 1), 2 if q[2] else 0)
		r.put.call("crate", O + Vector2i(l, 0)); if q[2]: r.put.call("crate", O + Vector2i(-2, 1))
		else: r.put.call("crate", O + Vector2i(l - 2, 2)); r.put.call("crate", O + Vector2i(l + 2, 0))
		r.go.call(0.3); var c := (Vector2(O) + Vector2(l - 0.5, 0.5)) * 2.0; var far := 0.0
		for k in [KEY_NONE, KEY_W, KEY_S, KEY_A, KEY_D]:
			p.unbind(); p.pos = r.s.terrain.at(c) + Vector3(-6, 0.3, 0); p.vel = Vector3.ZERO; p.yaw = PI * 0.5; r.go.call(0.1); p.flight.fling(Vector3(8, 7, 0), p.pos); if k: r.key.call(k, true)   # as a throw comes in on their own machine
			var saw := {spat = 0, was = true, free = 0.0, least = INF, all = 0.0, afloat = false}
			r.go.call(5.0 if k else 14.0, func():
				if p.tumbling and not saw.was: saw.spat += 1
				saw.was = p.tumbling; saw.afloat = saw.afloat or f.drift != null
				if f.drift == null and p.hands(): saw.free += 0.02; saw.all += 0.02
				else: saw.least = minf(saw.least, saw.free) if saw.free > 0.0 else saw.least; saw.free = 0.0)
			if k: r.key.call(k, false); ok(not saw.afloat and saw.free > 3.5, "%s, %s held: on their feet, free for %.1f s" % [what, OS.get_keycode_string(k), saw.free])
			else: ok(saw.spat > 0 and saw.all > 4.0 and minf(saw.least, saw.free) >= 2.0, "%s: spat out %d times in 14 s, free for %.1f s of it, %.1f s at least" % [what, saw.spat, saw.all, minf(saw.least, saw.free)])
			if k in [KEY_A, KEY_D]: far = maxf(far, absf(p.pos.z - c.y - 1.0))
		ok(far > 5.0, "%s: walking gets them away, %.1f m" % [what, far])
	# but a stream still takes whoever falls into it later, and whoever lies down in it
	if count < 4: _leave(r); r.w.queue_free(); await get_tree().process_frame; return
	var there: Vector3 = r.s.terrain.at((Vector2(5 + 14, 57 + 9) + Vector2(0.5, 0.5)) * 2.0); r.go.call(2.1); p.unbind(); p.flight.fling(Vector3(0, 5, 0), there); r.go.call(1.0); ok(f.drift != null, "2 s later it takes them again"); f._spit(); r.go.call(1.0); p.unbind(); p.pos = there + Vector3.UP * 0.4; p.vel = Vector3.ZERO; r.key.call(KEY_ALT, true); r.go.call(0.7); r.key.call(KEY_ALT, false); ok(f.drift != null, "and by your own wish at any time")
	_leave(r); r.w.queue_free(); await get_tree().process_frame
