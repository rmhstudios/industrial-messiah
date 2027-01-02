extends "res://tests/rules_spec.gd"
## The back of the Behemoth and what is done up there.

# ---------------------------------------------------------------- the deck on the back of the Behemoth
## Where it is bought and where it is learned one reads that it can be lived on, and where one gets up.
func test_deck_known() -> void: for t: String in [Data.TECHS.behemoth.desc, Data.GIANTS.behemoth.say]: ok("on its back" in t and "stair at its tail" in t, "said: " + t)
## Its shape: a flat garden, a stair one can walk all the way, a rail one has to jump, a shell nobody stands on.
func test_deck_shape() -> void:
	ok(Deck.floor_y(Vector3(0, 17.75, 0)) == 17.75 and Deck.floor_y(Vector3(6.9, 17.75, 13.3)) == 17.75, "flat")
	for x in [0, 7]: for z in [0, 10]: ok(Deck.on_top(Deck.AT + Vector3(x, 0, z) * 2.0 * Vector3(1, 0, 1)), "corner %s is in the garden" % [[x, z]])
	var q := Vector3(2.6, 0.3, 38.2); var worst := 0.0; var below := 0.0
	while q.z > 14.0:
		var y := Deck.floor_y(q); worst = maxf(worst, absf(y - q.y)); q.y = y; if not Deck.on_top(q): below = maxf(below, Deck.shell_y(q) - y)
		q.z -= 0.25
	ok(worst <= 0.55 and q.y == 17.75, "one walks up without a jump: %.2f m at most, ends at %.2f" % [worst, q.y]); ok(below <= 0.25, "nowhere hidden in the shell: %.2f m" % below)
	q = Vector3(2.6, 17.75, 14.0); while q.z < 38.0: q.z += 0.25; var y := Deck.floor_y(q); worst = maxf(worst, absf(y - q.y)); q.y = y
	ok(worst <= 0.55 and q.y < 1.0, "and down again: %.2f" % worst)
	ok(Deck.rail(Vector3(9.0, 17.75, 2), Vector3(9.7, 17.75, 2)) and Deck.rail(Vector3(9.7, 17.75, 2), Vector3(9.0, 17.75, 2)), "the rail stops both ways"); ok(not Deck.rail(Vector3(9.0, 18.8, 2), Vector3(9.7, 18.8, 2)), "not who jumps"); ok(not Deck.rail(Vector3(2.6, 18.0, 17.7), Vector3(2.6, 18.0, 17.9)) and Deck.rail(Vector3(0.0, 18.0, 18.3), Vector3(0.0, 18.0, 18.5)), "open at the stair, not beside it"); ok(Deck.rail(Vector3(2.6, 17.75, -12.5), Vector3(2.6, 17.75, -13.1)), "nor in front")
	ok(Deck.slides(Vector3(0, 17.75, 0)) == Vector3.ZERO and Deck.slides(Vector3(2.6, 12.0, 28.6)) == Vector3.ZERO, "one stands on deck and stair"); var out := Deck.slides(Vector3(14, 14, 2)); ok(out.x > 8.0 and absf(out.length() - 9.0) < 0.01 and out.y == 0.0, "and slides off the shell: %s" % out)
	ok(Deck.floor_y(Vector3(20, 5, 0)) == -INF and Deck.floor_y(Vector3(2.6, 0.0, 39.0)) == -INF, "beyond it there is nothing")
func test_deck() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; ok(p.on == e.id and p.seat == 255, "up the stair"); up_deck_(p)
	var had := s.storage.duplicate(); s.request(1, "deck_build", ["belt1", Vector2i(3, 3), 0]); s.request(1, "deck_build", ["wall", Vector2i(7, 3), 0]); ok(v.deck.pieces() == 0 and s.storage == had, "no streams, nothing beyond the edge")
	for x in 7: for y in 9: s.request(1, "deck_build", ["wall", Vector2i(x, y), 0])
	ok(v.deck.pieces() == 60 and had.plate - s.storage.plate == 480, "60 pieces, paid for"); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == v.deck.rows() and v.deck.rows().size() == 60, "saved")
	ok(s.fac.of("wall").is_empty() and s.fac.count.get("wall", 0) == 0 and s.fac.all.size() == 1, "the plateau knows nothing of it"); e.hp = 5200.0; s.jaws.bite(s.spawn("worm", e.pos, "old")); ok(e.hp > 0.0 and v.deck.pieces() == 60 and p.on == e.id, "a bite it lives through costs no piece: %.0f" % e.hp)
	e.hp = 1000.0; var told := Probe_.new(); s.add_part("probe", told); s.jaws.bite(s.spawn("worm", e.pos, "old")); ok(s.crawlers.giant("behemoth") == null and s.storage.plate == had.plate - 240 and p.on == 0, "lost: half of it in the stores, people on their feet"); ok(v.deck.pieces() == 0 and v.keep().is_empty() and p.hp == Data.PLAYER_HP, "nothing is left of it, and the blow was not theirs")
## Who may get on, and off.
func test_deck_on() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var q := Vector3(2.6, 0.3, 38.0); var there := p.pos; var low := [] ; s.emit = func(m, d, peer): low.append([m, d, peer])
	s.tick(); ok(p.pos.distance_to(there) < 0.01 and not s.afoot(p) and not s.seats.in_belly(p), "where the stair is, and not on foot"); s.request(1, "deck_off", [there + Vector3(3, 0, 0)]); ok(p.on == 0 and p.pos == there + Vector3(3, 0, 0), "off where they say")
	p.pos = there + Vector3(200, 0, 0); s.request(1, "deck_on", [e.id, q]); ok(p.on == 0, "not from far away"); p.pos = there; for a in [[], [e.id], [e.id, 3], ["x", q], [e.id, Vector3(NAN, 0, 0)], [99999, q]]: s.request(1, "deck_on", a); ok(p.on == 0, "nonsense: %s" % [a])
	var h := s.spawn("harvester", e.pos); s.request(1, "deck_on", [h.id, q]); ok(p.on == 0, "only the Behemoth"); s.request(1, "deck_build", ["wall", Vector2i(3, 3), 0]); ok(s.parts.village.deck.pieces() == 0, "one builds only from up there")
	s.request(1, "deck_on", [e.id, q]); s.request(1, "deck_off", [there + Vector3(500, 0, 0)]); ok(p.on == 0 and p.p2().distance_to(e.pos) < 40.0, "nobody gets off half a map away"); p.pos = there; s.request(1, "deck_on", [e.id, q]); e.lift = 0.5; var was := s.time; run(s, 5.0); ok(p.on == e.id and s.time > was + 4.9, "they stay on while a cherub carries it"); up_deck_(p)
	for a in [["deck_build"], ["deck_build", "wall"], ["deck_build", 3, Vector2i(1, 1), 0], ["deck_build", "wall", "x", 0], ["deck_build", "nothing", Vector2i(1, 1), 0], ["deck_build", "smelter", Vector2i(1, 1), 0], ["deck_line", "wall", [3]], ["deck_line", "wall"], ["deck_remove", 5], ["deck_remove", "x"], ["deck_bed", 1], ["deck_load", 1], ["deck_bed"], ["deck_load"]]: s.request(1, a[0], a.slice(1))
	ok(s.parts.village.deck.pieces() == 0 and s.parts.village.deck.fac.all.size() == 70 and s.beds.is_empty(), "nonsense builds nothing"); low.clear(); s.request(1, "deck_line", ["wall", [[Vector2i(1, 1), 0], [Vector2i(1, 1), 0], [Vector2i(9, 1), 0], [Vector2i(2, 1), 0]]])
	ok(low.filter(func(m): return m[0] == "dadd").map(func(m): return m[1][2]) == [Vector2i(1, 1), Vector2i(2, 1)] and low.all(func(m): return m[0] != "toast"), "a line leaves out what does not fit: %s" % [low]); s.storage.plate = 3; low.clear(); s.request(1, "deck_build", ["wall", Vector2i(4, 4), 0]); ok(low.any(func(m): return m[0] == "toast" and m[1][0].begins_with("Missing: ")), "poor")
	low.clear(); s.request(1, "deck_remove", [71]); ok(s.storage.plate == 11 and low.any(func(m): return m[0] == "ddel" and m[1] == [71]), "taken down for its full price: %s" % [low]); ok(s.parts.village.hello(p).rows.size() == 1 and s.parts.village.hello(p).aboard[0] == e.id, "whoever joins hears of all of it")
func test_deck_room() -> void:
	var u := upon(); var s: Sim = u[0]; up_deck_(u[2]); var d: Deck = u[3].deck; var heard := []; s.emit = func(m, x, _p): if m == "toast": heard.append(x[0])
	s.request(1, "deck_build", ["bed", Vector2i(5, 5), 0]); ok(d.pieces() == 0 and heard == ["Needs a finished room"], "a bed needs a room: %s" % [heard]); house(s); ok(d.pieces() == 12 and d.fac.indoors(Vector2i(2, 2)), "a room of %d pieces" % d.pieces())
	s.request(1, "deck_build", ["bed", Vector2i(3, 3), 0]); ok(d.pieces() == 13, "in it stands a bed"); s.request(1, "deck_build", ["panel", Vector2i(7, 0), 0]); s.request(1, "deck_build", ["panel", Vector2i(0, 10), 1]); s.request(1, "deck_build", ["panel", Vector2i(8, 0), 0]); s.request(1, "deck_build", ["crate", Vector2i(6, 6), 0]); ok(d.pieces() == 15 and heard.count("Off the deck") == 2, "walls stand on the very edge, chests need all of their place: %s" % [heard])
	var A := Deck.AT + Vector3(0, 17.75, 0); var out := A + Vector3(3.5, 0, 5.0); ok(d.wall(A + Vector3(3.5, 0, 7.0), A + Vector3(4.5, 0, 7.0)) != null, "the wall stops them"); ok(d.wall(out, out + Vector3(1, 0, 0)) == null, "the doorway does not")
	ok(d.surface(A + Vector3(5, 0, 5))[0] == 17.75 and d.surface(A + Vector3(5, 0, 5))[1] == null and d.surface(A + Vector3(5, 4.0, 5))[0] == 17.75 + Data.ROOM_H + 0.25 and d.surface(A + Vector3(-3, 0, 0))[0] == -INF, "floor, roof and nothing beyond"); ok(absf(d.surface(A + Vector3(7, 0, 7))[0] - 18.3) < 0.001 and d.surface(A + Vector3(7, 0, 7)).size() == 2, "one steps onto a bed")
	var o := Deck.new(s); o.put("wall", Vector2i(0, 0), 0); ok(o.surface(A + Vector3(1, 0, 1)).size() == 3 and o.surface(A + Vector3(1, Data.TOP.wall, 1))[0] == 17.75 + Data.TOP.wall and o.surface(A + Vector3(1, Data.TOP.wall, 1)).size() == 2, "not onto a bulwark, but one stands on it")
	var rows := d.rows(); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == rows, "a room is saved as it is")
	var plates: int = s.storage.plate; for i in rows: if i[1] in ["panel", "door"] and i[2] != Vector2i(7, 0) and i[2] != Vector2i(0, 10): s.request(1, "deck_remove", [i[0]])
	ok(s.storage.plate - plates == 7 * 2 + 3 + 4 and d.fac.of("bed").size() == 1 and d.pieces() == 3, "roofs that nothing holds come down with the last wall and are paid back: %d" % (s.storage.plate - plates)); t = Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == d.rows(), "a bed whose room was taken down stays, also in a save")
## What comes out of a file may be anything.
func test_deck_strange() -> void:
	var u := upon(); var s: Sim = u[0]; up_deck_(u[2]); var v: Village = u[3]; house(s); s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); var good := v.deck.rows(); var id: int = good[-1][0]; v.deck.piece(id).data.chest.plate = 7; good = v.deck.rows()
	var bad := [[5, "wall", Vector2i(0, 0), 0, {}], [200, "belt1", Vector2i(0, 0), 0, {}], [201, "wall", Vector2i(9, 0), 0, {}], [202, "wall", Vector2i(5, 5), 0, {}], ["x"], 3, [203, "wall", 4, 0, {}], [id, "wall", Vector2i(0, 0), 0, {}], [204, "smelter", Vector2i(0, 0), 0, {}]]
	var w := Village.new(); w.s = s; w.take({rows = bad + good, next = "x", more = 1}); ok(w.deck.rows().filter(func(r): return r in good).size() == good.size() - 1 + int(id in w.deck.rows().map(func(r): return r[0]) and w.deck.piece(id).type == "crate"), "all that is sound is there"); ok(w.deck.rows().all(func(r): return r in good or r[1] == "wall"), "and nothing strange: %s" % [w.deck.rows()])
	@warning_ignore("integer_division")
	w.take({rows = [[90, "crate", Vector2i(0, 0), 0, {plate = 900, nonsense = 4, gear = -3}]]}); ok(w.deck.rows() == [[90, "crate", Vector2i(0, 0), 0, {plate = 400}, 1]], "a chest holds 400: %s" % [w.deck.rows()]); w.take({}); w.take({rows = 3}); var many := []; for i in 70: many.append([100 + i, "wall", Vector2i(i % 7, i / 7), 0, {}])
	w.take({rows = many}); ok(w.deck.pieces() == 60, "60 at most"); s.request(1, "deck_build", ["wall", Vector2i(0, 9), 0]); var save := s.to_save(); save.harvesters.clear(); var plate: int = save.storage.plate; var t := Sim.from_save(bytes_to_var(var_to_bytes(save))); t.join(1, "A"); t.raid_t = 1e9; run(t, 1.2)
	@warning_ignore("integer_division")
	ok(t.parts.village.deck.pieces() == 0 and t.storage.plate == plate + 7 + (7 * 2 + 3 + 4 + 20 + 8) / 2, "a save without the Behemoth: as if it had just been lost, %d" % (t.storage.plate - plate))

	# a bed that is none: only their place to wake is lost
	u = upon(); s = u[0]; up_deck_(u[2]); v = u[3]; s.request(1, "deck_build", ["wall", Vector2i(2, 2), 0]); save = s.to_save(); save.beds = {A = -v.deck.rows()[0][0], B = -12345, C = -3}; t = Sim.from_save(bytes_to_var(var_to_bytes(save))); t.raid_t = 1e9
	for i in 3: var p := t.join(i + 1, "ABC"[i]); ok(p.on == 0 and p.p2().distance_to(t.home()) < 30.0, "%s wakes at home" % p.name)
func test_deck_raise() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; up_deck_(p); for k in Data.ITEMS: s.storage[k] = 1000
	for t in ["steelwork", "frames", "watch2"]: s.techs[t] = true
	var told := []; s.emit = func(m, d, to = 0): if m in ["draised", "toast", "dadd"]: told.append([m, d, to])
	house(s); for q in [["crate", Vector2i(5, 5)], ["rack", Vector2i(2, 2)], ["turret", Vector2i(0, 7)], ["wall", Vector2i(6, 3)]]: s.request(1, "deck_build", [q[0], q[1], 0])
	var l := []; for k in ["crate", "rack", "turret", "wall"]: l.append_array(v.deck.of(k))
	ok(l.size() == 4, "built: %d" % l.size()); var ids: Array = l.map(func(b): return b.id); var c: Factory.B = l[0]; var had := s.storage.duplicate(); told.clear()
	s.request(1, "deck_raise", [ids + ids, 0]); ok(l.all(func(b): return b.tier == 2), "all raised: %s" % [l.map(func(b): return b.tier)]); ok(told.size() == 1 and told[0][0] == "draised" and told[0][1][0].size() == 4 and told[0][1][1] == 1 and told[0][2] == 0, "told once to all: %s" % [told])
	var paid := {}; for b: Factory.B in l: var d := Tiers.step(b.type, 1, 2, s.covenant); for k in d: paid[k] = paid.get(k, 0) + d[k]
	for k in paid: ok(had[k] - s.storage[k] == paid[k], "paid %s once" % k)
	ok(c.def.cap == 800 and v.deck.of("turret")[0].def.dps == 18.0, "shelves and eyes of the second tier"); e.pos = Vector2(60, 60); run(s, 1.1); ok(s.fac.extra.store == Tiers.row("rack", 2).store, "shelves count with their tier: %s" % s.fac.extra.store)
	e.pos = Vector2(0, 400); p.pack = {plate = 700}; s.request(1, "deck_load", [c.id]); ok(c.data.chest == {plate = 700}, "a raised chest holds more: %s" % [c.data.chest]); told.clear(); s.request(1, "deck_raise", [[c.id], 1]); ok(c.tier == 2 and told.any(func(m): return m[0] == "toast" and m[1][0] == "Empty it first") and told.any(func(m): return m[0] == "draised" and m[1][0] == [] and m[2] == 1), "not lowered while full: %s" % [told])
	var rows := v.deck.rows(); var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.village.deck.rows() == rows and t.parts.village.deck.piece(c.id).data.chest == {plate = 700}, "saved with tiers and goods: %s" % [t.parts.village.deck.rows()])
	var w := Village.new(); w.s = s; w.take({rows = rows.map(func(r): return r.slice(0, 5))}); ok(w.deck.rows().all(func(r): return r[5] == 1) and w.deck.piece(c.id).data.chest == {plate = 400}, "rows of an older game are first tiers")
	for bad in [0, -1, 99, "3", 2.0, null]: w.take({rows = [[90, "crate", Vector2i(0, 0), 0, {}, bad], [91, "lampstand", Vector2i(4, 0), 0, {}, 2]]}); ok(w.deck.rows().map(func(r): return r[5]) == [1, 1], "nonsense tier %s: %s" % [bad, w.deck.rows()])
	had = s.storage.duplicate(); told.clear()
	for a in [[], [ids], [ids, "2"], ["x", 2], [5, 2], [["x", 3, null, 99999, 0], 2], [ids, 99], [ids, -3], [ids, 2, 1]]: s.request(1, "deck_raise", a)
	ok(s.storage == had and l.all(func(b): return b.tier == 2) and told.all(func(m): return m[0] != "draised" or m[1][0] == []), "junk does nothing: %s" % [told])
	p.deck = Vector3(0, Deck.Y, 80); s.request(1, "deck_raise", [ids, 1]); ok(l.all(func(b): return b.tier == 2), "out of reach"); up_deck_(p)
	var price := Tiers.price("wall", 2, s.covenant); var plate: int = s.storage.get("brass", 0); s.request(1, "deck_remove", [ids[3]]); ok(s.storage.brass - plate == price.brass, "taken down it gives back its tier"); had = s.storage.duplicate(); s.request(1, "deck_build", ["wall", Vector2i(6, 3), 0, 2]); ok(v.deck.of("wall")[0].tier == 2 and had.brass - s.storage.brass == price.brass, "built higher at once")
	s.request(1, "deck_build", ["wall", Vector2i(6, 4), 0, 3]); ok(v.deck.of("wall").size() == 2, "the third is learned"); s.request(1, "deck_build", ["wall", Vector2i(6, 5), 0, "x"]); s.request(1, "deck_line", ["wall", [[Vector2i(1, 8), 0], [Vector2i(2, 8), 0]], 2]); ok(v.deck.of("wall").size() == 4 and v.deck.of("wall").all(func(b): return b.tier >= 2), "and in a line")
func test_deck_bed() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var d: Deck = u[3].deck; up_deck_(p); house(s); s.request(1, "deck_build", ["bed", Vector2i(3, 3), 0]); var bed: Factory.B = d.of("bed")[0]; ok(s.beds.A == -bed.id, "whoever lays it wakes in it"); s.beds.clear(); s.request(1, "deck_bed", [bed.id]); ok(s.beds.A == -bed.id, "or asks for it")
	var heard := []; s.emit = func(m, x, peer): heard.append([m, x, peer])
	s.request(1, "deck_off", [p.pos]); s.harm.kill_player(p); run(s, Data.LAZARUS.soon + 0.5); ok(p.dead == 0.0 and p.on == e.id and p.seat == 255 and p.deck.distance_to(Deck.place(bed)) <= 2.0 and Deck.tile(p.deck) != bed.pos and d.wall(Deck.place(bed), p.deck) == null, "up beside it: %s" % p.deck); var up := heard.filter(func(m): return m[0] == "aboard"); ok(up.size() == 1 and up[0] == ["aboard", [e.id, p.deck], 1], "and is told so: %s" % [up])
	s.leave(1); p = s.join(1, "A"); ok(p.on == e.id and s.parts.village.hello(p).aboard == [e.id, p.deck], "whoever joins wakes there too"); var b := s.join(2, "B"); ok(b.on == 0 and not s.parts.village.hello(b).has("aboard"), "nobody else")
	# raised by a friend one stays where one fell
	s.request(1, "deck_off", [p.pos]); p.pos = s.terrain.at(Vector2(0, 300)); b.pos = p.pos; s.harm.kill_player(p); ok(p.dead > 0.0, "fallen"); s.parts.lazarus.raise(p, b, 2); ok(p.on == 0 and p.p2().distance_to(Vector2(0, 300)) < 5.0, "raised by a friend where they lay"); s.harm.kill_player(p); s.request(1, "wake", []); run(s, Data.LAZARUS.soon + 0.5); ok(p.on == e.id, "but alone they wake in their bed again")
	s.request(1, "deck_remove", [bed.id]); ok(s.beds.is_empty(), "no bed any more"); s.request(1, "deck_build", ["bed", Vector2i(3, 3), 0]); ok(s.beds.has("A"), "a new one"); e.hp = 1.0; s.jaws.bite(s.spawn("worm", e.pos, "old")); ok(s.beds.is_empty(), "lost with the Behemoth"); s.ents.clear(); p.dead = 0.0; p.hp = 100.0; s.harm.kill_player(p); s.request(1, "wake", []); run(s, Data.LAZARUS.soon + 0.5); ok(p.dead == 0.0 and p.on == 0 and p.p2().distance_to(s.home()) < 30.0, "then they wake at home")

func test_deck_goods() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; up_deck_(p); house(s); s.fac.remove(s.fac.home()); s.construction.recount(); s.fac.add("silo", Vector2i(-6, -6), 0); s.construction.recount(); run(s, 1.1); var bare := s._cap; var plain := s.fac.cap()
	for i in 2: s.request(1, "deck_build", ["rack", Vector2i(2 + i, 2), 0])
	ok(s.fac.extra.store == 600.0 and s.fac.cap() == plain + 600.0 and absf(s._cap - bare - 600.0 * maxf(1.0, s.cost_mul()) * s.mod("stores")) < 0.01, "two shelves: %.0f to %.0f" % [bare, s._cap]); e.pos = Vector2(0, 400); run(s, 1.1); ok(s._cap == bare and v.state().is_empty(), "none of it out in the garden"); e.pos = Vector2(60, 60); e.lift = 0.5; run(s, 1.1); ok(s._cap == bare, "nor in the air"); e.lift = 0.0; run(s, 1.1); ok(s._cap > bare and v.state() == {store = 600.0, mast = false}, "and back again")
	s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); var c: Factory.B = v.deck.of("crate")[0]; e.pos = Vector2(0, 400); p.pack = {plate = 100}; s.request(1, "deck_load", [c.id]); ok(c.data.chest == {plate = 100} and p.load() == 0, "a pack goes into it"); run(s, 5.0); ok(c.data.chest == {plate = 100}, "and stays there out in the garden"); s.storage.plate = 100; e.pos = Vector2(60, 60); run(s, 2.05); ok(c.data.chest.get("plate", 0) in [60, 80] and s.storage.plate == 200 - c.data.chest.plate, "at home 20 a second go to the stores: %s" % c.data.chest); run(s, 4.0); ok(c.data.chest.is_empty() and s.storage.plate == 200, "all of them")
	c.data.chest = {gear = 395}; p.pack = {plate = 9}; e.pos = Vector2(0, 400); s.request(1, "deck_load", [c.id]); ok(c.data.chest == {gear = 395, plate = 5} and p.pack == {plate = 4}, "no more than 400: %s %s" % [c.data.chest, p.pack]); s.storage.gear = int(bare); e.pos = Vector2(60, 60); s.storage.gear = int(s._cap) + 5000; run(s, 3.0); ok(c.data.chest.gear == 395 and not c.data.chest.has("plate"), "what the stores have no room for stays"); s.request(1, "deck_remove", [c.id]); ok(s.storage.gear == int(s._cap) + 5000 + 395 or s.storage.gear >= 5395, "taken down it gives back what it holds")
	# all hear what is in a chest when that changes, and only then
	var told := []; s.emit = func(m, x, peer): if m == "dchest": told.append([x, peer])
	s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); c = v.deck.of("crate")[0]; p.pack = {plate = 30}; e.pos = Vector2(0, 400); s.storage.plate = 0; s.request(1, "deck_load", [c.id]); ok(told == [[[c.id, {plate = 30}], 0]], "loaded: %s" % [told]); s.request(1, "deck_load", [c.id]); run(s, 3.0); ok(told.size() == 1, "nothing new, nothing said")
	e.pos = Vector2(60, 60); run(s, 4.0); ok(told.slice(1) == [[[c.id, {plate = 10}], 0], [[c.id, {}], 0]], "unloaded: %s" % [told]); ok(not v.hello(p).has("chests"), "whoever joins reads it in the rows")
	ok(not s.fac.trading(), "no trade without a mast"); s.request(1, "deck_build", ["mast", Vector2i(0, 0), 0]); ok(s.fac.trading() and v.state().mast, "a mast on the deck will do"); var had := s.credits; s.request(1, "sell", ["plate", 5]); ok(s.credits > had, "the market buys"); s.request(1, "deck_remove", [v.deck.of("mast")[0].id]); ok(not s.fac.trading(), "gone with it")
func test_deck_watch() -> void:
	var u := upon(Vector2(0, 400)); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var v: Village = u[3]; up_deck_(u[2]); e.yaw = 0.0; s.request(1, "deck_build", ["turret", Vector2i(6, 5), 0]); s.tick(); ok(s.fac.sat == 0.0 or s.fac.of("turret").is_empty(), "no power anywhere"); var heard := []; s.emit = func(m, x, _p): if m == "dshot": heard.append(x)
	var eye: Vector3 = seen_(s, e, Deck.place(v.deck.of("turret")[0])); var enemy := func(distance: float) -> Sim.Ent:
		var o := s.spawn("enemy", Vector2(eye.x + distance, eye.z), "raider"); o.maxhp = 40.0; o.hp = 40.0; o.cd = 1e9; o.state = "stagger"; o.t = 1e9; return o
	var near: Sim.Ent = enemy.call(20.0); var far: Sim.Ent = enemy.call(40.0); for i in 8: s.parts.village.second()
	ok(not s.ents.has(near.id) and s.ents.has(far.id) and far.hp == 40.0, "an eye strikes 20 m away, not 40"); ok(heard.size() >= 1 and heard[0][0] == v.deck.of("turret")[0].id, "everybody sees it: %s" % [heard])
	s.ents.erase(far.id); for i in 3: s.request(1, "deck_build", ["repair", Vector2i(1 + i, 1), 0])
	e.hp = 1000.0; for i in 10: v.second()
	ok(e.hp == 1100.0, "three balms mend it as one does: %.0f" % e.hp); var h := s.spawn("harvester", e.pos + Vector2(10, -4)); h.maxhp = 600.0; h.hp = 100.0; v.second(); ok(h.hp == 130.0, "others by each: %.0f" % h.hp); e.hp = 5199.0; v.second(); ok(e.hp == 5200.0, "no more than whole")
	var w := s.fac.add("wall", Vector2i(2, 196), 0); w.hp = 100.0; v.second(); ok(w.hp > 100.0, "and what stands near it: %.0f" % w.hp)
## On a slope the host has everybody on it where they are seen: it leans, settles and drives there as on every screen.
func test_deck_lean() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; e.yaw = PI * 0.5; e.pos = Vector2(10, 20); ok((v.hull(e) * Vector3(0, 0, -5)).distance_to(v.hull(e).origin + Vector3(-5, 0, 0)) < 0.2, "ahead is ahead")
	var r := RandomNumberGenerator.new(); r.seed = 5; var count := 0; var off := 0.0; var flat := 0.0; var eye := 0.0; s.request(1, "deck_build", ["turret", Vector2i(3, 5), 0])
	for i in 400:
		var at := Vector2.from_angle(r.randf() * TAU) * r.randf_range(140, 900); var yaw := r.randf() * TAU; var tail := at + Vector2(sin(yaw), cos(yaw)) * 38.0; var hill := absf(s.terrain.height(tail.x, tail.y) - s.terrain.height(at.x, at.y)); if hill < 6.0 or hill > 12.0 or count >= 20: continue
		count += 1; e.pos = at; e.yaw = yaw; e.to = at
		for q: Vector3 in [Vector3(-6, Deck.Y, 8), Vector3(2.6, 12, 28.6), Deck.LADDER, Vector3(2.6, -6, 38.6)]:
			p.deck = q; s.seats.tick(); var to := seen_(s, e, q); off = maxf(off, p.pos.distance_to(to)); flat = maxf(flat, to.distance_to(s.terrain.at(at) + q.rotated(Vector3.UP, yaw)))
		eye = maxf(eye, v._ground(e, Vector3(0, Deck.Y, 4)).distance_to(seen_(s, e, Vector3(0, Deck.Y, 4))))
	ok(count == 20 and flat > 5.0, "%d slopes, up to %.1f m from where it would be on flat ground" % [count, flat]); ok(off < 0.01 and eye < 0.01, "they are where they are seen: %.3f, %.3f m" % [off, eye])
	# in the air it hangs level: beneath who flies it, or as high as it is brought home
	var c := s.air.crane(); if c == null: c = s.spawn("airlifter", e.pos)
	p.deck = Vector3(0, Deck.Y, 0); c.hopper = e.id; e.lift = 0.5; c.y = s.terrain.height(e.pos.x, e.pos.y) + 40.0; s.seats.tick(); ok(p.pos.distance_to(Vector3(e.pos.x, c.y + Deck.Y, e.pos.y)) < 0.01, "under the cherub: %s" % p.pos); c.hopper = 0.0; s.seats.tick(); ok(absf(p.pos.y - s.terrain.bed(e.pos, 58.0) - 58.0 - Deck.Y) < 0.01, "and on its way home")
## The same after three hundred drives over the fields, however each machine came to see it: the host in its coarse steps, also after it hung for
## seconds or was loaded a moment ago, somebody at 60 pictures a second on their own late clock, and who joined just now.
func test_deck_driven() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var v: Village = u[3]; var r := RandomNumberGenerator.new(); r.seed = 7; var most := {}; var count := 0; var lean := 0.0; var foot := Vector3(2.6, -6, 38.6)
	while count < 300:
		var at := Vector2.from_angle(r.randf() * TAU) * r.randf_range(200, 800); var yaw := r.randf() * TAU; var h: float = s.terrain.height(at.x, at.y); if s.terrain.is_rock(at.x, at.y) or [38.5, 19.0, -19.0, -38.5].any(func(k): return absf(s.terrain.height(at.x - sin(yaw) * k, at.y - cos(yaw) * k) - h) > 12.7): continue
		count += 1; var d := NativeRide.new(); d.setup(s.terrain.nat); d.take(at, yaw, 0.0); var steer := r.randf_range(-0.6, 0.6); var way := []; for i in 150: var val := d.crawl(1.0 if i < 100 else 0.0, steer, 3.6, true, 37.0, 0.1); way.append([Vector2(val[0], val[1]), val[2]])
		var c := NativeRide.new(); c.setup(s.terrain.nat); var late := NativeRide.new(); late.setup(s.terrain.nat); var x := Transform3D(); var y := Transform3D(); v._ride = null; var hung := count % 3 == 0
		for i in 150:
			e.pos = way[i][0]; e.yaw = way[i][1]; if count % 3 == 1 and i == 140: v._ride = null   # loaded
			if not (hung and i > 60 and i < 85): v.hull(e, 0.1)
			for k in 6: var j := maxi(i - 2, 0); var f := k / 6.0; var to: Vector2 = way[j][0].lerp(way[j + 1][0], f); x = c.sit(1, to, lerp_angle(way[j][1], way[j + 1][1], f), Deck.FEET, 1.0 / 60.0); if i > 139: y = late.sit(1, to, lerp_angle(way[j][1], way[j + 1][1], f), Deck.FEET, 1.0 / 60.0)
		var here := v.hull(e) * foot; var kind: String = ["hung", "loaded", "host"][count % 3]; most[kind] = maxf(most.get(kind, 0.0), here.distance_to(x * foot)); most.late = maxf(most.get("late", 0.0), y.origin.distance_to(x.origin) + (y * foot).distance_to(x * foot)); lean = maxf(lean, x.basis.y.angle_to(Vector3.UP))
	ok(lean > 0.2 and most.values().all(func(k): return k < 0.35), "at the foot of its ladder two machines have it so many metres apart: %s" % most)
## Whoever walks up there: their place travels in the frame of the hull, so do body and eyes, and it comes out again as it went in.
func test_deck_wire() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; s.ents.erase(e.id); e.id = 70000; s.ents[70000] = e; p.on = 70000; var q := Vector3(-6.25, 17.75, 13.1); p.deck = q; p.yaw = 1.0 + e.yaw; p.look = -2.0 + e.yaw; p.pos = s.seats.seat_pos(p)
	var v: Array = Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))[0]; ok(v[1].distance_to(q) < 0.001 and v[13] == 70000 and v[14] == 255, "place, hull and that they walk: %s" % [v]); ok(absf(v[2] - 1.0) < 0.01 and absf(v[12] + 2.0) < 0.01, "body and eyes from the hull: %.3f, %.3f" % [v[2], v[12]])
	e.yaw += 2.0; e.pos += Vector2(30, 0); s.tick(); ok(p.pos.distance_to(seen_(s, e, q)) < 0.01 and p.deck == q, "it takes them along"); p.seat = 3; v = Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))[0]; ok(v[1].distance_to(p.pos) < 0.001, "on a seat as ever")
## From where they stand they reach what is near, not the other end of the garden.
func test_deck_reach() -> void:
	var u := upon(); var s: Sim = u[0]; var p: Sim.P = u[2]; var d: Deck = u[3].deck; s.request(1, "deck_build", ["wall", Vector2i(1, 1), 0]); ok(d.pieces() == 0, "not from the foot of the stair"); up_deck_(p); house(s)
	for q in [["wall", Vector2i(0, 0)], ["crate", Vector2i(5, 5)], ["bed", Vector2i(3, 3)]]: s.request(1, "deck_build", [q[0], q[1], 0])
	ok(d.pieces() == 15, "from the middle all of it: %d" % d.pieces()); var bed: int = d.of("bed")[0].id; var chest: int = d.of("crate")[0].id; s.beds.clear(); p.pack = {plate = 5}; p.deck = Vector3(2.6, 0.3, 38.0)
	s.request(1, "deck_bed", [bed]); s.request(1, "deck_load", [chest]); s.request(1, "deck_remove", [chest]); s.request(1, "deck_line", ["wall", [[Vector2i(6, 0), 0]]]); ok(s.beds.is_empty() and p.pack == {plate = 5} and d.pieces() == 15, "nothing from down there")
	p.deck = Deck.place(d.piece(chest)) + Vector3(0, 0, 2); s.request(1, "deck_load", [chest]); ok(p.pack.is_empty(), "beside it one may")
## Whoever falls up there lies there, goes with it, is called back there and may be carried off.
func test_deck_body() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); var got := []; s.emit = func(m, d, p = 0): got.append([m, d, p])
	up_deck_(a); s.request(1, "deck_build", ["crate", Vector2i(5, 5), 0]); var part: Part = s.parts.lazarus
	b.deck = Deck.place(s.parts.village.deck.of("crate")[0]) + Vector3(0.3, 0, 0); s.seats.hold(b, e.id, 255); a.deck = b.deck + Vector3(-2, 0, 0); s.harm.kill_player(b); ok(b.dead > 8.0 and b.on == e.id and b.seat == 255 and Deck.on_top(b.deck) and b.deck.y == Deck.Y and Deck.tile(b.deck) != Vector2i(5, 5), "they lie up there, not in the chest: %s" % b.deck)
	ok(said_(got, "laid") == [[2, b.deck, e.id]], "all hear where: %s" % [said_(got, "laid")]); var q := b.deck; e.pos += Vector2(40, 0); e.yaw += 1.0; run(s, 1.0); ok(b.deck == q and b.pos.distance_to(seen_(s, e, q)) < 0.15 and said_(got, "laid").size() == 1, "and go with it, still: %.3f m" % b.pos.distance_to(seen_(s, e, q)))
	got.clear(); part.raise(b, a, 2); ok(b.dead == 0.0 and b.on == e.id and b.deck == q, "called back there"); ok(got.map(func(m): return m[0]).find("spawn") < got.map(func(m): return m[0]).find("aboard") and said_(got, "aboard") == [[e.id, q]], "and stand there: %s" % [said_(got, "aboard")])
	s.harm.kill_player(b); a.deck = b.deck + Vector3(1, 0, 0); s.request(1, "bear", [2]); ok(b.on == -1 and a.on == e.id, "over a shoulder: %d" % b.on); a.deck = Vector3(-3, Deck.Y, 0); s.request(1, "set_down", [Vector3(-3, Deck.Y, -1)]); ok(b.on == e.id and b.seat == 255 and b.deck.distance_to(Vector3(-3, Deck.Y, -1)) < 0.01, "set down elsewhere up there: %s" % b.deck)
	s.request(1, "bear", [2]); s.request(1, "deck_off", [a.pos]); ok(b.on == -1 and a.on == 0, "carried off"); s.request(1, "set_down", [a.pos]); ok(b.on == 0 and b.dead > 0.0 and b.pos.y < s.terrain.height(b.pos.x, b.pos.z) + 0.5, "and laid on the ground"); s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38)])
	# it breaks under one who lies there
	up_deck_(b); s.seats.hold(b, e.id, 255); s.ents.erase(e.id); s.tick(); ok(b.on == 0 and b.dead > 0.0 and absf(b.pos.y - s.terrain.height(b.pos.x, b.pos.z)) < 0.1, "nothing is left of it: they lie on the ground")
## With a friend on the shoulder up the stair and about, and off into the air from there.
func test_deck_carry() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); var got := []; s.emit = func(m, d, p = 0): got.append([m, d, p])
	s.request(1, "deck_off", [a.pos]); b.pos = a.pos; s.request(1, "lift", [2]); s.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); ok(b.on == -1 and a.on == e.id, "both are up")
	up_deck_(a); s.tick(); ok(b.pos.distance_to(a.pos) < 2.0, "the friend is where the shoulder is"); s.request(1, "set_down", [a.deck + Vector3(0, 0, -30)]); ok(b.on == e.id and b.deck.distance_to(a.deck) < 4.01 and said_(got, "aboard") == [[e.id, b.deck]], "set down on the deck, near: %s" % b.deck)
	s.parts.carry.rest.clear(); b.deck = a.deck + Vector3(1, 0, 0); var fair := s.may_prank(a, b); s.request(1, "lift", [2]); ok(fair and b.on == -1, "lifted up there"); got.clear(); for i in Data.CARRY.kicks: s.request(2, "kick", [])
	ok(b.on == e.id and b.seat == 255 and b.deck.distance_to(a.deck) < 1.5, "free: beside who carried them: %d %s" % [b.on, b.deck])
	s.parts.carry.rest.clear(); s.parts.carry.chain.clear(); b.deck = a.deck + Vector3(1, 0, 0); s.request(1, "lift", [2]); var from := a.deck + Vector3.UP * 1.5; s.request(1, "throw", [from, Vector3(5, 5, 0), 2]); ok(b.on == 0 and b.pos.distance_to(u[3].hull(e) * from) < 0.01 and said_(got, "thrown").size() == 1, "thrown over the rail"); s.parts.carry.rest.clear(); b.pos = a.pos; s.request(2, "deck_on", [e.id, a.deck]); ok(b.on == e.id, "and landed up there again")
	b.deck = a.deck + Vector3(8, 0, 0); s.request(1, "lift", [2]); ok(b.on == e.id, "out of reach")
	# under a cherub in full flight, where their own machine has the hull metres from where the host has it: thrown from the shoulder all the same, and nobody reaches further
	var c := s.air.crane(); if c == null: c = s.spawn("airlifter", e.pos)
	c.hopper = e.id; e.lift = 0.5; c.y = s.terrain.height(e.pos.x, e.pos.y) + 60.0; for far in [1.5, 30.0]: s.parts.carry.rest.clear(); s.parts.carry.chain.clear(); b.deck = a.deck + Vector3(1, 0, 0); s.seats.hold(b, e.id, 255); s.request(1, "lift", [2]); s.request(1, "throw", [a.deck + Vector3(0, far, 0), Vector3(5, 5, 0), 2]); ok(b.on == 0 and b.pos.distance_to(u[3].hull(e) * (a.deck + Vector3(0, minf(far, 4.0), 0))) < 0.01, "in flight, from %.1f m up: %s" % [far, b.pos - a.pos])
## Whoever goes up onto the deck leaves their beast below. It does nothing for them until they are down again, and then it is beside them however far the hull went.
func test_deck_beast() -> void:
	for kind in ["raven", "hare", "lion", "dove", "lamb", "fox", "ass"]:
		var setup := upon(); var world: Sim = setup[0]; var e: Sim.Ent = setup[1]; var pilgrim: Sim.P = setup[2]; var got := []; var item: Beasts = world.parts.beasts; item._open(); world.request(1, "deck_off", [pilgrim.pos]); var from := pilgrim.pos; world.level = 4; var id := own_(world, 1, kind, "Kevin"); world.emit = func(m, d, to = 0): got.append([m, d, to])
		pilgrim.pos = from; world.request(1, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); ok(pilgrim.on == e.id, "up, with a %s below" % kind); up_deck_(pilgrim); run(world, 1.0); var at := beast_at(item.herd, id); pilgrim.hp = 50.0; item._found.A = 1.0
		var worm := world.spawn("worm", pilgrim.p2()); worm.state = "approach"; worm.target = pilgrim.p2(); worm.pos = pilgrim.p2() + Vector2(20, 0); world.raid_t = 50.0; got.clear(); for i in 20: item.tick(0.1); item.second()
		world.request(1, "scout", []); world.ents.erase(worm.id); world.raid_t = 1e9
		ok(said_(got, "toast").is_empty() and said_(got, "scouted").is_empty() and item.lions().is_empty() and pilgrim.hp == 50.0 and item._found.A == 1.0, "%s: nothing from it up there: %s" % [kind, got]); ok(world.pack_max(pilgrim) == Data.PACK + (Data.HELPS.ass if kind == "ass" else 0), "what is in the bags stays there")
		ok(item.mine.get(1) == id and beast_at(item.herd, id).distance_to(at) < 0.01, "it waits where it was"); e.pos = Vector2(-60, -60); run(world, 1.0); ok(beast_at(item.herd, id).distance_to(at) < 0.01, "also when they are driven away"); world.request(1, "deck_off", [pilgrim.pos]); ok(pilgrim.on == 0, "down"); run(world, 1.0); ok(beast_at(item.herd, id).distance_to(pilgrim.p2()) < 10.0, "beside them again: %.1f m" % beast_at(item.herd, id).distance_to(pilgrim.p2()))
	# a wild one stands right below them
	var u := upon(); var s: Sim = u[0]; var p: Sim.P = u[2]; var b: Beasts = s.parts.beasts; var wild: int = b.bring("fox", p.p2(), 1); up_deck_(p); s.request(1, "name_ask", [wild]); ok(b.asks.is_empty(), "nobody up there names one"); b.given.fox = ["Kevin", "A", 1]; p.pack = {raw_spice = 5}; s.request(1, "tame", [wild]); ok(b.mine.is_empty() and p.pack.raw_spice == 5, "nor makes it theirs"); s.request(1, "deck_off", [p.pos]); p.pos = s.terrain.at(beast_at(b.herd, wild)); s.request(1, "tame", [wild]); ok(b.mine.get(1) == wild, "down here they do")
## The lampstand is all that the darkness finds on the deck. It is lit by hand up there, on whatever power there is, and is none of the seven.
func test_deck_lampstand() -> void:
	var u := upon(Vector2(0, 40)); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var v: Village = u[3]; var q: Plagues = s.parts.plagues; var got := []; s.level = 4; for t in Data.TECHS: s.techs[t] = true
	for k in Data.ITEMS: s.storage[k] = 2000
	up_deck_(p); s.request(1, "deck_build", ["lampstand", Vector2i(3, 5), 0]); s.request(1, "deck_build", ["lampstand", Vector2i(3, 0), 0]); var l := v.lamps(); ok(l.size() == 2, "two up there"); var one: int = -l[0].id; var two: int = -l[1].id
	s.request(1, "lamp_light", [one]); ok(q.now == {}, "nothing to light"); s.emit = func(m, d, to = 0): got.append([m, d, to])
	q.begin("darkness"); ok(said_(got, "plague")[0][3] == [one, two] and q.state().out == [one, two], "both go out: %s" % [q.state()]); ok(q._lamps() == 0, "none that counts")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.plagues.state().out == [one, two], "a save knows it")
	s.trust = false; p.deck = Vector3(0, Deck.Y, 10); s.request(1, "lamp_light", [two]); ok(q._out(two), "too far away"); s.request(1, "deck_off", [p.pos]); p.pos = v.world(p, Vector3.ZERO); s.request(1, "lamp_light", [one]); ok(q._out(one), "nor from the ground"); s.seats.hold(p, e.id, 255); p.deck = Deck.place(v.lamp(-one)) + Vector3(0, 0, 2)
	s.request(1, "lamp_light", [one]); ok(q.state().out == [two] and q.state().n == 0 and q.now.deeds.is_empty(), "one burns, and is no deed: %s" % q.state()); s.request(1, "lamp_light", [-9999]); s.request(1, "lamp_light", [0]); ok(q.state().out == [two], "nothing there")
	s.fac.add("lampstand", Vector2i(4, 4), 0); s.request(1, "deck_build", ["lampstand", Vector2i(4, 6), 0]); ok(v.lamps().size() == 3 and q.now.deeds.is_empty() and q.state().out == [two], "one set up in the dark burns, and is no deed either: %s" % q.now.deeds)
	s.request(1, "deck_remove", [-two]); p.deck = Deck.place(v.lamp(-two)) + Vector3(0, 0, 2) if v.lamp(-two) else p.deck; s.request(1, "deck_remove", [-two]); ok(v.lamp(-two) == null and q.state().out.is_empty(), "nobody is told of one that is gone"); q.finish(false); ok(q.state() == {}, "light")
	# the other three find nothing up there
	works(s); for k in ["frogs", "locusts", "blood"]: q.begin(k); q.second(); ok(v.deck.fac.hindered.is_empty(), "%s: nothing slows down up there" % k); q.finish(false)
	q.begin("locusts"); q.now.cloud.at = p.p2(); q.now.cloud.to = p.p2(); q.now.blows = 0; q.blow(p); ok(q.now.blows == 0, "no blade reaches them from there"); q.finish(false)
## With frogs in hand somebody walks up. They let them go only from the ground, and one on a head stays there.
func test_deck_frogs() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; var b := s.join(2, "B"); var q: Plagues = s.parts.plagues; p.fair = true; b.fair = true; s.request(1, "deck_off", [p.pos]); var foot := p.pos; works(s); q.begin("frogs"); var all := q.frogs.size(); s.trust = true
	var take := func(who: Sim.P) -> void: var o: Dictionary = q.frogs.filter(func(x): return x.at != 0)[0]; who.pos = s.terrain.at(Vector2(o.x, o.z) + Vector2(0, 1)); s.request(who.peer, "frog_take", [o.i])
	take.call(p); take.call(p); b.pos = p.pos; s.request(1, "frog_head", [2]); take.call(p); ok(q._in_hand(p).size() == 2 and q.heads.has(2), "two in hand, one on a friend's head"); var left := q.frogs.size(); ok(left == all - 1, "one fewer")
	for x: Sim.P in [p, b]: x.pos = foot; s.request(x.peer, "deck_on", [e.id, Vector3(2.6, 0.3, 38.0)]); up_deck_(x)
	run(s, 1.0); ok(p.on == e.id and b.on == e.id and q._in_hand(p).size() == 2 and q.heads.has(2), "all of them are up there"); var got := []; s.emit = func(m, d, to = 0): got.append([m, d, to])
	s.request(1, "frog_free", [p.pos.x, p.pos.z]); ok(q._in_hand(p).size() == 2 and got.any(func(g): return g[0] == "frogs" and g[2] == 1), "not let go up there, and their machine is told")
	e.pos = Vector2(Data.PLATEAU_R + 80.0, 0); run(s, 0.2); s.request(1, "frog_free", [p.pos.x, p.pos.z]); ok(q.frogs.size() == left, "nor beyond the edge"); s.request(1, "frog_head", [2]); ok(q._in_hand(p).size() == 2, "nobody is crowned up there"); s.request(1, "deck_off", [p.pos]); s.request(1, "frog_free", [p.pos.x, p.pos.z]); ok(q._in_hand(p).is_empty() and q.frogs.size() == left - 2, "down there they are gone for good")
	s.request(2, "deck_off", [b.pos]); take.call(b); s.seats.hold(b, e.id, 255); up_deck_(b); run(s, 0.1); ok(q._in_hand(b).size() == 1, "one more goes up"); s.harm.kill_player(b); run(s, 0.1); ok(b.dead > 0.0 and q._in_hand(b).is_empty(), "whoever falls up there has none in hand")
## The hull turns while their machine is silent: it takes them round, and nobody sees them turned the other way.
func test_deck_stall() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; up_deck_(a); a.yaw = e.yaw + 0.3; a.look = e.yaw - 0.2; var row := func() -> Array: return s.views.player_snapshot()[0]
	for i in 12:
		e.yaw = wrapf(e.yaw + 0.4, -PI, PI); ok(absf(angle_difference(row.call()[2], 0.3)) < 0.011 and absf(angle_difference(row.call()[12], -0.2)) < 0.011, "between two ticks: %s %s" % [row.call()[2], row.call()[12]])
		s.tick(); ok(absf(angle_difference(row.call()[2], 0.3)) < 0.011 and absf(angle_difference(row.call()[12], -0.2)) < 0.011 and absf(angle_difference(a.yaw, e.yaw + 0.3)) < 0.001, "and after one: %s %s" % [row.call()[2], row.call()[12]])
	var q := a.deck; s.request(1, "deck_off", [a.pos]); a.yaw = 1.25; e.yaw += 1.0; s.tick(); ok(a.on == 0 and a.yaw == 1.25 and q == a.deck, "on the ground it turns nobody")
## The end of the ladder is as far below the hull as the ground there, which the host does not count against anybody. Off it one falls.
func test_deck_ladder_host() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); var q := Vector3(2.6, -18.0, 38.6); s.trust = true
	s.request(1, "deck_off", [a.pos]); a.pos = seen_(s, e, q) + Vector3(0, -9, 0); s.request(1, "deck_on", [e.id, q]); ok(a.on == e.id and a.deck == q, "at the lower end of it: %d" % a.on); ok(Deck.hangs(q) and Deck.hangs(Vector3(9, -7, 30)) and not Deck.hangs(Vector3(2.6, 0.3, 38.2)) and not Deck.hangs(Vector3(2.6, 9.0, 30)) and not Deck.hangs(Vector3(0, Deck.Y, 0)), "what is on it and what is not")
	b.pos = a.pos; s.seats.hold(b, -1, 0); ok(b.on == -1 and not s.parts.village.set_down(b, a), "nobody is set down in the air"); s.seats.let_go(b, a.pos); ok(b.on == 0, "but let go of")
	s.harm.kill_player(a); ok(a.on == 0 and a.dead > 0.0 and absf(a.pos.y - s.terrain.height(a.pos.x, a.pos.z)) < 0.3, "who falls there lies on the ground: %s" % a.pos); s.parts.lazarus.raise(a, b, 2)
	a.pos = seen_(s, e, Vector3(2.6, 0.3, 90)); s.request(1, "deck_on", [e.id, q]); ok(a.on == 0, "not from far away")
## A bed or the home below the hull is no place to be called forth for whoever lies on its deck.
func test_deck_called() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var a: Sim.P = u[2]; var b := s.join(2, "B"); up_deck_(a); b.deck = a.deck + Vector3(1, 0, 0); s.seats.hold(b, e.id, 255); s.harm.kill_player(b); s.tick(); ok(b.on == e.id and b.dead > 0.0, "they lie up there")
	var t := Factory.tile(a.pos); var bed := s.fac.add("bed", t, 0); ok(bed != null and s.parts.lazarus.place(a.p2()), "a bed right below"); s.request(1, "call", [2]); ok(b.dead == 0.0 and b.hp == Data.LAZARUS.hp_here and not s.parts.lazarus.linen.has(2), "raised where they lie, not as if in bed: %s" % b.hp)
	var own: Factory.B = s.parts.village.deck.put("bed", Vector2i(3, 5), 0); s.harm.kill_player(b); s.request(1, "call", [2]); ok(own != null and b.dead == 0.0 and b.hp == Data.LAZARUS.hp and b.on == e.id, "a bed up there does: %s" % b.hp)
## Who is on the deck, on its ladder, over the shoulder of somebody up there or in a seat when a game begins plays, and afterwards stands
## where they stood: up there wherever the hull is by now, on the ground if it is gone. Whoever sat stands beside it, as from any seat.
func test_deck_games() -> void:
	for what in ["race", "derby", "hide"]: for gone in [false, true]:
		var heard := []; var s := seventh(6, heard); var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.yaw = 0.7; e.state = "idle"; var h := s.spawn("harvester", Vector2(30, -40)); h.maxhp = 600.0; h.hp = 600.0
		var at := {1: Vector3(3, Deck.Y, 5), 2: Vector3(2.6, -4.0, 38.6), 3: Vector3(-3, Deck.Y, 9)}; var l := s.players; for k in at: l[k].deck = at[k]; s.seats.hold(l[k], e.id, 255)
		s.seats.hold(l[4], -3, 0); l[5].pos = s.terrain.at(h.pos); s.request(5, "enter", [h.id]); l[6].pos = l[5].pos; s.request(6, "along", [h.id, 1]); s.seats.tick(); ok(l[4].on == -3 and l[6].on == h.id and l[6].seat == 1, "all in place")
		var g := play(s, what); ok(l.values().all(func(p): return p.on == 0 and p.pos.y < s.terrain.height(p.pos.x, p.pos.z) + 6.0) and g.who.size() == 6, "%s: all six play, on the ground: %s" % [what, l.values().map(func(p): return [p.on, p.pos.y - s.terrain.height(p.pos.x, p.pos.z)])])
		if what != "hide": ok(l.values().all(func(p): return p.vehicle + p.worm == g.who[p.peer].ent), "%s: on what they were lent" % what)
		e.pos += Vector2(70, -30); e.yaw = -1.0; if gone: s.ents.erase(e.id); s.happen("giant_lost", "", ["behemoth"])
		var shelf: Factory.B = null if gone else s.parts.village.deck.put("rack", Deck.tile(at[3]), 0); heard.clear(); g._over([]); s.tick()
		if gone: ok([1, 2, 3, 4].all(func(k): return l[k].on == 0 and absf(l[k].pos.y - s.terrain.height(l[k].pos.x, l[k].pos.z)) < 0.1 and l[k].p2().distance_to(Vector2(60, 60)) < 24.0), "%s: gone, so on the ground where it stood" % what)
		else:
			ok([1, 2].all(func(k): return l[k].on == e.id and l[k].seat == 255 and l[k].deck == at[k] and l[k].p2().distance_to(e.pos) < 40.0), "%s: up there and on the ladder, where it is now" % what)
			ok(l[3].on == e.id and shelf != null and s.parts.village.deck.surface(l[3].deck).size() < 3 and l[3].deck.distance_to(at[3]) < 3.5, "%s: beside the shelves somebody put there: %s" % [what, l[3].deck]); ok(l[4].on == e.id and l[4].deck.distance_to(at[3]) < 3.5, "%s: and whom they carried: %d, %s" % [what, l[4].on, l[4].deck])
			var put := heard.filter(func(q): return q[0] in ["held", "aboard"] and q[2] == 1); ok(put.map(func(q): return q[0]) == ["held", "held", "aboard"] and put[0][1].size() == 5 and put[1][1][0] == e.id and put[2][1] == [e.id, at[1]], "%s: told out of the game first, then up: %s" % [what, put])
		ok(l[5].on == 0 and l[6].on == 0 and l[6].p2().distance_to(h.pos) < 14.0, "%s: whoever sat stands beside it" % what)
## In a rest the shell stands like all works, with whoever is on it. Its eyes keep watch.
func test_deck_rest() -> void:
	var u := upon(); var s: Sim = u[0]; var e: Sim.Ent = u[1]; var p: Sim.P = u[2]; s.techs["autopilot"] = true; e.auto = true; e.pos = Data.erg_center(0); e.state = "go"; e.target = e.pos + Vector2(0, 250); up_deck_(p); var from := e.pos; run(s, 5.0); ok(e.pos.distance_to(from) > 2.0, "it drives by itself: %.1f m" % e.pos.distance_to(from)); s.parts.sabbath.begin(); run(s, 2.0); from = e.pos; run(s, 20.0)
	ok(s.resting() and e.pos == from and p.on == e.id and p.seat == 255, "it stands, and they stay: %.2f m" % e.pos.distance_to(from))
	var v: Village = u[3]; var b := v.deck.put("turret", Vector2i(3, 3), 0); var enemy := s.spawn("enemy", e.pos + Vector2(12, 0), "raider"); enemy.maxhp = 500.0; enemy.hp = 500.0; enemy.state = "walk"; run(s, 2.1); ok(b != null and (not s.ents.has(enemy.id) or enemy.hp < 500.0), "its eye still strikes")
	s.parts.sabbath._end(true); run(s, 20.0); ok(e.pos.distance_to(from) > 5.0 and p.on == e.id, "and then it goes on: %.1f m" % e.pos.distance_to(from))
## A track runs below the shell: both go their way, and nobody on either is moved.
func test_deck_chariot() -> void:
	var q := line(["A", "B", "C"]); var s: Sim = q[0]; var c = q[2]; var id: int = q[3]; if not id: ok(false, "a chariot"); return
	var e := s.spawn("harvester", Vector2(56, 81), "behemoth"); e.maxhp = 5200.0; e.hp = 5200.0; e.yaw = PI / 2; e.state = "idle"; s.players[2].deck = Vector3(2.6, 0.5, 38.3); s.seats.hold(s.players[2], e.id, 255); s.players[3].pos = s.terrain.at(s.ents[id].pos); s.request(3, "chariot_ride", [id, 1]); ok(s.players[3].on == id, "on the bench")
	var had: int = s.fac.all.size(); var far := 0.0; var beneath := false; var stop: Array = c.stops.keys(); c.of(id).orders = [[stop[1], 0, 1], [stop[0], 0, 1]]; c._sync(); var from: Vector2 = s.ents[id].pos
	for i in 400: s.tick(); far = maxf(far, s.ents[id].pos.distance_to(from)); beneath = beneath or s.ents[id].pos.distance_to(e.pos) < 10.0; if beneath: c._run_over(s.players[2], c.of(id), s.ents[id])
	ok(far > 40.0 and beneath and s.players[3].on == id and s.players[3].seat == 1, "the chariot passes below it: %.0f m" % far); ok(s.players[2].on == e.id and not c._thrown.has(2), "nobody on its ladder is thrown"); ok(e.hp == 5200.0 and s.fac.all.size() == had, "and nothing is harmed")
	s.request(3, "along", [e.id, 0]); ok(s.players[3].on == id, "from one seat nobody gets into another"); s.request(1, "along", [id, 0]); ok(s.players[1].on == 0, "nor onto a chariot without its own word")
