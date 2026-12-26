extends CrewScene
## The guest's game goes silent, as after a crash, and joins again while the host still believes in the old one. They get their place back.

func host(b) -> void:
	var g: int = b.friend(); b.sim.gear["Guest"] = ["shield"]; b.mark("go"); await b.until(func(): return b.sim.players.size() == 2 and b.friend() != g, 20, "the guest to come back"); var p: Sim.P = b.sim.players[b.friend()]
	b.ok(p.name == "Guest" and b.sim.has_gear(p, "shield"), "the same name and gear: %s" % p.name); b.ok(not b.sim.players.has(g) and not Net.ready_peers.has(g), "the old connection is gone")
	await b.until(func(): return b.w.ents.people.has(b.friend()) and not b.w.ents.people.has(g), 5, "the new one to be seen, and only that"); await b.wait_mark("back")
func guest(b) -> void:
	await b.wait_mark("go"); var me: int = b.w.my_id; var old = b.multiplayer.multiplayer_peer; b.multiplayer.multiplayer_peer = null; await b.wait(3.0)   # nobody says goodbye
	Net.join(Net._joined); await b.until(func(): return b.w.my_id != me, 20, "the new world"); b.ok(b.w.my_stat()[1] == "Guest" and b.w.has_gear("shield"), "called %s" % b.w.my_stat()[1]); b.mark("back"); await b.wait(0.2); old.close()
