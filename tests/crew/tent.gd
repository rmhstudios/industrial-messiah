extends CrewScene
## A tent on the rock of the first outpost: the guest pitches it and moves it, the host presses E on it to wake there too, both fall and rise
## before it, and when it is torn down both wake at home again and hear of it.

var toasts := []
func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _said(what: String) -> int: return toasts.filter(func(q): return q == what).size()
func _at(t: Vector2i) -> Vector2: return (Vector2(t) + Vector2.ONE) * Data.TILE
## Where the tent can stand, and three tiles on as well. Both games find the same.
func _spot(b) -> Vector2i:
	var c: Vector2 = b.w.terrain.outposts[1]
	for i in 900:
		var t := Factory.tile(b.w.terrain.at(c + Vector2.from_angle(i * 2.4) * sqrt(float(i))))
		if b.w.fac.can_place("tent", t) == "" and b.w.fac.can_place("tent", t + Vector2i(4, 0)) == "": return t
	b.fail("no spot for a tent"); return Vector2i.ZERO
func _put(b, at: Vector2) -> void: var p: Player = b.w.player; p.pos = b.w.terrain.at(at); p.vel = Vector3.ZERO
func _tents(b) -> Array: return b.w.fac.of("tent")

func host(b) -> void:
	Net.message.connect(_hear); var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]; for k in Data.ITEMS: s.storage[k] = 100
	var t := _spot(b); var at := _at(t + Vector2i(4, 0)); _put(b, _at(t) + Vector2(0, 6)); b.mark("go")
	await b.wait_mark("moved"); await b.until(func(): return _tents(b).size() == 1 and _tents(b)[0].pos == t + Vector2i(4, 0), 3, "the tent where the guest put it")
	_put(b, at + Vector2(0, 4)); await b.wait(0.4); var f: Feature = b.w.feature("tent")
	p.weapon = 0; await b.look_at(b.w.terrain.at(at) + Vector3.UP * 0.5); await b.until(func(): return p.target.get("use", "") == "tent", 4, "the prompt"); b.ok(p.target.text == "Wake here" and not f.mine(), p.target.text)
	await b.press(KEY_E); await b.until(func(): return f.mine() and p.target.get("text", "") == "You wake here", 2, "it to be yours"); b.ok(s.parts.tent.sleepers.size() == 2, "both: %s" % [s.parts.tent.sleepers]); b.mark("both")
	await b.wait_mark("down"); s.harm.kill_player(q); s.harm.kill_player(s.players[b.w.my_id]); await b.until(func(): return q.dead == 0.0 and not p.dead, 12, "both to wake")
	await b.wait(1.0); b.ok(q.p2().distance_to(at) < 5.0 and p.p2().distance_to(at) < 5.0, "at the tent: %.1f and %.1f m" % [p.p2().distance_to(at), q.p2().distance_to(at)]); b.mark("up")
	await b.wait_mark("seen"); s.construction.take_down(s.fac.of("tent")[0]); await b.until(func(): return _said("The tent is torn down") == 1, 2, "the word of it"); b.mark("gone")
	await b.wait_mark("told"); s.harm.kill_player(q); q.dead = 0.5; await b.until(func(): return q.dead == 0.0, 3, "the guest to wake"); await b.wait(1.0); b.ok(q.p2().distance_to(at) > 60.0, "at home, %.0f m from where it stood" % q.p2().distance_to(at))

func guest(b) -> void:
	Net.message.connect(_hear); var p: Player = b.w.player; var f: Feature = b.w.feature("tent"); await b.wait_mark("go"); var t := _spot(b); _put(b, _at(t) + Vector2(6, 0)); await b.wait(0.5)
	await b.until(func(): return b.w.have("plate") >= 6, 3, "the stores"); b.w.guess.act("build", ["tent", t, 0]); b.ok(_tents(b).size() == 1 and f.mine(), "it stands and is yours before the host has said so")
	await b.wait(1.0); b.ok(_tents(b).size() == 1 and _tents(b)[0].id < Guess.TEMP and f.mine(), "and stays so: %s %s %d plates" % [_tents(b).map(func(x): return [x.id, x.pos]), f.names, b.w.have("plate")]); var had: int = b.w.have("plate")
	b.w.guess.act("build", ["tent", t + Vector2i(4, 0), 0]); b.ok(_tents(b).size() == 1 and _tents(b)[0].pos == t + Vector2i(4, 0) and b.w.have("plate") == had, "moved at once, for nothing: %d of %d plates" % [b.w.have("plate"), had])
	await b.wait(1.0); b.ok(_tents(b).size() == 1 and _tents(b)[0].id < Guess.TEMP, "one, as the host has it"); b.mark("moved")
	await b.wait_mark("both"); b.mark("down"); await b.until(func(): return p.dead, 5, "to fall"); await b.until(func(): return not p.dead, 12, "to wake"); await b.wait_mark("up"); b.ok(p.p2().distance_to(_at(t + Vector2i(4, 0))) < 5.0, "before the tent")
	b.mark("seen"); await b.wait_mark("gone"); await b.until(func(): return _said("The tent is torn down") == 1 and _tents(b).is_empty() and not f.mine(), 3, "the word of it"); b.mark("told")
