extends "res://staging/scene.gd"
## Beasts and serpents: one worm, the eight kinds on a meadow, the crooked serpent, and inside one.

static func serves() -> Dictionary:
	var l := {}
	l["beast"] = {play = "_beast", played = true, staged = "_beast_stage"}
	for n: String in ["beasts", "beasts_night", "naming"]:
		l[n] = {play = "_beasts", played = true}
	for n: String in ["belly", "bulge"]:
		l[n] = {play = "_jonah", played = true}
	l["serpent*"] = {play = "_serpent", played = true, settled = "_serpent_settle"}
	return l

static func _beast_stage(s: Sim, o: Dictionary) -> void:
	var at := _flat(s); var e := s.serpents.spawn_worm(at, false, false, String(o.get("sub", ""))); e.yaw = 0.9; e.pos = at + Vector2(sin(0.9), cos(0.9)) * 52.0; e.target = at; if not o.has("alone"): var h := s.spawn("harvester", at); h.maxhp = 600.0; h.hp = float(o.get("hp", "300")); h.yaw = 2.2

static func _serpent_settle(s: Sim, o: Dictionary) -> void:
	_serpent_stage(s); if not o.has("clock"): s.clock = 0.40

func _serpent() -> void:
	_serpent_shot(String(a.shot).trim_prefix("serpent").trim_prefix("_"))

## `--shot beast`: one worm through everything it does, a picture at each of these moments: what it is doing, seconds into it, camera (right, up, back from
## where it comes up), what it looks at. `--only strike,slam`, `--sub old`, `--alone x` without the harvester, `--hp 600` for one that survives.
const BEAST := [["mound", "approach", 1.6, Vector3(-46, 3, 34), Vector3(0, 2, 12)], ["swell", "emerge", 0.35, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["breach", "emerge", 0.75, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["strike", "emerge", 1.12, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["thrown", "emerge", 1.3, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["rise", "emerge", 1.7, Vector3(-46, 3, 14), Vector3(0, 9, -4)], ["hang", "emerge", 2.6, Vector3(-46, 3, 14), Vector3(0, 9, -6)], ["fall", "emerge", 3.6, Vector3(-46, 3, 14), Vector3(0, 8, -8)], ["over", "emerge", 3.2, Vector3(-40, 5, 20), Vector3(0, 3, 0)], ["slam", "emerge", 4.4, Vector3(-46, 3, 14), Vector3(0, 6, -8)], ["after", "emerge", 4.95, Vector3(-46, 3, 14), Vector3(0, 6, -8)], ["crawl", "circle", 4.0, Vector3(-46, 14, -30), Vector3(0, 2, -14)], ["coil", "circle", 11.0, Vector3(-80, 60, 0), Vector3(-20, 0, 0)], ["dive", "leave", 1.5, Vector3(-60, 8, -30), Vector3(0, 2, -10)], ["down", "leave", 4.5, Vector3(-60, 8, -30), Vector3(0, 2, -10)], ["tail", "gone", 1.0, Vector3(-60, 8, -30), Vector3(0, 2, -10)], ["last", "gone", 4.0, Vector3(-60, 8, -30), Vector3(0, 2, -10)]]
func _beast() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; cam.fov = 55.0; var s := Net.sim; var o: Sim.Ent = s.ents.values().filter(func(x): return x.kind == "worm")[0]; var base := Transform3D(Basis(Vector3.UP, o.yaw), w.terrain.at(o.target)); p.pos = w.terrain.at(o.target + Vector2(200, 0)); s.worm_cd = 1e9; s.threat = -1e9; var id := o.id; var since := {}; var v := {}
	for q in BEAST:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		var k := 2.0 if o.sub == "old" else 1.0; var at := base; if q[1] in ["circle", "leave"]: at.origin = w.terrain.at(o.pos); at.basis = Basis(Vector3.UP, o.yaw)
		while true:
			if q[1] == "leave" and o.state == "circle": o.t = 40.0
			v = w.ents.view.get(id, {}); var now: String = v.get("state", "gone"); if not since.has(now) and (now != "gone" or since.has("leave")): since[now] = t
			if q[1] in ["circle", "leave"] and now in ["circle", "leave"] and q[1] != now: at.origin = w.terrain.at(v.pos); at.basis = Basis(Vector3.UP, v.yaw)
			if q[1] == "circle": at.origin = w.terrain.at(o.pos); at.basis = Basis(Vector3.UP, o.yaw)
			var e: Vector3 = at * (q[3] * k); e.y = maxf(e.y, w.terrain.height(e.x, e.z) + q[3].y); cam.look_at_from_position(e, at * (q[4] * k)); if q[1] != "gone" or not has_meta("eye"): pass
			else: cam.transform = get_meta("eye")
			if q[1] == "leave": set_meta("eye", cam.transform)
			if since.has(q[1]) and t - since[q[1]] >= q[2] or t > 200.0: break
			get_viewport().disable_3d = not since.has(q[1]) or t - since[q[1]] < q[2] - 1.3   # software Vulkan is slow: draw only what leads up to a picture
			await get_tree().process_frame
		var g: Array = w.ents.going; print("  %-7s %5.1f s  %s %.1f s  %s" % [q[0], t, v.get("state", "gone"), t - since.get(q[1], t), "" if g.is_empty() else "going: head %.1f over the sand, last ring %.1f" % [g[0].head.y - w.terrain.height(g[0].head.x, g[0].head.z), w.ents.worms.rings()[23].origin.y - w.terrain.height(w.ents.worms.rings()[23].origin.x, w.ents.worms.rings()[23].origin.z)]])
		get_viewport().disable_3d = false; if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0])
	print("SHOT beast"); get_tree().quit()
## `--shot beasts`: all eight kinds on a meadow, half of them walking, as somebody sees them. More with `--only`: far from 20 m away among flowers, where the small ones keep out of them, `lawn` the same on open grass, side and front in line,
## `run`, `slope` across a hill, `steps` six moments of one walk. `beasts_night` the lion among lambs, `naming` the field open over a hart.
func _beasts() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var f := w.feature("beasts"); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); s.worm_cd = 1e9; s.raid_t = 1e9; Net.swift.disconnect(w._swift); p.control = false; p.puppet = true
	var c := Vector2(float(a.get("x", "60")), float(a.get("z", "215"))); var names := {lamb = "Kevin", hart = "Bucky", fox = "Ruth", hare = "Obadiah", dove = "Peace", raven = "Elijah", ass = "Balaam", lion = "Gerald"}
	f.given = {}; if a.shot != "naming": for k in names: f.given[k] = [names[k], "Asher", 2]
	var play := func(l: Array, sec: float) -> void:
		var from := t; var last := -1.0; f.view = NativeHerdView.new(); f.view.level = w.garden.level
		while t - from < sec:
			if t - from - last >= 0.099: last = t - from; f.swift(Stage.beasts(t - from, l))
			RenderingServer.render_loop_enabled = t - from > sec - 0.2; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + ("_" + n if n else "") + ".png"); print("SHOT ", a.shot, " ", n)
	var look := func(eye: Vector2, up: float, to: Vector2, high: float, lens: float) -> void: p.pos = w.terrain.at(eye + (eye - to).normalized() * 5.0); p.camera_owned = false; w.hud.visible = false; cam.fov = lens; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); cam.look_at_from_position(w.terrain.at(eye) + Vector3.UP * up, w.terrain.at(to) + Vector3.UP * high)
	var row := func(yaw: float, gait: int, v: float, gap: float, deep: float, at: Vector2) -> Array: return Beasts.KINDS.map(func(k): var i := Beasts.KINDS.find(k); return [k, at + Vector2((i - 3.5) * gap, deep), yaw, 5 if gait == 3 and k in ["dove", "raven"] else gait, v * Data.BEASTS[k].run / 9.0 if gait == 3 else v, 1.6 if gait == 3 and k in ["dove", "raven"] else 0.0])
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	if a.shot == "naming":
		var one := [["hart", c + Vector2(0.3, -4.2), 0.9, 0, 0.0, 0.0]]; look.call(c, 1.66, c + Vector2(0.3, -4.2), 0.95, 62.0); await play.call(one, 1.5); w.hud.visible = true; f._open("hart"); f._left = 31.0; await play.call(one, 0.8); f.open_ = true; await snap.call(""); get_tree().quit(); return
	var clear := func(q: Vector2, r: float) -> bool: return range(16).all(func(i): return not NativeHerd.flowers(q + Vector2.from_angle(i * TAU / 8.0) * r * (1.0 if i < 8 else 0.5)) and not w.terrain.is_rock(q.x, q.y))
	var lawn := func(q: Vector2, r: float) -> Vector2:
		for i in 900: var o := q + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.2; if clear.call(o, r): return o
		return q
	if a.shot == "beasts_night":
		c = lawn.call(c, 6.0) + Vector2(-4, 6)
		s.clock = float(a.get("clock", "0.93")); w.st.clock = s.clock; w.sky.clock = s.clock; look.call(c, 1.5, c + Vector2(0, -5), 0.35, 42.0); await play.call([["lion", c + Vector2(-0.4, -5.4), 2.2, 4, 0.0, 0.0], ["lamb", c + Vector2(1.2, -4.6), 2.7, 4, 0.0, 0.0], ["lamb", c + Vector2(-1.7, -4.3), 3.6, 4, 0.0, 0.0], ["lamb", c + Vector2(2.0, -6.3), 1.2, 4, 0.0, 0.0], ["ass", c + Vector2(3.4, -8.0), 0.6, 0, 0.0, 0.0], ["dove", c + Vector2(0.4, -3.6), 2.5, 0, 0.0, 0.0]], 1.6); await snap.call(""); get_tree().quit(); return
	var herd := [["lion", c + Vector2(-4.6, -9.0), 2.5, 0, 0.0, 0.0], ["hart", c + Vector2(3.6, -10.0), 0.9, 0, 0.0, 0.0], ["hart", c + Vector2(6.6, -13.0), 1.6, 1, 0.0, 0.0], ["ass", c + Vector2(-0.8, -11.5), 1.7, 2, 1.0, 0.0], ["lamb", c + Vector2(-1.7, -6.9), 2.2, 1, 0.0, 0.0], ["lamb", c + Vector2(0.1, -7.6), 2.6, 2, 0.7, 0.0], ["lamb", c + Vector2(-2.6, -8.0), 3.4, 0, 0.0, 0.0], ["fox", c + Vector2(3.6, -6.8), 1.5, 2, 1.0, 0.0], ["hare", c + Vector2(1.7, -6.0), 2.4, 0, 0.0, 0.0], ["dove", c + Vector2(0.55, -5.6), 2.2, 0, 0.0, 0.0], ["dove", c + Vector2(-0.4, -7.5), 1.2, 5, 1.0, 1.7], ["raven", c + Vector2(-3.2, -6.0), 4.2, 0, 0.0, 0.0]]
	if want.call(""): look.call(c, 1.62, c + Vector2(0, -9), 0.55, 58.0); await play.call(herd, 1.6); await snap.call("")
	if want.call("near"): look.call(c + Vector2(0.2, -1.8), 0.95, c + Vector2(0, -8), 0.45, 52.0); await play.call(herd, 1.6); await snap.call("near")
	if want.call("far"): look.call(c, 1.62, c + Vector2(0, -20), 0.5, 36.0); await play.call(row.call(PI * 0.5, 0, 0.0, 1.7, -20.0, c).map(func(q): return [q[0], lawn.call(q[1], 0.3) if q[0] in ["fox", "hare", "dove", "raven"] else q[1]] + q.slice(2)), 1.2); await snap.call("far")
	if want.call("lawn"): var o: Vector2 = lawn.call(c, 13.0); look.call(o + Vector2(5, 11), 1.62, o + Vector2(0, -9), 0.5, 40.0); await play.call(row.call(PI * 0.5, 0, 0.0, 1.7, -10.0, o), 1.2); await snap.call("lawn")
	if want.call("front"): look.call(c, 1.2, c + Vector2(0, -9), 0.6, 50.0); await play.call(row.call(PI, 0, 0.0, 1.25, -9.0, c), 1.2); await snap.call("front")
	if want.call("walk"): look.call(c, 1.0, c + Vector2(0, -9), 0.6, 58.0); await play.call(row.call(PI * 0.5, 2, 1.0, 1.7, -9.0, c + Vector2(1.6, 0)), 1.65); await snap.call("walk")
	if want.call("run"): look.call(c, 1.0, c + Vector2(0, -9), 0.6, 58.0); await play.call(row.call(PI * 0.5, 3, 9.0, 1.7, -9.0, c + Vector2(12.0, 0)), 1.3); await snap.call("run")
	if want.call("slope"):
		var best := c; var most := 0.0
		for x in range(-60, 61, 6): for z in range(-60, 61, 6): var q := c + Vector2(x, z); var h := absf(w.terrain.height(q.x + 4.0, q.y) - w.terrain.height(q.x - 4.0, q.y)) / 8.0; if h > most and h < 0.5: most = h; best = q
		look.call(best + Vector2(0, 9), 1.4, best, 0.5, 56.0); await play.call(row.call(PI * 0.5, 2, 1.0, 1.6, 0.0, best + Vector2(1.6, 0)), 1.65); await snap.call("slope"); print("SHOT slope %.2f" % most)
	if want.call("steps"):   # the same foot stays on the same blade of grass: six pictures from one place
		look.call(c, 0.7, c + Vector2(0, -4), 0.45, 44.0); for i in 6: await play.call([["hart", c + Vector2(1.7, -5.0), PI * 0.5, 2, 1.3, 0.0], ["lion", c + Vector2(-0.4, -4.4), PI * 0.5, 2, 1.0, 0.0], ["lamb", c + Vector2(1.6, -3.4), PI * 0.5, 2, 0.7, 0.0]], 1.0 + i * 0.133); await snap.call("step%d" % i)
	get_tree().quit()
# ---------------------------------------------------------------- the crooked serpent
## `--shot serpent_strike`, `serpent_sweep`, `serpent_breathe`, `serpent_burst`, `serpent_coil`, any act of Data.SERPENT: the crooked serpent in that act through
## the real client, seen by a pilgrim inside its ring. `serpent` alone: it circles. `--at 1.8` seconds into the act. `--hud` with its bar.
## act: [seconds into it, the camera and where it looks, in metres from the middle with x towards the base of its neck, lens]
const SERPENT_VIEWS := {
	circle = [3.0, Vector3(-30, 7, 22), Vector3(42, 9, -8), 75], wake = [4.8, Vector3(-28, 3, 14), Vector3(45, 18, 0), 75], strike = [1.7, Vector3(-4, 4, 46), Vector3(28, 8, -8), 74],
	sweep = [1.65, Vector3(-30, 8, 26), Vector3(30, 4, -4), 75], breathe = [2.2, Vector3(-6, 5, 40), Vector3(30, 5, 0), 74], burst = [1.4, Vector3(-30, 4, 30), Vector3(8, 14, -6), 74],
	swim = [2.0, Vector3(-18, 7, 28), Vector3(8, 1, -4), 75], caught = [2.0, Vector3(-16, 6, 34), Vector3(12, 6, -6), 74], coil = [8.6, Vector3(-9, 9, 6), Vector3(20, 7, -5), 90], lay = [4.0, Vector3(-18, 4, 30), Vector3(16, 7, -4), 74],
}
## Stands where the rules will: says what the serpent does, and keeps it there.
class SerpentStands extends Part:
	var told := {}
	func state() -> Dictionary: return told
static func _serpent_stage(s: Sim) -> void:
	s.ents.clear(); s.raid_t = Data.WRATH.never; s.worm_cd = 1e9; var p := SerpentStands.new(); p.id = "serpent"; p.s = s; s.parts.serpent = p
func _serpent_shot(act: String) -> void:
	if act == "": act = "circle"
	cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var f: Feature = w.feature("serpent"); var part: SerpentStands = Net.sim.parts.serpent
	for n in w.find_children("merchants*", "Node3D", true, false): n.visible = false
	var D := Data.SERPENT; var mid: Vector2 = f.mid; var v: Array = SERPENT_VIEWS[act]; var long := float(a.get("at", str(v[0])))
	var gone := float(a.get("gone", "0.0")); var turn: float = gone / D.ring
	var g := func(q: Vector3) -> Vector3: var r := mid + Vector2(q.x, q.z).rotated(turn); return Vector3(r.x, w.terrain.height(r.x, r.y) + q.y, r.y)
	var to := mid if act in ["wake", "coil"] else mid + Vector2(14, -6).rotated(turn); var round_: float = D.acts.coil.ring if act == "coil" else D.ring
	var eye: Vector3 = g.call(v[1]); var look: Vector3 = g.call(v[2]); if a.has("eye"): var q: PackedFloat64Array = String(a.eye).split_floats(","); eye = g.call(Vector3(q[0], q[1], q[2])); if q.size() > 5: look = g.call(Vector3(q[3], q[4], q[5]))
	cam.fov = v[3]; cam.look_at_from_position(eye, look)
	var folk := [w.figs.nat.spawn(0, 1.0), w.figs.nat.spawn(1, 1.0), w.figs.nat.spawn(2, 1.0)]; var way := Vector2(look.x - eye.x, look.z - eye.z).normalized(); p.pos = w.terrain.at(Vector2(eye.x, eye.z) - way * 8.0); w.ward = 2
	var coals := []; if act in ["breathe", "coil"]: for i in 3: var c: Vector2 = mid + Vector2(6.0 + i * 11.0, 16.0 - i * 13.0).rotated(turn); coals.append([c.x - 6.0, c.y - 2.0 + i, c.x + 6.0, c.y + 3.0 - i, i + 1, 30.0])
	var told := func(what: String, sec: float) -> void: part.told = {a = [what, gone, to.x, to.y, round_, sec, 0], hp = 0.55 if act != "lay" else 0.0, open = a.has("open"), pinned = false, missing = [], coals = coals}
	told.call("circle" if act != "lay" else "lay", 0.0); f.state(part.told)
	RenderingServer.render_loop_enabled = false   # nobody sees the frames in between. Needs --fixed-fps
	for i in 30: told.call(f.act, f.since); await get_tree().process_frame
	if act != f.act: told.call(act, 0.0); f.state(part.told)
	var i := 0
	while f.since < long or i < 8:
		RenderingServer.render_loop_enabled = f.since > long - 0.25
		told.call(act, f.since)
		for j in folk.size():
			var q: Vector2 = Vector2(eye.x, eye.z) + way * (9.0 + 6.0 * j) + way.orthogonal() * [3.5, -4.0, 6.0][j]; var face := atan2(-way.x, -way.y) + PI
			w.figs.nat.put(folk[j], w.terrain.at(q), face, face, Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
		await get_tree().process_frame; i += 1
	RenderingServer.render_loop_enabled = true; told.call(act, f.since)
	if DisplayServer.get_name() != "headless":
		for k in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.out)
	print("SHOT %s at %.2f" % [a.shot, f.since]); get_tree().quit()
## `--shot belly`: swallowed with a friend, through your own eyes and with the real rules: across, the throat, a blow on the wall, the lamp above. `--shot bulge`: a serpent
## with somebody in it beside an empty one, from 40 and 60 m, the cough, the flight, and who comes out of it. `--who 3,8` dresses the two, `--only` takes just some pictures.
func _jonah() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := _flat(s); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); var who := String(a.get("who", "3,8")).split_floats(","); s.worm_cd = 1e9; s.raid_t = 1e9; s.threat = -1e9; s.gear = {}
	Settings.profile.look = Look.to_text(Look.any(int(who[0]))); w.ents.dress(w.my_id); var b := s.join(2, "Benjamin"); b.guise = Look.any(int(who[1])); w.looks[2] = b.guise; var o := s.join(3, "Ilyra"); o.guise = Look.any(5); w.looks[3] = o.guise; var line := []; var air := [Vector3.ZERO, false]
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.17; b.stamp = s.time; o.stamp = s.time; var dt := get_process_delta_time(); for q in line: q[1] += dt; q[0].pos = q[2] + Vector2(-sin(q[0].yaw), -cos(q[0].yaw)) * q[1] * 4.0; q[0].yaw = q[3]
			if air[1]: air[0].y -= Player.G * dt; b.pos += air[0] * dt; b.anim = Figures.TUMBLE; var g := w.terrain.height(b.pos.x, b.pos.z); if b.pos.y < g: b.pos.y = g; air[1] = false; b.anim = 0
			if a.shot == "bulge": for k in w.garden._f: if k.x > 3 and k.x < 7: for m in w.garden._f[k].nodes: m.visible = false
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void:
		if only and not n in only: return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT jonah ", n)
	var worm := func(at: Vector2) -> Sim.Ent: var e := s.spawn("worm", at); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; return e
	if a.shot == "belly":   # out of a real bite, as players see it: its body still comes up through where the room hangs
		p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(c); w.tv.update(p.pos, 0.0); o.pos = w.terrain.at(c + Vector2(70, 0)); b.pos = w.terrain.at(c + Vector2(1.5, 0.5)); await step.call(1.5); var e: Sim.Ent = worm.call(c); e.state = "emerge"
		var late := t + 4.0; while p.on == 0 and t < late: b.stamp = s.time; await get_tree().process_frame
		if p.on == 0: print("SHOT jonah: not swallowed"); get_tree().quit(1); return
		s.request(2, "gulped", [e.id]); b.anim = Figures.SIT; await step.call(0.2); await snap.call("open"); for i in 15: await step.call(1.0); await snap.call("s%02d" % (i + 1))
		for q in [["friend", 0.0, -0.05], ["throat", 0.42, 0.02], ["left", 1.3, 0.0], ["right", -1.2, 0.0], ["lamp", 0.1, 0.75], ["floor", 0.0, -0.8]]: var y: float = w.feature("jonah").seat(p.on, p.seat).basis.get_euler().y + q[1]; p.yaw = y; p.body_yaw = y; p.pitch = q[2]; await step.call(0.4); await snap.call(q[0])
		p.yaw = w.feature("jonah").seat(p.on, p.seat).basis.get_euler().y; p.pitch = -0.05; w.feature("jonah").press(); await step.call(0.2); await snap.call("blow"); await step.call(0.6)
		w.feature("jonah")._throw(p.on); b.anim = Figures.POUND; await step.call(0.13); await snap.call("friend_blow"); b.anim = Figures.SIT; await step.call(0.8); s.parts.jonah.out(e.id, "wound"); await step.call(0.12); await snap.call("cough"); await step.call(0.5); await snap.call("flight"); get_tree().quit(); return
	var low := INF   # the flattest wide field, without trees: both of them have to be seen from end to end
	for i in 6000:
		var q := Vector2.from_angle(i * 2.4) * (150.0 + i * 0.2); var u := INF; var v := -INF
		@warning_ignore("integer_division")
		for k in 30: var h := w.terrain.height(q.x - 40.0 + 30.0 * (k % 6), q.y - 20.0 + 22.0 * (k / 6)); u = minf(u, h); v = maxf(v, h)
		if v - u < low and u > 3.0: low = v - u; c = q
	var yaw := PI * 0.5; var full: Sim.Ent = worm.call(c + Vector2(20, 14)); var free: Sim.Ent = worm.call(c + Vector2(20, -16)); full.yaw = yaw; free.yaw = yaw; line = [[full, 0.0, full.pos, yaw], [free, 0.0, free.pos, yaw]]
	p.pos = w.terrain.at(c + Vector2(0, 60)); s.players[1].pos = p.pos; w.hud.visible = o_hud(); p.camera_owned = false; p.view.first_person = false; w.tv.update(p.pos, 0.0); o.pos = w.terrain.at(c + Vector2(60, 40)); b.pos = w.terrain.at(c + Vector2(18, 14)); await step.call(0.5)
	s.parts.jonah._takes(b, full, 0.0); s.request(2, "gulped", [full.id]); b.anim = Figures.SIT; var see := func(far: float, lens: float) -> void: var m := Vector2(full.pos.x + 42.0, c.y); var q := w.terrain.at(m + Vector2(0, 0.8) * far); cam.fov = lens; cam.look_at_from_position(q + Vector3.UP * far * 0.6, w.terrain.at(m) + Vector3.UP * 2.0)
	await step.call(6.0); see.call(40.0, 60.0); await step.call(0.1); await snap.call("40"); see.call(60.0, 60.0); await step.call(0.1); await snap.call("60"); see.call(60.0, 75.0); w.feature("jonah")._throw(full.id); await step.call(0.12); await snap.call("writhe"); await step.call(0.5)
	see.call(45.0, 75.0); s.parts.jonah.out(full.id, "horn"); air[0] = Vector3(-sin(yaw), 0, -cos(yaw)) * sqrt(Data.JONAH.cough * Data.JONAH.cough - 6.9 * 6.9) + Vector3.UP * 6.9; air[1] = true
	for i in 5: await step.call(0.1 if i == 0 else 0.2); await snap.call("cough_%d" % i)
	while air[1]: await step.call(0.1)
	line = []; await step.call(0.8)
	for q in [["front", 0.0], ["back", PI]]: cam.fov = 40.0; var d := Vector3(-sin(b.yaw + q[1]), 0, -cos(b.yaw + q[1])); cam.look_at_from_position(b.pos + d * 3.6 + Vector3.UP * 1.6, b.pos + Vector3.UP * 0.95); await step.call(0.5); await snap.call("slime_" + q[0])
	get_tree().quit()
