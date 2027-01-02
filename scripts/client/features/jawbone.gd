extends Feature
## The jawbone of an ass in your hands: who it meets is judged here, from what you see, and everybody who flies does so on their own
## machine. The rules are in scripts/sim/parts/jawbone.gd. Comes first of all features: only it may speak while you tumble from a blow.

const J := Data.JAWBONE; const HIGH := 2.0   ## HIGH: metres above or below you that are out of reach
var rest := {}            ## peer -> until when no jawbone strikes them, on `_now`
var _struck := {}         ## peer you struck -> until when the host may not know of it yet
var _now := 0.0; var _holds := false; var _due := false   ## _due: this swing has yet to arrive
var _said := ""           ## who sent you flying, while you fly

func _in_hand() -> bool: var p := w.player; return p.weapon == Figures.JAWBONE and p.hands() and (p.on == 0 or p.aboard()) and p.tools.extra == 0 and p.builder.build == "" and not p.builder.removing
func busy() -> bool: return _in_hand() or _said != "" and w.player.tumbling
func hint() -> String: return "{hit} swing     {roll} dash     {swap} put away" if _in_hand() else ""
## On a controller the button that goes through the tools says it, see HUD._hint.
func tip() -> String: return "{jawbone} jawbone" if not Pad.on and w.has_gear("jawbone") and w.player.weapon != Figures.JAWBONE and (w.player.on == 0 or w.player.aboard()) else ""
func aim(_o: Vector3, _dir: Vector3) -> Dictionary: return {text = _said} if _said and w.player.tumbling else {}
func command(a: String) -> bool:
	if a != "jawbone": return false
	var p := w.player; if not p.hands() or p.on and not p.aboard() or p.builder.build != "" or p.builder.removing: return true
	if w.has_gear("jawbone"): p.weapon = Figures.JAWBONE; Sfx.play("cloth", p.pos)
	elif w.st.techs.has("blade2"): w.hud.toast("Make a jawbone at a carpenter's shop first", "bad")
	return true
func press() -> bool:
	_holds = _in_hand(); if _holds: _swing()
	return true
func release() -> void: _holds = false
func guard(down: bool) -> bool: return down and _said != "" and w.player.tumbling

func _swing() -> void:
	var p := w.player; if p.act: return
	p.act = Figures.SMITE; p.act_t = 0.0; p.body_yaw = p.yaw; _due = true; Sfx.play("swing_heavy", p.pos)
func step(dt: float) -> void:
	_now += dt; var p := w.player; if not p.tumbling: _said = ""
	if p.act != Figures.SMITE: _due = false
	elif _due and p.act_t >= J.hit: _due = false; _smite()
	if _holds and _in_hand(): _swing()
func _smite() -> void:
	var p := w.player; if p.dead or p.vehicle or p.worm or p.on and not p.aboard(): return
	w.blow(p.pos, p.fwd(), Data.LAND.thorn.blow); var o := p.p2(); var f := Vector2(-sin(p.yaw), -cos(p.yaw)); var peers := []; var ids := []; var at := Vector3.INF
	if SimSeats.stands(p.on, p.seat): for who: int in w.ents.people:   # from a seat it meets raiders only
		var a: Dictionary = w.ents.people[who]; if who == w.my_id or not a.has("at") or not SimSeats.stands(a.on, a.seat) or a.dead or a.vehicle or a.worm or w.ents.over.has(who) or not w.may_prank(who) or _rests(who): continue
		if not _meets(o, f, a.at) or w.fac.wall(p.pos, a.at, false): continue   # nobody is shown a blow the host would refuse
		peers.append(who); rest[who] = _now + J.rest; _struck[who] = _now + 1.0; at = a.at; w.fx.burst("puff", at + Vector3.UP * 1.1)
	for e: Dictionary in w.ents.view.values():
		var there := w.terrain.at((e.pos as Vector2).move_toward(o, Data.ENEMIES.get(e.sub, {}).get("girth", 0.0))); if e.kind != "enemy" or not _meets(o, f, there, Data.VILLAGE.below if p.on else HIGH) or not KeepWalls.clear(w.terrain, p.pos, e.pos): continue
		ids.append(e.id); at = there; w.fx.sparks(at + Vector3.UP * 1.2, 8); if w.ents.wound(e, J.harm) or e.sub == "works": continue
		w.ents.toss(e, Jawbone.path(w.terrain, w.fac, e.pos, Jawbone.way_of(o, f, e.pos), J.heavy if SimFight.steadfast(e.sub) else J.throw)[0])
	Net.send("smite", [p.yaw, peers, ids]); if not at.is_finite(): return
	Sfx.play("smite", at + Vector3.UP); Pad.buzz(0.8, 0.8, 0.15); w.tempo.strike(2); w.shake(0.12)
func _meets(o: Vector2, f: Vector2, at: Vector3, high := HIGH) -> bool: var q := Vector2(at.x, at.z); return absf(at.y - w.player.pos.y) < high and o.distance_to(q) <= J.reach and f.dot(Jawbone.way_of(o, f, q)) >= J.arc
## Nobody is struck twice in a row, nor while the last prank with them rests.
func _rests(q: int) -> bool: return rest.get(q, 0.0) > _now or w.feature("carry").weary(q)

func on(m: String, d: Variant) -> bool:
	if m != "smitten": return false
	_smitten(d[0], d[1], d[2], d[3]); return true
## Somebody's jawbone reached you. `back`: it was yours, turned upon you. That is neither parried again nor answered.
func _smitten(by: int, from: Vector2, v: Vector3, back: bool) -> void:
	var p := w.player; if p.dead or p.vehicle or p.worm or not SimSeats.stands(p.on, p.seat) or p.below() or w.ents.over.get(w.my_id, [0]).is_empty(): return   # you were on something before it arrived: you did not fly, and nobody hears that you did
	if not back and p.blade.guard(from) == "parry": Pad.buzz(1.0, 0.7, 0.16); w.tempo.strike(3); w.effect("parry", p.pos, 0); Net.send("smitten_as", [by, "parry"]); return
	p.flight.fling(v); Sfx.play("smite", p.pos + Vector3.UP); Pad.buzz(1.0, 1.0, 0.25); w.shake(0.4); w.tempo.strike(2)
	_said = ("%s turned it upon you" if back else "%s smote you") % String(w.stat(by)[Rows.Crew.NAME]).replace("{", "").replace("}", "")
	if not back: Net.send("smitten_as", [by, ""])
func state(d: Dictionary) -> void:
	rest = {}; for q: Array in d.get("rest", []): rest[q[0]] = _now + q[1]
	for eid: int in _struck.keys():
		if _now > _struck[eid]: _struck.erase(eid)
		else: rest[eid] = maxf(rest.get(eid, 0.0), _struck[eid] - 1.0 + J.rest)
