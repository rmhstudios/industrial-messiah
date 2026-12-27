extends CrewScene
## Both put out their hand for the same fruit: one of them eats, and it is the same for both. Then nobody can run, until the curse is lifted.

var ate := []   ## every [name, gift, curse, seconds] that came
func _f(b) -> Object: return b.w.feature("fruit")
func _under(b) -> Vector2: var q: Vector3 = _f(b)._fruit.global_position; return Vector2(q.x, q.z)
func _listen(b) -> void: Net.message.connect(func(m: String, d: Variant) -> void: if m == "ate": ate.append(d); b.note("ate: %s" % [d]))
## Beside the fruit, `side` metres to the right of the way from home, and looks at it.
func _go(b, side: float) -> void:
	await b.until(func(): return _f(b).at.is_finite(), 5, "the tree"); var out: Vector2 = (_under(b) - _f(b).at).normalized(); await b.walk_to(_under(b) + out * 2.0 + out.orthogonal() * side, 0.7)
func _face(b) -> void: await b.look_at(_f(b)._fruit.global_transform * _f(b).HEART); await b.until(func(): return b.w.player.target.get("by") == "fruit", 5, "the fruit to be in reach")
func _bite(b) -> void: b.key(KEY_E, true); await b.until(func(): return not _f(b)._fruit.visible, 4, "the fruit to be gone"); await b.wait(0.1); b.key(KEY_E, false)
## What came of it, as one word that fits into a mark.
func _sum(b) -> String: var d: Array = ate[-1]; return str([d, b.w.mod(Data.FRUIT.gifts[d[1]].key)]).md5_text()
func _same(b) -> void:
	await b.until(func(): return not ate.is_empty(), 3, "somebody to have eaten"); await b.wait(1.2); var g: Dictionary = Data.FRUIT.gifts[ate[0][1]]; b.ok(ate.size() == 1 and ate[0][0] in ["Host", "Guest"], "one ate: %s" % [ate]); b.ok(not _f(b)._fruit.visible and _f(b).hang.is_empty(), "nothing is left")
	b.ok(absf(b.w.mod(g.key) - 1.0) > 0.001 and _f(b).curses.has(ate[0][2]), "%s and %s do something: %.2f" % [ate[0][1], ate[0][2], b.w.mod(g.key)]); b.ok(b.w.figs.bare == (ate[0][2] == "shame"), "fig leaves only for shame"); b.mark(_sum(b)); await b.wait_mark(_sum(b), 5)

func host(b) -> void:
	_listen(b); var s: Sim = b.sim; var t: Fruit = s.parts.fruit; await _go(b, 0.9); await b.wait_mark("there"); s.happen("rank", "", [1]); b.mark("ripe")
	await b.until(func(): return _f(b)._fruit.visible, 3, "the fruit"); await _face(b); b.mark("ready"); await b.wait_mark("ready"); await _bite(b); await _same(b); b.ok(t.eaten.size() == 1 and t.curses.size() == 1, "the host counts one, too"); await b.wait_mark("so")
	t.hang = ["increase", "sweat", 2]; b.mark("again"); await b.wait_mark("slow", 40); t.curses.sweat = 1.0; await b.wait_mark("fast"); b.ok(ate.size() == 2 and ate[1][0] == "Guest", "the second was the guest's: %s" % [ate])

func guest(b) -> void:
	_listen(b); var p: Player = b.w.player; await _go(b, -0.9); b.mark("there"); await b.wait_mark("ripe"); await b.until(func(): return _f(b)._fruit.visible, 3, "the fruit"); await _face(b); b.mark("ready"); await b.wait_mark("ready"); await _bite(b); await _same(b); b.mark("so")
	await b.wait_mark("again"); await b.until(func(): return _f(b)._fruit.visible, 3, "the next"); await _face(b); await _bite(b); await b.until(func(): return ate.size() == 2, 3, "the second to be told"); await b.until(func(): return b.w.mod("run") == 0.0, 3, "nobody to run"); b.ok(ate[-1].slice(0, 3) == ["Guest", "increase", "sweat"], "mine: %s" % [ate])
	var out: Vector2 = (_under(b) - _f(b).at).normalized(); var far: Vector2 = p.p2() + out.orthogonal() * 200.0; await b.look_at(b.w.terrain.at(far)); b.key(KEY_SHIFT, true); b.key(KEY_W, true); await b.wait(1.5); var v := await _pace(b); b.ok(v > 1.0 and v < 5.5, "in the sweat of my face: %.1f m/s" % v); b.key(KEY_W, false); b.key(KEY_SHIFT, false); b.mark("slow")
	await b.until(func(): return b.w.mod("run") == 1.0, 5, "the curse to be lifted"); await b.look_at(b.w.terrain.at(p.p2() - out.orthogonal() * 200.0)); b.key(KEY_SHIFT, true); b.key(KEY_W, true); await b.wait(1.5); v = await _pace(b); b.ok(v > 7.0, "and I run again: %.1f m/s" % v); b.key(KEY_W, false); b.key(KEY_SHIFT, false); b.mark("fast")
## Metres a second over half a second.
func _pace(b) -> float: var a: Vector2 = b.w.player.p2(); var t0: float = b.t; await b.wait(0.5); return b.w.player.p2().distance_to(a) / (b.t - t0)
