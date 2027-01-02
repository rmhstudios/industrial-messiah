extends CrewScene
## The host strikes the guest with the jawbone, once with success and once too soon. Then the guest turns it upon the host, and in the end
## wants no more of it. Every blow goes along the x axis over the bare rock of the plateau, from a host who stands 2 m before the guest.

const FROM := Vector2(-6, 0); const LINE := "Host smote Guest with the jawbone of an ass."; const BACK := "Guest turned the jawbone upon Host."
var toasts := []; var most := 0.0; var up := 0.0

func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _said(what: String) -> int: return toasts.count(what)
func _put(b, at: Vector2) -> void: var p: Player = b.w.player; p.pos = b.w.terrain.at(at); p.vel = Vector3.ZERO
func _face(b, at: Vector3) -> void: var p: Player = b.w.player; var d := at - p.pos; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.15
## Up to the guest, who stands where they landed and is seen there.
func _near(b, g: int) -> void:
	var a: Dictionary = b.w.ents.people[g]; var q: Sim.P = b.sim.players[g]; await b.until(func(): return a.at.distance_to(q.pos) < 0.1 and a.anim & 31 != Figures.TUMBLE, 5, "the guest to stand"); _put(b, q.p2() - Vector2(2, 0)); _face(b, a.at); await b.wait(0.2); _face(b, a.at)
## A click, and the host has heard of the swing it makes.
func _swing(b) -> void:
	var t: float = b.sim.parts.jawbone._swung.get(b.w.my_id, -1.0); await b.click(); b.ok(b.w.player.act == Figures.SMITE, "a swing"); await b.until(func(): return b.sim.parts.jawbone._swung.get(b.w.my_id, -1.0) > t, 1, "the blow")

## What stands in the middle of the screen while you fly.
func _told(b, who: String) -> void: await b.until(func(): return b.w.player.target.get("text", "") == who, 0.3, "\"%s\"" % who)

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var q: Sim.P = s.players[g]; var p: Player = b.w.player; var f: Feature = b.w.feature("jawbone"); Net.message.connect(_hear); s.rules.pranks = true; Stage.rich(s, 9, false); s.gear = {Host = ["jawbone"]}
	await b.until(func(): return b.w.has_gear("jawbone"), 3, "the jawbone"); b.mark("come"); await b.wait_mark("here"); await b.until(func(): return b.w.ents.people[g].at.distance_to(b.w.terrain.at(FROM)) < 0.3, 3, "the guest in place")
	# 1. off they go
	await _near(b, g); await b.press(KEY_4); b.ok(p.weapon == Figures.JAWBONE and b.w.busy() == f, "in hand"); await _swing(b); b.mark("struck"); await b.until(func(): return _said(LINE) > 0, 3, "the line")
	# 2. and not again at once
	await b.wait_mark("down"); await _near(b, g); b.ok(f._rests(g), "they rest"); await _swing(b); await b.wait(0.6); b.mark("swung")
	# 3. turned upon the host
	await b.wait_mark("still"); await b.until(func(): return not f._rests(g) and s.time > s.parts.jawbone._rest.get(g, 0.0) and not s.parts.carry.weary(q), 20, "the rest to be over"); p.weapon = Figures.JAWBONE; await _near(b, g); b.mark("look"); await b.wait_mark("guard"); var from := p.p2(); await _swing(b)
	await b.until(func(): return p.tumbling, 3, "the blow to come back"); await _told(b, "Guest turned it upon you"); await b.until(func(): return not p.tumbling and p.grounded, 5, "the ground"); var far := p.p2().distance_to(from)
	b.ok(far > 8.0 and far < 26.0 and p.p2().x < from.x and b.w.my_stat()[Rows.Crew.HP] == Data.PLAYER_HP, "%.1f m back, unharmed" % far); await b.until(func(): return _said(BACK) > 0, 3, "the line"); b.mark("landed")
	# 4. whoever wants no pranks
	await b.wait_mark("out"); await b.until(func(): return not b.w.may_prank(g) and not f._rests(g) and not s.parts.carry.weary(q) and not s.parts.carry.weary(s.players[b.w.my_id]), 20, "all rests to be over"); await _near(b, g); await _swing(b); await b.wait(0.6); b.mark("nothing"); await b.wait_mark("end")
	b.ok(_said(LINE) == 1 and _said(BACK) == 1, "each line once: %s" % [toasts])

## How far you get, how high, until something is so.
func _watch(b, f: Callable, limit: float, what: String) -> void:
	var p: Player = b.w.player; var from := p.p2(); most = 0.0; up = 0.0; await b.until(func(): most = maxf(most, p.p2().distance_to(from)); up = maxf(up, p.pos.y - b.w.terrain.height(p.pos.x, p.pos.z)); return f.call(), limit, what)
func guest(b) -> void:
	var p: Player = b.w.player; var h: int = b.friend(); Net.message.connect(_hear); p.weapon = 0; await b.wait_mark("come"); _put(b, FROM); await b.wait(0.3); b.mark("here")
	await b.until(func(): return p.tumbling, 15, "a blow"); await _told(b, "Host smote you"); await _watch(b, func(): return not p.tumbling and p.grounded, 5, "the ground"); var far := p.p2().distance_to(FROM)
	b.ok(up > 1.0 and far > 8.0 and far < 26.0 and p.p2().x > FROM.x and b.w.my_stat()[Rows.Crew.HP] == Data.PLAYER_HP, "%.1f m up, %.1f m away, unharmed" % [up, far]); await b.wait_mark("struck"); await b.until(func(): return _said(LINE) > 0, 3, "the line"); await b.until(func(): return p.hands() and p.vel.length() < 0.1, 2, "to stand")
	b.mark("down"); await _watch(b, func(): return b.heard("swung"), 10, "a second blow"); await b.wait_mark("swung"); b.ok(most < 0.1 and up < 0.5, "it does nothing: %.2f m" % most); b.mark("still")
	# The blade goes up a tenth of a second after the host is seen to swing, as a player does it. The blow follows 0.2 to 0.35 s after that sight, and a guard
	# parries for 0.28 s. Only if a lost packet makes it later still, the blade goes up anew. In the frame between nothing is parried, so never sooner
	await b.wait_mark("look", 25); var at := func() -> Vector3: return b.w.ents.people[h].at
	await b.until(func(): return at.call().distance_to(p.pos) < 2.6, 3, "the host to stand there"); p.weapon = 1; _face(b, at.call()); b.mark("guard"); var was := p.pos; var met := [false]; var see := func(m: String, _d: Variant) -> void: if m == "smitten": met[0] = true
	Net.message.connect(see); await b.until(func(): return met[0] or b.w.ents.people[h].anim & 31 == Figures.SMITE, 6, "the host to swing"); b.ok(not met[0], "you see it coming"); await b.wait(0.1); var stop: float = b.t + 3.0
	while not met[0] and b.t < stop:
		b.mouse(true, MOUSE_BUTTON_RIGHT); await b.wait(0.26); if met[0]: break
		b.mouse(false, MOUSE_BUTTON_RIGHT); await b.get_tree().process_frame
	b.mouse(false, MOUSE_BUTTON_RIGHT); b.ok(met[0] and not p.tumbling, "it came, and you stand"); await b.until(func(): return _said(BACK) > 0, 3, "the line"); await b.until(func(): return b.w.ents.people[h].at.distance_to(p.pos) > 8.0, 5, "the host to be far away"); await b.wait_mark("landed"); b.ok(p.pos.distance_to(was) < 0.5, "you have not moved")
	Settings.put("pranked", false); b.mark("out"); await _watch(b, func(): return b.heard("nothing"), 30, "a last blow"); await b.wait_mark("nothing"); b.ok(most < 0.1 and up < 0.5, "whoever wants no pranks is left alone: %.2f m" % most); b.ok(_said(LINE) == 1 and _said(BACK) == 1, "each line once: %s" % [toasts]); b.mark("end")
