extends CrewScene
## The same beginning with each of the other three: both see the same acts in the same place, a blow of his hurts the guest and the guest's blade hurts him.

const Court := preload("res://tests/crew/court.gd")

func host(b) -> void:
	var s: Sim = b.sim; Settings.put("scenes", false); s.raid_t = Data.WRATH.never - 10.0; var g: int = b.friend(); s.parts.dev.god[b.w.my_id] = true
	await b.wait(1.0)
	for id: String in ["agag", "nimrod", "tubal"]:
		b.t = 0.0; s.parts.dev.god.erase(g); var f: Captains.Fight = await Court.open_host(b, id)
		await Court.blow_host(b, f, false); await Court.hurt_host(b, f)
		# out of the court, and he sits again
		s.parts.dev.still = false; s.parts.dev.god[g] = true; b.mark("out"); Court.put(b, b.w.terrain.at(Vector2(0, 14))); await b.until(func(): return not s.parts.captains.fights.has(id), 15, "%s to sit again" % id)

func guest(b) -> void:
	Settings.put("scenes", false)
	for i in 3:
		b.t = 0.0; var id := await Court.open_guest(b); await Court.blow_guest(b, id); await Court.hurt_guest(b, id)
		await b.wait_mark("out"); Court.put(b, b.w.terrain.at(Vector2(2, 14)))
