extends "res://tests/cockpit_test.gd"
## What the player sees of the scrolls in jars. Run by tests/client.gd, see client_test.gd for how a world is made.


func _lake(s: Sim) -> Vector2:
	for i in 6000:
		var q := Vector2(40, 200) + Vector2.from_angle(i * 2.4) * sqrt(i) * 5.0; if s.terrain.height(q.x, q.y) < s.terrain.level - 3.0: return q
	return Vector2.INF
## Nothing, then the first riddle as the host tells it, then a broken seal, and one the host will not have.
func test_scrolls_seen() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f = w.feature("scrolls"); s.parts.dev.still = true; r.go.call(1.0)
	ok(f.rows.is_empty() and f.there.is_empty() and f.page().is_empty() and f.aim(p.pos, Vector3.FORWARD).is_empty() and f.spots().is_empty(), "nothing for {}")
	w.hud.open("scrolls"); ok(w.hud.win != null, "its window is made all the same"); w.hud.close()
	s.level = Data.SCROLLS.rank; r.go.call(1.5); var c: Scrolls = s.parts.scrolls; ok(f.rows.size() == 1 and f.at and f.page() == ["scrolls", "Scrolls"], "the first riddle: %s" % [f.rows]); if not f.at: return
	var q: Vector2 = f.at[1]; var e: Dictionary = f.there.get(q, {}); ok(e and e.shut and e.node.position.distance_to(w.terrain.at(q)) < 0.01 and absf(angle_difference(e.node.rotation.y, f.at[2])) < 0.001, "the sealed jar, on the ground")
	ok(w.fac.keep_out.has(e.bare) and e.node.visible and f.round(q + Vector2(0.1, 0), 0.3).distance_to(q) > 0.7, "nothing is built there and nobody walks through it")
	ok(f.from() == Vector2.ZERO and f.spots().size() == 1 and f.spots()[0][1].contains("place of your landing"), "measured from the landing: %s" % [f.spots()])
	w.hud.open("scrolls"); var words: String = _words(w.hud.win); ok(words.contains(Riddles.verse(f.rows[0][0], f.rows[0][1])[0]) and words.contains("50 metres"), "the riddle on its page"); w.hud.close()
	w.hud.open("map"); ok(w.hud.win != null, "the map with its marks"); w.hud.close()
	f.show_on_map(); ok(w.hud.tab == "map" and w.hud.chart.at.distance_to(Vector2.ZERO) < 1.0, "the map at the landing"); w.hud.close()
	p.pos = w.terrain.at(q + Vector2(8, 0)); ok(f.aim(p.pos, Vector3.FORWARD).is_empty(), "not from far")
	p.pos = w.terrain.at(q + Vector2(1.5, 0)); var t: Dictionary = f.aim(p.pos, Vector3.FORWARD); ok(t.get("use") == "unseal" and t.text == "Break the seal", "offered near: %s" % [t])
	# the host has not heard where you stand: it says no, and the jar is shut again
	s.players[1].pos = w.terrain.at(q + Vector2(100, 0)); f.use(t); ok(not f.there[q].shut and f.aim(p.pos, Vector3.FORWARD).is_empty() and c.opened.is_empty(), "open at once")
	for i in 40: f.step(0.1)
	ok(f.there[q].shut and f.aim(p.pos, Vector3.FORWARD).get("use") == "unseal", "nothing heard: shut again")
	s.players[1].pos = p.pos; p._aim(); ok(p.target.get("use") == "unseal", "the player has it under the key: %s" % [p.target]); p.command("use")
	ok(c.opened.size() == 1 and f.rows.size() == 2 and f.there[q].shut == false and f.at[1] != q, "opened, and the next one waits: %s" % [f.at]); r.go.call(0.3)
	ok(f.there.size() == 2 and f.there[q].node.find_children("*", "MeshInstance3D", true, false).size() > 0 and not f.there[q].shut and f.spots().size() == 2, "the opened one stays: %s %s" % [f.there.keys(), f.spots()])
	w.hud.open("scrolls"); ok(_words(w.hud.win).contains("Found by Ada"), "and who found it"); w.hud.close()
## Under water, in the caverns, and the treasury.
func test_scrolls_seen_places() -> void:
	var r: Dictionary = await _rest(["Ada"]); var s: Sim = r.s; var w: World = r.w; var p: Player = r.p; var f = w.feature("scrolls"); var c: Scrolls = s.parts.scrolls; s.parts.dev.still = true; r.go.call(0.5)
	var q := _lake(s); ok(q.is_finite(), "a lake"); c.rows = [[Riddles.LAKE, 0, 0, 3, Vector2.ZERO, ""]]; c.at = [Riddles.LAKE, q, 0.0]; c.order = c.plan(); c._hold(); c._tell()
	ok(f.there.has(q) and f.there[q].node.position.y < s.terrain.level - 2.0, "on the bed")
	p.pos = w.terrain.at(q) + Vector3(0.5, 0.4, 0); p.swims = true; p.grounded = true; s.players[1].pos = p.pos; ok(not p.able(), "somebody swimming is not able")
	p._aim(); ok(p.target.get("use") == "unseal", "offered under water: %s" % [p.target]); p.command("use"); ok(c.opened.size() == 1 and f.there[q].shut == false, "and the key opens it there"); p.swims = false
	# a place in the caverns is only seen from below
	var deep := Data.across(Vector2(60, 90)); var rows: Array = [[Riddles.CAVERN, 0, 0, 3, Vector2.ZERO, ""]]; f.take({rows = rows, at = [Riddles.CAVERN, deep, 0.0]}); f.step(0.02)
	ok(f.there.keys() == [deep] and not f.there[deep].node.visible and not f._light.visible, "not seen from above")
	f.take({rows = rows, at = [Riddles.GRASS, Vector2(60, 90), 0.0]}); f.step(0.02); ok(f.there.keys() == [Vector2(60, 90)] and f.there[Vector2(60, 90)].node.visible, "and the one above is")
	ok(f._found().is_empty() and w.fac.keep_out.filter(func(k): return k.size() > 2 and k[2] in Scrolls.WHY).size() == 1, "what is gone holds no ground")
	# the treasury
	var at := Vector2(80, 60); rows = [[Riddles.TREASURY, 0, 2, 3, Vector2.ZERO, ""]]; f.take({rows = rows, at = [Riddles.TREASURY, at, 0.6]}); var e: Dictionary = f.there[at]; ok(e.stone != null and e.node.position.distance_to(w.terrain.at(at)) < 0.01, "the treasury with its stone")
	var shut: Vector3 = e.stone.position; p.pos = w.terrain.at(at + Vector2(0, -2.6).rotated(-0.6)); var t: Dictionary = f.aim(p.pos, Vector3.FORWARD); ok(t.get("use") == "unseal" and t.text == "Roll away the stone", "before the door: %s" % [t])
	s.players[1].pos = w.terrain.at(at + Vector2(100, 0)); f.use(t); for i in 40: f.step(0.1)
	ok(f.there[at].stone.position.distance_to(shut) < 0.01, "not heard: it has rolled back")
	f.take({rows = rows, opened = [[Riddles.TREASURY, at, 0.6]], open = true}); for i in 40: f.step(0.1)
	ok(f.there[at] == e and absf(e.stone.position.x - shut.x - f.GO) < 0.3 and f.aim(p.pos, Vector3.FORWARD).is_empty() and f.from() == Vector2.INF, "rolled aside: %s" % e.stone.position)
	w.hud.open("scrolls"); var words: String = _words(w.hud.win); ok(words.contains("The treasury lies open") and words.contains("A crown of pure gold") and words.contains(Data.BUILDINGS[Data.SCROLLS.relic].name), "what lay in it"); w.hud.close()
	f.take({}); ok(f.there.is_empty() and f.page().is_empty() and not w.fac.keep_out.any(func(k): return k.size() > 2 and k[2] in Scrolls.WHY), "and all gone")
	f.take({rows = rows, opened = [[Riddles.TREASURY, at, 0.6]], open = true}); ok(absf(f.there[at].stone.position.x - shut.x - f.GO) < 0.3, "who comes later finds it open")
## The crown of pure gold is shown to everybody and can be chosen by whoever opened the treasury.
func test_scrolls_seen_crown() -> void:
	var r: Dictionary = await _rest(["Ada"]); var w: World = r.w; var had: Dictionary = Settings.achievements.duplicate()
	Settings.achievements.erase("treasury"); w.hud.open("likeness"); var g: Likeness = w.hud.cur.glass; g.look = Look.plain(); g.go(Likeness.TABS.find("Crown"))
	var locked := func() -> Array: return g.body.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("locked") and not b.is_queued_for_deletion())
	var l: Array = locked.call(); ok(l.size() == 1 and l[0].tooltip_text.contains(Likeness.LOST) and not l[0].disabled, "shown, and says where it lies")
	if l: l[0].pressed.emit(); ok(g.look[Look.CROWN] == 0 and _words(g.body).contains(Likeness.LOST), "pressed: not chosen")
	g._choose(Look.CROWN, 7); ok(g.look[Look.CROWN] == 0, "not by any way")
	var seen := false; for i in 60: g._any(); seen = seen or g.look[Look.CROWN] == 7
	ok(not seen, "nor by surprise")
	g.look[Look.CROWN] = 7; g.go(g.tab); ok(locked.call().is_empty() and g.look[Look.CROWN] == 7, "who wears it keeps it")
	Settings.achievements["treasury"] = "now"
	g.look[Look.CROWN] = 0; g.go(g.tab); ok(locked.call().is_empty(), "no lock with the deed"); g._choose(Look.CROWN, 7); ok(g.look[Look.CROWN] == 7, "and it can be worn")
	Settings.achievements = had; w.hud.close()
