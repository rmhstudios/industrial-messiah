extends Node
## The trailer, as code. `-- --trailer NAME --out DIR` renders one shot to DIR/0000.jpg and on. `--probe x` writes only three
## frames, `--probe 10,50` those two. Each shot: duration, time of day, seconds to run before filming, set-up, camera. `slow` is slow motion, `hand` how
## much the camera shakes, `storm` how much sand is in the air, `rt` the level of ray tracing (3 unless given). Names that
## begin with art_ are stills for tools/trailer/art.py. Cut by tools/trailer/cut.py.

var w: World; var a := {}; var n := ""; var t := 0.0; var f := 0; var fps := 30.0; var S: Dictionary; var s: Sim; var cam: Camera3D; var hero := {}; var crew: Array = []; var tag := {}; var busy := false; var done := {}
const E0 := Vector2(0, 240)
const SUN := Vector2(-0.894, 0.447)   ## where it goes down
const RING := Vector2(67.6, 42.4)   ## where people fight, open ground before the base
const SIDE := Vector2(0.447, 0.894)
func g(x: float, z: float, h := 0.0) -> Vector3: return Vector3(x, s.terrain.height(x, z) + h, z)
func g2(p: Vector2, h := 0.0) -> Vector3: return g(p.x, p.y, h)
## A spot seen from the first erg: metres towards the evening sun, metres to the left of that, metres up.
func o(on: float, side: float, h := 0.0) -> Vector3: return g2(E0 + SUN * on + SIDE * side, h)
## The same as o(), seen from the fight.
func a3(on: float, side: float, h: float) -> Vector3: return g2(RING + SUN * on + SIDE * side, h)
func o2(on: float, side: float) -> Vector2: return E0 + SUN * on + SIDE * side
func ease_(x: float) -> float: return smoothstep(0.0, 1.0, x)
func yaw_to(d: Vector2) -> float: return atan2(-d.x, -d.y)
func still(p: Vector2, yaw: float, pose := 0) -> void: hero = {p = p, y = yaw, a = pose}
func rise(on: float, side: float, yaw: float, k := "worm") -> void: worm("emerge", o2(on, side), yaw, k)

func shots() -> Dictionary:
	var face := yaw_to(SUN); var back := yaw_to(-SUN)
	return {
	# one: a dead world
	"dead": {d = 6.0, clock = 0.722, pre = 1.0, hand = 0.2, walk = [o2(16, -16), o2(16, 6), 1.5], cam = func(q): return [o(-14 + q * 4.0, 2.0 - q * 2.0, 1.4 + q * 0.8), o(40, -4.0, 5.5), 34]},
	"ripple": {d = 5.0, clock = 0.716, pre = 3.4, hand = 0.7, setup = func(): worm("approach", o2(74, -27), yaw_to(-SUN + SIDE * 0.22)), go = 8.6, swell = 1.15, cam = func(q): return [o(-6, 4, 1.0 + q * 0.3), o(40 - q * 16, -10 + q * 6, 1.0), 38]},
	"steps": {d = 5.5, gust = 0.35, clock = 0.708, pre = 2.2, hand = 0.6, dof = 9.0, walk = [o2(-14, 1), o2(14, -1), 2.2], cam = func(q): var p := hero_at(); return [p + side3(2.0 - q * 0.8, 2.6 + q * 0.5, 1.15), p + side3(0, 0, 1.25), 38]},
	# two: what we built
	"dug": {d = 3.6, clock = 0.700, pre = 3.0, hand = 1.0, setup = func(): dig(o2(4, 0), yaw_to(-SUN + SIDE * 0.35)), cam = func(q): var h := at("h0"); return [h * Vector3(1, 0, 1) + Vector3(0, g(h.x, h.z).y + 1.0, 0) + side3(-17.0 + q * 3.0, 6.0 - q * 2.0, 0.2), h + Vector3(0, 4.0, 0), 44]},
	"burned": {d = 3.0, clock = 0.712, pre = 9.0, base = true, hand = 0.5, cam = func(q): return [g(-46 + q * 4, 0 - q * 6, 2.0), g(-39, -40, 4.6), 40]},
	"belts": {d = 2.2, clock = 0.690, pre = 9.0, base = true, hand = 0.4, cam = func(q): return [g(-20.6, -38 + q * 4.0, 1.15), g(-23.4, -31.5 + q * 4.0, 0.55), 36]},
	"built": {d = 4.2, clock = 0.716, pre = 6.0, base = true, people = 6, hand = 0.3, cam = func(q): return [g(56 - q * 10, 40 - q * 6, 2.4 + ease_(q) * 17), g(-10, 4, 8), 46]},
	"drum": {d = 3.0, clock = 0.728, pre = 2.0, hand = 0.8, dof = 7.0, setup = func(): var b := Stage.put(s, "thumper", Vector2i((o2(0, 0) / Data.TILE).floor())); tag.drum = b, cam = func(q): return [o(-3.4 + q * 0.6, 1.3, 0.7), o(1.0, 0, 1.0), 36]},
	# three: it comes
	"sky": {d = 4.6, clock = 0.704, pre = 3.0, base = true, hand = 1.1, people = 6, away = 27.0, storm = func(q): return 0.10 + 0.55 * q * q, setup = func(): for i in 5: fly(Vector2(-150 - [0, 34, 22, 66, 90][i], -30 + [6, 34, -26, 52, -4][i]), -1.45 + [0.0, 0.05, -0.05, 0.08, 0.02][i], "f%d" % i, 19.0 + [0, 7, 3, 10, 5][i]), cam = func(q): return [g(46 - q * 2.0, 26 - q * 1.5, 1.7), g(-20, 2, 15 + 5.0 * q), 54]},
	"hunt": {d = 3.6, clock = 0.690, pre = 3.0, fleet = 6, hand = 0.5, setup = func(): for i in 3: worm("approach", E0 + Vector2(96 + i * 14, 26 - i * 34), yaw_to(Vector2(-1, -0.1 + i * 0.22)), "w%d" % i), go = 14.0, swell = 1.4, cam = func(q): return [Vector3(62 - q * 10, 44 - q * 4, 326 - q * 10), g(18, 236, 0), 50]},
	"taken": {d = 5.6, thin = 0.5, clock = 0.712, pre = 0.4, slow = 0.62, hand = 1.6, eaten = true, setup = func(): dig(o2(0, 0), yaw_to(SIDE), false); rise(0, 0, yaw_to(SIDE * 0.53 - SUN * 0.85)), cam = func(q): return [o(-24 + q * 2.0, 15 - q * 2, 2.2), o(0, 0, 5.0 + 12.5 * ease_(minf(1.0, q * 2.6)) + 5.0 * q), 66]},
	"night": {d = 3.2, clock = 0.925, pre = 1.2, base = true, raid = true, hand = 1.8, cam = func(q): return [g(80 - q * 1.5, 15 - q * 2.5, 5.4 - q * 0.6), g(104, -7, 1.6), 46]},
	"run": {d = 4.6, thin = 0.55, clock = 0.708, pre = 0.9, slow = 0.72, run = 7, hand = 1.7, dof = 26.0, setup = func(): rise(34, -4, back), cam = func(q): var p: Vector3 = crew[3].pos; return [g2(Vector2(p.x, p.z) - SUN * (7.4 - q * 1.2) + SIDE * 2.2, 0.8), p + side3(16.0, -1.0, 5.0 + 2.0 * q), 58]},
	"swords": {d = 2.6, gust = 0.30, clock = 0.722, pre = 1.3, fight = 6, hand = 1.5, cam = func(q): return [a3(-2.9 + q * 0.5, -1.5 + q * 0.5, 0.75), a3(2.0, 0.2, 1.3), 54]},
	"parry": {d = 2.1, clock = 0.724, pre = 2.35, slow = 0.7, fight = 2, close = true, hand = 1.0, dof = 7.0, cam = func(q): return [a3(-0.5 + q * 0.4, 3.0 - q * 0.4, 1.0), a3(1.0, 0.0, 1.3), 40]},
	"wings": {d = 2.8, clock = 0.700, pre = 1.0, hand = 1.6, storm = func(_q): return 0.22, setup = func(): fly(Vector2(170, 330), 1.05), cam = func(q): var p := at("fly"); var b := Basis(Vector3.UP, hy("fly")); return [p + b * Vector3(-10 + q * 16, 0.6 + q * 1.4, -13 - q * 1.5), p + b * Vector3(0, 0, -2), 46]},
	"eyes": {d = 2.2, clock = 0.706, pre = 1.3, eyes = true},
	"falls": {d = 4.0, clock = 0.742, pre = 4.0, base = true, hand = 1.7, blasts = true, slow = 0.8, storm = func(_q): return 0.12, cam = func(q): return [g(-51 + q * 3, -9 - q * 4, 1.9), g(-36, -39, 7.0), 54]},
	# four: the one who stays
	"stand": {d = 7.0, thin = 0.55, clock = 0.722, pre = 3.2, wait = 0.5, maw = [0.72, 2.2], gust = 0.45, slow = 0.60, hand = 0.8, setup = func(): rise(29, -2, back); still(o2(0, 0), face), cam = func(q): return [o(-7.4 + q * 1.4, 1.9 - q * 0.6, 0.6), o(20, -1.6, 6.5 + 2.6 * ease_(minf(1.0, q * 2.2))), 66]},
	"ride": {d = 8.0, clock = 0.722, pre = 5.0, hand = 1.2, ride = true, maw = [0.62, 0.0], storm = func(_q): return 0.10, setup = func(): worm("circle", Vector2(-330, 250), -1.45), cam = func(q0): var q := ease_(q0); var p := at("worm"); var b := Basis(Vector3.UP, hy("worm")); var e := p + b * Vector3(7.0 + q * 8.0, 0, -36.0 + q * 50.0); return [Vector3(e.x, maxf(s.terrain.height(e.x, e.z) + 1.6, p.y - 2.0 + q * 11.0), e.z), p + b * Vector3(0, 2.0 + q * 7.4, q * 17.0), 54]},
	"behind": {d = 4.0, clock = 0.733, pre = 3.2, gust = 0.35, slow = 0.62, wait = 1.0, hand = 0.6, setup = func(): rise(27, 2.5, back); still(o2(0, 0), back), cam = func(q): return [o(-3.6 - q * 0.5, 0.7, 1.25), o(1.0, 0.5, 1.75 + 0.75 * ease_(q)), 58]},
	# stills
	"art_hero": {d = 6.0, clock = 0.722, pre = 3.2, wait = -0.2, gust = 0.50, slow = 0.60, setup = func(): rise(26, 0, back); still(o2(0, 0), face), cam = func(_q): return [o(-7.0, 0.4, 0.7), o(20, 0, 11.0), 66]},
	"art_wide": {d = 6.0, clock = 0.722, pre = 3.2, wait = -0.2, gust = 0.50, slow = 0.60, setup = func(): rise(30, 0, back); still(o2(0, 0), face), cam = func(_q): return [o(-8.0, 0.5, 0.8), o(20, 0, 9.0), 56]},
	"art_tall": {d = 6.0, clock = 0.722, pre = 3.2, wait = -0.2, gust = 0.50, slow = 0.60, setup = func(): rise(24, 0, back); still(o2(0, 0), face), cam = func(_q): return [o(-7.0, 0.3, 0.7), o(20, 0, 12.0), 84]},
	}
## Metres ahead, to the left and up, seen along the evening sun, as a step from anywhere.
func side3(on: float, side: float, up: float) -> Vector3: return Vector3(SUN.x * on + SIDE.x * side, up, SUN.y * on + SIDE.y * side)

func prepare(sim: Sim) -> void:
	s = sim; s.trust = false; n = str(a.trailer); S = shots()[n]; fps = float(a.get("fps", 30)); Stage.rich(s); s.clock = S.clock
	if S.get("base"): Stage.base(s); Stage.belt(s, "belt2", Vector2i(-24, -40), Vector2i(-24, -38))
	if S.get("fleet"): Stage.harvesters(s, S.fleet)
	if S.has("setup"): S.setup.call()
	if S.get("fight"):
		for i in S.fight: _foe(RING + SUN * (3.0 + (i / 2) * 2.2) + SIDE * ([-1.0, 1.3, -2.8, 2.9, -0.4, 4.4][i]), ["raider", "duelist", "champion"][i % 3] if not S.get("close") else "duelist", i % 4 if not S.get("close") else 1)
	if S.has("eyes"): for i in 2: _foe(RING + SUN * (3.2 + i * 0.9) + SIDE * (-0.9 + i * 2.0), "duelist" if i else "raider", i + 1)
	if S.get("raid"): for i in 16: _foe(Vector2(118 + (i % 4) * 4.0, -20 + i * 2.2), ["raider", "gunner", "saboteur"][i % 3], i % 4)
	for i in S.get("people", 0) + S.get("run", 0): var p := s.join(i + 2, "crew%d" % i); crew.append(p); p.shield = false
func _foe(at_: Vector2, kind: String, house: int) -> void: var e := s.spawn("enemy", at_, kind); e.house = house; e.maxhp = 9e5; e.hp = 9e5
func dig(p: Vector2, yaw: float, digging := true) -> void: var e := s.spawn("harvester", p); e.yaw = yaw; e.driver = 77; e.dig = digging; e.maxhp = 9e5; e.hp = 9e5; tag.h0 = e
func fly(p: Vector2, yaw: float, k := "fly", up := 14.0) -> void: var e := s.spawn("thopter", p); e.yaw = yaw; e.driver = 77; e.y = s.terrain.height(p.x, p.y) + up; tag[k] = e
func worm(state: String, p: Vector2, yaw: float, k := "worm") -> void: var e := s.spawn_worm(p); e.pos = p; e.yaw = yaw; e.state = state; e.dist = -1.0; e.t = 0.0; tag[k] = e
func ev(k: String) -> Dictionary: return w.ents.view.get(tag[k].id, {}) if tag.has(k) else {}
func at(k: String) -> Vector3: var e := ev(k); return e.head if e.has("head") else (e.node.position if e.has("node") and e.node else g(tag[k].pos.x, tag[k].pos.y))
func hy(k: String) -> float: return ev(k).get("yaw", tag[k].yaw)
func hero_at() -> Vector3: return w.player.pos

func start() -> void:
	process_priority = 50   # after the world has moved everything, before the rays see it
	cam = w.player.cam; w.player.camera_owned = false; w.player.control = false; w.player.puppet = true; w.hud.visible = a.has("hud"); w.player.pos = Vector3(0, -80, 900); DirAccess.make_dir_recursive_absolute(a.out); t = -float(S.pre)
	if S.get("ride"): var e: Sim.Ent = tag.worm; e.state = "ride"; e.driver = 1; s.players[1].worm = e.id; w.player.worm = e.id
	if S.has("eyes"): w.player.puppet = false; w.player.camera_owned = true; w.player.first_person = true; w.player._in = 1.0; w.player.weapon = 1; cam.attributes = null; return
	cam.attributes = _dof(S.dof) if S.has("dof") else null; _aim()
func _dof(far: float) -> CameraAttributesPractical: var c := CameraAttributesPractical.new(); c.dof_blur_far_enabled = true; c.dof_blur_far_distance = far; c.dof_blur_far_transition = far * 2.5; c.dof_blur_amount = 0.05; return c
func _aim() -> void:
	var c: Array = S.cam.call(clampf(t / S.d, 0.0, 1.0)); cam.fov = c[2] * 0.82; cam.look_at_from_position(c[0], c[1])
	var h: float = S.get("hand", 0.0) * 0.0045; var u := t + 40.0; var kick := _kick()   # a hand never moves on one beat alone
	cam.rotate_object_local(Vector3.RIGHT, h * (sin(u * 1.7) + 0.6 * sin(u * 3.9 + 1.0) + 0.25 * sin(u * 9.1)) + kick * sin(u * 47.0)); cam.rotate_object_local(Vector3.UP, h * (sin(u * 1.3 + 2.0) + 0.6 * sin(u * 3.1) + 0.25 * sin(u * 8.3 + 4.0)) + kick * sin(u * 39.0 + 1.0)); cam.rotate_object_local(Vector3.BACK, h * 0.8 * sin(u * 1.1 + 5.0) + kick * 0.6 * sin(u * 31.0))
## The ground shakes while something that big breaks through it.
func _kick() -> float: return 0.011 * smoothstep(0.0, 0.25, wt()) * exp(-maxf(0.0, wt() - 0.5) * 1.1) * clampf(60.0 / maxf(20.0, cam.position.distance_to(at("worm"))), 0.4, 1.6) if tag.has("worm") and tag.worm.state == "emerge" else 0.0
func wt() -> float: return ev("worm").get("t", 0.0)
func once(k: String) -> bool: var r := not done.has(k); done[k] = true; return r

func tick(dt: float) -> void:
	if busy: return
	var real := dt / Engine.time_scale; Engine.time_scale = S.get("slow", 1.0); t += real; var p := w.player; w.hurt = 0.0
	if S.has("storm"): var q: float = S.storm.call(clampf(t / S.d, 0.0, 1.0)); s.storm = q; w.st.storm = q; w.sky.storm = q
	w.figs.gust = S.get("gust", 0.0)
	if S.has("walk"): var k: Array = S.walk; var dir: Vector2 = (k[1] - k[0]).normalized(); var q: Vector2 = k[0] + dir * k[2] * (t + S.pre); p.pos = g(q.x, q.y); p.body_yaw = yaw_to(dir); p.ground_speed = k[2]; p.anim = 1 << 5
	if hero.has("p"): p.pos = g(hero.p.x, hero.p.y, -0.09); p.body_yaw = hero.y; p.anim = hero.a
	if S.has("thin") and once("thin"):   # sand that falls off the worm, not a cloud that hides it
		for e: GPUParticles3D in w.fx._pool.worm: e.amount_ratio = S.thin; var m: ParticleProcessMaterial = e.process_material; m.gravity = Vector3(1.6, -9.0, 0.8)
		var wp: ParticleProcessMaterial = w.fx._pool.worm[0].process_material; wp.scale_min *= 0.55; wp.scale_max *= 0.55
	if S.has("thin") and ev("worm").has("dust"): ev("worm").dust.amount_ratio = 0.35
	if tag.has("worm") and tag.worm.state == "emerge" and t >= S.get("wait", -99.0) and once("burst"): w._fx("emerge", at("worm") * Vector3(1, 0, 1) + Vector3(0, g2(tag.worm.pos).y, 0), 0)
	if t < S.get("wait", -99.0): tag.worm.t = 0.0; if ev("worm").has("t"): ev("worm").t = 0.0
	if S.get("ride") and fmod(t + 9.0, 0.13) < dt and ev("worm").has("head"): var h := at("worm"); var b := Basis(Vector3.UP, hy("worm")); var k := 1.0 if fmod(t * 7.7 + 70.0, 2.0) < 1.0 else -1.0; var u := h + b * Vector3(k * 5.0, 0, -1.0); w.fx.burst("blast", g(u.x, u.z, 0.4))   # it ploughs
	if S.has("fight"): _fight(dt)
	if S.get("raid") and t > -0.2 and fmod(t + 5.0, 0.42) < dt: var k := fmod(t * 7.3 + 40.0, 6.0); w._fx("explode", g(96 + k * 3.2, 2 - fmod(k * 5.1, 9.0) * 1.6), 0)
	if S.get("raid"): p.pos = g(82, 8); p.body_yaw = -1.7; p.anim = Figures.AIM | (1 << 5)
	if S.get("blasts") and t > -1.5 and fmod(t + 5.0, 0.17) < real:   # small ones all over, now and then a big one
		var k := fmod(t * 5.7 + 60.0, 9.0); var u := g(-46.0 + fmod(k * 11.3, 20.0), -21.0 - fmod(k * 7.7, 24.0), 1.5 + fmod(k * 3.1, 7.0)); var big: bool = fmod(t + 5.0, 1.19) < 0.17
		for y in 4 if big else 1: w._fx("explode", u + Vector3(fmod(y * 1.7, 3.0) - 1.0, y * 2.6, fmod(y * 2.3, 3.0) - 1.0), 0)
	if S.has("go"): for k: String in tag: var e: Sim.Ent = tag[k]; if e.kind == "worm": e.state = "approach"; e.t = 0.0; e.target = e.pos + Vector2(-sin(e.yaw), -cos(e.yaw)) * 200.0; if not e.has_meta("from"): e.set_meta("from", e.pos)
	if S.has("go"): for k: String in tag: var e: Sim.Ent = tag[k]; if e.kind == "worm": e.pos = e.get_meta("from") + Vector2(-sin(e.yaw), -cos(e.yaw)) * S.go * (t + S.pre)   # straight on. The simulation would steer round rock
	if tag.has("drum"): tag.drum.timer = Data.DRUM_TIME
	if n == "dug": var e: Sim.Ent = tag.h0; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 2.2 * dt
	if S.has("away"): for k: String in tag: if tag[k] is Sim.Ent and tag[k].kind == "thopter": var e: Sim.Ent = tag[k]; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * S.away * dt; e.y += sin(t * 2.0 + e.id) * 0.6 * dt
	if n == "wings": var e: Sim.Ent = tag.fly; e.yaw += sin(t * 0.9) * 0.10 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 30.0 * dt; var gh := s.terrain.height(e.pos.x - sin(e.yaw) * 14.0, e.pos.y - cos(e.yaw) * 14.0) + 11.0; e.y = lerpf(e.y, gh, dt * 1.1)
	if S.get("ride"): p.yaw = -1.45 + sin(t * 0.35) * 0.25; s.players[1].yaw = p.yaw; tag.worm.t = 0.0; p.pos = w.ents.seat(ev("worm")) if ev("worm").has("head") else p.pos
	w.player.trauma = 0.0
	for i in crew.size():
		var c: Sim.P = crew[i]
		c.stamp = s.time   # without one nobody is drawn
		if S.get("run"): var q: Vector2 = o2(9.0 + [0.0, 2.6, 1.2, -2.2, 3.8, 0.6, -0.8][i % 7], [-4.6, -2.9, -1.2, 0.2, 1.7, 3.2, 4.9][i % 7]) - SUN * (6.6 + (i % 3) * 0.35) * ((t + S.pre) * S.get("slow", 1.0)); c.pos = g(q.x, q.y); c.yaw = yaw_to(-SUN); c.anim = 1 << 5 if i % 2 else 0
		else: var k := i * 1.3; var q: Vector2 = Vector2(14 + i * 5.0, 22 + (i * 7) % 12) + Vector2.from_angle(k) * 1.6 * (t + S.pre); c.pos = g(q.x, q.y); c.yaw = atan2(-cos(k), -sin(k)); c.anim = 0
	if S.has("eyes"): _own_eyes()
func _process(_d: float) -> void:
	if busy: return
	for k in tag: var e := ev(k); if e.has("jaw") and e.state == "emerge": e.node.rotate_object_local(Vector3.FORWARD, PI * 0.25)   # one jaw on top. Two look like ears
	if S.has("swell") and not w.ents._waves.is_empty(): w.tv.mat.set_shader_parameter("wave", w.ents._waves.map(func(q): return Vector4(q.x, q.y, q.z, q.w * S.swell)))
	if S.has("go"): w.ents.worm_mm.visible = false; for k in tag: var e := ev(k); if e.has("node"): e.node.visible = false; e.node.position.y -= 90.0   # only what it does to the sand is seen
	if S.has("maw") and ev("worm").has("head") and wt() * float(S.has("wait")) >= S.maw[1]:   # mouth open
		for i in 4: var ang := (i + 0.5) * PI * 0.5; ev("worm").node.get_node("jaw%d" % i).basis = Basis(Vector3.FORWARD.cross(Vector3(cos(ang), sin(ang), 0.0)), lerpf(1.05, S.maw[0], smoothstep(S.maw[1], S.maw[1] + 1.2, wt())) + 0.09 * sin(t * 1.9 + i * 1.9))
		if tag.worm.state != "emerge": ev("worm").node.rotate_object_local(Vector3.FORWARD, PI * 0.25)
	if S.get("eaten"): _eaten()
	if not S.has("eyes"): _aim()
	var total := int(S.d * fps); var probe := a.has("probe"); var marks := []; if probe: marks = Array(str(a.probe).split(",")).map(func(x): return int(x)) if str(a.probe) != "x" else [3, total / 2, total - 3]
	if probe: var due := false; for k: int in marks: due = due or (t * fps > k - 16.0 and t * fps < k + 2.0); get_viewport().disable_3d = not due   # skip drawing between samples
	if not probe: get_viewport().disable_3d = t * fps < -20.0   # the run-up is never seen
	if t < 0.0: return
	if probe and not f in marks or a.has("from") and f < int(a.from) or f > int(a.get("to", "99999")): f += 1; _end(total); return
	busy = true; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image()
	if a.has("png"): im.save_png("%s/%04d.png" % [a.out, f])
	else: im.save_jpg("%s/%04d.jpg" % [a.out, f], 0.95)
	f += 1; busy = false; _end(total)
func _end(total: int) -> void: if f >= mini(total, int(a.get("to", "99999")) + 1): print("FILMED shot ", n, " frames ", f); get_tree().quit()
## The harvester goes up in the jaws, breaks and falls back.
func _eaten() -> void:
	var e := ev("h0"); if not e.has("node") or e.node == null: return
	var x := wt(); var lift := smoothstep(0.32, 1.35, x); var b := Basis(Vector3.UP, hy("h0")); var head := at("worm"); var from := g2(tag.h0.pos)
	var pos := from.lerp(head + Vector3(0, 3.5, 0), lift); if x > 2.3: pos.y -= 9.0 * pow(x - 2.3, 2.0); pos += side3(-1.0, 2.4, 0) * (x - 2.3) * 3.0
	pos.y = maxf(pos.y, from.y + 0.4); e.node.transform = Transform3D(b.rotated(Vector3(SIDE.y, 0, -SIDE.x), -0.75 * lift - maxf(0.0, x - 2.3) * 0.9).rotated(Vector3(SIDE.x, 0, SIDE.y), 0.35 * lift), pos)
	for k: float in [0.55, 1.15, 1.75, 2.35]: if x > k and once("boom%.2f" % k): w._fx("explode", pos + Vector3(sin(k * 9.0) * 3.0, 2.0, cos(k * 7.0) * 3.0), 0); w.fx.sparks(pos + Vector3(0, 3, 0), 40)
func _own_eyes() -> void:
	var p := w.player; p.pos = g2(RING); p.yaw = yaw_to(SUN) + sin(t * 1.3) * 0.05; p.body_yaw = p.yaw; p.pitch = -0.04; p.weapon = 1; p.dead = false; s.players[1].pos = p.pos; s.players[1].hp = 100.0
	var k := t; p.pose = (Figures.BLOCK if k < 0.55 else (Figures.LIGHT if k < 0.95 else (0 if k < 1.15 else (Figures.HEAVY if k < 1.85 else 0)))) | (1 << 5)
func _fight(dt: float) -> void:
	var p := w.player; p.pos = g2(RING); p.weapon = 1; p.body_yaw = yaw_to(SUN); p.yaw = p.body_yaw; var k := fmod(t + 5.0, 1.55); var pose := Figures.BLOCK if k < 0.62 else (Figures.LIGHT if k < 0.95 else (Figures.HEAVY if k < 1.45 else 0)); p.anim = pose | (1 << 5)
	s.players[1].pos = p.pos; s.players[1].hp = 100.0; s.players[1].block = k < 0.62; s.players[1].yaw = p.yaw
	if k < dt: w._fx("parry", p.pos + side3(1.1, 0.1, 0.2), 0)
	if k > 1.10 and k < 1.10 + dt: var h := p.pos + side3(1.7, 0.1, 1.2); w.fx.sparks(h, 16); w.fx.flash(h, Color(0.4, 0.65, 1.0), 3.0, 7.0, 0.2)
