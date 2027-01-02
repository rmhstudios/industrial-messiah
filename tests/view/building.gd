extends "res://tests/view_spec.gd"
## Building by hand: the trowel, copying, moving, taking back and what is drawn while you aim.

## A lamp takes the place of a tile of track, and leaves it there again: both at once, and back as it was if the host will not have it.
func test_guess_lamp() -> void:
	var w := world(true); await frames(2); var g := w.guess; var sim: Sim = Net.sim; var at := Vector2i(40, 40); var count := 0; for x in range(36, 45): count += 1; w.placed([4700 + count, "track", Vector2i(x, 40), 0, 60.0, "", ""], true)
	var id: int = w.fac.at(at).id; var stock: Dictionary = w.st.storage.duplicate(); var split := func() -> bool: return w.fac.rails.block(39, 40) != w.fac.rails.block(41, 40)
	Net.sim = null; g._put(5, "beacon", at, 0); var b: Factory.B = w.fac.at(at); ok(b.type == "beacon" and b.id >= Guess.TEMP and split.call() and w.builds.posts.has(b.id), "it stands at once"); ok(stock.wire - w.st.storage.wire == Data.BUILDINGS.beacon.cost.wire, "and is paid for")
	g.caught_up(4); ok(w.fac.at(at) == b, "not answered yet"); g.caught_up(5); b = w.fac.at(at); ok(b != null and b.type == "track" and b.id == id and not split.call() and w.builds.posts.is_empty(), "refused: the track is back, %s" % [b.id if b else 0])
	g._put(6, "beacon", at, 0); w.on_message("badd", [4800, "beacon", at, 0, 60.0, "", ""]); g.caught_up(6); b = w.fac.at(at); ok(b.type == "beacon" and b.id == 4800 and not w.fac.all.has(id) and w.fac.count.beacon == 1 and w.fac.count.track == count - 1, "granted: one lamp")
	g._gone(7, b); b = w.fac.at(at); ok(b != null and b.type == "track" and b.id >= Guess.TEMP and not split.call() and w.builds.posts.is_empty(), "taken down: track at once"); w.on_message("bdel", [4800, false]); w.on_message("badd", [4801, "track", at, 0, 60.0, "", ""]); g.caught_up(7); ok(w.fac.at(at).id == 4801 and w.fac.count.track == count and w.fac.count.beacon == 0, "and it is the host's")
	g._put(8, "beacon", at, 0); w.on_message("bdel", [4801, true]); g.caught_up(8); ok(w.fac.at(at) == null, "what was broken meanwhile does not come back")
	g._put(9, "beacon", Vector2i(38, 40), 0); g._cancel(w.fac.at(Vector2i(38, 40))); ok(w.fac.at(Vector2i(38, 40)).type == "track", "taken down before the host knew of it"); Net.sim = sim; leave(w)
## What is drawn in red across other streams is not laid: it would turn or replace them.
func test_red_stream() -> void:
	var w := world(); await frames(3); var s := Net.sim; var p := w.player; s.storage.plate = 500; s.raid_t = 1e9; s.storm_t = 1e9; w.set_process(false); var o := Factory.tile(p.pos) + Vector2i(4, 4)
	for y in 3: Net.send("build", ["belt1", o + Vector2i(2, y - 1), 1])
	await frames(3); var across: Factory.B = s.fac.at(o + Vector2i(2, 0)); ok(across != null and across.rot == 1 and w.fac.at(across.pos) != null, "a stream runs across"); if across == null: leave(w); return
	var draw := func(row: int) -> void: p.builder.build = "belt1"; p.builder.drag = o; p.builder.cursor = w.terrain.at(Vector2(o) * 2.0); p.builder.path = range(5).map(func(x): return [o + Vector2i(x, row), 0]); p.deeds.release()
	var count := s.fac.all.size(); draw.call(0); await frames(3); ok(across.rot == 1 and s.fac.at(across.pos) == across and s.fac.all.size() == count and w.fac.at(across.pos).rot == 1, "nothing turns and nothing is laid: %d of %d" % [s.fac.all.size(), count])
	ok(w.hud.toasts.get_child_count() > 0 and p.builder.drag.x == 9999 and p.builder.path.is_empty(), "it says why, and the next one can be drawn")
	draw.call(4); await frames(3); ok(s.fac.all.size() == count + 5, "where nothing is in the way it lies: %d" % s.fac.all.size())
	# whoever starts on a stream turns that tile: one that ended beside a machine has turned into it, and has to lead on from there
	p.builder.build = "belt1"; p.builder.path = [[o + Vector2i(2, 0), 0], [o + Vector2i(3, 0), 0]]; p.builder.drag = o; p.builder.cursor = w.terrain.at(Vector2(o) * 2.0); ok(p.line.blocked() != "" and p.line.blocked(false) == "", "a warning, no more"); p.deeds.release(); await frames(3); ok(across.rot == 0 and s.fac.at(o + Vector2i(3, 0)) != null, "the line leads on from there"); count = s.fac.all.size()
	p.builder.path = range(4).map(func(y): return [o + Vector2i(3, y - 3), 1]); p.builder.drag = o; p.deeds.release(); await frames(3); ok(s.fac.at(o + Vector2i(3, 0)).rot == 0 and s.fac.all.size() == count, "but not into it from the side"); p.builder.set_build(""); leave(w)
## The same once burrows are learned: the line goes under, and says so before you let go.
func test_dive_drawn() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var o := Vector2i(38, 37); w.feature("trowel").chosen.clear()
	for y in 3: s.request(1, "build", ["belt1", o + Vector2i(3, y - 1), 1])
	await frames(2); var at := func(x: int) -> Vector3: return w.terrain.at((Vector2(o + Vector2i(x, 0)) + Vector2(0.5, 0.5)) * Data.TILE)
	p.builder.set_build("belt1"); await aim.call(at.call(0)); p.deeds.press(); ok(p.builder.drag == o, "it begins: %s" % p.builder.drag); await aim.call(at.call(6)); ok(p.builder.path.size() == 6 and p.builder.under == [[o + Vector2i(3, 0), 0]] and p.builder.why == "", "under the stream: %s %s" % [p.builder.path, p.builder.why])
	ok(p.ghosts.pieces.slice(0, 6).map(func(g): return g.get_meta("shape")) == ["belt1", "belt1", "tunnel", "tunnel", "belt1", "belt1"] and p.ghosts.arrows_below.multimesh.visible_instance_count == 1, "both ends are seen, and the way below")
	ok(absf(p.ghosts.pieces[3].position.x - at.call(4).x) < 0.01, "where they will stand"); var cost: Dictionary = w.feature("trowel").line_cost("belt1", p.builder.path); ok(cost == {plate = 4 + 12, gear = 2}, "with their price: %s" % cost)
	var sim: Sim = Net.sim; Net.sim = null; p.deeds.release(); ok(w.fac.at(o + Vector2i(2, 0)).type == "tunnel" and w.fac.at(o + Vector2i(4, 0)).type == "tunnel" and w.fac.at(o + Vector2i(3, 0)).rot == 1, "it lies at once"); Net.sim = sim
	await frames(2); ok(p.builder.under.is_empty() and p.ghosts.arrows_below.multimesh.visible_instance_count == 0, "let go"); w.guess.caught_up(1 << 40); ok(w.fac.at(o + Vector2i(2, 0)) == null, "the host has not heard of it")
	await aim.call(at.call(0)); p.deeds.press(); await aim.call(at.call(6)); p.deeds.release(); await frames(2); ok(s.fac.count.get("tunnel", 0) == 2 and s.fac.at(o + Vector2i(6, 0)) != null and w.fac.at(o + Vector2i(4, 0)).type == "tunnel", "it lies at the host's")
	s.request(1, "undo", []); s.techs.erase("sorting"); w.st.techs = w.st.techs.filter(func(t): return String(t) != "sorting"); await aim.call(at.call(0)); p.deeds.press(); await aim.call(at.call(6)); ok(p.builder.why == "Another stream is in the way" and p.builder.under.is_empty(), "not before that is learned: %s" % p.builder.why); p.builder.set_build(""); leave(w)

# ---------------------------------------------------------------- the keeps, as seen. What the host says is made up here, the rules have tests of their own
func test_keep_view() -> void:
	var w := world(true); await frames(2); var f = w.feature("keep"); Net.set_process(false); var v: KeepView = f.props("og")
	f.state({})   # with the rules in, the host has already said which stand
	ok(f.keeps.size() == 4 and not v.visible and v.lamps.size() > 20, "built, and hidden until the host says that they stand")
	var say := func(flags: int, awake := 0, cleared := 0, caskets := 0) -> void: f.state({k = [[0, flags, awake, cleared, caskets, 20, 0]]})
	var veins := func() -> Array: return w.get_children().filter(func(count): return count.get_class() == "Node3D" and w.terrain.ores.any(func(o): return Keeps.here(w.terrain, o.pos) == "og" and Vector2(count.position.x, count.position.z) == o.pos))
	say.call(1); ok(veins.call().size() > 0 and veins.call().all(func(count): return not count.visible), "the ore under it is put away: %d veins" % veins.call().size())
	ok(v.visible and not v.leaf_open() and not f.props("agag").visible, "one stands, its inner gate shut")
	say.call(1 | 4); v.step(2.0, 1.0, 10.0); ok(v._now.bar1 == 1.0 and v._now.bar0 == 0.0 and not v.leaf_open(), "the upper bar fell, and it alone")   # without a screen no MultiMesh says where its pieces are
	say.call(1 | 6 | 16, 0, 1 << 1, 0); for i in 20: v.step(0.2, 1.0, 10.0)
	ok(v.leaf_open() and v._now.leaf == 1.0, "both bars off, the leaves are in the ground"); say.call(1 | 6 | 8); ok(not v.leaf_open(), "and shut behind whoever fights")
	var at := func(p: Vector2) -> void: var q: Vector3 = v.world_at(p, 0.1); w.player.pos = q
	var toward := func(p: Vector2) -> Dictionary: var d: Vector3 = v.world_at(p) - w.player.pos; return f.aim(w.player.pos + Vector3.UP * 1.6, d.normalized())
	var angel: Vector2 = Keeps.pairs("og", "a")[0][0]; say.call(1); at.call(angel + Vector2(0, -2.0)); ok(toward.call(angel).get("use") == "bond", "the angel: %s" % [toward.call(angel)])
	var c: Vector2i = Keeps.all("og", "c")[0]; var spot := Keeps.spot(c.x, c.y); var room: int = f._chamber("og", c); at.call(spot + Vector2(1.6, 0)); var t: Dictionary = toward.call(spot); ok(room > 0 and t.get("use") == "casket" and t.n == room, "a casket, in chamber %d: %s" % [room, t])
	say.call(1, 0, 0, 1 << room); for i in 8: v.step(0.2, 1.0, 10.0)
	ok(toward.call(spot).is_empty() and v._now.lid0 == 1.0, "opened, it stays open")
	var altar: Vector2 = Keeps.pairs("og", "A")[0][0]; at.call(altar + Vector2(-2.0, 0)); say.call(1); ok(toward.call(altar).is_empty(), "the altar says nothing while he lives"); f.state({k = [[0, 1 | 32, 0, 0, 0, 0, 3]]}); t = toward.call(altar); ok(t.get("use") == "altar", "and does after: %s" % [t])
	f.use(t); await frames(3); var buttons: Array = w.hud.win.find_children("*", "Button", true, false).map(func(b): return b.text); ok(buttons.any(func(x): return x.begins_with("Call him back")) and "Let it fall" in buttons and "Let it stand" in buttons, "what it offers: %s" % [buttons]); w.hud.close()
	f.state({k = [[0, 32, 0, 0, 0, 0, 3]]}); for i in 30: v.step(0.2, 1.0, 10.0)
	ok(v.visible and v.down and v._rest.all(func(q): return not q[0].visible) and v.near.get_children().any(func(i): return i.visible), "the wall is down flat, the court and the altar stay")
	say.call(1); for i in 30: v.step(0.2, 1.0, 10.0)
	ok(not v.down and v._rest.all(func(q): return q[0].visible and q[0].transform.is_equal_approx(Transform3D.IDENTITY)), "and stands again")
	# the light of it: fourteen lamps at most, six with shadows, and none that pop
	w.player.camera_owned = false; w.player.cam.global_position = v.world_at(Vector2(-6, 0), 2.0); for i in 20: f.step(0.1)
	for q: Array in f._slots: q[1] = []; q[2] = 0.0
	f._lamp_t = 0.0; f.step(0.05); var lit: Array = f._slots.filter(func(q): return q[0].visible); ok(lit.size() <= 14 and lit.size() > 6 and lit.all(func(q): return q[2] < 0.3) and f._slots.filter(func(q): return q[0].shadow_enabled).size() <= 6, "%d lamps, faint at first" % lit.size())
	var hall := Keeps.spot(27, 12); w.player.cam.global_position = v.world_at(hall, 1.7); for i in 12: f.step(0.05)
	ok(w.sky.under == 1.0 and w.sky.env.ambient_light_sky_contribution == 0.0, "under a roof the sky gives nothing"); w.player.cam.global_position = v.world_at(Vector2.ZERO, 1.7); for i in 12: f.step(0.05)
	ok(w.sky.under == 0.0 and w.sky.env.ambient_light_sky_contribution == 1.0, "and in the court all again")
	var took := Time.get_ticks_usec(); for i in 200: f.step(1.0 / 60.0)
	print("  keep: %.3f ms a frame" % ((Time.get_ticks_usec() - took) / 200000.0))
	var a: KeepView = f.props("agag"); f.state({k = [[1, 1, 0, 0, 0, 20, 0]]}); a.veil(0, "cut"); ok(a._veil[0] == 1, "a veil cut"); a.veil(1, "burn"); for i in 20: a.step(0.1, 1.0 + i * 0.1, 10.0)
	ok(a._burns.is_empty() and a._veil[1] == 2 and not v.visible, "and one burnt, and the keep the host no longer names is gone")
	f.state({}); ok(not a.visible and veins.call().all(func(count): return count.visible), "none of them, and the ore is there"); Net.set_process(true); leave(w)
## Pointing sees no further than the walls of a keep.
func test_keep_sight() -> void:
	var w := world(true); await frames(2); var t: Terrain = w.terrain; var f = w.feature("beckon"); t.level_keep("og"); var k := KeepWalls.raise(t, "og")   # in a quiet world its walls are down
	var from := k.world(Vector3(-35.0, 1.6, -7.0)); var to := k.world(Vector3(-27.0, 1.6, -7.0)); ok(not f.sees(from, to), "not through the outer wall")
	ok(f.sees(from, from + Vector3.UP * 3.0), "beside it one sees")
	var d := (to - from).normalized(); var s: Array = f._blocked(from, d, 8.0); ok(s[0] < 4.0, "the mark stops at the wall, after %.1f m" % s[0])
	KeepWalls.fall(t, "og"); ok(f.sees(from, to), "and a fallen one hides nothing"); leave(w)

# ---------------------------------------------------------------- the trowel
func test_trowel_raise() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]; var look: Callable = h[4]; var put: Callable = h[5]
	var smelter: Factory.B = await put.call("smelter", Vector2i(43, 39)); ok(smelter != null, "a fire stands")
	p.deeds.command("trowel"); ok(f.out and f.busy() and p.tools.extra == Figures.LAMP and p.gamepad.pad_mode() == "trowel", "in hand"); ok(Pad.MAP.more.start == "trowel", "View and Menu"); p.gamepad.pad_do("trowel", true); ok(not f.out, "the same button puts it away"); p.gamepad.pad_do("trowel", true); await look.call(smelter); ok(f.here == smelter and p.target.is_empty(), "what you look at: %s" % [f.here])
	var c: Dictionary = f.card(); ok(c.name == Data.BUILDINGS.smelter.name and c.tier == 2 and c.says == Tiers.says("smelter", 2) and c.pay == Tiers.step("smelter", 1, 2), "the card: %s" % [c]); ok(f.hint().contains("{swap}"), "and the line below")
	# nothing waits for the line
	var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null; p.deeds.press(); p.deeds.release()
	var step := Tiers.step("smelter", 1, 2); var k: String = step.keys()[0]; ok(smelter.tier == 2 and w.st.storage[k] == had[k] - step[k], "raised and paid at once: %d, %d of %d" % [smelter.tier, w.st.storage[k], had[k]])
	w.on_message("raised", [[[smelter.id, 2]], w.my_id, Net.sent]); ok(smelter.tier == 2 and w.st.storage[k] == had[k] - step[k], "the host says the same")
	s.fac.refit(s.fac.all[smelter.id], 2); w.guess.caught_up(Net.sent)
	# refused: all of it is back
	await look.call(smelter); had = w.st.storage.duplicate(); p.deeds.press(); p.deeds.release(); ok(smelter.tier == 3, "the next one: %d" % smelter.tier); w.on_message("raised", [[], w.my_id, Net.sent]); ok(smelter.tier == 2 and w.st.storage == had and w.guess.spent.is_empty(), "taken back: %d" % smelter.tier)
	p.deeds.press(); p.deeds.release(); w.guess.caught_up(Net.sent); ok(smelter.tier == 2 and f._asked.is_empty(), "never answered: taken back as well"); Net.sim = sim
	# with the host here it is paid once
	await seconds(0.7); await look.call(smelter); had = s.storage.duplicate(); p.deeds.press(); p.deeds.release(); ok(smelter.tier == 3 and s.fac.all[smelter.id].tier == 3 and had.goldwork - s.storage.goldwork == Tiers.step("smelter", 2, 3).goldwork, "once: %d" % (had.goldwork - s.storage.goldwork))
	p.deeds.command("remove"); ok(not f.out and p.builder.removing and p.tools.extra == 0, "taking down puts it away"); p.deeds.command("trowel"); ok(f.out and not p.builder.removing, "and back"); p.deeds.raise_guard(true); ok(not f.out and not p.rmb, "the other button too"); leave(w)
func test_trowel_draw() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var f = h[3]; var look: Callable = h[4]; var put: Callable = h[5]
	var row := []; for i in 5: row.append(await put.call("belt1", Vector2i(38 + i, 43), 1))
	var other: Factory.B = await put.call("smelter", Vector2i(44, 39))
	p.deeds.command("trowel"); await look.call(row[0]); ok(f.here == row[0], "a stream: %s" % [f.here]); await seconds(0.3)
	var had: Dictionary = w.st.storage.duplicate(); var step := Tiers.step("belt1", 1, 2); var sim: Sim = Net.sim; Net.sim = null; p.deeds.press(); await look.call(row[4]); await look.call(other)
	ok(f.marked.size() == 5 and f.card().note == "5 marked", "all that was drawn over, and no fire among them: %s" % [f.marked.size()]); for k in step: ok(f.card().pay[k] == step[k] * 5, "the price of all: %s" % [f.card().pay])
	var k0: String = step.keys()[0]; w.st.storage[k0] = step[k0] * 3; ok(f.card().note == "3 of 5 can be paid for", "%s" % f.card().note); w.st.storage[k0] = had[k0]
	p.deeds.release(); ok(row.all(func(b): return b.type == "belt2"), "raised: %s" % [row.map(func(b): return b.type)]); for k in step: ok(had[k] - w.st.storage[k] == step[k] * 5, "paid: %d of %s" % [had[k] - w.st.storage[k], k])
	w.on_message("raised", [[[row[0].id, 2], [row[1].id, 2]], w.my_id, Net.sent]); ok(row.map(func(b): return b.type) == ["belt2", "belt2", "belt1", "belt1", "belt1"], "the host did two: %s" % [row.map(func(b): return b.type)]); for k in step: ok(had[k] - w.st.storage[k] == step[k] * 2, "two are paid: %d" % (had[k] - w.st.storage[k]))
	Net.sim = sim; leave(w)
func test_trowel_cycle() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var f = h[3]; var look: Callable = h[4]; var put: Callable = h[5]
	var eye: Factory.B = await put.call("turret", Vector2i(42, 40)); p.deeds.command("trowel"); await look.call(eye); ok(f.here == eye and f.card().tier == 2, "the next step first")
	ok(f.options("turret", 1) == [2, 3, 4] and f.options("turret", 2) == [3, 4, 1] and f.options("turret", 3) == [0, 1, 2, 4], "%s %s %s" % [f.options("turret", 1), f.options("turret", 2), f.options("turret", 3)])
	var seen := []; for i in 3: p.deeds.command("swap"); seen.append(f.card().tier)
	ok(seen == [3, 4, 2] and f.to == 0 and p.weapon == 0, "Q goes through all and round: %s" % [seen])
	w.st.techs = w.st.techs.filter(func(t): return String(t) != "watch2"); ok(f.options("turret", 1) == [2], "only what is known, and the next one: %s" % [f.options("turret", 1)]); var had: Dictionary = w.st.storage.duplicate(); p.deeds.press(); p.deeds.release(); ok(eye.tier == 1 and w.st.storage == had and f.refusal() != "", "nothing not learned: %s" % f.refusal()); leave(w)
func test_trowel_build() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var f = h[3]
	f.chosen.clear(); p.builder.set_build("smelter"); ok(p.gamepad.pad_mode() == "plan" and f.build_tier("smelter") == 1 and f.build_cost("smelter") == w.build_cost("smelter"), "the first one, unless you ask")
	p.deeds.command("swap"); ok(f.build_tier("smelter") == 2 and f.build_cost("smelter") == Tiers.price("smelter", 2), "Q: %d" % f.build_tier("smelter")); p.builder.set_build("belt1"); ok(p.gamepad.pad_mode() == "place" and f.more("belt1").is_empty(), "streams are three things"); p.builder.set_build("smelter"); ok(f.build_tier("smelter") == 2 and f.card().tier == 2, "remembered")
	var at := Vector2i(43, 39); for i in 12: var d := w.terrain.at((Vector2(at) + Vector2.ONE) * 2.0) - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)
	ok(p.builder.why == "" and p.builder.path.size() == 1, "a plan: %s %s" % [p.builder.why, p.builder.path]); at = p.builder.path[0][0]
	var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null; p.deeds.press(); p.deeds.release(); var b: Factory.B = w.fac.at(at)
	ok(b != null and b.tier == 2, "at once, and higher"); for k in Tiers.price("smelter", 2): ok(had[k] - w.st.storage[k] == Tiers.price("smelter", 2)[k], "at its price: %d of %s" % [had[k] - w.st.storage[k], k])
	w.guess.caught_up(Net.sent); ok(w.fac.at(at) == null and w.guess.spent.is_empty(), "refused: gone again"); Net.sim = sim; await frames(3)
	had = s.storage.duplicate(); p.deeds.press(); p.deeds.release(); b = s.fac.at(at); ok(b != null and b.tier == 2 and w.fac.at(at).tier == 2, "the host builds it"); for k in Tiers.price("smelter", 2): ok(had[k] - s.storage[k] == Tiers.price("smelter", 2)[k], "for the same: %d of %s" % [had[k] - s.storage[k], k])
	had = s.storage.duplicate(); for bad in [99, "2", 0, -1, 2.0]: s.request(1, "build", ["smelter", at + Vector2i(0, 4), 0, bad])
	s.request(1, "build", ["belt1", at + Vector2i(0, 4), 0, 2]); s.gifts.smelter = 1; s.request(1, "build", ["smelter", at + Vector2i(0, 4), 0, 2]); s.gifts.erase("smelter"); s.techs.erase("works2"); s.request(1, "build", ["smelter", at + Vector2i(0, 4), 0, 2]); s.techs.works2 = true; ok(s.fac.at(at + Vector2i(0, 4)) == null and s.storage == had, "nothing that may not be")
	s.request(1, "line", ["wall", [[at + Vector2i(0, 6), 0], [at + Vector2i(1, 6), 0]], 3]); ok(s.fac.at(at + Vector2i(1, 6)).tier == 3 and had.goldwork - s.storage.goldwork == 2 * Tiers.price("wall", 3).goldwork, "a line of them")
	# the window of a machine
	p.builder.set_build(""); await frames(2); b = w.fac.at(at); w.hud.open_machine(b); await frames(3); var press := func(t: String) -> bool:
		for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == t and not q.disabled: q.pressed.emit(); return true
		return false
	ok(w.hud.win.find_children("*", "Control", true, false).any(func(q): return q is UI.Pips), "pips beside its name"); ok(press.call("Raise to III") and b.tier == 3 and s.fac.all[b.id].tier == 3, "one button: %d" % b.tier); await frames(3); ok(press.call("Raise to IV") and b.tier == 4, "and the next"); w.hud.close()
	f.chosen.clear(); leave(w)
## Held ground: the camp stands, the ghost says whose ground it is, {use} held at the banner cuts it, and spoils are walked up.
func test_strongholds() -> void:
	var w := world(true); await frames(2); var s: Sim = Net.sim; var f = w.feature("strongholds"); var part = s.parts.strongholds; var p: Player = w.player; s.raid_t = 0.0   # over `never`, nobody would hold anything
	var pump := func(k: int) -> void: for i in k: Net._process(0.05); if i % 4 == 0: await get_tree().process_frame
	await pump.call(30); ok(f.camps.size() == part.list.size() and f.camps.size() >= 7, "every held place stands: %d" % f.camps.size()); if f.camps.is_empty(): leave(w); return
	var stand := Node3D.new(); w.feature("watchmen").warm(stand); stand.free(); for i in 12: w.figs.parts_of(Look.any(100 + i), PackedInt32Array())
	ok(w.figs.dressed(), "no watchman has anything still to be read")
	var c: Dictionary = f.camps[0]; var at := Vector2(c.at.x, c.at.z); var tile := Vector2i(((at + Vector2(14, 0)) / Data.TILE).floor()); ok(w.fac.can_place("miner", tile) == "Squatters hold this ground", "the ghost says why: '%s'" % w.fac.can_place("miner", tile))
	var hold: Dictionary = f.camps[4]; ok(w.fac.holder(Vector2(hold.at.x - 20.0, hold.at.z)).ends_with("holds this ground"), "a house too"); ok(hold.things.size() == 2 and c.things.size() > 3, "of a house only the banner, of squatters the camp")
	ok(f.round(at, 0.4).distance_to(at) > 0.6, "the banner is walked around")
	await pump.call(8); var tent: Array = c.things.filter(func(m): return m[0].begins_with("tent"))[0]; var mid: Vector3 = (tent[1] as Transform3D).origin + Vector3.UP * 0.8; var side: Vector3 = (tent[1] as Transform3D).basis.x
	ok(p.solid.reach(mid + side * 6.0, -side, 12.0) < 6.0, "the camera stops before a tent: %.1f" % p.solid.reach(mid + side * 6.0, -side, 12.0))
	p.pos = w.terrain.at(at + Vector2(2.0, 0)); s.players[1].pos = p.pos; var o: Vector3 = p.pos + Vector3.UP * 1.6; var dir: Vector3 = (c.at + Vector3.UP * 1.6 - o).normalized()
	f._seen.clear(); var t: Dictionary = f.aim(o, dir); ok(t.get("use", "x") == "" and t.text.contains("still hold"), "while some live: %s" % t)
	s.parts.dev.unseen[1] = true   # two steps from its fire it would see you within a second
	await pump.call(20); var foes: Array = s.ents.values().filter(func(e): return e.kind == "enemy"); ok(foes.size() > 0, "the garrison is up")
	ok(w.ents.view.values().any(func(e): return e.kind == "enemy" and f.hides(e)), "who has seen nobody is in no arrow and no music"); s.parts.dev.unseen.erase(1)
	for e in foes: s.ents.erase(e.id)
	for h in part.list: if h.q.id == 0: h.left = []; h.inside = []
	await pump.call(70); t = f.aim(o, dir); ok(t.get("use", "") == "banner", "nobody left: %s" % t)
	ok(f.use(t), "held"); f.step(1.0); ok(f._ring.visible and f._ring.value > 0.2, "the ring fills"); f.released("use"); ok(not f._ring.visible, "let go")
	f.use(t); for i in 7: f.step(0.5)
	await pump.call(30); ok(c.broken and part.list[0].broken, "the banner is cut"); ok(w.fac.can_place("miner", tile) != "Squatters hold this ground", "the ground is free"); ok(f.round(at, 0.4) == at, "nothing in the way of who walks there"); var down: Array = c.things.filter(func(m): return m[0].begins_with("tent"))[0]; var was: Vector3 = (down[1] as Transform3D).origin + Vector3.UP * 0.8; ok(p.solid.reach(was + (down[1] as Transform3D).basis.x * 6.0, -(down[1] as Transform3D).basis.x, 12.0) > 6.0, "nor of the camera")
	var q := at + Vector2(0, 12); part.spoils[77] = [0, q, 100.0]; await pump.call(20); ok(f.left.has(77), "lies there"); var had: int = s.storage.get("blade_shard", 0); p.pos = w.terrain.at(q); s.players[1].pos = p.pos; await pump.call(40)
	ok(not f.left.has(77) and s.storage.get("blade_shard", 0) == had + 1, "walked up: %s %d" % [f.left, s.storage.get("blade_shard", 0)]); leave(w)
## Who has a keyboard or a controller hears of the trowel.
func test_trowel_told() -> void:
	var h: Array = await masons_(); var w: World = h[0]; var p: Player = h[2]; var put: Callable = h[5]
	var smelter: Factory.B = await put.call("smelter", Vector2i(43, 39)); p.builder.set_build("belt1"); w.hud._hint(); ok(w.hud.hint.text.contains("{trowel}"), "while you place: %s" % w.hud.hint.text)
	p.builder.set_build(""); w.hud.open_machine(smelter); await frames(3); var keys := func() -> bool: return w.hud.win.find_children("*", "Control", true, false).any(func(q): return q is UI.Keys and q.text.contains("{trowel}"))
	ok(keys.call(), "and in the window of what can be raised"); w.hud.close()
	w.st.techs = {}; ok(w.feature("trowel").hand_hint() == "", "not before anything can be"); leave(w)
## Taking back: the host's own game does it, and a guest sees it before the host has answered. The host's word wins.
func test_undo() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; var f = w.feature("undo"); p.pos = w.terrain.at(Vector2(81, 81)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos
	var row := func(x: int) -> Array: return range(4).map(func(i): return [Vector2i(x + i, 36), 0])
	ok(f.hinted("done") == "done", "nothing to take back, nothing offered"); w.guess.act("line", ["wall", row.call(36)]); await seconds(0.4)
	ok(f.deeds.size() == 1 and f.deeds[0][0] == "built" and f.deeds[0][1].size() == 4, "told of it: %s" % [f.deeds]); ok(f.hinted("done\nWall") == "done     {undo} undo\nWall", "offered: %s" % f.hinted("done\nWall"))
	var had: int = s.storage.values().reduce(func(a, count): return a + count, 0); p.deeds.command("undo"); await seconds(0.4)
	ok(w.fac.at(Vector2i(36, 36)) == null and s.fac.at(Vector2i(36, 36)) == null and f.deeds.is_empty() and s.storage.values().reduce(func(a, count): return a + count, 0) > had, "taken back: %s" % [f.deeds])
	# as a guest
	w.guess.act("line", ["wall", row.call(36)]); await seconds(0.4); var told := []; var ids: Array = f.deeds[-1][1].duplicate(); s.emit = func(m, d, _to = 0): told.append([m, d])
	var plate: int = w.st.storage.plate; Net.sim = null; p.deeds.command("undo"); ok(ids.all(func(id): return not w.fac.all.has(id)) and w.st.storage.plate > plate and f.deeds.is_empty(), "gone at once, and paid back")
	w.on_message("undo", [Net.sent, [], []]); ok(ids.all(func(id): return w.fac.all.has(id)) and w.fac.at(Vector2i(39, 36)) != null, "the host kept them: there again")
	Net.sim = s; w.on_message("undo", [Net.sent, [["built", ids, Undo.REACH]], null]); Net.sim = null; p.deeds.command("undo"); w.on_message("undo", [Net.sent, [], ids]); ok(ids.all(func(id): return not w.fac.all.has(id)) and f._kept.is_empty(), "the host took them: they stay gone")
	# what is still on its way is left to the host: nothing older disappears in its place
	w.on_message("undo", [Net.sent, [["built", [], Undo.REACH], ["built", [ids[0]], Undo.REACH]], null]); w.placed([ids[0], "wall", Vector2i(36, 36), 0, 100.0, "", ""], false)
	w.guess.act("build", ["wall", Vector2i(40, 40), 0]); var temp: int = w.fac.at(Vector2i(40, 40)).id; p.deeds.command("undo"); ok(w.fac.all.has(ids[0]) and w.fac.all.has(temp) and f.deeds.size() == 2, "waits for the host"); w.on_message("badd", [9001, "wall", Vector2i(40, 40), 0, 100.0, "", ""]); w.on_message("bdel", [9001, false]); w.on_message("undo", [Net.sent, [["built", [], Undo.REACH]], [9001]]); w.guess.caught_up(Net.sent)
	ok(w.fac.at(Vector2i(40, 40)) == null and w.fac.all.has(ids[0]) and f.deeds.size() == 1 and w.guess.spent.is_empty(), "and then it is gone, with no guess left: %s" % [f.deeds])
	Net.sim = s; leave(w)
# ---------------------------------------------------------------- take one like it
func test_clear_area() -> void:
	var w := world(true); await frames(3); var p := w.player; var s: Sim = Net.sim; var f = w.feature("clear"); s.worm_cd = 1e9; load("res://tests/client_bot.gd").make_room(s); p.pos = w.terrain.at(Vector2(0, 26)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.yaw = 0.4; p.pitch = -0.2; await seconds(0.5)
	var hit := func(b: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; p._unhandled_input(e)
	var to := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = get_viewport().get_final_transform() * p.cam.unproject_position(w.terrain.at(at)); e.global_position = e.position; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(2)
	s.request(1, "line", ["belt1", range(5).map(func(i): return [Vector2i(i, 15), 0])]); s.request(1, "build", ["smelter", Vector2i(1, 17), 0]); await seconds(0.3); var many := w.fac.all.size()
	p.deeds.command("remove"); ok(not f.busy(), "on foot it is as ever"); p.deeds.command("remove"); p.deeds.command("overview"); await seconds(0.6); p.deeds.command("remove"); ok(f.busy() and w.hud.tab == "", "from above the frame waits")
	await to.call(Vector2(5, 31)); await frames(2); ok(f.picks == [w.fac.at(Vector2i(2, 15))] and f._lit.size() > 0, "what a press would take glows: %s" % [f.picks]); await to.call(Vector2(-9, 31)); await frames(2); ok(f.picks.is_empty() and f._lit.is_empty(), "and nothing on bare ground")
	await to.call(Vector2(-3, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 39)); await frames(2); ok(f.picks.size() == 6 and f._lit.size() > 1 and f._frame.plate.visible and f._frame.words.text == "Take down 6" and f._frame.more.get_child_count() > 0, "%d glow, and it says what comes back: %s" % [f.picks.size(), f._frame.words.text])
	hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(p.builder.removing and not f._frame.drawn and f.picks.is_empty() and not f._frame.plate.visible, "the right button lets it stand"); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.2); ok(w.fac.all.size() == many, "nothing is gone")
	await to.call(Vector2(-3, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 39)); hit.call(MOUSE_BUTTON_LEFT, false); await seconds(0.4); ok(w.fac.all.size() == many - 6 and s.fac.at(Vector2i(2, 15)) == null and s.fac.at(Vector2i(1, 17)) == null and p.builder.removing, "all six gone: %d of %d" % [w.fac.all.size(), many])
	p.deeds.command("undo"); await seconds(0.4); ok(w.fac.all.size() == many and s.fac.at(Vector2i(1, 17)) != null, "one undo brings them back")
	# a guest sees it at once, and what the host keeps stands again
	var ids: Array = [w.fac.at(Vector2i(0, 15)).id, w.fac.at(Vector2i(1, 17)).id]; var had: Dictionary = w.st.storage.duplicate(); Net.sim = null; w.guess.act("clear", [ids]); ok(ids.all(func(id): return not w.fac.all.has(id)) and w.st.storage != had, "gone at once, and paid back")
	w.on_message("cleared", [Net.sent, PackedInt32Array([ids[0]])]); ok(not w.fac.all.has(ids[0]) and w.fac.all.has(ids[1]) and w.feature("undo")._kept.is_empty(), "the host kept one"); Net.sim = s; leave(w)
func test_moving_hand() -> void:
	var w := world(true); await frames(3); var p := w.player; var s: Sim = Net.sim; var f = w.feature("moving"); s.worm_cd = 1e9; load("res://tests/client_bot.gd").make_room(s); p.pos = w.terrain.at(Vector2(0, 26)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.yaw = 0.0; p.pitch = -0.2; await seconds(0.5)
	var hit := func(button: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = button; e.pressed = down; p._unhandled_input(e)
	var to := func(at: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = get_viewport().get_final_transform() * p.cam.unproject_position(w.terrain.at(at)); e.global_position = e.position; Input.parse_input_event(e); Input.flush_buffered_events(); await frames(3)
	s.request(1, "line", ["belt1", range(5).map(func(i): return [Vector2i(i, 15), 0])]); s.request(1, "build", ["smelter", Vector2i(1, 17), 0]); await seconds(0.3); var many := w.fac.all.size(); var b: Factory.B = w.fac.at(Vector2i(1, 17)); s.fac.at(Vector2i(1, 17)).inv = {plate = 3}
	p.deeds.command("overview"); await seconds(0.6); p.deeds.command("remove"); p.deeds.command("swap"); ok(f.busy() and not p.builder.removing and w.busy() == f, "Q goes over to picking up"); p.deeds.command("swap"); ok(not f.busy() and p.builder.removing and p.sky.on(), "and back, still from above"); p.deeds.command("swap")
	await to.call(Vector2(3, 36)); ok(f.picks == [b] and f._lit.size() > 0, "it glows: %s" % [f.picks]); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); ok(f.held == [b] and w.fac.at(Vector2i(1, 17)) == b, "in the hand, and still there")
	await to.call(Vector2(-9, 37)); ok(f._g.visible and f._red == 0, "there is room"); p.deeds.command("turn"); await frames(2); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await frames(3)
	ok(f.held.is_empty() and f.busy() and w.fac.at(Vector2i(1, 17)) == null and b.rot == 1 and b.pos.x < -3 and w.fac.at(b.pos) == b and b.data.has("vk") and s.fac.at(b.pos) != null and s.fac.at(b.pos).inv == {plate = 3}, "set down, turned: %s" % b.pos)
	# an area, and no room for it
	await to.call(Vector2(-1, 29)); hit.call(MOUSE_BUTTON_LEFT, true); await to.call(Vector2(11, 33)); ok(f._frame.words.text == "Pick up 5", f._frame.words.text); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(f.held.size() == 5, "five: %d" % f.held.size())
	await to.call((Vector2(b.pos) + Vector2.ONE * 1.5) * 2.0); ok(f._red > 0 and w.hud.no_plate.visible and w.hud.no_l.text == "%d cannot stand here" % f._red, "red over what stands there: %d, %s" % [f._red, w.hud.no_l.text]); ok(not p.sky.points() or w.hud.no_plate.position.x > p.sky.point().x, "beside the pointer from above: %s to %s" % [w.hud.no_plate.position, p.sky.point()]); hit.call(MOUSE_BUTTON_LEFT, true); hit.call(MOUSE_BUTTON_LEFT, false); await frames(2); ok(f.held.size() == 5, "and it stays in the hand")
	p.deeds.command("mirror"); await frames(2); ok(f._g.visible and f.turns >= 4, "mirrored"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(f.held.is_empty() and f.busy() and w.fac.at(Vector2i(2, 15)) != null, "left where it was"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(not f.busy(), "done")
	ok(w.fac.all.size() == many, "none more, none fewer"); p.deeds.command("undo"); await seconds(0.3); ok(b.pos == Vector2i(1, 17) and b.rot == 0, "one undo")
	# out of the window, for this one alone
	p.sky.show(false); await seconds(0.3); f.take([b]); ok(f.held == [b] and p.overview, "from the window"); hit.call(MOUSE_BUTTON_RIGHT, true); hit.call(MOUSE_BUTTON_RIGHT, false); ok(not f.busy() and not p.overview, "and the view goes with it")
	# a guest sees it at once, and what the host will not do goes back
	Net.sim = null; w.guess.act("move", [[b.id], Vector2i(-6, 17), 0]); ok(b.pos == Vector2i(-6, 17), "at once"); w.on_message("resettled", [w.my_id, Net.sent, PackedByteArray(), 0]); ok(b.pos == Vector2i(1, 17) and f._was.is_empty(), "the host would not")
	w.guess.act("move", [[b.id], Vector2i(-6, 17), 0]); var mine := Net.sent; var word := func(who: int, q: int, x: int) -> void: var raw := var_to_bytes([PackedInt32Array([b.id, x, 17, 0]), {}]); w.on_message("resettled", [who, q, raw.compress(FileAccess.COMPRESSION_DEFLATE), raw.size()])
	word.call(77, 3, -5); ok(b.pos == Vector2i(-5, 17), "a friend was first"); w.on_message("resettled", [w.my_id, mine, PackedByteArray(), 0]); ok(b.pos == Vector2i(-5, 17), "and there it stays"); Net.sim = s; leave(w)
## The ring round what reaches somewhere: in the hand, and when you look at it. What it lights is what the rules mean.
func test_reach() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var p: Player = h[2]; var aim: Callable = h[4]; var f = w.feature("reach"); var id := [6000]
	var put := func(type: String, at: Vector2i) -> Factory.B: id[0] += 1; w.placed([id[0], type, at, 0, float(Data.BUILDINGS[type].hp), "", ""], false); return w.fac.all[id[0]]
	var lit := func(b: Factory.B) -> bool: return f._slot.has(b.id) and b.center().distance_to(f._at) <= f._far
	var ground := w.terrain.at(Vector2(83, 75)); await aim.call(ground); p.builder.set_build("smelter"); await seconds(0.3); ok(f._of == "" and not f._ring.visible, "a furnace reaches nowhere")
	var near: Factory.B = put.call("smelter", Vector2i(46, 38)); var stream: Factory.B = put.call("belt1", Vector2i(46, 42)); var away: Factory.B = put.call("crate", Vector2i(75, 38)); var vine: Factory.B = put.call("vineyard", Vector2i(36, 34))
	for type: String in f.KINDS: ok(f.far(type) > 0.0, type); for t in range(1, (Tiers.count(type) if Tiers.OF.has(type) else 1) + 1): ok(f.far(type, t) >= f.far(type) - 0.01, "%s %d: %.0f m" % [type, t, f.far(type, t)])
	w.feature("trowel").chosen.clear(); p.builder.set_build("turret"); await seconds(0.8); ok(f._of == "turret" and f._ring.visible and f._shown == 1.0 and f._laid.z == 26.0, "an eye in the hand: %s" % f._laid)
	ok(f._at.distance_to((Vector2(p.builder.path[0][0]) + Vector2(0.5, 0.5)) * Data.TILE) < 0.02, "round the tile it would stand on: %s" % f._at); ok(lit.call(near) and not lit.call(stream) and f._slot.has(away.id) and not lit.call(away), "a furnace is covered, a stream needs no eye, and the far chest lies outside")
	var high: PackedFloat32Array = f._mat.get_shader_parameter("high"); var e: Vector2 = f._at + Vector2(0, 26); ok(absf(high[f.N / 4] - maxf(w.garden.level, w.terrain.height(e.x, e.y))) < 0.01, "it lies on the ground")
	w.st.mods = {sight = 0.5}; f.step(0.0); ok(f._laid.z == 13.0, "in the dark it sees half as far"); w.st.mods = {}
	p.deeds.command("swap"); await frames(2); ok(f._laid.z == f.far("turret", 2), "the tier in your hand"); w.feature("trowel").chosen.clear()
	p.builder.set_build("grove"); await seconds(0.4); ok(lit.call(stream) and not lit.call(near), "a grove keeps streams"); p.builder.set_build("hive"); await seconds(0.4); ok(lit.call(vine) and not lit.call(near), "bees go to what blossoms"); p.builder.set_build("repair"); await seconds(0.4); ok(lit.call(stream) and lit.call(near), "a balm mends all")
	var late: Factory.B = put.call("crate", Vector2i(45, 36)); await frames(2); ok(lit.call(late), "what comes meanwhile"); w.gone(late.id, false, true); await frames(2); ok(not f._slot.has(late.id), "and goes")
	p.builder.set_build(""); await seconds(0.5); ok(f._of == "" and not f._ring.visible and f._slot.is_empty(), "put away")
	var pot: Factory.B = put.call("potter", Vector2i(41, 36)); var chest: Factory.B = put.call("crate", Vector2i(48, 36)); await aim.call(spot_(w, pot)); await seconds(0.6); ok(f._of == "potter" and f._laid.z == Data.CLAY.reach and lit.call(chest) and not lit.call(near) and not f._slot.has(pot.id), "one that stands, when you look at it: %s" % f._of)
	for b: Factory.B in w.fac.all.values(): if f._slot.has(b.id) and b.type == "crate": ok(lit.call(b) == Servants.reaches(pot, b.center()), "as its servants have it")
	var one: Factory.B = put.call("turret", Vector2i(39, 40)); var two: Factory.B = put.call("turret", Vector2i(42, 40)); await aim.call(spot_(w, one)); await seconds(0.5); ok(f._key == "#%d" % one.id and lit.call(two) and not f._slot.has(one.id), "an eye: %s" % f._key)
	await aim.call(spot_(w, two)); await seconds(0.16); ok(f._key == "#%d" % two.id and lit.call(one) and not f._slot.has(two.id), "straight on to the next: the first is one of the others now")
	@warning_ignore("integer_division")
	var room: int = f._lit.multimesh.instance_count; for i in 300: put.call("crate", Vector2i(100 + i % 20 * 2, 100 + i / 20 * 2))
	await frames(12); ok(f._lit.multimesh.instance_count > room and lit.call(chest) and f._slot.size() >= 301, "room for more: %d" % f._slot.size())
	await aim.call(ground + Vector3.UP * 30.0); await seconds(0.5); ok(f._of == "", "you look away"); leave(w)
func test_copy_every() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var p: Player = h[2]; var aim: Callable = h[4]; var t = w.feature("trowel"); var id := 5000; var seen := 0
	for type: String in Data.BUILDINGS:
		var d: Dictionary = Data.BUILDINGS[type]; if d.kind == "kit" or type in ["hub", "hatch"]: continue
		for tier in range(1, (Tiers.count(type) if Tiers.OF.has(type) else 1) + 1):
			id += 1; var rot := id % 2 if d.get("layer", 0) == 2 else id % 4; var at := Vector2i(41, 37)
			w.placed([id, type, at, rot, float(d.hp), "", ""], false); var b: Factory.B = w.fac.all[id]; if tier > 1: t._fit(id, tier, false)
			p.builder.set_build(""); t.chosen.clear(); await aim.call(spot_(w, b)); p.deeds.command("copy"); seen += 1
			ok(p.builder.build == type and p.builder.rot == b.rot and t.build_tier(type) == tier, "%s %d turned %d: %s %d %d" % [type, tier, b.rot, p.builder.build, p.builder.rot, t.build_tier(type)])
			p.builder.set_build(""); w.gone(id, false, true); await frames(1)
	ok(seen > 40, "all of them: %d" % seen); leave(w)
func test_copy_last() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var p: Player = h[2]; var f = h[3]; var aim: Callable = h[4]; var ground := w.terrain.at(Vector2(75, 74))
	await aim.call(ground); p.deeds.command("copy"); ok(p.builder.build == "", "nothing was in hand yet")
	w.placed([6001, "assembler", Vector2i(41, 37), 1, 100.0, "frame", ""], false); await aim.call(spot_(w, w.fac.all[6001]))
	var had: Dictionary = w.st.storage.duplicate(); p.deeds.command("trowel"); p.deeds.command("copy"); ok(p.builder.build == "assembler" and not w.feature("trowel").out and w.st.storage == had, "in hand, the trowel is put away, and nothing is paid")
	ok(f.more("assembler") == [1, "frame", ""] and f.ghost_word("assembler", Vector2.ZERO) == Data.ITEMS.frame.name, "it comes along: %s %s" % [f.more("assembler"), f.ghost_word("assembler", Vector2.ZERO)])
	await frames(2); p.builder.set_build("belt1"); await frames(2); ok(f.along.is_empty(), "something else in hand")
	p.builder.set_build(""); await aim.call(ground); p.deeds.command("copy"); ok(p.builder.build == "belt1", "the last one: %s" % p.builder.build)
	p.builder.set_build(""); w.gone(6001, false, true); w.placed([6002, "assembler", Vector2i(41, 37), 1, 100.0, "frame", ""], false); await aim.call(spot_(w, w.fac.all[6002])); p.deeds.command("copy")
	p.builder.set_build(""); await aim.call(ground); w.gone(6002, false, true); await frames(1); p.deeds.command("copy"); ok(p.builder.build == "assembler" and p.builder.rot == 1 and f.more("assembler") == [1, "frame", ""], "with its settings: %s %d %s" % [p.builder.build, p.builder.rot, f.more("assembler")])
	p.deeds.command("remove"); p.deeds.command("copy"); ok(p.builder.build == "assembler" and not p.builder.removing, "also while taking down")
	f.chose(); p.builder.set_build("assembler"); ok(f.more("assembler").is_empty(), "chosen in the menu: a fresh one")
	# what cannot be taken
	p.builder.set_build(""); w.st.techs = w.st.techs.filter(func(q): return String(q) != Data.BUILDINGS.smelter.get("tech", "")); w.placed([6003, "turret", Vector2i(41, 37), 0, 100.0, "", ""], false); w.st.techs = []
	await aim.call(spot_(w, w.fac.all[6003])); p.deeds.command("copy"); ok(p.builder.build == "", "not learned"); w.gone(6003, false, true)
	w.placed([6004, "hub", Vector2i(39, 33), 0, 100.0, "", ""], false); await aim.call(spot_(w, w.fac.all[6004])); p.deeds.command("copy"); ok(p.builder.build == "", "nobody builds a temple"); leave(w)
func test_copy_settings() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var at := Vector2i(41, 37)
	for q in [["assembler", "frame", "", "frame", ""], ["sorter", "", "glass", "", "glass"]]:
		w.placed([7001, q[0], at, 0, 100.0, q[1], q[2]], false); var b: Factory.B = w.fac.all[7001]; await aim.call(spot_(w, b)); p.deeds.command("copy"); w.gone(7001, false, true)
		var sim: Sim = Net.sim; await aim.call(w.terrain.at(b.center())); ok(p.builder.why == "" and p.builder.path.size() == 1, "a plan: %s %s" % [p.builder.why, p.builder.path]); var spot: Vector2i = p.builder.path[0][0]
		Net.sim = null; p.deeds.press(); p.deeds.release(); var mine: Factory.B = w.fac.at(spot); ok(mine != null and mine.recipe == q[3] and mine.filter == q[4], "%s at once on a guest: %s %s" % [q[0], mine.recipe if mine else "-", mine.filter if mine else "-"])
		w.guess.caught_up(Net.sent); Net.sim = sim; await frames(2); p.deeds.press(); p.deeds.release(); var theirs: Factory.B = s.fac.at(spot)
		ok(theirs != null and theirs.recipe == q[3] and theirs.filter == q[4] and w.fac.at(spot).recipe == q[3], "%s on the host: %s %s" % [q[0], theirs.recipe if theirs else "-", theirs.filter if theirs else "-"])
		p.builder.set_build(""); if theirs: s.request(1, "remove", [theirs.id]); await frames(2)
	# a port keeps both its item and how many of it stay
	var count := str(Data.PORT_KEEP[3]); s.request(1, "build", ["port", at, 0, 1, count, "glass"]); var port: Factory.B = s.fac.at(at); ok(port != null and port.filter == "glass" and Factory.keeps(port) == Data.PORT_KEEP[3], "a port: %s %s" % [port.recipe if port else "-", port.filter if port else "-"]); s.request(1, "remove", [port.id])
	for bad in [["sword", "nothing"], [99, 99], [{}, []], ["plate", ""], ["", ""]]:
		s.request(1, "build", ["assembler", at, 0, 1] + bad); var b: Factory.B = s.fac.at(at); ok(b != null and b.recipe == Data.recipes_for("assembler")[0] and b.filter == "", "ignored: %s" % [bad]); if b: s.request(1, "remove", [b.id])
	s.techs.erase(Data.RECIPES.motor.get("tech", "")); ok(not s.economy.can_make("motor"), "a lesson forgotten"); s.request(1, "build", ["assembler", at, 0, 1, "motor", ""]); var c: Factory.B = s.fac.at(at); ok(c != null and c.recipe != "motor", "a recipe nobody learned is ignored"); leave(w)

## The wheel of gestures: held, the mouse and the stick choose and the view stays, let go makes it. It ends by itself, by walking, and never starts where it has no place.
func test_gestures() -> void:
	var w := world(true); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var p := w.player; var f: Gestures = w.feature("gestures"); p.unbind(); p.pos = w.terrain.at(Vector2(40, 84)); p.control = true; p.weapon = 1; await seconds(1.0); ok(p.grounded and p.tools.tool() == 1, "on your feet, the blade in hand")
	var key := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	key.call(KEY_9, true); await frames(2); ok(f.open and f.ring.visible and p.tools.picking and f.chosen == -1, "held, it is there"); var yaw := p.yaw; var pitch := p.pitch
	p.view.turn_by(Vector2(0, 80)); await frames(2); ok(f.chosen == 3 and p.yaw == yaw and p.pitch == pitch, "the mouse moves the choice and not the view: %d" % f.chosen)
	p.view.turn_by(Vector2(0, -200)); await frames(2); ok(f.chosen == 0, "and back up: %d" % f.chosen)
	key.call(KEY_9, false); await frames(2); ok(not f.open and not f.ring.visible and p.tools.mime == Figures.WAVE and p.tools.pose_only() == Figures.WAVE and p.tools.tool() == 0, "let go: a wave with an empty hand, %d" % p.tools.pose_only())
	await seconds(Data.GESTURES.time[0] + 0.3); ok(p.tools.mime == 0 and p.tools.pose_only() == 0 and p.tools.tool() == 1, "it ends by itself, and the blade is back")
	key.call(KEY_9, true); await frames(2); key.call(KEY_9, false); await frames(2); ok(not f.open and p.tools.mime == 0, "nothing chosen, nothing made")
	key.call(KEY_9, true); await frames(2); key.call(KEY_6, true); key.call(KEY_6, false); await frames(2); ok(not f.open and p.tools.mime == Figures.REST, "a number chooses at once: %d" % p.tools.mime); key.call(KEY_9, false)
	await seconds(3.0); ok(p.tools.mime == Figures.REST, "you stay sitting"); key.call(KEY_W, true); await seconds(0.4); key.call(KEY_W, false); ok(p.tools.mime == 0, "until you walk")
	await seconds(1.0); p.tools.make_mime(Figures.WAVE); key.call(KEY_W, true); await seconds(0.3); key.call(KEY_W, false); ok(p.tools.mime == Figures.WAVE, "a wave goes along"); p.drop_deeds()
	await seconds(1.0); p.swims = true; p.tools.make_mime(Figures.BOW); ok(p.tools.mime == 0, "not in the water"); p.swims = false
	p.dead = true; p.tools.make_mime(Figures.BOW); ok(p.tools.mime == 0, "not dead"); p.dead = false
	p.tools.armful = 7; p.tools.make_mime(Figures.BOW); ok(p.tools.mime == 0, "not with your arms full"); p.tools.armful = 0
	p.tools.make_mime(Figures.BOW); ok(p.tools.mime == Figures.BOW, "else it does"); p.drop_deeds()
	# a controller: the stick chooses, the view stays, and a stick that springs back keeps its choice
	var axis := func(a: JoyAxis, v: float) -> void: var ev := InputEventJoypadMotion.new(); ev.device = 0; ev.axis = a; ev.axis_value = v; Input.parse_input_event(ev); Input.flush_buffered_events()
	var push := func(b: JoyButton, down: bool) -> void: var ev := InputEventJoypadButton.new(); ev.device = 0; ev.button_index = b; ev.pressed = down; Input.parse_input_event(ev); Input.flush_buffered_events()
	push.call(JOY_BUTTON_BACK, true); push.call(JOY_BUTTON_DPAD_LEFT, true); await frames(3); ok(f.open, "View and D-pad left"); yaw = p.yaw
	axis.call(JOY_AXIS_RIGHT_X, 0.87); axis.call(JOY_AXIS_RIGHT_Y, 0.5); await seconds(0.3); axis.call(JOY_AXIS_RIGHT_X, 0.0); axis.call(JOY_AXIS_RIGHT_Y, 0.0); await frames(3); ok(f.chosen == 2 and p.yaw == yaw, "the right stick: %d" % f.chosen)
	push.call(JOY_BUTTON_DPAD_LEFT, false); push.call(JOY_BUTTON_BACK, false); await frames(3); ok(not f.open and p.tools.mime == Figures.BOW, "let go: %d" % p.tools.mime); p.drop_deeds(); Pad.on = false; Pad.changed.emit()
	# the host takes a sign, and nothing else that only looks like one
	var me: Sim.P = s.players[1]; var say := func(o: Variant) -> int: Net._apply_state(1, [p.pos, 0.0, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, s.time + 100.0, 0, 0.0, 0, 0, o]); return me.only
	ok(say.call(Figures.CHEER) == Figures.CHEER and say.call(Figures.REST) == Figures.REST, "a sign without any weapon"); ok(say.call(200) == 0 and say.call(1) == 0 and say.call("wave") == 0 and say.call(Figures.REST + 1) == 0, "nothing else")
	# the pilgrims do what you do
	var m: Script = w.feature("multitude").get_script()
	for i in 5: ok(m.act_of(Figures.IDLE, 0.0, 0.0, Figures.WAVE + i) == 12 + i, "they copy %s" % Data.GESTURES.names[i])
	ok(m.act_of(Figures.IDLE, 0.0, 0.0, Figures.REST) == 3, "they sit with you"); ok(m.act_of(Figures.IDLE, 2.0, 0.0, Figures.WAVE) != 12, "not while you walk")
	leave(w)

# ---------------------------------------------------------------- look here
func test_beckon_look() -> void:
	var h: Array = await copiers_(); var w: World = h[0]; var s: Sim = h[1]; var p: Player = h[2]; var aim: Callable = h[4]; var f = w.feature("beckon"); var part = s.parts.beckon; var ground := w.terrain.at(Vector2(75, 74))
	var point := func() -> Dictionary: f.command("beckon"); await frames(2); var entry: Dictionary = f.aimed.duplicate(); f.released("beckon"); return entry
	await aim.call(ground); var d: Dictionary = await point.call(); ok(d.get("what") == part.PLACE and d.pos.distance_to(ground) < 1.5, "the ground: %s" % [d]); ok(f.stood.size() == 1 and part.marks.get(1, {}).get("what") == part.PLACE, "a light here and at the host")
	ok(f.marks().size() == 1 and f.marks()[0][1].begins_with(String(w.my_stat()[Rows.Crew.NAME])), "named: %s" % [f.marks()]); await seconds(0.3); ok(f._lights[0].visible and f._lights[0].global_position.distance_to(d.pos) < 0.1, "and it stands there")
	p.deeds.command("beckon"); await frames(2); ok(not f.holding and f.marks().size() == 1, "a key that is let go at once")
	f.command("beckon"); await frames(2); f.dropped("beckon"); ok(not f.holding and part.marks[1].what == part.PLACE, "taken away, nothing is sent")
	f._said.clear(); f.command("beckon"); w.hud.open("map"); await frames(3); var was: Vector3 = part.marks[1].pos; f.released("beckon"); ok(not f.holding and part.marks[1].pos == was, "a window cancels"); w.hud.close(); await frames(3)
	# a chest, and a machine that waits
	w.placed([8001, "assembler", Vector2i(41, 37), 0, 100.0, "frame", ""], false); var b: Factory.B = w.fac.all[8001]; w.stuck[8001] = Data.IDX.plate; await aim.call(spot_(w, b)); f.command("beckon"); await frames(1); w.stuck[8001] = Data.IDX.plate
	ok(f.aimed.get("what") == part.BUILDING and f.aimed.id == 8001 and f.words(part.BUILDING, 8001) == "%s, needs %s" % [b.def.name, Data.ITEMS.plate.name.to_lower()], "why it stands: %s %s" % [f.aimed, f.words(part.BUILDING, 8001)]); f.dropped("beckon")
	# not through a wall
	var eye := p.cam.global_position; var far := w.terrain.at(Vector2(75, 66)) + Vector3.UP * 1.0; ok(f.sees(eye, far), "open ground"); ok(not f.sees(eye, far + Vector3.DOWN * 6.0), "not under the ground")
	w.gone(8001, false, true); for x in range(36, 40): w.placed([8100 + x, "floor", Vector2i(x, 36), 0, 100.0, "", ""], false); w.placed([8200 + x, "panel", Vector2i(x, 37), 1, 100.0, "", ""], false)
	var wall_: Factory.B = w.fac.all[8237]; var behind := Vector3(75, wall_.level + 1.0, 70); var before_ := Vector3(75, wall_.level + 1.0, 80)
	ok(not f.sees(before_, behind), "a wall is in the way"); ok(f.sees(before_ + Vector3.UP * 6.0, behind + Vector3.UP * 6.0), "over it is not: %s" % [f._blocked(before_ + Vector3.UP * 6.0, Vector3(0, 0, -1), 9.5)])
	await aim.call(Vector3(75, wall_.level + 1.2, 74)); var on_wall: Dictionary = f.pick(); ok(on_wall.get("what") == part.BUILDING and on_wall.id == 8237, "the wall itself: %s" % [on_wall])
	for x in range(36, 40): w.gone(8100 + x, false, true); w.gone(8200 + x, false, true)
	# a raider keeps the light while they walk, and takes it along
	var e := s.spawn("enemy", Vector2(75, 72)); e.kind = "enemy"; e.sub = "raider"; e.hp = 1e6; e.maxhp = 1e6; e.state = "idle"; await seconds(1.0)
	await aim.call(w.ents.place_of(w.ents.view[e.id]) + Vector3.UP * 1.0); f._said.clear(); part._said.clear(); d = await point.call(); ok(d.get("what") == part.THING and d.id == e.id and f.words(d.what, d.id) == Data.ENEMIES.raider.name, "the raider: %s" % [d])
	var first: Vector3 = f.stood[1].pos; e.pos += Vector2(5, 0); await seconds(1.0); ok(f.stood.has(1) and f.stood[1].pos.distance_to(first) > 1.0, "it goes with them: %s %s" % [first, f.stood.get(1, {}).get("pos")])
	s.ents.erase(e.id); await seconds(0.8); ok(not f.stood.has(1), "gone with them")
	# a friend's, and no more than three in ten seconds of your own
	s.join(2, "Bo"); await seconds(0.8); w.on_message("beckon", [2, part.PLACE, 0, ground]); ok(f.stood.has(2) and f.marks().any(func(m): return m[1] == "Bo: Here"), "theirs: %s" % [f.marks()]); ok(f.colour(1) != f.colour(2), "in a colour of their own: %s %s" % [f.colour(1), f.colour(2)])
	f._said.clear(); f.stood.clear(); await aim.call(ground); for i in 3: await point.call()
	f.stood.clear(); await point.call(); ok(f.stood.is_empty(), "the fourth waits"); await seconds(Data.BECKON.per); await point.call(); ok(f.stood.has(1), "and goes later"); await seconds(Data.BECKON.life + 0.3); ok(f.stood.is_empty() and not f._lights[0].visible, "eight seconds")
	leave(w)

## The plan of a tent says that it moves the one that stands, and asks only for what that costs. Where you look at it, it says whose it is.
func test_tent_seen() -> void:
	var w := world(true); await frames(2); var f: Feature = w.feature("tent"); var s: Sim = Net.sim; var c := w.terrain.outposts[1]; var t := Vector2i.MAX
	for i in 900:
		var q := Factory.tile(w.terrain.at(c + Vector2.from_angle(i * 2.4) * sqrt(float(i)))); if s.fac.can_place("tent", q) == "": t = q; break
	ok(t != Vector2i.MAX and f.ghost_word("tent", c) == "", "the first one moves nothing"); s.players[1].pos = w.terrain.at((Vector2(t) + Vector2(6, 1)) * Data.TILE); Net.send("build", ["tent", t, 0])
	for i in 240: if not f.mine(): await frames(1)   # the host says it with its next state
	ok(w.fac.of("tent").size() == 1 and f.mine() and f.ghost_word("tent", c) == "moves the tent" and f.ghost_word("bed", c) == "", "the next one does")
	var o: Factory.B = w.fac.of("tent")[0]; var z = w.feature("lazarus"); w.player.dead = true; z.bodies[w.my_id] = true; z._lain = 99.0; ok(z.offer().get("text") == "Wake at the tent", "not in a bed: %s" % z.offer()); w.player.dead = false; z.bodies.clear(); ok(f.offer(o) == {use = "", text = "You wake here"}, "yours: %s" % f.offer(o)); var k: Feature = w.feature("callings"); k.bed = 7; ok(not k.wakes(7), "your bed at home can be made yours again"); f.names = []; ok(k.wakes(7), "and is then"); ok(f.offer(o).use == "tent" and f.offer(o).text == "Wake here", "not yours")
	ok(w.outlay("tent", {plate = 6}).plate == 0 and w.outlay("bed", {plate = 8}).plate == 8, "it costs nothing to move"); w.st.storage.plate = 0; ok(w.cant_afford(w.outlay("tent", w.build_cost("tent"))) == "" and w.cant_afford(w.build_cost("tent")) != "", "also with empty stores")
	leave(w)

func test_recall() -> void:
	var s := Sim.new(5); var said := []; s.emit = func(m, d, to := 0): if m == "toast": said.append([d[0], to])
	s.join(1, "Ada", "a1".repeat(8)); s.join(2, "Ben", "b2".repeat(8)); s.raid_t = 1e9; s.storm_t = 1e9; s.fac.add("shack", Vector2i(-1, -1), 0); s.construction.recount()
	var run := func(sec: float): for i in int(sec / Data.TICK): s.tick()
	var new := func(at: Vector2) -> Sim.Ent: var ent := s.spawn("thopter", at); ent.hp = 200; ent.maxhp = 200; ent.state = "seek"; return ent   # as it comes out of a save
	var out := Vector2(420, 180); var e: Sim.Ent = new.call(out); var ask := func(peer: int, id_: Variant) -> String: said.clear(); s.request(peer, "recall", [id_]); return said[-1][0] if said else ""
	e.driver = 2; ok(ask.call(1, e.id) == "Somebody sits in it" and said[0][1] == 1, "not from under its pilot"); e.driver = 0; s.players[2].on = e.id; ok(ask.call(1, e.id) == "Somebody sits in it", "nor with somebody riding along"); s.players[2].on = 0
	ok(ask.call(1, 999) == "" and ask.call(1, "x") == "" and ask.call(1, s.spawn("harvester", out).id) == "", "nothing else is sent home"); s.ents.erase(s.next_ent - 1)
	ok(ask.call(1, e.id) == "The wheel of eyes flies home" and e.state == "land", "off it goes: %s" % [said]); var slid := 0.0; var from := e.pos
	for i in 20: s.tick(); if e.y - s.terrain.height(e.pos.x, e.pos.y) < 2.0: slid = maxf(slid, e.pos.distance_to(from))
	ok(slid < 3.0, "it rises first: %.1f m along the ground" % slid); ok(ask.call(2, e.id) == "It is on its way", "once is enough"); run.call(4.0); ok(absf(angle_difference(e.yaw, atan2(e.pos.x - e.to.x, e.pos.y - e.to.y))) < 0.05, "its nose goes first")
	run.call(60.0); ok(e.state == "idle" and e.pos.distance_to(s.home()) < 60.0 and s.building_at(e.pos) == null and s.terrain.is_rock(e.pos.x, e.pos.y), "it stands by the cottage: %s, %.0f m" % [e.state, e.pos.distance_to(s.home())]); ok(ask.call(1, e.id) == "It is home already", "and stays")
	# with landing flowers: the nearest, if nothing stands on it or is on its way there
	var fa := s.fac.add("airfield", Vector2i(-24, 8), 0); var fb := s.fac.add("airfield", Vector2i(16, 8), 0); s.ents.erase(e.id); var x: Sim.Ent = new.call(out); var y: Sim.Ent = new.call(out + Vector2(20, 0)); var z: Sim.Ent = new.call(out + Vector2(0, 20))
	for q in [x, y, z]: ask.call(1, q.id)
	ok(x.to == fb.center() and y.to == fa.center() and z.to != fa.center() and z.to != fb.center(), "one on each, the third beside them"); run.call(70.0); ok([x, y, z].all(func(q): return q.state == "idle"), "all are down: %s" % [[x, y, z].map(func(q): return q.state)])
	ok(x.pos.distance_to(fb.center()) < 0.2 and s.building_at(z.pos) == null, "where they should be"); ok(ask.call(1, z.id) == "It is home already", "beside it is home too")
	# taken down or built over in the meantime
	x.pos = out; s.ents.erase(y.id); s.ents.erase(z.id); ask.call(1, x.id); run.call(3.0); s.fac.remove(fb); s.fac.remove(fa); s.fac.add("silo", Vector2i(18, 10), 0); run.call(70.0); ok(x.state == "idle" and s.building_at(x.pos) == null, "never in a building: %s" % x.state)
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.ents.has(x.id), "saved"); x.pos = out; s._mods.flight = 0.0; ok(ask.call(1, x.id) == "Nobody can fly now", "nobody flies: nor does it")

## The great eagle goes to a nest, not to a landing flower. A dove finds home by itself.
func test_recall_eagle() -> void:
	var s := Sim.new(5); var said := []; s.emit = func(m, d, _to := 0): if m == "toast": said.append(d[0])
	s.join(1, "Ada", "a1".repeat(8)); s.join(2, "Ben", "b2".repeat(8)); s.raid_t = 1e9; s.storm_t = 1e9; s.fac.add("shack", Vector2i(-1, -1), 0); s.construction.recount()
	var run := func(sec: float): for i in int(sec / Data.TICK): s.tick()
	var out := Vector2(420, 180); var new := func(kind: String, at: Vector2) -> Sim.Ent: var e := s.spawn(kind, at); e.maxhp = Data.BIRDS[kind].hp; e.hp = e.maxhp; e.state = "idle"; return e
	var ask := func(e: Sim.Ent) -> String: said.clear(); s.request(1, "recall", [e.id]); return said[-1] if said else ""
	s.fac.add("airfield", Vector2i(16, 8), 0); var nest := s.fac.add("nest", Vector2i(-24, 8), 0); var x: Sim.Ent = new.call("eagle", out); var y: Sim.Ent = new.call("eagle", out + Vector2(20, 0)); var dove: Sim.Ent = new.call("dove", out)
	x.driver = 2; ok(ask.call(x) == "Somebody sits in it", "not from under its pilot"); x.driver = 0; ok(ask.call(dove) == "" and dove.state == "idle", "a dove is not sent")
	ok(ask.call(x) == "The great eagle flies home" and ask.call(y) != "" and x.to == nest.center() and y.to != nest.center(), "one into the nest, one beside it: %s %s" % [x.to, y.to]); run.call(4.0); ok(absf(angle_difference(x.yaw, atan2(x.pos.x - x.to.x, x.pos.y - x.to.y))) < 0.05, "its beak goes first"); run.call(66.0)
	ok(x.state == "idle" and x.pos.distance_to(nest.center()) < 0.2 and y.state == "idle" and s.building_at(y.pos) == null, "both are down: %s %s" % [x.state, y.state]); ok(ask.call(x) == "It is home already" and ask.call(y) == "It is home already", "and at home")

func test_recall_seen() -> void:
	var w := world(true); var s: Sim = Net.sim; var h = w.hud; var f: Feature = w.feature("recall"); var e := s.spawn("thopter", Vector2(400, 100)); e.hp = 200; e.maxhp = 200; e.state = "idle"; await seconds(0.6)
	var one := func(c: Control) -> Array: return c.find_children("*", "Button", true, false).filter(func(label_): return label_.text == "Send home")
	h.open("airfield"); await frames(4); var b: Array = one.call(h.win); ok(b.size() == 1 and b[0].visible, "a button in its row"); ok(f.spots().size() == 1 and f.spots()[0][1] == "Wheel of eyes", "and on the map")
	f.spots()[0][2].call(); await frames(2); ok(one.call(h.over).size() == 1, "which asks first"); one.call(h.over)[0].pressed.emit(); await frames(2); ok(not is_instance_valid(h.over) and e.state == "land" and f.spots().is_empty(), "sent"); await seconds(0.5); ok(not b[0].visible, "not twice")
	ok(f.button({id = 1, kind = "airlifter"}) == null, "the cherub finds home by itself")
	var g := s.spawn("eagle", Vector2(-400, 100)); g.hp = 260; g.maxhp = 260; g.state = "idle"; await seconds(0.6); h.open("nest"); await frames(4); b = one.call(h.win); ok(b.size() == 1 and b[0].visible, "the eagle has one at the nest"); b[0].pressed.emit(); await frames(2); ok(g.state == "land", "and goes"); leave(w)
