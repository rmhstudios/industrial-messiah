extends CrewScene
## Two chariots face to face on one track without a free place, somebody on a bench of each. One goes up and hangs there until the other has
## passed beneath it, then it comes down. Both see the same one over the same spot, with fire beneath it, and both sit where they sat.

const X := 17                ## tiles to either side
var _far := 0.0; var _apart := 0.0; var _bare := 0; var _n := 0
## A row of tiles with room for the track, and for a stop at either end.
func _row(s: Sim) -> int:
	for y in range(12, 60): if range(-X, X + 1).all(func(x): return s.fac.can_place("track", Vector2i(x, y)) == "") and [2 - X, X - 4].all(func(x): return s.fac.can_place("stop", Vector2i(x, y - 4), 1) == ""): return y
	return -1
func _up(b) -> int:
	for id: int in b.w.feature("chariots").list: if b.w.ents.view.get(id, {}).get("state", "") == "fly": return id
	return 0
func _high(b, id: int) -> float: return b.w.fac.rails.height(id, 0)

func host(b) -> void:
	var s: Sim = b.sim; var f = b.w.feature("chariots"); var c = s.parts.chariots; s.techs.merge({chariots = true}); for k in ["steel", "plate", "motor", "gear", "wire"]: s.storage[k] = 400
	var y := _row(s); if not b.ok(y > 0, "room for a track"): return
	b.w.guess.act("line", ["track", range(-X, X + 1).map(func(x): return [Vector2i(x, y), 1])])
	b.w.guess.act("build", ["beacon", Vector2i(0, y), 0]); for x in [2 - X, X - 4]: b.w.guess.act("build", ["stop", Vector2i(x, y - 4), 1])
	await b.until(func(): return c.stops.size() == 2 and s.fac.at(Vector2i(0, y)).type == "beacon", 3, "a lamp and two stops"); var ends: Array = c.stops.keys(); ends.sort_custom(func(i, j): return s.fac.all[i].pos.x < s.fac.all[j].pos.x)
	for i in 2: if b.ok(s.fac.rails.put(s.next_ent, 16 * i - 8, y, 1), "room for a chariot"): c._add(["Jehu", "Joram"][i], 1)
	await b.until(func(): return f.list.size() == 2 and f.list.keys().all(func(id): return b.w.ents.view.has(id)), 3, "two chariots"); b.mark("there"); await _climb(b, 0); await b.wait_mark("seated", 30)
	for i in 2: Net.send("chariot_orders", [c.list[i].id, [[ends[1 - i], 2, 60]]])
	await _watch(b)
func guest(b) -> void:
	await b.wait_mark("there", 30); var f = b.w.feature("chariots"); await b.until(func(): return f.list.size() == 2 and f.list.keys().all(func(id): return b.w.ents.view.has(id)), 5, "two chariots"); await b.wait(0.7); await _climb(b, 1); b.mark("seated"); await _watch(b)
func _climb(b, i: int) -> void:
	var f = b.w.feature("chariots"); var id: int = f.list.keys()[i]; var cart: Vector3 = f._car(id, 1).origin; await b.walk_to(Vector2(cart.x, cart.z + 2.8), 0.8); await b.look_at(cart + Vector3.UP * 0.8); await b.press(KEY_E); b.ok(b.w.player.on == id and b.w.player.seat < 2, "on a bench: %s" % [b.w.player.target.get("text", "")])
func _watch(b) -> void:
	var f = b.w.feature("chariots"); var p: Player = b.w.player; var g: int = b.friend(); await b.until(func(): return _up(b) != 0, 45, "one of them to go up"); var id: int = _up(b); b.mark("up %d" % id); await b.wait_mark("up %d" % id, 5); await b.wait(1.4)
	var ground: Callable = func(q: Vector3) -> float: return q.y - b.w.terrain.height(q.x, q.z)
	var who := p.on; b.ok(_high(b, id) > 5.0, "%.1f m up" % _high(b, id))
	b.ok((p.on == id) == (ground.call(p.pos) > 5.0) and (p.on == id) != (ground.call(b.w.ents.people[g].at) > 5.0), "who sits on it is up there, the other is not: %.1f and %.1f m" % [ground.call(p.pos), ground.call(b.w.ents.people[g].at)])
	await b.until(_seen.bind(b, id), 60, "it to come down")
	b.ok(_n > 30 and _apart < 2.0, "seen where the host has it: %.2f m off at most, %d frames" % [_apart, _n]); b.ok(_bare == 0, "with fire beneath it all the while"); b.ok(_far < 0.1 and p.on == who, "and sits where they sat: %.2f m" % _far)
	await b.wait(1.6); b.ok(_high(b, id) == 0.0 and not f._whirls[0].emitting and not f._whirls[1].emitting and f._was[id][0] != "fly", "down, and the fire is out")
	await b.until(func(): return f.list.keys().all(func(k): return f.speed(k) < 0.1 and b.w.ents.view[k].state != "wait"), 25, "both to arrive"); b.ok(ground.call(p.pos) < 3.0, "on the ground"); await b.press(KEY_E); b.ok(p.on == 0, "off at once")
## Looks once at the one in the air. Is it down?
func _seen(b, id: int) -> bool:
	var e: Dictionary = b.w.ents.view[id]; var f = b.w.feature("chariots"); var p: Player = b.w.player; if e.state != "fly" or _high(b, id) < 5.0: return e.state != "fly"
	var c: Vector3 = f._car(id, 0).origin; _apart = maxf(_apart, Vector2(c.x, c.z).distance_to(e.pos)); _n += 1; _bare += int(not f._whirls[0].emitting); _far = maxf(_far, p.pos.distance_to(f.seat(p.on, p.seat).origin)); return false
