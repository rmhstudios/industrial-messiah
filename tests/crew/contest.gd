extends CrewScene
## The host calls the contest of houses, the guest joins. The guest brings the host's banner home and both see the point. Then the guest takes it
## again and the host strikes until they yield: both see the banner back, and the guest at home.

func _game(b) -> Object: return b.w.feature("games")
## Where the base of the side is, of the guest's banner or of the host's.
func _base(b, theirs: bool) -> Vector2: var f = _game(b); var k: int = f._mine()[1]; return f.now.bases[1 - k if theirs else k]
func _points(b, l: Array) -> bool: var f = _game(b); return f.now.get("points", []) == l

func host(b) -> void:
	b.sim.parts.sabbath.begin(); await b.until(b.w.resting, 5, "the rest"); await b.press(KEY_Y); await b.click_on("Call", Data.GAMES.contest.name); await b.press(KEY_Y); b.mark("called")
	var f = _game(b); var g: Games = b.sim.parts.games; await b.until(func(): return g.who.size() == 2, 10, "the guest in it"); g.time_left = 0.5
	await b.until(func(): return f.now.get("phase", "") == "run", 10, "the start"); var k: int = f._mine()[1]; var score := [0, 0]; score[1 - k] = 1
	b.ok(f.foes(b.friend()) and b.w.player.p2().distance_to(_base(b, false)) < 6.0, "at home, the guest a foe")
	await b.wait_mark("brought", 40); await b.until(_points.bind(b, score), 3, "the point"); b.ok(true, "%s" % [f.now.points]); b.mark("seen")
	await b.wait_mark("taken", 40); b.ok(g.bear[k] == b.friend(), "the guest has our banner")
	b.w.player.weapon = 1; await b.wait(0.6); var got := 0
	while g.bear[k] != 0 and got < 20:
		var at: Vector3 = b.w.ents.people[b.friend()].at
		if at.distance_to(b.w.player.pos) > 1.8: await b.walk_to(Vector2(at.x, at.z), 1.5, 8.0)
		await b.look_at(at + Vector3.UP * 1.2); await b.click(); await b.wait(1.1); got += 1
	b.ok(g.bear == [0, 0] and f._bearer(k) == 0, "struck down after %d blows: the banner is back" % got); b.mark("down"); await b.wait_mark("done", 20)

func guest(b) -> void:
	await b.until(b.w.resting, 8, "the rest"); var f = _game(b); await b.wait_mark("called", 15); await b.press(KEY_Y); await b.click_on("Join"); await b.press(KEY_Y)
	await b.until(func(): return f.playing() and f.now.phase == "run", 20, "the start"); var k: int = f._mine()[1]; var score := [0, 0]; score[k] = 1; var home := _base(b, false)
	await b.walk_to(_base(b, true), 1.0, 20.0); await b.until(func(): return f.now.bear[1 - k] == b.w.my_id, 3, "the host to agree that it is taken"); b.ok(f.goal()[0].distance_to(home) < 0.1, "now the way home")
	await b.walk_to(home, 1.5, 20.0); await b.until(_points.bind(b, score), 3, "the point"); b.ok(f.now.bear == [0, 0], "and it stands there again: %s" % [f.now.points]); b.mark("brought"); await b.wait_mark("seen", 8)
	await b.walk_to(_base(b, true), 1.0, 20.0); await b.until(func(): return f.now.bear[1 - k] == b.w.my_id, 3, "it taken again"); b.mark("taken")
	await b.until(func(): return b.w.player.bound, 30, "to yield"); await b.until(func(): return f.now.bear == [0, 0] and b.w.player.p2().distance_to(home) < 6.0, 3, "the banner back and to kneel at home"); b.ok(true, "at home: %.1f m" % b.w.player.p2().distance_to(home))
	await b.wait_mark("down", 10); b.mark("done")
