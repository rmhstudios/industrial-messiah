extends CrewScene
## A banner lies at the host's feet. They take it up, the guest sees who bears it and strikes them down with real clicks, and both agree that the guest has it.

func _f(b) -> Feature: return b.w.feature("bearer")
func _draw(b) -> void:
	Settings.put("blades", true); b.w.player.weapon = 1; await b.wait(0.6)
func _face(b) -> void: var a: Dictionary = b.w.ents.people[b.friend()]; await b.look_at(a.at + Vector3.UP * 1.2)

func host(b) -> void:
	await _draw(b); await b.wait_mark("drawn", 30); var s: Sim = b.sim; await b.until(func(): return s.parts.duel.wants(b.friend()), 10, "their blades to be known")
	s.parts.bearer.lay(1, b.w.player.p2()); await b.until(func(): return b.w.player.target.get("use", "") == "bearer", 10, "the banner to be had")
	b.key(KEY_E, true); await b.wait(Data.BEARER.hold + 0.4); b.key(KEY_E, false); await b.until(func(): return _f(b).who() == b.w.my_id, 8, "to bear it"); b.ok(_f(b).line().contains("bears the banner"), "the line: " + _f(b).line()); b.mark("borne")
	await b.until(func(): return _f(b).who() == b.friend(), 40, "to be struck down"); b.ok(s.parts.bearer.who == b.friend(), "the guest has it on the sim"); b.ok(b.w.stat(b.w.my_id)[Rows.Crew.HP] >= Data.PLAYER_HP - 0.5, "it cost the host nothing"); await b.wait_mark("done", 20)

func guest(b) -> void:
	await _draw(b); b.mark("drawn"); await b.wait_mark("borne", 40); await b.until(func(): return _f(b).who() == b.friend(), 8, "to see who bears it")
	b.ok(_f(b).line().contains("House of"), "the line: " + _f(b).line()); b.ok(_f(b).marks().size() == 1, "and a mark over them")
	var got := 0
	while _f(b).who() != b.w.my_id and got < 20:
		await _face(b); await b.click(); await b.wait(1.1); got += 1
	await b.until(func(): return _f(b).who() == b.w.my_id, 8, "to bear it now"); b.ok(_f(b).marks().is_empty(), "no mark over oneself"); b.mark("done")
