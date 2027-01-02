extends "res://tests/view_spec.gd"
## Swift feet: the real Player in a real world, moved picture by picture at any rate. What needs no world is tested in native/src/gait.rs.

const FLAT := Vector2(40, 84); const Gd := Data.GAIT
var w: World
var p: Player
func key(k: Key, down := true) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func keys(l: Array) -> void: for k: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_C, KEY_SPACE]: key(k, k in l)
func open() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos
	w = World.new(); add_child(w); w.setup(d); w.set_process(false); Net.set_process(false); p = w.player; p.control = true; p.view.first_person = true
## The garden is in spring, when rivers pull harder. What a stroke alone is worth is measured with `w.garden.rush` at 1.
func close() -> void: keys([]); Net.set_process(true); Net.stop(false); w.free()
## Stands there and is rested, looking that way.
func put(at: Vector3, yaw := 0.0, v := Vector3.ZERO, stands := true) -> void: p.unbind(); p.gait.spend(-9.0); p.pos = at; p.vel = v; p.yaw = yaw; p.body_yaw = yaw; p.walk.yaw_was = yaw; p.grounded = stands; p.ground.built = false; p.dodge_t = 0.0; p.act = 0; p.flight.launched = false
## So many seconds at so many pictures. each: func(t: float), before each of them. Stops when it says true.
func go(sec: float, fps := 60.0, each := Callable()) -> float:
	var t := 0.0; while t < sec - 0.0001:
		if each and each.call(t) == true: return t
		t += 1.0 / fps; p.tick(1.0 / fps)
	return t
func hv() -> float: return Vector2(p.vel.x, p.vel.z).length()
## Holds keys down without the press of them reaching the body.
func hold(l: Array) -> void: p.control = false; keys(l); p.control = true
func dry() -> Vector3: return w.terrain.at(FLAT)
## A building with its shape. up: metres it stands over the ground.
func box(type: String, t: Vector2i, rot := 0, up := 0.0) -> Factory.B: var b: Factory.B = w.fac.add(type, t, rot); b.data.xf = Transform3D(Basis.IDENTITY, w.terrain.at(b.center()) + Vector3.UP * up); w._firm(b, true); return b

func test_gait_ground() -> void:
	open(); var at := dry(); ok(w.terrain.is_rock(at.x, at.z) and absf(w.terrain.height(at.x, at.z - 20) - at.y) < 0.1 and w.fac.at(Factory.tile(at)) == null, "a level place")
	for fps: float in [30.0, 60.0, 240.0]:
		put(at); keys([KEY_W, KEY_SHIFT]); go(0.5, fps); ok(absf(hv() - Data.PACE.run) < 0.01, "a run at %d: %.2f" % [fps, hv()]); keys([KEY_S, KEY_SHIFT]); var t := go(1.0, fps, func(_t): return p.vel.z > -0.2); ok(t <= 0.121, "the opposite key stops it at once: %.3f s at %d" % [t, fps])
		put(at); keys([KEY_W, KEY_SHIFT]); go(0.5, fps); keys([]); t = go(1.0, fps, func(_t): return hv() < 0.05); ok(t > 0.2 and t < 0.6, "let go it slides out: %.2f s" % t)
	close()
## A stream takes you along. Who crouches in it is hardly moved, and can walk against the fastest.
func test_gait_brace() -> void:
	open(); var o := Factory.tile(dry()) + Vector2i(0, -6); var d := BuildView.dirv(1); var against := atan2(d.x, d.z)
	for type: String in ["belt1", "belt2", "belt3"]:
		for i in 12: w.on_message("badd", [4000 + i, type, o + Vector2i(Factory.DIRS[1]) * i, 1, 40.0, "", ""])
		var from := w.terrain.at((Vector2(o + Vector2i(Factory.DIRS[1]) * 5) + Vector2(0.5, 0.5)) * 2.0); put(from); await get_tree().process_frame; w.pool.update(0.05, from); var full: float = Data.BUILDINGS[type].speed * 10.0
		var drift := func(l: Array) -> float: put(from, against); p.pos.y = p.ground.surface(from)[0]; keys(l); go(0.5); var r := (p.pos - from).dot(d) / 0.5; keys([]); return r
		var free: float = drift.call([]); var held: float = drift.call([KEY_C]); var up: float = drift.call([KEY_C, KEY_W])
		ok(absf(free - full) < full * 0.15, "%s takes you along: %.2f of %.2f m/s" % [type, free, full]); ok(held > 0.0 and held < full * 0.12, "crouching hardly: %.2f" % held); ok(up < -0.4, "and one gets on against it: %.2f" % up)
		put(from, against + PI, d * 9.0); p.pos.y = p.ground.surface(from)[0]; keys([KEY_C]); p.tick(1.0 / 60.0); ok(p.gait.mode() == NativeGait.SLIDE and absf(p.walk.push.length() - full) < 0.01, "in a slide nothing holds: %.2f" % p.walk.push.length()); keys([])
		for i in 12: w.on_message("bdel", [4000 + i, false])
	close()
## A cliff of this steepness that goes on for so many metres with room above and below: [a place on its face, the way along it]. right: it stands to the right of who goes that way.
func cliff(lo: float, hi: float, long: float, right := false, skip := 0) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 7; var nat := w.terrain.nat
	for i in 60000:
		var at := Vector2(r.randf_range(-700, 700), r.randf_range(-700, 700)); var f: Vector4 = nat.face(at.x, at.y); if f.y < lo or f.y > hi: continue
		var from := at; var good := true; var way := Vector2.ZERO
		for k in int(long / 2.0):
			f = nat.face(at.x, at.y); var out := Vector2(f.x, f.z).normalized(); var on := out.orthogonal() * (-1.0 if right else 1.0); if k == 0: way = on
			var foot: Vector4 = nat.face(at.x + out.x * 8.0, at.y + out.y * 8.0); var top: Vector4 = nat.face(at.x - out.x * 3.0, at.y - out.y * 3.0)
			if f.y < lo or f.y > hi or on.dot(way) < 0.8 or foot.w > f.w - 4.0 or top.w < f.w + 3.0: good = false; break
			at += on * 2.0; f = nat.face(at.x, at.y); at += Vector2(f.x, f.z).normalized() * clampf((f.w - (nat.face(from.x, from.y) as Vector4).w) * f.y / sqrt(1.0 - f.y * f.y), -1.0, 1.0)
		if good:
			skip -= 1; if skip < 0: return [Vector3(from.x, (nat.face(from.x, from.y) as Vector4).w, from.y), Vector3(way.x, 0, way.y)]
	return []
## The way along the face one is on, on its right or left side.
func along(right: bool) -> float: var f: Vector4 = w.terrain.nat.face(p.pos.x, p.pos.z); var o := Vector2(f.x, f.z).normalized().orthogonal() * (-1.0 if right else 1.0); return atan2(-o.x, -o.y)
## Runs and hops as somebody does who knows how: holds the jump key and turns with the strafe key. turn 0: straight on.
func hops(count: int, fps: float, turn: float) -> float:
	put(dry()); keys([KEY_W, KEY_SHIFT]); go(0.5, fps)
	for k in count + 1:
		var s := 1.0 if k % 2 == 0 else -1.0; keys(([KEY_A if s > 0.0 else KEY_D] if turn > 0.0 else [KEY_W]) + [KEY_SHIFT, KEY_SPACE])
		var vy := [p.vel.y]; go(1.2, fps, func(t): var up: bool = t > 0.0 and p.vel.y > 0.0 and vy[0] <= 0.0; vy[0] = p.vel.y; p.yaw += 0.0 if up else s * turn / fps; return up)
	return hv()
func test_gait_hops() -> void:
	open(); var said := []; var straight := []
	for fps: float in [30.0, 60.0, 144.0, 240.0]: said.append(hops(6, fps, 2.5)); straight.append(hops(5, fps, 0.0))
	print("  six hops at 2.5 rad/s: %s m/s, five straight on: %s" % [said, straight]); ok(said.min() > 12.0 and said.max() < 18.0, "turning in the air gains: %s" % [said]); ok(said.max() / said.min() < 1.05, "the same at every frame rate: %s" % [said])
	ok(straight.all(func(v): return absf(v - Data.PACE.run) < 0.15), "straight on it loses nothing: %s" % [straight])
	# held it hops at every landing, for nothing
	put(dry()); keys([KEY_W, KEY_SHIFT, KEY_SPACE]); var ups := [0, 0.0]; go(3.0, 60.0, func(_t): ups[0] += int(p.vel.y > 0.0 and ups[1] <= 0.0); ups[1] = p.vel.y); ok(ups[0] >= 4 and p.gait.breaths() == 3.0, "hop after hop: %d, %.2f" % [ups[0], p.gait.breaths()])
	put(dry()); keys([]); p.bound = true; hold([KEY_SPACE]); go(0.5); ok(p.grounded and p.pos.y < dry().y + 0.1, "not who is bound"); p.bound = false; p.control = false; go(0.3); ok(p.grounded, "nor while a window has the keys"); p.control = true; go(0.1); ok(not p.grounded, "then at once")
	# pressed a moment before the landing it still counts
	put(dry() + Vector3.UP * 0.2, 0.0, Vector3(0, -3, 0), false); keys([]); p.deeds.command("jump"); var up := [false]; go(0.3, 60.0, func(_t): up[0] = up[0] or p.vel.y > 5.0); ok(up[0] and p.gait.breaths() == 3.0, "a press before the landing")
	# serpents hear hops, a walk they do not, nor what is long in the air
	put(dry()); keys([KEY_W]); go(0.5); ok(not p.signs.loud(), "a walk"); keys([KEY_W, KEY_SHIFT]); go(0.5); ok(p.signs.loud(), "a run"); p.deeds.command("jump"); go(0.4); ok(not p.grounded and p.signs.loud(), "and the leaps in it"); go(1.0); put(dry() + Vector3.UP * 60.0, 0.0, Vector3(0, 0, -9), false); p.gait.still(); go(0.5); ok(not p.signs.loud(), "not who falls from the sky")
	close()

## The second jump, out of the air: once in a flight, for a breath.
func test_gait_air_jump() -> void:
	open(); var at := dry(); var high := func(second: bool) -> float:
		put(at); keys([]); p.deeds.command("jump"); var top := [at.y, false]; go(1.5, 120.0, func(_t): top[0] = maxf(top[0], p.pos.y); if second and not top[1] and p.vel.y <= 0.0: p.deeds.command("jump"); top[1] = true); return top[0] - at.y
	var one: float = high.call(false); var two: float = high.call(true); print("  a jump %.2f m, two %.2f m" % [one, two]); ok(absf(one - 1.2) < 0.15 and absf(two - 2.4) < 0.25, "heights: %.2f and %.2f" % [one, two])
	put(at + Vector3.UP * 20.0, 0.0, Vector3(0, -5, -9), false); p.deeds.command("jump"); ok(absf(p.vel.y - 6.8) < 0.01 and absf(hv() - 9.0) < 0.01 and absf(p.gait.breaths() - 2.0) < 0.01, "in a fall: %s, %.2f" % [p.vel, p.gait.breaths()]); go(0.4); var vy := p.vel.y; var b := p.gait.breaths(); w.hud._gasp = 0.0; p.deeds.command("jump"); ok(p.vel.y == vy and p.gait.breaths() == b and w.hud._gasp == 0.0, "once, and no fuss")
	put(at + Vector3.UP * 20.0, 0.0, Vector3(0, 0, -8.2), false); keys([KEY_W]); p.deeds.command("roll"); go(0.1); p.deeds.command("jump"); ok(not p.gait.dashing() and absf(hv() - 17.0 * 0.85) < 0.3 and p.vel.y > 6.7, "out of a dash: %.1f m/s" % hv())
	put(at + Vector3.UP * 20.0, 0.0, Vector3(0, -5, 0), false); p.gait.spend(2.5); w.hud._gasp = 0.0; p.deeds.command("jump"); ok(p.vel.y < 0.0 and w.hud._gasp == 1.0, "no breath, and they say so: %.1f %.1f" % [p.vel.y, w.hud._gasp])
	put(at + Vector3.UP * 20.0, 0.0, Vector3(0, -5, 0), false); p.pace = 0.7; p.deeds.command("jump"); ok(p.vel.y < 0.0 and p.gait.breaths() == 3.0, "not who is heavy"); p.pace = 1.0
	close()

func test_gait_dash() -> void:
	open(); var far := func() -> float: var from := p.p2(); go(1.0, 120.0, func(_t): return not p.gait.dashing()); return p.p2().distance_to(from)
	put(dry()); keys([KEY_W]); go(0.5); p.deeds.command("roll"); ok(absf(p.dodge_t - 0.42) < 0.01 and absf(p.gait.breaths() - 2.0) < 0.01 and hv() > 14.6, "a dash: %.2f breaths, %.1f m/s" % [p.gait.breaths(), hv()]); var hp: float = w.my_stat()[Rows.Crew.HP]
	w.struck([30.0, p.p2() + Vector2(0, 1), true, 0, 0.0]); ok(w.my_stat()[Rows.Crew.HP] == hp, "unhurt"); go(0.1); ok(p.anim & 31 == Figures.DODGE, "a lunge"); go(0.3); w.struck([30.0, p.p2() + Vector2(0, 1), true, 0, 0.0]); ok(w.my_stat()[Rows.Crew.HP] == hp, "for as long as that"); go(0.05); ok(p.dodge_t <= 0.0 and p.gait.dashing() and p.anim & 31 == Figures.DODGE, "the dash goes on"); w.struck([30.0, p.p2() + Vector2(0, 1), true, 0, 0.0]); ok(w.my_stat()[Rows.Crew.HP] < hp, "and no longer unhurt")
	for fps: float in [30.0, 60.0, 240.0]:
		put(dry()); keys([KEY_W]); go(0.5, fps); p.deeds.command("roll"); var ground: float = far.call(); put(dry() + Vector3.UP * 30.0, 0.0, Vector3(0, 0, -8.2), false); p.deeds.command("roll"); var air: float = far.call()
		print("  dash at %d: %.2f m on the ground, %.2f m in the air" % [fps, ground, air]); ok(absf(ground - 8.0) < 0.4 and absf(air - 8.0) < 0.4, "8 m at %d: %.2f and %.2f" % [fps, ground, air])
	# a held jump key waits for the dash to end
	put(dry()); keys([KEY_W]); go(0.5); p.deeds.command("roll"); hold([KEY_W, KEY_SPACE]); var b := p.gait.breaths(); go(0.5); ok(p.grounded and p.gait.dashing() and p.gait.breaths() >= b, "it neither cuts the dash nor pays: %.2f" % p.gait.breaths()); go(0.15); ok(not p.grounded and p.gait.breaths() >= b, "then it hops")
	put(dry()); keys([]); p.deeds.command("roll"); ok(p.vel.dot(p.fwd()) < -14.0, "without a wish backwards"); go(0.6); p.deeds.command("roll"); go(0.6); p.deeds.command("roll"); ok(p.gait.breaths() < 0.3, "three"); go(0.6); p.deeds.command("roll"); ok(p.dodge_t <= 0.0, "no fourth"); go(4.0); p.deeds.command("roll"); ok(p.dodge_t > 0.0, "until a breath is back"); go(0.6)
	put(dry()); keys([KEY_W, KEY_SHIFT]); go(0.4); p.deeds.command("jump"); go(0.1); p.deeds.command("roll"); ok(p.dodge_t > 0.0 and not p.grounded, "in the air as well"); go(0.5); var v := hv(); ok(not p.grounded and v < 10.5 and v > 9.5, "then a little faster: %.1f" % v); p.deeds.command("roll"); ok(p.dodge_t <= 0.0, "once"); go(1.0); p.deeds.command("roll"); ok(p.dodge_t > 0.0, "and again from the ground"); go(0.1); p.deeds.command("jump"); ok(absf(hv() - 14.7 * 0.85) < 0.3 and p.gait.breaths() < 0.5, "a jump out of it keeps most: %.1f m/s, %.2f" % [hv(), p.gait.breaths()])
	# heavy
	for how in ["tired", "bound"]:
		put(dry()); keys([KEY_W, KEY_SHIFT]); go(0.4); if how == "tired": p.pace = 0.7
		if how == "bound": p.bound = true
		p.deeds.command("roll"); ok(p.dodge_t <= 0.0, "%s: no dash" % how); keys([KEY_W, KEY_SHIFT, KEY_C]); p.vel = Vector3(0, 0, -14); go(0.05); ok(p.gait.mode() == NativeGait.GROUND, "%s: no slide" % how); keys([KEY_W, KEY_SHIFT]); go(0.6); p.vel.z = -20.0; p.deeds.command("jump"); ok(not p.grounded, "%s: but a jump" % how); go(0.5); ok(hv() < 6.5, "%s: and what is too fast wears off, %.1f m/s" % [how, hv()]); go(1.0)
	close()

## The word of a blow comes late when its packet was lost. It is judged by how you stood when you saw it.
func test_gait_late() -> void:
	open(); put(dry()); keys([]); var b: NativeBeat = w.ents.beat; var from := p.p2() + Vector2(0, 1); var hp := func() -> float: return w.my_stat()[Rows.Crew.HP]
	var run_ := func(sec: float) -> void: for i in roundi(sec * 60.0): b.t += 1.0 / 60.0; w._land(); p.tick(1.0 / 60.0); w._stand()
	var blow := func(when: float) -> float: var before: float = hp.call(); w.my_stat()[Rows.Crew.SHIELD] = 0.0; w.blows.append([10.0, from, true, 0, 0.0, when]); run_.call(0.02); return before - hp.call()
	b.t = 100.0; run_.call(0.3); p.deeds.command("roll"); run_.call(0.7); ok(p.dodge_t <= 0.0, "the dodge is over")
	ok(blow.call(100.45) == 0.0, "dodged when it fell, though its word comes 0.55 s later"); ok(blow.call(100.2) == 10.0, "before the dodge it met you"); ok(blow.call(100.9) == 10.0, "and after it")
	ok(blow.call(98.0) == 0.0 and w.blows.is_empty(), "nobody is hurt by what was seconds ago"); ok(blow.call(b.t + 0.2) == 0.0 and w.blows.size() == 1, "what is not yet to be seen waits")
	var was: float = hp.call(); run_.call(0.1); ok(hp.call() == was, "still"); run_.call(0.15); ok(hp.call() == was - 10.0 and w.blows.is_empty(), "and lands when its swing does")
	put(dry()); p.yaw = PI; from = p.p2() + Vector2(0, 1); p.weapon = 1; p.rmb = true; run_.call(0.1); var t := b.t; p.rmb = false; run_.call(0.5); ok(not p.blade.shields(), "the blade is down again"); p.blade.parried_at = -1e9; ok(blow.call(t) == 0.0, "a parry in time is a parry"); ok(p.blade.parried_at == w.ents.now, "and the sword may answer it"); ok(blow.call(t + 0.45) == 10.0, "and not for ever")
	close()

## A slope of so many degrees at least that goes on for `long` metres: [its upper end, the way down].
func slope(lo: float, hi: float, long: float) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 11; var nat := w.terrain.nat
	for i in 80000:
		var at := Vector2(r.randf_range(-800, 800), r.randf_range(-800, 800)); var f: Vector4 = nat.face(at.x, at.y); if f.y < cos(hi) or f.y > cos(lo): continue
		var way := Vector2(f.x, f.z).normalized(); var good := true; for k in int(long): var q := at + way * k; f = nat.face(q.x, q.y); if f.y < cos(hi) or f.y > cos(lo) or Vector2(f.x, f.z).normalized().dot(way) < 0.8 or w.terrain.wet(q.x, q.y): good = false; break
		if good: return [w.terrain.at(at), Vector3(way.x, 0, way.y)]
	return []
func test_gait_slide() -> void:
	open(); for fps: float in [30.0, 60.0, 240.0]:
		put(dry()); keys([KEY_W, KEY_SHIFT]); go(0.5, fps); var from := p.pos; keys([KEY_W, KEY_SHIFT, KEY_C]); go(0.1, fps); ok(p.gait.mode() == NativeGait.SLIDE and p.anim & 31 == Figures.SLIDE and hv() > 9.0, "a slide, and it pushes: %.1f" % hv()); var t := go(6.0, fps, func(_t): return p.gait.mode() != NativeGait.SLIDE); ok(t > 1.0 and t < 3.0, "on level ground it ends: %.2f s, %.1f m" % [t, p.pos.distance_to(from)]); go(0.5, fps); ok(p.anim & 31 == Figures.SNEAK and hv() < 2.2, "in soft steps: %.1f" % hv())
	put(dry()); keys([KEY_W, KEY_C]); go(1.0); ok(p.anim & 31 == Figures.SNEAK and hv() < 2.2, "who is slow only treads softly")
	put(dry() + Vector3.UP * 3.0, 0.0, Vector3(0, 0, -9), false); keys([KEY_W, KEY_SHIFT, KEY_C]); go(0.7); ok(p.grounded and p.gait.mode() == NativeGait.SLIDE, "held in the air it begins with the landing"); p.deeds.command("jump"); ok(not p.grounded and hv() > 8.5, "a jump keeps all of it: %.1f" % hv())
	var s := slope(0.22, 0.6, 14.0); ok(s.size() == 2, "a hill"); if s:
		var ends := []; for fps: float in [30.0, 60.0, 144.0, 240.0]: put(s[0], atan2(-s[1].x, -s[1].z), s[1] * 8.0); keys([KEY_W, KEY_SHIFT, KEY_C]); go(1.1, fps); ends.append(hv()); ok(p.gait.mode() == NativeGait.SLIDE, "down it goes on at %d" % fps)
		print("  slides down the hill: %s m/s" % [ends]); ok(ends.min() > 11.5 and ends.max() / ends.min() < 1.05, "and gains, the same at every frame rate: %s" % [ends])
		var foot: Vector3 = s[0] + s[1] * 12.0; foot.y = w.terrain.height(foot.x, foot.z); put(foot, atan2(s[1].x, s[1].z), s[1] * -8.0); var t := go(4.0, 60.0, func(item): return item > 0.1 and p.gait.mode() != NativeGait.SLIDE); ok(t < 1.0, "up it ends soon: %.2f s" % t)
	close()

func test_gait_surf() -> void:
	open(); var sheet := []; for right in [false, true]: for skip in 2:
		var c := cliff(0.40, 0.68, 30.0, right, skip); ok(c.size() == 2, "a ramp of the land"); if c.is_empty(): continue
		var yaw := atan2(-c[1].x, -c[1].z); var ends := []; for grip in [true, false]: for fps: float in [30.0, 60.0, 144.0, 240.0]:
			put(c[0] + Vector3.UP * 1.5, yaw, c[1] * 12.0, false); keys([KEY_D if right else KEY_A, KEY_SHIFT] if grip else []); var x := {on = 0, off = 0, deep = 0.0, high = 0.0, jolt = 0.0, last = [p.pos, p.pos], was = 0, met = 0.0}
			go(1.1, fps, func(_t):
				var m := p.gait.mode(); if m == NativeGait.SURF:
					x.on += 1; if x.met == 0.0: x.met = p.pos.y
					var f: Vector4 = w.terrain.nat.face(p.pos.x, p.pos.z); x.deep = maxf(x.deep, w.terrain.height(p.pos.x, p.pos.z) - p.pos.y); x.high = maxf(x.high, (p.pos.y - maxf(f.w, w.terrain.height(p.pos.x, p.pos.z))) * f.y); p.yaw = along(right)
					if x.was > 2: x.jolt = maxf(x.jolt, ((p.pos - x.last[0]) - (x.last[0] - x.last[1])).length() * fps)
					x.was += 1
				elif x.on: x.off += 1
				x.last[1] = x.last[0]; x.last[0] = p.pos)
			ok(x.on > 0.4 * fps, "%s: it glides at %d" % [c, fps]); ok(x.deep < 0.01, "never in the ground: %.2f" % x.deep); ok(x.high < 0.35, "nor above it: %.2f" % x.high)
			if grip: ok(x.off == 0 and p.pos.y > x.met - 2.5, "held up by the key towards it: %.1f to %.1f, %d away" % [x.met, p.pos.y, x.off]); ok(x.jolt < 1.5, "smoothly: %.2f m/s in one picture at %d" % [x.jolt, fps]); ok(hv() > 11.0, "and nothing slows it: %.1f" % hv()); ok(p.anim & 31 == Figures.SLIDE and not p.signs.loud(), "seen and unheard")
			else: ends.append(p.vel.length())
		sheet.append(ends); ok(ends.min() > 16.0 and ends.max() / ends.min() < 1.05, "down it one gets fast: %s" % [ends])
	print("  let down a ramp from 12 m/s: %s" % [sheet]); close()

func test_gait_wall() -> void:
	open(); var ran := 0; for right in [false, true]: for skip in [0, 1, 2]:
		var c := cliff(0.14, 0.32, 30.0, right, skip); ok(c.size() == 2, "a wall of the land"); if c.is_empty(): continue
		var out := Vector3(-c[1].z, 0, c[1].x) * (-1.0 if right else 1.0)
		for fps: float in [30.0, 60.0, 240.0]:
			put(c[0] + out * 0.9, atan2(-c[1].x, -c[1].z), c[1] * 8.0 - out + Vector3.UP * 3.0, false); keys([KEY_W, KEY_SHIFT]); var x := {on = 0, deep = 9.0, jolt = 0.0, last = [p.pos, p.pos], gap = 0.0, pose = {}}
			go(1.6, fps, func(_t):
				if p.gait.mode() == NativeGait.WALL:
					x.on += 1; x.pose[p.anim & 31] = 1; x.deep = minf(x.deep, p.pos.y - w.terrain.height(p.pos.x, p.pos.z)); p.yaw = along(right); if x.on > 0.35 * fps: x.gap = maxf(x.gap, absf(p.walls.wall_gap - 0.45)); x.jolt = maxf(x.jolt, ((p.pos - x.last[0]) - (x.last[0] - x.last[1])).length() * fps)
				x.last[1] = x.last[0]; x.last[0] = p.pos)
			if x.on == 0: continue   # it was lower there than one jumps
			ran += 1
			ok(x.on > 0.5 * fps, "a run along the cliff at %d: %d pictures" % [fps, x.on]); ok(x.deep > -0.05, "not in it: %.2f" % x.deep); ok(x.gap < 0.2, "close to it: %.2f" % x.gap); ok(x.jolt < 1.5, "smoothly: %.2f m/s in one picture" % x.jolt); ok(x.pose.keys() == [Figures.WALL_R if right else Figures.WALL_L], "the hand on the right side: %s" % [x.pose]); ok(not p.signs.loud(), "no serpent hears it")
	ok(ran >= 12, "on most of them: %d of 18" % ran)
	# the wall of a hall, 40 m long: the edge between two rows of tiles
	var at := dry(); var t := Factory.tile(at); for i in 20: w.fac.add("panel", Vector2i(t.x, t.y - i), 0)
	for fps: float in [30.0, 60.0, 144.0, 240.0]:
		put(Vector3(t.x * 2.0 + 0.8, at.y + 2.0, at.z), 0.0, Vector3(0, 3, -8.2), false); keys([KEY_W, KEY_SHIFT]); var long := go(3.0, fps, func(s): return s > 0.1 and p.gait.mode() != NativeGait.WALL); ok(absf(long - 1.75) < 0.12, "along a wall for %.2f s at %d" % [long, fps]); ok(absf(hv() - 9.5) < 0.1 and p.pos.y - at.y < 2.5, "at %.1f m/s, %.1f m up" % [hv(), p.pos.y - at.y]); var lost := go(1.0, fps, func(_t): return p.gait.mode() == NativeGait.WALL or p.grounded); ok(p.grounded, "and not once more: %.2f" % lost)
	put(Vector3(t.x * 2.0 + 0.8, at.y, at.z)); keys([KEY_W, KEY_SHIFT]); go(0.4); p.deeds.command("jump"); go(0.5); ok(p.gait.mode() == NativeGait.WALL and p.anim & 31 == Figures.WALL_L and p.sight.bank.x < -0.08, "the picture leans away: %.2f" % p.sight.bank.x); var had := p.gait.breaths(); p.deeds.command("jump"); ok(p.vel.x > 4.5 and p.vel.y > 6.0 and p.vel.z < -8.5 and not p.grounded and p.gait.breaths() == had, "a jump off it, outwards and up, for nothing: %s" % p.vel); go(0.2); ok(p.gait.mode() == NativeGait.AIR, "away")
	# along buildings, where they stand and not where their tiles end
	t += Vector2i(8, 0); for i in 14: box("wall", Vector2i(t.x, t.y - i))
	var skin := 9.0; for i in 40: if w.solid.ground(Vector3(t.x * 2.0 + 3.0 - i * 0.05, at.y + 1.0, at.z - 5.0), 0.0).y > 0.0: skin = t.x * 2.0 + 3.0 - i * 0.05 - 0.28; break   # where it begins
	for fps: float in [30.0, 60.0, 240.0]:
		put(Vector3(skin + 0.7, at.y + 0.8, at.z), 0.0, Vector3(0, 1, -8.2), false); keys([KEY_W, KEY_SHIFT]); var x := {gap = 0.0, jolt = 0.0, last = [p.pos, p.pos]}
		var long := go(3.0, fps, func(s): x.gap = maxf(x.gap, absf(p.pos.x - skin - 0.45)) if s > 0.4 else 0.0; x.jolt = maxf(x.jolt, ((p.pos - x.last[0]) - (x.last[0] - x.last[1])).length() * fps) if s > 0.1 and not p.grounded else x.jolt; x.last = [p.pos, x.last[0]]; return s > 0.1 and p.gait.mode() != NativeGait.WALL)
		ok(long > 1.2 and x.gap < 0.15 and x.jolt < 1.5, "along a rampart for %.2f s at %d, %.2f m off, %.2f m/s in one picture" % [long, fps, x.gap, x.jolt])
	t -= Vector2i(8, 0)
	# jumped off without a run: the first for nothing, then half a breath each
	put(Vector3(t.x * 2.0 + 0.8, at.y + 2.0, at.z - 6.0), 0.0, Vector3.ZERO, false); keys([]); var off := 0; for i in 10: p.pos = Vector3(t.x * 2.0 + 0.8, at.y + 2.0, at.z - 6.0); p.vel = Vector3.DOWN; p.deeds.command("jump"); off += int(p.vel.x > 4.0)
	ok(off == 7 and p.gait.breaths() < 0.01 and w.hud._gasp == 1.0, "off a wall within reach seven times: %d, %.2f" % [off, p.gait.breaths()]); close()

## The feet of whoever runs along a wall meet it, the hand brushes along, and for a friend it is as far away as for yourself.
func test_gait_feet() -> void:
	open(); p.view.first_person = false; var me := {fig = w.figs.nat.spawn(0, 1.0), pos = p.pos, yaw = 0.0, look = 0.0, shield = null, spd = 0.0, vel = Vector3.ZERO, tag = null, beat = NativeBeat.new(), track = NativeTrack.new(), on = 0, seat = 0, frame = 0, anim = 0, vehicle = 0, worm = 0, dead = false, sh = false, pitch = 0.0}; w.ents.people[w.my_id] = me
	var at := dry(); var t := Factory.tile(at); for i in 20: w.fac.add("panel", Vector2i(t.x, t.y - i), 0)
	for right in [false, true]: for skip in [-1, 0, 1]:
		var c := cliff(0.14, 0.32, 30.0, right, skip) if skip >= 0 else []; var sg := -1.0 if right else 1.0; var x := {feet = [9.0, 9.0], hand = 9.0, off = 0.0, on = 0}; if skip >= 0 and c.is_empty(): continue
		if skip < 0: put(Vector3(t.x * 2.0 + 0.8 * sg, at.y + 1.6, at.z), 0.0, Vector3(0, 3, -8.2), false)
		else: var out := Vector3(-c[1].z, 0, c[1].x) * sg; put(c[0] + out * 0.9, atan2(-c[1].x, -c[1].z), c[1] * 8.0 - out + Vector3.UP * 3.0, false)
		@warning_ignore("integer_division")
		keys([KEY_W, KEY_SHIFT]); go(1.4, 60.0, func(s):
			if skip >= 0: p.yaw = along(right)
			w.ents._up_person(w.my_id, me, 1.0 / 60.0); w.figs.nat.update(1.0 / 60.0, p.pos, 100.0, [], 1); if p.gait.mode() != NativeGait.WALL or s < 0.4: return
			x.on += 1; x.off = maxf(x.off, absf(p.walls.wall_gap - w.ents._wall_by(p.pos, p.body_yaw, not right))); var l: PackedFloat32Array = w.figs.nat.limbs(p.pos, 3.0)
			@warning_ignore("integer_division")
			for k in l.size() / 5:   # ankles 0 and 1, the hands 6 and 7
				var j: int = (int(l[k * 5]) & 4095) - me.fig * 16; var spot := Vector3(l[k * 5 + 1], l[k * 5 + 2], l[k * 5 + 3]); var d: float = sg * (spot.x - t.x * 2.0) - PlayerWalls.PANE if skip < 0 else (spot.y - w.terrain.height(spot.x, spot.z)) * (w.terrain.nat.face(spot.x, spot.z) as Vector4).y
				if j in [0, 1]: x.feet[j] = minf(x.feet[j], d)
				elif j == (7 if right else 6): x.hand = minf(x.hand, d))
		if x.on < 20: continue
		var tight := 0.04 if skip < 0 else 0.11; ok(x.feet.all(func(d): return absf(d - 0.1) < tight) and absf(x.hand - 0.02) < tight, "an ankle's height and a hand off the wall, no more and no less: %s %.2f, %d" % [x.feet, x.hand, skip]); ok(x.off < 0.06, "a friend's feet, too: %.2f" % x.off)
	# down into a slide and a dash from any step of a run: no foot through the ground on the way
	var depth := 9.0; var q := at; for act: int in [Figures.SLIDE, Figures.DODGE]: for phase in 12:
		for i in 60 + phase * 3 + 24:
			var on: bool = i >= 60 + phase * 3; q = at + Vector3(0, 0, -i * 8.2 / 60.0); q.y = w.terrain.height(q.x, q.z); w.figs.nat.put(me.fig, q, 0.0, 0.0, act if on else Figures.IDLE, 8.2, 0.0, 0, 0.0, 0.0); w.figs.nat.update(1.0 / 60.0, q, 100.0, [], 1); if not on: continue
			@warning_ignore("integer_division")
			var l: PackedFloat32Array = w.figs.nat.limbs(q, 3.0); for k in l.size() / 5: if (int(l[k * 5]) & 4095) - me.fig * 16 in [0, 1]: depth = minf(depth, l[k * 5 + 2] - w.terrain.height(l[k * 5 + 1], l[k * 5 + 3]))
	ok(depth > 0.03, "an ankle never lower than a lying foot is wide: %.3f" % depth)
	w.ents.people.erase(w.my_id); close()

func test_gait_vault() -> void:
	open(); var at := dry(); var t := Factory.tile(at) - Vector2i(0, 4); var b := box("crate", t); var top: float = b.data.xf.origin.y + Data.TOP.crate; var mid := Vector3(b.center().x, at.y, b.center().y + b.size)
	for fps: float in [30.0, 60.0, 240.0]:
		put(mid + Vector3(0, 0, 5)); keys([KEY_W, KEY_SHIFT]); go(0.35, fps); p.deeds.command("jump"); var poses := {}; var took := go(2.0, fps, func(_t): poses[p.anim & 31] = 1; return p.grounded and p.pos.y > top - 0.05); ok(took < 1.0 and poses.has(Figures.VAULT), "onto a crate at %d: %.2f s, %.2f of %.2f" % [fps, took, p.pos.y, top]); ok(hv() > 7.0, "and on at %.1f m/s" % hv())
	put(mid + Vector3(0, 0, 0.6)); keys([KEY_W]); p.deeds.command("jump"); go(0.5); ok(p.pos.y > top - 0.05 or p.pos.z < t.y * 2.0, "from a stand before it: %s" % p.pos)
	put(mid + Vector3(0, 0, 0.6)); keys([KEY_W]); go(1.0); ok(p.grounded and p.pos.y < at.y + 0.3 and p.pos.z > mid.z - 0.5 and p.ground.surface(p.pos).size() < 3, "only walking one stays below: %s" % (p.pos - mid)); keys([KEY_W, KEY_SPACE]); go(0.6); ok(p.pos.y > top - 0.1 or p.pos.z < t.y * 2.0, "the held key climbs")
	# a hall: no way up from inside, from outside only off its wall
	var r := t + Vector2i(8, 0); for y in 3: for x in 3: w.fac.add("floor", r + Vector2i(x, y), 0); w.fac.add("roof", r + Vector2i(x, y), 0)
	for i in 3: w.fac.add("panel", r + Vector2i(0, i), 0); w.fac.add("panel", r + Vector2i(3, i), 0); w.fac.add("panel", r + Vector2i(i, 0), 1); w.fac.add("panel", r + Vector2i(i, 3), 1)
	var level: float = w.fac.level_at(r); var high := [0.0]; var hall := Vector3(r.x * 2.0 + 3.0, level, r.y * 2.0 + 3.0); box("crate", r + Vector2i(0, 1), 0, level - w.terrain.at((Vector2(r) + Vector2(0.5, 1.5)) * 2.0).y)
	put(hall); p.yaw = PI * 0.5; keys([KEY_W, KEY_SHIFT, KEY_SPACE]); go(6.0, 60.0, func(s):
		high[0] = maxf(high[0], p.pos.y); if fmod(s, 0.15) < 0.017: p.deeds.command("jump")
		if fmod(s, 1.5) < 0.017: p.yaw += PI * 0.5)
	ok(high[0] + Player.TALL <= level + Data.ROOM_H + 0.01, "never through the roof: %.2f" % (high[0] - level)); ok(Rect2(r.x * 2.0, r.y * 2.0, 6, 6).has_point(p.p2()), "nor through a wall: %s" % p.p2())
	put(Vector3(hall.x, at.y, hall.z + 4.0)); keys([KEY_W]); go(0.3); p.deeds.command("jump"); var up := [p.pos.y]; go(1.0, 60.0, func(_t): up[0] = maxf(up[0], p.pos.y)); ok(p.grounded and up[0] < level + 1.4, "a jump alone is too low: %.2f" % (up[0] - level)); p.deeds.command("jump")
	go(3.0, 60.0, func(_t):
		if p.grounded and p.pos.y > level + 2.0: return true
		if not p.grounded and p.vel.y < 0.5 and p.walls.beside(): p.deeds.command("jump"))
	go(0.3); keys([]); go(0.3); ok(p.grounded and absf(p.pos.y - level - Data.ROOM_H - 0.25) < 0.05, "off its wall one gets up there: %.2f" % (p.pos.y - level))
	close()

## What speed and height are worth together. Feet on a slope also rise.
func power() -> float:
	var v := p.vel; var f: Vector4 = w.terrain.nat.face(p.pos.x, p.pos.z); if p.grounded and not p.swims and f.y > 0.3: v.y = -(f.x * v.x + f.z * v.z) / f.y
	return v.length_squared() * 0.5 + Gd.fall * p.pos.y
## At 60 m/s nothing gives way.
func test_gait_fast() -> void:
	open(); var at := dry(); var t := Factory.tile(at) - Vector2i(0, 8)
	for i in range(-6, 7): w.fac.add("panel", t + Vector2i(i, 0), 1)
	var m := box("refinery", t + Vector2i(20, 0)); var c := cliff(0.14, 0.32, 20.0); var out := Vector3(-c[1].z, 0, c[1].x); var foot: Vector3 = c[0] + out * 9.0
	for fps: float in [20.0, 60.0, 240.0]: for up in [0.0, 1.0]:
		put(Vector3(at.x, at.y + up, t.y * 2.0 + 4.0), 0.0, Vector3(3, 0, -60), up == 0.0); keys([KEY_W, KEY_SHIFT]); go(0.5, fps); ok(p.pos.z > t.y * 2.0 and absf(p.vel.z) < 1.0, "a wall at %d: %s %s" % [fps, p.pos, p.vel])
		put(Vector3(m.center().x, at.y + up, m.center().y + m.size + 4.0), 0.0, Vector3(0, 0, -60), up == 0.0); go(0.5, fps, func(_t): return p.climbing.way_over.size() > 0); ok(p.pos.z > m.center().y, "a machine at %d: %s" % [fps, p.pos])
		put(Vector3(foot.x, w.terrain.height(foot.x, foot.z) + up, foot.z), atan2(out.x, out.z), out * -60.0, up == 0.0); var y := [p.pos.y, 0.0, 0.0]; go(0.4, fps, func(_t): y[1] = maxf(y[1], (p.pos.y - y[0]) * fps); y[2] = maxf(y[2], w.terrain.height(p.pos.x, p.pos.z) - p.pos.y); y[0] = p.pos.y); ok(y[1] < 62.0, "a cliff lifts nobody: %.0f m/s up at %d" % [y[1], fps]); ok(y[2] < 0.05, "and nobody is in it: %.2f" % y[2])
	# every building, met by the whole body in the air and on the ground, from all sides and at once from very near: nobody gets into it
	var bad := []; var hits := 0; var dice := RandomNumberGenerator.new(); dice.seed = 6; keys([KEY_W, KEY_SHIFT]); var site := t + Vector2i(8, 0)
	for k: String in Solid.kinds():
		var b := box(k, site, dice.randi() % 4); var mid := w.terrain.at(b.center())
		for i in 12:
			var d := Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU); var q := mid - d * (b.size + 3.0) + d.cross(Vector3.UP) * dice.randf_range(-0.8, 0.8) * b.size; p.feet.loose = 0; put(w.terrain.at(Vector2(q.x, q.z)) + Vector3.UP * (i % 3), atan2(-d.x, -d.z), d * 60.0, i % 3 == 0)
			if w.solid.caught(p.pos, Solid.STEP): continue
			go(0.3, 30.0 if i % 2 else 60.0, func(_t):
				if p.pos.distance_to(mid) < 15.0 and not p.climbing.way_over and w.solid.caught(p.pos, Solid.STEP) and not (p.feet.loose and w.solid.pent(p.pos, p.ground.low_at(p.pos), Solid.HOP)): bad.append([k, i, p.pos - mid, p.vel])
				return hv() < 40.0); hits += int(hv() < 40.0 or p.climbing.way_over.size() > 0)
		w.solid.drop_it(b.id); w.fac.remove(b)
	ok(bad.is_empty() and hits > 150, "60 m/s into every building: %d stopped, %d in it: %s" % [hits, bad.size(), bad.slice(0, 8)])
	put(Vector3(960, w.terrain.height(999, 40) + 30.0, 40), -PI * 0.5, Vector3(60, 0, 0), false); keys([KEY_W, KEY_SHIFT]); go(1.5); ok(p.pos.x > Player.EDGE - 1.0 and p.pos.x <= Player.EDGE and absf(p.vel.x) < 1.0 and p.pos.is_finite(), "the end of the world: %s %s" % [p.pos, p.vel])
	# over crests and through hollows, wherever it leads
	var r := RandomNumberGenerator.new(); r.seed = 4; var depth := [0.0]; var rise := [0.0]; for i in 40:
		var q := Vector2(r.randf_range(-800, 800), r.randf_range(-800, 800)); var a := r.randf() * TAU; put(w.terrain.at(q), a, Vector3(-sin(a), 0, -cos(a)) * 60.0); keys([KEY_W, KEY_SHIFT] if i % 2 else [KEY_W, KEY_SHIFT, KEY_C]); var e0 := power()
		go(1.5, 60.0 if i % 3 else 25.0, func(_t): depth[0] = maxf(depth[0], w.terrain.height(p.pos.x, p.pos.z) - p.pos.y); rise[0] = maxf(rise[0], power() - e0)); ok(p.pos.is_finite(), "somewhere: %s" % p.pos)
	ok(depth[0] < 0.05, "never under the ground: %.2f" % depth[0]); ok(rise[0] < 150.0, "nor out of nothing up a hill: %.0f" % rise[0])
	close()

## Who walks gets up every slope as slowly as ever, and out of every hole.
func test_gait_climb() -> void:
	open(); for lo: Array in [[0.45, 0.66], [0.14, 0.32]]: for skip in 3:
		var c := cliff(lo[0], lo[1], 10.0, false, skip); if c.is_empty(): continue
		var out := Vector3(-c[1].z, 0, c[1].x); var foot: Vector3 = c[0] + out * 7.0; foot.y = w.terrain.height(foot.x, foot.z)
		for run in [false, true]:
			put(foot, atan2(out.x, out.z)); keys([KEY_W, KEY_SHIFT] if run else [KEY_W]); var fast := [0.0, p.pos.y]; var t := go(30.0, 60.0, func(_t): fast[0] = maxf(fast[0], (p.pos.y - fast[1]) * 60.0); fast[1] = p.pos.y; return p.pos.y > c[0].y + 2.0)
			ok(p.pos.y > c[0].y + 2.0, "up a face of %s in %.1f s, from %.1f to %.1f" % [lo, t, foot.y, p.pos.y]); ok(fast[0] < 9.0, "slowly: %.1f m/s" % fast[0]); ok(t > (p.pos.y - foot.y) / 7.0, "no lift: %.1f m in %.1f s" % [p.pos.y - foot.y, t])
	# the palm catapult throws as it did, and tells where it came down
	put(dry()); keys([]); var b := box("catapult", Factory.tile(dry()) + Vector2i(12, 0)); p.flight.launch(b); var from := p.pos; var v := p.vel; go(1.0); ok(p.flight.launched and p.pos.distance_to(from + v + Vector3.DOWN * 9.5) < 0.2, "thrown: %s" % (p.pos - from - v)); go(8.0); ok(p.grounded and not p.flight.launched, "and down again")
	close()

## Hand over hand up rock by walking into it, as far as it goes, and never through it.
func test_gait_hands() -> void:
	open(); var tops := 0; var tries := 0
	for skip in 6:
		var piece := cliff(0.12, 0.30, 8.0, false, skip); if piece.is_empty(): continue
		var outward := Vector3(-piece[1].z, 0, piece[1].x); var spot: Vector3 = piece[0] + outward * 7.0; spot.y = w.terrain.height(spot.x, spot.z)
		for fps: float in [30.0, 60.0, 240.0]:
			for run in [false, true]:
				put(spot, atan2(outward.x, outward.z)); keys([KEY_W, KEY_SHIFT] if run else [KEY_W]); var x := {on = 0, deep = 9.0, fast = 0.0, was = p.pos, flips = 0, held = false, pose = {}}; tries += 1
				var t := go(20.0, fps, func(_t):
					x.deep = minf(x.deep, p.pos.y - w.terrain.height(p.pos.x, p.pos.z)); if p.clings(): x.on += 1; x.pose[p.anim & 31] = 1; x.fast = maxf(x.fast, p.pos.y - x.was.y - Gd.climb * Gd.climb_run / fps)
					x.flips += int(p.clings() != x.held); x.held = p.clings(); x.was = p.pos; return p.grounded and p.pos.y > piece[0].y + 2.5)
				tops += int(p.pos.y > piece[0].y + 2.5); print("  cliff %d at %d%s: %.1f m in %.1f s, held %.1f s, changed %d times, %.2f m too much, %.2f deep, breath %.1f, mode %d" % [skip, fps, " run" if run else "", p.pos.y - spot.y, t, x.on / fps, x.flips, x.fast, x.deep, p.gait.breaths(), p.gait.mode()])
				ok(x.on > 0.3 * fps, "the hands take hold: %d" % x.on); ok(x.deep > -0.05, "never in it: %.2f" % x.deep); ok(x.fast < 0.13, "no faster than hands go: %.2f m at once" % x.fast); ok(x.pose.keys() == [Figures.CLIMB], "as on a ladder: %s" % [x.pose]); ok(x.flips <= 6, "no wavering: %d" % x.flips)
	ok(tries > 12 and tops == tries, "up every one of them: %d of %d" % [tops, tries])
	# without breath one goes on slowly, still one gets it back, and the keys end it
	var c := cliff(0.12, 0.30, 8.0); var out := Vector3(-c[1].z, 0, c[1].x); var foot: Vector3 = c[0] + out * 7.0; foot.y = w.terrain.height(foot.x, foot.z)
	var up := func() -> void: put(foot, atan2(out.x, out.z)); keys([KEY_W]); go(8.0, 60.0, func(_t): return p.clings() and p.pos.y > foot.y + 2.5)
	up.call(); ok(p.clings() and not p.able() and not p.hands() and not p.signs.loud(), "busy and quiet"); p.builder.set_build("crate"); ok(p.builder.build == "", "nothing is built up there"); keys([]); var at := p.pos; p.gait.spend(2.0); var b := p.gait.breaths(); go(2.0); ok(p.clings() and p.pos.distance_to(at) < 0.15 and p.gait.breaths() > b + 0.4, "rests in the rock: %.2f m, %.2f" % [p.pos.distance_to(at), p.gait.breaths() - b])
	keys([KEY_A]); go(0.6); ok(p.clings() and Vector2(p.pos.x - at.x, p.pos.z - at.z).length() > 1.0 and absf(p.pos.y - at.y) < 0.3, "sideways: %s" % (p.pos - at)); p.gait.spend(-9.0); at = p.pos; keys([KEY_S]); go(0.4); ok(p.pos.y < at.y - 0.7, "down: %.2f" % (p.pos.y - at.y)); go(6.0, 60.0, func(_t): return p.grounded); ok(p.grounded and not p.clings(), "onto the ground")
	up.call(); keys([]); p.deeds.command("jump"); ok(not p.clings() and p.vel.dot(out) > 4.0 and p.vel.y > 6.0, "a leap off it: %s" % p.vel); up.call(); keys([KEY_C]); go(0.1); ok(not p.clings(), "let go")
	up.call(); p.act = 0; p.pace = 0.5; go(0.1); ok(not p.clings(), "nobody climbs who is heavy"); close()
## Where a cliff ends in a steep foot the feet take over on the way down. The hands held the last of the wall for good there, with the ground right under the feet.
func test_gait_foot() -> void:
	open(); var bad := []
	for q: Array in [[453.38, 416.71, 1.679], [397.81, -96.28, -2.714], [408.66, -496.94, -0.606], [303.67, 85.46, 1.163], [-387.26, 121.42, 0.762], [-114.92, -382.86, -1.443]]:
		put(w.terrain.at(Vector2(q[0], q[1])) + Vector3.UP * 2.5, q[2], Vector3.ZERO, false); p.gait.grab(true); keys([KEY_W]); go(0.1); ok(p.clings(), "on the wall at %s" % p.pos)
		go(8.0, 60.0, func(_t): return p.hands() and p.grounded); if not p.hands() or not p.grounded: bad.append(p.pos)
	ok(bad.is_empty(), "down every cliff onto one's feet, but not at %s" % [bad]); close()
## The walls of the caverns are there to be dug: the hands take no hold of them, neither walking into them nor at a leap.
func test_gait_below() -> void:
	open(); var halls: Array = Array(w.terrain.nat.halls()).slice(0, 3); var walls := 0; var held_ := 0; var rose := 0.0
	for h: Vector3 in halls:
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0)
			for jumps in [false, true]:
				var at: Vector3 = w.terrain.at(Vector2(h.x, h.z) + d * h.y * 0.5); put(at, atan2(-d.x, -d.y)); keys([KEY_W, KEY_SPACE] if jumps else [KEY_W]); var x := {on = 0}
				go(4.0, 60.0, func(t: float): x.on += int(p.clings()); if jumps and fmod(t, 1.0) < 0.016: p.deeds.command("jump"))
				held_ += x.on; walls += int(w.terrain.nat.wall(p.pos, Gd.climb_reach, Gd.climb_from).w > 0.0); if not jumps: rose = maxf(rose, p.pos.y - at.y)
	ok(walls > 20, "up against the rock %d times of 48" % walls); ok(held_ == 0, "no hold in it: %d" % held_); print("  rose %.1f m at most" % rose); close()
## What is built takes a leap at it, the held key and breath.
func test_gait_grip() -> void:
	open(); var at := dry(); var t := Factory.tile(at) - Vector2i(0, 8); var b := box("silo", t); var top := 0.0; var mid := Vector3(b.center().x, at.y, b.center().y + b.size + 1.0)
	for i in 80: top = maxf(top, w.solid.ground(Vector3(b.center().x, at.y + 30.0, b.center().y + b.size - i * 0.05), 0.0).x)
	for fps: float in [30.0, 60.0, 240.0]:
		put(mid + Vector3(0, 0, -1)); keys([KEY_W, KEY_SPACE]); p.deeds.command("jump"); var x := {on = 0}; var took := go(9.0, fps, func(_t): x.on += int(p.clings()); return p.grounded and p.pos.y > at.y + 2.5); print("  a granary %.1f m high at %d: %.1f m in %.1f s, held %.1f s, breath %.1f" % [top - at.y, fps, p.pos.y - at.y, took, x.on / fps, p.gait.breaths()]); ok(x.on > 0.2 * fps and p.pos.y > at.y + 2.5 and p.grounded, "up a granary at %d: %.2f" % [fps, p.pos.y - at.y]); keys([KEY_SPACE]); p.vel = Vector3.ZERO; x.up = 0.0; go(0.4, fps, func(_t): x.up = maxf(x.up, p.vel.y); return false); ok(x.up < 2.0, "the key that brought one up does not hop: %.1f" % x.up); keys([]); go(0.3, fps); keys([KEY_SPACE]); x.up = 0.0; go(0.3, fps, func(_t): x.up = maxf(x.up, p.vel.y); return false); ok(x.up > 4.0, "pressed anew it does: %.1f" % x.up)
	put(mid + Vector3(0, 0, -1)); keys([KEY_W]); p.deeds.command("jump"); go(1.5, 60.0, func(_t): return p.clings()); ok(not p.clings(), "not without the key"); go(1.0); ok(not p.clings() and p.pos.y < at.y + 1.0, "nor by walking into it")
	# the wall of a hall: too high for one go, and smooth to its end
	var q := t + Vector2i(14, 0); for i in 8: w.fac.add("panel", q + Vector2i(i, 0), 1)
	var hall := Vector3(q.x * 2.0 + 8.0, at.y, q.y * 2.0 + 1.5); var hang := func() -> void: put(hall); keys([KEY_W, KEY_SPACE]); p.deeds.command("jump"); go(1.5, 60.0, func(_t): return p.clings())
	hang.call(); print("  a panel %.1f m high: %s, mode %d" % [Data.ROOM_H, p.pos - hall, p.gait.mode()])
	if p.clings():
		keys([]); var y := p.pos.y; var b0 := p.gait.breaths(); go(1.0); ok(absf(p.pos.y - y) < 0.25 and p.gait.breaths() < b0 - 0.01 and p.gait.breaths() > b0 - 0.15, "holding on takes a little: %.3f, %.2f m" % [b0 - p.gait.breaths(), p.pos.y - y]); p.gait.spend(9.0); go(0.1); ok(not p.clings(), "without breath one falls"); keys([KEY_W, KEY_SPACE]); go(0.2); ok(not p.clings(), "and gets no hold before there is some")
		hang.call(); keys([KEY_D]); go(6.0, 60.0, func(_t): return not p.clings()); ok(p.clings() and p.pos.x < q.x * 2.0 + 16.6 and p.pos.x > q.x * 2.0 + 14.0, "to the end of it and no further: %.2f" % (p.pos.x - q.x * 2.0))
	# whatever stands about: up it or not, nobody ends in it or hangs in the air
	var up := []; var not_ := []; var k := 0
	for type: String in ["hub", "garage", "refinery", "mast", "reactor", "wall", "windtrap", "barracks", "smelter", "assembler", "statue", "study", "generator", "turret"]:
		var o := box(type, t + Vector2i(-10, -10) - Vector2i(0, k * 8)); k += 1; var from := w.terrain.at(o.center() + Vector2(0, o.size + 1.2)); put(from); keys([KEY_W, KEY_SPACE]); p.deeds.command("jump"); var x := {inside = 0, y = 0.0, air = 0}
		go(7.0, 60.0, func(_t): x.y = maxf(x.y, p.pos.y - from.y); x.inside += int(p.solid.caught(p.pos, Solid.STEP)); x.air += int(p.clings() and p.walls.beside(false, true) == Vector3.ZERO); return p.pos.z < from.z - o.size * 2.0 - 2.0)
		(up if x.y > 1.7 else not_).append("%s %.1f" % [type, x.y]); ok(x.inside == 0 and x.air < 3, "%s: %d pictures in it, %d with nothing in the hands" % [type, x.inside, x.air])
	print("  up %s, not up %s" % [up, not_]); ok(up.size() >= 8, "most of what is built: %s" % [up]); close()

## Whoever jumps at a cliff comes down it, and is not set down at its foot in one picture. Over its lip one climbs on the rock and not through it.
func test_gait_lips() -> void:
	open(); var worst := [0.0, 0.0]; var over := 0; var tries := 0; var held_ := [0]
	for lo: Array in [[0.14, 0.32], [0.20, 0.38], [0.40, 0.66]]: for skip in 8:
		var c := cliff(lo[0], lo[1], 10.0, false, skip); if c.is_empty(): continue
		var out := Vector3(-c[1].z, 0, c[1].x); var yaw := atan2(out.x, out.z)
		for far: float in [6.0, 7.5, 9.0]: for fps: float in [60.0, 144.0]:
			var foot: Vector3 = c[0] + out * far; foot.y = w.terrain.height(foot.x, foot.z); put(foot, yaw); keys([KEY_W, KEY_SHIFT]); go(0.4, fps); var y := [p.pos.y, p.vel.y]; tries += 1
			for k in 3: p.deeds.command("jump"); go(0.9, fps, func(_t): worst[0] = maxf(worst[0], y[0] - p.pos.y - maxf(-y[1], 9.0) / fps); y[0] = p.pos.y; y[1] = p.vel.y)
	# where a face ends within reach of the arms, all over the garden
	var dice := RandomNumberGenerator.new(); dice.seed = 8; var nat := w.terrain.nat; for i in 40000:
		var at := Vector2(dice.randf_range(-700, 700), dice.randf_range(-700, 700)); var f: Vector4 = nat.face(at.x, at.y); if f.y > 0.36: continue
		var out := Vector3(f.x, 0, f.z).normalized(); if (nat.face(at.x - out.x * 1.1, at.y - out.z * 1.1) as Vector4).y < 0.72: continue
		put(Vector3(at.x, w.terrain.height(at.x, at.y) + 0.3, at.y), atan2(out.x, out.z), out * -2.0, false); keys([KEY_W, KEY_SPACE]); held_[0] = 0
		go(0.6, 144.0, func(_t): if p.climbing.way_over: held_[0] += 1; worst[1] = maxf(worst[1], w.terrain.height(p.pos.x, p.pos.z) - p.pos.y)); over += int(held_[0] > 0); if over > 60: break
	print("  %d jumps at cliffs: at most %.2f m at once; %d over the lip: %.2f m in the rock" % [tries, worst[0], over, worst[1]]); ok(tries > 60 and worst[0] < 0.46, "no jump at a cliff ends at its foot at once: %.2f m of %d" % [worst[0], tries]); ok(over > 8 and worst[1] < 0.01, "over the lip and never in it: %.2f m of %d" % [worst[1], over]); close()

## Whatever takes the body ends what it was doing: nobody rides unhurt because of a dash before it, nor plants a horn after it.
func test_gait_ends() -> void:
	open(); put(dry()); keys([KEY_W]); p.deeds.command("roll"); ok(p.dodge_t > 0.3, "unhurt in a dash"); p.tools.stake = Vector2i(3, 3); p.tools.kneel_t = 0.9; p.blade.due = 0.2; p.tools.do_t = 0.5; p.act = Figures.HEAVY
	p.unbind(); ok(p.dodge_t == 0.0 and p.tools.stake.x == 9999 and p.tools.kneel_t == 0.0 and p.blade.due < 0.0 and p.tools.do_t == 0.0 and p.act == 0, "and nothing of it afterwards: %s" % [[p.dodge_t, p.tools.stake, p.tools.kneel_t, p.blade.due, p.tools.do_t, p.act]])
	close()

## Whoever stands on a machine when somebody builds a roof into them gets away, on foot and by a jump, and nobody gets into one from the machine beside it.
func test_gait_roof() -> void:
	open(); var stuck := []; var tried := 0; var site := Factory.tile(dry()) - Vector2i(0, 8)
	for k: String in Solid.kinds():
		var s: int = Data.BUILDINGS[k].size; if s > 4: continue
		var b := box(k, site); var mid := w.terrain.at(b.center())
		for i in 9:
			@warning_ignore("integer_division")
			var at := mid + Vector3((i % 3 - 1) * s * 0.6, 0, (i / 3 - 1) * s * 0.6); var g: float = w.solid.ground(at + Vector3.UP * 20.0, 0.0).x; if g < mid.y + 1.4 or g > mid.y + 3.8: continue
			var roofs := []; for y in s: for x in s: roofs.append(w.fac.add("roof", site + Vector2i(x, y), 0))
			var floor_to: float = roofs[0].level + Data.ROOM_H; if g + Player.TALL <= floor_to or g > floor_to - 0.3: for r in roofs: w.fac.remove(r)
			if not w.fac.all.has(roofs[0].id): continue
			tried += 1; p.feet.loose = 0; put(Vector3(at.x, g, at.z), i * 0.7); p.ground.built = true; keys([KEY_W, KEY_SHIFT]); var from := p.pos; go(1.5)
			for q in 8: if Vector2(p.pos.x - from.x, p.pos.z - from.z).length() < 0.8: p.yaw += PI * 0.25; p.deeds.command("jump" if q % 2 else "roll"); go(0.7)
			if Vector2(p.pos.x - from.x, p.pos.z - from.z).length() < 0.8: stuck.append([k, i, p.pos - from, g - mid.y])
			for r in roofs: w.fac.remove(r)
		w.solid.drop_it(b.id); w.fac.remove(b)
	ok(tried > 20 and stuck.is_empty(), "nobody is held under a roof: %d of %d, %s" % [stuck.size(), tried, stuck.slice(0, 8)])
	# a step up under it: only where there is room for the head
	var t := site + Vector2i(8, 0); var level: float = w.fac.add("roof", t, 0).level; w.fac.add("roof", t + Vector2i(0, 1), 0).level = level; w.solid.shape("step", 1, PackedVector3Array([Vector3(-1, 2.5, -1), Vector3(1, 2.5, -1), Vector3(1, 2.5, 1), Vector3(-1, 2.5, -1), Vector3(1, 2.5, 1), Vector3(-1, 2.5, 1)])); w.solid.shape("low", 1, PackedVector3Array([Vector3(-1, 2.1, -1), Vector3(1, 2.1, -1), Vector3(1, 2.1, 1), Vector3(-1, 2.1, -1), Vector3(1, 2.1, 1), Vector3(-1, 2.1, 1)]))
	var c := (Vector2(t) + Vector2(0.5, 0.5)) * 2.0; w.solid.put(-1, "step", t, 1, Transform3D(Basis.IDENTITY, Vector3(c.x, level, c.y))); w.solid.put(-2, "low", t + Vector2i(0, 1), 1, Transform3D(Basis.IDENTITY, Vector3(c.x, level, c.y + 2.0))); put(Vector3(c.x, level + 2.1, c.y + 2.0)); p.ground.built = true; keys([KEY_W]); go(1.0)
	ok(p.pos.z > c.y + 1.0 and p.pos.y < level + 2.2, "no step into a roof: %s" % (p.pos - Vector3(c.x, level, c.y))); keys([KEY_S]); go(1.0); ok(p.pos.z > c.y + 3.0, "and back"); close()

## Up a stair of slabs in a closed room: whatever the height of the last one is, the head stays under the roof.
func test_gait_stair() -> void:
	open(); var r := Factory.tile(dry()) - Vector2i(2, 12); for y in 5: for x in 5: w.fac.add("floor", r + Vector2i(x, y), 0); w.fac.add("roof", r + Vector2i(x, y), 0)
	for i in 5: w.fac.add("panel", r + Vector2i(0, i), 0); w.fac.add("panel", r + Vector2i(5, i), 0); w.fac.add("panel", r + Vector2i(i, 0), 1); w.fac.add("panel", r + Vector2i(i, 5), 1)
	var level: float = w.fac.level_at(r); var slab := func(ident: int, x: int, up: float) -> void:
		var k := "slab%d" % ident; var a := Vector3(-1, up, -1); var b := Vector3(1, up, -1); var c := Vector3(1, up, 1); var d := Vector3(-1, up, 1); w.solid.shape(k, 1, PackedVector3Array([a, b, c, a, c, d])); w.solid.put(-ident, k, r + Vector2i(x, 2), 1, Transform3D(Basis.IDENTITY, Vector3((r.x + x) * 2.0 + 1.0, level, r.y * 2.0 + 5.0)))
	var id := 1; for edge: float in [2.299, 2.302, 2.304, 2.306, 2.307, 2.309, 2.312]:
		var steps := [2.0, edge, 2.8, 3.3, 3.5]; for x in 5: slab.call(id + x, x, steps[x])
		for fps: float in [30.0, 60.0, 240.0]:
			p.feet.loose = 0; put(Vector3(r.x * 2.0 + 1.0, level + 2.0, r.y * 2.0 + 5.0), -PI * 0.5); p.ground.built = true; keys([KEY_W, KEY_SHIFT]); var high := [0.0]; go(2.5, fps, func(_t): high[0] = maxf(high[0], p.pos.y - level)); ok(high[0] < 2.32, "under the roof on a slab at %.3f, %d pictures: %.3f" % [edge, fps, high[0]])
		for x in 5: w.solid.drop_it(-(id + x))
		id += 5
	close()

## Nobody climbs through something solid: on every building, from all sides. And they still climb.
func test_gait_through() -> void:
	open(); var site := Factory.tile(dry()) - Vector2i(0, 8); var dice := RandomNumberGenerator.new(); dice.seed = 11; var all := 0; var bad := []; keys([KEY_W])
	for k: String in Solid.kinds(): for rot in 4:
		var b := box(k, site, rot); var mid := w.terrain.at(b.center())
		for i in 16:
			var d := Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU); var q := mid - d * (b.size + 3.0) + d.cross(Vector3.UP) * dice.randf_range(-0.9, 0.9) * b.size; p.feet.loose = 0; put(w.terrain.at(Vector2(q.x, q.z)) + Vector3.UP * [0.0, 0.5, 1.2, 2.0][i % 4], atan2(-d.x, -d.z), Vector3.ZERO, i % 4 == 0)
			for s in 80:   # up to it
				var o := p.pos; p.pos = p.walls.round_about(p.feet.go(p.pos, d * 0.1, w.terrain.height(p.pos.x, p.pos.z), 0.0))[0]; p.pos.y = o.y; if p.ground.surface(p.pos).size() > 2 or p.pos.distance_to(o) < 0.05: break
			if p.feet.loose or w.solid.caught(p.pos, Solid.STEP): continue
			p.vel = d * 4.0; if not p.climbing.climbs(d, true): continue
			all += 1; var sec := [0.0]; go(1.0, 120.0, func(_t): sec[0] += float(w.solid.caught(p.pos, Solid.STEP)) / 120.0; return p.climbing.way_over.is_empty()); if sec[0] > 0.03: bad.append([k, rot, i, snappedf(sec[0], 0.01)])
		w.solid.drop_it(b.id); w.fac.remove(b)
	print("  %d climbs onto %d kinds, %d through something" % [all, Solid.kinds().size(), bad.size()]); ok(all > 750, "one climbs as before: %d" % all); ok(bad.is_empty(), "through something solid: %d, %s" % [bad.size(), bad.slice(0, 8)]); close()

## What the rules do beside the ordinary: blows, belts, stone in the way of a blow, breath in a saddle, and the numbers the tests in Rust go by.
func test_gait_rest() -> void:
	open(); var own := {}; var text := FileAccess.get_file_as_string("res://native/src/gait.rs"); var row := text.substr(text.find("fn rules() -> Rules")); row = row.substr(0, row.find("} }")); var re := RegEx.create_from_string("([a-z_]+): (-?[0-9.]+)"); for m in re.search_all(row): own[m.get_string(1)] = float(m.get_string(2))
	row = text.substr(text.find("fn water() -> Water")); row = row.substr(0, row.find("} }")); var wet := 0; for m in re.search_all(row): wet += 1; var k := m.get_string(1); ok(Data.SWIM.has(k) and absf(float(Data.SWIM[k]) - float(m.get_string(2))) < 1e-6, "%s: %s in Data.SWIM, %s in gait.rs" % [k, Data.SWIM.get(k), m.get_string(2)])
	ok(wet == 14 and absf(Data.SWIM.eyes - Data.FLOOD.eyes) < 1e-6, "the numbers of the water: %d" % wet)
	ok(own.size() > 40, "numbers in gait.rs: %d" % own.size()); for k: String in own: ok(Gd.has(k) and absf(float(Gd[k]) - own[k]) < 1e-6, "%s: %s in Data.GAIT, %s in the tests of gait.rs" % [k, Gd.get(k), own[k]])
	put(dry()); keys([KEY_W, KEY_SHIFT]); go(0.5); for i in 5: p.walk.lunge(6.0)
	ok(hv() < Data.PACE.run + 1.5, "blows make nobody fast: %.1f" % hv()); put(dry()); keys([]); p.walk.lunge(6.0); ok(hv() > 5.0, "but carry who stands: %.1f" % hv())
	put(dry(), 0.0, Vector3(0, 0, -30), false); p.walk.lunge(6.0); ok(hv() > 29.9, "and slow nobody")
	put(dry()); p.deeds.command("roll"); go(0.5); var b := p.gait.breaths(); p.gait.rest(2.25); ok(absf(p.gait.breaths() - b - 0.5) < 0.01, "breath comes back in a saddle"); p.unbind(); ok(absf(p.gait.breaths() - b - 0.5) < 0.01, "and nothing takes it away"); ok(p.gait.most() == 3.0, "of three")
	close()
## On a hull that drives and turns the moves are what they are on the ground.
func test_gait_deck() -> void:
	var c: Node = load("res://tests/view_spec.gd").new(); add_child(c); var h: Array = await c.hull_(); w = h[0]; var e: Sim.Ent = h[2]; p = h[3]; var f = h[5]; w.set_process(false); Net.set_process(false); var acc := [0.0]; var modes := {}
	var play := func(sec: float, each := Callable()) -> void: for i in int(sec * 60.0):
		acc[0] += 1.0 / 60.0; if acc[0] >= Data.TICK: acc[0] -= Data.TICK; e.yaw += 0.12 * Data.TICK; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 5.0 * Data.TICK; Net._process(Data.TICK)
		w._process(1.0 / 60.0); if each: each.call()
	Net.sim.seats.hold(h[4], e.id, 255); f.put(e.id, Vector3(4, Deck.Y, 9)); play.call(0.5); p.gait.spend(-9.0); var hull := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	p.yaw = hull.call(); keys([KEY_W]); play.call(0.1); var from: Vector3 = f.q; p.deeds.command("roll"); play.call(0.57, func(): modes[p.gait.mode()] = 1); var way: Vector3 = f.q - from; ok(absf(-way.z - 8.0) < 0.6 and absf(way.x) < 0.4 and p.gait.breaths() < 2.2, "a dash along the deck: %s" % way); keys([]); play.call(0.6); ok(hv() < 0.01, "then one stands: %.2f" % hv())
	p.climbing.way_over = [p.pos, p.pos + Vector3(0, 1, -1), 0.0, 0.3, Vector3.ZERO, p.pos]; p.seating.tread(e.id, "deck_on", [e.id, f.q]); ok(p.climbing.way_over.is_empty(), "who gets on in the middle of climbing over something has done with it")
	from = f.q; p.deeds.command("jump"); play.call(0.2); ok(not p.grounded, "a jump"); play.call(0.8); ok(p.grounded and f.q.distance_to(from) < 0.05, "straight down again: %s" % (f.q - from))
	keys([KEY_SPACE]); var ups := [0, 0.0]; play.call(1.6, func(): ups[0] += int(p.vel.y > 0.0 and ups[1] <= 0.0); ups[1] = p.vel.y); ok(ups[0] >= 2, "a held key hops up there: %d" % ups[0]); keys([]); play.call(0.8)
	p.deeds.command("jump"); play.call(0.3); var breath: float = p.gait.breaths(); p.deeds.command("jump"); ok(p.vel.y > 6.0 and p.gait.breaths() < breath - 0.9, "and a jump out of the air"); play.call(1.2)
	p.yaw = hull.call() + PI; keys([KEY_W, KEY_SHIFT]); play.call(0.4); keys([KEY_W, KEY_SHIFT, KEY_C]); play.call(0.2, func(): modes[p.gait.mode()] = 1); ok(p.gait.mode() == NativeGait.SLIDE and hv() > 8.0, "a slide: %.1f" % hv()); p.deeds.command("jump"); play.call(0.1); ok(not p.grounded and hv() > 8.0, "a jump out of it: %.1f" % hv()); keys([]); play.call(2.0)
	ok(not modes.has(NativeGait.WALL) and not modes.has(NativeGait.SURF), "no walls up there: %s" % [modes]); keys([]); Net.set_process(true); c.leave(w); c.queue_free()

## The picture leans, sinks and widens without a jolt, and upright it stays for whoever wants no shaking.
func test_gait_eyes() -> void:
	open(); var at := dry(); var t := Factory.tile(at); for i in 20: w.fac.add("panel", Vector2i(t.x, t.y - i), 0)
	var shook: float = Settings.v.shake; for shake: float in [1.0, 0.0]: for fps: float in [30.0, 60.0, 144.0]:
		Settings.v.shake = shake; put(Vector3(t.x * 2.0 + 0.8, at.y, at.z)); keys([KEY_W, KEY_SHIFT]); go(1.5, fps); p.pos.z = at.z; var x := {roll = 0.0, most = 0.0, fov = 0.0, wide = 0.0, y = 0.0, last = [p.sight.bank.x, p.cam.fov, p.cam.global_position.y - p.pos.y]}
		var look := func(_t) -> void:
			var l := [p.sight.bank.x, p.cam.fov, p.cam.global_position.y - p.pos.y]; x.roll = maxf(x.roll, absf(l[0] - x.last[0]) * fps); x.fov = maxf(x.fov, absf(l[1] - x.last[1]) * fps); x.y = maxf(x.y, absf(l[2] - x.last[2]) * fps); x.most = maxf(x.most, absf(l[0])); x.wide = maxf(x.wide, l[1]); x.last = l
		p.deeds.command("jump"); go(0.6, fps, look); p.deeds.command("jump"); go(1.2, fps, look); keys([KEY_W, KEY_SHIFT, KEY_C]); go(1.0, fps, look); p.deeds.command("roll"); go(0.6, fps, look); p.vel = Vector3(0, 0, 50); go(0.6, fps, look)
		print("  shake %d at %d: leans %.2f, %.2f a second at most, fov %.1f, %.0f a second, eye %.1f m/s" % [shake, fps, x.most, x.roll, x.wide, x.fov, x.y])
		ok(x.most > 0.08 and x.most < 0.35 if shake else x.most < 0.001, "leans %.2f" % x.most); ok(x.roll < 2.0, "gently: %.1f" % x.roll); ok(x.fov < 90.0 and x.wide < float(Settings.v.fov) + 25.0, "wider, but not at once: %.0f a second, %.0f" % [x.fov, x.wide]); ok(x.y < 9.0, "the eye goes with the feet: %.1f m/s" % x.y)
	Settings.v.shake = shook
	# from behind the eye stays out of the rock, on whichever side it is
	p.view.first_person = false; for lo: Array in [[0.14, 0.32, 0.6, 8.0], [0.40, 0.68, 0.1, 12.0]]: for right in [false, true]:
		var c := cliff(lo[0], lo[1], 24.0, right); var out := Vector3(-c[1].z, 0, c[1].x) * (-1.0 if right else 1.0); var yaw := atan2(-c[1].x, -c[1].z); put(c[0] + out * 4.0 + Vector3.UP * 3.0, yaw, Vector3.ZERO, false); go(0.6); put(c[0] + out * lo[2] + Vector3.UP * 0.2, yaw, c[1] * lo[3] - out + Vector3.UP * (3.0 if lo[1] < 0.38 else 0.0), false); p.pitch = -0.1; keys([KEY_W, KEY_SHIFT, KEY_D if right else KEY_A]); var x := {deep = 9.0, near = 9.0, on = 0}
		go(1.2, 60.0, func(_sec):
			if p.gait.mode() < NativeGait.SURF: return
			x.on += 1; p.yaw = along(right); var e := p.cam.global_position; if x.on > 18: var f: Vector4 = w.terrain.nat.face(e.x, e.z); x.deep = minf(x.deep, (e.y - w.terrain.height(e.x, e.z)) * f.y); x.near = minf(x.near, e.distance_to(p.pos + Vector3.UP * 1.3)))
		print("  from behind, %s: eye %.2f m from the rock, %.1f m from the body at least, %d pictures" % [["left", "right"][int(right)], x.deep, x.near, x.on]); ok(x.on > 30 and x.deep > 0.2 and x.near > 1.5, "the eye is free: %s" % [x])
	p.view.first_person = true; close()

## The quickest tenth counts: what else the machine has to do makes the others slower.
func test_gait_cost() -> void:
	open(); put(dry()); keys([KEY_W, KEY_SHIFT]); var l := []; for i in 200: var t := Time.get_ticks_usec(); p.walk.physics(1.0 / 60.0); l.append((Time.get_ticks_usec() - t) / 1000.0); if i % 60 == 59: p.pos = dry()
	l.sort(); print("  a run: %.3f ms a picture" % l[20]); ok(l[20] < 0.6, "%.3f ms" % l[20]); l = []; for i in 200: p.pos = dry() + Vector3.UP * 20.0; p.vel = Vector3(0, 0, -9); p.grounded = false; var t := Time.get_ticks_usec(); p.walk.physics(1.0 / 60.0); l.append((Time.get_ticks_usec() - t) / 1000.0)
	l.sort(); print("  in the air: %.3f ms" % l[20]); l = []; for i in 200: p.pos = dry() + Vector3.UP * 200.0; p.vel = Vector3(0, 0, -60); p.grounded = false; var t := Time.get_ticks_usec(); p.walk.physics(1.0 / 60.0); l.append((Time.get_ticks_usec() - t) / 1000.0)
	l.sort(); print("  at 60 m/s: %.3f ms" % l[20]); close()
# ---------------------------------------------------------------- deep water
const Sw := Data.SWIM
## Metres from the feet to the surface.
func under() -> float: return w.garden.level - p.pos.y
func deep(q: Vector2) -> float: return w.garden.level - w.terrain.height(q.x, q.y)
## The deepest open water of this land that has `all` metres in it so far round.
func lake(wide := 9.0, all := 2.5) -> Vector2:
	var r := RandomNumberGenerator.new(); r.seed = 3; var best := Vector2.INF; var most := 0.0
	for i in 60000:
		var q := Vector2(r.randf_range(-800, 800), r.randf_range(-800, 800)); if deep(q) <= most or w.garden.nat.round(q, 0.3) != q: continue
		if range(16).all(func(k): return deep(q + Vector2.from_angle(k * TAU / 8.0) * wide * (1.0 if k < 8 else 0.5)) > all): best = q; most = deep(q)
	return best
func into(q: Vector2, down := Sw.eyes, v := Vector3.ZERO, yaw := 0.0) -> void: put(Vector3(q.x, w.garden.level - down, q.y), yaw, v, false); p.swims = false; p.pitch = 0.0; keys([])
func test_swim_top() -> void:
	open(); var q := lake(); ok(q != Vector2.INF, "a lake"); print("  %.1f m deep at %s" % [deep(q), q])
	for fps: float in [30.0, 60.0, 144.0]:
		into(q); go(0.5, fps); ok(p.swims and p.anim == Figures.SWIM and absf(under() - Sw.eyes) < 0.05 and not p.hands() and not p.able(), "rests at the top at %d: %.2f" % [fps, under()])
		for run: bool in [false, true]: into(q); keys([KEY_W] + ([KEY_SHIFT] if run else [])); go(1.2, fps); ok(absf((p.vel.length()) - (Sw.run if run else Sw.pace)) < 0.05 and absf(under() - Sw.eyes) < 0.05, "%.2f m/s, %.2f m under at %d" % [p.vel.length(), under(), fps]); ok(not p.signs.loud(), "nobody hears it")
	# what one brings along wears off by itself, and the keys do not make it go faster
	var far := []; for l: Array in [[], [KEY_W], [KEY_D]]: into(q, Sw.eyes, Vector3(0, 0, -12)); go(0.05); keys(l); go(0.95); far.append(hv())
	ok(far[0] > 4.2 and far[0] < 4.7 and far[1] > far[0] and far[2] >= far[0] - 0.1, "speed after a second: %s" % [far])
	close()
func test_swim_fall() -> void:
	open(); var q := lake(6.0); ok(deep(q) > 4.5, "deep water: %.1f" % deep(q)); var ends := []
	for fps: float in [30.0, 60.0, 144.0]:
		var deepest := []
		for h: float in [2.0, 8.0]:
			into(q, -h); p.flight.air_from = p.pos; p.trauma = 0.0; p.flight.launched = h > 5.0; var most := [0.0]; go(5.0, fps, func(_t): most[0] = maxf(most[0], under())); deepest.append(most[0]); ok(p.trauma == 0.0 and not p.flight.launched and p.swims and absf(under() - Sw.eyes) < 0.1, "no landing, and up again at %d: %.2f" % [fps, under()])
		ok(deepest[0] > 1.7 and deepest[1] > deepest[0] + 0.7, "the higher from, the deeper: %s" % [deepest]); ends.append(deepest)
	print("  falls of 2 and 8 m go %s m under" % [ends]); for e in ends: for i in 2: ok(absf(e[i] - ends[2][i]) < 0.25, "as deep at every rate: %s" % [ends])
	# in the middle of a dash, a slide and of a blow
	into(q, -0.5, Vector3(0, -6, -13)); p.dodge_t = 0.3; p.act = Figures.LIGHT; p.lmb = false; go(0.3); ok(p.swims and p.dodge_t == 0.0 and p.act == 0 and p.gait.breaths() > 2.9, "what one was doing ends"); close()
func test_swim_dive() -> void:
	open(); w.garden.rush = 1.0; var q := lake(8.0); var ends := []
	for fps: float in [30.0, 60.0, 144.0]:
		into(q); go(0.2, fps); keys([KEY_C]); go(0.5, fps); var d := under(); ok(p.gait.dived() and d > 1.9 and p.anim == Figures.SWIM, "down: %.2f at %d" % [d, fps])
		keys([]); go(1.5, fps); ok(under() < d + 1.3 and p.vel.y > 0.3 and p.vel.y < 0.8, "without keys slowly up: %.2f from %.2f" % [under(), d]); d = under(); keys([KEY_W]); p.pitch = -0.6; var at := p.pos; go(1.0, fps); ok(under() > d + 0.7 and p.pos.z < at.z - 1.8, "where one looks, down: %s" % (p.pos - at))
		at = p.pos; p.pitch = 0.9; go(0.8, fps); ok(p.pos.y > at.y + 0.8, "and up: %s" % (p.pos - at)); keys([KEY_SPACE]); p.pitch = 0.0; d = go(4.0, fps, func(_t): return not p.gait.dived()); ok(d < 1.8, "the key brings you up"); go(1.0, fps); ok(p.swims and absf(under() - Sw.eyes) < 0.25, "and leaves you there: %.2f" % under())
		into(q); go(0.2, fps); keys([KEY_W, KEY_C]); go(1.0, fps); keys([KEY_W]); p.pitch = 0.5; go(0.5, fps); ends.append([p.pos.z - q.y, under()])
	print("  a dive ends at %s" % [ends]); for e in ends: ok(absf(e[0] - ends[2][0]) < 0.3 and absf(e[1] - ends[2][1]) < 0.3, "the same way at every rate: %s" % [ends])
	# to the bed and along it: nobody goes through, nobody sticks
	for fps: float in [30.0, 144.0]:
		into(q); keys([KEY_C]); var least := [INF]; go(4.0, fps, func(_t): least[0] = minf(least[0], p.pos.y - w.terrain.height(p.pos.x, p.pos.z))); ok(least[0] > -0.03 and p.pos.y - w.terrain.height(p.pos.x, p.pos.z) < 0.2, "on the bed: %.3f" % least[0]); var at := p.pos; keys([KEY_W, KEY_C, KEY_SHIFT]); go(1.0, fps); ok(p.pos.distance_to(at) > 1.5, "along it: %.1f m" % p.pos.distance_to(at)); keys([]); go(0.5, fps); at = p.pos; go(1.0, fps); ok(p.pos.y > at.y + 0.3, "and off it")
	close()
## Whoever dived and opens a window, the chat or the console has no keys and drifts up as slowly as who lets go of them. They stay under.
func test_swim_window() -> void:
	open(); var q := lake(8.0)
	for fps: float in [30.0, 60.0, 144.0]:
		into(q); go(0.2, fps); keys([KEY_C]); go(0.7, fps); p.control = false; go(0.6, fps); var d := under(); var fast := [0.0]; go(1.0, fps, func(_t): fast[0] = maxf(fast[0], p.vel.y)); ok(p.gait.dived() and p.swims and not p.dives() and fast[0] < Sw.rise + 0.02 and d - under() < Sw.rise + 0.05, "%.2f m/s up without keys at %d, from %.2f to %.2f" % [fast[0], fps, d, under()]); p.control = true; go(0.4, fps); ok(under() > d - 0.3, "and dives on: %.2f" % under())
	close()
func test_swim_leap() -> void:
	open(); var q := lake(12.0)
	for fps: float in [30.0, 60.0, 144.0]:
		into(q); keys([KEY_W, KEY_SHIFT]); go(1.0, fps); var v := hv(); p.deeds.command("jump"); var top := [INF, false]; go(0.9, fps, func(_t): top[0] = minf(top[0], under()); top[1] = top[1] or not p.swims and p.anim & 31 == Figures.FALL)
		ok(top[0] < -0.2 and top[0] > -0.6 and top[1], "out like a fish, %.2f m over the water at %d" % [-top[0], fps]); ok(hv() > v - 0.8, "with the speed: %.1f of %.1f" % [hv(), v]); go(1.5, fps); ok(p.swims, "and in again")
		# from below by speed alone; slowly one stays in it
		into(q, 4.5); keys([KEY_SPACE, KEY_SHIFT]); go(0.1, fps); keys([KEY_C]); go(0.1, fps); keys([KEY_SPACE, KEY_SHIFT]); top = [INF]; go(2.0, fps, func(_t): top[0] = minf(top[0], under())); ok(top[0] < 1.0, "comes out by speed: %.2f" % top[0])
		# a jump pressed a moment before the top counts
		into(q, 3.0); keys([KEY_C]); go(0.1, fps); keys([KEY_SPACE]); go(3.0, fps, func(_t): return under() < 1.6); p.deeds.command("jump"); go(0.2, fps); ok(not p.swims and p.vel.y > 3.0, "too early by a moment: %.1f" % p.vel.y)
	into(q, 3.0); keys([KEY_C]); go(0.1); keys([]); p.deeds.command("jump"); go(0.3); ok(p.swims and p.vel.y < 1.0, "from far below nobody leaps"); close()
## From leap to leap as somebody does who knows how: in the air they turn with the strafe key, to the other side each time, and press jump again before they
## are in the water and as long as they are in it. The water costs more than the turns bring. -> [the fastest, how many leaps, the least seconds in the water]
func chain(q: Vector2, fps: float, turn: float, early := false) -> Array:
	into(q); keys([KEY_W, KEY_SHIFT]); go(1.0, fps); var x := {most = 0.0, n = 0, wet = 0.0, least = INF, up = false, gave = false}; p.deeds.command("jump")
	go(60.0, fps, func(_t):
		var up := not p.swims and p.vel.y > 0.0; x.most = maxf(x.most, hv())
		if up and not x.up: x.n += 1; x.least = minf(x.least, x.wet) if x.n > 1 else INF; keys([KEY_A if x.n % 2 else KEY_D, KEY_SHIFT]); x.wet = 0.0; x.gave = false
		x.up = up; if not p.swims: p.yaw += (1.0 if x.n % 2 else -1.0) * turn / fps
		else: x.wet += 1.0 / fps; keys([KEY_W, KEY_SHIFT])
		if p.swims and not early or not p.swims and not x.gave and p.vel.y < 0.0 and under() - p.vel.y * 0.06 > Data.FLOOD.swim: p.deeds.command("jump"); x.gave = early
		if p.p2().distance_to(q) > 6.0: p.pos.x = q.x; p.pos.z = q.y)
	return [x.most, x.n, x.least]
func test_swim_chain() -> void:
	open(); var q := lake(12.0)
	for fps: float in [30.0, 60.0, 144.0]:
		var said := []; for turn: float in [0.4, 0.7, 1.0, 1.5, 2.5]: for early: bool in [true, false]: var c := chain(q, fps, turn, early); said.append(c); ok(c[0] < 12.0 and c[1] > 20, "%.1f m/s after %d leaps at %.1f rad/s, %d" % [c[0], c[1], turn, fps])
		print("  leaps in a chain at %d: %s" % [fps, said])
	# a press on the way into the water counts once one may, and not twice; a running start still carries
	for fps: float in [30.0, 60.0, 144.0]:
		into(q, 0.0, Vector3(0, -7.5, -9)); keys([KEY_W, KEY_SHIFT]); p.gait.leap(p.vel, 0.0, 8.2); go(0.06, fps); p.deeds.command("jump"); var t := go(3.0, fps, func(_t): return p.swims); t = go(3.0, fps, func(_t): return not p.swims); ok(t >= 0.2 and t < 1.2 and p.vel.y > 5.0, "out again after %.2f s at %d" % [t, fps]); t = go(3.0, fps, func(_t): return p.swims); go(2.0, fps); ok(p.swims, "once")
	close()
func test_swim_dash() -> void:
	open(); var q := lake(9.0)
	for fps: float in [30.0, 60.0, 144.0]:
		into(q); go(0.3, fps); var at := p.pos; var b := p.gait.breaths(); p.deeds.command("roll"); ok(p.dodge_t > 0.0 and p.gait.breaths() < b - 0.9, "a breath for a dash"); go(0.4, fps); ok(p.pos.z < at.z - 4.5 and absf(under() - Sw.eyes) < 0.1 and p.swims, "along the top: %s at %d" % [p.pos - at, fps]); go(0.1, fps); ok(p.dodge_t == 0.0, "unhurt no longer than it lasts")
		into(q); go(0.2, fps); keys([KEY_C]); go(0.5, fps); keys([KEY_W]); p.pitch = -0.5; at = p.pos; p.deeds.command("roll"); go(0.25, fps); var way := (p.pos - at).normalized(); ok(p.pos.distance_to(at) > 2.6 and absf(asin(way.y) + 0.5) < 0.12, "under water where one looks: %s" % (p.pos - at))
	into(q); go(0.3); p.deeds.command("roll"); go(0.5); p.gait.spend(1.9); p.deeds.command("roll"); ok(p.dodge_t == 0.0, "not without breath"); go(4.5); ok(p.gait.breaths() > 1.0 and p.gait.breaths() < 1.3, "which comes back as fast as on land: %.2f" % p.gait.breaths())
	# out of the water in the middle of one it goes on as one, and ends with it
	into(q); go(0.2); p.deeds.command("roll"); go(0.1); p.seating.be_held(0, 0, p.pos); p.unbind(); ok(p.dodge_t == 0.0, "who is taken elsewhere is not unhurt"); close()
## From the middle of the water to the land: every way ends on it or before a cliff, and nobody goes through the ground at any speed.
func test_swim_banks() -> void:
	open(); var q := lake(); var outs := 0; var shut := 0; var worst := 0.0
	for fps: float in [30.0, 144.0]: for i in 12:
		var a := i * TAU / 12.0; into(q, Sw.eyes, Vector3.ZERO, a); keys([KEY_W, KEY_SHIFT]); var x := [0.0, p.pos, 0.0]
		var t := go(40.0, fps, func(_t): x[0] = minf(x[0], p.pos.y - w.terrain.height(p.pos.x, p.pos.z)); x[2] = maxf(x[2], p.pos.distance_to(x[1])); x[1] = p.pos; return not p.swims and deep(p.p2()) < 0.8 or absf(p.pos.x) > 990.0 or absf(p.pos.z) > 990.0)
		worst = minf(worst, x[0]); ok(x[2] < 0.6, "no jerk: %.2f m in a picture at %d" % [x[2], fps]); if t < 39.9: 
			# where the bank is a cliff the hands take hold of it, and it goes on up to where one can stand
			outs += 1; var rose := p.clings(); if rose: go(30.0, fps, func(_t): return p.hands() and p.grounded)
			ok(p.hands() and p.grounded and not p.swims, "stands there%s" % (", on top of the cliff" if rose else ""))
		else:
			keys([KEY_W, KEY_SPACE]); p.deeds.command("jump"); t = go(2.0, fps, func(_t): return not p.swims and p.grounded and deep(p.p2()) < 0.8); if t < 1.9: outs += 1
			else: shut += 1; print("  %s: %.1f m under, the bed %.1f m, face %s" % [p.pos, under(), deep(p.p2()), w.terrain.nat.face(p.pos.x, p.pos.z)])
	print("  %d of 24 ways lead out, %d end at a cliff" % [outs, shut]); ok(outs >= 20 and worst > -0.05, "%d ways out, %.3f m in the ground" % [outs, worst])
	# fast, down and into the bank
	for fps: float in [30.0, 60.0]: for i in 16:
		var d := Vector2.from_angle(i * TAU / 16.0); into(q, 1.3, Vector3(d.x, -0.4, d.y) * 20.0, atan2(-d.x, -d.y)); keys([KEY_W, KEY_C]); var x := [0.0]; go(1.5, fps, func(_t): p.vel = p.vel if p.vel.length() > 12.0 or _t > 0.8 else p.vel.normalized() * 20.0; x[0] = minf(x[0], p.pos.y - w.terrain.height(p.pos.x, p.pos.z))); ok(x[0] > -0.08, "%.3f m into the ground at %d" % [x[0], fps])
	close()
## Where the bed is as deep as it takes to swim, one does not change between wading and swimming with every bump of it.
func test_swim_brink() -> void:
	open(); var F := Data.FLOOD; var r := RandomNumberGenerator.new(); r.seed = 4; var at := [Vector2(-55.2, -577.9)]; var worst := [0, ""]; var all := 0; var had := 0
	for i in 400000:
		if at.size() == 30: break
		var q := Vector2(r.randf_range(-800, 800), r.randf_range(-800, 800)); if absf(deep(q) - F.swim) < 0.02 and w.garden.nat.round(q, 0.3) == q: at.append(q)
	for q: Vector2 in at: for fps: float in [30.0, 60.0, 144.0]: for side: float in [-1.0, 1.0]:   # along the brink, a hand's breadth to and fro over it
		into(q, F.swim); keys([KEY_W]); var x := {was = p.swims, n = 0}
		go(6.0, fps, func(t):
			var f: Vector4 = w.terrain.nat.face(p.pos.x, p.pos.z); var o := Vector2(f.x, f.z).normalized(); var to := o.orthogonal() * side + o * clampf((F.swim + 0.004 * sin(t * 9.0) - deep(p.p2())) * 20.0, -1.0, 1.0); p.yaw = atan2(-to.x, -to.y)
			x.n += int(p.swims != x.was); x.was = p.swims)
		all += x.n; had += 1; if x.n > worst[0]: worst = [x.n, "%s at %d, %.0f" % [q, fps, side]]
	print("  %d places: %.2f changes in 6 s, %d at most, %s" % [at.size(), float(all) / had, worst[0], worst[1]]); ok(at.size() == 30 and worst[0] <= 8 and all < had * 2, "%d changes at %s" % worst); close()
## What is built in the water stops a swimmer, and lets them climb onto it.
func test_swim_built() -> void:
	open(); w.garden.rush = 1.0; var q := lake(8.0); var t := Factory.tile(Vector3(q.x, 0, q.y))
	var b: Factory.B = w.fac.add("crate", t, 0); var top := w.garden.level + 0.6; b.data.xf = Transform3D(Basis.IDENTITY, Vector3(b.center().x, top - 2.1, b.center().y)); w._firm(b, true); var c := b.center()
	for fps: float in [30.0, 144.0]:
		for v: float in [3.0, 20.0]: for down: float in [1.15, 2.2]:
			into(c + Vector2(0, 4), down, Vector3(0, 0, -v)); keys([KEY_W]); var x := [INF]; go(1.2, fps, func(_t): x[0] = minf(x[0], p.pos.z)); ok(x[0] > c.y + 0.6 or absf(p.pos.x - c.x) > 0.6 or under() > 1.9, "not through it at %.0f m/s: %.2f" % [v, x[0] - c.y])
		into(c + Vector2(0, 1.6)); go(0.3, fps); keys([KEY_W]); go(0.5, fps); ok(p.swims, "not up by itself"); p.deeds.command("jump"); go(0.2, fps); keys([]); go(0.8, fps); ok(not p.swims and p.grounded and absf(p.pos.y - top) < 0.15, "onto it: %.2f of %.2f, %s" % [p.pos.y, top, p.swims])
	close()
func test_swim_bound() -> void:
	open(); var q := lake(9.0); into(q); go(0.3); p.bound = true; p.manner = Figures.CARRY; p.pace = Data.CARRY.help; keys([KEY_C, KEY_W, KEY_SHIFT]); p.deeds.command("jump"); p.deeds.command("roll"); go(1.0)
	ok(absf(under() - Sw.eyes) < 0.06 and p.anim == Figures.CARRY and absf(hv() - Sw.pace) < 0.05 and p.dodge_t == 0.0 and p.bound, "with a friend one stays on top, at the plain pace: %.2f, %.2f m/s" % [under(), hv()])
	into(q, -6.0); p.bound = true; p.manner = Figures.CARRY; var most := [0.0]; go(3.0, 60.0, func(_t): most[0] = maxf(most[0], under())); ok(most[0] < 2.6 and absf(under() - Sw.eyes) < 0.1, "and falls in without going deep: %.2f" % most[0])
	# flung in there is no ground to hit
	into(q); p.flight.fling(Vector3(0, 6, 0), Vector3(q.x, w.garden.level + 4.0, q.y)); go(3.0); ok(not p.tumbling and p.swims and absf(under() - Sw.eyes) < 0.2, "flung in: %.2f" % under())
	# and who is flung under water tumbles from there
	for fps: float in [30.0, 60.0, 144.0]:
		into(q); go(0.2, fps); keys([KEY_C]); go(0.8, fps); keys([]); var at_ := p.pos; var low := under(); p.flight.fling(Vector3(4, 3, 0), at_); var x := {last = p.pos, far = 0.0}; go(3.0, fps, func(_t): x.far = maxf(x.far, p.pos.distance_to(x.last)); x.last = p.pos)
		ok(low > 2.5 and x.far < 12.0 / fps, "from %.2f m under, %.2f m in a picture at %d" % [low, x.far, fps]); ok(not p.tumbling and p.swims and p.pos.y > w.terrain.height(p.pos.x, p.pos.z) - 0.05, "and swims again: %.2f" % under())
	var s: Sim = Net.sim; var at := s.seats.ground(w.terrain.at(q)); ok(absf(w.garden.level - at.y - Data.FLOOD.swim) < 0.01, "the host lays them there as well"); ok(absf(s.seats.ground(dry()).y - dry().y) < 0.01, "and nobody else")
	var me_: Sim.P = s.players[1]; me_.pos = w.terrain.at(Data.erg_center(0)); me_.moving = true; me_.run = true; me_.anim = 0; var loud := s.serpents.noises().size(); me_.anim = Figures.SWIM; ok(Sim.SWIMS == Figures.SWIM and s.serpents.noises().size() == loud - 1, "serpents do not hear it"); close()
## The eye is on one side of the surface or on the other, and changes in a moment.
func test_swim_eye() -> void:
	open(); var q := lake(9.0)
	for own: bool in [true, false]: for fps: float in [30.0, 60.0, 144.0]:
		p.view.first_person = own; p.view.own_blend = float(own); p.view.dist = 4.0; into(q); go(0.6, fps); var x := {look = 0.0, near = 0, long = 0, side = 0, last = NAN, step = 0.0, low = INF}
		var each := func(_t):
			p.pitch = move_toward(p.pitch, x.look, 1.5 / fps)
			var y: float = p.cam.global_position.y - w.garden.level; if absf(y) < Sw.eye - 0.002: x.near += 1; x.long = maxi(x.long, x.near)
			else: x.near = 0
			if not is_nan(x.last): x.step = maxf(x.step, absf(y - x.last)); x.side += int(signf(y) != signf(x.last))
			x.last = y; x.low = minf(x.low, y)
		go(0.5, fps, each); ok(x.long == 0 and x.last > 0.0, "above, %.2f m" % x.last); keys([KEY_C]); go(1.0, fps, each); x.look = 0.6 if not own else 0.0; go(1.5, fps, each); ok(x.low < -0.3, "%s eye goes under: %.2f" % ["your" if own else "the", x.low])
		keys([KEY_SPACE]); go(4.0, fps, each); x.look = 0.0; go(0.8, fps, each); ok(x.last > 0.0 and x.side == 2, "and up again, %d times through it" % x.side); ok(x.long <= ceili(fps * 0.09) + 1, "never in it for long: %d pictures at %d" % [x.long, fps])
		ok(x.step < 0.33 * 60.0 / minf(fps, 60.0), "and without a leap: %.2f m in a picture at %d" % [x.step, fps])
	close()
## Anybody who presses anything in any water: never in the ground, never flung, always out of it again within reason.
func test_swim_any() -> void:
	open(); var r := RandomNumberGenerator.new(); r.seed = int(OS.get_environment("FUZZ")) if OS.get_environment("FUZZ") else 9; var most := {low = 0.0, jerk = 0.0, fast = 0.0}; var wets := []
	while wets.size() < 24: var q := Vector2(r.randf_range(-800, 800), r.randf_range(-800, 800)); if deep(q) > 1.4 and w.garden.nat.round(q, 0.3) == q: wets.append(q)
	for q: Vector2 in wets:
		var fps: float = [30.0, 60.0, 144.0][r.randi() % 3]; into(q, Sw.eyes, Vector3.ZERO, r.randf() * TAU); var x := {next = 0.0, last = p.pos, said = ""}
		go(12.0, fps, func(t):
			if t >= x.next: x.next = t + r.randf_range(0.1, 1.2); keys([KEY_W, KEY_A, KEY_D, KEY_S, KEY_SHIFT, KEY_C, KEY_SPACE].filter(func(k): return r.randf() < (0.7 if k == KEY_W else 0.3))); p.yaw += r.randf_range(-1.0, 1.0); p.pitch = r.randf_range(-1.4, 1.2); if r.randf() < 0.4: p.deeds.command("roll")
			if r.randf() < 2.0 / fps: p.deeds.command("jump")
			var g: float = p.pos.y - w.terrain.height(p.pos.x, p.pos.z); var far: float = p.pos.distance_to(x.last); if g < -0.1 or far > 30.0 / fps + 0.35 or not p.pos.is_finite(): x.said = "%s: %.2f over the ground, %.2f m in a picture, mode %d, swims %s" % [p.pos, g, far, p.gait.mode(), p.swims]
			most.low = minf(most.low, g); most.jerk = maxf(most.jerk, far); most.fast = maxf(most.fast, p.vel.length()); x.last = p.pos)
		ok(x.said == "", "%s at %d: %s" % [q, fps, x.said])
	print("  any keys in 24 waters: %.3f m in the ground, %.2f m in a picture, %.1f m/s at most" % [most.low, most.jerk, most.fast]); close()

## In the clouds: a light body, every island within a leap of the large one or on a neck of cloud, no cliff to hold, and over the edge the way is home, unhurt.
func test_gait_clouds() -> void:
	open(); var nat := w.terrain.nat; var l := nat.islands(); var f: Feature = w.feature("clouds"); var c := Vector2(l[0].x, l[0].z); var fell := 0; var solid := func(q: Vector2) -> bool: return nat.cloud(Factory.tile(Vector3(q.x, 0, q.y)))
	var frame := func(_t: float) -> void: f.step(1.0 / 60.0)
	for k in range(1, l.size()):
		var to := Vector2(l[k].x, l[k].z); var way := (to - c).normalized(); var from := c; while solid.call(from + way): from += way
		put(w.terrain.at(from - way * 9.0), atan2(way.x, way.y)); keys([KEY_W, KEY_SHIFT])
		go(4.0, 60.0, func(item: float) -> bool: frame.call(item); var on := p.p2() + way * 1.4; key(KEY_SPACE, p.grounded and not solid.call(on)); return p.p2().distance_to(to) < l[k].y * 0.6 or not Data.above(p.pos.x)); keys([])
		if not Data.above(p.pos.x) or p.pos.y < Data.CLOUD.floor - 3.0: fell += 1; print("  fell on the way to island ", k)
	ok(fell == 0, "%d of %d islands out of reach" % [fell, l.size() - 1])
	put(w.terrain.at(c)); frame.call(0.0); key(KEY_SPACE); var top := 0.0
	for i in 120: go(1.0 / 60.0, 60.0, frame); top = maxf(top, p.pos.y - w.terrain.height(p.pos.x, p.pos.z))
	keys([]); ok(top > 2.0, "a jump of %.1f m" % top)
	var rim := c; while solid.call(rim): rim += Vector2(0.6, 0.8)
	var hp := Net.sim.players[1].hp as float; put(w.terrain.at(rim) + Vector3(0, 1, 0), 0.0, Vector3(3, 0, 4), false); keys([]); var t := go(12.0, 60.0, func(s: float) -> bool: frame.call(s); return not Data.above(p.pos.x)); var below := Data.skyward(p.p2())
	ok(not Data.above(p.pos.x) and t < 6.0 and below.distance_to(rim) < 40.0, "out of the sky after %.1f s, %.0f m from the edge" % [t, below.distance_to(rim)]); ok(p.pos.y > w.terrain.height(p.pos.x, p.pos.z) + 60.0, "high over the garden"); frame.call(0.0)
	t = go(20.0, 60.0, func(s: float) -> bool: frame.call(s); return p.grounded or p.swims); ok((p.grounded or p.swims) and not p.dead and Net.sim.players[1].hp == hp, "down again unhurt after %.1f s" % t); ok(f._veil == 0.0 and not f.above, "and sees the garden"); close()
