extends CrewScene
## The guest falls in Og's court and wakes at home: the gate stays shut to them while the host is in there, and opens when nobody is left.

const Court := preload("res://tests/crew/court.gd")
static func shut(b) -> bool: return b.w.feature("keep").flags("og") & 8 != 0

func host(b) -> void:
	var s: Sim = b.sim; Settings.put("scenes", false); s.raid_t = Data.WRATH.never - 10.0; var g: int = b.friend(); s.parts.dev.god[b.w.my_id] = true
	await b.wait(1.0); var f: Captains.Fight = await Court.open_host(b, "og"); s.parts.dev.still = true; var p: Sim.P = s.players[g]
	s.harm.hurt_player(p, 1e6, f.e.pos); b.mark("die"); await b.wait_mark("home", 60); s.parts.dev.still = false; await b.wait(2.0)
	b.ok(s.parts.captains.fights.has("og") and s.parts.keep.list[0].shut, "he is awake and the gate shut while the host is in the court"); b.mark("shut"); await b.wait_mark("tried", 30)
	s.parts.dev.god.erase(b.w.my_id); s.harm.hurt_player(s.players[b.w.my_id], 1e6, f.e.pos)
	await b.until(func(): return not s.parts.captains.fights.has("og") and not s.parts.keep.list[0].shut, 20, "the gate to open and him to sit"); b.mark("open"); await b.wait_mark("seen")

func guest(b) -> void:
	Settings.put("scenes", false); await Court.open_guest(b)
	await b.wait_mark("die", 40); await b.until(func(): return b.w.player.dead, 10, "to fall"); await b.until(func(): return b.w.player.target.get("use", "") == "wake", 12, "the prompt to wake"); await b.press(KEY_E); await b.until(func(): return not b.w.player.dead, 12, "to wake")
	await b.wait(1.0); b.ok(Keeps.here(b.w.terrain, b.w.player.p2()) == "", "wakes outside the keep, at %s" % b.w.player.p2()); b.mark("home")
	await b.wait_mark("shut"); b.ok(shut(b), "the guest is told the gate is shut"); var d: Array = Keeps.pairs("og", "I")[0]; var across := Vector2(0, 2.0) if d[1] else Vector2(2.0, 0)
	var k := KeepWalls.of(b.w.terrain, "og"); var from := Court.world(b, "og", Keeps.frame(b.w.terrain, "og") * (d[0] - across)) + Vector3.UP * 0.1; var to := Court.world(b, "og", Keeps.frame(b.w.terrain, "og") * (d[0] + across)) + Vector3.UP * 0.1
	b.ok(k.slide(from, to - from).distance_to(to) > 1.0, "and cannot pass it"); b.mark("tried")
	await b.wait_mark("open", 40); await b.until(func(): return not shut(b), 5, "to be told the gate is open"); b.ok(k.slide(from, to - from).distance_to(to) < 0.5, "and passes"); await b.until(func(): return Court.seen(b, "og").get("act", "sit") == "sit", 10, "him to be seen sitting or gone"); b.ok(true, "he sits or is gone"); b.mark("seen")
