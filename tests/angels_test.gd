extends SceneTree
## godot --headless --path . -s tests/angels_test.gd: the rules of the angels in bonds, see the part `angels`. tests/run.sh runs it with the unit tests.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
func _init() -> void:
	var only := Array(OS.get_cmdline_user_args()); var pool := ""; preload("res://tests/tidy.gd").start(); if only.size() == 2 and only[0] == "pool": pool = only[1]; only = []
	for m: String in get_method_list().map(func(m): return m.name).filter(func(m): return m.begins_with("test_") and (only.is_empty() or m in only)):
		if pool and DirAccess.make_dir_absolute("%s/%s" % [pool, m]) != OK: continue
		var t := Time.get_ticks_msec(); call(m); print("DONE %s %d ms" % [m, Time.get_ticks_msec() - t]); preload("res://tests/tidy.gd").up()
	print("%d checks, %d failed" % [n, fails]); quit(1 if fails else 0)

const A := Data.ANGELS
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func world_(players_ := 1) -> Sim:
	var s := Sim.new(5, 0, 2, ""); s.old_hub(); for k in Data.TECHS: s.techs[k] = true
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false; s.level = 8
	for i in players_: s.join(i + 1, char(65 + i)); s.players[i + 1].pos = s.terrain.at(Vector2(i * 2, 24))
	return s
func raider_(s: Sim, at: Vector2) -> Sim.Ent: var e := s.spawn("enemy", at); e.sub = "raider"; e.hp = 500.0; e.maxhp = 500.0; return e
func angels_(s: Sim, id: String) -> Angels: var a: Angels = s.parts.angels; a.freed(id, s.players[1]); return a

func test_angel_freed_and_kept() -> void:
	var s := world_(); var a: Angels = angels_(s, "og"); a.freed("og", s.players[1]); a.freed("nonsense", s.players[1])
	ok(a.have == ["og"] and a.chosen == "og" and a.who == "A", "freed once, and it goes with whoever freed it")
	ok(a.at().distance_to(s.players[1].p2()) < 3.0, "beside them")
	var t := Sim.from_save(bytes_to_var(var_to_bytes(s.to_save()))); ok(t.parts.angels.have == ["og"] and t.parts.angels.who == "A", "saved")
	ok(a.hello(s.players[1]).h == ["og"], "told to who joins")
	var u := world_(); u.parts.angels.follow(a); ok(u.parts.angels.have == ["og"] and u.parts.angels.chosen == "og", "goes over into the next garden")

func test_angel_chosen_at_tower() -> void:
	var s := world_(2); var a: Angels = angels_(s, "og"); a.freed("agag", s.players[1])
	var b := s.fac.add("barracks", Factory.tile(s.terrain.at(Vector2(10, 24))), 0); for p: Sim.P in s.players.values(): p.pos = s.terrain.at(b.center() + Vector2(3.5, 0))
	s.request(1, "angel", [b.id]); ok(a.who == "" and a.chosen == "agag" and a.at() == b.center(), "after the last it stands on the tower")
	s.request(2, "angel", [b.id]); ok(a.who == "B" and a.chosen == "og", "and comes to whoever asks, the next one")
	s.request(2, "angel", [b.id]); ok(a.who == "B" and a.chosen == "agag", "asked again, the next")
	s.players[1].pos = s.terrain.at(Vector2(200, 200)); s.request(1, "angel", [b.id]); ok(a.who == "B", "not from far off")

func test_angel_millstone() -> void:
	var s := world_(); var a: Angels = angels_(s, "og"); var said := []; s.emit = func(m, d, _to = 0): if m == "angel": said.append(d)
	var at: Vector2 = s.players[1].p2(); var e := raider_(s, at + Vector2(9, 0)); var f := raider_(s, at + Vector2(10, 2)); var g := raider_(s, at + Vector2(18, -14))
	a.tick(0.1); ok(a._stones.size() == 1 and said[0][0] == "stone", "a stone is cast")
	a.tick(A.og.fall); ok(e.hp < 500.0 and f.hp < 500.0 and g.hp == 500.0 and e.state == "stagger", "all within its ring are thrown down")
	a.tick(1.0); ok(a._stones.is_empty(), "not another at once")
	a.tick(A.og.every); ok(a._stones.size() == 1, "after a while")

func test_angel_struck_down() -> void:
	var s := world_(); var a: Angels = angels_(s, "agag"); raider_(s, a.at())
	a.tick(A.wear - 0.5); ok(a.down == 0.0, "no health bar, but it takes a while")
	a.tick(1.0); ok(a.down == A.down and not a.at().is_finite(), "struck down and gone")
	ok(not a.ward(s.players[1]), "nothing then")
	a.tick(A.down + 1.0); ok(a.down == 0.0, "back after two minutes")

func test_angel_stands_in_the_way() -> void:
	var s := world_(2); s.trust = false; var a: Angels = angels_(s, "agag"); var p: Sim.P = s.players[1]
	p.hp = 5.0; s.take_hit(p, 50.0, p.p2() + Vector2(1, 0), true, ""); ok(p.hp == 5.0 and p.dead <= 0.0 and a.ready == A.agag.again, "the blow that would fell you does not")
	s.take_hit(p, 50.0, p.p2() + Vector2(1, 0), true, ""); ok(p.dead > 0.0, "once")
	ok(not a.ward(s.players[2]), "only its friend")
	a.ready = 0.0; p.dead = 0.0; s.trust = true; s.request(1, "warded", []); ok(a.ready == A.agag.again, "their own machine says so")

func test_angel_fifth_blow() -> void:
	var s := world_(); var a: Angels = angels_(s, "tubal"); var p: Sim.P = s.players[1]; var e := raider_(s, p.p2() + Vector2(2, 0))
	for i in A.tubal.fifth - 1: a.struck(p, [e.id])
	a.struck(p, []); ok(not s.parts.arms._burn.has(e.id), "four blows, and one in the air")
	a.struck(p, [e.id]); ok(s.parts.arms._burn.has(e.id), "the fifth burns")
