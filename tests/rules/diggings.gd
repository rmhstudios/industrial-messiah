extends "res://tests/rules_spec.gd"
## Manna works: where they stand, how they wake and sleep, what breaking one pays and costs, and what is kept of it.

## A quiet garden in which the houses hold their rocks, somebody who nothing hurts, and the works of the first field.
func dug_(count := 1, level := 5, covenant := "") -> Array:
	var q := held_(count, level, covenant); var s: Sim = q[0]; run(s, 1.1); q[1].clear(); var d: Diggings = s.parts.diggings; return [s, q[1], d, d.list[0] if d.list else null]
## So many metres off it, towards the field: away from the rock in the middle.
func near_(s: Sim, w: Diggings.Works, far: float, peer := 1) -> void: to_(s, w.q.at + (w.q.at - s.terrain.outposts[w.q.field]).normalized() * far, peer)
## Somebody comes up to it and strikes it down.
func smash_(s: Sim, w: Diggings.Works, peer := 1) -> void:
	near_(s, w, 12.0, peer); run(s, 1.1); if w.id: s.fight.hurt_enemy(s.ents[w.id], 1e9, peer)
	run(s, 0.2)
func guards_(s: Sim, w: Diggings.Works) -> Array: return s.parts.wrath.of_band(w.band) if w.band else []

func test_works_places() -> void:
	var up := []; var off := []
	for sd in [1, 2, 3, 4, 5, 6, 7, 11, 13, 17, 23, 42, 99, 123, 1234, 4321, 9999, 31337, 100000, 777777]:
		var t := Terrain.new(sd); var l := Diggings.places(t); ok(l == Diggings.places(t) and l.map(func(q): return q.field) == Data.DIGGINGS.fields and l.all(func(q): return q.house == q.field % 4), "%d: one for each field, the same each time" % sd)
		for q: Dictionary in l:
			var o: Vector2 = t.outposts[q.field]; var to := Data.erg_center(q.field) - o; var u := Diggings.uneven(t, q.at); up.append(u[0]); off.append(u[1])
			ok(t.is_rock(q.at.x, q.at.y) and not t.wet(q.at.x, q.at.y), "%d f%d: on dry rock" % [sd, q.field]); ok(q.at.distance_to(o) >= 43.99 and q.at.distance_to(o) <= 56.01, "%d f%d: %.1f m from the middle" % [sd, q.field, q.at.distance_to(o)])
			ok(absf(angle_difference(to.angle(), (q.at - o).angle())) >= 0.399, "%d f%d: beside the way to the field" % [sd, q.field]); ok(t.ores.all(func(r): return r.pos.distance_to(q.at) >= Data.DIGGINGS.level + r.r), "%d f%d: off the ore" % [sd, q.field])
			var f := Vector2(-sin(q.yaw), -cos(q.yaw)); ok(f.dot((Data.erg_center(q.field) - q.at).normalized()) > 0.999, "%d f%d: looks at the field" % [sd, q.field])
		if sd == 1: Terrain._cache.clear(); ok(Diggings.places(Terrain.new(sd)) == l, "and the same on another machine")
	@warning_ignore("integer_division")
	up.sort(); off.sort(); print("  metres up and down within 7 m of a works, 20 seeds: median %.2f, 9 in 10 %.2f, most %.2f. spots of 17 off dry rock: most %d" % [up[up.size() / 2], up[up.size() * 9 / 10], up[-1], off[-1]])
	@warning_ignore("integer_division")
	ok(up[up.size() / 2] < 2.0 and off[-1] <= 3, "even enough: %.2f, %d" % [up[up.size() / 2], off[-1]])

## A few numbers until somebody is near, then the thing and about half the guards of a camp, and gone again with whoever saw them.
func test_works_wake() -> void:
	var D := Data.DIGGINGS; var q := dug_(2); var s: Sim = q[0]; var d: Diggings = q[2]; var w: Diggings.Works = q[3]
	ok(d.list.size() == 7 and d.list.all(func(x): return x.present) and s.count_ents("enemy") == 0, "those of held rocks stand, as numbers: %s" % [d.list.map(func(x): return x.present)])
	ok(d.state() == {at = D.fields.map(func(f): return [f, 0, 100])} and d.keep() == {}, "told, and nothing to keep: %s" % [d.state()])
	near_(s, w, D.wake - 5.0); near_(s, w, D.wake - 5.0, 2); s.parts.dev.unseen[1] = true; s.parts.dev.unseen[2] = true; run(s, 1.2); var e: Sim.Ent = s.ents.get(w.id); ok(e != null and e.sub == "works" and e.house == 1 and e.pos == w.q.at and is_equal_approx(e.maxhp, D.hp[0] * (1.0 + s.level * 0.07) * s.difficulty) and e.hp == e.maxhp, "it stands there")
	var l := guards_(s, w); var camp: Strongholds = s.parts.strongholds; ok(l.size() >= 1 and l.size() == d._crowd(w, w.met).size() and l.size() < camp._crowd(camp.list[4], w.met).size() and s.parts.wrath.bands[w.band].kind == "hold", "guards: %d, a camp has %d" % [l.size(), camp._crowd(camp.list[4], w.met).size()])
	ok(l.all(func(x): return x.house == 1 and x.pay == Data.HELD.pay and Strongholds.idle(x) and x.pos.distance_to(w.q.at) < 14.0), "at posts round it")
	var was := e.pos; run(s, 4.0); ok(e.pos == was and e.state == "walk", "it never moves")
	ok(d._crowd(w, 4).size() > d._crowd(w, 1).size() and d._crowd(w, 1) == d._crowd(w, 1), "more for more, the same each time")
	s.fight.hurt_enemy(e, e.maxhp * 0.25, 1); if l.size() > 0: s.fight.hurt_enemy(l[0], 1e9, 1)
	run(s, 0.3); var count := l.size() - 1; ok(absf(w.hp - 0.75) < 0.01 and w.guards.size() == count, "hurt and one less: %.2f, %d" % [w.hp, w.guards.size()])
	near_(s, w, 150.0); near_(s, w, 150.0, 2); run(s, 1.2); ok(w.id == 0 and w.band == 0 and not s.ents.values().any(func(x): return x.sub == "works") and not s.parts.wrath.bands.values().any(func(b): return b.kind == "hold" and b.at == w.q.at) and w.guards.size() == count, "numbers again")
	near_(s, w, 40.0); run(s, 1.2); ok(w.id and absf(s.ents[w.id].hp / s.ents[w.id].maxhp - 0.75) < 0.01 and guards_(s, w).size() == count, "as they were left")
	near_(s, w, 150.0); run(s, 1.2); w.gone = Data.HELD.refill - 1.5; run(s, 3.0); ok(w.guards == null and w.hp == 1.0, "replaced and mended once everybody was long gone")
	var out: Vector2 = (w.q.at - s.terrain.outposts[1]).normalized(); ok(s.fac.holder(w.q.at + out * (D.room - 0.5)) == "The manna works of the House of Gihon stand here" and s.fac.holder(w.q.at + out * (D.room + 0.5)) == "", "nobody builds on it, a small circle: %s" % s.fac.holder(w.q.at + out * (D.room - 0.5)))
	# more friends, more guards
	near_(s, w, 30.0); near_(s, w, 30.0, 2); run(s, 1.2); ok(guards_(s, w).size() == d._crowd(w, 2).size(), "for two: %d of %d" % [guards_(s, w).size(), d._crowd(w, 2).size()])

## It pays what is in its store, once, and the house minds.
func test_works_break() -> void:
	var D := Data.DIGGINGS; var q := dug_(); var s: Sim = q[0]; var told: Array = q[1]; var d: Diggings = q[2]; var w: Diggings.Works = q[3]; var wr: Wrath = s.parts.wrath; var heard := Probe_.new(); s.add_part("probe", heard)
	var had := s.storage.duplicate(); var angry: float = wr.full_of[1]; var kills: int = s.stats.get("kills", 0); var credits := s.credits; var reserve := float(s.crew_def().reserve)
	ok(wr.might(1) == 1.0 and not d.down(1), "whole"); s.parts.war.take({at = [1]}); smash_(s, w)
	for k: String in D.pay: ok(s.storage[k] - had[k] == roundi(D.pay[k][0] * reserve), "%s: %d, full the first time" % [k, s.storage[k] - had[k]])
	ok(w.broken and w.id == 0 and d.down(1) and d.broken_of(1) == 1 and d.broken_of(2) == 0 and d.state().at[0] == [1, 1, 100], "broken")
	ok(s.rep[1] == Data.BONDS.works and s.rep[3] == 0.0 and wr.full_of[1] - angry == Data.WRATH.works and wr.full_of[3] == 0.0 and wr.last[1] == ["works", -6], "the house minds, its rival does not: %s %s" % [s.rep, wr.full_of]); ok(Wrath.WHY.works != "" and Data.WRATH.say.works != "", "in words")
	ok(absf(wr.might(1) - (1.0 - D.less)) < 0.001 and wr.might(2) == 1.0, "raids %.2f" % wr.might(1)); wr.held[1] = 9; ok(is_equal_approx(wr.might(1), 0.2), "never below the floor"); wr.held[1] = 0
	ok(heard.told.filter(func(o): return o[0] == "works") == [["works", "A", [1]]] and told_(told, "fx").filter(func(o): return o[1][0] == "works_broken").size() == 1 and not told_(told, "fx").any(func(o): return o[1][0] == "death" and o[1][2][1] == "works"), "told once"); ok(told_(told, "toast").any(func(o): return o[1][0].begins_with("A broke the manna works of the House of Gihon: ")), "%s" % [told_(told, "toast")])
	ok(s.stats.get("kills", 0) == kills and s.credits == credits and s.parts.strongholds.spoils.is_empty() and heard.told.all(func(o): return o[0] != "felled"), "no raider has fallen")
	had = s.storage.duplicate(); run(s, 3.0); ok(w.id == 0 and s.storage.refined == had.refined, "and pays no more")
	# mended, it has stored nothing yet, and fills in forty minutes
	near_(s, w, 40.0); w.mends = 1.5; run(s, 3.0); ok(w.broken and w.mends == 0.0, "not while somebody is near"); near_(s, w, D.clear + 10.0); run(s, 1.2); ok(not w.broken and w.hp == 1.0 and w.stored < 0.01 and not d.down(1) and wr.might(1) == 1.0, "whole again: %.3f" % w.stored)
	w.stored = 0.25 - 1.0 / D.fill; run(s, 1.0); had = s.storage.duplicate(); near_(s, w, 12.0); run(s, 1.1); ok(w.id > 0, "it stands"); w.stored = 0.25; s.fight.hurt_enemy(s.ents[w.id], 1e9, 1)
	for k: String in D.pay: ok(s.storage[k] - had[k] == roundi(D.pay[k][0] * reserve * 0.25), "%s: a quarter: %d" % [k, s.storage[k] - had[k]])
	near_(s, w, D.clear + 10.0); w.mends = D.down; w.stored = 0.0; run(s, 1.0); ok(w.mends > D.down - 2.0 and w.broken, "half an hour")

## Nothing that only guards the base strikes it, a blow and the jawbone do, and it counts for none of the raiders.
func test_works_struck() -> void:
	var q := dug_(); var s: Sim = q[0]; var w: Diggings.Works = q[3]; near_(s, w, 12.0); run(s, 1.1); var e: Sim.Ent = s.ents[w.id]; for x in guards_(s, w): s.ents.erase(x.id)
	var t := Vector2i(((w.q.at + Vector2(12, 0)) / Data.TILE).floor()); var b := s.fac.add("turret", t, 0); var shot := []; var enemy := s.spawn("enemy", w.q.at + Vector2(14, 0), "raider"); enemy.hp = 1e9; enemy.maxhp = 1e9
	s.defence.watch([b], 1.0, func(x: Factory.B): return s.terrain.at(x.center()), func(_b, to): shot.append(to)); ok(shot.size() == 1 and enemy.hp < 1e9 and e.hp == e.maxhp, "a watching eye strikes the raider, not the works"); s.ents.erase(enemy.id); shot.clear()
	s.defence.watch([b], 1.0, func(x: Factory.B): return s.terrain.at(x.center()), func(_b, to): shot.append(to)); ok(shot.is_empty() and e.hp == e.maxhp, "nor with nobody else there"); s.fac.remove(b)
	var home := s.fac.add("barracks", Vector2i(((w.q.at + Vector2(20, 0)) / Data.TILE).floor()), 0); var g := s.spawn("guard", w.q.at + Vector2(1.5, 0)); g.home = home.id; g.hp = 1e6; g.maxhp = 1e6; e.leash = 0.0; for i in 20: s.raiders.guard_tick(g, 0.1)
	ok(e.hp == e.maxhp and g.state != "wind", "nor do the watchmen: %s" % g.state); e.leash = Strongholds.STILL; s.ents.erase(g.id)
	var p: Sim.P = s.players[1]; var from: Vector2 = w.q.at + Vector2(0, Data.DIGGINGS.level - 0.2); to_(s, from); p.cd = 0.0; p.look = 0.0; p.yaw = 0.0; s.request(1, "attack", [false, 0.0]); ok(e.hp < e.maxhp, "a blow meets it from %.1f m" % from.distance_to(w.q.at))
	var hp := e.hp; to_(s, w.q.at + Vector2(0, 12)); p.cd = 0.0; s.request(1, "attack", [false, 0.0]); ok(e.hp == hp, "not from 12")
	to_(s, from); s.parts.jawbone._throw(p, e, Vector2(0, -1)); ok(e.hp < hp and e.state != "thrown" and e.pos == w.q.at, "the jawbone hurts it and moves it not")
	ok(SimFight.steadfast("works") and Raids.thing(e), "a thing, firm")
	var rows := s.views.ent_snapshot().filter(func(r): return r[2] == "works"); ok(rows.size() == 1, "sent"); var back: Array = Wire.unpack_ents(Wire.pack_ents(1.0, rows)[0])[1]; ok(back[0][2] == "works" and Wire.SUBS.slice(-3) == ["works", "crooked", "brood"] and Wire.SUBS.find(Data.BIG[0]) == Data.ENEMIES.size(), "and its name comes after the older ones, which kept their numbers")
	ok(Data.ENEMIES.keys()[-1] == "works", "last")

## A house whose works are broken takes no share of its field, though its stronghold stands.
func test_works_share() -> void:
	var q := dug_(); var s: Sim = q[0]; var w: Diggings.Works = q[3]; var f: Part = s.parts.fertile; run(s, 1.1); ok(f.held == range(1, 8), "%s" % [f.held]); smash_(s, w); run(s, 1.1); ok(f.held == range(2, 8) and s.parts.strongholds.holds(1), "not of the first: %s" % [f.held])
	near_(s, w, 150.0); w.mends = 1.0; run(s, 2.2); ok(f.held == range(1, 8), "mended: %s" % [f.held])

## With the stronghold the works go, unpaid, and come back whole with it. A keep holds the far fields.
func test_works_fall() -> void:
	var q := dug_(); var s: Sim = q[0]; var d: Diggings = q[2]; var w: Diggings.Works = q[3]; near_(s, w, 12.0); run(s, 1.1); ok(w.id and w.band, "awake"); s.fight.hurt_enemy(s.ents[w.id], 100.0, 1); run(s, 0.2)
	var had := s.storage.duplicate(); var camp: Strongholds = s.parts.strongholds; camp.list[4].broken = true; run(s, 1.1); ok(not w.present and w.id == 0 and w.band == 0 and not s.parts.wrath.bands.values().any(func(item): return item.kind == "hold" and item.at == w.q.at) and s.storage.refined == had.refined and d.state().at.map(func(r): return r[0]) == [2, 3, 4, 5, 6, 7] and not s.fac.holder(w.q.at).contains("manna works") and w.row.is_empty(), "gone, and nothing paid")
	camp.list[4].broken = false; run(s, 1.1); ok(w.present and w.hp == 1.0 and not w.broken and w.id, "back, whole")
	smash_(s, w); ok(w.broken, "broken"); camp.list[4].broken = true; run(s, 1.1); ok(not w.broken and not w.present and d.broken_of(1) == 0 and s.parts.wrath.might(1) == 1.0, "nothing left of it"); camp.list[4].broken = false; run(s, 1.1); ok(w.present and not w.broken, "whole when retaken")
	var k := Holds.new(); s.add_part("keep", k); run(s, 1.1); ok(not d.list[3].present, "nobody holds the fourth"); k.on[4] = true; run(s, 1.1); ok(d.list[3].present and s.fac.holder(d.list[3].q.at) != "", "a keep does"); k.on.clear(); run(s, 1.1); ok(not d.list[3].present, "and no more")
	# what the crew built there first stays theirs
	camp.list[4].broken = true; run(s, 1.1); var b := s.fac.add("crate", Vector2i((w.q.at / Data.TILE).floor()), 0); camp.list[4].broken = false; run(s, 2.2); ok(not w.present, "not onto what is built"); s.fac.remove(b); run(s, 1.1); ok(w.present, "then it does")

func test_works_save() -> void:
	var q := dug_(); var s: Sim = q[0]; var d: Diggings = q[2]; var w: Diggings.Works = q[3]; ok(not s.to_save().parts.has("diggings"), "nothing to keep"); smash_(s, w); w.mends = 100.0; d.list[1].hp = 0.5; d.list[1].guards = ["raider"]; d.list[2].stored = 0.3
	var t := again_(s); t.join(1, "A"); var u: Diggings = t.parts.diggings; ok(u.list[0].broken and u.list[0].mends == 100.0 and u.list[0].stored == 0.0 and u.list[1].hp == 0.5 and u.list[1].guards == ["raider"] and absf(u.list[2].stored - 0.3) < 0.01, "as it was")
	t.raid_t = 0.0; run(t, 1.2); ok(u.list[0].broken and u.down(1) and t.parts.wrath.might(1) < 1.0 and u.state().at[0] == [1, 1, 100], "and stands so: %s" % [u.state()])
	for bad in [{at = 3}, {at = {1: 1, 2: [], 3: [true, "x", NAN, INF, "y"], 4: "z"}}, {at = {1: [true, 1e300, -5.0, NAN, ["dragon", 5, "works", "raider"]], 2: [3, 0, 0, 0, null], "x": 1, 99: [true, 0, 0, 0, null]}}]:
		u.take(bad); run(t, 1.2); ok(u.list.size() == 7 and u.list.all(func(x): return is_finite(x.hp) and x.hp > 0.0 and x.stored >= 0.0 and x.stored <= 1.0 and x.mends >= 0.0 and x.mends <= Data.DIGGINGS.down) and SimSaveCheck.sound(t.to_save()), "%s" % [u.state()])
	ok(u.list[0].guards == ["raider"], "only who there are")

## Nobody holds anything where nobody comes to fight.
func test_works_never() -> void:
	var s := under(""); run(s, 2.2); ok(s.parts.diggings.state() == {} and s.fac.keep_out.all(func(k): return k.size() < 4), "nobody at all comes to this world"); s.raid_t = 0.0; run(s, 1.1); ok(s.parts.diggings.state().at.size() == 7, "now they do")
	var w: Diggings.Works = s.parts.diggings.list[0]; near_(s, w, 12.0); run(s, 1.1); ok(w.id > 0, "awake"); s.parts.flood.phase = 1; run(s, 0.3); ok(w.id == 0 and w.band == 0 and s.parts.diggings.state() == {} and s.fac.keep_out.all(func(k): return k.size() < 4), "before the water they are gone"); s.parts.flood.phase = 0
	var q := dug_(1, 5, "swords"); s = q[0]; run(s, 3.0); ok(s.parts.diggings.state() == {} and s.fac.holder(s.parts.diggings.list[0].q.at) == "", "swords into plowshares")
