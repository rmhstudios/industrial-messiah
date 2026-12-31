extends "res://tests/forts_test.gd"
## Duels between friends and watchmen who come along. Run by tests/run.sh with everything in unit.gd.

## Two who have *Blades* on, a step apart on open ground, and nothing that could happen. got: every toast and every word of a duel.
func pair_(got: Array = []) -> Sim:
	var s := sim(); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; var o := open_ground(s, Vector2(300, 0), 40.0)
	s.emit = func(m, d, p = 0): if m in ["toast", "duel_struck"]: got.append([m, d, p])
	s.join(1, "Ada").pos = s.terrain.at(o); s.join(2, "Bo").pos = s.terrain.at(o + Vector2(0, -2)); s.add_part("calm", Calm_.new()); for i in [1, 2]: s.request(i, "blades", [true])
	got.clear(); return s
func meet_(s: Sim) -> Dictionary: s.request(1, "duel_offer", [2]); s.request(2, "duel_take", [1]); run(s, Data.DUEL.ready + 0.2); return s.parts.duel.of(1)
func hit_(s: Sim, blow: int, who := 1) -> void: run(s, 1.0); s.request(who, "duel_hit", [3 - who, blow, 1])

func test_duel_asked() -> void:
	var s := pair_(); var D: Duel = s.parts.duel; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]
	ok(s.may_fight(a, b), "both want it"); s.request(2, "blades", [false]); ok(not s.may_fight(a, b), "not who opted out"); s.request(1, "duel_offer", [2]); ok(D.offers.is_empty(), "and is not asked")
	s.request(2, "blades", [true]); s.rules.blades = false; ok(not s.may_fight(a, b), "nor where the world forbids it"); s.rules.blades = true
	s.request(1, "duel_offer", [2]); ok(D.offers.has(2), "asked"); run(s, Data.DUEL.answer + 0.2); ok(D.offers.is_empty(), "forgotten"); s.request(2, "duel_take", [1]); ok(D.duels.is_empty(), "too late")
	s.request(2, "duel_take", [1]); s.request(1, "duel_hit", [2, 3, 1]); ok(b.hp == Data.PLAYER_HP and D.duels.is_empty(), "nobody is struck unasked")
func test_duel_yield() -> void:
	var got := []; var s := pair_(got); var D: Duel = s.parts.duel; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; b.pack = {plate = 3}; var d := meet_(s)
	ok(d.phase == "fight" and d.of == 1 and s.parts.arms.tier("Ada", "sword") == 5, "a duel, and Ada carries the flaming sword")
	hit_(s, 0); ok(is_equal_approx(d.hp[1], 100.0 - 18.0 * Data.DUEL.harm), "plain numbers, no tier: %s" % [d.hp])
	for i in 8: hit_(s, 0)
	ok(d.phase == "fight", "nine quick blows are not enough"); hit_(s, 0); ok(d.phase == "kneel" and d.lost == 2 and d.hp[1] == 0.0, "the tenth: %s" % [d])
	ok(b.hp == Data.PLAYER_HP and b.deaths == 0 and b.pack == {plate = 3}, "it cost nothing"); ok(got.filter(func(g): return g[0] == "toast" and g[1][0] == "Ada overcame Bo with the Sword").size() == 1, "one line: %s" % [got])
	hit_(s, 3); run(s, Data.DUEL.kneel); ok(D.duels.is_empty(), "over")
	d = meet_(s); ok(d.of == 3, "they meet again: best of three"); for i in 4: hit_(s, 3)
	ok(d.phase == "kneel", "four heavy blows"); run(s, Data.DUEL.kneel + Data.DUEL.ready + 0.3); ok(d.phase == "fight" and d.hp == [100.0, 100.0] and d.won == [1, 0], "the second bout: %s" % [d])
func test_duel_guard() -> void:
	var got := []; var s := pair_(got); var b: Sim.P = s.players[2]; var d := meet_(s); b.yaw = PI; b.block = true; b.block_t = 1.0
	hit_(s, 3); ok(is_equal_approx(d.hp[1], 100.0 - 42.0 * Data.DUEL.harm * 0.25), "blocked: %s" % [d.hp]); var had: float = d.hp[1]; run(s, 1.0); b.block_t = 0.1; s.request(1, "duel_hit", [2, 3, 1]); ok(d.hp[1] == had, "parried")
	s.trust = true; b.block = false; got.clear(); hit_(s, 3); ok(d.hp[1] == had and got.any(func(g): return g[0] == "duel_struck" and g[2] == 2), "online their machine says it"); s.request(2, "duel_took", [1, "dodge"]); ok(d.hp[1] == had, "gone")
	hit_(s, 3); s.request(2, "duel_took", [1, ""]); ok(d.hp[1] < had, "met"); s.join(3, "Cid").pos = b.pos; had = d.hp[1]; s.request(3, "duel_hit", [2, 3, 1]); s.request(2, "duel_took", [3, ""]); ok(d.hp[1] == had, "a third hurts neither")
func test_duel_ends() -> void:
	var got := []; var s := pair_(got); var D: Duel = s.parts.duel; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]; var o := a.p2(); meet_(s)
	b.pos = s.terrain.at(o + Vector2(0, -12)); s.tick(); ok(D.duels.is_empty() and got.back()[1][0] == "Bo left the ring before Ada", "who leaves has lost: %s" % [got.back()]); b.pos = s.terrain.at(o + Vector2(0, -2))
	meet_(s); got.clear(); var e := s.spawn("enemy", o + Vector2(20, 0), "raider"); s.tick(); ok(D.duels.is_empty() and got.is_empty(), "a raider near: nobody has lost"); s.ents.erase(e.id)
	meet_(s); b.vehicle = 99; s.tick(); ok(D.duels.is_empty(), "who drives off"); b.vehicle = 0
	meet_(s); s.leave(2); ok(D.duels.is_empty(), "who leaves the game")

## The tower's three go with whoever asks, count as one more, fall, and stand again. Sent home they are the tower's again.
func test_watch_along() -> void:
	var s := pair_(); var Wm: Watchmen = s.parts.watchmen; var a: Sim.P = s.players[1]; var W := Data.WATCH; var o := a.p2()
	var at := Vector2i((o / Data.TILE).floor()) + Vector2i(1, -1); var b := s.fac.add("barracks", at, 0); run(s, 25.0)
	for i in 3: run(s, 20.0)
	var three := func() -> Array: return s.ents.values().filter(func(e): return e.kind == "guard" and e.home == b.id)
	ok(three.call().size() == 3, "three at the tower: %d" % three.call().size()); s.request(1, "watch", [b.id]); ok(Wm.with == {"Ada": b.id} and Wm.counted(o, 50.0) == 1, "they go with her, and count")
	s.request(2, "watch", [b.id]); ok(Wm.with == {"Ada": b.id}, "not with two")
	a.pos = s.terrain.at(o + Vector2(40, 0)); run(s, 9.0); ok(three.call().all(func(e): return e.pos.distance_to(a.p2()) < 8.0), "they follow: %s" % [three.call().map(func(e): return e.pos.distance_to(a.p2()))])
	a.pos = s.terrain.at(o + Vector2(160, 0)); run(s, 1.0); ok(three.call().all(func(e): return e.pos.distance_to(a.p2()) < W.jump), "left far behind, they are there again")
	var fallen: Sim.Ent = three.call()[0]; s.ents.erase(fallen.id); run(s, 30.0); ok(three.call().size() == 2 and Wm.down(b.id) == 1, "one has fallen, the tower waits"); run(s, W.again - 25.0); ok(three.call().size() == 3, "and stands again")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.watchmen.with == {"Ada": b.id}, "kept")
	run(s, 8.0); s.players[2].pos = s.terrain.at(o); s.request(1, "watch", [b.id]); ok(Wm.with == {"Ada": b.id}, "too far from the tower to send them"); a.pos = s.terrain.at(o); s.request(1, "watch", [b.id]); ok(Wm.with.is_empty() and Wm.counted(o, 50.0) == 0, "home")
	run(s, 40.0); ok(three.call().all(func(e): return e.pos.distance_to(b.center()) <= 61.0), "at their post")

## The host goes in the middle of a duel: over there nobody fights, nobody has lost, and the two may ask each other again at once.
func test_duel_passed_on() -> void:
	var s := sim(); s.join(1, "Abel", ABEL); s.join(2, "Eve", EVE); s.join(3, "Seth", "00000000000000cc"); s.raid_t = 1e9; s.worm_cd = 1e9
	for i in [2, 3]: s.players[i].pos = s.terrain.at(Vector2(30 + i * 2, 30)); s.request(i, "blades", [true])
	s.request(2, "duel_offer", [3]); s.request(3, "duel_take", [2]); ok(s.parts.duel.duels.size() == 1, "they cross blades")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_pass([2, 3])))); var eve := t.join(1, "Eve", EVE); var seth := t.join(2, "Seth", "00000000000000cc"); run(t, 0.3)
	ok(t.parts.duel.state().is_empty(), "no duel over there"); seth.pos = eve.pos + Vector3(2, 0, 0); ok(t.may_fight(eve, seth), "and both still want one"); t.request(1, "duel_offer", [2]); t.request(2, "duel_take", [1]); ok(t.parts.duel.duels.size() == 1, "so they begin anew")

class Anyone_ extends Bearer:
	var fell := []
	func foes(_a: Sim.P, _b: Sim.P) -> bool: return true
	func yielded(a: Sim.P, b: Sim.P) -> void: fell.append([a.peer, b.peer])
## Where a part lets friends strike each other they need no duel: the same blows, the same knees, and whoever is left alone is whole again.
func test_duel_fray() -> void:
	var s := pair_(); var D: Duel = s.parts.duel; var f := Anyone_.new(); f.s = s; f.id = "bearer"; s.parts.bearer = f; var b: Sim.P = s.players[2]
	hit_(s, 3); ok(is_equal_approx(D.fray[2][0], 100.0 - 42.0 * Data.DUEL.harm) and D.duels.is_empty(), "struck without a duel: %s" % [D.fray]); run(s, Data.DUEL.whole + 0.2); ok(D.fray.is_empty(), "whole again")
	s.rules.blades = false; hit_(s, 3); ok(D.fray.is_empty(), "not where the world forbids it"); s.rules.blades = true
	for i in 4: hit_(s, 3)
	ok(f.fell == [[1, 2]] and D.kneels(2) and b.hp == Data.PLAYER_HP and b.deaths == 0, "yields, and it cost nothing: %s" % [f.fell]); hit_(s, 3); ok(f.fell.size() == 1, "nobody strikes who kneels"); run(s, Data.DUEL.kneel); ok(D.fray.is_empty(), "stands again")
	s.trust = true; s.join(3, "Cid").pos = b.pos; s.request(1, "duel_hit", [2, 0, 1]); s.request(3, "duel_hit", [2, 0, 1]); s.request(2, "duel_took", [1, ""]); s.request(2, "duel_took", [3, ""]); ok(is_equal_approx(D.fray[2][0], 100.0 - 36.0 * Data.DUEL.harm), "two at once both count: %s" % [D.fray])

## Two or three with *Blades* on beside a banner that lies where the first of them stands.
func banner_(got: Array = []) -> Sim:
	var s := pair_(got); s.join(3, "Cid").pos = s.players[2].pos; s.request(3, "blades", [true]); s.parts.bearer.lay(1, s.players[1].p2()); return s
func test_bearer_taken() -> void:
	var s := pair_(); var B: Bearer = s.parts.bearer; var a: Sim.P = s.players[1]; var b: Sim.P = s.players[2]
	s.request(2, "blades", [false]); B.lay(1, a.p2()); ok(B.house < 0, "not for one alone"); s.request(2, "blades", [true]); B.lay(1, a.p2()); ok(B.house == 1 and B.who == 0, "laid")
	var o := a.pos; a.pos = o + Vector3(9, 0, 0); s.request(1, "bearer_take", []); ok(B.who == 0, "too far"); a.pos = o; s.request(2, "blades", [false]); s.request(2, "bearer_take", []); ok(B.who == 0, "not who opted out")
	s.request(2, "blades", [true]); s.request(1, "bearer_take", []); ok(B.who == 1 and s.parts.duel._fray(a, b) == B and s.parts.duel._fray(b, a) == B and not s.may_fight(a, b), "borne: foes, and no duel")
	B.lay(2, a.p2()); ok(B.house == 1 and B.who == 1, "one in the world"); s.join(3, "Cid").pos = b.pos; s.request(3, "blades", [true]); ok(s.parts.duel._fray(b, s.players[3]) == null, "the others are no foes")
	for i in 4: hit_(s, 3, 2)
	ok(B.who == 2 and s.parts.duel.kneels(1), "who struck them down bears it on"); run(s, 10.0); s.leave(2); ok(B.who == 0 and B.lie == Data.BEARER.lie, "falls with who leaves"); var had: float = B.time_left; run(s, 5.0); ok(B.time_left == had and had < Data.BEARER.time, "and its time waits")
	s.request(1, "bearer_take", []); b = s.players[3]; a.vehicle = 99; s.tick(); ok(B.who == 0, "not into a vehicle"); a.vehicle = 0; run(s, Data.BEARER.lie + 0.2); ok(B.house < 0 and B.state().is_empty(), "nobody takes it: gone")
func test_bearer_sash() -> void:
	var got := []; var s := banner_(got); var B: Bearer = s.parts.bearer; s.request(1, "bearer_take", []); B.time_left = 0.5; run(s, 1.0)
	ok(B.house < 0 and B.sash == {"Ada": [1, B.sash.Ada[1]]} and B.sash.Ada[1] > s.day() and B.state().sash == {"Ada": 1}, "the sash: %s" % [B.sash]); ok(got.any(func(g): return g[0] == "toast" and g[1][0].begins_with("Ada wears the sash")), "told")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.bearer.sash == B.sash, "saved"); t.parts.bearer.take({sash = {"Ada": [9, t.day()], "Bo": "x"}, banner = {house = 7}}); ok(t.parts.bearer.sash.is_empty() and t.parts.bearer.house < 0, "nothing unread")
	s.days = B.sash.Ada[1]; B.second(); ok(B.sash.is_empty(), "withers: day %d" % s.day())
func test_bearer_passed_on() -> void:
	var s := sim(); s.join(1, "Abel", ABEL); s.join(2, "Eve", EVE); s.join(3, "Seth", "00000000000000cc"); s.raid_t = 1e9; s.worm_cd = 1e9; var B: Bearer = s.parts.bearer
	for i in [2, 3]: s.players[i].pos = s.terrain.at(Vector2(30 + i * 2, 30)); s.request(i, "blades", [true])
	B.lay(2, s.players[2].p2()); s.request(2, "bearer_take", []); B.time_left = 100.0
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_pass([2, 3])))); var T: Bearer = t.parts.bearer; ok(T.house == 2 and T.who == 0 and T.at == t.home() and T.time_left == 100.0, "lies at home: %s" % [T.keep()])
	t.join(1, "Eve", EVE); run(t, 0.3); ok(T.who == 1, "and Eve bears it again")
## A stronghold that is broken leaves its banner, squatters leave none.
func test_bearer_laid() -> void:
	var s := pair_(); s.raid_t = 0.0; var H: Strongholds = s.parts.strongholds; H._look(); var B: Bearer = s.parts.bearer; var of := func(k: int) -> Strongholds.Camp: return H.list.filter(func(h): return h.q.kind == k)[0]
	H._break(of.call(Strongholds.SQUATTERS), s.players[1]); ok(B.house == -1, "nobody's banner"); var h: Strongholds.Camp = of.call(Strongholds.HOLD); H._break(h, s.players[1]); ok(B.house == h.q.house and B.at == h.q.at and B.who == 0, "it lies where it stood: %s" % [B.state()])
