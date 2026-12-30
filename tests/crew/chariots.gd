extends CrewScene
## The host lays a golden track and buys a chariot. The guest sits down on its cart, the host takes the reins, and both see the guest on
## the bench the whole way. Then the guest stands on the track: thrown, and told by whose chariot at once. Who opted out is only pushed aside.

const X := 17                ## tiles to either side
var toasts := []; var _far := 0.0
func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _said(what: String) -> int: return toasts.filter(func(q): return what in q).size()
## A row of tiles with room for the track, and for the stop beside its middle.
func _row(s: Sim) -> int:
	for y in range(12, 60): if range(-X, X + 1).all(func(x): return s.fac.can_place("track", Vector2i(x, y)) == "") and s.fac.can_place("stop", Vector2i(-2, y - 4), 1) == "": return y
	return -1
func _id(b) -> int: var l: Array = b.w.feature("chariots").list.keys(); return l[0] if l else 0
func _speed(b) -> float: return b.w.feature("chariots").speed(_id(b))
## How far somebody is drawn from the bench or the reins as they are drawn on this machine.
func _off(b, who: int) -> float: var a: Dictionary = b.w.ents.people[who]; return (b.w.feature("chariots").seat(a.on, a.seat) as Transform3D).origin.distance_to(a.at)

func host(b) -> void:
	Net.message.connect(_hear); var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var f = b.w.feature("chariots"); s.techs.merge({chariots = true}); for k in ["steel", "plate", "motor", "gear"]: s.storage[k] = 400
	s.credits = 50000.0; var y := _row(s); if not b.ok(y > 0, "room for a track"): return
	b.w.guess.act("line", ["track", range(-X, X + 1).map(func(x): return [Vector2i(x, y), 1])]); b.w.guess.act("build", ["stop", Vector2i(-2, y - 4), 1]); await b.until(func(): return not f.stops.is_empty(), 3, "the stop to have a name")
	var stop: Factory.B = s.fac.machines.filter(func(q): return q.kind == "stop")[0]; Net.send("chariot_buy", [stop.id]); await b.until(func(): return _id(b) != 0 and b.w.ents.view.has(_id(b)), 3, "the chariot"); b.mark("bought")
	await b.wait_mark("seated", 30); await b.until(func(): return b.w.ents.people[g].on == _id(b), 3, "the guest on the bench")
	var e: Dictionary = b.w.ents.view[_id(b)]; await b.walk_to(e.pos + Vector2(0, 3.0), 0.8); await b.look_at(b.w.terrain.at(e.pos) + Vector3.UP); b.ok(p.target.get("text", "") == "Take the reins", "a word at the chariot: %s" % [p.target.get("text", "")])
	await b.press(KEY_E); b.ok(p.on == e.id and p.seat == 8, "at the reins at once"); await b.wait(0.2); b.ok("{auto} orders" in b.w.hud.hint.text, "the keys are on the screen: %s" % b.w.hud.hint.text)
	var from: Vector2 = e.pos; b.key(KEY_W, true); await b.until(func(): _far = maxf(_far, _off(b, g)); return e.pos.distance_to(from) > 12.0, 12, "12 m on the way"); b.ok(_far < 1.0, "the guest is seen on the bench: %.2f m off at most" % _far)
	b.key(KEY_W, false); b.key(KEY_S, true); await b.until(func(): return _speed(b) < 0.05, 8, "it to stand"); b.key(KEY_S, false); b.mark("ridden")
	await b.press(KEY_F); await b.until(func(): return b.w.hud.win != null and b.w.hud.tab == "chariots" and f.at == e.id, 2, "its window"); b.w.hud.close()
	# to one end, then back at the guest who stands on the track
	await _drive(b, e, g, true); b.ok(_said("was taken by") == 1, "everybody reads whose chariot: %s" % [toasts])
	await b.wait_mark("shy", 20); await b.wait(8.0); await _drive(b, e, g, false); b.ok(_said("was taken by") == 1, "who opted out is not thrown")
## Towards the guest until it has passed them. Waits for them to be there, then drives on.
func _drive(b, e: Dictionary, g: int, hits: bool) -> void:
	await b.wait_mark("standing", 30); var to: Callable = func() -> Vector2: var q: Vector3 = b.w.ents.people[g].at; return Vector2(q.x, q.z)
	var f := Vector2(-sin(e.yaw), -cos(e.yaw)); if (to.call() - e.pos).dot(f) < 0.0: b.key(KEY_S, true); await b.until(func(): return Vector2(-sin(e.yaw), -cos(e.yaw)).dot(f) < -0.9 and _speed(b) < 0.05, 12, "it to turn round"); b.key(KEY_S, false)
	b.key(KEY_W, true); await b.until(func(): return b.heard("thrown") if hits else b.heard("aside"), 20, "it to reach the guest"); b.key(KEY_W, false); b.key(KEY_S, true); await b.until(func(): return _speed(b) < 0.05, 8, "it to stand"); b.key(KEY_S, false); b.mark("stands"); await b.wait(0.5)

func guest(b) -> void:
	Net.message.connect(_hear); var p: Player = b.w.player; var f = b.w.feature("chariots"); await b.wait_mark("bought", 30); await b.until(func(): return _id(b) != 0 and b.w.ents.view.has(_id(b)) and _speed(b) == 0.0 and f.list[_id(b)].name != "", 5, "the chariot"); await b.wait(0.7); var id := _id(b); var e: Dictionary = b.w.ents.view[id]
	await _early(b, f, Vector2i(p.p2() / 2.0), int(e.pos.y / 2.0)); var cart: Vector3 = f._car(id, 1).origin; await b.walk_to(Vector2(cart.x, cart.z + 2.8), 0.8); await b.look_at(cart + Vector3.UP * 0.8); b.ok(p.target.get("text", "") == "Climb on", "a word at the cart: %s" % [p.target.get("text", "")])
	await b.press(KEY_E); b.ok(p.on == id and p.seat < 2, "on the bench at once"); await b.wait(0.4); b.ok(p.anim & 31 == Figures.SIT, "sitting"); b.mark("seated"); var h: int = b.friend()
	var sat := [0]   # frames since the host was first seen at the reins: before anybody is drawn anew, they are where they were
	await b.until(func(): sat[0] += int(b.w.ents.people[h].on == id); if p.on: _far = maxf(_far, maxf(_off(b, b.w.my_id), _off(b, h) if sat[0] > 2 and b.w.ents.people[h].on == id else 0.0)); return b.heard("ridden"), 40, "the host to have driven"); b.ok(_far < 1.0, "on the bench, and the host at the reins, the whole way: %.2f m off at most" % _far)
	await b.wait_mark("ridden"); await b.press(KEY_E); b.ok(p.on == 0, "off at once"); await b.until(func(): return p.grounded, 3, "ground under the feet")
	await _stand(b, e); var from := p.p2(); var said := [""]
	await b.until(func(): return p.tumbling, 40, "the chariot"); await b.wait(0.1); said[0] = p.target.get("text", ""); b.mark("thrown"); b.ok(said[0] == "Host's chariot took you", "told at once, on the way through the air: %s" % said[0])
	await b.until(func(): return p.grounded and not p.tumbling, 6, "ground"); b.ok(absf(p.pos.z - from.y) > 5.0, "%.1f m aside" % absf(p.pos.z - from.y)); await b.until(func(): return _said("was taken by Host's chariot") == 1, 3, "the word to everybody")
	await b.wait_mark("stands", 20); Settings.v.pranked = false; Settings.fair.emit(); await b.wait(0.5); await _stand(b, e, "shy"); var up := [false, p.pos.y, 0.0]
	await b.until(func(): up[0] = up[0] or p.tumbling; up[2] = maxf(up[2], p.pos.y - up[1]); return absf(p.pos.z - e.pos.y) > 1.5, 40, "to be pushed aside"); await b.wait(1.0); b.mark("aside"); b.ok(not up[0] and not p.tumbling and up[2] < 0.5, "never thrown: %.2f m up at most" % up[2]); await b.wait_mark("stands", 20); Settings.v.pranked = true; Settings.fair.emit()
## A stop of their own, and "Unload" on its page before the host can know of either.
func _early(b, f, from: Vector2i, y: int) -> void:
	var fac: Factory = b.w.fac; for r in range(4, 14): for q: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r)]:
		var t := from + q; if absi(t.y - y) < 7 or fac.can_place("stop", t, 0) != "": continue
		b.w.guess.act("build", ["stop", t, 0]); var g: Factory.B = fac.at(t); f.open(g.id if g else 0); if not b.ok(g != null and g.id >= Guess.TEMP and f.at == g.id and b.w.hud.win != null, "the page of a stop that is still a guess"): return
		for k: Button in b.w.hud.win.find_children("*", "Button", true, false): if k.text == "Unload": k.pressed.emit(); break
		await b.until(func(): return f.at > 0 and f.at < Guess.TEMP and f.at == fac.at(t).id, 3, "its real number"); await b.wait(1.5); b.ok(f.stops[f.at][1] == 1 and f.stops[f.at][0] != "", "the host has it unload: %s" % [f.stops[f.at]])
		b.w.guess.act("remove", [f.at]); b.w.hud.close(); return
	b.ok(false, "room for a stop near %s" % from)
## In the middle of the track, on the longer side of the chariot.
func _stand(b, e: Dictionary, name := "") -> void:
	var p: Player = b.w.player; var y: float = e.pos.y; var x: float = -(X - 9) * 2.0 if e.pos.x > 0.0 else (X - 9) * 2.0; await b.walk_to(Vector2(x, y + 4.0), 1.0, 30); await b.walk_to(Vector2(x, y), 0.35, 10); b.mark("standing"); if name: b.mark(name)
