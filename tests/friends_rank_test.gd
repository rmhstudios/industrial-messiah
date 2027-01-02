extends SceneTree
## godot --headless --path . -s tests/friends_rank_test.gd: ranks that ask for a friend among the great houses, see the part `offering`. tests/run.sh runs it with the unit tests.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var only := Array(OS.get_cmdline_user_args()); var pool := ""; preload("res://tests/tidy.gd").start(); if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	var mine: Array = get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only))
	for m: String in mine:
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t]); preload("res://tests/tidy.gd").up()
	print("%d checks, %d failed, %d ms" % [n, fails, Time.get_ticks_msec() - t0]); quit(1 if fails else 0)

# ---------------------------------------------------------------- helpers
var said: Array = []
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
## One person with a hub to trade at and plenty of talents. Nobody's temper changes a number, nothing fades and nothing comes by itself.
func world_(covenant := "", seed_ := 5) -> Sim:
	var s := Sim.new(seed_, 0, 2, covenant); s.old_hub(); s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.council.still = true; s.parts.feuds.still = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; s.join(1, "A"); s.credits = 1e12; said = []
	var heard := said; s.emit = func(m, d, _to = 0): if m == "toast": heard.append(d[0])
	return s
## The manna of `rank` is out of the ground and its offering given.
func ready_(s: Sim, rank: int) -> void:
	s.level = rank - 1; s.spice.nat.extracted = s.spice.reserve * (Data.PROPHECIES[rank].pct + 0.000001)
	var o: Offering = s.parts.offering; o.given(); o._given = s.offer(rank).duplicate()
func up_(s: Sim) -> bool: var was := s.level; s._progress(); return s.level == was + 1
## As a player does it: one gift after another to that house.
func court_(s: Sim, h: int, level: String) -> void:
	for i in 40: if s.rep[h] < Data.BONDS.levels[level]: s.request(1, "gift", [h])
func want_(s: Sim, rank: int) -> Dictionary: return s.parts.offering.wanted(rank)
func again(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))

# ---------------------------------------------------------------- the rule
func test_friends_rank_asked_at() -> void:
	var s := world_(); var asks := {}
	for rank in Data.PROPHECIES.size(): var f := want_(s, rank); if f.has("friend"): asks[rank] = f.friend
	ok(asks == {5: "friend", 9: "ally"}, "only these ask: %s" % asks)
	for rank: int in asks:
		var least: float = Data.BONDS.levels[asks[rank]]; var t := world_(); ready_(t, rank)
		t.rep[2] = least - 1.0; ok(not up_(t) and want_(t, rank) == {friend = asks[rank]}, "rank %d not at %.0f" % [rank, t.rep[2]])
		t.rep[2] = least; ok(up_(t), "rank %d at %.0f" % [rank, least])
func test_friends_rank_sworn_counts() -> void:
	for rank in [5, 9]:
		var s := world_(); ready_(s, rank); s.parts.fealty.swear(3, "A"); s.rep = [0.0, 0.0, 0.0, 0.0]; ok(up_(s), "a sworn house counts for rank %d" % rank)
func test_friends_rank_gifts_nothing_spent_and_kept() -> void:
	var s := world_(); ready_(s, 5); court_(s, 1, "friend"); var rep: Array = s.rep.duplicate(); var money := s.credits
	ok(up_(s) and s.rep == rep and s.credits == money and s.parts.offering.given().is_empty(), "judged and not spent: %s" % [s.rep])
	s.rep = [-100.0, -100.0, -100.0, -100.0]; run(s, 2.0); ok(s.level == 5, "the rank stays: %d" % s.level)
	var t := again(s); ok(t.level == 5 and t.parts.offering.wanted(6).is_empty(), "also after loading")
	var u := world_(); u.level = 12; u = again(u); u.join(1, "A"); run(u, 2.0); ok(u.level == 12, "a world past both keeps its rank: %d" % u.level)
func test_friends_rank_order_and_told_once() -> void:
	var s := world_(); ready_(s, 5); s.parts.offering._given = {}; run(s, 2.5)
	ok(said.filter(func(x): return x.begins_with("Next rank")) == ["Next rank: %s. Bring the offering to the scriptorium" % Data.PROPHECIES[5].title], "goods first: %s" % [said])
	s.parts.offering._given = s.offer(5).duplicate(); run(s, 2.5); var line := "Next rank: %s. Win a house as a friend" % Data.PROPHECIES[5].title
	ok(said.count(line) == 1, "then the friend, once: %s" % [said]); ok(again(s).parts.offering.told_foe == 5, "and not again after loading")
	court_(s, 0, "friend"); run(s, 1.1); ok(s.level == 5, "follows within a second: %d" % s.level)
func test_friends_rank_clients_judge_alike() -> void:
	var s := world_(); var o: Offering = s.parts.offering
	for state in 3:
		if state == 1: s.rep[1] = 30.0
		if state == 2: s.parts.fealty.swear(0, "A")
		var h := o.hello(s.players[1]); var slow := s.slow_state()
		for rank in Data.PROPHECIES.size(): ok(Offering.foe(rank, h.felled.size(), h.can, h.tamed, slow.rep, slow.parts.get("fealty", {}).get("oath", {}).keys()) == o.wanted(rank), "state %d, rank %d" % [state, rank])
func test_friends_rank_words() -> void:
	var f := {friend = "friend"}; var a := {friend = "ally"}
	ok(Offering.task(f) == "Win a house as a friend" and Offering.task(a) == "Win a house as an ally", "what to do")
	ok(Offering.first(f) == "Gifts, contracts and met demands raise favour", "and how")
	ok(Offering.along(f, true) == "Next rank, with an offering and a friend" and Offering.along(a, false) == "Next rank, with an ally", "beside an offering")

# ---------------------------------------------------------------- it never blocks
func test_friends_rank_under_every_covenant() -> void:
	for covenant: String in Data.COVENANTS.keys() + [""]:
		var s := world_(covenant)
		for rank in [5, 9]: ready_(s, rank); ok(not up_(s), "asked under %s" % covenant); court_(s, 0, "ally"); ok(up_(s), "gifts reach it under %s" % covenant); s.rep = [0.0, 0.0, 0.0, 0.0]
func test_friends_rank_without_raids() -> void:
	var s := world_(); s.rules.raids = "none"; s.mods_changed(); ready_(s, 5); court_(s, 2, "friend"); ok(up_(s), "gifts where no enemy ever comes: %s" % [s.rep])
func test_friends_rank_next_garden_and_flood() -> void:
	var s := world_(); s.parts.flood.phase = 1; ready_(s, 5); court_(s, 0, "friend"); ok(up_(s), "gifts are taken while it rains")
	var t := s.parts.flood.heir() as Sim; t.join(1, "A"); t.raid_t = 1e9; t.credits = 1e12
	ready_(t, 5); ok(not up_(t), "the new garden asks again"); court_(t, 0, "friend"); ok(up_(t), "and gifts reach it: %s" % [t.rep])
## Alone and at war with all four: they take no gifts, but each sells peace, and then it takes gifts again.
func test_friends_rank_at_war_with_every_house() -> void:
	var s := world_(); ready_(s, 5); s.level = 4
	for h in 4: s.parts.war.declare(h, "A")
	var before: Array = s.rep.duplicate(); court_(s, 0, "friend"); ok(s.rep == before and not up_(s), "no gifts in a war")
	var c: Dictionary = s.parts.parley.sight(0); s.request(1, "parley", [0, Parley.nothing().merged({pacts = ["peace"], give = 100.0 * c.unit}, true)])
	ok(not s.parts.war.at_war(0), "peace is bought: %s" % [said.slice(-2)]); court_(s, 0, "friend"); ok(up_(s), "and gifts win them back: %s" % [s.rep])
