extends "res://tests/fights.gd"
## How each house attacks a base, its leader, its toll, and the friends who come to help. tests/diggings.gd follows it in the chain.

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
		var horn := told_(heard, "fx").any(func(x): return x[1][0] == "horn"); ok(horn == (clan == 0 or clan == 3), "%s: the horn at once: %s" % [what, horn]); ok(s.slow_state().raid.is_empty() == (clan == 1), "%s: known beforehand" % what); ok(told_(heard, "vote").size() == (who[0] if clan == 2 else 0), "%s: asked" % what)
		s.raid.t = 42.0; run(s, 1.1); if clan == 2: ok(told_(heard, "fx").any(func(x): return x[1][0] == "horn") and s.parts.votes.now() == null, "%s: refused, then the horn" % what)
		fight_(s); ok(s.raid.state == "fight" and s.slow_state().raid.state == "fight", "%s: they are here" % what); var l := band_(s); var men: Array = l.filter(func(e): return not Raids.thing(e)); var chief: Array = men.filter(func(e): return e.sub == "chief%d" % clan)
		ok(chief.size() == 1 and chief[0].id == s.raid.chief and men.size() > 3 and s.raid.n == men.size(), "%s: %d with one leader" % [what, men.size()]); var ways := {}; for e in men: ways[e.way] = ways.get(e.way, 0) + 1
		var far: Array = men.map(func(e): return e.pos.length()); print("  %s: %d raiders, ways %s, %.0f to %.0f m out" % [what, men.size(), ways, far.min(), far.max()])
		match clan:
			0:
				ok(ways.keys() == [1], what + ": all of them a wall"); var ahead: Array = men.filter(func(e): return e.sub == "duelist"); var others: Array = men.filter(func(e): return e.sub != "duelist"); ok(ahead.size() > 0 and others.size() > 0, what + ": some ahead")
			1:
				if not who[1]: ok(ways.keys() == [0] and far.min() > 150.0, what + ": they go for the base")
				else: ok(ways.has(2) and s.players.values().any(func(p): return men.all(func(e): return e.pos.distance_to(p.p2()) < 75.0)), what + ": around them"); ok(men.all(func(e): return s._tile(e.pos) == null), what + ": in the open")
			2:
				ok(ways.get(3, 0) > 0, what + ": archers"); var covers: Array = l.filter(Raids.thing); ok(covers.size() in range(1, 6), "%s: %d shields" % [what, covers.size()])
				for i in 900: s.tick(); hold_(s); if band_(s).any(func(e): return e.way == 3 and e.state == "wind"): break
				var by: Array = band_(s).filter(func(e): return e.way == 3); covers = band_(s).filter(Raids.thing); var mid: Vector2 = by.reduce(func(a, e): return a + e.pos, Vector2.ZERO) / maxi(1, by.size()); var to := r._mark(mid)
				ok(covers.is_empty() or covers.all(func(e): return (e.pos - mid).dot(mid.direction_to(to)) > 0.0 and e.state == "walk" and e.cd > 0.0), what + ": shields between them and what they shoot at")
			3:
				ok(ways.keys() == [4], what + ": all of them after machines"); var at := {}; for e in men: at[roundi(e.pos.angle() / (TAU / 8.0))] = true
				ok(at.size() >= 3, "%s: from %d sides" % [what, at.size()])
		var out := 0; while s.raid and out < 4300: s.tick(); hold_(s); out += 1; if out == 200 or out == 500: for e in band_(s): s.hurt_enemy(e, 1e9)
		ok(s.raid.is_empty() and s.count_ents("enemy") == 0 and s.raids_won == 2, "%s: over, and no shield is left behind: %s, %d, %d" % [what, s.raid, s.count_ents("enemy"), s.raids_won])

## The first is a plain lesson, whoever sends it: no toll, no night, no halo, no leader, no shield.
func test_raid_first() -> void:
	for clan in 4:
		var q := calm_(1, 6); var s: Sim = q[0]; s.raids_won = 0; s.clock = 0.4; s.start_raid(clan); ok(s.raid.t == 45.0 and s.slow_state().raid.house == clan and s.parts.votes.now() == null and told_(q[1], "fx").any(func(x): return x[1][0] == "horn"), "announced"); fight_(s)
		ok(s.raid.state == "fight" and band_(s).all(func(e): return e.way == 0 and not Data.ENEMIES[e.sub].shield and not Data.ENEMIES[e.sub].has("lead") and not Raids.thing(e)), "plain")
## The great raid of the last rank is announced and comes at once, and nobody buys it off.
func test_raid_great() -> void:
	var seen := {}
	for i in 24:
		var q := calm_(1, 15); var s: Sim = q[0]; s.clock = 0.4; s.rng.seed = i; s.credits = 1e12; s.great = true; s.raid_t = 1e9; run(s, 1.1); ok(not s.great and s.raid.state == "warn" and s.slow_state().raid.t <= 45.0 and s.parts.votes.now() == null, "%s: it comes" % s.raid); seen[s.raid.house] = true
		if i < 4: fight_(s); ok(s.raid.state == "fight" and band_(s).size() > 12 and s.raid.chief != 0, "%d of them" % band_(s).size())
	ok(seen.size() == 4, "of any house"); var t: Sim = calm_(1, 15)[0]; t.rep = [70.0, 10.0, -30.0, 5.0]; t.great = true; t.raid_t = 1e9; run(t, 1.1); ok(t.raid.house == 2, "and of the one who likes you least")

# ---------------------------------------------------------------- the toll
func test_raid_toll() -> void:
	var fresh := func(crew: int, money: float) -> Array: var setup := calm_(crew, 8); setup[0].raid_t = 1e9; run(setup[0], 1.2); setup[0].credits = money; setup[1].clear(); setup[0].start_raid(2); return setup
	var probe := calm_(1, 8)[0] as Sim; var cost: float = probe.parts.raids.price(); ok(cost >= probe.gift_cost(), "never less than a gift: %.0f" % cost); probe.level = 12; ok(probe.parts.raids.price() > cost, "it grows with the rank")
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
	q = fresh.call(2, cost); s = q[0]; s._end_raid(false); ok(s.raid.is_empty() and s.parts.votes.of("toll") == null, "called off"); s.request(1, "vote", ["toll", 0]); run(s, 0.2); ok(s.credits == cost, "nothing to pay")

# ---------------------------------------------------------------- the ambush
## Nobody but the hare hears of it. By day they wait for the night, but not for ever, and nobody else sets out meanwhile.
func test_raid_ambush() -> void:
	var q := calm_(1, 6); var s: Sim = q[0]; var heard: Array = q[1]; var w: Wrath = s.parts.wrath; var r: Raids = s.parts.raids; s.clock = 0.40; s.rep[1] = -40.0; w.full_of[1] = 1000.0; s.raid_t = 0.0; heard.clear(); var came := -1.0; var others := 0; var low := 0; var first := -1.0; var t0 := s.time; var bad := fails
	while s.time - t0 < 900.0:
		s.tick(); hold_(s); w.full_of[0] = 1000.0 if r._wait else 0.0; w.party_t = 1e9; if s.raid and first < 0.0: first = s.time - t0
		if s.raid: others += int(s.raid.house != 1); low += int(s.slow_state().parts.get("raids", {}).has("low")); if s.raid.state == "fight": came = s.time - t0; break
		ok(s.slow_state().raid.is_empty(), "nothing is told"); if fails > bad: break
	ok(came > 0.0 and s.clock > Raids.R.night.x and s.clock < 0.90, "they come after dark: %.2f" % s.clock); ok(others == 0, "and nobody before them"); ok(low > 100 and low < 125, "lamps burn low for %d ticks" % low); ok(came - first > 55.0 and s.raid_t > 1700.0, "half an hour until the next: %.0f" % s.raid_t)
	ok(told_(heard, "toast").filter(func(x): return "struck first" in x[1][0]).size() == 1, "and with that it is war"); var loud := told_(heard, "toast").filter(func(x): return "Gihon" in x[1][0] and not "struck first" in x[1][0]); ok(loud.size() == 1 and loud[0][1][1] == "raid" and loud[0][0] == "toast", "one word, when they are there: %s" % [loud]); ok(not told_(heard, "fx").any(func(x): return x[1][0] == "horn"), "no horn")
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
	fight_(s); var near := {}; for e in band_(s): var l := at.map(func(p): return p.distance_to(e.pos)); near[l.find(l.min())] = true; ok(l.min() < 60.0 and s._tile(e.pos) == null, "by one of them: %.0f" % l.min())
	ok(near.size() >= 3, "three are hunted: %s" % [near]); s.players[1].pos = s.terrain.at(AWAY); ok(s.parts.raids._prey().size() == 3, "not whoever is out"); s.players[2].dead = 5.0; ok(s.parts.raids._prey().size() == 2, "nor whoever has fallen")

# ---------------------------------------------------------------- the leader, friends, and how many
func test_raid_leader() -> void:
	for clan in 4:
		var q := siege_(clan, 1, 9); var s: Sim = q[0]; if clan == 2: s.raid.t = 42.0; run(s, 1.1)
		fight_(s); ok(band_(s).all(func(e): return e.heart == 1.0), "whole"); s.hurt_enemy(s.ents[s.raid.chief], 1e9); run(s, 0.2); ok(band_(s).size() > 0 and band_(s).filter(func(e): return not Raids.thing(e)).all(func(e): return e.heart == 0.0), "house %d: they lose heart" % clan); ok(told_(q[1], "toast").filter(func(x): return "lose heart" in x[1][0]).size() == 1, "said once"); run(s, 1.0); ok(s.raid.state == "fight", "and fight on")
	var low := siege_(0, 1, 4)[0] as Sim; fight_(low); ok(not low.raid.has("chief") and band_(low).size() > 0, "none before rank 5")
	for h in 4: var d: Dictionary = Data.ENEMIES["chief%d" % h]; ok(d.lead and d.hp >= Data.ENEMIES.champion.hp, "%s is no weakling" % d.name)
func test_raid_allies() -> void:
	var q := siege_(0, 1, 13); var s: Sim = q[0]; s.add_part("wrath", Kind_.new()); fight_(s); var guards := func() -> Array: return s.ents.values().filter(func(e): return e.kind == "guard" and e.band != 0)
	for e in band_(s): e.maxhp = 1e5; e.hp = 1e5
	for i in 180: s.tick(); hold_(s)
	ok(guards.call().is_empty(), "not at once"); for i in 40: s.tick(); hold_(s)
	var l: Array = guards.call(); ok(l.size() == 4 and l.all(func(e): return e.house == 2 and e.home == 0 and e.band == s.raid.band), "%d of the Pison" % l.size()); ok(told_(q[1], "toast").any(func(x): return x[1][0] == "The House of Pison fights beside you"), "said")
	for i in 900: s.tick(); hold_(s); for e in guards.call(): e.hp = e.maxhp
	ok(guards.call().size() == 4 and band_(s).any(func(e): return e.hp < e.maxhp), "they strike"); for e in band_(s): s.hurt_enemy(e, 1e9)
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
		for i in 600: s.tick(); hold_(s); most = maxi(most, most_(s)); help = help or s.ents.values().any(func(e): return e.kind == "guard" and e.band); if i == 150: for e in band_(s).slice(0, 12): s.hurt_enemy(e, 1e9)
		ok(most <= Data.WRATH.awake, "%s: %d at most" % [Raids.R.way[clan], most]); ok(help, "with friends among them: %s" % s.raid); ok(band_(s).all(func(e): return Raids.thing(e) or e.way == Raids.way(s.raid.style, e.sub)), "the second band fights like the first")
	var c := siege_(0, 1, 8); var t: Sim = c[0]; var id: int = t.parts.wrath.muster("hold", 3, Vector2(0, 700), 500.0, {only = "raider"}); fight_(t); run(t, 2.0); ok(t.raid.state == "warn", "it waits for room"); fell_(t, id); run(t, 1.1); ok(t.raid.state == "fight", "and comes")
## Blows and eyes break a shield. It is nobody: nothing is won by it, and nothing hangs on it.
func test_raid_covers() -> void:
	var q := siege_(2, 1, 8); var s: Sim = q[0]; s.raid.t = 42.0; run(s, 1.1); fight_(s); var l := band_(s).filter(Raids.thing); var count: int = s.raid.n; var money := s.credits; var kills: int = s.stats.get("kills", 0); s.hurt_enemy(l[0], 1e9, 1); run(s, 1.0); ok(s.raid.n == count and s.credits == money and s.stats.get("kills", 0) == kills, "a broken shield is no raider")
	for e in band_(s): if not Raids.thing(e) and Data.ENEMIES[e.sub].range > 6.0: s.hurt_enemy(e, 1e9)
	var at: Array = band_(s).filter(Raids.thing).map(func(e): return e.pos); run(s, 3.0); ok(band_(s).filter(Raids.thing).map(func(e): return e.pos) == at, "nobody pushes them"); for e in band_(s): if not Raids.thing(e): s.hurt_enemy(e, 1e9)
	run(s, 1.1); if s.raid: for e in band_(s): if not Raids.thing(e): s.hurt_enemy(e, 1e9)
	run(s, 1.1); ok(s.raid.is_empty() and s.raids_won == 2 and s.count_ents("enemy") == 0, "won with shields still standing: %s" % s.raid)
## Saved and opened again in every state: it goes on, and who waits for the night still does.
func test_raid_save() -> void:
	for clan in 4: for when in ["warn", "fight"]:
		var world: Sim = siege_(clan)[0]; if when == "fight": world.raid.t = 42.0; run(world, 1.1); fight_(world); run(world, 5.0)
		ok(world.raid.state == when, when); var setup := again_(world); setup.raid_t = 1e9; ok(setup.raid == world.raid.merged({more = false}) and setup.count_ents("enemy") == world.count_ents("enemy"), "%s in %s: as it was" % [Raids.R.way[clan], when]); setup.join(1, "A"); run(setup, 3.0); ok(setup.raid.get("state") == when and setup.raid.style == world.raid.style and setup.raids_won == 1, "and goes on"); ok((setup.parts.votes.now() != null) == (world.parts.votes.now() != null), "a toll is asked for again"); setup.parts.raids.end(false); ok(setup.raid.is_empty() and setup.count_ents("enemy") == 0, "and ends"); setup.start_raid(clan); ok(not setup.raid.is_empty(), "and the next can come")
	var s: Sim = calm_(1, 6)[0]; s.clock = 0.4; s.rep[1] = -40.0; s.parts.wrath.full_of[1] = 1000.0; s.raid_t = 0.0; run(s, 65.0); var w: Dictionary = s.parts.raids._wait; var t := again_(s); ok(w.has("t") and t.parts.raids._wait == w, "the wait is kept: %s" % w); t.join(1, "A"); t.clock = 0.85; run(t, 1.1); ok(t.raid.get("house", -1) == 1, "and ends")
	t = again_(s); t.join(1, "A"); ok(t.parts.raids._wait.has("t"), "waits"); t.rep[1] = 0.0; run(t, 1.1); t.clock = 0.85; run(t, 3.0); ok(t.parts.raids._wait.is_empty() and t.raid.is_empty(), "whoever wins them over by nightfall is left alone")
	for bad in [{wait = 3}, {wait = {}}, {wait = {house = 9}}, {wait = {house = "x", t = 1.0}}, {wait = {house = 1, t = NAN, scale = -3, share = "y"}}]: t.parts.raids.take(bad); var x: Dictionary = t.parts.raids._wait; ok(x.is_empty() or x.house == 1 and x.t == Raids.R.wait and x.scale == 0.1 and x.share == 1.0, "%s: %s" % [bad, x])
