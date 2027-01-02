extends "res://tests/crew/chariots.gd"
## A chariot that nobody drives goes by its orders between two stops. The guest rides on its cart to the other end and back, both see them on
## the bench. The host takes the reins there, is off at once and lets go again: it goes on by itself. Then it meets the guest on the track.

func host(b) -> void:
	Net.message.connect(_hear); var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var f = b.w.feature("chariots"); var c = s.parts.chariots; s.techs.merge({chariots = true}); for k in ["steel", "plate", "motor", "gear"]: s.storage[k] = 400
	s.credits = 50000.0; var y := _ends(s); if not b.ok(y > 0, "room for a track"): return
	b.w.guess.act("line", ["track", range(-X, X + 1).map(func(x): return [Vector2i(x, y), 1])]); for x in [2 - X, X - 4]: b.w.guess.act("build", ["stop", Vector2i(x, y - 4), 1])
	await b.until(func(): return c.stops.size() == 2 and f.stops.size() == 2, 3, "two stops with names"); var ends: Array = c.stops.keys(); ends.sort_custom(func(i, j): return s.fac.all[i].pos.x < s.fac.all[j].pos.x)
	p.pos = b.w.terrain.at(s.fac.all[ends[0]].center() + Vector2(0, 14)); await b.wait(0.3); Net.send("chariot_buy", [ends[0]]); await b.until(func(): return _id(b) != 0 and b.w.ents.view.has(_id(b)), 3, "the chariot"); var id := _id(b); Net.send("chariot_cart", [id, 1])
	await b.until(func(): return c.list[0].carts == 2, 3, "two carts"); b.mark("bought"); await b.wait_mark("seated", 40); Net.send("chariot_orders", [id, [[ends[1], 2, 5], [ends[0], 2, 5]]])
	await b.until(func(): return _speed(b) > 1.0, 6, "it to go"); await _ride(b, g); b.ok(c.list[0].there and c.list[0].at == 0, "at the stop of its orders")
	await b.until(func(): return _speed(b) > 1.0, 10, "it to go back"); await _ride(b, g); b.ok(c.list[0].there and c.list[0].at == 1, "and at the other one"); b.mark("there")
	# the reins, between two of its orders
	var e: Dictionary = b.w.ents.view[id]; p.pos = b.w.terrain.at(e.pos + Vector2(0, 3.0)); await b.look_at(b.w.terrain.at(e.pos) + Vector3.UP); await b.press(KEY_E); if not b.ok(p.on == id and p.seat == 8, "at the reins at once"): return
	var t0: float = b.t; b.key(KEY_W, true); await b.until(func(): return b.w.fac.rails.row(id)[1] > 1.0, 3, "it to go by hand"); b.ok(b.t - t0 < 0.7, "over 1 m/s after %.2f s, on this machine" % (b.t - t0)); b.key(KEY_W, false); await b.press(KEY_E); b.ok(p.on == 0, "off at once")
	await b.until(func(): return driver_(c, id) == 0 and _speed(b) > 2.0, 25, "it to go on by itself"); await b.until(func(): return c.list[0].there, 30, "it to arrive"); b.ok(true, "it arrived"); b.mark("arrived")
	await b.wait_mark("thrown", 45); await b.until(func(): return _said("The chariot did not stop for Guest") == 1, 3, "the word to everybody"); b.ok(s.players[g].hp == Data.PLAYER_HP, "it cost no health")
func driver_(c, id: int) -> int: var p = c.driver(c.of(id)); return p.peer if p else 0
## A row of tiles with room for the track, and for a stop at either end.
func _ends(s: Sim) -> int:
	for y in range(12, 60): if range(-X, X + 1).all(func(x): return s.fac.can_place("track", Vector2i(x, y)) == "") and [2 - X, X - 4].all(func(x): return s.fac.can_place("stop", Vector2i(x, y - 4), 1) == ""): return y
	return -1
## From one end to the other: whoever sits there is seen on the bench all the while.
func _ride(b, who: int) -> void:
	var n := [0]; await b.until(func(): n[0] += 1; _far = maxf(_far, _off(b, who)); return _speed(b) < 0.05 and n[0] > 30, 25, "it to arrive at the other end"); b.ok(_far < 1.0, "on the bench the whole way: %.2f m off at most" % _far)

func guest(b) -> void:
	Net.message.connect(_hear); var p: Player = b.w.player; var f = b.w.feature("chariots"); await b.wait_mark("bought", 30); await b.until(func(): return _id(b) != 0 and b.w.ents.view.get(_id(b), {}).get("house", 0) == 2 and f.list[_id(b)].name != "", 5, "the chariot"); await b.wait(0.7); var id := _id(b); var e: Dictionary = b.w.ents.view[id]
	var cart: Vector3 = f._car(id, 1).origin; await b.walk_to(Vector2(cart.x, cart.z + 2.8), 0.8, 20); await b.look_at(cart + Vector3.UP * 0.8); await b.press(KEY_E); b.ok(p.on == id and p.seat < 4, "on the bench at once"); b.mark("seated"); await b.until(func(): return _speed(b) > 1.0, 8, "it to go"); var t0: float = b.t; await _ride(b, b.w.my_id); var way: float = b.t - t0
	await b.until(func(): return _speed(b) > 1.0, 10, "it to go back"); t0 = b.t; await _ride(b, b.w.my_id); way += b.t - t0; b.ok(way > 10.0 and p.on == id, "%.1f s on the way" % way)
	await b.wait_mark("there", 5); await b.press(KEY_E); b.ok(p.on == 0, "off at once"); await b.until(func(): return p.grounded, 3, "ground under the feet"); var from := p.p2(); await b.walk_to(from + Vector2(0, 7.0), 1.0, 10); b.ok(p.p2().distance_to(from) > 5.0, "and walks off")
	# in its way, where it is fast
	await b.wait_mark("arrived", 60); var y: float = f._car(id, 0).origin.z; await b.walk_to(Vector2(0, y + 3.0), 1.0, 20); await b.until(func(): return absf(e.pos.x) > 16.0, 20, "it to be away"); await b.walk_to(Vector2(0, y), 0.35, 10); await b.until(func(): return p.tumbling, 40, "the chariot")
	var base := p.pos.y; var high := [0.0]; t0 = b.t; await b.until(func(): high[0] = maxf(high[0], p.pos.y - base); return p.grounded and not p.tumbling, 6, "ground"); b.ok(high[0] > 1.0 and absf(p.pos.z - y) > 3.0 and b.t - t0 < 3.0, "%.1f m up and %.1f m aside within %.1f s" % [high[0], absf(p.pos.z - y), b.t - t0])
	await b.until(func(): return _said("The chariot did not stop for Guest") == 1, 3, "the word to everybody"); b.mark("thrown")
