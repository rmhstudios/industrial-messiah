extends CrewScene
## The guest picks up a furnace with its stream that belong to both, sets them down elsewhere and takes that back. The host sees the same, with all that was in them. Then the guest wants a place
## that only the host knows to be taken: what stood there at once goes back.

const FROM := Vector2i(6, 14); const TO := Vector2i(6, 22)
func _l(b) -> Array: return b.kept("ids").map(func(i): return b.w.fac.all[i])
func _at(b, corner: Vector2i) -> bool: return Moving.box(_l(b)).position == corner

func host(b) -> void:
	var s: Sim = b.sim; s.old_hub(); for k in Data.ITEMS: s.storage[k] = 1000
	for k in Data.TECHS: s.techs[k] = true
	load("res://tests/client_bot.gd").make_room(s); s.request(b.w.my_id, "build", ["smelter", FROM, 0, 2]); s.request(b.w.my_id, "line", ["belt1", range(3).map(func(i): return [FROM + Vector2i(2 + i, 0), 0])])
	var ids := [s.fac.at(FROM).id] + range(3).map(func(i): return s.fac.at(FROM + Vector2i(2 + i, 0)).id); var inv := {ore_fe = 7}; s.fac.all[ids[0]].inv = inv; b.keep("ids", ids); b.mark("built")
	await b.until(func(): return _at(b, TO), 10, "it to move here too"); await b.until(func(): return Moving.box(ids.map(func(i): return s.fac.all[i])).position == TO, 1, "the rules to say so"); b.ok(s.fac.all[ids[0]].tier == 2 and s.fac.all[ids[0]].inv.get("ore_fe", 0) >= 5, "with its goods: %s" % s.fac.all[ids[0]].inv)
	b.mark("seen"); await b.until(func(): return _at(b, FROM), 10, "it to come back"); s.fac.keep_out.append([(Vector2(TO) + Vector2(2, 1)) * Data.TILE, 6.0]); b.mark("barred")
	await b.wait_mark("refused"); b.ok(_at(b, FROM) and s.fac.all[ids[0]].pos == FROM, "it never moved here")

func guest(b) -> void:
	var w: World = b.w; await b.wait_mark("built"); await b.until(func(): return b.kept("ids").all(func(i): return w.fac.all.has(i)), 5, "them to stand here"); var ids: Array = b.kept("ids"); await b.wait(0.3)
	w.guess.act("move", [ids, TO, 0]); b.ok(_at(b, TO), "at once"); await b.until(func(): return w.feature("moving")._was.is_empty(), 3, "the host's word"); b.ok(_at(b, TO) and w.fac.all[ids[0]].tier == 2, "and there they stay"); await b.wait_mark("seen")
	await b.until(func(): return w.feature("undo").deeds.size() == 1, 3, "the deed"); w.player.deeds.command("undo"); b.ok(_at(b, FROM), "taken back at once"); await b.wait_mark("barred"); b.ok(_at(b, FROM), "and it stays so")
	w.guess.act("move", [ids, TO, 0]); b.ok(_at(b, TO), "it does not know better"); await b.until(func(): return _at(b, FROM), 3, "it to go back"); b.ok(w.feature("moving")._was.is_empty(), "nothing is left open"); b.mark("refused")
