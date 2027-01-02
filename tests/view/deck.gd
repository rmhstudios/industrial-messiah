extends "res://tests/view_spec.gd"
## The back of the Behemoth as seen and walked on.

## What stands on the Behemoth is the same on both sides, also for who comes later, and shelves there count for both.
func test_deck_mirror() -> void:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.raid_t = 1e9; s.worm_cd = 1e9; for k in Data.ITEMS: s.storage[k] = 1000
	var f := w.feature("village"); var part: Village = s.parts.village; var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.state = "idle"; var b := s.join(2, "Benjamin"); var q := Vector3(2.6, 0.3, 38.0); b.stamp = s.time; b.pos = part.hull(e) * q; s.request(2, "deck_on", [e.id, q]); ok(b.seat == Sim.WALKS, "up"); b.deck = Vector3(0, Deck.Y, 4)
	for x in 2: for t in [["panel", 0], ["panel", 1]]: s.request(2, "deck_build", [t[0], Vector2i(x, x), t[1]])
	s.request(2, "deck_build", ["crate", Vector2i(4, 4), 0]); s.request(2, "deck_build", ["mast", Vector2i(6, 6), 0]); s.request(2, "deck_remove", [72]); await frames(2); ok(f.deck.rows() == part.deck.rows() and f.deck.pieces() == 5, "the same here: %s" % [f.deck.rows()]); ok(w.fac.all.values().all(func(x): return x.type != "mast"), "and nothing of it on the plateau")
	b.pack = {plate = 40}; var chest: Factory.B = part.deck.of("crate")[0]; e.pos = Vector2(0, 400); s.request(2, "deck_load", [chest.id]); await frames(2); ok(f.deck.piece(chest.id).data.chest == {plate = 40}, "what lies in a chest is known here"); e.pos = Vector2(60, 60)
	await get_tree().create_timer(0.8).timeout; ok(w.fac.extra.mast and w.fac.trading(), "its mast calls the traders"); f.deck.clear(); f.hello(part.hello(b)); ok(f.deck.rows() == part.deck.rows(), "whoever comes later knows of it"); s.happen("giant_lost", "", ["behemoth"]); await frames(2); ok(f.deck.pieces() == 0 and part.deck.pieces() == 0, "gone on both sides"); leave(w)

func test_deck_trowel() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var v = h[5]; var f := w.feature("trowel"); for k in Data.ITEMS: s.storage[k] = 500
	s.techs.steelwork = true; s.techs.frames = true; me.pos = s.parts.village.hull(e) * Vector3(0, Deck.Y, 5); s.request(1, "deck_on", [e.id, Vector3(0, Deck.Y, 5)]); v.put(e.id, Vector3(0, Deck.Y, 5)); s.request(1, "deck_build", ["crate", Vector2i(3, 6), 0]); await frames(3)
	var b: Factory.B = v.deck.of("crate")[0]; var look := func() -> void:
		v.q = Vector3(0, Deck.Y, 5.0); p.vel = Vector3.ZERO; var d: Vector3 = Deck.place(b) + Vector3.UP * 0.6 - v.q - Vector3.UP * 1.58; p.yaw = (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y + atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.view.first_person = true; for i in 30: look.call(); await frames(1)
	p.deeds.command("trowel"); ok(f.out, "the trowel on the deck"); for i in 5: look.call(); await frames(1)
	ok(f.here == b, "what you look at: %s" % [f.here]); var c: Dictionary = f.card(); ok(c.get("tier", 0) == 2 and c.get("pay") == Tiers.step("crate", 1, 2), "the card: %s" % [c])
	var had: Dictionary = w.st.storage.duplicate(); var sim: Sim = Net.sim; Net.sim = null; p.deeds.press(); p.deeds.release()
	var step := Tiers.step("crate", 1, 2); var k: String = step.keys()[0]; ok(b.tier == 2 and w.st.storage[k] == had[k] - step[k], "raised and paid at once: %d" % b.tier); w.on_message("draised", [[], w.my_id, Net.sent]); ok(b.tier == 1 and w.st.storage == had and w.guess.spent.is_empty(), "refused: taken back, %d" % b.tier)
	p.deeds.press(); p.deeds.release(); w.guess.caught_up(Net.sent); ok(b.tier == 1 and f._asked.is_empty() and f._above.is_empty(), "never answered: taken back as well"); Net.sim = sim
	look.call(); await frames(1); p.deeds.press(); p.deeds.release(); await frames(3); ok(s.parts.village.deck.piece(b.id).tier == 2 and b.tier == 2 and v.view.sets.trim_crate_2.ids == [b.id], "with the host here: %d, with its trim" % b.tier); leave(w)

# ---------------------------------------------------------------- walking on the Behemoth
## What another machine says about where it is on the deck counts, unless it is about something else.
func test_deck_told() -> void:
	var s := Sim.new(5); s.join(1, "A"); var p := s.join(2, "B"); var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.yaw = 0.7; var net = Net.get_script().new(); net.sim = s; var q := Vector3(3, 17.75, 2)
	var say := func(at: Vector3, frame: int) -> void: net._apply_state(2, [at, 0.25, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, 7.0, 0, 0.5, frame])
	p.pos = s.terrain.at(Vector2(70, 70)); var was := p.pos; say.call(q, e.id); ok(p.pos == was and absf(p.yaw - 0.95) < 0.001, "on foot by what the host knows: they stay, %s" % p.pos); say.call(was + Vector3.RIGHT, 0); ok(p.pos == was + Vector3.RIGHT, "and walk")
	p.deck = Vector3(0, 17.75, 0); s.seats.hold(p, e.id, 255); say.call(q, e.id); ok(p.deck == q and p.pos.distance_to(s.parts.village.hull(e) * q) < 0.01 and absf(p.yaw - 0.95) < 0.001 and absf(p.look - 1.2) < 0.001, "up there: %s, %.2f" % [p.deck, p.yaw]); var up := p.pos
	for f in [0, 7777]: say.call(Vector3(9, 9, 9), f); ok(p.deck == q and p.pos == up, "nothing about the ground or another hull: %d" % f)
	s.seats.hold(p, e.id, 0); say.call(Vector3(9, 9, 9), e.id); ok(p.deck == q, "nor from a seat"); net.free()
## The word that they climbed up can get lost and comes again later. Their places do not wait for it. But one from before they left puts nobody up again.
func test_deck_early() -> void:
	var s := Sim.new(5); s.join(1, "A"); s.join(2, "C"); s.join(3, "D"); var p := s.join(4, "B"); var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.yaw = 0.7; var net = Net.get_script().new(); net.sim = s; var up := Vector3(2.6, 0.3, 38.0); var hull := s.parts.village.hull(e) as Transform3D
	var say := func(at: Vector3, frame: int) -> void: net._apply_state(4, [at, 0.25, 0.0, 0, 0, Vector2.ZERO, 0.0, 0.0, false, 7.0, 0, 0.5, frame])
	var foot := hull * up; say.call(foot, 0); ok(p.on == 0, "on foot"); say.call(up, e.id); ok(p.on == e.id and p.seat == 255 and p.deck == up and p.pos.distance_to(foot) < 0.01, "their place says that they are up there: %d, %s" % [p.on, p.deck])
	say.call(up + Vector3(0, 0.3, -0.6), e.id); ok(p.deck.z < 37.5, "and on they go"); s.request(4, "deck_on", [e.id, up]); ok(p.on == e.id and p.deck.z < 37.5, "the word that comes late puts nobody back: %s" % p.deck)
	s.request(4, "deck_off", [foot]); say.call(up, e.id); say.call(up, e.id); ok(p.on == 0 and p.pos == foot, "an old place puts nobody up again"); say.call(foot + Vector3.RIGHT, 0); ok(p.pos == foot + Vector3.RIGHT, "and they walk"); s.time += 1.0; say.call(up, e.id); ok(p.on == e.id, "until they climb up once more")
	s.seats.let_go(p, foot); say.call(foot, 0); s.time += 1.0; s.request(4, "deck_on", [e.id, up]); s.request(4, "deck_off", [foot]); say.call(up, e.id); s.time += 0.3; say.call(up, e.id); ok(p.on == 0 and p.pos == foot, "on and off before the host heard a place up there: the late one pulls nobody back: %s" % p.pos)
	s.time += 1.0; say.call(up, e.id); ok(p.on == e.id, "who is up there later is up there"); s.seats.let_go(p, foot); say.call(foot, 0); s.time += 1.0; s.harm.kill_player(p); say.call(up, e.id); ok(p.on == 0, "nobody who has fallen"); p.dead = 0.0; say.call(foot, 0); p.pos = foot + Vector3(90, 0, 0); say.call(up, e.id); ok(p.on == 0, "nor from far away")
	say.call(foot, 0); s.parts.sabbath.begin(); for k in [1, 4]: s.request(k, "game_call" if k == 1 else "game_join", ["hide"] if k == 1 else [])
	var g: Games = s.parts.games; g.time_left = 0.01; s.tick(); ok(g.plays(p) and p.on == 0, "a game: %s" % g.phase); p.pos = foot; say.call(up, e.id); s.request(4, "deck_on", [e.id, up]); ok(p.on == 0, "who plays hides elsewhere"); s.players[2].pos = foot; s.request(2, "deck_on", [e.id, up]); ok(s.players[2].on == e.id, "whoever does not play may"); net.free()
## Up the stair, about, against rail and posts, along with it, and off again, without a key for any of it.
func test_deck_walk() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	p.pos = to_(w, e, Vector3(2.6, 0, 41)); p.pos.y = s.terrain.height(p.pos.x, p.pos.z); p.vel = Vector3.ZERO; p.yaw = turn.call(); var last := [on_(w, e, p.pos)]; var jump := [0.0]; var wide := [0.0]
	var look := func() -> void: var q := on_(w, e, p.pos); jump[0] = maxf(jump[0], q.distance_to(last[0])); last[0] = q; wide[0] = maxf(wide[0], Vector2(q.x / Deck.TOP_AXES.x, (q.z - Deck.MIDDLE) / Deck.TOP_AXES.y).length() if q.z < 10.0 else 0.0)
	key_(KEY_W, true); ok(await until.call(func(): look.call(); return p.on == e.id), "up the first step by walking"); ok(p.seat == Sim.WALKS and p.hands() and p.stands() and me.on == e.id and me.seat == 255, "the host agrees at once"); ok(await until.call(func(): look.call(); return f.q.z < 6.0, 20.0), "all the way: %s" % f.q); ok(jump[0] < 0.6, "no jump on the way: %.2f m" % jump[0]); ok(f.q.y == Deck.Y and p.grounded and me.deck.distance_to(f.q) < 1.5 and me.pos.y > s.terrain.height(60, 60) + 15.0, "on the deck: %s, %s" % [f.q, me.deck])
	# the rail, all round
	for a in [0.5, 2.4, -1.6]: f.q = Vector3(6.0 * -sin(a), Deck.Y, 2.6 - 10.0 * cos(a)); p.yaw = turn.call() + a; var end := now() + 1500; key_(KEY_SHIFT, true); while now() < end: look.call(); await get_tree().process_frame
	key_(KEY_SHIFT, false); ok(wide[0] < 1.0 and wide[0] > 0.8 and p.on == e.id, "the rail holds: %.3f of the way out" % wide[0])
	for c in [Deck.POSTS[0], Deck.POSTS[2], Deck.POSTS[5], Deck.POSTS[8]]: f.q = Vector3(c.x * 0.7, Deck.Y, c.y - 3.2 * signf(c.y)); p.vel = Vector3.ZERO; var to := Vector2(c.x - f.q.x, c.y - f.q.z); p.yaw = turn.call() + atan2(-to.x, -to.y); var least := [9.0]; await until.call(func(): least[0] = minf(least[0], Vector2(f.q.x - c.x, f.q.z - c.y).length()); return false, 1.0); ok(least[0] > c.z + 0.29, "round a post at %s: %.2f" % [c, least[0]])
	key_(KEY_W, false); await until.call(func(): return p.ground_speed < 0.01, 2.0); await frames(2); ok(w.ents.people[1].at == p.pos, "your body is where you are")
	# it drives and turns
	f.q = Vector3(4, Deck.Y, 9); await frames(2); var stood: Vector3 = f.q; var rel := angle_difference(turn.call(), p.yaw); var from := p.pos; var off := [0.0, 0.0]; var go := func() -> void: var dt := get_process_delta_time(); e.yaw += 0.12 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 5.0 * dt
	await until.call(func(): go.call(); off[0] = maxf(off[0], on_(w, e, p.pos).distance_to(stood)); off[1] = maxf(off[1], absf(angle_difference(angle_difference(turn.call(), p.yaw), rel))); return false, 3.0); ok(off[0] < 0.01 and off[1] < 0.001 and p.pos.distance_to(from) > 8.0, "standing you go along, %.1f m, %.4f m off, view %.5f off" % [p.pos.distance_to(from), off[0], off[1]])
	# in the air you are in its frame too
	last[0] = f.q; p.deeds.command("jump"); ok(not p.grounded, "a jump"); await until.call(func(): go.call(); return p.grounded and f.q.y == Deck.Y); ok(Vector2(f.q.x - stood.x, f.q.z - stood.z).length() < 0.05, "lands where it began: %s" % f.q)
	ok(p.on == e.id and p.seat == 255, "still up there"); leave(w)
## Off it again: over the rail with its speed, out of the air onto it, down the stair, and refused.
func test_deck_leave() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	var go := func() -> void: var dt := get_process_delta_time(); e.yaw += 0.12 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 5.0 * dt
	s.seats.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 2)); await frames(2); ok(p.on == e.id and p.seat == 255, "up there")
	f.q = Vector3(8.0, Deck.Y, 2.0) + Vector3(0, 0, 4); p.yaw = turn.call() - PI * 0.5; await until.call(func(): go.call(); return false, 0.4); p.deeds.command("jump"); p.vel.y = 9.0; key_(KEY_W, true); var fast := Vector3.ZERO; ok(await until.call(func(): go.call(); return p.on == 0, 6.0), "over the rail and down the shell: %s" % f.q); fast = p.vel; key_(KEY_W, false); ok(me.on == 0 and not p.tumbling and p.hands(), "off on your own feet")
	var way := Vector3(-sin(e.yaw), 0, -cos(e.yaw)); ok(fast.dot(way) > 2.5 and fast.dot(way) < 8.0, "with its speed: %.1f" % fast.dot(way)); ok(await until.call(func(): return p.grounded, 6.0), "to the ground"); await until.call(func(): return false, 0.3); ok(p.on == 0 and me.pos.distance_to(p.pos) < 2.0, "and the host knows where")
	# out of the air onto the deck
	await until.call(func(): return false, 0.5); p.pos = to_(w, e, Vector3(-3, Deck.Y + 6.0, 0)); p.vel = Vector3.ZERO; p.grounded = false; me.pos = p.pos; await frames(1); ok(await until.call(func(): return p.on == e.id and p.grounded, 4.0) and absf(f.q.y - Deck.Y) < 0.01, "a fall ends there: %s" % f.q)
	# down the stair on foot
	f.q = Vector3(2.6, Deck.Y, 14); p.yaw = turn.call() + PI; key_(KEY_W, true); ok(await until.call(func(): return p.on == 0, 15.0), "down and out"); ok(p.grounded and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 1.0, "at the foot of it: %.2f" % (p.pos.y - s.terrain.height(p.pos.x, p.pos.z))); await until.call(func(): return false, 0.4); ok(p.on == 0, "and away"); key_(KEY_W, false)
	# the host will not have it
	me.vehicle = 1; p.pos = to_(w, e, Vector3(2.6, 0.5, 38.4)); p.yaw = turn.call(); key_(KEY_W, true); var sent := Net.sent; await until.call(func(): return false, 0.6); key_(KEY_W, false); ok(p.on == 0 and Net.sent - sent <= 4, "refused: on the ground, and not asked for in every frame: %d" % (Net.sent - sent)); me.vehicle = 0; leave(w)
## Whoever gets onto it while it drives, as fast as it is, stands still up there, and whoever leaves it is as fast as it was, however long the picture takes in which they do.
func test_deck_speed() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var go := uneven_(w, func() -> void: e.yaw += 0.1 * Data.TICK; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 8.0 * Data.TICK); var on := []; var off := []; for i in 60: go.call()
	for k in 4:
		p.pos = to_(w, e, Vector3(-3, Deck.Y + 1.0, 0)); h[4].pos = p.pos; p.vel = Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * 8.0; p.grounded = false; f._shy = 0.0; for i in 60 + k: go.call(); if p.on: break
		var at: Vector3 = f.q; var v := Vector2(p.vel.x, p.vel.z).length(); for i in 12: go.call()
		if p.on != e.id or v > 1.2 or Vector2(f.q.x - at.x, f.q.z - at.z).length() > 0.25: on.append([p.on, v, f.q - at])
		for i in k: go.call()
		p.vel = Vector3.ZERO; f.leave(); v = Vector2(p.vel.x, p.vel.z).dot(Vector2(-sin(e.yaw), -cos(e.yaw))); if p.on or absf(v - 8.0) > 1.2: off.append([p.on, v])
	ok(on.is_empty(), "up there they stand still: %s" % [on]); ok(off.is_empty(), "and off it they are as fast as it was: %s" % [off]); Net.set_process(true); leave(w)
## You fall up there, lie there and get up there. And with a friend on your shoulder: up, down beside you, and out over the rail.
func test_deck_friend() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var b: Sim.P = s.players[2]; var never := func() -> bool: return false
	p.pos = to_(w, e, Vector3(2.6, 0, 40)); p.pos.y = s.terrain.height(p.pos.x, p.pos.z); p.yaw = e.yaw; b.pos = p.pos + p.fwd() * 1.2; await until.call(never, 0.5); ok(p.target.get("use", "") == "lift", "in reach: %s" % p.target); p.deeds.command("use"); ok(b.on == -1, "on your shoulder"); key_(KEY_W, true); var up := func() -> bool:
		for c in s.parts.carry.chain.values(): c[0] = s.time   # a prank does not last that long, help does
		return f.q.z < 8.0 and p.on == e.id
	ok(await until.call(up, 25.0), "up the stair with them"); key_(KEY_W, false); await until.call(never, 0.4)
	ok(b.on == -1 and w.ents.load_() == 2 and p.manner == Figures.CARRY and w.ents.people[2].at.distance_to(p.pos) < 2.5, "still there"); ok(p.target.get("use", "") == "set_down", "you may set them down: %s" % p.target); p.deeds.command("use"); ok(b.on == e.id and b.seat == 255 and b.deck.distance_to(f.q) < 1.3 and p.manner == 0, "beside you: %s" % b.deck); var at := b.deck; await until.call(never, 0.6); ok(on_(w, e, w.ents.people[2].at).distance_to(at) < 0.02 and w.ents.people[2].on == e.id, "and there you see them")
	s.parts.carry.rest.clear(); s.parts.carry.row.clear(); w.feature("carry").rest.clear(); f.q = at + Vector3(0, 0, 1.2); p.yaw = w.ents.view[e.id].node.transform.basis.get_euler().y; ok(await until.call(func(): return p.target.get("use", "") == "lift", 2.0), "again: %s" % p.target); p.deeds.command("use"); ok(b.on == -1, "lifted up there"); await until.call(never, 0.3); var seen: Vector3 = w.ents.people[2].at; e.lift = 0.5; e.pos += Vector2(12, 0); p.deeds.press(); ok(b.on == 0 and w.feature("carry")._air.has(2), "and thrown"); ok(b.pos.distance_to(s.parts.village.hull(e) * on_(w, e, seen)) < 0.3, "from your shoulder, though the host has the hull elsewhere: %.2f m" % b.pos.distance_to(s.parts.village.hull(e) * on_(w, e, seen))); e.lift = 0.0; e.pos -= Vector2(12, 0); await until.call(never, 0.3)
	# you fall
	f.q = Vector3(-4, Deck.Y, 5); await until.call(never, 0.2); s.harm.kill_player(me); ok(p.dead and p.on == e.id and me.on == e.id and me.deck.distance_to(Vector3(-4, Deck.Y, 5)) < 0.3, "you lie up there: %s" % me.deck); var from := p.pos; await until.call(func(): e.pos += Vector2(4.0 * get_process_delta_time(), 0); return false, 1.0)
	ok(p.pos.distance_to(from) > 1.5 and on_(w, e, p.pos).distance_to(me.deck) < 0.01 and w.ents.people[1].at.distance_to(p.pos) < 0.01, "and go with it"); b.pos = me.pos; b.deck = me.deck; s.seats.hold(b, e.id, 255); if me.dead > 0.0: s.parts.lazarus.raise(me, b, 2)
	await frames(2); ok(not p.dead and p.on == e.id and p.seat == 255 and on_(w, e, p.pos).distance_to(me.deck) < 0.3, "up again, up there: %s" % on_(w, e, p.pos)); leave(w)
## You lie up there when the Behemoth is lost: then you lie on the ground, where everybody sees you, and do not hang in the air.
func test_deck_fallen() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var never := func() -> bool: return false
	me.pos = s.parts.village.hull(e) * Vector3(-4, Deck.Y, 5); s.request(1, "deck_on", [e.id, Vector3(-4, Deck.Y, 5)]); f.put(e.id, Vector3(-4, Deck.Y, 5)); await until.call(never, 0.3); s.harm.kill_player(me); await until.call(never, 0.3); ok(p.dead and p.on == e.id and p.pos.y > s.terrain.height(p.pos.x, p.pos.z) + 12.0, "you lie up there")
	s.ents.erase(e.id); s.happen("giant_lost", "", ["behemoth"]); await until.call(func(): return p.on == 0, 2.0); await until.call(never, 0.5); ok(me.on == 0 and p.on == 0 and p.dead, "it is lost"); ok(p.pos.distance_to(me.pos) < 0.1 and absf(p.pos.y - s.terrain.height(p.pos.x, p.pos.z)) < 0.5, "you lie where the host has you: %.1f m apart, %.1f m over the ground" % [p.pos.distance_to(me.pos), p.pos.y - s.terrain.height(p.pos.x, p.pos.z)]); leave(w)
## From up there no pattern is hung, laid or carved: it would lie far below, and the hull drives on. The stone in your hands may come along.
func test_deck_tablet() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var until: Callable = h[6]; var t = w.feature("tablets"); var never := func() -> bool: return false
	for i in 4: s.fac.add("belt1", Vector2i(5 + i, 30), 1)
	s.request(1, "carve", ["Row", Rect2i(5, 30, 4, 1)]); s.request(1, "tablet_read", [1]); await until.call(func(): return t.bodies.has(1), 2.0); t.hang(1); ok(t.mode == t.HANG, "on the ground it hangs before you"); await frames(2); p.deeds.command("overview"); ok(t.mode == t.HANG and not p.overview, "and goes with you on foot")
	behind_(h, 1.6); key_(KEY_W, true); ok(await until.call(func(): return p.decked(), 6.0), "up"); key_(KEY_W, false); await frames(2); ok(t.mode == t.NONE, "up there no longer"); t.hang(1); ok(t.mode == t.NONE, "nor anew"); w.hud.open("tablets"); await frames(2)
	var off: Array = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.disabled).map(func(b): return b.text); ok("Lay" in off and "Carve new" in off, "the page says so: %s" % [off]); w.hud.close(); t._have(1); await frames(2); ok(t.up == 1 and p.decked() and "lay" not in t.hint(), "the stone is still in your hands: %s" % t.hint())
	t.press(); ok(t.mode == t.NONE, "and is not laid"); var count := s.fac.all.size(); s.request(1, "tablet_lay", [1, Vector2i(40, 20), 0]); await until.call(never, 0.5); ok(s.players[1].on == e.id and s.fac.all.size() == count, "nor does the host lay it"); s.request(1, "deck_off", [p.pos]); s.request(1, "tablet_lay", [1, Vector2i(40, 20), 0]); await until.call(never, 0.5); ok(s.fac.all.size() == count + 4, "from the ground it does: %d" % (s.fac.all.size() - count)); leave(w)
## In the darkness a lampstand up there goes out, is lit with the same key as below and burns at once, its flame rides along, and it gives its light to
## whoever stands beside it, not to those on the ground. With frogs in hand you walk up, and nothing up there takes them from you.
func test_deck_plague() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var v = w.feature("plagues"); var never := func() -> bool: return false
	rich_(s); s.level = 4; for k in Data.ITEMS: s.storage[k] = 200
	s.seats.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 6)); await frames(2); var q: Plagues = s.parts.plagues
	s.request(1, "deck_build", ["lampstand", Vector2i(3, 4), 0]); ok(await until.call(func(): return v.view._lit.size() == 1), "it burns by day, without power"); var id: int = f.lamps().keys()[0]; var flame := func() -> Vector3: return v.view._flames._at[v.view._flames._of[id]]
	ok(id < 0 and on_(w, e, flame.call()).distance_to(Deck.place(s.parts.village.lamp(-id))) < 0.05, "a flame on it: %s" % on_(w, e, flame.call()))
	q.begin("darkness"); ok(await until.call(func(): return v.view._lit.is_empty() and w.sky.gloom >= 1.0, 6.0), "out, and dark"); await until.call(never, 0.3); ok(f.view.lamps.all(func(l): return not l.visible), "no light from it"); ok(v.line().begins_with("Darkness   ·   0 of 7"), v.line())
	p.view.first_person = true; await until.call(never, 1.0); ok(absf(w.sky.sight - Data.PLAGUE.darkness.sight) < 0.1, "9 m beside a dead one: %.1f" % w.sky.sight)
	var look := func() -> void: f.q = Vector3(0, Deck.Y, 5.0); p.vel = Vector3.ZERO; var d: Vector3 = Deck.place(s.parts.village.lamp(-id)) + Vector3.UP * 1.3 - f.q - Vector3.UP * 1.58; p.yaw = (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y + atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	look.call(); await frames(3); ok(p.target.get("text", "") == "Light the lampstand", "offered: %s" % p.target); p.deeds.command("use"); ok(v.burns(id), "at once"); await until.call(never, 0.5); ok(q.state().out.is_empty() and v.view._lit.has(id) and v.line().begins_with("Darkness   ·   0 of 7"), "none of the seven: %s" % v.line()); ok(w.sky.sight > Data.PLAGUE.darkness.light - 0.6 and f.view.lamps[0].visible, "and one sees by it: %.1f" % w.sky.sight)
	e.yaw += 0.6; var off := 0.0; for i in 30: await frames(1); off = maxf(off, on_(w, e, flame.call()).distance_to(Deck.place(s.parts.village.lamp(-id))))
	ok(off < 0.02, "the flame turns with it: %.2f m" % off)
	s.request(1, "deck_off", [p.pos]); p.seating.be_held(0, 0, to_(w, e, Vector3(0, 0, 0))); p.pos = s.terrain.at(Vector2(p.pos.x, p.pos.z)); f._shy = 99.0; p.control = false; await until.call(never, 1.0); ok(w.sky.sight - v.view._behind(w.cam_pos()) < Data.PLAGUE.darkness.sight + 0.1, "right below it is dark: %.1f" % w.sky.sight); p.control = true; q.finish(false)
	# frogs
	for i in 12: s.fac.add("belt1", Vector2i(-20 + i, 20), 1)
	q.begin("frogs"); q.frogs = []; q._frog(s.fac.at(Vector2i(-20, 20)).id, Vector2(-39, 41)); q._frog(s.fac.at(Vector2i(-12, 20)).id, Vector2(-23, 41)); q._changed(); q.frogs[0].at = 0; q.frogs[0].by = 1; q._changed(); await frames(2); ok(w.full() and v.mine.size() == 1, "one in hand")
	behind_(h, 1.6); key_(KEY_W, true); ok(await until.call(func(): return p.decked() and not f.hangs(), 6.0), "up with it"); key_(KEY_W, false); await until.call(never, 0.5); ok(v.mine.size() == 1 and q._in_hand(me).size() == 1, "still in hand"); ok(v.hint() == "Let them go on the ground", v.hint()); p.deeds.press(); p.deeds.release(); await until.call(never, 0.3); ok(v.mine.size() == 1 and q._in_hand(me).size() == 1 and w.full(), "nor let go by a click"); p.builder.set_build("lampstand"); ok(p.builder.build == "", "and nothing is built with full hands")
	s.request(1, "deck_off", [p.pos]); p.seating.be_held(0, 0, to_(w, e, Vector3(0, 0, 60))); p.pos = s.terrain.at(Vector2(p.pos.x, p.pos.z)); p.grounded = true; await until.call(never, 0.3); p.deeds.press(); p.deeds.release(); await until.call(never, 0.3); ok(v.mine.is_empty() and not w.full(), "on the ground it goes"); leave(w)
## Somebody else on it, on the clock of their own machine: no tremble, no slide, and no jump where they climb up.
func test_deck_seen() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var b: Sim.P = s.players[2]; s.raid_t = 1e9; h[3].pos = s.terrain.at(Vector2(0, 0)); var q := [Vector3(2.6, 0.3, 44.0)]; var last := [Vector3.INF]; var jump := [0.0]; b.on = 0; var then := [s.time]
	var step := func(v: float) -> void:   # their machine: along the stair at that speed on the clock of the game, which a busy machine lets fall behind, while the hull drives
		var dt: float = s.time - then[0]; then[0] = s.time; e.yaw += 0.1 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 4.0 * dt; b.stamp = s.time; q[0].z -= v * dt; q[0].y = maxf(0.3, Deck.stair_y(q[0]) if q[0].z > 16.4 else Deck.Y); b.yaw = e.yaw; b.look = e.yaw
		if q[0].z < 38.0 and b.on == 0: b.deck = q[0]; s.seats.hold(b, e.id, 255)
		if b.on: b.deck = q[0]; b.pos = s.seats.seat_pos(b)
		else: b.pos = s.parts.village.hull(e) * q[0]
		await get_tree().process_frame
	for i in 20: await step.call(0.0)
	while q[0].z > 8.0:
		await step.call(5.0); var at := on_(w, e, w.ents.people[2].at); if last[0].is_finite(): jump[0] = maxf(jump[0], at.distance_to(last[0]) - 7.0 * get_process_delta_time())
		last[0] = at
	ok(jump[0] < 0.3, "climbing up: %.2f m at most in one picture" % jump[0]); for i in 40: await step.call(0.0)
	var stood := on_(w, e, w.ents.people[2].at); var off := 0.0; for i in 90: await step.call(0.0); off = maxf(off, on_(w, e, w.ents.people[2].at).distance_to(stood))
	ok(off < 0.01 and stood.distance_to(q[0]) < 0.02, "standing: %.4f m, %s" % [off, stood]); ok(w.ents.people[2].spd < 0.1 and absf(angle_difference(w.ents.people[2].yaw, w.ents.view[e.id].node.transform.basis.get_euler().y)) < 0.02, "at rest, and turned with it"); leave(w)

## The same on a machine whose pictures never take equally long: they walk as fast as they do, and stand where they stand.
func test_deck_seen_uneven() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var b: Sim.P = s.players[2]; h[3].pos = s.terrain.at(Vector2(0, 0)); var o: Dictionary = w.ents.people[2]; var walk := [0.0]; b.deck = Vector3(0, Deck.Y, 9); s.seats.hold(b, e.id, 255)
	var go := uneven_(w, func() -> void: e.yaw += 0.1 * Data.TICK; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 4.0 * Data.TICK; b.deck.z -= walk[0] * Data.TICK); for i in 60: go.call()
	walk[0] = 4.0; for i in 16: go.call()
	var last := on_(w, e, o.at); var most := 0.0; var least := INF
	for i in 60: var dt: float = go.call(); var at := on_(w, e, o.at); most = maxf(most, last.distance_to(at) / dt); least = minf(least, last.distance_to(at) / dt); last = at
	ok(least > 3.0 and most < 5.0, "4 m/s, seen between %.1f and %.1f" % [least, most]); ok(o.spd > 3.5 and o.spd < 4.5, "and their legs go so: %.1f" % o.spd); walk[0] = 0.0; for i in 40: go.call()
	ok(on_(w, e, o.at).distance_to(b.deck) < 0.02, "standing: %.3f m off" % on_(w, e, o.at).distance_to(b.deck)); Net.set_process(true); leave(w)

# ---------------------------------------------------------------- the ladder on its tail
## Up onto the stair and down to the ground again by walking forwards. `next` lets time pass. -> "" or what went wrong.
func climb_(h: Array, _to: Array, next: Callable, most: int, by := 0.025) -> String:
	var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var last := p.pos; var jump := 0.0; var deep := 0.0; var count := 0; key_(KEY_W, true)
	while count < most and not (p.on == e.id and f.q.z < 36.0 and p.grounded and not f.hangs()): last = p.pos; var dt := minf(get_process_delta_time(), 0.05) if w.is_processing() else by; await next.call(); count += 1; jump = maxf(jump, p.pos.distance_to(last) - 10.0 * dt); deep = maxf(deep, w.terrain.height(p.pos.x, p.pos.z) - p.pos.y)
	if count >= most: return "not up: on %d, %s, gap %.1f" % [p.on, f.q if p.on else on_(w, e, p.pos), f._gap()]
	if h[4].on != e.id: return "the host does not know"
	if absf(p.pos.y - (w.ents.view[e.id].node.transform * Vector3(f.q.x, f._floor(f.q), f.q.z)).y) > 0.7: return "not on the stair"
	p.yaw += PI; count = 0
	while count < most and not (p.on == 0 and p.grounded): last = p.pos; var dt := minf(get_process_delta_time(), 0.05) if w.is_processing() else by; await next.call(); count += 1; jump = maxf(jump, p.pos.distance_to(last) - 10.0 * dt); deep = maxf(deep, w.terrain.height(p.pos.x, p.pos.z) - p.pos.y)
	if count >= most: return "not down: %s, gap %.1f" % [f.q, f._gap()]
	for i in roundi(0.3 / by): await next.call()
	key_(KEY_W, false); if p.on or h[4].on: return "up again"
	var bed := w.terrain.height(p.pos.x, p.pos.z); var foot := clampf(p.pos.y, bed, maxf(bed, p.swim.water() - Data.SWIM.eyes)) if p.swims else bed   # who swims comes up from the bed of a lake
	return "" if jump < 0.2 and deep < 0.6 and absf(p.pos.y - foot) < 0.3 else "jump %.2f, %.2f under the ground, at last %.2f over it" % [jump, deep, p.pos.y - w.terrain.height(p.pos.x, p.pos.z)]
## Wherever it can stand, on the plateau and in the fields, one walks up from the ground and down to it. 240 places, as fast as the machine counts.
func test_deck_ladder_all() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var p: Player = h[3]; w.set_process(false); w.player.set_process(false); w.ents.set_process(false); var bad := []; var far := [0, 0]; key_(KEY_W, false); await frames(1)
	var next := func() -> void: Net.sim.time += 0.025; p.tick(0.025)
	for fields in [false, true]:
		for to: Array in stands_(h[1], 120, fields, 7 if fields else 8):
			key_(KEY_W, false); set_(h, to); key_(KEY_W, true); Input.flush_buffered_events(); h[5]._follow(w.ents.view[h[2].id]); if h[5]._gap() > 1.2: far[int(fields)] += 1
			var no: String = await climb_(h, to, next, 1200); if no != "": bad.append([fields, to, no])
	ok(bad.is_empty(), "%d of 240, first: %s" % [bad.size(), bad.slice(0, 6)]); ok(far[1] > 40, "and there the ladder is needed: %s" % [far]); w.set_process(true); leave(w)
## The same in real time, with the ladder looked at: it hangs down to the ground and not through it.
func ladders_(fields: bool) -> void:
	var h: Array = await hull_(); var w: World = h[0]; var f = h[5]; var bad := []; var next := func() -> void: Net.sim.players[2].stamp = Net.sim.time; await get_tree().process_frame
	key_(KEY_SHIFT, true)   # running: there are many of them
	for to: Array in stands_(h[1], 12, fields, 21 if fields else 22):
		key_(KEY_W, false); set_(h, to); await h[6].call(func(): return false, 0.7); behind_(h, 4.0); await next.call(); var no: String = await climb_(h, to, next, 4000)
		var x: Transform3D = w.ents.view[h[2].id].node.transform; var gap: float = f._gap(x); var end: float = f.rungs.multimesh.visible_instance_count * f.RUNG if f.rungs.visible else 0.0
		if no == "" and (end > maxf(gap, 0.0) + 0.05 or gap > 0.8 and end < minf(gap, 44.0) - 0.45 or gap <= 0.8 and f.rungs.visible): no = "%.2f of %.2f m" % [end, gap]
		if no != "": bad.append([to, no])
	key_(KEY_SHIFT, false); ok(bad.is_empty(), "%d of 12, first: %s" % [bad.size(), bad.slice(0, 4)]); leave(w)
## A picture that takes a tenth to a third of a second, in which one runs over the last step: what is left of its time counts on the ladder, not
## all of it once more, and nobody leaps down there.
func test_deck_ladder_slow() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var p: Player = h[3]; w.set_process(false); w.player.set_process(false); w.ents.set_process(false); var bad := []; await frames(1); key_(KEY_SHIFT, true)
	for to: Array in stands_(h[1], 8, true, 21): for dt: float in [0.1, 0.3]: for k in 8:
		var i := [0]; var next := func() -> void: i[0] += 1; var t := 0.004 * k + 0.004 if i[0] % 5 == 0 else dt; Net.sim.time += t; p.tick(t)   # now and then a short one, so that the last step is met at every spot
		key_(KEY_W, false); set_(h, to); behind_(h, 4.0); key_(KEY_W, true); Input.flush_buffered_events(); h[5]._follow(w.ents.view[h[2].id])
		var no: String = await climb_(h, to, next, 1200, 0.05); if no != "": bad.append([to, dt, no])   # nobody moves on by more than 0.05 s in one picture
	key_(KEY_SHIFT, false); ok(bad.is_empty(), "%d of 128, first: %s" % [bad.size(), bad.slice(0, 4)]); w.set_process(true); leave(w)
func test_deck_ladder_rock() -> void: await ladders_(false)
func test_deck_ladder_fields() -> void: await ladders_(true)
## On a slope the host has a friend on deck, stair and ladder where you see them, also while it drives and turns: what is offered is granted.
func test_deck_slope() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var until: Callable = h[6]; var b: Sim.P = s.players[2]; var never := func() -> bool: return false
	var off := 0.0; var under := 0.0; var no := []; var count := 0; var last := []
	for to: Array in stands_(s, 400, true, 9):
		if count >= 5: break
		set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() < 5.0 or f._gap() > 14.0: continue
		count += 1; last = to; var gap: float = f._gap(); await until.call(never, 0.4)
		for q: Vector3 in [Vector3(-6, Deck.Y, 8), Vector3(2.6, 12, 28.6), on_(w, e, f._tie(w.ents.view[e.id].node.transform) * Vector3(0, 1.0 - gap, f.BACK))]:
			b.deck = q; s.seats.hold(b, e.id, 255); b.anim = Figures.CLIMB if Deck.hangs(q) else 0; await until.call(never, 1.0); off = maxf(off, b.pos.distance_to(w.ents.people[2].at))
		# they hang a metre over the ground, you stand before them
		behind_(h, 1.6); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); w.feature("carry").rest.clear(); s.parts.carry.chain.clear(); await until.call(func(): return p.target.get("use", "") == "lift", 1.0); if p.target.get("use", "") != "lift": no.append([to, p.target, p.pos.distance_to(w.ents.people[2].at)]); continue
		p.deeds.command("use"); if b.on != -1: no.append([to, "refused"]); continue
		s.seats.let_go(b, p.pos)
	ok(count == 5 and off < 0.3, "%d slopes: %.2f m from where they are seen" % [count, off]); ok(no.is_empty(), "offered and granted: %s" % [no])
	set_(h, last); b.deck = Vector3(2.6, 0.31, 38.1); b.anim = 0; s.seats.hold(b, e.id, 255); await until.call(never, 1.5); var end := now() + 3000
	while now() < end:
		var dt := get_process_delta_time(); e.yaw += 0.1 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 3.6 * dt; s.players[2].stamp = s.time; await get_tree().process_frame; under = maxf(under, b.pos.distance_to(w.ents.people[2].at))
	ok(under < 1.5, "and while it drives and turns, but for the time in between: %.2f m" % under); leave(w)
## The host's own friend plays a game from the ladder. Afterwards you hang there again, though the hull stands on another slope by now.
func test_deck_back() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var l := []; var never := func() -> bool: return false
	for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 3.0 and f._gap() < 9.0: l.append(to); if l.size() > 1: break
	ok(l.size() == 2, "two slopes")
	set_(h, l[0]); behind_(h, 1.6); key_(KEY_W, true); ok(await until.call(func(): return f.hangs() and f._down < f._gap() - 0.8, 4.0), "on the ladder"); key_(KEY_W, false); await until.call(never, 0.2); ok(Deck.hangs(me.deck) and me.on == e.id, "the host has it so: %s" % me.deck)
	s.parts.sabbath.begin(); var g: Games = s.parts.games; s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; ok(await until.call(func(): return g.phase != "call" and p.on == 0, 4.0) and me.on == 0 and w.playing(), "off it, into the game"); await until.call(never, 0.3); var said: Dictionary = p.target; ok(said.get("use", "") not in ["along", "deck_bed"], "no seat is offered")
	e.driver = 0; e.pos = l[1][0]; e.yaw = l[1][1]; e.to = e.pos; await until.call(func(): return Vector2(w.ents.view[e.id].node.position.x, w.ents.view[e.id].node.position.z).distance_to(e.pos) < 0.1, 5.0); g._over([]); ok(await until.call(func(): return p.on == e.id and f.hangs(), 3.0), "over, and on the ladder again: on %d, %s" % [p.on, f.q])
	await until.call(never, 0.5); var tie: Transform3D = f._tie(w.ents.view[e.id].node.transform); var o := tie.affine_inverse() * p.pos; ok(p.on == e.id and me.on == e.id and Vector2(o.x, o.z).length() < 0.5 and -o.y <= f._gap() + 0.05 and me.pos.distance_to(p.pos) < 0.1, "hand on its rungs, for the host too: %s, %.2f m" % [o, me.pos.distance_to(p.pos)])
	# the same up on the deck, and with the hull gone
	f.put(e.id, Vector3(3, Deck.Y, 5)); s.seats.hold(me, e.id, 255); await until.call(never, 0.3); s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; await until.call(func(): return g.phase != "call" and p.on == 0, 4.0); g._over([]); ok(await until.call(func(): return p.on == e.id and f.q.distance_to(Vector3(3, Deck.Y, 5)) < 0.3, 3.0), "in the garden again: %s" % f.q)
	s.request(1, "game_call", ["hide"]); s.request(2, "game_join", []); g.time_left = 0.01; await until.call(func(): return g.phase != "call" and p.on == 0, 4.0); s.ents.erase(e.id); s.happen("giant_lost", "", ["behemoth"]); await until.call(never, 0.4); g._over([]); ok(await until.call(func(): return not w.playing() and p.on == 0 and p.grounded and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 0.3, 3.0), "or on the ground"); leave(w)
## Whoever walks past the ladder at a slant is not caught by it, whoever walks towards it is.
func test_deck_ladder_past() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var until: Callable = h[6]; var place: Array = []; var got := []
	for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 5.0 and f._gap() < 9.0: place = to; break
	for deg in [0, 10, 20, 50, 80]:
		set_(h, place); await until.call(func(): return false, 0.4); var t: Transform3D = f._tie(w.ents.view[e.id].node.transform); var yaw := t.basis.get_euler().y; var turn := deg_to_rad(90.0 - deg); var dir := Vector3(sin(turn), 0, -cos(turn))
		p.pos = t.origin + t.basis * (Vector3(0, 0, 0.3) - dir * 3.0); p.pos.y = w.terrain.height(p.pos.x, p.pos.z); p.vel = Vector3.ZERO; p.grounded = true; p.yaw = yaw - turn; f._shy = 0.0; s.players[1].pos = p.pos
		key_(KEY_W, true); if await until.call(func(): return p.on == e.id, 1.6): got.append(deg)
		key_(KEY_W, false); await frames(2)
	ok(got == [50, 80], "caught at %s degrees towards the hull" % [got]); leave(w)
## Somebody on it while the hull drives, turns sharply, is lifted and falls: they hang on, and whoever lets go is on the ground.
func test_deck_ladder_ride() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var b: Sim.P = s.players[2]; var never := func() -> bool: return false
	var place: Array = []; for to: Array in stands_(s, 400, true, 5): set_(h, to); f._follow(w.ents.view[e.id]); if f._gap() > 5.0 and f._gap() < 9.0: place = to; break
	ok(not place.is_empty(), "a tail in the air"); await until.call(never, 1.0); behind_(h, 4.0); await frames(1); ok(f.rungs.visible and f.rungs.multimesh.visible_instance_count >= 12, "it hangs there: %d" % f.rungs.multimesh.visible_instance_count)
	key_(KEY_W, true); ok(await until.call(func(): return f.hangs() and f._down < f._gap() - 1.5, 6.0), "on it: %s" % f._down); ok(p.anim & 31 == Figures.CLIMB and p.hands() and me.on == e.id and Deck.hangs(me.deck), "hand over hand: %d %s" % [p.anim, me.deck]); p.gait.spend(-9.0); p.vel = p.gait.dash(Vector3.ZERO, p.fwd(), true); f._hold_on(f._down); ok(p.gait.may_dash(true), "no dash goes on there"); key_(KEY_W, false); await until.call(never, 0.4)
	var at: float = f._down; var off := [0.0]; var side := [0.0]; var go := func() -> void: var dt := get_process_delta_time(); e.yaw += 0.1 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 3.6 * dt
	var watch := func() -> bool:
		go.call(); var t: Transform3D = f._tie(w.ents.view[e.id].node.transform); var o := t.affine_inverse() * p.pos; side[0] = maxf(side[0], Vector2(o.x, o.z - f.BACK).length()); off[0] = maxf(off[0], w.terrain.height(p.pos.x, p.pos.z) - p.pos.y); return p.on == 0
	await until.call(watch, 3.0); ok(p.on == e.id and side[0] < 0.02 and f._slack == Vector3.ZERO and off[0] < 0.05, "it takes you along: %.3f m beside it, %.2f under the ground" % [side[0], off[0]]); ok(f._down <= at + 0.01, "and nobody climbs by themselves")
	# who lets go
	p.deeds.command("jump"); await frames(2); ok(p.on == 0 and me.on == 0 and not p.tumbling, "a jump lets go"); ok(await until.call(func(): return p.grounded, 4.0) and absf(p.pos.y - w.terrain.height(p.pos.x, p.pos.z)) < 0.3, "to the ground")
	# another one on it, seen from here
	set_(h, place); await until.call(never, 0.7); behind_(h, 14.0); var tie: Transform3D = f._tie(w.ents.view[e.id].node.transform); var low: Vector3 = tie * Vector3(0, -3.0, f.BACK); b.deck = on_(w, e, low); s.seats.hold(b, e.id, 255); b.anim = Figures.CLIMB; await until.call(never, 0.8)
	low = to_(w, e, b.deck); ok(w.ents.people[2].at.distance_to(low) < 0.05 and w.ents.people[2].act == Figures.CLIMB, "you see them there: %s" % w.ents.people[2].at.distance_to(low))
	# and fallen
	s.harm.kill_player(b); ok(b.on == 0 and b.dead > 0.0 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.3, "who falls there lies on the ground"); s.seats.let_go(b)
	set_(h, place); await until.call(never, 0.7); f.put(e.id, Vector3(2.6, 0.31, 38.1)); s.seats.hold(me, e.id, 255); p.yaw += PI; key_(KEY_W, true); ok(await until.call(func(): return f.hangs() and f._down > 1.5, 4.0), "down it"); ok(f.aim(p.pos, p.fwd()).is_empty() and not s.parts.village.set_down(b, me), "nobody is set down there"); p.flight.fling(Vector3(0, 4, 3)); key_(KEY_W, false); await frames(3); ok(p.on == 0 and p.tumbling, "struck off it"); ok(await until.call(func(): return not p.tumbling and p.grounded, 5.0), "and on the ground"); leave(w)
## It drives slowly and turns as sharply as it can: whoever runs for the end of its stair gets on.
func test_deck_board_turning() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var f = h[5]; var until: Callable = h[6]; var no := []
	for way: Array in [[2.0, 0.1], [2.0, -0.1], [0.0, 0.15], [3.6, 0.0], [3.6, 0.05], [-2.0, 0.1]]:
		key_(KEY_W, false); set_(h, [Vector2(60, 60), 0.7]); await until.call(func(): return false, 0.7); behind_(h, 5.0); key_(KEY_SHIFT, true); key_(KEY_W, true); var flick := [0, 0]
		var run := func() -> bool:
			var dt := get_process_delta_time(); e.yaw += way[1] * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * way[0] * dt; if p.on != flick[1]: flick[0] += 1; flick[1] = p.on
			var x: Transform3D = w.ents.view[e.id].node.transform; var to := x * (Deck.LADDER + Vector3(0, 0, -0.8)) - p.pos; if p.on == 0: p.yaw = atan2(-to.x, -to.z)
			else: p.yaw = x.basis.get_euler().y
			return p.on == e.id and not f.hangs() and f.q.z < 34.0
		if not await until.call(run, 12.0): no.append([way, p.on, on_(w, e, p.pos)])
		elif flick[0] > 2: no.append([way, "on and off %d times" % flick[0]])
	key_(KEY_SHIFT, false); key_(KEY_W, false); ok(no.is_empty(), "%s" % [no]); leave(w)

# ---------------------------------------------------------------- the village on it
func rich_(s: Sim) -> void: for t in Data.TECHS: s.techs[t] = true
## You build up there as on the ground: a plan where you look, in the frame of the hull, laid at once, and the host has the same.
func test_deck_hand() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; rich_(s); for k in Data.ITEMS: s.storage[k] = 200
	var turn := func() -> float: return (w.ents.view[e.id].node as Node3D).transform.basis.get_euler().y
	var look := func(at: Vector3, to: Vector3) -> void: f.q = at; p.vel = Vector3.ZERO; var d := to - at - Vector3.UP * 1.58; p.yaw = turn.call() + atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await frames(3)
	await until.call(func(): return w.st.techs.size() == Data.TECHS.size(), 2.0); p.view.first_person = true; s.seats.hold(me, e.id, 255); f.put(e.id, Vector3(0, Deck.Y, 6)); await frames(2)
	p.builder.set_build("belt1"); ok(p.builder.build == "", "no stream up here"); p.builder.set_build("panel"); ok(p.builder.build == "panel", "but a wall")
	await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y, 1.5)); ok(p.builder.why == "" and p.builder.path == [[Vector2i(3, 4), 1]], "where you look: %s %s" % [p.builder.path, p.builder.why])
	var g: Node3D = p.ghosts.pieces[0]; var hull: Node3D = w.ents.view[e.id].node; ok(g.is_visible_in_tree() and (hull.transform.affine_inverse() * g.global_position).distance_to(Deck.AT + Vector3(7, Deck.Y + 0.02, 8)) < 0.01, "the plan lies on the deck: %s" % [hull.transform.affine_inverse() * g.global_position])
	e.yaw += 0.5; await frames(2); await until.call(func(): return absf(angle_difference(turn.call(), e.yaw)) < 0.01); ok(absf(angle_difference(g.global_basis.get_euler().y, turn.call() + BuildView.yaw(1))) < 0.02, "and turns with it")
	var plates: int = s.storage.plate; await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y, 1.5)); p.deeds.press(); p.deeds.release(); var part: Deck = s.parts.village.deck; ok(part.pieces() == 1 and f.deck.rows() == part.rows() and s.storage.plate == plates - 2, "it stands, and is paid for"); ok(p.tools.doing == Figures.PLACE, "a hand that sets it down")
	await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y, 1.5)); ok(p.builder.why == "Something is already here", "not twice: " + p.builder.why)
	await look.call(Vector3(0, Deck.Y, 6), Vector3(-2, Deck.Y, 1.5)); p.deeds.press(); await look.call(Vector3(0, Deck.Y, 6), Vector3(-6, Deck.Y, 1.5)); ok(p.builder.path.size() == 3, "a line: %s" % [p.builder.path]); p.deeds.release(); ok(part.pieces() == 4, "of walls")
	p.builder.set_build("roof"); await look.call(Vector3(0, Deck.Y, 4.2), Vector3(0, Deck.Y + 4, 0.6)); ok(p.builder.why == "" and p.builder.path == [[Vector2i(3, 3), 0]], "a roof is laid over your head: %s %s" % [p.builder.path, p.builder.why]); p.deeds.press(); p.deeds.release(); ok(part.pieces() == 5, "it holds")
	p.builder.set_build("crate"); await look.call(Vector3(0, Deck.Y, 6), Vector3(6.6, Deck.Y, 9)); ok(p.builder.path.size() == 1 and p.builder.path[0][0].x == 6 and p.builder.why == "Off the deck", "a chest covers four tiles, and two of these hang over the edge: %s %s" % [p.builder.path, p.builder.why])   # both looks go to the middle of a tile: the head still moves a little from the last work
	await look.call(Vector3(0, Deck.Y, 6), Vector3(4.6, Deck.Y, 9)); ok(p.builder.path.size() == 1 and p.builder.path[0][0].x == 5 and p.builder.why == "", "one further in they all lie on it: %s %s" % [p.builder.path, p.builder.why]); p.deeds.press(); p.deeds.release(); var chest: Factory.B = part.of("crate")[0]
	await look.call(Vector3(0, Deck.Y, 6), Vector3(9, Deck.Y, 6)); ok(p.builder.why == "Off the deck" and not (p.ghosts.ghost_mat.get_shader_parameter("col") as Color).b > 0.5, "beside it nothing stands: " + p.builder.why); await look.call(Vector3(0, Deck.Y, 6), Vector3(0, Deck.Y + 3, -9)); ok(p.builder.why == "Too far away" and not p.ghosts.pieces[0].visible, "nor in the sky")
	# what one can use
	p.builder.set_build(""); me.pack = {plate = 7}; w.my_stat()[Rows.Crew.PACK] = {plate = 7}; await look.call(Vector3(0, Deck.Y, 6), Deck.place(chest) + Vector3.UP * 0.6); ok(p.target.get("text", "") == "Unload pack", "into the chest: %s" % p.target); p.deeds.command("use"); ok(chest.data.chest == {plate = 7} and me.pack.is_empty(), "there it lies")
	await until.call(func(): return w.pack_load() == 0, 2.0); await frames(2); ok(p.target.get("text", "") == "Treasure chest   7 / 400" and not p.target.has("use"), "and you see how much: %s" % p.target)
	s.request(1, "deck_build", ["mast", Vector2i(1, 5), 0]); await look.call(Vector3(0, Deck.Y, 6), Vector3(-4, Deck.Y + 1.5, 4.4)); ok(p.target.get("text", "") == "Open the market", "the mast: %s" % p.target); p.deeds.command("use"); ok(w.hud.win != null and w.hud.tab == "market", "it opens: %s %s" % [w.hud.tab, w.hud.win]); w.hud.close()
	var bunk := part.put("bed", Vector2i(1, 7), 0); s.emit.call("dadd", [bunk.id, "bed", bunk.pos, bunk.rot, 1, 0], 0); await look.call(Vector3(0, Deck.Y, 6), Deck.place(bunk) + Vector3.UP * 0.4); ok(p.target.get("text", "") == "Make this bed yours", "the bed: %s" % p.target); w.feature("years").sleep = true; var bid: Dictionary = f._offer(); ok(bid.get("text", "") == "Sleep here" and bid.use == "deck_bed", "while a dream waits: %s" % bid); w.feature("years").sleep = false; s.request(1, "deck_remove", [bunk.id]); await frames(2)
	# the menu has only what may stand here
	w.hud.open("build"); await frames(20); var cards: int = w.hud.win.find_children("*", "Button", true, false).filter(func(b): return b.custom_minimum_size.y > 150.0).size(); var says: Array = w.hud.win.find_children("*", "Label", true, false).map(func(l): return l.text); ok(cards == Deck.kinds().size() and "7 / 60" in says, "%d cards, %s" % [cards, says.slice(0, 5)]); w.hud.close()
	# and away again
	p.deeds.command("remove"); ok(p.builder.removing, "to take down"); await look.call(Vector3(0, Deck.Y, 6), Deck.place(chest) + Vector3.UP * 0.6); ok(p.target.get("b") == f.deck.piece(chest.id), "what you look at: %s" % p.target); var back: int = s.storage.plate; p.deeds.press(); ok(part.piece(chest.id) == null and f.deck.piece(chest.id) == null and s.storage.plate == back + 27, "gone, with what lay in it, %d" % (s.storage.plate - back))
	p.deeds.command("remove"); ok(not p.builder.removing, "enough"); p.builder.set_build("panel"); f.q = Vector3(9.9, Deck.Y, 2.6); p.pos = to_(w, e, f.q); f.leave(); await frames(2); ok(p.on == 0 and p.builder.build == "panel" and p.ghosts.pieces.all(func(x): return x.get_parent() == w), "a wall in hand is one on the ground too"); p.builder.set_build("belt1")
	p.pos = to_(w, e, Vector3(0, Deck.Y + 0.4, 6)); p.vel = Vector3.ZERO; p.grounded = false; ok(await until.call(func(): return p.decked()), "back on it"); await frames(2); ok(p.builder.build == "" and p.ghosts.pieces.is_empty(), "a stream is put away: %s, %d" % [p.builder.build, p.ghosts.pieces.size()]); leave(w)
## What is drawn: every kind in its place on the hull, growing, turning, opening, and gone with what carries it.
func test_deck_drawn() -> void:
	var h: Array = await hull_(); var w: World = h[0]; var s: Sim = h[1]; var e: Sim.Ent = h[2]; var me: Sim.P = h[4]; var f = h[5]; var until: Callable = h[6]; var hull: Node3D = w.ents.view[e.id].node; var never := func() -> bool: return false
	ok(f.view.traced().is_empty() and f.view.get_children().all(func(count): return not count.visible), "nothing yet"); var nodes: int = f.view.get_child_count(); var i := 0; var kinds := Deck.kinds()
	@warning_ignore("integer_division")
	for k: String in kinds: f.on("dadd", [100 + i, k, Vector2i(i % 3 * 2, i / 3 * 2), i % 4 if Data.BUILDINGS[k].kind != "shell" else i % 2, 2, 1]); i += 1
	await frames(1); ok(f.deck.pieces() == kinds.size() and f.view.young.size() == kinds.size(), "one of each, growing"); await until.call(never, 0.6); ok(f.view.young.is_empty() and f.view.get_child_count() == nodes, "grown, and no node more"); hull = w.ents.view[e.id].node
	var rows: Array = f.view.traced(); var known := {}; for k in kinds: for x in Mats.model(k): known[k + "/" + x.name] = x.xf
	ok(rows.size() == known.size() and rows.all(func(r): return known.has(r[0])), "for the rays: %d of %d" % [rows.size(), known.size()])
	var flat := func(b: Factory.B) -> Transform3D: return w.builds.piece_at(b.type, b.pos, b.rot, 0.0) if b.kind == "shell" else Transform3D(Basis(Vector3.UP, BuildView.yaw(b.rot)), Vector3(b.center().x, 0, b.center().y))
	for b: Factory.B in f.deck.fac.all.values():
		if b.id <= Deck.FLOORS: continue
		for x in Mats.model(b.type):
			var to: Transform3D = hull.global_transform * Transform3D(Basis(), Deck.AT + Vector3.UP * Deck.Y) * flat.call(b) * x.xf; var r: Array = rows.filter(func(q): return q[0] == b.type + "/" + x.name); ok(r.size() == 1 and r[0][1].is_equal_approx(to), "%s stands as on the ground, on the hull" % b.type)
	# many pieces that come at once are drawn once, and only the kinds that changed
	var other: MultiMesh = f.view.sets.bed.nodes[0].multimesh; var walls: MultiMesh = f.view.sets.wall.nodes[0].multimesh; var was := other.get_instance_transform(0); other.set_instance_transform(0, Transform3D.IDENTITY); var room := [Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2)]
	for x in 3: f.on("dadd", [200 + x, "wall", room[x], 0, 2, 1])
	ok(walls.visible_instance_count == 1, "not one by one"); await frames(1); ok(walls.visible_instance_count == 4 and other.get_instance_transform(0) == Transform3D.IDENTITY, "in the next picture, and beds are left alone: %d" % walls.visible_instance_count)
	other.set_instance_transform(0, was); f.on("ddel", [200, 201, 202]); await until.call(never, 0.4); ok(walls.visible_instance_count == 1, "gone again")
	# an eye turns to what it struck
	var eye: Factory.B = f.deck.of("turret")[0]; var prey: Vector3 = to_(w, e, Deck.place(eye) + Vector3(-20, -14, -6)); f.on("dshot", [eye.id, prey]); ok(not w.fx.beams.any(func(q): return q[1] > 0.0), "it turns first"); ok(await until.call(func(): return w.fx.beams.any(func(q): return q[1] > 0.0), 1.0), "and strikes")
	var ray: Transform3D = w.fx.beams.filter(func(q): return q[1] > 0.0)[0][0].transform; var ends := [ray.origin - ray.basis.y * 0.5, ray.origin + ray.basis.y * 0.5]; ok(ends[1].distance_to(prey) < 0.1 and on_(w, e, ends[0]).distance_to(Deck.place(eye) + Vector3.UP * 1.7) < 2.2, "from its muzzle to there: %s" % [ends]); var d: Vector3 = on_(w, e, ends[0]) - Deck.place(eye); ok(Vector2(d.x, d.z).normalized().dot(Vector2(-20, -6).normalized()) > 0.97, "which looks that way")
	# a door
	var door: Factory.B = f.deck.fac.all.values().filter(func(x): return x.type == "door")[0]; var o: Vector3 = f.view.at[door.id].origin; ok(f.view.doors[door.id].g < 0.5, "shut"); s.seats.hold(me, e.id, 255); f.put(e.id, o + Vector3(1.4, 0, 0.6)); ok(await until.call(func(): return f.view.doors[door.id].g > 0.5, 2.0), "it opens for you"); f.q = o + Vector3(0, 0, 7); ok(await until.call(func(): return f.view.doors[door.id].g < 0.5, 2.0), "and shuts behind you")
	f.on("ddel", [100, 101]); ok(f.view.traced().size() < rows.size(), "taken down"); f.on("deck", []); ok(f.view.traced().is_empty(), "the village fell"); f.on("dadd", [300, "wall", Vector2i(1, 1), 0, 2, 1]); await frames(2); ok(not f.view.traced().is_empty(), "again one"); s.seats.let_go(me, s.terrain.at(Vector2.ZERO)); s.ents.erase(e.id); ok(await until.call(func(): return not w.ents.view.has(e.id)), "the Behemoth is gone"); await frames(2); ok(f.view.traced().is_empty() and not f.view.visible, "and with it what it bore"); leave(w)
## As a guest: at once, and the host has the last word.
func test_deck_guess() -> void:
	var w := world(true); await frames(2); var f = w.feature("village"); var g := w.guess; var sim: Sim = Net.sim; Net.sim = null; var had: int = w.st.storage.plate; var count: int = f.deck.pieces(); var ids := func() -> Array: return f.deck.rows().map(func(r): return r[0])
	g.act("deck_build", ["wall", Vector2i(1, 1), 0]); ok(f.deck.pieces() == count + 1 and ids.call()[-1] >= Guess.TEMP and w.st.storage.plate < had, "it stands at once"); var cost: int = had - w.st.storage.plate; g.act("deck_build", ["wall", Vector2i(1, 1), 0]); ok(f.deck.pieces() == count + 1 and w.st.storage.plate == had - cost, "once")
	w.on_message("dadd", [71, "wall", Vector2i(1, 1), 0, 1, Net.sent - 1]); ok(ids.call() == [71], "the host's takes its place: %s" % [ids.call()]); g.caught_up(Net.sent); ok(ids.call() == [71], "and stays")
	g.act("deck_line", ["wall", [[Vector2i(3, 1), 0], [Vector2i(4, 1), 0]]]); ok(f.deck.pieces() == 3, "a line"); w.on_message("dadd", [72, "wall", Vector2i(3, 1), 0, 2, 9]); ok(f.deck.pieces() == 3, "somebody else was faster"); g.caught_up(Net.sent - 1); ok(f.deck.pieces() == 3, "not answered yet"); g.caught_up(Net.sent); ok(ids.call() == [71, 72], "refused: gone again")
	g.act("deck_remove", [72]); ok(ids.call() == [71], "taken down at once"); g.caught_up(Net.sent); ok(ids.call() == [71, 72], "the host will not: it is back"); g.act("deck_remove", [72]); w.on_message("ddel", [72]); g.caught_up(Net.sent); ok(ids.call() == [71], "now it is gone")
	g.act("deck_build", ["wall", Vector2i(5, 5), 0]); var temp: int = ids.call()[-1]; var asked := Net.sent; g.act("deck_remove", [temp]); ok(ids.call() == [71] and Net.sent == asked, "taken back before the host has heard of it"); w.on_message("dadd", [73, "wall", Vector2i(5, 5), 0, 1, asked]); ok(ids.call() == [71] and Net.sent == asked + 1, "so it is asked to when it has a number: %s" % [ids.call()])
	w.on_message("ddel", [73]); g.act("deck_build", ["wall", Vector2i(6, 6), 0]); g.act("deck_remove", [ids.call()[-1]]); g.caught_up(Net.sent); g.act("deck_build", ["wall", Vector2i(6, 6), 0]); w.on_message("dadd", [75, "wall", Vector2i(6, 6), 0, 1, Net.sent]); ok(ids.call() == [71, 75], "a refusal is forgotten: %s" % [ids.call()]); w.on_message("ddel", [75])
	w.on_message("dadd", [74, "crate", Vector2i(2, 6), 0, 2, 1]); w.my_stat()[Rows.Crew.PACK] = {plate = 390, gear = 30}; g.act("deck_load", [74]); ok(f.deck.piece(74).data.chest.values().reduce(func(a, b): return a + b, 0) == 400 and w.pack_load() == 20, "a chest takes 400: %s" % [w.my_stat()[Rows.Crew.PACK]]); ok(g._temps.is_empty(), "nothing left over"); Net.sim = sim; leave(w)
