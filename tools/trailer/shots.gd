extends Node
## The trailer, as code. `-- --trailer N --out DIR` renders shot N to DIR/0000.jpg and on. `--probe x` writes only three
## frames. Each shot: duration, time of day, seconds to run before filming, set-up, camera. Cut by tools/trailer/cut.py.

var w: World; var a := {}; var n := 0; var t := 0.0; var f := 0; var S: Dictionary; var s: Sim; var cam: Camera3D; var hero := {}; var crew: Array = []; var tag := {}; var probe: Array = []; var busy := false
const E0 := Vector2(0, 240)
func g(x: float, z: float, h := 0.0) -> Vector3: return Vector3(x, s.terrain.height(x, z) + h, z)
func ease_(x: float) -> float: return smoothstep(0.0, 1.0, x)

func shots() -> Array:
	return [
	# 0  one planet
	{d = 5.5, clock = 0.278, pre = 1.0, cam = func(q): var e := g(360 + q * 14, 30 + q * 3, 7.0); return [e, e + Vector3(90, 0.5, 40), 40]},
	# 1  footsteps on a ridge
	{d = 5.5, clock = 0.305, pre = 2.2, rt = 3, walk = [Vector2(-34, 216), Vector2(-14, 262), 2.6], cam = func(q): var p := hero_at(); return [g(p.x - 2.9 + q * 0.5, p.z - 4.4 - q * 1.2, 1.35 + q * 0.9), p + Vector3(-0.2, 0.55, -0.4), 44]},
	# 2  sifting by hand
	{d = 5.5, clock = 0.325, pre = 1.0, hero = [Vector2(-6, 236), 0.7, Figures.MINE | (2 << 5)], cam = func(q): var p := g(-6, 236); var an: float = 2.5 + q * 0.5; return [p + Vector3(sin(an) * 3.6, 1.0, cos(an) * 3.6), p + Vector3(0, 1.0, 0), 36]},
	# 3  the harvester, low and huge
	{d = 6.3, clock = 0.690, pre = 3.0, rt = 3, setup = func(): dig(Vector2(76, 234), 0.45), cam = func(q): var h := at("h0"); var b := Basis(Vector3.UP, hy("h0")); var e := h + b * Vector3(9.5 - q * 5.0, 0, -17 + q * 3.0); return [g(e.x, e.z, 1.3 + q * 0.4), h + Vector3(0, 3.4, 0), 40]},
	# 4  the hub at golden hour
	{d = 4.5, clock = 0.708, pre = 1.0, rt = 2, base = true, people = 5, cam = func(q): return [g(52 - q * 12, 46 - q * 4, 3.0 + ease_(q) * 13), g(-4, 0, 9), 44]},
	# 5  refinery row
	{d = 5.5, clock = 0.700, pre = 9.0, rt = 3, base = true, cam = func(q): return [g(-46 + q * 5, 0 - q * 7, 2.3), g(-39, -40, 3.4), 40]},
	# 6  one belt, close
	{d = 4.0, clock = 0.690, pre = 9.0, base = true, cam = func(q): return [g(-20.6, -38 + q * 5.0, 1.25), g(-23.4, -31.5 + q * 5.0, 0.55), 36]},
	# 7  smelters and turbines at dusk
	{d = 4.3, clock = 0.742, pre = 8.0, rt = 2, base = true, cam = func(q): return [g(4 + q * 9, 46, 2.6), g(40, 30, 3), 40]},
	# 8  ornithopter over the dunes
	{d = 5.0, clock = 0.640, pre = 1.0, setup = func(): fly(Vector2(170, 330), 1.05), cam = func(q): var p := at("fly"); var b := Basis(Vector3.UP, hy("fly")); return [p + b * Vector3(-11 + q * 17, 1.6 + q * 1.4, -12 - q * 1.5), p + b * Vector3(0, 0, -2), 46]},
	# 9  the fleet from above
	{d = 3.0, clock = 0.660, pre = 4.0, fleet = 8, cam = func(q): return [Vector3(-70 + q * 26, 62 - q * 6, 330 - q * 14), g(0, 236, 0), 48]},
	# 10 the crew runs
	{d = 3.2, clock = 0.700, pre = 1.4, run = 7, cam = func(q): var p: Vector3 = crew[3].pos; return [g(p.x - 7.5, p.z - 5.0 - q * 2.5, 1.1), p + Vector3(0, 1.1, 0), 38]},
	# 11 wormsign
	{d = 4.7, clock = 0.655, pre = 2.3, setup = func(): dig(E0, 1.4, false); worm("approach", Vector2(114, 300), 1.08), cam = func(q): return [g(66 - q * 4, 322, 13.0), g(20, 246, 0.0), 46]},
	# 12 it rises
	{d = 6.0, clock = 0.660, pre = 0.10, setup = func(): worm("emerge", Vector2(0, 236), 0.16); hero = {p = Vector2(9, 196), y = 2.9, a = 1 << 5}, cam = func(q): return [g(14, 186 - q * 3, 1.5 + q * 0.6), g(0, 230, 11 + 5 * ease_(q * 2.0)), 58]},
	# 13 swords
	{d = 3.5, clock = 0.705, pre = 0.9, fight = 6, cam = func(q): var p := g(70, 40); return [g(66.5 - q * 2.2, 47.4 - q * 0.6, 1.5), g(69.4, 41.0, 1.15), 48]},
	# 14 close on the parry
	{d = 2.5, clock = 0.712, pre = 0.6, fight = 3, close = true, cam = func(q): return [g(70.6 - q * 0.3, 44.4, 1.3), g(68.8, 41.3, 1.2), 42]},
	# 15 night raid
	{d = 3.5, clock = 0.925, pre = 1.2, base = true, raid = true, cam = func(q): return [g(76 - q * 2, 15, 7.6), g(101, -5, 1.0), 48]},
	# 16 riding the worm into the sun
	{d = 9.5, clock = 0.722, pre = 5.0, setup = func(): ride(Vector2(-330, 250), -1.45), cam = func(q0): var q: float = lerpf(0.52, -0.04, ease_(q0)); var p := at("worm"); var b := Basis(Vector3.UP, hy("worm")); var e := p + b * Vector3(24 - q * 13, 0, -30 + q * 62); return [Vector3(e.x, maxf(s.terrain.height(e.x, e.z) + 3.0, p.y + 7 + q * 5), e.z), p + b * Vector3(0, 7.5, 4 - q * 8), 50]},
	# 17 through your own eyes
	{d = 3.0, clock = 0.700, pre = 1.2, eyes = true},
	]

func prepare(sim: Sim) -> void:
	s = sim; s.trust = false; n = int(a.trailer); S = shots()[n]; Stage.rich(s); s.clock = S.clock; for i in Data.ERGS.size(): pass
	if S.get("base"): Stage.base(s); Stage.belt(s, "belt2", Vector2i(-24, -40), Vector2i(-24, -38))
	if S.get("fleet"): Stage.harvesters(s, S.fleet)
	if S.has("setup"): S.setup.call()
	if S.get("fight"):
		for i in S.fight: var e := s.spawn("enemy", Vector2(71 + (i % 3) * 3.2 + (i / 3) * 2.0, 39 + (i / 3) * 3.0 - (i % 2) * 1.5), ["raider", "duelist", "champion"][i % 3] if not S.get("close") else "duelist"); e.house = i % 4 if not S.get("close") else 1; e.maxhp = 9e5; e.hp = 9e5
	if S.has("eyes"): for i in 2: var e := s.spawn("enemy", Vector2(65.6 + i * 2.1, 38.6 - i * 0.9), "duelist" if i else "raider"); e.house = i + 1; e.maxhp = 9e5; e.hp = 9e5
	if S.get("raid"): for i in 16: var e := s.spawn("enemy", Vector2(118 + (i % 4) * 4.0, -20 + i * 2.2), ["raider", "gunner", "saboteur"][i % 3]); e.house = i % 4; e.maxhp = 9e5; e.hp = 9e5
	for i in S.get("people", 0) + S.get("run", 0): var p := s.join(i + 2, "crew%d" % i); crew.append(p); p.shield = false
func dig(p: Vector2, yaw: float, digging := true) -> void: var e := s.spawn("harvester", p); e.yaw = yaw; e.driver = 77; e.dig = digging; e.maxhp = 9e5; e.hp = 9e5; tag.h0 = e
func fly(p: Vector2, yaw: float) -> void: var e := s.spawn("thopter", p); e.yaw = yaw; e.driver = 77; e.y = s.terrain.height(p.x, p.y) + 14; tag.fly = e
func worm(state: String, p: Vector2, yaw: float) -> void: var e := s.spawn_worm(p); e.pos = p; e.yaw = yaw; e.state = state; e.dist = -1.0; e.t = 0.0; tag.worm = e
func ride(p: Vector2, yaw: float) -> void: worm("circle", p, yaw)
func ev(k: String) -> Dictionary: return w.ents.view.get(tag[k].id, {}) if tag.has(k) else {}
func at(k: String) -> Vector3: var e := ev(k); return e.head if e.has("head") else (e.node.position if e.has("node") and e.node else g(tag[k].pos.x, tag[k].pos.y))
func hy(k: String) -> float: return ev(k).get("yaw", tag[k].yaw)
func hero_at() -> Vector3: return w.player.pos

func start() -> void:
	cam = w.player.cam; w.player.camera_owned = false; w.player.control = false; w.player.puppet = true; w.hud.visible = false; w.player.pos = Vector3(0, -80, 900); DirAccess.make_dir_recursive_absolute(a.out); t = -float(S.pre)
	if n == 12: w._fx("emerge", g(0, 236), 0)
	if tag.has("worm") and n == 16: var e: Sim.Ent = tag.worm; e.state = "ride"; e.driver = 1; s.players[1].worm = e.id; w.player.worm = e.id
	if S.has("eyes"): w.player.puppet = false; w.player.camera_owned = true; w.player.first_person = true; w.player._in = 1.0; w.player.weapon = 1; cam.attributes = null; return
	cam.attributes = _dof() if n in [1, 2, 6, 14] else null; _aim()
func _dof() -> CameraAttributesPractical: var c := CameraAttributesPractical.new(); c.dof_blur_far_enabled = true; c.dof_blur_far_distance = 12.0; c.dof_blur_far_transition = 30.0; c.dof_blur_amount = 0.06; return c
func _aim() -> void: var c: Array = S.cam.call(clampf(t / S.d, 0.0, 1.0)); cam.fov = c[2] * 0.82; cam.look_at_from_position(c[0], c[1])

func tick(dt: float) -> void:
	if busy: return
	t += dt; var p := w.player
	if S.has("walk"): var k: Array = S.walk; var dir: Vector2 = (k[1] - k[0]).normalized(); var q: Vector2 = k[0] + dir * k[2] * (t + S.pre); p.pos = g(q.x, q.y); p.body_yaw = atan2(-dir.x, -dir.y); p.ground_speed = k[2]; p.anim = 1 << 5
	if S.has("hero"): p.pos = g(S.hero[0].x, S.hero[0].y); p.body_yaw = S.hero[1]; p.anim = S.hero[2]; if fmod(t + 9.0, 0.6) < dt: var h := p.pos + Vector3(-sin(p.body_yaw), 0, -cos(p.body_yaw)) * 1.1; w.fx.burst("spice", h); w.fx.burst("step", h); w.tv.stamp(h, p.body_yaw, 0.4, 0.3, 0.07, 0.03)
	if hero.has("p"): p.pos = g(hero.p.x, hero.p.y); p.body_yaw = hero.y; p.anim = hero.a
	if S.has("fight"): _fight(dt); w.hurt = 0.0
	if S.get("raid") and t > -0.2 and fmod(t + 5.0, 0.55) < dt: var k := fmod(t * 7.3 + 40.0, 6.0); w._fx("explode", g(96 + k * 3.2, 2 - fmod(k * 5.1, 9.0) * 1.6), 0); w.player.trauma = 0.0
	if S.get("raid"): p.pos = g(82, 8); p.body_yaw = -1.7; p.anim = Figures.AIM | (1 << 5)
	if n == 3: var e: Sim.Ent = tag.h0; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 2.2 * dt
	if n == 8: var e: Sim.Ent = tag.fly; e.yaw += sin(t * 0.9) * 0.10 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 30.0 * dt; var gh := s.terrain.height(e.pos.x - sin(e.yaw) * 14.0, e.pos.y - cos(e.yaw) * 14.0) + 11.0; e.y = lerpf(e.y, gh, dt * 1.1)
	if n == 11: s.ents[tag.worm.id].state = "approach"; tag.worm.t = 0.0; tag.worm.target = E0; w.player.trauma = 0.0
	if n == 16: p.yaw = -1.45 + sin(t * 0.35) * 0.25; s.players[1].yaw = p.yaw; tag.worm.t = 0.0; p.pos = w.ents.seat(ev("worm")) if ev("worm").has("head") else p.pos
	for i in crew.size():
		var c: Sim.P = crew[i]
		c.stamp = s.time   # without one nobody is drawn
		if S.get("run"): var q: Vector2 = Vector2(-20 + (i % 3) * 2.6 - i * 0.9, 180 + i * 1.7) + Vector2(0.35, 0.94) * 7.2 * (t + S.pre); c.pos = g(q.x, q.y); c.yaw = atan2(-0.35, -0.94); c.anim = 1 << 5
		else: var k := i * 1.3; var q: Vector2 = Vector2(14 + i * 5.0, 22 + (i * 7) % 12) + Vector2.from_angle(k) * 1.6 * (t + S.pre); c.pos = g(q.x, q.y); c.yaw = atan2(-cos(k), -sin(k)); c.anim = 0
	if S.has("eyes"): _own_eyes()
	else: _aim()
	var total := int(S.d * 24.0)
	if a.has("probe"): var due := false; for k: int in [3, total / 2, total - 3]: due = due or (t * 24.0 > k - 14.0 and t * 24.0 < k + 2.0); get_viewport().disable_3d = not due   # skip drawing between samples
	if not a.has("probe"): get_viewport().scaling_3d_scale = 0.12 if t < -0.5 else 1.0   # run-up is never seen
	if t < 0.0: return
	if a.has("probe"): if not f in [3, total / 2, total - 3]: f += 1; _end(total); return
	if a.has("from") and f < int(a.from) or f > int(a.get("to", "99999")): f += 1; _end(total); return
	busy = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [a.out, f], 0.96); f += 1; busy = false; _end(total)
func _end(total: int) -> void: if f >= mini(total, int(a.get("to", "99999")) + 1): print("FILMED shot ", n, " frames ", f); get_tree().quit()
func _own_eyes() -> void:
	var p := w.player; p.pos = g(66.6, 41.6); p.yaw = 0.05 + sin(t * 1.3) * 0.05; p.body_yaw = p.yaw; p.pitch = -0.04; p.weapon = 1; p.dead = false; w.hurt = 0.0; s.players[1].pos = p.pos; s.players[1].hp = 100.0
	var k := t; p.pose = (Figures.BLOCK if k < 0.75 else (Figures.LIGHT if k < 1.2 else (0 if k < 1.6 else (Figures.HEAVY if k < 2.3 else 0)))) | (1 << 5)
func _fight(dt: float) -> void:
	var p := w.player; p.pos = g(68, 42.0) if S.get("close") else g(67.6, 42.4); p.weapon = 1; p.body_yaw = -0.9; p.yaw = p.body_yaw; var k := fmod(t + 5.0, 1.55); var pose := Figures.BLOCK if k < 0.62 else (Figures.LIGHT if k < 0.95 else (Figures.HEAVY if k < 1.45 else 0)); p.anim = pose | (1 << 5)
	s.players[1].pos = p.pos; s.players[1].hp = 100.0; s.players[1].block = k < 0.62; s.players[1].yaw = p.yaw
	if k < dt: w._fx("parry", p.pos + Vector3(0.9, 0.2, -0.7), 0); w.player.trauma = 0.0
	if k > 1.10 and k < 1.10 + dt: var h := p.pos + Vector3(1.5, 1.2, -1.2); w.fx.sparks(h, 16); w.fx.flash(h, Color(0.4, 0.65, 1.0), 3.0, 7.0, 0.2)
