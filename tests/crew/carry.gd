extends CrewScene
## The host carries the guest, throws them into a stream and sells them to the Tower of Babel. Then two against one, and what frees somebody at once.
## Tiles: a stream from (-9, 8) with two bends to a parting at (4, 11). To the left a treasure chest, to the right a burrow and the Tower.

const FROM := Vector2i(-9, 8); const PART := Vector2i(4, 11); const MAST := Vector2i(-16, 14); const LOAD := {plate = 7}
const FAST := 16.0   ## m/s no body is faster than. Only for frames so long that 1.5 m are too little
var _last := Vector3.INF; var _at := 0.0; var most := 0.0; var far := 0.0; var toasts := []

func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _said(what: String) -> bool: return toasts.any(func(q): return what in q)
## Called every frame: how far somebody was drawn from where they were a frame ago, as a share of what is allowed.
func _jump(b, at: Vector3) -> void:
	if _last.is_finite(): most = maxf(most, at.distance_to(_last) / maxf(1.5, FAST * (b.t - _at)))
	_last = at; _at = b.t
## How far the carried one is drawn from the shoulder. Both on this machine.
func _off(b, by: int, who: int) -> void: var q: Dictionary = b.w.ents.people[who]; if q.on == -by: far = maxf(far, q.at.distance_to(b.w.ents.seat_at(-by, 0, who).origin))
func _face(b, at: Vector3) -> void: var p: Player = b.w.player; var d := at - p.pos; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.15
func _offers(b, who: int) -> bool: var q: Dictionary = b.w.player.target; return q.get("use", "") == "lift" and q.id == who
## Up to somebody who stands there, until the prompt offers to carry them.
func _reach(b, g: int, limit := 6.0) -> void:
	var p: Player = b.w.player; await b.until(func(): _face(b, b.w.ents.people[g].at); b.key(KEY_W, p.pos.distance_to(b.w.ents.people[g].at) > 1.7); return _offers(b, g), limit, "the prompt to carry the guest"); b.key(KEY_W, false)
func _put(b, at: Vector2) -> void: var p: Player = b.w.player; p.pos = b.w.terrain.at(at); p.vel = Vector3.ZERO
static func _mid(t: Vector2i) -> Vector2: return (Vector2(t) + Vector2(0.5, 0.5)) * Data.TILE

func host(b) -> void:
	var g: int = b.friend(); var p: Player = b.w.player; var s: Sim = b.sim; var q: Sim.P = s.players[g]; var me: int = b.w.my_id; var people: Dictionary = b.w.ents.people; Net.message.connect(_hear)
	s.rules.pranks = true; Stage.rich(s, 9, false); q.pack = LOAD.duplicate(); p.weapon = 0
	var way := []; for x in range(-9, 0): way.append(["belt1", Vector2i(x, 8), 0])
	for y in range(8, 11): way.append(["belt1", Vector2i(0, y), 1])
	for x in 4: way.append(["belt1", Vector2i(x, 11), 0])
	way += [["splitter", PART, 0], ["belt1", Vector2i(4, 10), 3], ["belt1", Vector2i(4, 9), 3], ["crate", Vector2i(4, 7), 0], ["tunnel", Vector2i(4, 12), 1], ["tunnel", Vector2i(4, 17), 1], ["belt1", Vector2i(4, 18), 1], ["belt1", Vector2i(4, 19), 1], ["seller", Vector2i(3, 20), 0], ["mast", MAST, 0]]
	for x: Array in way: s.request(me, "build", x)
	b.ok(way.all(func(x): return s.fac.at(x[1]) != null and s.fac.at(x[1]).type == x[0]), "a stream, a chest, a Tower and a mast"); await b.wait_mark("ready")
	# 1. up and along
	var face := func() -> void: _face(b, people[g].at)
	await _reach(b, g); b.ok(p.target.text == "Carry Guest", p.target.text); await b.press(KEY_E); await b.wait(0.05); b.ok(people[g].on == -me and people[g].act == Figures.CARRIED, "on the shoulder at once")
	await b.until(func(): return q.on == -me, 1, "the rules to agree"); await b.wait(0.4); p.yaw = PI * 0.5; b.key(KEY_W, true); await b.wait(0.3); var from := p.p2(); var t0: float = b.t; await b.until(func(): _off(b, me, g); return p.p2().distance_to(from) > 10.0, 6, "10 m with the guest"); b.key(KEY_W, false)
	var pace: float = p.p2().distance_to(from) / (b.t - t0); b.ok(pace > 2.0 and pace <= 3.3, "slowly: %.2f m/s" % pace); b.ok(far < 1.0, "the guest is on the shoulder: %.2f m off at most" % far); b.mark("walked")
	# 2. they break free
	await b.until(func(): return q.on == 0 and people[g].on == 0, 5, "the guest to break free"); t0 = b.t; await b.press(KEY_E); b.ok(q.on == 0, "not again at once"); var asked := [false]; await b.until(func(): face.call(); asked[0] = asked[0] or _offers(b, g); return b.t - t0 > 5.6, 8, "the rest"); b.ok(not asked[0], "nobody offers to carry them while they rest"); await _reach(b, g, 2.0)
	# 3. into the stream. Here and below the row of pranks begins anew, or the longer rests would make this a long scene
	s.parts.carry.row.clear(); b.mark("come"); var start := _mid(FROM); await b.walk_to(start - Vector2(5, 0), 0.8); await b.wait_mark("here"); await _reach(b, g); await b.press(KEY_E); await b.until(func(): return q.on == -me, 1, "the guest on the shoulder"); await b.wait(0.4)
	b.ok(p.target.get("use", "") == "set_down" and b.w.hud.hint.text == "{hit} throw", "the keys for both are on the screen: %s" % b.w.hud.hint.text); _put(b, start - Vector2(5, 0)); await b.look_at(b.w.terrain.at(start)); p.yaw = -PI * 0.5; await b.wait(0.3); var had := s.credits; toasts.clear(); b.mark("off"); await b.click(); b.ok(q.on == 0 and people[g].on == 0, "off they go")
	await b.until(func(): _jump(b, people[g].at); return people[g].act == Figures.FLOAT and not b.w.ents.over.has(g), 6, "the guest to float")
	# 4. sold
	await b.until(func(): _jump(b, people[g].at); return s.parts.carry.gone.has(g), 20, "the sale"); b.ok(most <= 1.0, "nobody jumps: %.2f of what is allowed" % most); b.ok(s.credits == had + Data.CARRY.silver, "twenty pieces of silver"); b.ok(_said("And Host sold Guest"), "both names: %s" % [toasts]); await b.wait(0.1); b.ok(s.parts.carry.gone.has(g) and b.w.ents.over.get(g, [0]).is_empty(), "nobody sees whom the Tower has")
	await b.wait_mark("down"); b.ok(q.pack == LOAD and q.hp == Data.PLAYER_HP and q.pos.distance_to(b.w.terrain.at(_mid(MAST))) < 12.0, "beside the mast with all they had: %s, %.0f, %.1f m" % [q.pack, q.hp, q.pos.distance_to(b.w.terrain.at(_mid(MAST)))])
	# 5. by themselves: once to the chest, once to the Tower, which paid a moment ago
	b.mark("seen"); had = s.credits; await b.wait_mark("spat", 40); b.ok(s.credits == had and not s.parts.carry.gone.has(g), "no silver twice")
	# 6. two against one. The second is nobody's game, only somebody in the world
	s.parts.carry.row.clear(); var bo := s.join(3, "Bo"); bo.fair = true; var alive := func() -> void: bo.stamp = b.t + 1.0
	b.get_tree().process_frame.connect(alive); _put(b, Vector2(-12, 0)); bo.pos = b.w.terrain.at(Vector2(-15, 0)); b.mark("again"); await b.wait_mark("here")
	toasts.clear(); var n: Array = await _relay(b, g, bo); b.ok(n[0] >= 2 and n[1] >= 2, "in turn: the host %d times, Bo %d times" % [n[0], n[1]]); b.ok(n[2] == 0, "after 8 s nobody lifts them, and nobody is offered to"); b.ok(_said("Host picked up Guest") and _said("Bo picked up Guest"), "who did it: %s" % [toasts])
	b.get_tree().process_frame.disconnect(alive); s.leave(3); b.mark("enough"); await b.wait_mark("free")
	# 7. what ends it at once
	b.mark("last"); await b.wait_mark("here"); await _reach(b, g, 9.0); s.rules.pranks = false; await b.wait(0.7); face.call(); await b.wait(0.1); b.ok(not _offers(b, g), "no pranks, no prompt"); s.rules.pranks = true; await b.until(func(): face.call(); return _offers(b, g), 2, "the prompt again")
	await b.press(KEY_E); await b.until(func(): return q.on == -me, 1, "the guest up"); await b.wait(0.5); s.harm.take_hit(s.players[me], 5.0, Vector2.ZERO, true, ""); await b.until(func(): return q.on == 0 and people[g].on == 0 and p.hands(), 1, "both to stand after a blow"); b.mark("hit"); await b.wait_mark("done")

## The host by the keys, Bo by the rules, one after the other, as fast as they can. Goes on for 3 s after the end of it.
## [lifts by the host, by Bo, lifts and prompts after the 8 s]
func _relay(b, g: int, bo: Sim.P) -> Array:
	var p: Player = b.w.player; var s: Sim = b.sim; var q: Sim.P = s.players[g]; var me: int = b.w.my_id; var from := -1.0; var had := 0.0; var was := 0; var n := [0, 0, 0]; var stop: float = b.t + 25.0
	while from < 0.0 or s.time - from < 11.0:
		await b.get_tree().process_frame; _face(b, b.w.ents.people[g].at); var over := from >= 0.0 and s.time - from > 8.3
		if b.t > stop: b.fail("two against one is not over"); return n
		if q.on != was:
			was = q.on; had = s.time
			if q.on == -me: n[0] += 1
			elif q.on == -3: n[1] += 1
			if from < 0.0: from = s.time
			if over and q.on: n[2] += 1
		if q.on:
			if s.time - had < 0.5: continue
			if q.on == -me: await b.click(); continue
			var to: Vector3 = p.pos + (q.pos - p.pos).slide(Vector3.UP).normalized() * 1.4 - q.pos; s.request(3, "throw", [q.pos, Vector3(to.x, 0, to.z) / 0.82 + Vector3.UP * 6.0]); continue
		var free: bool = s.time - had > 0.4 and q.anim & 31 != Figures.TUMBLE and not b.w.ents.over.has(g); var mine: bool = n[0] <= n[1]
		b.key(KEY_W, free and mine and p.pos.distance_to(q.pos) > 1.7)
		if not free: continue
		if over and _offers(b, g): n[2] += 1
		if over or not mine: bo.pos = q.pos; s.request(3, "lift", [g])
		elif _offers(b, g): await b.press(KEY_E)
	return n

func guest(b) -> void:
	var p: Player = b.w.player; var me: int = b.w.my_id; Net.message.connect(_hear); var f: Feature = b.w.feature("carry"); p.weapon = 0; b.mark("ready"); var h: int = b.friend(); var people: Dictionary = b.w.ents.people
	await b.until(func(): return b.w.fac.at(MAST) != null, 5, "the stream to be built")
	await b.until(func(): return p.on == -h, 20, "a shoulder"); await b.wait(0.4); await b.until(func(): _off(b, h, me); return b.heard("walked"), 10, "the way"); await b.wait_mark("walked"); b.ok(far < 1.0, "on the shoulder: %.2f m off at most" % far); b.ok(people[me].act == Figures.CARRIED, "and you see yourself hang there, not stand: %d" % people[me].act); b.ok(p.anim == Figures.CARRIED and "Host" in p.target.get("text", ""), "who has you: %s" % p.target.get("text", ""))
	for i in 5: await b.press(KEY_SPACE)
	b.ok(p.on == -h, "five kicks hold"); b.key(KEY_SPACE, true); b.ok(p.on == 0, "the sixth frees in the same frame"); b.key(KEY_SPACE, false); await b.wait(0.5); b.ok(p.on == 0 and p.hands(), "and stays so")
	await b.wait_mark("come"); await b.walk_to(_mid(FROM) - Vector2(3.4, 0), 1.0); b.mark("here"); await b.wait_mark("off"); toasts.clear(); _last = p.pos; _at = b.t
	await b.until(func(): _jump(b, p.pos); return f.drift != null, 4, "the water"); b.ok(p.manner == Figures.FLOAT, "afloat"); var x0 := p.pos.x; b.ok(x0 > -18.0 and x0 < 0.0, "in the first stretch: x %.1f" % x0); await b.until(func(): _jump(b, p.pos); return p.pos.x > 1.5, 8, "the bends"); p.yaw = PI
	var under := [false]; await b.until(func(): _jump(b, p.pos); under[0] = under[0] or f.drift and f.drift.under; return f._shop != 0, 12, "the Tower"); b.ok(under[0], "through the burrow"); b.ok(most <= 1.0, "without a jump: %.2f of what is allowed" % most); var t0: float = b.t
	await b.until(func(): return p.tumbling, 6, "the sky"); var up: float = p.pos.y - b.w.terrain.height(p.pos.x, p.pos.z); b.ok(b.t - t0 > 2.8 and b.t - t0 < 4.0 and up > 45.0 and p.p2().distance_to(_mid(MAST)) < 3.0, "%.1f s later %.0f m above the mast" % [b.t - t0, up]); b.ok(_said("And Host sold Guest"), "both names here too: %s" % [toasts])
	await b.until(func(): return p.grounded and not p.tumbling and p.hands(), 7, "the ground"); b.ok(p.p2().distance_to(_mid(MAST)) < 9.0 and b.w.my_stat()[Rows.Crew.PACK] == LOAD, "beside it, on your own feet"); b.mark("down"); await b.wait_mark("seen")
	for way in [[0.0, "left"], [PI, "right"]]:
		_put(b, _mid(Vector2i(1, 11))); p.pos.y += 0.4; await b.wait(0.3); b.key(KEY_ALT, true); await b.until(func(): return f.drift != null, 2, "to lie down"); b.key(KEY_ALT, false); p.yaw = way[0]; t0 = b.t; await b.until(func(): return f.drift == null and f._shop == 0 and not f.busy(), 12, "the end on the " + way[1])
		var goal := Vector2(10, 16) if way[1] == "left" else Vector2(10, 44); b.ok(not f.gone.has(me) and p.on == 0 and p.p2().distance_to(goal) < 9.0 and b.w.fac.at(Factory.tile(p.pos)) == null, "%s: spat out beside it, %s" % [way[1], p.p2() - goal])
	b.mark("spat"); await b.wait_mark("again"); _put(b, Vector2(-13.4, 0)); await b.wait(0.4); b.mark("here")
	await b.until(func(): return p.on < 0, 10, "the first of the two"); t0 = b.t; var held := [b.t]; await b.until(func(): held[0] = b.t if p.on < 0 or p.tumbling else held[0]; return b.heard("enough"), 25, "the end of it"); await b.wait_mark("enough")
	b.ok(held[0] - t0 > 6.0 and held[0] - t0 < 9.8, "%.1f s in their hands and in the air" % (held[0] - t0)); b.ok(p.hands(), "free")
	await b.walk_to(p.p2() + Vector2(0, 5), 1.0); b.mark("free"); await b.wait_mark("last"); var at: Vector3 = people[h].at; await b.walk_to(Vector2(at.x, at.z) + Vector2(1.5, 0), 1.0); b.mark("here")
	await b.until(func(): return p.on == -h, 20, "a last time"); await b.until(func(): return p.on == 0, 6, "the blow"); await b.wait_mark("hit"); await b.wait(0.5); b.ok(p.on == 0 and p.hands(), "on your feet"); at = p.pos; await b.walk_to(p.p2() + Vector2(0, 3), 1.0); b.ok(p.pos.distance_to(at) > 1.5, "and they walk"); b.mark("done")
