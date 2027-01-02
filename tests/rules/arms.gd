extends "res://tests/rules_spec.gd"
## The weapons of the armoury, the tent and pointing things out.

## Somebody points at something: one light each, three in ten seconds, and nothing but ids and places that make sense.
func test_beckon() -> void:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; s.join(1, "Ada"); s.join(2, "Bo"); var p: Sim.P = s.players[1]; p.pos = s.terrain.at(Vector2(60, 60)); var heard := []; s.emit = func(m, d, q = 0): if m == "beckon": heard.append([d, q])
	var part = s.parts.beckon; var B := Data.BECKON; var at := p.pos + Vector3(8, 0, 0); var say := func(a: Array) -> int: var was := heard.size(); s.request(1, "beckon", a); return heard.size() - was
	for bad in [[], [0, 0], [9, 0, at], [-1, 0, at], ["0", 0, at], [0, "x", at], [0, 0, "there"], [0, 0, Vector2(1, 2)], [0, 0, at, "text"], [0, 0, Vector3(INF, 0, 0)], [0, 0, at + Vector3(B.reach + 100.0, 0, 0)], [part.BUILDING, 999999, at], [part.THING, 999999, at], [part.FRIEND, 1, at], [part.FRIEND, 77, at], [part.BEAST, 99, at]]:
		ok(say.call(bad) == 0, "%s is not passed on" % [bad])
	ok(say.call([part.PLACE, 0, at]) == 1 and heard[0] == [[1, part.PLACE, 0, at], -1], "to all but the one who points: %s" % [heard])
	ok(say.call([part.FRIEND, 2, at]) == 1 and part.marks.size() == 1 and part.marks[1].what == part.FRIEND, "a new one takes the place of the old")
	ok(say.call([part.PLACE, 0, at]) == 1 and say.call([part.PLACE, 0, at]) == 0, "three, and no more"); run(s, B.per + 0.2); ok(part.marks.is_empty() and say.call([part.PLACE, 0, at]) == 1, "gone after %d s, and then again" % B.life); run(s, B.life + 0.2); ok(part.marks.is_empty(), "it goes out")
	var e := s.spawn("enemy", p.p2() + Vector2(30, 0), "raider"); e.hp = 1e6; e.maxhp = 1e6; run(s, B.per); ok(say.call([part.THING, e.id, at]) == 1 and part.marks.has(1), "a raider"); run(s, 1.0); ok(part.marks.has(1), "kept while it lives"); s.ents.erase(e.id); run(s, 0.2); ok(part.marks.is_empty(), "gone with them")
	p.dead = 5.0; ok(say.call([part.PLACE, 0, at]) == 0, "nobody who has fallen"); p.dead = 0.0; var w := s.spawn("worm", p.p2()); s.seats.hold(p, w.id, Sim.BELLY); run(s, B.per); ok(s.seats.in_belly(p) and say.call([part.PLACE, 0, at]) == 0, "nor from inside a serpent"); s.seats.let_go(p)
	s.request(1, "beckon", [part.PLACE, 0, at]); s.leave(1); ok(part.marks.is_empty(), "who goes takes theirs along")

## The weapons: what they are worth, who has what, and the byte that says which is in hand.
func test_arms_table() -> void:
	var dps := Data.WEAPONS.keys().map(func(k): return Data.WEAPONS[k].quick / Data.WEAPONS[k].gap)
	ok(dps.min() >= dps.max() * 0.9, "damage a second within a tenth: %s" % [dps]); ok(Data.ARM_TIERS.map(func(t): return t.factor) == [1.0, 1.25, 1.5, 1.75, 2.0], "five tiers")
	for t in [1, 3, 5]: ok(Arms.hit("sword", t, 0) == Data.LIGHT_DMG * Data.ARM_TIERS[t - 1].factor and Arms.hit("sword", t, 3) == Data.HEAVY_DMG * Data.ARM_TIERS[t - 1].factor, "the sword strikes as it did")
	for k in Data.WEAPONS: for t in range(1, 6): var x := Arms.byte(k, t); ok(x < 256 and Arms.named(x & 31) == k and x >> 5 == t, "the byte of %s %d" % [k, t])
	ok(Arms.byte("", 1) == 0 and Arms.named(0) == "" and Arms.named([]) == "", "none")
	for d: Dictionary in Data.IMBUE.values() + Data.ARM_TIERS: for i in d.get("goods", {}): ok(Data.ITEMS.has(i), "needs " + i)
	ok(Data.IDX.fang == Data.IDX.wheat - 1 and "fang" in Data.SPOILS and not "fang" in Data.BUYABLE, "only what came later is behind the tooth, and nobody sells it")
func test_arms_state() -> void:
	var s := sim(); s.gear = {}; var p := s.join(1, "Ada"); var a: Arms = s.parts.arms
	ok(a.row("Ada") == {own = {sword = [1, ["", ""]]}, hold = ["sword", ""], have = []} and s.views.slow_state().parts.arms.Ada == a.row("Ada"), "everybody has the sword")
	s.gear = {Ada = ["blade2"]}; ok(a.tier("Ada", "sword") == 3, "a tempered blade is a sword of tier 3"); s.gear = {"*": ["blade2", "blade3"]}; ok(a.tier("Ada", "sword") == 5 and a.imbues("Ada", "sword") == ["coal"] and a.best() == 2.0, "the flaming sword has the coal in it")
	s.gear = {}; ok(a.sane(p, Arms.byte("breaker", 5)) == 0 and a.sane(p, Arms.byte("sword", 5)) == Arms.byte("sword", 1) and a.sane(p, "x") == 0 and a.sane(p, 255) == 0, "a client is not believed what it does not own")
	p.arm = Arms.byte("sword", 1); p.only = 1; var v: Array = Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))[0]; ok(v[15] == p.arm and v[16] == 1, "in the pose"); p.only = 0; ok(Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))[0][16] == 0, "and nothing while nothing goes on")
## A raider of that sort two metres before whoever stands at (60, 60) looking -Z, and a sturdy one.
func arm_foe(s: Sim, sub: String, off := Vector2(0, -2)) -> Sim.Ent:
	var e := s.spawn("enemy", s.players[1].p2() + off, sub); e.maxhp = 1e6; e.hp = 1e6; e.state = "walk"; e.yaw = PI; return e   # facing them
func arm_crew(trusting := false) -> Sim:
	var s := sim(); s.trust = trusting; s.gear = {}; var p := s.join(1, "Ada"); p.pos = s.terrain.at(Vector2(60, 60)); for k in Data.WEAPONS: s.parts.arms.equip(p, k, 1)
	return s
## One blow with that weapon: -> what it took from them.
func arm_blow(s: Sim, e: Sim.Ent, w: String, blow: int, turned := []) -> float:
	var p: Sim.P = s.players[1]; p.cd = 0.0; s.parts.arms._debt.clear(); var had := e.hp; s.request(1, "attack", [blow >= 3, 0.0, [e.id], turned, Data.WEAPONS[w].num, blow]); return had - e.hp
func test_arms_halo() -> void:
	var s := arm_crew(); var p: Sim.P = s.players[1]; var a: Arms = s.parts.arms; var e := arm_foe(s, "duelist")
	var passes := func(w: String, blow: int) -> bool: e.shorn = -1e9; e.firm = -1e9; e.state = "walk"; return arm_blow(s, e, w, blow) > 0.0
	for w in Data.WEAPONS: ok(not passes.call(w, 0), w + ": a quick blow from before is stopped")
	ok(passes.call("sword", 3) and passes.call("gideon", 3) and passes.call("breaker", 3) and not passes.call("abishai", 3) and not passes.call("fang", 3), "the slow blade is the sword's, and the breaker's")
	ok(passes.call("gideon", 2) and not passes.call("sword", 2), "the third of Gideon's cannot be stopped")
	p.run = true; p.moving = true; ok(passes.call("abishai", 0) and not passes.call("abishai", 2) and not passes.call("sword", 0), "a thrust at a run goes through"); p.run = false
	e.yaw = 0.0; ok(passes.call("fang", 0) and not passes.call("sword", 0), "from behind no halo helps against the fang"); e.yaw = PI
	passes.call("breaker", 3); ok(Arms.shorn(e, s.time) and arm_blow(s, e, "sword", 0) > 0.0, "and the breaker puts it out for everybody"); run(s, Data.ARMS.shorn + 0.2); e.pos = p.p2() + Vector2(0, -2); ok(not Arms.shorn(e, s.time), "for a while")
	e.state = "walk"; a.parried(p); ok(arm_blow(s, e, "sword", 0) == 18.0 and arm_blow(s, e, "sword", 0) == 0.0, "one thrust after a parry"); a.parried(p); run(s, 0.8); e.pos = p.p2() + Vector2(0, -2); ok(arm_blow(s, e, "sword", 0) == 0.0, "not late")
	var c := {sub = "duelist", pos = Vector2(0, -2), yaw = PI, state = "walk", firm = -1e9, t = 0.0, cd = 0.0, row = 0, row_t = -1e9, heart = 1.0, owes = false}
	ok(Arms.meet(c, "sword", 0, {from = Vector2.ZERO}, false, 5.0) == "halo" and Arms.meet(c, "breaker", 3, {from = Vector2.ZERO}, false, 5.0) == "" and c.state == "stagger" and Arms.meet(c, "sword", 0, {from = Vector2.ZERO}, false, 6.0) == "", "and a client reckons it the same")
func test_arms_blows() -> void:
	var s := arm_crew(); var p: Sim.P = s.players[1]; var e := arm_foe(s, "raider")
	for w in Data.WEAPONS: e.state = "walk"; e.row = 0; ok(arm_blow(s, e, w, 0) == Data.WEAPONS[w].quick, w)
	var side := arm_foe(s, "raider", Vector2(2.5, -0.1)); ok(Arms.met("gideon", 0, p.p2(), 0.0, side.pos) and not Arms.met("sword", 0, p.p2(), 0.0, side.pos), "half a circle")
	ok(Arms.met("breaker", 3, p.p2(), 0.0, p.p2() + Vector2(0.3, -5.5)) and not Arms.met("breaker", 0, p.p2(), 0.0, p.p2() + Vector2(0, -5.5)), "the heavy blow runs along the ground")
	ok(Arms.met("abishai", 0, p.p2(), 0.0, p.p2() + Vector2(0, -4.3)) and not Arms.met("fang", 0, p.p2(), 0.0, p.p2() + Vector2(0, -2.4)), "reach")
	s.ents.clear(); e = arm_foe(s, "raider"); s.parts.arms.rows = {}; s.players[1].cd = 0.0; s.request(1, "attack", [false, 0.0, [], [], 4, 0]); ok(e.hp == 1e6 - 18.0, "a weapon they do not own is the sword")
	s = arm_crew(true); p = s.players[1]; e = arm_foe(s, "raider"); var had := e.hp; for i in 40: s.request(1, "attack", [false, 0.0, [e.id], [], 1, 0])
	ok(had - e.hp < 18.0 * 16 and had - e.hp >= 18.0 * 3, "a bunch is believed, a flood is not: %s" % [had - e.hp])
func test_arms_fang() -> void:
	var s := arm_crew(); var a: Arms = s.parts.arms; var e := arm_foe(s, "raider")
	for i in 4: arm_blow(s, e, "fang", 0); e.state = "walk"; e.row = 0
	ok(not a.sick.has(e.id), "four drops"); arm_blow(s, e, "fang", 0); ok(e.state == "stagger" and a.sick.has(e.id), "five stagger"); e.state = "walk"; e.row = 0; ok(is_equal_approx(arm_blow(s, e, "sword", 0), 24.0), "and a third more from everybody")
	e = arm_foe(s, "champion"); e.yaw = 0.0; for i in 5: arm_blow(s, e, "fang", 0)
	ok(e.state != "stagger" and a.sick.has(e.id), "a champion stands, but the venom works")
func test_arms_spear() -> void:
	var s := arm_crew(); var p: Sim.P = s.players[1]; var e := arm_foe(s, "raider", Vector2(0, -4)); p.arm = Arms.byte("abishai", 1); p.only = Arms.SPEAR_SET; p.yaw = 0.0
	s.parts.arms.tick(0.1); ok(e.state == "stagger" and e.hp == 1e6 - Data.WEAPONS.abishai.quick, "whoever runs in is stopped"); var hp := e.hp; e.state = "walk"; s.parts.arms.tick(0.1); ok(e.state == "walk" and e.hp == hp, "not twice in a row, by the rules of every stagger")
func test_arms_imbue() -> void:
	var s := arm_crew(); var p: Sim.P = s.players[1]; var a: Arms = s.parts.arms; for i: String in Data.IMBUE: a.gift(p, i)
	var set_ := func(l: Array) -> void: a.rows.Ada.own.sword = [5 if l.size() > 1 else 3, [l[0] if l else "", l[1] if l.size() > 1 else ""]]; s.ents.clear(); s.parts.arms._burn.clear(); s.parts.arms._mark.clear(); s.parts.arms._zap.clear()
	set_.call(["coal"]); var e := arm_foe(s, "raider"); var count := arm_blow(s, e, "sword", 0); var had := e.hp; run_arms(s, 4.5); ok(absf((had - e.hp) / count - Data.ARMS.coal) < 0.01, "it burns on: %.2f" % [(had - e.hp) / count])
	e = arm_foe(s, "duelist"); ok(arm_blow(s, e, "sword", 0) == 0.0, "stopped"); had = e.hp; run_arms(s, 4.5); ok(e.hp < had, "but it burns past the halo")
	set_.call(["frost"]); e = arm_foe(s, "raider"); for i in 7: arm_blow(s, e, "sword", 0); e.state = "walk"; e.row = 0
	ok(is_equal_approx(a.pace(e), 0.6), "slower by 40 % at most: %s" % a.pace(e))
	set_.call(["gall"]); e = arm_foe(s, "raider"); arm_blow(s, e, "sword", 0); ok(a.dulled(e) == 0.75, "they deal less")
	set_.call(["bees"]); e = arm_foe(s, "raider"); for i in 3: e.state = "wind"; e.row = 0; e.cd = 0.0; arm_blow(s, e, "sword", 0)
	ok(e.cd >= 2.0 and e.state == "walk", "the swarm")
	set_.call(["water"]); e = arm_foe(s, "raider"); e.hp = 1.0; p.hp = 50.0; arm_blow(s, e, "sword", 0); ok(p.hp == 58.0, "health from whom you fell")
	set_.call(["blossom"]); var q := s.join(2, "Bo"); q.pos = p.pos + Vector3(3, 0, 0); p.hp = 50.0; q.hp = 50.0; a.parried(p); ok(p.hp == 56.0 and q.hp == 56.0, "a parry heals")
	set_.call(["stars"]); e = arm_foe(s, "duelist"); arm_blow(s, e, "sword", 3); ok(Arms.shorn(e, s.time) and (a.state()[Arms.LIT][0] & Arms.OUT), "the heavy blow puts the halo out, and all see it")
	set_.call(["eye"]); e = arm_foe(s, "raider"); var first := arm_blow(s, e, "sword", 0); e.state = "walk"; ok(is_equal_approx(arm_blow(s, e, "sword", 0), first * 1.1) and a.state()[Arms.EYE] == {Ada = e.id}, "each a little more, and you see whom")
	set_.call(["step"]); e = arm_foe(s, "raider"); e.state = "guard"; p.dodge = 0.3; a.tick(0.1); p.dodge = 0.0; ok(arm_blow(s, e, "sword", 0, [e.id]) == Arms.hit("sword", 3, 0) * 2.0, "twice, through the guard"); e.state = "walk"; ok(arm_blow(s, e, "sword", 0) == Arms.hit("sword", 3, 0), "once")
	set_.call(["furnace"]); e = arm_foe(s, "raider"); var o := arm_foe(s, "raider", Vector2(1, -4)); e.hp = 1.0; e.maxhp = 100.0; arm_blow(s, e, "sword", 0); had = o.hp; run_arms(s, 4.5); ok(is_equal_approx(had - o.hp, 25.0), "the next one burns: %s" % (had - o.hp))
	set_.call(["lightning"]); e = arm_foe(s, "raider"); o = arm_foe(s, "raider", Vector2(4, -5)); had = o.hp; for i in 4: arm_blow(s, e, "sword", 0); e.state = "walk"; e.row = 0
	ok(is_equal_approx(had - o.hp, Arms.hit("sword", 3, 0) * Data.ARMS.leapt), "the fourth leaps: %s" % (had - o.hp))
	set_.call(["bed"]); e = arm_foe(s, "raider"); o = arm_foe(s, "raider", Vector2(1, -5)); had = o.hp; arm_blow(s, e, "sword", 3); ok(o.hp < had, "a wave")
func run_arms(s: Sim, sec: float) -> void: for i in int(sec * 10): s.time += 0.1; s.parts.arms.tick(0.1)
## Each imbuement against what a weapon does by itself. Harm is counted over rows of three quick blows and a heavy one; the captains' are worth about a
## quarter, the two that only harm a seventh. What slows, stops or heals is not harm and is not reckoned here.
func test_arms_worth() -> void:
	var A := Data.ARMS
	for w: String in Data.WEAPONS:
		var d: Dictionary = Data.WEAPONS[w]; var row: float = 3.0 * d.quick + d.heavy
		var worth := {coal = A.coal, lightning = A.leapt * 2.0 / A.leap, bed = A.wave * d.heavy / row,   # one more in the wave
			step = (d.quick + d.heavy) / 2.0 / row, eye = range(6).reduce(func(k, i): return k + minf(i * A.eye, A.eye_most), 0.0) / 6.0, furnace = A.fury}   # a dash in each row, before a quick or a slow blow; six blows upon one; each fallen passes on
		for i: String in worth: var v: float = worth[i]; var won: bool = Data.IMBUE[i].get("won", false); ok(v >= (0.2 if won else 0.10) and v <= (0.32 if won else 0.18), "%s in the %s: %.2f" % [i, w, v])
func test_arms_shop() -> void:
	var s := base_sim(); var p: Sim.P = s.players[1]; var a: Arms = s.parts.arms; var heard := []; s.emit = func(m, d, _t = 0): if m == "toast": heard.append(d[0])
	for k: String in Data.ITEMS: s.storage[k] = 1000
	s.techs.blade2 = true; s.request(1, "arm_raise", ["sword"]); ok(a.tier("Ada", "sword") == 1 and "carpenter's shop" in heard[-1], "only at the shop: %s" % heard)
	s.request(1, "build", ["workshop", Vector2i(4, -1), 1]); p.pos = s.terrain.at(Vector2(10, 6))
	var had: int = s.storage.plate; s.request(1, "arm_raise", ["sword"]); ok(a.tier("Ada", "sword") == 2 and s.storage.plate == had - 15, "raised, and paid"); s.request(1, "arm_raise", ["sword"]); s.request(1, "arm_raise", ["sword"]); ok(a.tier("Ada", "sword") == 3, "graven needs the flaming sword's plan")
	s.techs.blade3 = true; s.request(1, "arm_raise", ["sword"]); s.request(1, "arm_raise", ["sword"]); s.request(1, "arm_raise", ["sword"]); ok(a.tier("Ada", "sword") == 5, "five is the last")
	s.request(1, "arm_make", ["abishai"]); ok(a.tier("Ada", "abishai") == 0, "no pattern yet"); s.parts.strongholds.list.filter(func(h): return h.q.id == 4)[0].ever = true
	s.request(1, "arm_make", [3]); ok(a.tier("Ada", "abishai") == 4 and a.tier("Ada", "gideon") == 0, "one under the best, never above four")
	s.covenant = "swords"; s.level = Data.ERGS[2].level; ok(a.known("breaker") and not a.known("gideon"), "swords into plowshares: the rank of the field teaches it"); s.covenant = ""; s.level = 14
	had = s.storage.fang; s.request(1, "arm_make", ["fang"]); ok(a.tier("Ada", "fang") == 4 and s.storage.fang == had - 2, "teeth for the fang"); s.request(1, "arm_raise", ["fang"]); ok(s.storage.fang == had - 3, "and one more for the fifth tier")
	s.request(1, "arm_hold", ["fang", "sword"]); ok(a.row("Ada").hold == ["fang", "sword"], "both in hand"); s.request(1, "arm_hold", ["breaker", ""]); s.request(1, "arm_hold", ["fang", "fang"]); ok(a.row("Ada").hold == ["fang", "sword"], "only what they own, and not twice")
	s.request(1, "imbue_set", ["fang", 0, "frost"]); ok(a.imbues("Ada", "fang").is_empty(), "not before it is made"); s.request(1, "imbue_make", ["frost"]); s.request(1, "imbue_make", ["gall"]); s.request(1, "imbue_make", ["bed"]); ok(a.row("Ada").have == ["frost", "gall"], "the captains' are not made: %s" % [a.row("Ada").have])
	s.request(1, "imbue_set", ["fang", 0, "frost"]); s.request(1, "imbue_set", ["fang", 1, "frost"]); ok(a.imbues("Ada", "fang") == ["frost"], "never the same twice")
	s.request(1, "imbue_set", ["abishai", 0, "frost"]); ok(a.imbues("Ada", "abishai") == ["frost"] and a.imbues("Ada", "fang").is_empty(), "it moves"); s.request(1, "imbue_set", ["abishai", 1, "gall"]); ok(a.row("Ada").own.abishai[1] == ["frost", ""], "one place at tier 4")
	ok(a.grant(p, "bed") and a.grant(p, "eye") and not a.grant(p, "bed") and not a.grant(p, "coal"), "only the captains' four are given, once"); s.request(1, "imbue_set", ["fang", 0, "bed"]); s.request(1, "imbue_set", ["fang", 1, "eye"]); ok(a.imbues("Ada", "fang") == ["bed"], "one of the captains' in a weapon")
	s.request(1, "imbue_set", ["fang", 1, ""]); s.request(1, "imbue_set", ["fang", 0, ""]); ok(a.imbues("Ada", "fang").is_empty(), "taken out again")
	for bad in [["arm_make", []], ["arm_make", [{}]], ["arm_raise", ["x"]], ["arm_hold", [1]], ["imbue_make", [3]], ["imbue_set", ["fang", "0", "bed"]], ["imbue_set", ["fang", 7, "bed"]]]: s.request(1, bad[0], bad[1])
	# kept, and garbage is borne
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); t.join(7, "Ada"); ok(t.parts.arms.row("Ada") == a.row("Ada"), "saved by name: %s / %s" % [t.parts.arms.row("Ada"), a.row("Ada")])
	s.leave(1); s.join(3, "Ada"); ok(a.tier("Ada", "fang") == 5, "theirs when they come back")
	for junk in [{rows = 3}, {rows = {Ada = 1}}, {rows = {Ada = {own = {sword = [9, ["x", "bed"]], nonsense = 1, fang = ["a", 2]}, hold = ["x", 3], have = [1, "nope"]}}}]: t.parts.arms.take(junk); ok(t.parts.arms.row("Ada").hold == ["sword", ""] and t.parts.arms.tier("Ada", "sword") in [1, 5] and t.parts.arms.imbues("Ada", "sword").size() <= 1, "%s" % junk)
	# the ark
	var world := Sim.new(6); for c: Dictionary in a.cargo(): if c.id in ["sword", "fang", "frost", "bed"]: world.parts.arms.unload(c)
	world.join(1, "Zed"); ok(world.parts.arms.tier("Zed", "fang") == 5 and world.parts.arms.tier("Zed", "sword") == 5 and "frost" in world.parts.arms.row("Zed").have and "bed" in world.parts.arms.row("Zed").have, "what came in the ark is everybody's")
func test_arms_tooth() -> void:
	var s := arm_crew(); s.storage.fang = 0; var w := s.serpents.spawn_worm(Vector2(300, 0)); s.fight.hurt_worm(w, 1e9); ok(s.storage.fang == 1, "a grown serpent leaves a tooth"); w = s.serpents.spawn_worm(Vector2(300, 0), false, false, "young"); s.fight.hurt_worm(w, 1e9); ok(s.storage.fang == 1, "a young one none")

# ---------------------------------------------------------------- the tent in the field
## A spot on a rock outpost where a tent can stand, `off` metres and more from its middle.
func tent_spot(s: Sim, off := 0.0, outpost := 1) -> Vector2i:
	var c := s.terrain.outposts[outpost]
	for i in 900:
		var t := Factory.tile(s.terrain.at(c + Vector2.from_angle(i * 2.4) * (off + sqrt(float(i)))))
		if s.fac.can_place("tent", t) == "" and s.fac.can_place("tent", t + Vector2i(3, 0)) == "": return t
	ok(false, "a spot for a tent"); return Vector2i.ZERO
## A has a bed at home and pitched the tent in the field, B stands beside it. -> [sim, A, B, the tent, what was said: [text, peer]]
func tent_camp() -> Array:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.worm_cd = 1e9; var heard := []; s.emit = func(m, d, to := 0): if m == "toast": heard.append([d[0], to])
	var a := s.join(1, "Ada"); var b := s.join(2, "Ben"); var bed := s.fac.add("bed", Vector2i(30, 30), 0); s.request(1, "bed", [bed.id]); s.request(2, "bed", [bed.id])
	var t := tent_spot(s); var at := (Vector2(t) + Vector2.ONE) * Data.TILE; a.pos = s.terrain.at(at + Vector2(5, 0)); b.pos = s.terrain.at(at + Vector2(0, 4)); s.request(1, "build", ["tent", t, 0]); heard.clear()
	return [s, a, b, s.fac.of("tent")[0] if s.fac.of("tent") else null, heard]
## Falls, and says where they rise.
func tent_rises(s: Sim, p: Sim.P) -> Vector2: p.hp = 100.0; s.parts.lazarus.risen(p); s.harm.kill_player(p); p.dead = 0.05; s.bodies.tick(0.1); return p.p2()
static func tent_told(heard: Array, what: String, peer: int) -> int: return heard.filter(func(q): return q[0] == what and q[1] == peer).size()
func test_tent_pitched() -> void:
	var s := sim(); s.raid_t = 1e9; var p := s.join(1, "Ada"); var sand := Data.erg_center(0); p.pos = s.terrain.at(sand); s.request(1, "build", ["tent", Factory.tile(p.pos), 0]); ok(s.fac.of("tent").is_empty(), "not on grass")
	var t := tent_spot(s); var at := (Vector2(t) + Vector2.ONE) * Data.TILE; ok(at.distance_to(s.home()) > Data.PLATEAU_R, "far from the landing, %.0f m" % at.distance_to(s.home())); p.pos = s.terrain.at(at + Vector2(5, 0)); s.storage.plate = 6; s.request(1, "build", ["tent", t, 0])
	var first: Factory.B = s.fac.of("tent")[0] if s.fac.of("tent") else null; ok(first != null and s.storage.plate == 0 and s.parts.tent.sleepers == ["Ada"], "pitched on rock, and it is where Ada wakes")
	ok(s.fac.nat.lured(at.x, at.y) != first.id, "no serpent is drawn to it")
	s.request(1, "build", ["tent", t + Vector2i(3, 0), 1]); var l := s.fac.of("tent"); ok(l.size() == 1 and l[0].pos == t + Vector2i(3, 0) and s.storage.plate == 0 and s.ruins.is_empty(), "moved, with empty stores: the old one gave its price back")
	s.request(1, "build", ["tent", t + Vector2i(3, 0), 0]); ok(s.fac.of("tent")[0].rot == 1, "not onto itself")
	s.request(1, "undo", []); ok(s.fac.of("tent").is_empty() and s.storage.plate == 6, "taken back, and nobody gained: %d" % s.storage.plate)
	s.request(1, "remove", [0]); s.request(1, "build", ["tent", t, 0]); s.request(1, "remove", [s.fac.of("tent")[0].id]); s.request(1, "build", ["tent", t + Vector2i(3, 0), 0]); s.request(1, "undo", []); s.request(1, "undo", [])
	ok(s.fac.of("tent").size() <= 1, "never two of them")
func test_tent_waking() -> void:
	var q := tent_camp(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var t: Factory.B = q[3]; var heard: Array = q[4]; var part: Tents = s.parts.tent
	var bed: Factory.B = s.fac.of("bed")[0]; ok(s.beds.Ada == bed.id and s.beds.Ben == bed.id, "the beds at home stay theirs")
	var up := tent_rises(s, a); ok(up.distance_to(t.center()) < 4.0 and Factory.gap(t, up) > 0.0, "Ada rises before the tent: %.1f m" % up.distance_to(t.center())); ok(tent_rises(s, b).distance_to(bed.center()) < 1.0, "Ben in the bed: the tent is Ada's so far")
	b.pos = s.terrain.at(t.center() + Vector2(40, 0)); s.request(2, "tent", [t.id]); ok(part.sleepers == ["Ada"], "not from 40 m"); b.pos = s.terrain.at(t.center() + Vector2(0, 4))
	for bad: Array in [[], [null], ["x"], [1e18], [bed.id], [t.id, 1]]: s.request(2, "tent", bad); ok(part.sleepers == ["Ada"], "%s is no tent" % [bad])
	s.request(2, "tent", [t.id]); ok(part.sleepers == ["Ada", "Ben"] and tent_rises(s, b).distance_to(t.center()) < 4.0, "Wake here")
	s.request(2, "bed", [bed.id]); ok(part.sleepers == ["Ada"] and tent_rises(s, b).distance_to(bed.center()) < 1.0, "a bed chosen gives the tent up"); b.pos = s.terrain.at(t.center() + Vector2(0, 4)); s.request(2, "tent", [t.id])
	ok(not s.parts.lazarus.place(t.center()), "nobody is called forth there as at a bed")
	heard.clear(); s.request(1, "remove", [t.id]); run(s, 0.5); ok(s.fac.of("tent").is_empty() and part.sleepers.is_empty() and tent_told(heard, "The tent is torn down", 1) == 1 and tent_told(heard, "The tent is torn down", 2) == 1, "told once each: %s" % [heard])
	run(s, 1.0); ok(tent_told(heard, "The tent is torn down", 1) == 1, "and not again"); ok(tent_rises(s, a).distance_to(bed.center()) < 1.0 and tent_rises(s, b).distance_to(bed.center()) < 1.0, "everybody wakes in the bed they had")
	ok(Data.TABLET_NOT.has("tent"), "no tablet carries one")
func tent_worm(s: Sim, far: float, state: String, rogue := false) -> Sim.Ent:
	var t: Factory.B = s.fac.of("tent")[0]; var e := s.spawn("worm", t.center() + Vector2(far, 0)); e.state = state; e.rogue = rogue; e.hp = 1e6; e.maxhp = 1e6; return e
func test_tent_serpent() -> void:
	var T := Data.TENT; var q := tent_camp(); var s: Sim = q[0]; var t: Factory.B = q[3]
	for c: Array in [[T.rises + 2.0, "emerge", false], [T.passes + 2.0, "approach", true], [3.0, "approach", false], [3.0, "circle", false]]:
		var e := tent_worm(s, c[0], c[1], c[2]); s.parts.tent.tick(0.1); ok(s.fac.all.has(t.id), "it stands %.0f m from one that does %s" % [c[0], c[1]]); s.ents.erase(e.id)
	s.rules.serpents = "none"; var calm := tent_worm(s, 12.0, "emerge"); s.parts.tent.tick(0.1); ok(s.fac.all.has(t.id), "with serpents off none tears it down"); s.ents.erase(calm.id); s.rules.serpents = "usual"
	tent_worm(s, 12.0, "emerge"); s.parts.tent.tick(0.1); ok(not s.fac.all.has(t.id) and s.ruins.is_empty(), "one that rises 12 m off flattens it"); s.parts.tent.tick(0.1); ok(tent_told(q[4], "The tent is torn down", 1) == 1, "and Ada hears")
	q = tent_camp(); s = q[0]; t = q[3]; tent_worm(s, 5.0, "approach", true); s.parts.tent.tick(0.1); ok(not s.fac.all.has(t.id), "a rogue one only has to go by")
## Raiders of a party that comes near go for it, with their own hands and as `native/src/foes.rs` leads them.
func test_tent_raiders() -> void:
	var q := tent_camp(); var s: Sim = q[0]; var a: Sim.P = q[1]; var b: Sim.P = q[2]; var t: Factory.B = q[3]; var w: Wrath = s.parts.wrath; a.pos = s.terrain.at(s.home()); b.pos = a.pos
	var at := t.center() + Vector2(14, 0); var id := w.muster("party", 0, at, 3.0, {only = "raider", spread = 2.0}); w.bands[id].merge({state = "go", idle = 0.0, after = 0, lie = false}, true)
	for i in 300: if s.fac.all.has(t.id): s.tick()
	ok(not s.fac.all.has(t.id), "torn down"); run(s, 0.3); ok(tent_told(q[4], "The tent is torn down", 1) == 1, "and Ada hears"); ok(tent_rises(s, a).distance_to((s.fac.of("bed")[0] as Factory.B).center()) < 1.0, "who now rises in the bed")
func test_tent_kept() -> void:
	var q := tent_camp(); var s: Sim = q[0]; var t: Factory.B = q[3]; s.request(2, "tent", [t.id]); var part: Tents = s.parts.tent
	var d: Dictionary = bytes_to_var(var_to_bytes(s.to_save())); var again := Sim.from_save(d.duplicate(true)); ok(again.parts.tent.sleepers == ["Ada", "Ben"] and again.fac.of("tent").size() == 1, "saved and opened")
	var heard := []; again.emit = func(m, x, to := 0): if m == "toast": heard.append([x[0], to])
	var a2 := again.join(1, "Ada"); ok(a2.p2().distance_to(t.center()) < 4.0, "who comes into the world wakes there")
	again.construction.take_down(again.fac.of("tent")[0]); run(again, 0.3); ok(tent_told(heard, "The tent is torn down", 1) == 1 and again.parts.tent.untold.keys() == ["Ben"], "Ben is away")
	var world := Sim.from_save(bytes_to_var(var_to_bytes(again.to_save()))); world.emit = again.emit; heard.clear(); world.join(2, "Ben"); world.greeted(2); world.greeted(2); ok(tent_told(heard, "The tent is torn down", 2) == 1 and world.parts.tent.untold.is_empty(), "and hears it once, when he is back: %s" % [heard])
	for bad: Dictionary in [{sleepers = 3}, {sleepers = [1, "", "x".repeat(99), null]}, {untold = [1]}, {untold = {"Ben": 4, 5: Vector2.ZERO, "Cy": Vector2(NAN, 0)}}, {at = "x"}]:
		part.take(bad); ok(part.sleepers.is_empty() and part.untold.is_empty(), "%s is nothing" % [bad])
