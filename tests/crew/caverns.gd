extends CrewScene
## The two dig a shaft together, climb down and share what is there: rock the guest cuts is gone for the host, a pillar the guest sets holds, rock without
## one comes down on both machines, and a hoist lifts what a stream brings it.

const AT := Vector2i(-4, 12)
func _strike(b, on_: Callable, sec: float, what: String) -> void: b.w.player.weapon = 2; b.mouse(true); await b.until(on_, sec, what); b.mouse(false)
## Straight ahead from a wall of the hall: the way to it, and the first tiles of rock behind it.
static func wall(b, o: Vector2i, d: Vector2i) -> Vector2i:
	var t := o; while b.w.terrain.nat.hollow(t): t += d
	return t
static func mid(t: Vector2i) -> Vector2: return (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE
func _face(b, to: Vector2) -> void: var d: Vector2 = to - b.w.player.p2(); b.w.player.yaw = atan2(-d.x, -d.y); b.w.player.body_yaw = b.w.player.yaw; b.w.player.pitch = -0.1

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var nat: NativeTerrain = s.terrain.nat; var f: Feature = b.w.feature("caverns"); Stage.rich(s, 9, false); s.gear = {}; s.mods_changed()
	s.request(1, "build", ["shaft", AT, 0]); await b.wait_mark("sees", 10); var x := s.fac.at(AT); if not b.ok(x and x.kind == "shaft", "a shaft is marked out"): return
	x.recipe = str(Data.CAVERN.shaft - 16); s.construction.update(x); b.put_at(x.center() + Vector2(0, 3.0)); await b.wait(0.3); _face(b, x.center()); b.mark("dig"); await _strike(b, func(): return Caverns.open(x), 20, "the shaft to be through")
	@warning_ignore("integer_division")
	b.ok(nat.hollow(Data.other_end(AT)), "%d tiles dug below it" % (nat.dug().size() / 2)); await b.until(func(): return p.target.get("use", "") == "climb", 3, "the ladder"); await b.press(KEY_E); await b.until(func(): return Data.below(p.pos.x), 3, "to be below"); b.mark("below")
	await b.until(func(): return Data.below(b.w.ents.people[b.friend()].at.x), 10, "to see the guest below"); b.ok(f.below and not b.w.tv.visible and p.view.inside(), "the garden is out of sight"); await b.until(func(): return s.players[1].inside, 1.5, "the sun to be out of reach")   # Sim looks once a second
	var there: Vector3 = b.w.ents.people[b.friend()].at; b.ok(absf(there.y - s.terrain.height(there.x, there.z)) < 0.3, "the guest stands on the floor"); await b.wait_mark("cut", 30); var t: Vector2i = b.kept("tile"); b.ok(nat.hollow(t) and s.parts.caverns.dug.has(t), "what the guest cut is gone here: %s" % t)
	await b.wait_mark("held", 10); b.ok(s.fac.at(b.kept("pillar")) != null, "their pillar stands"); await b.until(func(): return s.parts.caverns.dug.get(t) == INF, 3, "the rock to rest on it"); var far: Vector2i = b.kept("far"); s.parts.caverns._cut([far]); s.parts.caverns.dug[far] = 2.0; b.mark("falls"); await b.until(func(): return nat.solid(far), 5, "loose rock to fall"); b.ok(nat.hollow(t), "not where a pillar holds"); await b.wait_mark("fell", 5)
	var h: Array = b.kept("hoist"); var up := s.fac.at(Data.other_end(h[0])); if not b.ok(up and up.kind == "hoist", "a hoist has two ends"): return
	var low := s.fac.at(h[0]); var into := s.fac.add("belt1", low.pos - Factory.DIRS[low.rot], low.rot); s.emit.call("badd", [into.id, into.type, into.pos, into.rot, into.hp, "", ""], 0); var out := s.fac.add("crate", up.pos + Factory.DIRS[up.rot], 0); s.emit.call("badd", [out.id, out.type, out.pos, out.rot, out.hp, "", ""], 0)
	into.item = "onyx"; await b.until(func(): return s.fac.nat.fetch(out.id, Data.IDX.onyx, 1) > 0, 15, "the onyx to come up"); b.mark("lifted")
	await b.wait_mark("up", 15); b.ok(not Data.below(b.w.ents.people[b.friend()].at.x), "the guest is above again")

func guest(b) -> void:
	var p: Player = b.w.player; var nat: NativeTerrain = b.w.terrain.nat; await b.until(func(): return b.w.fac.at(AT) != null, 10, "the shaft to be seen"); b.mark("sees"); await b.wait_mark("dig", 10); var x: Factory.B = b.w.fac.at(AT)
	b.put_at(x.center() + Vector2(0, -3.0)); await b.wait(0.2); _face(b, x.center()); await _strike(b, func(): return Caverns.open(x), 20, "the shaft to be through"); await b.wait_mark("below", 10); await b.until(func(): return p.target.get("use", "") == "climb", 3, "the ladder"); await b.press(KEY_E); await b.until(func(): return Data.below(p.pos.x), 3, "to be below")
	var o := Data.other_end(AT); var t := wall(b, o, Vector2i(1, 0)); b.put_at(mid(t) - Vector2(2.2, 0)); await b.wait(0.3); _face(b, mid(t)); await _strike(b, func(): return nat.hollow(t), 12, "a tile to be cut"); await b.wait(0.4); b.ok(nat.hollow(t), "it stays cut: %s" % t); b.keep("tile", t); b.mark("cut"); var from := p.p2(); await b.walk_to(mid(t), 0.6, 5); b.ok(p.p2().distance_to(from) > 1.0, "one walks into it")
	var q := t - Vector2i(1, 0); p.pos = b.w.terrain.at(mid(q) - Vector2(3, 0)); b.w.guess.act("build", ["pillar", q, 0]); await b.until(func(): return b.w.fac.at(q) != null, 3, "a pillar"); b.keep("pillar", q)
	var h := o; for i in 60:
		h = o + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i + 6.0)); if b.w.fac.can_place("hoist", h) == "" and b.w.fac.can_place("belt1", h - Vector2i(1, 0)) == "": break
	b.w.guess.act("build", ["hoist", h, 0]); await b.until(func(): return b.w.fac.at(Data.other_end(h)) != null, 3, "both ends of a hoist"); b.keep("hoist", [h])
	var far := wall(b, o, Vector2i(0, 1)); while nat.firm(far) or nat.hollow(far) or mid(far).distance_to(mid(o)) < Data.CAVERN.hold + 4.0: far.y += 1
	b.keep("far", far); b.mark("held"); await b.wait_mark("falls", 10); await b.until(func(): return nat.hollow(far), 3, "the host's tile"); await b.until(func(): return nat.solid(far), 6, "it to fall in"); b.mark("fell")
	await b.wait_mark("lifted", 30); b.put_at(mid(o) + Vector2(1, 1.6)); await b.until(func(): return p.target.get("use", "") == "climb", 3, "the ladder"); await b.press(KEY_E); await b.until(func(): return not Data.below(p.pos.x), 3, "to be above"); await b.wait(0.6); b.ok(b.w.tv.visible, "the garden is back"); b.mark("up")
