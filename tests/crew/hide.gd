extends CrewScene
## The host seeks. The guest walks behind a granary, and nothing on the host's machine says where: no name, no light round them, no place on the
## radar and the map, no offer. The host comes round the corner, looks, and has found them.

const AT := Vector2i(6, 6)
func _game(b) -> Object: return b.w.feature("games")

func host(b) -> void:
	var s: Sim = b.sim; for k in Data.ITEMS: s.storage[k] = 1000
	for k in Data.TECHS: s.techs[k] = true
	s.old_hub(); load("res://tests/client_bot.gd").make_room(s); s.request(b.w.my_id, "build", ["silo", AT, 0]); s.parts.sabbath.begin(); await b.until(b.w.resting, 5, "the rest"); var p: Player = b.w.player; var f = _game(b); var g: Games = s.parts.games; var o: int = b.friend()
	await b.press(KEY_Y); await b.click_on("Call", Data.GAMES.hide.name); await b.press(KEY_Y); await b.wait_mark("in", 10); b.ok(b.w.hud.seen().has(o) and b.w.aura.multimesh.visible_instance_count == (2 if p.view.inside() else 4), "seen until it begins, and in their light: %d" % b.w.aura.multimesh.visible_instance_count); g.time_left = 0.01; await b.until(func(): return g.phase == "set", 2, "the draw"); g.seeker = [b.w.my_id]; g._tell(); b.mark("drawn")
	await b.until(func(): return f._dark.visible, 2, "the eyes to be covered"); var at := p.p2(); b.key(KEY_W, true); await b.wait(0.5); b.key(KEY_W, false); b.ok(p.p2().distance_to(at) < 0.1, "who seeks stays"); b.ok(b.w.hidden(o), "the guest is hidden")
	await b.wait_mark("hid", 25); g.time_left = 0.01; await b.until(func(): return g.phase == "run" and not f._dark.visible, 3, "to look up"); var there: Vector2 = s.players[o].p2(); var mid: Vector2 = b.w.fac.at(AT).center(); b.ok(there.distance_to(mid) < 8.0, "behind the granary: %s" % there)
	var told := func() -> bool: return not b.w.hidden(o) or o in b.w.hud.seen() or b.w.hud._marks().any(func(m): return m[1] == "Guest") or b.w.may_prank(o) or b.w.aura.multimesh.visible_instance_count > 0   # two for each who has a light, but none for yourself while you see through your own eyes
	s.rules.pranks = true; b.ok(not told.call(), "no name, no light, no pip, no offer"); await b.wait(1.5); b.ok(not told.call(), "nor later")
	var way: Vector2 = (there - mid).normalized(); await b.walk_to(mid + way.rotated(1.1) * (there.distance_to(mid) + 2.5), 1.0, 15.0); b.ok(not told.call(), "not even round the corner"); await b.walk_to(there + way.rotated(0.9) * 3.4, 0.8, 10.0)
	var t0: float = b.t; while b.w.hidden(o) and b.t - t0 < 3.0: await b.look_at(b.w.terrain.at(there) + Vector3.UP)
	b.ok(not b.w.hidden(o), "found after %.1f s of looking" % (b.t - t0)); await _end(b)
func guest(b) -> void:
	var f = _game(b); await b.until(func(): return f.now.get("phase", "") == "call", 15, "it to be called"); await b.press(KEY_Y); await b.click_on("Join"); await b.press(KEY_Y); b.mark("in"); await b.wait_mark("drawn", 8)
	await b.until(func(): return f.playing() and f.now.seeker == [b.friend()], 3, "the host to seek"); await b.until(func(): return not f._dark.visible and b.w.player.control, 0.3, "the guest to be free to walk"); var mid: Vector2 = b.w.fac.at(AT).center(); var out: Vector2 = (mid - (f.now.spot as Vector2)).normalized()
	await b.walk_to(mid + out.rotated(1.2) * 6.5, 1.5, 15.0); await b.walk_to(mid + out * 5.5, 0.8, 15.0); b.ok(b.w.player.p2().distance_to(f.now.spot) >= 12.0, "%.0f m from the middle" % b.w.player.p2().distance_to(f.now.spot)); b.ok(b.w.hud.seen().has(b.friend()), "who seeks is seen"); b.mark("hid"); await _end(b)
func _end(b) -> void: var f = _game(b); await b.until(func(): return not f.playing() and f.wreaths == ["Host"], 8, "the seeker to have won"); b.ok(b.w.hud.seen().size() == 2, "and everybody is seen again")
