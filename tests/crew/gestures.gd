extends CrewScene
## The guest waves and sits down with the real keys, the host sees both and nothing in their hands. Then the host sits, and who comes back finds them sitting.

func _choose(b, k: Key) -> void: b.key(KEY_9, true); await b.wait(0.2); await b.press(k); b.key(KEY_9, false)
func _seen(b, id: int) -> int: return b.w.ents.people.get(id, {}).get("only", 0)
func host(b) -> void:
	var g: int = b.friend(); b.w.player.weapon = 1
	b.mark("look"); await b.until(func(): return _seen(b, g) == Figures.WAVE, 5, "the guest to wave"); b.ok(b.w.ents.people[g].anim == Figures.IDLE and b.sim.players[g].only == Figures.WAVE, "standing, and the host's rules have it")
	await b.until(func(): return _seen(b, g) == 0, 5, "the wave to end"); b.mark("waved")
	await b.until(func(): return _seen(b, g) == Figures.REST, 5, "the guest to sit"); await b.wait(3.0); b.ok(_seen(b, g) == Figures.REST, "they stay sitting")
	await b.until(func(): return b.w.player.grounded, 5, "the ground"); b.w.player.tools.make_mime(Figures.REST); b.ok(b.w.player.tools.mime == Figures.REST, "the host sits too"); b.mark("sat")
	await b.until(func(): return b.friend() not in [0, g], 30, "the guest to come back"); await b.wait_mark("seen", 30)
func guest(b) -> void:
	var h: int = b.friend(); var p: Player = b.w.player; p.weapon = 1
	await b.wait_mark("look"); await b.until(func(): return p.grounded, 5, "the ground"); await _choose(b, KEY_1); b.ok(p.tools.mime == Figures.WAVE and p.tools.tool() == 0, "your own at once: %d" % p.tools.mime)
	await b.wait_mark("waved"); await _choose(b, KEY_6); b.ok(p.tools.mime == Figures.REST, "down")
	await b.wait_mark("sat"); await b.until(func(): return _seen(b, h) == Figures.REST, 5, "the host to sit")
	var me: int = b.w.my_id; var old = b.multiplayer.multiplayer_peer; b.multiplayer.multiplayer_peer = null; await b.wait(3.0)
	Net.join(Net._joined); await b.until(func(): return b.w.my_id != me, 20, "the new world"); await b.until(func(): return _seen(b, b.friend()) == Figures.REST, 10, "the host, sitting still"); b.mark("seen"); await b.wait(0.2); old.close()
