extends CrewScene
## The host sets up three posts, and two cords hang between them by themselves. The guest takes one off and ties it again with their own hands. Then
## each rides from the first post to the last with the keys, and the other sees them hang under the cord the whole way.

const GAP := 17   ## tiles from post to post
var _off := 0.0; var _fast := 0.0; var _seen := 0;
func _row(s: Sim) -> Array:
	for y in range(14, 70): var l := [-GAP, 0, GAP].map(func(x): return Vector2i(x, y)); if l.all(func(t): return s.fac.can_place("cord", t) == "" and s.fac.can_place("cord", t + Vector2i(0, 2)) == "") and range(2).all(func(i): return Cords.bars(s.terrain, Cords.ring(s.fac, l[i]), Cords.ring(s.fac, l[i + 1])) == ""): return l
	return []
func _keys(f) -> Array: var l: Array = f.lines.map(func(q): return q[0]); l.sort(); return l
func _posts(f) -> Array: var l: Array = f.posts.keys(); l.sort(); return l
## To the foot of a post, and look at its stem.
func _to(b, f, t: Vector2i) -> void: var r: Vector3 = f.posts[t] + Vector3.DOWN * Data.CORD.hook; await b.walk_to(r + Vector3(0, 0, 2.2), 0.7); await b.look_at(r + Vector3.UP * 1.2); await b.wait(0.15)
func _says(b) -> String: return b.w.player.target.get("text", "")
## Rides from the first post over the second to the end of the last cord.
func _ride(b, f, l: Array) -> void:
	var p: Player = b.w.player; var z: Vector3 = f.posts[l[2]]; var a: Vector3 = f.posts[l[0]]; await b.walk_to(Vector2(a.x + 3.0, a.z + 1.0), 0.7); await b.look_at(z); await b.until(func(): return p.target.get("use", "") == "cord_hold", 2, "the cord in reach"); await b.press(KEY_E); b.ok(p.bound and p.manner == Figures.HANG, "on it at once")
	var top := [0.0]; await b.until(func(): top[0] = maxf(top[0], p.vel.length()); return p.pos.x > z.x - 6.0 or not p.bound, 12, "the last post"); b.ok(p.bound, "over the post between without letting go"); b.ok(top[0] > 13.0, "%.1f m/s" % top[0])
	var v := p.vel.x; await b.press(KEY_SPACE); b.ok(not p.bound and p.vel.x > v * 0.8, "off with the speed: %.1f of %.1f" % [p.vel.x, v]); await b.until(func(): return p.grounded, 5, "the ground"); b.mark("down")
## Looks on while the friend rides: how far they are drawn from the nearest cord at most, and how fast.
func _watch(b, f) -> void:
	var g: int = b.friend(); _off = 0.0; _fast = 0.0; _seen = 0; await b.until(func(): return b.w.ents.people[g].get("act", 0) == Figures.HANG, 40, "the friend to take hold"); await b.wait(0.7)
	await b.until(func():
		var a: Dictionary = b.w.ents.people[g]; if a.get("act", 0) != Figures.HANG: return true
		var best := INF; for q in f.lines: var u := clampf((a.at - q[1]).dot(q[2] - q[1]) / (q[2] - q[1]).length_squared(), 0.0, 1.0); best = minf(best, Cords.along(q[1], q[2], u).distance_to(a.at + Vector3.UP * Data.CORD.hang))
		_off = maxf(_off, best); _fast = maxf(_fast, a.spd); _seen += 1; return false, 15, "them to be over")
	b.ok(_seen > 20 and _off < 0.9, "they hang under the cord the whole way: %.2f m off at most, %d frames" % [_off, _seen]); b.ok(_fast > 10.0, "seen at %.1f m/s" % _fast); b.ok(f._hung.is_empty() or b.w.ents.people[g].get("act", 0) != Figures.HANG, "and let go")

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; b.friend(); var f = b.w.feature("cords"); for k in ["plate", "wire"]: s.storage[k] = 400
	var l := _row(s); if not b.ok(not l.is_empty(), "room for three posts"): return
	for t: Vector2i in l: p.pos = b.w.terrain.at(Vector2(t) * 2.0 + Vector2(1.0, 5.0)); p.vel = Vector3.ZERO; await b.wait(0.3); b.w.guess.act("build", ["cord", t, 0]); await b.until(func(): return f.posts.has(t) and s.fac.count.get("cord", 0) == f.posts.size(), 3, "a post at %s" % t)
	await b.until(func(): return f.lines.size() == 2, 3, "a cord to each neighbour"); b.ok(_keys(f) == [Cords.key(l[0], l[1]), Cords.key(l[1], l[2])], "from each to the next"); b.mark("built")
	await b.wait_mark("loose", 40); await b.until(func(): return f.lines.size() == 1, 3, "one to be gone here too"); b.ok(s.parts.cords.ties.size() == 1, "and in the rules"); b.mark("saw")
	await b.wait_mark("tied", 40); await b.until(func(): return f.lines.size() == 2, 3, "it to be back"); b.mark("watching"); await _watch(b, f); await b.wait_mark("down"); await b.wait_mark("your turn", 30)
	await _ride(b, f, l); await b.wait_mark("seen", 30)
	var x: Factory.B = s.fac.at(l[1]); p.pos = b.w.terrain.at(Vector2(l[1]) * 2.0 + Vector2(1.0, 5.0)); p.vel = Vector3.ZERO; await b.wait(0.3); b.w.guess.act("remove", [x.id]); await b.until(func(): return f.lines.is_empty() and s.parts.cords.ties.is_empty(), 3, "both cords to go with the post between"); b.mark("gone")

func guest(b) -> void:
	var f = b.w.feature("cords"); b.friend(); await b.wait_mark("built", 40); await b.until(func(): return f.lines.size() == 2, 3, "both cords here too"); var l := _posts(f); b.ok(l.size() == 3, "three posts")
	await _to(b, f, l[1]); b.ok(_says(b) == "Tie a cord", "a word at the foot: %s" % _says(b)); await b.press(KEY_E); await _to(b, f, l[2]); b.ok(_says(b) == "Untie", "at the other end: %s" % _says(b)); await b.press(KEY_E); await b.wait(0.05); b.ok(f.lines.size() == 1, "off at once"); b.mark("loose"); await b.wait_mark("saw")
	await b.press(KEY_E); await _to(b, f, l[1]); b.ok(_says(b) == "Tie it here", "back again: %s" % _says(b)); await b.press(KEY_E); await b.wait(0.05); b.ok(f.lines.size() == 2, "tied at once"); await b.wait(1.5); b.ok(f.lines.size() == 2 and f._wish.is_empty(), "and the host agrees"); b.mark("tied")
	await b.wait_mark("watching"); await _ride(b, f, l); b.mark("your turn"); await _watch(b, f); b.mark("seen"); await b.wait_mark("gone", 30); await b.until(func(): return f.lines.is_empty() and f.posts.size() == 2, 3, "the cords to go here too")
