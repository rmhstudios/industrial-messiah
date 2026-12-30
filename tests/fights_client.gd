extends Node
## What the player sees of raiders who guard, step aside and stagger. Run by tests/client.gd, see client_test.gd for how a world is made.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func until(f: Callable, secs := 3.0) -> bool:
	for i in int(secs * 60.0):
		if f.call(): return true
		await get_tree().process_frame
	return f.call()
## A world as a host has it, you in the open with a sword drawn, looking to -z, and no enemy but those a test makes.
func arena() -> World:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; s.level = 4; s.raids_won = 1; s.clock = 0.4
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); await frames(4); var p := w.player; p.pos = w.terrain.at(Vector2(60, 60)); p.vel = Vector3.ZERO; p.yaw = 0.0; p.weapon = 1; await frames(4); return w
func foe(w: World, sub: String, off: Vector2) -> Sim.Ent:
	var e := Net.sim.spawn("enemy", w.player.p2() + off, sub); e.maxhp = 1e6; e.hp = 1e6; e.cd = 99.0; e.state = "walk"; e.heart = 1.0; await until(func(): return w.ents.view.has(e.id)); await frames(12); return e
func leave(w: World) -> void: Net.stop(false); w.free()

## You see their guard in the moment your blow raises it, and the host says the same. What it turns does no harm anywhere.
func test_fight_seen() -> void:
	var w := await arena(); var s: Sim = Net.sim; var p := w.player; var e: Sim.Ent = await foe(w, "raider", Vector2(0, -2)); var v: Dictionary = w.ents.view[e.id]
	p._cut(false); ok(v.state == "walk", "the first blow: %s" % v.state); await frames(6); p._cut(false); ok(v.state == "guard" and w.ents.turned.is_empty(), "the second raises it at once: %s" % v.state); var hp := e.hp
	await frames(4); ok(e.state == "guard" and v.act == Figures.BLOCK, "and for the host: %s, seen as %d" % [e.state, v.act]); var seen: float = v.hp; p._cut(false); ok(w.ents.turned == [e.id] and v.hp == seen, "it turns the third"); await frames(4); ok(e.hp == hp and e.owes, "for the host as well")
	ok(await until(func(): return v.state == "wind"), "he answers"); ok(await until(func(): return v.state == "open" and v.act == Figures.STAGGER), "then he is open"); hp = e.hp; p.pos = w.terrain.at(v.pos + Vector2(0, 2)); p._cut(false); await frames(4); ok(e.hp < hp, "and struck")
	s.ents.clear(); await frames(8); e = await foe(w, "raider", Vector2(0, -2)); v = w.ents.view[e.id]; e.again = 99.0; p._cut(true); ok(v.state == "stagger", "a slow one staggers at once"); await frames(4); ok(e.state == "stagger" and e.firm > s.time + 3.0, "and for the host: %s" % e.state)
	await until(func(): return e.state == "walk" and v.state == "walk"); p.pos = w.terrain.at(v.pos + Vector2(0, 2)); p._cut(true); await frames(3); ok(v.state != "stagger" and e.state != "stagger", "not again so soon, for neither: %s %s" % [v.state, e.state]); w.ents.parried(e.pos); ok(v.state == "stagger", "a parry does")
	s.ents.clear(); await frames(8); e = await foe(w, "champion", Vector2(0, -2.4)); v = w.ents.view[e.id]; p._cut(true); await frames(3); ok(v.state != "stagger" and e.state != "stagger" and e.hp < 1e6, "nor a champion at all"); w.ents.parried(e.pos); ok(v.state == "stagger", "but by a parry"); leave(w)
## Whoever crouches leaps aside in the picture in which you draw back, and the host puts them in the same place.
func test_fight_leap() -> void:
	var w := await arena(); var s: Sim = Net.sim; var p := w.player; var e: Sim.Ent = await foe(w, "raider", Vector2(0, -2)); var v: Dictionary = w.ents.view[e.id]
	ok(await until(func(): return v.auto and v.act == Figures.SNEAK), "he crouches"); p.control = true; p.pos = w.terrain.at(v.pos + Vector2(0, 2)); p.yaw = 0.0; await frames(2); var was: Vector2 = v.pos; p.lmb = true; p.lmb_t = 0.0; var t := 0.0
	while v.state != "aside" and t < 1.0: t += 1.0 / 60.0; await get_tree().process_frame
	ok(t < 0.27, "off he goes after %.2f s" % t); ok(v.has("leap"), "by your own eyes"); await frames(24); var far: float = v.pos.distance_to(p.p2()); ok(far > 3.7, "%.1f m from you when the blade could be down" % far); var worst := 0.0; var last: Vector2 = v.pos
	for i in 60: await get_tree().process_frame; worst = maxf(worst, v.pos.distance_to(last)); last = v.pos
	ok(worst < 0.4, "no jump on the way: %.2f m" % worst); ok(e.again > 2.0 and not v.auto and v.pos.distance_to(e.pos) < 1.5, "the host has it too: %.1f s, %.1f m apart" % [e.again, v.pos.distance_to(e.pos)]); ok(was.distance_to(e.pos) > 0.5, "moved"); p.lmb = false; leave(w)
