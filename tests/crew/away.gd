extends CrewScene
## The guest leaves, the garden goes on without them, and when they are back the page "While you were away" opens with what happened.

func host(b) -> void:
	var g: int = b.friend(); b.sim.raid_t = 1e9; b.mark("go"); await b.until(func(): return not b.sim.players.has(g), 20, "the guest to leave")
	b.sim.time += 3600.0; b.sim.happen("built", b.w.my_stat()[Rows.Crew.NAME], ["turret", 4]); b.sim.happen("raid_won"); b.keep("gone", true)
	await b.until(func(): return b.sim.players.size() == 2, 30, "the guest to come back"); await b.wait_mark("read")
func guest(b) -> void:
	await b.wait_mark("go"); var me: int = b.w.my_id; var old = b.multiplayer.multiplayer_peer; b.multiplayer.multiplayer_peer = null; old.close()
	await b.until(func(): return b.kept("gone") != null, 20, "the garden to go on"); Net.join(Net.joined); await b.until(func(): return b.w.my_id != me, 20, "the new world")
	await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "away", 30, "the page to open by itself"); var f = b.w.feature("away"); b.ok(f.data.built.get("turret") == 4 and f.data.raids[0] == 1 and f.data.time >= 3600.0, "what happened: %s" % [f.data])
	b.w.hud.close(); await b.wait(0.5); b.ok(b.w.hud.win == null and b.w.player.control, "read, closed, and on you go"); b.mark("read")
