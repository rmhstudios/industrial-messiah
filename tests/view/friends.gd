extends "res://tests/view_spec.gd"
## What friends do to each other: hands, shoulders, dye, jawbone, bells and the tree.

## The whole world as a client has it: the tree, eating, what is told of it, and fig leaves.
func test_fruit_seen() -> void:
	var was: Array = [Settings.temp, Settings.v.guide]; Settings.temp = true; var s := Sim.new(5); s.join(1, "Ada"); s.join(2, "Ben"); var t: Fruit = s.parts.fruit; var A: Sim.P = s.players[1]; Net.sim = s; var w := World.new(); add_child(w); w.set_process(false); var d0 := s.views.welcome(1); d0.you = 1; d0.pos = A.pos; w.setup(d0)
	s.emit = func(m, d, to = 0): if to in [0, 1]: w.on_message(m, d)
	var f := w.feature("fruit"); var p := w.player; var h = w.hud; var tell := func() -> void: w.on_message("state", s.views.slow_state())
	var e := func(on: bool) -> void: var k := InputEventKey.new(); k.physical_keycode = KEY_E; k.pressed = on; Input.parse_input_event(k); Input.flush_buffered_events()
	var go := func(sec: float) -> void: for i in roundi(sec * 20.0): p.input.watch(); p.aim.update(); f.step(0.05)
	ok(f.at == t.at and not f._fruit.visible, "the tree stands where the host has it, without fruit"); ok(w.statics.any(func(row): return row[0] == "knowledge" and row[1].origin.distance_to(w.terrain.at(t.at)) < 0.01), "the rays know of it")
	var tile := Vector2i((t.at / Data.TILE).floor()); ok(w.fac.can_place("belt1", tile + Vector2i(3, 0)) == "Nothing may stand by the tree" and s.fac.can_place("belt1", tile + Vector2i(3, 0)) == "Nothing may stand by the tree", "nor may anything be built there")
	p.pos = w.terrain.at(t.at + Vector2(0.2, 0)); w.garden._boles(p.pos); var out: Vector2 = w.garden.nat.round(p.p2(), 0.35); ok(out.distance_to(t.at) > 0.9, "you are pushed out of the trunk, to %.2f m" % out.distance_to(t.at))
	var grass := func() -> Array: var room: PackedByteArray = w.garden.nat.room_bytes(); return [Vector2i(60, 45), Vector2i(63, 45)].map(func(entry): return room[(entry.y + 512) * 1024 + entry.x + 512])
	ok(grass.call().min() > 0, "grass in the meadow: %s" % [grass.call()]); w.garden.root(Vector2(121, 91), 0.9, 3); ok(grass.call()[0] == 0 and grass.call()[1] > 0, "none through the roots of a tree there: %s" % [grass.call()]); w.garden._built(); ok(grass.call()[0] == 0, "nor when all is counted anew"); w.garden.unroot(Vector2(121, 91)); ok(grass.call()[0] > 0, "and it comes back: %s" % [grass.call()])
	# aiming
	t.hang = ["discernment", "toil", 1]; tell.call(); var hang: Vector3 = f._fruit.global_position; var under := Vector2(hang.x, hang.z); ok(f._fruit.visible and absf(under.distance_to(t.at) - Fruit.BOUGH.length()) < 0.01 and under.distance_to(s.home()) < t.at.distance_to(s.home()) - 1.0, "it hangs on the low bough, on the side of home")
	var stand := func(far: float, off := 0.0) -> void: var d: Vector2 = (under - t.at).normalized(); p.pos = w.terrain.at(under + d * far); A.pos = p.pos; p.cam.look_at_from_position(p.pos + Vector3.UP * 1.6, f._fruit.transform * f.HEART); p.cam.rotate_y(deg_to_rad(off)); p.aim.update()
	p.control = true; stand.call(6.0); ok(p.target.get("by") != "fruit", "too far"); stand.call(4.0); ok(p.target.get("use") == "bite" and p.target.by == "fruit", "in reach: %s" % p.target); stand.call(2.0, 20.0); ok(p.target.get("by") != "fruit", "not looked at"); stand.call(2.0); h._frame(0.1); f.step(0.05)
	ok(f._plate.visible and f._name.text == "Discernment" and f._say.text == "The market takes %d%% more before prices fall" % roundi(Data.FRUIT.gifts.discernment.gain * 100.0) and not f._ring.visible, "what it would give: \"%s\"" % f._say.text)
	# seen from afar
	var star := func(far: float) -> Vector3: var o: Vector3 = p.cam.position; p.cam.position = f._fruit.global_position + Vector3(0.6, 0, 0.8) * far; f.step(0.0); var r: Vector3 = f._star.global_position; p.cam.position = o; return r
	var heart: Vector3 = f._fruit.transform * f.HEART; var crown: float = w.terrain.at(t.at).y + 9.0; var near: Vector3 = star.call(15.0); ok(near.distance_to(heart) < 0.6 and (near - heart).dot(Vector3(0.6, 0, 0.8)) < 0.0, "at 15 m its light is behind the fruit"); ok(star.call(45.0).y > crown + 1.5 and star.call(200.0).y > crown + 1.5, "at 45 m it stands over the crown and every roof")
	var wide := []; for far in [15.0, 30.0, 45.0, 60.0, 120.0, 300.0]: star.call(far); wide.append(f._star.scale.x / far * 540.0 / (2.0 * tan(deg_to_rad(30.0))))
	ok(wide.min() > 45.0, "and is nowhere smaller than a star, pixels of 540: %s" % [wide.map(func(x): return roundi(x))])
	# holding
	Net.sent = 0; e.call(true); p.deeds.command("use"); go.call(1.0); ok(f._ring.visible and absf(f._ring.value - 0.667) < 0.05 and Net.sent == 0, "the ring fills: %.2f" % f._ring.value); e.call(false); go.call(0.1); ok(not f._ring.visible and f.hold == 0.0, "let go, and it is empty")
	e.call(true); p.deeds.command("use"); go.call(1.0); p.cam.rotate_y(0.6); go.call(0.1); p.cam.rotate_y(-0.6); go.call(1.0); ok(Net.sent == 0 and f._fruit.visible, "who looks away begins again"); e.call(false); go.call(0.1)
	var his := s.views.slow_state(); his.parts.fruit.only = 2; e.call(true); p.deeds.command("use"); go.call(0.5); w.on_message("state", his); p.aim.update(); ok(p.target.get("text") == "Only the host may eat" and p.target.use == "", "kept by the host: %s" % p.target); go.call(2.0); ok(Net.sent == 0, "nobody else can"); e.call(false); go.call(0.1)
	# with a jawbone in hand, and struck by one
	p.weapon = Figures.JAWBONE; s.gear = {"*": ["jawbone"]}; tell.call(); p.aim.update(); e.call(true); p.deeds.command("use"); go.call(1.0); ok(w.busy() == w.feature("jawbone") and f._ring.visible and f.hold > 0.9, "held with a jawbone in hand as with bare ones: %.2f" % f.hold)
	p.tumbling = true; go.call(0.1); ok(f.hold == 0.0 and not f._ring.visible, "a blow ends it"); p.tumbling = false; go.call(1.0); ok(f.hold == 0.0 and Net.sent == 0, "and it does not go on by itself"); e.call(false); go.call(0.1); p.weapon = 0; s.gear = {}; tell.call(); p.aim.update()
	tell.call(); A.dead = 5.0; p.aim.update(); e.call(true); p.deeds.command("use"); go.call(1.6); ok(Net.sent == 1 and not f._fruit.visible, "a bite: asked once, and gone at once"); go.call(1.0); tell.call(); ok(not f._fruit.visible, "the host may not have heard yet"); go.call(1.0); ok(Net.sent == 1, "asked once for good"); tell.call(); ok(f._fruit.visible, "it was not to be: there it hangs"); A.dead = 0.0; e.call(false); go.call(0.1)
	# eaten
	var said := []; var last := [""]; var clock := [0.0]; var hear := func(sec: float) -> void:
		for i in roundi(sec * 20.0):
			f.step(0.05); clock[0] += 0.05; if h._news and h._news.is_valid(): h._news.custom_step(0.05)
			if not h.banner.visible: last[0] = ""
			elif h.ban_t.text != last[0]: last[0] = h.ban_t.text; said.append([snappedf(clock[0], 0.1), h.ban_t.text, h.ban_s.text])
	t.hang = ["discernment", "shame", 2]; tell.call(); stand.call(2.0); var old := s.views.slow_state(); e.call(true); p.deeds.command("use"); go.call(1.45); ok(t.eaten.is_empty(), "not yet"); p.input.watch(); p.aim.update(); var t0 := Time.get_ticks_usec(); f.step(0.05); print("    the bite: %d us" % (Time.get_ticks_usec() - t0)); e.call(false); ok(t.eaten == {discernment = 1} and Net.sent == 2 and not f._fruit.visible, "eaten"); hear.call(1.0)
	var horn := AudioStreamPlayer.new(); w.add_child(horn); var full := [Sfx.muted, Sfx.bank, Sfx.flat]; Sfx.muted = false; Sfx.bank = {prophecy = [AudioStreamWAV.new()]}; Sfx.flat = [horn]; Sfx._last.erase("prophecy"); h.prophecy(3); hear.call(6.0); var early: bool = Sfx._last.has("prophecy"); hear.call(14.0); ok(not early and Sfx._last.has("prophecy"), "the fanfare of a rank waits with its banner")
	ok(said.map(func(row): return row[1]) == ["Ada did eat.", "Discernment", "Shame", Data.PROPHECIES[3].title] and said[1][2] == f.words("discernment") and said[2][2] == "Robes turn to fig leaves, for 20 minutes" and said[1][0] - said[0][0] > 3.0 and said[2][0] - said[1][0] > 3.4 and said[3][0] - said[2][0] > 3.4, "told one after the other, and a rank waits for it: %s" % [said]); ok(not h.banner.visible, "and then it is quiet")
	said.clear(); h.prophecy(4); hear.call(1.0); Sfx._last.erase("prophecy"); h.warn("serpent"); hear.call(1.0); h.warn("raid", [0]); hear.call(20.0); ok(said.map(func(row): return row[1]) == [Data.PROPHECIES[4].title, "SERPENT", "House of Hiddekel approaches", Data.PROPHECIES[4].title], "a warning does not wait, and what it cut off is said again: %s" % [said]); ok(not Sfx._last.has("prophecy"), "but not with the fanfare once more"); Sfx.muted = full[0]; Sfx.bank = full[1]; Sfx.flat = full[2]; horn.free(); h.big("A", "", UI.BONE, 1.0); h.banner.visible = false; h.big("B", "", UI.BONE, 1.0); ok(h.ban_t.text == "B" and h.banner.visible, "nobody waits for what is gone")
	old.parts.fruit.hang = ["discernment", 2]; w.on_message("state", old); ok(not f._fruit.visible and f.hang.is_empty(), "a state from before does not hang it up again"); t.curses.shame = 1191.0; tell.call()
	# the curses
	var q: Array = f._marks.shame; f.step(0.05); ok(q[0].visible and absf(f.curses.shame - 1190.9) < 2.0 and q[2].text.begins_with("19:5"), "counted down between two states: %s" % q[2].text); h._show_known(true); ok(h.keep_vitals and h.vit.visible, "and to be seen though no gauge asks for it")
	t.curses.sweat = 1300.0; tell.call(); f.step(0.05); ok(f._marks.sweat[0].get_index() < q[0].get_index() and not f._marks.toil[0].visible, "the longest first"); s.add_part("rest", Rest_.new()); s.mods_changed(); tell.call(); var left: float = f.curses.shame; f.step(1.0); ok(f.curses.shame == left and not w.figs.bare, "a curse that rests stands still and does nothing"); s.parts.erase("rest"); s.mods_changed(); tell.call(); ok(w.figs.bare, "and goes on after that")
	t.curses.clear(); tell.call(); f.step(0.05); h._show_known(true); ok(not q[0].visible and not h.keep_vitals and not w.figs.bare, "lifted"); Net.sim = null; w.free(); Settings.temp = was[0]
class Rest_ extends Part:
	func mod(key: String) -> float: return 0.0 if key == "wane" else 1.0
## What E does beside a friend, and what the row of keys says about lying down.
func test_carry_words() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var b := s.join(2, "Benjamin"); var ruin: Factory.B = r.put.call("turret", Vector2i(60, 60)); var tree: Factory.B = r.put.call("smelter", Vector2i(60, 70))
	var home: Factory.B = r.put.call("shack", Vector2i(60, 40)); p.view.dist = 4.4; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.2
	# where, from there in metres, what is there without a friend, and with one straight ahead of you but not under the crosshair. Under it, it is always the friend
	for q in [["home with a full pack", home, 5.4, 5, false, "Unload pack", "Unload pack"], ["a broken machine", ruin, 3.2, 0, true, "Mend everything near", "Mend everything near"], ["home, away from it", home, 5.4, 0, false, "Open the", "Carry Benjamin"], ["on the grass", null, 0.0, 0, false, "", "Carry Benjamin"], ["a machine", tree, 4.2, 0, false, "Refiner", "Refiner"]]:
		r.w.my_stat()[Rows.Crew.PACK] = {plate = q[3]} if q[3] else {}; ruin.hp = ruin.maxhp * (0.4 if q[4] else 1.0); r.w.fac.at(ruin.pos).hp = ruin.hp; var c: Vector2 = q[1].center() + Vector2(0, q[2]) if q[1] else Vector2(76, 77); if q[0] == "home, away from it": p.yaw = PI
		else: p.yaw = 0.0
		p.body_yaw = p.yaw; p.pos = s.terrain.at(c); p.vel = Vector3.ZERO
		for eyes in [true, false]:
			p.view.first_person = eyes; b.pos = p.pos + Vector3(30, 0, 0); r.go.call(0.9); var said: String = p.target.get("text", ""); ok(said.begins_with(q[5]) and (q[5] != "" or said == ""), "%s, eyes %s, nobody there: \"%s\"" % [q[0], eyes, said])
			b.pos = s.terrain.at(p.p2() + Vector2(p.fwd().x, p.fwd().z) * 1.5); r.go.call(0.8); said = p.target.get("text", ""); ok(said.begins_with("Carry Benjamin" if eyes else q[6]), "%s, eyes %s, a friend ahead: \"%s\"" % [q[0], eyes, said])
	s.leave(2)
	# in running water on your own feet, and nowhere else
	for x in 8: r.put.call("belt1", Vector2i(30 + x, 60))
	p.view.first_person = true; var row := func() -> String: r.w.hud._hint(); return r.w.hud.hint.text
	var says := "hold {kneel} lie down"; var wet: Vector3 = s.terrain.at(Vector2(61, 121)) + Vector3.UP * 0.4; p.pos = wet + Vector3(0, 0, 8); r.go.call(0.4); ok(not says in row.call(), "not on the grass: " + row.call())
	for sword in [1, 0]: p.pos = wet; p.weapon = sword; r.go.call(0.3); ok(row.call().ends_with(says), "in the water: " + row.call())
	p.builder.set_build("belt1"); ok(not says in row.call(), "not while you build"); p.builder.set_build(""); p.deeds.command("remove"); ok(not says in row.call(), "nor dismantle"); p.deeds.command("remove"); r.f._into(true); ok(not says in row.call(), "nor once you lie there"); r.f._stand(Vector3.ZERO); r.w.fac.remove(r.w.fac.at(Vector2i(30, 60)))
	ok(Pad.say("{kneel}") == "ALT", "on the keyboard"); Pad.on = true; ok(Pad.say("{kneel}") == ("R1 + L3" if Pad.sony else "RB + LS"), "on a controller: " + Pad.say("{kneel}")); Pad._down = {rb = "sneak", l3 = "run"}; ok(p.held("kneel"), "and these two do it"); Pad._down = {}; Pad.on = false
	_leave(r); r.w.queue_free(); await get_tree().process_frame
## The stone of a pattern and friends: hands that hold it lift nobody, and who is lifted holds on to it.
func test_carry_tablets() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var t: Feature = w.feature("tablets"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.view.first_person = true; p.view.own_blend = 1.0; p.yaw = 0.0; p.pitch = -0.1
	Stage.belt(s, "belt1", Vector2i(60, 40), Vector2i(62, 40)); s.parts.tablets._add(Pattern.take(s.fac, Rect2i(60, 40, 3, 1)), "Bo"); bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.4)); r.go.call(1.0); ok(p.target.get("use", "") == "lift", "with empty hands: %s" % p.target)
	t._take_up(1); r.go.call(0.5); ok(t.up == 1 and p.target.get("use", "") == "give", "with the stone: %s" % p.target); s.request(2, "lift", [1]); r.go.call(0.6); ok(p.on == -2 and t.up == 1 and p.tools.tool() == Figures.TABLETS and s.parts.tablets.up == {1: 1}, "on a shoulder it stays in hand: %d, %d, %d" % [p.on, t.up, p.tools.tool()]); ok(s.players[1].anim == Figures.CARRIED | Figures.TABLETS << 5, "and everybody sees it there: %d" % s.players[1].anim)
	ok(w.hud.hint.text.contains("{hit} lay") == false, "but there is nothing to do with it: %s" % w.hud.hint.text); s.request(2, "set_down", [s.players[1].pos]); r.go.call(0.6); ok(p.on == 0 and t.up == 1 and s.parts.tablets.list[0].whole, "and set down as well"); r.go.call(6.0)
	s.request(2, "lift", [1]); r.go.call(0.4); s.request(2, "throw", [s.players[1].pos, Vector3(0, 6, -11), 1]); r.go.call(0.2); ok(p.tumbling and t.up == 0 and p.tools.tool() == 0 and not s.parts.tablets.list[0].whole, "thrown it is gone at once: %d, %d" % [t.up, p.tools.tool()]); r.go.call(2.0)
	_leave(r); w.queue_free(); await get_tree().process_frame
## The dye and friends: a body that is not your own takes no colour, whoever hangs on you is not in your eye, and what hangs before you is put away.
func test_carry_dye() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = r.f; var dye: Feature = w.feature("dye"); var t: Feature = w.feature("tablets"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true
	var had = Settings.profile.look; Settings.profile.look = Look.to_text(Look.saint(1)); var plain := World.mine(); var home := p.pos; var hold := func(down: bool) -> void: r.key.call(KEY_U, down)
	p.view.first_person = true; p.view.own_blend = 1.0; p.pitch = -0.1; bo.pos = home + Vector3(1.2, 0, 0); r.go.call(1.0)
	# caught with the key held: over, also when it is let go up there or only once you are free again
	hold.call(true); r.go.call(0.4); ok(dye.held and dye.known, "held"); s.request(2, "lift", [1]); r.go.call(0.06); ok(p.on == -2 and not dye.held, "caught: over"); hold.call(false); r.go.call(0.1); ok(World.mine() == plain, "without a dye")
	hold.call(true); r.go.call(0.3); ok(not dye.held and p.on == -2, "nor does it begin on a shoulder"); s.request(2, "throw", [s.players[1].pos, Vector3(0, 9, -9), 1]); r.go.call(0.2); ok(p.tumbling and not dye.held, "still down when thrown"); hold.call(false); r.go.call(0.02); hold.call(true); r.go.call(0.3); ok(p.tumbling and not dye.held, "nor in the air"); hold.call(false); r.go.call(3.0); ok(p.hands() and World.mine() == plain, "nothing happened")
	hold.call(true); r.go.call(0.3); p.flight.fling(Vector3(0, 6, 0), p.pos); r.go.call(0.1); ok(not dye.held, "flung with it held: over"); hold.call(false); r.go.call(2.0)
	# afloat
	for x in 14: r.put.call("belt1", Vector2i(30 + x, 60))
	p.pos = s.terrain.at(Vector2(61, 121)) + Vector3.UP * 0.4; r.go.call(0.4); hold.call(true); r.go.call(0.2); ok(dye.held, "in the water on your feet"); f._into(true); r.go.call(0.06); ok(f.drift != null and not dye.held, "lying down ends it"); hold.call(false); r.go.call(0.02); hold.call(true); r.go.call(0.3); ok(f.drift != null and not dye.held, "nor does it begin afloat"); hold.call(false); f._stand(Vector3.ZERO); r.go.call(0.5); ok(World.mine() == plain, "and the robe is as it was")
	# somebody on your own shoulder is not what you look at, and stays there
	p.pos = home; p.vel = Vector3.ZERO; r.go.call(7.0); bo.pos = p.pos + p.fwd() * 1.4; r.go.call(0.8); w.looks[2] = Look.dyed(Look.saint(3), Color("b06a90")); f.take_up(2, "lift", Data.CARRY.pace); r.go.call(0.4); ok(bo.on == -1, "Bo is up"); hold.call(true); var seen := 0
	for yaw in 12: p.yaw = yaw * TAU / 12.0; r.go.call(0.3); seen += int(dye.person(p.cam.global_position, -p.cam.global_basis.z) == 2)
	ok(seen == 0, "the one on your shoulder is in the way %d times of 12" % seen); ok(dye.held and dye.known, "the garden is seen past them"); var c: Color = dye.colour; hold.call(false); r.go.call(0.1); ok(Look.robe_of(World.mine()) == c and bo.on == -1 and p.manner == Figures.CARRY, "taken, and Bo is still up"); f._put(p.pos + p.fwd()); r.go.call(0.3)
	# who lies in a stream is there where they lie, not where they would stand
	bo.anim = Figures.FLOAT; bo.pos = p.pos + Vector3(0, 0.3, -3); r.go.call(1.0); var at: Vector3 = w.ents.people[2].at; var o := p.pos + Vector3.UP * 1.7; ok(dye.person(o, (at + Vector3.UP * 0.1 - o).normalized()) == 2 and dye.person(o, (at + Vector3.UP * 1.5 - o).normalized()) == 0, "a floating friend: %d, above them %d" % [dye.person(o, (at + Vector3.UP * 0.1 - o).normalized()), dye.person(o, (at + Vector3.UP * 1.5 - o).normalized())]); bo.pos = home + Vector3(60, 0, 0); bo.anim = 0
	# a tablet that hangs, or the frame to carve one, is put away as a plan is. The stone in your hands stays
	Stage.belt(s, "belt1", Vector2i(60, 40), Vector2i(62, 40)); s.parts.tablets._add(Pattern.take(s.fac, Rect2i(60, 40, 3, 1)), "Bo"); r.go.call(0.3); t._take_up(1); r.go.call(0.4); t.press(); r.go.call(0.6); ok(t.mode == t.HANG, "it hangs"); hold.call(true); r.go.call(0.3); ok(t.mode == t.NONE and dye.held and dye.known and t.up == 1, "put away, the stone is not: %d, %s, %d" % [t.mode, dye.held, t.up])
	# and the mouse takes the colour that is there, it does not hang the pattern over it. Nor does it throw, dig or strike
	w.wear(Look.saint(1)); r.go.call(0.3); var there: Color = dye.colour; p.deeds.press(); p.deeds.release(); ok(t.mode == t.NONE and t.up == 1 and not dye.held and Look.robe_of(World.mine()) == there and there != Look.robe_of(plain), "dyed: mode %d, held %s" % [t.mode, dye.held]); var worn := World.mine(); r.go.call(0.3); hold.call(false); r.go.call(0.1); ok(World.mine() == worn, "once"); p.deeds.press(); r.go.call(0.1); p.deeds.release(); ok(t.mode == t.HANG, "without the key it hangs"); t.unhang()
	t._put_down(); r.go.call(0.3); for wp: int in [0, 1]: w.wear(Look.saint(1)); p.weapon = wp; hold.call(true); r.go.call(0.02); p.deeds.press(); p.deeds.release(); ok(dye.held and World.mine() == plain, "no colour yet"); r.go.call(0.4); p.deeds.press(); ok(not p.lmb and not dye.held and World.mine() != plain, "with bare hands and a sword: %s" % p.lmb); p.deeds.release(); hold.call(false); r.go.call(0.2)
	Settings.profile.look = had; _leave(r); w.queue_free(); await get_tree().process_frame
## A friend beside the tree, on a shoulder, in the air: who eats has both hands free, and nobody flies through the trunk.
func test_carry_fruit() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var t: Fruit = s.parts.fruit; var f: Feature = w.feature("fruit"); var c: Feature = w.feature("carry"); var a: Sim.P = s.players[1]; var bo := s.join(2, "Bo"); bo.fair = true; a.fair = true; s.rules.pranks = true
	t.hang = ["discernment", "shame", 1]; r.go.call(0.3); var hang: Vector3 = f._fruit.transform * f.HEART; var out := (Vector2(hang.x, hang.z) - t.at).normalized(); var along := out.orthogonal()
	var stand := func(friend: Vector2) -> void: p.pos = s.terrain.at(Vector2(hang.x, hang.z) + out * 1.8); p.vel = Vector3.ZERO; bo.pos = s.terrain.at(p.p2() - out * 1.0 + friend); r.go.call(0.8); var d: Vector3 = hang - (p.pos + Vector3.UP * 1.7); p.yaw = atan2(-d.x, -d.z); p.body_yaw = p.yaw; p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); r.go.call(0.1)
	p.view.first_person = true; p.view.own_blend = 1.0
	# beside each other
	stand.call(along * 0.9); ok(p.target.get("use", "") == "bite", "a friend beside the tree is not in the way of the fruit: %s" % [p.target]); p.yaw += 0.7; r.go.call(0.1); var other: String = p.target.get("use", ""); p.yaw -= 1.4; r.go.call(0.1); ok("lift" in [other, p.target.get("use", "")], "look at them and it is them: %s, %s" % [other, p.target])
	# hands that are full
	stand.call(along * 0.9); c.take_up(2, "lift", Data.CARRY.pace); r.go.call(0.3); ok(bo.on == -1 and p.target.get("use", "") == "set_down" and not f._plate.visible, "with a friend on the shoulder E sets them down: %s" % [p.target]); c._put(p.pos + p.fwd().cross(Vector3.UP) * 1.2); r.go.call(0.4); ok(p.target.get("use", "") == "bite", "and then it is the fruit: %s" % [p.target])
	p.tools.extra = 5; ok(f.aim(p.cam.global_position, -p.cam.global_basis.z).is_empty(), "nor with a stone in them"); p.tools.extra = 0
	# caught while eating
	r.go.call(7.0); stand.call(along * 0.9); r.key.call(KEY_E, true); p.deeds.command("use"); r.go.call(1.0); ok(f._on and f.hold > 0.8, "eating: %.2f" % f.hold); s.request(2, "lift", [1]); r.go.call(0.1); ok(p.on == -2 and f.hold == 0.0 and not f._ring.visible and not f._plate.visible, "caught: over"); r.go.call(2.0); ok(t.eaten.is_empty() and f._fruit.visible, "and nothing is eaten up there")
	s.request(2, "throw", [a.pos, Vector3(0, 8, 0), 1]); r.go.call(0.4); ok(p.tumbling and f.hold == 0.0, "nor in the air with the key still down"); r.key.call(KEY_E, false); r.go.call(3.0); ok(p.hands() and t.eaten.is_empty(), "down again")
	# the trunk stops a flight
	var near := [INF]; for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0); p.flight.fling(Vector3(-d.x * 11.0, 4.0, -d.y * 11.0), s.terrain.at(t.at + d * 6.0) + Vector3.UP * 1.4); r.go.call(1.6, func(): near[0] = minf(near[0], p.p2().distance_to(t.at)))
	ok(near[0] > 0.9 and near[0] < 2.0, "flung at the trunk from eight sides, no nearer than %.2f m" % near[0]); ok(p.grounded and not p.tumbling, "and each time down again")
	# in fig leaves on a shoulder, with a dye that outlives them
	var blue := Color("5f8fd0"); w.looks[2] = Look.dyed(Look.saint(3), blue); w.ents.dress(2); while not w.figs.dressed(): OS.delay_msec(5); w.figs._arrive()
	var fig: int = w.ents.people[2].fig; var R := Look.PARTS.keys().find(Look.ROBE); var had: int = w.figs.worn_by[fig].parts[R]; t.curses.shame = 600.0; stand.call(along * 0.9); c.take_up(2, "lift", Data.CARRY.pace); r.go.call(0.4); ok(bo.on == -1 and w.figs.worn_by[fig].parts[R] == w.figs.made.robe_leaves, "leaves up there as well"); w.looks[2] = Look.dyed(w.looks[2], Color("b06a90")); w.ents.dress(2); t.curses.clear(); r.go.call(0.4)
	ok(bo.on == -1 and w.figs.worn_by[fig].parts[R] == had and Look.robe_of(w.figs.look_of(fig)) == Color("b06a90"), "the robe is back in the colour it took meanwhile")
	var sewn: Node = load(Models.path("wear/robe_leaves")).instantiate(); var of := []; for m: MeshInstance3D in sewn.find_children("*", "MeshInstance3D", true, false): for i in m.mesh.get_surface_count(): of.append(m.mesh.surface_get_material(i).resource_name)
	sewn.free(); ok(of.size() > 2 and not of.any(func(q): return Mats.DYE.has(q) and q != "skin"), "nothing on the leaves takes a dye: %s" % [of])
	_leave(r); w.queue_free(); await get_tree().process_frame
## Hands, shoulder, stream and Tower through the real client. The other one is a person of the host's own making.
func test_carry_ride() -> void:
	var s := Sim.new(5); Stage.rich(s, 9, false); s.trust = true; var a := s.join(1, "Asher"); var b := s.join(2, "Benjamin"); var C := Data.CARRY; Settings.temp = true
	# a stream of 8 tiles into a crate, one into a Tower, a mast
	var T := Vector2i(35, 35); for x in 8: s.fac.add("belt1", T + Vector2i(x, 0), 0); s.fac.add("belt1", T + Vector2i(x, 8), 0)
	s.fac.add("crate", T + Vector2i(8, 0), 0); var tower := s.fac.add("seller", T + Vector2i(8, 7), 0); var mast := s.fac.add("mast", T + Vector2i(-12, 0), 0)
	ok(tower != null and mast != null, "a place to try it"); var home := s.terrain.at(Vector2(T) * 2.0 + Vector2(6, 7)); a.pos = home; b.pos = home + Vector3(0, 0, -1.6); b.pos.y = s.terrain.height(b.pos.x, b.pos.z)
	Net.sim = s; Net.ready_peers = {}; var mute := [false]; var w := World.new(); add_child(w); w.set_process(false)
	var lost := []; s.emit = func(m, d, goal = 0):
		if not (goal in [0, 1] or goal < -1): return
		if mute[0]: lost.append([m, d])
		else: w.on_message(m, d)
	var hi := s.views.welcome(1); hi.you = 1; hi.pos = home; w.setup(hi); var p := w.player; var v := w.ents; var f: Feature = w.feature("carry"); var clock := [1.0, 0.0]
	var saw := {jump = 0.0, last = Vector3.INF, own = 0.0, was = Vector3.INF, cam = 0.0, eye = Vector3.INF}
	var go := func(sec: float) -> void:
		for i in roundi(sec / 0.02):
			clock[0] += 0.02; clock[1] += 0.02; b.stamp = clock[0]; if clock[1] >= 0.0999: clock[1] = 0.0; s.tick(); w.on_message("state", s.views.slow_state())
			if p.on == 0: a.pos = p.pos; a.yaw = p.body_yaw; a.anim = p.anim
			v.crowd(Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))); w._process(0.02); w.hud._frame(0.02)
			if v.people.has(2) and v.people[2].has("at"): var spot: Vector3 = v.people[2].at; if saw.last.is_finite(): saw.jump = maxf(saw.jump, spot.distance_to(saw.last)); saw.last = spot
			if saw.was.is_finite(): saw.own = maxf(saw.own, p.pos.distance_to(saw.was)); saw.was = p.pos
			if saw.eye.is_finite(): saw.cam = maxf(saw.cam, p.cam.global_position.distance_to(saw.eye))
			saw.eye = p.cam.global_position
	var press := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	var look := func(spot: Vector3) -> void: var d: Vector3 = spot - (p.pos + Vector3.UP * 1.7); p.yaw = atan2(-d.x, -d.z); p.body_yaw = p.yaw; p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.control = true; p.pos = home; await get_tree().process_frame; look.call(b.pos + Vector3.UP); go.call(0.5)
	ok(p.target.get("use", "") == "lift" and p.target.text == "Carry Benjamin" and p.target.by == "carry", "somebody to carry: %s" % [p.target]); p.yaw += 1.2; go.call(0.1); ok(p.target.get("use", "") != "lift", "only who you look at")
	var near_: bool = p.view.first_person; p.view.first_person = false; p.view.dist = 6.0; p.yaw -= 1.2; p.pitch = -0.1; go.call(1.0); ok(p.target.get("use", "") == "lift", "from behind as well"); p.yaw += 1.2; go.call(0.3); ok(p.target.get("use", "") != "lift", "but not to the side"); p.view.first_person = near_; go.call(1.0)
	look.call(b.pos + Vector3.UP); b.fair = false; go.call(0.2); ok(p.target.get("use", "") != "lift", "nor who has opted out"); b.fair = true; go.call(0.2)
	# up, seen in the same frame, though the host takes its time
	mute[0] = true; Net.sim = Sim.new(6); p.deeds.command("use"); ok(v.people[2].on == -1 and p.manner == Figures.CARRY and p.bound and p.pace == C.pace and f.busy(), "on your shoulder at once"); v.own(0.02); ok(v.people[2].at.y > p.pos.y + 1.2, "and drawn there")
	go.call(0.3); ok(v.people[2].on == -1, "while the host thinks"); go.call(0.5); ok(v.people[2].on == 0 and not p.bound and p.pace == 1.0 and p.manner == 0 and not f.busy(), "it says nothing: all back"); mute[0] = false; Net.sim = s; a.seq = Net.sent
	go.call(0.3); look.call(b.pos + Vector3.UP); go.call(0.1); p.deeds.command("use"); ok(b.on == -1, "asked and done"); go.call(0.2); ok(p.anim == Figures.CARRY and p.target.use == "set_down", "hands full"); ok(w.hud.prompt.visible and not w.hud.prompt_g.visible, "a prompt without a bar")
	p.builder.set_build("belt1"); p.deeds.command("remove"); p.deeds.command("roll"); p.deeds.command("swap"); p.deeds.raise_guard(true); ok(p.builder.build == "" and not p.builder.removing and p.dodge_t == 0.0 and not p.rmb, "no building, rolling or guarding"); p.deeds.raise_guard(false)
	press.call(KEY_W, true); p.yaw = PI; var from := p.pos; go.call(0.2); from = p.pos; var worst := 0.0
	for i in 50: go.call(0.02); worst = maxf(worst, v.people[2].at.distance_to(v.seat_at(-1, 0, 2).origin))
	var ran := p.pos.distance_to(from); ok(ran > 1.5 and ran <= Data.PACE.walk * C.pace + 0.05, "slowly: %.2f m in a second" % ran); ok(worst < 0.15, "never off the shoulder: %.3f" % worst); press.call(KEY_W, false); go.call(0.2)
	# down again
	p.deeds.command("use"); ok(b.on == 0 and b.pos.distance_to(p.pos) < 1.3 and v.people[2].on == 0 and not p.bound, "set down a step ahead"); b.anim = 0; go.call(0.3); look.call(b.pos + Vector3.UP); go.call(0.2); ok(p.target.get("use", "") != "lift", "and they rest"); go.call(6.0); look.call(b.pos + Vector3.UP); go.call(0.1); ok(p.target.get("use", "") == "lift", "for six seconds")
	# thrown: their own machine is a quarter of a second behind
	p.deeds.command("use"); go.call(0.3); saw.last = Vector3.INF; saw.jump = 0.0; p.yaw = PI; p.body_yaw = PI; go.call(0.1); p.deeds.press(); p.deeds.release(); ok(b.on == 0 and v.over.has(2) and v.over[2][3] == Figures.TUMBLE and p.act == 0 and not p.lmb, "off they go"); var at: Vector3 = b.pos; var fly: Vector3 = p.fwd() * C.throw.x + Vector3.UP * C.throw.y
	for i in 100:
		if i > 12: b.anim = Figures.TUMBLE; at += fly * 0.02; fly.y -= Player.G * 0.02; at.y = maxf(at.y, s.terrain.height(at.x, at.z)); if at.y <= s.terrain.height(at.x, at.z): fly = Vector3.ZERO; b.anim = 0
		b.pos = at; go.call(0.02)
	ok(saw.jump < 0.35, "nobody jumps: %.2f m in a frame" % saw.jump); ok(not v.over.has(2) and v.people[2].at.distance_to(b.pos) < 0.3 and v.people[2].at.distance_to(p.pos) > 4.0, "and lie where they fell")
	# carried yourself, by the host's word
	p.pos = home; b.pos = home + Vector3(1, 0, 0); b.anim = Figures.CARRY; go.call(1.0); p.weapon = 1; saw.cam = 0.0; s.request(2, "lift", [1]); ok(p.on == -2, "lifted"); go.call(0.3); ok(saw.cam < 0.6, "the view glides up there: %.2f m in a frame" % saw.cam); ok(p.anim == Figures.CARRIED and p.pos.y > b.pos.y + 1.2 and p.pos.distance_to(b.pos) < 1.8, "over their shoulder: %s" % (p.pos - b.pos)); ok(p.target.get("text", "") == "{jump} break free from Benjamin" and w.hud.prompt_g.visible, "told how to get off, and from whom: %s" % p.target.get("text", "")); b.name = "Ben{use}"; go.call(0.2); ok(p.target.get("text", "") == "{jump} break free from Benuse", "a name is no key: %s" % p.target.get("text", "")); b.name = "Benjamin"; go.call(0.1); ok(not p.afoot() and not p.hands(), "no hands")
	p.deeds.command("use"); p.deeds.press(); p.deeds.release(); ok(p.on == -2 and p.act == 0, "nothing else helps"); for i in 5: p.deeds.command("jump")
	ok(p.on == -2 and p.target.bar < 0.1, "five kicks"); go.call(0.02); ok(p.target.bar > 0.8, "the bar says how far"); p.deeds.command("jump"); ok(p.on == 0 and a.on == 0 and p.vel.y <= 0.0, "the sixth: free on both sides at once"); go.call(0.6); ok(p.grounded and p.anim & 31 != Figures.CARRIED and not f.busy(), "on your feet")
	go.call(6.2); p.pos = home; b.pos = home + Vector3(1, 0, 0); go.call(0.3); s.request(2, "lift", [1]); go.call(7.5); ok(p.on == -2, "held on"); go.call(0.9); ok(p.on == 0, "after eight seconds in any case"); go.call(6.2)
	# help: whoever has fallen lies there quietly
	p.pos = home; go.call(0.1); s.parts.carry.lift(b, a, true); go.call(0.3); ok(p.on == -2 and p.seat == Sim.HELPED and p.target.is_empty() and v.people[1].on == -2, "carried home, nothing to say"); for i in 8: p.deeds.command("jump")
	ok(p.on == -2, "nor to kick"); s.seats.let_go(a, home); go.call(0.3); ok(p.on == 0, "set down"); b.pos = home + Vector3(0, 0, -1.2); b.anim = 0; b.dead = 5.0; ok(s.parts.carry.lift(a, b, true), "and the other way round"); go.call(0.3); ok(v.people[2].on == -1 and p.pace == C.help and p.manner == Figures.CARRY and p.target.get("use", "") == "set_down" and not v.people[2].at.is_equal_approx(b.pos), "a fallen friend on your own shoulder"); p.deeds.press(); p.deeds.release(); ok(b.on == -1, "never thrown"); p.deeds.command("use"); ok(b.on == 0, "but set down"); b.dead = 0.0; go.call(0.3)
	# thrown yourself, into the stream
	s.parts.carry.rest.clear(); s.parts.carry.row.clear(); b.pos = home + Vector3(1, 0, 0); go.call(0.3); s.request(2, "lift", [1]); go.call(0.3); ok(p.on == -2, "up again"); var stream := Vector2(T) * 2.0 + Vector2(3, 1); var to := s.terrain.at(stream); var start: Vector3 = p.pos; saw.was = Vector3.INF; saw.own = 0.0
	var t_ := 0.9; s.request(2, "throw", [start, Vector3((to.x - start.x) / t_, 7.0, (to.z - start.z) / t_)]); ok(p.tumbling and p.anim == 0 or p.manner == Figures.TUMBLE, "head over heels"); go.call(0.4); ok(p.tumbling and p.pos.y > start.y and f.busy(), "through the air"); go.call(1.0)
	ok(f.drift != null and p.manner == Figures.FLOAT and absf(p.pos.z - to.z) < 0.1, "down in the stream: %s" % [p.pos - to]); ok(saw.own < 0.6, "without a jump: %.2f" % saw.own); ok(v.middle(v.people[1]).y < p.pos.y + 0.2 and v.face(v.people[1]).distance_to(p.pos) < 1.0, "the light lies down too"); ok(p.target.get("text", "") == "{walk} stand up", "and how to get out"); var x0 := p.pos.x; go.call(1.0); ok(absf(p.pos.x - x0 - 4.0) < 0.3, "as fast as the water: %.2f" % (p.pos.x - x0))
	p.deeds.command("jump"); ok(f.drift == null and p.manner == 0 and not p.bound, "up"); go.call(0.5)
	# down by yourself, to the crate
	p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; p.vel = Vector3.ZERO; go.call(0.1); press.call(KEY_ALT, true); go.call(0.4); ok(f.drift == null, "kneeling is not lying yet"); go.call(0.3); ok(f.drift != null, "now it is"); press.call(KEY_ALT, false)
	saw.was = Vector3.INF; saw.own = 0.0; go.call(4.3); ok(f.drift == null and not s.parts.carry.gone.has(1) and p.pos.distance_to(to) > 8.0 and absf(p.pos.z - to.z) > 0.9, "a crate takes nobody: aside: %s" % [p.pos - to]); ok(saw.own < 0.6, "smoothly: %.2f" % saw.own)
	# turned underneath, through a burrow, and struck
	p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); go.call(0.4); while fposmod(p.pos.x, 2.0) > 0.12: go.call(0.02)
	var under: Factory.B = w.fac.at(Factory.tile(p.pos)); saw.was = p.pos; saw.own = 0.0; var steep := 0.0; w.fac.set_rot(under, 1)
	for i in 20: go.call(0.02); steep = maxf(steep, saw.own)
	ok(steep < 0.25, "a stream turned underneath takes you round, not across: %.2f m in a frame" % steep); w.fac.set_rot(under, 0); if f.drift: f._stand(Vector3.ZERO)
	for x in [2, 6]: var o: Factory.B = w.fac.at(T + Vector2i(x, 0)); w.gone(o.id, false, true); w.placed([900 + x, "tunnel", T + Vector2i(x, 0), 0, 50.0, "", ""], false)
	go.call(0.3); p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); var deep := 0; var eye := 9.0; saw.was = p.pos; saw.own = 0.0
	@warning_ignore("standalone_ternary")
	for i in 150: go.call(0.02); if f.drift and f.drift.under: deep += 1; ok(p.pos.y < s.terrain.height(p.pos.x, p.pos.z) - 2.0, "below") if deep == 5 else null; eye = minf(eye, p.cam.global_position.y - s.terrain.height(p.cam.global_position.x, p.cam.global_position.z)) if deep > 5 else eye
	ok(deep > 34 and deep < 46 and eye > 0.2, "under the ground for %d frames, the camera never: %.2f" % [deep, eye]); ok(p.pos.y > s.terrain.height(p.pos.x, p.pos.z) - 0.1, "and up again"); ok(saw.own < 1.2, "down and up again without a jump: %.2f m in a frame" % saw.own)
	if f.drift: f._stand(Vector3.ZERO)
	go.call(1.0); p.pos = s.terrain.at(Vector2(T) * 2.0 + Vector2(5, 17)) + Vector3.UP * 0.4; go.call(0.1); f._into(true); go.call(0.2); ok(f.drift != null, "in the other one"); w.on_message("hurt", [5.0, Vector2.ZERO]); go.call(0.04); ok(f.drift == null and not p.bound, "a blow ends it"); go.call(0.5)
	# sold
	p.pos = s.terrain.at(Vector2(T) * 2.0 + Vector2(11, 17)) + Vector3.UP * 0.4; go.call(0.1); f._into(true); var had := s.credits; go.call(3.0); ok(s.credits == had + C.silver and s.parts.carry.gone.has(1) and v.over.get(1, [0]) == [] and p.focus.is_finite() and p.focus.y > s.terrain.height(p.focus.x, p.focus.z) + 8.0, "sold, and gone from sight"); w.aura._process(0.0); ok(w.aura.multimesh.visible_instance_count == 2, "their light with them"); ok(f.busy() and p.target.is_empty(), "hands off")
	go.call(1.6); ok(not v.over.has(1) and not s.parts.carry.gone.has(1) and p.tumbling and p.pos.y > s.terrain.height(p.pos.x, p.pos.z) + 5.0, "out of the sky"); go.call(4.0); ok(p.grounded and not p.bound and p.hands() and p.p2().distance_to(mast.center()) < 9.0 and s.fac.at(Factory.tile(p.pos)) == null and s.players[1].hp == Data.PLAYER_HP, "beside the mast, unhurt: %s" % (p.p2() - mast.center()))
	p.pos = s.terrain.at(Vector2(T) * 2.0 + Vector2(11, 17)) + Vector3.UP * 0.4; go.call(0.1); had = s.credits; f._into(true); go.call(3.4); ok(s.credits == had and f.drift == null and not v.over.has(1), "not twice in two minutes: spat out"); go.call(1.0); ok(p.hands(), "free")
	# whom you look at from behind: not who stands beside you while you look at a machine, and a vehicle goes first
	if f.drift: f._stand(Vector3.ZERO)
	var flat := func(at_: Vector3) -> Vector3: at_.y = s.terrain.height(at_.x, at_.z); return at_
	var lone := func() -> void: s.seats.let_go(b); p.unbind(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); f.rest.clear(); s.parts.carry.chain.clear(); f.chain.clear(); p.vel = Vector3.ZERO; b.anim = 0; b.stamp = clock[0]
	var works := s.fac.add("smelter", T + Vector2i(2, -4), 0); w.placed([works.id, works.type, works.pos, works.rot, works.hp, "", ""], false); lone.call(); p.pos = flat.call(Vector3(works.center().x, 0, works.center().y + 4.2)); p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.2; p.view.dist = 4.4; p.weapon = 0
	for third in [true, false]:
		p.view.first_person = not third
		for o: Vector2 in [Vector2(30, 0), Vector2(1.0, 0), Vector2(-1.0, 0), Vector2(1.3, 0), Vector2(0, 1.5), Vector2(0.5, 1.8), Vector2(0, 2.0), Vector2(-0.9, -0.5)]:
			b.pos = flat.call(p.pos + Vector3(o.x, 0, o.y)); go.call(0.8); ok(p.target.get("use", "") == "panel", "%s, a friend at %s: the machine you look at, not %s" % ["from behind" if third else "through your eyes", o, p.target.get("text", "")])
	p.view.first_person = false; var side: Vector3 = (p.cam.global_position - p.pos).slide(Vector3.UP); go.call(0.8); side = Vector3((p.cam.global_position - p.pos).x, 0, 0); b.pos = flat.call(p.pos + side + Vector3(0, 0, -1.4)); go.call(0.5); ok(p.target.get("use", "") == "lift", "the crosshair on the friend: the friend, %s" % [p.target.get("text", "")])
	v.view[77] = {id = 77, kind = "harvester", sub = "", driver = 0, state = "", x = 0.0, pos = p.p2() + Vector2(6, 0)}; p.aim.update(); ok(p.target.get("use", "") == "enter" and p.target.id == 77, "a harvester within reach goes first"); v.view[77].pos = p.p2() + Vector2(20, 0); p.aim.update(); ok(p.target.get("use", "") == "lift", "not one far away"); v.view.erase(77)
	p.yaw = PI; p.body_yaw = PI; p.pitch = -0.1; b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.8); ok(p.target.get("use", "") == "lift", "straight ahead of the body, with nothing else there"); p.view.first_person = true
	# both hands full: the pick is out of them, and one text is enough
	lone.call(); p.pos = home; p.yaw = 0.0; p.body_yaw = 0.0; b.pos = flat.call(home + Vector3(0, 0, -1.4)); go.call(0.5); p.weapon = 2; p.deeds.press(); go.call(0.4); ok(p.lmb, "digging"); f.take_up(2, "lift", C.pace); ok(b.on == -1 and not p.lmb, "nothing stays pressed"); var dug: float = p.tools.mine_t; go.call(0.4); ok(p.tools.mine_t <= dug and p.anim & 31 == Figures.CARRY, "no digging with full hands"); p.deeds.release(); p.weapon = 0
	w.hud._hint(); ok(w.hud.hint.text == "{hit} throw" and p.target.text == "Set down", "said once: %s" % w.hud.hint.text); s.seats.let_go(b); go.call(0.8); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); b.dead = 5.0; s.parts.carry.lift(a, b, true); go.call(0.3); w.hud._hint(); ok(w.hud.hint.text == "", "nothing twice for the fallen: %s" % w.hud.hint.text); s.seats.let_go(b); b.dead = 0.0; go.call(0.3)
	# below nobody gets at you and nothing brings you up before the far end
	b.pos = home + Vector3(30, 0, 0)
	for how in ["jump", "blow", "enemy"]:
		lone.call(); p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); for i in 100: go.call(0.02); if f.drift == null or f.drift.under: break
		go.call(0.2); ok(f.drift != null and f.drift.under, "below"); var life: float = w.my_stat()[Rows.Crew.HP]
		match how:
			"jump": p.deeds.command("jump")
			"blow": w.on_message("hurt", [5.0, Vector2.ZERO])
			"enemy": w.struck([5.0, p.p2() + Vector2(1, 0), true, 0, 0.0])
		go.call(0.04); ok(f.drift != null and f.drift.under and p.pos.y < s.terrain.height(p.pos.x, p.pos.z) - 2.0, "still below: " + how); ok(how != "enemy" or w.my_stat()[Rows.Crew.HP] == life, "and unhurt"); for i in 100: go.call(0.02); if f.drift == null or not f.drift.under: break
		ok(p.p2().distance_to(w.fac.at(T + Vector2i(6, 0)).center()) < 1.2, "up at the far end: %s" % how); go.call(0.2); if f.drift: f._stand(Vector3.ZERO)
	# thrown on a bad line. Their own machine flies `late` seconds behind yours: nobody goes backwards, nobody jumps
	var hurl := func(late: float, walk: bool, how := "") -> Dictionary:
		lone.call(); p.view.first_person = true; p.pos = flat.call(home + Vector3(0, 0, 14)); p.yaw = PI; p.body_yaw = PI; b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.8); f.take_up(2, "lift", C.pace); go.call(0.5); if walk: press.call(KEY_W, true); go.call(0.6)
		var going := Vector3(p.vel.x, 0, p.vel.z); if how == "loose": mute[0] = true; s.parts.carry._loose(b); mute[0] = false   # free a moment before the throw arrives
		if how == "struck": mute[0] = true; lost.clear(); s.harm.take_hit(b, 1.0, Vector2.ZERO, true, "")
		p.deeds.press(); p.deeds.release(); mute[0] = false; var from_ := b.pos; var r := {on = b.on, back = 0.0, step = 0.0, up = 0.0, slow = 0.0}; var q: Vector3 = b.pos; var z0 := q.z; var go_: Vector3 = p.fwd() * C.throw.x + Vector3.UP * C.throw.y + going; var far := 0.0; var was: Vector3 = v.people[2].at; r.most = Vector2(go_.x, go_.z).length() * 0.02
		for i in 170:
			if i * 0.02 < late: b.anim = Figures.CARRIED; b.pos = q - going * (late - i * 0.02)   # there you still carry them, and have not come as far
			else:
				b.anim = Figures.TUMBLE; go_.y -= Player.G * 0.02; if how == "hit" and q.z - z0 > 4.0: go_ = Vector3(0, go_.y, 0)
				q += go_ * 0.02; var g: float = s.terrain.height(q.x, q.z); if q.y <= g: q.y = g; go_ = Vector3.ZERO; b.anim = 0
				b.pos = q
			if how == "caught" and i == 40: s.seats.hold(b, -1, 0)
			if how == "dead" and i == 25: b.dead = 5.0
			if b.dead: go_ = Vector3(0, go_.y, 0); b.anim = 0
			if how in ["loose", "struck"]: q = from_; b.pos = q; b.anim = 0; if i == roundi(late * 50.0): for l in [["loose", [2]]] if how == "loose" else lost.filter(func(l): return l[0] == "missed"): w.on_message(l[0], l[1])
			go.call(0.02); var now_: Vector3 = v.people[2].at; far = maxf(far, now_.z); r.far = far - z0; if v.over.has(2): r.until = i * 0.02
			r.back = maxf(r.back, far - now_.z); r.step = maxf(r.step, Vector2(now_.x - was.x, now_.z - was.z).length()); r.up = maxf(r.up, absf(now_.y - was.y)); was = now_
		if walk: press.call(KEY_W, false)
		r.off = was.distance_to(q); r.over = v.over.has(2); r.way = was.z - z0; return r
	for late in [0.1, 0.2, 0.3, 0.4, 0.5]:
		for walk in [false, true]:
			var r: Dictionary = hurl.call(late, walk); ok(r.on == 0 and r.way > 6.0, "a throw, %.1f m" % r.way); ok(r.back < 0.05, "%.1f s late, walking %s: %.2f m backwards" % [late, walk, r.back]); ok(r.step < r.most + 0.03 and r.up < 0.35, "no jump: %.2f m of %.2f in a frame, %.2f up or down" % [r.step, r.most, r.up]); ok(not r.over and r.off < 0.1, "and their own again: %.2f m off" % r.off)
	var hit: Dictionary = hurl.call(0.2, false, "hit"); ok(hit.step < 0.32 and not hit.over and hit.off < 0.1, "they ran into something you do not see: over to them, %.2f m in a frame, %.2f off" % [hit.step, hit.off]); hurl.call(0.2, false, "caught"); ok(b.on == -1 and not v.over.has(2) and v.people[2].at.distance_to(v.seat_at(-1, 0, 2).origin) < 0.2, "caught again: on the shoulder"); s.seats.let_go(b); go.call(0.5)
	for how in ["loose", "struck"]: hit = hurl.call(0.2, false, how); ok(hit.on == 0 and hit.far < 5.0 and hit.until < 0.8 and hit.off < 0.1 and hit.step < 0.45, "the host says they were free already (%s): back at once, not at the end: %.1f m away, %.1f s, %.2f m in a frame" % [how, hit.far, hit.until, hit.step])
	ok(f.rest.get(2, 0.0) <= f._now, "a blow is no rest")
	# one prank, however often they are caught: nobody is offered whom the host would refuse
	lone.call(); p.view.first_person = true; p.pos = flat.call(home + Vector3(0, 0, 14)); p.yaw = PI; p.body_yaw = PI; var toss := func() -> void: f.take_up(2, "lift", C.pace); go.call(0.3); p.deeds.press(); p.deeds.release(); b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); b.anim = 0
	var offered := func() -> bool: go.call(0.1); return p.target.get("use", "") == "lift"
	b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.5); toss.call(); go.call(3.4); ok(offered.call(), "caught"); toss.call(); go.call(3.5); ok(offered.call(), "7.7 s after the first lift"); go.call(0.5); ok(not offered.call(), "8 s: nobody any more"); f.chain.clear(); go.call(0.6); ok(not offered.call(), "nor for whoever joins now"); go.call(0.7); ok(not offered.call(), "5.7 s after the throw"); go.call(0.6); ok(offered.call(), "and again")
	toss.call(); go.call(3.4); ok(offered.call(), "caught once more"); f.take_up(2, "lift", C.pace); go.call(0.3); p.deeds.command("use"); ok(b.on == 0, "set down"); go.call(0.5); ok(not offered.call(), "the second rest"); go.call(10.8); ok(not offered.call(), "lasts longer"); go.call(1.0); ok(offered.call(), "twelve seconds")
	# and in their hands yourself: the bar goes on where it was
	lone.call(); s.parts.carry.chain.clear(); p.pos = home; b.pos = flat.call(home + Vector3(1, 0, 0)); go.call(0.5); s.request(2, "lift", [1]); go.call(2.0); for i in 2: p.deeds.command("jump")
	go.call(0.1); s.request(2, "throw", [p.pos, Vector3(0, 5, 0), 1]); go.call(2.0); p.pos = flat.call(home + Vector3(0, 0, 0.5)); go.call(0.2); s.request(2, "lift", [1]); go.call(0.1); ok(p.on == -2 and absf(p.target.bar - 4.4 / 8.0) < 0.04, "4.4 s are over: %.2f" % p.target.get("bar", 0.0))
	for i in 3: p.deeds.command("jump")
	ok(p.on == -2, "five kicks in two holds"); go.call(0.02); ok(p.target.bar > 0.8, "seen: %.2f" % p.target.get("bar", 0.0)); p.deeds.command("jump"); ok(p.on == 0 and a.on == 0, "the sixth"); go.call(6.4)
	p.pos = home; b.pos = flat.call(home + Vector3(1, 0, 0)); go.call(0.3); s.request(2, "lift", [1]); go.call(0.1); ok(p.on == -2 and p.target.bar < 0.05, "and anew after the rest: %.2f" % p.target.get("bar", 1.0)); s.seats.let_go(a, home); go.call(0.3)
	for late in [0.1, 0.3]: hit = hurl.call(late, false, "dead"); ok(hit.step < 0.45 and hit.up < 0.45 and hit.off < 0.1 and v.people[2].act == Figures.DEAD, "whoever falls in the air: %.1f s late, %.2f m in a frame, %.2f up or down" % [late, hit.step, hit.up]); b.dead = 0.0
	# against the wall of a house, on both machines
	@warning_ignore("standalone_ternary")
	lone.call(); var post := Factory.tile(home + Vector3(0, 0, 17)); for x in range(-2, 3): var o := s.fac.add("panel", post + Vector2i(x, 0), 1); ok(o != null, "a wall") if x == 0 else null; if o: w.placed([o.id, o.type, o.pos, o.rot, o.hp, "", ""], false)
	p.pos = flat.call(home + Vector3(0, 0, 14)); p.yaw = PI; p.body_yaw = PI; b.pos = flat.call(p.pos + Vector3(0, 0, 1.4)); go.call(0.5); f.take_up(2, "lift", C.pace); go.call(0.3); p.deeds.press(); p.deeds.release(); var deepest := 0.0; for i in 40: go.call(0.02); deepest = maxf(deepest, v.people[2].at.z)
	ok(b.on == 0 and deepest < post.y * 2.0 and deepest > p.pos.z, "a house wall stops them: %.2f m before it" % (post.y * 2.0 - deepest)); go.call(2.5)
	# nobody stays hidden
	for how in ["thrown", "dead", "vehicle", "left", "nothing"]:
		w.on_message("sold", [2, "Asher", tower.id]); ok(v.over.get(2, [0]) == [], "gone"); go.call(0.1)
		match how:
			"thrown": w.on_message("thrown", [2, 0, home, Vector3.ZERO])
			"dead": b.dead = 5.0
			"vehicle": b.vehicle = 99
			"left": s.parts.carry.left(b); s.players.erase(2)
			"nothing": go.call(4.2)
		go.call(0.1); ok(not v.over.has(2) and f.gone.is_empty(), "seen again: " + how); b.dead = 0.0; b.vehicle = 0; if how == "left": s.players[2] = b; go.call(0.1)
	@warning_ignore("standalone_ternary")
	ok(v.people.has(2) and not v.over.has(2), "and back"); f._into(false) if f._wet(p.pos) else null; p.pos = s.terrain.at(stream) + Vector3.UP * 0.4; go.call(0.1); f._into(true); ok(f.drift != null, "once more"); p.fall(); go.call(0.1); ok(f.drift == null and p.manner == 0 and not p.guide.is_valid(), "whoever falls floats no further"); p.dead = false
	Net.sim = null; s.emit = func(_m, _d, _p = 0): pass
	w.queue_free(); await get_tree().process_frame
## Hold over a colour, let go, and the robe takes it. Anything that comes between ends it and nothing happens.
class Page_:
	func on_build(_t: String) -> void: pass
func test_dye_ride() -> void:
	var was: bool = Settings.temp; Settings.temp = true; var had = Settings.profile.look; var s := Sim.new(5); Net.sim = s; var a := s.join(1, "A"); s.join(2, "B"); var told := []; s.emit = func(m, row, _to = 0): if m == "look": told.append(row[1])
	var w := World.new(); w.terrain = s.terrain; w.fac = s.fac; w.hud = Page_.new(); w.ents.w = w; w.player.w = w; add_child(w.player); add_child(w.fx); var p := w.player; w.my_id = 1
	var at := s.terrain.at(Vector2(4, 60)); p.pos = at; var cam := p.cam; w.ents.people = {1: {fig = -1, pos = at, at = at}, 2: {fig = -1, pos = Vector3(0, 900, 0)}}
	var f: Feature = load(World.FEATURES.dye).new(); f.id = "dye"; f.w = w; w.features.dye = f; add_child(f); Settings.profile.look = Look.to_text(Look.saint(1)); var plain := World.mine(); ok(not f.eye.sees() and f.eye.render_target_update_mode == SubViewport.UPDATE_DISABLED, "no picture without a screen")
	@warning_ignore("integer_division")
	for q: Vector2i in [Vector2i(960, 540), Vector2i(1600, 900), Vector2i(2561, 1439)]: f.eye.fit(q); ok(f.eye._pic.size == Vector2(q) and f.eye._pic.position == -Vector2((q - Vector2i(9, 9)) / 2), "one to one in a window of %s" % q)
	var look := func(to: Vector3) -> void: cam.global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.6).looking_at(to)
	var key := func(down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_U; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	var pictures := func(times: int) -> void: for i in times: p.input.watch(); f.step(0.05)
	var hold := func(times := 5) -> void: key.call(true); p.deeds.command("dye"); pictures.call(times)
	var go := func() -> void: key.call(false); pictures.call(1)
	# what is there gives its colour
	var spot := Factory.tile(at + Vector3(0, 0, -14)); var b := s.fac.add("windtrap", spot, 0); b.data.xf = Transform3D(Basis.IDENTITY, s.terrain.at(b.center())); var top: Vector3 = b.data.xf.origin + Vector3.UP; look.call(top); hold.call(); var c: Color = f.colour
	ok(f.held and f.known and c != f.GROUND and c != f.SKY, "held over a lily: %s" % c.to_html(false)); ok(World.mine() == plain and told.is_empty(), "nothing yet"); go.call(); ok(World.mine() == Look.dyed(plain, c) and Look.robe_of(World.mine()) == c and not f.held, "let go: the robe has it"); ok(told == [World.mine()] and a.guise == World.mine(), "and the host knows")
	look.call(at + Vector3(0, 40, -20)); hold.call(); go.call(); ok(Look.robe_of(World.mine()) == f.SKY, "the sky"); look.call(at + Vector3(20, 0, 20)); hold.call(); go.call(); ok(Look.robe_of(World.mine()) == f.GROUND, "the ground")
	# a friend gives exactly their robe, unless something stands before them
	var theirs := Look.dyed(Look.saint(3), Color("b06a90")); w.looks[2] = theirs; var by := at + Vector3(5, 0, -5); by.y = s.terrain.height(by.x, by.z); w.ents.people[2].at = by; look.call(by + Vector3.UP * 1.2); hold.call(); ok(f.colour == Look.robe_of(theirs), "a friend's robe"); go.call(); ok(Look.robe_of(World.mine()) == Look.robe_of(theirs), "exactly")
	var o := cam.global_position; var aim := func(x: float, y: float) -> int: look.call(by + Vector3(x, y, x)); return f.person(cam.global_position, -cam.global_basis.z)
	ok(aim.call(0.0, 1.2) == 2 and aim.call(0.2, 1.2) == 2 and aim.call(0.6, 1.2) == 0 and aim.call(0.0, 2.6) == 0, "within 0.45 m of them"); w.ents.people[2].at = b.data.xf.origin + Vector3(0, 0, -4); look.call(w.ents.people[2].at + Vector3.UP); ok(f.person(o, -cam.global_basis.z) == 0, "not through a building"); w.ents.people[2].at = at + Vector3(0, 0, 45); ok(f.person(at + Vector3.UP, Vector3.BACK) == 0, "nor 45 m away"); w.ents.people[2].at = Vector3(0, 900, 0)
	# slips and interruptions
	look.call(top); var before := World.mine(); hold.call(2); ok(f.known, "a colour is there"); go.call(); ok(World.mine() == before, "0.1 s is a slip")
	for q in [["a window opens", func(): p.control = false, func(): p.control = true], ["you are lifted", func(): p.on = -2, func(): p.on = 0], ["you are swallowed", func(): p.on = 9; p.seat = Sim.BELLY, func(): p.on = 0; p.seat = 0], ["you fall", func(): p.dead = true, func(): p.dead = false], ["another program comes to the front", func(): f.notification(NOTIFICATION_APPLICATION_FOCUS_OUT), Callable()]]:
		hold.call(); ok(f.known, "held"); q[1].call(); pictures.call(1); ok(not f.held, q[0]); if q[2].is_valid(): p.input.kept.clear(); ok(not f.command("dye"), "the key is free while %s" % q[0]); q[2].call()
		pictures.call(3); go.call(); ok(World.mine() == before and not f.held, "nothing happens when %s" % q[0])
	hold.call(); p.dead = true; go.call(); ok(World.mine() == before, "nor when both come in one frame"); p.dead = false
	for q in [["on a seat", func(): p.on = 9], ["at a wheel", func(): p.on = 0; p.vehicle = 9], ["on a serpent", func(): p.vehicle = 0; p.worm = 9]]: Settings.profile.look = Look.to_text(plain); hold.call(); q[1].call(); pictures.call(2); go.call(); ok(Look.robe_of(World.mine()) == c, "got %s meanwhile" % q[0]); Settings.profile.look = Look.to_text(plain); hold.call(); go.call(); ok(Look.robe_of(World.mine()) == c, "begun %s" % q[0])
	p.worm = 0; p.builder.removing = true; hold.call(); ok(not p.builder.removing, "what you were about to build is put away"); go.call(); ok(not f.command("else"), "other keys are not its own")
	# answers of the picture come late and may belong to something else by then
	var px := PackedByteArray(); for i in 81: px.append_array([0xf4, 0xa5, 0x92, 255])
	key.call(true); p.deeds.command("dye"); var count: int = f._asked + 1; f._seen(px, count - 1); ok(not f.known, "an answer from the time before"); f._seen(px, count + 1); ok(f.colour == Color("f4a592"), "its own"); f._seen(PackedByteArray(), count); ok(f.colour == Color("f4a592"), "an older one overtaken"); f._end(); f._seen(px, count + 9); ok(not f.known, "nobody asks any more"); key.call(false); p.input.kept.clear()
	# twelve in a moment: the first goes at once, then the last
	w._told -= 500; told.clear(); for i in 12: w.wear(Look.dyed(plain, Color.from_hsv(i / 12.0, 0.3, 0.9)))
	ok(told.size() == 1 and World.mine() == Look.dyed(plain, Color.from_hsv(11 / 12.0, 0.3, 0.9)), "you wear the last, one was told"); w._tell_look(); ok(told.size() == 1, "not before half a second"); w._told -= 500; w._tell_look(); w._told -= 500; w._tell_look(); ok(told.size() == 2 and told[1] == World.mine(), "then the last, once")
	# the same colour on whatever is the robe, the cloak and the wrap, and on nothing else
	var figs := Figures.new(); figs.paint_image = Image.create_empty(16, 4, false, Image.FORMAT_RGBAH); var d := Color("8fc48a"); var near := func(i: int, x: Color) -> bool: var y := figs.paint_image.get_pixel(i, 1); x = x.srgb_to_linear(); return absf(y.r - x.r) + absf(y.g - x.g) + absf(y.b - x.b) < 0.003
	for r in Look.ROBES.size(): var l := Look.saint(5); l[Look.ROBE] = r; figs._row(1, l); var bare := range(12).map(func(i): return figs.paint_image.get_pixel(i, 1)); figs._row(1, Look.dyed(l, d)); var mine := [5 if r == 1 else 6, 8, 9]; ok(mine.all(func(i): return near.call(i, d)) and range(12).all(func(i): return i in mine or i == 5 or figs.paint_image.get_pixel(i, 1) == bare[i]), "%s, cloak and wrap" % Look.ROBES[r][1]); ok(near.call(5, Look.linen_of(Look.dyed(l, d))) and figs.paint_image.get_pixel(5, 1) != bare[5], "%s, its linen" % Look.ROBES[r][1])
	# sleeves and body are one linen: what you see of yourself is what the others see
	for r in Look.ROBES:
		var arm := false; var trunk := false
		for part in Mats.model("wear/" + r[0], true, 6):
			for i in part.mesh.get_surface_count():
				var m: ShaderMaterial = part.mesh.surface_get_material(i); if m.get_shader_parameter("dye") != 5: continue
				for v: Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: arm = arm or absf(v.x) > 0.22 and v.y > 0.95; trunk = trunk or absf(v.x) < 0.10 and v.y > 0.95
		ok(arm and trunk, "%s: sleeves and body of one linen" % r[1])
	figs.free()
	# the page: a colour for the robe, a ready-made pilgrim and any other end it
	var g := Likeness.new(); add_child(g); var frame := Control.new(); var body := VBoxContainer.new(); g.add_child(frame); frame.add_child(body); var dyed := Look.dyed(Look.saint(1), d); g.look = dyed.duplicate(); g.fill(body, frame, func(): pass); g.go(4)
	var on := func(i: int) -> bool: return body.find_children("*", "", true, false).any(func(q): return q is Likeness.Swatch and q.on and q.color == Color(Look.CLOTHS[g.look[i]]))
	for q in [[Look.CORD, 3], [Look.LINEN, 2], [Look.HAIRC, 1], [Look.TRIM, 0], [Look.ROBE, 4], [Look.CLOAK, 1], [Look.CLOAKC, 7], [Look.BANDC, 7]]: g._choose(q[0], q[1]); ok(Look.robe_of(g.look) == d and g.look[Look.DYE] == 1 and g.look[q[0]] == q[1], "%d leaves the dye" % q[0])
	ok(not on.call(Look.WOOL), "no colour of the row is marked"); g._choose(Look.WOOL, g.look[Look.WOOL]); ok(g.look[Look.DYE] == 0 and World.mine() == g.look and on.call(Look.WOOL), "the colour it had below ends it"); g.undo(); ok(Look.robe_of(g.look) == d, "undone"); g._choose(Look.ROBE, 1); g._choose(Look.WOOL, 4); ok(g.look[Look.DYE] == 1, "linen has no wool"); g._choose(Look.LINEN, 4); ok(g.look[Look.DYE] == 0 and Look.robe_of(g.look) == Color(Look.CLOTHS[4]), "its linen is the robe")
	g.look = dyed.duplicate(); g._become(1); ok(g.look == Look.saint(1), "a ready-made pilgrim is undyed"); g.look = dyed.duplicate(); g._any(); ok(g.look[Look.DYE] == 0, "so is any other"); g.free()
	Net.sim = null; Net.sent = 0; s.emit = func(_m, _d, _p = 0): pass
	Settings.profile.look = had; Settings.temp = was; Settings.save_in = -1.0; for q: Node in [f, p, w.fx]: q.free()
	for q: Node in [w.garden, w.tv, w.sky, w.builds, w.figs, w.ents, w.post, w.ink_quad]: q.free()
	w.free()

## Key 4 and the swap, a blow at a friend and at a raider as you see it yourself, and a blow the host would refuse shows nothing.
func test_jawbone_ride() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("jawbone"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.yaw = 0.0; p.pitch = 0.0; s.raid_t = 1e9; s.storm_t = 1e9
	var said := []; var sent := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); sent.append(m); if to in [0, 1] or to < -1: w.on_message(m, d)
	var tap := func(k: Key) -> void: r.key.call(k, true); r.key.call(k, false)
	var toasts := func() -> int: return w.hud.toasts.get_child_count()
	s.techs.erase("blade2"); s.gear = {}; r.go.call(0.2); var before: int = toasts.call(); tap.call(KEY_4); ok(p.weapon == 0 and toasts.call() == before, "nobody has heard of a jawbone yet"); s.techs.blade2 = true; r.go.call(0.2); tap.call(KEY_4); ok(p.weapon == 0 and w.hud.toasts.get_child(-1).find_children("*", "Label", true, false)[0].text.begins_with("Make a jawbone"), "it is made first")
	for k in 3: p.deeds.command("swap"); ok(p.weapon == (k + 1) % 3, "without one the swap knows three: %d" % p.weapon)
	s.gear = {Asher = ["jawbone"]}; r.go.call(0.2); p.weapon = 0; w.hud._hint(); ok(w.hud.hint.text.contains("{jawbone} jawbone"), "the row says the key: %s" % w.hud.hint.text); tap.call(KEY_4); ok(p.weapon == Figures.JAWBONE and p.tools.tool() == Figures.JAWBONE and w.busy() == f, "in hand"); w.hud._hint(); ok(w.hud.hint.text.contains("swing") and not w.hud.hint.text.contains("{jawbone}"), "and what it does: %s" % w.hud.hint.text)
	var l := []; for k in 4: p.deeds.command("swap"); l.append(p.weapon)
	ok(l == [0, 1, 2, Figures.JAWBONE], "the swap goes through all four: %s" % [l])
	# a friend. bo stands still for the host: his machine says nothing here
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -2.2)); r.go.call(0.3); said.clear(); p.deeds.press(); ok(p.act == Figures.SMITE, "a swing"); r.go.call(0.2); ok(s.parts.jawbone._open.is_empty() and p.anim == Figures.SMITE | Figures.JAWBONE << 5, "which takes its time"); p.deeds.release(); r.go.call(0.15); ok(s.parts.jawbone._open.has(2) and said.any(func(m): return m[0] == "smitten" and m[2] == 2) and f.rest.get(2, 0.0) > f._now, "and meets him"); r.go.call(0.4); ok(p.act == 0, "it ends")
	s.parts.jawbone._open.clear(); s.parts.carry.chain.clear(); f._struck.clear(); r.go.call(0.3); ok(f._rests(2), "the host says he rests"); p.deeds.press(); r.go.call(0.35); p.deeds.release(); ok(s.parts.jawbone._open.is_empty() and f._struck.is_empty(), "so a blow at him shows nothing"); r.go.call(0.4)
	s.parts.jawbone._rest.clear(); bo.fair = false; r.go.call(0.3); p.deeds.press(); r.go.call(0.35); p.deeds.release(); ok(f._struck.is_empty(), "nor at whoever wants no pranks"); r.go.call(0.4); bo.fair = true
	bo.pos = w.terrain.at(p.p2() + Vector2(0, 2.0)); r.go.call(0.4); p.deeds.press(); r.go.call(0.35); p.deeds.release(); ok(f._struck.is_empty(), "nor behind you"); r.go.call(0.4)
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -2.0)); s.parts.carry.rest[2] = s.time + 5.0; r.go.call(0.6); p.deeds.press(); r.go.call(0.35); p.deeds.release(); ok(f._struck.is_empty(), "nor while the prank with a friend's shoulder rests"); r.go.call(0.4); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); bo.pos = w.terrain.at(Vector2(110, 77)); r.go.call(0.6)
	p.deeds.press(); r.go.call(1.4); ok(s.time - s.parts.jawbone._swung[1] < 0.5, "held it swings on"); p.deeds.release(); r.go.call(0.6); var t: float = s.parts.jawbone._swung[1]; r.go.call(0.8); ok(s.parts.jawbone._swung[1] == t, "until you let go")
	# a raider: off at once, in a curve, and where the host has them in the end
	var e := s.spawn("enemy", p.p2() + Vector2(0, -2.4), "raider"); var see := func(sec: float, each := Callable()) -> void: r.go.call(sec, func(): w.ents.snapshot(s.time, s.views.ent_snapshot(), 0, 1); if each: each.call())
	see.call(0.3); e.hp = 60.0; e.maxhp = 60.0; e.cd = 9.0; var v: Dictionary = w.ents.view.get(e.id, {}); ok(not v.is_empty(), "a raider is seen"); var from: Vector2 = v.pos; p.deeds.press(); var high := [0.0]; var modes := {}
	see.call(0.30); p.deeds.release(); ok(v.state == "thrown" and v.has("toss"), "struck, and in the air at once: %s" % v.state); see.call(0.45, func(): var y: float = w.figs.nat.joint(v.fig, 0).origin.y - w.terrain.height(v.pos.x, v.pos.y); high[0] = maxf(high[0], y); modes[v.state] = 1)
	ok(high[0] > 1.8 and v.pos.distance_to(from) > 6.0, "in a curve, %.1f m up and %.1f m away" % [high[0], v.pos.distance_to(from)]); see.call(0.5); ok(not v.has("toss") and v.pos.distance_to(e.pos) < 1.5, "and lands where the host has them: %.2f m" % v.pos.distance_to(e.pos)); see.call(0.8); ok(not v.has("slip"), "the picture catches up")
	e.pos = p.p2() + Vector2(0, -2.0); e.hp = 1.0; see.call(0.5); p.deeds.press(); see.call(0.3); p.deeds.release(); ok(not w.ents.view.has(e.id) and not s.ents.has(e.id), "the last blow is seen at once: %s %s %s %s" % [w.ents.view.has(e.id), s.ents.has(e.id), e.pos - p.p2(), e.hp]); see.call(0.5)
	# a raider somebody else struck: every machine but his hears of it late, and shows all of it as late: up and away in the same moment. And your own blow over a slow
	# line: the host throws them when you have long seen them land. They lie there until then, and do not go back to fly a second time
	s.gear.Bo = ["jawbone"]
	for own in [false, true]:
		bo.pos = w.terrain.at(p.p2() + Vector2(6, -4)); e = s.spawn("enemy", bo.p2() + Vector2(0, -2.4), "raider"); e.hp = 900.0; e.maxhp = 900.0; e.cd = 99.0; e.home = 0; see.call(1.0); bo.pos = w.terrain.at(e.pos + Vector2(0, 2.4)); v = w.ents.view[e.id]; var o := {last = v.pos, start = v.pos, slid = 0.0, back = 0.0, flights = 0, air = false}
		var watch := func() -> void:
			var way: float = o.last.y - v.pos.y; var air: bool = w.figs.nat.joint(v.fig, 0).origin.y - w.terrain.height(v.pos.x, v.pos.y) > 1.15; o.last = v.pos
			if o.flights == 0 and not air: o.slid += way
			elif v.has("toss"): o.back += maxf(0.0, -way)   # once they stand they may well walk home
			if air and not o.air: o.flights += 1
			o.air = air
		if own: w.ents.toss(v, v.pos + Vector2(0, -Data.JAWBONE.throw)); see.call(0.5, watch)
		s.request(2, "smite", [0.0, [], [e.id]]); ok(e.state == "thrown", "the host throws them"); see.call(1.0, watch)
		ok(o.flights == 1 and o.slid < 0.9 and o.back < 0.05 and v.pos.distance_to(e.pos) < 0.6, "%s: %d flight, slid %.1f m before it, %.2f m back in the air, %.2f m off at the end" % ["your own blow over a slow line" if own else "somebody else's blow", o.flights, o.slid, o.back, v.pos.distance_to(e.pos)]); s.ents.erase(e.id); s.parts.jawbone._swung.clear(); see.call(0.3)
	# struck again before they are down, or as they land: another flight, never a glide on their feet. A second throw is the same state as the first.
	# [what, [who, seconds after the one before] ...]. "seen": your own blow as you see it, before the host has heard of it. 0: by hand, 0.28 s after the click
	var cy := s.join(3, "Cy"); s.gear.Cy = ["jawbone"]; p.weapon = Figures.JAWBONE
	for q in [["Bo, then Cy, seen by you", 2, [2, 0.0], [3, 0.25]], ["Bo, then Cy at once", 2, [2, 0.0], [3, 0.1]], ["you, then Bo as they land", 2, [0, 0.0], [2, 0.6]], ["Bo, then you, 250 ms away", 3, ["seen", 0.0], [2, 0.15], [3, 0.35]], ["Bo, then you in the middle of it", 2, [2, 0.0], [0, 0.3]]]:
		e = s.spawn("enemy", p.p2() + Vector2(0, -2.4), "raider"); e.hp = 900.0; e.maxhp = 900.0; e.cd = 99.0; e.home = 0; see.call(0.4); e.pos = p.p2() + Vector2(0, -2.4); bo.pos = w.terrain.at(p.p2() + Vector2(0.5, 0)); cy.pos = bo.pos; see.call(0.4); v = w.ents.view[e.id]; var o := {last = v.pos, glide = 0.0, flights = 0, air = false, leap = 0.0}
		var watch := func() -> void:
			var step: float = v.pos.distance_to(o.last); var air: bool = w.figs.nat.joint(v.fig, 0).origin.y - w.terrain.height(v.pos.x, v.pos.y) > 1.15; o.last = v.pos; o.leap = maxf(o.leap, step)
			if not air and step > 0.2: o.glide += step
			if air and not o.air: o.flights += 1
			o.air = air
		for z: Array in q.slice(2):
			if z[1] > 0.0: see.call(z[1], watch)
			if z[0] is String: w.ents.toss(v, v.pos + Vector2(0, -Data.JAWBONE.throw))
			elif z[0] == 0: p.deeds.press(); see.call(0.3, watch); p.deeds.release()
			else: s.request(z[0], "smite", [0.0, [], [e.id]])
		see.call(1.3, watch); ok(o.glide < 0.8 * o.flights and o.flights <= q[1] and o.leap < 1.5 and v.pos.distance_to(e.pos) < 0.6, "%s: %d flights, %.1f m on their feet, %.2f m at most in a picture, %.2f m off at the end" % [q[0], o.flights, o.glide, o.leap, v.pos.distance_to(e.pos)]); s.ents.erase(e.id); s.parts.jawbone._swung.clear(); see.call(0.5)
	s.leave(3)
	# hands that are full
	p.tools.extra = Figures.TABLETS; ok(not f.busy() and p.tools.tool() == Figures.TABLETS, "a stone in the hands hides it"); p.tools.extra = 0; bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.4)); r.go.call(0.6); ok(p.target.get("use", "") == "lift", "a jawbone leaves the shoulder free: %s" % p.target); p.use.now(); r.go.call(0.4); ok(p.anim == Figures.CARRY and w.busy() == w.feature("carry"), "whom you carry comes first"); p.use.now(); r.go.call(0.5); ok(p.tools.tool() == Figures.JAWBONE and w.busy() == f, "and then it is back in the hand")
	p.builder.set_build("belt1"); ok(not f.busy() and p.tools.tool() == Figures.LAMP, "a plan puts it away"); p.builder.set_build(""); _leave(r); w.queue_free(); await get_tree().process_frame

## Against you: you fly, are told who it was, and the one who struck flies instead if you raise the blade in time.
func test_smitten() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("jawbone"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.yaw = 0.0; s.raid_t = 1e9; s.storm_t = 1e9; s.gear = {Bo = ["jawbone"]}
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w.on_message(m, d)
	var to_bo := func(m: String) -> Array: return said.filter(func(q): return q[0] == m and q[2] == 2)
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -2)); bo.yaw = PI; r.go.call(0.4); var from := p.pos; s.request(2, "smite", [PI, [1], []]); ok(p.tumbling and p.vel.y > 5.0, "off you go"); r.go.call(0.1); ok(p.target.get("text", "") == "Bo smote you", "and you know at once who it was: %s" % p.target); ok(p.anim & 31 == Figures.TUMBLE, "head over heels"); p.deeds.command("jump"); p.deeds.press(); ok(p.tumbling, "nothing to be done about it"); p.deeds.release()
	r.go.call(1.6); ok(not p.tumbling and p.pos.distance_to(from) > 8.0 and not p.target.has("text"), "%.1f m, and it is over" % p.pos.distance_to(from)); ok(said.any(func(q): return q[0] == "toast" and q[1][0] == "Bo smote Asher with the jawbone of an ass."), "everybody reads it"); ok(w.my_stat()[Rows.Crew.HP] == 100.0, "it did not hurt")
	r.go.call(5.0); bo.pos = w.terrain.at(p.p2() + Vector2(0, -2)); p.yaw = 0.0; p.weapon = 1; r.go.call(0.4); said.clear(); p.rmb = true; r.go.call(0.1); s.request(2, "smite", [PI, [1], []]); ok(not p.tumbling, "the blade was up"); r.go.call(0.1); var back: Array = to_bo.call("smitten"); ok(back.size() == 1 and back[0][1][3] == true, "so Bo flies: %s" % [back]); p.rmb = false
	# on something by the time it arrives: no flight, no word
	s.parts.jawbone._rest.clear(); s.parts.jawbone._swung.clear(); s.parts.carry.chain.clear(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); r.go.call(1.5); said.clear(); p.vehicle = 99; f.on("smitten", [2, bo.p2(), Vector3(0, 8, 14), false]); p.vehicle = 0; ok(not p.tumbling and said.is_empty(), "at a wheel nothing happens and nothing is said")
	f.on("smitten", [2, bo.p2(), Vector3(0, 8, 14), true]); r.go.call(0.1); ok(p.tumbling and p.target.get("text", "") == "Bo turned it upon you", "your own blow, turned: %s" % p.target); r.go.call(2.0)
	w.effect("smite", bo.pos, 1); w.effect("smite", bo.pos, 2); _leave(r); w.queue_free(); await get_tree().process_frame

## Bells: pressed at the carpenter's shop, pinned from behind on broken steps, heard and seen. Whoever wears them is not told.
func test_bells_hands() -> void:
	var r: Dictionary = await _shore(Vector2(76, 77)); var p: Player = r.p; var s: Sim = r.s; var w: World = r.w; var f: Feature = w.feature("bells"); var bo := s.join(2, "Bo"); bo.fair = true; s.players[1].fair = true; s.rules.pranks = true; p.yaw = 0.0; s.raid_t = 1e9; s.storm_t = 1e9; bo.pos = w.terrain.at(p.p2() + Vector2(0, -8))
	var said := []; s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w.on_message(m, d)
	r.put.call("workshop", Factory.tile(p.pos) + Vector2i(1, 0)); r.go.call(0.3); Armoury.page = 1; w.hud.open("workshop"); for i in 20: w.hud._frame(0.05)
	var press: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Press" and b.is_visible_in_tree()); ok(press.size() == 1, "one card to press them: %d" % press.size()); if press: press[0].pressed.emit()
	r.go.call(0.3); for i in 3: w.hud._frame(0.05)
	ok(f.n == 3 and s.parts.bells.have.get(1, 0) == 3, "three of them: %d, %s" % [f.n, s.parts.bells.have]); ok(w.hud.win.find_children("*", "Label", true, false).any(func(q): return q.text == "3 bells" and q.is_visible_in_tree()), "and the card says so"); w.hud.close(); p.control = true
	bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.3)); bo.yaw = 0.0; r.go.call(0.6); ok(p.target.get("use", "") == "lift", "upright you only carry him: %s" % p.target); r.key.call(KEY_C, true); r.go.call(0.2); ok(p.target.get("text", "") == "Pin the bells", "on broken steps: %s" % p.target)
	bo.yaw = PI; r.go.call(0.5); ok(p.target.get("use", "") != "pin", "not to his face"); bo.yaw = 0.0; bo.fair = false; r.go.call(0.5); ok(not p.target.get("text", "").contains("bells"), "whoever wants no pranks is not offered, nor why"); bo.fair = true; r.go.call(0.5)
	said.clear(); r.key.call(KEY_E, true); r.key.call(KEY_E, false); ok(f.n == 2 and 2 in f.worn, "two left at once"); r.go.call(0.3); ok(s.parts.bells.worn.has(2) and s.parts.bells.have[1] == 2 and f.n == 2, "and the host agrees"); ok(not said.any(func(q): return q[0] in ["toast", "fx"]), "not a word: %s" % [said.filter(func(q): return q[0] in ["toast", "fx"])]); ok(p.target.get("use", "") != "pin", "one set for one friend"); r.key.call(KEY_C, false)
	r.go.call(0.3); ok(f._mm.multimesh.visible_instance_count == 1, "seen on his back")
	# at the back of his girdle, or sewn to his cloak: then they go wherever that flies, so they are never further from it than their own size
	for cloaked in [0, 1]:
		var look := Look.plain(); look[Look.CLOAK] = cloaked; w.looks[2] = look; w.ents.dress(2); var gone := 0.0; var out := -INF; var at := Vector3.ZERO; r.go.call(0.6); at = f.hang(w.ents.people[2].fig, 0.0).origin; ok(at.distance_to(bo.pos + Vector3(0, 1.1, 0.22)) < 0.25, "standing, %s from %s" % [at, bo.pos])
		for k in 60: bo.pos = w.terrain.at(bo.p2() + Vector2(0, -0.14)); r.go.call(0.02); at = f.hang(w.ents.people[2].fig, 0.0).origin; var waist: Vector3 = w.figs.nat.joint(w.ents.people[2].fig, 1).origin; gone = maxf(gone, at.distance_to(waist)); out = maxf(out, at.z - waist.z)
		ok(gone < 0.25 if cloaked == 0 else out > 0.3, "running, up to %.2f m from the waist, %.2f behind it" % [gone, out]); bo.pos = w.terrain.at(p.p2() + Vector2(0, -1.3)); r.go.call(0.4)
	f.foot(w.ents.people[2].fig, bo.pos); r.go.call(0.06); ok(absf(f._sway[2][0]) > 0.05, "and they swing"); f.foot(9999, Vector3.ZERO)
	# on your own back by somebody else's hand: you only hear them, from beside you
	s.parts.bells.worn[1] = {by = "Bo", t = 0.0, knelt = 0.0, stood = false}; r.go.call(0.4); ok(1 in f.worn and f._mm.multimesh.visible_instance_count == 1, "nothing tells you that they are yours"); f.foot(w.me().fig, p.pos); ok(absf(f._side) == 1.0 and absf((f.place() - p.pos).dot(p.fwd())) < 0.01 and f.place().distance_to(p.pos) > 5.9, "they ring from beside you")
	s.parts.bells.worn.erase(1); r.go.call(0.6); r.key.call(KEY_ALT, true); r.go.call(0.3); ok(p.target.get("text", "") == "Pin the bells on yourself", "on your knees: %s" % p.target); p.use.now(); r.go.call(0.3); ok(s.parts.bells.worn.has(1) and f.n == 1 and f._mm.multimesh.visible_instance_count == 2 and p.target.get("use", "") != "pin", "your own doing you may see"); r.key.call(KEY_ALT, false); r.go.call(0.3)
	p.vehicle = 0; bo.vehicle = 7; r.go.call(0.2); ok(f._mm.multimesh.visible_instance_count == 1, "nobody sees them at a wheel"); bo.vehicle = 0; _leave(r); w.queue_free(); await get_tree().process_frame
