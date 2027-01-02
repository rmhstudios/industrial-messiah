extends CrewScene
## Both draw their swords, the host challenges, the guest answers by raising the blade, and strikes until one yields. Both see the same bars.

func _duel(b) -> Feature: return b.w.feature("duel")
func _draw(b) -> void:
	Settings.put("blades", true); b.w.player.weapon = 1; await b.wait(0.6)
func _face(b) -> void: var a: Dictionary = b.w.ents.people[b.friend()]; await b.look_at(a.at + Vector3.UP * 1.2)

func host(b) -> void:
	await _draw(b); await _face(b); await b.until(func(): return b.w.player.target.get("use", "") == "duel", 10, "the challenge to be had")
	b.key(KEY_E, true); await b.wait(Data.DUEL.hold + 0.4); b.key(KEY_E, false)
	await b.until(func(): return _duel(b).mine().get("phase", "") == "fight", 15, "the duel to begin")
	var got := 0
	while _duel(b).mine().get("phase", "") == "fight" and got < 20:
		await _face(b); await b.click(); await b.wait(1.1); got += 1
	await b.until(func(): return _duel(b).mine().is_empty(), 12, "the duel to be over"); b.ok(b.w.stat(b.w.my_id)[Rows.Crew.HP] >= Data.PLAYER_HP - 0.5, "it cost the host nothing"); b.mark("over"); await b.wait_mark("done", 20)

func guest(b) -> void:
	await _draw(b); await b.until(func(): return _duel(b).offers.has(b.w.my_id), 25, "the offer"); await _face(b)
	b.ok(b.w.player.target.get("text", "").contains("meet"), "the line says who asks"); b.mouse(true, MOUSE_BUTTON_RIGHT)
	await b.until(func(): return not _duel(b).mine().is_empty(), 10, "the answer to be taken"); b.mouse(false, MOUSE_BUTTON_RIGHT)
	await b.until(func(): return _duel(b).mine().get("phase", "") == "kneel", 40, "to yield"); await b.wait(0.2); b.ok(b.w.player.bound, "the guest kneels")
	await b.until(func(): return _duel(b).mine().is_empty() and not b.w.player.bound, 12, "to stand again"); b.ok(b.w.stat(b.w.my_id)[Rows.Crew.HP] >= Data.PLAYER_HP - 0.5 and not b.w.player.dead, "and is as well as before")
	await b.wait_mark("over", 30); b.mark("done")
