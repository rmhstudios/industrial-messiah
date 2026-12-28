extends CrewScene
## Three plagues by four hands. The guest takes frogs off the streams and sets one on the host's head, the host carries the others over the edge. The guest heals the
## springs with bitter wood. The host lights seven lampstands in the darkness, and both see again.

const D := Data.PLAGUE
var toasts := []
func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _fog(b) -> float: return b.w.sky.env.fog_density

func host(b) -> void:
	var s: Sim = b.sim; var q: Plagues = s.parts.plagues; var p: Player = b.w.player; var me: int = b.w.my_id; var g: int = b.friend(); var f: Feature = b.w.feature("plagues"); Net.message.connect(_hear); s.rules.pranks = true; p.weapon = 0
	Stage.base(s); s.level = D.level; s.raid_t = 1e9; for x: Factory.B in s.fac.all.values(): s.emit.call("badd", [x.id, x.type, x.pos, x.rot, x.hp, x.recipe, x.filter], 0)
	await b.until(func(): return s.fac.nat.laden().size() >= Plagues.MANY, 20, "goods on the streams")
	var row: Array = s.fac.all.values().filter(func(x): return x.kind == "belt" and x.pos.x == 2 and x.pos.y in [10, 13, 16]); q.begin("frogs"); q.frogs = []; for x: Factory.B in row: q._frog(x.id, x.center())
	q._changed(); b.ok(q.frogs.size() == 3 and s.fac.hindered.size() == 3, "three frogs, and their streams stand"); b.mark("frogs")
	# one after the other into the guest's hands
	await b.wait_mark("took"); await b.until(func(): return q.frogs.filter(func(o): return o.by == g).size() == 1, 0.5, "the frog in the guest's hands"); b.ok(s.fac.hindered.size() == 2, "its stream moves again")
	await b.until(func(): return q.heads.has(me), 20, "a frog on your head"); await b.until(func(): return f.frogs.values().any(func(o): return o.head and o.by == me), 1, "to know it"); await b.until(func(): return "Guest set a frog upon the head of Host." in toasts, 1, "the line")
	await b.wait(0.7); b.ok(f.view._frogs.multimesh.visible_instance_count >= 1, "it is drawn"); b.mark("crowned")
	# the others over the edge
	for o: Dictionary in q.frogs.duplicate():
		await b.walk_to(Vector2(o.x, o.z) + Vector2(1.8, 0), 0.7); await b.look_at(f.frogs[o.i].pos); await b.until(func(): return p.target.get("use", "") == "frog", 2, "the prompt"); await b.press(KEY_E); await b.until(func(): return o.by == me, 0.5, "it in hand")
	b.ok(s.fac.hindered.is_empty() and f.hands(), "nothing stands any more"); var had := s.credits; toasts.clear(); p.pos = b.w.terrain.at(Vector2(Data.PLATEAU_R + 5.0, 0)); p.vel = Vector3.ZERO; await b.until(func(): return s.players[me].p2().length() > Data.PLATEAU_R, 2, "to be out there"); await b.press(KEY_E)
	await b.until(func(): return q.now.is_empty(), 2, "the end of it"); b.ok(s.credits == had and s.parts.games.wreaths.keys() == ["Host"], "a wreath, and no talents"); await b.until(func(): return toasts.any(func(x): return x == "The frogs are gone. Host wears a wreath"), 1, "the line, %s" % [toasts])
	# blood. The guest is taken from spring to spring
	await b.wait_mark("gone"); p.pos = b.w.terrain.at(b.STAND.host); p.vel = Vector3.ZERO; q.begin("blood"); q.now.wood = {Guest = 30}; await b.until(func(): return f.here("blood") and f.view._red > 0.2, 5, "the river to turn red"); b.mark("blood")
	for i in 3: await b.wait_mark("cast", 15); await b.until(func(): return q.now.is_empty() or q.now.springs[i][2], 1, "spring %d" % i)
	await b.until(func(): return q.now.is_empty() and not s.foul and not f.here("blood"), 2, "healed waters"); await b.until(func(): return f.view._red == 0.0, 6, "a clear river"); await b.wait_mark("clear", 15)
	# darkness
	q.begin("darkness"); await b.until(func(): return _fog(b) > 0.3, 5, "it to be dark"); await b.wait_mark("dark"); s.fac.sat = 1.0; var n := 0
	for i in 60:
		var t := Vector2i(-14 + i % 15, 21 + 2 * (i / 15)); if n == D.darkness.stands: break
		if s.fac.can_place("lampstand", t) == "": var x := s.fac.add("lampstand", t, 0); s.emit.call("badd", [x.id, x.type, x.pos, x.rot, x.hp, "", ""], 0); n += 1
	b.ok(n == D.darkness.stands, "seven lampstands"); await b.until(func(): return q.now.is_empty(), 3, "light"); await b.until(func(): return _fog(b) < 0.01, 5, "to see again"); await b.wait_mark("light")

func guest(b) -> void:
	var p: Player = b.w.player; var f: Feature = b.w.feature("plagues"); var h: int = b.friend(); Net.message.connect(_hear); p.weapon = 0
	await b.wait_mark("frogs", 40); await b.until(func(): return f.here("frogs") and f.frogs.size() == 3, 3, "three frogs"); await b.wait(0.8); b.ok(f.view._frogs.multimesh.visible_instance_count == 3, "all of them drawn"); var i: int = 0
	for k: int in f.frogs: if i == 0 or f.frogs[k].pos.distance_to(p.pos) < f.frogs[i].pos.distance_to(p.pos): i = k
	var at: int = f.frogs[i].at; await b.walk_to(f.frogs[i].pos + Vector3(-1.8, 0, 0), 0.7); await b.look_at(f.frogs[i].pos); await b.until(func(): return p.target.get("id", 0) == i, 2, "the prompt"); b.ok(p.target.text == "Take the frog", p.target.text)
	await b.press(KEY_E); var t0: float = b.t; await b.until(func(): return f.hands(), 0.1, "it in your hands"); b.ok(p.armful == Figures.ARMFUL or b.t - t0 < 0.05, "held in both arms"); b.mark("took"); await b.until(func(): return not f._stand.has(at), 1, "its stream to move")
	await b.press(KEY_Q); await b.wait(0.3); b.ok(p.weapon == 0 and f.hands(), "no blade with a frog in hand")
	var a: Dictionary = b.w.ents.people[h]; await b.walk_to(a.at + (p.pos - a.at).normalized() * 1.6, 0.6); await b.look_at(a.at + Vector3.UP * 1.3); await b.until(func(): return p.target.get("use", "") == "head", 2, "the prompt"); b.ok(p.target.text == "Set a frog on Host's head", p.target.text)
	await b.press(KEY_E); await b.until(func(): return not f.hands(), 0.1, "empty hands"); await b.until(func(): return f.frogs.values().any(func(o): return o.head and o.by == h), 1, "it on the head"); await b.until(func(): return "Guest set a frog upon the head of Host." in toasts, 1, "the line"); await b.wait_mark("crowned")
	await b.until(func(): return toasts.any(func(x): return x == "The frogs are gone. Host wears a wreath"), 40, "the frogs to be gone"); var gs: Feature = b.w.feature("games"); await b.until(func(): return gs.crowns.ids == [h], 3, "to know who wears the wreath"); b.ok(not f.here("frogs") and f._stand.is_empty(), "no stream stands"); b.mark("gone"); await b.until(func(): return gs.crowns._all[0][0].visible_instance_count == 1, 4, "the wreath on them, once they are back")
	# blood
	await b.wait_mark("blood", 15); b.ok(f.wood() == 30, "wood for three springs: %d" % f.wood()); await b.until(func(): return f.view._red > 0.2, 5, "the river to turn red"); var l: Array = f.seen.springs.duplicate(true)
	for k in 3:
		var c := Vector2(l[k][0], l[k][1]); p.pos = b.w.terrain.at(c); p.pos.y = maxf(p.pos.y, b.w.terrain.level - 0.5); p.vel = Vector3.ZERO; await b.until(func(): return p.target.get("use", "") == "cast" and p.target.id == k, 4, "the prompt at spring %d" % k); await b.wait(0.4)
		await b.press(KEY_E); await b.until(func(): return f.seen.is_empty() or not f.here("blood") or f.healed(k), 0.1, "it to be healed at once"); b.mark("cast"); await b.wait(0.4)
	await b.until(func(): return not f.here("blood") and toasts.any(func(x): return x == "The waters are healed. Guest wears a wreath"), 3, "healed waters"); await b.until(func(): return f.view._red == 0.0, 6, "a clear river"); p.pos = b.w.terrain.at(b.STAND.guest); p.vel = Vector3.ZERO; b.mark("clear")
	# darkness
	await b.until(func(): return _fog(b) > 0.3, 8, "it to be dark"); b.mark("dark"); await b.until(func(): return b.w.fac.count.get("lampstand", 0) == D.darkness.stands, 5, "seven lampstands"); await b.until(func(): return not f.here("darkness"), 3, "light"); await b.until(func(): return _fog(b) < 0.01, 5, "to see again"); b.mark("light")
