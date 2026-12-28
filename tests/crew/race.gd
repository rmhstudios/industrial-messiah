extends CrewScene
## The guest calls a race and the host joins. Both look at the next gate until they are through the eighth. Both machines name the same winner
## and show the wreath, both stand again where they stood, and no serpent is left.

func _game(b) -> Object: return b.w.feature("games")
func _young(b) -> bool: return b.w.ents.view.values().any(func(e): return e.sub == "young")

func host(b) -> void:
	b.sim.parts.sabbath.begin(); await b.until(b.w.resting, 5, "the rest"); await b.wait_mark("called", 15); await b.press(KEY_Y); await b.click_on("Join"); await b.until(func(): return b.sim.parts.games.who.size() == 2, 3, "both in it"); b.sim.parts.games.time_left = 1.0
	await _race(b)
	b.ok(b.sim.parts.games.phase == "" and not b.sim.ents.values().any(func(e): return e.sub == "young"), "none here either"); var best: Dictionary = b.sim.parts.games.best; b.ok(best.size() == 2, "both have a time: %s" % best); var first: String = best.keys().reduce(func(x, y): return x if best[x] <= best[y] else y); b.ok(_game(b).wreaths == [first], "and %s, who was faster, wears it: %s" % [first, _game(b).wreaths])
func guest(b) -> void:
	await b.until(b.w.resting, 8, "the rest"); await b.press(KEY_Y); await b.click_on("Call", "Serpent race"); await b.until(func(): return _game(b).now.get("phase", "") == "call", 3, "it to be called"); await b.press(KEY_Y); b.mark("called")
	await _race(b)

func _race(b) -> void:
	var p: Player = b.w.player; var f = _game(b); var home := p.p2(); await b.until(func(): return f.playing() and p.worm != 0, 25, "the back of a serpent"); await b.until(func(): return f.now.phase == "run", 6, "the start"); var t0: float = b.t; var from := p.vpos
	var back := [0]; Net.message.connect(func(m: String, _d: Variant): if m == "game" and f.playing(): back.append(f._times.size()))   # the end may come with the last gate, before the loop below has seen it, and leaves nothing behind
	while f.playing() and f._times.size() < Data.GAMES.race.gates and b.t - t0 < 75.0:
		var to: Vector2 = f.goal()[0] - p.vpos; p.yaw = rotate_toward(p.yaw, atan2(-to.x, -to.y), 0.12); await b.get_tree().process_frame
	b.ok(maxi(f._times.size(), back.max()) == Data.GAMES.race.gates, "through all of them in %.1f s, from %s" % [b.t - t0, from]); var sorted := back.duplicate(); sorted.sort(); b.ok(back == sorted, "and through none twice: %s" % [back])
	await b.until(func(): return not f.playing() and p.worm == 0 and f.wreaths.size() == 1, 8, "the end"); var won: String = f.wreaths[0]; b.mark("won_" + won); await b.wait_mark("won_" + won, 5); b.ok(true, "%s has won, on both machines" % won)
	var id: int = b.w.st.players.filter(func(q): return q[1] == won)[0][0]; await b.until(func(): return f.crowns.ids == [id] and f.crowns._all[0][0].visible_instance_count >= 1 - int(id == b.w.my_id), 3, "the wreath on them")
	await b.wait(0.5); b.ok(p.p2().distance_to(home) < 2.0, "back where they stood: %.1f m" % p.p2().distance_to(home)); await b.until(func(): return not _young(b), 5, "the serpents to be gone")
