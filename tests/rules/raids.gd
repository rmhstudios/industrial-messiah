extends "res://tests/rules_spec.gd"
## Raids of the houses.

## Raiders come through a wall, and a wall holds them up long enough to matter.
func test_raid_walls() -> void:
	var s := Sim.new(5); s.join(1, "A"); s.players[1].pos = s.terrain.at(Vector2(-60, -60)); s.storage = {plate = 900}; s.fac.add("shack", Vector2i(-1, -1), 0)
	for q in Factory.kit(Vector2i(4, 1), 1): s.fac.add(q[0], q[1], q[2])
	s.fac.add("miner", Vector2i(5, 2), 0); s.construction.recount(); var e := s.spawn("enemy", Vector2(30, 5), "raider"); var t := 0.0; var broke := -1.0
	while t < 240.0 and broke < 0.0: s.tick(0.05); t += 0.05; if s.ruins: broke = t
	ok(broke > 8.0 and broke < 200.0, "a lone raider breaks something after %.0f s, stands at %s" % [broke, e.pos])
## Raiders walk along the bed of a lake: nobody who swims is anybody to them, and under water they strike nobody. So they go for the next one, or for the base.
func test_raid_water() -> void:
	var q := pair(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; s.ents.clear(); var r := RandomNumberGenerator.new(); r.seed = 3; var lake := Vector2.INF; var deep := func(o: Vector2) -> float: return s.terrain.level - s.terrain.height(o.x, o.y)
	for i in 60000: var o := Vector2(r.randf_range(-700, 700), r.randf_range(-700, 700)); if range(24).all(func(k): return deep.call(o + Vector2.from_angle(k * TAU / 8.0) * (1 + k / 8) * 3.0) > 2.5): lake = o; break
	ok(lake != Vector2.INF, "a lake"); var swim := func(p: Sim.P, at: Vector2, up := 1.15) -> void: p.pos = Vector3(at.x, s.terrain.level - up, at.y); p.anim = Sim.SWIMS; p.hp = 100.0
	var enemy := func(sub: String, at: Vector2) -> Sim.Ent: var mob := s.spawn("enemy", at, sub); mob.maxhp = 1e6; mob.hp = 1e6; mob.state = "walk"; return mob
	# struck by none of them, wherever they stand, nor when they swam off in the last moment
	for sub: String in ["raider", "duelist", "gunner", "champion"]:
		var ent: Sim.Ent = enemy.call(sub, lake + Vector2(0, 2)); swim.call(a, lake); b.pos = s.terrain.at(lake + Vector2(300, 300)); run(s, 6.0); ok(a.hp == 100.0, "%s: %.0f left" % [sub, a.hp]); ent.pos = lake + Vector2(0, 1.5); ent.yaw = 0.0; ent.dist = 1.0; s.raiders.strike(ent, Data.ENEMIES[sub]); ok(a.hp == 100.0, "%s: no blow from down there" % sub)
		a.anim = 0; a.pos = s.terrain.at(lake) + Vector3.UP * 6.0; s.raiders.strike(ent, Data.ENEMIES[sub]); ok(a.hp == 100.0, "%s: nor at who leaps out" % sub); s.ents.erase(ent.id)
	# on to the next, and back once they are out
	var dry := func(near: Vector2) -> Vector2:
		for k in 4000: var o := near + Vector2.from_angle(k * 2.4) * (2.0 + k * 0.03); if deep.call(o) < -0.3 and range(8).all(func(i): return deep.call(o + Vector2.from_angle(i * TAU / 8.0) * 2.0) < 0.5): return o
		return Vector2.INF
	var bank: Vector2 = dry.call(lake); ok(bank != Vector2.INF, "a bank"); swim.call(a, lake); var e: Sim.Ent = enemy.call("raider", bank); var goal := s.fac.add("crate", Factory.tile(s.terrain.at(bank + (bank - lake).normalized() * 30.0)), 0); s.construction.recount(); e.tid = goal.id
	var was := e.pos.distance_to(goal.center()); run(s, 3.0); ok(e.pos.distance_to(goal.center()) < was - 8.0, "with one in the water they go for the base: %.1f of %.1f m" % [e.pos.distance_to(goal.center()), was]); ok(e.dist < 0.5 or e.state == "walk", "and for nobody")
	b.anim = 0; b.pos = s.terrain.at(e.pos + (bank - lake).normalized().orthogonal() * 12.0); if s.over_head(b.p2()): b.pos = s.terrain.at(bank)
	was = e.pos.distance_to(b.p2()); run(s, 1.5); ok(e.pos.distance_to(b.p2()) < was - 3.0, "or for the next one: %.1f of %.1f m" % [e.pos.distance_to(b.p2()), was]); b.pos = s.terrain.at(bank + Vector2(400, 0)); b.dead = 60.0; a.anim = 0; a.pos = s.terrain.at(bank); e.pos = bank + (bank - lake).normalized() * 9.0; was = 9.0; run(s, 1.0); ok(e.pos.distance_to(bank) < was - 3.0, "and take up who comes out: %.1f m" % e.pos.distance_to(bank))
	run(s, 8.0); ok(a.hp < 100.0, "with blows"); s.ents.clear()
	# whoever stands on the bank holds up nobody who comes through the water, with a bow or without
	for sub: String in ["raider", "gunner"]: a.hp = 1e6; a.dead = 0.0; a.pos = s.terrain.at(bank); e = enemy.call(sub, bank.lerp(lake, clampf(12.0 / bank.distance_to(lake), 0.0, 1.0))); var wet := s.over_head(e.pos); a.hp = 100.0; run(s, 7.0); ok(wet and not s.over_head(e.pos), "%s comes out of the water, %.1f m from them" % [sub, e.pos.distance_to(bank)]); s.ents.clear()
	# and in the flood they stand under all of it
	a.hp = 100.0; a.dead = 0.0; s.fac.water = s.terrain.at(bank).y + 4.0; a.pos = s.terrain.at(bank) + Vector3.UP * 3.0; a.anim = Sim.SWIMS; e = enemy.call("champion", bank + Vector2(0, 1)); e.yaw = 0.0; e.dist = 1.0; s.raiders.strike(e, Data.ENEMIES.champion); ok(a.hp == 100.0, "nor in the flood")
## Closing the world in time is no way out of a raid.
func test_raid_saved() -> void:
	var s := sim(); s.level = 5; s.raids_won = 3; s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.join(1, "A"); s.start_raid(2); s.raid.t = 30.0; run(s, 1); var t := again_(s)
	ok(t.raid.get("state") == "warn" and t.raid.house == 2 and is_equal_approx(t.raid.t, s.raid.t) and t.raid.budget == s.raid.budget, "announced: %s" % t.raid)
	s = t; s.join(1, "A"); s.raid.t = 0.5; run(s, 3); var w: Wrath = s.parts.wrath; var count := w.of_band(s.raid.band).size(); ok(s.raid.state == "fight" and count > 2, "%d of them" % count); w.of_band(s.raid.band)[0].hp *= 0.5; s.spawn("worm", Vector2(400, 0)).state = "approach"
	var mean := func(q: Sim) -> Array: return q.parts.wrath.of_band(q.raid.get("band", 0)).map(func(e): return [e.id, e.sub, e.pos, e.hp, e.maxhp, e.house])
	t = again_(s); ok(mean.call(t) == mean.call(s) and t.raid.state == "fight" and t.raid.lost == s.raid.lost, "they stand where they stood"); ok(t.count_ents("worm") == 0, "no wild serpent waits for whoever comes back")
	t.join(1, "A"); run(t, 5); ok(not t.raid.is_empty() and t.raids_won == 3, "not won by that"); for e in t.parts.wrath.of_band(t.raid.band): t.ents.erase(e.id)
	t.raid.more = false; run(t, 2); ok(t.raid.is_empty() and t.raids_won == 4, "won when they are gone"); ok(not again_(t).to_save().has("now"), "then nothing of it is kept")

## How a house thinks of the crew decides whether it raids, and how often: 40 hours in which everybody is stirred up without a rest.
func test_raid_pace() -> void:
	for q in [[-30.0, 70, 80], [-80.0, 100, 120], [-20.0, 0, 0], [0.0, 0, 0], [19.0, 0, 0], [40.0, 0, 0]]:
		var s := sim(); s.level = 6; var came := []
		for i in 40 * 3600:
			@warning_ignore("integer_division")
			if i % 180 == 0: s.rep = [q[0], q[0], 0.0, 0.0]; s.parts.wrath.anger(i / 180 % 2, 20.0)   # as busy as a crew that never rests
			s.parts.wrath.party_t = 9.0; s._raid_second(); if s.raid: came.append([s.raid.house, i]); s.raid = {}
		ok(came.size() >= q[1] and came.size() <= q[2], "at %d: %d raids in 40 hours" % [q[0], came.size()]); var least: float = Data.BONDS.rest if q[0] < -60.0 else Data.WRATH.raid_rest
		ok(range(1, came.size()).all(func(i): return came[i][1] - came[i - 1][1] >= least - 1.0), "%d s between them" % least)
	var idle := sim(); idle.level = 6; idle.rep = [-100.0, -100.0, -30.0, -30.0]; for i in 40 * 3600: idle._raid_second()
	ok(idle.raid.is_empty(), "nobody comes to whoever does nothing")

## Nobody digs for hours and meets nobody: two raiders come for a load of somebody who has no rank yet, and a raid that is sent before rank 3 is a small one.
func test_first_raid() -> void:
	var q := calm_(1, 0); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; w.parties = 0; s.raids_won = 0; var h := digger_(s); ambush_(s, h)
	ok(s.level < 3 and h.chain != 0 and s.time < 120.0 and w.of_band(h.chain).size() == 2, "without a rank: %d of them after %.0f s" % [w.of_band(h.chain).size(), s.time]); fell_(s, h.chain); run(s, 0.2); s.level = 0; s.start_raid(0); s.raid.t = 0.5; run(s, 1.1); var count := w.of_band(s.raid.band).size(); ok(count == 2, "a raid of %d" % count)
	ok(Data.raid_size(0) > 1.0 and Data.raid_size(1) < Data.raid_size(2) and Data.raid_size(3) == 3.0, "they grow with your rank")

const AWAY := Vector2(700, 700)
## A crew at home by night, or one of whom nobody is there, and the raid of that house at the end of its warning. Pison is refused.
func siege_(clan: int, crew := 1, level := 8, home := true) -> Array:
	var q := calm_(crew, level); var s: Sim = q[0]; s.old_hub(); s.clock = 0.85; s.raid_t = 1e9; s.contract_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.fac.add("smelter", Vector2i(12, 14), 0); s.fac.add("turret", Vector2i(-16, 10), 0)
	for b: Factory.B in s.fac.all.values(): if b.kind == "hub": b.maxhp = 1e9; b.hp = 1e9   # so that no raid ends by it
	if not home: for p: Sim.P in s.players.values(): p.pos = s.terrain.at(AWAY)
	s.start_raid(clan); return q
func fight_(s: Sim) -> void: s.raid.t = 0.5; run(s, 1.1)
func hold_(s: Sim) -> void: for p: Sim.P in s.players.values(): p.hp = 100.0
func band_(s: Sim) -> Array: return s.parts.wrath.of_band(s.raid.get("band", 0))
func most_(s: Sim) -> int: return s.ents.values().filter(func(e): return e.kind == "enemy" or e.kind == "guard" and e.band).size()
class Kind_ extends Wrath:   ## the Pison are with you, whoever comes
	func ally_for(foe: int) -> int: return 2 if foe != 2 else 3

## Each house once with a full crew, alone, and with nobody at home.
func test_raid_styles() -> void:
	for clan in 4: for who in [[4, true], [1, true], [1, false]]:
		var what := "%s, %d%s" % [Raids.R.way[clan], who[0], "" if who[1] else ", nobody at home"]; var q := siege_(clan, who[0], 8, who[1]); var s: Sim = q[0]; var heard: Array = q[1]; var r: Raids = s.parts.raids
		var horn := told_(heard, "fx").any(func(x): return x[1][0] == "horn"); ok(horn == (clan == 0 or clan == 3), "%s: the horn at once: %s" % [what, horn]); ok(s.views.slow_state().raid.is_empty() == (clan == 1), "%s: known beforehand" % what); ok(told_(heard, "vote").size() == (who[0] if clan == 2 else 0), "%s: asked" % what)
		s.raid.t = 42.0; run(s, 1.1); if clan == 2: ok(told_(heard, "fx").any(func(x): return x[1][0] == "horn") and s.parts.votes.now() == null, "%s: refused, then the horn" % what)
		fight_(s); ok(s.raid.state == "fight" and s.views.slow_state().raid.state == "fight", "%s: they are here" % what); var l := band_(s); var men: Array = l.filter(func(e): return not Raids.thing(e)); var chief: Array = men.filter(func(e): return e.sub == "chief%d" % clan)
		ok(chief.size() == 1 and chief[0].id == s.raid.chief and men.size() > 3 and s.raid.n == men.size(), "%s: %d with one leader" % [what, men.size()]); var ways := {}; for e in men: ways[e.way] = ways.get(e.way, 0) + 1
		var far: Array = men.map(func(e): return e.pos.length()); print("  %s: %d raiders, ways %s, %.0f to %.0f m out" % [what, men.size(), ways, far.min(), far.max()])
		match clan:
			0:
				ok(ways.keys() == [1], what + ": all of them a wall"); var ahead: Array = men.filter(func(e): return e.sub == "duelist"); var others: Array = men.filter(func(e): return e.sub != "duelist"); ok(ahead.size() > 0 and others.size() > 0, what + ": some ahead")
			1:
				if not who[1]: ok(ways.keys() == [0] and far.min() > 150.0, what + ": they go for the base")
				else: ok(ways.has(2) and s.players.values().any(func(p): return men.all(func(e): return e.pos.distance_to(p.p2()) < 75.0)), what + ": around them"); ok(men.all(func(e): return s.building_at(e.pos) == null), what + ": in the open")
			2:
				ok(ways.get(3, 0) > 0, what + ": archers"); var covers: Array = l.filter(Raids.thing); ok(covers.size() in range(1, 6), "%s: %d shields" % [what, covers.size()])
				for i in 900: s.tick(); hold_(s); if band_(s).any(func(e): return e.way == 3 and e.state == "wind"): break
				var by: Array = band_(s).filter(func(e): return e.way == 3); covers = band_(s).filter(Raids.thing); var mid: Vector2 = by.reduce(func(a, e): return a + e.pos, Vector2.ZERO) / maxi(1, by.size()); var to := r._mark(mid)
				ok(covers.is_empty() or covers.all(func(e): return (e.pos - mid).dot(mid.direction_to(to)) > 0.0 and e.state == "walk" and e.cd > 0.0), what + ": shields between them and what they shoot at")
			3:
				ok(ways.keys() == [4], what + ": all of them after machines"); var at := {}; for e in men: at[roundi(e.pos.angle() / (TAU / 8.0))] = true
				ok(at.size() >= 3, "%s: from %d sides" % [what, at.size()])
		var out := 0; while s.raid and out < 4300: s.tick(); hold_(s); out += 1; if out == 200 or out == 500: for e in band_(s): s.fight.hurt_enemy(e, 1e9)
		ok(s.raid.is_empty() and s.count_ents("enemy") == 0 and s.raids_won == 2, "%s: over, and no shield is left behind: %s, %d, %d" % [what, s.raid, s.count_ents("enemy"), s.raids_won])

## The first is a plain lesson, whoever sends it: no toll, no night, no halo, no leader, no shield.
func test_raid_first() -> void:
	for clan in 4:
		var q := calm_(1, 6); var s: Sim = q[0]; s.raids_won = 0; s.clock = 0.4; s.start_raid(clan); ok(s.raid.t == 45.0 and s.views.slow_state().raid.house == clan and s.parts.votes.now() == null and told_(q[1], "fx").any(func(x): return x[1][0] == "horn"), "announced"); fight_(s)
		ok(s.raid.state == "fight" and band_(s).all(func(e): return e.way == 0 and not Data.ENEMIES[e.sub].shield and not Data.ENEMIES[e.sub].has("lead") and not Raids.thing(e)), "plain")
## The great raid of the last rank is announced and comes at once, and nobody buys it off.
func test_raid_great() -> void:
	var seen := {}
	for i in 24:
		var q := calm_(1, 15); var s: Sim = q[0]; s.clock = 0.4; s.rng.seed = i; s.credits = 1e12; s.great = true; s.raid_t = 1e9; run(s, 1.1); ok(not s.great and s.raid.state == "warn" and s.views.slow_state().raid.t <= 45.0 and s.parts.votes.now() == null, "%s: it comes" % s.raid); seen[s.raid.house] = true
		if i < 4: fight_(s); ok(s.raid.state == "fight" and band_(s).size() > 12 and s.raid.chief != 0, "%d of them" % band_(s).size())
	ok(seen.size() == 4, "of any house"); var t: Sim = calm_(1, 15)[0]; t.rep = [70.0, 10.0, -30.0, 5.0]; t.great = true; t.raid_t = 1e9; run(t, 1.1); ok(t.raid.house == 2, "and of the one who likes you least")

# ---------------------------------------------------------------- the toll
func test_raid_toll() -> void:
	var fresh := func(crew: int, money: float) -> Array: var setup := calm_(crew, 8); setup[0].raid_t = 1e9; run(setup[0], 1.2); setup[0].credits = money; setup[1].clear(); setup[0].start_raid(2); return setup
	var probe := calm_(1, 8)[0] as Sim; var cost: float = probe.parts.raids.price(); ok(cost >= probe.economy.gift_cost(), "never less than a gift: %.0f" % cost); probe.level = 12; ok(probe.parts.raids.price() > cost, "it grows with the rank")
	# paid
	var q: Array = fresh.call(3, cost * 3.0); var s: Sim = q[0]; var rep := s.rep.duplicate(); var vote: Array = told_(q[1], "vote"); ok(vote.size() == 3 and Data.fmt(cost) in vote[0][1][1] and vote[0][1][4], "everybody is asked: %s" % [vote[0][1]]); ok(s.raid.t == 105.0, "and sees how long it is")
	s.request(2, "vote", ["toll", 1]); run(s, 1.0); ok(s.raid.has("price"), "one no is no answer"); s.request(3, "vote", ["toll", 0]); s.request(1, "vote", ["toll", 0]); s.request(2, "vote", ["toll", 0]); run(s, 0.2)
	ok(s.credits == cost * 2.0 and s.raid.is_empty(), "two at once pay once: %.0f of %.0f" % [s.credits, cost * 3.0]); ok(s.rep == rep and s.raids_won == 1 and s.count_ents("enemy") == 0, "it changes nothing else"); ok(told_(q[1], "vote_end").back()[1][1] == 0 and not told_(q[1], "fx").any(func(x): return x[1][0] == "horn"), "settled, and no horn"); run(s, 120.0); ok(s.raid.is_empty() and s.credits <= cost * 2.0 + 1.0, "they are gone")
	# whoever paid leaves in the same breath
	q = fresh.call(2, cost); s = q[0]; s.request(2, "vote", ["toll", 0]); s.leave(2); run(s, 0.2); ok(s.raid.is_empty() and s.credits == 0.0, "paid is paid")
	# not paid: silence, and a crew that says no
	q = fresh.call(2, cost); s = q[0]; run(s, 59.0); ok(s.raid.has("price"), "they wait"); run(s, 3.0); ok(not s.raid.has("price") and s.raid.t <= 45.0 and s.raid.t > 40.0 and s.credits == cost and told_(q[1], "fx").any(func(x): return x[1][0] == "horn"), "silence is a no: %s" % s.raid); s.request(1, "vote", ["toll", 0]); run(s, 0.2); ok(s.credits == cost, "too late")
	q = fresh.call(2, cost); s = q[0]; s.request(1, "vote", ["toll", 1]); s.request(2, "vote", ["toll", 1]); run(s, 0.2); ok(not s.raid.has("price") and s.raid.t <= 45.0, "nobody waits for a crew that has said no"); run(s, 47.0); ok(s.raid.state == "fight", "and they come")
	# too poor, until something is sold
	q = fresh.call(2, cost - 1.0); s = q[0]; run(s, 0.2); ok(told_(q[1], "vote_left").size() == 2 and told_(q[1], "vote_left")[0][1][1] == [0], "nobody is offered what they cannot pay"); s.request(1, "vote", ["toll", 0]); run(s, 0.2); ok(s.raid.has("price") and s.credits == cost - 1.0, "too poor")
	s.credits += 1.0; run(s, 1.2); ok(told_(q[1], "vote_left").back()[1][1] == [], "now they can"); s.credits -= 1.0; s.request(1, "vote", ["toll", 0]); ok(s.credits == cost - 1.0 and told_(q[1], "toast").back()[1][0] == "Missing: 1 talent", "gone again between two looks"); s.credits += 1.0; s.request(1, "vote", ["toll", 0]); run(s, 0.2); ok(s.raid.is_empty() and s.credits == 0.0, "paid with the last")
	# nobody there, another question first, the day of rest, and the raid called off
	s = calm_(1, 8)[0]; s.players.clear(); s.start_raid(2); ok(not s.raid.has("price") and s.raid.t == 45.0, "nobody to ask")
	q = calm_(2, 8); s = q[0]; s.raid_t = 1e9; run(s, 1.2); s.credits = cost; s.parts.votes.ask("other", "?", ["X", "Y"], [1, 2], 30.0, func(_r, _v): pass); s.start_raid(2); run(s, 38.0); ok(s.raid.has("price") and s.raid.t > 95.0 and s.parts.votes.now().question.contains("Pison"), "their time begins when they are heard: %s" % s.raid); s.request(1, "vote", ["toll", 0]); run(s, 0.2); ok(s.raid.is_empty(), "paid")
	q = fresh.call(2, cost); s = q[0]; s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 60.0; run(s, 1.1); ok(s.raid.is_empty() and s.parts.votes.now() == null, "not on the day of rest")
	q = fresh.call(2, cost); s = q[0]; s.end_raid(false); ok(s.raid.is_empty() and s.parts.votes.of("toll") == null, "called off"); s.request(1, "vote", ["toll", 0]); run(s, 0.2); ok(s.credits == cost, "nothing to pay")

# ---------------------------------------------------------------- the ambush
## Nobody but the hare hears of it. By day they wait for the night, but not for ever, and nobody else sets out meanwhile.
func test_raid_ambush() -> void:
	var q := calm_(1, 6); var s: Sim = q[0]; var heard: Array = q[1]; var w: Wrath = s.parts.wrath; var r: Raids = s.parts.raids; s.clock = 0.40; s.rep[1] = -40.0; w.full_of[1] = 1000.0; s.raid_t = 0.0; heard.clear(); var came := -1.0; var others := 0; var low := 0; var first := -1.0; var t0 := s.time; var bad := fails
	while s.time - t0 < 900.0:
		s.tick(); hold_(s); w.full_of[0] = 1000.0 if r._wait else 0.0; w.party_t = 1e9; if s.raid and first < 0.0: first = s.time - t0
		if s.raid: others += int(s.raid.house != 1); low += int(s.views.slow_state().parts.get("raids", {}).has("low")); if s.raid.state == "fight": came = s.time - t0; break
		ok(s.views.slow_state().raid.is_empty(), "nothing is told"); if fails > bad: break
	ok(came > 0.0 and s.clock > Raids.R.night.x and s.clock < 0.90, "they come after dark: %.2f" % s.clock); ok(others == 0, "and nobody before them"); ok(low > 100 and low < 125, "lamps burn low for %d ticks" % low); ok(came - first > 55.0 and s.raid_t > 1700.0, "half an hour until the next: %.0f" % s.raid_t)
	ok(told_(heard, "toast").filter(func(x): return "struck first" in x[1][0]).size() == 1, "and with that it is war"); var loud := told_(heard, "warn"); ok(loud.size() == 1 and loud[0][1] == ["raid_sudden", [1]], "one word, when they are there: %s" % [loud]); ok(not told_(heard, "fx").any(func(x): return x[1][0] == "horn"), "no horn")
	ok(band_(s).all(func(e): return e.pos.distance_to(s.players[1].p2()) < 50.0 and e.pos.distance_to(s.players[1].p2()) > 20.0), "around the one they hunt")
	# they flee at dawn
	for e in band_(s): e.maxhp = 1e9; e.hp = 1e9
	s.clock = 0.2495; s.players[1].dead = 1e9; run(s, 3.0); ok(s.raid.state == "leave" and told_(heard, "toast").any(func(x): return "Day breaks" in x[1][0]), "the day breaks"); var at: Array = band_(s).map(func(e): return e.pos.length()); run(s, 10.0); var now_: Array = band_(s).map(func(e): return e.pos.length()); ok(now_.min() > at.min() + 30.0, "they run: %.0f, then %.0f m" % [at.min(), now_.min()]); run(s, 11.0); ok(s.raid.is_empty() and s.count_ents("enemy") == 0 and s.raids_won == 1, "and are gone")
	# days that do not end
	s = calm_(1, 6)[0]; s.clock = 0.4; s.rep[1] = -40.0; s.parts.wrath.full_of[1] = 1000.0; s.raid_t = 0.0; s.parts.wrath.party_t = 1e9; var late := 0.0; while s.raid.is_empty() and late < 2000.0: s.clock = 0.4; run(s, 1.0); hold_(s); late += 1.0
	ok(late > 1250.0 and late < 1270.0, "after %.0f s they come by day" % late); fight_(s); s.clock = 0.4; run(s, 30.0); hold_(s); ok(s.raid.state == "fight", "and then no dawn sends them away")
	# in the dark they set out at once, and the hare counts their steps
	s = calm_(1, 6)[0]; s.clock = 0.85; s.rep[1] = -40.0; s.parts.wrath.full_of[1] = 1000.0; s.raid_t = 0.0; run(s, 62.0); hold_(s); ok(s.raid.get("house", -1) == 1 and s.raid.state == "warn" and absf(s.parts.raids.unheard() - 60.0) < 1.5, "at once by night"); s.parts.raids.state()
	# rest and the flood
	s = calm_(1, 6)[0]; s.clock = 0.4; s.rep[1] = -40.0; s.parts.wrath.full_of[1] = 1000.0; s.raid_t = 0.0; run(s, 65.0); r = s.parts.raids; ok(r._wait.has("t"), "they wait"); var t: float = r._wait.t; s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 60.0; run(s, 5.0); ok(r._wait.t == t, "nobody waits on the day of rest"); s.parts.sabbath.phase = ""; s.start_raid(0); ok(r._wait.is_empty() and s.raid.house == 0, "whoever is sent now comes instead")
func test_raid_hare() -> void:
	var q := eden_(["A"]); var s: Sim = q[0]; var told: Array = q[1]; own_(s, 1, "hare", "Hop"); s.level = 6; s.raids_won = 3; s.clock = 0.4; s.rep[1] = -40.0; s.parts.wrath.full_of[1] = 1000.0; s.raid_t = 60.0; told.clear(); run(s, 70.0); var heard := func() -> Array: return told_(told, "toast").filter(func(x): return "pricks up" in x[1][0]).map(func(x): return x[1][0].get_slice("Raid in ", 1))
	ok(heard.call().is_empty() and s.parts.raids._wait.has("t"), "not while they wait: %s" % [heard.call()]); s.clock = 0.85; run(s, 3.0); ok(heard.call().size() == 1 and int(heard.call()[0]) in [59, 60], "a minute before: %s" % [heard.call()])
## Three who stand apart are hunted apart, and nobody rises out of a wall.
func test_raid_hunted() -> void:
	var q := siege_(1, 4, 12); var s: Sim = q[0]; var at := [Vector2(60, 0), Vector2(-60, 0), Vector2(0, 80), Vector2(2, 80)]; for i in 4: s.players[i + 1].pos = s.terrain.at(at[i])
	for x in range(-30, 31, 6): s.fac.add("crate", Vector2i(x, 50), 0)
	fight_(s); var near := {}; for e in band_(s): var l := at.map(func(p): return p.distance_to(e.pos)); near[l.find(l.min())] = true; ok(l.min() < 60.0 and s.building_at(e.pos) == null, "by one of them: %.0f" % l.min())
	ok(near.size() >= 3, "three are hunted: %s" % [near]); s.players[1].pos = s.terrain.at(AWAY); ok(s.parts.raids._prey().size() == 3, "not whoever is out"); s.players[2].dead = 5.0; ok(s.parts.raids._prey().size() == 2, "nor whoever has fallen")

# ---------------------------------------------------------------- the leader, friends, and how many
func test_raid_leader() -> void:
	for clan in 4:
		var q := siege_(clan, 1, 9); var s: Sim = q[0]; if clan == 2: s.raid.t = 42.0; run(s, 1.1)
		fight_(s); ok(band_(s).all(func(e): return e.heart == 1.0), "whole"); s.fight.hurt_enemy(s.ents[s.raid.chief], 1e9); run(s, 0.2); ok(band_(s).size() > 0 and band_(s).filter(func(e): return not Raids.thing(e)).all(func(e): return e.heart == 0.0), "house %d: they lose heart" % clan); ok(told_(q[1], "toast").filter(func(x): return "lose heart" in x[1][0]).size() == 1, "said once"); run(s, 1.0); ok(s.raid.state == "fight", "and fight on")
	var low := siege_(0, 1, 4)[0] as Sim; fight_(low); ok(not low.raid.has("chief") and band_(low).size() > 0, "none before rank 5")
	for h in 4: var d: Dictionary = Data.ENEMIES["chief%d" % h]; ok(d.lead and d.hp >= Data.ENEMIES.champion.hp, "%s is no weakling" % d.name)
func test_raid_allies() -> void:
	var q := siege_(0, 1, 13); var s: Sim = q[0]; s.add_part("wrath", Kind_.new()); fight_(s); var guards := func() -> Array: return s.ents.values().filter(func(e): return e.kind == "guard" and e.band != 0)
	for e in band_(s): e.maxhp = 1e5; e.hp = 1e5
	for i in 180: s.tick(); hold_(s)
	ok(guards.call().is_empty(), "not at once"); for i in 40: s.tick(); hold_(s)
	var l: Array = guards.call(); ok(l.size() == 4 and l.all(func(e): return e.house == 2 and e.home == 0 and e.band == s.raid.band), "%d of the Pison" % l.size()); ok(told_(q[1], "toast").any(func(x): return x[1][0] == "The House of Pison fights beside you"), "said")
	for i in 900: s.tick(); hold_(s); for e in guards.call(): e.hp = e.maxhp
	ok(guards.call().size() == 4 and band_(s).any(func(e): return e.hp < e.maxhp), "they strike"); for e in band_(s): s.fight.hurt_enemy(e, 1e9)
	run(s, 1.1); ok(s.raid.is_empty() and guards.call().size() == 4, "won, and they are still there"); run(s, 65.0); ok(guards.call().is_empty() and s.parts.raids._off.is_empty(), "then they go")
	# one who is struck down stays down, and whoever nobody loves is alone
	q = siege_(3, 1, 5); s = q[0]; fight_(s); run(s, 25.0); ok(guards.call().is_empty(), "nobody loves you")
	s = siege_(1, 2, 8)[0]; s.add_part("wrath", Kind_.new()); fight_(s); for i in 250: s.tick(); hold_(s)
	var t := again_(s); ok(s.count_ents("guard") > 0 and t.count_ents("guard") == 0, "friends are not saved"); ok(t.raid.state == "fight" and not t.raid.has("helped"), "but the raid is, and asks them once more"); t.join(1, "A"); run(t, 1.1); ok(t.raid.has("helped"), "asked")
## Raiders, shields and friends together: never more than the messages hold. A raid finds room or waits.
func test_raid_most() -> void:
	for clan in 4:
		var q := siege_(clan, 8, 15); var s: Sim = q[0]; s.crew = 2; s.add_part("wrath", Kind_.new()); if clan == 2: s.raid.t = 42.0; run(s, 1.1)
		s.raid.budget = 140.0; fight_(s); var most := most_(s); var help := false; ok(most == Data.WRATH.awake, "%s: %d at first" % [Raids.R.way[clan], most]); if clan == 2: ok(band_(s).filter(Raids.thing).size() > 2, "with their shields")
		for i in 600: s.tick(); hold_(s); most = maxi(most, most_(s)); help = help or s.ents.values().any(func(e): return e.kind == "guard" and e.band); if i == 150: for e in band_(s).slice(0, 12): s.fight.hurt_enemy(e, 1e9)
		ok(most <= Data.WRATH.awake, "%s: %d at most" % [Raids.R.way[clan], most]); ok(help, "with friends among them: %s" % s.raid); ok(band_(s).all(func(e): return Raids.thing(e) or e.way == Raids.way(s.raid.style, e.sub)), "the second band fights like the first")
	var c := siege_(0, 1, 8); var t: Sim = c[0]; var id: int = t.parts.wrath.muster("hold", 3, Vector2(0, 700), 500.0, {only = "raider"}); fight_(t); run(t, 2.0); ok(t.raid.state == "warn", "it waits for room"); fell_(t, id); run(t, 1.1); ok(t.raid.state == "fight", "and comes")
## Blows and eyes break a shield. It is nobody: nothing is won by it, and nothing hangs on it.
func test_raid_covers() -> void:
	var q := siege_(2, 1, 8); var s: Sim = q[0]; s.raid.t = 42.0; run(s, 1.1); fight_(s); var l := band_(s).filter(Raids.thing); var count: int = s.raid.n; var money := s.credits; var kills: int = s.stats.get("kills", 0); s.fight.hurt_enemy(l[0], 1e9, 1); run(s, 1.0); ok(s.raid.n == count and s.credits == money and s.stats.get("kills", 0) == kills, "a broken shield is no raider")
	for e in band_(s): if not Raids.thing(e) and Data.ENEMIES[e.sub].range > 6.0: s.fight.hurt_enemy(e, 1e9)
	var at: Array = band_(s).filter(Raids.thing).map(func(e): return e.pos); run(s, 3.0); ok(band_(s).filter(Raids.thing).map(func(e): return e.pos) == at, "nobody pushes them"); for e in band_(s): if not Raids.thing(e): s.fight.hurt_enemy(e, 1e9)
	run(s, 1.1); if s.raid: for e in band_(s): if not Raids.thing(e): s.fight.hurt_enemy(e, 1e9)
	run(s, 1.1); ok(s.raid.is_empty() and s.raids_won == 2 and s.count_ents("enemy") == 0, "won with shields still standing: %s" % s.raid)
## Saved and opened again in every state: it goes on, and who waits for the night still does.
func test_raid_save() -> void:
	for clan in 4: for when in ["warn", "fight"]:
		var world: Sim = siege_(clan)[0]; if when == "fight": world.raid.t = 42.0; run(world, 1.1); fight_(world); run(world, 5.0)
		ok(world.raid.state == when, when); var setup := again_(world); setup.raid_t = 1e9; ok(setup.raid == world.raid.merged({more = false}) and setup.count_ents("enemy") == world.count_ents("enemy"), "%s in %s: as it was" % [Raids.R.way[clan], when]); setup.join(1, "A"); run(setup, 3.0); ok(setup.raid.get("state") == when and setup.raid.style == world.raid.style and setup.raids_won == 1, "and goes on"); ok((setup.parts.votes.now() != null) == (world.parts.votes.now() != null), "a toll is asked for again"); setup.parts.raids.end(false); ok(setup.raid.is_empty() and setup.count_ents("enemy") == 0, "and ends"); setup.start_raid(clan); ok(not setup.raid.is_empty(), "and the next can come")
	var s: Sim = calm_(1, 6)[0]; s.clock = 0.4; s.rep[1] = -40.0; s.parts.wrath.full_of[1] = 1000.0; s.raid_t = 0.0; run(s, 65.0); var w: Dictionary = s.parts.raids._wait; var t := again_(s); ok(w.has("t") and t.parts.raids._wait == w, "the wait is kept: %s" % w); t.join(1, "A"); t.clock = 0.85; run(t, 1.1); ok(t.raid.get("house", -1) == 1, "and ends")
	t = again_(s); t.join(1, "A"); ok(t.parts.raids._wait.has("t"), "waits"); t.rep[1] = 0.0; run(t, 1.1); t.clock = 0.85; run(t, 3.0); ok(t.parts.raids._wait.is_empty() and t.raid.is_empty(), "whoever wins them over by nightfall is left alone")
	for bad in [{wait = 3}, {wait = {}}, {wait = {house = 9}}, {wait = {house = "x", t = 1.0}}, {wait = {house = 1, t = NAN, scale = -3, share = "y"}}]: t.parts.raids.take(bad); var x: Dictionary = t.parts.raids._wait; ok(x.is_empty() or x.house == 1 and x.t == Raids.R.wait and x.scale == 0.1 and x.share == 1.0, "%s: %s" % [bad, x])
