extends "res://tests/rules_spec.gd"
## What crosses the line: numbers no game can mean, how small a row is, voices and invitations.

## Online, each player's machine judges its own fights and steers its own mounts. The sim must take its word.
func test_trust() -> void:
	var s := sim(); s.trust = true; var got := []; s.emit = func(m, d, spot = 0): if m in ["strike", "drive", "ride", "bupd"]: got.append([m, d, spot])
	var p := s.join(1, "A"); p.pos = Vector3(30, 5, 0); var e := s.spawn("enemy", Vector2(30, -2), "raider"); e.maxhp = 60; e.hp = 60; e.cd = 99
	s.harm.hurt_player(p, 20, Vector2(30, -2)); ok(p.hp == 100 and got.size() == 1 and got[0][0] == "strike", "a blow is only announced"); s.request(1, "took", [20.0, Vector2(30, -2), true, ""]); ok(p.hp == 80, "the player reports it: %.0f" % p.hp)
	s.request(1, "took", [20.0, Vector2(30, -2), true, "parry"]); ok(p.hp == 80 and e.state == "stagger", "a parry staggers"); s.request(1, "attack", [false, 0.0, []]); ok(e.hp == 60, "a miss is a miss"); s.request(1, "attack", [false, PI, [e.id]]); ok(e.hp < 60, "a hit is a hit")
	got.clear(); s.request(1, "enter", [999]); ok(got[0] == ["drive", [0, Vector2.ZERO, 0.0, 999, p.seq], 1], "a refused seat is answered"); var h := s.spawn("harvester", Vector2(60, 0)); s.request(1, "enter", [h.id]); ok(p.vehicle == h.id, "enters from 30 m, as seen on a slow line"); s.request(1, "exit", [Vector2(66, 0), 0.0, 1.0]); ok(h.pos.x == 66.0 and p.vehicle == 0, "leaves it where the driver did")
	var w := s.serpents.spawn_worm(Data.erg_center(0)); w.sub = "brood"; w.state = "circle"; w.t = 0.0; p.pos = s.terrain.at(w.pos); s.request(1, "mount", [w.id]); var at := w.pos; run(s, 1); ok(p.worm == w.id and w.pos == at, "a ridden serpent waits for its rider"); got.clear(); s.request(1, "dismount", []); ok(got[0] == ["ride", [0, w.id, p.seq], 1], "lets go")
	var b := s.fac.add("belt1", Vector2i(20, 20), 0); got.clear(); s.request(1, "rotate", [b.id]); ok(got[0][1][5] == 1 and got[0][1][6] == p.seq, "changes name who asked")

## One guest can neither flood the host nor, through it, everybody else. What is refused is counted, or their guesses would never settle.
func test_allowance() -> void:
	var asked := {}; var tally := [0, 0, 0, 0]; for i in 100: for k in 30: tally[Allowance.ask(asked, 2, "build", ["belt1", Vector2i(k, i), 0], i * 1.0)] += 1
	ok(tally == [3000, 0, 0, 0], "half the rate for 100 s, all of it is done: %s" % [tally]); tally = [0, 0, 0, 0]
	for k in 600: tally[Allowance.ask(asked, 2, "build", [], 200.0)] += 1
	ok(tally == [600, 0, 0, 0], "what a line held back comes at once"); ok(Allowance.ask(asked, 2, "build", [], 200.0) == Allowance.NO and Allowance.ask(asked, 3, "build", [], 200.0) == Allowance.YES, "then no more, from this one"); ok(Allowance.ask(asked, 2, "build", [], 201.0) == Allowance.YES, "a second later again")
	var i := 0; while Allowance.ask(asked, 4, "build", [], 300.0 + i / 3000.0) != Allowance.OUT and i < 9999: i += 1
	ok(i > 3000 and i < 4000, "3000 a second: out after %d" % i); tally = [0, 0, 0, 0]
	for k in 30: tally[Allowance.ask(asked, 5, "chat", ["a"], 400.0)] += 1
	ok(tally == [10, 19, 1, 0], "ten words at once, and told once that it is enough: %s" % [tally]); ok(Allowance.ask(asked, 5, "build", [], 400.0) == Allowance.YES, "whoever talks too much can still build"); ok(Allowance.ask(asked, 5, "chat", ["a"], 402.0) == Allowance.YES, "and talk again")
	ok(Allowance.ask(asked, 6, "tablet_paste", ["a".repeat(Data.TABLET.text)], 400.0) == Allowance.YES and Allowance.ask(asked, 6, "chat", ["a".repeat(70000)], 400.0) == Allowance.NO, "a whole tablet fits, a book does not")
func test_deed_once() -> void:
	var s := sim(); var got := []; s.emit = func(m, d, p = 0): if m == "ach": got.append([d, p])
	s.join(1, "A"); s.join(2, "B"); s.credits = 2e6; run(s, 5.0); ok(got.count(["million", 1]) == 1 and got.count(["million", 2]) == 1, "each of them once: %s" % [got]); got.clear()
	s.join(3, "C"); run(s, 3.0); ok(got.filter(func(q): return q[0] == "million") == [["million", 3]], "and whoever comes later: %s" % [got])
## A line that cannot keep up gets less until it has recovered, and is not asked again and again whether it can.
func test_narrow() -> void:
	var l := Narrow.new(); var t := [0.0]; var go := func(ms: float, sec: float) -> float:   # how long until it changes, or -1
		var was := l.slim; var t0: float = t[0]
		while t[0] < t0 + sec: t[0] += 0.5; if l.feel(ms + 25.0 * sin(t[0] * 7.0), t[0]) != was: return t[0] - t0
		return -1.0
	ok(go.call(150.0, 60.0) == -1.0, "an even line"); ok(go.call(230.0, 20.0) == -1.0, "a little slower is no reason"); ok(go.call(400.0, 0.5) == -1.0 and go.call(150.0, 5.0) == -1.0, "neither is one hitch")
	var a: float = go.call(400.0, 9.0); ok(l.slim and a <= 2.0, "what piles up is seen: %.1f s" % a); ok(go.call(400.0, 20.0) == -1.0, "it stays"); a = go.call(150.0, 20.0); ok(not l.slim and a >= 5.0 and a < 7.0, "and ends 5 s after: %.1f" % a)
	go.call(400.0, 9.0); a = go.call(150.0, 30.0); ok(a >= 10.0 and a < 12.0, "twice as long if that was too early: %.1f" % a); go.call(150.0, 90.0); go.call(400.0, 9.0); a = go.call(150.0, 20.0); ok(a < 7.0, "forgiven: %.1f" % a)
	go.call(450.0, 9.0); ok(l.slim and go.call(450.0, 900.0) > 100.0 and not l.slim, "a way that has become longer is not a full one for ever")
## What no game can mean never reaches the rules: it would stay in the world, and in its save.
func test_impossible_numbers() -> void:
	var s := sim(); s.trust = true; var p := s.join(1, "A"); s.join(2, "B"); var h := s.spawn("harvester", Vector2(60, 0)); p.pos = s.terrain.at(h.pos); s.request(1, "enter", [h.id]); var asked := p.seq
	for a in [[Vector2(NAN, 0), 0.0, 1.0], [Vector2(66, 0), NAN, 1.0], [Vector2(66, 0), 0.0, INF], [Vector2(1e30, 0), 0.0, 1.0], [Vector2(66, 0), 0.0, 1.0, {x = [NAN]}]]: s.request(1, "exit", a); ok(p.vehicle == h.id and h.pos == Vector2(60, 0), "refused: %s" % [a])
	ok(p.seq == asked + 5, "but counted, or their game waits for the answer"); s.request(1, "exit", [Vector2(66, 0), 0.5, 1.0]); ok(p.vehicle == 0 and h.pos == Vector2(66, 0), "a good word still counts")
	var k: String = Data.BUYABLE[0]; var had: Variant = s.storage.get(k, 0); s.credits = 1e6; if s.fac.of("hub").is_empty(): s.fac.add("hub", Vector2i.ZERO, 0)
	for q in [0.5, -1, NAN, "x", null]: s.request(1, "buy", [k, q])
	s.request(1, "buy", [k]); ok(typeof(s.storage.get(k, 0)) == TYPE_INT and s.storage.get(k, 0) == had, "nobody buys half of one: %s" % s.storage.get(k, 0)); s.request(1, "buy", [k, 2]); ok(s.storage[k] == had + 2, "but two of it")
	for v in [NAN, -INF, Vector2(0, INF), Vector3(0, 5000, 0), PackedFloat32Array([0, NAN]), PackedVector2Array([Vector2(NAN, 0)]), {NAN: 1}, [[[INF]]], Callable(), RID(), Color.RED]: ok(not Wire.sane(v), "not %s" % v)
	for v in [0, 1.5, "", &"a", null, true, Vector2(3300, -3300), Vector3(0, 200, 0), Vector2i(-1600, 9), Rect2i(0, 0, 9, 9), [1, [Vector2.ONE]], {a = 1}, PackedInt32Array([1]), PackedByteArray([1])]: ok(Wire.sane(v), "%s is fine" % [v])
	var good := [Vector3.ONE, 0.0, 0.0, 0, 0, Vector2.ONE, 0.0, 0.0, false, 1.0, 0, 0.0, 0, 0, 0]; ok(Wire.stands(good), "somebody walks"); ok(not Wire.stands(good.slice(0, 11)), "half a word is none")
	for i in good.size(): for v in [NAN, INF, "x", Vector3(1e30, 0, 0)]: if i < 8 or i in Wire.NUMBERS: var bad := good.duplicate(); bad[i] = v; ok(not Wire.stands(bad), "%d is not %s" % [i, v])

## Every byte of a row is 2 kbit/s for each guest of a full crew, and 8 guests on 256 kbit/s each have to fit with a late world around them.
func test_wire_slim() -> void:
	var s := sim(); for i in 8: var p := s.join(1000000000 + i, "P%d" % i); p.pos = Vector3(-1200.123 + i, 38.5, 933.77); p.yaw = -3.0; p.look = 3.1; p.pitch = 1.5 - i * 0.4; p.stamp = 36000.3 + i
	var b := Wire.pack_people(s.views.player_snapshot()); ok(b.size() <= 8 * 25 + 1, "eight who walk are %d bytes" % b.size()); var r := Wire.unpack_people(b)
	for i in 8: ok(r[i][0] == 1000000000 + i and r[i][1].distance_to(Vector3(-1200.123 + i, 38.5, 933.77)) < 0.001 and absf(r[i][9] - 36000.3 - i) < 0.0002 and absf(r[i][2] + 3.0) < 0.001 and absf(r[i][12] - 3.1) < 0.001 and absf(r[i][3] - 1.5 + i * 0.4) < 0.01, "each as they were: %s" % [r[i]])
	ok(Wire.KINDS.size() <= 16 and Wire.STATES.size() <= 64 and Wire.SUBS.size() <= 256, "one more than fits would spoil the rest of its row: %d kinds, %d states, %d of them" % [Wire.KINDS.size(), Wire.STATES.size(), Wire.SUBS.size()])
	for i in 40: var e := s.spawn("enemy", Vector2(420.5 + i, -300.25), "raider"); e.state = "walk"; e.house = i % 4
	var l := Wire.pack_ents(1.0, s.views.ent_snapshot()); ok(l.size() == 1 and l[0].size() <= 40 * 18 + 11, "forty raiders are %d bytes in %d" % [l[0].size(), l.size()])
	for i in 300: var h := s.spawn("harvester", Vector2(i, 7)); h.driver = 2000000000 + i; h.hopper = 12.5; h.lift = 0.5; h.house = 3
	l = Wire.pack_ents(1.0, s.views.ent_snapshot()); var count := 0; for q in l: ok(q.size() < 1200, "packet of %d" % q.size()); count += Wire.unpack_ents(q)[1].size()
	ok(count == s.ents.size() and Wire.unpack_ents(l[-1])[1][-1][9] == 2000000299, "all of them, however many: %d" % count)
	var one := {a = 1, b = {x = 1, y = [1, {z = 2}], w = {q = 1}}, c = "c", d = {}}; var two := {a = "1", b = {x = 1, y = [1, {z = 3}], w = {}}, d = {n = 1.5}, e = null}; var d := Wire.diff(one, two); var got := one.duplicate(true); Wire.patch(got, bytes_to_var(var_to_bytes(d)))
	ok(got == two, "what has changed makes the new out of the old: %s" % [got]); ok(Wire.diff(two, two.duplicate(true)) == [], "nothing for nothing"); ok(not str(d).contains("\"x\""), "and only that: %s" % [d])
	ok(d[0].size() == 2 and d[0].has("a") and d[0].has("e") and d[1].size() == 1 and d[1].has("c"), "new and gone: %s" % [d]); Wire.patch(got, []); ok(got == two, "nothing changes nothing")
func test_wire() -> void:
	var s := sim(); s.join(1, "A"); for k in Data.ENEMIES: s.spawn("enemy", Vector2(3.25, -7.5), k).state = "wind"
	s.spawn("enemy", Vector2(4, 4), "champion").state = "thrown"; s.spawn("guard", Vector2.ONE).state = "fight"; s.spawn("thopter", Vector2.ONE).y = 40.0; s.spawn("dove", Vector2(-700.25, 3)).y = 61.5; s.spawn("eagle", Vector2(9, 3)).y = 259.0; var up := s.spawn("enemy", Vector2(9, 3), "raider"); up.state = "seized"; up.y = 257.7; s.spawn("worm", Vector2(1, 5), "young").state = "ride"; s.spawn("harvester", Vector2(2, 5), "lent").state = "idle"; var h := s.spawn("harvester", Vector2(-900.5, 12.0)); h.auto = true; h.state = "unload"; h.hopper = 1234.0; s.serpents.spawn_worm(Vector2(0, 200)).state = "emerge"; for i in 60: s.spawn("enemy", Vector2(i, i), "raider").state = "walk"
	var car := s.spawn("chariot", Vector2(12.5, -80.25)); car.state = "low"; car.y = 1234.5; car.hopper = 13.9; car.t = 200.0; car.house = 4; s.spawn("chariot", Vector2.ONE).state = "wait"; ok(Wire.KINDS.slice(0, 7) == ["harvester", "thopter", "worm", "enemy", "guard", "wreck", "airlifter"] and Wire.STATES.find("land") == 19, "what was there keeps its number")
	var rows := s.views.ent_snapshot(); var parts := Wire.pack_ents(12.5, rows); var back := []; for q in parts: ok(q.size() < 1200, "packet of %d bytes" % q.size()); var u := Wire.unpack_ents(q); ok(u[0] == 12.5 and u[3] == parts.size(), "header"); back.append_array(u[1])
	ok(back.size() == rows.size(), "all rows arrive"); for i in rows.size(): for k in rows[i].size(): var a = rows[i][k]; var b = back[i][k]; ok(absf(float(a) - float(b)) < 0.05 if (a is float or a is int) else a == b, "row %d field %d: %s became %s" % [i, k, a, b])
	var p: Sim.P = s.players[1]; p.pos = Vector3(1, 2, 3); p.stamp = 4.5; p.steer = Vector3(5, 6, 7); p.anim = 37; p.vehicle = 9; var v: Array = Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))[0]; ok(v[1] == p.pos and v[4] == 37 and v[5] == 9 and v[9] == 4.5 and v[10] == p.steer, "people")
	for q in [[-3, 7], [70000, 255], [0, 0]]: p.on = q[0]; p.seat = q[1]; v = Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))[0]; ok(v.size() == 17 and v[13] == q[0] and v[14] == q[1] and v[1] == p.pos, "held by %d on %d: %s" % [q[0], q[1], v.slice(13)])
	for i in 7: s.join(1000000000 + i, "P")
	var full := Wire.pack_people(s.views.player_snapshot()); ok(Wire.unpack_people(full).size() == 8 and full.size() < 1200, "eight people are %d bytes" % full.size())
	ok(Wire.unpack_ents(Wire.pack_ents(1.0, [])[0])[1].is_empty(), "an empty world is still a message")
	var rules := FileAccess.get_file_as_string("res://scripts/sim/sim.gd"); for f in DirAccess.get_files_at("res://scripts/sim/core"): if f.ends_with(".gd"): rules += FileAccess.get_file_as_string("res://scripts/sim/core/" + f)
	var find := RegEx.create_from_string("(?<!func )spawn\\(\"(\\w+)\"|\\b\\w+\\.state = \"(\\w*)\"")
	for m in find.search_all(rules): ok(Wire.KINDS.has(m.get_string(1)) if m.get_string(1) else Wire.STATES.has(m.get_string(2)), "Wire can send %s" % m.get_string())
	for sub: String in Brood.OURS + Data.BIG + Data.LENT + Data.ENEMIES.keys(): ok(Wire.SUBS.has(sub), "Wire can send a %s: else friends see nothing at all while one is about" % sub)

## 8 m/s in a circle, sent 30 times a second over a line that delays each packet differently and loses some.
func test_track() -> void:
	seed(3); var b := NativeBeat.new(); var track_row := NativeTrack.new(); track_row.seat(b, Vector3.ZERO, 0.0); var mail := []; var worst := 0.0; var last := Vector3.ZERO; var at := func(t: float) -> Vector3: return Vector3(sin(t * 0.4), 0, cos(t * 0.4)) * 20.0
	for f in 60 * 12:
		var now := f / 60.0; if f % 2 == 0 and randf() > 0.03: mail.append([now + 0.06 + absf(randfn(0.0, 0.03)), now])
		for m in mail.duplicate(): if m[0] <= now: mail.erase(m); b.heard(m[1]); track_row.push(m[1], at.call(m[1]), 0.0)
		b.step(1.0 / 60.0); track_row.play(1.0 / 60.0); var v := track_row.pos.distance_to(last) * 60.0; last = track_row.pos; if now > 3.0: worst = maxf(worst, absf(v - 8.0))
	ok(worst < 2.4, "speed stays even, worst error %.2f m/s" % worst); ok(last.distance_to(at.call(12.0)) < 3.2, "%.1f m behind" % last.distance_to(at.call(12.0)))
	# onto a deck that is half a metre further on their machine: nobody sees them leap there
	var off := Vector3(0, 0, 0.6); b = NativeBeat.new(); for i in 30: b.heard(i / 30.0); b.step(1.0 / 30.0)
	track_row.enter(b, off, Vector3.ZERO, 0.0); last = off; worst = 0.0
	for f in 30:
		if f % 2 == 0: b.heard(1.0 + f / 60.0); track_row.push(1.0 + f / 60.0, Vector3(f * 0.05, 0, 0), 0.0)
		b.step(1.0 / 60.0); track_row.play(1.0 / 60.0); worst = maxf(worst, track_row.pos.distance_to(last)); last = track_row.pos
	ok(worst < 0.15 and absf(last.z) < 0.02, "over within half a second, %.2f m in one picture at most" % worst)
## Who was in a world from before there was a word for each is found by name, once, and keeps all there is of them.
func test_claimed_by_name() -> void:
	var s := sim(); s.salt = "00000000000000ff"; var old := s.roster.folk_key("00000000000000aa"); s.join(1, "Asher", "00000000000000aa"); s.join(2, "Eve", "00000000000000bb"); var eve := s.roster.folk_key("00000000000000bb"); s.stays[old] = [500.0, 1.0]; s.leave(1)
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); d.erase("kin"); var t := Sim.from_save(d); var A := "1111111111111111"; var E := "2222222222222222"; var X := "3333333333333333"
	t.roster.claim(A, " asher "); ok(t.roster.folk_key(A) == old and t.join(3, "asher", A).id == old and t.stays[old][0] >= 500.0, "found by name"); t.roster.claim(X, "Asher"); ok(t.roster.folk_key(X) != old, "but only once"); t.join(4, "Asher", X); ok(t.players[4].name == "Asher 2" and t.folk.size() == 3, "the next one is somebody else")
	t.roster.claim(E, "Nobody", eve); ok(t.roster.folk_key(E) == eve, "or by what they were called, if that is known"); t.leave(4); var u := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); ok(u.kin == t.kin and u.kin.size() == 3 and u.roster.folk_key(A) == old and u.roster.mark() == t.roster.mark(), "saved: %s" % [u.kin])
	u.gear = {"Asher": ["hooks"]}; ok(u.join(5, "Bea", A).id == old and u.gear == {"Bea": ["hooks"]}, "and another name takes their things along: %s" % [u.gear])
	s.roster.claim(E, "Eve"); ok(s.roster.folk_key(E) != eve, "nobody takes the place of one who is here")
	for x in [5, {5: 5}, {A: "zz"}, {A: X}, {A: old, E: old}]: d.kin = x; var v := Sim.from_save(d.duplicate(true)); ok(v.kin.size() == int(x is Dictionary and x.get(A) == old), "strange: %s" % [x])
func test_invite() -> void:
	ok(Invite.private("192.168.0.1") and Invite.private("172.20.1.1") and Invite.private("100.90.0.1") and not Invite.private("172.40.1.1") and not Invite.private("8.8.8.8"), "home addresses")
	for q in [["1.2.3.4", ["1.2.3.4", 5]], [" 1.2.3.4:30000 ", ["1.2.3.4", 30000]], ["host.example:24545/", ["host.example", 24545]], ["udp://host.example", ["host.example", 5]], ["fe80::1", ["fe80::1", 5]], ["[fe80::1]:7000", ["fe80::1", 7000]], ["1.2.3.4 : 80", ["1.2.3.4", 80]],
			["", []], [":24545", []], ["host:", []], ["host:abc", []], ["host:70000", []], ["host:0", []], ["two words", []], ["[fe80::1", []]]: ok(Invite.parse(q[0], 5) == q[1], "'%s' is %s" % [q[0], Invite.parse(q[0], 5)])
	ok(Invite.written("1.2.3.4", 5) == "1.2.3.4:5" and Invite.parse(Invite.written("fe80::1", 7), 5) == ["fe80::1", 7], "written so that it can be read")
	ok(Invite.likeliest(["172.20.0.1", "100.90.0.1", "192.168.1.20"], ["172.20.0.1"]) == ["192.168.1.20", "100.90.0.1", "172.20.0.1"], "the network of the house first")
	var ask := Invite.question(); var head := func(count: int) -> PackedByteArray: return PackedByteArray([1, 1, 0, count]) + ask.slice(4, 20)   # 203.0.113.9
	var hidden := PackedByteArray([0, 0x20, 0, 8, 0, 1, 1, 2, 203 ^ 0x21, 0 ^ 0x12, 113 ^ 0xA4, 9 ^ 0x42]); var other := PackedByteArray([0x80, 0x22, 0, 3, 65, 66, 67, 0])
	ok(Invite.answer(head.call(20) + other + hidden, ask) == "203.0.113.9" and Invite.answer(head.call(12) + PackedByteArray([0, 1, 0, 8, 0, 1, 1, 2, 203, 0, 113, 9]), ask) == "203.0.113.9", "our address in an answer")
	ok(Invite.answer(head.call(12) + hidden, Invite.question()) == "" and Invite.answer(head.call(12) + hidden.slice(0, 7), ask) == "" and Invite.answer(PackedByteArray([1, 1]), ask) == "", "an answer to somebody else, or half of one")
## A host in a public world is a stranger. What it sends may be wrong, but ends nobody's game and takes no room to speak of.
func test_hostile_host() -> void:
	var tints := NativeSpice.new(); tints.apply_tints(PackedByteArray([0, 0, 0, 244])); tints.apply_tints(PackedByteArray([255, 255, 9])); tints.apply_tints(PackedByteArray())
	var s := sim(); var was := s.spice.reserve; s.spice.nat.apply_tints(PackedByteArray([1, 0, 0, 255, 255, 255, 7])); ok(s.spice.reserve == was, "what is no cell changes none")
	var D := preload("res://scripts/sim/parts/damage.gd"); var x := [[["a"]], []]; ok(D.opened(D._pack(x)) == x, "ruins arrive"); var b: PackedByteArray = D._pack(x)[0]
	for bad in [[], [b], [b, -1], [b, 1 << 40], [b, 3], [b, "x"], [1, 2], [PackedByteArray([1, 2, 3]), 9], D._pack([1]), D._pack([1, 2])]: ok(D.opened(bad) == [[], []], "nothing out of %s" % [bad])
	var L := preload("res://scripts/sim/parts/ledger.gd"); var cut := PackedByteArray([255, 255, 0, 2]); ok(L.decode(cut).is_empty(), "a page of the ledger that says it has 65,535 rows and has none"); cut.append_array([7, 0]); cut.resize(4 + 34); cut[36] = 9; ok(L.decode(cut).keys() == [7] and L.decode(cut)[7][7] == PackedByteArray([9, 0]), "what is there is read")
	for k in ["belt1", "sorter", "miner", "tunnel"]:   # there are four ways to face, and every other number is one of them
		for rot in [255, -1, 4, 1 << 40, -9223372036854775807]: var at := Vector2i(300, 300); var o := s.fac.add(k, at, rot); s.fac.set_rot(o, rot); s.fac.nat.belt_bytes(); s.tick(); s.fac.remove(o)
## The host's gate for voices: a voice passes, a flood does not, and only so many speak at once.
func test_voice_gate() -> void:
	var f := {}; var count := 0
	for i in 250: count += int(Talk.may(f, 2, i * 0.04))
	ok(count == 250, "ten seconds of speech pass whole: %d" % count); count = 0
	for i in 10000: count += int(Talk.may(f, 3, 20.0 + i * 0.001))
	ok(count > 250 and count < 350, "a thousand a second are cut to %d in ten seconds" % count)
	f = {}; count = 0; for i in 100: for id in range(2, 9): count += int(Talk.may(f, id, 40.0 + i * 0.04 + id * 0.001))
	ok(count == 100 * Talk.TALKERS, "seven at once: %d of 700 pass, %d voices" % [count, Talk.TALKERS]); ok(Talk.may(f, 8, 60.0), "the others may once it is quiet")
	f = {}; for i in 12: Talk.may(f, 2, 80.0)
	ok(Talk.may(f, 2, 80.0), "a lump after a stall passes")
## From sound to packets and back, plain and in the tongue of angels, with loss and rubbish in between.
func test_voice_packets() -> void:
	for secret in [false, true]:
		var m := NativeMouth.at(48000.0, 5); var out := []; var ph := 0.0; ok(m.feed(PackedVector2Array(), true, secret).is_empty(), "no sound, no packets")
		for i in 180:
			var x := PackedVector2Array(); x.resize(800)
			for k in 800: var s := (i * 800 + k) / 48000.0; ph += (140.0 + 25.0 * sin(s * 3.0)) / 48000.0; var y := (sin(TAU * ph) + 0.5 * sin(TAU * 2 * ph) + 0.4 * sin(TAU * 5 * ph)) * 0.2 * (0.55 - 0.45 * cos(TAU * 4.0 * s)); x[k] = Vector2(y, y)
			out.append_array(m.feed(x if i < 150 else PackedVector2Array(range(800).map(func(_q): return Vector2.ZERO)), i < 150, secret))
		ok(out.size() > 58 and out.size() < 75 and out.all(NativeEar.sane) and out.all(func(b): return b.size() <= 160 and (b[0] & 1 == 1) == secret), "%d packets for 2.5 s, marked %s" % [out.size(), secret]); ok(m.feed(PackedVector2Array(), false, secret).is_empty(), "silent afterwards")
		var e := NativeEar.at(1); var top := 0.0; var loud := 0; var i := 0
		while i < out.size() or e.busy():
			if i < out.size() and i % 9 != 4: ok(e.push(out[i]), "taken")
			i += 1; for v in e.pull(1280): top = maxf(top, absf(v.x)); loud += int(absf(v.x) > 0.02)
			for v in e.far(): top = maxf(top, absf(v.x))
		var c := e.count(); ok(c[0] > 48 and c[1] + c[2] >= 5 and c[3] <= 1, "played, mended, guessed, late: %s" % c); ok(top > 0.1 and top <= 1.0 and loud > 20000 and e.foreign() == secret, "it can be heard and does not clip: %.2f, %d" % [top, loud])
		for k in out.size(): var b: PackedByteArray = out[k]; var fat := b.duplicate(); fat.resize(161); ok(not NativeEar.sane(b.slice(0, 5)) and not NativeEar.sane(fat), "cut and overlong"); b = b.duplicate(); b[3] = 0x7c; ok(not NativeEar.sane(b) and not e.push(b), "of another kind")
## Near it comes from the body, far away on the wind, and never not at all.
func test_voice_places() -> void:
	var last := 9.0
	for d in range(0, 400, 2): var v: Vector2 = Talk.gains(d, false, false); ok(v.x <= last and v.x + v.y > 0.3 and v.x <= 1.0 and v.y <= 1.0, "%d m: %s" % [d, v]); last = v.x
	ok(Talk.gains(3.0, false, false) == Vector2(1, 0) and Talk.gains(200.0, false, false) == Vector2(0, Talk.AFAR), "both ends"); ok(Talk.gains(5.0, true, true) == Vector2(1, 0), "in the same cabin"); ok(Talk.gains(25.0, false, true).x == 0.0, "through a cabin wall only on the wind")
