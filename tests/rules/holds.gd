extends "res://tests/rules_spec.gd"
## Ground that a house holds, its watchmen and what is taken from it.

# ---------------------------------------------------------------- held ground
func test_held_places() -> void:
	for sd in [1, 5, 42, 1234, 777777]:
		var t := Sim.new(sd).terrain; var l := Strongholds.places(t); ok(l.size() == 7 and range(7).all(func(i): return l[i].id == i) and l.map(func(q): return q.kind) == [0, 0, 0, 0, 1, 1, 1], "%d: four veins and three rocks" % sd)
		var free := t.ores.filter(func(o): return o.pos.length() < Data.PLATEAU_R and l.all(func(q): return q.vein != o.pos)); ok(free.size() == 3 and free.filter(func(o): return o.item == "ore_fe").size() == 2 and free.all(func(o): return o.pos.length() < 70.0), "%d: three near veins stay free" % sd)
		for o in free: ok(l.all(func(q): return q.at.distance_to(o.pos) > Data.HELD.build + 5.0), "%d: and one can build on them" % sd)
		for f in range(4, 8): ok(l.all(func(q): return q.at.distance_to(t.outposts[f]) > 60.0), "%d: rock %d is free" % [sd, f])
		for q in l:
			var c := Strongholds.camp(t, q.id); ok(c == Strongholds.camp(t, q.id) and c[0][0] == "banner" and c[0][1] == q.at, "the same camp each time"); ok(q.kind == 0 or q.at == t.outposts[q.field] and q.house == q.field % 4, "%s" % [q])
			if q.kind == 1: ok(c.size() == 1 and Strongholds.posts(t, q.id).size() == Data.HELD.fort.most, "%d: a banner and the posts of a fortress, see tests/rules/forts.gd" % sd); continue
			for i in c.size():
				var m: Array = c[i]; var y := t.height(m[1].x, m[1].y); ok(ResourceLoader.exists("res://assets/models/camps/%s.glb" % m[0]) and is_finite(m[2]) and t.is_rock(m[1].x, m[1].y) and absf(y - t.height(q.at.x, q.at.y)) < 1.5, "%d: %s on flat rock" % [sd, m[0]])
				for k in i: ok(c[k][1].distance_to(m[1]) >= Strongholds.ROOM[m[0]] + Strongholds.ROOM[c[k][0]] - 0.01, "%s stands in %s" % [m[0], c[k][0]])
				ok(m[1].distance_to(q.at) < 20.0, "near its banner"); if fails: return
			var count := func(what: String) -> int: return c.filter(func(m): return m[0].begins_with(what)).size()
			ok(count.call("tent") >= 1 and count.call("campfire") == 1, "%d %d: %s" % [sd, q.id, c.map(func(m): return m[0])])
			var p := Strongholds.posts(t, q.id); ok(p.size() >= 5, "%d posts" % p.size()); for i in p.size(): for k in i: ok(p[i].distance_to(p[k]) > 2.0, "each has a post of their own")
## Every way to put something down asks the same question.
func test_held_ground() -> void:
	var q := held_(2); var s: Sim = q[0]; var heard: Array = q[1]; var h: Strongholds = q[2]; var no := "The House of Gihon holds this ground"; var at: Vector2 = h.list[4].q.at; var t := Vector2i((at / Data.TILE).floor()) - Vector2i(12, 6); var B: float = Data.HELD.fort.build
	s.parts.dev.unseen[1] = true; to_(s, at - Vector2(24, 12)); var had := s.fac.all.size(); var asked := func(act: String, a: Array, why: String) -> void: heard.clear(); s.request(1, act, a); ok(told_(heard, "toast").filter(func(o): return o[1][0] == why).size() == 1 and s.fac.all.size() == had, "%s %s: %s" % [act, a[0], told_(heard, "toast")])
	asked.call("build", ["miner", t, 0], no); asked.call("build", ["track", t, 0], no); asked.call("build", ["crate", t, 0], no)
	for k in ["belt1", "track"]: asked.call("line", [k, range(6).map(func(i): return [t - Vector2i(i, 0), 0])], no)
	var v: Vector2i = Vector2i((h.list[1].q.at / Data.TILE).floor()); to_(s, h.list[1].q.at); for k in ["floor", "room", "smelter"]: asked.call("build", [k, v, 0], "Squatters hold this ground")
	ok(s.fac.can_place("miner", Vector2i((h.list[5].q.at / Data.TILE).floor())) == "The House of Pison holds this ground", "each by its own name"); ok(s.fac.kept(at - Vector2(B - 0.5, 0)) and not s.fac.kept(at - Vector2(B + 0.5, 0)) and not s.fac.kept(at + Vector2(-B, B) * 0.8), "a circle, no square")
	for f in range(4, 8): ok(s.fac.holder(s.terrain.outposts[f]) == "", "rock %d is free as yet" % f)
	# a tablet, what lies in ruins, and the deck of the giant
	eden(s, Vector2i(10, 10)); s.request(1, "carve", ["Mill", Rect2i(10, 18, 10, 2)]); had = s.fac.all.size(); to_(s, at - Vector2(24, 12)); run(s, 0.2); s.request(1, "tablet_lay", [1, t, 0]); run(s, 20); ok(s.fac.all.size() == had, "a tablet builds nothing there")
	s.ruins = [["smelter", t, 0, "", "", (Vector2(t) + Vector2.ONE) * 2.0]]; heard.clear(); s.request(1, "mend", []); ok(s.ruins.size() == 1 and s.fac.all.size() == had and told_(heard, "toast").any(func(o): return o[1][0].begins_with("Others hold")), "a ruin waits: %s" % [told_(heard, "toast")])
	var e := s.spawn("harvester", at, "behemoth"); var p: Sim.P = s.players[1]; var deck: Deck = s.parts.village.deck; had = deck.fac.all.size(); p.on = e.id; p.seat = Sim.WALKS; heard.clear(); s.request(1, "deck_build", ["crate", Vector2i(1, 1), 0]); s.request(1, "deck_line", ["wall", [[Vector2i(1, 1), 0], [Vector2i(2, 1), 0]]])
	ok(deck.fac.all.size() == had and told_(heard, "toast").size() == 2 and told_(heard, "toast").all(func(o): return o[1][0] == no), "nor on what stands there: %s" % [told_(heard, "toast")]); s.seats.let_go(p, p.pos); s.ents.erase(e.id)
	# once the banner is cut all of it goes
	s.parts.dev.unseen.clear(); break_(s, 4); ok(h.list[4].broken and s.fac.holder(at) == "" and not h.holds(1) and h.holds(2) and not h.holds(0) and not h.holds(5), "free"); to_(s, at - Vector2(24, 12)); s.request(1, "mend", []); ok(s.ruins.is_empty() and s.fac.at(t) and s.fac.at(t).type == "smelter", "and the ruin stands again: %s %s" % [s.fac.can_place("smelter", t), s.ruins])
func test_held_garrison() -> void:
	var H := Data.HELD; var q := held_(2); var s: Sim = q[0]; var h: Strongholds = q[2]; var c := h.list[4]; var at: Vector2 = c.q.at; var w: Wrath = s.parts.wrath
	ok(s.count_ents("enemy") == 0 and h.state().at.map(func(r): return r[5]).slice(0, 4) == H.squat and h.state().at[4] == [4, roundi(at.x), roundi(at.y), 1, 1, h._crowd(c, 1).size(), 0], "numbers as long as nobody comes: %s" % [h.state()])
	for k in 7: ok(h._crowd(h.list[k], 1) == h._crowd(h.list[k], 1) and h._crowd(h.list[k], 4).size() > h._crowd(h.list[k], 1).size(), "%d: more for more" % k)
	var F: Dictionary = H.fort; to_(s, at + Vector2(-F.wake + 5.0, 0)); run(s, 1.1); var l := w.of_band(c.band); ok(l.size() == h._crowd(c, 1).size() and l.size() >= 2 and w.bands[c.band].kind == "hold" and w.bands[c.band].house == 1, "they stand there: %d" % l.size())
	ok(w.state().get("bands", []).is_empty() and l.all(func(e): return Strongholds.idle(e) and e.pos.distance_to(at) < Forts.R and e.house == 1 and e.pay == H.pay), "and it is no party"); var was := l.map(func(e): return e.pos); run(s, 5); ok(l.map(func(e): return e.pos) == was, "at their posts")
	to_(s, at + Vector2(-F.wake - 30.0, 0)); run(s, 1.1); ok(s.count_ents("enemy") == 0 and c.band == 0, "gone with whoever saw them")
	# seen late on tiptoe, then all of them come, as far as the leash. Outside the walls, before the main gate
	var way := (Data.erg_center(1) - at).normalized(); to_(s, at + way * 80.0); run(s, 1.5); l = w.of_band(c.band); var one: Sim.Ent = l[0]
	one.pos = at + way * 31.0; one.post = one.pos; run(s, 0.2); to_(s, at + way * 44.0); s.players[1].sneak = true; run(s, 1.5); ok(c.band and not c.alert, "crept up on"); s.players[1].sneak = false; run(s, 0.2); ok(c.alert and w.of_band(c.band).all(func(e): return not Strongholds.idle(e)), "one calls all"); run(s, 4); ok(w.of_band(c.band).any(func(e): return e.pos.distance_to(s.players[1].p2()) < 6.0), "they come")
	to_(s, at + way * 70.0); run(s, 25); ok(not c.alert and w.of_band(c.band).all(func(e): return e.pos.distance_to(e.post) < 3.1), "nobody follows further, and they go back: %s" % [w.of_band(c.band).map(func(e): return snappedf(e.pos.distance_to(e.post), 0.1))])
	l = w.of_band(c.band); one.hp = 5.0; run(s, H.whole - 3.0); ok(one.hp == 5.0 or c.calm >= H.whole, "not at once"); run(s, 5); ok(one.hp == one.maxhp, "whole again")
	# a shot from afar wakes them, too
	var left_ := Forts.out(s.terrain, 1, Vector2(-41, 0)); to_(s, left_); run(s, 1.0); ok(not c.alert, "behind the wall"); s.fight.hurt_enemy(one, 3.0, 1); run(s, 0.2); ok(c.alert, "but not of a dart")
	# who has fallen stays away, until everybody has been gone for long
	var count := l.size(); s.fight.hurt_enemy(one, 1e9, 1); run(s, 0.2); ok(h.state().at[4][5] == count - 1, "one less"); to_(s, Vector2(2, 24)); run(s, 3); ok(c.band == 0 and c.left.size() == count - 1, "remembered"); c.gone = H.refill - 1.5; run(s, 3); ok(h.state().at[4][5] == count and c.left == null, "and replaced")
	# a friend brings more of them out of the tents
	to_(s, at + Vector2(0, 50)); run(s, 1.2); ok(w.of_band(c.band).size() == count, "for one"); to_(s, at + Vector2(0, 52), 2); s.parts.dev.unseen[1] = true; s.parts.dev.unseen[2] = true; run(s, 1.2); ok(w.of_band(c.band).size() == h._crowd(c, 2).size() and h._crowd(c, 2).size() > count, "for two: %s %s %s %d" % [h._crowd(c, 1), h._crowd(c, 2), c.left, c.met])
	# no more awake than there may be. The others wait inside
	h._sleep(c); c.left = null; var full: int = w.muster("raid", 0, Vector2(400, 400), 1000.0, {only = "raider"}); s.raid = {band = full, house = 0, n = 9, ang = 0.0, budget = 1.0, t = 0.0} if s.raid.is_empty() else s.raid
	var L := w.of_band(full); for i in 3: s.ents.erase(L[i].id)
	h._wake(c); ok(s.count_ents("enemy") == Data.WRATH.awake and h._living(c) == h._crowd(c, 2).size() and c.inside.size() == h._crowd(c, 2).size() - 3, "%d of %d wait, %d awake" % [c.inside.size(), h._living(c), s.count_ents("enemy")]); for i in range(3, 20): s.ents.erase(L[i].id)
	h._rise(c, true); ok(c.inside.is_empty() and w.of_band(c.band).size() == h._crowd(c, 2).size(), "and come when there is room")
	# with the bands gone they are numbers again, not beaten
	count = h._living(c); w.take({}); s.raid = {}; to_(s, Vector2(2, 24)); to_(s, Vector2(4, 24), 2); run(s, 0.2); ok(c.band == 0 and h._living(c) == count and not c.broken, "nobody beat them")
## On the day of rest they sit by their fire, and defend it only against whoever steps into it.
func test_held_rest() -> void:
	var q := held_(); var s: Sim = q[0]; var c: Strongholds.Camp = q[2].list[4]; s.parts.sabbath.begin(); var out := Vector2.from_angle(1.0); to_(s, c.q.at + out * (Forts.R + 25.0)); run(s, 1.5); ok(s.resting() and c.band and not c.alert, "they let one pass"); var one: Sim.Ent = s.parts.wrath.of_band(c.band)[0]; var at := one.pos; for d: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]: if not q[2].fort.shut(at + d) and q[2].sees(at, at + d): to_(s, at + d); break
	run(s, 0.3); ok(c.alert, "not into their camp")
func test_held_banner() -> void:
	var H := Data.HELD; var q := held_(2); var s: Sim = q[0]; var told: Array = q[1]; var h: Strongholds = q[2]; var c := h.list[4]; var at: Vector2 = c.q.at; var w: Wrath = s.parts.wrath; var p: Sim.P = s.players[1]; var heard := Probe_.new(); s.add_part("probe", heard)
	to_(s, at); run(s, 1.2); s.request(1, "banner", [4]); ok(not c.broken and told_(told, "toast").any(func(o): return o[1][0] == "Defeat them all first"), "not while one of them lives"); fell_(s, c.band); run(s, 1.0); s.request(1, "banner", [4]); ok(not c.broken, "nor at once")
	run(s, 2.5); for bad in [[], ["4"], [5], [-1], [null]]: s.request(1, "banner", bad); ok(not c.broken, "%s" % [bad])
	p.dead = 5.0; s.request(1, "banner", [4]); p.dead = 0.0; ok(not c.broken, "nobody who has fallen"); to_(s, at + Vector2(9, 0)); run(s, 0.1); s.request(1, "banner", [4]); ok(not c.broken, "nor from afar"); to_(s, at); run(s, 1.0); s.request(1, "banner", [4]); ok(not c.broken, "and one begins anew")
	var had := s.storage.duplicate(); var angry: float = w.full_of[1]; told.clear(); run(s, 2.2); s.request(1, "banner", [4]); ok(c.broken and s.fac.holder(at) == "" and h.state().at[4][6] == 1 and h.state().at[4][5] == 0, "cut")
	for k in H.gives[1]: ok(s.storage[k] == had[k] + H.gives[1][k], "%s: %d" % [k, s.storage[k] - had[k]])
	ok(w.full_of[1] > angry and h.held_from(1) == 1 and h.held_from(2) == 0 and h.won(4) and not h.won(5), "and the house hears of it"); ok(heard.told.filter(func(o): return o[0] == "stronghold") == [["stronghold", "A", [1]]] and told_(told, "fx").any(func(o): return o[1][0] == "banner" and o[1][2] == 4), "told once")
	var fell := told.size(); s.request(1, "banner", [4]); ok(told.size() == fell, "not twice")
	# squatters are nobody's
	var all: Array = w.full_of.duplicate(); break_(s, 1); ok(h.list[1].broken and range(4).all(func(i): return w.full_of[i] <= all[i]) and range(4).all(func(i): return h.held_from(i) == int(i == 1)) and heard.told.any(func(o): return o[0] == "squatters"), "nobody minds")
	# left empty they come back, but not onto what is built, nor before anybody's eyes. The second time there is nothing more to find
	s.level = 3; h.list[1].empty = -1e9; to_(s, at + Vector2(75, 0)); to_(s, at + Vector2(75, 0), 2); var t := Vector2i((at / Data.TILE).floor()) - Vector2i(6, 3); ok(s.fac.can_place("crate", t) == "", "free to build: " + s.fac.can_place("crate", t)); var b := s.fac.add("crate", t, 0); c.empty = H.back - 1.0; run(s, 16); ok(c.broken and c.empty == 0.0, "something stands there")
	s.fac.remove(b); run(s, 8); ok(c.empty > 0.0, "nothing does"); c.empty = H.back; run(s, 8); ok(c.broken, "somebody is near"); to_(s, Vector2(2, 24)); to_(s, Vector2(4, 24), 2); run(s, 8); ok(not c.broken and s.fac.holder(at) != "" and h.held_from(1) == 0 and h.won(4) and h.holds(1) and w.held[1] == 0, "held again"); ok(heard.told.filter(func(o): return o[0] == "retaken") == [["retaken", "", [1]]], "and told")
	had = s.storage.duplicate(); break_(s, 4); ok(c.broken and s.storage.steel == had.steel, "nothing more to find: %d" % (s.storage.steel - had.steel))
	c.empty = H.back; to_(s, Vector2(2, 24)); s.parts.caravan._pitch(at + Vector2(30, 0)); run(s, 8); ok(c.broken, "not while merchants camp there"); s.parts.caravan._lift(); run(s, 8); ok(not c.broken, "then they do")
## Whose ground it is outlives the game, whatever lies in a save.
func test_held_saves() -> void:
	var q := held_(); var s: Sim = q[0]; var h: Strongholds = q[2]; ok(h.keep() == {} and not s.to_save().parts.has("strongholds"), "nothing to keep"); break_(s, 4); h.list[5].left = ["raider"]; h.list[4].empty = 77.0; h.spoils[9] = [4, Vector2(3, 90), 200.0]
	var t := again_(s); t.join(1, "A"); var u: Strongholds = t.parts.strongholds; ok(u.list[4].broken and u.list[4].ever and u.list[4].empty >= 77.0 and u.list[5].left == ["raider"] and u.list[6].left == null and u.held_from(1) == 1, "as it was"); ok(u.state().at == h.state().at and u.spoils.size() == h.spoils.size() and t.fac.holder(h.list[4].q.at) == "" and t.fac.holder(h.list[5].q.at) != "", "%s" % [u.state()])
	for bad in [{p = 3, spoils = 4}, {p = {4: 1, 5: [], 6: [true, 1e300, "x", 3, NAN, INF, "y"]}, spoils = [1, [], ["gear", Vector2.ZERO, 9.0], ["seal", Vector2(NAN, 1), 9.0], ["seal", 3, 4]]}, {p = {4: [true, NAN, true, ["dragon", 5, "raider"], -5, NAN, INF], "x": 5, 99: [true, 0, true, null, 0, 0.0, 0.0]}, spoils = [["seal", Vector2(1e9, 0), 1e30]]}]:
		u.take(bad); ok(u.list.size() == 7 and u.state().at.size() == 7 and t.fac.keep_out.filter(func(k): return k.size() > 3 and k[1] in [Data.HELD.build, Data.HELD.fort.build]).size() == u.list.filter(func(c): return not c.broken).size() and u.spoils.values().all(func(o): return o[2] <= Data.HELD.lie), "%s" % [u.state()]); run(t, 2)
	# a world from before: what has something on it, or a charter beside it, is nobody else's
	s = under(""); s.raid_t = 0.0; s.claims[2] = true; var l := Strongholds.places(s.terrain); s.fac.add("crate", Vector2i((l[4].at / Data.TILE).floor()), 0); s.fac.add("miner", Vector2i((l[1].at / Data.TILE).floor()) + Vector2i(15, 0), 0); var d := older(s, 6); d.parts.erase("strongholds"); t = Sim.from_save(d); ok(range(7).map(func(i): return t.parts.strongholds.list[i].broken) == [false, true, false, false, true, true, false], "from the last version before"); d = older(s, 4); d.parts.erase("strongholds")
	t = Sim.from_save(d); t.raid_t = 0.0; t.join(1, "A"); run(t, 9); u = t.parts.strongholds; ok(range(7).map(func(i): return u.list[i].broken) == [false, true, false, false, true, true, false], "%s" % [range(7).map(func(i): return u.list[i].broken)]); ok(u.state().at.map(func(r): return r[0]) == [0, 2, 3, 6] and range(4).all(func(i): return u.held_from(i) == 0) and not u.won(4), "and it is as if nobody had ever been there")
	t = again_(t); t.join(1, "A"); u = t.parts.strongholds; ok(u.list[5].free == 2 and u.list[4].free == 1, "also later"); for i in [4, 5]: u.list[i].empty = Data.HELD.back
	t.fac.remove(t.fac.at(Vector2i((l[4].at / Data.TILE).floor()))); u.list[4].empty = Data.HELD.back; run(t, 9); ok(not u.list[4].broken and u.list[5].broken, "left empty the first is held after all, the one beside the charter never")
	# our own format, but somebody has built there while nobody held anything
	s = under(""); s.fac.add("crate", Vector2i((l[6].at / Data.TILE).floor()), 0); s.raid_t = 0.0; run(s, 9); ok(s.parts.strongholds.list[6].free == 1 and s.fac.holder(l[6].at) == "", "nobody holds what is built on")
func test_held_never() -> void:
	var s := under(""); run(s, 2); ok(s.parts.strongholds.state() == {} and s.fac.keep_out.all(func(k): return k.size() < 4), "nobody at all comes to this world"); s.raid_t = 0.0; run(s, 0.1); ok(s.parts.strongholds.state().at.size() == 7, "now they do")
	to_(s, Strongholds.places(s.terrain)[3].at + Vector2(0, 20)); run(s, 1.2); ok(s.count_ents("enemy") == 3, "%d" % s.count_ents("enemy")); s.parts.flood.phase = 1; s.parts.strongholds.tick(0.1); ok(s.count_ents("enemy") == 0 and s.parts.strongholds.state() == {} and s.fac.keep_out.all(func(k): return k.size() < 4), "before the water they are gone"); s.parts.flood.phase = 0
	s = held_(1, 5, "swords")[0]; run(s, 3); ok(s.parts.strongholds.state() == {} and s.fac.holder(s.terrain.outposts[1]) == "", "swords into plowshares")
	s = held_()[0]; s.parts.sabbath.begin(); run(s, 0.3); ok(s.parts.strongholds.state().at.size() == 7, "the seventh day drives nobody out")
func test_spoils() -> void:
	var H := Data.HELD; ok(Data.SPOILS == ["blade_shard", "shroud", "quill", "ember", "seal", "fang"] and Data.ITEMS.keys().slice(Data.IDX.wheat - 7, Data.IDX.wheat - 1).map(func(k): return String(k)) == Data.SPOILS, "six in a row, and what came later is behind them, so that no number of a thing has moved"); ok(H.leaves.keys().all(func(k): return Data.ENEMIES.has(k)), "of enemies there are")
	for k in Data.SPOILS:
		ok(not k in Data.BUYABLE and Data.ITEMS[k].value <= 10.0 and Data.HOUSES.all(func(o): return not k in o.wants), "%s: nobody asks for it" % k); for r in Data.RECIPES: ok(not Data.RECIPES[r].input.has(k) and not Data.RECIPES[r].output.has(k), r)
		for o: Dictionary in [Data.BUILDINGS, Data.TECHS]: for b in o: ok(not (o[b].get("cost", {}) is Dictionary and o[b].get("cost", {}).has(k)), "%s costs no %s" % [b, k])
		ok(Caravan.pick({k: 99}, "", func(_i): return 1.0, func(_i): return 1.0, 1.0, 1) == "", "merchants do not want it")
	var q := held_(2); var s: Sim = q[0]; var h: Strongholds = q[2]; var at := Vector2(300, 40); to_(s, at + Vector2(9, 0)); s.storage.erase("seal"); var fall := func(sub: String, count: int) -> int: h.spoils.clear(); (func(): for i in count: var enemy := s.spawn("enemy", at, sub); s.fight.hurt_enemy(enemy, 1e9)).call(); return h.spoils.size()
	ok(fall.call("champion", 20) == 20 and h.spoils.values().all(func(o): return Data.SPOILS[o[0]] == "seal"), "a champion always"); for k in ["raider", "duelist", "gunner", "saboteur"]: var count: int = fall.call(k, 60); ok(count > 15 and count < 45 and h.spoils.values().all(func(o): return Data.SPOILS[o[0]] == H.leaves[k]), "%s: %d of 60" % [k, count])
	ok(fall.call("champion", 90) == H.most and var_to_bytes(h.state().spoils).size() < 1200, "%d B, and no more than so many" % var_to_bytes(h.state().spoils).size()); fall.call("champion", 1); run(s, 0.1); var id: int = h.spoils.keys()[0]; ok(h.state().spoils == PackedInt32Array([id, 4, 3000, 400]), "%s" % [h.state().spoils])
	s.players[1].dead = 9.0; s.players[1].pos = s.terrain.at(at); run(s, 0.1); ok(h.spoils.size() == 1, "not for the fallen"); to_(s, at + Vector2(1, 1)); run(s, 0.1); ok(h.spoils.is_empty() and s.storage.seal == 1 and not h.state().has("spoils"), "into the stores")
	to_(s, at + Vector2(9, 0)); fall.call("champion", 1); h.spoils.values()[0][2] = 0.3; run(s, 0.2); ok(h.spoils.size() == 1, "five minutes"); run(s, 0.3); ok(h.spoils.is_empty(), "and it is gone")
	var before := s.rng.state; var e := s.spawn("enemy", at, "raider"); s.fight.hurt_enemy(e, 1e9); ok(s.rng.state == before, "with dice of their own")
## Watchmen go no further than that from their tower, and leave a camp alone that keeps to itself.
func test_watch_leash() -> void:
	var s := under(""); var b := s.fac.add("barracks", Vector2i(-20, 10), 0); var home := b.center(); s.parts.dev.unseen[1] = true; to_(s, home); var g := s.spawn("guard", home); g.home = b.id; g.hp = 1e6; g.maxhp = 1e6; var e := s.spawn("enemy", home + Vector2(-40, 0), "raider"); e.hp = 1e9
	var hold := func(at: Vector2, sec: float) -> float: (func(): for i in int(sec * 10): e.pos = at; e.state = "walk"; s.raiders.guard_tick(g, 0.1)).call(); return g.pos.distance_to(home)
	ok(hold.call(home + Vector2(-40, 0), 10.0) > 35.0, "they go to meet them"); ok(hold.call(home + Vector2(-Data.HELD.watch - 3.0, 0), 15.0) < 8.0, "and no further than that: %.0f m" % g.pos.distance_to(home))
	e.post = home + Vector2(-40, 0); e.leash = Strongholds.STILL; ok(hold.call(e.post, 10.0) < 8.0, "nor to a camp"); e.leash = 0.0; ok(hold.call(home + Vector2(-20, 0), 8.0) > 15.0, "but to a raider they do")

## A blow meant for one watchman hits one.
func test_guard_blow() -> void:
	var s := sim(); s.raid_t = 1e9; var g := []; for i in 3: var o := s.spawn("guard", Vector2(60.0 + i * 0.5, 60)); o.hp = 1000.0; g.append(o)
	var e := s.spawn("enemy", Vector2(60, 61), "raider"); e.dist = 1.0; e.target = g[0].pos; s.raiders.strike(e, Data.ENEMIES.raider); ok(g.filter(func(o): return o.hp < 1000.0).size() == 1, "struck: %s" % [g.map(func(o): return o.hp)])
	for o in g: o.hp = 0.5
	s.raiders.strike(e, Data.ENEMIES.raider); ok(s.count_ents("guard") == 2, "one falls, %d left" % s.count_ents("guard"))

## What cannot be stored is not said to be there.
func test_serpent_spoils() -> void:
	var s := sim(); s.raid_t = 1e9; var heard := []; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	s.storage.tooth = 0; s.storage.bile = 0; var e := s.serpents.spawn_worm(Vector2(300, 0)); s.fight.hurt_worm(e, 1e9); ok(s.storage.tooth > 0 and heard[-1] == "The serpent sheds its skin and flees: %d scales, %d gall, and a tooth" % [s.storage.tooth, s.storage.bile], heard[-1])
	s.storage.tooth = int(s._cap) - 2; s.storage.bile = int(s._cap); s.storage.fang = int(s._cap); e = s.serpents.spawn_worm(Vector2(300, 0)); s.fight.hurt_worm(e, 1e9); ok(s.storage.tooth == int(s._cap) and heard[-1].begins_with("The serpent sheds its skin and flees: 2 scales, 0 gall. No room for "), heard[-1])
