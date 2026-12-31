extends CrewScene
## The guest lays a tablet as a plan while the stores are empty. The host sees its light, fills the stores and watches it go up, the guest holds it
## half way, lets it go on and reads that it is finished.

const MANY := 12

func _page(b) -> void: await b.press(KEY_O); await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "tablets", 2, "the page")
func _stand(b) -> int: return b.w.fac.all.values().filter(func(q): return q.type == "belt1").size()

func host(b) -> void:
	var s: Sim = b.sim; var f = b.w.feature("plans"); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 0
	for k in Data.TECHS: s.techs[k] = true
	load("res://tests/client_bot.gd").make_room(s); s.parts.tablets._add({name = "Line", size = Vector2i(MANY, 1), rows = range(MANY).map(func(i): return ["belt1", i, 0, 0, "", ""])}, "Host"); b.mark("ready")
	await b.wait_mark("laid"); await b.until(func(): return f.list.size() == 1 and f.list[0].open.size() == MANY and f.list[0].seen == MANY, 5, "the plan to hang here too"); b.ok(f.list[0].by == "Guest" and _stand(b) == 0, "the guest's, and nothing stands yet"); var had := _stand(b)
	for k in Data.ITEMS: s.storage[k] = 1000
	await b.until(func(): return _stand(b) >= had + 3, 8, "it to go up"); b.ok(f.list.size() == 1 and f.list[0].open.size() < MANY, "its light gets less")
	await b.wait_mark("held"); await b.until(func(): return f.list[0].hold, 3, "it to be held here"); var n := _stand(b); await b.wait(2.0); b.ok(_stand(b) == n and n < MANY, "and nothing goes up: %d" % n); b.mark("still")
	await b.until(func(): return _stand(b) == had + MANY and f.list.is_empty(), 12, "all of it"); b.mark("done")

func guest(b) -> void:
	var f = b.w.feature("tablets"); var plans = b.w.feature("plans"); await b.wait_mark("ready"); await b.until(func(): return f.heads.size() == 1, 3, "the tablet")
	await _page(b); await b.click_on("Lay"); await b.until(func(): return f.mode == f.HANG, 3, "it to hang"); await b.press(KEY_Q); b.ok(f.planned and f.hint().contains("{swap} at once"), "as a plan")
	var free := func() -> bool: return f._g != null and f._i == MANY and f._states.count(Pattern.FREE) == MANY
	for at in [Vector2(16, 24), Vector2(20, 18), Vector2(-20, 24), Vector2(24, 32), Vector2(-26, 14), Vector2(0, 40), Vector2(30, -20)]: await b.look_at(b.w.terrain.at(at)); await b.wait(0.2); if free.call(): break
	b.ok(free.call(), "room for all of it"); b.mouse(true); b.mouse(false); b.ok(f._asked.size() == 1 and f._asked[0].owed == null, "its light stays until the host has it")
	await b.until(func(): return f._asked.is_empty() and plans.list.size() == 1, 3, "the plan"); b.ok(b.w.st.storage.get("plate", 0) == 0, "nothing was paid"); f.unhang(); b.mark("laid")
	await b.until(func(): return _stand(b) >= 3, 10, "the first pieces"); await _page(b); await b.click_on("Hold"); b.ok(plans.list[0].hold, "held at once"); b.mark("held"); await b.wait_mark("still")
	await b.click_on("Go on"); await b.until(func(): return plans.list.is_empty(), 12, "it to be finished"); await b.wait(0.1); b.ok(_stand(b) == MANY and plans.get_child_count() == 0, "all of it stands, no light is left: %d" % _stand(b)); b.mark("done")
