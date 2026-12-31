extends "res://tests/cockpit_test.gd"
## What the player sees of the servants of clay, and the windows that tell them what to do. Run by tests/client.gd, see client_test.gd for how a world is made.

## So many seconds, and what the part packs for one player reaches them, as Net does it.
func _go(r: Dictionary, sec: float) -> void:
	for i in roundi(sec / 0.2): r.go.call(0.2); var q: PackedByteArray = r.s.parts.servants.swift(r.s.players[1]); if q: r.w.feature("servants").swift(q)
func test_clay_seen() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var f = w.feature("servants"); s.raid_t = 1e9; s.clock = 0.4; for k in Data.CLAY.cost: s.storage[k] = 100
	var o := Factory.tile(r.p.pos) + Vector2i(2, 0); var b := s.fac.add("potter", o, 0); var c := s.fac.add("crate", o + Vector2i(6, 0), 0); var g := s.fac.add("silo", o + Vector2i(0, 6), 0); for x in [b, c, g]: s.emit.call("badd", [x.id, x.type, x.pos, x.rot, x.hp, "", ""], 0)
	s.fac.nat.put_inv(b.id, Data.IDX.water, 20); s.fac.nat.give(c.id, Data.IDX.gear, 200); r.go.call(0.8); ok(f._n == 0 and not f._body.visible, "nobody yet")
	var dir := Vector3(b.center().x, 0, b.center().y) - Vector3(r.p.pos.x, 0, r.p.pos.z); var t: Dictionary = f.aim(r.p.eye() if r.p.has_method("eye") else r.p.pos, dir.normalized()); ok(t.get("use", "") == "clay" and t.b.id == b.id and t.text.contains("nobody woken"), "it can be used: %s" % t)
	ok(f.use(t) and w.hud.tab == "servants", "its window opens"); f._wake(); f._wake(); ok(f._row()[1] == 2, "seen at once"); _go(r, 1.6); ok(s.parts.servants.house(b).all.size() == 2 and f.houses[b.id][1] == 2 and f._n == 2, "two are awake: %s %d" % [f.houses, f._n])
	f._job(false, 1); r.go.call(0.3); ok(s.parts.servants.house(b).bits == Servants.ALL - Servants.BUILD, "told not to build"); w.hud.close()
	f.b = w.fac.all[c.id]; w.hud.open("servants"); f._set_way(1); r.go.call(0.3); ok(s.parts.servants.marks == {c.id: ["", 0]} and f._said(f.b).contains("empty"), "told to empty the chest"); var held := 0
	for i in 40: _go(r, 0.4); held = maxi(held, range(4).reduce(func(a, k): return a + f.view.loads(k), 0)); if held: break
	ok(held > 0, "goods are seen in their hands"); f._set_way(2); f._choose(["glass", 60]); f._amount(90.0); r.go.call(0.3); ok(s.parts.servants.marks[c.id] == ["glass", 90], "or to keep something in it"); f._set_way(0); r.go.call(0.3); ok(s.parts.servants.marks.is_empty() and f.chests.is_empty(), "and to leave it alone"); w.hud.close()
	s.fac.remove(s.fac.all[b.id]); s.emit.call("bdel", [b.id, false], 0); _go(r, 3.0); ok(f._n == 0 and f.houses.is_empty(), "gone with their house: %d" % f._n)
