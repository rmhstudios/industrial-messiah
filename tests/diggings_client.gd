extends "res://tests/cockpit_test.gd"
## What the player sees of the manna works. Run by tests/client.gd, see client_test.gd for how a world is made.

## They stand, turn, keep you out, lie broken and smoke, and are gone with the stronghold.
func test_works_seen() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var f = w.feature("diggings"); s.raid_t = 100.0; s.parts.dev.still = true; r.go.call(1.5)
	var d: Diggings = s.parts.diggings; var q: Dictionary = d.list[0].q; ok(f.works.size() == 7 and f.works.keys() == Data.DIGGINGS.fields, "made before anybody sees one"); ok(f.at.keys() == [1, 2, 3] and f.works[1].root.visible and not f.works[4].root.visible, "those of held rocks: %s" % [f.at])
	var e: Dictionary = f.works[1]; ok(e.whole.visible and not e.broken.visible and not e.smoke.emitting and e.root.position.distance_to(w.terrain.at(q.at)) < 0.01 and is_equal_approx(e.root.rotation.y, wrapf(q.yaw, -PI, PI)), "whole, where it is")
	var wheel := MeshInstance3D.new(); wheel.mesh = BoxMesh.new(); e.whole.add_child(wheel); e.wheel = [wheel, Transform3D.IDENTITY, Vector3.ZERO, Vector3.RIGHT]
	r.p.pos = w.terrain.at(q.at + Vector2(0, 20)); r.go.call(0.5); ok(not wheel.transform.is_equal_approx(Transform3D.IDENTITY), "the wheel turns")
	var mid: Vector2 = q.at + Vector2(0, -1.4).rotated(-q.yaw); ok(f.round(mid + Vector2(0.1, 0), 0.3).distance_to(mid) > 2.6, "one walks round it"); ok(f.round(q.at + Vector2(30, 0), 0.3) == q.at + Vector2(30, 0), "and nowhere else")
	ok(w.ents.view.values().all(func(o): return o.sub != "works" or o.fig < 0 and o.node == null), "the raiders' feature draws nothing of it")
	var things: Array = w.ents.view.values().filter(func(o): return o.sub == "works"); ok(things.size() == 1 and w.hud.quiet() == w.ents.view.values().all(func(o): return o.kind != "enemy" or o.sub == "works"), "and it is no enemy near")
	if things:
		var o: Dictionary = things[0]; var had: float = o.hp; ok(not w.ents.wound(o, 1e9) and w.ents.view.has(o.id) and o.hp == had, "only the host says when it breaks")
	s.hurt_enemy(s.ents[d.list[0].id], 1e9, 1); r.go.call(1.2)
	ok(f.at[1][0] == 1 and not e.whole.visible and e.broken.visible and e.smoke.emitting and f.round(mid, 0.3) == mid, "broken: smoke, and one walks over it"); var was := wheel.transform; r.go.call(0.3); ok(wheel.transform == was, "and it turns no more")
	s.parts.strongholds.list[4].broken = true; r.go.call(1.5); ok(not f.at.has(1) and not e.root.visible and not e.smoke.emitting and f.works[2].root.visible, "gone with the stronghold")
