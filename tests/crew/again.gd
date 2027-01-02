extends CrewScene
## The guest's game goes silent, as after a crash, and joins again while the host still believes in the old one. They get their place back, and look as before.

var LOOK := Look.any(7)
func host(b) -> void:
	var g: int = b.friend(); await b.until(func(): return b.sim.players[g].guise == LOOK, 5, "the guest to look like nobody else"); b.sim.gear["Guest"] = ["shield"]; b.mark("go"); await b.until(func(): return b.sim.players.size() == 2 and b.friend() != g, 20, "the guest to come back"); var p: Sim.P = b.sim.players[b.friend()]
	b.ok(p.name == "Guest" and b.sim.economy.has_gear(p, "shield"), "the same name and gear: %s" % p.name); b.ok(not b.sim.players.has(g) and not Net.ready_peers.has(g), "the old connection is gone")
	await b.until(func(): return b.w.ents.people.has(b.friend()) and not b.w.ents.people.has(g), 5, "the new one to be seen, and only that"); await b.until(func(): return p.guise == LOOK and b.w.looks.get(p.peer) == LOOK, 10, "them to look as before"); await b.wait_mark("back")
func guest(b) -> void:
	Settings.profile.look = Look.to_text(LOOK); Net.send("look", [LOOK]); await b.wait_mark("go"); var me: int = b.w.my_id; var old = b.multiplayer.multiplayer_peer; b.multiplayer.multiplayer_peer = null; await b.wait(3.0)   # nobody says goodbye
	Net.join(Net.joined); await b.until(func(): return b.w.my_id != me, 20, "the new world"); b.ok(b.w.my_stat()[Rows.Crew.NAME] == "Guest" and b.w.has_gear("shield"), "called %s" % b.w.my_stat()[Rows.Crew.NAME]); b.mark("back"); await b.wait(0.2); old.close()
