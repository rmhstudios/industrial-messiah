extends CrewScene
## The two raise a ladder and climb to the clouds. What the guest builds up there works for both, lightning fills the rod on both machines, a stream
## pours over the edge into a chest in the garden, and the guest leaps home before the host's eyes.

func _climb(b, x: Factory.B, up: bool) -> void:
	var c := x.center() if up else Data.skyward(x.center()); b.put_at(c + Vector2(Factory.DIRS[x.rot]) * (3.8 if up else 1.2)); await b.until(func(): return b.w.player.target.get("use", "") == "ascend", 3, "the ladder"); await b.press(KEY_E)
	await b.until(func(): return Data.above(b.w.player.pos.x) == up, 3, "to be at its other end")
func _add(b, type: String, t: Vector2i, rot := 0) -> Factory.B: var n: Factory.B = b.sim.fac.add(type, t, rot); b.sim.emit.call("badd", [n.id, n.type, n.pos, n.rot, n.hp, "", ""], 0); return n

func host(b) -> void:
	var s: Sim = b.sim; Stage.rich(s, 13, false); s.techs.ladder = true; var f: Feature = b.w.feature("clouds"); var t := Vector2i.MAX
	for i in 1500: var q := Vector2i(8, 8) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); if t == Vector2i.MAX and s.fac.can_place("jacob", q) == "": t = q
	s.request(1, "build", ["jacob", t, 0]); var x := s.fac.at(t); if not b.ok(x and x.kind == "jacob", "a ladder is raised"): return
	b.keep("ladder", t); b.mark("raised"); await _climb(b, x, true); await b.wait(0.4); b.ok(f.above and not b.w.tv.visible and b.w.player.view.inside() and f._heads.has(x.id), "the garden is out of sight, the head of the ladder is there")
	await b.until(func(): return Data.above(b.w.ents.people[b.friend()].at.x), 10, "to see the guest up there"); var there: Vector3 = b.w.ents.people[b.friend()].at; b.ok(absf(there.y - s.terrain.height(there.x, there.z)) < 0.3, "the guest stands on the cloud")
	await b.wait_mark("built", 15); var pot := s.fac.at(b.kept("pot")); b.ok(pot != null and pot.type == "pot" and s.fac.of("rod").size() == 1, "their pot and rod stand")
	var l := s.terrain.nat.islands(); var e := Factory.tile(Vector3(l[0].x, 0, l[0].z)); while s.terrain.nat.cloud(e + Vector2i(1, 0)): e += Vector2i(1, 0)
	var chest := _add(b, "crate", Data.loft(e + Vector2i(1, 0))); var into := _add(b, "belt1", e - Vector2i(1, 0)); _add(b, "belt1", e); b.keep("edge", e); s.fac.nat.put_belt(into.id, Data.IDX.onyx, 0.0)
	await b.until(func(): return chest.inv.get("onyx", 0) == 1, 15, "the onyx to land in the chest below"); b.mark("poured")
	await b.wait_mark("leapt", 20); await b.until(func(): return not Data.above(b.w.ents.people[b.friend()].at.x), 5, "to see the guest gone from the clouds"); await _climb(b, x, false); await b.wait(0.4); b.ok(not f.above and b.w.tv.visible, "and back in the garden")

func guest(b) -> void:
	var p: Player = b.w.player; var f: Feature = b.w.feature("clouds"); await b.wait_mark("raised", 15); var t: Vector2i = b.kept("ladder"); await b.until(func(): return b.w.fac.at(t) != null, 5, "the ladder to be seen"); await b.wait(1.0); await _climb(b, b.w.fac.at(t), true)
	var spot := Vector2i.MAX; for v in b.w.terrain.ores: var q := Factory.tile(Vector3(v.pos.x, 0, v.pos.y)) - Vector2i.ONE; if spot == Vector2i.MAX and Data.above(v.pos.x) and b.w.fac.can_place("pot", q) == "": spot = q
	b.put_at((Vector2(spot) + Vector2(1, 4)) * Data.TILE); await b.wait(0.3); b.w.guess.act("build", ["pot", spot, 0]); b.keep("pot", spot); var r := spot + Vector2i(0, 2)
	for i in 40: if b.w.fac.can_place("rod", r) != "": r = spot + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i + 5.0))
	b.w.guess.act("build", ["rod", r, 0]); await b.until(func(): return b.w.fac.at(spot) and b.w.fac.at(spot).id < Guess.TEMP and b.w.fac.at(r) and b.w.fac.at(r).id < Guess.TEMP, 5, "a pot and a rod"); b.mark("built")
	await b.until(func(): return f._full.has(b.w.fac.at(r).id), Data.CLOUD.bolt + 3.0, "lightning to fill the rod"); await b.wait_mark("poured", 20); var last: Factory.B = b.w.fac.at(b.kept("edge")); b.ok(last and f.word(last) == "Pours into: Treasure chest", "what catches it stands behind the stream's name: " + (f.word(last) if last else "none"))
	var l: PackedVector3Array = b.w.terrain.nat.islands(); var hp: float = b.w.my_stat()[Rows.Crew.PEER]; b.put_at(Vector2(l[0].x, l[0].z + l[0].y + 6.0)); p.grounded = false; await b.until(func(): return not Data.above(p.pos.x), 12, "to fall out of the clouds"); b.mark("leapt")
	b.ok(p.pos.y > b.w.terrain.height(p.pos.x, p.pos.z) + 40.0, "high over the garden"); await b.until(func(): return p.grounded or p.swims, 20, "the ground"); b.ok(b.w.my_stat()[Rows.Crew.PEER] >= hp and not p.dead, "unhurt")
