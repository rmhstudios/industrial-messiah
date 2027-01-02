extends CrewScene
## Both kneel after the horn and see each other in one ring of light. Then the guest calls the sword on a raider with a real key: the host sees it fall, and he is gone for both.

func _f(b) -> Feature: return b.w.feature("prayer")
func _kneel(b) -> void:
	await b.until(func(): return _f(b).open > 0.0, 15, "the horn"); b.key(KEY_ALT, true); await b.until(func(): return _f(b).praying() == 2, 12, "both to kneel"); await b.until(func(): return _f(b)._groups.size() == 1 and _f(b)._groups[0].n == 2, 5, "one ring of light round both")
	await b.until(func(): return _f(b).blessed() and _f(b).who.size() == 2, 15, "both to be heard"); b.key(KEY_ALT, false); b.ok(absf(_f(b).might() - 1.13) < 0.001, "stronger by the same: %.2f" % _f(b).might())
func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); s.raid_t = 1e9; s.storage.refined = 0; s.parts.dev.still = true; b.w.player.pos = b.w.terrain.at(Vector2(6, 16)); await b.wait_mark("here")
	s.raid = {house = 0, state = "warn", t = 45.0, ang = 0.0, budget = 5.0, n = 0, band = 1, style = "plain", lost = 0, helped = -1}; await _kneel(b); await b.wait_mark("prayed")
	var at: Vector2 = s.players[g].p2(); var e := s.spawn("enemy", at + Vector2(0, 9), "raider"); e.house = 0; e.maxhp = 90.0; e.hp = 90.0; e.state = "stagger"; e.t = -1e6; b.keep("him", e.id); b.mark("there")
	await b.until(func(): return not _f(b)._fall.is_empty(), 25, "to see the sword of the guest"); b.ok(_f(b)._fall[0].id == e.id and not _f(b)._fall[0].mine, "over him"); await b.until(func(): return not s.ents.has(e.id), 5, "him to fall"); b.ok(s.storage.refined == 0 and s.parts.prayer.gift.size() == 1, "it cost nothing, once"); await b.wait_mark("done")
func guest(b) -> void:
	b.w.player.pos = b.w.terrain.at(Vector2(8, 16)); await b.wait(0.8); b.mark("here"); await _kneel(b); b.mark("prayed"); await b.wait_mark("there"); var id: int = b.kept("him"); await b.until(func(): return b.w.ents.view.has(id), 8, "to see him")
	b.w.player.weapon = 1; await b.wait(0.4); await b.look_at(b.w.terrain.at(b.w.ents.view[id].pos) + Vector3.UP); await b.until(func(): return _f(b).aimed().get("id", 0) == id, 8, "to aim at him"); b.ok("free" in _f(b).tip(), "a gift: %s" % _f(b).tip())
	await b.press(KEY_F7); b.ok(_f(b)._fall.size() == 1, "at once"); await b.until(func(): return not b.w.ents.view.has(id), 5, "him to be gone"); b.ok(_f(b).ready_in > 20.0, "and it rests: %.0f s" % _f(b).ready_in); b.mark("done"); await b.wait(0.5)
