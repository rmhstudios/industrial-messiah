extends CrewScene
## The host offers at an altar, the guest parts a river with it. Both see it open, the host walks through, and when the waters return the host swims.

func _bank(w: World) -> Array:
	for i in 20000:
		var q := Vector2.from_angle(i * 2.39996) * (60.0 + sqrt(i) * 5.0); var yaw := i * 0.7; var l := Wonders.crossing(w.terrain, q, yaw); if not l or l[0].distance_to(l[1]) > 45.0: continue
		var m: Vector2 = (l[0] + l[1]) * 0.5; if w.garden.level - w.terrain.height(m.x, m.y) > 2.5: return [q, yaw, l]
	return []
func _open(b) -> bool: return b.w.feature("wonders").view.open == Data.WONDERS.waters.wide

func host(b) -> void:
	var s: Sim = b.sim; var w: World = b.w; var p: Player = w.player; s.level = maxi(s.level, 5); s.techs.wonders = true; for k in Data.ITEMS: s.storage[k] = 1000
	var at := Vector2i(9999, 0); for i in 900: var q := Vector2i(Vector2.from_angle(i * 2.4) * (6.0 + i * 0.05)); if s.fac.can_place("altar", q, 0) == "": at = q; break
	w.guess.act("build", ["altar", at, 0]); await b.until(func(): return w.fac.at(at) != null, 3, "the altar"); await b.put_at((w.fac.at(at) as Factory.B).center() + Vector2(0, 3.0)); await b.wait(0.5)
	w.hud.open("wonders"); await b.wait(0.5); await b.click_on("Offer"); await b.until(func(): return s.parts.wonders.ready.has("waters"), 4, "the offering"); w.hud.close(); b.mark("offered")
	var k := _bank(w); var l: Array = k[2]; await b.put_at(k[0]); await b.until(func(): return _open(b), 20, "the river to open"); b.mark("seen")
	var m: Vector2 = l[0].lerp(l[1], 0.5); b.key(KEY_SHIFT, true); await b.walk_to(w.terrain.at(m), 3.0, 14); b.key(KEY_SHIFT, false); b.ok(p.pos.y < w.garden.level - 1.5 and not p.swims and not w.depths.covers(p.pos + Vector3.UP), "in the midst of the sea on dry ground, %.1f m below it" % (w.garden.level - p.pos.y)); b.mark("within")
	await b.wait_mark("saw", 10); s.parts.wonders.on.waters.t = 0.5; await b.until(func(): return p.swims, 6, "the waters to return"); b.ok(w.road.is_empty(), "no road any more")

func guest(b) -> void:
	var w: World = b.w; var p: Player = w.player; var f = w.feature("wonders"); await b.wait_mark("offered", 40); await b.until(func(): return "waters" in f.ready_, 3, "word of it"); var k := _bank(w); await b.put_at(k[0]); p.yaw = k[1]; await b.wait(1.0); p.yaw = k[1]; await b.until(func(): return p.target.get("use", "") == "part", 4, "the words on the bank")
	b.press(KEY_E); await b.wait(0.1); b.ok(f.on_.has("waters"), "at once, whatever the line is like"); await b.until(func(): return _open(b), 5, "the river to open"); await b.wait_mark("seen", 10); await b.wait_mark("within", 30); var q: Dictionary = w.ents.people[b.friend()]
	await b.wait(0.4); b.ok(q.at.y < w.garden.level - 1.5 and q.act != Figures.SWIM, "the friend walks down there"); b.mark("saw"); await b.until(func(): return w.road.is_empty(), 8, "it to close"); await b.until(func(): return q.act == Figures.SWIM, 5, "the friend to swim"); b.ok("waters" in f.spent, "called for today")
