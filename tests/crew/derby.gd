extends CrewScene
## Both drive at each other until they meet, and each is thrown back on its own machine. Then the host leaves the ring, and the guest has won on both.

func _game(b) -> Object: return b.w.feature("games")
## At the wheel with the keys, until `done`. to: a Callable that says where.
func _drive(b, to: Callable, done: Callable, limit: float, what: String) -> void:
	var p: Player = b.w.player; var e: float = b.t + limit; b.key(KEY_W, true)
	while not done.call() and b.t < e:
		var d: Vector2 = to.call() - p.vpos; var off := angle_difference(p.vyaw, atan2(-d.x, -d.y)); b.key(KEY_A, off > 0.08); b.key(KEY_D, off < -0.08); await b.get_tree().process_frame
	for k in [KEY_W, KEY_A, KEY_D]: b.key(k, false)
	b.ok(done.call(), what)
func _other(b) -> Vector2:
	for e in b.w.ents.view.values(): if e.sub == "lent" and e.id != b.w.player.vehicle: return e.pos
	return _game(b).now.spot
func _begin(b) -> void:
	var p: Player = b.w.player; var f = _game(b); await b.until(func(): return f.playing() and p.vehicle != 0, 25, "a wheel in the hands"); var at := p.vpos; b.key(KEY_W, true); await b.wait(0.6); b.ok(p.vpos.distance_to(at) < 0.1, "nobody drives before the start"); b.key(KEY_W, false)
	await b.until(func(): return f.now.phase == "run", 6, "the start"); await _drive(b, _other.bind(b), func(): return not f._hit.is_empty(), 20.0, "they met"); await b.wait(0.1); b.ok(b.w.ents.view.values().filter(func(e): return e.sub == "lent").size() == 2, "both still in it")
func _end(b, home: Vector2) -> void:
	var f = _game(b); var p: Player = b.w.player; await b.until(func(): return not f.playing() and f.wreaths == ["Guest"], 30, "the guest to have won"); await b.until(func(): return p.vehicle == 0 and not b.w.ents.view.values().any(func(e): return e.sub == "lent"), 5, "the harvesters to be gone")
	var g: int = b.friend() if b.sim else b.w.my_id; b.ok(f.crowns.ids == [g], "the wreath is on them"); await b.wait(0.5); b.ok(p.p2().distance_to(home) < 2.0, "back where they stood: %.1f m" % p.p2().distance_to(home))

func host(b) -> void:
	var home: Vector2 = b.w.player.p2(); b.sim.parts.sabbath.begin(); await b.until(b.w.resting, 5, "the rest"); await b.press(KEY_Y); await b.click_on("Call", "Harvester derby"); await b.press(KEY_Y); await b.wait_mark("in", 10); b.sim.parts.games.time_left = minf(b.sim.parts.games.time_left, 1.0)
	await _begin(b); await b.wait_mark("met", 10); var f = _game(b); var p: Player = b.w.player; var spot: Vector2 = f.now.spot
	await _drive(b, func(): return spot + (p.vpos - spot).normalized() * 90.0, func(): return f._mine().is_empty() or f._mine()[2] or not f.playing(), 25.0, "out of the ring"); await _end(b, home)
func guest(b) -> void:
	var home: Vector2 = b.w.player.p2(); var f = _game(b); await b.until(func(): return f.now.get("phase", "") == "call", 15, "it to be called"); await b.press(KEY_Y); await b.click_on("Join"); await b.press(KEY_Y); b.mark("in"); await _begin(b); b.mark("met"); await _end(b, home)
