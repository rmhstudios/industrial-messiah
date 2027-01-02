extends CrewScene
## A serpent comes up under the guest, 60 m from the host: swallowed, a blow on the wall, cut free. Then the guest rolls out of its jaws, and
## at last the host rides it and kneels until it coughs.

const LOAD := {plate = 7, gear = 1}; const FAST := 16.0   ## m/s nobody is faster than. Only for frames so long that 1.5 m are too little
var _last := Vector3.INF; var _at := 0.0; var most := 0.0
var got := {}      ## message -> when it was last heard here

## Called every frame: how far you moved since the last one, as a share of what is allowed. Not while the picture is shut. On a bad line `held` can
## come a frame before `coughed`: this is asked between the message and `Feature.step`, which shuts the lid before anything is drawn.
func _jump(b, f: Feature) -> void:
	var p: Player = b.w.player; if f._shut > 0.5 or f._in and not f._me(): _last = Vector3.INF; return
	if _last.is_finite(): most = maxf(most, p.pos.distance_to(_last) / maxf(1.5, FAST * (b.t - _at)))
	_last = p.pos; _at = b.t
func _put(b, at: Vector2) -> void: var p: Player = b.w.player; p.pos = b.w.terrain.at(at); p.vel = Vector3.ZERO
func _listen(b) -> void: Net.message.connect(func(m: String, _d: Variant): got[m] = b.t)
## A serpent that rises where the guest stands. It strikes 1.1 s later.
func _rise(b, at: Vector2, sub := "") -> Sim.Ent:
	var s: Sim = b.sim; for e: Sim.Ent in s.ents.values(): if e.kind == "worm": s.ents.erase(e.id)
	s.parts.jonah.bites = 0; s.parts.jonah._grace.clear(); s.parts.jonah._turn.clear(); var w := s.spawn("worm", at, sub); w.state = "emerge"; w.maxhp = 900.0; w.hp = 900.0; return w

## Beside its neck, until it can be mounted.
func _reach(b, w: Sim.Ent) -> bool:
	var p: Player = b.w.player; if p.p2().distance_to(w.pos) > 14.0: _put(b, w.pos + Vector2(cos(w.yaw), -sin(w.yaw)) * 9.0)
	return p.target.get("use", "") == "mount"

func host(b) -> void:
	var s: Sim = b.sim; var g: int = b.friend(); var q: Sim.P = s.players[g]; var p: Player = b.w.player; var f: Feature = b.w.feature("jonah"); var c := Data.erg_center(0); var part: Part = s.parts.jonah; _listen(b)
	Stage.rich(s, 9, false); s.gear = {Host = ["hooks"]}; q.pack = LOAD.duplicate(); _put(b, c + Vector2(60, 0)); await b.wait_mark("here"); await b.until(func(): return q.p2().distance_to(c) < 2.0, 3, "the guest on the grass")
	# 1. swallowed, and cut free
	var w := _rise(b, q.p2()); b.mark("rise"); await b.until(func(): return part._asked.has([g, w.id]) or s.seats.in_belly(q), 4, "the strike"); var t0: float = b.t
	await b.until(func(): return s.seats.in_belly(q), 1, "the guest to be in it"); b.ok(q.on == w.id and q.seat == 100, "seat 100, %.2f s after the strike" % (b.t - t0)); await b.until(func(): return f.full(w.id) and f._full[w.id].k >= 1.0, 3, "the bulge")
	b.ok(b.w.titles.get(g, [""])[0] == "Guest, swallowed", "and who it is: %s" % [b.w.titles.get(g)]); got.erase("writhe"); b.mark("look"); await b.wait_mark("struck"); await b.until(func(): return got.has("writhe"), 0.5, "the blow on the wall")
	p.weapon = 1; var cuts := 0; b.mark("cutting")
	while part.full(w.id) and cuts < 20: _put(b, w.pos + Vector2(cos(w.yaw), -sin(w.yaw)) * 9.0); await b.click(); cuts += 1; await b.wait(0.6)
	b.ok(q.on == 0 and cuts < 12, "free after %d cuts" % cuts); await b.wait_mark("down"); b.ok(q.hp == Data.PLAYER_HP and q.pack == LOAD and q.dead == 0.0, "unhurt, with all they had: %.0f, %s" % [q.hp, q.pack])
	# 2. rolled out of it
	_put(b, c + Vector2(60, 0)); await b.wait_mark("here"); w = _rise(b, q.p2()); b.mark("rise"); await b.until(func(): return part._asked.has([g, w.id]), 4, "the strike"); await b.until(func(): return part._asked.is_empty(), 4, "the answer that never comes")
	b.ok(q.on == 0 and q.hp == Data.PLAYER_HP and part.bites == 0 and not part.full(w.id), "nothing: on %d, %.0f, %d bites" % [q.on, q.hp, part.bites]); s.ents.erase(w.id); b.mark("over")
	# 3. ridden
	await b.wait_mark("here"); w = _rise(b, q.p2(), "brood"); w.dist = -1.0; await b.wait(1.1); s.jaws.bite(w); await b.until(func(): return s.seats.in_belly(q), 5, "the guest to be in it again")   # one of the brood, which can be ridden but never bites by itself; await b.until(func(): return w.state == "circle" and b.w.ents.view.has(w.id) and b.w.ents.view[w.id].state == "circle", 8, "it to circle")
	p.weapon = 0; await b.until(_reach.bind(b, w), 5, "the prompt to climb on"); await b.wait(0.2); await b.until(_reach.bind(b, w), 5, "the prompt again, once the rules know where you stand"); await b.press(KEY_E); await b.until(func(): return p.worm == w.id and w.driver == b.w.my_id, 2, "its neck"); await b.wait(0.5); b.ok(b.w.hud.hint.text == f.hint() and "{kneel}" in f.hint(), "what to do is on the screen: %s" % b.w.hud.hint.text)
	b.key(KEY_ALT, true); t0 = b.t; await b.wait(0.5); b.ok(p.target.get("text", "") == "Make it cough" and p.target.get("bar", 0.0) > 0.0, "kneeling: %s" % p.target); await b.until(func(): return not s.seats.in_belly(q), 3, "it to cough"); b.key(KEY_ALT, false)
	b.ok(b.t - t0 > 1.8 and p.worm == w.id, "after %.1f s, and still on its neck" % (b.t - t0)); await b.wait_mark("down"); b.ok(q.hp == Data.PLAYER_HP and q.pack == LOAD, "unhurt again")

## Back on your feet on open ground, in one piece.
func _out(b, f: Feature) -> void:
	var p: Player = b.w.player; await b.until(func(): _jump(b, f); return p.tumbling, 3, "to fly"); b.ok(not p.within and p.on == 0, "out"); await b.until(func(): _jump(b, f); return p.grounded and not p.tumbling and p.hands(), 7, "the ground")
	b.ok(absf(p.pos.y - b.w.terrain.height(p.pos.x, p.pos.z)) < 0.5 and b.w.fac.at(Factory.tile(p.pos)) == null, "on open ground, on your own feet"); b.ok(b.w.my_stat()[Rows.Crew.HP] == Data.PLAYER_HP and b.w.my_stat()[Rows.Crew.PACK] == LOAD, "unhurt, with all you had: %.0f, %s" % [b.w.my_stat()[Rows.Crew.HP], b.w.my_stat()[Rows.Crew.PACK]]); b.ok(most <= 1.0, "and nowhere at once: %.2f of what is allowed" % most); b.mark("down")
func guest(b) -> void:
	var p: Player = b.w.player; var f: Feature = b.w.feature("jonah"); var c := Data.erg_center(0); _listen(b); p.weapon = 0; _put(b, c); await b.wait(0.5); b.mark("here")
	await b.wait_mark("rise"); await b.until(func(): _jump(b, f); return f._then.is_valid(), 5, "the strike"); var t0: float = b.t; await b.until(func(): _jump(b, f); return p.within, 1, "the belly"); b.ok(b.t - t0 <= 0.3 and p.on > 0 and p.seat == 100, "in it %.2f s after the strike" % (b.t - t0)); var id := p.on
	await b.until(func(): _jump(b, f); return f._full[id].k >= 1.0 and f._sure, 3, "the bulge, and the host to agree"); await b.until(func(): _jump(b, f); return b.heard("look"), 9, "the host to see it"); await b.wait_mark("look")
	got.erase("writhe"); t0 = b.t; b.mark("struck"); await b.click(); b.ok(f._full[id].hit < 0.1, "the wall gives way at once"); await b.until(func(): _jump(b, f); return got.has("writhe"), 0.5, "all to have seen it")
	await b.until(func(): _jump(b, f); return b.heard("cutting"), 5, "the host's sword"); await b.wait_mark("cutting"); await b.until(func(): _jump(b, f); return got.has("coughed"), 20, "the cough"); await _out(b, f)
	# rolling away as it strikes, as a player does who sees it come
	_put(b, c + Vector2(6, 0)); await b.wait(0.6); got.erase("gulp"); b.mark("here"); await b.wait_mark("rise"); await b.until(func(): return got.has("gulp"), 5, "its jaws"); await b.press(KEY_CTRL); b.ok(p.dodge_t > 0.0, "a roll"); t0 = b.t
	var held := [false]; await b.until(func(): held[0] = held[0] or p.within or p.on != 0 or f._then.is_valid(); return b.heard("over"), 6, "the rest of it"); await b.wait_mark("over"); b.ok(not held[0] and b.w.my_stat()[Rows.Crew.HP] == Data.PLAYER_HP and p.hands(), "nothing")
	_put(b, c); await b.wait(0.6); got.erase("coughed"); most = 0.0; _last = Vector3.INF; b.mark("here"); await b.until(func(): _jump(b, f); return p.within, 6, "the belly again"); await b.until(func(): _jump(b, f); return got.has("coughed"), 25, "the rider to free you"); await _out(b, f)
