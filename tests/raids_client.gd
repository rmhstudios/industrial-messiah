extends "res://tests/cockpit_test.gd"
## What the player sees of leaders, shields, tolls and allies. Run by tests/client.gd, see client_test.gd for how a world is made.

## The banner and the shields follow who carries them, in the colour of the house, and are gone with them.
func test_raid_seen() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var f = w.feature("raids"); s.raid_t = 1e9; s.raids_won = 1; s.level = 8; s.parts.dev.still = true; var at: Vector2 = r.p.p2(); r.go.call(0.2); ok(f.flag.n == 0 and f.cover.n == 0 and f.pennon.n == 0, "nothing to see")
	var chief := s.spawn("enemy", at + Vector2(6, 0), "chief2"); var c := s.spawn("enemy", at + Vector2(9, 3), "cover"); var g := s.spawn("guard", at + Vector2(-6, 0)); for e: Sim.Ent in [chief, c, g]: e.house = 2; e.maxhp = 100.0; e.hp = 100.0; e.state = "walk"
	g.house = 3; g.band = 7; s.raid = {house = 2, state = "fight", t = 1e9, band = 7, n = 1, style = "plain", ang = 0.0, budget = 1.0, lost = 0, helped = 3}; r.go.call(0.6)
	ok(f.flag.n == 1 and f.flag.house == 2 and f.cover.n == 1 and f.pennon.n == 1 and f.pennon.house == 3, "a banner, a shield, a friend")
	var x: Vector3 = f._stand(w.ents.view[c.id]).origin; ok(Vector2(x.x, x.z).distance_to(c.pos) < 0.6 and absf(x.y - w.terrain.height(x.x, x.z)) < 0.01, "on the ground, where it stands"); ok(w.ents.view[c.id].fig < 0 and w.ents.view[chief.id].fig >= 0, "nobody inside the shield"); var tint := func(m: Node3D) -> Color: return m.dyed[0].get_shader_parameter("tint")
	ok(tint.call(f.flag) == Data.HOUSES[2].color.lightened(0.12) and tint.call(f.pennon) == Data.HOUSES[3].color.lightened(0.12), "each in its own colour"); ok(Mats.slot("house", 25).get_shader_parameter("tint") != tint.call(f.flag), "and the cloth of camps stays as it is")
	s.ents.clear(); r.go.call(0.6); ok(f.flag.n == 0 and f.cover.n == 0 and f.pennon.n == 0 and f.cover.mm.all(func(q): return q[0].visible_instance_count == 0), "gone with them")
## Lamps near whoever is hunted burn low, others do not, and all of them come back.
func test_raid_lamps() -> void:
	var r: Dictionary = await _rest(["Ada"]); var w: World = r.w; var f = w.feature("raids"); w.builds.lamps = []; for i in 2: var l := OmniLight3D.new(); w.builds.add_child(l); l.position = Vector3(100 + i * 100, 2, 0); l.light_energy = 2.0; w.builds.lamps.append({l = l, id = -1, k = 1.0})
	var step := func() -> void:
		for q in w.builds.lamps: q.l.visible = true; q.l.light_energy = 2.0
		f.step(0.1)
	f.state({low = [Vector2(105, 3)]}); for i in 40: step.call()
	ok(w.builds.lamps[0].l.light_energy < 0.6 and w.builds.lamps[1].l.light_energy == 2.0, "low there only: %.2f" % w.builds.lamps[0].l.light_energy); f.state({}); step.call(); ok(w.builds.lamps[0].l.light_energy < 1.0, "not at once"); for i in 20: step.call()
	ok(w.builds.lamps[0].l.light_energy == 2.0, "as before")
## Nothing on screen tells of an ambush, and the toll can be paid on the plate.
func test_raid_told() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var votes = w.feature("votes"); s.raid_t = 1e9; s.raids_won = 1; s.level = 8; s.clock = 0.85; s.start_raid(1); r.go.call(1.2); ok(s.raid.house == 1 and w.st.raid.is_empty() and not w.hud.rank.text.contains("Gihon") and not Discord.doing(w, {work = "", left = 0.0, open = 0.0, still = 0.0})[0].contains("Gihon"), "no word of it: %s" % w.hud.rank.text)
	s._end_raid(false); s.parts.votes.drop("goat"); s.credits = 1e9; r.go.call(6.0); s.start_raid(2); r.go.call(1.2); ok(votes.asks() and votes._title.text.contains("House of Pison asketh"), "asked: %s" % votes._title.text); ok(w.hud.rank.text.begins_with("House of Pison arrives in 10"), "and how long it is: %s" % w.hud.rank.text)
	r.key.call(KEY_1, true); r.key.call(KEY_1, false); r.go.call(0.8); ok(s.raid.is_empty() and s.credits < 1e9 and w.st.raid.is_empty(), "paid with a key")
