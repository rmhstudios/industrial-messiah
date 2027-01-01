extends SceneTree
## godot --headless --path . -s tests/brood_test.gd: serpents that carry and serpents that shed their skin, see the part `brood`. tests/run.sh runs it with the unit tests.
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
func run(s: Sim, sec: float) -> void: for i in int(sec / Data.TICK): s.tick()
func world(players := 1) -> Sim:
	var s := Sim.new(5); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 1000
	for t in Data.TECHS: s.techs[t] = true
	s.parts.land.fix(0.45); s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.contract_t = 1e9; s.worm_cd = 1e9; s.rules.plagues = false
	for i in players: s.join(i + 1, char(65 + i))
	for p: Sim.P in s.players.values(): p.pos = s.terrain.at(Data.erg_center(0) + Vector2(p.peer * 2, 0)); s.parts.dev.god[p.peer] = true
	return s
func horn_(s: Sim, at: Vector2) -> Factory.B: return s.fac.add("thumper", Vector2i((at / Data.TILE).floor()), 0)
func sound_(s: Sim, peer := 1) -> void: var p: Sim.P = s.players[peer]; var b := horn_(s, p.p2() + Vector2(3, peer * 3)); s.request(peer, "thump", [b.id]); b.timer = 0.0
func worms_(s: Sim, sub := "") -> Array: return s.ents.values().filter(func(e): return e.kind == "worm" and e.sub == sub)
func serpent_(s: Sim, sub: String, at: Vector2) -> Sim.Ent:
	var e := s.spawn("worm", at, sub); e.state = "circle"; e.maxhp = 500.0; e.hp = 500.0; return e
func mount_(s: Sim, e: Sim.Ent, peer := 1) -> bool: var p: Sim.P = s.players[peer]; p.pos = s.terrain.at(e.pos); s.request(peer, "mount", [e.id]); return p.worm == e.id
func again_(s: Sim) -> Sim: return Sim.from_save(bytes_to_var(var_to_bytes(s.to_save())))

func test_brood_nothing_dies() -> void:
	for sub in ["", "old"]:
		var s := world(); var e := serpent_(s, sub, Data.erg_center(0) + Vector2(60, 0)); s.hurt_worm(e, 1e9, "A")
		ok(s.ents.has(e.id) and e.state == "leave" and e.hp == 0.0, "%s flees: %s" % [sub, e.state]); ok(s.storage.tooth > 1000 and s.storage.fang == 1001 and s.parts.brood.skins.size() == 1, "and leaves skin, scales and a tooth")
		var had: int = s.storage.tooth; s.hurt_worm(e, 1e9); ok(s.storage.tooth == had and s.parts.brood.skins.size() == 1, "nothing hurts it any more"); ok(s._serpents() == 0, "it takes no place among those about")
		run(s, 8.0); ok(not s.ents.has(e.id) and s.parts.brood.state().skins.size() == 1, "gone, the skin lies"); run(s, Data.BROOD.skin); ok(not s.parts.brood.state().has("skins"), "for two minutes")

func test_brood_nobody_rides_wild() -> void:
	var s := world(); s.gear["*"] = ["hooks"]
	for sub in ["", "old"]: var e := serpent_(s, sub, Data.erg_center(0)); ok(not mount_(s, e), "no serpent of the grass carries: %s" % sub); s.ents.erase(e.id)
	var b := serpent_(s, "brood", Data.erg_center(0)); s.gear = {}; ok(not mount_(s, b), "no crook, no ride"); s.gear["*"] = ["hooks"]; ok(mount_(s, b), "one of the brood does")

func test_brood_horn() -> void:
	var s := world(2); var b: Brood = s.parts.brood; s.gear["*"] = ["hooks"]
	sound_(s); run(s, Data.BROOD.come + 1.0); ok(worms_(s, "crooked").is_empty() and worms_(s, "brood").is_empty(), "nobody has tamed: nothing answers"); s.ents.clear()
	b.tamed(["A"]); ok(b.folk.has("A") and b.folk.A in Data.BROOD.names and b.may(s.players[1]) and not b.may(s.players[2]), "A has tamed")
	sound_(s); sound_(s); run(s, Data.BROOD.come + 0.5); var l := worms_(s, "crooked"); ok(l.size() == 1, "the crooked one comes, once: %d" % l.size()); if l.is_empty(): return
	var e: Sim.Ent = l[0]; ok(e.state == "circle" and s._serpents() == 0 and s.players[1].hp == Data.PLAYER_HP and e.pos.distance_to(s.players[1].p2()) < 24.0 * Data.SERPENT.big, "it circles beside them: %s %.0f m" % [e.state, e.pos.distance_to(s.players[1].p2())])
	ok(not mount_(s, e, 2), "it answers nobody else"); ok(b.state().o == {e.id: 1}, "and says whose it is")
	run(s, Data.BROOD.waits); ok(e.state == "leave" or not s.ents.has(e.id), "and goes after a while: %s" % e.state); run(s, 8.0)
	b.open = true; s.ents.clear(); sound_(s, 2); run(s, Data.BROOD.come + 0.5); ok(worms_(s, "brood").size() == 1, "an old world: one of the brood for anybody"); s.ents.clear()
	s.request(1, "build", ["thumper", Vector2i(((s.players[1].p2() + Vector2(0, 6)) / Data.TILE).floor()), 0]); run(s, Data.BROOD.come + 0.5); ok(worms_(s, "crooked").size() == 1, "planting a horn calls it too")

func test_brood_ride() -> void:
	var s := world(); var b: Brood = s.parts.brood; b.tamed(["A"]); sound_(s); run(s, Data.BROOD.come + 0.5); var e: Sim.Ent = worms_(s, "crooked")[0]; ok(mount_(s, e), "rides")
	s.trust = true; e.t = Data.WORM_TIRE + 100.0; run(s, 1.0); ok(s.players[1].worm == e.id, "it never tires")
	s.hurt_worm(e, 1e9); ok(s.players[1].worm == 0 and e.state == "leave" and b.skins.is_empty() and b.again.has("A"), "hurt to the end it dives, and sheds nothing")
	run(s, 8.0); sound_(s); run(s, Data.BROOD.come + 0.5); ok(worms_(s, "crooked").is_empty(), "not yet")
	run(s, Data.BROOD.again); sound_(s); run(s, Data.BROOD.come + 0.5); ok(worms_(s, "crooked").size() == 1, "it comes again")

func test_brood_seats() -> void:
	var s := world(8); var e := serpent_(s, "crooked", Data.erg_center(0)); s.gear["*"] = ["hooks"]; ok(mount_(s, e), "rides"); s.trust = true
	for i in range(2, 9): var p: Sim.P = s.players[i]; p.pos = s.terrain.at(Village.ring3(e)); s.request(i, "along", [e.id, 0])
	ok(s.held_by(e.id).size() == Data.BROOD.seats - 1, "room for eight: %d behind the rider" % s.held_by(e.id).size())

func test_brood_keeps_off() -> void:
	var s := world(); var b: Brood = s.parts.brood; var e := serpent_(s, "crooked", Data.erg_center(0)); s.gear["*"] = ["hooks"]; ok(mount_(s, e), "rides"); s.trust = true
	var c := Data.erg_center(0); var r: float = Data.ERGS[0].r + 20.0; var h := s.spawn("harvester", c); h.maxhp = 600.0; h.hp = 600.0; h.dig = true; h.state = "stage"; ok(s.noises().size() > 0, "heard")
	for i in 41: e.pos = c + Vector2.from_angle(i * TAU / 80.0) * r; b.tick(0.1)
	ok(not b.kept.has(0), "half way round is not round")
	for i in range(41, 83): e.pos = c + Vector2.from_angle(i * TAU / 80.0) * r; b.tick(0.1)
	ok(b.kept.has(0) and s.noises().all(func(q): return q[0].distance_to(c) >= Data.ERGS[0].r), "nothing is heard from that field")
	b.tick(Data.BROOD.keeps); ok(b.kept.is_empty() and s.noises().size() > 0, "for an hour")

## Three captains have fallen: how they fall is the part `keep`.
class Captains_ extends "res://scripts/sim/parts/keep.gd":
	func trophies() -> Dictionary: return {bed = "A", veils = "A", anvil = "A"}

func test_brood_crook() -> void:
	var s := world(); run(s, 1.5); ok(not s.has_gear(s.players[1], "hooks"), "nobody has it at first"); s.request(1, "craft", ["hooks"]); ok(not s.has_gear(s.players[1], "hooks"), "nor can it be made")
	s.add_part("keep", Captains_.new())
	run(s, 1.5); ok(s.has_gear(s.players[1], "hooks"), "three captains have fallen")
	var t := world(); t.parts.serpent.tamed = true; run(t, 1.5); ok(t.has_gear(t.players[1], "hooks"), "or the crooked serpent has bowed")

func test_brood_saves() -> void:
	var s := world(); s.parts.brood.tamed(["A"]); s.parts.brood.again["A"] = 30.0; s.parts.brood.kept[1] = 100.0; var t := again_(s); var b: Brood = t.parts.brood
	ok(b.folk == s.parts.brood.folk and not b.open and absf(b.again.A - 30.0) < 0.2 and b.kept.has(1), "kept: %s" % [b.keep()])
	var old := world(); old.stats.rides = 2; old.techs.hooks = true; old.goals = [["tech", "hooks", "A"]]; t = again_(old)
	ok(t.parts.brood.open and not t.techs.has("hooks") and "hooks" in t.gear["*"] and t.goals.is_empty(), "a world from before keeps its ride and its crook")
	ok(again_(t).parts.brood.open, "for good")
	var d := world().to_save(); d.step = "ride"; ok(Sim.from_save(d).objective == Data.step("serpent"), "whoever was to ride is to overcome")
	d.step = "messiah"; ok(Sim.from_save(d).objective == Data.step("messiah"), "a later step stays")

func test_brood_does_not_pass() -> void:
	var s := world(); serpent_(s, "crooked", Data.erg_center(0)); serpent_(s, "brood", Data.erg_center(0) + Vector2(80, 0)); ok(not Passing.now(s).has("foes"), "they come to a horn again over there")
