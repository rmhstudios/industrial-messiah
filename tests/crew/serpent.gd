extends CrewScene
## Host and guest wake the crooked serpent with a horn and a seal, see it in the same place, the guest is struck where they stand, the host lays its head low,
## both have tamed it, and the host rides it away before the guest's eyes. Its health is made small, or the scene would take ten minutes.

const D := Data.SERPENT
func _put(b, at: Vector2) -> void: var p: Player = b.w.player; p.pos = b.w.terrain.at(at); p.vel = Vector3.ZERO
func _face(b, at: Vector2) -> void: var p: Player = b.w.player; var d := at - p.p2(); p.yaw = atan2(-d.x, -d.y); p.pitch = -0.1

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]; var f = b.w.feature("serpent"); var sp: Serpent = s.parts.serpent
	Stage.rich(s, 12, false); s.storage.seal = 1; s.gear["*"] = ["hooks"]; for who: Sim.P in s.players.values(): for i: String in D.gifts: s.parts.arms.gift(who, i)
	var mid := sp.middle(); _put(b, mid + Vector2(0, 3)); b.mark("come"); await b.wait_mark("here"); await b.until(func(): return p.p2().distance_to(mid) < 5.0 and s.players[b.w.my_id].p2().distance_to(mid) < 5.0, 5, "to stand there")
	# 1. woken by hand
	var t := Vector2i(floori(mid.x * 0.5), floori(mid.y * 0.5)); s.techs.thumpers = true; Net.send("build", ["thumper", t, 0]); await b.until(func(): return s.fac.of("thumper").size() == 1, 3, "the horn to be planted"); var horn: Factory.B = s.fac.of("thumper")[0]
	await b.until(func(): _face(b, horn.center()); return p.target.get("use", "") == "serpent_wake", 6, "to be asked to wake it"); b.key(KEY_E, true); await b.until(func(): return sp.awake(), 5, "it to wake"); b.key(KEY_E, false)
	b.ok(s.storage.get("seal", 0) == 0 and s.fac.of("thumper").is_empty(), "the seal and the horn are gone"); await b.until(func(): return f.act == "wake" and f.bar.visible, 2, "to see it, and its bar"); b.mark("woken")
	# 2. it strikes at the guest, who stands still
	await b.until(func(): return sp.act != "wake", 9, "it to be up"); await b.wait(0.3); sp._do("strike", q.p2(), g); b.mark("strike"); await b.until(func(): return Serpent.lies(sp.act, sp.since), 4, "its head to come down")
	b.ok(f.act == "strike", "the host sees it too"); await b.wait_mark("struck", 6)
	# 3. a blow on its head as it lies
	sp._do("strike", mid, g); var at := Serpent.head(mid, "strike", sp.gone, sp.to, sp.ring, 2.0); var away := (mid - at).normalized().orthogonal(); _put(b, at + away * 14.0); p.weapon = 1;
	await b.until(func(): return Serpent.lies("strike", sp.since) and sp.act == "strike", 5, "its head to lie there"); sp.share = 0.0004; var was := sp.share; await b.until(func():
		var h: Vector3 = f.nat.brow(); var o := Vector2(h.x, h.z); _face(b, o); if p.p2().distance_to(o) > 2.0: _put(b, p.p2().move_toward(o, 0.5))
		if int(b.t * 10.0) % 4 == 0: b.mouse(true)
		else: b.mouse(false)
		return sp.act == "lay" or sp.act != "strike", 6, "blows to land"); b.mouse(false)
	b.ok(sp.act == "lay", "it bows: %.4f of %.4f left, it does %s" % [sp.share, was, sp.act]); if sp.act != "lay": sp._bow()
	await b.until(func(): return f.act == "lay", 2, "to see it bow"); b.mark("bowed"); await b.wait(1.0)
	# 4. a hand on it
	_put(b, sp.to + (mid - sp.to).normalized() * 13.0); await b.until(func(): _face(b, sp.to); return p.target.get("use", "") == "serpent_tame", 6, "to be asked for a hand"); b.key(KEY_E, true); await b.until(func(): return sp.tamed, 6, "it to be tamed"); b.key(KEY_E, false)
	b.ok(s.parts.brood.folk.size() == 2, "it is theirs, both of them: %s" % [s.parts.brood.folk]); await b.until(func(): return f.act == "" and f.tamed, 2, "it to be gone")
	# 5. it answers the horn and carries
	_put(b, mid); await b.wait(0.5); s.parts.brood.horn(s.players[b.w.my_id], mid); await b.until(func(): return s.parts.brood.theirs("Host") != null, 10, "it to answer"); var e: Sim.Ent = s.parts.brood.theirs("Host"); b.ok(e.sub == "crooked", "the crooked one itself")
	await b.until(func(): return e.state == "circle" and b.w.ents.view.has(e.id), 10, "it to circle"); await b.until(func(): _put(b, e.pos + Vector2(cos(e.yaw), -sin(e.yaw)) * 14.0); _face(b, e.pos); return p.target.get("use", "") == "mount", 6, "to climb on"); await b.press(KEY_E); await b.until(func(): return p.worm == e.id and e.state == "ride", 3, "to sit on it")
	b.mark("rides"); var from := e.pos; await b.wait(5.0); b.ok(e.pos.distance_to(from) > 50.0, "%.0f m in 5 s" % e.pos.distance_to(from)); b.keep("at", e.pos); b.mark("rode"); await b.wait_mark("saw")

func guest(b) -> void:
	var f = b.w.feature("serpent"); await b.wait_mark("come"); var mid: Vector2 = Serpent.bed(b.w.terrain); _put(b, mid + Vector2(5, 2)); await b.wait(0.3); b.mark("here")
	await b.wait_mark("woken", 25); await b.until(func(): return f.act == "wake" and f.bar.visible, 2, "to see it wake"); _put(b, mid + Vector2(5, 2)); var hp: float = b.w.my_stat()[Rows.Crew.HP]
	await b.wait_mark("strike", 15); await b.until(func(): return f.act == "strike", 1, "to see it strike"); await b.until(func(): return b.w.my_stat()[Rows.Crew.HP] < hp - 10.0, 4, "the blow"); b.ok(b.w.my_stat()[Rows.Crew.HP] > 0.0, "it hurts, and does not fell: %.0f left" % b.w.my_stat()[Rows.Crew.HP]); b.mark("struck")
	_put(b, mid + Vector2(-5, 30)); await b.wait_mark("bowed", 25); await b.until(func(): return f.act == "lay", 2, "to see it bow"); await b.until(func(): return f.act == "" and f.tamed, 15, "it to be tamed")
	await b.wait_mark("rides", 40); var seen: Dictionary = b.w.ents.view.values().filter(func(e): return e.kind == "worm" and e.sub == "crooked")[0]; await b.until(func(): return b.w.feature("brood")._mm["head"][0][0].visible_instance_count + b.w.feature("brood")._mm["head_far"][0][0].visible_instance_count == 1, 2, "it to be drawn under its rider")
	await b.wait_mark("rode", 9); b.ok(seen.pos.distance_to(b.kept("at")) < 25.0, "seen where it is, %.1f m off" % seen.pos.distance_to(b.kept("at"))); b.mark("saw")
