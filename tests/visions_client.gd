extends "res://tests/cockpit_test.gd"
## What the player sees of a vision, and what stands there afterwards. Run by tests/client.gd, see client_test.gd for how a world is made.

## An evening on which that vision can be shown, 30 m from the first of them.
func _dusk(names: Array, kind: String) -> Dictionary:
	var r: Dictionary = await _rest(names); var s: Sim = r.s; s.level = 5; s.clock = 0.85; s.storm_t = 1e9; s.parts.dev.still = true; s.rules.plagues = false
	if kind == "bones": s.rep = [-50.0, 0.0, 0.0, 0.0]; s.parts.wrath.full_of[0] = 1e3; s.raid_t = 0.0
	if kind == "ladder": var b := s.fac.add("bed", Vector2i(12, 6), 0); s.beds[names[0]] = b.id; s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0)
	if kind == "statue": s.raid_t = 0.0; s.parts.strongholds._look(); r.w.feature("forts")._build(1)
	if kind == "statue": for c in s.parts.strongholds.list: if c.q.field == 2: c.broken = true
	r.f = r.w.feature("visions"); r.v = s.parts.visions; var at := Vector2(0, 420) if kind == "ladder" else Vector2(8, 42); if kind == "writing": r.v.begin(kind, at, {what = "power", n = 100}); r.v.light.called = true
	else: var why: String = r.v.force(kind, at); ok(why == "", "%s: %s" % [kind, why])
	r.go.call(0.3); return r
func _to(r: Dictionary, at: Vector2) -> void: var p: Player = r.p; var q: Vector3 = r.w.terrain.at(at); p.hop(q); p.pos = q; p.vel = Vector3.ZERO; r.s.players[1].pos = q
func _kneel(r: Dictionary, on: bool) -> void: r.p.kneel_t = 1e9 if on else 0.0; r.s.players[1].anim = 15 if on else 0
func _seen(kind: String) -> void:
	var r := await _dusk(["Ada", "Ben"], kind); var f = r.f; var p: Player = r.p; var w: World = r.w; ok(f._light.visible and f._spots().size() > 0 and f.marks().size() == 1, "%s: a light, and marked" % kind)
	_to(r, r.v.light.at + Vector2(1, 0)); r.go.call(0.3); ok("kneel" in f.tip() and f.marks().is_empty(), "%s: it says how" % kind); _kneel(r, true); r.go.call(1.4); ok(f.kind == kind and f._set.visible and f._veil.visible and not f._light.visible and f._all[kind].visible, "%s: it is seen" % kind); var bare: int = f._bare.size(); ok(bare > 0, "%s: no plants before it: %d" % [kind, bare])
	var us := Time.get_ticks_usec(); var way: Vector2 = f._choose(kind, Vector2(f.where.x, f.where.z), {}); print("    a way of looking found in %d us: %s" % [Time.get_ticks_usec() - us, way])
	r.go.call(2.4); ok(absf(angle_difference(p.yaw, atan2(-f._way.x, -f._way.y))) < 0.3, "%s: one looks that way" % kind); p.yaw += 1.0; var was := p.yaw; r.go.call(0.5); ok(absf(angle_difference(p.yaw, was)) < 0.05, "%s: and may look elsewhere" % kind); ok(p.control, "one may move")
	for piece: Node3D in f._all[kind].find_children("*", "Node3D", true, false): if not piece.transform.is_finite(): ok(false, "%s: %s is nowhere" % [kind, piece.name])
	r.go.call(11.0); ok(f.kind == "" and not f._set.visible and not f._veil.visible and f._bare.is_empty() and not f._sound.playing, "%s: and over" % kind); ok(r.v.signs.has(kind) and f.now.has(kind), "%s: it holds" % kind)
	_kneel(r, false); _after(r, kind); _leave(r); w.free()
func _after(r: Dictionary, kind: String) -> void:
	var f = r.f; var w: World = r.w; var s: Sim = r.s; var p: Player = r.p
	match kind:
		"bones": s.start_raid(0); s.raid.t = 0.3; r.go.call(1.0); var host: Array = w.ents.view.values().filter(func(e): return e.sub == "light"); ok(host.size() == 4 and w.figs.look_of(host[0].fig) == Look.clean(Look.light()), "they stand there in white: %d" % host.size()); ok(w.feature("raids").pennon.visible == false or w.feature("raids").pennon != null, "without a pennon"); s._end_raid(true); r.go.call(0.6); ok(w.ents.view.values().all(func(e): return e.sub != "light"), "and are gone")
		"wheels":
			var at := Vector2(f.now.wheels[0], f.now.wheels[1]); _to(r, at); r.go.call(0.3); ok("dig" in f.tip() and f._shines[0].visible, "it shimmers there"); s.players[1].mine = true; r.v._dig(6.1); r.go.call(0.8); s.players[1].mine = false; ok(f._jars.visible and not f.now.has("wheels"), "jars"); r.go.call(26.0, 0.1); ok(not f._jars.visible, "not for ever")
		"ladder": ok(f._stone.visible, "a stone"); r.go.call(0.2); ok("bed" in f.tip(), "it says where to"); _kneel(r, true); r.go.call(2.4); ok(p.pos.distance_to(w.terrain.at(f._bed())) < 4.0, "at the bed: %s" % p.pos); _kneel(r, false); r.go.call(0.2); ok("stone" in f.tip(), "and back")
		"statue":
			var field: int = f.now.statue[0]; var fort: Dictionary = w.feature("forts").forts[field]; var m: Vector2 = Forts.WEAK[field][0]; var out := Forts.out(w.terrain, field, m * (1.0 + 2.5 / m.length())); ok(fort.soft.size() > 0 and fort.soft[0].visible and not fort.open, "whole")
			var shut := func() -> bool:   # does somebody who walks at it stay outside?
				var q := Vector3(out.x, fort.at.y, out.y); var c := Forts.out(w.terrain, field, m); var on := (c - out).normalized() * 0.15
				for i in 34: q = w.solid.slide(q, Vector3(on.x, 0, on.y), 0.4)
				return Vector2(q.x, q.z).distance_to(out) < 3.0
			var mid: bool = shut.call(); _to(r, out); r.go.call(0.4); ok("clay" in f.tip() and f._shines[1].visible, "it says so"); for i in 5: f.blow(p.pos, Vector3.FORWARD, 1); r.go.call(0.4)
			ok(r.v.signs.statue.open and fort.open, "it is down"); r.go.call(2.5); ok(fort.soft.all(func(piece): return not piece.visible) and fort.near[0].visible, "that part alone"); ok(mid and not shut.call(), "nothing is solid there any more")
			_to(r, Vector2(0, 20)); s.days += 2; s.clock = 0.4; r.go.call(1.4); ok(not fort.open and fort.soft[0].visible and shut.call(), "and stands again: %s" % [[fort.open, fort.soft[0].visible, shut.call(), r.v.signs]])
func test_vision_seen_bones() -> void: await _seen("bones")
func test_vision_seen_wheels() -> void: await _seen("wheels")
func test_vision_seen_statue() -> void: await _seen("statue")
func test_vision_seen_writing() -> void: await _seen("writing")
func test_vision_seen_ladder() -> void: await _seen("ladder")

## A blow ends it for those who see it, and nobody else sees any of it.
func test_vision_breaks_off() -> void:
	var r := await _dusk(["Ada", "Ben"], "wheels"); var f = r.f; var s: Sim = r.s; _to(r, r.v.light.at + Vector2(20, 0)); s.players[2].pos = s.terrain.at(r.v.light.at); s.players[2].anim = 15; r.go.call(2.0); ok(r.v.run > 0.0 and f.kind == "" and f._light.visible, "a friend sees it, you see the light"); ok(f.now.light[3], "and that it is shown")
	_to(r, r.v.light.at + Vector2(3, 0)); _kneel(r, true); r.go.call(1.0); ok(f.kind == "wheels" and f.t > 1.5, "whoever comes later sees the rest: %.1f" % f.t); s.players[1].hurt_t = 3.0; r.go.call(0.3); ok(f._gone, "a blow"); r.go.call(0.8); ok(f.kind == "" and f._bare.is_empty(), "ends it"); _leave(r); r.w.free()
