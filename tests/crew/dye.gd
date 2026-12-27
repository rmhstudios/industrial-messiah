extends CrewScene
## The host dyes the robe at a building and the guest sees it. Then the guest takes the colour from the host. In the end the host changes
## twelve times within a second: few of them travel, and the last is what the guest sees.

func _robe(b, id: int) -> Color: return Look.robe_of(Look.clean(World.mine() if id == b.w.my_id else b.w.looks.get(id)))
## The key as a hand holds it.
func _dye(b, at: Vector3) -> Color:
	await b.look_at(at); b.key(KEY_U, true); await b.wait(0.4); var f: Feature = b.w.feature("dye"); var c: Color = f.colour; b.ok(f.held and f.known, "a drop of %s" % c.to_html(false)); b.key(KEY_U, false); await b.wait(0.1); b.ok(not f.held and _robe(b, b.w.my_id) == c, "worn at once"); return c

func host(b) -> void:
	var spot := Factory.tile(b.w.player.pos) + Vector2i(-5, 0); while b.sim.fac.can_place("mast", spot): spot += Vector2i(0, 1)
	for k in Data.BUILDINGS.mast.cost: b.sim.storage[k] = 99
	b.sim.request(1, "build", ["mast", spot, 0])
	await b.until(func(): return b.w.fac.at(spot) != null, 5, "a mast"); await b.wait_mark("ready"); var m: Factory.B = b.w.fac.at(spot); var c: Color = await _dye(b, m.data.xf.origin + Vector3.UP * 1.2)
	b.ok(c != b.w.feature("dye").GROUND and c != b.w.feature("dye").SKY, "from the mast"); b.mark("dyed %s" % c.to_html(false)); await b.wait_mark("taken"); b.ok(_robe(b, b.friend()) == c, "the guest wears it too")
	for i in 12: b.w.wear(Look.dyed(World.mine(), Color.from_hsv(i / 12.0, 0.3, 0.9))); await b.wait(0.07)
	b.mark("last %s" % _robe(b, b.w.my_id).to_html(false)); await b.wait_mark("seen")
func guest(b) -> void:
	var g: int = b.friend(); var before := _robe(b, g); b.mark("ready"); await b.until(func(): return _robe(b, g) != before, 20, "the host in another colour"); var c := _robe(b, g)
	await b.until(func(): return b._marks.keys().any(func(k): return k.begins_with("dyed")), 1.0, "word from the host"); b.ok(b.heard("dyed %s" % c.to_html(false)), "the same colour here: %s" % c.to_html(false))
	var mine: Color = await _dye(b, b.w.ents.people[g].at + Vector3.UP * 1.1); b.ok(mine == c, "exactly the host's robe"); var n := [0]; var count := func(m: String, _d: Variant) -> void: if m == "look": n[0] += 1
	Net.message.connect(count); b.mark("taken"); await b.until(func(): return b._marks.keys().any(func(k): return k.begins_with("last")), 10, "the twelve"); await b.wait(1.0); Net.message.disconnect(count)
	b.ok(b.heard("last %s" % _robe(b, g).to_html(false)), "the twelfth stays: %s" % _robe(b, g).to_html(false)); b.ok(n[0] >= 1 and n[0] <= 4, "%d looks travelled" % n[0]); b.mark("seen")
