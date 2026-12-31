extends CrewScene
## The guest falls three times, 30 m from a bed: carried home and called forth, raised where they lie, and up by themselves.

const ROOM := Vector2i(10, 0); const BED := Vector2i(11, 1); const LOAD := {plate = 7, gear = 4}
static func _mid() -> Vector2: return (Vector2(BED) + Vector2(0.5, 0.5)) * Data.TILE
static func _far() -> Vector2: return _mid() + Vector2(30, 0)
func _put(b, at: Vector2) -> void: var p: Player = b.w.player; p.pos = b.w.terrain.at(at); p.vel = Vector3.ZERO
func _face(b, at: Vector3) -> void: var p: Player = b.w.player; var d := at - p.pos; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.6
## The guest falls to a blow and the host stands beside the body.
func _fall(b, g: int) -> void:
	var s: Sim = b.sim; var q: Sim.P = s.players[g]; await b.wait_mark("here"); await b.until(func(): return q.p2().distance_to(_far()) < 0.5, 3, "the guest in place"); q.pack = LOAD.duplicate(); s.take_hit(q, 200.0, q.p2(), false, ""); b.ok(q.dead > 100.0, "down, and waits %.0f s" % q.dead)
	await b.until(func(): return b.w.feature("lazarus").bodies.has(g) and b.w.ents.people[g].get("dead", false), 2, "the body"); _put(b, _far() + Vector2(1.6, 0)); await b.wait(0.3); _face(b, b.w.ents.people[g].at); await b.wait(0.2)

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var q: Sim.P = s.players[g]; var p: Player = b.w.player; var me: int = b.w.my_id; var f: Feature = b.w.feature("lazarus"); var L := Data.LAZARUS; p.weapon = 0
	Stage.rich(s, 9, false); s.request(me, "build", ["room", ROOM, 0]); s.request(me, "build", ["bed", BED, 0]); var bed := s.fac.at(BED); b.ok(bed != null and bed.kind == "bed", "a bed in a room"); s.request(g, "bed", [bed.id]); b.mark("come")
	# 1. home over the shoulder
	await _fall(b, g); await b.wait_mark("lies"); await b.until(func(): _face(b, b.w.ents.people[g].at); return p.target.get("use", "") == "bear", 3, "the prompt to carry them"); b.ok(p.target.text == "Carry Guest", p.target.text); var t0: float = b.t; await b.press(KEY_E)
	await b.until(func(): return b.w.ents.people[g].on == -me and b.w.ents.people[g].act == Figures.CARRIED, 0.5, "the shoulder"); b.ok(b.t - t0 <= 0.1, "on it %.2f s after the key" % (b.t - t0)); await b.until(func(): return q.on == -me, 1, "the rules to agree"); await b.wait(0.5)
	p.yaw = PI * 0.5; b.key(KEY_W, true); await b.wait(0.5); var from := p.p2(); t0 = b.t; await b.until(func(): return p.p2().distance_to(from) > 12.0, 8, "12 m"); var pace: float = p.p2().distance_to(from) / (b.t - t0); b.ok(pace > 3.0 and pace <= Player.WALK * Data.CARRY.help * 1.03, "at %.2f m/s" % pace)
	await b.until(func(): return p.p2().distance_to(_mid()) < L.bed - 0.5, 8, "the bed"); b.key(KEY_W, false); await b.wait(0.4); b.ok("{kneel}" in b.w.hud.hint.text, "what to do is on the screen: %s" % b.w.hud.hint.text)
	b.key(KEY_ALT, true); t0 = b.t; await b.until(func(): return q.dead == 0.0, 4, "the guest to rise"); b.key(KEY_ALT, false); b.ok(b.t - t0 > L.kneel - 0.1 and b.t - t0 < L.kneel + 0.8, "after %.2f s" % (b.t - t0)); b.ok(q.hp == L.hp and q.pack == LOAD and q.on == 0, "%.0f health, %s" % [q.hp, q.pack])
	await b.until(func(): return b.w.figs._linen.has(g) and not b.w.ents.people[g].get("dead", false), 2, "linen on them"); await b.until(func(): return p.hands() and p.pace == 1.0, 2, "free hands"); b.mark("up")
	# 2. on the spot
	await _fall(b, g); b.key(KEY_ALT, true); t0 = b.t; await b.wait(1.0); b.ok(p.target.get("text", "") == "Raise Guest up", "kneeling: %s" % p.target); await b.until(func(): return q.dead == 0.0, 12, "the guest to rise"); b.key(KEY_ALT, false)
	b.ok(b.t - t0 > L.here - 0.2 and b.t - t0 < L.here + 1.0, "after %.1f s" % (b.t - t0)); b.ok(q.hp == L.hp_here and q.pack == {plate = 3, gear = 2} and q.p2().distance_to(_far()) < 2.0, "where they lay, with half of it: %.0f, %s" % [q.hp, q.pack]); b.mark("up")
	# 3. up by themselves
	await _fall(b, g); t0 = b.t; await b.until(func(): return q.dead == 0.0, 12, "the guest to wake"); b.ok(q.pack.is_empty() and q.hp == Data.PLAYER_HP, "with nothing: %.0f, %s" % [q.hp, q.pack]); await b.until(func(): return q.p2().distance_to(_mid()) < 3.0, 1, "them at the bed"); b.mark("up")   # their machine hears of it a moment later

## You stand where nothing but the sky is over you, and wait for the blow.
func _down(b) -> float:
	var p: Player = b.w.player; var f: Feature = b.w.feature("lazarus"); _put(b, _far()); await b.wait(0.5); b.mark("here"); await b.until(func(): return p.dead and f.mine(), 5, "to fall"); return b.t
## What the host tells you of yourself comes twice a second.
func _has(b, hp: float, pack: Dictionary) -> void: await b.until(func(): return b.w.my_stat()[2] >= hp and b.w.my_stat()[2] < hp + 5.0 and b.w.my_stat()[3] == pack, 1.5, "%.0f health and %s" % [hp, pack])
func guest(b) -> void:
	var p: Player = b.w.player; var me: int = b.w.my_id; var f: Feature = b.w.feature("lazarus"); var h: int = b.friend(); var L := Data.LAZARUS; p.weapon = 0; await b.wait_mark("come"); await b.until(func(): return b.w.fac.at(BED) != null, 3, "the bed")
	await _down(b); await b.until(func(): return p.target.get("use", "") == "wake", 2, "the prompt to wake"); await b.wait(1.5); var up: float = p.cam.global_position.y - p.pos.y; b.ok(up > 3.5 and up < 9.0, "you see yourself from %.1f m above" % up); b.mark("lies")
	await b.until(func(): return p.on == -h, 10, "a shoulder"); await b.until(func(): return not p.dead, 25, "to rise"); await b.wait_mark("up"); await _has(b, L.hp, LOAD)
	b.ok(b.w.figs._linen.has(me) and p.on == 0, "in linen"); b.ok(p.p2().distance_to(_mid()) < L.bed + 2.0, "beside the bed: %.1f m" % p.p2().distance_to(_mid())); await b.until(func(): return p.hands() and p.grounded, 2, "your own feet"); await b.walk_to(p.p2() + Vector2(4, 0))
	var t0: float = await _down(b); await b.until(func(): return not p.dead, 16, "to be raised"); await b.wait_mark("up"); b.ok(p.p2().distance_to(_far()) < 2.0, "where you lay"); await _has(b, L.hp_here, {plate = 3, gear = 2}); await b.until(func(): return p.hands(), 2, "your own feet")
	t0 = await _down(b); await b.wait(0.1); b.ok(p.target.is_empty(), "nothing is offered in the moment of the fall: %s" % p.target);   # what you looked at while you stood is gone a frame later
	await b.until(func(): return p.target.get("use", "") == "wake", 1.5, "the prompt to wake"); b.ok(b.t - t0 > 0.8, "%.1f s later it is" % (b.t - t0)); await b.press(KEY_E); await b.until(func(): return not p.dead, 9, "to wake"); b.ok(absf(b.t - t0 - L.soon) < 0.7, "%.1f s after the fall" % (b.t - t0)); await b.until(func(): return p.p2().distance_to(_mid()) < 3.0, 1, "the bed"); await b.wait_mark("up"); await _has(b, Data.PLAYER_HP, {})
