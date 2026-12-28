extends CrewScene
## The host drives the Behemoth in a wide curve over hills. The guest walks up its stair and for half a minute about the garden, with a stop, a
## jump and a run every ten seconds. The host sees them there where they are on their own machine, at the same moment of its clock.
## Where a bad line swallows some of their words in a row, it lets them go on as they went and slides back afterwards, see NativeTrack: the
## pictures of that moment are counted by themselves.

const ROUND: Array[Vector3] = [Vector3(3, 0, 11), Vector3(6, 0, 5), Vector3(6, 0, -3), Vector3(2.6, 0, -6), Vector3(-2.6, 0, -6), Vector3(-6, 0, -3), Vector3(-6, 0, 5), Vector3(-3, 0, 11)]
const LONG := 30.0

func host(b) -> void:
	var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var at := hills(s); b.ok(at.is_finite(), "hills to drive over: %s" % at); var e := shell(b, at, 0.6); await aboard_(b, e); b.mark("there")
	await b.wait_mark("ready", 20); b.mark("drives"); b.key(KEY_W, true); var said := []; var t0: float = b.t; var from := p.vpos; var lo := INF; var hi := -INF; var tilt := 0.0; var jump := 0.0; var last := Vector3.INF; var was: float = b.t; var fresh := false; var way := 0.0; var gone := p.vpos
	var x: Dictionary = b.w.ents.people[g]; var word := [0.0, -1.0]; Net.people.connect(func(l): for a in l: if a[0] == g: word[0] = a[9])   # the newest they said that this machine shows, and when it last had to guess
	while not b.heard("walked") and b.t - t0 < 60.0:
		var turn: bool = x.frame == e.id and fmod(b.t - t0, 6.0) < 4.0; b.key(KEY_A, turn); await b.get_tree().process_frame; var dt: float = b.t - was; was = b.t; var y: float = p.vy if p.vy else s.terrain.height(p.vpos.x, p.vpos.y); lo = minf(lo, y); hi = maxf(hi, y); way += gone.distance_to(p.vpos); gone = p.vpos
		var n: Node3D = b.w.ents.view[e.id].node; tilt = maxf(tilt, n.transform.basis.y.angle_to(Vector3.UP)); var q := on_hull(b, x.at); if last.is_finite() and last.length() < 80.0: jump = maxf(jump, q.distance_to(last) - 10.0 * maxf(0.0, dt - 1.0 / 60.0))
		last = q; if x.beat.t > word[0]: word[1] = x.beat.t
		if x.frame == e.id: said.append([x.beat.t, x.track.pos, q, x.beat.t < word[1] + 0.35])
	b.key(KEY_W, false); b.key(KEY_A, false); await b.wait_mark("walked", 5); b.ok(way > 100.0 and tilt > 0.05, "%.0f m, %.0f m from where it began, %.1f m up and down, leaning by %.0f degrees" % [way, from.distance_to(p.vpos), hi - lo, rad_to_deg(tilt)])
	b.ok(jump < 0.6, "between two pictures they move %.2f m at most, getting on included" % jump); var own: Array = b.kept("walk"); if not b.ok(own is Array and said.size() > 1000, "%d pictures of theirs, %d of ours" % [own.size() if own else 0, said.size()]): return
	var off := 0.0; var on_ := 0.0; var when := 0.0; var gap := 0.0; var gaps := 0; var i := 0; var moved := 0.0; var stood := Vector3.INF; var n := 0; var quiet := 0
	for r: Array in said:
		while i < own.size() - 2 and own[i + 1][0] < r[0]: i += 1
		var u: Array = own[i]; var v: Array = own[i + 1]; if r[0] < u[0] or r[0] > v[0]: stood = Vector3.INF; continue
		var q: Vector3 = (u[1] as Vector3).lerp(v[1], inverse_lerp(u[0], v[0], r[0])); n += 1; if r[0] < own[0][0] + 1.0: on_ = maxf(on_, q.distance_to(r[1])); continue   # their track starts anew when they get on
		if r[3]: gap = maxf(gap, q.distance_to(r[1])); gaps += 1; stood = Vector3.INF; continue
		if q.distance_to(r[1]) > off: off = q.distance_to(r[1]); when = r[0] - own[0][0]
		if u[2] < 0.5 or own[mini(i + 9, own.size() - 1)][2] < u[2]: stood = Vector3.INF   # nor in the last moment before they walk on: between two packets the way is a curve
		elif stood == Vector3.INF: stood = r[2]
		else: moved = maxf(moved, stood.distance_to(r[2])); quiet += 1
	b.ok(n - gaps > 1000 and off < 0.3 and on_ < 0.3 and gap < 1.0, "at one moment of their clock %.2f m apart at most, after %.1f s. In the second they got on: %.2f m. Where it had to guess: %.2f m in %d pictures" % [off, when, on_, gap, gaps]); b.ok(quiet > 300 and moved < 0.01, "whoever stands stands: %.4f m in %d pictures" % [moved, quiet])

func guest(b) -> void:
	var p: Player = b.w.player; var f = b.w.feature("village"); var log := []; var worst := [true, 0.0]; var still := [0.0]
	await b.wait_mark("there", 30); await b.until(func(): return b.w.ents.hull != 0, 5, "the shell"); await b.wait(0.5); var x: Transform3D = b.w.ents.view[b.w.ents.hull].node.transform; var foot := x * Vector3(2.6, 0, 46); b.put_at(Vector2(foot.x, foot.z)); b.mark("ready"); await b.wait_mark("drives", 10)
	var note := func() -> void:
		if b.over or p.on == 0: return
		still[0] = still[0] + b.w.passed if p.grounded and p.vel.length() < 0.01 else 0.0; log.append([p._clock, f.q, still[0]]); worst[0] = worst[0] and (Deck.on_top(f.q) or Deck.stair_y(f.q) > 0.0 or f.hangs())
	b.get_tree().process_frame.connect(note); b.key(KEY_SHIFT, true)
	await b.until(func(): head(b, Vector3(2.6, 0, 12) if p.on else Vector3(2.6, 0, 30)); b.key(KEY_W, true); return p.on and Deck.on_top(f.q) and f.q.z < 13.0, 25, "the garden on its back"); b.key(KEY_SHIFT, false); b.ok(true, "up there")
	var t0: float = b.t; var k := 0; var top := 0.0
	while b.t - t0 < LONG:
		var c := fmod(b.t - t0, 10.0); var stop := c > 6.5 and c < 9.5; if flat(f.q, ROUND[k]) < 0.8: k = (k + 1) % ROUND.size()
		head(b, ROUND[k]); b.key(KEY_W, not stop); b.key(KEY_SHIFT, c > 3.5 and c < 6.2); b.key(KEY_SPACE, c > 2.0 and c < 2.1); top = maxf(top, f.q.y - Deck.Y); await b.get_tree().process_frame; if p.on == 0: break
	b.key(KEY_W, false); b.key(KEY_SHIFT, false); b.key(KEY_SPACE, false); await b.wait(0.5); b.get_tree().process_frame.disconnect(note)
	b.ok(p.on == b.w.ents.hull, "still up there: %d" % p.on); b.ok(worst[0], "never off deck and stair"); b.ok(top > 0.8, "jumped %.2f m high" % top); b.keep("walk", log); b.mark("walked")
