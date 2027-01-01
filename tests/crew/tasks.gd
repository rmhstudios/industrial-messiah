extends CrewScene
## The guest writes a task with a place, the host hears of it, takes it on, goes by the mark and ticks it off. The guest sees who is on it and that it is done.

func host(b) -> void:
	var f = b.w.feature("tasks"); b.mark("ready"); await b.until(func(): return f.rows.size() == 1, 5, "the task"); var q: Array = f.rows[0]
	b.ok(q[1] == "Fetch water" and q[3] == "Guest" and q[2] is Vector2 and f.spots().size() == 1 and f.mine().is_empty(), "written by the guest, with a place: %s" % [q])
	f.take_on(q[0], true); b.ok(f.mine() == ["Fetch water"] and b.w.hud.pin_card.visible, "on the screen at once"); b.mark("taken")
	await b.wait_mark("seen"); f.tick_off(q[0], true); b.ok(f.rows[0][6] > 0.0 and f.mine().is_empty(), "done"); b.mark("done")

func guest(b) -> void:
	var f = b.w.feature("tasks"); await b.wait_mark("ready"); f.put(0, "Fetch water", b.w.player.p2() + Vector2(30, 0)); b.ok(f.rows.size() == 1, "at once")
	await b.wait_mark("taken"); await b.until(func(): return f.rows.size() == 1 and f.rows[0][4] == ["Host"], 3, "the host on it"); b.ok(not f.rows[0][5] and f.mine().is_empty() and not b.w.hud.pin_card.visible, "and not the guest"); b.mark("seen")
	await b.wait_mark("done"); await b.until(func(): return f.rows[0][6] > 0.0 and f.rows[0][7] == "Host", 3, "it to be done"); b.ok(f.spots().is_empty(), "no mark is left")
