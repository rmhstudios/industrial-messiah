extends CrewScene
## Both come before Og's keep and walk in through the gate, a chamber wakes, the guest fells one keeper with the blade and the host the other, and the inner gate opens for both.

const O := "og"
static func world(b, map: Vector2) -> Vector3: var q: Vector2 = Keeps.frame(b.w.terrain, O) * map; return Vector3(q.x, Keeps.floor_y(b.w.terrain, O), q.y)
static func put(b, at: Vector3) -> void: b.w.player.pos = at; b.w.player.vel = Vector3.ZERO
## Does a body come from one side of a gate to the other?
static func passes(b, letter: String) -> bool:
	var d: Array = Keeps.pairs(O, letter)[0]; var across := Vector2(0, 2.0) if d[1] else Vector2(2.0, 0)
	var k := KeepWalls.of(b.w.terrain, O); var from := world(b, d[0] - across) + Vector3.UP * 0.1; var to := world(b, d[0] + across) + Vector3.UP * 0.1
	return k != null and k.slide(from, to - from).distance_to(to) < 0.5
static func flags(b) -> int: return b.w.feature("keep").flags(O)
## Stand before the gate, outside, and walk through it.
static func walk_in(b, side: float) -> void:
	var g: Vector2 = Keeps.pairs(O, "G")[0][0]; var i: Vector2 = Keeps.pairs(O, "I")[0][0]; var d: Array = Keeps.pairs(O, "G")[0]
	var into := Vector2(0, signf(i.y - g.y)) if d[1] else Vector2(signf(i.x - g.x), 0); var off := Vector2(into.y, -into.x) * side
	put(b, world(b, g - into * 5.0 + off)); await b.wait(1.5); await b.until(func(): return not Scene.running() and b.w.player.control, 30, "the scene at the gate to end")
	await b.walk_to(world(b, g + into * 4.0 + off), 1.2, 20)
static func keeper(_b, i: int) -> Array: return KeepRules.plan(O).keepers[i]
static func free_tile(n: int, by: Vector2i) -> Vector2i:
	var p := KeepRules.plan(O); var best := by; var far := INF
	for t: Vector2i in p.of:
		var d := absf(Vector2(t - by).length() - 2.0); if p.of[t] == n and "123456789,.".contains(Keeps.at(O, t.x, t.y)) and d < far: far = d; best = t
	return best
## Strike whoever that is until they are gone, coming up to them again each time.
static func fell(b, id: int) -> void:
	Settings.put("blades", true); b.w.player.weapon = 1; var n := 0
	while b.w.ents.view.has(id) and n < 14:
		var e: Dictionary = b.w.ents.view[id]; var at := Vector3(e.pos.x, Keeps.floor_y(b.w.terrain, O), e.pos.y); var from: Vector3 = b.w.player.pos - at; from.y = 0
		if from.length() > 2.4 or from.length() < 0.8: put(b, at + (from.normalized() if from.length() > 0.1 else Vector3.BACK) * 1.8)
		await b.look_at(at + Vector3.UP * 1.3); b.mouse(true, MOUSE_BUTTON_LEFT); await b.wait(0.9); b.mouse(false, MOUSE_BUTTON_LEFT); await b.wait(0.7); n += 1
	await b.wait(1.8); b.ok(not b.w.ents.view.has(id), "the keeper fell to the blade in %d strokes" % n)

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); s.raid_t = Data.WRATH.never - 10.0; s.parts.dev.god[b.w.my_id] = true; s.parts.dev.god[g] = true
	await b.until(func(): return flags(b) & 1 != 0, 10, "the keep to stand"); b.mark("stands")
	await walk_in(b, -0.8); await b.wait_mark("in", 45)
	var k = s.parts.keep.list[Keeps.IDS.find(O)]; var a := keeper(b, 0)
	b.ok(not passes(b, "I"), "the inner gate is shut at first")
	put(b, world(b, Keeps.spot(free_tile(a[0], a[1]).x, free_tile(a[0], a[1]).y)))
	await b.until(func(): return k.keeper.has(a[0]), 10, "a chamber to wake")
	var e: Sim.Ent = s.ents[k.keeper[a[0]]]; e.hp = 60.0; b.ok(e.sub == "champion" and s.parts.wrath.of_band(k.band[a[0]]).size() <= KeepRules.share(0, O, a[0], 2), "the keeper is a champion, and nobody more came than live there: %s, %d" % [e.sub, s.parts.wrath.of_band(k.band[a[0]]).size()]); b.keep("keeper", [e.id, a[0], a[1]]); b.mark("woke"); put(b, world(b, Keeps.pairs(O, "G")[0][0]))
	await b.wait_mark("felled", 45); await b.wait(1.0); await b.until(func(): return k.bars != 0, 5, "a bar to fall"); b.ok(not passes(b, "I"), "one bar holds it still")
	var c := keeper(b, 1); var t := free_tile(c[0], c[1]); put(b, world(b, Keeps.spot(t.x, t.y)))
	await b.until(func(): return k.keeper.has(c[0]), 10, "the other chamber to wake")
	var f: Sim.Ent = s.ents[k.keeper[c[0]]]; f.hp = 60.0; await b.until(func(): return b.w.ents.view.has(f.id), 5, "the second keeper to be seen"); await fell(b, f.id)
	await b.until(func(): return flags(b) & 6 == 6, 5, "both bars"); await b.wait(1.0)
	b.ok(passes(b, "I") and b.w.feature("keep").props(O).leaf_open(), "the inner gate is open for the host"); b.mark("open"); await b.wait_mark("seen", 20)

func guest(b) -> void:
	await b.wait_mark("stands", 20); await b.until(func(): return flags(b) & 1 != 0, 10, "the keep to stand")
	b.ok(KeepWalls.of(b.w.terrain, O) != null, "the guest has the walls"); await walk_in(b, 0.8); b.ok(true, "walked through the gate"); b.mark("in")
	await b.wait_mark("woke", 30); var q: Array = b.kept("keeper"); var t := free_tile(q[1], q[2])
	put(b, world(b, Keeps.spot(t.x, t.y))); await b.until(func(): return b.w.ents.view.has(q[0]), 8, "the keeper to be seen")
	await b.until(func(): return b.w.feature("keep").rows[O][2] & 1 << q[1] != 0, 5, "the word that the chamber is awake"); await fell(b, q[0]); put(b, world(b, Keeps.pairs(O, "G")[0][0])); b.mark("felled")
	await b.wait_mark("open", 45); await b.wait(1.0)
	b.ok(flags(b) & 6 == 6 and passes(b, "I") and b.w.feature("keep").props(O).leaf_open(), "the inner gate is open for the guest"); b.mark("seen")
