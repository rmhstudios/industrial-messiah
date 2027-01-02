extends "res://tests/rules_spec.gd"
## How the houses think of the crew and what comes of it.

# ---------------------------------------------------------------- wrath
func cross_(heard: Array) -> Array: return told_(heard, "toast").filter(func(q): return q[1][1] == "bad").map(func(q): return q[1][0])

func test_wrath_decisions() -> void:
	var W := Data.WRATH; var q := calm_(); var s: Sim = q[0]; var w: Wrath = s.parts.wrath
	for i in Data.ERGS.size(): ok(w.house_at(Data.erg_center(i)) == i % 4, "field %d" % i)
	ok(w.house_at(Data.erg_center(1) * 1.4) in range(4) and w.house_at(Vector2.ZERO) in range(4), "and between them")
	# what moved, by how much, and whom it stirred up. `other`: what the rival has of it
	var did := func(what: String, clan: int, count: float, stir: float, other := 0.0) -> void:
		ok(range(4).all(func(i): return s.rep[i] == (count if i == clan else other if i == (clan + 2) % 4 else 0.0)), "%s: %s" % [what, s.rep]); ok(range(4).all(func(i): return absf(w.full_of[i] - (stir if i == clan else W.filled if other and i == (clan + 2) % 4 else 0.0)) < 0.01), "%s stirs up: %s" % [what, w.full_of])
		s.rep = [0.0, 0.0, 0.0, 0.0]; w.full_of = [0.0, 0.0, 0.0, 0.0]; w.grown = [0.0, 0.0, 0.0, 0.0]; w.demands = [{}, {}, {}, {}]
	var B := Data.BONDS
	# a load by hand, however often they stop and go on
	s.claims.fill(true); s.spice.set_claims(s.claims)
	for field in [0, 1]:
		var h := digger_(s, field); run(s, 2.0); h.dig = false; run(s, 1.0); h.dig = true; run(s, 2.0); ok(h.hopper > 1.0, "digs"); did.call("a load", field, B.dig, W.dig)
		h.pos = Vector2(-10, 30); h.dig = false; h.wroth = false; h.pos = SpiceField.center(s.spice.seek(Data.erg_center(field), [])); h.dig = true; run(s, 0.5); did.call("the next load", field, B.dig, W.dig); s.ents.erase(h.id); s.players[1].vehicle = 0; s.players[1].pos = s.terrain.at(Vector2(0, 24))
	# a giant, once for where it stands
	var g := s.spawn("harvester", SpiceField.center(s.spice.seek(Data.erg_center(2), [])), "leviathan"); g.maxhp = 1e4; g.hp = 1e4; g.quiet = 1e9; g.dig = true; run(s, 4.0); did.call("a giant", 2, B.giant, W.giant); run(s, 2.0); did.call("which stays", 2, 0.0, 0.0); s.ents.erase(g.id)
	# what autopilots bring home: a crowd of them stirs up no more than two in a minute, and costs one point in ten minutes, over all houses
	var a := s.spawn("harvester", Vector2(0, 40)); a.auto = true; a.dug = Data.erg_center(1); w.brought(a); did.call("a load by itself", 1, B.load, W.load); for i in 9: w.brought(a)
	did.call("many", 1, 0.0, W.load); a.dug = Data.erg_center(2); for i in 60: w.second()
	for i in 9: w.brought(a)
	did.call("a minute later", 2, 0.0, W.load * 2.0); for i in 541: w.second()
	for i in 9: w.brought(a)
	did.call("ten minutes later", 2, B.load, W.load * 2.0); a.wroth = true; w.brought(a); did.call("what was dug by hand", 2, 0.0, 0.0); s.ents.erase(a.id)
	s.credits = 1e9; s.level = 16; s.claims.fill(false); s.request(1, "charter", [2]); did.call("a charter", 2, B.charter, W.charter); s.request(1, "charter", [2]); did.call("signed twice", 2, 0.0, 0.0); s.level = 5
	# a lost harvester, however often the cable is let go
	run(s, 1.0); var lost: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "wreck" and e.home == 1)[0]; var t := s.spawn("harvester", lost.pos + Vector2(12, 0)); t.maxhp = 600.0; t.hp = 600.0; s.players[1].pos = s.terrain.at(lost.pos + Vector2(4, 0))
	s.request(1, "tow", [lost.id]); did.call("a lost one", w.house_at(lost.pos), B.wreck, W.wreck); s.request(1, "tow", [lost.id]); s.request(1, "tow", [lost.id]); did.call("hooked again", 0, 0.0, 0.0)
	# bargains
	for i in 4: w.filled(i); did.call("filled", i, B.filled, 0.0, B.rival); w.failed(i); did.call("a word broken", i, B.failed, W.failed); s.parts.war.take({at = [i]}); w.stronghold(i, Vector2.ZERO); did.call("a stronghold", i, B.stronghold, W.stronghold)
	s.contracts = [{house = 1, item = "plate", n = 5, pay = 5.0, left = 0.5, on = true}, {house = 2, item = "plate", n = 5, pay = 5.0, left = 0.5, on = false}]; s.deals.second(); did.call("time ran out", 1, B.failed, W.failed)
	s.storage.plate = 5; s.credits = 0.0; s.contracts = [{house = 3, item = "plate", n = 5, pay = 5.0, left = 9.0, on = true}]; for i in 2: s.request(1, "deliver", [0])
	did.call("delivered", 3, B.filled, 0.0, B.rival); ok(s.credits == 5.0, "paid once")
	s.credits = 1e9; w.full_of[3] = 40.0; w.grown[3] = 5.0; s.request(1, "gift", [3]); ok(absf(w.full_of[3] - 15.0) < 0.01 and w.grown[3] == -20.0, "a gift soothes: %s %s" % [w.full_of, w.grown]); w.full_of[3] = 0.0; did.call("a gift", 3, B.gift, 0.0, B.rival); s.request(1, "gift", [3]); s.request(1, "gift", [3]); ok(w.full_of[3] == 0.0 and w.grown[3] == -W.gift, "to nothing at the most")
## Who is a friend is not stirred up. A level is told when it changes, with the reason, and only then.
func test_wrath_levels() -> void:
	for q in [[-100, "sworn"], [-61, "sworn"], [-60, "hostile"], [-21, "hostile"], [-20, "neutral"], [0, "neutral"], [19, "neutral"], [20, "friend"], [59, "friend"], [60, "ally"], [100, "ally"]]: ok(Wrath.bond(q[0]) == q[1], "%d: %s" % [q[0], Wrath.bond(q[0])])
	var c := calm_(); var s: Sim = c[0]; var heard: Array = c[1]; var w: Wrath = s.parts.wrath; var told := func() -> Array: var l := told_(heard, "toast").map(func(x): return [x[1][0], x[1][1]]); heard.clear(); return l
	w.filled(0); ok(told.call().is_empty() and w.last[0] == ["filled", 10] and w.last[2] == ["rival", int(Data.BONDS.rival)], "no word at every point, but it is known: %s" % [w.last]); w.filled(0); ok(told.call() == [["House of Hiddekel is now a friend: a contract filled", "good"]], "a friend")
	w.failed(0); ok(told.call() == [["House of Hiddekel is now neutral: a contract failed", "bad"]], "no more"); s.rep[2] = -16.0; w.filled(0); ok(["House of Pison is now hostile: a favour to its rival", "bad"] in told.call(), "the rival")
	s.rep = [20.0, 0.0, 0.0, 0.0]; w.take({bonds = 1}); w.anger(0, 50.0); ok(w.full_of[0] == 0.0, "a friend forgives"); s.rep[0] = 19.0; w.anger(0, 50.0); ok(w.full_of[0] == 50.0, "others do not")
	s.rep = [20.0, 60.0, 0.0, -30.0]; ok([w.pays(0), w.pays(1), w.pays(2), w.pays(3)] == [Data.BONDS.pays.friend, Data.BONDS.pays.ally, 1.0, 1.0], "what they pay"); ok(w.might(3) == 1.0, "a hostile house"); s.rep[3] = -61.0; ok(w.might(3) == Data.BONDS.large, "a sworn enemy comes with more")
	ok([w.ally_for(0), w.ally_for(3), w.ally_for(1)] == [1, 1, -1], "who helps"); s.rep = [90.0, 60.0, 0.0, 0.0]; ok([w.ally_for(2), w.ally_for(3), w.ally_for(0)] == [0, 0, 1], "the best friend"); s.rep = [0.0, 0.0, 0.0, 0.0]; ok(w.ally_for(0) == -1, "nobody")
	s.rep = [100.0, 0.0, -100.0, 0.0]; w.filled(0); s.parts.war.take({at = [2]}); w.stronghold(2, Vector2.ZERO); ok(s.rep == [100.0, 0.0, -100.0, 0.0], "it ends there: %s" % [s.rep])
	# the first raid comes from whoever likes you least, though nobody is hostile, and after it they need a reason
	c = calm_(1, 3); s = c[0]; w = s.parts.wrath; s.rep = [100.0, 5.0, 0.0, 30.0]; w.grown_up(); ok(w.coming == 2, "house %d" % w.coming); s.rep[2] = 19.0; run(s, 242.0); ok(s.raid.get("house") == 2 and s.raid.budget > 0.0 and not w.lesson, "it comes"); s.end_raid(true); s.raid_t = 0.0; for h in 4: w.anger(h, 500.0)
	run(s, 90.0); ok(s.raid.is_empty() and w.coming < 0, "from neutral houses no more")
	# a gift before the horn turns them back
	s.rep = [0.0, 0.0, -21.0, 0.0]; run(s, 2.0); ok(w.coming == 2 and s.raid_t > 50.0, "a raid is due"); s.credits = 1e9; s.request(1, "gift", [2]); run(s, 90.0); ok(w.coming < 0 and s.raid.is_empty(), "and stays away")
## In whatever order things happen, two rivals never both stand above neutral, so nobody has more than two allies.
func test_wrath_rivals() -> void:
	var c := calm_(); var s: Sim = c[0]; var w: Wrath = s.parts.wrath; s.credits = 1e30; var die := RandomNumberGenerator.new(); die.seed = 5; var bad := 0; var allies := 0; var most := 0; ok(range(4).map(Wrath.rival) == [2, 3, 0, 1], "who is whose")
	for i in 6000:
		var h := die.randi() % 4 if die.randf() < 0.3 else die.randi() % 2 + 1
		match die.randi() % 9:
			0, 1, 2, 3: w.filled(h)
			4: w.dear.fill(0.0); w.gift(s.players[1], h)
			5: w.failed(h)
			6: w.move(h, die.randf_range(-100.0, 100.0), "told")
			7: w.captain(h)
			8: for k in 700: w._bonds_second()
		var count := s.rep.filter(func(x): return x >= Data.BONDS.levels.ally).size(); most = maxi(most, count); allies += int(count == 2); if count > 2 or range(2).any(func(k): return minf(s.rep[k], s.rep[k + 2]) >= Data.BONDS.levels.friend) or s.rep.any(func(x): return absf(x) > 100.0): bad += 1
	ok(bad == 0 and most == 2 and allies > 20, "%d times wrong, two allies %d times" % [bad, allies])
	s.rep = [30.0, 0.0, 10.0, 0.0]; w.truce.fill(0.0); for i in 3: w.filled(2)
	ok(s.rep[0] == 30.0 + 3.0 * Data.BONDS.rival and s.rep[2] >= 20.0, "whoever helps the rival loses the friend: %s" % [s.rep])
	s.rep = [80.0, 0.0, 15.0, 0.0]; w.filled(2); ok(s.rep == [80.0 + Data.BONDS.rival, 0.0, 19.0, 0.0], "neutral at most: %s" % [s.rep])
## No parties and no raids from friends, parties alone from neutral houses, both from hostile ones.
func test_wrath_friends() -> void:
	for q in [[60.0, false, false], [20.0, false, false], [19.0, true, false], [-20.0, true, false], [-21.0, true, true], [-61.0, true, true]]:
		var setup := calm_(1, 6); var world: Sim = setup[0]; var angry: Wrath = world.parts.wrath; var h := digger_(world); world.rep[0] = q[0]; var party := false; var raid := false
		for i in 400:
			h.hopper = 0.0; h.dig = true; h.hp = 600.0; world.players[1].hp = 100.0; angry.anger(0, 4.0); world.rep[0] = q[0]; run(world, 1.0); party = party or angry.fighting(); raid = raid or not world.raid.is_empty()
			for id: int in angry.bands.keys(): if angry.of_band(id): fell_(world, id)
		ok(party == q[1] and raid == q[2], "at %d: party %s, raid %s" % [q[0], party, raid])
	# they are on their way, and turn back for a gift
	var c := calm_(); var s: Sim = c[0]; var w: Wrath = s.parts.wrath; digger_(s); s.rep[0] = 8.0; while w.bands.is_empty() and s.time < 60.0: run(s, 0.5)
	ok(w.fighting(), "they set out"); s.credits = 1e9; s.request(1, "gift", [0]); run(s, 60.0); ok(w.bands.is_empty() and s.count_ents("enemy") == 0, "and never come")
## Each gift to a house doubles the next one there, which an hour of play takes back. The host has the last word.
func test_wrath_gifts() -> void:
	var c := calm_(2); var s: Sim = c[0]; var heard: Array = c[1]; var w: Wrath = s.parts.wrath; var one := s.economy.gift_cost(); var had := one * 3.0; s.credits = had; ok(w.price(1) == one and one > 0.0, "the first: %s" % one)
	for p in [1, 2]: s.request(p, "gift", [1])
	ok(s.credits == 0.0 and s.rep[1] == 30.0 and w.price(1) == one * 4.0, "two at once: %s paid, %s" % [had - s.credits, s.rep]); s.credits = one * 4.0 - 1.0; heard.clear(); s.request(1, "gift", [1]); ok(s.credits == one * 4.0 - 1.0 and s.rep[1] == 30.0 and told_(heard, "toast").size() == 1, "too dear")
	ok(w.price(0) == one, "to another house the first is a first"); for bad in [[], [4], [-1], ["1"], [1.0], [null], [1, 1], [NAN]]: s.credits = 1e30; s.request(1, "gift", bad); ok(s.credits == 1e30, "%s" % [bad])
	ok(w.state().gift == [0, 2, 0, 0], "told: %s" % [w.state()]); for i in 3600: w.second()
	ok(w.price(1) == one * 2.0, "an hour"); for i in 1800: w.second()
	ok(w.price(1) == one * 2.0, "and a half"); for i in 1800: w.second()
	ok(w.price(1) == one and not w.state().has("gift"), "two hours: %s" % w.price(1)); s.rep[1] = 100.0; s.credits = one; s.request(1, "gift", [1]); ok(s.credits == one, "nothing left to win")
	for crew in Data.CREWS.size(): for rank in [0, 5, 12, 16]: var t := Sim.new(3, crew); t.level = rank; ok(t.parts.wrath.price(0) == t.economy.gift_cost() and Wrath.price_at(rank, Data.CREWS[crew].cost, 0) == t.economy.gift_cost(), "crew %d, rank %d" % [crew, rank])
## Three hours after its captain fell in a war, and not a minute more for anything. Who strikes them while they keep the peace is treacherous.
func test_wrath_truce() -> void:
	var c := calm_(1, 6); var s: Sim = c[0]; var heard: Array = c[1]; var w: Wrath = s.parts.wrath; var W_: War = s.parts.war; var B := Data.BONDS; s.rep = [-90.0, 0.0, 0.0, 0.0]; W_.declare(0, "A"); for i in int(Data.WAR.arm): W_.second()
	w.full_of[0] = 500.0; heard.clear(); w.captain(0)
	ok(s.rep[0] == 0.0 and w.full_of[0] == 0.0 and not W_.at_war(0) and told_(heard, "toast").any(func(x): return "for 3 hours" in x[1][0]), "peace: %s" % [told_(heard, "toast")])
	w.move(0, -100.0, "told"); ok(s.rep[0] == -20.0, "neutral at the least: %s" % [s.rep]); for i in 4000: w.second()
	ok(w.truce[0] == B.truce - 4000.0 and w.state().truce == [6840, 0, 0, 0], "told: %s" % [w.state()])
	s.rep = [0.0, 100.0, 100.0, 100.0]; ok(w.angriest() != 0, "somebody else comes"); for i in 6799: w.second()
	ok(w.at_peace(0), "to the last second"); heard.clear(); w.second(); ok(not w.at_peace(0) and told_(heard, "toast").size() == 1, "over: %s" % [heard]); s.rep.fill(0.0); w.stronghold(0, Vector2.ZERO); w.stronghold(0, Vector2.ZERO); ok(s.rep[0] < -20.0 and w.full_of[0] > 0.0, "and all is as it was")
	s.rep.fill(0.0); W_.take({}); w.truce[3] = 500.0; w.full_of[3] = 0.0; w.captain(3); ok(w.truce[3] == 0.0 and s.rep[3] == -50.0 and W_.fair(3) and w.full_of[3] > 0.0, "felled again while they keep the peace: %s %s" % [s.rep, w.truce])
	# strongholds that are held
	w.held.fill(0); s.parts.war.take({at = [0, 1]}); w.truce.fill(0.0); s.rep.fill(-30.0); w.stronghold(1, Vector2.ZERO); w.stronghold(1, Vector2.ZERO); ok(absf(w.might(1) - 0.6) < 0.001 and w.might(0) == 1.0, "two broken: %.2f" % w.might(1)); s.start_raid(1); var less: float = s.raid.budget; s.raid = {}; s.start_raid(0); ok(absf(less / s.raid.budget - 0.6) < 0.001, "and so are their raids"); s.raid = {}
	w.regained(1); ok(absf(w.might(1) - 0.8) < 0.001, "one is theirs again"); for i in 3: w.regained(1)
	ok(w.might(1) == 1.0, "all of them"); for i in 9: w.stronghold(1, Vector2.ZERO)
	ok(w.might(1) > 0.1, "never none")
## Without a war a blow at works, a stronghold or a captain is treachery, and its price takes the place of the blow's own. In a war everybody pays the same.
func test_wrath_treachery() -> void:
	var B := Data.BONDS; var W := Data.WRATH; var D := Data.WAR; var c := calm_(1, 6); var s: Sim = c[0]; var heard: Array = c[1]; var w: Wrath = s.parts.wrath; var war: War = s.parts.war
	var fresh := func(rep: float) -> void: war.take({}); s.rep = [rep, 0.0, 0.0, 0.0]; w.full_of = [0.0, 0.0, 0.0, 0.0]; w.grown = [0.0, 0.0, 0.0, 0.0]; w.demands = [{}, {}, {}, {}]; w.truce.fill(0.0); heard.clear()
	var blows := {works = func() -> void: w.broke(0, "works", Vector2.ZERO), stronghold = func() -> void: w.broke(0, "stronghold", Vector2.ZERO), captain = func() -> void: w.captain(0)}
	for what: String in blows:
		var stirred: float = W.stronghold if what == "captain" else W[what]
		for rep: float in [100.0, B.levels.friend, 0.0, -30.0, -90.0]:
			# two of the others stand with them and are at war with you too, their rival is not
			var to := maxf(-100.0, minf(rep + D.treachery, D.worst[Wrath.bond(rep)]))
			fresh.call(rep); blows[what].call(); ok(s.rep == [to, D.declared, D.others, D.declared] and w.last[0] == ["treachery", roundi(to - rep)], "%s at %d: %s %s" % [what, rep, s.rep, w.last[0]])
			ok(war.fair(0) and w.truce[0] == 0.0 and w.full_of == [stirred, 0.0, 0.0, 0.0], "%s at %d, war and no peace: %s" % [what, rep, w.full_of])
			ok(told_(heard, "toast").filter(func(x): return x[1][0].begins_with("Treachery")).size() == 1, "%s at %d, heard once: %s" % [what, rep, told_(heard, "toast")])
			# the war is on with it: the next blow has its own price, and there is no second treachery
			if what != "captain": var had: float = s.rep[0]; heard.clear(); blows[what].call(); ok(s.rep == [maxf(-100.0, had + B[what]), D.declared, D.others, D.declared] and not told_(heard, "toast").any(func(x): return x[1][0].begins_with("Treachery")), "%s again: %s" % [what, s.rep])
		# in a declared war a friend's blow costs what anybody's does
		for rep: float in [100.0, B.levels.friend, -90.0]:
			fresh.call(rep); war.declare(0, "A"); war.second(); for i in D.arm: war.second()
			var had: float = s.rep[0]; heard.clear(); blows[what].call()
			if what == "captain": ok(s.rep[0] == 0.0 and w.truce[0] == B.truce and not war.at_war(0), "a captain from %d: %s %s" % [rep, s.rep, w.truce])
			else: ok(s.rep[0] == maxf(-100.0, had + B[what]) and w.full_of[0] == W[what] and w.demands[0].what == what, "%s in a war from %d: %s %s" % [what, rep, s.rep, w.full_of])
		fresh.call(B.levels.friend); w.truce[0] = 100.0; blows[what].call(); ok(w.truce[0] == 0.0 and s.rep[0] == D.worst.friend and war.fair(0), "%s in a truce: %s %s" % [what, s.rep, w.truce])
	fresh.call(100.0); w.stronghold(0, Vector2.ZERO); ok(s.rep[0] == D.worst.ally and w.held[0] > 0, "by the way of the keeps: %s" % [s.rep])
	# an ally no more, and stirred up: they send a party
	digger_(s); w.party_t = 0.0; s.raid_t = 60.0; w.grown[0] = W.step; w.anger(0, W.step, {what = "works", at = Data.erg_center(0)}); run(s, 5.0); ok(not w.bands.is_empty(), "they come: %s %s" % [s.rep, w.grown])
## What was done is forgotten as its reason fades, the good like the ill.
func test_wrath_heals() -> void:
	var s: Sim = calm_()[0]; var w: Wrath = s.parts.wrath; var o: Opinions = s.parts.opinions; o.still = false; w.filled(0); w.failed(1); var was := s.rep.duplicate()
	for i in 3600: w.second(); o.second()
	ok(is_equal_approx(s.rep[0], was[0] * 0.75) and is_equal_approx(s.rep[1], was[1] * 0.5) and is_equal_approx(s.rep[2], was[2] * 0.5), "an hour: %s of %s" % [s.rep, was]); for i in 14400: o.second()
	ok(s.rep == [0.0, 0.0, 0.0, 0.0] and o.keep().is_empty(), "all forgotten: %s %s" % [s.rep, o.why])
## Nobody comes to whoever decides nothing, whatever was done before.
func test_wrath_idle() -> void:
	var q := calm_(2); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; for i in 4: w.anger(i, 60.0)
	s.parts.opinions.still = false; s.rep = [-30.0, -100.0, -30.0, 0.0]
	s.players[2].pos = s.terrain.at(Data.erg_center(0)); var none := true
	for i in 3600: run(s, 1.0); s.players[2].hp = 100.0; none = none and s.raid.is_empty() and w.bands.is_empty() and s.count_ents("enemy") == 0
	ok(none, "an hour of peace"); ok(s.rep[0] > -30.0 and s.rep[0] < 0.0 and s.rep[1] > -100.0 and s.rep[3] == 0.0, "and much is forgotten: %s" % [s.rep]); ok(w.full_of == [60.0, 60.0, 60.0, 60.0], "and nothing is forgotten: %s" % [w.full_of])
## Whoever digs without a rest, by hand and with a full wrath, still has their breaks.
func test_wrath_pace() -> void:
	var q := calm_(2); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s, 1); var came := []; var raids := []; var most := 0; var names := {}
	# on the cell it dug when all ground was alike, with as much more in it as that is now dug faster: the spot lasts as long as it did
	h.pos = Vector2(-12, 196); for p: Sim.P in s.players.values(): if p.vehicle == h.id: p.pos = s.terrain.at(h.pos)
	var more := s.spice.nat.amounts(); for k in more.size(): more[k] *= s.spice.fat_at(h.pos)
	s.spice.nat.load_amounts(more)
	for i in 5400:
		h.hopper = 0.0; h.wroth = false; h.dig = true; h.hp = 600.0; for p: Sim.P in s.players.values(): p.hp = 100.0
		if i % 3 == 0: w.anger(1, 3.0)
		s.rep.fill(-30.0)   # hostile, and no sworn enemy, whatever they dig
		run(s, 1.0); most = maxi(most, s.count_ents("enemy"))
		for id: int in w.bands: if not names.has(id): names[id] = true; if w.bands[id].kind == "party": came.append(s.time)
		if s.raid and (raids.is_empty() or s.time - raids[-1] > 700.0): raids.append(s.time)
		for id: int in w.bands.keys(): if w.of_band(id).size() and i % 60 == 0: fell_(s, id)
	ok(came.size() >= 6, "parties: %d" % came.size()); ok(range(1, came.size()).all(func(i): return came[i] - came[i - 1] >= Data.WRATH.rest - 1.0), "five minutes between them: %s" % [came])
	ok(raids.size() in [2, 3], "raids: %s" % [raids]); ok(range(1, raids.size()).all(func(i): return raids[i] - raids[i - 1] >= Data.WRATH.raid_rest - 1.0), "half an hour between them"); ok(most <= Data.WRATH.awake, "%d awake at once" % most)
	# before rank 3 nobody raids, but parties come, and the first of all is a small one
	q = calm_(1, 1); s = q[0]; w = s.parts.wrath; w.parties = 0; s.raids_won = 0; for i in 90: w.anger(0, 10.0); w.due()
	ok(w.full_of[0] < w.full() and w.coming < 0, "short of a raid: %s" % [w.full_of]); w.full_of[0] = 0.0; w.grown[0] = 0.0; h = digger_(s); var b := ambush_(s, h); ok(b.get("house", -1) == 0 and w.of_band(h.chain).map(func(e): return e.sub) == ["raider", "raider"], "two come: %s" % [w.of_band(h.chain).map(func(e): return e.sub)])
	# rank 3 is a decision as well
	q = calm_(1, 3); s = q[0]; w = s.parts.wrath; w.anger(2, 20.0); w.grown_up(); var t := 0; while s.raid.is_empty() and t < 400: run(s, 1.0); t += 1
	ok(t in range(238, 244) and s.raid.house == 2, "the first raid after %d s" % t); ok(w.full_of == [0.0, 0.0, 0.0, 0.0] and s.raid_t > 1790.0, "which has it out of its system")
## It stands, digs no more and is not hurt. Felling them frees it, waiting costs the load.
func test_wrath_chains() -> void:
	for level in [1, 5, 12]:
		var q := calm_(1, level); var s: Sim = q[0]; var heard: Array = q[1]; var w: Wrath = s.parts.wrath; var h := digger_(s); var t0 := s.time; var b := ambush_(s, h); var id := h.chain
		ok(id != 0 and b.kind == "party" and b.house == 0, "rank %d: chained after %.0f s" % [level, s.time - t0]); if id == 0: continue
		ok(cross_(heard).filter(func(x): return "saw your harvester dig" in x) == ["The House of Hiddekel saw your harvester dig"], "said once, and why: %s" % [cross_(heard)]); ok(told_(heard, "warn").is_empty(), "no headline")
		var had := h.hopper; var at := h.pos; for i in 200: h.pos += Vector2(0.5, 0); h.dig = true; s.players[1].hp = 100.0; s.tick()
		ok(h.pos.distance_to(at) < 0.01 and h.hopper == had and h.hp == 600.0, "held: %s, %.1f, %.0f" % [h.pos - at, h.hopper - had, h.hp]); ok(w.state().chains[0][0] == h.id and w.state().chains[0][1] in range(140, 175), "told: %s" % [w.state()])
		h.pos = Vector2(0, 20); s.tick(); ok(h.chain == id and h.pos == at, "though its driver believes to be at home")
		var pay := s.credits; fell_(s, id); pay = s.credits - pay; s.tick(); ok(h.chain == 0 and not w.bands.has(id), "free"); h.dig = true; run(s, 1.0); ok(h.hopper > had, "digs on"); ok(pay > 0.0 and s.raids_won == 1, "no salvage, but %.0f" % pay)
		# this time nobody comes to help
		w.party_t = 0.0; w.grown[0] = 99.0; w.demands[0] = {what = "dig", id = h.id}; b = ambush_(s, h); id = h.chain; ok(id != 0, "chained again"); had = h.hopper; var left := 0
		while h.chain and left < 300: s.players[1].hp = 100.0; run(s, 1.0); left += 1
		ok(left in range(100, 182) and had > 0.0 and h.hopper == 0.0 and s.ents.has(h.id) and h.hp == 600.0, "after %d s they have %.0f, and it stands there unhurt" % [left, had]); ok(cross_(heard).any(func(x): return "manna and left" in x), "said")
		h.dig = false; s.players[1].vehicle = 0; h.driver = 0; s.players[1].pos = s.terrain.at(Vector2(0, 24)); run(s, 130.0); ok(w.bands.is_empty() and s.count_ents("enemy") == 0, "and they go: %s" % [w.bands])
## Who runs before they are there is not caught, and at home nobody is followed.
func test_wrath_escape() -> void:
	var q := calm_(); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s); for i in 700: if w.bands.values().all(func(b): return b.state == "gather"): h.dig = true; s.tick()
	ok(s.count_ents("enemy") >= 2, "they are there"); var least := INF; for e: Sim.Ent in w.of_band(w.bands.keys()[0]): least = minf(least, e.pos.distance_to(h.pos))
	ok(least > 90.0 and least < 145.0, "from %.0f m off" % least); h.dig = false; var home := true
	for i in 3000: h.pos = h.pos.move_toward(Vector2(0, 30), 0.95) if h.pos.length() > 60.0 else h.pos; s.players[1].pos = s.terrain.at(h.pos); s.tick(); home = home and s.ents.values().all(func(e): return e.kind != "enemy" or e.leash > 0.0 or e.pos.length() > 100.0)   # squatters sit nearer and stay where they are
	ok(h.chain == 0 and w.bands.values().all(func(b): return b.kind == "hold"), "outrun: %s" % [w.bands]); ok(home and s.ruins.is_empty(), "no party comes to a base")
	# an autopilot runs for the rock
	q = calm_(); s = q[0]; w = s.parts.wrath; h = s.spawn("harvester", SpiceField.center(s.spice.seek(Data.erg_center(0), []))); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.state = "seek"; w.muster("party", 0, h.pos + Vector2(30, 0), 2.0, {only = "raider"}); w.bands[w.bands.keys()[0]].merge({state = "go", t = 0.0, after = h.id, from = h.pos + Vector2(30, 0), lie = false, idle = 0.0}, true)
	run(s, 1.0); ok(h.state == "away", "runs: " + h.state); run(s, 30.0); ok(h.chain == 0, "and is not caught")
## An autopilot leaves the pad with a crumb that found no room, and the load counts all the same. Nobody looks for a player whom `notarget` hides.
func test_wrath_crumb() -> void:
	for left in [0.0, 0.7, 30.0]:
		var s: Sim = calm_()[0]; var w: Wrath = s.parts.wrath; var h := s.spawn("harvester", Vector2(0, 24)); h.maxhp = 600.0; h.hp = 600.0; h.auto = true; h.dug = Data.erg_center(2); h.state = "unload"; h.cd = 8.0; h.hopper = left; s.harvest.tick(h, Data.TICK); var count: float = w.full_of[2]
		ok((h.state == "seek") == (left <= 1.0), "%.1f: %s" % [left, h.state]); ok((count > 0.0) == (left == 0.7), "%.1f: %.2f" % [left, count])
	var t: Sim = calm_()[0]; var at := Data.erg_center(1); t.players[1].pos = t.terrain.at(at); ok(t.parts.wrath._crew(at) == t.players[1], "seen"); t.parts.dev.unseen[1] = true; ok(t.parts.wrath._crew(at) == null, "not seen")
## A lost harvester is ambushed on its way, not where it lies.
func test_wrath_wreck() -> void:
	var q := calm_(); var s: Sim = q[0]; var heard: Array = q[1]; run(s, 2.0); var lost: Sim.Ent = s.ents.values().filter(func(e): return e.kind == "wreck" and e.home == 0)[0]; var from := lost.pos
	var h := s.spawn("harvester", from.move_toward(Vector2.ZERO, 12.0)); h.maxhp = 600.0; h.hp = 600.0; s.players[1].pos = s.terrain.at(from + Vector2(4, 0)); s.request(1, "tow", [lost.id]); h.driver = 1; s.players[1].vehicle = h.id; run(s, 5.0)
	ok(cross_(heard).any(func(x): return x.ends_with("lies in wait for what you tow")), "they know: %s" % [cross_(heard)]); var t := 0
	while h.chain == 0 and s.wrecks[0] and t < 3000: h.pos = h.pos.move_toward(Vector2.ZERO, 0.6); s.players[1].hp = 100.0; s.players[1].pos = s.terrain.at(h.pos); s.tick(); t += 1
	ok(h.chain != 0, "caught"); ok(lost.pos.length() < from.length() - 25.0 and lost.pos.length() > Data.PLATEAU_R, "on the way: %.0f of %.0f m" % [lost.pos.length(), from.length()]); if h.chain: fell_(s, h.chain); run(s, 0.3)
	while s.wrecks[0] and t < 9000: h.pos = h.pos.move_toward(Vector2(0, 10), 0.6); s.players[1].hp = 100.0; s.players[1].pos = s.terrain.at(h.pos); s.tick(); t += 1
	ok(s.wrecks[0].is_empty(), "and home with it")
## A band is counted, and sent home, by itself.
func test_wrath_bands() -> void:
	var q := calm_(1, 5); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; s.players[1].pos = s.terrain.at(Vector2(700, 700)); s.start_raid(1); s.raid.t = 0.5; run(s, 1.1); var r: int = s.raid.band; var count := w.of_band(r).size()
	ok(count > 2 and s.raid.n == 0 or s.raid.n == count, "a raid of %d" % count); ok(absf(w.of_band(r)[0].pos.length() - 215.0) < 35.0, "from where they always came")
	var post := Vector2(0, 700); var id := w.muster("hold", 3, post, 3.0, {only = "raider", spread = 4.0, leash = 25.0}); ok(w.of_band(id).size() == 3, "three hold a place"); run(s, 1.0); ok(s.raid.n == w.of_band(r).size(), "the raid counts its own: %d" % s.raid.n)
	fell_(s, r); run(s, 1.1); ok(s.raid.is_empty() and s.raids_won == 2, "a raid is over without them"); ok(w.of_band(id).size() == 3, "who stay")
	# the other way round, and time running out
	s.start_raid(1); s.raid.t = 0.5; run(s, 1.1); r = s.raid.band; count = w.of_band(r).size(); fell_(s, id); run(s, 1.0); ok(not s.raid.is_empty() and w.of_band(r).size() == count, "their end does not end the raid"); id = w.muster("hold", 3, post, 2.0, {only = "raider"}); s.raid.t = 0.5; run(s, 1.1); ok(s.raid.is_empty() and w.of_band(r).is_empty() and w.of_band(id).size() == 2, "a raid that goes takes only its own")
	# as many as the messages hold
	w.muster("hold", 0, Vector2(300, 700), 500.0, {only = "raider"}); ok(s.count_ents("enemy") == Data.WRATH.awake, "cut: %d" % s.count_ents("enemy")); ok(w.muster("hold", 0, post, 5.0) == 0, "and no more")
	s.start_raid(2); s.raid.t = 0.5; run(s, 3.0); ok(s.raid.state == "warn", "a raid waits for room"); w.drop(id); run(s, 1.1); ok(s.raid.state == "fight", "and comes")
## A post: they see who comes near it, go back when nobody is there, and never follow farther than the leash.
func test_wrath_leash() -> void:
	var q := calm_(1, 5); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var p: Sim.P = s.players[1]; var post: Vector2 = s.terrain.deeps[0]; var id := w.muster("hold", 0, post, 1.0, {only = "raider", spread = 0.0, leash = 25.0}); var e: Sim.Ent = w.of_band(id)[0]
	p.pos = s.terrain.at(post + Vector2(40, 0)); run(s, 5.0); ok(e.pos.distance_to(post) < 0.5, "not beyond the leash"); p.pos = s.terrain.at(post + Vector2(15, 0)); run(s, 1.5); ok(e.pos.distance_to(post) > 2.0, "comes"); var far := 0.0
	for i in 200: p.hp = 100.0; p.pos = s.terrain.at(p.p2().move_toward(post + Vector2(90, 0), 0.5)); s.tick(); far = maxf(far, e.pos.distance_to(post))
	ok(far < 26.0, "%.1f m" % far); run(s, 10.0); ok(e.pos.distance_to(post) < 2.0, "back at its post: %.1f" % e.pos.distance_to(post))
## The second wave is for friends who are at home.
func test_wrath_wave() -> void:
	for q in [[1, 1], [3, 0], [3, 1], [3, 2], [3, 3]]:   # how many play, how many of them are at home
		var c := calm_(q[0], 6); var s: Sim = c[0]; var heard: Array = c[1]; var w: Wrath = s.parts.wrath; for p: Sim.P in s.players.values(): if p.peer > q[1]: p.pos = s.terrain.at(Vector2(700, 700))
		s.start_raid(0); s.raid.t = 0.5; run(s, 1.1); var cost: float = w.of_band(s.raid.band).reduce(func(count, e): return count + Data.ENEMIES[e.sub].cost, 0.0); var budget: float = s.raid.budget
		for e in w.of_band(s.raid.band): e.maxhp = 1e9; e.hp = 1e9
		var fresh := {}; for i in 500: s.tick(); for e in w.of_band(s.raid.band): e.hp = e.maxhp; if e.maxhp < 1e9 and not fresh.has(e.id): fresh[e.id] = Data.ENEMIES[e.sub].cost; for p: Sim.P in s.players.values(): p.hp = 100.0
		var more: float = fresh.values().reduce(func(a, b): return a + b, 0.0); var due: float = budget * 0.35 * maxi(0, q[1] - 1)
		ok(absf(more - due) < 6.5 and (more > 0.0) == (due > 0.0), "%d of %d at home: %.1f behind %.1f, %.1f due" % [q[1], q[0], more, cost, due]); ok(cross_(heard).any(func(x): return "More raiders follow" in x) == (due > 0.0), "said"); ok(s.raid.budget == budget, "the salvage stays")
## The day of rest, the darkness, the flood and Swords into plowshares: nobody comes, and nobody grows angrier.
func test_wrath_calm() -> void:
	var q := calm_(1, 5, "swords"); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s); for i in 4: w.anger(i, 500.0)
	run(s, 60.0); ok(w.full_of.max() == 0.0 and w.bands.is_empty() and h.hopper > 1.0, "swords: %s" % [w.full_of])
	for what in ["rest", "darkness", "flood"]:
		q = calm_(1, 5); s = q[0]; s.rep[0] = -30.0; w = s.parts.wrath; h = digger_(s); w.anger(0, 100.0); w.demands[0] = {what = "dig", id = h.id}; h.wroth = true; run(s, 60.0); ok(s.count_ents("enemy") > 0, what + ": they are here"); w.party_t = 50.0; var was := w.full_of.duplicate()
		match what:
			"rest": s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 60.0
			"darkness": s.parts.plagues.begin("darkness")
			"flood": s.finished = true; s.level = Data.PROPHECIES.size() - 1; s.parts.flood.phase = 1
		w.tick(0.1); if what != "darkness": ok(s.count_ents("enemy") == 0 and h.chain == 0, what + ": gone")
		for i in 30: w.second(); w.anger(0, 50.0); s._raid_second()
		ok(w.full_of == was and w.party_t == 50.0 and s.raid.is_empty(), "%s: all stands still, %s %.0f" % [what, w.full_of, w.party_t])
func test_wrath_save() -> void:
	var q := calm_(1, 5); var s: Sim = q[0]; var w: Wrath = s.parts.wrath; var h := digger_(s); ok(ambush_(s, h) != {}, "chained"); w.full_of = [12.5, 0.0, 99.0, 3.0]; w.grown = [-5.0, 0.0, 7.0, 3.0]; w.party_t = 200.0; w.coming = 2; w.towed = [0, 3]; s.raid_t = 44.0; s.rep = [30.0, -42.0, 7.0, 0.0]; w.last[0] = ["gift", 15]; w.dear[0] = 5000.0; w.truce[3] = 77.0; w.held[1] = 2; w.eased = 99.0; w.lesson = true
	var t := again_(s); var u: Wrath = t.parts.wrath; ok(u.full_of == w.full_of and u.grown == w.grown and u.party_t == 200.0 and u.coming == 2 and u.towed == [0, 3] and u.parties == w.parties and t.raid_t == 44.0, "kept: %s" % [u.keep()])
	ok(t.rep == s.rep and u.last == w.last and u.dear == w.dear and u.truce == w.truce and u.held == w.held and u.eased == 99.0 and u.lesson, "and how it stands: %s %s" % [t.rep, u.keep()]);
	ok(u.bands == w.bands and t.count_ents("enemy") == s.count_ents("enemy"), "they are still there: %s" % u.bands); var held: Sim.Ent = t.ents[h.id]; held.driver = 1; held.dig = true; run(t, 1.0); ok(held.chain == h.chain and held.hopper == h.hopper, "and so are the chains")
	for e in u.of_band(held.chain): t.ents.erase(e.id)
	run(t, 1.0); ok(held.chain == 0, "which fall with them")
	var d: Dictionary = s.to_save(); for bad in [{}, {w = "x", grown = 3, rest = "y", coming = [], parties = null, towed = 5, came = "z"}, {w = [1.0], grown = [NAN, INF, "a", null], rest = -INF, coming = 99, parties = -4, towed = ["a", -1, 77, 2], came = NAN}, {w = [-5.0, NAN, "a", 1e30], rest = 1e30, coming = -9}, {bonds = 1, why = [["x", 3], ["gift", NAN], 7, []], dear = [1e30, -4.0, "a", NAN], truce = [1e30, -1.0, null, 2], held = [-1, 99, "x", 1.5], quiet = "q", eased = 1e30, lesson = 4}, {bonds = 1, why = {}, held = 3, truce = [1.0]}]:
		s.rep = [NAN, 1e30, "x", null]
		u.take(bad); ok(u.full_of.all(func(x): return x is float and is_finite(x) and x >= 0.0) and u.grown.all(func(x): return x is float and is_finite(x)) and u.party_t >= 0.0 and u.party_t <= Data.WRATH.rest and u.coming in range(-1, 4) and u.parties >= 0 and u.towed in [[], [2]], "%s: %s" % [bad, u.keep()]); run(t, 1.0)
	ok(u.last.size() == 4 and u.truce.all(func(x): return x >= 0.0 and x <= Data.BONDS.truce) and u.held.all(func(x): return x is int and x >= 0) and u.dear.all(func(x): return x >= 0.0 and x < 1e6) and t.rep.all(func(x): return x is float and absf(x) <= 100.0), "kept in bounds: %s" % [u.keep()]); u.state()
	ok(Sim.new(3).to_save().parts.is_empty(), "a new world has nothing to keep"); ok(SimSaveCheck.sound(d), "sound"); d.raid_t = 2900.0; d.parts.erase("wrath"); t = Sim.from_save(bytes_to_var(var_to_bytes(d))); run(t, 2.0); ok(t.parts.wrath.full_of == [0.0, 0.0, 0.0, 0.0] and t.raid.is_empty(), "a world from before")

## A world with standing and wrath: one number comes out of the two. Nobody is a sworn enemy at once, nothing is due, and rivals are not both friends.
func test_wrath_old() -> void:
	var s: Sim = calm_(1, 6)[0]; var opened := func(rep: Array, wrath: Variant, won := 3, extra := {}) -> Sim:
		s.rep = rep; s.raids_won = won; var d := s.to_save(); d.parts.erase("wrath")
		if wrath != null: d.parts.wrath = {w = wrath, grown = [9.0, -5.0, 0.0, 99.0], rest = 100.0}.merged(extra)
		return plain_(Sim.from_save(bytes_to_var(var_to_bytes(d))))
	var t: Sim = opened.call([40.0, 100.0, 0.0, -40.0], [0.0, 100.0, 50.0, 129.0], 3, {coming = 3}); var w: Wrath = t.parts.wrath; ok(t.rep == [40.0, 70.0, -15.0, -21.0], "%s" % [t.rep]); ok(w.full_of.max() == 0.0 and w.grown == [0.0, 0.0, 0.0, 0.0] and w.coming < 0 and w.party_t == 100.0, "nothing is due: %s" % [w.keep()])
	t = opened.call([80.0, 30.0, 60.0, 100.0], [0.0, 0.0, 0.0, 10.0]); ok(t.rep == [80.0, 19.0, 19.0, 97.0], "rivals: %s" % [t.rep]); t = opened.call([80.0, 100.0, 60.0, 100.0], null); run(t, 1.1); ok(t.rep[0] == 80.0 and t.rep[2] == 19.0 and t.rep.filter(func(x): return x >= 60.0).size() == 2, "without a word of wrath in it: %s" % [t.rep])
	t = opened.call([0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 90.0, 0.0], 0, {coming = 2}); ok(t.parts.wrath.coming == 2 and t.parts.wrath.lesson, "the first raid still comes"); t.rep = [-90.0, 0.0, 0.0, 0.0]; var again := Sim.from_save(bytes_to_var(var_to_bytes(t.to_save()))); ok(again.rep == t.rep, "once is enough: %s" % [again.rep])
