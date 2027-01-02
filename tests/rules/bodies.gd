extends "res://tests/rules_spec.gd"
## How bodies move and look.

## Through your own eyes the sword stays in the picture from the first moment of a blow until it is held still again.
func test_blade_in_view() -> void:
	var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var eye := [Vector3.UP * 1.55]; var dt := 1.0 / 60.0
	var step := func(act: int, pitch: float) -> int:   # -> how many of ten places on the blade are seen, with the eye where Player puts it and the usual lens
		f.draw(dt, 12.0); f.eyes(id, true, 0.0, pitch); f.put(id, Vector3.ZERO, 0.0, 0.0, act, 0.0, pitch, 1, 0.0, 0.0); f.update(dt, Vector3.ZERO, 100.0, [], 2); eye[0] = NativeFigures.head(eye[0], f.neck(id), dt)
		var c := Transform3D(Basis.from_euler(Vector3(pitch, 0, 0)), eye[0] + Vector3(0, 0.125, -0.13 - 0.15 * smoothstep(0.35, 1.2, -pitch))).affine_inverse(); var up := tan(deg_to_rad(35.0)); var count := 0
		for i in 10: var q: Vector3 = c * (f.hand(id) * Vector3(0, 0, lerpf(-0.12, -0.66, i / 9.0))); count += int(-q.z > 0.035 and absf(q.x) < -q.z * up * 16.0 / 9.0 and absf(q.y) < -q.z * up)
		return count
	for pitch: float in [-0.8, -0.05]: for q: Array in [["up", 4, 0.27], ["down", 4, 0.27], ["heavy", 5, 0.62]]:   # as in Figures
		for i in 60: step.call(0, pitch)
		var least := 10; for i in int((q[2] + 0.5) * 60.0): least = mini(least, step.call(q[1] if i < q[2] * 60.0 else 0, pitch))
		ok(least >= 3, "%s, looking %.2f: at least %d of 10 are seen" % [q[0], pitch, least])

## Through your own eyes a start, a stop and a turn on the spot do not throw the view about: the head goes where the feet go. Others still see a body lean into it.
func test_steady_eyes() -> void:
	var went := func(own: bool) -> Array:   # -> how far the eye leaves its place over the feet: aside and ahead, and up and down, from the run until long after the stop
		var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var eye := Vector3.UP * 1.58; var at := Vector3.ZERO; var v := Vector3.ZERO; var dt := 1.0 / 60.0; var box := AABB()
		for i in 420:
			var to := Vector3.ZERO; if i > 60 and i < 200: to = Vector3(0, 0, -6.6)
			elif i > 260 and i < 330: to = Vector3(5.0 * (1.0 if i < 295 else -1.0), 0, 0)
			v = v.lerp(to, 1.0 - exp(-dt * 14.0)); at += v * dt
			f.draw(dt, 12.0); f.eyes(id, own, 0.0, 0.0); f.put(id, at, 0.0, 0.0, 0, v.length(), 0.0, 1, 0.0, 0.0); f.update(dt, at, 100.0, [], 2); eye = NativeFigures.head(eye, f.neck(id), dt)
			if i == 58: box = AABB(eye, Vector3.ZERO)
			elif i > 58: box = box.expand(eye)
		return [maxf(box.size.x, box.size.z), box.size.y]
	var mine: Array = went.call(true); var theirs: Array = went.call(false)
	ok(mine[0] < 0.04 and mine[1] < 0.055, "your own eyes: %.3f m over the ground, %.3f m up and down" % mine); ok(theirs[0] > 0.15, "others see you lean: %.3f m, %.3f m" % theirs)
## In your own view: whatever you do next, the hands get there without a jump, and the right tool is in them.
func test_hands() -> void:
	var f := NativeFigures.new(); f.setup(4); var id := f.spawn(0, 1.0); var dt := 1.0 / 120; var p := Vector3(5, 0, 5); var t := 0.0; var worst := 0.0; var where := ""; var last := [Vector3.ZERO, Vector3.ZERO]; var vel := [Vector3.ZERO, Vector3.ZERO]; var count := 0
	var acts := [[0, 0], [1, 0], [1, 4], [1, 0], [1, 6], [3, 0], [3, 17], [3, 0], [2, 8], [2, 0], [4, 8], [4, 0], [5, 15], [1, 0], [1, 5], [0, 0], [0, 18], [0, 0], [3, 3], [1, 13], [1, 0]]
	for a in acts:
		for q in 84:
			var v := Vector3(sin(t * 0.7) * 4.0, 0, -4.0 - 3.0 * sin(t)); p += v * dt; t += dt; count += 1; f.eyes(id, true, sin(t) * 0.4, -0.2); f.put(id, p, sin(t) * 0.4, sin(t) * 0.4, a[1], v.length(), -0.2, a[0], 0.0, 0.0); f.update(dt, p, 100.0, [], 4)
			for i in 2:
				var h: Vector3 = f.joint(id, [5, 9][i]) * Vector3(0, -0.34, 0) - p; var u: Vector3 = (h - last[i]) / dt; var jerk: float = (u - vel[i]).length() * (0.4 if a[1] in [4, 5, 8] else 1.0)   # a blow may be sharper, and stops dead in what it hits
				if count > 30 and jerk > worst: worst = jerk; where = "%s hand, %s after %.3f s" % [["left", "right"][i], a, q * dt]
				last[i] = h; vel[i] = u
	ok(worst < 5.0, "hands move smoothly, sharpest change of speed %.1f m/s in a 120th: %s" % [worst, where])
## Crawlers: as fast as the balance expects at any frame rate, stop where they should, stay on their springs.
func test_ride() -> void:
	var t := Terrain.of(5); var far := []
	for fps in [20.0, 60.0, 240.0]:
		var r := NativeRide.new(); r.setup(t.nat); r.take(Vector2(0, 40), PI, 0.0); var top := 0.0; var a := PackedFloat32Array(); var dt: float = 1.0 / fps
		for i in int(8 * fps): a = r.crawl(1.0, 0.0, 9.5, true, 5.0, dt); top = maxf(top, a[3]); r.sit(1, Vector2(a[0], a[1]), a[2], Vector2(3.0, 4.2), dt)
		ok(top > 8.4 and top < 9.7, "crawler top speed %.1f at %d frames" % [top, fps]); far.append(a[1]); var from := Vector2(a[0], a[1])
		for i in int(4 * fps): a = r.crawl(0.0, 0.0, 9.5, true, 5.0, dt); r.sit(1, Vector2(a[0], a[1]), a[2], Vector2(3.0, 4.2), dt)
		ok(absf(a[3]) < 0.05 and from.distance_to(Vector2(a[0], a[1])) < 11.0, "crawler stops after %.1f m" % from.distance_to(Vector2(a[0], a[1])))
		var sit: Transform3D = r.sit(1, Vector2(a[0], a[1]), a[2], Vector2(3.0, 4.2), dt); ok(absf(sit.origin.y - t.height(a[0], a[1])) < 0.7, "crawler rests on the ground, off by %.2f" % (sit.origin.y - t.height(a[0], a[1])))
	ok(absf(far[0] - far[2]) < 0.6, "same way at any frame rate: %s" % [far])
	var f := NativeRide.new(); f.setup(t.nat); f.take(Vector2(0, 0), 0.0, t.height(0, 0)); var b := PackedFloat32Array()
	for i in 600: b = f.fly(1.0, 0.0, float(i < 200), sin(i * 0.02), 0.0, 0.0, 1.0 / 60)
	ok(b[3] > 38.0 and b[3] < 46.5, "wheel of eyes speed %.1f" % b[3])
	@warning_ignore("standalone_ternary")
	for i in 900: b = f.fly(0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.0 / 60); ok(b[4] >= t.height(b[0], b[1]) - 0.05, "over the ground") if b[4] < t.height(b[0], b[1]) - 0.05 else null
	ok(b[4] < t.height(b[0], b[1]) + 0.3 and absf(b[3]) < 0.5, "lands and stands")
	var j := NativeRide.new(); j.setup(t.nat)   # thrown about and stalled, it must never blow up
	@warning_ignore("standalone_ternary")
	for i in 400: var s: Transform3D = j.sit(2, Vector2(sin(i * 0.9) * 3.0, i * 0.15), i * 0.7, Vector2(3.0, 4.2), [0.0, 0.001, 0.1, 0.016][i % 4]); ok(s.is_finite(), "springs stay finite") if not s.is_finite() else null
## A dyed robe is four more numbers at the end of a look. Whatever colour comes in, it comes out as one a cloth may have.
func test_dye() -> void:
	var px := PackedByteArray(); for i in 81: px.append_array([255, 255, 255, 255] if i < 40 else [0x3a, 0x23, 0x49, 255])
	var m := Look.mean(px); var plum := Color("3a2349"); for k in 3: ok(absf(m[k] - (40.0 + 41.0 * plum[k]) / 81.0) <= 1.0 / 255.0, "the average of 81 pixels: %s" % m)
	ok(Look.mean(PackedByteArray()) == Color.WHITE, "nothing seen is white")
	var b := Look.saint(5); var d := Look.dyed(b, Color("8fc48a")); ok(d.slice(0, Look.DYE) == b.slice(0, Look.DYE) and d != b and b == Look.saint(5), "only the new numbers change"); ok(Look.undyed(d) == b, "and go again")
	ok(Look.robe_of(b) == Color(Look.CLOTHS[8]) and Look.robe_of(d) == Color("8fc48a"), "the robe: %s" % Look.robe_of(d)); b[Look.ROBE] = 1; b[Look.LINEN] = 3; ok(Look.robe_of(b) == Color(Look.CLOTHS[3]), "the linen raiment is all linen")
	for c: String in Look.CLOTHS: ok(Look.robe_of(Look.dyed(b, Color(c))) == Color(c), "%s stays what it is" % c)
	var lch := Look.CLOTHS.map(func(c): return Look.lch(Color(c))); var lo := Vector2(lch.map(func(q): return q.x).min(), lch.map(func(q): return q.y).min()); var hi := Vector2(lch.map(func(q): return q.x).max(), lch.map(func(q): return q.y).max())
	var tries := [Color.WHITE, Color.BLACK, Color("ff0000"), Color("00ff00"), Color("0000ff"), Color("ffff00"), Color("00ffff"), Color("ff00ff"), Color(0.5, 0.5, 0.5), Color(4, -1, 0.5)]; var g := RandomNumberGenerator.new(); g.seed = 3; for i in 20000: tries.append(Color(g.randf(), g.randf(), g.randf()))
	var worst := 0.0; var turned := 0.0; var again := 0
	for c: Color in tries:
		var l := Look.dyed(b, c); var q := Look.lch(Look.robe_of(l)); worst = maxf(worst, maxf(maxf(lo.x - q.x, q.x - hi.x), maxf(lo.y - q.y, q.y - hi.y))); if Look.clean(l) != l or Look.dyed(b, Look.robe_of(l)) != l: again += 1
		if Look.lch(c.clamp()).y > 0.03: turned = maxf(turned, absf(angle_difference(q.z, Look.lch(c.clamp()).z)))
	ok(worst < Look.SLACK, "every colour comes out within the cloths: %.4f off at most" % worst); ok(turned < 0.12, "of the same hue: %.3f off at most" % turned); ok(again == 0, "and stays so when it is read again (%d do not)" % again)
	for c in [Color.WHITE, Color.BLACK, Color("ff0000")]: var r := Look.robe_of(Look.dyed(b, c)); ok(r != c and r.s < 0.6 and r.v > 0.35, "%s becomes %s" % [c.to_html(false), r.to_html(false)])
	for count in range(1, d.size() + 1): var c := Look.clean(d.slice(0, count)); ok(c.size() == Look.SIZE and range(1, Look.SIZE).all(func(i): return c[i] < Look.span(i)) and (c[Look.DYE] == 1) == (count == Look.SIZE) and Look.clean(c) == c, "cut off after %d" % count)
	var old := Look.any(4).slice(0, Look.DYE); ok(Look.clean(old).slice(0, Look.DYE) == old and Look.clean(old)[Look.DYE] == 0 and Look.clean(old) == Look.any(4), "a look from before is undyed and as it was")
	# the linen takes a pale wash: between what it was and the dye, whatever it was. Robe and linen stay two tones, and none of it is white
	var dye := Color("8fc48a"); var gap := func(x: Color, y: Color) -> float: return absf(x.r - y.r) + absf(x.g - y.g) + absf(x.b - y.b)
	for q in [["white", 0], ["dark", 15], ["coloured", 2]]:
		var l := Look.saint(5); l[Look.ROBE] = 0; l[Look.LINEN] = q[1]; var was := Color(Look.CLOTHS[q[1]]); ok(Look.linen_of(l) == was, "undyed %s linen is itself" % q[0]); l = Look.dyed(l, dye); var now := Look.linen_of(l)
		ok(range(3).all(func(k): return now[k] >= minf(was[k], dye[k]) - 0.001 and now[k] <= maxf(was[k], dye[k]) + 0.001) and gap.call(now, was) > 0.15 and gap.call(now, dye) > 0.15, "%s linen: %s" % [q[0], now.to_html(false)])
		if q[1] == 0: ok(absf(angle_difference(Look.lch(now).z, Look.lch(dye).z)) < 0.35 and Look.lch(now).y > 0.03, "white linen reads as that colour")
		l[Look.ROBE] = 1; ok(Look.linen_of(l) == dye, "without wool the %s linen takes all of it" % q[0])
	var odd := d.duplicate(); odd[Look.DYE] = 7; ok(Look.clean(odd) == d, "dyed is dyed"); odd[Look.DYE] = 0; ok(Look.clean(odd) == Look.saint(5), "undyed leaves nothing behind"); odd = d.duplicate(); for i in 3: odd[Look.DYE + 1 + i] = 0
	ok(Look.clean(odd) == Look.dyed(d, Color.BLACK), "black from the wire is no black robe"); ok(range(30).all(func(i): return Look.any(i)[Look.DYE] == 0), "strangers are undyed")
## What a pilgrim looks like survives the settings file and the wire, and nonsense becomes somebody.
func test_look() -> void:
	ok(Look.plain().size() == Look.SIZE and Look.clean(Look.plain()) == Look.plain(), "the first pilgrim is valid")
	@warning_ignore("standalone_ternary")
	for i in 300: var b := Look.any(i); ok(Look.clean(b) == b and Look.from_text(Look.to_text(b)) == b, "pilgrim %d survives being written down" % i) if Look.clean(b) != b or Look.from_text(Look.to_text(b)) != b else null
	var bad := PackedByteArray(); bad.resize(400); bad.fill(255); bad[0] = 1; var c := Look.clean(bad)
	ok(c.size() == Look.SIZE, "too long a row is cut"); ok(range(1, Look.SIZE).all(func(i): return c[i] < Look.span(i)), "every number is one that exists")
	for v in [null, "", "zz", "0", 5, [], PackedByteArray(), PackedByteArray([99, 1, 1]), {}]: ok(Look.clean(v) == Look.plain() and Look.from_text(v) == Look.plain(), "%s is the first pilgrim" % [v])
	ok(Look.clean(PackedByteArray([1, 4]))[Look.HAIR] == 4 and Look.clean(PackedByteArray([1, 4]))[Look.TALL] == Look.MID, "a row from before a list was added keeps what it says")
	for i in Look.SAINTS.size(): ok(Look.clean(Look.saint(i)) == Look.saint(i), "%s is valid" % Look.SAINTS[i][0])
	for i: int in Look.PARTS: for q: Array in Look.PARTS[i]: ok(q[0] == "" or ResourceLoader.exists("res://assets/models/wear/%s.glb" % q[0]), "there is a model for %s" % q[1])
	@warning_ignore("standalone_ternary")
	var t := load("res://assets/ui/likeness.png") as Texture2D; for r in Look.ROWS.size(): var count: int = Look.SAINTS.size() if Look.ROWS[r] == Look.SIZE else Look.span(Look.ROWS[r]); ok(count * Look.CELL <= t.get_width() and (r + 1) * Look.CELL <= t.get_height(), "there is a picture for every choice, run tools/looks.sh assets/ui/likeness.png icons") if count * Look.CELL > t.get_width() or (r + 1) * Look.CELL > t.get_height() else null
	var s := Sim.new(5); var told := []; s.emit = func(m, d, peer): if m == "look": told.append([d, peer])
	s.join(1, "a"); s.join(2, "b"); s.request(2, "look", [Look.any(3)]); s.request(2, "look", [Look.any(3)]); s.request(1, "look", ["nonsense"])
	ok(told.size() == 2 and told[0] == [[2, Look.any(3)], -2], "a look is told once, to the others"); ok(s.views.welcome().looks == {1: Look.plain(), 2: Look.any(3)}, "who joins later learns what everybody looks like")
## Capes stay outside the body and whole, in a run, a fight and a storm.
func test_cape() -> void:
	for mode in ["run", "fight", "storm"]:
		var f := NativeFigures.new(); f.setup(4); var id := f.spawn(0, 1.0); f.dress(id, [0, 0, 0, 0, 0, f.part(2)], 0, 1.0, 1.0); var p := Vector3(5, 0, 5); var deep := 0.0; var long := 0.0; f.blow(Vector3(13, 0, 7) if mode == "storm" else Vector3(1.9, 0, 1.1))
		for q in 240:
			@warning_ignore("integer_division")
			var act: int = [4, 0, 5, 6][q / 24 % 4] if mode == "fight" else 0; var v := Vector3(0, 0, -8.2 * minf(1.0, q / 20.0)) if mode == "run" else Vector3.ZERO
			@warning_ignore("standalone_ternary")
			p += v / 60.0; f.put(id, p, 0.0, 0.0, act, v.length(), 0.0, 1, 0.0, 0.0); f.update(1.0 / 60, p, 100.0, [], 4); var s: Vector4 = f.cape_state(id); ok(s.is_finite(), "cape finite") if not s.is_finite() else null
			if q > 10: deep = maxf(deep, s.x); long = maxf(long, s.y)
		ok(deep < (0.04 if mode == "fight" else 0.03) and long < (3.6 if mode == "fight" else 2.7), "cape in a %s: %.3f m inside, stretched %.2f" % [mode, deep, long])
func test_figures_spin() -> void:
	for hz: int in [20, 60, 144, 240, 1000]:
		var dt := 1.0 / hz; var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); f.dress(id, [0, 0, 0, 0, 0, f.part(2)], 0, 1.0, 1.0); var yaw := 0.0; var broken := 0; var far := 0.0; var p := Vector3(5, 0, 5)
		for q in mini(hz * 6, 3000):
			var t := q * dt; yaw = wrapf(yaw + dt * 9.0, -PI, PI); p += Vector3(-sin(yaw), 0, -cos(yaw)) * 3.0 * dt; f.put(id, p, yaw, wrapf(yaw + 2.0, -PI, PI), [4, 0, 5, 4, 6][int(t * 3.0) % 5], 3.0, sin(t * 7.0) * 1.4, 1, 0.0, 0.0); f.update(dt, p, 100.0, [], 2)
			for j in 16:
				var x: Transform3D = f.joint(id, j)
				if not x.is_finite(): broken += 1
				elif j < 12: far = maxf(far, x.origin.distance_to(p + Vector3.UP))
		ok(broken == 0, "%d fps: %d broken joints" % [hz, broken]); ok(far < 1.6, "%d fps: a joint is %.2f m away" % [hz, far])
## People move: planted feet stay put, nothing jumps when actions change, heads follow the eyes, prints land under feet.
func test_figures() -> void:
	var dt := 1.0 / 60.0; var go := func(sp: float, a: float) -> Vector3: return Vector3(-sin(a), 0, -cos(a)) * sp
	var plans := {walk = func(_t): return [go.call(4.6, 0.0), 0], run = func(_t): return [go.call(8.2, 0.0), 0], sideways = func(_t): return [go.call(2.5, PI / 2), 6], backwards = func(_t): return [go.call(2.5, PI), 6], stop = func(t): return [go.call(4.6 if t < 1.0 else 0.0, 0.0), 0], fight = func(t): return [go.call(2.0, 0.0), [6, 4, 0, 5, 5, 9, 9, 7, 0][int(t * 3.0) % 9]], smite = func(t): return [go.call(2.0, 0.0), 23 if fmod(t, 0.8) < 0.5 else 0]}
	for k: String in plans:
		var made := NativeFigures.new(); made.setup(2); var ident := made.spawn(0, 1.0); var p := Vector3(5, 0, 5); var v := Vector3.ZERO; var last := []; var slip := 0.0; var n_ := 0; var jump := 0.0; var below := 0.0; var at := 0.0; var falls := 0
		for q in 180:
			@warning_ignore("integer_division")
			var a: Array = plans[k].call(q * dt); v = v.lerp(a[0], 1.0 - exp(-dt * 11.0)); p += v * dt; made.put(ident, p, 0.0, 0.0, a[1], v.length(), 0.0, 1, 0.0, 0.0); made.update(dt, p, 100.0, [], 2); falls += made.landed().size() / 7
			var now := []; for j in 16: now.append(made.joint(ident, j))
			if last and q > 10:
				for j in [14, 15]:
					var best := 99.0; var down := false
					for s: Vector3 in [Vector3(0, -0.1, -0.13), Vector3(0, -0.1, 0.09)]: var w: Vector3 = now[j] * s; at = q * dt if w.y < below else at; below = minf(below, w.y); down = down or w.y < 0.012; best = minf(best, Vector2(w.x - (last[j] * s).x, w.z - (last[j] * s).z).length() / dt)
					if down and a[1] != 7: slip += best; n_ += 1
				for j in [1, 2, 4, 5, 6, 8, 9, 10]:
					var r: Quaternion = (now[j].basis.orthonormalized() * (last[j] as Transform3D).basis.orthonormalized().transposed()).get_rotation_quaternion(); jump = maxf(jump, r.get_angle())
			last = now
		ok(slip / maxi(n_, 1) < 0.9, "%s: feet slide %.2f m/s" % [k, slip / maxi(n_, 1)]); ok(jump < (1.5 if k in ["fight", "smite"] else 0.4), "%s: a joint jumps %.2f rad in one frame" % [k, jump]); ok(below > -0.09, "%s: a foot sinks %.2f m at %.2f s" % [k, -below, at]); ok(falls >= 4, "%s: %d steps" % [k, falls])
	var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var turned := func(look: float) -> float:
		for q in 60: f.put(id, Vector3.ZERO, 0.0, look, 0, 0.0, 0.0, 0, 0.0, 0.0); f.update(dt, Vector3.ZERO, 100.0, [], 2)
		return (f.joint(id, 2).basis * Vector3.FORWARD).signed_angle_to(Vector3.FORWARD, Vector3.DOWN)
	ok(absf(turned.call(0.8) - 0.8) < 0.25, "looks to the side"); ok(absf(turned.call(-0.8) + 0.8) < 0.25, "and to the other"); ok(absf(turned.call(3.1)) < 0.35, "but not behind itself")

func test_speed() -> void:
	var s := sim()
	for y in 30: for x in 50: s.fac.add("belt2", Vector2i(-60 + x, -60 + y), 0 if y % 2 == 0 else 2).item = "plate"
	for y in 10: for x in 12: s.fac.add("smelter", Vector2i(-60 + x * 3, 5 + y * 3), 0)
	for i in 8: s.spawn("enemy", Vector2(200 + i, 0), "raider").hp = 50
	run(s, 1); var t := Time.get_ticks_usec(); run(s, 10); var ms := (Time.get_ticks_usec() - t) / 100000.0; ok(ms < 45.0, "tick with 1500 belts: %.1f ms (budget 100)" % ms); print("  tick ", ms, " ms")

## Whatever people do one after the other, legs and body start from where they were, and come to rest on the ground.
func test_people_moves() -> void:
	# name: [seconds, wanted speed, action, tool] at a time, sharpest change of speed allowed for hips, knees, ankles and head in metres a second within one frame
	var plans := {
		leap = [2.4, func(t): return [7.2, 13 if t > 0.8 and t < 1.5 else 0, 0, 6.8 if t > 0.8 and t < 0.82 else 0.0], 13.0], jump = [2.2, func(t): return [0.0, 13 if t > 0.8 and t < 1.5 else 0, 0, 6.8 if t > 0.8 and t < 0.82 else 0.0], 11.0],
		drop_dead = [2.2, func(t): return [7.2 if t < 0.8 else 0.0, 11 if t > 0.8 else 0, 1, 0.0], 9.0], fall_back = [2.2, func(t): return [0.0, 11 if t > 0.8 else 0, 1, 0.0], 9.0], get_up = [3.4, func(t): return [0.0, 11 if t > 0.4 and t < 2.0 else 0, 1, 0.0], 9.0], sift = [4.4, func(t): return [0.0, 8 if t > 0.4 and t < 3.2 else 0, 2, 0.0], 5.0], turn_back = [3.0, func(t): return [7.2 if t < 1.0 else -7.2, 0, 0, 0.0], 32.0]}
	for k: String in plans:
		for uneven in [false, true]:
			var f := NativeFigures.new(); f.setup(1); var id := f.spawn(0, 1.0); var p := Vector3(5, 0, 5); var v := Vector3.ZERO; var yaw := 0.0; var t := 0.0; var i := 0; var last := []; var speed := []; var worst := 0.0; var where := ""; var deep := 0.0; var up := 0.0
			while t < plans[k][0]:
				var dt: float = [0.008, 0.028, 0.011, 0.017, 0.040, 0.009][i % 6] if uneven else 1.0 / 60.0; i += 1; var a: Array = plans[k][1].call(t); t += dt; var hv := lerpf(v.z, -a[0], 1.0 - exp(-dt * 11.0)); if a[1] == 11: hv = 0.0
				v = Vector3(0, a[3] if a[3] > 0.0 else v.y - 19.0 * dt, hv); p += v * dt; if p.y < 0.0: p.y = 0.0; v.y = 0.0
				yaw = lerp_angle(yaw, 0.0 if a[0] >= 0.0 else PI, 1.0 - exp(-dt * 20.0)); f.put(id, p, yaw, yaw, 0 if a[1] == 13 and p.y <= 0.0 else a[1], absf(hv), 0.0, a[2], 0.0, 0.0); f.update(dt, p, 100.0, [], 1)
				var now := []; for j in [0, 7, 11, 14, 15, 2]: now.append(f.joint(id, j).origin)
				if i > 12:
					for j in 6: var u: Vector3 = (now[j] - last[j]) / dt; if (u - speed[j]).length() > worst: worst = (u - speed[j]).length(); where = "joint %d at %.2f s" % [[0, 7, 11, 14, 15, 2][j], t]
				speed = range(6).map(func(j): return (now[j] - last[j]) / dt if last else Vector3.ZERO); last = now
				if p.y <= 0.0: for j in [14, 15]: for s: Vector3 in [Vector3(0, -0.1, -0.13), Vector3(0, -0.1, 0.09)]: deep = minf(deep, (f.joint(id, j) * s).y)
			for j in [14, 15]: up = maxf(up, (f.joint(id, j) * Vector3(0, -0.1, 0)).y)
			ok(worst < plans[k][2] * (1.5 if uneven else 1.0), "%s%s: %s changes speed by %.1f m/s in one frame" % [k, " uneven" if uneven else "", where, worst]); ok(deep > -0.09, "%s: a foot %.2f m deep" % [k, -deep]); ok(up < 0.02 or a_dead(k) or v.length() > 1.0, "%s: ends %.2f m above the ground" % [k, up])
func a_dead(k: String) -> bool: return k in ["drop_dead", "fall_back"]
## Guard, slow blade and everything else at any frame rate, with leaps across the map and numbers that are not numbers: every joint stays a joint, near its body.
func test_people_fuzz() -> void:
	seed(4); var broken := ""; var far := 0.0
	for n_ in 4:
		var f := NativeFigures.new(); f.setup(1); var id := f.spawn(n_ % 3, 1.0); var p := Vector3.ZERO; var v := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var act := 0; var left := 0.0; var tool := 1; var eyes := n_ % 2 == 0
		for i in 1800:
			var dt: float = [1.0 / 60, 1.0 / 144, 1.0 / 20, randf() * 0.1, 0.0004, 0.25][randi() % 6]; left -= dt; var nan := randf() < 0.002
			if left <= 0.0: act = [6, 6, 10, 5, 4, 0, 6, 9, 7, 3, 13, 11, 8, 15, 16, 17, 18, 12, 14, 19, 20, 21, 22][randi() % 23]; left = randf() * (0.8 if act != 6 else 2.0) + 0.02; tool = 1 if act in [4, 5, 6, 10] else randi() % 6
			if randf() < 0.01: eyes = not eyes
			if randf() < 0.002 and not nan: p += Vector3(randf() * 9.0, randf(), 3)
			v = v.lerp(Vector3(randf_range(-9, 9), randf_range(-3, 3) if act == 13 else 0.0, randf_range(-9, 9)), 0.1); p += v * minf(dt, 0.05); yaw = wrapf(yaw + randf_range(-1, 1) * (0.1 if randf() < 0.9 else 3.0), -PI, PI); pitch = clampf(pitch + randf_range(-0.2, 0.2), -1.45, 1.3)
			f.eyes(id, eyes, yaw, pitch); f.put(id, p if not nan else Vector3(NAN, 0, 0), yaw if not nan else NAN, yaw + randf_range(-3, 3), act, v.length(), pitch, tool, 0.0, 0.0); f.update(dt, p, 100.0, [], 1)
			for j in 16:
				var x: Transform3D = f.joint(id, j)
				if not x.is_finite() or j != 3 and absf(x.basis.determinant() - 1.0) > 0.02: broken = "joint %d in action %d, step %d of %d" % [j, act, i, n_]
				elif not nan and j != 3: far = maxf(far, x.origin.distance_to(p + Vector3.UP))
	ok(broken == "", "a pose fell apart: " + broken); ok(far < 2.0, "a joint is %.2f m from the body" % far)
## Friends on a shoulder, through the air and down a stream: where the body lies, that it turns over, and who still takes steps.
func test_poses() -> void:
	const CARRY := 19; const CARRIED := 20; const TUMBLE := 21; const FLOAT := 22   # as in figures.gd, which does not compile without the game around it
	var f := NativeFigures.new(); f.setup(8); var ids := {}; for a in [CARRY, CARRIED, TUMBLE, FLOAT]: ids[a] = f.spawn(0, 1.0)
	var yaw := 0.7; var ahead := Vector3(-sin(yaw), 0, -cos(yaw)); var at := {}; for a in ids: at[a] = Vector3(a * 3.0, 0.0, 0.0)
	var steps := {}; var over := false; var below := false; var sane := true; var hips := 0.0; var turned := 0.0; var last := Basis.IDENTITY
	for i in 100:
		if i >= 40: for a in ids: at[a] += ahead * 3.0 * 0.016
		for a in ids: f.put(ids[a], at[a], yaw, yaw, a, 3.0 if i >= 40 and a == CARRY else 0.0, 0.0, 0, 0.0, 0.0)
		f.update(0.016, Vector3.ZERO, 200.0, [], 8); var l := f.landed(); for k in range(0, l.size(), 7): steps[int(l[k])] = steps.get(int(l[k]), 0) + 1
		for a in ids: for j in 16: sane = sane and f.joint(ids[a], j).is_finite()
		if i >= 39: hips = maxf(hips, f.joint(ids[CARRIED], 0).origin.distance_to(at[CARRIED]))
		if i < 62: var up: float = f.joint(ids[TUMBLE], 2).origin.y - f.joint(ids[TUMBLE], 0).origin.y; over = over or up > 0.3; below = below or up < -0.3
	ok(sane, "no number is lost"); ok(hips < 0.10, "over a shoulder the hips lie on it: %.3f m off" % hips); ok(over and below, "head over heels within a second")
	var hd: Vector3 = f.joint(ids[FLOAT], 2).origin - at[FLOAT]; ok(absf(hd.y) < 0.25 and hd.dot(-ahead) > 0.5, "on the back, feet ahead: %s" % hd)
	hd = f.joint(ids[CARRIED], 2).origin - at[CARRIED]; ok(hd.y < -0.05 and hd.dot(ahead) > 0.2, "the head hangs down on the far side: %s" % hd)
	ok(steps.get(ids[CARRY], 0) >= 3 and steps.size() == 1, "only who carries takes steps: %s" % [steps])
	# kicking shows, and dies away
	var others := f.joint(ids[CARRIED], 7).basis; f.restart(ids[CARRIED])
	for i in 60:
		for a in ids: f.put(ids[a], at[a], yaw, yaw, a, 0.0, 0.0, 0, 0.0, 0.0)
		f.update(0.016, Vector3.ZERO, 200.0, [], 8); last = f.joint(ids[CARRIED], 7).basis; turned = maxf(turned, others.get_rotation_quaternion().angle_to(last.get_rotation_quaternion()))
	ok(turned > 0.4, "a kick is seen: %.2f" % turned); ok(others.get_rotation_quaternion().angle_to(last.get_rotation_quaternion()) < 0.25, "and is over")
	# down on the feet again: the knees take it, nobody sinks
	var low := 9.0
	for i in 60:
		f.put(ids[TUMBLE], at[TUMBLE], yaw, yaw, 0, 0.0, 0.0, 0, 0.0, 0.0); f.update(0.016, Vector3.ZERO, 200.0, [], 8); for j in [14, 15]: low = minf(low, f.joint(ids[TUMBLE], j).origin.y) if i > 20 else low
	ok(low > 0.02 and f.joint(ids[TUMBLE], 2).origin.y > 1.3, "on their feet again: %.2f" % low)
## What one does fast: slide, along a wall, over an edge, on a cord, a dash, and in the water. acts: [action, metres a second along, sideways to the right, up, seconds]. -> what the joints did, from the feet.
const SWIFT := {slide = 27, wall_l = 28, wall_r = 29, vault = 30, hang = 31, dash = 7, fall = 13, swim = 26, run = 0, cut = 4}
func _swift(acts: Array, high := 0.0, tool := 0, fps := 120.0, eyes := false) -> Dictionary:
	var f := NativeFigures.new(); f.setup(2); var id := f.spawn(0, 1.0); var p := Vector3(0, high, 0); var dt := 1.0 / fps; var held := []; var r := {sane = true, turn = 0.0, leap = 0.0, eye = 0.0, calm = 0.0, low = 9.0, tip = "", look = "", f = f, id = id, neck = [], at = "", steps = 0, on = ""}
	for a: Array in acts:
		for i in roundi(a[4] * fps):
			@warning_ignore("integer_division")
			p += Vector3(a[2], a[3], -a[1]) * dt; f.eyes(id, eyes, 0.0, 0.0); f.put(id, p, 0.0, 0.0, SWIFT[a[0]], Vector2(a[1], a[2]).length(), 0.0, tool, 0.0, 0.0); f.update(dt, p, 100.0, [], 2); r.steps += f.landed().size() / 7
			var now := []; for j in 16: now.append(f.joint(id, j))
			var count := f.neck(id); if r.neck and count.distance_to(r.neck[-1]) * fps > r.eye: r.eye = count.distance_to(r.neck[-1]) * fps; r.look = "%s %.2f s" % [a[0], i * dt]
			if r.neck and i * dt > 0.35: r.calm = maxf(r.calm, count.distance_to(r.neck[-1]) * fps)
			r.neck.append(count); held.append(now + [p]); var long := roundi(fps / 12.0); if held.size() > long:   # bodies are drawn on twos
				var last: Array = held[-1 - long]; for j in 16:
					r.sane = r.sane and now[j].is_finite(); if j in [11, 3]: continue
					var by: float = (now[j].basis.orthonormalized() * last[j].basis.orthonormalized().transposed()).get_rotation_quaternion().get_angle(); if by > r.turn: r.turn = by; r.at = "%s %.2f s, joint %d" % [a[0], i * dt, j]
					var on: float = (now[j].origin - p).distance_to(last[j].origin - last[16]); if on > r.leap: r.leap = on; r.on = "%s %.2f s, joint %d" % [a[0], i * dt, j]
			for s: Array in [[14, Vector3(0, -0.1, -0.13)], [15, Vector3(0, -0.1, -0.13)], [14, Vector3(0, -0.1, 0.09)], [15, Vector3(0, -0.1, 0.09)], [7, Vector3.ZERO], [10, Vector3.ZERO], [0, Vector3.ZERO]]: var y: float = (now[s[0]] * s[1]).y - p.y; if y < r.low: r.low = y; r.tip = "%s %.2f s, joint %d" % [a[0], i * dt, s[0]]
	r.pos = p; r.joint = func(j: int) -> Vector3: return f.joint(id, j).origin - p
	r.head = func() -> Vector3: return (f.joint(id, 1).basis * Vector3.UP).normalized()
	return r
func test_swift_poses() -> void:
	# Low on the ground, never in it, and the eye sinks to a crouch.
	for tool in [0, 1, 3]:
		var r := _swift([["run", 8.0, 0.0, 0.0, 0.6], ["slide", 9.0, 0.0, 0.0, 0.8]], 0.0, tool); var eye: float = r.neck[-1].y
		ok(r.sane and eye > 0.6 and eye < 1.0, "a slide with tool %d: eye at %.2f m" % [tool, eye]); ok(r.low > -0.09, "nobody slides through the ground: %.3f m at %s" % [r.low, r.tip]); ok(r.joint.call(15).z < -0.45 and r.joint.call(14).z > r.joint.call(15).z + 0.3, "one leg ahead, one folded: %s %s" % [r.joint.call(15), r.joint.call(14)])
	var cut := _swift([["run", 8.0, 0.0, 0.0, 0.6], ["slide", 9.0, 0.0, 0.0, 0.6], ["cut", 9.0, 0.0, 0.0, 0.3]], 0.0, 1); ok(cut.neck[-1].y < 1.05, "whoever strikes in a slide stays down: %.2f m" % cut.neck[-1].y); cut = _swift([["run", 8.0, 0.0, 0.0, 0.6], ["cut", 8.0, 0.0, 0.0, 0.3]], 0.0, 1); ok(cut.neck[-1].y > 1.25, "who runs does not: %.2f m" % cut.neck[-1].y)
	# Along a wall: leaning away from it, feet on it by turns.
	for sd: float in [-1.0, 1.0]:
		var called: String = "wall_l" if sd < 0.0 else "wall_r"; var r := _swift([["run", 8.0, 0.0, 0.0, 0.6], [called, 8.0, 0.0, 0.3, 0.7]], 3.0); var lean := rad_to_deg(asin(-r.head.call().x * sd)); ok(r.sane and lean > 14.0 and lean < 32.0, "%s: %.0f degrees away from the wall" % [called, lean])
		var near := 9.0; var far := -9.0; var f: NativeFigures = r.f; var p: Vector3 = r.pos; var first := 9.0; var other := -9.0
		for i in 90: p += Vector3(0, 0, -8.0 / 120.0); f.put(r.id, p, 0.0, 0.0, SWIFT[called], 8.0, 0.0, 0, 0.0, 0.0); f.update(1.0 / 120.0, p, 100.0, [], 2); for j in [14, 15]: var x: float = (f.joint(r.id, j).origin - p).x * sd; near = minf(near, x); far = maxf(far, x)
		for i in 60: var d: float = f.joint(r.id, 14).origin.z - f.joint(r.id, 15).origin.z; first = minf(first, d); other = maxf(other, d); p += Vector3(0, 0, -8.0 / 120.0); f.put(r.id, p, 0.0, 0.0, SWIFT[called], 8.0, 0.0, 0, 0.0, 0.0); f.update(1.0 / 120.0, p, 100.0, [], 2)
		ok(far > 0.25 and far < 0.50 and near > -0.1, "%s: the feet are at the wall, not in it: %.2f to %.2f m" % [called, near, far]); ok(first < -0.3 and other > 0.3, "and run: %.2f %.2f" % [first, other])
	# On a cord both hands are where it is, however fast it goes.
	for v: float in [0.0, 8.0, 20.0, 40.0]:
		var r := _swift([["fall", v, 0.0, -1.0, 0.4], ["hang", v, 0.0, -0.05 * v, 0.9]], 90.0); var f: NativeFigures = r.f; var hands := [f.shown(r.id, 12).origin - r.pos, f.shown(r.id, 5) * Vector3(-0.002, -0.345, -0.045) - r.pos]; ok(r.sane and hands.all(func(held): return absf(held.y - 2.25) < 0.12), "on a cord at %.0f m/s: hands at %s" % [v, hands])
	# A dash goes where they go, stays upright, and turns nobody over.
	for d: Vector2 in [Vector2(0, 13), Vector2(0, -13), Vector2(13, 0), Vector2(-13, 0)]:
		var r := _swift([["run", 0.0, 0.0, 0.0, 0.5], ["dash", d.y, d.x, 0.0, 0.16]]); var up: Vector3 = r.head.call(); ok(r.sane and up.y > 0.85 and r.neck[-1].y > 1.25 and r.neck[-1].y < 1.55, "a dash to %s: head up %s, eye at %.2f m" % [d, up, r.neck[-1].y]); ok(r.low > -0.09, "not in the ground: %.2f" % r.low)
	# In the water: head first where they go, down, level and up. On top the face stays over it.
	var swim := {top = [[["run", 3.0, 0.0, 0.0, 0.5], ["swim", 3.6, 0.0, 0.0, 1.5]], 0.45, 0.95], down = [[["run", 1.0, 0.0, 0.0, 0.3], ["swim", 1.0, 0.0, 0.0, 0.5], ["swim", 0.0, 0.0, -3.4, 1.6]], -1.1, -0.85], dive = [[["run", 1.0, 0.0, 0.0, 0.3], ["swim", 1.0, 0.0, 0.0, 0.5], ["swim", 2.5, 0.0, -2.5, 1.4]], -0.95, -0.45], level = [[["run", 1.0, 0.0, 0.0, 0.3], ["swim", 1.0, 0.0, -3.0, 1.0], ["swim", 3.4, 0.0, 0.0, 1.0]], -0.35, 0.35], up = [[["run", 1.0, 0.0, 0.0, 0.3], ["swim", 1.0, 0.0, -3.0, 1.2], ["swim", 1.5, 0.0, 2.5, 1.0]], 0.60, 1.1]}
	for k: String in swim:
		for eyes in [false, true]:
			var r := _swift(swim[k][0], 0.0, 0, 120.0, eyes); var up: Vector3 = r.head.call(); ok(r.sane and up.y > swim[k][1] and up.y < swim[k][2], "swimming %s: head towards %s" % [k, up]); ok(r.eye < 9.0 and r.calm < 1.0 and r.neck.all(func(count): return count.y > 0.85 and count.y < 1.65 and Vector2(count.x, count.z).length() < 0.6), "%s: the eye stays with it: %.1f m/s (%s), then %.1f, %.2f m" % [k, r.eye, r.look, r.calm, r.neck.map(func(count): return count.y).min()]); ok(r.steps <= 2, "%s: no steps in the water: %d" % [k, r.steps])
	var glide := _swift([["swim", 1.0, 0.0, -3.0, 0.8], ["swim", 9.0, 0.0, 0.0, 0.9]]); var g: NativeFigures = glide.f; var chest: Transform3D = g.joint(glide.id, 1); for j in [6, 9]: ok((chest.basis.orthonormalized().inverse() * g.joint(glide.id, j).basis * Vector3.DOWN).y < -0.5, "in a fast glide the arms lie along the body")
	var hint := NativeFigures.new(); hint.setup(1); var h := hint.spawn(0, 1.0); var q := Vector3.ZERO
	for i in 180: q.z -= 3.4 / 120.0; hint.put(h, q, 0.0, 0.0, 26, 3.4, 0.0, 0, 0.0, 0.0); hint.meet(h, 4.0); hint.update(1.0 / 120.0, q, 100.0, [], 1)
	ok((hint.joint(h, 1).basis * Vector3.UP).normalized().y < 0.35, "whoever is told of four metres of water lies level at once")
	# From one into the next nothing jumps, at any frame rate.
	var chains := {wade = [["run", 3.0, 0.0, 0.0, 0.5], ["swim", 3.0, 0.0, 0.0, 0.8], ["run", 3.0, 0.0, 0.0, 0.5]], slide_run = [["run", 8.0, 0.0, 0.0, 0.5], ["slide", 9.0, 0.0, 0.0, 0.6], ["run", 8.0, 0.0, 0.0, 0.5]], slide_jump = [["slide", 9.0, 0.0, 0.0, 0.6], ["fall", 9.0, 0.0, 5.0, 0.1], ["fall", 9.0, 0.0, 3.0, 0.1], ["fall", 9.0, 0.0, 1.0, 0.1], ["fall", 9.0, 0.0, -1.0, 0.1], ["fall", 9.0, 0.0, -3.0, 0.1], ["slide", 9.0, 0.0, 0.0, 0.4]], wall_fall = [["wall_l", 8.0, 0.0, 0.5, 0.6], ["fall", 7.0, 3.0, 4.0, 0.4], ["wall_r", 8.0, 0.0, 0.5, 0.5]], vault_run = [["run", 6.0, 0.0, 0.0, 0.5], ["vault", 4.0, 0.0, 3.0, 0.35], ["run", 6.0, 0.0, 0.0, 0.5]], dash_run = [["run", 8.0, 0.0, 0.0, 0.5], ["dash", 13.0, 0.0, 0.0, 0.22], ["run", 8.0, 0.0, 0.0, 0.4]], dash_air = [["fall", 8.0, 0.0, 2.0, 0.3], ["dash", 0.0, 13.0, 0.0, 0.22], ["fall", 0.0, 9.0, -2.0, 0.4]], cord = [["fall", 9.0, 0.0, 2.0, 0.3], ["hang", 14.0, 0.0, -1.0, 0.7], ["fall", 14.0, 0.0, -3.0, 0.5]], fast = [["run", 8.0, 0.0, 0.0, 0.3], ["fall", 40.0, 0.0, 5.0, 0.1], ["fall", 40.0, 0.0, 3.0, 0.1], ["fall", 40.0, 0.0, 1.0, 0.1], ["fall", 40.0, 0.0, -1.0, 0.1], ["fall", 40.0, 0.0, -3.0, 0.1], ["fall", 40.0, 0.0, -5.0, 0.1], ["fall", 40.0, 0.0, -7.0, 0.1], ["fall", 40.0, 0.0, -9.0, 0.1], ["slide", 38.0, 0.0, 0.0, 0.5]], fish = [["run", 1.0, 0.0, 0.0, 0.3], ["swim", 2.0, 0.0, -3.0, 0.8], ["swim", 4.0, 0.0, 5.0, 0.5], ["fall", 4.0, 0.0, 5.0, 0.1], ["fall", 4.0, 0.0, 3.0, 0.1], ["fall", 4.0, 0.0, 1.0, 0.1], ["fall", 4.0, 0.0, -1.0, 0.1], ["fall", 4.0, 0.0, -3.0, 0.1], ["fall", 4.0, 0.0, -5.0, 0.1], ["swim", 3.0, 0.0, -1.0, 0.6]]}
	for k: String in chains:
		for fps: float in [40.0, 120.0]:
			var r := _swift(chains[k], 50.0 if k in ["wall_fall", "dash_air", "cord", "fish"] else 0.0, 0, fps); ok(r.sane and r.turn < 2.7 and r.leap < 1.15, "%s at %.0f frames: within a twelfth a joint turns %.2f rad (%s), goes %.2f m (%s)" % [k, fps, r.turn, r.at, r.leap, r.on]); ok(r.eye < 9.0, "%s: the eye %.1f m/s (%s)" % [k, r.eye, r.look])
## On a ladder hands and feet take turns as far as they rise, rest when they rest, and nobody takes steps.
func test_climb_pose() -> void:
	const CLIMB := 25; var f := NativeFigures.new(); f.setup(4); var id := f.spawn(0, 1.0); var y := 0.0; var gap := [9.0, -9.0]; var others := 0.0; var sane := true; var landed := 0
	for i in 260:
		if i < 160: y += 3.2 * 0.016
		f.put(id, Vector3(0, y, 0), 0.0, 0.0, CLIMB, 0.0, 0.0, 0, 0.0, 0.0); f.update(0.016, Vector3.ZERO, 200.0, [], 4); landed += f.landed().size(); if i < 30: continue
		var by: float = f.joint(id, 14).origin.y - f.joint(id, 15).origin.y; for j in 16: sane = sane and f.joint(id, j).is_finite()
		if i < 160: gap = [minf(gap[0], by), maxf(gap[1], by)]
		elif i == 210: others = by
		elif i > 210: sane = sane and absf(by - others) < 0.02
	ok(sane and landed == 0, "still when they rest, no steps: %d" % landed); ok(gap[0] < -0.15 and gap[1] > 0.15, "one foot, then the other: %s" % [gap])
## A crowd told to do the same thing at the same moment does not move as one.
func test_crowd() -> void:
	var f := NativeFigures.new(); f.setup(12); var ids := []; for i in 12: ids.append(f.spawn(1, 1.0))
	var z := 0.0; var down := {}; var spread := 0.0
	for q in 300:
		z -= 6.5 * minf(1.0, q / 15.0) / 60.0; for i in 12: f.put(ids[i], Vector3(i * 2.0, 0, z), 0.0, 0.0, 0, 6.5, 0.0, 1, 0.0, 0.0)
		f.update(1.0 / 60, Vector3(12, 0, z), 200.0, [], 12); var a := f.landed(); for i in range(0, a.size(), 7): if q > 180: down[q] = down.get(q, 0) + 1
		if q > 180: var lo := 9.0; var hi := -9.0; for i in ids: var s: float = f.joint(i, 14).origin.z - z; lo = minf(lo, s); hi = maxf(hi, s); spread = maxf(spread, hi - lo) if hi > lo else spread
	ok(down.values().max() <= 6, "%d of 12 set a foot down in the same frame" % down.values().max()); ok(spread > 0.7, "legs are spread over the stride: %.2f m" % spread)
func test_swift() -> void:
	var q := eden_(["A", "B"], "lamb", 5); var s: Sim = q[0]; var b: Beasts = q[2]; var o: Vector2 = q[4]; for i in 30: b.bring("hare", o + Vector2(i * 14.0 - 200.0, 30), 4)
	var a: PackedByteArray = s.parts.beasts.swift(s.players[1]); ok((a.size() - 4) % 10 == 0 and a.size() > 500 and a.size() < 1200, "%d bytes" % a.size())
	for i in range(4, a.size(), 10): var at := Vector2(a.decode_u16(i + 3), a.decode_u16(i + 5)) / 32.0 - Vector2(1024, 1024); ok(at.distance_to(o) < 252.0 and at.distance_to(beast_at(b.herd, a.decode_u16(i))) < 0.05, "in its place")
	s.players[2].pos = s.terrain.at(-o * 0.9); ok(o.distance_to(s.players[2].p2()) > 500.0 and b.swift(s.players[2]).is_empty(), "nothing for who is far away"); ok(Part.new().swift(s.players[1]).is_empty() and Part.new().pack_room(s.players[1]) == 0, "other parts have none")
