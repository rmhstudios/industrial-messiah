extends CrewScene
## The guest pins bells on the host from behind. Nobody is told, both hear them with every step the host takes, and once the host has knelt for two
## seconds both read whose doing it was.

const LINE := "Guest had hanged bells upon Host."; const BACK := Vector2(-6, 0)
## Counts the steps somebody is heard to take, as the bells are told of them.
class Ear extends Feature:
	var fig := -1; var n := 0
	func foot(f: int, _at: Vector3) -> void: if f == fig: n += 1
var toasts := []; var ear := Ear.new()

func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _listen(b, fig: int) -> void: ear.w = b.w; ear.fig = fig; b.w.add_child(ear); b.w.features.ear = ear

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var me: int = b.w.my_id; var p: Player = b.w.player; var f: Feature = b.w.feature("bells"); Net.message.connect(_hear); s.rules.pranks = true; p.weapon = 0; p.pos = b.w.terrain.at(BACK); p.yaw = PI * 0.5; p.body_yaw = p.yaw; p.vel = Vector3.ZERO; await b.wait(0.5)
	_listen(b, b.w.me().fig); s.parts.bells.have[g] = Data.BELLS.most; s.parts.bells._tell(s.players[g]); toasts.clear(); b.mark("take")
	await b.until(func(): return s.parts.bells.worn.has(me), 20, "bells on your back"); var t0: float = b.t; await b.until(func(): return b.t - t0 > 2.0, 3, "two seconds"); b.ok(toasts.is_empty(), "not a word: %s" % [toasts]); b.ok(me in f.worn and not f._own and s.parts.bells.have[g] == Data.BELLS.most - 1, "but every machine knows")
	await b.wait_mark("listening"); ear.n = 0; var from := p.p2(); b.key(KEY_W, true); await b.until(func(): return p.p2().distance_to(from) > 5.0, 5, "5 m"); b.key(KEY_W, false); await b.until(func(): return p.vel.length() < 0.1, 2, "to stand"); b.ok(ear.n >= 3 and absf(f._side) == 1.0 and f._side_t > f._now, "you hear %d steps, as if from beside you" % ear.n); b.ok(toasts.is_empty(), "still not a word"); b.mark("walked")
	await b.wait_mark("heard"); b.key(KEY_C, true); t0 = b.t; await b.until(func(): return not s.parts.bells.worn.has(me), 5, "them to come off"); b.ok(b.t - t0 > Data.BELLS.kneel - 0.2, "after %.1f s on your knees" % (b.t - t0)); b.key(KEY_C, false); await b.until(func(): return LINE in toasts, 2, "the line"); await b.until(func(): return not me in f.worn, 2, "your machine to know"); await b.wait_mark("read"); b.ok(toasts == [LINE], "whose doing it was, once: %s" % [toasts])

func guest(b) -> void:
	var h: int = b.friend(); var p: Player = b.w.player; var f: Feature = b.w.feature("bells"); var a: Dictionary = b.w.ents.people[h]; Net.message.connect(_hear); p.weapon = 0
	await b.wait_mark("take"); await b.until(func(): return f.n == Data.BELLS.most, 3, "the bells"); var face := func() -> void: var d: Vector3 = a.at - p.pos; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.15
	await b.until(func(): return a.at.distance_to(b.w.terrain.at(BACK)) < 0.3 and absf(angle_difference(a.yaw, PI * 0.5)) < 0.3, 5, "the host in place"); await b.walk_to(BACK + Vector2(4, 0), 0.8); toasts.clear(); face.call(); b.key(KEY_CTRL, true); b.key(KEY_W, true)
	await b.until(func(): face.call(); b.key(KEY_W, a.at.distance_to(p.pos) > 1.2); return p.target.get("use", "") == "pin", 8, "the prompt, on broken steps"); b.key(KEY_W, false); b.ok(p.target.peer == h and p.target.text == "Pin the bells", p.target.text)
	await b.press(KEY_E); b.ok(f.n == Data.BELLS.most - 1 and h in f.worn, "on at once"); b.key(KEY_CTRL, false); var t0: float = b.t; await b.until(func(): return b.t - t0 > 2.0, 3, "two seconds"); b.ok(toasts.is_empty(), "not a word: %s" % [toasts]); b.ok(h in f.worn and f._mm.multimesh.visible_instance_count == 1 and f.n == Data.BELLS.most - 1, "the host agrees, and you see them")
	_listen(b, a.fig); b.mark("listening"); await b.wait_mark("walked"); await b.until(func(): return a.at.distance_to(b.w.terrain.at(BACK)) > 4.5, 3, "to see the host there"); b.ok(ear.n >= 3 and f._sway.has(h), "you hear %d steps" % ear.n); b.ok(toasts.is_empty(), "still not a word"); b.mark("heard")
	await b.until(func(): return LINE in toasts, 10, "the line"); await b.until(func(): return not h in f.worn, 2, "them to be off"); b.ok(toasts == [LINE], "once: %s" % [toasts]); b.mark("read")
