extends CrewScene
## The host's game stands still for a while. The guest is told that nobody answers, goes on walking, and the sign goes as soon as the host is back.
## On the clock of the wall, for it is ENet that must not give up: by itself it would after 5 s.

const REAL := true

func host(b) -> void:
	await b.wait_mark("ready"); await b.wait(0.5); OS.delay_msec(5500)
	for i in 65: if not b.kept("seen"): OS.delay_msec(100)   # a slow machine needs longer until the guest has seen it. No word comes through meanwhile, but a file does
	b.ok(b.sim.players.size() == 2, "nobody was lost"); await b.wait_mark("back")
func guest(b) -> void:
	var plate: Control = b.w.hud.silent; b.ok(not plate.visible, "nothing is said while all is well"); b.mark("ready"); await b.until(func(): return plate.visible, 10, "the sign"); b.ok(Net.quiet < 3.5, "after %.1f s" % Net.quiet)
	var at: Vector2 = b.w.player.p2(); b.key(KEY_S, true); await b.wait(0.8); b.key(KEY_S, false); b.ok(plate.visible and b.w.player.p2().distance_to(at) > 2.0, "walked %.1f m meanwhile" % b.w.player.p2().distance_to(at)); b.keep("seen", true)
	await b.until(func(): return not plate.visible, 10, "the host to be back"); b.ok(Net.quiet < 1.0, "it goes with the first word"); await b.wait(1.0); b.ok(not plate.visible, "for good"); b.mark("back")
