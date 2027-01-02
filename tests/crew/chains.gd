extends CrewScene
## The guest drives a harvester and a house lays chains on it. It stands still on both machines however hard the guest pulls, until the host has felled the last who hold it.

func host(b) -> void:
	var g: int = b.friend(); var wr: Wrath = b.sim.parts.wrath; var h: Sim.Ent = b.sim.spawn("harvester", Data.erg_center(1)); h.maxhp = 1e9; h.hp = 1e9; h.hopper = 80.0; b.keep("id", h.id); b.mark("parked")
	await b.wait_mark("drives", 30); b.ok(b.sim.players[g].vehicle == h.id and h.chain == 0, "the guest drives")
	wr.parties = 1; wr.demands[1] = {what = "dig", id = h.id}; wr._set_out(1); var id: int = wr.bands.keys().back(); wr.bands[id].t = 0.0; wr._come(id, wr.bands[id]); for e: Sim.Ent in wr.of_band(id): e.pos = h.pos + Vector2(e.id % 3 * 2.0 - 2.0, -26.0).rotated(-h.yaw)   # ahead of it
	await b.until(func(): return h.chain == id, 20, "the chains"); var at: Vector2 = wr.bands[id].hold.at; b.keep("at", at); b.mark("chained")
	await b.until(func(): return b.w.ents.view[h.id].pos.distance_to(at) < 0.1, 3, "the harvester to be seen where it is held"); await b.wait_mark("pulled", 30)
	b.ok(h.chain == id and h.pos.distance_to(at) < 0.01 and not h.dig, "it stands: %.2f m" % h.pos.distance_to(at)); b.ok(b.w.ents.view[h.id].pos.distance_to(at) < 0.1, "and is seen to: %.2f m" % b.w.ents.view[h.id].pos.distance_to(at)); b.ok(b.w.feature("wrath").holds(h.id), "the host sees the chains")
	for e: Sim.Ent in wr.of_band(id): b.sim.fight.hurt_enemy(e, 1e9, 1)
	b.mark("felled"); await b.wait_mark("away", 30); await b.until(func(): return h.pos.distance_to(at) > 10.0 and b.w.ents.view[h.id].pos.distance_to(at) > 10.0, 5, "it to drive on"); b.ok(h.chain == 0 and h.hopper >= 80.0, "with its load")

func guest(b) -> void:
	var p: Player = b.w.player; var f: Feature = b.w.feature("wrath"); await b.wait_mark("parked"); var id: int = b.kept("id"); p.pos = b.w.terrain.at(Data.erg_center(1) + Vector2(5.5, 0)); await b.until(func(): return b.w.ents.view.has(id), 3, "the harvester to be seen"); await b.wait(0.3)
	await b.walk_to(b.w.ents.view[id].pos, 5.5); await b.press(KEY_E); await b.until(func(): return p.vehicle == id, 3, "the wheel"); b.key(KEY_W, true); await b.until(func(): return p.vspd > 3.0, 5, "it to drive"); b.mark("drives")
	await b.wait_mark("chained", 30); var at: Vector2 = b.kept("at"); await b.until(func(): return f.holds(id), 2, "the chains to be seen"); await b.wait(1.0); var far := [0.0]; var t0: float = b.t
	await b.until(func(): far[0] = maxf(far[0], p.vpos.distance_to(at)); return b.t - t0 > 3.0, 5, "3 s at full throttle"); b.ok(far[0] < 0.05 and p.vspd == 0.0, "it stands: %.2f m at most" % far[0]); b.ok("Chains" in b.w.hud.hint.text, "and says why: %s" % b.w.hud.hint.text); b.mark("pulled")
	await b.wait_mark("felled"); await b.until(func(): return p.vpos.distance_to(at) > 10.0, 10, "it to drive on"); b.ok(not f.holds(id) and not f.chained.has(id), "nothing holds it"); b.mark("away"); await b.wait(1.0); b.key(KEY_W, false)
