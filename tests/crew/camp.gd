extends CrewScene
## Both break one camp of squatters: they see it stand and hear how many hold it, the guest cuts the banner, and it falls in both games.

func _camp(b) -> Dictionary: return b.w.feature("strongholds").camps.get(0, {})
func _at(b) -> Vector2: var c := _camp(b); return Vector2(c.at.x, c.at.z)
func _go(b, off: Vector2) -> void: b.w.player.pos = b.w.terrain.at(_at(b) + off); b.w.player.vel = Vector3.ZERO
func _fall(b, c: Dictionary) -> void: await b.until(func(): return c.broken and c.fall >= 1.6, 8, "the banner to fall")

func host(b) -> void:
	var s: Sim = b.sim; s.raid_t = 0.0   # over `never` nobody would hold anything
	await b.until(func(): return not _camp(b).is_empty(), 8, "the camps"); var c := _camp(b); _go(b, Vector2(-2.0, 1.0))
	var foes := func() -> Array: return s.ents.values().filter(func(e): return e.kind == "enemy")
	await b.until(func(): return foes.call().size() > 0, 8, "the garrison"); await b.wait_mark("counted", 20)
	for e in foes.call(): s.ents.erase(e.id)
	for h in s.parts.strongholds.list: if h.q.id == 0: h.left = []; h.inside = []
	b.mark("felled"); await _fall(b, c); b.ok(s.parts.strongholds.list[0].broken, "the host has it broken"); b.ok(b.w.fac.holder(_at(b) + Vector2(10, 0)) == "", "its ground is free"); b.mark("seen"); await b.wait_mark("done", 20)

func guest(b) -> void:
	await b.until(func(): return not _camp(b).is_empty(), 15, "the camps"); var c := _camp(b); _go(b, Vector2(2.2, 0.0)); await b.wait(0.5)
	b.ok(b.w.fac.holder(_at(b) + Vector2(10, 0)) == "Squatters hold this ground", "the ground is held for the guest, too")
	await b.look_at(c.at + Vector3.UP * 1.6); await b.until(func(): return b.w.player.target.get("text", "").contains("still hold"), 8, "how many hold it"); b.mark("counted")
	await b.wait_mark("felled", 20); await b.look_at(c.at + Vector3.UP * 1.6); await b.until(func(): return b.w.player.target.get("use", "") == "banner", 8, "the banner to be had")
	b.key(KEY_E, true); await b.wait(1.2); b.ok(b.w.feature("strongholds")._ring.visible, "the ring fills"); await b.wait(Data.HELD.hold - 0.6); b.key(KEY_E, false)
	await _fall(b, c); b.ok(b.w.fac.holder(_at(b) + Vector2(10, 0)) == "", "its ground is free"); await b.wait_mark("seen", 20); b.mark("done")
